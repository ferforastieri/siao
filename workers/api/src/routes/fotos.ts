import { Hono } from 'hono';
import { z } from 'zod';
import type { AppEnv } from '../env';
import { authMiddleware, constantTimeEqual, requireAccess } from '../auth';
import {
  assertContentLength,
  badRequest,
  envelope,
  forbidden,
  notFound,
  paginated,
  parseBody,
  queryInt,
} from '../http';
import { execute, iso, now, queryAll, queryOne } from '../db';
import { isTenantMediaPath, serveMedia, signedMediaUrl } from '../media';
import { hmacHex } from '../hmac';

interface FotoRow {
  id: string;
  url: string;
  texto: string | null;
  album: string | null;
  tipo: string;
  file_name: string | null;
  data: number | null;
  created_at: number;
  updated_at: number;
}

function fotoDto(row: FotoRow) {
  return {
    id: row.id,
    url: row.url,
    texto: row.texto,
    album: row.album,
    tipo: row.tipo,
    fileName: row.file_name,
    data: iso(row.data),
    createdAt: iso(row.created_at),
    updatedAt: iso(row.updated_at),
  };
}

const fotoSchema = z.object({
  url: z.string().max(512),
  tipo: z.enum(['imagem', 'video', 'arquivo']),
  texto: z.string().max(4000).optional(),
  album: z.string().max(120).optional(),
  fileName: z.string().max(255).optional(),
  data: z.string().max(64).optional(),
});

const fotosRoutes = new Hono<AppEnv>();
fotosRoutes.use('*', authMiddleware, requireAccess('memorias'));

const allowedImage = /^image\/(jpeg|png|webp|gif)$/;
const allowedVideo = /^video\/(mp4|webm)$/;
const allowedDocument =
  /^(application\/pdf|text\/plain|text\/csv|application\/msword|application\/vnd\.openxmlformats-officedocument\.wordprocessingml\.document|application\/vnd\.ms-excel|application\/vnd\.openxmlformats-officedocument\.spreadsheetml\.sheet|application\/vnd\.ms-powerpoint|application\/vnd\.openxmlformats-officedocument\.presentationml\.presentation|application\/zip)$/;

function isAllowedUpload(mime: string): boolean {
  return allowedImage.test(mime) || allowedVideo.test(mime) || allowedDocument.test(mime);
}

function maxUploadSize(mime: string): number {
  if (mime.startsWith('video/')) return 100_000_000;
  if (allowedDocument.test(mime)) return 50_000_000;
  return 25_000_000;
}

function extensionFor(mime: string): string {
  switch (mime) {
    case 'image/jpeg':
      return '.jpg';
    case 'image/png':
      return '.png';
    case 'image/webp':
      return '.webp';
    case 'image/gif':
      return '.gif';
    case 'video/mp4':
      return '.mp4';
    case 'video/webm':
      return '.webm';
    case 'application/pdf':
      return '.pdf';
    case 'text/plain':
      return '.txt';
    case 'text/csv':
      return '.csv';
    case 'application/msword':
      return '.doc';
    case 'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
      return '.docx';
    case 'application/vnd.ms-excel':
      return '.xls';
    case 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet':
      return '.xlsx';
    case 'application/vnd.ms-powerpoint':
      return '.ppt';
    case 'application/vnd.openxmlformats-officedocument.presentationml.presentation':
      return '.pptx';
    case 'application/zip':
      return '.zip';
    default:
      return '';
  }
}

const findFoto = async (c: Parameters<typeof envelope>[0], id: string) => {
  const principal = c.get('principal');
  return queryOne<FotoRow>(c.env.DB, 'SELECT * FROM fotos WHERE tenant_id = ? AND id = ?', [
    principal.tenantId,
    id,
  ]);
};

function albumFilter(album?: string) {
  const value = album?.trim();
  if (!value) return { sql: '', params: [] as unknown[] };
  if (value === 'Geral') {
    return {
      sql: ` AND (album IS NULL OR album = '' OR album = 'Geral')`,
      params: [] as unknown[],
    };
  }
  return { sql: ' AND album = ?', params: [value] as unknown[] };
}

function typeFilter(tipo?: string) {
  const value = tipo?.trim();
  if (!value || value === 'todos') return { sql: '', params: [] as unknown[] };
  if (value === 'imagem' || value === 'video' || value === 'arquivo') {
    return { sql: ' AND tipo = ?', params: [value] as unknown[] };
  }
  return { sql: '', params: [] as unknown[] };
}

function searchFilter(query?: string) {
  const value = query?.trim().toLowerCase().slice(0, 100);
  if (!value) return { sql: '', params: [] as unknown[] };
  const like = `%${value}%`;
  return {
    sql: ` AND (LOWER(COALESCE(texto, '')) LIKE ? OR LOWER(COALESCE(album, '')) LIKE ? OR LOWER(COALESCE(file_name, '')) LIKE ?)`,
    params: [like, like, like] as unknown[],
  };
}

async function assertPhotoQuota(c: { env: AppEnv['Bindings'] }, principal: { tenantId: string; tenant: { planCode: string } }) {
  if (principal.tenant.planCode === 'monthly' || principal.tenant.planCode === 'yearly') {
    return;
  }
  const row = await queryOne<{ count: number }>(
    c.env.DB,
    'SELECT COUNT(*) AS count FROM fotos WHERE tenant_id = ?',
    [principal.tenantId],
  );
  if ((row?.count ?? 0) >= 10) {
    throw forbidden('O plano Free permite até 10 fotos. Assine um plano para liberar mais.');
  }
}

fotosRoutes.get('/', async (c) => {
  const principal = c.get('principal');
  const page = queryInt(c.req.query('page'), 1, 100000);
  const limit = Math.min(100, queryInt(c.req.query('limit'), 24, 100));
  const album = albumFilter(c.req.query('album'));
  const tipo = typeFilter(c.req.query('tipo'));
  const search = searchFilter(c.req.query('q'));
  const filterSql = `${album.sql}${tipo.sql}${search.sql}`;
  const filterParams = [...album.params, ...tipo.params, ...search.params];
  const [rows, total] = await Promise.all([
    queryAll<FotoRow>(
      c.env.DB,
      `SELECT * FROM fotos WHERE tenant_id = ?${filterSql}
       ORDER BY data DESC, created_at DESC LIMIT ? OFFSET ?`,
      [principal.tenantId, ...filterParams, limit, (page - 1) * limit],
    ),
    queryOne<{ count: number }>(
      c.env.DB,
      `SELECT COUNT(*) AS count FROM fotos WHERE tenant_id = ?${filterSql}`,
      [principal.tenantId, ...filterParams],
    ),
  ]);
  return envelope(c, paginated(rows.map(fotoDto), total?.count ?? 0, page, limit));
});

fotosRoutes.get('/albums', async (c) => {
  const principal = c.get('principal');
  const rows = await queryAll<{ album: string | null; count: number }>(
    c.env.DB,
    'SELECT album, COUNT(*) AS count FROM fotos WHERE tenant_id = ? GROUP BY album',
    [principal.tenantId],
  );
  const counts = new Map<string, number>();
  for (const row of rows) {
    const album = row.album?.trim() || 'Geral';
    counts.set(album, (counts.get(album) ?? 0) + row.count);
  }
  const personal = [...counts.entries()]
    .map(([album, count]) => ({
      album,
      label: album,
      count,
      kind: 'personal',
    }))
    .sort((a, b) => a.album.localeCompare(b.album, 'pt-BR'));
  return envelope(c, personal);
});

fotosRoutes.get('/file-url', async (c) => {
  const principal = c.get('principal');
  const path = c.req.query('path');
  if (!isTenantMediaPath(principal.tenantId, path)) throw badRequest('Caminho inválido');
  return envelope(c, { url: await signedMediaUrl(c.env, path) });
});

fotosRoutes.get('/file', async (c) => {
  const principal = c.get('principal');
  const path = c.req.query('path');
  if (!isTenantMediaPath(principal.tenantId, path)) throw badRequest('Caminho inválido');
  const signed = await signedMediaUrl(c.env, path);
  if (signed) return c.redirect(signed, 302);
  return serveMedia(c.env, path);
});

fotosRoutes.post('/upload', async (c) => {
  const principal = c.get('principal');
  await assertPhotoQuota(c, principal);
  assertContentLength(c, 33 * 1024 * 1024);
  let form: FormData;
  try {
    form = await c.req.formData();
  } catch {
    throw badRequest('Nenhum arquivo enviado');
  }
  const file = form.get('file');
  if (!(file instanceof File)) throw badRequest('Nenhum arquivo enviado');
  const mime = file.type.toLowerCase();
  if (!isAllowedUpload(mime)) {
    throw badRequest('Tipo de arquivo não permitido');
  }
  const maxSize = maxUploadSize(mime);
  if (file.size > maxSize) throw badRequest('Arquivo excede o limite permitido');
  const extension = extensionFor(mime);
  if (!extension) throw badRequest('Tipo de arquivo inválido');
  const key = `tenants/${principal.tenantId}/fotos/${crypto.randomUUID()}${extension}`;
  await c.env.MEDIA.put(key, await file.arrayBuffer(), {
    httpMetadata: { contentType: mime },
  });
  return envelope(c, {
    relativePath: key,
    message: 'Arquivo enviado com sucesso.',
  });
});

fotosRoutes.post('/upload-url', async (c) => {
  const principal = c.get('principal');
  await assertPhotoQuota(c, principal);
  const pending = await c.env.MEDIA.list({
    prefix: `quarantine/${principal.tenantId}/fotos/`,
    limit: 11,
  });
  if (pending.objects.length >= 10) {
    throw forbidden('Muitos envios pendentes. Conclua ou aguarde antes de enviar outro arquivo.');
  }
  const body = await parseBody(c, z.object({ contentType: z.string().max(120) }));
  const mime = body.contentType.toLowerCase();
  if (!isAllowedUpload(mime)) {
    throw badRequest('Tipo de arquivo não permitido');
  }
  const extension = extensionFor(mime);
  if (!extension) throw badRequest('Tipo de arquivo inválido');
  const key = `quarantine/${principal.tenantId}/fotos/${crypto.randomUUID()}${extension}`;
  const expires = Math.floor(Date.now() / 1000) + 300;
  const secret = c.env.MEDIA_SIGNING_SECRET ?? `${c.env.JWT_SECRET}:uploads`;
  const signature = await hmacHex(secret, `${key}:${expires}`);
  const url = new URL(`/api/uploads/${key}`, c.req.url);
  url.searchParams.set('expires', String(expires));
  url.searchParams.set('signature', signature);
  return envelope(c, { key, url: url.toString(), expiresIn: 300 });
});

fotosRoutes.post('/upload-complete', async (c) => {
  const principal = c.get('principal');
  await assertPhotoQuota(c, principal);
  const body = await parseBody(c, z.object({ key: z.string().max(512) }));
  if (!/^quarantine\/[A-Za-z0-9-]+\/fotos\/[A-Za-z0-9-]+\.(jpg|png|webp|gif|mp4|webm|pdf|txt|csv|doc|docx|xls|xlsx|ppt|pptx|zip)$/.test(body.key)) {
    throw badRequest('Objeto de quarentena inválido');
  }
  if (!body.key.startsWith(`quarantine/${principal.tenantId}/fotos/`)) {
    throw badRequest('Objeto de quarentena inválido');
  }
  const object = await c.env.MEDIA.get(body.key);
  if (!object) throw badRequest('Arquivo não encontrado');
  const mime = (object.httpMetadata?.contentType ?? '').toLowerCase();
  if (!isAllowedUpload(mime)) {
    throw badRequest('Tipo de arquivo não permitido');
  }
  if (object.size > maxUploadSize(mime)) {
    throw badRequest('Arquivo excede o limite permitido');
  }
  const filename = body.key.split('/').pop()!;
  const extension = `.${filename.split('.').pop()!.toLowerCase()}`;
  if (extensionFor(mime) !== extension) {
    throw badRequest('Tipo de arquivo inválido');
  }
  const destination = `tenants/${principal.tenantId}/fotos/${filename}`;
  await c.env.MEDIA.put(destination, object.body, {
    httpMetadata: object.httpMetadata,
  });
  await c.env.MEDIA.delete(body.key);
  return envelope(c, {
    relativePath: destination,
    size: object.size,
    processedAt: new Date().toISOString(),
    storage: 'r2',
    message: 'Arquivo enviado com sucesso.',
  });
});

fotosRoutes.get('/upload-status/:jobId', async (c) => {
  return envelope(c, {
    id: c.req.param('jobId'),
    state: 'completed',
    progress: 100,
    result: null,
  });
});

fotosRoutes.get('/:id', async (c) => {
  const row = await findFoto(c, c.req.param('id'));
  return envelope(c, row ? fotoDto(row) : null);
});

fotosRoutes.post('/', async (c) => {
  const principal = c.get('principal');
  await assertPhotoQuota(c, principal);
  const body = await parseBody(c, fotoSchema);
  const url = body.url.trim();
  if (!url) throw badRequest('url é obrigatória');
  if (!isTenantMediaPath(principal.tenantId, url)) {
    throw badRequest('Arquivo inválido.');
  }
  const id = crypto.randomUUID();
  const timestamp = now();
  const data = body.data ? new Date(body.data).getTime() : null;
  if (body.data && Number.isNaN(data)) throw badRequest('Data inválida.');
  await execute(
    c.env.DB,
    `INSERT INTO fotos (id, tenant_id, url, texto, album, tipo, file_name, data, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      id,
      principal.tenantId,
      url,
      body.texto?.trim() || null,
      body.album?.trim() || null,
      body.tipo,
      body.fileName?.trim() || null,
      data,
      timestamp,
      timestamp,
    ],
  );
  const row = (await findFoto(c, id))!;
  return envelope(c, {
    message: body.tipo === 'arquivo'
      ? 'Arquivo salvo com sucesso.'
      : 'Memória salva com sucesso.',
    ...fotoDto(row),
  });
});

fotosRoutes.put('/:id', async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(c, fotoSchema.partial());
  const sets: string[] = [];
  const params: unknown[] = [];
  if (body.url !== undefined) {
    const value = body.url.trim();
    if (!isTenantMediaPath(principal.tenantId, value)) {
      throw badRequest('Arquivo inválido.');
    }
    sets.push('url = ?');
    params.push(value);
  }
  if (body.tipo !== undefined) {
    sets.push('tipo = ?');
    params.push(body.tipo);
  }
  if (body.texto !== undefined) {
    sets.push('texto = ?');
    params.push(body.texto.trim() || null);
  }
  if (body.album !== undefined) {
    sets.push('album = ?');
    params.push(body.album.trim() || null);
  }
  if (body.fileName !== undefined) {
    sets.push('file_name = ?');
    params.push(body.fileName.trim() || null);
  }
  if (body.data !== undefined) {
    const value = new Date(body.data).getTime();
    if (Number.isNaN(value)) throw badRequest('Data inválida.');
    sets.push('data = ?');
    params.push(value);
  }
  if (sets.length) {
    sets.push('updated_at = ?');
    params.push(now(), principal.tenantId, c.req.param('id'));
    await execute(
      c.env.DB,
      `UPDATE fotos SET ${sets.join(', ')} WHERE tenant_id = ? AND id = ?`,
      params,
    );
  }
  const row = await findFoto(c, c.req.param('id'));
  return envelope(c, row ? { message: 'Memória atualizada.', ...fotoDto(row) } : null);
});

fotosRoutes.delete('/:id', async (c) => {
  const principal = c.get('principal');
  const row = await findFoto(c, c.req.param('id'));
  const result = await execute(c.env.DB, 'DELETE FROM fotos WHERE tenant_id = ? AND id = ?', [
    principal.tenantId,
    c.req.param('id'),
  ]);
  const ok = result.meta.changes === 1;
  if (ok && row?.url?.startsWith(`tenants/${principal.tenantId}/`)) {
    await c.env.MEDIA.delete(row.url).catch(() => undefined);
  }
  return envelope(c, {
    ok,
    message: row?.tipo === 'arquivo' ? 'Arquivo removido.' : 'Memória removida.',
  });
});

const uploadsRoutes = new Hono<AppEnv>();

uploadsRoutes.put('/:key{.+}', async (c) => {
  let key: string;
  try {
    key = decodeURIComponent(c.req.param('key'));
  } catch {
    throw badRequest('Caminho inválido');
  }
  if (
    !/^quarantine\/[A-Za-z0-9-]+\/fotos\/[A-Za-z0-9-]+\.(jpg|png|webp|gif|mp4|webm|pdf|txt|csv|doc|docx|xls|xlsx|ppt|pptx|zip)$/.test(
      key,
    )
  ) {
    throw badRequest('Caminho inválido');
  }
  const expires = Number(c.req.query('expires'));
  const signature = c.req.query('signature') ?? '';
  const timestamp = Math.floor(Date.now() / 1000);
  if (!Number.isFinite(expires) || expires < timestamp || expires > timestamp + 600) {
    throw badRequest('URL expirada.');
  }
  const secret = c.env.MEDIA_SIGNING_SECRET ?? `${c.env.JWT_SECRET}:uploads`;
  const expected = await hmacHex(secret, `${key}:${expires}`);
  if (!constantTimeEqual(expected, signature)) throw badRequest('Assinatura inválida.');
  const mime = (c.req.header('content-type') ?? '').toLowerCase();
  if (!isAllowedUpload(mime)) {
    throw badRequest('Tipo de arquivo não permitido');
  }
  const extension = `.${key.split('.').pop()!.toLowerCase()}`;
  if (extensionFor(mime) !== extension) {
    throw badRequest('Tipo de arquivo inválido');
  }
  const contentLength = Number(c.req.header('content-length') ?? '');
  const maxSize = maxUploadSize(mime);
  if (!Number.isFinite(contentLength) || contentLength <= 0) {
    throw badRequest('Tamanho do arquivo não informado.');
  }
  if (contentLength > maxSize) {
    throw badRequest('Arquivo excede o limite permitido');
  }
  const body = c.req.raw.body;
  if (!body) throw badRequest('Nenhum arquivo enviado');
  await c.env.MEDIA.put(key, body, {
    httpMetadata: { contentType: mime },
  });
  c.header('Cache-Control', 'no-store');
  return c.json({ ok: true, key });
});

export { fotosRoutes, uploadsRoutes };

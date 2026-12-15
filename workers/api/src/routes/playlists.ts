import { Hono } from 'hono';
import { z } from 'zod';
import type { AppEnv } from '../env';
import { authMiddleware, requireAccess } from '../auth';
import { badRequest, envelope, notFound, paginated, parseBody, queryInt } from '../http';
import { execute, iso, now, queryAll, queryOne } from '../db';
import { broadcastToTenant, syncTenantMusicRoom } from '../realtime-service';

interface PlaylistRow {
  id: string;
  name: string;
  created_at: number;
  updated_at: number;
  track_count?: number;
}

const playlistSchema = z.object({
  name: z.string().min(1).max(80),
});

export function defaultPlaylistId(tenantId: string): string {
  return `default-${tenantId}`;
}

export async function ensureDefaultPlaylist(
  env: AppEnv['Bindings'],
  tenantId: string,
): Promise<string> {
  const id = defaultPlaylistId(tenantId);
  const timestamp = now();
  await execute(
    env.DB,
    `INSERT OR IGNORE INTO playlists (id, tenant_id, name, created_at, updated_at)
     VALUES (?, ?, 'Nossa Playlist', ?, ?)`,
    [id, tenantId, timestamp, timestamp],
  );
  return id;
}

export async function resolvePlaylistId(
  env: AppEnv['Bindings'],
  tenantId: string,
  requested?: string | null,
): Promise<string> {
  const defaultId = await ensureDefaultPlaylist(env, tenantId);
  const value = requested?.trim();
  if (!value) return defaultId;
  const row = await queryOne<{ id: string }>(
    env.DB,
    'SELECT id FROM playlists WHERE tenant_id = ? AND id = ?',
    [tenantId, value],
  );
  if (!row) throw badRequest('Playlist não encontrada.');
  return row.id;
}

function playlistDto(row: PlaylistRow, tenantId: string) {
  return {
    id: row.id,
    name: row.name,
    trackCount: Number(row.track_count ?? 0),
    isDefault: row.id === defaultPlaylistId(tenantId),
    createdAt: iso(row.created_at),
    updatedAt: iso(row.updated_at),
  };
}

const findPlaylist = (env: AppEnv['Bindings'], tenantId: string, id: string) =>
  queryOne<PlaylistRow>(
    env.DB,
    `SELECT p.*, (SELECT COUNT(*) FROM musicas m WHERE m.tenant_id = p.tenant_id AND m.playlist_id = p.id) AS track_count
       FROM playlists p
      WHERE p.tenant_id = ? AND p.id = ?`,
    [tenantId, id],
  );

const playlistsRoutes = new Hono<AppEnv>();
playlistsRoutes.use('*', authMiddleware, requireAccess('playlist'));

playlistsRoutes.get('/', async (c) => {
  const principal = c.get('principal');
  await ensureDefaultPlaylist(c.env, principal.tenantId);
  const page = queryInt(c.req.query('page'), 1, 100000);
  const limit = Math.min(100, queryInt(c.req.query('limit'), 100, 100));
  const offset = (page - 1) * limit;
  const [rows, total] = await Promise.all([
    queryAll<PlaylistRow>(
      c.env.DB,
      `SELECT p.id, p.name, p.created_at, p.updated_at,
              (SELECT COUNT(*) FROM musicas m WHERE m.tenant_id = p.tenant_id AND m.playlist_id = p.id) AS track_count
         FROM playlists p
        WHERE p.tenant_id = ?
        ORDER BY p.created_at ASC, p.id ASC
        LIMIT ? OFFSET ?`,
      [principal.tenantId, limit, offset],
    ),
    queryOne<{ count: number }>(
      c.env.DB,
      'SELECT COUNT(*) AS count FROM playlists WHERE tenant_id = ?',
      [principal.tenantId],
    ),
  ]);
  const items = rows.map((row) => playlistDto(row, principal.tenantId));
  return envelope(c, paginated(items, total?.count ?? items.length, page, limit));
});

playlistsRoutes.post('/', async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(c, playlistSchema);
  const name = body.name.trim();
  if (!name) throw badRequest('Informe um nome para a playlist.');
  await ensureDefaultPlaylist(c.env, principal.tenantId);
  const id = crypto.randomUUID();
  const timestamp = now();
  await execute(
    c.env.DB,
    `INSERT INTO playlists (id, tenant_id, name, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?)`,
    [id, principal.tenantId, name, timestamp, timestamp],
  );
  const row = (await queryOne<PlaylistRow>(
    c.env.DB,
    'SELECT id, name, created_at, updated_at, 0 AS track_count FROM playlists WHERE id = ?',
    [id],
  ))!;
  const dto = playlistDto(row, principal.tenantId);
  await broadcastToTenant(c.env, principal.tenantId, 'playlists.changed', {
    action: 'created',
    item: dto,
  });
  return envelope(c, { message: 'Playlist criada.', ...dto });
});

playlistsRoutes.put('/:id', async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(c, playlistSchema);
  const name = body.name.trim();
  if (!name) throw badRequest('Informe um nome para a playlist.');
  const existing = await findPlaylist(c.env, principal.tenantId, c.req.param('id'));
  if (!existing) throw notFound('Playlist não encontrada.');
  await execute(
    c.env.DB,
    'UPDATE playlists SET name = ?, updated_at = ? WHERE tenant_id = ? AND id = ?',
    [name, now(), principal.tenantId, existing.id],
  );
  const row = (await findPlaylist(c.env, principal.tenantId, existing.id))!;
  const dto = playlistDto(row, principal.tenantId);
  await broadcastToTenant(c.env, principal.tenantId, 'playlists.changed', {
    action: 'updated',
    item: dto,
  });
  return envelope(c, { message: 'Playlist atualizada.', ...dto });
});

playlistsRoutes.delete('/:id', async (c) => {
  const principal = c.get('principal');
  const id = c.req.param('id');
  const existing = await findPlaylist(c.env, principal.tenantId, id);
  if (!existing) throw notFound('Playlist não encontrada.');
  if (existing.id === defaultPlaylistId(principal.tenantId)) {
    throw badRequest('A playlist padrão não pode ser removida.');
  }
  await execute(c.env.DB, 'DELETE FROM musicas WHERE tenant_id = ? AND playlist_id = ?', [
    principal.tenantId,
    existing.id,
  ]);
  await execute(c.env.DB, 'DELETE FROM playlists WHERE tenant_id = ? AND id = ?', [
    principal.tenantId,
    existing.id,
  ]);
  await broadcastToTenant(c.env, principal.tenantId, 'playlists.changed', {
    action: 'deleted',
    id: existing.id,
  });
  await syncTenantMusicRoom(c.env, principal.tenantId);
  return envelope(c, { ok: true, message: 'Playlist removida.' });
});

export { playlistsRoutes };

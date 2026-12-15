import type { Env } from './env';
import { execute, now, queryOne } from './db';
import { churchFileCategories, churchFiles, type ChurchFile } from './church-files';

const SYNC_KEY = 'church-content';
const SYNC_INTERVAL_MS = 12 * 60 * 60 * 1000;
const UPSTREAM_TIMEOUT_MS = 8000;
const UPSTREAM_HEADERS = {
  'user-agent': 'Mozilla/5.0 (compatible; Siao/1.0; +https://siao.fer.tec.br)',
};

interface ChurchSourceCheck {
  status: number | null;
  error: string | null;
  sizeLabel?: string;
  title?: string;
  description?: string;
  url?: string;
}

function decodeHtml(value: string): string {
  return value
    .replace(/&#(\d+);/g, (_match, code: string) =>
      String.fromCodePoint(Number.parseInt(code, 10)),
    )
    .replace(/&#x([0-9a-f]+);/gi, (_match, code: string) =>
      String.fromCodePoint(Number.parseInt(code, 16)),
    )
    .replace(/&nbsp;/gi, ' ')
    .replace(/&amp;/gi, '&')
    .replace(/&quot;/gi, '"')
    .replace(/&#39;|&apos;/gi, "'")
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/\s+/g, ' ')
    .trim();
}

function stripTags(value: string): string {
  return decodeHtml(value.replace(/<[^>]*>/g, ' '));
}

function extractMetaContent(html: string, key: string): string | null {
  const escaped = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const patterns = [
    new RegExp(
      `<meta[^>]+(?:name|property)=["']${escaped}["'][^>]*content=["']([^"']*)["']`,
      'i',
    ),
    new RegExp(
      `<meta[^>]+content=["']([^"']*)["'][^>]*(?:name|property)=["']${escaped}["']`,
      'i',
    ),
  ];
  for (const pattern of patterns) {
    const match = pattern.exec(html);
    if (match?.[1]) return decodeHtml(match[1]);
  }
  return null;
}

function extractPageTitle(html: string): string | null {
  const title =
    extractMetaContent(html, 'og:title') ??
    stripTags(/<title[^>]*>([\s\S]*?)<\/title>/i.exec(html)?.[1] ?? '');
  if (!title || title.length < 3 || title.length > 140) return null;
  if (/^(churchofjesuschrist\.org|the church of jesus christ)/i.test(title)) {
    return null;
  }
  return title;
}

function extractPageDescription(
  html: string,
  title: string | null,
): string | null {
  const description =
    extractMetaContent(html, 'og:description') ??
    extractMetaContent(html, 'description');
  if (!description || description.length < 20 || description.length > 320) {
    return null;
  }
  if (
    title &&
    description.toLocaleLowerCase('pt-BR') === title.toLocaleLowerCase('pt-BR')
  ) {
    return null;
  }
  return description;
}

function formatSize(bytes: number): string | null {
  if (!Number.isFinite(bytes) || bytes <= 0) return null;
  if (bytes >= 1024 * 1024) {
    const mb = bytes / (1024 * 1024);
    const digits = mb >= 10 ? 0 : 1;
    return `${mb.toFixed(digits).replace('.', ',')} MB`;
  }
  if (bytes >= 1024) return `${Math.max(1, Math.round(bytes / 1024))} KB`;
  return `${bytes} B`;
}

function sanitizeOfficialUrl(raw: string): string | null {
  try {
    const url = new URL(raw);
    if (url.protocol !== 'https:') return null;
    const host = url.hostname.toLowerCase();
    if (
      host !== 'www.churchofjesuschrist.org' &&
      host !== 'churchofjesuschrist.org' &&
      host !== 'assets.churchofjesuschrist.org'
    ) {
      return null;
    }
    url.hash = '';
    return url.toString();
  } catch {
    return null;
  }
}

async function checkChurchSource(file: ChurchFile): Promise<ChurchSourceCheck> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), UPSTREAM_TIMEOUT_MS);
  try {
    if (file.type === 'pdf') {
      const response = await fetch(file.url, {
        headers: {
          ...UPSTREAM_HEADERS,
          accept: 'application/pdf',
          range: 'bytes=0-0',
        },
        signal: controller.signal,
      });
      const status = response.status;
      if (!response.ok && status !== 206) {
        await response.body?.cancel().catch(() => undefined);
        return { status, error: `Upstream respondeu ${status}` };
      }
      let total: number | null = null;
      const contentRange = response.headers.get('content-range');
      if (contentRange) {
        const match = /bytes\s+\d+-\d+\/(\d+)/i.exec(contentRange);
        if (match) total = Number(match[1]);
      }
      if (!total && status === 200) {
        const length = Number(response.headers.get('content-length'));
        if (Number.isFinite(length) && length > 0) total = length;
      }
      await response.body?.cancel().catch(() => undefined);
      return {
        status,
        error: null,
        sizeLabel: total ? formatSize(total) ?? undefined : undefined,
        url: sanitizeOfficialUrl(response.url) ?? undefined,
      };
    }
    const response = await fetch(file.url, {
      headers: {
        ...UPSTREAM_HEADERS,
        accept: 'text/html,application/xhtml+xml',
      },
      signal: controller.signal,
    });
    const status = response.status;
    if (!response.ok) {
      return { status, error: `Upstream respondeu ${status}` };
    }
    const html = (await response.text()).slice(0, 500_000);
    const title = extractPageTitle(html);
    const description = extractPageDescription(html, title);
    return {
      status,
      error: null,
      ...(title ? { title } : {}),
      ...(description ? { description } : {}),
      ...(sanitizeOfficialUrl(response.url)
        ? { url: sanitizeOfficialUrl(response.url)! }
        : {}),
    };
  } catch (error) {
    return {
      status: null,
      error:
        error instanceof Error
          ? error.message
          : 'Falha ao consultar a fonte oficial',
    };
  } finally {
    clearTimeout(timeout);
  }
}

async function mapWithConcurrency<T, R>(
  items: T[],
  limit: number,
  worker: (item: T) => Promise<R>,
): Promise<R[]> {
  const results = new Array<R>(items.length);
  let cursor = 0;
  const runners = Array.from(
    { length: Math.min(limit, items.length) },
    async () => {
      while (cursor < items.length) {
        const index = cursor++;
        results[index] = await worker(items[index]);
      }
    },
  );
  await Promise.all(runners);
  return results;
}

async function writeSyncState(
  env: Env,
  status: string,
  error: string | null,
): Promise<void> {
  const timestamp = now();
  await execute(
    env.DB,
    `INSERT INTO content_sync_state (key, last_run_at, last_status, last_error, updated_at)
     VALUES (?, ?, ?, ?, ?)
     ON CONFLICT(key) DO UPDATE SET
       last_run_at = excluded.last_run_at,
       last_status = excluded.last_status,
       last_error = excluded.last_error,
       updated_at = excluded.updated_at`,
    [SYNC_KEY, timestamp, status, error, timestamp],
  );
}

export async function maybeSyncChurchContent(env: Env): Promise<void> {
  const state = await queryOne<{ last_run_at: number }>(
    env.DB,
    'SELECT last_run_at FROM content_sync_state WHERE key = ?',
    [SYNC_KEY],
  );
  if (state && now() - state.last_run_at < SYNC_INTERVAL_MS) return;
  await writeSyncState(env, 'running', null);
  try {
    const summary = await syncChurchContent(env);
    await execute(
      env.DB,
      `UPDATE content_sync_state
       SET last_status = 'ok', last_error = NULL, updated_at = ?
       WHERE key = ?`,
      [now(), SYNC_KEY],
    );
    console.log(
      JSON.stringify({
        level: 'info',
        message: 'Conteúdo da Igreja sincronizado',
        ...summary,
      }),
    );
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error(
      JSON.stringify({
        level: 'error',
        message: 'Falha ao sincronizar conteúdo da Igreja',
        error: message,
      }),
    );
    await execute(
      env.DB,
      `UPDATE content_sync_state
       SET last_status = 'error', last_error = ?, updated_at = ?
       WHERE key = ?`,
      [message.slice(0, 500), now(), SYNC_KEY],
    );
  }
}

export async function syncChurchContent(
  env: Env,
): Promise<{ albums: number; files: number }> {
  const timestamp = now();
  const albumStatements = churchFileCategories.map((category, index) =>
    env.DB.prepare(
      `INSERT INTO church_albums (id, label, sort_order, active, created_at, updated_at)
       VALUES (?, ?, ?, 1, ?, ?)
       ON CONFLICT(id) DO UPDATE SET
         label = excluded.label,
         sort_order = excluded.sort_order,
         active = 1,
         updated_at = excluded.updated_at`,
    ).bind(
      category.id,
      category.label,
      (index + 1) * 10,
      timestamp,
      timestamp,
    ),
  );
  const fileStatements = churchFiles.map((file, index) =>
    env.DB.prepare(
      `INSERT INTO church_files
         (id, title, description, album_id, type, url, size_label, sort_order, active, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)
       ON CONFLICT(id) DO UPDATE SET
         title = excluded.title,
         description = excluded.description,
         album_id = excluded.album_id,
         type = excluded.type,
         url = excluded.url,
         size_label = COALESCE(excluded.size_label, church_files.size_label),
         sort_order = excluded.sort_order,
         active = 1,
         updated_at = excluded.updated_at`,
    ).bind(
      file.id,
      file.title,
      file.description,
      file.category,
      file.type,
      file.url,
      file.sizeLabel ?? null,
      (index + 1) * 10,
      timestamp,
      timestamp,
    ),
  );
  await env.DB.batch([...albumStatements, ...fileStatements]);

  const checks = await mapWithConcurrency(churchFiles, 4, async (file) => ({
    file,
    check: await checkChurchSource(file),
  }));
  const checkedAt = now();
  const refreshStatements = checks.map(({ file, check }) => {
    const updates = [
      'last_checked_at = ?',
      'last_status = ?',
      'last_error = ?',
      'updated_at = ?',
    ];
    const params: unknown[] = [
      checkedAt,
      check.status,
      check.error,
      checkedAt,
    ];
    if (check.sizeLabel) {
      updates.push('size_label = ?');
      params.push(check.sizeLabel);
    }
    if (check.title) {
      updates.push('title = ?');
      params.push(check.title);
    }
    if (check.description) {
      updates.push('description = ?');
      params.push(check.description);
    }
    if (check.url) {
      updates.push('url = ?');
      params.push(check.url);
    }
    params.push(file.id);
    return env.DB.prepare(
      `UPDATE church_files SET ${updates.join(', ')} WHERE id = ?`,
    ).bind(...params);
  });
  if (refreshStatements.length) {
    await env.DB.batch(refreshStatements);
  }
  return { albums: churchFileCategories.length, files: churchFiles.length };
}

import type { Env } from './env';
import { hmacHex } from './hmac';

export function canSignMedia(env: Env): boolean {
  return Boolean(env.MEDIA_BASE_URL && env.MEDIA_SIGNING_SECRET);
}

export function isTenantMediaPath(tenantId: string, path: string | null | undefined): path is string {
  if (!path || path.length > 512 || path.startsWith('/')) return false;
  if (path.includes('..') || path.includes('\\') || path.includes('//')) return false;
  if (!/^[A-Za-z0-9._/-]+$/.test(path)) return false;
  return path.startsWith(`tenants/${tenantId}/`);
}

export async function signedMediaUrl(env: Env, key: string, expiresIn = 300): Promise<string | null> {
  if (!canSignMedia(env)) return null;
  const expires = Math.floor(Date.now() / 1000) + expiresIn;
  const signature = await hmacHex(env.MEDIA_SIGNING_SECRET!, `${key}:${expires}`);
  return `${env.MEDIA_BASE_URL!.replace(/\/$/, '')}/${key}?expires=${expires}&signature=${signature}`;
}

export async function serveMedia(env: Env, key: string): Promise<Response> {
  const object = await env.MEDIA.get(key);
  if (!object) {
    return new Response(JSON.stringify({ ok: false, message: 'Arquivo não encontrado.' }), {
      status: 404,
      headers: { 'content-type': 'application/json' },
    });
  }
  const headers = new Headers();
  object.writeHttpMetadata(headers);
  headers.set('etag', object.httpEtag);
  headers.set('content-length', String(object.size));
  headers.set('cache-control', 'private, max-age=300');
  headers.set('content-disposition', 'inline');
  headers.set('x-content-type-options', 'nosniff');
  headers.set('cross-origin-resource-policy', 'cross-origin');
  return new Response(object.body as ReadableStream, { headers });
}

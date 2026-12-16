import type { Context } from 'hono';
import type { ContentfulStatusCode } from 'hono/utils/http-status';
import type { ZodType } from 'zod';
import type { AppEnv } from './env';

export class ApiError extends Error {
  constructor(
    public readonly status: ContentfulStatusCode,
    message: string,
    public readonly code = 'HttpException',
  ) {
    super(message);
    this.name = code;
  }
}

export const badRequest = (message: string) => new ApiError(400, message, 'BadRequestException');
export const unauthorized = (message = 'Autenticação obrigatória') =>
  new ApiError(401, message, 'UnauthorizedException');
export const forbidden = (message: string) => new ApiError(403, message, 'ForbiddenException');
export const notFound = (message: string) => new ApiError(404, message, 'NotFoundException');
export const conflict = (message: string) => new ApiError(409, message, 'ConflictException');
export const unavailable = (message: string) =>
  new ApiError(503, message, 'ServiceUnavailableException');

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

export function envelope<T>(
  c: Context<AppEnv>,
  body: T,
  defaultMessage = 'Requisição concluída.',
) {
  c.header('Cache-Control', 'no-store');
  let message = defaultMessage;
  let data: unknown = body;
  if (isPlainObject(body) && typeof body.message === 'string' && body.message.trim()) {
    message = body.message;
    const { message: _message, ...rest } = body;
    data = rest;
  }
  return c.json({
    ok: true,
    message,
    data,
    timestamp: new Date().toISOString(),
  });
}

const DEFAULT_BODY_LIMIT_BYTES = 512 * 1024;

export async function readTextLimited(
  c: Context<AppEnv>,
  maxBytes = DEFAULT_BODY_LIMIT_BYTES,
): Promise<string> {
  const contentLength = Number(c.req.header('content-length') ?? '');
  if (Number.isFinite(contentLength) && contentLength > maxBytes) {
    throw new ApiError(413, 'Corpo da requisição muito grande.', 'PayloadTooLargeException');
  }
  const body = c.req.raw.body;
  if (!body) return '';
  const reader = body.getReader();
  const decoder = new TextDecoder();
  let total = 0;
  let text = '';
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > maxBytes) {
        await reader.cancel().catch(() => undefined);
        throw new ApiError(413, 'Corpo da requisição muito grande.', 'PayloadTooLargeException');
      }
      text += decoder.decode(value, { stream: true });
    }
    text += decoder.decode();
    return text;
  } finally {
    try {
      reader.releaseLock();
    } catch {
      // Leitor já encerrado.
    }
  }
}

export function assertContentLength(c: Context<AppEnv>, maxBytes: number): void {
  const header = c.req.header('content-length');
  if (!header) {
    throw badRequest('Tamanho do conteúdo não informado.');
  }
  const contentLength = Number(header);
  if (!Number.isFinite(contentLength) || contentLength < 0) {
    throw badRequest('Tamanho do conteúdo inválido.');
  }
  if (contentLength > maxBytes) {
    throw new ApiError(413, 'Conteúdo excede o limite permitido.', 'PayloadTooLargeException');
  }
}

export function isSafeAppUrl(value: unknown): boolean {
  if (typeof value !== 'string') return false;
  const url = value.trim();
  if (!url || url.length > 500) return false;
  if (!url.startsWith('/') || url.startsWith('//') || url.includes('\\')) return false;
  return !/[\u0000-\u001f\u007f]/.test(url);
}

export function safeAppUrl(value: unknown, fallback = '/'): string {
  return isSafeAppUrl(value) ? (value as string).trim() : fallback;
}

export function runInBackground(c: Context<AppEnv>, promise: Promise<unknown>): void {
  const safe = promise.catch((error) => {
    console.error(
      JSON.stringify({
        level: 'error',
        message: 'Tarefa em segundo plano falhou',
        error: error instanceof Error ? error.message : String(error),
      }),
    );
  });
  try {
    c.executionCtx.waitUntil(safe);
  } catch {
    void safe;
  }
}

export async function parseBody<T>(
  c: Context<AppEnv>,
  schema: ZodType<T>,
  maxBytes = DEFAULT_BODY_LIMIT_BYTES,
): Promise<T> {
  let raw: unknown;
  try {
    const text = await readTextLimited(c, maxBytes);
    raw = text ? JSON.parse(text) : null;
  } catch (error) {
    if (error instanceof ApiError) throw error;
    throw badRequest('Corpo da requisição inválido.');
  }
  const result = schema.safeParse(raw);
  if (!result.success) {
    throw badRequest(result.error.issues.map((issue) => issue.message).join(', '));
  }
  return result.data;
}

export function queryInt(value: string | undefined, fallback: number, max: number): number {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 1) return fallback;
  return Math.min(Math.floor(parsed), max);
}

export function paginated<T>(
  items: T[],
  total: number,
  page: number,
  limit: number,
): { items: T[]; page: number; limit: number; total: number; pages: number } {
  return {
    items,
    page,
    limit,
    total,
    pages: Math.max(1, Math.ceil(total / limit)),
  };
}

export function errorResponse(
  c: Context<AppEnv>,
  error: unknown,
): Response {
  const status = error instanceof ApiError ? error.status : 500;
  const message =
    error instanceof ApiError ? error.message : 'Erro interno no servidor.';
  const name = error instanceof ApiError ? error.code : 'InternalServerError';
  if (status >= 500) {
    console.error(
      JSON.stringify({
        level: 'error',
        message: error instanceof Error ? error.message : String(error),
        name: error instanceof Error ? error.name : 'InternalServerError',
        stack: error instanceof Error ? error.stack : undefined,
        path: c.req.path,
        requestId: c.get('requestId'),
      }),
    );
  }
  c.header('Cache-Control', 'no-store');
  return c.json(
    {
      ok: false,
      message,
      error: name,
      statusCode: status,
      timestamp: new Date().toISOString(),
    },
    status,
  );
}

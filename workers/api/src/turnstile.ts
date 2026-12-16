import type { Env } from './env';
import { badRequest } from './http';

export async function verifyTurnstile(
  env: Env,
  token: string | undefined,
  ip: string | undefined,
  options: { required: boolean; action?: string },
): Promise<void> {
  if (!env.TURNSTILE_SECRET) {
    if (options.required) throw badRequest('Verificação anti-bot não configurada.');
    return;
  }
  if (!token?.trim()) {
    // Quando o segredo está configurado, a verificação é obrigatória.
    throw badRequest('Confirme que você não é um robô.');
  }
  const body = new FormData();
  body.set('secret', env.TURNSTILE_SECRET);
  body.set('response', token.trim());
  if (ip) body.set('remoteip', ip);
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 6000);
  let response: Response;
  try {
    response = await fetch(
      'https://challenges.cloudflare.com/turnstile/v0/siteverify',
      { method: 'POST', body, signal: controller.signal },
    );
  } catch {
    throw badRequest('Não foi possível validar a verificação anti-bot.');
  } finally {
    clearTimeout(timeout);
  }
  if (!response.ok) throw badRequest('Não foi possível validar a verificação anti-bot.');
  let result: {
    success?: boolean;
    action?: string;
    'error-codes'?: string[];
  };
  try {
    result = (await response.json()) as typeof result;
  } catch {
    throw badRequest('Não foi possível validar a verificação anti-bot.');
  }
  if (!result.success || (options.action && result.action !== options.action)) {
    throw badRequest('Não foi possível validar a verificação anti-bot.');
  }
}

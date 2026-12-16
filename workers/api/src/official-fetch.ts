const OFFICIAL_CHURCH_HOSTS = new Set([
  'www.churchofjesuschrist.org',
  'churchofjesuschrist.org',
  'assets.churchofjesuschrist.org',
]);

export function isOfficialChurchHost(hostname: string): boolean {
  return OFFICIAL_CHURCH_HOSTS.has(hostname.toLowerCase());
}

export interface OfficialFetchOptions {
  headers?: Record<string, string>;
  timeoutMs?: number;
  maxRedirects?: number;
  allowedHosts?: (hostname: string) => boolean;
}

/**
 * Busca conteúdo oficial seguindo redirecionamentos manualmente, validando
 * cada destino para evitar SSRF por redirecionamento.
 */
export async function fetchOfficial(
  rawUrl: string,
  options: OfficialFetchOptions = {},
): Promise<Response> {
  const allowed = options.allowedHosts ?? isOfficialChurchHost;
  const maxRedirects = options.maxRedirects ?? 3;
  let current = new URL(rawUrl);
  if (current.protocol !== 'https:' || current.username || current.password) {
    throw new Error('Endereço oficial inválido.');
  }
  for (let redirects = 0; redirects <= maxRedirects; redirects += 1) {
    if (!allowed(current.hostname)) {
      throw new Error('Host oficial inválido.');
    }
    const controller = new AbortController();
    const timeout = setTimeout(
      () => controller.abort(),
      options.timeoutMs ?? 10_000,
    );
    let response: Response;
    try {
      response = await fetch(current.toString(), {
        headers: options.headers,
        redirect: 'manual',
        signal: controller.signal,
      });
    } finally {
      clearTimeout(timeout);
    }
    if ([301, 302, 303, 307, 308].includes(response.status)) {
      const location = response.headers.get('location');
      await response.body?.cancel().catch(() => undefined);
      if (!location) return response;
      const next = new URL(location, current);
      if (next.protocol !== 'https:' || next.username || next.password) {
        throw new Error('Redirecionamento oficial inválido.');
      }
      current = next;
      continue;
    }
    return response;
  }
  throw new Error('Muitos redirecionamentos.');
}

export async function readTextLimited(
  response: Response,
  maxBytes: number,
): Promise<string> {
  if (!response.body) return '';
  const reader = response.body.getReader();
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
        throw new Error('Resposta oficial grande demais.');
      }
      text += decoder.decode(value, { stream: true });
    }
    text += decoder.decode();
    return text;
  } finally {
    try {
      reader.releaseLock();
    } catch {
      // leitor já encerrado
    }
  }
}

export async function fetchOfficialText(
  url: string,
  options: OfficialFetchOptions & { maxBytes?: number } = {},
): Promise<string> {
  const response = await fetchOfficial(url, options);
  if (!response.ok) {
    await response.body?.cancel().catch(() => undefined);
    throw new Error(`Upstream respondeu ${response.status}`);
  }
  return readTextLimited(response, options.maxBytes ?? 2_000_000);
}

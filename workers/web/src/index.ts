import api, { TenantRealtime, RateLimiter } from '../../api/src/index';
import type { Env as ApiEnv } from '../../api/src/env';

export { TenantRealtime, RateLimiter };

interface Env extends ApiEnv {
  ASSETS: Fetcher;
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    if (
      url.pathname === '/api' ||
      url.pathname.startsWith('/api/') ||
      url.pathname === '/ws'
    ) {
      return api.fetch(request, env, ctx);
    }

    // The app used to live under /app. Keep old links working.
    if (url.pathname === '/app' || url.pathname.startsWith('/app/')) {
      return Response.redirect(new URL('/', url).toString(), 308);
    }

    // O cadastro fica no app Flutter com roteamento por hash. A rota antiga
    // /cadastro continua funcionando e preserva o token do convite.
    if (url.pathname === '/cadastro' || url.pathname === '/cadastro/') {
      const suffix = new URLSearchParams(url.search).toString();
      return Response.redirect(
        new URL(`/#/criar-familia${suffix ? `?${suffix}` : ''}`, url).toString(),
        308,
      );
    }

    // The landing is the Flutter app at the root; legal pages are Flutter
    // routes. These redirects preserve the old clean URLs.
    if (url.pathname === '/termos' || url.pathname === '/termos/') {
      return Response.redirect(new URL('/#/termos', url).toString(), 308);
    }
    if (
      url.pathname === '/privacidade' ||
      url.pathname === '/privacidade/'
    ) {
      return Response.redirect(new URL('/#/privacidade', url).toString(), 308);
    }

    // The old Jaspr SEO snapshot is no longer a public page.
    if (url.pathname === '/seo' || url.pathname.startsWith('/seo/')) {
      return new Response('Not found', { status: 404 });
    }

    // Everything else is a static asset: the prerendered index.html, its
    // assets and the Flutter bundle.
    const response = await env.ASSETS.fetch(request);
    let cacheControl: string | null = null;
    if (url.pathname === '/' || url.pathname === '/index.html') {
      cacheControl = 'no-cache, must-revalidate';
    } else if (
      url.pathname === '/flutter_bootstrap.js' ||
      url.pathname === '/flutter_service_worker.js'
    ) {
      cacheControl = 'no-cache, must-revalidate';
    } else if (/^\/main\.dart\.[0-9a-f]{8,}\.js$/.test(url.pathname)) {
      cacheControl = 'public, max-age=31536000, immutable';
    } else if (url.pathname.startsWith('/assets/')) {
      cacheControl = 'public, max-age=31536000, immutable';
    }
    if (cacheControl) {
      const headers = new Headers(response.headers);
      headers.set('Cache-Control', cacheControl);
      return new Response(response.body, {
        status: response.status,
        statusText: response.statusText,
        headers,
      });
    }
    return response;
  },
  async queue(batch: MessageBatch<unknown>, env: Env, ctx: ExecutionContext): Promise<void> {
    return api.queue(batch, env);
  },
  async scheduled(
    controller: ScheduledController,
    env: Env,
    ctx: ExecutionContext,
  ): Promise<void> {
    return api.scheduled(controller, env, ctx);
  },
} satisfies ExportedHandler<Env>;

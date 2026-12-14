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
    return env.ASSETS.fetch(request);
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

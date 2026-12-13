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

    // The Flutter app lives under /app/. Old links without the trailing slash
    // are sent to the app directory, whose index.html starts the app.
    if (url.pathname === '/app') {
      return Response.redirect(new URL('/app/', url).toString(), 308);
    }
    if (url.pathname === '/termos' || url.pathname === '/termos/') {
      return Response.redirect(new URL('/app/#/termos', url).toString(), 308);
    }
    if (
      url.pathname === '/privacidade' ||
      url.pathname === '/privacidade/'
    ) {
      return Response.redirect(
        new URL('/app/#/privacidade', url).toString(),
        308,
      );
    }
    // The landing used to be exposed under /seo/ while Flutter owned the root.
    // It is now the root itself, so the old path must not exist.
    if (url.pathname === '/seo' || url.pathname.startsWith('/seo/')) {
      return new Response('Not found', { status: 404 });
    }

    // Everything else is a static asset: the landing at the root and the
    // Flutter app under /app/.
    return env.ASSETS.fetch(request);
  },
  async queue(batch: MessageBatch<unknown>, env: Env): Promise<void> {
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

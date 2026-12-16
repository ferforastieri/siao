import { Hono } from 'hono';
import { z } from 'zod';
import type { AppEnv } from '../env';
import {
  authMiddleware,
  demoRestricted,
  isTenantAdmin,
  requireTenantAdmin,
} from '../auth';
import {
  badRequest,
  envelope,
  isSafeAppUrl,
  notFound,
  paginated,
  parseBody,
  queryInt,
} from '../http';
import { execute, jsonArray, now, queryAll, queryOne } from '../db';
import { broadcastToTenant } from '../realtime-service';
import { sendNotification } from '../jobs';
import { isAllowedWebPushEndpoint } from '../push-endpoint';

interface NotificationRow {
  id: string;
  title: string;
  body: string;
  url: string;
  icon: string | null;
  type: string;
  read_by: string;
  created_at: number;
}

function notificationDto(row: NotificationRow, userId?: string) {
  return {
    id: row.id,
    title: row.title,
    body: row.body,
    url: row.url,
    icon: row.icon,
    type: row.type,
    read: userId ? jsonArray(row.read_by).includes(userId) : false,
    at: row.created_at,
  };
}

const notificationUrlSchema = z.string().max(500).optional();

function notificationUrl(value: string | undefined): string {
  if (value === undefined || value.trim() === '') return '/';
  const url = value.trim();
  if (!isSafeAppUrl(url)) throw badRequest('URL da notificação inválida.');
  return url;
}

const notificationSchema = z.object({
  title: z.string().max(160),
  body: z.string().max(1000).optional(),
  url: notificationUrlSchema,
  icon: z.string().max(500).optional(),
  type: z.enum(['manual', 'push', 'chat', 'location', 'letter', 'system']).optional(),
});



const notificationsRoutes = new Hono<AppEnv>();
notificationsRoutes.use('*', authMiddleware);

notificationsRoutes.get('/', async (c) => {
  const principal = c.get('principal');
  const page = queryInt(c.req.query('page'), 1, 100000);
  const limit = Math.min(100, queryInt(c.req.query('limit'), 30, 100));
  const type = c.req.query('type');
  const filter = type && ['manual', 'push', 'chat', 'location', 'letter', 'system'].includes(type)
    ? ' AND type = ?'
    : '';
  const params = type && filter ? [principal.tenantId, type] : [principal.tenantId];
  const [rows, total] = await Promise.all([
    queryAll<NotificationRow>(
      c.env.DB,
      `SELECT id, title, body, url, icon, type, read_by, MAX(created_at) AS created_at
         FROM notifications
        WHERE tenant_id = ?${filter}
        GROUP BY title, body, url, type
        ORDER BY created_at DESC LIMIT ? OFFSET ?`,
      [...params, limit, (page - 1) * limit],
    ),
    queryOne<{ count: number }>(
      c.env.DB,
      `SELECT COUNT(*) AS count FROM (
         SELECT 1 FROM notifications WHERE tenant_id = ?${filter} GROUP BY title, body, url, type
       )`,
      params,
    ),
  ]);
  return envelope(
    c,
    paginated(
      rows.map((row) => notificationDto(row, principal.id)),
      total?.count ?? 0,
      page,
      limit,
    ),
  );
});

notificationsRoutes.post('/subscribe', demoRestricted, async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(
    c,
    z.object({
      subscription: z
        .object({
          token: z.string().max(4096),
          platform: z.enum(['web', 'android', 'ios', 'unknown']).optional(),
        })
        .optional(),
      webPush: z
        .object({
          endpoint: z.string().max(1000),
          keys: z.object({
            p256dh: z.string().max(200),
            auth: z.string().max(200),
          }),
        })
        .optional(),
      userAgent: z.string().max(500).optional(),
    }),
  );
  const userAgent = (body.userAgent ?? c.req.header('user-agent') ?? '').slice(0, 500) || null;
  if (body.webPush) {
    const { endpoint, keys } = body.webPush;
    if (
      !isAllowedWebPushEndpoint(endpoint) ||
      !keys.p256dh ||
      !keys.auth
    ) {
      throw badRequest('Inscrição inválida.');
    }
    const existing = await queryOne<{ id: string }>(
      c.env.DB,
      'SELECT id FROM push_subscriptions WHERE endpoint = ?',
      [endpoint],
    );
    if (existing) {
      await execute(
        c.env.DB,
        `UPDATE push_subscriptions
            SET tenant_id = ?, user_id = ?, p256dh = ?, auth = ?, kind = 'webpush',
                platform = 'web', user_agent = ?
          WHERE id = ?`,
        [principal.tenantId, principal.id, keys.p256dh, keys.auth, userAgent, existing.id],
      );
    } else {
      await trimDeviceSubscriptions(c.env.DB, principal.tenantId, principal.id);
      await execute(
        c.env.DB,
        `INSERT INTO push_subscriptions (id, tenant_id, endpoint, p256dh, auth, kind, user_id, platform, user_agent, created_at)
         VALUES (?, ?, ?, ?, ?, 'webpush', ?, 'web', ?, ?)`,
        [
          crypto.randomUUID(),
          principal.tenantId,
          endpoint,
          keys.p256dh,
          keys.auth,
          principal.id,
          userAgent,
          now(),
        ],
      );
    }
  }
  if (body.subscription) {
    const token = body.subscription.token.trim();
    if (!token || /[\u0000-\u001f\u007f]/.test(token)) {
      throw badRequest('Inscrição inválida.');
    }
    const existing = await queryOne<{ id: string }>(
      c.env.DB,
      'SELECT id FROM push_subscriptions WHERE tenant_id = ? AND fcm_token = ?',
      [principal.tenantId, token],
    );
    if (existing) {
      await execute(
        c.env.DB,
        `UPDATE push_subscriptions
            SET user_id = ?, platform = ?, user_agent = ?, kind = 'fcm'
          WHERE id = ?`,
        [
          principal.id,
          body.subscription.platform ?? 'unknown',
          userAgent,
          existing.id,
        ],
      );
    } else {
      await trimDeviceSubscriptions(c.env.DB, principal.tenantId, principal.id);
      await execute(
        c.env.DB,
        `INSERT INTO push_subscriptions (id, tenant_id, fcm_token, kind, user_id, platform, user_agent, created_at)
         VALUES (?, ?, ?, 'fcm', ?, ?, ?, ?)`,
        [
          crypto.randomUUID(),
          principal.tenantId,
          token,
          principal.id,
          body.subscription.platform ?? 'unknown',
          userAgent,
          now(),
        ],
      );
    }
  }
  if (!body.webPush && !body.subscription) throw badRequest('Inscrição inválida.');
  return envelope(c, { ok: true, message: 'Notificações ativadas.' });
});

const maxSubscriptionsPerUser = 20;

async function trimDeviceSubscriptions(
  db: D1Database,
  tenantId: string,
  userId: string,
): Promise<void> {
  const row = await queryOne<{ count: number }>(
    db,
    'SELECT COUNT(*) AS count FROM push_subscriptions WHERE tenant_id = ? AND user_id = ?',
    [tenantId, userId],
  );
  const excess = (row?.count ?? 0) - (maxSubscriptionsPerUser - 1);
  if (excess <= 0) return;
  await execute(
    db,
    `DELETE FROM push_subscriptions WHERE id IN (
       SELECT id FROM push_subscriptions
        WHERE tenant_id = ? AND user_id = ?
        ORDER BY created_at ASC LIMIT ?
     )`,
    [tenantId, userId, excess],
  );
}

notificationsRoutes.post('/unsubscribe', async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(
    c,
    z.object({
      token: z.string().max(4096).optional(),
      endpoint: z.string().max(1000).optional(),
    }),
  );
  if (body.endpoint) {
    await execute(
      c.env.DB,
      'DELETE FROM push_subscriptions WHERE tenant_id = ? AND endpoint = ?',
      [principal.tenantId, body.endpoint],
    );
  }
  if (body.token) {
    await execute(
      c.env.DB,
      'DELETE FROM push_subscriptions WHERE tenant_id = ? AND fcm_token = ?',
      [principal.tenantId, body.token],
    );
  }
  return envelope(c, { ok: true, message: 'Notificações desativadas.' });
});

notificationsRoutes.delete('/', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  await execute(c.env.DB, 'DELETE FROM notifications WHERE tenant_id = ?', [principal.tenantId]);
  await broadcastToTenant(c.env, principal.tenantId, 'notifications.cleared', null);
  return envelope(c, { ok: true, message: 'Notificações limpas.' });
});

notificationsRoutes.patch('/read-all', async (c) => {
  const principal = c.get('principal');
  const result = await execute(
    c.env.DB,
    `UPDATE notifications
        SET read_by = json_insert(read_by, '$[#]', ?)
      WHERE tenant_id = ?
        AND NOT EXISTS (SELECT 1 FROM json_each(read_by) WHERE value = ?)`,
    [principal.id, principal.tenantId, principal.id],
  );
  return envelope(c, {
    ok: true,
    count: result.meta.changes ?? 0,
    message: 'Notificações lidas.',
  });
});

notificationsRoutes.get('/scheduled/list', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  const page = queryInt(c.req.query('page'), 1, 100000);
  const limit = Math.min(100, queryInt(c.req.query('limit'), 30, 100));
  const status = c.req.query('status');
  const filter = status ? ' AND status = ?' : '';
  const params = status ? [principal.tenantId, status] : [principal.tenantId];
  const [rows, total] = await Promise.all([
    queryAll<{
      id: string;
      title: string;
      body: string;
      url: string;
      scheduled_at: number;
      status: string;
      sent_at: number | null;
      error: string | null;
      created_at: number;
    }>(
      c.env.DB,
      `SELECT * FROM scheduled_notifications WHERE tenant_id = ?${filter}
       ORDER BY scheduled_at DESC LIMIT ? OFFSET ?`,
      [...params, limit, (page - 1) * limit],
    ),
    queryOne<{ count: number }>(
      c.env.DB,
      `SELECT COUNT(*) AS count FROM scheduled_notifications WHERE tenant_id = ?${filter}`,
      params,
    ),
  ]);
  return envelope(
    c,
    paginated(
      rows.map((row) => ({
        id: row.id,
        title: row.title,
        body: row.body,
        url: row.url,
        scheduledAt: new Date(row.scheduled_at).toISOString(),
        status: row.status,
        sentAt: row.sent_at ? new Date(row.sent_at).toISOString() : null,
        error: row.error,
        createdAt: new Date(row.created_at).toISOString(),
      })),
      total?.count ?? 0,
      page,
      limit,
    ),
  );
});

notificationsRoutes.post('/schedule', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(
    c,
    z.object({
      title: z.string().max(160),
      body: z.string().max(1000).optional(),
      url: notificationUrlSchema,
      scheduledAt: z.string().max(64),
    }),
  );
  const title = body.title.trim();
  if (!title) throw badRequest('title é obrigatório');
  const url = notificationUrl(body.url);
  const scheduledAt = new Date(body.scheduledAt);
  if (Number.isNaN(scheduledAt.getTime())) throw badRequest('scheduledAt inválido');
  if (scheduledAt.getTime() <= Date.now()) throw badRequest('scheduledAt deve ser no futuro');
  const id = crypto.randomUUID();
  const timestamp = now();
  await execute(
    c.env.DB,
    `INSERT INTO scheduled_notifications (id, tenant_id, title, body, url, scheduled_at, status, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, 'pending', ?, ?)`,
    [
      id,
      principal.tenantId,
      title,
      body.body?.trim().slice(0, 1000) ?? '',
      url,
      scheduledAt.getTime(),
      timestamp,
      timestamp,
    ],
  );
  const payload = {
    id,
    scheduledAt: scheduledAt.toISOString(),
    delayMs: scheduledAt.getTime() - Date.now(),
  };
  await broadcastToTenant(
    c.env,
    principal.tenantId,
    'notifications.scheduled.changed',
    payload,
  );
  return envelope(c, { message: 'Notificação agendada.', ...payload });
});

notificationsRoutes.post('/send', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(
    c,
    z.object({
      title: z.string().max(160),
      body: z.string().max(1000).optional(),
      url: notificationUrlSchema,
    }),
  );
  const title = body.title.trim();
  if (!title) throw badRequest('title é obrigatório');
  const url = notificationUrl(body.url);
  const row = await sendNotification(c.env, principal.tenantId, {
    title,
    body: body.body?.trim().slice(0, 1000),
    url,
    type: 'push',
  });
  return envelope(c, {
    message: 'Notificação enviada.',
    ...notificationDto(row, principal.id),
    sent: row.sent,
  });
});

notificationsRoutes.delete('/scheduled/:id', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  const result = await execute(
    c.env.DB,
    'DELETE FROM scheduled_notifications WHERE tenant_id = ? AND id = ?',
    [principal.tenantId, c.req.param('id')],
  );
  const ok = result.meta.changes === 1;
  if (ok) {
    await broadcastToTenant(c.env, principal.tenantId, 'notifications.scheduled.changed', {
      id: c.req.param('id'),
      deleted: true,
    });
  }
  return envelope(c, { ok, message: 'Agendamento removido.' });
});

notificationsRoutes.patch('/:id/read', async (c) => {
  const principal = c.get('principal');
  const id = c.req.param('id');
  await execute(
    c.env.DB,
    `UPDATE notifications
        SET read_by = json_insert(read_by, '$[#]', ?)
      WHERE tenant_id = ? AND id = ?
        AND NOT EXISTS (SELECT 1 FROM json_each(read_by) WHERE value = ?)`,
    [principal.id, principal.tenantId, id, principal.id],
  );
  const row = await queryOne<NotificationRow>(
    c.env.DB,
    'SELECT * FROM notifications WHERE tenant_id = ? AND id = ?',
    [principal.tenantId, id],
  );
  if (!row) throw notFound('Notificação não encontrada');
  return envelope(c, { message: 'Notificação lida.', ...notificationDto(row, principal.id) });
});

notificationsRoutes.get('/:id', requireTenantAdmin, async (c) => {
  const principal = c.get('principal');
  const row = await queryOne<NotificationRow>(
    c.env.DB,
    'SELECT * FROM notifications WHERE tenant_id = ? AND id = ?',
    [principal.tenantId, c.req.param('id')],
  );
  if (!row) throw notFound('Notificação não encontrada');
  return envelope(c, notificationDto(row, principal.id));
});

notificationsRoutes.post('/', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(c, notificationSchema);
  const title = body.title?.trim();
  if (!title) throw badRequest('title é obrigatório');
  const url = notificationUrl(body.url);
  const id = crypto.randomUUID();
  const timestamp = now();
  await execute(
    c.env.DB,
    `INSERT INTO notifications (id, tenant_id, title, body, url, icon, type, read_by, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, '[]', ?)`,
    [
      id,
      principal.tenantId,
      title,
      body.body?.trim().slice(0, 1000) ?? '',
      url,
      body.icon ?? null,
      body.type ?? 'manual',
      timestamp,
    ],
  );
  const row = (await queryOne<NotificationRow>(
    c.env.DB,
    'SELECT * FROM notifications WHERE id = ?',
    [id],
  ))!;
  const dto = notificationDto(row, principal.id);
  await broadcastToTenant(c.env, principal.tenantId, 'notifications.created', dto);
  return envelope(c, { message: 'Notificação salva.', ...dto });
});

notificationsRoutes.patch('/:id', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  const body = await parseBody(c, notificationSchema.partial());
  const sets: string[] = [];
  const params: unknown[] = [];
  if (body.title !== undefined) {
    const title = body.title.trim();
    if (!title) throw badRequest('title é obrigatório');
    sets.push('title = ?');
    params.push(title);
  }
  if (body.body !== undefined) {
    sets.push('body = ?');
    params.push(body.body.trim().slice(0, 1000));
  }
  if (body.url !== undefined) {
    sets.push('url = ?');
    params.push(notificationUrl(body.url));
  }
  if (body.icon !== undefined) {
    sets.push('icon = ?');
    params.push(body.icon || null);
  }
  if (body.type !== undefined) {
    sets.push('type = ?');
    params.push(body.type);
  }
  if (sets.length) {
    params.push(principal.tenantId, c.req.param('id'));
    await execute(
      c.env.DB,
      `UPDATE notifications SET ${sets.join(', ')} WHERE tenant_id = ? AND id = ?`,
      params,
    );
  }
  const row = await queryOne<NotificationRow>(
    c.env.DB,
    'SELECT * FROM notifications WHERE tenant_id = ? AND id = ?',
    [principal.tenantId, c.req.param('id')],
  );
  if (!row) throw notFound('Notificação não encontrada');
  const dto = notificationDto(row, principal.id);
  await broadcastToTenant(c.env, principal.tenantId, 'notifications.updated', dto);
  return envelope(c, { message: 'Notificação atualizada.', ...dto });
});

notificationsRoutes.delete('/:id', requireTenantAdmin, demoRestricted, async (c) => {
  const principal = c.get('principal');
  const result = await execute(
    c.env.DB,
    'DELETE FROM notifications WHERE tenant_id = ? AND id = ?',
    [principal.tenantId, c.req.param('id')],
  );
  const ok = result.meta.changes === 1;
  if (!ok) throw notFound('Notificação não encontrada');
  await broadcastToTenant(c.env, principal.tenantId, 'notifications.deleted', {
    id: c.req.param('id'),
  });
  return envelope(c, { ok, message: 'Notificação removida.' });
});

export { notificationsRoutes };

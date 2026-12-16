import { Hono } from 'hono';
import type { AppEnv } from '../env';
import { setSessionCookies } from '../auth';
import { createTenant, createMembership, tokenResponse } from '../tenants';
import { ApiError, envelope, readTextLimited } from '../http';
import { execute, now } from '../db';
import { verifyTurnstile } from '../turnstile';

const demoRoutes = new Hono<AppEnv>();

demoRoutes.post('/', async (c) => {
  let token: string | undefined;
  try {
    const text = await readTextLimited(c, 4096);
    if (text.trim()) {
      const body = JSON.parse(text) as { turnstileToken?: unknown };
      token = typeof body?.turnstileToken === 'string' ? body.turnstileToken : undefined;
    }
  } catch (error) {
    if (error instanceof ApiError) throw error;
    token = undefined;
  }
  await verifyTurnstile(c.env, token, c.req.header('cf-connecting-ip'), {
    required: false,
    action: 'demo',
  });

  const suffix = crypto.randomUUID().slice(0, 12);
  const timestamp = now();
  const userId = crypto.randomUUID();
  await execute(
    c.env.DB,
    `INSERT INTO users (id, email, password_hash, name, role, access, platform_role, created_at, updated_at)
     VALUES (?, ?, '!demo', 'Visitante da demo', 'friends', '[]', NULL, ?, ?)`,
    [userId, `demo-${suffix}@siao.local`, timestamp, timestamp],
  );
  const user = {
    id: userId,
    email: `demo-${suffix}@siao.local`,
    name: 'Visitante da demo',
    role: 'friends' as const,
    access: [] as import('../auth').UserAccessKey[],
    avatarPath: null,
    platformRole: null,
  };
  let tenant: Awaited<ReturnType<typeof createTenant>> | null = null;
  try {
    tenant = await createTenant(c.env, {
      name: 'Família Aurora',
      slug: `demo-${suffix}`,
      isDemo: true,
      expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000),
    });
    await createMembership(c.env, {
      tenantId: tenant.id,
      userId: user.id,
      role: 'admin',
      relationship: 'friends',
      access: [
        'memorias',
        'playlist',
        'cartas',
        'jogos',
        'listas',
        'notas',
        'chat',
        'nossaHistoria',
      ],
    });
  } catch (error) {
    const cleanup = [
      execute(c.env.DB, 'DELETE FROM users WHERE id = ?', [user.id]).catch(() => undefined),
    ];
    if (tenant) {
      cleanup.push(
        execute(c.env.DB, 'DELETE FROM tenants WHERE id = ?', [tenant.id]).catch(
          () => undefined,
        ),
      );
    }
    await Promise.all(cleanup);
    throw error;
  }

  const homeEvents = [
    {
      title: 'Nossa história',
      icon: '❤️',
      date: new Date('2018-05-12').getTime(),
      message: 'O dia em que tudo começou',
      countDirection: 'forward',
      hidden: false,
    },
  ];
  const listId = crypto.randomUUID();
  await c.env.DB.batch([
    c.env.DB.prepare(
      `INSERT INTO home_settings (id, tenant_id, key, events, gallery_images, gallery_order, gallery_title, gallery_title_visible, gallery_title_layout, created_at, updated_at)
       VALUES (?, ?, 'home', ?, '[]', 1, 'Nossas memórias', 1, 'arc', ?, ?)`,
    ).bind(
      crypto.randomUUID(),
      tenant.id,
      JSON.stringify(homeEvents),
      timestamp,
      timestamp,
    ),
    c.env.DB.prepare(
      `INSERT INTO notas (id, tenant_id, titulo, conteudo, data, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
    ).bind(
      crypto.randomUUID(),
      tenant.id,
      'Filme de sexta',
      'Escolher juntos depois do jantar.',
      timestamp,
      timestamp,
      timestamp,
    ),
    c.env.DB.prepare(
      `INSERT INTO cartas (id, tenant_id, tipo, titulo, conteudo, data, created_at, updated_at)
       VALUES (?, ?, 'letter', ?, ?, ?, ?, ?)`,
    ).bind(
      crypto.randomUUID(),
      tenant.id,
      'Para os dias corridos',
      'Mesmo quando o dia passa depressa, esta família continua sendo o nosso lugar.',
      timestamp,
      timestamp,
      timestamp,
    ),
    c.env.DB.prepare(
      `INSERT INTO family_lists (id, tenant_id, title, description, created_by, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
    ).bind(
      listId,
      tenant.id,
      'Fim de semana',
      'O que queremos fazer juntos',
      user.id,
      timestamp,
      timestamp,
    ),
    ...['Preparar o café sem pressa', 'Escolher uma foto para o álbum'].map((text) =>
      c.env.DB.prepare(
        `INSERT INTO family_list_items (id, tenant_id, list_id, text, checked, created_by, created_at, updated_at)
         VALUES (?, ?, ?, ?, 0, ?, ?, ?)`,
      ).bind(crypto.randomUUID(), tenant.id, listId, text, user.id, timestamp, timestamp),
    ),
    c.env.DB.prepare(
      `INSERT INTO quiz_questions (id, tenant_id, question, options, correct_index, active, created_at, updated_at)
       VALUES (?, ?, ?, ?, 0, 1, ?, ?)`,
    ).bind(
      crypto.randomUUID(),
      tenant.id,
      'Qual programa combina mais com a família?',
      JSON.stringify(['Filme e pipoca', 'Passeio ao ar livre', 'Cozinhar juntos']),
      timestamp,
      timestamp,
    ),
    c.env.DB.prepare(
      `INSERT INTO game_words (id, tenant_id, word, active, created_at, updated_at)
       VALUES (?, ?, ?, 1, ?, ?)`,
    ).bind(crypto.randomUUID(), tenant.id, 'ABRACO', timestamp, timestamp),
  ]);

  const session = await tokenResponse(c.env, user, tenant.id, c.req.header('user-agent'));
  const csrfToken = setSessionCookies(c, c.env, session.accessToken, session.refreshToken);
  c.header('Cache-Control', 'no-store');
  return envelope(c, {
    slug: tenant.slug,
    expiresAt: tenant.expiresAt,
    csrfToken,
  });
});

export { demoRoutes };

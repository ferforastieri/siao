import type { Env } from './env';
import { execute, iso, jsonArray, now, queryAll, queryOne } from './db';
import type { RealtimeBroadcast, RealtimeSession } from './realtime-service';
import { forbidden, badRequest } from './http';
import { members } from './tenants';
import { sendPushToUsers } from './push';

export interface ConversationRow {
  id: string;
  type: string;
  title: string;
  participant_ids: string;
  created_by: string | null;
  created_at: number;
  updated_at: number;
}

export interface MessageRow {
  id: string;
  conversation_id: string;
  sender_id: string | null;
  sender_name: string;
  text: string | null;
  media_url: string | null;
  media_type: string | null;
  reply_to_message_id: string | null;
  read_by: string;
  delivered_by: string;
  edited_at: number | null;
  deleted_at: number | null;
  created_at: number;
}

export interface ChatResult<T> {
  data: T;
  message: string;
  broadcasts?: RealtimeBroadcast[];
  conversationId?: string;
}

export interface ChatBackground {
  schedule?: (promise: Promise<unknown>) => void;
  broadcast?: (
    event: string,
    data: unknown,
    options?: { conversationId?: string; exceptUserId?: string; onlyUserIds?: string[] },
  ) => void;
}

export function validateChatMedia(
  tenantId: string,
  mediaUrl: string,
  mediaType: string | undefined,
): void {
  if (mediaUrl.length > 4096) throw badRequest('Mídia inválida.');
  if (mediaType === 'image' || mediaType === 'video') {
    if (
      !mediaUrl.startsWith(`tenants/${tenantId}/`) ||
      mediaUrl.includes('..') ||
      mediaUrl.includes('\\') ||
      !/^[A-Za-z0-9._/-]+$/.test(mediaUrl)
    ) {
      throw badRequest('Mídia inválida.');
    }
    return;
  }
  if (mediaType === 'sticker') {
    if (!mediaUrl || mediaUrl.length > 32) throw badRequest('Figurinha inválida.');
    return;
  }
  if (mediaType === 'music') {
    let payload: unknown;
    try {
      payload = JSON.parse(mediaUrl);
    } catch {
      throw badRequest('Música inválida.');
    }
    if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
      throw badRequest('Música inválida.');
    }
    const data = payload as Record<string, unknown>;
    if (typeof data.itemId !== 'string' || !data.itemId.trim() || data.itemId.length > 120) {
      throw badRequest('Música inválida.');
    }
    if (
      data.youtubeId !== undefined &&
      (typeof data.youtubeId !== 'string' ||
        !/^[a-zA-Z0-9_-]{11}$/.test(data.youtubeId))
    ) {
      throw badRequest('Música inválida.');
    }
    if (
      data.thumbnailUrl !== undefined &&
      data.thumbnailUrl !== null &&
      (typeof data.thumbnailUrl !== 'string' ||
        data.thumbnailUrl.length > 500 ||
        !/^https:\/\/(i\.ytimg\.com|img\.youtube\.com|www\.youtube\.com)\//i.test(
          data.thumbnailUrl,
        ))
    ) {
      throw badRequest('Música inválida.');
    }
    for (const key of ['title', 'artist']) {
      const value = data[key];
      if (
        value !== undefined &&
        (typeof value !== 'string' || value.length > 200)
      ) {
        throw badRequest('Música inválida.');
      }
    }
    return;
  }
  throw badRequest('Tipo de mídia inválido.');
}

export function conversationDto(row: ConversationRow, extra: {
  unreadCount?: number;
  title?: string;
  avatarPath?: string | null;
} = {}) {
  return {
    id: row.id,
    type: row.type,
    title: extra.title ?? row.title,
    participantIds: jsonArray(row.participant_ids),
    unreadCount: extra.unreadCount ?? 0,
    avatarPath: extra.avatarPath ?? null,
    createdBy: row.created_by,
    createdAt: iso(row.created_at),
    updatedAt: iso(row.updated_at),
  };
}

export function messageDto(
  row: MessageRow,
  extra: {
    senderAvatarPath?: string | null;
    replyToMessage?: Record<string, unknown> | null;
  } = {},
) {
  return {
    id: row.id,
    conversationId: row.conversation_id,
    senderId: row.sender_id,
    senderName: row.sender_name,
    senderAvatarPath: extra.senderAvatarPath ?? null,
    text: row.text,
    mediaUrl: row.media_url,
    mediaType: row.media_type,
    replyToMessageId: row.reply_to_message_id,
    replyToMessage: extra.replyToMessage ?? null,
    readBy: jsonArray(row.read_by),
    deliveredBy: jsonArray(row.delivered_by),
    editedAt: row.edited_at,
    deletedAt: row.deleted_at,
    at: row.created_at,
  };
}

async function getGlobalConversation(env: Env, tenantId: string): Promise<ConversationRow> {
  const existing = await queryOne<ConversationRow>(
    env.DB,
    `SELECT * FROM chat_conversations WHERE tenant_id = ? AND type = 'global' LIMIT 1`,
    [tenantId],
  );
  if (existing) return existing;
  const id = crypto.randomUUID();
  const timestamp = now();
  await execute(
    env.DB,
    `INSERT INTO chat_conversations (id, tenant_id, type, title, participant_ids, created_by, created_at, updated_at)
     VALUES (?, ?, 'global', 'Chat global', '[]', NULL, ?, ?)`,
    [id, tenantId, timestamp, timestamp],
  );
  return {
    id,
    type: 'global',
    title: 'Chat global',
    participant_ids: '[]',
    created_by: null,
    created_at: timestamp,
    updated_at: timestamp,
  };
}

async function conversationOrThrow(
  env: Env,
  tenantId: string,
  conversationId: string,
): Promise<ConversationRow> {
  const row = await queryOne<ConversationRow>(
    env.DB,
    'SELECT * FROM chat_conversations WHERE tenant_id = ? AND id = ?',
    [tenantId, conversationId],
  );
  if (!row) throw forbidden('Conversa não encontrada.');
  return row;
}

function assertDirectAccess(row: ConversationRow, userId: string): void {
  if (row.type === 'direct' && !jsonArray(row.participant_ids).includes(userId)) {
    throw forbidden('Sem acesso a esta conversa.');
  }
}

export async function chatUsers(env: Env, session: RealtimeSession) {
  const items = await members(env, session.tenantId);
  return items
    .map(({ id, name, email, role, avatarPath }) => ({
      id,
      name,
      email,
      role,
      avatarPath,
    }))
    .filter((user) => user.id !== session.userId);
}

function userLabel(user?: { name?: string | null; email?: string } | null) {
  return user?.name?.trim() || user?.email || '';
}

export async function listConversations(
  env: Env,
  session: RealtimeSession,
  query?: { page?: number | string; limit?: number | string },
): Promise<ChatResult<unknown>> {
  const global = await getGlobalConversation(env, session.tenantId);
  const rawPage = Number(query?.page ?? 1);
  const rawLimit = Number(query?.limit ?? 30);
  const page = Math.min(100000, Math.max(1, Math.floor(rawPage) || 1));
  const limit = Math.min(
    100,
    Math.max(1, Math.floor(Number.isFinite(rawLimit) ? rawLimit : 30) || 30),
  );
  const direct = await queryAll<ConversationRow>(
    env.DB,
    `SELECT * FROM chat_conversations
      WHERE tenant_id = ? AND type = 'direct'
        AND EXISTS (SELECT 1 FROM json_each(participant_ids) WHERE value = ?)
      ORDER BY updated_at DESC LIMIT ? OFFSET ?`,
    [session.tenantId, session.userId, Math.max(0, limit - 1), (page - 1) * limit],
  );
  const totalDirect = await queryOne<{ count: number }>(
    env.DB,
    `SELECT COUNT(*) AS count FROM chat_conversations
      WHERE tenant_id = ? AND type = 'direct'
        AND EXISTS (SELECT 1 FROM json_each(participant_ids) WHERE value = ?)`,
    [session.tenantId, session.userId],
  );
  const rows = page === 1 ? [global, ...direct] : direct;
  const ids = rows.map((row) => row.id);
  const unread = new Map<string, number>();
  if (ids.length) {
    const placeholders = ids.map(() => '?').join(',');
    const counts = await queryAll<{ conversation_id: string; count: number }>(
      env.DB,
      `SELECT conversation_id, COUNT(*) AS count FROM chat_messages
        WHERE tenant_id = ? AND conversation_id IN (${placeholders})
          AND deleted_at IS NULL
          AND (sender_id IS NULL OR sender_id <> ?)
          AND NOT EXISTS (SELECT 1 FROM json_each(read_by) WHERE value = ?)
        GROUP BY conversation_id`,
      [session.tenantId, ...ids, session.userId, session.userId],
    );
    for (const row of counts) unread.set(row.conversation_id, row.count);
  }
  const tenantMembers = await members(env, session.tenantId);
  const total = (totalDirect?.count ?? 0) + 1;
  return {
    message: 'Requisição concluída.',
    data: {
      items: rows.map((row) => {
        const participant =
          row.type === 'direct'
            ? tenantMembers.find(
                (candidate) =>
                  candidate.id !== session.userId &&
                  jsonArray(row.participant_ids).includes(candidate.id),
              )
            : null;
        return conversationDto(row, {
          unreadCount: unread.get(row.id) ?? 0,
          title: row.type === 'direct' ? userLabel(participant) || row.title : row.title,
          avatarPath: participant?.avatarPath ?? null,
        });
      }),
      page,
      limit,
      total,
      pages: Math.max(1, Math.ceil(total / limit)),
    },
  };
}

export async function createDirectConversation(
  env: Env,
  session: RealtimeSession,
  input: { title?: string; participantIds?: string[] },
): Promise<ChatResult<unknown>> {
  const requestedIds = input.participantIds ?? [];
  if (requestedIds.length > 50) throw badRequest('Muitos participantes.');
  const ids = Array.from(new Set([session.userId, ...requestedIds]));
  if (ids.length < 2) throw forbidden('Escolha pelo menos uma pessoa.');
  const tenantMembers = await members(env, session.tenantId);
  if (ids.some((id) => !tenantMembers.some((member) => member.id === id))) {
    throw forbidden('Uma das pessoas não pertence à família.');
  }
  const id = crypto.randomUUID();
  const timestamp = now();
  const title = input.title?.trim().slice(0, 120) || 'Conversa';
  await execute(
    env.DB,
    `INSERT INTO chat_conversations (id, tenant_id, type, title, participant_ids, created_by, created_at, updated_at)
     VALUES (?, ?, 'direct', ?, ?, ?, ?, ?)`,
    [id, session.tenantId, title, JSON.stringify(ids), session.userId, timestamp, timestamp],
  );
  const row = (await queryOne<ConversationRow>(
    env.DB,
    'SELECT * FROM chat_conversations WHERE id = ?',
    [id],
  ))!;
  const participantId = ids.find((value) => value !== session.userId);
  const participant = participantId
    ? tenantMembers.find((member) => member.id === participantId)
    : null;
  const dto = conversationDto(row, {
    title: userLabel(participant) || title,
    avatarPath: participant?.avatarPath ?? null,
  });
  return {
    message: 'Conversa criada.',
    data: dto,
    broadcasts: [
      { event: 'chat.conversation.created', data: dto, onlyUserIds: ids },
    ],
  };
}

async function loadAvatarMap(
  env: Env,
  ids: string[],
): Promise<Map<string, string | null>> {
  const uniqueIds = [...new Set(ids.filter((value) => value.length > 0))];
  if (!uniqueIds.length) return new Map();
  const placeholders = uniqueIds.map(() => '?').join(',');
  const rows = await queryAll<{ id: string; avatar_path: string | null }>(
    env.DB,
    `SELECT id, avatar_path FROM users WHERE id IN (${placeholders})`,
    uniqueIds,
  );
  return new Map(rows.map((row) => [row.id, row.avatar_path ?? null]));
}

async function replyMap(env: Env, tenantId: string, rows: MessageRow[]) {
  const ids = [
    ...new Set(
      rows
        .map((row) => row.reply_to_message_id)
        .filter((value): value is string => typeof value === 'string' && value.length > 0),
    ),
  ];
  if (!ids.length) return new Map<string, MessageRow>();
  const placeholders = ids.map(() => '?').join(',');
  const replies = await queryAll<MessageRow>(
    env.DB,
    `SELECT * FROM chat_messages WHERE tenant_id = ? AND id IN (${placeholders})`,
    [tenantId, ...ids],
  );
  return new Map(replies.map((row) => [row.id, row]));
}

export async function listMessages(
  env: Env,
  session: RealtimeSession,
  conversationId: string,
  query?: { page?: number | string; limit?: number | string },
): Promise<ChatResult<unknown>> {
  const conversation = await conversationOrThrow(env, session.tenantId, conversationId);
  assertDirectAccess(conversation, session.userId);
  const rawPage = Number(query?.page ?? 1);
  const rawLimit = Number(query?.limit ?? 80);
  const page = Math.min(100000, Math.max(1, Math.floor(rawPage) || 1));
  const limit = Math.min(
    100,
    Math.max(1, Math.floor(Number.isFinite(rawLimit) ? rawLimit : 80) || 80),
  );
  const [rows, total] = await Promise.all([
    queryAll<MessageRow>(
      env.DB,
      `SELECT * FROM chat_messages WHERE tenant_id = ? AND conversation_id = ?
       ORDER BY created_at DESC LIMIT ? OFFSET ?`,
      [session.tenantId, conversationId, limit, (page - 1) * limit],
    ),
    queryOne<{ count: number }>(
      env.DB,
      'SELECT COUNT(*) AS count FROM chat_messages WHERE tenant_id = ? AND conversation_id = ?',
      [session.tenantId, conversationId],
    ),
  ]);
  const ordered = rows.reverse();
  const replies = await replyMap(env, session.tenantId, ordered);
  const senderIds = [
    ...ordered.map((row) => row.sender_id),
    ...[...replies.values()].map((row) => row.sender_id),
  ].filter((value): value is string => typeof value === 'string' && value.length > 0);
  const avatars = await loadAvatarMap(env, senderIds);
  const items = ordered.map((row) => {
    const reply = row.reply_to_message_id ? replies.get(row.reply_to_message_id) : null;
    return messageDto(row, {
      senderAvatarPath: row.sender_id ? (avatars.get(row.sender_id) ?? null) : null,
      replyToMessage: reply
        ? {
            id: reply.id,
            senderId: reply.sender_id,
            senderName: reply.sender_name,
            senderAvatarPath: reply.sender_id
              ? (avatars.get(reply.sender_id) ?? null)
              : null,
            text: reply.text,
            mediaUrl: reply.media_url,
            mediaType: reply.media_type,
          }
        : null,
    });
  });
  const count = total?.count ?? 0;
  return {
    message: 'Requisição concluída.',
    conversationId,
    data: {
      items,
      page,
      limit,
      total: count,
      pages: Math.max(1, Math.ceil(count / limit)),
    },
  };
}

function parseListMessage(text: string) {
  const trimmed = text.trim();
  const match = /^lista(?:\s*:\s*|\s+)([\s\S]*)$/i.exec(trimmed);
  if (!match) return null;
  const lines = match[1]
    .trim()
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter(Boolean);
  const first = lines.shift() ?? '';
  const inline = first.includes(':') ? first.split(':') : null;
  const title = ((inline ? inline.shift() : first)?.trim() || 'Lista').slice(0, 120);
  const firstItems = inline?.join(':') ?? '';
  const items = [firstItems, ...lines]
    .flatMap((line) => line.split(/[,;]/))
    .map((item) => item.replace(/^[-*•]\s*/, '').trim())
    .filter(Boolean)
    .slice(0, 50)
    .map((item) => item.slice(0, 300));
  return { title, items: items.length ? items : ['Novo item'] };
}

async function addListFromChat(
  env: Env,
  session: RealtimeSession,
  text: string,
): Promise<RealtimeBroadcast[]> {
  const parsed = parseListMessage(text);
  if (!parsed) return [];
  const broadcasts: RealtimeBroadcast[] = [];
  let list = await queryOne<{ id: string; title: string }>(
    env.DB,
    'SELECT id, title FROM family_lists WHERE tenant_id = ? AND LOWER(title) = LOWER(?)',
    [session.tenantId, parsed.title],
  );
  if (!list) {
    const id = crypto.randomUUID();
    const timestamp = now();
    await execute(
      env.DB,
      `INSERT INTO family_lists (id, tenant_id, title, description, created_by, created_at, updated_at)
       VALUES (?, ?, ?, NULL, ?, ?, ?)`,
      [id, session.tenantId, parsed.title, session.userId, timestamp, timestamp],
    );
    list = { id, title: parsed.title };
    broadcasts.push({
      event: 'lists.created',
      data: {
        id,
        title: parsed.title,
        description: null,
        createdBy: session.userId,
        createdAt: new Date(timestamp).toISOString(),
        updatedAt: new Date(timestamp).toISOString(),
      },
    });
  }
  for (const itemText of parsed.items) {
    const id = crypto.randomUUID();
    const timestamp = now();
    await execute(
      env.DB,
      `INSERT INTO family_list_items (id, tenant_id, list_id, text, checked, created_by, created_at, updated_at)
       VALUES (?, ?, ?, ?, 0, ?, ?, ?)`,
      [id, session.tenantId, list.id, itemText, session.userId, timestamp, timestamp],
    );
    broadcasts.push({
      event: 'lists.items.created',
      data: {
        id,
        listId: list.id,
        text: itemText,
        checked: false,
        createdBy: session.userId,
        createdAt: new Date(timestamp).toISOString(),
        updatedAt: new Date(timestamp).toISOString(),
      },
    });
  }
  return broadcasts;
}

export async function sendMessage(
  env: Env,
  session: RealtimeSession,
  conversationId: string,
  body: {
    text?: string;
    mediaUrl?: string;
    mediaType?: 'image' | 'video' | 'sticker' | 'music';
    senderName?: string;
    replyToMessageId?: string;
  },
  background?: ChatBackground,
): Promise<ChatResult<unknown>> {
  const conversation = await conversationOrThrow(env, session.tenantId, conversationId);
  assertDirectAccess(conversation, session.userId);
  const text = body.text?.trim() || undefined;
  const mediaUrl = body.mediaUrl?.trim() || undefined;
  if (!text && !mediaUrl) throw badRequest('Escreva uma mensagem.');
  if (text && text.length > 4000) throw badRequest('Mensagem muito longa.');
  if (mediaUrl) validateChatMedia(session.tenantId, mediaUrl, body.mediaType);
  let replyRow: MessageRow | null = null;
  if (body.replyToMessageId) {
    if (body.replyToMessageId.length > 100) throw badRequest('Mensagem respondida inválida.');
    replyRow = await queryOne<MessageRow>(
      env.DB,
      'SELECT * FROM chat_messages WHERE tenant_id = ? AND id = ? AND conversation_id = ?',
      [session.tenantId, body.replyToMessageId, conversationId],
    );
    if (!replyRow) throw badRequest('Mensagem respondida inválida.');
  }
  const senderName = (
    session.name?.trim() ||
    body.senderName?.trim() ||
    'Visitante'
  ).slice(0, 120);
  const id = crypto.randomUUID();
  const timestamp = now();
  const row: MessageRow = {
    id,
    conversation_id: conversationId,
    sender_id: session.userId,
    sender_name: senderName,
    text: text ?? null,
    media_url: mediaUrl ?? null,
    media_type: body.mediaType ?? null,
    reply_to_message_id: body.replyToMessageId ?? null,
    read_by: JSON.stringify([session.userId]),
    delivered_by: '[]',
    edited_at: null,
    deleted_at: null,
    created_at: timestamp,
  };
  await env.DB.batch([
    env.DB.prepare(
      `INSERT INTO chat_messages (id, tenant_id, conversation_id, sender_id, sender_name, text, media_url, media_type, reply_to_message_id, read_by, delivered_by, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, '[]', ?)`,
    ).bind(
      id,
      session.tenantId,
      conversationId,
      session.userId,
      senderName,
      text ?? null,
      mediaUrl ?? null,
      body.mediaType ?? null,
      body.replyToMessageId ?? null,
      JSON.stringify([session.userId]),
      timestamp,
    ),
    env.DB.prepare(
      'UPDATE chat_conversations SET updated_at = ? WHERE tenant_id = ? AND id = ?',
    ).bind(timestamp, session.tenantId, conversationId),
  ]);
  const recipients =
    conversation.type === 'direct'
      ? jsonArray(conversation.participant_ids).filter((userId) => userId !== session.userId)
      : (await members(env, session.tenantId))
          .filter(
            (member) =>
              member.id !== session.userId &&
              (member.membershipRole === 'owner' ||
                member.membershipRole === 'admin' ||
                member.access.includes('chat')),
          )
          .map((member) => member.id);
  const preview = text
    ? text.length > 120
      ? `${text.slice(0, 117)}...`
      : text
    : body.mediaType === 'image'
      ? 'Foto'
      : body.mediaType === 'video'
        ? 'Vídeo'
        : body.mediaType === 'music'
          ? 'Música compartilhada'
          : 'Mensagem';
  const senderIds = [session.userId];
  if (replyRow?.sender_id) senderIds.push(replyRow.sender_id);
  const avatars = await loadAvatarMap(env, senderIds);
  const replyDto = replyRow
    ? {
        id: replyRow.id,
        senderId: replyRow.sender_id,
        senderName: replyRow.sender_name,
        senderAvatarPath: replyRow.sender_id
          ? (avatars.get(replyRow.sender_id) ?? null)
          : null,
        text: replyRow.text,
        mediaUrl: replyRow.media_url,
        mediaType: replyRow.media_type,
      }
    : null;
  const dto = messageDto(row, {
    senderAvatarPath: avatars.get(session.userId) ?? null,
    replyToMessage: replyDto,
  });
  const pushTask = async () => {
    const push = await sendPushToUsers(env, session.tenantId, recipients, {
      title: senderName,
      body: preview,
      type: 'chat',
      conversationId,
      senderId: session.userId,
      senderName,
      url: `/chat?conversationId=${conversationId}`,
      channelId: 'chat_messages',
      includeNotification: false,
    });
    if (!push.deliveredUserIds.length) return;
    await execute(env.DB, 'UPDATE chat_messages SET delivered_by = ? WHERE id = ?', [
      JSON.stringify(push.deliveredUserIds),
      id,
    ]);
    background?.broadcast?.(
      'chat.message.updated',
      { ...dto, deliveredBy: push.deliveredUserIds },
      { conversationId },
    );
  };
  if (background?.schedule) {
    background.schedule(pushTask());
  } else {
    await pushTask();
  }
  const broadcasts: RealtimeBroadcast[] = [
    { event: 'chat.message.created', data: dto, conversationId },
  ];
  if (text) broadcasts.push(...(await addListFromChat(env, session, text)));
  return {
    message: 'Mensagem enviada.',
    data: dto,
    conversationId,
    broadcasts,
  };
}

export async function editMessage(
  env: Env,
  session: RealtimeSession,
  messageId: string,
  text: string,
): Promise<ChatResult<unknown>> {
  const row = await queryOne<MessageRow>(
    env.DB,
    'SELECT * FROM chat_messages WHERE tenant_id = ? AND id = ?',
    [session.tenantId, messageId],
  );
  if (!row) throw forbidden('Mensagem não encontrada.');
  if (row.sender_id !== session.userId) {
    throw forbidden('Você só pode editar suas mensagens.');
  }
  if (row.deleted_at) throw badRequest('Esta mensagem foi apagada.');
  const value = text.trim();
  if (!value) throw badRequest('Escreva uma mensagem.');
  if (value.length > 4000) throw badRequest('Mensagem muito longa.');
  const timestamp = now();
  await execute(
    env.DB,
    'UPDATE chat_messages SET text = ?, edited_at = ? WHERE tenant_id = ? AND id = ?',
    [value, timestamp, session.tenantId, messageId],
  );
  const updated = (await queryOne<MessageRow>(
    env.DB,
    'SELECT * FROM chat_messages WHERE id = ?',
    [messageId],
  ))!;
  const dto = messageDto(updated);
  return {
    message: 'Mensagem editada.',
    data: dto,
    conversationId: updated.conversation_id,
    broadcasts: [
      { event: 'chat.message.updated', data: dto, conversationId: updated.conversation_id },
    ],
  };
}

export async function deleteMessage(
  env: Env,
  session: RealtimeSession,
  messageId: string,
): Promise<ChatResult<unknown>> {
  const row = await queryOne<MessageRow>(
    env.DB,
    'SELECT * FROM chat_messages WHERE tenant_id = ? AND id = ?',
    [session.tenantId, messageId],
  );
  if (!row) throw forbidden('Mensagem não encontrada.');
  if (row.sender_id !== session.userId) {
    throw forbidden('Você só pode apagar suas mensagens.');
  }
  if (!row.deleted_at) {
    await execute(
      env.DB,
      `UPDATE chat_messages SET text = NULL, media_url = NULL, media_type = NULL, deleted_at = ?
       WHERE tenant_id = ? AND id = ?`,
      [now(), session.tenantId, messageId],
    );
  }
  const updated = (await queryOne<MessageRow>(
    env.DB,
    'SELECT * FROM chat_messages WHERE id = ?',
    [messageId],
  ))!;
  const dto = messageDto(updated);
  return {
    message: 'Mensagem apagada.',
    data: dto,
    conversationId: updated.conversation_id,
    broadcasts: [
      { event: 'chat.message.updated', data: dto, conversationId: updated.conversation_id },
    ],
  };
}

export async function markMessagesRead(
  env: Env,
  session: RealtimeSession,
  conversationId: string,
): Promise<ChatResult<unknown>> {
  const conversation = await conversationOrThrow(env, session.tenantId, conversationId);
  assertDirectAccess(conversation, session.userId);
  await execute(
    env.DB,
    `UPDATE chat_messages
        SET read_by = json_insert(read_by, '$[#]', ?)
      WHERE tenant_id = ? AND conversation_id = ? AND deleted_at IS NULL
        AND (sender_id IS NULL OR sender_id <> ?)
        AND NOT EXISTS (SELECT 1 FROM json_each(read_by) WHERE value = ?)`,
    [session.userId, session.tenantId, conversationId, session.userId, session.userId],
  );
  const payload = { conversationId, userId: session.userId };
  return {
    message: 'Mensagens lidas.',
    data: payload,
    conversationId,
    broadcasts: [
      { event: 'chat.messages.read', data: payload, conversationId },
    ],
  };
}

export async function typing(
  env: Env,
  session: RealtimeSession,
  body: { conversationId: string; senderName?: string; isTyping: boolean },
): Promise<ChatResult<unknown>> {
  const conversation = await conversationOrThrow(env, session.tenantId, body.conversationId);
  assertDirectAccess(conversation, session.userId);
  const payload = {
    conversationId: body.conversationId,
    userId: session.userId,
    senderName: (
      session.name?.trim() ||
      body.senderName?.trim() ||
      'Pessoa'
    ).slice(0, 120),
    isTyping: body.isTyping,
  };
  return {
    message: 'Requisição concluída.',
    data: payload,
    conversationId: body.conversationId,
    broadcasts: [
      {
        event: 'chat.typing',
        data: payload,
        conversationId: body.conversationId,
        exceptUserId: session.userId,
      },
    ],
  };
}

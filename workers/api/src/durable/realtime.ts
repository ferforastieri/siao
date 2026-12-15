import { DurableObject } from 'cloudflare:workers';
import type { Env } from '../env';
import { queryAll } from '../db';
import { routeRealtimeEvent, type RealtimeSession } from '../realtime-service';
import { parseYoutubeVideoId, youtubeThumbnailUrl } from '../youtube';

interface MusicTrackRow {
  id: string;
  titulo: string;
  artista: string;
  link_spotify: string;
  playlist_id: string | null;
}

interface MusicTrack {
  id: string;
  youtubeId: string;
  title: string;
  artist: string;
  thumbnailUrl: string;
  playlistId: string | null;
}

interface MusicRoomState {
  itemId: string | null;
  youtubeId: string | null;
  title: string | null;
  artist: string | null;
  thumbnailUrl: string | null;
  playlistId: string | null;
  playing: boolean;
  positionSeconds: number;
  updatedAt: number;
  updatedBy: string | null;
  updatedByName: string | null;
  ended: boolean;
}

type MusicRealtimeSession = RealtimeSession & { musicListening?: boolean };

const MUSIC_EMPTY_GRACE_MS = 8000;

const musicRoomKey = 'musicRoom';

function emptyMusicRoom(timestamp: number): MusicRoomState {
  return {
    itemId: null,
    youtubeId: null,
    title: null,
    artist: null,
    thumbnailUrl: null,
    playlistId: null,
    playing: false,
    positionSeconds: 0,
    updatedAt: timestamp,
    updatedBy: null,
    updatedByName: null,
    ended: false,
  };
}

function parsePosition(value: unknown, fallback = 0): number {
  const numeric = Number(value);
  if (!Number.isFinite(numeric) || numeric < 0) return fallback;
  return numeric;
}

export class TenantRealtime extends DurableObject<Env> {
  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);

    if (request.method === 'POST' && url.pathname === '/broadcast') {
      const body = (await request.json()) as {
        event: string;
        data: unknown;
        conversationId?: string;
        exceptUserId?: string;
      };
      this.broadcast(body.event, body.data, body.conversationId, body.exceptUserId);
      return new Response(null, { status: 204 });
    }

    if (request.method === 'POST' && url.pathname === '/music/sync') {
      const tenantId = request.headers.get('x-tenant-id') ?? '';
      if (tenantId) await this.syncMusicRoom(tenantId);
      return new Response(null, { status: 204 });
    }

    if (request.headers.get('upgrade')?.toLowerCase() !== 'websocket') {
      return new Response('Expected websocket', { status: 426 });
    }

    const session: RealtimeSession = {
      userId: request.headers.get('x-user-id') ?? '',
      tenantId: request.headers.get('x-tenant-id') ?? '',
      name: decodeURIComponent(request.headers.get('x-user-name') ?? ''),
      role: request.headers.get('x-user-role') ?? 'friends',
      access: (request.headers.get('x-user-access') ?? '').split(',').filter(Boolean),
      isAdmin: request.headers.get('x-user-admin') === '1',
      conversationIds: [],
    };
    if (!session.userId || !session.tenantId) {
      return new Response('Unauthorized', { status: 401 });
    }

    const pair = new WebSocketPair();
    const client = pair[0];
    const server = pair[1];
    this.ctx.acceptWebSocket(server, [session.tenantId]);
    server.serializeAttachment({ ...session, musicListening: false });
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): Promise<void> {
    if (typeof message !== 'string') return;
    let payload: { id?: string | number; event?: string; data?: unknown };
    try {
      payload = JSON.parse(message);
    } catch {
      ws.send(JSON.stringify({ event: 'exception', data: { message: 'Payload inválido.' } }));
      return;
    }
    if (!payload.event) return;
    if (payload.event === 'ping') {
      ws.send(JSON.stringify({ event: 'pong', data: null }));
      return;
    }
    const session = (ws.deserializeAttachment() ?? {}) as RealtimeSession;
    if (payload.event.startsWith('music.room.')) {
      try {
        const result = await this.handleMusicEvent(
          ws,
          session,
          payload.event,
          payload.data,
        );
        ws.send(
          JSON.stringify({
            id: payload.id,
            ok: true,
            message: result.message,
            data: result.data,
          }),
        );
      } catch (error) {
        ws.send(
          JSON.stringify({
            id: payload.id,
            ok: false,
            message: error instanceof Error ? error.message : 'Erro no servidor.',
          }),
        );
      }
      return;
    }
    try {
      const result = await routeRealtimeEvent(this.env, session, payload.event, payload.data);
      if (result.conversationId && !session.conversationIds.includes(result.conversationId)) {
        session.conversationIds = [...session.conversationIds, result.conversationId];
        ws.serializeAttachment(session);
      }
      for (const broadcast of result.broadcasts ?? []) {
        this.broadcast(
          broadcast.event,
          broadcast.data,
          broadcast.conversationId,
          broadcast.exceptUserId,
        );
      }
      ws.send(
        JSON.stringify({
          id: payload.id,
          ok: true,
          message: result.message,
          data: result.data,
        }),
      );
    } catch (error) {
      ws.send(
        JSON.stringify({
          id: payload.id,
          ok: false,
          message: error instanceof Error ? error.message : 'Erro no servidor.',
        }),
      );
    }
  }

  async webSocketClose(ws: WebSocket, code: number, reason: string): Promise<void> {
    this.setMusicListening(ws, false);
    try {
      ws.close(code, reason);
    } catch {
      // already closed
    }
    try {
      await this.ctx.storage.setAlarm(Date.now() + MUSIC_EMPTY_GRACE_MS);
    } catch {
      // Alarmos são apenas uma limpeza de apoio.
    }
  }

  async alarm(): Promise<void> {
    await this.clearMusicRoomIfNoListeners();
  }

  private setMusicListening(ws: WebSocket, listening: boolean): void {
    const session = ws.deserializeAttachment() as MusicRealtimeSession | null;
    if (!session || session.musicListening === listening) return;
    ws.serializeAttachment({ ...session, musicListening: listening });
  }

  private countMusicListeners(): number {
    let count = 0;
    for (const ws of this.ctx.getWebSockets()) {
      const session = ws.deserializeAttachment() as MusicRealtimeSession | null;
      if (!session) continue;
      if (!(session.isAdmin || session.access.includes('playlist'))) continue;
      if (session.musicListening === true) count += 1;
    }
    return count;
  }

  private async clearMusicRoomIfNoListeners(): Promise<boolean> {
    if (this.countMusicListeners() > 0) return false;
    const stored = await this.readMusicRoom();
    if (!stored) return false;
    if (!stored.itemId && !stored.playing && !stored.ended) return false;
    const empty = emptyMusicRoom(Date.now());
    await this.writeMusicRoom(empty);
    this.broadcast('music.room.updated', empty);
    return true;
  }

  private async readMusicRoom(): Promise<MusicRoomState | null> {
    return (await this.ctx.storage.get<MusicRoomState>(musicRoomKey)) ?? null;
  }

  private async writeMusicRoom(state: MusicRoomState): Promise<void> {
    await this.ctx.storage.put(musicRoomKey, state);
  }

  private async loadPlaylistTracks(tenantId: string): Promise<MusicTrack[]> {
    const rows = await queryAll<MusicTrackRow>(
      this.env.DB,
      `SELECT id, titulo, artista, link_spotify, playlist_id
         FROM musicas
        WHERE tenant_id = ?
        ORDER BY created_at ASC, id ASC`,
      [tenantId],
    );
    const tracks: MusicTrack[] = [];
    for (const row of rows) {
      const youtubeId = parseYoutubeVideoId(row.link_spotify);
      if (!youtubeId) continue;
      tracks.push({
        id: row.id,
        youtubeId,
        title: row.titulo,
        artist: row.artista,
        thumbnailUrl: youtubeThumbnailUrl(youtubeId),
        playlistId: row.playlist_id ?? null,
      });
    }
    return tracks;
  }

  private async handleMusicEvent(
    ws: WebSocket,
    session: RealtimeSession,
    event: string,
    payload: unknown,
  ): Promise<{ data: unknown; message: string }> {
    if (!session.isAdmin && !session.access.includes('playlist')) {
      throw new Error('Acesso não liberado para este recurso.');
    }
    const stored = await this.readMusicRoom();
    const current = stored ?? emptyMusicRoom(Date.now());
    const data = (payload ?? {}) as Record<string, unknown>;
    if (event === 'music.room.get') {
      const listening =
        typeof data.listening === 'boolean' ? data.listening : true;
      this.setMusicListening(ws, listening);
      if (this.countMusicListeners() === 0) {
        const cleared = await this.clearMusicRoomIfNoListeners();
        const latest = cleared ? await this.readMusicRoom() : null;
        return {
          data: latest ?? current,
          message: 'Requisição concluída.',
        };
      }
      return { data: current, message: 'Requisição concluída.' };
    }
    if (event !== 'music.room.action') {
      throw new Error(`Evento não suportado: ${event}`);
    }
    const action = typeof data.action === 'string' ? data.action : '';
    if (action === 'leave') {
      this.setMusicListening(ws, false);
      if (this.countMusicListeners() === 0) {
        const cleared = await this.clearMusicRoomIfNoListeners();
        if (cleared) {
          const latest = (await this.readMusicRoom()) ?? emptyMusicRoom(Date.now());
          return { data: latest, message: 'Você saiu da escuta.' };
        }
      }
      return { data: current, message: 'Você saiu da escuta.' };
    }
    this.setMusicListening(ws, true);
    const allTracks = await this.loadPlaylistTracks(session.tenantId);
    const requestedPlaylistId =
      typeof data.playlistId === 'string' && data.playlistId.trim()
        ? data.playlistId.trim()
        : null;
    const timestamp = Date.now();
    const actor = { updatedBy: session.userId, updatedByName: session.name };
    let next: MusicRoomState = current;
    let changed = false;
    const findTrack = (id: unknown) =>
      typeof id === 'string'
        ? allTracks.find((track) => track.id === id) ?? null
        : null;
    const tracksForPlaylist = (playlistId: string | null) =>
      playlistId
        ? allTracks.filter((track) => track.playlistId === playlistId)
        : allTracks;
    const withTrack = (
      track: MusicTrack,
      playing: boolean,
      positionSeconds: number,
      ended = false,
      playlistId = track.playlistId ?? current.playlistId ?? null,
    ): MusicRoomState => ({
      itemId: track.id,
      youtubeId: track.youtubeId,
      title: track.title,
      artist: track.artist,
      thumbnailUrl: track.thumbnailUrl,
      playlistId,
      playing,
      positionSeconds,
      updatedAt: timestamp,
      ...actor,
      ended,
    });

    switch (action) {
      case 'play':
      case 'playItem': {
        const requestedTrack = findTrack(data.itemId);
        const scopePlaylistId =
          requestedTrack?.playlistId ??
          (action === 'play' && current.itemId && !data.itemId
            ? current.playlistId ?? requestedPlaylistId
            : requestedPlaylistId ?? current.playlistId);
        const scopedTracks = tracksForPlaylist(scopePlaylistId);
        const selected =
          requestedTrack ??
          (action === 'play' && current.itemId ? findTrack(current.itemId) : null) ??
          scopedTracks[0] ??
          null;
        if (!selected) throw new Error('A playlist ainda não tem músicas para tocar.');
        const keepPosition =
          action === 'play' && !data.itemId && selected.id === current.itemId;
        next = withTrack(
          selected,
          true,
          parsePosition(
            data.positionSeconds,
            keepPosition ? current.positionSeconds : 0,
          ),
          false,
          selected.playlistId ?? scopePlaylistId ?? null,
        );
        changed = true;
        break;
      }
      case 'pause': {
        if (!current.itemId) break;
        next = {
          ...current,
          playing: false,
          positionSeconds: parsePosition(data.positionSeconds, current.positionSeconds),
          updatedAt: timestamp,
          ...actor,
          ended: false,
        };
        changed = true;
        break;
      }
      case 'resume': {
        const selected = findTrack(current.itemId);
        if (!selected) {
          const scopedTracks = tracksForPlaylist(
            current.playlistId ?? requestedPlaylistId,
          );
          if (!scopedTracks.length) {
            throw new Error('A playlist ainda não tem músicas para tocar.');
          }
          next = withTrack(scopedTracks[0], true, 0);
        } else {
          next = {
            ...current,
            youtubeId: selected.youtubeId,
            title: selected.title,
            artist: selected.artist,
            thumbnailUrl: selected.thumbnailUrl,
            playlistId: selected.playlistId ?? current.playlistId ?? null,
            playing: true,
            positionSeconds: parsePosition(data.positionSeconds, current.positionSeconds),
            updatedAt: timestamp,
            ...actor,
            ended: false,
          };
        }
        changed = true;
        break;
      }
      case 'seek': {
        if (!current.itemId) break;
        next = {
          ...current,
          positionSeconds: parsePosition(data.positionSeconds, current.positionSeconds),
          updatedAt: timestamp,
          ...actor,
        };
        changed = true;
        break;
      }
      case 'next':
      case 'autoNext':
      case 'prev': {
        const fromItemId = typeof data.fromItemId === 'string' ? data.fromItemId : null;
        if (action === 'autoNext' && fromItemId && current.itemId !== fromItemId) {
          return { data: current, message: 'Requisição concluída.' };
        }
        const activePlaylistId =
          current.playlistId ??
          allTracks.find((track) => track.id === current.itemId)?.playlistId ??
          requestedPlaylistId;
        const tracks = tracksForPlaylist(activePlaylistId);
        if (!tracks.length) {
          if (current.itemId || current.playing) {
            next = { ...emptyMusicRoom(timestamp), ...actor, ended: true };
            changed = true;
          }
          break;
        }
        const currentIndex = tracks.findIndex((track) => track.id === current.itemId);
        if (action === 'prev') {
          const position = parsePosition(data.positionSeconds, current.positionSeconds);
          if (currentIndex >= 0 && position > 3) {
            next = {
              ...current,
              positionSeconds: 0,
              updatedAt: timestamp,
              ...actor,
              ended: false,
            };
          } else {
            const targetIndex = currentIndex <= 0 ? 0 : currentIndex - 1;
            next = withTrack(tracks[targetIndex], true, 0, false, activePlaylistId);
          }
          changed = true;
          break;
        }
        const targetIndex = currentIndex + 1;
        if (targetIndex < tracks.length) {
          next = withTrack(tracks[targetIndex], true, 0, false, activePlaylistId);
        } else {
          next = { ...emptyMusicRoom(timestamp), ...actor, ended: true };
        }
        changed = true;
        break;
      }
      case 'stop': {
        next = { ...emptyMusicRoom(timestamp), ...actor };
        changed = true;
        break;
      }
      default:
        throw new Error('Ação inválida.');
    }

    if (changed) {
      await this.writeMusicRoom(next);
      this.broadcast('music.room.updated', next);
    }
    return { data: next, message: 'Playlist atualizada.' };
  }

  private async syncMusicRoom(tenantId: string): Promise<void> {
    const stored = await this.readMusicRoom();
    if (!stored) return;
    const tracks = await this.loadPlaylistTracks(tenantId);
    const current = stored.itemId
      ? tracks.find((track) => track.id === stored.itemId) ?? null
      : null;
    if (stored.itemId && !current) {
      const next: MusicRoomState = {
        ...emptyMusicRoom(Date.now()),
        updatedBy: stored.updatedBy,
        updatedByName: stored.updatedByName,
      };
      await this.writeMusicRoom(next);
      this.broadcast('music.room.updated', next);
      return;
    }
    if (current) {
      const currentPlaylistId = current.playlistId ?? stored.playlistId ?? null;
      const metadataChanged =
        stored.youtubeId !== current.youtubeId ||
        stored.title !== current.title ||
        stored.artist !== current.artist ||
        stored.thumbnailUrl !== current.thumbnailUrl ||
        stored.playlistId !== currentPlaylistId;
      if (!metadataChanged) return;
      const timestamp = Date.now();
      const positionSeconds = stored.playing
        ? stored.positionSeconds +
          Math.max(0, timestamp - stored.updatedAt) / 1000
        : stored.positionSeconds;
      const updated: MusicRoomState = {
        ...stored,
        youtubeId: current.youtubeId,
        title: current.title,
        artist: current.artist,
        thumbnailUrl: current.thumbnailUrl,
        playlistId: currentPlaylistId,
        positionSeconds,
        updatedAt: timestamp,
      };
      await this.writeMusicRoom(updated);
      this.broadcast('music.room.updated', updated);
    }
  }

  private broadcast(
    event: string,
    data: unknown,
    conversationId?: string,
    exceptUserId?: string,
  ): void {
    const encoded = JSON.stringify({ event, data });
    for (const ws of this.ctx.getWebSockets()) {
      const session = (ws.deserializeAttachment() ?? {}) as RealtimeSession;
      if (exceptUserId && session.userId === exceptUserId) continue;
      if (conversationId && !session.conversationIds?.includes(conversationId)) continue;
      try {
        ws.send(encoded);
      } catch {
        // socket closed between listing and sending
      }
    }
  }
}

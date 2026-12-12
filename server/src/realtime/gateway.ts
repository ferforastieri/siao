import type { Server, ServerWebSocket } from "bun";
import type { AppConfig } from "../config.ts";
import { AppError, HandshakeError } from "../errors.ts";
import { createId, nowIso } from "../ids.ts";
import { errorMessage, type Logger } from "../logger.ts";
import type { Principal, SessionState } from "../auth/types.ts";
import type { WsAuthenticator } from "../auth/authenticator.ts";
import {
  createFoundationActions,
  type ActionContext,
  type ActionRegistry,
} from "./actions.ts";
import {
  extractRequestId,
  parseEnvelope,
  type RequestEnvelope,
} from "./protocol.ts";
import { RequestGate } from "./request-gate.ts";
import { SessionRegistry } from "./session-registry.ts";

export interface WsData {
  principal: Principal;
  connectionId: string;
}

interface ConnectionState {
  socket: ServerWebSocket<WsData>;
  principal: Principal;
  seq: number;
  gate: RequestGate;
  expiryTimer: ReturnType<typeof setTimeout> | null;
  heartbeatTimer: ReturnType<typeof setInterval> | null;
  pongTimer: ReturnType<typeof setTimeout> | null;
  pendingNonce: string | null;
}

export interface WsGatewayDependencies {
  config: AppConfig;
  logger: Logger;
  authenticator: WsAuthenticator;
  actions?: ActionRegistry;
}

const MAX_CLOSE_WAIT_MS = 1000;

function sendJson(ws: ServerWebSocket<WsData>, payload: unknown): void {
  try {
    ws.send(JSON.stringify(payload));
  } catch {
    // The socket may have closed between the readiness check and the send.
  }
}

function jsonResponse(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

export class WsGateway {
  private readonly registry: SessionRegistry;
  private readonly actions: ActionRegistry;
  private readonly connections = new Map<string, ConnectionState>();

  constructor(private readonly deps: WsGatewayDependencies) {
    this.registry = new SessionRegistry(deps.config.ws.maxConnectionsPerUser);
    this.actions = deps.actions ?? createFoundationActions();
  }

  assertProtocol(request: Request): void {
    const header = request.headers.get("sec-websocket-protocol");
    const protocols =
      header?.split(",").map((value) => value.trim()) ?? [];
    if (!protocols.includes("siao.v1")) {
      throw new AppError("BAD_REQUEST", "Subprotocolo WebSocket siao.v1 obrigatório.");
    }
  }

  async handleUpgrade(
    request: Request,
    server: Server<WsData>,
  ): Promise<Response | undefined> {
    try {
      this.assertProtocol(request);
    } catch (error) {
      if (error instanceof AppError) {
        this.deps.logger.info("ws_handshake_rejected", {
          status: 400,
          code: error.code,
          reason: error.message,
        });
        return jsonResponse(400, {
          ok: false,
          error: { code: error.code, message: error.message },
        });
      }
      throw error;
    }

    let principal: Principal;
    try {
      principal = await this.deps.authenticator.authenticate(request);
    } catch (error) {
      if (error instanceof HandshakeError) {
        this.deps.logger.info("ws_handshake_rejected", {
          status: error.status,
          code: error.code,
          reason: error.message,
        });
        return jsonResponse(error.status, {
          ok: false,
          error: { code: error.code, message: error.message },
        });
      }
      this.deps.logger.error("ws_handshake_error", { error: errorMessage(error) });
      return jsonResponse(503, {
        ok: false,
        error: { code: "SERVICE_UNAVAILABLE", message: "Serviço indisponível." },
      });
    }

    const headers: Record<string, string> = {
      "Sec-WebSocket-Protocol": "siao.v1",
    };

    const upgraded = server.upgrade(request, {
      data: { principal, connectionId: createId("conn") },
      headers,
    });
    if (!upgraded) {
      return jsonResponse(400, {
        ok: false,
        error: { code: "BAD_REQUEST", message: "Upgrade WebSocket recusado." },
      });
    }
    return undefined;
  }

  open(ws: ServerWebSocket<WsData>): void {
    const principal = ws.data.principal;
    const registered = this.registry.register(
      ws,
      ws.data.connectionId,
      principal.userId,
      principal.sessionId,
    );
    if (!registered.accepted) {
      this.deps.logger.warn("ws_connection_limit", {
        userId: principal.userId,
        sessionId: principal.sessionId,
      });
      ws.close(4008, "connection_limit");
      return;
    }

    const state: ConnectionState = {
      socket: ws,
      principal,
      seq: 1,
      gate: new RequestGate(
        this.deps.config.ws.maxInFlight,
        this.deps.config.ws.maxQueue,
      ),
      expiryTimer: null,
      heartbeatTimer: null,
      pongTimer: null,
      pendingNonce: null,
    };
    this.connections.set(ws.data.connectionId, state);

    this.sendEvent(ws, state, "session.ready", {
      connectionId: ws.data.connectionId,
      protocol: 1,
      user: {
        id: principal.userId,
        name: principal.name,
        membershipRole: principal.membershipRole,
        relationship: principal.relationship,
        access: principal.access,
      },
      tenant: {
        id: principal.tenant.id,
        slug: principal.tenant.slug,
        locationEnabled: principal.tenant.locationEnabled,
      },
      heartbeatIntervalMs: this.deps.config.ws.heartbeatIntervalMs,
      maxPayloadBytes: this.deps.config.ws.maxPayloadBytes,
    });

    this.startHeartbeat(ws, state);
    this.scheduleSessionExpiry(ws, state);

    this.deps.logger.info("ws_opened", {
      connectionId: ws.data.connectionId,
      userId: principal.userId,
      tenantId: principal.tenantId,
      sessionId: principal.sessionId,
      replaced: registered.replaced,
    });
  }

  async message(ws: ServerWebSocket<WsData>, raw: string | Buffer): Promise<void> {
    const state = this.connections.get(ws.data.connectionId);
    if (!state) {
      ws.close(4001, "session_not_ready");
      return;
    }

    if (typeof raw !== "string") {
      this.sendError(ws, "unknown", new AppError("BAD_REQUEST", "Frame binário não suportado."));
      ws.close(1008, "binary_not_supported");
      return;
    }

    const bytes = new TextEncoder().encode(raw).byteLength;
    if (bytes > this.deps.config.ws.maxPayloadBytes) {
      this.sendError(
        ws,
        "unknown",
        new AppError("PAYLOAD_TOO_LARGE", "Payload acima do limite."),
      );
      ws.close(1008, "payload_too_large");
      return;
    }

    let parsed: unknown;
    try {
      parsed = JSON.parse(raw);
    } catch {
      this.sendError(ws, "unknown", new AppError("BAD_REQUEST", "JSON inválido."));
      return;
    }

    const requestId = createId("req");
    let envelope: RequestEnvelope;
    try {
      envelope = parseEnvelope(parsed);
    } catch (error) {
      this.sendError(ws, extractRequestId(parsed), error, requestId);
      return;
    }

    if (
      state.principal.accessTokenExpiresAt !== null &&
      Date.now() >= state.principal.accessTokenExpiresAt
    ) {
      this.rejectSession(ws, state, "expired", requestId, envelope.id);
      return;
    }

    const handler = this.actions.get(envelope.action);
    if (!handler) {
      this.sendError(
        ws,
        envelope.id,
        new AppError("UNSUPPORTED_ACTION", `Ação desconhecida: ${envelope.action}.`),
        requestId,
      );
      return;
    }

    const startedAt = performance.now();
    this.deps.logger.debug("ws_action_started", {
      requestId,
      connectionId: ws.data.connectionId,
      userId: state.principal.userId,
      tenantId: state.principal.tenantId,
      action: envelope.action,
      payloadBytes: bytes,
    });

    try {
      const outcome = await state.gate.run(
        async (): Promise<
          { kind: "result"; data: unknown } | { kind: "closed" }
        > => {
          let sessionState: SessionState;
          try {
            sessionState = await this.deps.authenticator.validateSession(
              state.principal,
            );
          } catch (error) {
            this.deps.logger.error("ws_session_check_error", {
              connectionId: ws.data.connectionId,
              userId: state.principal.userId,
              sessionId: state.principal.sessionId,
              error: errorMessage(error),
            });
            this.sendError(
              ws,
              envelope.id,
              new AppError("SERVICE_UNAVAILABLE", "Não foi possível validar a sessão."),
              requestId,
            );
            ws.close(1011, "session_check_failed");
            return { kind: "closed" };
          }
          if (sessionState !== "active") {
            this.rejectSession(ws, state, sessionState, requestId, envelope.id);
            return { kind: "closed" };
          }

          const context: ActionContext = {
            principal: state.principal,
            payload: envelope.payload,
            requestId,
            connection: {
              id: ws.data.connectionId,
              acknowledgePong: (nonce) => this.acknowledgePong(state, nonce),
            },
          };
          return { kind: "result", data: await handler(context) };
        },
      );

      if (outcome.kind === "closed") return;

      this.sendResponse(ws, envelope.id, outcome.data, requestId);
      this.deps.logger.info("ws_action_ok", {
        requestId,
        connectionId: ws.data.connectionId,
        userId: state.principal.userId,
        tenantId: state.principal.tenantId,
        action: envelope.action,
        durationMs: Math.round((performance.now() - startedAt) * 100) / 100,
      });
    } catch (error) {
      if (error instanceof AppError) {
        this.sendError(ws, envelope.id, error, requestId);
        this.deps.logger.warn("ws_action_failed", {
          requestId,
          connectionId: ws.data.connectionId,
          action: envelope.action,
          code: error.code,
          error: error.message,
        });
        return;
      }

      this.deps.logger.error("ws_action_error", {
        requestId,
        connectionId: ws.data.connectionId,
        action: envelope.action,
        error: errorMessage(error),
      });
      this.sendError(ws, envelope.id, new AppError("INTERNAL", "Erro interno."), requestId);
    }
  }

  close(ws: ServerWebSocket<WsData>, code: number, reason: string): void {
    const state = this.connections.get(ws.data.connectionId);
    if (!state) return;

    if (state.expiryTimer) {
      clearTimeout(state.expiryTimer);
      state.expiryTimer = null;
    }
    if (state.pongTimer) {
      clearTimeout(state.pongTimer);
      state.pongTimer = null;
    }
    if (state.heartbeatTimer) {
      clearInterval(state.heartbeatTimer);
      state.heartbeatTimer = null;
    }
    this.connections.delete(ws.data.connectionId);
    this.registry.unregister(ws.data.connectionId);

    this.deps.logger.info("ws_closed", {
      connectionId: ws.data.connectionId,
      userId: state.principal.userId,
      tenantId: state.principal.tenantId,
      code,
      reason,
    });
  }

  async closeAll(code = 1001, reason = "server_shutdown"): Promise<number> {
    const closed = this.registry.closeAll(code, reason);
    await this.registry.waitForEmpty(MAX_CLOSE_WAIT_MS);
    for (const state of this.connections.values()) {
      if (state.expiryTimer) {
        clearTimeout(state.expiryTimer);
        state.expiryTimer = null;
      }
      if (state.pongTimer) {
        clearTimeout(state.pongTimer);
        state.pongTimer = null;
      }
      if (state.heartbeatTimer) {
        clearInterval(state.heartbeatTimer);
        state.heartbeatTimer = null;
      }
    }
    return closed;
  }

  closeSession(sessionId: string, code = 4001, reason = "session_revoked"): number {
    let closed = 0;
    for (const state of this.connections.values()) {
      if (state.principal.sessionId === sessionId) {
        state.socket.close(code, reason);
        closed += 1;
      }
    }
    return closed;
  }

  get size(): number {
    return this.registry.size;
  }

  private scheduleSessionExpiry(
    ws: ServerWebSocket<WsData>,
    state: ConnectionState,
  ): void {
    const expiresAt = state.principal.accessTokenExpiresAt;
    if (expiresAt === null) return;

    const delay = expiresAt - Date.now();
    if (delay <= 0) {
      this.rejectSession(ws, state, "expired", createId("req"), "unknown");
      return;
    }

    state.expiryTimer = setTimeout(() => {
      this.deps.logger.info("ws_session_expired", {
        connectionId: ws.data.connectionId,
        userId: state.principal.userId,
        sessionId: state.principal.sessionId,
      });
      ws.close(4001, "session_expired");
    }, delay);
  }

  private rejectSession(
    ws: ServerWebSocket<WsData>,
    state: ConnectionState,
    sessionState: SessionState,
    requestId: string,
    id: string,
  ): void {
    if (sessionState === "active") return;
    const expired = sessionState === "expired";
    this.sendError(
      ws,
      id,
      new AppError(
        expired ? "AUTH_EXPIRED" : "AUTH_REQUIRED",
        expired
          ? "Sessão expirada. Faça refresh e reconecte."
          : "Sessão revogada. Faça login novamente.",
      ),
      requestId,
    );
    this.deps.logger.info("ws_session_rejected", {
      connectionId: ws.data.connectionId,
      userId: state.principal.userId,
      sessionId: state.principal.sessionId,
      reason: sessionState,
    });
    ws.close(4001, expired ? "session_expired" : "session_revoked");
  }

  private startHeartbeat(ws: ServerWebSocket<WsData>, state: ConnectionState): void {
    state.heartbeatTimer = setInterval(() => {
      if (state.pendingNonce) return;

      const nonce = createId("p");
      state.pendingNonce = nonce;
      this.sendEvent(ws, state, "session.ping", {
        nonce,
        sentAt: nowIso(),
      });
      state.pongTimer = setTimeout(() => {
        if (state.pendingNonce !== nonce) return;
        this.deps.logger.warn("ws_heartbeat_timeout", {
          connectionId: ws.data.connectionId,
          userId: state.principal.userId,
        });
        ws.close(1001, "heartbeat_timeout");
      }, this.deps.config.ws.heartbeatTimeoutMs);
    }, this.deps.config.ws.heartbeatIntervalMs);
  }

  private acknowledgePong(state: ConnectionState, nonce: string): boolean {
    if (state.pendingNonce !== nonce) return false;
    state.pendingNonce = null;
    if (state.pongTimer) {
      clearTimeout(state.pongTimer);
      state.pongTimer = null;
    }
    return true;
  }

  private sendEvent(
    ws: ServerWebSocket<WsData>,
    state: ConnectionState,
    event: string,
    payload: unknown,
  ): void {
    const seq = state.seq;
    state.seq += 1;
    sendJson(ws, {
      event,
      payload,
      meta: {
        seq,
        serverTime: nowIso(),
      },
    });
  }

  private sendResponse(
    ws: ServerWebSocket<WsData>,
    id: string,
    data: unknown,
    requestId: string,
  ): void {
    sendJson(ws, {
      id,
      ok: true,
      data,
      meta: {
        requestId,
        serverTime: nowIso(),
      },
    });
  }

  private sendError(
    ws: ServerWebSocket<WsData>,
    id: string,
    error: unknown,
    requestId = createId("req"),
  ): void {
    const body =
      error instanceof AppError
        ? {
            code: error.code,
            message: error.message,
            ...(error.details ? { details: error.details } : {}),
            ...(error.retryAfterMs !== undefined
              ? { retryAfterMs: error.retryAfterMs }
              : {}),
            retryable: error.retryable,
          }
        : {
            code: "INTERNAL" as const,
            message: "Erro interno.",
            retryable: false,
          };

    sendJson(ws, {
      id,
      ok: false,
      error: body,
      meta: {
        requestId,
        serverTime: nowIso(),
      },
    });
  }
}

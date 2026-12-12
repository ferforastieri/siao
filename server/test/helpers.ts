import { loadConfig, type AppConfig } from "../src/config.ts";
import { createLogger } from "../src/logger.ts";
import { startServer, type RunningServer } from "../src/app.ts";
import { WsAuthenticator } from "../src/auth/authenticator.ts";
import {
  JwtAccessTokenService,
  JwtTicketService,
  type TicketStore,
} from "../src/auth/jwt.ts";
import type { PrincipalRepository } from "../src/auth/principal.ts";
import type { Principal, SessionState } from "../src/auth/types.ts";
import type { ActionRegistry } from "../src/realtime/actions.ts";

export const TEST_SECRET = "test-secret-0123456789abcdef0123456789abcdef";
export const TEST_ORIGIN = "http://localhost:3000";

export interface TestConfigOverrides {
  [key: string]: string | undefined;
}

export function testConfig(overrides: TestConfigOverrides = {}): AppConfig {
  return loadConfig({
    APP_ENV: "test",
    HOST: "127.0.0.1",
    PORT: "0",
    MONGODB_URI: "mongodb://127.0.0.1:27017/siao-test",
    MONGODB_DB: "siao-test",
    JWT_SECRET: TEST_SECRET,
    PUBLIC_ORIGIN: TEST_ORIGIN,
    CORS_ORIGIN: TEST_ORIGIN,
    LOG_LEVEL: "error",
    ...overrides,
  });
}

export class FakeMongo {
  pings = 0;
  closed = false;

  async ping(): Promise<void> {
    this.pings += 1;
  }

  async close(): Promise<void> {
    this.closed = true;
  }
}

export class FakePrincipalRepository implements PrincipalRepository {
  private readonly principals = new Map<string, Principal>();
  private readonly sessionStates = new Map<string, SessionState>();

  add(principal: Principal, state: SessionState = "active"): void {
    this.principals.set(
      `${principal.userId}:${principal.tenantId}:${principal.sessionId}`,
      principal,
    );
    this.sessionStates.set(principal.sessionId, state);
  }

  revoke(sessionId: string): void {
    this.sessionStates.set(sessionId, "revoked");
  }

  async sessionState(
    _userId: string,
    _tenantId: string,
    sessionId: string,
  ): Promise<SessionState> {
    return this.sessionStates.get(sessionId) ?? "missing";
  }

  async load(userId: string, tenantId: string, sessionId: string): Promise<Principal | null> {
    if ((await this.sessionState(userId, tenantId, sessionId)) !== "active") {
      return null;
    }
    const principal = this.principals.get(`${userId}:${tenantId}:${sessionId}`);
    return principal ? { ...principal, sessionId } : null;
  }
}

interface TicketRecord {
  tokenHash: string;
  userId: string;
  tenantId: string;
  expiresAt: Date;
  usedAt: Date | null;
  createdAt: Date;
}

export class InMemoryTicketStore implements TicketStore {
  private readonly records = new Map<string, TicketRecord>();

  async insert(record: TicketRecord): Promise<void> {
    this.records.set(record.tokenHash, { ...record });
  }

  async consume(tokenHash: string, now: Date): Promise<boolean> {
    const record = this.records.get(tokenHash);
    if (!record) return false;
    if (record.usedAt) return false;
    if (record.expiresAt.getTime() <= now.getTime()) return false;
    record.usedAt = now;
    return true;
  }
}

export interface HarnessOptions {
  config?: TestConfigOverrides;
  principal?: Principal;
  principals?: FakePrincipalRepository;
  actions?: ActionRegistry;
}

export interface Harness {
  runtime: RunningServer;
  config: AppConfig;
  mongo: FakeMongo;
  accessTokens: JwtAccessTokenService;
  tickets: JwtTicketService;
  principals: FakePrincipalRepository;
  principal: Principal;
  close: () => Promise<void>;
}

export function testPrincipal(sessionId = "ses_test"): Principal {
  return {
    userId: "usr_test",
    sessionId,
    tenantId: "ten_test",
    name: "Ana",
    email: "ana@example.test",
    platformRole: null,
    membershipId: "mem_test",
    membershipRole: "member",
    relationship: "wife",
    access: ["memorias", "listas", "chat"],
    locationSharing: true,
    accessTokenExpiresAt: null,
    tenant: {
      id: "ten_test",
      name: "Família Teste",
      slug: "familia-teste",
      isDemo: false,
      locationEnabled: true,
    },
  };
}

export function startHarness(options: HarnessOptions = {}): Harness {
  const config = testConfig(options.config);
  const logger = createLogger(config.logLevel);
  const mongo = new FakeMongo();
  const accessTokens = new JwtAccessTokenService(config.jwtSecret);
  const tickets = new JwtTicketService(config.jwtSecret, new InMemoryTicketStore());
  const principals = options.principals ?? new FakePrincipalRepository();
  const principal = options.principal ?? testPrincipal();
  principals.add(principal);

  const authenticator = new WsAuthenticator({
    accessTokens,
    tickets,
    principals,
    allowedOrigins: config.allowedOrigins,
  });

  const runtime = startServer({
    config,
    logger,
    mongo,
    authenticator,
    ...(options.actions ? { actions: options.actions } : {}),
  });

  return {
    runtime,
    config,
    mongo,
    accessTokens,
    tickets,
    principals,
    principal,
    close: () => runtime.shutdown(),
  };
}

export interface ConnectOptions {
  token?: string;
  ticket?: string;
  origin?: string | null;
  protocols?: string[];
}

export function waitForOpen(ws: WebSocket): Promise<void> {
  return new Promise((resolve, reject) => {
    if (ws.readyState === WebSocket.OPEN) {
      resolve();
      return;
    }
    ws.addEventListener("open", () => resolve(), { once: true });
    ws.addEventListener(
      "error",
      () => reject(new Error("WebSocket falhou antes de abrir.")),
      { once: true },
    );
  });
}

export function waitForMessage(ws: WebSocket, timeoutMs = 1000): Promise<Record<string, unknown>> {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      reject(new Error("Timeout aguardando mensagem."));
    }, timeoutMs);

    ws.addEventListener(
      "message",
      (event) => {
        clearTimeout(timer);
        const data = typeof event.data === "string" ? event.data : "";
        try {
          const parsed: unknown = JSON.parse(data);
          if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
            reject(new Error("Mensagem não é um objeto JSON."));
            return;
          }
          resolve(parsed as Record<string, unknown>);
        } catch {
          reject(new Error("Mensagem não é JSON válido."));
        }
      },
      { once: true },
    );
  });
}

const closeEvents = new WeakMap<WebSocket, Promise<{ code: number; reason: string }>>();

function trackClose(ws: WebSocket): Promise<{ code: number; reason: string }> {
  const existing = closeEvents.get(ws);
  if (existing) return existing;
  const promise = new Promise<{ code: number; reason: string }>((resolve) => {
    ws.addEventListener(
      "close",
      (event) => {
        resolve({ code: event.code, reason: event.reason });
      },
      { once: true },
    );
  });
  closeEvents.set(ws, promise);
  return promise;
}

export function waitForClose(
  ws: WebSocket,
  timeoutMs = 1000,
): Promise<{ code: number; reason: string }> {
  const tracked = trackClose(ws);
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      reject(new Error("Timeout aguardando fechamento."));
    }, timeoutMs);

    void tracked.then(
      (event) => {
        clearTimeout(timer);
        resolve(event);
      },
      (error: unknown) => {
        clearTimeout(timer);
        reject(error instanceof Error ? error : new Error("Falha aguardando fechamento."));
      },
    );
  });
}

export async function connect(
  harness: Harness,
  options: ConnectOptions = {},
): Promise<WebSocket> {
  const url = new URL(`ws://127.0.0.1:${harness.runtime.port}/ws`);
  if (options.ticket) url.searchParams.set("ticket", options.ticket);

  const headers: Record<string, string> = {};
  if (options.origin !== null) {
    headers.Origin = options.origin ?? TEST_ORIGIN;
  }
  if (options.token) {
    headers.Cookie = `siao_access=${options.token}`;
  }

  const ws = new WebSocket(url, {
    headers,
    ...(options.protocols ? { protocols: options.protocols } : {}),
  });
  trackClose(ws);
  await waitForOpen(ws);
  return ws;
}

export async function connectReady(
  harness: Harness,
  options: ConnectOptions = {},
): Promise<{ ws: WebSocket; ready: Record<string, unknown> }> {
  const ws = await connect(harness, options);
  const ready = await waitForMessage(ws);
  return { ws, ready };
}

export async function issueTestToken(
  harness: Harness,
  expiresIn: string | number = "15m",
): Promise<string> {
  return harness.accessTokens.sign(
    {
      userId: harness.principal.userId,
      tenantId: harness.principal.tenantId,
      sessionId: harness.principal.sessionId,
    },
    expiresIn,
  );
}

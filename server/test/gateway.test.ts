import { describe, expect, test } from "bun:test";
import { JwtTicketService } from "../src/auth/jwt.ts";
import type { SessionState } from "../src/auth/types.ts";
import {
  connect,
  connectReady,
  FakePrincipalRepository,
  InMemoryTicketStore,
  issueTestToken,
  startHarness,
  TEST_ORIGIN,
  TEST_SECRET,
  testPrincipal,
  waitForClose,
  waitForMessage,
  type Harness,
} from "./helpers.ts";

class DelayedPrincipalRepository extends FakePrincipalRepository {
  activeChecks = 0;
  maxActiveChecks = 0;

  constructor(private readonly delayMs: number) {
    super();
  }

  override async sessionState(
    userId: string,
    tenantId: string,
    sessionId: string,
  ): Promise<SessionState> {
    this.activeChecks += 1;
    this.maxActiveChecks = Math.max(this.maxActiveChecks, this.activeChecks);
    await new Promise((resolve) => setTimeout(resolve, this.delayMs));
    this.activeChecks -= 1;
    return super.sessionState(userId, tenantId, sessionId);
  }
}

async function withHarness(
  run: (harness: Harness) => Promise<void>,
  options: Parameters<typeof startHarness>[0] = {},
): Promise<void> {
  const harness = startHarness(options);
  try {
    await run(harness);
  } finally {
    await harness.close();
  }
}

describe("HTTP e handshake", () => {
  test("GET /health responde 200", async () => {
    await withHarness(async (harness) => {
      const response = await fetch(`http://127.0.0.1:${harness.runtime.port}/health`);
      expect(response.status).toBe(200);
      const body = (await response.json()) as Record<string, unknown>;
      expect(body.status).toBe("ok");
      expect(body.mode).toBe("foundation");
    });
  });

  test("GET /health/ready verifica o Mongo", async () => {
    await withHarness(async (harness) => {
      const response = await fetch(
        `http://127.0.0.1:${harness.runtime.port}/health/ready`,
      );
      expect(response.status).toBe(200);
      expect(harness.mongo.pings).toBeGreaterThan(0);
    });
  });

  test("rejeita conexão sem sessão", async () => {
    await withHarness(async (harness) => {
      await expect(connect(harness, { origin: TEST_ORIGIN })).rejects.toThrow();
    });
  });

  test("rejeita cookie sem Origin", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      await expect(connect(harness, { token, origin: null })).rejects.toThrow();
    });
  });

  test("rejeita origem fora da allowlist", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      await expect(
        connect(harness, { token, origin: "https://evil.example" }),
      ).rejects.toThrow();
    });
  });

  test("rejeita subprotocolo desconhecido", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      await expect(
        connect(harness, { token, protocols: ["siao.v2"] }),
      ).rejects.toThrow();
    });
  });

  test("rejeita conexão sem subprotocolo", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      await expect(
        connect(harness, { token, protocols: [] }),
      ).rejects.toThrow();
    });
  });

  test("rejeita JWT inválido e expirado antes do upgrade", async () => {
    await withHarness(async (harness) => {
      await expect(connect(harness, { token: "invalido" })).rejects.toThrow();

      const expired = await issueTestToken(harness, -1);
      await expect(connect(harness, { token: expired })).rejects.toThrow();
    });
  });

  test("rejeita ticket expirado antes do upgrade", async () => {
    await withHarness(async (harness) => {
      const service = new JwtTicketService(
        TEST_SECRET,
        new InMemoryTicketStore(),
        -1,
      );
      const issued = await service.issue({
        userId: harness.principal.userId,
        tenantId: harness.principal.tenantId,
        sessionId: harness.principal.sessionId,
      });

      await expect(
        connect(harness, { ticket: issued.ticket, origin: null }),
      ).rejects.toThrow();
    });
  });
});

describe("WebSocket autenticado", () => {
  test("cookie válido recebe session.ready e responde ping", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      const { ws, ready } = await connectReady(harness, { token });

      expect(ready.event).toBe("session.ready");
      const payload = ready.payload as Record<string, unknown>;
      expect(payload.protocol).toBe(1);
      expect(payload.connectionId).toMatch(/^conn_/);
      expect(payload.heartbeatIntervalMs).toBe(harness.config.ws.heartbeatIntervalMs);
      expect(payload.maxPayloadBytes).toBe(harness.config.ws.maxPayloadBytes);

      ws.send(JSON.stringify({ id: "c-1", action: "ping", payload: {} }));
      const response = await waitForMessage(ws);
      expect(response.id).toBe("c-1");
      expect(response.ok).toBe(true);
      const data = response.data as Record<string, unknown>;
      expect(data.pong).toBe(true);
      expect(typeof data.serverTime).toBe("string");

      ws.close();
    });
  });

  test("echo devolve o payload e rejeita ação desconhecida", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      const { ws } = await connectReady(harness, { token });

      ws.send(
        JSON.stringify({
          id: "c-2",
          action: "echo",
          payload: { hello: "siao", nested: { ok: true } },
        }),
      );
      const echo = await waitForMessage(ws);
      expect(echo.ok).toBe(true);
      expect(echo.data).toEqual({ hello: "siao", nested: { ok: true } });

      ws.send(JSON.stringify({ id: "c-3", action: "nao.existe", payload: {} }));
      const unknown = await waitForMessage(ws);
      expect(unknown.ok).toBe(false);
      const error = unknown.error as Record<string, unknown>;
      expect(error.code).toBe("UNSUPPORTED_ACTION");

      ws.close();
    });
  });

  test("ticket é aceito uma vez e rejeitado na segunda", async () => {
    await withHarness(async (harness) => {
      const issued = await harness.tickets.issue({
        userId: harness.principal.userId,
        tenantId: harness.principal.tenantId,
        sessionId: harness.principal.sessionId,
      });

      const { ws, ready } = await connectReady(harness, {
        ticket: issued.ticket,
        origin: null,
      });
      expect(ready.event).toBe("session.ready");
      ws.close();

      await expect(
        connect(harness, { ticket: issued.ticket, origin: null }),
      ).rejects.toThrow();
    });
  });

  test("uma nova conexão da mesma sessão fecha a anterior com 4001", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      const first = await connectReady(harness, { token });
      const firstClosed = waitForClose(first.ws);

      const second = await connectReady(harness, { token });
      const closed = await firstClosed;

      expect(closed.code).toBe(4001);
      second.ws.close();
    });
  });

  test("heartbeat sem pong fecha com 1001", async () => {
    await withHarness(
      async (harness) => {
        const token = await issueTestToken(harness);
        const { ws } = await connectReady(harness, { token });
        const closed = await waitForClose(ws, 2000);
        expect(closed.code).toBe(1001);
      },
      {
        config: {
          WS_HEARTBEAT_INTERVAL_MS: "20",
          WS_HEARTBEAT_TIMEOUT_MS: "20",
        },
      },
    );
  });

  test("fecha o socket no vencimento do access token", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness, "1s");
      const { ws } = await connectReady(harness, { token });
      const closed = await waitForClose(ws, 3000);
      expect(closed.code).toBe(4001);
      expect(closed.reason).toBe("session_expired");
    });
  });

  test("sessão revogada fecha o socket e impede reconexão", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      const { ws } = await connectReady(harness, { token });
      const closed = waitForClose(ws, 2000);
      const responsePromise = waitForMessage(ws);

      harness.principals.revoke(harness.principal.sessionId);
      ws.send(JSON.stringify({ id: "rev-1", action: "ping", payload: {} }));

      const response = await responsePromise;
      expect(response.ok).toBe(false);
      expect((response.error as Record<string, unknown>).code).toBe("AUTH_REQUIRED");
      expect((await closed).code).toBe(4001);
      await expect(connect(harness, { token })).rejects.toThrow();
    });
  });

  test("closeSession derruba a conexão da sessão", async () => {
    await withHarness(async (harness) => {
      const token = await issueTestToken(harness);
      const { ws } = await connectReady(harness, { token });
      const closed = waitForClose(ws, 2000);

      expect(harness.runtime.gateway.closeSession(harness.principal.sessionId)).toBe(1);
      expect((await closed).code).toBe(4001);
    });
  });

  test("sexta conexão do mesmo usuário fecha com 4008", async () => {
    await withHarness(async (harness) => {
      const sockets: WebSocket[] = [];
      for (let index = 0; index < 5; index += 1) {
        const principal = testPrincipal(`ses_limit_${index}`);
        harness.principals.add(principal);
        const token = await harness.accessTokens.sign({
          userId: principal.userId,
          tenantId: principal.tenantId,
          sessionId: principal.sessionId,
        });
        const { ws } = await connectReady(harness, { token });
        sockets.push(ws);
      }

      const extra = testPrincipal("ses_limit_5");
      harness.principals.add(extra);
      const extraToken = await harness.accessTokens.sign({
        userId: extra.userId,
        tenantId: extra.tenantId,
        sessionId: extra.sessionId,
      });
      const extraWs = await connect(harness, { token: extraToken });
      const closed = await waitForClose(extraWs, 2000);
      expect(closed.code).toBe(4008);

      for (const socket of sockets) socket.close();
    });
  });

  test("RATE_LIMITED inclui retryAfterMs", async () => {
    let release!: () => void;
    const hold = new Promise<void>((resolve) => {
      release = resolve;
    });
    const actions = new Map([
      [
        "hold",
        async () => {
          await hold;
          return { ok: true };
        },
      ],
    ]);

    await withHarness(
      async (harness) => {
        const token = await issueTestToken(harness);
        const { ws } = await connectReady(harness, { token });
        const responsePromise = waitForMessage(ws);

        ws.send(JSON.stringify({ id: "hold-1", action: "hold", payload: {} }));
        ws.send(JSON.stringify({ id: "hold-2", action: "hold", payload: {} }));
        ws.send(JSON.stringify({ id: "hold-3", action: "hold", payload: {} }));

        const response = await responsePromise;
        expect(response.ok).toBe(false);
        const error = response.error as Record<string, unknown>;
        expect(error.code).toBe("RATE_LIMITED");
        expect(error.retryAfterMs).toBe(1000);
        release();
        ws.close();
      },
      {
        config: { WS_MAX_IN_FLIGHT: "1", WS_MAX_QUEUE: "1" },
        actions,
      },
    );
  });

  test("consulta de sessão conta no limite de ações em voo", async () => {
    const principals = new DelayedPrincipalRepository(15);
    const total = 30;

    await withHarness(
      async (harness) => {
        const token = await issueTestToken(harness);
        const { ws } = await connectReady(harness, { token });
        principals.maxActiveChecks = 0;

        const responses = new Promise<void>((resolve, reject) => {
          let received = 0;
          const timer = setTimeout(
            () => reject(new Error("Timeout aguardando 30 respostas.")),
            5000,
          );
          ws.addEventListener("message", (event) => {
            const message = JSON.parse(String(event.data)) as Record<string, unknown>;
            if (typeof message.id !== "string") return;
            received += 1;
            if (received === total) {
              clearTimeout(timer);
              resolve();
            }
          });
        });

        for (let index = 0; index < total; index += 1) {
          ws.send(
            JSON.stringify({
              id: `sess-${index}`,
              action: "ping",
              payload: {},
            }),
          );
        }

        await responses;
        expect(principals.maxActiveChecks).toBeGreaterThan(0);
        expect(principals.maxActiveChecks).toBeLessThanOrEqual(2);
        ws.close();
      },
      {
        config: { WS_MAX_IN_FLIGHT: "2", WS_MAX_QUEUE: "32" },
        principals,
      },
    );
  });

  test("payload acima do limite recebe PAYLOAD_TOO_LARGE", async () => {
    await withHarness(
      async (harness) => {
        const token = await issueTestToken(harness);
        const { ws } = await connectReady(harness, { token });
        const closed = waitForClose(ws, 2000);

        ws.send(
          JSON.stringify({
            id: "big-1",
            action: "echo",
            payload: { text: "x".repeat(2048) },
          }),
        );

        const response = await waitForMessage(ws);
        expect(response.ok).toBe(false);
        const error = response.error as Record<string, unknown>;
        expect(error.code).toBe("PAYLOAD_TOO_LARGE");
        expect((await closed).code).toBe(1008);
      },
      { config: { WS_MAX_PAYLOAD_BYTES: "1024" } },
    );
  });
});

describe("shutdown", () => {
  test("fecha conexões e o cliente Mongo", async () => {
    const harness = startHarness();
    const token = await issueTestToken(harness);
    const { ws } = await connectReady(harness, { token });
    const closed = waitForClose(ws, 2000);

    await harness.close();

    expect((await closed).code).toBe(1001);
    expect(harness.mongo.closed).toBe(true);
    expect(harness.runtime.server.pendingWebSockets).toBe(0);
  });
});

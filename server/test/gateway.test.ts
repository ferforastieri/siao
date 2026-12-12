import { describe, expect, test } from "bun:test";
import {
  connect,
  connectReady,
  issueTestToken,
  startHarness,
  waitForClose,
  waitForMessage,
  TEST_ORIGIN,
  type Harness,
} from "./helpers.ts";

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

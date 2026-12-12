import { Elysia, type AnyElysia } from "elysia";
import { type Server } from "bun";
import type { AppConfig } from "./config.ts";
import { AppError, HandshakeError, type ErrorCode } from "./errors.ts";
import { nowIso } from "./ids.ts";
import { errorMessage, type Logger } from "./logger.ts";
import type { MongoConnection } from "./db/mongo.ts";
import type { WsAuthenticator } from "./auth/authenticator.ts";
import type { ActionRegistry } from "./realtime/actions.ts";
import { WsGateway, type WsData } from "./realtime/gateway.ts";

export interface AppDependencies {
  config: AppConfig;
  logger: Logger;
  mongo: Pick<MongoConnection, "ping" | "close">;
  authenticator: WsAuthenticator;
  actions?: ActionRegistry;
}

export interface HttpApp {
  app: AnyElysia;
  gateway: WsGateway;
}

export interface RunningServer {
  server: Server<WsData>;
  gateway: WsGateway;
  port: number;
  shutdown: () => Promise<void>;
}

const HTTP_STATUS: Readonly<Record<ErrorCode, number>> = {
  BAD_REQUEST: 400,
  VALIDATION_FAILED: 422,
  AUTH_REQUIRED: 401,
  AUTH_EXPIRED: 401,
  FORBIDDEN: 403,
  NOT_FOUND: 404,
  CONFLICT: 409,
  MUTATION_IN_PROGRESS: 409,
  RATE_LIMITED: 429,
  PAYLOAD_TOO_LARGE: 413,
  UNSUPPORTED_ACTION: 400,
  DEMO_RESTRICTED: 403,
  QUOTA_EXCEEDED: 403,
  SERVICE_UNAVAILABLE: 503,
  INTERNAL: 500,
};

function errorPayload(error: AppError): {
  code: ErrorCode;
  message: string;
  details?: unknown;
  retryAfterMs?: number;
  retryable: boolean;
} {
  return {
    code: error.code,
    message: error.message,
    ...(error.details ? { details: error.details } : {}),
    ...(error.retryAfterMs !== undefined ? { retryAfterMs: error.retryAfterMs } : {}),
    retryable: error.retryable,
  };
}

export function createHttpApp(dependencies: AppDependencies): HttpApp {
  const { logger, mongo } = dependencies;
  const gateway = new WsGateway({
    config: dependencies.config,
    logger,
    authenticator: dependencies.authenticator,
    ...(dependencies.actions ? { actions: dependencies.actions } : {}),
  });

  const app = new Elysia({ name: "siao-server" })
    .onError(({ code, error, set }) => {
      if (code === "NOT_FOUND") {
        set.status = 404;
        return {
          ok: false,
          error: {
            code: "NOT_FOUND",
            message: "Rota não encontrada.",
          },
        };
      }

      if (error instanceof HandshakeError) {
        set.status = error.status;
        return {
          ok: false,
          error: {
            code: error.code,
            message: error.message,
          },
        };
      }

      if (error instanceof AppError) {
        set.status = HTTP_STATUS[error.code];
        return { ok: false, error: errorPayload(error) };
      }

      logger.error("http_error", { error: errorMessage(error) });
      set.status = 500;
      return {
        ok: false,
        error: {
          code: "INTERNAL",
          message: "Erro interno.",
        },
      };
    })
    .get("/health", () => ({
      status: "ok",
      app: "siao",
      mode: "foundation",
      timestamp: nowIso(),
      uptimeSeconds: Math.floor(process.uptime()),
    }))
    .get("/health/ready", async ({ set }) => {
      try {
        await mongo.ping();
        return {
          status: "ready",
          checks: { mongo: "ok" },
          timestamp: nowIso(),
        };
      } catch (error) {
        logger.warn("health_ready_failed", { error: errorMessage(error) });
        set.status = 503;
        return {
          status: "unavailable",
          checks: { mongo: "down" },
          timestamp: nowIso(),
        };
      }
    });

  return { app, gateway };
}

export function startServer(dependencies: AppDependencies): RunningServer {
  const { app, gateway } = createHttpApp(dependencies);
  const { config, logger, mongo } = dependencies;

  const server = Bun.serve<WsData>({
    port: config.port,
    hostname: config.host,
    development: config.appEnv === "development",
    websocket: {
      maxPayloadLength: config.ws.maxPayloadBytes + 64 * 1024,
      open: (ws) => gateway.open(ws),
      message: (ws, message) => gateway.message(ws, message),
      close: (ws, code, reason) => gateway.close(ws, code, reason),
    },
    async fetch(request, bunServer) {
      const url = new URL(request.url);
      if (url.pathname === "/ws") {
        return gateway.handleUpgrade(request, bunServer);
      }
      return app.fetch(request);
    },
  });

  let shutdownPromise: Promise<void> | null = null;
  const shutdown = (): Promise<void> => {
    shutdownPromise ??= (async () => {
      logger.info("shutdown_started");
      const errors: unknown[] = [];
      const closed = await gateway.closeAll();

      try {
        server.stop(true);
      } catch (error) {
        errors.push(error);
        logger.warn("shutdown_http_error", { error: errorMessage(error) });
      }

      try {
        await mongo.close();
      } catch (error) {
        errors.push(error);
        logger.error("shutdown_mongo_error", { error: errorMessage(error) });
      }

      logger.info("shutdown_complete", { connections: closed });
      if (errors.length > 0) {
        throw new AggregateError(errors, "Falha ao encerrar o servidor.");
      }
    })();
    return shutdownPromise;
  };

  return { server, gateway, port: server.port ?? config.port, shutdown };
}

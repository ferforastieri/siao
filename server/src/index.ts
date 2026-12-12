import { startServer, type RunningServer } from "./app.ts";
import { WsAuthenticator } from "./auth/authenticator.ts";
import { JwtAccessTokenService, JwtTicketService } from "./auth/jwt.ts";
import { MongoTicketStore } from "./auth/mongo-ticket-store.ts";
import { MongoPrincipalRepository } from "./auth/principal.ts";
import { loadConfig } from "./config.ts";
import { ensureIndexes } from "./db/indexes.ts";
import { connectMongo } from "./db/mongo.ts";
import { createLogger, errorMessage } from "./logger.ts";

async function main(): Promise<void> {
  const config = loadConfig();
  const logger = createLogger(config.logLevel);

  if (config.jwtSecretGenerated) {
    logger.warn("dev_jwt_secret_generated", {
      appEnv: config.appEnv,
      note: "Tokens serão invalidados a cada reinício. Configure JWT_SECRET.",
    });
  }
  if (config.mediaTmpDir || config.mediaQuarantineDir) {
    logger.info("media_directories_configured", {
      tmp: config.mediaTmpDir,
      quarantine: config.mediaQuarantineDir,
    });
  }

  const mongo = await connectMongo(config, logger);
  try {
    await ensureIndexes(mongo.db, undefined, logger);
  } catch (error) {
    await mongo.close();
    throw error;
  }

  const accessTokens = new JwtAccessTokenService(config.jwtSecret);
  const tickets = new JwtTicketService(config.jwtSecret, new MongoTicketStore(mongo.db));
  const principals = new MongoPrincipalRepository(mongo.db);
  const authenticator = new WsAuthenticator({
    accessTokens,
    tickets,
    principals,
    allowedOrigins: config.allowedOrigins,
  });

  let runtime: RunningServer;
  try {
    runtime = startServer({
      config,
      logger,
      mongo,
      authenticator,
    });
  } catch (error) {
    await mongo.close();
    throw error;
  }

  logger.info("server_started", {
    host: config.host,
    port: runtime.port,
    appEnv: config.appEnv,
    origins: config.allowedOrigins.join(","),
    heartbeatIntervalMs: config.ws.heartbeatIntervalMs,
    heartbeatTimeoutMs: config.ws.heartbeatTimeoutMs,
    maxPayloadBytes: config.ws.maxPayloadBytes,
  });

  let shuttingDown = false;
  const stop = async (signal: string): Promise<void> => {
    if (shuttingDown) return;
    shuttingDown = true;
    logger.info("signal_received", { signal });

    const timer = setTimeout(() => {
      logger.error("shutdown_timeout", { timeoutMs: config.shutdownTimeoutMs });
      process.exit(1);
    }, config.shutdownTimeoutMs);

    try {
      await runtime.shutdown();
      clearTimeout(timer);
      process.exit(0);
    } catch (error) {
      clearTimeout(timer);
      logger.error("shutdown_failed", { error: errorMessage(error) });
      process.exit(1);
    }
  };

  process.on("SIGTERM", () => {
    void stop("SIGTERM");
  });
  process.on("SIGINT", () => {
    void stop("SIGINT");
  });
}

try {
  await main();
} catch (error) {
  console.error(
    JSON.stringify({
      time: new Date().toISOString(),
      level: "error",
      event: "startup_failed",
      error: errorMessage(error),
    }),
  );
  process.exitCode = 1;
}

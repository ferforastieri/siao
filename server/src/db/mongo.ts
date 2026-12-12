import { MongoClient, type Db } from "mongodb";
import type { AppConfig } from "../config.ts";
import { errorMessage, type Logger } from "../logger.ts";

export interface MongoConnection {
  readonly client: MongoClient;
  readonly db: Db;
  ping(): Promise<void>;
  close(): Promise<void>;
}

export async function connectMongo(
  config: AppConfig,
  logger: Logger,
): Promise<MongoConnection> {
  const client = new MongoClient(config.mongoUri, {
    appName: "siao-server",
    serverSelectionTimeoutMS: 5000,
    connectTimeoutMS: 5000,
  });

  try {
    await client.connect();
    const db = client.db(config.mongoDb);
    await db.command({ ping: 1 });
    let closed = false;

    logger.info("mongo_connected", { database: config.mongoDb });

    return {
      client,
      db,
      async ping(): Promise<void> {
        await db.command({ ping: 1 });
      },
      async close(): Promise<void> {
        if (closed) return;
        closed = true;
        await client.close();
      },
    };
  } catch (error) {
    await client.close().catch(() => undefined);
    logger.error("mongo_connection_failed", { error: errorMessage(error) });
    throw error;
  }
}

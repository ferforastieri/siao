import { loadConfig } from "../config.ts";
import { errorMessage, createLogger } from "../logger.ts";
import { ensureIndexes } from "./indexes.ts";
import { connectMongo } from "./mongo.ts";

const config = loadConfig();
const logger = createLogger(config.logLevel);

try {
  const mongo = await connectMongo(config, logger);
  try {
    const results = await ensureIndexes(mongo.db, undefined, logger);
    logger.info("indexes_complete", { collections: results.length });
  } finally {
    await mongo.close();
  }
} catch (error) {
  logger.error("indexes_failed", { error: errorMessage(error) });
  process.exitCode = 1;
}

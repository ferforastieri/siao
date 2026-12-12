import { randomBytes } from "node:crypto";

export type AppEnv = "development" | "test" | "production";
export type LogLevel = "debug" | "info" | "warn" | "error";

export interface WsConfig {
  heartbeatIntervalMs: number;
  heartbeatTimeoutMs: number;
  maxPayloadBytes: number;
  maxConnectionsPerUser: number;
  maxInFlight: number;
  maxQueue: number;
}

export interface AppConfig {
  appEnv: AppEnv;
  host: string;
  port: number;
  mongoUri: string;
  mongoDb: string;
  jwtSecret: string;
  jwtSecretGenerated: boolean;
  publicOrigin: string;
  allowedOrigins: string[];
  logLevel: LogLevel;
  shutdownTimeoutMs: number;
  mediaTmpDir: string | null;
  mediaQuarantineDir: string | null;
  ws: WsConfig;
}

export class ConfigError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "ConfigError";
  }
}

type EnvSource = Record<string, string | undefined>;

const APP_ENVS: readonly AppEnv[] = ["development", "test", "production"];
const LOG_LEVELS: readonly LogLevel[] = ["debug", "info", "warn", "error"];

function read(source: EnvSource, name: string): string | undefined {
  const value = source[name]?.trim();
  return value ? value : undefined;
}

function readEnum<T extends string>(
  source: EnvSource,
  name: string,
  values: readonly T[],
  fallback: T,
): T {
  const raw = read(source, name);
  if (!raw) return fallback;
  if (!values.includes(raw as T)) {
    throw new ConfigError(`${name} deve ser um de: ${values.join(", ")}.`);
  }
  return raw as T;
}

function readInteger(
  source: EnvSource,
  name: string,
  fallback: number,
  min: number,
  max: number,
): number {
  const raw = read(source, name);
  if (!raw) return fallback;
  if (!/^\d+$/.test(raw)) {
    throw new ConfigError(`${name} deve ser um inteiro.`);
  }
  const value = Number(raw);
  if (!Number.isSafeInteger(value) || value < min || value > max) {
    throw new ConfigError(`${name} deve estar entre ${min} e ${max}.`);
  }
  return value;
}

function readOrigin(source: EnvSource, name: string, fallback?: string): string {
  const raw = read(source, name) ?? fallback;
  if (!raw) throw new ConfigError(`${name} é obrigatório.`);
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    throw new ConfigError(`${name} deve ser uma URL absoluta.`);
  }
  if (url.protocol !== "http:" && url.protocol !== "https:") {
    throw new ConfigError(`${name} deve usar http ou https.`);
  }
  if (url.pathname !== "/" || url.search || url.hash) {
    throw new ConfigError(`${name} deve conter apenas a origem, sem caminho.`);
  }
  return url.origin;
}

function readOrigins(source: EnvSource, name: string, fallback: string): string[] {
  const raw = read(source, name);
  if (!raw) return [fallback];
  const values = raw
    .split(",")
    .map((value) => value.trim())
    .filter(Boolean)
    .map((value) => {
      try {
        const url = new URL(value);
        if (url.protocol !== "http:" && url.protocol !== "https:") {
          throw new Error("protocol");
        }
        if (url.pathname !== "/" || url.search || url.hash) {
          throw new Error("origin");
        }
        return url.origin;
      } catch {
        throw new ConfigError(`${name} contém uma origem inválida: ${value}.`);
      }
    });
  return [...new Set(values)];
}

function readOptionalAbsolutePath(source: EnvSource, name: string): string | null {
  const raw = read(source, name);
  if (!raw) return null;
  if (!raw.startsWith("/")) {
    throw new ConfigError(`${name} deve ser um caminho absoluto.`);
  }
  return raw;
}

export function loadConfig(source: EnvSource = process.env): AppConfig {
  const appEnv = readEnum(source, "APP_ENV", APP_ENVS, "development");
  const production = appEnv === "production";
  const host = read(source, "HOST") ?? "127.0.0.1";
  const port = readInteger(source, "PORT", 3000, 0, 65535);
  const mongoDb = read(source, "MONGODB_DB") ?? "siao";
  const mongoUri =
    read(source, "MONGODB_URI") ??
    (production ? undefined : "mongodb://127.0.0.1:27017/siao");

  if (!mongoUri) {
    throw new ConfigError("MONGODB_URI é obrigatório em produção.");
  }

  const publicOrigin = readOrigin(
    source,
    "PUBLIC_ORIGIN",
    production ? undefined : "http://localhost:3000",
  );
  const allowedOrigins = readOrigins(source, "CORS_ORIGIN", publicOrigin);

  const configuredSecret = read(source, "JWT_SECRET");
  if (configuredSecret && configuredSecret.length < 32) {
    throw new ConfigError("JWT_SECRET deve ter pelo menos 32 caracteres.");
  }
  if (production && !configuredSecret) {
    throw new ConfigError("JWT_SECRET é obrigatório em produção.");
  }
  const jwtSecret = configuredSecret ?? randomBytes(32).toString("hex");

  const mediaTmpDir = readOptionalAbsolutePath(source, "MEDIA_TMP_DIR");
  const mediaQuarantineDir = readOptionalAbsolutePath(source, "MEDIA_QUARANTINE_DIR");
  if (mediaTmpDir && mediaQuarantineDir && mediaTmpDir === mediaQuarantineDir) {
    throw new ConfigError("MEDIA_TMP_DIR e MEDIA_QUARANTINE_DIR devem ser diferentes.");
  }

  return {
    appEnv,
    host,
    port,
    mongoUri,
    mongoDb,
    jwtSecret,
    jwtSecretGenerated: !configuredSecret,
    publicOrigin,
    allowedOrigins,
    logLevel: readEnum(source, "LOG_LEVEL", LOG_LEVELS, "info"),
    shutdownTimeoutMs: readInteger(source, "SHUTDOWN_TIMEOUT_MS", 20000, 1000, 60000),
    mediaTmpDir,
    mediaQuarantineDir,
    ws: {
      heartbeatIntervalMs: readInteger(
        source,
        "WS_HEARTBEAT_INTERVAL_MS",
        25000,
        10,
        300000,
      ),
      heartbeatTimeoutMs: readInteger(
        source,
        "WS_HEARTBEAT_TIMEOUT_MS",
        10000,
        10,
        300000,
      ),
      maxPayloadBytes: readInteger(
        source,
        "WS_MAX_PAYLOAD_BYTES",
        262144,
        1024,
        16 * 1024 * 1024,
      ),
      maxConnectionsPerUser: readInteger(
        source,
        "WS_MAX_CONNECTIONS_PER_USER",
        5,
        1,
        100,
      ),
      maxInFlight: readInteger(source, "WS_MAX_IN_FLIGHT", 8, 1, 100),
      maxQueue: readInteger(source, "WS_MAX_QUEUE", 32, 0, 1000),
    },
  };
}

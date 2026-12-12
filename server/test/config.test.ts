import { describe, expect, test } from "bun:test";
import { ConfigError, loadConfig } from "../src/config.ts";

const base = {
  APP_ENV: "test",
  MONGODB_URI: "mongodb://127.0.0.1:27017/siao-test",
  JWT_SECRET: "test-secret-0123456789abcdef0123456789abcdef",
  PUBLIC_ORIGIN: "http://localhost:3000",
};

describe("loadConfig", () => {
  test("carrega valores válidos e normaliza origens", () => {
    const config = loadConfig({
      ...base,
      PORT: "0",
      CORS_ORIGIN: "http://localhost:3000, https://siao.vira.ia.br",
      WS_MAX_PAYLOAD_BYTES: "1024",
    });

    expect(config.port).toBe(0);
    expect(config.allowedOrigins).toEqual([
      "http://localhost:3000",
      "https://siao.vira.ia.br",
    ]);
    expect(config.ws.maxPayloadBytes).toBe(1024);
    expect(config.jwtSecretGenerated).toBe(false);
  });

  test("exige JWT_SECRET em produção", () => {
    expect(() =>
      loadConfig({
        APP_ENV: "production",
        MONGODB_URI: "mongodb://127.0.0.1:27017/siao",
        PUBLIC_ORIGIN: "https://siao.vira.ia.br",
      }),
    ).toThrow(ConfigError);
  });

  test("gera segredo efêmero fora de produção", () => {
    const config = loadConfig({
      APP_ENV: "development",
      JWT_SECRET: undefined,
    });

    expect(config.jwtSecretGenerated).toBe(true);
    expect(config.jwtSecret.length).toBe(64);
  });

  test("rejeita porta e payload inválidos", () => {
    expect(() => loadConfig({ ...base, PORT: "abc" })).toThrow(ConfigError);
    expect(() => loadConfig({ ...base, WS_MAX_PAYLOAD_BYTES: "10" })).toThrow(ConfigError);
  });

  test("rejeita origem com caminho", () => {
    expect(() =>
      loadConfig({ ...base, PUBLIC_ORIGIN: "https://siao.vira.ia.br/app" }),
    ).toThrow(ConfigError);
  });

  test("rejeita pastas de mídia iguais", () => {
    expect(() =>
      loadConfig({
        ...base,
        MEDIA_TMP_DIR: "/opt/siao/shared/tmp",
        MEDIA_QUARANTINE_DIR: "/opt/siao/shared/tmp",
      }),
    ).toThrow(ConfigError);
  });
});

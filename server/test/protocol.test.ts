import { describe, expect, test } from "bun:test";
import { AppError } from "../src/errors.ts";
import { extractRequestId, parseEnvelope, requireString } from "../src/realtime/protocol.ts";

describe("envelope", () => {
  test("aceita envelope mínimo e payload padrão", () => {
    const envelope = parseEnvelope({ id: "c-1", action: "ping" });
    expect(envelope).toEqual({ id: "c-1", action: "ping", payload: {} });
  });

  test("rejeita id e action inválidos", () => {
    expect(() => parseEnvelope({ action: "ping" })).toThrow(AppError);
    expect(() => parseEnvelope({ id: "x".repeat(65), action: "ping" })).toThrow(AppError);
    expect(() => parseEnvelope({ id: "c-1" })).toThrow(AppError);
  });

  test("rejeita payload que não é objeto", () => {
    expect(() => parseEnvelope({ id: "c-1", action: "echo", payload: [] })).toThrow(
      AppError,
    );
  });

  test("extrai id seguro para erro", () => {
    expect(extractRequestId({ id: "c-1" })).toBe("c-1");
    expect(extractRequestId({ id: 42 })).toBe("unknown");
    expect(extractRequestId(null)).toBe("unknown");
  });

  test("valida string obrigatória", () => {
    expect(requireString({ nonce: "p_1" }, "nonce")).toBe("p_1");
    expect(() => requireString({ nonce: "" }, "nonce")).toThrow(AppError);
    expect(() => requireString({}, "nonce")).toThrow(AppError);
  });
});

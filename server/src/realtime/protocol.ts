import { AppError } from "../errors.ts";

export interface RequestEnvelope {
  id: string;
  action: string;
  payload: Record<string, unknown>;
}

export function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export function extractRequestId(value: unknown): string {
  if (!isRecord(value)) return "unknown";
  const id = value.id;
  return typeof id === "string" && id.length > 0 && id.length <= 64 ? id : "unknown";
}

export function parseEnvelope(value: unknown): RequestEnvelope {
  if (!isRecord(value)) {
    throw new AppError("BAD_REQUEST", "Envelope deve ser um objeto JSON.");
  }

  const id = value.id;
  if (typeof id !== "string" || id.length < 1 || id.length > 64) {
    throw new AppError("BAD_REQUEST", "O campo id deve ter entre 1 e 64 caracteres.");
  }

  const action = value.action;
  if (typeof action !== "string" || action.length < 1 || action.length > 100) {
    throw new AppError("BAD_REQUEST", "O campo action deve ter entre 1 e 100 caracteres.");
  }

  const payload = value.payload ?? {};
  if (!isRecord(payload)) {
    throw new AppError("VALIDATION_FAILED", "O payload deve ser um objeto.", {
      details: [{ path: "payload", message: "payload deve ser um objeto" }],
    });
  }

  return { id, action, payload };
}

export function requireString(
  payload: Record<string, unknown>,
  field: string,
  maxLength = 200,
): string {
  const value = payload[field];
  if (typeof value !== "string" || value.length === 0 || value.length > maxLength) {
    throw new AppError("VALIDATION_FAILED", `O campo ${field} é obrigatório.`, {
      details: [{ path: field, message: `${field} deve ser uma string não vazia` }],
    });
  }
  return value;
}

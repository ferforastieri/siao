export type ErrorCode =
  | "BAD_REQUEST"
  | "VALIDATION_FAILED"
  | "AUTH_REQUIRED"
  | "AUTH_EXPIRED"
  | "FORBIDDEN"
  | "NOT_FOUND"
  | "CONFLICT"
  | "MUTATION_IN_PROGRESS"
  | "RATE_LIMITED"
  | "PAYLOAD_TOO_LARGE"
  | "UNSUPPORTED_ACTION"
  | "DEMO_RESTRICTED"
  | "QUOTA_EXCEEDED"
  | "SERVICE_UNAVAILABLE"
  | "INTERNAL";

export interface ErrorDetail {
  path: string;
  message: string;
}

export interface ErrorBody {
  code: ErrorCode;
  message: string;
  details?: ErrorDetail[];
  retryAfterMs?: number;
  retryable: boolean;
}

const RETRYABLE: Readonly<Record<ErrorCode, boolean>> = {
  BAD_REQUEST: false,
  VALIDATION_FAILED: false,
  AUTH_REQUIRED: false,
  AUTH_EXPIRED: true,
  FORBIDDEN: false,
  NOT_FOUND: false,
  CONFLICT: false,
  MUTATION_IN_PROGRESS: true,
  RATE_LIMITED: true,
  PAYLOAD_TOO_LARGE: false,
  UNSUPPORTED_ACTION: false,
  DEMO_RESTRICTED: false,
  QUOTA_EXCEEDED: false,
  SERVICE_UNAVAILABLE: true,
  INTERNAL: false,
};

export class AppError extends Error {
  readonly code: ErrorCode;
  readonly details: ErrorDetail[] | undefined;
  readonly retryAfterMs: number | undefined;
  readonly retryable: boolean;

  constructor(
    code: ErrorCode,
    message: string,
    options: {
      details?: ErrorDetail[];
      retryAfterMs?: number;
      retryable?: boolean;
      cause?: unknown;
    } = {},
  ) {
    super(message, { cause: options.cause });
    this.name = "AppError";
    this.code = code;
    this.details = options.details;
    this.retryAfterMs = options.retryAfterMs;
    this.retryable = options.retryable ?? RETRYABLE[code];
  }
}

export class HandshakeError extends Error {
  readonly status: 400 | 401 | 403 | 503;
  readonly code: ErrorCode;

  constructor(status: 400 | 401 | 403 | 503, code: ErrorCode, message: string) {
    super(message);
    this.name = "HandshakeError";
    this.status = status;
    this.code = code;
  }
}

export function toErrorBody(error: unknown): ErrorBody {
  if (error instanceof AppError) {
    return {
      code: error.code,
      message: error.message,
      ...(error.details ? { details: error.details } : {}),
      ...(error.retryAfterMs !== undefined ? { retryAfterMs: error.retryAfterMs } : {}),
      retryable: error.retryable,
    };
  }
  return {
    code: "INTERNAL",
    message: "Erro interno.",
    retryable: false,
  };
}

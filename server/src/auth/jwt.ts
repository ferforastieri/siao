import { jwtVerify, SignJWT, type JWTPayload } from "jose";
import { HandshakeError } from "../errors.ts";
import { sha256Hex } from "../ids.ts";
import type { AccessClaims, SessionClaims, TicketClaims } from "./types.ts";

export const JWT_ISSUER = "siao-api";
export const ACCESS_AUDIENCE = "siao-app";
export const TICKET_AUDIENCE = "siao-ws-ticket";

const encoder = new TextEncoder();

function authError(message = "Sessão inválida ou expirada."): HandshakeError {
  return new HandshakeError(401, "AUTH_REQUIRED", message);
}

function ticketError(message = "Ticket inválido, expirado ou já usado."): HandshakeError {
  return new HandshakeError(401, "AUTH_REQUIRED", message);
}

function readString(payload: JWTPayload, key: string): string {
  const value = payload[key];
  if (typeof value !== "string" || value.length === 0) {
    throw authError();
  }
  return value;
}

function readNumber(payload: JWTPayload, key: string): number {
  const value = payload[key];
  if (typeof value !== "number" || !Number.isFinite(value)) {
    throw authError();
  }
  return value;
}

export interface AccessTokenService {
  verify(token: string): Promise<AccessClaims>;
}

export class JwtAccessTokenService implements AccessTokenService {
  private readonly key: Uint8Array;

  constructor(secret: string) {
    this.key = encoder.encode(secret);
  }

  async verify(token: string): Promise<AccessClaims> {
    let payload: JWTPayload;
    try {
      const result = await jwtVerify(token, this.key, {
        issuer: JWT_ISSUER,
        audience: ACCESS_AUDIENCE,
        algorithms: ["HS256"],
        requiredClaims: ["exp"],
      });
      payload = result.payload;
    } catch {
      throw authError();
    }

    return {
      userId: readString(payload, "sub"),
      tenantId: readString(payload, "tenantId"),
      sessionId: readString(payload, "sid"),
      expiresAt: readNumber(payload, "exp") * 1000,
    };
  }

  async sign(claims: SessionClaims, expiresIn: string | number = "15m"): Promise<string> {
    return new SignJWT({ tenantId: claims.tenantId, sid: claims.sessionId })
      .setProtectedHeader({ alg: "HS256" })
      .setSubject(claims.userId)
      .setIssuer(JWT_ISSUER)
      .setAudience(ACCESS_AUDIENCE)
      .setIssuedAt()
      .setExpirationTime(expiresIn)
      .sign(this.key);
  }
}

export interface TicketStore {
  insert(record: {
    tokenHash: string;
    userId: string;
    tenantId: string;
    expiresAt: Date;
    usedAt: Date | null;
    createdAt: Date;
  }): Promise<void>;
  consume(tokenHash: string, now: Date): Promise<boolean>;
}

export interface TicketService {
  consume(ticket: string): Promise<TicketClaims>;
}

export class JwtTicketService implements TicketService {
  private readonly key: Uint8Array;

  constructor(
    secret: string,
    private readonly store: TicketStore,
    private readonly ttlSeconds = 60,
  ) {
    this.key = encoder.encode(secret);
  }

  async issue(claims: SessionClaims): Promise<{ ticket: string; expiresAt: Date }> {
    const createdAt = new Date();
    const expiresAt = new Date(createdAt.getTime() + this.ttlSeconds * 1000);
    const ticketId = crypto.randomUUID();
    const signed = await new SignJWT({
      tenantId: claims.tenantId,
      sid: claims.sessionId,
    })
      .setProtectedHeader({ alg: "HS256" })
      .setSubject(claims.userId)
      .setIssuer(JWT_ISSUER)
      .setAudience(TICKET_AUDIENCE)
      .setIssuedAt(Math.floor(createdAt.getTime() / 1000))
      .setJti(ticketId)
      .setExpirationTime(Math.floor(expiresAt.getTime() / 1000))
      .sign(this.key);

    const ticket = `t_${signed}`;
    const tokenHash = await sha256Hex(ticket);
    await this.store.insert({
      tokenHash,
      userId: claims.userId,
      tenantId: claims.tenantId,
      expiresAt,
      usedAt: null,
      createdAt,
    });

    return { ticket, expiresAt };
  }

  async consume(ticket: string): Promise<TicketClaims> {
    if (!ticket.startsWith("t_")) {
      throw ticketError();
    }

    let payload: JWTPayload;
    try {
      const result = await jwtVerify(ticket.slice(2), this.key, {
        issuer: JWT_ISSUER,
        audience: TICKET_AUDIENCE,
        algorithms: ["HS256"],
      });
      payload = result.payload;
    } catch {
      throw ticketError();
    }

    const claims: TicketClaims = {
      userId: readString(payload, "sub"),
      tenantId: readString(payload, "tenantId"),
      sessionId: readString(payload, "sid"),
      ticketId: readString(payload, "jti"),
    };

    let consumed: boolean;
    try {
      consumed = await this.store.consume(await sha256Hex(ticket), new Date());
    } catch {
      throw new HandshakeError(503, "SERVICE_UNAVAILABLE", "Não foi possível validar o ticket.");
    }

    if (!consumed) {
      throw ticketError();
    }

    return claims;
  }
}

import { HandshakeError } from "../errors.ts";
import type { AccessTokenService, TicketService } from "./jwt.ts";
import type { Principal, SessionState } from "./types.ts";
import type { PrincipalRepository } from "./principal.ts";

export const ACCESS_COOKIE = "siao_access";

export interface WsAuthenticatorDependencies {
  accessTokens: AccessTokenService;
  tickets: TicketService;
  principals: PrincipalRepository;
  allowedOrigins: readonly string[];
}

function readCookie(header: string | null, name: string): string | null {
  if (!header) return null;
  for (const part of header.split(";")) {
    const separator = part.indexOf("=");
    if (separator < 0) continue;
    const key = part.slice(0, separator).trim();
    if (key !== name) continue;
    try {
      return decodeURIComponent(part.slice(separator + 1).trim());
    } catch {
      return null;
    }
  }
  return null;
}

export class WsAuthenticator {
  private readonly allowedOrigins: ReadonlySet<string>;

  constructor(private readonly deps: WsAuthenticatorDependencies) {
    this.allowedOrigins = new Set(deps.allowedOrigins);
  }

  async authenticate(request: Request): Promise<Principal> {
    const url = new URL(request.url);
    const origin = request.headers.get("origin");
    if (origin && !this.allowedOrigins.has(origin)) {
      throw new HandshakeError(403, "FORBIDDEN", "Origem não permitida.");
    }

    const ticket = url.searchParams.get("ticket");
    if (ticket) {
      const claims = await this.deps.tickets.consume(ticket);
      return this.loadPrincipal(claims.userId, claims.tenantId, claims.sessionId, null);
    }

    if (!origin) {
      throw new HandshakeError(
        401,
        "AUTH_REQUIRED",
        "Conexão sem Origin exige ticket de curta duração.",
      );
    }

    const token = readCookie(request.headers.get("cookie"), ACCESS_COOKIE);
    if (!token) {
      throw new HandshakeError(401, "AUTH_REQUIRED", "Sessão ausente.");
    }

    const claims = await this.deps.accessTokens.verify(token);
    return this.loadPrincipal(
      claims.userId,
      claims.tenantId,
      claims.sessionId,
      claims.expiresAt,
    );
  }

  async validateSession(principal: Principal): Promise<SessionState> {
    return this.deps.principals.sessionState(
      principal.userId,
      principal.tenantId,
      principal.sessionId,
    );
  }

  private async loadPrincipal(
    userId: string,
    tenantId: string,
    sessionId: string,
    accessTokenExpiresAt: number | null,
  ): Promise<Principal> {
    let principal: Principal | null;
    try {
      principal = await this.deps.principals.load(userId, tenantId, sessionId);
    } catch (error) {
      if (error instanceof HandshakeError) throw error;
      throw new HandshakeError(503, "SERVICE_UNAVAILABLE", "Não foi possível carregar a sessão.");
    }

    if (!principal) {
      throw new HandshakeError(401, "AUTH_REQUIRED", "Sessão inválida.");
    }
    return { ...principal, accessTokenExpiresAt };
  }
}

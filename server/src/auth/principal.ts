import type { Db } from "mongodb";
import { HandshakeError } from "../errors.ts";
import type {
  MembershipRole,
  Principal,
  Relationship,
  SessionState,
} from "./types.ts";

interface UserDocument {
  _id: string;
  email: string;
  name: string | null;
  platformRole: "super_admin" | null;
}

interface AuthSessionDocument {
  _id: string;
  userId: string;
  tenantId: string | null;
  expiresAt: Date;
  revokedAt: Date | null;
}

interface MembershipDocument {
  _id: string;
  tenantId: string;
  userId: string;
  role: MembershipRole;
  relationship: Relationship;
  access: string[];
  locationSharing: boolean;
}

interface TenantDocument {
  _id: string;
  name: string;
  slug: string;
  status: "active" | "suspended" | "deleted";
  isDemo: boolean;
  locationEnabled: boolean;
  expiresAt: Date | null;
}

export interface PrincipalRepository {
  load(userId: string, tenantId: string, sessionId: string): Promise<Principal | null>;
  sessionState(userId: string, tenantId: string, sessionId: string): Promise<SessionState>;
}

const MEMBERSHIP_ROLES: readonly MembershipRole[] = ["owner", "admin", "member"];
const RELATIONSHIPS: readonly Relationship[] = ["husband", "wife", "children", "friends"];

function isMembershipRole(value: string): value is MembershipRole {
  return MEMBERSHIP_ROLES.includes(value as MembershipRole);
}

function isRelationship(value: string): value is Relationship {
  return RELATIONSHIPS.includes(value as Relationship);
}

function normalizePlatformRole(value: unknown): "super_admin" | null {
  return value === "super_admin" ? "super_admin" : null;
}

export class MongoPrincipalRepository implements PrincipalRepository {
  constructor(private readonly db: Db) {}

  async sessionState(
    userId: string,
    tenantId: string,
    sessionId: string,
  ): Promise<SessionState> {
    const session = await this.db
      .collection<AuthSessionDocument>("authSessions")
      .findOne({ _id: sessionId, userId });
    if (!session) return "missing";
    if (session.revokedAt) return "revoked";
    if (
      !(session.expiresAt instanceof Date) ||
      Number.isNaN(session.expiresAt.getTime()) ||
      session.expiresAt.getTime() <= Date.now()
    ) {
      return "expired";
    }
    // switch-tenant rotates sid and tenantId together; a null tenant is not a wildcard.
    if (session.tenantId !== tenantId) return "revoked";
    return "active";
  }

  async load(userId: string, tenantId: string, sessionId: string): Promise<Principal | null> {
    if ((await this.sessionState(userId, tenantId, sessionId)) !== "active") {
      return null;
    }

    const membership = await this.db
      .collection<MembershipDocument>("memberships")
      .findOne({ userId, tenantId });
    if (!membership) return null;

    const [user, tenant] = await Promise.all([
      this.db.collection<UserDocument>("users").findOne({ _id: userId }),
      this.db.collection<TenantDocument>("tenants").findOne({ _id: tenantId }),
    ]);
    if (!user || !tenant) return null;

    if (tenant.status !== "active") {
      throw new HandshakeError(403, "FORBIDDEN", "Esta família está indisponível.");
    }
    if (tenant.isDemo && tenant.expiresAt && tenant.expiresAt.getTime() <= Date.now()) {
      throw new HandshakeError(403, "FORBIDDEN", "A demonstração expirou.");
    }
    if (!isMembershipRole(membership.role) || !isRelationship(membership.relationship)) {
      throw new HandshakeError(403, "FORBIDDEN", "Vínculo inválido.");
    }

    return {
      userId: user._id,
      sessionId,
      tenantId: tenant._id,
      name: user.name ?? user.email,
      email: user.email,
      platformRole: normalizePlatformRole(user.platformRole),
      membershipId: membership._id,
      membershipRole: membership.role,
      relationship: membership.relationship,
      access: Array.isArray(membership.access) ? membership.access : [],
      locationSharing: membership.locationSharing === true,
      accessTokenExpiresAt: null,
      tenant: {
        id: tenant._id,
        name: tenant.name,
        slug: tenant.slug,
        isDemo: tenant.isDemo === true,
        locationEnabled: tenant.locationEnabled === true,
      },
    };
  }
}

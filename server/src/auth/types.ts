export type MembershipRole = "owner" | "admin" | "member";
export type Relationship = "husband" | "wife" | "children" | "friends";
export type PlatformRole = "super_admin";

export interface Principal {
  userId: string;
  sessionId: string;
  tenantId: string;
  name: string;
  email: string;
  platformRole: PlatformRole | null;
  membershipId: string;
  membershipRole: MembershipRole;
  relationship: Relationship;
  access: string[];
  locationSharing: boolean;
  accessTokenExpiresAt: number | null;
  tenant: {
    id: string;
    name: string;
    slug: string;
    isDemo: boolean;
    locationEnabled: boolean;
  };
}

export type SessionState = "active" | "expired" | "revoked" | "missing";

export interface SessionClaims {
  userId: string;
  tenantId: string;
  sessionId: string;
}

export interface AccessClaims extends SessionClaims {
  expiresAt: number;
}

export interface TicketClaims extends SessionClaims {
  ticketId: string;
}

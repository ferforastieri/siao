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
  tenant: {
    id: string;
    name: string;
    slug: string;
    isDemo: boolean;
    locationEnabled: boolean;
  };
}

export interface AccessClaims {
  userId: string;
  tenantId: string;
  sessionId: string;
}

export interface TicketClaims extends AccessClaims {
  ticketId: string;
}

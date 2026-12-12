import type { Db, IndexDescription } from "mongodb";
import type { Logger } from "../logger.ts";

export interface IndexSpec {
  collection: string;
  indexes: readonly IndexDescription[];
}

export interface IndexResult {
  collection: string;
  names: string[];
}

/**
 * Foundation indexes only: the handshake reads users, memberships and tenants,
 * and the short-lived ticket is stored in wsTickets. Domain modules add their
 * own indexes when they land.
 */
export const foundationIndexes: readonly IndexSpec[] = [
  {
    collection: "users",
    indexes: [
      { key: { email: 1 }, name: "users_email_unique", unique: true },
      {
        key: { platformRole: 1 },
        name: "users_platform_role_partial",
        partialFilterExpression: { platformRole: "super_admin" },
      },
    ],
  },
  {
    collection: "authSessions",
    indexes: [
      { key: { tokenHash: 1 }, name: "auth_sessions_token_hash_unique", unique: true },
      { key: { userId: 1, createdAt: -1 }, name: "auth_sessions_user_created" },
      {
        key: { expiresAt: 1 },
        name: "auth_sessions_expires_ttl",
        expireAfterSeconds: 0,
      },
    ],
  },
  {
    collection: "wsTickets",
    indexes: [
      { key: { tokenHash: 1 }, name: "ws_tickets_token_hash_unique", unique: true },
      { key: { expiresAt: 1 }, name: "ws_tickets_expires_ttl", expireAfterSeconds: 0 },
      { key: { userId: 1, createdAt: -1 }, name: "ws_tickets_user_created" },
    ],
  },
  {
    collection: "tenants",
    indexes: [
      { key: { slug: 1 }, name: "tenants_slug_unique", unique: true },
      { key: { status: 1, createdAt: -1 }, name: "tenants_status_created" },
      {
        key: { isDemo: 1, expiresAt: 1 },
        name: "tenants_demo_expires_partial",
        partialFilterExpression: { isDemo: true },
      },
      {
        key: { stripeCustomerId: 1 },
        name: "tenants_stripe_customer_unique_partial",
        unique: true,
        partialFilterExpression: { stripeCustomerId: { $type: "string" } },
      },
      {
        key: { stripeSubscriptionId: 1 },
        name: "tenants_stripe_subscription_unique_partial",
        unique: true,
        partialFilterExpression: { stripeSubscriptionId: { $type: "string" } },
      },
    ],
  },
  {
    collection: "memberships",
    indexes: [
      {
        key: { tenantId: 1, userId: 1 },
        name: "memberships_tenant_user_unique",
        unique: true,
      },
      { key: { userId: 1, createdAt: 1 }, name: "memberships_user_created" },
      { key: { tenantId: 1, createdAt: 1 }, name: "memberships_tenant_created" },
    ],
  },
];

export async function ensureIndexes(
  db: Pick<Db, "collection">,
  specs: readonly IndexSpec[] = foundationIndexes,
  logger?: Logger,
): Promise<IndexResult[]> {
  const results: IndexResult[] = [];

  for (const spec of specs) {
    const names = await db.collection(spec.collection).createIndexes([...spec.indexes]);
    results.push({ collection: spec.collection, names });
    logger?.info("indexes_ensured", {
      collection: spec.collection,
      count: names.length,
    });
  }

  return results;
}

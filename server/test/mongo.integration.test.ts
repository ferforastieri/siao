import { expect, test } from "bun:test";
import { MongoClient } from "mongodb";
import { JwtTicketService } from "../src/auth/jwt.ts";
import { MongoTicketStore } from "../src/auth/mongo-ticket-store.ts";
import { MongoPrincipalRepository } from "../src/auth/principal.ts";
import { ensureIndexes } from "../src/db/indexes.ts";

interface UserRow {
  _id: string;
  email: string;
  name: string;
  platformRole: string | null;
}

interface TenantRow {
  _id: string;
  name: string;
  slug: string;
  status: string;
  isDemo: boolean;
  locationEnabled: boolean;
  expiresAt: null;
}

interface MembershipRow {
  _id: string;
  tenantId: string;
  userId: string;
  role: string;
  relationship: string;
  access: string[];
  locationSharing: boolean;
}

interface AuthSessionRow {
  _id: string;
  userId: string;
  tenantId: string | null;
  expiresAt: Date;
  revokedAt: Date | null;
}

const mongoUri = process.env.MONGODB_URI;
const run = mongoUri ? test : test.skip;

function uri(): string {
  if (!mongoUri) throw new Error("MONGODB_URI não configurada.");
  return mongoUri;
}

function databaseName(): string {
  return `siao_test_${Date.now()}_${Math.floor(Math.random() * 100000)}`;
}

run("cria índices idempotentes no Mongo real", async () => {
  const client = new MongoClient(uri());
  await client.connect();
  const db = client.db(databaseName());

  try {
    await ensureIndexes(db);
    await ensureIndexes(db);

    const names = (await db.collection("wsTickets").listIndexes().toArray()).map(
      (index) => index.name,
    );
    expect(names).toContain("ws_tickets_token_hash_unique");
    expect(names).toContain("ws_tickets_expires_ttl");
    expect(names).toContain("ws_tickets_user_created");
  } finally {
    await db.dropDatabase();
    await client.close();
  }
});

run("carrega principal das coleções documentadas", async () => {
  const client = new MongoClient(uri());
  await client.connect();
  const db = client.db(databaseName());

  try {
    await db.collection<UserRow>("users").insertOne({
      _id: "usr_1",
      email: "ana@example.test",
      name: "Ana",
      platformRole: null,
    });
    await db.collection<TenantRow>("tenants").insertOne({
      _id: "ten_1",
      name: "Família Teste",
      slug: "familia-teste",
      status: "active",
      isDemo: false,
      locationEnabled: true,
      expiresAt: null,
    });
    await db.collection<MembershipRow>("memberships").insertOne({
      _id: "mem_1",
      tenantId: "ten_1",
      userId: "usr_1",
      role: "member",
      relationship: "wife",
      access: ["memorias", "listas"],
      locationSharing: true,
    });
    await db.collection<AuthSessionRow>("authSessions").insertOne({
      _id: "ses_1",
      userId: "usr_1",
      tenantId: "ten_1",
      expiresAt: new Date(Date.now() + 86_400_000),
      revokedAt: null,
    });

    const repository = new MongoPrincipalRepository(db);
    const principal = await repository.load("usr_1", "ten_1", "ses_1");

    expect(principal?.userId).toBe("usr_1");
    expect(principal?.tenant.slug).toBe("familia-teste");
    expect(principal?.membershipRole).toBe("member");
    expect(principal?.platformRole).toBeNull();

    await db
      .collection<UserRow>("users")
      .updateOne({ _id: "usr_1" }, { $set: { platformRole: "admin" } });
    const invalidRole = await repository.load("usr_1", "ten_1", "ses_1");
    expect(invalidRole?.platformRole).toBeNull();

    await db
      .collection<AuthSessionRow>("authSessions")
      .updateOne({ _id: "ses_1" }, { $set: { revokedAt: new Date() } });
    expect(await repository.sessionState("usr_1", "ten_1", "ses_1")).toBe("revoked");
    expect(await repository.load("usr_1", "ten_1", "ses_1")).toBeNull();
  } finally {
    await db.dropDatabase();
    await client.close();
  }
});

run("consome ticket uma vez e guarda só o hash", async () => {
  const client = new MongoClient(uri());
  await client.connect();
  const db = client.db(databaseName());

  try {
    const service = new JwtTicketService(
      "test-secret-0123456789abcdef0123456789abcdef",
      new MongoTicketStore(db),
    );
    const issued = await service.issue({
      userId: "usr_1",
      tenantId: "ten_1",
      sessionId: "ses_1",
    });

    const stored = await db.collection("wsTickets").findOne({});
    expect(stored?.tokenHash).toHaveLength(64);
    expect(stored?.tokenHash).not.toBe(issued.ticket);

    const claims = await service.consume(issued.ticket);
    expect(claims.userId).toBe("usr_1");
    expect(claims.sessionId).toBe("ses_1");
    await expect(service.consume(issued.ticket)).rejects.toThrow();
  } finally {
    await db.dropDatabase();
    await client.close();
  }
});

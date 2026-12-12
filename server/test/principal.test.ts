import { describe, expect, test } from "bun:test";
import type { Db } from "mongodb";
import { MongoPrincipalRepository } from "../src/auth/principal.ts";

interface SessionRow {
  _id: string;
  userId: string;
  tenantId: string | null;
  expiresAt: Date;
  revokedAt: Date | null;
}

function repositoryFor(sessions: SessionRow[]): MongoPrincipalRepository {
  const db = {
    collection: () => ({
      findOne: async (filter: { _id: string; userId: string }) =>
        sessions.find(
          (session) =>
            session._id === filter._id && session.userId === filter.userId,
        ) ?? null,
    }),
  } as unknown as Db;
  return new MongoPrincipalRepository(db);
}

function session(overrides: Partial<SessionRow> = {}): SessionRow {
  return {
    _id: "ses_1",
    userId: "usr_1",
    tenantId: "ten_1",
    expiresAt: new Date(Date.now() + 86_400_000),
    revokedAt: null,
    ...overrides,
  };
}

describe("sessionState", () => {
  test("aceita sessão ativa do mesmo tenant", async () => {
    const repository = repositoryFor([session()]);
    expect(await repository.sessionState("usr_1", "ten_1", "ses_1")).toBe("active");
  });

  test("recusa sessão de outro tenant", async () => {
    const repository = repositoryFor([session({ tenantId: "ten_2" })]);
    expect(await repository.sessionState("usr_1", "ten_1", "ses_1")).toBe("revoked");
  });

  test("não trata tenant nulo como curinga", async () => {
    const repository = repositoryFor([session({ tenantId: null })]);
    expect(await repository.sessionState("usr_1", "ten_1", "ses_1")).toBe("revoked");
  });

  test("switch-tenant exige o sid e o tenant novos", async () => {
    const repository = repositoryFor([
      session({ _id: "ses_old", tenantId: "ten_a" }),
      session({ _id: "ses_new", tenantId: "ten_b" }),
    ]);

    expect(await repository.sessionState("usr_1", "ten_a", "ses_old")).toBe("active");
    expect(await repository.sessionState("usr_1", "ten_b", "ses_old")).toBe("revoked");
    expect(await repository.sessionState("usr_1", "ten_b", "ses_new")).toBe("active");
  });
});

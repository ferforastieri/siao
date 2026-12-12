import { describe, expect, test } from "bun:test";
import type { Db, IndexDescription } from "mongodb";
import { ensureIndexes, foundationIndexes } from "../src/db/indexes.ts";

class FakeDb {
  calls = 0;
  readonly indexes = new Map<string, Set<string>>();

  collection(name: string): {
    createIndexes: (indexes: IndexDescription[]) => Promise<string[]>;
  } {
    return {
      createIndexes: async (indexes: IndexDescription[]): Promise<string[]> => {
        this.calls += 1;
        const names = this.indexes.get(name) ?? new Set<string>();
        const result: string[] = [];
        for (const index of indexes) {
          if (!index.name) throw new Error("Índice sem nome");
          names.add(index.name);
          result.push(index.name);
        }
        this.indexes.set(name, names);
        return result;
      },
    };
  }
}

describe("ensureIndexes", () => {
  test("cria os índices da fundação e é idempotente", async () => {
    const fake = new FakeDb();
    const db = fake as unknown as Pick<Db, "collection">;

    await ensureIndexes(db);
    await ensureIndexes(db);

    expect(fake.calls).toBe(foundationIndexes.length * 2);
    expect(fake.indexes.get("users")?.size).toBe(2);
    expect(fake.indexes.get("wsTickets")?.size).toBe(3);
    expect(fake.indexes.get("memberships")?.size).toBe(3);
    expect(fake.indexes.get("authSessions")?.size).toBe(3);
    expect(fake.indexes.get("tenants")?.size).toBe(5);
  });
});

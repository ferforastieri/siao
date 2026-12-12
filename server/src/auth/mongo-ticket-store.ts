import type { Collection, Db } from "mongodb";
import { createId } from "../ids.ts";
import type { TicketStore } from "./jwt.ts";

interface WsTicketDocument {
  _id: string;
  tokenHash: string;
  userId: string;
  tenantId: string;
  expiresAt: Date;
  usedAt: Date | null;
  createdAt: Date;
}

export class MongoTicketStore implements TicketStore {
  private readonly collection: Collection<WsTicketDocument>;

  constructor(db: Db) {
    this.collection = db.collection<WsTicketDocument>("wsTickets");
  }

  async insert(record: {
    tokenHash: string;
    userId: string;
    tenantId: string;
    expiresAt: Date;
    usedAt: Date | null;
    createdAt: Date;
  }): Promise<void> {
    await this.collection.insertOne({
      _id: createId("tkt"),
      ...record,
    });
  }

  async consume(tokenHash: string, now: Date): Promise<boolean> {
    const updated = await this.collection.findOneAndUpdate(
      {
        tokenHash,
        usedAt: null,
        expiresAt: { $gt: now },
      },
      { $set: { usedAt: now } },
      { returnDocument: "after" },
    );
    return updated !== null;
  }
}

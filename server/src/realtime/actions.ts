import { nowIso } from "../ids.ts";
import { requireString } from "./protocol.ts";
import type { Principal } from "../auth/types.ts";

export interface ActionConnection {
  id: string;
  acknowledgePong(nonce: string): boolean;
}

export interface ActionContext {
  principal: Principal;
  payload: Record<string, unknown>;
  requestId: string;
  connection: ActionConnection;
}

export type ActionHandler = (context: ActionContext) => Promise<unknown> | unknown;
export type ActionRegistry = ReadonlyMap<string, ActionHandler>;

/**
 * Foundation actions only. Domain modules register their own action maps later.
 * `echo` is a diagnostic action used by the foundation tests.
 */
export function createFoundationActions(): ActionRegistry {
  const actions = new Map<string, ActionHandler>();

  actions.set("ping", () => ({
    pong: true,
    serverTime: nowIso(),
  }));

  actions.set("echo", ({ payload }) => payload);

  actions.set("session.pong", ({ payload, connection }) => {
    const nonce = requireString(payload, "nonce", 100);
    connection.acknowledgePong(nonce);
    return { ok: true };
  });

  return actions;
}

export interface SocketLike {
  close(code?: number, reason?: string): void;
}

interface Entry {
  socket: SocketLike;
  connectionId: string;
  userId: string;
  sessionId: string;
}

export interface RegisterResult {
  accepted: boolean;
  replaced: boolean;
}

export class SessionRegistry {
  private readonly entries = new Map<string, Entry>();
  private readonly bySession = new Map<string, string>();
  private readonly byUser = new Map<string, Set<string>>();

  constructor(private readonly maxConnectionsPerUser: number) {}

  register(
    socket: SocketLike,
    connectionId: string,
    userId: string,
    sessionId: string,
  ): RegisterResult {
    const previousId = this.bySession.get(sessionId);
    let replaced = false;
    if (previousId && previousId !== connectionId) {
      const previous = this.entries.get(previousId);
      if (previous) {
        this.remove(previous);
        previous.socket.close(4001, "session_replaced");
        replaced = true;
      }
    }

    let sockets = this.byUser.get(userId);
    if (!sockets) {
      sockets = new Set();
      this.byUser.set(userId, sockets);
    }
    if (sockets.size >= this.maxConnectionsPerUser) {
      return { accepted: false, replaced };
    }

    const entry: Entry = { socket, connectionId, userId, sessionId };
    this.entries.set(connectionId, entry);
    this.bySession.set(sessionId, connectionId);
    sockets.add(connectionId);
    return { accepted: true, replaced };
  }

  unregister(connectionId: string): void {
    const entry = this.entries.get(connectionId);
    if (!entry) return;
    this.remove(entry);
  }

  closeAll(code: number, reason: string): number {
    let closed = 0;
    for (const entry of this.entries.values()) {
      entry.socket.close(code, reason);
      closed += 1;
    }
    return closed;
  }

  async waitForEmpty(timeoutMs: number): Promise<boolean> {
    const deadline = Date.now() + timeoutMs;
    while (this.entries.size > 0 && Date.now() < deadline) {
      await Bun.sleep(10);
    }
    return this.entries.size === 0;
  }

  get size(): number {
    return this.entries.size;
  }

  private remove(entry: Entry): void {
    if (this.bySession.get(entry.sessionId) === entry.connectionId) {
      this.bySession.delete(entry.sessionId);
    }
    const sockets = this.byUser.get(entry.userId);
    if (sockets) {
      sockets.delete(entry.connectionId);
      if (sockets.size === 0) {
        this.byUser.delete(entry.userId);
      }
    }
    this.entries.delete(entry.connectionId);
  }
}

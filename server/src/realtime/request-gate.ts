import { AppError } from "../errors.ts";

export class RequestGate {
  private active = 0;
  private readonly queue: Array<() => void> = [];

  constructor(
    private readonly maxInFlight: number,
    private readonly maxQueue: number,
    private readonly retryAfterMs = 1000,
  ) {}

  async run<T>(task: () => Promise<T>): Promise<T> {
    if (this.active >= this.maxInFlight) {
      if (this.queue.length >= this.maxQueue) {
        throw new AppError("RATE_LIMITED", "Muitas requisições em andamento.", {
          retryable: true,
          retryAfterMs: this.retryAfterMs,
        });
      }
      await new Promise<void>((resolve) => {
        this.queue.push(resolve);
      });
    }

    this.active += 1;
    try {
      return await task();
    } finally {
      this.active -= 1;
      const next = this.queue.shift();
      if (next) next();
    }
  }
}

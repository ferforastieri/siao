import type { LogLevel } from "./config.ts";

export type LogValue = string | number | boolean | null | undefined;
export type LogFields = Record<string, LogValue>;

export interface Logger {
  debug(event: string, fields?: LogFields): void;
  info(event: string, fields?: LogFields): void;
  warn(event: string, fields?: LogFields): void;
  error(event: string, fields?: LogFields): void;
  child(fields: LogFields): Logger;
}

const PRIORITY: Readonly<Record<LogLevel, number>> = {
  debug: 10,
  info: 20,
  warn: 30,
  error: 40,
};

type Sink = (line: string) => void;

class JsonLogger implements Logger {
  constructor(
    private readonly level: LogLevel,
    private readonly base: LogFields,
    private readonly sink: Sink,
  ) {}

  debug(event: string, fields?: LogFields): void {
    this.write("debug", event, fields);
  }

  info(event: string, fields?: LogFields): void {
    this.write("info", event, fields);
  }

  warn(event: string, fields?: LogFields): void {
    this.write("warn", event, fields);
  }

  error(event: string, fields?: LogFields): void {
    this.write("error", event, fields);
  }

  child(fields: LogFields): Logger {
    return new JsonLogger(this.level, { ...this.base, ...fields }, this.sink);
  }

  private write(level: LogLevel, event: string, fields?: LogFields): void {
    if (PRIORITY[level] < PRIORITY[this.level]) return;
    const line = JSON.stringify({
      time: new Date().toISOString(),
      level,
      event,
      ...this.base,
      ...fields,
    });
    this.sink(line);
  }
}

export function createLogger(
  level: LogLevel,
  sink: Sink = (line) => {
    console.log(line);
  },
): Logger {
  return new JsonLogger(level, {}, sink);
}

export function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

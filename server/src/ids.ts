const ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";

export function createId(prefix: string): string {
  let time = Date.now();
  let timePart = "";
  for (let index = 0; index < 10; index += 1) {
    timePart = `${ALPHABET[time % 32]}${timePart}`;
    time = Math.floor(time / 32);
  }

  const random = crypto.getRandomValues(new Uint8Array(16));
  let randomPart = "";
  for (let index = 0; index < random.length; index += 1) {
    randomPart += ALPHABET[(random[index] ?? 0) % 32];
  }

  return `${prefix}_${timePart}${randomPart}`;
}

export async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return [...new Uint8Array(digest)]
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

export function nowIso(): string {
  return new Date().toISOString();
}

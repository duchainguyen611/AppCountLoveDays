import { createHmac, randomBytes, randomInt } from "node:crypto";

/** No 0/O/1/I to avoid typing mistakes. 32 symbols × 6 = ~1.07 billion combinations. */
export const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
export const CODE_LENGTH = 6;
const TOKEN_PATTERN = /^[A-Za-z0-9_-]{43}$/;

export type RandomInt = (max: number) => number;

/** Short code for manual entry (spec §11.1: 6 characters, single use, short TTL). */
export function generateInviteCode(random: RandomInt = (max) => randomInt(max)): string {
  let code = "";
  for (let i = 0; i < CODE_LENGTH; i++) code += CODE_ALPHABET[random(CODE_ALPHABET.length)];
  return code;
}

/** High-entropy token for the QR code / universal link (256 bits, base64url, 43 chars). */
export function generateInviteToken(): string {
  return randomBytes(32).toString("base64url");
}

/** Uppercases and strips spaces/dashes. Returns `null` if the result is not a valid code. */
export function normalizeInviteCode(input: string): string | null {
  const value = input.toUpperCase().replace(/[\s-]/g, "");
  if (value.length !== CODE_LENGTH) return null;
  for (const ch of value) if (!CODE_ALPHABET.includes(ch)) return null;
  return value;
}

export function isInviteToken(input: string): boolean {
  return TOKEN_PATTERN.test(input);
}

/**
 * Keyed hash for codes and tokens. Only hashes are stored (spec §11.1), so a database leak
 * does not reveal usable invites, and the 6-char code cannot be brute-forced offline without the key.
 */
export class SecretHasher {
  readonly #key: Buffer;

  constructor(key: string | Buffer) {
    const buffer = typeof key === "string" ? Buffer.from(key, "utf8") : key;
    if (buffer.length < 32) throw new Error("Invite HMAC key must be at least 32 bytes");
    this.#key = buffer;
  }

  hash(kind: "code" | "token", value: string): string {
    return createHmac("sha256", this.#key).update(`${kind}:${value}`).digest("hex");
  }
}

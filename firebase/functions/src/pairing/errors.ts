/** Callable error codes (subset of Firebase `FunctionsErrorCode`). */
export type PairingErrorCode =
  | "unauthenticated"
  | "invalid-argument"
  | "not-found"
  | "failed-precondition"
  | "permission-denied"
  | "resource-exhausted"
  | "aborted";

/**
 * Machine-readable reasons. The iOS client maps these to localized messages;
 * they never contain codes, tokens or other personal data.
 */
export type PairingReason =
  | "invalid-input"
  | "invalid-start-date"
  | "invalid-timezone"
  | "already-has-space"
  | "no-couple"
  | "already-paired"
  | "not-paired"
  | "invite-not-found"
  | "invite-expired"
  | "invite-used"
  | "self-pair"
  | "solo-space-exists"
  | "issuer-unavailable"
  | "requester-unavailable"
  | "request-not-found"
  | "request-expired"
  | "request-closed"
  | "not-issuer"
  | "not-requester"
  | "rate-limited"
  | "code-collision"
  | "letter-locked";

export class PairingError extends Error {
  readonly code: PairingErrorCode;
  readonly reason: PairingReason;

  constructor(code: PairingErrorCode, reason: PairingReason) {
    super(reason);
    this.name = "PairingError";
    this.code = code;
    this.reason = reason;
  }
}

/** Declared as a function (not an arrow const) so TypeScript narrows after calls. */
export function fail(code: PairingErrorCode, reason: PairingReason): never {
  throw new PairingError(code, reason);
}

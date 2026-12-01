import type { CoupleDoc, InviteDoc, PairRequestDoc, RateLimitDoc, UserDoc, WithId } from "./model.ts";

/**
 * Transaction handle. Mirrors Firestore semantics: **all reads must happen before any write**
 * (the in-memory store enforces this so tests catch violations).
 */
export interface PairingTx {
  getUser(uid: string): Promise<UserDoc | null>;
  getCouple(id: string): Promise<CoupleDoc | null>;
  getInvite(id: string): Promise<InviteDoc | null>;
  getPairRequest(id: string): Promise<PairRequestDoc | null>;
  getRateLimit(key: string): Promise<RateLimitDoc | null>;
  findInvitesByHash(field: "codeHash" | "tokenHash", hash: string): Promise<WithId<InviteDoc>[]>;
  findOpenInvitesByIssuer(issuerId: string): Promise<WithId<InviteDoc>[]>;
  findPendingRequestsByInvite(inviteId: string): Promise<WithId<PairRequestDoc>[]>;

  /** Partial merge into users/{uid}; creates the document if missing. */
  mergeUser(uid: string, data: Partial<UserDoc>): void;
  setCouple(id: string, doc: CoupleDoc): void;
  updateCouple(id: string, data: Partial<CoupleDoc>): void;
  setInvite(id: string, doc: InviteDoc): void;
  updateInvite(id: string, data: Partial<InviteDoc>): void;
  setPairRequest(id: string, doc: PairRequestDoc): void;
  updatePairRequest(id: string, data: Partial<PairRequestDoc>): void;
  setRateLimit(key: string, doc: RateLimitDoc): void;
}

export interface PairingStore {
  runTransaction<T>(fn: (tx: PairingTx) => Promise<T>): Promise<T>;
  newId(): string;
}

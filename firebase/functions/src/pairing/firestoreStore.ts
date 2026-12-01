import { FieldValue, Timestamp, type DocumentData, type Firestore, type Query, type Transaction } from "firebase-admin/firestore";
import type { CoupleDoc, InviteDoc, PairRequestDoc, RateLimitDoc, UserDoc, WithId } from "./model.ts";
import type { PairingStore, PairingTx } from "./store.ts";

const COLLECTIONS = {
  users: "users",
  couples: "couples",
  invitations: "invitations",
  pairRequests: "pairRequests",
  rateLimits: "rateLimits",
} as const;

/** Converts Firestore Timestamps to Dates recursively (top-level fields are enough for our docs). */
function fromFirestore<T>(data: DocumentData | undefined): T | null {
  if (!data) return null;
  const out: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(data)) out[key] = value instanceof Timestamp ? value.toDate() : value;
  return out as T;
}

/** Dates become Timestamps; `createdAt`/`updatedAt` use server time (spec §12). */
function toFirestore(data: object): DocumentData {
  const out: DocumentData = {};
  for (const [key, value] of Object.entries(data)) {
    if (value === undefined) continue;
    if ((key === "createdAt" || key === "updatedAt") && value instanceof Date) out[key] = FieldValue.serverTimestamp();
    else out[key] = value instanceof Date ? Timestamp.fromDate(value) : value;
  }
  return out;
}

export class FirestorePairingStore implements PairingStore {
  readonly #db: Firestore;

  constructor(db: Firestore) {
    this.#db = db;
  }

  newId(): string {
    return this.#db.collection(COLLECTIONS.couples).doc().id;
  }

  runTransaction<T>(fn: (tx: PairingTx) => Promise<T>): Promise<T> {
    return this.#db.runTransaction((t) => fn(new FirestoreTx(this.#db, t)));
  }
}

class FirestoreTx implements PairingTx {
  readonly #db: Firestore;
  readonly #t: Transaction;

  constructor(db: Firestore, t: Transaction) {
    this.#db = db;
    this.#t = t;
  }

  #ref(collection: string, id: string) {
    return this.#db.collection(collection).doc(id);
  }

  async #get<T>(collection: string, id: string): Promise<T | null> {
    const snap = await this.#t.get(this.#ref(collection, id));
    return fromFirestore<T>(snap.data());
  }

  async #query<T>(query: Query): Promise<WithId<T>[]> {
    const snap = await this.#t.get(query);
    return snap.docs.map((d) => ({ id: d.id, doc: fromFirestore<T>(d.data()) as T }));
  }

  getUser(uid: string) { return this.#get<UserDoc>(COLLECTIONS.users, uid); }
  getCouple(id: string) { return this.#get<CoupleDoc>(COLLECTIONS.couples, id); }
  getInvite(id: string) { return this.#get<InviteDoc>(COLLECTIONS.invitations, id); }
  getPairRequest(id: string) { return this.#get<PairRequestDoc>(COLLECTIONS.pairRequests, id); }
  getRateLimit(key: string) { return this.#get<RateLimitDoc>(COLLECTIONS.rateLimits, key); }

  findInvitesByHash(field: "codeHash" | "tokenHash", hash: string) {
    return this.#query<InviteDoc>(this.#db.collection(COLLECTIONS.invitations).where(field, "==", hash).limit(5));
  }
  findOpenInvitesByIssuer(issuerId: string) {
    return this.#query<InviteDoc>(
      this.#db.collection(COLLECTIONS.invitations).where("issuerId", "==", issuerId).where("status", "in", ["active", "requested"]),
    );
  }
  findPendingRequestsByInvite(inviteId: string) {
    return this.#query<PairRequestDoc>(
      this.#db.collection(COLLECTIONS.pairRequests).where("inviteId", "==", inviteId).where("status", "==", "pending"),
    );
  }

  mergeUser(uid: string, data: Partial<UserDoc>) {
    this.#t.set(this.#ref(COLLECTIONS.users, uid), { ...toFirestore(data), updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  }
  setCouple(id: string, doc: CoupleDoc) { this.#t.set(this.#ref(COLLECTIONS.couples, id), toFirestore(doc)); }
  updateCouple(id: string, data: Partial<CoupleDoc>) { this.#t.update(this.#ref(COLLECTIONS.couples, id), toFirestore(data)); }
  setInvite(id: string, doc: InviteDoc) { this.#t.set(this.#ref(COLLECTIONS.invitations, id), toFirestore(doc)); }
  updateInvite(id: string, data: Partial<InviteDoc>) { this.#t.update(this.#ref(COLLECTIONS.invitations, id), toFirestore(data)); }
  setPairRequest(id: string, doc: PairRequestDoc) { this.#t.set(this.#ref(COLLECTIONS.pairRequests, id), toFirestore(doc)); }
  updatePairRequest(id: string, data: Partial<PairRequestDoc>) { this.#t.update(this.#ref(COLLECTIONS.pairRequests, id), toFirestore(data)); }
  setRateLimit(key: string, doc: RateLimitDoc) { this.#t.set(this.#ref(COLLECTIONS.rateLimits, key), toFirestore(doc)); }
}

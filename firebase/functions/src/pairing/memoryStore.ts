import { randomUUID } from "node:crypto";
import type { CoupleDoc, InviteDoc, PairRequestDoc, RateLimitDoc, UserDoc, WithId } from "./model.ts";
import type { PairingStore, PairingTx } from "./store.ts";

type Docs = {
  users: UserDoc;
  couples: CoupleDoc;
  invitations: InviteDoc;
  pairRequests: PairRequestDoc;
  rateLimits: RateLimitDoc;
};
type Collections = { [K in keyof Docs]: Map<string, Docs[K]> };
type Name = keyof Docs;

const clone = <T>(value: T): T => structuredClone(value);

/**
 * In-memory PairingStore for unit tests. Transactions are serialized, writes are buffered and
 * applied atomically on success (discarded on throw), and reading after writing throws —
 * the same constraint Firestore imposes.
 */
export class MemoryPairingStore implements PairingStore {
  readonly data: Collections = {
    users: new Map(),
    couples: new Map(),
    invitations: new Map(),
    pairRequests: new Map(),
    rateLimits: new Map(),
  };
  #queue: Promise<unknown> = Promise.resolve();
  #ids = 0;

  newId(): string {
    this.#ids += 1;
    return `id${this.#ids}_${randomUUID().slice(0, 8)}`;
  }

  runTransaction<T>(fn: (tx: PairingTx) => Promise<T>): Promise<T> {
    const run = this.#queue.then(async () => {
      const tx = new MemoryTx(this.data);
      const result = await fn(tx);
      tx.commit();
      return result;
    });
    this.#queue = run.catch(() => undefined);
    return run;
  }
}

class MemoryTx implements PairingTx {
  readonly #data: Collections;
  readonly #writes: Array<() => void> = [];

  constructor(data: Collections) {
    this.#data = data;
  }

  commit(): void {
    for (const write of this.#writes) write();
  }

  #map<N extends Name>(name: N): Map<string, Docs[N]> {
    return this.#data[name] as unknown as Map<string, Docs[N]>;
  }

  #read<N extends Name>(name: N, id: string): Docs[N] | null {
    if (this.#writes.length > 0) throw new Error(`Read of ${name}/${id} after a write in the same transaction`);
    const value = this.#map(name).get(id);
    return value === undefined ? null : clone(value);
  }

  #query<N extends Name>(name: N, predicate: (doc: Docs[N]) => boolean): WithId<Docs[N]>[] {
    if (this.#writes.length > 0) throw new Error(`Query of ${name} after a write in the same transaction`);
    const out: WithId<Docs[N]>[] = [];
    for (const [id, doc] of this.#map(name)) if (predicate(doc)) out.push({ id, doc: clone(doc) });
    return out;
  }

  #write<N extends Name>(name: N, id: string, update: (current: unknown) => unknown): void {
    this.#writes.push(() => {
      const map = this.#data[name] as Map<string, unknown>;
      map.set(id, update(map.get(id)));
    });
  }

  #merge<N extends Name>(name: N, id: string, data: object, mustExist: boolean): void {
    this.#write(name, id, (current) => {
      if (mustExist && current === undefined) throw new Error(`Update of missing ${name}/${id}`);
      return { ...(current as object | undefined), ...clone(data) };
    });
  }

  async getUser(uid: string) { return this.#read("users", uid); }
  async getCouple(id: string) { return this.#read("couples", id); }
  async getInvite(id: string) { return this.#read("invitations", id); }
  async getPairRequest(id: string) { return this.#read("pairRequests", id); }
  async getRateLimit(key: string) { return this.#read("rateLimits", key); }

  async findInvitesByHash(field: "codeHash" | "tokenHash", hash: string) {
    return this.#query("invitations", (d) => d[field] === hash);
  }
  async findOpenInvitesByIssuer(issuerId: string) {
    return this.#query("invitations", (d) => d.issuerId === issuerId && (d.status === "active" || d.status === "requested"));
  }
  async findPendingRequestsByInvite(inviteId: string) {
    return this.#query("pairRequests", (d) => d.inviteId === inviteId && d.status === "pending");
  }

  mergeUser(uid: string, data: Partial<UserDoc>) { this.#merge("users", uid, data, false); }
  setCouple(id: string, doc: CoupleDoc) { this.#write("couples", id, () => clone(doc)); }
  updateCouple(id: string, data: Partial<CoupleDoc>) { this.#merge("couples", id, data, true); }
  setInvite(id: string, doc: InviteDoc) { this.#write("invitations", id, () => clone(doc)); }
  updateInvite(id: string, data: Partial<InviteDoc>) { this.#merge("invitations", id, data, true); }
  setPairRequest(id: string, doc: PairRequestDoc) { this.#write("pairRequests", id, () => clone(doc)); }
  updatePairRequest(id: string, data: Partial<PairRequestDoc>) { this.#merge("pairRequests", id, data, true); }
  setRateLimit(key: string, doc: RateLimitDoc) { this.#write("rateLimits", key, () => clone(doc)); }
}

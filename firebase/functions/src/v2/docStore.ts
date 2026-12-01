import { randomUUID } from "node:crypto";
import { FieldValue, Timestamp, type DocumentData, type Firestore } from "firebase-admin/firestore";

/** Minimal path-based document access used by the V2 services (reads before writes, like Firestore). */
export interface DocTx {
  get<T>(path: string): Promise<T | null>;
  /** Equality filters only. Returns [id, doc] pairs. */
  query<T>(collectionPath: string, filters: Array<[string, unknown]>): Promise<Array<{ id: string; doc: T }>>;
  set(path: string, data: object): void;
  merge(path: string, data: object): void;
}

export interface DocStore {
  runTransaction<T>(fn: (tx: DocTx) => Promise<T>): Promise<T>;
  newId(): string;
}

// ---------- In-memory (tests) ----------

export class MemoryDocStore implements DocStore {
  readonly docs = new Map<string, Record<string, unknown>>();
  #queue: Promise<unknown> = Promise.resolve();

  newId(): string {
    return randomUUID().replace(/-/g, "").slice(0, 20);
  }

  runTransaction<T>(fn: (tx: DocTx) => Promise<T>): Promise<T> {
    const run = this.#queue.then(async () => {
      const writes: Array<() => void> = [];
      const guard = (what: string) => {
        if (writes.length) throw new Error(`${what} after a write in the same transaction`);
      };
      const tx: DocTx = {
        get: async <T>(path: string) => {
          guard("Read");
          const d = this.docs.get(path);
          return d ? (structuredClone(d) as T) : null;
        },
        query: async <T>(collectionPath: string, filters: Array<[string, unknown]>) => {
          guard("Query");
          const out: Array<{ id: string; doc: T }> = [];
          for (const [path, doc] of this.docs) {
            const parent = path.slice(0, path.lastIndexOf("/"));
            if (parent !== collectionPath) continue;
            if (filters.every(([k, v]) => doc[k] === v)) out.push({ id: path.slice(path.lastIndexOf("/") + 1), doc: structuredClone(doc) as T });
          }
          return out;
        },
        set: (path, data) => writes.push(() => this.docs.set(path, structuredClone({ ...data }) as Record<string, unknown>)),
        merge: (path, data) => writes.push(() => this.docs.set(path, { ...(this.docs.get(path) ?? {}), ...structuredClone({ ...data }) })),
      };
      const result = await fn(tx);
      writes.forEach((w) => w());
      return result;
    });
    this.#queue = run.catch(() => undefined);
    return run;
  }
}

// ---------- Firestore ----------

const toPlain = (data: DocumentData) =>
  Object.fromEntries(Object.entries(data).map(([k, v]) => [k, v instanceof Timestamp ? v.toDate() : v]));
const toStore = (data: object) =>
  Object.fromEntries(
    Object.entries(data).map(([k, v]) => [k, (k === "createdAt" || k === "updatedAt") && v instanceof Date ? FieldValue.serverTimestamp() : v instanceof Date ? Timestamp.fromDate(v) : v]),
  );

export class FirestoreDocStore implements DocStore {
  readonly #db: Firestore;
  constructor(db: Firestore) {
    this.#db = db;
  }

  newId(): string {
    return this.#db.collection("_").doc().id;
  }

  runTransaction<T>(fn: (tx: DocTx) => Promise<T>): Promise<T> {
    const db = this.#db;
    return db.runTransaction((t) =>
      fn({
        get: async <T>(path: string) => {
          const snap = await t.get(db.doc(path));
          return snap.exists ? (toPlain(snap.data()!) as T) : null;
        },
        query: async <T>(collectionPath: string, filters: Array<[string, unknown]>) => {
          let q: FirebaseFirestore.Query = db.collection(collectionPath);
          for (const [k, v] of filters) q = q.where(k, "==", v);
          const snap = await t.get(q.limit(500));
          return snap.docs.map((d) => ({ id: d.id, doc: toPlain(d.data()) as T }));
        },
        set: (path, data) => void t.set(db.doc(path), toStore(data)),
        merge: (path, data) => void t.set(db.doc(path), toStore(data), { merge: true }),
      }),
    );
  }
}

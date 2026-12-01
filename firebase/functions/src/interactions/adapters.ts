import { getMessaging } from "firebase-admin/messaging";
import { FieldValue, Timestamp, type DocumentData, type Firestore } from "firebase-admin/firestore";
import type { CoupleDoc, RateLimitDoc, UserDoc } from "../pairing/model.ts";
import type { DeviceToken, InteractionDoc, InteractionStore, InteractionTx, Messenger, PushMessage } from "./service.ts";

const toDate = (v: unknown) => (v instanceof Timestamp ? v.toDate() : v);
function plain<T>(data: DocumentData | undefined): T | null {
  if (!data) return null;
  return Object.fromEntries(Object.entries(data).map(([k, v]) => [k, toDate(v)])) as T;
}

export class FirestoreInteractionStore implements InteractionStore {
  readonly #db: Firestore;

  constructor(db: Firestore) {
    this.#db = db;
  }

  runTransaction<T>(fn: (tx: InteractionTx) => Promise<T>): Promise<T> {
    const db = this.#db;
    return db.runTransaction(async (t) => {
      const get = async <D>(path: string) => plain<D>((await t.get(db.doc(path))).data());
      const tx: InteractionTx = {
        getUser: (uid) => get<UserDoc>(`users/${uid}`),
        getCouple: (id) => get<CoupleDoc>(`couples/${id}`),
        getInteraction: (cid, id) => get<InteractionDoc>(`couples/${cid}/interactions/${id}`),
        getRateLimit: (key) => get<RateLimitDoc>(`rateLimits/${key}`),
        setInteraction: (cid, id, doc) => {
          t.create(db.doc(`couples/${cid}/interactions/${id}`), { ...doc, createdAt: FieldValue.serverTimestamp() });
        },
        setRateLimit: (key, doc) => {
          t.set(db.doc(`rateLimits/${key}`), { windowStart: Timestamp.fromDate(doc.windowStart), count: doc.count });
        },
      };
      return fn(tx);
    });
  }

  async pushTokens(uid: string): Promise<DeviceToken[]> {
    const snap = await this.#db.collection(`users/${uid}/devices`).get();
    return snap.docs
      .filter((d) => d.get("pushPreferences.interactions") !== false && typeof d.get("fcmToken") === "string")
      .map((d) => ({ deviceId: d.id, token: d.get("fcmToken") as string }));
  }

  async removeDevice(uid: string, deviceId: string): Promise<void> {
    await this.#db.doc(`users/${uid}/devices/${deviceId}`).delete();
  }
}

const INVALID_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
]);

/** FCM → APNs. Text is localized on device via loc-key; payload carries ids only (spec §13). */
export class FcmMessenger implements Messenger {
  async send(tokens: string[], message: PushMessage) {
    const response = await getMessaging().sendEachForMulticast({
      tokens,
      data: message.data,
      apns: {
        payload: {
          aps: {
            alert: { titleLocKey: "push.interaction.title", locKey: message.locKey, locArgs: message.locArgs },
            sound: "default",
            threadId: message.threadId,
            mutableContent: false,
          },
        },
      },
    });
    const invalidTokens = response.responses
      .map((r, i) => (!r.success && r.error && INVALID_TOKEN_CODES.has(r.error.code) ? tokens[i] : null))
      .filter((t): t is string => t !== null);
    return { invalidTokens, successCount: response.successCount };
  }
}

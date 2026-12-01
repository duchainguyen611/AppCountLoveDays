import { createHash } from "node:crypto";
import { fail, PairingError } from "../pairing/errors.ts";
import type { CoupleDoc, RateLimitDoc, UserDoc } from "../pairing/model.ts";

/** Spec §5.8: Love You, Hug, Miss You, Kiss, Good Morning, Good Night. */
export const INTERACTION_TYPES = ["loveYou", "hug", "missYou", "kiss", "goodMorning", "goodNight"] as const;
export type InteractionType = (typeof INTERACTION_TYPES)[number];

/** couples/{coupleId}/interactions/{interactionId} — written only by this function. */
export interface InteractionDoc {
  senderId: string;
  recipientId: string;
  type: InteractionType;
  clientRequestId: string;
  createdAt: Date;
}

export interface DeviceToken {
  deviceId: string;
  token: string;
}

export interface InteractionTx {
  getUser(uid: string): Promise<UserDoc | null>;
  getCouple(id: string): Promise<CoupleDoc | null>;
  getInteraction(coupleId: string, id: string): Promise<InteractionDoc | null>;
  getRateLimit(key: string): Promise<RateLimitDoc | null>;
  setInteraction(coupleId: string, id: string, doc: InteractionDoc): void;
  setRateLimit(key: string, doc: RateLimitDoc): void;
}

export interface InteractionStore {
  runTransaction<T>(fn: (tx: InteractionTx) => Promise<T>): Promise<T>;
  /** Devices of `uid` that did not opt out of interaction pushes. */
  pushTokens(uid: string): Promise<DeviceToken[]>;
  removeDevice(uid: string, deviceId: string): Promise<void>;
}

export interface PushMessage {
  /** Localized on the device from Localizable.strings (no message text in the payload). */
  locKey: string;
  locArgs: string[];
  data: Record<string, string>;
  threadId: string;
}

export interface Messenger {
  /** Returns tokens the push service reported as invalid / unregistered. */
  send(tokens: string[], message: PushMessage): Promise<{ invalidTokens: string[]; successCount: number }>;
}

export interface InteractionConfig {
  rateLimit: { windowMs: number; maxSends: number };
}

export const DEFAULT_INTERACTION_CONFIG: InteractionConfig = {
  rateLimit: { windowMs: 10 * 60_000, maxSends: 30 },
};

const REQUEST_ID = /^[A-Za-z0-9-]{8,64}$/;

/**
 * sendInteraction (spec §6, §13): verify active couple → rate limit → write once (idempotent by
 * clientRequestId) → push to the partner's devices. Push is best effort; the inbox is the durable record.
 * The sender and recipient are always derived from auth + the couple record, never from the client.
 */
export class InteractionService {
  readonly #store: InteractionStore;
  readonly #messenger: Messenger;
  readonly #now: () => Date;
  readonly #config: InteractionConfig;

  constructor(deps: { store: InteractionStore; messenger: Messenger; clock?: () => Date; config?: InteractionConfig }) {
    this.#store = deps.store;
    this.#messenger = deps.messenger;
    this.#now = deps.clock ?? (() => new Date());
    this.#config = deps.config ?? DEFAULT_INTERACTION_CONFIG;
  }

  static interactionId(senderId: string, clientRequestId: string): string {
    return createHash("sha256").update(`${senderId}:${clientRequestId}`).digest("hex").slice(0, 32);
  }

  async send(uid: string, input: { type: unknown; clientRequestId: unknown }): Promise<{ interactionId: string; duplicate: boolean; pushed: number }> {
    if (typeof input.type !== "string" || !(INTERACTION_TYPES as readonly string[]).includes(input.type)) fail("invalid-argument", "invalid-input");
    if (typeof input.clientRequestId !== "string" || !REQUEST_ID.test(input.clientRequestId)) fail("invalid-argument", "invalid-input");
    const type = input.type as InteractionType;
    const clientRequestId = input.clientRequestId as string;
    const interactionId = InteractionService.interactionId(uid, clientRequestId);

    const result = await this.#store.runTransaction(async (tx) => {
      const now = this.#now();
      const sender = await tx.getUser(uid);
      const coupleId = sender?.activeCoupleId;
      if (!coupleId) return fail("failed-precondition", "not-paired");
      const couple = await tx.getCouple(coupleId);
      if (!couple || couple.status !== "active" || !couple.memberIds.includes(uid) || couple.memberIds.length !== 2) {
        return fail("failed-precondition", "not-paired");
      }
      const recipientId = couple.memberIds.find((m) => m !== uid)!;
      const existing = await tx.getInteraction(coupleId, interactionId);
      if (existing) return { coupleId, recipientId, senderName: sender.displayName, duplicate: true };

      const key = `interaction:${uid}`;
      const limit = await tx.getRateLimit(key);
      const { windowMs, maxSends } = this.#config.rateLimit;
      const fresh = !limit || now.getTime() - limit.windowStart.getTime() >= windowMs;
      const next = fresh ? { windowStart: now, count: 1 } : { windowStart: limit.windowStart, count: limit.count + 1 };
      if (next.count > maxSends) fail("resource-exhausted", "rate-limited");

      tx.setRateLimit(key, next);
      tx.setInteraction(coupleId, interactionId, { senderId: uid, recipientId, type, clientRequestId, createdAt: now });
      return { coupleId, recipientId, senderName: sender.displayName, duplicate: false };
    });

    // A retried request never pushes twice.
    if (result.duplicate) return { interactionId, duplicate: true, pushed: 0 };

    let pushed = 0;
    try {
      const devices = await this.#store.pushTokens(result.recipientId);
      if (devices.length > 0) {
        const outcome = await this.#messenger.send(devices.map((d) => d.token), {
          locKey: `push.interaction.${type}`,
          locArgs: [result.senderName || ""],
          data: { kind: "interaction", interactionId, type, coupleId: result.coupleId },
          threadId: `interactions.${result.coupleId}`,
        });
        pushed = outcome.successCount;
        for (const device of devices.filter((d) => outcome.invalidTokens.includes(d.token))) {
          await this.#store.removeDevice(result.recipientId, device.deviceId);
        }
      }
    } catch (error) {
      // Push is best effort: the interaction is saved and visible in the inbox.
      if (error instanceof PairingError) throw error;
      console.warn("push failed", error instanceof Error ? error.name : "unknown");
    }
    return { interactionId, duplicate: false, pushed };
  }
}

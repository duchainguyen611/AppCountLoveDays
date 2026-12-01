import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { PairingError, type PairingReason } from "../src/pairing/errors.ts";
import type { CoupleDoc, RateLimitDoc, UserDoc } from "../src/pairing/model.ts";
import { InteractionService, type DeviceToken, type InteractionDoc, type InteractionStore, type InteractionTx, type Messenger, type PushMessage } from "../src/interactions/service.ts";
import { MemoryPairingStore } from "../src/pairing/memoryStore.ts";
import { PairingService } from "../src/pairing/service.ts";
import { SecretHasher } from "../src/pairing/codes.ts";

class MemoryInteractionStore implements InteractionStore {
  users = new Map<string, UserDoc>();
  couples = new Map<string, CoupleDoc>();
  interactions = new Map<string, InteractionDoc>();
  limits = new Map<string, RateLimitDoc>();
  devices = new Map<string, DeviceToken[]>();
  #queue: Promise<unknown> = Promise.resolve();

  runTransaction<T>(fn: (tx: InteractionTx) => Promise<T>): Promise<T> {
    const run = this.#queue.then(async () => {
      const writes: Array<() => void> = [];
      const tx: InteractionTx = {
        getUser: async (uid) => this.users.get(uid) ?? null,
        getCouple: async (id) => this.couples.get(id) ?? null,
        getInteraction: async (cid, id) => this.interactions.get(`${cid}/${id}`) ?? null,
        getRateLimit: async (k) => this.limits.get(k) ?? null,
        setInteraction: (cid, id, doc) => writes.push(() => this.interactions.set(`${cid}/${id}`, doc)),
        setRateLimit: (k, doc) => writes.push(() => this.limits.set(k, doc)),
      };
      const result = await fn(tx);
      writes.forEach((w) => w());
      return result;
    });
    this.#queue = run.catch(() => undefined);
    return run;
  }

  async pushTokens(uid: string) { return this.devices.get(uid) ?? []; }
  async removeDevice(uid: string, deviceId: string) {
    this.devices.set(uid, (this.devices.get(uid) ?? []).filter((d) => d.deviceId !== deviceId));
  }
}

class FakeMessenger implements Messenger {
  sent: Array<{ tokens: string[]; message: PushMessage }> = [];
  invalid: string[] = [];
  fail = false;
  async send(tokens: string[], message: PushMessage) {
    if (this.fail) throw new Error("fcm down");
    this.sent.push({ tokens, message });
    return { invalidTokens: this.invalid.filter((t) => tokens.includes(t)), successCount: tokens.length - this.invalid.length };
  }
}

const reason = (r: PairingReason) => (e: unknown) => e instanceof PairingError && e.reason === r;

function setup() {
  const store = new MemoryInteractionStore();
  const messenger = new FakeMessenger();
  let now = new Date("2026-12-01T05:00:00Z");
  store.users.set("A", { displayName: "Bạn", activeCoupleId: "c1" });
  store.users.set("B", { displayName: "Người ấy", activeCoupleId: "c1" });
  store.users.set("C", { displayName: "C", activeCoupleId: "c2" });
  const base = { relationshipStartDate: "2026-05-30", timezone: "UTC", name: "x", createdBy: "A", createdAt: now, updatedAt: now };
  store.couples.set("c1", { ...base, memberIds: ["A", "B"], status: "active" });
  store.couples.set("c2", { ...base, memberIds: ["C"], status: "solo" });
  store.devices.set("B", [{ deviceId: "d1", token: "tok1" }, { deviceId: "d2", token: "tok-dead" }]);
  const service = new InteractionService({ store, messenger, clock: () => now });
  return { store, messenger, service, advance: (ms: number) => { now = new Date(now.getTime() + ms); } };
}

describe("sendInteraction", () => {
  it("saves once and pushes to the partner with a localization key, no message text", async () => {
    const t = setup();
    const r = await t.service.send("A", { type: "hug", clientRequestId: "req-00000001" });
    assert.equal(r.duplicate, false);
    const saved = t.store.interactions.get(`c1/${r.interactionId}`)!;
    assert.equal(saved.senderId, "A");
    assert.equal(saved.recipientId, "B", "recipient derived from the couple");
    assert.equal(t.messenger.sent.length, 1);
    assert.deepEqual(t.messenger.sent[0]!.tokens, ["tok1", "tok-dead"]);
    assert.equal(t.messenger.sent[0]!.message.locKey, "push.interaction.hug");
    assert.equal(t.messenger.sent[0]!.message.data.interactionId, r.interactionId);
  });

  it("retries with the same clientRequestId are idempotent and never push twice", async () => {
    const t = setup();
    const a = await t.service.send("A", { type: "loveYou", clientRequestId: "req-00000002" });
    const b = await t.service.send("A", { type: "loveYou", clientRequestId: "req-00000002" });
    assert.equal(a.interactionId, b.interactionId);
    assert.equal(b.duplicate, true);
    assert.equal(t.store.interactions.size, 1);
    assert.equal(t.messenger.sent.length, 1);
  });

  it("removes tokens reported invalid", async () => {
    const t = setup();
    t.messenger.invalid = ["tok-dead"];
    await t.service.send("A", { type: "kiss", clientRequestId: "req-00000003" });
    assert.deepEqual(t.store.devices.get("B")!.map((d) => d.deviceId), ["d1"]);
  });

  it("push failure still records the interaction", async () => {
    const t = setup();
    t.messenger.fail = true;
    const r = await t.service.send("A", { type: "missYou", clientRequestId: "req-00000004" });
    assert.equal(r.pushed, 0);
    assert.ok(t.store.interactions.has(`c1/${r.interactionId}`));
  });

  it("rejects unpaired senders, bad types and bad request ids", async () => {
    const t = setup();
    await assert.rejects(t.service.send("C", { type: "hug", clientRequestId: "req-00000005" }), reason("not-paired"));
    await assert.rejects(t.service.send("Z", { type: "hug", clientRequestId: "req-00000005" }), reason("not-paired"));
    await assert.rejects(t.service.send("A", { type: "stalk", clientRequestId: "req-00000005" }), reason("invalid-input"));
    await assert.rejects(t.service.send("A", { type: "hug", clientRequestId: "x" }), reason("invalid-input"));
  });

  it("rate limits per sender", async () => {
    const t = setup();
    for (let i = 0; i < 30; i++) await t.service.send("A", { type: "loveYou", clientRequestId: `req-${String(i).padStart(8, "0")}` });
    await assert.rejects(t.service.send("A", { type: "loveYou", clientRequestId: "req-99999999" }), reason("rate-limited"));
    await t.service.send("B", { type: "loveYou", clientRequestId: "req-b0000001" });
    t.advance(10 * 60_000);
    await t.service.send("A", { type: "loveYou", clientRequestId: "req-a0000001" });
  });
});

describe("leaveAnySpace (account deletion)", () => {
  it("archives an active couple, frees the partner and cancels invites", async () => {
    const store = new MemoryPairingStore();
    const pairing = new PairingService({ store, hasher: new SecretHasher("k".repeat(40)) });
    const space = (uid: string) => pairing.createCoupleSpace(uid, { displayName: uid, relationshipStartDate: "2026-05-30", timezone: "UTC", name: "x" });
    const { coupleId } = await space("A");
    const invite = await pairing.createInvite("A");
    const r = await pairing.requestPair("B", { code: invite.code });
    await pairing.approvePair("A", r.requestId);

    assert.equal(await pairing.leaveAnySpace("B"), coupleId);
    assert.equal(store.data.couples.get(coupleId)?.status, "archived");
    assert.equal(store.data.users.get("A")?.activeCoupleId, null);

    await space("C");
    await pairing.createInvite("C");
    const solo = store.data.users.get("C")!.activeCoupleId!;
    assert.equal(await pairing.leaveAnySpace("C"), solo);
    assert.ok([...store.data.invitations.values()].filter((i) => i.issuerId === "C").every((i) => i.status === "cancelled"));
    assert.equal(await pairing.leaveAnySpace("nobody"), null);
  });
});

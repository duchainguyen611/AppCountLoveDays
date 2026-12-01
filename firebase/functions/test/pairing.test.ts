import assert from "node:assert/strict";
import { beforeEach, describe, it } from "node:test";
import { CODE_ALPHABET, generateInviteCode, generateInviteToken, isInviteToken, normalizeInviteCode, SecretHasher } from "../src/pairing/codes.ts";
import { PairingError, type PairingReason } from "../src/pairing/errors.ts";
import { MemoryPairingStore } from "../src/pairing/memoryStore.ts";
import { isValidDateString, isValidTimeZone, PairingService } from "../src/pairing/service.ts";

const KEY = "test-key-test-key-test-key-test-key!!";
const A = "uid_A";
const B = "uid_B";
const C = "uid_C";

async function rejectsWith(promise: Promise<unknown>, reason: PairingReason) {
  await assert.rejects(promise, (error: unknown) => {
    assert.ok(error instanceof PairingError, `expected PairingError, got ${String(error)}`);
    assert.equal(error.reason, reason);
    return true;
  });
}

function setup(options: { codes?: string[] } = {}) {
  const store = new MemoryPairingStore();
  let now = new Date("2026-12-01T05:00:00Z");
  const codes = [...(options.codes ?? [])];
  const service = new PairingService({
    store,
    hasher: new SecretHasher(KEY),
    clock: () => now,
    randomCode: codes.length ? () => codes.shift() ?? generateInviteCode() : undefined,
  });
  return {
    store,
    service,
    advance(ms: number) { now = new Date(now.getTime() + ms); },
    space: (uid: string, name = uid) =>
      service.createCoupleSpace(uid, { displayName: name, relationshipStartDate: "2026-05-30", timezone: "Asia/Ho_Chi_Minh", name: "Our little world" }),
  };
}

describe("codes", () => {
  it("generates 6-char codes from the unambiguous alphabet", () => {
    for (let i = 0; i < 200; i++) {
      const code = generateInviteCode();
      assert.equal(code.length, 6);
      for (const ch of code) assert.ok(CODE_ALPHABET.includes(ch));
    }
    assert.ok(!/[01IO]/.test(CODE_ALPHABET));
  });

  it("normalizes user input", () => {
    assert.equal(normalizeInviteCode(" ab-c 2d3 "), "ABC2D3");
    assert.equal(normalizeInviteCode("ABC2D"), null);
    assert.equal(normalizeInviteCode("ABC2D0"), null); // 0 not in alphabet
  });

  it("tokens are 256-bit base64url", () => {
    const token = generateInviteToken();
    assert.ok(isInviteToken(token));
    assert.notEqual(token, generateInviteToken());
    assert.ok(!isInviteToken("short"));
  });

  it("hashes are keyed and domain-separated", () => {
    const h = new SecretHasher(KEY);
    assert.equal(h.hash("code", "ABC234"), h.hash("code", "ABC234"));
    assert.notEqual(h.hash("code", "ABC234"), h.hash("token", "ABC234"));
    assert.notEqual(h.hash("code", "ABC234"), new SecretHasher(KEY + "x").hash("code", "ABC234"));
    assert.throws(() => new SecretHasher("too-short"));
  });

  it("validates dates and timezones", () => {
    assert.ok(isValidDateString("2024-02-29"));
    assert.ok(!isValidDateString("2025-02-29"));
    assert.ok(!isValidDateString("2026-5-30"));
    assert.ok(isValidTimeZone("Asia/Ho_Chi_Minh"));
    assert.ok(!isValidTimeZone("Mars/Base"));
  });
});

describe("couple space", () => {
  it("creates a solo space and rejects a second one", async () => {
    const t = setup();
    const { coupleId } = await t.space(A);
    const couple = t.store.data.couples.get(coupleId)!;
    assert.equal(couple.status, "solo");
    assert.deepEqual(couple.memberIds, [A]);
    assert.equal(couple.relationshipStartDate, "2026-05-30");
    assert.equal(t.store.data.users.get(A)?.activeCoupleId, coupleId);
    await rejectsWith(t.space(A), "already-has-space");
  });

  it("validates input", async () => {
    const t = setup();
    await rejectsWith(t.service.createCoupleSpace(A, { displayName: "A", relationshipStartDate: "2026-02-30", timezone: "Asia/Ho_Chi_Minh", name: "x" }), "invalid-start-date");
    await rejectsWith(t.service.createCoupleSpace(A, { displayName: "A", relationshipStartDate: "2026-05-30", timezone: "Nowhere", name: "x" }), "invalid-timezone");
    await rejectsWith(t.service.createCoupleSpace(A, { displayName: " ", relationshipStartDate: "2026-05-30", timezone: "UTC", name: "x" }), "invalid-input");
  });
});

describe("happy path", () => {
  it("A invites, B previews + requests, A approves → both share one active couple", async () => {
    const t = setup();
    const { coupleId } = await t.space(A, "Bạn");
    await t.service.createCoupleSpace(B, { displayName: "Người ấy", relationshipStartDate: "2026-06-01", timezone: "UTC", name: "solo" }).catch(() => {});
    const invite = await t.service.createInvite(A);
    assert.equal(invite.code.length, 6);

    // No raw secrets stored.
    const stored = t.store.data.invitations.get(invite.inviteId)!;
    assert.ok(!JSON.stringify(stored).includes(invite.code));
    assert.ok(!JSON.stringify(stored).includes(invite.token));

    const preview = await t.service.previewInvite(B, { code: invite.code.toLowerCase() });
    assert.equal(preview.issuerDisplayName, "Bạn");
    assert.equal(preview.relationshipStartDate, "2026-05-30");
    assert.equal(preview.requesterHasSoloSpace, true);

    await rejectsWith(t.service.requestPair(B, { code: invite.code }), "solo-space-exists");
    const { requestId } = await t.service.requestPair(B, { code: invite.code }, true);
    assert.equal(t.store.data.pairRequests.get(requestId)?.requesterDisplayName, "Người ấy");

    const result = await t.service.approvePair(A, requestId);
    assert.equal(result.coupleId, coupleId);

    const couple = t.store.data.couples.get(coupleId)!;
    assert.equal(couple.status, "active");
    assert.deepEqual(couple.memberIds, [A, B]);
    assert.equal(couple.relationshipStartDate, "2026-05-30", "B adopts A's start date");
    assert.equal(t.store.data.users.get(B)?.activeCoupleId, coupleId);
    assert.equal(t.store.data.invitations.get(invite.inviteId)?.status, "consumed");

    // B's own solo space is archived, not merged or deleted.
    const bSolo = [...t.store.data.couples.values()].find((c) => c.createdBy === B)!;
    assert.equal(bSolo.status, "archived");
  });

  it("works with the QR token and for a requester without any space", async () => {
    const t = setup();
    await t.space(A);
    const invite = await t.service.createInvite(A);
    const preview = await t.service.previewInvite(B, { token: invite.token });
    assert.equal(preview.requesterHasSoloSpace, false);
    const { requestId } = await t.service.requestPair(B, { token: invite.token });
    await t.service.approvePair(A, requestId);
    assert.equal(t.store.data.users.get(B)?.activeCoupleId, t.store.data.users.get(A)?.activeCoupleId);
  });
});

describe("invite edge cases", () => {
  let t: ReturnType<typeof setup>;
  beforeEach(async () => {
    t = setup();
    await t.space(A);
  });

  it("wrong code", async () => {
    await t.service.createInvite(A);
    await rejectsWith(t.service.previewInvite(B, { code: "ZZZZZZ" }), "invite-not-found");
    await rejectsWith(t.service.previewInvite(B, { code: "bad" }), "invalid-input");
    await rejectsWith(t.service.previewInvite(B, {}), "invalid-input");
  });

  it("expired invite is rejected on access even before cleanup", async () => {
    const invite = await t.service.createInvite(A);
    t.advance(15 * 60_000);
    await rejectsWith(t.service.previewInvite(B, { code: invite.code }), "invite-expired");
    await rejectsWith(t.service.requestPair(B, { code: invite.code }), "invite-expired");
  });

  it("self-pairing is refused", async () => {
    const invite = await t.service.createInvite(A);
    await rejectsWith(t.service.previewInvite(A, { code: invite.code }), "self-pair");
  });

  it("issuing a new invite cancels the previous one", async () => {
    const first = await t.service.createInvite(A);
    await t.service.createInvite(A);
    await rejectsWith(t.service.previewInvite(B, { code: first.code }), "invite-not-found");
  });

  it("only one requester can claim a code; retries by the same requester are idempotent", async () => {
    const invite = await t.service.createInvite(A);
    const first = await t.service.requestPair(B, { code: invite.code });
    const retry = await t.service.requestPair(B, { code: invite.code });
    assert.equal(retry.requestId, first.requestId);
    await rejectsWith(t.service.requestPair(C, { code: invite.code }), "invite-used");
  });

  it("cancelled request frees the code; rejected request kills it", async () => {
    const invite = await t.service.createInvite(A);
    const r1 = await t.service.requestPair(B, { code: invite.code });
    await rejectsWith(t.service.cancelPairRequest(C, r1.requestId), "not-requester");
    await t.service.cancelPairRequest(B, r1.requestId);
    const r2 = await t.service.requestPair(C, { code: invite.code });
    await rejectsWith(t.service.rejectPair(B, r2.requestId), "not-issuer");
    await t.service.rejectPair(A, r2.requestId);
    await rejectsWith(t.service.requestPair(B, { code: invite.code }), "invite-not-found");
    await rejectsWith(t.service.approvePair(A, r2.requestId), "request-closed");
  });

  it("issuer cancelling the invite blocks approval", async () => {
    const invite = await t.service.createInvite(A);
    const r = await t.service.requestPair(B, { code: invite.code });
    await rejectsWith(t.service.cancelInvite(B, invite.inviteId), "not-issuer");
    await t.service.cancelInvite(A, invite.inviteId);
    await rejectsWith(t.service.approvePair(A, r.requestId), "request-closed");
  });

  it("only the issuer can approve, and not after expiry", async () => {
    const invite = await t.service.createInvite(A);
    const r = await t.service.requestPair(B, { code: invite.code });
    await rejectsWith(t.service.approvePair(B, r.requestId), "not-issuer");
    await rejectsWith(t.service.approvePair(C, r.requestId), "not-issuer");
    t.advance(16 * 60_000);
    await rejectsWith(t.service.approvePair(A, r.requestId), "request-expired");
    await rejectsWith(t.service.approvePair(A, "nope"), "request-not-found");
  });

  it("approve is idempotent and safe under concurrent calls", async () => {
    const invite = await t.service.createInvite(A);
    const r = await t.service.requestPair(B, { code: invite.code });
    const results = await Promise.all([t.service.approvePair(A, r.requestId), t.service.approvePair(A, r.requestId)]);
    assert.equal(results[0].coupleId, results[1].coupleId);
    const couple = t.store.data.couples.get(results[0].coupleId)!;
    assert.deepEqual(couple.memberIds, [A, B]);
  });

  it("a requester who paired elsewhere meanwhile cannot be approved", async () => {
    await t.space(C);
    const inviteA = await t.service.createInvite(A);
    const inviteC = await t.service.createInvite(C);
    const toA = await t.service.requestPair(B, { code: inviteA.code });
    const toC = await t.service.requestPair(B, { code: inviteC.code });
    await t.service.approvePair(C, toC.requestId);
    await rejectsWith(t.service.approvePair(A, toA.requestId), "requester-unavailable");
    assert.deepEqual(t.store.data.couples.get(t.store.data.users.get(A)!.activeCoupleId!)!.memberIds, [A]);
  });

  it("already-paired users cannot invite or request", async () => {
    const invite = await t.service.createInvite(A);
    const r = await t.service.requestPair(B, { code: invite.code });
    await t.service.approvePair(A, r.requestId);
    await rejectsWith(t.service.createInvite(A), "already-paired");
    await rejectsWith(t.service.createInvite(B), "already-paired");
    await t.space(C);
    const inviteC = await t.service.createInvite(C);
    await rejectsWith(t.service.requestPair(B, { code: inviteC.code }), "already-paired");
  });

  it("cannot invite without a space", async () => {
    await rejectsWith(t.service.createInvite(C), "no-couple");
  });

  it("retries on a code collision with an open invite", async () => {
    const t2 = setup({ codes: ["ABCDEF", "ABCDEF", "GHJKLM"] });
    await t2.space(A);
    await t2.space(C);
    const first = await t2.service.createInvite(A);
    const second = await t2.service.createInvite(C);
    assert.equal(first.code, "ABCDEF");
    assert.equal(second.code, "GHJKLM");
  });
});

describe("rate limiting", () => {
  it("limits lookups per user per window, including failed ones", async () => {
    const t = setup();
    await t.space(A);
    const invite = await t.service.createInvite(A);
    for (let i = 0; i < 10; i++) await rejectsWith(t.service.previewInvite(B, { code: "ZZZZZZ" }), "invite-not-found");
    await rejectsWith(t.service.previewInvite(B, { code: invite.code }), "rate-limited");
    // Other users are unaffected.
    await t.service.previewInvite(C, { code: invite.code });
    // New window.
    t.advance(10 * 60_000);
    await t.service.previewInvite(B, { code: invite.code });
  });
});

describe("unlink", () => {
  it("either member can leave; couple archived and both lose access", async () => {
    const t = setup();
    const { coupleId } = await t.space(A);
    const invite = await t.service.createInvite(A);
    const r = await t.service.requestPair(B, { code: invite.code });
    await t.service.approvePair(A, r.requestId);

    await rejectsWith(t.service.unlinkCouple(C), "not-paired");
    const out = await t.service.unlinkCouple(B);
    assert.equal(out.archivedCoupleId, coupleId);
    assert.equal(t.store.data.couples.get(coupleId)?.status, "archived");
    assert.equal(t.store.data.users.get(A)?.activeCoupleId, null);
    assert.equal(t.store.data.users.get(B)?.activeCoupleId, null);
    await rejectsWith(t.service.unlinkCouple(A), "not-paired");

    // Both can start over.
    await t.space(A);
    await t.service.createInvite(A);
  });
});

describe("memory store", () => {
  it("rejects reads after writes, like Firestore", async () => {
    const store = new MemoryPairingStore();
    await assert.rejects(
      store.runTransaction(async (tx) => {
        tx.mergeUser("x", { displayName: "x" });
        await tx.getUser("x");
      }),
      /after a write/,
    );
    assert.equal(store.data.users.size, 0, "failed transaction writes nothing");
  });
});

import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { PairingError, type PairingReason } from "../src/pairing/errors.ts";
import { MemoryDocStore } from "../src/v2/docStore.ts";
import { addDays, computeStreak, dateKey, QUESTIONS, questionIdFor, V2Service } from "../src/v2/service.ts";

const reason = (r: PairingReason) => (e: unknown) => e instanceof PairingError && e.reason === r;

function setup() {
  const store = new MemoryDocStore();
  let now = new Date("2026-12-01T05:00:00Z"); // 12:00 in Ho Chi Minh
  const base = { relationshipStartDate: "2026-05-30", timezone: "Asia/Ho_Chi_Minh", name: "x", createdBy: "A", createdAt: now, updatedAt: now };
  store.docs.set("users/A", { displayName: "A", activeCoupleId: "c1" });
  store.docs.set("users/B", { displayName: "B", activeCoupleId: "c1" });
  store.docs.set("users/C", { displayName: "C", activeCoupleId: null });
  store.docs.set("couples/c1", { ...base, memberIds: ["A", "B"], status: "active" });
  const service = new V2Service({ store, clock: () => now, random: () => 0 });
  return { store, service, advanceDays: (n: number) => { now = new Date(now.getTime() + n * 86_400_000); } };
}

describe("helpers", () => {
  it("dateKey uses the couple timezone", () => {
    const instant = new Date("2026-11-30T18:30:00Z");
    assert.equal(dateKey(instant, "Asia/Ho_Chi_Minh"), "2026-12-01");
    assert.equal(dateKey(instant, "UTC"), "2026-11-30");
    assert.equal(addDays("2026-12-31", 1), "2027-01-01");
    assert.equal(addDays("2024-03-01", -1), "2024-02-29");
  });

  it("question choice is deterministic per couple and day", () => {
    assert.equal(questionIdFor("c1", "2026-12-01"), questionIdFor("c1", "2026-12-01"));
    assert.ok(questionIdFor("c1", "2026-12-01") < QUESTIONS.length);
  });

  it("streak counts days both checked in; today unfinished does not break it", () => {
    const m = new Map<string, string[]>([
      ["2026-11-27", ["A", "B"]],
      ["2026-11-28", ["A", "B"]],
      ["2026-11-29", ["A"]],
      ["2026-11-30", ["A", "B"]],
      ["2026-12-01", ["A"]],
    ]);
    const s = computeStreak(m, "2026-12-01", "A", "B");
    assert.equal(s.current, 1);
    assert.equal(s.longest, 2);
    assert.deepEqual(s.week.at(-1), { date: "2026-12-01", me: true, partner: false });
    assert.equal(s.week.length, 7);
  });
});

describe("love jar", () => {
  it("dated letters stay locked server-side until the day, body never in the readable doc", async () => {
    const t = setup();
    const { letterId } = await t.service.writeLetter("A", { body: "Gửi em của tương lai", openMode: "date", openOn: "2026-12-24" });
    const letter = t.store.docs.get(`couples/c1/loveLetters/${letterId}`)!;
    assert.equal(letter.recipientId, "B");
    assert.equal(letter.body, undefined, "body is not in the client-readable document");
    assert.equal(t.store.docs.get(`letterBodies/${letterId}`)!.body, "Gửi em của tương lai");

    await assert.rejects(t.service.openLetter("B", letterId), reason("letter-locked"));
    await assert.rejects(t.service.openLetter("A", letterId), reason("not-requester"));
    t.advanceDays(23);
    const opened = await t.service.openLetter("B", letterId);
    assert.equal(opened.body, "Gửi em của tương lai");
    assert.equal(t.store.docs.get(`couples/c1/loveLetters/${letterId}`)!.status, "opened");
  });

  it("random letters open on demand; empty jar returns null", async () => {
    const t = setup();
    assert.equal(await t.service.openRandomLetter("B"), null);
    await t.service.writeLetter("A", { body: "Thương", openMode: "random" });
    const opened = await t.service.openRandomLetter("B");
    assert.equal(opened?.body, "Thương");
    assert.equal(await t.service.openRandomLetter("B"), null);
  });

  it("validates and lets the author withdraw unopened letters only", async () => {
    const t = setup();
    await assert.rejects(t.service.writeLetter("A", { body: "", openMode: "random" }), reason("invalid-input"));
    await assert.rejects(t.service.writeLetter("A", { body: "x", openMode: "date", openOn: "2026-12-01" }), reason("invalid-input"));
    await assert.rejects(t.service.writeLetter("C", { body: "x", openMode: "random" }), reason("not-paired"));
    const { letterId } = await t.service.writeLetter("A", { body: "x", openMode: "random" });
    await assert.rejects(t.service.deleteLetter("B", letterId), reason("not-issuer"));
    await t.service.deleteLetter("A", letterId);
    assert.equal(t.store.docs.get(`letterBodies/${letterId}`)!.body, "");
  });
});

describe("daily question", () => {
  it("answers stay private until both answer, then reveal together", async () => {
    const t = setup();
    const q = await t.service.todayQuestion("A");
    assert.equal(q.dateKey, "2026-12-01");
    assert.equal(q.revealed, false);

    const first = await t.service.submitAnswer("A", { dateKey: q.dateKey, text: "Lúc bạn cười" });
    assert.equal(first.revealed, false);
    const session = t.store.docs.get("couples/c1/questionSessions/2026-12-01")!;
    assert.equal(session.answers, undefined, "no answer text before both answered");
    const forB = await t.service.todayQuestion("B");
    assert.equal(forB.answeredByPartner, true);
    assert.equal(forB.answers, null);

    const second = await t.service.submitAnswer("B", { dateKey: q.dateKey, text: "Buổi hẹn đầu" });
    assert.equal(second.revealed, true);
    const revealed = await t.service.todayQuestion("A");
    assert.deepEqual(revealed.answers, { B: "Buổi hẹn đầu", A: "Lúc bạn cười" });
    await assert.rejects(t.service.submitAnswer("A", { dateKey: q.dateKey, text: "đổi" }), reason("request-closed"));
  });

  it("rejects answers for arbitrary dates; yesterday is allowed", async () => {
    const t = setup();
    await assert.rejects(t.service.submitAnswer("A", { dateKey: "2026-11-20", text: "x" }), reason("invalid-input"));
    await t.service.submitAnswer("A", { dateKey: "2026-11-30", text: "x" });
  });
});

describe("streak check-in", () => {
  it("counts consecutive days where both checked in", async () => {
    const t = setup();
    await t.service.checkIn("A");
    let s = await t.service.checkIn("B");
    assert.equal(s.current, 1);
    t.advanceDays(1);
    await t.service.checkIn("A");
    s = await t.service.streak("B");
    assert.equal(s.current, 1, "today not finished yet: streak kept from yesterday");
    await t.service.checkIn("B");
    s = await t.service.streak("A");
    assert.equal(s.current, 2);
    assert.equal(s.longest, 2);
  });
});

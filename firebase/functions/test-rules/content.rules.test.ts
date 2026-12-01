// Phase 3 content rules: memories, goals, events, albums, media (Firestore) + media files (Storage).
// Run: npx firebase-tools emulators:exec --only firestore,storage --project demo-ourdays "npm --prefix functions run test:rules"
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from "@firebase/rules-unit-testing";
import { deleteDoc, doc, getDoc, serverTimestamp, setDoc, updateDoc } from "firebase/firestore";
import { getBytes, ref, uploadBytes } from "firebase/storage";
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";

const A = "alice";
const B = "bob";
const C = "carol";
const X = "xena";

let env: RulesTestEnvironment;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-ourdays",
    firestore: { rules: readFileSync(new URL("../../firestore.rules", import.meta.url), "utf8") },
    storage: { rules: readFileSync(new URL("../../storage.rules", import.meta.url), "utf8") },
  });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "couples", "c1"), { memberIds: [A, B], status: "active", name: "Us", relationshipStartDate: "2026-05-30", timezone: "Asia/Ho_Chi_Minh" });
    await setDoc(doc(db, "couples", "old"), { memberIds: [X, C], status: "archived", name: "Old", relationshipStartDate: "2025-01-01", timezone: "UTC" });
    await setDoc(doc(db, "couples", "c1", "memories", "m1"), { authorId: A, title: "First date", body: "", occurredOn: "2026-05-30", type: "memory", mediaIds: [], version: 1, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
    await setDoc(doc(db, "couples", "c1", "goals", "g1"), { authorId: A, title: "Sunset", note: "", category: "travel", isDone: false, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
    await setDoc(doc(db, "couples", "old", "memories", "m9"), { authorId: X, title: "Old", body: "", occurredOn: "2025-01-01", type: "memory", mediaIds: [], version: 1, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
  });
});

const fs = (uid: string) => env.authenticatedContext(uid).firestore();
const st = (uid: string) => env.authenticatedContext(uid).storage();
const now = serverTimestamp;

const memory = (author: string, extra: Record<string, unknown> = {}) => ({
  authorId: author, title: "Picnic", body: "Sun and cake", occurredOn: "2026-11-20", type: "memory",
  mediaIds: [], version: 1, mood: "happy", createdAt: now(), updatedAt: now(), ...extra,
});

describe("memories", () => {
  it("members read; outsiders, anonymous and former members cannot", async () => {
    await assertSucceeds(getDoc(doc(fs(B), "couples/c1/memories/m1")));
    await assertFails(getDoc(doc(fs(C), "couples/c1/memories/m1")));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "couples/c1/memories/m1")));
    await assertFails(getDoc(doc(fs(X), "couples/old/memories/m9")));
  });

  it("create requires own authorId, server timestamps and valid fields", async () => {
    await assertSucceeds(setDoc(doc(fs(B), "couples/c1/memories/m2"), memory(B)));
    await assertFails(setDoc(doc(fs(B), "couples/c1/memories/m3"), memory(A)));
    await assertFails(setDoc(doc(fs(B), "couples/c1/memories/m4"), memory(B, { title: "" })));
    await assertFails(setDoc(doc(fs(B), "couples/c1/memories/m5"), memory(B, { occurredOn: "30/05/2026" })));
    await assertFails(setDoc(doc(fs(B), "couples/c1/memories/m6"), memory(B, { secret: true })));
    await assertFails(setDoc(doc(fs(C), "couples/c1/memories/m7"), memory(C)));
  });

  it("only the author edits (with version bump) or deletes", async () => {
    await setDoc(doc(fs(B), "couples/c1/memories/m2"), memory(B));
    await assertSucceeds(updateDoc(doc(fs(B), "couples/c1/memories/m2"), { title: "Picnic!", version: 2, updatedAt: now() }));
    await assertFails(updateDoc(doc(fs(B), "couples/c1/memories/m2"), { title: "stale write", version: 2, updatedAt: now() }));
    await assertFails(updateDoc(doc(fs(A), "couples/c1/memories/m2"), { title: "not mine", version: 3, updatedAt: now() }));
    await assertFails(deleteDoc(doc(fs(A), "couples/c1/memories/m2")));
    await assertSucceeds(deleteDoc(doc(fs(B), "couples/c1/memories/m2")));
  });
});

describe("goals", () => {
  it("either member completes and reopens; only completion fields", async () => {
    await assertSucceeds(updateDoc(doc(fs(B), "couples/c1/goals/g1"), { isDone: true, completedBy: B, completedAt: now(), updatedAt: now() }));
    await assertSucceeds(updateDoc(doc(fs(A), "couples/c1/goals/g1"), { isDone: false, completedBy: null, completedAt: null, updatedAt: now() }));
    await assertFails(updateDoc(doc(fs(B), "couples/c1/goals/g1"), { isDone: true, completedBy: A, completedAt: now(), updatedAt: now() }));
    await assertFails(updateDoc(doc(fs(B), "couples/c1/goals/g1"), { title: "renamed", updatedAt: now() }));
    await assertSucceeds(updateDoc(doc(fs(A), "couples/c1/goals/g1"), { title: "Sunset at the beach", updatedAt: now() }));
  });

  it("new goals start open", async () => {
    const goal = { authorId: B, title: "Concert", note: "", category: "entertainment", isDone: false, createdAt: now(), updatedAt: now() };
    await assertSucceeds(setDoc(doc(fs(B), "couples/c1/goals/g2"), goal));
    await assertFails(setDoc(doc(fs(B), "couples/c1/goals/g3"), { ...goal, isDone: true }));
    await assertFails(setDoc(doc(fs(B), "couples/c1/goals/g4"), { ...goal, category: "chores" }));
  });
});

describe("events and albums", () => {
  it("validates kind, recurrence, time and reminder", async () => {
    const e = { authorId: A, title: "Christmas", kind: "date", date: "2026-12-24", time: "19:30", recurrence: "none", reminderDaysBefore: 1, notes: "", createdAt: now(), updatedAt: now() };
    await assertSucceeds(setDoc(doc(fs(A), "couples/c1/events/e1"), e));
    await assertFails(setDoc(doc(fs(A), "couples/c1/events/e2"), { ...e, recurrence: "weekly" }));
    await assertFails(setDoc(doc(fs(A), "couples/c1/events/e3"), { ...e, time: "7pm" }));
    await assertFails(setDoc(doc(fs(A), "couples/c1/events/e4"), { ...e, reminderDaysBefore: 3 }));
  });

  it("albums are author-owned", async () => {
    await assertSucceeds(setDoc(doc(fs(A), "couples/c1/albums/a1"), { authorId: A, title: "Đà Lạt", createdAt: now(), updatedAt: now() }));
    await assertFails(deleteDoc(doc(fs(B), "couples/c1/albums/a1")));
  });
});

describe("interactions", () => {
  it("sender and recipient read; nobody writes from the client", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "couples/c1/interactions/i1"), { senderId: A, recipientId: B, type: "hug", clientRequestId: "r1" });
    });
    await assertSucceeds(getDoc(doc(fs(A), "couples/c1/interactions/i1")));
    await assertSucceeds(getDoc(doc(fs(B), "couples/c1/interactions/i1")));
    await assertFails(getDoc(doc(fs(C), "couples/c1/interactions/i1")));
    await assertFails(setDoc(doc(fs(A), "couples/c1/interactions/i2"), { senderId: A, recipientId: B, type: "hug" }));
  });
});

describe("V2 secrecy", () => {
  it("letter bodies and private answers are never client-readable; sealed letters readable by the two parties", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "couples/c1/loveLetters/l1"), { authorId: A, recipientId: B, status: "sealed", openMode: "date", openOn: "2027-01-01" });
      await setDoc(doc(db, "letterBodies/l1"), { coupleId: "c1", body: "secret" });
      await setDoc(doc(db, "privateAnswers/c1_2026-12-01_alice"), { text: "secret" });
      await setDoc(doc(db, "couples/c1/questionSessions/2026-12-01"), { questionId: 1, answeredBy: [A], revealed: false });
    });
    await assertSucceeds(getDoc(doc(fs(B), "couples/c1/loveLetters/l1")));
    await assertFails(getDoc(doc(fs(C), "couples/c1/loveLetters/l1")));
    await assertFails(getDoc(doc(fs(B), "letterBodies/l1")));
    await assertFails(getDoc(doc(fs(A), "letterBodies/l1")));
    await assertFails(getDoc(doc(fs(B), "privateAnswers/c1_2026-12-01_alice")));
    await assertSucceeds(getDoc(doc(fs(B), "couples/c1/questionSessions/2026-12-01")));
    await assertFails(updateDoc(doc(fs(B), "couples/c1/questionSessions/2026-12-01"), { revealed: true }));
    await assertFails(setDoc(doc(fs(A), "couples/c1/checkIns/2026-12-01"), { members: [A, B] }));
  });
});

describe("media metadata and files", () => {
  const meta = (uid: string, id: string) => ({
    uploaderId: uid, storagePath: `couples/c1/media/${id}/original`, mimeType: "image/jpeg", sizeBytes: 1000, status: "pending", createdAt: now(),
  });

  it("metadata path must match the document and couple", async () => {
    await assertSucceeds(setDoc(doc(fs(A), "couples/c1/media/p1"), meta(A, "p1")));
    await assertFails(setDoc(doc(fs(A), "couples/c1/media/p2"), meta(A, "other")));
    await assertFails(setDoc(doc(fs(A), "couples/c1/media/p3"), { ...meta(A, "p3"), mimeType: "application/pdf" }));
    await assertSucceeds(updateDoc(doc(fs(A), "couples/c1/media/p1"), { status: "ready" }));
    await assertFails(updateDoc(doc(fs(B), "couples/c1/media/p1"), { status: "failed" }));
  });

  it("only members upload and download; size and type enforced", async () => {
    const bytes = new Uint8Array([1, 2, 3]);
    const md = (uid: string, type = "image/jpeg") => ({ contentType: type, customMetadata: { uploaderId: uid } });
    await assertSucceeds(uploadBytes(ref(st(A), "couples/c1/media/p1/original"), bytes, md(A)));
    await assertSucceeds(getBytes(ref(st(B), "couples/c1/media/p1/original")));
    await assertFails(getBytes(ref(st(C), "couples/c1/media/p1/original")));
    await assertFails(uploadBytes(ref(st(C), "couples/c1/media/p2/original"), bytes, md(C)));
    await assertFails(uploadBytes(ref(st(A), "couples/c1/media/p3/original"), bytes, md(A, "application/pdf")));
    await assertFails(uploadBytes(ref(st(A), "couples/c1/media/p4/original"), bytes, md(B)));
    await assertFails(uploadBytes(ref(st(A), "couples/c1/other/file"), bytes, md(A)));
  });
});

// Firestore Security Rules tests (spec §13: A, B, outsider C, unlinked user, unauthenticated).
// Requires the Firestore emulator (Java + firebase-tools):
//   cd firebase && npx firebase-tools emulators:exec --only firestore "npm --prefix functions run test:rules"
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from "@firebase/rules-unit-testing";
import { doc, getDoc, serverTimestamp, setDoc, updateDoc, collection, query, where, getDocs } from "firebase/firestore";
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";

const A = "alice";
const B = "bob";
const C = "carol"; // outsider
const X = "xena"; // previously unlinked from an archived couple

let env: RulesTestEnvironment;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-ourdays",
    firestore: { rules: readFileSync(new URL("../../firestore.rules", import.meta.url), "utf8") },
  });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "users", A), { displayName: "A", activeCoupleId: "c1" });
    await setDoc(doc(db, "users", B), { displayName: "B", activeCoupleId: "c1" });
    await setDoc(doc(db, "users", C), { displayName: "C", activeCoupleId: null });
    await setDoc(doc(db, "users", X), { displayName: "X", activeCoupleId: null });
    await setDoc(doc(db, "couples", "c1"), { memberIds: [A, B], status: "active", name: "Us", relationshipStartDate: "2026-05-30", timezone: "Asia/Ho_Chi_Minh" });
    await setDoc(doc(db, "couples", "old"), { memberIds: [X, C], status: "archived", name: "Old", relationshipStartDate: "2025-01-01", timezone: "UTC" });
    await setDoc(doc(db, "invitations", "i1"), { issuerId: A, codeHash: "h", status: "active" });
    await setDoc(doc(db, "pairRequests", "r1"), { issuerId: C, requesterId: X, status: "pending", inviteId: "i9" });
    await setDoc(doc(db, "rateLimits", "pair-lookup:alice"), { count: 1 });
  });
});

const as = (uid: string) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

describe("users", () => {
  it("owner and partner can read; outsider and anonymous cannot", async () => {
    await assertSucceeds(getDoc(doc(as(A), "users", A)));
    await assertSucceeds(getDoc(doc(as(B), "users", A)));
    await assertFails(getDoc(doc(as(C), "users", A)));
    await assertFails(getDoc(doc(anon(), "users", A)));
  });

  it("owner may edit profile fields but never activeCoupleId", async () => {
    await assertSucceeds(updateDoc(doc(as(A), "users", A), { displayName: "Alice", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(A), "users", A), { activeCoupleId: "other", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(B), "users", A), { displayName: "hacked", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(A), "users", A), { displayName: "", updatedAt: serverTimestamp() }));
  });

  it("new user can create own profile without couple fields", async () => {
    const db = as("newbie");
    await assertSucceeds(setDoc(doc(db, "users", "newbie"), { displayName: "N", createdAt: serverTimestamp(), updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as("newbie2"), "users", "newbie2"), { displayName: "N", activeCoupleId: "c1", createdAt: serverTimestamp(), updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as(C), "users", "someoneElse"), { displayName: "N", createdAt: serverTimestamp(), updatedAt: serverTimestamp() }));
  });

  it("device tokens are private to the owner", async () => {
    const data = { fcmToken: "t", platform: "ios", updatedAt: serverTimestamp() };
    await assertSucceeds(setDoc(doc(as(A), "users", A, "devices", "d1"), data));
    await assertFails(getDoc(doc(as(B), "users", A, "devices", "d1")));
    await assertFails(setDoc(doc(as(B), "users", A, "devices", "d2"), data));
  });
});

describe("couples", () => {
  it("members of an active couple can read it; others cannot", async () => {
    await assertSucceeds(getDoc(doc(as(A), "couples", "c1")));
    await assertSucceeds(getDoc(doc(as(B), "couples", "c1")));
    await assertFails(getDoc(doc(as(C), "couples", "c1")));
    await assertFails(getDoc(doc(anon(), "couples", "c1")));
  });

  it("archived (unlinked) couples are not readable, even by former members", async () => {
    await assertFails(getDoc(doc(as(X), "couples", "old")));
  });

  it("members may rename but not change membership, status or start date", async () => {
    await assertSucceeds(updateDoc(doc(as(A), "couples", "c1"), { name: "Our world", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(A), "couples", "c1"), { memberIds: [A, C], updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(A), "couples", "c1"), { status: "archived", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(A), "couples", "c1"), { relationshipStartDate: "2020-01-01", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as(C), "couples", "c1"), { name: "x", updatedAt: serverTimestamp() }));
  });

  it("clients cannot create couples or write subcollections yet", async () => {
    await assertFails(setDoc(doc(as(C), "couples", "c2"), { memberIds: [C], status: "solo" }));
    await assertFails(setDoc(doc(as(A), "couples", "c1", "memories", "m1"), { title: "x" }));
  });
});

describe("backend-only collections", () => {
  it("invitations and rate limits are never readable or writable", async () => {
    await assertFails(getDoc(doc(as(A), "invitations", "i1")));
    await assertFails(setDoc(doc(as(A), "invitations", "i2"), { issuerId: A }));
    await assertFails(getDoc(doc(as(A), "rateLimits", "pair-lookup:alice")));
  });

  it("pair requests are readable by their two parties only, never writable", async () => {
    await assertSucceeds(getDoc(doc(as(C), "pairRequests", "r1")));
    await assertSucceeds(getDoc(doc(as(X), "pairRequests", "r1")));
    await assertFails(getDoc(doc(as(A), "pairRequests", "r1")));
    await assertFails(updateDoc(doc(as(C), "pairRequests", "r1"), { status: "approved" }));
    // Queries must be constrained to match the rules (rules are not filters).
    await assertSucceeds(getDocs(query(collection(as(C), "pairRequests"), where("issuerId", "==", C), where("status", "==", "pending"))));
    await assertFails(getDocs(collection(as(C), "pairRequests")));
  });
});

// Cloud Functions entry point (spec §13). Phase 2: couple space, pairing, unlink.
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { FcmMessenger, FirestoreInteractionStore } from "./interactions/adapters.ts";
import { InteractionService } from "./interactions/service.ts";
import { FirestoreDocStore } from "./v2/docStore.ts";
import { V2Service } from "./v2/service.ts";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall, type CallableRequest } from "firebase-functions/v2/https";
import { SecretHasher } from "./pairing/codes.ts";
import { PairingError } from "./pairing/errors.ts";
import { FirestorePairingStore } from "./pairing/firestoreStore.ts";
import { PairingService } from "./pairing/service.ts";

initializeApp();

/**
 * HMAC key for invite codes/tokens. Set with `firebase functions:secrets:set INVITE_HMAC_KEY`
 * (≥ 32 random bytes). In the emulator, put it in `functions/.secret.local` (git-ignored).
 */
const inviteHmacKey = defineSecret("INVITE_HMAC_KEY");

const isEmulator = process.env.FUNCTIONS_EMULATOR === "true";

const callableOptions = {
  region: "asia-southeast1",
  secrets: [inviteHmacKey],
  // App Check helps against abuse (spec §11.1); disabled only in the local emulator.
  enforceAppCheck: !isEmulator,
};

let service: PairingService | undefined;
function pairing(): PairingService {
  service ??= new PairingService({
    store: new FirestorePairingStore(getFirestore()),
    hasher: new SecretHasher(inviteHmacKey.value()),
  });
  return service;
}

function requireUid(request: CallableRequest<unknown>): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "unauthenticated", { reason: "unauthenticated" });
  return uid;
}

function input(request: CallableRequest<unknown>): Record<string, unknown> {
  const data = request.data;
  if (data === null || data === undefined) return {};
  if (typeof data !== "object" || Array.isArray(data)) throw new HttpsError("invalid-argument", "invalid-input", { reason: "invalid-input" });
  return data as Record<string, unknown>;
}

function str(data: Record<string, unknown>, key: string, max = 200): string {
  const value = data[key];
  if (typeof value !== "string" || value.length > max) throw new HttpsError("invalid-argument", "invalid-input", { reason: "invalid-input" });
  return value;
}

function optionalStr(data: Record<string, unknown>, key: string, max = 200): string | undefined {
  return data[key] === undefined || data[key] === null ? undefined : str(data, key, max);
}

/** Maps domain errors to callable errors; never leaks internals or raw codes. */
async function handle<T>(work: () => Promise<T>): Promise<T> {
  try {
    return await work();
  } catch (error) {
    if (error instanceof PairingError) throw new HttpsError(error.code, error.reason, { reason: error.reason });
    if (error instanceof HttpsError) throw error;
    console.error("Unexpected pairing error", error instanceof Error ? error.name : "unknown");
    throw new HttpsError("internal", "internal", { reason: "internal" });
  }
}

const iso = (date: Date) => date.toISOString();

export const createCoupleSpace = onCall(callableOptions, (request) =>
  handle(async () => {
    const uid = requireUid(request);
    const data = input(request);
    return pairing().createCoupleSpace(uid, {
      displayName: str(data, "displayName", 60),
      relationshipStartDate: str(data, "relationshipStartDate", 10),
      timezone: str(data, "timezone", 64),
      name: str(data, "name", 60),
    });
  }),
);

export const createInvite = onCall(callableOptions, (request) =>
  handle(async () => {
    const result = await pairing().createInvite(requireUid(request));
    return { inviteId: result.inviteId, code: result.code, token: result.token, expiresAt: iso(result.expiresAt) };
  }),
);

export const cancelInvite = onCall(callableOptions, (request) =>
  handle(async () => {
    await pairing().cancelInvite(requireUid(request), str(input(request), "inviteId", 128));
    return { ok: true };
  }),
);

export const previewInvite = onCall(callableOptions, (request) =>
  handle(async () => {
    const data = input(request);
    const preview = await pairing().previewInvite(requireUid(request), {
      code: optionalStr(data, "code", 16),
      token: optionalStr(data, "token", 64),
    });
    return { ...preview, expiresAt: iso(preview.expiresAt) };
  }),
);

export const requestPair = onCall(callableOptions, (request) =>
  handle(async () => {
    const data = input(request);
    const result = await pairing().requestPair(
      requireUid(request),
      { code: optionalStr(data, "code", 16), token: optionalStr(data, "token", 64) },
      data.acknowledgeSoloArchive === true,
    );
    return { requestId: result.requestId, expiresAt: iso(result.expiresAt) };
  }),
);

export const cancelPairRequest = onCall(callableOptions, (request) =>
  handle(async () => {
    await pairing().cancelPairRequest(requireUid(request), str(input(request), "requestId", 128));
    return { ok: true };
  }),
);

export const rejectPair = onCall(callableOptions, (request) =>
  handle(async () => {
    await pairing().rejectPair(requireUid(request), str(input(request), "requestId", 128));
    return { ok: true };
  }),
);

export const approvePair = onCall(callableOptions, (request) =>
  handle(async () => pairing().approvePair(requireUid(request), str(input(request), "requestId", 128))),
);

export const unlinkCouple = onCall(callableOptions, (request) =>
  handle(async () => pairing().unlinkCouple(requireUid(request))),
);

// MARK: Interactions (Phase 4)

let interactionService: InteractionService | undefined;
function interactions(): InteractionService {
  interactionService ??= new InteractionService({
    store: new FirestoreInteractionStore(getFirestore()),
    messenger: new FcmMessenger(),
  });
  return interactionService;
}

export const sendInteraction = onCall({ region: callableOptions.region, enforceAppCheck: callableOptions.enforceAppCheck }, (request) =>
  handle(async () => {
    const data = input(request);
    return interactions().send(requireUid(request), { type: data.type, clientRequestId: data.clientRequestId });
  }),
);

// MARK: Account deletion (Phase 5, App Store requirement)

/**
 * Archives the user's space (partner keeps nothing new; archived data is unreadable by Rules),
 * deletes the profile and device tokens, then the Auth user. Retention of archived couple data
 * is an open policy decision (docs/DECISIONS.md).
 */
export const deleteAccount = onCall(callableOptions, (request) =>
  handle(async () => {
    const uid = requireUid(request);
    if (input(request).confirm !== true) throw new HttpsError("invalid-argument", "invalid-input", { reason: "invalid-input" });
    await pairing().leaveAnySpace(uid);
    const db = getFirestore();
    await db.recursiveDelete(db.doc(`users/${uid}`));
    await getAuth().deleteUser(uid);
    return { ok: true };
  }),
);

// MARK: V2 emotional features (spec §7)

let v2Service: V2Service | undefined;
function v2(): V2Service {
  v2Service ??= new V2Service({ store: new FirestoreDocStore(getFirestore()) });
  return v2Service;
}
const v2Options = { region: callableOptions.region, enforceAppCheck: callableOptions.enforceAppCheck };

export const writeLetter = onCall(v2Options, (request) =>
  handle(async () => {
    const data = input(request);
    return v2().writeLetter(requireUid(request), { body: data.body, openMode: data.openMode, openOn: data.openOn });
  }),
);
export const openLetter = onCall(v2Options, (request) =>
  handle(async () => v2().openLetter(requireUid(request), str(input(request), "letterId", 128))),
);
export const openRandomLetter = onCall(v2Options, (request) =>
  handle(async () => ({ letter: await v2().openRandomLetter(requireUid(request)) })),
);
export const deleteLetter = onCall(v2Options, (request) =>
  handle(async () => {
    await v2().deleteLetter(requireUid(request), str(input(request), "letterId", 128));
    return { ok: true };
  }),
);
export const todayQuestion = onCall(v2Options, (request) => handle(async () => v2().todayQuestion(requireUid(request))));
export const submitAnswer = onCall(v2Options, (request) =>
  handle(async () => {
    const data = input(request);
    return v2().submitAnswer(requireUid(request), { dateKey: data.dateKey, text: data.text });
  }),
);
export const checkIn = onCall(v2Options, (request) => handle(async () => v2().checkIn(requireUid(request))));
export const getStreak = onCall(v2Options, (request) => handle(async () => v2().streak(requireUid(request))));

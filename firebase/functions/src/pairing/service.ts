import { generateInviteCode, generateInviteToken, isInviteToken, normalizeInviteCode, SecretHasher } from "./codes.ts";
import { fail, PairingError } from "./errors.ts";
import type { CoupleDoc, InviteDoc, UserDoc, WithId } from "./model.ts";
import type { PairingStore, PairingTx } from "./store.ts";

export interface PairingConfig {
  /** Invite lifetime (spec §11.1 proposes 15 minutes). */
  inviteTtlMs: number;
  /** Max code/token lookups per user per window (brute-force protection). */
  lookupLimit: { windowMs: number; maxAttempts: number };
}

export const DEFAULT_PAIRING_CONFIG: PairingConfig = {
  inviteTtlMs: 15 * 60_000,
  lookupLimit: { windowMs: 10 * 60_000, maxAttempts: 10 },
};

export interface InviteSecret {
  code?: string;
  token?: string;
}

export interface CreateSpaceInput {
  displayName: string;
  relationshipStartDate: string;
  timezone: string;
  name: string;
}

export interface InvitePreview {
  inviteId: string;
  issuerDisplayName: string;
  coupleName: string;
  relationshipStartDate: string;
  expiresAt: Date;
  /** True when the requester already has a solo space that would be archived (not merged). */
  requesterHasSoloSpace: boolean;
}

interface Deps {
  store: PairingStore;
  hasher: SecretHasher;
  clock?: () => Date;
  config?: PairingConfig;
  randomCode?: () => string;
}

const MAX_NAME = 60;

/**
 * Pairing rules (spec §11). Every method takes the caller's uid from Firebase Auth —
 * never a uid supplied by the client — and validates membership itself, because the
 * Admin SDK bypasses Security Rules.
 */
export class PairingService {
  readonly #store: PairingStore;
  readonly #hasher: SecretHasher;
  readonly #now: () => Date;
  readonly #config: PairingConfig;
  readonly #randomCode: () => string;

  constructor(deps: Deps) {
    this.#store = deps.store;
    this.#hasher = deps.hasher;
    this.#now = deps.clock ?? (() => new Date());
    this.#config = deps.config ?? DEFAULT_PAIRING_CONFIG;
    this.#randomCode = deps.randomCode ?? (() => generateInviteCode());
  }

  // MARK: Couple space

  /** Creates a solo space (one member) with the shared start date. */
  async createCoupleSpace(uid: string, input: CreateSpaceInput): Promise<{ coupleId: string }> {
    const displayName = cleanName(input.displayName);
    const name = cleanName(input.name);
    if (!isValidDateString(input.relationshipStartDate)) fail("invalid-argument", "invalid-start-date");
    if (!isValidTimeZone(input.timezone)) fail("invalid-argument", "invalid-timezone");

    const coupleId = this.#store.newId();
    await this.#store.runTransaction(async (tx) => {
      const user = await tx.getUser(uid);
      const current = await currentCouple(tx, user);
      if (current && current.doc.status !== "archived") fail("failed-precondition", "already-has-space");

      const now = this.#now();
      tx.setCouple(coupleId, {
        memberIds: [uid],
        relationshipStartDate: input.relationshipStartDate,
        timezone: input.timezone,
        name,
        status: "solo",
        createdBy: uid,
        createdAt: now,
        updatedAt: now,
        archivedAt: null,
      });
      tx.mergeUser(uid, { displayName: user?.displayName || displayName, activeCoupleId: coupleId });
    });
    return { coupleId };
  }

  // MARK: Invites

  /** Issues a single-use code + QR token. Any earlier open invite of the issuer is cancelled. */
  async createInvite(uid: string): Promise<{ inviteId: string; code: string; token: string; expiresAt: Date }> {
    for (let attempt = 0; attempt < 3; attempt++) {
      const code = this.#randomCode();
      const token = generateInviteToken();
      const inviteId = this.#store.newId();
      try {
        const expiresAt = await this.#store.runTransaction(async (tx) => {
          const now = this.#now();
          const user = await tx.getUser(uid);
          const couple = await currentCouple(tx, user);
          if (!couple || couple.doc.status === "archived") return fail("failed-precondition", "no-couple");
          if (couple.doc.status === "active") return fail("failed-precondition", "already-paired");
          if (!isSoloOwnedBy(couple.doc, uid)) return fail("failed-precondition", "no-couple");

          const codeHash = this.#hasher.hash("code", code);
          const clashes = await tx.findInvitesByHash("codeHash", codeHash);
          if (clashes.some((i) => isOpen(i.doc, now))) fail("aborted", "code-collision");
          const open = await tx.findOpenInvitesByIssuer(uid);

          for (const old of open) tx.updateInvite(old.id, { status: "cancelled" });
          const expiresAt = new Date(now.getTime() + this.#config.inviteTtlMs);
          tx.setInvite(inviteId, {
            issuerId: uid,
            coupleId: couple.id,
            codeHash,
            tokenHash: this.#hasher.hash("token", token),
            status: "active",
            expiresAt,
            createdAt: now,
            consumedAt: null,
          });
          return expiresAt;
        });
        return { inviteId, code, token, expiresAt };
      } catch (error) {
        if (error instanceof PairingError && error.reason === "code-collision") continue;
        throw error;
      }
    }
    return fail("aborted", "code-collision");
  }

  /** Issuer cancels an invite (and implicitly any pending request on it). */
  async cancelInvite(uid: string, inviteId: string): Promise<void> {
    await this.#store.runTransaction(async (tx) => {
      const invite = await tx.getInvite(inviteId);
      if (!invite) return fail("not-found", "invite-not-found");
      if (invite.issuerId !== uid) return fail("permission-denied", "not-issuer");
      const pending = await tx.findPendingRequestsByInvite(inviteId);
      if (invite.status === "consumed" || invite.status === "cancelled") return;
      const now = this.#now();
      tx.updateInvite(inviteId, { status: "cancelled" });
      for (const r of pending) tx.updatePairRequest(r.id, { status: "cancelled", updatedAt: now });
    });
  }

  // MARK: Requester side

  /** Read-only preview of an invite (rate limited). */
  async previewInvite(uid: string, secret: InviteSecret): Promise<InvitePreview> {
    const lookup = this.#lookup(secret);
    await this.#consumeLookupAttempt(uid);
    return this.#store.runTransaction(async (tx) => {
      const invite = await this.#resolveInvite(tx, lookup);
      const issuer = await tx.getUser(invite.doc.issuerId);
      const couple = await tx.getCouple(invite.doc.coupleId);
      const requester = await tx.getUser(uid);
      const requesterCouple = await currentCouple(tx, requester);
      this.#assertInviteUsable(invite.doc, uid, this.#now());
      if (!couple || !isSoloOwnedBy(couple, invite.doc.issuerId)) fail("failed-precondition", "issuer-unavailable");
      const solo = this.#requesterSoloSpace(uid, requesterCouple);
      return {
        inviteId: invite.id,
        issuerDisplayName: issuer?.displayName ?? "",
        coupleName: couple.name,
        relationshipStartDate: couple.relationshipStartDate,
        expiresAt: invite.doc.expiresAt,
        requesterHasSoloSpace: solo !== null,
      };
    });
  }

  /**
   * Requester confirms they want to pair. If they already own a solo space, they must pass
   * `acknowledgeSoloArchive: true` — it is archived on approval, never silently overwritten or merged.
   * Retrying with the same invite returns the existing pending request (idempotent).
   */
  async requestPair(uid: string, secret: InviteSecret, acknowledgeSoloArchive = false): Promise<{ requestId: string; expiresAt: Date }> {
    const lookup = this.#lookup(secret);
    await this.#consumeLookupAttempt(uid);
    const requestId = this.#store.newId();
    return this.#store.runTransaction(async (tx) => {
      const now = this.#now();
      const invite = await this.#resolveInvite(tx, lookup);
      const pending = await tx.findPendingRequestsByInvite(invite.id);
      const couple = await tx.getCouple(invite.doc.coupleId);
      const requester = await tx.getUser(uid);
      const requesterCouple = await currentCouple(tx, requester);

      const mine = pending.find((r) => r.doc.requesterId === uid);
      if (mine && invite.doc.status === "requested" && now < invite.doc.expiresAt) {
        return { requestId: mine.id, expiresAt: mine.doc.expiresAt };
      }
      this.#assertInviteUsable(invite.doc, uid, now);
      if (!couple || !isSoloOwnedBy(couple, invite.doc.issuerId)) fail("failed-precondition", "issuer-unavailable");
      const solo = this.#requesterSoloSpace(uid, requesterCouple);
      if (solo && !acknowledgeSoloArchive) fail("failed-precondition", "solo-space-exists");

      tx.setPairRequest(requestId, {
        inviteId: invite.id,
        coupleId: invite.doc.coupleId,
        issuerId: invite.doc.issuerId,
        requesterId: uid,
        requesterDisplayName: requester?.displayName ?? "",
        requesterSoloCoupleId: solo,
        status: "pending",
        expiresAt: invite.doc.expiresAt,
        createdAt: now,
        updatedAt: now,
      });
      tx.updateInvite(invite.id, { status: "requested" });
      return { requestId, expiresAt: invite.doc.expiresAt };
    });
  }

  /** Requester withdraws before approval; the invite becomes usable again if not expired. */
  async cancelPairRequest(uid: string, requestId: string): Promise<void> {
    await this.#store.runTransaction(async (tx) => {
      const request = await tx.getPairRequest(requestId);
      if (!request) return fail("not-found", "request-not-found");
      if (request.requesterId !== uid) return fail("permission-denied", "not-requester");
      const invite = await tx.getInvite(request.inviteId);
      if (request.status !== "pending") return;
      const now = this.#now();
      tx.updatePairRequest(requestId, { status: "cancelled", updatedAt: now });
      if (invite?.status === "requested" && now < invite.expiresAt) tx.updateInvite(request.inviteId, { status: "active" });
    });
  }

  // MARK: Issuer side

  /** Issuer declines; the invite is cancelled so a fresh code must be generated. */
  async rejectPair(uid: string, requestId: string): Promise<void> {
    await this.#store.runTransaction(async (tx) => {
      const request = await tx.getPairRequest(requestId);
      if (!request) return fail("not-found", "request-not-found");
      if (request.issuerId !== uid) return fail("permission-denied", "not-issuer");
      if (request.status !== "pending") return;
      const now = this.#now();
      tx.updatePairRequest(requestId, { status: "rejected", updatedAt: now });
      tx.updateInvite(request.inviteId, { status: "cancelled" });
    });
  }

  /**
   * Final step: one transaction re-checks everything and writes membership consistently.
   * Safe to retry and safe under concurrent approvals (spec §11.1 step 5).
   */
  async approvePair(uid: string, requestId: string): Promise<{ coupleId: string }> {
    return this.#store.runTransaction(async (tx) => {
      const now = this.#now();
      const request = await tx.getPairRequest(requestId);
      if (!request) return fail("not-found", "request-not-found");
      if (request.issuerId !== uid) return fail("permission-denied", "not-issuer");
      const invite = await tx.getInvite(request.inviteId);
      const couple = await tx.getCouple(request.coupleId);
      const issuer = await tx.getUser(uid);
      const requester = await tx.getUser(request.requesterId);
      const requesterCouple = await currentCouple(tx, requester);

      // Idempotent retry after success.
      if (request.status === "approved") {
        if (couple?.status === "active" && couple.memberIds.includes(request.requesterId)) return { coupleId: request.coupleId };
        return fail("failed-precondition", "request-closed");
      }
      if (request.status !== "pending") return fail("failed-precondition", "request-closed");
      if (now >= request.expiresAt) return fail("failed-precondition", "request-expired");
      if (!invite || invite.status !== "requested") return fail("failed-precondition", "invite-used");
      if (!couple || !isSoloOwnedBy(couple, uid) || issuer?.activeCoupleId !== request.coupleId) {
        return fail("failed-precondition", "issuer-unavailable");
      }
      // Requester must still be free, and their solo space must be the one they acknowledged.
      const solo = requesterCouple && requesterCouple.doc.status !== "archived" ? requesterCouple : null;
      if (solo && (solo.doc.status !== "solo" || solo.id !== request.requesterSoloCoupleId)) {
        return fail("failed-precondition", "requester-unavailable");
      }

      tx.updateCouple(request.coupleId, { memberIds: [uid, request.requesterId], status: "active", updatedAt: now });
      tx.mergeUser(request.requesterId, { activeCoupleId: request.coupleId });
      if (solo) tx.updateCouple(solo.id, { status: "archived", archivedAt: now, updatedAt: now });
      tx.updateInvite(request.inviteId, { status: "consumed", consumedAt: now });
      tx.updatePairRequest(requestId, { status: "approved", updatedAt: now });
      return { coupleId: request.coupleId };
    });
  }

  // MARK: Unlink

  /**
   * Either member may leave without the other's permission (spec §11.3). The couple is archived
   * (data kept, access revoked by Rules) and both members lose `activeCoupleId`.
   */
  async unlinkCouple(uid: string): Promise<{ archivedCoupleId: string }> {
    return this.#store.runTransaction(async (tx) => {
      const user = await tx.getUser(uid);
      const couple = await currentCouple(tx, user);
      if (!couple || couple.doc.status !== "active" || !couple.doc.memberIds.includes(uid)) {
        return fail("failed-precondition", "not-paired");
      }
      const others = couple.doc.memberIds.filter((m) => m !== uid);
      const otherUsers = await Promise.all(others.map(async (m) => ({ id: m, doc: await tx.getUser(m) })));

      const now = this.#now();
      tx.updateCouple(couple.id, { status: "archived", archivedAt: now, updatedAt: now });
      tx.mergeUser(uid, { activeCoupleId: null });
      for (const other of otherUsers) {
        if (other.doc?.activeCoupleId === couple.id) tx.mergeUser(other.id, { activeCoupleId: null });
      }
      return { archivedCoupleId: couple.id };
    });
  }

  /**
   * Used by account deletion: archives whatever space the user is in (solo or active),
   * clears `activeCoupleId` for every member and cancels open invites. Returns the archived id.
   */
  async leaveAnySpace(uid: string): Promise<string | null> {
    return this.#store.runTransaction(async (tx) => {
      const user = await tx.getUser(uid);
      const couple = await currentCouple(tx, user);
      const invites = await tx.findOpenInvitesByIssuer(uid);
      if (!couple || couple.doc.status === "archived") {
        for (const i of invites) tx.updateInvite(i.id, { status: "cancelled" });
        if (user) tx.mergeUser(uid, { activeCoupleId: null });
        return null;
      }
      const others = couple.doc.memberIds.filter((m) => m !== uid);
      const otherUsers = await Promise.all(others.map(async (m) => ({ id: m, doc: await tx.getUser(m) })));
      const now = this.#now();
      tx.updateCouple(couple.id, { status: "archived", archivedAt: now, updatedAt: now });
      tx.mergeUser(uid, { activeCoupleId: null });
      for (const other of otherUsers) {
        if (other.doc?.activeCoupleId === couple.id) tx.mergeUser(other.id, { activeCoupleId: null });
      }
      for (const i of invites) tx.updateInvite(i.id, { status: "cancelled" });
      return couple.id;
    });
  }

  // MARK: Helpers

  #lookup(secret: InviteSecret): { field: "codeHash" | "tokenHash"; hash: string } {
    if (typeof secret.token === "string" && secret.token.length > 0) {
      if (!isInviteToken(secret.token)) fail("invalid-argument", "invalid-input");
      return { field: "tokenHash", hash: this.#hasher.hash("token", secret.token) };
    }
    const code = typeof secret.code === "string" ? normalizeInviteCode(secret.code) : null;
    if (!code) return fail("invalid-argument", "invalid-input");
    return { field: "codeHash", hash: this.#hasher.hash("code", code) };
  }

  /** Counted in its own transaction so failed lookups still consume an attempt. */
  async #consumeLookupAttempt(uid: string): Promise<void> {
    const { windowMs, maxAttempts } = this.#config.lookupLimit;
    const key = `pair-lookup:${uid}`;
    await this.#store.runTransaction(async (tx) => {
      const now = this.#now();
      const current = await tx.getRateLimit(key);
      const fresh = !current || now.getTime() - current.windowStart.getTime() >= windowMs;
      const next = fresh ? { windowStart: now, count: 1 } : { windowStart: current.windowStart, count: current.count + 1 };
      if (next.count > maxAttempts) fail("resource-exhausted", "rate-limited");
      tx.setRateLimit(key, next);
    });
  }

  async #resolveInvite(tx: PairingTx, lookup: { field: "codeHash" | "tokenHash"; hash: string }): Promise<WithId<InviteDoc>> {
    const matches = await tx.findInvitesByHash(lookup.field, lookup.hash);
    // Prefer an open invite if an old code ever repeats.
    const now = this.#now();
    const invite = matches.find((m) => isOpen(m.doc, now)) ?? matches[0];
    if (!invite) return fail("not-found", "invite-not-found");
    return invite;
  }

  #assertInviteUsable(invite: InviteDoc, uid: string, now: Date): void {
    if (invite.issuerId === uid) fail("failed-precondition", "self-pair");
    if (invite.status === "consumed" || invite.status === "requested") fail("failed-precondition", "invite-used");
    if (invite.status === "cancelled") fail("not-found", "invite-not-found");
    // Expiry is checked on every access; TTL cleanup is only housekeeping (spec §11.1).
    if (now >= invite.expiresAt) fail("failed-precondition", "invite-expired");
  }

  /** Returns the requester's solo space id, or throws if they are already paired. */
  #requesterSoloSpace(uid: string, couple: WithId<CoupleDoc> | null): string | null {
    if (!couple || couple.doc.status === "archived") return null;
    if (couple.doc.status === "active") return fail("failed-precondition", "already-paired");
    return isSoloOwnedBy(couple.doc, uid) ? couple.id : fail("failed-precondition", "already-paired");
  }
}

async function currentCouple(tx: PairingTx, user: UserDoc | null): Promise<WithId<CoupleDoc> | null> {
  if (!user?.activeCoupleId) return null;
  const doc = await tx.getCouple(user.activeCoupleId);
  return doc ? { id: user.activeCoupleId, doc } : null;
}

function isSoloOwnedBy(couple: CoupleDoc, uid: string): boolean {
  return couple.status === "solo" && couple.memberIds.length === 1 && couple.memberIds[0] === uid;
}

function isOpen(invite: InviteDoc, now: Date): boolean {
  return (invite.status === "active" || invite.status === "requested") && now < invite.expiresAt;
}

function cleanName(value: unknown): string {
  if (typeof value !== "string") return fail("invalid-argument", "invalid-input");
  const trimmed = value.trim();
  if (trimmed.length === 0 || trimmed.length > MAX_NAME) fail("invalid-argument", "invalid-input");
  return trimmed;
}

/** Strict YYYY-MM-DD that exists in the Gregorian calendar, year 1900–2100. */
export function isValidDateString(value: unknown): value is string {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const [y, m, d] = value.split("-").map(Number) as [number, number, number];
  if (y < 1900 || y > 2100) return false;
  const date = new Date(Date.UTC(y, m - 1, d));
  return date.getUTCFullYear() === y && date.getUTCMonth() === m - 1 && date.getUTCDate() === d;
}

export function isValidTimeZone(value: unknown): value is string {
  if (typeof value !== "string" || value.length === 0 || value.length > 64) return false;
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: value });
    return true;
  } catch {
    return false;
  }
}

// Documents touched by the pairing backend (spec §12). Dates are JS `Date` in the domain layer;
// the Firestore store converts them to/from `Timestamp`.

export type CoupleStatus = "solo" | "active" | "archived";

/** users/{uid} */
export interface UserDoc {
  displayName: string;
  /** Written only by the backend. */
  activeCoupleId: string | null;
}

/** couples/{coupleId} */
export interface CoupleDoc {
  memberIds: string[];
  /** YYYY-MM-DD, date-only (no timezone shift). */
  relationshipStartDate: string;
  /** IANA timezone shared by the couple. */
  timezone: string;
  name: string;
  status: CoupleStatus;
  createdBy: string;
  createdAt: Date;
  updatedAt: Date;
  archivedAt?: Date | null;
}

export type InviteStatus = "active" | "requested" | "consumed" | "cancelled";

/** invitations/{inviteId} — backend only. Stores hashes, never the raw code/token. */
export interface InviteDoc {
  issuerId: string;
  coupleId: string;
  codeHash: string;
  tokenHash: string;
  status: InviteStatus;
  expiresAt: Date;
  createdAt: Date;
  consumedAt?: Date | null;
}

export type PairRequestStatus = "pending" | "approved" | "rejected" | "cancelled";

/** pairRequests/{requestId} — readable by issuer and requester only. */
export interface PairRequestDoc {
  inviteId: string;
  coupleId: string;
  issuerId: string;
  requesterId: string;
  /** Minimal preview shown to the issuer before approving. */
  requesterDisplayName: string;
  /** Requester's own solo space that will be archived (not merged) on approval, if any. */
  requesterSoloCoupleId: string | null;
  status: PairRequestStatus;
  expiresAt: Date;
  createdAt: Date;
  updatedAt: Date;
}

/** rateLimits/{key} — backend only. Fixed window counter. */
export interface RateLimitDoc {
  windowStart: Date;
  count: number;
}

export interface WithId<T> {
  id: string;
  doc: T;
}

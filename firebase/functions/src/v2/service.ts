import { createHash, randomInt } from "node:crypto";
import { fail } from "../pairing/errors.ts";
import type { CoupleDoc, UserDoc } from "../pairing/model.ts";
import type { DocStore, DocTx } from "./docStore.ts";

// V2 emotional features (spec §7). Every rule that hides content is enforced here, not in the UI:
// letter bodies live in a backend-only collection until opened, and daily answers are revealed
// only after both partners answered.

export type OpenMode = "random" | "date";

export interface LetterDoc {
  authorId: string;
  recipientId: string;
  openMode: OpenMode;
  openOn: string | null;
  status: "sealed" | "opened";
  body?: string;
  createdAt: Date;
  openedAt?: Date | null;
}

export interface QuestionSession {
  questionId: number;
  answeredBy: string[];
  revealed: boolean;
  answers?: Record<string, string>;
}

/** Question bank (spec §7: memories / feelings / future). */
export const QUESTIONS: string[] = [
  "Khoảnh khắc nào khiến bạn biết mình thích người ấy?",
  "Món ăn nào làm bạn nhớ đến một buổi hẹn của hai đứa?",
  "Điều nhỏ nào người ấy làm gần đây khiến bạn vui?",
  "Nếu được đi du lịch cùng nhau tuần sau, bạn muốn đi đâu?",
  "Bài hát nào nên là bài hát của hai đứa?",
  "Bạn muốn hai đứa cùng học điều gì mới?",
  "Kỷ niệm nào bạn muốn sống lại một lần nữa?",
  "Điều gì ở người ấy làm bạn tự hào?",
  "Một ngày cuối tuần hoàn hảo của hai đứa sẽ như thế nào?",
  "Bạn muốn cảm ơn người ấy vì điều gì hôm nay?",
  "Năm năm nữa bạn mong hai đứa đang ở đâu?",
  "Thói quen dễ thương nào của người ấy bạn thích nhất?",
  "Lần gần nhất bạn cười đến đau bụng cùng người ấy là khi nào?",
  "Bạn thích được người ấy thể hiện tình cảm theo cách nào?",
  "Một điều bạn chưa từng kể với người ấy (mà vui) là gì?",
  "Bộ phim nào bạn muốn xem cùng nhau lần nữa?",
  "Điều gì khiến bạn thấy bình yên khi ở bên người ấy?",
  "Hai đứa nên có một truyền thống nhỏ nào mỗi tháng?",
  "Bạn nhớ nhất câu nói nào của người ấy?",
  "Một mục tiêu chung bạn muốn hoàn thành năm nay là gì?",
];

/** Calendar date in a timezone as YYYY-MM-DD. */
export function dateKey(date: Date, timeZone: string): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone, year: "numeric", month: "2-digit", day: "2-digit" }).format(date);
}

export function addDays(key: string, days: number): string {
  const [y, m, d] = key.split("-").map(Number) as [number, number, number];
  return new Date(Date.UTC(y, m - 1, d + days)).toISOString().slice(0, 10);
}

export function questionIdFor(coupleId: string, key: string): number {
  const h = createHash("sha256").update(`${coupleId}:${key}`).digest();
  return h.readUInt32BE(0) % QUESTIONS.length;
}

export interface StreakSummary {
  current: number;
  longest: number;
  /** Last 7 days, oldest first. */
  week: Array<{ date: string; me: boolean; partner: boolean }>;
}

/**
 * A day counts when every member checked in. The current streak may end today or yesterday, so
 * an unfinished today never "breaks" it (no guilt-inducing resets, spec §7).
 */
export function computeStreak(checkIns: Map<string, string[]>, today: string, me: string, partner: string): StreakSummary {
  const both = (key: string) => {
    const m = checkIns.get(key) ?? [];
    return m.includes(me) && m.includes(partner);
  };
  let current = 0;
  let cursor = both(today) ? today : addDays(today, -1);
  while (both(cursor)) {
    current++;
    cursor = addDays(cursor, -1);
  }
  let longest = 0;
  let run = 0;
  const keys = [...checkIns.keys()].filter(both).sort();
  let previous: string | null = null;
  for (const key of keys) {
    run = previous && addDays(previous, 1) === key ? run + 1 : 1;
    longest = Math.max(longest, run);
    previous = key;
  }
  const week = Array.from({ length: 7 }, (_, i) => {
    const date = addDays(today, i - 6);
    const m = checkIns.get(date) ?? [];
    return { date, me: m.includes(me), partner: m.includes(partner) };
  });
  return { current, longest: Math.max(longest, current), week };
}

interface Ctx {
  coupleId: string;
  couple: CoupleDoc;
  partnerId: string;
  today: string;
}

export class V2Service {
  readonly #store: DocStore;
  readonly #now: () => Date;
  readonly #random: (max: number) => number;

  constructor(deps: { store: DocStore; clock?: () => Date; random?: (max: number) => number }) {
    this.#store = deps.store;
    this.#now = deps.clock ?? (() => new Date());
    this.#random = deps.random ?? ((max) => randomInt(max));
  }

  async #context(tx: DocTx, uid: string): Promise<Ctx> {
    const user = await tx.get<UserDoc>(`users/${uid}`);
    const coupleId = user?.activeCoupleId;
    if (!coupleId) return fail("failed-precondition", "not-paired");
    const couple = await tx.get<CoupleDoc>(`couples/${coupleId}`);
    if (!couple || couple.status !== "active" || !couple.memberIds.includes(uid)) return fail("failed-precondition", "not-paired");
    const partnerId = couple.memberIds.find((m) => m !== uid)!;
    return { coupleId, couple, partnerId, today: dateKey(this.#now(), couple.timezone) };
  }

  // MARK: Love Jar

  async writeLetter(uid: string, input: { body: unknown; openMode: unknown; openOn?: unknown }): Promise<{ letterId: string }> {
    const body = typeof input.body === "string" ? input.body.trim() : "";
    if (body.length === 0 || body.length > 5000) fail("invalid-argument", "invalid-input");
    if (input.openMode !== "random" && input.openMode !== "date") fail("invalid-argument", "invalid-input");
    const openMode = input.openMode as OpenMode;
    const openOn = openMode === "date" ? input.openOn : null;
    if (openMode === "date" && (typeof openOn !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(openOn))) fail("invalid-argument", "invalid-input");
    const letterId = this.#store.newId();
    await this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      if (openMode === "date" && (openOn as string) <= ctx.today) fail("invalid-argument", "invalid-input");
      const letter: LetterDoc = { authorId: uid, recipientId: ctx.partnerId, openMode, openOn: openOn as string | null, status: "sealed", createdAt: this.#now(), openedAt: null };
      tx.set(`couples/${ctx.coupleId}/loveLetters/${letterId}`, letter);
      // Backend-only until opened: the recipient's device never downloads it early.
      tx.set(`letterBodies/${letterId}`, { coupleId: ctx.coupleId, body });
    });
    return { letterId };
  }

  async openLetter(uid: string, letterId: string): Promise<{ letterId: string; body: string }> {
    return this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      const path = `couples/${ctx.coupleId}/loveLetters/${letterId}`;
      const letter = await tx.get<LetterDoc>(path);
      if (!letter) return fail("not-found", "request-not-found");
      if (letter.recipientId !== uid) return fail("permission-denied", "not-requester");
      if (letter.status === "opened") return { letterId, body: letter.body ?? "" };
      if (letter.openMode === "date" && (letter.openOn ?? "") > ctx.today) return fail("failed-precondition", "letter-locked");
      const secret = await tx.get<{ body: string }>(`letterBodies/${letterId}`);
      tx.merge(path, { status: "opened", body: secret?.body ?? "", openedAt: this.#now() });
      return { letterId, body: secret?.body ?? "" };
    });
  }

  /** Opens a random sealed "random" letter addressed to the caller. */
  async openRandomLetter(uid: string): Promise<{ letterId: string; body: string } | null> {
    const pick = await this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      const sealed = await tx.query<LetterDoc>(`couples/${ctx.coupleId}/loveLetters`, [["recipientId", uid], ["status", "sealed"], ["openMode", "random"]]);
      return sealed.length ? sealed[this.#random(sealed.length)]!.id : null;
    });
    return pick ? this.openLetter(uid, pick) : null;
  }

  async deleteLetter(uid: string, letterId: string): Promise<void> {
    await this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      const path = `couples/${ctx.coupleId}/loveLetters/${letterId}`;
      const letter = await tx.get<LetterDoc>(path);
      if (!letter) return fail("not-found", "request-not-found");
      if (letter.authorId !== uid) return fail("permission-denied", "not-issuer");
      // Spec §7: unopened letters may be withdrawn; opened ones belong to both.
      if (letter.status !== "sealed") return fail("failed-precondition", "request-closed");
      tx.merge(path, { status: "opened", body: "", openedAt: this.#now(), withdrawn: true });
      tx.set(`letterBodies/${letterId}`, { coupleId: ctx.coupleId, body: "" });
    });
  }

  // MARK: Daily Question

  async todayQuestion(uid: string): Promise<{ dateKey: string; questionId: number; text: string; answeredByMe: boolean; answeredByPartner: boolean; revealed: boolean; answers: Record<string, string> | null }> {
    return this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      const session = await tx.get<QuestionSession>(`couples/${ctx.coupleId}/questionSessions/${ctx.today}`);
      const questionId = session?.questionId ?? questionIdFor(ctx.coupleId, ctx.today);
      return {
        dateKey: ctx.today,
        questionId,
        text: QUESTIONS[questionId]!,
        answeredByMe: session?.answeredBy.includes(uid) ?? false,
        answeredByPartner: session?.answeredBy.includes(ctx.partnerId) ?? false,
        revealed: session?.revealed ?? false,
        answers: session?.revealed ? session.answers ?? null : null,
      };
    });
  }

  /** Answers for today (or yesterday, to tolerate a late-night answer). Reveal happens server-side. */
  async submitAnswer(uid: string, input: { dateKey: unknown; text: unknown }): Promise<{ revealed: boolean }> {
    const text = typeof input.text === "string" ? input.text.trim() : "";
    if (text.length === 0 || text.length > 2000 || typeof input.dateKey !== "string") fail("invalid-argument", "invalid-input");
    const key = input.dateKey as string;
    return this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      if (key !== ctx.today && key !== addDays(ctx.today, -1)) fail("failed-precondition", "invalid-input");
      const sessionPath = `couples/${ctx.coupleId}/questionSessions/${key}`;
      const session = await tx.get<QuestionSession>(sessionPath);
      if (session?.revealed) return fail("failed-precondition", "request-closed");
      const partnerAnswer = await tx.get<{ text: string }>(`privateAnswers/${ctx.coupleId}_${key}_${ctx.partnerId}`);

      const answeredBy = [...new Set([...(session?.answeredBy ?? []), uid])];
      tx.set(`privateAnswers/${ctx.coupleId}_${key}_${uid}`, { coupleId: ctx.coupleId, dateKey: key, uid, text });
      const revealed = Boolean(partnerAnswer);
      tx.set(sessionPath, {
        questionId: session?.questionId ?? questionIdFor(ctx.coupleId, key),
        answeredBy,
        revealed,
        ...(revealed ? { answers: { [uid]: text, [ctx.partnerId]: partnerAnswer!.text } } : {}),
      });
      return { revealed };
    });
  }

  // MARK: Streak

  async checkIn(uid: string): Promise<StreakSummary> {
    return this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      const all = await tx.query<{ members: string[] }>(`couples/${ctx.coupleId}/checkIns`, []);
      const map = new Map(all.map((c) => [c.id, c.doc.members]));
      const members = [...new Set([...(map.get(ctx.today) ?? []), uid])];
      map.set(ctx.today, members);
      tx.set(`couples/${ctx.coupleId}/checkIns/${ctx.today}`, { members });
      return computeStreak(map, ctx.today, uid, ctx.partnerId);
    });
  }

  async streak(uid: string): Promise<StreakSummary> {
    return this.#store.runTransaction(async (tx) => {
      const ctx = await this.#context(tx, uid);
      const all = await tx.query<{ members: string[] }>(`couples/${ctx.coupleId}/checkIns`, []);
      return computeStreak(new Map(all.map((c) => [c.id, c.doc.members])), ctx.today, uid, ctx.partnerId);
    });
  }
}

// Generator registry + item shape. Mirrors the prototype's defGen / mkItem, with one
// change the server needs: an item is split into `display` (render params sent to
// the client) and `key` (kept server-side in responses.answer_key, never sent).
// The prototype's `check` closures become serializable keys judged by checkAnswer().

import { bOf } from "../irt.ts";
import type { Rng } from "../rng.ts";

export type Lang = "en" | "es";
/** `used`: bank items this test has had, oldest first. `seen`: those of the player's last tests
 *  (session-start), oldest first; empty for a first test. */
export interface Ctx { lang: Lang; used: Set<string>; blitz: boolean; seen?: Set<string>; gv?: number }

/** Index of the bank item to serve (`keys[i]` = item i's name in ctx.used), marked as used now.
 *  Players' report 2026-12-21: once a bank ran out the pick was plain random, so the same
 *  question came back after one or two others. Order: never seen; then not in this test, the
 *  ones seen longest ago; then the older half of this test's. One RNG draw, like r.pick. */
export function pickSeen(r: Rng, ctx: Ctx, keys: string[]): number {
  const seen = ctx.seen ?? new Set<string>();
  const age = new Map([...seen, ...ctx.used].map((k, i): [string, number] => [k, i]));
  const all = keys.map((_, i) => i);
  let pool = all.filter((i) => !age.has(keys[i]));
  if (!pool.length) {
    const rest = all.filter((i) => !ctx.used.has(keys[i]));
    pool = (rest.length ? rest : all).sort((a, b) => age.get(keys[a])! - age.get(keys[b])!);
    pool = pool.slice(0, Math.ceil(pool.length / 2));
  }
  const i = r.pick(pool);
  ctx.used.delete(keys[i]); // re-added at the end: the set's order is the order of play
  ctx.used.add(keys[i]);
  return i;
}
/** For banks picked by nearest difficulty (analogy, fallacy): extra distance for an item of an
 *  earlier test, 2 (longest ago) to 3 (latest), so a new one up to 2 levels away goes first. */
export function seenCost(ctx: Ctx, key: string): number {
  if (!ctx.seen?.has(key)) return 0;
  return 2 + [...ctx.seen].indexOf(key) / ctx.seen.size;
}

export type Key =
  | { t: "idx"; v: number; rev?: number } // option index:  v === ansIdx (rev: session.ts KEY_REV)
  | { t: "num"; v: number } // typed number:              Number(v) === ans
  | { t: "str"; v: string; strict?: boolean } // typed string: String(v) === target (strict: v === target)
  | { t: "any"; v: string[] } // anagram: any listed word
  | { t: "hit" } // tap trial: v === 'hit'
  | { t: "tol"; v: number } // timing: |v| <= tol ms
  | { t: "ge"; v: number } // measured trial (gens/kin2.ts): a number >= v (e.g. % on target)
  | { t: "le"; v: number } // measured trial: a number from 0 to v (e.g. errors, ms off the beat)
  | { t: "recall"; v: number[] }; // "Will you remember?" (gens/self2.ts): right = the guess matched the recall

export interface Item {
  gid: string;
  sec: string;
  d: number;
  a: number;
  b: number;
  c: number;
  /** number of options (0 = typed / performance item) */
  k: number;
  minMs: number;
  maxMs: number;
  /** Blitz weight */
  w: number;
  lang?: Lang;
  /** item timer starts when the client says it's ready (after a clip / sequence plays) */
  deferTimer?: boolean;
  noTimerBar?: boolean;
  /** render params for the client */
  display: Record<string, unknown>;
  /** server-only answer key */
  key: Key;
  /** server-only extra detail for tests (e.g. syllogism option forms) */
  meta?: Record<string, unknown>;
  /** why the right answer is right, in the item's language (owner, 2026-10-25): stored with
   *  the key and shown only in practice tests, after the answer (engine.ts practiceFeedback).
   *  Built from the generator's own values: never draws from the RNG, so items don't change. */
  why?: string;
}

/** EN or ES text by the player's language (for `why`). */
export const say = (lang: Lang | undefined, en: string, es: string) => (lang === "es" ? es : en);

export interface GenDef {
  id: string;
  sec: string;
  a: number;
  k: number;
  minMs?: number;
  maxMs?: number;
  w?: number;
  make(this: GenDef, d: number, r: Rng, ctx: Ctx): Item | null;
}

export const GENS: Record<string, GenDef> = {};

export function defGen(g: GenDef): GenDef {
  GENS[g.id] = g;
  return g;
}

type ItemData = Partial<Item> & { display: Record<string, unknown>; key: Key };

export function mkItem(g: GenDef, d: number, data: ItemData): Item {
  const k = data.k != null ? data.k : g.k;
  return Object.assign(
    { gid: g.id, sec: g.sec, d, a: g.a, b: bOf(d), c: k ? 1 / k : 0, k, minMs: g.minMs || 0, maxMs: g.maxMs || 60000, w: g.w || 1 },
    data,
    { k },
  );
}

/** Same judgement as the prototype item's check(v). */
export function checkAnswer(key: Key, v: unknown): boolean {
  switch (key.t) {
    case "idx": return v === key.v;
    case "num": return Number(v) === key.v;
    case "str": return key.strict ? v === key.v : String(v) === key.v;
    case "any": return key.v.includes(String(v));
    case "hit": return v === "hit";
    case "tol": return typeof v === "number" && Math.abs(v) <= key.v;
    case "ge": return typeof v === "number" && Number.isFinite(v) && v >= key.v;
    case "le": return typeof v === "number" && Number.isFinite(v) && v >= 0 && v <= key.v;
    case "recall": { const rc = recallScore(key, v); return !!rc && rc.g === rc.s; }
  }
}

/** A "Will you remember?" answer { g: guess, picks: [option per question] } against its key:
 *  g = how many the player said they'd get, s = how many they got, n = pairs. null if malformed. */
export function recallScore(key: Key, v: unknown): { g: number; s: number; n: number } | null {
  if (key.t !== "recall" || !v || typeof v !== "object") return null;
  const { g, picks } = v as { g?: unknown; picks?: unknown };
  const n = key.v.length;
  if (!Number.isInteger(g) || (g as number) < 0 || (g as number) > n) return null;
  if (!Array.isArray(picks) || picks.length !== n || !picks.every((x) => Number.isInteger(x))) return null;
  return { g: g as number, s: picks.filter((x, i) => x === key.v[i]).length, n };
}

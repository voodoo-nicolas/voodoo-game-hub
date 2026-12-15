// The permanent ★130+ genius star (owner, 2026-12-11). Ranks use only the last 3 ranked
// tests of the last 90 days, but a genius medal once earned stays: the first time a board's
// own check passes (genius + verified/ranked + IQ >= 130) it is written to iq_genius
// (supabase/migrations/20261211000000_iq_genius.sql). Boards: a section code, "VIQ", "NINE".
// Every call here swallows errors: until the migration is run the table does not exist and
// the boards / session-finish must keep working exactly as before.
// deno-lint-ignore-file no-explicit-any

import type { Db } from "./http.ts";
import { IQ } from "./irt.ts";
import { SECS } from "./engine.ts";
import { nineStanding, type ScoreRow, secStanding, viqStanding } from "./standings.ts";

export type Earned = { board: string; score: number };

/** The genius medals a player's score rows (last 90 days) show right now, as their boards show them. */
export function currentGenius(rows: ScoreRow[]): Earned[] {
  const out: Earned[] = [];
  for (const sec of SECS) {
    const v = secStanding(rows, sec, null);
    if (v && v.genius && v.ranked && IQ(v.theta) >= 130) out.push({ board: sec, score: Math.round(IQ(v.theta)) });
  }
  const viq: any = viqStanding(rows, null);
  if (viq.theta != null && viq.genius && viq.verified && IQ(viq.theta) >= 130) out.push({ board: "VIQ", score: Math.round(IQ(viq.theta)) });
  const nine: any = nineStanding(rows);
  if (nine.ok && nine.genius && IQ(nine.theta) >= 130) out.push({ board: "NINE", score: Math.round(IQ(nine.theta)) });
  return out;
}

/** Remember medals (insert new ones, keep the best score of old ones). */
export async function recordGenius(db: Db, userId: string, earned: Earned[]) {
  if (!earned.length) return;
  try {
    const have = ((await db.from("iq_genius").select("board, score").eq("user_id", userId)).data ?? []) as any[];
    const old = new Map(have.map((h) => [h.board, Number(h.score)]));
    const rows = earned.filter((e) => !old.has(e.board) || e.score > (old.get(e.board) ?? 0))
      .map((e) => ({ user_id: userId, board: e.board, score: e.score }));
    if (rows.length) await db.from("iq_genius").upsert(rows, { onConflict: "user_id,board" });
  } catch (_) { /* table not there yet */ }
}

/** Boards a player holds the medal on (empty when the table is missing). */
export async function storedGenius(db: Db, userId: string): Promise<string[]> {
  try {
    return (((await db.from("iq_genius").select("board").eq("user_id", userId)).data ?? []) as any[]).map((r) => String(r.board));
  } catch (_) { return []; }
}

/** user ids holding the medal on one board. */
export async function boardGenius(db: Db, board: string): Promise<Set<string>> {
  try {
    return new Set((((await db.from("iq_genius").select("user_id").eq("board", board)).data ?? []) as any[]).map((r) => String(r.user_id)));
  } catch (_) { return new Set(); }
}

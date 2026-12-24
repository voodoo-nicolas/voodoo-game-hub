// session-start: create an IQ test or Blitz session (spec §5).
//
// POST { mode: "iq"|"blitz", kind?: "normal"|"daily"|"duel", scope: "ALL"|<section>,
//        dur: minutes (iq: 5/15/30/60, or 0 = endless: no clock, the player ends it)
//             | seconds (blitz: 60/120/180/300),
//        ranked: bool, duel?: "<6-char code>", lang?: "en"|"es", pred?: 0..1 (SELF only),
//        skip?: ["MUS", "KIN", ...]  all-mixed only: sections left out (engine.ts cleanSkip); a client
//              that sends the field at all (even empty) knows about skipped sections,
//        gv?: generator version the game can draw (engine.ts GV; absent = 0),
//        exam?: true  not ranked, but no answers shown either (item-answer sends no fb) }
// A guest (anonymous sign-in) needs no profile-save: a bare profile is made here; never ranked.
// -> IQ:    { session_id, deadline, ..., first_item }
// -> Blitz: { session_id, deadline, ..., first_item, items }   (whole batch, no keys)
//
// Ranked eligibility (409 { error: "not_eligible", why }): needs a profile with age 13+
// ("age"; 13-15 rank on the Junior board, owner 2026-11-02); Daily Brain: one ranked attempt per UTC day ("daily_done"). Ranked IQ tests
// are unlimited (the user's decision 2026-10-03, replacing spec §2's one per scope per
// day): standings combine the last 3 unflagged sessions and rank by estimate - 2 SE,
// so retakes can't luck a score up much. Daily and Duel force their own
// scope / time / seed; duels are never ranked and allow one attempt per player.
// deno-lint-ignore-file no-explicit-any

import { type Call, HttpError, must } from "../_shared/http.ts";
import { closeStaleSessions } from "../_shared/session.ts";
import { profileNow } from "../_shared/standings.ts";
import { blitzBatch, blitzBatchSize, BLITZ_DURS, cleanSkip, FACE_GV, GV, IQ_DURS, type IqState, MIXED_POOL, newIqState, nextIqItem, publicItem, restyle, SECS, storedKey } from "../_shared/engine.ts";
import { dailySeed, randomSeed, Rng, utcDay } from "../_shared/rng.ts";
import { type ScoreRow, secStanding } from "../_shared/standings.ts";
import type { Lang } from "../_shared/gens/index.ts";

/** Instructions pause the client's clock, so the server allows 10 extra minutes
 *  (the prototype's own session deadline). */
const DEADLINE_GRACE_MS = 600_000;
/** An endless test has no clock; the server still closes it after this long. */
const ENDLESS_MS = 12 * 3600_000;
/** How many of the player's latest IQ tests are remembered to avoid repeated questions. */
const SEEN_TESTS = 10;
/** The nick of a guest's bare profile (guests are on no board, so nobody sees it). */
export const GUEST_NICK = "Guest";

export default async function handler({ body, uid, db, guest }: Call): Promise<unknown> {
  let stored = (must(await db.from("profiles").select("*").eq("id", uid).limit(1)) as any[])[0];
  // a guest fills in no form: a bare profile with no age (so never ranked, never on a board)
  if (!stored && guest) stored = must(await db.from("profiles").upsert({ id: uid, nick: GUEST_NICK, age_band: null, minor: true, country: "XX", province: null, lang: body.lang === "en" ? "en" : "es" }).select().single());
  if (!stored) throw new HttpError(412, "no_profile", "Create a profile first (profile-save).");
  // a junior whose 16th birthday month has passed becomes a 16-24 adult (row updated once)
  const profile = profileNow(stored);
  if (profile !== stored) must(await db.from("profiles").update({ age_band: profile.age_band, minor: false, adult_on: null }).eq("id", uid));

  const lang: Lang = body.lang === "en" || body.lang === "es" ? body.lang : profile.lang === "en" ? "en" : "es";
  const kind: "normal" | "daily" | "duel" = body.kind === "daily" || body.kind === "duel" ? body.kind : "normal";
  let mode: "iq" | "blitz" = body.mode === "blitz" ? "blitz" : body.mode === "iq" ? "iq" : (() => { throw new HttpError(400, "bad_mode"); })();
  let scope = String(body.scope ?? "");
  let dur = Number(body.dur);
  let ranked = body.ranked === true && !guest;
  // exam: a scored test off the boards that shows no answers on the way (the free test of a
  // guest, or of a player too young to rank). Practice (not ranked, no exam) shows them.
  const exam = body.exam === true && !ranked && kind === "normal" && body.mode === "iq";
  let seed = randomSeed();
  const state: Partial<IqState> & { duel?: string; skips?: boolean } = {};
  const todayStart = utcDay() + "T00:00:00Z";

  if (kind === "daily") {
    mode = "blitz"; scope = "ALL"; dur = 180; seed = dailySeed();
  } else if (kind === "duel") {
    const code = String(body.duel ?? "").toUpperCase();
    if (!/^[A-Z0-9]{6}$/.test(code)) throw new HttpError(400, "bad_duel_code");
    const duel = (must(await db.from("duels").select("*").eq("code", code).limit(1)) as any[])[0];
    if (!duel) throw new HttpError(404, "duel_not_found");
    const played = must(await db.from("sessions").select("id").eq("user_id", uid).eq("kind", "duel").eq("state->>duel", code).limit(1)) as any[];
    if (played.length) throw new HttpError(409, "duel_played");
    mode = "blitz"; scope = duel.scope; dur = duel.dur_s; seed = Number(duel.seed); ranked = false; state.duel = code;
  }

  if (mode === "iq") {
    if (!IQ_DURS.includes(dur) && dur !== 0) throw new HttpError(400, "bad_dur");
    if (scope !== "ALL" && !SECS.includes(scope)) throw new HttpError(400, "bad_scope");
  } else {
    if (!BLITZ_DURS.includes(dur)) throw new HttpError(400, "bad_dur");
    if (scope !== "ALL" && !MIXED_POOL.includes(scope)) throw new HttpError(400, "bad_scope"); // no SELF Blitz
  }
  const durS = mode === "iq" ? dur * 60 : dur;
  // IQ tests: added generators by gv. Blitz batches stay the prototype's (blitz-submit regenerates
  // them from the seed); only their faces' hairstyles follow gv (FACE_GV)
  const gv = Math.max(0, Math.min(GV, Math.floor(Number(body.gv) || 0)));
  if (mode === "iq" && gv) state.gv = gv;
  // Daily Brain and Duels are the same run for everyone: nothing is left out there
  if (kind === "normal" && Array.isArray(body.skip)) {
    state.skips = true;
    const skip = cleanSkip(scope, body.skip);
    if (skip.length) state.skip = skip;
  }

  if (ranked) {
    let why: string | null = null;
    if (!profile.age_band) why = "age";
    else if (kind === "daily") {
      const used = must(await db.from("sessions").select("id").eq("user_id", uid).eq("kind", "daily").eq("ranked", true).gte("started_at", todayStart).limit(1)) as any[];
      if (used.length) why = "daily_done";
    }
    if (why) throw new HttpError(409, "not_eligible", undefined, { why });
  }

  // SELF starts targeting at the mean of the player's LOG / SPA standings (prototype startRun)
  if (mode === "iq" && scope === "SELF") {
    const rows = must(await db.from("section_scores").select("sec, day, theta, se, n, hard, lang, flagged, created_at").eq("user_id", uid).in("sec", ["LOG", "SPA"])) as ScoreRow[];
    const xs = ["LOG", "SPA"].map((s) => secStanding(rows, s)).filter(Boolean);
    state.selfStart = xs.length ? xs.reduce((a, x) => a + x!.theta, 0) / xs.length : 0;
    const pred = Number(body.pred);
    state.pred = body.pred != null && pred >= 0 && pred <= 1 ? pred : null;
  }

  const now = Date.now();
  // a test left without finishing (app closed) is scored now with the answers it got
  await closeStaleSessions(db, uid, 0);
  const deadline = new Date(now + (durS ? durS * 1000 + DEADLINE_GRACE_MS : ENDLESS_MS)).toISOString();
  const base = { user_id: uid, mode, kind, scope, dur_s: durS, ranked, seed, lang, started_at: new Date(now).toISOString(), deadline };
  const meta = { mode, kind, scope, dur_s: durS, ranked, lang, ...(state.skip ? { skip: state.skip } : {}), ...(exam ? { exam: true } : {}) };

  if (mode === "blitz") {
    const batch = blitzBatch(seed, scope, lang, blitzBatchSize(durS), state.skip);
    // gv 9 packs draw the new hairstyles (cosmetic, so blitz-submit's regenerated batch still scores the same)
    if (gv >= FACE_GV) { const rr = new Rng(seed ^ 0x5eed); batch.forEach((it) => restyle(it, rr)); }
    const items = batch.map((it, i) => publicItem(it, i));
    const row = must(await db.from("sessions").insert({ ...base, state }).select("id").single()) as any;
    return { session_id: row.id, deadline, ...meta, first_item: items[0], items };
  }

  // what the last tests in this language asked, so a new test doesn't open with it again
  const last = must(await db.from("sessions").select("state").eq("user_id", uid).eq("mode", "iq").eq("lang", lang)
    .order("started_at", { ascending: false }).limit(SEEN_TESTS)) as any[];
  const seen = new Set<string>();
  for (const k of last.reverse().flatMap((s) => (s.state?.used ?? []) as string[])) { seen.delete(k); seen.add(k); }
  if (seen.size) state.seen = [...seen];

  const iqState = newIqState(seed, state);
  if (exam) (iqState as any).exam = true;
  const item = nextIqItem(scope, lang, [], iqState);
  const row = must(await db.from("sessions").insert({ ...base, state: iqState }).select("id").single()) as any;
  must(await db.from("responses").insert({
    session_id: row.id, seq: 0, sec: item.sec, gid: item.gid, d: item.d, a: item.a, b: item.b, c: item.c,
    served_at: new Date().toISOString(), answer_key: storedKey(item),
  }));
  return { session_id: row.id, deadline, ...meta, first_item: publicItem(item, 0) };
}

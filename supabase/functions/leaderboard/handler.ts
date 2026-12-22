// leaderboard: the Voodoo IQ boards (spec §3-4), computed like the prototype's boardRows.
//
// POST { board: "viq" | "nine" | "sec" | "blitz",
//        sec?: <section>                                                   (board "sec")
//        scope?: "ALL"|<section>, dur_s?: 60|120|180|300, season?: "month"|"all"  (board "blitz")
//        age?: "16-24"..., country?: "AR", province?, lang?: "en"|"es" (verbal language: viq / LIN),
//        junior?: true (the Junior board: ages 13-15 only; age / country / province filters ignored) }
// board "player" { nick } -> one player's detail card (tap a name on a board):
//    { nick, country, province, age_band, tests, answered, correct, pct, per_min, avg_s, iq, se,
//      sections: [{ sec, iq, se, n }] } over their ranked IQ tests; 404 for unknown nicks and under-13s.
//    A junior's card (and row) carries no country, province or age band: nickname and scores only.
// -> { rows: [...], provisional: [...] }, each row:
//    { nick, country, province, age_band, score, theta, se, genius, need_items, sections, correct, me }
// board "awards" { genius?: [<section>...], fixer?: bool } -> the caller's own achievement checks
//    (IQ Test achievements, owner 2026-10-28): { genius: [sections whose board row has the ★130+
//    medal, from those asked], fixer: one of their 🚩 practice reports was marked fixed
//    (supabase/checks/iq_report_fixed.sql) }. The game asks only for what it hasn't earned yet.
//
// Nothing is hidden or capped (the user's decision 2026-10-03, replacing spec §3's
// cautious rank score and 129 cap): every player with a standing is ranked by their
// estimate, score = IQ(theta). `verified` marks the ones that pass the gates (Voodoo IQ
// verification / a section's board: 15+ items, SE <= 0.45); `genius` = 130+ proven.
// Only 9-Mind needs all nine sections to compute, so it still lists the rest as
// `provisional` (k/9). Blitz: best points, then correct answers.
// Junior board (owner, 2026-11-02): 13-15 year olds (age_band "13-15", still `minor`) rank only
// there, adults only on the others; everyone can open it; the score is the same IQ (the game
// labels it "adult scale"). A junior whose adult_on has come counts as 16-24 (profileNow).
// Reads with the service role; no user ids leave the server (`me` marks the caller).
// deno-lint-ignore-file no-explicit-any

import { type Call, HttpError, must } from "../_shared/http.ts";
import { IQ } from "../_shared/irt.ts";
import { BLITZ_DURS, MIXED_POOL, SECS } from "../_shared/engine.ts";
import { isJunior, nineStanding, profileNow, type ScoreRow, secStanding, viqStanding } from "../_shared/standings.ts";
import { monthKey } from "../_shared/rng.ts";
import { closeStaleSessions, scorable } from "../_shared/session.ts";
import { boardGenius, currentGenius, recordGenius, storedGenius } from "../_shared/genius.ts";

const DAY = 864e5;
const MAX_ROWS = 100;

export default async function handler({ body, uid, db }: Call): Promise<unknown> {
  const board = String(body.board ?? "");
  if (!["viq", "nine", "sec", "blitz", "player", "awards"].includes(board)) throw new HttpError(400, "bad_board");
  if (board === "player") return await playerCard(db, String(body.nick ?? ""));
  if (board === "awards") return await myAwards(db, uid, body);
  const lang = body.lang === "en" || body.lang === "es" ? body.lang : null;
  // an endless test the player walked away from (idle 30 min) shows up on the boards
  await closeStaleSessions(db, uid, 30 * 60_000);

  // players, filtered by age band / country / province (the Junior board takes no filters)
  const junior = body.junior === true;
  let pq = db.from("profiles").select("id, nick, age_band, country, province, minor, adult_on");
  if (!junior && body.country) pq = pq.eq("country", String(body.country));
  if (!junior && body.province) pq = pq.eq("province", String(body.province));
  const players = new Map<string, any>();
  for (const stored of must(await pq) as any[]) {
    const p = profileNow(stored);
    if (junior ? !isJunior(p) : p.minor || (body.age && p.age_band !== String(body.age))) continue;
    players.set(p.id, p);
  }

  const lastOf = new Map<string, number>(); // a player's newest test on this board (for the inactivity pruning)
  const base = (id: string) => {
    const p = players.get(id);
    if (junior) return { nick: p.nick, country: null, province: null, age_band: null, junior: true, me: id === uid, _last: lastOf.get(id) ?? Date.now() };
    return { nick: p.nick, country: p.country, province: p.province, age_band: p.age_band, me: id === uid, _last: lastOf.get(id) ?? Date.now() };
  };
  // the permanent ★130+ star (iq_genius): `medal` = earned now or kept from before
  const fresh: [string, string, number][] = [];
  const rows: any[] = [];
  const provisional: any[] = [];

  if (board === "blitz") {
    const scope = String(body.scope ?? "ALL");
    const dur = Number(body.dur_s ?? 120);
    if (scope !== "ALL" && !MIXED_POOL.includes(scope)) throw new HttpError(400, "bad_scope");
    if (!BLITZ_DURS.includes(dur)) throw new HttpError(400, "bad_dur");
    const season = body.season === "all" ? "all" : monthKey();
    const best = must(await db.from("blitz_best").select("user_id, pts, correct").eq("scope", scope).eq("dur_s", dur).eq("season", season)) as any[];
    for (const b of best) if (players.has(b.user_id)) rows.push({ ...base(b.user_id), score: b.pts, correct: b.correct });
  } else {
    const sec = String(body.sec ?? "LOG");
    if (board === "sec" && !SECS.includes(sec)) throw new HttpError(400, "bad_sec");
    let q = db.from("section_scores").select("user_id, sec, day, theta, se, n, hard, lang, flagged, created_at");
    if (board === "sec") q = q.eq("sec", sec);
    const byUser = new Map<string, ScoreRow[]>();
    for (const r of must(await q) as any[]) {
      if (!players.has(r.user_id)) continue;
      if (!byUser.has(r.user_id)) byUser.set(r.user_id, []);
      byUser.get(r.user_id)!.push(r);
    }
    const key = board === "viq" ? "VIQ" : board === "nine" ? "NINE" : sec;
    const held = await boardGenius(db, key);
    const medal = (id: string, now: boolean, score: number) => {
      if (now) fresh.push([id, key, Math.round(score)]);
      return now || held.has(id);
    };
    for (const [id, list] of byUser) lastOf.set(id, Math.max(...list.map((r) => Date.parse(r.created_at))));
    for (const [id, list] of byUser) {
      if (board === "viq") {
        const v: any = viqStanding(list, lang);
        if (v.theta == null) continue;
        rows.push({ ...base(id), score: IQ(v.theta), theta: v.theta, se: v.se, verified: v.verified, genius: v.genius && v.verified && IQ(v.theta) >= 130, medal: medal(id, v.genius && v.verified && IQ(v.theta) >= 130, IQ(v.theta)) });
      } else if (board === "nine") {
        const v: any = nineStanding(list);
        if (!v.ok) {
          if (v.ranked) provisional.push({ ...base(id), score: -1, sections: v.ranked });
          continue;
        }
        rows.push({ ...base(id), score: IQ(v.theta), theta: v.theta, se: v.se, verified: true, genius: v.genius && IQ(v.theta) >= 130, medal: medal(id, v.genius && IQ(v.theta) >= 130, IQ(v.theta)) });
      } else {
        const v = secStanding(list, sec, sec === "LIN" ? lang : null);
        if (!v) continue;
        rows.push({ ...base(id), score: IQ(v.theta), theta: v.theta, se: v.se, verified: v.ranked, genius: v.genius && v.ranked && IQ(v.theta) >= 130, medal: medal(id, v.genius && v.ranked && IQ(v.theta) >= 130, IQ(v.theta)), need_items: v.needItems });
      }
    }
  }
  for (const [id, b, score] of fresh) await recordGenius(db, id, [{ board: b, score }]);
  const order = (a: any, b: any) => b.score - a.score || (b.correct ?? 0) - (a.correct ?? 0);
  rows.sort(order);
  provisional.sort(order);
  // the top 100, plus the caller if they're further down
  // (★130+ holders don't count towards the 100: they are always listed, in score order)
  const keep = (list: any[]) => {
    let n = 0;
    return list.filter((r) => r.medal || r.me || ++n <= MAX_ROWS);
  };
  return { rows: keep(prune(rows)), provisional: keep(prune(provisional)) };
}

/** Boards are permanent (owner, 2026-12-11): a player stays ranked on their last 3 tests however old.
 *  Only when a board has more than MAX_ROWS players are the inactive ones left off, longest first:
 *  those whose newest test is over 6 months old, then over 5, 4 ... 1, until at most MAX_ROWS remain
 *  (the caller's own row and ★130+ holders are never dropped or counted). Nothing is deleted: they return when they play again. */
function prune(list: any[]): any[] {
  let out = list;
  const plain = (l: any[]) => l.filter((r) => !r.medal).length; // ★130+ holders are never counted or dropped
  for (let m = 6; m >= 1 && plain(out) > MAX_ROWS; m--) {
    out = out.filter((r) => r.me || r.medal || Date.now() - r._last <= m * 30 * DAY);
  }
  for (const r of list) delete r._last;
  return out;
}

/** The detail card for one player: answers, % correct and pace from their ranked IQ tests,
 *  plus their standing per section. Minors never get a card (they aren't on the boards). */
async function playerCard(db: Call["db"], nick: string) {
  const found = must(await db.from("profiles").select("id, nick, age_band, country, province, minor, adult_on").eq("nick", nick).limit(1)) as any[];
  const p = found[0] ? profileNow(found[0]) : null;
  if (!p || (p.minor && !isJunior(p))) throw new HttpError(404, "no_player");
  const junior = isJunior(p);
  const sess = must(await db.from("sessions").select("id").eq("user_id", p.id).eq("mode", "iq").eq("ranked", true)
    .in("status", ["done", "abandoned"]).order("started_at", { ascending: false }).limit(200)) as any[];
  let answered = 0, correct = 0, ms = 0;
  const ids = sess.map((r) => r.id);
  for (let i = 0; i < ids.length; i += 50) {
    const rs = must(await db.from("responses").select("u, ms, gid, d, answer_key").in("session_id", ids.slice(i, i + 50)).not("answered_at", "is", null)) as any[];
    for (const r of rs) {
      if (!scorable(r.gid, r.answer_key, r.d, Number(r.u))) continue;
      answered++;
      if (Number(r.u) >= 1) correct++;
      ms += Number(r.ms) || 0;
    }
  }
  const scores = must(await db.from("section_scores").select("user_id, sec, day, theta, se, n, hard, lang, flagged, created_at")
    .eq("user_id", p.id)) as any[];
  const sections: any[] = [];
  for (const sec of SECS) {
    const v: any = secStanding(scores.filter((r) => r.sec === sec), sec, null);
    if (v) sections.push({ sec, iq: Math.round(IQ(v.theta)), se: v.se, n: v.n ?? null });
  }
  const v: any = viqStanding(scores, null);
  return {
    nick: p.nick, country: junior ? null : p.country, province: junior ? null : p.province, age_band: junior ? null : p.age_band,
    junior, tests: sess.length, answered, correct,
    pct: answered ? correct / answered : 0,
    per_min: ms > 0 ? correct / (ms / 60000) : 0,
    avg_s: answered ? ms / answered / 1000 : 0,
    iq: v.theta == null ? null : Math.round(IQ(v.theta)), se: v.theta == null ? null : v.se,
    sections,
    genius: await storedGenius(db, p.id),
  };
}

/** The caller's IQ Test achievement checks (board "awards"). Genius = the medal exactly as their row
 *  on that section's board shows it; Fixer = a 🚩 report of theirs carries `fixed` (set by the owner
 *  with supabase/checks/iq_report_fixed.sql when the question is fixed). Reads only their own rows. */
async function myAwards(db: Call["db"], uid: string, body: Record<string, any>) {
  const asked = Array.isArray(body.genius) ? body.genius.map(String).filter((s: string) => SECS.includes(s)) : [];
  const genius: string[] = [];
  if (asked.length) {
    const rows = must(await db.from("section_scores").select("user_id, sec, day, theta, se, n, hard, lang, flagged, created_at")
      .eq("user_id", uid)) as ScoreRow[];
    await recordGenius(db, uid, currentGenius(rows));
    const kept = await storedGenius(db, uid); // the star is permanent once earned
    for (const sec of asked) {
      const v = secStanding(rows, sec, null);
      if ((v && v.genius && v.ranked && IQ(v.theta) >= 130) || kept.includes(sec)) genius.push(sec);
    }
  }
  let fixer = false;
  if (body.fixer === true) {
    // reports exist only on practice sessions (item-report); the newest 500 are plenty
    const sess = must(await db.from("sessions").select("id").eq("user_id", uid).eq("ranked", false)
      .order("started_at", { ascending: false }).limit(500)) as any[];
    const ids = sess.map((r) => r.id);
    for (let i = 0; i < ids.length && !fixer; i += 50) {
      const hit = must(await db.from("responses").select("seq").in("session_id", ids.slice(i, i + 50))
        .not("answer_key->report->>fixed", "is", null).limit(1)) as any[];
      fixer = hit.length > 0;
    }
  }
  return { genius, fixer };
}

// The Edge Function handlers, end to end, against the in-memory FakeDb: profiles,
// ranked eligibility, the adaptive answer loop, finishing, Blitz / Daily / Duel boards.
// deno-lint-ignore-file no-explicit-any

import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import { FakeDb } from "./fake_db.ts";
import { type Call, HttpError } from "../_shared/http.ts";
import { blitzBatch, blitzBatchSize } from "../_shared/engine.ts";
import { checkAnswer, type Key } from "../_shared/gens/index.ts";
import { monthKey, utcDay } from "../_shared/rng.ts";
import profileSave from "../profile-save/handler.ts";
import sessionStart from "../session-start/handler.ts";
import itemAnswer from "../item-answer/handler.ts";
import itemReport from "../item-report/handler.ts";
import clientReport from "../client-report/handler.ts";
import sessionFinish from "../session-finish/handler.ts";
import blitzSubmit from "../blitz-submit/handler.ts";
import leaderboard from "../leaderboard/handler.ts";

const ME = "11111111-1111-4111-8111-111111111111", OTHER = "22222222-2222-4222-8222-222222222222";
const call = (h: (c: Call) => Promise<unknown>, db: FakeDb, uid: string, body: Record<string, any>) => h({ db: db as any, uid, body }) as Promise<any>;
async function code(p: Promise<unknown>): Promise<Record<string, unknown> | null> { try { await p; } catch (e) { if (e instanceof HttpError) return { code: e.code, ...e.extra }; throw e; } return null; }

const rightValue = (k: Key): unknown => k.t === "any" ? k.v[0] : k.t === "hit" ? "hit" : k.t === "tol" ? 0 : k.t === "num" ? String(k.v) : k.v;

async function newPlayer(db: FakeDb, uid = ME, birth_year = 1990) {
  return (await call(profileSave, db, uid, { nick: "Nico", birth_year, country: "AR", province: "Córdoba", lang: "es" })).profile;
}
/** The pending row, aged as if the player took `ms` to answer. */
function pending(db: FakeDb, sid: string, ms: number) {
  const row = db.tables.responses.filter((r) => r.session_id === sid && !r.answered_at).sort((a, b) => b.seq - a.seq)[0];
  row.served_at = new Date(Date.now() - ms).toISOString();
  return row;
}

Deno.test("profile-save: validates and keeps only the age band", async () => {
  const db = new FakeDb();
  assertEquals(await code(call(profileSave, db, ME, { nick: "x", birth_year: 1990 })), { code: "bad_nick" });
  const p = await newPlayer(db);
  assertEquals([p.nick, p.age_band, p.minor, p.country, p.province, p.lang], ["Nico", "35-44", false, "AR", "Córdoba", "es"]);
  assert(!("birth_year" in db.tables.profiles[0]));
  const kid = await newPlayer(db, OTHER, new Date().getUTCFullYear() - 12);
  assertEquals([kid.age_band, kid.minor, kid.adult_on], [null, true, null]);
});

Deno.test("profile-save: 13-15 = Junior band, with the day they count as 16", async () => {
  const db = new FakeDb();
  const y = new Date().getUTCFullYear();
  const teen = await newPlayer(db, OTHER, y - 14);
  assertEquals([teen.age_band, teen.minor, teen.adult_on], ["13-15", true, `${y + 2}-01-01`]);
  // with a month, the birthday month counts as not reached yet
  const m = new Date().getUTCMonth() + 1;
  const p = (await call(profileSave, db, OTHER, { nick: "Teen", birth_year: y - 16, birth_month: m })).profile;
  assertEquals([p.age_band, p.minor], ["13-15", true]);
  assertEquals(p.adult_on, new Date(Date.UTC(y, m, 1)).toISOString().slice(0, 10));
  const prev = m === 1 ? 0 : m - 1;
  if (prev) {
    const q = (await call(profileSave, db, OTHER, { nick: "Teen", birth_year: y - 16, birth_month: prev })).profile;
    assertEquals([q.age_band, q.minor, q.adult_on], ["16-24", false, null]);
  }
  const adult = await newPlayer(db, ME);
  assertEquals(adult.adult_on, null);
});

Deno.test("ranked IQ test: answer loop, finish, section_scores, retakes allowed", async () => {
  const db = new FakeDb();
  assertEquals((await code(call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 5, ranked: true })))?.code, "no_profile");
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 5, ranked: true });
  assert(st.session_id && st.first_item && !("key" in st.first_item) && st.ranked);
  assertEquals(st.first_item.d, 4);
  const sid = st.session_id;

  // wrong order and someone else's session are refused
  assertEquals((await code(call(itemAnswer, db, ME, { session_id: sid, seq: 3, value: 0, client_ms: 4000 })))?.code, "out_of_order");
  await newPlayer(db, OTHER);
  assertEquals((await code(call(itemAnswer, db, OTHER, { session_id: sid, seq: 0, value: 0, client_ms: 4000 })))?.code, "session_not_found");

  let item = st.first_item;
  const secsSeen: string[] = [];
  for (let i = 0; i < 40; i++) {
    const row = pending(db, sid, 4000);
    assertEquals(row.seq, item.seq);
    secsSeen.push(item.sec);
    const value = i % 3 === 2 ? "__wrong__" : rightValue(row.answer_key.key);
    const res = await call(itemAnswer, db, ME, { session_id: sid, seq: item.seq, value, client_ms: 4000 });
    assert(!JSON.stringify(res).includes("answer_key"));
    assert(!("fb" in res), "a ranked test never shows answers");
    item = res.next_item;
  }
  // replaying the last answer judges nothing again: it just serves the pending item once more
  const nAnswered = db.tables.responses.filter((r) => r.session_id === sid && r.answered_at).length;
  assertEquals(await call(itemAnswer, db, ME, { session_id: sid, seq: item.seq - 1, value: 0, client_ms: 4000 }), { next_item: item });
  assertEquals(db.tables.responses.filter((r) => r.session_id === sid && r.answered_at).length, nAnswered);
  assertEquals((await code(call(itemAnswer, db, ME, { session_id: sid, seq: item.seq - 2, value: 0, client_ms: 4000 })))?.code, "out_of_order");
  for (let i = 1; i < secsSeen.length; i++) assert(secsSeen[i] !== secsSeen[i - 1], "mixed scope repeated a section");

  const fin = await call(sessionFinish, db, ME, { session_id: sid, reason: "time" });
  assertEquals(fin.result.n, 40);
  assertEquals(fin.result.flagged, false);
  const rows = db.tables.section_scores.filter((r) => r.session_id === sid);
  assertEquals(rows.length, Object.keys(fin.result.secs).length);
  assertEquals(rows.reduce((t, r) => t + r.n, 0), 40);
  assert(rows.every((r) => r.user_id === ME && r.day === utcDay() && r.lang === "es"));
  // the Voodoo IQ checklist comes back with a ranked result (one session: 1 day, not verified)
  assertEquals(fin.result.viq.verified, false);
  assertEquals(fin.result.viq.checks.days, false);
  assertEquals(fin.result.viq.checks.secs.map((c: any) => c.sec), ["LOG", "SPA", "LIN"]);
  // finishing again returns the stored result and writes nothing new
  assertEquals((await call(sessionFinish, db, ME, { session_id: sid, reason: "quit" })).result.n, 40);
  assertEquals(db.tables.section_scores.length, rows.length);
  assertEquals((await code(call(itemAnswer, db, ME, { session_id: sid, seq: item.seq, value: 0, client_ms: 4000 })))?.code, "session_over");

  assert((await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 5, ranked: true })).ranked, "ranked IQ has no daily limit");
  assert((await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 5, ranked: false })).session_id, "practice stays open");
  assert((await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 5, ranked: true })).session_id, "another scope is its own attempt");
});

Deno.test("practice IQ writes no section_scores; under-13s can't rank", async () => {
  const db = new FakeDb();
  await newPlayer(db, OTHER, new Date().getUTCFullYear() - 12);
  assertEquals(await code(call(sessionStart, db, OTHER, { mode: "iq", scope: "LOG", dur: 15, ranked: true })), { code: "not_eligible", why: "age" });
  const st = await call(sessionStart, db, OTHER, { mode: "iq", scope: "LOG", dur: 15, ranked: false });
  pending(db, st.session_id, 5000);
  await call(itemAnswer, db, OTHER, { session_id: st.session_id, seq: 0, value: 1, client_ms: 5000 });
  await call(sessionFinish, db, OTHER, { session_id: st.session_id, reason: "quit" });
  assertEquals(db.tables.section_scores ?? [], []);
});

Deno.test("practice IQ: right / wrong and the key after each answer, 🚩 reports kept with the item", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 0, ranked: false });
  const sid = st.session_id;
  let item = st.first_item;
  for (let i = 0; i < 4; i++) {
    const row = pending(db, sid, 20000);
    const right = i % 2 === 0;
    const res = await call(itemAnswer, db, ME, { session_id: sid, seq: item.seq, value: right ? rightValue(row.answer_key.key) : "__wrong__", client_ms: 20000 });
    assertEquals([res.fb.seq, res.fb.u, res.fb.rapid, res.fb.timeout, res.fb.hidden], [item.seq, right ? 1 : 0, false, false, false]);
    assertEquals(res.fb.key, row.answer_key.key);
    assert(typeof res.fb.why === "string" && res.fb.why.length > 10, "practice feedback explains the answer");
    item = res.next_item;
  }
  // too fast: right answer, scored wrong, and the feedback says why
  const row = pending(db, sid, 20000);
  const fast = await call(itemAnswer, db, ME, { session_id: sid, seq: item.seq, value: rightValue(row.answer_key.key), client_ms: 0 });
  assertEquals([fast.fb.u, fast.fb.rapid], row.answer_key.minMs > 0 ? [0, true] : [1, false]);

  // 🚩: only answered items of the player's own practice session, with a known reason
  const display = { seq: [1, 2, 3] };
  assertEquals(await call(itemReport, db, ME, { session_id: sid, seq: 1, why: "two", value: "__wrong__", display }), { ok: true });
  const rep = db.tables.responses.find((r) => r.session_id === sid && r.seq === 1)!;
  assertEquals([rep.answer_key.report.why, rep.answer_key.report.value, rep.answer_key.report.display], ["two", "__wrong__", display]);
  assert(rep.answer_key.key, "the key stays next to the report");
  assertEquals((await code(call(itemReport, db, ME, { session_id: sid, seq: 1, why: "nope" })))?.code, "bad_why");
  assertEquals((await code(call(itemReport, db, ME, { session_id: sid, seq: fast.next_item.seq, why: "none" })))?.code, "no_answered_item");
  await newPlayer(db, OTHER);
  assertEquals((await code(call(itemReport, db, OTHER, { session_id: sid, seq: 1, why: "none" })))?.code, "session_not_found");
  const big = { blob: "x".repeat(200_000) };
  await call(itemReport, db, ME, { session_id: sid, seq: 2, why: "picture", display: big });
  assert(!("display" in db.tables.responses.find((r) => r.session_id === sid && r.seq === 2)!.answer_key.report), "oversized display dropped");
  // the review comes from the feedback the client kept, so finishing works as before
  assertEquals((await call(sessionFinish, db, ME, { session_id: sid, reason: "time" })).result.n, 5);

  // ranked tests: no reports
  const rk = await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 0, ranked: true });
  pending(db, rk.session_id, 20000);
  await call(itemAnswer, db, ME, { session_id: rk.session_id, seq: 0, value: 0, client_ms: 20000 });
  assertEquals((await code(call(itemReport, db, ME, { session_id: rk.session_id, seq: 0, why: "none" })))?.code, "not_practice");
});

Deno.test("item-answer: a resent answer (watchdog / lost reply) returns the same next item and judges nothing twice", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 0, ranked: true });
  const sid = st.session_id;
  const row = pending(db, sid, 20000);
  const body = { session_id: sid, seq: 0, value: rightValue(row.answer_key.key), client_ms: 20000 };
  const first = await call(itemAnswer, db, ME, body);
  assertEquals(first.next_item.seq, 1);
  const stored = db.tables.responses.find((r) => r.session_id === sid && r.seq === 1)!;
  assert(stored.answer_key.pub, "the pending item keeps its render params");
  const again = await call(itemAnswer, db, ME, body);
  assertEquals(again, { next_item: first.next_item });
  assertEquals(db.tables.responses.filter((r) => r.session_id === sid).length, 2, "no second item was made");
  assertEquals(db.tables.responses.find((r) => r.session_id === sid && r.seq === 0)!.u, 1);
  assert(!db.tables.responses.find((r) => r.session_id === sid && r.seq === 0)!.answer_key.pub, "an answered row drops pub");
  // answering the next item drops its pub too; the old seq is then out of order again
  pending(db, sid, 20000);
  await call(itemAnswer, db, ME, { session_id: sid, seq: 1, value: 0, client_ms: 20000 });
  assertEquals((await code(call(itemAnswer, db, ME, body)))?.code, "out_of_order");
  assert(!db.tables.responses.find((r) => r.session_id === sid && r.seq === 1)!.answer_key.pub);
});

Deno.test("practice Blitz returns a review (key and why) of every answered item; ranked doesn't", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "blitz", scope: "ALL", dur: 60, ranked: false });
  db.tables.sessions[0].started_at = new Date(Date.now() - 70_000).toISOString();
  const answers = blitzAnswers(db, st.session_id, 12, 1500, 2);
  answers.push({ seq: 12, skip: true, ms: 500 } as any);
  const res = await call(blitzSubmit, db, ME, { session_id: st.session_id, answers });
  assertEquals(res.review.length, 12, "skips have no review row");
  assertEquals(res.review.map((r: any) => r.u), answers.slice(0, 12).map((_, i) => i % 2 === 0 ? 1 : 0));
  assert(res.review.every((r: any, i: number) => r.seq === i && r.key && r.why));
  await call(itemReport, db, ME, { session_id: st.session_id, seq: 3, why: "none", value: "__wrong__" });
  assertEquals(db.tables.responses.find((r) => r.session_id === st.session_id && r.seq === 3)!.answer_key.report.why, "none");

  const rk = await call(sessionStart, db, ME, { mode: "blitz", scope: "ALL", dur: 60, ranked: true });
  db.tables.sessions[1].started_at = new Date(Date.now() - 70_000).toISOString();
  assert(!("review" in await call(blitzSubmit, db, ME, { session_id: rk.session_id, answers: blitzAnswers(db, rk.session_id, 5) })));
});

Deno.test("rapid correct answers and leaving the app are scored wrong and flag the session", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 15, ranked: true });
  let item = st.first_item;
  for (let i = 0; i < 6; i++) {
    const row = pending(db, st.session_id, 50);
    const fast = row.answer_key.minMs > 0;
    const value = i < 3 ? "__hidden" : rightValue(row.answer_key.key);
    item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value, client_ms: 50 })).next_item;
    const stored = db.tables.responses.find((r) => r.session_id === st.session_id && r.seq === row.seq)!;
    if (i < 3 || fast) assertEquals(stored.u, 0);
  }
  const s = db.tables.sessions.find((x) => x.id === st.session_id)!;
  assertEquals(s.flags.hidden, 3);
  const fin = await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "quit" });
  assert(fin.result.flagged);
  assert(db.tables.section_scores.every((r) => r.flagged));
});

Deno.test("past the deadline, item-answer finishes the session", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "SPA", dur: 5, ranked: false });
  db.tables.sessions[0].deadline = new Date(Date.now() - 1000).toISOString();
  const res = await call(itemAnswer, db, ME, { session_id: st.session_id, seq: 0, value: 0, client_ms: 3000 });
  assert(res.done && res.result.n === 0);
});

Deno.test("SELF: confidence required, prediction kept, scored by AUC", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "SELF", dur: 15, ranked: true, pred: 0.7 });
  assertEquals((await code(call(itemAnswer, db, ME, { session_id: st.session_id, seq: 0, value: 0, client_ms: 9000 })))?.code, "bad_conf");
  let item = st.first_item;
  for (let i = 0; i < 24; i++) {
    const row = pending(db, st.session_id, 9000);
    const right = i % 2 === 0;
    const value = right ? rightValue(row.answer_key.key) : "__wrong__";
    item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value, client_ms: 9000, conf: right ? 1 : 0.25 })).next_item;
  }
  const fin = await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "time" });
  const self = fin.result.secs.SELF;
  assertEquals(Object.keys(fin.result.secs), ["SELF"]);
  assertEquals(self.auc, 1); // always surer when right
  assertEquals(self.pred, 0.7);
  assert(self.valid);
  assertEquals(db.tables.section_scores.map((r) => r.sec), ["SELF"]);
});

Deno.test("SELF gv 8: a recall trial needs no confidence, its guess goes to state, the result reports it", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "SELF", dur: 0, ranked: false, gv: 8 });
  let item = st.first_item;
  for (let i = 0; i < 12; i++) {
    const row = pending(db, st.session_id, 9000);
    if (item.gid === "recall") {
      const v = row.answer_key.key.v as number[], m = item.display.options.length;
      // 1st trial (item 4): guessed all, missed one; 2nd (item 11): guessed 1, got only the first
      const picks = i === 3 ? v.map((x, j) => (j === 0 ? (x + 1) % m : x)) : v.map((x, j) => (j === 0 ? x : (x + 1) % m));
      const g = i === 3 ? v.length : 1;
      item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value: { g, picks }, client_ms: 9000 })).next_item;
      continue;
    }
    const right = i % 2 === 0;
    const value = right ? rightValue(row.answer_key.key) : "__wrong__";
    item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value, client_ms: 9000, conf: right ? 1 : 0.25 })).next_item;
  }
  const rc = db.tables.sessions[0].state.recall;
  assertEquals(rc.map((x: any) => [x.g, x.s]), [[rc[0].n, rc[0].n - 1], [1, 1]]);
  const fin = await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "time" });
  const self = fin.result.secs.SELF;
  assertEquals(self.n, 10); // the 2 recall trials are not confidence rows
  assertEquals(self.recallN, 2);
  assertEquals(self.auc, 1);
});

/** Answers for the first `n` items of a Blitz session, using the regenerated keys. */
function blitzAnswers(db: FakeDb, sid: string, n: number, ms = 1500, correctEvery = 1) {
  const s = db.tables.sessions.find((x) => x.id === sid)!;
  const items = blitzBatch(s.seed, s.scope, s.lang, blitzBatchSize(s.dur_s));
  return items.slice(0, n).map((it, seq) => ({ seq, value: seq % correctEvery === 0 ? rightValue(it.key) : "__wrong__", ms: Math.max(ms, it.minMs + 10) }));
}

Deno.test("ranked Blitz: batch without keys, scored on submit, personal bests", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "blitz", scope: "ALL", dur: 60, ranked: true });
  assertEquals(st.items.length, 200);
  assert(!JSON.stringify(st.items).includes('"key"'));
  db.tables.sessions[0].started_at = new Date(Date.now() - 70_000).toISOString();
  const answers = blitzAnswers(db, st.session_id, 30);
  for (const [i, a] of answers.entries()) assertEquals(a.seq, st.items[i].seq);
  const res = (await call(blitzSubmit, db, ME, { session_id: st.session_id, answers })).result;
  assertEquals([res.correct, res.wrong, res.flagged, res.best, res.monthBest], [30, 0, false, true, true]);
  assertEquals(db.tables.blitz_best.map((r) => r.season).sort(), ["all", monthKey()].sort());
  assertEquals(db.tables.responses.length, 30);
  assertEquals((await code(call(blitzSubmit, db, ME, { session_id: st.session_id, answers })))?.code, "session_over");

  // a worse run doesn't replace the best
  const st2 = await call(sessionStart, db, ME, { mode: "blitz", scope: "ALL", dur: 60, ranked: true });
  db.tables.sessions[1].started_at = new Date(Date.now() - 70_000).toISOString();
  const res2 = (await call(blitzSubmit, db, ME, { session_id: st2.session_id, answers: blitzAnswers(db, st2.session_id, 10) })).result;
  assert(!res2.best);
  assertEquals(db.tables.blitz_best.find((r) => r.season === "all")!.correct, 30);
});

Deno.test("Blitz plausibility: more answer time than the clock allows is flagged and kept off the board", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "blitz", scope: "LOG", dur: 60, ranked: true });
  db.tables.sessions[0].started_at = new Date(Date.now() - 65_000).toISOString();
  const res = (await call(blitzSubmit, db, ME, { session_id: st.session_id, answers: blitzAnswers(db, st.session_id, 40, 3000) })).result;
  assert(res.flagged && res.flags.implausible);
  assertEquals(db.tables.blitz_best ?? [], []);
  // and answers can't arrive faster than real time
  const st2 = await call(sessionStart, db, ME, { mode: "blitz", scope: "LOG", dur: 120, ranked: true });
  const res2 = (await call(blitzSubmit, db, ME, { session_id: st2.session_id, answers: blitzAnswers(db, st2.session_id, 20, 2000) })).result;
  assert(res2.flagged);
  assertEquals((await code(call(blitzSubmit, db, ME, { session_id: st.session_id, answers: [{ seq: 1, value: 1, ms: 900 }] })))?.code, "session_over");
});

Deno.test("Daily Brain: same items for everyone today, first ranked attempt only", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  await newPlayer(db, OTHER);
  const a = await call(sessionStart, db, ME, { kind: "daily", mode: "blitz", scope: "LOG", dur: 60, ranked: true, lang: "en" });
  const b = await call(sessionStart, db, OTHER, { kind: "daily", mode: "iq", ranked: true, lang: "en" });
  assertEquals([a.mode, a.scope, a.dur_s], ["blitz", "ALL", 180]);
  assertEquals(JSON.stringify(a.items), JSON.stringify(b.items));
  db.tables.sessions[0].started_at = new Date(Date.now() - 190_000).toISOString();
  const res = (await call(blitzSubmit, db, ME, { session_id: a.session_id, answers: blitzAnswers(db, a.session_id, 20) })).result;
  assertEquals(db.tables.daily, [{ user_id: ME, day: utcDay(), pts: res.pts, correct: 20 }]);
  assertEquals(await code(call(sessionStart, db, ME, { kind: "daily", mode: "blitz", ranked: true })), { code: "not_eligible", why: "daily_done" });
  assert((await call(sessionStart, db, ME, { kind: "daily", mode: "blitz", ranked: false })).session_id, "practice replay");
});

Deno.test("Duel: shared seed, never ranked, one attempt per player", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  await newPlayer(db, OTHER);
  db.tables.duels = [{ code: "ABC234", seed: 987654321, scope: "SPA", dur_s: 120, created_by: OTHER }];
  assertEquals((await code(call(sessionStart, db, ME, { kind: "duel", duel: "ZZZZZZ", mode: "blitz" })))?.code, "duel_not_found");
  const a = await call(sessionStart, db, ME, { kind: "duel", duel: "abc234", mode: "blitz", ranked: true });
  const b = await call(sessionStart, db, OTHER, { kind: "duel", duel: "ABC234", mode: "blitz" });
  assertEquals([a.ranked, a.scope, a.dur_s], [false, "SPA", 120]);
  assertEquals(JSON.stringify(a.items.map((x: any) => x.display)), JSON.stringify(b.items.map((x: any) => x.display)));
  assertEquals((await code(call(sessionStart, db, ME, { kind: "duel", duel: "ABC234", mode: "blitz" })))?.code, "duel_played");
  db.tables.sessions[0].started_at = new Date(Date.now() - 130_000).toISOString();
  await call(blitzSubmit, db, ME, { session_id: a.session_id, answers: blitzAnswers(db, a.session_id, 15, 2000, 3) });
  assertEquals(db.tables.duel_results.map((r) => [r.code, r.user_id, r.correct]), [["ABC234", ME, 5]]);
  assertEquals(db.tables.blitz_best ?? [], []);
});

Deno.test("a Blitz left without submitting is abandoned with no points", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "blitz", scope: "NAT", dur: 60, ranked: true });
  const fin = await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "quit" });
  assertEquals([fin.result.pts, db.tables.sessions[0].status], [0, "abandoned"]);
  assertEquals((await code(call(sessionStart, db, ME, { mode: "blitz", scope: "SELF", dur: 60 })))?.code, "bad_scope");
  await assertRejects(() => call(sessionStart, db, ME, { mode: "chess", scope: "ALL", dur: 5 }), HttpError);
});

Deno.test("item-answer judges with the stored key exactly like the generator's check", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  for (const scope of ["LIN", "MUS", "NAT", "KIN", "INT", "EXI"]) {
    const st = await call(sessionStart, db, ME, { mode: "iq", scope, dur: 5, ranked: false });
    const row = pending(db, st.session_id, 8000);
    const v = rightValue(row.answer_key.key);
    assert(checkAnswer(row.answer_key.key, v));
    await call(itemAnswer, db, ME, { session_id: st.session_id, seq: 0, value: v, client_ms: 8000 });
    assertEquals(db.tables.responses.find((r) => r.session_id === st.session_id && r.seq === 0)!.u, row.answer_key.maxMs < 8000 ? 0 : 1);
  }
});

Deno.test("endless IQ test: no clock, and a test left open is scored later, never lost", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 0, ranked: true });
  assertEquals(st.dur_s, 0);
  assert(Date.parse(st.deadline) - Date.now() > 11 * 3600_000, "endless sessions stay open for hours");
  // no per-question limit: a right answer after 5 minutes still counts
  const slow = pending(db, st.session_id, 300_000);
  await call(itemAnswer, db, ME, { session_id: st.session_id, seq: 0, value: rightValue(slow.answer_key.key), client_ms: 300_000 });
  assertEquals(db.tables.responses.find((r) => r.session_id === st.session_id && r.seq === 0)!.u, 1);
  let item = { seq: 1 };
  for (let i = 1; i < 30; i++) {
    const row = pending(db, st.session_id, 6000);
    item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value: rightValue(row.answer_key.key), client_ms: 6000 })).next_item;
  }
  // the app is closed without finishing; starting the next test scores the old one
  await call(sessionStart, db, ME, { mode: "iq", scope: "SPA", dur: 0, ranked: true });
  const old = db.tables.sessions.find((s) => s.id === st.session_id)!;
  assertEquals([old.status, old.result.n, old.result.reason], ["abandoned", 30, "abandoned"]);
  assertEquals(db.tables.section_scores.filter((r) => r.session_id === st.session_id).map((r) => [r.sec, r.n]), [["LOG", 30]]);
  assertEquals((await code(call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 7, ranked: true })))?.code, "bad_dur");
});

Deno.test("opening the leaderboards closes a test idle for 30 minutes, not a fresh one", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 0, ranked: true });
  const row = pending(db, st.session_id, 4000);
  await call(itemAnswer, db, ME, { session_id: st.session_id, seq: 0, value: rightValue(row.answer_key.key), client_ms: 4000 });
  await call(leaderboard, db, ME, { board: "sec", sec: "LOG" });
  assertEquals(db.tables.sessions[0].status, "live");
  for (const r of db.tables.responses) r.served_at = new Date(Date.now() - 31 * 60_000).toISOString();
  const lb = await call(leaderboard, db, ME, { board: "sec", sec: "LOG" });
  assertEquals(db.tables.sessions[0].status, "abandoned");
  assertEquals(lb.rows.map((r: any) => [r.nick, r.verified]), [["Nico", false]]); // 1 question: shown, not verified
});

Deno.test("leaderboards: section gates, Voodoo IQ verification, Blitz bests, filters, no ids", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  await newPlayer(db, OTHER);
  const rival = db.tables.profiles.find((p) => p.id === OTHER)!;
  rival.nick = "Rival";
  rival.country = "MX";
  const ago = (n: number) => new Date(Date.now() - n * 864e5);
  const row = (user: string, sec: string, theta: number, se: number, n: number, days: number) => ({
    session_id: crypto.randomUUID(), user_id: user, sec, day: ago(days).toISOString().slice(0, 10), theta, se, n,
    hard: 1, lang: "es", flagged: false, auc: null, bias: null, created_at: ago(days).toISOString(),
  });
  db.tables.section_scores = [
    // ME: LOG / SPA / LIN on two different days, tight and consistent -> verified Voodoo IQ
    row(ME, "LOG", 1.0, 0.35, 20, 1), row(ME, "SPA", 0.8, 0.35, 20, 1), row(ME, "LIN", 0.9, 0.35, 20, 3),
    // OTHER: LOG with too few items -> provisional on the LOG board
    row(OTHER, "LOG", 2.0, 0.6, 8, 2),
    // an old test still counts: boards are permanent (only pruned past 100 players)
    row(OTHER, "SPA", 2.5, 0.2, 40, 120),
  ];
  // nothing hidden: everyone with a standing is ranked by their estimate; verified marks the gates
  const log = await call(leaderboard, db, ME, { board: "sec", sec: "LOG" });
  assertEquals(log.rows.map((r: any) => [r.nick, r.me, r.verified, r.need_items]), [["Rival", false, false, 7], ["Nico", true, true, 0]]);
  assertEquals(log.rows[0].score, 100 + 15 * 2.0); // the estimate itself, not estimate - 2 SE
  assertEquals(log.provisional, []);
  assert(!JSON.stringify(log).includes(ME) && !JSON.stringify(log).includes(OTHER), "no user ids");
  assertEquals((await call(leaderboard, db, ME, { board: "sec", sec: "SPA" })).rows.map((r: any) => r.nick), ["Rival", "Nico"]);
  const viq = await call(leaderboard, db, ME, { board: "viq" });
  assertEquals(viq.rows.map((r: any) => [r.nick, r.verified]), [["Nico", true]]);
  assert(viq.rows[0].score > 100 && viq.rows[0].score < 130);
  assertEquals((await call(leaderboard, db, ME, { board: "sec", sec: "LOG", country: "MX" })).rows.map((r: any) => r.nick), ["Rival"]);
  assertEquals((await call(leaderboard, db, ME, { board: "nine" })).rows, []);
  db.tables.blitz_best = [
    { user_id: ME, scope: "ALL", dur_s: 120, season: monthKey(), pts: 12, correct: 14 },
    { user_id: OTHER, scope: "ALL", dur_s: 120, season: monthKey(), pts: 12, correct: 16 },
    { user_id: OTHER, scope: "ALL", dur_s: 120, season: "all", pts: 30, correct: 31 },
  ];
  assertEquals((await call(leaderboard, db, ME, { board: "blitz", scope: "ALL", dur_s: 120 })).rows.map((r: any) => r.nick), ["Rival", "Nico"]);
  assertEquals((await call(leaderboard, db, ME, { board: "blitz", scope: "ALL", dur_s: 120, season: "all" })).rows.map((r: any) => r.score), [30]);
  assertEquals((await code(call(leaderboard, db, ME, { board: "nope" })))?.code, "bad_board");
});

Deno.test("Junior board: 13-15 rank there only, nickname and scores only, adults at 16", async () => {
  const db = new FakeDb();
  const y = new Date().getUTCFullYear();
  const TEEN = "33333333-3333-4333-8333-333333333333", KID = "44444444-4444-4444-8444-444444444444";
  await newPlayer(db);
  await call(profileSave, db, TEEN, { nick: "Teen", birth_year: y - 14, country: "AR", province: "Córdoba" });
  await call(profileSave, db, KID, { nick: "Kid", birth_year: y - 12, country: "AR" });
  // a junior can start a ranked test; an under-13 still can't
  assert((await call(sessionStart, db, TEEN, { mode: "iq", scope: "LOG", dur: 5, ranked: true })).ranked);
  assertEquals(await code(call(sessionStart, db, KID, { mode: "iq", scope: "LOG", dur: 5, ranked: true })), { code: "not_eligible", why: "age" });

  const now = new Date().toISOString();
  const row = (user: string, theta: number) => ({
    session_id: crypto.randomUUID(), user_id: user, sec: "LOG", day: now.slice(0, 10), theta, se: 0.35, n: 20,
    hard: 1, lang: "es", flagged: false, auc: null, bias: null, created_at: now,
  });
  db.tables.section_scores = [row(ME, 1.0), row(TEEN, 1.5), row(KID, 2.0)];
  const adults = await call(leaderboard, db, ME, { board: "sec", sec: "LOG" });
  assertEquals(adults.rows.map((r: any) => r.nick), ["Nico"]);
  assertEquals((await call(leaderboard, db, ME, { board: "sec", sec: "LOG", age: "13-15" })).rows, [], "no juniors through the age filter");
  // everyone can open it (here an adult); filters are ignored; no country / province / age band
  const jr = await call(leaderboard, db, ME, { board: "sec", sec: "LOG", junior: true, country: "MX" });
  assertEquals(jr.rows.map((r: any) => [r.nick, r.country, r.province, r.age_band, r.junior, r.score]), [["Teen", null, null, null, true, 100 + 15 * 1.5]]);
  assertEquals((await call(leaderboard, db, TEEN, { board: "sec", sec: "LOG", junior: true })).rows.map((r: any) => [r.nick, r.me]), [["Teen", true]]);
  const card = await call(leaderboard, db, ME, { board: "player", nick: "Teen" });
  assertEquals([card.country, card.province, card.age_band, card.junior], [null, null, null, true]);
  assertEquals((await code(call(leaderboard, db, ME, { board: "player", nick: "Kid" })))?.code, "no_player");

  // their 16th: the adult boards, scores kept; the row is updated at their next test
  db.tables.profiles.find((p) => p.id === TEEN)!.adult_on = now.slice(0, 10);
  assertEquals((await call(leaderboard, db, ME, { board: "sec", sec: "LOG" })).rows.map((r: any) => r.nick), ["Teen", "Nico"]);
  assertEquals((await call(leaderboard, db, ME, { board: "sec", sec: "LOG", junior: true })).rows, []);
  assertEquals((await call(leaderboard, db, ME, { board: "player", nick: "Teen" })).country, "AR");
  await call(sessionStart, db, TEEN, { mode: "iq", scope: "LOG", dur: 5, ranked: true });
  const grown = db.tables.profiles.find((p) => p.id === TEEN)!;
  assertEquals([grown.age_band, grown.minor, grown.adult_on], ["16-24", false, null]);
});

Deno.test("leaderboard awards: genius medals as the section boards show them, fixed 🚩 reports, own rows only", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  await newPlayer(db, OTHER);
  const day = new Date().toISOString();
  const row = (user: string, sec: string, theta: number, se: number, hard: number) => ({
    session_id: crypto.randomUUID(), user_id: user, sec, day: day.slice(0, 10), theta, se, n: 30, hard,
    lang: "es", flagged: false, auc: null, bias: null, created_at: day,
  });
  db.tables.section_scores = [
    row(ME, "LOG", 2.4, 0.25, 4), // 136, tight, hard questions: the medal
    row(ME, "SPA", 2.4, 0.40, 4), // 136 but a wide ±: no medal
    row(ME, "LIN", 1.5, 0.25, 4), // tight but under 130
    row(OTHER, "MUS", 2.6, 0.2, 5), // someone else's medal
  ];
  const a = await call(leaderboard, db, ME, { board: "awards", genius: ["LOG", "SPA", "LIN", "MUS", "XYZ"] });
  assertEquals(a, { genius: ["LOG"], fixer: false });
  const log = await call(leaderboard, db, ME, { board: "sec", sec: "LOG" });
  assertEquals(log.rows.find((r: any) => r.me).genius, true, "same medal as the board row");
  // Fixer: only a report marked fixed, only on the caller's own practice sessions
  db.tables.sessions = [
    { id: "s-me", user_id: ME, ranked: false, started_at: day },
    { id: "s-other", user_id: OTHER, ranked: false, started_at: day },
  ];
  db.tables.responses = [
    { session_id: "s-me", seq: 0, answer_key: { report: { why: "two" } } },
    { session_id: "s-other", seq: 0, answer_key: { report: { why: "none", fixed: "2026-10-28" } } },
  ];
  assertEquals((await call(leaderboard, db, ME, { board: "awards", fixer: true })).fixer, false);
  db.tables.responses[0].answer_key.report.fixed = "2026-10-28";
  assertEquals(await call(leaderboard, db, ME, { board: "awards", fixer: true }), { genius: [], fixer: true });
  assertEquals((await call(leaderboard, db, ME, { board: "awards" })).fixer, false, "not asked, not looked up");
});

Deno.test("client-report: stores a stall report, rejects bad tags, caps one player's reports per hour", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  assertEquals(await call(clientReport, db, ME, { game: "voodoo_iq", kind: "stall", build: 40, platform: "Windows", detail: { fn: "item-answer", waited_ms: 3000 } }), { ok: true });
  const row = db.tables.client_reports[0];
  assertEquals([row.user_id, row.game, row.kind, row.build, row.platform, row.detail.fn], [ME, "voodoo_iq", "stall", 40, "Windows", "item-answer"]);
  assertEquals((await code(call(clientReport, db, ME, { game: "bad game!", kind: "stall" })))?.code, "bad_report");
  await call(clientReport, db, ME, { game: "voodoo_iq", kind: "crash", detail: { blob: "x".repeat(20_000) } });
  assertEquals(db.tables.client_reports[1].detail, { truncated: true });
  for (let i = 0; i < 40; i++) await call(clientReport, db, ME, { game: "voodoo_iq", kind: "stall" });
  assertEquals(db.tables.client_reports.length, 30, "past 30 an hour they are dropped");
  assertEquals(await call(clientReport, db, ME, { game: "voodoo_iq", kind: "stall" }), { ok: true, dropped: true });
});

Deno.test("skipped sections: never asked, not scored, answers already given left out", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 15, ranked: true, gv: 10, skip: ["MUS", "BOGUS"] });
  assertEquals(st.skip, ["MUS"]);
  let item = st.first_item;
  const seen: string[] = [];
  let skippedAt = -1, kinAnswered = 0;
  for (let i = 0; i < 40; i++) {
    seen.push(item.sec);
    const row = pending(db, st.session_id, 9000);
    if (item.sec === "KIN" && kinAnswered >= 1 && skippedAt < 0) {
      const r = await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, skip_sec: "KIN" });
      assertEquals(r.skip.sort(), ["KIN", "MUS"]);
      // a resend of the same skip gets the same question back
      const again = await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, skip_sec: "KIN" });
      assertEquals(again.next_item, r.next_item);
      skippedAt = i;
      item = r.next_item;
      continue;
    }
    if (item.sec === "KIN") kinAnswered++;
    item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value: rightValue(row.answer_key.key), client_ms: 9000 })).next_item;
  }
  assert(skippedAt > 0);
  assert(!seen.includes("MUS") && !seen.slice(skippedAt + 1).includes("KIN"));
  const { result } = await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "time" });
  assertEquals(result.skip.slice().sort(), ["KIN", "MUS"]);
  assertEquals(Object.keys(result.secs).sort(), ["EXI", "INT", "LIN", "LOG", "NAT", "SPA"]);
  assert(result.composite);
  assertEquals(db.tables.section_scores.map((r) => r.sec).sort(), ["EXI", "INT", "LIN", "LOG", "NAT", "SPA"]);
});

Deno.test("skipped sections: at least two stay, one-section tests can't skip theirs", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const all = await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 5, ranked: false, gv: 10, skip: ["LOG", "SPA", "LIN", "MUS", "NAT", "KIN", "INT"] });
  assert(!("skip" in all));
  const one = await call(sessionStart, db, ME, { mode: "iq", scope: "MUS", dur: 5, ranked: false, gv: 10, skip: ["MUS"] });
  assertEquals(one.first_item.sec, "MUS");
  assertEquals((await code(call(itemAnswer, db, ME, { session_id: one.session_id, seq: 0, skip_sec: "MUS" })))?.code, "cant_skip");
});

Deno.test("old packs: a Music / Body question sent unanswered before its time is up = section skipped", async () => {
  for (const dur of [0, 15]) {
    const db = new FakeDb();
    await newPlayer(db);
    const st = await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur, ranked: true, gv: 9 });
    let item = st.first_item;
    const gone: string[] = [];
    for (let i = 0; i < 40; i++) {
      assert(!gone.includes(item.sec));
      const row = pending(db, st.session_id, 9000);
      const skip = item.sec === "MUS" || item.sec === "KIN";
      if (skip) gone.push(item.sec);
      item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value: skip ? null : rightValue(row.answer_key.key), client_ms: skip ? 0 : 9000 })).next_item;
    }
    assertEquals(gone.sort(), ["KIN", "MUS"]);
    await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "time" });
    assertEquals(db.tables.section_scores.map((r) => r.sec).sort(), ["EXI", "INT", "LIN", "LOG", "NAT", "SPA"]);
  }
});

Deno.test("a question whose time really ran out, or one of another section, still counts as wrong", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 15, ranked: true, gv: 9 });
  let item = st.first_item;
  const secs = new Set<string>();
  for (let i = 0; i < 16; i++) {
    secs.add(item.sec);
    const row = pending(db, st.session_id, 200_000);
    const own = item.sec === "MUS" || item.sec === "KIN";
    item = (await call(itemAnswer, db, ME, { session_id: st.session_id, seq: item.seq, value: null, client_ms: own ? row.answer_key.maxMs + 5 : 0 })).next_item;
  }
  assert(secs.has("MUS") && secs.has("KIN"));
  const { result } = await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "time" });
  assertEquals([result.n, result.secs.MUS.acc, result.secs.KIN.acc], [16, 0, 0]);
});

Deno.test("a one-section test left midway is skipped, not scored; old packs keep the old rule", async () => {
  for (const [body, rows] of [[{ skip: [] }, 0], [{}, 1]] as const) {
    const db = new FakeDb();
    await newPlayer(db);
    const st = await call(sessionStart, db, ME, { mode: "iq", scope: "LOG", dur: 5, ranked: true, gv: 10, ...body });
    pending(db, st.session_id, 9000);
    await call(itemAnswer, db, ME, { session_id: st.session_id, seq: 0, value: "nope", client_ms: 9000 });
    const { result } = await call(sessionFinish, db, ME, { session_id: st.session_id, reason: "quit" });
    assertEquals(!!result.dropped, rows === 0);
    assertEquals((db.tables.section_scores ?? []).length, rows);
  }
});

Deno.test("Speed Round without two sections: same batch on both sides, no penalty for them", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "blitz", scope: "ALL", dur: 60, ranked: true, gv: 10, skip: ["MUS", "KIN"] });
  assert(st.items.length >= 60 && !st.items.some((i: any) => ["MUS", "KIN"].includes(i.sec)));
  const row = db.tables.sessions.find((s) => s.id === st.session_id)!;
  row.started_at = new Date(Date.now() - 60_000).toISOString();
  const batch = blitzBatch(Number(row.seed), "ALL", "es", blitzBatchSize(60), ["MUS", "KIN"]);
  const { result } = await call(blitzSubmit, db, ME, { session_id: st.session_id, reason: "time", answers: batch.slice(0, 5).map((it, i) => ({ seq: i, value: rightValue(it.key), ms: 9000 })) });
  assertEquals([result.correct, result.skipped, result.skip], [5, 0, ["MUS", "KIN"]]);
});

Deno.test("Speed Round: no sound on the way = those answers don't count and cost nothing", async () => {
  const db = new FakeDb();
  await newPlayer(db);
  const st = await call(sessionStart, db, ME, { mode: "blitz", scope: "ALL", dur: 60, ranked: true, gv: 10, skip: [] });
  const row = db.tables.sessions.find((x) => x.id === st.session_id)!;
  row.started_at = new Date(Date.now() - 60_000).toISOString();
  const batch = blitzBatch(Number(row.seed), "ALL", "es", blitzBatchSize(60)).slice(0, 16);
  const answers = batch.map((it, i) => it.sec === "MUS" || it.sec === "LOG" ? { seq: i, skip: true, ms: 0 } : { seq: i, value: rightValue(it.key), ms: 3000 });
  const { result } = await call(blitzSubmit, db, ME, { session_id: st.session_id, reason: "time", answers, skip: ["MUS", "LOG"] });
  assertEquals([result.skip, result.skipped, result.correct, result.flagged], [["MUS"], 2, 12, false]);
});

Deno.test("guest (anonymous sign-in): no profile form, never ranked, the exam shows no answers but gives a full result", async () => {
  const db = new FakeDb();
  const GUEST = "33333333-3333-4333-8333-333333333333";
  const g = (h: (c: Call) => Promise<unknown>, body: Record<string, any>) => h({ db: db as any, uid: GUEST, body, guest: true }) as Promise<any>;
  const st = await g(sessionStart, { mode: "iq", scope: "ALL", dur: 5, ranked: true, exam: true, lang: "en" });
  assert(st.session_id && st.first_item && st.ranked === false && st.exam === true);
  assertEquals(db.tables.profiles.filter((p: any) => p.id === GUEST).map((p: any) => [p.nick, p.age_band, p.minor]), [["Guest", null, true]]);
  let item = st.first_item;
  for (let i = 0; i < 6; i++) {
    pending(db, st.session_id, 4000);
    const r = await g(itemAnswer, { session_id: st.session_id, seq: item.seq, value: 0, client_ms: 4000 });
    assert(!("fb" in r), "an exam shows no answers");
    item = r.next_item;
  }
  const fin = await g(sessionFinish, { session_id: st.session_id, reason: "quit" });
  assert(fin.result && fin.result.exam === true && fin.result.ranked === false);
  assertEquals((db.tables.section_scores ?? []).filter((r: any) => r.user_id === GUEST).length, 0);
  // a signed-in player's practice test still gets its answers
  await newPlayer(db);
  const pr = await call(sessionStart, db, ME, { mode: "iq", scope: "ALL", dur: 5, ranked: false });
  pending(db, pr.session_id, 4000);
  const a = await call(itemAnswer, db, ME, { session_id: pr.session_id, seq: 0, value: 0, client_ms: 4000 });
  assert("fb" in a && !("exam" in pr));
});

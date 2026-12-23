// IQ Test question validator: makes thousands of every question type in both languages and checks
// that each has exactly one right answer on offer. No network, no database, writes nothing
// (except --json <file>).
//   node tools/iq_validate.mjs [--n 10000] [--only gid,gid] [--runs 6] [--json out.json]
//   deno run --allow-read --allow-env tools/iq_validate.ts [same options]
// Checks on every item: the independent check of its type (_tests/gens_checks.ts: re-derives the
// answer, key accepts it and rejects the rest); no duplicate option; no option that repeats the
// prompt; an explanation. Per type on top: sequences have no simpler rule with another answer
// (validate/rules.ts), scrambled letters accept every dictionary word (validate/dictionary.ts).
// Over all items: the right answer's place is evenly spread, and how many different questions
// exist (`pool`). --runs: whole 150-question tests, counting repeats.
// deno-lint-ignore-file no-explicit-any

import { CHECKS } from "../supabase/functions/_tests/gens_checks.ts";
import { funcFits, seqFits, simplest } from "../supabase/functions/_tests/validate/rules.ts";
import { anagramsOf, dictionaryInfo } from "../supabase/functions/_tests/validate/dictionary.ts";
import { bankProblems, WORD_CHECKS } from "../supabase/functions/_tests/validate/words.ts";
import { LOGIC_CHECKS } from "../supabase/functions/_tests/validate/logic.ts";
import { NEW10 } from "../supabase/functions/_tests/validate/new10.ts";
import { faceOf } from "../supabase/functions/_tests/validate/face.ts";
import { checkAnswer, GENS, type Item, type Lang } from "../supabase/functions/_shared/gens/index.ts";
import { BLITZ_GEN, GV, newIqState, nextIqItem, type Resp, SECS } from "../supabase/functions/_shared/engine.ts";
import { p3 } from "../supabase/functions/_shared/irt.ts";
import { Rng } from "../supabase/functions/_shared/rng.ts";

const arg = (k: string, dflt: string) => { const i = Deno.args.indexOf("--" + k); return i < 0 ? dflt : Deno.args[i + 1]; };
const N = Number(arg("n", "10000")), RUNS = Number(arg("runs", "0")), ONLY = arg("only", "").split(",").filter(Boolean);
const LANGS: Lang[] = ["en", "es"];
/** Options with a fixed natural order (yes / no, names, 1..n): their place can't be shuffled, so
 *  only a strong lean is a failure. */
const FIXED_ORDER = new Set(["fauxpas", "sudoku", "gears", "ordering", "syll", "syllquick", "necsuf", "direction", "chord", "rotquick", "rhythm", "transpose", "beat", "pitchhl", "natclass", "camo", "facemem", "highest"]);

function extra(it: Item) {
  const d = it.display as any, k = it.key as any;
  if (!it.why || it.why.trim().length < 6 || /undefined|NaN|\$\{|\[object/.test(it.why)) throw new Error("bad explanation");
  if (Array.isArray(d.options)) {
    const o = d.options.map((x: unknown) => (typeof x === "string" ? x.trim().toLowerCase() : JSON.stringify(x)));
    if (new Set(o).size !== o.length) throw new Error(`duplicate options: ${o.join(" | ")}`);
    if (k.t === "idx" && !(k.v >= 0 && k.v < o.length)) throw new Error("the right answer is not on offer");
    for (const [f, v] of Object.entries(d)) if (!["options", "seq", "facts", "tiles", "letters"].includes(f)) for (const s of Array.isArray(v) ? v : [v]) if (typeof s === "string" && o.includes(s.trim().toLowerCase())) throw new Error(`option repeats the prompt: ${s}`);
  }
  if (it.gid === "series") {
    const s = simplest(seqFits(d.seq));
    if (s.answers.length !== 1 || s.answers[0] !== k.v) throw new Error(`another rule: ${d.seq} -> key ${k.v}, simplest rule gives ${s.answers} (${s.rules})`);
  }
  if (it.gid === "letters") {
    const code = (s: string) => s.charCodeAt(0) - 64, nums = (d.seq as string[]).map(code);
    const s = simplest(seqFits(nums)), want = code(d.options[k.v]);
    const on = (d.options as string[]).map(code);
    if (!s.answers.includes(want) || s.answers.some((a) => a !== want && on.includes(a))) throw new Error(`another rule: ${d.seq} -> key ${d.options[k.v]}, simplest gives ${s.answers.map((a) => String.fromCharCode(64 + a))} (${s.rules})`);
  }
  if (it.gid === "funcmachine") {
    const s = simplest(funcFits(d.ex, d.x));
    if (s.answers.length !== 1 || s.answers[0] !== k.v) throw new Error(`another rule: ${JSON.stringify(d.ex)} x=${d.x} key ${k.v}, simplest gives ${s.answers} (${s.rules})`);
  }
  if (it.gid === "anagram") {
    const letters = (d.letters as string[]).join("");
    for (const w of anagramsOf(letters, it.lang!)) if (!checkAnswer(it.key, w)) throw new Error(`${k.v[0]}: "${w}" is a word too and scores wrong`);
  }
}

interface Row { gid: string; sec: string; lang: string; n: number; bad: number; pool: number; byTier: number[]; samples: string[]; lean: string }
function validate(gid: string, lang: Lang, n: number): Row {
  const g = GENS[gid], faces = [new Set<string>(), new Set<string>(), new Set<string>()], pos: Record<number, number[]> = {};
  const row: Row = { gid, sec: g.sec, lang, n, bad: 0, pool: 0, byTier: [], samples: [], lean: "" };
  const kinds = new Set<string>();
  for (let i = 0; i < n; i++) {
    const d = 1 + i % 10, seed = (i * 104729 + (lang === "es" ? 7 : 0) + 13) >>> 0;
    let it: Item | null = null;
    try {
      it = g.make(d, new Rng(seed), { lang, used: new Set(), blitz: false });
      if (!it) throw new Error("no item");
      (CHECKS[it.gid] ?? ((x: Item) => NEW10[x.gid](x, lang)))(it);
      extra(it);
      WORD_CHECKS[it.gid]?.(it, lang);
      LOGIC_CHECKS[it.gid]?.(it, lang);
    } catch (e) {
      row.bad++;
      const msg = (e as Error).message.split("\n")[0], kind = msg.slice(0, 24);
      if (row.samples.length < 6 && !kinds.has(kind + (it?.d ?? 0))) { kinds.add(kind + (it?.d ?? 0)); row.samples.push(`d${d} seed ${seed}: ${msg}`); }
    }
    if (!it) continue;
    faces[d <= 3 ? 0 : d <= 7 ? 1 : 2].add(faceOf(it));
    if (it.key.t === "idx") (pos[it.k] ||= Array(it.k).fill(0))[it.key.v]++;
  }
  row.byTier = faces.map((f) => f.size);
  row.pool = new Set(faces.flatMap((f) => [...f])).size;
  for (const [k, c] of Object.entries(pos)) {
    const tot = c.reduce((a, x) => a + x, 0), e = tot / c.length;
    if (tot < 200) continue;
    const chi = c.reduce((a, x) => a + (x - e) ** 2 / e, 0), df = c.length - 1;
    // Wilson-Hilferty: chi-square to a z-score; 5 = about one false alarm in 3 million
    const z = (Math.cbrt(chi / df) - (1 - 2 / (9 * df))) / Math.sqrt(2 / (9 * df));
    if (FIXED_ORDER.has(gid) ? Math.max(...c) > e * 1.6 : z > 5) { row.lean += ` k=${k}: ${c.map((x) => Math.round(100 * x / tot) + "%").join(" ")}`; row.bad++; row.samples.push(`answer place not even: ${row.lean}`); }
  }
  return row;
}

/** Whole tests of `len` questions by a simulated player: how many questions came back. */
function runs(sec: string, lang: Lang, len: number, count: number) {
  let rep = 0, seenAgain = 0;
  let last: string[] = [];
  const worst = new Map<string, number>();
  for (let s = 0; s < count; s++) {
    const st = newIqState(s * 7919 + 17, { gv: GV, seen: last }), resp: Resp[] = [], p = new Rng(s + 99), th = -1.5 + 3 * s / Math.max(1, count - 1);
    const had = new Set<string>(), before = new Set(last);
    for (let i = 0; i < len; i++) {
      const it = nextIqItem(sec, lang, resp, st), f = it.gid + "|" + faceOf(it);
      if (had.has(f)) { rep++; worst.set(it.gid, (worst.get(it.gid) ?? 0) + 1); }
      had.add(f);
      resp.push({ sec: it.sec, gid: it.gid, d: it.d, a: it.a, b: it.b, c: it.c, u: p.chance(p3(th, it.a, it.b, it.c)) ? 1 : 0, ms: 5000, conf: .5 });
    }
    seenAgain += st.used.slice(0, 30).filter((k) => before.has(k)).length;
    last = st.used;
  }
  return { sec, lang, repeats: rep / count, reopened: seenAgain / count, worst: [...worst].sort((a, b) => b[1] - a[1]).slice(0, 4).map(([g, c]) => `${g} ${(c / count).toFixed(1)}`).join(", ") };
}

const ids = Object.keys(GENS).filter((g) => !ONLY.length || ONLY.includes(g));
void BLITZ_GEN;
const rows: Row[] = [];
if (N) for (const gid of ids) for (const lang of LANGS) rows.push(validate(gid, lang, Math.ceil(N / 2)));
const runRows = RUNS ? SECS.flatMap((s) => LANGS.map((l) => runs(s, l, 150, RUNS))) : [];
let bad = 0;
if (N && ids.some((g) => GENS[g].sec === "LIN")) for (const l of LANGS) for (const p of bankProblems(l)) { bad++; console.log(`word bank ${l}: ${p}`); }
if (N) {
  console.log(`${dictionaryInfo()}\n${"type".padEnd(13)}${"sec".padEnd(6)}lang ${"items".padStart(7)} ${"failed".padStart(7)}  different (easy/medium/hard)`);
  for (const r of rows) {
    bad += r.bad ? 1 : 0;
    console.log(`${r.gid.padEnd(13)}${r.sec.padEnd(6)}${r.lang}   ${String(r.n).padStart(7)} ${String(r.bad).padStart(7)}  ${r.pool} (${r.byTier.join("/")})`);
    for (const s of r.samples) console.log("      " + s.slice(0, 260));
  }
}
for (const r of runRows) console.log(`150 questions ${r.sec.padEnd(5)}${r.lang}: ${r.repeats.toFixed(1)} repeated; next test's first bank questions already seen: ${r.reopened.toFixed(1)}  ${r.worst}`);
const out = arg("json", "");
if (out) await Deno.writeTextFile(out, JSON.stringify({ rows, runs: runRows }, null, 1));
if (N) console.log(bad ? `FAILED: ${bad} of ${rows.length} type x language rows have bad questions` : `OK: ${rows.length} type x language rows, no bad question`);
if (bad) Deno.exit(1);

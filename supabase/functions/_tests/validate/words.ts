// Independent checks of the rule-built word questions (gens/lin3.ts): each re-reads what the player
// sees, finds the rule in the tables from scratch, and confirms that only the key's option fits.
// deno-lint-ignore-file no-explicit-any
import type { Item, Lang } from "../../_shared/gens/index.ts";
import { CAUSES, CLUES, LINKS, SAYINGS, SYNONYMS } from "../../_shared/gens/lin_bank.ts";
import { IDIOMS } from "../../_shared/gens/lin_idioms.ts";
import { RELATIONS } from "../../_shared/gens/lin_rules.ts";
import { SENT } from "../../_shared/gens/lin3.ts";
import { checkAnswer } from "../../_shared/gens/index.ts";
import { isWord } from "./dictionary.ts";

const fail = (m: string): never => { throw new Error(m); };
const low = (s: string) => s.trim().toLowerCase();
/** `fits` must hold for exactly the option the key accepts. */
export function onlyOne(it: Item, fits: (o: string) => boolean) {
  const o = it.display.options as string[], yes = o.filter(fits);
  if (yes.length !== 1) fail(`${yes.length} options fit: ${yes.join(" | ") || "none"} (of ${o.join(" | ")})`);
  if (!checkAnswer(it.key, o.indexOf(yes[0]))) fail(`the key isn't the option that fits (${yes[0]})`);
}
/** The bank must not hold a row twice, or a pair that makes two answers right. */
export function bankProblems(lang: Lang): string[] {
  const bad: string[] = [];
  for (const [id, , , rows] of RELATIONS[lang]) {
    const as = new Set<string>(), bs = new Set<string>();
    for (const x of rows.split(" ")) {
      const [a, b] = x.split("!")[0].split(":");
      if (!a || !b) bad.push(`relation ${id}: "${x}"`);
      if (as.has(a) || bs.has(b)) bad.push(`relation ${id}: ${a}:${b} is there twice`);
      as.add(a); bs.add(b);
    }
    if (as.size < 7) bad.push(`relation ${id}: only ${as.size} pairs`);
  }
  const links = LINKS[lang].map((x) => x.split(": "));
  if (new Set(links.map((x) => x[0])).size !== links.length) bad.push("remote: a link twice");
  for (const [l, ps] of links) {
    if (ps.split(" ").length < 3 || new Set(ps.split(" ")).size !== ps.split(" ").length) bad.push(`remote ${l}: ${ps}`);
    if (lang === "en") for (const p of ps.split(" ")) if (p[0] !== "~" && !isWord(l + p, "en") && !isWord(p + l, "en")) bad.push(`remote: ${l} + ${p} isn't a word`);
  }
  const words = new Map<string, string>();
  for (const x of SYNONYMS[lang]) {
    const w = x.split("|");
    if (w.length !== 4 || new Set(w).size !== 4) bad.push(`synonym row "${x}"`);
    for (const y of w.slice(0, 3)) { const f = words.get(y); if (f && f !== w[3]) bad.push(`synonym "${y}" is in two fields: ${f}, ${w[3]}`); words.set(y, w[3]); }
  }
  for (const x of CAUSES[lang]) if (x.split("|").length !== 3) bad.push(`cause row "${x}"`);
  const seen = new Set<string>();
  for (const x of SAYINGS[lang]) {
    const [tag, s, m, ...rest] = x.split("|");
    if (!tag || !m || rest.length || s.split(" / ").length !== 2) bad.push(`saying row "${x}"`);
    for (const k of [s.split(" / ")[0], m]) { if (seen.has(k)) bad.push(`saying twice: ${k}`); seen.add(k); }
  }
  for (const x of IDIOMS[lang]) {
    const [tag, s, m, ...rest] = x.split("|");
    if (!tag || !m || rest.length) bad.push(`idiom row "${x}"`);
    for (const k of [s, m]) { if (seen.has(k)) bad.push(`idiom twice: ${k}`); seen.add(k); }
  }
  const ends = SAYINGS[lang].map((x) => x.split("|")[1].split(" / ")[1]);
  ends.forEach((e, i) => { if (ends.indexOf(e) !== i) bad.push(`two sayings end the same: ${e}`); });
  for (const x of CLUES[lang]) if (x.split(": ")[1].split(" = ")[0].split(", ").length !== 6) bad.push(`clues row "${x}"`);
  return bad;
}

type Check = (it: Item, lang: Lang) => void;
const INFER_OK: Record<string, (it: Item, lang: Lang) => void> = {
  every(it, l) { const m = it.meta as any, t = (h: string) => { const [a, b] = h.split(":").map(Number); return a * 60 + b; };
    onlyOne(it, (o) => { const h = o.match(/(\d+:\d\d)/)![1]; return !/now|Ahora/.test(o) && ((t(h) - m.t + 1440) % 1440) % m.n === 0; }); void l; },
  days(it, l) { const D = l === "en" ? "Monday Tuesday Wednesday Thursday Friday Saturday Sunday".split(" ") : "lunes martes miércoles jueves viernes sábado domingo".split(" ");
    const p = it.display.passage as string, a = D.findIndex((x) => p.includes(` ${x}.`)), n = Number(p.match(/\d+/)![0]); onlyOne(it, (o) => o.includes(` ${D[(a + n) % 7]}.`)); },
  more(it) { const p = it.display.passage as string, [x, k] = p.match(/\d+/g)!.map(Number), B = p.split(". ")[1].split(" ")[0];
    onlyOne(it, (o) => { const v = Number(o.match(/\d+/)?.[0]); return o.startsWith(B) ? v === x + k : v === 2 * x + k; }); },
  late(it) { const p = it.display.passage as string, t = p.match(/\d+:\d\d/g)!.map((h) => { const [a, b] = h.split(":").map(Number); return a * 60 + b; }), w = Number(p.match(/(\d+) (?:minutes|minutos)/)![1]);
    const open = t[1] + w; onlyOne(it, (o) => /late|tarde/.test(o) ? open > t[0] : /early|antes de hora/.test(o) ? open < t[0] : /on time|a horario/.test(o) ? open === t[0] : t[1] > t[0]); },
  order(it) { // every order of the four people that fits the text; the answer holds in all of them
    const m = it.meta as any, N = m.N as string[], read = (s: string) => { const f = N.filter((n) => s.includes(n)).sort((a, b) => s.indexOf(a) - s.indexOf(b)); return f as [string, string]; };
    const facts = (it.display.passage as string).split(". ").map(read), perm = (xs: string[]): string[][] => xs.length < 2 ? [xs] : xs.flatMap((x, i) => perm([...xs.slice(0, i), ...xs.slice(i + 1)]).map((r) => [x, ...r]));
    const ok = perm(N).filter((q) => facts.every(([a, b]) => q.indexOf(a) < q.indexOf(b)));
    onlyOne(it, (o) => { const [a, b] = read(o); return ok.every((q) => q.indexOf(a) < q.indexOf(b)); }); },
  both(it) { const { tot, b, c } = it.meta as any, lo = Math.max(0, b + c - tot), hi = Math.min(b, c);
    onlyOne(it, (o) => { const n = Number(o.match(/\d+/)?.[0]); return /At least|Al menos/.test(o) ? lo >= n : /Exactly|Exactamente/.test(o) ? lo === n && hi === n : hi === 0; }); },
  pigeon(it) { const { n, k } = it.meta as any; if (!(k > n)) fail("no two need to share"); },
};
export const WORD_CHECKS: Record<string, Check> = {
  analogy(it, lang) {
    const m = it.meta as any, d = it.display as any;
    if (!m?.rel) return; // the hand-written ones: gens_checks.ts
    const T = new Map(RELATIONS[lang].find((r) => r[0] === m.rel)![3].split(" ").map((x) => { const [p, no] = x.split("!"), [a, b] = p.split(":").map((s) => s.replaceAll("_", " ")); return [a, { b, no: (no ?? "").split(",") }]; }));
    if (T.get(d.a)?.b !== d.b) fail(`${d.a}:${d.b} isn't in relation ${m.rel}`);
    // no other relation joins a:b AND gives c another offered partner
    for (const r of RELATIONS[lang]) { const U = new Map(r[3].split(" ").map((x) => x.split("!")[0].split(":").map((s) => s.replaceAll("_", " ")) as [string, string])); if (r[0] !== m.rel && U.get(d.a) === d.b && U.has(d.c)) onlyOne(it, (o) => o === U.get(d.c)); }
    if ((d.options as string[]).some((o) => T.get(d.c)!.no.includes(o))) fail(`too close: ${d.c} and ${d.options}`);
    if ([d.a, d.b, d.c].some((x) => d.options.includes(x))) fail("option repeats the prompt");
    onlyOne(it, (o) => o === T.get(d.c)!.b);
  },
  remote(it, lang) {
    if (!(it.meta as any).ruled) return;
    const L = new Map(LINKS[lang].map((x) => { const [l, p] = x.split(": "); return [l, p.replaceAll("~", "").split(" ")]; }));
    const w = it.display.words as string[];
    // how many of the three an option goes with: in the table, or (English) as a dictionary word
    const hits = (o: string) => w.filter((x) => L.get(o)?.includes(x) || (lang === "en" && (isWord(o + x, "en") || isWord(x + o, "en")))).length;
    onlyOne(it, (o) => hits(o) === 3);
  },
  synonym(it, lang) {
    if (!(it.meta as any).ruled) return;
    const { word, kind } = it.display as any, rows = SYNONYMS[lang].map((x) => x.split("|")).filter((x) => x.slice(0, 3).includes(word));
    onlyOne(it, (o) => rows.some((x) => (kind === "same" ? (x[0] === word && x[1] === o) || (x[1] === word && x[0] === o) : x[2] === o && x[2] !== word)));
    const f = new Set(rows.map((x) => x[3]));
    if (SYNONYMS[lang].map((x) => x.split("|")).some((x) => f.has(x[3]) && !rows.includes(x) && x.slice(0, 3).some((y) => (it.display.options as string[]).includes(y) && !rows.some((q) => q.includes(y))))) fail("a wrong option is from the same field");
  },
  cloze(it, lang) {
    if (!(it.meta as any).ruled) return;
    const s = (it.display as any).sentence as string, B = CAUSES[lang].map((x) => x.split("|"));
    const has = (x: string) => ` ${low(s)}`.replace(/[.,]/g, "").includes(` ${low(x)}`), row = B.find((x) => has(x[0]) && (has(x[1]) || has(x[2])))!;
    const first = low(s).indexOf(low(row[0])) < low(s).indexOf(low(has(row[1]) ? row[1] : row[2])), front = s.startsWith("___"), cause = has(row[1]);
    const EN: Record<string, boolean> = { "so": first && !front && cause, "because": (front && cause) || (!front && !first && cause), "but": first && !front && !cause, "although": front && !cause, "so that": false, "or else": false };
    const ES: Record<string, boolean> = { "así que": first && !front && cause, "porque": !front && !first && cause, "como": front && cause, "pero": first && !front && !cause, "aunque": front && !cause, "para que": false, "o si no": false };
    onlyOne(it, (o) => { const v = (lang === "en" ? EN : ES)[low(o)]; if (v === undefined) fail(`unknown connector ${o}`); return v; });
  },
  proverb(it, lang) {
    if (!(it.meta as any).ruled) return;
    const T = [...SAYINGS[lang], ...IDIOMS[lang]].map((x) => x.split("|"));
    const row = T.filter((x) => low(x[1].replace(" / ", " ")) === low((it.display as any).saying));
    if (row.length !== 1) fail("saying not found once");
    const tagOf = (m: string) => T.find((x) => x[2] === m)?.[0];
    onlyOne(it, (o) => tagOf(o) === row[0][0]);
  },
  inference(it, lang) {
    const m = it.meta as any;
    if (m.ruled) INFER_OK[m.kind]?.(it, lang);
  },
  unscramble(it, lang) { // every order of the tiles that is the subject, then the other parts whole, reads as the same sentence
    const { who, verb, obj, times } = (it.meta as any).parts, S = SENT[lang], tiles = it.display.tiles as string[], last = times[times.length - 1];
    if (!S.who.includes(who) || !S.does.some((x) => x[0] === verb && (x[1] === obj || x[2] === obj))) fail("unknown parts");
    const chunks = [verb, obj, ...times.slice(0, -1)], perm = (xs: string[]): string[][] => xs.length < 2 ? [xs] : xs.flatMap((x, i) => perm([...xs.slice(0, i), ...xs.slice(i + 1)]).map((r) => [x, ...r]));
    const key = (it.key as any).v as string[];
    for (const p of perm(chunks)) if (p.indexOf(verb) < p.indexOf(obj)) { const s = [who, ...p, last].join(" ") + "."; if (!key.includes(s)) fail(`also right: ${s}`); }
    for (const k of key) if (k.split(" ").sort().join() !== tiles.slice().sort().join()) fail(`the tiles don't make "${k}"`);
    // swapping two little words may not give another sentence (e.g. "on"/"after")
    const lc = tiles.map(low); if (new Set(lc).size !== lc.length && new Set(tiles).size === tiles.length) fail(`twin tiles ${tiles}`);
  },
  sayend(it, lang) {
    const text = (it.display as any).text as string, cut = (s: string) => low(s).replace(/^… | …$/g, "");
    if (!text.includes("…")) { const T = IDIOMS[lang].map((x) => x.split("|")), tag = (o: string) => T.find((x) => low(x[1]) === low(o))![0], own = T.filter((x) => x[2] === text); onlyOne(it, (o) => own.some((x) => x[0] === tag(o))); return; }
    if (text.startsWith("…")) { const S = SAYINGS[lang].map((x) => x.split("|")[1].split(" / ")); onlyOne(it, (o) => S.some(([a, b]) => low(a) === cut(o) && low(b) === cut(text))); return; }
    const t = low((it.display as any).text).replace(/ …$/, ""); const m = new Map(SAYINGS[lang].map((x) => { const [a, b] = x.split("|")[1].split(" / "); return [low(a), b]; })); onlyOne(it, (o) => o === m.get(t)); },
  clues(it, lang) {
    const w = (it.display as any).text.split(" · ").map(low), T = new Map(CLUES[lang].map((x) => { const [t, c] = x.split(": "); return [low(t), c.split(" = ")[0].split(", ").map(low)]; }));
    onlyOne(it, (o) => w.every((c: string) => T.get(low(o))!.includes(c)));
    if ((it.display.options as string[]).filter((o) => w.some((c: string) => T.get(low(o))!.includes(c))).length !== 1) fail("a clue fits two options");
  },
};

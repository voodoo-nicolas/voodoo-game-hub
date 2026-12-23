// Independent checks of the 2026-12-22 question types: each is solved again from what the player
// sees (EN and ES text), by counting, walking, trying every world or looking the facts up.
// deno-lint-ignore-file no-explicit-any
import type { Item, Lang } from "../../_shared/gens/index.ts";
import { checkAnswer } from "../../_shared/gens/index.ts";
import { ANIMALS, DAYS, FACTS, FEAT, GIFTS, HOBBIES, IFS, LADDERS, LIKES, LIMITS, NEAR_DAYS } from "../../_shared/gens/new10.ts";
import { asRe } from "./logic.ts";
import { onlyOne, WORD_CHECKS } from "./words.ts";

const fail = (m: string): never => { throw new Error(m); };
const one = <T>(xs: T[], what: string): T => (xs.length === 1 ? xs[0] : fail(`${xs.length} ${what}`));
const low = (s: string) => s.toLowerCase();
export const NEW10: Record<string, (it: Item, l: Lang) => void> = {
  setcount(it, l) {
    const { text, q } = it.display as any, [tot, a, b, z] = (text.match(/\d+/g) as string[]).map(Number), gives = /neither|ninguno/.test(text) ? "none" : "both";
    if (!HOBBIES[l].some(([x, y]) => text.includes(x) && text.includes(y))) fail("unknown groups");
    // every split of the group that fits the text
    const fits: number[][] = [];
    for (let both = 0; both <= Math.min(a, b); both++) { const none = tot - a - b + both; if (none >= 0 && (gives === "both" ? both === z : none === z)) fits.push([a - both, b - both, both, none]); }
    const [oa, ob, both, none] = one(fits, "splits fit");
    const want = /neither|ninguno/.test(q) ? none : /at least one|al menos uno/.test(q) ? oa + ob + both : /exactly one|uno solo/.test(q) ? oa + ob : /do both|los dos casos/.test(q) ? both : /but don't|^De las que/.test(q) ? oa : fail(q);
    if (!checkAnswer(it.key, String(want)) || checkAnswer(it.key, String(want + 1))) fail(`${text} ${q} -> ${want}`);
  },
  calendar(it, l) {
    const { text, q } = it.display as any, near = one(NEAR_DAYS[l].filter(([w]) => text.startsWith(w + " ")), "reference days"), day = DAYS[l].findIndex((x) => text.endsWith(` ${x}.`));
    let at = day - near[1], n = Number(q.match(/\d+/)[0]); const step = /ago|hace/.test(q) ? -1 : 1;
    while (n--) at += step;
    onlyOne(it, (o) => o === DAYS[l][((at % 7) + 7) % 7]);
  },
  clockmirror(it) { // mirror both hands' angles, find the time of day that has them
    const { q } = it.display as any, add = Number(q.match(/\d+/)?.[0] ?? 0), s = (it.display as any).shown as number, mir = (x: number) => (360 - x % 360) % 360, hm = mir((s % 60) * 6), hh = mir((s % 720) / 2);
    onlyOne(it, (o) => { const [h0, m0] = o.split(":").map(Number), tt = ((h0 % 12) * 60 + m0 - add + 720) % 720, h = Math.floor(tt / 60), m = tt % 60; return Math.abs((m * 6) % 360 - hm) < 1e-6 && Math.abs((h % 12) * 30 + m / 2 - hh) < 1e-6; });
  },
  gridwalk(it, l) {
    const { text, start, dir, n } = it.display as any; let [x, y] = start, f = dir;
    for (const s of low(text).replace(/^(start|empezá)[^.]*\.\s*/, "").replace(/\.$/, "").split(", ")) { // the first sentence only says where to start
      const k = Number(s.match(/\d+/)?.[0] ?? 0);
      let mv = -1;
      if (/turn|girá/.test(s)) { if (f < 0) fail("turn without an arrow"); f = (f + (/right|derecha/.test(s) ? 1 : 3)) % 4; continue; }
      mv = /forward|adelante/.test(s) ? f : /up|arriba/.test(s) ? 0 : /right|derecha/.test(s) ? 1 : /down|abajo/.test(s) ? 2 : /left|izquierda/.test(s) ? 3 : fail(s);
      for (let i = 0; i < k; i++) { x += [0, 1, 0, -1][mv]; y += [-1, 0, 1, 0][mv]; if (x < 0 || y < 0 || x >= n || y >= n) fail("walks off the board"); }
    }
    void l; onlyOne(it, (o) => o === "ABCDEF"[x] + (y + 1));
  },
  sayend: (it, l) => WORD_CHECKS.sayend(it, l), clues: (it, l) => WORD_CHECKS.clues(it, l),
  highest(it) {
    const { notes, ask } = it.display as any, ord = notes.slice().sort((a: number, b: number) => a - b), v = ask === "high" ? ord[ord.length - 1] : ord[0];
    if (notes.filter((x: number) => x === v).length !== 1 || !checkAnswer(it.key, notes.indexOf(v)) || it.k !== notes.length) fail(`${ask} of ${notes}`);
    for (const x of notes) if (x < 48 || x > 84) fail(`note out of range: ${notes}`);
  },
  notecount(it) { const d = it.display as any; onlyOne(it, (o) => Number(o) === d.notes.length); if (d.notes.some((x: number, i: number) => i && x === d.notes[i - 1])) fail("two equal notes in a row could sound like one"); },
  animalq(it, l) {
    const n = l === "es" ? 1 : 0, cl = ((it.display as any).text as string).replace(/\.$/, "").split(". ").map((c) => one(FACTS.filter((f) => f[2 + n] === c), "facts for " + c));
    onlyOne(it, (o) => { const a = one(ANIMALS.filter((x) => low(x[n]) === low(o)), "animals " + o); if (cl.some((f) => a[f[0]] === "?")) fail(`${o}: not clear-cut`); return cl.every((f) => a[f[0]] === f[1]); });
  },
  traitfit(it, l) {
    const { text, creatures } = it.display as any, t = text as string, i = l === "es" ? 3 : 2;
    const f = FEAT.filter((x) => new RegExp(`(^|[ ,])${x[i]}([ ,.]|$)`).test(t)).sort((a, b) => t.indexOf(a[i]) - t.indexOf(b[i]));
    if (f.length !== 2) fail(`${f.length} features in ${t}`);
    const has = (x: number[], k: number) => x[f[k][0]] === f[k][1];
    const ok = (x: number[]) => /^(If|Si) /.test(t) ? !(has(x, 0) && !has(x, 1)) : /never both|nunca las dos/.test(t) ? has(x, 0) !== has(x, 1) : /and no |y ningún /.test(t) ? has(x, 0) && !has(x, 1) : has(x, 0) && has(x, 1);
    const yes = creatures.map((c: number[], k: number) => (ok(c) ? k : -1)).filter((k: number) => k >= 0);
    if (!checkAnswer(it.key, one(yes, "creatures fit"))) fail("wrong creature in the key");
  },
  hold(it) { const { ms, tol, text } = it.display as any; if (Number(text.replace(",", ".")) * 1000 !== ms || !checkAnswer(it.key, 0) || !checkAnswer(it.key, -tol) || checkAnswer(it.key, tol + 1) || tol > ms / 3) fail(`hold ${ms} ± ${tol}`); },
  arrows(it) { const { trials, window } = it.display as any; if (trials.length < 8 || window < 600 || trials.some((t: any) => !"lr".includes(t.m)) || !checkAnswer(it.key, 1) || checkAnswer(it.key, 2)) fail("arrows"); },
  gift(it, l) {
    const { text } = it.display as any, e = l === "es" ? 1 : 0, sub = (s: string) => new RegExp(asRe(s).source.slice(1, -1), "iu");
    const like = one(Object.keys(LIKES).filter((k) => sub(LIKES[k][e]).test(text)), "likes"), lim = Object.keys(LIMITS).filter((k) => sub(LIMITS[k][e]).test(text));
    if (!lim.length) fail("no limit");
    onlyOne(it, (o) => { const [, a, p] = one(GIFTS[l].map((x) => x.split("|")).filter((x) => low(x[0]) === low(o)), "gifts " + o); return a.split(",").includes(like) && !p.split(",").some((x) => lim.includes(x)); });
  },
  strongest(it, l) {
    const q = (it.display as any).q as string, L = one(LADDERS[l].map((x) => x.split("|")).filter((x) => q.includes(` ${x[0]}`)), "ladders"), lv = (o: string) => one([1, 2, 3].filter((k) => L[k].split(",").includes(low(o))), "levels for " + o);
    const all = (it.display.options as string[]).map(lv), best = /STRONGEST|FUERTE/.test(q) ? Math.max(...all) : Math.min(...all);
    onlyOne(it, (o) => lv(o) === best);
  },
  liars(it) {
    const { text } = it.display as any, [head, ...ln] = (text as string).split("\n"), S = ln.map((x) => { const m = x.match(/^(\p{L}+): “(.+)”$/u) ?? fail(x); return [m[1], m[2]]; }), N = S.map((x) => x[0]);
    const n = Number(head.match(/\d/)?.[0] ?? -1), ok: string[][] = [];
    for (let b = 0; b < 8; b++) {
      const T = N.filter((_, i) => b >> i & 1), h = (x: string) => T.includes(x);
      if (n >= 0 && T.length !== n) continue;
      const val = (s: string) => { const who = N.filter((x) => new RegExp(`(^|[^\\p{L}])${x}([^\\p{L}]|$)`, "u").test(s)); if (/Exactly|exactamente/.test(s)) return 3 - T.length === Number(s.match(/\d/)![0]); if (who.length === 2) return h(who[0]) === h(who[1]); return /truth|verdad/.test(s) ? h(who[0]) : !h(who[0]); };
      if (S.every(([w, s]) => h(w) === val(s))) ok.push(T);
    }
    const T = one(ok, "worlds fit");
    onlyOne(it, (o) => (/Nobody|Nadie/.test(o) ? !T.length : /All three|Las tres/.test(o) ? T.length === 3 : N.filter((x) => o.split(/ /).includes(x)).join() === T.join()));
  },
  ifthen(it, l) {
    const t = (it.display as any).text as string, rows = IFS[l].map((x) => x.split("|").map(asRe)), [body, last0] = t.split(/ (?:Yesterday|Ayer): /), last = last0.replace(/\.$/, "");
    const rules = body.split(". ").filter((x) => /^(Whenever|Siempre que) /.test(x)).map((x) => x.replace(/^(Whenever|Siempre que) /, "").split(", "));
    const row = (x: string) => rows.findIndex((r) => r[0].test(x)), first = row(rules[0][0]);
    // facts: each phrase is a letter, true or false; try every world that keeps the rules
    const end = rules.length === 2 ? rows.findIndex((r) => r[3].test(rules[1][1])) : first;
    if (first < 0 || end < 0 || rules.length === 2 && rules[0][1] !== rules[1][0]) fail("can't read " + t);
    const say = (s: string): [string, boolean] => rows[first][1].test(s) ? ["p", true] : rows[first][2].test(s) ? ["p", false] : rows[end][4].test(s) ? ["z", true] : rows[end][5].test(s) ? ["z", false] : fail("can't read " + s);
    const W: Record<string, boolean>[] = [];
    for (let b = 0; b < 8; b++) { const w = { p: !!(b & 1), q: !!(b & 2), z: !!(b & 4) }; if (end === first) { if (w.q !== w.z) continue; } if ((w.p && !w.q) || (w.q && !w.z)) continue; const [k, v] = say(last); if ((w as any)[k] === v) W.push(w); }
    const must = (o: string) => { const [k, v] = say(o); return W.every((w) => w[k] === v); }, cant = /can't tell|No se puede/;
    onlyOne(it, (o) => (cant.test(o) ? !(it.display.options as string[]).some((x) => !cant.test(x) && must(x)) : must(o)));
  },
};

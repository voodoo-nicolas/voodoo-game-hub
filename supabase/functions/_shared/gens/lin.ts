// LINGUISTIC (ES / EN banks): oddword, oddquick, anagram, analogy. Ported 1:1 from the prototype.
// deno-lint-ignore-file no-explicit-any
import { type Ctx, defGen, type GenDef, type Lang, mkItem, pickSeen, say, seenCost } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { tierOf } from "./tier.ts";
import { ANALOGIES, CATS, CLOSE } from "./data.ts";
import { ANAGRAM_WORDS } from "./anagram_words.ts";
import { ANALOGIES_MORE, CATS_MORE, STANDOUT, TRICKS_ALL } from "./bank_more.ts";
import { ANALOGY_WHY } from "./analogy_why.ts";
import { CATS_NEW, SUBSETS } from "./lin_rules.ts";
import { PAIRS, relAnalogy } from "./lin3.ts";

export const CATS_: Record<string, { g: string; en: string[]; es: string[] }> = Object.fromEntries([
  ...Object.entries(CATS).map(([k, c]) => [k, { g: c.g, en: [...c.en, ...CATS_MORE[k].en], es: [...c.es, ...CATS_MORE[k].es] }]),
  ...Object.entries(CATS_NEW).map(([k, [, , g, en, es]]) => [k, { g, en: en.split(" "), es: es.split(" ") }]),
]);
/** The scrambled-letters words by length, most used first: [word as written, every other word its
 *  letters spell]. Built by tools/iq_words.py from dictionaries (anagram_words.ts). */
export const ANA_BANK: Record<Lang, Record<number, [string, string[]][]>> = Object.fromEntries((["en", "es"] as Lang[]).map((l) => [l, Object.fromEntries(
  Object.entries(ANAGRAM_WORDS[l]).map(([n, ws]) => [n, ws.split(" ").map((x): [string, string[]] => { const [w, ...also] = x.split("/"); return [w, also]; })]))])) as Record<Lang, Record<number, [string, string[]][]>>;
/** How a word looks on the tiles: lower case, no accents, ñ kept (it is its own letter). */
export const tileForm = (w: string) => w.toLowerCase().normalize("NFD").replace(/n\u0303/g, "ñ").replace(/[\u0300-\u036f]/g, "").normalize("NFC");
// Two d10 analogies were ambiguous (players' audit, 2026-10-27): "sonnet : 14" never said lines (a haiku's
// famous 17 is syllables) and "hydrogen : 1" fits atomic number AND mass (carbon: 6 or 12). data.ts is
// extracted from the prototype and never hand-edited, so the clarified wording is applied here, by index.
const ANALOGY_FIX: Record<number, [any, any]> = {
  30: [["sonnet", "14 lines", "haiku", ["3 lines", "5 lines", "7 lines", "17 lines"]], ["soneto", "14 versos", "haiku", ["3 versos", "5 versos", "7 versos", "17 versos"]]],
  31: [["hydrogen", "1 proton", "carbon", ["6 protons", "12 protons", "4 protons", "14 protons"]], ["hidrógeno", "1 protón", "carbono", ["6 protones", "12 protones", "4 protones", "14 protones"]]],
};
const ANALOGIES_: any[] = [...(ANALOGIES as any[]).map((x, i) => (ANALOGY_FIX[i] ? [x[0], ANALOGY_FIX[i][0], ANALOGY_FIX[i][1]] : x)), ...ANALOGIES_MORE];
const WHYS = [...ANALOGY_WHY, ...ANALOGIES_MORE.map((x): [string, string, string] => [x[1][0], x[3], x[4]])];

/** Category names (data.ts CATS keys), for `why`. */
const CAT_NAME: Record<string, [string, string]> = {
  mammals: ["mammals", "mamíferos"], birds: ["birds", "aves"], fish: ["fish", "peces"], insects: ["insects", "insectos"],
  reptiles: ["reptiles", "reptiles"], fruits: ["fruits", "frutas"], vegetables: ["vegetables", "verduras"], tools: ["tools", "herramientas"],
  kitchen: ["kitchen utensils", "utensilios de cocina"], instruments: ["musical instruments", "instrumentos musicales"],
  metals: ["metals", "metales"], gems: ["gems", "piedras preciosas"], emotions: ["emotions", "emociones"], virtues: ["virtues", "virtudes"],
  time: ["units of time", "unidades de tiempo"], length: ["units of length", "unidades de longitud"], organs: ["organs", "órganos"],
  bones: ["bones", "huesos"], weather: ["kinds of weather", "fenómenos del tiempo"], landforms: ["landforms", "formas del relieve"],
  ...Object.fromEntries(Object.entries(CATS_NEW).map(([k, c]): [string, [string, string]] => [k, [c[0], c[1]]])),
};
/** True if something you can see (first letter, last letter, length) or a group of its own would
 *  single out a word other than `odd`: "the only one that doesn't start with C" is a fair answer too. */
export function otherOdd(words: string[], odd: string, lang: Lang): boolean {
  const sees = [(w: string) => w[0], (w: string) => w[w.length - 1], (w: string) => w.length, (w: string) => /[ -]/.test(w)];
  for (const w of words) {
    if (w === odd) continue;
    const rest = words.filter((x) => x !== w);
    if (sees.some((f) => rest.every((x) => f(x) === f(rest[0])) && f(w) !== f(rest[0]))) return true;
    if (SUBSETS.some((S) => { const [yes, no] = (lang === "es" ? S.slice(4) : S.slice(2, 4)).map((x) => x.split(" ")); return rest.every((x) => yes.includes(x)) && no.includes(w); })) return true;
    if (Object.values(CATS_).some((c) => rest.every((x) => c[lang].includes(x)) && !c[lang].includes(w))) return true;
  }
  return false;
}

function oddWordItem(g: GenDef, d: number, r: Rng, ctx: Ctx) {
  const lang = ctx.lang;
  let four: string[], odd: string, why: string;
  if (d >= 8 && r.chance(.75)) { // same kind of thing, a finer difference (lin_rules.ts SUBSETS)
    const S = SUBSETS[pickSeen(r, ctx, SUBSETS.map((x) => "sub" + x[0]))], at = lang === "es" ? 4 : 2;
    do {
      four = r.shuffle(S[at].split(" ")).slice(0, 4);
      odd = r.pick(S[at + 1].split(" "));
    } while (otherOdd([...four, odd], odd, lang));
    why = say(lang, `${four.join(", ")} are all ${S[0]}; ${odd} isn't one.`, `${four.join(", ")} son todos ${S[1]}; ${odd} no.`);
  } else if (d >= 9 || (d === 8 && r.chance(.5))) {
    const t = TRICKS_ALL[pickSeen(r, ctx, TRICKS_ALL.map((_, i) => "tr" + i))];
    [four, odd] = lang === "es" ? [t[2].slice(), t[3]] : [t[0].slice(), t[1]];
    why = say(lang, t[4], t[5]);
  } else {
    let A: string, B: string;
    const names = Object.keys(CATS_);
    if (d <= 2) { A = r.pick(names); B = r.pick(names.filter((n) => CATS_[n].g !== CATS_[A].g)); }
    else if (d <= 5) { A = r.pick(names); const same = names.filter((n) => n !== A && CATS_[n].g === CATS_[A].g); B = same.length ? r.pick(same) : r.pick(names.filter((n) => n !== A)); }
    else { const pr = r.shuffle(r.pick(CLOSE)); A = pr[0]; B = pr[1]; }
    do {
      four = r.shuffle(CATS_[A][lang].filter((w) => !STANDOUT.has(w))).slice(0, 4);
      odd = r.pick(CATS_[B][lang].filter((w) => !CATS_[A][lang].includes(w)));
    } while (otherOdd([...four, odd], odd, lang));
    why = say(lang, `${four.join(", ")} are all ${CAT_NAME[A][0]}; ${odd} is from another group: ${CAT_NAME[B][0]}.`, `${four.join(", ")} son ${CAT_NAME[A][1]}; ${odd} es de otro grupo: ${CAT_NAME[B][1]}.`);
  }
  const words = r.shuffle([...four, odd]);
  const ansIdx = words.indexOf(odd);
  return mkItem(g, d, { lang, display: { words }, key: { t: "idx", v: ansIdx, rev: 2 }, meta: { four, odd }, why });
}
defGen({ id: "oddword", sec: "LIN", a: 1.3, k: 5, minMs: 1200, maxMs: 30000, make(d, r, ctx) { return oddWordItem(this, d, r, ctx); } });
defGen({ id: "oddquick", sec: "LIN", a: 1.1, k: 5, minMs: 500, maxMs: 15000, w: 2, make(_d, r, ctx) { return oddWordItem(this, r.int(1, 3), r, ctx); } });

/* Anagrams with letter tiles. Word lists chosen to have no common alternative anagram. */
defGen({
  id: "anagram", sec: "LIN", a: 1.4, k: 0, minMs: 1500, maxMs: 60000,
  make(d, r, ctx) {
    const lang = ctx.lang;
    // harder = longer and, inside a length, rarer: odd steps the commoner half, even steps the rest
    const len = [4, 4, 5, 5, 6, 6, 7, 7, 8, 8][d - 1], all = ANA_BANK[lang][len], half = Math.ceil(all.length / 2);
    const words = d % 2 ? all.slice(0, half) : all.slice(half);
    const [shown, more] = words[pickSeen(r, ctx, words.map((w) => "ag" + w[0]))], word = tileForm(shown);
    const valid = [word, ...more];
    let sc: string[];
    do { sc = r.shuffle(word.split("")); } while (valid.includes(sc.join("")));
    const also = more.slice(0, 4).join(", ").toUpperCase() + (more.length > 4 ? "…" : "");
    const why = say(lang, `The letters ${sc.join(" ").toUpperCase()} spell ${shown.toUpperCase()}${more.length ? ` (also right: ${also})` : ""}.`, `Las letras ${sc.join(" ").toUpperCase()} forman ${shown.toUpperCase()}${more.length ? ` (también vale: ${also})` : ""}.`);
    return mkItem(this, d, { lang, display: { letters: sc }, key: { t: "any", v: [word, ...more] }, meta: { word }, why });
  },
});

/* Analogies — curated, parallel ES/EN, answer is always option 0 before shuffling */
defGen({
  id: "analogy", sec: "LIN", a: 1.4, k: 4, minMs: 1500, maxMs: 45000,
  make(d, r, ctx) {
    const lang = ctx.lang;
    if (r.chance(.8)) { // the relation tables (lin3.ts); the word asked about is the memory key
      const rows = PAIRS[lang].filter((p) => p.rel[1] === tierOf(d)), c = rows[pickSeen(r, ctx, rows.map((p) => `an+${p.rel[0]}:${p.a}`))];
      const x = relAnalogy(r, lang, c), options = r.shuffle(x.options);
      return mkItem(this, d, { lang, display: { a: x.a, b: x.b, c: x.c, options }, key: { t: "idx", v: options.indexOf(x.options[0]), rev: 2 }, meta: { rel: c.rel[0] }, why: x.why });
    }
    const used = ctx.used || new Set();
    let best: [number, any] | null = null, bd = 99;
    for (const [i, it] of r.shuffle(ANALOGIES_.map((x, i) => [i, x] as [number, any]))) {
      if (used.has("an" + i)) continue;
      const dd = Math.abs(it[0] - d) + seenCost(ctx, "an" + i);
      if (dd < bd) { bd = dd; best = [i, it]; }
    }
    // all played in this test: the longest ago (was always the first one)
    if (!best) { const i = pickSeen(r, ctx, ANALOGIES_.map((_, i) => "an" + i)); best = [i, ANALOGIES_[i]]; }
    used.add("an" + best[0]);
    const [dd, en, es] = best[1];
    const it = lang === "es" ? es : en;
    const order = r.shuffle([0, 1, 2, 3]);
    const ansIdx = order.indexOf(0);
    // the link itself (analogy_why.ts, by bank index); the general sentence only if one is missing
    const w = WHYS[best[0]];
    const why = w && w[0] === en[0] ? say(lang, w[1], w[2])
      : say(lang, `${it[0]} is to ${it[1]} as ${it[2]} is to ${it[3][0]}: the same link joins both pairs. The other options are linked to ${it[2]} in a different way, or not at all.`,
        `${it[0]} es a ${it[1]} como ${it[2]} es a ${it[3][0]}: la misma relación une los dos pares. Las otras opciones se relacionan con ${it[2]} de otra manera, o no se relacionan.`);
    return mkItem(this, dd, { lang, display: { a: it[0], b: it[1], c: it[2], options: order.map((i) => it[3][i]) }, key: { t: "idx", v: ansIdx, rev: 2 }, why });
  },
});

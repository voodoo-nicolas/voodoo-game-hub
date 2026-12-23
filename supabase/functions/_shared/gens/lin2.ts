// LINGUISTIC, second set (2026-10-25; NOT in the prototype): remote (missing link),
// synonym (same meaning / opposite), cloze (finish the sentence), unscramble, proverb,
// inference (read between the lines). Hand-written banks in lin2_data.ts; served only to
// clients that send gv >= 3 (engine.ts secGens).
import { type Ctx, defGen, type GenDef, mkItem, pickSeen, say } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { CLOZE, INFER, PROVERB, RAT, SYN, type Tiers } from "./lin2_data.ts";
import { CAUSE_BANK, clozeItem, IDIOM_BANK, idiomItem, INFER_T, LINK_BANK, linkItem, type Mc, SAY_BANK, sayingItem, SENT, sentence, SYN_BANK, synItem, third } from "./lin3.ts";

export { tierOf } from "./tier.ts";
import { tierOf } from "./tier.ts";

/** An item of the tier for d, the least recently seen (registry.ts pickSeen). */
function pickFrom<T>(g: GenDef, bank: { en: Tiers<T>; es: Tiers<T> }, d: number, r: Rng, ctx: Ctx): T {
  const t = tierOf(d), list = bank[ctx.lang][t];
  return list[pickSeen(r, ctx, list.map((_, i) => `${g.id}${t}:${i}`))];
}
/** One shuffle bag over a type's rule-built items (`fresh`: their names) and its hand-written ones of
 *  the tier: returns the rule-built item's place in `fresh`, or the hand-written item. */
function bag<T>(g: GenDef, bank: { en: Tiers<T>; es: Tiers<T> }, fresh: string[], d: number, r: Rng, ctx: Ctx): number | T {
  const t = tierOf(d), old = bank[ctx.lang][t];
  const i = pickSeen(r, ctx, [...fresh.map((k) => `${g.id}+${k}`), ...old.map((_, i) => `${g.id}${t}:${i}`)]);
  return i < fresh.length ? i : old[i - fresh.length];
}
function ruled(g: GenDef, d: number, r: Rng, m: Mc) {
  const options = r.shuffle([m.ans, ...m.wrong]);
  return mkItem(g, d, { display: { ...m.display, options }, key: { t: "idx", v: options.indexOf(m.ans) }, meta: { ans: m.ans, ruled: true, ...m.meta }, why: m.why });
}
function mc(g: GenDef, d: number, r: Rng, ans: string, wrong: string[], display: Record<string, unknown>, why?: string) {
  const options = r.shuffle([ans, ...wrong]);
  return mkItem(g, d, { display: { ...display, options }, key: { t: "idx", v: options.indexOf(ans) }, meta: { ans }, why });
}

defGen({
  id: "remote", sec: "LIN", a: 1.4, k: 4, minMs: 1500, maxMs: 60000,
  make(d, r, ctx) {
    const B = LINK_BANK[ctx.lang], rows = third(B.length, tierOf(d));
    const got = bag(this, RAT, rows.map((i) => B[i].link), d, r, ctx);
    if (typeof got === "number") return ruled(this, d, r, linkItem(r, ctx.lang, B[rows[got]]));
    const [a, b, c, ans, wrong] = got;
    const why = say(ctx.lang, `“${ans}” goes with all three: ${a}, ${b} and ${c} each make a word or phrase with it. Each wrong option fits only one or two of them.`, `“${ans}” va con las tres: ${a}, ${b} y ${c} forman una palabra o expresión con ella. Cada opción incorrecta va solo con una o dos.`);
    return mc(this, d, r, ans, wrong, { words: r.shuffle([a, b, c]) }, why);
  },
});
defGen({
  id: "synonym", sec: "LIN", a: 1.3, k: 4, minMs: 1000, maxMs: 40000,
  make(d, r, ctx) {
    const rows = third(SYN_BANK[ctx.lang].length, tierOf(d));
    const got = bag(this, SYN, rows.map((i) => SYN_BANK[ctx.lang][i].w), d, r, ctx);
    if (typeof got === "number") return ruled(this, d, r, synItem(r, ctx.lang, rows[got]));
    const [w, ans, wrong, kind] = got;
    const why = kind === "same"
      ? say(ctx.lang, `“${ans}” means the same as “${w}”. The others are related words with a different meaning.`, `“${ans}” significa lo mismo que “${w}”. Las otras son palabras relacionadas con otro significado.`)
      : say(ctx.lang, `“${ans}” means the opposite of “${w}”. The others are related words, not opposites.`, `“${ans}” significa lo contrario de “${w}”. Las otras son palabras relacionadas, no opuestas.`);
    return mc(this, d, r, ans, wrong, { word: w, kind }, why);
  },
});
defGen({
  id: "cloze", sec: "LIN", a: 1.3, k: 4, minMs: 1500, maxMs: 50000,
  make(d, r, ctx) {
    const got = bag(this, CLOZE, CAUSE_BANK[ctx.lang].map((_, i) => String(i)), d, r, ctx);
    if (typeof got === "number") return ruled(this, d, r, clozeItem(r, ctx.lang, got, tierOf(d)));
    const [s, ans, wrong, why] = got;
    return mc(this, d, r, ans, wrong, { sentence: s }, `“${s.replace("___", ans)}” ${why}`);
  },
});
defGen({
  id: "proverb", sec: "LIN", a: 1.2, k: 4, minMs: 2000, maxMs: 60000,
  make(d, r, ctx) {
    const got = bag(this, PROVERB, [...SAY_BANK[ctx.lang].map((x) => x.a), ...IDIOM_BANK[ctx.lang].map((x) => x.s)], d, r, ctx), nS = SAY_BANK[ctx.lang].length;
    if (typeof got === "number") return ruled(this, d, r, got < nS ? sayingItem(r, ctx.lang, got) : idiomItem(r, ctx.lang, got - nS));
    const [s, ans, wrong] = got;
    const why = say(ctx.lang, `“${s}” means: ${ans} The other options take the words too literally or miss the point.`, `“${s}” significa: ${ans} Las otras opciones toman las palabras al pie de la letra o no captan la idea.`);
    return mc(this, d, r, ans, wrong, { saying: s }, why);
  },
});
defGen({
  id: "inference", sec: "LIN", a: 1.4, k: 4, minMs: 2500, maxMs: 70000,
  make(d, r, ctx) {
    const T = INFER_T[tierOf(d)];
    if (r.chance(.75)) { // rule-built: the template least used so far
      const m = T[pickSeen(r, ctx, T.map((_, i) => `inference*${tierOf(d)}${i}`))](r, ctx.lang);
      return ruled(this, d, r, { ans: m.ans, wrong: m.wrong, why: m.why, meta: m.m, display: { passage: m.p, q: say(ctx.lang, "What must be true?", "¿Qué tiene que ser cierto?") } });
    }
    const [p, q, ans, wrong, why] = pickFrom(this, INFER, d, r, ctx);
    return mc(this, d, r, ans, wrong, { passage: p, q }, why);
  },
});
/* The player taps the tiles in order; the answer is the tiles joined by single spaces. */
defGen({
  id: "unscramble", sec: "LIN", a: 1.3, k: 0, minMs: 2500, maxMs: 90000,
  make(d, r, ctx) {
    const S = SENT[ctx.lang], row = pickSeen(r, ctx, S.does.map((x) => `unscramble+${x[0]}`));
    const { orders, parts } = sentence(r, ctx.lang, d, row), [s, ...alts] = orders;
    const words = s.split(" ");
    let tiles = words;
    for (let k = 0; k < 20 && orders.includes(tiles.join(" ")); k++) tiles = r.shuffle(words);
    const why = say(ctx.lang, `The sentence is: “${s}” ${alts.length ? `Also right: “${alts.join("”, “")}” ` : ""}The capital letter shows the first word and the full stop the last.`, `La oración es: “${s}” ${alts.length ? `También vale: “${alts.join("”, “")}” ` : ""}La mayúscula marca la primera palabra y el punto, la última.`);
    return mkItem(this, d, { display: { tiles }, key: { t: "any", v: [s, ...alts] }, meta: { parts }, why });
  },
});

// Rule-built word questions (2026-12-22), used by lin.ts / lin2.ts for the types that had small
// hand-written banks, and by the gv 10 types (gens/new10.ts). Every item here is unique by
// construction and re-checked by _tests/validate/words.ts.
import type { Lang } from "./registry.ts";
import { LINK_ALSO } from "./link_also.ts";
import { say } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { type Rel, RELATIONS } from "./lin_rules.ts";
import { IDIOMS } from "./lin_idioms.ts";
import { CAUSES, CLUES, LINKS, SAYINGS, SYNONYMS } from "./lin_bank.ts";

export interface Mc { ans: string; wrong: string[]; display: Record<string, unknown>; why: string; meta?: Record<string, unknown> }
export const capFirst = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);
const BOTH: Lang[] = ["en", "es"];
const per = <T>(f: (l: Lang) => T): Record<Lang, T> => Object.fromEntries(BOTH.map((l) => [l, f(l)])) as Record<Lang, T>;
/** The rows of a list for tier t when the list runs from easy to hard. */
export const third = (n: number, t: number) => Array.from({ length: n }, (_, i) => i).filter((i) => Math.min(2, Math.floor(3 * i / n)) === t);

/* ---------- analogy ---------- */
export interface Pair { rel: Rel; a: string; b: string; not: string[] }
export const PAIRS: Record<Lang, Pair[]> = per((l) => RELATIONS[l].flatMap((rel) => rel[3].split(" ").map((x) => {
  const [p, no] = x.split("!"), [a, b] = p.split(":").map((s) => s.replaceAll("_", " "));
  return { rel, a, b, not: (no ?? "").split(",").filter(Boolean).map((s) => s.replaceAll("_", " ")) };
})));
export function relAnalogy(r: Rng, lang: Lang, c: Pair) {
  const mates = PAIRS[lang].filter((p) => p.rel === c.rel && p.a !== c.a);
  // the shown pair's partner is no option, and is never one that c could take
  const ex = r.pick(mates.filter((p) => !c.not.includes(p.b) && p.b !== c.a));
  const wrong = r.shuffle(mates.filter((p) => p !== ex && !c.not.includes(p.b) && ![c.a, ex.a].includes(p.b))).slice(0, 3).map((p) => p.b);
  const [en, es] = [c.rel[2], c.rel[2]];
  return { a: ex.a, b: ex.b, c: c.a, options: [c.b, ...wrong],
    why: say(lang, `${ex.a} → ${ex.b}: ${en}. In the same way, ${c.a} → ${c.b}. The other options belong to other words.`, `${ex.a} → ${ex.b}: ${es}. De la misma manera, ${c.a} → ${c.b}. Las otras opciones son de otras palabras.`) };
}

/* ---------- remote: one word that goes with all three ---------- */
export interface Link { link: string; partners: string[]; loose: Set<string> }
export const LINK_BANK: Record<Lang, Link[]> = per((l) => LINKS[l].map((x) => {
  const [link, ps] = x.split(": "), raw = ps.split(" ");
  return { link, partners: raw.map((p) => p.replace("~", "")), loose: new Set(raw.filter((p) => p[0] === "~").map((p) => p.slice(1))) };
}));
export function linkItem(r: Rng, lang: Lang, L: Link): Mc {
  const words = r.shuffle(L.partners).slice(0, 3);
  // a wrong option shares no listed partner with the answer, and isn't one of the words shown
  // (nor makes a dictionary word with two of the three)
  const also = (x: Link) => lang === "en" && words.filter((w) => LINK_ALSO[x.link]?.split(" ").includes(w)).length > 1;
  const wrong = r.shuffle(LINK_BANK[lang].filter((x) => x !== L && !also(x) && !words.includes(x.link) && !x.partners.some((p) => L.partners.includes(p)) && !x.partners.includes(L.link) && !L.partners.includes(x.link))).slice(0, 3).map((x) => x.link);
  return { ans: L.link, wrong, display: { words }, why: say(lang, `“${L.link}” goes with all three: ${words.join(", ")}. None of the other options does.`, `“${L.link}” va con las tres: ${words.join(", ")}. Ninguna de las otras opciones va con todas.`) };
}

/* ---------- synonym ---------- */
export const SYN_BANK = per((l) => SYNONYMS[l].map((x) => { const [w, s, o, f] = x.split("|"); return { w, s, o, f }; }));
export function synItem(r: Rng, lang: Lang, i: number): Mc {
  const B = SYN_BANK[lang], g = B[i], swap = r.chance(.5), kind = r.chance(.5) ? "same" : "opp";
  const word = swap ? g.s : g.w, twin = swap ? g.w : g.s, ans = kind === "same" ? twin : g.o, trap = kind === "same" ? g.o : twin;
  const pos = (f: string) => (/^[vn]-/.test(f) ? f[0] : "a");
  const out = r.shuffle(B.filter((x) => x.f !== g.f && pos(x.f) === pos(g.f) && ![x.w, x.s, x.o].some((y) => [g.w, g.s, g.o].includes(y))));
  const w1 = r.pick([out[0].w, out[0].o]), two = out.slice(1).find((x) => x.w !== w1 && x.s !== w1 && x.o !== w1)!; // a word can sit in two rows
  const wrong = [trap, w1, r.pick([two.w, two.o])];
  const why = kind === "same"
    ? say(lang, `“${ans}” means the same as “${word}”. “${trap}” is the opposite, and the other two are about something else.`, `“${ans}” significa lo mismo que “${word}”. “${trap}” es lo contrario, y las otras dos hablan de otra cosa.`)
    : say(lang, `“${ans}” means the opposite of “${word}”. “${trap}” means the same, and the other two are about something else.`, `“${ans}” significa lo contrario de “${word}”. “${trap}” significa lo mismo, y las otras dos hablan de otra cosa.`);
  return { ans, wrong, display: { word, kind }, why };
}

/* ---------- cloze: the joining word ----------
   cause / effect / the opposite of the effect: only one connector says the right thing. */
export const CAUSE_BANK = per((l) => CAUSES[l].map((x) => x.split("|") as [string, string, string]));
export const JOIN: Record<Lang, { so: string; because: string; but: string; although: string; since: string; bad: [string, string] }> = {
  en: { so: "so", because: "because", but: "but", although: "although", since: "Because", bad: ["so that", "or else"] },
  es: { so: "así que", because: "porque", but: "pero", although: "aunque", since: "Como", bad: ["para que", "o si no"] },
};
export function clozeItem(r: Rng, lang: Lang, i: number, tier: number): Mc {
  const [c, e, x] = CAUSE_BANK[lang][i], J = JOIN[lang];
  const form = r.pick([[0, 4], [0, 1, 2, 4], [1, 2, 3]][tier]);
  const [sentence, ans, w0] = ([
    [`${capFirst(c)}, ___ ${e}.`, J.so, [J.although, J.because]],
    [`${capFirst(e)} ___ ${c}.`, J.because, [J.although]],
    [`${capFirst(c)}, ___ ${x}.`, J.but, [J.so, J.because]],
    [`___ ${c}, ${x}.`, capFirst(J.although), [J.since]],
    [`___ ${c}, ${e}.`, J.since, [capFirst(J.although)]],
  ] as [string, string, string[]][])[form];
  const bad = r.shuffle(J.bad).map((s) => (form >= 3 ? capFirst(s) : s));
  const wrong = [...w0, ...bad].slice(0, 3);
  const cause = form === 0 || form === 1 || form === 4;
  return { ans, wrong, display: { sentence }, meta: { form, row: i }, why: `“${sentence.replace("___", ans)}” ` + (cause
    ? say(lang, "One part is the reason for the other, so the joining word has to show cause.", "Una parte es el motivo de la otra, así que la palabra que las une tiene que mostrar causa.")
    : say(lang, "The second part is the opposite of what you'd expect, so the joining word has to show contrast.", "La segunda parte es lo contrario de lo que esperarías, así que la palabra que las une tiene que mostrar contraste.")) };
}

/* ---------- sayings ---------- */
export const SAY_BANK = per((l) => SAYINGS[l].map((x) => { const [tag, s, m] = x.split("|"), [a, b] = s.split(" / "); return { tag, a, b, m, full: capFirst(`${a} ${b}`) }; }));
export function sayingItem(r: Rng, lang: Lang, i: number): Mc {
  const B = SAY_BANK[lang], g = B[i], tags = r.shuffle([...new Set(B.map((x) => x.tag))].filter((t) => t !== g.tag)).slice(0, 3);
  const wrong = tags.map((t) => r.pick(B.filter((x) => x.tag === t)).m);
  return { ans: g.m, wrong, display: { saying: g.full }, why: say(lang, `“${g.full}” means: ${g.m} The other options are what other sayings mean.`, `“${g.full}” significa: ${g.m} Las otras opciones son lo que significan otros refranes.`) };
}
/** Everyday expressions (lin_idioms.ts): same question, their own bank. */
export const IDIOM_BANK = per((l) => IDIOMS[l].map((x) => { const [tag, s, m] = x.split("|"); return { tag, s: capFirst(s), m }; }));
export function idiomItem(r: Rng, lang: Lang, i: number): Mc {
  const B = IDIOM_BANK[lang], g = B[i], tags = r.shuffle([...new Set(B.map((x) => x.tag))].filter((t) => t !== g.tag)).slice(0, 3);
  return { ans: g.m, wrong: tags.map((t) => r.pick(B.filter((x) => x.tag === t)).m), display: { saying: g.s },
    why: say(lang, `“${g.s}” means: ${g.m} The other options are what other expressions mean.`, `“${g.s}” significa: ${g.m} Las otras opciones son lo que significan otras expresiones.`) };
}
/** 0 .. n-1: finish saying i; n .. 2n-1: how does it start?; from 2n: which expression means this? */
export const sayCount = (lang: Lang) => 2 * SAY_BANK[lang].length + IDIOM_BANK[lang].length;
export function sayEndItem(r: Rng, lang: Lang, at: number): Mc {
  const B = SAY_BANK[lang], n = B.length;
  if (at >= 2 * n) {
    const I = IDIOM_BANK[lang], e = I[at - 2 * n], tags = r.shuffle([...new Set(I.map((x) => x.tag))].filter((t) => t !== e.tag)).slice(0, 3);
    return { ans: e.s, wrong: tags.map((t) => r.pick(I.filter((x) => x.tag === t)).s), display: { text: e.m, q: say(lang, "Which expression means this?", "¿Qué expresión significa esto?") }, why: say(lang, `“${e.s}” means: ${e.m}`, `“${e.s}” significa: ${e.m}`) };
  }
  const g = B[at % n], start = at >= n, others = r.shuffle(B.filter((x) => x.tag !== g.tag));
  if (start) return { ans: `${capFirst(g.a)} …`, wrong: others.slice(0, 3).map((x) => `${capFirst(x.a)} …`), display: { text: `… ${g.b}`, q: say(lang, "How does this saying start?", "¿Cómo empieza este refrán?") }, why: say(lang, `The saying is “${g.full}”: ${g.m}`, `El refrán es “${g.full}”: ${g.m}`) };
  const wrong = others.slice(0, 3).map((x) => x.b);
  return { ans: g.b, wrong, display: { text: `${capFirst(g.a)} …`, q: say(lang, "How does this saying end?", "¿Cómo termina este refrán?") }, why: say(lang, `The saying is “${g.full}”: ${g.m}`, `El refrán es “${g.full}”: ${g.m}`) };
}

/* ---------- clues: what are these about? ---------- */
export const CLUE_BANK = per((l) => CLUES[l].map((x) => {
  const [thing, rest] = x.split(": "), [cl, near] = rest.split(" = ");
  return { thing, clues: cl.split(", "), near: (near ?? "").split(", ").filter(Boolean) };
}));
export function clueItem(r: Rng, lang: Lang, i: number): Mc {
  const B = CLUE_BANK[lang], g = B[i], words = r.shuffle(g.clues).slice(0, 3);
  const wrong = r.shuffle(B.filter((x) => x !== g && !x.clues.some((c) => g.clues.includes(c)) && !g.near.includes(x.thing) && !x.near.includes(g.thing))).slice(0, 3).map((x) => x.thing);
  return { ans: capFirst(g.thing), wrong: wrong.map(capFirst), display: { text: words.map(capFirst).join(" · "), q: say(lang, "What do all three point to?", "¿A qué apuntan las tres pistas?") }, why: say(lang, `${words.join(", ")}: all three belong with ${g.thing}.`, `${words.join(", ")}: las tres cosas van con ${g.thing}.`) };
}

/* ---------- unscramble: sentences built from parts, every sensible order accepted ----------
   Subject (its capital fixes the first tile) + verb + object, then one or two time phrases (the
   full stop fixes the last tile). A time phrase may stand at any joint between the other parts. */
export const SENT: Record<Lang, { who: string[]; does: [string, string, string][]; when: string[]; often: string[] }> = {
  en: {
    who: ["My sister", "Our teacher", "Our neighbour", "Her brother", "Their nurse", "My grandfather", "Your cousin", "His cousin", "My aunt", "Their gardener", "Our captain", "Her uncle"],
    // [verb, object, the object with a word only a thing can have]
    does: [["reads", "a book", "a printed book"], ["paints", "the fence", "the wooden fence"], ["washes", "the car", "the electric car"], ["writes", "a letter", "a handwritten letter"], ["bakes", "fresh bread", "fresh garlic bread"], ["waters", "the plants", "the potted plants"],
      ["cleans", "the windows", "the upstairs windows"], ["plays", "the piano", "the wooden piano"], ["cooks", "some soup", "some vegetable soup"], ["fixes", "the radio", "the broken radio"], ["sweeps", "the floor", "the tiled floor"], ["draws", "a map", "a folded map"],
      ["opens", "the shutters", "the metal shutters"], ["locks", "the gate", "the iron gate"], ["folds", "the towels", "the cotton towels"], ["checks", "the clock", "the digital clock"], ["counts", "the coins", "the copper coins"], ["peels", "some potatoes", "some boiled potatoes"]],
    when: ["after lunch", "before breakfast", "at night", "after work", "before dinner", "at noon"],
    often: ["on Sundays", "in winter", "on Mondays", "in summer", "in autumn", "on Fridays"],
  },
  es: {
    who: ["Mi hermana", "Tu maestro", "Nuestro vecino", "Su hermano", "Mi abuela", "Mi abuelo", "Tu vecina", "Tu primo", "Mi tía", "Su jardinero", "Nuestra capitana", "Nuestro tío"],
    does: [["lee", "un libro", "un libro ilustrado"], ["pinta", "la cerca", "la cerca metálica"], ["lava", "el auto", "el auto eléctrico"], ["escribe", "una carta", "una carta manuscrita"], ["hornea", "pan casero", "pan casero relleno"], ["riega", "las macetas", "las macetas colgantes"],
      ["limpia", "las ventanas", "las ventanas corredizas"], ["toca", "el piano", "el piano vertical"], ["cocina", "una sopa", "una sopa instantánea"], ["arregla", "la radio", "la radio portátil"], ["barre", "el piso", "el piso embaldosado"], ["dibuja", "un mapa", "un mapa plegable"],
      ["abre", "las persianas", "las persianas metálicas"], ["cierra", "el portón", "el portón corredizo"], ["dobla", "las toallas", "las toallas bordadas"], ["mira", "el reloj", "el reloj digital"], ["cuenta", "las monedas", "las monedas oxidadas"], ["pela", "unas papas", "unas papas hervidas"]],
    when: ["después del almuerzo", "antes del desayuno", "de noche", "después del trabajo", "antes de cenar", "al mediodía"],
    often: ["los domingos", "en invierno", "los lunes", "en verano", "en otoño", "los viernes"],
  },
};
/** Every order of the parts in which the subject comes first and `last` stays last. */
export function sentenceOrders(who: string, verb: string, obj: string, times: string[]): string[] {
  const last = times[times.length - 1], mid = times.slice(0, -1), out: string[] = [];
  if (!mid.length) return [`${who} ${verb} ${obj} ${last}.`];
  const base = [who, verb, obj];
  for (let at = 1; at <= 3; at++) out.push([...base.slice(0, at), mid[0], ...base.slice(at), last].join(" ") + ".");
  return out.reverse(); // the most natural first: who, verb, object, time, time
}
export function sentence(r: Rng, lang: Lang, d: number, row: number) {
  const S = SENT[lang], who = r.pick(S.who), D = S.does[row];
  const two = d >= 5, long = d >= 4 && d !== 5;
  const times = two ? r.shuffle([r.pick(S.when), r.pick(S.often)]) : [r.pick(r.chance(.5) ? S.when : S.often)];
  return { orders: sentenceOrders(who, D[0], long ? D[2] : D[1], times), parts: { who, verb: D[0], obj: long ? D[2] : D[1], times } };
}

/* ---------- inference: what must be true? ----------
   Each template works out one statement that has to be true and three that are false or not
   settled by the text. meta lets the validator rebuild the case and test every option. */
const NAME: Record<Lang, string[]> = {
  en: "Rosa Tom Lena Sam Ben Zoe Paul Ivy Omar Nina Hugo Maya Leo Clara Finn Ruth".split(" "),
  es: "Rosa Tomás Lena Simón Beto Zoe Pablo Inés Omar Nina Hugo Maia Leo Clara Bruno Ruth".split(" "),
};
const DAYS: Record<Lang, string[]> = { en: "Monday Tuesday Wednesday Thursday Friday Saturday Sunday".split(" "), es: "lunes martes miércoles jueves viernes sábado domingo".split(" ") };
const hm = (t: number) => `${Math.floor(t / 60) % 24}:${String(t % 60).padStart(2, "0")}`;
type Inf = (r: Rng, L: Lang) => { p: string; ans: string; wrong: string[]; why: string; m: Record<string, unknown> };
export const INFER_T: Inf[][] = [
  [
    (r, L) => { // every n minutes
      const n = r.pick([10, 12, 15, 20, 25, 40]), t = r.int(7, 20) * 60 + r.int(0, 11) * 5, V = r.pick(L === "en" ? ["train", "bus", "ferry", "tram"] : ["tren", "micro", "barco", "tranvía"]);
      const f = (x: number) => say(L, `Another one leaves at ${hm(t + x)}.`, `Sale otro a las ${hm(t + x)}.`);
      return { p: say(L, `A ${V} leaves exactly every ${n} minutes. One left at ${hm(t)}.`, `Sale un ${V} exactamente cada ${n} minutos. Uno salió a las ${hm(t)}.`), ans: f(n), wrong: r.shuffle([-5, 5, 10, 20].filter((x) => n + x > 0 && (n + x) % n)).slice(0, 2).map((x) => f(n + x)).concat(say(L, `It is now ${hm(t)}.`, `Ahora son las ${hm(t)}.`)),
        why: say(L, `${hm(t)} plus ${n} minutes is ${hm(t + n)}. Nothing says what time it is now.`, `${hm(t)} más ${n} minutos es ${hm(t + n)}. Nada dice qué hora es ahora.`), m: { kind: "every", n, t } };
    },
    (r, L) => { // days
      const a = r.int(0, 6), n = r.int(2, 6), D = DAYS[L], W = r.pick(L === "en" ? ["party", "match", "concert", "trip"] : ["fiesta", "partido", "concierto", "viaje"]), art = W === "fiesta" ? "La" : "El";
      const f = (x: number) => say(L, `The ${W} is on ${D[x % 7]}.`, `${art} ${W} es el ${D[x % 7]}.`);
      return { p: say(L, `Today is ${D[a]}. The ${W} is in ${n} days.`, `Hoy es ${D[a]}. ${art} ${W} es dentro de ${n} días.`), ans: f(a + n), wrong: r.shuffle([1, 2, 3, 4, 5, 6]).slice(0, 3).map((k) => f(a + n + k)),
        why: say(L, `Count ${n} days on from ${D[a]}: ${D[(a + n) % 7]}.`, `Contá ${n} días desde el ${D[a]}: ${D[(a + n) % 7]}.`), m: { kind: "days", a, n } };
    },
    (r, L) => { // more than
      const [A, B] = r.shuffle(NAME[L]), x = r.int(3, 12), k = r.int(2, 8), T = r.pick(L === "en" ? ["apples", "books", "marbles", "stamps"] : ["manzanas", "figuritas", "bolitas", "estampillas"]);
      const f = (v: number) => say(L, `${B} has ${v} ${T}.`, `${B} tiene ${v} ${T}.`);
      return { p: say(L, `${A} has ${x} ${T}. ${B} has ${k} more ${T} than ${A}.`, `${A} tiene ${x} ${T}. ${B} tiene ${k} ${T} más que ${A}.`), ans: f(x + k), wrong: [f(k), say(L, `They have ${x + k} ${T} in total.`, `Entre los dos tienen ${x + k} ${T}.`), say(L, `${B} gave ${A} some ${T}.`, `${B} le dio ${T} a ${A}.`)],
        why: say(L, `${x} + ${k} = ${x + k}. Together they have ${2 * x + k}, not ${x + k}.`, `${x} + ${k} = ${x + k}. Entre los dos tienen ${2 * x + k}, no ${x + k}.`), m: { kind: "more", x, k } };
    },
    (r, L) => { // all of a group
      const A = r.pick(NAME[L]), i = r.int(0, 4);
      const [p, a, w] = (L === "en"
        ? [["Every cup in the cupboard is blue", "took a cup from the cupboard", "cup is blue", "cup is clean", "The cupboard is empty now.", "blue"], ["Every key on the hook is made of brass", "took a key from the hook", "key is made of brass", "key opens the front door", "There are no keys left on the hook.", "brass"], ["Every book on this shelf is in French", "took a book from this shelf", "book is in French", "book is a novel", "The shelf is full of old books.", "French"], ["Every umbrella in the stand is black", "took an umbrella from the stand", "umbrella is black", "umbrella is broken", "It is raining now.", "black"], ["Every coin in the jar is foreign", "took a coin from the jar", "coin is foreign", "coin is very old", "The jar is nearly empty.", "foreign"]]
        : [["Todas las tazas del armario son azules", "sacó una taza del armario", "La taza que sacó {A} es azul.", "La taza que sacó {A} está limpia.", "El armario quedó vacío.", "azul"], ["Todas las llaves del gancho son de bronce", "sacó una llave del gancho", "La llave que sacó {A} es de bronce.", "La llave que sacó {A} abre la puerta de calle.", "No quedan llaves en el gancho.", "bronce"], ["Todos los libros de este estante están en francés", "sacó un libro de este estante", "El libro que sacó {A} está en francés.", "El libro que sacó {A} es una novela.", "El estante está lleno de libros viejos.", "francés"], ["Todos los paraguas del paragüero son negros", "sacó un paraguas del paragüero", "El paraguas que sacó {A} es negro.", "El paraguas que sacó {A} está roto.", "Ahora está lloviendo.", "negro"], ["Todas las monedas del frasco son extranjeras", "sacó una moneda del frasco", "La moneda que sacó {A} es extranjera.", "La moneda que sacó {A} es muy antigua.", "El frasco está casi vacío.", "extranjera"]])[i].reduce((o, s, k) => (o[k] = s, o), [] as string[]).reduce((o, s, k) => { (k < 2 ? o[0] : k < 3 ? o[1] : o[2]).push(s); return o; }, [[], [], []] as string[][]);
      const own = (s: string) => (L === "en" ? `${A}'s ${s}.` : s.replace("{A}", A));
      return { p: `${p[0]}. ${A} ${p[1]}.`, ans: own(a[0]), wrong: [own(w[0]), w[1], say(L, `${A} likes that kind best.`, `A ${A} le gustan más esos.`)],
        why: say(L, `“Every” leaves no exceptions, so what ${A} took is like the rest. The other statements may be true, but nothing says so.`, `“Todos” no deja excepciones, así que lo que sacó ${A} es igual al resto. Las otras frases pueden ser ciertas, pero nada lo dice.`), m: { kind: "every-one", i } };
    },
  ],
  [
    (r, L) => { // order of four
      const N = r.shuffle(NAME[L]).slice(0, 4), form = r.int(0, 2);
      const [rel, best, worst] = L === "en" ? [["is taller than", "finished the race before", "is older than"][form], ["is the tallest", "finished first", "is the oldest"][form], ""] : [["es más alto que", "llegó antes que", "es mayor que"][form], "", ""];
      const s = (a: string, b: string) => (L === "es" && form === 0 ? `${a} mide más que ${b}` : `${a} ${rel} ${b}`);
      void best; void worst;
      const facts = r.shuffle([[0, 1], [1, 2], [1, 3]]).map(([a, b]) => s(N[a], N[b]) + "."), k = r.int(2, 3);
      return { p: facts.join(" "), ans: s(N[0], N[k]) + ".", wrong: [s(N[2], N[3]) + ".", s(N[3], N[2]) + ".", s(N[k], N[0]) + "."],
        why: say(L, `${s(N[0], N[1])}, and ${s(N[1], N[k])}. So ${s(N[0], N[k])}. Nothing compares ${N[2]} with ${N[3]}.`, `${s(N[0], N[1])}, y ${s(N[1], N[k])}. Entonces ${s(N[0], N[k])}. Nada compara a ${N[2]} con ${N[3]}.`), m: { kind: "order", N, k, form } };
    },
    (r, L) => { // opened late
      const o = r.int(8, 11) * 60, e = r.int(2, 5) * 5, late = r.int(1, 5) * 5, w = e + late, A = r.pick(NAME[L]), P = r.pick(L === "en" ? ["shop", "museum", "library", "bank"] : ["negocio", "museo", "correo", "banco"]);
      return { p: say(L, `The ${P} should open at ${hm(o)}. ${A} got there at ${hm(o - e)} and waited ${w} minutes for it to open.`, `El ${P} tiene que abrir a las ${hm(o)}. ${A} llegó a las ${hm(o - e)} y esperó ${w} minutos hasta que abrió.`),
        ans: say(L, `The ${P} opened late.`, `El ${P} abrió tarde.`), wrong: [say(L, `The ${P} opened early.`, `El ${P} abrió antes de hora.`), say(L, `The ${P} opened on time.`, `El ${P} abrió a horario.`), say(L, `${A} got there after ${hm(o)}.`, `${A} llegó después de las ${hm(o)}.`)],
        why: say(L, `${hm(o - e)} plus ${w} minutes is ${hm(o + late)}: ${late} minutes late.`, `${hm(o - e)} más ${w} minutos es ${hm(o + late)}: ${late} minutos tarde.`), m: { kind: "late", o, e, w } };
    },
    (r, L) => { // only with
      const [A, B] = r.shuffle(NAME[L]), i = r.int(0, 3);
      const [rule, did, has, two] = (L === "en"
        ? [["Only people with a ticket can go in", "went in", "had a ticket", "bought two tickets"], ["Only members can borrow the boats", "borrowed a boat", "is a member", "is an old member"], ["Only people with a helmet can ride the horses", "rode a horse", "had a helmet", "is a good rider"], ["Only staff have the code to this door", "had the code", "is on the staff", "is the manager"]]
        : [["Solo puede entrar quien tiene entrada", "entró", "tenía entrada", "compró dos entradas"], ["Solo los socios pueden usar los botes", "usó un bote", "es del grupo de socios", "es de los socios más antiguos"], ["Solo puede andar a caballo quien tiene casco", "anduvo a caballo", "tenía casco", "monta muy bien"], ["Solo el personal tiene la clave de esta puerta", "tenía la clave", "es del personal", "tiene el cargo más alto"]])[i];
      return { p: say(L, `${rule}. Nobody broke the rule. ${A} ${did}. ${B} did not.`, `${rule}. Nadie rompió la regla. ${A} ${did}. ${B} no.`), ans: `${A} ${has}.`,
        wrong: [say(L, `It can't be true that ${B} ${has}.`, `No puede ser que ${B} ${has}.`), `${A} ${two}.`, say(L, `Everyone who could do it did it.`, `Todos los que podían hacerlo lo hicieron.`)],
        why: say(L, `“Only” means that whoever did it met the condition, so ${A} ${has}. ${B} may meet it too and simply not have done it.`, `“Solo” significa que quien lo hizo cumplía la condición, así que ${A} ${has}. ${B} también puede cumplirla y no haberlo hecho.`), m: { kind: "only", i } };
    },
    (r, L) => { // one of three places
      const A = r.pick(NAME[L]), P = r.shuffle(L === "en" ? ["the drawer", "the coat", "the car", "the red bag", "the kitchen"] : ["el cajón", "el abrigo", "el auto", "el bolso rojo", "la cocina"]).slice(0, 3), T = r.pick(L === "en" ? ["keys are", "gloves are", "glasses are"] : ["llaves están", "tijeras están", "gafas están"]);
      const f = (x: string) => say(L, `The ${T} in ${x}.`, `Las ${T} en ${x}.`);
      return { p: say(L, `The ${T} in ${P[0]}, in ${P[1]} or in ${P[2]}. ${A} looked carefully in ${P[0]} and in ${P[1]}, and they weren't there.`, `Las ${T} en ${P[0]}, en ${P[1]} o en ${P[2]}. ${A} buscó bien en ${P[0]} y en ${P[1]}, y no estaban.`), ans: f(P[2]), wrong: [f(P[0]), f(P[1]), say(L, `${A} already has them.`, `${A} ya las tiene.`)],
        why: say(L, `Two of the three places are ruled out, so only ${P[2]} is left.`, `Dos de los tres lugares quedan descartados, así que solo queda ${P[2]}.`), m: { kind: "or" } };
    },
  ],
  [
    (r, L) => { // overlap
      const tot = r.int(10, 30), b = r.int(Math.ceil(tot * .55), tot - 2), c = r.int(tot - b + 2, tot - 1), both = b + c - tot, i = r.int(0, 2);
      const [G, X, Y] = (L === "en" ? [["people are in a room", "wear a hat", "wear glasses"], ["children are in a class", "can swim", "can ride a bike"], ["guests are at a dinner", "eat the soup", "eat the salad"]] : [["personas hay en una sala", "llevan sombrero", "llevan anteojos"], ["chicos hay en un curso", "saben nadar", "saben andar en bici"], ["invitados hay en una cena", "toman la sopa", "comen la ensalada"]])[i];
      const f = (n: number, w: string) => say(L, `${w} ${n} of them do both.`, `${w} ${n} hacen las dos cosas.`);
      return { p: L === "en" ? `${tot} ${G}. ${b} of them ${X} and ${c} of them ${Y}.` : `${tot} ${G}. ${b} ${X} y ${c} ${Y}.`, ans: f(both, say(L, "At least", "Al menos")), wrong: [f(both, say(L, "Exactly", "Exactamente")), say(L, "Nobody does both.", "Nadie hace las dos cosas."), f(Math.min(b, c), say(L, "Exactly", "Exactamente"))],
        why: say(L, `${b} + ${c} = ${b + c}, which is ${both} more than ${tot}. So at least ${both} are counted twice, and there could be more.`, `${b} + ${c} = ${b + c}, que son ${both} más que ${tot}. Entonces al menos ${both} se cuentan dos veces, y podrían ser más.`), m: { kind: "both", tot, b, c } };
    },
    (r, L) => { // contrapositive
      const i = r.int(0, 5);
      const [p, q, np, nq, x] = (L === "en"
        ? [["the lamp is on", "somebody is home", "the lamp is off", "nobody is home", "The lamp is broken."], ["it is snowing", "the school is closed", "it isn't snowing", "the school is open", "It is summer."], ["the alarm rings", "the dog barks", "the alarm isn't ringing", "the dog isn't barking", "The dog is asleep."], ["the boss is in", "her car is outside", "the boss isn't in", "her car isn't outside", "The boss is on holiday."], ["the flag is up", "the pool is safe", "the flag is down", "the pool isn't safe", "The pool is empty."], ["the shop is open", "the sign is lit", "the shop is closed", "the sign isn't lit", "The sign is broken."]]
        : [["la lámpara está encendida", "hay alguien en casa", "la lámpara está apagada", "no hay nadie en casa", "La lámpara está rota."], ["está nevando", "la escuela está cerrada", "no está nevando", "la escuela está abierta", "Es verano."], ["suena la alarma", "ladra el perro", "no suena la alarma", "no ladra el perro", "El perro está durmiendo."], ["la jefa está", "su auto está afuera", "la jefa no está", "su auto no está afuera", "La jefa está de vacaciones."], ["la bandera está izada", "la pileta es segura", "la bandera no está izada", "la pileta no es segura", "La pileta está vacía."], ["el negocio está abierto", "el cartel está encendido", "el negocio está cerrado", "el cartel no está encendido", "El cartel está roto."]])[i];
      return { p: say(L, `Whenever ${p}, ${q}. Right now, ${nq}.`, `Siempre que ${p}, ${q}. En este momento, ${nq}.`), ans: capFirst(np) + ".", wrong: [capFirst(p) + ".", x, say(L, `Whenever ${q}, ${p}.`, `Siempre que ${q}, ${p}.`)],
        why: say(L, `If ${p}, then ${q}; but ${nq}. So ${np}. The rule doesn't work the other way round.`, `Si ${p}, entonces ${q}; pero ${nq}. Entonces ${np}. La regla no vale al revés.`), m: { kind: "contra", i } };
    },
    (r, L) => { // pigeonhole
      const i = r.int(0, 2), [n, en, es, en2, es2] = ([[7, "were born on the same day of the week", "nacieron el mismo día de la semana", "were born on a Monday", "nacieron un lunes"], [12, "have their birthday in the same month", "cumplen años el mismo mes", "have their birthday in May", "cumplen años en mayo"], [5, "have a first name starting with the same vowel", "tienen un nombre que empieza con la misma vocal", "have a first name starting with A", "tienen un nombre que empieza con A"]] as [number, string, string, string, string][])[i];
      const k = n + r.int(1, 4), extra = i === 2 ? say(L, " Every first name in the group starts with a vowel.", " Todos los nombres del grupo empiezan con vocal.") : "";
      const f = (w: string, t: string) => `${w} ${t}.`;
      return { p: say(L, `There are ${k} people in a group.`, `Hay ${k} personas en un grupo.`) + extra, ans: f(say(L, "At least two of them", "Al menos dos"), say(L, en, es)), wrong: [f(say(L, "At least two of them", "Al menos dos"), say(L, en2, es2)), f(say(L, "Exactly two of them", "Exactamente dos"), say(L, en, es)), f(say(L, "No two of them", "No hay dos que"), say(L, en, es)).replace("que nacieron", "que hayan nacido").replace("que cumplen", "que cumplan").replace("que tienen", "que tengan")],
        why: say(L, `There are only ${n} possibilities and ${k} people, so at least two must share one. Which one, and how many share it, isn't settled.`, `Hay solo ${n} posibilidades y ${k} personas, así que al menos dos comparten una. Cuál es, y cuántos la comparten, no se sabe.`), m: { kind: "pigeon", n, k } };
    },
    (r, L) => { // some / all
      const i = r.int(0, 4);
      const [A, B, C] = (L === "en" ? [["bakers", "early risers", "swimmers"], ["nurses", "drivers", "singers"], ["farmers", "dog owners", "readers"], ["pilots", "travellers", "chess players"], ["painters", "left-handers", "cyclists"]] : [["panaderos", "madrugadores", "nadadores"], ["enfermeros", "conductores", "cantantes"], ["granjeros", "dueños de perros", "lectores"], ["pilotos", "viajeros", "ajedrecistas"], ["pintores", "zurdos", "ciclistas"]])[i];
      const T = L === "en" ? [`All the ${A} in the village are ${B}. Some of the ${A} are ${C}.`, `Some of the ${B} are ${C}.`, `All the ${B} are ${A}.`, `Some of the ${B} are not ${C}.`, `All the ${C} are ${A}.`] : [`Todos los ${A} del pueblo son ${B}. Algunos de los ${A} son ${C}.`, `Algunos de los ${B} son ${C}.`, `Todos los ${B} son ${A}.`, `Algunos de los ${B} no son ${C}.`, `Todos los ${C} son ${A}.`];
      return { p: T[0], ans: T[1], wrong: T.slice(2), why: say(L, `The ${A} who are ${C} are also ${B}, so some ${B} are ${C}. None of the others has to be true.`, `Los ${A} que son ${C} también son ${B}, así que algunos ${B} son ${C}. Ninguna de las otras tiene que ser cierta.`), m: { kind: "some" } };
    },
  ],
];

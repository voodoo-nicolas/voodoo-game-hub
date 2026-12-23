// EXISTENTIAL, second set (2026-10-25; NOT in the prototype): wason (turn the cards),
// necsuf (needed or enough), assume (what's assumed), contradict (says and unsays),
// crt (think twice). Logic, not beliefs. Served only to clients that send gv >= 7.
import { type Ctx, defGen, type GenDef, type Lang, mkItem, pickSeen, say } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { ASSUME, CONTRA, DEONTIC, NECSUF_DOMAINS } from "./exi2_data.ts";
import { tierOf } from "./tier.ts";
import { assumeItem, contraItem, DEEDS, DEONTIC_MORE, DOMAINS_MORE, GAPS } from "./exi_rules.ts";
import type { Mc } from "./lin3.ts";

function pickFrom<T>(g: GenDef, bank: { en: T[][]; es: T[][] }, d: number, r: Rng, ctx: Ctx): T {
  const t = tierOf(d), list = bank[ctx.lang][t];
  return list[pickSeen(r, ctx, list.map((_, i) => `${g.id}${t}:${i}`))];
}

function ruled(g: GenDef, d: number, r: Rng, m: Mc) {
  const options = r.shuffle([m.ans, ...m.wrong]);
  return mkItem(g, d, { display: { ...m.display, options }, key: { t: "idx", v: options.indexOf(m.ans) }, meta: { ans: m.ans, ruled: true, ...m.meta }, why: m.why });
}
const DEON: Record<Lang, string[][]> = { en: [...DEONTIC.en, ...DEONTIC_MORE.en.map((x) => x.split("|"))], es: [...DEONTIC.es, ...DEONTIC_MORE.es.map((x) => x.split("|"))] };
const DOMS: Record<Lang, [string, string][]> = { en: [...NECSUF_DOMAINS.en, ...DOMAINS_MORE.en], es: [...NECSUF_DOMAINS.es, ...DOMAINS_MORE.es] };

/* ---------------- wason: which cards must you turn? (answer "i,j" sorted) ----------------
   A card must be turned when its hidden side could break the rule: it shows P true, or
   it shows Q false. d 1-3: people and what they do; d 4-7: letters and numbers;
   d 8-10: the same rule worded as "does not", "only if" or from the number side, 6 cards. */
const VOW = ["A", "E", "I", "O", "U"], CON = ["B", "K", "M", "R", "T"], EVEN = [2, 4, 6, 8], ODD = [3, 5, 7, 9];
export const isCat = (cat: string, v: string) =>
  cat === "vowel" ? VOW.includes(v) : cat === "consonant" ? CON.includes(v) : cat === "even" ? Number(v) % 2 === 0 : Number(v) % 2 === 1;
const W_TXT: Record<Lang, Record<string, string>> = {
  en: {
    note: "Each card has a letter on one side and a number on the other.",
    vowel: "a vowel", consonant: "a consonant", even: "an even number", odd: "an odd number",
    plain: "If a card has {p} on one side, it has {q} on the other.",
    not: "If a card has {p} on one side, it does not have {q} on the other.",
    onlyif: "A card has {p} on one side only if it has {q} on the other.",
  },
  es: {
    note: "Cada carta tiene una letra de un lado y un número del otro.",
    vowel: "una vocal", consonant: "una consonante", even: "un número par", odd: "un número impar",
    plain: "Si una carta tiene {p} de un lado, tiene {q} del otro.",
    not: "Si una carta tiene {p} de un lado, no tiene {q} del otro.",
    onlyif: "Una carta tiene {p} de un lado solo si tiene {q} del otro.",
  },
};
defGen({
  id: "wason", sec: "EXI", a: 1.4, k: 0, minMs: 3000, maxMs: 90000,
  make(d, r, ctx) {
    let rule: string, note: string, cards: string[], turn: boolean[];
    if (d <= 3) {
      const [txt, nt, pt, pf, qt, qf] = DEON[ctx.lang][pickSeen(r, ctx, DEON[ctx.lang].map((_, i) => "wa" + i))];
      const deck = r.shuffle([[pt, true], [pf, false], [qt, false], [qf, true]] as [string, boolean][]);
      rule = txt; note = nt; cards = deck.map((c) => c[0]); turn = deck.map((c) => c[1]);
    } else {
      const T = W_TXT[ctx.lang];
      const letterSide = d <= 7 || r.chance(.65);
      const form = d <= 7 ? "plain" : letterSide ? r.pick(["not", "onlyif"]) : "plain";
      const pCat = letterSide ? r.pick(["vowel", "consonant"]) : r.pick(["even", "odd"]);
      const qCat = letterSide ? r.pick(["even", "odd"]) : r.pick(["vowel", "consonant"]);
      // what the hidden side must be when P holds
      const must = form === "not" ? ({ even: "odd", odd: "even", vowel: "consonant", consonant: "vowel" } as Record<string, string>)[qCat] : qCat;
      rule = T[form].replace("{p}", T[pCat]).replace("{q}", T[qCat]);
      note = T.note;
      const letters = [r.pick(VOW), r.pick(CON)], numbers = [String(r.pick(EVEN)), String(r.pick(ODD))];
      if (d >= 8) { letters.push(r.pick([...VOW, ...CON].filter((x) => !letters.includes(x)))); numbers.push(String(r.pick([...EVEN, ...ODD].filter((x) => !numbers.includes(String(x)))))); }
      cards = r.shuffle([...letters, ...numbers]);
      const pSideL = letterSide;
      turn = cards.map((c) => { const isL = /[A-Z]/.test(c); return isL === pSideL ? isCat(pCat, c) : !isCat(must, c); });
    }
    const ans = turn.map((t, i) => (t ? i : -1)).filter((i) => i >= 0).join(",");
    const pick = cards.filter((_, i) => turn[i]).join(", ");
    const why = say(ctx.lang, `Turn over only the cards that could break the rule: ${pick}. A card breaks it only if one side has the “if” part and the other side lacks the “then” part. Whatever is on the back of the other cards, they can't break it.`,
      `Hay que dar vuelta solo las cartas que podrían romper la regla: ${pick}. Una carta la rompe solo si de un lado tiene la parte del “si” y del otro le falta la parte del “entonces”. Tengan lo que tengan atrás, las demás no pueden romperla.`);
    return mkItem(this, d, { display: { rule, note, cards }, key: { t: "str", v: ans, strict: true }, meta: { turn }, why });
  },
});

/* ---------------- necsuf: needed or enough? (4 options) ---------------- */
export const NS_FORMS: Record<Lang, Record<string, string>> = {
  en: {
    onlyif: "You can {a} only if you have {c}.", if: "Anyone who has {c} can {a}.", iff: "You can {a} if, and only if, you have {c}.",
    neither: "Some people who have {c} can't {a}, and some who don't have {c} can.", contra: "If you don't have {c}, you can't {a}.",
    nobody: "Nobody without {c} can {a}.", unless: "You can't {a} unless you have {c}.", alltakes: "Having {c} is all it takes to {a}.",
    whoever: "Whoever has {c} can {a}, and nobody else can.",
    q: "What does this tell you for sure about having {c}?",
  },
  es: {
    onlyif: "Podés {a} solo si tenés {c}.", if: "Cualquiera que tenga {c} puede {a}.", iff: "Podés {a} si, y solo si, tenés {c}.",
    neither: "Algunos que tienen {c} no pueden {a}, y algunos que no tienen {c} sí pueden.", contra: "Si no tenés {c}, no podés {a}.",
    nobody: "Nadie sin {c} puede {a}.", unless: "No podés {a} a menos que tengas {c}.", alltakes: "Con tener {c} alcanza para {a}.",
    whoever: "Quien tenga {c} puede {a}, y nadie más puede.",
    q: "¿Qué te dice seguro esto sobre tener {c}?",
  },
};
export const NS_ANSWER: Record<string, string> = { onlyif: "need", contra: "need", nobody: "need", unless: "need", if: "enough", alltakes: "enough", iff: "both", whoever: "both", neither: "neither" };
const NS_TIERS = [["onlyif", "if"], ["iff", "neither", "contra"], ["unless", "nobody", "alltakes", "whoever"]];
defGen({
  id: "necsuf", sec: "EXI", a: 1.3, k: 4, minMs: 2500, maxMs: 70000,
  make(d, r, ctx) {
    // the answer first, each as likely, then one of the tier's wordings of it (or any wording)
    const ans = r.pick(["need", "enough", "both", "neither"]), all = Object.keys(NS_ANSWER).filter((f) => NS_ANSWER[f] === ans), mine = all.filter((f) => NS_TIERS[tierOf(d)].includes(f));
    const form = r.pick(mine.length ? mine : all);
    const [a, c] = DOMS[ctx.lang][pickSeen(r, ctx, DOMS[ctx.lang].map((_, i) => "ns" + i))];
    const F = NS_FORMS[ctx.lang];
    const options = ["need", "enough", "both", "neither"];
    return mkItem(this, d, {
      display: { rule: F[form].replaceAll("{a}", a).replaceAll("{c}", c), q: F.q.replace("{c}", c), options },
      key: { t: "idx", v: options.indexOf(NS_ANSWER[form]) }, meta: { form },
      why: {
        need: say(ctx.lang, `Without ${c} you can't, so ${c} is needed. But the rule never says that ${c} on its own is enough.`, `Sin ${c} no se puede, así que ${c} es necesario. Pero la regla nunca dice que ${c} solo alcance.`),
        enough: say(ctx.lang, `Having ${c} is enough. But the rule doesn't say it's the only way, so it isn't necessarily needed.`, `Tener ${c} alcanza. Pero la regla no dice que sea la única forma, así que no es necesariamente necesario.`),
        both: say(ctx.lang, `Having ${c} is enough, and nobody without it can: it is needed and enough.`, `Tener ${c} alcanza, y nadie sin eso puede: es necesario y suficiente.`),
        neither: say(ctx.lang, `Some people with ${c} can't and some without it can, so it is neither needed nor enough.`, `Algunos con ${c} no pueden y algunos sin eso sí, así que no es ni necesario ni suficiente.`),
      }[NS_ANSWER[form]],
    });
  },
});

/* ---------------- assume / contradict: hand-written banks (4 options) ---------------- */
defGen({
  id: "assume", sec: "EXI", a: 1.3, k: 4, minMs: 2500, maxMs: 70000,
  make(d, r, ctx) {
    if (r.chance(.6)) return ruled(this, d, r, assumeItem(r, ctx.lang, pickSeen(r, ctx, GAPS[ctx.lang].map((_, i) => "as+" + i))));
    const [arg, ans, wrong] = pickFrom(this, ASSUME, d, r, ctx);
    const options = r.shuffle([ans, ...wrong]);
    const why = say(ctx.lang, `The argument only works if “${ans}” is true, and it never says so: that is the hidden step. The other options may be true, but the argument doesn't depend on them.`, `El argumento solo funciona si “${ans}” es verdad, y nunca lo dice: ese es el paso escondido. Las otras opciones pueden ser ciertas, pero el argumento no depende de ellas.`);
    return mkItem(this, d, { display: { argument: arg, options }, key: { t: "idx", v: options.indexOf(ans) }, meta: { ans }, why });
  },
});
defGen({
  id: "contradict", sec: "EXI", a: 1.2, k: 4, minMs: 2000, maxMs: 60000,
  make(d, r, ctx) {
    if (r.chance(.7)) return ruled(this, d, r, contraItem(r, ctx.lang, tierOf(d), pickSeen(r, ctx, DEEDS[ctx.lang].map((_, i) => "co+" + i))));
    const [ans, wrong] = pickFrom(this, CONTRA, d, r, ctx);
    const options = r.shuffle([ans, ...wrong]);
    const why = say(ctx.lang, `“${ans}” undoes itself: one part of it rules out the other. Each of the other three can be true as it stands.`, `“${ans}” se contradice: una parte anula a la otra. Cada una de las otras tres puede ser cierta tal como está.`);
    return mkItem(this, d, { display: { options }, key: { t: "idx", v: options.indexOf(ans) }, meta: { ans }, why });
  },
});

/* ---------------- crt: think twice (typed) ----------------
   Questions with a quick wrong answer; new numbers every time. meta = template + params. */
const ORD_EN = (k: number) => k + (k % 10 === 1 && k !== 11 ? "st" : k % 10 === 2 && k !== 12 ? "nd" : k % 10 === 3 && k !== 13 ? "rd" : "th");
export const CRT: { id: string; tier: number; make: (r: Rng) => { p: number[] } ; text: Record<Lang, (p: number[]) => string>; ans: (p: number[]) => number }[] = [
  { id: "sheep", tier: 0, make: (r) => ({ p: [r.int(12, 20), r.int(3, 9)] }),
    text: { en: ([n, k]) => `A farmer has ${n} sheep. All but ${k} run away. How many sheep are left?`, es: ([n, k]) => `Un granjero tiene ${n} ovejas. Se escapan todas menos ${k}. ¿Cuántas ovejas le quedan?` },
    ans: ([, k]) => k },
  { id: "race", tier: 0, make: (r) => ({ p: [r.int(2, 9)] }),
    text: { en: ([k]) => `In a race, you overtake the runner in ${ORD_EN(k)} place. What place are you in now?`, es: ([k]) => `En una carrera pasás al corredor que va en el puesto ${k}. ¿En qué puesto quedás vos?` },
    ans: ([k]) => k },
  { id: "eggs", tier: 0, make: (r) => ({ p: [r.int(4, 9), r.int(3, 6)] }),
    text: { en: ([m, k]) => `It takes ${m} minutes to boil one egg. How many minutes does it take to boil ${k} eggs together in one big pot?`, es: ([m, k]) => `Hervir un huevo lleva ${m} minutos. ¿Cuántos minutos lleva hervir ${k} huevos juntos en una olla grande?` },
    ans: ([m]) => m },
  { id: "widgets", tier: 1, make: (r) => ({ p: [r.int(3, 8), r.int(3, 9), r.pick([50, 100, 200])] }),
    text: { en: ([n, m, k]) => `If ${n} machines take ${m} minutes to make ${n} toys, how many minutes would ${k} machines take to make ${k} toys?`, es: ([n, m, k]) => `Si ${n} máquinas tardan ${m} minutos en hacer ${n} juguetes, ¿cuántos minutos tardarían ${k} máquinas en hacer ${k} juguetes?` },
    ans: ([, m]) => m },
  { id: "lilies", tier: 1, make: (r) => ({ p: [r.int(20, 60)] }),
    text: { en: ([n]) => `A patch of water lilies doubles in size every day. It takes ${n} days to cover the whole pond. How many days does it take to cover half the pond?`, es: ([n]) => `Una mancha de camalotes duplica su tamaño cada día. Tarda ${n} días en cubrir toda la laguna. ¿Cuántos días tarda en cubrir la mitad?` },
    ans: ([n]) => n - 1 },
  { id: "cuts", tier: 1, make: (r) => ({ p: [r.int(5, 12)] }),
    text: { en: ([n]) => `You cut a straight rope into ${n} pieces. How many cuts do you make?`, es: ([n]) => `Cortás una soga recta en ${n} pedazos. ¿Cuántos cortes hacés?` },
    ans: ([n]) => n - 1 },
  { id: "batball", tier: 2, make: (r) => ({ p: [r.int(0, 2), r.int(10, 20) * 10, r.int(2, 9) * 5] }),
    text: {
      en: ([w, dd, y]) => { const [a, b] = [["bat", "ball"], ["book", "pencil"], ["pizza", "drink"]][w]; return `A ${a} and a ${b} cost ${dd + 2 * y} cents in total. The ${a} costs ${dd} cents more than the ${b}. How many cents does the ${b} cost?`; },
      es: ([w, dd, y]) => { const [a, b] = [["un bate", "la pelota"], ["un libro", "el lápiz"], ["una pizza", "la bebida"]][w]; const [a2, b2] = [["una pelota", "El bate"], ["un lápiz", "El libro"], ["una bebida", "La pizza"]][w]; return `${a[0].toUpperCase() + a.slice(1)} y ${a2} cuestan ${dd + 2 * y} centavos en total. ${b2} cuesta ${dd} centavos más que ${b}. ¿Cuántos centavos cuesta ${b}?`; },
    },
    ans: ([, , y]) => y },
  { id: "fence", tier: 2, make: (r) => { const s = r.pick([2, 3, 4, 5]); return { p: [s * r.int(5, 12), s] }; },
    text: { en: ([l, s]) => `A straight fence is ${l} metres long, with a post every ${s} metres, including one at each end. How many posts are there?`, es: ([l, s]) => `Un alambrado recto mide ${l} metros y tiene un poste cada ${s} metros, incluido uno en cada punta. ¿Cuántos postes hay?` },
    ans: ([l, s]) => l / s + 1 },
  { id: "socks", tier: 2, make: (r) => ({ p: [r.int(6, 20), r.int(6, 20)] }),
    text: { en: ([b, w]) => `A drawer has ${b} black socks and ${w} white socks, all mixed up. In the dark, how many socks must you take out to be sure of a matching pair?`, es: ([b, w]) => `En un cajón hay ${b} medias negras y ${w} blancas, todas mezcladas. A oscuras, ¿cuántas medias tenés que sacar para estar seguro de tener un par del mismo color?` },
    ans: () => 3 },
  // 2026-12-22: more templates, so a long test doesn't meet the same riddle again soon
  { id: "pages", tier: 0, make: (r) => { const a = r.int(5, 40); return { p: [a, a + r.int(4, 20)] }; },
    text: { en: ([a, b]) => `You read from page ${a} to page ${b}, both included. How many pages did you read?`, es: ([a, b]) => `Leíste desde la página ${a} hasta la ${b}, las dos incluidas. ¿Cuántas páginas leíste?` }, ans: ([a, b]) => b - a + 1 },
  { id: "siblings", tier: 0, make: (r) => ({ p: [r.int(3, 7)] }),
    text: { en: ([k]) => `A family has ${k} daughters. Each daughter has one brother. How many children are there in the family?`, es: ([k]) => `Una familia tiene ${k} hijas mujeres. Cada una tiene un hermano varón. ¿Cuántos hijos hay en total?` }, ans: ([k]) => k + 1 },
  { id: "queue", tier: 0, make: (r) => ({ p: [r.int(3, 12), r.int(3, 12)] }),
    text: { en: ([a, b]) => `In a queue, Maya is number ${a} from the front and number ${b} from the back. How many people are in the queue?`, es: ([a, b]) => `En una fila, Maia es la número ${a} contando desde adelante y la número ${b} contando desde atrás. ¿Cuántas personas hay en la fila?` }, ans: ([a, b]) => a + b - 1 },
  { id: "floors", tier: 1, make: (r) => { const t = r.int(4, 9); return { p: [3, t * 2, r.int(5, 9)] }; },
    text: { en: ([a, t, b]) => `Walking from the 1st floor up to floor ${a} takes ${t} seconds. At the same speed, how many seconds does it take from the 1st floor to floor ${b}?`, es: ([a, t, b]) => `Subir por la escalera del piso 1 al piso ${a} lleva ${t} segundos. Al mismo ritmo, ¿cuántos segundos lleva ir del piso 1 al piso ${b}?` }, ans: ([a, t, b]) => t / (a - 1) * (b - 1) },
  { id: "buses", tier: 1, make: (r) => { const s = r.pick([20, 30, 40, 50]); return { p: [s * r.int(3, 6) + r.int(1, s - 1), s] }; },
    text: { en: ([n, s]) => `${n} people are going on a trip. Each bus takes ${s} people. How many buses do they need?`, es: ([n, s]) => `${n} personas van a una excursión. En cada micro entran ${s}. ¿Cuántos micros hacen falta?` }, ans: ([n, s]) => Math.ceil(n / s) },
  { id: "cup", tier: 1, make: (r) => ({ p: [r.int(6, 40)] }),
    text: { en: ([n]) => `${n} players enter a knockout tournament: whoever loses a match is out. There are no draws. How many matches are played until one player is left?`, es: ([n]) => `${n} jugadores entran en un torneo por eliminación: el que pierde un partido queda afuera. No hay empates. ¿Cuántos partidos se juegan hasta que queda uno solo?` }, ans: ([n]) => n - 1 },
  { id: "snail", tier: 2, make: (r) => { const down = r.int(1, 3), up = down + r.int(1, 3), k = r.int(3, 8); return { p: [up + k * (up - down), up, down] }; },
    text: { en: ([h, u, dn]) => `A snail is at the bottom of a ${h}-metre well. Each day it climbs ${u} metres and each night it slides down ${dn}. On which day does it reach the top?`, es: ([h, u, dn]) => `Un caracol está en el fondo de un pozo de ${h} metros. Cada día sube ${u} metros y cada noche resbala ${dn}. ¿En qué día llega arriba?` }, ans: ([h, u, dn]) => Math.ceil((h - u) / (u - dn)) + 1 },
  { id: "strikes", tier: 2, make: (r) => { const g = r.int(1, 3), a = r.int(3, 6); return { p: [a, g * (a - 1), r.int(8, 12)] }; },
    text: { en: ([a, t, b]) => `A clock takes ${t} seconds from the first to the last of ${a} strikes. How many seconds from the first to the last of ${b} strikes?`, es: ([a, t, b]) => `Un reloj tarda ${t} segundos entre la primera y la última de ${a} campanadas. ¿Cuántos segundos hay entre la primera y la última de ${b} campanadas?` }, ans: ([a, t, b]) => t / (a - 1) * (b - 1) },
  { id: "handshake", tier: 2, make: (r) => ({ p: [r.int(4, 12)] }),
    text: { en: ([n]) => `${n} people meet, and each one shakes hands once with every other person. How many handshakes are there?`, es: ([n]) => `Se juntan ${n} personas y cada una le da la mano una vez a cada una de las demás. ¿Cuántos apretones de manos hay?` }, ans: ([n]) => n * (n - 1) / 2 },
];
/** Why the quick answer is wrong and the slow one is right, per CRT template. */
function crtWhy(id: string, p: number[], ans: number, lang: Lang): string {
  switch (id) {
    case "pages": return say(lang, `${p[1]} − ${p[0]} = ${p[1] - p[0]}, but page ${p[0]} counts too: ${ans}.`, `${p[1]} − ${p[0]} = ${p[1] - p[0]}, pero la página ${p[0]} también cuenta: ${ans}.`);
    case "siblings": return say(lang, `All the daughters share the same brother: ${p[0]} + 1 = ${ans}.`, `Todas comparten el mismo hermano: ${p[0]} + 1 = ${ans}.`);
    case "queue": return say(lang, `Adding ${p[0]} + ${p[1]} counts Maya twice, so take one away: ${ans}.`, `Al sumar ${p[0]} + ${p[1]} contás a Maia dos veces, así que hay que restar una: ${ans}.`);
    case "floors": return say(lang, `From floor 1 to floor ${p[0]} there are ${p[0] - 1} flights, ${p[1] / (p[0] - 1)} seconds each. To floor ${p[2]} there are ${p[2] - 1}: ${ans} seconds.`, `Del piso 1 al ${p[0]} hay ${p[0] - 1} tramos, de ${p[1] / (p[0] - 1)} segundos cada uno. Hasta el piso ${p[2]} hay ${p[2] - 1}: ${ans} segundos.`);
    case "buses": return say(lang, `${ans - 1} full buses take ${(ans - 1) * p[1]} people; the ${p[0] - (ans - 1) * p[1]} left need one more: ${ans}.`, `En ${ans - 1} micros llenos entran ${(ans - 1) * p[1]}; para los ${p[0] - (ans - 1) * p[1]} que faltan hace falta uno más: ${ans}.`);
    case "cup": return say(lang, `Every match knocks out one player, and ${ans} have to go out: ${ans} matches.`, `Cada partido elimina a un jugador, y tienen que quedar afuera ${ans}: son ${ans} partidos.`);
    case "snail": return say(lang, `It gains ${p[1] - p[2]} m per day and night, but on the last day it climbs ${p[1]} m and is out before sliding: day ${ans}.`, `Gana ${p[1] - p[2]} m por día y noche, pero el último día sube ${p[1]} m y sale antes de resbalar: el día ${ans}.`);
    case "strikes": return say(lang, `Between ${p[0]} strikes there are ${p[0] - 1} gaps of ${p[1] / (p[0] - 1)} s. Between ${p[2]} there are ${p[2] - 1}: ${ans} s.`, `Entre ${p[0]} campanadas hay ${p[0] - 1} pausas de ${p[1] / (p[0] - 1)} s. Entre ${p[2]} hay ${p[2] - 1}: ${ans} s.`);
    case "handshake": return say(lang, `Each of the ${p[0]} shakes ${p[0] - 1} hands, and every handshake is counted twice: ${p[0]} × ${p[0] - 1} ÷ 2 = ${ans}.`, `Cada una de las ${p[0]} da ${p[0] - 1} apretones, y cada apretón se cuenta dos veces: ${p[0]} × ${p[0] - 1} ÷ 2 = ${ans}.`);
    case "sheep": return say(lang, `“All but ${p[1]} run away” means ${p[1]} stay behind.`, `“Se escapan todas menos ${p[1]}” quiere decir que quedan ${p[1]}.`);
    case "race": return say(lang, `Passing the runner in ${ORD_EN(p[0])} place puts you in their place: ${ORD_EN(p[0])}, not ${ORD_EN(p[0] - 1)}.`, `Al pasar al que va en el puesto ${p[0]}, quedás en su lugar: el ${p[0]}, no el ${p[0] - 1}.`);
    case "eggs": return say(lang, `The eggs boil at the same time, so it still takes ${p[0]} minutes.`, `Los huevos se hierven al mismo tiempo, así que sigue llevando ${p[0]} minutos.`);
    case "widgets": return say(lang, `Each machine makes one toy in ${p[1]} minutes, so ${p[2]} machines make ${p[2]} toys in the same ${p[1]} minutes.`, `Cada máquina hace un juguete en ${p[1]} minutos, así que ${p[2]} máquinas hacen ${p[2]} juguetes en los mismos ${p[1]} minutos.`);
    case "lilies": return say(lang, `It doubles every day, so one day before it covers the pond it covers half of it: ${p[0]} − 1 = ${ans}.`, `Se duplica cada día, así que un día antes de cubrir la laguna cubre la mitad: ${p[0]} − 1 = ${ans}.`);
    case "cuts": return say(lang, `Each cut adds one piece, and you start with one: ${p[0]} pieces need ${ans} cuts.`, `Cada corte suma un pedazo, y empezás con uno: ${p[0]} pedazos necesitan ${ans} cortes.`);
    case "batball": { const total = p[1] + 2 * p[2];
      return say(lang, `If the cheaper one costs x, the other costs x + ${p[1]}. Together: 2x + ${p[1]} = ${total}, so x = ${ans} (not ${total - p[1]}: then the difference would only be ${total - 2 * (total - p[1])}).`, `Si el más barato cuesta x, el otro cuesta x + ${p[1]}. Juntos: 2x + ${p[1]} = ${total}, así que x = ${ans} (no ${total - p[1]}: así la diferencia sería solo ${total - 2 * (total - p[1])}).`); }
    case "fence": return say(lang, `${p[0]} ÷ ${p[1]} = ${p[0] / p[1]} gaps between posts, and a straight fence has one more post than gaps: ${ans}.`, `${p[0]} ÷ ${p[1]} = ${p[0] / p[1]} espacios entre postes, y un alambrado recto tiene un poste más que espacios: ${ans}.`);
    case "socks": return say(lang, "There are only two colours, so among any 3 socks two must be the same colour. The numbers of socks don't matter.", "Hay solo dos colores, así que entre 3 medias cualesquiera dos tienen que ser del mismo color. La cantidad de medias no importa.");
  }
  return "";
}
defGen({
  id: "crt", sec: "EXI", a: 1.3, k: 0, minMs: 2500, maxMs: 70000,
  make(d, r, ctx) {
    const pool = CRT.filter((c) => c.tier === tierOf(d));
    const c = pool[pickSeen(r, ctx, pool.map((c) => "crt:" + c.id))];
    const { p } = c.make(r);
    return mkItem(this, d, { display: { text: c.text[ctx.lang](p) }, key: { t: "num", v: c.ans(p) }, meta: { id: c.id, p }, why: crtWhy(c.id, p, c.ans(p), ctx.lang) });
  },
});

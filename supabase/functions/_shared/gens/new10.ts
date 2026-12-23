// New question types, 2026-12-22 (gv 10: packs that can draw them send it; engine.ts SEC_GENS_ADDED).
// Every one is built from a rule or a table and solved again, from the text the player reads, by
// _tests/validate/new10.ts. Most share one plain view: display { text, q, options }.
import { type Ctx, defGen, type GenDef, type Lang, mkItem, pickSeen, say } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { fill, PEOPLE } from "./exi_rules.ts";
import { capFirst, CLUE_BANK, clueItem, type Mc, sayCount, sayEndItem } from "./lin3.ts";
import { tierOf } from "./tier.ts";

type Opts = { display: Record<string, unknown>; why: string; meta?: Record<string, unknown> };
function mc(g: GenDef, d: number, r: Rng, ans: string, wrong: string[], o: Opts) {
  const options = r.shuffle([ans, ...wrong]);
  return mkItem(g, d, { k: options.length, display: { ...o.display, options }, key: { t: "idx", v: options.indexOf(ans) }, meta: { ans, ...o.meta }, why: o.why });
}
const bankPick = (r: Rng, ctx: Ctx, id: string, n: number) => pickSeen(r, ctx, Array.from({ length: n }, (_, i) => `${id}+${i}`));

/* ================= LOG ================= */
/** setcount: two overlapping groups. [do A, do B] in both languages. */
export const HOBBIES: Record<Lang, [string, string][]> = {
  en: [["play chess", "sing"], ["swim", "ski"], ["have a cat", "have a dog"], ["speak French", "speak German"], ["like tea", "like coffee"], ["paint", "dance"], ["ride a bike", "skate"], ["read comics", "read novels"], ["play the guitar", "play the piano"], ["take the bus", "take the train"]],
  es: [["juegan al ajedrez", "cantan"], ["nadan", "esquían"], ["tienen un gato", "tienen un perro"], ["hablan francés", "hablan alemán"], ["toman té", "toman café"], ["pintan", "bailan"], ["andan en bici", "patinan"], ["leen historietas", "leen novelas"], ["tocan la guitarra", "tocan el piano"], ["viajan en colectivo", "viajan en tren"]],
};
defGen({
  id: "setcount", sec: "LOG", a: 1.4, k: 0, minMs: 3000, maxMs: 90000,
  make(d, r, ctx) {
    const t = tierOf(d), m = [10, 20, 30][t], A = r.int(2, m), B = r.int(2, m), both = r.int(1, Math.max(1, Math.floor(m / 2))), none = r.int(1, m);
    const [a, b] = HOBBIES[ctx.lang][bankPick(r, ctx, "sc", HOBBIES[ctx.lang].length)], a2 = A + both, b2 = B + both, tot = A + B + both + none;
    const kind = r.pick([["onlya", "either"], ["neither", "either"], ["both", "one", "neither"]][t]);
    const en = `In a group of ${tot} people, ${a2} ${a} and ${b2} ${b}.`, es = `En un grupo de ${tot} personas, ${a2} ${a} y ${b2} ${b}.`;
    const both2 = say(ctx.lang, ` ${both} of them ${both === 1 ? "does" : "do"} both.`, ` En los dos casos a la vez hay ${both}.`), none2 = say(ctx.lang, ` ${none} ${none === 1 ? "does" : "do"} neither.`, ` En ninguno de los dos casos hay ${none}.`);
    const Q: Record<string, [string, string, string, number, string, string]> = {
      onlya: [both2, `How many ${a} but don't ${b}?`, `De las que ${a}, ¿cuántas no ${b}?`, A, `${a2} − ${both} = ${A}: take away the ones who do both.`, `${a2} − ${both} = ${A}: hay que restar las que están en los dos casos.`],
      either: [both2, "How many do at least one of the two?", "¿Cuántas están en al menos uno de los dos casos?", A + B + both, `${a2} + ${b2} counts the ${both} who do both twice: ${a2} + ${b2} − ${both} = ${A + B + both}.`, `${a2} + ${b2} cuenta dos veces a las ${both} que están en los dos: ${a2} + ${b2} − ${both} = ${A + B + both}.`],
      neither: [both2, "How many do neither?", "¿Cuántas no están en ninguno de los dos casos?", none, `At least one: ${a2} + ${b2} − ${both} = ${A + B + both}. The rest: ${tot} − ${A + B + both} = ${none}.`, `En al menos uno: ${a2} + ${b2} − ${both} = ${A + B + both}. El resto: ${tot} − ${A + B + both} = ${none}.`],
      both: [none2, "How many do both?", "¿Cuántas están en los dos casos?", both, `${tot} − ${none} = ${tot - none} do at least one. ${a2} + ${b2} = ${a2 + b2} is ${both} too many, because those are counted twice.`, `${tot} − ${none} = ${tot - none} están en al menos uno. ${a2} + ${b2} = ${a2 + b2} se pasa por ${both}, porque esas se cuentan dos veces.`],
      one: [none2, "How many do exactly one of the two?", "¿Cuántas están en uno solo de los dos casos?", A + B, `${tot} − ${none} = ${tot - none} do at least one, and ${a2} + ${b2} − ${tot - none} = ${both} do both. Exactly one: ${tot - none} − ${both} = ${A + B}.`, `${tot} − ${none} = ${tot - none} están en al menos uno, y ${a2} + ${b2} − ${tot - none} = ${both} están en los dos. En uno solo: ${tot - none} − ${both} = ${A + B}.`],
    };
    const [more, qe, qs, ans, we, ws] = Q[kind];
    return mkItem(this, d, { display: { text: say(ctx.lang, en, es) + more, q: say(ctx.lang, qe, qs) }, key: { t: "num", v: ans }, meta: { kind }, why: say(ctx.lang, we, ws) });
  },
});
export const DAYS: Record<Lang, string[]> = { en: "Monday Tuesday Wednesday Thursday Friday Saturday Sunday".split(" "), es: "lunes martes miércoles jueves viernes sábado domingo".split(" ") };
/** [name, days from today] */
export const NEAR_DAYS: Record<Lang, [string, number][]> = {
  en: [["The day before yesterday", -2], ["Yesterday", -1], ["Today", 0], ["Tomorrow", 1], ["The day after tomorrow", 2]],
  es: [["Anteayer", -2], ["Ayer", -1], ["Hoy", 0], ["Mañana", 1], ["Pasado mañana", 2]],
};
defGen({
  id: "calendar", sec: "LOG", a: 1.3, k: 4, minMs: 2000, maxMs: 60000,
  make(d, r, ctx) {
    const t = tierOf(d), es = ctx.lang === "es", D = DAYS[ctx.lang], today = r.int(0, 6), back = t > 0 && r.chance(.5);
    const n = t === 0 ? r.int(2, 13) : t === 1 ? r.int(9, 45) : r.int(16, 99), [ref, off] = t < 2 ? NEAR_DAYS[ctx.lang][2] : r.pick(NEAR_DAYS[ctx.lang].filter((x) => x[1]));
    const mod = (x: number) => ((x % 7) + 7) % 7, is = off < 0 ? (es ? "fue" : "was") : off > 0 ? (es ? "va a ser" : "will be") : es ? "es" : "is";
    const ans = D[mod(today + (back ? -n : n))], named = D[mod(today + off)], rest = n % 7;
    const text = `${ref} ${is} ${named}.`, q = back ? say(ctx.lang, `What day was it ${n} days ago, counting from today?`, `¿Qué día fue hace ${n} días, contando desde hoy?`) : say(ctx.lang, `What day will it be ${n} days from today?`, `¿Qué día va a ser dentro de ${n} días, contando desde hoy?`);
    const near = [1, -1, 2, -2, 3, 0].map((k) => D[mod(today + (back ? -n : n) + k)]).filter((x) => x !== ans);
    return mc(this, d, r, ans, [...new Set(near)].slice(0, 3), { display: { text, q }, why: say(ctx.lang, `Today is ${D[today]}. Whole weeks don't change the day: ${n} = ${Math.floor(n / 7)} × 7 + ${rest}. So go ${rest} ${rest === 1 ? "day" : "days"} ${back ? "back" : "on"}: ${ans}.`, `Hoy es ${D[today]}. Las semanas enteras no cambian el día: ${n} = ${Math.floor(n / 7)} × 7 + ${rest}. Así que son ${rest} ${rest === 1 ? "día" : "días"} hacia ${back ? "atrás" : "adelante"}: ${ans}.`) });
  },
});

/* ================= SPA ================= */
const clock = (t: number) => { const m = ((t % 720) + 720) % 720, h = Math.floor(m / 60) || 12; return `${h}:${String(m % 60).padStart(2, "0")}`; };
defGen({ // the client draws a clock without numbers whose hands stand at `shown` minutes past 12
  id: "clockmirror", sec: "SPA", a: 1.3, k: 4, minMs: 2000, maxMs: 60000,
  make(d, r, ctx) {
    const step = [30, 15, 5][tierOf(d)];
    let t = 0;
    while (t % 360 === 0) t = r.int(1, 720 / step - 1) * step;
    // from the medium level on, sometimes "and in 40 minutes?"
    const add = d > 3 && r.chance(.6) ? r.int(1, 11) * 5 : 0, shown = 720 - t, ans = clock(t + add), wrong: string[] = [];
    for (const x of [shown + add, t + add + 60, ...(add ? [t, t - add] : []), 360 - t, t + add - 60, t + add + 30, t + add + 360]) { const c = clock(x); if (c !== ans && !wrong.includes(c) && wrong.length < 3) wrong.push(c); }
    return mc(this, d, r, ans, wrong, { display: { shown, q: add ? say(ctx.lang, `This clock is seen in a mirror. What time will it really be in ${add} minutes?`, `Este reloj se ve en un espejo. ¿Qué hora va a ser de verdad dentro de ${add} minutos?`) : say(ctx.lang, "This clock is seen in a mirror. What time is it really?", "Este reloj se ve en un espejo. ¿Qué hora es de verdad?") }, why: say(ctx.lang, `A mirror swaps left and right, so every hand is as far on the other side of 12. The clock seems to say ${clock(shown)}; the real time is 12:00 minus that: ${clock(t)}.${add ? ` Plus ${add} minutes: ${ans}.` : ""}`, `El espejo cambia izquierda por derecha, así que cada aguja está igual de lejos del 12 pero del otro lado. Parece que marca las ${clock(shown)}; la hora real es 12:00 menos eso: ${clock(t)}.${add ? ` Más ${add} minutos: ${ans}.` : ""}`) });
  },
});
/** Words of one step; `rel` ones depend on where the walker faces. */
export const STEP: Record<Lang, { abs: string[]; fwd: string; right: string; left: string }> = {
  en: { abs: ["{n} up", "{n} right", "{n} down", "{n} left"], fwd: "{n} forward", right: "turn right", left: "turn left" },
  es: { abs: ["{n} arriba", "{n} a la derecha", "{n} abajo", "{n} a la izquierda"], fwd: "{n} adelante", right: "girá a la derecha", left: "girá a la izquierda" },
};
defGen({ // a 6 x 6 board, columns A-F, rows 1-6 from the top; the client draws it with the start (and the arrow)
  id: "gridwalk", sec: "SPA", a: 1.3, k: 4, minMs: 2500, maxMs: 70000,
  make(d, r, ctx) {
    const N = 6, t = tierOf(d), S = STEP[ctx.lang], DX = [0, 1, 0, -1], DY = [-1, 0, 1, 0], cell = (x: number, y: number) => "ABCDEF"[x] + (y + 1);
    for (let tries = 0; tries < 300; tries++) {
      const x0 = r.int(0, 5), y0 = r.int(0, 5), dir0 = r.int(0, 3), steps: string[] = [], want = [2, 4, 3][t] + (d % 3 === 0 ? 1 : 0);
      let x = x0, y = y0, dir = dir0, last = -1, ok = true;
      for (let i = 0; i < want && ok; i++) {
        const k = r.int(1, t === 0 ? 3 : 4);
        if (t < 2) { let a = r.int(0, 3); while (a === last || a === (last + 2) % 4 && last >= 0) a = r.int(0, 3); last = a; steps.push(S.abs[a].replace("{n}", String(k))); x += DX[a] * k; y += DY[a] * k; }
        else { if (i || r.chance(.5)) { const right = r.chance(.5); steps.push(right ? S.right : S.left); dir = (dir + (right ? 1 : 3)) % 4; } steps.push(S.fwd.replace("{n}", String(k))); x += DX[dir] * k; y += DY[dir] * k; }
        ok = x >= 0 && x < N && y >= 0 && y < N;
      }
      if (!ok || (x === x0 && y === y0)) continue;
      const wrong = r.shuffle([[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]).map(([a, b]) => [x + a, y + b]).filter(([a, b]) => a >= 0 && a < N && b >= 0 && b < N && (a !== x0 || b !== y0)).slice(0, 3).map(([a, b]) => cell(a, b));
      if (wrong.length < 3) continue;
      return mc(this, d, r, cell(x, y), wrong, { display: { n: N, start: [x0, y0], dir: t === 2 ? dir0 : -1, text: (t === 2 ? say(ctx.lang, "Start at the arrow, facing the way it points. ", "Empezá en la flecha, mirando hacia donde apunta. ") : say(ctx.lang, "Start at the dot. ", "Empezá en el punto. ")) + capFirst(steps.join(", ")) + "." }, why: say(ctx.lang, `Start at ${cell(x0, y0)} and follow one step at a time${t === 2 ? ", turning the arrow as you go" : ""}: you end on ${cell(x, y)}.`, `Empezá en ${cell(x0, y0)} y seguí de a un paso${t === 2 ? ", girando la flecha a medida que avanzás" : ""}: terminás en ${cell(x, y)}.`) });
    }
    return null;
  },
});

/* ================= LIN ================= */
function lin(g: GenDef, d: number, r: Rng, m: Mc) { return mc(g, d, r, m.ans, m.wrong, { display: m.display, why: m.why, meta: m.meta }); }
defGen({ id: "sayend", sec: "LIN", a: 1.2, k: 4, minMs: 1500, maxMs: 50000, make(d, r, ctx) { return lin(this, d, r, sayEndItem(r, ctx.lang, bankPick(r, ctx, "se", sayCount(ctx.lang)))); } });
defGen({ id: "clues", sec: "LIN", a: 1.2, k: 4, minMs: 1500, maxMs: 50000, make(d, r, ctx) { return lin(this, d, r, clueItem(r, ctx.lang, bankPick(r, ctx, "cl", CLUE_BANK[ctx.lang].length))); } });

/* ================= MUS ================= */
defGen({
  id: "highest", sec: "MUS", a: 1.2, k: 4, minMs: 300, maxMs: 30000,
  make(d, r, ctx) {
    const n = [3, 3, 4, 4, 4, 5, 5, 5, 6, 6][d - 1], gap = [6, 5, 4, 4, 3, 3, 2, 2, 1, 1][d - 1], high = r.chance(.5), at = r.int(0, n - 1), top = r.int(66, 72);
    const notes: number[] = [];
    // the asked note beats every other by `gap` semitones or more, and one of them by exactly that
    const near = r.pick(Array.from({ length: n }, (_, i) => i).filter((i) => i !== at));
    for (let i = 0; i < n; i++) { const below = i === at ? 0 : i === near ? gap : gap + r.int(0, 7); notes.push(top + (high ? -below : below - 8)); }
    return mkItem(this, d, { k: n, deferTimer: true, display: { notes, ask: high ? "high" : "low" }, key: { t: "idx", v: at }, why: say(ctx.lang, `Note ${at + 1} was the ${high ? "highest" : "lowest"}. The closest one, note ${near + 1}, was ${gap} semitone${gap === 1 ? "" : "s"} ${high ? "lower" : "higher"}.`, `La nota ${at + 1} era la más ${high ? "aguda" : "grave"}. La más parecida, la ${near + 1}, estaba ${gap} semitono${gap === 1 ? "" : "s"} más ${high ? "abajo" : "arriba"}.`) });
  },
});
defGen({
  id: "notecount", sec: "MUS", a: 1.2, k: 4, minMs: 300, maxMs: 30000,
  make(d, r, ctx) {
    const n = r.int(...([[3, 5], [4, 6], [4, 7], [5, 8], [5, 9], [6, 10], [7, 11], [7, 12], [8, 13], [9, 14]] as [number, number][])[d - 1]), step = [.4, .36, .32, .28, .25, .22, .2, .18, .16, .15][d - 1];
    const notes = [r.int(60, 72)];
    while (notes.length < n) { const x = notes[notes.length - 1] + r.pick([-4, -3, -2, -1, 1, 2, 3, 4]); if (x >= 57 && x <= 79) notes.push(x); }
    const at = r.int(0, 3), options = [0, 1, 2, 3].map((i) => String(n - at + i)); // in order, the answer in any place
    if (n - at < 1) return this.make(d, r, ctx);
    return mkItem(this, d, { deferTimer: true, display: { notes, step, options }, key: { t: "idx", v: at }, meta: { ans: String(n) }, why: say(ctx.lang, `There were ${n} notes. Counting in groups of two or three helps when they come fast.`, `Eran ${n} notas. Contar de a dos o de a tres ayuda cuando van rápido.`) });
  },
});

/* ================= NAT ================= */
/** "en|es|kind|legs|flies|lives in water|food p / m|lays eggs"; "?" = not clear-cut: never used with that clue. */
export const ANIMALS = `lion|león|mammal|4|n|n|m|n
cow|vaca|mammal|4|n|n|p|n
horse|caballo|mammal|4|n|n|p|n
rabbit|conejo|mammal|4|n|n|p|n
elephant|elefante|mammal|4|n|n|p|n
giraffe|jirafa|mammal|4|n|n|p|n
wolf|lobo|mammal|4|n|n|m|n
tiger|tigre|mammal|4|n|n|m|n
sheep|oveja|mammal|4|n|n|p|n
zebra|cebra|mammal|4|n|n|p|n
camel|camello|mammal|4|n|n|p|n
kangaroo|canguro|mammal|?|n|n|p|n
bat|murciélago|mammal|?|y|n|?|n
dolphin|delfín|mammal|0|n|y|m|n
whale|ballena|mammal|0|n|y|m|n
eagle|águila|bird|2|y|n|m|y
owl|lechuza|bird|2|y|n|m|y
pigeon|paloma|bird|2|y|n|p|y
parrot|loro|bird|2|y|n|p|y
swallow|golondrina|bird|2|y|n|m|y
penguin|pingüino|bird|2|n|?|m|y
ostrich|avestruz|bird|2|n|n|?|y
crocodile|cocodrilo|reptile|4|n|?|m|y
iguana|iguana|reptile|4|n|n|p|y
tortoise|tortuga de tierra|reptile|4|n|n|p|y
cobra|cobra|reptile|0|n|n|m|y
frog|rana|amphibian|4|n|?|m|y
toad|sapo|amphibian|4|n|n|m|y
salmon|salmón|fish|0|n|y|m|y
tuna|atún|fish|0|n|y|m|y
trout|trucha|fish|0|n|y|m|y
seahorse|caballito de mar|fish|0|n|y|m|y
bee|abeja|insect|6|y|n|p|y
butterfly|mariposa|insect|6|y|n|p|y
ladybird|vaquita de San Antonio|insect|6|y|n|m|y
dragonfly|libélula|insect|6|y|n|m|y
flea|pulga|insect|6|n|n|?|y
spider|araña|arachnid|8|n|n|m|y
octopus|pulpo|mollusc|?|n|y|m|y
goat|cabra|mammal|4|n|n|p|n
deer|ciervo|mammal|4|n|n|p|n
donkey|burro|mammal|4|n|n|p|n
leopard|leopardo|mammal|4|n|n|m|n
vulture|buitre|bird|2|y|n|m|y
sardine|sardina|fish|0|n|y|m|y
moth|polilla|insect|6|y|n|p|y
scorpion|escorpión|arachnid|8|n|n|m|n
snail|caracol de jardín|mollusc|?|n|n|p|y`.split("\n").map((x) => x.split("|"));
export const KIND_TXT: Record<string, [string, string]> = { mammal: ["It is a mammal", "Es un mamífero"], bird: ["It is a bird", "Es un ave"], reptile: ["It is a reptile", "Es un reptil"], amphibian: ["It is an amphibian", "Es un anfibio"], fish: ["It is a fish", "Es un pez"], insect: ["It is an insect", "Es un insecto"] };
/** [column, value, en, es] */
export const FACTS: [number, string, string, string][] = [
  [3, "0", "It has no legs", "No tiene patas"], [3, "2", "It has two legs", "Tiene dos patas"], [3, "4", "It has four legs", "Tiene cuatro patas"], [3, "6", "It has six legs", "Tiene seis patas"], [3, "8", "It has eight legs", "Tiene ocho patas"],
  [4, "y", "It can fly", "Puede volar"], [4, "n", "It can't fly", "No puede volar"], [5, "y", "It lives in water", "Vive en el agua"], [5, "n", "It lives on land", "Vive en tierra"],
  [6, "p", "It feeds on plants", "Come plantas"], [6, "m", "It feeds on other animals", "Come otros animales"], [7, "y", "It lays eggs", "Pone huevos"], [7, "n", "It doesn't lay eggs", "No pone huevos"],
  ...Object.entries(KIND_TXT).map(([k, [en, es]]): [number, string, string, string] => [2, k, en, es]),
];
defGen({
  id: "animalq", sec: "NAT", a: 1.2, k: 4, minMs: 2000, maxMs: 60000,
  make(d, r, ctx) {
    const nm = ctx.lang === "es" ? 1 : 0, t = tierOf(d), n = [2, 2, 3][t];
    for (let tries = 0; tries < 400; tries++) {
      const a = ANIMALS[bankPick(r, ctx, "aq", ANIMALS.length)], cl = r.shuffle(FACTS.filter((f) => a[f[0]] === f[1])).filter((f, i, all) => all.findIndex((x) => x[0] === f[0]) === i).slice(0, n);
      if (cl.length < n) continue;
      const known = ANIMALS.filter((x) => x !== a && cl.every((f) => x[f[0]] !== "?")), miss = (x: string[]) => cl.filter((f) => x[f[0]] !== f[1]).length;
      const wrong = r.shuffle(known.filter((x) => miss(x) > 0)).sort((x, y) => (t ? miss(x) - miss(y) : 0)).slice(0, 3);
      // every clue is needed: each rules out one of the wrong animals (easy level: at least all are ruled out)
      if (wrong.length < 3 || (t && !cl.every((f) => wrong.some((x) => x[f[0]] !== f[1])))) continue;
      const txt = cl.map((f) => f[2 + nm]);
      return mc(this, d, r, capFirst(a[nm]), wrong.map((x) => capFirst(x[nm])), { display: { text: txt.join(". ") + ".", q: say(ctx.lang, "Which animal is it?", "¿Qué animal es?") },
        why: say(ctx.lang, `Only the ${a[0]} fits every clue. ${wrong.map((x) => `The ${x[0]} fails “${cl.find((f) => x[f[0]] !== f[1])![2]}”`).join(". ")}.`, `“${capFirst(a[1])}” es la única opción que cumple todas las pistas. ${wrong.map((x) => `“${capFirst(x[1])}” no cumple “${cl.find((f) => x[f[0]] !== f[1])![3]}”`).join(". ")}.`) });
    }
    return null;
  },
});
/** Creature features (nat.ts: body, colour, pattern, legs, eyes, antennae, tail): [index, value, en, es] */
export const FEAT: [number, number, string, string][] = [[0, 0, "a round body", "el cuerpo redondo"], [0, 1, "a tall body", "el cuerpo alto"], [0, 2, "a wide body", "el cuerpo ancho"], [2, 1, "spots", "manchas"], [2, 2, "stripes", "rayas"], [3, 0, "2 legs", "2 patas"], [3, 1, "4 legs", "4 patas"], [3, 2, "6 legs", "6 patas"], [4, 0, "1 eye", "1 ojo"], [4, 1, "2 eyes", "2 ojos"], [4, 2, "3 eyes", "3 ojos"], [5, 1, "antennae", "antenas"], [6, 1, "a tail", "cola"]];
defGen({
  id: "traitfit", sec: "NAT", a: 1.2, k: 4, minMs: 2000, maxMs: 60000,
  make(d, r, ctx) {
    const i = ctx.lang === "es" ? 3 : 2, name = r.pick(["Zib", "Bok", "Mux", "Tav", "Pim", "Rul"]), form = d <= 3 ? "and" : d <= 7 ? "andnot" : r.pick(["ifthen", "xor"]);
    const make = () => [r.int(0, 2), r.int(0, 2), r.int(0, 2), r.int(0, 2), r.int(0, 2), r.int(0, 1), r.int(0, 1)];
    for (let tries = 0; tries < 400; tries++) {
      const [A, B] = r.shuffle(FEAT).slice(0, 2);
      if (A[0] === B[0]) continue;
      const has = (x: number[], f: typeof A) => x[f[0]] === f[1], fits = (x: number[]) => ({ and: has(x, A) && has(x, B), andnot: has(x, A) && !has(x, B), ifthen: !has(x, A) || has(x, B), xor: has(x, A) !== has(x, B) } as Record<string, boolean>)[form];
      const four = [make(), make(), make(), make()], yes = four.map((_, k) => k).filter((k) => fits(four[k]));
      if (yes.length !== 1 || new Set(four.map((x) => x.join())).size < 4) continue;
      // no wrong one that misses everything: each shares at least one of the two features' states
      if (form.startsWith("and") && four.filter((x) => !has(x, A) && has(x, B) === (form === "andnot")).length > 1) continue;
      const text = ({
        and: say(ctx.lang, `Every ${name} has ${A[i]} and ${B[i]}.`, `Todos los ${name} tienen ${A[i]} y ${B[i]}.`),
        andnot: say(ctx.lang, `Every ${name} has ${A[i]}, and no ${name} has ${B[i]}.`, `Todos los ${name} tienen ${A[i]}, y ningún ${name} tiene ${B[i]}.`),
        ifthen: say(ctx.lang, `If a ${name} has ${A[i]}, it also has ${B[i]}.`, `Si un ${name} tiene ${A[i]}, también tiene ${B[i]}.`),
        xor: say(ctx.lang, `Every ${name} has ${A[i]} or ${B[i]}, but never both.`, `Todos los ${name} tienen ${A[i]} o ${B[i]}, pero nunca las dos cosas.`),
      } as Record<string, string>)[form];
      const okWhy = form === "ifthen" && !has(four[yes[0]], A) ? say(ctx.lang, `It doesn't have ${A[i]}, so the rule asks nothing of it. The others have ${A[i]} without ${B[i]}.`, `No tiene ${A[i]}, así que la regla no le pide nada. Los demás tienen ${A[i]} sin tener ${B[i]}.`) : say(ctx.lang, "Check both parts of the rule on each creature: the other three break one of them.", "Revisá las dos partes de la regla en cada criatura: las otras tres no cumplen alguna.");
      return mkItem(this, d, { display: { text, q: say(ctx.lang, `Which one could be a ${name}?`, `¿Cuál puede ser un ${name}?`), creatures: four }, key: { t: "idx", v: yes[0] }, meta: { form, A: A.slice(0, 2), B: B.slice(0, 2) }, why: okWhy });
    }
    return null;
  },
});

/* ================= KIN ================= */
defGen({ // sends (time held − target) in ms
  id: "hold", sec: "KIN", a: 1.2, k: 0, minMs: 0, maxMs: 25000,
  make(d, r, ctx) {
    const ms = r.int(15, d <= 4 ? 35 : 60) * 100, tol = Math.round([420, 370, 320, 280, 240, 210, 180, 150, 125, 100][d - 1] * (0.6 + ms / 7500)), s = say(ctx.lang, String(ms / 1000), String(ms / 1000).replace(".", ","));
    return mkItem(this, d, { deferTimer: true, noTimerBar: true, display: { ms, tol, text: s }, key: { t: "tol", v: tol }, why: say(ctx.lang, `You had to hold for ${s} seconds, give or take ${tol} ms, with no clock to look at. Counting “one thousand and one…” keeps a steady second.`, `Había que mantener apretado ${s} segundos, con ${tol} ms de margen, sin reloj a la vista. Contar “mil uno, mil dos…” ayuda a llevar los segundos.`) });
  },
});
defGen({ // the middle arrow decides; the ones around it may point the other way. Sends the number of mistakes.
  id: "arrows", sec: "KIN", a: 1.2, k: 0, minMs: 0, maxMs: 60000,
  make(d, r, ctx) {
    const n = 8 + Math.floor(d / 2), window = [1900, 1700, 1500, 1350, 1200, 1050, 950, 850, 760, 680][d - 1], clash = .2 + d * .05;
    const trials = Array.from({ length: n }, () => ({ m: r.chance(.5) ? "l" : "r", clash: r.chance(clash), wait: r.int(350, 800) }));
    return mkItem(this, d, { deferTimer: true, noTimerBar: true, display: { trials, window }, key: { t: "le", v: 1 }, why: say(ctx.lang, `Only the arrow in the middle counts. ${n} rows, ${window} ms for each, and at most 1 mistake (a wrong side or too late).`, `Solo cuenta la flecha del medio. ${n} filas, ${window} ms para cada una y como mucho 1 error (el lado equivocado o tarde).`) });
  },
});

/* ================= INT ================= */
/** "gift|what it is about|what may be a problem" */
export const GIFTS: Record<Lang, string[]> = {
  en: `a drum kit|music|noisy,big\na trumpet|music|noisy\na concert ticket|music|crowd,out\na music box|music|\na headphone set|music|\na football|sport|out\na yoga mat|sport|\na skipping rope|sport|\na stadium ticket|sport|crowd,out\na tennis racket|sport|out\na bird book|animals,reading|\na zoo ticket|animals|crowd,out\na goldfish tank|animals|big,care\na cat calendar|animals|\na puppy|animals|care,noisy\na cookbook|cooking,reading|\na chocolate-making set|cooking|sweet\na big mixer|cooking|big,noisy\na spice box|cooking|\na cake tin with a cake in it|cooking|sweet\na novel|reading|\na heavy encyclopedia set|reading|big\na bookmark|reading|\na rose bush|plants|care,out,big\na cactus|plants|\na box of seeds|plants|care\na drawing of ferns|plants,art|\na box of paints|art|\na big easel|art|big\na museum ticket|art|out,crowd\na pencil set|art|`.split("\n"),
  es: `una batería|music|noisy,big\nuna trompeta|music|noisy\nuna entrada para un recital|music|crowd,out\nuna cajita de música|music|\nunos auriculares|music|\nuna pelota de fútbol|sport|out\nuna colchoneta de yoga|sport|\nuna soga de saltar|sport|\nuna entrada para la cancha|sport|crowd,out\nuna raqueta de tenis|sport|out\nun libro de aves|animals,reading|\nuna entrada para el zoológico|animals|crowd,out\nuna pecera con peces|animals|big,care\nun almanaque de gatos|animals|\nun cachorro|animals|care,noisy\nun libro de recetas|cooking,reading|\nun equipo para hacer bombones|cooking|sweet\nuna batidora enorme|cooking|big,noisy\nuna caja de especias|cooking|\nuna tortera con una torta adentro|cooking|sweet\nuna novela|reading|\nuna enciclopedia de veinte tomos|reading|big\nun señalador|reading|\nun rosal|plants|care,out,big\nun cactus|plants|\nuna caja de semillas|plants|care\nun dibujo de helechos|plants,art|\nuna caja de pinturas|art|\nun atril enorme|art|big\nuna entrada para el museo|art|out,crowd\nunos lápices de dibujo|art|`.split("\n"),
};
export const LIKES: Record<string, [string, string]> = { music: ["{N} loves music", "A {N} le encanta la música"], sport: ["{N} loves sport", "A {N} le encanta el deporte"], animals: ["{N} loves animals", "A {N} le encantan los animales"], cooking: ["{N} loves cooking", "A {N} le encanta cocinar"], reading: ["{N} loves reading", "A {N} le encanta leer"], plants: ["{N} loves plants", "A {N} le encantan las plantas"], art: ["{N} loves art", "A {N} le encanta el arte"] };
export const LIMITS: Record<string, [string, string]> = { noisy: ["the walls at home are thin and the neighbours complain about any noise", "en su casa se oye todo y los vecinos se quejan de cualquier ruido"], big: ["there is no room left at home for anything large", "en su casa ya no entra nada grande"], crowd: ["crowds make {N} panic", "las multitudes le dan pánico"], sweet: ["{N} can't eat sugar", "no puede comer azúcar"], care: ["{N} is away for months and can't look after anything", "viaja durante meses y no puede cuidar nada"], out: ["{N} can't leave the house this year", "este año no puede salir de su casa"] };
defGen({
  id: "gift", sec: "INT", a: 1.2, k: 4, minMs: 2500, maxMs: 70000,
  make(d, r, ctx) {
    const es = ctx.lang === "es" ? 1 : 0, G = GIFTS[ctx.lang].map((x) => { const [n, l, p] = x.split("|"); return { n, l: l.split(","), p: p.split(",").filter(Boolean) }; }), nLim = [1, 1, 2][tierOf(d)];
    for (let tries = 0; tries < 300; tries++) {
      const like = r.pick(Object.keys(LIKES)), lim = r.shuffle(Object.keys(LIMITS)).slice(0, nLim), ok = (g: (typeof G)[0]) => g.l.includes(like) && !g.p.some((x) => lim.includes(x));
      const good = G.filter(ok), trap = G.filter((g) => g.l.includes(like) && !ok(g)), off = G.filter((g) => !g.l.includes(like) && !g.p.some((x) => lim.includes(x)));
      if (!good.length || trap.length < (d <= 3 ? 1 : 2) || !lim.every((x) => trap.some((g) => g.p.includes(x)))) continue;
      const a = r.pick(good), wrong = r.shuffle(trap).slice(0, 2);
      while (wrong.length < 3) { const g = r.pick(off); if (!wrong.includes(g)) wrong.push(g); }
      const names = r.shuffle(PEOPLE[ctx.lang]), f = (s: string) => fill(r, ctx.lang, s, names), text = f(`${LIKES[like][es]}, ${say(ctx.lang, "but", "pero")} ${lim.map((x) => LIMITS[x][es]).join(say(ctx.lang, ", and ", ", y "))}.`);
      return mc(this, d, r, capFirst(a.n), wrong.map((g) => capFirst(g.n)), { display: { text, q: say(ctx.lang, `Which present suits ${names[0]} best?`, `¿Qué regalo le conviene más a ${names[0]}?`) }, meta: { like, lim }, why: say(ctx.lang, `It has to match what ${names[0]} loves and cause no trouble at home. Only “${a.n}” does both.`, `Tiene que ver con lo que le gusta a ${names[0]} y no traerle problemas. Solo “${a.n}” cumple las dos cosas.`) });
    }
    return null;
  },
});
/** Same feeling, three strengths: "feeling (en noun / es noun)|weak|middle|strong". */
export const LADDERS: Record<Lang, string[]> = {
  en: `anger|irked,a bit annoyed,slightly put out|angry,cross,mad|furious,enraged,livid,seething
fear|uneasy,a little nervous,wary|scared,afraid,frightened|terrified,petrified,horrified,panic-stricken
joy|pleased,content,glad|happy,cheerful,joyful|ecstatic,overjoyed,elated,euphoric
sadness|a bit down,wistful,a little blue|sad,unhappy,sorrowful|devastated,heartbroken,inconsolable,grief-stricken
surprise|a little surprised,mildly puzzled,slightly taken aback|surprised,startled,taken by surprise|astounded,flabbergasted,thunderstruck,dumbstruck
tiredness|a bit sleepy,slightly weary,a little drowsy|tired,sleepy,worn|exhausted,drained,shattered,dead on your feet
dislike|not keen,unimpressed,a bit put off|displeased,averse,hostile|disgusted,revolted,repulsed,sickened
interest|mildly curious,vaguely interested,slightly intrigued|interested,curious,intrigued|fascinated,enthralled,spellbound,obsessed`.split("\n"),
  es: `el enojo|un poco de fastidio,una leve molestia,cierta incomodidad|enojo,bronca,disgusto|furia,ira,cólera,rabia ciega
el miedo|cierta inquietud,un poco de nervios,un leve recelo|miedo,temor,susto|terror,pánico,pavor,espanto
la alegría|cierto agrado,una leve satisfacción,un poco de contento|alegría,felicidad,contento|euforia,éxtasis,júbilo desbordante,felicidad absoluta
la tristeza|un poco de melancolía,un leve bajón,cierta nostalgia|tristeza,pena,congoja|desolación,desconsuelo total,una angustia insoportable,el corazón destrozado
la sorpresa|una leve extrañeza,un poco de sorpresa,cierto desconcierto|sorpresa,asombro,extrañeza|estupefacción,conmoción total,un asombro absoluto,quedarse sin habla
el cansancio|un poco de sueño,una leve pesadez,cierta flojera|cansancio,sueño,fatiga|agotamiento total,extenuación,no poder ni moverse,quedarse sin fuerzas
el rechazo|poco entusiasmo,cierta antipatía,un leve desagrado|desagrado,rechazo,antipatía|asco,repugnancia,odio,aborrecimiento
el interés|una leve curiosidad,un poco de interés,cierta intriga|interés,curiosidad,intriga|fascinación,obsesión,pasión absoluta,un interés devorador`.split("\n"),
};
defGen({
  id: "strongest", sec: "INT", a: 1.1, k: 4, minMs: 1200, maxMs: 40000,
  make(d, r, ctx) {
    const L = LADDERS[ctx.lang], [name, ...lv] = L[bankPick(r, ctx, "st", L.length)].split("|"), W = lv.map((x) => x.split(",")), strong = r.chance(.5);
    const ans = r.pick(W[strong ? 2 : 0]), others = d <= 3 ? [...r.shuffle(W[1]).slice(0, 1), ...r.shuffle(W[strong ? 0 : 2]).slice(0, 2)] : [...r.shuffle(W[1]).slice(0, 2), r.pick(W[strong ? 0 : 2])];
    return mc(this, d, r, capFirst(ans), others.map(capFirst), { display: { text: "", q: strong ? say(ctx.lang, `Which of these shows the STRONGEST ${name}?`, `¿Cuál de estas opciones muestra ${name} MÁS FUERTE?`) : say(ctx.lang, `Which of these shows the MILDEST ${name}?`, `¿Cuál de estas opciones muestra ${name} MÁS LEVE?`) }, why: say(ctx.lang, `From mild to strong: ${[W[0][0], W[1][0], W[2][0]].join(" → ")}. “${capFirst(ans)}” belongs at the ${strong ? "strong" : "mild"} end.`, `De más leve a más fuerte: ${[W[0][0], W[1][0], W[2][0]].join(" → ")}. “${capFirst(ans)}” va en la punta ${strong ? "más fuerte" : "más leve"}.`) });
  },
});

/* ================= EXI ================= */
type Stmt = { by: number; about: number[]; says: "lies" | "true" | "same" | "count"; n?: number };
const holds = (s: Stmt, w: boolean[]) => s.says === "lies" ? !w[s.about[0]] : s.says === "true" ? w[s.about[0]] : s.says === "same" ? w[s.about[0]] === w[s.about[1]] : w.filter((x) => !x).length === s.n;
const WORLDS = Array.from({ length: 8 }, (_, b) => [0, 1, 2].map((i) => !!(b >> i & 1)));
defGen({
  id: "liars", sec: "EXI", a: 1.5, k: 4, minMs: 3000, maxMs: 120000,
  make(d, r, ctx) {
    const t = tierOf(d), kinds = [["lies", "true"], ["lies", "true", "same"], ["lies", "same", "count"]][t] as Stmt["says"][];
    for (let tries = 0; tries < 800; tries++) {
      const st: Stmt[] = [0, 1, 2].map((by) => { const o = r.shuffle([0, 1, 2].filter((x) => x !== by)), says = r.pick(kinds); return { by, says, about: says === "same" ? o : [o[0]], n: says === "count" ? r.int(1, 2) : undefined }; });
      const fixed = t === 0 ? r.int(1, 2) : 0; // easy: "exactly n of them tell the truth"
      const ok = WORLDS.filter((w) => (!fixed || w.filter(Boolean).length === fixed) && st.every((s) => holds(s, w) === w[s.by]));
      if (ok.length !== 1 || (t === 0 && st.filter((s) => s.says === "true").length > 1)) continue;
      const N = r.shuffle(PEOPLE[ctx.lang]).slice(0, 3), and = say(ctx.lang, " and ", " y ");
      const nm = (w: boolean[]) => { const x = N.filter((_, i) => w[i]); return x.length === 0 ? say(ctx.lang, "Nobody", "Nadie") : x.length === 3 ? say(ctx.lang, "All three", "Las tres personas") : x.length === 1 ? say(ctx.lang, `Only ${x[0]}`, `Solo ${x[0]}`) : x.join(and); };
      const line = (s: Stmt) => `${N[s.by]}: “${s.says === "lies" ? say(ctx.lang, `${N[s.about[0]]} is lying.`, `${N[s.about[0]]} miente.`) : s.says === "true" ? say(ctx.lang, `${N[s.about[0]]} is telling the truth.`, `${N[s.about[0]]} dice la verdad.`) : s.says === "same" ? say(ctx.lang, `Either ${N[s.about[0]]} and ${N[s.about[1]]} are both lying, or neither is.`, `O mienten ${N[s.about[0]]} y ${N[s.about[1]]}, o no miente ninguna de esas dos personas.`) : say(ctx.lang, `Exactly ${s.n} of us three ${s.n === 1 ? "is" : "are"} lying.`, `De nosotros tres, ${s.n === 1 ? "miente exactamente 1" : "mienten exactamente 2"}.`)}”`;
      const head = fixed ? say(ctx.lang, `Exactly ${fixed} of these three ${fixed === 1 ? "tells" : "tell"} the truth. ${fixed === 1 ? "The others lie." : "The other one lies."}`, `De estas tres personas, ${fixed === 1 ? "exactamente 1 dice la verdad y las otras mienten" : "exactamente 2 dicen la verdad y la otra miente"}.`) : say(ctx.lang, "Each of these three either tells the truth or lies.", "Cada una de estas tres personas dice la verdad o miente.");
      const wrong = r.shuffle(WORLDS.filter((w) => w !== ok[0] && (!fixed || w.filter(Boolean).length === fixed))), more = r.shuffle(WORLDS.filter((w) => w !== ok[0] && !wrong.includes(w)));
      return mc(this, d, r, nm(ok[0]), [...wrong, ...more].slice(0, 3).map(nm), { display: { text: [head, ...st.map(line)].join("\n"), q: say(ctx.lang, "Who is telling the truth?", "¿Quién dice la verdad?") }, meta: { N }, why: say(ctx.lang, `Try each case: if “${nm(ok[0])}” is right, every honest line is true and every liar's line is false. Any other case makes someone honest say something false, or a liar say something true.`, `Probá cada caso: con “${nm(ok[0])}”, lo que dice quien es sincero es cierto y lo que dice quien miente es falso. En cualquier otro caso alguien sincero diría algo falso, o alguien que miente diría algo cierto.`) });
    }
    return null;
  },
});
/** "when P|P happened|P didn't happen|then Q|Q happened|Q didn't happen": P is never the only way to Q. */
export const IFS: Record<Lang, string[]> = {
  en: `it rains|It rained|It didn't rain|the match is called off|The match was called off|The match wasn't called off
{N} is ill|{N} was ill|{N} wasn't ill|{N} stays at home|{N} stayed at home|{N} didn't stay at home
the alarm rings|The alarm rang|The alarm didn't ring|the dog barks|The dog barked|The dog didn't bark
the shop has a sale|The shop had a sale|The shop didn't have a sale|{N} goes shopping|{N} went shopping|{N} didn't go shopping
the bridge is closed|The bridge was closed|The bridge wasn't closed|the bus is late|The bus was late|The bus wasn't late
{N} wins|{N} won|{N} didn't win|the band plays|The band played|The band didn't play
the oven is on|The oven was on|The oven wasn't on|the kitchen is warm|The kitchen was warm|The kitchen wasn't warm
{N} forgets the key|{N} forgot the key|{N} didn't forget the key|{N} rings the bell|{N} rang the bell|{N} didn't ring the bell
the river rises|The river rose|The river didn't rise|the path is flooded|The path was flooded|The path wasn't flooded
the light is red|The light was red|The light wasn't red|the lorry stops|The lorry stopped|The lorry didn't stop
{N} bakes|{N} baked|{N} didn't bake|{M} visits|{M} visited|{M} didn't visit
the cat is hungry|The cat was hungry|The cat wasn't hungry|the cat miaows|The cat miaowed|The cat didn't miaow
the film is long|The film was long|The film wasn't long|{N} falls asleep|{N} fell asleep|{N} didn't fall asleep
there is a storm|There was a storm|There wasn't a storm|the power goes out|The power went out|The power didn't go out
the baker is on holiday|The baker was on holiday|The baker wasn't on holiday|the shop is shut|The shop was shut|The shop wasn't shut
{N} trains hard|{N} trained hard|{N} didn't train hard|{N} sleeps well|{N} slept well|{N} didn't sleep well`.split("\n"),
  es: `llueve|Llovió|No llovió|se suspende el partido|Se suspendió el partido|No se suspendió el partido
{N} tiene fiebre|{N} tuvo fiebre|{N} no tuvo fiebre|{N} se queda en casa|{N} se quedó en casa|{N} no se quedó en casa
suena la alarma|Sonó la alarma|No sonó la alarma|ladra el perro|Ladró el perro|No ladró el perro
hay ofertas|Hubo ofertas|No hubo ofertas|{N} va de compras|{N} fue de compras|{N} no fue de compras
cierran el puente|Cerraron el puente|No cerraron el puente|se atrasa el colectivo|Se atrasó el colectivo|No se atrasó el colectivo
gana {N}|Ganó {N}|No ganó {N}|toca la banda|Tocó la banda|No tocó la banda
está prendido el horno|Estuvo prendido el horno|No estuvo prendido el horno|hace calor en la cocina|Hizo calor en la cocina|No hizo calor en la cocina
{N} se olvida la llave|{N} se olvidó la llave|{N} no se olvidó la llave|{N} toca el timbre|{N} tocó el timbre|{N} no tocó el timbre
crece el río|Creció el río|No creció el río|se inunda el camino|Se inundó el camino|No se inundó el camino
el semáforo está en rojo|El semáforo estuvo en rojo|El semáforo no estuvo en rojo|frena el camión|Frenó el camión|No frenó el camión
{N} hace pan|{N} hizo pan|{N} no hizo pan|{M} viene de visita|{M} vino de visita|{M} no vino de visita
la gata tiene hambre|La gata tuvo hambre|La gata no tuvo hambre|la gata maúlla|La gata maulló|La gata no maulló
la película es larga|La película fue larga|La película no fue larga|{N} se duerme|{N} se durmió|{N} no se durmió
hay tormenta|Hubo tormenta|No hubo tormenta|se corta la luz|Se cortó la luz|No se cortó la luz
el panadero está de vacaciones|El panadero estuvo de vacaciones|El panadero no estuvo de vacaciones|la panadería cierra|La panadería cerró|La panadería no cerró
{N} entrena mucho|{N} entrenó mucho|{N} no entrenó mucho|{N} duerme bien|{N} durmió bien|{N} no durmió bien`.split("\n"),
};
defGen({
  id: "ifthen", sec: "EXI", a: 1.3, k: 3, minMs: 2000, maxMs: 60000,
  make(d, r, ctx) {
    const L = IFS[ctx.lang], names = r.shuffle(PEOPLE[ctx.lang]), row = (i: number) => L[i].split("|").map((x) => fill(r, ctx.lang, x, names));
    const i = bankPick(r, ctx, "if", L.length), p = row(i), t = tierOf(d), open = r.chance(1 / 3), given = r.pick(open ? ["q", "np"] : t === 0 ? ["p"] : ["p", "nq", "nq"]);
    const chain = t === 2, z = chain ? row(r.pick(L.map((_, k) => k).filter((k) => k !== i))) : p; // hard: if P then Q, if Q then R
    const cant = say(ctx.lang, "You can't tell", "No se puede saber"), If = say(ctx.lang, "Whenever", "Siempre que");
    const last = { p: p[1], np: p[2], q: z[4], nq: z[5] }[given]!;
    const body = [`${If} ${p[0]}, ${p[3]}.`, ...(chain ? [`${If} ${p[3]}, ${z[3]}.`] : []), say(ctx.lang, chain ? "Each of these can also happen for other reasons." : "That can also happen for other reasons.", chain ? "Cada una de esas cosas también puede pasar por otros motivos." : "Eso también puede pasar por otros motivos."), `${say(ctx.lang, "Yesterday", "Ayer")}: ${last}.`].join(" ");
    const [yes, no] = given === "p" || given === "np" ? [z[4], z[5]] : [p[1], p[2]], ans = given === "p" ? yes : given === "nq" ? no : cant;
    return mc(this, d, r, ans, [yes, no, cant].filter((x) => x !== ans), { display: { text: body, q: say(ctx.lang, "What follows?", "¿Qué se deduce?") }, meta: { given, chain },
      why: given === "p" ? say(ctx.lang, `The rule${chain ? "s lead" : " leads"} straight there: ${last} → ${ans}.`, `La${chain ? "s reglas llevan" : " regla lleva"} directo a eso: ${last} → ${ans}.`)
        : given === "nq" ? say(ctx.lang, `If it had been the other way, the rule${chain ? "s" : ""} would have made this false: “${last}”. So: ${ans}.`, `Si hubiera sido al revés, la${chain ? "s reglas harían" : " regla haría"} falso esto: “${last}”. Entonces: ${ans}.`)
        : say(ctx.lang, `The rule only works one way, and other reasons are possible. “${last}” fits both answers.`, `La regla vale en un solo sentido, y puede haber otros motivos. “${last}” es compatible con las dos respuestas.`) });
  },
});

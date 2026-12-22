// LINGUISTIC (ES / EN banks): oddword, oddquick, anagram, analogy. Ported 1:1 from the prototype.
// deno-lint-ignore-file no-explicit-any
import { type Ctx, defGen, type GenDef, type Lang, mkItem, pickSeen, say, seenCost } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { ANA, ANALOGIES, CATS, CLOSE } from "./data.ts";
import { ANALOGIES_MORE, CATS_MORE, STANDOUT, TRICKS_ALL } from "./bank_more.ts";
import { ANALOGY_WHY } from "./analogy_why.ts";

export const CATS_: Record<string, { g: string; en: string[]; es: string[] }> = Object.fromEntries(
  Object.entries(CATS).map(([k, c]) => [k, { g: c.g, en: [...c.en, ...CATS_MORE[k].en], es: [...c.es, ...CATS_MORE[k].es] }]));
const ANA_: Record<string, Record<number, string[]>> = ANA;
/** More words per length (2026-12-21: 8 per length meant the same few came back all the time).
 *  data.ts is never hand-edited, so they live here. No accents or ñ; check a new word for other
 *  words with its letters and list those in ANA_ALSO. */
const ANA_MORE: Record<string, Record<number, string[]>> = {
  en: {
    4: "desk gold cube hand foot bell moon drum corn wind five girl".split(" "),
    5: "house pizza piano queen zebra knife clock truck juice honey robot tooth".split(" "),
    6: "window yellow pencil rocket summer purple turtle doctor coffee school jacket tomato".split(" "),
    7: "morning balloon chicken dolphin penguin popcorn octopus unicorn volcano library giraffe pumpkin".split(" "),
    8: "football sunshine keyboard computer notebook building squirrel birthday alphabet kangaroo mushroom daughter".split(" "),
    9: "crocodile astronaut breakfast hamburger spaceship jellyfish lightning newspaper raspberry vegetable snowflake blueberry".split(" "),
  },
  es: {
    4: "jugo dado gris azul tren cruz humo hoja hijo nuez jefe judo".split(" "),
    5: "pulpo hueso huevo leche tigre verde reloj noche playa abeja mundo zorro".split(" "),
    6: "lluvia jueves grillo guante lengua espejo pueblo cuello hombre jirafa quince helado".split(" "),
    7: "gallina juguete hormiga bufanda tortuga lechuga domingo bombero zapallo vampiro burbuja plancha".split(" "),
    8: "guitarra mosquito castillo paraguas calabaza pregunta chaqueta farmacia hospital orquesta juventud delantal".split(" "),
    9: "bicicleta lagartija terremoto campesino mermelada bailarina colectivo esmeralda detective cucaracha zapatilla submarino maravilla".split(" "),
  },
};
const anaWords = (lang: Lang, len: number) => [...ANA_[lang][len], ...ANA_MORE[lang][len]];
/** Other words the same letters spell (accents dropped, as on the tiles): accepted too, never
 *  marked wrong. Exact anagrams only (repeat_test.ts checks the letters).
 *  Found by spell-checking EVERY order of the letters (Windows en-US / es-AR dictionaries, 2026-12-21),
 *  so rare words are in on purpose. A new word in the bank needs the same check. */
export const ANA_ALSO: Record<string, Record<string, string[]>> = {
  en: {
    bird: ["drib"],
    birthday: ["tharybid"],
    bridge: ["begird"],
    brush: ["burhs", "shrub"],
    desk: ["sked"],
    flame: ["fleam"],
    giraffe: ["riffage"],
    king: ["gink"],
    kitchen: ["chetnik", "thicken"],
    moon: ["mono"],
    morning: ["norming"],
    mountain: ["antimuon"],
    octopus: ["copouts"],
    picture: ["cuprite"],
    purple: ["pulper", "repulp"],
    treasure: ["austerer"],
    tree: ["rete", "teer"],
    umbrella: ["umbellar"],
    winter: ["twiner"],
    zebra: ["braze"],
  },
  es: {
    abeja: ["abaje", "bajea", "jabea"],
    bailarina: ["bailarian"],
    ballena: ["aballen", "balenla", "llenaba"],
    bombero: ["rebombo"],
    bosque: ["boques"],
    bufanda: ["fundaba"],
    caballo: ["blocala", "bollaca"],
    cabeza: ["cazabe"],
    calabaza: ["alcazaba"],
    camino: ["camion", "comian", "comina", "minoca", "nomica"],
    campesino: ["sincopame"],
    campo: ["compa"],
    carretera: ["acerrarte", "carrearte", "carretear", "tarrecera", "terracear"],
    castillo: ["actillos", "callitos", "catillos", "costilla", "cotillas"],
    chocolate: ["chocatelo", "cochatelo"],
    ciudad: ["acudid", "aducid", "cuidad"],
    conejo: ["encojo", "oncejo"],
    cucaracha: ["caracucha"],
    cuchara: ["acuchar", "cachuar", "cauchar", "chucara"],
    cuello: ["lucelo"],
    delantal: ["detallan", "entallad", "llantead"],
    escalera: ["acareles", "aceleras", "acerales", "acerelas", "aclarese", "arecelas", "caersela", "calesera", "careales", "careelas", "carlease", "clarease", "creasela", "escalare", "esclarea", "laceares", "lacearse", "lacerase", "recaelas", "recalase", "recesala", "resacale", "resecala"],
    esmeralda: ["ademarles", "adrameles", "adremelas", "ameradles", "ardameles", "ardemelas", "desalarme", "desalmare", "desamarle", "desarmale", "desarmela", "deslamare", "desmelara", "edramelas", "madreales", "madreelas", "mareadles", "medarsela", "medrasela", "meladeras", "rameadles", "reamadles", "redamelas", "remedalas", "sedarmela"],
    espejo: ["jopees", "jopese", "pojese"],
    esqueleto: ["estoquele", "toquesele"],
    estrella: ["lastrele", "restalle", "retalles", "sellarte", "talleres", "trallese"],
    gallina: ["ganilla", "lingala"],
    guante: ["tangue"],
    helado: ["hadelo", "haldeo", "holead"],
    hormiga: ["higroma"],
    hospital: ["hoplitas"],
    invierno: ["vinieron"],
    jefe: ["feje"],
    jirafa: ["afijar", "fijara", "jarifa"],
    judo: ["dujo"],
    leche: ["chele", "elche"],
    lechuga: ["galuche"],
    lengua: ["luenga", "ungela"],
    libro: ["birlo", "briol", "libor"],
    lluvia: ["uvilla"],
    madera: ["adarme", "ademar", "adrame", "amerad", "aradme", "ardame", "madrea", "maread", "medara", "merada", "ramead", "reamad", "redama", "remada"],
    mariposa: ["airampos", "aparimos", "aporisma", "arimaspo", "pairamos", "pariamos", "piaramos"],
    mermelada: ["medarmela", "medramela"],
    mono: ["nomo"],
    naranja: ["najaran"],
    nieve: ["envie", "viene", "vinee"],
    noche: ["cohen", "echon", "hocen"],
    nube: ["buen", "nebu"],
    nuez: ["zenu"],
    orquesta: ["orquetas", "roquetas", "taqueros", "tasquero", "toqueras", "tosquera", "traqueos"],
    paraguas: ["guarapas", "gusarapa"],
    pescado: ["cospead", "descopa", "pecados"],
    playa: ["palay"],
    pozo: ["zopo"],
    pregunta: ["peguntar", "purgante"],
    puente: ["entupe", "puntee", "puteen"],
    queso: ["soque"],
    silla: ["illas", "lilas"],
    sombrero: ["borremos", "robremos"],
    submarino: ["manubrios", "urbanismo"],
    taza: ["zata"],
    temporada: ["adoptarme", "atrompead", "empotrada", "trampeado", "trompeada"],
    tigre: ["grite"],
    tomate: ["motate", "moteta", "tatemo"],
    tormenta: ["montarte", "tramonte"],
    verde: ["reved"],
    zapallo: ["palloza"],
  },
};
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
};

function oddWordItem(g: GenDef, d: number, r: Rng, ctx: Ctx) {
  const lang = ctx.lang;
  let four: string[], odd: string, why: string;
  if (d >= 9 || (d === 8 && r.chance(.5))) {
    const t = TRICKS_ALL[pickSeen(r, ctx, TRICKS_ALL.map((_, i) => "tr" + i))];
    [four, odd] = lang === "es" ? [t[2].slice(), t[3]] : [t[0].slice(), t[1]];
    why = say(lang, t[4], t[5]);
  } else {
    let A: string, B: string;
    const names = Object.keys(CATS_);
    if (d <= 2) { A = r.pick(names); B = r.pick(names.filter((n) => CATS_[n].g !== CATS_[A].g)); }
    else if (d <= 5) { A = r.pick(names); const same = names.filter((n) => n !== A && CATS_[n].g === CATS_[A].g); B = same.length ? r.pick(same) : r.pick(names.filter((n) => n !== A)); }
    else { const pr = r.shuffle(r.pick(CLOSE)); A = pr[0]; B = pr[1]; }
    four = r.shuffle(CATS_[A][lang].filter((w) => !STANDOUT.has(w))).slice(0, 4);
    odd = r.pick(CATS_[B][lang]);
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
    const len = [4, 4, 5, 5, 6, 6, 7, 7, 8, 9][d - 1];
    const words = anaWords(lang, len);
    const word = words[pickSeen(r, ctx, words.map((w) => "ag" + w))];
    const sig = (w: string) => w.split("").sort().join("");
    const valid = [...new Set([...anaWords(lang, len).filter((w) => sig(w) === sig(word)), ...(ANA_ALSO[lang][word] || [])])];
    let sc: string[];
    do { sc = r.shuffle(word.split("")); } while (sc.join("") === word || valid.includes(sc.join("")));
    const more = valid.filter((w) => w !== word), also = more.slice(0, 4).join(", ").toUpperCase() + (more.length > 4 ? "…" : ""); // up to 20: name four
    const why = say(lang, `The letters ${sc.join(" ").toUpperCase()} spell ${word.toUpperCase()}${more.length ? ` (also right: ${also})` : ""}.`, `Las letras ${sc.join(" ").toUpperCase()} forman ${word.toUpperCase()}${more.length ? ` (también vale: ${also})` : ""}.`);
    return mkItem(this, d, { lang, display: { letters: sc }, key: { t: "any", v: [word, ...more] }, meta: { word }, why });
  },
});

/* Analogies — curated, parallel ES/EN, answer is always option 0 before shuffling */
defGen({
  id: "analogy", sec: "LIN", a: 1.4, k: 4, minMs: 1500, maxMs: 45000,
  make(d, r, ctx) {
    const lang = ctx.lang;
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

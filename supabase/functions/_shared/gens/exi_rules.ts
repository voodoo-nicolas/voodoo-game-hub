// Rule-built critical-thinking questions (2026-12-22): fallacy, assume, contradict, plus more
// contexts for wason / necsuf. `{N}` `{M}` `{K}` = names, `[a/b/c]` = one of them.
// Checked by _tests/validate/logic.ts.
import { type Lang, say } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { capFirst, type Mc } from "./lin3.ts";

export const PEOPLE: Record<Lang, string[]> = {
  en: "Tom Lena Sam Zoe Paul Ivy Omar Nina Hugo Maya Leo Clara Finn Ruth Ana Max".split(" "),
  es: "Tomás Lena Simón Zoe Pablo Inés Omar Nina Hugo Maia Leo Clara Bruno Ruth Ana Marcos".split(" "),
};
/** Fills names and [a/b] choices. The same letter is the same name throughout. */
export function fill(r: Rng, lang: Lang, s: string, names: string[] = r.shuffle(PEOPLE[lang])): string {
  return s.replace(/\[([^\]]+)\]/g, (_, x) => r.pick(x.split("/") as string[])).replace(/\{([NMKJ])\}/g, (_, k) => names["NMKJ".indexOf(k)]);
}

/* ---------- fallacy ---------- */
/** Mistakes that can be argued to fit the same text: never offered together. */
export const FAL_NEAR: string[][] = [["adhom", "tuquoque", "straw"], ["bandwagon", "tradition", "authority"], ["posthoc", "hasty", "consequent"], ["hasty", "composition"], ["slope", "dilemma", "posthoc"], ["hasty", "authority", "nature"], ["quantifier", "composition", "hasty"], ["equivocation", "circular"], ["ignorance", "posthoc"], ["straw", "slope", "dilemma"], ["consequent", "quantifier", "ignorance"], ["authority", "ignorance", "circular"]];
/** [key, difficulty tier, texts en, texts es] */
export const FAL_TEXT: [string, 0 | 1 | 2, string[], string[]][] = [
  ["adhom", 0, [
    "{N} says [the town needs more trees/school should start later/we should recycle more/the bridge isn't safe]. But {N} [can't even cook an egg/has terrible taste in music/still sleeps with a teddy bear/dresses like a clown], so there's no need to listen.",
    "Don't believe what {N} says about [the budget/the new road/the menu/the timetable]: {N} is [a messy person/always late/no fun at parties/bad at sport]."],
   ["{N} dice que [hacen falta más árboles/las clases tendrían que empezar más tarde/hay que reciclar más/el puente no es seguro]. Pero {N} [no sabe ni hacer un huevo frito/tiene un gusto musical horrible/todavía duerme con un osito/se viste como un payaso], así que no hay que hacerle caso.",
    "No creas lo que dice {N} sobre [el presupuesto/la ruta nueva/el menú/los horarios]: {N} [es un desastre con el orden/llega siempre tarde/es un plomo en las fiestas/juega pésimo al fútbol]."]],
  ["tuquoque", 1, [
    "{N} says I should [eat more vegetables/stop biting my nails/drive more slowly/spend less/get more sleep/read more]. But {N} doesn't do it either, so the advice must be wrong.",
    "You tell me not to [shout/be late/leave the lights on/waste water]? You do it yourself, so it can't be a bad thing."],
   ["{N} dice que tendría que [comer más verdura/dejar de comerme las uñas/manejar más despacio/gastar menos/dormir más/leer más]. Pero {N} tampoco lo hace, así que el consejo no sirve.",
    "¿Me decís que no [grite/llegue tarde/deje las luces prendidas/derroche agua]? Vos hacés lo mismo, así que no puede ser algo malo."]],
  ["dilemma", 0, [
    "Either you [join our team/come to the match/buy this scarf] or you hate [our town/our school/the club].",
    "You're either [a genius/a born artist/a natural leader] or you're [useless/a failure/nobody]. There is nothing in between.",
    "If you don't [love/praise/share] everything {N} does, you must be {N}'s enemy."],
   ["O [te sumás al equipo/venís al partido/comprás esta bufanda] u odiás [a nuestro pueblo/a nuestra escuela/al club].",
    "O sos [un genio/un artista nato/un líder nato] o sos [un inútil/un fracaso/nadie]. No hay nada en el medio.",
    "Si no [te encanta/festejás/compartís] todo lo que hace {N}, entonces querés ser su enemigo."]],
  ["slope", 0, [
    "If we let {N} [leave five minutes early/eat one biscuit in class/hand in one essay late], soon everyone will do it, then nobody will work, and in the end the school will have to close.",
    "If you [skip one training session/sleep late one Sunday/miss one bill], you'll skip the next, then you'll drop everything, and you'll end up living in the street."],
   ["Si dejamos que {N} [salga cinco minutos antes/coma una galletita en clase/entregue tarde un trabajo], pronto lo van a hacer todos, después nadie va a trabajar y al final va a tener que cerrar la escuela.",
    "Si [faltás a un entrenamiento/dormís hasta tarde un domingo/te atrasás con una cuenta], vas a faltar al próximo compromiso, después vas a dejar todo y vas a terminar viviendo en la calle."]],
  ["circular", 1, [
    "[This book/This website/This newspaper] always tells the truth. We know because it says so itself.",
    "{N} is the best [singer/player/cook] because nobody is a better [one/one than {N}].",
    "[Stealing/Lying/Cheating] is wrong because it is something you should never do."],
   ["[Este libro/Esta página/Este diario] siempre dice la verdad. Lo sabemos porque lo dice ahí mismo.",
    "{N} [canta/juega/cocina] mejor que nadie porque no hay nadie que lo haga mejor.",
    "[Robar/Mentir/Hacer trampa] está mal porque es algo que no se debe hacer."]],
  ["posthoc", 0, [
    "{N} [put on green socks/ate an orange/changed seats/shaved] and an hour later [our team won/it started to rain/the lights went out/the phone rang]. That must be what caused it.",
    "Right after [the new mayor arrived/they painted the station/the circus came to town], [the price of bread went up/my cough went away/the river flooded]. So one thing brought the other."],
   ["{N} [se puso medias verdes/se comió una naranja/se cambió de asiento/se afeitó] y una hora después [ganó nuestro equipo/empezó a llover/se cortó la luz/sonó el teléfono]. Seguro que fue por eso.",
    "Justo después de que [asumió el intendente nuevo/pintaron la estación/llegó el circo], [subió el pan/se me fue la tos/se desbordó el río]. Así que una cosa trajo la otra."]],
  ["hasty", 0, [
    "I've met two people from [that village/that street/that school], and both were [rude/very funny/tall]. Everyone from there must be the same.",
    "The first [film/song/cake] I tried by {N} was [awful/wonderful/strange]. All of {N}'s work must be like that."],
   ["Conocí a dos personas de [ese pueblo/esa calle/esa escuela] y las dos eran [groseras/muy graciosas/altas]. Allá deben ser todos iguales.",
    "[La primera película/La primera canción/La primera torta] que conocí de {N} fue [horrible/genial/rarísima]. Todo lo que hace {N} debe ser así."]],
  ["bandwagon", 0, [
    "[Millions of people/Nearly everyone in my class/Most of my neighbours] believe that [the house is haunted/this diet works/black cats bring bad luck/this phone is the best]. So many people can't be wrong.",
    "Everybody is [buying these shoes/doing this challenge/watching this series] now, so it must be [good/worth it/a great idea]."],
   ["[Millones de personas/Casi todos en mi curso/La mayoría de mis vecinos] creen que [la casa está embrujada/esta dieta funciona/los gatos negros traen mala suerte/este celular es el mejor]. Tanta gente no se puede equivocar.",
    "Ahora todos están [comprando estas zapatillas/haciendo este desafío/mirando esta serie], así que tiene que [ser bueno/valer la pena/ser una gran idea]."]],
  ["nature", 1, [
    "This [cream/tea/syrup/soap] comes straight from [the forest/the mountains/wild plants], so it can't possibly do you any harm.",
    "[Glasses/Medicines/Vaccines/Freezers] don't exist in nature, so they must be bad for us."],
   ["[Esta crema/Este té/Este jarabe/Este jabón] sale directo [del bosque/de la montaña/de plantas silvestres], así que es imposible que haga mal.",
    "[Los anteojos/Los remedios/Las vacunas/Los congelados] no existen en la naturaleza, así que tienen que hacernos mal."]],
  ["straw", 1, [
    "{N} thinks [children should have a little less homework/we could eat meat one day less a week/the park could close an hour earlier]. So {N} wants [children to learn nothing/to ban all farms/nobody ever to go outside]! That's absurd.",
    "{N}: “Maybe we should [spend less on fireworks/play the music a bit lower/drive less in the centre].” {M}: “So you want to [forbid all parties/live in total silence/destroy every car]? Never!”"],
   ["{N} piensa que [los chicos podrían tener un poco menos de tarea/se podría comer carne un día menos por semana/la plaza podría cerrar una hora antes]. ¡O sea que {N} quiere [que los chicos no aprendan nada/prohibir todos los campos/que nadie salga nunca más]! Es absurdo.",
    "{N}: “Quizás habría que [gastar menos en fuegos artificiales/bajar un poco la música/usar menos el auto en el centro].” {M}: “¿Así que querés [prohibir todas las fiestas/vivir en silencio total/destruir todos los autos]? ¡Jamás!”"]],
  ["authority", 0, [
    "[A famous footballer/A pop star/My favourite actress/A chess champion] says that [this toothpaste is the healthiest/the Earth is getting smaller/this bank is the safest/this medicine cures colds]. That settles it.",
    "[This bridge design/This cough syrup/This diet] must be [safe/right]: a [well-known singer/great novelist/TV presenter] recommends it."],
   ["[Un futbolista famoso/Una cantante pop/Mi actriz favorita/Un campeón de ajedrez] dice que [esta pasta de dientes es la más sana/la Tierra se está achicando/este banco es el más seguro/este remedio cura el resfrío]. No hay más que hablar.",
    "[Este diseño de puente/Este jarabe/Esta dieta] tiene que ser [de confianza/lo mejor]: lo recomienda [un cantante conocido/una gran novelista/un conductor de la tele]."]],
  ["tradition", 0, [
    "Our family has [planted potatoes at full moon/kept the money in a mattress/cured colds with onions] for [two hundred years/five generations], so it must be the right way.",
    "We have always [chosen the captain by age/closed the shop on Tuesdays/written the orders by hand]. That proves it's the best system."],
   ["En la familia [plantamos papas con luna llena/guardamos la plata en el colchón/curamos el resfrío con cebolla] desde hace [doscientos años/cinco generaciones], así que tiene que ser lo correcto.",
    "Siempre [elegimos al capitán por la edad/cerramos el negocio los martes/anotamos los pedidos a mano]. Eso prueba que es el mejor sistema."]],
  ["ignorance", 1, [
    "Nobody has ever proved that [ghosts don't exist/there's no monster in the lake/dreams don't predict the future/plants don't understand us]. So it must be true that they [do/really do].".replace("that they [do/really do]", "after all"),
    "You can't show me that [my lucky coin doesn't work/{N} didn't hide the keys/there are no aliens among us], so I'm right."],
   ["Nadie probó nunca que [no existan los fantasmas/no haya un monstruo en el lago/los sueños no predigan el futuro/las plantas no nos entiendan]. Así que tiene que ser verdad.",
    "No me podés demostrar que [mi moneda de la suerte no funciona/{N} no escondió las llaves/no hay extraterrestres entre nosotros], así que tengo razón."]],
  ["composition", 1, [
    "Every [player in the team is a star/brick in this wall is light/scene in this film is short/ingredient in this dish is delicious], so the whole [thing/lot] must be [a star too/like that too].".replace("must be [a star too/like that too]", "must be like that too"),
    "Each [note/colour/word] in it is [beautiful/simple/clear] on its own, so the whole work must be as well."],
   ["Cada [jugador del equipo es una estrella/ladrillo de esta pared es liviano/escena de esta película es corta/ingrediente de este plato es riquísimo], así que el conjunto entero también tiene que ser así.",
    "Cada [nota/color/palabra] por separado es [hermosa/simple], así que la obra entera también tiene que serlo.".replace("color/", "imagen/")]],
  ["consequent", 2, [
    "If [it rained/someone washed the car/the sprinkler was on], the ground is wet. The ground is wet. So [it rained/someone washed the car/the sprinkler was on].",
    "If {N} is ill, {N} stays at home. {N} is at home today. So {N} must be ill.",
    "Whenever [the baker is in/the shop is open/there is a party], the light is on. The light is on, so [the baker is in/the shop is open/there is a party]."],
   ["Si [llovió/alguien lavó el auto/anduvo el riego], el piso está mojado. El piso está mojado. Entonces [llovió/alguien lavó el auto/anduvo el riego].",
    "Si {N} tiene gripe, se queda en casa. Hoy {N} está en casa. Entonces {N} tiene gripe.",
    "Siempre que [está el panadero/abre el negocio/hay una fiesta], la luz está prendida. La luz está prendida, así que [está el panadero/abre el negocio/hay una fiesta]."]],
  ["quantifier", 2, [
    "Every [door here has a key that opens it/student has a book they love/lock was made by someone/song was written by somebody], so there must be a single one for all of them.",
    "Each of the [guests/players/neighbours] admires somebody. So there is one person whom all the [guests/players/neighbours] admire."],
   ["Cada [puerta tiene una llave que la abre/alumno tiene un libro que ama/cerradura la hizo alguien/canción la escribió alguien], así que tiene que haber uno solo para todos los casos.",
    "Cada uno de los [invitados/jugadores/vecinos] admira a alguien. Entonces hay una persona a la que admiran todos los [invitados/jugadores/vecinos]."]],
];
export const FAL_ALL = FAL_TEXT.flatMap(([key, tier, en, es]) => en.map((t, i) => ({ key, tier, id: key + i, en: t, es: es[i] })));
/** The same [a/b/c] twice in "if X ... so X" texts must give the same choice. */
export function fallacyText(r: Rng, lang: Lang, t: string): string {
  const pick = new Map<string, string>();
  return fill(r, lang, t.replace(/\[([^\]]+)\]/g, (m, x) => { if (!pick.has(m)) pick.set(m, r.pick(x.split("/") as string[])); return pick.get(m)!; })).replace(/^./, (c) => c.toUpperCase()).replace(/([.!?] )([a-záéíóú])/g, (_, a, b) => a + b.toUpperCase());
}
export const falNear = (a: string, b: string) => FAL_NEAR.some((g) => g.includes(a) && g.includes(b));

/* ---------- assume: "x is an A, so x is B" needs "every A is B" ---------- */
/** "names|an A|every A|B (what is said of it)|every B is an A|some A are B|some A aren't B" */
export const GAPS: Record<Lang, string[]> = {
  en: `Rex,Bruno,Luna|a terrier|terrier|loyal|dog
This,That|an oak chair|oak chair|heavy|chair
{N},{M}|a nurse|nurse|patient|person
{N},{M}|a chess player|chess player|clever|person
This,That|a wool sweater|wool sweater|warm|sweater
{N},{M}|a night guard|night guard|brave|person
This,That|a red mushroom|red mushroom|poisonous|mushroom
{N},{M}|a farmer|farmer|hard-working|person
This,That|a digital watch|digital watch|accurate|watch
{N},{M}|a poet|poet|sensitive|person
This,That|a leather boot|leather boot|waterproof|boot
Milo,Coco,Nala|a tabby cat|tabby cat|lazy|cat
This,That|a detective novel|detective novel|exciting|novel
{N},{M}|a twin|twin|sociable|person
This,That|a stone house|stone house|cool in summer|house
{N},{M}|a drummer|drummer|noisy|person
This,That|a foreign coin|foreign coin|valuable|coin
{N},{M}|a goalkeeper|goalkeeper|tall|person
This,That|a wild berry|wild berry|sour|berry
{N},{M}|a librarian|librarian|quiet|person
This,That|a hybrid car|hybrid car|economical|car
{N},{M}|a sailor|sailor|superstitious|person
This,That|a silent film|silent film|short|film
{N},{M}|a surgeon|surgeon|calm|person
This,That|a mountain road|mountain road|dangerous|road`.split("\n"),
  es: `Rex,Bruno,Toby|un terrier|terrier|fiel|perro
Este sillón,Ese sillón|un sillón de roble|sillón de roble|pesado|sillón
{N},{M}|estudiante de medicina|estudiante de medicina|paciente|persona
{N},{M}|ajedrecista|ajedrecista|inteligente|persona
Este pulóver,Ese pulóver|un pulóver de lana|pulóver de lana|abrigado|pulóver
{N},{M}|guardia nocturno|guardia nocturno|valiente|persona
Este hongo,Ese hongo|un hongo rojo|hongo rojo|venenoso|hongo
{N},{M}|dentista|dentista|amable|persona
Este reloj,Ese reloj|un reloj digital|reloj digital|preciso|reloj
{N},{M}|poeta|poeta|sensible|persona
Este zapato,Ese zapato|un zapato de cuero|zapato de cuero|impermeable|zapato
Milo,Coco,Simba|un gato atigrado|gato atigrado|dormilón|gato
Este libro,Ese libro|un libro policial|libro policial|interesante|libro
{N},{M}|artista de circo|artista de circo|ágil|persona
Este rancho,Ese rancho|un rancho de adobe|rancho de adobe|fresco|rancho
{N},{M}|baterista|baterista|puntual|persona
Este billete,Ese billete|un billete antiguo|billete antiguo|valioso|billete
{N},{M}|deportista de élite|deportista de élite|perseverante|persona
Este fruto,Ese fruto|un fruto silvestre|fruto silvestre|ácido|fruto
{N},{M}|guardaparques|guardaparques|responsable|persona
Este auto,Ese auto|un auto híbrido|auto híbrido|silencioso|auto
{N},{M}|navegante|navegante|prudente|persona
Este corto,Ese corto|un corto mudo|corto mudo|gracioso|corto
{N},{M}|electricista|electricista|hábil|persona
Este camino,Ese camino|un camino de montaña|camino de montaña|peligroso|camino`.split("\n"),
};
export type Quant = "all" | "conv" | "some" | "somenot";
export function assumeItem(r: Rng, lang: Lang, i: number): Mc {
  const [xs, an, A, B, G] = GAPS[lang][i].split("|"), es = lang === "es";
  let x = fill(r, lang, r.pick(xs.split(",")));
  if (/^(This|That)$/.test(x)) x += ` ${G}`;
  const neg = r.chance(.5); // "x isn't B, so x isn't an A" rests on the same step
  const argument = es ? (neg ? `${x} no es ${B}, así que no puede ser ${an}.` : `${x} es ${an}, así que tiene que ser ${B}.`)
    : (neg ? `${x} isn't ${B}, so it can't be ${an}.`.replace("it can't", G === "person" ? `${x} can't` : "it can't") : `${x} is ${an}, so ${G === "person" ? x : "it"} must be ${B}.`);
  const T: Record<Quant, string> = es
    ? { all: `Todo ${A} es ${B}.`, conv: `Todo lo que es ${B} es ${an}.`.replace("Todo lo que", G === "persona" ? "Quien" : "Todo lo que"), some: `Hay algún ${A} que es ${B}.`, somenot: `Hay algún ${A} que no es ${B}.` }
    : { all: `Every ${A} is ${B}.`, conv: `Every ${B} ${G} is ${an}.`, some: `At least one ${A} is ${B}.`, somenot: `At least one ${A} isn't ${B}.` };
  return { ans: T.all, wrong: [T.conv, T.some, T.somenot], display: { argument }, meta: { neg, opts: { [T.all]: "all", [T.conv]: "conv", [T.some]: "some", [T.somenot]: "somenot" } },
    why: say(lang, `The step only holds if there are no exceptions: “${T.all}” One example isn't enough, and the rule the other way round says nothing about this case.`, `El paso solo vale si no hay excepciones: “${T.all}” Un ejemplo no alcanza, y la regla al revés no dice nada de este caso.`) };
}

/* ---------- contradict: which statement contradicts itself? ---------- */
/** "group|did|did not" */
export const DEEDS: Record<Lang, string[]> = {
  en: `pupils|passed the test|failed the test
players|scored a goal|didn't score
guests|tasted the cake|didn't taste the cake
sailors|could swim|couldn't swim
climbers|reached the top|didn't reach the top
singers|knew the words|didn't know the words
neighbours|signed the letter|didn't sign the letter
runners|finished the race|didn't finish the race
tourists|bought a hat|didn't buy a hat
dancers|wore red|didn't wear red
cooks|burnt the soup|didn't burn the soup
campers|saw the bear|didn't see the bear
judges|voted yes|voted no
drivers|stopped at the light|didn't stop at the light`.split("\n"),
  es: `alumnos|aprobó la prueba|no aprobó la prueba
jugadores|hizo un gol|no hizo ningún gol
invitados|probó la torta|no probó la torta
marineros|sabía nadar|no sabía nadar
escaladores|llegó a la cima|no llegó a la cima
cantantes|se acordó la letra|no se acordó la letra
vecinos|firmó la carta|no firmó la carta
corredores|terminó la carrera|no terminó la carrera
turistas|compró un sombrero|no compró ningún sombrero
bailarines|usó rojo|no usó rojo
cocineros|quemó la sopa|no quemó la sopa
acampantes|vio al oso|no vio al oso
jueces|votó que sí|votó que no
conductores|frenó en el semáforo|no frenó en el semáforo`.split("\n"),
};
/** Each form: [can it be true?, en, es]. {G} group, {D} did, {X} did not. */
export const CONTRA_FORMS: Record<string, [boolean, string, string]> = {
  allBut: [false, "Every one of the {G} {D}, but {N}, one of the {G}, {X}.", "Cada uno de los {G} {D}, pero {N}, del grupo de {G}, {X}."],
  noneBut: [false, "Not one of the {G} {D}, although one of them {D}.", "Ninguno de los {G} {D}, aunque uno de ellos {D}."],
  onlyBoth: [false, "The only one of the {G} who {D} was {N}; another of them, {M}, {D} too.", "El único de los {G} que {D} fue {N}; otro del grupo, {M}, también {D}."],
  loop: [false, "{N} {D} before {M}, {M} {D} before {K}, and {K} {D} before {N}.", "{N} {D} antes que {M}, {M} {D} antes que {K}, y {K} {D} antes que {N}."],
  count: [false, "Exactly two of the {G} {D}: {N}, {M} and {K}.", "Exactamente dos de los {G} hicieron lo mismo: {N} {D}, {M} {D} y {K} {D}."],
  most: [true, "Most of the {G} {D}, but {N}, one of the {G}, {X}.", "La mayoría de los {G} {D}, pero {N}, del grupo de {G}, {X}."],
  outside: [true, "Not one of the {G} {D}, although {N}, who isn't one of them, {D}.", "Ninguno de los {G} {D}, aunque {N}, que no es del grupo, {D}."],
  onlyNot: [true, "The only one of the {G} who {D} was {N}; another of them, {M}, {X}.", "El único de los {G} que {D} fue {N}; otro del grupo, {M}, {X}."],
  line: [true, "{N} {D} before {M}, {M} {D} before {K}, and {K} {D} before {J}.", "{N} {D} antes que {M}, {M} {D} antes que {K}, y {K} {D} antes que {J}."],
  count3: [true, "Exactly three of the {G} {D}: {N}, {M} and {K}.", "Exactamente tres de los {G} hicieron lo mismo: {N} {D}, {M} {D} y {K} {D}."],
  split: [true, "One of the {G} {D} and another of them {X}.", "Uno de los {G} {D} y otro de ellos {X}."],
};
const TIER_FORMS = [["allBut", "noneBut", "count"], ["onlyBoth", "allBut", "count", "loop"], ["loop", "onlyBoth", "count", "noneBut"]];
export function contraItem(r: Rng, lang: Lang, tier: number, row: number): Mc {
  const D = DEEDS[lang], at = lang === "es" ? 2 : 1;
  const others = r.shuffle(D.map((_, i) => i).filter((i) => i !== row));
  // no "before" with deeds that can't be put in order
  const orderable = (i: number) => /passed|scored|tasted|reached|signed|finished|bought|burnt|saw|voted|stopped|aprobó|hizo un|probó|llegó|firmó|terminó|compró|quemó|vio|votó|frenó/.test(D[i]);
  const text = (f: string, i: number) => { const [G, did, not] = D[i].split("|"); return fill(r, lang, (CONTRA_FORMS[f][at] as string).replaceAll("{G}", G).replaceAll("{D}", did).replaceAll("{X}", not)); };
  const form = r.pick(TIER_FORMS[tier].filter((f) => f !== "loop" || orderable(row)));
  // the look-alike of the right one (same shape, can be true) is always there
  const twin: Record<string, string> = { allBut: "most", noneBut: "outside", onlyBoth: "onlyNot", loop: "line", count: "count3" };
  const oks = [twin[form], ...r.shuffle(["most", "outside", "onlyNot", "line", "count3", "split"].filter((f) => f !== twin[form]))];
  const wrong: string[] = [], forms: Record<string, string> = {};
  for (const f of oks) { if (wrong.length === 3) break; const i = others[wrong.length]; if (f === "line" && !orderable(i)) continue; const t = capFirst(text(f, i)); wrong.push(t); forms[t] = f; }
  const ans = capFirst(text(form, row));
  forms[ans] = form;
  return { ans, wrong, display: {}, meta: { forms }, why: say(lang, `“${ans}” undoes itself: one part of it rules out the other. Each of the other three can be true as it stands.`, `“${ans}” se contradice: una parte anula a la otra. Cada una de las otras tres puede ser cierta tal como está.`) };
}

/* ---------- necsuf and wason contexts ---------- */
export const DOMAINS_MORE: Record<Lang, [string, string][]> = {
  en: "feed the penguins|a zoo badge;ride the cable car|a token;open the safe|the code;play in the chess final|an invitation;camp by the lake|a permit;use the darkroom|a red card;take the night train|a reservation;enter the museum|a visitor's badge;ride the ferry|a boarding pass;drive the van|the key;use the gym|a membership;vote in the club|a member's card;take the lift|a staff card;join the climb|a harness;leave the ship|a green pass;see the manager|an appointment;collect the parcel|the receipt;feed the lions|a keeper's licence;watch the rehearsal|an invitation;cross the bridge|a toll ticket;enter the race|a race number;rent the boat|a boating licence;fly the drone|a pilot's licence;use the printer|the password;camp here|a reservation;fish in the lake|a fishing licence;enter the tower|a hard hat;send the package|a stamp;play in the final|a clean record;open the letter|the owner's permission;change the booking|the booking number;visit the island|a guide".split(";").map((x) => x.split("|") as [string, string]),
  es: "alimentar a los pingüinos|una credencial del zoológico;subir al teleférico|una ficha;abrir la caja fuerte|el código;jugar la final de ajedrez|una invitación;acampar junto al lago|un permiso;usar el cuarto oscuro|una tarjeta roja;tomar el tren nocturno|una reserva;entrar al museo|una credencial;subir al barco|un pase de abordar;manejar la camioneta|la llave;usar el gimnasio|una membresía;votar en el club|un carné de socio;usar el ascensor|una tarjeta de empleado;sumarte a la escalada|un arnés;bajar del barco|un pase verde;ver a la gerente|un turno;retirar la encomienda|el recibo;alimentar a los leones|un permiso de cuidador;mirar el ensayo|una invitación;cruzar el puente|un tique de peaje;correr la carrera|un número de corredor;alquilar el bote|un carné náutico;volar el dron|una licencia de piloto;usar la impresora|la contraseña;acampar acá|una reserva;pescar en el lago|una licencia de pesca;entrar a la torre|un casco;mandar el paquete|una estampilla;jugar la final|un historial limpio;abrir la carta|la autorización del dueño;cambiar la reserva|el código de reserva;visitar la isla|un guía".split(";").map((x) => x.split("|") as [string, string]),
};
/** [rule, what the sides show, P true, P false, Q true, Q false] like exi2_data.ts DEONTIC. */
export const DEONTIC_MORE: Record<Lang, string[]> = {
  en: `If a suitcase is over 20 kg, it must have a yellow tag.|Each card is a suitcase: one side says its weight, the other what tag it has.|25 kg|12 kg|Yellow tag|No tag
If someone is on the building site, they must wear a hard hat.|Each card is a person: one side says where they are, the other what's on their head.|On the site|At the gate|Hard hat|No hat
If a child is under six, an adult must go with them.|Each card is a child: one side says their age, the other who is with them.|Age 4|Age 9|With an adult|Alone
If a plant is in the greenhouse, it must be watered daily.|Each card is a plant: one side says where it is, the other how often it is watered.|Greenhouse|Garden|Every day|Once a week
If a letter goes abroad, it must have a blue stamp.|Each card is a letter: one side says where it goes, the other what stamp it has.|Abroad|Same town|Blue stamp|Red stamp
If someone works at night, they must carry a torch.|Each card is a worker: one side says when they work, the other what they carry.|Night shift|Day shift|Torch|No torch
If a boat leaves the harbour, it must carry life jackets.|Each card is a boat: one side says where it is going, the other what it carries.|Leaving the harbour|Staying in|Life jackets|No life jackets
If a car is in the red zone, it must show a permit.|Each card is a car: one side says where it is parked, the other what it shows.|Red zone|Green zone|Permit|No permit
If food is in the fridge, it must have a date on it.|Each card is some food: one side says where it is, the other what is written on it.|In the fridge|On the shelf|Date|No date
If someone takes the exam, they must show their ID.|Each card is a person: one side says what they're doing, the other what they showed.|Taking the exam|Waiting outside|ID shown|No ID`.split("\n"),
  es: `Si una valija pesa más de 20 kg, tiene que llevar etiqueta amarilla.|Cada carta es una valija: de un lado dice cuánto pesa y del otro qué etiqueta tiene.|25 kg|12 kg|Etiqueta amarilla|Sin etiqueta
Si alguien está en la obra, tiene que usar casco.|Cada carta es una persona: de un lado dice dónde está y del otro qué lleva en la cabeza.|En la obra|En la entrada|Con casco|Sin casco
Si un chico tiene menos de seis años, tiene que ir con un adulto.|Cada carta es un chico: de un lado dice la edad y del otro con quién va.|4 años|9 años|Con un adulto|Va solo
Si una planta está en el vivero, hay que regarla todos los días.|Cada carta es una planta: de un lado dice dónde está y del otro cada cuánto la riegan.|Vivero|Jardín|Todos los días|Una vez por semana
Si una carta va al exterior, tiene que llevar estampilla azul.|Cada carta del juego es un envío: de un lado dice adónde va y del otro qué estampilla tiene.|Al exterior|Mismo pueblo|Estampilla azul|Estampilla roja
Si alguien trabaja de noche, tiene que llevar linterna.|Cada carta es un empleado: de un lado dice cuándo trabaja y del otro qué lleva.|Turno noche|Turno día|Con linterna|Sin linterna
Si un barco sale del puerto, tiene que llevar salvavidas.|Cada carta es un barco: de un lado dice qué hace y del otro qué lleva.|Sale del puerto|Se queda|Con salvavidas|Sin salvavidas
Si un auto está en la zona roja, tiene que mostrar un permiso.|Cada carta es un auto: de un lado dice dónde está y del otro qué muestra.|Zona roja|Zona verde|Con permiso|Sin permiso
Si una comida está en la heladera, tiene que tener la fecha escrita.|Cada carta es una comida: de un lado dice dónde está y del otro qué tiene escrito.|En la heladera|En el estante|Con fecha|Sin fecha
Si alguien rinde el examen, tiene que mostrar el documento.|Cada carta es una persona: de un lado dice qué hace y del otro qué mostró.|Rinde el examen|Espera afuera|Mostró documento|Sin documento`.split("\n"),
};

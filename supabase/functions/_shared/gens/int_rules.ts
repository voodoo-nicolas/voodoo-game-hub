// Rule-built social questions (2026-12-22): feel, change, help, sarcasm, fauxpas. Every row says
// which feeling / kind of reply it stands for; wrong options come only from feelings that are far
// from it (NEAR) or from kinds of reply that are never the kind one. `{N}` `{M}` = names,
// `[a/b/c]` = one of them. Written separately per language. Checked by _tests/validate/social.ts.
import { type Lang, say } from "./registry.ts";
import type { Rng } from "../rng.ts";
import { fill, PEOPLE } from "./exi_rules.ts";
import { capFirst, type Mc } from "./lin3.ts";

export type Emo = "disappointed" | "relieved" | "happy" | "afraid" | "proud" | "guilty" | "embarrassed" | "jealous" | "bored" | "grateful" | "lonely" | "angry" | "curious";
/** [en, es noun]: Spanish asks "¿qué siente?" with nouns, so no name gets a gender. */
export const EMO_WORD: Record<Emo, [string, string, string]> = { // en adjective, es noun, en noun
  disappointed: ["Disappointed", "Desilusión", "Disappointment"], relieved: ["Relieved", "Alivio", "Relief"], happy: ["Delighted", "Alegría", "Joy"], afraid: ["Frightened", "Miedo", "Fear"], proud: ["Proud", "Orgullo", "Pride"],
  guilty: ["Guilty", "Culpa", "Guilt"], embarrassed: ["Embarrassed", "Vergüenza", "Embarrassment"], jealous: ["Jealous", "Envidia", "Jealousy"], bored: ["Bored", "Aburrimiento", "Boredom"], grateful: ["Grateful", "Gratitud", "Gratitude"],
  lonely: ["Lonely", "Soledad", "Loneliness"], angry: ["Angry", "Enojo", "Anger"], curious: ["Curious", "Curiosidad", "Curiosity"],
};
/** Feelings that could be felt in the same situation: never offered together. */
export const EMO_NEAR: Emo[][] = [["proud", "happy", "grateful", "relieved"], ["guilty", "embarrassed"], ["disappointed", "angry", "jealous", "lonely"], ["afraid", "embarrassed"], ["disappointed", "bored", "lonely"], ["guilty", "disappointed"], ["guilty", "relieved"], ["angry", "embarrassed"], ["curious", "afraid"], ["curious", "happy"], ["angry", "guilty"], ["disappointed", "embarrassed"], ["afraid", "lonely"], ["angry", "afraid"]];
export const near = (a: Emo, b: Emo) => a === b || EMO_NEAR.some((g) => g.includes(a) && g.includes(b));
export const farFrom = (e: Emo) => (Object.keys(EMO_WORD) as Emo[]).filter((x) => !near(x, e));
const REASON: Record<Emo, [string, string]> = {
  disappointed: ["something hoped for didn't happen", "no pasó algo que se esperaba con ganas"], relieved: ["a worry turned out to be over", "se terminó una preocupación"], happy: ["something longed for came true", "se cumplió algo muy deseado"], afraid: ["there is a sign of danger", "hay una señal de peligro"],
  proud: ["hard work paid off", "el esfuerzo dio resultado"], guilty: ["someone got hurt by what this person did", "alguien salió lastimado por algo que hizo esta persona"], embarrassed: ["a silly slip happened in front of others", "pasó un papelón delante de otros"], jealous: ["somebody else got what this person wanted", "otra persona consiguió lo que esta quería"],
  bored: ["nothing interesting is going on", "no pasa nada interesante"], grateful: ["someone went out of their way to help", "alguien se tomó un trabajo para ayudar"], lonely: ["there is nobody to share things with", "no hay nadie con quien compartir"], angry: ["someone was treated unfairly on purpose", "hubo un trato injusto a propósito"], curious: ["there is a mystery to find out about", "hay un misterio por descubrir"],
};

export const FEEL_ROWS: Record<Lang, [Emo, string][]> = {
  en: ([
    ["disappointed", "{N} had looked forward to [the concert/the school trip/the beach holiday/the boat ride] for weeks. This morning it was called off.|{N} opened the big box hoping for [a guitar/a telescope/new skates]. Inside there were only [old curtains/packing papers/kitchen towels].|{N} queued for two hours for [the ferris wheel/a slice of the famous cake/a signed photo]. It ran out just before {N}'s turn.|{N} waited all evening for a call from an old friend. The phone never rang."],
    ["relieved", "{N} thought the [passport/wallet/house key/wedding ring] was lost for good. It was in the coat pocket all along.|{N}'s [cat/dog/parrot] had been missing for three days. A neighbour has just brought it home, safe and well.|{N} was sure the doctor had bad news. The doctor smiles and says everything is fine.|The plane shook badly for [ten minutes/a quarter of an hour]. Now it has landed and {N} steps onto the ground."],
    ["happy", "{N} has wished for [a puppy/a bicycle/a drum kit] all year. This morning there is one by the bed with a bow on it.|{N}'s best friend, who lives far away, has just walked in as a surprise for {N}'s [birthday/graduation].|{N} has just heard: [the baby is born and well/they got the house they wanted/the whole family is coming for the holidays]."],
    ["afraid", "{N} is home alone at night and hears [footsteps in the attic/someone trying the front door/glass breaking downstairs].|On the mountain path, {N} turns the corner and sees [a bear/a wolf/a huge snake] a few steps away.|{N} is in a small boat when [the waves get higher than the sides/water starts coming in/a storm breaks out], far from the shore."],
    ["proud", "{N} practised [the violin/the speech/the somersault] every day for months. Tonight {N} did it perfectly and the crowd stood up to clap.|{N} built [a radio/a boat/a kite] with no help at all, and it works the first time.|{N} once could hardly swim. Today {N} [crossed the lake/won the club medal/finished the long race]."],
    ["guilty", "{N} broke [a neighbour's window/a friend's camera/a cousin's toy] and let somebody else take the blame.|{N} promised to feed the neighbour's [fish/rabbit/bird] and forgot. Now it is ill.|{N} told a secret that {M} had shared in confidence. {M} is crying because of it."],
    ["embarrassed", "{N} waves and calls out to a friend across the [street/station/library]. It's a complete stranger, and everyone is looking.|In front of the whole class, {N} calls the teacher “Mum” by accident.|{N} walks across the stage and only then notices [the price tag still on the jacket/one brown shoe and one black one/toilet paper stuck to a shoe]."],
    ["jealous", "{N} wanted the [main part/captain's armband/solo] more than anything. {M} got it, and now everyone is congratulating {M}.|{N}'s little brother gets [the big room/a new bike/a trip to the sea] that {N} had been asking for all year.|{N} watches {M} laughing with {N}'s best friend. Lately those two do everything together."],
    ["bored", "{N} has been sitting in the waiting room for two hours, with nothing to read and nobody to talk to. {N} has already counted the tiles twice.|It is the fourth time {N} hears the same [slide show/speech/story], word for word. {N} yawns.|{N}'s job today is to [stamp 900 identical forms/watch paint dry/sort grey buttons from other grey buttons]."],
    ["grateful", "{N}'s car broke down in the rain. A stranger stopped, got soaked, [changed the wheel/fixed the engine/pushed it to the garage] and wouldn't take any money.|While {N} was ill, {M} [cooked every meal/did all the shopping/walked the dog] for two weeks without being asked.|{N} couldn't afford the course. {M} quietly paid for it."],
    ["lonely", "{N} moved to a new city a month ago and knows nobody. Every evening {N} eats alone and looks at old photos of friends.|Since {M} moved away, {N} has nobody to talk to at [lunch/break/the club], and sits at an empty table.|It is {N}'s birthday, far from home. Nobody there knows, and there is no one to share the cake with."],
    ["angry", "{M} [copied {N}'s work/took {N}'s bike without asking/read {N}'s diary] on purpose, and then laughed about it.|{N} did all the work and {M} told the boss it was {M}'s own.|{N} sees somebody push in at the front of the queue, for the third time, and then [make a face/tell everyone to be quiet]."],
    ["curious", "{N} finds a small locked box in the garden, with strange letters carved on it. {N} keeps turning it over and wondering what is inside.|Every night at nine, a light blinks three times in the empty house across the street. {N} can't stop trying to work out why."],
  ] as [Emo, string][]).flatMap(([e, s]) => s.split("|").map((x): [Emo, string] => [e, x])),
  es: ([
    ["disappointed", "{N} esperaba [el recital/la excursión/las vacaciones en la playa/el paseo en barco] desde hacía semanas. Esta mañana se canceló.|{N} abrió la caja enorme esperando [una guitarra/un telescopio/unos patines]. Adentro había solo [cortinas viejas/papeles de embalar/repasadores].|{N} hizo dos horas de cola para [subir a la vuelta al mundo/probar la famosa torta/conseguir una foto firmada]. Se terminó justo antes de su turno.|{N} esperó toda la noche el llamado de una vieja amistad. El teléfono nunca sonó."],
    ["relieved", "{N} creía que había perdido para siempre [el pasaporte/la billetera/la llave de casa/el anillo]. Estaba en el bolsillo del abrigo.|[El gato/El perro/El loro] de {N} faltaba desde hacía tres días. Un vecino lo acaba de traer, sano y salvo.|{N} pensaba que en la consulta le iban a dar una mala noticia. Le sonríen y le dicen que está todo bien.|El avión se sacudió muchísimo durante [diez minutos/un cuarto de hora]. Ya aterrizó y {N} pisa tierra."],
    ["happy", "{N} deseó todo el año tener [un cachorro/una bicicleta/una batería]. Esta mañana hay una sorpresa con moño al lado de la cama: es justo eso.|La mejor amiga de {N}, que vive lejísimos, acaba de entrar de sorpresa en su [cumpleaños/fiesta de egresados].|A {N} le acaban de avisar que [nació el bebé y está muy bien/consiguieron la casa que querían/viene toda la familia para las fiestas]."],
    ["afraid", "{N} está en su casa sin nadie más, de noche, y oye [pasos en el altillo/que alguien prueba la puerta/un vidrio que se rompe abajo].|En el sendero de la montaña, {N} dobla y ve a pocos pasos [un oso/un puma/una serpiente enorme].|{N} va en un bote chiquito, lejos de la costa, cuando [las olas pasan por encima del borde/empieza a entrar agua/se larga una tormenta]."],
    ["proud", "{N} practicó [el violín/el discurso/la pirueta] todos los días durante meses. Esta noche le salió perfecto y el público se paró a aplaudir.|{N} armó [una radio/un bote/un barrilete] sin ninguna ayuda, y funciona a la primera.|Antes {N} casi no sabía nadar. Hoy [cruzó el lago/ganó la medalla del club/terminó la carrera larga]."],
    ["guilty", "{N} rompió [la ventana de un vecino/la cámara de una amiga/el juguete de un primo] y dejó que retaran a otra persona.|{N} prometió darle de comer [al pez/al conejo/al canario] del vecino y se olvidó. Ahora el animal se enfermó.|{N} contó un secreto que {M} le había confiado. {M} llora por eso."],
    ["embarrassed", "{N} saluda a los gritos a una amiga en [la calle/la estación/la biblioteca]. Es una desconocida, y todos miran.|Delante de todo el curso, {N} le dice “mamá” a la maestra sin querer.|{N} cruza el escenario y recién ahí se da cuenta de que lleva [la etiqueta del precio en la campera/un zapato marrón y otro negro/papel higiénico pegado al zapato]."],
    ["jealous", "{N} quería más que nada [el papel principal/la cinta de capitán/el solo]. Se lo dieron a {M}, y ahora todos felicitan a {M}.|Al hermanito de {N} le dan [la pieza grande/una bici nueva/un viaje al mar] que {N} venía pidiendo todo el año.|{N} mira a {M} reírse con su mejor amiga. Últimamente esas dos personas hacen todo juntas."],
    ["bored", "{N} lleva dos horas en la sala de espera, sin nada para leer ni nadie con quien charlar. Ya contó dos veces las baldosas.|Es la cuarta vez que {N} escucha [la misma charla/el mismo discurso/el mismo cuento], palabra por palabra. Bosteza.|Hoy el trabajo de {N} es [sellar 900 formularios iguales/mirar cómo se seca la pintura/separar botones grises de otros botones grises]."],
    ["grateful", "A {N} se le quedó el auto bajo la lluvia. Alguien que pasaba frenó, se empapó, [le cambió la rueda/le arregló el motor/lo empujó hasta el taller] y no quiso cobrarle nada.|Mientras {N} tenía fiebre, {M} [cocinó todos los días/hizo todas las compras/paseó al perro] durante dos semanas sin que nadie se lo pidiera.|{N} no podía pagar el curso. {M} lo pagó sin decir nada."],
    ["lonely", "{N} se mudó hace un mes a otra ciudad y no conoce a nadie. Todas las noches come sin compañía y mira fotos viejas de sus amigos.|Desde que {M} se mudó, {N} no tiene con quién hablar en [el almuerzo/el recreo/el club] y se sienta en una mesa vacía.|Es el cumpleaños de {N}, lejos de su casa. Allá nadie lo sabe, y no hay con quién compartir la torta."],
    ["angry", "{M} [le copió el trabajo a {N}/le sacó la bici a {N} sin pedir permiso/leyó el diario íntimo de {N}] a propósito, y encima se rio.|{N} hizo todo el trabajo y {M} le dijo a la jefa que era suyo.|{N} ve que alguien se cuela en la fila por tercera vez, y encima [hace burla/les pide silencio a los demás]."],
    ["curious", "{N} encuentra en el jardín una cajita cerrada, con letras raras talladas. No para de darla vuelta y de preguntarse qué habrá adentro.|Todas las noches a las nueve, una luz parpadea tres veces en la casa vacía de enfrente. {N} no deja de pensar por qué."],
  ] as [Emo, string][]).flatMap(([e, s]) => s.split("|").map((x): [Emo, string] => [e, x])),
};
export function feelItem(r: Rng, lang: Lang, i: number): Mc {
  const [e, t] = FEEL_ROWS[lang][i], names = r.shuffle(PEOPLE[lang]), w = lang === "es" ? 1 : 0;
  const wrong = r.shuffle(farFrom(e)).slice(0, 3), W = (x: Emo) => EMO_WORD[x][w];
  return { ans: W(e), wrong: wrong.map(W), display: { story: fill(r, lang, t, names), q: say(lang, `How does ${names[0]} most likely feel?`, `¿Qué siente ${names[0]}, lo más probable?`) }, meta: { emo: e },
    why: say(lang, `${W(e)}: ${REASON[e][0]}. The other feelings don't go with what happened.`, `${W(e)}: ${REASON[e][1]}. Los otros sentimientos no van con lo que pasó.`) };
}

/* change: a first feeling, then something happens that brings another one */
const FIRST: Record<Lang, [Emo, string][]> = {
  en: [["happy", "{N} is having a wonderful day."], ["bored", "{N} is bored, with nothing to do."], ["angry", "{N} is in a very bad mood after an argument."], ["afraid", "{N} has been worried all day."], ["proud", "{N} feels very pleased with a good mark."], ["lonely", "{N} feels a bit alone this week."]],
  es: [["happy", "{N} está teniendo un día hermoso."], ["bored", "{N} se aburre, sin nada para hacer."], ["angry", "{N} está de muy mal humor después de una discusión."], ["afraid", "{N} tuvo una preocupación todo el día."], ["proud", "{N} se siente muy bien por haberse sacado una buena nota."], ["lonely", "{N} siente que esta semana le falta compañía."]],
};
export function changeItem(r: Rng, lang: Lang, i: number): Mc {
  const [e, t] = FEEL_ROWS[lang][i], names = r.shuffle(PEOPLE[lang]);
  const f = r.pick(FIRST[lang].filter((x) => !near(x[0], e)));
  const wrong = [f[0], ...r.shuffle(farFrom(e).filter((x) => x !== f[0]))].slice(0, 3), W = (x: Emo) => EMO_WORD[x][lang === "es" ? 1 : 2];
  return { ans: W(e), wrong: wrong.map(W), display: { story: fill(r, lang, `${f[1]} ${say(lang, "Then this happens:", "Y entonces pasa esto:")} ${t}`, names), q: say(lang, "Which feeling most likely takes over now?", "¿Qué sentimiento aparece ahora, lo más probable?") }, meta: { emo: e, first: f[0] },
    why: say(lang, `${W(e)} takes over, because ${REASON[e][0]}. ${W(f[0])} was the feeling from before.`, `Aparece ${W(e).toLowerCase()}, porque ${REASON[e][1]}. ${W(f[0])} era el sentimiento de antes.`) };
}

/* help: "situation|kind reply"; the wrong ones are of fixed unkind kinds */
export const HELP_ROWS: Record<Lang, string[]> = {
  en: `{N} didn't get [the job/the place in the team/the part in the play] {N} wanted.|Say you're sorry it went that way and ask how {N} is doing
{N}'s [grandmother/old dog/cat] died yesterday.|Sit with {N} and listen if {N} wants to talk
{N} failed [a maths test/a driving test/an audition] after studying hard.|Say you know how hard {N} worked and offer to practise together
{N} has just moved to your [school/street/office] and stands alone.|Go over, say hello and invite {N} to join you
{N} is shaking before [a speech/a flight/an operation].|Tell {N} that being nervous is normal and stay close by
{N} dropped a tray and [the glasses broke/the food fell] in front of everyone.|Help pick things up and tell {N} it can happen to anyone
{N} is overwhelmed: three [reports/exams/deadlines] in one week.|Ask which one worries {N} most and help make a plan
{N} had a big row with [a brother/a best friend/a partner].|Let {N} tell you what happened without taking sides
{N} is ill at home and [misses the party/can't go to the match/misses the trip].|Send a message to say you miss {N} and offer to visit
{N}'s [painting/song/story] got a harsh review.|Tell {N} what you honestly liked and ask how the review felt
{N} can't sleep since [the burglary/the car crash/the storm].|Ask what would make {N} feel safer and take it seriously
{N} is the only one who didn't get the joke, and everybody laughs.|Explain it quietly to {N} without making fun
{N} forgot [the lines/the tune/the steps] in the middle of the show.|Tell {N} it took courage to go on and ask if a hug would help
{N} says nobody ever [calls/visits/invites] {N} anymore.|Say you're glad {N} told you and arrange to meet this week`.split("\n"),
  es: `A {N} no le dieron [el trabajo/el lugar en el equipo/el papel en la obra] que quería.|Decirle que lamentás que haya sido así y preguntarle cómo está
Ayer se murió [la abuela/el perro viejito/la gata] de {N}.|Sentarte a su lado y escuchar si tiene ganas de hablar
A {N} le fue mal en [la prueba de matemática/el examen de manejo/la audición] después de estudiar mucho.|Decirle que sabés cuánto se esforzó y ofrecerle practicar juntos
{N} acaba de llegar a tu [escuela/cuadra/oficina] y no tiene con quién estar.|Acercarte, saludar e invitar a {N} a sumarse
{N} tiembla antes de [un discurso/un vuelo/una operación].|Decirle que es normal tener nervios y quedarte cerca
A {N} se le cayó la bandeja y [se rompieron los vasos/se tiró toda la comida] delante de todos.|Ayudar a juntar y decirle que le puede pasar a cualquiera
{N} no da más: tres [informes/exámenes/entregas] en una semana.|Preguntarle cuál le preocupa más y ayudar a armar un plan
{N} tuvo una pelea grande con [un hermano/su mejor amiga/su pareja].|Dejar que te cuente lo que pasó sin tomar partido
{N} está con fiebre y [se pierde la fiesta/no puede ir al partido/se pierde el viaje].|Mandarle un mensaje para decirle que se le extraña y ofrecer una visita
A {N} le hicieron una crítica durísima de [su cuadro/su canción/su cuento].|Decirle qué te gustó de verdad y preguntarle cómo le cayó la crítica
{N} no puede dormir desde [el robo/el choque/la tormenta].|Preguntarle qué le daría más seguridad y tomarlo en serio
{N} es la única persona que no entendió el chiste, y todos se ríen.|Explicárselo en voz baja sin burlarte
{N} se olvidó [la letra/la melodía/los pasos] en medio de la función.|Decirle que hay que tener coraje para seguir y ofrecerle un abrazo
{N} dice que ya nadie [llama/visita/invita] a su casa.|Decirle que qué bueno que te lo contó y arreglar para verse esta semana`.split("\n"),
};
/** Unkind replies by kind; one of each of three kinds is offered. */
export const UNKIND: Record<Lang, Record<string, string[]>> = {
  en: {
    minimise: ["Say it's nothing and that other people have real problems", "Tell {N} to get over it, because it isn't a big deal"],
    blame: ["Explain to {N} calmly why it was really {N}'s own fault", "Remind {N} that you had warned about exactly this before"],
    boast: ["Tell {N} at length about how well things are going for you", "Say that you'd have handled it far better than {N} did"],
    ignore: ["Change the subject and start talking about your weekend plans", "Pretend you haven't noticed anything and look at your phone"],
    mock: ["Make a joke about it so that the others can have a good laugh", "Do a funny impression of {N} to lighten the mood for everybody"],
    spread: ["Tell as many people as you can so that everybody knows about it", "Post a photo of {N} online with a funny comment under it"],
  },
  es: {
    minimise: ["Decirle que no es nada y que otros tienen problemas de verdad", "Decirle que lo supere de una vez, porque no es para tanto"],
    blame: ["Explicarle con calma por qué en realidad es culpa suya", "Recordarle que vos ya le habías avisado que esto iba a pasar"],
    boast: ["Contarle con detalle lo bien que te está yendo a vos", "Decirle que vos lo habrías manejado muchísimo mejor"],
    ignore: ["Cambiar de tema y hablarle de tus planes para el fin de semana", "Hacer como que no notaste nada y ponerte a mirar el celular"],
    mock: ["Hacer un chiste sobre eso para que los demás se rían un rato", "Imitar a {N} de manera graciosa para animar a todo el mundo"],
    spread: ["Contárselo a toda la gente que puedas para que se entere", "Subir una foto de {N} a internet con un comentario gracioso"],
  },
};
export function helpItem(r: Rng, lang: Lang, i: number): Mc {
  const [s, good] = HELP_ROWS[lang][i].split("|"), names = r.shuffle(PEOPLE[lang]), f = (x: string) => fill(r, lang, x, names);
  const kinds = r.shuffle(Object.keys(UNKIND[lang])).slice(0, 3), forms: Record<string, string> = {};
  const wrong = kinds.map((k) => { const t = f(r.pick(UNKIND[lang][k])); forms[t] = k; return t; }), ans = f(good);
  forms[ans] = "kind";
  return { ans, wrong, display: { story: f(s), q: say(lang, "What would help most?", "¿Qué ayudaría más?") }, meta: { forms },
    why: say(lang, `“${ans}” takes ${names[0]}'s feelings seriously and offers something. The others play it down, blame, laugh or look away.`, `“${ans}” toma en serio lo que siente ${names[0]} y ofrece algo. Las otras le quitan importancia, culpan, se burlan o miran para otro lado.`) };
}

/* sarcasm: "situation|what is said|what is meant|the words taken at face value|something else" */
export const SARC_ROWS: Record<Lang, string[]> = {
  en: `It has rained every day of {N}'s [holiday/camping trip/week at the beach].|What glorious weather!|The weather has been awful|The weather has been lovely|The weather will change tomorrow
{M} arrives an hour late to [dinner/the meeting/rehearsal].|Thanks for being so punctual!|{M} is far too late|{M} came right on time|{M} should have brought something
{N} spends all day cleaning. {M} walks in with [muddy boots/a dripping umbrella/a sandy dog].|Oh, perfect, just what the floor needed!|{M} is making the floor dirty again|The floor looks better this way|The floor should be painted
The bus {N} takes breaks down for the third time this week.|I do love a reliable bus!|This bus can't be relied on|This bus never lets anyone down|This bus goes too fast
{M} [ate the whole cake/drank all the juice/took the last sandwich] without asking anyone.|How kind of you to leave us some!|{M} was selfish|{M} was generous|{M} was still hungry
{N} waits 40 minutes on the phone, listening to the same tune.|What wonderful service!|The service is terrible|The service is excellent|The tune is very pretty
{M} sings badly out of tune all through the [car journey/wedding/bus ride].|You should sell tickets!|{M}'s singing is hard to listen to|{M}'s singing is superb|{M} should sing something else in the car
{N}'s new umbrella falls apart in the first gust of wind.|Well, that was money well spent!|The umbrella was a waste of money|The umbrella was a very good buy|The umbrella was expensive for its size
{M} explains something {N} has taught for twenty years.|Wow, I would never have known!|{N} knew it perfectly well|{N} has just learnt something new|{N} wants to hear it again
The hotel room has no window and smells of [fish/paint/old socks].|Ah, pure luxury!|The room is dreadful|The room is very elegant|The room is quite expensive
{N} trips, spills the coffee and misses the train, all before eight.|My day is off to a great start!|The morning has gone badly|The morning has gone very well|The morning has gone by slowly
{M} watches {N} carry six heavy boxes and doesn't move a finger.|Don't strain yourself!|{M} should be helping|{M} needs to rest a bit more|{M} is doing too much already`.split("\n"),
  es: `Llovió todos los días [de las vacaciones/del campamento/de la semana en la playa] de {N}.|¡Qué tiempo espectacular!|El tiempo estuvo horrible|El tiempo estuvo hermoso|El tiempo va a cambiar mañana
{M} llega una hora tarde [a la cena/a la reunión/al ensayo].|¡Gracias por la puntualidad!|{M} llegó demasiado tarde|{M} llegó justo a horario|{M} tendría que haber traído algo
{N} limpió todo el día. Entra {M} con [las botas embarradas/un paraguas chorreando/el perro lleno de arena].|¡Ah, justo lo que le faltaba al piso!|{M} está ensuciando el piso de nuevo|Así el piso queda más lindo|Habría que pintar el piso
El colectivo de {N} se rompe por tercera vez en la semana.|¡Da gusto un colectivo tan confiable!|Con este colectivo no se puede contar|Este colectivo nunca falla|Este colectivo va demasiado rápido
{M} se [comió toda la torta/tomó todo el jugo/llevó el último sándwich] sin preguntarle a nadie.|¡Qué amable, nos dejaste un montón!|{M} fue egoísta|{M} pensó en los demás|{M} todavía tenía hambre
{N} espera 40 minutos en el teléfono con la misma musiquita.|¡Qué atención de primera!|La atención es pésima|La atención es excelente|La musiquita es muy linda
{M} canta desafinando durante todo [el viaje/el casamiento/el recorrido].|¡Tendrías que cobrar entrada!|Cuesta escuchar cantar a {M}|{M} canta maravillosamente|{M} debería cantar otra cosa en el camino
El paraguas nuevo de {N} se desarma con la primera ráfaga.|¡Qué plata bien gastada!|El paraguas fue plata tirada|El paraguas fue una compra excelente|El paraguas era caro para su tamaño
{M} le explica a {N} algo que {N} enseña desde hace veinte años.|¡No me digas, nunca lo hubiera sabido!|{N} ya lo sabía de sobra|{N} acaba de aprender algo nuevo|{N} quiere escucharlo otra vez
La habitación del hotel no tiene ventana y huele a [pescado/pintura/medias viejas].|¡Esto sí que es lujo!|La habitación es espantosa|La habitación es muy elegante|La habitación es bastante cara
{N} se tropieza, vuelca el café y pierde el tren, todo antes de las ocho.|¡Qué bien arrancó el día!|La mañana viene muy mal|La mañana viene muy bien|La mañana se está haciendo lenta
{M} mira a {N} cargar seis cajas pesadas y no mueve un dedo.|¡No te vayas a cansar!|{M} tendría que ayudar|{M} necesita descansar un poco más|{M} ya está haciendo demasiado`.split("\n"),
};
export function sarcItem(r: Rng, lang: Lang, i: number): Mc {
  const names = r.shuffle(PEOPLE[lang]), [story, quote, ans, lit, other] = SARC_ROWS[lang][i].split("|").map((x) => capFirst(fill(r, lang, x, names)));
  const plain = say(lang, `${names[0]} isn't talking about what happened`, `${names[0]} no está hablando de lo que pasó`);
  return { ans, wrong: [lit, other, plain], display: { story: `${story} ${say(lang, `${names[0]} says:`, `${names[0]} dice:`)}`, quote }, meta: { row: i },
    why: say(lang, `“${quote}” can't be meant literally here. It's sarcasm: the words say the opposite of what is meant. ${ans}.`, `Acá “${quote}” no se puede decir en serio. Es sarcasmo: las palabras dicen lo contrario de lo que se piensa. ${ans}.`) };
}

/* fauxpas: "what the speaker doesn't know|the hurtful remark|a harmless remark|the other's answer" */
export const FAUX_ROWS: Record<Lang, string[]> = {
  en: `{M} knitted the [scarf/hat/sweater] on the chair. {N} doesn't know who made it.|What an ugly thing! Who would wear that?|What a warm colour! Whose is it?|I made it myself.
{M} has just lost {M}'s job. {N} hasn't heard.|People without a job are simply lazy.|Is there any coffee left?|I was let go on Monday.
{M} painted the picture in the [hall/kitchen/waiting room]. {N} has never seen it before.|My little cousin paints better than this.|Look how the light falls on it.|I painted that one.
{M} is allergic to dogs and has had to give away a puppy. {N} doesn't know.|Only a heartless person gives a dog away.|Shall we walk through the park?|I had to give mine away last week.
{M} cooked the [soup/stew/pie] on the table. {N} thinks it came from the shop.|This is the worst thing I've eaten this year.|May I have a little more bread?|I spent all morning cooking it.
{M} has failed the driving test for the third time. {N} doesn't know.|You'd have to be a fool to fail that test.|I'm thinking of coming by bus.|I failed again yesterday.
{M} got a new haircut this morning and isn't sure about it. {N} sees a photo of the same haircut in a magazine.|Who on earth would pay for hair like that?|This magazine is from last month.|I've just paid for it.
{M}'s brother is the referee. {N} doesn't know that they are related.|That referee must be blind or stupid.|It's getting cold. Do you want my jacket?|That's my brother.
{M} chose the restaurant for tonight. {N} thinks it was somebody else.|Whoever picked this place has no taste at all.|I'll have the fish, I think.|I picked it.
{M} gave {N} a vase last year. {N} has forgotten who it came from.|This vase is hideous. I don't know why I keep it.|These flowers will need water.|It was my present.
{M} grew up in the [village/town/street] they are driving through. {N} doesn't know.|Imagine having to live in a dump like this!|Is this the road to the lake?|I was born here.
{M} wrote the play they have just watched, under another name. {N} has no idea.|I nearly died of boredom. What rubbish.|Shall we get something to eat now?|I wrote it.`.split("\n"),
  es: `{M} tejió [la bufanda/el gorro/el pulóver] que está en la silla. {N} no sabe quién lo hizo.|¡Qué cosa más fea! ¿Quién se pondría eso?|¡Qué color tan cálido! ¿De quién es?|Lo tejí yo.
{M} acaba de quedarse sin trabajo. {N} no se enteró.|La gente sin trabajo es vaga y punto.|¿Queda un poco de café?|A mí me echaron el lunes.
{M} pintó el cuadro [del pasillo/de la cocina/de la sala de espera]. {N} no lo había visto nunca.|Mi primito pinta mejor que esto.|Mirá cómo le da la luz.|Ese lo pinté yo.
{M} tiene alergia y tuvo que regalar a su cachorro. {N} no lo sabe.|Hay que no tener corazón para regalar un perro.|¿Vamos caminando por la plaza?|Yo tuve que regalar al mío la semana pasada.
{M} cocinó [la sopa/el guiso/la tarta] que está en la mesa. {N} cree que es comprado.|Es lo peor que comí en el año.|¿Me pasás un poco más de pan?|Estuve cocinando toda la mañana.
{M} reprobó el examen de manejo por tercera vez. {N} no lo sabe.|Hay que ser muy inútil para reprobar ese examen.|Creo que voy a venir en colectivo.|Ayer reprobé otra vez.
{M} se cortó el pelo esta mañana y no le convence. {N} ve en una revista una foto con el mismo corte.|¿Quién va a pagar por un pelo así?|Esta revista es del mes pasado.|Yo acabo de pagar por eso.
El hermano de {M} es el árbitro. {N} no sabe que son familia.|Ese árbitro es ciego o es tonto.|Está refrescando. ¿Querés mi campera?|Es mi hermano.
{M} eligió el restaurante de esta noche. {N} cree que fue otra persona.|El que eligió este lugar no tiene nada de gusto.|Creo que voy a pedir el pescado.|Lo elegí yo.
{M} le regaló a {N} un florero el año pasado. {N} ya no se acuerda de quién se lo dio.|Este florero es un espanto. No sé por qué lo guardo.|A estas flores les va a hacer falta agua.|Te lo regalé yo.
{M} se crio en [el pueblo/el barrio/la calle] por donde van pasando. {N} no lo sabe.|¡Mirá si tuvieras que vivir en un lugar tan horrible!|¿Por acá se va al lago?|Yo nací acá.
{M} escribió con otro nombre la obra que acaban de ver. {N} no tiene idea.|Casi me muero de aburrimiento. ¡Qué porquería!|¿Vamos a comer algo?|La escribí yo.`.split("\n"),
};
/** who: 0 = the one quoted slipped, 1 = the other one did (earlier in the story), 2 = nobody. */
export function fauxItem(r: Rng, lang: Lang, i: number) {
  const names = r.shuffle(PEOPLE[lang]), [N, M] = names, who = r.pick([0, 1, 2]) as 0 | 1 | 2;
  const [s, bad, ok, reply] = FAUX_ROWS[lang][i].split("|").map((x) => fill(r, lang, x, names));
  const says = (n: string) => say(lang, `${n} says:`, `${n} dice:`);
  return who === 1 ? { story: `${s} ${says(N)} “${bad}” ${say(lang, `${M} answers:`, `${M} contesta:`)}`, quote: reply, a: M, b: N, who }
    : { story: `${s} ${says(N)}`, quote: who === 0 ? bad : ok, a: N, b: M, who };
}

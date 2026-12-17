// Hand-written banks for the second EXI set (gens/exi2.ts), 2026-10-25. NOT from the
// prototype. Logic, not beliefs: every answer follows from the words alone. Three tiers
// (d 1-3, 4-7, 8-10); EN and ES (rioplatense).

import type { Tiers } from "./lin2_data.ts";

/** What's assumed: [argument, the gap it relies on, wrong x3 (true-ish or beside the point)] */
export type Assume = [string, string, string[]];
export const ASSUME: { en: Tiers<Assume>; es: Tiers<Assume> } = {
  // Dec-2026 audit: the wrong options were short and the gap long, so "pick the longest" scored
  // 29 of 30. They now say the same things at the same length (bank test: answer longest <= 2 of 5).
  en: [
    [
      ["Lena has the most followers, so her advice must be the best.", "Being popular means being right.", ["Lena gives advice to a lot of people online.", "Her followers read every post she writes.", "Advice can be good or bad, whoever gives it."]],
      ["This phone is the most expensive, so it must be the best.", "A higher price means better quality.", ["Expensive phones are sold in this shop too.", "The phone came out only a few months ago.", "Most people would like to own a good phone."]],
      ["It rained every day last week, so it will rain tomorrow.", "The weather will keep doing what it did last week.", ["Rain is annoying when you have to go out.", "Last week felt longer than usual to everyone.", "Tomorrow is a weekday, so lots of people will be outside."]],
      ["Max didn't answer my message, so he must be angry with me.", "Not answering can only mean being angry.", ["Max has a phone and can read his messages.", "My message was about something important.", "Max is often busy at this time of day."]],
      ["That restaurant is always full, so the food must be good.", "A busy restaurant means good food.", ["The restaurant is big enough for a lot of people.", "People like to eat out at the weekend.", "Good food usually costs a bit more money."]],
    ],
    [
      ["Students who use phones in class get lower grades, so banning phones will raise grades.", "The phones cause the lower grades, not something else.", ["Most students own a phone and bring it to class.", "Grades matter to students, parents and teachers.", "The school is allowed to make rules about phones in class."]],
      ["Traffic in our town is terrible, so we need a new road.", "A new road would reduce the traffic.", ["The town already has a few main roads.", "Traffic is annoying for everyone who drives in town.", "Building roads costs the town a lot of money."]],
      ["Ana got the job because she went to the best university.", "Her university is the reason she was chosen.", ["Ana applied for the job with a good letter.", "The job was hard to get, with many applicants.", "Her university teaches many different subjects."]],
      ["The new medicine works: everyone who took it got better.", "They wouldn't have got better without it.", ["The medicine is new and was only just approved.", "The people who took it were ill before.", "Some medicines can help people get better."]],
      ["Leo is a great pianist, so he'll be a great piano teacher.", "Being good at something means you can teach it well.", ["Leo plays the piano and practises every day.", "Teachers need students who want to learn.", "Piano lessons usually cost a lot of money each month."]],
    ],
    [
      ["Crime went down after the city put up street lights, so the lights reduced crime.", "Nothing else that changed at the same time explains the drop.", ["Street lights cost the city a lot of money to put up.", "Crime is a problem in many parts of the city.", "The city has many streets that used to be dark at night."]],
      ["Most people in our survey liked the new logo, so most of our customers will like it.", "The people surveyed are like our customers.", ["Logos matter a great deal to most companies.", "The survey took a long time to carry out.", "Our customers buy products from us every month."]],
      ["If we lower our prices we'll sell more, so we'll make more money.", "Selling more will make up for the lower price.", ["Prices can change from one month to the next.", "The shop wants to earn more money this year.", "The products are good enough for people to like them."]],
      ["Adults find this puzzle hard, so children will find it even harder.", "Children do worse than adults at this kind of puzzle.", ["The puzzle is printed in a book for all ages.", "Adults like doing puzzles in their free time.", "Hard puzzles are unfair to people who are new to them."]],
      ["Nobody has complained about the new rule, so everyone must be happy with it.", "Unhappy people would have complained.", ["The rule is new and started this month.", "Rules can change if enough people ask.", "Complaints take time to write and send in."]],
    ],
  ],
  es: [
    [
      ["Lena tiene más seguidores que nadie, así que sus consejos tienen que ser los mejores.", "Ser popular significa tener razón.", ["Lena da consejos a mucha gente por internet.", "Sus seguidores leen todo lo que publica.", "Los consejos pueden ser buenos o malos, los dé quien los dé."]],
      ["Este celular es el más caro, así que tiene que ser el mejor.", "Un precio más alto significa mejor calidad.", ["En este negocio también venden celulares caros.", "El celular salió hace pocos meses.", "A casi todos les gustaría tener un buen celular."]],
      ["Llovió todos los días la semana pasada, así que mañana va a llover.", "El tiempo va a seguir igual que la semana pasada.", ["La lluvia molesta cuando tenés que salir.", "La semana pasada se hizo larga para todos.", "Mañana es día de semana, así que mucha gente va a salir."]],
      ["Max no me contestó el mensaje, así que debe estar enojado conmigo.", "No contestar solo puede significar estar enojado.", ["Max tiene celular y puede leer sus mensajes.", "Mi mensaje era sobre algo importante.", "Max suele estar ocupado a esta hora del día."]],
      ["Ese restaurante siempre está lleno, así que la comida tiene que ser buena.", "Un restaurante lleno significa buena comida.", ["El restaurante es grande y entra mucha gente.", "A la gente le gusta salir a comer los fines de semana.", "La buena comida suele costar un poco más."]],
    ],
    [
      ["Los alumnos que usan el celular en clase sacan peores notas, así que prohibirlo va a mejorar las notas.", "El celular causa las malas notas, y no otra cosa.", ["Casi todos los alumnos tienen celular y lo llevan a clase.", "Las notas les importan a alumnos, padres y docentes.", "La escuela puede poner reglas sobre el celular en clase."]],
      ["El tránsito en el pueblo es terrible, así que hace falta una ruta nueva.", "Una ruta nueva reduciría el tránsito.", ["El pueblo ya tiene algunas rutas principales.", "El tránsito molesta a todos los que manejan en el pueblo.", "Hacer rutas le cuesta mucha plata al pueblo."]],
      ["Ana consiguió el trabajo porque fue a la mejor universidad.", "La universidad es la razón por la que la eligieron.", ["Ana se postuló al trabajo con una buena carta.", "El trabajo era difícil de conseguir, con muchos postulantes.", "Su universidad enseña muchas materias distintas."]],
      ["El remedio nuevo funciona: todos los que lo tomaron se curaron.", "No se habrían curado sin el remedio.", ["El remedio es nuevo y lo aprobaron hace poco.", "Las personas que lo tomaron estaban enfermas antes.", "Algunos remedios ayudan a que la gente se cure."]],
      ["Leo es un gran pianista, así que va a ser un gran profesor de piano.", "Ser bueno en algo significa saber enseñarlo bien.", ["Leo toca el piano y practica todos los días.", "Los profesores necesitan alumnos con ganas de aprender.", "Las clases de piano suelen costar mucha plata por mes."]],
    ],
    [
      ["Los robos bajaron después de que la ciudad puso faroles, así que los faroles redujeron los robos.", "Ninguna otra cosa que cambió en ese momento explica la baja.", ["Poner los faroles le costó mucha plata a la ciudad.", "Los robos son un problema en muchas partes de la ciudad.", "La ciudad tiene muchas calles que antes estaban oscuras de noche."]],
      ["A la mayoría de los encuestados les gustó el logo nuevo, así que a la mayoría de los clientes les va a gustar.", "Los encuestados se parecen a nuestros clientes.", ["Los logos les importan mucho a casi todas las empresas.", "La encuesta llevó mucho tiempo de preparar.", "Nuestros clientes nos compran productos todos los meses."]],
      ["Si bajamos los precios vamos a vender más, así que vamos a ganar más plata.", "Vender más va a compensar el precio más bajo.", ["Los precios pueden cambiar de un mes a otro.", "El negocio quiere ganar más plata este año.", "Los productos son lo bastante buenos como para gustar."]],
      ["A los adultos este acertijo les cuesta, así que a los chicos les va a costar todavía más.", "A los chicos les va peor que a los adultos con este tipo de acertijo.", ["El acertijo está en un libro para todas las edades.", "A los adultos les gusta hacer acertijos en su tiempo libre.", "Los acertijos difíciles son injustos con los que recién empiezan a hacerlos."]],
      ["Nadie se quejó de la regla nueva, así que todos deben estar contentos con ella.", "Los que no están contentos se habrían quejado.", ["La regla es nueva y empezó este mes.", "Las reglas pueden cambiar si mucha gente lo pide.", "Las quejas llevan tiempo de escribir y presentar."]],
    ],
  ],
};

/** Says and unsays: [the self-defeating statement, three that are consistent] */
export type Contra = [string, string[]];
export const CONTRA: { en: Tiers<Contra>; es: Tiers<Contra> } = {
  en: [
    [
      ["Buy this pen and get a free gift for only $10 more.", ["Buy this pen today and get a gift worth $10 with it.", "Gifts are sometimes worth more than the pen you buy.", "This pen costs $10 in most shops in the city."]],
      ["We have a strict open-door policy: the door is always locked.", ["Our door is locked at night, when the office is closed.", "We prefer to keep the door open for anyone who needs us all day.", "Strict rules can be useful when lots of people use one room."]],
      ["I never say never.", ["I rarely say never.", "Never is a strong word.", "Some people often say never."]],
      ["Nobody goes to that café any more: it's always too crowded.", ["That café is crowded at lunchtime, so we go somewhere else.", "Fewer people go to that café now that the prices went up.", "Crowded cafés can be noisy, so it's hard to talk in them."]],
      ["The only rule here is that there are no rules.", ["There are very few rules here, and most are about safety.", "The main rule here is to be kind to everyone.", "Some places have no written rules at all."]],
    ],
    [
      ["I know for certain that nobody can know anything for certain.", ["Some things are hard to know for certain, even for experts.", "I might be wrong about this, so please check it yourself.", "Most rules have exceptions, and this one probably does too."]],
      ["There is no such thing as truth, and that's the truth.", ["The truth can be hard to find when people tell different stories.", "People disagree about what is true.", "Some statements are false, even when many people believe them."]],
      ["Never trust anyone, and trust me on that.", ["It takes time to trust someone you've just met.", "Some people are hard to trust.", "Trust can be lost quickly and won back slowly."]],
      ["Please ignore this sign.", ["Please read this sign carefully.", "Some signs get ignored by everyone.", "This sign is new."]],
      ["Always avoid absolutes.", ["Absolutes are often wrong.", "Try to avoid exaggerating.", "Some words are stronger than others."]],
    ],
    [
      ["All generalisations are false.", ["Many generalisations are false.", "Some generalisations are useful.", "Generalisations can be unfair."]],
      ["Every rule has an exception, without exception.", ["Most rules have an exception.", "This rule has one exception.", "Some rules have no exceptions."]],
      ["Words can't describe anything.", ["Some feelings are hard to describe.", "Words can describe many things.", "Pictures can describe things too."]],
      ["You should never follow anyone's advice.", ["You should think about advice before following it.", "Some advice is bad.", "Advice from friends can help."]],
      ["Everything I say is wrong, including this.", ["Some things I say are wrong.", "I am often wrong.", "Everyone is wrong sometimes."]],
    ],
  ],
  es: [
    [
      ["Comprá esta birome y llevate un regalo gratis por solo $10 más.", ["Comprá esta birome hoy y llevate un regalo que vale $10.", "A veces el regalo vale más que la birome que comprás.", "Esta birome cuesta $10 en casi todos los negocios del barrio."]],
      ["Tenemos una política estricta de puertas abiertas: la puerta está siempre cerrada con llave.", ["La puerta se cierra con llave de noche, cuando la oficina ya cerró.", "Preferimos tener la puerta abierta todo el día para cualquiera que necesite hablar con nosotros.", "Las reglas estrictas pueden servir cuando mucha gente usa el mismo lugar."]],
      ["Yo nunca digo nunca.", ["Casi nunca digo nunca.", "Nunca es una palabra fuerte.", "Hay gente que dice nunca muy seguido."]],
      ["Nadie va más a ese café: está siempre lleno.", ["Ese café se llena al mediodía, así que vamos a otro.", "Ahora va menos gente a ese café porque subieron los precios.", "Los cafés llenos pueden ser ruidosos."]],
      ["La única regla acá es que no hay reglas.", ["Acá hay muy pocas reglas.", "La regla principal acá es ser amable.", "Algunos lugares no tienen reglas escritas."]],
    ],
    [
      ["Sé con total certeza que nadie puede saber nada con certeza.", ["Algunas cosas son difíciles de saber con certeza, incluso para los expertos.", "Puedo estar equivocado en esto, así que fijate vos también.", "Casi todas las reglas tienen excepciones."]],
      ["La verdad no existe, y esa es la verdad.", ["La verdad puede ser difícil de encontrar.", "La gente no se pone de acuerdo sobre qué es verdad.", "Algunas afirmaciones son falsas."]],
      ["No confíes en nadie, y creeme que es así.", ["Lleva tiempo confiar en alguien que recién conocés.", "En algunas personas cuesta confiar.", "La confianza se pierde rápido y se recupera despacio."]],
      ["Por favor, ignorá este cartel.", ["Por favor, leé este cartel con atención.", "Algunos carteles los ignora todo el mundo.", "Este cartel es nuevo."]],
      ["Evitá siempre los absolutos.", ["Los absolutos suelen estar equivocados.", "Tratá de no exagerar.", "Algunas palabras son más fuertes que otras."]],
    ],
    [
      ["Todas las generalizaciones son falsas.", ["Muchas generalizaciones son falsas.", "Algunas generalizaciones son útiles.", "Las generalizaciones pueden ser injustas."]],
      ["Toda regla tiene una excepción, sin excepción.", ["Casi todas las reglas tienen una excepción.", "Esta regla tiene una excepción.", "Algunas reglas no tienen excepciones."]],
      ["Las palabras no pueden describir nada.", ["Algunos sentimientos son difíciles de describir.", "Las palabras pueden describir muchas cosas.", "Las imágenes también pueden describir cosas."]],
      ["Nunca sigas el consejo de nadie.", ["Pensá un consejo antes de seguirlo.", "Algunos consejos son malos.", "Los consejos de amigos pueden ayudar."]],
      ["Todo lo que digo está mal, incluido esto.", ["Algunas cosas que digo están mal.", "Me equivoco seguido.", "Todos nos equivocamos a veces."]],
    ],
  ],
};

/** Wason, people version (d 1-3): [rule, what each card is, P-true, P-false, Q-true, Q-false] */
export type Deontic = [string, string, string, string, string, string];
export const DEONTIC: { en: Deontic[]; es: Deontic[] } = {
  en: [
    ["If someone is riding a bike, they must wear a helmet.", "Each card is a person: one side says what they're doing, the other what they're wearing.", "Riding a bike", "Walking", "Helmet", "No helmet"],
    ["If someone swims in the pool, they must wear a swim cap.", "Each card is a person: one side says what they're doing, the other what's on their head.", "Swimming", "Sunbathing", "Swim cap", "No cap"],
    ["If a parcel is sent express, it must have a red sticker.", "Each card is a parcel: one side says how it's sent, the other what sticker it has.", "Express", "Standard", "Red sticker", "No sticker"],
  ],
  es: [
    ["Si alguien anda en bici, tiene que usar casco.", "Cada carta es una persona: de un lado dice qué está haciendo y del otro qué tiene puesto.", "Anda en bici", "Camina", "Con casco", "Sin casco"],
    ["Si alguien nada en la pileta, tiene que usar gorra de natación.", "Cada carta es una persona: de un lado dice qué hace y del otro qué tiene en la cabeza.", "Nada", "Toma sol", "Con gorra", "Sin gorra"],
    ["Si un paquete va urgente, tiene que tener una etiqueta roja.", "Cada carta es un paquete: de un lado dice cómo se envía y del otro qué etiqueta tiene.", "Urgente", "Común", "Etiqueta roja", "Sin etiqueta"],
  ],
};

/** Needed or enough: things you can do and what you have. [act, cond] */
export const NECSUF_DOMAINS: { en: [string, string][]; es: [string, string][] } = {
  en: [["get into the concert", "a ticket"], ["swim in the pool", "a wristband"], ["borrow books", "a library card"], ["park here", "a permit"], ["open the safe", "the code"]],
  es: [["entrar al recital", "una entrada"], ["nadar en la pileta", "una pulsera"], ["sacar libros", "un carné de la biblioteca"], ["estacionar acá", "un permiso"], ["abrir la caja fuerte", "el código"]],
};

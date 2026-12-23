// Items added on top of the prototype's banks (2026-12-21, players: the same questions kept coming
// back). data.ts is extracted from the prototype and never hand-edited, so they live here. New items
// go at the END of a list: their index is what sessions remember as already asked.
// Rule for every item: exactly one defensible answer. For odd-one-out, check legs, wings, size,
// habitat and colour too, not only the group (players: SNAKE is the only one without legs).

/** Analogies: [difficulty, en, es, why en, why es]; the answer is option 0 before shuffling. */
export type Analogy4 = [string, string, string, string[]];
export const ANALOGIES_MORE: [number, Analogy4, Analogy4, string, string][] = [
  [1, ["big", "small", "fast", ["slow", "quick", "run", "car"]], ["grande", "chico", "rápido", ["lento", "veloz", "correr", "auto"]], "Small is the opposite of big; slow is the opposite of fast.", "Chico es lo contrario de grande; lento es lo contrario de rápido."],
  [1, ["dog", "bark", "cat", ["meow", "fur", "milk", "paw"]], ["perro", "ladrido", "gato", ["maullido", "pelo", "leche", "pata"]], "A dog's sound is a bark; a cat's sound is a meow.", "El sonido del perro es el ladrido; el del gato es el maullido."],
  [2, ["eye", "see", "ear", ["hear", "sound", "nose", "music"]], ["ojo", "ver", "oído", ["oír", "sonido", "nariz", "música"]], "The eye is for seeing; the ear is for hearing.", "El ojo sirve para ver; el oído sirve para oír."],
  [2, ["foot", "sock", "hand", ["glove", "finger", "arm", "ring"]], ["pie", "media", "mano", ["guante", "dedo", "brazo", "anillo"]], "A sock covers the foot; a glove covers the hand. A ring only goes on a finger.", "La media cubre el pie; el guante cubre la mano. El anillo va solo en un dedo."],
  [3, ["baker", "bread", "tailor", ["suit", "needle", "scissors", "shop"]], ["panadero", "pan", "sastre", ["traje", "aguja", "tijera", "negocio"]], "A baker makes bread; a tailor makes suits. The needle and scissors are tools.", "El panadero hace pan; el sastre hace trajes. La aguja y la tijera son herramientas."],
  [3, ["car", "garage", "plane", ["hangar", "runway", "pilot", "wing"]], ["auto", "garaje", "avión", ["hangar", "pista", "piloto", "ala"]], "A car is kept in a garage; a plane is kept in a hangar. The runway is for taking off and landing.", "El auto se guarda en el garaje; el avión se guarda en el hangar. La pista es para despegar y aterrizar."],
  [4, ["thermometer", "temperature", "clock", ["time", "alarm", "wrist", "numbers"]], ["termómetro", "temperatura", "reloj", ["hora", "alarma", "muñeca", "números"]], "A thermometer shows the temperature; a clock shows the time.", "El termómetro muestra la temperatura; el reloj muestra la hora."],
  [4, ["leaf", "tree", "petal", ["flower", "stem", "garden", "root"]], ["hoja", "árbol", "pétalo", ["flor", "tallo", "jardín", "raíz"]], "A leaf is part of a tree; a petal is part of a flower.", "La hoja es parte del árbol; el pétalo es parte de la flor."],
  [4, ["chapter", "novel", "scene", ["play", "actor", "stage", "costume"]], ["capítulo", "novela", "escena", ["obra de teatro", "actor", "escenario", "vestuario"]], "A novel is divided into chapters; a play is divided into scenes. The stage is where it is performed.", "Una novela se divide en capítulos; una obra de teatro se divide en escenas. El escenario es donde se representa."],
  [5, ["thirst", "drink", "tiredness", ["rest", "bed", "yawn", "work"]], ["sed", "beber", "cansancio", ["descansar", "cama", "bostezo", "trabajar"]], "You end thirst by drinking and tiredness by resting. The yawn is only a sign of it.", "La sed se va al beber y el cansancio al descansar. El bostezo es solo una señal."],
  [5, ["captain", "ship", "mayor", ["city", "vote", "country", "law"]], ["capitán", "barco", "intendente", ["ciudad", "voto", "país", "ley"]], "A captain is in charge of a ship; a mayor is in charge of a city. A president runs a country.", "El capitán está a cargo del barco; el intendente está a cargo de la ciudad. El país lo gobierna un presidente."],
  [6, ["pack", "wolves", "shoal", ["fish", "birds", "sheep", "water"]], ["jauría", "perros", "cardumen", ["peces", "pájaros", "ovejas", "agua"]], "A pack is a group of wolves; a shoal is a group of fish.", "Una jauría es un grupo de perros; un cardumen es un grupo de peces."],
  [6, ["architect", "blueprint", "cook", ["recipe", "meal", "kitchen", "apron"]], ["arquitecto", "plano", "cocinero", ["receta", "comida", "cocina", "delantal"]], "An architect's instructions are the blueprint; a cook's are the recipe. The meal is the result, like the building.", "Las instrucciones del arquitecto son el plano; las del cocinero, la receta. La comida es el resultado, como el edificio."],
  [7, ["archipelago", "islands", "constellation", ["stars", "planets", "sky", "galaxies"]], ["archipiélago", "islas", "constelación", ["estrellas", "planetas", "cielo", "galaxias"]], "An archipelago is a group of islands; a constellation is a group of stars.", "Un archipiélago es un grupo de islas; una constelación es un grupo de estrellas."],
  [7, ["cure", "illness", "solution", ["problem", "answer", "success", "idea"]], ["cura", "enfermedad", "solución", ["problema", "respuesta", "éxito", "idea"]], "A cure ends an illness; a solution ends a problem.", "Una cura termina con una enfermedad; una solución termina con un problema."],
  [8, ["ornithologist", "birds", "entomologist", ["insects", "words", "fossils", "fish"]], ["ornitólogo", "aves", "entomólogo", ["insectos", "palabras", "fósiles", "peces"]], "Ornithologists study birds; entomologists study insects. Words belong to etymologists.", "Los ornitólogos estudian las aves; los entomólogos, los insectos. De las palabras se ocupan los etimólogos."],
  [8, ["inhale", "exhale", "import", ["export", "buy", "customs", "country"]], ["inhalar", "exhalar", "importar", ["exportar", "comprar", "aduana", "país"]], "Inhaling takes in and exhaling lets out; importing brings in and exporting sends out.", "Inhalar es meter aire y exhalar es sacarlo; importar es traer de afuera y exportar es mandar afuera."],
  [9, ["monarchy", "king", "plutocracy", ["the wealthy", "the army", "the clergy", "the elderly"]], ["monarquía", "rey", "plutocracia", ["los ricos", "los militares", "el clero", "los ancianos"]], "In a monarchy a king rules; in a plutocracy the wealthy rule.", "En una monarquía gobierna un rey; en una plutocracia gobiernan los ricos."],
  [9, ["nocturnal", "night", "diurnal", ["day", "dawn", "week", "winter"]], ["nocturno", "noche", "diurno", ["día", "amanecer", "semana", "invierno"]], "Nocturnal means active at night; diurnal means active by day.", "Nocturno es lo que ocurre de noche; diurno, lo que ocurre de día."],
  [10, ["octagon", "8 sides", "dodecagon", ["12 sides", "10 sides", "20 sides", "2 sides"]], ["octógono", "8 lados", "dodecágono", ["12 lados", "10 lados", "20 lados", "2 lados"]], "An octagon has 8 sides; a dodecagon has 12 (dodeca = twelve). A decagon has 10.", "Un octógono tiene 8 lados; un dodecágono tiene 12 (dodeca = doce). El decágono tiene 10."],
  [10, ["triangle", "180°", "quadrilateral", ["360°", "270°", "90°", "540°"]], ["triángulo", "180°", "cuadrilátero", ["360°", "270°", "90°", "540°"]], "The angles of a triangle add up to 180°; those of a quadrilateral (two triangles) add up to 360°.", "Los ángulos de un triángulo suman 180°; los de un cuadrilátero (dos triángulos) suman 360°."],
];

/** Odd-one-out sets, all of them: the first nine replace data.ts TRICKS in the same order (five had
 *  a second answer: the ant has no wings, the snake no legs, the otter has legs, the pine is the
 *  only conifer...). [four en, odd en, four es, odd es, why en, why es] */
export const TRICKS_ALL: [string[], string, string[], string, string, string][] = [
  [["cod", "salmon", "tuna", "trout"], "whale", ["bacalao", "salmón", "atún", "trucha"], "ballena", "The others are fish; a whale is a mammal that lives in the sea.", "Los demás son peces; la ballena es un mamífero que vive en el mar."],
  [["eagle", "pigeon", "crow", "sparrow"], "bat", ["águila", "paloma", "cuervo", "gorrión"], "murciélago", "The others are birds; a bat is a mammal that flies.", "Los demás son aves; el murciélago es un mamífero que vuela."],
  [["wasp", "bee", "fly", "beetle"], "spider", ["avispa", "abeja", "mosca", "escarabajo"], "araña", "The others are insects (6 legs); a spider has 8 legs and is not an insect.", "Los demás son insectos (6 patas); la araña tiene 8 patas y no es un insecto."],
  [["iron", "copper", "zinc", "tin"], "bronze", ["hierro", "cobre", "zinc", "estaño"], "bronce", "The others are pure metals; bronze is a mix of metals (copper and tin).", "Los demás son metales puros; el bronce es una mezcla de metales (cobre y estaño)."],
  [["lizard", "crocodile", "iguana", "chameleon"], "salamander", ["lagarto", "cocodrilo", "iguana", "camaleón"], "salamandra", "The others are reptiles; a salamander is an amphibian.", "Los demás son reptiles; la salamandra es un anfibio."],
  [["square", "rectangle", "rhombus", "trapezoid"], "triangle", ["cuadrado", "rectángulo", "rombo", "trapecio"], "triángulo", "The others have four sides; a triangle has three.", "Los demás tienen cuatro lados; el triángulo tiene tres."],
  [["dolphin", "whale", "orca", "porpoise"], "shark", ["delfín", "ballena", "orca", "marsopa"], "tiburón", "The others are mammals; a shark is a fish.", "Los demás son mamíferos; el tiburón es un pez."],
  [["Mercury", "Venus", "Earth", "Mars"], "Moon", ["Mercurio", "Venus", "Tierra", "Marte"], "Luna", "The others are planets; the Moon goes around the Earth, not the Sun.", "Los demás son planetas; la Luna gira alrededor de la Tierra, no del Sol."],
  [["oak", "elm", "maple", "birch"], "bamboo", ["roble", "olmo", "arce", "abedul"], "bambú", "The others are trees; bamboo is a giant grass.", "Los demás son árboles; el bambú es una hierba gigante."],
  [["addition", "subtraction", "multiplication", "division"], "geometry", ["suma", "resta", "multiplicación", "división"], "geometría", "The others are operations you do with numbers; geometry is the study of shapes.", "Las demás son operaciones con números; la geometría estudia las formas."],
  [["Paris", "Rome", "Madrid", "Lisbon"], "Barcelona", ["París", "Roma", "Madrid", "Lisboa"], "Barcelona", "The others are capitals of their country; the capital of Spain is Madrid, not Barcelona.", "Las demás son capitales de su país; la capital de España es Madrid, no Barcelona."],
  [["French", "Spanish", "Italian", "Portuguese"], "German", ["francés", "español", "italiano", "portugués"], "alemán", "The others come from Latin; German is a Germanic language.", "Los demás vienen del latín; el alemán es una lengua germánica."],
  [["11", "13", "17", "19"], "15", ["11", "13", "17", "19"], "15", "The others are prime numbers; 15 = 3 × 5.", "Los demás son números primos; 15 = 3 × 5."],
  [["Nile", "Amazon", "Danube", "Rhine"], "Titicaca", ["Nilo", "Amazonas", "Danubio", "Rin"], "Titicaca", "The others are rivers; Titicaca is a lake.", "Los demás son ríos; el Titicaca es un lago."],
  [["triangle", "square", "pentagon", "hexagon"], "circle", ["triángulo", "cuadrado", "pentágono", "hexágono"], "círculo", "The others have straight sides; a circle has none.", "Los demás tienen lados rectos; el círculo no tiene ninguno."],
  [["rhea", "ostrich", "emu", "kiwi"], "swan", ["ñandú", "avestruz", "emú", "kiwi"], "cisne", "The others are birds that can't fly; a swan can.", "Los demás son aves que no vuelan; el cisne sí vuela."],
  [["January", "March", "May", "July"], "June", ["enero", "marzo", "mayo", "julio"], "junio", "The others have 31 days; June has 30.", "Los demás tienen 31 días; junio tiene 30."],
  [["sight", "hearing", "touch", "smell"], "speech", ["vista", "oído", "tacto", "olfato"], "habla", "The others are senses; speech is not one of them.", "Los demás son sentidos; el habla no es uno de ellos."],
];

/** More words per category (data.ts CATS). */
export const CATS_MORE: Record<string, { en: string[]; es: string[] }> = {
  mammals: { en: ["wolf", "fox", "deer", "cow"], es: ["lobo", "zorro", "ciervo", "vaca"] },
  birds: { en: ["pigeon", "seagull", "stork", "hawk"], es: ["paloma", "gaviota", "cigüeña", "halcón"] },
  fish: { en: ["herring", "anchovy", "hake", "perch"], es: ["arenque", "anchoa", "merluza", "lenguado"] },
  insects: { en: ["moth", "ladybug", "dragonfly", "cockroach"], es: ["polilla", "vaquita de San Antonio", "libélula", "cucaracha"] },
  reptiles: { en: ["gecko", "komodo dragon"], es: ["gecko", "dragón de Komodo"] },
  fruits: { en: ["orange", "strawberry", "melon", "apricot"], es: ["naranja", "frutilla", "melón", "damasco"] },
  vegetables: { en: ["broccoli", "leek", "radish", "cauliflower"], es: ["brócoli", "puerro", "rabanito", "coliflor"] },
  tools: { en: ["axe", "file", "shovel", "crowbar"], es: ["hacha", "tenaza", "pala", "barreta"] },
  kitchen: { en: ["spatula", "saucepan", "rolling pin", "corkscrew"], es: ["espátula", "cacerola", "palo de amasar", "sacacorchos"] },
  instruments: { en: ["oboe", "clarinet", "trombone", "saxophone"], es: ["oboe", "clarinete", "trombón", "saxofón"] },
  metals: { en: ["aluminium", "platinum", "titanium", "cobalt"], es: ["aluminio", "platino", "titanio", "cobalto"] },
  gems: { en: ["garnet", "aquamarine", "turquoise", "onyx"], es: ["granate", "aguamarina", "turquesa", "ónix"] },
  emotions: { en: ["sadness", "disgust", "surprise", "jealousy"], es: ["tristeza", "asco", "sorpresa", "celos"] },
  virtues: { en: ["generosity", "gratitude", "perseverance", "tolerance"], es: ["generosidad", "gratitud", "perseverancia", "tolerancia"] },
  time: { en: ["century", "fortnight", "millennium"], es: ["siglo", "quincena", "milenio"] },
  length: { en: ["millimeter", "light-year", "nautical mile"], es: ["milímetro", "año luz", "milla náutica"] },
  organs: { en: ["bladder", "intestine", "gallbladder"], es: ["vejiga", "intestino", "vesícula"] },
  bones: { en: ["humerus", "radius", "sternum", "fibula"], es: ["húmero", "radio", "esternón", "peroné"] },
  weather: { en: ["storm", "sleet", "lightning", "hurricane"], es: ["tormenta", "aguanieve", "relámpago", "huracán"] },
  landforms: { en: ["hill", "peninsula", "volcano", "gorge"], es: ["colina", "península", "volcán", "quebrada"] },
};

/** Members that stand out inside their own category (no legs, can't fly, lives in the sea...): never
 *  one of "the four", or they would be a second right answer. They can still be the odd one. */
export const STANDOUT = new Set(["whale", "bat", "penguin", "ostrich", "snake", "cobra", "turtle", "eel", "shark", "ant",
  "ballena", "murciélago", "pingüino", "avestruz", "serpiente", "tortuga", "anguila", "tiburón", "hormiga"]);

/** Reasoning mistakes: [difficulty, key, en, es, why en, why es] */
export const FALLACIES_MORE: [number, string, string, string, string, string][] = [
  [2, "bandwagon", "Everybody in my office thinks money brings happiness, so it does.", "En mi oficina todos piensan que la plata hace feliz, así que es así.", "It treats how many people believe something as proof that it is true.", "Toma la cantidad de gente que lo cree como prueba de que es verdad."],
  [2, "posthoc", "I wore my lucky socks and passed the exam. The socks made me pass.", "Me puse mis medias de la suerte y aprobé el examen. Aprobé gracias a las medias.", "It assumes that because the exam came after the socks, the socks caused the result.", "Supone que, como el examen vino después de ponerse las medias, las medias causaron el resultado."],
  [3, "adhom", "Don't listen to Hugo's idea about happiness: he can't even dress himself properly.", "No le hagas caso a la idea de Hugo sobre la felicidad: ni siquiera sabe vestirse bien.", "It attacks Hugo, not his idea: how he dresses says nothing about whether he is right.", "Ataca a Hugo y no a su idea: cómo se viste no dice nada sobre si tiene razón."],
  [3, "dilemma", "Either you agree with me completely, or you are my enemy.", "O estás totalmente de acuerdo conmigo, o sos mi enemigo.", "It offers only two choices, but you can disagree in part and still be a friend.", "Ofrece solo dos opciones, pero se puede estar en desacuerdo en parte y seguir siendo amigos."],
  [4, "hasty", "I tried meditating once and got bored, so meditation is boring for everyone.", "Una vez probé meditar y me aburrí, así que meditar es aburrido para todo el mundo.", "It draws a rule about everyone from a single try by one person.", "Saca una regla para todos de un solo intento de una persona."],
  [4, "slope", "If I let you skip one lesson, you'll skip them all, drop out of school and never get a job.", "Si te dejo faltar a una clase, vas a faltar a todas, vas a dejar la escuela y nunca vas a conseguir trabajo.", "It claims one small step must lead to disaster, without showing why each step would follow.", "Dice que un paso chico tiene que terminar en un desastre, sin mostrar por qué cada paso seguiría al anterior."],
  [5, "nature", "Competing with others is natural, so it is always the right thing to do.", "Competir con los demás es natural, así que siempre está bien.", "It assumes that whatever is natural is good. Illness is natural too.", "Supone que todo lo natural es bueno. Las enfermedades también son naturales."],
  [5, "authority", "My dentist says there is life on other planets, so there must be.", "Mi dentista dice que hay vida en otros planetas, así que tiene que haberla.", "It leans on an expert in something else: a dentist's training says nothing about other planets.", "Se apoya en alguien que sabe de otra cosa: ser dentista no enseña nada sobre otros planetas."],
  [6, "straw", "Laura says we should work a bit less. So Laura thinks nobody should ever work.", "Laura dice que habría que trabajar un poco menos. O sea que Laura cree que nadie debería trabajar nunca.", "It swaps what Laura said for an extreme version that is easier to attack.", "Cambia lo que dijo Laura por una versión extrema, más fácil de atacar."],
  [6, "circular", "I am always right, and you can be sure of it because I say so.", "Siempre tengo razón, y podés estar seguro porque lo digo yo.", "The only proof offered is the very thing to be proved: that the speaker is right.", "La única prueba que da es justamente lo que hay que probar: que quien habla tiene razón."],
  [6, "tradition", "We have always done it this way, so this is the right way.", "Siempre lo hicimos así, así que esta es la manera correcta.", "It treats how old a habit is as proof that it is right.", "Toma la antigüedad de una costumbre como prueba de que es correcta."],
  [7, "ignorance", "Nobody can prove that dreams don't predict the future, so they do.", "Nadie puede probar que los sueños no predicen el futuro, así que lo predicen.", "It treats a lack of proof against something as proof for it.", "Toma la falta de pruebas en contra como si fuera una prueba a favor."],
  [7, "tuquoque", "You tell me to be patient, but you lose your patience every day, so patience can't be that important.", "Me decís que tenga paciencia, pero vos la perdés todos los días, así que la paciencia no debe ser tan importante.", "It dismisses the advice because the person doesn't follow it; that doesn't make the advice wrong.", "Descarta el consejo porque quien lo da no lo cumple; eso no hace que el consejo esté mal."],
  [8, "composition", "Each player on the team is excellent, so the team must be excellent.", "Cada jugador del equipo es excelente, así que el equipo tiene que ser excelente.", "It assumes the whole has the same quality as its parts. Excellent players can play badly together.", "Supone que el todo tiene la misma cualidad que las partes. Jugadores excelentes pueden jugar mal juntos."],
  [8, "consequent", "If a person is generous, they have friends. Bruno has friends. So Bruno is generous.", "Si alguien es generoso, tiene amigos. Bruno tiene amigos. Entonces Bruno es generoso.", "“If generous, then friends” doesn't mean “if friends, then generous”: there are other reasons to have friends.", "“Si es generoso, tiene amigos” no significa “si tiene amigos, es generoso”: se pueden tener amigos por otras razones."],
  [10, "quantifier", "Every question has an answer. So there is one answer to every question.", "Toda pregunta tiene una respuesta. Entonces hay una sola respuesta que sirve para todas las preguntas.", "“Each question has some answer” doesn't mean one single answer fits them all: the order of “every” and “some” was swapped.", "“Cada pregunta tiene alguna respuesta” no significa que una sola sirva para todas: se invirtió el orden de “toda” y “alguna”."],
];

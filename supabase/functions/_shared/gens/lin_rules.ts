// Rule tables for analogy and oddword (2026-12-22). Each relation is a one-to-one table, so
// "a is to b as c is to ?" has one answer: c's partner; the wrong options are other words' partners
// in the SAME table. `c:b!x,y` = x and y are partners too close to c to be offered beside b.
// English and Spanish are written separately (animal sounds, group words, homes and word families
// don't translate one to one). Checked by _tests/validate/words.ts.
import type { Lang } from "./registry.ts";

/** [id, tier 0 easy .. 2 hard, what joins the pair, "a:b a:b ..."] (_ = space) */
export type Rel = [string, 0 | 1 | 2, string, string];
export const RELATIONS: Record<Lang, Rel[]> = {
  en: [
    ["young", 0, "an animal and its young", "dog:puppy cat:kitten cow:calf sheep:lamb horse:foal duck:duckling goose:gosling pig:piglet frog:tadpole butterfly:caterpillar deer:fawn bear:cub goat:kid swan:cygnet kangaroo:joey owl:owlet eagle:eaglet"],
    ["opposite", 0, "two opposites", "hot:cold up:down day:night wet:dry full:empty open:closed strong:weak rich:poor early:late fast:slow clean:dirty loud:quiet near:far first:last easy:difficult buy:sell push:pull win:lose wide:narrow deep:shallow inside:outside asleep:awake"],
    ["sound", 0, "an animal and the sound it makes", "dog:bark cat:meow cow:moo sheep:bleat horse:neigh duck:quack lion:roar bee:buzz frog:croak pig:oink owl:hoot mouse:squeak rooster:crow donkey:bray turkey:gobble"],
    ["use", 0, "a thing and what you do with it", "pen:write broom:sweep shovel:dig needle:sew oven:bake ruler:measure key:unlock towel:dry ladder:climb scissors:cut camera:photograph spoon:stir phone:call bed:sleep chair:sit book:read cup:drink"],
    ["past", 0, "a verb and its past form", "go:went see:saw eat:ate buy:bought bring:brought think:thought catch:caught teach:taught fly:flew grow:grew sing:sang swim:swam write:wrote drive:drove speak:spoke take:took give:gave run:ran sit:sat find:found"],
    ["home", 0, "an animal and its home", "bird:nest bee:hive horse:stable spider:web rabbit:burrow dog:kennel pig:sty beaver:lodge ant:anthill lion:den fish:aquarium"],
    ["work", 1, "a person and where they work", "teacher:school chef:kitchen doctor:hospital judge:courtroom actor:stage librarian:library scientist:laboratory mechanic:garage baker:bakery sailor:ship miner:mine astronaut:space_station gardener:garden lifeguard:beach clown:circus"],
    ["capital", 1, "a country and its capital", "France:Paris Italy:Rome Japan:Tokyo Egypt:Cairo Spain:Madrid Germany:Berlin Greece:Athens Peru:Lima Cuba:Havana Kenya:Nairobi Portugal:Lisbon Russia:Moscow Canada:Ottawa Australia:Canberra Norway:Oslo Argentina:Buenos_Aires Thailand:Bangkok Ireland:Dublin Austria:Vienna Sweden:Stockholm Poland:Warsaw"],
    ["from", 1, "a thing and what it is made from", "cheese:milk paper:wood window:glass candle:wax tyre:rubber raisin:grape chocolate:cocoa brick:clay igloo:snow omelette:egg sweater:wool ketchup:tomato crisps:potato honey:nectar tofu:soya bread:flour!potato"],
    ["part", 1, "a part and the whole it belongs to", "page:book petal:flower finger:hand toe:foot branch:tree wheel:car feather:bird scale:fish hoof:horse room:house step:staircase letter:word bead:necklace link:chain carriage:train player:team star:galaxy sail:boat verse:poem slice:pizza"],
    ["body", 1, "a thing you wear and where it goes", "hat:head scarf:neck belt:waist shoe:foot glove:hand glasses:eyes earring:ear kneepad:knee bracelet:wrist!hand"],
    ["more", 1, "a word and its much stronger form", "hot:boiling big:huge small:tiny hungry:starving tired:exhausted angry:furious happy:ecstatic cold:freezing good:excellent!gorgeous bad:terrible!filthy pretty:gorgeous!excellent scared:terrified funny:hilarious dirty:filthy wet:soaked old:ancient surprised:astonished loud:deafening interesting:fascinating"],
    ["maker", 1, "a person and what they make", "novelist:novel composer:symphony sculptor:statue poet:poem architect:building!statue carpenter:table tailor:suit photographer:photo playwright:play choreographer:dance programmer:software cartographer:map baker:bread cobbler:shoes!suit jeweller:ring!statue"],
    ["study", 2, "a science and what it studies", "astronomy:stars geology:rocks botany:plants meteorology:weather psychology:the_mind linguistics:language cardiology:the_heart dermatology:skin ornithology:birds entomology:insects ichthyology:fish acoustics:sound seismology:earthquakes!rocks optics:light!stars genetics:genes"],
    ["gauge", 2, "an instrument and what it measures", "thermometer:temperature clock:time scales:weight ruler:length speedometer:speed barometer:air_pressure compass:direction protractor:angles voltmeter:voltage seismograph:earthquakes hygrometer:humidity rain_gauge:rainfall!humidity"],
    ["group", 2, "an animal and the word for a group of them", "wolf:pack lion:pride bee:swarm fish:school bird:flock cow:herd puppy:litter!pack ant:colony!swarm"],
    ["money", 2, "a country and its money", "Japan:yen India:rupee Mexico:peso China:yuan Russia:rouble Brazil:real Switzerland:franc Sweden:krona Poland:zloty Turkey:lira South_Korea:won Thailand:baht Israel:shekel Germany:euro Hungary:forint Vietnam:dong"],
    ["symbol", 2, "a chemical element and its symbol", "gold:Au iron:Fe silver:Ag copper:Cu sodium:Na potassium:K lead:Pb tin:Sn mercury:Hg oxygen:O carbon:C helium:He calcium:Ca nitrogen:N hydrogen:H zinc:Zn"],
    ["sides", 2, "a shape and its number of sides", "triangle:3 square:4 pentagon:5 hexagon:6 heptagon:7 octagon:8 decagon:10 dodecagon:12"],
    ["fear", 2, "a word and the quality it lacks", "coward:courage liar:honesty miser:generosity fool:wisdom traitor:loyalty idler:diligence braggart:modesty hothead:patience pessimist:hope brute:gentleness"],
  ],
  es: [
    ["cria", 0, "un animal y su cría", "perro:cachorro gallina:pollito vaca:ternero oveja:cordero caballo:potro pato:patito cerdo:lechón rana:renacuajo mariposa:oruga ciervo:cervatillo oso:osezno cabra:cabrito lobo:lobezno ballena:ballenato águila:aguilucho jabalí:jabato"],
    ["opuesto", 0, "dos opuestos", "frío:calor arriba:abajo día:noche mojado:seco lleno:vacío abierto:cerrado fuerte:débil rico:pobre temprano:tarde rápido:lento limpio:sucio cerca:lejos primero:último fácil:difícil comprar:vender empujar:tirar ganar:perder ancho:angosto adentro:afuera dormido:despierto subir:bajar"],
    ["sonido", 0, "un animal y lo que hace con la voz", "perro:ladrar gato:maullar vaca:mugir oveja:balar caballo:relinchar pato:graznar!piar,croar león:rugir abeja:zumbar rana:croar!graznar pollito:piar gallina:cacarear burro:rebuznar pájaro:trinar!piar,graznar elefante:barritar paloma:arrullar!trinar,piar"],
    ["uso", 0, "una cosa y lo que se hace con ella", "lápiz:escribir escoba:barrer pala:cavar aguja:coser horno:hornear regla:medir llave:abrir toalla:secar escalera:subir tijera:cortar cámara:fotografiar cuchara:revolver teléfono:llamar cama:dormir silla:sentarse libro:leer vaso:beber peine:peinar"],
    ["femenino", 0, "un masculino y su femenino", "rey:reina toro:vaca actor:actriz caballo:yegua padre:madre gallo:gallina yerno:nuera príncipe:princesa carnero:oveja hombre:mujer emperador:emperatriz poeta:poetisa padrino:madrina héroe:heroína"],
    ["casa", 0, "un animal y su casa", "pájaro:nido abeja:colmena caballo:establo araña:telaraña conejo:madriguera hormiga:hormiguero cerdo:chiquero gallina:gallinero!nido pez:pecera perro:cucha paloma:palomar!nido"],
    ["trabajo", 1, "una persona y el lugar donde trabaja", "maestro:escuela cocinero:cocina médico:hospital juez:tribunal actor:escenario bibliotecario:biblioteca científico:laboratorio mecánico:taller panadero:panadería marinero:barco minero:mina jardinero:jardín guardavidas:playa payaso:circo farmacéutico:farmacia"],
    ["capital", 1, "un país y su capital", "Francia:París Italia:Roma Japón:Tokio Egipto:El_Cairo España:Madrid Alemania:Berlín Grecia:Atenas Perú:Lima Cuba:La_Habana Kenia:Nairobi Portugal:Lisboa Rusia:Moscú Canadá:Ottawa Australia:Canberra Noruega:Oslo Argentina:Buenos_Aires Chile:Santiago Uruguay:Montevideo Paraguay:Asunción Colombia:Bogotá Venezuela:Caracas Ecuador:Quito"],
    ["hecho", 1, "una cosa y de qué se hace", "queso:leche papel:madera ventana:vidrio vela:cera neumático:caucho pasa:uva chocolate:cacao ladrillo:arcilla iglú:nieve tortilla:huevo pulóver:lana miel:néctar pan:harina aceite:oliva polenta:maíz puré:papa"],
    ["parte", 1, "una parte y el todo al que pertenece", "página:libro pétalo:flor dedo:mano rama:árbol rueda:auto pluma:pájaro escama:pez casco:caballo escalón:escalera letra:palabra eslabón:cadena vagón:tren vela:barco verso:poema habitación:casa hilera:cancha!casa,auto,tren tecla:piano manubrio:bicicleta"],
    ["cuerpo", 1, "una prenda y dónde se usa", "sombrero:cabeza bufanda:cuello cinturón:cintura zapato:pie guante:mano anteojos:ojos aro:oreja rodillera:rodilla pulsera:muñeca!mano"],
    ["mas", 1, "una palabra y su forma mucho más intensa", "caliente:hirviendo grande:enorme chico:diminuto cansado:agotado enojado:furioso contento:eufórico frío:helado bueno:excelente!hermosísimo malo:pésimo!mugriento lindo:hermosísimo!excelente asustado:aterrado gracioso:desopilante sucio:mugriento mojado:empapado viejo:antiquísimo sorprendido:atónito fuerte:potentísimo interesante:fascinante"],
    ["autor", 1, "una persona y lo que hace", "novelista:novela compositor:sinfonía escultor:estatua poeta:poema arquitecto:edificio carpintero:mesa sastre:traje fotógrafo:foto dramaturgo:drama coreógrafo:danza programador:software cartógrafo:mapa panadero:pan zapatero:zapato joyero:anillo alfarero:vasija"],
    ["conjunto", 1, "una cosa y la palabra para muchas de ellas", "abeja:enjambre pez:cardumen lobo:manada pájaro:bandada oveja:rebaño!manada árbol:bosque soldado:ejército!equipo jugador:equipo músico:orquesta!equipo isla:archipiélago estrella:constelación letra:abecedario barco:flota montaña:cordillera flor:ramo perro_de_caza:jauría!manada"],
    ["estudia", 2, "una ciencia y lo que estudia", "astronomía:los_astros geología:las_rocas botánica:las_plantas meteorología:el_clima psicología:la_mente lingüística:el_lenguaje cardiología:el_corazón dermatología:la_piel ornitología:las_aves entomología:los_insectos ictiología:los_peces acústica:el_sonido sismología:los_terremotos!las_rocas óptica:la_luz!los_astros genética:los_genes"],
    ["medidor", 2, "un instrumento y lo que mide", "termómetro:temperatura reloj:tiempo balanza:peso regla:longitud velocímetro:velocidad barómetro:presión brújula:rumbo transportador:ángulos voltímetro:voltaje sismógrafo:terremotos higrómetro:humedad pluviómetro:lluvia!humedad"],
    ["moneda", 2, "un país y su moneda", "Japón:yen India:rupia México:peso China:yuan Rusia:rublo Brasil:real Suiza:franco Suecia:corona Polonia:esloti Turquía:lira Perú:sol Paraguay:guaraní Venezuela:bolívar Alemania:euro Costa_Rica:colón Guatemala:quetzal"],
    ["simbolo", 2, "un elemento químico y su símbolo", "oro:Au hierro:Fe plata:Ag cobre:Cu sodio:Na potasio:K plomo:Pb estaño:Sn mercurio:Hg oxígeno:O carbono:C helio:He calcio:Ca nitrógeno:N hidrógeno:H cinc:Zn"],
    ["lados", 2, "una figura y su cantidad de lados", "triángulo:3 cuadrado:4 pentágono:5 hexágono:6 heptágono:7 octógono:8 decágono:10 dodecágono:12"],
    ["falta", 2, "una palabra y la cualidad que le falta", "cobarde:valentía mentiroso:sinceridad avaro:generosidad necio:sabiduría traidor:lealtad vago:esfuerzo fanfarrón:modestia impaciente:paciencia pesimista:esperanza bruto:delicadeza"],
    ["sustantivo", 2, "un verbo y su sustantivo", "nacer:nacimiento morir:muerte volar:vuelo elegir:elección llegar:llegada perder:pérdida mover:movimiento saltar:salto crecer:crecimiento romper:rotura jugar:juego medir:medida resolver:resolución pedir:pedido"],
  ],
};

/** More odd-one-out groups: [name en, name es, g (same g = close topics), en words, es words]. */
export const CATS_NEW: Record<string, [string, string, string, string, string]> = {
  clothes: ["clothes", "prendas de vestir", "wear", "shirt trousers skirt jacket sweater dress coat blouse pyjamas shorts", "camisa pantalón pollera campera pulóver vestido abrigo blusa pijama bermudas"],
  jewels: ["jewellery", "alhajas", "wear", "necklace bracelet earring brooch tiara pendant", "collar pulsera anillo prendedor tiara dije"],
  furniture: ["furniture", "muebles", "home", "chair table sofa wardrobe bed desk armchair bookcase stool cupboard", "silla mesa sofá ropero cama escritorio sillón biblioteca banqueta aparador"],
  rooms: ["rooms of a house", "ambientes de la casa", "home", "bedroom kitchen bathroom hallway attic cellar", "dormitorio cocina baño pasillo altillo sótano"],
  vehicles: ["vehicles", "vehículos", "go", "car bus lorry motorcycle tram bicycle van taxi tractor scooter", "auto colectivo camión moto tranvía bicicleta camioneta taxi tractor monopatín"],
  boats: ["boats and ships", "embarcaciones", "go", "canoe kayak yacht ferry submarine raft sailboat", "canoa kayak yate velero submarino balsa transbordador"],
  sports: ["sports", "deportes", "play", "tennis football basketball volleyball rugby hockey boxing fencing judo golf", "tenis fútbol básquet vóley rugby hockey boxeo esgrima judo golf"],
  boardgames: ["board and table games", "juegos de mesa", "play", "chess draughts dominoes backgammon ludo bingo", "ajedrez damas dominó backgammon ludo lotería"],
  colours: ["colours", "colores", "look", "red yellow blue green purple brown grey pink white black", "rojo amarillo azul verde violeta marrón gris blanco negro celeste"],
  shapes: ["shapes", "figuras geométricas", "look", "circle square triangle rectangle hexagon rhombus oval pentagon", "círculo cuadrado triángulo rectángulo hexágono rombo óvalo pentágono"],
  jobs: ["jobs", "profesiones", "people", "teacher nurse carpenter plumber lawyer baker electrician journalist dentist farmer", "maestro enfermero carpintero plomero abogado panadero electricista periodista dentista granjero"],
  family: ["family members", "parientes", "people", "mother uncle cousin grandfather sister nephew aunt brother", "madre tío primo abuelo hermana sobrino tía hermano"],
  buildings: ["buildings", "edificios", "place", "school hospital library museum church hotel theatre factory", "escuela hospital museo iglesia hotel teatro fábrica comisaría"],
  countries: ["countries", "países", "place", "France Brazil Japan Egypt Canada Italy India Peru Norway Kenya", "Francia Brasil Japón Egipto Canadá Italia India Perú Noruega Kenia"],
  drinks: ["drinks", "bebidas", "food", "tea coffee juice milk lemonade water cocoa", "té café jugo leche limonada agua chocolatada"],
  sweets: ["sweet foods", "dulces", "food", "cake biscuit doughnut ice-cream pudding chocolate jam", "torta galletita alfajor helado flan bombón mermelada"],
};

/** Hard odd-one-out: all five are the same kind of thing, but only four share something finer.
 *  [what the four share: en, es; words that share it, words that don't: en; the same in es] */
export const SUBSETS: [string, string, string, string, string, string][] = [
  ["birds that can't fly", "aves que no vuelan", "penguin ostrich emu kiwi rhea", "eagle swallow pigeon seagull owl", "pingüino avestruz emú kiwi ñandú", "águila golondrina paloma gaviota búho"],
  ["mammals that live in the sea", "mamíferos que viven en el mar", "whale dolphin seal walrus orca", "tiger horse rabbit wolf camel", "ballena delfín foca morsa orca", "tigre caballo conejo lobo camello"],
  ["animals that lay eggs", "animales que ponen huevos", "crocodile hen turtle salmon ostrich", "whale bat rabbit kangaroo monkey", "cocodrilo gallina tortuga salmón avestruz", "ballena murciélago conejo canguro mono"],
  ["animals with six legs", "animales de seis patas", "ant beetle bee cricket butterfly", "spider scorpion crab centipede", "hormiga escarabajo abeja grillo mariposa", "araña escorpión cangrejo ciempiés"],
  ["citrus fruits", "frutas cítricas", "orange lemon lime grapefruit tangerine", "banana apple pear cherry peach", "naranja limón lima pomelo mandarina", "banana manzana pera cereza durazno"],
  ["vegetables that grow under the ground", "verduras que crecen bajo la tierra", "carrot radish beetroot turnip potato", "lettuce spinach cucumber pea pumpkin", "zanahoria rabanito remolacha nabo papa", "lechuga espinaca pepino arveja zapallo"],
  ["instruments with strings", "instrumentos de cuerda", "violin guitar harp cello banjo", "flute trumpet drum clarinet oboe", "violín guitarra arpa violonchelo charango", "flauta trompeta tambor clarinete oboe"],
  ["instruments you blow into", "instrumentos de viento", "flute trumpet clarinet trombone oboe", "violin drum piano harp cymbals", "flauta trompeta clarinete trombón oboe", "violín tambor piano arpa platillos"],
  ["planets", "planetas", "Mars Venus Saturn Jupiter Neptune", "Sirius Titan Europa Halley", "Marte Venus Saturno Júpiter Neptuno", "Sirio Titán Europa Halley"],
  ["European capitals", "capitales de Europa", "Paris Rome Madrid Vienna Athens Lisbon", "Tokyo Cairo Lima Ottawa Nairobi", "París Roma Madrid Viena Atenas Lisboa", "Tokio Bogotá Lima Ottawa Nairobi"],
  ["countries in South America", "países de América del Sur", "Brazil Chile Peru Bolivia Ecuador Uruguay", "Mexico Spain Cuba Portugal Kenya", "Brasil Chile Perú Bolivia Ecuador Uruguay", "México España Cuba Portugal Kenia"],
  ["countries that are islands", "países que son islas", "Iceland Cuba Japan Ireland Madagascar", "Portugal Kenya Bolivia Austria Egypt", "Islandia Cuba Japón Irlanda Madagascar", "Portugal Kenia Bolivia Austria Egipto"],
  ["solid shapes", "cuerpos con volumen", "cube sphere pyramid cylinder cone", "circle square triangle hexagon rhombus", "cubo esfera pirámide cilindro cono", "círculo cuadrado triángulo hexágono rombo"],
  ["sports played with a ball", "deportes que se juegan con pelota", "tennis football basketball rugby volleyball", "judo fencing swimming boxing cycling", "tenis fútbol básquet rugby vóley", "judo esgrima natación boxeo ciclismo"],
  ["vehicles with an engine", "vehículos con motor", "car lorry motorcycle bus tractor", "bicycle sledge skateboard tricycle", "auto camión moto colectivo tractor", "bicicleta trineo patineta triciclo"],
  ["ways to move on foot", "formas de moverse a pie", "walk run stroll march jog", "swim fly drive sail", "caminar correr pasear marchar trotar", "nadar volar manejar navegar"],
  ["words for a feeling you enjoy", "sentimientos agradables", "joy pride hope relief delight", "fear envy anger grief shame", "alegría orgullo esperanza alivio ternura", "miedo envidia enojo pena vergüenza"],
  ["even numbers", "números pares", "two eight fourteen thirty six", "seven eleven nineteen five", "dos ocho catorce treinta seis", "siete once diecinueve cinco"],
  ["multiples of five", "múltiplos de cinco", "ten fifteen thirty fifty twenty", "twelve sixteen eighteen thirteen", "diez quince treinta cincuenta veinte", "doce dieciséis dieciocho trece"],
  ["things that measure something", "cosas que miden algo", "thermometer ruler clock barometer scales", "hammer lamp ladder bucket", "termómetro regla reloj barómetro balanza", "martillo lámpara escalera balde"],
  ["things that give light", "cosas que dan luz", "lamp candle torch lantern lighthouse", "mirror window curtain shelf", "lámpara vela linterna farol antorcha", "espejo ventana cortina estante"],
  ["things made of paper", "cosas hechas de papel", "book newspaper envelope magazine notebook", "spoon bottle sweater hammer", "libro diario sobre revista cuaderno", "cuchara botella pulóver martillo"],
  ["parts of the face", "partes de la cara", "nose chin mouth cheek forehead", "elbow knee ankle shoulder wrist", "nariz mentón boca mejilla frente", "codo rodilla tobillo hombro muñeca"],
  ["organs inside the body", "órganos internos", "heart liver kidney lung stomach", "elbow knee thumb ear", "corazón hígado riñón pulmón estómago", "codo rodilla pulgar oreja"],
  ["things found in the sky at night", "cosas del cielo nocturno", "star moon comet planet constellation", "rainbow volcano river forest", "estrella luna cometa planeta constelación", "arcoíris volcán río bosque"],
  ["people who work with patients", "personas que atienden pacientes", "doctor nurse dentist surgeon midwife", "plumber lawyer baker pilot", "médico enfermero dentista cirujano partera", "plomero abogado panadero piloto"],
];

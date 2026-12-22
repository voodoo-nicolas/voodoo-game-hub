// Word banks for remote, synonym, cloze, proverb and the gv 10 types sayend, clues (2026-12-22).
// English and Spanish are written separately. Checked by _tests/validate/words.ts.
import type { Lang } from "./registry.ts";

/** remote: "link: partners". The link makes a word or set phrase with every partner. Two links that
 *  share a partner are never offered together. English: each pair is one dictionary word (ENABLE),
 *  or a set phrase if the partner starts with ~. Spanish: "noun de link" or a set phrase. */
export const LINKS: Record<Lang, string[]> = {
  en: `fire: place man wood fly works
water: fall melon proof way logged
book: shelf mark note cook worm case
sun: flower light rise set burn down
snow: man ball flake storm shoe
foot: ball print step path bare
hand: bag shake book made second
door: bell way mat step knob
tooth: brush paste ache pick
ear: ring phone drum ache plug
eye: brow lid lash ball sight
moon: light shine beam honey stone
rain: coat bow drop fall storm
air: port craft line plane tight
sea: shell weed food side sick shore
star: fish light gaze dust ship
butter: fly cup milk scotch
bed: room time side spread bug
head: ache line light phone band
back: pack ground yard bone hand
candle: light stick ~wax ~birthday
wind: mill shield pipe fall whirl
ship: wreck yard space friend war
day: light dream break birth time
time: table bed life line piece
house: boat hold work green light
road: block side runner rail
key: board hole note stone
card: board post score ~birthday ~credit
box: sand mail ~lunch tool match
ball: room basket foot snow base meat
board: black key skate card chalk
paper: news sand wall back weight
berry: blue straw black rasp cran
pot: tea flower hole belly
stick: lip candle chop drum match
room: bath class mush ball court
line: air dead head out sky
land: lord mark slide scape
nail: finger ~polish ~file ~varnish toe
ring: ear leader ~key bull ~wedding
school: ~bus ~yard ~teacher ~high pre
fall: water rain down night ~free
light: house sun moon flash day
fish: cat gold star jelly sword
bird: black song cage bath
horse: shoe race power back play
over: coat time flow board look
play: ground pen time mate wright
sand: paper box ~castle stone storm
table: cloth spoon ~tennis top turn
tea: pot spoon cup time ~bag
under: ground water wear line stand
wheel: chair barrow cart water
work: shop bench team net book
cake: pan cheese cup ~birthday
finger: nail print tip fore
pin: ball cushion hair wheel point
corn: pop field ~flour ~sweet
shirt: ~sleeve sweat night under`.split("\n"),
  es: `agua: molino gota botella ~bolsa salto
sol: reloj puesta anteojos baño rayo
mano: freno bolso equipaje palma granada
pie: planta dedo nota
cabeza: dolor ajo alfiler familia
viento: molino ráfaga instrumento rosa
fuego: arma lengua prueba bola
luz: año rayo velocidad traje
luna: claro miel media eclipse
oro: medalla lingote pepita fiebre regla mina
mar: estrella caballito lobo orilla nivel
nieve: muñeco copo bola pala
papel: hoja avioncito rollo servilleta
mesa: tenis juego mantel vino
leche: dientes café vaca dulce
flor: pétalo ramo maceta corona
tiempo: máquina pérdida viaje falta
caballo: cola herradura carrera montura
perro: collar correa ladrido cucha hocico
zapato: cordón taco suela horma
huevo: cáscara yema clara docena
cartas: castillo juego mazo papel
noche: gafas mesa vestido buenas
arena: castillo reloj grano tormenta
goma: bota pelota globo guante
invierno: abrigo deportes vacaciones noche
seguridad: cinturón alfiler guardia copia
hielo: cubo pista hockey bolsa
frutas: ensalada jugo canasta
baño: traje papel bata toalla
cumpleaños: torta fiesta regalo tarjeta
teatro: obra función telón actor
memoria: tarjeta falta juego
cristal: bola copa zapatito
campo: casa día batalla deportes
aire: bocanada bolsa globo colchón
correo: paloma casilla sello
música: caja instrumento festival escuela
café: taza máquina grano filtro cucharita
tren: estación vía vagón boleto silbato
lluvia: gota botas paraguas charco nube
puerta: picaporte timbre cerradura llave felpudo
cama: sábana colchón almohada cabecera
jardín: manguera enano césped cantero
ojo: pestaña párpado lágrima iris
ruedas: silla patines valija
vista: punto exceso pérdida
bolsillo: reloj libro cuchillo
vuelo: plan auxiliar simulador instrumento
dientes: cepillo pasta dolor hada
mundo: mapa vuelta fin copa
pelo: corte secador hebilla
lana: ovillo gorro pulóver
pan: miga rebanada tostadora harina
tierra: terrón camino temblor
vapor: barco máquina plancha baño
fútbol: cancha pelota partido
ajedrez: torre tablero alfil peón
piano: tecla pedal concierto cola
serpiente: veneno lengua piel
pirata: barco parche loro tesoro
abeja: miel aguijón panal
avión: ala piloto pasaje accidente
cocina: horno delantal olla receta
hospital: enfermera camilla guardia ambulancia
circo: payaso carpa trapecio malabarista
cine: pantalla entrada butaca pochoclo
bicicleta: pedal cadena manubrio casco
reloj: aguja pulsera péndulo alarma
guitarra: cuerda púa funda acorde`.split("\n"),
};

/** synonym: "word|same|opposite|field". The wrong options come from other fields. ("~" = the
 *  words fit only easy / medium / hard questions by the line's place: three equal parts.) */
export const SYNONYMS: Record<Lang, string[]> = {
  en: `big|large|small|size
fast|quick|slow|speed
happy|glad|sad|mood
cold|chilly|hot|heat
hard|difficult|easy|effort
loud|noisy|quiet|sound
right|correct|wrong|truth
rich|wealthy|poor|money
clever|smart|foolish|mind
strong|powerful|weak|force
begin|start|finish|v-time
buy|purchase|sell|v-trade
shut|close|open|v-access
hide|conceal|show|v-sight
cry|weep|laugh|v-mood
throw|toss|catch|v-hand
scared|afraid|brave|courage
tidy|neat|messy|order
thin|slim|fat|shape
near|nearby|far|distance
sick|ill|healthy|health
empty|vacant|full|content
simple|plain|complicated|detail
strange|odd|normal|usual
polite|courteous|rude|manners
wet|damp|dry|water
end|conclude|begin|v-time
repair|mend|break|v-state
help|assist|hinder|v-aid
gift|present|theft|n-give
error|mistake|success|n-result
job|occupation|hobby|n-work
tired|weary|rested|energy
beautiful|lovely|ugly|beauty
funny|amusing|serious|humour
sharp|pointed|blunt|edge
jump|leap|crouch|v-move
answer|reply|ask|v-speak
pull|drag|push|v-force
shout|yell|whisper|v-voice
early|premature|late|time
safe|secure|dangerous|risk
smooth|even|rough|surface
heavy|weighty|light|weight
broad|wide|narrow|shape
tasty|delicious|bland|taste
wild|untamed|tame|nature
cheap|inexpensive|expensive|money
friend|pal|enemy|n-side
silent|mute|noisy|sound
honest|truthful|lying|truth
calm|peaceful|agitated|mood
ancient|old|modern|age
ordinary|common|rare|usual
generous|giving|selfish|share
stubborn|obstinate|flexible|will
famous|renowned|unknown|fame
grateful|thankful|ungrateful|manners
vanish|disappear|appear|v-sight
gather|collect|scatter|v-group
allow|permit|forbid|v-rule
reject|refuse|accept|v-choice
expand|enlarge|shrink|v-size
admire|respect|despise|v-feel
harm|damage|protect|v-aid
precise|exact|vague|detail
cautious|careful|reckless|courage
humble|modest|arrogant|pride
brief|short|lengthy|time
fragile|delicate|sturdy|force
hostile|unfriendly|welcoming|manners
genuine|authentic|fake|truth
fertile|productive|barren|growth
transparent|clear|opaque|light
obligatory|compulsory|optional|rule
temporary|passing|permanent|time
victory|triumph|defeat|n-result
courage|bravery|cowardice|n-courage
wealth|riches|poverty|n-money
abundance|plenty|shortage|n-amount
benevolent|kindly|malicious|manners
guilty|culpable|innocent|justice
eager|keen|reluctant|will
encourage|hearten|discourage|v-spirit
defend|guard|attack|v-aid
depart|leave|arrive|v-place
stretch|extend|compress|v-size
sink|submerge|float|v-water
blend|mix|separate|v-group
crooked|bent|straight|line
crowded|packed|deserted|content
loose|slack|tight|grip
rural|rustic|urban|place
external|outer|internal|side
visible|noticeable|invisible|light
natural|organic|artificial|truth
raise|lift|lower|v-height
dawn|daybreak|dusk|n-day
entrance|entry|exit|n-door
profit|gain|loss|n-money
punishment|penalty|reward|n-justice
remember|recall|forget|v-mind
candid|frank|evasive|truth
lucid|intelligible|confusing|mind
meticulous|thorough|careless|effort
obsolete|outdated|current|age
prudent|sensible|rash|courage
scarce|insufficient|abundant|amount
tranquil|serene|turbulent|mood
verbose|wordy|concise|detail
zealous|fervent|apathetic|will
tedious|monotonous|exciting|interest
frugal|thrifty|wasteful|money
ephemeral|fleeting|eternal|time
gregarious|sociable|solitary|company
diligent|industrious|lazy|effort
ambiguous|equivocal|unequivocal|detail
hinder|impede|facilitate|v-aid
praise|commend|criticise|v-speak
conceal|cloak|reveal|v-sight
relinquish|surrender|retain|v-hand
prosper|flourish|decline|v-growth
condemn|denounce|condone|v-speak
corroborate|confirm|refute|v-truth
mitigate|alleviate|aggravate|v-state
novice|beginner|expert|n-skill
adversary|opponent|ally|n-side
discord|strife|harmony|n-peace
apex|summit|base|n-place
haste|hurry|delay|n-speed
sorrow|grief|joy|n-mood
lethargic|sluggish|energetic|energy
superficial|shallow|profound|depth
inevitable|unavoidable|avoidable|chance
lenient|indulgent|strict|rule
opulent|luxurious|austere|money
hasten|accelerate|decelerate|v-speed
consent|assent|dissent|v-choice
loquacious|talkative|taciturn|detail
placate|appease|provoke|v-state
exonerate|absolve|incriminate|v-speak
innate|inborn|acquired|origin
arid|parched|humid|water
clandestine|covert|overt|secret
impartial|unbiased|biased|justice
nomadic|itinerant|sedentary|energy
optimistic|hopeful|pessimistic|mood
vigilant|watchful|inattentive|courage
redundant|superfluous|necessary|rule`.split("\n"),
  es: `grande|enorme|chico|tamaño
rápido|veloz|lento|velocidad
contento|alegre|triste|ánimo
difícil|complicado|fácil|esfuerzo
ruidoso|estruendoso|silencioso|sonido
correcto|acertado|equivocado|verdad
rico|adinerado|pobre|dinero
inteligente|listo|torpe|mente
fuerte|robusto|débil|fuerza
lindo|bello|feo|belleza
empezar|comenzar|terminar|v-tiempo
comprar|adquirir|vender|v-comercio
esconder|ocultar|mostrar|v-vista
llorar|sollozar|reír|v-ánimo
subir|ascender|bajar|v-lugar
romper|quebrar|arreglar|v-estado
miedoso|temeroso|valiente|valor
ordenado|prolijo|desordenado|orden
flaco|delgado|gordo|forma
cercano|próximo|lejano|distancia
enfermo|indispuesto|sano|salud
vacío|desocupado|lleno|contenido
simple|sencillo|complejo|detalle
raro|extraño|común|costumbre
amable|cortés|grosero|modales
mojado|empapado|seco|agua
ayudar|asistir|estorbar|v-ayuda
error|equivocación|acierto|n-resultado
regalo|obsequio|robo|n-dar
trabajo|empleo|desempleo|n-trabajo
sincero|franco|mentiroso|verdad
tranquilo|sereno|agitado|ánimo
gracioso|cómico|serio|humor
filoso|afilado|desafilado|filo
saltar|brincar|agacharse|v-movimiento
contestar|responder|preguntar|v-hablar
gritar|vociferar|susurrar|v-voz
seguro|protegido|peligroso|riesgo
liso|parejo|áspero|superficie
ancho|amplio|angosto|forma
salvaje|silvestre|doméstico|naturaleza
barato|económico|caro|dinero
amigo|compañero|enemigo|n-lado
encender|prender|apagar|v-luz
tapar|cubrir|destapar|v-vista
ganar|vencer|perder|v-juego
hablar|conversar|callar|v-hablar
oscuro|sombrío|luminoso|luz
alumno|estudiante|maestro|n-escuela
antiguo|viejo|moderno|edad
habitual|frecuente|excepcional|costumbre
generoso|desprendido|egoísta|compartir
terco|testarudo|flexible|voluntad
famoso|célebre|desconocido|fama
cansado|agotado|descansado|energía
desaparecer|esfumarse|aparecer|v-vista
juntar|reunir|dispersar|v-grupo
permitir|autorizar|prohibir|v-regla
rechazar|rehusar|aceptar|v-elección
agrandar|ampliar|achicar|v-tamaño
admirar|respetar|despreciar|v-sentir
dañar|perjudicar|beneficiar|v-ayuda
recordar|rememorar|olvidar|v-mente
exacto|preciso|impreciso|detalle
cauteloso|precavido|imprudente|valor
humilde|modesto|arrogante|orgullo
breve|corto|extenso|tiempo
frágil|quebradizo|resistente|fuerza
hostil|agresivo|amistoso|modales
auténtico|genuino|falso|verdad
fértil|productivo|estéril|crecimiento
transparente|cristalino|opaco|luz
obligatorio|forzoso|optativo|regla
pasajero|temporario|permanente|tiempo
victoria|triunfo|derrota|n-resultado
valentía|coraje|cobardía|n-valor
riqueza|fortuna|pobreza|n-dinero
abundancia|profusión|escasez|n-cantidad
principio|inicio|final|n-tiempo
bondadoso|benévolo|malvado|modales
minucioso|detallista|descuidado|esfuerzo
culpable|responsable|inocente|justicia
animar|alentar|desanimar|v-ánimo
defender|proteger|atacar|v-ayuda
irse|marcharse|llegar|v-lugar
estirar|extender|encoger|v-tamaño
hundirse|sumergirse|flotar|v-agua
mezclar|combinar|separar|v-grupo
torcido|doblado|derecho|línea
repleto|atestado|desierto|contenido
suelto|flojo|apretado|agarre
rural|campestre|urbano|lugar
externo|exterior|interno|lado
visible|perceptible|invisible|luz
natural|orgánico|artificial|verdad
amanecer|alba|atardecer|n-día
entrada|acceso|salida|n-puerta
ganancia|beneficio|pérdida|n-dinero
castigo|sanción|premio|n-justicia
acelerar|apurar|frenar|v-velocidad
aumentar|incrementar|disminuir|v-tamaño
hábil|diestro|inepto|mente
ensuciar|manchar|limpiar|v-limpieza
enfriar|refrescar|calentar|v-calor
belleza|hermosura|fealdad|n-belleza
obsoleto|anticuado|actual|edad
sensato|juicioso|insensato|mente
escaso|insuficiente|abundante|cantidad
apacible|calmo|turbulento|ánimo
conciso|escueto|ampuloso|detalle
ferviente|apasionado|indiferente|voluntad
tedioso|aburrido|entretenido|interés
austero|sobrio|derrochador|dinero
efímero|fugaz|eterno|tiempo
sociable|extrovertido|huraño|compañía
laborioso|trabajador|haragán|energía
ambiguo|equívoco|inequívoco|verdad
entorpecer|obstaculizar|facilitar|v-ayuda
elogiar|alabar|criticar|v-hablar
revelar|descubrir|encubrir|v-vista
prosperar|florecer|decaer|v-crecer
corroborar|confirmar|desmentir|v-verdad
aliviar|mitigar|agravar|v-estado
postergar|aplazar|adelantar|v-tiempo
novato|principiante|experto|n-oficio
adversario|contrincante|aliado|n-lado
discordia|desavenencia|armonía|n-paz
cumbre|cima|base|n-lugar
prisa|apuro|demora|n-velocidad
pena|pesar|alegría|n-ánimo
superficial|somero|profundo|fondo
inevitable|ineludible|evitable|azar
indulgente|tolerante|severo|regla
tacaño|avaro|dadivoso|compartir
locuaz|charlatán|callado|sonido
diminuto|minúsculo|gigantesco|tamaño
súbito|repentino|gradual|velocidad
consentir|acceder|negarse|v-elección
aplacar|apaciguar|provocar|v-estado
absolver|exculpar|condenar|v-justicia
innato|congénito|adquirido|origen
árido|reseco|húmedo|agua
clandestino|secreto|público|ocultación
imparcial|ecuánime|parcial|justicia
nómada|errante|sedentario|energía
optimista|esperanzado|pesimista|ánimo
atento|vigilante|distraído|valor
superfluo|innecesario|imprescindible|regla
rígido|tieso|elástico|voluntad
denso|espeso|ralo|densidad
intrépido|audaz|cobarde|valor
cotidiano|diario|extraordinario|costumbre
nocivo|dañino|inofensivo|salud
ingenuo|cándido|astuto|mente
discrepar|disentir|coincidir|v-opinión
retener|conservar|soltar|v-mano
fortalecer|reforzar|debilitar|v-fuerza
sabiduría|erudición|ignorancia|n-mente`.split("\n"),
};

/** cloze, connectors: "cause|what followed|what you would NOT expect" (whole clauses). */
export const CAUSES: Record<Lang, string[]> = {
  en: `it was raining hard|we stayed indoors|we went for a picnic
the shop was closed|we went home without bread|we got the bread we wanted
Tom was very tired|he went to bed early|he danced all night
the road was icy|the bus drove slowly|the bus drove at full speed
nobody had watered the plants|they dried up|they grew tall and green
Ana had studied hard|she passed the exam|she failed the exam
the film was boring|half the audience left|everybody stayed to the end
the soup was too salty|nobody finished it|everybody asked for more
the lift was broken|we took the stairs|we got to the tenth floor in seconds
the dog heard a noise|it started barking|it went on sleeping
Leo had lost his key|he waited outside|he got into the house easily
the baby was asleep|we spoke quietly|we played loud music
the water was freezing|nobody went swimming|the children swam for hours
the bridge had fallen|the lorries took another road|the lorries crossed the river there
Mia was afraid of heights|she stayed on the ground|she climbed to the top
the tickets were free|the queue was very long|hardly anyone came
the phone battery was empty|I couldn't call you|I managed to call you
the map was wrong|we got lost|we found the way at once
the team had trained all year|it won the cup|it lost every match
the cake was still hot|we let it cool|we ate it straight away
Sam had missed the bus|he arrived late|he arrived on time
the sun was very strong|we put on hats|nobody got sunburnt
the box was too heavy|two people had to carry it|the little girl lifted it alone
the lake was frozen|people went skating|the ducks were swimming in it
the music was too loud|the neighbours complained|the neighbours slept well
the car had no petrol|it stopped on the hill|it kept going for miles
Eva had a cold|she stayed in bed|she went to work
the fruit was cheap|we bought a lot of it|we bought very little
the instructions were clear|everyone understood them|nobody understood them
the window was open|the bird flew in|the room was stuffy
the coat was too small|he gave it to his brother|he wore it every day
there was a power cut|we lit candles|the lights stayed on
the museum was free on Sundays|it was full of visitors|it was almost empty
the horse was frightened|it ran away|it stood quite still
the knife was blunt|it didn't cut the bread|it cut the bread easily
the teacher was ill|the lesson was cancelled|she gave the lesson
the story was funny|the children laughed|nobody laughed
the roof had a hole in it|the floor got wet|the floor stayed dry
the paint was still wet|we didn't touch the door|he leaned on the door
Ben had eaten a huge lunch|he wasn't hungry at dinner|he ate two dinners
the river had flooded|the farmers moved their cows|the farmers left their cows there
the test was very easy|everyone passed|half the class failed
the letter had no stamp|it was sent back|it was delivered the next day
the wind was strong|the kite flew high|the kite stayed on the ground
the glue was old|the handle fell off again|the handle stayed on for years
the hotel was full|we slept in the car|they found us a room
the guide spoke very fast|we missed half of it|we understood every word
the ice cream was melting|we ate it quickly|we took our time over it
the puppy was hungry|it ate everything|it didn't touch its food
the path was muddy|our boots got dirty|our shoes stayed clean
it was a holiday|the banks were closed|the banks were open
the actor forgot his lines|the audience noticed|nobody noticed
the jacket was on sale|she bought it|she left it in the shop
the village had no doctor|people drove to the city|people were treated there
the fog was thick|the flight was delayed|the flight left on time
the ladder was too short|we couldn't reach the roof|we reached the roof
the bag had a hole|the coins fell out|no coins were lost
the coffee was strong|he stayed awake|he fell asleep at once
the cat had seen a mouse|it sat by the wall for hours|it wandered off
the speech was very long|people began to yawn|people listened to every word`.split("\n"),
  es: `llovía muy fuerte|nos quedamos adentro|salimos a hacer un pícnic
el negocio estaba cerrado|volvimos sin pan|conseguimos el pan que queríamos
Tomás estaba muy cansado|se acostó temprano|bailó toda la noche
la ruta estaba congelada|el micro iba despacio|el micro iba a toda velocidad
nadie había regado las plantas|se secaron|crecieron altas y verdes
Ana había estudiado mucho|aprobó el examen|desaprobó el examen
la película era aburrida|medio público se fue|todos se quedaron hasta el final
la sopa estaba muy salada|nadie la terminó|todos pidieron más
el ascensor no andaba|subimos por la escalera|llegamos al décimo piso en segundos
el perro oyó un ruido|empezó a ladrar|siguió durmiendo
Leo había perdido la llave|esperó afuera|entró sin problemas a la casa
el bebé dormía|hablamos bajito|pusimos la música a todo volumen
el agua estaba helada|nadie se metió|los chicos nadaron durante horas
el puente se había caído|los camiones fueron por otra ruta|los camiones cruzaron el río por ahí
a Mía le daba miedo la altura|se quedó abajo|trepó hasta la punta
las entradas eran gratis|la fila era larguísima|casi no fue nadie
el celular no tenía batería|no pude llamarte|logré llamarte
el mapa estaba mal|nos perdimos|encontramos el camino enseguida
el equipo había entrenado todo el año|ganó la copa|perdió todos los partidos
la torta estaba caliente|la dejamos enfriar|la comimos en el momento
Simón había perdido el colectivo|llegó tarde|llegó a horario
el sol estaba fuertísimo|nos pusimos gorros|nadie se quemó
la caja era muy pesada|la llevaron entre dos|la nena la levantó sola
el lago estaba congelado|la gente fue a patinar|los patos nadaban en él
la música estaba muy fuerte|los vecinos se quejaron|los vecinos durmieron bien
el auto no tenía nafta|se paró en la subida|siguió andando muchos kilómetros
Eva estaba resfriada|se quedó en la cama|fue a trabajar
la fruta estaba barata|compramos un montón|compramos muy poca
las instrucciones eran claras|todos las entendieron|nadie las entendió
la ventana estaba abierta|entró un pájaro|el aire de la pieza era pesado
el abrigo le quedaba chico|se lo dio al hermano|lo usaba todos los días
se había cortado la luz|prendimos velas|las lámparas seguían encendidas
el museo era gratis los domingos|estaba lleno de gente|estaba casi vacío
el caballo se asustó|salió corriendo|se quedó quieto
el cuchillo no tenía filo|no cortaba el pan|cortaba el pan con facilidad
la maestra estaba enferma|se suspendió la clase|dio la clase
el cuento era gracioso|los chicos se rieron|nadie se rio
el techo tenía un agujero|se mojó el piso|el piso siguió seco
la pintura estaba fresca|no tocamos la puerta|él se apoyó en la puerta
Beto había almorzado muchísimo|no tenía hambre a la noche|cenó dos veces
el río se había desbordado|los granjeros movieron las vacas|los granjeros dejaron las vacas ahí
la prueba era facilísima|aprobaron todos|desaprobó medio curso
la carta no tenía estampilla|la devolvieron|la entregaron al día siguiente
había mucho viento|el barrilete voló alto|el barrilete no despegó
el pegamento era viejo|la manija se volvió a caer|la manija aguantó años
el hotel estaba lleno|dormimos en el auto|nos encontraron una habitación
el guía hablaba muy rápido|nos perdimos la mitad|entendimos cada palabra
el helado se derretía|lo comimos rápido|lo comimos con toda calma
el cachorro tenía hambre|se comió todo|no tocó la comida
el sendero estaba embarrado|se nos ensuciaron las botas|las zapatillas quedaron limpias
era feriado|los bancos estaban cerrados|los bancos estaban abiertos
el actor se olvidó la letra|el público se dio cuenta|nadie se dio cuenta
la campera estaba en oferta|la compró|la dejó en el negocio
el pueblo no tenía médico|la gente viajaba a la ciudad|a la gente la atendían ahí
la niebla era espesa|el vuelo se demoró|el vuelo salió a horario
la escalera era muy corta|no llegamos al techo|llegamos al techo
el bolso tenía un agujero|se cayeron las monedas|no se perdió ninguna moneda
el café estaba fuerte|se quedó despierto|se durmió enseguida
el gato había visto un ratón|esperó horas junto a la pared|se fue a pasear
el discurso era larguísimo|la gente empezó a bostezar|la gente escuchó cada palabra`.split("\n"),
};

/** proverb + sayend: "tag|beginning / ending|meaning". Wrong meanings come from other tags. */
export const SAYINGS: Record<Lang, string[]> = {
  en: `early|the early bird / catches the worm|Whoever starts first has the best chance.
early|a stitch in time / saves nine|Fixing a small problem now avoids a bigger one later.
early|strike while / the iron is hot|Use a good chance before it passes.
early|make hay / while the sun shines|Use good conditions while they last.
prep|better safe / than sorry|Being careful beats regretting it.
prep|look before / you leap|Think about the risks before you act.
prep|an ounce of prevention / is worth a pound of cure|Avoiding trouble is easier than putting it right.
patience|Rome wasn't / built in a day|Great things take time.
patience|good things come / to those who wait|Being patient pays off.
patience|slow and steady / wins the race|Working at an even pace beats rushing.
patience|a watched pot / never boils|Waiting feels longer when you keep checking.
haste|haste makes / waste|Rushing leads to mistakes.
haste|more haste, / less speed|Hurrying makes you take longer in the end.
effort|practice / makes perfect|You get good at something by repeating it.
effort|no pain, / no gain|You must work hard to get results.
effort|where there's a will, / there's a way|If you want something enough, you'll manage it.
effort|if at first you don't succeed, / try, try again|Keep going after a failure.
effort|little strokes / fell great oaks|Many small efforts add up to something big.
looks|don't judge a book / by its cover|What something looks like doesn't tell you what it is.
looks|all that glitters / is not gold|Something attractive may be worth little.
looks|appearances / can be deceptive|What you see at first may be misleading.
looks|beauty is only / skin deep|Character matters more than looks.
deeds|actions speak / louder than words|What people do shows more than what they say.
deeds|easier said / than done|Talking about it is simpler than doing it.
deeds|practise what / you preach|Do yourself what you tell others to do.
team|many hands / make light work|A job is easier when people share it.
team|two heads / are better than one|Thinking together gives better answers.
team|birds of a feather / flock together|People who are alike spend time together.
team|united we stand, / divided we fall|A group is strong only while it holds together.
toomany|too many cooks / spoil the broth|A job goes wrong when too many people run it.
sure|a bird in the hand / is worth two in the bush|Something certain beats something better that is only possible.
sure|don't count your chickens / before they hatch|Don't rely on something that hasn't happened yet.
sure|don't put all your eggs / in one basket|Spread your risks instead of depending on one thing.
good|every cloud / has a silver lining|Something good can come out of bad things.
good|when life gives you lemons, / make lemonade|Turn a bad situation into something useful.
good|it's an ill wind / that blows nobody any good|Even bad events help someone.
family|the apple doesn't fall / far from the tree|Children turn out like their parents.
family|blood is thicker / than water|Family ties are the strongest.
family|like father, / like son|A son behaves the way his dad does.
habit|old habits / die hard|It is difficult to stop doing what you're used to.
habit|you can't teach an old dog / new tricks|People who are set in their ways rarely change.
habit|a leopard can't / change its spots|Nobody can alter their true nature.
absence|out of sight, / out of mind|We forget what we don't see.
absence|absence makes / the heart grow fonder|Being apart makes you love someone more.
absence|when the cat's away, / the mice will play|People misbehave when nobody is in charge.
money|money doesn't / grow on trees|You have to earn what you spend.
money|a penny saved / is a penny earned|Not spending is as good as earning.
money|a fool and his money / are soon parted|Foolish people spend quickly.
free|there's no such thing / as a free lunch|Everything costs someone something.
free|don't look a gift horse / in the mouth|Don't find fault with a present.
free|beggars / can't be choosers|If you're asking for help, take what you're offered.
fault|people in glass houses / shouldn't throw stones|Don't criticise faults you have too.
fault|the pot calling / the kettle black|Someone accuses another of their own fault.
fault|a bad workman / blames his tools|People blame other things for their own poor work.
past|let bygones / be bygones|Forgive and forget old quarrels.
past|it's no use crying / over spilt milk|Don't waste time on what can't be undone.
past|it's all water / under the bridge|What happened no longer matters.
past|time heals / all wounds|Pain fades as the years go by.
learn|once bitten, / twice shy|After a bad experience you're more careful.
learn|you learn / from your mistakes|Getting things wrong teaches you.
learn|experience is / the best teacher|You learn most by living through things.
revenge|what goes around / comes around|How you treat others comes back to you.
revenge|you reap / what you sow|You get the results of what you did.
revenge|two wrongs / don't make a right|Paying back harm with harm solves nothing.
risk|nothing ventured, / nothing gained|You can't win without taking a chance.
risk|fortune favours / the bold|People who dare are the ones who succeed.
risk|he who hesitates / is lost|Waiting too long to decide makes you lose out.
curious|curiosity killed / the cat|Asking too much can get you into trouble.
curious|let sleeping dogs / lie|Don't stir up trouble that is quiet now.
curious|don't open / a can of worms|Don't start something that brings many problems.
talk|silence / is golden|Sometimes it is best to say nothing.
talk|empty vessels / make the most noise|Those who know least talk the most.
talk|the squeaky wheel / gets the grease|Whoever complains gets attention.
taste|beauty is in the eye / of the beholder|People find different things attractive.
taste|one man's trash / is another man's treasure|What one person throws out another values.
taste|to each / his own|Everyone likes different things.
fit|when in Rome, / do as the Romans do|Follow the customs of the place you're in.
rumour|there's no smoke / without fire|If people are talking, there is probably some truth in it.
rumour|don't believe everything / you hear|Check stories before you trust them.
luck|lightning never strikes / twice in the same place|The same misfortune won't happen again to you.
luck|it never rains / but it pours|Troubles come several at a time.
luck|third time's / the charm|After two failures, the next try works.
honest|honesty is / the best policy|Telling the truth works out best.
honest|the truth / will out|Lies are found out in the end.
friend|a friend in need / is a friend indeed|Who helps you in hard times truly cares.
friend|keep your friends close / and your enemies closer|Watch the people you don't trust.
necessity|necessity is / the mother of invention|Needing something makes people find new ideas.
power|the pen is / mightier than the sword|Ideas change more than violence.
power|knowledge / is power|Those who know more can do more.
big|don't make a mountain / out of a molehill|Don't treat a small problem as a huge one.
big|don't sweat / the small stuff|Don't worry about minor things.
both|you can't have your cake / and eat it|You can't keep two things that exclude each other.
both|kill two birds / with one stone|Get two things done with a single action.
both|jack of all trades, / master of none|Someone does many things but none really well.
late|better late / than never|Doing it after the deadline beats not doing it.
late|don't shut the stable door / after the horse has bolted|It's pointless to protect something already lost.
late|there's no time / like the present|Do it right now.
home|there's no place / like home|You feel best in your own house.
home|home is where / the heart is|You belong wherever the people you love are.
end|all's well / that ends well|A good result makes up for earlier problems.
end|all good things / must come to an end|Nothing pleasant lasts forever.`.split("\n"),
  es: `madrugar|al que madruga / Dios lo ayuda|A quien empieza temprano le va mejor.
madrugar|no dejes para mañana / lo que podés hacer hoy|Hacé las cosas ahora en vez de postergarlas.
madrugar|camarón que se duerme / se lo lleva la corriente|El que se distrae pierde su oportunidad.
prevenir|más vale prevenir / que curar|Evitar el problema es mejor que arreglarlo.
prevenir|hombre prevenido / vale por dos|El que se prepara tiene ventaja.
paciencia|no se ganó Zamora / en una hora|Las cosas importantes llevan tiempo.
paciencia|la paciencia es la madre / de la ciencia|Con calma se llega a saber y a lograr las cosas.
paciencia|piano piano / se va lontano|A ritmo tranquilo se llega más lejos.
apuro|vísteme despacio / que tengo prisa|Si te apurás, tardás más.
apuro|el que mucho abarca / poco aprieta|Quien hace demasiadas cosas no hace bien ninguna.
esfuerzo|el que quiere celeste, / que le cueste|Para conseguir algo hay que esforzarse.
esfuerzo|la práctica hace / al maestro|Se aprende repitiendo.
esfuerzo|querer / es poder|Con voluntad suficiente se logra.
esfuerzo|el que la sigue / la consigue|Insistir da resultado.
esfuerzo|gota a gota / se llena la bota|Muchos esfuerzos chicos suman uno grande.
aspecto|no todo lo que brilla / es oro|Algo atractivo puede valer poco.
aspecto|las apariencias / engañan|Lo que se ve al principio puede confundir.
aspecto|el hábito / no hace al monje|La ropa no dice cómo es una persona.
aspecto|aunque la mona se vista de seda, / mona se queda|Un arreglo por fuera no cambia lo que algo es.
aspecto|caras vemos, / corazones no sabemos|Nadie conoce por fuera lo que siente otro.
hechos|del dicho al hecho / hay mucho trecho|Decirlo es más fácil que hacerlo.
hechos|obras son amores / y no buenas razones|Lo que se hace vale más que lo que se dice.
hechos|perro que ladra / no muerde|El que más amenaza es el que menos hace.
hechos|en casa de herrero, / cuchillo de palo|Falta algo justo donde debería sobrar.
equipo|la unión / hace la fuerza|Juntos se puede más que por separado.
equipo|cuatro ojos / ven más que dos|Entre varios se piensa mejor.
equipo|una mano lava la otra / y las dos lavan la cara|Ayudarse mutuamente les sirve a todos.
demasiados|muchas manos en un plato / hacen mucho garabato|Si se meten demasiados, el trabajo sale mal.
seguro|más vale pájaro en mano / que cien volando|Es mejor lo seguro que algo mejor pero dudoso.
seguro|más vale malo conocido / que bueno por conocer|Mejor quedarse con lo que uno ya sabe cómo es.
seguro|no vendas la piel del oso / antes de cazarlo|No cuentes con algo que todavía no pasó.
bueno|no hay mal / que por bien no venga|Algo positivo puede salir de una desgracia.
bueno|al mal tiempo, / buena cara|Hay que tomar los problemas con buen ánimo.
bueno|después de la tormenta / siempre llega la calma|Los momentos difíciles se terminan.
familia|de tal palo, / tal astilla|Los hijos se parecen a los padres.
familia|hijo de tigre / sale rayado|Los chicos heredan cómo son sus papás.
habito|genio y figura / hasta la sepultura|Nadie cambia su manera de ser.
habito|loro viejo / no aprende a hablar|A cierta edad cuesta incorporar cosas nuevas.
habito|el zorro pierde el pelo / pero no las mañas|Con los años no se van las malas costumbres.
habito|la cabra siempre / tira al monte|Cada uno vuelve a lo que es por naturaleza.
ausencia|ojos que no ven, / corazón que no siente|Lo que no se sabe no hace sufrir.
ausencia|cuando el gato no está, / los ratones bailan|Sin nadie que controle, todos hacen lo que quieren.
ausencia|el que se fue a Sevilla / perdió su silla|Quien deja su lugar se queda sin él.
plata|cuentas claras / conservan la amistad|Conviene ser ordenado con lo que se debe entre amigos.
plata|lo barato / sale caro|Ahorrar en calidad termina costando más.
plata|la avaricia / rompe el saco|El que quiere demasiado se queda sin nada.
regalo|a caballo regalado / no se le miran los dientes|No hay que criticar un regalo.
regalo|a falta de pan, / buenas son tortas|Si no hay lo ideal, sirve lo que haya.
regalo|cuando hay hambre / no hay pan duro|El que necesita acepta lo que le den.
defecto|ver la paja en el ojo ajeno / y no la viga en el propio|Criticar en otros un defecto que uno tiene más grande.
defecto|el burro hablando / de orejas|Alguien critica lo mismo que tiene.
defecto|le echa la culpa al chancho / y no al que le da de comer|Se acusa al que no es el verdadero responsable.
pasado|agua pasada / no mueve molino|Lo que ya fue no debe preocupar.
pasado|a lo hecho, / pecho|Hay que aceptar las consecuencias de lo que uno hizo.
pasado|borrón / y cuenta nueva|Olvidar los problemas anteriores y empezar otra vez.
aprender|el que se quema con leche / ve una vaca y llora|Una mala experiencia te vuelve desconfiado.
aprender|echando a perder / se aprende|Equivocarse enseña.
aprender|más sabe el diablo por viejo / que por diablo|Los años enseñan más que el talento.
devolver|el que siembra vientos / recoge tempestades|Quien causa problemas los termina sufriendo.
devolver|quien a hierro mata / a hierro muere|Te van a tratar tan mal como tratás.
devolver|cría cuervos / y te sacarán los ojos|Hay gente que responde con maldad a quien la cuidó.
riesgo|el que no arriesga / no gana|Sin animarse no se consigue nada.
riesgo|quien quita la ocasión / quita el peligro|Es mejor alejarse de las tentaciones.
riesgo|tanto va el cántaro a la fuente / que al final se rompe|Si te exponés muchas veces, algo malo pasa.
callar|en boca cerrada / no entran moscas|A veces conviene no decir nada.
callar|el que calla / otorga|No responder se toma como un sí.
callar|a buen entendedor, / pocas palabras|A quien comprende rápido no hace falta explicarle mucho.
callar|por la boca / muere el pez|Hablar de más trae problemas.
gusto|sobre gustos / no hay nada escrito|A cada uno le puede agradar algo distinto.
gusto|cada loco / con su tema|Todos tienen su propia obsesión.
adaptar|donde fueres, / haz lo que vieres|Seguí las costumbres del lugar.
rumor|cuando el río suena, / agua trae|Si se comenta tanto, algo de cierto debe haber.
rumor|pueblo chico, / infierno grande|En un lugar con poca gente, todos hablan de todos.
mentira|la mentira / tiene patas cortas|Los engaños se descubren enseguida.
mentira|en boca del mentiroso, / lo cierto se hace dudoso|Al que engaña siempre no se le cree ni la verdad.
amigos|dime con quién andas / y te diré quién eres|A una persona se la conoce por su compañía.
amigos|en las malas se conoce / a los amigos|Quien te acompaña en un mal momento te quiere de verdad.
amigos|Dios los cría / y ellos se juntan|Los que son parecidos terminan andando juntos.
necesidad|la necesidad / tiene cara de hereje|Cuando algo falta, uno hace lo que normalmente no haría.
necesidad|el que no llora / no mama|Si no pedís, no te dan.
exagerar|mucho ruido / y pocas nueces|Se anuncia algo enorme y resulta poca cosa.
exagerar|ahogarse / en un vaso de agua|Desesperarse por un problema mínimo.
doble|matar dos pájaros / de un tiro|Resolver dos cosas con una sola acción.
doble|no se puede estar en misa / y en la procesión|Es imposible hacer dos cosas distintas al mismo tiempo.
doble|el que mucho se despide / pocas ganas tiene de irse|Quien no termina de saludar quiere quedarse.
tarde|más vale tarde / que nunca|Es mejor hacerlo con demora que no hacerlo.
tarde|a buenas horas / mangas verdes|La ayuda llegó cuando ya no servía.
tarde|árbol que nace torcido / jamás su tronco endereza|Lo que empieza mal es muy difícil de corregir.
casa|cada casa / es un mundo|Todas las familias tienen sus propias costumbres.
casa|el casado / casa quiere|Una pareja necesita vivir por su cuenta.
detalle|los árboles / no dejan ver el bosque|Mirar tanto los detalles impide ver lo general.
detalle|buscarle la quinta pata / al gato|Complicar algo que es simple.
suerte|unos nacen con estrella / y otros nacen estrellados|A algunos les sale todo bien y a otros todo mal.
suerte|la tercera / es la vencida|Después de dos fracasos, el próximo intento sale.
suerte|a río revuelto, / ganancia de pescadores|Algunos se aprovechan cuando hay desorden.
nadie|nadie es profeta / en su tierra|A uno lo valoran menos los que lo conocen de siempre.
nadie|en el país de los ciegos, / el tuerto es rey|Entre los que no saben nada, se destaca el que sabe un poco.`.split("\n"),
};

/** clues: "thing: six things that point to it" (3 are shown). Things that share a clue, or are
 *  listed after =, are never offered together. */
export const CLUES: Record<Lang, string[]> = {
  en: `an airport: runway, control tower, boarding pass, suitcase, passport, pilot
a hospital: ward, nurse, stretcher, operating table, ambulance, patient
a farm: barn, tractor, scarecrow, hen house, plough, hay
a circus: clown, trapeze, juggler, ringmaster, big top, acrobat
a school: blackboard, homework, playground, teacher, pupil, desk
a library: bookshelf, silence, borrowed novel, card catalogue, reading lamp, late fee
a theatre: curtain, stage, actor, box office, costume, interval
a court: judge, jury, lawyer, witness, verdict, gavel
a beach: sandcastle, sunshade, seashell, wave, lifeguard, bucket and spade = a ship
a kitchen: oven, saucepan, whisk, fridge, sink, chopping board = a bakery, a restaurant
a bakery: dough, flour sack, baguette, rolling pin, early start, wedding cake
a restaurant: menu, waiter, tip, reserved table, bill, chef
a ship: anchor, captain, porthole, deck, rudder, cargo
a train: carriage, rails, platform, driver, sleeping car, level crossing
a castle: moat, drawbridge, dungeon, knight, tower, throne
a desert: camel, cactus, dune, oasis, sandstorm, mirage
a jungle: vines, toucan, jaguar, monkey, orchid, machete
a volcano: lava, crater, eruption, ash, magma, smoking peak
a football match: goalkeeper, corner, red card, half-time, penalty, striker
a game of chess: bishop, pawn, checkmate, knight, black square, queen = a castle
a garden: flower bed, watering can, lawn, hedge, rake, rose bush = a farm
a bathroom: shower, toothbrush, towel, soap dish, bath, shampoo
an office: photocopier, meeting, stapler, boss, desk, swivel chair
a wedding: bride, bouquet, two rings, veil, best man, vows
a birthday: candles, presents, balloons, party hat, cake, invitation
Halloween: pumpkin, costume, sweets, bat, haunted house, trick
Christmas: reindeer, tree, sleigh, carols, stocking, mistletoe
a police station: handcuffs, fingerprints, detective, cell, uniform, siren
a fire station: siren, long ladder, hose, helmet, pole, red truck
a post office: stamp, parcel, envelope, letter, postcode, scales
a gym: dumbbell, treadmill, mat, trainer, exercise bike, sweat
a zoo: cage, keeper, elephant, penguin pool, monkey, feeding time
a cinema: big screen, popcorn, ticket, trailer, projector, usher
a camera: lens, flash, zoom, tripod, shutter, film roll
a piano: pedals, black keys, stool, 88 keys, tuner, concert
a guitar: six strings, plectrum, frets, strap, chords, neck
a bicycle: pedals, handlebars, chain, two wheels, saddle, bell
a computer: keyboard, mouse, screen, password, printer, software
winter: scarf, snowman, sledge, icicle, frozen lake, woolly hat
autumn: falling leaves, acorns, chestnuts, rake, back to school, brown and orange
a pirate: eye patch, parrot, treasure map, hook, wooden leg, skull flag = a ship
a witch: broomstick, cauldron, spell, black cat, pointed hat, wart
a detective: magnifying glass, clue, suspect, alibi, case, notebook
a doctor: stethoscope, prescription, white coat, patient, waiting room, diagnosis
a dentist: drill, filling, toothache, reclining chair, mouthwash, molar
an astronaut: rocket, space suit, zero gravity, moon landing, countdown, helmet
a spider: eight legs, web, silk, trapped fly, venom, egg sac
a bee: honey, sting, stripes, hive, pollen, buzz
a camel: hump, desert, caravan, long eyelashes, thirst, hooves
a museum: exhibit, guard, glass case, statue, guided tour, dinosaur skeleton
camping: tent, sleeping bag, campfire, torch, marshmallows, mosquitoes
a planet: orbit, rings, Saturn, moons, Mars, telescope`.split("\n"),
  es: `un aeropuerto: pista, torre de control, tarjeta de embarque, valija, pasaporte, piloto
un hospital: guardia, enfermera, camilla, quirófano, ambulancia, paciente
una granja: granero, tractor, espantapájaros, gallinero, arado, fardo
un circo: payaso, trapecio, malabarista, domador, carpa, acróbata
una escuela: pizarrón, tarea, recreo, maestra, guardapolvo, boletín
una biblioteca: estante, silencio, libro prestado, fichero, lámpara de lectura, bibliotecaria
un teatro: telón, escenario, actriz, boletería, vestuario, butaca
un juicio: juez, jurado, abogado, testigo, veredicto, martillo
la playa: castillo de arena, sombrilla, caracol, ola, guardavidas, balde y pala
la cocina: horno, cacerola, batidor, heladera, pileta, tabla de picar = una panadería, un restaurante
una panadería: masa, bolsa de harina, medialuna, palo de amasar, miga, mostrador
un restaurante: menú, mozo, propina, mesa reservada, cuenta, chef
un barco: ancla, capitán, ojo de buey, cubierta, timón, proa
un tren: vagón, vías, andén, maquinista, coche cama, barrera
un castillo: foso, puente levadizo, calabozo, caballero, torre, trono
el desierto: camello, cactus, duna, oasis, tormenta de arena, espejismo
la selva: lianas, tucán, yaguareté, mono, orquídea, machete
un volcán: lava, cráter, erupción, ceniza, magma, humo en la cima
un partido de fútbol: arquero, córner, tarjeta roja, entretiempo, penal, hinchada
una partida de ajedrez: alfil, peón, jaque mate, enroque, casilla negra, torre
un jardín: cantero, regadera, césped, cerco, rastrillo, rosal = una granja
el baño: ducha, cepillo de dientes, toalla, jabonera, bañadera, champú
una oficina: fotocopiadora, reunión, abrochadora, jefe, escritorio, silla giratoria
un casamiento: novia, ramo, dos anillos, velo, padrino, vals
un cumpleaños: velitas, regalos, globos, bonete, torta, piñata
la Navidad: reno, arbolito, trineo, villancico, pesebre, pan dulce
el carnaval: comparsa, murga, serpentina, disfraz, papel picado, carroza
una comisaría: esposas, huellas digitales, patrullero, calabozo, denuncia, uniforme
un cuartel de bomberos: sirena, escalera larga, manguera, casco, camión rojo, incendio
el correo: estampilla, encomienda, sobre, carta, código postal, cartero
un gimnasio: mancuerna, cinta de correr, colchoneta, entrenador, bicicleta fija, pesas
un zoológico: jaula, cuidador, elefante, jirafa, mono, pingüinera
el cine: pantalla gigante, pochoclo, entrada, avance, proyector, acomodador
una cámara de fotos: lente, flash, zoom, trípode, rollo, retrato
un piano: pedales, teclas negras, banqueta, 88 teclas, afinador, cola
una guitarra: seis cuerdas, púa, trastes, clavijas, acordes, fogón
una bicicleta: pedales, manubrio, cadena, dos ruedas, asiento, timbre
una computadora: teclado, mouse, pantalla, contraseña, impresora, programa
el invierno: bufanda, muñeco de nieve, estufa, helada, gorro de lana, chocolate caliente
el otoño: hojas secas, castañas, rastrillo, árboles pelados, viento, marrón y naranja
un pirata: parche en el ojo, loro, mapa del tesoro, garfio, pata de palo, bandera con calavera = un barco
una bruja: escoba, caldero, hechizo, gato negro, sombrero en punta, verruga
un detective: lupa, pista, sospechoso, coartada, caso, libreta
un médico: estetoscopio, receta, consultorio, paciente, sala de espera, diagnóstico
un dentista: torno, caries, dolor de muelas, sillón reclinable, enjuague, anestesia
un astronauta: cohete, traje espacial, gravedad cero, alunizaje, cuenta regresiva, estación orbital
una araña: ocho patas, tela, hilo de seda, mosca atrapada, veneno, rincón oscuro
una abeja: miel, aguijón, rayas, colmena, polen, zumbido
el mate: bombilla, yerba, termo, ronda, pava, cebador
un asado: parrilla, carbón, chorizo, chimichurri, brasas, domingo
un museo: vitrina, guardia de sala, estatua, visita guiada, esqueleto de dinosaurio, cuadro
un campamento: carpa, bolsa de dormir, fogón, linterna, malvaviscos, mosquitos
un planeta: órbita, anillos, Saturno, lunas, Marte, telescopio`.split("\n"),
};

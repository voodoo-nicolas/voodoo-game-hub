// Everyday expressions for proverb ("what does it mean?"): "tag|expression|meaning". The wrong
// options are the meanings of expressions with OTHER tags. Written separately per language.
import type { Lang } from "./registry.ts";
export const IDIOMS: Record<Lang, string[]> = {
  en: `easy|a piece of cake|Very easy to do.
easy|like shooting fish in a barrel|So simple that you can't fail.
easy|with one hand tied behind your back|Without any difficulty at all.
start|break the ice|Get people talking when they first meet.
start|get the ball rolling|Make something begin.
start|start from scratch|Begin again with nothing.
start|turn over a new leaf|Begin to behave better.
secret|let the cat out of the bag|Reveal a secret by accident.
secret|spill the beans|Tell what was meant to stay hidden.
secret|keep it under your hat|Don't tell anyone.
secret|my lips are sealed|I won't tell a soul.
secret|a little bird told me|I won't say who gave me this news.
secret|behind closed doors|In private, where others can't see.
angry|hit the roof|Suddenly become furious.
angry|see red|Lose your temper.
angry|blow a fuse|Explode with rage.
angry|it makes my blood boil|It makes me very angry.
angry|get out of bed on the wrong side|Be grumpy all day.
money|cost an arm and a leg|Be extremely expensive.
money|break the bank|Use up all your savings.
money|tighten your belt|Spend less than before.
money|be broke|Have no cash left.
money|make ends meet|Earn just enough to live on.
money|born with a silver spoon in your mouth|Come from a rich family.
money|a rip-off|Something that costs far too much.
sick|under the weather|Feeling slightly ill.
sick|as right as rain|Perfectly well again.
sick|as fit as a fiddle|In very good health.
rare|once in a blue moon|Almost never.
rare|when pigs fly|Never, because it's impossible.
time|in the nick of time|Just before it was too late.
time|at the eleventh hour|At the last possible moment.
time|around the clock|All day and all night.
time|in the blink of an eye|Extremely quickly.
time|call it a day|Stop working for now.
time|killing time|Doing something just while you wait.
scared|have butterflies in your stomach|Feel nervous before something important.
scared|get cold feet|Lose your nerve at the last minute.
scared|shake like a leaf|Tremble with fear.
scared|make your hair stand on end|Terrify you.
sad|down in the dumps|Unhappy and without energy.
sad|have a lump in your throat|Be about to cry.
sad|break someone's heart|Make someone who loves you suffer.
glad|over the moon|Extremely happy.
glad|on cloud nine|Full of joy.
glad|have a whale of a time|Enjoy yourself a lot.
tired|hit the sack|Go to bed.
tired|run out of steam|Have no energy left.
tired|not sleep a wink|Stay awake all night.
talk|beat around the bush|Avoid saying what you really mean.
talk|get straight to the point|Say the important thing at once.
talk|talk the hind legs off a donkey|Speak for far too long.
talk|call a spade a spade|Speak plainly, even if it isn't pleasant.
talk|bite your tongue|Stop yourself from saying something.
talk|put your foot in your mouth|Say something embarrassing by mistake.
trick|pull someone's leg|Joke by telling someone something untrue.
trick|pull the wool over someone's eyes|Deceive somebody.
trick|a wild goose chase|A search that was never going to find anything.
trick|cry wolf|Ask for help when nothing is wrong.
trick|fall for it hook, line and sinker|Believe a lie completely.
mistake|bark up the wrong tree|Look for the answer in the wrong place.
mistake|drop the ball|Fail to do something you were responsible for.
mistake|back to square one|Having to start over because it failed.
mistake|a slip of the tongue|A word said by accident.
mistake|miss the boat|Lose a chance by being too slow.
hard|bite off more than you can chew|Take on more than you can manage.
hard|an uphill battle|Something very difficult to achieve.
hard|find a needle in a haystack|Search for something almost impossible to find.
hard|go the extra mile|Do more than you were asked to.
hard|burn the midnight oil|Work or study until late at night.
hard|pull your weight|Do your fair share of the work.
hard|leave no stone unturned|Try every possible way.
trouble|be in hot water|Have problems because of what you did.
trouble|out of the frying pan into the fire|From a bad situation to a worse one.
trouble|add fuel to the fire|Make an argument worse.
trouble|a storm in a teacup|A lot of fuss about nothing important.
trouble|the last straw|The final small thing that makes it unbearable.
trouble|be in the same boat|Share the same difficult situation.
trouble|skating on thin ice|Doing something that could go badly wrong.
trouble|open old wounds|Bring back painful memories.
honest|cards on the table|Being open about what you intend.
honest|come clean|Admit the truth.
honest|keep your word|Do what you promised.
help|lend a hand|Give someone some assistance.
help|a shoulder to cry on|Someone who listens when you're upset.
help|have someone's back|Be ready to defend someone.
help|give someone a leg up|Help someone get ahead.
like|two peas in a pod|People who look or act just the same.
like|a chip off the old block|Someone very like their mother or father.
like|be on the same wavelength|Understand each other easily.
differ|like chalk and cheese|Completely unlike each other.
differ|agree to disagree|Accept that you won't share an opinion.
differ|a different kettle of fish|Something that is not the same thing at all.
love|have a soft spot for someone|Feel special affection for a person.
love|the apple of someone's eye|The person someone loves most.
love|tie the knot|Get married.
love|fall head over heels|Fall completely in love.
fight|bury the hatchet|Make peace after a quarrel.
fight|be at each other's throats|Argue all the time.
fight|have a bone to pick with someone|Want to complain to someone.
fight|clear the air|Talk things over to end bad feelings.
odd|stick out like a sore thumb|Be very easy to notice.
odd|a fish out of water|Someone who feels they don't belong.
odd|the black sheep of the family|The relative who brings shame.
odd|the elephant in the room|The obvious problem nobody mentions.
clever|hit the nail on the head|Say exactly the right thing.
clever|put two and two together|Work out the truth from the clues.
clever|have a good head on your shoulders|Be sensible.
clever|know something inside out|Understand it in every detail.
clever|learn by heart|Memorise word for word.
clever|a brainwave|A sudden good idea.
confused|it's all Greek to me|I don't understand any of it.
confused|not make head or tail of it|Be unable to understand.
confused|it slipped my mind|I forgot about it.
confused|it's on the tip of my tongue|I nearly remember the word.
confused|have your head in the clouds|Be a daydreamer who doesn't pay attention.
food|eat like a horse|Have a huge appetite.
food|have a sweet tooth|Love sugary things.
food|make your mouth water|Look or smell delicious.
food|wolf something down|Swallow a meal very fast.
calm|keep your cool|Stay relaxed under pressure.
calm|take it with a pinch of salt|Don't believe all of it.
calm|let your hair down|Relax and stop worrying about manners.
calm|as cool as a cucumber|Not worried in the least.
calm|sleep on it|Wait until tomorrow before deciding.
decide|sit on the fence|Refuse to take sides.
decide|the ball is in your court|It is your turn to act.
decide|cross that bridge when you come to it|Deal with a problem only if it happens.
decide|bite the bullet|Force yourself to do something unpleasant.
decide|change your tune|Express a new opinion.
decide|be of two minds|Be unable to choose.
boss|wear the trousers|Be the one in charge at home.
boss|call the shots|Make the decisions.
boss|play second fiddle|Be less important than someone else.
boss|toe the line|Obey the rules.
lose|throw in the towel|Give up.
lose|go down in flames|Fail completely.
lose|be a sore loser|Get angry when somebody else wins.
win|pass with flying colours|Do extremely well in a test.
win|steal the show|Get all the attention and praise.
win|win hands down|Beat everyone by far.
win|sell like hot cakes|Be bought by lots of people quickly.
quiet|you could hear a pin drop|There was total silence.
quiet|as quiet as a mouse|Making no noise at all.
crowd|packed like sardines|Squeezed together with no space.
crowd|three's a crowd|A couple would rather be alone.
rain|it's raining cats and dogs|There is a heavy downpour.
rain|save it for a rainy day|Keep it for when you may need it.
risk|play with fire|Do something dangerous.
risk|take the plunge|Finally dare to do something big.
risk|a leap in the dark|An action whose result you can't guess.
work|cut corners|Do a job badly to save effort.
work|pass the buck|Leave the responsibility to somebody else.
work|have a lot on your plate|Be very busy.
work|get the sack|Lose your job.
work|learn the ropes|Find out how a job is done.
lucky|a blessing in disguise|Something bad that turned out well.
lucky|keep your fingers crossed|Hope that things go well.
lucky|strike gold|Find something very valuable.
far|in the middle of nowhere|A long way from any town.
far|a stone's throw away|Very near.
far|as the crow flies|In a straight line.
limit|draw the line|Say what you won't accept.
limit|go over the top|Do something in an exaggerated way.
limit|the sky's the limit|There is nothing you can't achieve.
old|over the hill|No longer young enough.
old|long in the tooth|Rather aged.
old|a trip down memory lane|Remembering happy times from the past.
proud|blow your own trumpet|Boast about yourself.
proud|swallow your pride|Accept something humiliating.
proud|too big for your boots|Thinking you're more important than you are.`.split("\n"),
  es: `facil|es pan comido|Es muy sencillo de hacer.
facil|con los ojos cerrados|Sin ninguna dificultad.
facil|coser y cantar|Algo que sale solo.
empezar|romper el hielo|Lograr que la gente empiece a charlar.
empezar|empezar de cero|Volver a arrancar sin nada.
empezar|dar vuelta la página|Dejar atrás lo que pasó y seguir.
secreto|irse de boca|Contar lo que no había que contar.
secreto|me lo contó un pajarito|No voy a decir quién me lo dijo.
secreto|soy una tumba|No se lo voy a contar a nadie.
secreto|a puertas cerradas|En privado, sin que otros vean.
secreto|descubrir el pastel|Dejar a la vista algo que se escondía.
enojo|estar hecho una furia|Estar enojadísimo.
enojo|se le saltó la térmica|Perdió la calma de golpe.
enojo|levantarse con el pie izquierdo|Estar de mal humor todo el día.
enojo|sacar de quicio|Hacer enojar mucho a alguien.
enojo|echar humo|Estar furioso.
dinero|costar un ojo de la cara|Ser carísimo.
dinero|estar seco|No tener nada de plata.
dinero|ajustarse el cinturón|Gastar menos que antes.
dinero|llegar a fin de mes|Que el sueldo alcance justo.
dinero|tirar la casa por la ventana|Gastar muchísimo en un festejo.
dinero|tirar manteca al techo|Derrochar.
dinero|nacer en cuna de oro|Venir de una familia rica.
dinero|ser un codito de oro|Ser muy tacaño.
salud|estar hecho un trapo|Sentirse muy mal del cuerpo.
salud|estar fuerte como un roble|Tener una salud excelente.
salud|vender salud|Verse muy sano.
raro|cada muerte de obispo|Casi nunca.
raro|cuando las vacas vuelen|Jamás, porque es imposible.
raro|de Pascuas a Ramos|Muy de vez en cuando.
tiempo|en un abrir y cerrar de ojos|Rapidísimo.
tiempo|a último momento|Justo antes de que sea tarde.
tiempo|matar el tiempo|Entretenerse mientras se espera.
tiempo|de sol a sol|Durante todo el día.
tiempo|hacer tiempo|Demorarse a propósito hasta que llegue la hora.
miedo|tener el corazón en la boca|Estar muy asustado o ansioso.
miedo|temblar como una hoja|Tener muchísimo miedo.
miedo|poner los pelos de punta|Dar terror.
miedo|quedarse helado|Quedar paralizado por el susto.
miedo|achicarse|Perder el coraje a la hora de actuar.
tristeza|andar con cara larga|Verse triste.
tristeza|tener un nudo en la garganta|Estar a punto de llorar.
tristeza|llorar a moco tendido|Llorar muchísimo.
tristeza|se me partió el alma|Me dio muchísima pena.
alegria|estar chocho|Estar contentísimo.
alegria|tocar el cielo con las manos|Sentir una felicidad enorme.
alegria|estar en el séptimo cielo|Ser feliz por completo.
cansancio|estar muerto|No dar más del cansancio.
cansancio|no pegar un ojo|Pasar la noche sin dormir.
cansancio|dormir como un tronco|Descansar muy profundamente.
cansancio|quedarse sin pilas|No tener más energía.
hablar|irse por las ramas|No decir lo importante.
hablar|ir al grano|Decir lo principal sin vueltas.
hablar|hablar hasta por los codos|Charlar sin parar.
hablar|no tener pelos en la lengua|Decir lo que se piensa sin cuidado.
hablar|morderse la lengua|Aguantarse las ganas de decir algo.
hablar|meter la pata|Decir o hacer algo inoportuno.
engaño|tomar el pelo|Burlarse haciendo creer algo falso.
engaño|dar gato por liebre|Vender algo malo como si fuera bueno.
engaño|hacer el cuento del tío|Estafar con una historia inventada.
engaño|meter el perro|Engañar en un negocio.
engaño|morder el anzuelo|Caer en una trampa.
engaño|lágrimas de cocodrilo|Llanto fingido.
error|errarle feo|Equivocarse por mucho.
error|volver a foja cero|Tener que hacer todo de nuevo porque falló.
error|perder el tren|Dejar pasar una oportunidad.
error|le salió el tiro por la culata|El plan le resultó al revés.
dificil|buscar una aguja en un pajar|Tratar de encontrar algo casi imposible.
dificil|sudar la gota gorda|Esforzarse muchísimo.
dificil|quemarse las pestañas|Estudiar hasta muy tarde.
dificil|romperse el lomo|Trabajar duramente.
dificil|remar en dulce de leche|Hacer mucho esfuerzo y avanzar poco.
dificil|remover cielo y tierra|Hacer todo lo posible para lograrlo.
problemas|estar en el horno|Tener un problema muy grave.
problemas|echar leña al fuego|Empeorar una pelea.
problemas|salir de Guatemala y entrar en Guatepeor|Pasar de algo malo a algo peor.
problemas|la gota que rebalsó el vaso|El detalle final que hizo todo insoportable.
problemas|estar en la misma|Compartir la situación complicada de otro.
problemas|meterse en camisa de once varas|Complicarse en algo que no le corresponde.
problemas|hacer una tormenta en un vaso de agua|Exagerar algo mínimo.
sinceridad|poner las cartas sobre la mesa|Mostrar con claridad lo que se quiere.
sinceridad|a calzón quitado|Con total franqueza.
sinceridad|al pan, pan, y al vino, vino|Llamar a las cosas por su nombre.
ayuda|dar una mano|Colaborar con alguien.
ayuda|ser el paño de lágrimas|Escuchar a quien está mal.
ayuda|hacer la gamba|Hacerle un favor a alguien.
ayuda|sacar las papas del fuego|Resolver un lío que tenía otro.
ayuda|cubrirle las espaldas|Defender a alguien.
parecido|ser dos gotas de agua|Verse iguales.
parecido|estar cortados por la misma tijera|Tener el mismo modo de ser.
parecido|ser uña y carne|Ser amigos inseparables.
distinto|ser el día y la noche|No tener nada en común.
distinto|ser harina de otro costal|Ser un asunto que no tiene que ver.
amor|estar hasta las manos|Estar muy enamorado.
amor|ser la media naranja|Ser la pareja ideal.
amor|ser la niña de sus ojos|Ser a quien más quiere.
amor|hacer gancho|Ayudar a que dos personas se pongan de novias.
pelea|llevarse como perro y gato|Discutir todo el tiempo.
pelea|hacer las paces|Terminar una pelea.
pelea|buscarle el pelo al huevo|Querer encontrar un defecto a toda costa.
pelea|sacar los trapitos al sol|Contar en público cosas feas del otro.
extraño|sapo de otro pozo|Alguien que no encaja en el lugar.
extraño|la oveja negra|El que avergüenza a la familia.
extraño|estar de la nuca|Estar un poco loco.
extraño|más perdido que turco en la neblina|Totalmente desorientado.
listo|dar en el clavo|Acertar justo.
listo|atar cabos|Entender algo juntando pistas.
listo|se le prendió la lamparita|De golpe tuvo una idea.
listo|saber al dedillo|Conocer algo con todos los detalles.
listo|cazarla al vuelo|Entender enseguida.
listo|tener calle|Conocer la vida por experiencia propia.
confundido|estar en Babia|No prestar atención.
confundido|no entender ni jota|No comprender absolutamente nada.
confundido|lo tengo en la punta de la lengua|Estoy por acordarme de la palabra.
confundido|quedar en la luna|No enterarse de lo que pasa.
confundido|se me fue de la cabeza|Me lo olvidé.
comida|se me hace agua la boca|Tengo muchas ganas de comerlo.
comida|comer como lima nueva|Tener un apetito enorme.
comida|chuparse los dedos|Encontrar algo riquísimo.
comida|tener más hambre que el Chavo|Estar famélico.
calma|tomarlo con soda|No preocuparse demasiado.
calma|contar hasta diez|Tranquilizarse antes de reaccionar.
calma|consultarlo con la almohada|Esperar a mañana para decidir.
calma|estar panza arriba|No hacer nada y descansar.
calma|bajar un cambio|Tranquilizarse un poco.
decidir|la pelota está en tu cancha|Te toca actuar a vos.
decidir|hacer de tripas corazón|Obligarse a hacer algo desagradable.
decidir|agarrar el toro por las astas|Enfrentar un problema de frente.
decidir|quedar entre la espada y la pared|Tener solo malas opciones.
decidir|lavarse las manos|No hacerse cargo de lo que pase.
decidir|darse vuelta como una media|Cambiar por completo de opinión.
mandar|tener la sartén por el mango|Controlar la situación.
mandar|cortar el bacalao|Ser quien decide.
mandar|estar pintado|No tener ninguna autoridad.
mandar|marcar la cancha|Dejar claro quién pone las reglas.
perder|tirar la toalla|Rendirse.
perder|quedarse con las manos vacías|No conseguir nada.
perder|colgar los botines|Retirarse de una actividad.
perder|irse al tacho|Fracasar por completo.
ganar|robarse la película|Llevarse toda la atención.
ganar|ganar por goleada|Vencer con mucha ventaja.
ganar|pasar el trapo|Demostrar que se es muy superior.
ganar|venderse como pan caliente|Que muchos lo compren enseguida.
silencio|no volaba ni una mosca|Había un silencio total.
silencio|cerrar el pico|Callarse.
gente|no cabía un alfiler|El lugar estaba repleto.
gente|estar como sardinas en lata|Estar muy apretados.
gente|había cuatro gatos|Fue muy poco público.
lluvia|llueve a cántaros|Cae muchísima agua.
lluvia|está para el horno y la cama|Hace un frío bárbaro para salir.
riesgo|jugar con fuego|Hacer algo peligroso.
riesgo|tirarse a la pileta|Animarse a algo sin saber cómo va a salir.
riesgo|caminar por la cornisa|Estar al borde de que todo salga mal.
trabajo|hacer algo a las apuradas|Hacerlo mal por terminar rápido.
trabajo|atarlo con alambre|Arreglar algo de manera precaria.
trabajo|tirarle el fardo a otro|Pasarle una responsabilidad.
trabajo|estar tapado de trabajo|Tener demasiadas tareas.
trabajo|pagar derecho de piso|Pasarla mal por ser el nuevo.
suerte|sacarse la grande|Tener una fortuna enorme.
suerte|cruzar los dedos|Desear que algo salga bien.
suerte|nacer de nuevo|Salvarse por muy poco.
suerte|venir como anillo al dedo|Resultar justo lo que hacía falta.
lejos|donde el diablo perdió el poncho|En un lugar muy apartado.
lejos|a la vuelta de la esquina|Muy cerca.
lejos|quedar a trasmano|Estar fuera del camino habitual.
limite|pasarse de la raya|Hacer más de lo que se tolera.
limite|pararle el carro|Frenar a alguien que se excede.
limite|darle la mano y que se tome el codo|Abusar de la confianza.
viejo|del tiempo de Ñaupa|De una época muy lejana.
viejo|estar hecho un pibe|Parecer mucho más joven.
viejo|tener sus años|No ser nada joven.
orgullo|creerse el ombligo del mundo|Pensar que uno es lo más importante.
orgullo|tirarse flores|Elogiarse a uno mismo.
orgullo|se le subieron los humos|Empezó a creerse superior.`.split("\n"),
};

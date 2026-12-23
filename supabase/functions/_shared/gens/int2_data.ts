// Hand-written banks and story text for the second INT set (gens/int2.ts), 2026-10-25. NOT from
// the prototype; ideas from the IQ Question Lab (several are Heather's). Three tiers (d 1-3,
// 4-7, 8-10); EN and ES (rioplatense, voseo). Every item must have exactly one best answer:
// a human reads new items before they ship (meaning can't be machine-checked).

import type { Lang } from "./registry.ts";
import type { Tiers } from "./lin2_data.ts";

/** feel / change / help: [story ("" = none), question, best answer, wrong x3, why the answer
 *  is best (shown after a practice answer; owner, 2026-10-25)] */
export type Story4 = [string, string, string, string[], string];

export const FEEL: { en: Tiers<Story4>; es: Tiers<Story4> } = {
  en: [
    [
      ["Sam trained for months for a marathon. The day before the race, it is cancelled for good.", "How does Sam most likely feel?", "Disappointed", ["Guilty", "Embarrassed", "Jealous"], "Months of training lead to a race that will never happen: losing something you worked for brings disappointment. Nobody did anything wrong (no guilt), nothing embarrassing happened and nobody got what Sam wanted (no jealousy)."],
      ["Mia's lost dog is found and brought home safe after three days.", "How does Mia most likely feel?", "Relieved", ["Bored", "Ashamed", "Jealous"], "Three days of worry end well. When a fear is lifted, the feeling is relief."],
      ["Leo opens a present and finds the bike he had wanted all year.", "How does Leo most likely feel?", "Delighted", ["Lonely", "Guilty", "Afraid"], "He got exactly what he had wished for all year, which brings delight."],
      ["Ana hears a loud crash downstairs in the middle of the night. She is home alone.", "How does Ana most likely feel?", "Frightened", ["Proud", "Bored", "Grateful"], "A loud crash at night while she is alone suggests danger, and danger brings fear."],
      ["Tom's best friend moves to another country, and Tom won't see his friend for years.", "How does Tom most likely feel?", "Sad", ["Proud", "Embarrassed", "Amused"], "Not seeing his best friend for years is a loss, and a loss brings sadness."],
      ["Rosa's team was losing until she scored twice in the last minute and won the match.", "How does Rosa most likely feel?", "Thrilled", ["Ashamed", "Lonely", "Jealous"], "She turned a defeat into a win at the last moment, which brings great joy."],
      ["Hugo has been in the waiting room for two hours, with nothing to read and nobody to talk to.", "How does Hugo most likely feel?", "Bored", ["Proud", "Guilty", "Delighted"], "A long wait with nothing to do brings boredom."],
      ["A stranger returns Vera's lost wallet with all the money still in it.", "How does Vera most likely feel?", "Grateful", ["Jealous", "Guilty", "Bored"], "Someone she doesn't know did her a big favour, and that brings gratitude."],
    ],
    [
      ["In front of the whole class, Nora trips and drops her lunch tray.", "How does Nora most likely feel?", "Embarrassed", ["Guilty", "Jealous", "Grateful"], "A clumsy moment in front of everyone, with no harm done to anyone, brings embarrassment. Guilt would need her to have wronged someone."],
      ["Raúl broke his sister's phone by accident and let her think the dog did it.", "How does Raúl most likely feel?", "Guilty", ["Proud", "Relieved", "Jealous"], "He broke something and let someone else take the blame. Knowing you did something wrong brings guilt."],
      ["Eva's friend gets the part in the play that Eva wanted, and everyone is congratulating her friend.", "How does Eva most likely feel?", "Jealous", ["Guilty", "Relieved", "Ashamed"], "Someone else got the part Eva wanted, and is being praised for it: that is jealousy."],
      ["After weeks of worrying, Ben learns that the lump the doctor found is harmless.", "How does Ben most likely feel?", "Relieved", ["Proud", "Jealous", "Guilty"], "A long worry turns out to be unfounded, so the feeling is relief."],
      ["Lucía has her first job interview tomorrow and keeps checking her notes.", "How does Lucía most likely feel?", "Nervous", ["Guilty", "Jealous", "Bored"], "Something important is happening for the first time tomorrow, and she keeps checking her notes: she is nervous."],
      ["Bruno waves at someone in the street, then sees it is a stranger who is staring at him.", "How does Bruno most likely feel?", "Embarrassed", ["Jealous", "Proud", "Grateful"], "He made a small mistake in front of someone else, with no harm done: that is embarrassment."],
      ["Alma promised to visit her grandfather on his birthday and forgot. He waited for her all afternoon.", "How does Alma most likely feel?", "Guilty", ["Jealous", "Proud", "Bored"], "She broke a promise and it hurt someone she loves, which brings guilt."],
      ["Ivo practised a song for weeks. At the concert the audience stands up and claps for him.", "How does Ivo most likely feel?", "Proud", ["Guilty", "Jealous", "Bored"], "His effort paid off and everyone recognises it, which brings pride."],
    ],
    [
      ["Clara is moving abroad for her dream job. At the airport she hugs her family goodbye.", "How does Clara most likely feel?", "Excited and sad at the same time", ["Only excited about her new job", "Only sad about leaving her family", "Angry with her family for not coming with her"], "The dream job is exciting, but leaving her family is sad. Big changes often bring both feelings at once."],
      ["Diego's team wins the final, but Diego spent the whole match on the bench.", "How does Diego most likely feel?", "Happy for the team, but left out", ["Only happy, because his team won the final", "Guilty about winning without playing", "Angry with the other team for losing"], "His team won, which is good news, but he didn't get to play. He can be glad and feel left out at the same time."],
      ["Iris lent money to a friend who never paid it back. Now the friend posts photos from an expensive holiday.", "How does Iris most likely feel?", "Resentful", ["Grateful", "Guilty", "Proud of her friend"], "The friend has money for luxuries but never paid her back. Feeling treated unfairly by someone, and holding on to it, is resentment."],
      ["Pablo beats his older brother at chess for the first time ever. His brother looks upset.", "How does Pablo most likely feel?", "Proud, but a little sorry for his brother", ["Only guilty for upsetting his big brother", "Bored, because chess is only a game", "Ashamed of having won against his brother"], "Beating his big brother for the first time makes him proud, and seeing his brother upset makes him feel a little sorry."],
      ["Marta's grandmother was very ill and in pain for a long time. Yesterday she died.", "How does Marta most likely feel?", "Sad, with some relief that the pain is over", ["Only relieved that it's all over now", "Guilty for not visiting her grandmother more", "Indifferent, because she knew it would happen"], "Losing her grandmother is sad, but her long suffering has ended, so relief is mixed in. Feeling both is normal, not a reason for guilt."],
      ["Nadia's youngest son leaves home to study. She helps him pack and waves until the bus is out of sight.", "How does Nadia most likely feel?", "Proud of him, but already missing him", ["Only relieved to have a quieter house from now on", "Angry with him for going away to study", "Jealous of the new friends that he is going to make"], "She supports him, so there is pride, and she keeps waving, so it is hard to let go. Both feelings go together."],
      ["Owen finally gets the promotion. That evening he learns that his best friend, who also applied, cried when he heard.", "How does Owen most likely feel?", "Happy, but uneasy about his friend", ["Only happy, because he got what he had wanted", "Jealous of the friend who didn't get the job", "Afraid that he is going to lose the promotion"], "He got what he wanted, but it hurt someone he cares about, so the joy is mixed with unease."],
      ["For years Teo told everyone he would write a book. Today he found the first page, dated ten years ago, and nothing else.", "How does Teo most likely feel?", "Regretful", ["Jealous", "Relieved", "Grateful"], "He sees how much time went by without doing what he wanted. That is regret."],
    ],
  ],
  es: [
    [
      ["Sam entrenó meses para una maratón. El día antes, la cancelan para siempre.", "¿Cómo se siente Sam, lo más probable?", "Desilusionado", ["Culpable", "Avergonzado", "Celoso"], "Meses de entrenamiento para una carrera que nunca se va a correr: perder algo por lo que trabajaste da desilusión. Nadie hizo nada malo (no hay culpa), no pasó nada vergonzoso y nadie consiguió lo que Sam quería (no hay celos)."],
      ["Después de tres días, encuentran al perro perdido de Mía y lo traen sano a casa.", "¿Cómo se siente Mía, lo más probable?", "Aliviada", ["Aburrida", "Avergonzada", "Celosa"], "Tres días de preocupación terminan bien. Cuando un miedo desaparece, lo que se siente es alivio."],
      ["Leo abre un regalo y es la bici que quería desde hacía un año.", "¿Cómo se siente Leo, lo más probable?", "Encantado", ["Solo", "Culpable", "Asustado"], "Recibió justo lo que deseaba desde hacía un año, y eso da alegría: está encantado."],
      ["Ana escucha un golpe fuerte abajo en medio de la noche. Está sola en casa.", "¿Cómo se siente Ana, lo más probable?", "Asustada", ["Orgullosa", "Aburrida", "Agradecida"], "Un golpe fuerte de noche, estando sola, hace pensar en un peligro, y el peligro da miedo."],
      ["El mejor amigo de Tomás se muda a otro país, y no se van a ver en años.", "¿Cómo se siente Tomás, lo más probable?", "Triste", ["Orgulloso", "Avergonzado", "Divertido"], "No ver a su mejor amigo durante años es una pérdida, y las pérdidas dan tristeza."],
      ["El equipo de Rosa iba perdiendo hasta que ella metió dos goles en el último minuto y ganaron.", "¿Cómo se siente Rosa, lo más probable?", "Eufórica", ["Avergonzada", "Sola", "Celosa"], "Dio vuelta una derrota en el último momento, y eso da una alegría enorme."],
      ["Hugo está en la sala de espera hace dos horas, sin nada para leer y sin nadie con quien hablar.", "¿Cómo se siente Hugo, lo más probable?", "Aburrido", ["Orgulloso", "Culpable", "Encantado"], "Una espera larga sin nada para hacer da aburrimiento."],
      ["Un desconocido le devuelve a Vera la billetera perdida con toda la plata adentro.", "¿Cómo se siente Vera, lo más probable?", "Agradecida", ["Celosa", "Culpable", "Aburrida"], "Alguien que no conoce le hizo un gran favor, y eso da gratitud."],
    ],
    [
      ["Delante de toda la clase, Nora se tropieza y se le cae la bandeja del almuerzo.", "¿Cómo se siente Nora, lo más probable?", "Avergonzada", ["Culpable", "Celosa", "Agradecida"], "Un momento torpe delante de todos, sin dañar a nadie, da vergüenza. Para sentir culpa tendría que haberle hecho algo malo a alguien."],
      ["Raúl rompió sin querer el celular de su hermana y la dejó creer que había sido el perro.", "¿Cómo se siente Raúl, lo más probable?", "Culpable", ["Orgulloso", "Aliviado", "Celoso"], "Rompió algo y dejó que culparan a otro. Saber que hiciste algo mal da culpa."],
      ["Una amiga de Eva consigue el papel de la obra que Eva quería, y todos la felicitan.", "¿Cómo se siente Eva, lo más probable?", "Celosa", ["Culpable", "Aliviada", "Avergonzada"], "Otra persona consiguió el papel que Eva quería y encima la felicitan: eso son celos."],
      ["Después de semanas de preocupación, Beto se entera de que el bulto que le encontró el médico no es nada grave.", "¿Cómo se siente Beto, lo más probable?", "Aliviado", ["Orgulloso", "Celoso", "Culpable"], "Una preocupación larga resulta no tener motivo, así que lo que siente es alivio."],
      ["Lucía tiene mañana su primera entrevista de trabajo y repasa sus notas una y otra vez.", "¿Cómo se siente Lucía, lo más probable?", "Nerviosa", ["Culpable", "Celosa", "Aburrida"], "Mañana le pasa algo importante por primera vez y repasa sus notas una y otra vez: está nerviosa."],
      ["Bruno saluda a alguien en la calle y después ve que es un desconocido que lo mira fijo.", "¿Cómo se siente Bruno, lo más probable?", "Avergonzado", ["Celoso", "Orgulloso", "Agradecido"], "Cometió un error chiquito delante de otra persona, sin hacerle mal a nadie: eso es vergüenza."],
      ["Alma prometió visitar a su abuelo en su cumpleaños y se olvidó. Él la esperó toda la tarde.", "¿Cómo se siente Alma, lo más probable?", "Culpable", ["Celosa", "Orgullosa", "Aburrida"], "No cumplió una promesa y eso lastimó a alguien que quiere: siente culpa."],
      ["Ivo practicó una canción durante semanas. En el concierto, el público se para y lo aplaude.", "¿Cómo se siente Ivo, lo más probable?", "Orgulloso", ["Culpable", "Celoso", "Aburrido"], "El esfuerzo dio resultado y todos lo reconocen, y eso da orgullo."],
    ],
    [
      ["Clara se va a vivir afuera por el trabajo de sus sueños. En el aeropuerto abraza a su familia para despedirse.", "¿Cómo se siente Clara, lo más probable?", "Entusiasmada y triste a la vez", ["Solo entusiasmada por el trabajo nuevo", "Solo triste por dejar a su familia", "Enojada con su familia por no acompañarla"], "El trabajo soñado entusiasma, pero dejar a la familia entristece. Los grandes cambios suelen traer los dos sentimientos a la vez."],
      ["El equipo de Diego gana la final, pero Diego pasó todo el partido en el banco.", "¿Cómo se siente Diego, lo más probable?", "Contento por el equipo, pero dejado de lado", ["Solo contento, porque su equipo ganó la final", "Culpable por haber ganado sin jugar", "Enojado con el otro equipo por perder"], "Su equipo ganó, que es una buena noticia, pero él no jugó. Puede estar contento y sentirse dejado de lado al mismo tiempo."],
      ["Iris le prestó plata a una amiga que nunca se la devolvió. Ahora la amiga sube fotos de unas vacaciones carísimas.", "¿Cómo se siente Iris, lo más probable?", "Resentida", ["Agradecida", "Culpable", "Orgullosa de su amiga"], "La amiga tiene plata para lujos pero nunca le devolvió lo que le debe. Sentir que alguien te trató injustamente, y no soltarlo, es resentimiento."],
      ["Pablo le gana al ajedrez a su hermano mayor por primera vez en la vida. El hermano parece dolido.", "¿Cómo se siente Pablo, lo más probable?", "Orgulloso, pero un poco mal por su hermano", ["Solo culpable por haber hecho sentir mal a su hermano", "Aburrido, porque el ajedrez es solo un juego", "Avergonzado de haberle ganado"], "Ganarle por primera vez a su hermano mayor lo enorgullece, y ver a su hermano dolido lo hace sentir un poco mal."],
      ["La abuela de Marta estuvo muy enferma y con dolores mucho tiempo. Ayer murió.", "¿Cómo se siente Marta, lo más probable?", "Triste, con algo de alivio porque terminó el dolor", ["Solo aliviada de que todo haya terminado", "Culpable por no haber visitado más a su abuela", "Indiferente, porque ya sabía desde hace tiempo que iba a pasar"], "Perder a su abuela es triste, pero su largo sufrimiento terminó, así que también hay alivio. Sentir las dos cosas es normal, no es motivo de culpa."],
      ["El hijo menor de Nadia se va a estudiar afuera. Ella lo ayuda con la valija y lo saluda hasta que el micro se pierde de vista.", "¿Cómo se siente Nadia, lo más probable?", "Orgullosa de él, pero ya extrañándolo", ["Solo aliviada de tener por fin la casa más tranquila", "Enojada con él porque se va a estudiar afuera", "Celosa de los amigos nuevos que él va a hacer"], "Lo apoya, así que hay orgullo, y lo saluda hasta el final, así que le cuesta soltarlo. Los dos sentimientos van juntos."],
      ["A Owen por fin le dan el ascenso. Esa noche se entera de que su mejor amigo, que también se había postulado, lloró con la noticia.", "¿Cómo se siente Owen, lo más probable?", "Contento, pero incómodo por su amigo", ["Solo contento, porque consiguió lo que él quería", "Celoso del amigo que no consiguió el puesto", "Con miedo de perder el ascenso que le dieron"], "Consiguió lo que quería, pero eso lastimó a alguien que le importa: la alegría se mezcla con incomodidad."],
      ["Durante años Teo les dijo a todos que iba a escribir un libro. Hoy encontró la primera página, de hace diez años, y nada más.", "¿Cómo se siente Teo, lo más probable?", "Arrepentido", ["Celoso", "Aliviado", "Agradecido"], "Ve cuánto tiempo pasó sin hacer lo que quería. Eso es arrepentimiento."],
    ],
  ],
};

export const CHANGE: { en: Tiers<Story4>; es: Tiers<Story4> } = {
  en: [
    [
      ["", "Annoyance that keeps building, with no way to let it out, most often turns into…", "Rage", ["Boredom", "Pride", "Relief"], "Annoyance is a mild kind of anger. If it keeps building with no way out, it grows into rage."],
      ["", "Worry that keeps growing usually becomes…", "Panic", ["Joy", "Pride", "Boredom"], "Worry is a kind of fear. Fear at its most intense is panic."],
      ["", "When something you feared doesn't happen after all, you usually feel…", "Relief", ["Guilt", "Jealousy", "Shame"], "Relief is what you feel when something you feared doesn't happen."],
      ["", "Contentment that grows stronger can become…", "Joy", ["Anger", "Fear", "Guilt"], "Joy is the same pleasant feeling as contentment, only stronger."],
      ["", "Sadness that lasts a long time and won't lift can turn into…", "Despair", ["Pride", "Surprise", "Excitement"], "Sadness that lasts and won't lift takes away hope, and that turns into despair."],
      ["", "A mild dislike that keeps growing can turn into…", "Hatred", ["Pride", "Relief", "Surprise"], "Hatred is a very strong form of dislike."],
      ["", "Interest that grows until you can think of nothing else becomes…", "Obsession", ["Relief", "Shame", "Boredom"], "An obsession is an interest so strong that it fills your mind."],
      ["", "When something you hoped for doesn't happen, you usually feel…", "Disappointment", ["Pride", "Gratitude", "Relief"], "Disappointment is what you feel when a hope isn't met."],
    ],
    [
      ["Someone feels relieved when a problem is solved, then learns it was solved by a friend they had blamed for it.", "What feeling most likely comes next?", "Guilt", ["Pride", "Jealousy", "Boredom"], "They had blamed the very friend who solved the problem. Realising you treated someone unfairly brings guilt."],
      ["Someone is excited about a party, then hears that nobody else is going.", "What feeling most likely comes next?", "Disappointment", ["Relief", "Pride", "Guilt"], "Something they looked forward to falls through, which brings disappointment."],
      ["Someone is afraid of failing an exam, studies hard and passes with top marks.", "What feeling most likely comes next?", "Pride", ["Shame", "Jealousy", "Guilt"], "They worked hard and it paid off. Success after effort brings pride."],
      ["Someone is pleased with a gift, then finds out the giver forgot their birthday and grabbed it at the last minute.", "What feeling most likely comes next?", "Disappointment", ["Pride", "Relief", "Fear"], "The gift seemed thoughtful but was a last-minute afterthought. Learning you mattered less than you thought brings disappointment."],
      ["Someone is surprised by a knock at the door late at night, then sees a stranger outside acting oddly.", "What feeling most likely comes next?", "Fear", ["Joy", "Pride", "Boredom"], "The surprise turns into fear once the surprise looks like possible danger."],
      ["Someone is proud of a joke they told, then notices that it made a friend cry.", "What feeling most likely comes next?", "Guilt", ["Jealousy", "Boredom", "Relief"], "They see that they hurt a friend, even without meaning to. That brings guilt."],
      ["Someone is calm on a flight, then the plane suddenly drops and the lights go out.", "What feeling most likely comes next?", "Fear", ["Pride", "Guilt", "Boredom"], "A sudden sign of danger turns calm into fear."],
      ["Someone is bored at a dull party, then their favourite singer walks in.", "What feeling most likely comes next?", "Excitement", ["Shame", "Guilt", "Sadness"], "Something surprising that they love happens, so boredom turns into excitement."],
    ],
    [
      ["Someone is jealous of a friend's success, then sees how hard the friend worked for it.", "What feeling most likely replaces the jealousy?", "Admiration", ["Contempt", "Fear", "Disgust"], "Seeing the hard work behind the success shows it was earned, so jealousy gives way to admiration."],
      ["Someone is angry with a coworker for a mistake, then finds out the coworker was covering for them.", "What feeling most likely replaces the anger?", "Gratitude mixed with guilt", ["Pride in having spotted the mistake", "Contempt for the coworker", "Boredom with the whole thing"], "The coworker was protecting them: grateful for the help, and guilty for having been angry with them."],
      ["Someone keeps putting off a task out of fear, and the deadline passes.", "What feeling most likely comes next?", "Regret", ["Pride", "Joy", "Hope"], "The chance was lost because of their own choice to put it off. That is regret."],
      ["Someone is hopeful about a medical test, the result is bad, and later they learn the lab mixed up the results.", "What is the last feeling most likely to be?", "Relief", ["Despair", "Shame", "Jealousy"], "Hope, then bad news, then learning the bad news was a mistake: the last feeling is relief."],
      ["Someone feels lonely in a new city, then the neighbours start inviting them over every week.", "Over time, the loneliness most likely turns into…", "Belonging", ["Jealousy", "Guilt", "Panic"], "Being welcomed again and again by the people around them replaces loneliness with a sense of belonging."],
      ["Someone is furious that a friend didn't come to their party, then learns that the friend was in hospital.", "What feeling most likely replaces the anger?", "Concern for the friend", ["Pride in their own party", "Boredom with the friend", "Contempt for the friend"], "The reason for the anger disappears, and what matters now is how the friend is."],
      ["Someone enjoys being praised for a report, although a colleague did most of the work. Then the colleague walks in.", "What feeling most likely comes next?", "Shame", ["Gratitude", "Boredom", "Relief"], "The colleague knows the praise isn't deserved, so the pleasure turns into shame."],
      ["Someone is nervous for weeks about telling their family a secret. When they do, everyone hugs them.", "What feeling most likely comes next?", "Relief", ["Envy", "Contempt", "Boredom"], "What they feared didn't happen and the weight is gone. That is relief."],
    ],
  ],
  es: [
    [
      ["", "Una molestia que va creciendo, sin poder descargarla, casi siempre se convierte en…", "Furia", ["Aburrimiento", "Orgullo", "Alivio"], "La molestia es un enojo leve. Si sigue creciendo y no tiene por dónde salir, se convierte en furia."],
      ["", "Una preocupación que no para de crecer suele convertirse en…", "Pánico", ["Alegría", "Orgullo", "Aburrimiento"], "La preocupación es una forma de miedo. El miedo en su punto más fuerte es pánico."],
      ["", "Cuando algo que temías al final no pasa, lo normal es sentir…", "Alivio", ["Culpa", "Celos", "Vergüenza"], "El alivio es lo que se siente cuando algo que temías no pasa."],
      ["", "Una satisfacción que se vuelve más fuerte puede convertirse en…", "Alegría", ["Enojo", "Miedo", "Culpa"], "La alegría es el mismo sentimiento agradable que la satisfacción, pero más fuerte."],
      ["", "Una tristeza que dura mucho y no se va puede convertirse en…", "Desesperanza", ["Orgullo", "Sorpresa", "Entusiasmo"], "Una tristeza que dura y no se va quita la esperanza, y eso se convierte en desesperanza."],
      ["", "Un desagrado leve que sigue creciendo puede convertirse en…", "Odio", ["Orgullo", "Alivio", "Sorpresa"], "El odio es una forma muy fuerte de desagrado."],
      ["", "Un interés que crece hasta que no podés pensar en otra cosa se vuelve…", "Obsesión", ["Alivio", "Vergüenza", "Aburrimiento"], "Una obsesión es un interés tan fuerte que te ocupa toda la cabeza."],
      ["", "Cuando algo que esperabas con ganas no pasa, en general sentís…", "Desilusión", ["Orgullo", "Gratitud", "Alivio"], "La desilusión es lo que se siente cuando no se cumple algo que esperabas."],
    ],
    [
      ["Alguien siente alivio cuando se resuelve un problema, y después se entera de que lo resolvió un amigo al que había culpado.", "¿Qué siente después, lo más probable?", "Culpa", ["Orgullo", "Celos", "Aburrimiento"], "Había culpado justo al amigo que resolvió el problema. Darte cuenta de que fuiste injusto con alguien da culpa."],
      ["Alguien está entusiasmado con una fiesta, y después se entera de que no va nadie más.", "¿Qué siente después, lo más probable?", "Desilusión", ["Alivio", "Orgullo", "Culpa"], "Algo que esperaba con ganas se cae, y eso da desilusión."],
      ["Alguien tiene miedo de desaprobar un examen, estudia mucho y aprueba con la nota más alta.", "¿Qué siente después, lo más probable?", "Orgullo", ["Vergüenza", "Celos", "Culpa"], "Se esforzó y le salió bien. El éxito después del esfuerzo da orgullo."],
      ["A alguien le gusta un regalo, y después descubre que quien se lo dio se olvidó de su cumpleaños y lo compró a último momento.", "¿Qué siente después, lo más probable?", "Desilusión", ["Orgullo", "Alivio", "Miedo"], "El regalo parecía pensado, pero fue una compra de último momento. Descubrir que le importabas menos de lo que creías da desilusión."],
      ["Alguien se sorprende porque tocan la puerta tarde a la noche, y después ve afuera a un desconocido que actúa raro.", "¿Qué siente después, lo más probable?", "Miedo", ["Alegría", "Orgullo", "Aburrimiento"], "La sorpresa se convierte en miedo cuando lo que sorprende parece un posible peligro."],
      ["Alguien está orgulloso de un chiste que contó, y después nota que hizo llorar a un amigo.", "¿Qué emoción viene después, lo más probable?", "Culpa", ["Celos", "Aburrimiento", "Alivio"], "Ve que lastimó a un amigo, aunque haya sido sin querer. Eso da culpa."],
      ["Alguien viaja tranquilo en avión, y de golpe el avión cae unos metros y se apagan las luces.", "¿Qué emoción viene después, lo más probable?", "Miedo", ["Orgullo", "Culpa", "Aburrimiento"], "Una señal repentina de peligro convierte la calma en miedo."],
      ["Alguien está aburrido en una fiesta, y de pronto entra su cantante favorito.", "¿Qué emoción viene después, lo más probable?", "Entusiasmo", ["Vergüenza", "Culpa", "Tristeza"], "Pasa algo inesperado que le encanta, así que el aburrimiento se vuelve entusiasmo."],
    ],
    [
      ["Alguien siente celos del éxito de un amigo, y después ve lo mucho que su amigo trabajó para lograrlo.", "¿Qué reemplaza a los celos, lo más probable?", "Admiración", ["Desprecio", "Miedo", "Asco"], "Ver el esfuerzo detrás del éxito muestra que se lo ganó, así que los celos dejan paso a la admiración."],
      ["Alguien está enojado con un compañero de trabajo por un error, y después descubre que el compañero lo estaba cubriendo.", "¿Qué reemplaza al enojo, lo más probable?", "Agradecimiento mezclado con culpa", ["Orgullo por haber notado el error", "Desprecio por su compañero", "Aburrimiento con todo el asunto"], "El compañero lo estaba protegiendo: agradecido por la ayuda y culpable por haberse enojado con él."],
      ["Alguien posterga una tarea por miedo una y otra vez, y se pasa la fecha de entrega.", "¿Qué siente después, lo más probable?", "Arrepentimiento", ["Orgullo", "Alegría", "Esperanza"], "La oportunidad se perdió por su propia decisión de postergar. Eso es arrepentimiento."],
      ["Alguien espera con esperanza un estudio médico, el resultado es malo, y después se entera de que el laboratorio confundió los resultados.", "¿Cuál es el último sentimiento, lo más probable?", "Alivio", ["Desesperanza", "Vergüenza", "Celos"], "Esperanza, después una mala noticia, después saber que la mala noticia era un error: el último sentimiento es alivio."],
      ["Alguien se siente solo en una ciudad nueva, y después los vecinos empiezan a invitarlo todas las semanas.", "Con el tiempo, la soledad se convierte en…", "Pertenencia", ["Celos", "Culpa", "Pánico"], "Que la gente de alrededor lo reciba una y otra vez reemplaza la soledad por la sensación de pertenecer."],
      ["Alguien está furioso porque un amigo no fue a su fiesta, y después se entera de que el amigo estaba internado.", "¿Qué emoción reemplaza al enojo, lo más probable?", "Preocupación por el amigo", ["Orgullo por su propia fiesta", "Aburrimiento con el amigo", "Desprecio por el amigo"], "El motivo del enojo desaparece, y lo que importa ahora es cómo está el amigo."],
      ["Alguien disfruta de que lo feliciten por un informe, aunque casi todo lo hizo un compañero. En ese momento entra el compañero.", "¿Qué emoción viene después, lo más probable?", "Vergüenza", ["Gratitud", "Aburrimiento", "Alivio"], "El compañero sabe que el elogio no es merecido, así que el gusto se vuelve vergüenza."],
      ["Alguien pasa semanas nervioso por contarle un secreto a su familia. Cuando lo hace, todos lo abrazan.", "¿Qué emoción viene después, lo más probable?", "Alivio", ["Envidia", "Desprecio", "Aburrimiento"], "Lo que temía no pasó y se sacó un peso de encima. Eso es alivio."],
    ],
  ],
};

export const HELP: { en: Tiers<Story4>; es: Tiers<Story4> } = {
  en: [
    [
      ["Your friend is very nervous about a job interview tomorrow.", "What will most likely help them?", "Practise likely questions with them", ["Tell them the job doesn't matter", "Change the subject so they stop thinking about it", "Tell them how tough the interviewers are"], "Practising gives them a plan and confidence for what will really happen. Saying the job doesn't matter brushes off their feelings, and scary stories about the interviewers make the nerves worse."],
      ["A classmate is crying because their pet died.", "What would help most?", "Listen and let them talk about their pet", ["Tell them it was only an animal", "Tell a funny joke to take their mind off it", "Ignore it so they aren't embarrassed"], "Grief needs to be heard, so listening helps them share it. Calling it \"only an animal\", joking or ignoring it all brush off the loss."],
      ["Your little brother is scared of the dark at bedtime.", "What would help most?", "Leave a small night light on", ["Tell him some scary stories", "Laugh at him for being scared", "Turn off every light in the house"], "A night light takes away what he is scared of without making fun of him. Scary stories, laughing or more darkness make it worse."],
      ["A new student sits alone at lunch on the first day.", "What would help most?", "Invite them to sit with you", ["Stare at them from across the room", "Wait until they ask to join you", "Tell the others to leave them alone"], "An invitation solves the problem at once: they are no longer alone. Waiting leaves the hard first step to the person who already feels left out."],
      ["Your friend is upset after losing a game because the referee made a bad call.", "What would help most?", "Let them cool down and agree it was unfair", ["Tell them the loss was really their own fault", "Make them play another game right away", "Laugh about the bad call with the others"], "Feelings run high right after a loss. Time to cool down, plus agreeing it was unfair, shows you are on their side. Blame, pushing them to play or laughing adds to the hurt."],
      ["Your friend has forgotten their lunch and is hungry.", "What would help most?", "Share some of yours with them", ["Eat your lunch in front of them", "Tell them to remember it next time", "Tell them that they eat too much anyway"], "Sharing solves the problem right now. A reminder for next time doesn't take the hunger away."],
      ["An old man at the bus stop can't read the small timetable.", "What would help most?", "Read the times out loud for him", ["Tell him that he needs new glasses", "Point at the timetable and walk away", "Say the buses are always late here"], "Reading it gives him exactly what he needs, without making him feel bad."],
      ["Your little sister falls off her bike and scrapes her knee.", "What would help most?", "Clean the scrape and comfort her", ["Tell her that big girls never cry", "Take the bike away from her for good", "Laugh, so that she sees it was nothing"], "The knee needs care and she needs comfort. Mocking her or taking the bike away gives her neither."],
    ],
    [
      ["You feel your anger rising during an argument with a friend.", "What is the most helpful thing to do?", "Take a short break and calm down before answering", ["Shout so they finally understand how you feel", "Say the most hurtful thing you can think of", "Pretend to agree with them and stay angry inside"], "A short pause lets the anger drop so you can answer clearly. Shouting or saying something hurtful makes the fight bigger; pretending to agree only hides the anger."],
      ["You are anxious about giving a talk to your class.", "What will most likely help?", "Practise it out loud a few times beforehand", ["Skip the talk without telling the teacher or anyone", "Stay up all night worrying about what could go wrong", "Drink lots of coffee right before you start"], "Saying the talk out loud makes it familiar, and that lowers anxiety. Skipping it, worrying all night or lots of coffee make the anxiety worse."],
      ["Two friends in your group are arguing, and the others are taking sides.", "What would help most?", "Let each friend explain calmly while the others listen", ["Tell everyone in the group to pick a side and stick to it", "Post about the argument online so everyone can see it", "Leave the group without a word and find new friends"], "When each person is heard calmly, the conflict cools down. Taking sides, posting about it or walking out makes it bigger."],
      ["Your friend has just failed an exam and says, \"I'm so stupid.\"", "What would help most?", "Remind them one exam doesn't define them, and offer to study together", ["Agree that the exam was really easy and they should have passed it", "Tell them about your own better grade so they know it was possible", "Say nothing and change the subject"], "It answers the hurtful thought (\"I'm so stupid\") and offers real help. Saying the exam was easy or mentioning your better grade makes them feel worse."],
      ["You feel lonely after moving to a new city.", "What will most likely help?", "Join a club or class about something you enjoy", ["Stay inside at home until the feeling passes on its own", "Tell yourself that nobody in the new city likes you", "Stop calling your old friends so you can move on"], "A club or class puts you with people who like the same thing, which is how new friendships start. Staying in or dropping old friends deepens the loneliness."],
      ["A friend shows you a drawing they are proud of, but you see a mistake. They haven't asked for advice.", "What would help most?", "Tell them what you like, and offer ideas only if they want them", ["List every mistake you can find so that they can improve", "Tell them that you could draw it better than that yourself", "Say nothing at all and quickly start talking about something else"], "They want to share something they are proud of. Offering ideas keeps the help open without spoiling the moment."],
      ["You said something unkind to a friend while you were tired.", "What is the best thing to do?", "Say sorry and explain, without making excuses", ["Wait until your friend forgets all about it", "Tell them that they are far too sensitive", "Buy them a present and never mention it"], "A plain apology shows that you know you hurt them. Waiting or blaming them leaves the hurt there."],
      ["A new colleague keeps asking you the same question about the computer system.", "What would help most?", "Write the steps down with them once", ["Answer it a little more slowly every time", "Tell them they should know it by now", "Send them to ask somebody else instead"], "Written steps let them solve it on their own next time. The other options leave them just as stuck."],
    ],
    [
      ["Your friend is grieving and keeps saying they don't want advice.", "What would help most?", "Stay with them and listen without trying to fix anything", ["Give them a list of things that will make them feel better", "Tell them that everything in life happens for a reason", "Keep them busy every day so they don't think about it"], "They said they don't want advice, so respect that: being there and listening is the support. Lists of tips, \"everything happens for a reason\" and keeping them busy ignore what they asked for."],
      ["A coworker is stressed because they have too much work, but won't ask for help.", "What would help most?", "Offer to take one specific task off their hands", ["Tell them to relax and stop worrying about the work", "Tell the boss quietly that they are struggling", "Say \"let me know if you need anything\" and wait"], "Someone who won't ask for help rarely takes up a vague offer; taking one clear task really lightens the load. \"Relax\" doesn't help, and telling the boss goes behind their back."],
      ["Your sister is nervous about a test and asks you to quiz her, but you're very tired.", "What is the best choice?", "Quiz her for a while and tell her when you need to stop", ["Refuse, and tell her she will be fine without your help", "Quiz her for hours without a break, however tired you are", "Do her homework for her instead so she can rest"], "It helps your sister and is honest about your limits. Refusing leaves her alone with the nerves, hours without a break wear you out, and doing her homework doesn't help her learn."],
      ["A friend tells you a worrying secret: they have stopped eating properly.", "What would help most?", "Tell them you care and encourage them to talk to a doctor or an adult they trust", ["Keep it a secret no matter what happens, because they trusted you and asked you to", "Tell everyone at school so that they can all keep an eye on them", "Tell them to just eat more and stop worrying everyone"], "Not eating properly can be a real health risk, so it is too serious to keep secret, but telling everyone would betray them. Caring, and getting a doctor or trusted adult involved, is both safe and kind."],
      ["Your teammate made the mistake that lost the match and is very upset.", "What would help most?", "Remind them of the good things they did, and that the team lost together", ["Tell them it wasn't a big deal at all and that nobody even noticed it", "Point out exactly what they did wrong, right away, so they can learn from it", "Avoid them for a while so they aren't embarrassed"], "It eases the blame: they also did good things, and a team wins and loses together. Saying it was nothing ignores their feelings, and listing their mistakes right away piles on."],
      ["A friend tells you about a problem at work and says, \"I just need to get this off my chest.\"", "What would help most?", "Listen, and ask how it made them feel", ["Give them a plan to solve it step by step", "Tell them about a worse problem that you had", "Tell them that work is only work, after all"], "They said they need to let it out, not to fix it. Listening gives them exactly that."],
      ["Your friend wants to quit music after one bad concert. You know they love playing.", "What would help most?", "Suggest waiting a while before they decide", ["Tell them that quitting is what weak people do", "Agree at once, so that they feel you support them", "Sign them up for another concert as a surprise"], "The bad night is still fresh. Some time lets them choose calmly, without pushing them either way."],
      ["Two of your friends have fallen out, and each of them asks you to say who is right.", "What is the best thing to do?", "Tell both that you care about them, and encourage them to talk", ["Tell each of them in secret that they are the one who is right", "Stop seeing both of them until they have made up again", "Choose the friend you have known longer and defend that one"], "It keeps you honest with both and points them to the only thing that can solve it: talking to each other."],
    ],
  ],
  es: [
    [
      ["Tu amigo está muy nervioso por una entrevista de trabajo mañana.", "¿Qué lo va a ayudar más, lo más probable?", "Practicar con él las preguntas que le pueden hacer", ["Decirle que en realidad el trabajo no importa tanto", "Cambiar de tema para que no piense en la entrevista", "Contarle lo duros que suelen ser los entrevistadores"], "Practicar le da un plan y confianza para lo que va a pasar de verdad. Decirle que el trabajo no importa le resta importancia a lo que siente, y hablar de entrevistadores duros aumenta los nervios."],
      ["Un compañero llora porque se murió su mascota.", "¿Qué ayudaría más?", "Escucharlo y dejar que hable de su mascota", ["Decirle que, al fin y al cabo, era solo un animal", "Contar un chiste para que se le pase un poco", "Ignorarlo para que no le dé vergüenza llorar"], "El duelo necesita ser escuchado, así que escuchar lo ayuda a compartirlo. Decir que era \"solo un animal\", hacer chistes o ignorarlo le restan importancia a la pérdida."],
      ["Tu hermanito tiene miedo a la oscuridad a la hora de dormir.", "¿Qué ayudaría más?", "Dejarle prendida una lucecita", ["Contarle historias de terror", "Reírte de él por tener miedo", "Apagar todas las luces de la casa"], "Una lucecita le saca lo que le da miedo sin burlarse de él. Las historias de terror, reírse o más oscuridad lo empeoran."],
      ["Un alumno nuevo se sienta solo en el almuerzo el primer día.", "¿Qué ayudaría más?", "Invitarlo a sentarse con vos", ["Quedarte mirándolo desde lejos", "Esperar a que te pida sentarse", "Decirles a los demás que lo dejen solo"], "Invitarlo resuelve el problema enseguida: deja de estar solo. Esperar deja el primer paso, el más difícil, a quien ya se siente afuera."],
      ["Tu amiga está mal después de perder un partido porque el árbitro cobró mal.", "¿Qué ayudaría más?", "Dejar que se calme y darle la razón en que fue injusto", ["Decirle que en realidad perdieron por culpa suya", "Hacerla jugar otro partido enseguida para que se olvide", "Reírte del cobro del árbitro con los demás"], "Justo después de perder los ánimos están a flor de piel. Darle tiempo para calmarse y reconocer que fue injusto muestra que estás de su lado. Culparla, hacerla jugar o reírse duele más."],
      ["Tu amigo se olvidó el almuerzo y tiene hambre.", "¿Qué ayudaría más?", "Compartir el tuyo con él", ["Comerte tu almuerzo adelante de él", "Decirle que la próxima se acuerde", "Decirle que igual come demasiado"], "Compartir resuelve el problema ahora. Recordárselo para la próxima no le saca el hambre."],
      ["En la parada, un señor mayor no puede leer los horarios porque la letra es chica.", "¿Qué ayudaría más?", "Leerle los horarios en voz alta", ["Decirle que necesita anteojos nuevos", "Señalarle el cartel y seguir de largo", "Decirle que acá los micros siempre tardan"], "Leérselos le da justo lo que necesita, sin hacerlo sentir mal."],
      ["Tu hermanita se cae de la bici y se raspa la rodilla.", "¿Qué ayudaría más?", "Limpiarle el raspón y consolarla", ["Decirle que las nenas grandes no lloran", "Sacarle la bici para siempre", "Reírte para que vea que no fue nada"], "La rodilla necesita cuidado y ella necesita consuelo. Burlarse o sacarle la bici no le da ninguna de las dos cosas."],
    ],
    [
      ["Sentís que te está subiendo el enojo en una discusión con un amigo.", "¿Qué es lo más útil?", "Tomarte un momento para calmarte antes de contestar", ["Gritar más fuerte para que por fin entienda lo que sentís", "Decir lo más hiriente que se te ocurra en ese momento", "Hacer como que estás de acuerdo y seguir enojado"], "Una pausa corta deja bajar el enojo para que puedas contestar con claridad. Gritar o decir algo hiriente agranda la pelea; hacer como que estás de acuerdo solo esconde el enojo."],
      ["Estás ansioso por dar una exposición en clase.", "¿Qué te va a ayudar más, lo más probable?", "Practicarla en voz alta varias veces antes", ["Faltar a la exposición sin avisarle a nadie", "Quedarte toda la noche preocupado por lo que puede salir mal", "Tomar mucho café justo antes de empezar"], "Decirla en voz alta la vuelve conocida, y eso baja la ansiedad. Faltar, pasar la noche preocupado o tomar mucho café la aumentan."],
      ["Dos amigos de tu grupo se pelean y los demás toman partido.", "¿Qué ayudaría más?", "Que cada uno explique con calma mientras los demás escuchan", ["Decirles a todos que elijan un bando y no lo cambien", "Publicar la pelea en las redes para que todos la vean", "Irte del grupo sin decir nada y buscarte otros amigos nuevos"], "Cuando cada uno se siente escuchado con calma, el conflicto se enfría. Tomar partido, publicarlo o irse lo agranda."],
      ["Tu amiga desaprobó un examen y dice: \"Soy una tonta\".", "¿Qué ayudaría más?", "Recordarle que un examen no la define y ofrecerle estudiar juntas", ["Decirle que el examen era muy fácil y que tendría que haber aprobado", "Contarle que a vos te fue mejor, para que vea que se podía", "No decir nada y cambiar de tema"], "Responde al pensamiento hiriente (\"soy una tonta\") y ofrece una ayuda concreta. Decirle que era fácil o contarle que a vos te fue mejor la hace sentir peor."],
      ["Te sentís solo después de mudarte a una ciudad nueva.", "¿Qué te va a ayudar más, lo más probable?", "Anotarte en un club o un curso de algo que te guste", ["Quedarte encerrado en casa hasta que se te pase solo", "Decirte que en la ciudad nueva nadie te quiere", "Dejar de llamar a tus viejos amigos para empezar de cero"], "Un club o un curso te junta con gente a la que le gusta lo mismo, y así empiezan las amistades nuevas. Encerrarte o dejar a tus viejos amigos profundiza la soledad."],
      ["Una amiga te muestra un dibujo del que está orgullosa, pero ves un error. No te pidió consejos.", "¿Qué ayudaría más?", "Decirle qué te gusta y ofrecerle ideas solo si las quiere", ["Marcarle todos los errores que encuentres para que mejore", "Decirle que vos lo podrías haber dibujado mucho mejor que ella", "No decirle nada y ponerte a hablar enseguida de otra cosa"], "Quiere compartir algo que la pone orgullosa. Ofrecer ideas deja abierta la ayuda sin arruinarle el momento."],
      ["Le dijiste algo feo a un amigo porque estabas cansado.", "¿Qué es lo mejor que podés hacer?", "Pedirle perdón y explicarle, sin poner excusas", ["Esperar a que tu amigo se olvide de todo el asunto", "Decirle que es demasiado sensible", "Comprarle un regalo y no hablar nunca del tema"], "Una disculpa clara muestra que sabés que lo lastimaste. Esperar o echarle la culpa deja el dolor ahí."],
      ["Un compañero nuevo te pregunta siempre lo mismo sobre el sistema de la computadora.", "¿Qué ayudaría más?", "Anotar los pasos con él una vez", ["Contestarle cada vez más despacio", "Decirle que ya lo tendría que saber", "Mandarlo a preguntarle a otra persona"], "Con los pasos anotados, la próxima lo resuelve solo. Las otras opciones lo dejan igual de trabado."],
    ],
    [
      ["Tu amigo está de duelo y repite que no quiere consejos.", "¿Qué ayudaría más?", "Acompañarlo y escucharlo sin intentar arreglar nada", ["Darle una lista de cosas para que se sienta mejor", "Decirle que en la vida todo pasa por algo", "Mantenerlo ocupado todo el día para que no piense en eso"], "Dijo que no quiere consejos, así que hay que respetarlo: estar y escuchar es el apoyo. Las listas de consejos, el \"todo pasa por algo\" y mantenerlo ocupado ignoran lo que pidió."],
      ["Una compañera de trabajo está estresada porque tiene demasiado trabajo, pero no pide ayuda.", "¿Qué ayudaría más?", "Ofrecerte a hacer una tarea concreta en su lugar", ["Decirle que se relaje y deje de preocuparse tanto", "Contarle al jefe por lo bajo que no da abasto", "Decirle \"avisame si necesitás algo\" y esperar"], "Quien no pide ayuda casi nunca acepta un ofrecimiento vago; hacerse cargo de una tarea concreta alivia de verdad. \"Relajate\" no sirve, y contarle al jefe es ir por detrás de ella."],
      ["Tu hermana está nerviosa por una prueba y te pide que le tomes preguntas, pero estás muy cansado.", "¿Qué es lo mejor?", "Tomarle preguntas un rato y avisarle cuando necesites parar", ["Negarte y decirle que le va a ir bien sin tu ayuda", "Tomarle preguntas durante horas sin parar, aunque estés agotado", "Hacerle la tarea vos para que ella pueda descansar"], "Ayuda a tu hermana y es honesto con tus límites. Negarte la deja sola con los nervios, horas sin parar te agotan y hacerle la tarea no la ayuda a aprender."],
      ["Un amigo te cuenta un secreto que te preocupa: dejó de comer bien.", "¿Qué ayudaría más?", "Decirle que te importa y animarlo a hablar con un médico o un adulto de confianza", ["Guardar el secreto pase lo que pase, porque confió en vos y te pidió que no lo contaras", "Contárselo a todo el colegio para que todos estén atentos", "Decirle que coma más y listo, que no es para tanto"], "Dejar de comer bien puede ser un riesgo real para la salud, así que es demasiado grave para guardarlo, pero contárselo a todos sería traicionarlo. Mostrarle que te importa y sumar a un médico o un adulto de confianza es seguro y amable."],
      ["Tu compañera de equipo cometió el error que les hizo perder el partido y está muy mal.", "¿Qué ayudaría más?", "Recordarle lo bueno que hizo y que perdieron todas juntas", ["Decirle que no fue nada y que nadie se dio cuenta del error", "Marcarle enseguida exactamente qué hizo mal, para que aprenda", "Evitarla un tiempo para que no se avergüence"], "Alivia la culpa: también hizo cosas buenas, y un equipo gana y pierde junto. Decirle que no fue nada ignora lo que siente, y marcarle los errores enseguida la hunde más."],
      ["Una amiga te cuenta un problema del trabajo y te dice: \"Solo necesito descargarme\".", "¿Qué ayudaría más?", "Escucharla y preguntarle cómo se sintió", ["Darle un plan para resolverlo paso a paso", "Contarle un problema peor que tuviste vos", "Decirle que el trabajo es solo trabajo"], "Dijo que necesita descargarse, no resolverlo. Escucharla le da justo eso."],
      ["Tu amigo quiere dejar la música después de un mal concierto. Sabés que le encanta tocar.", "¿Qué ayudaría más?", "Proponerle que espere un poco antes de decidir", ["Decirle que abandonar es cosa de gente débil", "Darle la razón enseguida para que se sienta apoyado", "Anotarlo de sorpresa en otro concierto"], "La mala noche está muy fresca. Un poco de tiempo le permite elegir con calma, sin empujarlo para ningún lado."],
      ["Dos amigos tuyos se pelearon, y cada uno te pide que digas quién tiene razón.", "¿Qué es lo mejor que podés hacer?", "Decirles a los dos que los querés y animarlos a hablar", ["Decirle en secreto a cada uno que es él quien tiene razón", "Dejar de ver a los dos hasta que se hayan amigado", "Elegir al que conocés hace más tiempo y defenderlo"], "Así sos sincero con los dos y los acercás a lo único que puede resolverlo: que hablen entre ellos."],
    ],
  ],
};

/** sarcasm: [situation, what is said, what they mean, wrong x3] */
export type Sarc = [string, string, string, string[]];
export const SARCASM: { en: Tiers<Sarc>; es: Tiers<Sarc> } = {
  en: [
    [
      ["A colleague walks into a meeting 40 minutes late. Someone says:", "Impeccable timing, as usual.", "They are criticising the lateness", ["They are praising the colleague for being on time", "The meeting started much earlier than planned", "They lost track of time and are surprised it's late"]],
      ["It starts pouring with rain just as Ana steps outside without an umbrella. She says:", "Great. Just perfect.", "She is annoyed about the rain", ["She loves walking in the rain without an umbrella", "She thinks the weather is perfect today", "She is glad she decided to go out"]],
      ["Leo burns the toast so badly that the kitchen fills with smoke. His sister says:", "Wow, chef of the year.", "She is teasing him for burning it", ["She thinks he is a really great cook", "She wants him to make her some more toast", "She is giving him a prize for his cooking"]],
      ["Mia's brother eats all the ice cream and puts the empty box back in the freezer. Mia says:", "Thanks so much for saving me some.", "She is annoyed that he ate it all", ["She is really thanking him for the ice cream", "She didn't want any ice cream anyway", "She thinks there is still some ice cream left"]],
      ["The bus breaks down for the third time this week. A passenger says:", "This bus company really is the best.", "The bus company is unreliable", ["The bus company is excellent and always on time", "The passenger works for the bus company", "The bus is brand new and runs very well"]],
      ["Dad has just mopped the floor when Ben walks in with muddy boots. Dad says:", "Oh, lovely. Just what the floor needed.", "He is annoyed about the mud", ["He thinks the floor looks better with mud", "He wants Ben to clean his boots in there", "He hasn't noticed Ben's muddy boots at all"]],
      ["Zoe's phone dies in the middle of an important call. She says:", "What a wonderful moment for that.", "It happened at a bad time", ["It was the perfect time for a break", "She has just bought a new phone", "The call wasn't important to her"]],
      ["Tom has been told three times to tidy his room. It looks even worse. His mum says:", "I see you've been working hard.", "She can see that he did nothing", ["She is proud of how much he has done", "She thinks that he needs some rest now", "She would like to help him to tidy up"]],
    ],
    [
      ["Guests are still chatting at 1 a.m. The host yawns and says:", "Well, it's getting quite late…", "The host would like the guests to go home", ["The host is just telling them what time it is", "The host wants them to stay a lot longer", "The host is surprised the night went so fast"]],
      ["In a cold office, a visitor sitting by the open window says:", "It's a bit chilly in here, isn't it?", "They would like the window closed", ["They really enjoy sitting in the cold", "They are asking about tomorrow's weather forecast", "They would like a cold drink to cool down"]],
      ["After a huge storm floods the whole street, a neighbour looks out and says:", "Bit of a wet day.", "They are joking by making a disaster sound small", ["They honestly think it barely rained at all", "They didn't see that the whole street flooded", "They are worried that a drought is coming soon"]],
      ["Your friend tastes your soup, puts the spoon down slowly and says:", "It's… interesting.", "They don't really like it", ["They find the soup truly fascinating", "They want you to give them the recipe", "They would like a second bowl of it"]],
      ["A student hands in homework that is one line long. The teacher says:", "Well, you certainly didn't overdo it.", "The student did far too little", ["The student worked far too hard on it", "The homework is excellent, just as it is", "The teacher wants the students to do less work"]],
      ["It's midnight and the neighbours' music is still shaking the walls. Lola knocks on their door and says:", "Would you mind turning it up? I can still hear myself think.", "She wants them to turn it down", ["She likes the music and wants it louder", "She can't hear the music from her flat", "She wants to be invited to the party"]],
      ["Your friend arrives at your house, looks at the plate of biscuits and says:", "Those smell amazing. I didn't have time for breakfast.", "They would like a biscuit", ["They want to know the recipe", "They are only talking about their morning", "They think you should eat breakfast"]],
      ["Marc has talked about his holiday for an hour without a break. His sister looks at her watch and says:", "And that was only the first day, was it?", "She thinks he has gone on too long", ["She wants to hear about every other day too", "She thinks that his holiday was too short", "She has forgotten when he went on holiday"]],
    ],
    [
      ["Pedro has complained about his job every day for a year. When he finally quits, his friend says:", "Oh no, I'll miss hearing about that place.", "The friend is glad the complaining will stop", ["The friend will really miss hearing Pedro's stories", "The friend wants Pedro to go back to that job", "The friend works at the same place as Pedro"]],
      ["Lara spends three hours building a shelf. When she finishes, six screws are left over. She says:", "Clearly the instructions were optional.", "She is joking that she may have built it wrong", ["She honestly thinks instructions are useless", "She is proud of having saved six screws", "She wants to build another shelf right away"]],
      ["A man who boasts that he never gets lost has driven the family in circles for an hour. His daughter says:", "Good thing we have an expert navigator.", "She is mocking his claim that he never gets lost", ["She trusts his sense of direction completely", "She wants him to keep driving the same way", "She is thanking him for the lovely trip in the car"]],
      ["During a heatwave the power goes out and the air conditioning stops. Someone says:", "And here I was, worried we'd get cold.", "They are joking about how hot it is going to get", ["They are honestly worried that it will get cold", "They like the heat and are happy the power is off", "They want someone to bring them a jacket"]],
      ["Julia's flatmate leaves dirty dishes in the sink every day. One day he washes a single cup. Julia says:", "Careful, don't wear yourself out.", "She thinks one cup is far too little", ["She is worried that he is very tired", "She wants him to stop washing the dishes", "She thinks he washes up far too much"]],
      ["The manager cancels the staff lunch to save money, then arrives in a new sports car. An employee says:", "Good to see the savings are working.", "The savings only helped the manager", ["The company has fixed its money problems", "The employee is glad that lunch was cancelled", "The employee would like to buy the same car"]],
      ["Emma asks her brother how the exam went. He says:", "Well, I spelled my name right.", "He thinks that it went badly", ["He is proud of his spelling", "The exam was about writing names", "He got the best mark in the class"]],
      ["Karl gives a long speech about always being on time, and starts it 30 minutes late. Someone whispers:", "He clearly knows the subject inside out.", "Karl doesn't do what he preaches", ["Karl is an expert at arriving on time", "Karl's speech was too short to follow", "Karl has studied the subject for years"]],
    ],
  ],
  es: [
    [
      ["Un compañero llega a una reunión 40 minutos tarde. Alguien dice:", "Puntualísimo, como siempre.", "Está criticando que llegó tarde", ["Está elogiando al compañero por llegar a horario", "La reunión empezó mucho antes de lo previsto", "Perdió la noción del tiempo y se sorprende"]],
      ["Se larga a llover fuerte justo cuando Ana sale sin paraguas. Ella dice:", "Genial. Justo lo que necesitaba.", "Está fastidiada por la lluvia", ["Le encanta caminar bajo la lluvia", "Necesitaba mojarse para refrescarse", "Está contenta de haber salido de casa"]],
      ["Leo quema tanto las tostadas que la cocina se llena de humo. Su hermana dice:", "Uy, el chef del año.", "Lo está cargando por quemarlas", ["Cree que su hermano cocina muy bien", "Quiere que le haga más tostadas", "Le está dando un premio por cocinar"]],
      ["El hermano de Mía se come todo el helado y vuelve a guardar el pote vacío en el freezer. Mía dice:", "Gracias por dejarme un poquito, eh.", "Está enojada porque se lo comió todo", ["Le está agradeciendo de verdad el helado", "Ella no quería helado de todos modos", "Cree que todavía quedó un poco de helado"]],
      ["El colectivo se rompe por tercera vez en la semana. Un pasajero dice:", "Qué empresa de colectivos tan confiable.", "La empresa no es nada confiable", ["La empresa es excelente y siempre puntual", "El pasajero trabaja en esa empresa", "El colectivo es nuevo y anda muy bien"]],
      ["El papá acaba de pasar el trapo cuando Benja entra con las botas embarradas. El papá dice:", "Ah, qué lindo. Justo lo que le faltaba al piso.", "Le molesta el barro", ["Le parece que el piso quedó mejor con barro", "Quiere que Benja limpie las botas ahí adentro", "No vio las botas embarradas de Benja"]],
      ["A Zoe se le apaga el celular en medio de una llamada importante. Dice:", "Qué momento maravilloso.", "Pasó en un mal momento", ["Era el momento ideal para un descanso", "Se acaba de comprar un celular nuevo", "La llamada no le importaba para nada"]],
      ["A Tomás le pidieron tres veces que ordene su cuarto. Está peor que antes. La mamá dice:", "Veo que estuviste trabajando mucho.", "Se da cuenta de que no hizo nada", ["Está orgullosa de todo lo que hizo", "Le parece que necesita descansar un rato", "Quiere ayudarlo a ordenar el cuarto"]],
    ],
    [
      ["A la una de la mañana los invitados siguen charlando. El dueño de casa bosteza y dice:", "Bueno, ya se está haciendo tarde…", "Quiere que los invitados se vayan", ["Solo les está diciendo qué hora es", "Quiere que los invitados se queden mucho más", "Está sorprendido de lo rápido que pasó la noche"]],
      ["En una oficina fría, una visita sentada al lado de la ventana abierta dice:", "Está medio fresco acá, ¿no?", "Quiere que cierren la ventana", ["Le gusta mucho estar en un lugar frío", "Pregunta por el pronóstico de mañana", "Quiere algo bien frío para tomar"]],
      ["Después de una tormenta enorme que inundó toda la cuadra, un vecino mira afuera y dice:", "Lloviznó un poquito, ¿no?", "Está bromeando al hacer chiquito un desastre", ["Cree de verdad que casi no llovió", "No vio que se inundó toda la cuadra", "Le preocupa que venga una sequía muy pronto"]],
      ["Tu amigo prueba tu sopa, deja la cuchara despacio y dice:", "Es… interesante.", "No le gusta mucho", ["Le parece fascinante", "Quiere que le pases la receta", "Quiere repetir otro plato"]],
      ["Un alumno entrega una tarea de una sola línea. La profesora dice:", "Bueno, se ve que no te mataste.", "El alumno hizo demasiado poco", ["El alumno trabajó mucho más de la cuenta", "La tarea es excelente así como está", "La profesora quiere que trabajen menos"]],
      ["Es medianoche y la música de los vecinos hace temblar las paredes. Lola les toca el timbre y dice:", "¿La pueden subir? Todavía puedo escuchar lo que pienso.", "Quiere que bajen la música", ["Le gusta la música y la quiere más fuerte", "No llega a escuchar la música desde su casa", "Quiere que la inviten a la fiesta"]],
      ["Un amigo llega a tu casa, mira el plato de galletitas y dice:", "Qué rico olor. No tuve tiempo de desayunar.", "Le gustaría comer una galletita", ["Quiere que le pases la receta", "Solo está contando cómo fue su mañana", "Piensa que vos tendrías que desayunar"]],
      ["Marcos habla de sus vacaciones hace una hora sin parar. Su hermana mira el reloj y dice:", "Y ese fue solo el primer día, ¿no?", "Le parece que ya habló demasiado", ["Quiere que le cuente todos los otros días", "Piensa que las vacaciones fueron muy cortas", "Se olvidó de cuándo se fue de vacaciones"]],
    ],
    [
      ["Pedro se quejó de su trabajo todos los días durante un año. Cuando por fin renuncia, su amigo le dice:", "Ay, voy a extrañar tus historias de ese lugar.", "El amigo se alegra de que se terminen las quejas", ["El amigo va a extrañar de verdad las historias", "El amigo quiere que Pedro vuelva a ese trabajo", "El amigo también trabaja en el mismo lugar"]],
      ["Lara tarda tres horas en armar un estante. Cuando termina, le sobran seis tornillos. Dice:", "Evidentemente, las instrucciones eran opcionales.", "Está bromeando con que quizá lo armó mal", ["Cree de verdad que las instrucciones no sirven", "Está orgullosa de haber ahorrado seis tornillos", "Quiere armar otro estante enseguida"]],
      ["Un señor que se jacta de no perderse nunca hace una hora que da vueltas en el auto con la familia. Su hija dice:", "Menos mal que tenemos un experto en orientación.", "Se está burlando de que dice que nunca se pierde", ["Confía por completo en su sentido de la orientación", "Quiere que siga manejando por el mismo camino", "Le agradece el lindo paseo en auto"]],
      ["En plena ola de calor se corta la luz y se apaga el aire acondicionado. Alguien dice:", "Y yo que tenía miedo de pasar frío.", "Está bromeando sobre el calor que va a hacer", ["Le preocupa de verdad que vaya a hacer frío", "Le gusta el calor y está contenta sin luz", "Quiere que alguien le alcance un abrigo"]],
      ["El compañero de departamento de Julia deja los platos sucios todos los días. Un día lava una sola taza. Julia dice:", "Cuidado, no te vayas a cansar.", "Le parece que una taza es muy poco", ["Le preocupa que esté muy cansado", "Quiere que deje de lavar los platos", "Cree que su compañero lava demasiado"]],
      ["El gerente cancela el almuerzo del personal para ahorrar, y después llega en un auto deportivo nuevo. Un empleado dice:", "Qué bueno ver que el ahorro funciona.", "El ahorro solo le sirvió al gerente", ["La empresa ya resolvió sus problemas de plata", "Se alegra de que hayan cancelado el almuerzo", "Le gustaría comprarse el mismo auto"]],
      ["Emma le pregunta a su hermano cómo le fue en el examen. Él dice:", "Bueno, mi nombre lo escribí bien.", "Cree que le fue mal", ["Está orgulloso de su ortografía", "El examen era sobre escribir nombres", "Se sacó la mejor nota del curso"]],
      ["Carlos da un largo discurso sobre la puntualidad, y lo empieza 30 minutos tarde. Alguien susurra:", "Se nota que domina el tema.", "Carlos no hace lo que predica", ["Carlos es un experto en llegar a horario", "El discurso de Carlos fue demasiado corto", "Carlos estudió el tema durante años"]],
    ],
  ],
};

/** fauxpas: [story, what is said, who says it, the other person, who said something awkward or
 *  hurtful without meaning to: 0 the speaker, 1 the other person (in the story), 2 nobody] */
export type FauxPas = [string, string, string, string, 0 | 1 | 2];
export const FAUXPAS: { en: Tiers<FauxPas>; es: Tiers<FauxPas> } = {
  en: [
    [
      ["Lucy painted her kitchen yellow herself. Her friend Ines doesn't know that. Ines visits and says:", "Whoever picked this yellow should be banned from paint shops!", "Ines", "Lucy", 0],
      ["Mark gives his Aunt Rosa a scarf he knitted himself. She opens it and says:", "It's lovely, thank you, Mark!", "Aunt Rosa", "Mark", 2],
      ["At dinner, Raúl doesn't know that his new friend Clara grew up in the north. He says to her:", "I can't stand people from the north, they're so rude.", "Raúl", "Clara", 0],
      ["Mia's grandpa gives her a book for her birthday. She already has a copy, but she says:", "Thank you, Grandpa, I love this author!", "Mia", "Grandpa", 2],
      ["Jake's dog died last week. His neighbour Ana hasn't heard. She meets Jake in the street and says:", "Where's that lovely dog of yours today?", "Ana", "Jake", 0],
      ["Nico's mum chose the restaurant for her birthday, but Pia doesn't know that. At the table Pia tells her:", "Who picks these awful places?", "Pia", "Nico's mum", 0],
      ["Hana shows her neighbour Otto the first scarf she has ever made. Otto says:", "What cheerful colours! Well done, Hana.", "Otto", "Hana", 2],
      ["Milo has just had his hair cut and likes it. Gina, who doesn't know, says to him:", "You really need a haircut, Milo.", "Gina", "Milo", 0],
    ],
    [
      ["Tom tells his colleague Nina that he's leaving the company, and asks her to keep it secret. At the team lunch, Nina forgets it's a secret and says:", "We'll miss you so much when you're gone, Tom!", "Nina", "Tom", 0],
      ["At Lucía's wedding, her cousin Tom, who hasn't met the groom, points at him and tells Lucía: \"Who invited that guy? He looks so bored.\" Lucía answers:", "That's my husband, Tom.", "Lucía", "Tom", 1],
      ["Olga baked a cake for the office. Her colleague Paul tastes it and says:", "This is delicious. Did you make it, Olga?", "Paul", "Olga", 2],
      ["Kim tells her friend Leo that she failed her driving test again. Leo says:", "Lots of people need a few tries. You'll get it.", "Leo", "Kim", 2],
      ["Sara has just bought an expensive new coat and is wearing it. Her friend Eva, who doesn't know it's new, says:", "That coat again? You should treat yourself to a new one.", "Eva", "Sara", 0],
      ["Bea has organised a surprise party for Alan. The day before, Rob, who thinks Alan knows, says to him:", "See you at your party tomorrow, Alan!", "Rob", "Alan", 0],
      ["At a party Dora says to Ivan, whom she has just met: \"The singer tonight is terrible.\" Ivan answers:", "That singer is my daughter.", "Ivan", "Dora", 1],
      ["Lea tells her colleague Finn that she is moving house at the weekend. Finn says:", "I've got a van, if you need any help.", "Finn", "Lea", 2],
    ],
    [
      ["Sofía is a vegetarian. Her friend Dani knows this and has cooked her a vegetable lasagne. At dinner, Dani tells the other guests:", "I made a meat one too, for anyone who wants it.", "Dani", "Sofía", 2],
      ["Marco lost his job last month and hasn't told anyone. At a barbecue, his friend Inés, who doesn't know, says loudly:", "People who lose their jobs just aren't trying hard enough.", "Inés", "Marco", 0],
      ["Rita told her friends this morning that she is getting divorced. Paula arrived late and didn't hear. She says to Rita:", "You and Jorge are the perfect couple. What's your secret?", "Paula", "Rita", 0],
      ["In a job interview, Ms Díaz mentions that she wrote the company handbook. Later the candidate, Iván, says:", "I read your handbook before coming. It was very clear.", "Iván", "Ms Díaz", 2],
      ["At a family lunch, Uncle Félix says to his niece Ema, who is a nurse: \"Nurses just do what the doctors tell them.\" Ema, who is the head nurse at her hospital, answers:", "Come and spend a day with us some time, Uncle.", "Ema", "Uncle Félix", 1],
      ["Theo's painting didn't win the contest. Vera, who doesn't know he took part, says to him:", "This year even the losing paintings were embarrassing.", "Vera", "Theo", 0],
      ["At dinner Max tells the table: \"Only lazy people take the lift.\" Joan, who has a bad heart, answers:", "My doctor told me to take it, Max.", "Joan", "Max", 1],
      ["Eli knows that Nora has just lost her job. When the bill comes at the café, he says to her:", "It's my turn today. You paid last time.", "Eli", "Nora", 2],
    ],
  ],
  es: [
    [
      ["Lucía pintó ella misma su cocina de amarillo. Su amiga Inés no lo sabe. Inés la visita y dice:", "¡Al que eligió este amarillo habría que prohibirle entrar a una pinturería!", "Inés", "Lucía", 0],
      ["Marcos le regala a su tía Rosa una bufanda que tejió él mismo. Ella la abre y dice:", "¡Qué linda, gracias, Marcos!", "la tía Rosa", "Marcos", 2],
      ["En una cena, Raúl no sabe que su nueva amiga Clara se crió en el norte. Le dice:", "No soporto a la gente del norte, son muy maleducados.", "Raúl", "Clara", 0],
      ["El abuelo de Mía le regala un libro para su cumpleaños. Ella ya lo tiene, pero le dice:", "¡Gracias, abuelo, me encanta este autor!", "Mía", "el abuelo", 2],
      ["El perro de Jacinto murió la semana pasada. Su vecina Ana no se enteró. Se cruza con Jacinto en la calle y le dice:", "¿Y tu perro tan lindo? ¿Hoy no salió?", "Ana", "Jacinto", 0],
      ["La mamá de Nico eligió el restaurante para su cumpleaños, pero Pía no lo sabe. En la mesa, Pía le dice:", "¿Quién elige estos lugares tan feos?", "Pía", "la mamá de Nico", 0],
      ["Hana le muestra a su vecino Otto la primera bufanda que tejió en su vida. Otto dice:", "¡Qué colores tan alegres! Muy bien, Hana.", "Otto", "Hana", 2],
      ["Milo se acaba de cortar el pelo y le gusta cómo quedó. Gina, que no lo sabe, le dice:", "Te hace falta un corte de pelo, Milo.", "Gina", "Milo", 0],
    ],
    [
      ["Tomás le cuenta a su compañera Nina que se va de la empresa y le pide que no se lo cuente a nadie. En el almuerzo del equipo, Nina se olvida de que era un secreto y dice:", "¡Te vamos a extrañar mucho cuando te vayas, Tomás!", "Nina", "Tomás", 0],
      ["En el casamiento de Lucía, su primo Tomás, que no conoce al novio, lo señala y le dice a Lucía: \"¿Quién invitó a ese? Tiene una cara de aburrido…\". Lucía contesta:", "Es mi marido, Tomás.", "Lucía", "Tomás", 1],
      ["Olga hizo una torta para la oficina. Su compañero Pablo la prueba y dice:", "Está buenísima. ¿La hiciste vos, Olga?", "Pablo", "Olga", 2],
      ["Kim le cuenta a su amigo Leo que volvió a desaprobar el examen de manejo. Leo le dice:", "Un montón de gente necesita varios intentos. Ya vas a aprobar.", "Leo", "Kim", 2],
      ["Sara se compró un tapado nuevo y carísimo, y lo tiene puesto. Su amiga Eva, que no sabe que es nuevo, le dice:", "¿Otra vez ese tapado? Date un gusto y comprate uno nuevo.", "Eva", "Sara", 0],
      ["Bea le organizó una fiesta sorpresa a Alan. El día anterior, Rober, que cree que Alan ya lo sabe, le dice:", "¡Nos vemos mañana en tu fiesta, Alan!", "Rober", "Alan", 0],
      ["En una fiesta, Dora le dice a Iván, a quien acaba de conocer: \"La cantante de hoy es malísima\". Iván contesta:", "Esa cantante es mi hija.", "Iván", "Dora", 1],
      ["Lea le cuenta a su compañero Fermín que se muda el fin de semana. Fermín dice:", "Tengo una camioneta, si necesitás ayuda.", "Fermín", "Lea", 2],
    ],
    [
      ["Sofía es vegetariana. Su amigo Dani lo sabe y le cocinó una lasaña de verduras. En la cena, Dani les dice a los demás invitados:", "También hice una de carne, para el que quiera.", "Dani", "Sofía", 2],
      ["Marco se quedó sin trabajo el mes pasado y no se lo contó a nadie. En un asado, su amiga Inés, que no sabe nada, dice en voz alta:", "El que se queda sin trabajo es porque no se esfuerza lo suficiente.", "Inés", "Marco", 0],
      ["Hoy a la mañana Rita les contó a sus amigas que se está divorciando. Paula llegó tarde y no lo escuchó. Le dice a Rita:", "Vos y Jorge son la pareja perfecta. ¿Cuál es el secreto?", "Paula", "Rita", 0],
      ["En una entrevista de trabajo, la señora Díaz comenta que ella escribió el manual de la empresa. Después el candidato, Iván, dice:", "Leí su manual antes de venir. Es muy claro.", "Iván", "la señora Díaz", 2],
      ["En un almuerzo familiar, el tío Félix le dice a su sobrina Ema, que es enfermera: \"Las enfermeras hacen lo que les dicen los médicos y listo\". Ema, que es la jefa de enfermería de su hospital, contesta:", "Vení a pasar un día con nosotras alguna vez, tío.", "Ema", "el tío Félix", 1],
      ["El cuadro de Teo no ganó el concurso. Vera, que no sabe que él participó, le dice:", "Este año, hasta los cuadros que perdieron daban vergüenza.", "Vera", "Teo", 0],
      ["En la cena, Max dice en la mesa: \"Solo los vagos usan el ascensor\". Juana, que está mal del corazón, contesta:", "A mí me lo indicó el médico, Max.", "Juana", "Max", 1],
      ["Elías sabe que Nora acaba de quedarse sin trabajo. Cuando llega la cuenta en el café, le dice:", "Hoy me toca a mí. La última vez pagaste vos.", "Elías", "Nora", 2],
    ],
  ],
};

/* ---------------- tom: the story text ---------------- */
export interface TomText {
  names: string[];
  /** [the thing, its pronoun ("it" / "la"), "is" / "are"] */
  things: [string, string, string][];
  /** where it can be, as said after "puts the keys" ("in the drawer") */
  places: string[];
  intro: string; put: string; move: string; leave: string; back: string; peek: string;
  ask: { look: string; real: string; think: string };
  and: (xs: string[]) => string;
  cap: (s: string) => string;
}
const cap = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);
export const TOM_TXT: Record<Lang, TomText> = {
  en: {
    names: ["Mia", "Leo", "Ana", "Sam", "Nora", "Ben", "Lucy", "Tom"],
    things: [["the keys", "them", "are"], ["the ball", "it", "is"], ["the chocolate", "it", "is"], ["the book", "it", "is"], ["the coin", "it", "is"], ["the phone", "it", "is"]],
    places: ["in the drawer", "in the red box", "in the blue box", "in the basket", "in the bag", "under the bed", "in the cupboard"],
    intro: "{all} are at home.",
    put: "{p} puts {o} {l}.",
    move: "{p} takes {o} out and puts {pr} {l}.",
    leave: "{p} goes out.",
    back: "{p} comes back in.",
    peek: "From outside, {p} looks in through the window and sees where {o} {be}. Nobody notices.",
    ask: { look: "Where will {p} look for {o} first?", real: "Where {be} {o} now?", think: "Where does {p} think {q} will look for {o} first?" },
    and: (xs) => (xs.length === 2 ? `${xs[0]} and ${xs[1]}` : `${xs.slice(0, -1).join(", ")} and ${xs[xs.length - 1]}`),
    cap,
  },
  es: {
    names: ["Lucía", "Mateo", "Ana", "Nico", "Sofi", "Tomás", "Vera", "Juan"],
    things: [["las llaves", "las", "están"], ["la pelota", "la", "está"], ["el chocolate", "lo", "está"], ["el libro", "lo", "está"], ["la moneda", "la", "está"], ["el celular", "lo", "está"]],
    places: ["en el cajón", "en la caja roja", "en la caja azul", "en la canasta", "en la mochila", "debajo de la cama", "en el placard"],
    intro: "{all} están en casa.",
    put: "{p} pone {o} {l}.",
    move: "{p} saca {o} y {pr} pone {l}.",
    leave: "{p} sale.",
    back: "{p} vuelve a entrar.",
    peek: "Desde afuera, {p} mira por la ventana y ve dónde {be} {o}. Nadie se da cuenta.",
    ask: { look: "¿Dónde va a buscar {p} {o} primero?", real: "¿Dónde {be} {o} ahora?", think: "¿Dónde cree {p} que {q} va a buscar {o} primero?" },
    and: (xs) => (xs.length === 2 ? `${xs[0]} y ${xs[1]}` : `${xs.slice(0, -1).join(", ")} y ${xs[xs.length - 1]}`),
    cap,
  },
};

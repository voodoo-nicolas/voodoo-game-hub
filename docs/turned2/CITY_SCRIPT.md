# Turned (3D), the city: the script

The owner asked on 2026-12-28 for a better city, more quests and collectibles, and the same day once more ("Work on the quests, adding more. Give it more collectibles."). **Everything in this file is my pick (nothing here is canon):** eleven errands (6 to 11 are new in v4 test 4), and 54 things to find: twelve pressed flowers, eight cuttings from the Courier, seven cats, and new in test 4 ten pages of a penny dreadful, eight moths and nine tin soldiers. The game's words come from this file: `python tools/turned2_script.py`.

**How to read it:** every line has a number. To change one, say for example "Q3.6: ..." or "cut Q5". *Slanted* = her thoughts, shown without a name.

**When:** the market is open from her first walk outside on Friday until somebody follows her, and again from the third part of the story on. While the story runs by night, the gate is shut. None of this has to be done for the story, and nothing here decides anything in it.

**Most of the errands know which road she is on:** the dog, the organ, the cats, the tin soldier, the photographer, the widow, the crate and the moths say something else once she fights it or gives in.

---

## Errand 1. Three letters without an address

> **Place:** The notice board where the passage comes out. **Any hour.**

- `Q1.1` *Under the notices hang three letters with nothing on them but a line of handwriting. "Would somebody with time please deliver these."*
- `Q1.2` *I have lost two days. I have time.*
- `Q1.3` *"To the man who turns music by hand." "To her who sells what will be dead by Thursday." "To whoever is on time when nobody else is."*

### The organ-grinder

- `Q1.4` **ORGAN-GRINDER:** For me? Nobody writes to me. I am never where I was.
- `Q1.5` *He reads it with his lips moving. Then he folds it very small and puts it in his hat.*
- `Q1.6` **ORGAN-GRINDER:** My sister. Eleven years, and she still will not write my name on the outside. She says the neighbours would see it.
- `Q1.7` **YOU:** What does the inside say?
- `Q1.8` **ORGAN-GRINDER:** That there is soup.

### The flower seller

- `Q1.9` **FLOWER SELLER:** Dead by Thursday. Well, he is not wrong, they are cut flowers.
- `Q1.10` **FLOWER SELLER:** He asks me to marry him. In writing, he says, so that I cannot laugh at him.
- `Q1.11` **YOU:** You are laughing.
- `Q1.12` **FLOWER SELLER:** That is not that kind of laughing.

### The clock tower

- `Q1.13` *There is a slot in the tower door, polished by a great many hands. The third letter is not sealed.*
- **She chooses:**
  - `Q1.14` **[ Read it ]**
    - `Q1.15` *"Father. The clock is four minutes fast. I know that you do it for the people who run for the last boat. Do not stop."*
    - `Q1.16` *I look up. Four minutes fast. I push the letter through and hear it land.*
  - `Q1.17` **[ Push it through ]**
    - `Q1.18` *It lands on the other side. Somebody picks it up. I hear nothing for a while, and then somebody blowing his nose.*
- `Q1.19` *Three letters. I have not been this useful since I woke up.*

---

## Errand 2. Three lamps out

> **Place:** The lamplighter by the shops of the market. **After dark.**

- `Q2.1` **LAMPLIGHTER:** Three out, on one square. And me with a knee that will not climb.
- `Q2.2` **LAMPLIGHTER:** You have young knees. Take the pole. Turn the tap, touch the mantle, count to two.
- `Q2.3` *It hisses, and then there is a street here that was not here before.*
- `Q2.4` *The second one. Somebody behind a window says "ah".*

### The third lamp, by the canal

- `Q2.5` *There is a man asleep on the bench under it. He has put newspaper into his coat.*
- `Q2.6` **MAN ON THE BENCH:** Not that one. Please, miss. They move us along when there is light.
- **She chooses:**
  - `Q2.7` **[ Light it ]**
    - `Q2.8` **MAN ON THE BENCH:** Well. It is a very fine lamp.
    - `Q2.9` *He gets up in three parts, takes his newspaper out of his coat, folds it, and goes.*
  - `Q2.10` **[ Leave it dark ]**
    - `Q2.11` **MAN ON THE BENCH:** You have good eyes, miss. For the dark, I mean. God bless them.

### Back to the lamplighter

- `Q2.12` **LAMPLIGHTER:** All three. There you see. It looks like a city again.
- `Q2.13` **LAMPLIGHTER:** And the one by the water?
- `Q2.14` **YOU:** It would not light.
- `Q2.15` **LAMPLIGHTER:** No. It never does, that one. I had better not put it in the book.

---

## Errand 3. Duke

> **Place:** The boy by the pump. Duke is a grey dog, and he is in the churchyard at the other end of her street. **Any hour.**

- `Q3.1` **BOY:** Have you seen a dog? He is grey and he is called Duke and he does not come when you call him Duke.
- `Q3.2` **YOU:** What does he come to?
- `Q3.3` **BOY:** Candles. He eats them. We are not allowed in the church any more.

### In the churchyard

- `Q3.4` *A grey dog, between two graves, with a candle end in his mouth like a cigar.*
- *Before the greenhouse:*
  - `Q3.5` *He cannot make up his mind about me. That makes two of us.*
- *FIGHT:*
  - `Q3.6` *He smells my hand, my sleeve, the herbs in my pocket. Then he leans his whole weight against my leg.*
- *EMBRACE:*
  - `Q3.7` *Every hair on his back stands up. He does not bark. He has stopped breathing.*
  - **She chooses:**
    - `Q3.8` **[ Look away and wait ]**
      - `Q3.9` *I sit down on a grave and look at the wall. After a long time something wet and waxy touches my hand.*
    - `Q3.10` **[ Come. ]**
      - `Q3.11` *He comes. At once, low, shaking. I did not know that it works on dogs. I wish I still did not know.*

### Back at the pump

- `Q3.12` **BOY:** Duke! You stink! You ate a candle!
- `Q3.13` **BOY:** I have no money. I have a daisy, but it is flat. I sat on it.
- `Q3.14` *It is a very good daisy.*

---

## Errand 4. The organ's lost notes

> **Place:** The organ-grinder by the clock tower. The three leaves lie by the tower, in the market hall and on the quay. **Any hour.**

- `Q4.1` **ORGAN-GRINDER:** She plays from cards, you see. Holes for notes. The wind took three leaves this morning and now she coughs in the middle.
- `Q4.2` **YOU:** What was it?
- `Q4.3` **ORGAN-GRINDER:** That is what I would like to know. I only know the ends.
- `Q4.4` *A long stiff card full of small square holes. If I hold it up, I can see the clock through a waltz.*
- `Q4.5` *One of the leaves. Somebody has walked on it. There is half a heel in the music.*
- `Q4.6` *A leaf, folded round the railing. One more gust and the canal would have played it.*

### Back at the organ

- `Q4.7` **ORGAN-GRINDER:** All three! Then she can do two tunes again. You found them, you choose.
- **She chooses:**
  - `Q4.8` **[ Something to dance to ]**
    - `Q4.9` **ORGAN-GRINDER:** "Over the Waves". They all say it is from Vienna. It is not. A fiddler in Mexico wrote it, Juventino Rosas, and he sold it for next to nothing.
  - `Q4.10` **[ Something to sleep to ]**
    - `Q4.11` **ORGAN-GRINDER:** Herr Brahms wrote that one for a friend's new baby. Now every baby in the world has it, and he never had one himself.
- *Before the greenhouse:*
  - `Q4.12` *I know this one. I do not know from where. Somebody used to hum it, in a kitchen.*
- *FIGHT:*
  - `Q4.13` *For as long as it lasts I am not thirsty. I count the bars. I would like to live to be somebody who dances badly to this.*
- *EMBRACE:*
  - `Q4.14` *I hear every pipe by itself, and the bellows, and his heart going in time. It is the most beautiful thing. I look at his neck, and then I look at the organ.*

---

## Errand 5. Flour after dark

> **Place:** The grain dealer's shop. **Begins at any hour, the second half after dark.**

- `Q5.1` **GRAIN DEALER:** A loaf's worth. Every night, out of the last sack. Who steals so little? A proper thief would take the sack.
- `Q5.2` **GRAIN DEALER:** I go to bed at eight. You look like somebody who does not.
- `Q5.3` *Come back when it is dark, then.*

### After dark, at the sacks

- `Q5.4` *A boy, up to the elbow in the last sack. He has a tin cup with him, and he is filling it level. He is being exact.*
- `Q5.5` **SMALL THIEF:** I only take one cup. I sew it up again after. Look. I can sew.
- **She chooses:**
  - `Q5.6` **[ Let him go ]**
    - `Q5.7` **YOU:** Tonight I did not see you. I see very badly in the dark.
  - `Q5.8` **[ Take him to the dealer ]**
    - `Q5.9` **YOU:** We are going to ring his bell. You do the talking about the sewing.

### The dealer

- *She let him go:*
  - `Q5.10` **GRAIN DEALER:** Well? Who was it?
  - **She chooses:**
    - `Q5.11` **[ It was rats ]**
      - `Q5.12` **GRAIN DEALER:** Rats. Rats that sew.
      - `Q5.13` **GRAIN DEALER:** Then tonight I put a cup beside the sack. A small one. For the rats.
    - `Q5.14` **[ A boy, and he is hungry ]**
      - `Q5.15` **GRAIN DEALER:** How old?
      - `Q5.16` **YOU:** Nine, perhaps.
      - `Q5.17` **GRAIN DEALER:** I was eight. Tell him to come by the front door.
- *She took him along:*
  - `Q5.18` **GRAIN DEALER:** You sewed that? Show me your hands. That is a better seam than mine.
  - `Q5.19` **GRAIN DEALER:** Then from now on you mend every sack I have, and I pay you in bread. One loaf. Not one cup.
- `Q5.20` *One loaf a night. It is not much of a city, but it is some of it.*

---

## Errand 6. The regiment

> **Place:** The toy maker, before his shop on the market. **By day.** The nine tin soldiers stand about the whole city (see "The nine tin soldiers"), and she can find them before he asks.

- `Q6.1` **TOY MAKER:** On Saturday ten men marched out of my window, in a box, to be painted. The box had no floor.
- `Q6.2` **YOU:** And now?
- `Q6.3` **TOY MAKER:** Now I have one drummer, and nobody who marches to him. Nine men, as long as my finger. If one of them stands about somewhere and looks straight ahead, that is mine.

### Back at the shop, with all nine

- `Q6.4` **TOY MAKER:** Nine! And not one has bent his rifle. No. One has.
- `Q6.5` *He sets them down in a row, and they fall over in a row. He says that this is drill.*
- `Q6.6` **TOY MAKER:** One of them is yours. That is what the army calls pay. Which?
- **She chooses:**
  - `Q6.7` **[ The drummer ]**
    - `Q6.8` **TOY MAKER:** The drummer! Well. Then the others will have to find their own feet.
  - `Q6.9` **[ The one with the bent rifle ]**
    - `Q6.10` **TOY MAKER:** Him? I cast him on a Monday. He shoots round corners.
- *Before the greenhouse:*
  - `Q6.11` *He stands on my palm and looks past me, as he has been told. I envy him a little.*
- *FIGHT:*
  - `Q6.12` *He goes into the pocket with the herbs. Somebody should stand guard there.*
- *EMBRACE:*
  - `Q6.13` *Tin. It does not burn. I had already drawn my hand half back.*

---

## Errand 7. Eight seconds

> **Place:** The photographer on the market, with his camera on three legs. **By day.** She takes the three pictures herself: under the cloth the city hangs upside down on the glass. Whoever moves in the eight seconds begins again. The three pictures stay in her notebook.

- `Q7.1` **PHOTOGRAPHER:** Stand there. No. There. No. And now you have moved.
- `Q7.2` **YOU:** I was walking past.
- `Q7.3` **PHOTOGRAPHER:** Everybody is. That is my whole trouble. I ask this city for eight seconds, and nobody has them.
- `Q7.4` **PHOTOGRAPHER:** So. Things that stand still. Three plates. Something that is never late, something that is patient, and something so tall that nobody looks at it any more.
- `Q7.5` **PHOTOGRAPHER:** My back stays here. You take the camera. She does not bite, she only stares.

### Under the cloth

- `Q7.6` *Under the cloth it is dark and smells of vinegar. On the glass the city hangs from the ground by its feet.*
- *Before the greenhouse, the first plate:*
  - `Q7.7` *Eight seconds. One could say a whole prayer in that, if one hurried.*
- *FIGHT, the first plate:*
  - `Q7.8` *I hold my breath. At six I want it back, badly. Good.*
- *EMBRACE, the first plate:*
  - `Q7.9` *I hold my breath. Then I notice that I had not been using it.*
- `Q7.10` *I moved. On this one there would be two of everything. Again.*
- `Q7.11` *The clock tower. All of it stood still, except for the part that is its work.*
- `Q7.12` *The barge. PATIENCE, it says on her. She did not have to be asked.*
- `Q7.13` *The church. I had to go back as far as the lamps to get all of it in. Perhaps that is meant.*

### Back at the photographer

- `Q7.14` **PHOTOGRAPHER:** Sharp. Sharp. Sharp! You did not touch the legs. Everybody touches the legs.
- `Q7.15` **PHOTOGRAPHER:** One plate is left over. Sit down, miss. Eight seconds, and you will look like that for good.
- **She chooses:**
  - `Q7.16` **[ Sit still ]**
    - *Before the greenhouse:*
      - `Q7.17` **PHOTOGRAPHER:** Very good. Very pale. That is the plate, miss. It is always the plate.
    - *FIGHT:*
      - `Q7.18` **PHOTOGRAPHER:** You breathed, miss. At five. There is a little smoke where your mouth was. I like it.
    - *EMBRACE:*
      - `Q7.19` **PHOTOGRAPHER:** Forty years I have done this. Nobody ever sat so still. Not even the dead, miss, and I have done the dead.
  - `Q7.20` **[ I would rather not ]**
    - `Q7.21` **PHOTOGRAPHER:** Then the plate stays empty. That is a portrait too. It is a very good likeness of somebody in a hurry.
- `Q7.22` *Three small brown pictures. In them the city is the right way up. It looks almost honest.*

---

## Errand 8. The stone with two sleeves

> **Place:** The widow in the churchyard. **By day.** The names on the old stones are gone, but not what is carved over them. She reads five stones and calls the widow to the right one.

- `Q8.1` **WIDOW:** They took up the path and laid it down again, and now I cannot find him. The rain has eaten all the names on this side.
- `Q8.2` **YOU:** What was on his stone?
- `Q8.3` **WIDOW:** I saw it once, and I was crying. I can only tell you about him.
- `Q8.4` **WIDOW:** He was at sea for thirty years. He hated every plank of it. He was seventy-eight, and he had finished everything he had begun. And he held my hand from the first day, which is fifty-one years.

### The stones

- `Q8.5` *A broken column. The weather did not do that. They carve it broken, for somebody who was not finished.*
- `Q8.6` *A lamb, no longer than a loaf. The stone is small too. I do not stay here long.*
- `Q8.7` *An anchor. One thinks of a sailor. But an anchor stands for hope, and it is cut on the graves of bakers.*
- `Q8.8` *A ship with all her sails up. There was a name under her once. An S is left, and it could be anybody's.*
- `Q8.9` *Two hands that hold each other. On one sleeve there is a button, on the other one there is lace.*
- **She chooses, at every stone but the lamb:**
  - `Q8.10` **[ Call her over ]**
  - `Q8.11` **[ Look further ]**
- *The column:*
  - `Q8.12` **WIDOW:** No, my dear. He finished everything. He finished other people's sentences.
- *The anchor:*
  - `Q8.13` **WIDOW:** Hope? He used to say that hope is for people who have no rope.
- *The ship:*
  - `Q8.14` **WIDOW:** A ship! He would climb out and complain.

### The right one

- `Q8.15` **WIDOW:** There you are, you old fool.
- `Q8.16` **WIDOW:** That is my sleeve. I told the mason: lace. He said that nobody would ever look so closely.
- *Before the greenhouse:*
  - `Q8.17` *She asks for nothing else. I stay a little. Somebody ought to.*
- *FIGHT:*
  - `Q8.18` *She lays her hand on the one of stone, and it fits. I would like to get that old. I had not known that before today.*
- *EMBRACE:*
  - `Q8.19` *Fifty-one years. I work it out without wanting to. I shall have that many over and over, and no sleeve beside mine.*

---

## Errand 9. The prompter

> **Place:** The stage manager under the arcade of the Theatre Royal. **After dark.** Whoever has read the pages of "The Grey Lady" knows the words. Whoever has not is funny, and that works too. The last page of the story is her pay.

- `Q9.1` **STAGE MANAGER:** Can you read? Can you whisper? Then you are engaged. Our prompter has lost his voice. He told us so in writing.
- `Q9.2` **YOU:** What is the play?
- `Q9.3` **STAGE MANAGER:** "The Grey Lady." Everybody in the city knows it by heart, except the actors.
- `Q9.4` **STAGE MANAGER:** The book has fallen to pieces, that is our second misfortune. Its pages are all over the city. Read what you can find, or go in and guess.
- **She chooses:**
  - `Q9.5` **[ I am ready ]**
  - `Q9.6` **[ I will find the pages first ]**
    - `Q9.7` **STAGE MANAGER:** Eight o'clock, miss. Every night. It is always the same play. That is the third misfortune.

### In the prompter's box

- `Q9.8` *A box as big as a coffin, and my chin on the stage. I ought not to feel at home here.*
- `Q9.9` **LORD HARROW:** Who goes there! On my stair! At this hour! In ... in ...
- **She whispers:**
  - `Q9.10` **[ In grey ]**
  - `Q9.11` **[ In slippers ]**
    - `Q9.12` **LORD HARROW:** In SLIPPERS?
  - `Q9.13` **[ In a hurry ]**
    - `Q9.14` **LORD HARROW:** In a hurry! Madam, so am I!
- `Q9.15` **THE GREY LADY:** I am not dead, my lord. I am only ...
- **She whispers:**
  - `Q9.16` **[ Resting ]**
    - `Q9.17` **THE GREY LADY:** Resting. On your stair, my lord. It is a very long stair.
  - `Q9.18` **[ Late ]**
  - `Q9.19` **[ Cold ]**
    - `Q9.20` **THE GREY LADY:** Cold! Has nobody in this house a shawl?
- `Q9.21` **THE LOCKSMITH:** It is not that she cannot get in, sir. It is that ...
- **He whispers back "What?", and she whispers:**
  - `Q9.22` **[ She has the wrong key ]**
    - `Q9.23` **THE LOCKSMITH:** She has the wrong key, sir. And, now that I look at it, so have I.
  - `Q9.24` **[ It opens the other way ]**
    - `Q9.25` **THE LOCKSMITH:** It opens the other way, sir. It always did. That will be two shillings.
  - `Q9.26` **[ Nobody has asked her ]**
- *All three right:*
  - `Q9.27` *Nobody in the house knew that I was there. That is the whole art of it, and I am getting good at it.*
- *Otherwise:*
  - `Q9.28` *They laughed in the wrong place. Then they stood up and clapped in the right one.*

### Afterwards

- *All three right:*
  - `Q9.29` **STAGE MANAGER:** Three out of three! He never had three. Once he had two, and we gave him a watch.
- *Otherwise:*
  - `Q9.30` **STAGE MANAGER:** It has never been so funny. We were not aware that it was allowed to be. We shall keep it in.
- `Q9.31` **STAGE MANAGER:** Here. The last page. I kept that one back. People steal it, to know how it ends.

---

## Errand 10. The crate that ticks

> **Place:** The docker on the harbor quay. **After dark,** once the cab goes there. The nearer she is, the louder it ticks, and the ring on the screen beats with it: nobody has to hear it.

- `Q10.1` **DOCKER:** Hush. Do you hear that? No. Now it has stopped, because I said hush.
- `Q10.2` **DOCKER:** One of my crates is ticking. The others have gone home. They have families. So have I, but they are at home.
- `Q10.3` **YOU:** Which one?
- `Q10.4` **DOCKER:** If I knew that, miss, I would be standing by another one.
- *EMBRACE:*
  - `Q10.5` *I heard it when I got out of the cab. I hear everything that keeps time.*

### The crates

- `Q10.6` *I lay my ear on it. Oranges. They do not tick, but I am glad that we have met.*
- `Q10.7` *Wool, from the smell of it, and one moth with a great future.*
- `Q10.8` *Iron pans. They hum along with something. It is not in here, but it is not far.*
- `Q10.9` *Salt. The quietest thing there is.*
- `Q10.10` *Here. Tick, and tock, and between them a very small breath of springs.*
- **She chooses:**
  - `Q10.11` **[ Open it ]**
    - `Q10.12` *Straw, and in the straw a clock from the Black Forest. A little door flies open and a bird tells me that it is five. It is not five.*
  - `Q10.13` **[ Carry it to him as it is ]**
    - `Q10.14` **DOCKER:** You are holding it. Why are you holding it? Why are you coming closer?
    - `Q10.15` *At arm's length, with his eyes shut, he lifts the lid. A little door flies open. The bird is very pleased to see him.*
- `Q10.16` **DOCKER:** A bird. For two nights I have been afraid of a bird.
- `Q10.17` **DOCKER:** You will not tell the others.
- `Q10.18` **YOU:** I will tell them that it was a big one.

---

## Errand 11. What comes to the light

> **Place:** The night-watchman on the market. **After dark.** The eight moths (see "The eight moths") come only when it is dark. She looks at them and lets them fly.

- `Q11.1` **NIGHT-WATCHMAN:** Hold still, miss. There is somebody on your sleeve. There. Now she has gone again.
- `Q11.2` **YOU:** You know them?
- `Q11.3` **NIGHT-WATCHMAN:** Thirty years of nights. The burglars gave it up, out of politeness. So I took to moths.
- `Q11.4` **NIGHT-WATCHMAN:** Eight kinds I have in my book for this city, and my eyes are no good for it any more. Yours are, I can see that from here. Look at them for me. Do not touch the wings.

### Back at the watchman, with all eight

- `Q11.5` *I tell him all eight. He writes them down, each with the street and the lamp, like a man who writes to his children.*
- `Q11.6` **YOU:** What do they want with the light?
- `Q11.7` **NIGHT-WATCHMAN:** Nobody knows, miss. I think they steer by the moon. And then we came, and hung up all these others.
- *Before the greenhouse:*
  - `Q11.8` *I look up. There she is, small and white, the right one. One could easily miss her.*
- *FIGHT:*
  - `Q11.9` *They go towards what is bright and it does them no good, and they go all the same. I know somebody like that.*
- *EMBRACE:*
  - `Q11.10` *They go to the light and it kills them. I have been told that I shall not have that trouble twice.*

---

## The twelve pressed flowers

> Folded papers with a pressed flower and one word in brown ink. Somebody has left them all over the city.

- `F.0` *A folded paper, and in it a pressed flower with one word written under it. Somebody left this here on purpose.*
- `F.1` *Ivy:* Fidelity. It holds on to the wall long after the house has gone.
- `F.2` *Rosemary:* Remembrance. They put it on coffins, and on Sunday lamb.
- `F.3` *Pansy:* Thoughts. From the French, "pensée". It does look as if it were thinking of something unkind.
- `F.4` *Violet:* Faithfulness. After a moment you cannot smell it any more. It has not gone. It is your nose that gives up.
- `F.5` *Forget-me-not:* True love. No explanation needed, says the flower.
- `F.6` *Lavender:* Distrust. They used to say that snakes sleep under it.
- `F.7` *Foxglove:* Insincerity. A little of it mends a heart, a little more stops it.
- `F.8` *Snowdrop:* Hope. The frost lays it flat, and an hour later it stands up again.
- `F.9` *Daisy:* Innocence. "Day's eye", because it shuts at night. This one was sat on.
- `F.10` *Marigold:* Grief. The brightest flower they had, and they gave it that.
- `F.11` *White chrysanthemum:* Truth. It flowers when everything else has stopped.
- `F.12` *Red poppy:* Consolation. Sleep, for those who cannot.

### The flower seller, when she has all twelve

- `F.13` **FLOWER SELLER:** All twelve? I put those out. One a month, for somebody who said that he would be able to read them.
- `F.14` **FLOWER SELLER:** He never came. Then I wrote the words under them, for whoever would.
- `F.15` **FLOWER SELLER:** Keep them. They were written to somebody who looks. That was you.

---

## The eight cuttings

> Torn out of the Courier and blown about the city. All of them are true.

- `N.0` *A piece of the Courier, torn out along a ruler. Somebody was collecting these.*
- `N.1` *The hand:* A professor in Germany has photographed the bones of his wife's hand while she was still using it. She is said to have looked at the picture and answered: I have seen my death.
- `N.2` *Across the water:* Mr. Marconi has sent a message from France to England through the air, with no wire. The air has not commented.
- `N.3` *Eighteen minutes:* Count Zeppelin's ship, one hundred and twenty-eight metres long and filled with gas, flew over Lake Constance for eighteen minutes. Then it came down, a little sooner than intended.
- `N.4` *Under Paris:* Paris has opened a railway that runs beneath the streets. Travellers report that it is warm, quick, and that nobody looks at anybody.
- `N.5` *The moving pavement:* At the Paris exhibition the pavement moves and the public stands still. It has two speeds. Most accidents happen on the way from the one to the other.
- `N.6` *A dollar:* An American firm sells a camera for one dollar, with which children may take pictures. The age of the unrecorded embarrassment is over.
- `N.7` *It shines:* Madame Curie of Paris has found a metal that shines in the dark all by itself. Those who carry it in a pocket complain of sore skin. Nobody knows why.
- `N.8` *Gas or electric:* The council has voted on the new electric light, seven for and seven against. The chairman, asked for his vote, could not find the paper in the dark.
- `N.9` *Eight of them. I put them in order. Every one is about somebody who would not leave a thing alone.*

---

## The ten pages of "The Grey Lady"

> A penny dreadful that has fallen to pieces. Nine pages lie about the city, the tenth one is the stage manager's. It is a story of its own and has nothing to do with hers. She says that, at least.

- `P.0` *A page out of a cheap book, with a picture of a staircase. "The Grey Lady. A Tale of Terror, in Ten Pages. One Penny."*
- `P.1` *I. The stair:* It was upon the stroke of twelve that Lord Harrow, who feared nothing in the world but draughts, beheld a lady upon his stair. "Who goes there!" he cried. "On my stair! At this hour! In grey!"
- `P.2` *II. The candle:* She made no answer. The candle in his hand leaned over towards her, as candles will towards an open window. There was no open window. Harrow was extremely angry, for he had paid a great deal for his windows.
- `P.3` *III. The answer:* "I am not dead, my lord," said the lady at last. "I am only late." "For what, madam?" "For dinner," said she. "In the year 1791."
- `P.4` *IV. The household:* The cook gave notice. The butler gave notice. The cat, who had known her from the beginning, gave nothing away.
- `P.5` *V. The portrait:* In the long gallery there hung a great gold frame, and in it was painted an empty chair. Harrow had always taken it for a picture of a chair.
- `P.6` *VI. The steps:* Every night she stood one step higher. There were thirty-one steps to his door. Harrow counted them, and then he counted the days of the month, and then he sent for a locksmith.
- `P.7` *VII. The locksmith:* The locksmith looked at the door, at the stair, and at the lady. "It is not that she cannot get in, sir," he said, and took his hat off. "It is that nobody has asked her."
- `P.8` *VIII. The thirtieth night:* On the thirtieth night Harrow sat down on the step below hers. He had brought two plates of soup. They did not speak. One of the plates was still full in the morning, and still warm.
- `P.9` *IX. The door:* "There is one step left, my lord," she said. "I know," said Harrow. "I have had it counted." And he laid his hand upon the door.
- `P.10` *X. The last page:* "If you open that," said the lady, "you must let the morning in as well." He opened it. And in the long gallery somebody was sitting on the chair, and looked as if she had only just sat down. THE END.
- `P.11` *All ten. I read it from the beginning. It is a very silly book, and I have to sit down for a moment.*

---

## The eight moths

> Only after dark: they sit on the posts of the lamps. She looks at each one, and it flies off round the light. What is said about them is true.

- `M.0` *Something is sitting on the lamp post and holding on to the light with all six feet. I go close. It lets me.*
- `M.1` *Death's-head hawkmoth:* She has a skull on her back and squeaks like a mouse when she is annoyed. At night she walks into beehives and drinks the honey, and the bees let her.
- `M.2` *Peppered moth:* A hundred years ago nearly all of them were white. Then came the chimneys. In the great factory towns nearly all of them are black now. Nobody painted them.
- `M.3` *Garden tiger:* Brown and white lace on top, and underneath bright orange with blue spots. That is not vanity. It says that she tastes horrible.
- `M.4` *Swallow-tailed moth:* Pale yellow, with two little points, like a love letter that somebody has folded wrongly. She flies for a few weeks in high summer. This one has not looked at the calendar.
- `M.5` *Burnished brass:* Two patches of brass on every wing, and no metal in them. It is only the way the scales lie. If they lay differently she would be brown.
- `M.6` *Clothes moth:* The only one who does not come to the light. She runs from it. She has never eaten a coat in her life either, she cannot eat at all. It was the children.
- `M.7` *Silver Y:* She has a letter on each wing, in silver, and she cannot read it. Every year thousands of them fly in over the sea, in the dark, without a lighthouse.
- `M.8` *Old lady:* That is really her name, because of the pattern, which is like a grandmother's shawl. By day she sleeps in sheds. She does not care for lamps, but she would do anything for fruit that has gone off.
- `M.9` *Eight. I had always thought that the night was empty and that I was alone in it.*

---

## The nine tin soldiers

> As long as a finger, painted red and blue. They stand where they were dropped and keep looking straight ahead.

- `S.0` *A tin soldier, as long as my finger, at attention. Nobody has told him that he may stand down.*
- `S.1` *The sentry:* He has guarded a wall in the passage since Saturday. Nothing has got past him, except the whole city.
- `S.2` *The deserter:* He had got as far as the cab stand. He had no money for the fare.
- `S.3` *The bather:* On the edge of the canal, with his boots on. He had thought better of it.
- `S.4` *The scholar:* Among the second-hand books, with his nose against a dictionary. He had come as far as "Attack".
- `S.5` *The mountaineer:* On the rim of the trough by the pump. For a man of his size that is the north face.
- `S.6` *The quartermaster:* Between two loaves on the baker's table, and white with flour up to the belt. He will not say how it happened.
- `S.7` *The believer:* On the lowest step of the church. He had been trying since Saturday to get up on to the second one.
- `S.8` *The gardener:* In the planter in front of the bakery, up to his knees in earth. He was holding his rifle like a rake.
- `S.9` *The sailor:* On a mooring post in the harbor, face to the sea. How he got there he does not say. One can see that it was not easy.
- `S.10` *Nine men. I have never been in command of anything before.*

---

## The seven cats

- `K.1` *A cat. I blink at him, slowly. He thinks about it, and blinks back. That is how they say that they will not kill you today.*
- `K.2` *Another one. We blink. It is all very correct.*
- *FIGHT:*
  - `K.3` *He pushes his head into my hand as if it were something he had lent me.*
- *EMBRACE:*
  - `K.4` *He makes himself twice as big and says one word, and then there is no cat here.*
- `K.5` *Seven. I have met them all now. I have the feeling that there will be a meeting about it.*

---

## The cab

- `C.1` **CABMAN:** The harbour? Not by daylight, and not today. Come back when you have a reason to go there.
- `C.2` **CABMAN:** Where to, miss?
- `C.3` **[ To the harbour ]**
- `C.4` **[ To the market ]**
- `C.5` **[ Nowhere, thank you ]**
- `C.6` **CABMAN:** Mind the step. She knows the way, I only hold the strings.

---

## Small words

### The errands (the notebook, page "The city")

- `Y.1` *Title:* Three letters without an address
- `Y.2` *Title:* Three lamps out
- `Y.3` *Title:* Duke
- `Y.4` *Title:* The organ's lost notes
- `Y.5` *Title:* Flour after dark
- `Y.6` *Letters:* One is for the man who turns music by hand, one for her who sells what will be dead by Thursday, one for whoever is on time when nobody else is.
- `Y.7` *Letters, done:* Soup, a proposal, and a clock that is four minutes fast.
- `Y.8` *Lamps:* Light the three dead lamps on the market square with his pole.
- `Y.9` *Lamps, then:* Bring the lamplighter his pole.
- `Y.10` *Lamps, done, lit:* The square is light again. All of it.
- `Y.11` *Lamps, done, dark:* The square is light again. All but one lamp, which never works.
- `Y.12` *Duke:* A grey dog. He eats candles. The churchyard is at the other end of my street.
- `Y.13` *Duke, then:* Bring him back to the boy by the pump.
- `Y.14` *Duke, done:* He stinks of wax and he is home.
- `Y.15` *Organ:* Find the three leaves of music: by the clock tower, in the market hall, on the quay.
- `Y.16` *Organ, then:* Bring the leaves to the organ-grinder.
- `Y.17` *Organ, done:* She has two tunes again.
- `Y.18` *Flour:* Watch the grain dealer's last sack after dark.
- `Y.19` *Flour, then:* Tell the grain dealer.
- `Y.20` *Flour, done:* One loaf a night.

### Said on the market

- `Y.21` *The gate:* The gate to the market is shut for the night.
- `Y.22` **ORGAN-GRINDER:** She is older than I am and she has better breath.
- `Y.23` **FLOWER SELLER:** Take the ones that are still shut. You will have more of them.
- `Y.24` **LAMPLIGHTER:** Electric, they say. It does not hiss. How would you know that it is there?
- `Y.25` **BOY:** He is not lost now. He is only resting.
- `Y.26` **GRAIN DEALER:** Flour, oats, barley. All of it was grass once, and so were we.
- `Y.27` **BAKER:** Yesterday's is half the price and has twice the chewing in it.
- `Y.28` **BOOKSELLER:** They are all read. That is how you know that they work.
- `Y.29` **PAPER BOY:** Courier! Seven for the light, seven against! Read who sat in the dark!
- `Y.30` **WOMAN WITH THE PAPER:** The canal was cleaner when we had cholera. People took more care.
- `Y.31` *The tower door:* The tower door. A clock is walking up and down behind it.
- `Y.32` *The notice board, afterwards:* Rooms to let. Honest hands wanted. A dog has been found.
- `Y.33` **LAMPLIGHTER:** Come back when it is dark. By day they are only posts.
- `Y.34` *The cigar shop:* The blind is down, and there is no light behind it.
- `Y.35` **MAN ON THE BENCH:** Good night, miss.
- `Y.36` *Her bed, once the story lets her:* My bed. The one thing in this house that never asks me anything.
- `Y.37` **[ Sleep until it is dark ]**
- `Y.38` **[ Sleep until it is light ]**
- `Y.39` **[ Not now ]**
- `Y.40` *Duke, on the way:* He trots behind me and leaves a trail of wax.
- `Y.41` *Her own street, by day, at the end of part three:* The street goes on as if nothing had happened. I suppose that is what streets are for.

### The six new errands and the finds (test 4)

- `Y.42` *Title:* The regiment
- `Y.43` *Title:* Eight seconds
- `Y.44` *Title:* The stone with two sleeves
- `Y.45` *Title:* The prompter
- `Y.46` *Title:* The crate that ticks
- `Y.47` *Title:* What comes to the light
- `Y.48` *Regiment:* Nine tin soldiers have been lost all over the city. One of them has even got as far as the harbor.
- `Y.49` *Regiment, then:* Bring the nine soldiers to the toy maker.
- `Y.50` *Regiment, done:* They stand in the window again, and fall over at the same time.
- `Y.51` *Eight seconds:* Three plates: something that is never late, something that is patient, something so tall that nobody looks at it any more.
- `Y.52` *Eight seconds, then:* Bring the plates to the photographer.
- `Y.53` *Eight seconds, done:* Three small brown pictures of an almost honest city.
- `Y.54` *Stone:* He hated the sea. He finished everything he had begun. He held her hand for fifty-one years.
- `Y.55` *Stone, done:* Lace on one sleeve, a button on the other.
- `Y.56` *Prompter:* The Theatre Royal, every night after dark. It helps to have read "The Grey Lady": pages one, three and seven.
- `Y.57` *Prompter, done, all right:* Three out of three, and nobody saw me.
- `Y.58` *Prompter, done, funny:* It has never been so funny.
- `Y.59` *Crate:* One of the crates on the harbor quay is ticking. After dark it is quiet enough to hear which.
- `Y.60` *Crate, done:* It was a bird. A big one.
- `Y.61` *Moths:* Eight kinds, after dark. Most of them sit on the lamp posts. One prefers the tailor, one the apples, and one has just come in over the sea.
- `Y.62` *Moths, then:* Tell the night-watchman about all eight.
- `Y.63` *Moths, done:* They steer by the moon, and we have hung up all these others.
- `Y.64` **TOY MAKER:** They are standing. Do not breathe on them, please.
- `Y.65` **PHOTOGRAPHER:** Eight seconds, sir! Eight! ... Now he has a second head.
- `Y.66` **WIDOW:** I am telling him what the bread costs. He does not believe it.
- `Y.67` **STAGE MANAGER:** Tonight she got as far as the thirtieth step before somebody sneezed.
- `Y.68` **DOCKER:** I have hung him up at home. He is wrong every hour, and always so cheerful about it.
- `Y.69` **NIGHT-WATCHMAN:** Good night, miss. Mind the brown one, she is new.
- `Y.70` *The churchyard stones, when nobody has asked:* The names are gone. What is carved over them has stayed.
- `Y.71` *Looked at a moth again:* She is still going round. It must be a very interesting lamp.
- `Y.72` *Her shelf at home, the first find:* I put it where I can see it from the bed.

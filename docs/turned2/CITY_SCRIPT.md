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

### The people of the city (test 5)

Everybody has a home, a place of work, hours, and somewhere they go besides (turned2_folk_data.gd is the register). All of these are my picks; strike what you do not like.

- `H.1` *A place that is shut:* Shut. The card in the window says from %s to %s.
- `H.2` *The same, on a Sunday:* Shut. It is Sunday, and the whole city is pretending to rest.
- `H.3` *Nobody at home, they are at work:* Nobody at home. They have work to go to.
- `H.4` *Everybody asleep:* Nothing stirs. They are asleep in there.
- `H.5` *Out walking:* Nobody comes to the door. Somebody has taken a coat and gone out.
- `H.6` *A house where nobody lives any more:* Nobody has opened this door for a long time.
- `H.7` *At church:* Nobody. They will be at church.
- `H.8` *A shopkeeper, closing:* We are shutting now, miss. Mind the step.
- `H.9` *Somebody at home who has to go to work:* I have to be off now. Come, I will see you to the door.
- `H.10` *Somebody at home who goes to bed:* It is late, miss. This house goes to bed now.
- `H.11` *Before the church, on the road of the three:* Not today.
- `H.12` *The foundry door:* Heat comes through the door, and a hammer that never misses a beat. They would not hear me.
- `H.13` *The door of the match works:* It smells of sulfur. A hundred hands at work in there, and not one voice.
- `H.14` *A factory, shut:* The gate is shut. The fires are banked until the morning.
- `H.15` *Somebody asleep in a chair:* Asleep. The breath goes in and out like a small tide.
- `H.16` *The covered way, while the story still needs her:* The gate is shut. A card hangs on it: "Works Road. Closed until further notice."
- `H.17` *The hunter's house, he is asleep:* He is asleep. He has earned it.
- `H.18` *The hunter's house, on the road of the three, he is out:* The lamp is out, and so is he. It is an old lock.
- `H.19` *The same, he is at home:* There is light behind the shutter, and the sound of somebody cleaning something with a cloth. I had better not knock.
- `H.20` *The house of the three, by night, on the hunter's road:* Candles behind the shutters. They are awake. Not tonight.
- `H.21` *The same by day, and somebody guards the door:* A woman in black stands by the door and does not blink. Not while she is there.
- `H.22` *The same by day, and nobody guards it:* Nobody by the door. The key is under the pot, where everybody keeps it.
- `H.23` *The house where they do their research, by night, on the hunter's road:* Locked, and there is light under the door. Somebody is reading figures aloud.
- `H.24` *The same, by day:* Locked. But the cellar window has been left off its hook, because of the smell.
- `H.25` *The same, on the road of the three:* The lock knows me by now.
- `H.26` *The house of the three, when dusk comes and she should not be in there:* The light under the shutter has gone grey. They will be up soon. Out, now.

On their way, and where several of them say the same:

- `H.40` **Somebody on the way to work:** Cannot stop, miss. I am expected.
- `H.41` **Somebody on the way to work:** If I am late again, they will name the hour after me.
- `H.42` **Somebody on the way to work:** Good morning, or whatever it is. One goes when one has to go.
- `H.43` **Somebody on the way home:** Home, miss. My feet have been there for an hour already.
- `H.44` **Somebody on the way home:** That was today. I would not have paid money for it.
- `H.45` **Somebody on the way home:** There is soup waiting for me. Do not take it personally.
- `H.46` **Somebody on the way home in the dark:** Home. And you should go home too, at this hour.
- `H.47` **Somebody on the way to church:** I am going to church. There is always room at the back.
- `H.48` **Somebody on the way to church:** It is not that I have done anything. But one likes to be seen there.
- `H.49` **Somebody on the way to the Crooked Lantern:** Only to sit where it is warm. They have a good stove.
- `H.50` **Somebody on the way to a visit:** I am expected for tea. One does not keep tea waiting.
- `H.51` **Somebody in church:** Not now, miss. I am in the middle of something with somebody who does not answer quickly.
- `H.52` **Somebody in church:** Move up, there is room. There is always room.
- `H.53` **Somebody in church:** I come for the quiet. What the others come for, I have never asked.
- `H.54` **Somebody in the bakery:** I was here first, miss. By about one minute.

At work and at home:

- `H.100` **Baker, at home:** Up at three, bread at four, the market at eight. Now I am sitting, and nobody is to say the word oven.
- `H.101` **Baker's wife, at work:** The white one is from today, the brown one is from today, and the one you are looking at is my breakfast.
- `H.102` **Baker's wife, at home:** He smells of bread even on a Sunday. One gets used to it. One even gets to like it.
- `H.103` **Gentleman of leisure, at work:** Twice round the market before luncheon. My doctor counts the steps, and I count the doctor.
- `H.104` **Gentleman of leisure, at home:** Come in, come in. Nobody ever climbs these stairs for pleasure.
- `H.105` **Milliner, at work:** A hat should arrive a moment before the person under it. That one would arrive the day before.
- `H.106` **Milliner, at home:** At home I wear no hat. You must not tell anybody.
- `H.107` **Man with a newspaper, at home:** I am reading it once more from the beginning. It is not better the second time.
- `H.108` **Paper boy, at home:** Are you a visitor? We never have one. I have to be out by seven.
- `H.109` **Editor, at work:** Is it true? Then it can go on page four.
- `H.110` **Editor, at home:** There is no news here, thank goodness. The office opens at eight.
- `H.111` **Tea merchant, at work:** One for the nerves, one for the morning, and one for visitors, so that they do not stay.
- `H.112` **Tea merchant, at home:** Sit down, please, and tell me nothing until the water boils.
- `H.113` **Bookseller, at work:** New books, miss. The old ones are sold on the market, where people know better.
- `H.114` **Bookseller, at home:** These are the ones that I did not have the heart to sell.
- `H.115` **Bookseller, at home:** At home I do not read. A baker does not dream of flour either.
- `H.116` **Toy maker, at home:** This one goes on the shelf when his paint is dry. From nine I am on the market with the others.
- `H.117` **Stage manager, at home:** By day I sleep, and by night I whisper. You will find me at the theater from seven.
- `H.118` **Baker, at home:** I say good morning four hundred times a day. At home I do not say it once.
- `H.119` **Gardener, at work:** They lean towards the light. I turn the pots a little every day, and they never notice.
- `H.120` **Gardener, at home:** Soil on the stairs again. I tell them that it is clean dirt, and they hand me the broom.
- `H.121` **Lady with a list, at work:** Three shops, and not one lemon. What is the world coming to?
- `H.122` **Lady with a list, at home:** I have put everything away. Now I only need to remember where.
- `H.123` **Pawnbroker, at work:** I keep things for people until they can afford to remember them.
- `H.124` **Pawnbroker, at home:** No business at home. From nine, please, and with the thing in your hand.
- `H.125` **Healer, at work:** Something for sleep, or something against it? I have both, and they look alike.
- `H.126` **Healer, at home:** Sit down. You look as if somebody had drawn you in pencil. I am in my shop from eight.
- `H.127` **Maid, at work:** She wants the newspaper ironed, so that the news does not come off on her gloves.
- `H.128` **Maid, at home:** This is my own half hour. I spend it in a chair that I need not dust.
- `H.129` **Nursemaid, at work:** The children are with their grandmother today. I walk the round all the same.
- `H.130` **Nursemaid, at home:** Quiet, is it not? One can hear oneself get older.
- `H.131` **Tavernkeep, at work:** Keep your scarf up and your hands on the table, and we two will get along.
- `H.132` **Tavernkeep, at home:** I sleep until noon, miss. The house opens at five, and then I stand until three.
- `H.133` **Seamstress, at work:** I sew all day. In here my hands may lie down.
- `H.134` **Seamstress, at home:** My own mending is always the last on the pile.
- `H.135` **Tailor, at work:** Shoulders tell me everything. Yours have been carrying something.
- `H.136` **Tailor, at home:** Do not look at my elbows. The tailor's own coat is always the worst in the street.
- `H.137` **Man without a trade, at work:** I had a trade once. Now I have a bench, and it is the better company.
- `H.138` **Man without a trade, at home:** It is not much. But it has a door, and that is the main thing about a room.
- `H.139` **Clockmaker, at work:** The tower is four minutes fast. I have written to them about it, every spring, for eleven years.
- `H.140` **Clockmaker, at home:** You hear them? Eleven clocks, and no two agree. I could not sleep without the argument.
- `H.141` **Coachman, at home:** She has had her bran, and I have had my soup. From six we stand on the corner again.
- `H.142` **Lodger, at work:** My room has one chair and no fire. The street has company.
- `H.143` **Lodger, at home:** You have found me at home. It does not happen often. It is not a good chair.
- `H.144` **Clerk, at work:** The doors are open until eight. So, I am sorry to say, is the roof.
- `H.145` **Clerk, at home:** The church keys hang on that nail. I look at them all evening. It is a habit, not a doubt.
- `H.146` **Lady of the tea room, at work:** Scones until four. After four, only what people say about each other.
- `H.147` **Lady of the tea room, at home:** At home I drink water. You would too.
- `H.148` **Widow, at home:** That is his chair. Sit in it, please. It should not get out of the habit.
- `H.149` **Gentleman, at work:** Good day. I walk here so that people may see that I have nothing to do.
- `H.150` **Gentleman, at home:** I was just about to go out. I am always just about to go out.
- `H.151` **Governess, at work:** My pupils have a cold, and I have the afternoon. It is a fair exchange.
- `H.152` **Governess, at home:** In this room nobody is corrected. It is my only rule.
- `H.153` **Lady in black, at work:** Nine times round the square make a mile, and a mile makes a morning.
- `H.154` **Lady in black, at home:** The curtains stay shut until spring. Then we shall see.
- `H.155` **Florist, at work:** Roses for the living, lilies for the others. Nobody mixes them up twice.
- `H.156` **Florist, at home:** There are no flowers in this house. One has to be able to stop.
- `H.157` **Postman, at work:** Nothing for your door today, miss. They say it is the cheapest kind of news.
- `H.158` **Postman, at home:** I bring letters to the whole street. Nobody has ever sent one here.
- `H.159` **Constable, at work:** Move along, miss. Or stand still, if you like. Only do it under a lamp.
- `H.160` **Constable, at home:** The boots are off, miss. Whatever it is, the other one is on the beat.
- `H.161` **Organ-grinder, at home:** The organ sleeps downstairs. Stairs are the only thing that she cannot manage.
- `H.162` **Flower seller, at home:** The ones that nobody bought stand here. So I have the finest room in the house.
- `H.163` **Photographer, at home:** Not that curtain, please! There is a bridal couple behind it, and they are not dry yet.
- `H.164` **Lamplighter, at home:** At home I leave the lamp off. It is a holiday for both of us.
- `H.165` **Boy, at home:** He may sleep at the foot of the bed. That was the condition. His, not mine.
- `H.166` **Boy, at home:** That is his blanket. Nobody is allowed to fold it.
- `H.167` **Woman with the paper, at home:** I save the last page for the evening. It is only the ships, but they all have somewhere to go.
- `H.168` **Messenger, at work:** Four letters, one parcel, and a song that I am not to sing in the street.
- `H.169` **Messenger, at home:** Fourteen streets a day. And at home they send me up to the neighbor, because it is only one floor.
- `H.170` **Grain dealer, at home:** I live above the flour. In winter I am white when I come home, and in summer too.
- `H.171` **Cabman, at home:** He has it by day and I have it by night. In eleven years that bed has never once been cold.
- `H.172` **Night-watchman, at home:** All night I am awake for other people. Now the street is awake for me.
- `H.173` **Man on the bench, at work:** I like it here when the looms are running. It sounds like rain that one need not mind.
- `H.174` **Man on the bench, at home:** There is a bed for me here, behind the stove. I still go to the bench. But now I go because I like it.
- `H.175` **Small thief, at work:** This sack has a hole, and I am paid to sew it up. Honest work. It is very slow.
- `H.176` **Small thief, at home:** Grandmother says that I am to ask whether you want tea. We have water.
- `H.177` **Gatekeeper, at work:** In by seven, out by six. I only open. What goes on behind me is none of my business.
- `H.178` **Gatekeeper, at home:** This is my gate too. Only smaller, and with curtains.
- `H.179` **Overseer, at work:** Six hundred spindles, and I can hear the one that is wrong.
- `H.180` **Overseer, at home:** It is so quiet here that I can hear my own watch. I do not care for it.
- `H.181` **Weaver, at work:** One learns to read lips in here. That is why we all laugh at the same time.
- `H.182` **Weaver, at home:** Speak up, please. I stand between two looms from seven to six.
- `H.183` **Young weaver, at work:** At home I go on hearing the looms until ten. After ten I hear that they have stopped.
- `H.184` **Young weaver, at home:** We take turns at the stove. Today I am the one who is warm.
- `H.185` **Old weaver, at work:** Thirty years at this loom. It limps on the left, and so do I.
- `H.186` **Old weaver, at home:** My mother wove, and I weave, and the cat is called Shuttle.
- `H.187` **Foundryman, at work:** Bread, an onion, and air that no furnace has breathed first.
- `H.188` **Foundryman, at home:** I wash twice, and still the towel knows what I do for a living.
- `H.189` **Foundryman, at home:** The cup is not hot, miss. I only hold it like that.
- `H.190` **Match girl, at work:** Twelve hours of little sticks. At night I dream that I am one of them, and somebody is looking for a light.
- `H.191` **Match girl, at home:** We do not light matches at home. We know how they are made.
- `H.192` **Match girl, at home:** She sings when she thinks that I am asleep. I let her think so.
- `H.193` **Foundryman's wife, at work:** He eats at noon sharp. If the whistle goes and there is no basket, he looks at the gate like a dog.
- `H.194` **Foundryman's wife, at home:** Mind the line, it is all his shirts. I have been washing the foundry out of them since Monday.
- `H.195` **Porter, at work:** Mind your toes. She pulls to the left when she is empty.
- `H.196` **Porter, at home:** The barrow stays on the stairs. She is the only one in this house who never complains.
- `H.197` **Grandmother, at home:** Come closer, child. I only see what is near. It has its advantages.
- `H.198` **Pensioner, at work:** I was at the mill for forty years. Now I sit here and watch it get on without me.
- `H.199` **Pensioner, at home:** The kettle has a chair of its own here. We are two old gentlemen.
- `H.200` **Librarian, at work:** You may read whatever you like. You may only not be heard doing it.
- `H.201` **Librarian, at home:** At home I fold down the corners. Now you know the worst about me.
- `H.202` **Scholar, at work:** I came in for one footnote. That was in March.
- `H.203` **Scholar, at home:** My book is nearly finished. It has been nearly finished since I had hair.
- `H.204` **Chemist, at work:** Please do not touch the blue one. Nor the one that was blue this morning.
- `H.205` **Chemist, at home:** I cook as well. It is the same thing, except that one is allowed to eat it.
- `H.206` **Assistant, at work:** I wash the glasses. One day I shall be allowed to make them dirty.
- `H.207` **Assistant, at home:** My hands smell of vinegar until Sunday. Then they smell of soap, and then it is Monday.
- `H.208` **Doctor, at work:** Air, broth, and nobody who asks how they slept. It is nearly all that I can do, and it is not little.
- `H.209` **Doctor, at home:** If it bleeds, sit down. If it only hurts, sit down as well, and we will have tea.
- `H.210` **Nurse, at work:** Softly, please. Two of them have only just found the way to sleep.
- `H.211` **Nurse, at home:** Twelve hours on my feet, and now I am sitting. Please do not ask me for a glass of water.
- `H.212` **Night nurse, at work:** At night they ask me what the time is. I always say that it is nearly morning.
- `H.213` **Night nurse, at home:** The night is mine and the day is hers. We leave each other notes by the kettle.
- `H.214` **Patient, at work:** They put my chair where the sun comes in. It is the best medicine that I have had.
- `H.215` **Patient, at work:** I count the chimneys. Yesterday there were nine. One of them must have got better.
- `H.216` **Husband, at work:** We have walked round this square ever since we were married. We have nearly got to the end of it.
- `H.217` **Husband, at home:** My left shoe lets the rain in. Otherwise we are very well.
- `H.218` **Wife, at work:** He talks about the weather, and I agree with it. It has held us together for nineteen years.
- `H.219` **Wife, at home:** He is telling me about the square again. I was there.
- `H.220` **Second violin, at work:** The second violin does the same work as the first. He is only thanked later.
- `H.221` **Second violin, at home:** From the ninth bar on it is really quite good. The neighbors only ever hear the first eight.
- `H.222` **Colonel, at work:** In my day we stood straighter. In my day, of course, we were younger.
- `H.223` **Colonel, at home:** Sit where you can see the door. I always do.
- `H.224` **Student, at work:** I have an examination on Thursday. I have been having it for three years.
- `H.225` **Student, at home:** Everything on this bed is in order. Please do not sit on the Romans.
- `H.226` **Woman by the door, at work:** Nobody is at home. Nobody is ever at home. Good day.
- `H.227` **Woman by the door, at home:** We look after some people who cannot go out by day. Somebody must.
- `H.228` **Woman by the door, at work:** They are asleep, miss. Go in softly.
- `H.229` **Doorkeeper, at work:** This is a private house, miss. It has private evenings.
- `H.230` **Doorkeeper, at home:** There is always a lamp lit here. It is not for us.
- `H.231` **Doorkeeper, at work:** They are at work downstairs. Mind the third step, it tells on people.
- `H.232` **Quiet reader, at work:** I look things up for other people. I do not ask what for. That was the condition.
- `H.233` **Quiet reader, at home:** I was never expected anywhere before. Now I am.
- `H.234` **Quiet maid, at home:** They say please and thank you. You would be surprised how few people do.
- `H.235` **Woman with a parasol, at work:** You see? The evening has the better light. Nobody squints.
- `H.236` **Woman with a parasol, at home:** Shut the door, dear. The evening is still a little bright.
- `H.237` **Thin gentleman, at work:** Do not mind the notes. I write everything down. At my age there is so much of it.
- `H.238` **Thin gentleman, at home:** Every visitor goes into the notebook. You are page eleven.
- `H.239` **Woman in grey, at work:** Sit, if you like. It is only counting. One gets fond of it.
- `H.240` **Woman in grey, at home:** This is the good chair. It faces the wall.
- `H.241` **Old soldier, at work:** Every night the same round. It is not because of the enemy any more. It is because of the legs.
- `H.242` **Old soldier, at home:** I do not sleep well by day. The birds are so loud about it.
- `H.243` **Man with the silver watch, at work:** You walk too loudly for somebody who has nothing to hide. Good. Keep it that way.
- `H.244` **Man with the silver watch, at home:** There are two beds. I still make both of them.
- `H.245` **Docker, at home:** By night I watch crates, and by day I watch the ceiling. The ceiling is the easier post.
- `H.246` **Docker, at work:** It is always the same plank. I think that it likes the attention.
- `H.247` **Docker, at home:** Three of us and one window. We take turns at looking out.
- `H.248` **Docker, at work:** Coal in, coal out. The ships change. The coal never does.
- `H.249` **Docker, at home:** At home I do not carry anything. Not even a tune.

What the houses are called:

- `H.300` *House:* The library
- `H.301` *House:* The chemical institute
- `H.302` *House:* The sanatorium
- `H.303` *House:* The weaving mill
- `H.304` *House:* The house with two beds
- `H.305` *House:* The shuttered house
- `H.306` *House:* The cellar with the lamp
- `H.307` *House:* The house of the doorkeepers
- `H.308` *House:* The works quarter
- `H.309` *House:* The editor's house
- `H.310` *House:* The baker's house
- `H.311` *House:* The clockmaker's house
- `H.312` *House:* The bookseller's house
- `H.313` *House:* The gardener's house
- `H.314` *House:* The healer's house
- `H.315` *House:* The tavernkeep's house
- `H.316` *House:* The tailor's house
- `H.317` *House:* The clerk's house
- `H.318` *House:* Over the tea room
- `H.319` *House:* Over the flower shop
- `H.320` *House:* The constables' lodgings
- `H.321` *House:* The widow's house
- `H.322` *House:* A gentleman's house
- `H.323` *House:* The house with the curtains shut
- `H.324` *House:* The flower seller's house
- `H.325` *House:* The lamplighter's house
- `H.326` *House:* Over the flour
- `H.327` *House:* The cabmen's house
- `H.328` *House:* The old weaver's house
- `H.329` *House:* The overseer's house
- `H.330` *House:* The gate lodge
- `H.331` *House:* Mill Street, number one
- `H.332` *House:* Mill Street, number two
- `H.333` *House:* Mill Street, number three
- `H.334` *House:* Mill Street, number four
- `H.335` *House:* Mill Street, number five
- `H.336` *House:* The librarian's house
- `H.337` *House:* The chemist's house
- `H.338` *House:* The doctor's house
- `H.339` *House:* The nurses' house
- `H.340` *House:* A married couple's house
- `H.341` *House:* Rooms with a lamp in the window
- `H.342` *House:* The student's lodgings
- `H.343` *House:* The colonel's house
- `H.344` *House:* The dockers' house

- `H.27` *The cellar where they do their research, by day on the hunter's road, when evening comes:* Steps on the cellar stairs. Somebody is early. Out, now.
- `H.28` *A house at night on the road of the three, where she has been let in before:* They are asleep. I know which board creaks.
- `H.29` *The hunter's house, on the road of the three, when it gets light:* It is getting light. He will be on his way home. Out, now.
- `H.30` *The door of somebody who died of it:* A ribbon of black crepe on the knocker. Nobody lives here any more.

### Things to look at in the new houses (test 5)

- `H.400` *Library, the book on the stand:* A card says "Do not turn the page." Somebody has turned it, and turned it back. The crease gives it away.
- `H.401` *Library, the stair:* Up to the gallery, and roped off. "Staff only." By the dust on the rope, the staff do not go either.
- `H.402` *Institute, the board:* The same ring, drawn over and over. Six corners. In the last one it closes, and next to it stands: "At last."
- `H.403` *Sanatorium, the card at a bed:* "Cannot bear the light. Cause: nerves. Treatment: curtains." Somebody has underlined the curtains.
- `H.404` *Mill, a loom:* Somebody has tied a ribbon to this one, so that she finds her own again in the morning. They all look alike.
- `H.405` *The hunter's wall:* The whole city, full of pins. Silver, garlic, a crossbow. And a book of names. I do not look for mine.
- `H.406` *The hunter's house, the second bed:* Two beds. One has been slept in. The other has been made ever since, and the fold is still sharp.
- `H.407` *The house of the three, the portraits:* Portraits. Every face has been scratched out. Only the names are left, on brass, and somebody polishes them.
- `H.408` *The house of the three, the table:* A table for a whole family. A few of the chairs are used. On the others the dust is as thick as felt.
- `H.409` *The research cellar, the tree:* A family tree, longer than the wall. One name is ringed in red. The ink has run, and I cannot make it out.
- `H.410` *The research cellar, the glasses:* Blood in glass, row upon row, with dates on it. Most of it has gone brown. Whatever they are looking for, they have not found it yet.
- `H.411` *The devotees' house, the letters:* The same letter, over and over, in the same hand, on good paper. The ones that failed lie on the floor.
- `H.412` *The devotees' house, the picture:* A picture under a veil. Candles, a dish, a stool to kneel on. The dish has been filled this morning.

### Feeding on strangers, on the road of the three (test 5)

- `H.420` *She, when half her blood is gone:* The thirst again. It had only gone for a walk.
- `H.421` *She, a moment later:* Somebody who walks alone. From behind, and nobody looking. God help me, I have begun to think like them.
- `H.422` *She, as she begins:* Only a little. It is warm. It is so warm.
- `H.423` *She, a few seconds later:* A heart. It knocks like somebody who wants to come in.
- `H.424` *She, later still:* Slower now. That is enough. That is enough.
- `H.425` *She, almost too late:* Stop. Stop!
- `H.426` *She has let go in time:* I have let go. Still breathing. Still breathing.
- `H.427` *She, a moment later:* Tomorrow it will have been a dizzy spell. Nobody believes a neck.
- `H.428` **Whoever it was, coming round:** Forgive me, miss. I must have gone quite faint. Was I saying something?
- `H.429` *She has not let go in time:* It is quiet. Nothing knocks any more.
- `H.430` *She, a moment later:* Somewhere somebody will lay the table tonight, and wait.
- `H.431` **Somebody who finds the body:** Good God. Here! Somebody! There is somebody lying here!
- `H.432` **Somebody who has heard her behind them:** Is somebody there? Oh. You gave me a turn, miss.
- `H.433` **Somebody who has seen it:** What are you doing there? Help! Constable!
- `H.434` *She, seen:* They have seen my face. It will be a day before it blurs.
- `H.435` **Constable:** You there! Stand still!
- `H.436` *She has got away from him:* Nobody behind me any more. But they will go on looking.
- `H.437` *She has been caught, and wakes up in her house:* A hand on my collar, a lantern in my face. I tore myself loose. It cost me blood, and hours I cannot account for.
- `H.438` *Nobody looks for her any more:* The constables nod to me again. Faces do not keep for long in this city.
- `H.439` **Somebody on the way, after a death:** Have you heard? Found by a wall, white as paper. I walk in the middle of the street now.
- `H.440` **Paper boy, after a death:** Courier! White as paper by the wall! Doctors at a loss! Read it before dark!

### The animals (test 5)

- `H.441` *She has caught a rat:* I am not going to think about it. It was warm, and it was quick.
- `H.442` *She strokes a dog:* He leans his whole weight on my hand.
- `H.443` *A dog growls at her, on the road of the three:* He knows. They always know first.
- `H.444` *She strokes a dog:* Cold nose, warm ears. Good dog.
- `H.445` *She strokes a dog:* He looks at me as if I had bread. I expect he looks at everyone like that.

## The bigger city (PACK 6)

Two new quarters (the cathedral hill, the station), the sewer under all of them, 50 more people, the return of the dead after three days, and five places to sleep for her on the road of the three. All of these are my picks; strike what you do not like.

- `V.1` *The gate to the station, while the story still needs her:* The gate is shut. A card hangs on it: "Station Road. Closed until further notice."
- `V.2` *The gates to the hill, while the story still needs her:* The gate is shut. A card hangs on it: "Cathedral Hill. Closed until further notice."
- `V.3` *The cathedral door:* Locked. Somebody has pushed a coin under the door, and somebody has pushed it back.
- `V.4` *The archive door:* A brass plate: "Archive of the Chapter. By appointment." The last name in the book is from the year before last.
- `V.5` *The door of the bell tower:* The bell tower. They have tied the rope up high, out of anybody's reach.
- `V.6` *The station door:* The booking hall is shut. On the board every train is on time, and none of them has a number.
- `V.7` *The first time under the city:* Another city, under the whole of the first one. It smells of old rain.
- `V.8` *A moment later, if the sun is up and hurts her:* And no sun. I could cross the whole city down here at noon.
- `V.10` *The first time she sees the marks, on the road of the three:* I see it now without wanting to. A red drop over those I could take. A gold star over those I still need.
- `V.11` *She stands behind somebody of the story, thirsty:* Not that one. I still need them.
- `V.12` **Somebody who died of her, and is back after three days:** Three days I lay there, miss. They had already ordered the ham. And then I was hungry.
- `V.13` *She, a moment later:* I heard that heart stop. This city does not keep its dead for long.
- `V.20` *A shelter, on the hunter's road:* I have a bed of my own, with a window. I mean to keep it.
- `V.21` *The crypt, the first time:* A stone coffin, and nobody in it. I lay down to see. It fits.
- `V.22` *The shut house, the first time:* Boards on every window, and a four-poster upstairs in the dust. Somebody meant to come back.
- `V.23` *The dry room in the sewer, the first time:* A dry room, a bed, a curtain. Somebody hid here before me. They left the candles.
- `V.24` *The sleeping car, the first time:* First class. It has not gone anywhere in years. That suits me.
- `V.25` *The warehouse loft, the first time:* A loft over the water, sacks to lie on, and a hook for the coat. It smells of tea and tar.
- `V.26` *Any of them, when she comes to lie down:* Nobody knows that I am here. I can shut my eyes.
- `V.28` *After a sleep in the crypt (for a day the sun burns her only half as much):* The cold of the stone has gone into me. Let the sun try today.
- `V.29` *After a sleep in the shut house (nobody looks for her any more):* They will have knocked at every door but this one. By now they have given me up.
- `V.30` *After a sleep under the city (the rats: a quarter of her Blood):* The rats came while I slept. Fewer of them went away again.
- `V.31` *After a sleep in the sleeping car (for a day a constable knows her only from close by):* Water, a comb, a mirror with nobody in it. I look like somebody with a ticket. No constable looks twice at that.
- `V.32` *After a sleep in the loft (for a day nobody hears her walk up behind them):* All day the water under the boards. It has taught my feet to be quiet.
- `V.33` *When she comes to in her shelter after the sun has had her:* I do not know how I got here. My hands are black from the walls I held on to.
- `V.27` *After she has slept there for the first time:* If it goes badly out there, this is where I will crawl back to.

The new people, at work and at home:

- `V.100` **Candle-maker, at work:** Beeswax for the altar, tallow for the stairs. God can smell the difference, and so can the landlady.
- `V.101` **Candle-maker, at home:** At home we sit in the dark. I have seen enough candles by evening.
- `V.102` **Candle-maker's wife, at work:** He makes the light and I carry it round. Nobody has ever asked me to come in with it.
- `V.103` **Candle-maker's wife, at home:** Mind the wicks, miss. They dry on every chair we own.
- `V.104` **Bell-ringer, at work:** They have tied my rope up. So I stand here at the hour and do it in my head.
- `V.105` **Bell-ringer, at home:** You will have to speak up. It is twelve o'clock in there all day.
- `V.106` **Choirmaster, at work:** Eleven voices, and a cathedral that is shut. We practice the rests.
- `V.107` **Choirmaster, at home:** The neighbor knocks on the wall whenever I hum. In three-four time, at least.
- `V.108` **Pilgrim, at work:** Three hundred miles on foot, and the door is shut. I am not angry. I am only waiting louder.
- `V.109` **Pilgrim, at home:** They let me have the bed by the chimney. The chimney has not been lit, but it is the thought.
- `V.110` **Copyist, at work:** I copy what the archive lends me. Since last winter it lends me only the covers.
- `V.111` **Copyist, at home:** Do not lean on that page. It is the year 1611, and it is still wet.
- `V.112` **Glazier, at work:** I put the saints back after every hail. Last time I had a hand left over.
- `V.113` **Glazier, at home:** All my windows are crooked. At work I look through other people's.
- `V.114` **Landlady, at work:** I have let one room to a gentleman who pays by the month and has never once used the window.
- `V.115` **Landlady, at home:** Wipe your feet, whoever you are. The stairs remember everybody.
- `V.116` **Embroiderer, at work:** Gold thread for the bishop, yellow for the canon. From the ninth row nobody knows.
- `V.117` **Embroiderer, at home:** My eyes are in the shop. At home I do everything by feel.
- `V.118` **Housekeeper, at work:** I keep house for a canon who is never in. It is the cleanest house on the hill.
- `V.119` **Housekeeper, at home:** He is not in, miss. He has not been in since October. Shall I say who called?
- `V.120` **Retired judge, at work:** I come to see how they are getting on. Some of them I sent here.
- `V.121` **Retired judge, at home:** Sit anywhere. Not there. That is where the accused sits.
- `V.122` **Piano teacher, at work:** Seven pupils, one waltz. By Friday I no longer know which of us is dancing.
- `V.123` **Piano teacher, at home:** Please do not touch the piano. It has only just stopped.
- `V.124` **Gravedigger, at work:** Six feet, whoever they were. It is the only street in the city where the houses are all one size.
- `V.125` **Gravedigger, at home:** I do not bring my work home. She made me promise.
- `V.126` **Stonecutter, at work:** By the letter, miss. People become very brief when they are in mourning.
- `V.127` **Stonecutter, at home:** That one over the stove is a mistake. They spelled it wrong, and now it is ours.
- `V.128` **Man who cannot sleep, at work:** I have counted the lamps, the steps and the saints. There is one saint too many.
- `V.129` **Man who cannot sleep, at home:** Oh, you too? Sit down. It goes faster with two.
- `V.130` **Almswoman, at work:** A room, a stove, and a bell to pull if I die. I think that is very considerate.
- `V.131` **Almswoman, at home:** You are the first this week. The others were all mice.
- `V.132` **Almsman, at work:** Once round the cloister is a hundred and four steps. It used to be ninety.
- `V.133` **Almsman, at home:** My neighbor snores through the wall. I answer. That is how we play chess.
- `V.134` **Old sailor, at work:** They gave me a room with no view of the water. That was my one condition.
- `V.135` **Old sailor, at home:** The bed does not move. I still hold on to it.
- `V.136` **Woman with the knitting, at work:** It was a sock, and then I did not stop. Nobody has come to tell me what it is now.
- `V.137` **Woman with the knitting, at home:** Lift your foot, dear. You are standing on the sleeve.
- `V.138` **Beadle, at work:** Gates at eight, lamps at nine, and at ten I knock on every door and ask whether they are asleep.
- `V.139` **Beadle, at home:** I am off duty. For all I know, you are not here.
- `V.140` **Stationmaster, at work:** No trains today. But should one come, it will find the platform swept and the clock right.
- `V.141` **Stationmaster, at home:** I had the line closed for a fortnight's repairs. That was in the spring. Nobody has written to open it.
- `V.142` **Trunk-maker, at work:** Business is good. Everybody wants to leave, and nobody can.
- `V.143` **Trunk-maker, at home:** We sleep on the big ones. The lid stays open. My wife insists.
- `V.144` **Hotel porter, at work:** Terminus Hotel, miss. People used to stay one night. Now they have their post sent here.
- `V.145` **Hotel porter, at home:** I sleep under the stairs. I can tell every guest by the third step.
- `V.146` **Stranded traveler, at work:** I am only changing trains here. I have been changing trains since March.
- `V.147` **Stranded traveler, at home:** Do not unpack for me. I am leaving in the morning. I always am.
- `V.148` **Lady with a suitcase, at work:** Somebody is meeting me. If they came while I was looking the other way, I should never forgive myself.
- `V.149` **Lady with a suitcase, at home:** The suitcase stays shut. I have forgotten what is in it, and I am rather enjoying that.
- `V.150` **Commercial traveler, at work:** Collar studs, mustache wax, and a cure for the nerves. I would take it myself, but I have read the label.
- `V.151` **Commercial traveler, at home:** A hotel room is a shop with a bed in it. What may I show you?
- `V.152` **Signalman, at work:** I have set every signal to red. It is the first time in my life that all of them agree.
- `V.153` **Signalman, at home:** Two knocks means clear. You knocked three times. I nearly stopped the kettle.
- `V.154` **Ticket clerk, at work:** I sell them single tickets. In all this time nobody has asked for a return.
- `V.155` **Ticket clerk, at home:** Window closed. Forgive me. One says it in one's sleep.
- `V.156` **Stoker, at work:** All the light in this city comes out of that door, miss. And you should see how dark it is inside.
- `V.157` **Stoker, at home:** I wash three times and the towel still knows where I work.
- `V.158` **Stoker on the night shift, at work:** If I stop shoveling, the whole city goes dark. I think of it every night, round about two.
- `V.159` **Stoker on the night shift, at home:** Draw the curtain, would you? It is the middle of my night out there.
- `V.160` **Gas collector, at work:** You pay for the light, not for what you see by it. People are always confusing the two.
- `V.161` **Gas collector, at home:** We burn candles here. I have seen the bill.
- `V.162` **Navvy, at work:** I laid that track. Forty miles of it. Now I walk along it, and it goes nowhere at my own expense.
- `V.163` **Navvy, at home:** Mind your head. I did not build this one.
- `V.164` **Cinder woman, at work:** There is half a fire left in most of it, if one is not proud.
- `V.165` **Cinder woman, at home:** Everything in here is gray, miss. But it is warm gray.
- `V.166` **Coalman, at work:** Black going up the stairs, black coming down. In this trade nobody asks how you feel.
- `V.167` **Coalman, at home:** Do not shake my hand. You would have it all week.
- `V.168` **Laundress, at work:** White sheets, next to a gasworks. I am either very brave or very stupid, and it is Monday.
- `V.169` **Laundress, at home:** Duck. That is the bishop, and he is still dripping.
- `V.170` **Engine driver, at work:** She stands in the shed, and every morning I go and tell her it will not be today.
- `V.171` **Engine driver, at home:** It is too quiet to sleep. I have asked my wife to hiss.
- `V.172` **Fortune-teller, at work:** Give me your hand. No. Take it back. That will be a penny all the same.
- `V.173` **Fortune-teller, at home:** I knew that you would come. I say that to everybody. It saves time.
- `V.174` **Wheel-tapper, at work:** I tap the wheels and listen whether they are cracked. They are all well. They only miss it.
- `V.175` **Wheel-tapper, at home:** I tapped the bed this morning. It is cracked. I said nothing to my wife.
- `V.176` **Tosher, at work:** Everything the city loses comes by here sooner or later. Spoons, mostly. Once a set of teeth, still smiling.
- `V.177` **Tosher's mate, at work:** Keep to the ledge, and when the rats run, run with them. They read the weather better than the Courier.
- `V.178` **Woman at the fire, at work:** Sit, if you like. Nobody down here asks where you come from. We can all smell it.
- `V.179` **Rat-catcher, at work:** A penny a tail from the city. So I leave them the rest of the rat. Where else would the next tails come from?
- `V.180` **Beggar, at work:** Up there I am a beggar. Down here I have a corner, a fire, and a front door that is a river.
- `V.181` **Beggar woman, at work:** People have gone missing down here. Well. People have gone missing up there, and come down here.
- `V.182` **Flusher, at work:** City Works, miss. I walk ahead of the water. It is a matter of keeping a good opinion of oneself.
- `V.183` **Man who missed his way, at work:** I was looking for the tax office. I took the second door. Is it still Tuesday?
- `V.184` **Smuggler, at work:** You have seen nothing. And if you have seen something, it was tea.
- `V.185` **Smuggler's lookout, at work:** I am the lookout. I am looking out. Do not tell him that you got this far.

What the new places are called:

- `V.300` *Place:* Cathedral Hill
- `V.301` *Place:* The station quarter
- `V.302` *Place:* The sewer
- `V.303` *Place:* The crypt
- `V.304` *Place:* The house nobody opens
- `V.305` *Place:* The sleeping car
- `V.306` *Place:* The warehouse loft
- `V.307` *House:* The candle-maker's house
- `V.308` *House:* The bell-ringer's house
- `V.309` *House:* The choirmaster's house
- `V.310` *House:* The pilgrims' house
- `V.311` *House:* The copyist's house
- `V.312` *House:* The glazier's house
- `V.313` *House:* The landlady's house
- `V.314` *House:* The embroiderer's house
- `V.315` *House:* The canon's house
- `V.316` *House:* The judge's house
- `V.317` *House:* The house with the piano
- `V.318` *House:* The gravedigger's house
- `V.319` *House:* The stonecutter's house
- `V.320` *House:* The house with the lamp lit all night
- `V.321` *House:* The almshouse, number one
- `V.322` *House:* The almshouse, number two
- `V.323` *House:* The almshouse, number three
- `V.324` *House:* The almshouse, number four
- `V.325` *House:* The beadle's house
- `V.326` *House:* The hill constable's house
- `V.327` *House:* The stationmaster's house
- `V.328` *House:* Over the trunks
- `V.329` *House:* The Terminus Hotel
- `V.330` *House:* The signalman's house
- `V.331` *House:* The ticket clerk's house
- `V.332` *House:* The stoker's house
- `V.333` *House:* The house that sleeps by day
- `V.334` *House:* The gas collector's house
- `V.335` *House:* Cinder Row, number one
- `V.336` *House:* Cinder Row, number two
- `V.337` *House:* Cinder Row, number three
- `V.338` *House:* Cinder Row, number four
- `V.339` *House:* Cinder Row, number five
- `V.340` *House:* Cinder Row, number six
- `V.341` *House:* Cinder Row, number seven
- `V.342` *House:* Cinder Row, number eight

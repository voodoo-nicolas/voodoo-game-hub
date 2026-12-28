# Turned (3D), the city: the script

The owner asked on 2026-12-28 for a better city, more quests and collectibles. **Everything in this file is my pick (nothing here is canon):** five errands in the new Market Quarter, twelve pressed flowers, eight cuttings from the Courier, seven cats, a cab to the harbour. The game's words come from this file: `python tools/turned2_script.py`.

**How to read it:** every line has a number. To change one, say for example "Q3.6: ..." or "cut Q5". *Slanted* = her thoughts, shown without a name.

**When:** the market is open from her first walk outside on Friday until somebody follows her, and again from the third part of the story on. While the story runs by night, the gate is shut. None of this has to be done for the story, and nothing here decides anything in it.

**Three of the errands know which road she is on:** the dog, the organ and the cats behave differently once she fights it or gives in.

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

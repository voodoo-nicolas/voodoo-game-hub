# IQ Test: question audit (2026-12-22)

Game id `voodoo_iq`. The server makes and scores every question; the pack only draws it. The server functions are live since 2026-12-22 (owner's OK). The pack (menus, sounds, leaving a section out, the 16 new types) is live as v25 since the same day.

## Result

- 102 question types in 9 sections, checked in English and Spanish with 5,000 questions per type and language (10,000 per type). Types with a bad question at the end: **0**.
- Typical causes before: a second option that was also right, a real word refused in Anagrams, an option that repeated the question, answers that were nearly always in the same place, and question lists of 6 to 50 items.
- Whole tests of 150 questions in one section now bring no repeat in the simulation below.
- 16 new question types, two per section (none for Intrapersonal, which only got new material).
- A section the player can't do is left out and doesn't count.

Run the check yourself: `node tools/iq_validate.mjs --n 10000 --runs 4`. A short version runs inside `python tools/hub.py test voodoo_iq`.

## Bad questions found by the validator, per section and language

Number of failures in 5,000 questions per type (an answer that is not evenly placed counts as one).

| Section | EN before | ES before | EN after | ES after |
|---|---|---|---|---|
| 1 Logical-Mathematical | 73 | 74 | 0 | 0 |
| 2 Spatial | 0 | 0 | 0 | 0 |
| 3 Linguistic | 351 | 102 | 0 | 0 |
| 4 Musical | 7 | 7 | 0 | 0 |
| 5 Naturalistic | 1 | 1 | 0 | 0 |
| 6 Bodily-Kinesthetic | 0 | 0 | 0 | 0 |
| 7 Interpersonal | 0 | 0 | 0 | 0 |
| 8 Existential | 2 | 2 | 0 | 0 |
| 9 Intrapersonal | 0 | 0 | 0 | 0 |

The first column is the same validator run on the old questions. It understates the old state: many checks (two options that both fit a sentence, a second odd one out) became possible only once each question stored its rule, so those types were rebuilt from rules instead of being counted. Old faults seen on the way:

| Section | Before | Now |
|---|---|---|
| Linguistic: Anagrams | EN 221 in 5,000 refused a real word; ES 0 against a small word list | every dictionary word with the same letters counts (EN list of 170,398 words; ES every letter order judged by a Spanish spell checker) |
| Linguistic: Analogies | EN 130, ES 102: an option repeated the question | such options are refused |
| Logical: Letter series | EN 73, ES 74: a simpler rule gave another option | a solver refuses them |
| Existential: What must follow | "none of these" was right 42 % of the time | even |
| Existential: Needed or enough? | answers 44 / 22 / 20 / 13 % | even |
| Musical: Changed note | the first note was never the answer | every note equally likely |
| Naturalistic: Food web | "stays the same" was offered and never right | a third each |

The final run also caught three rare faults that 3,000 questions per type had missed, now fixed: Missing link offered a second right compound (over + head), Same meaning could offer one word twice, and Changed note favoured the end notes.

## Inventory: every question type

"Different questions" = how many distinct ones appeared in 5,000. A number near 5,000 means the generator practically never repeats. Before / after for English / Spanish.

#### 1 Logical-Mathematical

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Number series (`series`) | typed number, exact | – | generator, 8 rule families; a solver tries every simpler rule and the item is remade if one gives another answer | 1506 / 1523 | 1819 / 1832 |
| Matrix puzzles (`matrix`) | one option | 8 | generator (shape, count, fill, size rules); 7 wrong cells change one attribute each | 4591 / 4569 | 4591 / 4569 |
| Digit memory (`digits`) | exact picks | – | random digits, forwards or backwards | 4968 / 4967 | 4968 / 4967 |
| Quick math (`arith`) | typed number, exact | – | random sums | 1844 / 1864 | 1844 / 1864 |
| Symbol sums (`symsum`) | typed number, exact | – | random equations with symbols; solved again by elimination | 4368 / 4373 | 4368 / 4373 |
| Balance scales (`scales`) | one option | 4 | random weights; wrong options are other counts, checked against the solved weights | 2822 / 2810 | 2822 / 2810 |
| Who's older? (`ordering`) | one option | 3–5 | random order of people, clues until only one order fits; options = the people | 3217 / 3198 | 3217 / 3198 |
| Letter series (`letters`) | one option | 4 | letter steps; the solver checks no simpler rule gives another offered letter | 1204 / 1197 | 1283 / 1274 |
| Number machine (`funcmachine`) | typed number, exact | – | random rule from examples; solver checks no simpler rule gives another number | 4497 / 4519 | 4497 / 4519 |
| Missing signs (`operators`) | one option | 4 | random signs; each wrong set of signs is worked out and must miss the result | 4313 / 4334 | 4313 / 4334 |
| Which is bigger? (`fraccmp`) | one option | 2 | random fraction / decimal / percent pair, never equal | 1 / 1 | 2755 / 2725 |
| Word problems (`wordprob`) | typed number, exact | – | story templates with random numbers, whole-number answers (was 10 fixed) | 1270 / 1266 | 1384 / 1380 |
| Chances (`dice`) | one option | 4 | dice, coin, spinner, card and ball templates; exact fractions, wrong options never equal in value (was 10 fixed) | 25 / 25 | 316 / 318 |
| Mini sudoku (`sudoku`) | one option | 4–6 | random grid with one solution | 5000 / 5000 | 5000 / 5000 |
| Two groups (`setcount`) | typed number, exact | – | NEW. two overlapping groups with random sizes | new | 4988 / 4981 |
| Which day? (`calendar`) | one option | 4 | NEW. weekday counting from today / tomorrow / yesterday | new | 1849 / 1831 |

#### 2 Spatial

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Top view (`topview`) | one option | 4–5 | random stack of blocks; wrong views differ in at least one square | 5000 / 5000 | 5000 / 5000 |
| Mental rotation (`rotation`) | one option | 4 | random shape; wrong options are mirrored or changed, checked against all 4 turns | 2103 / 2087 | 2103 / 2087 |
| Same or mirror (`rotquick`) | one option | 2 | random shape turned or mirrored; shapes equal to their mirror are refused | 1003 / 997 | 1003 / 997 |
| Block memory (`corsi`) | exact picks | – | random block order | 4361 / 4374 | 4361 / 4374 |
| Fold and punch (`paperfold`) | one option | 4 | random folds and punches; wrong patterns are checked as different | 312 / 311 | 312 / 311 |
| Fold the net (`cubenet`) | one option | 4 | the 11 cube nets with random faces, folded in code | 4942 / 4954 | 4942 / 4954 |
| Gears and belts (`gears`) | one option | 2–3 | random chains with belts; direction worked out along the chain | 591 / 591 | 2510 / 2508 |
| Mirror image (`mirror`) | one option | 4 | random shape; wrong options checked as different | 1204 / 1178 | 1204 / 1178 |
| Count the shapes (`countshapes`) | typed number, exact | – | drawn figures counted by formula and by a second counter | 4627 / 4624 | 4627 / 4624 |
| Count the cubes (`cubecount`) | typed number, exact | – | random block stacks, hidden blocks included | 2302 / 2242 | 2302 / 2242 |
| Which way now? (`direction`) | one option | 4 | random turns | 2875 / 2910 | 2875 / 2910 |
| Complete the square (`pieces`) | one option | 4 | random cut of a square; each wrong piece is tried in every turn and must not fit | 3937 / 3931 | 3937 / 3931 |
| Clock in the mirror (`clockmirror`) | one option | 4 | NEW. mirrored clock, later also "in N minutes"; wrong times include the unmirrored one | new | 1068 / 1102 |
| Walk the board (`gridwalk`) | one option | 4 | NEW. walk over a board from written steps; the walk is redone by a second reader | new | 4602 / 4579 |

#### 3 Linguistic

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Odd word out (`oddword`) | one option | 5 | groups with a stored rule; four share it, a second possible odd one is refused by trait tables | 3725 / 3725 | 4012 / 3981 |
| Odd word out (`oddquick`) | one option | 5 | same groups as `oddword`, for the Speed Round | 4981 / 4983 | 4962 / 4957 |
| Anagrams (`anagram`) | letters / words in order; every valid order | – | word banks EN 2,320 / ES 1,976; accepts EVERY dictionary word with the same letters | 120 / 120 | 2003 / 1771 |
| Analogies (`analogy`) | one option | 4 | pairs from relation tables (opposite, part, tool...); an option that fits another reading is refused | 53 / 53 | 2652 / 2689 |
| Missing link (`remote`) | one option | 4 | three words sharing a compound word; no other option may fit all three | 40 / 34 | 581 / 338 |
| Same meaning (`synonym`) | one option | 4 | word sets; an option close in meaning to another option is refused | 36 / 36 | 309 / 329 |
| Finish the sentence (`cloze`) | one option | 4 | sentences with a connector; options from other logic groups | 30 / 30 | 330 / 330 |
| Sayings (`proverb`) | one option | 4 | saying to meaning, meanings from other sayings | 30 / 30 | 302 / 301 |
| Read between the lines (`inference`) | one option | 4 | short passages from templates with one deduction | 30 / 30 | 2474 / 2537 |
| Unscramble (`unscramble`) | letters / words in order; every valid order | – | sentences from tables; every order that is good grammar is accepted | 30 / 30 | 4373 / 4392 |
| Sayings and expressions (`sayend`) | one option | 4 | NEW. finish a saying, start a saying, or expression for a meaning | new | 373 / 368 |
| Three clues (`clues`) | one option | 4 | NEW. three clues to one thing, from clue tables; a clue shared with an option is refused | new | 3437 / 3431 |

#### 4 Musical

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Odd note out (`pitch`) | one option | 3 | three tones, one off by a set number of cents | 4473 / 4483 | 4473 / 4483 |
| Higher or lower (`pitchhl`) | one option | 2 | two tones | 4827 / 4839 | 4827 / 4839 |
| Changed note (`melody`) | one option | 3–9 | random tune with one note changed (now also the first note) | 4937 / 4938 | 4960 / 4951 |
| Count the notes (`chord`) | one option | 4 | 1 to 4 notes at once; well-spaced notes only | 1778 / 1771 | 1778 / 1771 |
| Same rhythm? (`rhythm`) | one option | 2 | random rhythm, same or one hit moved | 4800 / 4816 | 4800 / 4816 |
| Same tune, new key? (`transpose`) | one option | 2 | tune moved to another key, same or one interval changed | 4954 / 4943 | 4954 / 4943 |
| On the beat? (`beat`) | one option | 2 | clicks on or off the beat by a set offset (now with varied speeds) | 63 / 63 | 2085 / 2042 |
| Draw the tune (`contour`) | one option | 4 | random tune; wrong lines differ in at least one direction | 4660 / 4648 | 4660 / 4648 |
| Does it end? (`cadence`) | one option | 2 | two endings, one on the home note | 3424 / 3423 | 3424 / 3423 |
| Smooth or clashing? (`consonance`) | one option | 2 | one smooth and one rough pair of notes, from fixed interval lists | 3796 / 3754 | 3796 / 3754 |
| Highest or lowest note (`highest`) | one option | 3–6 | NEW. highest or lowest of 3 to 6 notes, at least 2 semitones clear | new | 4603 / 4587 |
| Count the notes (`notecount`) | one option | 4 | NEW. how many notes were played | new | 4976 / 4981 |

#### 5 Naturalistic

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Creature families (`natclass`) | one option | 3 | made-up creature families by random traits; the solver checks one family fits | 5000 / 5000 | 5000 / 5000 |
| Odd creature out (`natodd`) | one option | 5 | four share a trait; a second odd one by any trait is refused | 5000 / 4996 | 5000 / 4996 |
| Odd creature out (`natquick`) | one option | 5 | same as `natodd`, for the Speed Round | 4993 / 4999 | 4993 / 4999 |
| Who's the baby? (`inherit`) | one option | 4 | child traits taken from two parents; only one family can give them | 4999 / 5000 | 4999 / 5000 |
| Food web (`foodweb`) | one option | 3 | real food chains (18 kinds of living thing); effect of removing one, direct links only | 48 / 48 | 280 / 282 |
| Use the key (`idkey`) | one option | 4 | random key with yes / no steps, followed in code | 5000 / 5000 | 5000 / 5000 |
| Hide and seek (`camo`) | one option | 4 | creature hidden in leaves; the quarter is the answer | 5000 / 5000 | 5000 / 5000 |
| Spot the difference (`spotdiff`) | one option | 4 | two creatures, traits changed; wrong options name another pair | 4655 / 4649 | 4655 / 4649 |
| Which animal? (`animalq`) | one option | 4 | NEW. 47 real animals with a trait table; clues are added until exactly one option fits | new | 1736 / 1724 |
| Follow the rule (`traitfit`) | one option | 4 | NEW. rule with "all / none / either but not both"; one creature fits | new | 5000 / 5000 |

#### 6 Bodily-Kinesthetic

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Reaction taps (`tap`) | touch inside the target in time | – | target place, size and wait at random | 5000 / 5000 | 5000 / 5000 |
| Timing (`timing`) | within a time tolerance | – | speed and hidden stretch at random | 2844 / 2874 | 2844 / 2874 |
| Go / no-go (`gonogo`) | at most a set number | – | random green / red order | 5000 / 5000 | 5000 / 5000 |
| Stay on it (`pursuit`) | at least a set share | – | random path | 5000 / 5000 | 5000 / 5000 |
| Steady hand (`trace`) | at least a set share | – | random line | 5000 / 5000 | 5000 / 5000 |
| Tap along (`tapbeat`) | at most a set number | – | random tempo and count-in | 10 / 10 | 319 / 319 |
| Drop it in (`dragfit`) | touch inside the target in time | – | random places and sizes | 5000 / 5000 | 5000 / 5000 |
| Inner clock (`hold`) | within a time tolerance | – | NEW. press and hold for a given time | new | 46 / 46 |
| The middle arrow (`arrows`) | at most a set number | – | NEW. direction of the middle arrow, others agree or clash | new | 5000 / 5000 |

#### 7 Interpersonal

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Read the face (`face`) | one option | 4 | drawn face for an emotion; near emotions are not offered together | 5000 / 5000 | 5000 / 5000 |
| Odd emotion out (`faceodd`) | one option | 4 | four faces, three share the emotion | 5000 / 5000 | 5000 / 5000 |
| Read the face (`facequick`) | one option | 4 | as `face`, for the Speed Round | 5000 / 5000 | 5000 / 5000 |
| Blink and you miss it (`flash`) | one option | 4 | a face shown for a moment | 5000 / 5000 | 5000 / 5000 |
| Real or polite? (`smile`) | one option | 2 | a polite and a real smile | 5000 / 5000 | 5000 / 5000 |
| What do they want? (`gaze`) | one option | 4–8 | direction of the eyes among objects | 5000 / 5000 | 5000 / 5000 |
| How strong is it? (`intensity`) | exact picks | – | order four faces from weak to strong, clear steps apart | 5000 / 5000 | 5000 / 5000 |
| Have we met? (`facemem`) | one option | 4–6 | faces to remember, then one again | 5000 / 5000 | 5000 / 5000 |
| Read the eyes (`eyes`) | one option | 4 | only the eyes; 8 states, faces vary (kept at 8: more states would overlap) | 5000 / 5000 | 5000 / 5000 |
| Where will they look? (`tom`) | one option | 4 | who saw what: story worked out step by step | 4970 / 4977 | 4970 / 4977 |
| Body language (`posture`) | one option | 4 | drawn pose for a state; 5 states, poses vary | 5000 / 5000 | 5000 / 5000 |
| How would they feel? (`feel`) | one option | 4 | situations from templates by cause; feelings that could also fit are not offered | 24 / 24 | 1753 / 1767 |
| Where does it lead? (`change`) | one option | 4 | a feeling that changes; same rule | 24 / 24 | 2686 / 2725 |
| What would help? (`help`) | one option | 4 | situations; the wrong answers are documented mistakes (dismiss, blame, take over) | 24 / 24 | 642 / 645 |
| Literally speaking (`sarcasm`) | one option | 4 | remark against the facts, literal or not | 24 / 24 | 1450 / 1498 |
| Oops (`fauxpas`) | one option | 3 | did someone say something out of place, and who | 24 / 24 | 3017 / 3058 |
| The right present (`gift`) | one option | 4 | NEW. what a person likes against a limit; exactly one present meets both | new | 936 / 931 |
| How strong a feeling? (`strongest`) | one option | 4 | NEW. strongest / mildest word of a feeling, from ladders with clear steps | new | 1198 / 1199 |

#### 8 Existential

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| What must follow (`syll`) | one option | 5 | two premises, all 256 forms; checked against every possible world ("none" was right 42 % of the time, now even) | 4639 / 4659 | 4642 / 4685 |
| What must follow (`syllquick`) | one option | 5 | as `syll`, for the Speed Round | 3216 / 3196 | 3216 / 3196 |
| Spot the fallacy (`fallacy`) | one option | 4 | arguments built per fallacy; a fallacy that could also be named is not offered | 33 / 33 | 1006 / 1013 |
| Turn the cards (`wason`) | exact picks | – | rule and four cards; the cards to turn are worked out (was 6 fixed) | 3588 / 3587 | 3823 / 3821 |
| Needed or enough? (`necsuf`) | one option | 4 | rule types by domain; the four answers are now equally frequent | 45 / 45 | 324 / 324 |
| What's assumed? (`assume`) | one option | 4 | argument with one missing link; other options don't close the gap | 24 / 24 | 430 / 431 |
| Says and unsays (`contradict`) | one option | 4 | statements; exactly one undoes itself | 24 / 24 | 3519 / 3538 |
| Think twice (`crt`) | typed number, exact | – | trick templates with random numbers (was 9 fixed) | 735 / 724 | 1366 / 1343 |
| Who tells the truth? (`liars`) | one option | 4 | NEW. three speakers; all 8 cases tried, one must remain | new | 4980 / 4978 |
| What follows? (`ifthen`) | one option | 3 | NEW. what follows from "whenever", with "can't tell" as a real answer | new | 1786 / 1778 |

#### 9 Intrapersonal

| Type (id) | Answer checked as | Options | How the question and the wrong answers are made | Different questions before (EN / ES) | after (EN / ES) |
|---|---|---|---|---|---|
| Will you remember? (`recall`) | guess vs pairs remembered | – | pairs to remember (words; now also names and numbers), then guess your own score | 5000 / 5000 | 5000 / 5000 |

Under 300 different at the end: `hold` 46, `foodweb` 280. These are generators, not lists: `hold` only varies its time, and `foodweb` is limited by which living things it knows.

**Worst offenders before** (fewest questions): Turn the cards 6, Think twice 9, Word problems 10, Chances 10, Odd word out 18, feelings / help / assumptions 24, sayings and sentences 30, Anagrams 120.

## Repeats in a run

Simulated tests of 150 questions in one section, then a second test by the same player.

    150 questions LOG  en: 0.0 repeated; next test's first bank questions already seen: 0.5
    150 questions LOG  es: 0.0 repeated; next test's first bank questions already seen: 0.5
    150 questions SPA  en: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions SPA  es: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions LIN  en: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions LIN  es: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions MUS  en: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions MUS  es: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions NAT  en: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions NAT  es: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions KIN  en: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions KIN  es: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions INT  en: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions INT  es: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions SELF en: 0.0 repeated; next test's first bank questions already seen: 14.3
    150 questions SELF es: 0.0 repeated; next test's first bank questions already seen: 14.3
    150 questions EXI  en: 0.0 repeated; next test's first bank questions already seen: 0.0
    150 questions EXI  es: 0.0 repeated; next test's first bank questions already seen: 0.0

Before: repeats per 150 questions were Existential 21.3, Logical 14.8, Bodily 13, Linguistic 7.8, Naturalistic 5.5, Spatial 4.3, Musical 3.5, Intrapersonal 1.5. The server remembers what each player was asked, across tests. When everything has been asked, it takes the question asked longest ago. Intrapersonal still shows known words at the start of a second test, in new pairs.

Every type has difficulty 1 to 10, and the test already picked the next question by the player's level; that is unchanged.

## New question types

| Section | New types |
|---|---|
| Logical-Mathematical | Two groups, Which day? |
| Spatial | Clock in the mirror, Walk the board |
| Linguistic | Sayings and expressions, Three clues |
| Musical | Highest or lowest note, Count the notes |
| Naturalistic | Which animal?, Follow the rule |
| Bodily-Kinesthetic | Inner clock, The middle arrow |
| Interpersonal | The right present, How strong a feeling? |
| Existential | Who tells the truth?, What follows? |
| Intrapersonal | "Will you remember?" now also pairs names and numbers with words |

## Leaving a section out

- **Detected:** hub sound off, no sound output, Android media volume at zero (Musical); no touchscreen (Bodily). The switches in Options show the result and the player can change them.
- **By hand:** "I can't do this section now" on the card before a section's first questions, for any section.
- **Score:** only sections that were done count. The result says "6 of 9 sections" and names the ones left out. At least two sections must stay.
- **Left midway:** quitting a timed test of one section saves no score and doesn't touch boards, medals or standings.
- Daily Brain and Duels never skip, so everybody gets the same questions.

## Decisions made for you

1. **A bad test can now be thrown away.** Quitting a timed one-section test halfway saves nothing, as you asked, so a player can quit to avoid a low score. Time running out, Finish on an endless test and closing the app still score.
2. Quitting an all-sections test halfway still scores the answers given.
3. Scoring formulas are unchanged. Only which answers go in changed: sections left out are not counted, and in the Speed Round they cost no 2-second penalty.
4. Accents and capitals don't matter in Spanish anagrams, and tiles show no accents. Ñ is its own letter. No other type asks for typed words.
5. Unscramble accepts every order that is good grammar; the old sentence list was replaced.
6. Four types keep a small set of answers with endless pictures or cases (8 states for Read the eyes, 5 for Body language): more would overlap.
7. The "fixes" and "pools" stages are one commit, because they change the same files.
8. Outside the questions every screen has at most one box. Profile and "What is intelligence?" moved into Options; Leaderboard, Achievements and Stats are tabs of Records; the floating "?" is gone (How to Play is on the pause card and in Records).
9. Sounds for right, wrong and finished were added, never next to a musical question.
10. No cloud save entry: scores already live in the player's account.

## Needs a person

- **Read the new questions**, above all the Spanish ones: sayings, clues, presents, feelings, assumptions. The machine proves there is one right answer, not that the wording sounds natural.
- **On a phone:** the sound questions, Inner clock and The middle arrow (timing limits are a first guess), and whether media volume at zero is detected.
- The difficulty of the 16 new types is estimated, not measured on players.
- **Skull mode** is missing: do you want one for this game, or an exemption?
- The hub lists the game under "offline", but it needs the internet. Not changed.
- One old test fails in the store code (`store_test.ts:65`). It isn't part of this game.

## Going live

Server deployed 2026-12-22: session-start, item-answer, session-finish, blitz-submit, item-report, leaderboard. Each answers, and the deployed code is the same as this branch; no signed-in test was played on the live server. Speed Rounds that were open at that moment may have been scored against different odd-one-out questions, because the server rebuilds them from the seed. Older packs keep working, get the corrected questions at once, and never get the new types.

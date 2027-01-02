# Turned (3D, id `turned2`): decisions for the big game

The story itself and its canon: `docs/turned/` (HANDOFF_STORY_GROWTH.md wins over older notes). Here: what was decided while building the 3D game.

## Phase 1: the house in the vines to the hunter (owner OK and script approved 2026-12-26)
- **P1-1** The words are `PHASE1_SCRIPT.md`; nothing else may be shown. `python tools/turned2_script.py --check` compares the game with it.
- **P1-2** The owner's three open points, my picks: she leaves the old man at dusk; garlic is the first ingredient, aloe vera the second; the hunter lies in an old iron-and-glass greenhouse in the park on her own street. There is no save from just before the choice.
- **P1-3** Seven additions, approved with the script: the old man sees that the bite was interrupted; she tells the man from the bar the truth or says that she is ill (flags `told_truth` / `said_ill`); the shopkeeper gave her the water on purpose; he looks at her coat too long; the hunter let the vampire go because she was cold; "stay away from anyone who is bleeding"; if she feeds she never learns that he was a hunter.
- **P1-4** The path (`engine.path`: "", "fight", "embrace") is set once and never changes. Saved the moment it is made.
- **P1-5** She wears the stranger's coat everywhere but at home, from the moment she has found it: the hunter says "You are still wearing it." (Before, the coat stayed behind after the harbor.)
- **P1-6** Every place has to look like an old Victorian city (owner). Gate, fence, lamps, greenhouse and hall are built that way; the street in front of the city gate since 2026-12-27 (P1-12).
- **P1-7** The list card shows seven lines; the last is "over the page", so the list can grow. Used ones are crossed out.
- **P1-8** Spanish that differs from the 2D game because she is a woman here: `tools/i18n/es_games.json`.
- **P1-9** Not built, on purpose (tagged SUGGESTION or OPEN): hunger meter, dose timer, quest cards, side quests, other ingredients, the rest of the city.
- **P1-10** Looking away from the blood (balance, `gaze.*` in the tuning file): somebody who pulls the view back within about a second hears him out in 50 to 85 s; the thirst never settles completely and settles less with every line; doing nothing ends in the feeding after about 18 s. What he has said is kept: Resume goes on at the same line.
- **P1-11** In the greenhouse the man from the bar comes in behind her and stays behind her until the wounded man speaks. The thoughts wait until the name of the place has gone.
- **P1-12** The city gate at the end of the houses comes from the owner's own painting (`city_gate_night_2`, SC-21, PL-14) and stays. The timber houses in front of it were mine; the owner had them rebuilt (2026-12-27): twelve brick and stone town houses from the same builder as her street, three floors on the city's side, two in front of the gate so that it stays the biggest thing in view, and the arch from her street behind her. Picture: `games/turned2/review/way_out_of_town.jpg`.

## Before phase 2: the owner played v3 (2026-12-27)
- **P2-1** She walks at a brisk 1.7 m/s and runs (4.2 m/s) only while the run button is held. Before, WASD always ran.
- **P2-2** The camera goes only where the player turns it, in every scene, with zoom. The automatic swing behind her back is gone.
- **P2-3** The Landing has the owner's own painting again, the same file as TURNED 2D. My 3D street was put there without asking; it is kept in `reference/art/games/turned2_landing_3d_still.webp` and used nowhere.
- **P2-4** Waking, in his order: "I'm so thirsty.", "My body aches.", "I feel a little sick.", she rubs her eyes (palm to her face; the hand was the wrong way round), feels her neck, "Ouch!", "I need to look in a mirror." The fever line and "What is this?" are gone in the 3D game.
- **P2-5** Nothing in the house can be used before the mirror; after it the towel, the coat, the wardrobe and the rest.
- **P2-6** "It fits too well, almost as if it was made for me" is out (it was a hint of the old canon: the coat is the hunter's, so it cannot fit). The wardrobe line says plainly that these are her own clothes and her own coat is missing.
- **P2-7** Her house is one place: she walks up and down the stairs, no button, no fade. Loading only at front doors. (The story still fades where it jumps: into the night road, and from the old man's back to the harbor. Through the bent rail of the park she now steps in sight, no fade.)
- **P2-8** A compass like Stonewater's, with a gold mark for the goal.
- **P2-9** Phase 2 script: `PHASE2_SCRIPT.md`, approved 2026-12-27.

## Phase 2: both roads (owner 2026-12-27: "Use your picks")
- **P2-10** The words are `PHASE2_SCRIPT.md`; nothing else may be shown. The eight things I made up stay.
- **P2-11** The healer is a woman who keeps the apothecary on the player's own street.
- **P2-12** The church is the one at the end of her street; the family tree hangs in its book room.
- **P2-13** The missing name: two letters on the oldest stone in the churchyard (I. L.), two on the back of the portrait in her own hall (I. T.), in any order.
- **P2-14** First visit: he bit her, he wrote the note, they are few and weak. *Why her* stays closed; he only says that he has an idea.
- **P2-15** Feeding without killing is the hunter's struggle turned round: the view is pulled to the neck and the player tears it away in time (he lives) or too late (he dies). The game remembers which.
- **P2-16** Seen while feeding: he shouts, she has to get away and tries again. No police, no hunters yet.
- **P2-17** No hunger bar. The Blood bar goes down through the day, only on EMBRACE; the emptier it is, the more the sun hurts.
- **P2-18** Line 13A.35 counted wrong in the approved script; it now says "Three more lines crossed out. One still open, and whatever is over the page." (garlic, aloe, kalanchoe, cactus and nightshade are crossed out, Santa Lucia is open). Told the owner.
- **P2-19** While nobody speaks the man from the bar is never in her way: after the noon scene he goes from her bedroom door to the landing window, and he sits on the stairs only while a scene needs it (they are one metre wide).

## Phase 3 and the city (owner 2026-12-28: "make the graphics better. keep working on the story, and make the city better. add more quests, collectibles, etc")
- **P3-1** This lifts "no side quests yet, and no full city yet". Everything below is my pick until he has played it; nothing is published before his yes.
- **P3-2** Phase 3 (`PHASE3_SCRIPT.md`) uses only beats marked SIR; no OPEN point is decided. What I made up stands at the top of the script, eight points to keep or cut.
- **P3-3** The Market Quarter lies behind the passage at the end of her own street: no loading. It is open on her first walks and again from phase 3 on; while the story runs by night the gate is shut.
- **P3-4** Five errands (letters, lamps, Duke, the organ's lost notes, the flour thief). None is needed for the story and none decides anything in it. No money, no rewards that make her stronger.
- **P3-5** 27 things to find: 12 pressed flowers (one is the boy's daisy), 8 cuttings from the Courier (true things of about 1900), 7 cats. No counter on the screen, only in the notebook.
- **P3-6** After phase 3 the clock runs again and she goes where she likes; bed = sleep till evening or morning; the cab goes to the harbor and back.
- **P3-7** The dose has no timer on the screen: the watch in her notebook ticks, and she says it once when it has run out.
- **P3-8** Organ tunes: "Sobre las olas" (Juventino Rosas, 1888) and Brahms' lullaby (1868), both public domain, played by our own code.
- **P3-9** In the free city the compass shows, with nothing begun, the nearest person who has an errand for her.

## The bigger city (owner 2026-12-28: "Grow the city more ...", his list of places, homes, hours, animals and strangers)
All of it is my pick until he has played it; the words are the lines `H.n` in `CITY_SCRIPT.md`, any of them can be struck out.
- **P4-1** Church, apothecary and greenhouse stood already; they now have people who work there, with homes and hours. New: library, chemical institute, sanatorium, weaving mill, foundry and match works (the last two from outside), the works quarter with its dwellings.
- **P4-2** The new quarter lies behind two covered ways off her street and the square: no loading, only at front doors.
- **P4-3** 90 people, 39 front doors with somebody behind each. Everybody has a home, a way to work that they really walk, and other business (church on Sunday, a visit, the bar, the bench). The tavernkeep works at night. Nine shops and the bakery, apothecary, bar open and shut at different hours.
- **P4-4** The hunter's home is the house the two hunters shared. The house of the three (vampires), the cellar where they do their research, and the house of the devotees have no name on them; what lies there hints and settles nothing.
- **P4-5** In the free city only: while the story runs, everybody stands where the story needs them, and the new quarter is shut.
- **P4-6** Feeding on strangers, on the road of the three only: from behind and unseen, or asleep in a house that has let her in before. In time they live and remember a dizzy spell; too late they are dead for good (**until pack 6: see P5-4**). Never a child, never anybody the story or an errand needs.
- **P4-7** Seen: wanted for a day. A constable who gets hold of her costs 30 % of her Blood and three hours; no prison, no game over.
- **P4-8** On that road the Blood now falls while she roams, about half a bar in a day and a night. On the hunter's road nothing changes.
- **P4-9** Animals: dogs, cats and rats; on the hunter's road a dog can be stroked, on the other they all know what she is, and a rat holds the thirst back a little.
- **P4-10** Not decided, on purpose: whether a vampire needs to be asked in, what the deaths mean for the ending, the size and name of the Society.

## The city twice as big (owner 2027-01-01: "Grow the city to double the size", a sewer, more people to feed on, shelters)
His words settle what there is; how it looks and the lines `V.n` in `CITY_SCRIPT.md` are my pick until he has played it.
- **P5-1** Two new quarters, each about as big as the old street with the market: Cathedral Hill (cathedral, close, cloister, cemetery) in the north, the station quarter (station, gasworks, Cinder Row) in the south-west. Joined to the old city by four more covered ways, no loading. 11,270 m2 to walk on became 23,960. Cathedral, archive, bell tower and station are shut: doors for the story later.
- **P5-2** The sewer lies under all of it in the same metres (4,240 m2 more): twelve lids in the streets, a hall with a cistern, a camp, beggars, a rat-catcher, smugglers, an outfall to the sea. The sun does not reach it, so it is the way across the city at noon.
- **P5-3** 50 new people, 40 of them to feed on (63 in all). On the road of the three a red drop over the head says "may be fed on", a hollow one "not again yet", a gold star "the story or the city needs them". Never a child.
- **P5-4** Whoever died of her is back after three days (72 hours of the game), at home and at work as before. Whom the story kills stays dead; none of those could ever be bitten.
- **P5-5** Five shelters on that road: a stone coffin (the sun burns half as much for a day), the house nobody opens (the constables give up), a dry room in the sewer (the rats: a quarter of her Blood), a sleeping car (constables know her only from close by, for a day), a loft over the harbor (nobody hears her walk, for a day). Where she slept last is where she wakes after the sun or a constable has had her. Her own bed stays as it was.
- **P5-6** Still not decided, on purpose: whether a vampire needs to be asked in (the shelters are all empty places), what the deaths mean for the ending, and why the dead of this city come back.

## The owner's playtest list (2027-01-02, `OWNER_LIST_2027-01-02.md`; pack 7)
His words settle what changes; how it is done is my pick until he has played it.
- **P6-1** The list has eleven plants: garlic, aloe vera, kalanchoe, rosemary, dandelion, honeysuckle, dragon's tongue, morning glory, barrel fruit cactus, Santa Lucia, nightshade. "Over the page" is gone, so nothing is hidden on the back any more. The healer has eight of them; only Santa Lucia stays open. Line 13A.35 and P2-18 count accordingly.
- **P6-2** Garlic: the man from the bar hands it over and says he does not know why (his words). Nothing happens by itself: she opens the inventory and eats it. Until then she does not leave the house.
- **P6-3** Inventory: `I`, a button at the top right, or the second tab of the notebook (gamepad: View, then RB).
- **P6-4** Clothes: six outfits at the wardrobe from her first return home on; the stranger's coat goes over them out of doors, and after the greenhouse she may leave it at home.
- **P6-5** 7.21 is now "You. Out. Now, while she can still hold it back." and in 7.23 the shopkeeper turns round on the threshold instead of walking backwards.
- **P6-6** One continuous city: a covered way from the church square to the harbor (`quay`) and one from the harbor to the old road (`woods`). On foot both ways: home to the cigar shop with the man from the bar, the shop to the woods with the shopkeeper, and alone all the way home. Three cuts to black are gone from the scenes. The gates are shut while the story needs her elsewhere, and open for good once she roams. The cab still goes.
- **P6-7** While the man from the bar or the shopkeeper leads her, the clock stands still on those walks, so the scenes keep their hours.
- **P6-8** House: painted walls in one colour each, the cellar door under the stairs, a new tall clock.
- **P6-9** Music: gothic out of doors by night and in the dark places (sewer, church, the old man's house), soft piano at home and by day, a waltz in the bar and the bakery, 55 seconds of rest between two pieces. Only tracks of the shared library.

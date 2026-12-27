# Turned (3D, id `turned2`): story and quest handoff for Claude Code

Written 2026-12-26/27 from a long design chat with the owner ("Sir"). Read this first, then the files it points to. You have the repository and did not see the chat.

## 0. How to read this file (important)
Every line is tagged. Build only what is tagged **SIR** or **BUILT**. Treat the rest as proposals.
- **SIR** = the owner decided it (also in `docs/turned/story_canon_parts_1-2.md` and `docs/turned/DECISIONS.md` K-1 to K-23; if they differ, Sir's later message wins, see section 3).
- **BUILT** = exists in code today.
- **SUGGESTION** = an idea of mine (Claude, in the chat). Not decided. Do not build as fact; propose it to Sir first.
- **OPEN** = Sir has not decided. Ask, or build the choice so either answer works.
Per CLAUDE.md: at the start of a new phase propose a task list and wait for OK. Ask before schema changes, deleting anything, `publish-packs`, `release`.

## 1. Ground rules
- **3D game only**: id `turned2`, title "Turned". The 2D game (`turned`, "TURNED 2D") is **abandoned**: do not touch its files, do not delete or unpublish them.
- The player is a young woman, **never named** ("you"). **Never use the name "Elias".** Name characters by role (the man at the bar, the shopkeeper, the rescuer/hunter).
- One city: placeholder name **Vellmoor** (also a placeholder). Open world, "as long as possible" game length.
- All strings EN + ES (`tools/i18n/es.json`, `python tools/hub.py i18n`; turned2 also has `turned2_i18n.gd`). Run `python tools/hub.py check` and `python tools/hub.py test turned2` after each step; commit; summarize in 5 lines. Tests never on the real user folder (see `docs/claude/turned2.md` Tests).
- Alcohol only as a story setting (the bar). No ads, ever.
- Never change owner art (landing art, `tile.webp`, `hero.webp`).

## 2. What is built, what is only written
**BUILT (3D, in `scripts/games/turned2/`, ~21,700 lines):** Prologue and Day 1: wake, mirror, coat, the bar (The Crooked Lantern, placeholder), thrown out and followed, home, the witness, the watch, the cigar shop by the harbor, the road to the ex-priest's vine-covered house. Ends at the door: `turned2_world.gd _begin_ending()` ("To be continued...", then play goes on). Missions are in `turned2_text.gd MISSIONS` (wake ... priest_in). Dialogue in `turned2_dialogues.json`. Chapters `bedroom street home harbor road` can be jumped to (`jump_to`, F6 in debug). The world is built in code (`turned2_mesh.gd`, `_kit.gd`, `_rooms.gd`, `_town.gd`, `_area.gd`); people `turned2_person.gd`; sun clock `turned2_sun_clock.gd`; screen lens (hunger, throb, burn) `turned2_look.gd LENS`. Full notes: `docs/claude/turned2.md`. Game is `"category": "dev"` (testers only).
**WRITTEN, NOT BUILT:**
- Main story after the vine house: `docs/turned/story_canon_parts_1-2.md` (rewritten 2026-12-26; old text kept under "Superseded text"), Parts 3 to 5b.
- A city proposal: `docs/turned/WORLD_MAP_AND_QUESTS.md` (districts D1-D9, locations LC-01..44, 24 side quests SQ-01..24, characters CH-, threads TH-). **Written 2026-10-23, before the new canon, and for the 2D game's clock.** Parts of it clash with the new canon (see 9.3). Nothing in it is built.
- People, places, objects: `docs/turned/WORLD_LIST.md` (a note at the top lists rows the new canon changes).
- Scenes 1-6 scripts: `docs/turned/story_scenes_1-6.md`. Setting and tone: `docs/turned/story_bible.md`.
**NOT WRITTEN:** everything below in sections 4 to 9 is outline level; no scene scripts, no dialogue, no 3D places for any of it.
Also in the project files (outside the repo, from the chat): `/mnt/project-files/turned/FULL_OUTLINE_DRAFT.md`, `SIDE_QUESTS_STORY_DRAFT.md`, `AUDIT_2026-12-26.md` (earlier, partly superseded by this file).

## 3. Sir's decisions, in the order he gave them (newest wins)
**Backstory.**
1. Vampires have weakened over generations. One weak "research vampire" (B) studied the old stories and traced vampires to **Lilith**, who had immense powers. He thinks her blood could make stronger vampires.
2. About 1,000 years ago Lilith's children were all turned except one little girl. Her descendants include the player and the man who follows her out of the bar: **why THEM**. They are **distant cousins** (the lowest names on the church's family tree: her great-grandfather and his great-great-grandmother "or something").
3. B (or a Devotee for him) wrote the note that lured her to the bar, and bit her. **The Society interrupted** the bite; B, weak, fled.
4. A Society hunter rescued her, put his **coat** on her (cold night; the silver **watch** is in a hidden pocket), took her home, and was badly hurt without either of them noticing. The watch initials are a hunter's, never a vampire's. Lilith's remains are at a **vampire sanctuary** (what it is: OPEN).
5. **The watch** is a silver stopwatch, not a clock: it counts time since her last dose. A button resets it at each dose. Hers is broken. Silver burns her hand when a dose is due. The Society has many such watches and gives them to the bitten. If she fights, someone replaces hers with one that works.
6. The modern church denies all this and denies Lilith. An old, unofficial church knows; **the Society** is a small group of it. The Old Man in the woods belongs to it, argued with the modern church for hiding the story, and was more or less banished. He was only a priest and researcher, not a hunter. The shopkeeper and the Harbor Man are Society (one man or two brothers: OPEN).
7. The Devotees (human servants of vampires) wrote the note; the couple outside the bar were Devotees. The bar owner closed early because he saw the bite.
**Doses.** None are stocked. A dose is made from a long ingredient list when needed, then taken. No expiry; how long one lasts is unknown. The shopkeeper sent the man at the bar for the first ingredient; he returns.
**Story after the vine house** (his outline): (1) back to the cigar shop for the long ingredient list; (2) at her home the bar man returns with the first ingredient; (3) she hunts the others; around the 2nd or 3rd she meets her wounded rescuer, who went for a herb that heals him a little and slows her turning; (4) he explains the watch, that the Old Man told the truth, that there is a war the church hides, and that she must fight before it is too late; (5) **THE FORK**.
**The fork (Part 3).** The rescuer lies wounded; the bar man is present. Her first kill could be a vampire hunter. She pities him, smells his blood, her mouth waters ("why does he smell so yummy?"). **Play:** the camera is drawn to the wounds; the player must fight to turn it to his mouth to hear him; look at the blood too long and she is suddenly on him, feeding. A herb grows a couple of feet away (maybe aloe vera; may be nightshade): a few hours for her, a little for him. "Fight... or feed." **He dies either way.** Falling on him is not game over; it starts Embrace. Healing him buys just enough time for him to say he is a hunter.
**FIGHT after the fork.** Healers and apothecaries across the city hold ingredients: cactuses, aloe vera, kalanchoe, **Santa Lucia** (eyesight), garlic; nightshade (poison to a human, medicine for the turning). A healer takes her blood and the bar man's and finds something odd (the mutation). The church holds a family tree, its top illegible (burnt or just old; who did it does not matter); she searches elsewhere until it is **Lilith**. They realize they are related. The vampires want to turn him and kill her. **The Society asks her to use him as bait.** He objects and says to find someone else with the same blood. Not using him extends the story. Using him: maybe he is bitten, but she destroys the main vampire; then she can try to **cure him** (maybe she loses him too). The Society approaches her only after healer, church and other work: she proved the herbs work, tried to save one of theirs, maybe killed a vampire or two; they would be honored to have her.
**EMBRACE after the fork.** The bar man is too terrified to run. She says "Don't go." and he obeys: **her first charm**. She walks home; a Devotee sees and tells the vampires; B and others **visit** her, fill in blanks, teach her to grow, watch whether Lilith's blood makes her stronger. Fed, **she walks in daylight; the sun hurts only when she is hungry, more the hungrier she is**; no day servant. The bar man, jealous and bored with his life, **wants to be turned**; turning him is **her choice**; turned days later, he is never as strong, so she leads. The hunter was her first food. The Society becomes her enemy.
**What Embrace costs (Sir, 2026-12-27).** She must feed or she is weak. She does not know what being a vampire means: she and the player learn it together (no tutorial that tells her everything). **Feeding is a crime (Sir, 2026-12-27):** it is attacking someone, and she has to do it without being noticed. Every Embrace version of a quest below must respect this: a feed has a victim, a witness risk and a consequence. **Feeding without killing is possible but not easy (Sir, 2026-12-27).**
**The vampires' motive.** Modern vampires are few, weak, forgotten, dying out; humans do not know they exist ("what is the point of being immortal if no one knows you exist?"). Old vampires were so feared the Society waged war on them. They want her as a **messiah**: lead and defend them, make strong vampires, unlock the old powers, and rule: humans obey, humans as food ("food banks"). They do not expect to match her; they want her to lead.
**Endings (Sir).** Three main: (a) **vampire**; (b) **cured, bait unused**; (c) **cured, bait used**. Cured means she becomes **hunter, researcher and Society member together**, not one pick. Death is game over and not an ending worth designing. Several endings in an open world; the full variant list is OPEN.
**Scope direction (Sir).** The main storyline is now enough. Next: **many side quests**, tied to the story (Fight and Embrace) and **not tied to it** (random city people who need things). Game length: as long as possible. One big city, plus a small town or two only if needed (earlier answer; the chat later said "one small dense city": OPEN which).
**Standing rules (Sir).** Do not check his new ideas against old canon: update the canon; his version wins over LOCKED items. Name ideas as keep/kill/grow with him; he edits.

## 4. The main story, both paths (all tagged; summary of section 3 in play order)
| # | Beat | Tag | Notes |
|---|---|---|---|
| M0 | Wednesday night: note, bar, bite, rescue | SIR | told in flashbacks and clues |
| M1 | Friday: wake, mirror, coat, bar, followed, home, watch burns, cigar shop, road, vine house | BUILT | Scenes 1-6 |
| M2 | The Old Man tells the truth: Society, church war, doses, his exile | SIR | his link to B and whether he is a vampire: OPEN |
| M3 | Cigar shop: the long ingredient list | SIR | the list's exact content: OPEN |
| M4 | Home: the bar man is back with the first ingredient | SIR | he becomes the buddy |
| M5 | Ingredient hunt across the city | SIR | healers/apothecaries; side-quest spine |
| M6 | 2nd or 3rd ingredient: finds the wounded rescuer | SIR | how she finds him: OPEN |
| M7 | The hunter fork, camera mechanic | SIR | one-way door; bar man present |
| M8F | Healer, blood test, church tree, Lilith, cousins | SIR | |
| M9F | The Society approaches; bait choice; trap; B | SIR | |
| M10F | Ending b or c | SIR | costs and variants: OPEN |
| M8E | Home, Devotee reports, the visit, powers | SIR | |
| M9E | Find B, accept, help him find and make vampires, why they were chosen | SIR | |
| M10E | Turn the bar man (choice); lead; Society hunts her | SIR | |
| M11E | Ending a (vampire), open-ended | SIR | variants (lead / rule alone / destroy from inside): SUGGESTION |

## 5. OPEN items (do not decide; build so both answers work)
1. The list of ending variants and what each costs. 2. What the vampire sanctuary is and who keeps it. 3. The Old Man's link to B; is he a vampire. 4. The exact ingredient list and the first ingredient. 5. The Society's name and size; one shopkeeper or two brothers. 6. The blackout at the end of Part 2; her own past. 7. How she finds the rescuer. 8. How many vampires she must have killed before the Society invites her. 9. Whether the sidekick is turned because he asks or she offers. 10. Whether the vampires are one body or factions; whether the Society's war is still running. 11. Whether the Embrace path has a closing scene. 12. One large city or a city plus a small town. 13. Meeting time 9 vs 10 PM, names of the bar and the characters.

## 6. Systems the quests need (all SUGGESTION unless noted; check the code before adding)
- **State flags** (extend the save in `turned2_save.gd`): `path` (undecided/fight/embrace, set at the fork, never reset: SIR "no going back, no slider"), `bait` (unused/used/offered), `companion` (human/turned/cured/dead/lost), `doses_made`, `ingredients` (set), `carriers_found`, `vampires_killed`, `society_trust`, `devotee_trust`, `heat` (how hunted she is), `hunger`, `charm_uses`.
- **Hunger meter** (SUGGESTION, the central system): one meter drives sun pain, the screen lens (`LENS` already has hunger and burn), charm strength, senses and temptation. On the Fight path the **watch is its display** (BUILT: watch burns when a dose is due; the dose timer is the same idea as hunger on this path). On the Embrace path hunger replaces the watch. Never build two separate meters.
- **Doses** (SIR rules; mechanics SUGGESTION): make a dose from ingredients at a table (home or Society place), press the watch to reset the timer. Fight only.
- **Charm** (SIR: first use at the fork): "Don't go." A command with a cost; grows with hunger and rank. Mechanic: SUGGESTION.
- **Camera-pull mechanic** (SIR: at the fork. Whether it returns later, whenever she is hungry, is SUGGESTION, see section 10 opinion 10): a camera that drifts to blood while the player holds it away. Build it as a reusable mode that only the fork scene uses at first; do not add it to other scenes until Sir agrees.
- **Quest log**: the Journal (`turned2_journal.gd`) is BUILT; WORLD_MAP proposes tabs Main / Threads / Side / Jobs / Collections (SUGGESTION).
- **World memory** (SUGGESTION): each quest writes flags; NPCs and districts read them on later visits.

## 7. Side quests tied to the story: FIGHT path
Format: **Id name** (Tag) | Place | Characters | Trigger | Steps | Choice | Reward / flags. Sir named the *topics* (herbs for treatment, remedy and cure; cure helpers; bloodline; lure and trap; bait or another carrier). The cards below are SUGGESTION unless marked; Sir should keep, kill or grow each.
- **FQ-01 First ingredient** (SIR topic) | cigar shop, home | shopkeeper, bar man | After the vine house, the shopkeeper gives the list | read the list; the bar man brings #1; learn what a dose needs | none | first dose made; watch resets; `doses_made=1`.
- **FQ-02 Aloe on the roof** | D3 Residential rooftop garden | widow neighbour | Spotted on the list; her garden is the only aloe | win her trust (errand: fix her gate) or take it at night | ask / steal | aloe; neighbour mood flag.
- **FQ-03 Kalanchoe and cactus** | D1 Market, florist and a collector | florist, cactus collector | Florist will not sell | trade a favour (deliver a parcel) or buy at a hard price | favour / coin | herbs; collector becomes a recurring contact.
- **FQ-04 Santa Lucia** | D1 or D5 market stall | old herb woman | Learns what the watch means on sight | find her stall by asking three people; she wants a story, not coins | tell her the truth or lie | herb (eyesight); she warns of a Devotee.
- **FQ-05 Garlic and the baker's cellar** | D1/D4 | baker (PE-16) | Garlic wards (bible 8b) | the cellar was emptied; find who took it (a Devotee test) | confront / ignore | garlic; Devotee clue (`devotee_trust`).
- **FQ-06 Nightshade** | D5 Cloister garden (SQ-22 reuse) | lay brother (CH-23) | The rare one; the hunter lies beside it (M7) | learn dosing from the apothecary or you may harm the bar man | learn / guess | cure's key herb; wrong dose flag.
- **FQ-07 The apothecaries** (SIR topic: healers all through the city) | D1 Apothecary, plus 2 to 3 more | each healer with a need | each healer has one ingredient and one problem (lost brother, debt, sick child) | help them; each doubles as a plain city quest | help / refuse | ingredient + trust; `healers_met`.
- **FQ-08 The healer's blood** (SIR) | a healer's room | the healer | After the hunter dies | she takes her blood and the bar man's; finds the mutation | tell her everything or lie | the bloodline clue; M8F.
- **FQ-09 The family tree** (SIR) | church (modern) and old church | archive clerk (CH-24) | The tree's top is illegible | search other places to fill the gap: baptism books, a gravestone, a letter | which source to trust | Lilith confirmed; cousins revealed.
- **FQ-10 People who repair the cure** (SIR topic) | various | a pharmacist whose licence was taken, a glassblower (vials), a nun with old recipes | A step of the cure needs a tool or a skill | each fixes one step; each wants something | pay / favour | cure progress `cure_steps`.
- **FQ-11 The replacement watch** (SIR: someone replaces it) | the Old Man, shopkeeper or the hunter's own | whoever gives it | after M7 | choose who to ask; each answer changes trust | ask Old Man / shopkeeper / take the hunter's | working watch; the burn only warns.
- **FQ-12 The lure** (SIR topic) | district TBD | Society, smith | Society asks | build a silver-lined place, a lure, and a witness | design the trap | trap ready; failing a step raises the cost, never blocks.
- **FQ-13 Bait or another carrier** (SIR topic) | home, Society | bar man, Society | After M8F | the Society offers the bait plan; he refuses and proposes finding someone else | bait / other carrier | `bait` flag; ending b or c.
- **FQ-14 Another carrier** (SIR) | records, a hospital ledger | a stranger with the same blood marker | If bait unused | a detective line; the stranger may hide or already be hunted by Devotees | protect / use | extends the story; carrier ally or victim.
- **FQ-15 Cure him** (SIR) | Society place | bar man (turned) | If bait used and he was bitten | try to cure; needs the best of FQ-06 and FQ-10 | succeed / fail | `companion` cured or lost.
- **FQ-16 The Society's invitation** (SIR) | Society | an elder | trust threshold (SIR: herbs proved, tried to save one of theirs, maybe killed a vampire or two) | a scene, then membership | accept | unlocks Society places and hunters' quests.

## 8. Side quests tied to the story: EMBRACE path
- **EQ-01 Home after the bite** (SIR) | home | bar man | right after the fork | charm him ("Don't go"); a Devotee watches from the street | none | first charm; `devotee_seen`.
- **EQ-02 The visit** (SIR) | home | B and others | The Devotee told them | they fill in blanks and teach her to grow; watch whether her blood makes her stronger | open questions | the Embrace tutorial (first feeding without killing, first charm test, first dawn; SUGGESTION).
- **EQ-03 Sunlight rule** (SIR rule) | anywhere | none | after her first feed | she walks in daylight; hunger makes the sun hurt | manage hunger | no day servant needed.
- **EQ-04 Find the vampire who turned you** (SIR) | city | B, Devotees | if the visit did not find her first | follow the note's trail, the bar owner who saw it, the couple | none | B located.
- **EQ-05 The wounded vampire** (SIR: "where is the vampire that was attacked by the hunter?") | a hideout | a hurt vampire | after the hunter's death | help him or finish him | help / kill | a vampire ally or a dead one.
- **EQ-06 We accept** (SIR) | a drop, a note, the bar | a Devotee | she decides to join | a test by the Devotees first | pass / fail | B accepts; the Society turns on her.
- **EQ-07 Why he chose us** (SIR) | B's notes | B | after acceptance | read the Lilith stories from his side | none | the full bloodline story.
- **EQ-08 Help him find and make vampires** (SIR) | city | B | after EQ-06 | choose who to turn: willing, dying, desperate. OPEN how long this line is | who | new vampires; each leaves a mark on the city.
- **EQ-09 The sidekick** (SIR choice) | home | bar man | after her powers grow | he asks to be turned; she chooses | turn / refuse | `companion=turned`; he is weaker; they learn together (SUGGESTION: his own mini-quests: first feeding, first charm, a mistake that costs a life).
- **EQ-10 The Society hunts you** (SIR) | across the city | Society hunters, the shopkeeper | after the hunter's death | patrols appear; the shopkeeper may warn her once (SUGGESTION) | hide / fight | `heat` rises.
- **EQ-11 Make humans hide** (SIR goal: people should hide from you) | districts | citizens | late | acts that frighten a block; each costs the city something (SUGGESTION) | how far | the city's mood; vampire ending variants.
- **EQ-12 Messiah** (SIR role) | the sanctuary | the vampires | late | they ask her to lead and unlock the old powers | accept / destroy from inside (SUGGESTION) | ending a variants.

## 9. Side quests not tied to the story ("random people who need something")
Sir asked for these. The existing 24 (WORLD_MAP section 5) are the base; I recommend reusing them, with fixes.
### 9.1 New city quests CQ-01 to CQ-10 (all SUGGESTION)
Format: **Id name** | Place | Characters | Trigger | Shared steps | **Fight version** (helps; reward a herb, coin or dose) | **Embrace version** (feeds, charms or threatens; every feed is a crime she must hide, so each carries witness and `heat` risk; reward blood, fear, a servant) | Flags. Same place, person and start for both versions; the path flag set at the fork picks the ending. Before the fork (Friday to the hunter) the player sees only the shared steps.
- **CQ-01 The Brother Who Stopped Coming Home** | D3 Residential, then D4 docks | a sister (CH new), a dock foreman (CH-15) | The sister asks at her door by day | ask neighbours; find his last shift at the docks; follow the trail to a warehouse loft | **Fight:** find him hiding from a debt; broker a deal with the foreman; he goes home. Reward: a dose ingredient from the sister's mother (her herb pots). **Embrace:** he was bitten by another vampire; she can take him in, give him to B's followers, or tell the sister he is dead. Reward: a new fledgling or a debt. | `sister_trust`, `brother_fate`.
- **CQ-02 Flour After Dark** | D1 Market, the baker (PE-16) | baker | The bakery light is on at 3 AM | find why the flour sacks are short; a rat nest and a thief | **Fight:** catch the thief (a hungry boy), pay for the flour; bakery stays friendly (garlic bread = a ward, quest item). **Embrace:** the baker is alone and tired; she can charm him to keep the shop open at night as a safe place, or feed on the thief. Reward: a night shelter; the baker is afraid of her ever after. | `baker_mood`, shelter unlocked.
- **CQ-03 The Stolen Violin** | D2 Lantern Row, music hall (LC-11) | a street musician | He plays outside the bar by night | search the pawnbroker (LC-10), find the buyer, get it back | **Fight:** buy it back with coin or a favour; he plays a tune that calms her hunger a while (a small buff: slower hunger). **Embrace:** take it by force or charm; the buyer is a Devotee who now owes her; the musician never plays again, or plays for her court. | `musician_fate`, Devotee contact.
- **CQ-04 Landlord and Tenant** | D3 Residential | a landlord and a widow tenant (CH-17 neighbours) | A shout in the street by day | read the lease, ask the widow, check the cellar | **Fight:** mediate; the widow keeps her home, the landlord pays a fine; the widow gives garlic. **Embrace:** the landlord is cruel; feed on him (no one misses him) or charm him to forgive the debt; either way the widow now fears the stranger. | `widow_trust`, one less landlord.
- **CQ-05 The Locked Confessional** | D5 Old Town Hill, a church | a priest | The confessional is locked and a sound inside | find the key (sexton), open it | **Fight:** a frightened Devotee confesses to the priest; she learns a clue about the note (links to `devotee_trust`); the priest blesses her watch. **Embrace:** the Devotee is her kind of person; she can recruit him; the priest sees what she is and prays; the church becomes harder to enter. | Devotee clue or recruit; `church_heat`.
- **CQ-06 The Taxi Driver Saw Something** | D1/D2, the coachman (PE-19) | coachman | He waits at the square by night | ask three witnesses; drive a night route | **Fight:** he saw B or the hunter's patrol; a route hint to a Society place. **Embrace:** he saw her feed; she must silence him: charm him (he forgets), pay him, or kill him. Reward: night carriage rides unlocked either way (SQ-04 reuse). | `coachman_knows`, carriage unlocked.
- **CQ-07 The Missing Dog** | D3/D1, a child | a child (CH new), the baker's dog (SQ-06 reuse) | A child asks, crying | search the garden, the market, the harbor | **Fight:** find the dog; the dog later warns of hunters. **Embrace:** the dog smells her and growls; she can calm it, ignore the child, or use the child's trust to learn the street; a small test of mercy. | `child_trust`, `mercy` +/-.
- **CQ-08 The Hotel Room** | D2, boarding house (LC-09) | the landlady, a ghost story | A guest left a note about a room that is always cold | enter the room by day; search at night | **Fight:** a restless vampire's victim keeps a ledger; a clue about B's earlier hunting. **Embrace:** a weak old vampire lives there, hiding; he can teach her something (true or false), wants help, or is a rival. | clue or contact; may feed EQ-05.
- **CQ-09 The Gambler's Debt** | D2, pawnbroker (LC-10) and a card house | a gambler (CH new), a loan shark | The gambler asks for help at the bar | find the loan shark; learn the amount; decide | **Fight:** win or pay the debt; the gambler pays back with a rare herb. **Embrace:** feed on the shark (he is cruel), charm him into forgiving the debt, or take over the debt (money and a thrall). | `shark_fate`, coin.
- **CQ-10 The Night the Owner Closed Early** | D2, the bar | the bar owner, the barmaid (CH-10), regulars | After the bar man is back; the owner saw the bite (SIR: why he closed early) | talk to the regulars; ask the owner; he asks what she is | **Fight:** the owner shelters her and tells what he saw; reopens the bar as a safe place; the barmaid (SQ-20) now speaks. **Embrace:** the owner is afraid; she can charm him to keep silent, take him as a servant, or he flees; the bar becomes dark or hers. | `bar_owner_fate`, bar as shelter or ruin. SIR note: this one is tied lightly to the story (the owner saw the bite).
### 9.2 Existing quests that are NOT tied to the main story (usable as city quests, `docs/turned/WORLD_MAP_AND_QUESTS.md` section 5)
SQ-01 Lamp Out, SQ-02 Yesterday's Courier, SQ-04 The Night Fare, SQ-06 Scraps for the Dog, SQ-07 Bad People, SQ-08 Rats for Coin, SQ-12 The Clerk's Hat, SQ-13 Missing Posters, SQ-18 Night Shift, SQ-19 The Electric Light, SQ-20 The Bolt on the Door, SQ-21 A Place to Sleep, SQ-24 The Bell That Rings Twice.
### 9.3 Existing quests that CLASH with the new canon (rewrite before building)
- SQ-09 Silver for Sale: talks of "the lodge" (dictation slip; there is no lodge). Keep the pawnbroker and silver puzzle; point it at the Society.
- SQ-11 Tobacco Ledgers: proposes the tobacco company as the Society's cover; the new canon makes the shopkeeper and Harbor Man the Society directly. Re-check.
- SQ-14 The Old Man's Pages, SQ-15, SQ-16, SQ-22: the Old Man is now a priest and researcher, banished, **not** a hunter; adjust dialogue.
- SQ-17 The Captain's Letters: society members protect, watch or recruit her: now only on the Fight path (the Society is her enemy on Embrace).
- SQ-23 Family Records: its answer was "left blank on purpose": it is now answered (Lilith's line); merge it with FQ-09.
- SQ-03 The Parasol's Daughter, SQ-10 Doctor's Notebook, SQ-05 The Grey Coat's Reports: the "watcher in the gray coat" is a **Devotee**; re-read before use.
- WORLD_MAP's 12 gates G1-G12 and "dose stalls the turning" are superseded: the fork replaces G10-G12.
### 9.4 Jobs (WORLD_MAP section 6)
Short repeatable errands for money and small items: keep as a filler for Fight and for the human-world feel; on Embrace make them cover work (SUGGESTION).

## 10. Design opinions (SUGGESTION: not Sir's; offer them, do not impose)
1. **One small dense city that opens district by district.** The map has nine districts (WORLD_MAP); build one fully first. Build order: **the district that holds the hunter scene** (a ruined chapel cellar or the cloister garden is a candidate; OPEN, ask Sir), then the next that holds the healer, then the church. Density beats size: people have day and night places; every street has a use.
2. **Hunger is the one meter** (section 6): sun pain, charm, senses, temptation. On Fight the watch shows it; on Embrace the lens does.
3. **Every city quest has a Fight and an Embrace version**, same place and person. One city serves both paths; replay changes meaning, not map.
4. **The city remembers.** Quests write flags; NPCs, shop hours and routes read them; helped streets stay safe, fed-on streets stay frightened.
5. **A finale on each path, then free roam.** The three endings are scenes, not a game over; after them the world stays open. This matches Sir's "as long as possible".
6. **A separate save at the hunter scene.** It is a one-way door; a save just before it lets a player see the other path without replaying everything. Check with Sir: it softens his "no going back" rule.
7. **Few quests with real choices beat many errands.** Cap the first release at a core set; a quest needs a choice, a consequence and a place worth visiting.
8. **Hide the structure until it is revealed** (the existing progressive-reveal rule, WORLD_MAP rule 8).
9. **Keep Sir's strongest hook: the fork is the fork.** Do not add a third early branch that dilutes it.
10a. **Feeding loop** (SUGGESTION, built on Sir's crime rule): pick a victim, get them alone, feed, then deal with the witness, the body or the memory. Any slip raises `heat` (the hunt for her). Strangers are easy but draw hunters; criminals fight back; willing Devotees want something in return; if any passerby refills her for free, hunger is only a snack timer, so make each victim choice matter.
10c. **Stopping a feed** (SUGGESTION, built on Sir's "possible but not easy"): stopping early is the same struggle as the hunter scene, pulling the view away from the blood, and harder the hungrier she is. Stop early and the victim lives but may remember; drain them and there is a body. Practice makes it easier (skill grows). If noticed: rumors, then police, then Society hunters; the hungrier she is, the sloppier she gets (coordinator's opinion: Embrace is a stealth game, Fight is searching and making).
10b. **She learns by trying** (coordinator's suggestion): the sun, a mirror, a church door, garlic, a locked house. The visiting vampires are weak and have only read about power, so some of what they teach her is wrong.
10. **The hunter scene is the trailer.** Fighting the camera away from the blood is the most original mechanic here; reuse it whenever she is hungry (not only at the fork). (Coordinator's opinion.)
11. **Embrace needs a cost** (Sir's answer: she must feed or grow weak, and she knows nothing about being a vampire). My additions as SUGGESTION: she learns powers and limits by trying them; the visiting vampires are weak themselves, so some of what they teach her is wrong; she may lose people, memories or mercy, or everyone picks Embrace.
12. **Biggest risk: "as long as possible".** Length should come from replaying the other path and a city that changes, not from padding. Few quests with real choices (around 20) beat 100 errands. Streets empty, doors lock and garlic appears when she feeds too much (the city remembers).

## 11. Suggested way to work
1. Read: this file, `docs/claude/turned2.md`, `docs/turned/story_canon_parts_1-2.md` (Parts 3 to 5b), `DECISIONS.md` section K, `WORLD_MAP_AND_QUESTS.md`.
2. Run `python tools/hub.py todo turned2` and tell Sir in one line what the game lacks.
3. Propose a **task list for phase 1** and wait for OK. Suggested: (a) the vine-house door becomes the start of M2; (b) M3 to M6 (list, bar man, one ingredient, the hunter); (c) the hunter fork as a one-off scene with the camera mechanic; (d) path flag and save fields; (e) the first district of the city.
4. Build the **spine first**, quests second. A quest framework (state, journal tab, flags) before individual quests.
5. After each step: `hub.py check`, `hub.py test turned2`, commit, 5-line summary. Docs rule: if you change a standard, update `docs/STANDARDS.md` in the same commit.
6. End each report with a "TELL CLAUDE CHAT:" block if the owner's Drive tracker or chat tasks are affected (CLAUDE.md).

## 12. Message to paste into Claude Code
> Read `docs/turned/HANDOFF_STORY_GROWTH.md` (it is on branch `claude/project-thread-0j2fdp`, pull request 19, or in master once merged), then `docs/claude/turned2.md`. We are growing the 3D game Turned (id `turned2`) from the vine-house demo into a full open-world game. The handoff has Sir's decisions, the story on both paths, side-quest cards (story-linked and not), and a build order. Build only what is tagged SIR or BUILT; ask me about SUGGESTION and OPEN items. Start with `python tools/hub.py todo turned2`, then propose a phase-1 task list and wait for my OK. Do not touch the 2D game `turned`.

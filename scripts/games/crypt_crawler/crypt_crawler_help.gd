extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "crypt_crawler"
const TITLE := "Crypt Crawler"
const GOAL := "📖 Story: lead the last Warden down four chapters of the crypt and silence the bell. Endless: go down as many floors as you can. Either way, find each floor's glowing green exit before the dead get you."
const HOW := [
	"The left stick walks: up and down go forward and back, left and right step sideways. The right stick turns you (dragging sideways on the view turns too).",
	"Hold the bolt button to blast your wand at whatever is under the crosshair. Walls block the shot.",
	"Skulls fly at you and bite. Wraiths (from floor 2) keep their distance and throw fireballs — dodge them sideways. Horned brutes (from floor 3) take six hits.",
	"Deeper down: rats scurry in packs of three, demon bats zigzag at you (floor 2), skeletons (floor 3) take four hits, shadow specters (floor 4) drift through walls, gargoyles (floor 5) stay stone until you get close, and hooded monks (floor 6) hang back and call up bats.",
	# (until 2027-01-01: "Green crosses heal 30 health; gold soul gems are worth 50 points. Each monster destroyed scores 100 to 400.",
	#  "The map in the corner fills in as you explore; the exit shows green on it once you've seen it. Walk into the green rings to finish the floor (+500 and a little health back).",)
	"Red potions heal 30 health; gold soul gems are worth 50 points. Each monster destroyed scores 100 to 400.",
	"The map in the corner fills in as you explore; the exit shows green on it once you've seen it. Walk through the crypt door that glows green to finish the floor (+500 and a little health back).",
	"The ☰ button shows the whole map large; press it again to close it. The stone changes every two floors.",
	"Every floor is bigger, with more monsters. You have one life: at 0 health the run ends.",
	"❤ Continue: after your last fall you get back up at the start of the floor (or its lit altar) with full health, once a run. Your best score stays as it was before.",
	"⏸ pauses; Resume on the Home screen keeps your score and health and starts that floor afresh.",
	"📖 Story: four chapters of three floors, each ending with a boss guarding the exit (it stays sealed until the boss falls). Some floors are sealed until you find the silver key.",
	"Story checkpoints: walk up to the stone altar on each floor to light it. If you fall, you come back at the last lit altar with full health. Each chapter gives you three lives; lose them all and the chapter starts again.",
	"Weapons: the Ember Staff (found on floor 2) hits up to three monsters in a wide fan, the Bone Crossbow (floor 5) hits hard and goes through monsters, the Storm Tome (floor 8) fires very fast. They run on charges (purple crystals refill them); the wand never runs out. The weapon button at the top swaps them.",
	"New dead: fallen knights block half the wand, staff and tome hits with their shields (the crossbow goes through), glowing spore caps burst when you walk close (shoot them from afar), and spike traps on the floor rise and fall.",
	"Endless also has weapons, traps and a boss every fifth floor.",
	# (until the second pass of 2027-01-01: "Side quests: every floor asks one thing of you, written under the map. Light the candles, free the caged soul, destroy a kind of monster, gather every soul gem, get out before the sand runs through, or leave no monster standing. A quest is never needed to go down; done, it pays 300 points and more on deeper floors, and gives 20 health back.",)
	"Side quests: every floor asks one thing of you, written under the map. Light the candles, free the caged soul, destroy a kind of monster, gather every soul gem, get out before the sand runs through, leave no monster standing, smash the burial urns, slay the floor's champion (it wears a crown, and is far tougher), bring an offering to the bowl, lead a lost soul to the way out, or reach the way out having taken few blows. A quest is never needed to go down; done, it pays 300 points and more on deeper floors, gives 20 health back and two materials.",
	"Treasure: every floor hides a chest at the end of a side passage, worth 150 points. Chests and candles show on the map once you have seen them.",
	"Relics: the chest on each Story floor holds a relic of Hollowmere, and every guardian carries one. Endless chests sometimes hold one too. A relic is yours from the moment you find it; 👑 Relics on the first screen shows your collection and tells each one's story.",
	"Torches burn on the walls. Candles and altars you light add their own light, so a floor grows brighter as you work through it.",
	# Second pass of 2027-01-01: gear and the Forge.
	"Materials: the dead sometimes leave bone, iron or essence where they fall; guardians and champions always do. Burial urns break with one shot and always hold something. Chests give iron, and sometimes an item. Every soul gem you pick up is also a material.",
	"The Forge: the anvil at the top (or the F key) opens it at any time; play waits while it is open. It turns materials into armor, weapons, items and charms. The anvil is bright when you have enough for something.",
	"Armor takes a share of every blow until its points are spent; the grey bar under your health shows what is left. Armor plates lying on the floors give you a coat, or 20 points back. Mend it at the Forge.",
	"Forged weapons: the Grave Maul crushes what stands right before you and never runs out, the Frost Scepter slows whatever it hits, the Ash Cannon's shot bursts and burns everything around. The maul, the cannon and the crossbow break through a knight's shield.",
	"Items: tap an item's picture on the right of the view (or keys 1 to 4) to use it. The Elixir heals 50, Grave Fire burns every monster near you, the Seer's Eye shows the whole floor on the map, the Still Bell holds every monster still for 5 seconds. You carry up to three of each.",
	"Charms last the whole run: the Heart Vial gives 25 more health, Hare's Boots make you faster, the Warden's Sigil doubles the wand.",
]
const TIPS := [
	"Back away while you fire: skulls have to fly straight into your wand.",
	"Fight at corners — peek, shoot, step back out of a wraith's line of fire.",
	"You don't have to clear a floor. When health is low, run for the exit.",
	"Shoot the monks first: every few seconds they call up two more bats.",
	"A grey gargoyle in the corridor is not decoration. Shoot it from afar before you walk past.",
	"Light every altar you pass: it is your checkpoint if things go wrong.",
	"Save the crossbow for knights and bosses; use the wand on rats and bats.",
	"Watch a spike trap for a moment: walk over it while its spikes are down.",
	"The chest is never on the way to the exit. Try the dead ends the map has not filled in.",
	"A side quest heals you when you finish it. Save the last candle for when you need it.",
	"Shoot every urn you see: one shot, and it always leaves a material.",
	"Forge the Bone Mail early. Armor that takes part of every blow is worth more than one potion.",
	"Ring the Still Bell when a guardian calls up its pack, then deal with them one by one.",
	"The maul costs no charges. Let skulls and rats come to you and save the charges for what keeps its distance.",
]
# (until 2027-01-01: const STATS := ["Best score", "Deepest floor", "Story floor", "Chapters cleared", "Bosses defeated", "Story completed", "Floors cleared", "Monsters destroyed", "Soul gems", "Games played"])
# (until the second pass of 2027-01-01 without "Things forged")
const STATS := ["Best score", "Deepest floor", "Story floor", "Chapters cleared", "Bosses defeated", "Story completed", "Floors cleared", "Monsters destroyed", "Soul gems", "Quests completed", "Relics found", "Chests opened", "Things forged", "Games played"]

## Story goals (app v0.25+ shows them as achievements; see achievements.gd).
const ACHIEVEMENTS := [
	{"id": "boss1", "icon": "💀", "title": "Bone Breaker", "key": "Bosses defeated", "at": 1, "xp": 40},
	{"id": "chapter3", "icon": "🕯", "title": "Deep Warden", "key": "Story floor", "at": 7, "xp": 60},
	{"id": "story", "icon": "🔔", "title": "The Bell Is Silent", "key": "Story completed", "at": 1, "xp": 120},
	{"id": "bosses", "icon": "👑", "title": "Guardian Slayer", "key": "Bosses defeated", "at": 8, "xp": 70},
	# 2027-01-01: side quests and relics. Small rewards on purpose: the game already paid 990 of the
	# 1000 points a game may offer (STANDARDS §3b), so these three share the last 10. To pay more
	# here, the owner lowers one of the rewards above.
	{"id": "quests", "icon": "🕯", "title": "Errand of the Dead", "key": "Quests completed", "at": 10, "xp": 3},
	{"id": "relics", "icon": "🔔", "title": "Relic Hunter", "key": "Relics found", "at": 8, "xp": 3},
	{"id": "relics_all", "icon": "👑", "title": "Keeper of Hollowmere", "key": "Relics found", "at": 16, "xp": 4},
]
## Counters with no generic tier badges (STANDARDS §3b: at most 1000 points per game); the story
## ones are covered by ACHIEVEMENTS above.
# (until 2027-01-01: const NO_TIER_BADGES := ["Story floor", "Chapters cleared", "Bosses defeated", "Story completed", "Soul gems", "Floors cleared"])
# (until the second pass of 2027-01-01 without "Things forged")
const NO_TIER_BADGES := ["Story floor", "Chapters cleared", "Bosses defeated", "Story completed", "Soul gems", "Floors cleared", "Quests completed", "Relics found", "Chests opened", "Things forged"]

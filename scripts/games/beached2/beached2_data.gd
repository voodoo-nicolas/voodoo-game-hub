extends RefCounted

## Beached: data. The owner's JSON (games/beached2/data/*.json: daynight, balance, items, recipes,
## tutorial_quests) is read at runtime and cached; everything below is the game's own tuning that the
## design docs leave open (each marked with where it came from). Decisions: docs/beached2/DECISIONS.md.

const DATA_DIR := "res://games/beached2/data/"

static var _cache := {}

## One of the owner's data files, parsed (cached). Empty dictionary if missing.
static func json(name: String) -> Dictionary:
	if _cache.has(name):
		return _cache[name]
	var out := {}
	var f := FileAccess.open(DATA_DIR + name + ".json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			out = parsed
	_cache[name] = out
	return out

static func balance() -> Dictionary:
	return json("balance")

static var _items := {}
static func items() -> Dictionary:
	if _items.is_empty():
		for it in json("items").get("items", []):
			_items[it.id] = it
	return _items

static func item(id: String) -> Dictionary:
	return items().get(id, {})

static var _recipes := {}
static func recipes() -> Dictionary:
	if _recipes.is_empty():
		for r in json("recipes").get("recipes", []):
			_recipes[r.id] = r
	return _recipes

static func recipe(id: String) -> Dictionary:
	return recipes().get(id, {})

## The recipe that builds structure `sid` (or makes item `iid`), if any.
static func recipe_for(out_id: String) -> Dictionary:
	for r in recipes().values():
		if r.out == out_id:
			return r
	return {}

static func debris_loot(id: String) -> Array:
	return json("recipes").get("debris_loot", {}).get(id, [])

static var _opening_items := {}
## Every item the opening's steps (TUT) ask for or make: {id: true}, read from their recipes and their "have:" /
## "got:" lines. Until the opening is over these always fit in the bag (engine.has_room).
static func opening_items() -> Dictionary:
	if _opening_items.is_empty():
		for st in TUT:
			for r in st.get("reqs", []):
				var key := str(r[0])
				if key.begins_with("have:") or key.begins_with("got:"):
					_opening_items[key.get_slice(":", 1)] = true
			for rid in st.get("crafts", []):
				var rc := recipe(str(rid))
				for pair in rc.get("in", []):
					_opening_items[str(pair[0])] = true
				for k in ["tool", "needs"]:
					if str(rc.get(k, "")) != "":
						_opening_items[str(rc[k])] = true
				if str(rc.get("out_type", "")) == "item":
					_opening_items[str(rc.out)] = true
	return _opening_items

static func quests() -> Array:
	return json("tutorial_quests").get("quests", [])

static func quest(id: String) -> Dictionary:
	for q in quests():
		if q.id == id:
			return q
	return {}

static func is_spanish() -> bool:
	return TranslationServer.get_locale().begins_with("es")

## An item's name in the player's language (items.json carries en/es).
static func item_name(id: String) -> String:
	var it := item(id)
	if it.is_empty():
		return STRUCTURE_NAMES.get(id, id)
	return str(it.get("es" if is_spanish() else "en", id))

static func quest_name(q: Dictionary) -> String:
	return str(q.get("es" if is_spanish() else "en", q.get("id", "")))

# ------------------------------------------------------------------ game tuning (not in the JSON)

## Crafting tiers (M3: all four). Tiers 1-2 are known from the start; tier 3-4 recipes are found by
## combining two of their materials in the bag (GDD §10 "Little-Alchemy style"), then show on 🔨.
const MAX_TIER := 4
const KNOWN_TIERS := 2

## Tool wear (GDD §10 "tool durability"): uses before it breaks. One use = one action that needs it.
const TOOL_USES := {"knife": 40, "stone_axe": 8, "fishing_pole": 30, "spear": 20, "shovel": 15,
	"coconut_bowl": 25, "spark_kit": 12}
## A worn-out blade goes blunt instead of vanishing (2026-11-09): the wreck's knife is the only one, and
## the fishing pole, the coconut bowl and the bone hook all need it. Recipe sharpen_knife brings it back.
const BLUNT := {"knife": "blunt_knife"}
## Fresh food spoils (GDD §10) after this many hours in the bag and turns into fish guts (compost,
## bait later). Dried / salted food keeps. A smokehouse makes fresh food last 4x as long.
const SPOIL_H := {"fish_small": 24.0, "fish_big": 24.0, "fish_cooked": 48.0, "crab": 24.0, "crab_cooked": 48.0,
	"fish_stew": 24.0}
const SMOKEHOUSE_SPOIL_MULT := 4.0
## Water structures: drinks they hold, water per drink, how they fill.
const WATER_MAX := 4
const WATER_PER_DRINK := 25.0
const RAIN_FILL_PER_H := {"drizzle": 0.5, "rain": 1.0, "storm": 2.0}
const STILL_H := 1.5            # the water still makes one drink every 1.5 h of daylight (3 h before 2027-01-01)
## Fish trap: one catch every 2 h, holds 4 (6 h and 3 before 2027-01-01).
const TRAP_H := 2.0
const TRAP_MAX := 4
const TRAP_TABLE := [["fish_small", 80], ["fish_big", 12], ["boot", 4], ["seaweed", 4]]

## Skills (GDD §10). Level n needs 10 * n * (n + 1) / 2 XP (10, 30, 60...), max 10; each level makes
## that skill's actions 3 % faster. Weather-sense comes with the weather controller (M4).
const SKILLS := ["foraging", "woodcutting", "fishing", "fire", "cooking", "carpentry", "tinkering", "weather sense"]
## (Trailing spaces = distinct i18n keys: "Fire" / "Drink" already mean something else in other games.)
const SKILL_NAMES := {"foraging": "Foraging", "woodcutting": "Woodcutting", "fishing": "Fishing ", "fire": "Fire ",
	"cooking": "Cooking ", "carpentry": "Carpentry", "tinkering": "Tinkering", "weather sense": "Weather sense"}
const SKILL_MAX := 10
## Grand Projects stay hidden until both Carpentry and Tinkering reach this level (owner, 2026-11-20).
const PROJECT_SKILL_LEVEL := 5
const SKILL_SPEED := 0.03
## Weather sense level that shows high / low tide (owner, 2026-11-19).
const TIDE_SENSE_LEVEL := 3
const ACT_SKILL := {"gather": "foraging", "shake": "foraging", "haul": "foraging", "seawater": "foraging",
	"chop": "woodcutting", "fish": "fishing", "empty_trap": "fishing", "light": "fire", "fuel": "fire",
	"spear": "fishing", "plant": "foraging", "harvest": "foraging"}

## Which skill a recipe trains.
static func recipe_skill(r: Dictionary) -> String:
	if r.get("id", "") == "spark_kit":
		return "fire"
	if r.get("station", "") == "campfire":
		return "cooking"
	if int(r.get("tier", 1)) >= 4:
		return "tinkering"
	return "carpentry"

## Recipes a quest hands out (tutorial_quests.json "reward.recipe"): locked until then.
static func reward_recipes() -> Array:
	var out := []
	for q in quests():
		var r: String = str(q.get("reward", {}).get("recipe", ""))
		if r != "":
			out.append(r)
	return out

## Structures (recipes.json out_type "structure") have no entry in items.json: their names live here
## (English; Spanish via es.json).
const STRUCTURE_NAMES := {
	"campfire": "Campfire", "hammock": "Hammock", "frond_bed": "Frond bed",
	"frond_shelter": "Frond shelter", "tent": "Tent", "crafting_stump": "Crafting stump",
	"rain_catcher": "Rain catcher", "fish_trap": "Fish trap", "drying_rack": "Drying rack",
	"sos_flag": "SOS flag", "garden_plot": "Garden plot", "canopy": "Canopy",
	"water_still": "Water still", "smokehouse": "Smokehouse", "kiln": "Kiln", "sundial": "Sundial",
	"raft_section": "Raft section", "wood_chest": "Storage chest", "birdcage": "Birdcage",
	"cave_way": "Cave entrance", "cave_bridge": "Bridge", "moss_bed": "Glowing moss bed",
}

## Island layout in plate pixels (games/beached2/art/plate.webp, 2087x768 since 2026-11-10; the old 1376 plate is plate_old.webp; old x were mapped x*1.1+250).
const W := 2087.0
const H := 768.0
const HORIZON_Y := 324.0
## Walkable depth lanes (KICKOFF M1: 2-3 lanes): y and the x range of each.
const LANES := [
	{"y": -330.0, "x0": -685.1, "x1": 878.9},     # owner, 2026-11-09: more walkable ground, closer to the back palms
	{"y": 0.0, "x0": -1025.1, "x1": 1031.9},     # wide plate 2026-11-10: the sand runs x ~190-1750 (a rock on the left)
	{"y": 357.5, "x0": -1042.1, "x1": 742.9},
]
## Where Johnny wakes up on Day 1.
const START_POS := Vector2(-151, 66)
const WALK_SPEED := 150.0  # plate pixels per second (walking is free: balance "walk": 0)

## Palms (GDD §13): A and B hold the hammock, C-F are for chopping (E and F are new with the wide island).
const PALMS := {
	"A": {"pos": Vector2(-515, -341), "top": Vector2(-547, -1122), "choppable": false},
	"B": {"pos": Vector2(-226, -341), "top": Vector2(-199, -1122), "choppable": false},
	"C": {"pos": Vector2(777, -209), "top": Vector2(748, -979), "choppable": true},     # was y 412: hung over the waterline (owner, 2026-11-19)
	"D": {"pos": Vector2(964, -66), "top": Vector2(1049, -918), "choppable": true},
	"E": {"pos": Vector2(250, -363), "top": Vector2(428, -1859), "choppable": true},
	# "F": {"pos": Vector2(-736, -121), "top": Vector2(-750, -1018), "choppable": false}      # a young palm: shake only,
	# owner 2026-12-16: "it shouldnt matter which palm i cut... as long as its not the hammock ones"
	"F": {"pos": Vector2(-736, -121), "top": Vector2(-750, -1018), "choppable": true}
}
## Where Johnny stands to work a palm.
const PALM_STAND := {"A": Vector2(-487, -261), "B": Vector2(-255, -261), "C": Vector2(751, -128), "D": Vector2(943, 16),
	"E": Vector2(250, -278), "F": Vector2(-701, -44)}
const PALM_COCONUTS := 3          # coconuts a palm holds
# const COCONUT_REGROW_H := 8.0     # one coconut back every 8 h
# const PALM_REGROW_DAYS := 7.0     # GDD §13: saplings regrow in ~7 days
## Owner 2027-01-01: "make sure the resources grow back at a good rate". A palm is full of coconuts again in about
## four hours, and a chopped palm stands again the next morning at the latest.
const COCONUT_REGROW_H := 1.25
const PALM_REGROW_DAYS := 0.5

## Wreck debris on Day 1 (ref_04_island_debris): sprite, position, and the stand spot.
const DEBRIS := {
	"planks": {"pos": Vector2(-858, -11), "stand": Vector2(-785, 33), "scale": 0.62},
	"crate": {"pos": Vector2(-360, 121), "stand": Vector2(-318, 195), "scale": 0.42},
	"barrel": {"pos": Vector2(-58, 275), "stand": Vector2(8, 328), "scale": 0.4},
	"sailcloth": {"pos": Vector2(-253, 528), "stand": Vector2(-209, 455), "scale": 0.6},
	"oar": {"pos": Vector2(-731, 528), "stand": Vector2(-690, 453), "scale": 0.62},
}

## Gather spots (CRAFTING.md Tier 0: pick up at spots, 2-5 min each). Amount per trip, stock, regrowth.
## Owner 2027-01-01 ("grow back at a good rate"): an emptied pile is full again in about an hour (it took 10 to 15 h).
const SPOTS := {
	"stones": {"pos": Vector2(-884, 264), "stand": Vector2(-838, 336), "item": "stone", "n": 3, "max": 30, "per_h": 24.0, "min": 3},
	"sticks": {"pos": Vector2(-403, -286), "stand": Vector2(-403, -209), "item": "stick", "n": 3, "max": 24, "per_h": 20.0, "min": 3},
	"fronds": {"pos": Vector2(-610, -275), "stand": Vector2(-600, -209), "item": "frond", "n": 4, "max": 30, "per_h": 24.0, "min": 3},
	"dry_fronds": {"pos": Vector2(-58, -286), "stand": Vector2(-58, -209), "item": "dry_frond", "n": 2, "max": 10, "per_h": 12.0, "min": 3},
	"shells": {"pos": Vector2(541, 374), "stand": Vector2(503, 358), "item": "shell", "n": 2, "max": 16, "per_h": 12.0, "min": 3},
	"bamboo": {"pos": Vector2(97, -253), "stand": Vector2(97, -168), "item": "bamboo", "n": 2, "max": 12, "per_h": 10.0, "min": 4},
	"seaweed": {"pos": Vector2(185, 594), "stand": Vector2(185, 509), "item": "seaweed", "n": 2, "max": 12, "per_h": 12.0, "min": 3},
}
## The shallows (fishing, seawater) and the sealed rock (GDD §13: cave opens in M7).
const SHALLOWS := {"pos": Vector2(-563, 650), "stand": Vector2(-563, 520)}
const CAVE := {"pos": Vector2(-974, -330), "stand": Vector2(-918, -266)}     # the rock outcrop on the left of the wide plate
## Shore delivery pile (daily, CRAFTING.md §2).
const SHORE := {"pos": Vector2(345, 539), "stand": Vector2(345, 454)}
## Camp: where each structure goes (placeholder art), and where Johnny stands to build/use it.
const CAMP := {
	"campfire": {"pos": Vector2(129, 275), "stand": Vector2(195, 328)},
	"frond_bed": {"pos": Vector2(-469, 165), "stand": Vector2(-411, 103)},
	# "hammock": {"pos": Vector2(-372, -396), "stand": Vector2(-372, -311)},
	# she ties it on at palm A, not from the air between the palms (owner 2026-12-16)
	"hammock": {"pos": Vector2(-372, -396), "stand": Vector2(-487, -261)},
	# "frond_shelter": {"pos": Vector2(-702, 0), "stand": Vector2(-631, 46)},
	# moved right off the rocks (owner, 2026-12-07)
	"frond_shelter": {"pos": Vector2(-617, 0), "stand": Vector2(-546, 46)},
	"crafting_stump": {"pos": Vector2(26, 0), "stand": Vector2(-34, 61)},
	"rain_catcher": {"pos": Vector2(204, -66), "stand": Vector2(192, 18)},
	"drying_rack": {"pos": Vector2(335, 99), "stand": Vector2(298, 66)},
	"fish_trap": {"pos": Vector2(-376, 650), "stand": Vector2(-376, 520)},
	"sos_flag": {"pos": Vector2(709, 248), "stand": Vector2(682, 329)},
	"garden_plot": {"pos": Vector2(484, 165), "stand": Vector2(454, 85)},
	"canopy": {"pos": Vector2(634, 138), "stand": Vector2(597, 66)},
	"tent": {"pos": Vector2(-39, -99), "stand": Vector2(-39, -14)},
	"water_still": {"pos": Vector2(420, 0), "stand": Vector2(382, 66)},
	"smokehouse": {"pos": Vector2(784, 231), "stand": Vector2(750, 309)},
	"kiln": {"pos": Vector2(-881, 275), "stand": Vector2(-828, 341)},
	"sundial": {"pos": Vector2(298, 451), "stand": Vector2(298, 366)},
	"raft_section": {"pos": Vector2(-151, 650), "stand": Vector2(-151, 520)},
	# 2026-12-16 (owner: "make sure she can make baskets/chests"; "parrot (and birdcage for awesome little buddy?)")
	"wood_chest": {"pos": Vector2(-200, 20), "stand": Vector2(-200, 100)},
	"birdcage": {"pos": Vector2(330, -150), "stand": Vector2(320, -70)},
	# Grand Projects (beached2_projects.gd keys), 2026-11-08
	"treehouse": {"pos": Vector2(-947, 66), "stand": Vector2(-862, 66)},
	"spyglass_tower": {"pos": Vector2(-806, -165), "stand": Vector2(-733, -208)},
	"shellphone": {"pos": Vector2(129, 412), "stand": Vector2(73, 358)},
	"coconut_radio": {"pos": Vector2(241, 451), "stand": Vector2(210, 372)},
	"windmill": {"pos": Vector2(906, 429), "stand": Vector2(836, 381)},
	"lighthouse": {"pos": Vector2(746, 412), "stand": Vector2(682, 358)},
	"glider": {"pos": Vector2(-702, 429), "stand": Vector2(-750, 359)},
	"submarine": {"pos": Vector2(840, 650), "stand": Vector2(840, 520)},
	# the four that had no art until 2026-11-10
	"desalinator": {"pos": Vector2(573, 473), "stand": Vector2(573, 388)},
	"cellar": {"pos": Vector2(-544, 451), "stand": Vector2(-491, 385)},
	"museum": {"pos": Vector2(-207, 429), "stand": Vector2(-142, 375)},
	"shrine": {"pos": Vector2(930, 138), "stand": Vector2(863, 86)},
	# the four built 2026-12-16 (GP09-GP12)
	"slingshot": {"pos": Vector2(-380, 330), "stand": Vector2(-330, 260)},
	"seagull_post": {"pos": Vector2(560, -90), "stand": Vector2(540, -10)},
	"arcade": {"pos": Vector2(-330, -60), "stand": Vector2(-330, 20)},
	"cinema": {"pos": Vector2(-620, 160), "stand": Vector2(-560, 230)},
	# the cave (2027-01-01; rooms far west on the same plane, beached2_cave_data.gd; drawn by beached2_cave.gd)
	"cave_way": {"pos": Vector2(-974, -330), "stand": Vector2(-918, -266)},
	"cave_bridge": {"pos": Vector2(-21192, -30), "stand": Vector2(-21084, -30)},
	"moss_bed": {"pos": Vector2(-24180, -96), "stand": Vector2(-24108, -42)},
}
## Structures drawn from the owner's camp-builds sheet: [sprite, width on screen in plate pixels,
## lift (hanging hammock)].
const CAMP_ART := {"tent": ["tent", 140.0, 0.0], "hammock": ["hammock", 180.0, 6.0],
	"garden_plot": ["garden_plot", 108.0, 0.0], "crafting_stump": ["crafting_stump", 66.0, 0.0],
	"water_still": ["water_still", 70.0, 0.0], "drying_rack": ["drying_rack", 96.0, 0.0],
	"frond_bed": ["frond_bed", 104.0, -6.0], "rain_catcher": ["rain_catcher", 50.0, 0.0],
	# Grand Projects: [sprite, width, lift, folder] (grand.jpg -> art/projects/). Cellar, Desalinator,
	# (Cellar, Desalinator, Museum and Shrine got art on 2026-11-10.)
	"treehouse": ["treehouse", 190.0, 0.0, "projects"], "spyglass_tower": ["spyglass_tower", 62.0, 0.0, "projects"],
	"shellphone": ["shellphone", 70.0, 0.0, "projects"], "coconut_radio": ["coconut_radio", 64.0, 0.0, "projects"],
	"windmill": ["windmill", 96.0, 0.0, "projects"], "lighthouse": ["lighthouse", 62.0, 0.0, "projects"],
	"glider": ["glider", 110.0, 0.0, "projects"], "submarine": ["submarine", 96.0, 0.0, "projects"],
		"desalinator": ["desalinator", 120.0, 0.0, "projects"], "cellar": ["cellar", 120.0, 0.0, "projects"],
		"museum": ["museum", 120.0, 0.0, "projects"], "shrine": ["shrine", 100.0, 0.0, "projects"],
		# 2026-11-10 batch (tools/beached2_art_new.py); the sand tile is part of each picture
		"frond_shelter": ["frond_shelter", 140.0, 0.0], "fish_trap": ["fish_trap", 110.0, 0.0],
		"sos_flag": ["sos_flag", 64.0, 0.0], "canopy": ["canopy", 140.0, 0.0],
		"smokehouse": ["smokehouse", 120.0, 0.0], "kiln": ["kiln", 100.0, 0.0],
		"sundial": ["sundial", 96.0, 0.0], "bamboo_clump": ["bamboo_clump", 100.0, 0.0], "raft_section": ["raft_section", 110.0, 0.0]}
## Recipe stations -> where the work happens (recipes.json "station").
const STATIONS := {
	"camp": Vector2(-226, 66), "anchors": Vector2(-372, -209), "shallows": Vector2(-376, 358),
	"beach": Vector2(522, 358), "garden": Vector2(447, 66),
}
## A station that is a structure: it must be built first.
const STATION_STRUCTURE := {"campfire": "campfire", "stump": "crafting_stump", "rack": "drying_rack", "kiln": "kiln"}

## Action timings and costs the design leaves open (real minutes; energy from balance.json where it
## has a key: haul / chop / fish / craft / explore / walk).
const ACT := {
	# minutes are REAL minutes (0.1 = 6 s). Early actions are quick on purpose (owner, 2026-11-09);
	# energy is per action, scaled down with the time (the old 10-minute hauls cost 10).
	"haul": {"min": 0.35, "energy": 4.0},
	"look": {"min": 0.08, "energy": 0.0},      # the opening's "look around" spots (LOOKS)
	"dismantle": {"min": 0.2, "energy": 1.0},  # take a built thing apart (the frond bed, for the shelter roof)
	"gather": {"min": 0.2, "energy": 1.5},
	"shake": {"min": 0.2, "energy": 1.5},
	"chop": {"min": 0.9, "energy": 6.0},
	"fish": {"min": 0.7, "energy": 3.0},
	"seawater": {"min": 0.1, "energy": 1.0},
	"inspect": {"min": 0.1, "energy": 0.0},
	"fuel": {"min": 0.1, "energy": 0.0},
	"light": {"min": 0.25, "energy": 2.0},
	"tally": {"min": 0.1, "energy": 0.0},
	"shore": {"min": 0.5, "energy": 3.0},
	"nap": {"min": 30.0, "energy": 0.0},
	"empty_trap": {"min": 0.3, "energy": 1.0},
	"spear": {"min": 0.5, "energy": 2.0},
	"enter": {"min": 0.015, "energy": 0.0},      # through a door of the cave
	"cave": {"min": 0.06, "energy": 0.0},        # look at, bathe in or reach into something in there
	"plant": {"min": 0.3, "energy": 2.0},
	"harvest": {"min": 0.3, "energy": 1.5},
}
## The wrecked crate is one of the first missions: 5 seconds flat (owner 2026-12-26; other salvage keeps "haul").
const CRATE_SECS := 5.0
## Crafting: tier 1-2 recipes take this fraction of the design's minutes, tiers 3-4 the second one.
## Owner 2027-01-01: "make the time delay for quests not excessive" (chop was 6 min, fish 3, tiers 1-2 0.2, 3-4 full).
# const CRAFT_EARLY_MULT := 0.2
const CRAFT_EARLY_MULT := 0.06
const CRAFT_LATE_MULT := 0.2
## The story's own waits (the opening's three sleeps, its one-hour shelter, the nap quest) keep their length on the
## island's clock, but the clock races through each in about this many seconds: the sun visibly flies across the sky.
const STORY_LAPSE_S := 10.0
## A Grand Project's "days" in beached2_projects.gd are this many hours each (real days until 2027-01-01).
const PROJECT_DAY_H := 4.0
## The palm basket: this many more per gathering trip. The storage chest: chance that a use of a tool does not wear it.
const BASKET_EXTRA := 2
const CHEST_TOOL_SAVE := 0.5
## What chopping a palm gives (CRAFTING.md: trunk from chopped palms).
const CHOP_LOOT := [["trunk", 2], ["frond", 6], ["stick", 4]]
## Fishing (GDD §5 / QUESTS S19 boot): weights out of 100. The first catch is always a small fish.
const FISH_TABLE := [["fish_small", 70], ["fish_big", 8], ["boot", 5], ["tin_can", 5], ["seaweed", 7], ["", 5]]
## Campfire fuel: hours one item adds; a new fire starts with 3 h.
## Fishing extras (2026-11-09). Bait in the bag goes on the hook: one is used per cast, the line never
## comes up empty and a big fish is this many times as likely. The spear is quicker and needs no bait.
const BAIT_BIG_MULT := 2
const SPEAR_TABLE := [["fish_small", 45], ["crab", 25], ["fish_big", 12], ["", 18]]
## The garden plot: seeds become sweet potatoes after this many hours (half with compost dug in); the very first
## crop is the quest's and comes up in GARDEN_FIRST_H.
# const GARDEN_GROW_H := 20.0
const GARDEN_GROW_H := 6.0
const GARDEN_FIRST_H := 0.15
const COMPOST_GROW_MULT := 0.5
const GARDEN_YIELD := 3            # +1 with compost; one seed always comes back
## Wax: the palms' wild bees. Chance a shake also brings down a lump of old comb (never the first shake).
const WAX_SHAKE_CHANCE := 0.06
## Things that help just by being in the bag.
const HAT_HEAT_THIRST := 1.4       # frond hat: a heatwave makes him 1.4x as thirsty instead of 2x
const NIGHT_LIGHT_MOOD := 5.0      # fish-oil lamp or torch: a better mood at night when the fire is out
const CHIME_MOOD := 2.0            # wind chime (doubled when the wind blows)
## A bottle thrown back into the sea (recipe bottle_post): the chance tomorrow's delivery brings an extra one.
const BOTTLE_REPLY_CHANCE := 0.5
const BOTTLE_REPLY_MAX := 2
## Grand Projects for bottles (2026-12-16): the Bottle Slingshot throws them farther, the Seagull Express
## carries them (every bottle gets a reply), and the gull brings a gift every GULL_GIFT_DAYS mornings.
const SLING_REPLY_CHANCE := 0.8
const SLING_REPLY_MAX := 4
const GULL_REPLY_MAX := 6
const GULL_GIFT_DAYS := 2
const GULL_GIFTS := ["shell", "shell", "sea_glass", "fish_small", "rope", "old_coin"]
## Beach Arcade and Home Cinema (2026-12-16): a small lift by being there, a bigger one (once an hour) for
## a game or a film.
const ARCADE_MOOD := 3.0
const CINEMA_NIGHT_MOOD := 3.0
const FUN_MOOD := 5.0
## Crab Whack: seconds a round lasts.
const ARCADE_SECONDS := 30.0
## Mood changes how fast he works (the opening's card says "a good mood makes everything a little better").
const MOOD_HIGH := 80.0
const MOOD_HIGH_SPEED := 0.95
const MOOD_LOW := 25.0
const MOOD_LOW_SPEED := 1.1
const FUEL_H := {"stick": 0.5, "driftwood": 2.0, "dry_frond": 0.25, "trunk": 4.0, "plank": 1.5}
const FIRE_START_H := 3.0
## T05: "3+ funny fails first". The first fire always fails this many times.
const FIRST_FIRE_FAILS := 0      # owner, 2026-11-09: "the bonfire won't build" (the 3 gag fails read as a bug)
const FIRE_FAIL_CHANCE := 0.25

## Eating and drinking (GDD §5 lists the foods; amounts are ours). nausea = chance; raw fish's first
## time always (T04 gag).
const FOOD := {
	"coconut": {"verb": "drink", "food": 8, "water": 20, "gives": [["coconut_shell", 1], ["husk_fiber", 3]]},
	"fish_small": {"verb": "eat", "food": 12, "water": 0, "nausea": 0.4},
	"fish_big": {"verb": "eat", "food": 22, "water": 0, "nausea": 0.4},
	"fish_cooked": {"verb": "eat", "food": 25, "water": 0, "gives": [["fish_bone", 1]], "cooked": true},
	"fish_dried": {"verb": "eat", "food": 20, "water": -5},
	# 2026-11-09
	"crab": {"verb": "eat", "food": 10, "water": 0, "nausea": 0.4},
	"crab_cooked": {"verb": "eat", "food": 22, "water": 0, "gives": [["shell", 1]], "cooked": true},
	"fish_stew": {"verb": "eat", "food": 35, "water": 15, "cooked": true},
	"seaweed_crisps": {"verb": "eat", "food": 8, "water": -3},
	"sweet_potato": {"verb": "eat", "food": 10, "water": 0},
	"sweet_potato_roast": {"verb": "eat", "food": 30, "water": 0, "cooked": true},
	"bandage": {"verb": "heal", "food": 0, "water": 0, "hp": 25},
}
const NAUSEA_WATER := -10.0
const NAUSEA_H := 3.0

## Sleeping and asleep drain: food / water drain at half speed while asleep or napping (design gap).
const SLEEP_DRAIN_MULT := 0.5
## Beds from worst to best (balance.json sleep_restore_per_h keys + frond_shelter from the errata).
const BED_RANK := ["sand", "frond_bed", "hammock", "frond_shelter", "tent", "tent_mattress", "treehouse", "moss_bed"]
const SHADED_BEDS := ["hammock", "frond_shelter", "tent", "tent_mattress", "treehouse", "moss_bed"]
const SHELTERED_BEDS := ["frond_shelter", "tent", "tent_mattress", "treehouse", "moss_bed"]
const RESTED_H := 16.0           # how long the Rested buff lasts
const SANDY_H := 8.0             # how long Sandy lasts
const COLLAPSE_WAKE_ENERGY := 40.0  # collapse: sleeps on the sand until this much energy
const FAINT_WAKE_HP := 25.0      # HP 0: wakes next morning with this much HP
const DAY_NAP_MAX_H := 4.0       # "Sleep" by day: until rested, at most this long
const QUEUE_MAX := 3             # KICKOFF M1 said 5; owner 2026-11-19: 3 tops
const LOW_BAR := 25.0            # a bar under this pulses + a thought bubble
## Shore delivery: what never washes ashore (made on the island, or cave-only).
const NOT_ASHORE := ["stone", "sand", "seawater", "fish_guts", "husk_fiber", "coconut_shell", "trunk",
	"dry_frond", "clay", "fish_small", "fish_bone", "bait", "fish_big"]   # wax may wash up (candle stubs), 2026-11-09
const RARITY_LETTER := {"common": "C", "uncommon": "U", "rare": "R", "mythic": "M"}

## Weather states (GDD §8). The controller (M4) is deterministic: engine.weather_at(t).
const WEATHER := ["clear", "cloudy", "overcast", "drizzle", "rain", "storm", "fog", "wind", "heatwave", "cold_snap"]
const RAINY := ["drizzle", "rain", "storm"]
## Sea motion per weather (0..1): the water shader's amplitude.
const SEA := {"clear": 0.35, "cloudy": 0.45, "overcast": 0.5, "drizzle": 0.55, "rain": 0.65, "storm": 1.0,
	"fog": 0.3, "wind": 0.8, "heatwave": 0.25, "cold_snap": 0.5}

## What to do for each tutorial quest (the HUD's goal line; quests themselves: tutorial_quests.json).
const QUEST_HINTS := {
	"T01": "Tap the castaway. Someone has to get this day started.",
	"T02": "Tap the wrecked crate to open it.",
	"T03": "🔨 Craft a fishing pole (stick + rope + hook, needs the knife).",
	# "T04": "Tap the shallows to fish.",
	"T04": "Walk to the water's edge under the arrow and press X, or tap the water. The fishing pole does the rest.",
	"T05": "Make a spark kit, then build a campfire (8 stones, 5 sticks).",
	"T06": "Salvage the sailcloth, then hang the hammock between palms A and B.",
	"T07": "Shake a palm for a coconut, then drink it from the 🎒 bag.",
	# "T08": "Make a stone axe, then chop palm C (right of the rocks).",
	"T08": "Make a stone axe, then chop down a palm (any but A and B: they hold the hammock).",
	# "T09": "Build a frond shelter (25 fronds, 6 sticks, 4 rope).",
	"T09": "Build a frond shelter on the crafting stump (20 fronds, 6 sticks, 4 rope, 1 trunk).",
	# "S01": "Bag too full? Weave a palm basket (6 fronds, 1 rope): +18 bag slots while it is in the bag.",
	# "S01": "Weave a palm basket (6 fronds, 1 rope): +18 bag slots. Rope: drink coconuts, then twist 6 husk fibres in 🔨 Craft.",
	"S01": "Weave a palm basket (6 fronds, 1 rope): every gathering trip brings 2 more. Rope: drink coconuts, then twist 6 husk fibres in 🔨 Craft.",
	"T10": "The sea brings a bottle every morning. Haul in the pile by the water, then tap the bottle in the 🎒 bag.",
	"T11": "Take a power nap in the shade: tap the hammock (or tap her). The clock flies while she dozes.",
	# "T12": "Build a crafting stump, then scratch a tally mark on it.",
	"T12": "Tap the crafting stump and scratch a tally mark on it.",
	"T13": "Cook a fish on the campfire: tap the fire while it burns.",
	# "T14": "Build a rain catcher (the barrel + 4 fronds). It fills when it rains.",
	# "T15": "Build a fish trap in the shallows (8 sticks, 3 rope).",
	"T14": "Water first. Haul in the old barrel on the beach, then build a rain catcher (the barrel + 4 fronds). It fills when it rains.",
	"T15": "Build a fish trap in the shallows (8 sticks, 3 rope): it fishes while you are away. A drunk coconut leaves 3 husk fibres; 6 make a rope.",
	"T16": "Make a shell shovel at the crafting stump (shell, stick, rope).",
	"T17": "Dig a garden plot: 🔨 Craft, needs the shovel.",
	"T18": "Plant seeds: tap the garden plot. Compost in the bag makes them grow twice as fast.",
	# "T19": "Wait for the plants (about a day), then harvest the garden plot.",
	"T19": "The first crop is a fast one: about ten minutes. Then harvest the garden plot.",
	"T20": "Drag a stick onto a stone in the 🎒 bag to work out the sundial, then build it (1 stick, 12 stones).",
	"C01": "Something hums behind the camp. Go to the big rock and listen.",
	"C02": "🔨 Craft a torch (stick + cloth scrap + fish oil). If a part is missing, look at the shore pile.",
	"C03": "🔨 Craft the cave entrance (3 planks + rope, with the torch in the bag).",
	"C04": "Go into the big rock and look at the painted wall.",
	"C05": "Put three different finds on the shelves in the Hall: a shell, driftwood, sea glass... Each gets its label.",
	"C06": "The dark door in the Hall leads to the Tide Room. It is open only while the tide is low. If it is shut, doze at the door: the clock flies.",
	"C07": "Look into the three tide pools. Every low tide fills them again.",
	"C08": "Turtle eggs, out in the open. Put a fence round them (4 sticks).",
	"C09": "Build a bridge over the channel: 🔨 Craft it in the Tide Room (2 trunks + 2 rope).",
	"C10": "Somebody lives behind the Tide Room. Cross the bridge and look at the desk.",
	"C11": "Make a bed of glowing moss: 🔨 Craft it in the Glow Room (10 fronds + 4 seaweed).",
	"C12": "Lie down on the moss bed. The clock flies while she sleeps.",
}

const DEBRIS_NAMES := {"crate": "wrecked crate", "planks": "pile of planks", "sailcloth": "torn sailcloth",
	"barrel": "old barrel", "oar": "broken oar"}

## The tutorial's journal lines (tutorial_quests.json "journal_en"), listed here so `hub.py i18n` finds
## them: the journal shows them through tr(). Keep in step with the JSON (tools/test_beached2.gd checks).
const QUEST_JOURNAL := [
	"Day 1. Still here. Shocking.",
	"A crate. Contents: rope, a hook, a knife. Christmas came early.",
	"I made a fishing pole. Humanity is proud.",
	"Ate it raw. Regretted it instantly.",
	"Fire. After a lot of failing. Do not ask how many times.",
	"Hammock. Five stars. Would swing again.",
	"Coconut water: the sea's apology.",
	"Tree: 0. Me: 1.",
	"A roof! Civilization is back, baby.",
	"A basket. My pockets are finally bigger than my problems.",
	"Mail! No bills. Best island ever.",
	"30 minutes of nothing. Perfect.",
	"Day counter started. Cheerful.",
	"Cooked fish. It tastes like not being sick.",
	"A barrel that waits for rain. We have that in common.",
	"A trap that fishes while I nap. Peak engineering.",
	"A shovel made of a shell. Somewhere a hardware store weeps.",
	"A patch of dirt with ambitions.",
	"Planted. Now we wait. I am excellent at waiting.",
	"Sweet potatoes. I grew food. On purpose.",
	"A sundial. Now I know exactly how late nobody is.",
	"I knocked on the big rock. It answered. In writing.",
	"A torch. Darkness: you have been warned.",
	"The way into the rock is open. Two torches and some planks. Very welcoming. Very ominous.",
	"The walls are covered in paintings. Of me. The likeness is rude.",
	"Opened an exhibition. Admission is free. Attendance is me.",
	"The sea left the room, so I walked in.",
	"Three tide pools, three little worlds. I am the weather in all of them.",
	"Built a fence for some eggs. Best neighbours I have had.",
	"A bridge. It holds. I am as surprised as the bridge.",
	"Found the Tenant. It is me. It has apparently always been me.",
	"A bed of glowing moss. My own night light, and I can lie on it.",
	"Slept under the glow. Woke up to a letter from myself. I write well.",
]

# ------------------------------------------------------------------ lines (DIALOGUE.md, EN; ES in es.json)

const LINES := {
	# everything she was told to do is done (owner 2027-01-01: "notifications when the player has completed all actions")
	"all_done": ["Done. All of it. What now, boss?", "To-do list: empty. Like the horizon.", "Finished! I accept payment in sandwiches.",
		"That's everything. I'd clock out, but I live here."],
	# her own cheers and grumbles (owner 2026-12-16): idle by mood, and now and then when told to do something
	"idle_happy": ["Woo! Still alive!", "Look at me, thriving.", "Best. Island. Ever.", "Who needs Wi-Fi?"],
	"idle_elated": ["WOOHOO! I LOVE THIS ROCK!", "I am the queen of this beach!", "Nothing can stop me now!"],
	"idle_grumpy": ["Sand. In everything. Again.", "My feet hurt. My everything hurts.", "This island has terrible reviews.",
		"I want a sandwich. A real one."],
	"idle_miserable": ["Why me? Why THIS island?", "I hate sand. I hate coconuts. I hate the sea.", "Nobody is coming. Nobody."],
	"cmd_happy": ["On it!", "Sure thing!", "Happy to!"],
	"cmd_elated": ["YES! Let's GO!", "Best idea ever!", "Watch me!"],
	"cmd_grumpy": ["Fine. FINE.", "Do it yourself... oh wait.", "Ugh. Okay."],
	"cmd_miserable": ["Why do I even bother?", "Whatever. Nothing matters.", "Can't a castaway just lie down?"],
	# talking to the pet parrot (2026-12-16): its answers
	"parrot": ["Squawk! Pretty bird!", "SQUAWK! Coconut!", "Rawk! Nobody is coming!", "Hello! Hello! HELLO!", "Rawk! Sand in everything!",
		"Squawk! Who's a good castaway?"],
	# the easter eggs' own lines (owner 2026-12-16): Heather in English, Emilia in Spanish in both languages
	"egg_heather": ["Heather does NOT do sand.", "This is not the holiday I booked.", "Someone get me a latte. And a helicopter.",
		"My hair was perfect before this.", "If anyone asks, I'm on a retreat.", "I could totally be an influencer here. If there was Wi-Fi."],
	"egg_emilia": ["¡Qué calor, por favor!", "Esto no sale en las fotos de vacaciones.", "¡Mamá, sácame de aquí!",
		"¿Alguien tiene protector solar?", "Emilia no nació para esto.", "¡Ay, mi pelo!"],
	"wake": ["Another day in paradise. Said no one, ever.", "Oh good, you're back. I was talking to the coconut.",
		"I've decided the sea owes me money."],
	# "day1": ["Day 1. Still here. Shocking."],
	# her very first words on a new island (owner 2026-12-16: "first thing she says... doesnt make any sense!")
	"day1": ["Ugh... where am I? A beach. A wreck. Okay. Okay. Don't panic."],
	"idle": ["I have a five-year plan. Year one: sand. Years two to five: more sand.", "Day job: castaway. Benefits: coconuts.", "If a palm falls and only I hear it, can I send myself the bill?",
		"I'd complain to the management, but I think that's me.", "Somewhere, someone is stuck in a meeting. I win.",
		"If I stare at the horizon long enough, it'll blink.", "I name this rock Gary.", "Seagull: 1. Me: 0.",
		"Is that a ship? ...No. Cloud. Always a cloud."],
	"fire_fail": ["Humanity's first invention. I'm failing humanity's first invention.", "Fire! ...Smoke. It's mostly smoke.",
		"Spark. Spark. Spark. Nothing. Classic."],
	"fire_ok": ["Warm. Finally, something on this island likes me."],
	"fish": ["Fish are just wet vegetarians with attitude.", "Dinner is served. By me. To me. Five stars."],
	"boot": ["Got one! ...It's a boot."],
	"nothing": ["The fish sent their regrets."],
	"food": ["My stomach is filing a complaint."],
	"water": ["Thirsty. The ocean mocks me."],
	"energy": ["Tired. Not 'sleepy' tired. 'Existential' tired.", "I'd kill for a nap. Or just a nap."],
	"hp": ["I don't feel great. Like, medically."],
	"sleep_sand": ["Sand. In places sand should not be."],
	"sleep_hammock": ["Five stars. Would swing again."],
	"sleep_roof": ["A roof! I've gone full civilization."],
	"rested": ["Full energy. Still stranded."],
	"collapse": ["Nope. Floor time."],
	"faint": ["Everything is... spinny."],
	"craft": ["Rope. The duct tape of the sea.", "I made a thing. The thing is... a thing.",
		"Engineer? No. Stubborn? Absolutely."],
	"nausea": ["Raw fish. Bold choice. Wrong choice."],
	"seawater": ["Salt water makes you thirstier. Even I know that."],
	"cave": ["The rock is breathing. Probably the wind. Probably."],
	"full": ["No room. My pockets have a limit, unlike my problems."],
	"bottle": ["Mail! No bills. Best island ever.", "A bottle. Please be a pizza menu."],
	"shore": ["The sea delivered. No signature needed."],
	"chop": ["Timber! ...Sorry, tree."],
	"tally": ["One more line. Art, really."],
	"rain": ["Free shower. Finally, a perk."],
	"storm": ["The sky is yelling at me. Rude."],
	"heat": ["I'm now the color of regret."],
	"cold": ["I'd trade my dignity for a blanket."],
	"fog": ["Ah yes. Visibility: zero. Mood: matching."],
	"busy": ["One thing at a time. Five, tops."],
	"combine_none": ["Those two don't go together. I checked. Twice.", "Nope. That's just two things touching.",
		"Science says no."],
	"discover": ["Eureka. Or sunstroke. Either way, a new recipe.", "I'm basically an inventor now."],
	"broke": ["And it broke. Of course it broke."],
	"spoiled": ["Something in my bag smells like a decision I regret."],
	"no_nap": ["Two naps a day. Even I have standards."],
	"blunt": ["My knife now has the cutting power of a spoon."],
	"spear": ["Got one! The sea is down one resident.", "Stab first, apologise later."],
	"harvest": ["I grew this. Me. With dirt.", "Farm to table. The table is my lap."],
	"heal": ["Seaweed on a wound. My doctor would faint. Also: no doctor."],
	"bottle_sent": ["Dear whoever: send help. Or snacks. Mostly snacks."],
}

## Curated bottle notes (B08 "Message of the Day" style; checked facts, GDD §1 pillar 6).
const BOTTLE_NOTES := [
	"Fun fact: high tide comes back about every 12 h 25 min.",
	"Fun fact: the Moon goes from new to new in about 29.5 days.",
	"Never drink seawater: the salt makes your body lose more water than you drank.",
	"Coconut water is safe to drink straight from a young green coconut.",
	"A reef knot joins two ropes of the same thickness. Right over left, then left over right.",
	"Smoke by day and fire by night are the classic signals for rescue.",
	"Fish spoil fast in the heat: cook them, or dry them in the sun and wind.",
	# 2027-01-01 (owner: "whimsycal, cynical, humorous, or logical!")
	"Dear finder: the warranty on your island has expired.",
	"Your message is important to us. You are number 4,812 in the queue. Please hold.",
	"Help! I am trapped in a bottle factory. They make us write these.",
	"Out of office: I am on a desert island without email. I have never been happier.",
	"We tried to deliver your rescue, but nobody was home. Next attempt: soon.",
	"Congratulations! You are our 1,000,000th castaway. Collect your prize on the mainland.",
	"The stars do not twinkle. It is the moving air between you and them.",
	"Island review: one star. No Wi-Fi, too much beach. The crab was rude.",
	"If you can read this, the bottle worked. If you cannot, please say so.",
]

## --- Weather controller + tides (M4, GDD section 4 and 8) ---
const WEATHER_BLOCK_S := 10800.0   # a spell of weather lasts 3 h (two blocks can merge into one 6 h spell)
const FORECAST_BASE_H := 12        # barometer (GDD section 8)
const FORECAST_PER_LEVEL_H := 3    # weather sense extends it
const TIDE_MIN := 745.0            # 12 h 25 min
const LOW_TIDE := 0.2              # level under this = low tide (the reef shows)
## Weights per season (summer / autumn / winter / spring of the player's hemisphere).
const WEATHER_WEIGHTS := {
	"summer": {"clear": 30, "cloudy": 15, "overcast": 8, "drizzle": 6, "rain": 8, "storm": 8, "fog": 3, "wind": 10, "heatwave": 12},
	"autumn": {"clear": 25, "cloudy": 20, "overcast": 14, "drizzle": 10, "rain": 10, "storm": 5, "fog": 8, "wind": 8},
	"winter": {"clear": 22, "cloudy": 18, "overcast": 14, "drizzle": 8, "rain": 8, "storm": 4, "fog": 8, "wind": 8, "cold_snap": 10},
	"spring": {"clear": 30, "cloudy": 18, "overcast": 8, "drizzle": 8, "rain": 10, "storm": 5, "fog": 5, "wind": 14},
}
const WEATHER_ICON := {"clear": "☀", "cloudy": "⛅", "overcast": "☁", "drizzle": "🌦", "rain": "🌧", "storm": "⛈",
	"fog": "🌫", "wind": "💨", "heatwave": "🔥", "cold_snap": "❄"}
const WEATHER_NAMES := {"clear": "Clear sky", "cloudy": "Cloudy", "overcast": "Overcast", "drizzle": "Drizzle", "rain": "Rain",
	"storm": "Storm", "fog": "Fog", "wind": "Windy", "heatwave": "Heatwave", "cold_snap": "Cold snap"}
## Low tide uncovers the reef: one extra find when gathering shells or seaweed.
const REEF_SPOTS := ["shells", "seaweed"]
const REEF_TABLE := [["shell", 38], ["seaweed", 24], ["salt", 14], ["sea_glass", 12], ["conch_shell", 7], ["bottle", 4], ["pearl", 1]]
## Fog brings more bottles; rain makes fish bite; wind shakes coconuts down faster.
const FOG_EXTRA_BOTTLE := 1
const RAIN_FISH_BONUS := 0.12      # chance a "nothing" becomes a catch while it rains
const WIND_REGROW_MULT := 2.0

## --- Grand Projects (beached2_projects.gd) ---
const TREEHOUSE_RATE := 26.0       # 20 energy an hour x1.3 (GDD / CRAFTING.md GP07)
const DESALINATOR_THIRST := 0.4    # thirst drains 60 % slower
# const CELLAR_SLOTS := 20      # no bag limit since 2027-01-01
const PARROT_MOOD := 4.0      # the pet parrot in its cage lifts her mood a little (2026-12-16)
const SHRINE_LUCK := 1.1           # uncommon / rare / mythic weights x1.1 on the shore roll
const TOWER_FORECAST_H := 6

## --- Sky events, streak, curated bottles (2026-11-09) ---
const TROPICAL_CHANCE := 0.15      # of storm spells, a rare "tropical" one (GDD section 8): 3 extra shore rolls
const ECLIPSE_CHANCE := 0.35       # of new-moon days
const FULL_MOON_WIDTH := 0.035     # phase within this of 0.5 = full moon
const MOON_FISH_CHANCE := 0.2      # a full-moon night catch is a pearl
## Login streak (balance.json login): rewards by day of the 30-day calendar; 7 / 14 / 28 add a shore roll.
const STREAK_BONUS_DAYS := [7, 14, 28]
const STREAK_REWARDS := {
	1: [["stick", 3]], 2: [["frond", 4]], 3: [["stone", 4]], 4: [["shell", 3]], 5: [["rope", 1]],
	6: [["seaweed", 3]], 7: [["sea_glass", 1]], 8: [["stick", 4]], 9: [["frond", 5]], 10: [["salt", 2]],
	11: [["stone", 5]], 12: [["rope", 1]], 13: [["shell", 4]], 14: [["charcoal", 2]], 15: [["stick", 5]],
	16: [["frond", 6]], 17: [["fish_oil", 1]], 18: [["stone", 6]], 19: [["rope", 2]], 20: [["cloth_scrap", 2]],
	21: [["sea_glass", 1]], 22: [["stick", 6]], 23: [["frond", 6]], 24: [["nail", 2]], 25: [["rope", 2]],
	26: [["salt", 3]], 27: [["shell", 5]], 28: [["pearl", 1]], 29: [["plank", 1]], 30: [["amber", 1]],
}
const BOTTLE_PEN_PALS := ["Marta (island 4)", "Old Bram", "Someone called Dot", "A very polite gull", "Captain Nobody", "Priya (island 9)"]
const TIER2_NEEDS_TIER1 := 2       # craft tree: tier-2 recipes appear after two tier-1 things are made

## Day 1 checklist (owner, 2026-11-09: "collect some stuff quickly, make the basic base, enough to use up
## your energy and go to bed"). Shown on the HUD goal line before the tutorial quests; the tutorial still runs.
const START_ENERGY := 65.0
const INTRO := [
	{"key": "got:stone", "need": 8, "hint": "Gather pebbles", "long": "Collect some pebbles: ✋ in the castaway's menu, or tap the stones."},
	{"key": "got:stick", "need": 6, "hint": "Gather sticks", "long": "Collect some sticks."},
	{"key": "got:frond", "need": 10, "hint": "Gather palm fronds", "long": "Collect palm fronds."},
	{"key": "made:frond_bed", "need": 1, "hint": "Craft a frond bed", "long": "Make a frond bed in 🔨 Craft."},
	{"key": "slept", "need": 1, "hint": "Go to bed", "long": "Tired? Go to bed: 💤 (or the Y button)."},
]

## The opening story (owner 2026-12-16, "a Main mission, and that main mission have parts / steps listed
## underneath"): MISSIONS are the main missions, TUT their steps in order (each names its `mission`). The HUD
## shows the current mission with all its steps (done / now / to come); a step with `card` is a "Got it" card
## about a HUD part, not a task, and is not listed.
## Step keys: `show` = HUD parts that appear when the step starts (a, b, bag, craft, hp, food, water, energy,
## mood, clock, journal, pause); `reqs` = [stat key, amount] ("have:<item>" = in the bag now, "looked:<spot>" =
## a LOOKS spot inspected); `objective` = what glows; `say` = her line when the step starts, `done_say` when it
## ("bag:<item>" = use that item from the bag: the bag button and the item's slot glow);
## is done; `on` = story events when it starts (storm_brewing, fire_fuel); `crafts` = recipes the 🔨 list
## offers from this step on (the opening hands them out as they are needed).
## The old opening (walk / buttons / pebble / bag / pebbles / wood / spark / fire / hp / food / water / energy /
## mood / clock / journal) and the Day 1 checklist (INTRO) were replaced on 2026-12-16; INTRO still runs for
## islands started before.
const MISSIONS := {
	"wash_up": {"title": "Wash up"},
	"fire": {"title": "Make a fire"},
	"bed": {"title": "Make a bed"},
	"sleep": {"title": "Get some sleep"},
	"water": {"title": "Find something to drink"},
	"food": {"title": "Find something to eat"},
	"rest": {"title": "Sleep better"},
	"shelter": {"title": "Make a shelter"},
}
## "or": a stat that also finishes the step. Walking and A / B are only practice: a player who taps straight to
## the crate has moved on (owner 2026-12-26: the crate opened and the mission stayed on "Try A and B").
## "short_pc" / "long_pc": the words with a mouse and keyboard (owner 2026-12-26: "maybe its gotta be to use the mouse?").
const TUT := [
	{"id": "walk", "mission": "wash_up", "short": "Walk around", "short_pc": "Walk: click the sand, or W A S D", "long": "Push the left stick (or WASD) to walk, or tap the sand. Shift or a double tap runs.",
		"reqs": [["tut:walk", 1]], "or": "ev:crate_opened", "show": ["a", "b", "bag", "craft", "pause"]},
	{"id": "buttons", "mission": "wash_up", "short": "Try A and B", "short_pc": "Look around: drag with the mouse",
		"long_pc": "Hold the left mouse button and drag to turn the view; the wheel goes nearer or further. Space jumps, C crouches, E uses what is close, Q opens crafting.", "long": "A jumps, B crouches. X uses what is close, Y opens crafting. Press A, then B.",
		"reqs": [["tut:ab", 1]], "or": "ev:crate_opened"},
	{"id": "crate", "mission": "wash_up", "short": "Open the crate", "short_pc": "Click the crate to open it", "long": "Walk to the wrecked crate and press X, or tap it.",
		"reqs": [["ev:crate_opened", 1]], "objective": ["debris:crate"]},
	{"id": "bag", "mission": "wash_up", "short": "Look in your bag", "long": "Tap the backpack, top right. Rope, a hook and a knife!",
		"reqs": [["tut:bag", 1]], "done_say": "Rope, a hook, a knife. Okay. I can work with this."},
	{"id": "pebbles", "mission": "fire", "short": "Gather pebbles", "long": "Walk to the stones under the arrow and press X.",
		"reqs": [["got:stone", 9]], "objective": ["spot:stones"], "say": "First things first: fire. Fire means... civilisation. Sort of.",
		"crafts": ["spark_kit", "campfire"]},
	{"id": "sticks", "mission": "fire", "short": "Gather sticks", "long": "Six sticks from the pile by the palms.",
		"reqs": [["got:stick", 6]], "objective": ["spot:sticks"]},
	{"id": "dry_frond", "mission": "fire", "short": "Find a dry frond", "long": "One dry frond from the brown pile under the arrow: it catches the spark.",
		"reqs": [["got:dry_frond", 1]], "objective": ["spot:dry_fronds"]},
	{"id": "spark", "mission": "fire", "short": "Make a spark kit", "long": "Press Y (or the 🔨 button) and make a spark kit.",
		"reqs": [["made:spark_kit", 1]], "objective": ["craft"]},
	{"id": "fire", "mission": "fire", "short": "Build a campfire", "long": "Craft a campfire: 8 stones and 5 sticks.",
		"reqs": [["ev:structure_built:campfire", 1]], "objective": ["craft"]},
	{"id": "fronds", "mission": "bed", "short": "Gather palm fronds", "long": "Ten fronds from the pile under the palms.",
		"reqs": [["got:frond", 10]], "objective": ["spot:fronds"], "say": "It'll get dark eventually. I need somewhere to sleep that isn't sand.",
		"crafts": ["frond_bed"]},
	{"id": "frond_bed", "mission": "bed", "short": "Make a frond bed", "long": "Press Y (or 🔨) and make a frond bed.",
		"reqs": [["made:frond_bed", 1]], "objective": ["craft"]},
	{"id": "sleep_bed", "mission": "sleep", "short": "Sleep on the frond bed", "long": "Tap the bed (or tap her) and choose Sleep. Half an hour.",
		"reqs": [["ev:woke:frond_bed", 1]], "objective": ["structure:frond_bed"], "say": "So tired. Just a quick lie-down...",
		"done_say": "Ow. My back. Fronds are NOT a mattress. Worst sleep of my life."},
	{"id": "water", "mission": "water", "short": "Meet your thirst", "long": "Water. Coconuts and rain catchers fill it. The sea does not.",
		"card": true, "show": ["water"], "say": "And I'm SO thirsty. My mouth is like sandpaper."},
	{"id": "look_water", "mission": "water", "short": "Look around for water", "long": "Walk to each arrow. She looks around on her own.",
		"reqs": [["looked:w_rocks", 1], ["looked:w_jungle", 1], ["looked:w_palm", 1]], "objective": ["look"]},
	{"id": "shake", "mission": "water", "short": "Shake a palm", "long": "Stand by a palm and press X: shake it for a coconut.",
		"reqs": [["have:coconut", 1]], "objective": ["palm:E"]},
	{"id": "drink", "mission": "water", "short": "Drink the coconut", "long": "Open the 🎒 bag and tap the coconut.",
		"reqs": [["ev:drank:coconut", 1]], "objective": ["bag:coconut"], "done_say": "Oh, that's GOOD. Coconut water: the sea's apology."},
	{"id": "food", "mission": "food", "short": "Meet your hunger", "long": "Food. Fish, coconuts and cooked meals fill it.",
		"card": true, "show": ["food"], "say": "Better! ...But now I'm starving. What is there to eat around here?"},
	{"id": "look_food", "mission": "food", "short": "Look around for food", "long": "Walk to each arrow. She looks around on her own.",
		"reqs": [["looked:f_crabs", 1], ["looked:f_weed", 1], ["looked:f_fish", 1]], "objective": ["look"]},
	{"id": "bamboo", "mission": "food", "short": "Cut some bamboo", "long": "The bamboo clump at the edge of the jungle: press X.",
		"reqs": [["got:bamboo", 1]], "objective": ["spot:bamboo"], "crafts": ["bamboo_pole", "bamboo_fishing_pole", "cook_fish"]},
	{"id": "bamboo_pole", "mission": "food", "short": "Split the bamboo", "long": "Press Y (or 🔨) and split the bamboo into poles with the knife.",
		"reqs": [["ev:crafted:bamboo_pole", 1]], "objective": ["craft"]},
	{"id": "pole", "mission": "food", "short": "Make a fishing pole", "long": "A bamboo pole, rope and the hook.",
		"reqs": [["ev:crafted:fishing_pole", 1]], "objective": ["craft"]},
	{"id": "catch", "mission": "food", "short": "Catch a fish", "long": "Walk to the water's edge under the arrow and press X, or tap the water.",
		"reqs": [["ev:caught", 1]], "objective": ["shallows"]},
	{"id": "cook", "mission": "food", "short": "Cook the fish", "long": "Tap the campfire, or press Y (🔨) by the fire: cook the fish.",
		"reqs": [["ev:crafted:fish_cooked", 1]], "objective": ["structure:campfire"], "on": ["fire_fuel"]},
	{"id": "eat", "mission": "food", "short": "Eat the fish", "long": "Open the 🎒 bag and tap the cooked fish.",
		"reqs": [["ev:ate:fish_cooked", 1]], "objective": ["bag:fish_cooked"], "done_say": "Mmm! Yummy. ...But that bed was NOT comfy."},
	{"id": "energy", "mission": "rest", "short": "Meet your energy", "long": "Energy. Work uses it. Sleep in a bed brings it back.",
		"card": true, "show": ["energy"]},
	{"id": "sailcloth", "mission": "rest", "short": "Salvage the sailcloth", "long": "The torn sailcloth down by the water: press X.",
		"reqs": [["ev:hauled:sailcloth", 1]], "objective": ["debris:sailcloth"], "say": "That sail by the water... that's a hammock waiting to happen.",
		"crafts": ["hammock"]},
	{"id": "hammock", "mission": "rest", "short": "Hang the hammock", "long": "Press Y (or 🔨): hang the hammock between the two palms.",
		"reqs": [["ev:structure_built:hammock", 1]], "objective": ["craft"]},
	{"id": "sleep_hammock", "mission": "rest", "short": "Sleep in the hammock", "long": "Tap the hammock (or tap her) and choose Sleep. Four hours.",
		"reqs": [["ev:woke:hammock", 1]], "objective": ["structure:hammock"],
		"done_say": "Now THAT is sleep. I feel like a whole new castaway."},
	{"id": "hp", "mission": "rest", "short": "Meet your health", "long": "Health. Look after the other bars and it looks after you.", "card": true, "show": ["hp"]},
	{"id": "mood", "mission": "rest", "short": "Watch your mood", "long": "Mood. A good mood makes everything a little better.", "card": true, "show": ["mood"]},
	{"id": "clock", "mission": "rest", "short": "Check the day", "long": "The day counter. The island runs on real time, even while you are away.", "card": true, "show": ["clock"]},
	{"id": "journal", "mission": "rest", "short": "Open your journal", "long": "Tap the scroll, top right. Missions and news live there.",
		"reqs": [["tut:journal", 1]], "show": ["journal"]},
	{"id": "supplies", "mission": "shelter", "short": "Grab pebbles and a stick", "long": "Two pebbles and a stick: for the axe and the crafting stump.",
		"reqs": [["have:stone", 2], ["have:stick", 1]], "objective": ["spot:stones", "spot:sticks"], "on": ["storm_brewing"],
		"say": "Look at those clouds... A storm is coming! This hammock won't do.", "crafts": ["stone_axe", "crafting_stump", "frond_shelter"]},
	{"id": "axe", "mission": "shelter", "short": "Make a stone axe", "long": "Press Y (or 🔨): a stone, a stick and rope.",
		"reqs": [["ev:crafted:stone_axe", 1]], "objective": ["craft"]},
	{"id": "chop", "mission": "shelter", "short": "Chop down a palm", "long": "Any palm but the two holding the hammock: stand by it and press X.",
		"reqs": [["ev:tree_felled", 1]], "objective": ["chop"]},
	{"id": "stump", "mission": "shelter", "short": "Build a crafting stump", "long": "Press Y (or 🔨): a trunk and a stone. The shelter is made on it.",
		"reqs": [["ev:structure_built:crafting_stump", 1]], "objective": ["craft"]},
	{"id": "take_bed", "mission": "shelter", "short": "Take the frond bed apart", "long": "Tap the frond bed and take it apart: its fronds go into the roof.",
		"reqs": [["ev:dismantled:frond_bed", 1]], "objective": ["structure:frond_bed"]},
	{"id": "roof", "mission": "shelter", "short": "Gather fronds and sticks", "long": "The roof needs 20 fronds and 6 sticks.",
		"reqs": [["have:frond", 20], ["have:stick", 6]], "objective": ["spot:fronds", "spot:sticks"]},
	{"id": "build", "mission": "shelter", "short": "Build the frond shelter", "long": "Press Y (or 🔨): the shelter takes an hour. The storm is holding off. Just.",
		"reqs": [["ev:structure_built:frond_shelter", 1]], "objective": ["craft"]},
	{"id": "sleep_storm", "mission": "shelter", "short": "Sleep through the storm", "long": "Tap the shelter (or tap her) and choose Sleep. Six hours, warm and dry.",
		"reqs": [["ev:woke:frond_shelter", 1]], "objective": ["structure:frond_shelter"],
		"on": ["storm"], "say": "Just in time! Let it blow.", "done_say": "Still standing. The shelter AND me."},
]
## The opening's sleeps (owner 2026-12-16: "palm fronds... 30min? she slept bad! then the hammock, 4 hours.
## shelter...6"): hours per bed while the opening runs.
const OPENING_SLEEP_H := {"frond_bed": 0.5, "hammock": 4.0, "frond_shelter": 6.0}
## The old quests the opening covers: marked done (rewards, no journal lines) when it ends; the story goes on with S01.
const OPENING_COVERS := ["T01", "T02", "T03", "T04", "T05", "T06", "T07", "T08", "T09", "T13"]
## Places she inspects while looking for water / food (island units): pos = where the arrow is, stand = where she
## looks from, line = what she says. Walking up to one (or X / a tap) starts the look.
const LOOKS := {
	"w_rocks": {"pos": Vector2(-955, -310), "stand": Vector2(-905, -255), "line": "A puddle in the rocks. ...Salt water. Nope."},
	"w_jungle": {"pos": Vector2(-150, -340), "stand": Vector2(-150, -255), "line": "A stream bed. Dry as a bone. Of course."},
	"w_palm": {"pos": Vector2(300, -330), "stand": Vector2(290, -250), "line": "Coconuts! Way up there. There's water in those!"},
	"f_crabs": {"pos": Vector2(500, 430), "stand": Vector2(460, 400), "line": "Crabs! ...Fast. And pinchy. Not today."},
	"f_weed": {"pos": Vector2(40, 560), "stand": Vector2(40, 490), "line": "Seaweed. I'm not THAT hungry. Yet."},
	"f_fish": {"pos": Vector2(-440, 610), "stand": Vector2(-440, 520), "line": "Fish! Right there in the shallows. ...I need a fishing pole."},
}
## The order she visits them in (the arrow shows the next one only).
const LOOK_ORDER := ["w_rocks", "w_jungle", "w_palm", "f_crabs", "f_weed", "f_fish"]
## Storm in the opening: windy and cloudy from the shelter mission until the shelter stands, then a storm
## while she sleeps (hours).
const OPENING_STORM_H := 6.5
## Built things that can be taken apart (their recipe's materials come back).
const DISMANTLE := ["frond_bed"]

## HUD quest lines (under 5 words); the journal keeps the full QUEST_HINTS text.
const QUEST_SHORT := {
	"T01": "Wake up", "T02": "Open the crate", "T03": "Craft a fishing pole", "T04": "Catch a fish",
	"T05": "Build a campfire", "T06": "Hang a hammock", "T07": "Drink a coconut", "T08": "Chop a palm",
	"T09": "Build a shelter", "S01": "Weave a basket", "T10": "Open a bottle", "T11": "Take a nap", "T12": "Tally your days",
	"T13": "Cook a fish", "T14": "Build a rain catcher", "T15": "Build a fish trap", "T16": "Make a shovel",
	"T17": "Dig a garden plot", "T18": "Plant some seeds", "T19": "Harvest the garden", "T20": "Build a sundial",
	"C01": "Listen at the rock", "C02": "Make a torch", "C03": "Open the cave", "C04": "Look at the paintings",
	"C05": "Fill three shelves", "C06": "Enter the Tide Room", "C07": "Search three tide pools", "C08": "Fence the nest",
	"C09": "Build a bridge", "C10": "Look at the desk", "C11": "Make a moss bed", "C12": "Sleep on the moss",
}

extends RefCounted

## Stonewater data (pure, no Nodes, headless-testable): pack ranks, terrain types,
## the premade campaign maps and missions, and the Quick Mission generator.
## Every map is just a dictionary the engine builds a world from (wolf_pack_engine.start):
##   name, w, h (px, multiples of 32), seed, type (a MAP_TYPES key), den, landmark,
##   herds [{at, n, sp, weak}], mud [Rect2], posts [Vector2], rivals [{at, n, boss}],
##   raid [Vector2] (where raiders come from; the engine picks edge points if empty).
## A mission is a dictionary: id, map, title, brief, objectives, par (secs for the
## time star), reward (renown), limit (secs, 0 = none), waves [[secs, n, boss]].
## Objectives: hunt {n, sp?}, scout {pct}, mark {n}, reach {}, rivals {n}, defend {secs},
## orders {} (every order of the mission's `orders` list), spot {n} (find n herds),
## report {} (howl at the den after finding prey), duel {} (the alpha yields).
## Campaign missions also carry: act (1..5), rank (the body and abilities the hero has in it),
## intro / outro (story cards), guide (the scent trail to the goal is always lit), hunger (start),
## orders [{k: go|bite|flank|cut|hold, at, r, n, side, secs, text}], duel (the pack watches the alpha duel).
## Map extras: weather ("snow" / "blizzard"), night (dark veil).
## Mission extra: sky ("dawn", "day", "dusk", "overcast", "night": the light, haze, mist and what drifts
## in the air, see wolf_pack_world.SKIES; left out = day, or night on night maps and raids).

const CELL := 32.0

# ---------- ranks ----------
## Rank = standing in the pack. Everything is cumulative: a rank keeps what the ones
## before it gave. stage = the body (engine STAGES), roster = who runs with you,
## cmds = what the command wheel offers, abil = abilities switched on.
const RANKS := [
	{"id": "pup", "name": "Pup", "renown": 0, "stage": "pup",
		"roster": ["leader"], "cmds": [], "abil": ["sense", "sprint"],
		"gain": ["Sense: smell out the weak ones and light the scent trail", "Sprint", "Sable, the alpha, calls the orders"]},
	{"id": "scout", "name": "Scout", "renown": 150, "stage": "juvenile",
		"roster": ["leader", "chaser"], "cmds": [], "abil": ["sense", "sprint", "far_sense"],
		"gain": ["A stronger body", "Longer Sense: the scent trail reaches further", "Report back: howl at the den", "Dart the chaser joins the pack"]},
	{"id": "hunter", "name": "Hunter", "renown": 400, "stage": "lone",
		"roster": ["leader", "chaser", "scout", "attacker"], "cmds": [], "abil": ["sense", "sprint", "far_sense", "pounce"],
		"gain": ["Pounce: leap on a running animal", "Flank and cut-off orders from the alpha", "Whisper and Juniper join the pack"]},
	{"id": "challenger", "name": "Challenger", "renown": 750, "stage": "leader",
		"roster": ["chaser", "scout", "attacker", "guardian"], "cmds": [], "abil": ["sense", "sprint", "far_sense", "pounce"],
		"gain": ["A full-grown wolf's body", "The right to face the alpha"]},
	{"id": "alpha", "name": "Alpha", "renown": 900, "stage": "leader",
		"roster": ["chaser", "scout", "attacker", "guardian"], "cmds": ["rally", "hold", "scout", "drive", "flank", "strike", "guard"],
		"abil": ["sense", "sprint", "far_sense", "pounce", "rally_howl", "guard"],
		"gain": ["The command wheel: Drive, Flank, Strike, Guard", "Rallying Howl: heals and quickens the pack", "Boulder the guardian joins you"]},
	{"id": "elder", "name": "Elder", "renown": 1500, "stage": "elder",
		"roster": ["chaser", "scout", "attacker", "guardian"], "cmds": ["rally", "hold", "scout", "drive", "flank", "strike", "guard"],
		"abil": ["sense", "sprint", "far_sense", "pounce", "rally_howl", "guard", "wisdom"],
		"gain": ["Wisdom: every command works half again as well", "Faster Sense"]},
]
## The hero's role in each campaign rank (see the engine's ROLE_MODS).
const RANK_ROLES := ["pup", "scout", "support", "attacker", "leader", "leader"]
const QUICK_RANK := 4   # Alpha: the whole pack and every command

static func rank_for(renown: int) -> int:
	var r := 0
	for i in RANKS.size():
		if renown >= int(RANKS[i].renown):
			r = i
	return r

## Renown still needed for the next rank (0 at the top).
static func renown_to_next(renown: int) -> int:
	var r := rank_for(renown)
	if r >= RANKS.size() - 1:
		return 0
	return int(RANKS[r + 1].renown) - renown

static func rank(i: int) -> Dictionary:
	return RANKS[clampi(i, 0, RANKS.size() - 1)]

static func has_ability(rank_i: int, a: String) -> bool:
	return a in rank(rank_i).abil

# ---------- species ----------
## speed px/s; stam healthy / weak; hold = seconds of biting (weak / healthy); kick = damage;
## alert = how close a wolf alarms it.
const SPECIES := {
	"deer": {"name": "Deer", "speed": 470.0, "stam": 90.0, "stam_weak": 40.0, "hp": 50.0, "hp_weak": 35.0,
		"hold_weak": 2.4, "hold": 3.6, "kick": 8.0, "alert": 560.0, "herd": false},
	"elk": {"name": "Elk", "speed": 430.0, "stam": 120.0, "stam_weak": 50.0, "hp": 100.0, "hp_weak": 60.0,
		"hold_weak": 3.2, "hold": 5.0, "kick": 14.0, "alert": 520.0, "herd": true},
	"bison": {"name": "Bison", "speed": 350.0, "stam": 220.0, "stam_weak": 110.0, "hp": 220.0, "hp_weak": 140.0,
		"hold_weak": 6.0, "hold": 9.0, "kick": 26.0, "alert": 380.0, "herd": true},
	# Small game (2026-12-13, owner: "allow eating small game for food"; "in the beginning, hunting alone is
	# difficult, really, small game, fish, rabbits"): one bite takes it, it feeds one wolf a little, it does not
	# count as a kill for the pack. "small" = no hold, no kick; "food" = hunger given.
	"rabbit": {"name": "Rabbit", "speed": 430.0, "stam": 45.0, "stam_weak": 30.0, "hp": 10.0, "hp_weak": 8.0,
		"hold_weak": 0.2, "hold": 0.2, "kick": 0.0, "alert": 330.0, "herd": false, "small": true, "food": 14.0},
	# Wild horses (2026-12-13): the fastest prey with the longest wind, and wary. A pack job.
	"horse": {"name": "Wild Horse", "speed": 500.0, "stam": 150.0, "stam_weak": 60.0, "hp": 120.0, "hp_weak": 70.0,
		"hold_weak": 3.4, "hold": 5.4, "kick": 18.0, "alert": 600.0, "herd": true},
	# More small game (2026-12-16, owner: "extras to find, hunt and eat"; brief: "hares, ground birds"):
	# the snow hare is quicker and warier than a rabbit and feeds more; the grouse sits tight, then bursts away
	# very fast but tires at once ("flies" = the 3D bird lifts off while it flees).
	"hare": {"name": "Snow Hare", "speed": 480.0, "stam": 55.0, "stam_weak": 35.0, "hp": 10.0, "hp_weak": 8.0,
		"hold_weak": 0.2, "hold": 0.2, "kick": 0.0, "alert": 380.0, "herd": false, "small": true, "food": 18.0},
	"grouse": {"name": "Grouse", "speed": 560.0, "stam": 22.0, "stam_weak": 14.0, "hp": 6.0, "hp_weak": 5.0,
		"hold_weak": 0.2, "hold": 0.2, "kick": 0.0, "alert": 240.0, "herd": false, "small": true, "food": 10.0, "flies": true},
	# 2026-12-16 (second round, owner: "add in all types of wildlife that would normally live in an area like the one
	# you are building"): the Westwood's boar fights back; the steppe's caribou are quick and wary, its musk oxen stand
	# and kick hard; the farm's sheep, cows and hens are easy, but the farm answers ("farm": a kill raises the alarm).
	"boar": {"name": "Wild Boar", "speed": 440.0, "stam": 90.0, "stam_weak": 50.0, "hp": 80.0, "hp_weak": 50.0,
		"hold_weak": 2.6, "hold": 4.0, "kick": 20.0, "alert": 400.0, "herd": false, "fights": true},
	"caribou": {"name": "Caribou", "speed": 470.0, "stam": 130.0, "stam_weak": 55.0, "hp": 100.0, "hp_weak": 60.0,
		"hold_weak": 3.2, "hold": 5.0, "kick": 14.0, "alert": 600.0, "herd": true},
	"muskox": {"name": "Musk Ox", "speed": 330.0, "stam": 200.0, "stam_weak": 100.0, "hp": 200.0, "hp_weak": 130.0,
		"hold_weak": 5.5, "hold": 8.0, "kick": 30.0, "alert": 340.0, "herd": true, "fights": true},
	"sheep": {"name": "Sheep", "speed": 300.0, "stam": 50.0, "stam_weak": 30.0, "hp": 40.0, "hp_weak": 25.0,
		"hold_weak": 1.0, "hold": 1.6, "kick": 2.0, "alert": 300.0, "herd": true, "farm": true},
	"cow": {"name": "Cow", "speed": 280.0, "stam": 80.0, "stam_weak": 50.0, "hp": 140.0, "hp_weak": 90.0,
		"hold_weak": 3.5, "hold": 5.0, "kick": 16.0, "alert": 260.0, "herd": true, "farm": true},
	"chicken": {"name": "Hen", "speed": 380.0, "stam": 20.0, "stam_weak": 12.0, "hp": 5.0, "hp_weak": 4.0,
		"hold_weak": 0.2, "hold": 0.2, "kick": 0.0, "alert": 200.0, "herd": false, "small": true, "food": 8.0, "flies": true, "farm": true},
	# 2026-12-28, the Saltwind Shore: the moose of the salt marsh is the biggest animal in Stonewater and turns on a
	# wolf like a boar does (a whole pack's work); seals haul out on the beach, slow on land but watchful; shore crabs
	# are a mouthful for a wolf that is quick.
	# 2026-12-29 (owner: "add swimming animals and a tide"): "swims" = its speed in water against its speed on land
	# (every other animal, and a wolf, is slowed by deep water). A moose crosses a pool as fast as it runs; a seal is
	# clumsy on the sand and twice as fast in the sea. "sea" = it makes for the sea when it is frightened, and its
	# herd swims at high water and hauls out on the sand at low water (wolf_pack_life.gd).
	# "moose": {"name": "Moose", "speed": 410.0, "stam": 240.0, "stam_weak": 120.0, "hp": 260.0, "hp_weak": 160.0,
	#	"hold_weak": 6.5, "hold": 10.0, "kick": 32.0, "alert": 420.0, "herd": false, "fights": true},
	# "seal": {"name": "Seal", "speed": 270.0, "stam": 70.0, "stam_weak": 40.0, "hp": 70.0, "hp_weak": 45.0,
	#	"hold_weak": 2.0, "hold": 3.2, "kick": 6.0, "alert": 520.0, "herd": true},
	"moose": {"name": "Moose", "speed": 410.0, "stam": 240.0, "stam_weak": 120.0, "hp": 260.0, "hp_weak": 160.0,
		"hold_weak": 6.5, "hold": 10.0, "kick": 32.0, "alert": 420.0, "herd": false, "fights": true, "swims": 1.0},
	"seal": {"name": "Seal", "speed": 270.0, "stam": 70.0, "stam_weak": 40.0, "hp": 70.0, "hp_weak": 45.0,
		"hold_weak": 2.0, "hold": 3.2, "kick": 6.0, "alert": 520.0, "herd": true, "swims": 2.0, "sea": true},
	"crab": {"name": "Shore Crab", "speed": 300.0, "stam": 26.0, "stam_weak": 16.0, "hp": 5.0, "hp_weak": 4.0,
		"hold_weak": 0.2, "hold": 0.2, "kick": 0.0, "alert": 210.0, "herd": false, "small": true, "food": 9.0},
	# 2026-12-29, the Far Isles (owner: "make more items"): goats gone wild on the big island, quick and wary, lighter
	# than a deer; walruses on the skerries, slow on the rock, twice as fast in the sea, and they turn their tusks on
	# a wolf (a pack's work, like a musk ox); puffins by their burrows, a mouthful that flies off.
	"goat": {"name": "Wild Goat", "speed": 480.0, "stam": 110.0, "stam_weak": 55.0, "hp": 55.0, "hp_weak": 35.0,
		"hold_weak": 1.8, "hold": 2.8, "kick": 9.0, "alert": 560.0, "herd": true},
	"walrus": {"name": "Walrus", "speed": 230.0, "stam": 150.0, "stam_weak": 80.0, "hp": 240.0, "hp_weak": 150.0,
		"hold_weak": 6.0, "hold": 9.0, "kick": 30.0, "alert": 380.0, "herd": true, "fights": true, "swims": 2.2, "sea": true},
	"puffin": {"name": "Puffin", "speed": 520.0, "stam": 22.0, "stam_weak": 13.0, "hp": 5.0, "hp_weak": 4.0,
		"hold_weak": 0.2, "hold": 0.2, "kick": 0.0, "alert": 230.0, "herd": false, "small": true, "food": 8.0, "flies": true},
}

## When each kind is up and about (2026-12-16, owner: "same with the other wildlife, according to their sleep cycles"):
## "day" = up by day, asleep at night; "dusk" = busiest at dawn and dusk, bedded down at midday and in the deep night
## (deer, elk, rabbits, boar); "night" = up at night. A resting animal hardly moves and notices less.
const ACTIVE := {"deer": "dusk", "elk": "dusk", "rabbit": "dusk", "hare": "dusk", "boar": "dusk", "bison": "day", "horse": "day",
	"grouse": "day", "caribou": "day", "muskox": "day", "sheep": "day", "cow": "day", "chicken": "day",
	"moose": "dusk", "seal": "day", "crab": "day", "goat": "day", "walrus": "day", "puffin": "day"}

## 0..1: how awake an animal of this kind is at clock c (0 = sunrise, NIGHT_FROM 0.66 .. NIGHT_TO 0.95 = night).
static func activity(sp: String, c: float) -> float:
	match str(ACTIVE.get(sp, "day")):
		"dusk":
			var dawn := 1.0 - smoothstep(0.08, 0.2, c) + smoothstep(0.94, 1.0, c)
			var dusk := smoothstep(0.48, 0.6, c) * (1.0 - smoothstep(0.76, 0.86, c))
			return clampf(maxf(dawn, dusk) + 0.25, 0.0, 1.0)
		"night":
			return clampf(smoothstep(0.6, 0.7, c) * (1.0 - smoothstep(0.96, 1.0, c)) + 0.15, 0.0, 1.0)
	return clampf((smoothstep(0.0, 0.05, c) * (1.0 - smoothstep(0.64, 0.72, c))) + 0.1, 0.0, 1.0)

# ---------- terrain types ----------
## opts go straight to TerrainGen; tint multiplies the grass; mud = how many bogs a
## quick map gets; relief = how strong the hill shading looks.
const MAP_TYPES := {
	"hills": {"name": "Rolling Hills", "icon": "🌄", "blurb": "Open, rolling land. A fair start.",
		"opts": {"hill": 30.0, "octaves": 5, "warp": 0.7, "macro": 1.0, "macro_size": 3.0, "ridge": 0.15, "max_slope": 0.055, "valleys": 0.45, "erosion": 0.8},
		"tint": Color(0.95, 1.02, 0.88), "mud": 3, "relief": 9.0},
	"valleys": {"name": "Winding Valleys", "icon": "🏞", "blurb": "Long low paths between ridges. Prey follows the valleys.",
		"opts": {"hill": 34.0, "octaves": 5, "warp": 0.9, "macro": 0.8, "macro_size": 3.0, "ridge": 0.1, "max_slope": 0.05, "valleys": 0.62, "erosion": 1.0},
		"tint": Color(0.88, 1.0, 0.92), "mud": 2, "relief": 9.0},
	"highlands": {"name": "High Scree", "icon": "⛰", "blurb": "Steep climbs slow everyone. Tall prey.",
		"opts": {"hill": 26.0, "octaves": 5, "warp": 0.6, "macro": 1.3, "macro_size": 3.0, "ridge": 0.35, "max_slope": 0.078, "valleys": 0.25, "erosion": 1.2},
		"tint": Color(0.84, 0.88, 0.82), "mud": 1, "relief": 11.0},
	"marsh": {"name": "Fog Marsh", "icon": "🌫", "blurb": "Flat and boggy. Mud slows wolves and prey.",
		"opts": {"hill": 45.0, "octaves": 4, "warp": 0.5, "macro": 0.4, "macro_size": 3.0, "ridge": 0.0, "max_slope": 0.035, "valleys": 0.2, "erosion": 0.3},
		"tint": Color(0.76, 0.92, 0.8), "mud": 8, "relief": 6.0},
	"badlands": {"name": "Burnt Ridge", "icon": "🔥", "blurb": "Gullied, sun-baked ground. Fast and rough.",
		"opts": {"hill": 22.0, "octaves": 6, "warp": 0.7, "macro": 0.9, "macro_size": 3.0, "ridge": 0.45, "max_slope": 0.08, "valleys": 0.5, "erosion": 1.5},
		"tint": Color(1.06, 0.92, 0.72), "mud": 1, "relief": 10.0},
	"tundra": {"name": "Frostfang Snow", "icon": "❄", "blurb": "Deep snow, pines and frozen streams. It snows; the scent trail shows the way.",
		"opts": {"hill": 30.0, "octaves": 5, "warp": 0.7, "macro": 1.0, "macro_size": 3.0, "ridge": 0.2, "max_slope": 0.055, "valleys": 0.5, "erosion": 0.9},
		"tint": Color(0.92, 0.96, 1.0), "mud": 0, "relief": 9.0},
	"ice": {"name": "Ice Fields", "icon": "🧊", "blurb": "Frozen lakes and wind. Paws slip on the ice: wolves and prey alike.",
		"opts": {"hill": 40.0, "octaves": 4, "warp": 0.5, "macro": 0.6, "macro_size": 3.0, "ridge": 0.1, "max_slope": 0.04, "valleys": 0.3, "erosion": 0.5},
		"tint": Color(0.9, 0.95, 1.0), "mud": 0, "relief": 7.0},
}
const TYPE_ORDER := ["hills", "valleys", "highlands", "marsh", "badlands", "tundra", "ice"]

# ---------- player roles (Quick Mission) ----------
## The hero's own role. Only the Leader gives orders; for the other roles a packmate
## (Sable) leads and calls the hunt. Keys match the engine ROLES.
const PLAY_ROLES := {
	"leader": {"name": "Leader", "icon": "👑", "blurb": "Command the pack: Drive, Flank, Strike. The decisive bite is yours."},
	"chaser": {"name": "Chaser", "icon": "💨", "blurb": "Fastest runner. Wear prey down until the pack can finish it."},
	"attacker": {"name": "Striker", "icon": "🦷", "blurb": "Hardest bite and the strongest hold. Wins fights and takedowns."},
	"scout": {"name": "Scout", "icon": "👁", "blurb": "Sees farthest, Sense lasts longer. Maps the land, marks borders."},
}
const ROLE_ORDER := ["leader", "chaser", "attacker", "scout"]

# ---------- campaign maps ----------
const MAPS := {
	# The open world (owner 2026-12-13: "ONE map, that grows and grows... a den, central"). First slice: the
	# home valley round the den and the Westwood behind a ridge, opened by marking its pass. "regions": land
	# that is closed until its pass is marked; "fish": pools (moved to the nearest water); "ridge" / "lakes" /
	# "trail_more": for the terrain builder, in fractions of the map.
	# "grow": the whole land and every spot in it, this much bigger again (owner 2026-12-14: "make the map 25%
	# bigger"); the engine multiplies it into its stretch, so the numbers below stay as they were.
	# w 8192 / h 7168 until 2026-12-16 (second round): the Greymane Steppe (east, 3584) and Millbrook (south, 2560) added.
	# "grow" 1.25 until 2026-12-16 (third round, owner: "the map needs to be DOUBLE the size. MUCH MUCH BIGGER... really
	# stretch out the map"): 2.5, twice as wide and twice as long (four times the land); everything spreads out with it.
	# "h" 9728 until 2026-12-28 (owner: "make the map bigger"): the Saltwind Shore, 3072 more under Millbrook and the
	# steppe, the whole width (salt marsh, dunes, beach, the sea with two islands). Nothing old moves: it grows down.
	# "h" 12800 until 2026-12-29 (owner: "make the map bigger"): the Far Isles, 3072 more of open sea under the shore
	# ("far"): one big wooded island, a hermit's isle, a bird cliff, skerries and sea stacks, joined by sand bars that
	# only a low tide uncovers. Again nothing old moves.
	# "home": {"name": "Stonewater", "w": 11776, "h": 12800, "seed": 77, "type": "hills", "grow": 2.5, "north": 2560, "poi": true,
	#	"east": 3584, "south": 2560, "shore": 3072,
	"home": {"name": "Stonewater", "w": 11776, "h": 15872, "seed": 77, "type": "hills", "grow": 2.5, "north": 2560, "poi": true,
		"east": 3584, "south": 2560, "shore": 3072, "far": 3072,
		"den": Vector2(5200, 5060), "landmark": Vector2(4600, 4460),
		"herds": [{"at": Vector2(6800, 4060), "n": 5, "sp": "deer", "weak": 2}, {"at": Vector2(5600, 5510), "n": 3, "sp": "rabbit", "weak": 1},
			{"at": Vector2(4750, 5310), "n": 3, "sp": "rabbit", "weak": 1}, {"at": Vector2(6200, 4310), "n": 3, "sp": "rabbit", "weak": 1},
			{"at": Vector2(7200, 5860), "n": 6, "sp": "elk", "weak": 2}, {"at": Vector2(6000, 3360), "n": 4, "sp": "horse", "weak": 1},
			{"at": Vector2(1500, 4060), "n": 7, "sp": "elk", "weak": 2}, {"at": Vector2(1200, 5860), "n": 5, "sp": "deer", "weak": 2},
			{"at": Vector2(800, 4860), "n": 4, "sp": "bison", "weak": 1}, {"at": Vector2(2200, 5560), "n": 3, "sp": "rabbit", "weak": 1},
			# The North and the extras (2026-12-16; new herds go last so a saved world's animals keep their ids).
			{"at": Vector2(6000, 1400), "n": 5, "sp": "elk", "weak": 2}, {"at": Vector2(4500, 1800), "n": 4, "sp": "hare", "weak": 1},
			{"at": Vector2(6600, 900), "n": 3, "sp": "hare", "weak": 1}, {"at": Vector2(3000, 2050), "n": 3, "sp": "hare", "weak": 1},
			{"at": Vector2(5600, 2000), "n": 3, "sp": "grouse", "weak": 1}, {"at": Vector2(3250, 800), "n": 3, "sp": "grouse", "weak": 1},
			{"at": Vector2(6600, 6400), "n": 3, "sp": "grouse", "weak": 1}, {"at": Vector2(3800, 5000), "n": 3, "sp": "grouse", "weak": 1},
			{"at": Vector2(1600, 6300), "n": 3, "sp": "grouse", "weak": 1},
			# 2026-12-16 (second round): every land its own animals. Westwood: wild boar. The Greymane Steppe: caribou,
			# bison, musk oxen, wild horses. Millbrook: the farm's sheep, cows and hens, deer and rabbits in the woods.
			{"at": Vector2(1400, 3600), "n": 3, "sp": "boar", "weak": 1}, {"at": Vector2(900, 6500), "n": 3, "sp": "boar", "weak": 1},
			{"at": Vector2(9800, 3000), "n": 6, "sp": "caribou", "weak": 2}, {"at": Vector2(10000, 5200), "n": 6, "sp": "bison", "weak": 2},
			{"at": Vector2(10900, 6800), "n": 4, "sp": "muskox", "weak": 1}, {"at": Vector2(10400, 8600), "n": 4, "sp": "horse", "weak": 1},
			{"at": Vector2(9600, 1200), "n": 3, "sp": "hare", "weak": 1}, {"at": Vector2(9300, 7200), "n": 3, "sp": "grouse", "weak": 1},
			{"at": Vector2(6950, 8120), "n": 5, "sp": "sheep", "weak": 3}, {"at": Vector2(7250, 7950), "n": 2, "sp": "cow", "weak": 1},
			{"at": Vector2(5800, 8380), "n": 4, "sp": "chicken", "weak": 2}, {"at": Vector2(1800, 8200), "n": 4, "sp": "deer", "weak": 2},
			{"at": Vector2(3000, 7900), "n": 3, "sp": "rabbit", "weak": 1}],
		# The old meadow (the mean of the first ten herds): the land's shape does not move when herds are added.
		"meadow": Vector2(4225, 4875),
		"mud": [],
		"posts": [Vector2(5800, 5860), Vector2(6600, 4960), Vector2(4200, 5760), Vector2(5400, 3860), Vector2(7300, 3460),
			Vector2(2000, 4560), Vector2(1300, 5360), Vector2(800, 3760), Vector2(4200, 1900), Vector2(6800, 1700),
			Vector2(9400, 4200), Vector2(10600, 7400), Vector2(3000, 8100), Vector2(6600, 9000)],
		"rivals": [{"at": Vector2(700, 6260), "n": 2},
			# The Greymanes (2026-12-16): the steppe's pack, led by a big grey boss.
			{"at": Vector2(10200, 4000), "n": 3}, {"at": Vector2(10800, 2600), "n": 1, "boss": true}],
		"fish": [Vector2(5750, 4560), Vector2(6400, 5560), Vector2(3600, 3760)],
		"regions": [{"id": "west", "name": "Westwood", "rect": Rect2(0, 2560, 2900, 4608), "pass": Vector2(3020, 4960)},
			{"id": "north", "name": "The Snowpeaks", "rect": Rect2(0, 0, 8192, 2330), "pass": Vector2(5080, 2520)},
			{"id": "east", "name": "Greymane Steppe", "rect": Rect2(8560, 0, 3216, 9728), "pass": Vector2(8250, 4634)},
			{"id": "south", "name": "Millbrook", "rect": Rect2(0, 7420, 8192, 2308), "pass": Vector2(4096, 7180)},
			{"id": "shore", "name": "Saltwind Shore", "rect": Rect2(0, 9890, 11776, 2910), "pass": Vector2(6900, 9812)},
			# The Far Isles (2026-12-29): the open sea south of the shore. Its "pass" is the Sea Mark, an old post on the
			# tip of the lighthouse's headland; "gate" = what a wolf is told when it swims out before marking it.
			{"id": "isles", "name": "The Far Isles", "rect": Rect2(0, 12800, 11776, 3072), "pass": Vector2(9200, 12360),
				"gate": "The open sea. Mark the Sea Mark on the lighthouse's headland first."}],
		# The Far Isles (2026-12-29, owner: "make the map bigger"). isles: {c, r = half width and half depth, top = how
		# high it stands (in height units, 16 m each), kind}. Kinds: wood (turf, heather, pines in the lee), heath (low
		# and windy), cliff (a flat-topped bird island with steep sides), rock (a low skerry), sand (a cay that is all
		# beach), stack (a sea stack: sheer, no wolf climbs it). bars: sand bars that are dry only round low water (the
		# Drowned Road: Hermit's Isle - Whalebone Cay - Stormwatch). flat: level ground {c, lift = its height over the
		# tide line}. Every island keeps well clear of the shore's last row, so the shore is not touched.
		"far_land": {
			"isles": [{"id": "storm", "c": Vector2(6100, 14350), "r": Vector2(1750, 880), "top": 1.0, "kind": "wood"},
				{"id": "hermit", "c": Vector2(1900, 14850), "r": Vector2(820, 560), "top": 0.5, "kind": "heath"},
				{"id": "gull", "c": Vector2(10300, 15000), "r": Vector2(720, 520), "top": 0.8, "kind": "cliff"},
				{"id": "seal", "c": Vector2(2700, 13700), "r": Vector2(520, 340), "top": 0.07, "kind": "rock"},
				{"id": "cay", "c": Vector2(3950, 15380), "r": Vector2(620, 240), "top": 0.025, "kind": "sand"},
				{"id": "otter", "c": Vector2(7900, 13250), "r": Vector2(260, 200), "top": 0.1, "kind": "rock"},
				{"id": "mid", "c": Vector2(4500, 13300), "r": Vector2(220, 180), "top": 0.06, "kind": "rock"},
				{"id": "east", "c": Vector2(11200, 13700), "r": Vector2(240, 200), "top": 0.1, "kind": "rock"},
				{"id": "tooth1", "c": Vector2(9450, 13650), "r": Vector2(170, 170), "top": 1.5, "kind": "stack"},
				{"id": "tooth2", "c": Vector2(9820, 13900), "r": Vector2(130, 130), "top": 1.15, "kind": "stack"},
				{"id": "tooth3", "c": Vector2(9250, 14000), "r": Vector2(115, 115), "top": 0.85, "kind": "stack"},
				{"id": "tooth4", "c": Vector2(9650, 14230), "r": Vector2(95, 95), "top": 0.6, "kind": "stack"}],
			"bars": [[Vector2(4900, 14900), Vector2(4500, 15380)], [Vector2(2650, 14900), Vector2(3400, 15380)]],
			"flat": [{"c": Vector2(5200, 14300), "lift": 0.75}, {"c": Vector2(7000, 14350), "lift": 0.05},
				{"c": Vector2(1900, 14800), "lift": 0.3}, {"c": Vector2(10300, 14950), "lift": 0.62}],
			"trails": [[Vector2(6100, 13620), Vector2(6000, 13900), Vector2(5600, 14150), Vector2(5200, 14300)],
				[Vector2(6000, 13900), Vector2(6500, 14200), Vector2(6850, 14330)],
				[Vector2(5200, 14300), Vector2(4980, 14650), Vector2(4900, 14860)]]},
		# The Saltwind Shore (2026-12-28): a line of dunes along Millbrook's old south edge with one gap (pass_x, a fraction
		# of the WHOLE width), salt marsh behind it, a belt of dunes, the beach and the sea. head_x / bay_x: where the
		# shore line pushes out (the lighthouse's headland) and pulls in (the bay the creek runs into). isles: islands
		# {c, r, top = extra height}; bars: sand bars a wolf can wade; hill: knolls; flat: level ground for the sites.
		"shore_land": {"pass_x": 0.586, "head_x": 0.78, "bay_x": 0.36,
			"trails": [[Vector2(6900, 9830), Vector2(6900, 10300), Vector2(7600, 10900), Vector2(8500, 11450), Vector2(9185, 12000)],
				[Vector2(6900, 10300), Vector2(5700, 10650), Vector2(4700, 10800), Vector2(3600, 11050)],
				[Vector2(3600, 11050), Vector2(2900, 11450), Vector2(2500, 11800)]],
			"creek": [Vector2(4900, 10150), Vector2(4650, 10600), Vector2(4350, 11050), Vector2(4240, 11500), Vector2(4240, 11950)],
			"isles": [{"c": Vector2(5750, 12420), "r": Vector2(270, 270), "top": 0.14}, {"c": Vector2(1500, 12400), "r": Vector2(330, 330), "top": 0.05}],
			"bars": [[Vector2(1500, 11700), Vector2(1500, 12150)]],
			"hill": [Vector2(9185, 12130)],
			"flat": [Vector2(9185, 12130), Vector2(3600, 11050), Vector2(2500, 11800)]},
		# The North (owner 2026-12-13: "North: snowy mountains"; built 2026-12-16): `north` map px added on top of
		# the old land, a wall of peaks along the old edge with one pass (pass_x, a fraction of the width), a snowy
		# upland behind it. `trail` = the way from the pass to the cave; `flat` = level ground (the cave, a meadow).
		"north_land": {"pass_x": 0.62, "trail": [Vector2(5080, 2700), Vector2(5080, 2150), Vector2(4300, 1500), Vector2(3600, 1100)],
			"flat": [Vector2(3600, 1100), Vector2(5900, 1350)],
			# Skyfang, the great mountain (2026-12-16, owner: "in the north... a HUGE mountain, that takes a while to climb,
			# and offers a good view of the world"): centre c, foot radius r (a Vector2 so the stretch scales it), height h
			# in height units (16 m each: ~150 m over the upland), its trail's foot turn0 of a turn round from the east.
			"peak": {"c": Vector2(1900, 1150), "r": Vector2(950, 950), "top": 8.5, "turn0": 0.1},
			"trail_peak": [Vector2(3600, 1100), Vector2(3150, 1500), Vector2(2760, 1760)]},
		# The Greymane Steppe (2026-12-16): a wall of hills along the old east edge with one gap (pass_y = a fraction of
		# the old land's height), open windy grassland behind it, snowy peaks in its north. Few trees: no cover.
		"east_land": {"pass_y": 0.45, "flat": [Vector2(10000, 5200), Vector2(11200, 3800)],
			"trail": [Vector2(8250, 4634), Vector2(8900, 4700), Vector2(10000, 5000), Vector2(11200, 3800)]},
		# "lakes_more": [{"c": Vector2(9800, 6500), "r": Vector2(260, 200)}, {"c": Vector2(10800, 1800), "r": Vector2(220, 180)}],
		# 2026-12-28: three tidal pools in the shore's salt marsh (new ones go last: places are saved by their order).
		"lakes_more": [{"c": Vector2(9800, 6500), "r": Vector2(260, 200)}, {"c": Vector2(10800, 1800), "r": Vector2(220, 180)},
			{"c": Vector2(2900, 10650), "r": Vector2(230, 160)}, {"c": Vector2(8100, 10700), "r": Vector2(270, 180)},
			{"c": Vector2(10500, 10750), "r": Vector2(210, 170)},
			# 2026-12-29: the tarn in Stormwatch's low east meadow (fresh water out in the sea).
			{"c": Vector2(7050, 14380), "r": Vector2(170, 120)}],
		# Millbrook (2026-12-16): farmland behind a line of low hills (pass_x = a fraction of the old land's width), a river
		# with a mill, the farm, a woodsman's cabin, the hunters' camp over the bridge and a watchtower, one road between.
		"south_land": {"pass_x": 0.5,
			"road": [[Vector2(4096, 7180), Vector2(4100, 7800), Vector2(4200, 8300)],
				[Vector2(4200, 8300), Vector2(3300, 8550), Vector2(2700, 8650), Vector2(1900, 8780), Vector2(1300, 8700)],
				[Vector2(4200, 8300), Vector2(5200, 8420), Vector2(6000, 8470), Vector2(7000, 8300), Vector2(7650, 8000)],
				[Vector2(4200, 8300), Vector2(4320, 8800), Vector2(4400, 9130), Vector2(4550, 9450)]],
			"river": [Vector2(0, 9150), Vector2(1500, 9060), Vector2(2700, 8880), Vector2(4400, 9130), Vector2(6000, 9260), Vector2(11776, 9200)],
			"flat": [Vector2(6050, 8250), Vector2(1300, 8620), Vector2(2700, 8700), Vector2(4550, 9450), Vector2(7650, 8000), Vector2(7000, 8050)],
			"fields": [Rect2(5250, 8600, 900, 420), Rect2(6350, 8620, 700, 380)]},
		# People's places (2026-12-16): the 3D world builds them, the engine knows them as places, the people work there.
		"sites": [{"id": "farm", "kind": "farm", "name": "Millbrook Farm", "at": Vector2(6050, 8250)},
			{"id": "cabin", "kind": "cabin", "name": "Woodsman's Cabin", "at": Vector2(1300, 8620)},
			{"id": "mill", "kind": "mill", "name": "Old Mill", "at": Vector2(2700, 8700)},
			{"id": "camp", "kind": "camp", "name": "Hunters' Camp", "at": Vector2(4550, 9450)},
			{"id": "tower", "kind": "tower", "name": "Watchtower", "at": Vector2(7650, 8000)},
			{"id": "bridge", "kind": "bridge", "name": "Millbrook Bridge", "at": Vector2(4400, 9130)},
			{"id": "pasture", "kind": "pasture", "name": "Sheep Pasture", "at": Vector2(7000, 8050)},
			# The Saltwind Shore (2026-12-28): nobody lives here any more. The lamp still turns at night.
			{"id": "light", "kind": "lighthouse", "name": "Old Lighthouse", "at": Vector2(9185, 12130)},
			{"id": "hut", "kind": "hut", "name": "Fisher's Hut", "at": Vector2(3600, 11050)},
			{"id": "wreck", "kind": "wreck", "name": "The Wreck", "at": Vector2(2500, 11800)},
			# The Far Isles (2026-12-29): a beacon on Stormwatch's hill where men once kept a fire for their ships, a
			# hermit's roofless chapel, and the bones of a great whale on the cay.
			{"id": "beacon", "kind": "beacon", "name": "Stormwatch Beacon", "at": Vector2(5200, 14300)},
			{"id": "hermitage", "kind": "hermitage", "name": "The Hermitage", "at": Vector2(1900, 14800)},
			{"id": "whale", "kind": "whale", "name": "The Great Whale", "at": Vector2(3950, 15380)}],
		# Bears (2026-12-16, owner: "dangers for the wolf, like bears"): a black bear in the Westwood, grizzlies in the
		# Snowpeaks and on the steppe. Each sleeps in its den at night.
		"bears": [{"kind": "black", "den": Vector2(1000, 3300)}, {"kind": "grizzly", "den": Vector2(6800, 1500)},
			{"kind": "grizzly", "den": Vector2(11100, 7600)}],
		# People (2026-12-16, owner: "humans... more active during the day"): role, look, where they live.
		"people": [{"role": "hunter", "look": "Cowboy_Male", "home": Vector2(4550, 9450)},
			{"role": "hunter", "look": "Cowboy_Female", "home": Vector2(4550, 9450)},
			{"role": "farmer", "look": "Worker_Male", "home": Vector2(6050, 8250)},
			{"role": "farmer", "look": "Worker_Female", "home": Vector2(6050, 8250)},
			{"role": "woodsman", "look": "Casual2_Male", "home": Vector2(1300, 8620)}],
		"dogs": [Vector2(6150, 8350), Vector2(5950, 8150)],
		# Things for the den (2026-12-16, owner: "collectables to help furnish the den, with related miniquests"): pick one
		# up, carry it home. In this order Ash, the pups' mother, asks for them (one land after another).
		"den_things": [{"id": "moss", "name": "Soft Moss", "at": Vector2(1500, 4300), "region": "west",
				"ask": "Ash: the pups are coming in spring. Bring soft moss from the Westwood bog."},
			{"id": "boughs", "name": "Pine Boughs", "at": Vector2(4700, 1700), "region": "north",
				"ask": "Ash: pine boughs from the Snowpeaks keep a bed dry. Bring some."},
			{"id": "stones", "name": "Smooth River Stones", "at": Vector2(3500, 9000), "region": "south",
				"ask": "Ash: smooth stones from Millbrook's river, for the den's mouth."},
			{"id": "straw", "name": "Straw Bundle", "at": Vector2(5600, 8700), "region": "south",
				"ask": "Ash: the farm's fields have straw. Warm, and dry. Mind the farmer."},
			{"id": "fleece", "name": "Lost Fleece", "at": Vector2(7450, 8250), "region": "south",
				"ask": "Ash: wool hangs on the pasture fence. The softest bed there is. The dogs guard it."},
			{"id": "blanket", "name": "Old Wool Blanket", "at": Vector2(1450, 8500), "region": "south",
				"ask": "Ash: the woodsman left a blanket on his porch. Take it while he works."},
			{"id": "feathers", "name": "Eagle Feathers", "at": Vector2(11300, 1500), "region": "east",
				"ask": "Ash: eagle feathers from the steppe's peaks, to line the nest."},
			{"id": "hide", "name": "Old Bison Hide", "at": Vector2(10600, 5700), "region": "east",
				"ask": "Ash: an old bison hide lies on the steppe. A rug for the den floor."},
			# 2026-12-28 (owner: "make more items"): four more from the Saltwind Shore.
			{"id": "driftwood", "name": "Grey Driftwood", "at": Vector2(7300, 11700), "region": "shore",
				"ask": "Ash: the sea leaves grey wood on the sand. Dry, and it smells of far places. Bring a piece."},
			{"id": "sailcloth", "name": "Torn Sailcloth", "at": Vector2(2650, 11720), "region": "shore",
				"ask": "Ash: a sail still hangs on the wreck. It would keep the wind out of the den."},
			{"id": "net", "name": "Old Fishing Net", "at": Vector2(3750, 11150), "region": "shore",
				"ask": "Ash: the fisher's hut has an old net. The pups will pull on it for days."},
			{"id": "shells", "name": "Sea Shells", "at": Vector2(1500, 12380), "region": "shore",
				"ask": "Ash: shells from the island past the sand bar, for the den's shelf. Wade out at the bar."},
			# 2026-12-29 (owner: "make more items"): four more from the Far Isles (sixteen in all).
			{"id": "whalebone", "name": "Whale Rib", "at": Vector2(4080, 15400), "region": "isles",
				"ask": "Ash: a rib of the great whale would arch over the den's mouth. It lies on the cay, past the Drowned Road."},
			{"id": "lantern", "name": "Beacon Lantern", "at": Vector2(5290, 14350), "region": "isles",
				"ask": "Ash: the keepers of the beacon left a lantern. It will never burn again. The pups will like how it shines."},
			{"id": "down", "name": "Eider Down", "at": Vector2(10250, 15060), "region": "isles",
				"ask": "Ash: the sea ducks line their nests with down, on the bird island. Nothing is softer. Bring some."},
			{"id": "float", "name": "Glass Float", "at": Vector2(2050, 14720), "region": "isles",
				"ask": "Ash: a green glass ball hangs by the hermit's door. It holds the light. Carry it gently."}],
		# "caves": [{"id": "frost", "name": "Frost Cave", "at": Vector2(3600, 1100)}, {"id": "wind", "name": "Wind Hollow", "at": Vector2(11200, 3800)}],
		"caves": [{"id": "frost", "name": "Frost Cave", "at": Vector2(3600, 1100)}, {"id": "wind", "name": "Wind Hollow", "at": Vector2(11200, 3800)},
			{"id": "sea", "name": "Sea Cave", "at": Vector2(10900, 11500)},
			{"id": "tide", "name": "Tide Cave", "at": Vector2(6650, 14900)}],   # 2026-12-29: on Stormwatch's south shore
		# Things to find (owner's idea bank: "animal remains"): a wolf walks up to one and keeps it. kind = the look.
		"finds": [{"id": "f1", "kind": "antler", "name": "Shed Antler", "at": Vector2(6900, 4500)},
			{"id": "f2", "kind": "feather", "name": "Hawk Feather", "at": Vector2(4000, 6200)},
			{"id": "f3", "kind": "skull", "name": "Old Elk Skull", "at": Vector2(7600, 6500)},
			{"id": "f4", "kind": "bone", "name": "Gnawed Bone", "at": Vector2(5600, 6700)},
			{"id": "f5", "kind": "skull", "name": "Bison Skull", "at": Vector2(1000, 4400)},
			{"id": "f6", "kind": "antler", "name": "Great Antler", "at": Vector2(2000, 6600)},
			{"id": "f7", "kind": "feather", "name": "Owl Feather", "at": Vector2(600, 5900)},
			{"id": "f8", "kind": "antler", "name": "Frozen Antler", "at": Vector2(5900, 1100)},
			{"id": "f9", "kind": "skull", "name": "Ancient Wolf Skull", "at": Vector2(3300, 1350)},
			{"id": "f10", "kind": "feather", "name": "Eagle Feather", "at": Vector2(7200, 700)},
			{"id": "f11", "kind": "bone", "name": "Mammoth Tusk", "at": Vector2(3300, 600)},
			{"id": "f12", "kind": "bone", "name": "Wolf Tooth", "at": Vector2(5200, 2150)},
			# 2026-12-16 (second round): the steppe and Millbrook.
			{"id": "f13", "kind": "antler", "name": "Caribou Antler", "at": Vector2(10300, 3500)},
			{"id": "f14", "kind": "bone", "name": "Musk Ox Horn", "at": Vector2(11000, 6200)},
			{"id": "f15", "kind": "feather", "name": "Steppe Eagle Feather", "at": Vector2(11400, 1200)},
			{"id": "f16", "kind": "skull", "name": "Old Bison Skull", "at": Vector2(9200, 8000)},
			{"id": "f17", "kind": "horseshoe", "name": "Lost Horseshoe", "at": Vector2(5200, 8250)},
			{"id": "f18", "kind": "bell", "name": "Sheep Bell", "at": Vector2(7300, 8550)},
			{"id": "f19", "kind": "antler", "name": "Carved Antler", "at": Vector2(1000, 8400)},
			{"id": "f20", "kind": "feather", "name": "Raven Feather", "at": Vector2(3400, 9450)},
			# 2026-12-28 (owner: "make more collectibles"): the shore's own, and the new kinds (shell, glass, tooth, relic,
			# crystal, amber) in the old lands too. More are laid out by wolf_pack_places.gd.
			{"id": "f21", "kind": "relic", "name": "Ship's Bell", "at": Vector2(2420, 11760)},
			{"id": "f22", "kind": "relic", "name": "Brass Spyglass", "at": Vector2(9240, 12080)},
			{"id": "f23", "kind": "shell", "name": "Queen Conch", "at": Vector2(5750, 12400)},
			{"id": "f24", "kind": "glass", "name": "Green Sea Glass", "at": Vector2(6400, 11850)},
			{"id": "f25", "kind": "tooth", "name": "Whale Tooth", "at": Vector2(10300, 12000)},
			{"id": "f26", "kind": "amber", "name": "Amber with a Fly", "at": Vector2(8700, 11000)},
			{"id": "f27", "kind": "relic", "name": "Fisher's Float", "at": Vector2(3480, 11120)},
			{"id": "f28", "kind": "crystal", "name": "Skyfang Crystal", "at": Vector2(2050, 1300)},
			{"id": "f29", "kind": "tooth", "name": "Bear Tooth", "at": Vector2(1150, 3450)},
			{"id": "f30", "kind": "relic", "name": "Hunter's Compass", "at": Vector2(4700, 9520)},
			{"id": "f31", "kind": "amber", "name": "Old Amber", "at": Vector2(1700, 5200)},
			{"id": "f32", "kind": "crystal", "name": "Frost Crystal", "at": Vector2(6300, 600)},
			# 2026-12-29 (owner: "make more items"): the Far Isles' own, with three new kinds (pearl, coin, bottle).
			{"id": "f33", "kind": "bottle", "name": "Message in a Bottle", "at": Vector2(3620, 15400)},
			{"id": "f34", "kind": "pearl", "name": "Black Pearl", "at": Vector2(4500, 13300)},
			{"id": "f35", "kind": "coin", "name": "Drowned King's Coin", "at": Vector2(1700, 15050)},
			{"id": "f36", "kind": "relic", "name": "Beacon Keeper's Key", "at": Vector2(5120, 14260)},
			{"id": "f37", "kind": "tooth", "name": "Narwhal Tusk", "at": Vector2(11200, 13700)},
			{"id": "f38", "kind": "bell", "name": "Hermit's Bell", "at": Vector2(1830, 14870)},
			{"id": "f39", "kind": "feather", "name": "Puffin Feather", "at": Vector2(10380, 14860)},
			{"id": "f40", "kind": "glass", "name": "Storm Glass", "at": Vector2(6300, 15150)},
			{"id": "f41", "kind": "pearl", "name": "Pearl of the Tarn", "at": Vector2(7100, 14560)},
			{"id": "f42", "kind": "coin", "name": "Gold Doubloon", "at": Vector2(7900, 13250)}],
		# Old kills to scavenge (owner's food list: "animal carcasses, leftover kills"): meat that comes back at dawn.
		"carcasses": [{"at": Vector2(5200, 1700), "sp": "elk"}, {"at": Vector2(6300, 6600), "sp": "deer"}, {"at": Vector2(1700, 5200), "sp": "bison"},
			{"at": Vector2(10500, 5600), "sp": "bison"}],
		# Berry bushes: a mouthful each, picked clean until the next dawn.
		"berries": [Vector2(4800, 5900), Vector2(6900, 5200), Vector2(3500, 4400), Vector2(2300, 4300), Vector2(7400, 4100),
			Vector2(1150, 3500), Vector2(9500, 7900), Vector2(2200, 8300)],
		"ridge": {"x": 0.354, "gap": 0.52}, "lakes": [{"c": Vector2(5750, 4560), "r": Vector2(230, 207)}],
		"trail_more": [Vector2(0.369, 0.52), Vector2(0.2, 0.45)]},
	"valley": {"name": "Stonewater Valley", "w": 4096, "h": 3072, "seed": 11, "type": "hills",
		"den": Vector2(700, 2500), "landmark": Vector2(2100, 1500),
		"herds": [{"at": Vector2(3000, 900), "n": 5, "sp": "deer", "weak": 2}, {"at": Vector2(3300, 2200), "n": 8, "sp": "elk", "weak": 2}, {"at": Vector2(1900, 600), "n": 5, "sp": "horse", "weak": 2}],
		"mud": [Rect2(1500, 2000, 420, 300), Rect2(2700, 1500, 360, 280), Rect2(1200, 900, 320, 260)],
		"posts": [Vector2(1500, 2800), Vector2(2600, 2500), Vector2(1000, 1200), Vector2(3400, 1500)],
		"rivals": []},
	"flats": {"name": "Driftwood Flats", "w": 5120, "h": 3840, "seed": 23, "type": "valleys",
		"den": Vector2(600, 3200), "landmark": Vector2(2600, 1800),
		"herds": [{"at": Vector2(3600, 800), "n": 7, "sp": "deer", "weak": 2}, {"at": Vector2(4200, 2800), "n": 8, "sp": "elk", "weak": 2}, {"at": Vector2(1700, 900), "n": 5, "sp": "deer", "weak": 1}],
		"mud": [Rect2(1800, 2600, 520, 380), Rect2(3000, 1900, 420, 320), Rect2(900, 1500, 380, 300), Rect2(3900, 1500, 460, 300), Rect2(2300, 700, 400, 260)],
		"posts": [Vector2(1400, 3300), Vector2(2900, 3000), Vector2(900, 1700), Vector2(2200, 1100), Vector2(4300, 1900), Vector2(3800, 3400)],
		"rivals": [{"at": Vector2(4000, 1200), "n": 2, "boss": false}, {"at": Vector2(3300, 3300), "n": 2, "boss": false}]},
	"pines": {"name": "Hollow Pines", "w": 6144, "h": 4608, "seed": 37, "type": "hills",
		"den": Vector2(1000, 3700), "landmark": Vector2(3100, 2100),
		"herds": [{"at": Vector2(4400, 1300), "n": 10, "sp": "elk", "weak": 3}, {"at": Vector2(2000, 1000), "n": 6, "sp": "deer", "weak": 2}, {"at": Vector2(4900, 3500), "n": 8, "sp": "elk", "weak": 2}],
		"mud": [Rect2(2200, 2600, 520, 380), Rect2(3500, 1700, 420, 320), Rect2(4700, 900, 560, 300), Rect2(1800, 1500, 380, 420), Rect2(3900, 2900, 500, 360)],
		"posts": [Vector2(1700, 3900), Vector2(2900, 3300), Vector2(1200, 2200), Vector2(2500, 1500), Vector2(4000, 2300), Vector2(5200, 2000), Vector2(5300, 3000), Vector2(3500, 3900)],
		"rivals": [{"at": Vector2(5000, 2400), "n": 2, "boss": false}],
		"raid": [Vector2(6000, 600), Vector2(6000, 2400), Vector2(3600, 80)]},
	"scree": {"name": "High Scree", "w": 6144, "h": 4608, "seed": 41, "type": "highlands",
		"den": Vector2(900, 3800), "landmark": Vector2(3300, 1500),
		"herds": [{"at": Vector2(4300, 1100), "n": 6, "sp": "bison", "weak": 2}, {"at": Vector2(2300, 2800), "n": 6, "sp": "deer", "weak": 2}, {"at": Vector2(5000, 2900), "n": 7, "sp": "elk", "weak": 2}],
		"mud": [Rect2(2000, 1500, 400, 300)],
		"posts": [Vector2(1500, 3200), Vector2(2700, 3500), Vector2(1800, 1800), Vector2(3900, 2300), Vector2(5200, 1500)],
		"rivals": []},
	"ridge": {"name": "Burnt Ridge", "w": 6144, "h": 4608, "seed": 53, "type": "badlands",
		"den": Vector2(800, 3600), "landmark": Vector2(3000, 2300),
		"herds": [{"at": Vector2(4400, 1500), "n": 7, "sp": "deer", "weak": 2}, {"at": Vector2(2300, 800), "n": 7, "sp": "elk", "weak": 2}, {"at": Vector2(3400, 2700), "n": 5, "sp": "horse", "weak": 2}],
		"mud": [Rect2(2500, 3300, 400, 280)],
		"posts": [Vector2(1500, 3000), Vector2(2200, 2000), Vector2(3600, 3200), Vector2(4300, 2500), Vector2(5000, 1000), Vector2(1700, 1100)],
		"rivals": [{"at": Vector2(3900, 1400), "n": 2, "boss": false}, {"at": Vector2(5000, 2300), "n": 2, "boss": false}, {"at": Vector2(2800, 700), "n": 2, "boss": false}, {"at": Vector2(4800, 3700), "n": 1, "boss": false}]},
	"marsh": {"name": "Ashmaw Marsh", "w": 6144, "h": 4608, "seed": 61, "type": "marsh",
		"den": Vector2(1000, 3500), "landmark": Vector2(3300, 2200),
		"herds": [{"at": Vector2(4600, 3000), "n": 7, "sp": "deer", "weak": 2}],
		"mud": [Rect2(1800, 3000, 600, 400), Rect2(2600, 2500, 500, 400), Rect2(3800, 2800, 600, 380), Rect2(2300, 1500, 560, 360), Rect2(4200, 1500, 520, 400), Rect2(3300, 3600, 600, 360), Rect2(1400, 1900, 480, 380)],
		"posts": [Vector2(1700, 3900), Vector2(2800, 3300), Vector2(3600, 1900), Vector2(4900, 2200)],
		"rivals": [],
		"raid": [Vector2(6000, 300), Vector2(6000, 2200), Vector2(5800, 4500), Vector2(3000, 80)]},
	"stonewater": {"name": "Stonewater", "w": 6144, "h": 4608, "seed": 11, "type": "hills",
		"den": Vector2(700, 2500), "landmark": Vector2(3100, 2300),
		"herds": [{"at": Vector2(3000, 900), "n": 5, "sp": "deer", "weak": 2}, {"at": Vector2(3500, 3600), "n": 9, "sp": "elk", "weak": 3}],
		"mud": [Rect2(1500, 2000, 420, 300), Rect2(2700, 1500, 360, 280), Rect2(1200, 900, 320, 260), Rect2(4000, 2800, 520, 360)],
		"posts": [Vector2(1500, 2800), Vector2(2600, 2500), Vector2(1000, 1200), Vector2(3400, 1500), Vector2(4300, 1000), Vector2(5000, 2200)],
		"rivals": [{"at": Vector2(4300, 2400), "n": 2, "boss": false}, {"at": Vector2(4500, 1300), "n": 2, "boss": false}, {"at": Vector2(5100, 3300), "n": 2, "boss": false}, {"at": Vector2(5400, 1100), "n": 1, "boss": true}],
		"raid": [Vector2(6000, 700), Vector2(6000, 3600)]},
	# Winter maps (2026-12-12): snow on the ground, snowfall, frozen water you can run across.
	"frostfang": {"name": "Frostfang", "w": 4096, "h": 3072, "seed": 71, "type": "tundra", "weather": "snow",
		"den": Vector2(600, 2400), "landmark": Vector2(2000, 1400),
		"herds": [{"at": Vector2(3000, 900), "n": 5, "sp": "deer", "weak": 2}, {"at": Vector2(3300, 2300), "n": 6, "sp": "elk", "weak": 2}],
		"mud": [], "posts": [Vector2(1400, 2700), Vector2(2500, 2300), Vector2(1000, 1100), Vector2(3500, 1500)], "rivals": []},
	"whiteout": {"name": "Whiteout Pass", "w": 6144, "h": 4608, "seed": 83, "type": "tundra", "weather": "blizzard",
		"den": Vector2(800, 3700), "landmark": Vector2(3000, 2300),
		"herds": [{"at": Vector2(4600, 1200), "n": 7, "sp": "elk", "weak": 3}, {"at": Vector2(1800, 1100), "n": 5, "sp": "deer", "weak": 2}, {"at": Vector2(5000, 3400), "n": 6, "sp": "deer", "weak": 2}],
		"mud": [], "posts": [Vector2(1700, 3300), Vector2(2800, 3600), Vector2(3900, 2000), Vector2(1500, 2000)], "rivals": []},
	"icefield": {"name": "Glassmere Ice", "w": 6144, "h": 4608, "seed": 97, "type": "ice", "weather": "snow",
		"den": Vector2(900, 3600), "landmark": Vector2(3200, 2000),
		"herds": [{"at": Vector2(4800, 1000), "n": 8, "sp": "elk", "weak": 3}, {"at": Vector2(2200, 800), "n": 6, "sp": "deer", "weak": 2}, {"at": Vector2(5000, 3300), "n": 5, "sp": "bison", "weak": 2}],
		"mud": [], "posts": [Vector2(1800, 3100), Vector2(2800, 3400), Vector2(4000, 2500), Vector2(1600, 1700), Vector2(4600, 1700)],
		"rivals": [{"at": Vector2(4300, 2600), "n": 2, "boss": false}]},
	# Four more lands (2026-12-13, owner: "add in more levels").
	"mistwood": {"name": "Mistwood", "w": 6144, "h": 4608, "seed": 127, "type": "valleys",
		"den": Vector2(900, 3700), "landmark": Vector2(3200, 2100),
		"herds": [{"at": Vector2(4500, 1200), "n": 7, "sp": "deer", "weak": 2}, {"at": Vector2(2100, 1100), "n": 6, "sp": "elk", "weak": 2}, {"at": Vector2(4900, 3400), "n": 8, "sp": "elk", "weak": 3}],
		"mud": [Rect2(2300, 2900, 460, 340), Rect2(3700, 1700, 420, 300), Rect2(1500, 1900, 380, 300)],
		"posts": [Vector2(1700, 3900), Vector2(2800, 3300), Vector2(1300, 2400), Vector2(2600, 1500), Vector2(4100, 2500), Vector2(5200, 2100)],
		"rivals": []},
	"emberfall": {"name": "Emberfall", "w": 6144, "h": 4608, "seed": 139, "type": "badlands",
		"den": Vector2(900, 3600), "landmark": Vector2(3100, 2000),
		"herds": [{"at": Vector2(4300, 1100), "n": 6, "sp": "deer", "weak": 2}, {"at": Vector2(4800, 3200), "n": 7, "sp": "elk", "weak": 2}, {"at": Vector2(2600, 2400), "n": 5, "sp": "horse", "weak": 2}],
		"mud": [Rect2(2600, 3200, 400, 280)],
		"posts": [Vector2(1600, 3100), Vector2(2400, 2100), Vector2(3700, 3100), Vector2(4500, 2300), Vector2(1900, 1200)],
		"rivals": [{"at": Vector2(3300, 2700), "n": 2, "boss": false}, {"at": Vector2(4000, 1700), "n": 2, "boss": false}, {"at": Vector2(5100, 2500), "n": 1, "boss": false}]},
	"starcrag": {"name": "Starcrag", "w": 6144, "h": 4608, "seed": 151, "type": "highlands",
		"den": Vector2(1000, 3700), "landmark": Vector2(3200, 1700),
		"herds": [{"at": Vector2(4400, 1200), "n": 6, "sp": "bison", "weak": 2}, {"at": Vector2(2200, 1300), "n": 4, "sp": "bison", "weak": 2}, {"at": Vector2(4900, 3200), "n": 6, "sp": "elk", "weak": 2}],
		"mud": [Rect2(2100, 2500, 400, 300)],
		"posts": [Vector2(1700, 3100), Vector2(2800, 3400), Vector2(1900, 1900), Vector2(3900, 2400), Vector2(5100, 1700)],
		"rivals": [],
		"raid": [Vector2(6000, 800), Vector2(6000, 2600), Vector2(3400, 80), Vector2(5600, 4500)]},
	"reedmere": {"name": "Reedmere", "w": 6144, "h": 4608, "seed": 163, "type": "marsh",
		"den": Vector2(900, 3500), "landmark": Vector2(3100, 2100),
		"herds": [{"at": Vector2(4400, 1300), "n": 7, "sp": "deer", "weak": 2}, {"at": Vector2(2300, 1100), "n": 6, "sp": "deer", "weak": 2}, {"at": Vector2(5300, 1700), "n": 6, "sp": "elk", "weak": 2}],
		"mud": [Rect2(1900, 2900, 560, 380), Rect2(2700, 2400, 480, 360), Rect2(3900, 2700, 560, 360), Rect2(2400, 1500, 520, 340), Rect2(4300, 1700, 480, 360)],
		"posts": [Vector2(1700, 3800), Vector2(2800, 3300), Vector2(1400, 2300), Vector2(3600, 1800), Vector2(4900, 1900), Vector2(3500, 1100)],
		"rivals": [{"at": Vector2(3900, 1900), "n": 2, "boss": false}]},
	# The duel: no herds, the pack watches, the alpha waits at Howl Point.
	"moonfall": {"name": "Moonfall", "w": 4096, "h": 3072, "seed": 109, "type": "hills", "night": true,
		"den": Vector2(700, 2500), "landmark": Vector2(2100, 1500),
		"herds": [], "mud": [], "posts": [Vector2(1400, 2100)],
		"rivals": [{"at": Vector2(2100, 1500), "n": 1, "alpha": true}]},
}

# ---------- campaign missions ----------
## Each is playable once the one before is finished. "par" is the time for the second
## star; the third is for losing no wolf. "reward" is renown for a first win (replays
## pay a third), +10 for each star above the first.
const MISSIONS := [
	# ---- Act I: the pup. Sable, the alpha, calls the orders; you keep up and learn. ----
	{"id": "c01", "sky": "dawn", "act": 1, "rank": 0, "map": "valley", "title": "First Steps", "guide": true,
		"intro": "Spring in Stonewater Valley. You are the smallest of the pack, and the pack is moving. Sable, the alpha, walks ahead. Keep up.",
		"brief": "Follow the alpha's calls. Run when she runs: her paw prints show the way.",
		"outro": "Sable looks back and nods once. A pup who can run can learn the rest.",
		"orders": [
			{"k": "go", "at": Vector2(1500, 2250), "r": 190.0, "text": "Sable: to the old pine! Keep up."},
			{"k": "go", "at": Vector2(2000, 1800), "r": 200.0, "text": "Sable: sprint! Hold Shift and run to the stones."},
			{"k": "go", "at": Vector2(2100, 1500), "r": 230.0, "text": "Sable: up to Howl Point. Climb."},
			{"k": "hold", "at": Vector2(2100, 1500), "r": 260.0, "secs": 3.0, "text": "Sable: wait here. Listen to the valley."},
			{"k": "spot", "n": 1, "text": "Sable: nose up! Press Sense (E) and find the herd on the wind."},
			{"k": "mark", "n": 1, "text": "Sable: every wolf marks the border. Walk up to the scent post."},
			{"k": "den", "text": "Sable: race you home to the den!"}],
		"objectives": [{"t": "orders"}], "par": 300, "reward": 50},
	{"id": "c02", "act": 1, "rank": 0, "map": "valley", "title": "First Bite", "guide": true,
		"intro": "Smell the wind. Somewhere on the far slope there is a herd, and you are old enough to be hungry.",
		"brief": "Learn to follow a scent and to bite. Sable drives the herd; you finish the weak one.",
		"outro": "Your first meal for the pack. Sable lets you eat first, the highest honour a pup can have.",
		"orders": [
			{"k": "go", "at": Vector2(2300, 1700), "r": 220.0, "text": "Sable: low and quiet. To the ridge."},
			{"k": "spot", "n": 1, "text": "Sable: nose up! Press Sense (E) and follow the scent on the air to the herd."},
			{"k": "bite", "n": 1, "text": "Sable: the weak one lags. Run it down, then hold Bite!"},
			{"k": "feed", "text": "Sable: eat. You earned the first bite. Stay by the kill."},
			{"k": "mark", "n": 1, "text": "Sable: now leave your mark on the scent post."},
			{"k": "den", "text": "Sable: back to the den before dark."}],
		"objectives": [{"t": "orders"}], "par": 480, "reward": 50},
	{"id": "c03", "act": 1, "rank": 0, "map": "frostfang", "title": "Snow Pup", "guide": true,
		"intro": "Winter comes early to Frostfang. Snow muffles everything but scent, and scent is a trail you can see.",
		"brief": "Follow the scent trail through the snow, find the herd and take your first prey of the winter.",
		"outro": "Your paws are numb and your belly is full. When the thaw comes, Sable says you will scout.",
		"orders": [
			{"k": "go", "at": Vector2(1500, 1900), "r": 220.0, "text": "Sable: stay in my tracks. The snow is deep."},
			{"k": "spot", "n": 1, "text": "Sable: Sense (E). That colour on the air is the herd's scent. Follow it."},
			{"k": "bite", "n": 1, "text": "Sable: the weak ones fall behind in snow. Bite!"},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "bite", "n": 1, "text": "Sable: the pack is still hungry. One more."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "howlpoint", "text": "Sable: up to Howl Point, and howl (Q) for the pack."}],
		"objectives": [{"t": "orders"}], "par": 600, "reward": 50},
	{"id": "c17", "sky": "night", "act": 1, "rank": 0, "map": "valley", "title": "Moon Tracks", "guide": true,
		"intro": "A full moon over the valley. Sable is going out to walk the border, and tonight she lets you come. You cannot see far. You do not need to: she leaves her tracks.",
		"brief": "Follow Sable's paw prints through the dark. Where they end in a circle, she is waiting.",
		"outro": "At Howl Point the whole pack sings, and for the first time one small voice sings with them.",
		"orders": [
			{"k": "go", "at": Vector2(1200, 2000), "r": 190.0, "text": "Sable: stay on my tracks, little one."},
			{"k": "go", "at": Vector2(1700, 1500), "r": 200.0, "text": "Sable: this way. Smell that? A fox went by."},
			{"k": "go", "at": Vector2(2100, 1500), "r": 230.0, "text": "Sable: up to Howl Point. The others are waiting."},
			{"k": "hold", "at": Vector2(2100, 1500), "r": 260.0, "secs": 4.0, "text": "Sable: now listen. This is what a pack sounds like."},
			{"k": "howlpoint", "text": "Sable: now you. Howl (Q)!"},
			{"k": "spot", "n": 1, "text": "Sable: one more lesson. Find the herd by scent: Sense (E)."},
			{"k": "den", "text": "Sable: home. Stay on my tracks."}],
		"objectives": [{"t": "orders"}], "par": 400, "reward": 50},
	# ---- Act II: the scout. Search for a meal, then report back to the pack. ----
	{"id": "c04", "sky": "dusk", "act": 2, "rank": 1, "map": "flats", "title": "Nose Up", "hunger": 25,
		"intro": "The pack is thin and hungry. Sable sends you out alone: find the herd, then come home and howl so the others can hunt.",
		"brief": "Find a herd with your nose (Sense, E), then report back at the den with a Howl (Q).",
		"outro": "The pack runs where you pointed, and comes home fed. Dart lowers her head as you pass.",
		# Until 2026-12-13 the goals were: [{"t": "spot", "n": 1}, {"t": "report"}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "Find a herd: press Sense (E) and follow the scent."},
			{"k": "mark", "n": 2, "text": "Mark two scent posts on the way."},
			{"k": "report", "text": "Run to the den and howl (Q) to report."},
			{"k": "bite", "n": 1, "text": "Sable: well found! Now hunt with us: hold Bite on a tired one."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."}],
		"objectives": [{"t": "orders"}], "par": 840, "reward": 80},
	{"id": "c05", "sky": "overcast", "act": 2, "rank": 1, "map": "pines", "title": "The Long Trail", "hunger": 30,
		"intro": "The elk have left the valley. Hollow Pines is old forest, and the herds could be anywhere. Use the trails, and your nose.",
		"brief": "Find two herds, map a third of the land, and report back to the den.",
		"outro": "Three days of tracking. The pack eats on your word now.",
		# Until 2026-12-13 the goals were: [{"t": "spot", "n": 2}, {"t": "scout", "pct": 35}, {"t": "report"}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "Find a herd: press Sense (E) and follow the scent."},
			{"k": "mark", "n": 2, "text": "Mark two scent posts on the way."},
			{"k": "spot", "n": 2, "text": "One herd is not enough. Find another."},
			{"k": "report", "text": "Run to the den and howl (Q) to report."},
			{"k": "bite", "n": 1, "text": "Sable: well found! Now hunt with us: hold Bite on a tired one."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."}],
		"objectives": [{"t": "orders"}, {"t": "scout", "pct": 25}], "par": 1200, "reward": 80},
	{"id": "c06", "act": 2, "rank": 1, "map": "whiteout", "title": "Whiteout", "hunger": 20,
		"intro": "A blizzard swallows Whiteout Pass. You cannot see ten wolf-lengths. Scent is all you have, and it lies in the wind.",
		"brief": "In the whiteout, Sense is your eyes. Light the scent trail, find the herds, and bring the news home.",
		"outro": "You come home white to the ears. Sable says nothing, then touches her nose to yours.",
		# Until 2026-12-13 the goals were: [{"t": "spot", "n": 2}, {"t": "report"}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "The blizzard hides everything. Press Sense (E) and follow the scent."},
			{"k": "spot", "n": 2, "text": "One herd is not enough. Find another."},
			{"k": "report", "text": "Run to the den and howl (Q) to report."},
			{"k": "bite", "n": 1, "text": "Sable: well found! Now hunt with us: hold Bite on a tired one."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "den", "text": "Sable: the storm is rising. Home to the den!"}],
		"objectives": [{"t": "orders"}], "par": 1200, "reward": 90},
	{"id": "c18", "sky": "overcast", "act": 2, "rank": 1, "map": "mistwood", "title": "Mist Hollow", "hunger": 25,
		"intro": "Mistwood lies under fog from dawn to dusk. Eyes are no use here. The elk know it, and hide in the white. Your nose knows better.",
		"brief": "Find two herds in the fog with Sense (E), mark three scent posts on the way, and report back at the den with a Howl (Q).",
		"outro": "You walk out of the fog with burrs in your coat and the whole wood in your head.",
		# Until 2026-12-13 the goals were: [{"t": "spot", "n": 2}, {"t": "mark", "n": 3}, {"t": "report"}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "Find a herd: press Sense (E) and follow the scent."},
			{"k": "mark", "n": 2, "text": "Mark two scent posts on the way."},
			{"k": "spot", "n": 2, "text": "One herd is not enough. Find another."},
			{"k": "mark", "n": 3, "text": "Mark a third scent post."},
			{"k": "report", "text": "Run to the den and howl (Q) to report."},
			{"k": "bite", "n": 1, "text": "Sable: well found! Now hunt with us: hold Bite on a tired one."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."}],
		"objectives": [{"t": "orders"}], "par": 1320, "reward": 90},
	# ---- Act III: the support wolf. The alpha calls the plays: flank, cut off, strike. ----
	{"id": "c07", "act": 3, "rank": 2, "map": "flats", "title": "Flank Left",
		"intro": "You are no pup now. Sable puts you on the line: a wolf who goes where the alpha points, and goes fast.",
		"brief": "Follow Sable's calls: flank wide, cut across, and bite what turns.",
		"outro": "The herd broke exactly where Sable wanted it. A pack is one animal with many legs.",
		"orders": [
			{"k": "go", "at": Vector2(2400, 2200), "r": 230.0, "text": "Sable: move up with the pack."},
			{"k": "flank", "side": 1, "r": 190.0, "text": "Sable: flank wide on the left! I push from the front."},
			{"k": "bite", "n": 1, "text": "Sable: now! Take the one that turns."},
			{"k": "flank", "side": -1, "r": 190.0, "text": "Sable: swing right. Cut across them!"},
			{"k": "bite", "n": 1, "text": "Sable: finish it."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "rivals", "n": 2, "text": "Sable: Ashmaw scouts on our kill! Drive them off."},
			{"k": "den", "text": "Sable: good. Now home to the den."}],
		"objectives": [{"t": "orders"}], "par": 960, "reward": 80},
	{"id": "c08", "sky": "dawn", "act": 3, "rank": 2, "map": "scree", "title": "Cut Them Off",
		"intro": "The scree is steep, and the herd knows it. Run them downhill and there is no catching them. Get ahead.",
		"brief": "Get ahead of the herd and cut off its escape. The alpha tells you where.",
		"outro": "They had nowhere left to run. You learned to be where the prey is going, not where it is.",
		"orders": [
			{"k": "go", "at": Vector2(2400, 3000), "r": 230.0, "text": "Sable: up the scree, quietly."},
			{"k": "cut", "r": 200.0, "text": "Sable: get ahead of them! Cut off the ridge."},
			{"k": "bite", "n": 1, "text": "Sable: they are boxed in. Strike!"},
			{"k": "flank", "side": -1, "r": 200.0, "text": "Sable: round the rocks, left side."},
			{"k": "bite", "n": 1, "text": "Sable: one more for the den."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "mark", "n": 2, "text": "Sable: this slope is ours. Mark two scent posts."},
			{"k": "howlpoint", "text": "Sable: to Howl Point. Tell the valley (Q)."}],
		"objectives": [{"t": "orders"}], "par": 1200, "reward": 85},
	{"id": "c09", "act": 3, "rank": 2, "map": "pines", "title": "Night Raid",
		"intro": "Raiders come for the den at night. The alpha cannot be everywhere, and she needs a wolf she can trust at her flank.",
		"brief": "Hold the den until dawn: every wolf you drive off is a wolf that cannot bite your pack.",
		"outro": "Dawn. The den stands. Sable looks at the blood on your muzzle, and does not tell you to wipe it.",
		"objectives": [{"t": "defend", "secs": 150}], "par": 150, "reward": 90,
		"waves": [[12, 2, false], [55, 3, false], [100, 3, false]]},
	{"id": "c10", "sky": "dusk", "act": 3, "rank": 2, "map": "icefield", "title": "Frozen Lake",
		"intro": "Glassmere has frozen from shore to shore. The elk will slide on it. Wolves have claws, and a plan.",
		"brief": "Cut the herd off from the shore and let the ice do the rest. Paws slip on the ice: plan your turns.",
		"outro": "The elk slid and scattered like dropped sticks. Sable looks at you with something new: a measuring look.",
		"orders": [
			{"k": "go", "at": Vector2(2600, 2800), "r": 240.0, "text": "Sable: careful, the lake is ice. Paws slip."},
			{"k": "cut", "r": 220.0, "text": "Sable: cut them off from the shore! They slip, we do not."},
			{"k": "bite", "n": 1, "text": "Sable: strike while they are down!"},
			{"k": "flank", "side": 1, "r": 220.0, "text": "Sable: round the pressure ridge."},
			{"k": "bite", "n": 1, "text": "Sable: the winter is long. Feed the pack."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "rivals", "n": 2, "text": "Sable: strangers on the ice. See them off!"},
			{"k": "den", "text": "Sable: good. Now home to the den."}],
		"objectives": [{"t": "orders"}], "par": 1200, "reward": 95},
	{"id": "c19", "sky": "dawn", "act": 3, "rank": 2, "map": "reedmere", "title": "Reed Runners",
		"intro": "Dawn on Reedmere. The deer come down to drink while the mist still hides them. It hides wolves just as well.",
		"brief": "Follow Sable's tracks through the reeds, then flank and cut the deer off before they reach deep water.",
		"outro": "Wet to the belly and fed. Sable shakes the marsh out of her coat, right over you.",
		"orders": [
			{"k": "go", "at": Vector2(2300, 2600), "r": 230.0, "text": "Sable: through the reeds. Step where I step."},
			{"k": "flank", "side": 1, "r": 200.0, "text": "Sable: go wide on the left. Stay in the mist."},
			{"k": "bite", "n": 1, "text": "Sable: now! Take the slow one."},
			{"k": "cut", "r": 210.0, "text": "Sable: they run for the water. Get ahead of them!"},
			{"k": "bite", "n": 1, "text": "Sable: one more. The pups are hungry."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "mark", "n": 2, "text": "Sable: mark two scent posts. The marsh is ours."},
			{"k": "den", "text": "Sable: good. Now home to the den."}],
		"objectives": [{"t": "orders"}], "par": 1080, "reward": 90},
	{"id": "c20", "sky": "dusk", "act": 3, "rank": 2, "map": "emberfall", "title": "Ember Dusk",
		"intro": "The sun goes down red over Emberfall, and Ashmaw wolves have been seen on the ridge. Sable takes the pack out to answer them.",
		"brief": "Drive off three Ashmaw wolves at Sable's side, then bring down a meal before dark.",
		"outro": "They ran into the last light. Sable watches them go, then looks at you for a long time.",
		# Until 2026-12-13 the goals were: [{"t": "rivals", "n": 3}, {"t": "hunt", "n": 1}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "mark", "n": 2, "text": "Sable: mark the ridge so they know whose it is. Two posts."},
			{"k": "rivals", "n": 3, "text": "Sable: Ashmaw! Drive three of them off."},
			{"k": "spot", "n": 1, "text": "Sable: the pack still has to eat. Find a herd."},
			{"k": "bite", "n": 1, "text": "Sable: take the slow one."},
			{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
			{"k": "howlpoint", "text": "Sable: to Howl Point. Let Ashmaw hear us (Q)."}],
		"objectives": [{"t": "orders"}], "par": 1200, "reward": 95},
	# ---- Act IV: the challenge. Beat the alpha and the pack is yours. ----
	{"id": "c11", "act": 4, "rank": 3, "map": "moonfall", "title": "Blood Moon", "duel": true,
		"intro": "A pack has two kinds of wolves: those who follow, and one who leads. Sable is strong, and old, and this winter was hard. The pack is watching. Challenge her at Howl Point.",
		"brief": "Face Sable at Howl Point. Dodge her lunges, bite when she overreaches, and make her yield. Do not kill her: a leader needs a pack that will follow.",
		"outro": "She lowers her head. The pack goes silent. Then, one by one, they howl for you.",
		"objectives": [{"t": "duel"}], "par": 300, "reward": 150},
	# ---- Act V: the alpha. Lead the pack; direct the hunt. ----
	{"id": "c12", "act": 5, "rank": 4, "map": "valley", "title": "The Pack Is Yours",
		"intro": "A new leader's first hunt. Hold Howl (Q) to open the wheel: Drive, Flank, Strike. The pack will do as you say. Choose well.",
		"brief": "Lead the hunt: Drive to tire the prey, Flank to cut it off, Strike when it can be held. Bring down two animals.",
		"outro": "They hunt as one. They hunt as you do.",
		# Until 2026-12-13 the goals were: [{"t": "hunt", "n": 2}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "Find a herd for your pack: Sense (E)."},
			{"k": "bite", "n": 1, "text": "Hold Howl (Q) for the wheel: Drive, then Strike. Bring one down."},
			{"k": "feed", "text": "An alpha lets the pack eat first. Stay by the kill."},
			{"k": "mark", "n": 2, "text": "An alpha marks the land. Mark two scent posts."},
			{"k": "bite", "n": 1, "text": "The pups need more. Bring down another."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "howlpoint", "text": "Lead the pack to Howl Point and howl (Q)."}],
		"objectives": [{"t": "orders"}], "par": 720, "reward": 100},
	{"id": "c13", "sky": "dusk", "act": 5, "rank": 4, "map": "ridge", "title": "Borders",
		"intro": "Ashmaw wolves are testing your borders. A leader marks the land, and answers whoever will not respect it.",
		"brief": "Mark five scent posts and drive off the Ashmaw wolves. Keep the pack together with Guard.",
		"outro": "The ridge smells of Stonewater again.",
		# Until 2026-12-13 the goals were: [{"t": "mark", "n": 5}, {"t": "rivals", "n": 5}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "mark", "n": 2, "text": "Mark two scent posts on the border."},
			{"k": "rivals", "n": 2, "text": "Ashmaw wolves! Drive off two of them."},
			{"k": "mark", "n": 4, "text": "Keep marking: four posts."},
			{"k": "bite", "n": 1, "text": "A fight makes a pack hungry. Bring down a meal."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "mark", "n": 5, "text": "Mark the last post."},
			{"k": "rivals", "n": 3, "text": "They are back. Drive off three more."},
			{"k": "den", "text": "Lead the pack home to the den."}],
		"objectives": [{"t": "orders"}], "par": 1440, "reward": 110},
	{"id": "c14", "act": 5, "rank": 4, "map": "frostfang", "title": "Winter Pack", "hunger": 30,
		"intro": "Deep winter. Many mouths to feed. A good alpha leads the hunt, and never eats before the pack.",
		"brief": "Follow the scent trail through the snow and bring down four animals before the pack starves.",
		"outro": "Snow on every back, and every belly full. This is what leading means.",
		# Until 2026-12-13 the goals were: [{"t": "hunt", "n": 4}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "Find a herd: press Sense (E) and follow the scent."},
			{"k": "bite", "n": 2, "text": "Bring down two animals."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "rivals", "n": 2, "text": "The smell of blood brings strangers. Drive them off."},
			{"k": "bite", "n": 2, "text": "Two more, or the pack will not last the winter."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "den", "text": "Lead the pack home to the den."}],
		"objectives": [{"t": "orders"}], "par": 1200, "reward": 120},
	{"id": "c21", "sky": "overcast", "act": 5, "rank": 4, "map": "starcrag", "title": "The Great Ones",
		"intro": "Bison have come up to Starcrag. One of them feeds the pack for a week, and one kick from them ends a wolf. This is a hunt for a whole pack and a careful alpha.",
		"brief": "Bring down two bison. Drive them until they tire, Flank to turn them, and Strike only when they can be held.",
		"outro": "The pack eats until it cannot move. Nobody was kicked. That part is your doing.",
		# Until 2026-12-13 the goals were: [{"t": "hunt", "n": 2, "sp": "bison"}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "Find the bison: Sense (E)."},
			{"k": "bite", "n": 1, "sp": "bison", "text": "Drive it until it tires, then Strike. Bring down a bison."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "mark", "n": 2, "text": "Mark two scent posts on the crag."},
			{"k": "bite", "n": 1, "sp": "bison", "text": "One more bison feeds the pack for a week."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "howlpoint", "text": "Lead the pack to Howl Point and howl (Q)."}],
		"objectives": [{"t": "orders"}], "par": 1440, "reward": 120},
	{"id": "c22", "sky": "night", "act": 5, "rank": 4, "map": "mistwood", "title": "The Gathering Howl",
		"intro": "Once a year the pack walks its whole land by moonlight and sings from the high stone, so every wolf for miles knows whose wood this is.",
		"brief": "Mark four scent posts by night, then bring the pack to Howl Point.",
		"outro": "The howl rolls down the valley and comes back from the hills. Far off, something answers, and thinks better of it.",
		# Until 2026-12-13 the goals were: [{"t": "mark", "n": 4}, {"t": "reach"}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "mark", "n": 2, "text": "Mark two scent posts by moonlight."},
			{"k": "bite", "n": 1, "text": "A long walk needs a meal. Bring one down."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "mark", "n": 4, "text": "Keep marking: four posts."},
			{"k": "rivals", "n": 2, "text": "Something answers from the dark. Drive them off."},
			{"k": "howlpoint", "text": "Lead the pack to Howl Point and howl (Q)."}],
		"objectives": [{"t": "orders"}], "par": 1200, "reward": 110},
	{"id": "c15", "act": 5, "rank": 4, "map": "marsh", "title": "Night Siege",
		"intro": "Ashmaw attacks the den from every side, in the fog. This is the night the old alpha trained you for.",
		"brief": "Guard the den and keep the pack together in the fog.",
		"outro": "Ashmaw runs home beaten. Sable, at your shoulder, howls first.",
		"objectives": [{"t": "defend", "secs": 200}], "par": 200, "reward": 130,
		"waves": [[10, 3, false], [50, 3, false], [95, 4, false], [140, 4, true]]},
	{"id": "c16", "sky": "overcast", "act": 5, "rank": 4, "map": "stonewater", "title": "Stonewater",
		"intro": "Skarn, alpha of Ashmaw, wants the valley. This is the last winter of the old fight. Break his line, and bring the valley back.",
		"brief": "Break the Ashmaw line, face Skarn, and keep the valley.",
		"outro": "Skarn runs. The valley is yours, and the howl carries on.",
		# Until 2026-12-13 the goals were: [{"t": "rivals", "n": 6}, {"t": "hunt", "n": 2}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "rivals", "n": 3, "text": "Break the Ashmaw line: drive off three."},
			{"k": "bite", "n": 1, "text": "The pack fights better fed. Bring down a meal."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "mark", "n": 3, "text": "Take the valley back: mark three posts."},
			{"k": "rivals", "n": 3, "text": "Skarn and his guard. Drive them off!"},
			{"k": "bite", "n": 1, "text": "Feed the pack once more."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "howlpoint", "text": "The valley is yours. Howl (Q) from Howl Point."}],
		"objectives": [{"t": "orders"}], "par": 1800, "reward": 150},
	# ---- Act VI: the elder (2026-12-13). Many winters on: the grey muzzle still leads. ----
	{"id": "c23", "sky": "dusk", "act": 6, "rank": 5, "map": "reedmere", "title": "Old Paths",
		"intro": "Many winters on. Your muzzle is grey and the pups call you Elder. You still know every path in Reedmere, and the pack still eats where you lead.",
		"brief": "Walk the old paths: map a third of the marsh, mark five scent posts, and bring down two animals.",
		"outro": "The young wolves ran ahead all day. They still ended up where you were going.",
		# Until 2026-12-13 the goals were: [{"t": "scout", "pct": 30}, {"t": "mark", "n": 5}, {"t": "hunt", "n": 2}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "mark", "n": 2, "text": "Walk the old paths: mark two scent posts."},
			{"k": "bite", "n": 1, "text": "Show the young ones how. Bring one down."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "mark", "n": 5, "text": "Mark the rest: five posts."},
			{"k": "rivals", "n": 2, "text": "Young strangers test an old wolf. Drive them off."},
			{"k": "bite", "n": 1, "text": "Feed the pack once more."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "den", "text": "Lead the pack home to the den."}],
		"objectives": [{"t": "orders"}, {"t": "scout", "pct": 30}], "par": 1680, "reward": 130},
	{"id": "c24", "act": 6, "rank": 5, "map": "starcrag", "title": "The Long Night",
		"intro": "Skarn's sons have come for the high den, on the longest night of the year. They are young and fast. You have done this before.",
		"brief": "Hold the den on Starcrag until dawn. Keep the pack close with Guard, and use the Rallying Howl.",
		"outro": "Dawn finds the den standing, and three young raiders learning to respect grey fur.",
		"objectives": [{"t": "defend", "secs": 210}], "par": 210, "reward": 140,
		"waves": [[12, 3, false], [60, 3, false], [110, 4, false], [160, 4, true]]},
	{"id": "c25", "sky": "dusk", "act": 6, "rank": 5, "map": "frostfang", "title": "The Last Winter Hunt", "hunger": 35,
		"intro": "Snow again, and a red evening. One more hunt before the dark months, with the whole pack behind you and a pup at your heel who watches everything you do.",
		"brief": "Bring down three animals in the snow, then lead the pack up to Howl Point.",
		"outro": "At Howl Point the pup lifts its head beside yours. The valley is Stonewater's, and will be.",
		# Until 2026-12-13 the goals were: [{"t": "hunt", "n": 3}, {"t": "reach"}]. Now a chain of stages (owner: "missions can be much longer").
		"orders": [
			{"k": "spot", "n": 1, "text": "Find a herd: press Sense (E) and follow the scent."},
			{"k": "bite", "n": 2, "text": "Bring down two animals."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "rivals", "n": 3, "text": "Skarn's sons want your kill. Drive them off."},
			{"k": "bite", "n": 1, "text": "One more for the dark months."},
			{"k": "feed", "text": "Let the pack eat. Stay by the kill."},
			{"k": "howlpoint", "text": "Lead the pack to Howl Point and howl (Q)."}],
		"objectives": [{"t": "orders"}], "par": 1320, "reward": 150},
]

## Act names for the Campaign card.
const ACTS := {1: "I · The Pup", 2: "II · The Scout", 3: "III · The Pack", 4: "IV · The Challenge", 5: "V · The Alpha", 6: "VI · The Elder"}

# ---------- the open world ----------
## Roaming has no goal of its own: Sable, waiting at Howl Point, hands out the tasks below one after another.
const WORLD_MISSION := {"id": "world", "map": "home", "title": "Stonewater", "free": true, "hunger": 70,
	"intro": "", "brief": "", "outro": "", "objectives": [], "par": 0, "reward": 0}

## Sable's tasks, in order. "rank": the rank the wolf holds once the task is done (the pack grows with it).
## The first one is the lesson (owner: "the first mission should explain the UI, the gameplay").
const WORLD_TASKS := [
	{"id": "w1", "title": "First Steps", "rank": 0, "reward": 40, "orders": [
		{"k": "go", "at": Vector2(5450, 4810), "r": 200.0, "text": "Sable: come, little one. Move, and follow me."},
		{"k": "go", "at": Vector2(5650, 4640), "r": 230.0, "text": "Sable: now run! Hold Sprint. The green bar is your energy: it fills again when you slow down."},
		{"k": "drink", "text": "Sable: the blue bar is thirst. Stand in the water and drink."},
		{"k": "sense", "text": "Sable: now press Sense. The colour on the air leads to food."},
		{"k": "bite", "n": 1, "sp": "rabbit", "text": "Sable: a rabbit! Creep close with Sneak, then press Bite / Jump to leap on it. The orange bar is hunger."},
		{"k": "howlpoint", "text": "Sable: up to Howl Point with me, and howl. The pack always answers, and shows you where it is."},
		{"k": "mark", "n": 1, "text": "Sable: last lesson. Walk up to a scent post to mark it. Marked land is ours."}]},
	{"id": "w2", "title": "The Fishing Pool", "rank": 1, "reward": 50, "orders": [
		{"k": "fish", "n": 2, "text": "Sable: fish rise where the water ripples. Stand in the ripples and Bite."},
		{"k": "bite", "n": 2, "sp": "rabbit", "text": "Sable: two more rabbits. A wolf that feeds itself is half grown."},
		{"k": "den", "text": "Sable: home to the den. Tomorrow you scout for us."}]},
	{"id": "w3", "title": "Eyes of the Pack", "rank": 1, "reward": 60, "orders": [
		{"k": "spot", "more": 2, "text": "Sable: find two herds for the pack. Sense shows the way."},
		{"k": "report", "text": "Sable: come back to the den and howl to report."},
		{"k": "bite", "n": 1, "text": "Sable: well found! Now hunt with us: hold Bite on a tired one."},
		{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."}]},
	{"id": "w4", "title": "The West Pass", "rank": 2, "reward": 80, "orders": [
		{"k": "pass", "region": "west", "text": "Sable: beyond the ridge lies the Westwood. Find the pass and mark it."},
		{"k": "spot", "more": 1, "text": "Sable: new land, new herds. Find one in the Westwood."},
		{"k": "howlpoint", "text": "Sable: tell the valley. Howl from Howl Point."}]},
	{"id": "w5", "title": "Westwood Hunt", "rank": 2, "reward": 100, "orders": [
		{"k": "flank", "side": 1, "r": 200.0, "text": "Sable: flank wide on the left! I push from the front."},
		{"k": "bite", "n": 1, "text": "Sable: now! Take the one that turns."},
		{"k": "feed", "text": "Sable: eat. Stay by the kill while the pack feeds."},
		{"k": "rivals", "n": 2, "text": "Sable: strangers in our new wood. Drive them off!"},
		{"k": "den", "text": "Sable: good. Now home to the den."}]},
	# 2026-12-16: the North, and the food a lone wolf finds.
	{"id": "w6", "title": "The Snowpeaks", "rank": 2, "reward": 100, "orders": [
		{"k": "pass", "region": "north", "text": "Sable: north of Howl Point the peaks part. Find the pass and mark it."},
		{"k": "go", "at": Vector2(3600, 1100), "r": 300.0, "text": "Sable: an old cave lies up in the snow. Find it: rest there and the cold cannot reach you."},
		{"k": "bite", "n": 1, "sp": "hare", "text": "Sable: the hares wear white up here. Catch one."},
		{"k": "howlpoint", "text": "Sable: come down and howl from Howl Point. Let the valley know."}]},
	{"id": "w7", "title": "What the Land Gives", "rank": 2, "reward": 80, "orders": [
		{"k": "berries", "n": 2, "text": "Sable: lean times teach a wolf to eat berries. Find a red bush and Bite it."},
		{"k": "scavenge", "text": "Sable: something else made a kill and left meat behind. Sense finds it. Eat."},
		{"k": "bite", "n": 1, "sp": "grouse", "text": "Sable: a grouse sits tight in the grass, then bursts away. Sneak, then leap."},
		{"k": "find", "n": 1, "text": "Sable: the old ones left bones, antlers, feathers. Find one and keep it."}]},
	# 2026-12-16 (second round): the two new lands, each harder than the last, and a home for the pups.
	{"id": "w8", "title": "The Greymane Steppe", "rank": 3, "reward": 120, "orders": [
		{"k": "pass", "region": "east", "text": "Sable: east, the hills open onto the steppe. Find the gap and mark it."},
		{"k": "spot", "more": 1, "text": "Sable: the steppe herds are huge, and the wind carries your smell to them. Find one downwind."},
		{"k": "rivals", "n": 2, "text": "Sable: the Greymanes claim this grass. Drive two of them off!"},
		{"k": "bite", "n": 1, "text": "Sable: now we eat out here. Bring one down, together."},
		{"k": "howlpoint", "text": "Sable: home, and howl from Howl Point. The steppe is ours to hunt."}]},
	{"id": "w9", "title": "Millbrook", "rank": 4, "reward": 140, "orders": [
		{"k": "pass", "region": "south", "text": "Sable: south, past the low hills, live people. Find the way through and mark it."},
		{"k": "hold", "at": Vector2(5200, 7750), "r": 260.0, "secs": 6.0, "text": "Sable: lie on the hill above the farm and watch. Men with rifles walk the road by day. Stay low."},
		{"k": "bite", "n": 1, "sp": "sheep", "text": "Sable: a sheep, at dusk when they are tired. Take it and run!"},
		{"k": "den", "text": "Sable: home, fast! The farm will be up in arms."}]},
	{"id": "w10", "title": "A Home for the Pups", "rank": 4, "reward": 150, "orders": [
		{"k": "denthing", "n": 2, "text": "Sable: pups are coming in spring. Ask Ash at the den, and bring two things for the den."},
		{"k": "bear", "n": 1, "text": "Sable: a bear is stealing from our land. Drive it off, all of us together."},
		{"k": "howlpoint", "text": "Sable: howl from Howl Point. Every land knows our name now."}]},
	# 2026-12-28 (owner: "make more quests"): six more, after the pups' home. The first ten still open the den's life
	# (STORY_TASKS); these take the wolf to the top of Skyfang and down to the sea.
	{"id": "w11", "title": "The Top of the World", "rank": 4, "reward": 150, "orders": [
		{"k": "go", "at": Vector2(2760, 1760), "r": 320.0, "text": "Sable: every wolf of Stonewater climbs Skyfang once. Find the foot of its trail, past the Frost Cave."},
		{"k": "summit", "text": "Sable: follow the trail round and up. The flanks are too steep: only the trail climbs."},
		{"k": "howlat", "at": Vector2(1900, 1150), "r": 420.0, "text": "Sable: now howl from the summit. Let every land hear you."},
		{"k": "den", "text": "Sable: come home. You have seen all we hold, and what lies past it."}]},
	{"id": "w12", "title": "Old Roads", "rank": 4, "reward": 130, "orders": [
		{"k": "find", "n": 3, "text": "Sable: the old ones left more than bones. Find three things and keep them. Sense makes them shine."},
		{"k": "plant", "n": 1, "text": "Sable: a rare plant mends a wolf. Find one and Bite it."},
		{"k": "spring", "n": 1, "text": "Sable: drink at a spring. Their water is better than any pond's."},
		{"k": "mark", "more": 3, "text": "Sable: mark three more border posts on the way. A border goes stale if nobody walks it."}]},
	{"id": "w13", "title": "The Saltwind Shore", "rank": 4, "reward": 160, "orders": [
		{"k": "pass", "region": "shore", "text": "Sable: past the hunters' camp the wind smells of salt. Follow the river's far bank east, find the gap in the dunes and mark it."},
		{"k": "go", "at": Vector2(9185, 12130), "r": 330.0, "text": "Sable: a tower stands on the headland, with a light no man tends. Go and look."},
		{"k": "bite", "n": 2, "sp": "crab", "text": "Sable: crabs run on the wet sand. Quick! Two of them."},
		{"k": "drink", "text": "Sable: do not drink the sea. Find a pool in the marsh, or the creek."},
		{"k": "howlpoint", "text": "Sable: home, and howl from Howl Point. Stonewater reaches the sea now."}]},
	{"id": "w14", "title": "The Marsh King", "rank": 4, "reward": 180, "orders": [
		{"k": "spotsp", "sp": "moose", "text": "Sable: a moose lives in the salt marsh, bigger than any bison. Find it. Do not go near alone."},
		{"k": "bite", "n": 1, "sp": "moose", "text": "Sable: all of us, together. Tire it, keep clear of its hooves, and hold on."},
		{"k": "feed", "text": "Sable: eat. The whole pack eats for days on this."},
		{"k": "den", "text": "Sable: home, with full bellies."}]},
	{"id": "w15", "title": "The Saltfangs", "rank": 4, "reward": 180, "orders": [
		{"k": "rivals", "n": 3, "text": "Sable: a pack that smells of kelp hunts our shore. Drive three of them off."},
		{"k": "markin", "region": "shore", "n": 3, "text": "Sable: now mark the shore's border, three posts, so they know it is ours."},
		{"k": "go", "at": Vector2(1500, 12400), "r": 300.0, "text": "Sable: one last thing. An island lies off the west beach. Wade out along the sand bar."},
		{"k": "howlpoint", "text": "Sable: howl from Howl Point. From the peaks to the sea."}]},
	{"id": "w16", "title": "Keeper of Stonewater", "rank": 4, "reward": 250, "orders": [
		{"k": "denthing", "n": 2, "text": "Sable: Ash wants things from the shore for the den. Bring two."},
		{"k": "places", "more": 6, "text": "Sable: a keeper knows the land. Find six places you have not seen."},
		{"k": "sleep", "text": "Sable: then sleep in the den, on the bed you built. Night, or when you are worn out."},
		{"k": "howlpoint", "text": "Sable: one more howl at Howl Point, with all of us. This is your land to keep."}]},
	# 2026-12-29 (the Far Isles): two more, out over the sea.
	{"id": "w17", "title": "The Far Isles", "rank": 4, "reward": 220, "orders": [
		{"k": "pass", "region": "isles", "text": "Sable: on a clear day there is land out in the sea. An old post stands on the tip of the lighthouse's headland, the Sea Mark. Mark it."},
		{"k": "go", "at": Vector2(6100, 13640), "r": 420.0, "text": "Sable: now swim, south and a little west. Rest on the rocks on the way, and land on the big island."},
		{"k": "go", "at": Vector2(5200, 14300), "r": 330.0, "text": "Sable: men once kept a fire on its hill to warn their ships. Climb to it."},
		{"k": "drink", "text": "Sable: you cannot drink the sea out here either. The island has a tarn in its east meadow."},
		{"k": "bite", "n": 1, "sp": "goat", "text": "Sable: goats went wild on the island long ago. Quick on the rocks. One will do."},
		{"k": "howlat", "at": Vector2(5200, 14300), "r": 420.0, "text": "Sable: howl from the beacon hill. Let the mainland hear where a wolf of Stonewater stands."}]},
	{"id": "w18", "title": "The Drowned Road", "rank": 4, "reward": 240, "orders": [
		{"k": "go", "at": Vector2(3950, 15380), "r": 360.0, "text": "Sable: at low water a road of sand rises from the big island's west end. Walk it to the bones of the great whale. Mind the tide: it comes back."},
		{"k": "go", "at": Vector2(1900, 14800), "r": 330.0, "text": "Sable: the road goes on to the hermit's island. See what he left."},
		{"k": "denthing", "n": 1, "text": "Sable: Ash wants something from the isles for the den. Carry one home. It is a long swim: rest where you can."},
		{"k": "den", "text": "Sable: home. No pack has ever held more: the peaks, the shore, and the isles beyond."}]},
]

## The den's life (pups, the pack's year) begins once this many of Sable's tasks are done (the first ten, as before
## 2026-12-28; the later tasks do not hold it back).
const STORY_TASKS := 10

static func world_task(id: String) -> Dictionary:
	for t in WORLD_TASKS:
		if t.id == id:
			return t
	return {}

## The rank a wolf holds with n of Sable's tasks done.
static func world_rank(n: int) -> int:
	var r := 0
	for i in mini(n, WORLD_TASKS.size()):
		r = maxi(r, int(WORLD_TASKS[i].rank))
	return r

static func mission(id: String) -> Dictionary:
	for m in MISSIONS:
		if m.id == id:
			return m
	return {}

static func mission_index(id: String) -> int:
	for i in MISSIONS.size():
		if MISSIONS[i].id == id:
			return i
	return -1

## Map dictionary for a campaign mission.
static func map_for(m: Dictionary) -> Dictionary:
	return MAPS[m.map]

## Renown a win is worth: `first` = never won before.
static func reward_for(m: Dictionary, stars: int, first: bool) -> int:
	var base: int = int(m.reward) if first else floori(float(m.reward) / 3.0)
	return base + 10 * maxi(0, stars - 1)

# ---------- quick mission ----------

## Builds a whole quick mission from three choices. Same (type, role, seed) = same mission.
## Returns {"map": ..., "mission": ..., "rank": QUICK_RANK, "role": role}. The map is small
## (3072 x 2304) so a mission lasts about five minutes.
static func quick_setup(type_id: String, role: String, seed_v: int) -> Dictionary:
	if not MAP_TYPES.has(type_id):
		type_id = "hills"
	if not PLAY_ROLES.has(role):
		role = "leader"
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 7919 + 13
	var w := 3072.0
	var h := 2304.0
	var den := Vector2(w * r.randf_range(0.10, 0.17), h * r.randf_range(0.70, 0.86))
	var lm := Vector2(w * r.randf_range(0.42, 0.58), h * r.randf_range(0.30, 0.55))
	var taken: Array = [den, lm]
	var herds: Array = []
	var species: Array = ["deer", "elk", "horse", "deer"]
	if type_id == "highlands":
		species = ["elk", "bison", "deer", "horse"]
	elif type_id == "marsh":
		species = ["deer", "deer", "elk", "deer"]
	elif type_id == "tundra" or type_id == "ice":
		species = ["elk", "deer", "bison", "elk"]
	for i in 4:   # 3 herds until 2026-12-13
		var sp: String = species[i % species.size()]
		var at := _spot(r, w, h, taken, 650.0, Rect2(w * 0.40, h * 0.10, w * 0.55, h * 0.78))
		taken.append(at)
		herds.append({"at": at, "n": 4 if sp == "bison" else r.randi_range(5, 7), "sp": sp, "weak": 2})
	var mud: Array = []
	for i in int(MAP_TYPES[type_id].mud):
		var at2 := _spot(r, w, h, [den], 420.0, Rect2(w * 0.10, h * 0.08, w * 0.80, h * 0.84))
		mud.append(Rect2(at2 - Vector2(220, 160), Vector2(r.randf_range(320, 520), r.randf_range(240, 380))))
	var n_posts := 5 if role == "scout" else 4
	var posts: Array = []
	var ptaken: Array = [den]
	for i in n_posts:
		var pp := _spot(r, w, h, ptaken, 520.0, Rect2(w * 0.08, h * 0.08, w * 0.84, h * 0.84))
		ptaken.append(pp)
		posts.append(pp)
	var rivals: Array = []
	var n_riv := 0
	if role == "attacker":
		n_riv = 3
	elif role == "leader":
		n_riv = 2
	var rtaken: Array = [den, lm]
	var groups := 2 if n_riv > 0 else 0
	for i in groups:
		var rp := _spot(r, w, h, rtaken, 800.0, Rect2(w * 0.5, h * 0.08, w * 0.45, h * 0.84))
		rtaken.append(rp)
		rivals.append({"at": rp, "n": ceili(n_riv / 2.0) if i == 0 else floori(n_riv / 2.0), "boss": false})
	var map := {"name": "Quick Mission", "w": int(w), "h": int(h), "seed": seed_v, "type": type_id,
		"den": den, "landmark": lm, "herds": herds, "mud": mud, "posts": posts, "rivals": rivals, "raid": []}
	var objectives: Array = []
	var title := ""
	var brief := ""
	match role:
		"chaser":
			objectives = [{"t": "hunt", "n": 4}]
			title = "Run Them Down"
			brief = "You are the chaser. Wear the prey down and let the pack finish the job."
		"attacker":
			objectives = [{"t": "rivals", "n": n_riv}, {"t": "hunt", "n": 2}]
			title = "Hold the Line"
			brief = "You are the striker. Drive off the rival wolves, then take a meal for the pack."
		"scout":
			objectives = [{"t": "scout", "pct": 55}, {"t": "mark", "n": n_posts}]
			title = "Pathfinder"
			brief = "You are the scout. Map the land and mark its borders."
		_:
			objectives = [{"t": "hunt", "n": 3}, {"t": "mark", "n": 3}, {"t": "rivals", "n": n_riv}]
			title = "Lead the Pack"
			brief = "You are the leader. Feed the pack, mark the border, and drive off anyone who tests it."
	if MAP_TYPES[type_id].get("snowy", type_id == "tundra" or type_id == "ice"):
		map["weather"] = "snow"
	var mission := {"id": "quick", "map": "quick", "title": title, "brief": brief, "objectives": objectives,
		"par": 330, "reward": 0}
	return {"map": map, "mission": mission, "rank": QUICK_RANK, "role": role, "type": type_id, "seed": seed_v}

## A random point inside `area`, at least `gap` from every point in `avoid`.
static func _spot(r: RandomNumberGenerator, w: float, h: float, avoid: Array, gap: float, area: Rect2) -> Vector2:
	var best := area.get_center()
	var best_d := -1.0
	for _try in 30:
		var p := Vector2(r.randf_range(area.position.x, area.end.x), r.randf_range(area.position.y, area.end.y))
		p = Vector2(clampf(p.x, 160.0, w - 160.0), clampf(p.y, 160.0, h - 160.0))
		var nearest := 1e9
		for a in avoid:
			nearest = minf(nearest, p.distance_to(a))
		if nearest >= gap:
			return p
		if nearest > best_d:
			best_d = nearest
			best = p
	return best

## Who runs with the hero in a Quick Mission: the full pack minus the player's own role;
## a non-leader player gets Sable as the NPC leader calling the hunt.
static func quick_roster(role: String) -> Array:
	var out: Array = []
	for ro in ["chaser", "scout", "attacker", "guardian"]:
		if ro != role:
			out.append(ro)
	if role != "leader":
		out.append("leader")
	return out

## The pack role the hero plays at a rank (campaign): pup follows, scout searches, support flanks...
static func campaign_role(rank_i: int) -> String:
	return String(RANK_ROLES[clampi(rank_i, 0, RANK_ROLES.size() - 1)])

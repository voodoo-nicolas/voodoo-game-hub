extends RefCounted

## Road Rage: what a player can wear, and how to get it. Looks only: none of it changes how a kart drives.
## Four kinds: vehicle ("car"), racer, color (paint), trail. An item has either
##  - "price": coins, the game's own play money (0 = everybody has it), or
##  - "need": it cannot be bought (owner 2026-12-26: "completing cups, bonus levels, or attaining certain
##    achievements should unlock special items, visible, but not available in the store").
## A need: {"cup": id} = win that cup · {"rush": coins} = that many coins in one Coin Rush ·
## {"feat": key, "n": count} = a counter kept in the player's progress (FEATS names them).
## Subscribers take everything that has a price for nothing, for as long as they subscribe (each thing once, in the
## Shop: the Garage shows only what was taken); earned items stay earned, for all.

const Cars = preload("res://scripts/games/road_rage/road_rage_cars.gd")

const KINDS := ["car", "racer", "color", "trail"]
const KIND_NAMES := {"car": "Vehicle", "racer": "Racer", "color": "Color", "trail": "Trail"}

const RACERS := [
	{"id": "racer", "name": "Racer", "price": 0},
	{"id": "robot", "name": "Robot", "price": 400},
	{"id": "panda", "name": "Panda", "price": 700},
	{"id": "alien", "name": "Alien", "price": 1000},
	{"id": "pirate", "name": "Pirate", "price": 1400},
	{"id": "chef", "name": "Chef", "price": 1800},            # (2026-12-28, owner: 'Add more to the shop')
	{"id": "wizard", "name": "Sorcerer", "price": 2200},
	{"id": "cowboy", "name": "Rodeo Rider", "price": 2600},
	{"id": "diver", "name": "Deep-Sea Diver", "price": 3000},
	{"id": "knight", "name": "Knight", "need": {"cup": "longhaul"}},
	{"id": "astronaut", "name": "Astronaut", "need": {"cup": "champion"}},
	{"id": "ninja", "name": "Ninja", "need": {"feat": "cuts", "n": 6}},
	{"id": "skeleton", "name": "Skeleton", "need": {"cup": "fire"}},
	{"id": "king", "name": "King", "need": {"cup": "crown"}},
	{"id": "yeti", "name": "Yeti", "need": {"cup": "alpine"}},
	{"id": "champion", "name": "Champion", "need": {"cup": "marathon"}},
	{"id": "legend", "name": "Legend", "need": {"cup": "legend"}},
]

## The colors past the twelve paints are earned; "shine" gives them a polish the paints lack.
const COLORS := [
	{"id": "gold", "name": "Gold", "col": Color("e8a812"), "shine": true, "need": {"cup": "rookie"}},
	{"id": "chrome", "name": "Chrome", "col": Color("8c97a8"), "shine": true, "need": {"feat": "ko", "n": 3}},
	{"id": "toxic", "name": "Toxic Green", "col": Color("5cff2e"), "shine": true, "need": {"feat": "bests", "n": 5}},
	{"id": "ruby", "name": "Ruby", "col": Color("b3122f"), "shine": true, "need": {"cup": "voyager"}},
	{"id": "midnight", "name": "Midnight Blue", "col": Color("1b2a86"), "shine": true, "need": {"cup": "night"}},
	{"id": "glacier", "name": "Glacier", "col": Color("9fe3ff"), "shine": true, "need": {"cup": "alpine"}},
	{"id": "copper", "name": "Copper", "col": Color("b4572a"), "shine": true, "need": {"cup": "marathon"}},
	{"id": "royal", "name": "Royal Purple", "col": Color("6a1fd0"), "shine": true, "need": {"cup": "legend"}},
]

const TRAILS := [
	{"id": "none", "name": "No trail", "price": 0},
	{"id": "bubbles", "name": "Bubbles", "price": 500},
	{"id": "petals", "name": "Petals", "price": 800},
	{"id": "sparks", "name": "Sparks", "price": 1200},
	{"id": "hearts", "name": "Hearts", "price": 1500},
	{"id": "snow", "name": "Snowflakes", "price": 1800},
	{"id": "bolts", "name": "Lightning", "price": 2200},
	{"id": "notes", "name": "Music Notes", "price": 2600},
	{"id": "coins", "name": "Coin Trail", "need": {"rush": 90}},
	{"id": "fire", "name": "Flames", "need": {"feat": "ko", "n": 8}},
	{"id": "ice", "name": "Ice Crystals", "need": {"cup": "mirror"}},
	{"id": "stars", "name": "Stars", "need": {"feat": "ghost", "n": 3}},
	{"id": "rainbow", "name": "Rainbow", "need": {"feat": "cuts", "n": 12}},
	{"id": "leaves", "name": "Autumn Leaves", "need": {"cup": "alpine"}},
	{"id": "golddust", "name": "Gold Dust", "need": {"cup": "marathon"}},
	{"id": "aurora", "name": "Northern Lights", "need": {"cup": "legend"}},
]

## The counters behind {"feat": ...}, as the player reads them.
const FEATS := {
	"ko": "Win %d Knockout races",
	"cuts": "Find %d hidden shortcuts",
	"bests": "Set a best time on %d tracks",
	"ghost": "Beat your own ghost %d times",
}

static func list(kind: String) -> Array:
	match kind:
		"car": return Cars.CARS
		"racer": return RACERS
		"trail": return TRAILS
	var out: Array = []
	for i in Cars.PAINTS.size():
		out.append({"id": "p%d" % i, "name": "", "col": Cars.PAINTS[i], "price": 0})
	out.append_array(COLORS)
	return out

## What the Shop shows: everything but what everybody has from the start.
static func wares(kind: String) -> Array:
	return list(kind).filter(func(it): return it.has("need") or int(it.price) > 0)

static func item(kind: String, id: String) -> Dictionary:
	for it in list(kind):
		if str(it.id) == id:
			return it
	return list(kind)[0]

static func color(i: int) -> Color:
	var n := Cars.PAINTS.size()
	return Cars.PAINTS[i] if i >= 0 and i < n else (COLORS[i - n].col if i >= n and i < n + COLORS.size() else Cars.PAINTS[0])

static func shines(i: int) -> bool:
	return i >= Cars.PAINTS.size() and i < Cars.PAINTS.size() + COLORS.size()

## Has this player done what `need` asks? `p` = the game's prefs.
static func met(need: Dictionary, p: Dictionary) -> bool:
	if need.has("cup"):
		return int((p.get("cups", {}) as Dictionary).get(str(need.cup), 9)) == 1
	if need.has("rush"):
		return int(p.get("rush_best", 0)) >= int(need.rush)
	return count(str(need.feat), p) >= int(need.n)

static func count(feat: String, p: Dictionary) -> int:
	match feat:
		"cuts": return (p.get("found", {}) as Dictionary).size()
		"bests": return bests(p)
	return int((p.get("feats", {}) as Dictionary).get(feat, 0))

## On how many tracks there is a best time (of any shape of the laps: "frost" and "frost/2" are one track).
static func bests(p: Dictionary) -> int:
	var ids := {}
	for key in (p.get("best", {}) as Dictionary):
		ids[str(key).get_slice("/", 0)] = true
	return ids.size()

## Everything earned so far, as "kind:id".
static func earned(p: Dictionary) -> Array:
	var out: Array = []
	for kind in KINDS:
		for it in list(kind):
			if it.has("need") and met(it.need, p):
				out.append("%s:%s" % [kind, it.id])
	return out

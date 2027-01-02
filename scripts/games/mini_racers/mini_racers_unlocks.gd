extends RefCounted

## Mini Racers: what a player can wear, and how to get it. Looks only: none of it changes how a car drives.
## Four kinds: car, driver ("racer"), paint ("color"), trail. An item has either
##  - "price": coins, the game's own play money (0 = everybody has it), or
##  - "need": it cannot be bought: {"cup": id} = win that cup · {"rush": coins} = that many in one Coin Rush ·
##    {"feat": key, "n": count} = a counter kept in the player's progress (FEATS names them).
## Subscribers take everything that has a price for nothing, for as long as they subscribe; earned items stay, for all.

const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")

const KINDS := ["car", "racer", "color", "trail"]
const KIND_NAMES := {"car": "Car", "racer": "Driver", "color": "Paint", "trail": "Trail"}

## The paints past the twelve everybody has are earned; "shine" gives them a polish.
const COLORS := [
	{"id": "brass", "name": "Old Brass", "col": Color("b08d3c"), "shine": true, "need": {"cup": "attic"}},
	{"id": "copper", "name": "Copper Pan", "col": Color("c26a34"), "shine": true, "need": {"cup": "kitchen"}},
	{"id": "beetle", "name": "Beetle Green", "col": Color("1f7a4a"), "shine": true, "need": {"cup": "garden"}},
	{"id": "chrome", "name": "Bath Tap", "col": Color("9aa6b8"), "shine": true, "need": {"cup": "bath"}},
	{"id": "candy", "name": "Candy Red", "col": Color("d4143c"), "shine": true, "need": {"feat": "ko", "n": 3}},
	{"id": "lagoon", "name": "Pool Blue", "col": Color("1fa8c9"), "shine": true, "need": {"cup": "yard"}},
	{"id": "gold", "name": "Gold", "col": Color("e8a812"), "shine": true, "need": {"cup": "house"}},
]

const TRAILS := [
	{"id": "none", "name": "No trail", "price": 0},
	{"id": "bubbles", "name": "Bubbles", "price": 300},
	{"id": "petals", "name": "Petals", "price": 500},
	{"id": "hearts", "name": "Hearts", "price": 800},
	{"id": "notes", "name": "Music Notes", "price": 1200},
	{"id": "bolts", "name": "Lightning", "price": 1600},
	{"id": "coins", "name": "Coin Trail", "need": {"rush": 60}},
	{"id": "leaves", "name": "Autumn Leaves", "need": {"feat": "bests", "n": 6}},
	{"id": "stars", "name": "Stars", "need": {"feat": "ghost", "n": 3}},
	{"id": "rainbow", "name": "Rainbow", "need": {"cup": "play"}},
]

## The counters behind {"feat": ...}, as the player reads them.
const FEATS := {
	"ko": "Win %d Knockout races",
	"bests": "Set a best time on %d courses",
	"ghost": "Beat your own ghost %d times",
}

static func list(kind: String) -> Array:
	match kind:
		"car": return Cars.CARS
		"racer": return Cars.DRIVERS
		"trail": return TRAILS
	var out: Array = []
	for i in Cars.PAINTS.size():
		out.append({"id": "p%d" % i, "name": "", "col": Cars.PAINTS[i][0], "price": 0})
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
	return Cars.PAINTS[i][0] if i >= 0 and i < n else (COLORS[i - n].col if i >= n and i < n + COLORS.size() else Cars.PAINTS[0][0])

static func color_of(id: String) -> Color:
	return item("color", id).col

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
	if feat == "bests":
		return bests(p)
	return int((p.get("feats", {}) as Dictionary).get(feat, 0))

## On how many courses there is a best time.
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

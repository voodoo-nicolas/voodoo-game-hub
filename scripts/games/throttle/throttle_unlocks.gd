extends RefCounted

## Throttle: what a player can wear, and how to get it. Looks only: every bike rides the same.
## Four kinds: "bike", "rider", "color" and "trail" (what flies off the back wheel). An item has either
##  - "price": coins, the game's own play money (0 = everybody has it), or
##  - "need": it cannot be bought, only earned:
##    "golds6" / "medals10" = lap medals in Practice · "masters" = win the Throttle Masters · "tricks500" = land 500
##    tricks · "ko5" = win 5 Knockouts · "clean3" = win 3 races without a crash.
## Subscribers take everything that has a price for nothing, for as long as they subscribe (each thing once, in the
## Shop: the Garage shows only what was taken); earned things stay earned, for all.

const Bikes = preload("res://scripts/games/throttle/throttle_bikes.gd")

const KINDS := ["bike", "rider", "color", "trail"]
const KIND_NAMES := {"bike": "Bike", "rider": "Rider", "color": "Color", "trail": "Trail"}

const TRAILS := [
	{"id": "none", "name": "Just dirt", "price": 0},
	{"id": "sparks", "name": "Sparks", "price": 500},
	{"id": "bubbles", "name": "Bubbles", "price": 700},
	{"id": "petals", "name": "Petals", "price": 900},
	{"id": "ice", "name": "Ice Crystals", "need": "clean3"},
	{"id": "fire", "name": "Flames", "need": "ko5"},
]

const NEEDS := {
	"golds6": "Win a gold lap medal on 6 courses",
	"medals10": "Win a lap medal on 10 courses",
	"masters": "Win the Throttle Masters",
	"tricks500": "Land 500 tricks",
	"ko5": "Win 5 Knockout races",
	"clean3": "Win 3 races without a crash",
}
const GOALS := {"golds6": 6, "medals10": 10, "masters": 1, "tricks500": 500, "ko5": 5, "clean3": 3}

static func list(kind: String) -> Array:
	match kind:
		"bike": return Bikes.BIKES
		"rider": return Bikes.RIDERS
		"trail": return TRAILS
	return Bikes.PAINTS

## What the Shop shows: everything but what everybody has from the start.
static func wares(kind: String) -> Array:
	return list(kind).filter(func(it): return it.has("need") or int(it.price) > 0)

static func item(kind: String, id: String) -> Dictionary:
	for it in list(kind):
		if str(it.id) == id:
			return it
	return list(kind)[0]

static func index(kind: String, id: String) -> int:
	var all := list(kind)
	for i in all.size():
		if str(all[i].id) == id:
			return i
	return 0

static func color(id: String) -> Color:
	return item("color", id).col

static func shines(id: String) -> bool:
	return bool(item("color", id).get("shine", false))

## How far this player is with a need. `p` = the game's prefs.
static func count(need: String, p: Dictionary) -> int:
	var medals: Dictionary = p.get("medals", {})
	var feats: Dictionary = p.get("feats", {})
	match need:
		"golds6": return medals.values().filter(func(m): return int(m) == 1).size()
		"medals10": return medals.size()
		"masters": return 1 if int((p.get("cups", {}) as Dictionary).get("masters", 9)) == 1 else 0
		"tricks500": return int(feats.get("tricks", 0))
		"ko5": return int(feats.get("ko", 0))
		"clean3": return int(feats.get("clean", 0))
	return 0

static func met(need: String, p: Dictionary) -> bool:
	return count(need, p) >= int(GOALS.get(need, 1))

## Everything earned so far, as "kind:id".
static func earned(p: Dictionary) -> Array:
	var out: Array = []
	for kind in KINDS:
		for it in list(kind):
			if it.has("need") and met(str(it.need), p):
				out.append("%s:%s" % [kind, it.id])
	return out

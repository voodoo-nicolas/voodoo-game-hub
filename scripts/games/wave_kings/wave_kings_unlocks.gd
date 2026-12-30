extends RefCounted

## Wave Kings: what a player can drive and wear, and how to get it. The boats come in three hulls that handle
## differently (HULLS); one of each is everybody's from the start, the others only look different. Everything else is
## looks. Four kinds: "boat", "rider", "color" and "trail" (what flies up behind the boat). An item has either
##  - "price": coins, the game's own play money (0 = everybody has it), or
##  - "need": it cannot be bought, only earned:
##    "golds6" / "medals10" = lap medals in Practice · "masters" = win the Kings Cup · "tricks500" = land 500
##    tricks · "ko5" = win 5 Knockouts · "clean3" = win 3 races without a crash.
## Subscribers take everything that has a price for nothing, for as long as they subscribe (each thing once, in the
## Shop: the Garage shows only what was taken); earned things stay earned, for all.

const Boats = preload("res://scripts/games/wave_kings/wave_kings_boats.gd")

const KINDS := ["boat", "rider", "color", "trail"]
const KIND_NAMES := {"boat": "Boat", "rider": "Driver", "color": "Color", "trail": "Spray"}

const HULL_NAMES := {"speed": "Speedboat", "hydro": "Hydroplane", "jet": "Jet boat"}
const HULLS := {"speed": "Speedboat: steady in waves", "hydro": "Hydroplane: fastest, lifts off easily", "jet": "Jet boat: quick turns and starts"}

const TRAILS := [
	{"id": "none", "name": "Just water", "price": 0},
	{"id": "sparks", "name": "Sparks", "price": 500},
	{"id": "bubbles", "name": "Bubbles", "price": 700},
	{"id": "petals", "name": "Petals", "price": 900},
	{"id": "ice", "name": "Ice Crystals", "need": "clean3"},
	{"id": "fire", "name": "Flames", "need": "ko5"},
]

const NEEDS := {
	"golds6": "Win a gold lap medal on 6 courses",
	"medals10": "Win a lap medal on 10 courses",
	"masters": "Win the Kings Cup",
	"tricks500": "Land 500 tricks",
	"ko5": "Win 5 Knockout races",
	"clean3": "Win 3 races without a crash",
}
const GOALS := {"golds6": 6, "medals10": 10, "masters": 1, "tricks500": 500, "ko5": 5, "clean3": 3}

static func list(kind: String) -> Array:
	match kind:
		"boat": return Boats.BOATS
		"rider": return Boats.RIDERS
		"trail": return TRAILS
	return Boats.PAINTS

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
		"masters": return 1 if int((p.get("cups", {}) as Dictionary).get("kings", 9)) == 1 else 0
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

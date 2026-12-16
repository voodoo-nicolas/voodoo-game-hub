extends RefCounted

## Things a captain owns ashore and earns with the factions (plan step 7: "progress that lasts"):
##  - a BERTH of your own at a port: a warehouse there (STORE_CAP crates, any goods) and fuel and
##    repairs 20% cheaper (the two lines in runner2_engine.gd fuel_price / repair_unit);
##  - one berth is HOME: it has your quarters (a room off the port, runner2_levels.gd home()) that you
##    furnish piece by piece (FURNITURE); some pieces do something (see "does");
##  - a RANK with each faction from your rep with it (RANKS): from Associate you may wear its uniform
##    on foot, from Agent fly its paint on the ship. Looks only.
## All of it lives in the engine's flags, so the save file needs nothing new:
##   r2_berths [world...]   r2_home world   r2_store {world: {good: n}}   r2_furn [id...]
##   r2_rest_day day        r2_uniform faction / ""        r2_paint faction / ""
## Everything here is static and takes the engine as `e`.

const D = preload("res://scripts/games/runner2/runner2_data.gd")
const S = preload("res://scripts/games/runner2/runner2_spiral.gd")

const STORE_CAP := 20
const CHEST_CAP := 20          # the strongbox adds this much at home
const HOME_MOVE := 1000        # moving home to another berth of yours
const BERTH_DISCOUNT := 0.8    # fuel and repairs at a berth you own
const UNIFORM_AT := 250        # rep (25%)
const PAINT_AT := 500          # rep (50%)
const RANKS := [[250, "Associate"], [500, "Agent"], [750, "Officer"], [1000, "Champion"]]

## The quarters' furniture. "letter": its place on the room's plan (runner2_levels.gd HOME_MAP).
const FURNITURE := {
	"bed": {"name": "A real bed", "price": 1500, "letter": "u", "icon": "🛏",
		"note": "Sleep ashore: a day passes and every one of your crew likes you a little more."},
	"lamp": {"name": "Warm lamp", "price": 800, "letter": "l", "icon": "💡",
		"note": "Nothing but light the colour of a kitchen at home."},
	"shelves": {"name": "Trophy shelves", "price": 2000, "letter": "s", "icon": "🏆",
		"note": "Somewhere to put what you bring back: shards, bosses, endings."},
	"locker": {"name": "Gun locker", "price": 2000, "letter": "k", "icon": "🔫",
		"note": "Sleeping at home fills your grenade belt for free."},
	"desk": {"name": "Chart desk", "price": 2500, "letter": "d", "icon": "🗺",
		"note": "Read the lanes at home: the best trade you can reach from here, any time."},
	"tank": {"name": "Fish tank", "price": 3000, "letter": "f", "icon": "🐟",
		"note": "An alien fish of your own. It has opinions."},
	"rover": {"name": "A retired rover", "price": 3500, "letter": "v", "icon": "🤖",
		"note": "It mapped a moon once. Now it follows the lamp round the room."},
	"chest": {"name": "Strongbox", "price": 4000, "letter": "a", "icon": "🧰",
		"note": "Twenty more crates of room in your warehouse here."},
}
const FURNITURE_ORDER := ["bed", "lamp", "shelves", "locker", "desk", "tank", "rover", "chest"]

# ---------------------------------------------------------------- berths

static func berths(e) -> Array:
	return e.flags.get("r2_berths", [])

static func owns(e, w: String) -> bool:
	return w != "" and berths(e).has(w)

static func berth_price(e, w: String) -> int:
	return 3000 + 500 * int(e.law_at(w)) + (0 if e.sector_of(w) == "cradle_reach" else 2000)

static func home(e) -> String:
	return str(e.flags.get("r2_home", ""))

static func buy_berth(e, w: String) -> bool:
	if w == "" or owns(e, w) or not e.can_pay(berth_price(e, w), "any"):
		return false
	e.pay(berth_price(e, w), "any")
	var list: Array = berths(e).duplicate()
	list.append(w)
	e.flags["r2_berths"] = list
	if home(e) == "":
		e.flags["r2_home"] = w
	return true

## Move home (and the furniture with it) to another berth of yours.
static func set_home(e, w: String) -> bool:
	if not owns(e, w) or home(e) == w or not e.can_pay(HOME_MOVE, "any"):
		return false
	e.pay(HOME_MOVE, "any")
	e.flags["r2_home"] = w
	return true

# ---------------------------------------------------------------- the warehouse

static func store(e, w: String) -> Dictionary:
	return (e.flags.get("r2_store", {}) as Dictionary).get(w, {})

static func stored(e, w: String) -> int:
	var n := 0
	var st := store(e, w)
	for g in st:
		n += int(st[g])
	return n

static func store_cap(e, w: String) -> int:
	return STORE_CAP + (CHEST_CAP if w == home(e) and furniture(e).has("chest") else 0)

static func _set_store(e, w: String, good: String, n: int) -> void:
	var all: Dictionary = (e.flags.get("r2_store", {}) as Dictionary).duplicate(true)
	var st: Dictionary = all.get(w, {})
	if n > 0:
		st[good] = n
	else:
		st.erase(good)
	all[w] = st
	e.flags["r2_store"] = all

## From the ship into the warehouse. Returns how many went.
static func put(e, w: String, good: String, n: int) -> int:
	if not owns(e, w):
		return 0
	n = mini(n, mini(int(e.qty(good)), store_cap(e, w) - stored(e, w)))
	if n <= 0:
		return 0
	var took: int = e._take(good, n)
	_set_store(e, w, good, int(store(e, w).get(good, 0)) + took)
	return took

## From the warehouse into the ship.
static func take(e, w: String, good: String, n: int) -> int:
	if not owns(e, w):
		return 0
	n = mini(n, mini(int(store(e, w).get(good, 0)), int(e.space_for(good))))
	if n <= 0:
		return 0
	e._stow(good, n)
	_set_store(e, w, good, int(store(e, w).get(good, 0)) - n)
	return n

# ---------------------------------------------------------------- home

static func furniture(e) -> Array:
	return e.flags.get("r2_furn", [])

static func buy_furniture(e, id: String) -> bool:
	if home(e) == "" or not FURNITURE.has(id) or furniture(e).has(id) or not e.can_pay(int(FURNITURE[id].price), "any"):
		return false
	e.pay(int(FURNITURE[id].price), "any")
	var list: Array = furniture(e).duplicate()
	list.append(id)
	e.flags["r2_furn"] = list
	return true

static func can_rest(e) -> bool:
	return e.loc != "" and e.loc == home(e) and furniture(e).has("bed") and int(e.flags.get("r2_rest_day", -1)) != int(e.day)

## A night in your own bed. Returns what happened (English lines for UI.tr_s).
static func rest(e, grenade_max: int) -> Array:
	if not can_rest(e):
		return []
	e.pass_days(1)
	e.flags["r2_rest_day"] = int(e.day)
	var out := ["You sleep in a bed that does not hum. A day passes."]
	var glad := 0
	for c in e.crew:
		if int(c.get("loyalty", 50)) < 100:
			c["loyalty"] = int(c.get("loyalty", 50)) + 1
			glad += 1
	if glad > 0:
		out.append("The crew had a night ashore too. They are in a better mood.")
	if furniture(e).has("locker") and int(e.flags.get("r2_nades", 0)) < grenade_max:
		e.flags["r2_nades"] = grenade_max
		out.append("You fill your grenade belt from the locker.")
	return out

# ---------------------------------------------------------------- faction ranks

## 0 = no rank, 1..4 = RANKS.
static func rank(e, f: String) -> int:
	var n := 0
	for r in RANKS:
		if int(e.rep_of(f)) >= int(r[0]):
			n += 1
	return n

static func rank_name(e, f: String) -> String:
	var n := rank(e, f)
	return "" if n == 0 else str(RANKS[n - 1][1])

static func faction_color(f: String) -> Color:
	var race := str(S.FACTIONS.get(f, {}).get("race", "terran"))
	return Color(str(S.RACES.get(race, S.RACES.terran).get("color", "8fc9ff")))

## The colour the captain's clothes take (alpha 0 = their own).
static func uniform_color(e) -> Color:
	var f := str(e.flags.get("r2_uniform", ""))
	if f == "" or not S.FACTIONS.has(f) or int(e.rep_of(f)) < UNIFORM_AT:
		return Color(0, 0, 0, 0)
	return faction_color(f)

## The ship's paint as runner2_space.gd wants it ([hue turn, saturation, brightness, tint]: the
## faction's colour laid over the hull, alpha = how much), [] = none.
static func paint_look(e) -> Array:
	var f := str(e.flags.get("r2_paint", ""))
	if f == "" or not S.FACTIONS.has(f) or int(e.rep_of(f)) < PAINT_AT:
		return []
	return [0.0, 0.6, 1.0, Color(faction_color(f), 0.6)]

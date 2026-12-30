extends RefCounted

## Moon Lander RELOADED: what the player keeps: stars per mission, credits, landers, upgrades, paints, race times,
## the daily flight. One JSON file, mirrored to the account by the app's CloudSave when there is one (older
## apps: this device only). Credits are kept as earned - spent, so two devices never add money up.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Ships = preload("res://scripts/games/moon_lander/moon_lander_ships.gd")
const Rules = preload("res://scripts/games/moon_lander/moon_lander_reloaded.gd")
const PATH := "user://moon_lander_progress.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"      # APK-side: load() guarded
const AHEAD := 2                 # so many missions past the ones done are open: nobody gets stuck on one

var d := {}
var cloud = null
var changed := Callable()

static func fresh() -> Dictionary:
	return {"stars": {}, "earned": 0, "spent": 0, "ships": ["pioneer"], "ship": "pioneer", "up": {}, "paints": [0],
		"race": {}, "daily": "", "days": 0, "people": 0, "best_rescue": 0}

func _init() -> void:
	reload()

func reload() -> void:
	d = fresh()
	var v = SaveUtil.read(PATH)
	if v is Dictionary:
		for k in v:
			d[k] = v[k]

func link(owner: Node, on_changed: Callable) -> void:
	changed = on_changed
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("moon_lander", PATH, score, _on_cloud, merge)
		owner.add_child(cloud)

func _on_cloud() -> void:
	reload()
	if changed.is_valid():
		changed.call()

func save() -> void:
	SaveUtil.write(PATH, d)
	if cloud:
		cloud.saved()

static func score(v: Dictionary) -> int:
	var n := 0
	for k in (v.get("stars", {}) as Dictionary).values():
		n += int(k)
	return n * 100 + int(v.get("earned", 0)) + 50 * (v.get("ships", []) as Array).size()

## Two copies into one: the better of everything; the money of the copy that earned more.
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var hi := a if int(a.get("earned", 0)) >= int(b.get("earned", 0)) else b
	var lo := b if hi == a else a
	var out := fresh()
	for k in hi:
		out[k] = hi[k]
	for part in ["stars", "up"]:
		var m: Dictionary = (out[part] as Dictionary).duplicate()
		for k in (lo.get(part, {}) as Dictionary):
			m[k] = maxi(int(m.get(k, 0)), int(lo[part][k]))
		out[part] = m
	var r: Dictionary = (out.race as Dictionary).duplicate()
	for k in (lo.get("race", {}) as Dictionary):
		r[k] = minf(float(r.get(k, INF)), float(lo.race[k]))
	out.race = r
	for part in ["ships", "paints"]:
		var l: Array = (out[part] as Array).duplicate()
		for x in (lo.get(part, []) as Array):
			if part == "paints":
				x = int(x)
			if not l.has(x) and not l.has(float(x) if part == "paints" else x):
				l.append(x)
		out[part] = l
	for k in ["days", "people", "best_rescue"]:
		out[k] = maxi(int(out.get(k, 0)), int(lo.get(k, 0)))
	out.daily = maxs(str(out.get("daily", "")), str(lo.get("daily", "")))
	return out

static func maxs(a: String, b: String) -> String:
	return a if a >= b else b

# ---------- missions ----------

func stars(level: int) -> int:
	return int((d.stars as Dictionary).get(str(level), 0))

func done() -> int:
	return (d.stars as Dictionary).size()

func all_stars() -> int:
	var n := 0
	for v in (d.stars as Dictionary).values():
		n += int(v)
	return n

func world_stars(w: int) -> int:
	var n := 0
	for i in 8:
		n += stars(w * 8 + i + 1)
	return n

## Open: everything up to two past the furthest unbroken run (or past what is done).
func is_open(level: int) -> bool:
	return level <= maxi(done(), 0) + AHEAD or stars(level) > 0

## The first mission not done yet (after the last one: the first without three stars).
func next_mission() -> int:
	for i in range(1, Rules.LEVELS + 1):
		if stars(i) == 0:
			return i
	for i in range(1, Rules.LEVELS + 1):
		if stars(i) < 3:
			return i
	return Rules.LEVELS

func open_worlds() -> int:
	return clampi(int(ceil(float(done() + AHEAD) / 8.0)), 1, 8)

## Which abilities the player has: they come with the first missions.
func abilities() -> Array:
	return Rules.UNLOCKS.keys().filter(_has_ability)

func _has_ability(k: String) -> bool:
	return done() >= int(Rules.UNLOCKS[k])

# ---------- money and the hangar ----------

func credits() -> int:
	return maxi(0, int(d.earned) - int(d.spent))

func earn(n: int) -> void:
	d.earned = int(d.earned) + n

func pay(n: int) -> bool:
	if credits() < n:
		return false
	d.spent = int(d.spent) + n
	return true

func owns_ship(id: String) -> bool:
	return id == "pioneer" or (d.ships as Array).has(id)

func rank(up: String) -> int:
	return int((d.up as Dictionary).get(up, 0))

func ranks() -> Dictionary:
	return (d.up as Dictionary).duplicate()

func ship() -> String:
	return str(d.ship) if Ships.SHIPS.has(str(d.ship)) and owns_ship(str(d.ship)) else "pioneer"

func owns_paint(i: int) -> bool:
	return i == 0 or (d.paints as Array).has(i) or (d.paints as Array).has(float(i))

## Gear: a quarter off for subscribers.
static func gear_price(full: int, sub: bool) -> int:
	return int(ceil(full * 0.75 / 5.0)) * 5 if sub else full

# ---------- races and the daily ----------

func race_best(w: int) -> float:
	return float((d.race as Dictionary).get(str(w), 0.0))

## 3 gold, 2 silver, 1 bronze, 0 none.
static func medal(w: int, t: float) -> int:
	if t <= 0.0:
		return 0
	var p := float(Rules.RACE_PAR[w])
	return 3 if t <= p else (2 if t <= p * 1.2 else (1 if t <= p * 1.5 else 0))

static func today() -> String:
	return Time.get_date_string_from_system()

static func day_number() -> int:
	return int(Time.get_unix_time_from_datetime_string(today() + "T00:00:00") / 86400.0)

func daily_done() -> bool:
	return str(d.daily) == today()

extends RefCounted

## Stonewater's den bed and sleep (2026-12-17, owner: "do the sleeping inside a den. They collect furs or vegetation
## to make the bedding... sleep outside, or in the den for a small bonus, or on the most basic bed for a medium bonus,
## an average bed for a bigger bonus, the best bed for the biggest bonus"; "the player goes collecting stuff from their
## kills and exploring, to make the bed better"; "food should be plentiful in the den, water as well").
## Pure data, headless-testable; the engine owns one on the big land (it has den hollows) and steps it.
## - Bedding: bundles of dry grass (open meadows), moss (deep forest), pine boughs (forest edges), down (nests by the
##   lookouts and landmarks) lie about the land; fur is pulled from your kills and from the old carcasses. A Bite
##   with nothing to bite picks one up (one in the mouth at a time, like the den's things); carried into the den it
##   goes into the bed. Bundles lying out grow back at dawn.
## - Beds: Grass bed (basic), Moss bed (average), Fur bed (best) by what the den holds (BEDS).
## - Sleep (`sleep_tier`, `sleep`): out in the open, in any den or cave, or on the home den's bed. Sleep passes the
##   night (or a short nap by day) and leaves the wolf Rested for a while: energy back faster, sprints cheaper,
##   hunger and thirst slower. The better the place, the more and the longer (SLEEP).
## - The home den keeps meat and a pool: inside it hunger and thirst fill quickly.

const KINDS := ["grass", "moss", "boughs", "fur", "down"]
const NAMES := {"grass": "Dry grass", "moss": "Moss", "boughs": "Pine boughs", "fur": "Fur", "down": "Soft down"}
## What each bed needs in the den (each is the one before plus more).
const BEDS := [
	{"name": "Grass bed", "need": {"grass": 3}},
	{"name": "Moss bed", "need": {"grass": 3, "moss": 3, "boughs": 2}},
	{"name": "Fur bed", "need": {"grass": 3, "moss": 3, "boughs": 2, "fur": 4, "down": 2}},
]
## Sleep: 0 outside, 1 in a den or cave, 2 grass bed, 3 moss bed, 4 fur bed.
## hp = share of full health on waking (outside: this much more), k = the Rested bonus, secs = how long it lasts.
const SLEEP := [
	{"name": "Out in the open", "hp": 0.35, "k": 0.0, "secs": 0.0},
	{"name": "In a den", "hp": 1.0, "k": 0.1, "secs": 180.0},
	{"name": "On a Grass bed", "hp": 1.0, "k": 0.2, "secs": 300.0},
	{"name": "On a Moss bed", "hp": 1.0, "k": 0.3, "secs": 420.0},
	{"name": "On a Fur bed", "hp": 1.0, "k": 0.45, "secs": 600.0},
]
const PATCHES := {"grass": 70, "moss": 60, "boughs": 55, "down": 16}
const PICK_R := 150.0
const DEN_R := 300.0              # inside the home den's walls
const NAP := 0.1                  # a nap by day passes this share of a day
const DEN_FOOD := 6.0             # hunger per second, standing in the home den
const DEN_WATER := 9.0            # thirst per second

var e                             # the engine
var patches: Array = []           # {kind, p, taken}
var tufts: Array = []             # fur left at kills: {p, t (seconds left)}
var carcass_fur := {}             # carcass index -> true: pulled today
var store := {}                   # kind -> bundles in the den
var carrying := ""
var rested_k: float = 0.0
var rested_t: float = 0.0
var slept: int = 0                # nights slept (any place)
var best_sleep: int = -1          # the best SLEEP tier ever slept in

func setup(engine) -> void:
	e = engine
	for k in KINDS:
		store[k] = 0
	patches.clear()
	var r := RandomNumberGenerator.new()
	r.seed = int(e.seed_used) * 17 + 3
	var t = e.terrain
	for kind in PATCHES:
		var n: int = PATCHES[kind]
		var tries := 0
		while n > 0 and tries < 6000:
			tries += 1
			var p: Vector2
			if kind == "down":
				# by the high places: a nest under a lookout, a landmark, a peak
				var hi: Array = e.places.filter(func(pl): return str(pl.kind) in ["lookout", "landmark", "peak", "trailhead"])
				if hi.is_empty():
					break
				var pl: Dictionary = hi[r.randi() % hi.size()]
				p = (pl.p as Vector2) + Vector2.from_angle(r.randf() * TAU) * r.randf_range(250.0, 700.0)
			else:
				p = Vector2(r.randf_range(400.0, e.W - 400.0), r.randf_range(400.0, e.H - 400.0))
			if p.distance_to(e.den) < 1200.0 or t.water_at(p) > 0.02 or t.sheer_at(p) > 0.05:
				continue
			var fo: float = t.forest_at(p)
			var sn: float = t.snow_at(p)
			var ok := false
			match kind:
				"grass": ok = fo < 0.15 and sn < 0.25
				"moss": ok = fo > 0.55 and sn < 0.3
				"boughs": ok = fo > 0.25 and fo < 0.7
				"down": ok = true
			if not ok:
				continue
			patches.append({"kind": kind, "p": p, "taken": false})
			n -= 1

## The bed the den holds now: -1 none, 0 grass, 1 moss, 2 fur.
func bed() -> int:
	var b := -1
	for i in BEDS.size():
		var ok := true
		for k in BEDS[i].need:
			if int(store.get(k, 0)) < int(BEDS[i].need[k]):
				ok = false
		if ok:
			b = i
	return b

## What the next bed still needs: {kind: missing}, {} when the best is made.
func next_need() -> Dictionary:
	var nb: int = bed() + 1
	if nb >= BEDS.size():
		return {}
	var out := {}
	for k in BEDS[nb].need:
		var miss: int = int(BEDS[nb].need[k]) - int(store.get(k, 0))
		if miss > 0:
			out[k] = miss
	return out

func in_home_den(p: Vector2) -> bool:
	return p.distance_to(e.den) < DEN_R and not e.hollow_at(p).is_empty()

## Where the wolf would sleep now: 0 outside, 1 a den / cave, 2+ the bed in the home den.
func sleep_tier(p: Vector2) -> int:
	if in_home_den(p):
		return 2 + bed() if bed() >= 0 else 1
	if not e.hollow_at(p).is_empty() or e.in_cave != "":
		return 1
	return 0

## "" when the wolf may lie down now, else why not.
func why_not_sleep() -> String:
	var h: Dictionary = e.hero
	if float(h.down_t) > 0.0 or e.hold_id != -1:
		return "busy"
	if (h.v as Vector2).length() > 60.0:
		return "moving"
	if e.wild != null:
		for b in e.wild.bears:
			if str(b.mode) in ["warn", "charge"] and (b.p as Vector2).distance_to(h.p) < 2000.0:
				return "danger"
		for dg in e.wild.dogs:
			if str(dg.mode) == "chase":
				return "danger"
		for pp in e.wild.people:
			if float(pp.get("aim_t", 0.0)) > 0.0:
				return "danger"
	if not e.is_night() and float(h.stam) > float(h.max_stam) * 0.6 and float(h.hp) > float(h.max_hp) * 0.7:
		return "awake"
	return ""

## Lie down: the night passes (by day, a nap). Returns {tier, name, k, secs, night} or {} if not now.
func sleep(ev: Array) -> Dictionary:
	if why_not_sleep() != "":
		return {}
	var tier: int = sleep_tier(e.hero.p)
	var s: Dictionary = SLEEP[tier]
	var night: bool = e.is_night()
	var pass_k: float = fposmod(e.NIGHT_TO + 0.01 - e.clock, 1.0) if night else NAP
	# Hunger and thirst go down while asleep (less on a good bed).
	var burn: float = (22.0 if night else 6.0) * (1.0 - 0.1 * tier)
	e.hunger = maxf(5.0, e.hunger - burn)
	e.thirst = maxf(5.0, e.thirst - burn)
	e._day(pass_k * e.DAY_LEN, ev)
	var h: Dictionary = e.hero
	h.stam = h.max_stam
	h.hp = minf(float(h.max_hp), float(h.hp) + float(h.max_hp) * float(s.hp)) if tier == 0 else float(h.max_hp)
	if float(s.k) >= rested_k or rested_t <= 0.0:
		rested_k = s.k
		rested_t = s.secs
	slept += 1
	best_sleep = maxi(best_sleep, tier)
	var out := {"tier": tier, "name": str(s.name), "k": float(s.k), "secs": float(s.secs), "night": night}
	ev.append(["slept", out])
	return out

## The Rested bonus now (0 when it has worn off).
func rest_k() -> float:
	return rested_k if rested_t > 0.0 else 0.0

func step(delta: float, ev: Array) -> void:
	rested_t = maxf(0.0, rested_t - delta)
	for i in range(tufts.size() - 1, -1, -1):
		tufts[i].t = float(tufts[i].t) - delta
		if float(tufts[i].t) <= 0.0:
			tufts.remove_at(i)
	var h: Dictionary = e.hero
	if float(h.down_t) > 0.0:
		return
	if carrying != "" and in_home_den(h.p):
		var before: int = bed()
		store[carrying] = int(store.get(carrying, 0)) + 1
		ev.append(["bed_drop", carrying, int(store[carrying])])
		carrying = ""
		e.xp += 5
		if bed() > before:
			ev.append(["bed_up", bed(), str(BEDS[bed()].name)])
	# The den's meat and pool.
	if in_home_den(h.p) and (h.v as Vector2).length() < 120.0:
		var was_hungry: bool = e.hunger < 99.0 or e.thirst < 99.0
		# The den's meat is the pack's store once the wolf hunts for it (life layer, 2026-12-22).
		e.hunger = minf(100.0, e.hunger + (e.life.den_meal(DEN_FOOD * delta) if e.get("life") != null else DEN_FOOD * delta))
		e.thirst = minf(100.0, e.thirst + DEN_WATER * delta)
		if was_hungry and e.hunger >= 99.0 and e.thirst >= 99.0:
			ev.append(["den_fed"])

## A kill leaves fur to pull for a while.
func on_kill(p: Vector2) -> void:
	tufts.append({"p": p, "t": 240.0})
	if tufts.size() > 12:
		tufts.remove_at(0)

## A Bite with nothing to bite: pick up a bundle if one is in reach. True if it did.
func bite(ev: Array) -> bool:
	if carrying != "" or (e.wild != null and e.wild.carrying != ""):
		return false
	var hp: Vector2 = e.hero.p
	for i in tufts.size():
		if (tufts[i].p as Vector2).distance_to(hp) < e.CARCASS_REACH:
			tufts.remove_at(i)
			return _take("fur", ev)
	for ci in e.carcasses.size():
		if not carcass_fur.has(ci) and (e.carcasses[ci].p as Vector2).distance_to(hp) < e.CARCASS_REACH:
			carcass_fur[ci] = true
			return _take("fur", ev)
	var best := -1
	var bd := PICK_R
	for i in patches.size():
		if bool(patches[i].taken):
			continue
		var d: float = (patches[i].p as Vector2).distance_to(hp)
		if d < bd:
			bd = d
			best = i
	if best == -1:
		return false
	patches[best].taken = true
	return _take(str(patches[best].kind), ev)

func _take(kind: String, ev: Array) -> bool:
	carrying = kind
	ev.append(["bed_pick", kind, str(NAMES[kind])])
	return true

## Dawn: the bundles grow back, the old carcasses have fur again.
func dawn() -> void:
	for pt in patches:
		pt.taken = false
	carcass_fur.clear()

func to_dict() -> Dictionary:
	var taken: Array = []
	for i in patches.size():
		if bool(patches[i].taken):
			taken.append(i)
	return {"store": store.duplicate(), "carrying": carrying, "taken": taken, "rk": rested_k, "rt": rested_t,
		"slept": slept, "best": best_sleep}

func from_dict(d: Dictionary) -> void:
	var st: Dictionary = d.get("store", {}) if d.get("store", {}) is Dictionary else {}
	for k in KINDS:
		store[k] = int(st.get(k, 0))
	carrying = str(d.get("carrying", ""))
	if not carrying in KINDS:
		carrying = ""
	for i in d.get("taken", []):
		if int(i) >= 0 and int(i) < patches.size():
			patches[int(i)].taken = true
	rested_k = float(d.get("rk", 0.0))
	rested_t = float(d.get("rt", 0.0))
	slept = int(d.get("slept", 0))
	best_sleep = int(d.get("best", -1))

extends RefCounted

## Stonewater's life layer (2026-12-22, owner: "an actual wolf-life simulation wrapped in an open-world adventure";
## "deer populations move between grazing and watering locations... predators compete for territory"; "establishing
## and improving a den, building a pack, recruiting wolves, raising pups, establishing territory, defending territory").
##
## Until now the open world was a fixed list: every animal hunted came back at dawn, the pack was five wolves handed
## out by rank, a border mark was a tick that stayed for ever. This file is the state that makes the land answer to
## what the wolf does. Engine side, no nodes, the open world only (`engine.life`); saved under "life".
##
## - HERDS are populations. A herd walks from its grazing ground to water at dawn and dusk and into the trees in a
##   storm. At dawn it grows by its own numbers (few animals = few young; none = the ground stays empty for days,
##   then newcomers wander in). Rival packs and bears take prey too and leave a kill the wolf can scavenge.
## - WOLVES are individuals: name, age in days, bond. Lone wolves follow the herds; one that learns to trust you
##   (howl to it, stay calm near it, let it feed at your kill) joins the pack. A litter is born in the home den,
##   the pups eat from the den's meat store (the wolf carries meat home in its belly after a kill), grow up in
##   days and join the hunt; a full pack sends its grown young off to find land of their own.
## - TERRITORY fades: a border mark goes stale in days and must be walked again. A land whose marks are fresh and
##   whose rival pack was driven off stays yours; a land let go is taken back, and a bold rival pack raids the den
##   at night for the meat store.
## - THE PACK'S YEAR: four long goals after Sable's last task; all four make the wolf an Elder.

const Data = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")

const VERSION := 2
# const LANDS := ["valley", "west", "north", "east", "south"]
const LANDS := ["valley", "west", "north", "east", "south", "shore"]   # the Saltwind Shore, 2026-12-28

# ---- herds ----
const TICK := 1.0                  # seconds between herd decisions
const DRINK_HOURS := [[0.0, 0.09], [0.52, 0.63]]   # of the day clock: after sunrise, before dusk
const HERD_WALK := 46.0            # px a second, the herd's own pace between grounds
const WATER_REACH := 4200.0        # a herd drinks at water no further than this from its ground
const COVER_REACH := 3000.0
const GRAZE_R := 650.0             # grazing patches lie this far round the herd's ground
const GROW_BIG := 0.5              # young per animal and dawn, at low numbers (logistic)
const GROW_SMALL := 0.9
const RETURN_DAYS := 3             # an emptied ground stays empty this many dawns
const RIVAL_HUNT := 0.55           # chance a rival pack takes one animal of its land at dawn
const BEAR_HUNT := 0.25
const DYN_KILLS := 8               # slots for kills that come and go (the wolf's own, a rival pack's, a bear's)
const KILL_MEAT := 40.0
const KILL_DAYS := 2               # a kill is picked clean after this many dawns

# ---- the pack ----
const PACK_MAX := 8                # wolves running with the hero
const ADULT_DAYS := 8              # a pup hunts with the pack from this age
const LITTER_WAIT := 2             # dawns from the den being ready to the litter
const LITTER_EVERY := 12           # dawns between litters
const PUP_MEAL := 1.0              # of the meat store per pup and dawn
const PUP_LOST_AT := 3             # hungry dawns in a row before a pup is lost
const PACK_BRINGS := 0.6           # meals a grown packmate brings home per dawn when prey is plentiful
const LARDER_MAX := 14.0
const BELLY_MAX := 3.0
const NAMES := ["Ember", "Flint", "Willow", "Thorn", "Moss", "Rowan", "Sleet", "Bracken", "Hazel", "Storm",
	"Fern", "Ridge", "Cinder", "Birch", "Lark", "Tarn", "Aspen", "Onyx", "Vale", "Wren", "Sorrel", "Pike",
	"Frost", "Juno", "Alder", "Briar"]
const JOIN_ROLES := ["chaser", "attacker", "scout", "guardian"]
const STORY := {"leader": 0, "chaser": 1, "scout": 2, "attacker": 3, "guardian": 4}   # role -> wolf id
const STORY_AGE := {"leader": 96, "chaser": 30, "scout": 34, "attacker": 40, "guardian": 52}   # days old on day 1

# ---- lone wolves ----
const LONE_MAX := 2
const LONE_CHANCE := 0.4           # per dawn while there is room
const LONE_DAYS := 5               # it moves on after this many dawns
const LONE_SEE := 1100.0
const LONE_HOWL := 1600.0

# ---- territory ----
const FRESH_DAYS := 5.0            # a mark is stale after this many dawns
const REMARK_UNDER := 0.8
const HOLD_KEEP := 0.5             # a land with this much of its marks fresh is held
const HOLD_LOSE := 0.3
const RAID_SECS := 75.0            # raiders left alone at the den this long take what they came for
const PACK_NAMES := {"west": "Westwood Pack", "east": "Greymanes", "north": "Frostfang Pack", "south": "Millbrook Strays", "valley": "Blackfur Pack", "shore": "Saltfang Pack"}

var e                              # the engine
var story_n: int = 0               # Sable's tasks done (the game sets it)

var herds := {}                    # g -> {sp, slots, range, home, water, cover, has_water, has_cover, state, gone, fixed, land, goal_key, goal}
var _tick: float = 0.0
var kills: Array = []              # indices into engine.carcasses of the come-and-go kills
var _kill_i: int = 0

var wolves: Array = []             # {id, name, sex, born, role, bond, st ("pack" / "pup" / "gone"), from ("story" / "lone" / "born")}
var _next_wolf: int = 10
var _name_i: int = 0
var larder: float = 0.0            # the den's meat store, in meals
var belly: float = 0.0             # meat the hero carries home
var litter_day: int = -1           # the dawn the next litter is due (-1 = none on the way)
var hungry: int = 0                # dawns in a row the pups went without
var mate: int = -1
var raised: int = 0                # pups grown into wolves
var joined: int = 0                # lone wolves that joined
var left_home: int = 0             # grown wolves that went to find their own land
var pups_lost: int = 0
## The pups as bodies round the den (the 3D world draws them): {wid, p, v, face, alive, k (size 0..1), wander}.
## By day they tumble about the den's mouth and run to meet the hero coming home; at night they lie inside.
var pup_bodies: Array = []

var lones: Array = []              # {name, sex, role, trust, day, rid, feed_t, feed_p, howl_cd, calm, spook_cd, said}

var fresh := PackedFloat32Array()  # per post, 0..1
var _was_marked := PackedByteArray()
var packs: Array = []              # {name, at, land, n, boss, out, bold}
var raid := {}                     # {pack, t, n0, stolen, warned} while one is on or coming tonight
var raids_won: int = 0
var raids_lost: int = 0
var lands_best: int = 0
var elder := false

func setup(engine, map_d: Dictionary) -> void:
	e = engine
	herds.clear()
	_sea_spots.clear()
	for i in e.herd.size():
		var a: Dictionary = e.herd[i]
		var g: int = int(a.g)
		if not herds.has(g):
			var sp: Dictionary = Data.SPECIES[a.sp]
			var home: Vector2 = a.home
			herds[g] = {"sp": str(a.sp), "slots": [], "range": home, "home": home, "water": home, "cover": home,
				"has_water": false, "has_cover": false, "state": "graze", "gone": 0,
				"fixed": bool(sp.get("farm", false)) or bool(sp.get("small", false)) or e.routes.has(g),
				"land": land_of(home), "goal_key": -1, "goal": home}
		(herds[g].slots as Array).append(i)
	for g in herds:
		var h: Dictionary = herds[g]
		if bool(h.fixed):
			continue
		var w: Vector2 = _seek(h.range, WATER_REACH, true)
		h.has_water = w.x >= 0.0
		if bool(h.has_water):
			h.water = w
		var c: Vector2 = _seek(h.range, COVER_REACH, false)
		h.has_cover = c.x >= 0.0
		if bool(h.has_cover):
			h.cover = c
	# The come-and-go kills: slots at the end of the engine's list (the old kills keep their places).
	kills.clear()
	for k in DYN_KILLS:
		kills.append(e.carcasses.size())
		e.carcasses.append({"p": e.den, "sp": "deer", "meat": 0.0, "dyn": true, "day": 0, "by": ""})
	_kill_i = 0
	# The wolves that run with the hero now are the first individuals.
	wolves.clear()
	for w in e.pack:
		_story_wolf(w)
	larder = 4.0
	belly = 0.0
	litter_day = -1
	hungry = 0
	mate = -1
	lones.clear()
	fresh.resize(e.posts.size())
	fresh.fill(0.0)
	_was_marked.resize(e.posts.size())
	_was_marked.fill(0)
	packs.clear()
	var taken := {}
	for rg in map_d.get("rivals", []):
		var land: String = land_of(rg.at)
		var nm: String = str(PACK_NAMES.get(land, "Rival Pack"))
		if bool(rg.get("boss", false)):
			# The boss belongs to the pack of its land: one pack, two homes.
			var joined_boss := false
			for pk in packs:
				if str(pk.land) == land:
					(pk.homes as Array).append(rg.at)
					pk.n = int(pk.n) + int(rg.n)
					pk.boss = true
					joined_boss = true
					break
			if joined_boss:
				continue
		if taken.has(nm):
			nm = ["Ashclaw Pack", "Blackfur Pack", "Stonejaw Pack", "Redpelt Pack"][packs.size() % 4]
		taken[nm] = true
		packs.append({"name": nm, "at": rg.at, "homes": [rg.at], "land": land, "n": int(rg.n),
			"boss": bool(rg.get("boss", false)), "out": false, "bold": 0})
	raid = {}

func _story_wolf(w: Dictionary) -> void:
	var ro: String = str(w.role)
	if w.has("wid"):
		return
	var id: int = int(STORY.get(ro, _next_wolf))
	if not STORY.has(ro):
		_next_wolf += 1
	w["wid"] = id
	w["story"] = true
	if wolf(id).is_empty():
		wolves.append({"id": id, "name": str(w.name), "sex": "f" if ro in ["leader", "scout", "attacker"] else "m",
			"born": e.day_n - int(STORY_AGE.get(ro, 30)), "role": ro, "bond": 50.0, "st": "pack", "from": "story"})

func wolf(id: int) -> Dictionary:
	for w in wolves:
		if int(w.id) == id:
			return w
	return {}

func land_of(p: Vector2) -> String:
	var id: String = str(e.region_at(p))
	return id if id != "" else "valley"

func land_name(land: String) -> String:
	var rg: Dictionary = e.region(land)
	return str(rg.name) if not rg.is_empty() else "Stonewater Valley"

func land_open(land: String) -> bool:
	var rg: Dictionary = e.region(land)
	return rg.is_empty() or bool(rg.open)

## The nearest water's edge (or thick forest) within reach of p, or (-1, -1). Rings of samples, nearest first.
func _seek(p: Vector2, reach: float, water: bool) -> Vector2:
	var t = e.terrain
	if t == null:
		return Vector2(-1, -1)
	var step := 300.0
	var r := step
	while r <= reach:
		var n: int = maxi(8, int(TAU * r / 420.0))
		for i in n:
			var q: Vector2 = p + Vector2.RIGHT.rotated(TAU * float(i) / float(n)) * r
			if q.x < 200.0 or q.y < 200.0 or q.x > e.W - 200.0 or q.y > e.H - 200.0:
				continue
			if land_of(q) != land_of(p) and not land_open(land_of(q)):
				continue
			if water:
				if float(t.water_at(q)) >= 0.06:
					# stand on the bank, a little back toward the herd's ground
					return t.dry_spot(q + (p - q).normalized() * 160.0)
			elif float(t.forest_at(q)) > 0.6 and float(t.water_at(q)) < 0.02:
				return q
		r += step
	return Vector2(-1, -1)

# ---------- every step ----------

func step(delta: float, ev: Array) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick += TICK
		_herds_tick(TICK)
		_marks_tick(ev)
		_goals_tick(ev)
	_den_step(delta, ev)
	_pups_step(delta)
	_raid_step(delta, ev)
	for L in lones:
		L.howl_cd = maxf(0.0, float(L.howl_cd) - delta)
		L.spook_cd = maxf(0.0, float(L.spook_cd) - delta)

func drink_time() -> bool:
	for w in DRINK_HOURS:
		if e.clock >= float(w[0]) and e.clock < float(w[1]):
			return true
	return false

func storm() -> bool:
	return str(e.weather) == "blizzard" or (e.wild != null and str(e.wild.wx) == "storm")

## Is herd g one that walks between its grounds (the engine lets its animals walk on together then).
func moving(g: int) -> bool:
	return herds.has(g) and not bool(herds[g].fixed) and str(herds[g].state) != "graze"

## Where a seal herd swims: out from its beach to where the sea is deep at any tide, and a little further.
var _sea_spots := {}
func _sea_spot(g: int, from: Vector2) -> Vector2:
	if _sea_spots.has(g):
		return _sea_spots[g]
	var q := from
	var t = e.terrain
	for i in 14:
		var dir: Vector2 = t.seaward(q)
		q = e._clamp(q + dir * 220.0)
		if float(t.water0_at(q)) > 0.85:
			q = e._clamp(q + dir * 260.0)
			break
	_sea_spots[g] = q
	return q

func _herds_tick(dt: float) -> void:
	var st_all := "graze"
	if storm():
		st_all = "cover"
	elif drink_time():
		st_all = "drink"
	var part: int = e.day_n * 4 + int(e.clock * 4.0)
	for g in herds:
		var h: Dictionary = herds[g]
		if bool(h.fixed):
			continue
		var st := st_all
		if st == "cover" and not bool(h.has_cover):
			st = "graze"
		if st == "drink" and not bool(h.has_water):
			st = "graze"
		# Seals keep the tide's hours, not the herds' (2026-12-29): in the sea at high water, out on the sand at low.
		var seals: bool = bool((Data.SPECIES[h.sp] as Dictionary).get("sea", false)) and e.terrain != null and bool(e.terrain.get("tide_on"))
		if seals:
			st = "swim" if float(e.tide) > 0.1 else "graze"
		h.state = st
		var goal: Vector2 = h.range
		if st == "swim":
			goal = _sea_spot(int(g), h.range)
		elif st == "drink":
			goal = h.water
		elif st == "cover":
			goal = h.cover
		else:
			if int(h.goal_key) != part:
				h.goal_key = part
				var k: int = int(g) * 7919 + part * 31
				var q: Vector2 = (h.range as Vector2) + Vector2.RIGHT.rotated(fmod(float(k) * 2.399, TAU)) * GRAZE_R
				h.goal = e.terrain.dry_spot(e._clamp(q)) if e.terrain != null else q
			goal = h.goal
		# if not e.is_night() or st == "cover":
		if not e.is_night() or st == "cover" or seals:
			h.home = (h.home as Vector2).move_toward(goal, HERD_WALK * dt * (2.0 if seals else 1.0))
	for a in e.herd:
		var g2: int = int(a.g)
		if herds.has(g2) and not bool(herds[g2].fixed):
			a.home = herds[g2].home

func herd_alive(g: int) -> int:
	var n := 0
	for i in herds[g].slots:
		if bool(e.herd[i].alive):
			n += 1
	return n

## How the big game of a land is doing, 0..1 (living animals over the room there is).
func abundance(land: String) -> float:
	var have := 0
	var room := 0
	for g in herds:
		var h: Dictionary = herds[g]
		if str(h.land) != land or bool(Data.SPECIES[h.sp].get("small", false)) or bool(Data.SPECIES[h.sp].get("farm", false)):
			continue
		room += (h.slots as Array).size()
		have += herd_alive(g)
	return float(have) / float(room) if room > 0 else 0.0

## A word for it, for the map: "" where a land has no big game.
func abundance_word(land: String) -> String:
	var room := false
	for g in herds:
		if str(herds[g].land) == land and not bool(Data.SPECIES[herds[g].sp].get("small", false)) and not bool(Data.SPECIES[herds[g].sp].get("farm", false)):
			room = true
	if not room:
		return ""
	var a: float = abundance(land)
	return "Herds thriving" if a > 0.75 else ("Herds steady" if a > 0.45 else ("Herds thin" if a > 0.12 else "Hunted out"))

# ---------- dawn ----------

func dawn(ev: Array) -> void:
	_dawn_kills()
	_dawn_herds(ev)
	_dawn_predators(ev)
	_dawn_marks(ev)
	_dawn_packs(ev)
	_dawn_den(ev)
	_dawn_lones(ev)
	for w in wolves:
		if str(w.st) == "pack":
			w.bond = minf(100.0, float(w.bond) + 2.0)
			# The alpha's mate: the wolf that came in from the wild and grew closest (the next litter is bigger).
			if mate < 0 and e.rank_i >= 4 and str(w.from) == "lone" and float(w.bond) >= 100.0:
				mate = int(w.id)
				ev.append(["mate", str(w.name)])

func _dawn_kills() -> void:
	for ci in kills:
		var cc: Dictionary = e.carcasses[ci]
		if float(cc.meat) > 0.0 and e.day_n - int(cc.day) >= KILL_DAYS:
			cc.meat = 0.0

func _dawn_herds(ev: Array) -> void:
	for g in herds:
		var h: Dictionary = herds[g]
		var slots: Array = h.slots
		var cap: int = slots.size()
		var n: int = herd_alive(g)
		var born := 0
		if n == 0:
			h.gone = int(h.gone) + 1
			if int(h.gone) >= RETURN_DAYS:
				born = mini(cap, 2)
				h.gone = 0
				ev.append(["herd_back", str(h.sp), str(h.land)])
		else:
			h.gone = 0
			var small: bool = bool(Data.SPECIES[h.sp].get("small", false))
			var want: float = (GROW_SMALL if small else GROW_BIG) * float(n) * (1.0 - float(n) / float(cap)) if n >= 2 else 0.25
			born = int(want)
			if e.rng.randf() < want - float(born):
				born += 1
		for i in slots:
			if born <= 0:
				break
			var a: Dictionary = e.herd[i]
			if bool(a.alive):
				continue
			var p: Vector2 = (h.home as Vector2) + Vector2(e.rng.randf_range(-260, 260), e.rng.randf_range(-200, 200))
			if p.distance_to(e.hero.p) < 900.0:
				break   # not out of thin air in front of the wolf: tomorrow
			var sp: Dictionary = Data.SPECIES[a.sp]
			a.alive = true
			a.flee = false
			a.p = e.terrain.dry_spot(e._clamp(p)) if e.terrain != null else p
			a.v = Vector2.ZERO
			a.hp = float(sp.hp_weak) if bool(a.weak) else float(sp.hp)
			a.stam = a.max_stam
			a.prog = 0.0
			born -= 1

## Other hunters eat too: a rival pack (not one you drove out) and a bear each take an animal now and then, and
## what they leave lies there for a day or two (ravens find it; so can the wolf).
func _dawn_predators(ev: Array) -> void:
	for pk in packs:
		if bool(pk.out) or _pack_alive(pk) == 0:
			continue
		if e.rng.randf() < RIVAL_HUNT:
			_take_one(str(pk.land), pk.at, str(pk.name), ev)
	if e.wild != null:
		for b in e.wild.bears:
			if e.rng.randf() < BEAR_HUNT:
				_take_one(land_of(b.den), b.den, "bear", ev)

func _take_one(land: String, from: Vector2, by: String, ev: Array) -> void:
	var best := -1
	var bd := 9000.0
	for g in herds:
		var h: Dictionary = herds[g]
		if str(h.land) != land or bool(Data.SPECIES[h.sp].get("small", false)) or bool(Data.SPECIES[h.sp].get("farm", false)):
			continue
		if herd_alive(g) < 3:
			continue
		var d: float = (h.home as Vector2).distance_to(from)
		if d < bd:
			bd = d
			best = g
	if best == -1:
		return
	for i in herds[best].slots:
		var a: Dictionary = e.herd[i]
		if bool(a.alive) and int(a.id) != int(e.hold_id) and (a.p as Vector2).distance_to(e.hero.p) > 1500.0:
			a.alive = false
			leave_kill(a.p, str(a.sp), KILL_MEAT * 0.6, by)
			ev.append(["other_kill", a.p, by, str(a.sp)])
			return

## Puts a kill on the ground (the oldest come-and-go slot is used again).
func leave_kill(p: Vector2, sp: String, meat: float, by: String) -> void:
	if kills.is_empty():
		return
	var pick: int = kills[_kill_i % kills.size()]
	for ci in kills:
		if float(e.carcasses[ci].meat) <= 0.0:
			pick = ci
			break
	_kill_i += 1
	var cc: Dictionary = e.carcasses[pick]
	cc.p = p
	cc.sp = sp
	cc.meat = meat
	cc.day = e.day_n
	cc.by = by

# ---------- the hero's kill ----------

## A big animal brought down by the pack: meat stays on the ground, the hero carries a bellyful home, the wolves
## that ran with it remember, and a lone wolf near by comes to the leavings.
func on_kill(a: Dictionary, ev: Array) -> void:
	# leave_kill(a.p, str(a.sp), KILL_MEAT, "you")
	leave_kill(a.p, str(a.sp), KILL_MEAT * (2.0 if bool(a.get("prime", false)) else 1.0), "you")   # the herd's leader: twice the meat
	var before: float = belly
	belly = minf(BELLY_MAX, belly + 1.5)
	if belly > before and before <= 0.0 and feeds_den():
		ev.append(["belly", belly])
	for w in wolves:
		if str(w.st) == "pack":
			w.bond = minf(100.0, float(w.bond) + 3.0)
	for L in lones:
		var r: Dictionary = _lone_rival(L)
		if not r.is_empty() and (r.p as Vector2).distance_to(a.p) < 2400.0:
			L.feed_t = 26.0
			L.feed_p = (a.p as Vector2) + Vector2(70, 40)
			_trust(L, 35.0, ev)

# ---------- the den: meat store, pups ----------

## From Hunter up the den's meat is the pack's own store, not a gift (a pup is fed by the pack).
func feeds_den() -> bool:
	return e.rank_i >= 2

## The hero stands in the home den and eats: takes from the store. Returns the hunger it may gain this step.
func den_meal(gain: float) -> float:
	if not feeds_den():
		return gain
	if larder <= 0.0:
		return 0.0
	var g: float = minf(gain, larder * 100.0)
	larder = maxf(0.0, larder - g / 100.0)
	return g

func pups() -> Array:
	return wolves.filter(func(w): return str(w.st) == "pup")

func pack_wolves() -> Array:
	return wolves.filter(func(w): return str(w.st) == "pack")

func age_of(w: Dictionary) -> int:
	return e.day_n - int(w.born)

func _den_step(_delta: float, ev: Array) -> void:
	if belly > 0.0 and e.bed != null and e.bed.in_home_den(e.hero.p):
		var n: float = belly
		larder = minf(LARDER_MAX, larder + n)
		belly = 0.0
		ev.append(["larder", n, larder])

func _pups_step(delta: float) -> void:
	var ps: Array = pups()
	if pup_bodies.size() != ps.size():
		pup_bodies.clear()
		for w in ps:
			pup_bodies.append({"wid": int(w.id), "p": e.den + Vector2(e.rng.randf_range(-60, 60), e.rng.randf_range(-60, 60)),
				"v": Vector2.ZERO, "face": Vector2.DOWN, "alive": true, "k": 0.0, "wander": e.rng.randf() * TAU})
	if ps.is_empty():
		return
	# Out through the den's mouth (toward Howl Point) is the yard they play in.
	var yard: Vector2 = e.den + (e.landmark - e.den).normalized() * 330.0
	var hp: Vector2 = e.hero.p
	var danger: bool = not raid.is_empty() and bool(raid.get("on", false))
	for i in pup_bodies.size():
		var b: Dictionary = pup_bodies[i]
		b.k = clampf(float(age_of(ps[i])) / float(ADULT_DAYS), 0.0, 1.0)
		var want := Vector2.ZERO
		var p: Vector2 = b.p
		if e.is_night() or danger or storm() or float(b.k) < 0.2:
			# inside, in a huddle on the bed
			var spot: Vector2 = e.den + Vector2(46, 0).rotated(TAU * float(i) / float(pup_bodies.size()))
			if p.distance_to(spot) > 14.0:
				want = (spot - p).normalized() * 170.0
		elif hp.distance_to(yard) < 620.0 and float(e.hero.down_t) <= 0.0:
			# the greeting: they run up and mill about the wolf's legs
			var ring: Vector2 = hp + Vector2(85, 0).rotated(e.time * 1.7 + TAU * float(i) / float(pup_bodies.size()))
			want = (ring - p).normalized() * minf(300.0, p.distance_to(ring) * 4.0)
		else:
			b.wander = float(b.wander) + e.rng.randf_range(-2.4, 2.4) * delta
			# play comes in bursts
			var burst: float = 150.0 if fmod(e.time * 0.35 + float(i) * 0.37, 1.0) < 0.45 else 20.0
			want = Vector2.RIGHT.rotated(float(b.wander)) * burst
			var back: Vector2 = yard - p
			if back.length() > 170.0:
				want += back.normalized() * 130.0
		b.v = (b.v as Vector2).lerp(want, minf(1.0, delta * 5.0))
		b.p = p + (b.v as Vector2) * delta
		if (b.v as Vector2).length() > 12.0:
			b.face = (b.v as Vector2).normalized()

func den_ready() -> bool:
	# return story_n >= Data.WORLD_TASKS.size()
	# 2026-12-28: Sable has more tasks now; the pups still come after the first ten (Data.STORY_TASKS).
	return story_n >= Data.STORY_TASKS

func _dawn_den(ev: Array) -> void:
	# What the pack brings in by itself: more where the valley's herds are doing well.
	var grown: int = pack_wolves().size()
	if feeds_den():
		larder = minf(LARDER_MAX, larder + PACK_BRINGS * float(grown) * maxf(0.15, abundance("valley")))
	# The litter.
	if den_ready() and litter_day < 0 and pups().is_empty():
		litter_day = e.day_n + LITTER_WAIT
		ev.append(["litter_soon", LITTER_WAIT])
	if litter_day >= 0 and e.day_n >= litter_day:
		var n: int = 3 + (1 if larder >= 6.0 else 0) + (1 if mate >= 0 else 0)
		var names: Array = []
		for k in n:
			var w := {"id": _next_wolf, "name": _new_name(), "sex": "f" if e.rng.randf() < 0.5 else "m", "born": e.day_n,
				"role": JOIN_ROLES[(_next_wolf + k) % JOIN_ROLES.size()], "bond": 70.0, "st": "pup", "from": "born"}
			_next_wolf += 1
			wolves.append(w)
			names.append(str(w.name))
		litter_day = -1
		hungry = 0
		ev.append(["litter", names])
		return
	var ps: Array = pups()
	if ps.is_empty():
		# The next litter, once this one has grown.
		if den_ready() and litter_day < 0:
			litter_day = e.day_n + LITTER_EVERY
		return
	var need: float = PUP_MEAL * float(ps.size())
	if larder >= need:
		larder -= need
		hungry = 0
	else:
		larder = 0.0
		hungry += 1
		for w in ps:
			w.born = int(w.born) + 1   # a hungry pup does not grow that day
		if hungry >= PUP_LOST_AT:
			var lost: Dictionary = ps[e.rng.randi() % ps.size()]
			lost.st = "gone"
			pups_lost += 1
			hungry = 1
			ev.append(["pup_lost", str(lost.name)])
		else:
			ev.append(["pups_hungry", hungry])
	for w in pups():
		if age_of(w) >= ADULT_DAYS:
			raised += 1
			if e.pack.size() < PACK_MAX:
				w.st = "pack"
				_run_with(w, e.den + Vector2(e.rng.randf_range(-120, 120), 90))
				ev.append(["grown", str(w.name)])
			else:
				w.st = "gone"
				left_home += 1
				ev.append(["dispersed", str(w.name)])

func _new_name() -> String:
	for k in NAMES.size():
		var nm: String = NAMES[(_name_i + k) % NAMES.size()]
		var used := false
		for w in wolves:
			if str(w.name) == nm and str(w.st) != "gone":
				used = true
		for L in lones:
			if str(L.name) == nm:
				used = true
		if not used:
			_name_i += k + 1
			return nm
	_name_i += 1
	return NAMES[_name_i % NAMES.size()]

## Puts wolf w into the pack that runs with the hero.
func _run_with(w: Dictionary, p: Vector2) -> void:
	var rr: Dictionary = e.ROLES[str(w.role)]
	e.pack.append({"role": str(w.role), "name": str(w.name), "p": p, "v": Vector2.ZERO, "hp": 100.0, "max_hp": 100.0,
		"stam": float(rr.stamina), "max_stam": float(rr.stamina), "biting": false, "down_t": 0.0,
		"wid": int(w.id), "story": false})

# ---------- lone wolves ----------

func _dawn_lones(ev: Array) -> void:
	for L in lones.duplicate():
		if e.day_n - int(L.day) >= LONE_DAYS:
			var r: Dictionary = _lone_rival(L)
			if not r.is_empty():
				r.alive = false
			lones.erase(L)
			ev.append(["lone_gone", str(L.name)])
	if e.rank_i < 2 or lones.size() >= LONE_MAX or e.pack.size() >= PACK_MAX:
		return
	if e.rng.randf() > LONE_CHANCE:
		return
	# It follows the herds: by a herd's ground in an open land, away from the wolf and from rival dens.
	var spots: Array = []
	for g in herds:
		var h: Dictionary = herds[g]
		if bool(h.fixed) or not land_open(str(h.land)) or herd_alive(g) == 0:
			continue
		if (h.home as Vector2).distance_to(e.hero.p) < 3000.0:
			continue
		spots.append(h.home)
	if spots.is_empty():
		return
	var at: Vector2 = spots[e.rng.randi() % spots.size()] + Vector2(400, 0).rotated(e.rng.randf() * TAU)
	var L2 := {"name": _new_name(), "sex": "f" if e.rng.randf() < 0.5 else "m", "role": JOIN_ROLES[e.rng.randi() % JOIN_ROLES.size()],
		"trust": 0.0, "day": e.day_n, "rid": -1, "feed_t": 0.0, "feed_p": Vector2.ZERO, "howl_cd": 0.0, "calm": 0.0, "spook_cd": 0.0, "said": 0}
	lones.append(L2)
	_lone_spawn(L2, e.terrain.dry_spot(e._clamp(at)) if e.terrain != null else at)
	ev.append(["lone_near", str(L2.name), land_of(at)])

func _lone_spawn(L: Dictionary, p: Vector2) -> void:
	e._spawn_rival(p, false, "lone", p)
	var r: Dictionary = e.rivals.back()
	r["lone"] = str(L.name)
	L.rid = int(r.id)

func _lone_rival(L: Dictionary) -> Dictionary:
	for r in e.rivals:
		if bool(r.alive) and int(r.id) == int(L.rid) and r.has("lone"):
			return r
	return {}

func lone_of(r: Dictionary) -> Dictionary:
	for L in lones:
		if int(L.rid) == int(r.id):
			return L
	return {}

func _trust(L: Dictionary, n: float, ev: Array) -> void:
	L.trust = clampf(float(L.trust) + n, 0.0, 100.0)
	var stage: int = int(float(L.trust) / 25.0)
	if stage > int(L.said) and stage < 4:
		L.said = stage
		ev.append(["lone_trust", str(L.name), stage])

## One lone wolf's step (the engine calls it instead of the rival's own).
func lone_step(r: Dictionary, delta: float, ev: Array) -> void:
	var L: Dictionary = lone_of(r)
	if L.is_empty():
		r.alive = false
		return
	if float(r.hp) < float(r.max_hp):
		# Bitten: it will not come back.
		lones.erase(L)
		r.erase("lone")
		r.mode = "flee"
		r.flee_t = 4.0
		ev.append(["lone_gone", str(L.name)])
		return
	var hp: Vector2 = e.hero.p
	var to_h: Vector2 = hp - (r.p as Vector2)
	var d: float = to_h.length()
	var want := Vector2.ZERO
	var hero_spd: float = (e.hero.v as Vector2).length()
	if float(L.feed_t) > 0.0:
		var tf: Vector2 = (L.feed_p as Vector2) - (r.p as Vector2)
		if tf.length() > 70.0:
			want = tf.normalized() * 420.0
		else:
			L.feed_t = float(L.feed_t) - delta
	elif d < LONE_SEE and float(e.hero.down_t) <= 0.0:
		var keep: float = lerpf(520.0, 150.0, float(L.trust) / 100.0)
		if hero_spd > 600.0 and d < 420.0 and float(L.trust) < 60.0 and not bool(e.sneaking):
			want = -to_h.normalized() * 620.0
			if float(L.spook_cd) <= 0.0:
				L.spook_cd = 6.0
				_trust(L, -6.0, ev)
		elif d > keep + 70.0:
			want = to_h.normalized() * 230.0
		elif d < keep - 70.0:
			want = -to_h.normalized() * 300.0
		else:
			want = to_h.orthogonal().normalized() * 60.0
		if hero_spd < 200.0 and d < 760.0 and float(L.calm) < 30.0:
			L.calm = float(L.calm) + 1.2 * delta
			_trust(L, 1.2 * delta, ev)
	else:
		r.wander = float(r.wander) + e.rng.randf_range(-1.0, 1.0) * delta
		want = Vector2.RIGHT.rotated(float(r.wander)) * 40.0
		var back: Vector2 = (r.home as Vector2) - (r.p as Vector2)
		if back.length() > 500.0:
			want += back.normalized() * 70.0
	if float(e.howled_t) > 0.0 and float(L.howl_cd) <= 0.0 and d < LONE_HOWL:
		L.howl_cd = 25.0
		_trust(L, 14.0, ev)
		ev.append(["lone_howl", r.p, str(L.name)])
	want *= e.slope_mult(r.p, want)
	r.v = (r.v as Vector2).lerp(want, minf(1.0, delta * 4.0))
	r.p = e._move(r.p, r.v, delta, true)
	if float(L.trust) >= 100.0 and e.pack.size() < PACK_MAX:
		_lone_joins(L, r, ev)

func _lone_joins(L: Dictionary, r: Dictionary, ev: Array) -> void:
	var w := {"id": _next_wolf, "name": str(L.name), "sex": str(L.sex), "born": e.day_n - 24 - (e.rng.randi() % 20),
		"role": str(L.role), "bond": 60.0, "st": "pack", "from": "lone"}
	_next_wolf += 1
	wolves.append(w)
	_run_with(w, r.p)
	r.alive = false
	lones.erase(L)
	joined += 1
	ev.append(["joined", str(w.name), str(w.role)])

# ---------- territory ----------

func _marks_tick(ev: Array) -> void:
	if fresh.size() != e.posts.size():
		fresh.resize(e.posts.size())
		_was_marked.resize(e.posts.size())
	var hp: Vector2 = e.hero.p
	for i in e.posts.size():
		var p: Dictionary = e.posts[i]
		if not bool(p.marked):
			continue
		if _was_marked[i] == 0:
			_was_marked[i] = 1
			fresh[i] = 1.0
		elif fresh[i] < REMARK_UNDER and (p.p as Vector2).distance_to(hp) < 90.0 and float(e.hero.down_t) <= 0.0:
			fresh[i] = 1.0
			e.xp += 3
			ev.append(["remark", p.p])
	var held: int = lands_held()
	if held > lands_best:
		lands_best = held

func _dawn_marks(_ev: Array) -> void:
	for i in fresh.size():
		if fresh[i] > 0.0:
			var land: String = land_of(e.posts[i].p)
			var k := 1.0
			for pk in packs:
				if str(pk.land) == land and not bool(pk.out) and _pack_alive(pk) > 0:
					k = 1.6   # rivals mark over yours
			fresh[i] = maxf(0.0, fresh[i] - k / FRESH_DAYS)

## How much of a land's border is freshly marked, 0..1.
func hold(land: String) -> float:
	var n := 0
	var s := 0.0
	for i in e.posts.size():
		if land_of(e.posts[i].p) == land:
			n += 1
			s += fresh[i] if i < fresh.size() else 0.0
	return s / float(n) if n > 0 else 0.0

func pack_in(land: String) -> Dictionary:
	for pk in packs:
		if str(pk.land) == land:
			return pk
	return {}

## A land is yours when its marks are fresh and no rival pack lives in it.
func held(land: String) -> bool:
	if not land_open(land) or hold(land) < HOLD_KEEP:
		return false
	for pk in packs:
		if str(pk.land) == land and not bool(pk.out):
			return false
	return true

func lands_held() -> int:
	var n := 0
	for l in LANDS:
		if held(l):
			n += 1
	return n

func _pack_alive(pk: Dictionary) -> int:
	var n := 0
	for r in e.rivals:
		if not bool(r.alive) or r.has("lone") or str(r.mode) == "raid" or str(r.mode) == "flee":
			continue
		for hm in pk.homes:
			if (r.home as Vector2).distance_to(hm) < 10.0:
				n += 1
				break
	return n

## Rival packs at dawn: a pack driven off a land whose border you keep fresh stays away; one whose land you let
## go comes back; the rest fill up again. A pack next to a weak border grows bold and raids the den at night.
func _dawn_packs(ev: Array) -> void:
	for i in packs.size():
		var pk: Dictionary = packs[i]
		var alive: int = _pack_alive(pk)
		var hl: float = hold(str(pk.land))
		if bool(pk.out):
			if hl < HOLD_LOSE:
				pk.out = false
				ev.append(["pack_back", str(pk.name), str(pk.land)])
			else:
				continue
		elif alive == 0 and hl >= HOLD_KEEP:
			pk.out = true
			pk.bold = 0
			ev.append(["pack_left", str(pk.name), str(pk.land)])
			continue
		# Fill up (not next to the wolf: tomorrow).
		for rg in e.mapd.get("rivals", []):
			var mine := false
			for hm in pk.homes:
				if (rg.at as Vector2).distance_to(hm) < 10.0:
					mine = true
			if not mine or (rg.at as Vector2).distance_to(e.hero.p) < 2500.0:
				continue
			var have := 0
			for r in e.rivals:
				if bool(r.alive) and not r.has("lone") and (r.home as Vector2).distance_to(rg.at) < 10.0:
					have += 1
			for k in maxi(0, int(rg.n) - have):
				e._spawn_rival(e.terrain.dry_spot(rg.at), bool(rg.get("boss", false)) and k == 0 and have == 0, "patrol", rg.at)
		# Boldness: your home border is weak, or you never marked theirs.
		if e.rank_i >= 2 and land_open(str(pk.land)) and raid.is_empty():
			if hold("valley") < 0.4 or (hl < 0.15 and larder > 2.0):
				pk.bold = int(pk.bold) + 1
			else:
				pk.bold = maxi(0, int(pk.bold) - 1)
			if int(pk.bold) >= 2:
				pk.bold = 0
				raid = {"pack": i, "t": 0.0, "n0": 0, "stolen": 0.0, "on": false, "warned": false}

func _raid_step(delta: float, ev: Array) -> void:
	if raid.is_empty():
		return
	var pk: Dictionary = packs[int(raid.pack)]
	if not bool(raid.on):
		# The warning at dusk, the raid once it is dark.
		if not bool(raid.warned) and e.clock >= 0.56 and e.clock < e.NIGHT_FROM:
			raid.warned = true
			ev.append(["raid_warn", str(pk.name)])
		if e.clock >= e.NIGHT_FROM + 0.03 and e.clock < e.NIGHT_TO - 0.08:
			raid.on = true
			var n: int = 2 + (1 if bool(pk.boss) else 0)
			var dir: Vector2 = ((pk.at as Vector2) - e.den).normalized()
			var src: Vector2 = e.den + dir * 2300.0
			if land_of(src) != "valley":
				src = e.den + dir * 1500.0
			for k in n:
				var at: Vector2 = src + Vector2(e.rng.randf_range(-120, 120), e.rng.randf_range(-120, 120))
				e._spawn_rival(e.terrain.dry_spot(e._clamp(at)) if e.terrain != null else at, false, "raid", e.den)
			raid.n0 = n
			ev.append(["raid", str(pk.name), n])
		elif e.clock >= e.NIGHT_TO - 0.08 and e.clock < e.NIGHT_TO:
			raid = {}   # the night went by (the wolf slept through the hour): no raid
		return
	var left := 0
	var at_den := 0
	for r in e.rivals:
		if bool(r.alive) and str(r.mode) == "raid":
			left += 1
			if (r.p as Vector2).distance_to(e.den) < 220.0:
				at_den += 1
	if left == 0:
		raids_won += 1
		pk.bold = 0
		ev.append(["raid_won", str(pk.name)])
		raid = {}
		return
	if at_den > 0:
		raid.t = float(raid.t) + delta
		var take: float = minf(larder, 0.035 * float(at_den) * delta)
		larder -= take
		raid.stolen = float(raid.stolen) + take
	if float(raid.t) >= RAID_SECS:
		for r in e.rivals:
			if bool(r.alive) and str(r.mode) == "raid":
				r.mode = "flee"
				r.flee_t = 5.0
		raids_lost += 1
		# They mark over the home border on the way out.
		for i in fresh.size():
			if land_of(e.posts[i].p) == "valley":
				fresh[i] *= 0.5
		ev.append(["raid_lost", str(pk.name), float(raid.stolen)])
		raid = {}

# ---------- the pack's year ----------

## The long goals after Sable's last task: [[text, done, have, want]].
func goals() -> Array:
	var grey: Dictionary = pack_in("east")
	return [
		["Raise a litter to grown wolves", raised > 0, mini(raised, 1), 1],
		["Run with a pack of eight", e.pack.size() + 1 >= PACK_MAX, e.pack.size() + 1, PACK_MAX],
		["Hold every land", lands_held() >= LANDS.size(), lands_held(), LANDS.size()],
		["Drive the Greymanes off the steppe", not grey.is_empty() and bool(grey.out), 1 if (not grey.is_empty() and bool(grey.out)) else 0, 1],
	]

func _goals_tick(ev: Array) -> void:
	if elder or not den_ready():
		return
	for g in goals():
		if not bool(g[1]):
			return
	elder = true
	ev.append(["elder"])

# ---------- save ----------

func to_dict() -> Dictionary:
	var hs := {}
	for g in herds:
		var h: Dictionary = herds[g]
		hs[str(g)] = [(h.home as Vector2).x, (h.home as Vector2).y, int(h.gone)]
	var ks: Array = []
	for ci in kills:
		var cc: Dictionary = e.carcasses[ci]
		ks.append([(cc.p as Vector2).x, (cc.p as Vector2).y, float(cc.meat), str(cc.sp), int(cc.day), str(cc.by)])
	var ls: Array = []
	for L in lones:
		var r: Dictionary = _lone_rival(L)
		if r.is_empty():
			continue
		ls.append({"name": L.name, "sex": L.sex, "role": L.role, "trust": L.trust, "day": L.day, "x": (r.p as Vector2).x, "y": (r.p as Vector2).y, "said": L.said})
	return {"v": VERSION, "k": e.map_k, "herds": hs, "kills": ks, "wolves": wolves.duplicate(true), "next": _next_wolf, "name_i": _name_i,
		"larder": larder, "belly": belly, "litter_day": litter_day, "hungry": hungry, "mate": mate,
		"raised": raised, "joined": joined, "left_home": left_home, "pups_lost": pups_lost, "lones": ls,
		"fresh": Array(fresh), "packs": packs.map(func(pk): return [bool(pk.out), int(pk.bold)]),
		"raid": raid.duplicate(), "raids_won": raids_won, "raids_lost": raids_lost, "lands_best": lands_best, "elder": elder}

## An older save has no "life": the land starts its new life from where the save stands (marks made count as fresh).
func from_dict(d: Dictionary) -> void:
	for w in e.pack:
		_story_wolf(w)
	if d.is_empty():
		for i in e.posts.size():
			if bool(e.posts[i].marked):
				fresh[i] = 1.0
				_was_marked[i] = 1
		return
	var kf: float = e.map_k / float(d.get("k", e.map_k))
	var hs: Dictionary = d.get("herds", {}) if d.get("herds", {}) is Dictionary else {}
	for key in hs:
		var g: int = int(key)
		var arr: Array = hs[key]
		if herds.has(g) and arr.size() >= 3 and not bool(herds[g].fixed):
			herds[g].home = Vector2(float(arr[0]), float(arr[1])) * kf
			herds[g].gone = int(arr[2])
	var ks: Array = d.get("kills", [])
	for i in mini(ks.size(), kills.size()):
		var cc: Dictionary = e.carcasses[kills[i]]
		cc.p = Vector2(float(ks[i][0]), float(ks[i][1])) * kf
		cc.meat = float(ks[i][2])
		cc.sp = str(ks[i][3])
		cc.day = int(ks[i][4])
		cc.by = str(ks[i][5])
	var ws = d.get("wolves", [])
	if ws is Array and not (ws as Array).is_empty():
		wolves.clear()
		for w in ws:
			if w is Dictionary and w.has("id"):
				wolves.append({"id": int(w.id), "name": str(w.get("name", "Wolf")), "sex": str(w.get("sex", "f")), "born": int(w.get("born", 0)),
					"role": str(w.get("role", "chaser")), "bond": float(w.get("bond", 50.0)), "st": str(w.get("st", "pack")), "from": str(w.get("from", "story"))})
		for w in e.pack:   # a story wolf that joined since the save
			if wolf(int(w.wid)).is_empty():
				w.erase("wid")
				_story_wolf(w)
	_next_wolf = int(d.get("next", _next_wolf))
	_name_i = int(d.get("name_i", 0))
	larder = float(d.get("larder", larder))
	belly = float(d.get("belly", 0.0))
	litter_day = int(d.get("litter_day", -1))
	hungry = int(d.get("hungry", 0))
	mate = int(d.get("mate", -1))
	raised = int(d.get("raised", 0))
	joined = int(d.get("joined", 0))
	left_home = int(d.get("left_home", 0))
	pups_lost = int(d.get("pups_lost", 0))
	lones.clear()
	for l in d.get("lones", []):
		if not (l is Dictionary):
			continue
		var L := {"name": str(l.get("name", "Wolf")), "sex": str(l.get("sex", "f")), "role": str(l.get("role", "chaser")),
			"trust": float(l.get("trust", 0.0)), "day": int(l.get("day", e.day_n)), "rid": -1, "feed_t": 0.0, "feed_p": Vector2.ZERO,
			"howl_cd": 0.0, "calm": 0.0, "spook_cd": 0.0, "said": int(l.get("said", 0))}
		lones.append(L)
		_lone_spawn(L, Vector2(float(l.get("x", e.den.x)), float(l.get("y", e.den.y))) * kf)
	var fr: Array = d.get("fresh", [])
	for i in mini(fr.size(), fresh.size()):
		fresh[i] = float(fr[i])
	for i in e.posts.size():
		_was_marked[i] = 1 if bool(e.posts[i].marked) else 0
	var pks: Array = d.get("packs", [])
	for i in mini(pks.size(), packs.size()):
		packs[i].out = bool(pks[i][0])
		packs[i].bold = int(pks[i][1])
	var rd = d.get("raid", {})
	raid = {}
	if rd is Dictionary and rd.has("pack") and int(rd.pack) < packs.size():
		raid = {"pack": int(rd.pack), "t": float(rd.get("t", 0.0)), "n0": int(rd.get("n0", 0)), "stolen": float(rd.get("stolen", 0.0)),
			"on": bool(rd.get("on", false)), "warned": bool(rd.get("warned", false))}
	raids_won = int(d.get("raids_won", 0))
	raids_lost = int(d.get("raids_lost", 0))
	lands_best = int(d.get("lands_best", 0))
	elder = bool(d.get("elder", false))

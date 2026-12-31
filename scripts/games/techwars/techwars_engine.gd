extends RefCounted

## TechWars: every rule of a fight, no nodes. The player is a suit of armor about 4.6 m tall that walks, dashes and jumps
## on jets, with a gun on the right arm and a heavy weapon on the left. Robots are made of parts: arms, legs, head,
## shield and reactor break off and change what the robot can do.
## step(dt) returns what happened as a list of events ({e: name, ...}); the world, the sounds and the screen follow those.
## Yaw 0 looks along -z; look(dx, dy) turns.

const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")

const EYE := 4.15                # height of the visor over the feet
const R := 1.5                   # the suit is this wide (radius)
const TALL := 4.6
const WALK := 9.5
const DASH := 34.0
const DASH_T := 0.24
const DASH_COST := 34.0
const JET_COST := 42.0           # energy a second
const GRAV := 21.0
const COOL := 21.0               # heat a second
const HOT := 100.0
const START := Map.START
const SPRINT := 1.42             # how much faster you run
const SPRINT_COST := 26.0        # running energy a second
const DARK := 48.0               # at night they do not see you from farther away, as long as you do not shoot
const WASP_V := 27.0
const WASP_T := 9.0
const WASP_DMG := 300.0
const DOME_R := 8.5

var mission := -1                # -1 = Survival
var goals: Array = []            # the objectives, one after the other (Data.goals)
var stage := 0                   # which one it is now
var spec: Dictionary = {}        # that one: type, waves, points...
var par := 0                     # seconds for the time star, 0 = the star is for the Beacon
var blooms := 0                  # Rustblooms gathered on the walks
var beacon_low := false          # a Beacon was half gone when its time was up
var falls := 0                   # how often this mission went on from a checkpoint
var paid := {}                   # what an earlier try of this mission has been paid for already (XP, counters)
var walked := 0.0                # metres on foot
var sneaky := false              # you choose your way into the city (Data.sneak)
var entry := -1                  # which one (map.gates); -1 = not chosen yet
var inside := true               # ... and you are in: now the mission begins
var zone := 0
var level := 1
var seed_used := 0
var map: Map
var rng := RandomNumberGenerator.new()

# the suit
var pos := START
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var move := Vector2.ZERO         # x right, y forward
var jump := false
var trigger := [false, false]    # right arm, left arm
var arms: Array = []             # the two weapons
var kit := {}                    # steps of the upgrades, and "mod": the module that is fitted
var hp := 100.0
var hp_max := 100.0
var shield := 50.0
var shield_max := 50.0
var quiet := 9.0                 # seconds since the last hit
var st := {}                     # what the build and the chips add up to (_stats)
var pace := 1.0                  # weight against legs
var energy := 100.0              # for running: dash and sprint
var run_max := 100.0
var fuel := 100.0                # for the jets
var jet_max := 100.0
var sprint := false
var running := false
var ammo := [0.0, 0.0]
var ammo_max := [1.0, 1.0]
var wet := false                 # in the canal
var night := false
var nv := false                  # night vision
var lit := false                 # at night: you stand under a burning street lamp, and everybody sees you
var loud := 0.0                  # seconds they still know where you are, at night
var jammed := false              # a Static stands near
var heat := 0.0
var melted := false              # too hot: weapons off until it is cool again
var wait := [0.0, 0.0]
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var on_ground := true
var shock := 0.0
var jets := false
var stride := 0.0
var assist := 0.0                # radians the guns help to aim (touch, gamepad)
var mod := ""
var saved_once := false          # Second Wind is used up

# the fight
var robots: Array = []
var shots: Array = []            # flying things of both sides
var waves_out: Array = []        # shock waves on the ground
var drops: Array = []            # repair packs
var t := 0.0
var wave := -1
var wave_wait := 2.4
var hold_t := 0.0
var over := false
var won := false
var why := ""
var score := 0
var kills := 0
var parts_off := 0
var hits := 0
var fired := 0
var damage_in := 0.0
var streak := 0
var streak_t := 0.0
var scrap := 0                   # XP shot loose
var cars_hit := 0                # for the feats
var air_kills := 0
var falling: Array = []          # what is coming down: {b: box or p: post, d, t}
var felled := 0                  # houses brought down
var squashed := 0                # robots under them
var route := PackedVector3Array()  # the way of the Hauler
var route_i := 0
var crate = null                 # the yellow crate of this mission: {p, b: the box it stands on or -1}
var crate_got := false
# the drone
var drone_wait := 0.0
var wasp = null                  # the one you fly: {p, yaw, pitch, t}
var wasp_kills := 0
var over_t := 0.0                # the picture from above goes on
var scan_t := 0.0                # what the Eagle has seen stays marked
var gunner_t := 0.0
var medic_t := 0.0
var decoy = null                 # {p, yaw, t}
var _gun_cd := 0.0
var _gun_look := 0.0             # seconds until it looks for a nearer one
var gun_at = null                # the robot your gun drone shoots at
const GUN_REACH := 70.0
var points: Array = []           # the lights of a run, in order
var point_i := 0
var aim_at := Vector3.ZERO       # what the cross lies on
var aim_robot = null
var aim_part := ""
var aim_dist := 0.0
var aim_box := -1                # the house the cross lies on
var locked = null                # what the missiles will follow
var _uid := 0
var _slow := 0                   # robots look around in turns
var _ev: Array = []

# ================================================================ start, save

func begin(p_mission: int, p_zone: int, p_level: int, seed_: int, weapons: Array, p_kit: Dictionary) -> void:
	mission = p_mission
	level = clampi(p_level, 0, 2)
	seed_used = seed_
	var type := "survival"
	zone = p_zone
	par = 0
	goals = [{"type": "survival", "waves": []}]
	if mission >= 0:
		type = Data.MISSIONS[mission].type
		zone = int(Data.MISSIONS[mission].z)
		par = Data.par(mission)
		goals = Data.goals(mission)
	rng.seed = seed_ + 17
	sneaky = Data.sneak(mission)
	entry = -1
	inside = not sneaky
	map = Map.new(zone, seed_, type in ["boss", "hunt"], sneaky)
	kit = p_kit
	mod = str(kit.get("mod", ""))
	arms = [Data.weapon(weapons[0]), Data.weapon(weapons[1])]
	_stats()
	hp = hp_max
	shield = shield_max
	energy = run_max
	fuel = jet_max
	ammo = ammo_max.duplicate()
	night = mission in Data.NIGHT
	pos = START if not sneaky else map.gates[0].p
	map.aim_flow(pos)
	if mission >= 0 and bool(kit.get("crate", false)):
		_hide_crate()
	_open(0)

## You go in here: the guards of all the ways stand where they stand, and wake when they notice you.
func enter(k: int) -> void:
	entry = clampi(k, 0, map.gates.size() - 1)
	pos = map.gates[entry].p
	vel = Vector3.ZERO
	yaw = map.gates[entry].yaw
	pitch = 0.0
	map.aim_flow(pos)
	for g in map.gates.size():
		var o: Vector3 = map.gates[g].in
		var back := (Vector3(-o.x, 0, 0) if absf(o.x) > absf(o.z) else Vector3(0, 0, -o.z)).normalized()
		var list := Data.guards(mission, g)
		var n := 0
		for kind in list:
			for i in int(list[kind]):
				var at := map.open_spot(o + back * (9.0 if kind != "turret" else 5.0), 1.0, 13.0, rng)
				if kind == "turret":                          # one on each side of the gate
					at = o + back * 7.0 + Vector3(absf(back.z), 0, absf(back.x)) * (7.5 if n % 2 else -7.5)
				var r := _spawn(kind, at)
				r.state = "walk"
				r.pos.y = r.base
				r.yaw = atan2(back.x, back.z)               # looks out
				r["post"] = g
				n += 1
		var gifts: Array = [["ammo", ""], [], ["ammo"]][g]
		for i in gifts.size():
			var d := {"p": map.open_spot(o + back * 16.0, 0.0, 9.0, rng), "t": 1e6}
			if gifts[i] != "":
				d["k"] = gifts[i]
			drops.append(d)
	_ev.append({"e": "entry", "n": entry})

## Guards stand still until they notice you; then all of that gate do.
func _guard(r: Dictionary) -> bool:
	if not r.has("post"):
		return false
	var d: float = r.pos.distance_to(pos)
	if r.hit_t > 0.5 and (_slow + r.id) % 12 == 0:
		r.sees = d < (58.0 if loud <= 0.0 else 80.0) and map.sees(middle(r) + Vector3(0, 0.8 * r.size, 0), eye())
	if r.hit_t > 0.5 and not r.sees and not (loud > 0.0 and d < 30.0):
		return true
	var g: int = r.post
	for o in robots:
		if int(o.get("post", -1)) == g:
			o.erase("post")
	_ev.append({"e": "alarm", "n": g})
	return false

## The kit as numbers: the build (Data.FRAMES), the chips that are fitted ({stat: how much}) and the bought steps.
func _stats() -> void:
	var build: Dictionary = Data.START_BUILD.duplicate()
	if kit.get("build") is Dictionary:
		for s in Data.SLOTS:
			var f := Data.frame(str(kit.build.get(s, "")))
			if not f.is_empty() and f.slot == s:
				build[s] = f.id
	kit["build"] = build
	st = Data.suit(kit)
	pace = Data.pace(build, [arms[0].id, arms[1].id], kit) * (1.0 + st.speed)
	hp_max = maxf(40.0, 100.0 + st.armor)
	shield_max = 50.0 + st.shield
	run_max = 100.0 + st.run
	jet_max = 100.0 + st.jet
	for i in 2:
		ammo_max[i] = float(int(arms[i].ammo * (1.0 + st.ammo)))

func _hide_crate() -> void:
	var dice := RandomNumberGenerator.new()              # its own: the fight stays the same with and without it
	dice.seed = seed_used + 99
	var roofs := []
	for i in map.boxes.size():
		var b: Dictionary = map.boxes[i]
		var c: Vector3 = (b.a + b.b) * 0.5
		if b.k in ["low", "crate", "block", "tank"] and b.b.y > 2.5 and b.b.y < 14.0 and b.a.y < 1.0 and c.distance_to(START) > 45.0 and minf(b.b.x - b.a.x, b.b.z - b.a.z) > 2.4 and map.solid_at(Vector3(c.x, b.b.y + 0.8, c.z)) < 0 and map.solid_at(Vector3(c.x, b.b.y + 3.5, c.z)) < 0:
			roofs.append(i)
	if not roofs.is_empty() and dice.randf() < 0.45:
		var i: int = roofs[dice.randi() % roofs.size()]
		var b: Dictionary = map.boxes[i]
		crate = {"p": Vector3((b.a.x + b.b.x) * 0.5, b.b.y + (b.b.x - b.a.x) * 0.06 * float(b.k == "tank"), (b.a.z + b.b.z) * 0.5), "b": i}
	else:
		crate = {"p": map.open_spot(Vector3(0, 0, -20), 10.0, 150.0, dice), "b": -1}

## Objective n begins. The first finds its Beacon or Reactors standing; later ones come down from the sky.
func _open(n: int) -> void:
	stage = n
	spec = goals[n]
	wave = -1
	wave_wait = 2.4 if n == 0 else 3.2
	hold_t = float(spec.get("secs", 0))
	points.clear()
	point_i = 0
	route.clear()
	route_i = 0
	map.limit = Map.TOWN - 5.0 if sneaky else Map.HALF - 12.0      # through the wall once is enough: all there is to do lies behind it
	if spec.type == "escort":
		_plan_route(float(spec.metres))
		var h := _spawn("hauler", route[0])
		h.team = 0
		h.yaw = atan2(-(route[1] - route[0]).x, -(route[1] - route[0]).z)
		if n == 0:
			h.state = "walk"
			h.pos.y = 0.0
	elif spec.type == "hold":
		var b := _spawn("beacon", _clear_middle())
		b.team = 0
		if n == 0:
			b.state = "walk"
			b.pos.y = 0.0
	elif spec.type == "cores":
		var at := []
		for i in int(spec.cores):
			var best := Vector3.ZERO
			var room := -1.0
			for k in 14:                              # spread out over the map
				var p := map.open_spot(Vector3(0, 0, -5), 24.0, 128.0, rng)
				var d := p.distance_to(Vector3(pos.x, 0, pos.z)) - 25.0
				for q in at:
					d = minf(d, p.distance_to(q))
				if d > room:
					room = d
					best = p
			at.append(best)
			var c := _spawn("core", best)
			if n == 0:
				c.state = "walk"
				c.pos.y = 0.0
	elif spec.type in ["run", "go"]:
		var last := Vector3(pos.x, 0, pos.z)
		var start := last
		for i in int(spec.points):
			var best := Vector3.ZERO
			var room := -1.0
			for k in 10 if spec.type == "run" else 18:    # each a good walk from the last two
				var p := map.open_spot(last, 42.0 if spec.type == "run" else 75.0, 95.0 if spec.type == "run" else 170.0, rng)
				var d := p.distance_to(last)
				if i > 0:
					d = minf(d, p.distance_to(points[i - 2] if i > 1 else start) * (1.0 if spec.type == "run" else 1.6))
				if d > room:
					room = d
					best = p
			points.append(best)
			last = best
	map.limit = Map.HALF - 12.0

## A way through the streets for the Hauler, about `long` metres, beginning near the suit.
func _plan_route(long: float) -> void:
	var from := map.open_spot(Vector3(pos.x, 0, pos.z), 9.0, 26.0, rng)
	map.aim_flow(from)
	var to := from
	var best := 1e9
	for k in 26:
		var q := map.open_spot(from, 45.0, 180.0, rng)
		var d := map.flow[Map.cell_of(q.x, q.z)] * Map.CELL
		if absf(d - long) < best and d < 9999.0:
			best = absf(d - long)
			to = q
	route = PackedVector3Array([to])
	var p := to
	for k in 200:
		var w := map.way(p)
		if w == Vector3.ZERO or p.distance_to(from) < 5.0:
			break
		p = Map.middle_of(Map.cell_of(p.x + w.x * 4.1, p.z + w.z * 4.1))
		route.append(p)
	route.reverse()
	if route.size() < 2:
		route = PackedVector3Array([from, from + Vector3(0, 0, -4.0)])
	map.aim_flow(pos)

## This objective is done: some repairs, then the next one, or the mission is won.
func _goal_done() -> void:
	var b = beacon()
	if b != null and b.hp < b.max * 0.5:
		beacon_low = true
	if stage + 1 >= goals.size():
		_end(true, "done")
		return
	if b != null:
		robots.erase(b)
	hp = minf(hp_max, hp + hp_max * 0.35)
	shield = shield_max
	for i in 2:
		ammo[i] = minf(ammo_max[i], ammo[i] + ammo_max[i] * 0.5)
	score += 150
	_ev.append({"e": "goal", "n": stage + 1, "of": goals.size()})
	_open(stage + 1)

func _clear_middle() -> Vector3:
	return map.open_spot(Vector3.ZERO, 0.0, 14.0, rng)

func to_dict() -> Dictionary:
	var list := []
	for r in robots:
		if r.state == "dead":
			continue
		var pp := {}
		for k in r.parts:
			pp[k] = r.parts[k].hp
		list.append({"k": r.kind, "p": [r.pos.x, r.pos.y, r.pos.z], "yaw": r.yaw, "hp": r.hp, "parts": pp, "team": r.team, "called": r.called, "roof": r.roof, "post": int(r.get("post", -1)), "cap": r.cap, "sleep": r.sleep, "broods": r.broods})
	var lights := []
	for p in points:
		lights.append([p.x, p.z])
	var way_ := []
	for p in route:
		way_.append([p.x, p.z])
	return {"v": 4, "entry": entry, "inside": inside, "fell": map.fell.duplicate(true), "route": way_, "route_i": route_i, "ammo": ammo.duplicate(), "fuel": fuel, "nv": nv, "crate_got": crate_got, "felled": felled, "squashed": squashed, "wasps": wasp_kills, "drone": drone_wait, "stage": stage, "lights": lights, "low": beacon_low, "falls": falls, "paid": paid.duplicate(), "walked": walked, "blooms": blooms, "mission": mission, "zone": zone, "level": level, "seed": seed_used, "arms": [arms[0].id, arms[1].id], "kit": kit, "pos": [pos.x, pos.y, pos.z], "yaw": yaw, "pitch": pitch,
		"hp": hp, "shield": shield, "energy": energy, "heat": heat, "t": t, "wave": wave, "wave_wait": wave_wait, "hold": hold_t, "score": score, "kills": kills, "off": parts_off, "hits": hits, "fired": fired,
		"scrap": scrap, "in": damage_in, "cars": cars_hit, "air": air_kills, "point": point_i, "wind": saved_once, "robots": list}

## A fight saved on an older field (v 2: before the canals; v 3: before the city grew, pack 6) goes on at its objective, on the new one.
static func usable(d: Dictionary) -> bool:
	return int(d.get("v", 0)) in [2, 3, 4] or int(d.get("v", 0)) == 1 and int(d.get("mission", 0)) == -1

func from_dict(d: Dictionary) -> bool:
	if not usable(d) or int(d.get("mission", -2)) < -1 or int(d.get("mission", 0)) >= Data.MISSIONS.size() or not (d.get("robots") is Array) or not (d.get("arms") is Array) or d.arms.size() != 2 or not (d.get("pos") is Array):
		return false
	begin(int(d.mission), clampi(int(d.zone), 0, Data.ZONES.size() - 1), int(d.level), int(d.seed), [str(d.arms[0]), str(d.arms[1])], d.get("kit", {}))
	var old := int(d.v) < 4
	robots.clear()
	map.again(d.get("fell", []))
	if old:
		_ev.clear()
		_open(clampi(int(d.get("stage", 0)), 0, goals.size() - 1))
	else:
		stage = clampi(int(d.get("stage", 0)), 0, goals.size() - 1)
		spec = goals[stage]
		points.clear()
		route.clear()
		for p in d.get("route", []):
			route.append(Vector3(p[0], 0, p[1]))
		route_i = clampi(int(d.get("route_i", 0)), 0, maxi(0, route.size() - 1))
		if spec.type == "escort" and route.size() < 2:
			return false
	crate_got = bool(d.get("crate_got", false))
	if crate_got:
		crate = null
	elif crate != null and crate.b >= 0 and map.boxes[crate.b].gone:
		crate = {"p": Vector3(crate.p.x, 2.4, crate.p.z), "b": -1}
	felled = int(d.get("felled", 0))
	squashed = int(d.get("squashed", 0))
	wasp_kills = int(d.get("wasps", 0))
	nv = bool(d.get("nv", false))
	drone_wait = float(d.get("drone", 0.0))
	for p in d.get("lights", []) if not old else []:
		points.append(Vector3(p[0], 0, p[1]))
	if spec.type in ["run", "go"] and points.is_empty():
		return false
	beacon_low = bool(d.get("low", false))
	entry = int(d.get("entry", 0)) if not old and sneaky else 0
	inside = bool(d.get("inside", true)) or not sneaky or old
	falls = int(d.get("falls", 0))
	paid = d.get("paid", {})
	walked = float(d.get("walked", 0.0))
	blooms = int(d.get("blooms", 0))
	pos = Vector3(d.pos[0], d.pos[1], d.pos[2]) if not old else START
	yaw = d.yaw
	pitch = d.pitch
	hp = clampf(d.hp, 1.0, hp_max)
	shield = clampf(d.shield, 0.0, shield_max)
	energy = clampf(d.energy, 0.0, run_max)
	fuel = clampf(float(d.get("fuel", jet_max)), 0.0, jet_max)
	if d.get("ammo") is Array and d.ammo.size() == 2:
		for i in 2:
			ammo[i] = clampf(float(d.ammo[i]), 0.0, ammo_max[i])
	heat = minf(d.heat, 90.0)
	t = d.t
	if not old:
		wave = int(d.wave)
		wave_wait = d.wave_wait
		hold_t = d.hold
	score = int(d.score)
	kills = int(d.kills)
	parts_off = int(d.off)
	hits = int(d.hits)
	fired = int(d.fired)
	scrap = int(d.scrap)
	damage_in = float(d.get("in", 0.0))
	cars_hit = int(d.get("cars", 0))
	air_kills = int(d.get("air", 0))
	point_i = clampi(int(d.get("point", 0)), 0, maxi(0, points.size() - 1))
	saved_once = bool(d.get("wind", false))
	for s in d.robots if not old else []:
		if not Data.ROBOTS.has(str(s.k)):
			continue
		var r := _spawn(str(s.k), Vector3(s.p[0], 0, s.p[2]), bool(s.get("cap", false)))
		r.base = float(s.p[1]) if Data.ROBOTS[r.kind].get("perch", false) else 0.0
		r.roof = int(s.get("roof", -1))
		r.pos.y = s.p[1] if not (r.body in ["worm", "hopper"]) else 0.0
		r.state = "walk"
		r.sleep = r.sleep and bool(s.get("sleep", false))
		r.hid = r.hid if r.sleep or r.deep > 0.0 else 0.0
		r.broods = int(s.get("broods", 0))
		r.yaw = s.yaw
		r.hp = float(s.hp)
		r.team = int(s.team)
		r.called = bool(s.called)
		if int(s.get("post", -1)) >= 0:
			r["post"] = int(s.post)
		for k in s.parts:
			if r.parts.has(k):
				r.parts[k].hp = float(s.parts[k])
				if r.parts[k].hp <= 0.0 and k != "core":
					_lose(r, k)
	map.aim_flow(pos)
	_ev.clear()
	return true

# ================================================================ the suit

func look(dx: float, dy: float) -> void:
	if wasp != null:                                 # you are flying the drone
		wasp.yaw = wrapf(wasp.yaw - dx, -PI, PI)
		wasp.pitch = clampf(wasp.pitch - dy, -1.4, 1.2)
		return
	yaw = wrapf(yaw - dx, -PI, PI)
	pitch = clampf(pitch - dy, -1.1, 1.25)

func eye() -> Vector3:
	return pos + Vector3(0, EYE, 0)

func forward() -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))

func right() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))

## Where the shots of an arm leave (0 right, 1 left).
func muzzle(i: int) -> Vector3:
	return eye() + forward() * 2.4 + right() * (0.95 if i == 0 else -0.95) + Vector3(0, -0.62, 0)

## A burst to the side (or forward when standing still). Runs robots over.
func dash() -> bool:
	if dash_t > 0.0 or energy < DASH_COST * 0.6 or over or wasp != null:
		return false
	var m := move if move.length() > 0.2 else Vector2(0, 1)
	dash_dir = (right() * m.x + Vector3(-sin(yaw), 0, -cos(yaw)) * m.y).normalized()
	dash_t = DASH_T
	energy = maxf(0.0, energy - DASH_COST)
	_ev.append({"e": "dash"})
	for s in shots:                                 # missiles lose you
		if s.team == 1 and s.kind == "missile":
			s.lost = true
	return true

func repair(k: float) -> void:
	hp = minf(hp_max, hp + hp_max * k)
	shield = shield_max
	heat = 0.0
	melted = false

func _suit(dt: float) -> void:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var busy := wasp != null or over_t > 0.0             # your eyes are somewhere else: the suit stands still
	var mv := move if not busy else Vector2.ZERO
	var fast := WALK * pace * (0.55 if wet else 1.0)
	running = sprint and mv.length() > 0.3 and energy > 1.0 and on_ground and not wet
	if running:
		fast *= SPRINT
		energy = maxf(0.0, energy - SPRINT_COST * dt)
	var want := (right() * mv.x + fwd * mv.y) * fast
	var grip := 9.0 if on_ground else 3.5
	vel.x = lerpf(vel.x, want.x, minf(1.0, grip * dt))
	vel.z = lerpf(vel.z, want.z, minf(1.0, grip * dt))
	jets = false
	var saver := 1.0 - 0.09 * int(kit.get("jets", 0))
	if jump and not over and not busy:
		if on_ground:
			vel.y = 8.5 * (1.0 + 0.6 * st.jump)
			on_ground = false
			_ev.append({"e": "jump"})
		elif fuel > 1.0:
			jets = true
			vel.y = minf(vel.y + 34.0 * dt, 9.5)
			fuel = maxf(0.0, fuel - JET_COST * saver * dt)
	vel.y -= GRAV * dt * (0.55 if jets else 1.0)
	var go := vel
	if dash_t > 0.0:
		dash_t -= dt
		go = dash_dir * DASH + Vector3(0, maxf(vel.y, 0.0), 0)
		vel.x = dash_dir.x * WALK
		vel.z = dash_dir.z * WALK
		_ram()
	var was := pos
	pos += go * dt
	pos = map.push_out(pos, R, TALL)
	if go.length() > 3.0 and pos.y < 4.0:             # lamps and dry trees give way
		var pi := map.post_at(pos + Vector3(0, 1.0, 0), 1.5)
		if pi >= 0:
			_push_post(pi, go)
	for r in robots:                                 # not through each other
		if r.state in ["dead", "drop"] or r.air:
			continue
		var gap: float = R + r.r
		var d := Vector3(pos.x - r.pos.x, 0, pos.z - r.pos.z)
		if d.length() < gap and absf(pos.y - r.pos.y) < 4.0 * r.size:
			var out := d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)
			pos = map.push_out(pos + out * (gap - d.length()), R, TALL)
	walked += Vector2(pos.x - was.x, pos.z - was.z).length()
	var floor_y := map.floor_at(pos.x, pos.z, was.y + 0.05)
	if kit.build.legs == "hover":
		floor_y = maxf(floor_y, 0.0)
	if pos.y <= floor_y:
		if not on_ground and vel.y < -6.0:
			_ev.append({"e": "land", "v": -vel.y})
		pos.y = floor_y if floor_y - pos.y < 1.0 else minf(floor_y, pos.y + 11.0 * dt)     # climbing out of the canal
		vel.y = 0.0
		on_ground = true
	elif pos.y > floor_y + 0.25:
		on_ground = false
	var in_ := pos.y < -0.6 and map.in_canal(pos.x, pos.z)
	if in_ and not wet:
		_ev.append({"e": "splash", "p": pos, "hot": map.hot})
	wet = in_
	if wet and map.hot:
		_burn_t += dt
		if _burn_t > 0.4:
			_burn_t = 0.0
			_hurt(6.0, pos)
	if on_ground:
		var v := Vector2(vel.x, vel.z).length()
		stride += v * dt / 4.4
		if stride >= 1.0:
			stride -= 1.0
			_ev.append({"e": "step", "v": v / WALK})
	if on_ground:
		for c in map.cars:
			if not c.flat and absf(c.p.x - pos.x) < 2.4 and absf(c.p.z - pos.z) < 2.4:
				c.flat = true
				cars_hit += 1
				_ev.append({"e": "crush", "c": c})
	shock = maxf(0.0, shock - dt)                        # a Coil has you: nothing charges
	energy = minf(run_max, energy + (0.0 if running or shock > 0.0 else 24.0 * (1.0 + st.charge)) * dt)
	fuel = minf(jet_max, fuel + (0.0 if jets or shock > 0.0 else (30.0 if on_ground else 7.0) * (1.0 + st.charge)) * dt)
	loud = maxf(0.0, loud - dt)
	lit = night and pos.y < 6.0 and map.posts.any(func(q): return q.k == "lamp" and not q.down and Vector2(q.p.x + sin(q.yaw) * 2.0 - pos.x, q.p.z + cos(q.yaw) * 2.0 - pos.z).length() < 5.0)
	quiet += dt
	if mod == "nano" and quiet > 2.0 and hp < hp_max:
		hp = minf(hp_max, hp + hp_max * 0.011 * dt)
	if medic_t > 0.0 and hp > 0.0:
		hp = minf(hp_max, hp + hp_max * 0.025 * dt)
	if quiet > 4.0 - 0.3 * int(kit.get("shield", 0)) and shield < shield_max:
		if shield <= 0.0:
			_ev.append({"e": "shield_up"})
		shield = minf(shield_max, shield + (12.0 + 3.0 * int(kit.get("shield", 0))) * (1.0 + st.charge) * dt)
	heat = maxf(0.0, heat - COOL * (1.0 + st.cool) * (2.4 if wet and not map.hot else 1.0) * (1.6 if melted else 1.0) * dt)
	if melted and heat < 25.0:
		melted = false
		_ev.append({"e": "cool"})

var _burn_t := 0.0

## Dashing into a robot hurts it, and throws light ones off their feet.
func _ram() -> void:
	for r in robots:
		if r.team == 0 or r.state in ["dead", "drop"] or r.rammed > 0.0:
			continue
		if Vector2(r.pos.x - pos.x, r.pos.z - pos.z).length() < R + r.r + 1.1 and absf(pos.y - r.pos.y) < 3.5 * r.size:
			r.rammed = 0.8
			_ev.append({"e": "ram", "p": r.pos + Vector3(0, 2, 0)})
			_harm(r, "core", (135.0 if mod == "ram" else 45.0) * (1.0 + st.ram), r.pos + Vector3(0, 2.4 * r.size, 0))
			if not r.boss:
				r.stun = 1.1
				r.push = dash_dir * 14.0
			dash_t = minf(dash_t, 0.05)

# ================================================================ our weapons

## What the cross lies on, and what the missiles want.
func _aim() -> void:
	var o := eye()
	var d := forward()
	var reach := 260.0
	aim_dist = map.ray(o, d, reach)
	aim_robot = null
	aim_part = ""
	for r in robots:
		if r.state == "dead" or r.team == 0:
			continue
		var c := middle(r)
		var to := c - o
		var along := to.dot(d)
		if along < -r.big or along - r.big > aim_dist or (to - d * along).length() > r.big:
			continue
		for k in r.parts:
			var p: Dictionary = r.parts[k]
			if p.hp <= 0.0 and k != "core":
				continue
			var q := _ball(o, d, spot(r, k), p.r)
			if q >= 0.0 and q < aim_dist:
				aim_dist = q
				aim_robot = r
				aim_part = k
	aim_at = o + d * aim_dist
	aim_box = map.solid_at(aim_at + d * 0.15) if aim_robot == null and aim_dist < 200.0 else -1
	if aim_robot != null and aim_robot.hid > 0.7 and aim_dist > 26.0:
		aim_robot = null                                 # you look right through it
	var best := 0.30
	locked = null
	jammed = false
	for r in robots:
		if r.team == 1 and r.state == "walk" and Data.ROBOTS[r.kind].get("jam", false) and r.pos.distance_to(pos) < 75.0:
			jammed = true
	for r in robots:
		if r.state == "dead" or r.team == 0 or not r.sees or r.hid > 0.5 or jammed:
			continue
		var to: Vector3 = middle(r) - o
		var a := d.angle_to(to)
		if a < best and to.length() < 190.0:
			best = a
			locked = r

static func _ball(o: Vector3, d: Vector3, c: Vector3, r: float) -> float:
	var m := o - c
	var b := m.dot(d)
	var k := m.dot(m) - r * r
	if k > 0.0 and b > 0.0:
		return -1.0
	var disc := b * b - k
	return maxf(0.0, -b - sqrt(disc)) if disc >= 0.0 else -1.0

## Where a shot of this arm should go: the cross, or the part right next to it when the guns help.
func _target() -> Vector3:
	if aim_robot != null or assist <= 0.0:
		return aim_at
	var o := eye()
	var d := forward()
	var best := assist
	var to := aim_at
	for r in robots:
		if r.state == "dead" or r.team == 0 or not r.sees:
			continue
		var c := middle(r)
		if d.angle_to(c - o) > assist + r.big / maxf(4.0, (c - o).length()):
			continue
		for k in r.parts:
			if r.parts[k].hp <= 0.0 and k != "core":
				continue
			var s := spot(r, k)
			var a: float = d.angle_to(s - o) - r.parts[k].r / maxf(3.0, (s - o).length())
			if a < best:
				best = a
				to = s
	return to

func _fire(dt: float) -> void:
	for i in 2:
		wait[i] = maxf(0.0, wait[i] - dt)
		var w: Dictionary = arms[i]
		if wait[i] <= 0.0:                               # the suit makes rounds while the arm rests
			ammo[i] = minf(ammo_max[i], ammo[i] + w.make * (0.5 if trigger[i] else 1.0) * dt)
		if not trigger[i] or melted or over or wasp != null or over_t > 0.0:
			continue
		if wait[i] > 0.0:
			continue
		var use: float = Data.DRINK * dt if w.kind in ["flame", "beam"] else (float(w.n) if w.kind == "missile" else 1.0)
		if ammo[i] < use:
			wait[i] = 0.5
			_ev.append({"e": "empty", "arm": i})
			continue
		ammo[i] -= use
		loud = 3.0
		var from := muzzle(i)
		match w.kind:
			"flame":
				heat += w.heat * dt
				_flame(from, w, dt)
			"beam":
				heat += w.heat * dt
				var to := _target()
				var b := _trace(eye(), (to - eye()).normalized(), w.reach, 0.05)
				_ev.append({"e": "beam", "from": from, "to": b.p, "arm": i})
				if b.r != null:
					_harm(b.r, b.part, w.dmg * dt * (1.0 + st.force), b.p)
				elif b.get("dome") != null:
					_hit_dome(b.dome, w.dmg * dt, b.p)
				else:
					_knock(map.solid_at(b.p + (to - eye()).normalized() * 0.15), w.dmg * dt * 0.5, to - eye())
			"rail":
				wait[i] = w.gap
				heat += w.heat
				fired += 1
				var d := (_target() - eye()).normalized()
				var end := eye() + d * map.ray(eye(), d, w.reach)
				var veil := _veil(eye(), d, end.distance_to(eye()))
				if veil.r != null:
					end = eye() + d * veil.d
					_hit_dome(veil.r, w.dmg, end)
				var far := end.distance_to(eye())
				if veil.r == null:
					_knock(map.solid_at(end + d * 0.15), w.dmg * 1.1, d)
				for m in int(minf(far, 90.0)):
					var pi := map.post_at(eye() + d * float(m))
					if pi >= 0:
						_hit_post(pi, 99.0, d)
				for r in robots.duplicate():
					if r.state == "dead" or r.team == 0:
						continue
					var h := _pierce(r, eye(), d, far)
					if h.part != "":
						hits += 1
						_harm(r, h.part, w.dmg * (1.0 + st.force), h.p)
				_ev.append({"e": "shot", "arm": i, "w": w, "from": from, "to": end})
			_:
				wait[i] = w.gap
				heat += w.heat
				fired += w.n
				var d := (_target() - from).normalized()
				if aim_dist < 5.0:
					d = forward()
				for k in w.n:
					var s: Dictionary = {"team": 0, "kind": w.kind, "p": from, "dmg": w.dmg * (1.0 + st.force), "blast": w.blast, "life": w.reach / w.speed, "arm": i, "limb": w.get("limb", 1.0)}
					var dd := d
					if w.kind == "missile":
						dd = (d + right() * (k - (w.n - 1) * 0.5) * (0.10 if w.n < 6 else 0.055) + Vector3(0, 0.16 + 0.05 * (k % 2), 0)).normalized()
						s.at = locked
						s.life = 6.0
						s.wait = (0.10 if w.n < 6 else 0.05) * k
					elif w.kind == "shell":
						var flat := Vector2(aim_at.x - from.x, aim_at.z - from.z).length()
						dd = (d + Vector3(0, 0.10 + clampf(flat / 230.0, 0.0, 0.6), 0)).normalized()
						s.life = 8.0
					else:
						dd = _spread(d, w.spread * (1.0 - minf(0.9, st.steady)))
					s.v = dd * w.speed
					shots.append(s)
				_ev.append({"e": "shot", "arm": i, "w": w, "from": from, "to": aim_at})
		if heat >= HOT:
			heat = HOT
			melted = true
			_ev.append({"e": "melt"})

func _spread(d: Vector3, a: float) -> Vector3:
	if a <= 0.0:
		return d
	var s := d.cross(Vector3.UP).normalized()
	var u := s.cross(d)
	var k := rng.randf() * TAU
	var m := sqrt(rng.randf()) * a
	return (d + s * cos(k) * m + u * sin(k) * m).normalized()

func _flame(from: Vector3, w: Dictionary, dt: float) -> void:
	var d := (_target() - from).normalized() if aim_dist > 4.0 else forward()
	_ev.append({"e": "flame", "from": from, "d": d, "reach": w.reach, "own": true})
	for r in robots.duplicate():
		if r.state == "dead" or r.team == 0:
			continue
		var to := middle(r) - from
		var l := to.length()
		if r.dome > 0.0 and from.distance_to(middle(r)) > DOME_R:
			if l < w.reach + DOME_R - 2.0 and d.angle_to(to) < 0.4:
				_hit_dome(r, w.dmg * dt, from + d * (l - DOME_R))
			continue
		if l > w.reach + r.r or d.angle_to(to) > w.spread + 1.4 * r.r / maxf(l, 1.0) or not map.sees(from, middle(r)):
			continue
		var k := "core"
		for part in r.parts:                          # fire takes what is nearest to the cross
			if part != "core" and r.parts[part].hp > 0.0 and d.angle_to(spot(r, part) - from) < d.angle_to(spot(r, k) - from):
				k = part
		_harm(r, k, w.dmg * dt * clampf(1.25 - l / w.reach * 0.6, 0.4, 1.0), spot(r, k))
		r.burn = 2.0

## The first thing of the other side on a straight line.
func _trace(o: Vector3, d: Vector3, reach: float, fat: float = 0.0) -> Dictionary:
	var far := map.ray(o, d, reach)
	var out := {"r": null, "part": "", "p": o + d * far}
	var veil := _veil(o, d, far)
	if veil.r != null:
		far = veil.d
		out = {"r": null, "part": "", "p": o + d * far, "dome": veil.r}
	for r in robots:
		if r.state == "dead" or r.team == 0:
			continue
		var h := _pierce(r, o, d, far, fat)
		if h.part != "":
			far = h.d
			out = {"r": r, "part": h.part, "p": h.p}
	return out

## The nearest bubble of an Umbrella that a line enters from outside.
func _veil(o: Vector3, d: Vector3, far: float) -> Dictionary:
	var out := {"r": null, "d": far}
	for r in robots:
		if r.dome <= 0.0 or r.state != "walk":
			continue
		var c := middle(r)
		if o.distance_to(c) <= DOME_R:
			continue
		var q := _ball(o, d, c, DOME_R)
		if q >= 0.0 and q < out.d:
			out = {"r": r, "d": q}
	return out

func _hit_dome(r: Dictionary, d: float, at: Vector3) -> void:
	if d <= 0.0 or r.dome <= 0.0:
		return
	r.dome -= d
	r.dome_t = 0.0
	_ev.append({"e": "dome", "r": r, "p": at, "d": d})
	if r.dome <= 0.0:
		r.dome = 0.0
		_ev.append({"e": "dome_down", "r": r, "p": middle(r)})

## Which part of r a line meets first.
func _pierce(r: Dictionary, o: Vector3, d: Vector3, far: float, fat: float = 0.0) -> Dictionary:
	var out := {"part": "", "p": Vector3.ZERO, "d": far}
	var to := middle(r) - o
	var along := to.dot(d)
	if along < -r.big or along - r.big > far or (to - d * along).length() > r.big + fat:
		return out
	for k in r.parts:
		if r.parts[k].hp <= 0.0 and k != "core":
			continue
		var q := _ball(o, d, spot(r, k), r.parts[k].r + fat)
		if q >= 0.0 and q < out.d:
			out = {"part": k, "p": o + d * q, "d": q}
	return out

# ================================================================ robots

func _spawn(kind: String, at: Vector3, cap: bool = false) -> Dictionary:
	var k: Dictionary = Data.ROBOTS[kind]
	_uid += 1
	var size: float = k.size * (1.2 if cap else 1.0)
	var full: float = k.hp * (Data.TOUGH[level] if kind != "beacon" else 1.0) * (1.7 if cap else 1.0)
	if kind == "beacon":
		full *= 1.0 + 0.17 * zone                       # what comes gets heavier too
	elif mission < 0:
		full *= 1.0 + 0.03 * maxi(wave, 0)
	elif kind == "ace":
		full *= 1.0 + 0.25 * maxi(zone - 1, 0)    # it keeps up with your weapons
	var parts := {}
	for id in Data.BODIES[k.body]:
		var b: Array = Data.BODIES[k.body][id]
		var h: float = full * b[2]
		parts[id] = {"c": b[0] * size, "r": b[1] * size, "hp": h, "max": h, "k": b[3]}
	if k.has("shield"):
		parts["plate"] = {"c": Vector3(0, 2.2, -1.35) * size, "r": 1.35 * size, "hp": k.shield * Data.TOUGH[level], "max": k.shield * Data.TOUGH[level], "k": 0.0}
	if k.get("reactor", false):
		parts["reactor"] = {"c": Vector3(0, 3.0, 1.0) * size, "r": 0.52 * size, "hp": full * 0.22, "max": full * 0.22, "k": 1.9}
	var big := 0.0
	var mid: Vector3 = parts.core.c
	for id in parts:
		big = maxf(big, mid.distance_to(parts[id].c) + parts[id].r)
	var r := {"id": _uid, "kind": kind, "body": k.body, "size": size, "team": 1, "pos": at, "yaw": rng.randf() * TAU, "hp": full, "max": full, "parts": parts, "r": (1.2 if k.body == "biped" else 1.35) * size, "big": big,
		"state": "drop", "v": Vector3.ZERO, "push": Vector3.ZERO, "cd": rng.randf_range(1.0, 2.6), "act": "", "act_t": 0.0, "act_n": 0, "turn_no": 0, "side": 1.0 if rng.randf() < 0.5 else -1.0, "side_t": rng.randf_range(1.0, 3.0),
		"sees": false, "stun": 0.0, "burn": 0.0, "rammed": 0.0, "slow": 1.0, "blind": false, "boss": bool(k.get("boss", false)), "called": false, "hit_t": 9.0, "aim": Vector3.ZERO, "fly": 9.0 + rng.randf() * 6.0, "walk": 0.0, "at_beacon": rng.randf() < 0.65, "dead_t": 0.0,
		"cap": cap, "deep": 0.0, "sleep": false, "broods": 0, "from": at, "span": 1.0, "holds": -1, "air": k.body in ["drone", "flyer"] or k.has("fly"), "base": 0.0, "roof": -1, "hid": 0.0, "dome": float(k.get("dome", 0.0)) * Data.TOUGH[level], "dome_max": float(k.get("dome", 0.0)) * Data.TOUGH[level], "dome_t": 0.0, "mend": null, "on_t": 0.0, "lost": 0.0}
	if k.body == "tank":
		r.parts.reactor.c = Vector3(0, 1.9, 1.75) * size
	if kind == "hive":
		r.parts.reactor.c = Vector3(0, 2.15, 1.05) * size
	if k.has("fly"):
		r.fly = k.fly + rng.randf() * 4.0
	if k.body == "flyer":
		r.fly = 17.0 + rng.randf() * 5.0
	if k.get("perch", false) and mission > -2:
		_perch(r)
	r.pos.y = (75.0 + rng.randf() * 25.0 if not r.air else 40.0) + r.base
	if k.get("dig", false) or k.get("sleep", false):     # these do not come out of the sky
		r.pos.y = 0.0
		r.state = "walk"
		r.hid = 1.0
		r.deep = 1.0 if k.get("dig", false) else 0.0
		r.sleep = k.get("sleep", false)
	robots.append(r)
	_ev.append({"e": "spawn", "r": r})
	return r

## A roof with a good view of you.
func _perch(r: Dictionary) -> void:
	var best := -1.0
	for i in map.boxes.size():
		var b: Dictionary = map.boxes[i]
		if b.gone or b.a.y > 1.0 or not (b.k in ["tower", "low", "block", "rock", "crate"]) or b.b.y < 5.5 or b.b.y > 21.0:
			continue
		var c := Vector3((b.a.x + b.b.x) * 0.5, b.b.y, (b.a.z + b.b.z) * 0.5)
		var d := Vector2(c.x - pos.x, c.z - pos.z).length()
		if d < 35.0 or d > 105.0 or robots.any(func(o): return o.roof == i and o.state != "dead"):
			continue
		var k := rng.randf() + (0.8 if map.sees(c + Vector3(0, 3, 0), eye()) else 0.0) - d * 0.004
		if k > best:
			best = k
			r.roof = i
			var to := Vector2(pos.x - c.x, pos.z - c.z).normalized()
			var half := Vector2(b.b.x - b.a.x, b.b.z - b.a.z) * 0.5 - Vector2(1.6, 1.6)
			r.pos.x = c.x + clampf(to.x * 30.0, -maxf(half.x, 0.0), maxf(half.x, 0.0))
			r.pos.z = c.z + clampf(to.y * 30.0, -maxf(half.y, 0.0), maxf(half.y, 0.0))
			r.base = b.b.y

## A Roofjack that has not seen you for a while leaps: to a roof with a view, or down into the street. (Without this a
## mission could wait for ever for one that nobody finds.)
func _leap(r: Dictionary) -> void:
	r.lost = 0.0
	var was: int = r.roof
	r.roof = -1
	r.base = 0.0
	_perch(r)
	if r.roof < 0 or r.roof == was or not map.sees(Vector3(r.pos.x, r.base + 3.0, r.pos.z), eye()):
		r.roof = -1
		r.base = 0.0
		var p := map.open_spot(Vector3(pos.x, 0, pos.z), 26.0, 60.0, rng)
		r.pos.x = p.x
		r.pos.z = p.z
	r.pos.y = r.base + 34.0
	r.state = "drop"
	r.act = ""

func middle(r: Dictionary) -> Vector3:
	return r.pos + r.parts.core.c.rotated(Vector3.UP, r.yaw)

func spot(r: Dictionary, part: String) -> Vector3:
	return r.pos + r.parts[part].c.rotated(Vector3.UP, r.yaw)

func alive() -> int:
	var n := 0
	for r in robots:
		if r.team == 1 and r.state != "dead" and not r.has("post"):
			n += 1
	return n

func beacon():
	for r in robots:
		if r.kind in ["beacon", "hauler"] and r.state != "dead":
			return r
	return null

func cores_left() -> int:
	var n := 0
	for r in robots:
		if r.kind == "core" and r.state != "dead":
			n += 1
	return n

func boss():
	for r in robots:
		if r.boss and r.state != "dead" and r.state != "drop":
			return r
	return null

func _harm(r: Dictionary, part: String, d: float, at: Vector3) -> void:
	if r.state == "dead" or r.team == 0:
		return
	var p: Dictionary = r.parts[part]
	var front: float = Data.ROBOTS[r.kind].get("front", 1.0)
	if front < 1.0 and part != "head" and part != "reactor" and (at - r.pos).rotated(Vector3.UP, -r.yaw).z < -0.4:
		d *= front
	if part != "core":
		d *= 1.0 + st.limb
		var took := minf(d, maxf(p.hp, 0.0))
		p.hp -= d
		r.hp -= took * p.k
	else:
		r.hp -= d
	r.hit_t = 0.0
	_ev.append({"e": "hit", "r": r, "part": part, "p": at, "d": d, "crit": p.k > 1.3})
	if part != "core" and p.hp <= 0.0 and r.hp > 0.0:
		_lose(r, part)
		parts_off += 1
		score += 15
		_ev.append({"e": "break", "r": r, "part": part, "p": spot(r, part)})
		if part == "reactor":
			r.hp -= r.max * 0.16
			r.stun = 2.6
			_ev.append({"e": "boom", "p": spot(r, part), "r": 5.0})
	if r.hp <= 0.0:
		_kill(r)

## What a robot can no longer do without this part.
func _lose(r: Dictionary, part: String) -> void:
	r.parts[part].hp = 0.0
	if r.air and r.body == "biped" and part.begins_with("leg"):      # a Jet Trooper without one of its jets
		r.air = false
		r.act = ""
		if r.pos.y > 1.0:
			r.state = "drop"
			_ev.append({"e": "crash", "r": r, "p": r.pos})
	match part:
		"head":
			r.blind = true
		"leg_l", "leg_r":
			var gone := 0
			for k in ["leg_l", "leg_r"]:
				gone += 1 if r.parts.has(k) and r.parts[k].hp <= 0.0 else 0
			r.slow = 0.55 if gone == 1 else 0.22
			if not r.boss:
				r.stun = maxf(r.stun, 0.8)

func gone(r: Dictionary, part: String) -> bool:
	return r.parts.has(part) and r.parts[part].hp <= 0.0

func _kill(r: Dictionary) -> void:
	r.hp = 0.0
	r.state = "dead"
	r.dead_t = 0.0
	kills += 1
	if not on_ground:
		air_kills += 1
	if mod == "siphon":
		shield = minf(shield_max, shield + 18.0)
	streak = streak + 1 if streak_t > 0.0 else 1
	streak_t = 6.0
	var more := 2.5 if r.cap else 1.0
	var pay := int(Data.ROBOTS[r.kind].pay * more * (1.0 + 0.1 * mini(streak - 1, 10)))
	score += pay
	scrap += int(Data.ROBOTS[r.kind].pay * more * (Data.SCRAP if mission >= 0 else Data.SCRAP_SURVIVAL))
	_ev.append({"e": "kill", "r": r, "pay": pay, "p": middle(r)})
	_blast(middle(r), 6.5 if r.kind in ["core", "roller"] else 3.0 * r.size, 60.0 if r.kind in ["core", "roller"] else 14.0, r)
	var at := Vector3(r.pos.x, map.floor_at(r.pos.x, r.pos.z, 1.0), r.pos.z)
	if r.boss or r.cap or hp < hp_max * 0.75 and rng.randf() < 0.34 and r.kind != "mite" or r.kind == "brute":
		drops.append({"p": at, "t": 26.0})
	elif mission > -2 and (rng.randf() < 0.13 or minf(ammo[0] / ammo_max[0], ammo[1] / ammo_max[1]) < 0.25 and rng.randf() < 0.4):
		drops.append({"p": at, "t": 26.0, "k": "ammo"})

## An explosion that hurts robots (ours) or everybody (a reactor).
func _blast(p: Vector3, rad: float, dmg: float, but = null) -> void:
	for r in robots.duplicate():
		if r == but or r.state == "dead" or r.team == 0:
			continue
		var d := maxf(0.0, middle(r).distance_to(p) - r.r)
		if d < rad:
			var k := "core"
			var near := 99.0
			for id in r.parts:
				if r.parts[id].hp > 0.0 or id == "core":
					var q := spot(r, id).distance_to(p)
					if q < near:
						near = q
						k = id
			_harm(r, k, dmg * (1.0 - 0.6 * d / rad), p)
	if but != null and but.kind == "core":
		var d2 := eye().distance_to(p)
		if d2 < rad + 2.0:
			_hurt(18.0, p)

func _hurt(d: float, from: Vector3) -> void:
	if over:
		return
	d *= Data.HURT[level] * (0.5 if wasp != null or over_t > 0.0 else 1.0)
	if mission < 0:
		d *= 1.0 + 0.02 * maxi(wave, 0)
	quiet = 0.0
	var on_shield := shield > 0.0
	var took := minf(shield, d)
	shield -= took
	if on_shield and shield <= 0.0:
		_ev.append({"e": "shield_down"})
	hp -= d - took
	damage_in += d
	_ev.append({"e": "hurt", "d": d, "from": from, "shield": took >= d})
	if hp <= 0.0 and mod == "wind" and not saved_once:
		saved_once = true
		hp = hp_max * 0.3
		shield = shield_max
		_ev.append({"e": "wind"})
	if hp <= 0.0:
		hp = 0.0
		_down()

## The armor is gone.
func _down() -> void:
	_end(false, "down")

# ---------------------------------------------------------------- what robots do

func _prey(r: Dictionary) -> Vector3:
	var b = beacon()
	if decoy != null and r.pos.distance_to(decoy.p) < 80.0:
		return decoy.p + Vector3(0, 3.0, 0)
	if b != null and r.at_beacon and r.pos.distance_to(pos) > 14.0:
		return b.pos + Vector3(0, 2.4, 0)
	return eye() - Vector3(0, 0.9, 0)

func _robot(r: Dictionary, dt: float) -> void:
	r.hit_t += dt
	r.rammed = maxf(0.0, r.rammed - dt)
	if r.state == "dead":
		r.dead_t += dt
		if (r.air or r.body == "hopper") and r.pos.y > 0.4:
			r.pos.y = maxf(0.4, r.pos.y - (6.0 + r.dead_t * 22.0) * dt)
			if r.pos.y <= 0.4:
				_ev.append({"e": "boom", "p": r.pos, "r": 2.0})
		return
	if r.state == "drop":
		var floor_y: float = r.base if not r.air else r.fly
		r.pos.y -= (52.0 if not r.air else 16.0) * dt
		if r.pos.y <= floor_y:
			r.pos.y = floor_y
			r.state = "walk"
			if not r.air:
				_ev.append({"e": "arrive", "p": r.pos, "size": r.size})
				if r.boss and pos.distance_to(r.pos) < 60.0:
					waves_out.append({"p": r.pos, "r": 2.0, "dmg": 8.0, "hit": false, "far": 24.0})
		return
	if r.kind == "hauler":
		_haul(r, dt)
		return
	if r.team == 0 or r.kind == "core" or _guard(r):
		return
	if r.dome_max > 0.0:
		r.dome_t += dt
		if r.dome_t > 6.0 and r.dome < r.dome_max:
			r.dome = minf(r.dome_max, r.dome + r.dome_max * 0.35 * dt)
	if Data.ROBOTS[r.kind].get("hide", false):
		r.hid = move_toward(r.hid, 1.0 if r.act == "" and r.hit_t > 1.2 and r.stun <= 0.0 and r.burn <= 0.0 and r.pos.distance_to(pos) > 7.0 else 0.0, 2.2 * dt)
	if r.roof >= 0 and map.boxes[r.roof].gone:           # its house is not there any more
		r.roof = -1
		r.base = 0.0
		_squash(r, 999.0)
		if r.state == "dead":
			r.pos.y = 0.0
			return
	if r.sleep:
		_sleeper(r, dt)
		return
	if r.act == "leap":                                  # in the air nothing stops it
		_leaping(r, dt)
		return
	if r.burn > 0.0:
		r.burn -= dt
		_harm(r, "core", 5.0 * dt, middle(r))
		if r.state == "dead":
			return
	if r.push.length() > 0.5:
		r.pos = map.push_out(r.pos + r.push * dt, r.r, 4.0 * r.size)
		r.push *= maxf(0.0, 1.0 - 5.0 * dt)
	if r.stun > 0.0:
		r.stun -= dt
		r.act = ""
		return
	var k: Dictionary = Data.ROBOTS[r.kind]
	var goal := _prey(r)
	var to: Vector3 = goal - r.pos
	to.y = 0.0
	var d := to.length()
	if r.body == "worm":
		_dig(r, k, goal, d, dt)
		return
	var dir := to / maxf(d, 0.01)
	if (_slow + r.id) % 12 == 0:
		r.sees = map.sees(middle(r) + Vector3(0, 0.8 * r.size, 0), eye())
		if r.sees and night and loud <= 0.0 and not lit and d > DARK:
			r.sees = false
		if not r.sees and d < 30.0:                      # face to face under a pipe
			r.sees = map.sees(r.pos + Vector3(0, 2.2, 0), pos + Vector3(0, 2.2, 0))
	if k.get("perch", false) and mission > -2 and inside:
		r.lost = 0.0 if r.sees else r.lost + dt
		if r.lost > 13.0 and r.act == "":
			_leap(r)
			return
	var turn: float = k.turn * (1.0 if not r.act == "lance" else 0.65)
	if r.on_t <= 0.0 and not (r.act == "charge" and r.act_t < 1.0) and not (r.act == "lance" and r.act_t < 0.32):
		r.yaw += clampf(wrapf(atan2(-dir.x, -dir.z) - r.yaw, -PI, PI), -turn * dt, turn * dt)
	var facing := absf(wrapf(atan2(-dir.x, -dir.z) - r.yaw, -PI, PI))
	# half down: a boss calls for help once and gets angry
	if r.boss and not r.called and r.hp < r.max * 0.5:
		r.called = true
		for id in k.get("call", {}):
			for i in int(k.call[id]):
				_spawn(id, map.open_spot(pos, 26.0, 60.0, rng))
		_ev.append({"e": "rage", "r": r})
	var speed: float = k.speed * r.slow
	var go := Vector3.ZERO
	if k.gun == "mend":
		_mend(r, k, dt)
	if r.act == "":
		r.side_t -= dt
		if r.side_t <= 0.0:
			r.side_t = rng.randf_range(1.4, 3.6)
			r.side = -r.side
		if r.body == "flyer":                            # over your head and on, a wide turn, and back
			r.side_t = maxf(r.side_t, 0.0) if d < 60.0 else 0.0
			if d < 14.0:
				r.on_t = 2.6
			r.on_t = maxf(0.0, r.on_t - dt)
			go = Vector3(-sin(r.yaw), 0, -cos(r.yaw))
		elif r.air:
			go = dir * (1.0 if d > k.far else (-1.0 if d < k.near else 0.0)) + Vector3(dir.z, 0, -dir.x) * r.side * 0.8
		elif not r.sees and not (r.at_beacon and beacon() != null) or d > k.far or absf(map.canal) < Map.HALF and (r.pos.z > map.canal) != (goal.z > map.canal) and d > 9.0 and k.gun in ["bite", "boom", "scatter", "boss", "ram", "arc"]:
			go = map.way(r.pos) if not (r.at_beacon and beacon() != null) else dir
			if r.at_beacon and spec.type == "escort" and d > 45.0:
				go = map.way(r.pos)
			if go == Vector3.ZERO:
				go = dir
		elif d < k.near:
			go = -dir * 0.7 + Vector3(dir.z, 0, -dir.x) * r.side * 0.4
		elif not (k.gun in ["bite", "boom", "ram"]):
			go = Vector3(dir.z, 0, -dir.x) * r.side * 0.55
		else:
			go = dir
		r.cd -= dt * (1.35 if r.called else 1.0)
		if r.cd <= 0.0 and (facing < 0.5 or k.gun in ["mortar", "bombs", "boom", "leap", "hive"]) and speed >= 0.0:
			_start(r, k, d)
	else:
		go = _act(r, k, d, dir, dt)
	for o in robots:                                  # elbow room
		if o == r or o.state in ["dead", "drop"] or o.air != r.air or r.roof >= 0 or o.deep > 0.5 or o.act == "leap":
			continue
		var a: Vector3 = r.pos - o.pos
		a.y = 0.0
		var gap: float = r.r + o.r + 0.6
		if a.length() < gap and a.length() > 0.01:
			go += a.normalized() * (gap - a.length())
	var want := go.limit_length(3.6) * speed if r.act == "charge" else go.limit_length(1.0) * speed
	r.v = r.v.lerp(want, minf(1.0, 6.0 * dt))
	if speed > 0.0:
		var stood: Vector3 = r.pos
		var slow := 1.0
		if not r.air and r.size < 1.6 and map.floor_at(r.pos.x, r.pos.z, 0.0) > 0.4:
			slow = 0.4                                   # climbing over a log
		r.pos += Vector3(r.v.x, 0, r.v.z) * dt * slow
		if r.air:
			r.pos.x = clampf(r.pos.x, -Map.HALF + 8.0, Map.HALF - 8.0)
			r.pos.z = clampf(r.pos.z, -Map.HALF + 8.0, Map.HALF - 8.0)
			var high: float = r.fly
			for b in [map.floor_at(r.pos.x, r.pos.z, 90.0), map.floor_at(r.pos.x + r.v.x, r.pos.z + r.v.z, 90.0)]:
				high = maxf(high, b + 3.0)
			r.pos.y = lerpf(r.pos.y, minf(high, 46.0), 1.8 * dt)
		else:
			r.pos = map.dry(stood, map.push_out(r.pos, minf(r.r, 2.6), 4.0 * r.size))
			if r.size > 1.4 and r.v.length() > 1.0:
				var pi := map.post_at(r.pos + Vector3(0, 1, 0), 1.7)
				if pi >= 0:
					_push_post(pi, r.v)
	r.walk += r.v.length() * dt

func _busy() -> int:
	var n := 0
	for r in robots:
		if r.act != "" and r.state != "dead":
			n += 1
	return n

## Chooses the next attack.
func _start(r: Dictionary, k: Dictionary, d: float) -> void:
	var gun: String = k.gun
	var near_beacon: bool = r.at_beacon and beacon() != null
	if gun in ["", "mend"]:
		r.cd = 2.0
		return
	if gun == "boom":
		if d < 4.6:
			_begin(r, "boom", 0.55)
			_ev.append({"e": "charge_up", "r": r})
		return
	if gun == "bombs":
		if d < 26.0 and r.on_t <= 0.0:
			_begin(r, "bombs", 0.10)
			r.act_n = 6
		else:
			r.cd = 0.2
		return
	if gun == "mortar" and d < k.far * 1.4 and _busy() < Data.SHOOTERS[level] + 1:
		_begin(r, "mortar", 0.8)
		r.act_n = 3
		_ev.append({"e": "warn", "r": r})
		return
	if gun == "bite":
		if d < 4.2 * r.size + 1.0:
			_begin(r, "bite", 0.35)
		return
	if gun == "ram":                                     # a Wreck: runs you down, or snaps with its hood
		if d < 5.0:
			_begin(r, "bite", 0.4)
		elif d < 34.0 and r.sees:
			_begin(r, "charge", 1.7)
			_ev.append({"e": "warn", "r": r})
		return
	if gun == "leap":
		if d < 66.0 and r.slow >= 1.0:
			_begin(r, "crouch", 0.65)
			r.aim = map.open_spot(goal_of(r) + Vector3(vel.x, 0, vel.z) * 0.6, 0.0, 5.0, rng)
			r.on_t = 0.0
		elif d < 6.0:
			_begin(r, "bite", 0.4)
		return
	if gun == "arc":
		if d < 17.0 and r.sees:
			_begin(r, "arc", 2.3)
			_ev.append({"e": "charge_up", "r": r})
		return
	if gun == "hive":
		if d < 95.0 and r.broods < 5 and not gone(r, "reactor") and _mites() < 7:
			_begin(r, "brood", 1.0)
			_ev.append({"e": "warn", "r": r})
			return
		gun = "burst"
	if gun == "hurl" and d < k.far * 1.3 and not (gone(r, "arm_r") and gone(r, "arm_l")) and _busy() < Data.SHOOTERS[level] + 1:
		_begin(r, "hurl", 1.5)
		r.holds = 3                                      # a lump of the street, or a car that stands near
		for c in map.cars:
			if not c.flat and Vector2(c.p.x - r.pos.x, c.p.z - r.pos.z).length() < 13.0:
				c.flat = true
				r.holds = c.k
				_ev.append({"e": "taken", "c": c})
				break
		_ev.append({"e": "warn", "r": r})
		return
	if not r.sees and not near_beacon:
		r.cd = 0.3
		return
	if d > k.far * 1.35 and not r.boss or not r.boss and _busy() >= Data.SHOOTERS[level]:
		r.cd = 0.4
		return
	if gun in ["boss", "ace"]:
		var acts: Array = k.acts
		gun = acts[r.turn_no % acts.size()]
		r.turn_no += 1
		if gun in ["flame", "stomp"] and d > 26.0:
			gun = "burst" if d < 60.0 else "missiles"
	elif gone(r, "arm_r"):
		if d < 5.0 * r.size:
			_begin(r, "bite", 0.5)
		else:
			r.cd = 0.5
		return
	match gun:
		"cannon":
			_begin(r, "cannon", 1.0)
			_ev.append({"e": "charge_up", "r": r})
		"burst":
			_begin(r, "burst", 0.45)
			r.act_n = 4 if not r.boss else 9
		"scatter":
			_begin(r, "scatter", 0.6)
		"lance":
			_begin(r, "lance", 1.5 if not r.boss else 1.25)
			_ev.append({"e": "charge_up", "r": r})
		"missiles":
			_begin(r, "missiles", 0.7)
			r.act_n = 4 if not r.boss else 5
		"stomp":
			_begin(r, "stomp", 0.9)
			_ev.append({"e": "warn", "r": r})
		"charge":
			_begin(r, "charge", 1.9)
			_ev.append({"e": "warn", "r": r})
		"flame":
			_begin(r, "flame", 2.4)
		"dash":
			_begin(r, "dash", 0.45)
			r.side = -r.side

func _begin(r: Dictionary, act: String, secs: float) -> void:
	r.act = act
	r.act_t = secs
	r.aim = _prey(r)

func _done(r: Dictionary) -> void:
	r.act = ""
	r.cd = Data.ROBOTS[r.kind].gap * rng.randf_range(0.8, 1.25) * (1.4 if r.blind else 1.0) * (0.78 if captain() != null else 1.0)

## The leader of this wave, while it stands.
func captain():
	for r in robots:
		if r.cap and r.state != "dead":
			return r
	return null

func _mites() -> int:
	var n := 0
	for r in robots:
		if r.kind == "mite" and r.state != "dead":
			n += 1
	return n

## Where the feet of its prey are.
func goal_of(r: Dictionary) -> Vector3:
	var g := _prey(r)
	return Vector3(g.x, 0, g.z)

# ---------------------------------------------------------------- the machines of pack 6 that do not just walk

## A Wreck lies there like any other car until you are close, hit it, or nobody else is left.
func _sleeper(r: Dictionary, dt: float) -> void:
	r.lost += dt
	var alone := true
	for o in robots:
		if o.team == 1 and o != r and o.state != "dead" and not o.sleep and o.kind != "core" and not o.has("post"):
			alone = false
			break
	if Vector2(pos.x - r.pos.x, pos.z - r.pos.z).length() < 17.0 or r.hit_t < 0.4 or alone and r.lost > 4.0 or r.lost > (14.0 if beacon() != null else 45.0):
		r.sleep = false
		r.hid = 0.0
		r.lost = 0.0
		_begin(r, "wake", 0.9)
		_ev.append({"e": "wake", "r": r, "p": r.pos})

## A Leaper on its way over the houses: it comes down on the ring.
func _leaping(r: Dictionary, dt: float) -> void:
	r.act_t -= dt
	var k: float = clampf(1.0 - r.act_t / r.span, 0.0, 1.0)
	var was: Vector3 = r.pos
	r.pos = (r.from as Vector3).lerp(r.aim, k)
	r.pos.y = r.on_t * 4.0 * k * (1.0 - k)
	r.v = (r.pos - was) / maxf(dt, 0.001)
	r.yaw = lerp_angle(r.yaw, atan2(-(r.aim.x - r.from.x), -(r.aim.z - r.from.z)), minf(1.0, 8.0 * dt))
	if k < 1.0:
		return
	r.pos.y = 0.0
	r.on_t = 0.0
	r.v = Vector3.ZERO
	_ev.append({"e": "arrive", "p": r.pos, "size": r.size})
	var far := Vector2(pos.x - r.pos.x, pos.z - r.pos.z).length()
	if far < 5.0 and pos.y < 3.0:
		_hurt(Data.ROBOTS[r.kind].dmg * (1.25 if r.cap else 1.0), r.pos)
		vel += (pos - r.pos).normalized() * 9.0
	var b = beacon()
	if b != null and b.pos.distance_to(r.pos) < 6.5:
		_hit_beacon(b, Data.ROBOTS[r.kind].dmg)
	_done(r)

## A Digger: under the street towards you, up through it beside you, a while above, and down again. Under the ground nothing
## reaches it; act "" = on its way, "rise" = the ground shakes at r.aim, "up" = it stands there and spits, "dive".
func _dig(r: Dictionary, k: Dictionary, goal: Vector3, d: float, dt: float) -> void:
	var face := func(speed: float):
		r.yaw += clampf(wrapf(atan2(-(goal.x - r.pos.x), -(goal.z - r.pos.z)) - r.yaw, -PI, PI), -speed * dt, speed * dt)
	r.act_t -= dt
	r.cd -= dt
	match str(r.act):
		"", "wake":
			r.act = ""
			r.deep = minf(1.0, r.deep + 1.7 * dt)
			r.lost += dt
			if r.deep >= 1.0:
				if d > 9.0:
					var by: Vector3 = Vector3(goal.x - r.pos.x, 0, goal.z - r.pos.z).normalized() * float(k.speed) * dt
					r.pos += by
					r.v = by / maxf(dt, 0.001)
				if r.cd <= 0.0 and d < 24.0:
					r.aim = map.open_spot(Vector3(goal.x, 0, goal.z), 6.0, 13.0, rng)
					r.act = "rise"
					r.act_t = 1.15
					_ev.append({"e": "rumble", "r": r, "p": r.aim})
		"rise":
			r.pos.x = lerpf(r.pos.x, r.aim.x, minf(1.0, 5.0 * dt))
			r.pos.z = lerpf(r.pos.z, r.aim.z, minf(1.0, 5.0 * dt))
			face.call(9.0)
			if r.act_t <= 0.0:
				r.pos.x = r.aim.x
				r.pos.z = r.aim.z
				r.act = "up"
				r.act_t = 5.2
				r.turn_no = 0
				r.lost = r.hp
				r.v = Vector3.ZERO
				_ev.append({"e": "erupt", "r": r, "p": r.pos})
				var far := Vector2(pos.x - r.pos.x, pos.z - r.pos.z).length()
				if far < 5.2 and pos.y < 3.5:
					_hurt(k.dmg, r.pos)
					vel += (pos - r.pos).normalized() * 10.0 + Vector3(0, 7, 0)
					on_ground = false
				var b = beacon()
				if b != null and b.pos.distance_to(r.pos) < 7.0:
					_hit_beacon(b, k.dmg)
				_shake_walls(r.pos, 5.0, 40.0, Vector3.ZERO)
		"up":
			r.deep = maxf(0.0, r.deep - 6.0 * dt)
			face.call(k.turn)
			if (_slow + r.id) % 12 == 0:
				r.sees = map.sees(middle(r) + Vector3(0, 1.0, 0), eye())
			if r.act_t < 4.2 - 1.15 * r.turn_no and r.turn_no < 3:       # three mouthfuls of hot stones
				r.turn_no += 1
				if (r.sees or r.at_beacon and beacon() != null) and d < 48.0:
					for i in 5:
						_throw(r, "bolt", barrel(r), goal, 40.0, 5.0, 0.075)
					_ev.append({"e": "robot_shot", "r": r, "p": barrel(r), "big": true})
			if r.act_t <= 0.0 or r.lost - r.hp > r.max * 0.5:
				r.act = "dive"
				r.act_t = 0.7
				_ev.append({"e": "dive", "r": r, "p": r.pos})
		"dive":
			r.deep = minf(1.0, r.deep + 1.7 * dt)
			if r.act_t <= 0.0:
				r.act = ""
				r.cd = k.gap * rng.randf_range(0.8, 1.6) + 1.2
	r.hid = 1.0 if r.deep > 0.6 else 0.0
	r.pos.y = -4.8 * r.size * r.deep
	r.walk += dt * 6.0

## Where robot shots come from.
func barrel(r: Dictionary, arm: String = "arm_r") -> Vector3:
	var k := arm if r.parts.has(arm) and r.parts[arm].hp > 0.0 else "core"
	if r.body in ["turret", "crab", "drone", "mast", "flyer", "hopper", "worm", "car"]:
		k = "head" if r.parts.head.hp > 0.0 else "core"
	return spot(r, k) + Vector3(-sin(r.yaw), 0, -cos(r.yaw)) * (r.parts[k].r + 0.7 * r.size)

func _throw(r: Dictionary, kind: String, from: Vector3, at: Vector3, speed: float, dmg: float, miss: float, blast: float = 0.0) -> void:
	var d := (at - from).normalized()
	shots.append({"team": 1, "kind": kind, "p": from, "v": _spread(d, miss * (3.0 if r.blind else 1.0)) * speed, "dmg": dmg * (1.25 if r.cap else 1.0), "blast": blast, "life": 6.0, "lost": r.at_beacon and beacon() != null or mod == "jammer" and kind == "missile" and rng.randf() < 0.55, "arm": 0})

## One attack goes on; returns where the robot wants to walk meanwhile.
func _act(r: Dictionary, k: Dictionary, d: float, dir: Vector3, dt: float) -> Vector3:
	r.act_t -= dt
	var goal := _prey(r)
	var side: Vector3 = Vector3(dir.z, 0, -dir.x) * float(r.side)
	match r.act:
		"boom":
			if r.act_t <= 0.0:
				var at := middle(r)
				_ev.append({"e": "boom", "p": at, "r": 6.5})
				var far := maxf(0.0, (pos + Vector3(0, 2.0, 0)).distance_to(at) - 1.8)
				if far < 6.5:
					_hurt(k.dmg * (1.0 - 0.5 * far / 6.5), at)
				var b = beacon()
				if b != null and b.pos.distance_to(r.pos) < 7.5:
					_hit_beacon(b, k.dmg)
				_shake_walls(at, 6.5, 60.0, dir)
				r.hp = 0.0
				r.state = "dead"
				r.dead_t = 0.0
				_ev.append({"e": "kill", "r": r, "pay": 0, "p": at})
				_blast(at, 6.0, 60.0, r)
			return dir * 0.3
		"cannon":
			if r.act_t <= 0.0:
				_throw(r, "cannon", barrel(r), goal, 80.0, k.dmg, 0.016, 4.5)
				_ev.append({"e": "robot_shot", "r": r, "p": barrel(r), "big": true})
				r.push = Vector3(sin(r.yaw), 0, cos(r.yaw)) * 3.0
				_done(r)
			return Vector3.ZERO
		"bombs":
			if r.act_t <= 0.0:
				shots.append({"team": 1, "kind": "bomb", "p": r.pos - Vector3(0, 1.0, 0), "v": Vector3(r.v.x, -3.0, r.v.z) * 0.8, "dmg": k.dmg, "blast": 4.5, "life": 6.0, "lost": true, "arm": 0})
				_ev.append({"e": "robot_missile", "r": r, "p": r.pos})
				r.act_n -= 1
				r.act_t = 0.17
				if r.act_n <= 0:
					_done(r)
			return Vector3(-sin(r.yaw), 0, -cos(r.yaw))
		"wake":
			if r.act_t <= 0.0:
				r.act = ""
				r.cd = 0.15
			return Vector3.ZERO
		"crouch":
			if r.act_t <= 0.0:
				var far: float = Vector2(r.aim.x - r.pos.x, r.aim.z - r.pos.z).length()
				var high := 9.0 + far * 0.10
				for i in 7:                                  # over whatever stands on the way
					var u := (i + 1) / 8.0
					var q: Vector3 = r.pos.lerp(r.aim, u)
					high = maxf(high, (map.floor_at(q.x, q.z, 90.0) + 3.0) / (4.0 * u * (1.0 - u)))
				r.from = r.pos
				r.on_t = minf(high, 60.0)                    # how high the arc goes
				r.span = clampf(0.55 + far / 42.0 + r.on_t * 0.012, 0.95, 2.1)
				r.act = "leap"
				r.act_t = r.span
				_ev.append({"e": "leap", "r": r, "p": r.pos})
			return Vector3.ZERO
		"arc":
			if r.act_t < 1.7 and d < 20.0 and r.sees:
				var from := spot(r, "head")
				var to := eye() - Vector3(0, 1.2, 0)
				_ev.append({"e": "arc", "from": from, "to": to})
				_hurt(k.dmg * (1.25 if r.cap else 1.0) * dt, from)
				energy = maxf(0.0, energy - 32.0 * dt)
				fuel = maxf(0.0, fuel - 32.0 * dt)
				shock = 0.5
			if r.act_t <= 0.0:
				_done(r)
			return dir * 0.35
		"brood":
			if r.act_t <= 0.0:
				r.broods += 1
				for i in 2:
					var at := map.push_out(r.pos + Vector3(sin(r.yaw), 0, cos(r.yaw)) * (3.4 * r.size) + Vector3((i - 0.5) * 2.4, 0, 0), 0.8, 2.0)
					var o := _spawn("mite", at)
					o.state = "walk"
					o.pos.y = 0.0
					o.yaw = r.yaw + PI
				_ev.append({"e": "brood", "r": r, "p": spot(r, "reactor")})
				_done(r)
			return Vector3.ZERO
		"hurl":
			if r.act_t <= 0.22 and r.holds >= 0:
				var to := goal + Vector3(vel.x, 0, vel.z) * 0.8 + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
				to.y = 0.0
				var from: Vector3 = r.pos + Vector3(0, 6.2 * r.size, 0)
				var tt := clampf(d / 34.0, 1.1, 2.2)
				shots.append({"team": 1, "kind": "rock", "what": r.holds, "p": from, "v": (to - from) / tt + Vector3(0, 13.0 * tt, 0), "dmg": k.dmg * (1.25 if r.cap else 1.0), "blast": 5.5, "life": tt + 1.5, "mark": to, "lost": true, "arm": 0})
				_ev.append({"e": "hurled", "r": r, "p": from})
				r.holds = -1
			if r.act_t <= 0.0:
				_done(r)
			return Vector3.ZERO
		"mortar":
			if r.act_t <= 0.0:
				var to := goal + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
				to.y = 0.0
				var from := barrel(r) + Vector3(0, 1.4, 0)
				var tt := 2.5
				shots.append({"team": 1, "kind": "lob", "p": from, "v": (to - from) / tt + Vector3(0, 13.0 * tt, 0), "dmg": k.dmg, "blast": 5.5, "life": tt + 1.0, "mark": to, "lost": true, "arm": 0})
				_ev.append({"e": "robot_missile", "r": r, "p": from, "lob": true})
				r.act_n -= 1
				r.act_t = 0.45
				if r.act_n <= 0:
					_done(r)
			return Vector3.ZERO
		"burst":
			if r.act_t <= 0.0:
				var arm: String = "arm_r" if r.act_n % 2 == 0 or not r.boss else "arm_l"
				_throw(r, "bolt", barrel(r, arm), goal, 58.0, k.dmg, 0.022 if r.boss else 0.03)
				_ev.append({"e": "robot_shot", "r": r, "p": barrel(r, arm)})
				r.act_n -= 1
				r.act_t = 0.13 if not r.boss else 0.10
				if r.act_n <= 0:
					_done(r)
			return side * 0.4
		"scatter":
			if r.act_t <= 0.0:
				for i in 7:
					_throw(r, "bolt", barrel(r), goal, 52.0, k.dmg, 0.09)
				_ev.append({"e": "robot_shot", "r": r, "p": barrel(r), "big": true})
				_done(r)
			return dir * 0.5
		"lance":
			var from := barrel(r)
			if r.act_t > 0.32:
				r.aim = goal
			_ev.append({"e": "lance_aim", "r": r, "from": from, "to": r.aim, "k": 1.0 - r.act_t / 1.5, "set": r.act_t <= 0.32})
			if r.act_t <= 0.0:
				var ld: Vector3 = (r.aim - from).normalized()
				var far := map.ray(from, ld, 200.0)
				_ev.append({"e": "lance", "r": r, "from": from, "to": from + ld * far})
				var q := _seg(from, ld, eye() - Vector3(0, 1.4, 0))
				if q.x < 1.9 and q.y < far:
					_hurt(k.dmg if not r.boss else 24.0, from)
				var b = beacon()
				if b != null and _seg(from, ld, b.pos + Vector3(0, 2.4, 0)).x < 2.0:
					_hit_beacon(b, k.dmg)
				_done(r)
			return Vector3.ZERO
		"missiles":
			if r.act_t <= 0.0:
				var arm: String = "arm_l" if r.act_n % 2 == 0 else "arm_r"
				var up := goal + Vector3(rng.randf_range(-6, 6), 14.0, rng.randf_range(-6, 6))
				_throw(r, "missile", barrel(r, arm) + Vector3(0, 0.8 * r.size, 0), up, 19.0, k.dmg, 0.1, 3.0)
				_ev.append({"e": "robot_missile", "r": r, "p": barrel(r, arm)})
				r.act_n -= 1
				r.act_t = 0.22
				if r.act_n <= 0:
					_done(r)
			return Vector3.ZERO
		"stomp":
			if r.act_t <= 0.0:
				waves_out.append({"p": Vector3(r.pos.x, 0, r.pos.z), "r": 2.0, "dmg": 20.0, "hit": false, "far": 44.0})
				_ev.append({"e": "stomp", "p": r.pos, "size": r.size})
				_done(r)
			return Vector3.ZERO
		"charge":
			if r.act_t > 1.2:
				return Vector3.ZERO                        # lowers its head first
			if d < r.r + R + 1.2 and r.rammed <= 0.0:
				r.rammed = 1.2
				_hurt(24.0 if r.boss else k.dmg, r.pos)
				vel += dir * 16.0 + Vector3(0, 6, 0)
				on_ground = false
				_ev.append({"e": "ram", "p": eye()})
				_done(r)
				return Vector3.ZERO
			if r.act_t <= 0.0:
				_done(r)
			return Vector3(-sin(r.yaw), 0, -cos(r.yaw)) * 3.6
		"flame":
			var from := barrel(r)
			var fd := Vector3(-sin(r.yaw), 0, -cos(r.yaw))
			fd.y = clampf((goal.y - from.y) / maxf(d, 3.0), -0.6, 0.4)
			fd = fd.normalized()
			if r.act_t < 2.0:
				_ev.append({"e": "flame", "from": from, "d": fd, "reach": 22.0, "own": false})
				var to := eye() - Vector3(0, 1.0, 0) - from
				if to.length() < 23.0 and fd.angle_to(to) < 0.32:
					_hurt(17.0 * dt, from)
			if r.act_t <= 0.0:
				_done(r)
			return dir * 0.8
		"dash":
			r.push = side * 26.0
			_ev.append({"e": "robot_dash", "p": r.pos})
			_done(r)
			r.cd = 0.35
			return Vector3.ZERO
		"bite":
			if r.act_t <= 0.0:
				if d < 4.4 * r.size + 1.4 and pos.y < r.pos.y + 3.6 * r.size:
					var b = beacon()
					if b != null and r.at_beacon and r.pos.distance_to(pos) > 6.0:
						_hit_beacon(b, k.dmg)
					else:
						_hurt(k.dmg, r.pos)
				_ev.append({"e": "bite", "p": r.pos})
				_done(r)
			return dir
	r.act = ""
	return Vector3.ZERO

## x = how far point p is from the line, y = how far along.
static func _seg(o: Vector3, d: Vector3, p: Vector3) -> Vector2:
	var to := p - o
	var along := to.dot(d)
	return Vector2((to - d * along).length(), along) if along > 0.0 else Vector2(999, 0)

func _hit_beacon(b: Dictionary, d: float) -> void:
	if b.state == "dead" or over:
		return
	b.hp -= d * (0.75 + 0.25 * level)
	b.hit_t = 0.0
	if b.hp <= 0.0:
		b.hp = 0.0
		b.state = "dead"
		_ev.append({"e": "boom", "p": b.pos + Vector3(0, 3, 0), "r": 9.0})
		_end(false, str(b.kind))

# ================================================================ things that fly

func _shots(dt: float) -> void:
	var keep := []
	var b = beacon()
	for s in shots:
		if s.get("wait", 0.0) > 0.0:                  # missiles leave one after the other
			s.wait -= dt
			s.p = muzzle(s.arm)
			keep.append(s)
			continue
		s.life -= dt
		if s.life <= 0.0:
			if s.blast > 0.0:
				_burst(s, s.p)
			continue
		if s.kind == "missile":
			_steer(s, dt)
		elif s.kind in ["shell", "bomb", "lob", "rock"]:
			s.v.y -= 26.0 * dt
		var way: Vector3 = s.v * dt
		var l := way.length()
		var d := way / maxf(l, 0.0001)
		var end := 2.0                                 # 0..1 along the way where it stops
		var who = null
		var part := ""
		var hit_box := -1
		var hit_post := -1
		if s.team == 0:
			var veil := _veil(s.p, d, l + 0.05)
			if veil.r != null:
				if s.blast > 0.0:
					_ev.append({"e": "boom", "p": s.p + d * veil.d, "r": s.blast, "kind": s.kind})
				_hit_dome(veil.r, s.dmg * (1.0 if s.blast <= 0.0 else 1.5), s.p + d * veil.d)
				continue
			for r in robots:
				if r.state == "dead" or r.team == 0:
					continue
				var m: Vector3 = middle(r) - s.p
				if m.length_squared() > pow(r.big + l + 0.4, 2.0):
					continue
				var h := _pierce(r, s.p, d, l * minf(end, 1.0) + 0.05, 0.12)
				if h.part != "":
					end = h.d / maxf(l, 0.0001)
					who = r
					part = h.part
		else:
			var q := _seg(s.p - d * 0.5, d, pos + Vector3(0, 2.6, 0))
			var tall := absf((s.p.y + d.y * q.y) - (pos.y + 2.4))
			var flat := Vector2(s.p.x + d.x * q.y - pos.x, s.p.z + d.z * q.y - pos.z).length()
			if q.y < l + 0.5 and q.y > 0.0 and flat < 1.45 and tall < 2.5:
				end = 0.5
				who = "suit"
			elif b != null and _seg(s.p, d, b.pos + Vector3(0, 2.4, 0)).x < 1.9 and _seg(s.p, d, b.pos + Vector3(0, 2.4, 0)).y < l + 1.0 and _seg(s.p, d, b.pos + Vector3(0, 2.4, 0)).y > 0.0:
				end = 0.5
				who = "beacon"
		var steps := ceili(l / 1.4)
		for i in steps:
			var u := (i + 1.0) / steps
			if u >= end:
				break
			var p: Vector3 = s.p + way * u
			if s.kind in ["lob", "rock"] and s.v.y > 0.0:             # over the roofs
				continue
			hit_box = map.solid_at(p)
			hit_post = map.post_at(p) if hit_box < 0 else -1
			if p.y <= 0.02 or hit_box >= 0 or hit_post >= 0:
				end = u
				who = null
				break
		if end > 1.0:
			s.p += way
			keep.append(s)
			continue
		var at: Vector3 = s.p + way * minf(end, 1.0)
		if hit_post >= 0 and s.dmg > 0.0:
			_hit_post(hit_post, s.dmg * (1.0 if s.blast <= 0.0 else 3.0), d)
		elif hit_box >= 0 and s.blast <= 0.0:
			_knock(hit_box, s.dmg * (0.25 if s.team == 0 else 0.12), d)
		if s.blast > 0.0:
			_burst(s, at, who if who is Dictionary else null, part, d)
			if who is String and who == "beacon":
				_hit_beacon(b, s.dmg)
			continue
		if who is Dictionary:
			hits += 1
			_harm(who, part, s.dmg * (float(s.get("limb", 1.0)) if part != "core" else 1.0), at)
		elif who is String and who == "suit":
			_hurt(s.dmg, s.p - d * 20.0)
		elif who is String:
			_hit_beacon(b, s.dmg)
			_ev.append({"e": "spark", "p": at})
		else:
			_ev.append({"e": "spark", "p": at, "ground": at.y < 0.4})
	shots = keep

func _steer(s: Dictionary, dt: float) -> void:
	var goal = null
	if s.team == 0:
		if s.get("at") != null and s.at.state != "dead":
			goal = middle(s.at)
	elif not s.lost:
		goal = eye() - Vector3(0, 1.2, 0)
	elif beacon() != null:
		goal = beacon().pos + Vector3(0, 2.0, 0)
	s.age = s.get("age", 0.0) + dt
	if goal == null or s.age < 0.22:
		return
	var sp: float = minf(s.v.length() + (30.0 if s.team == 0 else 9.0) * dt, 75.0 if s.team == 0 else 30.0)
	var bend := (5.5 if s.team == 0 else 1.7) * dt
	var d: Vector3 = s.v.normalized()
	var to: Vector3 = (goal - s.p).normalized()
	var a := d.angle_to(to)
	s.v = (d.slerp(to, minf(1.0, bend / a)) if a > 0.01 and a < 3.1 else to) * sp

func _burst(s: Dictionary, at: Vector3, who = null, part: String = "", d: Vector3 = Vector3.ZERO) -> void:
	_ev.append({"e": "boom", "p": at, "r": s.blast, "kind": s.kind})
	if s.dmg > 0.0:
		_shake_walls(at, s.blast, s.dmg * (2.0 if s.team == 0 else 0.9), d if d != Vector3.ZERO else s.get("v", Vector3.ZERO))
	if s.team == 0:
		if who != null:
			hits += 1
			_harm(who, part, s.dmg, at)
		_blast(at, s.blast, s.dmg * 0.7, who)
	else:
		var far := maxf(0.0, (pos + Vector3(0, 2.4, 0)).distance_to(at) - 1.8)
		if far < s.blast:
			_hurt(s.dmg * (1.0 - 0.5 * far / s.blast), at)

# ================================================================ what falls down

## A house takes a hit; when it has had enough it comes down the way it was pushed.
func _knock(i: int, d: float, push: Vector3) -> void:
	if i < 0 or d <= 0.0:
		return
	var b: Dictionary = map.boxes[i]
	if b.gone or b.hp > 1e8 or b.hp <= 0.0:
		return
	var was: float = b.hp
	b.hp -= d * (1.0 + st.wreck)
	if b.hp <= 0.0:
		_topple(i, Map.lean(push))
	elif was > b.max * 0.5 and b.hp <= b.max * 0.5:
		_ev.append({"e": "crack", "b": i})

func _shake_walls(at: Vector3, rad: float, d: float, push: Vector3) -> void:
	for x in map.near(at, rad):
		var b: Dictionary = map.boxes[x[0]]
		var way_ := push
		if Vector2(push.x, push.z).length() < 0.05:
			way_ = (b.a + b.b) * 0.5 - at
		_knock(x[0], d * (1.0 - 0.5 * x[1] / rad), way_)
	for a in 6:
		var pi := map.post_at(at + Vector3(cos(a * TAU / 6.0), 0, sin(a * TAU / 6.0)) * rad * 0.6, rad * 0.5)
		if pi >= 0:
			_push_post(pi, map.posts[pi].p - at)

func _topple(i: int, d: Vector3) -> void:
	var b: Dictionary = map.boxes[i]
	b.hp = 0.0
	var high: float = b.b.y - b.a.y
	falling.append({"b": i, "d": d, "t": clampf(0.35 + high * 0.035, 0.45, 1.5)})
	_ev.append({"e": "fall", "b": i, "d": d, "secs": falling[-1].t, "heap": map.heap_of(i, d)})

func _hit_post(i: int, d: float, push: Vector3) -> void:
	map.posts[i].hp -= d
	if map.posts[i].hp <= 0.0:
		_push_post(i, push)

func _push_post(i: int, push: Vector3) -> void:
	var p: Dictionary = map.posts[i]
	if p.down or p.has("going"):
		return
	p["going"] = true
	var d := Map.lean(push)
	falling.append({"p": i, "d": d, "t": 0.75})
	_ev.append({"e": "timber", "i": i, "d": d})

## Something heavy lands on robot r.
func _squash(r: Dictionary, d: float) -> void:
	r.dome = 0.0
	_harm(r, "core", d, r.pos + Vector3(0, 5.0 * r.size, 0))
	if r.state == "dead":
		squashed += 1
		_ev.append({"e": "squash", "r": r, "p": r.pos})
	elif not r.boss:
		r.stun = maxf(r.stun, 2.0)

func _crush(a: Vector3, b: Vector3, d: float, me: float) -> void:
	for r in robots.duplicate():
		if r.state in ["dead", "drop"] or r.team == 0 or r.roof >= 0 or r.deep > 0.5 or r.pos.y > b.y + 7.0:
			continue
		if r.pos.x > a.x - r.r * 0.7 and r.pos.x < b.x + r.r * 0.7 and r.pos.z > a.z - r.r * 0.7 and r.pos.z < b.z + r.r * 0.7:
			_squash(r, d)
	if hp > 0.0 and pos.y < b.y + 2.0 and pos.x > a.x - 0.8 and pos.x < b.x + 0.8 and pos.z > a.z - 0.8 and pos.z < b.z + 0.8:
		_hurt(me, pos + Vector3(0, 9, 0))
	for c in map.cars:
		if not c.flat and c.p.x > a.x and c.p.x < b.x and c.p.z > a.z and c.p.z < b.z:
			c.flat = true
			_ev.append({"e": "crush", "c": c, "house": true})

func _fall(dt: float) -> void:
	for f in falling.duplicate():
		f.t -= dt
		if f.t > 0.0:
			continue
		falling.erase(f)
		if f.has("p"):
			var n := map.fell_post(f.p, f.d)
			if n >= 0:
				_crush(map.boxes[n].a, map.boxes[n].b, 110.0, 8.0)
			_ev.append({"e": "log", "i": f.p, "p": map.posts[f.p].p + f.d * 4.0})
			continue
		var b: Dictionary = map.boxes[f.b]
		var heap := map.heap_of(f.b, f.d)
		var tops := []                                  # what stood on it
		for i in map.boxes.size():
			var o: Dictionary = map.boxes[i]
			if i != f.b and not o.gone and o.hp > 0.0 and o.a.y > 2.0 and o.a.y >= b.b.y - 0.6 and o.a.x < b.b.x and o.b.x > b.a.x and o.a.z < b.b.z and o.b.z > b.a.z:
				tops.append(i)
		var made := map.topple(f.b, f.d)
		felled += 1
		var c: Vector3 = (b.a + b.b) * 0.5
		if b.k == "bridge":
			for r in robots.duplicate():                    # who stood on it goes with it
				if r.state == "walk" and not r.air and r.team == 1 and r.pos.x > b.a.x and r.pos.x < b.b.x and r.pos.z > b.a.z + 0.8 and r.pos.z < b.b.z - 0.8:
					_squash(r, 999.0 if not r.boss else 400.0)
		else:
			if b.a.y < 2.0:
				_crush(Vector3(b.a.x, 0, b.a.z), Vector3(b.b.x, 2.0, b.b.z), 300.0, 12.0)
			if not heap.is_empty():
				_crush(heap.a, heap.b, 460.0, 30.0)
			elif b.k in ["beam", "road"]:
				_crush(Vector3(b.a.x, 0, b.a.z), Vector3(b.b.x, 2.0, b.b.z), 400.0, 30.0)
		_ev.append({"e": "fell", "b": f.b, "d": f.d, "made": made, "p": Vector3(c.x, 0, c.z), "high": b.b.y - b.a.y})
		for i in tops:
			_topple(i, f.d)
		if b.k == "tank":                               # it was full
			var at := Vector3(c.x, 3.0, c.z)
			_ev.append({"e": "boom", "p": at, "r": 10.0})
			_blast(at, 13.0, 170.0)
			_shake_walls(at, 11.0, 90.0, Vector3.ZERO)
			var far := (pos + Vector3(0, 2, 0)).distance_to(at)
			if far < 14.0:
				_hurt(26.0 * (1.0 - far / 18.0), at)
		if crate != null and crate.b == f.b:
			crate = {"p": Vector3(crate.p.x, 2.4, crate.p.z), "b": -1}
		for i in range(point_i, points.size()):             # no light under the rubble
			if not map.open_at(points[i].x, points[i].z):
				points[i] = map.open_spot(points[i], 0.0, 26.0, rng)

# ================================================================ our drones

func drone_id() -> String:
	return str(kit.get("drone", "scout"))

func launch() -> bool:
	if wasp != null:                                  # a second press: now
		_sting(wasp.p, null, "")
		return true
	if over_t > 0.0:
		over_t = 0.0
		return true
	if drone_wait > 0.0 or over or hp <= 0.0:
		return false
	var id := drone_id()
	drone_wait = float(Data.drone(id).wait) / (1.0 + st.bay)
	match id:
		"scout":
			over_t = 7.0
			scan_t = 32.0
		"wasp":
			wasp = {"p": eye() + forward() * 3.0 + Vector3(0, 1.2, 0), "yaw": yaw, "pitch": clampf(pitch, -0.5, 0.5), "t": WASP_T}
		"gunner":
			gunner_t = 25.0
		"medic":
			medic_t = 12.0
		"decoy":
			var at := map.push_out(pos + Vector3(-sin(yaw), 0, -cos(yaw)) * 9.0, R, TALL)
			decoy = {"p": Vector3(at.x, 0, at.z), "yaw": yaw, "t": 11.0}
	_ev.append({"e": "drone", "id": id, "p": eye() + Vector3(0, 1.5, 0)})
	return true

func wasp_way() -> Vector3:
	return Vector3(-sin(wasp.yaw) * cos(wasp.pitch), sin(wasp.pitch), -cos(wasp.yaw) * cos(wasp.pitch))

func _sting(at: Vector3, who, part: String) -> void:
	var had := kills
	wasp = null
	_burst({"team": 0, "kind": "wasp", "dmg": WASP_DMG * (1.0 + st.warhead), "blast": 9.0, "v": forward()}, at, who, part)
	wasp_kills += kills - had
	_ev.append({"e": "sting", "p": at, "kills": kills - had})

func _drones(dt: float) -> void:
	drone_wait = maxf(0.0, drone_wait - dt)
	over_t = maxf(0.0, over_t - dt)
	scan_t = maxf(0.0, scan_t - dt)
	medic_t = maxf(0.0, medic_t - dt)
	if hp <= 0.0 or over:
		over_t = 0.0
	if wasp != null:
		wasp.t -= dt
		var d := wasp_way()
		var go := (WASP_V + 14.0 * maxf(0.0, move.y)) * dt
		var h := _trace(wasp.p, d, go + 0.6, 0.5)
		var far: float = h.p.distance_to(wasp.p)
		if h.r != null or far < go + 0.5 or wasp.t <= 0.0 or hp <= 0.0 or over or trigger[0] or trigger[1]:
			_sting(h.p if h.r != null or far < go + 0.5 else wasp.p, h.r, h.part)
		else:
			wasp.p += d * go
			wasp.p.y = clampf(wasp.p.y, 0.4, 60.0)
			wasp.p.x = clampf(wasp.p.x, -Map.HALF, Map.HALF)
			wasp.p.z = clampf(wasp.p.z, -Map.HALF, Map.HALF)
	if decoy != null:
		decoy.t -= dt
		if decoy.t <= 0.0:
			decoy = null
	if gunner_t > 0.0:
		gunner_t -= dt
		_gun_cd -= dt
		_gun_look -= dt
		if _gun_cd <= 0.0 and not over:
			_gun_cd = 0.17
			var from := wing()
			if gun_at != null and (gun_at.state != "walk" or _gun_look <= 0.0):
				gun_at = null
			if gun_at == null:                             # it looks for itself: whoever is nearest and in view, not what you aim at
				_gun_look = 1.6
				var near := GUN_REACH
				for r in robots:
					if r.team != 1 or r.state != "walk" or r.hid > 0.5 or r.has("post"):
						continue
					var d: float = middle(r).distance_to(from) + (12.0 if r.kind == "core" else 0.0)
					if d < near and map.sees(from, middle(r)):
						near = d
						gun_at = r
			var best = gun_at
			if best != null:
				var d: Vector3 = (middle(best) + best.v * 0.12 - from).normalized()
				shots.append({"team": 0, "kind": "slug", "p": from, "v": _spread(d, 0.015) * 190.0, "dmg": 7.0 * (1.0 + st.warhead), "blast": 0.0, "life": 0.6, "arm": 0, "limb": 1.0})
				_ev.append({"e": "wing", "p": from})

## Where the Wingman flies.
func wing() -> Vector3:
	return eye() + right() * 2.8 + Vector3(sin(t * 1.3) * 0.3, 1.7 + sin(t * 2.1) * 0.2, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 2.0

## A Welder looks after the most battered one.
func _mend(r: Dictionary, k: Dictionary, dt: float) -> void:
	if (_slow + r.id) % 12 == 0:
		r.mend = null
		var worst := 0.98
		for o in robots:
			if o != r and o.team == 1 and o.state == "walk" and o.kind != "core" and o.hp / o.max < worst and middle(o).distance_to(r.pos) < 48.0:
				worst = o.hp / o.max
				r.mend = o
	if r.mend != null and r.mend.state == "walk" and r.stun <= 0.0:
		r.mend.hp = minf(r.mend.max, r.mend.hp + k.dmg * (1.0 if not r.mend.boss else 2.0) * dt)
		_ev.append({"e": "mend", "from": r.pos, "to": middle(r.mend)})
	else:
		r.mend = null

## The Hauler follows its way; it crawls while they are on it.
func _haul(r: Dictionary, dt: float) -> void:
	if route_i >= route.size() - 1 or over:
		return
	var speed: float = Data.ROBOTS.hauler.speed
	for o in robots:
		if o.team == 1 and o.state == "walk" and not o.air and o.pos.distance_to(r.pos) < 13.0:
			speed *= 0.4
			break
	if pos.distance_to(r.pos) < 4.6:                  # you stand in its way
		var ahead: Vector3 = route[route_i + 1] - r.pos
		if ahead.dot(pos - r.pos) > 0.0:
			speed = 0.0
	var to: Vector3 = route[route_i + 1] - r.pos
	to.y = 0.0
	r.v = to.normalized() * speed
	r.walk += speed * dt
	r.pos += r.v * dt
	r.pos.y = maxf(0.0, map.floor_at(r.pos.x, r.pos.z, 0.3)) if map.in_canal(r.pos.x, r.pos.z) else 0.0
	if speed > 0.0:
		r.yaw = lerp_angle(r.yaw, atan2(-to.x, -to.z), minf(1.0, 2.6 * dt))
	if to.length() < 0.6:
		route_i += 1

func _rings(dt: float) -> void:
	for w in waves_out.duplicate():
		w.r += 24.0 * dt
		var d := Vector2(pos.x - w.p.x, pos.z - w.p.z).length()
		if not w.hit and absf(d - w.r) < 1.3 and pos.y < 0.9:
			w.hit = true
			_hurt(w.dmg * (0.5 if kit.build.legs == "quad" else 1.0), w.p)
			if kit.build.legs != "quad":
				vel.y = 5.0
				on_ground = false
		if w.r > w.far:
			waves_out.erase(w)

# ================================================================ the mission

func _send(list: Dictionary) -> void:
	var guard := []
	for r in robots:
		if r.kind == "core" and r.state != "dead":
			guard.append(r.pos)
	var i := 0
	var lead := _leader(list)
	for k in list:
		for n in int(list[k]) * int(Data.PACK.get(k, 1)):
			var at := map.open_spot(pos, 34.0, 75.0, rng)
			if Data.ROBOTS[k].get("boss", false):
				at = map.open_spot(Vector3(0, 0, -6), 0.0, 14.0 + n * 14.0, rng)
			elif k == "turret" and not guard.is_empty():
				at = map.open_spot(guard[i % guard.size()], 7.0, 13.0, rng)
				i += 1
			elif spec.type in ["hold", "escort"] and beacon() != null:
				at = map.open_spot(beacon().pos, 40.0, 70.0, rng)
			elif spec.type in ["run", "go"]:         # round the next light
				at = map.open_spot(points[point_i], 8.0, 34.0, rng)
			if Data.PACK.has(k):                       # they come down together
				if n % int(Data.PACK[k]) > 0:
					at = map.open_spot(robots.back().pos * Vector3(1, 0, 1), 2.0, 7.0, rng)
			elif k == "wreck":                          # it was always there, you just did not look
				for turn in 8:
					if not map.sees(at + Vector3(0, 1.5, 0), eye()) and at.distance_to(pos) > 26.0:
						break
					at = map.open_spot(at, 0.0, 40.0, rng)
			var r := _spawn(k, at, k == lead and n == 0)
			if r.cap:
				_ev.append({"e": "captain", "r": r})
	_ev.append({"e": "wave", "n": wave})

## Which kind sends a captain with this wave ("" = none): the last wave of an objective often has one.
func _leader(list: Dictionary) -> String:
	if mission == -2 or mission in range(0, 4) or captain() != null:
		return ""
	if mission < 0:
		if wave % 4 != 3:
			return ""
	elif spec.type in ["boss", "hunt"] or wave != spec.waves.size() - 1 or rng.randf() > 0.7:
		return ""
	var best := ""
	for k in list:
		if k in Data.LEADERS and int(list[k]) > 0 and (best == "" or Data.ROBOTS[k].hp > Data.ROBOTS[best].hp):
			best = k
	return best

func _mission(dt: float) -> void:
	var left := 0                                    # what still fights (reactors and beacons do not)
	for r in robots:
		if r.team == 1 and r.state != "dead" and r.kind != "core" and not r.has("post"):
			left += 1
	if not inside:                                   # the mission begins when you are in the city
		if maxf(absf(pos.x), absf(pos.z)) > Map.WALL - 6.0:
			return
		inside = true
		_ev.append({"e": "inside"})
	match spec.type:
		"clear", "boss", "hunt", "survival":
			if left > 0:
				return
			wave_wait -= dt
			if wave_wait > 0.0:
				return
			wave_wait = 2.6
			wave += 1
			if spec.type == "survival":
				if wave > 0:
					score += 50 + 25 * wave
				_send(Data.survival_wave(wave, rng))
			elif wave < spec.waves.size():
				_send(spec.waves[wave])
			else:
				_goal_done()
		"hold":
			hold_t -= dt
			if hold_t <= 0.0:
				hold_t = 0.0
				for r in robots.duplicate():
					if r.team == 1 and r.state != "dead":
						_kill(r)
				_goal_done()
				return
			wave_wait -= dt
			if (left <= 1 and wave_wait < 0.0) or wave_wait < -17.0 and left < 9:
				wave_wait = 1.5
				wave += 1
				_send(spec.waves[wave % spec.waves.size()])
		"escort":
			if route_i >= route.size() - 1:
				for r in robots.duplicate():
					if r.team == 1 and r.state != "dead":
						_kill(r)
				_goal_done()
				return
			wave_wait -= dt
			if (left <= 1 and wave_wait < 0.0) or wave_wait < -19.0 and left < 8:
				wave_wait = 2.5
				wave += 1
				_send(spec.waves[wave % spec.waves.size()])
		"run", "go":
			hold_t -= dt
			if hold_t <= 0.0 and spec.type == "run":
				hold_t = 0.0
				_end(false, "late")
				return
			if wave < 0:
				wave_wait -= dt
				if wave_wait < 0.0:
					wave = 0
					_send(spec.waves[0])
			if hp > 0.0 and Vector2(points[point_i].x - pos.x, points[point_i].z - pos.z).length() < 5.0:
				_ev.append({"e": "point", "n": point_i + 1, "of": points.size(), "p": points[point_i], "bloom": spec.type == "go"})
				blooms += 1 if spec.type == "go" else 0
				score += 100
				scrap += 5
				if point_i + 1 >= points.size():
					for r in robots.duplicate():
						if r.team == 1 and r.state != "dead":
							_kill(r)
					_goal_done()
					return
				point_i += 1
				wave += 1
				if left < 9:
					_send(spec.waves[wave % spec.waves.size()])
		"cores":
			if cores_left() == 0:
				for r in robots.duplicate():
					if r.team == 1 and r.state != "dead":
						_kill(r)
				_goal_done()
				return
			wave_wait -= dt
			if (left == 0 and wave_wait < 0.0) or (wave_wait < -26.0 and left < 8):
				wave_wait = 2.0
				wave += 1
				_send(spec.waves[wave] if wave < spec.waves.size() else spec.waves[1 + wave % (spec.waves.size() - 1)])

func _end(ok: bool, reason: String) -> void:
	if over:
		return
	over = true
	won = ok
	why = reason
	trigger = [false, false]
	hits = mini(hits, fired)
	if ok:
		score += int(150 * hp / hp_max) + (maxi(0, int(par - t)) * 3 if par > 0 else 0)
	_ev.append({"e": "over", "won": ok, "why": reason})

## Three stars: done; armor at least half full, without going down on the way; in time (or no Beacon below half).
func stars() -> Array:
	var second := hp >= hp_max * 0.5 and falls == 0
	var third: bool = t <= float(par) if par > 0 else not beacon_low
	return [won, won and second, won and third]

func step(dt: float) -> Array:
	if sneaky and entry < 0:
		enter(0)
	t += dt if not over else 0.0
	_slow += 1
	map.flow_step(pos, 170)
	streak_t = maxf(0.0, streak_t - dt)
	if hp > 0.0:
		_suit(dt)
		_aim()
		_fire(dt)
	_drones(dt)
	_fall(dt)
	if crate != null and hp > 0.0 and crate.p.distance_to(pos) < 3.6:
		crate = null
		crate_got = true
		_ev.append({"e": "crate", "mission": mission})
	for r in robots.duplicate():
		_robot(r, dt)
	_shots(dt)
	_rings(dt)
	for p in drops.duplicate():
		p.t -= dt
		var to: Vector3 = pos - p.p
		if p.get("k", "") == "ammo":
			if hp > 0.0 and (ammo[0] < ammo_max[0] * 0.98 or ammo[1] < ammo_max[1] * 0.98):
				if to.length() < 14.0:
					p.p += to.normalized() * minf(16.0 * dt, to.length())
				if to.length() < 3.2:
					for i in 2:
						ammo[i] = minf(ammo_max[i], ammo[i] + ammo_max[i] * 0.4)
					_ev.append({"e": "loaded", "p": p.p})
					drops.erase(p)
					continue
			if p.t <= 0.0:
				drops.erase(p)
			continue
		if not p.get("pad", false) and to.length() < 14.0 and hp > 0.0 and hp < hp_max:
			p.p += to.normalized() * minf(16.0 * dt, to.length())
		if to.length() < 3.2 and hp > 0.0 and hp < hp_max:
			hp = minf(hp_max, hp + hp_max * 0.25 * (1.0 + st.gel))
			_ev.append({"e": "fixed", "p": p.p})
			drops.erase(p)
		elif p.t <= 0.0:
			drops.erase(p)
	if robots.size() > 14:
		for r in robots.duplicate():
			if r.state == "dead" and r.dead_t > 8.0:
				robots.erase(r)
	if not over:
		_mission(dt)
	var out := _ev
	_ev = []
	return out

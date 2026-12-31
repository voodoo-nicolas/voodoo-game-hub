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
const START := Vector3(0, 0, 80)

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
var energy := 100.0
var heat := 0.0
var melted := false              # too hot: weapons off until it is cool again
var wait := [0.0, 0.0]
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var on_ground := true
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
var points: Array = []           # the lights of a run, in order
var point_i := 0
var aim_at := Vector3.ZERO       # what the cross lies on
var aim_robot = null
var aim_part := ""
var aim_dist := 0.0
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
	map = Map.new(zone, seed_, type in ["boss", "hunt"])
	kit = p_kit
	mod = str(kit.get("mod", ""))
	arms = [Data.weapon(weapons[0]), Data.weapon(weapons[1])]
	hp_max = 100.0 + 20.0 * int(kit.get("plate", 0))
	shield_max = 50.0 + 15.0 * int(kit.get("shield", 0))
	hp = hp_max
	shield = shield_max
	pos = START
	map.aim_flow(pos)
	_open(0)

## Objective n begins. The first finds its Beacon or Reactors standing; later ones come down from the sky.
func _open(n: int) -> void:
	stage = n
	spec = goals[n]
	wave = -1
	wave_wait = 2.4 if n == 0 else 3.2
	hold_t = float(spec.get("secs", 0))
	points.clear()
	point_i = 0
	if spec.type == "hold":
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
				var p := map.open_spot(Vector3(0, 0, -5), 24.0, 92.0, rng)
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
		list.append({"k": r.kind, "p": [r.pos.x, r.pos.y, r.pos.z], "yaw": r.yaw, "hp": r.hp, "parts": pp, "team": r.team, "called": r.called})
	var lights := []
	for p in points:
		lights.append([p.x, p.z])
	return {"v": 2, "stage": stage, "lights": lights, "low": beacon_low, "falls": falls, "paid": paid.duplicate(), "walked": walked, "blooms": blooms, "mission": mission, "zone": zone, "level": level, "seed": seed_used, "arms": [arms[0].id, arms[1].id], "kit": kit, "pos": [pos.x, pos.y, pos.z], "yaw": yaw, "pitch": pitch,
		"hp": hp, "shield": shield, "energy": energy, "heat": heat, "t": t, "wave": wave, "wave_wait": wave_wait, "hold": hold_t, "score": score, "kills": kills, "off": parts_off, "hits": hits, "fired": fired,
		"scrap": scrap, "in": damage_in, "cars": cars_hit, "air": air_kills, "point": point_i, "wind": saved_once, "robots": list}

## Fights saved before missions had objectives (v 1) are only good in Survival.
static func usable(d: Dictionary) -> bool:
	return int(d.get("v", 0)) == 2 or int(d.get("v", 0)) == 1 and int(d.get("mission", 0)) == -1

func from_dict(d: Dictionary) -> bool:
	if not usable(d) or int(d.get("mission", -2)) < -1 or int(d.get("mission", 0)) >= Data.MISSIONS.size() or not (d.get("robots") is Array) or not (d.get("arms") is Array) or d.arms.size() != 2 or not (d.get("pos") is Array):
		return false
	begin(int(d.mission), clampi(int(d.zone), 0, Data.ZONES.size() - 1), int(d.level), int(d.seed), [str(d.arms[0]), str(d.arms[1])], d.get("kit", {}))
	robots.clear()
	stage = clampi(int(d.get("stage", 0)), 0, goals.size() - 1)
	spec = goals[stage]
	points.clear()
	for p in d.get("lights", []):
		points.append(Vector3(p[0], 0, p[1]))
	if spec.type in ["run", "go"] and points.is_empty():
		return false
	beacon_low = bool(d.get("low", false))
	falls = int(d.get("falls", 0))
	paid = d.get("paid", {})
	walked = float(d.get("walked", 0.0))
	blooms = int(d.get("blooms", 0))
	pos = Vector3(d.pos[0], d.pos[1], d.pos[2])
	yaw = d.yaw
	pitch = d.pitch
	hp = clampf(d.hp, 1.0, hp_max)
	shield = clampf(d.shield, 0.0, shield_max)
	energy = d.energy
	heat = minf(d.heat, 90.0)
	t = d.t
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
	for s in d.robots:
		if not Data.ROBOTS.has(str(s.k)):
			continue
		var r := _spawn(str(s.k), Vector3(s.p[0], 0, s.p[2]))
		r.pos.y = s.p[1]
		r.state = "walk"
		r.yaw = s.yaw
		r.hp = float(s.hp)
		r.team = int(s.team)
		r.called = bool(s.called)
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
	if dash_t > 0.0 or energy < DASH_COST * 0.6 or over:
		return false
	var m := move if move.length() > 0.2 else Vector2(0, 1)
	dash_dir = (right() * m.x + Vector3(-sin(yaw), 0, -cos(yaw)) * m.y).normalized()
	dash_t = DASH_T
	energy = maxf(0.0, energy - DASH_COST * (1.0 - 0.07 * int(kit.get("jets", 0))))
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
	var want := (right() * move.x + fwd * move.y) * WALK
	var grip := 9.0 if on_ground else 3.5
	vel.x = lerpf(vel.x, want.x, minf(1.0, grip * dt))
	vel.z = lerpf(vel.z, want.z, minf(1.0, grip * dt))
	jets = false
	var saver := 1.0 - 0.09 * int(kit.get("jets", 0))
	if jump and not over:
		if on_ground:
			vel.y = 8.5
			on_ground = false
			_ev.append({"e": "jump"})
		elif energy > 1.0:
			jets = true
			vel.y = minf(vel.y + 34.0 * dt, 9.5)
			energy = maxf(0.0, energy - JET_COST * saver * dt)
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
	for r in robots:                                 # not through each other
		if r.state in ["dead", "drop"] or r.body == "drone":
			continue
		var gap: float = R + r.r
		var d := Vector3(pos.x - r.pos.x, 0, pos.z - r.pos.z)
		if d.length() < gap and absf(pos.y - r.pos.y) < 4.0 * r.size:
			var out := d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)
			pos = map.push_out(pos + out * (gap - d.length()), R, TALL)
	walked += Vector2(pos.x - was.x, pos.z - was.z).length()
	var floor_y := map.floor_at(pos.x, pos.z, was.y + 0.05)
	if pos.y <= floor_y:
		if not on_ground and vel.y < -6.0:
			_ev.append({"e": "land", "v": -vel.y})
		pos.y = floor_y
		vel.y = 0.0
		on_ground = true
	elif pos.y > floor_y + 0.25:
		on_ground = false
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
	energy = minf(100.0, energy + (0.0 if jets else 24.0 + 3.0 * int(kit.get("jets", 0))) * dt)
	quiet += dt
	if mod == "nano" and quiet > 2.0 and hp < hp_max:
		hp = minf(hp_max, hp + hp_max * 0.011 * dt)
	if quiet > 4.0 - 0.3 * int(kit.get("shield", 0)) and shield < shield_max:
		if shield <= 0.0:
			_ev.append({"e": "shield_up"})
		shield = minf(shield_max, shield + (12.0 + 3.0 * int(kit.get("shield", 0))) * dt)
	heat = maxf(0.0, heat - COOL * (1.0 + 0.14 * int(kit.get("cool", 0))) * (1.6 if melted else 1.0) * dt)
	if melted and heat < 25.0:
		melted = false
		_ev.append({"e": "cool"})

## Dashing into a robot hurts it, and throws light ones off their feet.
func _ram() -> void:
	for r in robots:
		if r.team == 0 or r.state in ["dead", "drop"] or r.rammed > 0.0:
			continue
		if Vector2(r.pos.x - pos.x, r.pos.z - pos.z).length() < R + r.r + 1.1 and absf(pos.y - r.pos.y) < 3.5 * r.size:
			r.rammed = 0.8
			_ev.append({"e": "ram", "p": r.pos + Vector3(0, 2, 0)})
			_harm(r, "core", 135.0 if mod == "ram" else 45.0, r.pos + Vector3(0, 2.4 * r.size, 0))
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
	var best := 0.30
	locked = null
	for r in robots:
		if r.state == "dead" or r.team == 0 or not r.sees:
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
		if not trigger[i] or melted or over:
			continue
		var w: Dictionary = arms[i]
		if wait[i] > 0.0:
			continue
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
					_harm(b.r, b.part, w.dmg * dt, b.p)
			"rail":
				wait[i] = w.gap
				heat += w.heat
				fired += 1
				var d := (_target() - eye()).normalized()
				var end := eye() + d * map.ray(eye(), d, w.reach)
				var far := end.distance_to(eye())
				for r in robots.duplicate():
					if r.state == "dead" or r.team == 0:
						continue
					var h := _pierce(r, eye(), d, far)
					if h.part != "":
						hits += 1
						_harm(r, h.part, w.dmg, h.p)
				_ev.append({"e": "shot", "arm": i, "w": w, "from": from, "to": end})
			_:
				wait[i] = w.gap
				heat += w.heat
				fired += w.n
				var d := (_target() - from).normalized()
				if aim_dist < 5.0:
					d = forward()
				for k in w.n:
					var s: Dictionary = {"team": 0, "kind": w.kind, "p": from, "dmg": w.dmg, "blast": w.blast, "life": w.reach / w.speed, "arm": i, "limb": w.get("limb", 1.0)}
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
						dd = _spread(d, w.spread)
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
	for r in robots:
		if r.state == "dead" or r.team == 0:
			continue
		var h := _pierce(r, o, d, far, fat)
		if h.part != "":
			far = h.d
			out = {"r": r, "part": h.part, "p": h.p}
	return out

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

func _spawn(kind: String, at: Vector3) -> Dictionary:
	var k: Dictionary = Data.ROBOTS[kind]
	_uid += 1
	var size: float = k.size
	var full: float = k.hp * (Data.TOUGH[level] if kind != "beacon" else 1.0)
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
		"sees": false, "stun": 0.0, "burn": 0.0, "rammed": 0.0, "slow": 1.0, "blind": false, "boss": bool(k.get("boss", false)), "called": false, "hit_t": 9.0, "aim": Vector3.ZERO, "fly": 9.0 + rng.randf() * 6.0, "walk": 0.0, "at_beacon": rng.randf() < 0.65, "dead_t": 0.0}
	r.pos.y = 75.0 + rng.randf() * 25.0 if k.body != "drone" else 40.0
	robots.append(r)
	_ev.append({"e": "spawn", "r": r})
	return r

func middle(r: Dictionary) -> Vector3:
	return r.pos + r.parts.core.c.rotated(Vector3.UP, r.yaw)

func spot(r: Dictionary, part: String) -> Vector3:
	return r.pos + r.parts[part].c.rotated(Vector3.UP, r.yaw)

func alive() -> int:
	var n := 0
	for r in robots:
		if r.team == 1 and r.state != "dead":
			n += 1
	return n

func beacon():
	for r in robots:
		if r.kind == "beacon" and r.state != "dead":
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
	if part != "core":
		d *= 1.0 + 0.06 * int(kit.get("optics", 0))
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
	var pay := int(Data.ROBOTS[r.kind].pay * (1.0 + 0.1 * mini(streak - 1, 10)))
	score += pay
	scrap += int(Data.ROBOTS[r.kind].pay * (Data.SCRAP if mission >= 0 else Data.SCRAP_SURVIVAL))
	_ev.append({"e": "kill", "r": r, "pay": pay, "p": middle(r)})
	_blast(middle(r), 6.5 if r.kind == "core" else 3.0 * r.size, 60.0 if r.kind == "core" else 14.0, r)
	if r.boss or hp < hp_max * 0.75 and rng.randf() < 0.34 or r.kind == "brute":
		drops.append({"p": Vector3(r.pos.x, maxf(0.0, r.pos.y if r.body != "drone" else 0.0), r.pos.z), "t": 26.0})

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
	d *= Data.HURT[level]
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
	if b != null and r.at_beacon and r.pos.distance_to(pos) > 14.0:
		return b.pos + Vector3(0, 2.4, 0)
	return eye() - Vector3(0, 0.9, 0)

func _robot(r: Dictionary, dt: float) -> void:
	r.hit_t += dt
	r.rammed = maxf(0.0, r.rammed - dt)
	if r.state == "dead":
		r.dead_t += dt
		if r.body == "drone" and r.pos.y > 0.4:
			r.pos.y = maxf(0.4, r.pos.y - (6.0 + r.dead_t * 22.0) * dt)
			if r.pos.y <= 0.4:
				_ev.append({"e": "boom", "p": r.pos, "r": 2.0})
		return
	if r.state == "drop":
		var floor_y: float = 0.0 if r.body != "drone" else r.fly
		r.pos.y -= (52.0 if r.body != "drone" else 16.0) * dt
		if r.pos.y <= floor_y:
			r.pos.y = floor_y
			r.state = "walk"
			if r.body != "drone":
				_ev.append({"e": "arrive", "p": r.pos, "size": r.size})
				if r.boss and pos.distance_to(r.pos) < 60.0:
					waves_out.append({"p": r.pos, "r": 2.0, "dmg": 8.0, "hit": false, "far": 24.0})
		return
	if r.team == 0 or r.kind == "core":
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
	var dir := to / maxf(d, 0.01)
	if (_slow + r.id) % 12 == 0:
		r.sees = map.sees(middle(r) + Vector3(0, 0.8 * r.size, 0), eye())
		if not r.sees and d < 30.0:                      # face to face under a pipe
			r.sees = map.sees(r.pos + Vector3(0, 2.2, 0), pos + Vector3(0, 2.2, 0))
	var turn: float = k.turn * (1.0 if not r.act == "lance" else 0.65)
	if not (r.act == "charge" and r.act_t < 1.0) and not (r.act == "lance" and r.act_t < 0.32):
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
	if r.act == "":
		r.side_t -= dt
		if r.side_t <= 0.0:
			r.side_t = rng.randf_range(1.4, 3.6)
			r.side = -r.side
		if r.body == "drone":
			go = dir * (1.0 if d > k.far else (-1.0 if d < k.near else 0.0)) + Vector3(dir.z, 0, -dir.x) * r.side * 0.8
		elif not r.sees and not (r.at_beacon and beacon() != null) or d > k.far:
			go = map.way(r.pos) if not (r.at_beacon and beacon() != null) else dir
			if go == Vector3.ZERO:
				go = dir
		elif d < k.near:
			go = -dir * 0.7 + Vector3(dir.z, 0, -dir.x) * r.side * 0.4
		elif k.gun != "bite":
			go = Vector3(dir.z, 0, -dir.x) * r.side * 0.55
		else:
			go = dir
		r.cd -= dt * (1.35 if r.called else 1.0)
		if r.cd <= 0.0 and facing < 0.5 and speed >= 0.0:
			_start(r, k, d)
	else:
		go = _act(r, k, d, dir, dt)
	for o in robots:                                  # elbow room
		if o == r or o.state in ["dead", "drop"] or (o.body == "drone") != (r.body == "drone"):
			continue
		var a: Vector3 = r.pos - o.pos
		a.y = 0.0
		var gap: float = r.r + o.r + 0.6
		if a.length() < gap and a.length() > 0.01:
			go += a.normalized() * (gap - a.length())
	var want := go.limit_length(3.6) * speed if r.act == "charge" else go.limit_length(1.0) * speed
	r.v = r.v.lerp(want, minf(1.0, 6.0 * dt))
	if speed > 0.0:
		r.pos += Vector3(r.v.x, 0, r.v.z) * dt
		if r.body == "drone":
			r.pos.x = clampf(r.pos.x, -100, 100)
			r.pos.z = clampf(r.pos.z, -100, 100)
			var high: float = r.fly
			for b in [map.floor_at(r.pos.x, r.pos.z, 90.0), map.floor_at(r.pos.x + r.v.x, r.pos.z + r.v.z, 90.0)]:
				high = maxf(high, b + 3.0)
			r.pos.y = lerpf(r.pos.y, minf(high, 46.0), 1.8 * dt)
		else:
			r.pos = map.push_out(r.pos, minf(r.r, 2.6), 4.0 * r.size)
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
	if gun == "bite":
		if d < 4.2 * r.size + 1.0:
			_begin(r, "bite", 0.35)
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
	r.cd = Data.ROBOTS[r.kind].gap * rng.randf_range(0.8, 1.25) * (1.4 if r.blind else 1.0)

## Where robot shots come from.
func barrel(r: Dictionary, arm: String = "arm_r") -> Vector3:
	var k := arm if r.parts.has(arm) and r.parts[arm].hp > 0.0 else "core"
	if r.body in ["turret", "crab", "drone"]:
		k = "head" if r.parts.head.hp > 0.0 else "core"
	return spot(r, k) + Vector3(-sin(r.yaw), 0, -cos(r.yaw)) * (r.parts[k].r + 0.7 * r.size)

func _throw(r: Dictionary, kind: String, from: Vector3, at: Vector3, speed: float, dmg: float, miss: float, blast: float = 0.0) -> void:
	var d := (at - from).normalized()
	shots.append({"team": 1, "kind": kind, "p": from, "v": _spread(d, miss * (3.0 if r.blind else 1.0)) * speed, "dmg": dmg, "blast": blast, "life": 6.0, "lost": r.at_beacon and beacon() != null or mod == "jammer" and kind == "missile" and rng.randf() < 0.55, "arm": 0})

## One attack goes on; returns where the robot wants to walk meanwhile.
func _act(r: Dictionary, k: Dictionary, d: float, dir: Vector3, dt: float) -> Vector3:
	r.act_t -= dt
	var goal := _prey(r)
	var side: Vector3 = Vector3(dir.z, 0, -dir.x) * float(r.side)
	match r.act:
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
				_hurt(24.0, r.pos)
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
		_end(false, "beacon")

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
		elif s.kind == "shell":
			s.v.y -= 26.0 * dt
		var way: Vector3 = s.v * dt
		var l := way.length()
		var d := way / maxf(l, 0.0001)
		var end := 2.0                                 # 0..1 along the way where it stops
		var who = null
		var part := ""
		if s.team == 0:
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
			if p.y <= 0.02 or map.solid_at(p) >= 0:
				end = u
				who = null
				break
		if end > 1.0:
			s.p += way
			keep.append(s)
			continue
		var at: Vector3 = s.p + way * minf(end, 1.0)
		if s.blast > 0.0:
			_burst(s, at, who if who is Dictionary else null, part)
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

func _burst(s: Dictionary, at: Vector3, who = null, part: String = "") -> void:
	_ev.append({"e": "boom", "p": at, "r": s.blast, "kind": s.kind})
	if s.team == 0:
		if who != null:
			hits += 1
			_harm(who, part, s.dmg, at)
		_blast(at, s.blast, s.dmg * 0.7, who)
	else:
		var d := maxf(0.0, (pos + Vector3(0, 2.4, 0)).distance_to(at) - 1.8)
		if d < s.blast:
			_hurt(s.dmg * (1.0 - 0.5 * d / s.blast), at)

func _rings(dt: float) -> void:
	for w in waves_out.duplicate():
		w.r += 24.0 * dt
		var d := Vector2(pos.x - w.p.x, pos.z - w.p.z).length()
		if not w.hit and absf(d - w.r) < 1.3 and pos.y < 0.9:
			w.hit = true
			_hurt(w.dmg, w.p)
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
	for k in list:
		for n in int(list[k]):
			var at := map.open_spot(pos, 34.0, 75.0, rng)
			if Data.ROBOTS[k].get("boss", false):
				at = map.open_spot(Vector3(0, 0, -6), 0.0, 14.0 + n * 14.0, rng)
			elif k == "turret" and not guard.is_empty():
				at = map.open_spot(guard[i % guard.size()], 7.0, 13.0, rng)
				i += 1
			elif spec.type == "hold" and beacon() != null:
				at = map.open_spot(beacon().pos, 40.0, 70.0, rng)
			elif spec.type in ["run", "go"]:         # round the next light
				at = map.open_spot(points[point_i], 8.0, 34.0, rng)
			_spawn(k, at)
	_ev.append({"e": "wave", "n": wave})

func _mission(dt: float) -> void:
	var left := 0                                    # what still fights (reactors and beacons do not)
	for r in robots:
		if r.team == 1 and r.state != "dead" and r.kind != "core":
			left += 1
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
	t += dt if not over else 0.0
	_slow += 1
	map.flow_step(pos, 90)
	streak_t = maxf(0.0, streak_t - dt)
	if hp > 0.0:
		_suit(dt)
		_aim()
		_fire(dt)
	for r in robots.duplicate():
		_robot(r, dt)
	_shots(dt)
	_rings(dt)
	for p in drops.duplicate():
		p.t -= dt
		var to: Vector3 = pos - p.p
		if not p.get("pad", false) and to.length() < 14.0 and hp > 0.0 and hp < hp_max:
			p.p += to.normalized() * minf(16.0 * dt, to.length())
		if to.length() < 3.2 and hp > 0.0 and hp < hp_max:
			hp = minf(hp_max, hp + hp_max * 0.25)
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

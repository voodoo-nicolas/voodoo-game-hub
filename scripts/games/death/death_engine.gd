extends RefCounted

## DEATH engine: turn-based artillery on destructible pixel ground (pure
## logic, no Nodes, headless-testable). Units = skeletons; teams take turns,
## one skeleton per turn: walk, jump, aim, pick a weapon, fire. Blasts carve
## the ground, hurt and throw skeletons; the sea kills at once.
##
## World units = map pixels (games/death/maps/*.png, 2048 x 1024).
## A unit's `pos` is its feet; its body is a circle of UNIT_R round
## pos + (0, -UNIT_C).
##
## step(dt) advances everything and returns events for the view:
##   {"t": "explode", "pos", "r"}     {"t": "splash", "pos", "u"?}
##   {"t": "damage", "u", "n"}        {"t": "death", "u"}
##   {"t": "fire", "u", "w"}          {"t": "turn", "u"}
##   {"t": "land", "u", "hard"}       {"t": "bounce", "pos"}
##   {"t": "punch", "u"}              {"t": "over", "winner"}
##   {"t": "timeout"}                 {"t": "jump", "u"}
##   {"t": "sudden"} (first rise)     {"t": "rise", "y"}

const Terrain = preload("res://scripts/games/death/death_terrain.gd")

const GRAVITY := 620.0
const WALK_SPEED := 44.0
const CLIMB := 6
const UNIT_R := 7.0
const UNIT_C := 11.0
const JUMP_V := Vector2(150.0, -250.0)
const TURN_TIME := 45.0
const RETREAT := 3.0
const SAFE_FALL := 340.0
const WIND_ACC := 140.0          # px/s^2 at full wind
const INTRO_TIME := 1.1
const TURN_DELAY := 0.3          # a skeleton turning round before it walks
const SUDDEN_TURN := 30          # from this turn on the sea rises (sudden death) ...
const RISE := 28.0               # ... this much every turn, so every match ends

const MAPS := [
	{"id": "bone_hill", "name": "Bone Hill", "path": "res://games/death/maps/bone_hill.png", "water": 930.0},
	{"id": "twin_crypts", "name": "Twin Crypts", "path": "res://games/death/maps/twin_crypts.png", "water": 930.0},
]

## kind: rocket (flies straight, wind pushes it, bursts on contact),
## grenade (bounces, fuse), keg (placed at the feet, fuse), melee, skip.
const WEAPONS := {
	"launcher": {"name": "Bone Launcher", "kind": "rocket", "r": 46.0, "dmg": 50.0, "speed": 820.0},
	"grenade": {"name": "Skull Grenade", "kind": "grenade", "r": 44.0, "dmg": 48.0, "speed": 620.0, "bounce": 0.5},
	"keg": {"name": "Powder Keg", "kind": "keg", "r": 72.0, "dmg": 72.0, "fuse": 4.0, "retreat": 5.0},
	"shove": {"name": "Shove", "kind": "melee", "dmg": 20.0, "reach": 26.0},
	"skip": {"name": "Skip turn", "kind": "skip"},
}
const WEAPON_ORDER := ["launcher", "grenade", "keg", "shove", "skip"]

const TEAM_NAMES := ["Bone Brigade", "Grave Diggers", "Rattlebones", "Crypt Kickers"]
const UNIT_NAMES := [
	["Femur", "Tibia", "Rattles", "Marrow"],
	["Ulna", "Sternum", "Skully", "Jawbone"],
	["Patella", "Ribsy", "Coccyx", "Clavicle"],
	["Radius", "Mandible", "Bonnie", "Spine"],
]

var terrain := Terrain.new()
var rng := RandomNumberGenerator.new()
var map_index := 0
var water_y := 930.0
var teams := []          # {name, cpu (0 = human, 1..3 = level), side, next}
var units := []          # see _new_unit
var projectiles := []    # {kind, w, pos, vel, fuse, owner, age, rest}
var phase := "intro"     # intro, aim, retreat, settle, over
var timer := TURN_TIME
var phase_t := 0.0
var calm_t := 0.0
var wind := 0.0
var turn_team := 0
var active := -1         # index into units
var weapon := "launcher"
var fuse := 3
var turn_no := 0
var winner := -2         # -2 playing, -1 draw, else side
var fired := false
var hurt_active := false
var events := []

func new_match(map_i: int, team_cfg: Array, per_team: int, seed_: int = -1) -> bool:
	events = []
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	map_index = clampi(map_i, 0, MAPS.size() - 1)
	var m: Dictionary = MAPS[map_index]
	water_y = m["water"]
	if not terrain.load_map(m["path"]):
		return false
	teams = []
	units = []
	projectiles = []
	for i in team_cfg.size():
		var c: Dictionary = team_cfg[i]
		teams.append({"name": c.get("name", TEAM_NAMES[i % 4]), "cpu": int(c.get("cpu", 0)),
				"side": int(c.get("side", i)), "color": int(c.get("color", i)), "next": 0})
	var spots := terrain.spawn_spots(team_cfg.size() * per_team, water_y, 150.0, rng)
	spots.shuffle()
	var k := 0
	for n in per_team:
		for t in teams.size():
			var p: Vector2 = spots[k] if k < spots.size() else Vector2(200 + k * 120, 200)
			k += 1
			units.append(_new_unit(t, UNIT_NAMES[t % 4][n % 4], p))
	for u in units:
		u["facing"] = 1 if u["pos"].x < terrain.w / 2.0 else -1
	turn_team = rng.randi_range(0, teams.size() - 1)
	turn_no = 0
	winner = -2
	_new_wind()
	_begin_turn()
	return true

func _new_unit(team: int, name_: String, p: Vector2) -> Dictionary:
	return {"team": team, "name": name_, "pos": p, "vel": Vector2.ZERO, "hp": 100, "alive": true,
			"air": true, "facing": 1, "aim": 20.0, "walk_acc": 0.0, "turn_t": 0.0, "drowned": false}

# -- queries ----------------------------------------------------------------
func unit() -> Dictionary:
	return units[active] if active >= 0 and active < units.size() else {}

func centre(u: Dictionary) -> Vector2:
	return u["pos"] + Vector2(0, -UNIT_C)

func team_hp(t: int) -> int:
	var s := 0
	for u in units:
		if u["team"] == t and u["alive"]:
			s += maxi(0, u["hp"])
	return s

func alive_in(t: int) -> int:
	var n := 0
	for u in units:
		if u["team"] == t and u["alive"]:
			n += 1
	return n

func sudden_death() -> bool:
	return turn_no > SUDDEN_TURN

func is_cpu_turn() -> bool:
	return phase in ["intro", "aim"] and teams[turn_team]["cpu"] > 0

func can_act() -> bool:
	return phase == "aim" and not unit().is_empty() and unit()["alive"]

func can_move() -> bool:
	return phase in ["aim", "retreat"] and not unit().is_empty() and unit()["alive"] and not unit()["air"]

func aim_dir(u: Dictionary) -> Vector2:
	var a := deg_to_rad(u["aim"])
	return Vector2(cos(a) * u["facing"], -sin(a))

func muzzle(u: Dictionary) -> Vector2:
	return centre(u) + aim_dir(u) * 16.0

# -- player actions -----------------------------------------------------------
func set_weapon(w: String) -> void:
	if WEAPONS.has(w) and phase in ["intro", "aim"]:
		weapon = w

func set_fuse(f: int) -> void:
	fuse = clampi(f, 1, 5)

func aim_by(delta_deg: float) -> void:
	if not can_act():
		return
	var u := unit()
	u["aim"] = clampf(u["aim"] + delta_deg, -85.0, 89.0)

func set_aim(deg: float) -> void:
	if can_act():
		unit()["aim"] = clampf(deg, -85.0, 89.0)

func face(dir: int) -> void:
	if not can_move() or dir == 0:
		return
	var u := unit()
	if u["facing"] != dir:
		u["facing"] = dir
		u["turn_t"] = TURN_DELAY

## Walks the active skeleton; returns true while it actually moved.
func walk(dir: int, dt: float) -> bool:
	if not can_move() or dir == 0:
		return false
	var u := unit()
	if u["facing"] != dir:
		face(dir)
		return false
	if u["turn_t"] > 0.0:
		return false
	u["walk_acc"] += WALK_SPEED * dt
	var moved := false
	while u["walk_acc"] >= 1.0:
		u["walk_acc"] -= 1.0
		if not _step_walk(u, dir):
			u["walk_acc"] = 0.0
			break
		moved = true
		if u["air"]:
			break
	return moved

func jump() -> void:
	if not can_move():
		return
	var u := unit()
	u["air"] = true
	u["vel"] = Vector2(JUMP_V.x * u["facing"], JUMP_V.y)
	u["pos"].y -= 2
	events.append({"t": "jump", "u": active})

## Fires the chosen weapon; power 0..1.
func fire(power: float) -> void:
	if not can_act():
		return
	var u := unit()
	var w: Dictionary = WEAPONS[weapon]
	match w["kind"]:
		"skip":
			_end_turn()
			return
		"rocket", "grenade":
			var v: Vector2 = aim_dir(u) * w["speed"] * clampf(power, 0.08, 1.0)
			projectiles.append({"kind": w["kind"], "w": weapon, "pos": muzzle(u), "vel": v,
					"fuse": float(fuse), "owner": active, "age": 0.0, "rest": false})
		"keg":
			var p: Vector2 = u["pos"] + Vector2(10 * u["facing"], -8)
			projectiles.append({"kind": "keg", "w": weapon, "pos": p, "vel": Vector2(30 * u["facing"], -40),
					"fuse": w["fuse"], "owner": active, "age": 0.0, "rest": false})
		"melee":
			_shove(u, w)
	events.append({"t": "fire", "u": active, "w": weapon})
	fired = true
	phase = "retreat"
	phase_t = float(w.get("retreat", RETREAT))

func _shove(u: Dictionary, w: Dictionary) -> void:
	events.append({"t": "punch", "u": active})
	for i in units.size():
		var o: Dictionary = units[i]
		if i == active or not o["alive"]:
			continue
		var d: Vector2 = centre(o) - centre(u)
		if d.length() < w["reach"] and d.x * u["facing"] >= -4.0:
			_hurt(i, int(w["dmg"]))
			o["air"] = true
			o["vel"] = Vector2(270.0 * u["facing"], -210.0)

# -- the clock --------------------------------------------------------------
## Events from player actions since the last step are returned too.
func step(dt: float) -> Array:
	if phase == "over":
		_step_units(dt)
		return _take_events()
	dt = minf(dt, 0.05)
	match phase:
		"intro":
			phase_t -= dt
			if phase_t <= 0.0:
				phase = "aim"
		"aim":
			timer -= dt
			if timer <= 0.0:
				timer = 0.0
				events.append({"t": "timeout"})
				_end_turn()
		"retreat":
			phase_t -= dt
			if phase_t <= 0.0 and projectiles.is_empty():
				_end_turn()
		"settle":
			phase_t += dt
			if projectiles.is_empty() and _all_still():
				calm_t += dt
				if calm_t > 0.45:
					_resolve()
			else:
				calm_t = 0.0
				if phase_t > 12.0:
					projectiles = []          # safety net: a stuck shot never blocks the match
	var u := unit()
	if not u.is_empty() and u["turn_t"] > 0.0:
		u["turn_t"] -= dt
	_step_projectiles(dt)
	_step_units(dt)
	return _take_events()

func _take_events() -> Array:
	var out := events
	events = []
	return out

func _all_still() -> bool:
	for u in units:
		if u["alive"] and u["air"]:
			return false
	return true

func _end_turn() -> void:
	phase = "settle"
	calm_t = 0.0
	phase_t = 0.0

## Everything has stopped: dead skeletons fall, a winner is checked, next turn.
func _resolve() -> void:
	# sudden death: the sea rises between turns and takes whoever it reaches
	if turn_no >= SUDDEN_TURN:
		if turn_no == SUDDEN_TURN:
			events.append({"t": "sudden"})
		water_y -= RISE
		events.append({"t": "rise", "y": water_y})
		for i in units.size():
			if units[i]["alive"] and units[i]["pos"].y > water_y + 4.0:
				_drown(i)
	for i in units.size():
		var u: Dictionary = units[i]
		if u["alive"] and u["hp"] <= 0:
			u["alive"] = false
			u["hp"] = 0
			events.append({"t": "death", "u": i})
	var sides := {}
	for t in teams.size():
		if alive_in(t) > 0:
			sides[teams[t]["side"]] = true
	if sides.size() <= 1:
		phase = "over"
		winner = sides.keys()[0] if sides.size() == 1 else -1
		events.append({"t": "over", "winner": winner})
		return
	_next_team()
	_new_wind()
	_begin_turn()

func _next_team() -> void:
	for k in teams.size():
		turn_team = (turn_team + 1) % teams.size()
		if alive_in(turn_team) > 0:
			return

func _begin_turn() -> void:
	var t: Dictionary = teams[turn_team]
	var mine := []
	for i in units.size():
		if units[i]["team"] == turn_team:
			mine.append(i)
	active = -1
	for k in mine.size():
		var i: int = mine[(t["next"] + k) % mine.size()]
		if units[i]["alive"]:
			active = i
			t["next"] = (mine.find(i) + 1) % mine.size()
			break
	turn_no += 1
	timer = TURN_TIME
	phase = "intro"
	phase_t = INTRO_TIME
	fired = false
	hurt_active = false
	if WEAPONS[weapon]["kind"] == "skip":
		weapon = "launcher"
	events.append({"t": "turn", "u": active})

func _new_wind() -> void:
	wind = clampf(rng.randfn(0.0, 0.45), -1.0, 1.0)
	wind = snappedf(wind, 0.05)

# -- units -------------------------------------------------------------------
func _body_hits(feet: Vector2) -> bool:
	for k in [0, 4, 8, 12, 16, 20]:
		if terrain.is_solid(feet.x, feet.y - k):
			return true
	for k in [7, 13, 18]:
		if terrain.is_solid(feet.x - 4, feet.y - k) or terrain.is_solid(feet.x + 4, feet.y - k):
			return true
	return false

func _step_walk(u: Dictionary, dir: int) -> bool:
	var nx: float = u["pos"].x + dir
	var y: float = u["pos"].y
	if nx < 2 or nx > terrain.w - 3:
		return false
	for up in range(0, CLIMB + 1):
		var ny := y - up
		if _body_hits(Vector2(nx, ny)):
			continue
		var fy := ny
		var d := 0
		while d < CLIMB and not terrain.is_solid(nx, fy + 1):
			fy += 1
			d += 1
		u["pos"] = Vector2(nx, fy)
		if not terrain.is_solid(nx, fy + 1):
			u["air"] = true
			u["vel"] = Vector2(dir * WALK_SPEED, 0)
		return true
	return false

## Standing on something: ground under the feet, or the body wedged against
## a slope (so a skeleton on a steep bank rests instead of bouncing forever).
func _on_ground(u: Dictionary) -> bool:
	var p: Vector2 = u["pos"]
	for dx in [0, -3, 3, -6, 6]:
		if terrain.is_solid(p.x + dx, p.y + 1) or terrain.is_solid(p.x + dx, p.y + 3):
			return true
	return false

func _wedged(u: Dictionary) -> bool:
	return terrain.circle_hits(centre(u) + Vector2(0, 2), UNIT_R + 1.0)

func _step_units(dt: float) -> void:
	for i in units.size():
		var u: Dictionary = units[i]
		if not u["alive"]:
			continue
		if u["pos"].y > water_y + 4.0:
			_drown(i)
			continue
		if not u["air"]:
			if not _on_ground(u) and not _wedged(u):
				u["air"] = true
				u["vel"] = Vector2.ZERO
			continue
		u["air_t"] = u.get("air_t", 0.0) + dt
		if u["air_t"] > 6.0 and u["vel"].length() < 60.0:
			# safety net: never wait forever on a skeleton that can't settle
			u["air"] = false
			u["vel"] = Vector2.ZERO
			u["air_t"] = 0.0
			continue
		u["vel"].y += GRAVITY * dt
		var v: Vector2 = u["vel"]
		var n := int(ceil(v.length() * dt)) + 1
		var h := dt / n
		for s in n:
			var np: Vector2 = u["pos"] + u["vel"] * h
			var c := np + Vector2(0, -UNIT_C)
			if terrain.circle_hits(c, UNIT_R):
				var nrm := terrain.normal_at(c, UNIT_R + 2.0)
				if nrm.y < -0.55 and u["vel"].y > 0.0:
					_land(i)
				else:
					u["vel"] = u["vel"].bounce(nrm) * 0.35
					if u["vel"].length() < 25.0:
						_land(i)
				break
			u["pos"] = np
		_unstick(u)
		if u["air"] and (u["pos"].y > water_y or u["pos"].x < -150 or u["pos"].x > terrain.w + 150):
			_drown(i)

## Pushes a unit up out of ground that formed round it.
func _unstick(u: Dictionary) -> void:
	var k := 0
	while k < 24 and terrain.circle_hits(u["pos"] + Vector2(0, -UNIT_C), UNIT_R - 1.0):
		u["pos"].y -= 1
		k += 1

func _land(i: int) -> void:
	var u: Dictionary = units[i]
	var vy: float = u["vel"].y
	var k := 0
	while k < 14 and not terrain.is_solid(u["pos"].x, u["pos"].y + 1):
		u["pos"].y += 1
		k += 1
		if _body_hits(u["pos"]):
			u["pos"].y -= 1
			break
	if not _on_ground(u) and not (_wedged(u) and u["vel"].length() < 40.0):
		u["vel"] = Vector2(u["vel"].x * 0.5, 30.0)
		return
	u["air"] = false
	u["vel"] = Vector2.ZERO
	u["air_t"] = 0.0
	var hard := vy > SAFE_FALL
	events.append({"t": "land", "u": i, "hard": hard})
	if hard:
		_hurt(i, mini(40, int((vy - SAFE_FALL) * 0.12) + 4))

func _drown(i: int) -> void:
	var u: Dictionary = units[i]
	u["alive"] = false
	u["hp"] = 0
	u["drowned"] = true
	events.append({"t": "splash", "pos": Vector2(u["pos"].x, water_y), "u": i})
	events.append({"t": "death", "u": i})
	if i == active and phase in ["aim", "intro"]:
		_end_turn()

func _hurt(i: int, n: int) -> void:
	if n <= 0:
		return
	var u: Dictionary = units[i]
	u["hp"] -= n
	events.append({"t": "damage", "u": i, "n": n})
	if i == active and phase in ["aim", "intro"]:
		hurt_active = true
		_end_turn()

# -- projectiles ------------------------------------------------------------
func _step_projectiles(dt: float) -> void:
	var keep := []
	for p in projectiles:
		if _step_projectile(p, dt, true):
			keep.append(p)
	projectiles = keep

## One projectile tick. `live` false = a dry run for the computer's aim
## (no blasts, returns false when it would have burst; p["hit"] = where).
func _step_projectile(p: Dictionary, dt: float, live: bool) -> bool:
	p["age"] += dt
	var kind: String = p["kind"]
	var w: Dictionary = WEAPONS[p["w"]]
	if kind != "rocket":
		p["fuse"] -= dt
		if p["fuse"] <= 0.0:
			return _burst(p, p["pos"], live)
	if p["rest"]:
		if not terrain.is_solid(p["pos"].x, p["pos"].y + 4):
			p["rest"] = false
		else:
			return true
	p["vel"].y += GRAVITY * dt
	if kind == "rocket":
		p["vel"].x += wind * WIND_ACC * dt
	var n := int(ceil(p["vel"].length() * dt / (1.5 if live else 3.0))) + 1   # dry runs: coarser, twice as cheap
	var h := dt / n
	for s in n:
		var np: Vector2 = p["pos"] + p["vel"] * h
		if kind == "rocket":
			if terrain.is_solid(np.x, np.y) or _hits_unit(np, p["owner"], p["age"]):
				return _burst(p, np, live)
		elif terrain.is_solid(np.x, np.y):
			var nrm := terrain.normal_at(np, 4.0)
			var bounce: float = 0.2 if kind == "keg" else w.get("bounce", 0.5)
			var speed: float = p["vel"].length()
			p["vel"] = p["vel"].bounce(nrm) * bounce
			if live and speed > 90.0:
				events.append({"t": "bounce", "pos": np})
			if p["vel"].length() < 22.0 and nrm.y < -0.4:
				p["vel"] = Vector2.ZERO
				p["rest"] = true
			break
		p["pos"] = np
	var q: Vector2 = p["pos"]
	if q.y > water_y or q.x < -300 or q.x > terrain.w + 300:
		if live:
			events.append({"t": "splash", "pos": Vector2(q.x, water_y)})
		p["hit"] = null
		return false
	return true

func _hits_unit(pos: Vector2, owner: int, age: float) -> bool:
	for i in units.size():
		var u: Dictionary = units[i]
		if not u["alive"] or (i == owner and age < 0.25):
			continue
		if pos.distance_to(centre(u)) < UNIT_R + 3.0:
			return true
	return false

func _burst(p: Dictionary, at: Vector2, live: bool) -> bool:
	p["hit"] = at
	if live:
		var w: Dictionary = WEAPONS[p["w"]]
		explode(at, w["r"], w["dmg"])
	return false

func explode(at: Vector2, r: float, dmg: float) -> void:
	terrain.carve(at, r)
	events.append({"t": "explode", "pos": at, "r": r})
	var reach := r * 1.35
	for i in units.size():
		var u: Dictionary = units[i]
		if not u["alive"]:
			continue
		var d: Vector2 = centre(u) - at
		var dist := d.length()
		if dist >= reach:
			continue
		var k := 1.0 - dist / reach
		_hurt(i, int(ceil(dmg * k)))
		var dir := d.normalized() if dist > 0.5 else Vector2.UP
		dir = (dir + Vector2(0, -0.55)).normalized()
		u["air"] = true
		u["vel"] = dir * (dmg * 6.5 * k + 70.0)
	for p in projectiles:
		var d2: Vector2 = p["pos"] - at
		if d2.length() < reach:
			p["rest"] = false
			p["vel"] += (d2.normalized() if d2.length() > 0.5 else Vector2.UP) * 260.0 * (1.0 - d2.length() / reach)

## Where a shot would burst (null = lost in the sea), for the computer.
func predict(w: String, from: Vector2, vel: Vector2, fuse_s: float, owner: int) -> Variant:
	var wd: Dictionary = WEAPONS[w]
	var p := {"kind": wd["kind"], "w": w, "pos": from, "vel": vel, "fuse": fuse_s, "owner": owner,
			"age": 0.0, "rest": false}
	var t := 0.0
	while t < 6.0:
		if not _step_projectile(p, 1.0 / 24.0, false):
			return p.get("hit")
		t += 1.0 / 24.0
	return p["pos"]

# -- save / resume ----------------------------------------------------------
func to_dict() -> Dictionary:
	var us := []
	for u in units:
		us.append({"team": u["team"], "name": u["name"], "x": u["pos"].x, "y": u["pos"].y, "hp": u["hp"],
				"alive": u["alive"], "facing": u["facing"], "aim": u["aim"], "drowned": u["drowned"]})
	return {"v": 1, "map": map_index, "teams": teams.duplicate(true), "units": us, "turn_team": turn_team,
			"active": active, "wind": wind, "water": water_y, "weapon": weapon, "fuse": fuse, "turn_no": turn_no,
			"solid": Marshalls.raw_to_base64(terrain.to_png()),
			"scorch": Marshalls.raw_to_base64(terrain.scorch_png())}

func from_dict(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 1:
		return false
	events = []
	map_index = int(d["map"])
	water_y = MAPS[clampi(map_index, 0, MAPS.size() - 1)]["water"]
	if not terrain.from_png(Marshalls.base64_to_raw(d["solid"]), Marshalls.base64_to_raw(d["scorch"])):
		return false
	teams = d["teams"]
	for t in teams:
		t["cpu"] = int(t["cpu"])
		t["side"] = int(t["side"])
		t["color"] = int(t["color"])
		t["next"] = int(t["next"])
	units = []
	for e in d["units"]:
		var u := _new_unit(int(e["team"]), e["name"], Vector2(e["x"], e["y"]))
		u["hp"] = int(e["hp"])
		u["alive"] = e["alive"]
		u["facing"] = int(e["facing"])
		u["aim"] = float(e["aim"])
		u["drowned"] = e.get("drowned", false)
		units.append(u)
	projectiles = []
	turn_team = int(d["turn_team"])
	active = int(d["active"])
	wind = float(d["wind"])
	water_y = float(d.get("water", water_y))
	weapon = d.get("weapon", "launcher")
	fuse = int(d.get("fuse", 3))
	turn_no = int(d.get("turn_no", 1))
	winner = -2
	timer = TURN_TIME
	phase = "intro"
	phase_t = INTRO_TIME
	fired = false
	return true

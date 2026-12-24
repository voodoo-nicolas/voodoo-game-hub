extends RefCounted

## Star Runner: a rail shooter. The ship flies forward on its own; the
## player steers it across the screen while it fires ahead. Things come at
## it out of the distance: fighters, drones, divers, mines, gunships, rocks,
## towers, sky bridges, rings to fly through, power-ups, and a boss at the end
## of every stage. Pure logic: x / y across the view (y grows downwards, the
## ground is at GROUND_Y), z = distance ahead of the ship (the ship is at z 0,
## things appear at FAR).
##
## Owner 2026-12-02 ("give me power ups!"): weapons (twin, spread, pulse, rail,
## homing; picking the same one again levels it up to 3), timed powers (rapid
## fire, wingmen), shield and extra-ship pickups, four specials on the Bomb
## button (nova, EMP, missile swarm, barrier), ring chains (every 3rd ring in a
## row hands out a power-up), more enemy types, three boss types with phases,
## and a 4th stage look: the skyline, flown half-way up the towers.

const X_MAX := 1.6
const Y_MIN := -1.15
const Y_MAX := 1.0
const GROUND_Y := 1.45
const FAR := 60.0
const LASER_SPEED := 70.0
const STAGE_TIME := 48.0      # seconds of flying before the boss
const MAX_SHIELD := 100
const MAX_BOMBS := 5
const BOMB_REACH := 45.0
## Easy / Normal / Hard.
const DIFFS := [
	{"fire": 0.75, "dmg": 0.85, "spawn": 0.85},
	{"fire": 1.25, "dmg": 1.35, "spawn": 1.05},
	{"fire": 1.7, "dmg": 1.75, "spawn": 1.25},
]
## Stage looks cycle: planet (street canyon), skyline (half-way up the towers),
## rock belt (over the roofs), deep space (high above).
const STAGES := ["planet", "skyline", "belt", "space"]
const WEAPONS := ["twin", "spread", "pulse", "rail", "homing"]
const SPECIALS := ["nova", "emp", "swarm", "barrier"]
const BOSSES := ["core", "carrier", "hydra"]
## Things lasers can hit.
const TARGETS := ["fighter", "ace", "rock", "drone", "gunship", "mine", "diver"]
const POINTS := {"fighter": 100, "rock": 60, "ace": 250, "drone": 50, "gunship": 400, "mine": 80, "diver": 150}
## Chance a kill drops a power-up.
const DROP := {"fighter": 0.03, "rock": 0.03, "ace": 0.25, "drone": 0.015, "gunship": 1.0, "mine": 0.0, "diver": 0.08}

var diff: int = 1
var stage: int = 1
var score: int = 0
var ships: int = 3
var shield: int = MAX_SHIELD
var bombs: int = 3
var special := "nova"         # what the Bomb button does
var weapon := "twin"
var wlevel: int = 1           # 1..3
var rapid_t: float = 0.0      # timed powers (seconds left)
var wing_t: float = 0.0
var barrier_t: float = 0.0
var emp_t: float = 0.0
var ring_chain: int = 0
var last_power := ""          # the power-up just picked (for the banner)
var state := "play"           # play, dead, clear, over
var ship := Vector2(0.0, 0.45)
var ship_vx: float = 0.0      # for banking
var y_lo: float = Y_MIN       # the game narrows these so the ship stays on screen
var y_hi: float = Y_MAX
var objects: Array = []       # {"kind", "x", "y", "z", "r", "hp", "t", "sway", "cool", "hit", ...}
var lasers: Array = []        # {"x", "y", "z", "vx", "vy", "v", "dmg", "w", "r", "pierce", "home", "hits"}
var bolts: Array = []         # {"x", "y", "z", "vx", "vy", "vz"}
var boss: Dictionary = {}
var stage_t: float = 0.0
var speed: float = 24.0
var invuln: float = 0.0
var travelled: float = 0.0    # for the scrolling ground
var stage_kills: int = 0
var _fire_t: float = 0.0
var _spawn_t: float = 1.0
var _drought: float = 0.0     # seconds since the last power-up showed up
var rng := RandomNumberGenerator.new()

func reset(p_diff: int = 1, seed_: int = -1) -> void:
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	diff = clampi(p_diff, 0, DIFFS.size() - 1)
	stage = 1
	score = 0
	ships = 3
	bombs = 3
	special = "nova"
	weapon = "twin"
	wlevel = 1
	start_stage()

func look() -> String:
	return STAGES[(stage - 1) % STAGES.size()]

func boss_type() -> String:
	return BOSSES[(stage - 1) % BOSSES.size()]

func start_stage() -> void:
	objects = []
	lasers = []
	bolts = []
	boss = {}
	stage_t = 0.0
	stage_kills = 0
	speed = 24.0 + minf(16.0, (stage - 1) * 2.5)
	shield = MAX_SHIELD
	ship = Vector2(0.0, clampf(0.45, y_lo, y_hi))
	invuln = 1.5
	rapid_t = 0.0
	wing_t = 0.0
	barrier_t = 0.0
	emp_t = 0.0
	ring_chain = 0
	_spawn_t = 1.2
	_drought = 0.0
	state = "play"

## Moves the ship by d (in view units), kept inside the flying box.
func steer(d: Vector2) -> void:
	var old := ship.x
	ship = Vector2(clampf(ship.x + d.x, -X_MAX, X_MAX), clampf(ship.y + d.y, y_lo, y_hi))
	ship_vx = lerpf(ship_vx, (ship.x - old) * 30.0, 0.5)

## Narrows the vertical flying room (wide screens: the ship must stay in view).
func set_y_room(lo: float, hi: float) -> void:
	y_lo = clampf(lo, Y_MIN, Y_MAX - 0.4)
	y_hi = clampf(hi, y_lo + 0.4, Y_MAX)
	ship.y = clampf(ship.y, y_lo, y_hi)

# ---------- specials (the Bomb button) ----------

func bomb() -> bool:
	if bombs <= 0 or state != "play":
		return false
	bombs -= 1
	match special:
		"emp":
			# Every bolt gone, everything ahead takes 2 and freezes; the boss is stunned.
			bolts = []
			for o in objects:
				if o.kind in TARGETS and o.z < FAR:
					o.hp -= 2
					o.hit = 0.3
					if o.hp <= 0:
						o.dead = true
						_on_kill(o)
			objects = objects.filter(func(o): return not o.get("dead", false))
			emp_t = 5.0
			if not boss.is_empty():
				_damage_boss(4)
				boss.stun = 4.0
		"swarm":
			for k in 18:
				var a := TAU * k / 18.0
				lasers.append(_shot(ship.x + cos(a) * 0.3, ship.y + sin(a) * 0.2, "missile", 3,
					{"v": 38.0, "vx": cos(a) * 2.5, "vy": sin(a) * 2.0, "home": true, "r": 0.12}))
		"barrier":
			barrier_t = 7.0
			bolts = []
		_:
			var keep: Array = []
			for o in objects:
				if o.z < BOMB_REACH and o.kind in TARGETS:
					_on_kill(o)
				else:
					keep.append(o)
			objects = keep
			bolts = []
			if not boss.is_empty():
				_damage_boss(10)
	_flush_drops()
	return true

# ---------- one frame ----------

## Returns events: "fire", "fire_heavy", "missile", "kill", "hit" (we hit
## something that survived), "hurt", "block" (the barrier soaked a hit),
## "boom" (a mine went off), "ring", "ring_bonus", "power" (see last_power),
## "boss", "boss_hit", "boss_phase", "boss_down", "dead", "clear".
func step(dt: float) -> Array:
	var ev: Array = []
	if state != "play":
		return ev
	stage_t += dt
	travelled += speed * dt
	invuln = maxf(0.0, invuln - dt)
	rapid_t = maxf(0.0, rapid_t - dt)
	wing_t = maxf(0.0, wing_t - dt)
	barrier_t = maxf(0.0, barrier_t - dt)
	emp_t = maxf(0.0, emp_t - dt)
	_drought += dt
	ship_vx = lerpf(ship_vx, 0.0, minf(1.0, dt * 6.0))
	_fire_t -= dt
	if _fire_t <= 0.0:
		_fire(ev)
	_spawn(dt, ev)
	_step_objects(dt, ev)
	_step_boss(dt, ev)
	_step_lasers(dt, ev)
	_step_bolts(dt, ev)
	if shield <= 0 and state == "play":
		state = "dead"
		ships -= 1
		wlevel = maxi(1, wlevel - 1)
		rapid_t = 0.0
		wing_t = 0.0
		ev.append("dead")
	return ev

func _shot(x: float, y: float, w: String, dmg: int, extra: Dictionary = {}) -> Dictionary:
	var l := {"x": x, "y": y, "z": 0.5, "vx": 0.0, "vy": 0.0, "v": LASER_SPEED, "dmg": dmg, "w": w,
		"r": 0.08, "pierce": false, "home": false, "hits": []}
	l.merge(extra, true)
	return l

## One volley of the current weapon (plus the wingmen's).
func _fire(ev: Array) -> void:
	var y := ship.y + 0.02
	var every := 0.16
	var sound := "fire"
	match weapon:
		"spread":
			every = 0.2
			var n: int = [3, 5, 7][wlevel - 1]
			for k in n:
				var off := k - (n - 1) / 2.0
				lasers.append(_shot(ship.x + off * 0.04, y, "spread", 1, {"vx": off * 1.1, "vy": -absf(off) * 0.05}))
		"pulse":
			every = 0.3
			lasers.append(_shot(ship.x, y, "pulse", 2 + wlevel, {"v": 55.0, "r": 0.2 + 0.03 * wlevel}))
			sound = "fire_heavy"
		"rail":
			every = 0.24 if wlevel < 3 else 0.18
			var xs: Array = [0.0] if wlevel == 1 else [-0.1, 0.1]
			for sx in xs:
				lasers.append(_shot(ship.x + sx, y, "rail", 2, {"v": 110.0, "pierce": true}))
			sound = "fire_heavy"
		"homing":
			every = 0.32
			lasers.append(_shot(ship.x, y, "twin", 1))
			for k in wlevel + 1:
				var side := -1.0 if k % 2 == 0 else 1.0
				lasers.append(_shot(ship.x + side * 0.2, y + 0.05, "missile", 2,
					{"v": 42.0, "vx": side * (1.2 + k * 0.4), "vy": -0.6, "home": true, "r": 0.12}))
			sound = "missile"
		_:
			every = 0.16 if wlevel < 3 else 0.12
			var xs: Array = [-0.12, 0.12] if wlevel == 1 else [-0.28, -0.1, 0.1, 0.28]
			for sx in xs:
				lasers.append(_shot(ship.x + sx, y, "twin", 1))
	if wing_t > 0.0:
		for sx in [-0.6, 0.6]:
			lasers.append(_shot(ship.x + sx, y + 0.12, "wing", 1))
	if rapid_t > 0.0:
		every *= 0.55
	_fire_t = every
	ev.append(sound)

# ---------- what comes at us ----------

func _spawn(dt: float, ev: Array) -> void:
	if stage_t >= STAGE_TIME:
		if boss.is_empty() and _no_threats():
			_spawn_boss()
			ev.append("boss")
		return
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	var d: Dictionary = DIFFS[diff]
	_spawn_t = rng.randf_range(0.9, 1.6) / (d.spawn * (1.0 + 0.08 * (stage - 1)))
	var lk := look()
	var r := rng.randf()
	# A power-up on its own now and then (and surely after a long dry spell).
	if _drought > 18.0 or r < 0.04:
		_add_power(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6), FAR)
		return
	if r < 0.15:
		_ring_trail()
		return
	match lk:
		"planet":
			if r < 0.42:
				_tower_row(-0.2)
				return
		"skyline":
			if r < 0.33:
				_add("bridge", 0.0, rng.randf_range(-0.55, 0.65), 0.22, 99)
				return
			if r < 0.45:
				_tower_row(rng.randf_range(0.25, 0.6))
				return
		"belt":
			if r < 0.45:
				for k in rng.randi_range(1, 3):
					_add("rock", rng.randf_range(-1.5, 1.5), rng.randf_range(-1.0, 0.9), rng.randf_range(0.3, 0.5), 3)
				return
			if r < 0.55:
				for k in rng.randi_range(2, 4):
					var m := _add("mine", rng.randf_range(-1.4, 1.4), rng.randf_range(-0.9, 0.8), 0.26, 2)
					m.z += k * 3.0
				return
		"space":
			if r < 0.25:
				for k in rng.randi_range(1, 3):
					var m := _add("mine", rng.randf_range(-1.4, 1.4), rng.randf_range(-0.9, 0.8), 0.26, 2)
					m.z += k * 3.0
				return
	# Enemy mix: more of the tough ones as the stages go by.
	var e := rng.randf()
	var tough := minf(0.12, 0.02 * stage)
	if e < 0.36:
		_squadron()
	elif e < 0.56:
		_drone_snake()
	elif e < 0.74:
		for k in rng.randi_range(1, 2 + mini(stage, 3) / 2):
			var o := _add("diver", rng.randf_range(-1.2, 1.2), rng.randf_range(-0.9, 0.3), 0.26, 2)
			o.z += k * 4.0
	elif e < 0.93 - tough:
		var o := _add("ace", rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 0.4), 0.34, 4)
		o.sway = 2.0
	else:
		var o := _add("gunship", rng.randf_range(-0.8, 0.8), rng.randf_range(-0.7, 0.2), 0.5, 10 + stage * 2)
		o.hover = rng.randf_range(2.5, 4.0)

func _no_threats() -> bool:
	for o in objects:
		if o.kind != "power":
			return false
	return true

func _squadron() -> void:
	var n := rng.randi_range(3, 5)
	var cy := rng.randf_range(-0.8, 0.5)
	var v := rng.randf() < 0.5
	for k in n:
		var off := k - (n - 1) / 2.0
		var o := _add("fighter", off * 0.6, cy + (absf(off) * 0.25 if v else 0.0), 0.3, 1)
		o.z += absf(off) * 2.0 if v else 0.0
		o.sway = rng.randf_range(0.6, 1.4)

## A snake of small drones weaving one after the other.
func _drone_snake() -> void:
	var x0 := rng.randf_range(-0.6, 0.6)
	var y0 := rng.randf_range(-0.8, 0.5)
	var ph := rng.randf() * TAU
	for k in 6:
		var o := _add("drone", x0, y0, 0.2, 1)
		o.z += k * 2.4
		o.t = ph + k * 0.5

## A row of towers with a gap to fly through; top = how high they reach.
func _tower_row(top: float) -> void:
	var gap := rng.randi_range(0, 3)
	for k in 4:
		if k != gap:
			var o := _add("tower", -1.5 + k * 1.0, top, 0.42, 99)
			o.top = top

## Rings in a gentle curve, so a chain is there for the taking.
func _ring_trail() -> void:
	var n := rng.randi_range(1, 4)
	var x := rng.randf_range(-1.0, 1.0)
	var y := rng.randf_range(-0.6, 0.6)
	var dx := rng.randf_range(-0.25, 0.25)
	var dy := rng.randf_range(-0.15, 0.15)
	for k in n:
		var o := _add("ring", clampf(x + dx * k, -1.3, 1.3), clampf(y + dy * k, -0.8, 0.8), 0.55, 1)
		o.z += k * 7.0

func _add(kind: String, x: float, y: float, r: float, hp: int) -> Dictionary:
	var o := {"kind": kind, "x": x, "y": y, "z": FAR, "r": r, "hp": hp, "t": rng.randf() * TAU,
		"sway": 0.0, "cool": rng.randf_range(0.8, 2.5), "hit": 0.0, "x0": x, "y0": y}
	objects.append(o)
	return o

func _pick_power() -> String:
	var r := rng.randf()
	if r < 0.4:
		var w: String = WEAPONS[rng.randi_range(1, WEAPONS.size() - 1)]
		return "w_" + (weapon if rng.randf() < 0.3 else w)
	if r < 0.52:
		return "rapid"
	if r < 0.62:
		return "wing"
	if r < 0.77:
		return "shield"
	if r < 0.97:
		return "s_" + SPECIALS[rng.randi() % SPECIALS.size()]
	return "life"

func _add_power(x: float, y: float, z: float, pw: String = "") -> void:
	var o := _add("power", clampf(x, -1.3, 1.3), clampf(y, -0.8, 0.8), 0.3, 1)
	o.z = z
	o.pw = pw if pw != "" else _pick_power()
	_drought = 0.0

func _apply_power(pw: String, ev: Array) -> void:
	last_power = pw
	if pw.begins_with("w_"):
		var w := pw.substr(2)
		if w == weapon:
			wlevel = mini(3, wlevel + 1)
		weapon = w
	elif pw.begins_with("s_"):
		special = pw.substr(2)
		bombs = mini(MAX_BOMBS, bombs + 1)
	else:
		match pw:
			"rapid":
				rapid_t = 10.0
			"wing":
				wing_t = 15.0
			"shield":
				shield = mini(MAX_SHIELD, shield + 40)
			"life":
				ships = mini(5, ships + 1)
	score += 100
	ev.append("power")

func _on_kill(o: Dictionary) -> void:
	score += POINTS.get(o.kind, 0)
	stage_kills += 1
	if rng.randf() < DROP.get(o.kind, 0.0) or (_drought > 13.0 and o.kind != "mine"):
		# Collected later: dropped where it died, it drifts towards the ship.
		_pending_drops.append([o.x, o.y, maxf(8.0, o.z)])

var _pending_drops: Array = []

func _flush_drops() -> void:
	for p in _pending_drops:
		_add_power(p[0], p[1], p[2])
	_pending_drops = []

func _step_objects(dt: float, ev: Array) -> void:
	var d: Dictionary = DIFFS[diff]
	var frozen := emp_t > 0.0
	var keep: Array = []
	for o in objects:
		var old_z: float = o.z
		o.t += dt
		o.hit = maxf(0.0, o.hit - dt)
		var closing := speed
		var fires := false
		match o.kind:
			"fighter", "ace":
				closing = speed * (1.15 if o.kind == "fighter" else 0.7)
				o.x = clampf(o.x0 + sin(o.t * o.sway) * 0.5, -X_MAX - 0.4, X_MAX + 0.4)
				o.y = clampf(o.y0 + cos(o.t * o.sway * 0.8) * 0.3, Y_MIN, Y_MAX)
				if o.kind == "ace":
					# Aces close in slowly and line up with the ship.
					o.x0 = lerpf(o.x0, ship.x, dt * 0.6)
					o.y0 = lerpf(o.y0, ship.y, dt * 0.6)
				fires = true
			"drone":
				closing = speed * 1.05
				o.x = clampf(o.x0 + sin(o.t * 2.2) * 0.9, -X_MAX, X_MAX)
				o.y = clampf(o.y0 + sin(o.t * 4.4) * 0.15, Y_MIN, Y_MAX)
			"diver":
				# Hangs back, then dives straight at where the ship is.
				if o.z < 28.0:
					closing = speed * 1.5
					o.x = lerpf(o.x, ship.x, dt * 2.4)
					o.y = lerpf(o.y, ship.y, dt * 2.4)
				else:
					closing = speed * 0.8
			"gunship":
				# Slides in, hovers a while pounding away, then moves on.
				if o.z > 18.0 or o.hover <= 0.0:
					closing = speed * 0.55
				else:
					closing = 0.0 if not frozen else speed * 0.3
					o.hover -= dt
				o.x = clampf(o.x0 + sin(o.t * 0.7) * 0.7, -X_MAX, X_MAX)
				fires = true
			"mine":
				o.y = o.y0 + sin(o.t * 1.3) * 0.12
				o.x = o.x0 + cos(o.t * 0.9) * 0.1
			"rock":
				o.y = o.y0 + sin(o.t * 0.7) * 0.1
			"power":
				closing = speed * 0.7
				if o.z < 26.0:
					# A gentle magnet: hard to miss once it's close.
					o.x = lerpf(o.x, ship.x, dt * 1.4)
					o.y = lerpf(o.y, ship.y, dt * 1.4)
		if frozen and o.kind in TARGETS:
			closing *= 0.5
			fires = false
		if fires:
			o.cool -= dt * d.fire
			if o.cool <= 0.0 and o.z > 8.0 and o.z < 45.0:
				match o.kind:
					"fighter":
						o.cool = rng.randf_range(1.6, 3.0)
						_shoot_from(o.x, o.y, o.z)
					"ace":
						o.cool = 0.9
						_shoot_from(o.x, o.y, o.z)
					"gunship":
						o.cool = 1.6
						for off in [-0.35, 0.0, 0.35]:
							_shoot_from(o.x, o.y, o.z, off)
		o.z -= closing * dt
		# A mine close by goes off.
		if o.kind == "mine" and o.z < 3.0 and o.z > -1.0:
			var dm := Vector2(o.x - ship.x, o.y - ship.y).length()
			if dm < 0.7:
				if dm < 0.55:
					_hurt(int(22 * d.dmg), ev)
				ev.append("boom")
				o.boomed = true
				continue
		# Crossing the ship's plane: rings and power-ups are collected, anything else may hit.
		if old_z > 0.0 and o.z <= 0.0:
			var dx: float = absf(o.x - ship.x)
			var dy: float = absf(o.y - ship.y)
			match o.kind:
				"ring":
					if Vector2(dx, dy).length() < o.r:
						ring_chain += 1
						shield = mini(MAX_SHIELD, shield + 15)
						score += 50 * ring_chain
						ev.append("ring")
						if ring_chain % 3 == 0:
							_apply_power(_pick_power(), ev)
							ev.append("ring_bonus")
					else:
						ring_chain = 0
				"power":
					if Vector2(dx, dy).length() < 0.55:
						_apply_power(o.pw, ev)
						continue
				"tower":
					if dx < 0.3 and ship.y > float(o.get("top", -0.2)):
						_hurt(int(30 * d.dmg), ev)
				"bridge":
					if absf(o.y - ship.y) < o.r + 0.06:
						_hurt(int(30 * d.dmg), ev)
				_:
					if dx < o.r + 0.15 and dy < o.r + 0.12:
						if barrier_t > 0.0:
							_on_kill(o)
							ev.append("kill")
							ev.append("block")
						else:
							_hurt(int((25 if o.kind != "rock" else 20) * d.dmg), ev)
							score += POINTS.get(o.kind, 0) / 2
						continue
		if o.z < -3.0:
			continue
		keep.append(o)
	objects = keep
	_flush_drops()

func _shoot_from(x: float, y: float, z: float, off: float = 0.0) -> void:
	# Aimed where the ship is now; takes ~1.4 s to arrive.
	var t := 1.4
	bolts.append({"x": x, "y": y, "z": z, "vx": (ship.x + off - x) / t, "vy": (ship.y - y) / t, "vz": -z / t})

## The nearest thing ahead a missile can chase: an object or the boss.
func _seek(l: Dictionary) -> Variant:
	var best = null
	var bd := 1e9
	for o in objects:
		if not (o.kind in TARGETS) or o.z < l.z or o.get("dead", false):
			continue
		var dd: float = Vector2(o.x - l.x, o.y - l.y).length() + (o.z - l.z) * 0.05
		if dd < bd:
			bd = dd
			best = o
	if best == null and not boss.is_empty():
		best = boss
	return best

func _step_lasers(dt: float, ev: Array) -> void:
	var keep: Array = []
	var any_dead := false
	for l in lasers:
		var z0: float = l.z
		if l.home:
			var tg = _seek(l)
			if tg != null:
				var tt := maxf(0.15, (float(tg.z) - l.z) / (l.v + speed))
				var want := Vector2((tg.x - l.x) / tt, (tg.y - l.y) / tt).limit_length(9.0)
				var k := minf(1.0, dt * 5.0)
				l.vx = lerpf(l.vx, want.x, k)
				l.vy = lerpf(l.vy, want.y, k)
		l.x += l.vx * dt
		l.y += l.vy * dt
		l.z += l.v * dt
		var hit := false
		for o in objects:
			if not (o.kind in TARGETS) or o.get("dead", false):
				continue
			if l.pierce and l.hits.has(o):
				continue
			# Both move: the laser out, the target in. Overlap in depth this frame?
			var oz: float = o.z
			if oz < z0 - 1.0 or oz > l.z + speed * dt + 1.0:
				continue
			if absf(o.x - l.x) < o.r + l.r and absf(o.y - l.y) < o.r + l.r:
				o.hp -= l.dmg
				o.hit = 0.15
				if o.hp <= 0:
					o.dead = true
					any_dead = true
					_on_kill(o)
					ev.append("kill")
				else:
					ev.append("hit")
				if l.pierce:
					l.hits.append(o)
				else:
					hit = true
					break
		if not hit and not boss.is_empty() and l.z >= boss.z - 1.0:
			if _boss_hit_test(l.x, l.y, l.r):
				hit = true
				ev.append("boss_hit")
				_damage_boss(l.dmg)
				if boss.hp <= 0:
					_boss_down(ev)
		if not hit and l.z < FAR and absf(l.x) < 4.0 and absf(l.y) < 3.0:
			keep.append(l)
	lasers = keep
	if any_dead:
		objects = objects.filter(func(o): return not o.get("dead", false))
	_flush_drops()

func _step_bolts(dt: float, ev: Array) -> void:
	var keep: Array = []
	for b in bolts:
		var z0: float = b.z
		b.x += b.vx * dt
		b.y += b.vy * dt
		b.z += b.vz * dt
		if z0 > 0.0 and b.z <= 0.0:
			if absf(b.x - ship.x) < 0.22 and absf(b.y - ship.y) < 0.18:
				_hurt(int(10 * DIFFS[diff].dmg), ev)
			continue
		keep.append(b)
	bolts = keep

func _hurt(n: int, ev: Array) -> void:
	if barrier_t > 0.0:
		ev.append("block")
		return
	if invuln > 0.0:
		return
	shield = maxi(0, shield - n)
	invuln = 0.6
	ring_chain = 0
	ev.append("hurt")

# ---------- the boss ----------
## Three kinds by stage: core (a spinning hexagon: fans, spirals, barrages),
## carrier (launches drones and mines), hydra (three heads, streams of fire,
## dives in close). Each gets nastier at 2/3 and 1/3 armour.

func _spawn_boss() -> void:
	var kind := boss_type()
	var hp := int((30 + stage * 10) * (1.0 if kind == "core" else 1.2))
	boss = {"kind": kind, "x": 0.0, "y": -0.3, "z": FAR, "t": 0.0, "hp": hp, "max": hp, "cool": 2.0,
		"hit": 0.0, "spin": 0.0, "phase": 0, "step": 0, "burst": 0, "burst_t": 0.0, "dash": 0.0, "stun": 0.0}

func boss_radius() -> float:
	return {"core": 0.62, "carrier": 0.8, "hydra": 0.75}.get(boss.get("kind", "core"), 0.62)

func _boss_hit_test(x: float, y: float, r: float = 0.08) -> bool:
	return Vector2(x - boss.x, y - boss.y).length() < boss_radius() + r - 0.08

func _damage_boss(n: int) -> void:
	boss.hp -= n
	boss.hit = 0.12

## Attack order for each kind and phase; the boss works through it in a loop.
const BOSS_PLAN := {
	"core": [["fan"], ["fan", "spiral"], ["spiral", "barrage", "fan"]],
	"carrier": [["drones", "fan"], ["drones", "barrage"], ["mines", "spiral", "barrage"]],
	"hydra": [["heads"], ["heads", "dash"], ["heads", "spiral", "dash"]],
}

func _step_boss(dt: float, ev: Array) -> void:
	if boss.is_empty():
		return
	boss.t += dt
	boss.hit = maxf(0.0, boss.hit - dt)
	boss.stun = maxf(0.0, boss.stun - dt)
	var ratio: float = float(boss.hp) / float(boss.max)
	var phase := 0 if ratio > 0.66 else (1 if ratio > 0.33 else 2)
	if phase != boss.phase:
		boss.phase = phase
		boss.step = 0
		ev.append("boss_phase")
	var fury := 1.0 + 0.35 * phase
	boss.spin += dt * (1.0 + 2.0 * (1.0 - ratio))
	var home_z := 22.0
	if boss.dash > 0.0:
		boss.dash -= dt
		home_z = 9.0 if boss.dash > 0.8 else 22.0
	boss.z = maxf(home_z, boss.z - speed * 0.8 * dt) if boss.z > home_z else lerpf(boss.z, home_z, minf(1.0, dt * 2.0))
	if boss.stun > 0.0:
		return
	var t: float = boss.t * fury
	match boss.kind:
		"carrier":
			boss.x = sin(t * 0.45) * 1.25
			boss.y = -0.45 + sin(t * 0.7) * 0.3
		"hydra":
			boss.x = sin(t * 0.7) * 1.1
			boss.y = -0.2 + sin(t * 1.4) * 0.45
		_:
			boss.x = sin(t * 0.6) * 1.0
			boss.y = -0.25 + sin(t * 0.9) * 0.45
	# A barrage in progress: aimed bolts one after the other.
	if boss.burst > 0:
		boss.burst_t -= dt
		if boss.burst_t <= 0.0:
			boss.burst -= 1
			boss.burst_t = 0.14
			_shoot_from(boss.x, boss.y, boss.z, rng.randf_range(-0.15, 0.15))
	boss.cool -= dt * DIFFS[diff].fire * fury
	if boss.cool <= 0.0 and boss.z <= 23.0:
		boss.cool = maxf(0.8, 2.2 - stage * 0.12)
		var plan: Array = BOSS_PLAN[boss.kind][phase]
		var atk: String = plan[boss.step % plan.size()]
		boss.step += 1
		_boss_attack(atk)
	if boss.hp <= 0:
		_boss_down(ev)

func _boss_attack(atk: String) -> void:
	var t := 1.6
	match atk:
		"fan":
			var n := 3 + mini(stage, 4)
			for k in n:
				var off := (k - (n - 1) / 2.0) * 0.35
				bolts.append({"x": boss.x, "y": boss.y, "z": boss.z, "vx": (ship.x + off - boss.x) / t,
					"vy": (ship.y - boss.y) / t, "vz": -boss.z / t})
		"spiral":
			# A ring of bolts with gaps, turning a little each time.
			var n := 12
			for k in n:
				if k % 4 == 0:
					continue
				var a: float = TAU * k / n + float(boss.t) * 0.8
				var tx := clampf(cos(a) * 1.5, -X_MAX, X_MAX)
				var ty := clampf(-0.1 + sin(a) * 1.0, Y_MIN, Y_MAX)
				bolts.append({"x": boss.x, "y": boss.y, "z": boss.z, "vx": (tx - boss.x) / 1.9,
					"vy": (ty - boss.y) / 1.9, "vz": -boss.z / 1.9})
		"barrage":
			boss.burst = 5 + mini(stage, 5)
			boss.burst_t = 0.0
		"drones":
			for k in 5:
				var o := _add("drone", boss.x, boss.y, 0.2, 1)
				o.z = boss.z + k * 2.0
				o.t = k * 0.5
		"mines":
			for k in 4:
				var o := _add("mine", clampf(boss.x + rng.randf_range(-1.2, 1.2), -1.4, 1.4), clampf(boss.y + rng.randf_range(-0.5, 0.9), -0.9, 0.8), 0.26, 2)
				o.z = boss.z
		"heads":
			for hx in [-0.7, 0.0, 0.7]:
				_shoot_from(boss.x + hx, boss.y + (0.25 if hx != 0.0 else -0.1), boss.z)
			boss.burst = 2 + mini(stage, 3)
			boss.burst_t = 0.4
		"dash":
			boss.dash = 2.4

func _boss_down(ev: Array) -> void:
	if boss.is_empty():
		return
	score += 1000 + stage * 500 + shield * 5
	boss = {}
	bolts = []
	state = "clear"
	ev.append("boss_down")
	ev.append("clear")

## After the pause following a lost ship or a cleared stage.
func next() -> void:
	if state == "clear":
		stage += 1
		bombs = mini(bombs + 1, MAX_BOMBS)
		start_stage()
	elif state == "dead":
		if ships <= 0:
			state = "over"
		else:
			# Carry on where we were, with a fresh shield.
			shield = MAX_SHIELD
			bolts = []
			invuln = 2.0
			state = "play"

## Continue after the last ship (the kit's one help, STANDARDS §17; owner 2026-12-23): one new ship, full
## shield, the usual safe seconds, right where the run ended.
func revive() -> bool:
	if state != "over":
		return false
	ships = 1
	state = "dead"
	next()
	return state == "play"

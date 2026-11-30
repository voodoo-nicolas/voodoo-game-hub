extends RefCounted

## Tank Clash (own design, 2026-11-30): two tanks in a walled arena seen from
## above. Drive, aim, fire. Shells bounce off walls once, break crates, and set
## off red barrels (blast hits anything near). First to win 3 rounds wins.
## Vs CPU (3 levels) or 2 players on one phone. Pure logic.
## Arena: 600 x 900 units; tank 0 starts at the bottom, tank 1 at the top.

const W := 600.0
const H := 900.0
const TANK_R := 22.0
const SPEED := 140.0
const TURN := 3.2            # rad/s
const SHELL_SPEED := 420.0
const SHELL_R := 5.0
const RELOAD := 0.9
const DAMAGE := 25
const BLAST_R := 90.0
const BLAST_DMG := 40
const ROUNDS_TO_WIN := 3

## Arenas: walls [x0, y0, x1, y1] (solid), crates [x, y] (break in 2 hits), barrels [x, y].
const ARENAS := [
	{"walls": [[260, 400, 340, 500], [80, 250, 220, 280], [380, 620, 520, 650]], "crates": [[150, 450], [450, 450], [300, 250], [300, 650]], "barrels": [[100, 600], [500, 300]]},
	{"walls": [[100, 430, 250, 470], [350, 430, 500, 470], [280, 200, 320, 320], [280, 580, 320, 700]], "crates": [[300, 450], [180, 320], [420, 580]], "barrels": [[80, 450], [520, 450]]},
	{"walls": [[150, 300, 450, 330], [150, 570, 450, 600]], "crates": [[100, 450], [200, 450], [400, 450], [500, 450]], "barrels": [[300, 450]]},
	{"walls": [[60, 360, 200, 390], [400, 510, 540, 540], [285, 120, 315, 260], [285, 640, 315, 780]], "crates": [[300, 450], [250, 450], [350, 450], [130, 600], [470, 300]], "barrels": [[200, 200], [400, 700]]},
]

var rng := RandomNumberGenerator.new()
var arena := 0
var tanks: Array = []      # {"pos", "ang", "turret", "hp", "reload", "drive" (Vector2 wish), "fire" (bool)}
var shells: Array = []     # {"pos", "vel", "bounces", "owner"}
var crates: Array = []     # {"pos", "hp"}
var barrels: Array = []    # {"pos", "alive"}
var blasts: Array = []     # {"pos", "t"} (for drawing)
var wins := [0, 0]
var round_over := false
var round_winner := -1
var match_over := false
var cpu_level := 1
var cpu_plan_t := 0.0
var cpu_target := Vector2.ZERO
var cpu_last := Vector2.ZERO
var cpu_stuck := 0.0

func new_match(cpu: int = 1, seed: int = 0) -> void:
	rng.seed = seed if seed != 0 else randi()
	cpu_level = cpu
	wins = [0, 0]
	match_over = false
	arena = rng.randi() % ARENAS.size()
	new_round()

func new_round() -> void:
	var a: Dictionary = ARENAS[arena]
	tanks = [
		{"pos": Vector2(W / 2.0, H - 80.0), "ang": -PI / 2.0, "turret": -PI / 2.0, "hp": 100, "reload": 0.5, "drive": Vector2.ZERO, "fire": false},
		{"pos": Vector2(W / 2.0, 80.0), "ang": PI / 2.0, "turret": PI / 2.0, "hp": 100, "reload": 0.8, "drive": Vector2.ZERO, "fire": false},
	]
	shells.clear()
	blasts.clear()
	crates = []
	for c in a.crates:
		crates.append({"pos": Vector2(c[0], c[1]), "hp": 2})
	barrels = []
	for b in a.barrels:
		barrels.append({"pos": Vector2(b[0], b[1]), "alive": true})
	round_over = false
	round_winner = -1

func wall_rects() -> Array:
	var out: Array = []
	for w in ARENAS[arena].walls:
		out.append(Rect2(Vector2(w[0], w[1]), Vector2(w[2] - w[0], w[3] - w[1])))
	return out

func _solid_at(p: Vector2, r: float) -> bool:
	if p.x < r or p.y < r or p.x > W - r or p.y > H - r:
		return true
	for rc in wall_rects():
		if rc.grow(r).has_point(p):
			return true
	for c in crates:
		if p.distance_to(c.pos) < r + 18.0:
			return true
	for b in barrels:
		if b.alive and p.distance_to(b.pos) < r + 14.0:
			return true
	return false

## Clear straight line from a to b (no walls / crates / barrels in the way)?
func line_clear(a: Vector2, b: Vector2, r: float = 2.0) -> bool:
	var n := int(a.distance_to(b) / 10.0)
	for i in range(1, n):
		if _solid_at(a.lerp(b, float(i) / n), r):
			return false
	return true

## Returns events: "fire", "hit", "crate", "boom", "bounce", "round".
func step(dt: float) -> Array:
	var ev: Array = []
	if round_over:
		return ev
	if cpu_level >= 0:
		_cpu(dt)
	for i in 2:
		var t: Dictionary = tanks[i]
		if t.hp <= 0:
			continue
		t.reload = maxf(0.0, t.reload - dt)
		var wish: Vector2 = t.drive
		if wish.length() > 0.1:
			var target := wish.angle()
			t.ang = rotate_toward(t.ang, target, TURN * dt)
			var facing := Vector2.from_angle(t.ang)
			var go := SPEED * dt * clampf(wish.length(), 0.0, 1.0) * maxf(0.0, facing.dot(wish.normalized()))
			var np: Vector2 = t.pos + facing * go
			if not _solid_at(np, TANK_R) and np.distance_to(tanks[1 - i].pos) > TANK_R * 2.0:
				t.pos = np
		t.turret = rotate_toward(t.turret, (tanks[1 - i].pos - t.pos).angle() if i == 1 and cpu_level >= 0 else t.ang, TURN * 1.5 * dt)
		if t.fire and t.reload <= 0.0:
			t.reload = RELOAD
			var dir := Vector2.from_angle(t.turret)
			shells.append({"pos": t.pos + dir * (TANK_R + 8.0), "vel": dir * SHELL_SPEED, "bounces": 1, "owner": i})
			ev.append("fire")
		t.fire = false
	for s in shells:
		var np: Vector2 = s.pos + s.vel * dt
		var hit_wall := false
		if np.x < SHELL_R or np.x > W - SHELL_R:
			s.vel.x = -s.vel.x
			hit_wall = true
		if np.y < SHELL_R or np.y > H - SHELL_R:
			s.vel.y = -s.vel.y
			hit_wall = true
		for rc in wall_rects():
			if rc.grow(SHELL_R).has_point(np):
				# Bounce off the side it came through.
				var from: Vector2 = s.pos
				if from.x < rc.position.x - SHELL_R or from.x > rc.end.x + SHELL_R:
					s.vel.x = -s.vel.x
				else:
					s.vel.y = -s.vel.y
				hit_wall = true
				break
		if hit_wall:
			s.bounces -= 1
			if s.bounces < 0:
				s.dead = true
				continue
			ev.append("bounce")
			continue
		s.pos = np
		for c in crates:
			if s.pos.distance_to(c.pos) < 20.0:
				c.hp -= 1
				s.dead = true
				ev.append("crate")
				break
		if s.get("dead", false):
			continue
		for b in barrels:
			if b.alive and s.pos.distance_to(b.pos) < 16.0:
				s.dead = true
				_explode(b)
				ev.append("boom")
				break
		if s.get("dead", false):
			continue
		for i in 2:
			var t: Dictionary = tanks[i]
			if t.hp > 0 and s.pos.distance_to(t.pos) < TANK_R + SHELL_R and not (i == s.owner and s.bounces == 1):
				t.hp -= DAMAGE
				s.dead = true
				ev.append("hit")
				break
	shells = shells.filter(func(s): return not s.get("dead", false))
	crates = crates.filter(func(c): return c.hp > 0)
	for bl in blasts:
		bl.t += dt
	blasts = blasts.filter(func(bl): return bl.t < 0.6)
	for i in 2:
		if tanks[i].hp <= 0 and not round_over:
			round_over = true
			round_winner = 1 - i
			wins[1 - i] += 1
			match_over = wins[1 - i] >= ROUNDS_TO_WIN
			ev.append("round")
	return ev

func _explode(b: Dictionary) -> void:
	b.alive = false
	blasts.append({"pos": b.pos, "t": 0.0})
	for t in tanks:
		if t.pos.distance_to(b.pos) < BLAST_R:
			t.hp -= BLAST_DMG
	for c in crates:
		if c.pos.distance_to(b.pos) < BLAST_R:
			c.hp = 0
	for o in barrels:
		if o.alive and o.pos.distance_to(b.pos) < BLAST_R:
			_explode(o)

## The CPU drives tank 1: picks a spot with a clear shot now and then, drives
## there, fires when the line is clear and the turret is on target.
func _cpu(dt: float) -> void:
	var me: Dictionary = tanks[1]
	var foe: Dictionary = tanks[0]
	if me.hp <= 0:
		return
	cpu_plan_t -= dt
	# Stuck against something: plan again soon.
	if me.pos.distance_to(cpu_last) < 0.5 and me.drive != Vector2.ZERO:
		cpu_stuck += dt
	else:
		cpu_stuck = 0.0
	cpu_last = me.pos
	if cpu_plan_t <= 0.0 or me.pos.distance_to(cpu_target) < 20.0 or cpu_stuck > 0.4:
		cpu_stuck = 0.0
		cpu_plan_t = [2.5, 1.8, 1.2][cpu_level]
		var best: Vector2 = me.pos
		var best_s := -INF
		for k in 24:
			var p := Vector2(rng.randf_range(40, W - 40), rng.randf_range(40, H - 40))
			if _solid_at(p, TANK_R + 4.0) or not line_clear(me.pos, p, TANK_R - 2.0):
				continue   # only spots it can drive to in a straight line
			var s := (60.0 if line_clear(p, foe.pos) else 0.0) - p.distance_to(me.pos) * 0.05 - absf(p.distance_to(foe.pos) - 300.0) * 0.05
			if s > best_s:
				best_s = s
				best = p
		if best == me.pos:
			# Nowhere reachable in a straight line: back off a little in a random free direction.
			for k in 12:
				var q: Vector2 = me.pos + Vector2.from_angle(rng.randf() * TAU) * 70.0
				if not _solid_at(q, TANK_R + 2.0):
					best = q
					break
		cpu_target = best
	var to: Vector2 = cpu_target - me.pos
	me.drive = to.normalized() if to.length() > 12.0 else Vector2.ZERO
	var aim: float = (foe.pos - me.pos).angle()
	var err := absf(angle_difference(me.turret, aim))
	if err < [0.25, 0.15, 0.08][cpu_level] and line_clear(me.pos, foe.pos) and rng.randf() < [0.02, 0.05, 0.12][cpu_level] * 60.0 * dt:
		me.fire = true

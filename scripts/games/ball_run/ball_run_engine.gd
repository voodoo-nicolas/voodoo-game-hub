extends RefCounted

## Ball Run: a glowing ball rolls down an endless neon corridor. Steer left and
## right round blocks, tap to jump over gaps, collect gems. Own rule (2026-11-30):
## colour gates. The ball has a colour; a gate lets only its own colour through,
## and colour orbs on the floor change the ball's colour. Pure logic, no Nodes.
##
## Units: x across the floor -1..1 (walls at +-1), z metres ahead of the ball,
## y height above the floor.

const BALL_R := 0.12
const START_SPEED := 9.0
const MAX_SPEED := 26.0
const ACCEL := 0.12          # m/s per second
const JUMP_V := 5.2
const GRAVITY := 14.0
const SPAWN_AHEAD := 70.0
const COLORS := 3            # gate / orb colours

var rng := RandomNumberGenerator.new()
var x := 0.0
var y := 0.0
var vy := 0.0
var speed := START_SPEED
var dist := 0.0
var gems := 0
var color := 0
var over := false
var why := ""
var objects: Array = []      # {"k", "z", "x", "w", "len", "col", "hit"}
var next_z := 18.0
var difficulty := 1          # 0 easy, 1 normal, 2 hard
var gates_passed := 0

func reset(seed: int = 0, diff: int = 1) -> void:
	rng.seed = seed if seed != 0 else randi()
	difficulty = diff
	x = 0.0
	y = 0.0
	vy = 0.0
	speed = START_SPEED * [0.85, 1.0, 1.15][difficulty]
	dist = 0.0
	gems = 0
	color = 0
	over = false
	why = ""
	objects.clear()
	next_z = 18.0
	gates_passed = 0
	while next_z < SPAWN_AHEAD:
		_spawn_row()

func score() -> int:
	return int(dist) + gems * 10 + gates_passed * 25

func on_ground() -> bool:
	return y <= 0.0 and vy <= 0.0

func jump() -> bool:
	if over or not on_ground() or _over_gap():
		return false
	vy = JUMP_V
	return true

func steer(to_x: float) -> void:
	x = clampf(to_x, -1.0 + BALL_R, 1.0 - BALL_R)

## One step; returns events ("gem", "gate", "orb", "fall", "crash", "land").
func step(dt: float) -> Array:
	var ev: Array = []
	if over:
		return ev
	var top: float = MAX_SPEED * [0.8, 1.0, 1.15][difficulty]
	speed = minf(top, speed + ACCEL * dt * (1.0 + difficulty * 0.3))
	var dz := speed * dt
	dist += dz
	var was_air := y > 0.0
	vy -= GRAVITY * dt
	y += vy * dt
	if y <= 0.0:
		if _over_gap():
			if y < -0.6:
				_end("fall")
				ev.append("fall")
				return ev
		else:
			y = 0.0
			vy = 0.0
			if was_air:
				ev.append("land")
	for o in objects:
		o.z -= dz
	for o in objects:
		if o.get("hit", false):
			continue
		match str(o.k):
			"block":
				if absf(o.z) < 0.5 and absf(o.x - x) < o.w * 0.5 + BALL_R and y < 0.55:
					_end("crash")
					ev.append("crash")
					return ev
			"gem":
				if absf(o.z) < 0.5 and absf(o.x - x) < 0.2 and y < 0.6:
					o.hit = true
					gems += 1
					ev.append("gem")
			"orb":
				if absf(o.z) < 0.5 and absf(o.x - x) < 0.22 and y < 0.6:
					o.hit = true
					color = int(o.col)
					ev.append("orb")
			"gate":
				if o.z < 0.0:
					o.hit = true
					if int(o.col) != color:
						_end("gate")
						ev.append("crash")
						return ev
					gates_passed += 1
					ev.append("gate")
	objects = objects.filter(func(o): return float(o.z) + float(o.get("len", 0.0)) > -4.0)
	next_z -= dz
	while next_z < SPAWN_AHEAD:
		_spawn_row()
	return ev

func _over_gap() -> bool:
	for o in objects:
		if o.k == "gap" and o.z <= 0.0 and o.z + o.len > 0.0:
			return true
	return false

func _end(reason: String) -> void:
	over = true
	why = reason

## Widest free stretch of floor across a row of blocks at z.
func _widest_free(z: float) -> float:
	var spans: Array = []
	for o in objects:
		if o.k == "block" and absf(o.z - z) < 0.1:
			spans.append([o.x - o.w * 0.5, o.x + o.w * 0.5])
	spans.sort_custom(func(a, b): return a[0] < b[0])
	var best := 0.0
	var edge := -1.0
	for sp in spans:
		best = maxf(best, sp[0] - edge)
		edge = maxf(edge, sp[1])
	return maxf(best, 1.0 - edge)

## The track ahead, one "row" at a time. Patterns get busier with distance.
func _spawn_row() -> void:
	var z := next_z
	var lvl := dist / 300.0 + difficulty * 0.6
	var roll := rng.randf()
	var gap_room := 6.0 + speed * 0.35
	if roll < 0.18 + minf(0.12, lvl * 0.03) and z > 25.0:
		var length := clampf(2.5 + speed * 0.12 + rng.randf() * 1.2, 2.5, 5.5)
		objects.append({"k": "gap", "z": z, "len": length})
		next_z = z + length + gap_room
		return
	if dist + z > 400.0 and roll < 0.30:
		# A colour gate, with an orb of its colour well before it (sometimes the ball has it already).
		var col := rng.randi() % COLORS
		objects.append({"k": "orb", "z": z, "x": rng.randf_range(-0.6, 0.6), "col": col})
		objects.append({"k": "gate", "z": z + 14.0, "col": col})
		next_z = z + 14.0 + gap_room
		return
	var n := 1 + mini(3, int(lvl)) if rng.randf() < 0.75 else 0
	var used: Array = []
	for i in n:
		var w := rng.randf_range(0.35, 0.7)
		var bx := rng.randf_range(-1.0 + w * 0.5, 1.0 - w * 0.5)
		var ok := true
		for u in used:
			if absf(u - bx) < 0.5:
				ok = false
		if ok:
			used.append(bx)
			var blk := {"k": "block", "z": z, "x": bx, "w": w}
			objects.append(blk)
			if _widest_free(z) < 0.5:   # always leave a lane the ball fits through
				objects.erase(blk)
				used.pop_back()
	# Never wall off the whole corridor: blocks cover at most ~70% of it.
	var gx := rng.randf_range(-0.8, 0.8)
	var free := true
	for o in objects:
		if o.k == "block" and absf(o.z - z) < 0.1 and absf(o.x - gx) < o.w * 0.5 + 0.15:
			free = false
	if free:
		objects.append({"k": "gem", "z": z, "x": gx})
	next_z = z + rng.randf_range(5.0, 8.0) + speed * 0.25

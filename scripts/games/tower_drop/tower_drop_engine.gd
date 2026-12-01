extends RefCounted

## Ball Drop (was Tower Drop; own design, 2026-11-30): a ball rests on the floors of a tall
## tower while a crusher comes down from the top. Each floor slides sideways (it
## wraps round) and has one trapdoor gap and, deeper down, spiked strips. Tap to
## slam: over the gap the ball drops to the next floor; over spikes it loses a
## heart; on plain floor it just thuds. Drop fast to stay ahead of the crusher.
## Pure logic, no Nodes. Floor positions are 0..1 across, wrapping.
## 2026-12-01 (owner): the ball moves left and right too (drag or arrow keys);
## ball_x is where it sits across the tower, BALL_X is only its start.

const BALL_X := 0.5
const START_ROOM := 3.0     # floors between the crusher and the ball at the start
const HEARTS := 3
const X_MIN := 0.05
const X_MAX := 0.95

var rng := RandomNumberGenerator.new()
var floors: Array = []      # {"off", "speed", "gap": [a, w], "spikes": [[a, w], ...]}
var depth := 0              # floors dropped
var room := START_ROOM      # how far above the ball the crusher is (in floors)
var crush_speed := 0.25     # floors per second
var hearts := HEARTS
var over := false
var combo := 0
var since_drop := 0.0
var score := 0
var best_combo := 0
var difficulty := 1
var ball_x := BALL_X
var shield := false       # a help: the next spikes do nothing

func reset(seed: int = 0, diff: int = 1) -> void:
	rng.seed = seed if seed != 0 else randi()
	difficulty = diff
	floors.clear()
	depth = 0
	room = START_ROOM
	crush_speed = [0.18, 0.25, 0.33][diff]
	hearts = HEARTS
	over = false
	combo = 0
	since_drop = 0.0
	score = 0
	best_combo = 0
	ball_x = BALL_X
	shield = false
	for i in 12:
		floors.append(_make_floor(i))

func _make_floor(n: int) -> Dictionary:
	var lvl := float(n) / 15.0 + difficulty * 0.5
	var gw := clampf(0.26 - lvl * 0.02, 0.12, 0.26)
	var sp := (0.12 + minf(0.45, lvl * 0.05)) * (1.0 if rng.randf() < 0.5 else -1.0)
	var ga := rng.randf()
	var spikes: Array = []
	if n >= 4:
		var k := mini(3, 1 + int(lvl))
		for i in k:
			var sw := rng.randf_range(0.08, 0.14)
			var sa := fposmod(ga + gw + 0.06 + rng.randf() * (1.0 - gw - sw - 0.12), 1.0)
			spikes.append([sa, sw])
	return {"off": rng.randf(), "speed": sp, "gap": [ga, gw], "spikes": spikes}

## Where on a floor's own pattern the ball is (0..1).
func under(f: Dictionary) -> float:
	return fposmod(ball_x - float(f.off), 1.0)

## Slides the ball sideways (fractions of the tower width), kept inside the walls.
func move(dx: float) -> void:
	if not over:
		ball_x = clampf(ball_x + dx, X_MIN, X_MAX)

static func _in(u: float, seg: Array) -> bool:
	return fposmod(u - float(seg[0]), 1.0) < float(seg[1])

## What is under the ball right now: "gap", "spike" or "floor".
func surface() -> String:
	var f: Dictionary = floors[0]
	var u := under(f)
	if _in(u, f.gap):
		return "gap"
	for s in f.spikes:
		if _in(u, s):
			return "spike"
	return "floor"

func step(dt: float) -> void:
	if over:
		return
	since_drop += dt
	for f in floors:
		f.off = fposmod(float(f.off) + float(f.speed) * dt, 1.0)
	room -= crush_speed * dt
	crush_speed += dt * 0.004 * (1.0 + difficulty * 0.5)
	if room <= 0.0:
		over = true

## Tap: returns "drop", "spike", "thud" (or "" when the game is over).
func slam() -> String:
	if over:
		return ""
	match surface():
		"gap":
			depth += 1
			combo = combo + 1 if since_drop < 1.0 else 1
			best_combo = maxi(best_combo, combo)
			since_drop = 0.0
			score += 1 + mini(combo - 1, 4)
			room = minf(room + 1.0, START_ROOM + 2.0)
			floors.pop_front()
			floors.append(_make_floor(depth + floors.size()))
			return "drop"
		"spike":
			if shield:
				shield = false
				combo = 0
				return "thud"
			hearts -= 1
			combo = 0
			if hearts <= 0:
				over = true
			return "spike"
	combo = 0
	return "thud"

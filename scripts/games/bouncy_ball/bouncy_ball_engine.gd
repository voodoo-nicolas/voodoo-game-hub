extends RefCounted

## Bouncy Ball (own design, 2026-11-30): a ball bounces up a tower of floating
## pads on its own; you steer it left and right. The ball has a colour. Landing
## on a pad of its colour is a "match": a higher bounce and a growing combo.
## Landing on another colour cracks the pad (it breaks after one bounce) and
## ends the combo. Colour rings on the way repaint the ball. Fall off the bottom
## of the screen and the run is over. World units: x 0..1 across, y up (screen
## heights), pure logic.

const GRAVITY := 2.6
const BOUNCE := 1.55
const MATCH_BOUNCE := 1.85
const BALL_R := 0.035
const COLORS := 3
const VIEW_H := 1.0          # one screen height of world is visible

var rng := RandomNumberGenerator.new()
var x := 0.5
var y := 0.1
var vy := BOUNCE
var color := 0
var pads: Array = []         # {"x", "y", "w", "col", "cracked", "move"}
var rings: Array = []        # {"y", "col", "hit"}
var top_y := 0.0             # highest pad made so far
var cam := 0.0               # bottom of the view
var floor_y := 0.0           # highest pad landed on
var best_y := 0.0
var combo := 0
var best_combo := 0
var matches := 0
var over := false
var difficulty := 1
var bonus := 0

func reset(seed: int = 0, diff: int = 1) -> void:
	rng.seed = seed if seed != 0 else randi()
	difficulty = diff
	x = 0.5
	y = 0.1
	vy = BOUNCE
	color = 0
	pads.clear()
	rings.clear()
	pads.append({"x": 0.5, "y": 0.05, "w": 0.5, "col": 0, "cracked": false, "move": 0.0})
	top_y = 0.05
	cam = 0.0
	floor_y = 0.0
	best_y = 0.0
	combo = 0
	best_combo = 0
	matches = 0
	bonus = 0
	over = false
	_fill()

func score() -> int:
	return int(best_y * 10.0) + bonus

func steer(to_x: float) -> void:
	x = clampf(to_x, BALL_R, 1.0 - BALL_R)

func _fill() -> void:
	while top_y < cam + VIEW_H * 2.0:
		var h := top_y
		var spacing := 0.17 + minf(0.12, h / 60.0) + difficulty * 0.015
		var ny := h + rng.randf_range(spacing * 0.8, spacing)
		var w := clampf(0.3 - h / 120.0 - difficulty * 0.03, 0.14, 0.3)
		var nx := clampf(rng.randf_range(w * 0.5, 1.0 - w * 0.5), w * 0.5, 1.0 - w * 0.5)
		var col := rng.randi() % COLORS
		var mv := 0.0
		if h > 8.0 and rng.randf() < minf(0.5, h / 60.0):
			mv = rng.randf_range(0.1, 0.25) * (1.0 if rng.randf() < 0.5 else -1.0)
		pads.append({"x": nx, "y": ny, "w": w, "col": col, "cracked": false, "move": mv})
		top_y = ny
		if rng.randf() < 0.14:
			rings.append({"y": ny + spacing * 0.45, "col": rng.randi() % COLORS, "hit": false})

## Returns events: "match", "crack", "bounce", "ring", "fall".
func step(dt: float) -> Array:
	var ev: Array = []
	if over:
		return ev
	for p in pads:
		if p.move != 0.0:
			p.x += p.move * dt
			if p.x < p.w * 0.5 or p.x > 1.0 - p.w * 0.5:
				p.move = -p.move
				p.x = clampf(p.x, p.w * 0.5, 1.0 - p.w * 0.5)
	var py := y
	vy -= GRAVITY * dt
	y += vy * dt
	if vy < 0.0:
		for p in pads:
			if py - BALL_R >= p.y and y - BALL_R < p.y and absf(x - p.x) < p.w * 0.5 + BALL_R * 0.5:
				y = p.y + BALL_R
				floor_y = maxf(floor_y, p.y)
				if int(p.col) == color:
					vy = MATCH_BOUNCE
					combo += 1
					matches += 1
					best_combo = maxi(best_combo, combo)
					bonus += 5 * mini(combo, 10)
					ev.append("match")
				else:
					vy = BOUNCE
					combo = 0
					if p.cracked:
						pads.erase(p)
					else:
						p.cracked = true
					ev.append("crack")
				break
	for r in rings:
		if not r.hit and absf(y - r.y) < BALL_R * 2.0:
			r.hit = true
			color = int(r.col)
			ev.append("ring")
	best_y = maxf(best_y, y)
	# The view follows the pads you land on (the last one sits near the bottom), never down.
	cam = maxf(cam, lerpf(cam, floor_y - 0.2, minf(1.0, dt * 4.0)))
	pads = pads.filter(func(p): return p.y > cam - 0.2)
	rings = rings.filter(func(r): return r.y > cam - 0.2)
	_fill()
	if y < cam - 0.1:
		over = true
		ev.append("fall")
	return ev

extends "res://scripts/games/moon_lander/moon_lander_engine.gd"

## Moon Lander RELOADED: the same flight rules on a world three screens wide and
## two screens tall, followed by a camera. Every level is a fixed map (seeded by
## its number, so level 7 is always the same level 7) built from one of six
## landscape kinds, and the drops get deeper as the levels go up:
## rolling hills, a canyon, mesas, spires, a crater field and a ridge staircase.
## The ×5 pad sits at the lowest point (dive for it), the ×2 pad on the highest.

const KINDS := ["Hills", "Canyon", "Mesas", "Spires", "Craters", "Staircase"]
const CELL := 12.0            # world units between terrain points
const VIEW := Vector2(704, 1000)
const PAD_W := {2: 120.0, 3: 84.0, 5: 58.0}

var kind := "Hills"
var noise := FastNoiseLite.new()

## The level's landscape kind (level 1 is always gentle hills).
func level_kind() -> String:
	return KINDS[(level - 1) % KINDS.size()]

## 0..1: how wild the elevation gets; ramps over the first 24 levels.
func depth() -> float:
	return clampf(float(level - 1) / 24.0, 0.0, 1.0)

func max_fuel() -> float:
	return super.max_fuel() * 1.7          # the world is bigger: more to fly

func new_terrain() -> void:
	size = Vector2(VIEW.x * 3.0, VIEW.y * 2.0)
	rng.seed = 90001 + level * 7919
	kind = level_kind()
	noise.seed = rng.randi()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.004
	noise.fractal_octaves = 3
	var n := int(size.x / CELL)
	var floor_y := size.y - 30.0
	var top_y := size.y * 0.3
	var mid := lerpf(size.y * 0.72, size.y * 0.62, depth())
	var amp := lerpf(110.0, 330.0, depth())
	var h: Array = []
	for i in n + 1:
		var x := i * CELL
		h.append(mid + amp * noise.get_noise_1d(x))
	match kind:
		"Canyon":
			var c := rng.randf_range(0.35, 0.65) * n
			var half := rng.randf_range(14, 22)
			var deep := lerpf(220.0, 620.0, depth())
			for i in n + 1:
				var d := absf(i - c) / half
				if d < 1.0:
					h[i] += deep * (1.0 - pow(d, 4.0))      # steep walls, flat floor
		"Mesas":
			var x0 := rng.randi_range(4, 20)
			while x0 < n - 10:
				var w := rng.randi_range(16, 34)
				var lift := rng.randf_range(0.4, 1.0) * lerpf(150.0, 380.0, depth())
				for i in range(x0, mini(n, x0 + w) + 1):
					var e := mini(i - x0, x0 + w - i)
					h[i] -= lift * clampf(e / 3.0, 0.0, 1.0)  # near-vertical cliff edges
				x0 += w + rng.randi_range(10, 26)
		"Spires":
			for k in 5 + int(depth() * 6):
				var c := rng.randi_range(6, n - 6)
				var hgt := rng.randf_range(0.5, 1.0) * lerpf(220.0, 520.0, depth())
				var half := rng.randf_range(3.0, 6.0)
				for i in range(maxi(0, c - 8), mini(n, c + 8) + 1):
					var d := absf(i - c) / half
					if d < 1.0:
						h[i] -= hgt * (1.0 - d * d)
		"Craters":
			for k in 4 + int(depth() * 3):
				var c := rng.randi_range(12, n - 12)
				var r := rng.randf_range(9.0, 18.0)
				var deep := rng.randf_range(0.5, 1.0) * lerpf(130.0, 360.0, depth())
				for i in range(maxi(0, c - int(r * 1.4)), mini(n, c + int(r * 1.4)) + 1):
					var d := absf(i - c) / r
					if d < 1.0:
						h[i] += deep * (1.0 - d * d)        # bowl
					elif d < 1.4:
						h[i] -= deep * 0.35 * (1.4 - d) / 0.4  # raised rim
		"Staircase":
			var steps := 5 + int(depth() * 3)
			var drop := lerpf(70.0, 150.0, depth())
			var dir := 1 if rng.randf() < 0.5 else -1
			for i in n + 1:
				var t := float(i) / n if dir > 0 else 1.0 - float(i) / n
				var s := floorf(t * steps)
				var frac := t * steps - s
				h[i] += (s + smoothstep(0.85, 1.0, frac) - steps / 2.0) * drop
	for i in n + 1:
		h[i] = clampf(h[i], top_y, floor_y)
	_place_pads(h, n)
	terrain = PackedVector2Array()
	for i in n + 1:
		terrain.append(Vector2(i * CELL, h[i]))
	_spawn()

## ×5 in the lowest spot, ×2 on the highest, ×3 somewhere in between.
func _place_pads(h: Array, n: int) -> void:
	pads = []
	var used := {}
	var order := [5, 2, 3]
	for mult in order:
		var cells := int(ceil((PAD_W[mult] + (24.0 if level <= 3 else 0.0)) / CELL))
		var best := -1
		var best_score := INF
		for tries in 160:
			var i0 := rng.randi_range(2, n - cells - 2)
			var clash := false
			for k in range(i0 - 6, i0 + cells + 7):
				if used.has(k):
					clash = true
					break
			if clash:
				continue
			var y: float = h[i0 + int(cells / 2.0)]
			var sc: float = -y if mult == 5 else (y if mult == 2 else rng.randf())
			if sc < best_score:
				best_score = sc
				best = i0
		if best < 0:
			continue
		var y: float = h[best + int(cells / 2.0)]
		for k in range(best, best + cells + 1):
			h[k] = y
			used[k] = true
		pads.append({"x0": best * CELL, "x1": (best + cells) * CELL, "y": y, "mult": mult})

func _spawn() -> void:
	var highest := size.y
	for p in terrain:
		highest = minf(highest, p.y)
	pos = Vector2(rng.randf_range(size.x * 0.3, size.x * 0.7), maxf(60.0, highest - 260.0))
	var drift := 30.0 * ramp()
	vel = Vector2(rng.randf_range(-drift, drift), 0.0)
	angle = 0.0
	fuel = max_fuel()
	state = "flying"

## Straight index into the evenly spaced points (the base walks the list).
func ground_at(x: float) -> float:
	if terrain.is_empty():
		return size.y
	var i := clampi(int(x / CELL), 0, terrain.size() - 2)
	var a := terrain[i]
	var b := terrain[i + 1]
	return lerpf(a.y, b.y, clampf((x - a.x) / CELL, 0.0, 1.0))

func highest_point() -> float:
	var y := size.y
	for p in terrain:
		y = minf(y, p.y)
	return y

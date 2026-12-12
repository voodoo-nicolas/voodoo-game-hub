extends "res://scripts/games/moon_lander/moon_lander_engine.gd"

## Moon Lander RELOADED: the same flight rules on a world three screens wide and
## two screens tall, followed by a camera. Every level is a fixed map (seeded by
## its number, so level 7 is always the same level 7) built from one of six
## landscape kinds, and the drops get deeper as the levels go up:
## rolling hills, a canyon, mesas, spires, a crater field and a ridge staircase.
## The ×5 pad sits at the lowest point (dive for it), the ×2 pad on the highest.

const KINDS := ["Hills", "Canyon", "Mesas", "Spires", "Craters", "Staircase"]

## Worlds: LEVELS_PER_WORLD levels each, harder world by world (gravity, wind,
## deeper landscapes, less fuel). After the last world the tour starts again
## one "lap" harder. g = gravity factor, wind = strongest side push (units/s²),
## body = what hangs in the sky, ridges = far → near background ridge colours.
const LEVELS_PER_WORLD := 8
const WORLDS := [
	{"name": "The Moon", "g": 1.0, "wind": 0.0, "kinds": ["Hills", "Craters", "Hills", "Mesas", "Craters", "Canyon", "Craters", "Staircase"],
		"sky": ["02030a", "0d1330"], "rock": ["9a96a8", "221f2e"], "rim": "e8e6f2", "ridges": ["1d2142", "1a1d38", "171a30", "121426"],
		"haze": "3a4a8a", "nebula": "3b3f9a", "body": "earth", "jag": 0.3},
	{"name": "Mars", "g": 1.05, "wind": 5.0, "kinds": ["Hills", "Canyon", "Mesas", "Canyon", "Craters", "Mesas", "Staircase", "Canyon"],
		"sky": ["1a0a08", "6b3020"], "rock": ["c0643a", "3a140c"], "rim": "ffb48a", "ridges": ["5a2a1e", "4a2016", "3a1810", "2a100a"],
		"haze": "d07040", "nebula": "8a3020", "body": "moons", "jag": 0.5},
	{"name": "Ice Moon", "g": 0.95, "wind": 3.0, "kinds": ["Spires", "Hills", "Craters", "Spires", "Canyon", "Spires", "Mesas", "Spires"],
		"sky": ["020814", "123a5a"], "rock": ["cfe6f5", "2a4a66"], "rim": "ffffff", "ridges": ["2a5478", "22476a", "1a3a58", "122c46"],
		"haze": "7ac8ff", "nebula": "2a8acc", "body": "ringed", "jag": 0.8},
	{"name": "Lava World", "g": 1.15, "wind": 7.0, "kinds": ["Canyon", "Spires", "Craters", "Staircase", "Canyon", "Craters", "Spires", "Canyon"],
		"sky": ["0a0204", "5a1006"], "rock": ["4a3a3a", "120808"], "rim": "ff7a2a", "ridges": ["4a1408", "3a1006", "2a0c06", "1a0804"],
		"haze": "ff5a1a", "nebula": "aa2a10", "body": "sun", "jag": 0.9, "lava": true},
	{"name": "Dune World", "g": 1.2, "wind": 12.0, "kinds": ["Hills", "Staircase", "Mesas", "Hills", "Canyon", "Staircase", "Mesas", "Hills"],
		"sky": ["1a1206", "c08a4a"], "rock": ["e0b070", "5a3a18"], "rim": "fff0c8", "ridges": ["b07a40", "a06a34", "8a5a2a", "70461e"],
		"haze": "ffd090", "nebula": "e0a050", "body": "twin_suns", "jag": 0.1},
	{"name": "Crystal World", "g": 1.25, "wind": 9.0, "kinds": ["Spires", "Craters", "Spires", "Mesas", "Spires", "Canyon", "Staircase", "Spires"],
		"sky": ["08021a", "3a1a6a"], "rock": ["b08aff", "2a1250"], "rim": "f0d8ff", "ridges": ["4a2a8a", "3c2276", "2e1a60", "20124a"],
		"haze": "c08aff", "nebula": "ff4ad0", "body": "giant", "jag": 1.0},
	{"name": "Toxic World", "g": 1.35, "wind": 15.0, "kinds": ["Craters", "Canyon", "Mesas", "Craters", "Staircase", "Canyon", "Craters", "Spires"],
		"sky": ["020a04", "1e4a14"], "rock": ["7a9a3a", "1a2a0a"], "rim": "d8ff6a", "ridges": ["2e5a1a", "264c16", "1e3e12", "16300c"],
		"haze": "9aff3a", "nebula": "3aff8a", "body": "moons", "jag": 0.6},
	{"name": "Storm Moon", "g": 1.45, "wind": 20.0, "kinds": ["Canyon", "Spires", "Staircase", "Craters", "Mesas", "Spires", "Canyon", "Staircase"],
		"sky": ["020206", "1a2238"], "rock": ["6a7080", "14161e"], "rim": "c8e0ff", "ridges": ["2a3248", "22293c", "1a2030", "121620"],
		"haze": "8aa0d0", "nebula": "4a6aff", "body": "ringed", "jag": 0.7},
]

var clock := 0.0              # flight time on this map (wind gusts)
const CELL := 12.0            # world units between terrain points
const VIEW := Vector2(704, 1000)
const PAD_W := {2: 120.0, 3: 84.0, 5: 58.0}

var kind := "Hills"
var noise := FastNoiseLite.new()

func world_index() -> int:
	return int((level - 1) / LEVELS_PER_WORLD) % WORLDS.size()

## 0 on the first tour of the worlds, 1 on the second...
func lap() -> int:
	return int((level - 1) / (LEVELS_PER_WORLD * WORLDS.size()))

func world() -> Dictionary:
	return WORLDS[world_index()]

## 1..LEVELS_PER_WORLD inside the current world.
func world_level() -> int:
	return (level - 1) % LEVELS_PER_WORLD + 1

## 0..1 over the whole first tour (then stays 1).
func tour() -> float:
	return clampf(float(level - 1) / float(LEVELS_PER_WORLD * WORLDS.size() - 1), 0.0, 1.0)

## The level's landscape kind (level 1 is always gentle hills).
func level_kind() -> String:
	var k: Array = world().kinds
	return k[(world_level() - 1) % k.size()]

## 0..1: how wild the elevation gets: climbs inside each world and world by world.
func depth() -> float:
	var inside := float(world_level() - 1) / float(LEVELS_PER_WORLD - 1)
	return clampf(inside * 0.45 + world_index() * 0.08 + lap() * 0.3, 0.0, 1.0)

func gravity() -> float:
	var inside := float(world_level() - 1) / float(LEVELS_PER_WORLD - 1)
	return GRAVITY_BASE * float(world().g) * (0.7 + 0.3 * ramp()) * (1.0 + 0.12 * inside) * (1.0 + 0.08 * lap())

func max_fuel() -> float:
	return maxf(150.0, lerpf(330.0, 200.0, tour()) - lap() * 20.0)   # the world is bigger: more to fly

## Side push right now (+ = to the right): gusts that swell and turn.
func wind_now() -> float:
	var w := float(world().wind) * (1.0 + 0.15 * lap())
	if w <= 0.0:
		return 0.0
	return w * (0.55 * sin(clock * 0.35 + level) + 0.3 * sin(clock * 1.1) + 0.15 * sin(clock * 2.7))

func step(dt: float, turn: int, thrust: bool) -> String:
	if state == "flying":
		clock += dt
		vel.x += wind_now() * dt
	return super.step(dt, turn, thrust)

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
	clock = 0.0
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

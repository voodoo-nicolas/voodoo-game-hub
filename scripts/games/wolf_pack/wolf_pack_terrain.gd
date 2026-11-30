extends RefCounted

## Stonewater's ground (2026-11-25 map pass, owner: "much bigger maps, greater
## difference between high and low points, water / streams / waterfalls").
## Pure data, headless-testable. A height field on a 64 px grid, terraced into
## TIERS ledges with sharp cliffs (and soft ramps where the ramp noise says so),
## rivers carved downhill (a drop across a ledge = a waterfall), a lake, a dirt
## trail with fords, and a forest density for the tree placer.
## The game turns it into two textures for the ground shader; the engine asks it
## about water (wading / swimming) and cliffs (elk can't climb them, wolves scramble).
## A map is a RECIPE: later story levels add their own (rivers, lakes, falls on/off).

const CELL := 64.0
const TIERS := 5.0
const STEP := 1.0 / TIERS
## Height gain per cell above which the ground counts as a cliff face.
const CLIFF_SLOPE := 0.1

var gw: int = 0
var gh: int = 0
var world := Vector2.ZERO
var height := PackedFloat32Array()   # 0..1, terraced
var water := PackedFloat32Array()    # 0 dry .. 1 deep
var trail := PackedFloat32Array()    # 0..1 dirt trail
var forest := PackedFloat32Array()   # 0..1 tree density
var falls: Array = []                # world positions of waterfalls
var lake_c := Vector2.ZERO

## The M0 map: mountains to the north-east, a river falling down the ledges to a
## lake in the south-west, a western stream past the den, Howl Point on a hill.
## Positions are fractions of the map size.
const VALLEY := {
	"seed": 4417,
	"den": Vector2(0.18, 0.80), "landmark": Vector2(0.50, 0.46), "meadow": Vector2(0.70, 0.28),
	"rivers": [
		{"pts": [Vector2(0.93, 0.0), Vector2(0.86, 0.12), Vector2(0.79, 0.19), Vector2(0.66, 0.40),
			Vector2(0.60, 0.55), Vector2(0.55, 0.66), Vector2(0.44, 0.74), Vector2(0.36, 0.83)], "w": 1.5},
		{"pts": [Vector2(0.0, 0.16), Vector2(0.08, 0.24), Vector2(0.17, 0.38), Vector2(0.20, 0.52),
			Vector2(0.27, 0.66), Vector2(0.31, 0.80)], "w": 0.95},
	],
	"lake": {"c": Vector2(0.33, 0.86), "r": Vector2(0.075, 0.07)},
	"trail": [Vector2(0.18, 0.80), Vector2(0.24, 0.70), Vector2(0.33, 0.60), Vector2(0.42, 0.52),
		Vector2(0.50, 0.46), Vector2(0.60, 0.37), Vector2(0.70, 0.28)],
}

static var _cache := {}

## Built maps are kept (one per recipe seed and size): building one takes a moment.
static func get_map(size: Vector2, recipe: Dictionary = VALLEY):
	var key := "%d_%d_%d" % [int(recipe.seed), int(size.x), int(size.y)]
	if not _cache.has(key):
		var t = load("res://scripts/games/wolf_pack/wolf_pack_terrain.gd").new()
		t.build(size, recipe)
		_cache[key] = t
	return _cache[key]

func build(size: Vector2, recipe: Dictionary) -> void:
	world = size
	gw = int(ceil(size.x / CELL)) + 1
	gh = int(ceil(size.y / CELL)) + 1
	var n := gw * gh
	height.resize(n)
	water.resize(n)
	trail.resize(n)
	forest.resize(n)
	water.fill(0.0)
	trail.fill(0.0)
	falls.clear()
	var sd: int = recipe.seed
	var big := _noise(sd, 0.012, 5)
	var mid := _noise(sd + 1, 0.04, 3)
	var ramp := _noise(sd + 2, 0.03, 2)
	var woods := _noise(sd + 3, 0.035, 4)
	var den: Vector2 = recipe.den * size
	var lm: Vector2 = recipe.landmark * size
	var meadow: Vector2 = recipe.meadow * size
	# 1. Raw height: noise, rising to the north-east, a hill under Howl Point.
	for y in gh:
		for x in gw:
			var i := y * gw + x
			var p := Vector2(x, y) * CELL
			var f := Vector2(float(x) / gw, float(y) / gh)
			var hv: float = big[i] * 0.62 + mid[i] * 0.16 + (1.0 - f.y) * 0.34 + f.x * 0.16 - 0.12
			hv += 0.30 * exp(-p.distance_squared_to(lm) / (1500.0 * 1500.0))
			# Flat ground at the den and in the meadow (soft pull to one level).
			hv = lerpf(hv, 0.33, exp(-p.distance_squared_to(den) / (900.0 * 900.0)))
			hv = lerpf(hv, 0.62, 0.8 * exp(-p.distance_squared_to(meadow) / (1700.0 * 1700.0)))
			height[i] = clampf(hv, 0.0, 0.999)
	# 2. Trail mask first: the trail ramps through the ledges instead of cliffing.
	var tr_pts: Array = []
	for q in recipe.trail:
		tr_pts.append((q as Vector2) * size)
	_stamp_line(_wiggle(tr_pts, sd + 9, 80.0), 1.6, trail)
	# 3. Terraces: sharp ledges, soft ramps where the ramp noise is low or on the trail.
	for i in n:
		var x: float = height[i] * TIERS
		var k := floorf(x)
		var fr := x - k
		var sharp := smoothstep(0.46, 0.54, fr)
		var cliff := smoothstep(0.32, 0.44, ramp[i]) * (1.0 - trail[i])
		height[i] = (k + lerpf(fr, sharp, cliff)) / TIERS
	# 4. Lake, then rivers carved downhill into it.
	if recipe.has("lake"):
		lake_c = recipe.lake.c * size
		var rr: Vector2 = recipe.lake.r * size
		var level := STEP * 1.0
		for y in gh:
			for x in gw:
				var i := y * gw + x
				var d := ((Vector2(x, y) * CELL - lake_c) / rr)
				var edge: float = d.length() + (mid[i] - 0.5) * 0.5
				if edge < 1.0:
					height[i] = minf(height[i], level - 0.02)
					water[i] = maxf(water[i], clampf((1.0 - edge) * 2.5, 0.08, 1.0))
				elif edge < 1.6:
					height[i] = minf(height[i], lerpf(level, height[i], (edge - 1.0) / 0.6))
	for rv in recipe.get("rivers", []):
		var pts: Array = []
		for q in rv.pts:
			pts.append((q as Vector2) * size)
		_carve_river(_wiggle(pts, sd + pts.size(), 140.0), float(rv.w))
	# 5. Fords: where the trail crosses water it is shallow.
	for i in n:
		if trail[i] > 0.5 and water[i] > 0.0:
			water[i] = minf(water[i], 0.22)
	# 6. Forest: clumps, none in water, on the trail, at the den or in the meadow.
	for y in gh:
		for x in gw:
			var i := y * gw + x
			var p := Vector2(x, y) * CELL
			var fo := smoothstep(0.42, 0.62, woods[i])
			fo *= 1.0 - clampf(water[i] * 6.0, 0.0, 1.0)
			fo *= 1.0 - trail[i]
			fo *= smoothstep(500.0, 900.0, p.distance_to(den))
			fo *= smoothstep(900.0, 1700.0, p.distance_to(meadow)) * 0.85 + 0.15
			fo *= smoothstep(350.0, 600.0, p.distance_to(lm))
			forest[i] = fo

## Noise as a flat array (FastNoiseLite's image is made in C++, quick on phones).
func _noise(sd: int, freq: float, octaves: int) -> PackedFloat32Array:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = octaves
	var img := nz.get_image(gw, gh, false, false, true)
	var raw := img.get_data()
	var out := PackedFloat32Array()
	out.resize(gw * gh)
	var bpp := raw.size() / (gw * gh)
	for i in gw * gh:
		out[i] = raw[i * bpp] / 255.0
	return out

## Densifies a polyline (every ~half a cell) and bends it so it meanders.
func _wiggle(pts: Array, sd: int, amp: float) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var ph := r.randf() * TAU
	var out: Array = []
	var total := 0.0
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var steps := maxi(1, int(a.distance_to(b) / (CELL * 0.5)))
		var side := (b - a).normalized().orthogonal()
		for s in steps:
			var t := float(s) / steps
			total += a.distance_to(b) / steps
			var bend := sin(total / 900.0 + ph) * amp + sin(total / 330.0 + ph * 2.0) * amp * 0.35
			# No bend at the ends, so rivers meet the lake and the trail its stops.
			var fade := minf(1.0, minf(float(k) + t, float(pts.size() - 1) - float(k) - t))
			out.append(a.lerp(b, t) + side * bend * fade)
	out.append(pts[pts.size() - 1])
	return out

## Stamps a soft disc of radius r (cells) along the line into arr (max).
func _stamp_line(line: Array, r: float, arr: PackedFloat32Array) -> void:
	var ri := int(ceil(r)) + 1
	for p in line:
		var cx := int((p as Vector2).x / CELL)
		var cy := int((p as Vector2).y / CELL)
		for y in range(maxi(0, cy - ri), mini(gh, cy + ri + 1)):
			for x in range(maxi(0, cx - ri), mini(gw, cx + ri + 1)):
				var d := (Vector2(x, y) * CELL).distance_to(p) / CELL
				var v := clampf(1.0 - (d - r * 0.5) / (r * 0.5), 0.0, 1.0)
				var i := y * gw + x
				arr[i] = maxf(arr[i], v)

## Carves a river: its surface only ever goes down (a big drop is a waterfall),
## the bed sits under it, and the banks slope down to it.
func _carve_river(line: Array, w: float) -> void:
	var surf := PackedFloat32Array()
	var lvl := 1.0
	var lake_lvl := STEP * 1.0 - 0.02
	for p in line:
		lvl = minf(lvl, sample(height, p))
		lvl = maxf(lvl, lake_lvl)
		surf.append(lvl)
	# A fall: the surface drops most of a ledge within ~3 cells (one per ledge crossing).
	var last := -99
	for k in range(6, line.size()):
		if surf[k - 6] - surf[k] > STEP * 0.5 and k - last > 12:
			falls.append(line[k - 3])
			last = k
	var bank := 4.0
	var ri := int(ceil(w + bank)) + 1
	for k in line.size():
		var p: Vector2 = line[k]
		var s: float = surf[k]
		var cx := int(p.x / CELL)
		var cy := int(p.y / CELL)
		for y in range(maxi(0, cy - ri), mini(gh, cy + ri + 1)):
			for x in range(maxi(0, cx - ri), mini(gw, cx + ri + 1)):
				var i := y * gw + x
				var d := (Vector2(x, y) * CELL).distance_to(p) / CELL
				if d < w:
					height[i] = minf(height[i], s - 0.025)
					water[i] = maxf(water[i], 0.25 + 0.75 * (1.0 - d / w))
				elif d < w + bank:
					height[i] = minf(height[i], lerpf(s, height[i], smoothstep(0.0, 1.0, (d - w) / bank)))

# ---------- queries ----------

func sample(arr: PackedFloat32Array, p: Vector2) -> float:
	var fx := clampf(p.x / CELL, 0.0, gw - 1.001)
	var fy := clampf(p.y / CELL, 0.0, gh - 1.001)
	var x0 := int(fx)
	var y0 := int(fy)
	var tx := fx - x0
	var ty := fy - y0
	var i := y0 * gw + x0
	var a := lerpf(arr[i], arr[i + 1], tx)
	var b := lerpf(arr[i + gw], arr[i + gw + 1], tx)
	return lerpf(a, b, ty)

func height_at(p: Vector2) -> float:
	return sample(height, p)

func water_at(p: Vector2) -> float:
	return sample(water, p)

func forest_at(p: Vector2) -> float:
	return sample(forest, p)

func trail_at(p: Vector2) -> float:
	return sample(trail, p)

## Height gained per cell moving from a to b (negative = going down).
func climb(a: Vector2, b: Vector2) -> float:
	var d := a.distance_to(b)
	if d < 0.01:
		return 0.0
	return (height_at(b) - height_at(a)) / d * CELL

## Steepest slope round p (per cell): cliffs, for the tree placer.
func slope_at(p: Vector2) -> float:
	var e := CELL * 0.5
	var gx := height_at(p + Vector2(e, 0)) - height_at(p - Vector2(e, 0))
	var gy := height_at(p + Vector2(0, e)) - height_at(p - Vector2(0, e))
	return Vector2(gx, gy).length()

# ---------- textures ----------

## Height as half floats (no banding in the hill shading).
func height_image() -> Image:
	var img := Image.create(gw, gh, false, Image.FORMAT_RH)
	for y in gh:
		for x in gw:
			img.set_pixel(x, y, Color(height[y * gw + x], 0, 0))
	return img

## r water, g trail, b forest.
func info_image() -> Image:
	var img := Image.create(gw, gh, false, Image.FORMAT_RGBA8)
	for y in gh:
		for x in gw:
			var i := y * gw + x
			img.set_pixel(x, y, Color(water[i], trail[i], forest[i], 1.0))
	return img

## Minimap colour of a spot.
func map_color(p: Vector2) -> Color:
	var w := water_at(p)
	if w > 0.15:
		return Color(0.16, 0.36, 0.5).lerp(Color(0.08, 0.2, 0.34), w)
	var h := height_at(p)
	var c := Color(0.36, 0.5, 0.2).lerp(Color(0.5, 0.52, 0.46), smoothstep(0.75, 1.0, h))
	c = c.lerp(Color(0.12, 0.28, 0.14), forest_at(p) * 0.8)
	c = c.lerp(Color(0.5, 0.38, 0.22), trail_at(p) * 0.8)
	if slope_at(p) > CLIFF_SLOPE * 1.2:
		c = Color(0.42, 0.42, 0.4)
	return c * (0.7 + 0.5 * h)

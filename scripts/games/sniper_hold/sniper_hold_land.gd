extends RefCounted

## The Hunt: the ground of a region. Pure maths, no nodes: the rules and the 3D view read the same hills, water, trees and
## bushes from here, so a trunk you see is a trunk that stops a bullet and a hill hides you for real.
## x / z in metres, the middle of the map is (0, 0); water stands at y = 0 everywhere.

const HALF := 300.0            # the ground goes this far each way
const PLAY := 256.0            # and you may walk this far
const CELL := 4.0
const N := 151                 # corners a side
const BIN := 8.0               # trees are kept in squares of this size

## amp = height of the hills, rough = small bumps, rim = how high the edges rise, wood = how much of it is forest (0..1),
## gap = metres between trees in a forest, lakes = [x, z, radius], river = [z where it runs, swing, half width] or [].
const LANDS := {
	"rockies": {"amp": 17.0, "rough": 1.2, "rim": 46.0, "wood": 0.36, "gap": 8.0, "lakes": [[96.0, -58.0, 44.0]], "river": [], "bush": 0.10, "rocks": 130},
	"alps": {"amp": 26.0, "rough": 1.6, "rim": 70.0, "wood": 0.38, "gap": 8.0, "lakes": [[-70.0, 60.0, 34.0]], "river": [], "bush": 0.08, "rocks": 170},
	"jungle": {"amp": 13.0, "rough": 1.0, "rim": 34.0, "wood": 0.52, "gap": 7.6, "lakes": [], "river": [30.0, 62.0, 13.0], "bush": 0.30, "rocks": 40},
	"outback": {"amp": 7.0, "rough": 0.7, "rim": 20.0, "wood": 0.33, "gap": 13.0, "lakes": [[60.0, 84.0, 30.0]], "river": [], "bush": 0.12, "rocks": 120},
	"himalaya": {"amp": 38.0, "rough": 2.0, "rim": 86.0, "wood": 0.36, "gap": 8.4, "lakes": [[-96.0, -30.0, 26.0]], "river": [], "bush": 0.14, "rocks": 190},
	"taiga": {"amp": 15.0, "rough": 1.0, "rim": 40.0, "wood": 0.46, "gap": 7.6, "lakes": [], "river": [-46.0, 48.0, 10.0], "bush": 0.08, "rocks": 80},
	"savanna": {"amp": 6.0, "rough": 0.5, "rim": 16.0, "wood": 0.33, "gap": 15.5, "lakes": [[-52.0, -70.0, 32.0]], "river": [], "bush": 0.10, "rocks": 60},
}

var name := ""
var lay: Dictionary
var h := PackedFloat32Array()
var shore := PackedFloat32Array()      # metres to the water's edge, one value a corner (below 0 = in it)
var wood := PackedFloat32Array()       # 0 open .. 1 deep forest, one value a corner
var trees: Array = []                  # {p: Vector3, r: trunk, s: size, a: turn, k: kind 0..}
var bushes: Array = []                 # {p, r, s, a, k}
var rocks: Array = []                  # {p, r, s, a, k}
var start := Vector3.ZERO
var start_yaw := 0.0
var _bin := {}                         # square -> [trunks and big rocks]
var _soft := {}                        # square -> [bushes]
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _n3 := FastNoiseLite.new()

func make(land: String, seed_: int) -> void:
	name = land
	lay = LANDS[land]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 977 + land.hash()
	for n in [[_n1, 0.0062, 3], [_n2, 0.0125, 2], [_n3, 0.05, 2]]:
		(n[0] as FastNoiseLite).noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n[0].seed = rng.randi() % 100000
		n[0].frequency = n[1]
		n[0].fractal_octaves = n[2]
	h.resize(N * N)
	shore.resize(N * N)
	wood.resize(N * N)
	for j in N:
		for i in N:
			var x := i * CELL - HALF
			var z := j * CELL - HALF
			var d := _shore(x, z)
			shore[j * N + i] = d
			h[j * N + i] = _raw(x, z, d)
	for j in N:
		for i in N:
			wood[j * N + i] = _wooded(i * CELL - HALF, j * CELL - HALF, shore[j * N + i])
	_pick_start(rng)
	_grow(rng)

func _raw(x: float, z: float, d: float) -> float:
	var amp: float = lay.amp
	var v := _n1.get_noise_2d(x, z)
	var y: float = 4.5 + (v * 0.5 + 0.5) * (v * 0.5 + 0.5) * amp * 2.0 + _n2.get_noise_2d(x, z) * amp * 0.28 + _n3.get_noise_2d(x, z) * lay.rough
	var e := maxf(absf(x), absf(z)) / HALF
	var out := smoothstep(0.76, 1.0, e)
	y += out * out * float(lay.rim) * (0.75 + 0.5 * _n2.get_noise_2d(x + 900.0, z))
	y = maxf(y, 1.6 + _n3.get_noise_2d(x, z) * 0.4)
	if d < 46.0:
		var bank := 0.35 + maxf(d, 0.0) * 0.10
		y = lerpf(bank, y, smoothstep(0.0, 46.0, d))
	if d < 3.0:
		y = lerpf(maxf(-2.6, d * 0.30), y, smoothstep(-1.0, 3.0, d))
	return y

## Metres to the nearest water: below 0 = inside it.
func water_edge(x: float, z: float) -> float:
	return _read(shore, x, z)

func _shore(x: float, z: float) -> float:
	var best := 999.0
	for l in lay.lakes:
		var a := atan2(z - l[1], x - l[0])
		var r: float = l[2] * (1.0 + 0.16 * sin(a * 2.0 + 1.0) + 0.10 * sin(a * 3.0 + 4.0))
		best = minf(best, Vector2(x - l[0], z - l[1]).length() - r)
	if lay.river.size() == 3:
		best = minf(best, absf(z - _river(x)) * 0.86 - float(lay.river[2]) * (1.0 + 0.25 * sin(x * 0.021)))
	return best

func _river(x: float) -> float:
	return float(lay.river[0]) + float(lay.river[1]) * sin(x * 0.0125 + 0.6) + 14.0 * sin(x * 0.034)

func _wooded(x: float, z: float, d: float) -> float:
	var v := _n2.get_noise_2d(x * 0.62 + 400.0, z * 0.62 - 200.0) * 0.5 + 0.5
	v += _n3.get_noise_2d(x * 0.5, z * 0.5) * 0.10
	var full: float = lay.wood
	v = smoothstep(1.0 - full - 0.10, 1.0 - full + 0.12, v * 0.86 + 0.07)
	return v * smoothstep(1.0, 9.0, d)

static func _read(a: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x + HALF) / CELL, 0.0, N - 1.001)
	var fz := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var k := j * N + i
	return lerpf(lerpf(a[k], a[k + 1], fx), lerpf(a[k + N], a[k + N + 1], fx), fz)

func height(x: float, z: float) -> float:
	return _read(h, x, z)

func forest(x: float, z: float) -> float:
	return _read(wood, x, z)

func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 2.0, z) - height(x + 2.0, z), 4.0, height(x, z - 2.0) - height(x, z + 2.0)).normalized()

func steep(x: float, z: float) -> float:
	return 1.0 - normal(x, z).y

func _pick_start(rng: RandomNumberGenerator) -> void:
	var best := -INF
	for k in 60:
		var a := rng.randf() * TAU
		var x := cos(a) * rng.randf_range(170.0, 225.0)
		var z := sin(a) * rng.randf_range(170.0, 225.0)
		x = clampf(x, -PLAY + 20.0, PLAY - 20.0)
		z = clampf(z, -PLAY + 20.0, PLAY - 20.0)
		if water_edge(x, z) < 24.0:
			continue
		var s := -steep(x, z) * 80.0 - forest(x, z) * 6.0 + minf(height(x, z), 26.0) * 0.12 + rng.randf()
		if s > best:
			best = s
			start = ground(x, z)
	start_yaw = atan2(start.x, start.z)           # looks at the middle of the map

func _grow(rng: RandomNumberGenerator) -> void:
	var gap: float = lay.gap
	var n := int(HALF * 2.0 / gap)
	for j in n:
		for i in n:
			var x := (i + rng.randf()) * gap - HALF
			var z := (j + rng.randf()) * gap - HALF
			var w := forest(x, z)
			var chance := w * 0.94 + 0.022
			var r := rng.randf()
			var kind := rng.randi() % 4
			var s := rng.randf_range(0.78, 1.25)
			var a := rng.randf() * TAU
			if r > chance or water_edge(x, z) < 2.5 or steep(x, z) > 0.30 or Vector2(x - start.x, z - start.z).length() < 9.0:
				continue
			var t := {"p": ground(x, z), "r": 0.20 * s, "s": s, "a": a, "k": kind}
			trees.append(t)
			_put(_bin, t)
	var m := int(HALF * 2.0 / 7.0)
	for j in m:
		for i in m:
			var x := (i + rng.randf()) * 7.0 - HALF
			var z := (j + rng.randf()) * 7.0 - HALF
			var w := forest(x, z)
			var r := rng.randf()
			var s := rng.randf_range(0.7, 1.3)
			var a := rng.randf() * TAU
			var kind := rng.randi() % 3
			if r > float(lay.bush) * (0.6 + 2.4 * w * (1.0 - w) * 2.0) or water_edge(x, z) < 1.2 or steep(x, z) > 0.30 or Vector2(x - start.x, z - start.z).length() < 6.0:
				continue
			var b := {"p": ground(x, z), "r": 1.1 * s, "s": s, "a": a, "k": kind}
			bushes.append(b)
			_put(_soft, b)
	for i in int(lay.rocks):
		var x := rng.randf_range(-HALF, HALF)
		var z := rng.randf_range(-HALF, HALF)
		var s := rng.randf_range(0.4, 1.0)
		s = s * s * 2.6 + 0.25
		var a := rng.randf() * TAU
		if Vector2(x - start.x, z - start.z).length() < 8.0:
			continue
		var b := {"p": ground(x, z), "r": s * 0.85, "s": s, "a": a, "k": i % 3}
		rocks.append(b)
		if s > 0.7:
			_put(_bin, b)

func _put(d: Dictionary, t: Dictionary) -> void:
	var k := _key(t.p.x, t.p.z)
	if not d.has(k):
		d[k] = []
	d[k].append(t)

static func _key(x: float, z: float) -> int:
	return (int(floor(x / BIN)) + 512) * 4096 + int(floor(z / BIN)) + 512

## Trunks and boulders within `r` metres.
func near(x: float, z: float, r: float, soft: bool = false) -> Array:
	var o: Array = []
	var d := _soft if soft else _bin
	var x0 := x - r - 1.0
	while x0 < x + r + 1.0 + BIN:
		var z0 := z - r - 1.0
		while z0 < z + r + 1.0 + BIN:
			for t in d.get(_key(x0, z0), []):
				if Vector2(t.p.x - x, t.p.z - z).length() < r + t.r:
					o.append(t)
			z0 += BIN
		x0 += BIN
	return o

## Pushes a walker of radius `r` out of trunks, steep slopes and deep water; keeps it on the map.
func slide(from: Vector3, to: Vector3, r: float, edge: float = PLAY) -> Vector3:
	to.x = clampf(to.x, -edge, edge)
	to.z = clampf(to.z, -edge, edge)
	for t in near(to.x, to.z, r):
		var d := Vector2(to.x - t.p.x, to.z - t.p.z)
		var l := d.length()
		var need: float = r + t.r
		if l < need:
			d = d / l if l > 0.001 else Vector2(1, 0)
			to.x = t.p.x + d.x * need
			to.z = t.p.z + d.y * need
	if height(to.x, to.z) < -0.7 and height(from.x, from.z) > height(to.x, to.z):
		return from
	to.y = height(to.x, to.z)
	return to

## Is the straight line a -> b free of ground, trunks and boulders? Returns how far along it the first thing stands (1 = free).
func clear(a: Vector3, b: Vector3, trunks: bool = true) -> float:
	var d := b - a
	var l := Vector2(d.x, d.z).length()
	var best := 1.0
	var n := maxi(int(l / 3.0), 2)
	var prev := 0.0
	for i in range(1, n + 1):
		var t := i / float(n)
		var p := a + d * t
		if p.y < height(p.x, p.z):
			var lo := prev
			var hi := t
			for q in 5:
				var m := (lo + hi) * 0.5
				p = a + d * m
				if p.y < height(p.x, p.z):
					hi = m
				else:
					lo = m
			best = hi
			break
		prev = t
	if not trunks or l < 0.01:
		return best
	var f := Vector2(d.x, d.z) / l
	var seen := {}
	var s := 0.0
	while s < l * best + BIN:
		var px := a.x + f.x * s
		var pz := a.z + f.y * s
		for ox in [-1, 0, 1]:
			for oz in [-1, 0, 1]:
				var k := _key(px + ox * BIN * 0.5, pz + oz * BIN * 0.5)
				if seen.has(k):
					continue
				seen[k] = true
				for t in _bin.get(k, []):
					var q := Vector2(t.p.x - a.x, t.p.z - a.z)
					var along := q.dot(f)
					if along < 0.0 or along > l * best:
						continue
					if absf(q.cross(f)) < t.r:
						var y := a.y + d.y * along / l
						var tall: float = t.s * 5.0 if t.r < 0.45 else t.r * 0.9
						if y > t.p.y - 1.0 and y < t.p.y + tall:
							best = maxf(along - t.r, 0.0) / l
		s += BIN * 0.5
	return best

## Leaves in the way (0 = none): they hide you, but a bullet goes through.
func cover(a: Vector3, b: Vector3) -> float:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var l := d.length()
	if l < 1.0:
		return 0.0
	d /= l
	var o := 0.0
	for t in near(a.x, a.z, 5.0, true):         # what stands close to the hunter hides best
		var q := Vector2(t.p.x - a.x, t.p.z - a.z)
		var along := q.dot(d)
		if along > -0.5 and absf(q.cross(d)) < t.r:
			o = maxf(o, 1.0)
	return o

## How well a place suits an animal (its "home"), 0..1.
func suits(home: String, x: float, z: float) -> float:
	var w := forest(x, z)
	var e := water_edge(x, z)
	if e < 3.0 or steep(x, z) > 0.24:
		return 0.0
	match home:
		"open":
			return 1.0 - w
		"forest":
			return smoothstep(0.35, 0.9, w)
		"edge":
			return clampf(1.0 - absf(w - 0.35) * 2.2, 0.0, 1.0)
		"water":
			return smoothstep(70.0, 12.0, e)
		"hill":
			return smoothstep(6.0, 6.0 + float(lay.amp) * 0.8, height(x, z)) * (1.0 - w * 0.6)
	return 0.5

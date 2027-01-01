extends "res://scripts/games/turned2/turned2_act4_rooms.gd"

## Turned (3D): the sewer under the whole city ("sewer", owner 2027-01-01: to explore, with people and rats in it, and a way about by
## day out of the sun). It lies in the same metres as the quarters over it, so the map can draw it under them, and a hatch comes up
## about where one went down.
##   LINES      the tunnels, all of one width; where two of them meet stands a vault open to both (worked out from the lines)
##   CHAMBERS   halls of square vaults on pillars: the cistern, the camp, the rat catcher's, the beggars', the smugglers', a dry room
## The floor is a channel of shallow water between two ledges. turned2_hatches.gd has the ladders.

const Hatches = preload("res://scripts/games/turned2/turned2_hatches.gd")
const W := 2.1                   # half the width of a tunnel
const S := 1.5                   # where its vault begins
const R := 1.8                   # how high the vault rises over that
const LEDGE := 0.16
const SEE := [34.0, 40.0, 52.0, 60.0]
const WALL := Color(0.66, 0.60, 0.57)
const OLD := Color(0.50, 0.50, 0.48)

## name -> [along x?, the other coordinate, from, to]
const LINES := {
	"old_w": [true, 30.0, -48.0, 27.5], "old_e": [true, 30.0, 52.5, 104.0], "hill": [true, -48.0, -84.0, 40.0], "west": [false, -30.0, -48.0, 146.0],
	"mid_n": [false, 40.0, -88.0, 17.5], "mid_s": [false, 40.0, 42.5, 88.0], "east": [false, 104.0, -16.0, 66.0], "sea": [true, 66.0, 104.0, 150.0],
	"graves": [true, -88.0, 40.0, 88.0], "gas": [true, 120.0, -92.0, -30.0], "mill": [true, 88.0, -30.0, 40.0],
	"to_camp": [true, 104.0, -30.0, -25.0], "to_rats": [false, 4.0, 88.0, 93.0], "to_den": [false, -6.0, -53.0, -48.0], "to_beggars": [false, 72.0, 25.0, 30.0], "to_store": [false, 130.0, 66.0, 71.0],
}
## name -> [corner x, corner z, vaults in x, in z, how wide one is, where it begins, how high it rises]
const CHAMBERS := {
	"cistern": [27.5, 17.5, 5, 5, 5.0, 3.0, 2.3], "camp": [-25.0, 101.5, 3, 2, 5.0, 2.0, 2.0], "rats": [1.5, 93.0, 1, 1, 5.0, 1.8, 1.7],
	"den": [-8.5, -58.0, 1, 1, 5.0, 1.8, 1.7], "beggars": [69.5, 20.0, 2, 1, 5.0, 1.8, 1.8], "store": [127.5, 71.0, 2, 2, 5.0, 2.0, 2.0],
}

var _rects := {}                 # group -> [Rect2, line or ""]
var _lamp_n := 0

static func rise(d: float, half: float, s: float, r: float) -> float:
	return s + r * sqrt(maxf(0.0, 1.0 - pow(d / half, 2.0)))

## Far pieces are left out, except along the tunnel she looks down.
func in_view(g: String, c: Vector3) -> bool:
	var q: Array = _rects.get(g, [])
	if q.is_empty():
		return true
	var p := Vector2(c.x, c.z)
	if (q[0] as Rect2).grow(34.0).has_point(p):
		return true
	if q[1] != "":
		var l: Array = LINES[q[1]]
		return absf((p.y if l[0] else p.x) - l[1]) < 3.0 and (q[0] as Rect2).grow(90.0).has_point(p)
	return false

func _sewer() -> void:
	b.wet = 1.0
	a.under = true
	var cuts := _meetings()
	for n in LINES:
		_line(n, cuts)
	for m in cuts:
		_meeting(m)
	for n in CHAMBERS:
		_chamber(n)
	b.group = ""
	_home_()
	_outfall()
	_cistern()
	_camp()
	_rat_catcher()
	_den()
	_beggars()
	_store()
	_bones()
	for h in Hatches.ALL:
		_ladder(h)
	_spots()
	a.bounds = AABB(Vector3(-94.5, -1, -92.0), Vector3(246.5, 9, 240.5))
	a.look = {"indoor": true, "vast": true, "ambient": Color("47504e"), "amb": 0.62, "ambient_night": Color("3c4645"), "amb_night": 0.72, "dust": 0.5, "mist": 0.045, "cover": 0.6, "sun": 0.0, "exposure": 1.34, "lamps": 2.0, "least": 5.2}

func _home_() -> void:
	b.xf = Transform3D.IDENTITY

# ---------------------------------------------------------------- where the tunnels meet

## [x, z, {"w": open, "e", "n", "s"}] of every point where two lines touch.
static func _meetings() -> Array:
	var out: Array = []
	for n in LINES:
		for m in LINES:
			var p: Array = LINES[n]
			var q: Array = LINES[m]
			if not p[0] or q[0]:                                # p along x, q along z
				continue
			if q[1] < p[2] - 0.1 or q[1] > p[3] + 0.1 or p[1] < q[2] - 0.1 or p[1] > q[3] + 0.1:
				continue
			out.append([q[1], p[1], {"w": p[2] < q[1] - 0.1, "e": p[3] > q[1] + 0.1, "n": q[2] < p[1] - 0.1, "s": q[3] > p[1] + 0.1}])
	return out

func _meeting(m: Array) -> void:
	var x: float = m[0]
	var z: float = m[1]
	b.group = "m%d_%d" % [int(x), int(z)]
	_rects[b.group] = [Rect2(x - W, z - W, W * 2.0, W * 2.0), ""]
	_home_()
	_vault(x, z, W, S, R, "brick_brown", WALL)
	_floor(x - W, x + W, z - W, z + W, 0.0, "rubble", Color(0.34, 0.34, 0.31))
	_water(x - W, x + W, z - W, z + W)
	# a closed side is a wall up to the vault
	for s in [["n", Vector2(x - W, z - W), Vector2(x + W, z - W)], ["e", Vector2(x + W, z - W), Vector2(x + W, z + W)], ["s", Vector2(x + W, z + W), Vector2(x - W, z + W)], ["w", Vector2(x - W, z + W), Vector2(x - W, z - W)]]:
		if not m[2][s[0]]:
			_strip(s[1], s[2], 12, func(_d): return 0.0, func(d): return rise(d, W, S, R) + 0.12)
			_block(s[1], s[2])
	# and every open one an arch of stone
	b.use("ashlar", OLD)
	for s in [["n", 0.0, -W], ["s", 0.0, W], ["w", -W, 0.0], ["e", W, 0.0]]:
		if m[2][s[0]]:
			_rib(Vector3(x + s[1], 0, z + s[2]), s[1] != 0.0, W, S, R)

## An arch of stone across a tunnel.
func _rib(p: Vector3, along_x: bool, half: float, s: float, r: float) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5 if along_x else 0.0), p)
	var row: Array = []
	for i in 13:
		var t := PI * i / 12.0
		row.append(Vector3(cos(t) * (half - 0.02), s + sin(t) * (r - 0.02), 0))
	b.use("ashlar", OLD)
	for i in 12:
		var d: Vector3 = row[i + 1] - row[i]
		b.box((row[i] + row[i + 1]) * 0.5, Vector3(d.length() * 0.97, 0.20, 0.34), 0.02, Basis(Vector3(0, 0, 1), atan2(d.y, d.x)))
	for q in [-1.0, 1.0]:
		b.box(Vector3(q * (half - 0.06), s * 0.5, 0), Vector3(0.22, s, 0.36), 0.02)
	_home_()

# ---------------------------------------------------------------- pieces

## One square vault: where two barrels cross, the higher of the two.
func _vault(x: float, z: float, half: float, s: float, r: float, layer: String, c: Color) -> void:
	b.use(layer, c)
	var at := func(u: float, v: float) -> Vector3:
		var dx := (clampf(u, 0.0, 1.0) * 2.0 - 1.0) * half
		var dz := (clampf(v, 0.0, 1.0) * 2.0 - 1.0) * half
		return Vector3(x + dx, maxf(rise(dx, half, s, r), rise(dz, half, s, r)), z + dz)
	b.sheet(12, 12, at, Vector2(half * 2.0, half * 2.0))

## A wall from p to q (its front to the left of the way, as everywhere), from low(d) up to high(d), d = metres from its middle.
func _strip(p: Vector2, q: Vector2, n: int, low: Callable, high: Callable, layer: String = "brick_brown", c: Color = WALL) -> void:
	_home_()
	b.use(layer, c)
	var ln := p.distance_to(q)
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var d0 := (t0 - 0.5) * ln
		var d1 := (t1 - 0.5) * ln
		var e := p.lerp(q, t0)
		var f := p.lerp(q, t1)
		var l0: float = low.call(d0)
		var l1: float = low.call(d1)
		var h0: float = high.call(d0)
		var h1: float = high.call(d1)
		if h0 - l0 < 0.01 and h1 - l1 < 0.01:
			continue
		b.quad(Vector3(e.x, l0, e.y), Vector3(f.x, l1, f.y), Vector3(f.x, maxf(h1, l1 + 0.001), f.y), Vector3(e.x, maxf(h0, l0 + 0.001), e.y), [], 0.55 if l0 < 0.1 else 1.0, 1.0)

## What one cannot walk through behind such a wall.
func _block(p: Vector2, q: Vector2, h: float = 3.4) -> void:
	var d := (q - p).normalized()
	var m := (p + q) * 0.5 - Vector2(-d.y, d.x) * 0.25
	b.solid(Vector3(m.x, h * 0.5, m.y), Vector3(p.distance_to(q) + 0.9, h, 0.5), atan2(-d.y, d.x))

func _floor(x0: float, x1: float, z0: float, z1: float, y: float, layer: String, c: Color) -> void:
	_home_()
	b.use(layer, c)
	var nx := maxi(1, roundi((x1 - x0) / 6.0))
	var nz := maxi(1, roundi((z1 - z0) / 6.0))
	for i in nx:
		for j in nz:
			var xa := lerpf(x0, x1, float(i) / nx)
			var xb := lerpf(x0, x1, float(i + 1) / nx)
			var za := lerpf(z0, z1, float(j) / nz)
			var zb := lerpf(z0, z1, float(j + 1) / nz)
			b.quad(Vector3(xa, y, zb), Vector3(xb, y, zb), Vector3(xb, y, za), Vector3(xa, y, za))

func _water(x0: float, x1: float, z0: float, z1: float, y: float = 0.055) -> void:
	var m: String = b.mat
	b.mat = "water"
	b.tint(Color(0.62, 0.74, 0.60))
	var nx := maxi(1, roundi((x1 - x0) / 8.0))
	var nz := maxi(1, roundi((z1 - z0) / 8.0))
	for i in nx:
		for j in nz:
			b.quad(Vector3(lerpf(x0, x1, float(i) / nx), y, lerpf(z0, z1, float(j + 1) / nz)), Vector3(lerpf(x0, x1, float(i + 1) / nx), y, lerpf(z0, z1, float(j + 1) / nz)),
				Vector3(lerpf(x0, x1, float(i + 1) / nx), y, lerpf(z0, z1, float(j) / nz)), Vector3(lerpf(x0, x1, float(i) / nx), y, lerpf(z0, z1, float(j) / nz)))
	b.mat = m

func _oil(p: Vector3, yaw: float, energy: float = 1.15, range_: float = 10.5) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("iron", Color(0.30, 0.28, 0.26))
	b.tube([Vector3(0, 0.34, 0), Vector3(0, 0.40, 0.16), Vector3(0, 0.34, 0.28)], 0.014, 0.012, 5)
	k.lantern(Vector3(0, 0.0, 0.28), 0.075, 0.11, 0.24)
	k.lamp(Vector3(0, 0.1, 0.42), energy, range_, Color("ffae5c"), "oil")
	_home_()

## One tunnel, from meeting to meeting.
func _line(n: String, cuts: Array) -> void:
	var l: Array = LINES[n]
	var at: Array = []
	for m in cuts:
		if absf((m[1] if l[0] else m[0]) - l[1]) < 0.1:
			var s: float = m[0] if l[0] else m[1]
			if s > l[2] - 0.2 and s < l[3] + 0.2:
				at.append(s)
	at.sort()
	var from: float = l[2]
	var run := 0
	var joined := not at.is_empty() and absf(at[0] - l[2]) < 0.2
	for s in at + [INF]:
		var to: float = minf(s - W, l[3])
		if to - from > 0.3:
			_run(n, run, from, to, run == 0 and not joined and not n.begins_with("to_") and not (n == "old_e"), s == INF and not n.begins_with("to_") and n != "old_w" and n != "mid_n")
			run += 1
		from = s + W
	b.group = ""

func _run(n: String, i: int, s0: float, s1: float, cap0: bool, cap1: bool) -> void:
	var l: Array = LINES[n]
	var ln := s1 - s0
	b.group = "%s%d" % [n, i]
	var on := Transform3D(Basis.IDENTITY, Vector3(0, 0, l[1])) if l[0] else Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(l[1], 0, 0))      # local x along the tunnel, z across
	_rects[b.group] = [Rect2(s0, l[1] - W, ln, W * 2.0) if l[0] else Rect2(l[1] - W, s0, W * 2.0, ln), n]
	var pieces := maxi(1, roundi(ln / 6.0))
	for q in pieces:
		var x0 := lerpf(s0, s1, float(q) / pieces)
		var x1 := lerpf(s0, s1, float(q + 1) / pieces)
		b.xf = on
		b.use("brick_brown", WALL)
		var at := func(u: float, v: float) -> Vector3:
			var x := lerpf(x0, x1, u)
			v = clampf(v, 0.0, 1.0)
			if v < 1.0 / 6.0:
				return Vector3(x, S * v * 6.0, -W)
			if v > 5.0 / 6.0:
				return Vector3(x, S * (1.0 - v) * 6.0, W)
			var t := PI * (v - 1.0 / 6.0) * 1.5
			return Vector3(x, S + R * sin(t), -W * cos(t))
		b.sheet(1, 18, at, Vector2(x1 - x0, 9.1))
		for side in [-1.0, 1.0]:                               # the ledges, and the slime along the wall
			b.use("flagstone", Color(0.56, 0.55, 0.50))
			var za := 0.78 if side > 0.0 else -W - 0.08
			var zb := za + W - 0.70
			b.quad(Vector3(x0, LEDGE, zb), Vector3(x1, LEDGE, zb), Vector3(x1, LEDGE, za), Vector3(x0, LEDGE, za))
			b.use("ashlar", Color(0.42, 0.43, 0.38))
			if side < 0.0:
				b.quad(Vector3(x0, 0, -0.78), Vector3(x1, 0, -0.78), Vector3(x1, LEDGE, -0.78), Vector3(x0, LEDGE, -0.78))
			else:
				b.quad(Vector3(x1, 0, 0.78), Vector3(x0, 0, 0.78), Vector3(x0, LEDGE, 0.78), Vector3(x1, LEDGE, 0.78))
			b.use("ashlar", OLD.darkened(0.25))
			b.sweep(Vector3(x0, S - 0.06, side * W), Vector3(x1, S - 0.06, side * W), Vector3(0, 0, -side), [Vector2(0, 0), Vector2(0.05, 0.02), Vector2(0.05, 0.10), Vector2(0, 0.13)], false)
		b.use("rubble", Color(0.30, 0.30, 0.26))
		b.quad(Vector3(x0, 0.0, 0.78), Vector3(x1, 0.0, 0.78), Vector3(x1, 0.0, -0.78), Vector3(x0, 0.0, -0.78))
	b.xf = on
	var keep: String = b.mat
	b.mat = "water"
	b.tint(Color(0.62, 0.74, 0.60))
	for q in pieces:
		b.quad(Vector3(lerpf(s0, s1, float(q) / pieces), 0.055, 0.78), Vector3(lerpf(s0, s1, float(q + 1) / pieces), 0.055, 0.78), Vector3(lerpf(s0, s1, float(q + 1) / pieces), 0.055, -0.78), Vector3(lerpf(s0, s1, float(q) / pieces), 0.055, -0.78))
	b.mat = keep
	for side in [-1.0, 1.0]:
		b.use("ashlar", Color(0.42, 0.43, 0.38))                 # the ends of the ledges
		for x in [s0 + 0.06, s1 - 0.06]:
			b.box(Vector3(x, LEDGE * 0.5 + 0.002, side * 1.47), Vector3(0.16, LEDGE, 1.38), 0.0)
		b.solid(Vector3((s0 + s1) * 0.5, 1.7, side * (W + 0.25)), Vector3(ln, 3.4, 0.5))
		var w0 := Vector2(s0, l[1] + side * 0.78) if l[0] else Vector2(l[1] + side * 0.78, s0)
		var w1 := Vector2(s1, l[1] + side * W) if l[0] else Vector2(l[1] + side * W, s1)
		a.floor_at(w0.x, w0.y, w1.x, w1.y, LEDGE)
	# ribs, lamps, pipes that let water in, planks over the channel
	var r := RandomNumberGenerator.new()
	r.seed = hash(n) + i
	var many := int(ln / 12.0)
	for q in many:
		var x := s0 + (q + 0.5) * ln / many
		var wp: Vector3 = on * Vector3(x, 0, 0)
		_rib(wp, l[0], W, S, R)
	if not n.begins_with("to_"):
		var lamps := maxi(1, roundi(ln / 11.0))
		for q in lamps:
			_lamp_n += 1
			var side := 1.0 if _lamp_n % 2 else -1.0
			var x := s0 + (q + 0.5) * ln / lamps
			var lp: Vector3 = on * Vector3(x, 1.62, side * (W - 0.03))
			if Hatches.ALL.values().any(func(h): return (h[3] as Vector2).distance_to(Vector2(lp.x, lp.z)) < 1.8):
				continue                                       # (a ladder brings its own lamp)
			_oil(lp, (PI if side > 0.0 else 0.0) + (0.0 if l[0] else -PI * 0.5))
	b.xf = on
	for q in int(ln / 9.0):
		var x := s0 + (q + r.randf_range(0.2, 0.8)) * 9.0
		if x > s1 - 1.5:
			continue
		var side := 1.0 if r.randf() < 0.5 else -1.0
		match r.randi() % 5:
			0, 1:                                               # a pipe that lets water in
				b.use("iron", Color(0.34, 0.26, 0.22))
				b.lathe(Vector3(x, 0.72, side * (W + 0.02)), [Vector2(0.26, 0), Vector2(0.26, 0.16), Vector2(0.20, 0.16), Vector2(0.19, 0.0), Vector2(0, 0.0)], 14, Basis(Vector3(1, 0, 0), -side * PI * 0.5))
				var m: String = b.mat
				b.mat = "water"
				b.tint(Color(0.62, 0.74, 0.60))
				b.box(Vector3(x, LEDGE + 0.008, side * 1.45), Vector3(0.30, 0.012, 1.3), 0.0)
				b.mat = m
			2:                                                 # planks
				b.use("deck", Color(0.34, 0.29, 0.24))
				for s in 3:
					b.box(Vector3(x - 0.24 + s * 0.24, LEDGE + 0.03, 0), Vector3(0.21, 0.045, 2.1), 0.0, Basis(Vector3.UP, r.randf_range(-0.04, 0.04)))
				var c := on * Vector3(x, 0, 0)
				a.floor_at(c.x - (0.4 if l[0] else 0.9), c.z - (0.9 if l[0] else 0.4), c.x + (0.4 if l[0] else 0.9), c.z + (0.9 if l[0] else 0.4), LEDGE + 0.05)
			3:                                                 # what came down with the last rain
				b.use("gravel", Color(0.30, 0.27, 0.23))
				b.lathe(Vector3(x, LEDGE - 0.02, side * 1.75), [Vector2(0.55, 0), Vector2(0.34, 0.12), Vector2(0, 0.17)], 9)
				b.prop(["Crate_Wooden", "Barrel", "Bucket_Wooden_1"][r.randi() % 3], Vector3(x + 0.1, LEDGE + 0.05, side * 1.72), r.randf() * 6.0, 0.62)
				b.solid(Vector3(x + 0.1, 0.5, side * 1.78), Vector3(0.6, 0.9, 0.5))
			4:
				b.use("iron", Color(0.28, 0.24, 0.22))           # a grate in the wall
				for s in 5:
					b.box(Vector3(x - 0.24 + s * 0.12, 0.60, side * (W - 0.02)), Vector3(0.025, 0.55, 0.03), 0.0)
				b.box(Vector3(x, 0.60, side * (W - 0.012)), Vector3(0.66, 0.66, 0.012), 0.0)
	_home_()
	for e in [[cap0, s0, -1.0], [cap1, s1, 1.0]]:
		if not e[0] or n == "old_w" and e[2] < 0.0:                  # (there the water goes out: _outfall)
			continue
		var p: Vector3 = on * Vector3(e[1], 0, -W * e[2])
		var q: Vector3 = on * Vector3(e[1], 0, W * e[2])
		if not l[0]:
			var t := p
			p = on * Vector3(e[1], 0, -W * e[2])
			q = on * Vector3(e[1], 0, W * e[2])
			t = t
		_strip(Vector2(p.x, p.z), Vector2(q.x, q.z), 12, func(_d): return 0.0, func(d): return rise(d, W, S, R) + 0.12)
		_block(Vector2(p.x, p.z), Vector2(q.x, q.z))

# ---------------------------------------------------------------- the halls

func _chamber(n: String) -> void:
	var c: Array = CHAMBERS[n]
	var size: float = c[4]
	var half := size * 0.5
	b.group = "c_" + n
	_rects[b.group] = [Rect2(c[0], c[1], c[2] * size, c[3] * size), ""]
	for i in c[2]:
		for j in c[3]:
			_vault(c[0] + (i + 0.5) * size, c[1] + (j + 0.5) * size, half, c[5], c[6], "brick_brown", WALL.lightened(0.04))
	var x1: float = c[0] + c[2] * size
	var z1: float = c[1] + c[3] * size
	var sides: Array = []
	for i in c[2]:
		sides.append([Vector2(c[0] + i * size, c[1]), Vector2(c[0] + (i + 1) * size, c[1])])
		sides.append([Vector2(c[0] + (i + 1) * size, z1), Vector2(c[0] + i * size, z1)])
	for j in c[3]:
		sides.append([Vector2(x1, c[1] + j * size), Vector2(x1, c[1] + (j + 1) * size)])
		sides.append([Vector2(c[0], c[1] + (j + 1) * size), Vector2(c[0], c[1] + j * size)])
	for s in sides:
		var m: Vector2 = (s[0] + s[1]) * 0.5
		var open := false
		for l in LINES.values():
			for e in [l[2], l[3]]:
				if (Vector2(e, l[1]) if l[0] else Vector2(l[1], e)).distance_to(m) < 0.1:
					open = true
		_strip(s[0], s[1], 20, (func(d): return rise(d, W, S, R) if absf(d) < W else 0.0) if open else (func(_d): return 0.0), func(d): return rise(d, half, c[5], c[6]) + 0.12)
		var d: Vector2 = (s[1] - s[0]).normalized()
		if open:
			_block(s[0], m - d * (W + 0.45))
			_block(m + d * (W + 0.45), s[1])
			_rib(Vector3(m.x, 0, m.y), absf(d.y) > 0.5, W, S, R)
		else:
			_block(s[0], s[1], c[5] + 1.0)
	for i in c[2] + 1:                                       # pillars, and half ones along the walls
		for j in c[3] + 1:
			var p := Vector3(c[0] + i * size, 0, c[1] + j * size)
			var wall: bool = i == 0 or j == 0 or i == c[2] or j == c[3]
			b.use("ashlar", OLD.lightened(0.05))
			var thick := 0.30 if wall else 0.42
			b.lathe(p, [Vector2(thick + 0.14, 0), Vector2(thick + 0.14, 0.34), Vector2(thick, 0.44), Vector2(thick, c[5] - 0.40), Vector2(thick + 0.20, c[5] - 0.10), Vector2(thick + 0.20, c[5] + 0.05), Vector2(0, c[5] + 0.06)], 10)
			if not wall:
				b.solid(p + Vector3(0, 1.5, 0), Vector3(0.9, 3.0, 0.9))
	if n != "cistern":
		_floor(c[0], x1, c[1], z1, LEDGE, "flagstone", Color(0.60, 0.58, 0.53))
		a.floor_at(c[0], c[1], x1, z1, LEDGE)
	_home_()

func _cistern() -> void:
	b.group = "c_cistern"
	_floor(27.5, 52.5, 17.5, 42.5, 0.0, "rubble", Color(0.26, 0.28, 0.26))
	_water(27.5, 52.5, 17.5, 42.5, 0.075)
	# a walk of stone crosswise through it, and steps nowhere
	for q in [[27.5, 52.5, 28.9, 31.1], [38.9, 41.1, 17.5, 42.5]]:
		_floor(q[0], q[1], q[2], q[3], LEDGE + (0.0 if q[0] < 30.0 else 0.001), "flagstone", Color(0.66, 0.64, 0.58))
		a.floor_at(q[0], q[2], q[1], q[3], LEDGE)
		b.use("ashlar", Color(0.46, 0.46, 0.42))
		if q[0] < 30.0:
			for z in [28.9, 31.1]:
				b.box(Vector3(40.0, 0.07, z), Vector3(25.0, 0.19, 0.14), 0.0)
		else:
			for x in [38.9, 41.1]:
				b.box(Vector3(x, 0.07, 30.0), Vector3(0.14, 0.19, 25.0), 0.0)
	for q in [[37.5, 27.5, 0.4], [42.5, 32.5, 2.4], [32.5, 37.5, 1.2], [47.5, 22.5, 3.8]]:
		var d := Vector3(sin(q[2]), 0, cos(q[2])) * 0.44
		_oil(Vector3(q[0], 1.9, q[1]) + d, q[2], 1.3, 12.0)
	_beam(Vector3(50.0, 5.0, 20.0), 1.2)                     # somewhere up there is a grate
	b.use("gravel", Color(0.26, 0.24, 0.21))
	b.lathe(Vector3(50.0, 0.02, 20.0), [Vector2(1.5, 0), Vector2(0.9, 0.14), Vector2(0, 0.24)], 12)
	b.group = ""

## Daylight from above: a grate in the crown of the vault.
func _beam(p: Vector3, energy: float) -> void:
	b.use("iron", Color(0.20, 0.20, 0.20))
	for i in 5:
		b.box(p + Vector3(-0.3 + i * 0.15, 0.0, 0), Vector3(0.03, 0.03, 0.75), 0.0)
	k.lamps.append({"pos": p - Vector3(0, 0.5, 0), "color": Color(0.74, 0.84, 0.95), "energy": energy, "range": 6.5, "kind": "day", "fog": 3.0})

## The west end: the water runs out into the canal through iron bars, and the day comes in.
func _outfall() -> void:
	b.group = "old_w0"
	b.use("iron", Color(0.26, 0.24, 0.23))
	for i in 15:
		var z := 30.0 - 1.96 + i * 0.28
		b.tube([Vector3(-47.9, 0, z), Vector3(-47.9, rise(z - 30.0, W, S, R), z)], 0.022, 0.022, 6)
	for y in [0.5, 1.5, 2.5]:
		b.box(Vector3(-47.9, y, 30.0), Vector3(0.05, 0.06, W * 2.0 if y < 1.6 else 3.3), 0.0)
	b.use("porcelain", Color(0.66, 0.74, 0.78))
	b.quad(Vector3(-49.6, -0.4, 33.0), Vector3(-49.6, -0.4, 27.0), Vector3(-49.6, 4.0, 27.0), Vector3(-49.6, 4.0, 33.0))
	_block(Vector2(-48.0, 32.1), Vector2(-48.0, 27.9))
	for z in [28.6, 31.4]:
		k.lamps.append({"pos": Vector3(-47.0, 1.7, z), "color": Color(0.78, 0.86, 0.95), "energy": 1.5, "range": 8.0, "kind": "day", "fog": 2.0})
	b.group = ""

func _ladder(h: String) -> void:
	var q: Array = Hatches.ALL[h]
	var p := Vector3(q[3].x, 0, q[3].y)
	b.group = "l_" + h
	_rects[b.group] = [Rect2(q[3] - Vector2(1, 1), Vector2(2, 2)), ""]
	b.xf = Transform3D(Basis(Vector3.UP, q[4]), p)             # +z = the wall
	b.use("iron", Color(0.44, 0.30, 0.24))
	for i in 10:
		b.tube([Vector3(-0.20, 0.42 + i * 0.29, 0.62), Vector3(-0.20, 0.42 + i * 0.29, 0.46), Vector3(0.20, 0.42 + i * 0.29, 0.46), Vector3(0.20, 0.42 + i * 0.29, 0.62)], 0.014, 0.014, 5)
	for s in [-1.0, 1.0]:
		b.tube([Vector3(s * 0.20, 0.16, 0.46), Vector3(s * 0.20, 3.25, 0.46)], 0.016, 0.016, 5)
	b.use("brick_red", Color(0.56, 0.46, 0.42))                  # the shaft over it
	b.lathe(Vector3(0, 2.62, 0.20), [Vector2(0.62, 0.10), Vector2(0.50, 0.0), Vector2(0.48, 0.9)], 14)
	b.use("porcelain", Color(0.70, 0.78, 0.82))
	b.lathe(Vector3(0, 2.80, 0.20), [Vector2(0.47, 0.0), Vector2(0, -0.001)], 14, Basis(Vector3(1, 0, 0), PI))
	_home_()
	var into := Vector3(sin(q[4]), 0, cos(q[4]))
	k.lamps.append({"pos": p + into * 0.1 + Vector3(0, 2.3, 0), "color": Color(0.74, 0.84, 0.95), "energy": 1.3, "range": 5.5, "kind": "day", "fog": 3.0})
	_oil(p + into * 0.56 + Vector3(into.z, 0, -into.x) * 0.72 + Vector3(0, 1.55, 0), q[4] + PI, 1.0, 7.5)
	a.spawn("hatch_" + h, p.x, p.z, _down_the_line(Vector2(p.x, p.z), q[4] + PI))
	b.group = ""

func _bedroll(x: float, z: float, yaw: float, c: Color) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, LEDGE, z))
	b.use("sack", Color(0.52, 0.46, 0.36))
	b.box(Vector3(0, 0.06, 0), Vector3(0.78, 0.12, 1.85), 0.05)
	b.use("cloth", c)
	b.box(Vector3(0.02, 0.13, 0.22), Vector3(0.82, 0.07, 1.25), 0.03)
	b.use("sack", Color(0.62, 0.57, 0.46))
	b.box(Vector3(0, 0.17, -0.72), Vector3(0.50, 0.11, 0.28), 0.05)
	_home_()

func _brazier(p: Vector3, energy: float = 1.7) -> void:
	b.use("iron", Color(0.24, 0.21, 0.20))
	b.lathe(p, [Vector2(0.20, 0), Vector2(0.10, 0.10), Vector2(0.10, 0.34), Vector2(0.36, 0.44), Vector2(0.42, 0.70), Vector2(0.38, 0.70), Vector2(0.32, 0.50), Vector2(0, 0.48)], 14)
	b.solid(p + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8))
	k.fire(p + Vector3(0, 0.46, 0), energy)

## Where the toshers live, who look for what the city has lost.
func _camp() -> void:
	b.group = "c_camp"
	_brazier(Vector3(-17.5, LEDGE, 106.5) + Vector3(0, 0, -2.3), 1.9)
	for q in [[-11.0, 110.3, 0.2, Color(0.34, 0.20, 0.18)], [-12.3, 110.4, -0.1, Color(0.22, 0.28, 0.34)], [-23.8, 110.2, 0.0, Color(0.30, 0.32, 0.22)], [-11.2, 102.9, PI, Color(0.40, 0.34, 0.22)]]:
		_bedroll(q[0], q[1], q[2], q[3])
	_table(-21.0, 109.6, 1.3, 0.8, 0.75, Color(0.34, 0.25, 0.18))
	k.oil_lamp(Vector3(-21.3, 0.75, 109.5), 0.9, 6.0)
	b.prop("Mug", Vector3(-20.7, 0.75, 109.7), 0.4, 0.8)
	b.prop("Table_Plate", Vector3(-21.0, 0.755, 109.4), 0.0, 0.8)
	for q in [[-16.0, 110.7, "Crate_Wooden"], [-15.2, 110.6, "Barrel"], [-15.6, 102.3, "Crate_Wooden"], [-24.2, 107.4, "Barrel"]]:
		b.prop(q[2], Vector3(q[0], LEDGE, q[1]), q[0], 0.9)
		b.solid(Vector3(q[0], 0.6, q[1]), Vector3(0.75, 1.0, 0.75))
	b.use("sack", Color(0.72, 0.64, 0.48))                       # a line with what they wash
	b.tube([Vector3(-15.0, 2.3, 101.9), Vector3(-15.0, 2.15, 104.0), Vector3(-15.0, 2.3, 106.5)], 0.006, 0.006, 4)
	for i in 4:
		b.use("cloth", [Color(0.50, 0.46, 0.38), Color(0.28, 0.24, 0.24), Color(0.44, 0.22, 0.18), Color(0.56, 0.52, 0.44)][i])
		b.box(Vector3(-15.0, 1.86, 102.7 + i * 0.9), Vector3(0.02, 0.60, 0.46), 0.008)
	for i in 3:                                                # boxes to sit on
		var t: float = [0.9, 2.5, 4.4][i]
		var p := Vector3(-17.5 + cos(t) * 1.5, LEDGE, 104.2 + sin(t) * 1.5)
		b.use("deck", Color(0.34, 0.27, 0.21))
		b.box(p + Vector3(0, 0.21, 0), Vector3(0.52, 0.42, 0.42), 0.02, Basis(Vector3.UP, -t))
		b.solid(p + Vector3(0, 0.2, 0), Vector3(0.5, 0.5, 0.5))
		a.spot("sw_fire%d" % i, p.x, p.z, atan2(-cos(t), -sin(t)), 0.0)
	_oil(Vector3(-20.0, 1.5, 106.5) + Vector3(0.46, 0, 0), PI * 0.5, 0.9, 7.0)
	b.group = ""

func _rat_catcher() -> void:
	b.group = "c_rats"
	_table(5.5, 96.9, 1.2, 0.7, 0.75, Color(0.30, 0.22, 0.16))
	k.oil_lamp(Vector3(5.2, 0.75, 96.9), 1.0, 7.0)
	for i in 6:                                                # his cages
		var p := Vector3(2.1, LEDGE + (i % 3) * 0.42, 95.0 + (i / 3) * 0.9)
		b.use("deck", Color(0.32, 0.24, 0.18))
		b.box(p + Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.8), 0.0)
		b.box(p + Vector3(0, 0.38, 0), Vector3(0.5, 0.04, 0.8), 0.0)
		b.use("iron", Color(0.36, 0.34, 0.32))
		for j in 7:
			b.box(p + Vector3(0.24, 0.20, -0.36 + j * 0.12), Vector3(0.012, 0.34, 0.012), 0.0)
	b.solid(Vector3(2.1, 0.8, 95.4), Vector3(0.6, 1.6, 1.8))
	_bedroll(3.2, 97.2, PI * 0.5, Color(0.26, 0.30, 0.22))
	k.sign_text("RATS 1D A TAIL", Vector3(4.0, 2.05, 97.96), 0.20, Color(0.80, 0.74, 0.60), PI)
	a.spot("sw_ratman", 4.9, 95.6, -2.4)
	b.group = ""

## The dry room under the cathedral: nobody knows of it any more.
func _den() -> void:
	b.group = "c_den"
	_iron_bed(-7.6, -56.6, 0.0, Color(0.30, 0.10, 0.12))
	b.use("varnish", Color(0.20, 0.12, 0.08))
	b.box(Vector3(-4.3, 0.55, -57.3), Vector3(1.1, 0.78, 0.55), 0.03)
	b.solid(Vector3(-4.3, 0.55, -57.3), Vector3(1.1, 0.8, 0.6))
	k.candles(Vector3(-4.5, 0.94, -57.3), 0.9)
	k.rug(-5.6, -55.4, 1.6, 2.2, LEDGE + 0.01, "rug_red")
	b.use("cloth", Color(0.28, 0.08, 0.09))                      # a curtain before the way in
	b.box(Vector3(-7.4, 1.5, -53.3), Vector3(0.9, 2.6, 0.06), 0.03)
	a.spot("den_bed", -6.5, -56.2, -PI * 0.5)
	a.spawn("bedside", -6.3, -55.7, PI * 0.5)
	b.group = ""

func _beggars() -> void:
	b.group = "c_beggars"
	_brazier(Vector3(75.0, LEDGE, 21.3), 1.4)
	for q in [[78.6, 21.3, 0.1, Color(0.30, 0.24, 0.20)], [77.5, 21.2, -0.1, Color(0.24, 0.26, 0.24)], [70.4, 21.2, 0.0, Color(0.36, 0.30, 0.20)]]:
		_bedroll(q[0], q[1], q[2], q[3])
	for i in 2:
		var p := Vector3(73.6 + i * 2.9, LEDGE, 21.9)
		b.use("deck", Color(0.34, 0.27, 0.21))
		b.box(p + Vector3(0, 0.21, 0), Vector3(0.50, 0.42, 0.42), 0.02)
		b.solid(p + Vector3(0, 0.2, 0), Vector3(0.5, 0.5, 0.5))
		a.spot("sw_beg%d" % i, p.x, p.z, PI * (0.62 if i == 0 else -0.62))
	a.spot("sw_beg2", 78.4, 23.9, PI)
	b.group = ""

## What comes in by night from the harbor and pays nobody anything.
func _store() -> void:
	b.group = "c_store"
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for q in [[135.6, 79.8], [136.6, 78.4], [134.2, 80.1], [136.7, 75.8], [128.4, 80.0], [129.8, 80.2], [136.6, 73.0]]:
		for i in 1 + r.randi() % 2:
			b.prop("Crate_Wooden", Vector3(q[0], LEDGE + i * 0.80, q[1]), r.randf_range(-0.3, 0.3), 1.0)
		b.solid(Vector3(q[0], 0.8, q[1]), Vector3(0.95, 1.6, 0.95))
	for q in [[128.3, 76.2], [128.4, 77.2], [128.2, 78.2]]:
		b.prop("Barrel", Vector3(q[0], LEDGE, q[1]), q[1], 1.05)
		b.solid(Vector3(q[0], 0.6, q[1]), Vector3(0.75, 1.1, 0.75))
	_table(133.2, 73.4, 1.4, 0.8, 0.75, Color(0.34, 0.25, 0.18))
	k.oil_lamp(Vector3(133.5, 0.75, 73.3), 1.1, 8.0)
	b.prop("Mug", Vector3(132.9, 0.75, 73.6), 0.4, 0.8)
	_oil(Vector3(137.44, 1.6, 78.5) - Vector3(0.0, 0, 1.6), -PI * 0.5, 1.0, 8.0)
	a.spot("sw_smug0", 132.2, 74.6, 2.6)
	a.spot("sw_smug1", 129.9, 77.6, -1.9)
	b.group = ""

## Under the cemetery the walls are older than the bricks: long niches, and who was laid in them.
func _bones() -> void:
	b.group = "graves0"
	for i in 9:
		for side in [-1.0, 1.0]:
			var x := 64.5 + i * 2.5
			if absf(x - 60.0) < 1.5:
				continue
			b.xf = Transform3D(Basis(Vector3.UP, 0.0 if side < 0.0 else PI), Vector3(x, 0, -88.0 + side * W))
			b.use("ashlar", OLD.darkened(0.1))
			b.box(Vector3(0, 0.62, 0.10), Vector3(1.9, 0.10, 0.30), 0.02)
			b.box(Vector3(0, 1.26, 0.10), Vector3(1.9, 0.10, 0.30), 0.02)
			b.use("iron", Color(0.02, 0.02, 0.02))
			b.quad(Vector3(-0.9, 0.67, 0.012), Vector3(0.9, 0.67, 0.012), Vector3(0.9, 1.21, 0.012), Vector3(-0.9, 1.21, 0.012))
			b.use("porcelain", Color(0.58, 0.52, 0.40))
			for j in 4 + i % 3:
				var q := Vector3(-0.68 + j * 0.27, 0.67, 0.13)
				b.lathe(q, [Vector2(0.034, 0), Vector2(0.050, 0.03), Vector2(0.074, 0.08), Vector2(0.078, 0.12), Vector2(0.058, 0.165), Vector2(0.030, 0.184), Vector2(0, 0.188)], 11)
				b.tint(Color(0.05, 0.04, 0.03))
				for e in [-1.0, 1.0]:
					b.box(q + Vector3(e * 0.028, 0.095, 0.070), Vector3(0.026, 0.028, 0.02), 0.0)
				b.tint(Color(0.58, 0.52, 0.40))
	_home_()
	b.group = ""

func _spots() -> void:
	for q in [["sw_outfall", -45.6, 28.7, -PI * 0.5], ["sw_ledge_w", -31.5, 64.0, PI * 0.5], ["sw_ledge_c", 38.6, 60.0, PI * 0.5], ["sw_bones", 74.0, -87.0, PI], ["sw_arch", 103.0, 40.0, PI * 0.5], ["sw_sea", 118.0, 67.5, PI], ["sw_cistern", 41.0, 36.0, 0.6], ["sw_nook", -28.5, 8.0, -PI * 0.5],
			["sw_hole_camp", -24.2, 110.8, 0.8], ["sw_hole_rats", 2.0, 93.6, 0.8], ["sw_hole_beg", 70.2, 24.3, 1.6], ["sw_hole_store", 131.9, 80.3, 3.1]]:
		a.spot(q[0], q[1], q[2], q[3])

## Who has climbed down looks along the canal, the way it goes on longest (straight across there is nothing but a wall, 4 m away).
static func _down_the_line(p: Vector2, else_yaw: float) -> float:
	for n in LINES:
		var l: Array = LINES[n]
		var on := p if l[0] else Vector2(p.y, p.x)                # (x = along the line, y = across it)
		if absf(on.y - float(l[1])) < 2.4 and on.x > float(l[2]) and on.x < float(l[3]):
			var up: bool = float(l[3]) - on.x > on.x - float(l[2])
			return (PI * 0.5 if up else -PI * 0.5) if l[0] else (0.0 if up else PI)
	return else_yaw

extends RefCounted

## Rust Pilot: the Rustbloom, the last plant on Earth. It eats rust and leaves clean soil. Meshes only: one flower, a patch of
## them (on wrecked cars, at walls, at the lights you walk to) and the old tree of the last chapter.
## Kind 10 of the CITY shader = a living leaf (no dust, moves in the wind: the alpha of its colour says how much), 11 = soil.

const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")
const PINK := Color("ff5fa8")
const PALE := Color("ffa6cd")
const DEEP := Color("b01260")
const LEAF := Color("3f9a3c")
const YOUNG := Color("8fd052")
const HEART := Color("ffc23c")

## A leaf or a petal: starts at a, grows along d, bends towards `bend`; wide in the middle, a tip at the end.
static func blade(m: Look.Maker, a: Vector3, d: Vector3, bend: Vector3, long: float, wide: float, c0: Color, c1: Color, sway0: float, sway1: float, steps: int = 3) -> void:
	var side := d.cross(bend).normalized()
	if side == Vector3.ZERO:
		side = d.cross(Vector3.RIGHT).normalized()
	for face: float in [1.0, -1.0]:
		var first := m.v.size()
		for i in steps + 1:
			var k := float(i) / steps
			var p := a + d * long * k + bend * long * k * k
			var along := (d + bend * 2.0 * k).normalized()
			var up := side.cross(along).normalized() * face
			var w := wide * 0.5 * (0.35 + 1.5 * k if k < 0.45 else 1.02 * sqrt(maxf(0.0, 1.0 - pow((k - 0.45) / 0.55, 2.2))))
			var c := Color(c0.lerp(c1, k), lerpf(sway0, sway1, k))
			for s: float in [-1.0, 1.0]:
				m.v.append(m.at * (p + side * w * s))
				m.n.append((m.at.basis * (up + side * s * 0.35)).normalized())
				m.c.append(c)
				m.uv.append(Vector2(s, k))
				m.uv2.append(Vector2(10.0, m.no))
		for i in steps:
			var q := first + i * 2
			m.idx.append_array(PackedInt32Array([q, q + 1, q + 3, q, q + 3, q + 2] if face > 0.0 else [q, q + 3, q + 1, q, q + 2, q + 3]))

## The open cup of a flower at o, looking along `up`; r = how wide.
static func head(m: Look.Maker, o: Vector3, up: Vector3, r: float, rng: RandomNumberGenerator, sway: float, fine: bool = true) -> void:
	var a := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	var b := up.cross(a)
	var turn := rng.randf() * TAU
	for ring in 2 if fine else 1:
		var n: int = [6, 5][ring] if fine else 6
		for i in n:
			var t := turn + TAU * (i + 0.5 * ring + rng.randf_range(-0.12, 0.12)) / n
			var out := a * cos(t) + b * sin(t)
			var open := 0.62 if ring == 0 else 1.7
			blade(m, o, (out + up * open).normalized(), (out * (0.55 if ring == 0 else 0.15) - up * (0.40 if ring == 0 else 0.0)) * 0.8, r * (0.78 if ring == 0 else 0.60), r * (0.66 if ring == 0 else 0.5),
				DEEP if ring == 0 else PINK, PALE.lerp(PINK, rng.randf_range(0.15, 0.6)), sway, sway, 3 if fine else 2)
	var was := m.at
	m.at = m.at * Transform3D(Basis(Quaternion(Vector3.UP, up)), o)
	m.paint(HEART, 2.0, sway).tube(Vector3(0, r * 0.13, 0), r * 0.13, r * 0.17, r * 0.28, 1, 6)
	m.at = was

static func flower(m: Look.Maker, o: Vector3, h: float, rng: RandomNumberGenerator, fine: bool = true) -> void:
	var t := rng.randf() * TAU
	var lean := Vector3(cos(t), 0, sin(t)) * rng.randf_range(0.05, 0.32)
	var top := o + (Vector3.UP + lean * 1.2) * h
	for s in 2:                                        # the stem: two crossed strips
		blade(m, o, (Vector3.UP + lean * 0.4).normalized(), (lean * 0.8 if s == 0 else lean.cross(Vector3.UP) * 0.05 + lean * 0.8), h * 1.02, h * 0.075, LEAF.darkened(0.35), LEAF, 0.0, h * 0.6, 3)
	for i in 3 if fine else 2:
		var q := t + TAU * i / 3.0 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(q), 0, sin(q))
		blade(m, o + Vector3.UP * h * 0.06, (out + Vector3.UP * 1.0).normalized(), out * 0.35 - Vector3.UP * 0.65, h * rng.randf_range(0.45, 0.7), h * 0.20, LEAF.darkened(0.25), YOUNG, 0.0, h * 0.3)
	head(m, top, (Vector3.UP + lean * 1.8).normalized(), h * rng.randf_range(0.36, 0.48), rng, h * 0.6, fine)

static func tuft(m: Look.Maker, o: Vector3, h: float, rng: RandomNumberGenerator, n: int = 5) -> void:
	for i in n:
		var q := rng.randf() * TAU
		var out := Vector3(cos(q), 0, sin(q))
		blade(m, o + out * h * 0.12, (out * rng.randf_range(0.15, 0.6) + Vector3.UP).normalized(), out * 0.4 - Vector3.UP * 0.25, h * rng.randf_range(0.6, 1.1), h * 0.13, LEAF.darkened(0.35), YOUNG if rng.randf() < 0.5 else LEAF, 0.0, h * 0.5, 2)

## Clean soil, green in the middle, running out into the dirt.
static func soil(m: Look.Maker, o: Vector3, r: float, rng: RandomNumberGenerator, dirt: Color) -> void:
	var n := 14
	var first := m.v.size()
	var mid := Color("2e4a1e")
	for ring in 3:
		for i in n:
			var a := TAU * i / n
			var k: float = [0.0, 0.62, 1.0][ring] * r * (1.0 if ring < 2 else rng.randf_range(0.82, 1.18))
			m.v.append(o + Vector3(cos(a) * k, [0.13, 0.09, 0.015][ring], sin(a) * k))
			m.n.append(Vector3.UP)
			m.c.append(Color([mid, Color("2c2412"), dirt.lerp(Color("1e150c"), 0.62)][ring], 0.0))
			m.uv.append(Vector2(cos(a), sin(a)) * k)
			m.uv2.append(Vector2(11.0, 0.0))
	for ring in 2:
		for i in n:
			var a := first + ring * n + i
			var b := first + ring * n + (i + 1) % n
			m.idx.append_array(PackedInt32Array([a, a + n, b + n, a, b + n, b]))

## A patch: r metres wide, `many` flowers up to h high.
static func patch(m: Look.Maker, o: Vector3, r: float, many: int, h: float, rng: RandomNumberGenerator, dirt: Color, fine: bool = true) -> void:
	soil(m, o, r * 1.15, rng, dirt)
	for i in many:
		var a := i * 2.39996 + rng.randf_range(-0.3, 0.3)
		var d := r * 0.86 * sqrt((i + 0.35) / many)
		flower(m, o + Vector3(cos(a) * d, 0.05, sin(a) * d), h * rng.randf_range(0.5, 1.0) * (1.0 - 0.35 * d / r), rng, fine)
	for i in many * (2 if fine else 1):
		var a := rng.randf() * TAU
		var d := r * sqrt(rng.randf())
		tuft(m, o + Vector3(cos(a) * d, 0.04, sin(a) * d), h * rng.randf_range(0.22, 0.45), rng, 5 if fine else 3)

## Where it has taken root on this field: wrecked cars first (it eats them), then the feet of walls. how = 0..1.
static func places(map: Map, how: float) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = map.boxes.size() * 91 + map.zone
	for i in int(round(clampf(how, 0.0, 1.0) * mini(22, map.cars.size()))):
		var c: Dictionary = map.cars[i]
		out.append(Vector3(c.p.x, 0, c.p.z) + Vector3(cos(c.yaw), 0, -sin(c.yaw)) * (1.7 if i % 2 == 0 else -1.7))
	for i in int(how * 26.0) if not map.boxes.is_empty() else 0:
		var b: Dictionary = map.boxes[rng.randi() % map.boxes.size()]
		if b.a.y > 0.5:
			continue
		var s := rng.randi() % 4
		var u := rng.randf_range(0.2, 0.8)
		var p := Vector3(lerpf(b.a.x, b.b.x, u), 0, b.a.z - 0.9 if s == 0 else b.b.z + 0.9) if s < 2 else Vector3(b.a.x - 0.9 if s == 2 else b.b.x + 0.9, 0, lerpf(b.a.z, b.b.z, u))
		if map.floor_at(p.x, p.z, 50.0) < 0.1:
			out.append(p)
	return out

## Number One: an old tree, all in flower.
static func tree(m: Look.Maker, o: Vector3, h: float, rng: RandomNumberGenerator, many: int = 260) -> void:
	var bark := Color("4a3428")
	var ends := []
	var grow := func(self_: Callable, a: Vector3, d: Vector3, long: float, r: float, deep: int) -> void:
		var b := a + d * long
		m.at = Transform3D(Basis(Quaternion(Vector3.UP, d)), (a + b) * 0.5)
		m.paint(bark, 0.0, 0.0).tube(Vector3.ZERO, r, r * 0.68, long * 1.06, 1, 9 if deep > 2 else 6, false)
		m.at = Transform3D.IDENTITY
		if deep == 0:
			ends.append(b)
			return
		var n := 3 if deep > 1 else 2
		var turn := rng.randf() * TAU
		for i in n:
			var t := turn + TAU * i / n + rng.randf_range(-0.3, 0.3)
			var side := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.BACK).normalized()
			var out := (side * cos(t) + d.cross(side) * sin(t))
			self_.call(self_, b, (d + out * rng.randf_range(0.55, 0.95) + Vector3.UP * 0.10).normalized(), long * rng.randf_range(0.62, 0.80), r * 0.62, deep - 1)
	grow.call(grow, o, Vector3(0.06, 1, 0.03).normalized(), h * 0.30, h * 0.055, 4)
	for i in many:
		var e: Vector3 = ends[i % ends.size()]
		var off := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * h * 0.045
		head(m, e + off, (off.normalized() + (e - o - Vector3(0, h * 0.5, 0)).normalized() + Vector3.UP * 0.2).normalized(), h * rng.randf_range(0.045, 0.075), rng, 0.4, i % 3 == 0)
		if i % 2 == 0:
			tuft(m, e - off, h * 0.05, rng, 3)

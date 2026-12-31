extends RefCounted

## TechWars: dresses the plain boxes of the map (techwars_map.gd) as ruined towers, containers, tanks, chimneys, ice and
## machine blocks, and makes the wrecked cars, the rubble at the rim and the dead city behind it. Meshes only, no rules.

const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")

static func _wall(l: Dictionary, s: int) -> Color:
	return Color(l.wall[s % l.wall.size()])

## One box of the map. more = small things on it (off on weak chips).
static func dress(m: Look.Maker, b: Dictionary, l: Dictionary, more: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = b.s
	m.no = float(b.s % 97)
	var o: Vector3 = (b.a + b.b) * 0.5
	var s: Vector3 = b.b - b.a
	var c := _wall(l, b.s)
	match str(b.k):
		"tower":
			_tower(m, o, s, c, rng, more)
		"low":
			_low(m, o, s, c, rng, l, more)
		"wall":
			_ruin(m, o, s, c, rng)
		"crate":
			_crate(m, o, s, rng, l)
		"tank":
			_tank(m, o, s, c, rng)
		"stack":
			_stack(m, o, s, c, l)
		"rock":
			_iceberg(m, Vector3(o.x, 0, o.z), s, rng, more)
		"block":
			_block(m, o, s, c, rng, l, more)
		"pylon":
			_pylon(m, o, s, c)
		"bridge":
			_bridge(m, b, c, l, more)
		"road":
			_road(m, o, s, c, rng, more)
		"pillar":
			m.paint(c.lightened(0.04), 3.0).plate(Vector3(o.x, s.y * 0.5, o.z), Vector3(s.x, s.y, s.z), 0.18)
			m.plate(Vector3(o.x, s.y - 0.5, o.z), Vector3(2.4, 1.0, 7.4), 0.2, Vector2(1.1, 1.05))
			m.paint(Color("d99a12"), 1.0).box(Vector3(o.x, 1.5, o.z), Vector3(s.x + 0.06, 0.5, s.z + 0.06))
		"rubble":
			_rubble(m, b, c, l, rng, more)
		"log":
			pass                                           # the lamp or tree itself lies there
		"beam":
			m.paint(Color("8a5a1e"), 1.0).box(o, s)
			m.paint(Color("8a5a1e"), 1.0)
			for i in 9:
				var x := o.x - s.x * 0.5 + s.x * (i + 0.5) / 9.0
				m.box(Vector3(x, o.y + 2.6, o.z), Vector3(0.3, 2.6, 0.3))
			m.box(Vector3(o.x, o.y + 3.9, o.z), Vector3(s.x, 0.4, 0.8))
			m.paint(Color("2c2a28"), 1.0).box(Vector3(o.x + s.x * 0.3, o.y - 6.0, o.z), Vector3(0.12, 9.0, 0.12))
	if b.a.y < 0.5 and not (b.k in ["pylon", "rock", "crate", "bridge", "road", "rubble", "log"]):
		_skirt(m, o, s, c, rng, 10 if more else 5)

static func _bridge(m: Look.Maker, b: Dictionary, c: Color, l: Dictionary, more: bool) -> void:
	var o: Vector3 = (b.a + b.b) * 0.5
	var s: Vector3 = b.b - b.a
	m.paint(c.lightened(0.05), 3.0).box(Vector3(o.x, b.b.y - 0.35, o.z), Vector3(s.x, 0.7, s.z))
	m.paint(Color(l.road), 3.0).box(Vector3(o.x, b.b.y + 0.02, o.z), Vector3(s.x - 1.6, 0.06, s.z))
	for e in [-1, 1]:
		m.paint(c.darkened(0.1), 3.0).box(Vector3(o.x + e * (s.x * 0.5 - 0.35), b.b.y + 0.12, o.z), Vector3(0.7, 0.3, s.z))
		m.paint(Color("6a4a34"), 1.0)                        # trusses
		var n := 5
		for i in n + 1:
			var z: float = b.a.z + s.z * i / n
			m.box(Vector3(o.x + e * (s.x * 0.5 - 0.35), b.b.y + 0.95, z), Vector3(0.18, 1.7, 0.18), 0b110011)
			if i < n and more:
				m.at = Transform3D(Basis(Vector3.RIGHT, 0.72 if i % 2 == 0 else -0.72), Vector3(o.x + e * (s.x * 0.5 - 0.35), b.b.y + 0.95, z + s.z / n * 0.5))
				m.box(Vector3.ZERO, Vector3(0.10, 0.12, s.z / n * 1.25))
				m.at = Transform3D.IDENTITY
		m.box(Vector3(o.x + e * (s.x * 0.5 - 0.35), b.b.y + 1.8, o.z), Vector3(0.24, 0.24, s.z))
		m.paint(c.darkened(0.2), 3.0).box(Vector3(o.x + e * s.x * 0.28, -2.0, o.z), Vector3(1.1, 2.6, 1.6))
		m.paint(Color("d99a12"), 1.0).box(Vector3(o.x + e * (s.x * 0.5 - 0.35), b.b.y + 0.9, b.a.z), Vector3(0.36, 1.8, 0.30))
		m.box(Vector3(o.x + e * (s.x * 0.5 - 0.35), b.b.y + 0.9, b.b.z), Vector3(0.36, 1.8, 0.30))

## A piece of the high road.
static func _road(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, more: bool) -> void:
	m.paint(c.lightened(0.06), 3.0).box(o, s)
	m.paint(c.darkened(0.12), 3.0)
	for e in [-1, 1]:
		m.box(o + Vector3(0, -0.75, e * s.z * 0.30), Vector3(s.x, 0.7, 0.8), 0b110100)
		var n := 6
		for i in n:                                        # the parapet, with holes
			if rng.randf() < 0.2:
				continue
			m.box(o + Vector3((i + 0.5) / n * s.x - s.x * 0.5, s.y * 0.5 + 0.5, e * (s.z * 0.5 - 0.15)), Vector3(s.x / n - 0.12, 1.0, 0.3))
	if more:
		m.paint(Color("4a2c1c"), 1.0)                        # iron out of its broken ends
		for i in 8:
			var e := -1.0 if i < 4 else 1.0
			m.at = Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(-0.4, 0.4), rng.randf_range(-0.6, 0.2) * e)), o + Vector3(e * s.x * 0.5, 0.0, (i % 4 - 1.5) * 1.8))
			m.box(Vector3(e * 0.5, 0, 0), Vector3(1.4, 0.07, 0.07))
		m.at = Transform3D.IDENTITY
		if rng.randf() < 0.6:                                # a sign that hangs from it
			m.paint(Color("2c5a48"), 1.0).box(o + Vector3(rng.randf_range(-3, 3), -0.4, s.z * 0.5 + 0.25), Vector3(5.4, 1.7, 0.12))
			m.paint(Color("d8d4c4"), 1.0).box(o + Vector3(0, -0.2, s.z * 0.5 + 0.33), Vector3(2.4, 0.22, 0.03))

## What is left of a house: slabs, lumps, bent iron.
static func _rubble(m: Look.Maker, b: Dictionary, c: Color, l: Dictionary, rng: RandomNumberGenerator, more: bool) -> void:
	var s: Vector3 = b.b - b.a
	var ice: bool = Color(l.dirt[1]).v > 0.8 and not l.neon
	var n := clampi(int(s.x * s.z / (6.0 if more else 10.0)), 5, 34 if more else 18)
	m.paint(c.lerp(Color(l.dirt[1]), 0.35), 3.0)
	m.rock(Vector3(b.a.x + s.x * 0.5, 0.0, b.a.z + s.z * 0.5), Vector3(s.x * 1.02, s.y * 1.9, s.z * 1.02), rng, 0.16, 9, 4)
	for i in n:
		var p := Vector3(rng.randf_range(b.a.x + 0.4, b.b.x - 0.4), 0, rng.randf_range(b.a.z + 0.4, b.b.z - 0.4))
		var u := Vector2((p.x - b.a.x) / s.x * 2.0 - 1.0, (p.z - b.a.z) / s.z * 2.0 - 1.0)
		p.y = b.b.y * (0.75 - 0.55 * maxf(absf(u.x), absf(u.y))) + rng.randf_range(-0.2, 0.3)
		var k := rng.randf_range(0.8, 2.6)
		m.no = float(rng.randi() % 97)
		m.at = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7))), p)
		m.paint(c.darkened(rng.randf_range(0.0, 0.3)), 6.0 if ice and i % 3 == 0 else (3.0 if i % 4 else 8.0))
		m.box(Vector3.ZERO, Vector3(k * 1.3, rng.randf_range(0.25, 0.6), k))
		if more and i % 4 == 0:
			m.paint(Color("4a2c1c"), 1.0).box(Vector3(k * 0.7, 0.3, 0), Vector3(1.5, 0.07, 0.07))
	m.at = Transform3D.IDENTITY

## The walls of the canal, its rail and its ladders.
static func canal(m: Look.Maker, map: Map, zone: int, l: Dictionary, more: bool) -> void:
	if absf(map.canal) > Map.HALF:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = map.boxes.size() + 9
	var c := Color(l.wall[1])
	for e in [-1, 1]:
		var z: float = map.canal + e * (Map.BANK + 0.5)
		for i in 20:
			var x := -109.0 + i * 11.4
			m.no = float(i * 3 + e)
			m.paint(c.darkened(rng.randf_range(0.0, 0.14)), 8.0 if zone < 2 else 3.0).box(Vector3(x + 5.7, -1.6, z), Vector3(11.4, 3.2, 1.0))
			m.paint(c.lightened(0.08), 3.0).box(Vector3(x + 5.7, 0.10, z), Vector3(11.3, 0.36, 1.3))
			var on := false
			for b in map.boxes:
				on = on or b.k == "bridge" and x + 11.4 > b.a.x - 0.5 and x < b.b.x + 0.5
			if on or rng.randf() < 0.3:
				continue
			m.paint(Color("5a4636"), 1.0)
			for k in 5:
				m.box(Vector3(x + 1.0 + k * 2.4, 0.75, z), Vector3(0.10, 1.1, 0.10), 0b110011)
			m.box(Vector3(x + 5.8, 1.25, z), Vector3(9.8, 0.09, 0.09))
			if more:
				m.box(Vector3(x + 5.8, 0.80, z), Vector3(9.8, 0.06, 0.06))
	for e in [-1, 1]:                                      # where it leaves the field
		m.paint(c, 3.0).box(Vector3(e * 114.0, -0.6, map.canal), Vector3(4.0, 5.2, Map.BANK * 2.0 + 2.0))
		m.paint(Color("0a0a0a"), 9.0).box(Vector3(e * 111.9, -1.2, map.canal), Vector3(0.2, 2.8, 7.0))

## One lamp, tree or mast at the origin, h metres high (the world draws them all in one go).
static func post(k: String, zone: int, l: Dictionary, more: bool) -> ArrayMesh:
	var m := Look.Maker.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3 + zone
	match k:
		"lamp":
			m.paint(Color("4a443e") if zone != 4 else Color("3a3f50"), 1.0)
			m.tube(Vector3(0, 0.5, 0), 0.28, 0.22, 1.0, 1, 8)
			m.tube(Vector3(0, 4.5, 0), 0.14, 0.09, 8.2, 1, 7, false)
			m.box(Vector3(0, 8.5, 0.95), Vector3(0.12, 0.12, 2.1))
			m.plate(Vector3(0, 8.46, 2.05), Vector3(0.46, 0.20, 1.0), 0.05)
			m.paint(Color(l.glow), 2.0).box(Vector3(0, 8.34, 2.05), Vector3(0.32, 0.05, 0.78))
			m.paint([Color("a03018"), Color("c8a020"), Color("2c5a78"), Color("2c5a78"), Color("8a2c6a")][zone], 1.0).box(Vector3(0.34, 5.4, 0), Vector3(0.62, 1.7, 0.04))      # a rag of a flag
		"mast":
			m.paint(Color("5a4636"), 1.0).box(Vector3(0, 4.3, 0), Vector3(0.24, 8.6, 0.24), 0b110011)
			m.box(Vector3(0, 8.0, 0), Vector3(2.8, 0.18, 0.18))
			m.box(Vector3(0, 7.2, 0), Vector3(2.0, 0.14, 0.14))
			for e in [-1, 1]:
				m.paint(Color("8a9aa4"), 1.0).tube(Vector3(e * 1.2, 8.25, 0), 0.10, 0.07, 0.32, 1, 6)
			m.paint(Color("ff4030"), 2.0).box(Vector3(0, 8.7, 0), Vector3(0.14, 0.14, 0.14))
		"tree":
			var fir := zone == 3
			var bark := Color("3c2c22") if not fir else Color("4a3a30")
			var was := Vector3.ZERO
			var p := Vector3.ZERO
			for i in 5:                                        # a bent trunk
				p = was + Vector3(rng.randf_range(-0.22, 0.22), 1.75, rng.randf_range(-0.22, 0.22)) * (Vector3(0.3, 1, 0.3) if fir else Vector3.ONE)
				var d := p - was
				m.at = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (p + was) * 0.5)
				m.paint(bark, 3.0).tube(Vector3.ZERO, 0.30 - i * 0.045, 0.255 - i * 0.045, d.length() + 0.06, 1, 7, false)
				m.at = Transform3D.IDENTITY
				if i > 0 and not fir:
					for b in 2 if more else 1:
						var a := rng.randf() * TAU
						var q := Vector3(cos(a), rng.randf_range(0.35, 0.9), sin(a)).normalized()
						var long := rng.randf_range(1.2, 2.4) * (1.1 - i * 0.12)
						m.at = Transform3D(Basis(Quaternion(Vector3.UP, q)), p + q * long * 0.5)
						m.paint(bark, 3.0).tube(Vector3.ZERO, 0.11, 0.03, long, 1, 5, false)
						m.at = Transform3D.IDENTITY
						_leaves(m, p + q * long, rng, zone, 5 if more else 3)
				was = p
			if fir:
				for i in 5:
					m.paint(Color("dfe9f0") if i % 2 else Color("4c6a5c"), 6.0 if i % 2 else 3.0).tube(Vector3(0, 2.4 + i * 1.35, 0), 1.9 - i * 0.34, 0.15, 1.7, 1, 8, false)
	return m.mesh()

static func _leaves(m: Look.Maker, p: Vector3, rng: RandomNumberGenerator, zone: int, n: int) -> void:
	var tones: Array = [[Color("b0702a"), Color("8a5a24"), Color("c89a3a")], [Color("5c7a3a"), Color("86903c"), Color("4a6034")], [Color("6a4a2a"), Color("7a3a1c"), Color("5a4a34")], [Color("dfe9f0"), Color("dfe9f0"), Color("a8c0b0")], [Color("4a6a8a"), Color("7a4a8a"), Color("3a8a8a")]][zone]
	for i in n * 7:
		var o := p + Vector3(randfn_(rng, 0.62), randfn_(rng, 0.45), randfn_(rng, 0.62))
		var a := rng.randf() * TAU
		var u := Vector3(cos(a), rng.randf_range(-0.6, 0.6), sin(a)) * 0.19
		var w := Vector3(-sin(a), rng.randf_range(-0.6, 0.6), cos(a)) * 0.13
		m.paint(tones[rng.randi() % 3].darkened(rng.randf() * 0.2), 10.0, 0.6)
		m.quad(o - u, o - w, o + u, o + w, m.col)                 # pointed at both ends
		m.quad(o + w, o + u, o - w, o - u, m.col)

static func randfn_(rng: RandomNumberGenerator, k: float) -> float:
	return rng.randfn(0.0, k)

## Broken pieces lying round the foot.
static func _skirt(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, n: int) -> void:
	for i in n:
		var side := rng.randi() % 4
		var u := rng.randf_range(-0.5, 0.5)
		var p := Vector3(o.x + (u * s.x if side < 2 else (0.5 if side == 2 else -0.5) * s.x), 0, o.z + (u * s.z if side > 1 else (0.5 if side == 0 else -0.5) * s.z))
		p += (p - Vector3(o.x, 0, o.z)).normalized() * rng.randf_range(-0.2, 1.0)
		var k := rng.randf_range(0.5, 1.9)
		m.paint(c.darkened(rng.randf_range(0.0, 0.3)), 3.0)
		m.at = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), p + Vector3(0, k * 0.12, 0))
		m.box(Vector3.ZERO, Vector3(k * 1.5, k * 0.45, k))
	m.at = Transform3D.IDENTITY

static func _tower(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, more: bool) -> void:
	var top := s.y
	var broken := minf(rng.randf_range(3.6, 9.5), top * 0.42)      # the floors that are only half there
	var body := top - broken
	var b_no := int(m.no)
	m.paint(c, 4.0 if rng.randf() < 0.82 else 8.0).box(Vector3(o.x, body * 0.5, o.z), Vector3(s.x, body, s.z), 0b111011)
	# the street floor is heavier
	m.paint(c.darkened(0.18), 3.0).box(Vector3(o.x, 0.5, o.z), Vector3(s.x + 0.5, 1.0, s.z + 0.5), 0b111011)
	m.box(Vector3(o.x, 4.3, o.z), Vector3(s.x + 0.7, 0.45, s.z + 0.7))
	if body > 14.0:
		m.box(Vector3(o.x, body - 0.3, o.z), Vector3(s.x + 0.6, 0.5, s.z + 0.6))
	# jagged walls on top, each a few metres wide and of its own height
	for side in 4:
		var long: float = s.x if side < 2 else s.z
		var n := maxi(3, int(long / 3.2))
		for i in n:
			var h := broken * pow(rng.randf(), 0.8) * (1.0 if i % n else 1.1)
			if h < 0.7:
				continue
			var u := (i + 0.5) / n - 0.5
			var p := Vector3(o.x + (u * s.x if side < 2 else (0.5 if side == 2 else -0.5) * (s.x - 0.5)), body + h * 0.5, o.z + (u * s.z if side > 1 else (0.5 if side == 0 else -0.5) * (s.z - 0.5)))
			m.no = float((b_no + side * 13 + i * 7) % 97)
			m.paint(c, 4.0).box(p, Vector3(long / n + 0.02, h, 0.5) if side < 2 else Vector3(0.5, h, long / n + 0.02))
			if more and rng.randf() < 0.55:            # bare iron sticks out
				m.paint(Color("4a2c1c"), 1.0)
				for k in 3:
					m.at = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))), p + Vector3(rng.randf_range(-1, 1), h * 0.5, 0))
					m.box(Vector3(0, 0.6, 0), Vector3(0.07, 1.6, 0.07), 0b110011)
				m.at = Transform3D.IDENTITY
	m.no = float(b_no)
	# floors you can look onto
	for k in int(broken / 3.6) + 1:
		var y := body + k * 3.6
		m.paint(c.darkened(0.25), 3.0).box(Vector3(o.x + s.x * rng.randf_range(-0.2, 0.2), y, o.z + s.z * rng.randf_range(-0.2, 0.2)), Vector3(s.x * rng.randf_range(0.45, 0.6), 0.4, s.z * rng.randf_range(0.45, 0.6)))
	if more:
		for i in 3:                                    # balconies, some hanging
			if body < 9.0:
				break
			var side := rng.randi() % 4
			var y := 3.6 * rng.randi_range(2, maxi(2, int(body / 3.6) - 1))
			var u := rng.randf_range(-0.35, 0.35)
			var p := Vector3(o.x + (u * s.x if side < 2 else (0.5 if side == 2 else -0.5) * (s.x + 1.2)), y, o.z + (u * s.z if side > 1 else (0.5 if side == 0 else -0.5) * (s.z + 1.2)))
			m.paint(c.darkened(0.1), 3.0)
			m.at = Transform3D(Basis.from_euler(Vector3(0, 0, rng.randf_range(-0.18, 0.18) if rng.randf() < 0.5 else 0.0)), p)
			m.box(Vector3.ZERO, Vector3(3.4, 0.25, 1.4) if side < 2 else Vector3(1.4, 0.25, 3.4))
		m.at = Transform3D.IDENTITY

## A block of ice: splinters that lean on each other, snow heaped against the foot.
static func _iceberg(m: Look.Maker, o: Vector3, s: Vector3, rng: RandomNumberGenerator, more: bool) -> void:
	m.paint(Color("d3e4f0"), 6.0)
	var r := minf(s.x, s.z) * 0.5
	m.spike(o - Vector3(0, 0.6, 0), r * 1.22, s.y * 1.18 + 0.6, Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)) * s.y, rng, 6)
	for i in (6 if more else 4):
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / (6.0 if more else 4.0)
		var d := Vector3(cos(a) * s.x, 0, sin(a) * s.z) * 0.5
		var h := s.y * rng.randf_range(0.35, 0.95)
		m.spike(o + d * 0.72 - Vector3(0, 0.6, 0), r * rng.randf_range(0.38, 0.66), h + 0.6, d.normalized() * h * rng.randf_range(0.02, 0.24), rng, 5)
	m.paint(Color("eef4f8"), 6.0)
	for i in 3:
		var a := rng.randf() * TAU
		var k := r * rng.randf_range(0.7, 1.2)
		m.rock(o + Vector3(cos(a) * s.x * 0.55, 0.0, sin(a) * s.z * 0.55), Vector3(k * 1.6, k * 0.42, k * 1.6), rng, 0.10, 8, 4)

static func _low(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	var metal := rng.randf() < 0.55
	var top := o.y + s.y * 0.5
	var foot := o.y - s.y * 0.5
	var skin := c.lerp(Color("7a4a30"), 0.3) if metal else c
	m.paint(skin, 5.0 if metal else 3.0).box(o, s, 0b111011)
	m.paint(c.darkened(0.2), 3.0).box(Vector3(o.x, top, o.z), Vector3(s.x + 0.6, 0.5, s.z + 0.6))
	m.paint(c.darkened(0.30), 3.0).box(Vector3(o.x, foot + 0.6, o.z), Vector3(s.x + 0.36, 1.2, s.z + 0.36), 0b111011)
	if s.x > 9.0:
		# piers, and a row of high windows between them
		for side in 4:
			var long: float = s.x if side < 2 else s.z
			var n := maxi(2, int(round(long / 4.6)))
			var k := 1.0 if side % 2 == 0 else -1.0
			for i in n + 1:
				var u := (float(i) / n - 0.5) * (long - 0.5)
				var p := Vector3(o.x + u, o.y, o.z + k * s.z * 0.5) if side < 2 else Vector3(o.x + k * s.x * 0.5, o.y, o.z + u)
				m.paint(c.darkened(0.12), 3.0).box(p, Vector3(0.55, s.y, 0.7) if side < 2 else Vector3(0.7, s.y, 0.55), 0b110011)
				if i < n and s.y > 5.0:
					var step := Vector3((long - 0.5) / n * 0.5, 0, 0) if side < 2 else Vector3(0, 0, (long - 0.5) / n * 0.5)
					var w := (long - 0.5) / n * 0.62
					var q := p + step + Vector3(0, s.y * 0.5 - 1.7, 0)
					var dead := rng.randf() < 0.86
					m.paint(Color("0d1012") if dead else Color(l.glow).darkened(0.25), 9.0 if dead else 2.0).box(q, Vector3(w, 1.1, 0.10) if side < 2 else Vector3(0.10, 1.1, w))
					if more:
						m.paint(c.darkened(0.35), 1.0)
						m.box(q - Vector3(0, 0.62, 0), Vector3(w + 0.3, 0.14, 0.34) if side < 2 else Vector3(0.34, 0.14, w + 0.3))
						m.box(q, Vector3(0.10, 1.1, 0.18) if side < 2 else Vector3(0.18, 1.1, 0.10))
		# the loading door, half open
		var up := rng.randf_range(0.2, 0.8) * 3.0
		m.paint(Color("0a0a0a"), 9.0).box(Vector3(o.x + s.x * 0.12, 2.1, o.z + s.z * 0.5), Vector3(4.4, 4.2, 0.2))
		m.paint(c.lerp(Color("5c4a3c"), 0.5), 5.0).box(Vector3(o.x + s.x * 0.12, 4.2 - (4.2 - up) * 0.5, o.z + s.z * 0.5 + 0.1), Vector3(4.4, 4.2 - up, 0.16))
		m.paint(Color("d99a12"), 1.0).box(Vector3(o.x + s.x * 0.12, 4.35, o.z + s.z * 0.5 + 0.2), Vector3(5.0, 0.3, 0.5))
		if more:                                       # a pipe along the wall, with a bend up to the roof
			m.paint(Color("6a4a34"), 1.0)
			var y := foot + 2.6
			m.tube(Vector3(o.x, y, o.z - s.z * 0.5 - 0.65), 0.24, 0.24, s.x * 0.86, 0, 7)
			m.tube(Vector3(o.x + s.x * 0.43, (y + top + 1.0) * 0.5, o.z - s.z * 0.5 - 0.65), 0.24, 0.24, top + 1.0 - y, 1, 7)
	if more:
		for i in 5:
			var p := Vector3(o.x + rng.randf_range(-0.38, 0.38) * s.x, top, o.z + rng.randf_range(-0.38, 0.38) * s.z)
			match i % 4:
				0:
					m.paint(Color("55585a"), 1.0).plate(p + Vector3(0, 0.9, 0), Vector3(1.9, 1.5, 1.5), 0.1)
					m.paint(Color("222426"), 1.0).tube(p + Vector3(0, 1.72, 0), 0.5, 0.5, 0.16, 1, 9)
				1:
					m.paint(Color("5a4a3a"), 1.0).tube(p + Vector3(0, 1.0, 0), 0.4, 0.4, 2.0, 1, 7)
					m.paint(Color("3a3028"), 1.0).tube(p + Vector3(0, 2.1, 0), 0.62, 0.2, 0.35, 1, 7)
				2:
					m.paint(Color("3a3634"), 1.0)
					m.box(p + Vector3(0, 2.4, 0), Vector3(0.10, 4.8, 0.10), 0b110011)
					m.box(p + Vector3(0, 4.1, 0), Vector3(1.5, 0.07, 0.07))
					m.box(p + Vector3(0, 3.5, 0), Vector3(1.0, 0.07, 0.07))
				3:
					m.paint(c.darkened(0.15), 3.0).box(p + Vector3(0, 0.45, 0), Vector3(2.6, 0.9, 1.8))
	if rng.randf() < 0.5:
		m.paint(Color(l.glow), 2.0).box(Vector3(o.x - s.x * 0.3, top - 0.9, o.z + s.z * 0.5 + 0.1), Vector3(0.8, 0.16, 0.08))

static func _ruin(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var along_x := s.x > s.z
	var long := s.x if along_x else s.z
	var n := maxi(2, int(long / 1.7))
	var h := s.y
	for i in n:
		h = clampf(h + rng.randf_range(-2.4, 1.8), s.y * 0.35, s.y)
		var u := ((i + 0.5) / n - 0.5) * long
		m.paint(c, 8.0 if rng.randf() < 0.6 else 3.0)
		m.box(Vector3(o.x + (u if along_x else 0.0), h * 0.5, o.z + (0.0 if along_x else u)), Vector3(long / n + 0.02, h, s.z) if along_x else Vector3(s.x, h, long / n + 0.02))

static func _crate(m: Look.Maker, o: Vector3, s: Vector3, rng: RandomNumberGenerator, l: Dictionary) -> void:
	if s.x > 9.0:                                      # ship containers, piled up
		var n := maxi(1, int(round(s.y / 2.9)))
		for i in n:
			var c: Color = [Color("8a3420"), Color("2f5f78"), Color("a4762a"), Color("4a6a44"), Color("6c6c68")][rng.randi() % 5]
			var p := Vector3(o.x + rng.randf_range(-0.35, 0.35) * i, 2.9 * i + 1.42, o.z + rng.randf_range(-0.12, 0.12) * i)
			m.no = rng.randi() % 90
			m.paint(c, 5.0).box(p, Vector3(s.x, 2.8, s.z))
			m.paint(c.darkened(0.45), 1.0)
			for e in [-1, 1]:
				m.box(p + Vector3(e * s.x * 0.5, 0, 0), Vector3(0.18, 2.86, s.z + 0.08))
	else:
		m.paint(Color(l.wall[1]).lightened(0.05), 3.0).plate(o, s, 0.16, Vector2(0.94, 0.94))
		m.paint(Color("d99a12"), 1.0).box(Vector3(o.x, o.y + s.y * 0.30, o.z), Vector3(s.x * 0.985 + 0.03, 0.22, s.z * 0.985 + 0.03))

static func _tank(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var r := s.x * 0.54
	m.paint(c.lerp(Color("8a7a6a"), 0.4), 1.0).tube(Vector3(o.x, s.y * 0.48, o.z), r, r, s.y * 0.96, 1, 18, false)
	m.paint(c.lightened(0.05), 1.0).tube(Vector3(o.x, s.y * 1.0, o.z), r, r * 0.25, s.y * 0.12, 1, 18)
	for i in 3:
		m.paint(c.darkened(0.35), 1.0).tube(Vector3(o.x, s.y * (0.16 + i * 0.32), o.z), r + 0.12, r + 0.12, 0.3, 1, 18)
	m.paint(Color("2a2622"), 1.0)
	var a := rng.randf() * TAU
	var d := Vector3(cos(a), 0, sin(a))
	m.tube(o - Vector3(0, o.y, 0) + d * (r + 0.7) + Vector3(0, s.y * 0.45, 0), 0.32, 0.32, s.y * 0.9, 1, 8)
	m.paint(Color("a02c18"), 1.0).box(Vector3(o.x, s.y * 0.62, o.z), Vector3(r * 2.03, 1.1, 1.2))

static func _stack(m: Look.Maker, o: Vector3, s: Vector3, c: Color, l: Dictionary) -> void:
	var r := s.x * 0.5
	var n := 6
	for i in n:
		var k0 := 1.0 - 0.34 * i / n
		var k1 := 1.0 - 0.34 * (i + 1) / n
		m.paint(c if i < 3 or i % 2 == 0 else Color("7a2a1c"), 3.0).tube(Vector3(o.x, s.y * (i + 0.5) / n, o.z), r * k0, r * k1, s.y / n, 1, 14, i == n - 1)
	m.paint(Color(l.glow), 2.0).tube(Vector3(o.x, s.y * 0.985, o.z), r * 0.70, r * 0.70, 0.25, 1, 14)

static func _block(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	m.paint(c, 7.0).box(o, s, 0b111011)
	m.paint(c.darkened(0.3), 1.0).box(Vector3(o.x, 0.7, o.z), Vector3(s.x + 0.7, 1.4, s.z + 0.7), 0b111011)
	if s.y > 9.0:
		m.paint(c.lightened(0.06), 7.0).plate(Vector3(o.x, s.y + 1.4, o.z), Vector3(s.x * 0.7, 2.8, s.z * 0.7), 0.5)
		if more:
			for i in 4:
				var u := rng.randf_range(-0.3, 0.3)
				m.paint(Color("30343e"), 1.0).tube(Vector3(o.x + u * s.x, s.y * 0.5, o.z + s.z * 0.5 + 0.4), 0.35, 0.35, s.y, 1, 7)
			m.paint(Color("ff5a1c"), 2.0).box(Vector3(o.x, s.y + 3.4, o.z), Vector3(0.5, 0.9, 0.5))
	elif s.y > 3.6:
		m.paint(Color(l.glow), 2.0).box(Vector3(o.x, s.y + 0.06, o.z), Vector3(s.x * 0.5, 0.1, s.z * 0.5))

static func _pylon(m: Look.Maker, o: Vector3, s: Vector3, c: Color) -> void:
	var r := s.x * 0.5
	m.paint(c.lerp(Color("8a5a2a"), 0.45), 1.0)
	for e in 4:
		var d := Vector3((e % 2) * 2 - 1, 0, (e / 2) * 2 - 1) * (r - 0.1)
		m.box(Vector3(o.x, s.y * 0.5, o.z) + d, Vector3(0.26, s.y, 0.26), 0b110011)
	var n := int(s.y / 2.4)
	for i in n:
		var y := (i + 0.5) * s.y / n
		m.box(Vector3(o.x, y, o.z + r - 0.1), Vector3(s.x, 0.16, 0.14))
		m.box(Vector3(o.x, y, o.z - r + 0.1), Vector3(s.x, 0.16, 0.14))
		m.box(Vector3(o.x + r - 0.1, y, o.z), Vector3(0.14, 0.16, s.z))
		m.box(Vector3(o.x - r + 0.1, y, o.z), Vector3(0.14, 0.16, s.z))
	m.paint(c.darkened(0.3), 3.0).box(Vector3(o.x, 0.4, o.z), Vector3(s.x + 1.0, 0.8, s.z + 1.0))

## Three sorts of dead cars.
static func car(k: int, l: Dictionary) -> ArrayMesh:
	var m := Look.Maker.new()
	var c: Color = [Color("7a4630"), Color("6c7470"), Color("8a7a4c")][k].lerp(Color(l.dirt[0]), 0.35)
	var long: float = [4.2, 4.6, 6.4][k]
	var high: float = [0.7, 0.75, 1.9][k]
	m.paint(c, 0.0, 1.0).plate(Vector3(0, 0.35 + high * 0.5, 0), Vector3(1.9, high, long), 0.12, Vector2(0.94, 0.97))
	if k < 2:
		m.paint(Color("15171a"), 1.0).plate(Vector3(0, 0.35 + high + 0.28, 0.25), Vector3(1.62, 0.62, long * 0.5), 0.10, Vector2(0.80, 0.68))
	else:
		m.paint(Color("15171a"), 1.0).box(Vector3(0, 0.35 + high * 0.72, -long * 0.5 - 0.01), Vector3(1.5, 0.6, 0.04))
	for i in 4:
		m.paint(Color("101010"), 1.0).tube(Vector3((i % 2 - 0.5) * 1.75, 0.32, (i / 2 - 0.5) * long * 0.62), 0.33, 0.33, 0.24, 0, 9)
	return m.mesh()

## A sagging cable.
static func _wire(m: Look.Maker, a: Vector3, b: Vector3, sag: float) -> void:
	var was := a
	m.paint(Color("0e0d0c"), 1.0)
	for i in range(1, 7):
		var k := i / 6.0
		var p := a.lerp(b, k) - Vector3(0, sag * 4.0 * k * (1.0 - k), 0)
		var side := (p - was).cross(Vector3.UP).normalized() * 0.035
		m.quad(was - side, p - side, p + side, was + side, m.col)
		m.quad(was + side, p + side, p - side, was - side, m.col)
		m.quad(was - Vector3(0, 0.035, 0), p - Vector3(0, 0.035, 0), p + Vector3(0, 0.035, 0), was + Vector3(0, 0.035, 0), m.col)
		m.quad(was + Vector3(0, 0.035, 0), p + Vector3(0, 0.035, 0), p - Vector3(0, 0.035, 0), was - Vector3(0, 0.035, 0), m.col)
		was = p

static func _drum(m: Look.Maker, p: Vector3, rng: RandomNumberGenerator) -> void:
	m.paint([Color("7a2c18"), Color("8a6a20"), Color("38505a")][rng.randi() % 3], 1.0)
	if rng.randf() < 0.3:
		m.at = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3(0, 0.42, 0))
		m.tube(Vector3.ZERO, 0.42, 0.42, 1.2, 0, 9)
		m.at = Transform3D.IDENTITY
	else:
		m.tube(p + Vector3(0, 0.6, 0), 0.42, 0.42, 1.2, 1, 9)
		m.paint(m.col.darkened(0.3), 1.0).tube(p + Vector3(0, 0.8, 0), 0.45, 0.45, 0.07, 1, 9, false)

## Kerbs, cables, barriers, drums, pipes: small things without weight in the streets (a suit walks through them).
## part 0..3 = a quarter of the field.
static func street(m: Look.Maker, map: Map, zone: int, l: Dictionary, part: int, more: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.boxes.size() * 57 + zone * 13 + part
	var c := Color(l.wall[0]).lerp(Color(l.dirt[1]), 0.25)
	for ix in range(-3, 3):
		for iz in range(-3, 3):
			if (1 if ix >= 0 else 0) + (2 if iz >= 0 else 0) != part:
				continue
			var o := Vector3((ix + 0.5) * 36.0, 0, (iz + 0.5) * 36.0)
			m.no = float((ix + 3) * 6 + iz + 3)
			if zone != 3:                              # the kerb, with pieces missing
				for side in 4:
					var k := 1.0 if side % 2 == 0 else -1.0
					for i in 4:
						if rng.randf() < 0.24:
							continue
						var u := (i - 1.5) * 6.0
						m.paint(c.darkened(rng.randf_range(0.0, 0.25)), 3.0)
						m.box(o + (Vector3(u, 0.08, k * 12.2) if side < 2 else Vector3(k * 12.2, 0.08, u)), Vector3(5.9, 0.26, 0.42) if side < 2 else Vector3(0.42, 0.26, 5.9), 0b111011)
			for i in (4 if more else 2):               # things at the edge of the block
				var a := (i + rng.randf_range(0.1, 0.9)) * TAU * (0.25 if more else 0.5)
				var d := Vector3(cos(a), 0, sin(a))
				d /= maxf(absf(d.x), absf(d.z))
				var p := o + d * rng.randf_range(12.6, 13.6)
				if map.floor_at(p.x, p.z, 50.0) > 0.1:
					continue
				var yaw := rng.randf() * TAU
				match (rng.randi() % 4) if zone != 3 else 4 + rng.randi() % 2:
					0:
						for j in rng.randi_range(1, 4):
							_drum(m, p + Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-1.3, 1.3)), rng)
					1:                                 # a concrete barrier
						m.at = Transform3D(Basis.from_euler(Vector3(0, yaw, rng.randf_range(-0.06, 0.06))), p)
						m.paint(c.lightened(0.08), 3.0).plate(Vector3(0, 0.55, 0), Vector3(3.0, 1.1, 0.8), 0.06, Vector2(1.0, 0.36))
						m.paint(Color("c03a18"), 1.0).box(Vector3(0, 0.80, 0), Vector3(2.4, 0.16, 0.50))
						m.at = Transform3D.IDENTITY
					2:                                 # tyres
						m.paint(Color("141312"), 1.0)
						for j in 4:
							m.tube(p + Vector3(rng.randf_range(-0.1, 0.1), 0.17 + j * 0.31, rng.randf_range(-0.1, 0.1)), 0.52, 0.52, 0.28, 1, 10)
					3:                                 # a sign nobody reads any more
						m.at = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), yaw, rng.randf_range(-0.25, 0.25))), p)
						m.paint(Color("4a443e"), 1.0).box(Vector3(0, 1.7, 0), Vector3(0.09, 3.4, 0.09), 0b110011)
						m.paint([Color("a03018"), Color("c8a020"), Color("2c5a78")][rng.randi() % 3], 1.0).plate(Vector3(0, 3.0, 0.08), Vector3(1.3, 0.9, 0.07), 0.03)
						m.at = Transform3D.IDENTITY
					4:
						m.paint(Color("d3e4f0"), 6.0)
						for j in 4:
							var h := rng.randf_range(0.8, 3.4)
							m.spike(p + Vector3(rng.randf_range(-1.6, 1.6), -0.2, rng.randf_range(-1.6, 1.6)), h * 0.24, h, Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)) * h, rng, 4)
					5:                                 # a marker pole with a rag
						m.paint(Color("8a2c1c"), 1.0).box(p + Vector3(0, 2.0, 0), Vector3(0.12, 4.0, 0.12), 0b110011)
						m.paint(Color("d8481c"), 1.0).box(p + Vector3(0.55, 3.6, 0), Vector3(1.0, 0.6, 0.04))
			# along the street east of the block
			var q := o + Vector3(12.9, 0, 0)
			match zone:
				0, 1:                                  # cables from house to house
					if more and iz < 2 and ix % 2 == 0:
						_wire(m, o + Vector3(7.0, 13.0, 4.0), o + Vector3(29.0, 11.0, rng.randf_range(-6.0, 8.0)), rng.randf_range(1.2, 2.6))
				2, 4:                                  # pipes on frames, over head height where they cross a street
					if ix % 2 == 0:
						var col := Color("7a5a3c") if zone == 2 else Color("3a3e52")
						for e in [-1, 1]:
							m.paint(col.darkened(0.35), 1.0)
							m.box(q + Vector3(-0.8, 3.2, e * 9.0), Vector3(0.22, 6.4, 0.22), 0b110011)
							m.box(q + Vector3(0.8, 3.2, e * 9.0), Vector3(0.22, 6.4, 0.22), 0b110011)
							m.box(q + Vector3(0, 6.3, e * 9.0), Vector3(2.2, 0.22, 0.3))
						m.paint(col, 1.0).tube(q + Vector3(-0.45, 6.85, 0), 0.42, 0.42, 36.0, 2, 9 if more else 6, false)
						m.paint(col.darkened(0.2), 1.0).tube(q + Vector3(0.5, 6.7, 0), 0.26, 0.26, 36.0, 2, 7 if more else 5, false)
						if zone == 4:
							m.paint(Color(l.glow), 2.0).box(q + Vector3(0.95, 6.5, 0), Vector3(0.07, 0.07, 36.0))
						if more:
							for j in 4:
								m.paint(col.darkened(0.3), 1.0).tube(q + Vector3(-0.45, 6.85, (j - 1.5) * 9.0 + 4.0), 0.52, 0.52, 0.22, 2, 9)

## The rim: heaps of rubble that close the field.
static func rim(m: Look.Maker, side: int, l: Dictionary, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + side * 77
	var ice: bool = Color(l.dirt[1]).v > 0.8
	var n := 19
	for i in n:
		var u := (i + rng.randf_range(0.2, 0.8)) / n * 2.0 - 1.0
		var r := Map.HALF + rng.randf_range(0.0, 7.0)
		var p := Vector3(u * 118.0, 0, r) if side == 0 else (Vector3(u * 118.0, 0, -r) if side == 1 else (Vector3(r, 0, u * 118.0) if side == 2 else Vector3(-r, 0, u * 118.0)))
		var k := rng.randf_range(7.0, 15.0)
		m.paint(Color("dfeaf2") if ice else Color(l.wall[i % 4]).lerp(Color(l.dirt[0]), 0.55), 6.0 if ice else 3.0)
		m.rock(p, Vector3(k * 1.3, k * rng.randf_range(0.5, 1.0), k * 1.3), rng, 0.24, 7, 4)
		if ice:
			m.spike(p + Vector3(rng.randf_range(-5, 5), -1.0, rng.randf_range(-5, 5)), k * 0.35, k * rng.randf_range(0.9, 1.6), Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)) * k, rng, 5)
		if i % 3 == 0 and not ice:
			m.at = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7))), p + Vector3(0, k * 0.4, 0))
			m.paint(Color(l.wall[(i + 1) % 4]), 4.0).box(Vector3.ZERO, Vector3(rng.randf_range(5, 11), rng.randf_range(5, 9), 1.0))
			m.at = Transform3D.IDENTITY

## The dead city (or mountains) behind the rim: only shapes in the haze.
static func far(m: Look.Maker, zone: int, l: Dictionary, seed_: int, many: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 5
	for i in many:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / many
		var near := i % 3 != 0
		var d := rng.randf_range(150.0, 230.0) if near else rng.randf_range(260.0, 430.0)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		m.no = i
		if zone == 3:
			m.paint(Color("c4d4e2"), 6.0).rock(p, Vector3(d * 0.42, d * rng.randf_range(0.30, 0.62), d * 0.42), rng, 0.20, 7, 4)
			continue
		var w := rng.randf_range(12.0, 30.0) * (1.0 if near else 1.7)
		var h := rng.randf_range(18.0, 70.0) * (0.8 if near else 1.9) * (1.0 if zone != 1 else 0.6)
		var c := _wall(l, i)
		if zone in [1, 2, 4] and i % 4 == 0:
			m.paint(c, 3.0).tube(p + Vector3(0, h * 0.7, 0), w * 0.20, w * 0.13, h * 1.4, 1, 8)
			continue
		m.at = Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, rng.randf_range(-0.10, 0.10))), p)
		m.paint(c, 7.0 if zone == 4 else 4.0).box(Vector3(0, h * 0.4, 0), Vector3(w, h * 0.8, w), 0b111011)
		m.box(Vector3(w * rng.randf_range(-0.25, 0.25), h * 0.86, w * 0.1), Vector3(w * 0.45, h * 0.3, w * 0.7))
		m.box(Vector3(w * rng.randf_range(-0.3, 0.3), h * 0.92, -w * 0.2), Vector3(w * 0.2, h * 0.5, w * 0.3))
		m.at = Transform3D.IDENTITY

## The battlefield from above, for the ground: light and shadow of the buildings, streets, scorched places.
class Plan extends Control:
	var map: Map
	var sun := Vector3.UP
	var span := 240.0

	func _p(x: float, z: float) -> Vector2:
		return Vector2(x / span + 0.5, z / span + 0.5) * size

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0, 0))
		for i in range(-3, 4):                         # streets every 36 m, 11 m wide
			var c := i * 36.0
			draw_rect(Rect2(_p(c - 5.5, -119.0), Vector2(11.0, 238.0) / span * size), Color(1, 1, 0))
			draw_rect(Rect2(_p(-119.0, c - 5.5), Vector2(238.0, 11.0) / span * size), Color(1, 1, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = map.boxes.size() * 31 + map.zone
		for i in 26:                                   # shell craters
			var q := _p(rng.randf_range(-105, 105), rng.randf_range(-105, 105))
			var r := rng.randf_range(1.2, 4.2) / span * size.x
			for k in 5:
				var on := rng.randf_range(0.2, 0.3)
				draw_circle(q + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * r, r * (1.0 - k * 0.17), Color(0.75, 0.0, 1.0, on))
		var throw := Vector2(-sun.x, -sun.z) / maxf(sun.y, 0.12)
		for soft in [1.8, 0.9, 0.0]:                   # the dark round the foot of every wall
			for b in map.boxes:
				if b.a.y > 2.0 or b.gone or b.k in ["bridge", "log"]:
					continue
				var r := Rect2(_p(b.a.x - soft, b.a.z - soft), Vector2(b.b.x - b.a.x + soft * 2.0, b.b.z - b.a.z + soft * 2.0) / span * size)
				draw_rect(r, Color(0.45, 0.0, 0.0, 0.30))
		for b in map.boxes:                            # what the sun does not reach
			if b.gone or b.k in ["bridge", "log"]:
				continue
			var h0 := minf(b.a.y, 60.0)
			var h1 := minf(b.b.y, 60.0)
			var pts := PackedVector2Array()
			for h in [h0, h1]:
				for q in [Vector2(b.a.x, b.a.z), Vector2(b.b.x, b.a.z), Vector2(b.b.x, b.b.z), Vector2(b.a.x, b.b.z)]:
					var e: Vector2 = q + throw * h
					pts.append(_p(e.x, e.y))
			pts = Geometry2D.convex_hull(pts)
			pts.remove_at(pts.size() - 1)
			draw_colored_polygon(pts, Color(0.22, 0.0, 0.0, 1.0))

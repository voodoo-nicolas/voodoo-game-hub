extends RefCounted

## Rust Pilot: more things to stand in and round the city (pack 6): farm houses, water towers, wrecks, heaps of earth, radar
## domes, filling stations, parking decks, market halls, silos, cooling towers, spires, the city wall and its gates; and
## what lies in the streets: traffic lights, benches, hydrants, weeds. techwars_build.gd calls dress() for the kinds it
## does not know. Meshes only, no rules.

const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")
const Bloom = preload("res://scripts/games/techwars/techwars_bloom.gd")
const KINDS := ["house", "water", "hulk", "mound", "radome", "canopy", "leg", "deck", "hall", "silo", "cooler", "spire", "rampart"]
const RUST := Color("7a4228")

## o = middle, s = size, c = colour of the walls, zone = place.
static func dress(m: Look.Maker, k: String, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	var zone := int(l.get("zone", 0))
	match k:
		"house":
			_house(m, o, s, c, rng, l, more)
		"water":
			_water(m, o, s, c, rng, more)
		"hulk":
			_hulk(m, o, s, rng, l, zone, more)
		"mound":
			_mound(m, o, s, rng, l, more)
		"radome":
			_radome(m, o, s, c, rng, more)
		"canopy":
			_canopy(m, o, s, c, rng, l, more)
		"leg":
			m.paint(c.lightened(0.10), 1.0).box(o, s, 0b110011)
			m.paint(Color("d99a12"), 1.0).box(Vector3(o.x, 0.6, o.z), Vector3(s.x + 0.08, 1.2, s.z + 0.08), 0b110011)
		"deck":
			_deck(m, o, s, c, rng, l, more)
		"hall":
			_hall(m, o, s, c, rng, l, more)
		"silo":
			_silo(m, o, s, c, rng, more)
		"cooler":
			_cooler(m, o, s, c, rng, l)
		"spire":
			_spire(m, o, s, c, l)
		"rampart":
			_rampart(m, o, s, c, rng, l, more)

## The long side lies along x afterwards; returns the size seen that way.
static func _along(m: Look.Maker, o: Vector3, s: Vector3, y: float = 0.0) -> Vector3:
	if s.x >= s.z:
		m.at = Transform3D(Basis.IDENTITY, Vector3(o.x, y, o.z))
		return s
	m.at = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(o.x, y, o.z))
	return Vector3(s.z, s.y, s.x)

static func _in(m: Look.Maker, t: Transform3D, f: Callable) -> void:
	var was := m.at
	m.at = was * t
	f.call()
	m.at = was

static func _house(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	var skin: Color = c.lerp([Color("a89478"), Color("6a8078"), Color("5a4038"), Color("8a6a58"), Color("40465a")][int(l.get("zone", 0))], 0.55)
	s = _along(m, o, s)
	var h := s.y
	m.paint(skin, 8.0 if rng.randf() < 0.5 else 3.0).box(Vector3(0, h * 0.5, 0), s, 0b111011)
	m.paint(skin.darkened(0.3), 3.0).box(Vector3(0, 0.25, 0), Vector3(s.x + 0.4, 0.5, s.z + 0.4), 0b111011)
	var rise := s.z * 0.34                             # the gable roof, some of its boards gone
	var tilt := atan2(rise, s.z * 0.5)
	var slope := Vector2(s.z * 0.5, rise).length() + 0.5
	var tiles: Color = [Color("7a3a24"), Color("3c5052"), Color("3a3230"), Color("8a3a2a"), Color("2c3148")][int(l.get("zone", 0))]
	var n := maxi(4, int(s.x / 1.3))
	for e: float in [-1.0, 1.0]:
		for i in n:
			if rng.randf() < 0.13:
				continue
			_in(m, Transform3D(Basis(Vector3.RIGHT, e * tilt), Vector3((i + 0.5) / n * (s.x + 0.8) - (s.x + 0.8) * 0.5, h + rise * 0.5 + 0.05, e * s.z * 0.25)), func():
				m.paint(tiles.darkened(rng.randf() * 0.22), 5.0).box(Vector3(0, 0, e * 0.2), Vector3((s.x + 0.8) / n + 0.01, 0.16, slope)))
		m.paint(skin.darkened(0.08), 3.0)                  # the wall under the gable
		var x := e * s.x * 0.5
		var a := Vector3(x, h, s.z * 0.5)
		var b := Vector3(x, h, -s.z * 0.5)
		var top := Vector3(x, h + rise, 0)
		if e > 0.0:
			m.quad(a, b, top, top, m.col)
		else:
			m.quad(b, a, top, top, m.col)
	m.paint(tiles.darkened(0.35), 1.0).box(Vector3(0, h + rise + 0.08, 0), Vector3(s.x + 0.9, 0.18, 0.4))
	m.paint(skin.darkened(0.35), 8.0).box(Vector3(s.x * 0.3, h + rise * 0.9, s.z * 0.12), Vector3(0.9, rise + 1.2, 0.9))     # chimney
	for e: float in [-1.0, 1.0]:
		var z := e * (s.z * 0.5 + 0.03)
		for i in 3:                                     # windows with boards, and a door
			var x := (i - 1) * s.x * 0.30
			if i == 1 and e > 0.0:
				m.paint(Color("2a1c14"), 1.0).box(Vector3(x, 1.25, z), Vector3(1.3, 2.5, 0.1))
				m.paint(skin.lightened(0.15), 3.0).box(Vector3(x, 2.6, z), Vector3(1.8, 0.18, 0.3))
				m.box(Vector3(x, 0.15, z + 0.5), Vector3(2.0, 0.3, 1.1))
				continue
			m.paint(Color("0b0e10"), 9.0).box(Vector3(x, h * 0.55, z), Vector3(1.5, 1.4, 0.1))
			m.paint(skin.lightened(0.18), 3.0).box(Vector3(x, h * 0.55 - 0.8, z), Vector3(1.9, 0.14, 0.3))
			m.box(Vector3(x, h * 0.55 + 0.8, z), Vector3(1.8, 0.14, 0.24))
			if more and rng.randf() < 0.6:
				for j in 2:
					_in(m, Transform3D(Basis(Vector3(0, 0, 1), rng.randf_range(-0.4, 0.4)), Vector3(x, h * 0.55 + (j - 0.5) * 0.7, z + e * 0.09)), func():
						m.paint(Color("6a5038"), 1.0).box(Vector3.ZERO, Vector3(2.0, 0.24, 0.07)))
	if more:                                          # a fence, half of it lying down
		m.paint(Color("6a5038"), 1.0)
		for i in 9:
			var x := (i - 4) * s.x * 0.16
			if rng.randf() < 0.3:
				continue
			_in(m, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), 0, 0)), Vector3(x, 0.55, s.z * 0.5 + 3.4)), func():
				m.box(Vector3.ZERO, Vector3(0.12, 1.1, 0.12), 0b111011)
				m.box(Vector3(s.x * 0.08, 0.25, 0), Vector3(s.x * 0.16, 0.13, 0.05)))
	m.at = Transform3D.IDENTITY

static func _water(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, more: bool) -> void:
	var r := s.x * 0.5
	var y := s.y * 0.58
	m.at = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(o.x, 0, o.z))
	m.paint(c.lerp(Color("5a4634"), 0.6), 1.0)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		var long := y
		_in(m, Transform3D(Basis(Vector3(0, 1, 0).cross(d).normalized(), 0.07), d * (r * 0.98 - 0.2) + Vector3(0, long * 0.5, 0)), func():
			m.box(Vector3.ZERO, Vector3(0.3, long, 0.3), 0b110011))
	for k in 3:
		for i in 4:
			_in(m, Transform3D(Basis(Vector3.UP, TAU * i / 4.0), Vector3(0, y * (0.25 + k * 0.28), 0)), func():
				m.box(Vector3(0, 0, r * 0.68), Vector3(r * 1.36, 0.13, 0.13)))

	var tank := c.lerp(RUST, 0.35).lightened(0.10)
	m.paint(tank, 1.0).tube(Vector3(0, y + s.y * 0.18, 0), r, r, s.y * 0.36, 1, 14, false)
	m.paint(tank.darkened(0.25), 1.0).tube(Vector3(0, y - 0.3, 0), r * 0.35, r, 0.8, 1, 14, false)
	m.tube(Vector3(0, y + s.y * 0.36 + 0.7, 0), r * 1.08, 0.1, 1.5, 1, 14)
	for k in 3:
		m.tube(Vector3(0, y + s.y * (0.04 + k * 0.14), 0), r + 0.07, r + 0.07, 0.16, 1, 14, false)
	m.paint(Color("c8c0a8"), 1.0).box(Vector3(0, y + s.y * 0.19, r * 0.95), Vector3(r * 1.0, 1.4, 0.3))
	if more:
		m.paint(Color("3a302a"), 1.0)
		for i in int(s.y / 0.7):
			m.box(Vector3(0, 0.6 + i * 0.7, r + 0.2), Vector3(0.6, 0.07, 0.07))
		for e in [-0.3, 0.3]:
			m.box(Vector3(e, s.y * 0.5, r + 0.2), Vector3(0.07, s.y, 0.07), 0b110011)
	m.at = Transform3D.IDENTITY

## A wreck: an airliner in the desert, a stranded boat, a dead locomotive, a ship in the ice, a crashed carrier.
static func _hulk(m: Look.Maker, o: Vector3, s: Vector3, rng: RandomNumberGenerator, l: Dictionary, zone: int, more: bool) -> void:
	s = _along(m, o, s)
	if rng.randf() < 0.5:
		m.at = m.at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var long := s.x
	match zone:
		0:
			var r := s.z * 0.40
			m.at = m.at * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), 0, 0.03)), Vector3(0, r * 0.92, 0))
			var c := Color("b8b0a0")
			m.paint(c, 7.0 if l.neon else 1.0).tube(Vector3(-long * 0.04, 0, 0), r, r, long * 0.66, 0, 12)
			m.tube(Vector3(long * 0.36, 0, 0), r, r * 0.35, long * 0.16, 0, 12)
			m.tube(Vector3(-long * 0.44, r * 0.25, 0), r * 0.35, r, long * 0.20, 0, 12)
			m.paint(Color("8a2c1c"), 1.0).tube(Vector3(-long * 0.04, 0, 0), r + 0.03, r + 0.03, long * 0.06, 0, 12, false)
			m.paint(Color("0c1012"), 9.0)
			for e: float in [-1.0, 1.0]:
				for i in 9:
					m.box(Vector3(-long * 0.32 + i * long * 0.07, r * 0.30, e * r * 0.95), Vector3(0.55, 0.6, 0.12))
			m.box(Vector3(long * 0.385, r * 0.42, 0), Vector3(0.9, 0.55, r * 1.1))
			m.paint(c.darkened(0.12), 1.0)
			_in(m, Transform3D(Basis.from_euler(Vector3(0.12, 0.35, 0)), Vector3(0, -r * 0.5, s.z * 0.55)), func(): m.box(Vector3.ZERO, Vector3(3.6, 0.35, s.z * 0.9)))
			_in(m, Transform3D(Basis.from_euler(Vector3(-0.5, -0.35, 0)), Vector3(0, -r * 0.3, -s.z * 0.5)), func(): m.box(Vector3.ZERO, Vector3(3.2, 0.35, s.z * 0.5)))
			_in(m, Transform3D(Basis(Vector3(0, 0, 1), 0.5), Vector3(-long * 0.46, r * 1.6, 0)), func(): m.box(Vector3.ZERO, Vector3(2.0, 3.6, 0.3)))
			m.paint(Color("26201c"), 1.0).tube(Vector3(1.0, -r * 0.75, s.z * 0.66), 0.7, 0.55, 2.2, 0, 9)
		2:
			var c := Color("3a3230")
			m.paint(c, 5.0).box(Vector3(0, 0.75, 0), Vector3(long, 0.6, s.z * 0.62))
			m.paint(c.lerp(RUST, 0.5), 1.0).tube(Vector3(long * 0.10, 2.3, 0), s.z * 0.27, s.z * 0.27, long * 0.62, 0, 12)
			m.tube(Vector3(long * 0.33, 4.2, 0), 0.42, 0.62, 1.4, 1, 9)
			m.tube(Vector3(long * 0.08, 3.9, 0), 0.62, 0.5, 0.7, 1, 9)
			m.paint(Color("7a2a1c"), 5.0).plate(Vector3(-long * 0.32, 2.7, 0), Vector3(long * 0.22, 3.4, s.z * 0.62), 0.15)
			m.paint(Color("0b0e10"), 9.0).box(Vector3(-long * 0.32, 3.4, 0), Vector3(long * 0.12, 1.1, s.z * 0.64))
			m.paint(c.darkened(0.3), 1.0).box(Vector3(-long * 0.32, 4.55, 0), Vector3(long * 0.26, 0.3, s.z * 0.74))
			for i in 7:
				for e: float in [-1.0, 1.0]:
					m.paint(Color("1a1716"), 1.0).tube(Vector3(-long * 0.42 + i * long * 0.14, 0.72, e * s.z * 0.33), 0.72, 0.72, 0.3, 2, 11)
					m.paint(Color("6a4a34"), 1.0).tube(Vector3(-long * 0.42 + i * long * 0.14, 0.72, e * s.z * 0.35), 0.3, 0.3, 0.3, 2, 7)
			m.paint(Color("4a4038"), 1.0)
			for e: float in [-1.0, 1.0]:
				m.box(Vector3(0, 0.10, e * s.z * 0.33), Vector3(long * 1.5, 0.2, 0.2))
			for i in 15:
				m.box(Vector3((i - 7) * long * 0.1, 0.03, 0), Vector3(0.4, 0.14, s.z * 0.95))
		4:
			var c := Color("343a50")
			m.at = m.at * Transform3D(Basis.from_euler(Vector3(0.14, 0, -0.09)), Vector3(0, 1.4, 0))
			m.paint(c, 7.0).plate(Vector3(0, 0.6, 0), Vector3(long * 0.8, 3.2, s.z * 0.72), 0.7, Vector2(0.86, 0.7))
			m.paint(c.lightened(0.08), 7.0).plate(Vector3(long * 0.43, 0.2, 0), Vector3(long * 0.18, 2.0, s.z * 0.5), 0.4, Vector2(0.6, 0.7))
			m.paint(Color("0b0e14"), 9.0).box(Vector3(long * 0.35, 1.7, 0), Vector3(1.8, 0.8, s.z * 0.46))
			m.paint(Color(l.glow), 2.0)
			for e: float in [-1.0, 1.0]:
				m.box(Vector3(-long * 0.05, 1.2, e * s.z * 0.345), Vector3(long * 0.5, 0.12, 0.1))
			for e: float in [-1.0, 1.0]:
				m.paint(c.darkened(0.2), 7.0)
				_in(m, Transform3D(Basis.from_euler(Vector3(e * 0.35, 0, 0)), Vector3(-long * 0.12, 1.6, e * s.z * 0.62)), func(): m.plate(Vector3.ZERO, Vector3(long * 0.34, 0.5, s.z * 0.6), 0.12))
				m.paint(Color("22252e"), 1.0).tube(Vector3(-long * 0.42, 1.0, e * s.z * 0.26), 0.8, 1.05, 2.0, 0, 10)
				m.paint(Color("ff6a2a").darkened(0.4), 2.0).tube(Vector3(-long * 0.42 - 0.95, 1.0, e * s.z * 0.26), 0.6, 0.6, 0.2, 0, 10)
		_:
			var ice := zone == 3
			var hull := Color("7a2f22") if not ice else Color("4a5a68")
			m.at = m.at * Transform3D(Basis.from_euler(Vector3(0.16 if not ice else 0.3, 0, 0.04)), Vector3(0, 1.6 if not ice else 0.9, 0))
			m.paint(hull, 5.0).plate(Vector3(-long * 0.05, 0.2, 0), Vector3(long * 0.72, 3.4, s.z * 0.62), 0.25, Vector2(1.08, 1.35))
			m.plate(Vector3(long * 0.40, 0.4, 0), Vector3(long * 0.20, 3.4, s.z * 0.40), 0.2, Vector2(1.3, 0.7), Vector2(0.9, 0))
			m.paint(hull.darkened(0.45), 5.0).box(Vector3(-long * 0.05, -1.2, 0), Vector3(long * 0.74, 0.8, s.z * 0.5))
			m.paint(Color("d8d0bc"), 1.0).box(Vector3(-long * 0.05, 1.7, 0), Vector3(long * 0.80, 0.16, s.z * 0.88))
			m.paint(Color("c8c4b4"), 4.0 if long > 40.0 else 3.0).plate(Vector3(-long * 0.24, 3.2, 0), Vector3(long * 0.20, 2.9, s.z * 0.5), 0.12, Vector2(0.94, 0.94))
			m.paint(Color("0b0e10"), 9.0).box(Vector3(-long * 0.24, 3.8, 0), Vector3(long * 0.204, 0.8, s.z * 0.40))
			m.box(Vector3(-long * 0.24, 3.8, 0), Vector3(long * 0.14, 0.8, s.z * 0.51))
			m.paint(RUST, 1.0).tube(Vector3(-long * 0.30, 5.4, 0), 0.5, 0.45, 1.8, 1, 9)
			m.paint(Color("6a5a48"), 1.0)
			m.box(Vector3(long * 0.10, 4.6, 0), Vector3(0.22, 6.0, 0.22), 0b110011)
			_in(m, Transform3D(Basis(Vector3(0, 0, 1), 0.8), Vector3(long * 0.02, 5.2, 0)), func(): m.box(Vector3.ZERO, Vector3(0.16, 6.0, 0.16)))
			if more:
				m.paint(Color("8a7a60"), 1.0)
				for i in 10:
					for e: float in [-1.0, 1.0]:
						m.box(Vector3(-long * 0.36 + i * long * 0.075, 2.2, e * s.z * 0.42), Vector3(0.07, 1.0, 0.07), 0b110011)
				for e: float in [-1.0, 1.0]:
					m.box(Vector3(-long * 0.03, 2.7, e * s.z * 0.42), Vector3(long * 0.7, 0.07, 0.07))
			if ice:                                        # it is frozen in
				m.at = Transform3D(Basis.IDENTITY, Vector3(o.x, 0, o.z))
				m.paint(Color("e2edf5"), 6.0)
				for i in 7:
					var a := TAU * i / 7.0
					m.rock(Vector3(cos(a) * s.x * 0.5 if o.x != 0.0 else 0.0, 0, sin(a) * s.z * 0.5), Vector3(4.5, 1.9, 3.6), rng, 0.2, 7, 4)
	m.at = Transform3D.IDENTITY
	if zone != 3:                                       # earth pushed up against it
		m.paint(Color(l.dirt[0]).lerp(Color(l.dirt[1]), 0.4), 3.0)
		for i in 5:
			var a := TAU * i / 5.0 + 0.5
			m.rock(Vector3(o.x + cos(a) * s.x * 0.45, -0.1, o.z + sin(a) * s.z * 0.45), Vector3(4.2, 1.1, 3.0), rng, 0.2, 8, 4)

static func _mound(m: Look.Maker, o: Vector3, s: Vector3, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	var ice: bool = Color(l.dirt[1]).v > 0.8 and not l.neon
	var c := Color(l.dirt[0]).lerp(Color(l.dirt[1]), 0.5)
	m.paint(c if not ice else Color("e6eff6"), 3.0 if not ice else 6.0)
	hill(m, Vector3(o.x, -0.15, o.z), Vector3(s.x * 0.78, s.y * 1.10, s.z * 0.82), rng, 22 if more else 12, 9 if more else 5)
	m.paint(Color(l.wall[1]).lerp(c, 0.4), 3.0 if not ice else 6.0)
	for i in 9 if more else 5:                         # stones and scrap that stick out
		var a := rng.randf() * TAU
		var p := Vector3(o.x + cos(a) * s.x * 0.56, 0.2, o.z + sin(a) * s.z * 0.56)
		var k := rng.randf_range(0.6, 2.0)
		m.rock(p, Vector3(k * 1.4, k, k * 1.2), rng, 0.25, 6, 4)
	if more and not ice:
		for i in 6:
			_in(m, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.8, 0.8), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), Vector3(o.x + rng.randf_range(-0.4, 0.4) * s.x, s.y * rng.randf_range(0.5, 0.95), o.z + rng.randf_range(-0.25, 0.25) * s.z)), func():
				m.paint(RUST.darkened(rng.randf() * 0.4), 1.0).box(Vector3.ZERO, Vector3(rng.randf_range(0.6, 2.4), 0.1, rng.randf_range(0.4, 1.4))))

## A heap with a soft outline. s = half its width, its height, half its depth.
static func hill(m: Look.Maker, o: Vector3, s: Vector3, rng: RandomNumberGenerator, seg: int, rows: int) -> void:
	var f := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var at := func(a: float, k: float) -> Vector3:
		var r := 1.0 + 0.13 * sin(a * 2.0 + f[0]) + 0.08 * sin(a * 5.0 + f[1])
		var h := pow(maxf(0.0, cos(minf(k, 1.0) * PI * 0.5)), 1.25) * (1.0 + 0.10 * sin(a * 3.0 + f[2] + k * 4.0) * k) + 0.035 * sin(k * 17.0 + a * 4.0) * (1.0 - k)
		return o + Vector3(cos(a) * s.x * k * r, h * s.y, sin(a) * s.z * k * r)
	var first := m.v.size()
	for j in rows + 1:
		var k := float(j) / rows
		for i in seg:
			var a := TAU * i / seg
			var p: Vector3 = at.call(a, k)
			var du: Vector3 = at.call(a + 0.15, maxf(k, 0.05)) - at.call(a - 0.15, maxf(k, 0.05))
			var dv: Vector3 = at.call(a, k + 0.06) - at.call(a, maxf(0.0, k - 0.06))
			var nn := du.cross(dv).normalized() if j > 0 else Vector3.UP
			if nn.y < 0.0:
				nn = -nn
			m.v.append(p)
			m.n.append(nn)
			m.c.append(m.col)
			m.uv.append(Vector2(p.x, p.z))
			m.uv2.append(Vector2(m.kind, m.no))
	for j in rows:
		for i in seg:
			var a := first + j * seg + i
			var b := first + j * seg + (i + 1) % seg
			m.idx.append_array(PackedInt32Array([a, b, b + seg, a, b + seg, a + seg]))

## A ball of panels on a round foot, some of them blown out.
static func _radome(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, more: bool) -> void:
	var r := minf(s.x, s.z) * 0.52
	var foot := s.y - r * 0.92
	m.paint(c, 3.0).tube(Vector3(o.x, foot * 0.5, o.z), r * 0.98, r * 0.92, foot, 1, 14)
	m.paint(Color("d99a12"), 1.0).tube(Vector3(o.x, foot, o.z), r * 0.99, r * 0.99, 0.3, 1, 14)
	m.at = Transform3D(Basis.IDENTITY, Vector3(o.x, foot, o.z))
	m.paint(Color("141a20"), 1.0).tube(Vector3(0, r * 0.35, 0), 0.5, 0.4, r * 0.7, 1, 8)            # the antenna inside
	_in(m, Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, r * 0.62, 0)), func(): m.tube(Vector3.ZERO, r * 0.45, r * 0.1, r * 0.2, 1, 10))
	var seg := 14
	var rows := 5
	for j in rows:
		for i in seg:
			if rng.randf() < 0.08 + 0.06 * j:
				continue
			var p := []
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * q[0] / seg
				var b: float = PI * 0.5 * q[1] / rows
				p.append(Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)) * r)
			m.paint(Color("dfe6ea").darkened(0.10 * float((i + j) % 3)), 5.0 if not more else 1.0)
			m.quad(p[1], p[0], p[3], p[2] if j < rows - 1 else p[3], m.col)
			m.paint(Color("8a949c"), 1.0)
			m.quad(p[0], p[1], p[2], p[3], m.col.darkened(0.4))
	m.at = Transform3D.IDENTITY

static func _canopy(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	var tint: Color = [Color("c23a24"), Color("2f7f8c"), Color("d08a1c")][rng.randi() % 3].lerp(Color("8a7a68"), 0.25)
	m.paint(c.lightened(0.2), 3.0).box(o, s)
	m.paint(tint, 1.0).box(o, Vector3(s.x + 0.3, s.y * 0.7, s.z + 0.3), 0b110011)
	m.paint(Color("e8dcc0"), 1.0).box(o, Vector3(s.x + 0.36, 0.14, s.z + 0.36), 0b110011)
	m.paint(Color(l.glow), 2.0)
	for i in 3:
		m.box(o + Vector3((i - 1) * s.x * 0.3, -s.y * 0.5 - 0.03, 0), Vector3(1.6, 0.06, 0.4))
	for e: float in [-1.0, 1.0]:                        # the pumps
		var p := Vector3(o.x + e * s.x * 0.18, 0, o.z)
		m.paint(c.lightened(0.05), 3.0).box(p + Vector3(0, 0.12, 0), Vector3(2.2, 0.24, 4.6))
		for z: float in [-1.3, 1.3]:
			m.paint(tint, 1.0).plate(p + Vector3(0, 1.15, z), Vector3(0.8, 1.9, 0.6), 0.08)
			m.paint(Color("10161a"), 1.0).box(p + Vector3(0, 1.6, z), Vector3(0.6, 0.5, 0.64))
			if more:
				m.paint(Color("181614"), 1.0).box(p + Vector3(0.45, 1.0, z), Vector3(0.09, 1.2, 0.09))
	var pole := Vector3(o.x + s.x * 0.5 + 2.0, 0, o.z + s.z * 0.5 + 0.5)       # the sign by the street
	m.paint(Color("4a443e"), 1.0).box(pole + Vector3(0, 4.0, 0), Vector3(0.3, 8.0, 0.3), 0b110011)
	m.paint(tint, 1.0).plate(pole + Vector3(0, 8.2, 0), Vector3(3.4, 2.4, 0.4), 0.1)
	m.paint(Color("e8dcc0"), 1.0).box(pole + Vector3(0, 8.6, 0), Vector3(2.4, 0.5, 0.46))
	m.box(pole + Vector3(-0.3, 7.8, 0), Vector3(1.8, 0.4, 0.46))

static func _deck(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	s = _along(m, o, s)
	var n := maxi(1, int(round(s.y / 3.2)))
	m.paint(Color("0c0c0d"), 9.0).box(Vector3(0, s.y * 0.5, 0), Vector3(s.x - 2.2, s.y - 0.2, s.z - 2.2), 0b110011)
	for i in n + 1:
		var y := i * s.y / n
		m.paint(c.lightened(0.08 if i % 2 else 0.0), 3.0).box(Vector3(0, maxf(y - 0.2, 0.15), 0), Vector3(s.x, 0.42, s.z))
		if i > 0:                                         # a parapet all round, with gaps
			for e: float in [-1.0, 1.0]:
				for j in 4:
					if rng.randf() < 0.12:
						continue
					m.box(Vector3((j - 1.5) * s.x * 0.25, y + 0.45, e * (s.z * 0.5 - 0.12)), Vector3(s.x * 0.25 - 0.1, 0.9, 0.24))
				m.box(Vector3(e * (s.x * 0.5 - 0.12), y + 0.45, 0), Vector3(0.24, 0.9, s.z))
			m.paint(Color("d99a12"), 1.0).box(Vector3(0, y - 0.2, 0), Vector3(s.x + 0.04, 0.12, s.z + 0.04), 0b110011)
	m.paint(c.darkened(0.12), 3.0)
	for i in 5:
		for e: float in [-1.0, 1.0]:
			m.box(Vector3((i - 2) * (s.x - 1.0) * 0.25, s.y * 0.5, e * (s.z * 0.5 - 0.4)), Vector3(0.7, s.y, 0.7), 0b110011)
	if more:                                           # cars left on the floors
		for i in n:
			for j in 3:
				if rng.randf() < 0.5:
					continue
				var p := Vector3((j - 1) * s.x * 0.27 + 1.0, i * s.y / n + 0.2, s.z * 0.5 - 1.3)
				m.paint([Color("7a3426"), Color("4c6a72"), Color("8f7a44"), Color("6c6c68")][rng.randi() % 4], 1.0)
				m.plate(p + Vector3(0, 0.6, 0), Vector3(1.9, 0.7, 2.2), 0.12)
				m.paint(Color("12181c"), 9.0).box(p + Vector3(0, 1.15, -0.3), Vector3(1.5, 0.5, 1.4))
	m.paint(Color("2c5a78"), 1.0).plate(Vector3(s.x * 0.5 - 1.6, s.y + 1.9, s.z * 0.5), Vector3(2.2, 2.2, 0.3), 0.08)
	m.paint(Color("e8e4d8"), 1.0)                       # the P on it
	m.box(Vector3(s.x * 0.5 - 2.05, s.y + 1.9, s.z * 0.5 + 0.17), Vector3(0.32, 1.5, 0.06))
	m.box(Vector3(s.x * 0.5 - 1.55, s.y + 2.5, s.z * 0.5 + 0.17), Vector3(0.8, 0.28, 0.06))
	m.box(Vector3(s.x * 0.5 - 1.55, s.y + 1.85, s.z * 0.5 + 0.17), Vector3(0.8, 0.28, 0.06))
	m.box(Vector3(s.x * 0.5 - 1.2, s.y + 2.18, s.z * 0.5 + 0.17), Vector3(0.28, 0.9, 0.06))
	m.at = Transform3D.IDENTITY

## A round roof over a long room.
static func _hall(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	s = _along(m, o, s)
	var wall := s.y * 0.48
	var r := s.z * 0.5
	var rise := s.y - wall
	m.paint(c, 8.0).box(Vector3(0, wall * 0.5, 0), Vector3(s.x, wall, s.z), 0b110011)
	m.paint(c.darkened(0.25), 3.0).box(Vector3(0, 0.5, 0), Vector3(s.x + 0.4, 1.0, s.z + 0.4), 0b111011)
	m.box(Vector3(0, wall, 0), Vector3(s.x + 0.5, 0.4, s.z + 0.5), 0b111011)
	var skin := c.lerp(Color("5a7a72"), 0.45)
	var seg := 8
	var parts := 7
	for i in parts:
		var x0 := (float(i) / parts - 0.5) * s.x
		var x1 := (float(i + 1) / parts - 0.5) * s.x
		for j in seg:
			if rng.randf() < 0.07:
				continue
			var a0 := PI * j / seg
			var a1 := PI * (j + 1) / seg
			var p0 := Vector3(0, wall + sin(a0) * rise, cos(a0) * r)
			var p1 := Vector3(0, wall + sin(a1) * rise, cos(a1) * r)
			var glass: bool = j in [2, 5] and i % 2 == 1
			m.paint(skin.darkened(0.08 * float(i % 2)) if not glass else Color("0e1416"), 5.0 if not glass else 9.0)
			m.quad(p0 + Vector3(x0, 0, 0), p0 + Vector3(x1, 0, 0), p1 + Vector3(x1, 0, 0), p1 + Vector3(x0, 0, 0), m.col)
			m.quad(p1 + Vector3(x0, -0.05, 0), p1 + Vector3(x1, -0.05, 0), p0 + Vector3(x1, -0.05, 0), p0 + Vector3(x0, -0.05, 0), Color(0.05, 0.05, 0.05, 0.5), 9.0)
	for i in parts + 1:                                 # ribs
		var x := (float(i) / parts - 0.5) * s.x
		for j in seg:
			var a := PI * (j + 0.5) / seg
			var d := Vector2(-sin(a) * r, cos(a) * rise).angle()
			_in(m, Transform3D(Basis(Vector3.RIGHT, -d), Vector3(x, wall + sin(a) * rise, cos(a) * r)), func():
				m.paint(Color("4a3a30"), 1.0).box(Vector3.ZERO, Vector3(0.3, 0.3, PI * (r + rise) * 0.5 / seg + 0.2)))
	var i_end := rng.randi() % 4
	for e: float in [-1.0, 1.0]:                        # the round ends: glass between bars, a gate below
		for j in seg:
			var a0 := PI * j / seg
			var a1 := PI * (j + 1) / seg
			var p0 := Vector3(e * s.x * 0.5, wall + sin(a0) * rise * 0.97, cos(a0) * r * 0.97)
			var p1 := Vector3(e * s.x * 0.5, wall + sin(a1) * rise * 0.97, cos(a1) * r * 0.97)
			var mid := Vector3(e * s.x * 0.5, wall, 0)
			m.paint(Color("1c2a30") if (j + i_end) % 4 else skin.darkened(0.3), 9.0 if (j + i_end) % 4 else 5.0)
			if e > 0.0:
				m.quad(mid, p1, p0, p0, m.col) if (p1 - mid).cross(p0 - mid).x > 0.0 else m.quad(mid, p0, p1, p1, m.col)
			else:
				m.quad(mid, p1, p0, p0, m.col) if (p1 - mid).cross(p0 - mid).x < 0.0 else m.quad(mid, p0, p1, p1, m.col)
		m.paint(Color("120f0c"), 9.0).box(Vector3(e * (s.x * 0.5 + 0.03), wall * 0.45, 0), Vector3(0.1, wall * 0.9, s.z * 0.36))
		m.paint(Color("d99a12"), 1.0).box(Vector3(e * (s.x * 0.5 + 0.1), wall * 0.93, 0), Vector3(0.2, 0.3, s.z * 0.42))
	if more:
		for e: float in [-1.0, 1.0]:
			for i in 5:
				m.paint(Color("0c1012"), 9.0).box(Vector3((i - 2) * s.x * 0.18, wall * 0.58, e * (s.z * 0.5 + 0.03)), Vector3(1.5, 1.5, 0.1))
				m.paint(c.lightened(0.12), 3.0).box(Vector3((i - 2) * s.x * 0.18, wall * 0.58 - 0.85, e * (s.z * 0.5 + 0.1)), Vector3(1.9, 0.16, 0.34))
	m.at = Transform3D.IDENTITY

static func _silo(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, more: bool) -> void:
	var r := minf(s.x, s.z) * 0.5
	var skin := c.lerp(Color("b0a48c"), 0.45)
	m.paint(skin, 5.0).tube(Vector3(o.x, s.y * 0.5, o.z), r, r, s.y, 1, 16, false)
	m.paint(skin.darkened(0.15), 5.0).tube(Vector3(o.x, s.y + 0.8, o.z), r * 1.03, r * 0.22, 1.6, 1, 16)
	m.paint(Color("3a342e"), 1.0).tube(Vector3(o.x, s.y + 1.9, o.z), r * 0.22, r * 0.22, 0.7, 1, 8)
	for i in 4:
		m.paint(skin.darkened(0.4), 1.0).tube(Vector3(o.x, s.y * (0.10 + i * 0.27), o.z), r + 0.09, r + 0.09, 0.24, 1, 16, false)
	m.paint(c.darkened(0.2), 3.0).tube(Vector3(o.x, 0.4, o.z), r + 0.3, r + 0.3, 0.8, 1, 16)
	if more:
		var a := rng.randf() * TAU
		m.at = Transform3D(Basis(Vector3.UP, a), Vector3(o.x, 0, o.z))
		m.paint(Color("4a3a2c"), 1.0)
		for e in [-0.32, 0.32]:
			m.box(Vector3(e, s.y * 0.5, r + 0.35), Vector3(0.08, s.y, 0.08), 0b110011)
		for i in int(s.y / 0.8):
			m.box(Vector3(0, 0.5 + i * 0.8, r + 0.35), Vector3(0.64, 0.07, 0.07))
		m.tube(Vector3(r * 0.5, s.y * 0.5, r * 0.9 + 0.3), 0.2, 0.2, s.y, 1, 7, false)
		m.at = Transform3D.IDENTITY

## The great waisted towers of the Refinery.
static func _cooler(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary) -> void:
	var r := minf(s.x, s.z) * 0.5
	var n := 8
	var was := 1.0
	for i in n:
		var k := (i + 1.0) / n
		var now := 1.0 - 0.42 * sin(minf(k * 0.92, 0.72) / 0.72 * PI * 0.5) + 0.10 * maxf(0.0, k - 0.72) / 0.28
		var tone := c.lightened(0.10) if i != 5 else Color("7a2a1c")
		m.paint(tone, 3.0).tube(Vector3(o.x, 2.2 + (s.y - 2.2) * (i + 0.5) / n, o.z), r * was, r * now, (s.y - 2.2) / n, 1, 20, false)
		was = now
	m.paint(Color("0a0806"), 9.0).tube(Vector3(o.x, s.y - 0.5, o.z), r * was * 0.96, r * was * 0.96, 0.2, 1, 20)
	m.paint(Color(l.glow).darkened(0.35), 2.0).tube(Vector3(o.x, 1.0, o.z), r * 0.80, r * 0.80, 1.2, 1, 16)
	m.paint(c.darkened(0.2), 3.0)
	for i in 14:                                       # it stands on slanted legs
		var a := TAU * i / 14.0
		_in(m, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.35 if i % 2 else -0.35), Vector3(o.x + cos(a) * r * 0.98, 1.1, o.z + sin(a) * r * 0.98)), func(): m.box(Vector3.ZERO, Vector3(0.5, 2.6, 0.5), 0b110011))

static func _spire(m: Look.Maker, o: Vector3, s: Vector3, c: Color, l: Dictionary) -> void:
	var y := 0.0
	var w := s.x
	for i in 5:
		var h: float = s.y * [0.30, 0.24, 0.20, 0.15, 0.11][i]
		m.paint(c.lightened(0.02 * i), 7.0).plate(Vector3(o.x, y + h * 0.5, o.z), Vector3(w, h, w), 0.5, Vector2(0.84, 0.84))
		m.paint(Color(l.glow), 2.0).box(Vector3(o.x, y + h - 0.1, o.z), Vector3(w * 0.90, 0.22, w * 0.90), 0b110011)
		m.paint(c.darkened(0.35), 1.0)
		for e in 4:
			var d: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][e]
			m.box(Vector3(o.x, y + h * 0.45, o.z) + d * w * 0.49, Vector3(0.6, h * 0.9, 0.6) + d.abs() * 0.7)
		y += h
		w *= 0.76
	m.paint(Color("ff4a78"), 2.0).tube(Vector3(o.x, y + 1.8, o.z), 0.5, 0.05, 3.6, 1, 6)

## A piece of the city wall: heavy slabs side by side, wire on top, a lamp here and there.
static func _rampart(m: Look.Maker, o: Vector3, s: Vector3, c: Color, rng: RandomNumberGenerator, l: Dictionary, more: bool) -> void:
	s = _along(m, o, s)
	var n := maxi(3, int(s.x / 2.4))
	var w := s.x / n
	for i in n:
		var x := (i + 0.5) * w - s.x * 0.5
		m.no = float((rng.randi() % 90))
		var h := s.y * rng.randf_range(0.94, 1.0)
		m.paint(c.lightened(0.12).darkened(rng.randf() * 0.16), 3.0)
		m.plate(Vector3(x, h * 0.5 + 0.2, 0), Vector3(w - 0.08, h - 0.4, 0.8), 0.07, Vector2(1.0, 0.62))
		m.box(Vector3(x, 0.35, 0), Vector3(w - 0.08, 0.7, s.z), 0b111011)
		if i % 3 == 1:
			m.paint(Color("d99a12"), 1.0).box(Vector3(x, h * 0.36, 0), Vector3(w * 0.7, 0.5, 0.84), 0b110000)
	m.paint(Color("5a4636"), 1.0)
	for i in n + 1:
		m.box(Vector3(i * w - s.x * 0.5, s.y + 0.5, 0), Vector3(0.07, 1.1, 0.07), 0b110011)
	for k in 3 if more else 2:
		m.box(Vector3(0, s.y + 0.3 + k * 0.3, 0), Vector3(s.x, 0.045, 0.045))
	if rng.randf() < 0.4:
		m.paint(Color("3a342e"), 1.0).box(Vector3(0, s.y + 0.9, 0.3), Vector3(0.2, 2.0, 0.2))
		m.box(Vector3(0, s.y + 1.9, 0.8), Vector3(0.9, 0.3, 0.6))
		m.paint(Color(l.glow), 2.0).box(Vector3(0, s.y + 1.9, 1.12), Vector3(0.7, 0.2, 0.06))
	if more and rng.randf() < 0.5:                      # paint somebody left on it
		var tint: Color = [Color("a8321c"), Color("c8a83a"), Color("3a7a8a")][rng.randi() % 3]
		for i in 3:
			_in(m, Transform3D(Basis(Vector3(0, 0, 1), rng.randf_range(-0.5, 0.5)), Vector3(rng.randf_range(-2.0, 2.0), rng.randf_range(1.8, 3.2), 0.41)), func(): m.paint(tint, 3.0).box(Vector3.ZERO, Vector3(rng.randf_range(0.8, 2.2), 0.24, 0.1), 0b100000))
	m.at = Transform3D.IDENTITY

## Barriers, sandbags, a bar across the street and lamps, at every way into the walled city. No weight.
static func gates(m: Look.Maker, map: Map, l: Dictionary, more: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	for g in map.gates:
		var along := 0.0 if g.id != "breach" else PI * 0.5
		m.at = Transform3D(Basis(Vector3.UP, along), g.in)
		var c := Color(l.wall[0])
		if g.id == "breach":                               # the wall lies there
			for i in 16:
				var k := rng.randf_range(0.8, 2.4)
				_in(m, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), Vector3(rng.randf_range(-6, 6), k * 0.1, rng.randf_range(-5, 5))), func(): m.paint(c.darkened(rng.randf() * 0.25), 3.0).box(Vector3.ZERO, Vector3(k * 1.4, k * 0.3, k)))
			continue
		m.paint(c.darkened(0.1), 3.0)
		for e: float in [-1.0, 1.0]:
			for j in 3:                                       # sandbags
				for i in 5 - j:
					m.plate(Vector3(e * 6.5 + (i - 2 + j * 0.5) * 0.95, 0.25 + j * 0.42, -5.0), Vector3(0.9, 0.42, 0.6), 0.12)
			if g.id == "gate":
				m.paint(Color("d99a12"), 1.0)
				_in(m, Transform3D(Basis(Vector3(0, 0, 1), e * 0.9), Vector3(e * 7.4, 3.6, 0)), func():
					for i in 5:
						m.paint(Color("c8321c") if i % 2 else Color("e0d8c8"), 1.0).box(Vector3(-e * (i * 1.1 - 1.6), 0, 0), Vector3(1.1, 0.3, 0.3)))
				m.paint(Color(l.glow), 2.0).box(Vector3(e * 11.0, 7.2, 2.4), Vector3(1.8, 0.4, 0.2))
				m.paint(c.darkened(0.1), 3.0)
		if g.id == "gate":                                  # a beam over the street with the name plate gone
			m.paint(Color("5a4636"), 1.0).box(Vector3(0, 9.4, 0), Vector3(24.0, 0.5, 0.5))
			m.box(Vector3(0, 10.6, 0), Vector3(24.0, 0.3, 0.3))
			for i in 13:
				_in(m, Transform3D(Basis(Vector3(0, 0, 1), 0.75 if i % 2 else -0.75), Vector3((i - 6) * 1.8, 10.0, 0)), func(): m.box(Vector3.ZERO, Vector3(0.12, 1.8, 0.12)))
			m.paint(Color("2c5a48"), 1.0).box(Vector3(-2.0, 10.0, 0.35), Vector3(9.0, 1.7, 0.14))
			m.paint(Color("d8d4c4"), 1.0).box(Vector3(-3.0, 10.2, 0.45), Vector3(5.0, 0.3, 0.06))
			m.box(Vector3(-3.8, 9.7, 0.45), Vector3(3.2, 0.22, 0.06))
	m.at = Transform3D.IDENTITY

## Traffic lights, benches, hydrants, boards, weeds and broken stone round block (ix, iz). No weight.
static func corner(m: Look.Maker, map: Map, o: Vector3, zone: int, l: Dictionary, rng: RandomNumberGenerator, more: bool) -> void:
	var c := Color(l.wall[2])
	if zone in [0, 1, 4] and rng.randf() < 0.55:            # a traffic light over the crossing
		var turn := rng.randi() % 4 * PI * 0.5
		var p := o + Vector3(12.6, 0, 12.6).rotated(Vector3.UP, turn)
		if map.floor_at(p.x, p.z, 50.0) < 0.1:
			m.at = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.10, 0.06)), p)
			m.paint(Color("3c3a36"), 1.0).box(Vector3(0, 3.6, 0), Vector3(0.2, 7.2, 0.2), 0b110011)
			m.box(Vector3(2.4, 7.0, 0), Vector3(5.0, 0.16, 0.16))
			for i in 2:
				var q := Vector3(2.6 + i * 2.0, 6.3, 0)
				m.paint(Color("c8a020").darkened(0.25), 1.0).box(q, Vector3(0.5, 1.4, 0.4))
				for j in 3:
					m.paint([Color("d03020"), Color("e0a020"), Color("30b050")][j].darkened(0.0 if j == 1 and i == 0 else 0.65), 2.0 if j == 1 and i == 0 else 1.0).box(q + Vector3(0, 0.42 - j * 0.42, 0.22), Vector3(0.28, 0.28, 0.06))
			m.at = Transform3D.IDENTITY
	for i in 5 if more else 2:                              # small things on the pavement
		var side := rng.randi() % 4
		var u := rng.randf_range(-10.0, 10.0)
		var p := o + Vector3(u, 0, 13.6).rotated(Vector3.UP, side * PI * 0.5)
		if map.floor_at(p.x, p.z, 50.0) > 0.1 or absf(p.z - map.canal) < Map.BANK + 1.0:
			continue
		m.at = Transform3D(Basis(Vector3.UP, side * PI * 0.5 + rng.randf_range(-0.2, 0.2)), p)
		match rng.randi() % 5 if zone != 3 else 4:
			0:                                               # a bench
				m.paint(Color("5a4636"), 1.0)
				for e: float in [-0.9, 0.9]:
					m.box(Vector3(e, 0.25, 0), Vector3(0.12, 0.5, 0.5))
				m.paint(Color("7a5a3a"), 1.0).box(Vector3(0, 0.52, 0), Vector3(2.4, 0.08, 0.55))
				m.box(Vector3(0, 0.95, -0.26), Vector3(2.4, 0.34, 0.07))
			1:                                               # a hydrant
				m.paint(Color("a8321c"), 1.0).tube(Vector3(0, 0.45, 0), 0.2, 0.17, 0.9, 1, 8)
				m.tube(Vector3(0, 0.95, 0), 0.24, 0.08, 0.2, 1, 8)
				m.tube(Vector3(0, 0.6, 0), 0.1, 0.1, 0.7, 0, 6)
			2:                                               # a box with cables
				m.paint(c.lerp(Color("4a6a5a"), 0.5), 5.0).plate(Vector3(0, 0.75, 0), Vector3(1.3, 1.5, 0.7), 0.06)
				m.paint(Color("d99a12"), 1.0).box(Vector3(0, 1.0, 0.36), Vector3(0.4, 0.4, 0.04))
			3:                                               # a skip full of stone
				m.paint(Color("8a5a1c"), 5.0).plate(Vector3(0, 0.7, 0), Vector3(3.4, 1.3, 1.7), 0.08, Vector2(1.12, 1.06))
				m.paint(c.darkened(0.2), 3.0).rock(Vector3(0, 1.3, 0), Vector3(3.2, 0.9, 1.5), rng, 0.25, 7, 4)
			_:                                               # broken stone
				m.paint(c.darkened(rng.randf() * 0.3) if zone != 3 else Color("e2edf5"), 3.0 if zone != 3 else 6.0)
				for j in 5:
					var k := rng.randf_range(0.3, 1.1)
					m.rock(Vector3(rng.randf_range(-1.6, 1.6), k * 0.2, rng.randf_range(-0.9, 0.9)), Vector3(k * 1.5, k, k * 1.2), rng, 0.25, 5, 3)
	m.at = Transform3D.IDENTITY
	if zone != 3 and not l.neon:                             # dry grass at the foot of things
		var dry: Color = [Color("a88a4a"), Color("6f8a3c"), Color("5a4230"), Color.WHITE, Color("4a6078")][zone]
		for i in 14 if more else 5:
			var side := rng.randi() % 4
			var p := o + Vector3(rng.randf_range(-12.0, 12.0), 0, rng.randf_range(11.6, 12.4)).rotated(Vector3.UP, side * PI * 0.5)
			if map.floor_at(p.x, p.z, 50.0) > 0.1 or absf(p.z - map.canal) < Map.BANK + 1.0:
				continue
			grass(m, p, rng.randf_range(0.5, 1.25), dry, rng, 6 if more else 4)

static func grass(m: Look.Maker, o: Vector3, h: float, c: Color, rng: RandomNumberGenerator, n: int) -> void:
	for i in n:
		var q := rng.randf() * TAU
		var out := Vector3(cos(q), 0, sin(q))
		var side := Vector3(-out.z, 0, out.x) * h * 0.05
		var a := o + out * rng.randf_range(0.05, 0.35)
		var b := a + (Vector3.UP + out * rng.randf_range(0.2, 0.8)) * h * rng.randf_range(0.6, 1.0)
		var t := Color(c.darkened(rng.randf() * 0.35), 0.25)
		m.kind = 10.0
		m.quad(a - side, a + side, b, b, t)
		m.quad(a + side, a - side, b, b, t)

## Open land round the city: grass, stones, tyre marks, a fence along the last street, wires between the masts.
static func land(m: Look.Maker, map: Map, side: int, zone: int, l: Dictionary, more: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.boxes.size() * 7 + side
	var ice := zone == 3
	var dry: Color = [Color("a88a4a"), Color("6f8a3c"), Color("5a4230"), Color.WHITE, Color("4a6078")][zone]
	var turn := Basis(Vector3.UP, side * PI * 0.5)
	for i in 120 if more else 46:
		var p := turn * Vector3(rng.randf_range(-Map.HALF, Map.HALF), 0, rng.randf_range(Map.TOWN + 8.0, Map.HALF + 8.0))
		if map.floor_at(clampf(p.x, -Map.HALF + 1.0, Map.HALF - 1.0), clampf(p.z, -Map.HALF + 1.0, Map.HALF - 1.0), 50.0) > 0.1 or absf(p.z - map.canal) < Map.BANK + 1.0:
			continue
		if i % 4 == 0 or ice or l.neon:
			m.paint(Color(l.wall[i % 4]).lerp(Color(l.dirt[1]), 0.4) if not ice else Color("e2edf5"), 3.0 if not ice else 6.0)
			var k := rng.randf_range(0.4, 1.9)
			m.rock(p + Vector3(0, k * 0.15, 0), Vector3(k * 1.5, k * 0.8, k * 1.2), rng, 0.24, 6, 3)
		else:
			for j in 3:
				grass(m, p + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2)), rng.randf_range(0.6, 1.5), dry, rng, 6 if more else 4)
	var masts := []                                          # wires from mast to mast
	for b in map.boxes:
		if b.k == "pylon" and not b.gone:
			var o: Vector3 = (b.a + b.b) * 0.5
			var q := turn.inverse() * o
			if q.z > Map.TOWN:
				masts.append(Vector3(o.x, b.b.y, o.z))
	masts.sort_custom(func(a, b): return (turn.inverse() * a).x < (turn.inverse() * b).x)
	for i in range(1, masts.size()):
		for e: float in [-0.9, 0.9]:
			wire(m, masts[i - 1] + turn * Vector3(0, 0, e), masts[i] + turn * Vector3(0, 0, e), minf(5.0, masts[i].distance_to(masts[i - 1]) * 0.05))

static func wire(m: Look.Maker, a: Vector3, b: Vector3, sag: float) -> void:
	var was := a
	m.paint(Color("0e0d0c"), 1.0)
	for i in range(1, 9):
		var k := i / 8.0
		var p := a.lerp(b, k) - Vector3(0, sag * 4.0 * k * (1.0 - k), 0)
		var side := (p - was).cross(Vector3.UP).normalized() * 0.04
		var up := Vector3(0, 0.04, 0)
		m.quad(was - side, p - side, p + side, was + side, m.col)
		m.quad(was + side, p + side, p - side, was - side, m.col)
		m.quad(was - up, p - up, p + up, was + up, m.col)
		m.quad(was + up, p + up, p - up, was - up, m.col)
		was = p

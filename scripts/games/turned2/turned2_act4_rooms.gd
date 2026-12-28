extends "res://scripts/games/turned2/turned2_act3_rooms.gd"

## Turned (3D): the insides of the new quarter (owner 2026-12-28: "a church, an apothecary, a greenhouse, a few factories, a chemistry
## place, a sanatorium, a library ... a vampire hunter's home, a place where a few vampires live, another where they do their
## research, a home or two for devotees, a home for all the NPCs").
## library, institute, sanatorium, mill, hunter_home, vampires, research, devotees, and three homes that all the households share:
## home_a (one room), home_b (a family's kitchen), home_c (a good parlour). turned2_folk.gd says who sits in which and when.
## x runs east, z south, metres; the way in is always in the south wall. Spots "p0", "p1" ... are where people are, "s0" ... seats.

const PINE := Color(0.46, 0.33, 0.21)
const MAHOGANY := Color(0.27, 0.12, 0.075)
const GREEN_GLASS := Color(0.05, 0.22, 0.12)

func _inside(size: Vector2, h: float, look: Dictionary) -> void:
	a.bounds = AABB(Vector3(0, -1, 0), Vector3(size.x, h + 1.2, size.y))
	var l := {"indoor": true, "ambient": Color("8a867a"), "amb": 0.46, "ambient_night": Color("4a4036"), "amb_night": 0.44, "dust": 1.0, "mist": 0.035, "cover": 0.55, "sun": 1.1, "exposure": 1.12}
	l.merge(look, true)
	a.look = l

## The way in and out: what stands there, and the front door's own marker. x = the middle of the door in the south wall.
func _way_out(x: float, z: float) -> void:
	a.spawn("from_street", x, z - 0.95, PI)
	a.use(a.id + "_exit", x, z - 0.65, "door", 0.95, 1.4, Vector3(x, 1.4, z - 0.15))
	a.spot("door", x, z - 1.0, PI)

# ---------------------------------------------------------------- pieces more than one of them has

## An iron bedstead, its head at -z.
func _iron_bed(x: float, z: float, yaw: float, cover: Color, tucked: bool = true, paint: Color = Color(0.30, 0.31, 0.33)) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	b.use("iron", paint)
	for e in [[-0.95, 1.12], [0.95, 0.80]]:
		for s in [-0.42, 0.42]:
			b.lathe(Vector3(s, 0, e[0]), [Vector2(0.018, 0), Vector2(0.018, e[1]), Vector2(0.03, e[1] + 0.02), Vector2(0.03, e[1] + 0.045), Vector2(0, e[1] + 0.07)], 7)
		b.tube([Vector3(-0.42, e[1] - 0.03, e[0]), Vector3(0, e[1] + 0.07, e[0]), Vector3(0.42, e[1] - 0.03, e[0])], 0.012, 0.012, 6)
		for i in 5:
			b.tube([Vector3(-0.28 + i * 0.14, 0.34, e[0]), Vector3(-0.28 + i * 0.14, e[1], e[0])], 0.007, 0.007, 5)
	for s in [-0.42, 0.42]:
		b.box(Vector3(s, 0.32, 0), Vector3(0.03, 0.045, 1.88), 0.006)
	b.use("sack", Color(1.02, 0.96, 0.84))
	b.box(Vector3(0, 0.42, 0), Vector3(0.84, 0.16, 1.84), 0.05)
	b.use("cloth", Color(0.86, 0.83, 0.76))
	b.box(Vector3(0, 0.545, -0.70), Vector3(0.62, 0.13, 0.36), 0.055, Basis(Vector3(1, 0, 0), 0.14))
	b.use("cloth", cover)
	if tucked:
		b.box(Vector3(0, 0.505, 0.22), Vector3(0.90, 0.05, 1.42), 0.022)
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * 0.448, 0.40, 0.22), Vector3(0.02, 0.24, 1.40), 0.008)
		b.use("cloth", Color(0.88, 0.85, 0.78))
		b.box(Vector3(0, 0.535, -0.44), Vector3(0.90, 0.022, 0.20), 0.008)
	else:                                                              # thrown back by somebody who had to get up
		for i in 5:
			b.box(Vector3(0.06 * sin(i * 2.0), 0.52 + 0.03 * (i % 2), 0.10 + i * 0.17), Vector3(0.88, 0.07, 0.20), 0.03, Basis(Vector3.UP, 0.10 * sin(i * 1.7)) * Basis(Vector3(1, 0, 0), 0.25 * sin(i * 2.3)))
		b.box(Vector3(0.46, 0.34, 0.45), Vector3(0.05, 0.40, 0.72), 0.02, Basis(Vector3(0, 0, 1), 0.12))
	b.solid(Vector3(0, 0.35, 0), Vector3(0.94, 0.7, 1.98))
	b.xf = keep

## A brass bracket on the wall with a gas flame in a small globe.
func _bracket(p: Vector3, yaw: float, energy: float = 0.9, range_: float = 6.0) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("iron", BRASS)
	b.lathe(Vector3.ZERO, [Vector2(0.06, 0), Vector2(0.05, 0.02), Vector2(0, 0.03)], 12, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.tube([Vector3(0, 0, 0.02), Vector3(0, -0.05, 0.12), Vector3(0, 0.0, 0.22), Vector3(0, 0.05, 0.22)], 0.010, 0.010, 6)
	b.lathe(Vector3(0, 0.05, 0.22), [Vector2(0.035, 0), Vector2(0.05, 0.015), Vector2(0.03, 0.03)], 10)
	b.use("porcelain", Color(1.7, 1.45, 1.05))
	b.lathe(Vector3(0, 0.08, 0.22), [Vector2(0.03, 0), Vector2(0.075, 0.06), Vector2(0.08, 0.11), Vector2(0.05, 0.16)], 12)
	k.flame(Vector3(0, 0.10, 0.22), 0.06)
	k.lamp(Vector3(0, 0.18, 0.32), energy, range_, Color("ffc27a"), "gas")
	b.xf = keep

## A reading lamp: brass foot, a shade of green glass.
func _green_lamp(p: Vector3, energy: float) -> void:
	b.use("iron", BRASS)
	b.lathe(p, [Vector2(0.09, 0), Vector2(0.085, 0.02), Vector2(0.02, 0.05), Vector2(0.013, 0.10), Vector2(0.013, 0.34), Vector2(0.03, 0.36), Vector2(0, 0.38)], 12)
	b.use("porcelain", GREEN_GLASS)
	b.lathe(p + Vector3(0, 0.33, 0), [Vector2(0.17, 0), Vector2(0.15, 0.06), Vector2(0.09, 0.11), Vector2(0.04, 0.12)], 14)
	b.use("porcelain", Color(1.8, 1.5, 1.0))
	b.lathe(p + Vector3(0, 0.328, 0), [Vector2(0.0, 0.03), Vector2(0.10, 0.02), Vector2(0.165, 0.0)], 14)
	k.lamp(p + Vector3(0, 0.28, 0), energy, 4.5, Color("ffc98a"), "gas")

func _open_book(p: Vector3, yaw: float) -> void:
	var t := Basis(Vector3.UP, yaw)
	b.use("cloth", Color(0.22, 0.09, 0.07))
	b.box(p + Vector3(0, 0.008, 0), Vector3(0.40, 0.012, 0.27), 0.004, t)
	b.use("sack", Color(1.25, 1.16, 0.96))
	for s in [-1.0, 1.0]:
		b.box(p + t * Vector3(s * 0.097, 0.026, 0), Vector3(0.188, 0.022, 0.25), 0.006, t * Basis(Vector3(0, 0, 1), -s * 0.05))
	b.use("sack", Color(0.34, 0.30, 0.26))
	for s in [-1.0, 1.0]:
		for i in 7:
			b.box(p + t * Vector3(s * 0.097, 0.0385 , -0.09 + i * 0.029), Vector3(0.14, 0.001, 0.007), 0.0, t * Basis(Vector3(0, 0, 1), -s * 0.05))

func _papers(p: Vector3, n: int, wide: float) -> void:
	b.use("sack", Color(1.26, 1.18, 0.98))
	for i in n:
		b.box(p + Vector3((k.rng.randf() - 0.5) * wide, 0.002 + i * 0.002, (k.rng.randf() - 0.5) * wide * 0.5), Vector3(0.21, 0.0016, 0.29), 0.0, Basis(Vector3.UP, k.rng.randf_range(-0.7, 0.7)))

## A round flask, a tall one or a glass cylinder with something in it.
func _glassware(p: Vector3, kind: int, c: Color, s: float = 1.0) -> void:
	b.use("porcelain", c)
	match kind % 4:
		0:
			b.lathe(p, [Vector2(0.02 * s, 0), Vector2(0.075 * s, 0.03 * s), Vector2(0.085 * s, 0.08 * s), Vector2(0.06 * s, 0.13 * s), Vector2(0.02 * s, 0.16 * s)], 12)
			b.use("porcelain", Color(0.62, 0.68, 0.68))
			b.lathe(p + Vector3(0, 0.16 * s, 0), [Vector2(0.02 * s, 0), Vector2(0.018 * s, 0.10 * s), Vector2(0.026 * s, 0.11 * s)], 10)
		1:
			b.lathe(p, [Vector2(0.075 * s, 0), Vector2(0.078 * s, 0.01 * s), Vector2(0.035 * s, 0.13 * s)], 12)
			b.use("porcelain", Color(0.62, 0.68, 0.68))
			b.lathe(p + Vector3(0, 0.13 * s, 0), [Vector2(0.035 * s, 0), Vector2(0.020 * s, 0.06 * s), Vector2(0.020 * s, 0.10 * s), Vector2(0.028 * s, 0.11 * s)], 10)
		2:
			b.lathe(p, [Vector2(0.05 * s, 0), Vector2(0.03 * s, 0.015 * s), Vector2(0.03 * s, 0.20 * s)], 10)
			b.use("porcelain", Color(0.62, 0.68, 0.68))
			b.lathe(p + Vector3(0, 0.20 * s, 0), [Vector2(0.03 * s, 0), Vector2(0.03 * s, 0.12 * s), Vector2(0.036 * s, 0.125 * s)], 10)
		3:                                                             # a retort: a belly with a long beak
			b.lathe(p + Vector3(0, 0.02 * s, 0), [Vector2(0, 0), Vector2(0.07 * s, 0.03 * s), Vector2(0.08 * s, 0.08 * s), Vector2(0.05 * s, 0.14 * s), Vector2(0, 0.16 * s)], 12)
			b.use("porcelain", Color(0.62, 0.68, 0.68))
			b.tube([p + Vector3(0, 0.15 * s, 0), p + Vector3(0.10 * s, 0.19 * s, 0), p + Vector3(0.26 * s, 0.13 * s, 0), p + Vector3(0.36 * s, 0.06 * s, 0)], 0.032 * s, 0.011 * s, 8)

## An iron stand with a ring, a flask in it and a small flame under it.
func _burner(p: Vector3, c: Color) -> void:
	b.use("iron", IRON)
	b.box(p + Vector3(0, 0.01, 0), Vector3(0.16, 0.02, 0.12), 0.004)
	b.tube([p + Vector3(-0.06, 0.02, 0), p + Vector3(-0.06, 0.46, 0)], 0.006, 0.006, 6)
	b.tube([p + Vector3(-0.06, 0.20, 0), p + Vector3(0.0, 0.20, 0)], 0.005, 0.005, 5)
	b.use("iron", BRASS)
	b.lathe(p + Vector3(0.03, 0.02, 0), [Vector2(0.035, 0), Vector2(0.03, 0.015), Vector2(0.010, 0.025), Vector2(0.010, 0.10)], 9)
	k.flame(p + Vector3(0.03, 0.12, 0), 0.07)
	_glassware(p + Vector3(0.03, 0.205, 0), 0, c, 0.9)

func _solid_table(x: float, z: float, w: float, d: float, h: float, wood: Color, top: Array = []) -> void:
	b.use("varnish", wood)
	b.box(Vector3(x, h * 0.5 - 0.02, z), Vector3(w - 0.08, h - 0.06, d - 0.10), 0.008)
	var n := maxi(2, int(w / 0.7))
	for s in [-1.0, 1.0]:
		for i in n:
			b.box(Vector3(x - w * 0.5 + 0.06 + (w - 0.12) * (i + 0.5) / n, h * 0.5 - 0.02, z + s * (d * 0.5 - 0.045)), Vector3((w - 0.12) / n - 0.08, h - 0.24, 0.02), 0.010)
	b.use(top[0] if not top.is_empty() else "varnish", top[1] if not top.is_empty() else wood.lightened(0.05))
	b.box(Vector3(x, h - 0.02, z), Vector3(w, 0.045, d), 0.010)
	b.solid(Vector3(x, h * 0.5, z), Vector3(w, h + 0.1, d))

func _coats(p: Vector3, yaw: float, cs: Array) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("varnish", WALNUT)
	b.box(Vector3(0, 0, 0.015), Vector3(0.16 + cs.size() * 0.26, 0.10, 0.03), 0.008)
	for i in cs.size():
		var x: float = (i - (cs.size() - 1) * 0.5) * 0.28
		b.use("iron", BRASS)
		b.tube([Vector3(x, 0, 0.02), Vector3(x, 0.0, 0.09), Vector3(x, 0.04, 0.10)], 0.007, 0.007, 5)
		if cs[i] is Color:
			b.use("cloth", cs[i])
			b.lathe(Vector3(x, -0.98, 0.10), [Vector2(0.20, 0), Vector2(0.17, 0.35), Vector2(0.14, 0.75), Vector2(0.16, 0.86), Vector2(0.05, 0.98), Vector2(0, 1.0)], 9, Basis.from_scale(Vector3(0.85, 1, 0.48)))
	b.xf = keep

# ---------------------------------------------------------------- the public library

func _library() -> void:
	const H := 6.2
	const X := 12.0
	const Z := 10.0
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 6.0, "w": 1.70, "h": 2.9, "k": "front", "paint": Color("4a2a18")},
		{"s": "s", "u": 2.2, "w": 1.5, "y": 1.2, "h": 3.7, "k": "window", "paint": Color("5a4630")},
		{"s": "s", "u": 9.8, "w": 1.5, "y": 1.2, "h": 3.7, "k": "window", "paint": Color("5a4630")}],
		{"up": ["plaster", Color(0.80, 0.74, 0.60)], "low": ["varnish", MAHOGANY], "dado": 1.1, "wood": MAHOGANY, "floor": ["checker", Color(0.90, 0.86, 0.80)], "ceiling": ["limewash", Color(0.86, 0.82, 0.72)], "cornice": Color(0.92, 0.86, 0.70)})
	# books round three walls, twice over one another
	for i in 4:
		k.shelves(Vector3(1.75 + i * 2.84, 0, 0.0), 0.0, 2.74, 2.72, "books", 7, MAHOGANY, 0.32, 0.55)
	for i in 3:
		k.shelves(Vector3(0.0, 0, 1.9 + i * 2.6), PI * 0.5, 2.5, 2.72, "books", 7, MAHOGANY, 0.32, 0.55)
		k.shelves(Vector3(X, 0, 1.9 + i * 2.6), -PI * 0.5, 2.5, 2.72, "books", 7, MAHOGANY, 0.32, 0.55)
	var g := 3.02                                                      # the gallery
	b.use("deck", Color(0.44, 0.32, 0.22))
	for q in [[Vector3(X * 0.5, g, 0.60), Vector3(X, 0.10, 1.20)], [Vector3(0.60, g, 5.0), Vector3(1.20, 0.10, 7.6)], [Vector3(X - 0.60, g, 5.0), Vector3(1.20, 0.10, 7.6)]]:
		b.box(q[0], q[1], 0.01)
		b.solid(q[0], q[1])
	for i in 4:
		k.at(1.75 + i * 2.84, g + 0.05, 0.0)
		k.shelves(Vector3.ZERO, 0.0, 2.74, 2.5, "books", 7, MAHOGANY, 0.30)
	for i in 3:
		b.xf = Transform3D(Basis.IDENTITY, Vector3(0, g + 0.05, 0))
		k.shelves(Vector3(0.0, 0, 1.9 + i * 2.6), PI * 0.5, 2.5, 2.5, "books", 7, MAHOGANY, 0.30)
		k.shelves(Vector3(X, 0, 1.9 + i * 2.6), -PI * 0.5, 2.5, 2.5, "books", 7, MAHOGANY, 0.30)
	b.xf = Transform3D.IDENTITY
	b.use("iron", Color(0.24, 0.24, 0.22))
	for q in [[Vector3(1.2, g, 1.2), Vector3(X - 1.2, g, 1.2)], [Vector3(1.2, g, 1.2), Vector3(1.2, g, 8.8)], [Vector3(X - 1.2, g, 1.2), Vector3(X - 1.2, g, 8.8)]]:
		var ln: float = q[0].distance_to(q[1])
		var n := int(ln / 0.16)
		for i in n + 1:
			b.tube([q[0].lerp(q[1], float(i) / n) + Vector3(0, 0.04, 0), q[0].lerp(q[1], float(i) / n) + Vector3(0, 0.92, 0)], 0.007, 0.007, 4)
		b.use("iron", BRASS)
		b.tube([q[0] + Vector3(0, 0.94, 0), q[1] + Vector3(0, 0.94, 0)], 0.022, 0.022, 7)
		b.use("iron", Color(0.24, 0.24, 0.22))
	for q in [[1.2, 1.2], [X - 1.2, 1.2], [1.2, 5.0], [X - 1.2, 5.0], [1.2, 8.7], [X - 1.2, 8.7]]:
		b.lathe(Vector3(q[0], 0, q[1]), [Vector2(0.10, 0), Vector2(0.10, 0.16), Vector2(0.055, 0.24), Vector2(0.05, 2.62), Vector2(0.10, 2.80), Vector2(0.12, 2.97)], 10)
		b.solid(Vector3(q[0], 1.5, q[1]), Vector3(0.22, 3.0, 0.22))
	# the winding stair up to it, with a chain across: readers are not let up
	var c := Vector3(2.35, 0, 8.55)
	b.lathe(c, [Vector2(0.06, 0), Vector2(0.05, 0.1), Vector2(0.045, 4.05), Vector2(0.08, 4.12), Vector2(0, 4.2)], 9)
	for i in 14:
		var t := 0.35 - i * 0.42
		b.use("iron", Color(0.24, 0.24, 0.22))
		b.box(c + Vector3(cos(t) * 0.42, 0.21 + i * 0.207, sin(t) * 0.42), Vector3(0.78, 0.035, 0.30), 0.004, Basis(Vector3.UP, -t))
		b.tube([c + Vector3(cos(t) * 0.80, 0.21 + i * 0.207, sin(t) * 0.80), c + Vector3(cos(t) * 0.80, 1.08 + i * 0.207, sin(t) * 0.80)], 0.009, 0.009, 5)
		if i > 0:
			b.use("iron", BRASS)
			var u := t + 0.42
			b.tube([c + Vector3(cos(u) * 0.80, 0.87 + i * 0.207, sin(u) * 0.80), c + Vector3(cos(t) * 0.80, 1.08 + i * 0.207, sin(t) * 0.80)], 0.016, 0.016, 6)
	b.solid(c + Vector3(0, 1.0, 0), Vector3(1.5, 2.0, 1.5))
	# two long tables, a lamp for every two readers
	for z in [3.35, 5.75]:
		_table(6.0, z, 5.6, 1.1, 0.77, MAHOGANY)
		for i in 3:
			_green_lamp(Vector3(4.1 + i * 1.9, 0.77, z), 0.75)
		for i in 4:
			for s in [-1.0, 1.0]:
				_chair(3.75 + i * 1.5, z + s * 0.92, 0.0 if s < 0.0 else PI, MAHOGANY, Color(0.10, 0.20, 0.15))
	for q in [[3.7, 3.12, 0.1], [5.3, 3.62, 3.3], [8.2, 3.10, -0.2], [6.8, 5.50, 0.2], [3.9, 6.0, 3.0]]:
		_open_book(Vector3(q[0], 0.77, q[1]), q[2])
	for q in [[4.6, 5.62, 3], [7.5, 5.95, 2], [6.7, 3.60, 2]]:
		for i in q[2]:
			b.prop("Book_Stack_2" if i % 2 else "Book_Stack_1", Vector3(q[0], 0.77 + i * 0.165, q[1]), i * 0.7, 0.9)
	# the desk by the door
	_solid_table(9.35, 7.75, 1.9, 0.7, 1.02, MAHOGANY)
	_green_lamp(Vector3(9.95, 1.02, 7.75), 0.8)
	_open_book(Vector3(9.25, 1.02, 7.80), 0.1)
	b.use("iron", BRASS)
	b.lathe(Vector3(8.72, 1.02, 7.72), [Vector2(0.05, 0), Vector2(0.05, 0.01), Vector2(0.045, 0.04), Vector2(0.01, 0.06), Vector2(0.012, 0.08), Vector2(0, 0.085)], 12)
	for i in 4:                                                        # little drawers of cards
		for j in 3:
			b.use("varnish", MAHOGANY.lightened(0.08))
			b.box(Vector3(10.75, 0.95 + j * 0.17, 8.3 + i * 0.24), Vector3(0.36, 0.15, 0.22), 0.006)
			b.use("iron", BRASS)
			b.box(Vector3(10.56, 0.95 + j * 0.17, 8.3 + i * 0.24), Vector3(0.012, 0.05, 0.08), 0.003)
	b.use("varnish", MAHOGANY)
	b.box(Vector3(10.75, 0.43, 8.66), Vector3(0.42, 0.86, 1.02), 0.01)
	b.solid(Vector3(10.75, 0.7, 8.66), Vector3(0.45, 1.5, 1.05))
	_globe(8.95, 9.2)
	b.use("varnish", PINE)                                             # a ladder on wheels
	for s in [-0.2, 0.2]:
		b.box(Vector3(9.3 + s, 1.36, 0.72), Vector3(0.045, 2.75, 0.05), 0.006, Basis(Vector3(1, 0, 0), -0.17))
	for i in 8:
		b.box(Vector3(9.3, 0.28 + i * 0.32, 0.90 - i * 0.055), Vector3(0.40, 0.03, 0.05), 0.004)
	b.solid(Vector3(9.3, 1.0, 0.72), Vector3(0.5, 2.0, 0.6))
	_bracket(Vector3(1.26, 2.30, 5.0), PI * 0.5, 0.8, 6.0)
	_bracket(Vector3(X - 1.26, 2.30, 5.0), -PI * 0.5, 0.8, 6.0)
	_hanging(6.0, H, 4.55, 2.2, 1.7, 9.0)
	k.rug(6.0, 8.15, 2.3, 1.5, 0.0, "rug_green")
	_outlook(6.0, 10.2, 0.9)
	_way_out(6.0, Z)
	a.spot("p0", 9.35, 8.45, PI)
	for i in 4:
		a.spot("s%d" % i, 3.75 + i * 1.5, 3.35 - 0.92, 0.0)
		a.spot("s%d" % (i + 4), 3.75 + i * 1.5, 5.75 + 0.92, PI)
	a.spot("p1", 7.6, 1.55, PI)
	a.spot("p2", 1.05, 5.9, -PI * 0.5)
	a.use("lib_book", 10.4, 4.5, "read", 1.0, 1.35, Vector3(11.6, 1.35, 4.5))
	a.use("lib_stair", 3.35, 8.2, "look", 0.8, 1.3, Vector3(2.6, 1.35, 8.4))
	_inside(Vector2(X, Z), H, {"ambient": Color("948a76"), "amb": 0.50, "amb_night": 0.40, "exposure": 1.14})

# ---------------------------------------------------------------- the chemical institute

func _institute() -> void:
	const H := 3.9
	const X := 10.0
	const Z := 7.6
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 5.0, "w": 1.10, "h": 2.45, "k": "front", "paint": Color("20343a")},
		{"s": "s", "u": 2.0, "w": 1.5, "y": 1.05, "h": 2.25, "k": "window", "paint": Color("c9c2ae")},
		{"s": "s", "u": 8.0, "w": 1.5, "y": 1.05, "h": 2.25, "k": "window", "paint": Color("c9c2ae")},
		{"s": "e", "u": 1.2, "w": 0.95, "h": 2.15, "k": "door"}],
		{"up": ["limewash", Color(0.76, 0.76, 0.66)], "low": ["porcelain", Color(0.70, 0.74, 0.66)], "dado": 1.35, "wood": PINE, "floor": ["flagstone", Color(0.82, 0.78, 0.72)], "ceiling": ["limewash", Color(0.80, 0.77, 0.68)]})
	for z in [2.45, 4.75]:                                             # two benches with stone tops
		_solid_table(4.7, z, 6.2, 1.0, 0.92, PINE, ["slate", Color(0.62, 0.62, 0.62)])
		b.use("varnish", PINE)                                          # a rack of bottles along the middle
		for x in [1.9, 3.7, 5.5, 7.3]:
			b.box(Vector3(x, 1.24, z), Vector3(0.04, 0.60, 0.20), 0.004)
		for y in [1.22, 1.53]:
			b.box(Vector3(4.6, y, z), Vector3(5.45, 0.025, 0.20), 0.004)
			_row_of_phials(Vector3(1.95, y + 0.013, z), Vector3(7.25, y + 0.013, z), 1.05)
	var cs := [Color(0.10, 0.30, 0.42), Color(0.52, 0.32, 0.06), Color(0.10, 0.34, 0.16), Color(0.46, 0.06, 0.05), Color(0.44, 0.46, 0.40), Color(0.30, 0.10, 0.34)]
	for i in 15:
		var z: float = [2.45, 4.75][i % 2] + (0.32 if i % 4 < 2 else -0.32)
		var x := 1.9 + (i * 0.413)
		if i % 5 == 2:
			_burner(Vector3(x, 0.922, z), cs[i % 6])
			if i in [2, 12]:
				k.lamp(Vector3(x + 0.03, 1.18, z), 0.55, 3.0, Color("7fb4ff"), "gas")
		else:
			_glassware(Vector3(x, 0.922, z), i * 3 + i / 4, cs[(i * 5) % 6], 0.95 + 0.1 * (i % 3))
	_microscope(Vector3(7.35, 0.922, 4.98), PI + 0.3)
	_scales(Vector3(6.6, 0.922, 2.12))
	_papers(Vector3(7.25, 0.922, 2.75), 5, 0.4)
	_open_book(Vector3(2.2, 0.922, 5.05), PI)
	# the blackboard: what somebody has been working out for days
	b.use("varnish", PINE.darkened(0.2))
	b.box(Vector3(3.2, 1.95, 0.03), Vector3(3.5, 1.55, 0.05), 0.01)
	b.use("slate", Color(0.20, 0.24, 0.23))
	b.box(Vector3(3.2, 1.95, 0.05), Vector3(3.32, 1.38, 0.03), 0.0)
	b.use("limewash", Color(0.86, 0.88, 0.84))
	for i in 9:                                                        # chalk
		var w := 0.5 + 0.9 * absf(sin(i * 2.3))
		for j in 12:
			if (i * 7 + j * 5) % 4 == 0:
				continue
			b.box(Vector3(1.85 + j * w / 12.0 + (1.35 if i % 2 else 0.0), 2.50 - i * 0.135 + 0.012 * sin(j * 3.1 + i), 0.068), Vector3(w / 20.0, 0.030 + 0.022 * absf(sin(j * 1.9 + i)), 0.003), 0.0, Basis(Vector3(0, 0, 1), 0.5 * sin(j * 2.7)))
	for i in 6:                                                        # a ring of six, drawn over and over
		var t := TAU * i / 6.0
		b.box(Vector3(4.25 + cos(t) * 0.17, 1.72 + sin(t) * 0.17, 0.068), Vector3(0.20, 0.012, 0.003), 0.0, Basis(Vector3(0, 0, 1), t + PI * 0.5))
	b.use("varnish", PINE)
	b.box(Vector3(3.2, 1.21, 0.10), Vector3(3.4, 0.03, 0.12), 0.004)
	# the cupboard with its own chimney, where the bad smells are made
	b.use("varnish", PINE.darkened(0.15))
	b.box(Vector3(7.6, 0.45, 0.42), Vector3(1.9, 0.90, 0.80), 0.01)
	b.box(Vector3(7.6, 2.75, 0.42), Vector3(1.9, 0.50, 0.80), 0.01)
	for s in [-0.92, 0.92]:
		b.box(Vector3(7.6 + s, 1.70, 0.42), Vector3(0.06, 1.62, 0.80), 0.006)
	b.use("limewash", Color(0.42, 0.44, 0.38))
	b.box(Vector3(7.6, 1.70, 0.05), Vector3(1.8, 1.60, 0.04), 0.0)
	b.use("iron", Color(0.34, 0.33, 0.32))
	b.tube([Vector3(7.6, 3.0, 0.42), Vector3(7.6, H, 0.42)], 0.15, 0.15, 12)
	b.use("varnish", PINE)
	for y in [1.62, 2.44]:
		b.box(Vector3(7.6, y, 0.80), Vector3(1.8, 0.05, 0.04), 0.006)
	_burner(Vector3(7.3, 0.92, 0.45), Color(0.28, 0.44, 0.08))
	_glassware(Vector3(7.95, 0.92, 0.45), 3, Color(0.52, 0.20, 0.04), 1.1)
	k.lamp(Vector3(7.6, 1.5, 0.60), 0.6, 3.2, Color("a8e070"), "gas")
	b.solid(Vector3(7.6, 1.5, 0.42), Vector3(1.95, 3.0, 0.84))
	k.shelves(Vector3(0.0, 0, 2.2), PI * 0.5, 2.6, 2.7, "bottles", 6, PINE, 0.30, 0.6)
	k.shelves(Vector3(0.0, 0, 5.2), PI * 0.5, 2.6, 2.7, "jars", 6, PINE, 0.32, 0.6)
	k.shelves(Vector3(X, 0, 4.0), -PI * 0.5, 2.6, 2.7, "books", 7, PINE, 0.30)
	b.use("porcelain", Color(0.84, 0.82, 0.76))                       # a stone sink and its tap
	b.box(Vector3(9.55, 0.80, 6.5), Vector3(0.62, 0.24, 1.1), 0.03)
	b.use("cloth", Color(0.25, 0.25, 0.24))
	b.box(Vector3(9.55, 0.915, 6.5), Vector3(0.48, 0.012, 0.94), 0.0)
	b.use("iron", BRASS)
	b.tube([Vector3(9.95, 1.18, 6.5), Vector3(9.70, 1.18, 6.5), Vector3(9.64, 1.10, 6.5)], 0.016, 0.014, 7)
	b.solid(Vector3(9.55, 0.6, 6.5), Vector3(0.7, 1.2, 1.15))
	_coats(Vector3(0.0, 1.85, 6.95), PI * 0.5, [Color(0.86, 0.84, 0.76), Color(0.84, 0.80, 0.70)])
	for q in [[3.2, 1.45, 0.0], [6.4, 3.75, PI], [2.8, 5.85, PI]]:
		b.prop("Stool", Vector3(q[0], 0, q[1]), q[0], 0.95)
		b.solid(Vector3(q[0], 0.3, q[1]), Vector3(0.4, 0.6, 0.4))
	_hanging(2.8, H, 3.6, 0.9, 1.15, 7.0)
	_hanging(6.9, H, 3.6, 0.9, 1.15, 7.0)
	_outlook(5.0, 7.8, 0.32)
	_way_out(5.0, Z)
	a.spot("p0", 5.1, 1.35, PI)
	a.spot("p1", 6.4, 5.62, PI)
	a.spot("p2", 3.5, 3.55, 0.0)
	a.spot("p3", 2.45, 0.95, PI)
	a.use("ins_board", 4.0, 0.95, "read", 1.0, 1.8, Vector3(3.6, 1.95, 0.1))
	_inside(Vector2(X, Z), H, {"ambient": Color("929a8c"), "amb": 0.52, "mist": 0.055, "exposure": 1.10})

# ---------------------------------------------------------------- the sanatorium: the long ward

func _sanatorium() -> void:
	const H := 4.2
	const X := 14.0
	const Z := 7.2
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 7.0, "w": 1.30, "h": 2.6, "k": "front", "paint": Color("3a5a58")},
		{"s": "s", "u": 1.9, "w": 1.35, "y": 0.95, "h": 2.5, "k": "window", "paint": Color("e6e0d0")},
		{"s": "s", "u": 4.6, "w": 1.35, "y": 0.95, "h": 2.5, "k": "window", "paint": Color("e6e0d0")},
		{"s": "s", "u": 9.4, "w": 1.35, "y": 0.95, "h": 2.5, "k": "window", "paint": Color("e6e0d0")},
		{"s": "s", "u": 12.1, "w": 1.35, "y": 0.95, "h": 2.5, "k": "window", "paint": Color("e6e0d0")},
		{"s": "e", "u": 5.2, "w": 1.05, "h": 2.25, "k": "door"}],
		{"up": ["limewash", Color(0.86, 0.88, 0.84)], "low": ["porcelain", Color(0.60, 0.72, 0.68)], "dado": 1.45, "wood": Color(0.70, 0.72, 0.66), "floor": ["deck", Color(0.62, 0.55, 0.46)], "ceiling": ["limewash", Color(0.90, 0.90, 0.86)]})
	var white := Color(0.80, 0.80, 0.78)
	for i in 6:                                                        # six beds along the north wall
		var x := 1.35 + i * 2.25
		_iron_bed(x, 1.06, 0.0, [Color(0.46, 0.54, 0.62), Color(0.62, 0.36, 0.32)][i % 2], i != 3, white)
		b.use("limewash", Color(0.80, 0.78, 0.72))                      # a little cupboard, a glass, a card on a nail
		b.box(Vector3(x + 0.80, 0.36, 0.30), Vector3(0.40, 0.72, 0.38), 0.012)
		b.solid(Vector3(x + 0.80, 0.4, 0.30), Vector3(0.42, 0.8, 0.40))
		b.use("porcelain", Color(0.70, 0.76, 0.76))
		b.lathe(Vector3(x + 0.72, 0.725, 0.30), [Vector2(0.026, 0), Vector2(0.034, 0.10)], 9)
		_phial(Vector3(x + 0.88, 0.725, 0.26), 0.8, BLUE[(i * 2 + 1) % 5])
		b.use("sack", Color(1.3, 1.24, 1.08))
		b.box(Vector3(x, 1.62, 0.012), Vector3(0.24, 0.32, 0.006), 0.0)
		b.use("sack", Color(0.3, 0.28, 0.3))
		for j in 5:
			b.box(Vector3(x - 0.02 * (j % 2), 1.72 - j * 0.045, 0.017), Vector3(0.16, 0.007, 0.002), 0.0)
	for i in 3:                                                        # curtains on rails between some of them
		var x := 2.62 + i * 4.5
		b.use("iron", white)
		b.tube([Vector3(x, 2.25, 0.05), Vector3(x, 2.25, 2.25)], 0.012, 0.012, 6)
		b.tube([Vector3(x, 2.25, 2.25), Vector3(x, H, 2.25)], 0.008, 0.008, 5)
		b.use("cloth", Color(0.86, 0.86, 0.80))
		for j in 9:
			b.box(Vector3(x + 0.035 * (1 if j % 2 else -1), 1.32, 0.18 + j * 0.10), Vector3(0.05, 1.80, 0.11), 0.018, Basis(Vector3.UP, 0.5 * (1 if j % 2 else -1)))
	# the nurse's table, the stove, a chair on wheels, a screen
	_table(10.6, 5.55, 1.5, 0.75, 0.76, Color(0.62, 0.58, 0.48))
	k.oil_lamp(Vector3(11.1, 0.76, 5.45), 1.0, 6.5)
	_open_book(Vector3(10.45, 0.76, 5.60), PI + 0.1)
	_scales(Vector3(10.05, 0.76, 5.42))
	_chair(10.6, 6.22, PI, Color(0.62, 0.58, 0.48), Color(0.30, 0.40, 0.40))
	_stove(5.6, 4.35, PI, H)
	k.fire(Vector3(5.6, 0.30, 4.12), 0.5, true)
	b.use("iron", white)
	for s in [-0.30, 0.30]:                                            # the wheels of the chair
		b.lathe(Vector3(3.1 + s, 0.34, 5.6), [Vector2(0.30, -0.012), Vector2(0.33, -0.012), Vector2(0.33, 0.012), Vector2(0.30, 0.012), Vector2(0.30, -0.012)], 18, Basis(Vector3(0, 0, 1), PI * 0.5))
		for i in 6:
			b.tube([Vector3(3.1 + s, 0.34, 5.6), Vector3(3.1 + s, 0.34 + cos(TAU * i / 6.0) * 0.30, 5.6 + sin(TAU * i / 6.0) * 0.30)], 0.005, 0.005, 4)
	b.use("deck", Color(0.62, 0.48, 0.32))
	b.box(Vector3(3.1, 0.50, 5.62), Vector3(0.50, 0.05, 0.50), 0.012)
	b.box(Vector3(3.1, 0.86, 5.86), Vector3(0.50, 0.72, 0.04), 0.012, Basis(Vector3(1, 0, 0), 0.12))
	b.use("cloth", Color(0.48, 0.28, 0.24))
	b.box(Vector3(3.1, 0.55, 5.58), Vector3(0.48, 0.05, 0.46), 0.02)
	b.solid(Vector3(3.1, 0.5, 5.65), Vector3(0.72, 1.0, 0.75))
	k.shelves(Vector3(X, 0, 2.2), -PI * 0.5, 2.2, 2.2, "bottles", 5, Color(0.66, 0.66, 0.60), 0.28, 0.6)
	b.use("limewash", Color(0.84, 0.82, 0.76))                         # linen, folded
	b.box(Vector3(0.36, 0.55, 3.9), Vector3(0.62, 1.10, 1.5), 0.012)
	for i in 8:
		b.use("cloth", [Color(0.90, 0.88, 0.82), Color(0.84, 0.86, 0.86)][i % 2])
		b.box(Vector3(0.36, 1.13 + 0.055 * (i % 4), 3.52 + 0.72 * (i / 4)), Vector3(0.46, 0.05, 0.56), 0.02)
	b.solid(Vector3(0.36, 0.7, 3.9), Vector3(0.66, 1.4, 1.55))
	b.prop("Bucket_Metal", Vector3(8.6, 0, 6.7), 0.3)
	k.picture(Vector3(0.0, 2.5, 5.9), 0.9, 0.62, PI * 0.5, 1)
	for x in [2.8, 7.2, 11.4]:
		_hanging(x, H, 3.3, 1.1, 0.95, 7.0, x > 7.0 and x < 8.0)
	_outlook(7.0, 7.4, 0.48)
	_way_out(7.0, Z)
	a.spot("p0", 9.35, 4.4, -PI * 0.5)
	a.spot("p1", 6.9, 2.45, PI)
	a.spot("s0", 10.6, 6.22, PI)
	for i in 6:
		a.spot("bed%d" % i, 1.35 + i * 2.25, 1.06, 0.0)
	a.spot("s1", 3.1, 5.62, 0.0, 0.05)
	a.use("ward_card", 8.1, 2.45, "read", 0.9, 1.5, Vector3(8.1, 1.62, 0.1))
	_inside(Vector2(X, Z), H, {"ambient": Color("a8b0a8"), "amb": 0.56, "ambient_night": Color("454a4c"), "amb_night": 0.46, "exposure": 1.04, "mist": 0.02})

# ---------------------------------------------------------------- the cotton mill: one of its five floors

func _mill() -> void:
	const H := 4.3
	const X := 18.0
	const Z := 9.0
	var feats: Array = [{"s": "s", "u": 15.6, "w": 1.16, "h": 2.45, "k": "front", "paint": Color("23424a")}, {"s": "w", "u": 6.9, "w": 1.1, "h": 2.2, "k": "door"}]
	for i in 6:
		feats.append({"s": "n", "u": 1.6 + i * 2.96, "w": 1.55, "y": 1.35, "h": 2.3, "k": "window", "paint": Color("3a3e40")})
	for i in 4:
		feats.append({"s": "s", "u": 1.8 + i * 3.2, "w": 1.55, "y": 1.35, "h": 2.3, "k": "window", "paint": Color("3a3e40")})
	_room([0.0, 0.0, X, Z], H, feats, {"up": ["limewash", Color(0.74, 0.74, 0.70)], "low": ["brick_red", Color(0.70, 0.62, 0.60)], "dado": 1.2, "skirt": 0.0, "wood": Color(0.36, 0.34, 0.30), "floor": ["floor", Color(0.52, 0.44, 0.36)], "ceiling": ["deck", Color(0.50, 0.44, 0.36)]})
	b.use("varnish", Color(0.32, 0.24, 0.17))
	for i in 6:
		b.box(Vector3(1.5 + i * 3.0, H - 0.14, Z * 0.5), Vector3(0.24, 0.28, Z), 0.02)
	for i in 5:                                                        # columns of iron, and on them the shaft that drives it all
		var x := 3.0 + i * 3.0
		b.use("iron", Color(0.30, 0.36, 0.34))
		b.lathe(Vector3(x, 0, 4.5), [Vector2(0.13, 0), Vector2(0.13, 0.14), Vector2(0.085, 0.22), Vector2(0.075, 3.6), Vector2(0.13, 3.85), Vector2(0.17, H)], 10)
		b.solid(Vector3(x, 1.5, 4.5), Vector3(0.28, 3.0, 0.28))
		b.box(Vector3(x, 3.42, 4.5), Vector3(0.10, 0.16, 1.5), 0.01)
	for z in [3.85, 5.15]:
		b.use("iron", Color(0.52, 0.52, 0.54))
		b.tube([Vector3(0.3, 3.42, z), Vector3(X - 0.3, 3.42, z)], 0.035, 0.035, 9)
	for row in 2:
		for i in 5:
			_loom(3.35 + i * 2.75, [2.35, 6.60][row], row, i)
	# bales, baskets of bobbins, a clock nobody may touch
	for q in [[0.75, 0.42, 1.0], [0.75, 1.22, 1.05], [0.78, 0.42, 2.1]]:
		b.use("sack", Color(0.92, 0.86, 0.74))
		b.box(Vector3(q[0], q[1], q[2]), Vector3(0.80, 0.78, 0.98), 0.09, Basis(Vector3.UP, q[2] * 0.06))
		b.use("iron", Color(0.40, 0.36, 0.32))
		for s in [-0.3, 0.3]:
			b.box(Vector3(q[0], q[1], q[2] + s), Vector3(0.82, 0.80, 0.04), 0.0, Basis(Vector3.UP, q[2] * 0.06))
	b.solid(Vector3(0.78, 0.8, 1.55), Vector3(0.95, 1.6, 2.1))
	for q in [[16.9, 1.2], [17.1, 4.4]]:
		b.use("sack", Color(0.72, 0.56, 0.36))
		b.lathe(Vector3(q[0], 0, q[1]), [Vector2(0.26, 0), Vector2(0.34, 0.5), Vector2(0.36, 0.52), Vector2(0.30, 0.50), Vector2(0.28, 0.40)], 12)
		for i in 9:
			b.use("cloth", [Color(0.92, 0.90, 0.84), Color(0.30, 0.38, 0.58), Color(0.62, 0.22, 0.18)][i % 3])
			b.lathe(Vector3(q[0] + 0.17 * cos(i * 2.2), 0.46, q[1] + 0.17 * sin(i * 2.2)), [Vector2(0.03, 0), Vector2(0.045, 0.03), Vector2(0.02, 0.15), Vector2(0, 0.17)], 7, Basis(Vector3(1, 0, 0), 0.7 * sin(i * 1.3)))
		b.solid(Vector3(q[0], 0.3, q[1]), Vector3(0.72, 0.6, 0.72))
	b.use("porcelain", Color(0.90, 0.88, 0.80))
	b.lathe(Vector3(X - 0.02, 2.9, 4.5), [Vector2(0.30, 0), Vector2(0, 0.012)], 22, Basis(Vector3(0, 0, 1), PI * 0.5))
	b.use("iron", Color(0.12, 0.12, 0.13))
	b.box(Vector3(X - 0.045, 3.0, 4.5), Vector3(0.004, 0.22, 0.014), 0.0)
	b.box(Vector3(X - 0.045, 2.88, 4.43), Vector3(0.004, 0.016, 0.16), 0.0)
	b.use("cloth", Color(0.95, 0.94, 0.90))                            # what floats down all day long
	for i in 60:
		b.lathe(Vector3(k.rng.randf_range(0.6, X - 0.6), 0.004, k.rng.randf_range(0.6, Z - 0.6)), [Vector2(k.rng.randf_range(0.02, 0.07), 0), Vector2(0, 0.018)], 6)
	for x in [4.5, 10.5, 15.6]:
		_hanging(x, H, 4.5, 0.9, 1.0, 7.5, x == 10.5)
	_outlook(2.4, 9.2, 3.2)
	_way_out(2.4, Z)
	a.spot("p0", 3.35, 3.55, PI)
	a.spot("p1", 8.85, 3.55, PI)
	a.spot("p2", 6.10, 5.42, 0.0)
	a.spot("p3", 14.35, 3.55, PI)
	a.spot("p4", 14.35, 5.42, 0.0)
	a.spot("p5", 1.7, 4.4, PI * 0.5)
	a.use("mill_loom", 6.1, 3.65, "look", 0.9, 1.3, Vector3(6.1, 1.05, 2.9))
	_inside(Vector2(X, Z), H, {"ambient": Color("9a9a90"), "amb": 0.52, "dust": 2.2, "mist": 0.06, "exposure": 1.08})

## A power loom: cast-iron sides, a beam of thread, the cloth that comes out in front.
func _loom(x: float, z: float, row: int, i: int) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, 0.0 if row == 0 else PI), Vector3(x, 0, z))
	var gr := Color(0.22, 0.30, 0.27)
	for s in [-1.0, 1.0]:
		b.use("iron", gr)
		b.box(Vector3(s * 0.92, 0.60, 0), Vector3(0.08, 0.10, 1.30), 0.012)
		b.box(Vector3(s * 0.92, 0.95, -0.1), Vector3(0.08, 0.10, 1.05), 0.012)
		for q in [-0.56, 0.0, 0.56]:
			b.tube([Vector3(s * 0.92, 0.0, q * 1.08), Vector3(s * 0.92, 0.62, q * 0.9), Vector3(s * 0.92, 1.0, q * 0.7)], 0.042, 0.034, 6)
		b.tube([Vector3(s * 0.92, 0.95, 0.05), Vector3(s * 0.92, 1.62, 0.0)], 0.036, 0.03, 6)
		b.lathe(Vector3(s * 1.02, 0.55, -0.34), [Vector2(0.24, -0.02), Vector2(0.29, -0.02), Vector2(0.29, 0.02), Vector2(0.24, 0.02), Vector2(0.24, -0.02)], 16, Basis(Vector3(0, 0, 1), PI * 0.5))
		for j in 5:
			b.tube([Vector3(s * 1.02, 0.55, -0.34), Vector3(s * 1.02, 0.55 + cos(TAU * j / 5.0) * 0.25, -0.34 + sin(TAU * j / 5.0) * 0.25)], 0.014, 0.012, 5)
	b.box(Vector3(0, 1.64, 0.0), Vector3(1.92, 0.10, 0.09), 0.012)
	b.use("varnish", PINE)
	for q in [[0.30, 0.62, 0.05], [0.98, 0.58, 0.05], [0.96, 0.06, 0.07]]:
		b.box(Vector3(0, q[0], q[1]), Vector3(1.76, q[2] * 1.6, q[2] * 1.6), 0.012)
	var c: Color = [Color(0.92, 0.90, 0.84), Color(0.40, 0.48, 0.66), Color(0.90, 0.86, 0.74), Color(0.66, 0.30, 0.26), Color(0.92, 0.90, 0.84)][(i + row * 2) % 5]
	b.use("cloth", c.darkened(0.04))                                   # the thread on its beam, the web, the cloth on its roller
	b.lathe(Vector3(-0.80, 0.62, -0.56), [Vector2(0.17, 0), Vector2(0.17, 1.60)], 14, Basis(Vector3(0, 0, 1), -PI * 0.5))
	b.lathe(Vector3(-0.80, 0.42, 0.50), [Vector2(0.10, 0), Vector2(0.10, 1.60)], 12, Basis(Vector3(0, 0, 1), -PI * 0.5))
	b.quad(Vector3(-0.80, 0.985, 0.60), Vector3(0.80, 0.985, 0.60), Vector3(0.80, 1.00, 0.08), Vector3(-0.80, 1.00, 0.08))
	b.quad(Vector3(-0.80, 0.50, 0.585), Vector3(0.80, 0.50, 0.585), Vector3(0.80, 0.985, 0.62), Vector3(-0.80, 0.985, 0.62))
	b.use("cloth", c)
	for j in 40:
		var u := -0.79 + j * 0.0405
		b.box(Vector3(u, 0.90 + 0.05 * (1 if j % 2 else -1), -0.24), Vector3(0.005, 0.006, 0.66), 0.0, Basis(Vector3(1, 0, 0), -0.26 + 0.10 * (1 if j % 2 else -1)))
	b.use("varnish", Color(0.52, 0.38, 0.22))                          # two frames of heddles
	for q in [[0.0, 0.05], [-0.07, -0.05]]:
		b.box(Vector3(0, 1.30 + q[1], q[0]), Vector3(1.66, 0.035, 0.022), 0.004)
		b.box(Vector3(0, 0.76 + q[1], q[0]), Vector3(1.66, 0.035, 0.022), 0.004)
		b.use("iron", Color(0.55, 0.55, 0.57))
		for j in 28:
			b.box(Vector3(-0.80 + j * 0.0593, 1.03 + q[1], q[0]), Vector3(0.003, 0.52, 0.003), 0.0)
		b.use("varnish", Color(0.52, 0.38, 0.22))
	b.use("cloth", Color(0.24, 0.16, 0.11))                            # the belt up to the shaft
	var up := Vector3(-1.02, 3.42, 1.50)
	for s in [-1.0, 1.0]:
		b.box((Vector3(-1.02, 0.55, -0.34) + up) * 0.5 + Vector3(0, 0, s * 0.22), Vector3(0.07, Vector2(2.87, 1.84).length(), 0.008), 0.0, Basis(Vector3(1, 0, 0), atan2(1.84, 2.87)))
	b.use("varnish", PINE)
	b.lathe(up + Vector3(-0.06, 0, 0), [Vector2(0.0, 0), Vector2(0.23, 0.0), Vector2(0.23, 0.12), Vector2(0, 0.12)], 16, Basis(Vector3(0, 0, 1), -PI * 0.5))
	b.solid(Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 1.35))
	b.xf = keep

# ---------------------------------------------------------------- the hunters' two beds

func _hunter_home() -> void:
	const H := 2.9
	const X := 6.4
	const Z := 6.0
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 4.9, "w": 1.02, "h": 2.3, "k": "front", "paint": Color("23262a")},
		{"s": "s", "u": 2.1, "w": 1.15, "y": 0.85, "h": 1.6, "k": "window", "paint": Color("4a4a46")}],
		{"up": ["limewash", Color(0.62, 0.60, 0.54)], "low": ["varnish", Color(0.20, 0.16, 0.13)], "dado": 1.0, "wood": DARKWOOD, "floor": ["floor", Color(0.56, 0.48, 0.42)], "ceiling": ["limewash", Color(0.64, 0.60, 0.52)]})
	# two beds. One is slept in. The other has been made with great care.
	_iron_bed(0.80, 1.12, 0.0, Color(0.30, 0.32, 0.30), false)
	_iron_bed(2.75, 1.12, 0.0, Color(0.42, 0.14, 0.12), true)
	b.use("cloth", Color(0.16, 0.15, 0.15))                            # on it a folded coat, a pair of gloves, a razor
	b.box(Vector3(2.75, 0.575, 0.55), Vector3(0.52, 0.09, 0.40), 0.03)
	b.use("cloth", Color(0.30, 0.20, 0.13))
	b.box(Vector3(2.66, 0.635, 0.50), Vector3(0.10, 0.03, 0.22), 0.012, Basis(Vector3.UP, 0.3))
	b.box(Vector3(2.82, 0.635, 0.52), Vector3(0.10, 0.03, 0.22), 0.012, Basis(Vector3.UP, -0.2))
	_nightstand(1.78, 0.42)
	b.prop("CandleStick", Vector3(1.78, 0.62, 0.42), 0.4, 0.95)
	k.flame(Vector3(1.78, 0.775, 0.42), 0.05)
	k.lamp(Vector3(1.78, 0.95, 0.50), 0.5, 3.6, Color("ffa54e"), "candle")
	# the wall of the city: a plan, pins, red thread
	b.use("sack", Color(1.05, 0.95, 0.72))
	b.box(Vector3(4.72, 1.75, 0.012), Vector3(1.75, 1.25, 0.006), 0.0)
	b.use("sack", Color(0.52, 0.44, 0.32))
	for i in 7:
		b.box(Vector3(4.72, 1.24 + i * 0.17, 0.017), Vector3(1.62, 0.022 if i % 3 == 0 else 0.010, 0.002), 0.0, Basis(Vector3(0, 0, 1), 0.05 * sin(i * 2.0)))
		b.box(Vector3(4.02 + i * 0.235, 1.75, 0.017), Vector3(0.010, 1.12, 0.002), 0.0, Basis(Vector3(0, 0, 1), 0.06 * sin(i * 3.0)))
	b.use("cloth", Color(0.25, 0.42, 0.50))
	b.box(Vector3(4.60, 1.42, 0.019), Vector3(1.66, 0.075, 0.002), 0.0, Basis(Vector3(0, 0, 1), 0.10))
	var pins := [Vector2(4.10, 2.10), Vector2(4.42, 1.72), Vector2(4.86, 1.93), Vector2(5.22, 2.18), Vector2(5.30, 1.52), Vector2(4.68, 1.38)]
	b.use("cloth", Color(0.62, 0.04, 0.03))
	for i in pins.size() - 1:
		b.tube([Vector3(pins[i].x, pins[i].y, 0.036), Vector3(pins[i + 1].x, pins[i + 1].y, 0.036)], 0.0035, 0.0035, 4)
	for p in pins:
		b.use("iron", Color(0.80, 0.80, 0.84))
		b.lathe(Vector3(p.x, p.y, 0.015), [Vector2(0.004, 0), Vector2(0.004, 0.02), Vector2(0.012, 0.024), Vector2(0, 0.034)], 7, Basis(Vector3(1, 0, 0), PI * 0.5))
	for q in [[3.62, 2.30, 0.1], [5.86, 2.14, -0.08], [5.82, 1.62, 0.06], [3.60, 1.62, -0.05]]:
		b.use("sack", Color(1.18, 1.10, 0.92))
		b.box(Vector3(q[0], q[1], 0.014), Vector3(0.24, 0.32, 0.004), 0.0, Basis(Vector3(0, 0, 1), q[2]))
		b.use("sack", Color(0.32, 0.28, 0.25))
		for i in 6:
			b.box(Vector3(q[0], q[1] + 0.11 - i * 0.042, 0.018), Vector3(0.17, 0.006, 0.002), 0.0, Basis(Vector3(0, 0, 1), q[2]))
	# the bench under it: bullets of silver, stakes, a crossbow, a book of names
	_table(4.72, 0.52, 2.2, 0.72, 0.84, DARKWOOD, 0.0, 3)
	k.oil_lamp(Vector3(5.52, 0.84, 0.36), 1.0, 6.0)
	b.use("iron", Color(0.95, 0.95, 1.0))
	for i in 9:
		b.lathe(Vector3(4.92 + 0.045 * (i % 5), 0.84, 0.62 + 0.05 * (i / 5)), [Vector2(0.011, 0), Vector2(0.011, 0.018), Vector2(0.007, 0.030), Vector2(0, 0.036)], 7)
	b.use("deck", Color(0.62, 0.48, 0.32))
	for i in 5:
		b.lathe(Vector3(4.02 + 0.02 * i, 0.865 + 0.03 * (i % 2), 0.42 + i * 0.055), [Vector2(0.020, 0), Vector2(0.020, 0.26), Vector2(0, 0.36)], 6, Basis(Vector3(0, 0, 1), -PI * 0.5) * Basis(Vector3(1, 0, 0), 0.05 * i))
	_open_book(Vector3(4.55, 0.84, 0.62), 0.12)
	b.use("varnish", Color(0.36, 0.22, 0.13))                          # the crossbow on two hooks
	b.box(Vector3(X - 0.09, 1.92, 2.2), Vector3(0.07, 0.10, 0.86), 0.02)
	b.use("iron", Color(0.40, 0.42, 0.45))
	b.tube([Vector3(X - 0.10, 1.42, 1.98), Vector3(X - 0.10, 1.66, 1.82), Vector3(X - 0.10, 1.92, 1.77), Vector3(X - 0.10, 2.18, 1.82), Vector3(X - 0.10, 2.42, 1.98)], 0.016, 0.016, 6)
	b.use("sack", Color(1.0, 0.92, 0.74))
	b.tube([Vector3(X - 0.10, 1.42, 1.98), Vector3(X - 0.10, 1.92, 2.28), Vector3(X - 0.10, 2.42, 1.98)], 0.004, 0.004, 4)
	for i in 3:                                                        # garlic, in strings
		var x := 1.1 + i * 0.42
		b.use("sack", Color(0.8, 0.7, 0.5))
		b.tube([Vector3(x, H, 3.0), Vector3(x, H - 0.86, 3.0)], 0.006, 0.006, 4)
		for j in 8:
			b.use("sack", Color(1.30, 1.22, 1.08))
			b.lathe(Vector3(x + 0.045 * (1 if j % 2 else -1), H - 0.86 + j * 0.085, 3.0 + 0.03 * sin(j * 2.1)), [Vector2(0, 0), Vector2(0.034, 0.015), Vector2(0.038, 0.035), Vector2(0.012, 0.062), Vector2(0.004, 0.08)], 8)
	# a trunk, a table with two plates where one would do, a stove
	b.prop("Chest_Wood", Vector3(0.62, 0, 3.05), PI * 0.5, 0.85)
	b.solid(Vector3(0.62, 0.35, 3.05), Vector3(0.75, 0.7, 1.1))
	k.rug(3.35, 3.85, 1.9, 1.5, 0.0, "rug_green")
	_table(3.45, 3.85, 0.95, 0.85, 0.76, DARKWOOD)
	_chair(2.70, 3.85, PI * 0.5, DARKWOOD, Color(0.20, 0.22, 0.20))
	_chair(4.20, 3.85, -PI * 0.5, DARKWOOD, Color(0.20, 0.22, 0.20))
	b.prop("Table_Plate", Vector3(3.22, 0.765, 3.85), 0.0, 0.8)
	b.prop("Table_Plate", Vector3(3.68, 0.765, 3.85), 0.0, 0.8)
	b.prop("Mug", Vector3(3.30, 0.76, 3.62), 1.2, 0.8)
	_stove(X - 0.42, 4.15, -PI * 0.5, H)
	_coats(Vector3(0.0, 1.85, 4.85), PI * 0.5, [Color(0.14, 0.14, 0.15), null, Color(0.24, 0.18, 0.13)])
	_outlook(1.5, 6.2, 0.48)
	_way_out(1.5, Z)
	a.spot("p0", 4.6, 1.32, PI)
	a.spot("s0", 2.70, 3.85, PI * 0.5)
	a.spot("p1", 5.2, 2.6, 0.4)
	a.use("hun_map", 4.0, 1.30, "look", 0.9, 1.6, Vector3(4.6, 1.75, 0.1))
	a.use("hun_bed", 3.45, 1.75, "look", 0.8, 0.9, Vector3(2.75, 0.75, 0.6))
	_inside(Vector2(X, Z), H, {"ambient": Color("7c7e7c"), "amb": 0.42, "ambient_night": Color("3e3a34"), "amb_night": 0.48, "exposure": 1.22})

# ---------------------------------------------------------------- the dark house

func _vampires() -> void:
	const H := 4.0
	const X := 11.0
	const Z := 8.4
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 8.6, "w": 1.20, "h": 2.7, "k": "front", "paint": Color("0c0b0c")},
		{"s": "n", "u": 9.4, "w": 1.10, "h": 2.4, "k": "door"},
		{"s": "e", "u": 6.4, "w": 1.10, "h": 2.4, "k": "door", "open": 0.5}],
		{"up": ["damask", Color(0.30, 0.06, 0.07)], "low": ["varnish", Color(0.10, 0.065, 0.055)], "dado": 1.2, "wood": Color(0.12, 0.075, 0.06), "floor": ["floor", Color(0.34, 0.27, 0.24)], "ceiling": ["limewash", Color(0.42, 0.36, 0.33)], "cornice": Color(0.50, 0.40, 0.24)})
	b.use("cloth", Color(0.02, 0.02, 0.02))                            # what is behind the open door: nothing one can see
	b.quad(Vector3(X + 0.6, 0, 5.4), Vector3(X + 0.6, 0, 7.4), Vector3(X + 0.6, 2.8, 7.4), Vector3(X + 0.6, 2.8, 5.4))
	b.solid(Vector3(X + 0.2, 1.2, 6.4), Vector3(0.3, 2.4, 1.2))
	# windows that have not been windows for a long time: velvet, nailed down
	for x in [4.4, 7.4, 9.8]:
		b.use("cloth", Color(0.085, 0.012, 0.018))
		for i in 13:
			b.box(Vector3(x - 0.84 + i * 0.14, 1.70, Z - 0.08 - 0.03 * (i % 2)), Vector3(0.15, 3.1, 0.07), 0.03, Basis(Vector3.UP, 0.35 * (1 if i % 2 else -1)))
		b.use("varnish", Color(0.42, 0.30, 0.14))
		b.box(Vector3(x, 3.30, Z - 0.12), Vector3(2.1, 0.16, 0.20), 0.04)
	# the long table, laid for sixteen. Four of the chairs have no dust on them.
	var dusty := Color(0.22, 0.17, 0.15)
	_table(5.3, 3.35, 5.8, 1.15, 0.78, Color(0.13, 0.07, 0.055))
	b.use("cloth", Color(0.12, 0.02, 0.03))
	b.box(Vector3(5.3, 0.786, 3.35), Vector3(5.5, 0.008, 0.42), 0.003)
	for i in 7:
		for s in [-1.0, 1.0]:
			var used: bool = (i in [1, 2] and s < 0.0) or (i in [1, 3] and s > 0.0)
			_chair(2.85 + i * 0.82, 3.35 + s * 0.98, 0.0 if s < 0.0 else PI, Color(0.12, 0.07, 0.055) if used else dusty, Color(0.24, 0.03, 0.04) if used else Color(0.30, 0.26, 0.24))
			b.prop("Table_Plate", Vector3(2.85 + i * 0.82, 0.785, 3.35 + s * 0.38), 0.0, 0.78, Color(0.9, 0.9, 0.9) if used else Color(0.5, 0.48, 0.45))
			b.use("porcelain", Color(0.24, 0.012, 0.015) if used else Color(0.50, 0.50, 0.48))
			b.lathe(Vector3(3.04 + i * 0.82, 0.785, 3.35 + s * 0.26), [Vector2(0.032, 0), Vector2(0.006, 0.01), Vector2(0.006, 0.08), Vector2(0.034, 0.11), Vector2(0.036, 0.16)], 9)
	for x in [3.6, 5.3, 7.0]:
		b.prop("CandleStick_Triple", Vector3(x, 0.785, 3.35), 0.0, 1.1)
		for s in [-0.17, 0.0, 0.17]:
			k.flame(Vector3(x + s, 1.32, 3.35), 0.05)
		k.lamp(Vector3(x, 1.45, 3.35), 0.8, 5.0, Color("ff9c4a"), "candle")
	_fireplace(Vector3(0.0, 0, 3.4), PI * 0.5, true, "ashlar", Color(0.16, 0.15, 0.16), 2.1, H)
	k.rug(5.3, 3.35, 6.6, 2.9, 0.0, "rug_red")
	# portraits: the faces are gone. The names under them are not.
	for i in 4:
		var x := 1.3 + i * 1.95
		k.picture(Vector3(x, 2.35, 0.0), 0.82, 1.10, 0.0, 5 + i % 2)
		b.use("cloth", Color(0.03, 0.02, 0.02))
		for j in 5:
			b.box(Vector3(x + 0.02 * sin(j * 3.0), 2.56 - 0.035 * j, 0.03), Vector3(0.26 - 0.03 * absf(j - 2.0), 0.03, 0.004), 0.0, Basis(Vector3(0, 0, 1), 0.7 * sin(j * 2.1)))
		b.use("iron", BRASS)
		b.box(Vector3(x, 1.62, 0.05), Vector3(0.34, 0.06, 0.01), 0.003)
	b.use("varnish", Color(1.1, 0.80, 0.36))                           # a great gilt frame with no glass in it
	for s in [-1.0, 1.0]:
		b.box(Vector3(X - 0.06, 2.0, 2.3 + s * 0.70), Vector3(0.09, 2.3, 0.13), 0.03)
		b.box(Vector3(X - 0.06, 2.0 + s * 1.09, 2.3), Vector3(0.09, 0.13, 1.5), 0.03)
	b.use("limewash", Color(0.22, 0.20, 0.19))
	b.box(Vector3(X - 0.02, 2.0, 2.3), Vector3(0.02, 2.1, 1.3), 0.0)
	# chairs by the fire, a piano, things under sheets
	k.armchair(Vector3(1.55, 0, 5.05), PI * 0.62, Color(0.16, 0.02, 0.03))
	k.armchair(Vector3(1.65, 0, 6.75), PI * 0.38, Color(0.055, 0.075, 0.07))
	_table(1.0, 5.9, 0.5, 0.5, 0.6, Color(0.13, 0.07, 0.055))
	_open_book(Vector3(1.0, 0.6, 5.9), 1.2)
	b.xf = Transform3D(Basis(Vector3.UP, PI), Vector3(5.9, 0, Z - 0.05))
	_piano(0.0, 0.14)
	b.xf = Transform3D.IDENTITY
	for q in [[8.7, 7.4, 1.2, 1.0, 0.7], [10.2, 4.45, 0.8, 1.35, 0.8]]:   # under sheets
		b.use("cloth", Color(0.52, 0.50, 0.46))
		b.box(Vector3(q[0], q[3] * 0.5, q[1]), Vector3(q[2], q[3], q[4]), 0.14)
		b.box(Vector3(q[0], q[3] * 0.22, q[1]), Vector3(q[2] + 0.16, q[3] * 0.44, q[4] + 0.16), 0.10)
		b.solid(Vector3(q[0], q[3] * 0.5, q[1]), Vector3(q[2], q[3], q[4]))
	_frame_clock(8.45, 0.0, 0.0)
	b.prop("Chandelier", Vector3(5.3, H - 1.62, 3.35), 0.3, 1.05, Color(0.55, 0.50, 0.42))
	for i in 5:                                                        # cobwebs, in the corners nobody dusts
		b.use("cloth", Color(0.50, 0.50, 0.50))
		b.tube([Vector3(X, H - 0.1 - i * 0.16, 0.02), Vector3(X - 0.35 - i * 0.05, H - 0.12 - i * 0.05, 0.10), Vector3(X - 0.75, H - 0.03, 0.02)], 0.0015, 0.0015, 3)
	_way_out(2.4, Z)
	a.spot("s0", 2.85 + 0.82, 3.35 - 0.98, 0.0)
	a.spot("s1", 2.85 + 1.64, 3.35 - 0.98, 0.0)
	a.spot("s2", 2.85 + 0.82, 3.35 + 0.98, PI)
	a.spot("s3", 2.85 + 2.46, 3.35 + 0.98, PI)
	a.spot("p0", 2.35, 5.0, -PI * 0.45)
	a.spot("p1", 5.9, 6.55, 0.0)
	a.spot("p2", 9.2, 2.2, PI * 0.5)
	a.spot("p3", 7.5, 5.6, PI)
	a.use("vam_names", 5.0, 1.15, "read", 0.9, 1.7, Vector3(5.2, 1.7, 0.1))
	a.use("vam_table", 7.0, 5.0, "look", 0.8, 1.1, Vector3(7.0, 0.95, 4.1))
	_inside(Vector2(X, Z), H, {"ambient": Color("4a2c2a"), "amb": 0.42, "ambient_night": Color("4a2a26"), "amb_night": 0.48, "sun": 0.0, "dust": 1.4, "mist": 0.06, "exposure": 1.30})

# ---------------------------------------------------------------- under the pump house: where they look for a way not to die out

func _research() -> void:
	const H := 3.0
	const X := 9.0
	const Z := 7.6
	_room([0.0, 0.0, X, Z], H, [{"s": "s", "u": 6.9, "w": 1.10, "h": 2.2, "k": "front", "paint": Color("2a2c2e")}],
		{"up": ["brick_brown", Color(0.56, 0.50, 0.47)], "dado": 0.0, "skirt": 0.0, "wood": DARKWOOD, "floor": ["flagstone", Color(0.52, 0.52, 0.52)], "ceiling": ["brick_brown", Color(0.44, 0.39, 0.37)], "cornice": Color(0.40, 0.38, 0.36)})
	for x in [2.25, 4.5, 6.75]:                                        # ribs of the vault
		b.use("ashlar", Color(0.42, 0.42, 0.42))
		for i in 12:
			var t0 := PI * i / 12.0
			var t1 := PI * (i + 1) / 12.0
			var p0 := Vector3(x, H - 0.95 + sin(t0) * 0.86, Z * 0.5 - cos(t0) * Z * 0.5)
			var p1 := Vector3(x, H - 0.95 + sin(t1) * 0.86, Z * 0.5 - cos(t1) * Z * 0.5)
			b.box((p0 + p1) * 0.5, Vector3(0.34, 0.22, p0.distance_to(p1) + 0.03), 0.02, Basis(Vector3(1, 0, 0), -atan2(p1.y - p0.y, p1.z - p0.z)))
	# the great table: glass, copper, and a thread of red that goes from one end to the other
	_solid_table(4.4, 2.35, 4.6, 1.15, 0.92, DARKWOOD, ["limewash", Color(0.60, 0.60, 0.57)])
	var red := Color(0.30, 0.010, 0.014)
	var chain: Array = []
	for i in 6:
		var p := Vector3(2.55 + i * 0.74, 0.925, 2.30 + 0.14 * (1 if i % 2 else -1))
		if i % 2 == 0:
			_burner(p, red)
			chain.append(p + Vector3(0.03, 0.42, 0))
		else:
			_glassware(p, 1, [red, Color(0.52, 0.30, 0.06), Color(0.42, 0.10, 0.03)][i / 2], 1.25)
			chain.append(p + Vector3(0, 0.30, 0))
	b.use("porcelain", Color(0.42, 0.03, 0.03))
	for i in chain.size() - 1:
		var m: Vector3 = (chain[i] + chain[i + 1]) * 0.5 + Vector3(0, 0.14, 0)
		b.tube([chain[i], chain[i] + Vector3(0.05, 0.12, 0), m, chain[i + 1] + Vector3(-0.05, 0.12, 0), chain[i + 1]], 0.008, 0.008, 6)
	k.lamp(Vector3(3.4, 1.35, 2.5), 0.6, 3.4, Color("ff8a4a"), "gas")
	_microscope(Vector3(6.35, 0.925, 2.55), PI + 0.2)
	_papers(Vector3(5.9, 0.925, 2.68), 7, 0.5)
	_open_book(Vector3(2.35, 0.925, 2.66), 0.1)
	# rows and rows of little glasses, each with a name
	for i in 3:
		b.use("varnish", DARKWOOD)
		b.box(Vector3(4.4, 1.35 + i * 0.36, 0.13), Vector3(4.6, 0.03, 0.24), 0.005)
		var x := 2.2
		while x < 6.6:
			if k.rng.randf() < 0.86:
				_phial(Vector3(x, 1.366 + i * 0.36, 0.14), 0.92, red.lightened(k.rng.randf() * 0.10) if k.rng.randf() < 0.75 else Color(0.40, 0.36, 0.26))
			x += 0.098
	b.use("varnish", DARKWOOD)
	for x in [2.1, 3.65, 5.15, 6.7]:
		b.box(Vector3(x, 1.72, 0.12), Vector3(0.04, 1.10, 0.24), 0.005)
	# cages with rats, a wheel turned by hand, a chest of ice
	for i in 4:
		var c := Vector3(0.45, 0.32 + 0.62 * (i / 2), 1.3 + 0.95 * (i % 2))
		b.use("varnish", PINE.darkened(0.3))
		b.box(c + Vector3(0, -0.27, 0), Vector3(0.62, 0.04, 0.88), 0.005)
		b.box(c + Vector3(0, 0.28, 0), Vector3(0.62, 0.03, 0.88), 0.005)
		b.use("iron", Color(0.46, 0.46, 0.48))
		for j in 11:
			b.box(c + Vector3(0.30, 0, -0.42 + j * 0.084), Vector3(0.006, 0.54, 0.006), 0.0)
		b.use("cloth", [Color(0.16, 0.13, 0.11), Color(0.62, 0.60, 0.56), Color(0.10, 0.09, 0.08), Color(0.24, 0.19, 0.15)][i])
		b.lathe(c + Vector3(0.06, -0.25, -0.1 + 0.2 * (i % 2)), [Vector2(0, 0), Vector2(0.045, 0.02), Vector2(0.05, 0.05), Vector2(0.02, 0.09), Vector2(0, 0.10)], 9, Basis.from_scale(Vector3(1, 1, 1.8)))
	b.solid(Vector3(0.45, 0.6, 1.8), Vector3(0.75, 1.3, 2.0))
	b.use("iron", Color(0.40, 0.42, 0.44))
	b.lathe(Vector3(7.6, 0, 0.9), [Vector2(0.26, 0), Vector2(0.22, 0.05), Vector2(0.06, 0.12), Vector2(0.05, 0.86), Vector2(0.09, 0.90), Vector2(0, 0.94)], 12)
	for i in 4:
		var t := TAU * i / 4.0 + 0.4
		b.tube([Vector3(7.6, 0.90, 0.9), Vector3(7.6 + cos(t) * 0.28, 0.88, 0.9 + sin(t) * 0.28)], 0.010, 0.010, 5)
		_phial(Vector3(7.6 + cos(t) * 0.30, 0.68, 0.9 + sin(t) * 0.30), 0.9, red)
	b.use("iron", BRASS)
	b.tube([Vector3(7.6, 0.55, 0.9), Vector3(7.95, 0.55, 1.05), Vector3(7.95, 0.68, 1.05)], 0.014, 0.014, 6)
	b.solid(Vector3(7.6, 0.5, 0.9), Vector3(0.7, 1.0, 0.7))
	b.use("deck", Color(0.36, 0.34, 0.32))
	b.box(Vector3(8.4, 0.42, 3.0), Vector3(0.95, 0.84, 1.5), 0.02)
	b.use("iron", Color(0.46, 0.48, 0.50))
	for z in [2.5, 3.5]:
		b.box(Vector3(8.4, 0.43, z), Vector3(0.98, 0.87, 0.07), 0.006)
	b.use("limewash", Color(0.72, 0.80, 0.86))
	for i in 7:
		b.box(Vector3(8.15 + 0.09 * (i % 5), 0.87 + 0.04 * (i % 2), 2.5 + i * 0.16), Vector3(0.20, 0.13, 0.17), 0.03, Basis(Vector3(1, 1, 0).normalized(), i))
	b.solid(Vector3(8.4, 0.5, 3.0), Vector3(1.0, 1.0, 1.55))
	# a tree of a family, on the wall, longer than the wall
	b.use("sack", Color(1.02, 0.92, 0.70))
	b.box(Vector3(X - 0.012, 1.75, 5.3), Vector3(0.006, 1.5, 2.6), 0.0)
	b.use("sack", Color(0.30, 0.22, 0.17))
	for row in 5:
		var n := row + 1
		for i in n:
			var z := 5.3 + (i - row * 0.5) * 0.44
			b.box(Vector3(X - 0.018, 2.36 - row * 0.28, z), Vector3(0.002, 0.07, 0.26), 0.0)
			if row < 4:
				for s in [-1.0, 1.0]:
					b.box(Vector3(X - 0.018, 2.22 - row * 0.28, z + s * 0.11), Vector3(0.002, 0.19, 0.006), 0.0, Basis(Vector3(1, 0, 0), -s * 0.85))
	b.use("cloth", Color(0.55, 0.03, 0.03))
	for i in 7:
		b.box(Vector3(X - 0.022, 1.24 + 0.035 * sin(TAU * i / 7.0) * 2.0, 5.74 + 0.08 * cos(TAU * i / 7.0) * 2.0), Vector3(0.002, 0.016, 0.075), 0.0, Basis(Vector3(1, 0, 0), TAU * i / 7.0))
	_table(4.6, 5.35, 1.7, 0.8, 0.77, DARKWOOD)
	k.oil_lamp(Vector3(5.2, 0.77, 5.25), 1.05, 6.5)
	_papers(Vector3(4.4, 0.77, 5.4), 11, 0.7)
	for i in 3:
		b.prop("Book_Stack_2" if i % 2 else "Book_Stack_1", Vector3(3.95, 0.77 + i * 0.165, 5.2), i * 0.7, 0.9)
	_chair(4.6, 6.05, PI, DARKWOOD, Color(0.24, 0.03, 0.04))
	k.shelves(Vector3(0.0, 0, 5.0), PI * 0.5, 2.8, 2.1, "books", 6, DARKWOOD, 0.30)
	for q in [[1.0, 3.2], [7.0, 6.9]]:
		b.prop("CandleStick_Stand", Vector3(q[0], 0, q[1]), q[0], 1.0)
		b.solid(Vector3(q[0], 0.6, q[1]), Vector3(0.45, 1.2, 0.45))
		k.flame(Vector3(q[0], 1.36, q[1]), 0.06)
		k.lamp(Vector3(q[0], 1.6, q[1]), 0.7, 4.5, Color("ff9c4a"), "candle")
	_way_out(2.1, Z)
	a.spot("p0", 5.0, 3.35, PI)
	a.spot("p1", 7.35, 1.65, PI)
	a.spot("s0", 4.6, 6.05, PI)
	a.spot("p2", 3.2, 1.35, PI)
	a.use("res_tree", 8.2, 5.3, "look", 1.0, 1.8, Vector3(8.8, 1.75, 5.3))
	a.use("res_glass", 5.6, 1.35, "look", 0.8, 1.6, Vector3(5.6, 1.6, 0.25))
	_inside(Vector2(X, Z), H, {"ambient": Color("4c443c"), "amb": 0.42, "ambient_night": Color("4c443c"), "amb_night": 0.42, "sun": 0.0, "mist": 0.07, "exposure": 1.34})

# ---------------------------------------------------------------- where somebody waits to be called

func _devotees() -> void:
	const H := 3.0
	const X := 6.2
	const Z := 5.8
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 4.6, "w": 1.02, "h": 2.3, "k": "front", "paint": Color("3a0c10")},
		{"s": "s", "u": 1.8, "w": 1.25, "y": 0.80, "h": 1.75, "k": "window", "paint": Color("4a3a30"), "drapes": Color(0.10, 0.02, 0.03), "open": 0.35}],
		{"up": ["flowerpaper", Color(0.56, 0.40, 0.40)], "low": ["varnish", Color(0.16, 0.09, 0.075)], "dado": 0.95, "wood": Color(0.16, 0.09, 0.075), "floor": ["floor", Color(0.46, 0.37, 0.32)], "ceiling": ["limewash", Color(0.60, 0.54, 0.48)]})
	# what other people would call an altar: a veiled picture, candles in rows, a dish
	_solid_table(3.1, 0.42, 2.3, 0.62, 0.92, Color(0.14, 0.08, 0.065))
	b.use("cloth", Color(0.20, 0.02, 0.03))
	b.box(Vector3(3.1, 0.93, 0.44), Vector3(1.0, 0.012, 0.66), 0.003)
	b.box(Vector3(3.1, 0.66, 0.745), Vector3(1.0, 0.54, 0.012), 0.004)
	k.picture(Vector3(3.1, 1.92, 0.0), 0.86, 1.15, 0.0, 6)
	b.use("cloth", Color(0.035, 0.030, 0.035))
	for i in 9:
		b.box(Vector3(2.68 + i * 0.105, 1.94, 0.085 + 0.012 * (i % 2)), Vector3(0.112, 1.28, 0.02), 0.008, Basis(Vector3.UP, 0.25 * (1 if i % 2 else -1)))
	for i in 9:
		var p := Vector3(2.12 + i * 0.245, 0.93, 0.30 + 0.10 * (i % 2))
		if absf(p.x - 3.1) < 0.2:
			continue
		var h := 0.10 + 0.14 * absf(sin(i * 1.9))
		b.use("sack", Color(1.30, 1.14, 0.86))
		b.lathe(p, [Vector2(0.034, 0), Vector2(0.030, 0.01), Vector2(0.024, 0.02), Vector2(0.024, h), Vector2(0, h + 0.004)], 9)
		k.flame(p + Vector3(0, h + 0.012, 0), 0.05)
	k.lamp(Vector3(2.45, 1.35, 0.55), 0.85, 5.0, Color("ff9440"), "candle")
	k.lamp(Vector3(3.75, 1.35, 0.55), 0.85, 5.0, Color("ff9440"), "candle")
	b.use("iron", Color(0.70, 0.70, 0.74))
	b.lathe(Vector3(3.1, 0.94, 0.46), [Vector2(0.06, 0), Vector2(0.11, 0.02), Vector2(0.14, 0.05), Vector2(0.13, 0.05), Vector2(0.09, 0.025), Vector2(0, 0.02)], 16)
	b.use("porcelain", Color(0.26, 0.012, 0.014))
	b.lathe(Vector3(3.1, 0.966, 0.46), [Vector2(0.10, 0), Vector2(0, 0.001)], 16)
	b.prop("Stool", Vector3(3.1, 0, 1.35), 0.2, 0.62)                  # where one kneels
	# the writing table: the same good paper, the same hand, over and over until it was right
	_table(5.55, 2.55, 1.25, 0.70, 0.77, Color(0.16, 0.09, 0.075), PI * 0.5, 2)
	_papers(Vector3(5.52, 0.77, 2.45), 9, 0.36)
	k.bottle(Vector3(5.80, 0.77, 3.02), 0.24)
	b.prop("CandleStick", Vector3(5.82, 0.77, 2.06), 0.4, 0.95)
	k.flame(Vector3(5.82, 0.925, 2.06), 0.05)
	k.lamp(Vector3(5.70, 1.08, 2.10), 0.45, 3.2, Color("ffa54e"), "candle")
	_chair(4.95, 2.55, PI * 0.5, Color(0.16, 0.09, 0.075), Color(0.24, 0.03, 0.04))
	for i in 5:                                                        # those that were not right
		b.use("sack", Color(1.12, 1.04, 0.86))
		b.lathe(Vector3(4.9 + 0.16 * cos(i * 2.4), 0.0, 3.25 + 0.20 * sin(i * 2.4)), [Vector2(0, 0), Vector2(0.035, 0.012), Vector2(0.040, 0.035), Vector2(0.018, 0.06), Vector2(0, 0.065)], 6)
	_bed(1.22, 2.55)
	_wardrobe(0.02, 4.35, PI * 0.5)
	_coats(Vector3(X, 1.85, 4.35), -PI * 0.5, [Color(0.42, 0.43, 0.44), Color(0.42, 0.43, 0.44), null])
	k.rug(3.4, 3.45, 1.9, 1.5, 0.0, "rug_red")
	_outlook(1.6, 6.0, 0.32)
	_way_out(1.6, Z)
	a.spot("p0", 3.1, 1.95, PI)
	a.spot("s0", 4.95, 2.55, PI * 0.5)
	a.spot("p1", 3.9, 3.9, -2.2)
	a.use("dev_notes", 4.55, 3.15, "read", 0.9, 1.1, Vector3(5.4, 0.85, 2.7))
	a.use("dev_altar", 3.75, 1.40, "look", 0.8, 1.6, Vector3(3.1, 1.7, 0.2))
	_bracket(Vector3(2.90, 1.95, Z), PI, 0.75, 6.5)
	_inside(Vector2(X, Z), H, {"ambient": Color("6a5450"), "amb": 0.40, "ambient_night": Color("4a322c"), "amb_night": 0.46, "sun": 0.7, "mist": 0.06, "exposure": 1.24})

# ---------------------------------------------------------------- the homes everybody else lives in

func _home_a() -> void:                                               # one room: bed, stove, table
	const H := 2.75
	const X := 5.0
	const Z := 4.8
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 3.8, "w": 0.98, "h": 2.15, "k": "front", "paint": Color("2c3a2a")},
		{"s": "s", "u": 1.5, "w": 1.1, "y": 0.85, "h": 1.45, "k": "window", "paint": Color("b8ae94"), "drapes": Color(0.32, 0.20, 0.14), "open": 0.8}],
		{"up": ["flowerpaper", Color(0.78, 0.76, 0.62)], "low": ["paintwood", Color(0.30, 0.32, 0.26)], "dado": 0.95, "wood": PINE.darkened(0.25), "floor": ["floor", Color(0.62, 0.52, 0.42)], "ceiling": ["limewash", Color(0.78, 0.74, 0.62)]})
	_iron_bed(0.72, 1.14, 0.0, Color(0.52, 0.24, 0.20))
	_iron_bed(2.02, 1.14, 0.0, Color(0.24, 0.30, 0.42))
	_stove(4.45, 0.62, 0.0, H)
	k.fire(Vector3(4.45, 0.30, 0.86), 0.7, true)
	b.prop("Pot_1", Vector3(4.45, 0.80, 0.62), 0.4, 0.55)
	_table(3.75, 2.55, 1.0, 0.8, 0.75, PINE)
	_chair(3.05, 2.55, PI * 0.5, PINE, Color(0.34, 0.24, 0.16))
	_chair(4.45, 2.55, -PI * 0.5, PINE, Color(0.34, 0.24, 0.16))
	k.oil_lamp(Vector3(3.95, 0.75, 2.38), 0.95, 6.0)
	k.loaf(Vector3(3.55, 0.755, 2.70), 0.95)
	b.prop("Mug", Vector3(3.40, 0.75, 2.42), 1.2, 0.8)
	b.prop("Table_Plate", Vector3(4.10, 0.755, 2.70), 0.0, 0.8)
	b.use("sack", Color(0.8, 0.7, 0.5))                                # a line with stockings over the stove
	b.tube([Vector3(3.1, 2.30, 0.02), Vector3(4.2, 2.22, 0.75), Vector3(5.0, 2.30, 1.5)], 0.004, 0.004, 4)
	for i in 4:
		b.use("cloth", [Color(0.30, 0.28, 0.26), Color(0.62, 0.56, 0.44), Color(0.36, 0.20, 0.18), Color(0.62, 0.56, 0.44)][i])
		b.box(Vector3(3.62 + i * 0.22, 2.02, 0.42 + i * 0.16), Vector3(0.09, 0.42, 0.02), 0.008, Basis(Vector3.UP, -0.62))
	k.shelves(Vector3(0.0, 0, 3.4), PI * 0.5, 1.2, 1.5, "jars", 4, PINE, 0.26)
	k.picture(Vector3(3.2, 1.75, 0.0), 0.42, 0.32, 0.0, 2)
	b.prop("Bucket_Wooden_1", Vector3(4.6, 0, 1.45), 0.3)
	k.rug(2.35, 3.4, 1.3, 1.0, 0.0, "rug_green")
	_coats(Vector3(X, 1.80, 3.85), -PI * 0.5, [Color(0.22, 0.20, 0.20), null])
	_outlook(1.2, 5.0, 0.16)
	_way_out(1.2, Z)
	a.spot("s0", 3.05, 2.55, PI * 0.5)
	a.spot("s1", 4.45, 2.55, -PI * 0.5)
	a.spot("p0", 3.75, 1.35, 2.4)
	a.spot("p1", 2.6, 3.5, 0.6)
	a.spot("p2", 1.38, 2.0, 0.3)
	_bracket(Vector3(2.35, 1.85, Z), PI, 1.0, 6.5)                      # by the door: whoever comes in is seen
	_inside(Vector2(X, Z), H, {"exposure": 1.26})

func _home_b() -> void:                                               # a kitchen, and everybody in it
	const H := 2.85
	const X := 6.6
	const Z := 5.6
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 5.0, "w": 1.0, "h": 2.2, "k": "front", "paint": Color("4a1a1c")},
		{"s": "s", "u": 2.0, "w": 1.4, "y": 0.85, "h": 1.5, "k": "window", "paint": Color("c9c0a6"), "lace": true},
		{"s": "n", "u": 1.0, "w": 0.85, "h": 2.05, "k": "door"}],
		{"up": ["limewash", Color(0.84, 0.76, 0.58)], "low": ["paintwood", Color(0.24, 0.36, 0.34)], "dado": 1.05, "wood": PINE, "floor": ["flagstone", Color(0.80, 0.72, 0.64)], "ceiling": ["limewash", Color(0.84, 0.80, 0.70)]})
	_range(X, 2.0)
	k.fire(Vector3(X - 0.75, 0.32, 2.0), 0.9, true)
	k.lamp(Vector3(X - 1.0, 0.7, 2.0), 0.8, 4.0, Color("ff8a3a"), "fire")
	_table(3.1, 2.75, 1.9, 0.95, 0.76, PINE)
	for s in [-1.0, 1.0]:
		for i in 2:
			_chair(2.62 + i * 0.96, 2.75 + s * 0.86, 0.0 if s < 0.0 else PI, PINE, Color(0.40, 0.18, 0.12))
			b.prop("Table_Plate", Vector3(2.62 + i * 0.96, 0.765, 2.75 + s * 0.28), 0.0, 0.8)
	b.prop("Pot_1", Vector3(3.1, 0.765, 2.75), 0.2, 0.62)
	k.loaf(Vector3(2.35, 0.765, 2.80), 1.1)
	k.cup(Vector3(3.92, 0.76, 2.62), true)
	# a dresser full of blue plates
	b.use("varnish", PINE)
	b.box(Vector3(3.4, 0.46, 0.26), Vector3(2.0, 0.92, 0.48), 0.012)
	b.box(Vector3(3.4, 1.62, 0.04), Vector3(1.9, 1.35, 0.03), 0.0)
	for s in [-0.95, 0.95]:
		b.box(Vector3(3.4 + s, 1.60, 0.13), Vector3(0.04, 1.36, 0.24), 0.006)
	for i in 4:
		b.box(Vector3(2.65 + i * 0.5, 0.48, 0.505), Vector3(0.42, 0.68, 0.02), 0.012)
	for j in 3:
		b.use("varnish", PINE)
		b.box(Vector3(3.4, 1.25 + j * 0.40, 0.13), Vector3(1.9, 0.025, 0.22), 0.004)
		for i in 7:
			b.use("porcelain", [Color(0.42, 0.52, 0.72), Color(0.86, 0.86, 0.82)][(i + j) % 2])
			b.lathe(Vector3(2.62 + i * 0.26, 1.385 + j * 0.40, 0.085), [Vector2(0.0, 0.0), Vector2(0.07, 0.004), Vector2(0.115, 0.018)], 14, Basis(Vector3(1, 0, 0), PI * 0.5 - 0.16))
	b.solid(Vector3(3.4, 1.1, 0.25), Vector3(2.05, 2.2, 0.50))
	# a cradle by the warm side, a box of wooden blocks
	b.use("varnish", PINE.darkened(0.15))
	b.box(Vector3(5.75, 0.34, 4.05), Vector3(0.50, 0.05, 0.86), 0.012)
	for s in [-1.0, 1.0]:
		b.box(Vector3(5.75 + s * 0.27, 0.48, 4.05), Vector3(0.03, 0.30, 0.90), 0.008, Basis(Vector3(0, 0, 1), -s * 0.16))
		b.box(Vector3(5.75, 0.50, 4.05 + s * 0.45), Vector3(0.52, 0.34 if s < 0.0 else 0.52, 0.03), 0.012)
		b.tube([Vector3(5.42, 0.10, 4.05 + s * 0.36), Vector3(5.60, 0.03, 4.05 + s * 0.36), Vector3(5.90, 0.03, 4.05 + s * 0.36), Vector3(6.08, 0.10, 4.05 + s * 0.36)], 0.022, 0.022, 6)
	b.use("cloth", Color(0.80, 0.74, 0.62))
	b.box(Vector3(5.75, 0.44, 4.0), Vector3(0.46, 0.14, 0.76), 0.06)
	b.solid(Vector3(5.75, 0.4, 4.05), Vector3(0.7, 0.8, 1.0))
	for i in 7:
		b.use("paintwood", [Color("7c1f22"), Color("2c4a5a"), Color("c9a24a"), Color("3a5a3a")][i % 4])
		b.box(Vector3(4.55 + 0.13 * (i % 4), 0.035 + 0.07 * (i / 5), 4.45 + 0.12 * (i % 3)), Vector3(0.07, 0.07, 0.07), 0.006, Basis(Vector3.UP, i))
	k.shelves(Vector3(0.0, 0, 2.2), PI * 0.5, 1.7, 1.8, "jars", 5, PINE, 0.28)
	k.armchair(Vector3(0.75, 0, 3.95), PI * 0.42, Color(0.30, 0.20, 0.12))
	_hanging(3.1, H, 2.75, 0.45, 1.15, 7.0)
	k.picture(Vector3(0.0, 1.95, 3.9), 0.5, 0.4, PI * 0.5, 4)
	_outlook(1.6, 5.8, 0.16)
	_way_out(1.6, Z)
	a.spot("s0", 2.62, 2.75 - 0.86, 0.0)
	a.spot("s1", 3.58, 2.75 + 0.86, PI)
	a.spot("s2", 3.58, 2.75 - 0.86, 0.0)
	a.spot("p0", 5.05, 2.0, PI * 0.5)
	a.spot("p1", 4.75, 3.75, 0.8)
	a.spot("p2", 2.3, 4.4, 0.9)
	_bracket(Vector3(2.85, 1.90, Z), PI, 1.0, 7.0)
	_inside(Vector2(X, Z), H, {"exposure": 1.20, "ambient": Color("988e78")})

func _home_c() -> void:                                               # a parlour that is kept for visitors
	const H := 3.2
	const X := 6.8
	const Z := 6.0
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 5.2, "w": 1.05, "h": 2.35, "k": "front", "paint": Color("20343a")},
		{"s": "s", "u": 2.1, "w": 1.5, "y": 0.70, "h": 1.95, "k": "window", "paint": Color("cfc4aa"), "drapes": Color(0.16, 0.28, 0.24), "open": 0.78, "lace": true},
		{"s": "n", "u": 5.8, "w": 0.95, "h": 2.15, "k": "door"}],
		{"up": ["damask", Color(0.30, 0.40, 0.36)], "low": ["varnish", WALNUT], "dado": 0.95, "wood": WALNUT, "floor": ["floor", Color(0.70, 0.56, 0.44)], "ceiling": ["limewash", Color(0.90, 0.86, 0.76)]})
	_fireplace(Vector3(X, 0, 2.7), -PI * 0.5, true, "ashlar", Color(0.60, 0.58, 0.55), 1.8, H)
	k.rug(3.7, 2.8, 3.0, 2.1, 0.0, "rug_red")
	k.armchair(Vector3(5.05, 0, 1.45), 0.75, Color(0.36, 0.09, 0.08))
	k.armchair(Vector3(5.05, 0, 4.05), PI - 0.75, Color(0.14, 0.24, 0.22))
	k.armchair(Vector3(2.35, 0, 2.7), PI * 0.5, Color(0.36, 0.09, 0.08), 2)
	_table(3.75, 2.75, 0.75, 0.60, 0.52, WALNUT)
	k.cup(Vector3(3.62, 0.52, 2.65), true)
	k.cup(Vector3(3.92, 0.52, 2.88), true)
	k.shelves(Vector3(1.55, 0, 0.0), 0.0, 1.7, 2.25, "books", 6, WALNUT, 0.30, 0.55)
	_piano(3.55, 0.0)
	_frame_clock(0.02, 1.35, PI * 0.5)
	_table(0.55, 4.55, 0.62, 0.62, 0.72, WALNUT)
	k.oil_lamp(Vector3(0.55, 0.72, 4.55), 0.95, 6.0)
	k.picture(Vector3(0.0, 1.95, 3.0), 0.95, 0.66, PI * 0.5, 0)
	k.picture(Vector3(X, 2.05, 5.0), 0.46, 0.60, -PI * 0.5, 5)
	b.prop("Vase_4", Vector3(6.35, 1.17, 2.25), 0.0, 0.5)
	k.candles(Vector3(6.35, 1.17, 3.15), 0.45)
	_kalanchoe(Vector3(4.85, 0.0, 5.55), 1.6)
	b.solid(Vector3(4.85, 0.3, 5.55), Vector3(0.4, 0.6, 0.4))
	_bracket(Vector3(2.55, 2.0, 0.0), 0.0, 0.8, 5.5)
	_coats(Vector3(0.0, 1.85, 5.35), PI * 0.5, [Color(0.13, 0.13, 0.15), Color(0.32, 0.22, 0.16)])
	_outlook(1.6, 6.2, 0.32)
	_way_out(1.6, Z)
	a.spot("s0", 5.05, 1.45, 0.75)
	a.spot("s1", 5.05, 4.05, PI - 0.75)
	a.spot("s2", 2.35, 3.02, PI * 0.5)
	a.spot("p0", 3.9, 4.7, 2.7)
	a.spot("p1", 5.75, 1.1, 0.4)
	a.spot("p2", 2.4, 4.4, 0.9)
	_bracket(Vector3(2.90, 2.00, Z), PI, 1.0, 7.0)
	_inside(Vector2(X, Z), H, {"exposure": 1.22})

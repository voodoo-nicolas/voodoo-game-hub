extends "res://scripts/games/turned2/turned2_rooms.gd"

## Turned (3D): the two new places of phase 2 (docs/turned2/PHASE2_SCRIPT.md): the apothecary's shop on her street ("apothecary") and
## the church at the end of it with the book room behind the altar ("church").
## x runs east, z runs south, metres. Mid-Victorian: drawers with porcelain knobs, blue and brown glass, brass, cold stone, candles.

const BLUE := [Color(0.03, 0.06, 0.24), Color(0.04, 0.09, 0.30), Color(0.20, 0.09, 0.025), Color(0.14, 0.06, 0.02), Color(0.03, 0.05, 0.18)]
const CLAY := Color(0.62, 0.33, 0.22)
const STONE := Color(0.72, 0.73, 0.72)
const TREE_AT := Vector3(27.10, 1.93, 4.0)      # the middle of the painted tree on the east wall of the book room
const TREE_SIZE := Vector2(1.60, 2.80)

# ---------------------------------------------------------------- the apothecary

func _apothecary() -> void:
	const H := 3.3
	var r := [0.0, 0.0, 5.4, 6.0]
	var wood := Color(0.27, 0.155, 0.09)
	var paint := Color("1d3b42")
	_room(r, H, [
		{"s": "s", "u": 2.7, "w": 1.02, "h": 2.35, "k": "front", "paint": paint},
		{"s": "s", "u": 1.05, "w": 1.35, "y": 0.78, "h": 1.75, "k": "window", "paint": paint},
		{"s": "s", "u": 4.35, "w": 1.35, "y": 0.78, "h": 1.75, "k": "window", "paint": paint},
		{"s": "e", "u": 1.0, "w": 0.85, "h": 2.05, "k": "door"}],
		{"up": ["damask", Color(0.20, 0.30, 0.27)], "low": ["varnish", Color(0.235, 0.14, 0.085)], "dado": 1.0, "wood": wood,
		"floor": ["floor", Color(0.72, 0.62, 0.54)], "ceiling": ["limewash", Color(0.72, 0.66, 0.52)]})
	_drawers(2.15, 0.0, 4.10, 1.86, 13, 9, wood)
	# above the drawers and along the sides: glass, floor to ceiling
	for i in 3:
		b.use("varnish", wood)
		b.box(Vector3(2.15, 2.16 + i * 0.36, 0.14), Vector3(4.10, 0.03, 0.26), 0.005)
		_row_of_phials(Vector3(0.18, 2.176 + i * 0.36, 0.15), Vector3(4.10, 2.176 + i * 0.36, 0.15), 0.94)
	_phial_shelves(Vector3(0.0, 0, 3.45), PI * 0.5, 2.7, 2.9)
	_phial_shelves(Vector3(5.4, 0, 3.55), -PI * 0.5, 2.3, 2.9)
	# the counter, with its flap at the east end
	b.use("varnish", wood.lightened(0.04))
	b.box(Vector3(2.05, 0.46, 2.15), Vector3(3.9, 0.92, 0.56), 0.012)
	for i in 6:
		b.box(Vector3(0.42 + i * 0.65, 0.48, 2.44), Vector3(0.50, 0.62, 0.025), 0.016)
	b.use("limewash", Color(0.80, 0.80, 0.78), 0.7)                   # a marble top, worn dull where people lean
	b.box(Vector3(2.05, 0.95, 2.17), Vector3(4.04, 0.045, 0.70), 0.012)
	b.solid(Vector3(2.05, 0.55, 2.16), Vector3(4.05, 1.1, 0.70))
	_microscope(Vector3(3.10, 0.973, 2.12), -0.35)
	k.oil_lamp(Vector3(3.55, 0.973, 2.02), 1.05, 6.5)
	_scales(Vector3(0.55, 0.973, 2.10))
	b.use("porcelain", Color(0.88, 0.86, 0.80))                       # mortar and pestle
	b.lathe(Vector3(1.15, 0.973, 2.05), [Vector2(0.05, 0), Vector2(0.055, 0.02), Vector2(0.045, 0.035), Vector2(0.085, 0.13), Vector2(0.092, 0.135), Vector2(0.075, 0.125), Vector2(0.02, 0.055), Vector2(0, 0.05)], 14)
	b.tube([Vector3(1.15, 1.04, 2.05), Vector3(1.21, 1.20, 2.09)], 0.015, 0.020, 8)
	b.use("sack", Color(1.2, 1.12, 0.92))                             # her book of what she sold, and to whom she did not
	b.box(Vector3(1.62, 0.985, 2.12), Vector3(0.40, 0.022, 0.28), 0.006, Basis(Vector3.UP, 0.12))
	b.use("cloth", Color(0.20, 0.07, 0.06))
	b.box(Vector3(1.62, 0.977, 2.12), Vector3(0.43, 0.010, 0.30), 0.004, Basis(Vector3.UP, 0.12))
	_phial(Vector3(1.96, 0.973, 1.98), 0.5, BLUE[1])
	_phial(Vector3(3.92, 0.973, 2.02), 0.9, BLUE[0])
	_phial(Vector3(3.84, 0.973, 2.22), 0.6, BLUE[2])
	# the wall lamp behind her: the one she turns down (turned2_act3.gd lights it)
	b.use("iron", BRASS)
	b.box(Vector3(4.62, 1.86, 0.02), Vector3(0.10, 0.26, 0.03), 0.008)
	b.tube([Vector3(4.62, 1.80, 0.03), Vector3(4.62, 1.76, 0.14), Vector3(4.62, 1.82, 0.20)], 0.010, 0.010, 6)
	b.lathe(Vector3(4.62, 1.82, 0.20), [Vector2(0.045, 0), Vector2(0.055, 0.03), Vector2(0.03, 0.06), Vector2(0.03, 0.075)], 10)
	var glow: Array = a.single("second_lamp", Vector3(4.62, 1.895, 0.20))
	glow[1].flame(Vector3.ZERO, 0.075)
	a.spots["second_lamp"] = [Vector3(4.62, 2.02, 0.28), 0.0]
	# the plants in the windows: thick leaves, spines, and one with black berries
	for q in [[1.05, 5.62], [4.35, 5.62]]:
		b.use("varnish", wood)
		b.box(Vector3(q[0], 0.74, q[1]), Vector3(1.42, 0.05, 0.62), 0.010)
		for s in [-0.62, 0.62]:
			b.box(Vector3(q[0] + s, 0.36, q[1] + 0.05), Vector3(0.06, 0.72, 0.46), 0.008)
		b.solid(Vector3(q[0], 0.4, q[1] + 0.02), Vector3(1.42, 0.85, 0.66))
	_kalanchoe(Vector3(0.62, 0.765, 5.60), 1.0)
	_kalanchoe(Vector3(1.12, 0.765, 5.70), 0.78)
	_kalanchoe(Vector3(1.52, 0.765, 5.52), 0.62)
	_cactus_round(Vector3(3.98, 0.765, 5.58), 0.135)
	_cactus_tall(Vector3(4.36, 0.765, 5.68), 0.52)
	_nightshade(Vector3(4.80, 0.765, 5.60), 0.44)
	k.rug(2.7, 4.35, 1.5, 2.1, 0.0, "rug_green")
	_chair(1.0, 4.35, PI * 0.5 + 0.2, wood)                          # where people wait
	_table(0.78, 5.02, 0.44, 0.36, 0.62, wood)
	b.prop("Book_5", Vector3(0.76, 0.62, 5.02), 0.5, 1.2)
	b.prop("Bag", Vector3(5.02, 0, 2.02), 0.4, 0.8)
	b.prop("Bucket_Metal", Vector3(4.95, 0, 0.42), 0.4, 0.85)
	# bunches hung up to dry
	b.use("iron", IRON)
	b.tube([Vector3(0.5, 2.82, 3.0), Vector3(4.9, 2.82, 3.0)], 0.010, 0.010, 6)
	for i in 11:
		var x: float = 0.75 + i * 0.40
		var c: Color = [Color(0.45, 0.50, 0.30), Color(0.52, 0.42, 0.28), Color(0.36, 0.42, 0.34), Color(0.50, 0.36, 0.42)][i % 4]
		for j in 5:
			var t: float = TAU * j / 5.0 + i
			k.card(Vector3(x + cos(t) * 0.02, 2.60 - 0.05 * (i % 3), 3.0 + sin(t) * 0.02), Vector3(cos(t), 0, sin(t)) * 0.075, Vector3(sin(t) * 0.02, -0.20, cos(t) * 0.02), i % 4, c, 0.1)
		b.use("sack", Color(0.8, 0.7, 0.5))
		b.tube([Vector3(x, 2.82, 3.0), Vector3(x, 2.74, 3.0)], 0.004, 0.004, 4)
	_hanging(2.7, H, 3.9, 0.55, 0.75, 6.0)
	b.prop("Crate_Wooden", Vector3(0.45, 0, 1.0), 0.1, 0.8)      # what came in today
	b.solid(Vector3(0.45, 0.35, 1.0), Vector3(0.7, 0.7, 0.7))
	_outlook(2.7, 6.2, 0.15)
	a.spawn("from_street", 2.7, 5.10, PI)
	a.spot("healer", 2.72, 1.45, 0.0)
	a.spot("healer_scope", 3.02, 1.52, 0.05)
	a.spot("witness", 1.72, 3.55, PI - 0.25)
	a.spot("witness_hand", 2.18, 2.86, PI + 0.30)
	a.spot("she_stands", 2.95, 3.05, PI)
	a.spot("list_paper", 2.36, 2.24, 0.0, 0.976)
	a.spot("drops", 3.10, 2.22, 0.0, 1.075)
	a.use("apothecary_exit", 2.7, 5.35, "door", 0.95, 1.4, Vector3(2.7, 1.4, 5.85))
	a.bounds = AABB(Vector3(0, -1, 0), Vector3(5.4, 4.3, 6.0))
	a.look = {"indoor": true, "ambient": Color("7f8a80"), "amb": 0.42, "ambient_night": Color("4a4a3c"), "amb_night": 0.70, "dust": 1.0, "mist": 0.045, "cover": 0.6, "sun": 0.9, "exposure": 1.30}

## A wall of small drawers, each with a paper label and a porcelain knob.
func _drawers(x: float, z: float, w: float, h: float, nx: int, ny: int, wood: Color) -> void:
	b.use("varnish", wood.darkened(0.25))
	b.box(Vector3(x, h * 0.5, z + 0.16), Vector3(w, h, 0.32), 0.008)
	b.use("varnish", wood)
	b.box(Vector3(x, h + 0.015, z + 0.18), Vector3(w + 0.04, 0.035, 0.38), 0.008)
	var dw := (w - 0.06) / nx
	var dh := (h - 0.16) / ny
	for j in ny:
		for i in nx:
			var p := Vector3(x - w * 0.5 + 0.03 + dw * (i + 0.5), 0.12 + dh * (j + 0.5), z + 0.325)
			b.use("varnish", wood.lightened(0.05 * ((i * 7 + j * 3) % 4)))
			b.box(p, Vector3(dw - 0.022, dh - 0.022, 0.018 + (0.05 if (i * 5 + j * 11) % 37 == 0 else 0.0)), 0.006)
			b.use("sack", Color(1.15, 1.05, 0.82))
			b.box(p + Vector3(0, dh * 0.20, 0.012), Vector3(dw * 0.62, dh * 0.22, 0.004))
			b.use("porcelain", Color(0.92, 0.90, 0.84))
			b.lathe(p + Vector3(0, -dh * 0.12, 0.008), [Vector2(0.006, 0), Vector2(0.006, 0.010), Vector2(0.014, 0.018), Vector2(0.012, 0.028), Vector2(0, 0.032)], 7, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.solid(Vector3(x, h * 0.5, z + 0.18), Vector3(w, h, 0.36))

func _phial(p: Vector3, s: float, c: Color) -> void:
	b.use("porcelain", c)
	b.lathe(p, [Vector2(0.036 * s, 0), Vector2(0.039 * s, 0.01 * s), Vector2(0.039 * s, 0.15 * s), Vector2(0.016 * s, 0.19 * s), Vector2(0.015 * s, 0.215 * s), Vector2(0.022 * s, 0.22 * s), Vector2(0.022 * s, 0.232 * s)], 9)
	b.use("porcelain", c.lightened(0.10))
	b.lathe(p + Vector3(0, 0.232 * s, 0), [Vector2(0.010 * s, 0), Vector2(0.019 * s, 0.014 * s), Vector2(0.014 * s, 0.034 * s), Vector2(0, 0.040 * s)], 8)
	b.use("sack", Color(1.15, 1.06, 0.86))
	b.lathe(p + Vector3(0, 0.045 * s, 0), [Vector2(0.0397 * s, 0), Vector2(0.0397 * s, 0.070 * s)], 9)

func _row_of_phials(p: Vector3, q: Vector3, s: float) -> void:
	var ln := p.distance_to(q)
	var x := 0.05
	while x < ln - 0.05:
		var at := p.lerp(q, x / ln)
		if k.rng.randf() < 0.88:
			_phial(at + Vector3(0, 0, 0), s * k.rng.randf_range(0.80, 1.0), BLUE[k.rng.randi() % BLUE.size()])
		x += 0.108 * s

func _phial_shelves(p: Vector3, yaw: float, w: float, h: float) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	var wood := Color(0.27, 0.155, 0.09)
	b.use("varnish", wood)
	for s in [-1.0, 0.0, 1.0]:
		b.box(Vector3(s * (w * 0.5 - 0.02), h * 0.5, 0.13), Vector3(0.04, h, 0.26), 0.006)
	b.box(Vector3(0, h * 0.5, 0.012), Vector3(w, h, 0.02))
	b.box(Vector3(0, 0.42, 0.17), Vector3(w + 0.02, 0.84, 0.34), 0.010)
	for i in 4:
		b.box(Vector3(-w * 0.5 + w * (i + 0.5) / 4.0, 0.44, 0.345), Vector3(w / 4.0 - 0.07, 0.66, 0.02), 0.012)
		b.use("iron", BRASS)
		b.lathe(Vector3(-w * 0.5 + w * (i + 0.5) / 4.0 + 0.12 * (1 if i % 2 == 0 else -1), 0.48, 0.355), [Vector2(0.010, 0), Vector2(0.016, 0.018), Vector2(0, 0.028)], 7, Basis(Vector3(1, 0, 0), PI * 0.5))
		b.use("varnish", wood)
	b.sweep(Vector3(-w * 0.5 - 0.04, h - 0.02, 0.26), Vector3(w * 0.5 + 0.04, h - 0.02, 0.26), Vector3(0, 0, 1), [Vector2(-0.26, 0), Vector2(0.01, 0), Vector2(0.05, 0.05), Vector2(0.06, 0.09), Vector2(-0.26, 0.10)])
	var rows := 6
	var sh := (h - 0.90) / rows
	for i in rows:
		b.use("varnish", wood)
		b.box(Vector3(0, 0.86 + sh * i, 0.13), Vector3(w - 0.04, 0.026, 0.25), 0.004)
		_row_of_phials(Vector3(-w * 0.5 + 0.05, 0.874 + sh * i, 0.14), Vector3(-0.05, 0.874 + sh * i, 0.14), 1.0)
		_row_of_phials(Vector3(0.05, 0.874 + sh * i, 0.14), Vector3(w * 0.5 - 0.05, 0.874 + sh * i, 0.14), 1.0)
	b.solid(Vector3(0, h * 0.5, 0.16), Vector3(w, h, 0.34))
	b.xf = keep

func _microscope(p: Vector3, yaw: float) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("iron", BRASS)
	for s in [-1.0, 1.0]:                                             # a horseshoe foot
		b.box(Vector3(s * 0.045, 0.010, -0.01), Vector3(0.030, 0.020, 0.15), 0.006)
	b.box(Vector3(0, 0.010, 0.055), Vector3(0.12, 0.020, 0.035), 0.006)
	b.tube([Vector3(0, 0.02, 0.05), Vector3(0, 0.13, 0.055), Vector3(0, 0.22, 0.040), Vector3(0, 0.27, 0.0)], 0.013, 0.011, 8)
	b.box(Vector3(0, 0.105, -0.01), Vector3(0.085, 0.008, 0.10), 0.002)      # the stage, and on it the glass
	var tilt := Basis(Vector3(1, 0, 0), 0.16)
	b.lathe(Vector3(0, 0.125, -0.012), [Vector2(0.004, 0), Vector2(0.010, 0.02), Vector2(0.013, 0.035), Vector2(0.021, 0.045), Vector2(0.021, 0.20), Vector2(0.025, 0.205), Vector2(0.025, 0.215), Vector2(0.016, 0.22), Vector2(0.016, 0.265), Vector2(0.023, 0.27), Vector2(0.023, 0.28), Vector2(0, 0.28)], 14, tilt)
	for s in [-1.0, 1.0]:                                             # the little wheel
		b.lathe(Vector3(s * 0.016, 0.225, 0.045), [Vector2(0.0, 0), Vector2(0.020, 0.001), Vector2(0.020, 0.010), Vector2(0, 0.011)], 12, Basis(Vector3(0, 0, 1), -s * PI * 0.5))
	b.use("porcelain", Color(0.75, 0.80, 0.84))
	b.lathe(Vector3(0, 0.058, 0.0), [Vector2(0.022, 0), Vector2(0, 0.001)], 12, Basis(Vector3(1, 0, 0), 0.7))
	b.box(Vector3(0, 0.111, -0.01), Vector3(0.070, 0.002, 0.022))
	b.xf = keep

func _scales(p: Vector3) -> void:
	b.use("iron", BRASS)
	b.lathe(p, [Vector2(0.08, 0), Vector2(0.08, 0.012), Vector2(0.02, 0.03), Vector2(0.010, 0.05), Vector2(0.010, 0.30), Vector2(0.018, 0.31), Vector2(0, 0.33)], 12)
	b.tube([p + Vector3(-0.17, 0.285, 0), p + Vector3(0, 0.30, 0), p + Vector3(0.17, 0.295, 0)], 0.005, 0.005, 6)
	for s in [-1.0, 1.0]:
		var y := 0.285 if s < 0.0 else 0.295
		for t in 3:
			var o := Vector3(cos(TAU * t / 3.0) * 0.055, 0, sin(TAU * t / 3.0) * 0.055)
			b.tube([p + Vector3(s * 0.17, y, 0), p + Vector3(s * 0.17, y - 0.17, 0) + o], 0.0018, 0.0018, 3)
		b.lathe(p + Vector3(s * 0.17, y - 0.19, 0), [Vector2(0.0, 0), Vector2(0.040, 0.004), Vector2(0.060, 0.020), Vector2(0.056, 0.020), Vector2(0.036, 0.008), Vector2(0, 0.005)], 14)

func _pot(p: Vector3, r: float, h: float) -> void:
	b.use("sack", CLAY, 1.4)
	b.lathe(p, [Vector2(r * 0.68, 0), Vector2(r * 0.92, h * 0.80), Vector2(r * 1.04, h * 0.80), Vector2(r * 1.06, h), Vector2(r * 0.92, h), Vector2(r * 0.88, h * 0.86)], 14)
	b.use("dirt", Color(0.42, 0.36, 0.30))
	b.lathe(p + Vector3(0, h * 0.86, 0), [Vector2(r * 0.90, 0), Vector2(0, 0.008)], 12)

## Thick, scalloped leaves in pairs, and small red flowers on top.
func _kalanchoe(p: Vector3, s: float) -> void:
	_pot(p, 0.085 * s, 0.13 * s)
	var y := 0.12 * s
	for t in 6:
		b.use("porcelain", Color(0.13, 0.24, 0.10).lightened(0.05 * t))
		var ln := (0.15 - 0.014 * t) * s
		for i in 4:
			var u := PI * 0.5 * i + t * 0.8
			var d := Vector3(cos(u), 0, sin(u))
			var up := 0.18 + 0.16 * t
			var bs := Basis(d.cross(Vector3.UP).normalized(), up) * Basis(Vector3.UP, -u)
			b.lathe(p + Vector3(0, y, 0) + bs * Vector3(ln * 0.52, 0, 0), [Vector2(0, -0.5), Vector2(0.30, -0.42), Vector2(0.50, -0.10), Vector2(0.46, 0.22), Vector2(0.20, 0.46), Vector2(0, 0.5)], 7,
				bs * Basis(Vector3(0, 0, 1), -PI * 0.5) * Basis.from_scale(Vector3(0.085 * s, ln, 0.022 * s)))
		y += 0.030 * s
	b.use("sack", Color(0.62, 0.10, 0.07))
	for i in 9:
		var u := TAU * i / 9.0
		var q := p + Vector3(cos(u) * 0.030 * s * (1 + i % 2), y + 0.055 * s + 0.012 * (i % 3), sin(u) * 0.030 * s * (1 + i % 2))
		b.lathe(q, [Vector2(0.004, 0), Vector2(0.012, 0.010), Vector2(0, 0.014)], 5)
	b.use("porcelain", Color(0.20, 0.30, 0.14))
	b.tube([p + Vector3(0, 0.12 * s, 0), p + Vector3(0, y + 0.05 * s, 0)], 0.006, 0.005, 6)

func _spines(at: Vector3, out: Vector3, ln: float) -> void:
	var side := out.cross(Vector3.UP).normalized()
	for q in [Vector2(0, 0), Vector2(0.8, 0.5), Vector2(-0.8, 0.5), Vector2(0.6, -0.8), Vector2(-0.6, -0.8)]:
		b.tube([at, at + (out + side * q.x + Vector3(0, q.y, 0)).normalized() * ln], 0.0014, 0.0004, 3)

func _cactus_round(p: Vector3, r: float) -> void:
	_pot(p, r * 0.86, r * 0.95)
	var c := p + Vector3(0, r * 1.62, 0)
	b.use("porcelain", Color(0.12, 0.22, 0.12))
	var n := 14
	for i in n:                                                       # its ribs
		var t := TAU * i / n
		var pts: Array = []
		for j in 9:
			var v := lerpf(-1.05, 1.50, j / 8.0)
			pts.append(c + Vector3(cos(t) * cos(v), sin(v) * 0.92, sin(t) * cos(v)) * r)
		b.tube(pts, r * 0.21, r * 0.11, 6)
	b.lathe(c, [Vector2(0, -r * 0.8), Vector2(r * 0.8, -r * 0.4), Vector2(r * 0.95, 0), Vector2(r * 0.78, r * 0.5), Vector2(0, r * 0.88)], 14)
	b.use("sack", Color(1.2, 1.05, 0.70))
	for i in n:
		var t := TAU * i / n
		for j in 5:
			var v := lerpf(-0.45, 1.20, j / 4.0)
			var d := Vector3(cos(t) * cos(v), sin(v) * 0.92, sin(t) * cos(v))
			_spines(c + d * r * 1.19, d, 0.030)

func _cactus_tall(p: Vector3, h: float) -> void:
	_pot(p, 0.095, 0.13)
	var stems := [[Vector3(0, 0.10, 0), Vector3(0, h, 0), 0.044], [Vector3(0.03, h * 0.38, 0), Vector3(0.13, h * 0.82, 0.02), 0.030], [Vector3(-0.03, h * 0.50, 0), Vector3(-0.12, h * 0.90, 0.02), 0.028]]
	for s in stems:
		var q0: Vector3 = p + s[0]
		var q1: Vector3 = p + s[1]
		var r: float = s[2]
		b.use("porcelain", Color(0.16, 0.27, 0.16))
		var mid := Vector3(q1.x, lerpf(q0.y, q1.y, 0.25), q1.z)
		b.tube([q0, mid, q1], r, r * 0.92, 9)
		b.lathe(q1, [Vector2(r * 0.92, 0), Vector2(r * 0.66, r * 0.62), Vector2(0, r * 0.95)], 9)
		b.use("sack", Color(1.25, 1.15, 0.85))
		for i in 6:
			var t := TAU * i / 6.0
			for j in 6:
				var y := lerpf(mid.y, q1.y, j / 5.0)
				_spines(Vector3(q1.x + cos(t) * r, y, q1.z + sin(t) * r), Vector3(cos(t), 0.1, sin(t)), 0.024)

func _nightshade(p: Vector3, h: float) -> void:
	_pot(p, 0.095, 0.14)
	for i in 5:
		var t := TAU * i / 5.0 + 0.4
		var top := p + Vector3(cos(t) * 0.13, h * (0.75 + 0.08 * (i % 3)), sin(t) * 0.10)
		b.use("bark", Color(0.42, 0.44, 0.30))
		b.tube([p + Vector3(0, 0.12, 0), p + Vector3(cos(t) * 0.05, h * 0.45, sin(t) * 0.04), top], 0.006, 0.003, 5)
		for j in 5:
			var q := (p + Vector3(0, h * 0.35, 0)).lerp(top, 0.25 + j * 0.19)
			var u := t + j * 2.2
			k.card(q, Vector3(cos(u), 0.1, sin(u)) * 0.045, Vector3(-sin(u) * 0.05, 0.085, cos(u) * 0.05), 1, Color(0.42, 0.56, 0.34), 0.1)
			if j % 2 == 0:
				b.use("porcelain", Color(0.015, 0.010, 0.020))
				b.lathe(q + Vector3(cos(u + 1.5) * 0.03, -0.015, sin(u + 1.5) * 0.03), [Vector2(0, 0), Vector2(0.012, 0.006), Vector2(0.013, 0.014), Vector2(0, 0.024)], 8)

# ---------------------------------------------------------------- the church

func _church() -> void:
	const HW := 5.6                                                   # where the walls end and the roof begins
	const RIDGE := 9.2
	var stone := {"up": ["ashlar", STONE], "dado": 0.0, "skirt": 0.0, "wood": Color(0.30, 0.20, 0.14), "cornice": STONE, "thick": 0.30}
	# under the tower: the door, the font, the ropes of the bells
	var porch := [0.0, 1.2, 5.4, 6.8]
	_room(porch, HW, [{"s": "s", "u": 2.7, "w": 1.96, "h": 3.3, "k": "oak"}, {"s": "e", "u": 2.8, "w": 2.6, "h": 4.3, "k": "arch"}],
		stone.merged({"floor": ["flagstone", Color(0.80, 0.80, 0.80)], "ceiling": ["deck", Color(0.44, 0.35, 0.28)]}))
	_oak_doors(Vector3(2.7, 0, 6.8), 1.96, 3.3)
	# the nave
	var nave := [5.7, 0.0, 21.6, 8.0]
	var feats: Array = [{"s": "w", "u": 4.0, "w": 2.6, "h": 4.3, "k": "arch"}, {"s": "e", "u": 6.35, "w": 1.05, "h": 2.25, "k": "low"}]
	for i in 5:
		feats.append({"s": "s", "u": 15.9 - (1.75 + i * 3.1), "w": 1.30, "y": 1.7, "h": 3.45, "k": "lancet"})
		feats.append({"s": "n", "u": 1.75 + i * 3.1, "w": 1.30, "y": 1.7, "h": 3.45, "k": "lancet"})
	feats.append({"s": "e", "u": 3.4, "w": 2.0, "y": 2.35, "h": 3.05, "k": "lancet"})
	_room(nave, HW, feats, stone.merged({"floor": ["flagstone", Color(0.86, 0.85, 0.84)]}))
	for i in 5:
		_lancet(Vector3(5.7 + 1.75 + i * 3.1, 1.7, 8.0), 1.30, 3.45, PI, i)
		_lancet(Vector3(5.7 + 1.75 + i * 3.1, 1.7, 0.0), 1.30, 3.45, 0.0, i + 5)
	_lancet(Vector3(21.6, 2.35, 3.4), 2.0, 3.05, -PI * 0.5, 11, true)
	for f in [[Vector3(5.7, 0, 4.0), PI * 0.5], [Vector3(5.4, 0, 4.0), -PI * 0.5]]:
		_arch(f[0], 2.6, 4.3, f[1])
	b.use("flagstone", Color(0.80, 0.80, 0.80))
	b.quad(Vector3(5.4, 0.0, 5.3), Vector3(5.7, 0.0, 5.3), Vector3(5.7, 0.0, 2.7), Vector3(5.4, 0.0, 2.7))
	b.use("ashlar", STONE)
	b.quad(Vector3(5.4, 4.3, 2.7), Vector3(5.7, 4.3, 2.7), Vector3(5.7, 4.3, 5.3), Vector3(5.4, 4.3, 5.3))
	b.quad(Vector3(5.7, 0, 2.7), Vector3(5.4, 0, 2.7), Vector3(5.4, 4.3, 2.7), Vector3(5.7, 4.3, 2.7))
	b.quad(Vector3(5.4, 0, 5.3), Vector3(5.7, 0, 5.3), Vector3(5.7, 4.3, 5.3), Vector3(5.4, 4.3, 5.3))
	# the roof: a steep timber vault, and its two gables
	b.use("deck", Color(0.40, 0.31, 0.24))
	b.quad(Vector3(5.7, HW, 0.0), Vector3(21.6, HW, 0.0), Vector3(21.6, RIDGE, 4.0), Vector3(5.7, RIDGE, 4.0))
	b.quad(Vector3(21.6, HW, 8.0), Vector3(5.7, HW, 8.0), Vector3(5.7, RIDGE, 4.0), Vector3(21.6, RIDGE, 4.0))
	b.use("ashlar", STONE)
	b.poly([Vector3(5.7, HW, 8.0), Vector3(5.7, HW, 0.0), Vector3(5.7, RIDGE, 4.0)])
	b.poly([Vector3(21.6, HW, 0.0), Vector3(21.6, HW, 8.0), Vector3(21.6, RIDGE, 4.0)])
	b.solid(Vector3(13.65, (HW + RIDGE) * 0.5 + 0.1, 2.0), Vector3(16, 0.2, 5.4), 0.0)
	b.solids[-1][0] = Transform3D(Basis(Vector3(1, 0, 0), -atan2(RIDGE - HW, 4.0)), Vector3(13.65, (HW + RIDGE) * 0.5 + 0.1, 2.0))
	b.solid(Vector3(13.65, 7.5, 6.0), Vector3(16, 0.2, 5.4))
	b.solids[-1][0] = Transform3D(Basis(Vector3(1, 0, 0), atan2(RIDGE - HW, 4.0)), Vector3(13.65, (HW + RIDGE) * 0.5 + 0.1, 6.0))
	for i in 6:                                                       # its ribs, down to a corbel between two windows
		var x := 5.9 + i * 3.1
		b.use("varnish", Color(0.17, 0.11, 0.075))
		for s in [-1.0, 1.0]:
			var pts: Array = []
			for j in 8:
				var t := j / 7.0
				pts.append(Vector3(x, lerpf(4.35, RIDGE - 0.25, 1.0 - pow(1.0 - t, 1.9)), 4.0 + s * lerpf(3.86, 0.0, pow(t, 1.35))))
			b.tube(pts, 0.095, 0.085, 7)
			b.use("ashlar", STONE.lightened(0.06))
			b.lathe(Vector3(x, 4.02, 4.0 + s * 3.92), [Vector2(0.02, 0), Vector2(0.13, 0.20), Vector2(0.17, 0.28), Vector2(0.17, 0.36), Vector2(0, 0.36)], 10)
			b.box(Vector3(x, 2.0, 4.0 + s * 3.96), Vector3(0.36, 4.05, 0.10), 0.03)
			b.box(Vector3(x, 0.16, 4.0 + s * 3.93), Vector3(0.50, 0.32, 0.20), 0.03)
			if i > 0 and i < 5:                                       # a candle on every pillar
				_sconce(Vector3(x, 2.42, 4.0 + s * 3.90), -s)
			b.use("varnish", Color(0.17, 0.11, 0.075))
		b.box(Vector3(x, 6.75, 4.0), Vector3(0.16, 0.20, 5.4), 0.02)
	# the benches, dark with other people's hands
	for row in 6:
		for s in [-1.0, 1.0]:
			_pew(Vector3(8.6 + row * 1.35, 0, 4.0 + s * 2.35), 2.7)
	# the altar on its two steps, and behind it the way to the books
	b.use("flagstone", Color(0.98, 0.97, 0.95))
	b.box(Vector3(19.75, 0.075, 3.4), Vector3(3.7, 0.15, 4.7), 0.02)
	b.box(Vector3(20.05, 0.225, 3.4), Vector3(3.1, 0.15, 3.7), 0.02)
	a.floor_at(17.9, 1.05, 21.6, 5.75, 0.15)
	a.floor_at(18.5, 1.55, 21.6, 5.25, 0.30)
	b.use("ashlar", STONE.lightened(0.10))
	b.box(Vector3(20.25, 0.78, 3.4), Vector3(0.85, 0.96, 2.2), 0.03)
	b.box(Vector3(20.25, 1.29, 3.4), Vector3(1.0, 0.09, 2.4), 0.02)
	b.use("cloth", Color(0.93, 0.91, 0.85))
	b.box(Vector3(20.22, 1.342, 3.4), Vector3(0.86, 0.012, 2.3), 0.004)
	b.box(Vector3(19.735, 1.12, 3.4), Vector3(0.012, 0.44, 2.3), 0.004)
	b.use("iron", BRASS)
	b.box(Vector3(19.728, 0.93, 3.4), Vector3(0.008, 0.05, 2.3))
	b.solid(Vector3(20.25, 0.9, 3.4), Vector3(1.05, 1.8, 2.45))
	for s in [-0.85, 0.85]:
		k.candles(Vector3(20.25, 1.348, 3.4 + s), 0.75)
	b.use("varnish", Color(0.16, 0.10, 0.065))                        # a plain wooden cross on the wall under the window
	b.box(Vector3(21.55, 1.62, 3.4), Vector3(0.05, 1.10, 0.085), 0.008)
	b.box(Vector3(21.55, 1.82, 3.4), Vector3(0.05, 0.085, 0.62), 0.008)
	# the pulpit
	b.use("varnish", Color(0.24, 0.145, 0.09))
	b.lathe(Vector3(17.35, 0, 1.15), [Vector2(0.20, 0), Vector2(0.24, 0.10), Vector2(0.14, 0.20), Vector2(0.14, 0.85), Vector2(0.58, 1.12), Vector2(0.62, 1.18), Vector2(0.62, 2.05), Vector2(0.70, 2.10), Vector2(0.70, 2.18), Vector2(0.58, 2.18), Vector2(0.58, 1.30)], 8)
	for i in 5:
		b.box(Vector3(17.35 + 0.35 + i * 0.27, 1.02 - i * 0.22, 0.52), Vector3(0.27, 0.05, 0.62), 0.008)
	b.solid(Vector3(17.45, 1.1, 0.98), Vector3(1.5, 2.2, 1.5))
	# a stand of small candles, for whoever asked for something today
	_votives(Vector3(6.55, 0, 6.95))
	# the font
	b.use("ashlar", STONE.lightened(0.04))
	b.lathe(Vector3(4.35, 0, 2.35), [Vector2(0.48, 0), Vector2(0.48, 0.12), Vector2(0.38, 0.14), Vector2(0.38, 0.24), Vector2(0.20, 0.32), Vector2(0.17, 0.68), Vector2(0.44, 0.86), Vector2(0.46, 1.08), Vector2(0.38, 1.08), Vector2(0.30, 0.95), Vector2(0, 0.92)], 8)
	b.solid(Vector3(4.35, 0.55, 2.35), Vector3(0.95, 1.1, 0.95))
	var m: String = b.mat
	b.mat = "water"
	b.tint(Color.WHITE)
	b.lathe(Vector3(4.35, 1.02, 2.35), [Vector2(0.35, 0), Vector2(0, 0.001)], 16)
	b.mat = m
	for i in 3:                                                       # the bell ropes, tied back
		b.use("sack", Color(0.95, 0.80, 0.58))
		var rx := 0.62 + i * 0.42
		b.tube([Vector3(rx, HW, 1.9), Vector3(rx, 2.2, 1.9), Vector3(rx - 0.10, 1.35, 1.42), Vector3(rx, 0.95, 1.36)], 0.014, 0.014, 6)
		b.use("cloth", Color(0.34, 0.08, 0.08))
		b.tube([Vector3(rx, 2.75, 1.9), Vector3(rx, 2.15, 1.89)], 0.028, 0.024, 7)
	b.prop("Bag", Vector3(0.45, 0, 6.25), 0.4, 0.8)
	k.wall_lamp(Vector3(1.55, 2.55, 1.2), 0.55, 5.5)
	_hanging(13.0, 6.62, 4.0, 1.95, 1.35, 12.0)
	_hanging(8.6, 6.62, 4.0, 1.95, 0.9, 10.0, false)
	for q in [[18.2, 1.9], [18.2, 4.7]]:                              # two tall candlesticks before the altar
		_tall_candle(Vector3(q[0], 0.15, q[1]))
	# the book room: warm, low, and full
	var books := [21.9, 1.5, 27.15, 7.2]
	const HB := 3.55
	_room(books, HB, [{"s": "w", "u": 0.85, "w": 1.05, "h": 2.25, "k": "low"}],
		{"up": ["limewash", Color(0.74, 0.68, 0.54)], "low": ["varnish", Color(0.24, 0.15, 0.10)], "dado": 0.95, "wood": DARKWOOD,
		"floor": ["floor", Color(0.62, 0.53, 0.46)], "ceiling": ["deck", Color(0.44, 0.35, 0.28)]})
	b.use("ashlar", STONE)                                            # the thickness of the wall between
	b.quad(Vector3(21.6, 0.0, 6.875), Vector3(21.9, 0.0, 6.875), Vector3(21.9, 0.0, 5.825), Vector3(21.6, 0.0, 5.825))
	b.quad(Vector3(21.9, 0, 5.825), Vector3(21.6, 0, 5.825), Vector3(21.6, 2.25, 5.825), Vector3(21.9, 2.25, 5.825))
	b.quad(Vector3(21.6, 0, 6.875), Vector3(21.9, 0, 6.875), Vector3(21.9, 2.25, 6.875), Vector3(21.6, 2.25, 6.875))
	b.quad(Vector3(21.6, 2.25, 5.825), Vector3(21.6, 2.25, 6.875), Vector3(21.9, 2.25, 6.875), Vector3(21.9, 2.25, 5.825))
	k.casing(Vector3(21.6, 0, 6.35), 1.05, 2.25, -PI * 0.5, DARKWOOD)
	k.casing(Vector3(21.9, 0, 6.35), 1.05, 2.25, PI * 0.5, DARKWOOD)
	k.shelves(Vector3(23.15, 0, 1.5), 0.0, 2.2, 3.15, "books", 9, DARKWOOD, 0.32)
	k.shelves(Vector3(25.55, 0, 1.5), 0.0, 2.2, 3.15, "books", 9, DARKWOOD, 0.32)
	k.shelves(Vector3(24.15, 0, 7.2), PI, 2.2, 3.15, "books", 9, DARKWOOD, 0.32)
	k.shelves(Vector3(26.25, 0, 7.2), PI, 1.6, 3.15, "books", 9, DARKWOOD, 0.32)
	k.shelves(Vector3(21.9, 0, 3.55), PI * 0.5, 2.5, 3.15, "books", 9, DARKWOOD, 0.32)
	for q in [[22.45, 5.15, 4], [26.7, 6.3, 3], [26.75, 2.15, 5], [24.95, 2.15, 2]]:
		for i in q[2]:
			b.prop("Book_Stack_2" if i % 2 else "Book_Stack_1", Vector3(q[0] + 0.02 * (i % 2), i * 0.175, q[1]), i * 1.3 + q[0], 0.92)
		b.solid(Vector3(q[0], 0.3, q[1]), Vector3(0.3, 0.6, 0.3))
	_table(23.75, 3.55, 1.5, 0.80, 0.78, WALNUT)                      # the registers: born, married, buried
	for i in 3:
		b.use("cloth", [Color(0.22, 0.08, 0.06), Color(0.10, 0.16, 0.12), Color(0.12, 0.10, 0.18)][i])
		b.box(Vector3(23.35 + i * 0.03, 0.81 + i * 0.062, 3.40), Vector3(0.36, 0.058, 0.48), 0.010, Basis(Vector3.UP, 0.1 * i))
	b.use("sack", Color(1.25, 1.16, 0.92))
	for s in [-1.0, 1.0]:
		b.box(Vector3(24.05 + s * 0.155, 0.808, 3.55), Vector3(0.30, 0.040, 0.42), 0.012, Basis(Vector3(0, 0, 1), -s * 0.06))
	k.bottle(Vector3(24.42, 0.78, 3.30), 0.28)
	k.oil_lamp(Vector3(23.75, 0.78, 3.28), 1.0, 6.5)
	_chair(23.95, 4.35, PI, WALNUT)
	b.use("varnish", Color(0.30, 0.19, 0.12))                         # the steps for the top shelves
	for i in 3:
		b.box(Vector3(24.85, 0.22 * (i + 1), 6.42 + i * 0.16), Vector3(0.50, 0.035, 0.20), 0.006)
	for s in [-1.0, 1.0]:
		b.box(Vector3(24.85 + s * 0.24, 0.36, 6.60), Vector3(0.03, 0.72, 0.50), 0.008)
	b.solid(Vector3(24.85, 0.36, 6.60), Vector3(0.55, 0.72, 0.55))
	_tree_frame()
	k.lamp(Vector3(26.35, 3.05, 4.0), 0.85, 4.2, Color("ffb866"), "oil")
	b.use("iron", BRASS)
	b.tube([Vector3(27.13, 3.44, 4.0), Vector3(26.70, 3.40, 4.0), Vector3(26.55, 3.30, 4.0)], 0.010, 0.010, 6)
	b.lathe(Vector3(26.55, 3.18, 4.0), [Vector2(0.12, 0), Vector2(0.10, 0.05), Vector2(0.03, 0.12), Vector2(0, 0.12)], 12)
	k.flame(Vector3(26.55, 3.135, 4.0), 0.06)
	a.spawn("door", 2.7, 5.9, PI * 0.75)
	a.spawn("books", 22.6, 5.9, PI * 0.6)
	a.spot("clerk", 10.4, 4.0, -PI * 0.5)
	a.spot("clerk_aisle", 12.3, 4.0, PI * 0.5)
	a.spot("clerk_door", 22.75, 6.05, PI * 0.62)
	a.spot("clerk_away", 19.6, 6.5, -PI * 0.5)
	a.spot("clerk_font", 3.2, 2.9, 0.4)
	a.spot("church_you", 8.30, 4.20, PI * 0.5)
	a.spot("church_he", 7.95, 3.25, PI * 0.5)
	a.spot("she_answers", 25.10, 3.35, -0.72)
	a.spot("witness", 24.55, 5.10, 1.9)
	a.spot("she_reads", 25.55, 4.10, PI * 0.5)
	a.use("church_exit", 2.7, 6.05, "door", 1.05, 1.5, Vector3(2.7, 1.5, 6.6))
	a.use("family_tree", 26.0, 4.0, "look", 1.15, 1.7, Vector3(26.9, 1.75, 4.0))
	a.bounds = AABB(Vector3(0, -1, 0), Vector3(27.2, 10.4, 8.0))
	a.look = {"indoor": true, "ambient": Color("6f7884"), "amb": 0.40, "ambient_night": Color("3a4252"), "amb_night": 0.62, "dust": 1.0, "mist": 0.030, "cover": 0.6, "sun": 0.7, "exposure": 1.34}

## An iron arm with one candle, on a pillar. to = which way it reaches (z).
func _sconce(p: Vector3, to: float) -> void:
	b.use("iron", IRON)
	b.box(p + Vector3(0, 0, to * 0.01), Vector3(0.07, 0.20, 0.02), 0.006)
	b.tube([p + Vector3(0, -0.06, to * 0.02), p + Vector3(0, -0.09, to * 0.12), p + Vector3(0, 0.0, to * 0.20)], 0.009, 0.008, 6)
	b.lathe(p + Vector3(0, 0.0, to * 0.20), [Vector2(0.015, 0), Vector2(0.055, 0.012), Vector2(0.058, 0.022), Vector2(0, 0.022)], 10)
	b.use("porcelain", Color(0.95, 0.90, 0.76))
	b.lathe(p + Vector3(0, 0.02, to * 0.20), [Vector2(0.015, 0), Vector2(0.0145, 0.13), Vector2(0, 0.135)], 8)
	k.flame(p + Vector3(0, 0.157, to * 0.20), 0.05)
	k.lamp(p + Vector3(0, 0.26, to * 0.24), 0.42, 5.0, Color("ffa54e"), "candle")

## The double doors of oak, seen from inside.
func _oak_doors(p: Vector3, w: float, h: float) -> void:
	b.use("ashlar", STONE.lightened(0.05))
	for s in [-1.0, 1.0]:
		b.box(p + Vector3(s * (w * 0.5 + 0.10), h * 0.5, -0.03), Vector3(0.22, h, 0.16), 0.03)
	b.box(p + Vector3(0, h + 0.10, -0.03), Vector3(w + 0.44, 0.22, 0.16), 0.03)
	for s in [-1.0, 1.0]:
		for i in 5:
			b.use("varnish", Color(0.21, 0.125, 0.08).lightened(0.03 * (i % 2)))
			b.box(p + Vector3(s * (0.10 + i * 0.192), h * 0.5, 0.06), Vector3(0.186, h, 0.07), 0.006)
		b.use("iron", IRON)
		for y in [0.55, 1.65, 2.75]:
			b.box(p + Vector3(s * 0.50, y, 0.018), Vector3(0.92, 0.075, 0.018), 0.005)
		b.lathe(p + Vector3(s * 0.12, 1.12, 0.02), [Vector2(0.012, 0), Vector2(0.012, 0.03), Vector2(0.034, 0.045), Vector2(0, 0.055)], 8, Basis(Vector3(1, 0, 0), -PI * 0.5))
	b.solid(p + Vector3(0, h * 0.5, 0.08), Vector3(w + 0.4, h, 0.2))

## The pointed head of an opening: the corners of the square hole are filled with stone, and a moulding runs round it.
func _arch(p: Vector3, w: float, h: float, yaw: float) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	_spandrels(w, h, w * 0.62, 0.004, STONE)
	_moulding(w, h, w * 0.62, 0.05, 0.10, STONE.lightened(0.08), true)
	b.xf = keep

func _arch_point(w: float, h: float, rise: float, t: float) -> Vector2:      # t -1 .. 1, left foot to right foot over the point
	var s := signf(t) if t != 0.0 else 1.0
	var u := 1.0 - absf(t)                                                   # 0 at the foot, 1 at the point
	return Vector2(s * w * 0.5 * (1.0 - pow(u, 1.9)), h - rise + rise * sin(u * PI * 0.5) * (0.86 + 0.14 * u))

func _spandrels(w: float, h: float, rise: float, z: float, c: Color) -> void:
	b.use("ashlar", c)
	for s in [-1.0, 1.0]:
		var pts: Array = []
		for j in 9:
			var q := _arch_point(w, h, rise, s * (1.0 - j / 8.0) if j < 8 else 0.0001 * s)
			pts.append(q)
		for j in 8:
			var q0: Vector2 = pts[j]
			var q1: Vector2 = pts[j + 1]
			var t0 := Vector3(q0.x, h + 0.01, z)
			var t1 := Vector3(q1.x, h + 0.01, z)
			var p0 := Vector3(q0.x, q0.y, z)
			var p1 := Vector3(q1.x, q1.y, z)
			if s < 0.0:
				b.quad(p0, p1, t1, t0)
			else:
				b.quad(p1, p0, t0, t1)
		# (the strip beside the foot of the arch is the wall itself: the hole is as wide as the arch)

func _moulding(w: float, h: float, rise: float, z: float, r: float, c: Color, legs: bool) -> void:
	b.use("ashlar", c)
	var pts: Array = []
	if legs:
		pts.append(Vector3(-w * 0.5 - 0.02, 0, z))
	for j in 19:
		var q := _arch_point(w + 0.04, h + 0.03, rise, -1.0 + 2.0 * j / 18.0)
		pts.append(Vector3(q.x, q.y, z))
	if legs:
		pts.append(Vector3(w * 0.5 + 0.02, 0, z))
	b.tube(pts, r, r, 7)

## A tall pointed window with nothing but night behind it: small dark panes between leads.
func _lancet(p: Vector3, w: float, h: float, yaw: float, seed_: int, rose: bool = false) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	var rise := w * 0.85
	var deep := -0.20
	var nx := 6 if not rose else 9
	var ny := int(h / (w / nx) * 0.72)
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_ * 31 + 7
	var c := [Color(0.05, 0.08, 0.20), Color(0.20, 0.035, 0.04), Color(0.05, 0.13, 0.09), Color(0.22, 0.14, 0.04), Color(0.09, 0.05, 0.14), Color(0.10, 0.12, 0.14)]
	for j in ny:
		for i in nx:
			var x0 := -w * 0.5 + w * i / nx
			var x1 := x0 + w / nx
			var y0 := h * j / ny
			var y1 := h * (j + 1) / ny
			var ring := Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5 - h * 0.52).length() / (w * 0.42)
			var col: Color = c[rr.randi() % c.size()] if i in [0, nx - 1] or ring < 1.0 or (i + j) % 5 == 0 else Color(0.11, 0.13, 0.16)
			if ring < 0.42:
				col = c[0].lightened(0.06) if (i + j) % 2 else c[3]
			elif ring < 1.0 and ring > 0.8:
				col = c[1]
			b.use("porcelain", col * rr.randf_range(0.8, 1.25))
			b.quad(Vector3(x0, y0, deep), Vector3(x1, y0, deep), Vector3(x1, y1, deep), Vector3(x0, y1, deep))
	b.use("iron", Color(0.10, 0.10, 0.11))
	for i in range(1, nx):
		b.box(Vector3(-w * 0.5 + w * i / nx, h * 0.5, deep + 0.004), Vector3(0.012, h, 0.010), 0.0, Basis.IDENTITY, ["-z", "+y", "-y"])
	for j in range(1, ny):
		b.box(Vector3(0, h * j / ny, deep + 0.004), Vector3(w, 0.012, 0.010), 0.0, Basis.IDENTITY, ["-z", "+x", "-x"])
	b.use("ashlar", STONE.lightened(0.06))
	b.box(Vector3(0, h * 0.5 - rise * 0.25, deep + 0.05), Vector3(0.09, h - rise * 0.5, 0.11), 0.02)
	_spandrels(w, h, rise, deep + 0.03, STONE.lightened(0.04))
	_spandrels(w, h, rise, 0.003, STONE)
	_moulding(w, h, rise, 0.0, 0.055, STONE.lightened(0.08), false)
	b.use("ashlar", STONE.lightened(0.04))
	b.box(Vector3(0, -0.05, -0.03), Vector3(w + 0.24, 0.10, 0.34), 0.02, Basis(Vector3(1, 0, 0), 0.18))
	b.solid(Vector3(0, h * 0.5, -0.16), Vector3(w, h, 0.2))
	b.xf = keep

## A bench of the church, its back towards the door. (x, z) = its middle, d = its length across the nave.
func _pew(p: Vector3, d: float) -> void:
	b.use("varnish", Color(0.235, 0.145, 0.095))
	b.box(p + Vector3(0, 0.45, 0), Vector3(0.36, 0.045, d), 0.012)
	b.box(p + Vector3(-0.20, 0.72, 0), Vector3(0.035, 0.42, d), 0.008, Basis(Vector3(0, 0, 1), 0.10))
	b.box(p + Vector3(-0.235, 0.94, 0), Vector3(0.09, 0.05, d), 0.015)
	b.box(p + Vector3(-0.42, 0.13, 0), Vector3(0.18, 0.035, d - 0.1), 0.01)
	for s in [-1.0, 1.0]:
		var e := p + Vector3(-0.04, 0, s * d * 0.5)
		b.box(e + Vector3(0, 0.33, 0), Vector3(0.48, 0.66, 0.055), 0.015)
		b.box(e + Vector3(-0.17, 0.84, 0), Vector3(0.15, 0.40, 0.055), 0.015)
		b.lathe(e + Vector3(-0.17, 1.04, 0), [Vector2(0.05, 0), Vector2(0.035, 0.03), Vector2(0.055, 0.07), Vector2(0, 0.13)], 8)
	b.solid(p + Vector3(-0.06, 0.5, 0), Vector3(0.55, 1.0, d + 0.06))

func _votives(p: Vector3) -> void:
	b.use("iron", Color(0.30, 0.30, 0.31))
	for s in [-0.42, 0.42]:
		b.tube([p + Vector3(s, 0, 0.12), p + Vector3(s, 1.05, 0.10)], 0.016, 0.014, 6)
		b.tube([p + Vector3(s, 0, -0.18), p + Vector3(s, 0.70, -0.16)], 0.016, 0.014, 6)
	for r in 3:
		b.box(p + Vector3(0, 0.72 + r * 0.16, -0.14 + r * 0.13), Vector3(0.98, 0.025, 0.11), 0.004)
		for i in 9:
			if (i * 5 + r * 3) % 4 == 3:
				continue
			var q := p + Vector3(-0.42 + i * 0.105, 0.733 + r * 0.16, -0.14 + r * 0.13)
			var h: float = 0.04 + 0.03 * ((i * 7 + r) % 3)
			b.use("porcelain", Color(0.90, 0.84, 0.68))
			b.lathe(q, [Vector2(0.018, 0), Vector2(0.017, h), Vector2(0, h + 0.004)], 7)
			k.flame(q + Vector3(0, h + 0.004, 0), 0.045)
	k.lamp(p + Vector3(0, 1.20, -0.25), 1.0, 5.5, Color("ffa54e"), "candle")
	b.solid(p + Vector3(0, 0.5, 0), Vector3(1.0, 1.1, 0.45))

func _tall_candle(p: Vector3) -> void:
	b.use("iron", BRASS)
	b.lathe(p, [Vector2(0.15, 0), Vector2(0.15, 0.02), Vector2(0.04, 0.09), Vector2(0.022, 0.16), Vector2(0.022, 0.55), Vector2(0.040, 0.60), Vector2(0.022, 0.65), Vector2(0.020, 1.12), Vector2(0.065, 1.18), Vector2(0.065, 1.20), Vector2(0, 1.20)], 10)
	b.use("porcelain", Color(0.92, 0.87, 0.72))
	b.lathe(p + Vector3(0, 1.20, 0), [Vector2(0.024, 0), Vector2(0.022, 0.30), Vector2(0, 0.305)], 8)
	k.flame(p + Vector3(0, 1.51, 0), 0.07)
	k.lamp(p + Vector3(0, 1.62, 0), 0.55, 5.0, Color("ffa54e"), "candle")
	b.solid(p + Vector3(0, 0.6, 0), Vector3(0.28, 1.2, 0.28))

## The frame of the tree and the glass before it. The picture itself is a surface of its own (turned2_act3.gd puts it in).
func _tree_frame() -> void:
	var w := TREE_SIZE.x
	var h := TREE_SIZE.y
	b.use("varnish", Color(0.12, 0.075, 0.05))
	b.box(TREE_AT + Vector3(0.02, 0, 0), Vector3(0.03, h + 0.1, w + 0.1))
	for q in [[0.085, 0.052, 0.055, Color(0.15, 0.095, 0.06)], [0.030, 0.012, 0.040, Color(1.05, 0.72, 0.30)]]:
		b.use("varnish", q[3])
		var t: float = q[0]
		var e: float = q[1]
		var d: float = q[2]
		for s in [-1.0, 1.0]:
			b.box(TREE_AT + Vector3(-d * 0.5 + 0.02, 0, s * (w * 0.5 + e)), Vector3(d, h + e * 2.0 + t, t), 0.010)
			b.box(TREE_AT + Vector3(-d * 0.5 + 0.02, s * (h * 0.5 + e), 0), Vector3(d, t, w + e * 2.0 + t), 0.010)

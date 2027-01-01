extends "res://scripts/games/turned2/turned2_act4_rooms.gd"

## Turned (3D): the rooms where she can lie down by day on the road of the three (turned2_shelters.gd says what they are good for):
## the crypt on the hill, the house nobody opens, the sleeping car, the loft over the harbor. The fifth, the dry room under the
## city, is a piece of the sewer (turned2_sewer.gd).

const DUSTY := Color(0.56, 0.54, 0.50)
const STONE_OLD := Color(0.50, 0.51, 0.49)

func _bedside(x: float, z: float, yaw: float, ux: float, uz: float, mark: Vector3) -> void:
	a.spawn("bedside", x, z, yaw)
	a.use("shelter_bed", ux, uz, "rest", 1.25, mark.y, mark)

func _cobweb(x: float, y: float, z: float, sx: float, sz: float) -> void:
	b.use("cloth", Color(0.50, 0.50, 0.50))
	for i in 4:
		var r := 0.22 + i * 0.17
		b.tube([Vector3(x + sx * r, y, z), Vector3(x + sx * r * 0.42, y - r * 0.34, z + sz * r * 0.42), Vector3(x, y, z + sz * r)], 0.0014, 0.0014, 3)
	b.tube([Vector3(x, y, z), Vector3(x + sx * 0.4, y - 0.26, z + sz * 0.4)], 0.0014, 0.0014, 3)

# ---------------------------------------------------------------- the crypt: a stone coffin with nobody in it

func _crypt() -> void:
	const H := 2.95
	const X := 4.8
	const Z := 6.6
	var s := STONE_OLD
	_room([0.0, 0.0, X, Z], H, [{"s": "s", "u": 2.4, "w": 1.20, "h": 2.25, "k": "front", "paint": Color("20261f")},
		{"s": "n", "u": 2.4, "w": 0.62, "y": 1.55, "h": 0.72, "k": "window", "paint": Color("2a2e2c"), "open": 1.0}],
		{"up": ["ashlar", s], "dado": 0.0, "skirt": 0.0, "wood": Color(0.20, 0.20, 0.19), "floor": ["flagstone", Color(0.48, 0.50, 0.48)], "ceiling": ["ashlar", s.darkened(0.25)], "cornice": s.darkened(0.1)})
	for z in [0.35, 2.3, 4.3, 6.25]:                                   # the ribs of the vault, on half columns
		b.use("ashlar", s.lightened(0.06))
		for i in 10:
			var t0 := PI * i / 10.0
			var t1 := PI * (i + 1) / 10.0
			var p0 := Vector3(X * 0.5 - cos(t0) * (X * 0.5 - 0.06), 2.02 + sin(t0) * 0.84, z)
			var p1 := Vector3(X * 0.5 - cos(t1) * (X * 0.5 - 0.06), 2.02 + sin(t1) * 0.84, z)
			b.box((p0 + p1) * 0.5, Vector3(p0.distance_to(p1) + 0.03, 0.18, 0.24), 0.02, Basis(Vector3(0, 0, 1), atan2(p1.y - p0.y, p1.x - p0.x)))
		for x in [0.10, X - 0.10]:
			b.lathe(Vector3(x, 0, z), [Vector2(0.20, 0), Vector2(0.20, 0.16), Vector2(0.13, 0.22), Vector2(0.12, 1.84), Vector2(0.20, 1.96), Vector2(0.20, 2.08), Vector2(0, 2.09)], 12)
			b.solid(Vector3(x, 1, z), Vector3(0.36, 2, 0.36))
	# the coffin, on two steps, its lid pushed to one side; red cloth in it
	b.use("flagstone", Color(0.56, 0.58, 0.56))
	b.box(Vector3(2.4, 0.07, 1.75), Vector3(2.1, 0.14, 3.0), 0.02)
	b.use("ashlar", Color(0.66, 0.67, 0.65))
	for q in [[Vector3(2.4 - 0.47, 0.50, 1.75), Vector3(0.12, 0.72, 2.3)], [Vector3(2.4 + 0.47, 0.50, 1.75), Vector3(0.12, 0.72, 2.3)], [Vector3(2.4, 0.50, 0.66), Vector3(0.9, 0.72, 0.12)], [Vector3(2.4, 0.50, 2.84), Vector3(0.9, 0.72, 0.12)], [Vector3(2.4, 0.20, 1.75), Vector3(0.9, 0.10, 2.2)]]:
		b.box(q[0], q[1], 0.015)
	for z in [1.0, 1.75, 2.5]:                                         # its sides are not plain
		for x in [-0.54, 0.54]:
			b.box(Vector3(2.4 + x, 0.50, z), Vector3(0.03, 0.44, 0.50), 0.012)
	b.box(Vector3(2.4 + 0.62, 0.72, 1.85), Vector3(0.98, 0.10, 2.45), 0.03, Basis(Vector3(0, 0, 1), -0.78) * Basis(Vector3.UP, 0.05))
	b.use("cloth", Color(0.34, 0.03, 0.045))
	b.box(Vector3(2.4, 0.56, 1.80), Vector3(0.82, 0.20, 2.08), 0.07)
	for i in 7:                                                        # quilted
		b.box(Vector3(2.4, 0.665, 1.02 + i * 0.27), Vector3(0.76, 0.05, 0.25), 0.024)
	b.use("cloth", Color(0.72, 0.68, 0.60))
	b.box(Vector3(2.4, 0.74, 0.96), Vector3(0.52, 0.13, 0.34), 0.05, Basis(Vector3(1, 0, 0), 0.16))
	b.solid(Vector3(2.6, 0.5, 1.75), Vector3(1.5, 1.0, 2.4))
	# the names of the others, in rows; a few of them have a dry flower
	for i in 2:
		for j in 3:
			for side in [0.0, 1.0]:
				var x: float = 0.014 if side == 0.0 else X - 0.014
				var z: float = 1.32 + i * 1.98
				b.use("ashlar", s.lightened(0.16))
				b.box(Vector3(x, 0.42 + j * 0.56, z), Vector3(0.03, 0.46, 1.30), 0.01)
				b.use("iron", BRASS.darkened(0.35))
				b.box(Vector3(x + (0.022 if side == 0.0 else -0.022), 0.46 + j * 0.56, z), Vector3(0.012, 0.13, 0.62), 0.004)
	for q in [[0.28, 3.3], [X - 0.30, 5.2]]:
		b.use("ashlar", s.darkened(0.15))
		b.lathe(Vector3(q[0], 0, q[1]), [Vector2(0.09, 0), Vector2(0.05, 0.06), Vector2(0.12, 0.22), Vector2(0.13, 0.30), Vector2(0.09, 0.30), Vector2(0, 0.24)], 10)
		b.use("cloth", Color(0.20, 0.07, 0.06))
		for i in 5:
			var t := i * 1.3
			b.tube([Vector3(q[0], 0.28, q[1]), Vector3(q[0] + cos(t) * 0.07, 0.48, q[1] + sin(t) * 0.07), Vector3(q[0] + cos(t) * 0.15, 0.55 + 0.03 * (i % 2), q[1] + sin(t) * 0.15)], 0.005, 0.016, 4)
	k.candles(Vector3(1.10, 0.0, 0.62), 0.62)
	k.candles(Vector3(3.9, 0.0, 3.6), 0.58)
	k.candles(Vector3(0.55, 0.0, 5.3), 0.55)
	_cobweb(0.25, 2.2, 0.15, 1.0, 1.0)
	_cobweb(X - 0.25, 2.2, 0.15, -1.0, 1.0)
	_cobweb(X - 0.25, 2.2, Z - 0.25, -1.0, -1.0)
	_way_out(2.4, Z)
	_bedside(2.4, 3.65, PI, 2.4, 3.45, Vector3(2.4, 1.05, 1.9))
	_inside(Vector2(X, Z), H, {"ambient": Color("59615c"), "amb": 0.62, "ambient_night": Color("4e5f66"), "amb_night": 0.66, "sun": 0.0, "dust": 1.2, "mist": 0.10, "exposure": 1.34})

# ---------------------------------------------------------------- the house nobody opens: a bedroom under sheets

func _sheeted(p: Vector3, size: Vector3, yaw: float) -> void:        # something under a dust sheet
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("cloth", DUSTY.lightened(0.14))
	var at := func(u: float, v: float) -> Vector3:                # v 0 at the hem, 1 in the middle of the top
		var t := -TAU * u
		var c := Vector2(cos(t), sin(t))
		var sq: float = 1.0 / pow(pow(absf(c.x), 5.0) + pow(absf(c.y), 5.0), 0.2)
		var side := clampf(v / 0.72, 0.0, 1.0)
		var top := clampf((v - 0.72) / 0.28, 0.0, 1.0)
		var fold := (0.050 * sin(t * 9.0) + 0.035 * sin(t * 17.0 + 1.0)) * pow(1.0 - side, 0.7)
		var w := lerpf(1.02, 0.86, smoothstep(0.0, 1.0, side)) * (1.0 - top) + fold
		return Vector3(c.x * sq * size.x * 0.5 * w, lerpf(0.02, size.y, sin(side * PI * 0.5)) + 0.05 * sin(top * PI * 0.5), c.y * sq * size.z * 0.5 * w)
	b.sheet(64, 14, at, Vector2(size.x + size.z, size.y * 2.0))
	b.solid(Vector3(0, size.y * 0.5, 0), Vector3(size.x * 0.9, size.y, size.z * 0.9))
	b.xf = keep

func _shut_house() -> void:
	const H := 3.3
	const X := 7.0
	const Z := 5.8
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 5.6, "w": 1.0, "h": 2.3, "k": "front", "paint": Color("241a14")},
		{"s": "n", "u": 1.55, "w": 1.15, "y": 0.75, "h": 1.95, "k": "window", "paint": Color("8a8474"), "drapes": Color(0.17, 0.05, 0.07), "open": 0.35},
		{"s": "n", "u": 4.05, "w": 1.15, "y": 0.75, "h": 1.95, "k": "window", "paint": Color("8a8474"), "drapes": Color(0.17, 0.05, 0.07), "open": 0.35}],
		{"up": ["flowerpaper", Color(0.46, 0.40, 0.42)], "low": ["paintwood", Color(0.22, 0.18, 0.16)], "dado": 0.95, "wood": DARKWOOD, "floor": ["floor", Color(0.42, 0.36, 0.31)], "ceiling": ["limewash", Color(0.52, 0.50, 0.46)], "cornice": Color(0.56, 0.54, 0.48)})
	# the boards, seen from within: what comes through between them is all the day there is
	for x in [1.55, 4.05]:
		b.use("deck", Color(0.20, 0.17, 0.14))
		for j in 6:
			b.box(Vector3(x + 0.02 * sin(j * 2.0), 0.90 + j * 0.325, -0.16), Vector3(1.34, 0.30, 0.03), 0.006, Basis(Vector3(0, 0, 1), 0.035 * sin(j * 3.1)))
	# the four-poster
	_bed(1.55, 3.1)
	b.use("varnish", DARKWOOD)
	for sx in [-1.02, 1.02]:
		for sz in [-0.67, 0.67]:
			b.lathe(Vector3(1.55 + sx, 0.8, 3.1 + sz), [Vector2(0.045, 0), Vector2(0.03, 0.2), Vector2(0.042, 0.5), Vector2(0.026, 1.3), Vector2(0.045, 1.52), Vector2(0, 1.53)], 9)
	b.box(Vector3(1.55, 2.36, 3.1), Vector3(2.24, 0.10, 1.52), 0.02)
	b.use("cloth", Color(0.20, 0.025, 0.04))
	b.box(Vector3(1.55, 2.24, 3.1 - 0.74), Vector3(2.20, 0.24, 0.03), 0.01)
	b.box(Vector3(1.55, 2.24, 3.1 + 0.74), Vector3(2.20, 0.24, 0.03), 0.01)
	b.box(Vector3(1.55 + 1.09, 2.24, 3.1), Vector3(0.03, 0.24, 1.48), 0.01)
	for q in [[-0.98, -0.72], [-0.98, 0.72], [0.98, -0.72], [0.98, 0.72]]:      # its curtains, tied back at the posts
		for i in 4:
			b.lathe(Vector3(1.55 + q[0] - signf(q[0]) * (0.05 + i * 0.075), 0.35, 3.1 + q[1]), [Vector2(0.06, 0), Vector2(0.045, 0.55), Vector2(0.032, 0.85), Vector2(0.055, 1.3), Vector2(0.06, 1.85), Vector2(0, 1.86)], 7)
	_fireplace(Vector3(X, 0, 2.6), -PI * 0.5, false)
	_sheeted(Vector3(5.2, 0, 3.6), Vector3(0.95, 1.05, 0.95), -0.5)
	_sheeted(Vector3(3.6, 0, 1.0), Vector3(1.5, 0.85, 0.75), 0.06)
	_wardrobe(X - 0.40, 4.75, -PI * 0.5)
	b.use("varnish", DARKWOOD)                                         # a tall mirror, and it stands turned to the wall
	b.box(Vector3(3.6, 1.0, Z - 0.16), Vector3(0.86, 1.86, 0.05), 0.02, Basis(Vector3(1, 0, 0), 0.07))
	for x in [-0.3, 0.3]:
		b.box(Vector3(3.6 + x, 1.0, Z - 0.20), Vector3(0.05, 1.7, 0.03), 0.01, Basis(Vector3(1, 0, 0), 0.07))
	b.solid(Vector3(3.6, 1, Z - 0.15), Vector3(0.9, 2, 0.3))
	k.rug(3.9, 3.0, 2.6, 2.0, 0.0, "rug_red")
	k.picture(Vector3(0.0, 1.95, 1.35), 0.62, 0.78, PI * 0.5, 1)
	k.candles(Vector3(X - 0.20, 1.28, 2.15), 1.0)
	k.candles(Vector3(3.15, 0.92, 1.0), 1.0)
	k.candles(Vector3(0.45, 0.0, 1.55), 0.7)
	k.candles(Vector3(5.3, 0.0, 5.2), 0.8)
	_cobweb(0.02, H - 0.15, 0.02, 1.0, 1.0)
	_cobweb(X - 0.02, H - 0.15, 0.02, -1.0, 1.0)
	_cobweb(X - 0.02, H - 0.15, Z - 0.02, -1.0, -1.0)
	_way_out(X - 5.6, Z)
	_bedside(3.05, 3.1, PI * 0.5, 2.95, 3.1, Vector3(1.9, 1.05, 3.1))
	_inside(Vector2(X, Z), H, {"ambient": Color("5c5a60"), "amb": 0.50, "ambient_night": Color("45404a"), "amb_night": 0.56, "sun": 0.25, "dust": 2.2, "mist": 0.06, "exposure": 1.32})

# ---------------------------------------------------------------- the sleeping car: first class, and it goes nowhere

func _sleeper() -> void:
	const H := 2.50
	const X := 9.0
	const Z := 2.9
	var feats: Array = [{"s": "s", "u": 1.05, "w": 0.86, "h": 2.02, "k": "front", "paint": Color("0e1a1e")}]
	for i in 4:
		feats.append({"s": "n", "u": 1.5 + i * 2.0, "w": 0.95, "y": 0.95, "h": 0.95, "k": "window", "paint": MAHOGANY, "drapes": Color(0.06, 0.15, 0.13), "open": 0.12})
	_room([0.0, 0.0, X, Z], H, feats,
		{"up": ["paintwood", Color(0.30, 0.15, 0.095)], "low": ["paintwood", Color(0.22, 0.10, 0.065)], "dado": 0.90, "wood": MAHOGANY, "floor": ["floor", Color(0.34, 0.25, 0.19)], "ceiling": ["limewash", Color(0.72, 0.66, 0.52)], "cornice": BRASS.darkened(0.3)})
	for x in [3.0, 5.0, 7.0]:                                          # ribs of the roof, and the partitions of what were the compartments
		b.use("varnish", MAHOGANY)
		b.box(Vector3(x, H - 0.07, Z * 0.5), Vector3(0.10, 0.14, Z), 0.02)
		b.box(Vector3(x, 1.15, 0.52), Vector3(0.06, 2.3, 1.04), 0.015)
		b.box(Vector3(x, 1.15, 1.06), Vector3(0.10, 2.3, 0.06), 0.02)
		b.solid(Vector3(x, 1.1, 0.55), Vector3(0.1, 2.2, 1.12))
	# two berths that are made, two seats, a washstand at the end
	for q in [[4.0, Color(0.10, 0.20, 0.19)], [6.0, Color(0.36, 0.06, 0.07)]]:
		b.use("varnish", MAHOGANY)
		b.box(Vector3(q[0], 0.20, 0.48), Vector3(1.90, 0.40, 0.94), 0.02)
		b.use("cloth", Color(0.84, 0.80, 0.70))
		b.box(Vector3(q[0], 0.49, 0.48), Vector3(1.86, 0.18, 0.88), 0.06)
		b.box(Vector3(q[0] + 0.66, 0.62, 0.46), Vector3(0.40, 0.14, 0.62), 0.055, Basis(Vector3(0, 0, 1), 0.16))
		b.use("cloth", q[1])
		b.box(Vector3(q[0] - 0.22, 0.575, 0.48), Vector3(1.38, 0.05, 0.94), 0.02)
		b.box(Vector3(q[0] - 0.22, 0.40, 0.958), Vector3(1.38, 0.36, 0.02), 0.008)
		b.solid(Vector3(q[0], 0.4, 0.48), Vector3(1.94, 0.8, 0.98))
		b.use("varnish", MAHOGANY.lightened(0.05))                     # the berth above it, folded up, with its two chains
		b.box(Vector3(q[0], 2.02, 0.30), Vector3(1.88, 0.10, 0.80), 0.02, Basis(Vector3(1, 0, 0), -0.62))
		b.use("iron", BRASS)
		for s in [-0.8, 0.8]:
			b.tube([Vector3(q[0] + s, H - 0.1, 0.06), Vector3(q[0] + s, 1.82, 0.60)], 0.008, 0.008, 5)
	k.armchair(Vector3(2.05, 0, 0.55), 0.0, Color(0.09, 0.19, 0.17))
	b.use("varnish", MAHOGANY)
	b.box(Vector3(8.15, 0.42, 0.34), Vector3(1.0, 0.84, 0.56), 0.02)
	b.use("porcelain", Color(0.86, 0.84, 0.78))
	b.lathe(Vector3(8.15, 0.84, 0.36), [Vector2(0.09, 0), Vector2(0.20, 0.08), Vector2(0.23, 0.11), Vector2(0.19, 0.10), Vector2(0, 0.03)], 16)
	b.lathe(Vector3(8.48, 0.84, 0.30), [Vector2(0.06, 0), Vector2(0.10, 0.08), Vector2(0.05, 0.20), Vector2(0.07, 0.26), Vector2(0, 0.25)], 12)
	b.solid(Vector3(8.15, 0.5, 0.34), Vector3(1.0, 1.0, 0.6))
	b.use("iron", BRASS)                                               # the net for the hats, the rail by the windows
	for z in [0.10, 0.30]:
		b.tube([Vector3(1.1, 2.0, z), Vector3(2.9, 2.0, z)], 0.010, 0.010, 6)
	b.tube([Vector3(1.8, 0.98, Z - 0.07), Vector3(X - 0.3, 0.98, Z - 0.07)], 0.014, 0.014, 6)
	b.prop("Crate_Wooden", Vector3(8.4, 0, 2.45), 0.1, 0.55)
	b.use("varnish", Color(0.30, 0.17, 0.09))
	b.box(Vector3(7.55, 0.20, 2.62), Vector3(0.62, 0.40, 0.24), 0.04)
	k.rug(5.2, 1.95, 7.0, 0.85, 0.0, "rug_green")
	for x in [2.1, 4.0, 6.0, 8.1]:
		_bracket(Vector3(x, 1.72, Z), PI, 0.62, 4.0)
	_way_out(X - 1.05, Z)
	_bedside(6.0, 1.55, PI, 6.0, 1.50, Vector3(6.0, 1.0, 0.6))
	_inside(Vector2(X, Z), H, {"ambient": Color("6e5a46"), "amb": 0.40, "ambient_night": Color("5a4636"), "amb_night": 0.44, "sun": 0.2, "dust": 0.9, "mist": 0.02, "exposure": 1.24})

# ---------------------------------------------------------------- the loft over the water

func _loft() -> void:
	const H := 3.1
	const X := 8.0
	const Z := 6.2
	_room([0.0, 0.0, X, Z], H, [
		{"s": "s", "u": 1.3, "w": 1.05, "h": 2.1, "k": "front", "paint": Color("2e2a24")},
		{"s": "e", "u": 2.0, "w": 0.9, "y": 1.2, "h": 0.9, "k": "window", "paint": Color("6a6252"), "open": 0.5}],
		{"up": ["brick_brown", Color(0.50, 0.44, 0.41)], "dado": 0.0, "skirt": 0.0, "wood": PINE.darkened(0.4), "floor": ["deck", Color(0.46, 0.38, 0.31)], "ceiling": ["deck", Color(0.30, 0.25, 0.21)], "cornice": PINE.darkened(0.5)})
	b.use("varnish", PINE.darkened(0.45))                              # the beams, on two posts
	for z in [1.4, 3.1, 4.8]:
		b.box(Vector3(X * 0.5, H - 0.13, z), Vector3(X, 0.24, 0.20), 0.02)
	for x in [2.9, 5.6]:
		b.box(Vector3(x, H * 0.5, 3.1), Vector3(0.20, H, 0.20), 0.02)
		for s in [-1.0, 1.0]:
			b.box(Vector3(x + s * 0.36, H - 0.48, 3.1), Vector3(0.10, 0.95, 0.12), 0.01, Basis(Vector3(0, 0, 1), -s * 0.78))
		b.solid(Vector3(x, 1.5, 3.1), Vector3(0.24, 3, 0.24))
	# a bed of sacks with a sailcloth over it
	b.use("sack", Color(0.84, 0.72, 0.52))
	for q in [[5.9, 0.75, 0.0], [6.75, 0.75, 0.05], [7.45, 0.78, -0.04], [5.9, 1.30, 0.06], [6.75, 1.32, -0.05], [7.45, 1.30, 0.03]]:
		b.box(Vector3(q[0], 0.17, q[1]), Vector3(0.84, 0.34, 0.56), 0.13, Basis(Vector3.UP, q[2]))
	b.box(Vector3(7.42, 0.44, 1.02), Vector3(0.50, 0.24, 0.90), 0.11)
	b.use("cloth", Color(0.58, 0.54, 0.44))
	b.box(Vector3(6.35, 0.37, 1.02), Vector3(1.75, 0.07, 1.16), 0.03)
	b.use("cloth", Color(0.13, 0.20, 0.27))
	b.box(Vector3(6.1, 0.42, 1.02), Vector3(1.20, 0.06, 1.22), 0.028, Basis(Vector3.UP, 0.05))
	b.solid(Vector3(6.6, 0.3, 1.02), Vector3(2.4, 0.6, 1.25))
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for q in [[0.55, 0.55, 0], [1.50, 0.55, 0], [0.55, 0.55, 1], [0.55, 1.50, 0], [2.45, 0.55, 0], [1.98, 0.55, 1], [7.45, 5.65, 0], [7.45, 4.72, 0], [7.45, 5.2, 1]]:      # tea
		b.use("deck", Color(0.52, 0.41, 0.28).darkened(r.randf() * 0.2))
		var p := Vector3(q[0], 0.39 + q[2] * 0.78, q[1])
		b.box(p, Vector3(0.84, 0.76, 0.84), 0.012, Basis(Vector3.UP, r.randf_range(-0.06, 0.06)))
		b.use("iron", Color(0.34, 0.34, 0.34))
		for s in [-0.3, 0.3]:
			b.box(p + Vector3(s, 0, 0), Vector3(0.045, 0.775, 0.865), 0.004)
		b.solid(p, Vector3(0.9, 0.8, 0.9))
	k.sign_text("TEA", Vector3(1.50, 0.44, 0.985), 0.22, Color(0.16, 0.10, 0.07))
	for q in [[4.0, 0.5], [4.65, 0.55], [7.4, 3.6]]:
		b.prop("Barrel", Vector3(q[0], 0, q[1]), q[0] * 2.0, 0.85)
		b.solid(Vector3(q[0], 0.45, q[1]), Vector3(0.6, 0.9, 0.6))
	b.use("sack", Color(0.72, 0.60, 0.42))                             # a coil of rope, and the hoist with its hook
	for i in 4:
		b.tube([Vector3(4.6, 0.05 + i * 0.07, 5.3), Vector3(4.95, 0.05 + i * 0.07, 5.65), Vector3(4.6, 0.05 + i * 0.07, 6.0), Vector3(4.25, 0.05 + i * 0.07, 5.65), Vector3(4.6, 0.05 + i * 0.07, 5.3)], 0.035, 0.035, 6)
	b.tube([Vector3(4.25, H - 0.3, 3.1), Vector3(4.25, 2.35, 3.1)], 0.016, 0.016, 5)
	b.use("iron", Color(0.34, 0.35, 0.37))
	b.tube([Vector3(4.25, 2.37, 3.1), Vector3(4.25, 2.17, 3.1), Vector3(4.34, 2.09, 3.1), Vector3(4.40, 2.19, 3.1)], 0.018, 0.012, 6)
	b.lathe(Vector3(4.25, H - 0.50, 3.1), [Vector2(0, 0), Vector2(0.10, 0.02), Vector2(0.10, 0.16), Vector2(0, 0.18)], 12)
	_coats(Vector3(0.0, 1.85, 3.3), PI * 0.5, [Color(0.10, 0.12, 0.15), null, null])
	k.oil_lamp(Vector3(4.65, 0.78, 0.55), 1.0, 6.5)
	_bracket(Vector3(2.4, 1.9, Z), PI, 0.8, 6.0)
	_way_out(X - 1.3, Z)
	_bedside(6.1, 2.15, PI, 6.1, 2.05, Vector3(6.3, 0.85, 1.1))
	_inside(Vector2(X, Z), H, {"ambient": Color("6a6a66"), "amb": 0.58, "ambient_night": Color("4a4a4a"), "amb_night": 0.60, "sun": 0.5, "dust": 1.6, "mist": 0.05, "exposure": 1.28})

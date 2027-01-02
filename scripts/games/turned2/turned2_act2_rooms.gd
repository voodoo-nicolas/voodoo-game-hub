extends "res://scripts/games/turned2/turned2_rooms.gd"

## Turned (3D): the two new places of phase 1 (docs/turned2/PHASE1_SCRIPT.md): the old man's one low room in the house
## in the vines ("priest_house") and the inside of the old greenhouse in the park ("greenhouse").
## x runs east, z runs south, metres. Everything is mid-Victorian: cast iron, varnish, oil light, printed books.

const Glass := preload("res://scripts/games/turned2/turned2_glasshouse.gd")
const CLAY := Color(0.62, 0.33, 0.22)

# ---------------------------------------------------------------- the old man's house

func _priest_house() -> void:
	const H := 2.42
	var r := [0.0, 0.0, 6.4, 5.2]
	var smoke := Color(0.80, 0.73, 0.60)                              # limewash, brown from the lamp
	_room(r, H, [
		{"s": "s", "u": 3.2, "w": 0.98, "h": 2.02, "k": "open"},
		{"s": "s", "u": 5.2, "w": 1.0, "y": 0.92, "h": 0.98, "k": "window", "paint": Color("6b5a44")},
		{"s": "s", "u": 1.1, "w": 1.0, "y": 0.92, "h": 0.98, "k": "window", "paint": Color("6b5a44")}],
		{"up": ["limewash", smoke], "low": ["varnish", Color(0.24, 0.155, 0.105)], "dado": 0.92, "wood": DARKWOOD,
		"floor": ["floor", Color(0.66, 0.56, 0.48)], "ceiling": ["deck", Color(0.46, 0.37, 0.29)]})
	b.solid(Vector3(3.2, 1.0, 5.32), Vector3(1.0, 2.1, 0.14))          # you go out through the fade, not on foot
	b.use("varnish", Color(0.20, 0.13, 0.09))
	for z in [1.25, 2.65, 4.05]:
		b.box(Vector3(3.2, H - 0.09, z), Vector3(6.4, 0.18, 0.17), 0.02)
	# both leaves of the front door, one of them shown (turned2_act2.gd)
	for q in [["ph_shut", 0.0], ["ph_open", 1.75]]:
		var s: Array = a.single(q[0], Vector3(3.2, 0, 5.2), PI)
		s[1].room_door(Vector3.ZERO, 0.98, 2.02, 0.0, Color(0.21, 0.145, 0.10), q[1], 1.0)
		s[0].solids.clear()
	# books, floor to ceiling
	k.shelves(Vector3(1.02, 0, 0.0), 0.0, 1.95, 2.28, "books", 7, DARKWOOD, 0.30)
	k.shelves(Vector3(2.78, 0, 0.0), 0.0, 1.45, 2.28, "books", 7, DARKWOOD, 0.30)
	k.shelves(Vector3(0.0, 0, 1.42), PI * 0.5, 1.75, 2.28, "books", 7, DARKWOOD, 0.30)
	for q in [[0.55, 2.62, 3], [0.62, 4.72, 4], [1.9, 4.85, 3], [3.72, 0.32, 2], [6.0, 1.42, 4]]:      # and what the shelves cannot hold
		for i in q[2]:
			b.prop("Book_Stack_2" if i % 2 else "Book_Stack_1", Vector3(q[0] + 0.02 * (i % 2), i * 0.175, q[1]), i * 1.3 + q[0], 0.92)
		b.solid(Vector3(q[0], 0.3, q[1]), Vector3(0.3, 0.6, 0.3))
	# the writing desk: his notes, page after page
	_table(0.42, 3.42, 1.30, 0.66, 0.76, WALNUT, PI * 0.5, 2)
	b.use("varnish", WALNUT)                                          # a writing slope
	b.box(Vector3(0.40, 0.81, 3.42), Vector3(0.44, 0.03, 0.56), 0.006, Basis(Vector3(0, 0, 1), -0.16))
	for i in 9:
		b.use("sack", Color(1.32, 1.22, 0.98).darkened(0.10 * (i % 3)))
		var px: float = 0.30 + 0.14 * (i % 3) + k.rng.randf() * 0.04
		b.box(Vector3(px, 0.768 + i * 0.0025 + (0.045 if i in [4, 5] else 0.0), 2.98 + 0.115 * i), Vector3(0.21, 0.0016, 0.15), 0.0, Basis(Vector3.UP, k.rng.randf_range(-0.5, 0.5)))
	k.bottle(Vector3(0.22, 0.76, 3.86), 0.26)
	b.prop("CandleStick", Vector3(0.20, 0.76, 2.94), 0.4, 0.95)
	k.flame(Vector3(0.20, 0.915, 2.94), 0.05)
	k.lamp(Vector3(0.26, 1.06, 2.96), 0.42, 3.4, Color("ffa54e"), "candle")
	b.prop("Stool", Vector3(1.02, 0, 3.44), 0.4, 0.80)
	b.solid(Vector3(1.02, 0.25, 3.44), Vector3(0.36, 0.5, 0.36))
	# the table in the middle, and the lamp
	k.rug(3.75, 2.35, 2.5, 1.55, 0.0, "rug_red")
	_table(2.35, 2.15, 1.30, 0.84, 0.76, WALNUT)
	k.oil_lamp(Vector3(1.95, 0.76, 2.02), 1.05, 6.5)
	b.prop("Book_5", Vector3(2.22, 0.76, 1.92), 0.5, 1.5)
	b.prop("Mug", Vector3(2.82, 0.76, 1.90), 1.2, 0.8)
	_chair(3.28, 2.20, 1.78)
	var shut: Array = a.single("bundle", Vector3(2.52, 0.76, 2.42), 0.25)
	_bundle(shut[0], false)
	var open: Array = a.single("bundle_open", Vector3(2.52, 0.76, 2.42), 0.25)
	_bundle(open[0], true)
	# the iron stove, with a fire behind its door, and his armchair
	_stove(4.02, 0.62, 0.0, H)
	b.use("iron", Color(0.05, 0.045, 0.04))
	b.box(Vector3(4.02, 0.40, 0.872), Vector3(0.185, 0.185, 0.012))
	for i in 4:
		k.flame(Vector3(3.95 + i * 0.045, 0.315, 0.885), 0.10 + 0.03 * (i % 2))
	b.use("iron", Color(0.34, 0.35, 0.37))
	for i in 5:
		b.box(Vector3(3.94 + i * 0.04, 0.40, 0.892), Vector3(0.008, 0.19, 0.008))
	b.box(Vector3(4.17, 0.40, 0.96), Vector3(0.02, 0.21, 0.20), 0.008, Basis(Vector3.UP, 0.5))
	k.lamp(Vector3(4.02, 0.48, 1.10), 0.95, 3.8, Color("ff8a3a"), "fire")
	b.use("flagstone", Color(0.55, 0.53, 0.50))
	b.box(Vector3(4.02, 0.012, 0.72), Vector3(0.95, 0.03, 1.05), 0.008)
	b.prop("Pot_1", Vector3(4.02, 0.82, 0.60), 0.6, 0.62)
	b.prop("Bucket_Metal", Vector3(3.52, 0, 0.95), 0.4, 0.75)
	k.armchair(Vector3(4.86, 0, 2.02), -PI * 0.5 + 0.18, Color(0.17, 0.10, 0.065))
	# the narrow bed along the north wall
	_cot_bed(5.42, 0.50)
	var cover: Array = a.single("ph_cover", Vector3(5.42, 0, 0.50))
	_blanket(cover[0], true)
	var made: Array = a.single("ph_made", Vector3(5.42, 0, 0.50))
	_blanket(made[0], false)
	k.picture(Vector3(6.4, 1.62, 1.75), 0.42, 0.54, -PI * 0.5, 5)
	# the pale shape on the plaster where a cross hung for years; nail and all
	b.use("limewash", Color(1.12, 1.07, 0.96))
	b.box(Vector3(6.397, 1.56, 3.62), Vector3(0.006, 0.62, 0.085))
	b.box(Vector3(6.397, 1.68, 3.62), Vector3(0.0062, 0.085, 0.40))
	b.use("iron", IRON)
	b.box(Vector3(6.385, 1.835, 3.62), Vector3(0.035, 0.012, 0.012))
	b.prop("Chest_Wood", Vector3(6.06, 0, 3.62), -PI * 0.5, 0.78)
	b.solid(Vector3(6.06, 0.28, 3.62), Vector3(0.62, 0.56, 1.0))
	# a jug and bowl on a stand by the east window
	b.prop("Nightstand_Shelf", Vector3(5.95, 0, 4.92), PI, 0.72)
	b.use("porcelain", Color(0.90, 0.90, 0.88))
	b.lathe(Vector3(5.92, 0.872, 4.90), [Vector2(0.05, 0), Vector2(0.075, 0.05), Vector2(0.07, 0.12), Vector2(0.04, 0.18), Vector2(0.05, 0.23), Vector2(0.045, 0.23), Vector2(0.03, 0.18)], 12)
	b.solid(Vector3(5.95, 0.45, 4.95), Vector3(0.55, 0.9, 0.35))
	# herbs, tied with thread, on strings from beam to beam
	for q in [[1.55, 1.25], [2.45, 1.25], [4.95, 1.25], [1.25, 2.65], [2.6, 2.65], [4.35, 2.65], [5.15, 2.65], [5.85, 2.65]]:
		b.use("sack", Color(0.75, 0.66, 0.48))
		b.tube([Vector3(q[0], H - 0.20, q[1]), Vector3(q[0] + 0.05, H - 0.27, q[1] + 0.7), Vector3(q[0], H - 0.20, q[1] + 1.4)], 0.004, 0.004, 4)
		for i in 5:
			var zz: float = q[1] + 0.18 + i * 0.26
			var y: float = H - 0.215 - 0.055 * sin(PI * (i + 0.7) / 5.4)
			_herb(Vector3(q[0] + 0.03, y, zz), int(q[0] * 7.0 + q[1] * 3.0) + i)
	# boards over the windows, nailed up in a hurry
	for w in 2:
		var x: float = [1.2, 5.3][w]
		for i in 5:
			b.use("deck", Color(0.62, 0.50, 0.38).darkened(k.rng.randf() * 0.3))
			var tilt: float = k.rng.randf_range(-0.07, 0.07)
			b.box(Vector3(x + k.rng.randf_range(-0.04, 0.04), 1.02 + i * 0.20, 5.135), Vector3(1.24, 0.165, 0.024), 0.004, Basis(Vector3(0, 0, 1), tilt))
			b.use("iron", IRON)
			for s in [-0.55, 0.55]:
				b.box(Vector3(x + s, 1.02 + i * 0.20 + tilt * s, 5.12), Vector3(0.014, 0.014, 0.012))
	# the drop on the floorboards
	var drip: Array = a.single("ph_drip", Vector3(2.62, 0.004, 3.42))
	drip[1].splash(drip[0], Vector3.ZERO, 0.028, 4)
	# what the open door shows: the path and the trees
	b.use("dirt", Color(0.40, 0.38, 0.36))
	b.quad(Vector3(-6, -0.04, 16), Vector3(13, -0.04, 16), Vector3(13, -0.04, 5.42), Vector3(-6, -0.04, 5.42))
	for q in [[0.4, 9.4, 7.0], [5.6, 10.6, 8.0], [3.0, 13.2, 9.0], [8.6, 9.0, 7.0]]:
		k.tree(Vector3(q[0], 0, q[1]), q[2], 0.5, Color(0.7, 0.78, 0.7), false, 1)
	for i in 22:
		k.grass(Vector3(k.rng.randf_range(-1.0, 8.0), -0.03, k.rng.randf_range(5.8, 11.0)), k.rng.randf_range(0.4, 0.8), 3 + i % 2, Color(0.6, 0.7, 0.6))
	a.spawn("door", 3.30, 4.10, PI)
	a.spawn("bedside", 4.06, 1.50, 0.1)                      # where she gets up (the story file: "area:priest_house:bedside")
	a.spot("oldman", 3.86, 3.02, 0.0)
	a.spot("oldman_dusk", 4.05, 3.35, PI)
	a.spot("oldman_door", 3.86, 4.45, PI)
	a.spot("visitor", 2.36, 3.42, 0.6)
	a.spot("doorway", 3.2, 4.75, PI)
	a.spot("oldman_desk", 1.32, 3.02, -1.9)                # at his notes, his back to her
	a.spot("leaving", 2.86, 3.55, 0.25)
	a.spot("aside", 2.36, 3.36, 0.45)                      # out of the shopkeeper's way when he goes
	a.spot("he_goes", 3.12, 4.05, PI + 0.5)
	a.spot("stove", 4.02, 0.88, 0.0, 0.42)
	a.spot("drip", 2.62, 3.42, 0.0, 0.01)
	a.spots["armchair_sit"] = [Vector3(4.62, -0.04, 2.06), -PI * 0.5 + 0.18]
	a.spots["chair_sit"] = [Vector3(3.47, 0.0, 2.16), 1.78]
	a.spots["phbed_lie"] = [Vector3(5.42, 0.50, 0.50), -PI * 0.5]
	a.spots["phbed_shot"] = [Vector3(4.55, 1.72, 1.98), Vector3(5.72, 0.52, 0.42), 44.0]
	a.use("ph_books", 1.15, 0.88, "look", 0.85, 1.4, Vector3(1.15, 1.45, 0.30))
	a.use("ph_herbs", 4.55, 3.35, "look", 0.70, 1.9, Vector3(4.55, 1.98, 3.35))
	a.use("ph_notes", 1.05, 3.05, "look", 0.80, 1.0, Vector3(0.45, 0.98, 3.42))
	a.use("ph_wall", 5.45, 3.95, "look", 0.75, 1.6, Vector3(6.34, 1.60, 3.62))
	a.use("ph_window", 1.45, 4.35, "look", 0.80, 1.4, Vector3(1.2, 1.42, 5.10))
	a.use("ph_door", 3.2, 4.62, "door", 0.72, 1.3, Vector3(3.2, 1.30, 5.12))
	a.bounds = AABB(Vector3(0, -1, 0), Vector3(6.4, 3.6, 5.2))
	a.look = {"indoor": true, "ambient": Color("8d8a7c"), "amb": 0.40, "ambient_night": Color("4c4636"), "amb_night": 0.62, "dust": 1.0, "mist": 0.045, "cover": 0.6, "sun": 0.8, "exposure": 1.22}

## A narrow iron bedstead, head to the east. (x, z) = its middle.
func _cot_bed(x: float, z: float) -> void:
	b.use("iron", Color(0.30, 0.31, 0.33))
	for e in [[0.93, 1.02], [-0.93, 0.72]]:
		for s in [-0.38, 0.38]:
			b.lathe(Vector3(x + e[0], 0, z + s), [Vector2(0.018, 0), Vector2(0.018, e[1]), Vector2(0.03, e[1] + 0.02), Vector2(0.03, e[1] + 0.045), Vector2(0, e[1] + 0.07)], 7)
		b.tube([Vector3(x + e[0], e[1] - 0.03, z - 0.38), Vector3(x + e[0], e[1] + 0.05, z), Vector3(x + e[0], e[1] - 0.03, z + 0.38)], 0.012, 0.012, 6)
		for i in 5:
			b.tube([Vector3(x + e[0], 0.34, z - 0.25 + i * 0.125), Vector3(x + e[0], e[1] - 0.01, z - 0.25 + i * 0.125)], 0.007, 0.007, 5)
	for s in [-0.38, 0.38]:
		b.box(Vector3(x, 0.32, z + s), Vector3(1.86, 0.045, 0.03), 0.006)
	b.use("sack", Color(1.02, 0.95, 0.80))
	b.box(Vector3(x, 0.41, z), Vector3(1.82, 0.14, 0.76), 0.045)
	b.use("cloth", Color(0.84, 0.80, 0.71))
	b.box(Vector3(x + 0.72, 0.515, z), Vector3(0.34, 0.12, 0.58), 0.05, Basis(Vector3(0, 0, 1), 0.12))
	b.solid(Vector3(x, 0.35, z), Vector3(1.95, 0.7, 0.85))

## The grey blanket: flat over the bed, or over somebody who sleeps there. Drawn round the bed's middle.
func _blanket(q, sleeper: bool) -> void:
	q.use("cloth", Color(0.30, 0.31, 0.30))
	var nx := 17
	var nz := 13
	var pt := func(i: int, j: int) -> Vector3:
		var u := float(i) / (nx - 1)
		var v := float(j) / (nz - 1)
		var px := lerpf(-0.90, 0.42, u)
		var pz := lerpf(-0.45, 0.47, v)
		var y := 0.488 + 0.010 * sin(u * 19.0 + v * 7.0) + 0.008 * sin(v * 23.0 - u * 5.0)
		if sleeper:
			var toes := exp(-pow((u - 0.10) / 0.09, 2.0))
			var across := (pz + 0.02) / lerpf(lerpf(0.17, 0.26, u), 0.27, toes)
			var bulge := lerpf(0.12, 0.31, smoothstep(0.05, 0.62, u)) * (1.0 - 0.18 * smoothstep(0.62, 1.0, u)) + 0.15 * toes      # (bed_lid() in turned2_mats.gd is the same shape)
			y += bulge * exp(-across * across) + 0.014 * sin(u * 31.0 + v * 11.0) * exp(-across * across)
		if absf(pz) > 0.39:
			y -= (absf(pz) - 0.39) * 2.4
		return Vector3(px, y, pz)
	for i in nx - 1:
		for j in nz - 1:
			q.quad(pt.call(i, j + 1), pt.call(i + 1, j + 1), pt.call(i + 1, j), pt.call(i, j))
	q.use("cloth", Color(0.80, 0.76, 0.67))
	for j in nz - 1:
		var p0: Vector3 = pt.call(nx - 1, j)
		var p1: Vector3 = pt.call(nx - 1, j + 1)
		q.quad(p1 + Vector3(-0.02, 0.012, 0), p1 + Vector3(0.10, 0.004, 0), p0 + Vector3(0.10, 0.004, 0), p0 + Vector3(-0.02, 0.012, 0))

## The watch in its cloth, tied up or folded back. The mark on its back is only "a mark" (its look is not decided):
## a ring cut into the silver, too fine to read.
func _bundle(q, open: bool) -> void:
	q.use("cloth", Color(0.62, 0.57, 0.47))
	if not open:
		q.box(Vector3(0, 0.030, 0), Vector3(0.115, 0.055, 0.095), 0.024)
		q.box(Vector3(0.02, 0.062, 0.004), Vector3(0.050, 0.018, 0.034), 0.008, Basis(Vector3.UP, 0.7))
		return
	q.sheet(26, 24, func(u: float, v: float) -> Vector3:          # folded back, still in waves; flat where the watch lies (act2)
		var x := u * 2.0 - 1.0
		var z := 1.0 - v * 2.0
		var far := smoothstep(0.22, 0.9, maxf(absf(x), absf(z)))
		return Vector3(x * 0.125 + 0.008 * sin(z * 5.0), 0.004 + 0.012 * (0.5 + 0.5 * sin(x * 7.0 + z * 4.0)) * far, z * 0.115 + 0.008 * sin(x * 6.0)), Vector2(0.25, 0.23))

func _herb(p: Vector3, n: int) -> void:
	var s: float = k.rng.randf_range(0.10, 0.15)
	var tint: Color = [Color(0.62, 0.64, 0.42), Color(0.72, 0.60, 0.38), Color(0.55, 0.50, 0.62), Color(0.52, 0.60, 0.46), Color(0.68, 0.52, 0.42)][n % 5]
	var t0: float = k.rng.randf() * PI
	for i in 3:
		var t := t0 + i * PI / 3.0
		k.card(p - Vector3(0, s * 0.95, 0), Vector3(cos(t), 0, sin(t)) * s * 0.52, Vector3(0, -s, 0), [3, 4, 2, 4, 3][n % 5], tint, 0.12)
	b.use("sack", Color(0.85, 0.78, 0.60))
	b.lathe(p + Vector3(0, -0.028, 0), [Vector2(0.010, 0), Vector2(0.012, 0.008), Vector2(0.010, 0.016), Vector2(0.004, 0.03)], 6)

# ---------------------------------------------------------------- the greenhouse, inside

func _greenhouse() -> void:
	a.indoor = false                                                   # the sky and the moon come in
	a.close = true
	b.wet = 0.5
	# the dark park all round it
	b.use("grass", Color(0.42, 0.46, 0.42))
	for i in 5:
		for j in 6:
			b.quad(Vector3(-19 + i * 9, -0.03, -13 + (j + 1) * 7.5), Vector3(-10 + i * 9, -0.03, -13 + (j + 1) * 7.5), Vector3(-10 + i * 9, -0.03, -13 + j * 7.5), Vector3(-19 + i * 9, -0.03, -13 + j * 7.5))
	for q in [[-4.6, 3.0, 10.0], [-5.4, 11.0, 11.0], [11.4, 6.0, 10.5], [12.2, 14.5, 11.0], [2.0, 20.6, 11.0], [7.4, 21.5, 9.0], [-2.4, -6.5, 9.0], [9.6, -7.0, 9.5]]:
		k.tree(Vector3(q[0], 0, q[1]), q[2], 0.45, Color(0.62, 0.70, 0.62), false, 1)
	b.wet = 0.25
	Glass.frame(b, k, 1.25)
	b.solid(Vector3(3.9, 1.3, -0.15), Vector3(0.9, 2.6, 0.12))          # out through the fade, not on foot
	# the floor: flags down the middle, a wide place at the end; the beds at the sides
	b.use("flagstone", Color(0.62, 0.63, 0.60))
	for i in 10:
		var z := i * 1.4
		b.quad(Vector3(0.1, 0, z + 1.4), Vector3(6.9, 0, z + 1.4), Vector3(6.9, 0, z), Vector3(0.1, 0, z))
	for s in [-1.0, 1.0]:
		var cx: float = 3.5 + s * 2.32
		var x_in: float = 3.5 + s * 1.36
		b.use("brick_brown", Color(0.62, 0.55, 0.50))
		b.box(Vector3(x_in, 0.24, 5.0), Vector3(0.12, 0.48, 7.2), 0.0)
		for z in [1.4, 8.6]:
			b.box(Vector3(cx, 0.24, z), Vector3(1.96, 0.48, 0.12), 0.0)
		b.use("ashlar", Color(0.52, 0.54, 0.50))
		b.box(Vector3(x_in, 0.50, 5.0), Vector3(0.20, 0.05, 7.4), 0.012)
		b.use("dirt", Color(0.52, 0.47, 0.42))
		for i in 6:
			var z0 := 1.46 + i * 1.18
			var h0 := 0.43 + 0.05 * sin(i * 2.1 + s)
			b.quad(Vector3(cx - 0.98, h0, z0 + 1.18), Vector3(cx + 0.98, h0, z0 + 1.18), Vector3(cx + 0.98, 0.43 + 0.05 * sin((i - 1) * 2.1 + s), z0), Vector3(cx - 0.98, 0.43 + 0.05 * sin((i - 1) * 2.1 + s), z0))
		b.solid(Vector3(cx - s * 0.04, 0.5, 5.0), Vector3(2.0, 1.0, 7.4))
	# what grew here
	for q in [[1.25, 2.6, 2.6], [5.85, 3.9, 3.1], [1.1, 6.4, 3.3], [5.95, 7.4, 2.5]]:
		_dead_palm(Vector3(q[0], 0.42, q[1]), q[2])
	for q in [[5.6, 2.1], [1.4, 4.4], [5.9, 5.6], [1.5, 7.9], [0.9, 3.4], [6.2, 2.9]]:
		k.leaf_ball(Vector3(q[0], 0.78, q[1]), 0.34, 9, 2, Color(0.62, 0.54, 0.46), 0.34)
		k.leaf_ball(Vector3(q[0], 0.66, q[1]), 0.30, 7, 5, Color(0.60, 0.48, 0.36), 0.22)
	for i in 26:
		k.grass(Vector3(3.5 + (1.0 if i % 2 else -1.0) * k.rng.randf_range(1.5, 3.1), 0.44, k.rng.randf_range(1.6, 8.4)), k.rng.randf_range(0.22, 0.42), 3 + i % 2, Color(0.62, 0.56, 0.42))
	for i in 34:
		var at := Vector3(k.rng.randf_range(0.5, 6.5), 0.0, k.rng.randf_range(0.4, 13.6))
		var wide: float = k.rng.randf_range(0.5, 0.95)
		if at.distance_to(Vector3(3.6, 0, 11.4)) > 1.5:        # (not where he lies)
			k.fallen(at, wide)
	for q in [[0.25, 2.8], [6.75, 5.6], [0.25, 9.8], [6.75, 11.2]]:       # dry creepers up the ribs, along the roof and down again
		_creeper(q[0], q[1])
	# the stove nobody has lit in years, its pipe up through the roof
	_cold_stove(0.98, 9.75)
	# the end: potting bench, clay pots, a can
	b.prop("Workbench", Vector3(6.28, 0, 11.9), -PI * 0.5, 0.95, Color(0.42, 0.40, 0.37))
	b.solid(Vector3(6.28, 0.45, 11.9), Vector3(0.8, 0.9, 1.9))
	for q in [[6.2, 0.86, 11.3, 0.9], [6.35, 0.86, 11.75, 0.7], [6.15, 0.86, 12.4, 1.0]]:
		_pot(Vector3(q[0], q[1], q[2]), q[3], q[2] > 12.0)
	for q in [[5.55, 0.0, 13.35, 1.5], [6.1, 0.0, 13.45, 1.2], [5.1, 0.0, 13.5, 1.1], [5.75, 0.0, 9.35, 1.4], [6.4, 0.0, 9.7, 1.7], [1.1, 0.0, 13.3, 1.8], [1.75, 0.0, 13.5, 1.2], [0.6, 0.0, 12.4, 1.4]]:
		_pot(Vector3(q[0], q[1], q[2]), q[3], int(q[2] * 10.0) % 3 != 0)
	b.solid(Vector3(5.6, 0.4, 13.45), Vector3(1.6, 0.8, 0.5))
	b.solid(Vector3(6.1, 0.4, 9.5), Vector3(1.0, 0.8, 0.6))
	b.solid(Vector3(1.2, 0.4, 13.2), Vector3(1.6, 0.8, 0.9))
	for i in 3:                                                         # stacked pots, fallen over
		b.use("limewash", CLAY.darkened(0.1 * i))
		b.lathe(Vector3(4.75 + i * 0.13, 0.085, 13.05), [Vector2(0.055, 0), Vector2(0.080, 0.13), Vector2(0.090, 0.13), Vector2(0.090, 0.155), Vector2(0.075, 0.155), Vector2(0.05, 0.02)], 11, Basis(Vector3(0, 0, 1), -PI * 0.5 + 0.1))
	b.prop("Bucket_Metal", Vector3(1.95, 0, 9.35), 0.7, 0.9)
	for i in 5:                                                         # glass that came down
		b.mat = "pane"
		b.tint(Color(0.2 * i, 1, 1))
		var gx: float = k.rng.randf_range(2.6, 4.6)
		var gz: float = k.rng.randf_range(2.0, 9.0)
		b.quad(Vector3(gx, 0.012, gz + 0.12), Vector3(gx + 0.17, 0.012, gz + 0.06), Vector3(gx + 0.12, 0.012, gz - 0.10), Vector3(gx - 0.03, 0.012, gz - 0.04))
		b.mat = "s"
	# where he lies: his back against a low brick planter
	b.use("brick_brown", Color(0.60, 0.52, 0.47))
	b.box(Vector3(2.42, 0.21, 11.72), Vector3(0.78, 0.42, 1.25), 0.0)
	b.use("ashlar", Color(0.52, 0.54, 0.50))
	b.box(Vector3(2.42, 0.44, 11.72), Vector3(0.90, 0.06, 1.37), 0.014)
	b.use("dirt", Color(0.45, 0.40, 0.36))
	b.box(Vector3(2.42, 0.475, 11.72), Vector3(0.70, 0.03, 1.16), 0.0)
	k.leaf_ball(Vector3(2.38, 0.72, 11.5), 0.26, 8, 2, Color(0.60, 0.52, 0.45), 0.30)
	b.solid(Vector3(2.42, 0.4, 11.72), Vector3(0.9, 0.8, 1.37))
	b.solid(Vector3(3.75, 0.2, 11.72), Vector3(1.7, 0.7, 0.5))
	_aloe(Vector3(3.14, 0.0, 12.50))
	b.solid(Vector3(3.14, 0.2, 12.50), Vector3(0.4, 0.8, 0.4))
	k.splash(b, Vector3(3.86, 0.004, 11.58), 0.36, 12)
	k.splash(b, Vector3(3.40, 0.006, 11.44), 0.17, 6)
	for i in 13:                                                       # the way he came
		k.splash(b, Vector3(3.5 + 0.22 * sin(i * 1.7), 0.004, 0.7 + i * 0.80), 0.020 + 0.012 * (i % 3), 2)
	k.splash(b, Vector3(3.92, 0.004, 9.9), 0.11, 5)
	k.lamps.append({"pos": Vector3(3.7, 2.75, 10.6), "color": Color("a9c6de"), "energy": 0.85, "range": 4.6, "kind": "moon", "halo": false, "fog": 0.6})
	k.lamps.append({"pos": Vector3(3.5, 3.0, 4.0), "color": Color("93b4cf"), "energy": 0.50, "range": 5.5, "kind": "moon", "halo": false, "fog": 0.5, "shadow": false})
	a.spawn("door", 3.5, 2.05, 0.0)
	a.spots["in_behind"] = [Vector3(3.15, 0.0, 0.62), 0.0]
	a.spots["hunter"] = [Vector3(3.75, 0.02, 11.72), PI * 0.5]
	a.spot("kneel", 3.62, 10.72, 0.0)
	a.spot("wait", 4.05, 7.1, 0.0)
	a.spot("come", 4.55, 10.35, -0.5)
	a.spot("after", 3.55, 10.35, 0.0)
	a.spot("turned", 3.70, 10.45, PI)                      # she has turned round to the man from the bar
	a.spot("eye", 3.60, 10.86, 0.0, 1.06)
	a.use("greenhouse_exit", 3.85, 0.65, "door", 0.95, 1.4, Vector3(3.9, 1.35, 0.0))
	for q in [["gh1", 0.3, 2.4], ["gh2", 5.2, 6.8], ["gh3", 7.4, 8.8], ["gh4", 9.0, 13.8]]:
		a.trigger(q[0], 0.0, q[1], 7.0, q[2])
	a.bounds = AABB(Vector3(0, -1, -0.2), Vector3(7, 6, 14.2))
	a.look = {"fog": 0.020, "mist": 0.050, "cover": 0.24, "wet": 0.35, "rain": 0.0, "leaves": 0.0, "dust": 0.8, "wind": 0.15, "fog_night": Color("1a2f38"), "exposure": 1.0, "night_exposure": 2.2, "moon": 2.3, "amb_out": 2.0}

func _dead_palm(p: Vector3, h: float) -> void:
	b.use("bark", Color(0.62, 0.55, 0.48))
	var lean := Vector3(k.rng.randf_range(-0.12, 0.12), 0, k.rng.randf_range(-0.12, 0.12))
	var path: Array = []
	for i in 5:
		path.append(p + Vector3(0, h * 0.62 * i / 4.0, 0) + lean * float(i * i) / 8.0)
	b.tube(path, 0.075, 0.055, 7)
	for i in 7:
		var y: float = h * 0.62 * i / 7.0
		b.lathe(p + Vector3(0, y, 0) + lean * pow(i / 7.0 * 4.0, 2.0) / 8.0, [Vector2(0.075, 0), Vector2(0.095, 0.05), Vector2(0.07, 0.07)], 7)
	var top: Vector3 = path[4]
	for i in 13:                                                       # the fronds have dried and hang
		var t: float = TAU * i / 13.0 + k.rng.randf() * 0.4
		_dry_frond(top, Vector3(cos(t), 0, sin(t)), h * k.rng.randf_range(0.34, 0.52), k.rng.randf_range(0.5, 1.5))

## One dead palm leaf: a thin rib that bends over, its leaflets hanging down on both sides (the middle frond of the fern picture).
func _dry_frond(from: Vector3, d: Vector3, ln: float, droop: float) -> void:
	var side := d.cross(Vector3.UP).normalized()
	var way: Array = []
	for q in 6:
		var x := q / 5.0
		way.append(from + d * ln * (x * 0.92 - 0.30 * x * x * droop * 0.6) + Vector3(0, ln * (0.55 * x - 0.95 * droop * x * x), 0))
	b.use("bark", Color(0.62, 0.50, 0.34))
	b.tube(way, 0.012, 0.003, 4)
	var cell: Rect2 = k.cell_uv(4)
	var was: String = b.mat
	b.mat = "leaf"
	var shade: float = k.rng.randf_range(0.62, 1.0)
	b.tint(Color(0.74 * shade, 0.60 * shade, 0.44 * shade))
	for q in 5:
		var y0 := cell.position.y + cell.size.y * lerpf(0.66, 0.19, q / 5.0)
		var y1 := cell.position.y + cell.size.y * lerpf(0.66, 0.19, (q + 1) / 5.0)
		for s in [-1.0, 1.0]:
			var w: Vector3 = (side * float(s) * 0.62 + Vector3.DOWN * 0.78) * ln * 0.20
			var w0 := w * sin(PI * lerpf(0.22, 0.92, q / 5.0))
			var w1 := w * sin(PI * lerpf(0.22, 0.92, (q + 1) / 5.0))
			var mid := cell.position.x + cell.size.x * 0.515
			var out := mid + cell.size.x * 0.085 * float(s)
			b.quad(way[q], way[q] + w0, way[q + 1] + w1, way[q + 1], [Vector2(mid, y0), Vector2(out, y0), Vector2(out, y1), Vector2(mid, y1)], 0.15, 0.15)
	b.mat = was

func _creeper(x: float, z: float) -> void:
	b.use("bark", Color(0.48, 0.42, 0.36))
	var s := 1.0 if x < 3.5 else -1.0
	var way: Array = [Vector3(x, 0.4, z), Vector3(x + s * 0.03, 1.5, z + 0.1), Vector3(x, Glass.EAVES, z)]
	for i in range(1, 5):
		var q := Glass.arch((i / 9.0) if s > 0.0 else 1.0 - i / 9.0)
		way.append(Vector3(q.x, q.y - 0.06, z + 0.09 * sin(i * 2.0)))
	b.tube(way, 0.020, 0.008, 5)
	for i in way.size():
		var p: Vector3 = way[i]
		for j in 3:
			var ln: float = k.rng.randf_range(0.18, 0.36)
			k.card(p + Vector3(k.rng.randf_range(-0.1, 0.1) + s * 0.05, -ln * 0.8, k.rng.randf_range(-0.3, 0.3)), Vector3(0.10, 0, k.rng.randf_range(-0.08, 0.08)), Vector3(0, -ln, 0), 2 if j else 1, Color(0.62, 0.52, 0.42), 0.35)
		if i >= 3:
			var drop: float = k.rng.randf_range(0.4, 1.0)
			b.use("bark", Color(0.48, 0.42, 0.36))
			b.tube([p, p + Vector3(0.05, -drop * 0.5, 0.04), p + Vector3(0.0, -drop, 0.02)], 0.007, 0.003, 4)

func _cold_stove(x: float, z: float) -> void:
	b.use("iron", Color(0.42, 0.27, 0.20))                             # rust
	b.lathe(Vector3(x, 0, z), [Vector2(0.30, 0), Vector2(0.30, 0.05), Vector2(0.22, 0.10), Vector2(0.26, 0.18), Vector2(0.24, 0.50), Vector2(0.27, 0.86), Vector2(0.29, 0.90), Vector2(0.16, 1.00), Vector2(0.10, 1.04)], 14)
	b.box(Vector3(x + 0.24, 0.42, z), Vector3(0.05, 0.26, 0.24), 0.012)
	b.box(Vector3(x + 0.24, 0.72, z), Vector3(0.05, 0.14, 0.20), 0.012)
	b.tube([Vector3(x, 1.02, z), Vector3(x, 2.4, z), Vector3(x + 0.10, 3.0, z), Vector3(x + 0.10, 4.35, z)], 0.075, 0.075, 9)
	for y in [1.5, 2.2]:
		b.lathe(Vector3(x, y, z), [Vector2(0.076, 0), Vector2(0.092, 0.01), Vector2(0.092, 0.03), Vector2(0.076, 0.04)], 9)
	b.solid(Vector3(x, 0.8, z), Vector3(0.62, 1.6, 0.62))

func _pot(p: Vector3, s: float, dead: bool) -> void:
	b.use("limewash", CLAY.darkened(k.rng.randf() * 0.25))
	b.lathe(p, [Vector2(0.065 * s, 0), Vector2(0.095 * s, 0.150 * s), Vector2(0.108 * s, 0.150 * s), Vector2(0.108 * s, 0.185 * s), Vector2(0.092 * s, 0.185 * s), Vector2(0.088 * s, 0.155 * s), Vector2(0, 0.150 * s)], 12)
	if dead:
		k.leaf_ball(p + Vector3(0, 0.27 * s, 0), 0.10 * s, 5, 2, Color(0.60, 0.50, 0.42), 0.15 * s)

## Thick grey leaves in a broken pot: the one plant that is still alive.
func _aloe(p: Vector3) -> void:
	b.use("limewash", CLAY)
	b.lathe(p, [Vector2(0.105, 0), Vector2(0.150, 0.23), Vector2(0.172, 0.23), Vector2(0.172, 0.285), Vector2(0.150, 0.285), Vector2(0.142, 0.23), Vector2(0.10, 0.02)], 14, Basis.IDENTITY, 0.6, TAU - 0.7)
	b.box(p + Vector3(0.24, 0.012, -0.10), Vector3(0.12, 0.018, 0.09), 0.004, Basis(Vector3.UP, 0.8) * Basis(Vector3(0, 0, 1), 0.12))
	b.use("dirt", Color(0.45, 0.38, 0.32))
	b.lathe(p + Vector3(0, 0.02, 0), [Vector2(0.10, 0), Vector2(0.135, 0.17), Vector2(0.06, 0.215), Vector2(0, 0.22)], 12)
	for i in 17:
		var ring := 0 if i < 5 else (1 if i < 11 else 2)
		var t: float = i * 2.4
		var d := Vector3(cos(t), 0, sin(t))
		var up: float = [0.36, 0.30, 0.19][ring]
		var out: float = [0.07, 0.17, 0.27][ring]
		var root := p + Vector3(0, 0.22, 0) + d * 0.025
		b.use("porcelain", Color(0.27, 0.37, 0.29).lerp(Color(0.36, 0.44, 0.38), k.rng.randf()))
		b.tube([root, root + d * out * 0.45 + Vector3(0, up * 0.52, 0), root + d * out * 0.85 + Vector3(0, up * 0.88, 0), root + d * out + Vector3(0, up * 1.02, 0)], 0.027, 0.003, 7)

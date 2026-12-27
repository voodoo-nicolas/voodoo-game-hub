extends RefCounted

## Throttle: the bikes and the riders, modelled in code (the 3D library has no motorcycle).
## A bike is a few meshes that move against each other: body (sinks on its springs), fork and bars (turn), two wheels
## (roll). A rider is a body, a head and eight limb pieces that BikeView (throttle_world.gd) poses every frame, so he
## stands up over a jump, puts a foot out in a slide and lets go of the bars for a trick.
## Local space: forward = -z, up = +y, metres, origin on the ground between the wheels.

const S3 = preload("res://scripts/games/throttle/throttle_shapes.gd")

const R := 0.36                                   # wheel radius
const FRONT := Vector3(0, R, -0.80)
const REAR := Vector3(0, R, 0.70)
const HEAD := Vector3(0, 1.03, -0.43)             # where the fork turns
const GRIP := Vector3(0.37, 1.25, -0.33)          # a hand
const PEG := Vector3(0.21, 0.45, 0.14)            # a foot
const HIP := Vector3(0, 1.2, 0.27)                # sitting
const ARM := [0.31, 0.30]
const LEG := [0.44, 0.45]

## Looks only: every bike rides the same.
const BIKES := [
	{"id": "ridge", "name": "Ridge 250", "price": 0},
	{"id": "ranger", "name": "Trail Ranger", "price": 400},
	{"id": "retro", "name": "Old Thumper", "price": 600},
	{"id": "volt", "name": "Volt E", "price": 900},
	{"id": "jet", "name": "Jet Hopper", "price": 1400},
	{"id": "dino", "name": "Dino Digger", "price": 1800},
	{"id": "bones", "name": "Bone Rattler", "price": 2400},
	{"id": "gold", "name": "Golden Kick", "price": 0, "need": "golds6"},
]
const RIDERS := [
	{"id": "racer", "name": "Racer", "price": 0},
	{"id": "comet", "name": "Comet", "price": 0},
	{"id": "cowboy", "name": "Cowhand", "price": 350},
	{"id": "ninja", "name": "Ninja", "price": 500},
	{"id": "robot", "name": "Robot", "price": 800},
	{"id": "astro", "name": "Astronaut", "price": 1000},
	{"id": "dino", "name": "Dino Kid", "price": 1200},
	{"id": "bones", "name": "Skeleton", "price": 1600},
	{"id": "champ", "name": "Champion", "price": 0, "need": "masters"},
]
const PAINTS := [
	{"id": "red", "name": "Red", "col": Color("e5322a"), "price": 0},
	{"id": "blue", "name": "Blue", "col": Color("1f7bff"), "price": 0},
	{"id": "green", "name": "Green", "col": Color("35c13a"), "price": 0},
	{"id": "yellow", "name": "Yellow", "col": Color("ffcc14"), "price": 0},
	{"id": "orange", "name": "Orange", "col": Color("ff7a14"), "price": 0},
	{"id": "purple", "name": "Purple", "col": Color("9a45e6"), "price": 0},
	{"id": "teal", "name": "Teal", "col": Color("12c4b4"), "price": 150},
	{"id": "pink", "name": "Pink", "col": Color("ff5fa8"), "price": 150},
	{"id": "white", "name": "White", "col": Color("f2f4f7"), "price": 200},
	{"id": "black", "name": "Black", "col": Color("23252c"), "price": 200},
	{"id": "lime", "name": "Lime", "col": Color("b6f01e"), "price": 300},
	{"id": "copper", "name": "Copper", "col": Color("c8703a"), "price": 0, "need": "medals10", "shine": true},
	{"id": "chrome", "name": "Chrome", "col": Color("c9d3df"), "price": 0, "need": "tricks500", "shine": true},
]
const GRID := [Color("e5322a"), Color("1f7bff"), Color("35c13a"), Color("ffcc14"), Color("9a45e6"), Color("ff7a14")]

const STEEL := Color("9aa2ad")
const DARK := Color("24262c")
const RUBBER := Color("1b1c20")

static func info(list: Array, id: String) -> Dictionary:
	for x in list:
		if x.id == id:
			return x
	return list[0]

static func paint(i: int) -> Color:
	return GRID[posmod(i, GRID.size())]

## A flat panel with four corners and a little thickness.
## Which strokes make each digit: top, upper left, upper right, middle, lower left, lower right, foot.
const STROKES := ["1110111", "0010010", "1011101", "1011011", "0111010", "1101011", "1101111", "1010010", "1111111", "1111011"]
const NUMBERS := [21, 7, 34, 88, 12, 5, 63, 47, 3, 99, 28, 11, 54]

## Everybody races under a number of their own (it goes with the paint).
static func number_of(col: Color) -> int:
	for i in PAINTS.size():
		if (PAINTS[i].col as Color).is_equal_approx(col):
			return NUMBERS[i]
	return 21

## A number `h` tall, read from the side `xf`'s +z looks to.
static func digits(st: SurfaceTool, xf: Transform3D, number: int, h: float, col: Color) -> void:
	var text := str(number)
	var wide := h * 0.52
	var t := h * 0.17
	for c in text.length():
		var on: String = STROKES[int(text[c])]
		var x := (c - (text.length() - 1) / 2.0) * (wide + t * 0.9)
		var spots := [[0, 0.5, 1], [-0.5, 0.25, 0], [0.5, 0.25, 0], [0, 0, 1], [-0.5, -0.25, 0], [0.5, -0.25, 0], [0, -0.5, 1]]
		if text[c] == "1":
			x -= wide * 0.3
		for k in 7:
			if on[k] == "1":
				var q: Array = spots[k]
				var size := Vector3(wide, t, 0.012) if q[2] == 1 else Vector3(t, h * 0.5 + t * 0.2, 0.012)
				S3.box(st, xf * S3.at(x + float(q[0]) * (wide - t), float(q[1]) * (h - t), 0), size, col)

static func panel(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, thick: float = 0.02) -> void:
	var nrm := (b - a).cross(d - a).normalized()
	var o := nrm * thick * 0.5
	S3.quad(st, a + o, b + o, c + o, d + o, col, nrm)
	S3.quad(st, a - o, b - o, c - o, d - o, col.darkened(0.1), -nrm)
	for e in [[a, b], [b, c], [c, d], [d, a]]:
		S3.quad(st, e[0] + o, e[1] + o, e[1] - o, e[0] - o, col.lightened(0.12), ((e[1] - e[0]) as Vector3).cross(nrm).normalized())

static func _rot(axis: Vector3, a: float, p: Vector3) -> Transform3D:
	return Transform3D(Basis(axis, a), p)

## Returns {body, body_glow, bars, low (fork legs + mudguard, at the front axle), arm (swingarm, at the rear axle), wheel, flames}.
static func build(kind: String, col: Color, skull: bool, fine: bool) -> Dictionary:
	var st := S3.new_st()
	var gl := S3.new_st()
	var up := S3.new_st()         # turns with the bars; origin at HEAD
	var low := S3.new_st()        # origin at the front axle
	var arm := S3.new_st()        # origin at the rear axle
	var second := Color("f4f5f7") if col.get_luminance() < 0.55 else Color("22242b")
	var frame := Color("30343c")
	var seat := Color("1d1e23")
	var metal := STEEL
	var fork := Color("d7a93a")
	var plate := Color("f7f7f4")
	match kind:
		"retro":
			second = Color("f1e3c0"); frame = Color("20222a"); seat = Color("6b3e22"); fork = Color("c9d0d8")
		"volt":
			frame = Color("e8edf2"); second = Color("1a1d24"); fork = Color("2b2e36")
		"gold":
			col = Color("f2b41c"); second = Color("fff1c2"); frame = Color("b57d10"); metal = Color("ffe08a"); fork = Color("fff0b8")
		"dino":
			second = Color("f3e2a0"); frame = Color("2f5a2c"); plate = Color("f3e2a0")
		"bones":
			frame = Color("efe9d8"); second = Color("efe9d8"); metal = Color("cfc8b4"); fork = Color("efe9d8")
		"jet":
			second = Color("dfe6ee"); metal = Color("c4ccd6")
	# ---- frame
	for sx in [-0.09, 0.09]:
		S3.rod(st, HEAD + Vector3(sx * 0.4, -0.02, 0.03), Vector3(sx, 0.40, -0.28), 0.024, frame, 6)
		S3.rod(st, Vector3(sx, 0.40, -0.28), Vector3(sx, 0.36, 0.26), 0.024, frame, 6)
		S3.rod(st, Vector3(sx, 0.36, 0.26), Vector3(sx, 0.92, 0.12), 0.024, frame, 6)
		S3.rod(st, HEAD + Vector3(sx * 0.4, 0.02, 0.03), Vector3(sx, 0.92, 0.12), 0.026, frame, 6)
		S3.rod(st, Vector3(sx, 0.92, 0.12), Vector3(sx * 0.9, 1.0, 0.72), 0.018, frame, 5)
		S3.rod(st, Vector3(sx, 0.56, 0.24), Vector3(sx * 0.9, 0.98, 0.6), 0.016, frame, 5)
	S3.cyl(st, S3.at(0, HEAD.y - 0.1, HEAD.z), 0.045, 0.045, 0.2, metal, 8)
	for sx in [-1.0, 1.0]:                                      # foot pegs
		S3.rod(st, Vector3(sx * 0.1, PEG.y - 0.03, PEG.z), Vector3(sx * 0.3, PEG.y - 0.03, PEG.z), 0.022, metal, 5)
	# ---- the engine (or what is there instead)
	if kind == "volt":
		S3.rbox(st, S3.at(0, 0.62, -0.03), Vector3(0.25, 0.46, 0.42), Color("2a2e38"), 0.05)
		for k in 4:
			S3.box(gl, S3.at(0, 0.48 + k * 0.1, -0.03), Vector3(0.262, 0.022, 0.3), Color("22d8ff") if not skull else Color("39ff14"))
		S3.cyl(st, _rot(Vector3.BACK, PI / 2.0, Vector3(0.15, 0.42, 0.18)), 0.1, 0.1, 0.3, metal, 12)
	else:
		S3.rbox(st, S3.at(0, 0.50, 0.03), Vector3(0.25, 0.27, 0.42), metal.darkened(0.35), 0.06)
		S3.cyl(st, _rot(Vector3.BACK, PI / 2.0, Vector3(0.145, 0.49, 0.09)), 0.115, 0.115, 0.29, metal.darkened(0.15), 14)
		S3.cyl(st, _rot(Vector3.BACK, PI / 2.0, Vector3(0.135, 0.50, -0.1)), 0.08, 0.08, 0.27, metal.darkened(0.05), 12)
		var tilt := Basis(Vector3.RIGHT, 0.2)
		S3.box(st, Transform3D(tilt, Vector3(0, 0.74, -0.10)), Vector3(0.15, 0.28, 0.17), metal.darkened(0.3))
		for k in 5:
			S3.box(st, Transform3D(tilt, Vector3(0, 0.655 + k * 0.045, -0.085 - k * 0.009)), Vector3(0.2, 0.016, 0.22), metal)
		# the exhaust: out of the front of the head, round, and up along the side to its can
		var pipe := metal.lightened(0.1) if kind != "retro" else Color("dfe5ec")
		var pts := [Vector3(0.03, 0.78, -0.19), Vector3(0.11, 0.66, -0.30), Vector3(0.15, 0.50, -0.24), Vector3(0.165, 0.58, 0.0), Vector3(0.165, 0.76, 0.26)]
		for k in pts.size() - 1:
			S3.rod(st, pts[k], pts[k + 1], 0.026, Color("b88a5a") if k < 2 else pipe, 7)
			S3.ball(st, Transform3D(Basis.IDENTITY, pts[k + 1]), 0.026, pipe, 5, 3)
		S3.rod(st, Vector3(0.17, 0.76, 0.26), Vector3(0.185, 0.93, 0.78), 0.052, pipe, 10)
		S3.rod(st, Vector3(0.185, 0.93, 0.78), Vector3(0.187, 0.945, 0.83), 0.056, DARK, 10)
	S3.rbox(st, _rot(Vector3.RIGHT, -0.08, Vector3(0, 0.335, -0.03)), Vector3(0.24, 0.03, 0.5), Color("3a3e47"), 0.012)   # skid plate
	# ---- tank, shrouds, seat, tail
	if kind == "retro":
		S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.62, 0.52, 1.15)), Vector3(0, 1.02, -0.12)), 0.24, col, 14, 9)
		S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.66, 0.30, 0.8)), Vector3(0, 1.0, -0.12)), 0.235, second, 14, 7)
		S3.cyl(st, S3.at(0, 1.13, -0.16), 0.04, 0.035, 0.035, metal, 10)
		S3.rbox(st, S3.at(0, 1.06, 0.33), Vector3(0.24, 0.1, 0.6), seat, 0.045)
		for k in 4:
			S3.box(st, S3.at(0, 1.113, 0.12 + k * 0.14), Vector3(0.22, 0.008, 0.016), seat.lightened(0.2))
		panel(st, Vector3(-0.1, 0.99, 0.6), Vector3(0.1, 0.99, 0.6), Vector3(0.1, 0.94, 1.0), Vector3(-0.1, 0.94, 1.0), col, 0.02)
		S3.box(gl, S3.at(0, 0.95, 1.02), Vector3(0.12, 0.06, 0.02), Color("c81a10"))
	else:
		S3.rbox(st, _rot(Vector3.RIGHT, 0.1, Vector3(0, 1.02, -0.17)), Vector3(0.23, 0.17, 0.42), col, 0.06)
		S3.cyl(st, S3.at(0, 1.10, -0.2), 0.035, 0.03, 0.035, DARK, 8)
		for sx in [-1.0, 1.0]:
			# the shroud: a sharp wing over the radiator, with a stripe
			panel(st, Vector3(sx * 0.12, 1.07, 0.0), Vector3(sx * 0.205, 1.05, -0.42), Vector3(sx * 0.215, 0.90, -0.50), Vector3(sx * 0.14, 0.84, -0.02), col, 0.022)
			panel(st, Vector3(sx * 0.14, 0.84, -0.02), Vector3(sx * 0.215, 0.90, -0.50), Vector3(sx * 0.185, 0.66, -0.33), Vector3(sx * 0.145, 0.68, -0.12), second, 0.022)
			panel(st, Vector3(sx * 0.158, 0.955, -0.06), Vector3(sx * 0.226, 0.985, -0.44), Vector3(sx * 0.228, 0.945, -0.46), Vector3(sx * 0.168, 0.90, -0.06), second, 0.01)
			S3.box(st, S3.at(sx * 0.11, 0.82, -0.31), Vector3(0.09, 0.3, 0.05), DARK)
			# side plate with a number on it
			panel(st, Vector3(sx * 0.125, 1.0, 0.18), Vector3(sx * 0.15, 1.0, 0.60), Vector3(sx * 0.165, 0.80, 0.52), Vector3(sx * 0.15, 0.68, 0.22), plate, 0.02)
			panel(st, Vector3(sx * 0.125, 1.03, 0.14), Vector3(sx * 0.145, 1.04, 0.80), Vector3(sx * 0.152, 0.99, 0.72), Vector3(sx * 0.14, 0.97, 0.18), col, 0.022)
			digits(st, Transform3D(Basis(Vector3.UP, sx * PI / 2.0 + sx * 0.06), Vector3(sx * 0.172, 0.87, 0.385)), number_of(col), 0.13, DARK)
		S3.rbox(st, _rot(Vector3.RIGHT, 0.03, Vector3(0, 1.07, 0.30)), Vector3(0.18, 0.09, 0.78), seat, 0.035)
		S3.box(st, _rot(Vector3.RIGHT, 0.03, Vector3(0, 1.075, 0.30)), Vector3(0.186, 0.02, 0.6), col.darkened(0.1))
		# the tail: long, kicked up
		panel(st, Vector3(-0.09, 1.06, 0.62), Vector3(0.09, 1.06, 0.62), Vector3(0.075, 1.17, 1.12), Vector3(-0.075, 1.17, 1.12), col, 0.03)
		panel(st, Vector3(-0.05, 1.085, 0.66), Vector3(0.05, 1.085, 0.66), Vector3(0.03, 1.19, 1.1), Vector3(-0.03, 1.19, 1.1), second, 0.012)
	match kind:
		"ranger":                                 # a rack with a tent roll and a pan, a lamp
			for sx in [-0.12, 0.12]:
				S3.rod(st, Vector3(sx, 1.12, 0.55), Vector3(sx, 1.2, 0.98), 0.014, DARK, 5)
			S3.rod(st, Vector3(-0.26, 1.29, 0.82), Vector3(0.26, 1.29, 0.82), 0.095, Color("c8872e"), 12)
			for sx in [-0.14, 0.14]:
				S3.rod(st, Vector3(sx - 0.015, 1.29, 0.82), Vector3(sx + 0.015, 1.29, 0.82), 0.1, Color("5a3418"), 12)
			S3.rbox(st, S3.at(0, 1.25, 0.62), Vector3(0.3, 0.16, 0.18), Color("5b6b3a"), 0.04)
		"dino":                                   # plates down its back, a tail with spikes
			for k in 5:
				var z := 0.58 + k * 0.16
				panel(st, Vector3(0, 1.10 + k * 0.03, z), Vector3(0, 1.32 + k * 0.012, z + 0.10), Vector3(0, 1.13 + k * 0.03, z + 0.16), Vector3(0, 1.10 + k * 0.03, z), Color("ff9a2e"), 0.03)
		"bones":                                  # ribs along the sides, a spine for a tail
			for k in 4:
				for sx in [-1.0, 1.0]:
					var z := 0.12 + k * 0.13
					S3.rod(st, Vector3(0, 1.02, z), Vector3(sx * 0.2, 0.92, z + 0.02), 0.018, plate, 5)
					S3.rod(st, Vector3(sx * 0.2, 0.92, z + 0.02), Vector3(sx * 0.13, 0.70, z + 0.06), 0.017, plate, 5, 0.008)
			for k in 6:
				S3.ball(st, S3.at(0, 1.15 + k * 0.02, 0.68 + k * 0.09), 0.055 - k * 0.004, plate, 6, 4)
		"jet":                                    # two cans that burn
			for sx in [-0.2, 0.2]:
				S3.rod(st, Vector3(sx, 1.0, 0.42), Vector3(sx, 1.08, 0.95), 0.085, second, 12)
				S3.rod(st, Vector3(sx, 1.08, 0.95), Vector3(sx, 1.1, 1.05), 0.1, DARK, 12, 0.085)
				S3.ball(st, S3.at(sx, 1.0, 0.42), 0.085, col, 9, 6)
				S3.rod(gl, Vector3(sx, 1.095, 1.03), Vector3(sx, 1.1, 1.055), 0.06, Color("ff8a1a"), 10)
	# ---- bars, clamps, number plate (origin at HEAD)
	S3.box(up, S3.at(0, 0.09, -0.03), Vector3(0.27, 0.035, 0.1), DARK)
	S3.box(up, S3.at(0, -0.1, -0.05), Vector3(0.27, 0.035, 0.1), DARK)
	for sx in [-1.0, 1.0]:
		S3.rod(up, Vector3(sx * 0.105, 0.11, -0.02), Vector3(sx * 0.105, -0.26, -0.17), 0.034, fork, 8)
		S3.rod(up, Vector3(sx * 0.05, 0.13, 0.0), Vector3(sx * 0.15, 0.2, 0.03), 0.015, metal, 6)
		S3.rod(up, Vector3(sx * 0.15, 0.2, 0.03), Vector3(sx * 0.28, 0.215, 0.075), 0.015, metal, 6)
		S3.rod(up, Vector3(sx * 0.28, 0.215, 0.075), Vector3(sx * 0.43, 0.225, 0.115), 0.024, RUBBER, 7)
		S3.rod(up, Vector3(sx * 0.27, 0.225, 0.04), Vector3(sx * 0.41, 0.225, 0.055), 0.008, metal, 4)
		if kind != "retro":
			panel(up, Vector3(sx * 0.25, 0.27, 0.0), Vector3(sx * 0.42, 0.27, 0.035), Vector3(sx * 0.42, 0.17, 0.02), Vector3(sx * 0.27, 0.16, -0.02), col, 0.016)
	S3.rbox(up, S3.at(0, 0.21, 0.03), Vector3(0.2, 0.055, 0.055), col, 0.02)
	match kind:
		"retro", "ranger":
			S3.cyl(up, _rot(Vector3.RIGHT, -PI / 2.0, Vector3(0, 0.03, -0.09)), 0.1, 0.085, 0.09, metal if kind == "retro" else col, 14)
			S3.cyl(up, _rot(Vector3.RIGHT, -PI / 2.0, Vector3(0, 0.03, -0.176)), 0.082, 0.082, 0.01, Color("fff2c0"), 14)
		"bones":                                  # a skull looks ahead
			S3.ball(up, Transform3D(Basis.from_scale(Vector3(1.0, 1.05, 1.1)), Vector3(0, 0.06, -0.13)), 0.125, plate, 12, 8)
			S3.rbox(up, S3.at(0, -0.055, -0.17), Vector3(0.13, 0.08, 0.1), plate, 0.03)
			for sx in [-0.05, 0.05]:
				S3.ball(up, S3.at(sx, 0.06, -0.235), 0.036, Color("0c0c10"), 8, 5)
				S3.ball(up, S3.at(sx, 0.06, -0.262), 0.013, Color("ff3a20"), 6, 4)
			for k in 4:
				S3.box(up, S3.at(-0.045 + k * 0.03, -0.07, -0.222), Vector3(0.006, 0.05, 0.006), DARK)
		"dino":                                   # a snout with teeth and eyes
			S3.rbox(up, S3.at(0, 0.02, -0.2), Vector3(0.24, 0.17, 0.32), col, 0.06)
			S3.rbox(up, S3.at(0, -0.09, -0.17), Vector3(0.2, 0.05, 0.27), col.darkened(0.2), 0.02)
			for k in 5:
				for sx in [-0.105, 0.105]:
					S3.cyl(up, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(sx, -0.055, -0.33 + k * 0.055)), 0.014, 0.0, 0.045, Color("fffbe8"), 4)
			for sx in [-0.09, 0.09]:
				S3.ball(up, S3.at(sx, 0.12, -0.13), 0.05, Color("fffbe8"), 8, 6)
				S3.ball(up, S3.at(sx * 1.12, 0.125, -0.165), 0.022, DARK, 6, 4)
		_:
			var b := Basis(Vector3.RIGHT, -0.32)
			S3.rbox(up, Transform3D(b, Vector3(0, 0.03, -0.12)), Vector3(0.23, 0.25, 0.03), plate, 0.014)
			S3.box(up, Transform3D(b, Vector3(0, 0.155, -0.165)), Vector3(0.23, 0.03, 0.05), col)
			digits(up, Transform3D(b * Basis(Vector3.UP, PI), Vector3(0, 0.02, -0.14)), number_of(col), 0.14, DARK)
	# ---- the lower fork with its mudguard (origin at the front axle)
	for sx in [-1.0, 1.0]:
		S3.rod(low, Vector3(sx * 0.105, 0.42, 0.21), Vector3(sx * 0.1, 0.0, 0.0), 0.024, metal, 7)
		if kind != "retro":
			panel(low, Vector3(sx * 0.135, 0.34, 0.14), Vector3(sx * 0.135, 0.32, 0.21), Vector3(sx * 0.125, 0.0, 0.05), Vector3(sx * 0.125, 0.0, -0.03), second, 0.018)
	S3.rod(low, Vector3(-0.13, 0, 0), Vector3(0.13, 0, 0), 0.025, metal, 7)
	var hoop := [Vector3(0, 0.35, 0.34), Vector3(0, 0.46, 0.14), Vector3(0, 0.49, -0.12), Vector3(0, 0.45, -0.42)]
	if kind == "retro":
		hoop = [Vector3(0, 0.24, 0.32), Vector3(0, 0.38, 0.14), Vector3(0, 0.40, -0.06), Vector3(0, 0.33, -0.25)]
	for k in 3:
		var wa: float = [0.075, 0.09, 0.085, 0.05][k]
		var wb: float = [0.075, 0.09, 0.085, 0.05][k + 1]
		panel(low, hoop[k] - Vector3(wa, 0, 0), hoop[k] + Vector3(wa, 0, 0), hoop[k + 1] + Vector3(wb, 0, 0), hoop[k + 1] - Vector3(wb, 0, 0), col, 0.022)
	# ---- the swingarm with chain and disc (origin at the rear axle)
	for sx in [-1.0, 1.0]:
		S3.rod(arm, Vector3(sx * 0.1, 0, 0), Vector3(sx * 0.1, 0.09, -0.46), 0.03, metal, 6)
	S3.rod(arm, Vector3(-0.13, 0, 0), Vector3(0.13, 0, 0), 0.025, metal, 7)
	S3.rod(arm, Vector3(-0.125, 0.065, 0.0), Vector3(-0.125, 0.14, -0.5), 0.012, Color("c79a3a"), 4)
	S3.rod(arm, Vector3(-0.125, -0.065, 0.0), Vector3(-0.125, 0.05, -0.5), 0.012, Color("c79a3a"), 4)
	S3.ring(arm, _rot(Vector3.BACK, PI / 2.0, Vector3(-0.125, 0, 0)), 0.068, 0.012, Color("c79a3a"), 14, 4)
	S3.rod(arm, Vector3(0, 0.12, -0.36), Vector3(0, 0.5, -0.42), 0.035, Color("e8d23a") if kind != "retro" else metal, 8)
	return {"body": st.commit(), "glow": gl.commit(), "bars": up.commit(), "low": low.commit(), "arm": arm.commit(), "wheel": wheel(col if kind in ["volt", "jet", "dino"] else (Color("ffd75a") if kind == "gold" else Color("2b2e36")), fine),
		"flames": [Vector3(-0.2, 1.1, 1.05), Vector3(0.2, 1.1, 1.05)] if kind == "jet" else [Vector3(0.187, 0.95, 0.84)]}

## A wheel standing on its axle (x): a knobbly tyre, a rim, crossed spokes, hub and disc.
static func wheel(rim: Color, fine: bool) -> ArrayMesh:
	var st := S3.new_st()
	var lie := Basis(Vector3.BACK, PI / 2.0)
	S3.ring(st, Transform3D(lie, Vector3.ZERO), R - 0.072, 0.056, RUBBER, 24 if fine else 16, 7 if fine else 5)
	S3.ring(st, Transform3D(lie, Vector3.ZERO), R - 0.125, 0.017, rim.lightened(0.15), 22 if fine else 14, 4)
	var n := 26 if fine else 18
	for k in n:
		var a := TAU * k / n
		var out := Vector3(0, cos(a), sin(a))
		var b := Basis(Vector3.RIGHT, a)
		for sx in ([-0.034, 0.034] if k % 2 == 0 else [0.0]):
			S3.box(st, Transform3D(b, out * (R - 0.012) + Vector3(sx, 0, 0)), Vector3(0.036, 0.03, 0.036), RUBBER.lightened(0.06))
	for k in (16 if fine else 9):
		var a := TAU * k / (16.0 if fine else 9.0)
		var sx := 0.04 if k % 2 == 0 else -0.04
		S3.rod(st, Vector3(sx, cos(a + 0.35) * 0.035, sin(a + 0.35) * 0.035), Vector3(0, cos(a) * (R - 0.13), sin(a) * (R - 0.13)), 0.0055, Color("cfd6de"), 3)
	S3.cyl(st, Transform3D(lie, Vector3(0.055, 0, 0)), 0.04, 0.04, 0.11, STEEL, 10)
	S3.ring(st, Transform3D(lie, Vector3(0.062, 0, 0)), 0.095, 0.012, STEEL.lightened(0.15), 14, 4)
	return st.commit()

# ---------- riders ----------

## Colours and shape of a rider: jersey, sleeves, trousers, boots, gloves, and which head.
static func outfit(kind: String, col: Color) -> Dictionary:
	var second := Color("f4f5f7") if col.get_luminance() < 0.55 else Color("22242b")
	match kind:
		"comet":
			return {"top": Color("f4f5f7"), "arm": col, "legs": Color("2a2d3a"), "stripe": col, "boot": Color("f0f0f0"), "glove": col, "head": "pony", "helmet": col.lightened(0.05), "trim": Color("ffffff")}
		"cowboy":
			return {"top": Color("b5472e"), "arm": Color("b5472e"), "legs": Color("38598c"), "stripe": Color("5a3418"), "boot": Color("6b3e1f"), "glove": Color("c99a5a"), "head": "hat", "helmet": Color("a87440"), "trim": Color("5a3418"), "skin": Color("e0ab80")}
		"ninja":
			return {"top": Color("1e2028"), "arm": Color("1e2028"), "legs": Color("1e2028"), "stripe": col, "boot": Color("15161b"), "glove": col.darkened(0.2), "head": "ninja", "helmet": Color("1e2028"), "trim": col, "skin": Color("d9a377")}
		"robot":
			return {"top": Color("aab4c0"), "arm": Color("7f8a98"), "legs": Color("8f9aa8"), "stripe": col, "boot": Color("4a515c"), "glove": Color("4a515c"), "head": "robot", "helmet": Color("b9c3cf"), "trim": col}
		"astro":
			return {"top": Color("eef1f5"), "arm": Color("eef1f5"), "legs": Color("e2e7ee"), "stripe": col, "boot": Color("c4ccd6"), "glove": Color("aab3bf"), "head": "astro", "helmet": Color("f5f7fa"), "trim": Color("ffb52e")}
		"dino":
			return {"top": Color("57b84a"), "arm": Color("57b84a"), "legs": Color("4aa03e"), "stripe": Color("f3e2a0"), "boot": Color("3a7f30"), "glove": Color("4aa03e"), "head": "dino", "helmet": Color("57b84a"), "trim": Color("ff9a2e"), "skin": Color("f0c8a0")}
		"bones":
			return {"top": Color("1b1c22"), "arm": Color("efe9d8"), "legs": Color("efe9d8"), "stripe": Color("efe9d8"), "boot": Color("2a2c34"), "glove": Color("efe9d8"), "head": "skull", "helmet": Color("efe9d8"), "trim": col, "thin": 0.55}
		"champ":
			return {"top": Color("f2b41c"), "arm": Color("ffffff"), "legs": Color("ffffff"), "stripe": Color("f2b41c"), "boot": Color("f2b41c"), "glove": Color("f2b41c"), "head": "helmet", "helmet": Color("ffcf3a"), "trim": Color("ffffff")}
	return {"top": col, "arm": second, "legs": Color("2a2d3a") if second.get_luminance() > 0.5 else Color("e8e9ee"), "stripe": col, "boot": Color("f0f0f0"), "glove": Color("22242b"), "head": "helmet", "helmet": col, "trim": second}

## A limb along +y from its joint: `len` long, thicker at the joint, with a stripe / pad on its front (-z).
static func _limb(len_: float, r0: float, r1: float, col: Color, extra: Callable = Callable()) -> ArrayMesh:
	var st := S3.new_st()
	S3.cyl(st, S3.at(0, 0, 0), r0, r1, len_, col, 9)
	S3.ball(st, S3.at(0, 0, 0), r0, col, 8, 5)
	S3.ball(st, S3.at(0, len_, 0), r1, col, 8, 5)
	if extra.is_valid():
		extra.call(st)
	return st.commit()

## {torso, head, arm0, arm1, leg0, leg1}: torso from the hips (origin) up to the shoulders (+y), its front is -z.
static func rider(kind: String, col: Color) -> Dictionary:
	var o := outfit(kind, col)
	var k: float = o.get("thin", 1.0)
	var t := S3.new_st()
	# hips, belly, chest, shoulders: rounded blocks that overlap
	if kind == "bones":
		S3.rbox(t, S3.at(0, 0.02, 0), Vector3(0.24, 0.13, 0.15), o.arm, 0.05)
		S3.rod(t, Vector3(0, 0.05, 0.02), Vector3(0, 0.5, 0.03), 0.03, o.arm, 6)
		for r in 5:
			S3.ring(t, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.72)), Vector3(0, 0.2 + r * 0.065, 0)), 0.125 + 0.02 * sin(r * 0.8), 0.014, o.arm, 14, 5)
		S3.rod(t, Vector3(-0.19, 0.48, 0.01), Vector3(0.19, 0.48, 0.01), 0.028, o.arm, 6)
		S3.box(t, S3.at(0, 0.34, -0.1), Vector3(0.05, 0.26, 0.02), o.arm)
	else:
		S3.rbox(t, S3.at(0, 0.02, 0.0), Vector3(0.31, 0.2, 0.23), o.legs, 0.08)
		S3.rbox(t, S3.at(0, 0.09, 0.0), Vector3(0.32, 0.05, 0.24), (o.stripe as Color).darkened(0.1), 0.02)
		S3.rbox(t, S3.at(0, 0.2, 0.0), Vector3(0.31, 0.26, 0.22), o.top, 0.09)
		S3.rbox(t, S3.at(0, 0.38, 0.0), Vector3(0.39, 0.28, 0.25), o.top, 0.1)
		# a stripe down the chest and a number on the back
		S3.rbox(t, S3.at(0, 0.36, -0.115), Vector3(0.12, 0.2, 0.035), o.trim if o.trim != o.top else o.stripe, 0.014)
		var num: Color = Color("ffffff") if (o.top as Color).get_luminance() < 0.6 else Color("22242b")
		digits(t, S3.at(0, 0.37, 0.127), number_of(col), 0.17, num)
		for sx in [-1.0, 1.0]:
			S3.ball(t, S3.at(sx * 0.2, 0.46, 0), 0.085, o.arm, 9, 6)
	S3.cyl(t, S3.at(0, 0.48, -0.005), 0.06, 0.055, 0.1, o.get("skin", (o.helmet as Color).darkened(0.35)), 8)
	if kind == "astro":
		S3.rbox(t, S3.at(0, 0.32, 0.2), Vector3(0.3, 0.36, 0.17), Color("d4dbe4"), 0.05)
		S3.box(t, S3.at(0, 0.3, 0.29), Vector3(0.16, 0.12, 0.012), o.stripe)
	if kind == "dino":
		for q in 4:
			panel(t, Vector3(0, 0.1 + q * 0.12, 0.1), Vector3(0, 0.16 + q * 0.12, 0.2), Vector3(0, 0.22 + q * 0.12, 0.1), Vector3(0, 0.1 + q * 0.12, 0.1), o.trim, 0.03)
	var stripe: Color = o.stripe
	return {"torso": t.commit(), "head": _head(str(o.head), o),
		"arm0": _limb(ARM[0], 0.062 * k, 0.05 * k, o.arm),
		"arm1": _limb(ARM[1], 0.05 * k, 0.04 * k, o.arm, func(st: SurfaceTool): S3.rbox(st, S3.at(0, ARM[1] + 0.02, 0), Vector3(0.085, 0.12, 0.095), o.glove, 0.03)),
		"leg0": _limb(LEG[0], 0.095 * k, 0.07 * k, o.legs, func(st: SurfaceTool):
			if k > 0.9:
				S3.rbox(st, S3.at(0, LEG[0] * 0.45, -0.075), Vector3(0.09, 0.3, 0.03), stripe, 0.014)),
		"leg1": _limb(LEG[1], 0.07 * k, 0.055 * k, o.legs, func(st: SurfaceTool):
			S3.rbox(st, S3.at(0, 0.0, -0.05), Vector3(0.12, 0.13, 0.07), stripe, 0.03)          # knee guard
			S3.rbox(st, S3.at(0, 0.27, 0.0), Vector3(0.125, 0.3, 0.14), o.boot, 0.04)             # the boot
			S3.rbox(st, S3.at(0, 0.425, -0.075), Vector3(0.12, 0.09, 0.28), o.boot, 0.035)
			S3.box(st, S3.at(0, 0.472, -0.075), Vector3(0.122, 0.022, 0.285), DARK)
			for q in 3:
				S3.box(st, S3.at(0, 0.19 + q * 0.07, -0.072), Vector3(0.128, 0.018, 0.012), stripe))}

static func _head(kind: String, o: Dictionary) -> ArrayMesh:
	var st := S3.new_st()
	var c: Color = o.helmet
	var trim: Color = o.trim
	var skin: Color = o.get("skin", Color("e6b48c"))
	match kind:
		"hat":
			S3.ball(st, S3.at(0, 0.0, 0), 0.125, skin, 12, 8)
			S3.ball(st, S3.at(0, -0.055, -0.075), 0.07, Color("6b4326"), 9, 5)                    # beard
			S3.rbox(st, S3.at(0, 0.02, -0.105), Vector3(0.21, 0.065, 0.05), Color("2a2d36"), 0.02)  # goggles
			S3.box(st, S3.at(0, 0.022, -0.133), Vector3(0.17, 0.04, 0.01), Color("ffb23a"))
			S3.cyl(st, S3.at(0, 0.075, 0), 0.225, 0.235, 0.022, c, 18)
			S3.cyl(st, S3.at(0, 0.09, 0), 0.125, 0.095, 0.13, c, 14)
			S3.cyl(st, S3.at(0, 0.09, 0), 0.128, 0.126, 0.03, trim, 14)
		"ninja":
			S3.ball(st, S3.at(0, 0, 0), 0.135, c, 13, 9)
			S3.rbox(st, S3.at(0, 0.02, -0.09), Vector3(0.2, 0.06, 0.1), skin, 0.025)
			for sx in [-0.045, 0.045]:
				S3.ball(st, S3.at(sx, 0.02, -0.14), 0.017, Color("15161b"), 6, 4)
			S3.ring(st, S3.at(0, 0.075, 0), 0.122, 0.022, trim, 16, 5)
			for k in 2:                                       # the knot's ends fly behind
				panel(st, Vector3(-0.02 + k * 0.04, 0.09, 0.13), Vector3(0.01 + k * 0.04, 0.07, 0.13), Vector3(0.04 + k * 0.07, 0.03 - k * 0.05, 0.38), Vector3(-0.0 + k * 0.07, 0.07 - k * 0.05, 0.38), trim, 0.01)
		"robot":
			S3.rbox(st, S3.at(0, 0.0, 0), Vector3(0.25, 0.23, 0.24), c, 0.045)
			S3.rbox(st, S3.at(0, 0.025, -0.115), Vector3(0.2, 0.08, 0.03), Color("14161c"), 0.012)
			for sx in [-0.05, 0.05]:
				S3.box(st, S3.at(sx, 0.025, -0.134), Vector3(0.045, 0.045, 0.008), Color("6af0ff"))
			for k in 4:
				S3.box(st, S3.at(-0.045 + k * 0.03, -0.07, -0.122), Vector3(0.014, 0.045, 0.008), DARK)
			S3.rod(st, Vector3(0, 0.11, 0), Vector3(0, 0.22, 0), 0.01, STEEL, 5)
			S3.ball(st, S3.at(0, 0.23, 0), 0.028, trim, 8, 5)
			for sx in [-0.135, 0.135]:
				S3.cyl(st, _rot(Vector3.BACK, PI / 2.0, Vector3(sx + 0.02, 0, 0)), 0.045, 0.045, 0.04, STEEL, 9)
		"astro":
			S3.ball(st, S3.at(0, 0.0, 0), 0.185, c, 16, 11)
			S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 0.78, 0.62)), Vector3(0, 0.01, -0.085)), 0.165, Color("f0a020"), 14, 9)
			S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.5, 0.2, 0.3)), Vector3(-0.05, 0.07, -0.165)), 0.08, Color("fff0c0"), 8, 5)
			S3.ring(st, S3.at(0, -0.15, 0), 0.115, 0.03, Color("aab3bf"), 16, 5)
		"dino":
			S3.ball(st, S3.at(0, 0.02, 0.01), 0.165, c, 14, 9)
			S3.rbox(st, S3.at(0, 0.07, -0.13), Vector3(0.21, 0.09, 0.2), c, 0.04)
			S3.ball(st, S3.at(0, -0.03, -0.075), 0.105, skin, 10, 7)
			for sx in [-0.04, 0.04]:
				S3.ball(st, S3.at(sx, -0.015, -0.17), 0.014, Color("15161b"), 6, 4)
			for sx in [-0.08, 0.08]:
				S3.ball(st, S3.at(sx, 0.135, -0.08), 0.042, Color("fffbe8"), 8, 6)
				S3.ball(st, S3.at(sx * 1.1, 0.14, -0.112), 0.019, DARK, 6, 4)
			for k in 5:
				S3.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(-0.08 + k * 0.04, 0.03, -0.215)), 0.013, 0.0, 0.035, Color("fffbe8"), 4)
			for k in 3:
				panel(st, Vector3(0, 0.17 - k * 0.07, 0.03 + k * 0.05), Vector3(0, 0.26 - k * 0.07, 0.1 + k * 0.06), Vector3(0, 0.12 - k * 0.07, 0.12 + k * 0.045), Vector3(0, 0.17 - k * 0.07, 0.03 + k * 0.05), trim, 0.03)
		"skull":
			S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 1.08)), Vector3(0, 0.03, 0)), 0.145, c, 14, 10)
			S3.rbox(st, S3.at(0, -0.085, -0.055), Vector3(0.14, 0.09, 0.12), c, 0.03)
			for sx in [-0.052, 0.052]:
				S3.ball(st, S3.at(sx, 0.015, -0.128), 0.04, Color("0c0c10"), 9, 6)
				S3.ball(st, S3.at(sx, 0.015, -0.162), 0.012, trim, 6, 4)
			S3.cyl(st, _rot(Vector3.RIGHT, -PI / 2.0, Vector3(0, -0.035, -0.135)), 0.017, 0.0, 0.02, Color("0c0c10"), 3)
			for k in 5:
				S3.box(st, S3.at(-0.05 + k * 0.025, -0.088, -0.116), Vector3(0.006, 0.06, 0.008), DARK)
			for k in 7:                                       # a mohawk
				S3.box(st, Transform3D(Basis(Vector3.RIGHT, -0.5 + k * 0.27), Vector3(0, 0.17 - absf(k - 2) * 0.022, -0.09 + k * 0.045)), Vector3(0.03, 0.11, 0.05), trim)
		_:
			# a motocross helmet: shell, long chin, peak, goggles in the opening
			S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 1.1)), Vector3(0, 0.03, 0.01)), 0.158, c, 16, 11)
			S3.rbox(st, _rot(Vector3.RIGHT, -0.18, Vector3(0, -0.075, -0.125)), Vector3(0.17, 0.09, 0.19), c, 0.045)
			S3.rbox(st, _rot(Vector3.RIGHT, -0.18, Vector3(0, -0.075, -0.215)), Vector3(0.1, 0.05, 0.03), DARK, 0.012)
			S3.rbox(st, S3.at(0, 0.02, -0.105), Vector3(0.262, 0.1, 0.12), Color("1a1c22"), 0.035)
			S3.rbox(st, S3.at(0, 0.022, -0.155), Vector3(0.2, 0.078, 0.04), trim, 0.025)
			S3.rbox(st, S3.at(0, 0.022, -0.17), Vector3(0.17, 0.055, 0.03), Color("ff9a2a") if trim.b > 0.4 else Color("5ac8ff"), 0.02)
			var pk := Basis(Vector3.RIGHT, 0.2)
			panel(st, pk * Vector3(-0.115, 0.115, -0.05), pk * Vector3(0.115, 0.115, -0.05), pk * Vector3(0.085, 0.135, -0.30), pk * Vector3(-0.085, 0.135, -0.30), trim, 0.018)
			panel(st, pk * Vector3(-0.04, 0.13, -0.05), pk * Vector3(0.04, 0.13, -0.05), pk * Vector3(0.03, 0.15, -0.29), pk * Vector3(-0.03, 0.15, -0.29), c, 0.016)
			for sx in [-1.0, 1.0]:                            # a flash along each side
				panel(st, Vector3(sx * 0.151, 0.09, -0.02), Vector3(sx * 0.12, 0.10, 0.12), Vector3(sx * 0.13, 0.0, 0.12), Vector3(sx * 0.154, 0.03, -0.02), trim, 0.012)
			if kind == "pony":
				for k in 5:
					S3.ball(st, S3.at(0.012 * sin(k * 1.3), -0.03 - k * 0.055, 0.17 + k * 0.035), 0.05 - k * 0.006, Color("c9722a"), 8, 5)
	return st.commit()

# ---------- posing ----------

## Two bones from `a` towards `b`; the joint bends towards `pole`. Returns [joint, end].
static func joint(a: Vector3, b: Vector3, l0: float, l1: float, pole: Vector3) -> Array:
	var v := b - a
	var d := clampf(v.length(), absf(l0 - l1) + 0.02, l0 + l1 - 0.004)
	var u := v.normalized() if v.length() > 0.001 else Vector3.DOWN
	var x := (l0 * l0 - l1 * l1 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l0 * l0 - x * x, 0.0))
	var p := (pole - u * pole.dot(u))
	p = p.normalized() if p.length() > 0.001 else u.cross(Vector3.RIGHT).normalized()
	return [a + u * x + p * h, a + u * d]

## A piece whose +y runs from `a` to `b`, its front (-z) towards `front`.
static func along(a: Vector3, b: Vector3, front: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var z := -(front - y * front.dot(y))
	z = z.normalized() if z.length() > 0.001 else y.cross(Vector3.RIGHT).normalized()
	return Transform3D(Basis(y.cross(z), y, z), a)

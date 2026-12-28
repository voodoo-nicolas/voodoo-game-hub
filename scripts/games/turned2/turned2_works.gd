extends "res://scripts/games/turned2/turned2_town.gd"

## Turned (3D): the new quarter south of the canal, a place of its own ("works") in the same coordinates as the old streets.
## Two covered ways lead over without a loading screen (turned2_tunnels.gd). Mill Street (group "ml"): the cotton mill, the
## iron foundry, the match works and the houses of those who work there. Round a covered corner the square (group "hs"):
## the public library, the chemical institute, the sanatorium, a tall dark house whose shutters are never opened, the
## narrow house of somebody who watches it, and dwellings between them. x runs east, z south, metres.
## Front doors that have a name are in k.doors (turned2_kit.gd): turned2_folk.gd sends everybody home by them.

const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")

const ML_N := 76.0              # Mill Street: the fronts on its north side ...
const ML_S := 88.0              # ... and on its south side
const ML_W := 8.0
const ML_E := 62.0
const HS := Rect2(62.0, 40.0, 48.0, 34.0)      # the square
const CREAM_ := Color("dccfb0")

var mq                            # turned2_market.gd: its bays, balconies, washing and bills

func in_view(group: String, c: Vector3) -> bool:
	match group:
		"ml":
			return c.x < 60.0 or c.z > 79.0 and c.x < 70.6
		"hs":
			return c.z < 75.0 and c.x > 50.0 or c.x > 65.4
	return true

func height(x: float, z: float) -> float:
	return -99.0 if z > 57.0 else Tunnels.bridge(x, z)

func _works() -> void:
	mq = Market.new(self)
	_ground("dirt", -60.0, 180.0, 16.0, 150.0, -0.09, Color(0.62, 0.62, 0.60), 60.0)
	b.group = "ml"
	Tunnels.draw(b, k, Tunnels.WEST, false)
	_mill_street()
	b.group = "hs"
	Tunnels.draw(b, k, Tunnels.EAST, true)
	_new_square()
	b.group = ""
	_corner()
	_stacks()
	_places()
	_home()
	a.bounds = AABB(Vector3(-3.5, -1, 20.0), Vector3(127.0, 14, 75.0))
	a.look = {"fog": 0.0085, "mist": 0.020, "cover": 0.50, "wet": 0.75, "rain": 0.0, "leaves": 0.6, "wind": 1.0, "fog_low": 0.0, "sun": 1.0, "exposure": 1.0, "night_exposure": 1.45}

func _row(x: float, z: float, yaw: float) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))

# ---------------------------------------------------------------- the ground

func _gutter(x0: float, x1: float, z0: float, z1: float, rim: float) -> void:
	b.use("ashlar", Color(0.60, 0.60, 0.58))
	for q in [[Vector3((x0 + x1) * 0.5, 0.012, z0 + rim), Vector3(x1 - x0 - rim * 2.0, 0.03, 0.16)], [Vector3((x0 + x1) * 0.5, 0.012, z1 - rim), Vector3(x1 - x0 - rim * 2.0, 0.03, 0.16)],
			[Vector3(x0 + rim, 0.012, (z0 + z1) * 0.5), Vector3(0.16, 0.03, z1 - z0 - rim * 2.0)], [Vector3(x1 - rim, 0.012, (z0 + z1) * 0.5), Vector3(0.16, 0.03, z1 - z0 - rim * 2.0)]]:
		b.box(q[0], q[1], 0.0)

# ---------------------------------------------------------------- Mill Street

func _mill_street() -> void:
	_ground("cobble", ML_W, ML_E, ML_N, ML_S, 0.0, Color(0.88, 0.86, 0.84))
	for q in [[ML_N, ML_N + 1.7], [ML_S - 1.7, ML_S]]:
		_ground("flagstone", ML_W, ML_E, q[0], q[1], 0.010, Color(0.86, 0.85, 0.83))
	_gutter(ML_W, ML_E, ML_N, ML_S, 1.78)
	for x in [15.0, 30.0, 45.0, 58.0]:
		_drain(x, ML_N + 2.1)
		_drain(x - 5.0, ML_S - 2.1)
	_arch(Transform3D(Basis.IDENTITY, Vector3(8.0, 0, ML_N)), "", true)
	_home()
	# north side: a house, the mill, two houses
	k.at(20.0, 0, ML_N)
	k.house({"who": "ml_h1", "w": 6.0, "floors": 3, "layer": "brick_brown", "tint": Color(0.86, 0.82, 0.80), "cols": 2, "door": 1, "hood": "brick", "roof": "gable", "rise": 0.32, "door_paint": Color("2c3a2a"), "lit": 0.5})
	_cotton_mill(26.0)
	k.at(50.0, 0, ML_N)
	k.house({"who": "ml_h2", "w": 6.0, "floors": 3, "layer": "brick_red", "tint": Color(0.82, 0.76, 0.76), "cols": 2, "door": 0, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": Color("20343a"), "lit": 0.5})
	k.at(56.0, 0, ML_N)
	k.house({"who": "ml_h3", "w": 6.0, "floors": 3, "layer": "plaster", "tint": Color(0.74, 0.70, 0.62), "cols": 2, "door": 1, "hood": "brick", "roof": "gable", "rise": 0.32, "door_paint": Color("4a1a1c"), "shut": Color("2a3a34"), "lit": 0.5})
	# south side, from the east: two small houses, the match works, three more, the foundry
	for i in 2:
		_worker(ML_E - i * 5.4, "ml_t%d" % (i + 1), i)
	_match_works(51.2)
	for i in 3:
		_worker(37.2 - i * 5.4, "ml_t%d" % (i + 3), i + 2)
	_foundry(21.0)
	_row(ML_W, ML_S, PI * 0.5)                               # the west end: a big old lodging house
	k.house({"who": "ml_lodge", "w": 12.0, "floors": 4, "layer": "brick_brown", "tint": Color(0.80, 0.76, 0.74), "cols": 4, "door": 2, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": BLACK, "lit": 0.6})
	b.use("paintwood", Color(0.11, 0.13, 0.13))
	b.box(Vector3(5.6, 3.42, 0.06), Vector3(5.0, 0.50, 0.06), 0.01)
	k.sign_text("GOOD BEDS", Vector3(5.6, 3.42, 0.10), 0.34, Color(0.80, 0.74, 0.60))
	_home()
	_mill_furniture()

## A small brick house of two storeys, one of a row: seen from the road its left end is at x.
func _worker(x: float, who: String, i: int) -> void:
	k.at(x, 0, ML_S, PI)
	k.house({"who": who, "w": 5.4, "floors": 2, "gh": 3.3, "fh": 2.95, "layer": "brick_red" if i % 2 else "brick_brown", "tint": [Color(0.86, 0.80, 0.78), Color(0.80, 0.75, 0.75), Color(0.92, 0.86, 0.82), Color(0.78, 0.74, 0.74), Color(0.88, 0.80, 0.76)][i],
		"cols": 2, "door": i % 2, "hood": "brick", "roof": "ridge", "rise": 0.16, "door_paint": [Color("2c3a2a"), Color("4a1a1c"), Color("20343a"), Color("3a2a1c"), Color("23424a")][i], "lit": 0.55, "pipe": i % 2 == 0,
		"base_layer": "brick_red" if i % 2 else "brick_brown", "stone": Color(0.62, 0.60, 0.56)})
	_home()

## A tall window with an iron grid, in a hole that is already in the wall.
func _iron_window(q: Array, z: float, across: int, up: int, on: float = -1.0) -> void:
	k.glass(Vector3(q[0], q[2], z), Vector3(q[1], q[3], z), on, 0.0, 0.0)
	b.use("iron", Color(0.30, 0.32, 0.33))
	for i in range(1, across):
		b.box(Vector3(lerpf(q[0], q[1], float(i) / across), (q[2] + q[3]) * 0.5, z + 0.02), Vector3(0.035, q[3] - q[2], 0.035), 0.0, Basis.IDENTITY, ["-z", "+y", "-y"])
	for i in range(1, up):
		b.box(Vector3((q[0] + q[1]) * 0.5, lerpf(q[2], q[3], float(i) / up), z + 0.02), Vector3(q[1] - q[0], 0.035, 0.035), 0.0, Basis.IDENTITY, ["-z", "+x", "-x"])
	b.use("ashlar", Color(0.64, 0.63, 0.60))
	b.box(Vector3((q[0] + q[1]) * 0.5, q[2] - 0.07, 0.04), Vector3(q[1] - q[0] + 0.24, 0.14, 0.18), 0.015)

## A flat arch of bricks set on edge over a hole.
func _brick_arch(q: Array, tint: Color) -> void:
	b.use("brick_red", tint)
	var w: float = q[1] - q[0]
	var n := maxi(5, int(w / 0.22))
	for i in n:
		var t := (float(i) / (n - 1) - 0.5) * 2.0
		b.box(Vector3((q[0] + q[1]) * 0.5 + t * (w * 0.5 + 0.05), q[3] + 0.14 + 0.07 * (1.0 - t * t), 0.012), Vector3((w + 0.2) / n - 0.012, 0.27, 0.05), 0.0, Basis(Vector3(0, 0, 1), -t * 0.26), ["-z"])

## The cotton mill: 24 m, five floors of weaving sheds one over the other, a stair tower with a bell.
func _cotton_mill(x: float) -> void:
	const W := 24.0
	const T := 4.4                                            # the tower
	k.at(x, 0, ML_N)
	var red := Color(0.84, 0.76, 0.74)
	var top := 4.6 + 3.4 * 4
	var holes: Array = []
	var bay := (W - T) / 8.0
	for i in 8:
		var c := T + bay * (i + 0.5)
		if i in [3, 4]:
			continue
		holes.append([c - 0.78, c + 0.78, 1.35, 3.65])
	var gate := [T + bay * 4.0 - 1.7, T + bay * 4.0 + 1.7, 0.0, 3.5]
	for f in 4:
		for i in 8:
			var c := T + bay * (i + 0.5)
			holes.append([c - 0.78, c + 0.78, 5.35 + f * 3.4, 7.65 + f * 3.4])
	b.use("brick_red", red)
	b.blocks_sun = true
	b.wall(Vector2(T, 0), Vector2(W, 0), 0, top, holes.map(func(q): return [q[0] - T, q[1] - T, q[2], q[3]]) + [[gate[0] - T, gate[1] - T, 0.0, 3.5]], 0.28, 0.6)
	b.wall(Vector2(W, 0), Vector2(W, -14), 0, top)
	b.wall(Vector2(0, -14), Vector2(0, 0), 0, top)
	b.wall(Vector2(W, -14), Vector2(0, -14), 0, top)
	b.use("slate")
	b.quad(Vector3(T, top + 0.5, 0.2), Vector3(W + 0.2, top + 0.5, 0.2), Vector3(W + 0.2, top + 2.9, -7.0), Vector3(T, top + 2.9, -7.0))
	b.quad(Vector3(W + 0.2, top + 0.5, -14.2), Vector3(0, top + 0.5, -14.2), Vector3(0, top + 2.9, -7.0), Vector3(W + 0.2, top + 2.9, -7.0))
	b.use("brick_red", red)
	b.poly([Vector3(W, top, 0), Vector3(W, top, -14), Vector3(W, top + 2.9, -7)])
	b.blocks_sun = false
	var was: float = k.lit
	k.lit = 0.62
	for q in holes:
		_iron_window(q, -0.24, 4, 5)
		_brick_arch(q, Color(0.92, 0.82, 0.78))
	k.lit = was
	b.use("brick_red", red.darkened(0.10))                    # piers between the bays, a corbelled cornice
	for i in 9:
		b.box(Vector3(clampf(T + bay * i, T + 0.25, W - 0.25), top * 0.5, 0.05), Vector3(0.50, top, 0.16), 0.02)
	b.sweep(Vector3(T, top - 0.55, 0), Vector3(W, top - 0.55, 0), Vector3(0, 0, 1), [Vector2(0.12, 0), Vector2(0.20, 0.08), Vector2(0.20, 0.30), Vector2(0.34, 0.42), Vector2(0.34, 0.95), Vector2(0.0, 1.10)])
	b.use("ashlar", Color(0.66, 0.65, 0.62))
	b.sweep(Vector3(T, 4.42, 0), Vector3(W, 4.42, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.16, 0), Vector2(0.20, 0.08), Vector2(0.20, 0.20), Vector2(0, 0.26)])
	# the gate: two leaves of planks, one of them open a hand's breadth
	b.use("deck", Color(0.34, 0.36, 0.32))
	for s in [-1.0, 1.0]:
		b.box(Vector3((gate[0] + gate[1]) * 0.5 + s * 0.85, 1.72, -0.24), Vector3(1.66, 3.44, 0.09), 0.01)
		for y in [0.5, 1.7, 2.9]:
			b.box(Vector3((gate[0] + gate[1]) * 0.5 + s * 0.85, y, -0.18), Vector3(1.60, 0.16, 0.05), 0.008)
	_brick_arch(gate, Color(0.92, 0.82, 0.78))
	b.use("paintwood", Color(0.12, 0.14, 0.14))
	b.box(Vector3(T + (W - T) * 0.5, 4.86, 0.18), Vector3(9.4, 0.86, 0.07), 0.015)
	k.sign_text("COTTON MILL", Vector3(T + (W - T) * 0.5, 4.86, 0.225), 0.62, Color(0.88, 0.80, 0.60))
	# the stair tower
	var th := top + 5.2
	var slits: Array = []
	for f in 5:
		slits.append([T * 0.5 - 0.42, T * 0.5 + 0.42, 4.2 + f * 3.4, 6.2 + f * 3.4])
	b.use("brick_red", red.lightened(0.03))
	b.blocks_sun = true
	b.wall(Vector2(0, 0.55), Vector2(T, 0.55), 0, th, slits + [[T * 0.5 - 0.62, T * 0.5 + 0.62, 0.16, 2.86], [T * 0.5 - 0.9, T * 0.5 + 0.9, th - 3.0, th - 0.9]], 0.24, 0.6)
	b.wall(Vector2(T, 0.55), Vector2(T, -3.8), 0, th)
	b.wall(Vector2(0, -3.8), Vector2(0, 0.55), 0, th)
	b.wall(Vector2(T, -3.8), Vector2(0, -3.8), 0, th)
	b.use("slate")
	b.lathe(Vector3(T * 0.5, th, -1.62), [Vector2(3.35, 0), Vector2(1.5, 1.9), Vector2(0.0, 5.2)], 4, Basis(Vector3.UP, PI * 0.25))
	b.blocks_sun = false
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.55))
	for q in slits:
		_iron_window(q, -0.18, 2, 4, 1.0)
		_brick_arch(q, Color(0.92, 0.82, 0.78))
	k.door(T * 0.5, 0.16, 1.24, 2.70, Color("23424a"))
	k.porch(T * 0.5, 0.16, 1.24, 2.70, Color(0.66, 0.65, 0.62))
	k.stoop(T * 0.5, 2.0, 0.16, 1, false)
	k.door_of("mill", T * 0.5, 1.0, 0.16)
	b.use("cloth", Color(0.02, 0.02, 0.02))                   # the bell in its opening
	b.box(Vector3(T * 0.5, th - 1.95, -0.6), Vector3(1.9, 2.2, 0.02), 0.0)
	b.use("iron", Color(1.5, 1.15, 0.60))
	b.lathe(Vector3(T * 0.5, th - 2.45, -0.30), [Vector2(0.46, 0), Vector2(0.40, 0.10), Vector2(0.28, 0.42), Vector2(0.20, 0.66), Vector2(0, 0.76)], 14)
	b.use("varnish", Color(0.22, 0.16, 0.11))
	b.box(Vector3(T * 0.5, th - 1.58, -0.30), Vector3(1.8, 0.14, 0.14), 0.01)
	b.xf = keep
	k.wall_lamp(Vector3(T * 0.5 + 1.25, 2.9, 0.55), 0.9, 6.0)
	k.wall_lamp(Vector3(gate[1] + 0.5, 2.9, 0.12), 0.9, 6.0)
	b.solid(Vector3(W * 0.5, 4, -7), Vector3(W, 8, 14))
	b.solid(Vector3(T * 0.5, 4, 0.27), Vector3(T, 8, 0.55))
	# bales by the gate, waiting for the hoist
	for q in [[gate[0] - 1.25, 0.42, 0.62, 0.1], [gate[0] - 2.30, 0.42, 0.66, -0.08], [gate[0] - 1.80, 1.22, 0.60, 0.05]]:
		_bale(Vector3(q[0], q[1], q[2]), q[3])
	b.solid(Vector3(gate[0] - 1.78, 0.8, 0.62), Vector3(2.2, 1.6, 0.9))
	_home()

## Raw cotton, pressed and tied.
func _bale(p: Vector3, yaw: float) -> void:
	var t := Basis(Vector3.UP, yaw)
	b.use("sack", Color(0.92, 0.86, 0.74))
	b.box(p, Vector3(1.02, 0.80, 0.74), 0.10, t)
	b.use("iron", Color(0.40, 0.36, 0.32))
	for s in [-0.3, 0.0, 0.3]:
		b.box(p + t * Vector3(s, 0, 0), Vector3(0.04, 0.82, 0.76), 0.0, t)
	b.use("cloth", Color(0.94, 0.92, 0.86))                   # where it has burst
	b.lathe(p + t * Vector3(0.22, 0.12, 0.36), [Vector2(0, -0.10), Vector2(0.11, -0.03), Vector2(0.09, 0.07), Vector2(0, 0.11)], 7)

## The match works: 14 m, a saw-tooth roof, and a warning nobody reads.
func _match_works(x: float) -> void:
	const W := 14.0
	k.at(x, 0, ML_S, PI)
	var holes: Array = []
	for f in 2:
		for i in 5:
			if f == 0 and i == 2:
				continue
			holes.append([0.55 + i * 2.7, 2.35 + i * 2.7, 1.3 + f * 3.7, 3.3 + f * 3.7])
	b.use("brick_brown", Color(0.90, 0.84, 0.80))
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(W, 0), 0, 7.9, holes + [[6.35, 7.65, 0.10, 2.85]], 0.24, 0.6)
	b.wall(Vector2(W, 0), Vector2(W, -10), 0, 7.9)
	b.wall(Vector2(0, -10), Vector2(0, 0), 0, 7.9)
	b.wall(Vector2(W, -10), Vector2(0, -10), 0, 7.9)
	for i in 4:                                               # the teeth: slate one way, glass the other
		var a0 := i * 3.5
		b.use("slate")
		b.quad(Vector3(a0, 7.9, 0.1), Vector3(a0 + 2.6, 9.6, 0.1), Vector3(a0 + 2.6, 9.6, -10), Vector3(a0, 7.9, -10))
		b.use("brick_brown", Color(0.90, 0.84, 0.80))
		b.poly([Vector3(a0, 7.9, 0.0), Vector3(a0 + 3.5, 7.9, 0.0), Vector3(a0 + 2.6, 9.6, 0.0)])
		b.use("iron", Color(0.30, 0.32, 0.33))
		b.quad(Vector3(a0 + 2.6, 9.6, 0.1), Vector3(a0 + 3.5, 7.9, 0.1), Vector3(a0 + 3.5, 7.9, -10), Vector3(a0 + 2.6, 9.6, -10))
	b.blocks_sun = false
	var was: float = k.lit
	k.lit = 0.5
	for q in holes:
		_iron_window(q, -0.20, 4, 4)
		_brick_arch(q, Color(0.92, 0.80, 0.74))
	k.lit = was
	k.door(7.0, 0.10, 1.30, 2.75, Color("4a3a1c"))
	k.door_of("match", 7.0, 0.8, 0.1)
	b.use("paintwood", Color(0.42, 0.10, 0.07))
	b.box(Vector3(7.0, 4.15, 0.05), Vector3(7.6, 0.80, 0.07), 0.015)
	k.sign_text("MATCH WORKS", Vector3(7.0, 4.15, 0.095), 0.56, Color(0.94, 0.82, 0.50))
	k.wall_lamp(Vector3(5.5, 2.8, 0.0), 0.9, 6.0)
	mq.bill(Vector3(5.75, 1.62, 0.012), 0.0, ["NO SMOKING", "BY ORDER"], Color("e0d6b8"), 0.62)
	b.solid(Vector3(W * 0.5, 4, -5), Vector3(W, 8, 10))
	for q in [["Crate_Wooden", 10.2, 0.55, 0.1, 0.95], ["Crate_Wooden", 11.1, 0.60, 0.4, 0.95], ["Crate_Wooden", 10.6, 0.55, 0.2, 0.85]]:
		b.prop(q[0], Vector3(q[1], 0.0 if q[1] != 10.6 else 0.78, q[2]), q[3], q[4])
	b.solid(Vector3(10.65, 0.7, 0.58), Vector3(1.9, 1.4, 0.9))
	_home()

## The iron foundry: a yard behind a wall with an open gate, and at its end the shed whose mouth glows day and night.
func _foundry(x: float) -> void:
	const W := 13.0
	k.at(x, 0, ML_S, PI)
	const D := 5.6                                            # how deep the yard is
	b.use("cobble", Color(0.62, 0.58, 0.56))
	b.quad(Vector3(0, 0.004, 0), Vector3(W, 0.004, 0), Vector3(W, 0.004, -D - 3.4), Vector3(0, 0.004, -D - 3.4))
	var soot := Color(0.62, 0.57, 0.56)
	for q in [[0.0, 4.4], [8.6, W]]:                          # the wall on the street
		b.use("brick_brown", soot)
		b.wall(Vector2(q[0], 0), Vector2(q[1], 0), 0, 2.7)
		b.wall(Vector2(q[1], -0.36), Vector2(q[0], -0.36), 0, 2.7)
		b.use("ashlar", Color(0.55, 0.55, 0.53))
		b.box(Vector3((q[0] + q[1]) * 0.5, 2.76, -0.18), Vector3(q[1] - q[0], 0.14, 0.56), 0.03)
		b.solid(Vector3((q[0] + q[1]) * 0.5, 1.5, -0.18), Vector3(q[1] - q[0], 3.0, 0.40))
	for sx in [4.4, 8.6]:
		b.use("ashlar", Color(0.62, 0.62, 0.60))
		b.box(Vector3(sx, 1.75, -0.18), Vector3(0.62, 3.5, 0.62), 0.04)
		b.box(Vector3(sx, 3.56, -0.18), Vector3(0.80, 0.16, 0.80), 0.04)
		b.solid(Vector3(sx, 1.7, -0.18), Vector3(0.62, 3.4, 0.62))
	b.use("iron", Color(0.34, 0.35, 0.37))
	b.tube([Vector3(4.4, 3.7, -0.18), Vector3(5.2, 4.35, -0.18), Vector3(6.5, 4.6, -0.18), Vector3(7.8, 4.35, -0.18), Vector3(8.6, 3.7, -0.18)], 0.05, 0.05, 6)
	b.use("paintwood", Color(0.10, 0.11, 0.12))
	b.box(Vector3(6.5, 4.08, -0.18), Vector3(4.0, 0.62, 0.05), 0.01)
	k.sign_text("IRON FOUNDRY", Vector3(6.5, 4.08, -0.145), 0.38, Color(0.92, 0.72, 0.44))
	for s in [-1.0, 1.0]:                                     # its leaves, folded back into the yard
		b.use("deck", Color(0.30, 0.28, 0.26))
		b.box(Vector3(6.5 + s * 1.80, 1.35, -1.35), Vector3(0.08, 2.5, 1.90), 0.01)
		b.solid(Vector3(6.5 + s * 1.80, 1.35, -1.35), Vector3(0.12, 2.5, 1.90))
	for q in [[Vector2(0.0, -D - 9.0), Vector2(0.0, 0.0)], [Vector2(W, 0.0), Vector2(W, -D - 9.0)]]:      # the neighbours' walls
		b.use("brick_brown", soot)
		b.wall(q[0], q[1], 0, 5.2)
		b.wall(q[1], q[0], 0, 5.2)
		b.solid(Vector3(q[0].x, 2.5, -7.3), Vector3(0.3, 5, 14.6))
	# the shed
	b.xf = Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, ML_S + D))
	b.use("brick_brown", soot)
	b.blocks_sun = true
	var wins := [[0.8, 2.4, 3.2, 5.0], [W - 2.4, W - 0.8, 3.2, 5.0]]
	b.wall(Vector2(0, 0), Vector2(W, 0), 0, 6.2, [[3.9, 9.1, 0.0, 4.7]] + wins, 0.35, 0.55)
	b.poly([Vector3(0, 6.2, 0), Vector3(W, 6.2, 0), Vector3(W * 0.5, 9.6, 0)])
	b.use("slate", Color(0.7, 0.7, 0.72))
	b.quad(Vector3(-0.3, 6.05, -9), Vector3(-0.3, 6.05, 0.3), Vector3(W * 0.5, 9.75, 0.3), Vector3(W * 0.5, 9.75, -9))
	b.quad(Vector3(W + 0.3, 6.05, 0.3), Vector3(W + 0.3, 6.05, -9), Vector3(W * 0.5, 9.75, -9), Vector3(W * 0.5, 9.75, 0.3))
	b.use("brick_brown", soot.darkened(0.3))                  # what one sees of the inside
	b.wall(Vector2(0.4, -3.4), Vector2(W - 0.4, -3.4), 0, 6.2)
	b.wall(Vector2(3.4, 0.0), Vector2(3.4, -3.4), 0, 6.2)
	b.wall(Vector2(9.6, -3.4), Vector2(9.6, 0.0), 0, 6.2)
	b.use("deck", Color(0.16, 0.13, 0.11))
	b.quad(Vector3(3.4, 4.9, -3.4), Vector3(9.6, 4.9, -3.4), Vector3(9.6, 4.9, 0.0), Vector3(3.4, 4.9, 0.0))
	b.blocks_sun = false
	for q in wins:
		_iron_window(q, -0.3, 4, 4, 1.0)
	b.use("ashlar", Color(0.55, 0.54, 0.52))
	b.box(Vector3(6.5, 4.86, 0.06), Vector3(5.9, 0.34, 0.22), 0.03)
	# the furnace at the back: a black iron drum with hoops, its mouth full of fire
	b.use("iron", Color(0.20, 0.19, 0.19))
	b.lathe(Vector3(5.2, 0, -2.5), [Vector2(0.95, 0), Vector2(0.95, 0.5), Vector2(0.82, 0.6), Vector2(0.82, 3.2), Vector2(0.60, 3.8), Vector2(0.42, 4.9)], 16)
	b.use("iron", Color(0.34, 0.32, 0.31))
	for y in [0.55, 1.5, 2.4, 3.2]:
		b.lathe(Vector3(5.2, y, -2.5), [Vector2(0.86, 0), Vector2(0.92, 0.03), Vector2(0.92, 0.09), Vector2(0.86, 0.12)], 16)
	k.fire(Vector3(5.2, 0.62, -1.62), 1.9)
	k.lamp(Vector3(5.6, 1.5, -1.0), 2.4, 10.0, Color("ff7a2c"), "fire")
	k.lamp(Vector3(6.5, 2.2, 1.2), 1.1, 9.0, Color("ff8a3c"), "fire")
	b.use("iron", Color(0.26, 0.25, 0.25))                    # the ladle on its chain
	b.lathe(Vector3(7.5, 1.0, -1.7), [Vector2(0, 0), Vector2(0.26, 0.02), Vector2(0.34, 0.5), Vector2(0.38, 0.52), Vector2(0.30, 0.52), Vector2(0.24, 0.06)], 12)
	b.tube([Vector3(7.5, 1.5, -1.7), Vector3(7.5, 4.9, -1.7)], 0.02, 0.02, 5)
	b.solid(Vector3(5.2, 1.5, -2.5), Vector3(1.9, 3.0, 1.9))
	b.solid(Vector3(1.9, 3, -4.5), Vector3(3.8, 6, 9.0))
	b.solid(Vector3(11.2, 3, -4.5), Vector3(3.8, 6, 9.0))
	b.solid(Vector3(6.5, 3, -3.6), Vector3(6.4, 6, 0.4))
	k.doors["foundry"] = [b.xf * Vector3(7.6, 0, 0.5), 0.0, b.xf * Vector3(7.6, 1.7, -0.4)]
	# the yard: coal, castings, wheels, a barrow
	b.xf = Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, ML_S))
	b.use("dirt", Color(0.07, 0.07, 0.08))
	b.lathe(Vector3(1.7, 0, -3.9), [Vector2(1.4, 0), Vector2(0.9, 0.55), Vector2(0.35, 0.95), Vector2(0, 1.05)], 9)
	b.solid(Vector3(1.7, 0.5, -3.9), Vector3(2.2, 1.2, 2.2))
	for i in 9:
		b.use("dirt", Color(0.09, 0.09, 0.10))
		b.box(Vector3(1.7 + 1.3 * cos(i * 2.4), 0.08, -3.9 + 1.2 * sin(i * 2.4)), Vector3(0.16, 0.14, 0.15), 0.03, Basis(Vector3(1, 1, 0).normalized(), i))
	b.use("iron", Color(0.34, 0.30, 0.28))
	for i in 4:                                               # cog wheels against the wall
		b.lathe(Vector3(11.6 - i * 0.16, 0.62, -1.4 - i * 0.55), [Vector2(0.34, -0.05), Vector2(0.60, -0.05), Vector2(0.60, 0.05), Vector2(0.34, 0.05), Vector2(0.34, -0.05)], 16, Basis(Vector3(0, 0, 1), PI * 0.5 - 0.22))
	b.solid(Vector3(11.6, 0.6, -2.2), Vector3(0.9, 1.2, 2.6))
	for i in 3:
		b.use("iron", Color(0.30, 0.31, 0.32))
		b.tube([Vector3(10.4, 0.12 + (0.18 if i == 2 else 0.0), -5.0), Vector3(12.6, 0.12 + (0.18 if i == 2 else 0.0), -4.4 - i * 0.24)], 0.10, 0.10, 9)
	b.prop("Bucket_Metal", Vector3(3.6, 0, -2.0), 0.4)
	b.prop("Barrel", Vector3(0.9, 0, -1.2), 0.2)
	b.solid(Vector3(0.9, 0.5, -1.2), Vector3(0.7, 1.0, 0.7))
	_home()

func _mill_furniture() -> void:
	for q in [[24.0, ML_N + 2.2], [37.0, ML_N + 2.2], [51.0, ML_N + 2.2], [22.0, ML_S - 2.2], [36.0, ML_S - 2.2], [49.5, ML_S - 2.2], [59.0, ML_S - 2.2]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]), 1.0)
	_cart(43.6, 84.9, PI)
	b.prop("Bag", Vector3(41.4, 0.01, 86.9), 0.4)
	for q in [[52.6, 87.2, "Barrel"], [36.6, 87.3, "Barrel"], [26.6, 87.3, "Crate_Wooden"]]:
		b.prop(q[2], Vector3(q[0], 0.01, q[1]), q[0], 0.9)
		b.solid(Vector3(q[0], 0.5, q[1]), Vector3(0.7, 1.0, 0.7))
	# the pump everybody in this street fetches water from
	k.at(29.6, 0, 86.3, PI)
	b.use("iron", Color(0.22, 0.26, 0.30))
	b.lathe(Vector3.ZERO, [Vector2(0.22, 0), Vector2(0.22, 0.12), Vector2(0.13, 0.20), Vector2(0.11, 1.05), Vector2(0.16, 1.12), Vector2(0.16, 1.22), Vector2(0.06, 1.40), Vector2(0, 1.48)], 12)
	b.tube([Vector3(0, 0.95, 0.10), Vector3(0, 0.95, 0.32), Vector3(0, 0.80, 0.38)], 0.032, 0.032, 7)
	b.tube([Vector3(0.12, 1.18, 0), Vector3(0.36, 1.30, 0), Vector3(0.54, 0.95, 0)], 0.020, 0.016, 6)
	b.prop("Bucket_Wooden_1", Vector3(0, 0, 0.42), 0.3)
	b.solid(Vector3(0, 0.6, 0.1), Vector3(0.6, 1.2, 0.8))
	_home()
	mq.washing(Vector3(23.0, 5.4, ML_N + 0.1), Vector3(24.2, 5.2, ML_S - 0.1))
	mq.washing(Vector3(53.0, 6.1, ML_N + 0.1), Vector3(54.0, 5.0, ML_S - 0.1))
	mq.washing(Vector3(59.0, 7.6, ML_N + 0.1), Vector3(59.6, 5.1, ML_S - 0.1))
	mq.bill(Vector3(27.35, 1.72, ML_N + 0.565), 0.0, ["HANDS WANTED", "ASK AT THE DOOR"], Color("d9cba4"), 0.72)
	k.bench(Vector3(33.6, 0.01, 86.9), PI)
	_litter(9.0, 61.0, 77.0, 87.0, 34)

# ---------------------------------------------------------------- the covered corner between them

func _corner() -> void:
	_home()
	_arch(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(ML_E, 0, ML_N)), "", true)
	_arch(Transform3D(Basis(Vector3.UP, PI), Vector3(74.0, 0, HS.end.y)), "", true)
	const H := 4.45
	for q in [[62.0, 70.0, 80.0, 84.0], [66.0, 70.0, 73.6, 80.0]]:
		_ground("cobble", q[0], q[1], q[2], q[3], 0.0, Color(0.86, 0.86, 0.86))
	b.use("brick_brown", Color(0.80, 0.74, 0.69))
	b.blocks_sun = true
	b.wall(Vector2(62.8, 80.0), Vector2(66.0, 80.0), 0, H)
	b.wall(Vector2(66.0, 80.0), Vector2(66.0, 74.8), 0, H)
	b.wall(Vector2(70.0, 74.8), Vector2(70.0, 84.0), 0, H)
	b.wall(Vector2(70.0, 84.0), Vector2(62.8, 84.0), 0, H)
	b.use("deck", Color(0.34, 0.27, 0.21))
	b.quad(Vector3(62.0, H, 80.0), Vector3(70.0, H, 80.0), Vector3(70.0, H, 84.0), Vector3(62.0, H, 84.0))
	b.quad(Vector3(66.0, H, 74.0), Vector3(70.0, H, 74.0), Vector3(70.0, H, 80.0), Vector3(66.0, H, 80.0))
	b.blocks_sun = false
	for x in [63.6, 65.4]:
		Tunnels._rib(b, Vector3(x, 0, 82.0), PI * 0.5, false)
	for z in [79.4, 77.8, 76.2]:
		Tunnels._rib(b, Vector3(68.0, 0, z), 0.0, false)
	b.use("ashlar", Color(0.60, 0.60, 0.58))
	for q in [Vector3(65.84, 0, 80.16), Vector3(69.75, 0, 83.75)]:
		b.lathe(q, [Vector2(0.24, 0), Vector2(0.22, 0.4), Vector2(0.12, 0.62), Vector2(0, 0.68)], 10)
	for q in [Vector3(68.0, 3.55, 82.0), Vector3(68.0, 3.55, 77.0)]:
		b.use("iron", IRON)
		b.tube([q + Vector3(0, 0.40, 0), q + Vector3(0, 0.95, 0)], 0.012, 0.012, 5)
		k.lantern(q, 0.12, 0.17, 0.34)
		k.lamp(q + Vector3(0, 0.1, 0), 1.0, 7.0, Color("ffab58"), "oil")
	b.solid(Vector3(64.2, 2, 79.7), Vector3(3.7, 4, 0.6))
	b.solid(Vector3(65.7, 2, 77.2), Vector3(0.6, 4, 5.8))
	b.solid(Vector3(70.3, 2, 79.4), Vector3(0.6, 4, 10.4))
	b.solid(Vector3(66.2, 2, 84.3), Vector3(8.4, 4, 0.6))
	mq.bill(Vector3(66.03, 1.70, 78.4), PI * 0.5, ["PUBLIC LIBRARY", "FREE TO ALL"], Color("d9cba4"), 0.80)
	mq.bill(Vector3(69.97, 1.66, 81.2), -PI * 0.5, ["LOST", "A GREY DOG"], Color("e0d6b8"), 0.62)

# ---------------------------------------------------------------- the square

func _new_square() -> void:
	var x0 := HS.position.x
	var x1 := HS.end.x
	var z0 := HS.position.y
	var z1 := HS.end.y
	_ground("cobble", x0, x1, z0, z1, 0.0, Color(1.0, 0.99, 0.97))
	for q in [[x0, x1, z0, z0 + 2.2], [x0, x1, z1 - 2.2, z1], [x0, x0 + 2.2, z0 + 2.2, z1 - 2.2], [x1 - 2.2, x1, z0 + 2.2, z1 - 2.2]]:
		_ground("flagstone", q[0], q[1], q[2], q[3], 0.010, Color(1.0, 0.98, 0.95))
	_gutter(x0, x1, z0, z1, 2.28)
	# north: the library, two houses, the way to the church square
	_library(x0)
	k.at(82.0, 0, z0)
	k.house({"who": "hs_a", "w": 8.0, "floors": 4, "layer": "ashlar", "tint": Color(0.92, 0.90, 0.86), "cols": 3, "door": 0, "hood": "pediment", "roof": "mansard", "rise": 0.32, "door_paint": GREEN})
	k.at(90.0, 0, z0)
	k.house({"who": "hs_b", "w": 8.0, "floors": 3, "layer": "brick_red", "cols": 3, "door": 2, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": WINE})
	mq._oriel(2.7, 4.35, 2.4, Color("c9c4b4"))
	_home()
	_arch(Transform3D(Basis.IDENTITY, Vector3(98.0, 0, z0)), "", true)
	# east: a house, the sanatorium behind its garden, a house
	_row(x1, z0, -PI * 0.5)
	k.house({"who": "hs_c", "w": 7.0, "floors": 3, "layer": "brick_brown", "cols": 3, "door": 1, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": Color("20343a")})
	_sanatorium(47.0)
	_row(x1, 67.0, -PI * 0.5)
	k.house({"who": "hs_d", "w": 7.0, "floors": 4, "layer": "ashlar", "tint": Color(0.88, 0.86, 0.80), "cols": 3, "door": 1, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": BLACK})
	# south, from the west: the way to Mill Street, the institute, a lane, three houses
	_institute(74.0)
	_lane_of_the_pump()
	_hunters_house(92.4)
	k.at(104.2, 0, z1, PI)
	k.house({"who": "hs_e", "w": 5.8, "floors": 3, "layer": "brick_red", "tint": Color(0.92, 0.86, 0.84), "cols": 2, "door": 0, "hood": "brick", "roof": "gable", "rise": 0.32, "door_paint": Color("2c3a4a")})
	k.at(110.0, 0, z1, PI)
	k.house({"who": "hs_g", "w": 5.8, "floors": 4, "layer": "plaster", "tint": Color(0.82, 0.78, 0.68), "cols": 2, "door": 1, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": GREEN, "shut": Color("2f4a3a")})
	# west, from the south: two houses, the house with a light in every window, the dark one
	_row(x0, z1, PI * 0.5)
	k.house({"who": "hs_f2", "w": 6.5, "floors": 3, "layer": "brick_brown", "tint": Color(1.02, 0.95, 0.88), "cols": 2, "door": 1, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": Color("3a2a1c")})
	_row(x0, z1 - 6.5, PI * 0.5)
	k.house({"who": "hs_f", "w": 6.5, "floors": 3, "layer": "ashlar", "cols": 2, "door": 0, "hood": "pediment", "roof": "parapet", "rise": 0.32, "door_paint": Color("20343a")})
	_row(x0, z1 - 13.0, PI * 0.5)
	k.house({"who": "hs_devotees", "w": 8.0, "floors": 3, "layer": "brick_red", "tint": Color(0.76, 0.68, 0.68), "cols": 3, "door": 1, "hood": "flat", "roof": "mansard", "rise": 0.32, "door_paint": Color("3a0c10"), "lit": 1.0})
	b.use("cloth", Color(0.05, 0.03, 0.03))                    # a black ribbon on the knocker
	b.box(Vector3(4.0, 1.75, -0.08), Vector3(0.05, 0.24, 0.02), 0.0, Basis(Vector3(0, 0, 1), 0.18))
	b.box(Vector3(4.03, 1.72, -0.078), Vector3(0.05, 0.20, 0.02), 0.0, Basis(Vector3(0, 0, 1), -0.30))
	_dark_house()
	_middle()
	_home()

## The public library: 20 m, six columns on a flight of steps, a pediment, a copper dome that has gone green.
func _library(x: float) -> void:
	const W := 20.0
	k.at(x, 0, HS.position.y)
	var st := Color(0.86, 0.83, 0.76)
	var holes: Array = []
	for i in 6:
		if i in [2, 3]:
			continue
		var c := 1.7 + i * 3.32
		holes.append([c - 0.70, c + 0.70, 1.55, 4.75])
		holes.append([c - 0.62, c + 0.62, 6.2, 8.2])
	for i in [2, 3]:
		var c: float = 1.7 + i * 3.32
		holes.append([c - 0.62, c + 0.62, 6.2, 8.2])
	b.use("ashlar", st)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(W, 0), 0, 9.6, holes + [[9.05, 10.95, 0.90, 4.75]], 0.34, 0.6)
	b.wall(Vector2(W, 0), Vector2(W, -12), 0, 9.6)
	b.wall(Vector2(0, -12), Vector2(0, 0), 0, 9.6)
	b.wall(Vector2(W, -12), Vector2(0, -12), 0, 9.6)
	b.use("slate")
	b.quad(Vector3(0, 10.1, 0.1), Vector3(W, 10.1, 0.1), Vector3(W - 2.0, 12.0, -6), Vector3(2.0, 12.0, -6))
	b.blocks_sun = false
	for q in holes:
		_iron_window(q, -0.30, 3, 5 if q[3] < 5.0 else 3, 0.9 if q[3] < 5.0 else -1.0)
		k.surround((q[0] + q[1]) * 0.5, q[2], q[1] - q[0], q[3] - q[2], "pediment" if q[3] < 5.0 else "flat", st)
	b.use("ashlar", st.darkened(0.05))
	b.sweep(Vector3(0, 9.3, 0), Vector3(W, 9.3, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.1, 0.05), Vector2(0.5, 0.3), Vector2(0.5, 0.5), Vector2(0, 0.7)])
	for i in 34:                                              # a balustrade over the cornice
		b.lathe(Vector3(0.35 + i * 0.585, 10.0, 0.14), [Vector2(0.06, 0), Vector2(0.09, 0.18), Vector2(0.05, 0.42), Vector2(0.07, 0.55)], 6)
	b.box(Vector3(W * 0.5, 10.62, 0.14), Vector3(W, 0.14, 0.34), 0.03)
	# the portico: four steps, six columns, a pediment with an open book in it
	b.use("flagstone", Color(1.06, 1.04, 1.0))
	for i in 5:
		b.box(Vector3(10.0, 0.09 + i * 0.18, 1.62 - i * 0.16), Vector3(10.6 - i * 0.12, 0.18, 3.6 - i * 0.32), 0.02)
	for q in [[0.18, 3.40], [0.36, 3.08], [0.54, 2.76], [0.72, 2.44], [0.90, 2.12]]:
		a.floor_at(x + 4.75, HS.position.y - 0.2, x + 15.25, HS.position.y + q[1], q[0])
	b.solid(Vector3(10.0, 0.4, 0.15), Vector3(10.0, 0.8, 0.3))
	for i in 6:
		var cx := 5.4 + i * 1.84
		b.use("ashlar", st.lightened(0.04), 0.6)
		b.lathe(Vector3(cx, 0.90, 1.70), [Vector2(0.40, 0), Vector2(0.40, 0.14), Vector2(0.32, 0.26), Vector2(0.30, 0.34), Vector2(0.25, 3.75), Vector2(0.30, 3.85), Vector2(0.40, 4.05), Vector2(0.42, 4.20)], 16)
		b.solid(Vector3(cx, 2.4, 1.70), Vector3(0.62, 3.2, 0.62))
	b.use("ashlar", st)
	b.box(Vector3(10.0, 5.50, 0.95), Vector3(10.8, 0.86, 2.2), 0.03)
	b.poly([Vector3(4.5, 5.95, 2.06), Vector3(15.5, 5.95, 2.06), Vector3(10.0, 8.35, 2.06)])
	for s in [-1.0, 1.0]:
		var p := Vector3(10.0 + s * 5.7, 5.93, 0.0)
		b.sweep(p if s < 0.0 else Vector3(10.0, 8.45, 0.0), Vector3(10.0, 8.45, 0.0) if s < 0.0 else p, Vector3(0, 0, 1), [Vector2(1.9, -0.02), Vector2(2.22, 0.04), Vector2(2.30, 0.20), Vector2(0, 0.26)], false)
	b.use("ashlar", st.lightened(0.10))
	for s in [-1.0, 1.0]:                                     # the book
		b.box(Vector3(10.0 + s * 0.46, 6.92, 2.09), Vector3(0.88, 0.70, 0.07), 0.03, Basis(Vector3(0, 0, 1), s * 0.10) * Basis(Vector3.UP, s * 0.10))
		b.use("ashlar", st.darkened(0.35))
		for i in 4:
			b.box(Vector3(10.0 + s * 0.47, 7.13 - i * 0.13, 2.135), Vector3(0.58, 0.022, 0.012), 0.0, Basis(Vector3(0, 0, 1), s * 0.10))
		b.use("ashlar", st.lightened(0.10))
	b.use("ashlar", st.darkened(0.06))
	b.box(Vector3(10.0, 5.50, 2.06), Vector3(9.4, 0.56, 0.04), 0.01)
	k.sign_text("PUBLIC LIBRARY", Vector3(10.0, 5.50, 2.09), 0.50, Color(0.26, 0.20, 0.13))
	b.use("varnish", Color(0.30, 0.17, 0.10))                  # the doors
	for s in [-1.0, 1.0]:
		b.box(Vector3(10.0 + s * 0.48, 2.55, -0.28), Vector3(0.92, 3.3, 0.08), 0.012)
		for y in [1.65, 2.55, 3.45]:
			b.box(Vector3(10.0 + s * 0.48, y, -0.23), Vector3(0.62, 0.68, 0.03), 0.014)
	k.glass(Vector3(9.1, 4.25, -0.28), Vector3(10.9, 4.72, -0.28), 1.0, 0.0, 0.0)
	k.doors["library"] = [b.xf * Vector3(10.0, 0.9, 0.95), PI, b.xf * Vector3(10.0, 2.3, -0.1)]
	for s in [-1.0, 1.0]:                                     # two lions would cost too much: two iron lamps on plinths
		b.use("ashlar", st.darkened(0.08))
		b.box(Vector3(10.0 + s * 5.7, 0.55, 2.7), Vector3(0.80, 1.10, 1.3), 0.04)
		b.solid(Vector3(10.0 + s * 5.7, 0.9, 1.6), Vector3(0.80, 1.8, 3.4))
		b.box(Vector3(10.0 + s * 5.7, 0.45, 1.0), Vector3(0.62, 0.90, 2.3), 0.04)
		b.use("iron", IRON)
		b.lathe(Vector3(10.0 + s * 5.7, 1.10, 2.8), [Vector2(0.16, 0), Vector2(0.10, 0.10), Vector2(0.045, 0.24), Vector2(0.04, 1.35), Vector2(0.09, 1.45)], 9)
		k.lantern(Vector3(10.0 + s * 5.7, 2.55, 2.8), 0.14, 0.22, 0.38)
		k.lamp(Vector3(10.0 + s * 5.7, 2.75, 2.8), 1.1, 8.0)
	b.solid(Vector3(W * 0.5, 4, -6), Vector3(W, 8, 12))
	b.use("ashlar", st)                                        # the dome
	b.lathe(Vector3(10.0, 11.2, -6.0), [Vector2(4.0, 0), Vector2(4.0, 1.7), Vector2(4.25, 1.8), Vector2(4.25, 2.1)], 20)
	b.use("limewash", Color(0.36, 0.56, 0.48), 0.6)
	b.lathe(Vector3(10.0, 13.3, -6.0), [Vector2(4.0, 0), Vector2(3.75, 1.1), Vector2(3.0, 2.2), Vector2(1.75, 3.05), Vector2(0.55, 3.45)], 20)
	b.use("ashlar", st)
	b.lathe(Vector3(10.0, 16.6, -6.0), [Vector2(0.7, 0), Vector2(0.55, 0.2), Vector2(0.5, 1.1), Vector2(0.7, 1.2), Vector2(0.0, 2.1)], 10)
	_home()

## The chemical institute: 15 m of dark brick and round arches, pipes, a lantern on the roof that is never quite clear of smoke.
func _institute(x: float) -> void:
	const W := 15.0
	k.at(x + W, 0, HS.end.y, PI)
	var br := Color(0.90, 0.82, 0.78)
	var holes: Array = []
	for f in 3:
		for i in 5:
			if f == 0 and i == 2:
				continue
			var c := 1.5 + i * 3.0
			holes.append([c - 0.72, c + 0.72, 1.25 + f * 3.7, 3.55 + f * 3.7])
	b.use("brick_red", br)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(W, 0), 0, 11.8, holes + [[6.72, 8.28, 0.32, 3.55]], 0.26, 0.6)
	b.wall(Vector2(W, 0), Vector2(W, -9), 0, 11.8)
	b.wall(Vector2(0, -9), Vector2(0, 0), 0, 11.8)
	b.wall(Vector2(W, -9), Vector2(0, -9), 0, 11.8)
	b.use("slate")
	b.quad(Vector3(-0.1, 12.2, 0.3), Vector3(W + 0.1, 12.2, 0.3), Vector3(W + 0.1, 14.6, -4.5), Vector3(-0.1, 14.6, -4.5))
	b.quad(Vector3(W + 0.1, 12.2, -9.3), Vector3(-0.1, 12.2, -9.3), Vector3(-0.1, 14.6, -4.5), Vector3(W + 0.1, 14.6, -4.5))
	b.use("brick_red", br)
	b.poly([Vector3(W, 11.8, 0), Vector3(W, 11.8, -9), Vector3(W, 14.6, -4.5)])
	b.poly([Vector3(0, 11.8, -9), Vector3(0, 11.8, 0), Vector3(0, 14.6, -4.5)])
	b.blocks_sun = false
	var was: float = k.lit
	k.lit = 0.6
	for q in holes:
		_iron_window(q, -0.22, 3, 4)
	k.lit = was
	b.use("limewash", Color(0.70, 0.42, 0.30), 0.6)            # bands and arches of terracotta
	for f in 3:
		b.sweep(Vector3(0, 4.02 + f * 3.7, 0), Vector3(W, 4.02 + f * 3.7, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.08, 0.02), Vector2(0.12, 0.12), Vector2(0.12, 0.26), Vector2(0, 0.32)])
	for q in holes:
		for i in 9:
			var t := PI * i / 8.0
			b.box(Vector3((q[0] + q[1]) * 0.5 + cos(t) * 0.86, q[3] - 0.06 + sin(t) * 0.34, 0.03), Vector3(0.27, 0.22, 0.09), 0.012, Basis(Vector3(0, 0, 1), t), ["-z"])
	k.door(7.5, 0.32, 1.56, 3.23, Color("20343a"))
	k.porch(7.5, 0.32, 1.56, 3.23, Color(0.70, 0.46, 0.34))
	k.stoop(7.5, 2.4, 0.32, 2)
	k.door_of("institute", 7.5, 1.35, 0.32)
	b.use("paintwood", Color(0.12, 0.16, 0.18))
	b.box(Vector3(7.5, 4.98, 0.07), Vector3(9.6, 0.70, 0.07), 0.015)
	k.sign_text("CHEMICAL INSTITUTE", Vector3(7.5, 4.98, 0.115), 0.46, Color(0.86, 0.78, 0.56))
	k.wall_lamp(Vector3(5.75, 3.1, 0.0), 0.9, 6.5)
	k.wall_lamp(Vector3(9.25, 3.1, 0.0), 0.9, 6.5)
	b.use("iron", Color(0.44, 0.42, 0.40))                     # flues up the front, a row of vents on the ridge
	for q in [[1.5 - 1.25, 11.6], [13.5 + 1.2, 10.2]]:
		b.tube([Vector3(q[0], 1.2, 0.14), Vector3(q[0], q[1], 0.14), Vector3(q[0], q[1] + 0.5, 0.55), Vector3(q[0], q[1] + 2.4, 0.55)], 0.11, 0.11, 9)
		for y in [1.6, 4.5, 7.6]:
			b.box(Vector3(q[0], y, 0.10), Vector3(0.32, 0.07, 0.14), 0.01)
	for i in 4:
		b.lathe(Vector3(2.4 + i * 3.4, 14.4, -4.5), [Vector2(0.30, 0), Vector2(0.30, 0.8), Vector2(0.52, 0.85), Vector2(0.10, 1.25), Vector2(0, 1.3)], 10)
	b.solid(Vector3(W * 0.5, 4, -4.5), Vector3(W, 8, 9))
	_home()

## Between the institute and the narrow house: a lane, a yard, and in it the old pump house. Nobody pumps there any more.
func _lane_of_the_pump() -> void:
	_home()
	var z := HS.end.y
	_ground("cobble", 89.0, 92.4, z - 0.1, z + 10.0, 0.004, Color(0.70, 0.70, 0.68), 5.0)
	_ground("cobble", 84.5, 97.0, z + 10.0, z + 20.0, 0.004, Color(0.66, 0.66, 0.64), 5.0)
	b.use("brick_brown", Color(0.70, 0.66, 0.63))
	b.blocks_sun = true
	b.wall(Vector2(92.4, z), Vector2(92.4, z + 10.0), 0, 6.0)
	b.wall(Vector2(89.0, z + 10.0), Vector2(89.0, z), 0, 6.0)
	b.wall(Vector2(84.5, z + 10.0), Vector2(89.0, z + 10.0), 0, 4.6)
	b.wall(Vector2(92.4, z + 10.0), Vector2(97.0, z + 10.0), 0, 4.6)
	b.wall(Vector2(97.0, z + 10.0), Vector2(97.0, z + 20.0), 0, 4.6)
	b.wall(Vector2(97.0, z + 20.0), Vector2(84.5, z + 20.0), 0, 4.6)
	b.wall(Vector2(84.5, z + 20.0), Vector2(84.5, z + 10.0), 0, 4.6)
	b.blocks_sun = false
	b.use("ashlar", Color(0.55, 0.55, 0.53))
	for q in [[Vector3(97.0, 4.66, z + 15.0), Vector3(0.5, 0.12, 10.4)], [Vector3(90.7, 4.66, z + 20.0), Vector3(12.8, 0.12, 0.5)], [Vector3(84.5, 4.66, z + 15.0), Vector3(0.5, 0.12, 10.4)]]:
		b.box(q[0], q[1], 0.02)
	b.solid(Vector3(92.7, 2, z + 5.2), Vector3(0.6, 4, 10.0))
	b.solid(Vector3(88.7, 2, z + 5.2), Vector3(0.6, 4, 10.0))
	b.solid(Vector3(86.7, 2, z + 9.7), Vector3(4.5, 4, 0.6))
	b.solid(Vector3(94.7, 2, z + 9.7), Vector3(4.6, 4, 0.6))
	b.solid(Vector3(97.3, 2, z + 15.0), Vector3(0.6, 4, 10.6))
	b.solid(Vector3(84.2, 2, z + 15.0), Vector3(0.6, 4, 10.6))
	b.solid(Vector3(90.7, 2, z + 20.3), Vector3(13.0, 4, 0.6))
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(84.53, 0, z + 19.6))
	k.ivy(0.2, 9.0, 0.0, 4.4, 0.03, 0.7)
	_home()
	# the pump house: eight sides, a lead cap, an iron door, one round window high up
	var p := Vector3(90.7, 0, z + 16.0)
	var turn := Basis(Vector3.UP, PI * 0.125)
	b.use("brick_brown", Color(0.62, 0.57, 0.55))
	b.blocks_sun = true
	b.lathe(p, [Vector2(3.35, 0), Vector2(3.35, 0.5), Vector2(3.2, 0.6), Vector2(3.2, 5.2), Vector2(3.45, 5.4), Vector2(3.45, 5.7)], 8, turn)
	b.use("limewash", Color(0.40, 0.46, 0.46), 0.6)
	b.lathe(p + Vector3(0, 5.7, 0), [Vector2(3.6, 0), Vector2(2.6, 1.1), Vector2(1.1, 1.8), Vector2(0.9, 1.9), Vector2(0.9, 2.7), Vector2(1.15, 2.8), Vector2(0, 3.7)], 8, turn)
	b.blocks_sun = false
	k.at(p.x, 0, p.z - 2.98, PI)                              # its flat side towards the lane
	b.use("ashlar", Color(0.58, 0.58, 0.56))
	b.box(Vector3(0, 1.36, 0.0), Vector3(1.86, 2.72, 0.24), 0.04)
	b.use("iron", Color(0.26, 0.28, 0.30))
	b.box(Vector3(0, 1.16, 0.10), Vector3(1.24, 2.32, 0.10), 0.012)
	for y in [0.25, 0.85, 1.45, 2.05]:
		b.box(Vector3(0, y, 0.16), Vector3(1.20, 0.07, 0.03), 0.004)
		for i in 5:
			b.lathe(Vector3(-0.48 + i * 0.24, y, 0.175), [Vector2(0.022, 0), Vector2(0.016, 0.014), Vector2(0, 0.018)], 6, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.use("cloth", Color(0.02, 0.02, 0.02))
	b.box(Vector3(0, 1.62, 0.158), Vector3(0.20, 0.07, 0.012), 0.0)
	b.use("limewash", Color(1.9, 1.25, 0.60))                  # what comes out under the door
	b.box(Vector3(0, 0.012, 0.17), Vector3(1.18, 0.012, 0.05), 0.0)
	k.lamp(Vector3(0, 0.16, 0.42), 0.7, 3.2, Color("ffcf7a"), "gas")
	k.doors["research"] = [b.xf * Vector3(0, 0, 0.95), 0.0, b.xf * Vector3(0, 1.62, 0.1)]
	b.use("iron", Color(0.38, 0.36, 0.34))                     # pipes into the ground, a wheel to shut them
	for s in [-1.0, 1.0]:
		b.tube([Vector3(s * 1.55, 0.0, 0.42), Vector3(s * 1.55, 0.85, 0.42), Vector3(s * 1.55, 1.05, 0.10)], 0.13, 0.13, 9)
	b.lathe(Vector3(1.55, 0.95, 0.62), [Vector2(0.20, 0), Vector2(0.24, 0.02), Vector2(0.20, 0.04)], 14, Basis(Vector3(1, 0, 0), PI * 0.5))
	_home()
	b.solid(Vector3(p.x, 2.5, p.z), Vector3(6.2, 5, 6.2))
	b.prop("Barrel", Vector3(95.6, 0, z + 12.0), 0.3)
	b.prop("Barrel", Vector3(95.7, 0, z + 12.9), 1.2, 0.9)
	b.solid(Vector3(95.65, 0.5, z + 12.4), Vector3(0.8, 1.0, 1.7))
	for i in 14:
		k.grass(Vector3(85.0 + fmod(i * 2.7, 11.5), 0.0, z + 18.6 + 0.9 * sin(i * 1.7)), 0.4, 3, Color(0.6, 0.66, 0.5))

## A narrow house with iron where others have curtains. From its windows one sees every door of the square.
func _hunters_house(x: float) -> void:
	k.at(x + 6.0, 0, HS.end.y, PI)
	k.house({"who": "hs_hunter", "w": 6.0, "floors": 4, "layer": "ashlar", "tint": Color(0.70, 0.71, 0.72), "cols": 2, "door": 0, "hood": "flat", "roof": "gable", "rise": 0.48, "door_paint": Color("23262a"), "lit": 0.25, "shut": Color("2a2d30")})
	b.use("iron", Color(0.30, 0.31, 0.33))                     # bars before the window, bands on the door
	for i in 6:
		b.tube([Vector3(4.02 + i * 0.19, 1.10, 0.13), Vector3(4.02 + i * 0.19, 3.10, 0.13)], 0.016, 0.016, 5)
	for y in [1.35, 2.85]:
		b.box(Vector3(4.5, y, 0.13), Vector3(1.20, 0.05, 0.05), 0.0)
	for y in [0.95, 1.70, 2.45]:
		b.box(Vector3(1.5, y, -0.10), Vector3(1.0, 0.09, 0.03), 0.004)
	b.use("leaves", Color(0.50, 0.56, 0.36))                   # a dry wreath of hawthorn over it
	var ring: Array = []
	for i in 13:
		ring.append(Vector3(1.5 + cos(TAU * i / 12.0) * 0.17, 2.62 + sin(TAU * i / 12.0) * 0.17, -0.04))
	b.tube(ring, 0.035, 0.035, 6)
	k.lantern(Vector3(2.55, 2.35, 0.32), 0.09, 0.13, 0.28)
	b.use("iron", IRON)
	b.tube([Vector3(2.55, 2.85, 0.0), Vector3(2.55, 2.85, 0.32), Vector3(2.55, 2.74, 0.32)], 0.014, 0.012, 6)
	k.lamp(Vector3(2.55, 2.5, 0.36), 0.8, 6.0)
	_home()

## Four floors, thirteen metres, and not one shutter open. No bell, no name.
func _dark_house() -> void:
	var z1 := 53.0
	_row(HS.position.x, z1, PI * 0.5)
	k.house({"who": "hs_vampires", "w": 13.0, "floors": 4, "fh": 3.4, "gh": 4.1, "layer": "ashlar", "tint": Color(0.46, 0.46, 0.49), "stone": Color(0.52, 0.52, 0.54), "paint": Color("2a2826"), "cols": 5, "door": 2, "hood": "pediment",
		"roof": "mansard", "rise": 0.64, "door_paint": Color("0c0b0c"), "lit": 0.0})
	b.use("paintwood", Color(0.055, 0.060, 0.065))             # the shutters: shut
	for f in 4:
		for c in 5:
			if f == 0 and c == 2:
				continue
			var x := 2.6 * (c + 0.5)
			var y := 1.15 if f == 0 else 4.1 + 3.4 * (f - 1) + 0.72
			var h := 1.90 if f == 0 else 1.95 - 0.18 * (f - 1)
			for s in [-1.0, 1.0]:
				b.box(Vector3(x + s * 0.27, y + h * 0.5, 0.0), Vector3(0.51, h, 0.05), 0.006)
				for i in int(h / 0.13):
					b.box(Vector3(x + s * 0.27, y + 0.08 + i * 0.13, 0.032), Vector3(0.40, 0.012, 0.045), 0.0, Basis(Vector3(1, 0, 0), 0.7), ["-z"])
	b.use("iron", Color(0.24, 0.25, 0.27))                     # a balcony over the door, with a rail of thorns
	b.box(Vector3(6.5, 4.05, 0.50), Vector3(3.0, 0.14, 1.0), 0.02)
	for i in 19:
		b.lathe(Vector3(5.06 + i * 0.16, 4.12, 0.94), [Vector2(0.011, 0), Vector2(0.011, 0.86), Vector2(0.022, 0.90), Vector2(0, 1.04)], 5)
	b.box(Vector3(6.5, 4.92, 0.94), Vector3(3.0, 0.04, 0.05), 0.0)
	b.use("ashlar", Color(0.40, 0.40, 0.42))                   # two owls, or something like owls
	for s in [-1.0, 1.0]:
		b.box(Vector3(6.5 + s * 1.55, 0.55, 1.75), Vector3(0.56, 1.10, 0.56), 0.04)
		b.lathe(Vector3(6.5 + s * 1.55, 1.10, 1.75), [Vector2(0.15, 0), Vector2(0.21, 0.14), Vector2(0.20, 0.34), Vector2(0.13, 0.44), Vector2(0.17, 0.54), Vector2(0.15, 0.66), Vector2(0, 0.72)], 12)
		for t in [-1.0, 1.0]:
			b.lathe(Vector3(6.5 + s * 1.55 + t * 0.10, 1.72, 1.75), [Vector2(0.05, 0), Vector2(0, 0.16)], 5)
		b.solid(Vector3(6.5 + s * 1.55, 0.9, 1.75), Vector3(0.56, 1.8, 0.56))
	_home()
	k.railings(Vector3(HS.position.x + 1.9, 0, 40.2), Vector3(HS.position.x + 1.9, 0, 44.7), 1.5)
	k.railings(Vector3(HS.position.x + 1.9, 0, 48.3), Vector3(HS.position.x + 1.9, 0, 52.9), 1.5)
	for q in [[63.0, 42.2], [62.9, 50.8]]:                     # what once was box in stone tubs
		b.use("ashlar", Color(0.45, 0.45, 0.46))
		b.lathe(Vector3(q[0], 0, q[1]), [Vector2(0.30, 0), Vector2(0.42, 0.55), Vector2(0.46, 0.60), Vector2(0.36, 0.60)], 10)
		k.tree(Vector3(q[0], 0.5, q[1]), 2.3, 0.0, Color(0.5, 0.5, 0.5), false, 1)

## The sanatorium: 20 m, white stone, three floors of iron galleries where the sick lie in the air; a garden before it.
func _sanatorium(z: float) -> void:
	const W := 20.0
	_row(HS.end.x, z, -PI * 0.5)
	var st := Color(0.94, 0.92, 0.88)
	var holes: Array = []
	for f in 3:
		for i in 7:
			if f == 0 and i == 3:
				continue
			var c := 1.45 + i * 2.85
			holes.append([c - 0.62, c + 0.62, 1.0 + f * 3.6 + (0.0 if f else 0.2), 3.4 + f * 3.6])
	b.use("plaster", st)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(W, 0), 0, 11.6, holes + [[9.2, 10.8, 0.48, 3.4]], 0.24, 0.7)
	b.wall(Vector2(W, 0), Vector2(W, -10), 0, 11.6)
	b.wall(Vector2(0, -10), Vector2(0, 0), 0, 11.6)
	b.wall(Vector2(W, -10), Vector2(0, -10), 0, 11.6)
	b.use("slate")
	b.quad(Vector3(-0.2, 11.6, 2.1), Vector3(W + 0.2, 11.6, 2.1), Vector3(W + 0.2, 14.4, -5.0), Vector3(-0.2, 14.4, -5.0))
	b.quad(Vector3(W + 0.2, 11.6, 2.1), Vector3(-0.2, 11.6, 2.1), Vector3(-0.2, 11.5, 2.0), Vector3(W + 0.2, 11.5, 2.0))
	b.use("plaster", st)
	b.poly([Vector3(W, 11.6, 0.0), Vector3(W, 11.6, -10), Vector3(W, 14.4, -5)])
	b.poly([Vector3(0, 11.6, -10), Vector3(0, 11.6, 0.0), Vector3(0, 14.4, -5)])
	b.blocks_sun = false
	var was: float = k.lit
	k.lit = 0.5
	for q in holes:
		k.sash((q[0] + q[1]) * 0.5, q[2], q[1] - q[0], q[3] - q[2], Color("e6e0d0"), -0.16)
		k.surround((q[0] + q[1]) * 0.5, q[2], q[1] - q[0], q[3] - q[2], "flat", Color(0.78, 0.76, 0.70))
	k.lit = was
	var rail := Color(0.62, 0.70, 0.66)
	for f in 2:                                               # the galleries
		var y := 3.95 + f * 3.6
		b.use("deck", Color(0.62, 0.60, 0.55))
		b.box(Vector3(W * 0.5, y, 1.0), Vector3(W - 0.4, 0.12, 1.95), 0.01)
		b.use("iron", rail)
		b.box(Vector3(W * 0.5, y + 1.0, 1.90), Vector3(W - 0.4, 0.05, 0.05), 0.0)
		b.box(Vector3(W * 0.5, y + 0.2, 1.90), Vector3(W - 0.4, 0.04, 0.04), 0.0)
		for i in 72:
			b.box(Vector3(0.4 + i * 0.27, y + 0.58, 1.90), Vector3(0.016, 0.80, 0.016), 0.0, Basis.IDENTITY, ["+y", "-y"])
		for i in 4:                                            # long chairs with a blanket on them
			var x := 2.9 + i * 4.75
			b.use("deck", Color(0.52, 0.42, 0.32))
			b.box(Vector3(x, y + 0.36, 0.95), Vector3(1.7, 0.06, 0.62), 0.01)
			b.box(Vector3(x - 0.98, y + 0.62, 0.95), Vector3(0.62, 0.05, 0.62), 0.01, Basis(Vector3(0, 0, 1), -0.9))
			b.use("cloth", [Color("8a3a34"), Color("3a5a6a"), Color("c9c0a8"), Color("5a6a44")][(i + f) % 4])
			b.box(Vector3(x + 0.2, y + 0.43, 0.95), Vector3(1.2, 0.07, 0.66), 0.03)
	b.use("iron", rail)
	for i in 8:
		var x := 0.35 + i * 2.757
		b.lathe(Vector3(x, 0, 1.86), [Vector2(0.13, 0), Vector2(0.13, 0.2), Vector2(0.07, 0.3), Vector2(0.06, 11.4)], 8)
		for y in [3.6, 7.2, 10.8]:
			for s in ([1.0] if i == 0 else ([-1.0] if i == 7 else [-1.0, 1.0])):
				b.tube([Vector3(x, y - 0.55, 1.86), Vector3(x + s * 0.18, y - 0.14, 1.86), Vector3(x + s * 0.62, y + 0.20, 1.86)], 0.026, 0.022, 5)
		if not i in [3, 4]:
			b.solid(Vector3(x, 1.5, 1.86), Vector3(0.24, 3, 0.24))
	k.door(10.0, 0.48, 1.60, 2.92, Color("3a5a58"))
	k.porch(10.0, 0.48, 1.60, 2.92, Color(0.86, 0.84, 0.78))
	k.stoop(10.0, 2.4, 0.48, 3)
	k.door_of("sanatorium", 10.0, 1.75, 0.48)
	b.use("paintwood", Color(0.90, 0.88, 0.82))
	b.box(Vector3(10.0, 3.98, 2.02), Vector3(6.4, 0.62, 0.06), 0.015)
	k.sign_text("SANATORIUM", Vector3(10.0, 3.98, 2.055), 0.46, Color(0.16, 0.26, 0.26))
	k.wall_lamp(Vector3(8.3, 2.9, 0.0), 0.9, 6.5)
	k.wall_lamp(Vector3(11.7, 2.9, 0.0), 0.9, 6.5)
	b.solid(Vector3(W * 0.5, 4, -5), Vector3(W, 8, 10))
	_home()
	# the garden: x 104.4 .. 110
	var gx := HS.end.x - 5.6
	var mid := z + 10.0
	for q in [[z + 0.4, mid - 1.3], [mid + 1.3, z + W - 0.4]]:
		_ground("grass", gx + 0.1, HS.end.x - 2.0, q[0], q[1], 0.02, Color(0.80, 0.84, 0.74), 4.0)
		a.lawns.append(Rect2(gx, q[0], 3.6, q[1] - q[0]))
		k.railings(Vector3(gx, 0, q[0] - 0.4), Vector3(gx, 0, q[1]), 1.1)
	_ground("gravel", gx - 0.1, HS.end.x, mid - 1.3, mid + 1.3, 0.022, Color(0.78, 0.74, 0.68), 3.0)
	_ground("gravel", HS.end.x - 2.0, HS.end.x, z, z + W, 0.018, Color(0.74, 0.70, 0.64), 4.0)
	b.use("ashlar", Color(0.76, 0.76, 0.74))
	for s in [-1.0, 1.0]:
		b.box(Vector3(gx, 0.9, mid + s * 1.42), Vector3(0.42, 1.8, 0.42), 0.03)
		b.lathe(Vector3(gx, 1.8, mid + s * 1.42), [Vector2(0.26, 0), Vector2(0.26, 0.06), Vector2(0.12, 0.12), Vector2(0.20, 0.28), Vector2(0.14, 0.42), Vector2(0, 0.46)], 10)
		b.solid(Vector3(gx, 0.9, mid + s * 1.42), Vector3(0.42, 1.8, 0.42))
	for q in [z, z + W]:
		k.railings(Vector3(gx, 0, q), Vector3(HS.end.x, 0, q), 1.1)
	k.tree(Vector3(gx + 1.7, 0, z + 2.6), 6.2, 0.9, Color(0.86, 0.96, 0.78))
	k.tree(Vector3(gx + 1.7, 0, z + W - 2.6), 6.6, 0.9, Color(1.0, 0.94, 0.78))
	k.bench(Vector3(gx + 1.2, 0.02, mid - 4.4), PI * 0.5)
	k.bench(Vector3(gx + 1.2, 0.02, mid + 4.4), PI * 0.5)
	for q in [mid - 1.9, mid + 1.9]:
		for i in 3:
			k.leaf_ball(Vector3(gx + 0.8 + i * 1.1, 0.25, q), 0.30, 7, 1, Color(0.66, 0.85, 0.60), 0.24)
			mq.blooms(Vector3(gx + 0.8 + i * 1.1, 0.40, q), 0.26, 6, [Color("e6d9c8"), Color("b89ad0"), Color("e6d9c8")][i], 0.036)

## The garden in the middle: a woman of stone who reads, trees, benches, gas light.
func _middle() -> void:
	_home()
	var g := Rect2(74.0, 48.6, 24.0, 16.8)
	_ground("grass", g.position.x, g.end.x, g.position.y, g.end.y, 0.02, Color(0.78, 0.82, 0.72), 6.0)
	a.lawns.append(g.grow(-0.2))
	var c := g.get_center()
	const Y := 0.034
	b.use("gravel", Color(0.76, 0.72, 0.66))
	for q in [[g.position.x, g.end.x, c.y - 1.1, c.y + 1.1], [c.x - 1.1, c.x + 1.1, g.position.y, g.end.y]]:
		_ground("gravel", q[0], q[1], q[2], q[3], Y, Color(0.76, 0.72, 0.66), 4.0)
	b.use("gravel", Color(0.76, 0.72, 0.66))
	b.lathe(Vector3(c.x, Y + 0.003, c.y), [Vector2(4.2, 0), Vector2(0, 0.001)], 24)
	
	for sx in [-1.0, 1.0]:                                    # a low fence round the four lawns
		for sz in [-1.0, 1.0]:
			var ex: float = c.x + sx * g.size.x * 0.5
			var ez: float = c.y + sz * g.size.y * 0.5
			_low_rail(Vector3(ex, 0, ez), Vector3(c.x + sx * 1.3, 0, ez))
			_low_rail(Vector3(ex, 0, ez), Vector3(ex, 0, c.y + sz * 1.3))
			k.tree(Vector3(c.x + sx * 8.6, 0.0, c.y + sz * 5.4), 8.6 + sx + sz * 0.6, 0.95, [Color(1.0, 0.92, 0.76), Color(0.94, 0.98, 0.78), Color(1.0, 0.86, 0.70), Color(0.98, 0.96, 0.80)][int(sx + 1.0) + int((sz + 1.0) * 0.5)])
			for i in 9:
				k.grass(Vector3(c.x + sx * k.rng.randf_range(2.0, 11.4), 0.02, c.y + sz * k.rng.randf_range(2.0, 7.8)), k.rng.randf_range(0.25, 0.5), 3)
			b.xf = Transform3D.IDENTITY
	# her
	b.use("ashlar", Color(0.70, 0.70, 0.68))
	b.lathe(Vector3(c.x, 0, c.y), [Vector2(1.7, 0), Vector2(1.7, 0.18), Vector2(1.45, 0.18), Vector2(1.45, 0.36), Vector2(0.95, 0.36)], 8, Basis(Vector3.UP, PI * 0.125))
	b.box(Vector3(c.x, 1.15, c.y), Vector3(1.10, 1.70, 1.10), 0.05)
	b.box(Vector3(c.x, 2.06, c.y), Vector3(1.34, 0.16, 1.34), 0.05)
	var s := Color(0.80, 0.82, 0.80)
	var o := Vector3(c.x, 2.14, c.y)
	b.use("limewash", s, 0.6)
	b.lathe(o, [Vector2(0.44, 0), Vector2(0.42, 0.12), Vector2(0.31, 0.70), Vector2(0.24, 1.06), Vector2(0.27, 1.32), Vector2(0.23, 1.50), Vector2(0.09, 1.58), Vector2(0.08, 1.66)], 16, Basis.from_scale(Vector3(1, 1, 0.82)))
	for i in 11:                                              # the folds of her gown
		var t := TAU * i / 11.0
		b.tube([o + Vector3(sin(t) * 0.42, 0.02, cos(t) * 0.35), o + Vector3(sin(t) * 0.31, 0.62, cos(t) * 0.26), o + Vector3(sin(t) * 0.23, 1.02, cos(t) * 0.19)], 0.032, 0.016, 5)
	b.lathe(o + Vector3(0, 1.76, 0.05), [Vector2(0, -0.13), Vector2(0.075, -0.10), Vector2(0.105, 0.0), Vector2(0.09, 0.08), Vector2(0, 0.13)], 12, Basis(Vector3(1, 0, 0), 0.32))
	b.lathe(o + Vector3(0, 1.82, -0.05), [Vector2(0, -0.10), Vector2(0.10, -0.04), Vector2(0.11, 0.03), Vector2(0, 0.10)], 10)
	for sx in [-1.0, 1.0]:
		b.tube([o + Vector3(sx * 0.24, 1.44, 0.0), o + Vector3(sx * 0.32, 1.16, 0.08), o + Vector3(sx * 0.14, 1.12, 0.34)], 0.066, 0.045, 7)
		b.box(o + Vector3(sx * 0.11, 1.18, 0.40), Vector3(0.21, 0.27, 0.03), 0.01, Basis(Vector3(1, 0, 0), -0.85) * Basis(Vector3.UP, sx * 0.25))
	b.solid(Vector3(c.x, 1.0, c.y), Vector3(2.7, 2.0, 2.7))
	for q in [[c.x - 3.3, c.y - 2.6, PI * 0.25], [c.x + 3.3, c.y - 2.6, -PI * 0.25], [c.x - 3.3, c.y + 2.6, PI * 0.75], [c.x + 3.3, c.y + 2.6, -PI * 0.75]]:
		k.bench(Vector3(q[0], 0.03, q[1]), q[2])
	for q in [[72.2, 47.0], [99.8, 47.0], [72.2, 67.0], [99.8, 67.0], [86.0, 46.4], [86.0, 67.8], [66.6, 57.0], [102.4, 52.4], [102.4, 61.8]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]))
	k.gas_lamp(Vector3(c.x + 2.4, 0, c.y + 4.9), 0.9)
	_carriage(66.0, 43.6, 0.0, "horse2")
	_letter_box(Vector3(83.0, 0.01, 73.5), PI)
	_column(mq, Vector3(77.0, 0, 44.2))
	_trough(Vector3(96.0, 0, 43.4), 0.0)
	_stall(103.0, 71.6, PI, Color("5a3a24"), CREAM_, ["FarmCrate_Apple", "FarmCrate_Empty", "FarmCrate_Carrot"])
	_litter(63.0, 109.0, 41.0, 73.0, 60)

func _low_rail(p: Vector3, q: Vector3) -> void:
	var ln := p.distance_to(q)
	var d := (q - p) / ln
	var turn := Basis(Vector3.UP, atan2(-d.z, d.x))
	b.use("iron", Color(0.34, 0.36, 0.38))
	b.box((p + q) * 0.5 + Vector3(0, 0.44, 0), Vector3(ln, 0.035, 0.035), 0.0, turn)
	var n := int(ln / 0.42)
	for i in n + 1:
		b.tube([p + d * (ln * i / n), p + d * (ln * i / n) + Vector3(0, 0.44, 0)], 0.012, 0.012, 4)
	for i in n:                                               # bows between them
		var u := p + d * (ln * (i + 0.5) / n)
		b.tube([u - d * 0.20 + Vector3(0, 0.10, 0), u + Vector3(0, 0.36, 0), u + d * 0.20 + Vector3(0, 0.10, 0)], 0.009, 0.009, 4)
	b.solid((p + q) * 0.5 + Vector3(0, 0.4, 0), Vector3(ln, 0.8, 0.14), atan2(-d.z, d.x), true)

# ---------------------------------------------------------------- the chimneys over the roofs

func _stacks() -> void:
	_home()
	for q in [[45.0, 67.0, 34.0, 1.75], [9.8, 97.6, 22.0, 1.15], [44.0, 96.5, 19.0, 0.95]]:
		b.use("brick_red", Color(0.80, 0.70, 0.67))
		var h: float = q[2]
		var r: float = q[3]
		b.lathe(Vector3(q[0], 0, q[1]), [Vector2(r * 1.25, 0), Vector2(r * 1.22, h * 0.16), Vector2(r, h * 0.18), Vector2(r * 0.62, h * 0.93), Vector2(r * 0.86, h * 0.955), Vector2(r * 0.86, h * 0.985), Vector2(r * 0.66, h)], 12)
		b.use("iron", Color(0.34, 0.33, 0.33))
		for i in 6:
			var y := h * (0.28 + i * 0.11)
			var rr: float = lerpf(r, r * 0.62, (y / h - 0.18) / 0.75) + 0.03
			b.lathe(Vector3(q[0], y, q[1]), [Vector2(rr, 0), Vector2(rr + 0.03, 0.02), Vector2(rr + 0.03, 0.12), Vector2(rr, 0.14)], 12)
		k.smoke.append(Vector3(q[0], h + 0.3, q[1]))
	# roofs behind the roofs, so that nobody looks out of the city
	_far_row(10.0, 64.0, 100.0, PI, 13.0, 0.4)
	_far_row(112.0, 122.0, 84.0, PI, 13.0, 0.4)

# ---------------------------------------------------------------- doors, spots, ways

func _places() -> void:
	a.spawn("from_market", 14.0, 77.4, 0.0)
	a.spawn("from_church_square", 104.0, 41.4, 0.0)
	a.spawn("mill_street", 40.0, 82.0, -PI * 0.5)
	a.spawn("square", 86.0, 69.6, PI)
	for n in ["mill", "foundry", "library", "institute", "sanatorium", "research", "match"]:
		var q: Array = k.doors[n]
		var y: float = q[0].y
		a.spawn("from_" + n, q[0].x, q[0].z, q[1] + PI, 0.0)
		a.use(n + "_door", q[0].x, q[0].z, "enter", 1.35, 1.45, q[2])
		a.spots["door_" + n] = [q[0], q[1]]
		if y > 0.5:
			a.spawns["from_" + n][0].y = 0.0

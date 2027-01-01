extends "res://scripts/games/turned2/turned2_works.gd"

## Turned (3D): Cathedral Hill, the old town north of her street, a place of its own ("hill") in the same coordinates as the other
## quarters (docs/turned/WORLD_MAP_AND_QUESTS.md, D5). Two covered ways lead up without a loading screen (turned2_tunnels.gd).
##   the square      (group "sq")  before the cathedral: the old column, the chapter's houses, the archive, the bell tower
##   Yew Lane        (group "yl")  almshouses on one side, the wall of the cemetery on the other
##   the cemetery    (group "cm")  graves in four fields, the tombs of the families, the crypt
##   the cloister    (group "cl")  a walk of arches round a garden of herbs, behind the houses in the west
## x runs east, z south, metres. turned2_works.gd lends its pieces.

const SQ := Rect2(-44.0, -74.0, 78.0, 50.0)
const YL := Rect2(34.0, -50.0, 66.0, 12.0)
const CM := Rect2(44.0, -98.0, 56.0, 48.0)
const CL := Rect2(-86.0, -62.0, 32.0, 30.0)
const MID := -5.0                # the middle of the cathedral, and of the square
const GREY := Color(0.64, 0.66, 0.68)
const CRYPT := Vector3(90.0, 0.0, -94.4)    # the tomb that is not locked

func in_view(group: String, c: Vector3) -> bool:
	match group:
		"cl":                                                 # through the gate passage one sees only a strip of it
			return c.x < -43.0 or absf(c.z + 46.0) < 2.6 + (c.x + 44.0) * 0.42
		"cm":
			return c.x > -40.0
		"yl":
			return c.x > -46.0
		"sq":
			return c.x < 66.0 or c.z > -51.0
	return true

func height(_x: float, _z: float) -> float:
	return -99.0

func _cathedral_hill() -> void:
	mq = Market.new(self)
	_ground("dirt", -140.0, 150.0, -150.0, -8.0, -0.09, Color(0.60, 0.61, 0.58), 60.0)
	b.group = "sq"
	Tunnels.draw(b, k, Tunnels.PASSAGE, false)
	_cathedral_square()
	b.group = "yl"
	Tunnels.draw(b, k, Tunnels.TOWER, true)
	_yew_lane()
	b.group = "cm"
	_cemetery()
	b.group = "cl"
	_cloister()
	b.group = ""
	_cathedral()
	_bell_tower()
	_roofs_behind()
	_hill_places()
	_home()
	a.bounds = AABB(Vector3(-86.5, -1, -98.5), Vector3(187.0, 14, 86.0))
	a.look = {"fog": 0.0090, "mist": 0.024, "cover": 0.55, "wet": 0.70, "rain": 0.0, "leaves": 0.9, "wind": 1.1, "fog_low": 0.0, "sun": 1.0, "exposure": 1.0, "night_exposure": 1.45}

# ---------------------------------------------------------------- the square

func _cathedral_square() -> void:
	var x0 := SQ.position.x
	var x1 := SQ.end.x
	var z0 := SQ.position.y
	var z1 := SQ.end.y
	_ground("cobble", x0, x1, z0, z1, 0.0, Color(0.96, 0.95, 0.93))
	for q in [[x0, x1, z1 - 2.2, z1], [x0, x0 + 2.2, z0, z1 - 2.2], [x1 - 2.2, x1, z0, z1 - 2.2]]:
		_ground("flagstone", q[0], q[1], q[2], q[3], 0.010, Color(1.0, 0.98, 0.95))
	_ground("flagstone", MID - 21.0, MID + 21.0, z0, z0 + 7.0, 0.012, Color(0.96, 0.95, 0.93), 5.0)      # before the three doors
	_ground("flagstone", MID - 2.4, MID + 2.4, z0 + 7.0, z1 - 2.2, 0.011, Color(0.92, 0.91, 0.90), 5.0)    # and the way to them
	_gutter(x0, x1, z0 - 4.0, z1, 2.28)
	# south: the chapter's houses, and the way down to the market
	var sx := x1
	for h in [{"who": "hl_s1", "w": 9.0, "floors": 4, "layer": "ashlar", "tint": Color(0.90, 0.88, 0.84), "cols": 3, "door": 1, "hood": "pediment", "roof": "mansard", "door_paint": GREEN},
			{"who": "hl_s2", "w": 9.5, "floors": 3, "layer": "brick_red", "cols": 3, "door": 2, "hood": "hood", "roof": "mansard", "door_paint": Color("20343a")},
			{"who": "hl_s3", "w": 9.0, "floors": 4, "layer": "plaster", "tint": Color(0.80, 0.75, 0.66), "cols": 3, "door": 0, "hood": "flat", "roof": "gable", "door_paint": WINE, "shut": Color("2c4438")},
			{"who": "sh_candles", "w": 8.0, "floors": 3, "layer": "brick_brown", "cols": 3, "hood": "brick", "roof": "mansard", "shop": {"name": "CANDLES", "paint": Color("3a2a1c"), "awning": [Color("6a5a2c"), Color("dccfb0")], "door": 4.0, "goods": "bottles"}},
			{"who": "hl_s4", "w": 8.5, "floors": 3, "layer": "ashlar", "cols": 3, "door": 1, "hood": "hood", "roof": "parapet", "door_paint": BLACK},
			{"who": "hl_s5", "w": 8.0, "floors": 4, "layer": "brick_red", "tint": Color(0.86, 0.78, 0.76), "cols": 2, "door": 0, "hood": "brick", "roof": "gable", "door_paint": Color("2c3a4a")}]:
		k.at(sx, 0, z1, PI)
		h["rise"] = 0.32
		k.house(h)
		sx -= h.w
	_home()
	_arch(Transform3D(Basis(Vector3.UP, PI), Vector3(-18.0, 0, z1)), "", true)
	for i in 2:
		k.at(-30.0 - i * 7.0, 0, z1, PI)
		k.house([{"who": "hl_s6", "w": 7.0, "floors": 3, "layer": "brick_brown", "tint": Color(0.94, 0.88, 0.84), "cols": 2, "door": 1, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": GREEN},
			{"who": "hl_s7", "w": 7.0, "floors": 4, "layer": "plaster", "tint": Color(0.72, 0.70, 0.66), "cols": 2, "door": 0, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": WINE, "shut": Color("3a2420")}][i])
	# west, from the south: two houses, the gate of the cloister, the archive
	_row(x0, z1, PI * 0.5)
	k.house({"who": "hl_w1", "w": 8.0, "floors": 3, "layer": "ashlar", "tint": Color(0.84, 0.83, 0.80), "cols": 3, "door": 1, "hood": "pediment", "roof": "mansard", "rise": 0.32, "door_paint": Color("20343a")})
	_row(x0, z1 - 8.0, PI * 0.5)
	k.house({"who": "sh_vestments", "w": 8.0, "floors": 3, "layer": "brick_red", "tint": Color(0.80, 0.72, 0.72), "cols": 3, "hood": "flat", "roof": "mansard", "shop": {"name": "VESTMENTS", "paint": Color("2a1c2c"), "door": 2.2, "goods": "cloth", "open": false}})
	_home()
	_arch(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, 0, -40.0)), "", true)
	_archive(-52.0)
	# east, from the north: the great house nobody lives in, a dean's house, the lane, two houses
	b.group = ""
	_empty_house(z0)
	_row(x1, z0 + 12.0, -PI * 0.5)
	k.house({"who": "hl_e2", "w": 12.0, "floors": 3, "gh": 4.0, "layer": "brick_red", "cols": 4, "door": 1, "hood": "pediment", "roof": "mansard", "rise": 0.48, "door_paint": BLACK})
	mq._oriel(7.6, 4.65, 2.8, Color("c9c4b4"))
	b.group = "sq"
	_row(x1, -38.0, -PI * 0.5)
	k.house({"who": "hl_e3", "w": 7.0, "floors": 3, "layer": "plaster", "tint": Color(0.78, 0.74, 0.64), "cols": 2, "door": 0, "hood": "hood", "roof": "gable", "rise": 0.32, "door_paint": Color("2c3a2a")})
	_row(x1, -31.0, -PI * 0.5)
	k.house({"who": "hl_e4", "w": 7.0, "floors": 4, "layer": "ashlar", "cols": 2, "door": 1, "hood": "flat", "roof": "mansard", "rise": 0.32, "door_paint": WINE})
	# north, left of the cathedral: where the canons live
	for i in 2:
		k.at(x0 + i * 9.0, 0, z0)
		k.house([{"who": "hl_n1", "w": 9.0, "floors": 3, "layer": "rubble", "tint": Color(0.90, 0.90, 0.88), "cols": 3, "door": 2, "hood": "flat", "roof": "gable", "rise": 0.32, "door_paint": Color("3a2a1c")},
			{"who": "hl_n2", "w": 9.0, "floors": 3, "layer": "ashlar", "tint": Color(0.80, 0.80, 0.78), "cols": 3, "door": 0, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": GREEN}][i])
	_home()
	k.ivy(x0 + 0.2, x0 + 6.0, 0.4, 7.4, z0 + 0.03, 0.55)
	_old_column(Vector3(MID, 0, -46.0))
	# two lawns with old trees
	for s in [-1.0, 1.0]:
		var r := Rect2(MID + s * 17.5 - 9.0, -62.0, 18.0, 13.0)
		_lawn(r, s < 0.0)
		for q in [Vector2(-5.6, -3.2), Vector2(5.4, 3.0)]:
			var c: Vector2 = r.get_center() + q
			k.tree(Vector3(c.x, 0.0, c.y), 10.5 + k.rng.randf() * 2.5, 1.0, Color(1.0, 0.90, 0.74) if s < 0.0 else Color(0.94, 0.97, 0.78), true, 2)
		k.bench(Vector3(r.get_center().x, 0.01, r.end.y + 1.0), 0.0)
		k.bench(Vector3(r.get_center().x, 0.01, r.position.y - 1.0), PI)
	for q in [[-36.0, -30.0], [-36.0, -44.0], [-36.0, -66.0], [-13.0, -30.0], [3.0, -30.0], [26.0, -30.0], [26.0, -44.5], [26.0, -66.0], [-12.0, -65.0], [2.0, -65.0], [-15.0, -45.0], [5.0, -45.0]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]))
	_carriage(18.0, -33.0, PI * 0.5)
	_trough(Vector3(28.6, 0, -35.4), PI * 0.5)
	_letter_box(Vector3(-16.6, 0.01, -25.0), PI)
	_column(mq, Vector3(-32.4, 0, -36.0))
	_stall(-10.5, -28.6, PI, Color("6a5a2c"), CREAM_, ["FarmCrate_Empty", "FarmCrate_Apple", "FarmCrate_Empty"])
	_cart(8.6, -30.6, 0.5)
	mq.bill(Vector3(-43.95, 1.70, -41.9), PI * 0.5, ["CATHEDRAL", "BELLS AT SIX"], Color("d9cba4"), 0.80)
	_litter(x0 + 1.0, x1 - 1.0, z0 + 8.0, z1 - 1.0, 90)
	for i in 30:
		k.fallen(Vector3(k.rng.randf_range(x0 + 2.0, x1 - 2.0), 0.016, k.rng.randf_range(-64.0, -40.0)), 0.9)

## A lawn with a low rail round it, open towards its two benches.
func _lawn(r: Rect2, flowers: bool) -> void:
	_ground("grass", r.position.x, r.end.x, r.position.y, r.end.y, 0.02, Color(0.78, 0.82, 0.72), 6.0)
	a.lawns.append(r.grow(-0.2))
	for z in [r.position.y, r.end.y]:
		_low_rail(Vector3(r.position.x, 0, z), Vector3(r.get_center().x - 1.6, 0, z))
		_low_rail(Vector3(r.get_center().x + 1.6, 0, z), Vector3(r.end.x, 0, z))
	for x in [r.position.x, r.end.x]:
		_low_rail(Vector3(x, 0, r.position.y), Vector3(x, 0, r.end.y))
	for i in 16:
		k.grass(Vector3(k.rng.randf_range(r.position.x + 0.5, r.end.x - 0.5), 0.02, k.rng.randf_range(r.position.y + 0.5, r.end.y - 0.5)), k.rng.randf_range(0.25, 0.5), 3)
	if flowers:
		for i in 5:
			var p := Vector3(r.position.x + 2.0 + i * 3.4, 0.25, r.get_center().y)
			k.leaf_ball(p, 0.30, 7, 1, Color(0.66, 0.85, 0.60), 0.24)
			mq.blooms(p + Vector3(0, 0.15, 0), 0.26, 6, [Color("e6d9c8"), Color("7a2a3a"), Color("b89ad0")][i % 3], 0.036)

## What is left of an old vow against the sickness: a twisted column on three steps, with a lantern of iron where the saint stood.
func _old_column(p: Vector3) -> void:
	_home()
	b.use("ashlar", Color(0.70, 0.71, 0.70))
	b.lathe(p, [Vector2(3.0, 0), Vector2(3.0, 0.16), Vector2(2.4, 0.16), Vector2(2.4, 0.32), Vector2(1.8, 0.32), Vector2(1.8, 0.48), Vector2(0, 0.49)], 8, Basis(Vector3.UP, PI * 0.125))
	b.box(p + Vector3(0, 1.20, 0), Vector3(1.5, 1.44, 1.5), 0.06)
	b.box(p + Vector3(0, 2.0, 0), Vector3(1.8, 0.18, 1.8), 0.05)
	b.use("limewash", Color(0.74, 0.76, 0.74), 0.6)
	b.lathe(p + Vector3(0, 2.09, 0), [Vector2(0.52, 0), Vector2(0.52, 0.12), Vector2(0.36, 0.26), Vector2(0.33, 4.4), Vector2(0.46, 4.56), Vector2(0.58, 4.86), Vector2(0.58, 5.0), Vector2(0, 5.02)], 18)
	for s in 3:                                               # the twist
		var pts: Array = []
		for i in 25:
			var t := TAU * (s / 3.0 + i / 24.0 * 1.6)
			pts.append(p + Vector3(cos(t) * 0.35, 2.40 + i * 0.172, sin(t) * 0.35))
		b.tube(pts, 0.085, 0.075, 6)
	k.lantern(p + Vector3(0, 7.12, 0), 0.22, 0.32, 0.62)
	k.lamp(p + Vector3(0, 7.5, 0), 1.3, 11.0)
	b.solid(p + Vector3(0, 1.0, 0), Vector3(5.2, 2.0, 2.4))
	b.solid(p + Vector3(0, 1.0, 0), Vector3(2.4, 2.0, 5.2))
	b.solid(p + Vector3(0, 1.0, 0), Vector3(4.2, 2.0, 4.2))
	for i in 7:                                               # somebody still leaves candles there
		var t := PI * 0.18 * (i - 3)
		b.use("limewash", Color(1.0, 0.94, 0.80))
		b.lathe(p + Vector3(sin(t) * 1.9, 0.32, cos(t) * 1.9), [Vector2(0.032, 0), Vector2(0.030, 0.10 + 0.03 * (i % 3)), Vector2(0, 0.11 + 0.03 * (i % 3))], 7)
		k.flame(p + Vector3(sin(t) * 1.9, 0.43 + 0.03 * (i % 3), cos(t) * 1.9), 0.05)
	k.lamp(p + Vector3(0, 0.8, 2.3), 0.6, 4.0, Color("ffa54e"), "candle")

## The chapter's archive: 22 m of blind arches, iron shutters before the upper windows, one door with a lamp.
func _archive(z: float) -> void:
	const W := 22.0
	_row(SQ.position.x, z, PI * 0.5)
	var c := Color(0.74, 0.73, 0.70)
	var holes: Array = []
	for i in 7:
		if i != 3:
			holes.append([1.0 + i * 3.0, 3.0 + i * 3.0, 1.4, 5.0])
		holes.append([1.3 + i * 3.0, 2.7 + i * 3.0, 7.2, 9.4])
	holes.append([10.1, 11.9, 0.48, 3.6])
	b.use("ashlar", c)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(W, 0), 0, 11.6, holes, 0.35, 0.6)
	b.wall(Vector2(W, 0), Vector2(W, -9), 0, 11.6)
	b.wall(Vector2(0, -9), Vector2(0, 0), 0, 11.6)
	b.blocks_sun = false
	k._roof("mansard", W, 9.0, 11.9, "ashlar", c, c, CREAM_)
	for q in holes:
		if q[2] < 1.0:
			continue
		if q[2] < 5.0:
			_iron_window(q, -0.30, 4, 5, 0.25)
			_brick_arch(q, Color(0.60, 0.55, 0.52))
		else:
			b.use("iron", Color(0.24, 0.27, 0.27))
			for s in 2:
				b.box(Vector3(lerpf(q[0], q[1], 0.25 + 0.5 * s), (q[2] + q[3]) * 0.5, -0.16), Vector3((q[1] - q[0]) * 0.49, q[3] - q[2], 0.05), 0.01)
	b.use("ashlar", c.lightened(0.05))
	for i in 8:
		b.box(Vector3(0.5 + i * 3.0, 5.4, 0.10), Vector3(0.62, 10.8, 0.26), 0.03)
	for y in [5.9, 10.9]:
		b.sweep(Vector3(0, y, 0), Vector3(W, y, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.24, 0.06), Vector2(0.34, 0.24), Vector2(0.34, 0.36), Vector2(0, 0.46)])
	k.door(11.0, 0.48, 1.8, 3.1, Color("1c2420"))
	k.stoop(11.0, 3.0, 0.48, 3)
	k.door_of("archive", 11.0, 1.65, 0.48)
	b.use("paintwood", Color(0.08, 0.09, 0.08))
	b.box(Vector3(11.0, 4.35, 0.12), Vector3(5.2, 0.56, 0.06), 0.012)
	k.sign_text("CHAPTER ARCHIVE", Vector3(11.0, 4.35, 0.16), 0.34, Color(0.82, 0.72, 0.48))
	k.wall_lamp(Vector3(9.3, 2.9, 0.22), 0.9, 6.5)
	b.solid(Vector3(W * 0.5, 5, -4.5), Vector3(W, 10, 9))
	_home()

## The great house nobody lives in: every shutter closed, grass on the steps, the knocker wrapped in cloth.
func _empty_house(z: float) -> void:
	_row(SQ.end.x, z, -PI * 0.5)
	k.house({"who": "hl_empty", "w": 12.0, "floors": 3, "gh": 4.0, "layer": "ashlar", "tint": Color(0.68, 0.68, 0.68), "cols": 4, "door": 2, "hood": "pediment", "roof": "mansard", "rise": 0.48, "door_paint": Color("1a2022"), "shut": Color("20282a"), "lit": 0.0})
	for i in 4:                                               # boards over the windows below
		if i == 2:
			continue
		b.use("deck", Color(0.34, 0.30, 0.26))
		for j in 4:
			b.box(Vector3(1.5 + i * 3.0, 1.45 + j * 0.44, 0.13 + 0.01 * (j % 2)), Vector3(1.36, 0.30, 0.04), 0.008, Basis(Vector3(0, 0, 1), 0.05 * (j - 1.5)))
	k.ivy(0.2, 5.4, 0.3, 8.6, 0.04, 0.9)
	k.ivy(9.4, 11.9, 0.3, 10.4, 0.04, 0.8)
	b.use("cloth", Color(0.20, 0.18, 0.16))
	b.lathe(Vector3(7.5, 1.95, -0.06), [Vector2(0, -0.10), Vector2(0.07, -0.05), Vector2(0.07, 0.05), Vector2(0, 0.10)], 8)
	for i in 8:
		k.grass(Vector3(6.3 + i * 0.35, 0.02, 1.75 + 0.1 * (i % 2)), 0.3, 3)
	_home()

# ---------------------------------------------------------------- the cathedral

## An arch of `n` orders round a doorway or a window: hw half as wide as the opening, h to where the arch begins.
func _pointed(x: float, y: float, hw: float, h: float, z: float, n: int, c: Color) -> void:
	for i in n:
		b.use("ashlar", c.lightened(0.045 * i))
		var w := hw + 0.10 + i * 0.22
		for s in [-1.0, 1.0]:
			b.box(Vector3(x + s * w, y + h * 0.5, z + i * 0.13), Vector3(0.19, h, 0.24), 0.04)
			var pts: Array = []
			for j in 8:
				var t := j / 7.0
				pts.append(Vector3(x + (s * w * cos(t * PI * 0.5) if j < 7 else 0.0), y + h + sin(t * PI * 0.5) * (hw * 1.35 + i * 0.22), z + i * 0.13))
			b.tube(pts, 0.12, 0.12, 6)

## A tall window with a point: glass with stone bars, in a hole of the wall that is already there.
func _lancet(x: float, y0: float, hw: float, y1: float, z: float, c: Color, on: float = 1.0) -> void:
	k.glass(Vector3(x - hw, y0, z), Vector3(x + hw, y1, z), on, 0.0, 0.0)
	b.use("ashlar", c.lightened(0.06))
	b.box(Vector3(x, (y0 + y1) * 0.5, z + 0.05), Vector3(0.10, y1 - y0, 0.12), 0.02)
	var n := int((y1 - y0) / 0.95)
	for i in range(1, n):
		b.box(Vector3(x, lerpf(y0, y1, float(i) / n), z + 0.04), Vector3(hw * 2.0, 0.055, 0.09), 0.0)
	for s in [-1.0, 1.0]:                                     # the corners over the point
		var tri := [Vector3(x, y1, z + 0.09), Vector3(x + s * hw, y1, z + 0.09), Vector3(x + s * hw, y1 - hw * 1.5, z + 0.09)]
		if s > 0.0:
			tri.reverse()
		b.poly(tri)

## Two towers, a gable with a great rose between them, three doors; the nave behind with its buttresses.
func _cathedral() -> void:
	k.at(MID, 0, SQ.position.y)
	var st := GREY
	var deep := 26.0
	b.use("ashlar", st)
	b.blocks_sun = true
	b.wall(Vector2(-8.0, 0), Vector2(8.0, 0), 0, 20.0, [[6.2, 9.8, 0.45, 5.2], [4.0, 12.0, 9.0, 17.0]], 0.7)
	b.poly([Vector3(-8.0, 20.0, 0), Vector3(8.0, 20.0, 0), Vector3(0, 29.0, 0)])
	for s in [-1.0, 1.0]:
		var x: float = s * 12.5
		var c := [[3.1, 5.9, 0.45, 3.9], [3.4, 5.6, 7.4, 12.6], [1.6, 3.4, 18.4, 25.0], [5.6, 7.4, 18.4, 25.0]]
		b.wall(Vector2(x - 4.5, 0.6), Vector2(x + 4.5, 0.6), 0, 28.0, c, 0.6)
		b.wall(Vector2(x + 4.5, 0.6), Vector2(x + 4.5, -8.4), 0, 28.0, [[1.6, 3.4, 18.4, 25.0], [5.6, 7.4, 18.4, 25.0]], 0.5)
		b.wall(Vector2(x - 4.5, -8.4), Vector2(x - 4.5, 0.6), 0, 28.0, [[1.6, 3.4, 18.4, 25.0], [5.6, 7.4, 18.4, 25.0]], 0.5)
		b.wall(Vector2(x + 4.5, -8.4), Vector2(x - 4.5, -8.4), 0, 28.0)
	# nave and aisles
	for s in [-1.0, 1.0]:
		var holes: Array = []
		var high: Array = []
		for i in 4:
			holes.append([1.3 + i * 4.3, 3.1 + i * 4.3, 2.4, 7.4])
			high.append([1.3 + i * 4.3, 3.1 + i * 4.3, 12.0, 16.4])
		if s < 0.0:                                             # (that wall is measured from its other end)
			for w in [holes, high]:
				for i in 4:
					w[i] = [deep - 8.4 - w[i][1], deep - 8.4 - w[i][0], w[i][2], w[i][3]]
		var p := Vector2(s * 15.0, -8.4)
		var q := Vector2(s * 15.0, -deep)
		b.use("ashlar", st.darkened(0.05))
		b.wall(p if s > 0.0 else q, q if s > 0.0 else p, 0, 9.0, holes, 0.5)
		p.x = s * 8.0
		q.x = s * 8.0
		b.wall(p if s > 0.0 else q, q if s > 0.0 else p, 9.0, 18.5, high, 0.4)
		b.use("slate", Color(0.88, 0.90, 0.94))
		var r := [Vector3(s * 15.3, 9.0, -8.4), Vector3(s * 15.3, 9.0, -deep), Vector3(s * 8.0, 11.4, -deep), Vector3(s * 8.0, 11.4, -8.4)]
		var t := [Vector3(s * 8.4, 18.4, -0.6), Vector3(s * 8.4, 18.4, -deep), Vector3(0, 28.4, -deep), Vector3(0, 28.4, -0.6)]
		for f in [r, t]:
			if s < 0.0:
				f.reverse()
			b.quad(f[0], f[1], f[2], f[3])
	b.use("ashlar", st.darkened(0.05))
	b.wall(Vector2(15.0, -deep), Vector2(-15.0, -deep), 0, 9.0)
	b.wall(Vector2(8.0, -deep), Vector2(-8.0, -deep), 9.0, 18.5)
	b.poly([Vector3(8.0, 18.5, -deep), Vector3(-8.0, 18.5, -deep), Vector3(0, 28.0, -deep)])
	b.blocks_sun = false
	for s in [-1.0, 1.0]:
		var keep: Transform3D = b.xf
		b.xf = keep * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 15.0, 0, 0))
		for i in 4:
			var x: float = s * (8.4 + 2.2 + i * 4.3)
			_lancet(x, 2.4, 0.9, 7.4, -0.45, st)
			b.use("ashlar", st.darkened(0.03))
			for g in [[3.4, 1.5], [9.6, 1.0]]:
				b.box(Vector3(x + 2.15, g[0], g[1] * 0.5), Vector3(0.95, 6.8 if g[0] < 5.0 else 5.6, g[1]), 0.05)
			b.tube([Vector3(x + 2.15, 11.6, 0.5), Vector3(x + 2.15, 14.4, -3.2), Vector3(x + 2.15, 16.2, -6.9)], 0.30, 0.24, 6)      # the flying buttress
			b.lathe(Vector3(x + 2.15, 12.4, 0.5), [Vector2(0.42, 0), Vector2(0, 2.6)], 6)
			_lancet(x, 12.0, 0.9, 16.4, -7.35, st)
		b.xf = keep
	# the west front: three doors under their arches
	_pointed(0.0, 0.45, 1.8, 3.1, 0.06, 5, st)
	for s in [-1.0, 1.0]:
		_pointed(s * 12.5, 0.45, 1.4, 2.1, 0.66, 4, st)
	for q in [[0.0, 1.8, 3.3, -0.55], [-12.5, 1.4, 2.3, 0.10], [12.5, 1.4, 2.3, 0.10]]:
		b.use("varnish", Color(0.22, 0.125, 0.08))
		for s in [-1.0, 1.0]:
			b.box(Vector3(q[0] + s * q[1] * 0.5, 0.45 + q[2] * 0.5, q[3]), Vector3(q[1] * 0.98, q[2], 0.10), 0.012)
		b.use("iron", IRON)
		for s in [-1.0, 1.0]:
			for y in [0.25, 0.55, 0.85]:
				b.box(Vector3(q[0] + s * q[1] * 0.46, 0.45 + q[2] * y, q[3] + 0.06), Vector3(q[1] * 0.82, 0.08, 0.02), 0.004)
		b.use("ashlar", st.lightened(0.05))                     # the field over the door, with a figure in it
		var w: float = q[1]
		var y: float = 0.45 + q[2]
		b.poly([Vector3(q[0] - w, y, q[3]), Vector3(q[0] + w, y, q[3]), Vector3(q[0] + w * 0.78, y + w * 0.66, q[3]), Vector3(q[0], y + w * 1.16, q[3]), Vector3(q[0] - w * 0.78, y + w * 0.66, q[3])])
		for i in 3:
			_figure(Vector3(q[0] + (i - 1) * w * 0.42, y + 0.04, q[3] + 0.04), 0.62 * w if i == 1 else 0.44 * w, i != 1, 0.0)
	# the rose
	var o := Vector3(0, 13.0, -0.5)
	k.glass(Vector3(-4.0, 9.0, -0.62), Vector3(4.0, 17.0, -0.62), 1.0, 0.0, 0.0)
	b.use("ashlar", st.lightened(0.04))
	for r in [[3.95, 0.34], [2.55, 0.13], [1.0, 0.15]]:
		var ring: Array = []
		for i in 33:
			ring.append(o + Vector3(cos(TAU * i / 32.0) * r[0], sin(TAU * i / 32.0) * r[0], 0.05))
		b.tube(ring, r[1], r[1], 6)
	for i in 12:
		var t := TAU * i / 12.0
		b.tube([o + Vector3(cos(t) * 1.0, sin(t) * 1.0, 0.05), o + Vector3(cos(t) * 3.9, sin(t) * 3.9, 0.05)], 0.085, 0.085, 5)
		var eye: Array = []
		var m := o + Vector3(cos(t + TAU / 24.0) * 3.15, sin(t + TAU / 24.0) * 3.15, 0.05)
		for j in 9:
			eye.append(m + Vector3(cos(TAU * j / 8.0) * 0.52, sin(TAU * j / 8.0) * 0.52, 0))
		b.tube(eye, 0.065, 0.065, 5)
	for sx in [-1.0, 1.0]:                                    # the four corners round it
		for sy in [-1.0, 1.0]:
			var fan: Array = [Vector3(sx * 4.0, 13.0 + sy * 4.0, -0.44)]
			for i in 7:
				var t := PI * 0.5 * i / 6.0
				fan.append(Vector3(sx * cos(t) * 3.95, 13.0 + sy * sin(t) * 3.95, -0.44))
			if sx * sy > 0.0:
				fan.reverse()
			b.poly(fan)
	# the towers: windows, louvres, galleries, pinnacles; only the left one ever got its spire
	for s in [-1.0, 1.0]:
		var x: float = s * 12.5
		_lancet(x, 7.4, 1.1, 12.6, 0.12, st)
		for c in [-4.5, 4.5]:
			for q in [[0.0, 9.0, 1.3], [9.0, 18.0, 0.95], [18.0, 27.0, 0.65]]:
				b.use("ashlar", st.darkened(0.02))
				b.box(Vector3(x + c, (q[0] + q[1]) * 0.5, 0.62 + q[2] * 0.35), Vector3(1.05, q[1] - q[0], q[2] + 0.2), 0.05)
		b.use("deck", Color(0.42, 0.40, 0.37))
		for c in [-2.0, 2.0]:
			for i in 15:
				b.box(Vector3(x + c, 18.7 + i * 0.42, 0.25), Vector3(1.8, 0.05, 0.34), 0.0, Basis(Vector3(1, 0, 0), 0.6))
			for side in [-1.0, 1.0]:
				for i in 15:
					b.box(Vector3(x + side * 4.15, 18.7 + i * 0.42, -3.9 + c), Vector3(0.34, 0.05, 1.8), 0.0, Basis(Vector3(0, 0, 1), side * -0.6))
		b.use("ashlar", st.lightened(0.03))
		for y in [6.4, 16.8, 27.4]:
			b.sweep(Vector3(x - 4.7, y, 0.6), Vector3(x + 4.7, y, 0.6), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.14, 0.05), Vector2(0.30, 0.20), Vector2(0.30, 0.34), Vector2(0, 0.44)])
		for cx in [-4.2, 4.2]:
			for cz in [0.3, -8.1]:
				b.box(Vector3(x + cx, 29.0, cz), Vector3(0.9, 2.2, 0.9), 0.06)
				b.lathe(Vector3(x + cx, 30.1, cz), [Vector2(0.62, 0), Vector2(0, 3.2)], 6)
		for i in 9:
			b.box(Vector3(x - 3.2 + i * 0.8, 28.6, 0.45), Vector3(0.22, 1.2, 0.22), 0.02)
		b.box(Vector3(x, 29.25, 0.45), Vector3(7.4, 0.16, 0.34), 0.03)
	b.use("slate", Color(0.84, 0.88, 0.92))
	b.lathe(Vector3(-12.5, 28.0, -3.9), [Vector2(4.6, 0), Vector2(2.9, 3.4), Vector2(0, 21.0)], 8, Basis(Vector3.UP, PI * 0.125))
	b.lathe(Vector3(12.5, 28.0, -3.9), [Vector2(5.6, 0), Vector2(0, 1.6)], 4, Basis(Vector3.UP, PI * 0.25))
	b.use("iron", IRON)
	b.tube([Vector3(-12.5, 48.8, -3.9), Vector3(-12.5, 51.4, -3.9)], 0.06, 0.05, 6)
	b.box(Vector3(-12.5, 50.6, -3.9), Vector3(1.2, 0.11, 0.11), 0.02)
	b.use("deck", Color(0.40, 0.35, 0.29))                     # the mason's scaffold on the one that was never finished
	for cx in [8.4, 12.5, 16.6]:
		b.tube([Vector3(cx, 17.0, 1.9), Vector3(cx, 29.8, 1.9)], 0.07, 0.07, 6)
	for y in [19.0, 22.4, 25.8]:
		b.box(Vector3(12.5, y, 1.5), Vector3(9.0, 0.07, 1.0), 0.0)
	# galleries of the front, a statue in every niche
	b.use("ashlar", st.lightened(0.05))
	for y in [7.6, 18.6]:
		b.sweep(Vector3(-8.0, y, 0), Vector3(8.0, y, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.18, 0.05), Vector2(0.34, 0.22), Vector2(0.34, 0.38), Vector2(0, 0.48)])
	for i in 9:
		_figure(Vector3(-5.6 + i * 1.4, 19.2, 0.22), 1.3, i in [2, 6, 7], 0.0)
	b.use("flagstone")
	for i in 3:
		b.box(Vector3(0, 0.075 + i * 0.15, 1.9 - i * 0.42), Vector3(7.6 - i * 0.7, 0.15, 2.0), 0.02)
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * 12.5, 0.075 + i * 0.15, 2.0 - i * 0.36), Vector3(5.4 - i * 0.6, 0.15, 1.5), 0.02)
	for x in [-3.2, 3.2]:
		k.wall_lamp(Vector3(x, 3.1, 0.30), 1.1, 8.0)
	b.solid(Vector3(0, 9, -13.2), Vector3(30.2, 18, 26.2))
	b.solid(Vector3(-12.5, 9, -3.6), Vector3(9.6, 18, 9.8))
	b.solid(Vector3(12.5, 9, -3.6), Vector3(9.6, 18, 9.8))
	b.solid(Vector3(0, 0.3, 1.2), Vector3(7.4, 0.9, 3.0))
	for s in [-1.0, 1.0]:
		b.solid(Vector3(s * 12.5, 0.3, 1.7), Vector3(5.2, 0.9, 2.2))
	k.door_of("cathedral", 0.0, 3.3, 0.45)
	_home()
	k.railings(Vector3(-26.0, 0, SQ.position.y + 0.1), Vector3(-22.4, 0, SQ.position.y + 0.1), 1.9)
	k.railings(Vector3(12.4, 0, SQ.position.y + 0.1), Vector3(17.0, 0, SQ.position.y + 0.1), 1.9)

## The bell tower that stands by itself, older than all the rest, and a house beside it.
func _bell_tower() -> void:
	k.at(21.5, 0, SQ.position.y)
	var c := Color(0.70, 0.64, 0.56)
	b.use("rubble", c)
	b.blocks_sun = true
	var up := [[1.5, 3.9, 20.0, 24.6], [5.1, 7.5, 20.0, 24.6]]
	b.wall(Vector2(-4.5, 0), Vector2(4.5, 0), 0, 26.0, [[3.7, 5.3, 0.0, 2.6], [4.1, 4.9, 7.0, 9.0], [4.1, 4.9, 13.0, 15.0]] + up, 0.8)
	b.wall(Vector2(4.5, 0), Vector2(4.5, -9.0), 0, 26.0, up, 0.6)
	b.wall(Vector2(-4.5, -9.0), Vector2(-4.5, 0), 0, 26.0, up, 0.6)
	b.wall(Vector2(4.5, -9.0), Vector2(-4.5, -9.0), 0, 26.0, up, 0.6)
	b.blocks_sun = false
	b.use("ashlar", c.lightened(0.08))
	for y in [6.0, 12.0, 18.6, 25.7]:
		b.box(Vector3(0, y, -4.5), Vector3(9.5, 0.36, 9.5), 0.06)
	b.use("slate", Color(0.90, 0.78, 0.72))
	b.lathe(Vector3(0, 26.0, -4.5), [Vector2(7.0, 0), Vector2(0, 6.4)], 4, Basis(Vector3.UP, PI * 0.25))
	b.use("iron", Color(1.1, 0.85, 0.45))
	for s in [-1.0, 1.0]:
		b.lathe(Vector3(s * 1.8, 21.4, -4.5), [Vector2(0.78, 0), Vector2(0.62, 0.20), Vector2(0.44, 0.80), Vector2(0.30, 1.05), Vector2(0, 1.12)], 14)
	b.use("varnish", Color(0.20, 0.12, 0.08))
	b.box(Vector3(0, 1.3, -0.72), Vector3(1.58, 2.58, 0.08), 0.01)
	b.use("iron", IRON)
	for y in [0.6, 1.9]:
		b.box(Vector3(0, y, -0.66), Vector3(1.4, 0.08, 0.02), 0.004)
	k.wall_lamp(Vector3(1.5, 2.7, 0.0), 0.9, 6.0)
	b.solid(Vector3(0, 9, -4.5), Vector3(9.2, 18, 9.2))
	k.door_of("bells", 0.0, 0.8, 0.0)
	k.at(26.0, 0, SQ.position.y)
	k.house({"who": "hl_n3", "w": 8.0, "floors": 3, "layer": "rubble", "tint": Color(0.86, 0.84, 0.80), "cols": 3, "door": 1, "hood": "flat", "roof": "gable", "rise": 0.32, "door_paint": Color("20343a")})
	_home()

# ---------------------------------------------------------------- Yew Lane

func _yew_lane() -> void:
	var z0 := YL.position.y
	var z1 := YL.end.y
	_ground("cobble", YL.position.x, YL.end.x, z0, z1, 0.0, Color(0.90, 0.89, 0.87))
	_ground("flagstone", YL.position.x, YL.end.x, z1 - 1.8, z1, 0.010, Color(0.92, 0.91, 0.88))
	_gutter(YL.position.x, YL.end.x, z0, z1, 1.9)
	# the almshouses: one low row, a bench before every other door
	for i in 6:
		k.at(82.3 - i * 8.05, 0, z1, PI)
		k.house({"who": "hl_a%d" % (i + 1), "w": 8.05, "floors": 2, "gh": 3.2, "fh": 2.9, "layer": "rubble" if i % 3 == 0 else "brick_brown", "tint": [Color(0.92, 0.90, 0.86), Color(0.90, 0.84, 0.80), Color(0.82, 0.78, 0.76)][i % 3],
			"cols": 3, "door": [1, 2, 0][i % 3], "hood": "brick", "roof": "ridge", "rise": 0.16, "door_paint": [Color("2c3a2a"), Color("4a1a1c"), Color("20343a")][i % 3], "lit": 0.55, "pipe": i % 2 == 0, "stone": Color(0.64, 0.62, 0.58)})
	_home()
	b.use("ashlar", Color(0.70, 0.71, 0.72))                   # the way down to the church
	b.blocks_sun = true
	b.wall(Vector2(85.8, z1), Vector2(82.3, z1), 0, 6.0, [[0.4, 3.1, 0.0, 3.7]], 0.5)
	b.blocks_sun = false
	b.box(Vector3(84.05, 6.06, z1 + 0.1), Vector3(3.6, 0.20, 0.6), 0.03)
	for i in 9:
		var t := PI * i / 8.0
		b.box(Vector3(84.0 + cos(t) * 1.28, 2.9 + sin(t) * 0.95, z1 - 0.04), Vector3(0.34, 0.40, 0.24), 0.02, Basis(Vector3(0, 0, 1), t))
	b.solid(Vector3(82.4, 2, z1 + 0.3), Vector3(0.5, 4, 0.6))
	b.solid(Vector3(85.6, 2, z1 + 0.3), Vector3(0.5, 4, 0.6))
	k.at(100.0, 0, z1, PI)
	k.house({"who": "hl_a7", "w": 14.2, "floors": 3, "layer": "brick_red", "tint": Color(0.84, 0.78, 0.76), "cols": 5, "door": 3, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": GREEN})
	_row(YL.end.x, z0, -PI * 0.5)                              # the east end: who cuts the stones
	k.house({"who": "sh_mason", "w": 12.0, "floors": 3, "layer": "ashlar", "tint": Color(0.82, 0.82, 0.80), "cols": 4, "hood": "flat", "roof": "parapet", "shop": {"name": "STONEMASON", "paint": Color("2a2c2e"), "door": 6.0, "goods": "bottles", "open": false}})
	_home()
	var rr := RandomNumberGenerator.new()
	rr.seed = 4411
	for i in 4:                                               # his work, waiting for names
		_grave(97.6, -48.6 + i * 1.5 + (4.0 if i > 1 else 0.0), i % 3, 0.0, rr)
	for x in [42.0, 54.0, 76.0, 94.0]:
		k.gas_lamp(Vector3(x, 0, z0 + 1.4))
	for x in [48.0, 64.0]:
		k.gas_lamp(Vector3(x, 0, z1 - 2.3))
	for x in [50.2, 58.3, 74.4]:
		k.bench(Vector3(x, 0.01, z1 - 1.0), PI)
	for x in [40.0, 60.0, 80.0]:
		_drain(x, z1 - 2.2)
	_cart(90.0, -41.0, PI)
	_trough(Vector3(58.0, 0, z0 + 1.1), 0.0)
	mq.washing(Vector3(34.3, 5.8, -41.0), Vector3(44.0, 5.6, z1 - 0.1))
	_litter(35.0, 99.0, z0 + 1.0, z1 - 1.0, 44)

# ---------------------------------------------------------------- the cemetery

func _cemetery() -> void:
	_home()
	var x0 := CM.position.x
	var x1 := CM.end.x
	var z0 := CM.position.y
	var z1 := CM.end.y
	_ground("grass", x0, x1, z0, z1, 0.0, Color(0.66, 0.70, 0.60), 7.0)
	a.lawns.append(CM.grow(-0.5))
	for q in [[67.0, 71.0, z0 + 8.0, z1], [x0 + 1.0, x1 - 1.0, -76.0, -73.0], [x0 + 1.0, x1 - 1.0, z0 + 6.4, z0 + 9.0]]:
		_ground("gravel", q[0], q[1], q[2], q[3], 0.016, Color(0.70, 0.68, 0.64), 5.0)
	# the wall towards the lane, with the gate; the others are higher
	b.use("rubble", Color(0.72, 0.72, 0.70))
	b.blocks_sun = true
	for q in [[x0, 66.0], [72.0, x1]]:
		b.box(Vector3((q[0] + q[1]) * 0.5, 0.55, z1), Vector3(q[1] - q[0], 1.1, 0.5), 0.03)
		b.solid(Vector3((q[0] + q[1]) * 0.5, 1.2, z1), Vector3(q[1] - q[0], 2.4, 0.5))
	b.wall(Vector2(x0, z1), Vector2(x0, z0), 0, 3.0)
	b.wall(Vector2(x1, z0), Vector2(x1, z1), 0, 3.4)
	b.wall(Vector2(x0, z0), Vector2(x1, z0), 0, 3.4)
	b.blocks_sun = false
	b.solid(Vector3(x0 - 0.3, 2, (z0 + z1) * 0.5), Vector3(0.6, 4, z1 - z0))
	b.solid(Vector3(x1 + 0.3, 2, (z0 + z1) * 0.5), Vector3(0.6, 4, z1 - z0))
	b.solid(Vector3((x0 + x1) * 0.5, 2, z0 - 0.3), Vector3(x1 - x0, 4, 0.6))
	for q in [[x0 + 0.3, 65.8], [72.2, x1 - 0.3]]:
		_spears(Vector3(q[0], 1.1, z1), Vector3(q[1], 1.1, z1), 1.25)
	b.use("ashlar", Color(0.66, 0.67, 0.66))
	for s in [-1.0, 1.0]:                                     # the gate posts, each with an urn
		b.box(Vector3(69.0 + s * 2.6, 1.8, z1), Vector3(0.9, 3.6, 0.9), 0.05)
		b.box(Vector3(69.0 + s * 2.6, 3.7, z1), Vector3(1.15, 0.22, 1.15), 0.04)
		b.lathe(Vector3(69.0 + s * 2.6, 3.8, z1), [Vector2(0.20, 0), Vector2(0.12, 0.12), Vector2(0.34, 0.42), Vector2(0.30, 0.62), Vector2(0.10, 0.74), Vector2(0, 0.86)], 12)
		b.solid(Vector3(69.0 + s * 2.6, 1.8, z1), Vector3(0.9, 3.6, 0.9))
	b.use("iron", Color(0.30, 0.32, 0.33))
	var bow: Array = []
	for i in 13:
		bow.append(Vector3(69.0 + cos(PI * i / 12.0) * 2.2, 3.3 + sin(PI * i / 12.0) * 1.0, z1))
	b.tube(bow, 0.035, 0.035, 6)
	b.use("iron", Color(0.15, 0.16, 0.17))
	b.box(Vector3(69.0, 3.24, z1), Vector3(5.2, 0.06, 0.06), 0.0)      # the letters stand on a rod
	k.sign_text("REST", Vector3(69.0, 3.50, z1 + 0.02), 0.46, Color(0.42, 0.44, 0.44))
	for s in [-1.0, 1.0]:                                     # the two leaves, rusted open
		for i in 10:
			b.tube([Vector3(69.0 + s * 2.1, 0.05, z1 - 0.3 - i * 0.19), Vector3(69.0 + s * 2.1, 2.3 + 0.07 * i, z1 - 0.3 - i * 0.19)], 0.014, 0.014, 5)
		for y in [0.3, 1.9]:
			b.box(Vector3(69.0 + s * 2.1, y, z1 - 1.2), Vector3(0.05, 0.05, 1.9))
	# the graves
	var rr := RandomNumberGenerator.new()
	rr.seed = 90210
	for f in [[46.4, 65.4, -71.0, -54.6], [73.2, 97.8, -71.0, -54.6], [46.4, 65.4, -87.2, -79.2], [73.2, 97.8, -87.2, -79.2]]:
		var old := 0.25 if f[2] > -75.0 else 0.85
		var z: float = f[3]
		while z > f[2]:
			var x: float = f[0]
			while x < f[1]:
				if rr.randf() > 0.16:
					_grave(x + rr.randf_range(-0.2, 0.2), z + rr.randf_range(-0.2, 0.2), rr.randi() % 4, clampf(old + rr.randf_range(-0.25, 0.25), 0.0, 1.0), rr)
				x += 2.75
			z -= 4.1
	for q in [[56.0, -73.0 + 1.6, "anchor"], [84.0, -73.0 + 1.6, "column"], [60.0, -89.6, "hands"]]:
		_picture_stone(q[0], q[1], q[2])
	# the tombs of the families along the north wall; one of them leads down
	for q in [[50.0, 0], [58.0, 1], [80.0, 1]]:
		_tomb(Vector3(q[0], 0, -94.4), q[1], "")
	_tomb(CRYPT, 2, "crypt")
	_chapel(Vector3(69.0, 0, -93.6))
	for q in [[47.0, -63.0, 7.5], [64.0, -58.0, 8.4], [75.5, -66.0, 8.0], [97.0, -60.0, 9.0], [48.0, -82.0, 9.5], [64.4, -84.0, 7.6], [86.0, -83.0, 9.0], [97.6, -90.6, 8.0]]:
		_yew(Vector3(q[0], 0, q[1]), q[2])
	for q in [[65.9, -56.0], [72.1, -71.6], [65.9, -77.6], [72.1, -88.0], [88.0, -76.9], [52.0, -72.2]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]), 0.85)
	for q in [[66.2, -64.0, PI * 0.5], [71.8, -80.0, -PI * 0.5], [56.0, -76.9, 0.0]]:
		k.bench(Vector3(q[0], 0.01, q[1]), q[2])
	for i in 70:
		k.grass(Vector3(rr.randf_range(x0 + 1.0, x1 - 1.0), 0.0, rr.randf_range(z0 + 1.0, z1 - 1.0)), rr.randf_range(0.3, 0.7), 3 if i % 3 else 4, Color(0.66, 0.70, 0.56))
	for i in 50:
		k.fallen(Vector3(rr.randf_range(x0 + 1.0, x1 - 1.0), 0.02, rr.randf_range(z0 + 1.0, z1 - 1.0)), 0.9)
	_digging(Vector3(94.4, 0, -74.6))

## Iron bars on a wall.
func _spears(p: Vector3, q: Vector3, h: float) -> void:
	var ln := p.distance_to(q)
	var d := (q - p) / ln
	b.use("iron", Color(0.34, 0.36, 0.38))
	for y in [0.12, h - 0.16]:
		b.box((p + q) * 0.5 + Vector3(0, y, 0), Vector3(ln, 0.035, 0.035), 0.0, Basis(Vector3.UP, atan2(-d.z, d.x)))
	var n := int(ln / 0.24)
	for i in n + 1:
		b.lathe(p + d * (ln * i / n), [Vector2(0.012, 0), Vector2(0.012, h - 0.04), Vector2(0.026, h), Vector2(0, h + 0.13)], 5)

## A dark tree like a closed umbrella.
func _yew(p: Vector3, h: float) -> void:
	b.use("bark", Color(0.62, 0.50, 0.44))
	b.lathe(p, [Vector2(0.34, 0), Vector2(0.22, 0.5), Vector2(0.17, h * 0.45)], 9)
	for i in 5:
		var t := i / 4.0
		k.leaf_ball(p + Vector3(0, lerpf(1.6, h - 0.5, t), 0), lerpf(1.55, 0.45, t), int(lerpf(34.0, 12.0, t)), 1, Color(0.30, 0.40, 0.30), 0.55)
	b.solid(p + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6))

## A family's tomb: a small house of stone with a pediment. kind 0 plain, 1 with two columns, 2 the one that is not locked.
func _tomb(p: Vector3, kind: int, who: String) -> void:
	k.at(p.x, 0, p.z)
	var c: Color = [Color(0.62, 0.64, 0.62), Color(0.70, 0.70, 0.68), Color(0.50, 0.54, 0.50)][kind]
	b.use("ashlar", c)
	b.blocks_sun = true
	b.wall(Vector2(-2.1, 1.6), Vector2(2.1, 1.6), 0, 3.3, [[1.4, 2.8, 0.16, 2.5]], 0.35)
	b.wall(Vector2(2.1, 1.6), Vector2(2.1, -3.2), 0, 3.3)
	b.wall(Vector2(-2.1, -3.2), Vector2(-2.1, 1.6), 0, 3.3)
	b.poly([Vector3(-2.3, 3.5, 1.66), Vector3(2.3, 3.5, 1.66), Vector3(0, 4.6, 1.66)])
	b.box(Vector3(0, 3.4, -0.8), Vector3(4.7, 0.26, 5.0), 0.04)
	b.use("slate", Color(0.86, 0.90, 0.88))
	b.quad(Vector3(2.4, 3.5, 1.7), Vector3(2.4, 3.5, -3.3), Vector3(0, 4.65, -3.3), Vector3(0, 4.65, 1.7))
	b.quad(Vector3(-2.4, 3.5, -3.3), Vector3(-2.4, 3.5, 1.7), Vector3(0, 4.65, 1.7), Vector3(0, 4.65, -3.3))
	b.blocks_sun = false
	b.use("flagstone", Color(0.8, 0.8, 0.78))
	b.box(Vector3(0, 0.08, 1.9), Vector3(2.6, 0.16, 0.8), 0.02)
	if kind != 0:
		b.use("ashlar", c.lightened(0.08))
		for s in [-1.0, 1.0]:
			b.lathe(Vector3(s * 1.45, 0.0, 1.95), [Vector2(0.26, 0), Vector2(0.26, 0.14), Vector2(0.18, 0.22), Vector2(0.155, 2.9), Vector2(0.25, 3.06), Vector2(0.25, 3.28), Vector2(0, 3.29)], 14)
	b.use("iron", Color(0.20, 0.25, 0.23))
	b.box(Vector3(0.0 if kind != 2 else 0.12, 1.33, 1.25 if kind != 2 else 1.20), Vector3(1.38, 2.34, 0.07), 0.012, Basis(Vector3.UP, 0.0 if kind != 2 else 0.18))
	for i in 3:
		b.box(Vector3(0, 0.7 + i * 0.62, 1.30), Vector3(1.1, 0.05, 0.03), 0.0)
	b.solid(Vector3(0, 2, -0.8), Vector3(4.3, 4, 4.9))
	if who != "":
		k.door_of(who, 0.0, 2.75, 0.16)
		k.ivy(-2.0, -0.8, 0.2, 3.2, 1.64, 1.2)
		k.lantern(Vector3(1.0, 0.16, 2.1), 0.06, 0.08, 0.18)
		k.lamp(Vector3(1.0, 0.4, 2.3), 0.55, 4.0, Color("ffa54e"), "candle")
	_home()

## The little chapel where they are carried through: open to the front, a stone table in it.
func _chapel(p: Vector3) -> void:
	k.at(p.x, 0, p.z)
	var c := Color(0.66, 0.67, 0.64)
	b.use("rubble", c)
	b.blocks_sun = true
	b.wall(Vector2(-3.4, 2.0), Vector2(3.4, 2.0), 0, 5.2, [[2.1, 4.7, 0.0, 3.4]], 0.5)
	b.wall(Vector2(3.4, 2.0), Vector2(3.4, -4.0), 0, 5.2)
	b.wall(Vector2(-3.4, -4.0), Vector2(-3.4, 2.0), 0, 5.2)
	b.poly([Vector3(-3.5, 5.2, 2.0), Vector3(3.5, 5.2, 2.0), Vector3(0, 8.0, 2.0)])
	b.use("slate")
	b.quad(Vector3(3.8, 5.0, 2.3), Vector3(3.8, 5.0, -4.2), Vector3(0, 8.1, -4.2), Vector3(0, 8.1, 2.3))
	b.quad(Vector3(-3.8, 5.0, -4.2), Vector3(-3.8, 5.0, 2.3), Vector3(0, 8.1, 2.3), Vector3(0, 8.1, -4.2))
	b.blocks_sun = false
	_pointed(0.0, 0.0, 1.3, 1.9, 2.02, 2, c)
	b.use("limewash", Color(0.60, 0.58, 0.54))
	b.box(Vector3(0, 1.7, -0.4), Vector3(6.4, 3.4, 0.1), 0.0)
	b.use("ashlar", c.lightened(0.05))
	b.box(Vector3(0, 0.45, 0.6), Vector3(1.9, 0.9, 0.8), 0.04)
	k.candles(Vector3(0, 0.90, 0.6), 0.8)
	b.solid(Vector3(0, 2, -1.4), Vector3(6.8, 4, 5.2))
	for s in [-1.0, 1.0]:
		b.solid(Vector3(s * 2.4, 2, 1.7), Vector3(2.1, 4, 0.7))
	_home()

## A grave that is being dug: earth, a spade, planks.
func _digging(p: Vector3) -> void:
	_home()
	b.use("dirt", Color(0.46, 0.38, 0.32))
	b.lathe(p + Vector3(-1.5, 0, 0), [Vector2(0.95, 0), Vector2(0.60, 0.34), Vector2(0.18, 0.56), Vector2(0, 0.58)], 11)
	b.use("dirt", Color(0.10, 0.09, 0.08))
	b.quad(p + Vector3(-0.45, 0.022, 1.0), p + Vector3(0.45, 0.022, 1.0), p + Vector3(0.45, 0.022, -1.0), p + Vector3(-0.45, 0.022, -1.0))
	b.use("deck", Color(0.44, 0.38, 0.30))
	for s in [-1.0, 1.0]:
		b.box(p + Vector3(s * 0.55, 0.05, 0), Vector3(0.18, 0.06, 2.3), 0.0)
	b.tube([p + Vector3(-1.5, 0.45, 0.2), p + Vector3(-1.25, 1.45, 0.35)], 0.018, 0.018, 6)
	b.solid(p + Vector3(-0.5, 0.4, 0), Vector3(3.0, 0.9, 2.2))

# ---------------------------------------------------------------- the cloister

func _cloister() -> void:
	_home()
	# the passage under the houses
	_ground("cobble", -54.0, -43.9, -48.0, -44.0, 0.0, Color(0.86, 0.86, 0.86), 5.0)
	const H := 4.45
	b.use("ashlar", Color(0.74, 0.74, 0.72))
	b.blocks_sun = true
	b.wall(Vector2(-44.8, -44.0), Vector2(-54.0, -44.0), 0, H)
	b.wall(Vector2(-54.0, -48.0), Vector2(-44.8, -48.0), 0, H)
	b.use("brick_red", Color(0.62, 0.54, 0.50))
	b.quad(Vector3(-54.0, H, -48.0), Vector3(-44.0, H, -48.0), Vector3(-44.0, H, -44.0), Vector3(-54.0, H, -44.0))
	b.blocks_sun = false
	for i in 5:
		Tunnels._rib(b, Vector3(-46.0 - i * 1.8, 0, -46.0), PI * 0.5, true)
	k.lantern(Vector3(-49.6, 3.45, -46.0), 0.12, 0.17, 0.34)
	k.lamp(Vector3(-49.6, 3.55, -46.0), 1.0, 7.0, Color("ffab58"), "oil")
	b.solid(Vector3(-49.0, 2, -43.7), Vector3(10.0, 4, 0.6))
	b.solid(Vector3(-49.0, 2, -48.3), Vector3(10.0, 4, 0.6))
	# the walk: four metres wide, a wall behind, arches before the garden
	const WALK_W := 4.0
	var r := CL
	var g := r.grow(-WALK_W)
	_ground("flagstone", r.position.x, r.end.x, r.position.y, r.end.y, 0.0, Color(0.90, 0.90, 0.87), 5.0)
	_ground("grass", g.position.x, g.end.x, g.position.y, g.end.y, 0.020, Color(0.74, 0.80, 0.68), 6.0)
	a.lawns.append(g.grow(-0.3))
	b.use("ashlar", Color(0.72, 0.72, 0.70))
	b.blocks_sun = true
	b.wall(Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), 0, 6.4)
	b.wall(Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y), 0, 6.4)
	b.wall(Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y), 0, 6.4)
	b.wall(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), 0, 6.4, [[14.0, 18.0, 0.0, 4.0]], 0.0)
	b.blocks_sun = false
	b.solid(Vector3(r.get_center().x, 3, r.position.y - 0.3), Vector3(r.size.x + 1.0, 6, 0.6))
	b.solid(Vector3(r.get_center().x, 3, r.end.y + 0.3), Vector3(r.size.x + 1.0, 6, 0.6))
	b.solid(Vector3(r.position.x - 0.3, 3, r.get_center().y), Vector3(0.6, 6, r.size.y))
	b.solid(Vector3(r.end.x + 0.3, 3, r.position.y + 7.0), Vector3(0.6, 6, 14.0))
	b.solid(Vector3(r.end.x + 0.3, 3, r.end.y - 6.0), Vector3(0.6, 6, 12.0))
	for side in 4:
		var ln: float = g.size.x if side % 2 == 0 else g.size.y
		var o: Vector3 = [Vector3(g.position.x, 0, g.position.y), Vector3(g.position.x, 0, g.end.y), Vector3(g.end.x, 0, g.end.y), Vector3(g.end.x, 0, g.position.y)][side]
		b.xf = Transform3D(Basis(Vector3.UP, [0.0, PI * 0.5, PI, -PI * 0.5][side]), o)
		_arcade(ln, WALK_W)
	_home()
	# the garden: beds in a cross, a well in the middle
	var c := g.get_center()
	for q in [[g.position.x, g.end.x, c.y - 1.1, c.y + 1.1], [c.x - 1.1, c.x + 1.1, g.position.y, g.end.y]]:
		_ground("gravel", q[0], q[1], q[2], q[3], 0.034, Color(0.76, 0.72, 0.66), 4.0)
	b.use("rubble", Color(0.76, 0.76, 0.73))
	b.lathe(Vector3(c.x, 0, c.y), [Vector2(1.15, 0), Vector2(1.10, 0.85), Vector2(1.2, 0.90), Vector2(1.2, 1.02), Vector2(0.85, 1.02), Vector2(0.85, 0.2), Vector2(0, 0.2)], 18)
	b.use("iron", Color(0.34, 0.36, 0.37))
	for s in [-1.0, 1.0]:
		b.tube([Vector3(c.x + s * 1.0, 1.0, c.y), Vector3(c.x + s * 0.95, 2.1, c.y), Vector3(c.x, 2.8, c.y)], 0.035, 0.030, 6)
	b.lathe(Vector3(c.x, 2.30, c.y - 0.06), [Vector2(0.17, 0), Vector2(0.17, 0.10)], 12, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.prop("Bucket_Metal", Vector3(c.x + 1.5, 0.03, c.y + 0.6), 0.4, 0.8)
	b.solid(Vector3(c.x, 0.6, c.y), Vector3(2.2, 1.3, 2.2))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for i in 3:
				var p := Vector3(c.x + sx * 6.6, 0, c.y + sz * (3.0 + i * 2.5))
				b.use("dirt", Color(0.40, 0.33, 0.28))
				b.box(p + Vector3(0, 0.10, 0), Vector3(7.0, 0.20, 1.2), 0.03)
				b.use("deck", Color(0.38, 0.33, 0.27))
				for s in [-1.0, 1.0]:
					b.box(p + Vector3(0, 0.12, s * 0.62), Vector3(7.1, 0.24, 0.05), 0.0)
				for j in 9:
					var at := p + Vector3(-3.0 + j * 0.75, 0.30, 0)
					k.leaf_ball(at, 0.26, 6, 1, [Color(0.60, 0.80, 0.56), Color(0.74, 0.82, 0.66), Color(0.52, 0.66, 0.46)][(i + j) % 3], 0.22)
					if (j + i) % 2:
						mq.blooms(at + Vector3(0, 0.14, 0), 0.20, 4, [Color("b89ad0"), Color("e6d9c8"), Color("e0b23a")][i], 0.030)
				b.solid(p + Vector3(0, 0.3, 0), Vector3(7.1, 0.7, 1.3))
	for q in [[g.position.x + 1.2, g.position.y + 1.2], [g.end.x - 1.2, g.end.y - 1.2]]:
		k.tree(Vector3(q[0], 0.02, q[1]), 6.4, 0.9, Color(0.96, 0.94, 0.76))
	for q in [Vector3(r.position.x + 2.0, 0.01, c.y), Vector3(c.x, 0.01, r.end.y - 0.7), Vector3(c.x, 0.01, r.position.y + 0.7)]:
		k.bench(q, PI * 0.5 if q.z == c.y else (PI if q.z > c.y else 0.0))

## A row of round arches on twin columns, `ln` long, with the lean-to roof over the walk behind it. Its front looks to +z (the garden).
func _arcade(ln: float, deep: float) -> void:
	var n := roundi(ln / 2.6)
	var w := ln / n
	var c := Color(0.76, 0.76, 0.73)
	var gate := n / 2                                        # one arch in the middle is open to the garden
	var holes: Array = []
	for i in n:
		holes.append([i * w + 0.24, (i + 1) * w - 0.24, 0.0, 2.9])
	b.use("ashlar", c)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(ln, 0), 2.3, 4.2, holes.map(func(q): return [q[0], q[1], 0.0, 0.6]), 0.35)
	b.use("slate", Color(0.90, 0.92, 0.92))
	b.quad(Vector3(-deep * 0.0, 4.15, 0.35), Vector3(ln, 4.15, 0.35), Vector3(ln + deep, 5.6, -deep), Vector3(-deep, 5.6, -deep))
	b.use("deck", Color(0.36, 0.29, 0.23))
	b.quad(Vector3(-deep, 4.1, -deep), Vector3(ln + deep, 4.1, -deep), Vector3(ln, 4.1, 0.0), Vector3(0, 4.1, 0.0))
	b.blocks_sun = false
	for i in n + 1:
		b.use("ashlar", c.lightened(0.05))
		for z in [-0.05, -0.33]:
			b.lathe(Vector3(i * w, 0.50, z), [Vector2(0.12, 0), Vector2(0.12, 0.06), Vector2(0.075, 0.12), Vector2(0.070, 1.50), Vector2(0.13, 1.68), Vector2(0.13, 1.80)], 9)
		b.box(Vector3(i * w, 2.34, -0.19), Vector3(0.48, 0.12, 0.52), 0.02)
	for i in n:
		if i == gate:
			continue
		b.use("ashlar", c.darkened(0.06))
		b.box(Vector3((i + 0.5) * w, 0.25, -0.19), Vector3(w, 0.5, 0.44), 0.02)
		b.solid(Vector3((i + 0.5) * w, 0.9, -0.19), Vector3(w, 1.8, 0.44), 0.0, true)
	for i in n:                                               # the stones of the round arches
		for j in 7:
			var t := PI * j / 6.0
			b.box(Vector3((i + 0.5) * w + cos(t) * (w * 0.5 - 0.20), 2.44 + sin(t) * 0.50, 0.02), Vector3(0.22, 0.26, 0.12), 0.02, Basis(Vector3(0, 0, 1), t))
	for i in range(1, n, 3):
		k.lantern(Vector3((i + 0.5) * w, 3.0, -deep * 0.5), 0.10, 0.14, 0.28)
		b.use("iron", IRON)
		b.tube([Vector3((i + 0.5) * w, 3.45, -deep * 0.5), Vector3((i + 0.5) * w, 4.1, -deep * 0.5)], 0.010, 0.010, 4)
		k.lamp(Vector3((i + 0.5) * w, 3.1, -deep * 0.5), 0.75, 6.0, Color("ffab58"), "oil")

# ---------------------------------------------------------------- what stands behind, doors, spots

func _roofs_behind() -> void:
	_home()
	_far_row(-96.0, -46.0, -66.0, 0.0, 9.0, 0.3)
	_far_row(-86.0, -46.0, -30.0, PI, 10.0, 0.3)
	_far_row(46.0, 102.0, -102.0, 0.0, 10.0, 0.25)
	_far_row(16.0, 42.0, -88.0, 0.0, 11.0, 0.3)
	b.xf = Transform3D.IDENTITY

func _hill_places() -> void:
	a.spawn("from_market", -24.0, -25.6, PI)
	a.spawn("from_church_square", 84.0, -39.6, PI)
	a.spawn("square", MID, -33.0, PI)
	a.spawn("cemetery", 69.0, -52.0, PI)
	a.spawn("cloister", -56.0, -46.0, -PI * 0.5)
	for q in [["cathedral_door", "cathedral", "look", 1.9], ["archive_door", "archive", "look", 1.4], ["bells_door", "bells", "look", 1.4]]:
		var d: Array = k.doors[q[1]]
		a.use(q[0], d[0].x, d[0].z, q[2], q[3], 1.45, d[2])
	for q in [["crypt", "crypt"], ["shut_house", "hl_empty"]]:       # (turned2_shelters.gd)
		var d: Array = k.doors[q[1]]
		a.spawn("from_" + q[0], d[0].x, d[0].z, d[1] + PI)
	for q in [["bench_hl1", -22.5, -48.0, 0.0], ["bench_hl2", 12.5, -48.0, 0.0], ["bench_hl3", 58.3, -39.0, PI], ["bench_cm", 66.2, -64.0, PI * 0.5]]:
		for s in [["", -0.40], ["b", 0.40]]:                       # (room for two)
			a.spot(q[0] + s[0], q[1] + cos(q[3]) * s[1], q[2] - sin(q[3]) * s[1], q[3])

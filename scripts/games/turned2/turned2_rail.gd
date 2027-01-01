extends "res://scripts/games/turned2/turned2_works.gd"

## Turned (3D): the railway quarter in the south-west, across the canal from the market, a place of its own ("rail") in the same
## coordinates as the other quarters (docs/turned/WORLD_MAP_AND_QUESTS.md, D6). Two covered ways lead there (turned2_tunnels.gd).
##   the station yard (group "sy")  cabs, the hotel, the station with its clock
##   the platforms    (group "pz")  under the iron roof and out on the sidings; behind them Cinder Row, where many doors are
##   the gasworks     (group "gw")  the holders, the retort house with its fires, heaps of coal
## No train runs: the line to Marrowgate is closed. x runs east, z south, metres. turned2_works.gd lends its pieces.

const SY := Rect2(-84.0, 74.0, 64.0, 28.0)
const PZ := Rect2(-84.0, 112.0, 64.0, 26.0)
const CR := Rect2(-84.0, 138.0, 64.0, 12.0)
const GW := Rect2(-121.0, 76.0, 32.0, 74.0)
const HALL := -52.0              # the middle of the station's archway
const SLEEPER := Vector3(-71.0, 0.0, 134.0)     # the old sleeping car on its siding
const TRACKS := [120.0, 124.0, 130.0, 134.0]
const SOOT := Color(0.70, 0.65, 0.62)

func in_view(group: String, c: Vector3) -> bool:
	match group:
		"gw":                                                 # its two gates are five metres deep
			return c.x < -83.0 or absf(c.z - 88.0) < 2.8 + (c.x + 84.0) * 0.85 and c.z < 103.0 or absf(c.z - 144.0) < 2.8 + (c.x + 84.0) * 0.85 and c.z > 111.0
		"pz":
			return c.z > 101.0 and c.x > -90.0 or absf(c.x - HALL) < 3.4 + maxf(0.0, 102.0 - c.z) * 0.62 and c.x > -84.0 or absf(c.x + 80.0) < 4.2 + maxf(0.0, 102.0 - c.z) * 0.82 and c.x > -84.0 or c.x <= -84.0 and absf(c.z - 144.0) < 2.8 + (-89.0 - c.x) * 0.85
		"sy":
			return c.z < 113.0 and c.x > -90.0 or absf(c.x - HALL) < 3.4 + maxf(0.0, c.z - 112.0) * 0.62 and c.x > -84.0 or absf(c.x + 80.0) < 4.2 + maxf(0.0, c.z - 112.0) * 0.82 and c.x > -84.0 or c.x <= -84.0 and absf(c.z - 88.0) < 2.8 + (-89.0 - c.x) * 0.85
	return true

func height(_x: float, _z: float) -> float:
	return -99.0

func _rail() -> void:
	mq = Market.new(self)
	_ground("dirt", -190.0, 40.0, 40.0, 210.0, -0.09, Color(0.52, 0.50, 0.48), 60.0)
	b.group = "sy"
	Tunnels.draw(b, k, Tunnels.ARCHES, false)
	Tunnels.draw(b, k, Tunnels.COAL, false)
	_station_yard()
	b.group = ""
	_station()
	b.group = "pz"
	_platforms()
	_cinder_row()
	b.group = "gw"
	_gasworks()
	b.group = ""
	_holders()
	_rail_roofs()
	_rail_places()
	_home()
	a.bounds = AABB(Vector3(-121.5, -1, 62.0), Vector3(109.0, 14, 88.6))
	a.look = {"fog": 0.0100, "mist": 0.026, "cover": 0.60, "wet": 0.80, "rain": 0.0, "leaves": 0.15, "wind": 0.9, "fog_low": 0.0, "sun": 0.95, "exposure": 1.0, "night_exposure": 1.48}

# ---------------------------------------------------------------- the station yard

func _station_yard() -> void:
	var x0 := SY.position.x
	var x1 := SY.end.x
	var z0 := SY.position.y
	var z1 := SY.end.y
	_ground("cobble", x0, x1, z0, z1, 0.0, Color(0.88, 0.86, 0.84))
	for q in [[x0, x1, z0, z0 + 2.0], [x0 + 8.0, x1, z1 - 3.0, z1]]:
		_ground("flagstone", q[0], q[1], q[2], q[3], 0.010, Color(0.90, 0.88, 0.85))
	_gutter(x0, x1, z0, z1 - 1.0, 2.1)
	# north: two houses, the way to the market, the hotel, two more
	for i in 2:
		k.at(x0 + i * 8.0, 0, z0)
		k.house([{"who": "rl_n1", "w": 8.0, "floors": 4, "layer": "brick_brown", "tint": Color(0.82, 0.77, 0.74), "cols": 3, "door": 0, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": Color("20343a")},
			{"who": "rl_n2", "w": 8.0, "floors": 3, "layer": "brick_red", "tint": Color(0.80, 0.72, 0.70), "cols": 3, "door": 2, "hood": "brick", "roof": "gable", "rise": 0.32, "door_paint": Color("4a1a1c")}][i])
	_home()
	_arch(Transform3D(Basis.IDENTITY, Vector3(-68.0, 0, z0)), "", true)
	k.at(-56.0, 0, z0)
	k.house({"who": "rl_hotel", "w": 16.0, "floors": 5, "gh": 4.1, "depth": 5.4, "layer": "plaster", "tint": Color(0.74, 0.69, 0.58), "cols": 6, "door": 3, "hood": "pediment", "roof": "mansard", "rise": 0.32, "door_paint": GREEN, "lit": 0.7})
	b.use("paintwood", Color(0.20, 0.07, 0.07))
	b.box(Vector3(8.0, 4.34, 0.14), Vector3(8.6, 0.66, 0.08), 0.015)
	k.sign_text("RAILWAY HOTEL", Vector3(8.0, 4.34, 0.19), 0.44, Color(0.88, 0.76, 0.48))
	mq._balcony(1.0, 6.4, 4.3)
	k.at(-40.0, 0, z0)
	k.house({"who": "sh_trunks", "w": 10.0, "floors": 3, "layer": "brick_brown", "cols": 4, "hood": "hood", "roof": "mansard", "shop": {"name": "TRUNKS & BAGS", "paint": Color("2a1c14"), "awning": [Color("6a3a24"), Color("dccfb0")], "door": 2.6, "goods": "cloth", "open": false}})
	k.at(-30.0, 0, z0)
	k.house({"who": "rl_n4", "w": 10.0, "floors": 4, "layer": "brick_red", "cols": 4, "door": 1, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": BLACK, "shut": Color("2a3a34")})
	_home()
	# east: the way along the warehouses, the gas office, a house
	_arch(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x1, 0, 70.0)), "", true)
	_row(x1, 82.0, -PI * 0.5)
	k.house({"who": "sh_gasoffice", "w": 10.0, "floors": 3, "layer": "ashlar", "tint": Color(0.78, 0.77, 0.74), "cols": 4, "hood": "flat", "roof": "parapet", "shop": {"name": "GAS COMPANY", "paint": Color("1f2c30"), "door": 5.0, "goods": "bottles", "open": false}})
	_row(x1, 92.0, -PI * 0.5)
	k.house({"who": "rl_e1", "w": 10.0, "floors": 4, "layer": "brick_brown", "tint": Color(0.88, 0.82, 0.78), "cols": 3, "door": 1, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": WINE})
	# west, from the south: a tenement, the gate of the gasworks, another
	_row(x0, z1, PI * 0.5)
	k.house({"who": "rl_w1", "w": 8.0, "floors": 4, "depth": 5.0, "layer": "brick_brown", "tint": Color(0.76, 0.71, 0.69), "cols": 3, "door": 1, "hood": "brick", "roof": "parapet", "rise": 0.16, "door_paint": Color("2c3a2a")})
	_home()
	_arch(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, 0, 94.0)), "", false)
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, 0, 94.0))
	b.use("iron", Color(0.16, 0.18, 0.19))
	b.box(Vector3(6.0, 5.25, 0.14), Vector3(5.6, 0.62, 0.06), 0.012)
	k.sign_text("GASWORKS", Vector3(6.0, 5.25, 0.18), 0.46, Color(0.78, 0.74, 0.62))
	_row(x0, 82.0, PI * 0.5)
	k.house({"who": "rl_w2", "w": 8.0, "floors": 4, "depth": 5.0, "layer": "brick_red", "tint": Color(0.74, 0.66, 0.64), "cols": 3, "door": 0, "hood": "brick", "roof": "parapet", "rise": 0.16, "door_paint": Color("20343a")})
	_home()
	# what waits about before a station
	for q in [[-72.0, 84.0], [-60.0, 84.0], [-44.0, 84.0], [-30.0, 84.0], [-72.0, 96.0], [-58.0, 97.4], [-46.0, 97.4], [-30.0, 96.0]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]))
	_carriage(-66.0, 92.0, PI * 0.5)
	_carriage(-38.0, 92.6, PI * 0.5, "horse2")
	_trough(Vector3(-28.0, 0, 88.0), PI * 0.5)
	_column(mq, Vector3(-52.0, 0, 86.0))
	_letter_box(Vector3(-43.4, 0.01, 75.0), 0.0)
	_cart(-27.0, 80.0, 0.4)
	_stall(-58.2, 78.4, 0.0, Color("2c4a6a"), CREAM_, ["FarmCrate_Apple", "FarmCrate_Empty", "FarmCrate_Carrot"])
	for q in [[-47.6, 99.9, 0.3], [-46.7, 100.3, 1.1], [-57.0, 100.1, 0.7]]:      # somebody's luggage
		b.prop("Crate_Wooden", Vector3(q[0], 0.01, q[1]), q[2], 0.72)
		b.solid(Vector3(q[0], 0.4, q[1]), Vector3(0.6, 0.8, 0.6))
	for q in [[-62.0, 99.6], [-42.0, 99.6]]:
		k.bench(Vector3(q[0], 0.01, q[1]), PI)
	for x in [-76.0, -50.0, -34.0]:
		_drain(x, z0 + 2.3)
	mq.bill(Vector3(-83.95, 1.70, 92.9), PI * 0.5, ["HANDS WANTED", "RETORT HOUSE"], Color("d9cba4"), 0.80)
	_litter(x0 + 1.0, x1 - 1.0, z0 + 2.0, z1 - 1.0, 70)

## The station: 48 m, round arches, a clock over the way through, a roof of iron and glass before the doors.
func _station() -> void:
	const W := 48.0
	const D := 10.0
	k.at(-28.0, 0, SY.end.y, PI)
	var red := Color(0.82, 0.70, 0.64)
	var holes: Array = [[21.0, 27.0, 0.0, 4.6]]
	var low: Array = []
	for i in 12:
		var x := 2.0 + i * 4.0
		if absf(x - 24.0) < 4.0:
			continue
		low.append([x - 0.95, x + 0.95, 0.9, 3.9])
		holes.append([x - 0.95, x + 0.95, 6.2, 8.8])
	holes.append_array([[21.6, 23.4, 6.4, 9.2], [24.6, 26.4, 6.4, 9.2]])
	for side in 2:                                            # towards the yard, and towards the platforms
		var keep: Transform3D = b.xf
		if side == 1:
			b.xf = keep * Transform3D(Basis(Vector3.UP, PI), Vector3(W, 0, -D))
		b.use("brick_red", red)
		b.blocks_sun = true
		b.wall(Vector2(0, 0), Vector2(W, 0), 0, 10.4, holes + low, 0.35, 0.6)
		b.blocks_sun = false
		for q in low + holes.slice(1):
			_iron_window(q, -0.28, 3, 4, 0.75)
			_brick_arch(q, Color(0.86, 0.80, 0.72))
		b.use("ashlar", Color(0.72, 0.71, 0.68))
		for y in [0.45, 5.2, 10.1]:
			for s in ([[0.0, W]] if y > 5.0 else [[0.0, 21.0], [27.0, W]]):
				b.sweep(Vector3(s[0], y, 0), Vector3(s[1], y, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.10, 0.03), Vector2(0.20, 0.16), Vector2(0.20, 0.28), Vector2(0, 0.36)])
		for x in [0.3, 20.4, 27.6, W - 0.3]:
			b.box(Vector3(x, 5.1, 0.08), Vector3(0.6, 10.2, 0.24), 0.03)
		b.xf = keep
	b.use("brick_red", red.darkened(0.1))
	b.blocks_sun = true
	b.wall(Vector2(W, 0), Vector2(W, -D), 0, 10.4)
	b.wall(Vector2(0, -D), Vector2(0, 0), 0, 10.4)
	b.wall(Vector2(21.0, 0), Vector2(21.0, -D), 0, 4.8)      # the way through
	b.wall(Vector2(27.0, -D), Vector2(27.0, 0), 0, 4.8)
	b.use("deck", Color(0.44, 0.36, 0.28))
	b.quad(Vector3(21.0, 4.8, -D), Vector3(27.0, 4.8, -D), Vector3(27.0, 4.8, 0), Vector3(21.0, 4.8, 0))
	k._roof("mansard", W, D, 10.35, "brick_red", red, Color(0.72, 0.71, 0.68), CREAM_)
	b.blocks_sun = false
	# the tower over the archway
	b.use("brick_red", red)
	b.blocks_sun = true
	for q in [[Vector2(21.0, 0.5), Vector2(27.0, 0.5)], [Vector2(27.0, 0.5), Vector2(27.0, -5.5)], [Vector2(27.0, -5.5), Vector2(21.0, -5.5)], [Vector2(21.0, -5.5), Vector2(21.0, 0.5)]]:
		b.wall(q[0], q[1], 9.9, 21.0)
	b.blocks_sun = false
	b.use("slate", Color(0.84, 0.88, 0.90))
	b.lathe(Vector3(24.0, 21.0, -2.5), [Vector2(4.9, 0), Vector2(3.0, 1.8), Vector2(1.6, 3.0), Vector2(0, 8.0)], 4, Basis(Vector3.UP, PI * 0.25))
	for s in [0.0, PI]:
		var turn := Basis(Vector3.UP, s)
		var o := Vector3(24.0, 17.2, -2.5) + turn * Vector3(0, 0, 3.02)
		b.use("porcelain", Color(0.90, 0.86, 0.74))
		b.lathe(o, [Vector2(1.75, 0), Vector2(1.75, 0.05), Vector2(0, 0.06)], 28, turn * Basis(Vector3(1, 0, 0), PI * 0.5))
		b.use("iron", Color(0.14, 0.14, 0.15))
		for i in 12:
			var t := TAU * i / 12.0
			b.box(o + turn * Vector3(sin(t) * 1.45, cos(t) * 1.45, 0.09), Vector3(0.10, 0.34, 0.02), 0.0, turn * Basis(Vector3(0, 0, 1), -t))
		b.box(o + turn * Vector3(0.24, 0.28, 0.11), Vector3(0.14, 0.9, 0.02), 0.0, turn * Basis(Vector3(0, 0, 1), -0.70))      # it stopped at the last train
		b.box(o + turn * Vector3(-0.36, 0.42, 0.13), Vector3(0.09, 1.3, 0.02), 0.0, turn * Basis(Vector3(0, 0, 1), 0.72))
	# the sign and the glass roof before it
	b.use("paintwood", Color(0.07, 0.13, 0.12))
	b.box(Vector3(24.0, 5.72, 0.24), Vector3(9.4, 0.86, 0.10), 0.015)
	k.sign_text("RAILWAY STATION", Vector3(24.0, 5.72, 0.31), 0.60, Color(0.90, 0.80, 0.54))
	b.use("iron", Color(0.20, 0.27, 0.26))
	for i in 9:
		var x := 8.0 + i * 4.0
		if absf(x - 24.0) < 1.0:
			continue
		b.lathe(Vector3(x, 0, 2.7), [Vector2(0.17, 0), Vector2(0.17, 0.25), Vector2(0.075, 0.45), Vector2(0.065, 3.3), Vector2(0.14, 3.5), Vector2(0.14, 3.6)], 9)
		b.solid(Vector3(x, 1.5, 2.7), Vector3(0.26, 3.0, 0.26))
		b.tube([Vector3(x, 3.0, 2.7), Vector3(x, 3.6, 2.0), Vector3(x, 4.2, 0.1)], 0.045, 0.045, 5)
	b.box(Vector3(24.0, 3.72, 3.0), Vector3(33.0, 0.26, 0.10), 0.02)
	b.blocks_sun = true
	b.use("slate", Color(0.80, 0.86, 0.86))
	b.quad(Vector3(7.5, 3.8, 3.1), Vector3(40.5, 3.8, 3.1), Vector3(40.5, 4.5, 0.0), Vector3(7.5, 4.5, 0.0))
	b.use("deck", Color(0.52, 0.48, 0.42))
	b.quad(Vector3(7.5, 4.44, 0.0), Vector3(40.5, 4.44, 0.0), Vector3(40.5, 3.74, 3.1), Vector3(7.5, 3.74, 3.1))
	b.blocks_sun = false
	for q in [Vector3(24.0, 3.5, -2.6), Vector3(24.0, 3.5, -7.6), Vector3(13.0, 3.1, 1.6), Vector3(35.0, 3.1, 1.6)]:
		k.lantern(q, 0.13, 0.19, 0.36)
		k.lamp(q + Vector3(0, 0.1, 0), 1.1, 8.0)
	# the ticket window and the board, in the way through
	b.use("varnish", Color(0.26, 0.16, 0.10))
	b.box(Vector3(21.08, 1.9, -5.0), Vector3(0.16, 2.4, 2.6), 0.02)
	k.glass(Vector3(21.19, 1.3, -4.2), Vector3(21.19, 2.5, -5.8), 1.0, 0.0, 0.0)
	b.use("paintwood", Color(0.06, 0.07, 0.07))
	b.box(Vector3(26.95, 2.5, -5.0), Vector3(0.08, 1.5, 3.6), 0.01)
	k.sign_text("MARROWGATE LINE", Vector3(26.89, 2.85, -5.0), 0.28, Color(0.88, 0.84, 0.72), -PI * 0.5)
	k.sign_text("NO TRAINS", Vector3(26.89, 2.35, -5.0), 0.34, Color(0.82, 0.34, 0.26), -PI * 0.5)
	b.solid(Vector3(10.5, 5, -D * 0.5), Vector3(21.0, 10, D))
	b.solid(Vector3(37.5, 5, -D * 0.5), Vector3(21.0, 10, D))
	k.door_of("station", 20.0, 0.9, 0.0)
	_home()
	_ground("flagstone", HALL - 3.0, HALL + 3.0, SY.end.y, PZ.position.y, 0.006, Color(0.86, 0.84, 0.80), 5.0)
	k.at(-20.0, 0, SY.end.y, PI)                              # beside it a narrow house
	k.house({"who": "rl_s1", "w": 8.0, "floors": 4, "layer": "plaster", "tint": Color(0.66, 0.63, 0.56), "cols": 2, "door": 1, "hood": "flat", "roof": "mansard", "rise": 0.32, "door_paint": GREEN, "depth": 9.9})
	_home()
	# and on the other side the road for the goods
	_ground("cobble", -84.0, -76.0, SY.end.y, PZ.position.y, 0.0, Color(0.80, 0.78, 0.76))
	for x in [-83.6, -76.4]:
		b.use("ashlar", Color(0.62, 0.61, 0.58))
		b.box(Vector3(x, 1.7, SY.end.y + 0.4), Vector3(0.8, 3.4, 0.8), 0.04)
		b.lathe(Vector3(x, 3.4, SY.end.y + 0.4), [Vector2(0.5, 0), Vector2(0.5, 0.1), Vector2(0.24, 0.2), Vector2(0.30, 0.5), Vector2(0, 0.76)], 10)
		b.solid(Vector3(x, 1.7, SY.end.y + 0.4), Vector3(0.8, 3.4, 0.8))
	b.use("brick_brown", SOOT)
	b.blocks_sun = true
	b.wall(Vector2(-84.0, PZ.position.y), Vector2(-84.0, SY.end.y), 0, 4.0)
	b.blocks_sun = false
	b.solid(Vector3(-84.3, 2, 107.0), Vector3(0.6, 4, 10.4))

# ---------------------------------------------------------------- the platforms

func _platforms() -> void:
	_home()
	var x0 := PZ.position.x
	var x1 := PZ.end.x
	_ground("flagstone", x0, x1, 112.0, 118.2, 0.0, Color(0.86, 0.85, 0.82), 6.0)
	_ground("gravel", x0, x1, 118.2, PZ.end.y, -0.004, Color(0.50, 0.47, 0.44), 6.0)
	b.use("ashlar", Color(0.74, 0.73, 0.70))
	b.box(Vector3((x0 + x1) * 0.5, 0.015, 118.1), Vector3(x1 - x0, 0.05, 0.46), 0.0)
	for z in TRACKS:
		b.use("deck", Color(0.27, 0.22, 0.18))
		for i in 80:
			b.box(Vector3(x0 + 0.4 + i * 0.8, 0.006, z), Vector3(0.24, 0.04, 2.3), 0.0, Basis.IDENTITY, ["-y"])
		b.use("iron", Color(0.72, 0.68, 0.64))
		for s in [-0.72, 0.72]:
			b.box(Vector3((x0 + x1) * 0.5, 0.045, z + s), Vector3(x1 - x0, 0.07, 0.07), 0.0)
	_ground("deck", HALL - 2.6, HALL + 2.6, 118.3, PZ.end.y, 0.055, Color(0.44, 0.38, 0.32), 5.0)      # planks over the rails
	_shed()
	# the last train, as it came in
	_engine(-34.0, 120.0)
	for i in 2:
		_coach(-45.6 + 2.6 - i * 11.4 - (7.4 if i else 0.0), 120.0, Color(0.34, 0.10, 0.09), 0.25, "")
	_coach(SLEEPER.x, SLEEPER.z, Color(0.10, 0.17, 0.20), 0.0, "sleeper")
	# goods wagons, buffers, the water crane, the signal box
	for q in [[-32.0, 124.0, 0], [-27.0, 130.0, 1], [-35.4, 130.0, 2], [-66.0, 130.0, 0], [-40.0, 134.0, 1]]:
		_wagon(q[0], q[1], q[2])
	for z in TRACKS:
		b.use("varnish", Color(0.30, 0.10, 0.08))
		b.box(Vector3(x1 - 1.6, 0.95, z), Vector3(0.34, 0.40, 2.4), 0.03)
		b.use("iron", Color(0.24, 0.24, 0.25))
		for s in [-0.72, 0.72]:
			b.tube([Vector3(x1 - 1.6, 0.9, z + s), Vector3(x1 - 0.5, 0.05, z + s)], 0.06, 0.06, 6)
			b.lathe(Vector3(x1 - 1.78, 0.95, z + s), [Vector2(0.07, 0), Vector2(0.07, 0.22), Vector2(0.21, 0.24), Vector2(0.21, 0.30), Vector2(0, 0.31)], 10, Basis(Vector3(0, 0, 1), PI * 0.5))
		b.solid(Vector3(x1 - 1.2, 0.7, z), Vector3(1.4, 1.4, 2.5))
	_water_tower(Vector3(-76.0, 0, 124.6))
	_signal_box(Vector3(-24.4, 0, 114.9))
	for q in [[-79.0, 115.0], [-79.0, 128.0], [-44.0, 127.2], [-22.6, 127.2], [-58.0, 136.6]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]), 0.95)
	for q in [[-62.0, 112.9, 0.0], [-44.0, 112.9, 0.0], [-36.0, 112.9, 0.0]]:
		k.bench(Vector3(q[0], 0.01, q[1]), q[2])
	for q in [[-68.0, 113.4, "Barrel", 0.2], [-67.1, 113.2, "Crate_Wooden", 0.8], [-31.0, 113.3, "Crate_Wooden", 0.1], [-30.1, 113.5, "Barrel", 0.5]]:
		b.prop(q[2], Vector3(q[0], 0.01, q[1]), q[3], 0.95)
		b.solid(Vector3(q[0], 0.5, q[1]), Vector3(0.75, 1.0, 0.75))
	# the walls at both ends
	b.use("brick_brown", SOOT)
	b.blocks_sun = true
	b.wall(Vector2(x0, CR.end.y), Vector2(x0, PZ.position.y), 0, 5.0, [[4.0, 8.0, 0.0, 4.2]], 0.5)      # (and the south gate of the gasworks)
	b.wall(Vector2(x1, PZ.position.y), Vector2(x1, PZ.end.y), 0, 4.6)
	b.blocks_sun = false
	b.solid(Vector3(x0 - 0.3, 2, 127.0), Vector3(0.6, 4, 30.0))
	b.solid(Vector3(x0 - 0.3, 2, 148.0), Vector3(0.6, 4, 4.0))
	b.solid(Vector3(x1 + 0.3, 2, 125.0), Vector3(0.6, 4, 26.0))
	_litter(x0 + 1.0, x1 - 1.0, 112.5, 118.0, 40)
	_heap(Vector3(-58.5, 0, 127.0), 1.9, Color(0.10, 0.10, 0.11))

## The iron roof over the platform and the first two rails: ribs on columns, slates, and along the top it is open for the smoke.
func _shed() -> void:
	const X0 := -76.0
	const X1 := -28.0
	const Z0 := 112.4
	const Z1 := 126.6
	const H := 5.0
	var arc := func(t: float) -> Vector2: return Vector2(lerpf(Z1, Z0, 0.5 + 0.5 * cos(PI * t)), H + 4.2 * sin(PI * t))
	for i in 7:
		var x := lerpf(X0, X1, i / 6.0)
		b.use("iron", Color(0.20, 0.27, 0.26))
		for z in ([Z1] if absf(x - HALL) > 3.0 else []) + [Z0 + 0.2]:
			if z < 113.0:
				continue                                        # (on that side it rests on the station)
			b.lathe(Vector3(x, 0, z), [Vector2(0.24, 0), Vector2(0.24, 0.3), Vector2(0.11, 0.55), Vector2(0.10, H - 0.5), Vector2(0.20, H - 0.15), Vector2(0.20, H)], 10)
			b.solid(Vector3(x, 1.5, z), Vector3(0.36, 3.0, 0.36))
		var rib: Array = []
		for j in 13:
			var q: Vector2 = arc.call(j / 12.0)
			rib.append(Vector3(x, q.y, q.x))
		b.tube(rib, 0.10, 0.10, 6)
		b.tube([Vector3(x, H, Z0), Vector3(x, H + 1.1, (Z0 + Z1) * 0.5), Vector3(x, H, Z1)], 0.035, 0.035, 5)
		b.tube([Vector3(x, H + 1.1, (Z0 + Z1) * 0.5), Vector3(x, H + 4.2, (Z0 + Z1) * 0.5)], 0.03, 0.03, 5)
	b.box(Vector3((X0 + X1) * 0.5, H, Z1), Vector3(X1 - X0, 0.34, 0.20), 0.02)
	b.blocks_sun = true
	for j in 10:
		if j in [4, 5]:
			continue
		var p: Vector2 = arc.call(j / 10.0)
		var q: Vector2 = arc.call((j + 1) / 10.0)
		for i in 4:
			var xa := lerpf(X0, X1, i / 4.0)
			var xb := lerpf(X0, X1, (i + 1) / 4.0)
			b.use("slate", Color(0.78, 0.82, 0.82))
			b.quad(Vector3(xa, p.y + 0.1, p.x), Vector3(xb, p.y + 0.1, p.x), Vector3(xb, q.y + 0.1, q.x), Vector3(xa, q.y + 0.1, q.x))
			b.use("deck", Color(0.34, 0.31, 0.28))
			b.quad(Vector3(xa, q.y + 0.04, q.x), Vector3(xb, q.y + 0.04, q.x), Vector3(xb, p.y + 0.04, p.x), Vector3(xa, p.y + 0.04, p.x))
	b.blocks_sun = false
	for x in [-70.0, -60.0, -44.0, -34.0]:
		b.use("iron", IRON)
		b.tube([Vector3(x, 4.0, 115.4), Vector3(x, 7.4, 115.4)], 0.014, 0.014, 4)
		k.lantern(Vector3(x, 3.5, 115.4), 0.13, 0.19, 0.36)
		k.lamp(Vector3(x, 3.6, 115.4), 1.1, 9.0)
	b.use("paintwood", Color(0.07, 0.13, 0.12))
	b.box(Vector3(HALL, 3.95, 114.0), Vector3(3.2, 0.56, 0.08), 0.015)
	for s in [-1.0, 1.0]:
		b.use("iron", IRON)
		b.tube([Vector3(HALL + s * 1.4, 4.2, 114.0), Vector3(HALL + s * 1.4, 6.6, 114.0)], 0.014, 0.014, 4)
		k.sign_text("PLATFORM 1", Vector3(HALL, 3.95, 114.0 + s * 0.05), 0.34, Color(0.88, 0.84, 0.72), 0.0 if s > 0.0 else PI)

func _wheels(xs: Array, z: float, r: float) -> void:
	for x in xs:
		for s in [-1.0, 1.0]:
			b.use("iron", Color(0.20, 0.19, 0.19))
			var t := Basis(Vector3(1, 0, 0), s * PI * 0.5)
			b.lathe(Vector3(x, r + 0.06, z + s * 0.66), [Vector2(r, 0), Vector2(r, 0.13), Vector2(r * 0.86, 0.13), Vector2(r * 0.84, 0.06), Vector2(r * 0.24, 0.06), Vector2(r * 0.22, 0.17), Vector2(0, 0.18)], 16, t)
			for i in 6:
				var u := TAU * i / 6.0
				b.box(Vector3(x + cos(u) * r * 0.52, r + 0.06 + sin(u) * r * 0.52, z + s * 0.76), Vector3(r * 0.66, 0.07, 0.05), 0.0, Basis(Vector3(0, 0, 1), u))

## A tank engine, cold for months: its chimney to the east.
func _engine(x: float, z: float) -> void:
	_home()
	_wheels([x - 2.4, x - 0.4, x + 1.6], z, 0.72)
	_wheels([x + 3.3], z, 0.42)
	b.use("iron", Color(0.13, 0.20, 0.17))
	b.box(Vector3(x + 0.2, 1.18, z), Vector3(8.6, 0.24, 2.3), 0.03)
	b.lathe(Vector3(x - 1.4, 2.25, z), [Vector2(0.88, 0), Vector2(0.88, 4.9), Vector2(0.92, 4.92), Vector2(0.92, 5.5), Vector2(0.80, 5.62), Vector2(0, 5.68)], 20, Basis(Vector3(0, 0, 1), -PI * 0.5))
	for s in [-1.0, 1.0]:
		b.box(Vector3(x + 0.2, 1.90, z + s * 0.92), Vector3(3.8, 1.25, 0.50), 0.05)
	b.use("iron", Color(0.09, 0.09, 0.10))
	b.lathe(Vector3(x + 3.3, 3.0, z), [Vector2(0.24, 0), Vector2(0.21, 0.85), Vector2(0.30, 0.98), Vector2(0.30, 1.10), Vector2(0, 1.11)], 14)
	b.use("iron", Color(1.3, 1.0, 0.5))
	b.lathe(Vector3(x + 1.2, 3.0, z), [Vector2(0.36, 0), Vector2(0.34, 0.36), Vector2(0.20, 0.56), Vector2(0, 0.62)], 14)
	b.lathe(Vector3(x + 4.22, 2.3, z), [Vector2(0.10, 0), Vector2(0.16, 0.16), Vector2(0, 0.17)], 10, Basis(Vector3(0, 0, 1), -PI * 0.5))
	b.use("iron", Color(0.13, 0.20, 0.17))                     # the cab
	for s in [-1.0, 1.0]:
		b.box(Vector3(x - 2.9, 1.95, z + s * 1.1), Vector3(2.1, 1.3, 0.07), 0.01)
		for d in [-1.0, 1.0]:
			b.box(Vector3(x - 2.9 + d, 3.0, z + s * 1.1), Vector3(0.10, 0.9, 0.07), 0.0)
	b.box(Vector3(x - 1.9, 2.5, z), Vector3(0.07, 2.0, 2.2), 0.0)
	b.box(Vector3(x - 2.9, 3.48, z), Vector3(2.5, 0.10, 2.5), 0.03)
	b.use("varnish", Color(0.34, 0.09, 0.08))
	for d in [-4.1, 4.5]:
		b.box(Vector3(x + 0.2 + d * 0.98, 0.95, z), Vector3(0.16, 0.34, 2.4), 0.02)
	b.solid(Vector3(x + 0.2, 1.6, z), Vector3(9.2, 3.2, 2.5))

## A carriage, 11 m. who: the door one can use (the old sleeping car).
func _coach(x: float, z: float, paint: Color, on: float, who: String) -> void:
	_home()
	_wheels([x - 4.0, x - 2.7, x + 2.7, x + 4.0], z, 0.46)
	b.use("iron", Color(0.15, 0.15, 0.16))
	b.box(Vector3(x, 0.98, z), Vector3(11.0, 0.20, 2.2), 0.02)
	for s in [-1.0, 1.0]:
		b.xf = Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(x, 0, z))
		var holes: Array = []
		for i in 7:
			holes.append([0.72 + i * 1.42, 1.66 + i * 1.42, 0.98, 1.92])
		b.use("paintwood", paint)
		b.wall(Vector2(-5.5, 1.22), Vector2(5.5, 1.22), 1.06, 3.30, holes, 0.06, 0.8)
		for q in holes:
			k.glass(Vector3(q[0] - 5.5, 1.06 + q[2], 1.16), Vector3(q[1] - 5.5, 1.06 + q[3], 1.16), on, 0.9 if who != "" else 0.3, 0.0)
		b.use("iron", Color(1.1, 0.85, 0.45) if who == "" else Color(0.62, 0.52, 0.34))
		for y in [1.30, 1.94, 3.10]:
			b.box(Vector3(0, y, 1.235), Vector3(10.9, 0.035, 0.02), 0.0)
		for i in 8:
			b.use("paintwood", paint.darkened(0.25))
			b.box(Vector3(-5.5 + 0.28 + i * 1.42 + (0.2 if i == 7 else 0.0), 2.1, 1.235), Vector3(0.05, 2.0, 0.03), 0.0)
	b.xf = Transform3D(Basis.IDENTITY, Vector3(x, 0, z))
	b.use("paintwood", paint.darkened(0.1))
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 5.5, 2.18, 0), Vector3(0.10, 2.24, 2.44), 0.02)
	b.use("slate", Color(0.66, 0.68, 0.68))
	b.blocks_sun = true
	for i in 8:                                               # round like a barrel, with a lip over the sides
		var t0 := PI * i / 8.0
		var t1 := PI * (i + 1) / 8.0
		var p0 := Vector2(cos(t0) * 1.36, 3.26 + sin(t0) * 0.56)
		var p1 := Vector2(cos(t1) * 1.36, 3.26 + sin(t1) * 0.56)
		b.quad(Vector3(-5.7, p0.y, p0.x), Vector3(5.7, p0.y, p0.x), Vector3(5.7, p1.y, p1.x), Vector3(-5.7, p1.y, p1.x))
		for s in [-1.0, 1.0]:
			var q := [Vector3(s * 5.56, p0.y, p0.x), Vector3(s * 5.56, p1.y, p1.x)]
			if s > 0.0:
				q.reverse()
			b.poly([Vector3(s * 5.56, 3.24, 0)] + q)
	b.blocks_sun = false
	if who != "":
		b.use("deck", Color(0.36, 0.30, 0.25))                  # a box for a step, and its door a hand's breadth open
		b.box(Vector3(-4.4, 0.28, -1.75), Vector3(1.0, 0.56, 0.7), 0.02)
		b.use("paintwood", Color(0.05, 0.08, 0.09))
		b.box(Vector3(-4.4, 2.05, -1.29), Vector3(0.78, 1.95, 0.05), 0.01, Basis(Vector3.UP, 0.10))
		k.sign_text("SLEEPING CAR", Vector3(1.0, 3.18, -1.29), 0.20, Color(0.74, 0.62, 0.36), PI)
		k.doors[who] = [Vector3(x - 4.4, 0, z - 2.55), 0.0, Vector3(x - 4.4, 2.0, z - 1.3)]
	_home()
	b.solid(Vector3(x, 1.7, z), Vector3(11.2, 3.4, 2.5))

## kind 0 open and full of coal, 1 covered, 2 flat with barrels.
func _wagon(x: float, z: float, kind: int) -> void:
	_home()
	_wheels([x - 1.6, x + 1.6], z, 0.44)
	b.use("iron", Color(0.16, 0.15, 0.15))
	b.box(Vector3(x, 0.98, z), Vector3(5.6, 0.18, 2.1), 0.02)
	match kind:
		0:
			b.use("deck", Color(0.34, 0.27, 0.24))
			for s in [-1.0, 1.0]:
				b.box(Vector3(x, 1.55, z + s * 1.12), Vector3(5.6, 0.96, 0.08), 0.01)
				b.box(Vector3(x + s * 2.76, 1.55, z), Vector3(0.08, 0.96, 2.24), 0.01)
			b.use("gravel", Color(0.12, 0.12, 0.13))
			b.lathe(Vector3(x, 1.7, z), [Vector2(1.0, 0), Vector2(0.62, 0.34), Vector2(0, 0.50)], 12, Basis.from_scale(Vector3(2.7, 1, 1.08)))
		1:
			b.use("deck", Color(0.42, 0.24, 0.19))
			b.box(Vector3(x, 2.15, z), Vector3(5.5, 2.15, 2.3), 0.03)
			for i in 9:
				b.use("deck", Color(0.30, 0.17, 0.14))
				for s in [-1.0, 1.0]:
					b.box(Vector3(x - 2.6 + i * 0.65, 2.15, z + s * 1.16), Vector3(0.05, 2.1, 0.03), 0.0)
			b.use("slate", Color(0.62, 0.64, 0.64))
			b.box(Vector3(x, 3.28, z), Vector3(5.8, 0.12, 2.5), 0.05)
		2:
			for i in 5:
				b.prop("Barrel", Vector3(x - 2.0 + i, 1.08, z + 0.4 * (1 if i % 2 else -1)), i * 0.9, 1.0)
	b.solid(Vector3(x, 1.2, z), Vector3(5.8, 2.4, 2.4))

func _heap(p: Vector3, r: float, c: Color) -> void:
	_home()
	b.use("gravel", c)
	b.lathe(p, [Vector2(r, 0), Vector2(r * 0.74, r * 0.34), Vector2(r * 0.36, r * 0.62), Vector2(0, r * 0.70)], 13)
	for i in 9:
		var t := TAU * i / 9.0
		b.box(p + Vector3(cos(t) * r * 1.05, 0.06, sin(t) * r * 1.05), Vector3(0.18, 0.14, 0.16), 0.03, Basis(Vector3.UP, t * 2.0))
	b.solid(p + Vector3(0, r * 0.3, 0), Vector3(r * 1.6, r * 0.7, r * 1.6))

func _water_tower(p: Vector3) -> void:
	_home()
	b.use("iron", Color(0.24, 0.25, 0.26))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.tube([p + Vector3(sx * 1.25, 0, sz * 1.0), p + Vector3(sx * 1.05, 4.6, sz * 0.9)], 0.10, 0.09, 7)
			b.solid(p + Vector3(sx * 1.2, 1.5, sz * 1.0), Vector3(0.24, 3.0, 0.24))
		b.tube([p + Vector3(sx * 1.2, 0.8, -1.0), p + Vector3(sx * 1.1, 4.0, 0.9)], 0.03, 0.03, 5)
	b.use("deck", Color(0.38, 0.30, 0.24))
	b.lathe(p + Vector3(0, 4.6, 0), [Vector2(1.85, 0), Vector2(1.95, 2.5), Vector2(0, 2.5)], 18)
	b.use("iron", Color(0.22, 0.22, 0.23))
	for y in [4.9, 5.8, 6.7]:
		b.lathe(p + Vector3(0, y, 0), [Vector2(1.90, 0), Vector2(1.96, 0.02), Vector2(1.97, 0.12), Vector2(1.92, 0.14)], 18)
	b.use("slate")
	b.lathe(p + Vector3(0, 7.1, 0), [Vector2(2.2, 0), Vector2(0, 1.3)], 18)
	b.use("iron", Color(0.22, 0.22, 0.23))
	b.tube([p + Vector3(0, 4.7, -1.8), p + Vector3(0, 4.3, -2.5), p + Vector3(0, 3.0, -2.7)], 0.11, 0.13, 8)

func _signal_box(p: Vector3) -> void:
	k.at(p.x - 2.2, 0, p.z + 1.4)
	b.use("brick_red", Color(0.78, 0.68, 0.64))
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(4.4, 0), 0, 2.6, [[0.5, 1.4, 0.0, 2.1]], 0.1)
	b.wall(Vector2(4.4, 0), Vector2(4.4, -2.8), 0, 2.6)
	b.wall(Vector2(0, -2.8), Vector2(0, 0), 0, 2.6)
	b.blocks_sun = false
	b.use("paintwood", Color(0.14, 0.22, 0.19))
	b.box(Vector3(0.95, 1.05, -0.06), Vector3(0.9, 2.1, 0.05), 0.01)
	b.box(Vector3(2.2, 2.68, -1.4), Vector3(4.8, 0.18, 3.2), 0.02)
	k.glass(Vector3(0.05, 2.9, 0.0), Vector3(4.35, 4.3, 0.0), 1.0, 0.0, 0.0)
	b.use("paintwood", Color(0.80, 0.76, 0.66))
	for i in 6:
		b.box(Vector3(0.05 + i * 0.86, 3.6, 0.03), Vector3(0.08, 1.5, 0.08), 0.0)
	for y in [2.84, 4.34]:
		b.box(Vector3(2.2, y, 0.03), Vector3(4.5, 0.10, 0.10), 0.0)
	b.use("slate")
	b.lathe(Vector3(2.2, 4.4, -1.4), [Vector2(3.5, 0), Vector2(0, 1.5)], 4, Basis(Vector3.UP, PI * 0.25) * Basis.IDENTITY)
	k.lamp(Vector3(2.2, 3.5, 0.9), 0.8, 7.0, Color("ffb460"), "oil")
	b.solid(Vector3(2.2, 2, -1.4), Vector3(4.5, 4, 2.9))
	_home()

# ---------------------------------------------------------------- Cinder Row

func _cinder_row() -> void:
	_home()
	var x0 := CR.position.x
	var x1 := CR.end.x
	var z0 := CR.position.y
	var z1 := CR.end.y
	_ground("cobble", x0, x1, z0, z1, 0.0, Color(0.74, 0.71, 0.69))
	_ground("flagstone", x0, x1, z1 - 1.7, z1, 0.010, Color(0.78, 0.76, 0.73))
	_gutter(x0, x1, z0, z1, 1.8)
	# a fence of old sleepers before the rails, open at the crossing and at both ends
	for q in [[-79.0, -56.0], [-48.0, -25.0]]:
		b.use("deck", Color(0.25, 0.20, 0.17))
		var n := int((q[1] - q[0]) / 0.42)
		for i in n:
			b.box(Vector3(q[0] + 0.21 + i * 0.42, 0.62, z0), Vector3(0.34, 1.20 + 0.10 * sin(i * 2.3), 0.10), 0.01, Basis(Vector3(0, 0, 1), 0.03 * sin(i * 1.7)))
		b.box(Vector3((q[0] + q[1]) * 0.5, 0.85, z0 + 0.08), Vector3(q[1] - q[0], 0.14, 0.07), 0.0)
		b.solid(Vector3((q[0] + q[1]) * 0.5, 0.8, z0), Vector3(q[1] - q[0], 1.6, 0.25), 0.0, true)
	for i in 8:
		k.at(x1 - i * 8.0, 0, z1, PI)
		k.house({"who": "rl_c%d" % (i + 1), "w": 8.0, "floors": [4, 5, 4, 3, 5, 4, 3, 4][i], "gh": 3.3, "fh": 2.85, "layer": ["brick_brown", "brick_red", "brick_brown", "plaster", "brick_red", "brick_brown", "brick_red", "brick_brown"][i],
			"tint": [Color(0.80, 0.75, 0.72), Color(0.74, 0.66, 0.64), Color(0.72, 0.68, 0.66), Color(0.60, 0.57, 0.50), Color(0.80, 0.72, 0.69), Color(0.84, 0.78, 0.74), Color(0.70, 0.62, 0.60), Color(0.76, 0.71, 0.68)][i],
			"cols": 3, "door": [1, 0, 2, 1, 2, 0, 1, 2][i], "hood": "brick", "roof": ["parapet", "parapet", "ridge", "ridge", "parapet", "gable", "ridge", "parapet"][i], "rise": 0.16,
			"door_paint": [Color("2c3a2a"), Color("4a1a1c"), Color("20343a"), Color("3a2a1c")][i % 4], "lit": 0.6, "pipe": i % 2 == 0, "stone": Color(0.56, 0.54, 0.50)})
	_row(x1, z0, -PI * 0.5)
	k.house({"who": "rl_c9", "w": 12.0, "floors": 4, "gh": 3.3, "fh": 2.9, "layer": "brick_brown", "tint": Color(0.74, 0.70, 0.67), "cols": 4, "door": 2, "hood": "brick", "roof": "parapet", "rise": 0.16, "door_paint": WINE})
	_home()
	for q in [[-76.0, 5.8], [-64.0, 7.9], [-44.0, 6.4], [-32.0, 8.4]]:      # washing from the houses to poles by the fence
		b.use("deck", Color(0.30, 0.25, 0.21))
		b.tube([Vector3(q[0], 0, z0 + 0.5), Vector3(q[0], q[1] - 0.2, z0 + 0.5)], 0.08, 0.06, 7)
		b.solid(Vector3(q[0], 1.5, z0 + 0.5), Vector3(0.2, 3.0, 0.2))
		mq.washing(Vector3(q[0], q[1] - 0.3, z0 + 0.5), Vector3(q[0] + 0.6, q[1], z1 - 0.1))
	for q in [[-70.0, 139.6], [-38.0, 139.6], [-24.0, 146.0]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]), 0.9)
	b.use("iron", Color(0.22, 0.27, 0.25))                     # the pump for all of them
	b.lathe(Vector3(-52.0, 0, 147.0), [Vector2(0.24, 0), Vector2(0.24, 0.12), Vector2(0.13, 0.2), Vector2(0.12, 1.15), Vector2(0.17, 1.22), Vector2(0.10, 1.4), Vector2(0, 1.52)], 12)
	b.tube([Vector3(-52.0, 0.95, 147.0), Vector3(-52.0, 0.95, 146.6), Vector3(-52.0, 0.80, 146.5)], 0.045, 0.045, 6)
	b.tube([Vector3(-52.0, 1.25, 147.0), Vector3(-51.7, 1.35, 147.0), Vector3(-51.45, 0.75, 147.0)], 0.022, 0.022, 5)
	b.solid(Vector3(-52.0, 0.7, 147.0), Vector3(0.5, 1.4, 0.5))
	b.prop("Bucket_Metal", Vector3(-52.1, 0.01, 146.3), 0.3, 0.85)
	_cart(-60.0, 141.0, PI)
	for q in [[-46.2, 148.8, "Barrel"], [-29.0, 148.7, "Crate_Wooden"], [-74.4, 148.8, "Barrel"]]:
		b.prop(q[2], Vector3(q[0], 0.01, q[1]), q[0], 0.95)
		b.solid(Vector3(q[0], 0.5, q[1]), Vector3(0.75, 1.0, 0.75))
	k.bench(Vector3(-36.0, 0.01, 148.6), PI)
	_litter(x0 + 1.0, x1 - 1.0, z0 + 1.0, z1 - 1.0, 50)

# ---------------------------------------------------------------- the gasworks

func _gasworks() -> void:
	_home()
	var x0 := GW.position.x
	var x1 := GW.end.x
	var z0 := GW.position.y
	var z1 := GW.end.y
	_ground("gravel", x0, x1, z0, z1, 0.0, Color(0.42, 0.40, 0.38), 6.0)
	for z in [88.0, 144.0]:                                   # its two gates, each a way under five metres of wall
		_ground("cobble", x1 - 0.1, -83.9, z - 2.0, z + 2.0, 0.004, Color(0.80, 0.78, 0.76), 5.0)
		b.use("brick_brown", SOOT)
		b.blocks_sun = true
		b.wall(Vector2(-84.0, z + 2.0), Vector2(x1, z + 2.0), 0, 4.3)
		b.wall(Vector2(x1, z - 2.0), Vector2(-84.0, z - 2.0), 0, 4.3)
		b.use("deck", Color(0.34, 0.27, 0.21))
		b.quad(Vector3(x1, 4.3, z - 2.0), Vector3(-84.0, 4.3, z - 2.0), Vector3(-84.0, 4.3, z + 2.0), Vector3(x1, 4.3, z + 2.0))
		b.blocks_sun = false
		for s in [-1.0, 1.0]:
			b.solid(Vector3(-86.5, 2, z + s * 2.3), Vector3(5.2, 4, 0.6))
		k.lantern(Vector3(-86.5, 3.3, z), 0.12, 0.17, 0.34)
		k.lamp(Vector3(-86.5, 3.4, z), 1.0, 7.0, Color("ffab58"), "oil")
	b.use("brick_brown", SOOT)
	b.blocks_sun = true
	b.wall(Vector2(x0, z0), Vector2(x1, z0), 0, 4.6)
	b.wall(Vector2(x1, z1), Vector2(x0, z1), 0, 4.6)
	b.wall(Vector2(x0, z1), Vector2(x0, z0), 0, 4.6)
	b.wall(Vector2(x1, z0), Vector2(x1, z1), 0, 4.6, [[10.0, 14.0, 0.0, 4.3], [66.0, 70.0, 0.0, 4.3]])
	b.blocks_sun = false
	b.solid(Vector3((x0 + x1) * 0.5, 2, z0 - 0.3), Vector3(x1 - x0, 4, 0.6))
	b.solid(Vector3((x0 + x1) * 0.5, 2, z1 + 0.3), Vector3(x1 - x0, 4, 0.6))
	b.solid(Vector3(x0 - 0.3, 2, (z0 + z1) * 0.5), Vector3(0.6, 4, z1 - z0))
	for q in [[z0, 86.0], [90.0, 142.0], [146.0, z1]]:
		b.solid(Vector3(x1 + 0.3, 2, (q[0] + q[1]) * 0.5), Vector3(0.6, 4, q[1] - q[0]))
	_retort_house(Vector3(x0 + 2.0, 0, 128.0))
	# the sheds where the gas is washed, with their pipes
	for i in 3:
		k.at(x1 - 9.0, 0, 96.0 + i * 8.0)
		b.use("brick_red", Color(0.70, 0.62, 0.59))
		b.blocks_sun = true
		b.wall(Vector2(0, 0), Vector2(8.6, 0), 0, 3.6, [[1.0, 2.6, 1.0, 2.6], [5.8, 7.4, 1.0, 2.6]], 0.2)
		b.wall(Vector2(8.6, 0), Vector2(8.6, -5), 0, 3.6)
		b.wall(Vector2(8.6, -5), Vector2(0, -5), 0, 3.6)
		b.wall(Vector2(0, -5), Vector2(0, 0), 0, 3.6)
		k._roof("ridge", 8.6, 5.0, 3.55, "brick_red", Color(0.70, 0.62, 0.59), Color(0.6, 0.6, 0.58), CREAM_)
		b.blocks_sun = false
		for q in [[1.0, 2.6, 1.0, 2.6], [5.8, 7.4, 1.0, 2.6]]:
			_iron_window(q, -0.15, 3, 3, 0.5)
		b.use("iron", Color(0.24, 0.26, 0.26))
		b.lathe(Vector3(4.2, 0, 0.9), [Vector2(0.62, 0), Vector2(0.62, 2.9), Vector2(0.5, 3.1), Vector2(0, 3.3)], 14)
		b.tube([Vector3(4.2, 3.2, 0.9), Vector3(4.2, 4.4, 0.9), Vector3(4.2, 4.4, -6.0)], 0.16, 0.16, 8)
		b.solid(Vector3(4.3, 2, -2.5), Vector3(8.6, 4, 5.0))
		b.solid(Vector3(4.2, 1.5, 0.9), Vector3(1.2, 3.0, 1.2))
	_home()
	b.use("iron", Color(0.25, 0.27, 0.27))                     # the great pipe along the wall, on its feet
	b.tube([Vector3(x0 + 1.0, 0.9, z0 + 1.2), Vector3(x0 + 1.0, 0.9, 126.0)], 0.28, 0.28, 10)
	b.solid(Vector3(x0 + 1.0, 0.7, (z0 + 127.2) * 0.5), Vector3(0.7, 1.4, 126.0 - z0))
	for i in 9:
		b.box(Vector3(x0 + 1.0, 0.35, z0 + 3.0 + i * 5.6), Vector3(0.7, 0.7, 0.3), 0.02)
	for q in [[-94.0, 131.0, 2.6], [-94.6, 136.4, 1.9], [-99.4, 147.0, 1.8]]:
		_heap(Vector3(q[0], 0, q[1]), q[2], Color(0.10, 0.10, 0.11))
	_heap(Vector3(-117.0, 0, 147.0), 1.8, Color(0.40, 0.34, 0.30))
	for q in [[-91.0, 80.0], [-118.0, 101.0], [-101.0, 101.4], [-101.0, 121.0], [-92.0, 140.6]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]), 1.0)
	_cart(-97.0, 141.6, 0.3)
	for q in [[-100.6, 128.6], [-100.5, 129.5], [-91.4, 124.4]]:
		b.prop("Barrel", Vector3(q[0], 0.0, q[1]), q[1], 1.0)
		b.solid(Vector3(q[0], 0.5, q[1]), Vector3(0.7, 1.0, 0.7))

## Where the coal is baked: 14 m by 16, tall doors open to the yard, behind them a wall of little iron mouths with fire in them.
func _retort_house(p: Vector3) -> void:
	_home()
	const W := 16.0
	const D := 14.0
	_row(p.x + D, p.z + W, PI * 0.5)                          # its front looks east
	var c := Color(0.74, 0.64, 0.60)
	var holes: Array = []
	for i in 3:
		holes.append([1.4 + i * 4.8, 4.8 + i * 4.8, 0.0, 4.4])
		holes.append([2.0 + i * 4.8, 4.2 + i * 4.8, 6.2, 8.2])
	b.use("brick_red", c)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(W, 0), 0, 9.4, holes, 0.5)
	b.wall(Vector2(W, 0), Vector2(W, -D), 0, 9.4)
	b.wall(Vector2(W, -D), Vector2(0, -D), 0, 9.4)
	b.wall(Vector2(0, -D), Vector2(0, 0), 0, 9.4)
	k._roof("ridge", W, D, 9.35, "brick_red", c, Color(0.6, 0.6, 0.58), CREAM_)
	b.blocks_sun = false
	for i in 3:
		_brick_arch(holes[i * 2], Color(0.82, 0.74, 0.68))
		_iron_window(holes[i * 2 + 1], -0.3, 4, 3, 1.0)
	b.use("brick_brown", Color(0.44, 0.36, 0.33))
	b.wall(Vector2(0.6, -2.6), Vector2(W - 0.6, -2.6), 0, 6.0)
	for i in 9:
		for j in 2:
			var q := Vector3(2.0 + i * 1.5, 1.0 + j * 1.5, -2.55)
			b.use("iron", Color(0.16, 0.15, 0.15))
			b.lathe(q, [Vector2(0.48, 0), Vector2(0.48, 0.14), Vector2(0.34, 0.16), Vector2(0.34, 0.02), Vector2(0, 0.02)], 12, Basis(Vector3(1, 0, 0), PI * 0.5))
			if (i + j) % 3 == 0:
				for f in 2:
					k.flame(q + Vector3(-0.12 + f * 0.24, -0.22, 0.10), 0.42)
	for i in 3:
		k.lamp(Vector3(3.1 + i * 4.8, 1.8, -1.2), 1.7, 10.0, Color("ff7a2e"), "fire")
	b.solid(Vector3(W * 0.5, 4, -D * 0.5 - 1.2), Vector3(W, 8, D - 2.4))
	for x in [0.7, 5.5, 10.3, 15.3]:
		b.solid(Vector3(x, 2, -0.4), Vector3(1.4, 4, 0.9))
	k.door_of("retorts", 7.9, 1.2, 0.0)
	_home()

## The great iron drums that rise and sink with the gas: seen over every roof of the quarter.
func _holders() -> void:
	_home()
	for q in [[-109.0, 88.4, 7.6, 8.4], [-110.4, 112.0, 6.4, 5.2]]:
		var p := Vector3(q[0], 0, q[1])
		var r: float = q[2]
		var h: float = q[3]
		b.use("brick_brown", SOOT)
		b.lathe(p, [Vector2(r + 0.5, 0), Vector2(r + 0.5, 1.1), Vector2(r + 0.1, 1.15), Vector2(r + 0.1, 0.6)], 30)
		b.use("iron", Color(0.30, 0.25, 0.23))
		b.blocks_sun = true
		b.lathe(p + Vector3(0, 0.6, 0), [Vector2(r, 0), Vector2(r, h * 0.5), Vector2(r + 0.14, h * 0.5), Vector2(r + 0.14, h * 0.5 + 0.3), Vector2(r - 0.1, h * 0.5 + 0.3), Vector2(r - 0.1, h), Vector2(r * 0.6, h + 0.8), Vector2(0, h + 1.15)], 30)
		b.blocks_sun = false
		b.use("iron", Color(0.19, 0.23, 0.23))
		var n := 10
		for i in n:
			var t := TAU * i / n
			var u := TAU * (i + 1) / n
			var f := p + Vector3(cos(t) * (r + 0.85), 0, sin(t) * (r + 0.85))
			var g := p + Vector3(cos(u) * (r + 0.85), 0, sin(u) * (r + 0.85))
			b.lathe(f, [Vector2(0.34, 0), Vector2(0.34, 0.5), Vector2(0.19, 0.8), Vector2(0.15, 13.0), Vector2(0.26, 13.3), Vector2(0, 13.9)], 8)
			for y in [6.6, 12.8]:
				b.tube([f + Vector3(0, y, 0), g + Vector3(0, y, 0)], 0.10, 0.10, 5)
			b.tube([f + Vector3(0, 6.6, 0), g + Vector3(0, 12.8, 0)], 0.035, 0.035, 4)
		for i in 4:
			b.solid(p + Vector3(0, 3, 0), Vector3((r + 1.1) * 1.94, 6, (r + 1.1) * 0.84), PI * 0.25 * i)

# ---------------------------------------------------------------- roofs behind, doors, spots

func _rail_roofs() -> void:
	_home()
	_far_row(-140.0, -86.0, 62.0, 0.0, 12.0, 0.35)
	_far_row(-130.0, -14.0, 162.0, PI, 13.0, 0.4)
	for q in [[-117.4, 126.0, 26.0, 1.3], [-106.0, 154.4, 30.0, 1.5]]:
		b.use("brick_red", Color(0.74, 0.64, 0.61))
		var h: float = q[2]
		var r: float = q[3]
		b.lathe(Vector3(q[0], 0, q[1]), [Vector2(r * 1.25, 0), Vector2(r * 1.22, h * 0.16), Vector2(r, h * 0.18), Vector2(r * 0.62, h * 0.93), Vector2(r * 0.86, h * 0.955), Vector2(r * 0.86, h * 0.985), Vector2(r * 0.66, h)], 12)
		b.solid(Vector3(q[0], 1.5, q[1]), Vector3(r * 2.1, 3.0, r * 2.1))
		k.smoke.append(Vector3(q[0], h + 0.3, q[1]))
	_home()

func _rail_places() -> void:
	a.spawn("from_market", -62.0, 75.6, 0.0)
	a.spawn("from_warehouses", -21.6, 76.0, -PI * 0.5)
	a.spawn("yard", -52.0, 90.0, 0.0)
	a.spawn("platform", HALL, 115.0, 0.0)
	a.spawn("cinder_row", -40.0, 144.0, PI * 0.5)
	a.spawn("gasworks", -95.0, 88.0, -PI * 0.5)
	var d: Array = k.doors["station"]
	a.use("station_door", d[0].x, d[0].z, "look", 1.4, 1.45, d[2])
	d = k.doors["sleeper"]
	a.spawn("from_sleeper", d[0].x, d[0].z, d[1] + PI)           # (turned2_shelters.gd)
	for q in [["bench_rl1", -62.0, 99.6, PI], ["bench_rl2", -42.0, 99.6, PI], ["bench_pf", -44.0, 112.9, 0.0], ["bench_pf2", -60.0, 112.9, 0.0], ["bench_cr", -36.0, 148.6, PI]]:
		for s in [["", -0.40], ["b", 0.40]]:                       # (room for two)
			a.spot(q[0] + s[0], q[1] + cos(q[3]) * s[1], q[2] - sin(q[3]) * s[1], q[3])

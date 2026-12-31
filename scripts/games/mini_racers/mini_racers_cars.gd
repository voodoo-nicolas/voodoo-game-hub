extends RefCounted

## Mini Racers: the convertibles and who drives them. Looks only: no car is faster than another.
## The shapes are sculpted by tools/mini_racers_models.py; here is where their wheels, seat and exhausts are, what colours
## they come in, and how a car is put together. Forward = -z, 1 unit = 2 cm (a car is 6 cm long).

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")

## Slots of parts.bin the game paints.
const MAIN := 0
const SECOND := 1
const SEAT := 2
const SHIRT := 3
const CAP := 4
const SKIN := 5

## front / back: [z, wheel radius] · seat: where the driver sits · pipes: exhausts · price in stars of the Garage
const CARS := [
	{"id": "stripe", "name": "Stripe", "price": 0, "front": [-0.98, 0.31], "back": [0.93, 0.33], "seat": Vector3(-0.24, 0.44, 0.30), "pipes": [Vector3(-0.34, 0.26, 1.55), Vector3(0.34, 0.26, 1.55)]},
	{"id": "bubble", "name": "Bubble", "price": 300, "front": [-0.80, 0.28], "back": [0.78, 0.28], "seat": Vector3(-0.22, 0.44, 0.26), "pipes": [Vector3(0.3, 0.24, 1.42)]},
	{"id": "buggy", "name": "Beach Buggy", "price": 600, "front": [-0.95, 0.38], "back": [0.85, 0.42], "seat": Vector3(-0.23, 0.52, 0.25), "pipes": [Vector3(-0.3, 0.42, 1.52), Vector3(0.3, 0.42, 1.52)]},
	{"id": "scout", "name": "Scout", "price": 1000, "front": [-0.92, 0.36], "back": [0.90, 0.36], "seat": Vector3(-0.23, 0.55, 0.28), "pipes": [Vector3(0.36, 0.3, 1.5)]},
	{"id": "cruiser", "name": "Cruiser", "price": 1500, "front": [-1.05, 0.31], "back": [1.00, 0.31], "seat": Vector3(-0.23, 0.42, 0.32), "pipes": [Vector3(-0.42, 0.26, 1.88), Vector3(0.42, 0.26, 1.88)]},
	{"id": "slipper", "name": "Slipper", "need": {"cup": "house"}, "front": [-0.80, 0.31], "back": [0.86, 0.31], "seat": Vector3(0.0, 0.42, 0.28), "pipes": [Vector3(0.0, 0.2, 1.6)]},
]

## Paints: the body, and its stripes or second colour.
const PAINTS := [
	[Color("1f55c4"), Color("f4f4f0")], [Color("d8281f"), Color("f4f4f0")], [Color("f5b81a"), Color("23232b")], [Color("1f9a56"), Color("f3e7b8")],
	[Color("f3efe2"), Color("d8281f")], [Color("ff7a1f"), Color("23232b")], [Color("7fd3e8"), Color("ffffff")], [Color("f48ab4"), Color("ffffff")],
	[Color("7a45c8"), Color("ffd23f")], [Color("23252e"), Color("d8281f")], [Color("9ad14a"), Color("ffffff")], [Color("9c1f3a"), Color("e8c88a")]]
const PAINT_NAMES := ["Blueberry", "Tomato", "Mustard", "Pea Green", "Cream", "Tangerine", "Soap Blue", "Bubblegum", "Plum", "Liquorice", "Lime", "Cherry Jam"]
const SEATS := [Color("5a2a1c"), Color("23232b"), Color("7a1f1a"), Color("c9a878")]

## The little people behind the wheel.
const DRIVERS := [
	{"id": "pip", "name": "Pip", "price": 0, "shirt": Color("f6f0e0"), "cap": Color("e03a2c"), "skin": Color("e8b48c")},
	{"id": "dot", "name": "Dot", "price": 0, "shirt": Color("ffd23f"), "cap": Color("2f8fe0"), "skin": Color("a8683c")},
	{"id": "moss", "name": "Moss", "price": 200, "shirt": Color("3f8f4a"), "cap": Color("8a5a30"), "skin": Color("f0c8a4")},
	{"id": "juno", "name": "Juno", "price": 200, "shirt": Color("e85a9a"), "cap": Color("ffffff"), "skin": Color("7a4a2a")},
	{"id": "tuck", "name": "Tuck", "price": 400, "shirt": Color("3a4a6a"), "cap": Color("ff9a1e"), "skin": Color("d89a6c")},
	{"id": "fern", "name": "Fern", "price": 400, "shirt": Color("8a5fd0"), "cap": Color("5fd24a"), "skin": Color("f3d2b4")},
	{"id": "bee", "name": "Bumble", "price": 900, "shirt": Color("1d1d24"), "cap": Color("ffc81e"), "skin": Color("e8b48c")},
	{"id": "gnome", "name": "Gnome", "need": {"cup": "garden"}, "shirt": Color("2f6fc0"), "cap": Color("d02a22"), "skin": Color("f0b090")},
	{"id": "ghost", "name": "Dust Ghost", "need": {"cup": "attic"}, "shirt": Color("d8dce8"), "cap": Color("aab2c8"), "skin": Color("c8d0e0")},
	{"id": "gold", "name": "Goldie", "need": {"cup": "house"}, "shirt": Color("f0b020"), "cap": Color("ffe08a"), "skin": Color("e0a040")},
]

static func index_of(id: String) -> int:
	for i in CARS.size():
		if CARS[i].id == id:
			return i
	return 0

static func car(id: String) -> Dictionary:
	return CARS[index_of(id)]

static func driver(id: String) -> Dictionary:
	for d in DRIVERS:
		if d.id == id:
			return d
	return DRIVERS[0]

static func paint(i: int) -> Color:
	return PAINTS[posmod(i, PAINTS.size())][0]

## The stripes that go with a body colour (one of the paints, or an earned one).
static func second(col: Color) -> Color:
	for p in PAINTS:
		if (p[0] as Color).is_equal_approx(col):
			return p[1]
	return Color("23232b") if col.get_luminance() > 0.45 else Color("f4f4f0")

static func colours(look: Dictionary) -> Dictionary:
	var col: Color = look.get("col", PAINTS[0][0])
	var d := driver(str(look.get("racer", "pip")))
	return {MAIN: col, SECOND: look.get("col2", second(col)), SEAT: SEATS[int(col.h * 11.0) % SEATS.size()], SHIRT: d.shirt, CAP: d.cap, SKIN: d.skin}

## Body, glass and driver of a car as one mesh. fine: 2 = close-ups, 1 = racing, 0 = far away.
static func body(look: Dictionary, fine: int, skull: bool = false) -> ArrayMesh:
	var spec := car(str(look.get("car", "stripe")))
	var id := str(spec.id)
	var cols := colours(look)
	if skull:
		cols[SKIN] = Color("e9f0e0")       # a skeleton at the wheel
		cols[SECOND] = Color("39ff14")
	var tail: String = ["-", "~", ""][fine]
	var m := ArrayMesh.new()
	Parts.add(m, "car_" + id + tail, Parts.palette("car_" + id, cols, Parts.CAR))
	if Parts.has("car_" + id + "_glass") and fine > 0:
		Parts.add(m, "car_" + id + "_glass", Parts.palette("car_" + id + "_glass", {}, Parts.CAR))
	Parts.add(m, "driver-" if fine == 0 else "driver", Parts.palette("driver", cols, Parts.CAR), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.94), spec.seat))
	return m

## Vector3 of each wheel's middle (its y = the radius), front pair first.
static func wheels(id: String) -> Array:
	var s := car(id)
	return [Vector3(-0.6, s.front[1], s.front[0]), Vector3(0.6, s.front[1], s.front[0]), Vector3(-0.6, s.back[1], s.back[0]), Vector3(0.6, s.back[1], s.back[0])]

## A toy car as big as a house (no driver): the same car, standing about on the floor.
static func toy(w, id: String, col: Color) -> Node3D:
	var node := Node3D.new()
	var m := ArrayMesh.new()
	Parts.add(m, "car_" + id + "~", Parts.palette("car_" + id, {MAIN: col, SECOND: second(col), SEAT: Color("2a2a30")}, Parts.CAR))
	if Parts.has("car_" + id + "_glass"):
		Parts.add(m, "car_" + id + "_glass", Parts.palette("car_" + id + "_glass", {}, Parts.CAR))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = w.thing_mat
	node.add_child(mi)
	for p in wheels(id):
		var wh := MeshInstance3D.new()
		wh.mesh = w.wheel_mesh
		wh.material_override = w.car_mat
		wh.position = p
		wh.rotation.y = 0.0 if p.x > 0.0 else PI
		wh.scale = Vector3(1.0, p.y, p.y)
		node.add_child(wh)
	return node

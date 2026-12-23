extends RefCounted

## Road Rage: the paints and the vehicles of the Garage. Every vehicle is looks only: all sixteen
## drive exactly alike (the race engine never sees which one a kart wears). Bodies are built in
## code from boxes, tubes and balls with the world's helpers (road_rage_world.gd), front towards -z,
## inside a kart's footprint (about 2 m wide, 3.6 m long) so nothing changes on the road.
##
## Prices are in coins, the game's own play money: won by racing, never sold (road_rage_game.gd
## `_pay_out`). Names go through tr() where they are shown.

const PAINTS := [Color("e5392f"), Color("f5c518"), Color("3ed6a0"), Color("3aa0ff"), Color("a35bd6"), Color("9aa3ad"),
	Color("ff7a1a"), Color("ff5fa8"), Color("9be22d"), Color("f1f1f1"), Color("2f2f3a"), Color("14b8a6")]

const CARS := [
	{"id": "kart", "name": "Kart", "price": 0},
	{"id": "buggy", "name": "Dune Buggy", "price": 150},
	{"id": "pickup", "name": "Pickup", "price": 200},
	{"id": "hotrod", "name": "Hot Rod", "price": 300},
	{"id": "tractor", "name": "Tractor", "price": 350},
	{"id": "formula", "name": "Formula Racer", "price": 500},
	{"id": "bus", "name": "Bus", "price": 600},
	{"id": "monster", "name": "Monster Truck", "price": 800},
	{"id": "sofa", "name": "Sofa", "price": 900},
	{"id": "cart", "name": "Shopping Cart", "price": 1000},
	{"id": "bathtub", "name": "Bathtub", "price": 1200},
	{"id": "duck", "name": "Rubber Duck", "price": 1500},
	{"id": "tank", "name": "Tank", "price": 1800},
	{"id": "rocket", "name": "Rocket Car", "price": 2200},
	{"id": "coffin", "name": "Coffin Cruiser", "price": 2500},
	{"id": "saucer", "name": "Flying Saucer", "price": 3000},
]

const DARK := Color("2b2b33")
const CHROME := Color("c9ced6")
const GLASS := Color("14203a")

static func index_of(id: String) -> int:
	for i in CARS.size():
		if str(CARS[i].id) == id:
			return i
	return 0

static func paint(i: int) -> Color:
	return PAINTS[posmod(i, PAINTS.size())]

## What the computer's kart `id` drives on track `track`: the same on every phone.
static func rival_car(id: int, track: int) -> String:
	return str(CARS[(id * 5 + track * 3 + 1) % CARS.size()].id)

static func _b(w, st: SurfaceTool, x: float, y: float, z: float, sx: float, sy: float, sz: float, col: Color) -> void:
	w.box(st, w.at(x, y, z), Vector3(sx, sy, sz), col)

## A driver from the waist up: body, head, visor (or a skull's face in Skull mode).
static func _driver(w, st: SurfaceTool, x: float, y: float, z: float, col: Color, skull: bool, body: bool = true) -> void:
	if body:
		w.cyl(st, w.at(x, y, z), 0.34, 0.3, 0.62, Color("f1f1f1"), 7)
	w.ball(st, w.at(x, y + 0.95, z), 0.38, Color("efe8d2") if skull else col.lightened(0.1), 8, 5)
	if skull:
		for sx in [-1.0, 1.0]:
			_b(w, st, x + sx * 0.15, y + 1.0, z - 0.35, 0.16, 0.16, 0.1, Color("0a0a0a"))
		_b(w, st, x, y + 0.82, z - 0.37, 0.24, 0.07, 0.1, Color("0a0a0a"))
	else:
		_b(w, st, x, y + 0.98, z - 0.29, 0.52, 0.2, 0.28, GLASS)

## Builds vehicle `id` into `st` (lit parts) and `glow` (parts that shine). Returns
## {"wheels": [Vector3(x, radius, z)...] (the first two steer), "flames": [Vector3...],
## "hover": bool, "shadow": Vector2}.
static func build(w, st: SurfaceTool, glow: SurfaceTool, id: String, col: Color, skull: bool) -> Dictionary:
	var wheels: Array = [Vector3(-0.85, 0.42, -1.0), Vector3(0.85, 0.42, -1.0), Vector3(-0.88, 0.42, 0.95), Vector3(0.88, 0.42, 0.95)]
	var flames: Array = [Vector3(-0.3, 0.75, 1.6), Vector3(0.3, 0.75, 1.6)]
	var hover := false
	var shadow := Vector2(2.2, 3.2)
	var light := col.lightened(0.25)
	var shade := col.darkened(0.2)
	match id:
		"buggy":
			_b(w, st, 0, 0.6, 0, 1.4, 0.3, 2.7, col)
			_b(w, st, 0, 0.75, -1.2, 1.2, 0.3, 0.5, shade)
			_b(w, st, 0, 0.5, -1.6, 1.7, 0.14, 0.14, CHROME)
			for sx in [-1.0, 1.0]:
				for sz in [-0.5, 0.9]:
					_b(w, st, sx * 0.68, 1.35, sz, 0.1, 1.3, 0.1, DARK)
				_b(w, st, sx * 0.68, 2.0, 0.2, 0.1, 0.1, 1.5, DARK)
				w.ball(glow, w.at(sx * 0.4, 2.15, -0.5), 0.16, Color("fff2b0"), 6, 3)
			_b(w, st, 0, 2.0, -0.5, 1.46, 0.1, 0.1, DARK)
			_b(w, st, 0, 2.0, 0.9, 1.46, 0.1, 0.1, DARK)
			_b(w, st, 0, 0.95, 1.15, 1.0, 0.5, 0.6, Color("8a8f99"))
			_b(w, st, 0, 1.0, 0.55, 0.8, 0.8, 0.15, DARK)
			_driver(w, st, 0, 0.75, 0.2, col, skull)
			wheels = [Vector3(-0.95, 0.5, -1.05), Vector3(0.95, 0.5, -1.05), Vector3(-0.98, 0.55, 1.0), Vector3(0.98, 0.55, 1.0)]
		"pickup":
			_b(w, st, 0, 0.75, 0, 1.6, 0.5, 3.4, col)
			_b(w, st, 0, 1.2, -1.15, 1.5, 0.4, 1.0, col)
			_b(w, st, 0, 1.45, -0.2, 1.5, 0.9, 1.0, col)
			_b(w, st, 0, 1.55, -0.72, 1.3, 0.55, 0.06, GLASS)
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.76, 1.55, -0.2, 0.05, 0.5, 0.7, GLASS)
				_b(w, st, sx * 0.76, 1.2, 1.05, 0.1, 0.45, 1.3, shade)
				w.ball(glow, w.at(sx * 0.5, 1.15, -1.68), 0.16, Color("fff2b0"), 6, 3)
			_b(w, st, 0, 1.2, 1.68, 1.5, 0.45, 0.1, shade)
			_b(w, st, 0, 1.02, 1.05, 1.4, 0.08, 1.2, DARK)
			_b(w, st, 0, 0.6, -1.72, 1.7, 0.25, 0.14, CHROME)
			_b(w, st, 0, 1.92, -0.2, 1.52, 0.06, 1.02, shade)
			wheels = [Vector3(-0.85, 0.46, -1.1), Vector3(0.85, 0.46, -1.1), Vector3(-0.85, 0.46, 1.05), Vector3(0.85, 0.46, 1.05)]
			flames = [Vector3(-0.4, 0.6, 1.75), Vector3(0.4, 0.6, 1.75)]
		"hotrod":
			_b(w, st, 0, 0.7, 0.1, 1.3, 0.35, 3.2, col)
			_b(w, st, 0, 1.0, -0.95, 0.9, 0.45, 1.5, col)
			_b(w, st, 0, 0.95, -1.74, 0.8, 0.5, 0.1, CHROME)
			_b(w, st, 0, 1.4, -0.9, 0.6, 0.4, 0.8, CHROME)
			for k in 3:
				w.cyl(st, w.at(0, 1.6, -1.15 + k * 0.25), 0.1, 0.13, 0.3, DARK, 6)
			_b(w, st, 0, 1.25, 0.75, 1.3, 0.9, 1.2, col)
			_b(w, st, 0, 1.4, 0.13, 1.1, 0.4, 0.06, GLASS)
			_b(w, st, 0, 1.75, 0.75, 1.36, 0.1, 1.3, shade)
			for sx in [-1.0, 1.0]:
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.6, 0.72, -0.9)), 0.09, 0.09, 2.2, CHROME, 6)
				w.ball(glow, w.at(sx * 0.62, 1.0, -1.7), 0.17, Color("fff2b0"), 6, 3)
				# flames painted down the side
				for k in 3:
					_b(w, st, sx * 0.66, 0.78, -0.4 + k * 0.45, 0.03, 0.2 - k * 0.05, 0.4, Color("ff9a2e") if k % 2 == 0 else Color("ffd23f"))
			wheels = [Vector3(-0.8, 0.34, -1.3), Vector3(0.8, 0.34, -1.3), Vector3(-0.95, 0.6, 1.0), Vector3(0.95, 0.6, 1.0)]
			flames = [Vector3(-0.6, 0.72, 1.4), Vector3(0.6, 0.72, 1.4)]
		"tractor":
			_b(w, st, 0, 1.05, -0.85, 0.8, 0.75, 1.5, col)
			_b(w, st, 0, 1.05, -1.62, 0.7, 0.6, 0.06, DARK)
			_b(w, st, 0, 0.75, 0.4, 0.9, 0.4, 1.6, shade)
			w.cyl(st, w.at(0.25, 1.4, -1.1), 0.09, 0.09, 1.3, DARK, 6)
			w.cyl(st, w.at(0.25, 2.7, -1.1), 0.13, 0.13, 0.12, DARK, 6)
			for sx in [-1.0, 1.0]:
				for sz in [-0.1, 1.1]:
					_b(w, st, sx * 0.6, 1.75, sz, 0.08, 1.7, 0.08, DARK)
				_b(w, st, sx * 0.95, 1.52, 0.7, 0.5, 0.1, 1.5, col)
				w.ball(glow, w.at(sx * 0.3, 1.25, -1.64), 0.12, Color("fff2b0"), 6, 3)
			_b(w, st, 0, 2.63, 0.5, 1.4, 0.1, 1.4, col)
			_b(w, st, 0, 1.1, 0.75, 0.8, 0.5, 0.15, DARK)
			_driver(w, st, 0, 0.95, 0.4, col, skull)
			wheels = [Vector3(-0.7, 0.4, -1.25), Vector3(0.7, 0.4, -1.25), Vector3(-0.95, 0.82, 0.7), Vector3(0.95, 0.82, 0.7)]
			flames = [Vector3(0.25, 2.8, -1.1)]
		"formula":
			_b(w, st, 0, 0.5, 0.1, 0.7, 0.3, 2.6, col)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.5, -1.2)), 0.26, 0.08, 0.9, col, 6)
			_b(w, st, 0, 0.3, -2.0, 1.9, 0.07, 0.45, shade)
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.95, 0.42, -2.0, 0.06, 0.3, 0.5, shade)
				_b(w, st, sx * 0.6, 0.5, 0.3, 0.5, 0.3, 1.2, light)
				_b(w, st, sx * 0.72, 1.05, 1.55, 0.06, 0.6, 0.5, shade)
			_b(w, st, 0, 1.3, 1.55, 1.5, 0.08, 0.45, col)
			_b(w, st, 0, 0.95, 0.75, 0.45, 0.6, 0.9, col)
			_b(w, st, 0, 1.1, 0.33, 0.3, 0.2, 0.06, DARK)
			_driver(w, st, 0, 0.0, 0.05, col, skull, false)
			wheels = [Vector3(-0.95, 0.4, -1.3), Vector3(0.95, 0.4, -1.3), Vector3(-0.98, 0.44, 1.1), Vector3(0.98, 0.44, 1.1)]
			flames = [Vector3(0, 0.55, 1.5)]
		"bus":
			_b(w, st, 0, 1.4, 0, 1.6, 1.9, 3.5, col)
			_b(w, st, 0, 2.38, 0, 1.5, 0.08, 3.3, light)
			_b(w, st, 0, 1.8, -1.76, 1.4, 0.7, 0.05, GLASS)
			_b(w, st, 0, 1.0, 0, 1.63, 0.14, 3.52, DARK)
			for sx in [-1.0, 1.0]:
				for k in 5:
					_b(w, st, sx * 0.81, 1.8, -1.25 + k * 0.62, 0.04, 0.6, 0.46, GLASS)
				w.ball(glow, w.at(sx * 0.55, 0.85, -1.77), 0.15, Color("fff2b0"), 6, 3)
				w.ball(glow, w.at(sx * 0.6, 2.2, -1.77), 0.1, Color("ff5a3a"), 5, 3)
			_b(w, st, 0, 0.55, -1.8, 1.7, 0.22, 0.12, CHROME)
			_b(w, st, 0.95, 1.6, -1.4, 0.3, 0.35, 0.05, Color("e23b2e"))
			wheels = [Vector3(-0.82, 0.42, -1.15), Vector3(0.82, 0.42, -1.15), Vector3(-0.82, 0.42, 1.1), Vector3(0.82, 0.42, 1.1)]
			flames = [Vector3(-0.5, 0.6, 1.8), Vector3(0.5, 0.6, 1.8)]
		"monster":
			_b(w, st, 0, 1.75, 0, 1.6, 0.5, 3.2, col)
			_b(w, st, 0, 2.3, 0.1, 1.5, 0.75, 1.5, col)
			_b(w, st, 0, 2.35, -0.67, 1.3, 0.5, 0.06, GLASS)
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.76, 2.35, 0.1, 0.05, 0.45, 1.1, GLASS)
				for sz in [-1.1, 1.1]:
					_b(w, st, sx * 0.55, 1.2, sz, 0.14, 0.9, 0.14, DARK)
				w.ball(glow, w.at(sx * 0.5, 1.8, -1.62), 0.16, Color("fff2b0"), 6, 3)
				for k in 3:
					_b(w, st, sx * 0.81, 1.75, -0.9 + k * 0.5, 0.03, 0.3 - k * 0.07, 0.45, Color("ff9a2e"))
			_b(w, st, 0, 0.95, -1.1, 1.9, 0.16, 0.16, DARK)
			_b(w, st, 0, 0.95, 1.1, 1.9, 0.16, 0.16, DARK)
			_b(w, st, 0, 1.45, -1.66, 1.7, 0.3, 0.14, CHROME)
			_b(w, st, 0, 2.95, 0.3, 1.2, 0.1, 0.3, DARK)
			for k in 4:
				w.ball(glow, w.at(k * 0.3 - 0.45, 3.05, 0.14), 0.1, Color("fff2b0"), 5, 3)
			wheels = [Vector3(-1.1, 0.9, -1.1), Vector3(1.1, 0.9, -1.1), Vector3(-1.1, 0.9, 1.1), Vector3(1.1, 0.9, 1.1)]
			flames = [Vector3(-0.5, 1.6, 1.65), Vector3(0.5, 1.6, 1.65)]
			shadow = Vector2(2.9, 3.8)
		"sofa":
			_b(w, st, 0, 0.75, 0, 2.0, 0.5, 1.7, col)
			_b(w, st, 0, 1.45, 0.75, 2.0, 1.0, 0.4, col)
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.92, 1.15, 0, 0.36, 0.5, 1.7, shade)
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.92, 1.42, -0.85)), 0.2, 0.2, 1.7, shade, 7)
				_b(w, st, sx * 0.42, 1.08, -0.1, 0.78, 0.18, 1.2, light)
				_b(w, st, sx * 0.42, 1.5, 0.5, 0.78, 0.7, 0.16, light)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0.45, 1.0, -0.7)), 0.04, 0.04, 0.8, DARK, 5)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -0.9 + PI / 2.0), Vector3(0.45, 1.48, -1.1)), 0.24, 0.24, 0.06, DARK, 8)
			_driver(w, st, 0.45, 1.15, 0.05, col, skull)
			# a cushion and the remote, left on the other seat
			w.box(st, Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.45, 1.3, 0.2)), Vector3(0.5, 0.2, 0.5), Color("ffd23f"))
			_b(w, st, -0.3, 1.2, -0.4, 0.12, 0.05, 0.3, DARK)
			wheels = [Vector3(-0.85, 0.28, -0.7), Vector3(0.85, 0.28, -0.7), Vector3(-0.85, 0.28, 0.75), Vector3(0.85, 0.28, 0.75)]
			flames = [Vector3(-0.5, 0.7, 1.0), Vector3(0.5, 0.7, 1.0)]
			shadow = Vector2(2.3, 2.2)
		"cart":
			# a wire basket: frames top and bottom, bars between, a coloured handle
			for y in [0.8, 1.75]:
				var wide := 1.3 if y > 1.0 else 1.1
				var long := 2.2 if y > 1.0 else 1.8
				for sx in [-1.0, 1.0]:
					_b(w, st, sx * wide / 2.0, y, 0, 0.07, 0.07, long, CHROME)
				for sz in [-1.0, 1.0]:
					_b(w, st, 0, y, sz * long / 2.0, wide, 0.07, 0.07, CHROME)
			for k in 7:
				var z := -0.95 + k * 0.32
				for sx in [-1.0, 1.0]:
					w.box(st, Transform3D(Basis(Vector3.FORWARD, sx * 0.1), Vector3(sx * 0.6, 1.28, z)), Vector3(0.04, 0.95, 0.04), CHROME)
			for k in 5:
				w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(k * 0.27 - 0.54, 1.28, -1.0)), Vector3(0.04, 0.95, 0.04), CHROME)
				_b(w, st, k * 0.27 - 0.54, 1.28, 1.0, 0.04, 0.95, 0.04, CHROME)
			_b(w, st, 0, 0.8, 0, 1.05, 0.05, 1.75, Color("8a8f99"))
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.55, 0.55, 0, 0.07, 0.45, 0.07, CHROME)
				_b(w, st, sx * 0.6, 1.95, 1.3, 0.07, 0.07, 0.6, CHROME)
			_b(w, st, 0, 1.95, 1.6, 1.4, 0.14, 0.14, col)
			_b(w, st, 0, 1.75, -1.12, 1.34, 0.12, 0.06, col)
			_driver(w, st, 0, 0.85, 0.2, col, skull)
			# the shopping
			_b(w, st, -0.3, 1.1, -0.6, 0.4, 0.55, 0.3, Color("c9a35a"))
			w.cyl(st, w.at(0.3, 0.85, -0.6), 0.16, 0.16, 0.5, Color("e23b2e"), 7)
			w.ball(st, w.at(0.05, 1.0, -0.25), 0.2, Color("ff9a2e"), 6, 4)
			wheels = [Vector3(-0.55, 0.22, -0.8), Vector3(0.55, 0.22, -0.8), Vector3(-0.55, 0.22, 0.8), Vector3(0.55, 0.22, 0.8)]
			flames = [Vector3(-0.3, 0.6, 1.2), Vector3(0.3, 0.6, 1.2)]
			shadow = Vector2(1.6, 2.6)
		"bathtub":
			_b(w, st, 0, 0.95, 0, 1.4, 0.8, 2.6, col)
			_b(w, st, 0, 1.38, 0, 1.6, 0.1, 2.8, light)
			_b(w, st, 0, 1.42, 0, 1.3, 0.06, 2.5, Color("7fd6ff"))
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.8, 0.6)), Vector3(0, 0.95, -1.3)), 0.7, col, 8, 5)
			w.cyl(st, w.at(0, 1.4, 1.2), 0.07, 0.07, 0.6, CHROME, 6)
			_b(w, st, 0, 2.0, 1.05, 0.1, 0.1, 0.4, CHROME)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(sx * 0.3, 1.6, 1.25), 0.11, CHROME, 5, 3)
			for k in 7:
				w.ball(st, w.at(sin(k * 2.3) * 0.5, 1.5 + (k % 2) * 0.12, -0.9 + k * 0.22), 0.16 + 0.05 * (k % 3), Color("ffffff"), 6, 4)
			_driver(w, st, 0, 1.05, 0.3, col, skull, false)
			# a little duck floats in front
			w.ball(st, w.at(0.35, 1.55, -0.7), 0.17, Color("ffd23f"), 6, 4)
			w.ball(st, w.at(0.35, 1.75, -0.8), 0.11, Color("ffd23f"), 6, 4)
			_b(w, st, 0.35, 1.74, -0.92, 0.08, 0.04, 0.1, Color("ff7a1a"))
			wheels = [Vector3(-0.65, 0.3, -0.95), Vector3(0.65, 0.3, -0.95), Vector3(-0.65, 0.3, 0.95), Vector3(0.65, 0.3, 0.95)]
			flames = [Vector3(-0.3, 0.8, 1.4), Vector3(0.3, 0.8, 1.4)]
			shadow = Vector2(1.9, 3.0)
		"duck":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.8, 1.45)), Vector3(0, 1.15, 0.1)), 1.0, col, 10, 6)
			w.ball(st, w.at(0, 2.2, -0.8), 0.62, col, 10, 6)
			_b(w, st, 0, 2.1, -1.45, 0.5, 0.12, 0.5, Color("ff7a1a"))
			_b(w, st, 0, 2.0, -1.4, 0.42, 0.1, 0.4, Color("e0600a"))
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(sx * 0.3, 2.4, -1.28), 0.1, Color("0a0a0a"), 6, 4)
				w.ball(st, Transform3D(Basis.from_scale(Vector3(0.25, 0.6, 1.0)), Vector3(sx * 0.95, 1.3, 0.2)), 0.7, shade, 7, 4)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, 1.5, 1.2)), 0.45, 0.0, 0.9, col, 6)
			wheels = [Vector3(-0.7, 0.3, -0.8), Vector3(0.7, 0.3, -0.8), Vector3(-0.7, 0.3, 0.9), Vector3(0.7, 0.3, 0.9)]
			flames = [Vector3(0, 0.9, 1.6)]
			shadow = Vector2(2.0, 3.0)
		"tank":
			_b(w, st, 0, 0.85, 0, 1.3, 0.5, 3.0, col)
			w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.85, -1.55)), Vector3(1.3, 0.5, 0.5), shade)
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.85, 0.5, 0, 0.5, 0.75, 3.3, DARK)
				_b(w, st, sx * 0.85, 0.92, 0, 0.56, 0.1, 3.4, shade)
			_b(w, st, 0, 1.35, 0.15, 1.1, 0.5, 1.3, col)
			_b(w, st, 0, 1.63, 0.15, 0.9, 0.08, 1.1, light)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 1.35, -0.5)), 0.13, 0.13, 1.6, DARK, 7)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 1.35, -2.0)), 0.18, 0.18, 0.25, DARK, 7)
			w.cyl(st, w.at(0.3, 1.67, 0.4), 0.28, 0.28, 0.1, DARK, 8)
			w.cyl(st, w.at(-0.4, 1.6, 0.6), 0.02, 0.02, 1.3, DARK, 4)
			w.ball(glow, w.at(-0.4, 2.92, 0.6), 0.07, Color("ff5a3a"), 5, 3)
			_b(w, st, 0, 1.12, 1.1, 0.7, 0.06, 0.5, DARK)   # the engine grille
			wheels = [Vector3(-0.85, 0.34, -1.2), Vector3(0.85, 0.34, -1.2), Vector3(-0.85, 0.34, 1.2), Vector3(0.85, 0.34, 1.2)]
			flames = [Vector3(-0.4, 0.8, 1.6), Vector3(0.4, 0.8, 1.6)]
			shadow = Vector2(2.4, 3.5)
		"rocket":
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 1.0, 1.4)), 0.62, 0.62, 2.4, Color("f1f1f1"), 10)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 1.0, -1.0)), 0.62, 0.0, 1.0, col, 10)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 1.0, 0.3)), 0.64, 0.64, 0.3, col, 10)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.0, 1.4)), 0.5, 0.36, 0.35, DARK, 8)
			for k in 3:
				var b := Basis(Vector3.BACK, k * TAU / 3.0)
				w.box(st, Transform3D(b, Vector3(0, 1.0, 1.15) + b * Vector3(0, 0.95, 0)), Vector3(0.1, 0.9, 0.8), col)
			w.ball(st, w.at(0, 1.45, -0.4), 0.32, Color("7fd6ff"), 8, 5)
			w.cyl(st, w.at(0, 1.45, -0.4), 0.36, 0.36, 0.08, CHROME, 8)
			_driver(w, st, 0, 0.75, -0.4, col, skull, false)
			wheels = [Vector3(-0.6, 0.3, -0.7), Vector3(0.6, 0.3, -0.7), Vector3(-0.6, 0.3, 0.9), Vector3(0.6, 0.3, 0.9)]
			flames = [Vector3(0, 1.0, 1.8), Vector3(0.18, 1.1, 1.8), Vector3(-0.18, 0.9, 1.8)]
			shadow = Vector2(1.8, 3.4)
		"coffin":
			var wood := col.darkened(0.35)
			_b(w, st, 0, 0.8, -0.3, 1.4, 0.6, 1.2, wood)
			_b(w, st, 0, 0.8, -1.25, 1.0, 0.6, 0.8, wood)
			_b(w, st, 0, 0.8, 0.95, 0.95, 0.6, 1.5, wood)
			_b(w, st, 0, 1.14, 0.95, 1.0, 0.1, 1.55, col)
			_b(w, st, 0, 1.14, -1.25, 1.05, 0.1, 0.85, col)
			# the lid stands open behind the driver
			w.box(st, Transform3D(Basis(Vector3.RIGHT, -1.2), Vector3(0, 1.75, 0.45)), Vector3(1.4, 0.1, 1.3), col)
			_b(w, st, 0, 1.22, 1.0, 0.14, 0.05, 1.0, Color("efe8d2"))
			_b(w, st, 0, 1.22, 0.75, 0.6, 0.05, 0.14, Color("efe8d2"))
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.72, 0.8, 0.2, 0.06, 0.1, 0.9, Color("f5c518"))
				w.cyl(st, w.at(sx * 0.5, 1.1, -1.5), 0.03, 0.03, 0.7, DARK, 4)
				w.ball(glow, w.at(sx * 0.5, 1.9, -1.5), 0.14, Color("39ff14"), 6, 4)
			_driver(w, st, 0, 0.7, -0.3, col, true)
			wheels = [Vector3(-0.8, 0.42, -1.1), Vector3(0.8, 0.42, -1.1), Vector3(-0.72, 0.46, 1.1), Vector3(0.72, 0.46, 1.1)]
			flames = [Vector3(-0.25, 0.8, 1.75), Vector3(0.25, 0.8, 1.75)]
		"saucer":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.26, 1.0)), Vector3(0, 0.95, 0)), 1.4, col, 14, 6)
			w.cyl(st, w.at(0, 0.88, 0), 1.45, 1.45, 0.14, CHROME, 14)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.85, 1.0)), Vector3(0, 1.3, 0)), 0.78, Color("9fe6ff"), 10, 6)
			_driver(w, st, 0, 0.45, 0, col, skull, false)
			for k in 10:
				var b := Basis(Vector3.UP, k * TAU / 10.0)
				w.ball(glow, Transform3D(Basis.IDENTITY, b * Vector3(1.22, 1.07, 0)), 0.12, Color("ffd23f") if k % 2 == 0 else Color("6bffb0"), 5, 3)
			w.cyl(glow, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.72, 0)), 0.8, 0.45, 0.25, Color("6bffb0"), 10)
			w.cyl(st, w.at(0, 2.05, 0), 0.02, 0.02, 0.5, CHROME, 4)
			w.ball(glow, w.at(0, 2.6, 0), 0.09, Color("ff5a3a"), 5, 3)
			wheels = []
			flames = [Vector3(0, 0.6, 0.9)]
			hover = true
			shadow = Vector2(2.6, 2.6)
		_:
			# the kart every driver starts with
			_b(w, st, 0, 0.45, 0, 1.3, 0.3, 2.3, col)
			_b(w, st, 0, 0.42, -1.3, 0.8, 0.22, 0.7, col.darkened(0.15))
			_b(w, st, 0, 0.32, -1.68, 1.5, 0.14, 0.16, CHROME)
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.85, 0.42, 0.1, 0.4, 0.26, 1.1, light)
				_b(w, st, sx * 0.3, 0.75, 1.3, 0.16, 0.16, 0.4, DARK)
				_b(w, st, sx * 0.5, 1.0, 1.15, 0.08, 0.5, 0.08, DARK)
			_b(w, st, 0, 0.85, 0.6, 0.8, 0.8, 0.15, DARK)
			_b(w, st, 0, 0.7, 0.98, 0.9, 0.45, 0.5, Color("8a8f99"))
			_b(w, st, 0, 1.3, 1.2, 1.7, 0.08, 0.45, col)
			_driver(w, st, 0, 0.6, 0.15, col, skull)
			wheels = [Vector3(-0.82, 0.38, -0.95), Vector3(0.82, 0.38, -0.95), Vector3(-0.88, 0.42, 0.9), Vector3(0.88, 0.42, 0.9)]
			flames = [Vector3(-0.3, 0.75, 1.5), Vector3(0.3, 0.75, 1.5)]
			shadow = Vector2(2.2, 3.0)
	return {"wheels": wheels, "flames": flames, "hover": hover, "shadow": shadow}

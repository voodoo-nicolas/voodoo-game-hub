extends RefCounted

## Road Rage: the paints and the vehicles of the Garage. Every vehicle is looks only: all sixteen
## drive exactly alike (the race engine never sees which one a kart wears). Bodies are built in
## code from rounded boxes, tubes and balls with the world's helpers (road_rage_world.gd), front
## towards -z, inside a kart's footprint (about 2 m wide, 3.6 m long) so nothing changes on the road.
## Look pass 2026-12-25: every box has rounded edges (`_b` -> the world's rbox), the kart and the
## driver were rebuilt (nose cone, pods, seat, engine, steering wheel; helmet, visor, arms).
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
	# earned, never sold (2026-12-26): see road_rage_unlocks.gd for what "need" means
	{"id": "chariot", "name": "Chariot", "need": {"cup": "heritage"}},
	{"id": "shark", "name": "Shark", "need": {"cup": "longhaul"}},
	{"id": "dragon", "name": "Dragon", "need": {"cup": "champion"}},
	{"id": "throne", "name": "Royal Throne", "need": {"cup": "crown"}},
]

const DARK := Color("2b2b33")
const CHROME := Color("c9ced6")
const GLASS := Color("14203a")
const GOLD := Color("f2b61c")

static func index_of(id: String) -> int:
	for i in CARS.size():
		if str(CARS[i].id) == id:
			return i
	return 0

static func paint(i: int) -> Color:
	return PAINTS[posmod(i, PAINTS.size())]

static func _b(w, st: SurfaceTool, x: float, y: float, z: float, sx: float, sy: float, sz: float, col: Color) -> void:
	# w.box(st, w.at(x, y, z), Vector3(sx, sy, sz), col)   (sharp boxes, before the look pass)
	w.rbox(st, w.at(x, y, z), Vector3(sx, sy, sz), col, clampf(minf(sx, minf(sy, sz)) * 0.24, 0.012, 0.16))

## A driver from the waist up: a white race suit with pads in the vehicle's paint, arms reaching
## for the wheel, a helmet in the paint with a dark visor and a white stripe (or a skull's bare
## head in Skull mode). `y` = the seat; the head sits about 1 m above it. `body` false = head only
## (the rest is inside the vehicle); `arms` false = hands out of sight.
## (Before the look pass: a white tube, a ball, a dark block for a visor.)
const SUITS := {"robot": Color("9aa3b2"), "panda": Color("1d1d24"), "alien": Color("3a2a6a"), "pirate": Color("8a2020"), "knight": Color("aab2c0"),
	"astronaut": Color("f4f4f4"), "ninja": Color("16161f"), "king": Color("7a1230")}

## Who sits in it (road_rage_unlocks.gd RACERS); set by build() for the _driver() calls it makes.
static var _who := "racer"

static func _driver(w, st: SurfaceTool, x: float, y: float, z: float, col: Color, skull: bool, body: bool = true, arms: bool = true) -> void:
	skull = skull or _who == "skeleton"
	var suit := Color("f1f1f1") if not skull else Color("2a2233")
	if not skull and SUITS.has(_who):
		suit = SUITS[_who]
	if body:
		w.rbox(st, w.at(x, y + 0.34, z + 0.04), Vector3(0.6, 0.72, 0.42), suit, 0.17)
		w.rbox(st, w.at(x, y + 0.46, z - 0.165), Vector3(0.34, 0.26, 0.05), col, 0.02)
		w.cyl(st, w.at(x, y + 0.68, z + 0.02), 0.13, 0.13, 0.14, DARK, 8)
		for sx in [-1.0, 1.0]:
			w.ball(st, w.at(x + sx * 0.33, y + 0.6, z + 0.03), 0.17, col, 6, 4)
			if arms:
				var elbow := Vector3(x + sx * 0.45, y + 0.3, z - 0.28)
				var hand := Vector3(x + sx * 0.22, y + 0.44, z - 0.6)
				w.rod(st, Vector3(x + sx * 0.36, y + 0.56, z), elbow, 0.1, suit, 6, 0.09)
				w.rod(st, elbow, hand, 0.09, suit, 6, 0.08)
				w.ball(st, w.at(elbow.x, elbow.y, elbow.z), 0.1, suit, 5, 3)
				w.ball(st, w.at(hand.x, hand.y, hand.z), 0.12, DARK, 6, 4)
	var hc := Vector3(x, y + 1.02, z)
	if skull:
		var bone := Color("efe8d2")
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.08)), hc), 0.38, bone, 10, 6)
		w.rbox(st, w.at(x, y + 0.76, z - 0.16), Vector3(0.4, 0.22, 0.34), bone.darkened(0.06), 0.07)
		for sx in [-1.0, 1.0]:
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.15, 0.6)), hc + Vector3(sx * 0.15, 0.03, -0.35)), 0.11, Color("0a0a0a"), 6, 4)
		w.rbox(st, w.at(x, y + 0.9, z - 0.4), Vector3(0.07, 0.1, 0.05), Color("0a0a0a"), 0.02)
		for k in 4:   # teeth: dark gaps in the jaw
			_b(w, st, x - 0.12 + k * 0.08, y + 0.74, z - 0.335, 0.015, 0.12, 0.02, Color("0a0a0a"))
	elif _who != "racer":
		_head(w, st, hc, col, suit)
	else:
		var helmet := col.lightened(0.06)
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.96, 1.08)), hc), 0.38, helmet, 12, 7)
		# the visor wraps the front; the stripe runs over the top from brow to neck; a chin bar under it
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.5, 0.9)), hc + Vector3(0, 0.04, -0.14)), 0.345, GLASS, 10, 5)
		w.ball(st, Transform3D(Basis.from_scale(Vector3(0.22, 0.975, 1.09)), hc + Vector3(0, 0.012, 0)), 0.385, Color("ffffff"), 8, 7)
		w.rbox(st, w.at(x, y + 0.84, z - 0.3), Vector3(0.42, 0.14, 0.2), helmet.darkened(0.2), 0.06)

## The head of a racer who is not in a helmet; `h` = its middle, it looks towards -z.
static func _head(w, st: SurfaceTool, h: Vector3, col: Color, suit: Color) -> void:
	var skin := Color("e9b98a")
	var ink := Color("0c0c12")
	match _who:
		"robot":
			w.rbox(st, w.at(h.x, h.y, h.z), Vector3(0.66, 0.58, 0.6), Color("b9c2d0"), 0.1)
			w.rbox(st, w.at(h.x, h.y + 0.04, h.z - 0.3), Vector3(0.52, 0.26, 0.06), ink, 0.03)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.05, h.z - 0.33), 0.07, Color("4ff0ff"), 8, 4)
				w.cyl(st, Transform3D(Basis(Vector3.FORWARD, sx * PI / 2.0), Vector3(h.x + sx * 0.33, h.y, h.z)), 0.1, 0.1, 0.08, col, 8)
			w.rbox(st, w.at(h.x, h.y - 0.17, h.z - 0.31), Vector3(0.3, 0.06, 0.03), ink, 0.012)
			w.cyl(st, w.at(h.x, h.y + 0.28, h.z), 0.025, 0.025, 0.24, DARK, 5)
			w.ball(st, w.at(h.x, h.y + 0.56, h.z), 0.08, Color("ff4a3a"), 7, 4)
		"panda":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.08, 0.98, 1.0)), h), 0.39, Color("f6f6f2"), 12, 7)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.29, h.y + 0.3, h.z), 0.14, ink, 8, 5)
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * 0.5).scaled(Vector3(0.75, 1.0, 0.5)), h + Vector3(sx * 0.16, 0.06, -0.33)), 0.13, ink, 8, 5)
				w.ball(st, w.at(h.x + sx * 0.15, h.y + 0.08, h.z - 0.4), 0.035, Color.WHITE, 6, 3)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.2, 0.8, 0.8)), h + Vector3(0, -0.13, -0.34)), 0.13, Color("ffffff"), 8, 5)
			w.ball(st, w.at(h.x, h.y - 0.08, h.z - 0.45), 0.05, ink, 6, 4)
		"alien":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.05, 1.15, 1.0)), h + Vector3(0, 0.08, 0)), 0.38, Color("7fe04a"), 12, 7)
			for sx in [-1.0, 1.0]:
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * -0.5).scaled(Vector3(0.7, 1.15, 0.5)), h + Vector3(sx * 0.16, 0.06, -0.32)), 0.15, ink, 9, 5)
				w.ball(st, w.at(h.x + sx * 0.12, h.y + 0.13, h.z - 0.39), 0.035, Color.WHITE, 6, 3)
				w.rod(st, h + Vector3(sx * 0.12, 0.45, 0), h + Vector3(sx * 0.26, 0.78, 0), 0.025, Color("5ab032"), 5)
				w.ball(st, w.at(h.x + sx * 0.26, h.y + 0.8, h.z), 0.07, Color("ff6bd0"), 7, 4)
		"pirate":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.94, 1.0, 0.96)), h), 0.36, skin, 12, 7)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 0.75, 0.8)), h + Vector3(0, -0.2, -0.1)), 0.31, Color("4a2a16"), 9, 5)   # beard
			w.ball(st, w.at(h.x - 0.13, h.y + 0.05, h.z - 0.33), 0.05, ink, 6, 4)
			w.rbox(st, w.at(h.x + 0.14, h.y + 0.05, h.z - 0.33), Vector3(0.17, 0.14, 0.05), ink, 0.02)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.7, 1.0)), h + Vector3(0, 0.22, 0.02)), 0.38, Color("23232e"), 10, 5)
			for sx in [-1.0, 1.0]:      # the brim, turned up in front
				w.box(st, Transform3D(Basis(Vector3.UP, sx * 0.55) * Basis(Vector3.RIGHT, -0.35), h + Vector3(sx * 0.25, 0.32, -0.22)), Vector3(0.62, 0.34, 0.07), Color("23232e"))
			w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.1), h + Vector3(0, 0.3, 0.38)), Vector3(0.8, 0.3, 0.07), Color("23232e"))
			w.ball(st, w.at(h.x, h.y + 0.34, h.z - 0.4), 0.08, Color("f4f0e0"), 7, 4)
		"knight":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.1, 1.0)), h), 0.38, Color("c3cad6"), 12, 7)
			w.rbox(st, w.at(h.x, h.y - 0.1, h.z - 0.24), Vector3(0.5, 0.36, 0.3), Color("aab2c0"), 0.09)
			w.rbox(st, w.at(h.x, h.y + 0.09, h.z - 0.36), Vector3(0.48, 0.07, 0.08), ink, 0.02)
			for k in 3:
				w.rbox(st, w.at(h.x - 0.1 + k * 0.1, h.y - 0.13, h.z - 0.4), Vector3(0.03, 0.15, 0.03), ink, 0.01)
			for k in 5:                  # the plume
				w.ball(st, w.at(h.x, h.y + 0.44 - k * 0.035 * k, h.z - 0.12 + k * 0.13), 0.14 - 0.012 * k, col, 7, 4)
		"astronaut":
			w.ball(st, w.at(h.x, h.y + 0.02, h.z), 0.45, Color("f4f6fa"), 14, 8)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 0.8, 0.8)), h + Vector3(0, 0.03, -0.17)), 0.37, Color("d98a1a"), 12, 7)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.5, 0.25, 0.3)), h + Vector3(-0.1, 0.17, -0.42)), 0.13, Color("fff0c0"), 7, 4)
			for sx in [-1.0, 1.0]:
				w.rbox(st, w.at(h.x + sx * 0.44, h.y, h.z), Vector3(0.1, 0.24, 0.24), col, 0.04)
			w.rbox(st, w.at(h.x, h.y - 0.6, h.z + 0.32), Vector3(0.6, 0.66, 0.2), Color("dfe4ec"), 0.07)
		"ninja":
			w.ball(st, h_at(h), 0.38, Color("1b1b27"), 12, 7)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.92, 0.32, 0.7)), h + Vector3(0, 0.05, -0.14)), 0.37, skin, 10, 5)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.05, h.z - 0.39), 0.045, ink, 6, 4)
			w.ring(st, w.at(h.x, h.y + 0.19, h.z), 0.35, 0.06, col, 16, 5)
			for sx in [-1.0, 1.0]:       # the ends of the band fly behind
				w.box(st, Transform3D(Basis(Vector3.UP, sx * 0.3) * Basis(Vector3.RIGHT, 0.25), h + Vector3(sx * 0.1, 0.13, 0.6)), Vector3(0.1, 0.025, 0.5), col)
		"king":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 0.96)), h), 0.36, skin, 12, 7)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.9, 0.8)), h + Vector3(0, -0.21, -0.1)), 0.31, Color("f0eee8"), 9, 5)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.05, h.z - 0.33), 0.045, ink, 6, 4)
			w.cyl(st, w.at(h.x, h.y + 0.17, h.z), 0.34, 0.38, 0.2, GOLD, 14)
			for k in 7:
				var a := TAU * k / 7.0
				w.cyl(st, w.at(h.x + cos(a) * 0.35, h.y + 0.35, h.z + sin(a) * 0.35), 0.09, 0.0, 0.24, GOLD, 5)
				w.ball(st, w.at(h.x + cos(a) * 0.35, h.y + 0.6, h.z + sin(a) * 0.35), 0.045, Color("e23b2e") if k % 2 == 0 else Color("3aa0ff"), 5, 3)
			w.ball(st, w.at(h.x, h.y + 0.34, h.z), 0.27, Color("8a1530"), 9, 5)

static func h_at(h: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, h)

## Builds vehicle `id` into `st` (lit parts) and `glow` (parts that shine). Returns
## {"wheels": [Vector3(x, radius, z)...] (the first two steer), "flames": [Vector3...],
## "hover": bool, "shadow": Vector2}.
static func build(w, st: SurfaceTool, glow: SurfaceTool, id: String, col: Color, skull: bool, who: String = "racer") -> Dictionary:
	_who = who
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
		"chariot":
			# a racing chariot: a curved front with a gold rim, a shaft, two bronze horse heads that pull it
			for k in 9:
				var a := -PI * 0.5 + PI * k / 8.0
				var b := Basis(Vector3.UP, -a)
				w.rbox(st, Transform3D(b, Vector3(sin(a) * 0.78, 1.0, 0.35 - cos(a) * 0.95)), Vector3(0.36, 1.0, 0.1), col if k % 2 == 0 else light, 0.04)
				w.rbox(st, Transform3D(b, Vector3(sin(a) * 0.8, 1.53, 0.35 - cos(a) * 0.97)), Vector3(0.38, 0.1, 0.16), GOLD, 0.04)
				w.rbox(st, Transform3D(b, Vector3(sin(a) * 0.8, 0.55, 0.35 - cos(a) * 0.97)), Vector3(0.38, 0.08, 0.14), GOLD, 0.03)
			_b(w, st, 0, 0.5, 0.75, 1.5, 0.14, 1.5, Color("6a4526"))
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(0, 1.05, -0.66)), 0.24, GOLD, 12, 6)
			w.rod(st, Vector3(0, 0.6, -0.5), Vector3(0, 0.75, -1.5), 0.07, Color("6a4526"), 6)
			w.rod(st, Vector3(-0.5, 0.78, -1.45), Vector3(0.5, 0.78, -1.45), 0.05, GOLD, 6)
			for sx in [-1.0, 1.0]:
				var bronze := Color("b5722e")
				w.rod(st, Vector3(sx * 0.42, 0.62, -1.1), Vector3(sx * 0.42, 1.3, -1.6), 0.2, bronze, 9, 0.14)
				w.ball(st, Transform3D(Basis(Vector3.RIGHT, -0.55).scaled(Vector3(0.62, 0.7, 1.35)), Vector3(sx * 0.42, 1.36, -1.78)), 0.22, bronze.lightened(0.08), 9, 5)
				for e in [-1.0, 1.0]:
					w.cyl(st, w.at(sx * 0.42 + e * 0.08, 1.48, -1.58), 0.05, 0.0, 0.18, bronze, 5)
				for k in 4:
					w.ball(st, w.at(sx * 0.42, 1.42 - k * 0.18, -1.42 + k * 0.13), 0.09, col, 6, 4)
			_driver(w, st, 0, 0.75, 0.55, col, skull)
			wheels = [Vector3(-0.55, 0.3, -1.25), Vector3(0.55, 0.3, -1.25), Vector3(-0.98, 0.62, 0.65), Vector3(0.98, 0.62, 0.65)]
			flames = [Vector3(-0.4, 0.55, 1.5), Vector3(0.4, 0.55, 1.5)]
		"shark":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.62, 0.6, 1.65)), Vector3(0, 0.95, -0.1)), 1.1, col, 16, 9)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.56, 0.42, 1.5)), Vector3(0, 0.76, -0.14)), 1.1, Color("eef2f6"), 14, 7)
			w.box(st, Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 1.75, 0.75)), Vector3(0.12, 0.95, 0.6), shade)       # back fin
			w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0, 1.45, 1.85)), Vector3(0.12, 1.05, 0.42), shade)       # the tail
			w.box(st, Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 0.75, 1.75)), Vector3(0.12, 0.7, 0.36), shade)
			for sx in [-1.0, 1.0]:
				w.box(st, Transform3D(Basis(Vector3.BACK, sx * -0.35) * Basis(Vector3.UP, sx * 0.5), Vector3(sx * 0.95, 0.72, -0.1)), Vector3(0.95, 0.1, 0.5), shade)
				w.ball(st, w.at(sx * 0.5, 1.12, -1.15), 0.13, Color("ffffff"), 8, 5)
				w.ball(st, w.at(sx * 0.57, 1.13, -1.21), 0.075, Color("0a0a0a"), 7, 4)
				for k in 3:
					w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(sx * 0.665, 0.98, -0.62 + k * 0.17)), Vector3(0.03, 0.34, 0.05), shade)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 0.34, 0.7)), Vector3(0, 0.68, -1.45)), 0.42, Color("7a1020"), 10, 5)
			for k in 9:
				var a := -1.1 + 2.2 * k / 8.0
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(sin(a) * 0.38, 0.84, -1.42 - cos(a) * 0.3)), 0.055, 0.0, 0.17, Color.WHITE, 4)
				w.cyl(st, w.at(sin(a) * 0.36, 0.52, -1.4 - cos(a) * 0.28), 0.05, 0.0, 0.14, Color.WHITE, 4)
			_driver(w, st, 0, 0.92, 0.1, col, skull, false)
			wheels = [Vector3(-0.72, 0.34, -0.95), Vector3(0.72, 0.34, -0.95), Vector3(-0.72, 0.36, 0.95), Vector3(0.72, 0.36, 0.95)]
			flames = [Vector3(-0.2, 0.9, 1.6), Vector3(0.2, 0.9, 1.6)]
			shadow = Vector2(2.2, 3.6)
		"dragon":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.75, 0.62, 1.45)), Vector3(0, 0.9, 0.25)), 1.0, col, 14, 8)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.6, 0.45, 1.3)), Vector3(0, 0.7, 0.2)), 1.0, Color("f0d48a"), 12, 6)
			var neck := [Vector3(0, 1.1, -0.75), Vector3(0, 1.5, -1.05), Vector3(0, 1.82, -1.2)]
			for k in 2:
				w.rod(st, neck[k], neck[k + 1], 0.33 - k * 0.05, col, 10, 0.27 - k * 0.03)
			w.rbox(st, w.at(0, 1.98, -1.42), Vector3(0.52, 0.42, 0.62), col, 0.14)
			w.rbox(st, w.at(0, 1.9, -1.82), Vector3(0.38, 0.26, 0.42), light, 0.1)
			w.ball(glow, w.at(0, 1.78, -2.02), 0.1, Color("ff8a1a"), 7, 4)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(sx * 0.21, 2.12, -1.62), 0.1, Color("ffe14a"), 7, 4)
				w.ball(st, w.at(sx * 0.24, 2.12, -1.69), 0.05, Color("0a0a0a"), 6, 3)
				w.ball(st, w.at(sx * 0.1, 2.02, -2.0), 0.035, DARK, 5, 3)
				w.rod(st, Vector3(sx * 0.17, 2.15, -1.28), Vector3(sx * 0.32, 2.55, -0.98), 0.07, Color("f0e6d0"), 6, 0.01)
				# the wings, half open
				for k in 3:
					var tip := Vector3(sx * (1.42 - k * 0.12), 1.95 - k * 0.42, 0.55 + k * 0.42)
					w.rod(st, Vector3(sx * 0.55, 1.2, 0.1), tip, 0.06, shade, 5, 0.025)
					if k < 2:
						var nxt := Vector3(sx * (1.42 - (k + 1) * 0.12), 1.95 - (k + 1) * 0.42, 0.55 + (k + 1) * 0.42)
						for q in [[Vector3(sx * 0.55, 1.2, 0.1), tip, nxt]]:
							for v in q:
								st.set_color(Color("ff9a3a").darkened(0.12 * k))
								st.set_normal(Vector3(sx * -0.5, 0.8, 0.2).normalized())
								st.add_vertex(v)
			for k in 6:      # spikes down its back
				w.cyl(st, w.at(0, 1.44 - 0.04 * k * k * 0.4, -0.45 + k * 0.36 + (0.5 if k > 0 else 0.0)), 0.1, 0.0, 0.3, Color("ffd23f"), 4)
			w.rod(st, Vector3(0, 0.95, 1.4), Vector3(0, 1.05, 2.1), 0.26, col, 9, 0.1)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.3), Vector3(0, 1.06, 2.05)), 0.2, 0.0, 0.4, Color("ffd23f"), 4)
			_driver(w, st, 0, 1.0, -0.05, col, skull)
			wheels = [Vector3(-0.78, 0.38, -0.8), Vector3(0.78, 0.38, -0.8), Vector3(-0.82, 0.42, 1.0), Vector3(0.82, 0.42, 1.0)]
			flames = [Vector3(-0.3, 0.7, 1.6), Vector3(0.3, 0.7, 1.6)]
			shadow = Vector2(2.6, 3.8)
		"throne":
			w.rbox(st, w.at(0, 0.45, 0.1), Vector3(1.8, 0.26, 2.6), Color("7a1230"), 0.08)
			_b(w, st, 0, 0.6, 0.1, 1.9, 0.08, 2.7, GOLD)
			w.rbox(st, w.at(0, 0.9, 0.5), Vector3(1.3, 0.55, 1.1), GOLD, 0.08)
			w.rbox(st, w.at(0, 1.2, 0.45), Vector3(1.05, 0.16, 0.95), col, 0.07)
			w.rbox(st, w.at(0, 1.95, 1.05), Vector3(1.35, 1.7, 0.2), GOLD, 0.08)
			w.rbox(st, w.at(0, 1.92, 0.94), Vector3(1.0, 1.35, 0.1), col, 0.05)
			for k in 5:      # the crest
				var x := -0.52 + k * 0.26
				w.cyl(st, w.at(x, 2.78, 1.05), 0.12, 0.0, 0.34 + 0.2 * (2 - absi(k - 2)), GOLD, 5)
			w.ball(glow, w.at(0, 2.62, 0.92), 0.12, Color("ff3a5a"), 8, 5)
			for sx in [-1.0, 1.0]:
				w.rbox(st, w.at(sx * 0.62, 1.38, 0.35), Vector3(0.2, 0.18, 1.1), GOLD, 0.06)
				w.ball(st, w.at(sx * 0.62, 1.42, -0.24), 0.16, GOLD, 9, 5)
				w.cyl(st, w.at(sx * 0.62, 0.7, -0.15), 0.07, 0.07, 0.6, GOLD, 7)
				w.ball(st, w.at(sx * 0.68, 2.86, 1.05), 0.14, GOLD, 9, 5)
				w.cyl(st, w.at(sx * 0.75, 0.62, -1.0), 0.05, 0.05, 0.9, GOLD, 6)
				w.ball(glow, w.at(sx * 0.75, 1.6, -1.0), 0.13, Color("ffb52e"), 7, 4)
			w.rbox(st, w.at(0, 0.68, -0.75), Vector3(0.7, 0.08, 1.0), Color("a81a3a"), 0.03)    # the red carpet
			_driver(w, st, 0, 1.1, 0.5, col, skull)
			wheels = [Vector3(-0.9, 0.34, -0.95), Vector3(0.9, 0.34, -0.95), Vector3(-0.9, 0.38, 1.05), Vector3(0.9, 0.38, 1.05)]
			flames = [Vector3(-0.4, 0.6, 1.5), Vector3(0.4, 0.6, 1.5)]
		_:
			# the kart every driver starts with: a floor tray, a nose cone with a stripe, a front
			# wing, pods with number discs, a bucket seat, the engine and two pipes behind it, a
			# wing on two struts, a steering wheel the driver holds
			# (before the look pass: nine sharp boxes)
			_b(w, st, 0, 0.3, 0.05, 1.2, 0.12, 2.9, DARK)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.62, 0.34, 0.83)), Vector3(0, 0.5, -1.0)), 0.9, col, 12, 6)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.15, 0.348, 0.836)), Vector3(0, 0.5, -1.0)), 0.9, Color("ffffff"), 8, 6)
			_b(w, st, 0, 0.27, -1.6, 1.7, 0.12, 0.28, shade)
			for sx in [-1.0, 1.0]:
				_b(w, st, sx * 0.83, 0.37, -1.6, 0.08, 0.32, 0.36, col)
				w.rbox(st, w.at(sx * 0.8, 0.47, 0.12), Vector3(0.44, 0.32, 1.45), col, 0.13)
				_b(w, st, sx * 0.8, 0.635, 0.12, 0.2, 0.03, 1.2, light)
				w.cyl(st, Transform3D(Basis(Vector3.FORWARD, sx * PI / 2.0), Vector3(sx * 1.0, 0.47, 0.12)), 0.13, 0.13, 0.035, Color("ffffff"), 12)
				_b(w, st, sx * 0.4, 0.62, 0.42, 0.08, 0.42, 0.55, DARK)
				_b(w, st, sx * 0.17, 0.5, -0.22, 0.2, 0.2, 0.8, Color("f1f1f1") if not skull else Color("2a2233"))   # the legs
				_b(w, st, sx * 0.17, 0.5, -0.66, 0.2, 0.24, 0.18, DARK)   # boots
				w.rod(st, Vector3(sx * 0.3, 0.58, 1.3), Vector3(sx * 0.34, 0.74, 1.66), 0.08, CHROME, 8, 0.11)
				_b(w, st, sx * 0.55, 1.0, 1.26, 0.07, 0.56, 0.3, DARK)
				_b(w, st, sx * 0.88, 1.3, 1.28, 0.06, 0.28, 0.58, shade)
				w.ball(glow, w.at(sx * 0.62, 0.42, 1.66), 0.07, Color("ff3a2a"), 5, 3)
			w.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.84, -0.6)), Vector3(0.62, 0.5, 0.1), col, 0.045)
			w.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.86, -0.66)), Vector3(0.34, 0.26, 0.03), Color("ffffff"), 0.012)
			w.rbox(st, Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.86, 0.64)), Vector3(0.8, 0.92, 0.14), DARK, 0.065)
			_b(w, st, 0, 0.62, 1.1, 0.82, 0.46, 0.6, Color("8a8f99"))
			_b(w, st, 0, 0.88, 1.08, 0.5, 0.1, 0.4, DARK)
			w.cyl(st, w.at(-0.2, 0.9, 1.1), 0.15, 0.15, 0.2, CHROME, 10)
			_b(w, st, 0, 0.4, 1.6, 1.5, 0.1, 0.12, CHROME)
			_b(w, st, 0, 1.32, 1.28, 1.72, 0.07, 0.5, col)
			_b(w, st, 0, 1.36, 1.28, 0.3, 0.02, 0.5, Color("ffffff"))
			w.rod(st, Vector3(0, 0.55, -0.78), Vector3(0, 1.0, -0.46), 0.04, DARK, 6)
			w.ring(st, Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(0, 1.02, -0.45)), 0.2, 0.035, DARK, 14, 5)
			_driver(w, st, 0, 0.56, 0.3, col, skull)
			wheels = [Vector3(-0.84, 0.36, -0.98), Vector3(0.84, 0.36, -0.98), Vector3(-0.9, 0.44, 0.92), Vector3(0.9, 0.44, 0.92)]
			flames = [Vector3(-0.34, 0.76, 1.7), Vector3(0.34, 0.76, 1.7)]
			shadow = Vector2(2.2, 3.0)
	return {"wheels": wheels, "flames": flames, "hover": hover, "shadow": shadow}

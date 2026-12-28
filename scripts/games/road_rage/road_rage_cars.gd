extends RefCounted

## Road Rage: the paints and the vehicles of the Garage. Every vehicle is looks only: all twenty-five
## drive exactly alike (the race engine never sees which one a kart wears). Bodies are built in
## code from rounded boxes, tubes and balls with the world's helpers (road_rage_world.gd), front
## towards -z, inside a kart's footprint (about 2 m wide, 3.6 m long) so nothing changes on the road.
## Look pass 2026-12-25: every box has rounded edges (`_b` -> the world's rbox), the kart and the
## driver were rebuilt (nose cone, pods, seat, engine, steering wheel; helmet, visor, arms).
##
## Second look pass 2026-12-26: the other nineteen got smooth bodies, lights, backs worth looking at and
## a racer you can see (shapes in road_rage_bodies.gd).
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
	# 2026-12-28 (owner: 'Add more to the shop')
	{"id": "bumper", "name": "Bumper Car", "price": 3600},
	{"id": "loco", "name": "Steam Engine", "price": 4400},
	{"id": "longship", "name": "Longship", "price": 5200},
	# earned, never sold (2026-12-26): see road_rage_unlocks.gd for what "need" means
	{"id": "chariot", "name": "Chariot", "need": {"cup": "longhaul"}},
	{"id": "shark", "name": "Shark", "need": {"cup": "rage"}},
	{"id": "dragon", "name": "Dragon", "need": {"cup": "heritage"}},
	{"id": "throne", "name": "Royal Throne", "need": {"cup": "crown"}},
	{"id": "plow", "name": "Snow Plow", "need": {"cup": "alpine"}},
	{"id": "comet", "name": "Golden Comet", "need": {"cup": "legend"}},
]

const DARK := Color("2b2b33")
const CHROME := Color("c9ced6")
const GLASS := Color("14203a")
const GOLD := Color("e2a21e")
const B = preload("res://scripts/games/road_rage/road_rage_bodies.gd")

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
	"astronaut": Color("f4f4f4"), "ninja": Color("16161f"), "king": Color("7a1230"),
	"chef": Color("fbfbf6"), "wizard": Color("3a2a8a"), "cowboy": Color("b5793c"), "diver": Color("c98a3a"), "yeti": Color("eef4fb"),
	"champion": Color("f5f0e0"), "legend": Color("141018")}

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
			w.ball(st, w.at(x + sx * 0.33, y + 0.6, z + 0.03), 0.17, col, 14, 8)
			if arms:
				var elbow := Vector3(x + sx * 0.45, y + 0.3, z - 0.28)
				var hand := Vector3(x + sx * 0.22, y + 0.44, z - 0.6)
				w.rod(st, Vector3(x + sx * 0.36, y + 0.56, z), elbow, 0.1, suit, 6, 0.09)
				w.rod(st, elbow, hand, 0.09, suit, 6, 0.08)
				w.ball(st, w.at(elbow.x, elbow.y, elbow.z), 0.1, suit, 5, 3)
				w.ball(st, w.at(hand.x, hand.y, hand.z), 0.12, DARK, 6, 4)
		if _who == "pirate" and not skull:
			_captain(w, st, Vector3(x, y, z))
	var hc := Vector3(x, y + 1.02, z)
	if skull:
		var bone := Color("efe8d2")
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.08)), hc), 0.38, bone, 18, 11)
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
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.96, 1.08)), hc), 0.38, helmet, 20, 12)
		# the visor wraps the front; the stripe runs over the top from brow to neck; a chin bar under it
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.5, 0.9)), hc + Vector3(0, 0.04, -0.14)), 0.345, GLASS, 20, 10)
		w.ball(st, Transform3D(Basis.from_scale(Vector3(0.22, 0.975, 1.09)), hc + Vector3(0, 0.012, 0)), 0.385, Color("ffffff"), 10, 14)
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
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.08, 0.98, 1.0)), h), 0.39, Color("f6f6f2"), 20, 12)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.29, h.y + 0.3, h.z), 0.14, ink, 8, 5)
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * 0.5).scaled(Vector3(0.75, 1.0, 0.5)), h + Vector3(sx * 0.16, 0.06, -0.33)), 0.13, ink, 8, 5)
				w.ball(st, w.at(h.x + sx * 0.15, h.y + 0.08, h.z - 0.4), 0.035, Color.WHITE, 6, 3)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.2, 0.8, 0.8)), h + Vector3(0, -0.13, -0.34)), 0.13, Color("ffffff"), 8, 5)
			w.ball(st, w.at(h.x, h.y - 0.08, h.z - 0.45), 0.05, ink, 6, 4)
		"alien":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.05, 1.15, 1.0)), h + Vector3(0, 0.08, 0)), 0.38, Color("7fe04a"), 20, 12)
			for sx in [-1.0, 1.0]:
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * -0.5).scaled(Vector3(0.7, 1.15, 0.5)), h + Vector3(sx * 0.16, 0.06, -0.32)), 0.15, ink, 9, 5)
				w.ball(st, w.at(h.x + sx * 0.12, h.y + 0.13, h.z - 0.39), 0.035, Color.WHITE, 6, 3)
				w.rod(st, h + Vector3(sx * 0.12, 0.45, 0), h + Vector3(sx * 0.26, 0.78, 0), 0.025, Color("5ab032"), 5)
				w.ball(st, w.at(h.x + sx * 0.26, h.y + 0.8, h.z), 0.07, Color("ff6bd0"), 7, 4)
		"pirate":      # (rebuilt 2026-12-26 at the owner's wish: the hat was two boards, the beard a lump)
			_pirate(w, st, h)
		"knight":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.1, 1.0)), h), 0.38, Color("c3cad6"), 20, 12)
			w.rbox(st, w.at(h.x, h.y - 0.1, h.z - 0.24), Vector3(0.5, 0.36, 0.3), Color("aab2c0"), 0.09)
			w.rbox(st, w.at(h.x, h.y + 0.09, h.z - 0.36), Vector3(0.48, 0.07, 0.08), ink, 0.02)
			for k in 3:
				w.rbox(st, w.at(h.x - 0.1 + k * 0.1, h.y - 0.13, h.z - 0.4), Vector3(0.03, 0.15, 0.03), ink, 0.01)
			for k in 5:                  # the plume
				w.ball(st, w.at(h.x, h.y + 0.44 - k * 0.035 * k, h.z - 0.12 + k * 0.13), 0.14 - 0.012 * k, col, 7, 4)
		"astronaut":
			w.ball(st, w.at(h.x, h.y + 0.02, h.z), 0.45, Color("f4f6fa"), 22, 14)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.84, 0.72, 0.8)), h + Vector3(0, 0.03, -0.215)), 0.37, Color("d98a1a"), 24, 14)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.5, 0.25, 0.3)), h + Vector3(-0.1, 0.15, -0.46)), 0.13, Color("fff0c0"), 7, 4)
			for sx in [-1.0, 1.0]:
				w.rbox(st, w.at(h.x + sx * 0.44, h.y, h.z), Vector3(0.1, 0.24, 0.24), col, 0.04)
			w.rbox(st, w.at(h.x, h.y - 0.6, h.z + 0.32), Vector3(0.6, 0.66, 0.2), Color("dfe4ec"), 0.07)
		"ninja":
			w.ball(st, h_at(h), 0.38, Color("1b1b27"), 22, 14)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.92, 0.32, 0.7)), h + Vector3(0, 0.05, -0.14)), 0.37, skin, 24, 10)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.05, h.z - 0.39), 0.045, ink, 6, 4)
			w.ring(st, w.at(h.x, h.y + 0.19, h.z), 0.35, 0.06, col, 16, 5)
			for sx in [-1.0, 1.0]:       # the ends of the band fly behind
				w.box(st, Transform3D(Basis(Vector3.UP, sx * 0.3) * Basis(Vector3.RIGHT, 0.25), h + Vector3(sx * 0.1, 0.13, 0.6)), Vector3(0.1, 0.025, 0.5), col)
		"king":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 0.96)), h), 0.36, skin, 20, 12)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.9, 0.8)), h + Vector3(0, -0.21, -0.1)), 0.31, Color("f0eee8"), 18, 10)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.05, h.z - 0.33), 0.045, ink, 6, 4)
			w.cyl(st, w.at(h.x, h.y + 0.17, h.z), 0.34, 0.38, 0.2, GOLD, 14)
			for k in 7:
				var a := TAU * k / 7.0
				w.cyl(st, w.at(h.x + cos(a) * 0.35, h.y + 0.35, h.z + sin(a) * 0.35), 0.09, 0.0, 0.24, GOLD, 5)
				w.ball(st, w.at(h.x + cos(a) * 0.35, h.y + 0.6, h.z + sin(a) * 0.35), 0.045, Color("e23b2e") if k % 2 == 0 else Color("3aa0ff"), 5, 3)
			w.ball(st, w.at(h.x, h.y + 0.34, h.z), 0.27, Color("8a1530"), 16, 8)

		# 2026-12-28 (owner: 'Add more to the shop'): seven more
		"chef":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.98, 1.0, 0.96)), h), 0.36, skin, 20, 12)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.04, h.z - 0.33), 0.045, ink, 6, 4)
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * 0.5).scaled(Vector3(1.5, 0.5, 0.6)), h + Vector3(sx * 0.1, -0.13, -0.34)), 0.07, Color("3a2416"), 7, 4)   # a moustache
			w.cyl(st, w.at(h.x, h.y + 0.22, h.z), 0.36, 0.34, 0.18, Color("fbfbf6"), 16)          # the toque's band
			for k in 6:
				var a := TAU * k / 6.0
				w.ball(st, w.at(h.x + cos(a) * 0.24, h.y + 0.62, h.z + sin(a) * 0.24), 0.24, Color("ffffff"), 10, 6)
			w.ball(st, w.at(h.x, h.y + 0.7, h.z), 0.3, Color("ffffff"), 12, 7)
			w.ring(st, w.at(h.x, h.y - 0.32, h.z), 0.2, 0.06, col, 12, 5)                        # a neckerchief
		"wizard":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 0.96)), h), 0.36, skin, 20, 12)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.05, h.z - 0.33), 0.045, ink, 6, 4)
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1.6, 0.5, 0.6)), h + Vector3(sx * 0.14, 0.15, -0.31)), 0.06, Color("f0eee8"), 6, 4)       # brows
			for k in 4:                  # the long beard
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0 - 0.18 * k, 1.0, 0.7)), h + Vector3(0, -0.2 - 0.17 * k, -0.2 + 0.02 * k)), 0.26 - 0.03 * k, Color("f0eee8"), 12, 7)
			w.cyl(st, w.at(h.x, h.y + 0.2, h.z), 0.62, 0.6, 0.05, Color("3a2a8a"), 18)             # the hat's brim
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, 0.16), h + Vector3(0, 0.22, 0)), 0.36, 0.0, 1.0, Color("3a2a8a"), 16)
			w.ring(st, w.at(h.x, h.y + 0.28, h.z), 0.36, 0.045, col, 16, 5)
			for q in [[0.2, 0.5, -0.2], [-0.16, 0.74, -0.12], [0.05, 0.98, 0.02]]:
				w.ball(st, w.at(h.x + q[0], h.y + q[1], h.z + q[2]), 0.05, Color("ffe14a"), 6, 4)
		"cowboy":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 0.96)), h), 0.36, skin, 20, 12)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.13, h.y + 0.04, h.z - 0.33), 0.045, ink, 6, 4)
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * 0.6).scaled(Vector3(1.6, 0.5, 0.6)), h + Vector3(sx * 0.11, -0.14, -0.34)), 0.07, Color("5a3a1e"), 7, 4)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.6, 1.0)), h + Vector3(0, -0.3, -0.06)), 0.3, col, 14, 7)     # the scarf
			var felt := Color("a8743c")
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.09, 0.86)), h + Vector3(0, 0.22, 0)), 0.78, felt, 20, 5)       # the brim, turned up at the sides
			for sx in [-1.0, 1.0]:
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * 0.55).scaled(Vector3(0.36, 0.08, 0.8)), h + Vector3(sx * 0.66, 0.32, 0)), 0.7, felt, 12, 4)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.98, 0.95, 1.0)), h + Vector3(0, 0.36, 0)), 0.37, felt, 16, 8)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.3, 0.4, 1.0)), h + Vector3(0, 0.7, 0)), 0.3, felt.darkened(0.25), 10, 5)   # the crease
			w.ring(st, w.at(h.x, h.y + 0.3, h.z), 0.385, 0.045, Color("3a2416"), 16, 5)
		"diver":
			w.ball(st, w.at(h.x, h.y + 0.02, h.z), 0.46, Color("c98a3a"), 22, 14)                   # a copper helmet
			for q in [[0.0, 0.03, -0.42, 0.2], [-0.4, 0.03, -0.14, 0.13], [0.4, 0.03, -0.14, 0.13], [0.0, 0.42, -0.14, 0.12]]:
				var t := Transform3D(Basis.looking_at(Vector3(q[0], q[1] - 0.03 if q[1] > 0.3 else 0.0, q[2]).normalized(), Vector3.UP if q[1] < 0.3 else Vector3.FORWARD) * Basis(Vector3.RIGHT, PI / 2.0), h + Vector3(q[0], q[1], q[2]))
				w.cyl(st, t, q[3] + 0.04, q[3] + 0.04, 0.08, Color("e2b45a"), 14)
				w.cyl(st, t.translated_local(Vector3(0, -0.03, 0)), q[3], q[3], 0.06, GLASS.lightened(0.25), 14)
			for k in 8:
				var a := TAU * k / 8.0
				w.ball(st, w.at(h.x + cos(a) * 0.4, h.y - 0.34, h.z + sin(a) * 0.4), 0.05, Color("e2b45a"), 6, 4)
			w.cyl(st, w.at(h.x, h.y - 0.44, h.z), 0.46, 0.4, 0.12, Color("b0742a"), 16)
			w.rod(st, h + Vector3(0.2, 0.4, 0.2), h + Vector3(0.3, 0.2, 0.7), 0.05, DARK, 6)     # the air hose
		"yeti":
			var fur := Color("eef4fb")
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.1, 1.12, 1.05)), h), 0.4, fur, 20, 12)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.82, 0.62, 0.5)), h + Vector3(0, -0.02, -0.28)), 0.32, Color("7fb6e6"), 16, 8)    # the blue face
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(h.x + sx * 0.12, h.y + 0.06, h.z - 0.42), 0.05, ink, 6, 4)
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * -0.4).scaled(Vector3(1.6, 0.5, 0.6)), h + Vector3(sx * 0.13, 0.17, -0.38)), 0.07, fur, 7, 4)
				w.cyl(st, w.at(h.x + sx * 0.08, h.y - 0.2, h.z - 0.42), 0.03, 0.0, 0.09, Color.WHITE, 5)             # two teeth
				w.cyl(st, Transform3D(Basis(Vector3.BACK, sx * -0.9), h + Vector3(sx * 0.3, 0.34, 0)), 0.09, 0.0, 0.34, Color("cfd8e4"), 7)   # horns
			for k in 5:                  # a shaggy crest
				w.ball(st, w.at(h.x, h.y + 0.42 - 0.02 * k, h.z - 0.12 + k * 0.11), 0.13, fur, 7, 4)
		"champion":
			w.ball(st, h_at(h), 0.39, GOLD, 22, 14)                                                   # a golden helmet
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.88, 0.42, 0.8)), h + Vector3(0, 0.02, -0.16)), 0.37, ink, 24, 10)
			w.rbox(st, w.at(h.x, h.y + 0.2, h.z - 0.02), Vector3(0.12, 0.44, 0.74), Color.WHITE, 0.05)
			for sx in [-1.0, 1.0]:       # a laurel on each side
				for k in 5:
					var a := -0.5 + k * 0.42
					w.ball(st, Transform3D(Basis(Vector3.RIGHT, a).scaled(Vector3(0.3, 1.0, 0.5)), h + Vector3(sx * 0.4, 0.05 + sin(a) * 0.3, 0.1 - cos(a) * 0.3)), 0.11, Color("3fa84a"), 6, 4)
		"legend":
			w.ball(st, h_at(h), 0.39, Color("141018"), 22, 14)                                        # black, with a mask of gold
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.8, 0.9, 0.5)), h + Vector3(0, 0.0, -0.24)), 0.34, GOLD, 18, 10)
			for sx in [-1.0, 1.0]:
				w.ball(st, Transform3D(Basis(Vector3.BACK, sx * 0.35).scaled(Vector3(1.5, 0.6, 0.5)), h + Vector3(sx * 0.13, 0.06, -0.4)), 0.06, ink, 7, 4)
				w.cyl(st, Transform3D(Basis(Vector3.BACK, sx * -0.5) * Basis(Vector3.RIGHT, 0.4), h + Vector3(sx * 0.3, 0.3, 0.05)), 0.1, 0.0, 0.5, col, 6)      # two swept fins
			w.rbox(st, w.at(h.x, h.y + 0.34, h.z + 0.04), Vector3(0.08, 0.2, 0.7), col, 0.03)
			w.ball(st, w.at(h.x, h.y + 0.16, h.z - 0.42), 0.05, Color("ff3b3b"), 6, 4)

## The pirate captain: a three-cornered hat with a gold edge and the skull and crossbones, a red scarf under it, an
## eye patch, a braided beard, an earring.
static func _pirate(w, st: SurfaceTool, h: Vector3) -> void:
	var skin := Color("e2a878")
	var ink := Color("0c0c12")
	var felt := Color("2a2438")
	var hair := Color("3a1f10")
	var bone := Color("f6f1e2")
	var red := Color("c9252b")
	w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 0.96)), h), 0.36, skin, 20, 12)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.8)), h + Vector3(0, -0.1, 0.13)), 0.34, hair, 14, 8)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.42, 1.0)), h + Vector3(0, 0.17, 0)), 0.38, red, 20, 8)      # the scarf
	for sx in [-1.0, 1.0]:      # its two ends behind
		B.slab(st, [h + Vector3(0.04 * sx, 0.12, 0.38), h + Vector3(0.16 * sx, 0.1, 0.4), h + Vector3(0.24 * sx, -0.24, 0.5), h + Vector3(0.1 * sx, -0.2, 0.5)], Vector3(0, 0.004, 0.012), red)
		w.ball(st, w.at(h.x + sx * 0.345, h.y - 0.05, h.z), 0.07, skin, 8, 5)
	w.ring(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), h + Vector3(-0.38, -0.17, -0.01)), 0.05, 0.014, GOLD, 12, 5)
	# the face: one eye, a patch on its strap, brows, a nose
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.1, 0.5)), h + Vector3(-0.13, 0.02, -0.315)), 0.07, Color.WHITE, 12, 7)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.1, 0.5)), h + Vector3(-0.125, 0.015, -0.345)), 0.036, ink, 10, 5)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.4)), h + Vector3(0.135, 0.02, -0.325)), 0.1, ink, 14, 7)
	w.ring(st, Transform3D(Basis(Vector3.BACK, 0.36), h + Vector3(0, -0.02, 0)), 0.352, 0.014, ink, 24, 4)
	w.rbox(st, Transform3D(Basis(Vector3.BACK, 0.22), h + Vector3(-0.14, 0.115, -0.33)), Vector3(0.17, 0.04, 0.05), hair, 0.015)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.85, 1.1)), h + Vector3(0.0, -0.07, -0.36)), 0.07, skin.lerp(Color("d0604a"), 0.3), 10, 6)
	# the beard: round the jaw, a moustache of two wings, three braids with gold beads
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.04, 0.72, 0.86)), h + Vector3(0, -0.23, -0.07)), 0.34, hair, 18, 9)
	for sx in [-1.0, 1.0]:
		w.ball(st, Transform3D(Basis(Vector3.BACK, sx * -0.4) * Basis.from_scale(Vector3(1.9, 0.72, 0.7)), h + Vector3(sx * 0.105, -0.155, -0.355)), 0.068, hair.lightened(0.1), 12, 6)
		w.rod(st, h + Vector3(sx * 0.2, -0.19, -0.35), h + Vector3(sx * 0.29, -0.13, -0.33), 0.036, hair.lightened(0.1), 7, 0.01)
	for k in [-1.0, 0.0, 1.0]:
		var top := h + Vector3(k * 0.13, -0.36, -0.27 + 0.05 * absf(k))
		var tip := top + Vector3(k * 0.03, -0.18 + 0.04 * absf(k), -0.03)
		w.rod(st, top, tip, 0.075, hair, 8, 0.03)
		w.ball(st, w.at(tip.x, tip.y + 0.02, tip.z), 0.036, GOLD, 8, 5)
	# the hat: a round crown, the brim turned up on three sides with its corners at the ears and behind
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.86, 1.0)), h + Vector3(0, 0.24, 0.02)), 0.36, felt, 20, 10)
	B.tricorn(w, st, h + Vector3(0, 0.17, 0.02), felt, GOLD)
	# the skull and crossbones on the front
	var m := h + Vector3(0, 0.4, -0.475)
	for sx in [-1.0, 1.0]:
		w.rod(st, m + Vector3(sx * -0.14, -0.1, 0.0), m + Vector3(sx * 0.14, 0.06, 0.0), 0.02, bone, 6)
		for e in [Vector3(sx * -0.14, -0.1, 0), Vector3(sx * 0.14, 0.06, 0)]:
			w.ball(st, w.at(m.x + e.x, m.y + e.y, m.z), 0.032, bone, 7, 4)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.95, 0.55)), m + Vector3(0, 0.02, -0.015)), 0.09, bone, 14, 8)
	w.rbox(st, w.at(m.x, m.y - 0.07, m.z - 0.02), Vector3(0.09, 0.06, 0.05), bone, 0.015)
	for sx in [-1.0, 1.0]:
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.1, 0.5)), m + Vector3(sx * 0.036, 0.015, -0.058)), 0.024, ink, 8, 4)

## What the captain wears below the beard: a frilled collar, gold on the coat, and a parrot on one shoulder.
static func _captain(w, st: SurfaceTool, o: Vector3) -> void:
	var white := Color("f4f0e6")
	for k in 3:
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.5 - k * 0.3, 0.7, 0.6)), o + Vector3(0, 0.62 - k * 0.07, -0.19 - k * 0.012)), 0.085, white, 10, 6)
	for sx in [-1.0, 1.0]:
		w.rbox(st, w.at(o.x + sx * 0.2, o.y + 0.38, o.z - 0.18), Vector3(0.03, 0.46, 0.03), GOLD, 0.01)
		w.cyl(st, w.at(o.x + sx * 0.34, o.y + 0.7, o.z + 0.03), 0.17, 0.12, 0.05, GOLD, 14)
	var p := o + Vector3(-0.4, 0.88, 0.05)
	var green := Color("1fae54")
	w.ball(st, Transform3D(Basis(Vector3.RIGHT, 0.25) * Basis.from_scale(Vector3(0.85, 1.3, 0.95)), p), 0.11, green, 12, 8)
	w.ball(st, w.at(p.x, p.y + 0.17, p.z - 0.05), 0.085, Color("e4362c"), 12, 7)
	w.rod(st, p + Vector3(0, 0.17, -0.12), p + Vector3(0, 0.12, -0.19), 0.036, Color("ffc21e"), 7, 0.008)
	w.rod(st, p + Vector3(0, -0.08, 0.06), p + Vector3(0, -0.3, 0.2), 0.05, Color("2b6be0"), 6, 0.02)
	for sx in [-1.0, 1.0]:
		w.ball(st, w.at(p.x + sx * 0.055, p.y + 0.19, p.z - 0.105), 0.022, Color.WHITE, 7, 4)
		w.ball(st, w.at(p.x + sx * 0.062, p.y + 0.19, p.z - 0.123), 0.012, Color("0c0c12"), 6, 3)
		w.ball(st, Transform3D(Basis(Vector3.RIGHT, 0.45) * Basis.from_scale(Vector3(0.35, 1.2, 0.8)), p + Vector3(sx * 0.09, -0.01, 0.03)), 0.09, Color("2b6be0"), 9, 6)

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
			var tub := [[-1.62, 0.3, 0.55, 0.74], [-1.15, 0.52, 0.42, 0.93], [-0.45, 0.68, 0.38, 0.98], [0.6, 0.68, 0.38, 0.94], [1.25, 0.46, 0.45, 0.84]]
			B.loft(st, tub, col)
			B.stripe(st, tub.slice(0, 3), 0.34, Color.WHITE)
			B.cockpit(w, st, 0, 0.97, 0.1, 0.48, 0.55)
			w.rbox(st, Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, 1.15, 0.6)), Vector3(0.74, 0.8, 0.14), DARK, 0.06)
			for sx in [-1.0, 1.0]:
				# the cage
				w.rod(st, Vector3(sx * 0.62, 0.9, -0.55), Vector3(sx * 0.52, 2.02, -0.2), 0.05, DARK, 7)
				w.rod(st, Vector3(sx * 0.52, 2.02, -0.2), Vector3(sx * 0.55, 2.06, 0.7), 0.05, DARK, 7)
				w.rod(st, Vector3(sx * 0.62, 0.85, 0.72), Vector3(sx * 0.55, 2.06, 0.7), 0.05, DARK, 7)
				w.rod(st, Vector3(sx * 0.55, 1.95, 0.72), Vector3(sx * 0.42, 0.8, 1.5), 0.045, DARK, 7)
				w.rod(st, Vector3(sx * 0.86, 0.5, -0.5), Vector3(sx * 0.86, 0.5, 0.45), 0.055, B.CHROME, 7)
				B.spring(w, st, Vector3(sx * 0.7, 0.55, -1.05), Vector3(sx * 0.42, 0.98, -0.95), Color("ffd23f"))
				B.spring(w, st, Vector3(sx * 0.72, 0.6, 1.02), Vector3(sx * 0.45, 1.2, 0.95), Color("ffd23f"))
				B.arch(w, st, sx * 0.97, 0.5, -1.05, 0.6, 0.34, shade, 0.5, 2.5)
				B.lamp(w, st, glow, sx * 0.3, 0.86, -1.5, 0.12)
				B.lamp(w, st, glow, sx * 0.3, 2.14, -0.24, 0.1, DARK)
				w.rod(st, Vector3(sx * 0.28, 0.9, 1.2), Vector3(sx * 0.32, 1.05, 1.7), 0.07, B.CHROME, 8, 0.1)
				B.tail(w, st, glow, sx * 0.5, 0.62, 1.42, 0.12, 0.1)
			w.rod(st, Vector3(-0.52, 2.02, -0.2), Vector3(0.52, 2.02, -0.2), 0.05, DARK, 7)
			w.rod(st, Vector3(-0.55, 2.06, 0.7), Vector3(0.55, 2.06, 0.7), 0.05, DARK, 7)
			w.rod(st, Vector3(-0.5, 0.42, -1.72), Vector3(0.5, 0.42, -1.72), 0.05, B.CHROME, 7)
			w.rod(st, Vector3(-0.42, 0.72, -1.74), Vector3(0.42, 0.72, -1.74), 0.05, B.CHROME, 7)
			w.rbox(st, w.at(0, 0.92, 1.12), Vector3(0.62, 0.4, 0.5), Color("7c828d"), 0.08)     # the engine and its fan
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.95, 1.36)), 0.19, 0.19, 0.08, DARK, 14)
			w.ring(st, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(0, 1.62, 1.08)), 0.27, 0.12, DARK, 16, 7)   # the spare wheel
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(0, 1.6, 1.03)), 0.2, 0.2, 0.1, Color.WHITE, 12)
			w.rod(st, Vector3(0.5, 0.9, 1.2), Vector3(0.62, 2.55, 1.5), 0.018, DARK, 4)
			B.slab(st, [Vector3(0.62, 2.55, 1.5), Vector3(0.6, 2.26, 1.46), Vector3(0.62, 2.36, 1.98)], Vector3(0.012, 0, 0), Color("ff7a1a"))
			B.wheel_of(w, st, 0, 1.2, -0.42)
			_driver(w, st, 0, 0.72, 0.2, col, skull)
			wheels = [Vector3(-0.95, 0.5, -1.05), Vector3(0.95, 0.5, -1.05), Vector3(-0.98, 0.55, 1.0), Vector3(0.98, 0.55, 1.0)]
			flames = [Vector3(-0.32, 1.05, 1.7), Vector3(0.32, 1.05, 1.7)]
		"pickup":
			var low := [[-1.74, 0.7, 0.5, 0.98], [-1.55, 0.8, 0.46, 1.16], [-0.75, 0.82, 0.44, 1.24], [-0.5, 0.82, 0.44, 1.18], [0.5, 0.82, 0.44, 1.02], [1.7, 0.8, 0.48, 1.0]]
			B.loft(st, low, col, 0.4)
			B.stripe(st, low.slice(0, 3), 0.16, Color.WHITE, -0.16)
			B.stripe(st, low.slice(0, 3), 0.16, Color.WHITE, 0.16)
			_b(w, st, 0, 1.13, -0.05, 1.4, 0.1, 0.95, Color("15151b"))
			B.cab(w, st, 0.74, 1.2, 2.2, -0.66, 0.45, col, 0.32)
			w.rbox(st, w.at(0, 1.35, 0.36), Vector3(1.3, 0.5, 0.12), Color("5a3a26"), 0.05)      # the bench
			B.grille(w, st, 0, 0.86, -1.76, 0.72, 0.26, 4, false)
			w.rbox(st, w.at(0, 0.54, -1.8), Vector3(1.64, 0.18, 0.16), B.CHROME, 0.06)
			w.rbox(st, w.at(0, 0.54, 1.8), Vector3(1.6, 0.16, 0.14), B.CHROME, 0.05)
			_b(w, st, 0, 1.03, 1.08, 1.4, 0.06, 1.2, Color("23232b"))
			w.rbox(st, w.at(0, 1.22, 1.7), Vector3(1.6, 0.42, 0.1), col, 0.04)
			w.rbox(st, w.at(0, 1.24, 1.755), Vector3(0.9, 0.14, 0.02), light, 0.008)
			for sx in [-1.0, 1.0]:
				w.rbox(st, w.at(sx * 0.77, 1.22, 1.1), Vector3(0.1, 0.42, 1.28), col, 0.04)
				w.rod(st, Vector3(sx * 0.77, 1.46, 0.5), Vector3(sx * 0.77, 1.46, 1.7), 0.035, B.CHROME, 6)
				B.arch(w, st, sx * 0.86, 0.46, -1.1, 0.56, 0.24, shade, 0.1, PI - 0.1)
				B.arch(w, st, sx * 0.86, 0.46, 1.05, 0.56, 0.24, shade, 0.1, PI - 0.1)
				B.lamp(w, st, glow, sx * 0.58, 0.9, -1.75, 0.13)
				B.tail(w, st, glow, sx * 0.68, 1.2, 1.77, 0.1, 0.24)
				_b(w, st, sx * 0.83, 0.74, 0.0, 0.03, 0.08, 1.0, Color.WHITE)
				w.rod(st, Vector3(sx * 0.78, 1.3, -0.56), Vector3(sx * 0.98, 1.42, -0.56), 0.025, DARK, 5)
				w.rbox(st, w.at(sx * 1.0, 1.46, -0.55), Vector3(0.1, 0.18, 0.07), col, 0.03)
				w.rod(st, Vector3(sx * 0.5, 0.42, 1.3), Vector3(sx * 0.5, 0.42, 1.84), 0.06, B.CHROME, 8, 0.075)
			B.plate(w, st, 0.8, 1.72, col)
			for q in [[-0.38, 1.28, 0.86, 0.5, Color("b98a4e")], [0.32, 1.24, 1.32, 0.42, Color("a5763c")]]:      # its load: crates, a spare wheel
				w.rbox(st, w.at(q[0], q[1], q[2]), Vector3(q[3], q[3], q[3]), q[4], 0.03)
				for e in [-0.4, 0.4]:
					w.box(st, w.at(q[0], q[1] + q[3] * e, q[2]), Vector3(q[3] + 0.03, 0.06, q[3] + 0.03), (q[4] as Color).darkened(0.25))
			w.ring(st, w.at(0.36, 1.16, 0.8), 0.25, 0.11, DARK, 14, 6)
			w.ring(st, w.at(-0.36, 1.16, 1.4), 0.2, 0.05, Color("ff7a1a"), 14, 5)
			B.wheel_of(w, st, -0.3, 1.42, -0.42)
			_driver(w, st, -0.3, 0.78, 0.12, col, skull)
			wheels = [Vector3(-0.85, 0.46, -1.1), Vector3(0.85, 0.46, -1.1), Vector3(-0.85, 0.46, 1.05), Vector3(0.85, 0.46, 1.05)]
			flames = [Vector3(-0.5, 0.42, 1.9), Vector3(0.5, 0.42, 1.9)]
		"hotrod":
			var rod := [[-1.55, 0.3, 0.45, 0.95], [-0.6, 0.42, 0.42, 1.08], [-0.1, 0.62, 0.4, 1.12], [0.7, 0.68, 0.42, 1.12], [1.35, 0.6, 0.5, 1.02], [1.72, 0.4, 0.62, 0.86]]
			B.loft(st, rod, col)
			B.stripe(st, rod.slice(3), 0.26, Color("ffd23f"))
			B.cockpit(w, st, 0, 1.13, 0.2, 0.5, 0.5)
			B.cab(w, st, 0.6, 1.1, 1.98, -0.3, 0.75, col, 0.22)
			# the tall radiator, and the engine nobody covered
			w.rbox(st, w.at(0, 0.92, -1.62), Vector3(0.7, 0.86, 0.14), B.CHROME, 0.06)
			B.grille(w, st, 0, 0.92, -1.68, 0.52, 0.66, 6, true)
			w.rbox(st, w.at(0, 1.18, -0.95), Vector3(0.52, 0.26, 0.86), Color("7c828d"), 0.05)
			w.rbox(st, w.at(0, 1.4, -0.95), Vector3(0.4, 0.2, 0.6), B.CHROME, 0.05)
			for k in 3:
				w.cyl(st, w.at(0, 1.48, -1.17 + k * 0.22), 0.07, 0.11, 0.2, Color("ff5a2a"), 10)
			for sx in [-1.0, 1.0]:
				w.rbox(st, Transform3D(Basis(Vector3.BACK, sx * -0.5), Vector3(sx * 0.27, 1.27, -0.95)), Vector3(0.12, 0.2, 0.8), Color("ff5a2a"), 0.04)
				for k in 4:
					w.rod(st, Vector3(sx * 0.28, 1.14, -1.28 + k * 0.2), Vector3(sx * 0.6, 0.74, -1.1 + k * 0.2), 0.05, B.CHROME, 7)
				w.rod(st, Vector3(sx * 0.62, 0.7, -1.15), Vector3(sx * 0.7, 0.62, 0.38), 0.085, B.CHROME, 9)
				B.licks(st, sx, 0.665, 0.8, 0.0, 0.62)
				w.rod(st, Vector3(sx * 0.3, 0.6, -1.3), Vector3(sx * 0.78, 0.36, -1.3), 0.045, B.CHROME, 6)
				w.rod(st, Vector3(sx * 0.3, 1.0, -1.5), Vector3(sx * 0.52, 1.0, -1.5), 0.03, B.CHROME, 5)
				B.lamp(w, st, glow, sx * 0.54, 1.02, -1.6, 0.13)
				B.arch(w, st, sx * 0.97, 0.6, 1.0, 0.7, 0.3, shade, 0.2, 2.4)
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.34, 0.82, 1.58)), 0.1, 0.1, 0.1, B.CHROME, 12)
				w.ball(glow, w.at(sx * 0.34, 0.82, 1.69), 0.075, B.RED, 8, 4)
				w.rod(st, Vector3(sx * 0.36, 0.5, 1.45), Vector3(sx * 0.36, 0.16, 1.85), 0.035, B.CHROME, 6)
				w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(sx * 0.36 + 0.04, 0.12, 1.87)), 0.1, 0.1, 0.08, DARK, 10)
			for k in 4:
				w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 1.08 - k * 0.018, 0.96 + k * 0.1)), Vector3(0.66, 0.03, 0.04), shade)
			w.rod(st, Vector3(-0.62, 0.5, 1.72), Vector3(0.62, 0.5, 1.72), 0.05, B.CHROME, 7)
			B.plate(w, st, 0.64, 1.75, col)
			B.wheel_of(w, st, 0, 1.32, -0.14)
			_driver(w, st, 0, 0.55, 0.3, col, skull)
			wheels = [Vector3(-0.8, 0.34, -1.3), Vector3(0.8, 0.34, -1.3), Vector3(-0.95, 0.6, 1.0), Vector3(0.95, 0.6, 1.0)]
			flames = [Vector3(-0.72, 0.6, 0.5), Vector3(0.72, 0.6, 0.5)]
		"tractor":
			var bonnet := [[-1.68, 0.3, 0.78, 1.36], [-1.4, 0.38, 0.72, 1.48], [-0.3, 0.42, 0.7, 1.5], [-0.1, 0.4, 0.72, 1.46]]
			B.loft(st, bonnet, col, 0.45)
			B.stripe(st, bonnet, 0.14, Color.WHITE)
			B.grille(w, st, 0, 1.06, -1.7, 0.44, 0.46, 5, false)
			w.rbox(st, w.at(0, 0.62, -0.9), Vector3(0.5, 0.3, 1.6), DARK, 0.08)
			w.rbox(st, w.at(0, 0.62, -1.82), Vector3(0.62, 0.34, 0.18), Color("4a4d57"), 0.05)      # weights on the nose
			w.rbox(st, w.at(0, 0.78, 0.6), Vector3(0.9, 0.5, 1.5), Color("3a3a44"), 0.1)
			w.rod(st, Vector3(0.24, 1.42, -0.95), Vector3(0.24, 2.4, -0.95), 0.075, B.CHROME, 9)
			w.rod(st, Vector3(0.24, 2.36, -0.95), Vector3(0.24, 2.56, -0.86), 0.085, DARK, 9)
			for sx in [-1.0, 1.0]:
				for k in 3:
					_b(w, st, sx * 0.41, 1.2, -1.15 + k * 0.28, 0.03, 0.26, 0.16, DARK)
				w.rod(st, Vector3(sx * 0.58, 0.95, -0.06), Vector3(sx * 0.6, 2.5, 0.04), 0.05, DARK, 7)
				w.rod(st, Vector3(sx * 0.6, 1.3, 1.2), Vector3(sx * 0.6, 2.5, 1.1), 0.05, DARK, 7)
				B.arch(w, st, sx * 0.93, 0.82, 0.7, 0.94, 0.42, col, 0.35, 2.75)
				_b(w, st, sx * 0.72, 1.45, 0.7, 0.06, 0.5, 1.3, shade)
				B.lamp(w, st, glow, sx * 0.31, 1.32, -1.6, 0.1)
				w.rod(st, Vector3(0, 0.55, -1.25), Vector3(sx * 0.62, 0.42, -1.25), 0.07, DARK, 6)
				B.tail(w, st, glow, sx * 0.94, 1.42, 1.38, 0.16, 0.1)
				w.ball(glow, w.at(sx * 0.5, 2.66, 0.05), 0.075, Color("ffb52e"), 7, 4)
				_b(w, st, sx * 0.56, 0.6, 0.0, 0.3, 0.05, 0.34, B.CHROME)
			w.rbox(st, w.at(0, 2.55, 0.56), Vector3(1.42, 0.16, 1.4), col, 0.07)
			w.rbox(st, w.at(0, 2.64, 0.56), Vector3(1.0, 0.08, 1.0), light, 0.03)
			w.rbox(st, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 1.28, 0.86)), Vector3(0.62, 0.6, 0.14), Color("ffd23f"), 0.06)
			# behind: the slow-vehicle triangle, a tow hook, a milk can
			B.slab(st, [Vector3(-0.27, 0.95, 1.38), Vector3(0.27, 0.95, 1.38), Vector3(0, 1.4, 1.38)], Vector3(0, 0, 0.02), Color("d8321e"))
			B.slab(st, [Vector3(-0.17, 1.0, 1.41), Vector3(0.17, 1.0, 1.41), Vector3(0, 1.29, 1.41)], Vector3(0, 0, 0.01), Color("ff9a2e"))
			w.rod(st, Vector3(0, 0.5, 1.3), Vector3(0, 0.42, 1.75), 0.06, B.CHROME, 7)
			w.ball(st, w.at(0, 0.48, 1.76), 0.09, B.CHROME, 8, 5)
			B.wheel_of(w, st, 0, 1.55, -0.08)
			_driver(w, st, 0, 0.95, 0.48, col, skull)
			wheels = [Vector3(-0.7, 0.4, -1.25), Vector3(0.7, 0.4, -1.25), Vector3(-0.95, 0.82, 0.7), Vector3(0.95, 0.82, 0.7)]
			flames = [Vector3(-0.25, 0.7, 1.4), Vector3(0.25, 0.7, 1.4)]
		"formula":
			var nose := [[-2.02, 0.1, 0.3, 0.42], [-1.5, 0.17, 0.32, 0.56], [-0.8, 0.3, 0.27, 0.72], [-0.2, 0.42, 0.24, 0.8], [0.45, 0.44, 0.24, 0.84], [1.15, 0.27, 0.28, 0.74], [1.65, 0.12, 0.38, 0.58]]
			B.loft(st, nose, col, 0.65)
			B.stripe(st, nose.slice(0, 4), 0.14, Color.WHITE)
			B.cockpit(w, st, 0, 0.8, 0.02, 0.33, 0.46)
			_b(w, st, 0, 0.22, 0.2, 1.3, 0.06, 2.5, DARK)
			B.loft(st, [[0.36, 0.13, 0.8, 1.42], [0.6, 0.2, 0.75, 1.46], [1.1, 0.12, 0.7, 1.18], [1.6, 0.04, 0.6, 0.8]], col, 0.8, 14)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.9, 1.0, 0.3)), Vector3(0, 1.31, 0.37)), 0.12, Color("0c0c12"), 9, 5)
			B.slab(st, [Vector3(0, 0.75, 0.8), Vector3(0, 1.36, 0.7), Vector3(0, 1.2, 1.5), Vector3(0, 0.7, 1.6)], Vector3(0.018, 0, 0), light)
			for sx in [-1.0, 1.0]:
				B.loft(st, [[-0.3, 0.16, 0.3, 0.66], [-0.05, 0.24, 0.26, 0.72], [0.6, 0.22, 0.26, 0.64], [1.2, 0.08, 0.28, 0.44]], light, 0.55, 14, 3, sx * 0.62)
				_b(w, st, sx * 0.62, 0.5, -0.31, 0.24, 0.24, 0.03, Color("0c0c12"))
				# wings at both ends, in three blades
				for k in 3:
					w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.12 + k * 0.16), Vector3(sx * 0.56, 0.27 + k * 0.07, -2.08 + k * 0.17)), Vector3(0.82, 0.025, 0.17), [Color.WHITE, col, shade][k])
				B.slab(st, [Vector3(sx * 0.98, 0.2, -2.18), Vector3(sx * 0.98, 0.46, -2.0), Vector3(sx * 0.98, 0.52, -1.66), Vector3(sx * 0.98, 0.2, -1.66)], Vector3(0.018, 0, 0), col)
				B.slab(st, [Vector3(sx * 0.74, 0.6, 1.4), Vector3(sx * 0.74, 1.4, 1.32), Vector3(sx * 0.74, 1.4, 1.86), Vector3(sx * 0.74, 0.7, 1.8)], Vector3(0.02, 0, 0), col)
				for q in [[-1.3, 0.2, 0.52], [1.1, 0.24, 0.5]]:       # the wishbones
					for e in [-0.18, 0.18]:
						w.rod(st, Vector3(sx * q[1], q[2] + 0.06, q[0] + e * 1.4), Vector3(sx * 0.86, 0.42, q[0]), 0.025, DARK, 5)
				w.rod(st, Vector3(sx * 0.38, 0.8, -0.28), Vector3(sx * 0.55, 0.94, -0.3), 0.018, DARK, 4)
				w.rbox(st, w.at(sx * 0.6, 0.96, -0.29), Vector3(0.18, 0.1, 0.07), col, 0.03)
				# the halo
				w.rod(st, Vector3(sx * 0.35, 0.85, 0.32), Vector3(sx * 0.3, 1.0, -0.25), 0.035, DARK, 6)
				w.rod(st, Vector3(sx * 0.3, 1.0, -0.25), Vector3(0, 1.0, -0.52), 0.035, DARK, 6)
			w.rod(st, Vector3(0, 1.0, -0.52), Vector3(0, 0.74, -0.72), 0.03, DARK, 6)
			w.box(st, Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, 1.3, 1.6)), Vector3(1.46, 0.035, 0.34), col)
			w.box(st, Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 1.4, 1.8)), Vector3(1.46, 0.03, 0.16), Color.WHITE)
			w.box(st, w.at(0, 0.78, 1.68), Vector3(1.44, 0.03, 0.22), shade)
			w.rod(st, Vector3(0, 0.6, 1.5), Vector3(0, 1.28, 1.6), 0.03, DARK, 6)
			for k in 5:
				_b(w, st, -0.4 + k * 0.2, 0.32, 1.6, 0.025, 0.22, 0.36, DARK)
			w.rbox(glow, w.at(0, 0.5, 1.72), Vector3(0.12, 0.16, 0.05), B.RED, 0.02)
			_driver(w, st, 0, 0.0, 0.05, col, skull, false)
			wheels = [Vector3(-0.95, 0.4, -1.3), Vector3(0.95, 0.4, -1.3), Vector3(-0.98, 0.44, 1.1), Vector3(0.98, 0.44, 1.1)]
			flames = [Vector3(0, 0.62, 1.75)]
			shadow = Vector2(2.2, 3.9)
		"bus":
			B.loft(st, [[-1.8, 0.74, 0.46, 1.34], [-1.62, 0.8, 0.42, 1.42], [1.62, 0.8, 0.42, 1.42], [1.78, 0.76, 0.46, 1.4]], col, 0.28, 20, 1)
			B.loft(st, [[-1.76, 0.66, 2.3, 2.46], [-1.55, 0.78, 2.28, 2.6], [1.58, 0.78, 2.28, 2.6], [1.76, 0.7, 2.3, 2.5]], col, 0.45, 18, 1)
			_b(w, st, 0, 1.42, 0, 1.5, 0.05, 3.3, Color("23232b"))
			for sx in [-1.0, 1.0]:
				for k in 6:       # the pillars between the windows
					var z := -1.62 + k * 0.645
					w.rbox(st, w.at(sx * 0.76, 1.86, z), Vector3(0.07, 0.94, 0.1), col, 0.03)
				_b(w, st, sx * 0.8, 1.0, 0, 0.03, 0.12, 3.2, Color.WHITE)
				_b(w, st, sx * 0.8, 0.82, 0, 0.03, 0.05, 3.2, DARK)
				B.arch(w, st, sx * 0.8, 0.42, -1.15, 0.52, 0.14, DARK, 0.05, PI - 0.05)
				B.arch(w, st, sx * 0.8, 0.42, 1.1, 0.52, 0.14, DARK, 0.05, PI - 0.05)
				B.lamp(w, st, glow, sx * 0.55, 0.84, -1.82, 0.12)
				w.ball(glow, w.at(sx * 0.56, 2.46, -1.7), 0.07, Color("ffb52e"), 7, 4)
				B.tail(w, st, glow, sx * 0.6, 1.22, 1.79, 0.16, 0.2)
				w.ball(glow, w.at(sx * 0.56, 2.44, 1.72), 0.065, B.RED, 7, 4)
				w.rod(st, Vector3(sx * 0.76, 2.1, -1.68), Vector3(sx * 0.98, 2.0, -1.85), 0.022, DARK, 5)
				w.rbox(st, w.at(sx * 1.0, 1.86, -1.86), Vector3(0.12, 0.28, 0.06), DARK, 0.03)
				w.rbox(st, w.at(sx * 0.72, 1.86, 1.68), Vector3(0.1, 0.94, 0.1), col, 0.03)
			w.rbox(glow, w.at(0, 2.42, -1.8), Vector3(0.7, 0.12, 0.04), Color("ffb52e"), 0.015)      # where it goes
			B.grille(w, st, 0, 0.88, -1.83, 0.56, 0.24, 4, false, DARK)
			w.rbox(st, w.at(0, 0.52, -1.86), Vector3(1.6, 0.16, 0.14), B.CHROME, 0.05)
			w.rbox(st, w.at(0, 0.52, 1.84), Vector3(1.56, 0.16, 0.12), DARK, 0.05)
			# the back: the emergency door and the motor's slats
			w.rbox(st, w.at(0, 1.12, 1.79), Vector3(0.66, 0.5, 0.04), light, 0.015)
			for k in 4:
				_b(w, st, 0, 0.96 + k * 0.1, 1.815, 0.5, 0.035, 0.02, DARK)
			for x in [-0.33, 0.33]:
				w.rbox(st, w.at(x, 1.86, 1.7), Vector3(0.06, 0.94, 0.07), col, 0.02)
			B.plate(w, st, 0.7, 1.8, col)
			w.rbox(st, w.at(0, 2.62, 0.5), Vector3(0.7, 0.1, 0.8), light, 0.04)
			w.rod(st, Vector3(-0.8, 1.2, -0.6), Vector3(-1.02, 1.2, -0.6), 0.02, DARK, 4)        # the stop sign
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(-1.12, 1.2, -0.57)), 0.17, 0.17, 0.04, Color("d8321e"), 8)
			_b(w, st, -1.12, 1.2, -0.62, 0.2, 0.05, 0.02, Color.WHITE)
			for q in [[-0.4, -0.2, "8a5a34", "2a1a12"], [0.4, 0.15, "e9b98a", "d9a02a"], [-0.36, 0.95, "f0c8a0", "8a2a1a"], [0.38, 1.1, "6a4226", "15151b"]]:     # passengers
				w.rbox(st, w.at(q[0], 1.55, q[1]), Vector3(0.44, 0.34, 0.26), [Color("3aa0ff"), Color("e23b2e"), Color("9be22d"), Color("a35bd6")][int(absf(q[1]) * 10.0) % 4], 0.1)
				w.ball(st, w.at(q[0], 1.88, q[1]), 0.19, Color(q[2]), 9, 6)
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1.05, 0.8, 1.05)), Vector3(q[0], 1.95, q[1] + 0.03)), 0.19, Color(q[3]), 9, 5)
			_driver(w, st, -0.32, 0.82, -1.1, col, skull)
			wheels = [Vector3(-0.82, 0.42, -1.15), Vector3(0.82, 0.42, -1.15), Vector3(-0.82, 0.42, 1.1), Vector3(0.82, 0.42, 1.1)]
			flames = [Vector3(-0.5, 0.45, 1.85), Vector3(0.5, 0.45, 1.85)]
		"monster":
			var hull := [[-1.66, 0.66, 1.2, 1.56], [-1.45, 0.76, 1.14, 1.72], [-0.6, 0.8, 1.12, 1.82], [-0.35, 0.8, 1.12, 1.76], [0.6, 0.8, 1.12, 1.68], [1.62, 0.76, 1.16, 1.68]]
			B.loft(st, hull, col, 0.42)
			B.cab(w, st, 0.7, 1.76, 2.62, -0.5, 0.62, col, 0.3)
			_b(w, st, 0, 1.76, 0.05, 1.3, 0.08, 1.0, Color("15151b"))
			w.rbox(st, w.at(0, 1.8, -1.02), Vector3(0.44, 0.24, 0.5), DARK, 0.08)      # the scoop
			w.box(st, w.at(0, 1.82, -1.28), Vector3(0.34, 0.12, 0.02), Color("ff7a1a"))
			B.grille(w, st, 0, 1.42, -1.67, 0.6, 0.22, 5, true)
			w.rbox(st, w.at(0, 1.14, -1.68), Vector3(1.5, 0.16, 0.16), B.CHROME, 0.06)
			w.rbox(st, w.at(0, 1.14, 1.68), Vector3(1.5, 0.16, 0.14), B.CHROME, 0.05)
			_b(w, st, 0, 1.0, 0, 0.7, 0.16, 2.9, DARK)
			_b(w, st, 0, 1.7, 1.12, 1.3, 0.04, 0.85, Color("23232b"))
			for sz in [-1.1, 1.1]:
				w.rod(st, Vector3(-1.0, 0.9, sz), Vector3(1.0, 0.9, sz), 0.1, Color("7c828d"), 9)
				w.ball(st, w.at(0, 0.9, sz), 0.24, Color("7c828d"), 10, 6)
				for sx in [-1.0, 1.0]:
					B.spring(w, st, Vector3(sx * 0.62, 0.92, sz), Vector3(sx * 0.5, 1.4, sz), Color("ffd23f"), 0.11)
					w.rod(st, Vector3(sx * 0.7, 0.88, sz), Vector3(sx * 0.32, 1.02, sz * 0.25), 0.045, Color("ffd23f"), 6)
			for sx in [-1.0, 1.0]:
				B.lamp(w, st, glow, sx * 0.52, 1.44, -1.68, 0.13)
				B.tail(w, st, glow, sx * 0.6, 1.44, 1.66, 0.14, 0.2)
				B.licks(st, sx, 0.785, 1.44, -1.0, 0.72)
				w.rod(st, Vector3(sx * 0.6, 1.6, 0.85), Vector3(sx * 0.6, 2.5, 0.95), 0.07, B.CHROME, 9)
				w.rod(st, Vector3(sx * 0.6, 2.46, 0.95), Vector3(sx * 0.6, 2.62, 1.08), 0.08, DARK, 9)
			for k in 4:
				B.lamp(w, st, glow, k * 0.3 - 0.45, 2.78, -0.12, 0.085, DARK)
			B.plate(w, st, 1.4, 1.65, col)
			B.wheel_of(w, st, 0, 1.94, -0.28)
			_driver(w, st, 0, 1.18, 0.2, col, skull)
			wheels = [Vector3(-1.1, 0.9, -1.1), Vector3(1.1, 0.9, -1.1), Vector3(-1.1, 0.9, 1.1), Vector3(1.1, 0.9, 1.1)]
			flames = [Vector3(-0.4, 1.0, 1.65), Vector3(0.4, 1.0, 1.65)]
			shadow = Vector2(2.9, 3.8)
		"sofa":
			w.rbox(st, w.at(0, 0.7, 0), Vector3(1.96, 0.36, 1.7), shade, 0.1)
			_b(w, st, 0, 0.5, 0, 1.9, 0.08, 1.62, Color("5a3a26"))
			w.rbox(st, Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0, 1.36, 0.78)), Vector3(1.9, 1.12, 0.34), col, 0.15)
			w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.95, 1.9, 0.84)), 0.17, 0.17, 1.9, col, 14)
			for sx in [-1.0, 1.0]:
				w.rbox(st, w.at(sx * 0.9, 1.05, -0.04), Vector3(0.28, 0.6, 1.62), col, 0.1)
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.9, 1.36, -0.87)), 0.2, 0.2, 1.66, col, 14)
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(sx * 0.9, 1.36, -0.85)), 0.15, 0.15, 0.04, light, 14)
				w.ball(st, w.at(sx * 0.9, 1.36, -0.89), 0.05, GOLD, 7, 4)
				w.rbox(st, w.at(sx * 0.39, 0.98, -0.12), Vector3(0.76, 0.26, 1.3), light, 0.11)
				w.rbox(st, Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(sx * 0.39, 1.42, 0.55)), Vector3(0.76, 0.74, 0.24), light, 0.11)
				for k in 4:      # buttons sewn into the back
					w.ball(st, w.at(sx * (0.24 + 0.3 * (k % 2)), 1.3 + 0.26 * (k / 2), 0.425 + 0.045 * (k / 2)), 0.035, shade, 6, 4)
					w.ball(st, w.at(sx * (0.22 + 0.45 * (k % 2)), 1.15 + 0.4 * (k / 2), 0.935 + 0.04 * (k / 2)), 0.035, shade, 6, 4)
				for z in [-0.62, 0.68]:
					w.rod(st, Vector3(sx * 0.7, 0.5, z), Vector3(sx * 0.82, 0.3, z), 0.05, GOLD, 7)
				B.tail(w, st, glow, sx * 0.8, 0.7, 0.88, 0.14, 0.1)
				B.lamp(w, st, glow, sx * 0.62, 0.7, -0.9, 0.09, GOLD)
			# a knitted blanket over the back, a cushion, a bowl of popcorn, a standing lamp
			for k in 5:
				var tone: Color = [Color("f4f0e0"), Color("e23b2e"), Color("ffd23f"), Color("3aa0ff"), Color("f4f0e0")][k]
				w.rbox(st, Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(-0.62 + k * 0.13, 1.6, 0.975)), Vector3(0.13, 0.86, 0.04), tone, 0.015)
				w.box(st, w.at(-0.62 + k * 0.13, 2.08, 0.84), Vector3(0.13, 0.03, 0.26), tone)
				w.box(st, Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(-0.62 + k * 0.13, 1.12, 0.93)), Vector3(0.05, 0.12, 0.03), tone)
			w.rbox(st, Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, -0.3), Vector3(-0.5, 1.34, 0.3)), Vector3(0.5, 0.5, 0.18), Color("ffd23f"), 0.085)
			w.cyl(st, w.at(-0.35, 1.12, -0.38), 0.13, 0.19, 0.18, Color("e23b2e"), 12)
			for k in 7:
				w.ball(st, w.at(-0.35 + sin(k * 2.4) * 0.1, 1.33 + (k % 2) * 0.04, -0.38 + cos(k * 2.4) * 0.1), 0.06, Color("fff0c0"), 6, 4)
			w.rod(st, Vector3(-0.98, 0.6, 0.98), Vector3(-0.98, 2.35, 0.98), 0.03, GOLD, 7)
			w.cyl(glow, w.at(-0.98, 2.25, 0.98), 0.3, 0.17, 0.3, Color("ffdf9a"), 14)
			B.wheel_of(w, st, 0.42, 1.5, -0.62)
			w.rod(st, Vector3(0.42, 1.4, -0.7), Vector3(0.42, 0.8, -0.86), 0.035, DARK, 6)
			_driver(w, st, 0.42, 1.05, 0.02, col, skull)
			wheels = [Vector3(-0.85, 0.28, -0.7), Vector3(0.85, 0.28, -0.7), Vector3(-0.85, 0.28, 0.75), Vector3(0.85, 0.28, 0.75)]
			flames = [Vector3(-0.5, 0.62, 1.0), Vector3(0.5, 0.62, 1.0)]
			shadow = Vector2(2.3, 2.2)
		"cart":
			# a wire basket that leans outwards: thick frames, thin wires, a coloured handle and sign
			var wire := Color("98a0ac")
			var lowc := [Vector3(-0.5, 0.78, -0.95), Vector3(0.5, 0.78, -0.95), Vector3(0.56, 0.78, 0.9), Vector3(-0.56, 0.78, 0.9)]
			var topc := [Vector3(-0.6, 1.62, -1.25), Vector3(0.6, 1.62, -1.25), Vector3(0.7, 1.74, 0.98), Vector3(-0.7, 1.74, 0.98)]
			for i in 4:
				var j := (i + 1) % 4
				w.rod(st, lowc[i], lowc[j], 0.04, wire, 6)
				w.rod(st, topc[i], topc[j], 0.05, wire, 6)
				w.rod(st, lowc[i], topc[i], 0.04, wire, 6)
				w.rod(st, lowc[i].lerp(topc[i], 0.5), lowc[j].lerp(topc[j], 0.5), 0.022, wire, 5)
				var n := 5 if i % 2 == 0 else 9
				for k in range(1, n):
					w.rod(st, lowc[i].lerp(lowc[j], float(k) / n), topc[i].lerp(topc[j], float(k) / n), 0.018, wire, 4)
			_b(w, st, 0, 0.77, 0, 1.0, 0.04, 1.8, Color("6f7682"))
			for sx in [-1.0, 1.0]:      # the frame underneath, a shelf, the four forks
				w.rod(st, Vector3(sx * 0.52, 0.36, -0.95), Vector3(sx * 0.54, 0.42, 0.95), 0.04, wire, 6)
				w.rod(st, Vector3(sx * 0.54, 0.42, 0.95), Vector3(sx * 0.62, 1.74, 1.1), 0.045, wire, 6)
				w.rod(st, Vector3(sx * 0.52, 0.36, -0.9), Vector3(sx * 0.5, 0.78, -0.55), 0.035, wire, 6)
				w.rod(st, Vector3(sx * 0.7, 1.74, 0.98), Vector3(sx * 0.66, 1.92, 1.32), 0.045, wire, 6)
				B.lamp(w, st, glow, sx * 0.42, 1.12, -1.18, 0.09)
				B.tail(w, st, glow, sx * 0.5, 0.62, 1.03, 0.1, 0.08)
			w.rod(st, Vector3(-0.72, 1.92, 1.32), Vector3(0.72, 1.92, 1.32), 0.075, col, 10)
			w.rbox(st, w.at(0, 1.4, -1.24), Vector3(0.8, 0.3, 0.05), col, 0.02)
			w.rbox(st, w.at(0, 1.4, -1.275), Vector3(0.5, 0.09, 0.02), Color.WHITE, 0.008)
			w.rbox(st, w.at(0, 1.36, 1.03), Vector3(0.9, 0.34, 0.05), col, 0.02)
			w.rbox(st, w.at(0, 1.36, 1.06), Vector3(0.56, 0.1, 0.02), Color.WHITE, 0.008)
			_b(w, st, 0, 0.42, 0.1, 0.98, 0.04, 1.5, Color("6f7682"))
			w.rbox(st, w.at(0, 0.58, 0.35), Vector3(0.7, 0.28, 0.6), Color("b98a4e"), 0.03)
			_b(w, st, 0, 0.58, 0.35, 0.72, 0.29, 0.08, Color("e8d8b0"))
			# the shopping
			w.rbox(st, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.3, 1.28, -0.75)), Vector3(0.32, 0.66, 0.16), Color("ffb52e"), 0.02)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 1, 0.3)), Vector3(-0.33, 1.34, -0.85)), 0.11, Color("e23b2e"), 9, 5)
			w.rbox(st, w.at(0.3, 1.12, -0.8), Vector3(0.24, 0.46, 0.24), Color("f4f6fa"), 0.03)
			w.cyl(st, w.at(0.3, 1.34, -0.8), 0.13, 0.02, 0.16, Color("3aa0ff"), 4)
			w.rod(st, Vector3(0.05, 1.0, -0.55), Vector3(0.2, 1.95, -0.8), 0.08, Color("d9a050"), 9, 0.06)
			for k in 3:
				w.ball(st, w.at(-0.12 + k * 0.17, 1.0 + (k % 2) * 0.1, -0.5), 0.12, [Color("ff7a1a"), Color("5ac02a"), Color("e23b2e")][k], 9, 6)
			_driver(w, st, 0, 0.85, 0.3, col, skull)
			wheels = [Vector3(-0.55, 0.22, -0.8), Vector3(0.55, 0.22, -0.8), Vector3(-0.55, 0.22, 0.8), Vector3(0.55, 0.22, 0.8)]
			flames = [Vector3(-0.3, 0.6, 1.2), Vector3(0.3, 0.6, 1.2)]
			shadow = Vector2(1.6, 2.6)
		"bathtub":
			B.loft(st, [[-1.42, 0.22, 0.95, 1.36], [-1.25, 0.5, 0.68, 1.38], [-0.75, 0.72, 0.52, 1.38], [0.6, 0.74, 0.5, 1.38], [1.2, 0.56, 0.6, 1.38], [1.42, 0.24, 0.9, 1.36]], col, 0.7, 20)
			w.ring(st, Transform3D(Basis.from_scale(Vector3(0.77, 1.0, 1.47)), Vector3(0, 1.4, 0)), 1.0, 0.075, Color("f4f6fa"), 28, 7)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.72, 0.04, 1.4)), Vector3(0, 1.38, 0)), 1.0, Color("5ec4f2"), 20, 3)
			for sx in [-1.0, 1.0]:
				for z in [-0.72, 0.72]:       # lion's feet hold the axles
					w.rod(st, Vector3(sx * 0.6, 0.7, z), Vector3(sx * 0.62, 0.34, z), 0.11, GOLD, 8, 0.07)
					w.ball(st, w.at(sx * 0.63, 0.66, z), 0.13, GOLD, 8, 5)
				w.cyl(st, w.at(sx * 0.2, 1.4, 1.36), 0.035, 0.035, 0.16, B.CHROME, 8)
				w.rod(st, Vector3(sx * 0.2 - 0.09, 1.58, 1.36), Vector3(sx * 0.2 + 0.09, 1.58, 1.36), 0.035, B.CHROME, 6)
				w.ball(st, w.at(sx * 0.2, 1.62, 1.36), 0.045, Color("e23b2e") if sx < 0.0 else Color("3aa0ff"), 7, 4)
				B.lamp(w, st, glow, sx * 0.34, 1.05, -1.34, 0.1, GOLD)
				B.tail(w, st, glow, sx * 0.34, 1.0, 1.35, 0.12, 0.1)
				w.ring(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(sx * 0.76, 1.0, 0)), 0.13, 0.025, GOLD, 14, 5)
			# the shower on its pole
			w.rod(st, Vector3(0, 1.35, 1.44), Vector3(0, 2.55, 1.44), 0.04, B.CHROME, 8)
			w.rod(st, Vector3(0, 2.55, 1.44), Vector3(0, 2.62, 0.95), 0.035, B.CHROME, 8)
			w.cyl(st, w.at(0, 2.5, 0.92), 0.2, 0.06, 0.13, B.CHROME, 14)
			for k in 5:
				w.rod(st, Vector3(sin(k * 1.3) * 0.1, 2.46, 0.92 + cos(k * 1.3) * 0.1), Vector3(sin(k * 1.3) * 0.14, 2.28, 0.9 + cos(k * 1.3) * 0.14), 0.014, Color("9fe0ff"), 4)
			w.rbox(st, w.at(0.02, 1.12, 1.47), Vector3(0.34, 0.6, 0.05), Color("f4f0e0"), 0.02)     # a towel
			_b(w, st, 0.02, 0.94, 1.5, 0.35, 0.05, 0.02, col.darkened(0.2))
			for k in 16:       # foam round the bather
				var a := k * 2.4
				var far := 0.42 + 0.12 * (k % 3)
				w.ball(st, w.at(sin(a) * far, 1.43 + 0.05 * (k % 3), -0.35 + cos(a) * far * 1.7), 0.13 + 0.035 * (k % 4), Color("cfdde8"), 8, 5)
			_driver(w, st, 0, 1.0, 0.35, col, skull, false)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.8, 1.3)), Vector3(0.25, 1.52, -0.95)), 0.16, Color("ffd23f"), 10, 6)
			w.ball(st, w.at(0.25, 1.71, -1.06), 0.11, Color("ffd23f"), 9, 6)
			w.rbox(st, w.at(0.25, 1.69, -1.18), Vector3(0.09, 0.04, 0.09), Color("ff7a1a"), 0.015)
			w.rbox(st, Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.74, 1.5, -0.2)), Vector3(0.16, 0.1, 0.28), Color("ffb84a"), 0.04)
			w.rod(st, Vector3(0.74, 1.46, 0.0), Vector3(0.78, 1.78, 0.35), 0.03, Color("b98a4e"), 6)
			wheels = [Vector3(-0.65, 0.3, -0.95), Vector3(0.65, 0.3, -0.95), Vector3(-0.65, 0.3, 0.95), Vector3(0.65, 0.3, 0.95)]
			flames = [Vector3(-0.3, 0.8, 1.4), Vector3(0.3, 0.8, 1.4)]
			shadow = Vector2(1.9, 3.0)
		"duck":
			B.loft(st, [[-1.15, 0.3, 0.7, 1.35], [-0.8, 0.68, 0.48, 1.5], [-0.1, 0.86, 0.4, 1.4], [0.7, 0.76, 0.46, 1.36], [1.25, 0.42, 0.72, 1.5], [1.62, 0.14, 1.3, 1.72]], col, 0.95, 22, 4)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.78, 1.0, 0.85)), Vector3(0, 1.45, -0.82)), 0.5, col, 16, 9)
			w.ball(st, w.at(0, 2.0, -0.92), 0.52, col, 18, 10)
			for k in 3:       # a tuft on top
				w.rod(st, Vector3(0, 2.45, -0.86 + k * 0.08), Vector3((k - 1) * 0.1, 2.7 - 0.05 * k, -0.72 + k * 0.14), 0.05, col, 6, 0.01)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.15, 0.36, 1.1)), Vector3(0, 1.93, -1.46)), 0.25, Color("ff7a1a"), 12, 6)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 0.26, 0.9)), Vector3(0, 1.82, -1.4)), 0.24, Color("d95a08"), 12, 5)
			# a striped swimming ring
			for k in 16:
				var a0 := TAU * k / 16.0
				var a1 := TAU * (k + 1) / 16.0
				w.rod(st, Vector3(cos(a0) * 0.9, 0.86, 0.12 + sin(a0) * 1.18), Vector3(cos(a1) * 0.9, 0.86, 0.12 + sin(a1) * 1.18), 0.13, Color("e23b2e") if (k / 2) % 2 == 0 else Color.WHITE, 8)
			for sx in [-1.0, 1.0]:
				w.ball(st, w.at(sx * 0.24, 2.12, -1.32), 0.13, Color.WHITE, 10, 6)
				w.ball(st, w.at(sx * 0.25, 2.12, -1.41), 0.075, Color("0a0a0a"), 9, 5)
				w.ball(st, w.at(sx * 0.27, 2.16, -1.475), 0.022, Color.WHITE, 5, 3)
				w.ball(st, Transform3D(Basis.from_scale(Vector3(0.5, 0.7, 0.7)), Vector3(sx * 0.42, 1.9, -1.18)), 0.11, Color("ff8a5a"), 8, 5)
				for k in 3:       # a wing of three feathers
					w.ball(st, Transform3D(Basis(Vector3.RIGHT, 0.12 + 0.2 * k).scaled(Vector3(0.3, 0.5 - 0.09 * k, 1.0)), Vector3(sx * (0.8 + 0.035 * k), 1.24 - 0.09 * k, 0.12 + 0.14 * k)), 0.5, col.darkened(0.07 + 0.09 * k), 12, 6)
				B.tail(w, st, glow, sx * 0.24, 0.86, 1.36, 0.12, 0.1)
			B.cockpit(w, st, 0, 1.42, 0.35, 0.42, 0.42, shade)
			_driver(w, st, 0, 1.05, 0.4, col, skull)
			wheels = [Vector3(-0.7, 0.3, -0.8), Vector3(0.7, 0.3, -0.8), Vector3(-0.7, 0.3, 0.9), Vector3(0.7, 0.3, 0.9)]
			flames = [Vector3(0, 0.95, 1.5)]
			shadow = Vector2(2.0, 3.0)
		"tank":
			B.loft(st, [[-1.66, 0.6, 0.72, 0.9], [-1.1, 0.66, 0.5, 1.16], [0.9, 0.66, 0.48, 1.18], [1.55, 0.62, 0.6, 1.1]], col, 0.3, 18, 1)
			for sx in [-1.0, 1.0]:
				B.track(w, st, sx * 0.88, 0.45, 3.35, 0.8, 0.44)
				for k in 4:
					w.cyl(st, Transform3D(Basis(Vector3.BACK, sx * -PI / 2.0), Vector3(sx * 0.7, 0.33, -0.72 + k * 0.48)), 0.22, 0.22, 0.36, shade, 14)
					w.cyl(st, Transform3D(Basis(Vector3.BACK, sx * -PI / 2.0), Vector3(sx * 1.05, 0.33, -0.72 + k * 0.48)), 0.09, 0.09, 0.04, B.CHROME, 10)
				w.rbox(st, w.at(sx * 0.88, 0.97, 0), Vector3(0.54, 0.09, 3.3), col, 0.03)
				for k in 5:
					w.rbox(st, w.at(sx * 1.13, 0.84, -1.2 + k * 0.6), Vector3(0.05, 0.26, 0.54), col if k % 2 == 0 else shade, 0.02)
				B.lamp(w, st, glow, sx * 0.88, 1.1, -1.55, 0.1)
				B.tail(w, st, glow, sx * 0.88, 0.8, 1.68, 0.14, 0.1)
				w.rod(st, Vector3(sx * 0.42, 0.95, 1.3), Vector3(sx * 0.42, 1.12, 1.74), 0.085, DARK, 9, 0.1)
				w.rbox(st, w.at(sx * 0.88, 1.12, 1.0), Vector3(0.3, 0.24, 0.5), Color("6a6248"), 0.05)     # boxes on the mudguards
			B.loft(st, [[-0.72, 0.38, 1.18, 1.44], [-0.45, 0.56, 1.14, 1.62], [0.35, 0.62, 1.14, 1.66], [0.95, 0.44, 1.18, 1.56]], light, 0.6, 20)
			w.rbox(st, w.at(0, 1.4, 1.05), Vector3(0.8, 0.26, 0.24), shade, 0.06)
			w.ball(st, w.at(0, 1.4, -0.72), 0.23, shade, 12, 7)
			w.rod(st, Vector3(0, 1.4, -0.7), Vector3(0, 1.46, -1.95), 0.1, Color("4a4d57"), 12, 0.085)
			w.rod(st, Vector3(0, 1.43, -1.25), Vector3(0, 1.44, -1.45), 0.13, Color("4a4d57"), 12)
			w.rod(st, Vector3(0, 1.455, -1.9), Vector3(0, 1.47, -2.14), 0.14, DARK, 12)
			w.cyl(st, w.at(0, 1.58, 0.2), 0.42, 0.38, 0.14, shade, 18)
			B.cockpit(w, st, 0, 1.72, 0.2, 0.34, 0.34)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, 1.25), Vector3(0, 1.98, 0.62)), 0.36, 0.36, 0.06, DARK, 18)      # the hatch, open
			w.rod(st, Vector3(-0.42, 1.55, 0.8), Vector3(-0.5, 2.75, 1.05), 0.016, DARK, 4)
			B.slab(st, [Vector3(-0.5, 2.72, 1.05), Vector3(-0.485, 2.45, 1.0), Vector3(-0.5, 2.56, 1.45)], Vector3(0.012, 0, 0), Color("ffd23f"))
			for q in [[-0.605, 1.4, 0.1, -1.0], [0.605, 1.4, 0.1, 1.0]]:      # a white star on the turret
				for k in 5:
					var a := TAU * k / 5.0
					var tip := Vector3(q[0], q[1] + cos(a) * 0.17, q[2] + sin(a) * 0.17)
					var l := Vector3(q[0], q[1] + cos(a + 1.25) * 0.075, q[2] + sin(a + 1.25) * 0.075)
					var r := Vector3(q[0], q[1] + cos(a - 1.25) * 0.075, q[2] + sin(a - 1.25) * 0.075)
					B.slab(st, [tip, l, r], Vector3(0.02, 0, 0), Color.WHITE)
			B.grille(w, st, 0, 0.86, 1.56, 0.5, 0.2, 4, false, shade, 1.0)
			_driver(w, st, 0, 1.3, 0.2, col, skull)
			wheels = [Vector3(-0.88, 0.32, -1.24), Vector3(0.88, 0.32, -1.24), Vector3(-0.88, 0.32, 1.24), Vector3(0.88, 0.32, 1.24)]
			flames = [Vector3(-0.42, 1.12, 1.75), Vector3(0.42, 1.12, 1.75)]
			shadow = Vector2(2.4, 3.5)
		"rocket":
			B.loft(st, [[-2.0, 0.02, 0.98, 1.02], [-1.75, 0.2, 0.8, 1.2], [-1.2, 0.46, 0.54, 1.46], [-0.75, 0.56, 0.44, 1.56]], col, 1.0, 22)
			B.loft(st, [[-0.75, 0.56, 0.44, 1.56], [-0.1, 0.61, 0.39, 1.61], [0.7, 0.6, 0.4, 1.6], [1.4, 0.46, 0.54, 1.46]], Color("eceff4"), 1.0, 22)
			for q in [[-0.72, 0.565], [0.62, 0.612], [1.3, 0.49]]:
				w.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.0, q[0])), q[1], 0.045, col, 24, 5)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.0, 1.38)), 0.3, 0.44, 0.36, Color("4a4d57"), 18)
			w.cyl(glow, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.0, 1.7)), 0.33, 0.33, 0.045, Color("8a3a12"), 18)
			for k in 3:       # swept fins
				var b := Basis(Vector3.BACK, k * TAU / 3.0)
				var pts: Array = []
				for v in [Vector3(0, 0.5, 0.35), Vector3(0, 1.08, 1.25), Vector3(0, 1.1, 1.72), Vector3(0, 0.42, 1.42)]:
					pts.append(Vector3(0, 1.0, 0) + b * v)
				B.slab(st, pts, b * Vector3(0.045, 0, 0), col)
			for sx in [-1.0, 1.0]:
				B.loft(st, [[-0.35, 0.02, 0.7, 0.74], [-0.05, 0.15, 0.57, 0.87], [0.9, 0.16, 0.56, 0.88], [1.15, 0.11, 0.61, 0.83]], col, 1.0, 12, 2, sx * 0.76)      # boosters
				w.cyl(glow, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.76, 0.72, 1.14)), 0.08, 0.08, 0.04, Color("ff8a2a"), 10)
				for k in 2:       # portholes
					var z := 0.3 + k * 0.5
					w.ring(st, Transform3D(Basis(Vector3.BACK, PI / 2.0 - sx * 0.25), Vector3(sx * 0.595, 1.16, z)), 0.12, 0.03, GOLD, 14, 5)
					w.ball(st, Transform3D(Basis.from_scale(Vector3(0.3, 1, 1)), Vector3(sx * 0.58, 1.16, z)), 0.11, Color("3a90d8"), 9, 5)
				w.rod(st, Vector3(0, 0.7, -0.7), Vector3(sx * 0.6, 0.3, -0.7), 0.05, DARK, 6)
				w.rod(st, Vector3(0, 0.7, 0.9), Vector3(sx * 0.6, 0.3, 0.9), 0.05, DARK, 6)
			B.cockpit(w, st, 0, 1.56, -0.28, 0.36, 0.48, GOLD)
			for k in 7:       # a low windscreen
				var a := -1.1 + k * 0.366
				w.rod(st, Vector3(sin(a) * 0.36, 1.56, -0.3 - cos(a) * 0.46), Vector3(sin(a) * 0.36, 1.84, -0.2 - cos(a) * 0.42), 0.022 if k in [0, 3, 6] else 0.012, Color("bfe8ff"), 5)
			_driver(w, st, 0, 0.92, -0.25, col, skull, true, false)
			wheels = [Vector3(-0.6, 0.3, -0.7), Vector3(0.6, 0.3, -0.7), Vector3(-0.6, 0.3, 0.9), Vector3(0.6, 0.3, 0.9)]
			flames = [Vector3(0, 1.0, 1.8), Vector3(0.76, 0.72, 1.2), Vector3(-0.76, 0.72, 1.2)]
			shadow = Vector2(1.8, 3.4)
		"coffin":
			var wood := Color("4a2a18").lerp(col.darkened(0.45), 0.35)
			var plan := [Vector3(-0.42, 0, -1.6), Vector3(0.42, 0, -1.6), Vector3(0.74, 0, -0.62), Vector3(0.44, 0, 1.6), Vector3(-0.44, 0, 1.6), Vector3(-0.74, 0, -0.62)]
			var lay := func(k: float, y: float) -> Array: return plan.map(func(v): return Vector3(v.x * k, y, v.z * k))
			B.slab(st, lay.call(1.0, 0.76), Vector3(0, 0.3, 0), wood)
			B.slab(st, lay.call(1.05, 0.5), Vector3(0, 0.05, 0), GOLD)
			B.slab(st, lay.call(1.05, 1.06), Vector3(0, 0.045, 0), GOLD)
			B.slab(st, lay.call(0.92, 1.09), Vector3(0, 0.03, 0), Color("6a1a4a"))      # velvet
			for k in 5:
				w.rbox(st, w.at(0, 1.12, 0.62 + k * 0.2), Vector3(0.98 - k * 0.09, 0.1, 0.19), Color("8a2462"), 0.045)
			# the lid stands open behind the driver, a bone cross on it
			var lid := Basis(Vector3.RIGHT, -1.28)
			var stood := func(k: float, up: float) -> Array: return plan.map(func(v): return Vector3(0, 1.56, 0.7) + lid * Vector3(v.x * k, up, (v.z + 0.35) * 0.47 * k))
			B.slab(st, stood.call(1.0, 0.0), lid * Vector3(0, 0.05, 0), wood)
			B.slab(st, stood.call(0.86, 0.04), lid * Vector3(0, 0.03, 0), col)
			B.slab(st, stood.call(0.86, -0.04), lid * Vector3(0, 0.03, 0), Color("6a1a4a"))
			var bone := Color("efe8d2")
			w.box(st, Transform3D(lid, Vector3(0, 1.6, 0.7) + lid * Vector3(0, 0.09, 0.0)), Vector3(0.12, 0.04, 0.8), bone)
			w.box(st, Transform3D(lid, Vector3(0, 1.6, 0.7) + lid * Vector3(0, 0.09, -0.17)), Vector3(0.56, 0.04, 0.13), bone)
			for sx in [-1.0, 1.0]:
				for z in [-0.2, 0.55]:      # handles
					var x: float = 0.74 - (z + 0.62) * 0.135
					w.rod(st, Vector3(sx * (x + 0.09), 0.76, z - 0.22), Vector3(sx * (x + 0.06), 0.76, z + 0.22), 0.035, GOLD, 7)
					for e in [-0.2, 0.2]:
						w.ball(st, w.at(sx * (x + 0.04), 0.76, z + e), 0.055, GOLD, 7, 4)
				# lanterns on the nose, organ pipes behind
				w.rod(st, Vector3(sx * 0.46, 0.95, -1.5), Vector3(sx * 0.52, 1.5, -1.55), 0.028, DARK, 6)
				w.cyl(st, w.at(sx * 0.52, 1.46, -1.55), 0.1, 0.1, 0.04, DARK, 8)
				w.cyl(glow, w.at(sx * 0.52, 1.5, -1.55), 0.075, 0.085, 0.2, Color("39ff14"), 8)
				w.cyl(st, w.at(sx * 0.52, 1.7, -1.55), 0.13, 0.0, 0.16, DARK, 8)
				for k in 3:
					var top := 1.75 - k * 0.24
					w.rod(st, Vector3(sx * (0.2 + k * 0.17), 0.7, 1.52), Vector3(sx * (0.28 + k * 0.22), top, 1.78 - k * 0.05), 0.06, B.CHROME, 9, 0.075)
				B.tail(w, st, glow, sx * 0.28, 0.72, 1.61, 0.14, 0.12)
			w.ball(st, w.at(0, 0.84, -1.62), 0.19, bone, 10, 6)       # a skull for a badge
			w.rbox(st, w.at(0, 0.67, -1.68), Vector3(0.2, 0.12, 0.14), bone, 0.04)
			for sx in [-1.0, 1.0]:
				w.ball(glow, w.at(sx * 0.075, 0.86, -1.78), 0.045, Color("39ff14"), 7, 4)
			B.plate(w, st, 0.62, 1.63, Color("2a2233"))
			B.wheel_of(w, st, 0, 1.36, -0.85)
			_driver(w, st, 0, 0.8, -0.3, col, true)
			wheels = [Vector3(-0.8, 0.42, -1.1), Vector3(0.8, 0.42, -1.1), Vector3(-0.72, 0.46, 1.1), Vector3(0.72, 0.46, 1.1)]
			flames = [Vector3(-0.25, 0.8, 1.75), Vector3(0.25, 0.8, 1.75)]
		"saucer":
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.27, 1.0)), Vector3(0, 0.95, 0)), 1.4, col, 28, 9)
			w.ring(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.8, 1.0)), Vector3(0, 0.95, 0)), 1.4, 0.09, B.CHROME, 32, 6)
			for k in 12:       # seams between its plates
				var b := Basis(Vector3.UP, k * TAU / 12.0)
				w.rod(st, b * Vector3(0.72, 1.275, 0), b * Vector3(1.28, 1.105, 0), 0.014, shade, 4)
			w.ring(st, w.at(0, 1.27, 0), 0.72, 0.07, B.CHROME, 26, 6)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.68, 0.05, 0.68)), Vector3(0, 1.28, 0)), 1.0, Color("1a1430"), 18, 3)
			# the dome: glass ribs, so whoever flies it can be seen
			for k in 4:
				var b := Basis(Vector3.UP, k * PI / 4.0 + PI / 8.0)
				for s in 8:
					var a0 := PI * s / 8.0
					var a1 := PI * (s + 1) / 8.0
					w.rod(st, Vector3(0, 1.27, 0) + b * Vector3(cos(a0) * 0.72, sin(a0) * 0.98, 0), Vector3(0, 1.27, 0) + b * Vector3(cos(a1) * 0.72, sin(a1) * 0.98, 0), 0.02, Color("9fe6ff"), 4)
			for k in 12:
				var b := Basis(Vector3.UP, (k + 0.5) * TAU / 12.0)
				w.cyl(st, Transform3D(Basis.IDENTITY, b * Vector3(1.12, 1.1, 0)), 0.12, 0.1, 0.06, DARK, 9)
				w.ball(glow, Transform3D(Basis.IDENTITY, b * Vector3(1.12, 1.17, 0)), 0.08, [Color("ffd23f"), Color("6bffb0"), Color("ff6bd0")][k % 3], 8, 4)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.72, 0)), 0.85, 0.6, 0.12, B.CHROME, 22)
			w.cyl(glow, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.62, 0)), 0.55, 0.4, 0.14, Color("6bffb0"), 18)
			for k in 3:
				var b := Basis(Vector3.UP, k * TAU / 3.0 + PI / 2.0)
				w.rod(st, b * Vector3(0.8, 0.72, 0), b * Vector3(1.02, 0.36, 0), 0.045, B.CHROME, 6)
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.45, 1)), b * Vector3(1.03, 0.34, 0)), 0.13, DARK, 9, 5)
				var side := Basis(Vector3.UP, k * TAU / 3.0 - PI / 2.0)      # stubby fins
				var pts: Array = [side * Vector3(0.95, 1.12, 0), side * Vector3(1.5, 1.42, 0), side * Vector3(1.6, 1.4, 0), side * Vector3(1.42, 0.98, 0)]
				B.slab(st, pts, side * Vector3(0, 0, 0.03), light)
			w.rod(st, Vector3(0, 2.2, 0), Vector3(0, 2.46, 0), 0.018, B.CHROME, 5)
			w.ball(glow, w.at(0, 2.5, 0), 0.075, Color("ff5a3a"), 8, 5)
			_driver(w, st, 0, 0.78, 0, col, skull)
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
			for sx in [-1.0, 1.0]:      # round shields on the sides, two banners behind
				w.cyl(st, Transform3D(Basis(Vector3.BACK, sx * -PI / 2.0), Vector3(sx * 0.8, 1.06, 0.12)), 0.27, 0.24, 0.07, GOLD, 18)
				w.cyl(st, Transform3D(Basis(Vector3.BACK, sx * -PI / 2.0), Vector3(sx * 0.86, 1.06, 0.12)), 0.19, 0.15, 0.04, shade, 18)
				w.ball(st, w.at(sx * 0.9, 1.06, 0.12), 0.07, GOLD, 9, 5)
				w.rod(st, Vector3(sx * 0.72, 0.6, 1.42), Vector3(sx * 0.8, 2.5, 1.56), 0.028, Color("6a4526"), 6)
				w.cyl(st, w.at(sx * 0.8, 2.48, 1.56), 0.06, 0.0, 0.2, GOLD, 6)
				B.slab(st, [Vector3(sx * 0.79, 2.4, 1.56), Vector3(sx * 0.42, 2.38, 1.58), Vector3(sx * 0.42, 1.6, 1.66), Vector3(sx * 0.6, 1.42, 1.68), Vector3(sx * 0.77, 1.6, 1.64)], Vector3(0, 0, 0.015), col)
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.6, 2.02, 1.61)), 0.1, 0.1, 0.03, GOLD, 12)
				w.ball(st, w.at(sx * 0.42 + sx * 0.12, 1.42, -1.72), 0.035, Color("0a0a0a"), 6, 4)
				w.rod(st, Vector3(sx * 0.42, 1.28, -1.86), Vector3(sx * 0.2, 1.5, -0.55), 0.014, Color("3a2414"), 4)
				B.tail(w, st, glow, sx * 0.55, 0.5, 1.5, 0.14, 0.08)
			_b(w, st, 0, 0.5, 1.5, 1.5, 0.16, 0.06, GOLD)
			_driver(w, st, 0, 0.75, 0.55, col, skull)
			wheels = [Vector3(-0.55, 0.3, -1.25), Vector3(0.55, 0.3, -1.25), Vector3(-0.98, 0.62, 0.65), Vector3(0.98, 0.62, 0.65)]
			flames = [Vector3(-0.4, 0.55, 1.5), Vector3(0.4, 0.55, 1.5)]
		"shark":
			# a back in the paint, a white belly, an open mouth full of teeth, real fins
			B.loft(st, [[-1.98, 0.14, 1.02, 1.2], [-1.7, 0.42, 0.84, 1.36], [-1.0, 0.68, 0.56, 1.56], [-0.1, 0.74, 0.46, 1.6], [0.8, 0.52, 0.56, 1.42], [1.4, 0.26, 0.76, 1.2], [1.75, 0.13, 0.88, 1.1]], col, 0.9, 22, 4)
			B.loft(st, [[-1.42, 0.36, 0.52, 0.8], [-1.0, 0.6, 0.44, 1.02], [-0.1, 0.69, 0.4, 1.04], [0.8, 0.48, 0.5, 1.0], [1.4, 0.23, 0.72, 0.98]], Color("eef2f6"), 0.9, 20, 3)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.42, 0.7)), Vector3(0, 0.84, -1.44)), 0.43, Color("7a1020"), 14, 6)
			for k in 11:
				var a := -1.25 + 2.5 * k / 10.0
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(sin(a) * 0.4, 0.98, -1.42 - cos(a) * 0.3)), 0.055, 0.0, 0.16, Color.WHITE, 5)
				w.cyl(st, w.at(sin(a) * 0.36, 0.68, -1.36 - cos(a) * 0.3), 0.05, 0.0, 0.14, Color.WHITE, 5)
			B.slab(st, [Vector3(0, 1.46, 0.5), Vector3(0, 1.9, 0.78), Vector3(0, 2.18, 1.12), Vector3(0, 1.98, 1.16), Vector3(0, 1.28, 1.14)], Vector3(0.045, 0, 0), shade)
			B.slab(st, [Vector3(0, 1.0, 1.5), Vector3(0, 1.5, 1.86), Vector3(0, 1.98, 2.2), Vector3(0, 1.56, 2.12), Vector3(0, 1.04, 1.8)], Vector3(0.045, 0, 0), shade)
			B.slab(st, [Vector3(0, 0.98, 1.55), Vector3(0, 0.7, 1.78), Vector3(0, 0.4, 2.02), Vector3(0, 0.72, 2.02), Vector3(0, 0.98, 1.8)], Vector3(0.045, 0, 0), shade)
			for sx in [-1.0, 1.0]:
				B.slab(st, [Vector3(sx * 0.62, 0.84, -0.42), Vector3(sx * 1.36, 0.56, 0.18), Vector3(sx * 1.4, 0.54, 0.34), Vector3(sx * 0.66, 0.8, 0.2)], Vector3(0, 0.035, 0), shade)
				w.ball(st, w.at(sx * 0.47, 1.26, -1.4), 0.12, Color.WHITE, 10, 6)
				w.ball(st, w.at(sx * 0.52, 1.27, -1.47), 0.075, Color("0a0a0a"), 9, 5)
				w.rbox(st, Transform3D(Basis(Vector3.BACK, sx * 0.45), Vector3(sx * 0.47, 1.38, -1.42)), Vector3(0.26, 0.05, 0.22), shade, 0.02)     # a cross brow
				for k in 4:       # gills
					w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(sx * (0.705 + 0.012 * k), 1.1, -0.78 + k * 0.13)), Vector3(0.05, 0.32, 0.035), shade.darkened(0.25))
				B.tail(w, st, glow, sx * 0.2, 0.86, 1.5, 0.1, 0.08)
			B.cockpit(w, st, 0, 1.55, -0.05, 0.42, 0.46)
			_driver(w, st, 0, 0.98, -0.02, col, skull)
			wheels = [Vector3(-0.72, 0.34, -0.95), Vector3(0.72, 0.34, -0.95), Vector3(-0.72, 0.36, 0.95), Vector3(0.72, 0.36, 0.95)]
			flames = [Vector3(-0.2, 0.75, 1.6), Vector3(0.2, 0.75, 1.6)]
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
			w.rod(st, Vector3(0, 0.95, 1.4), Vector3(0, 1.05, 2.1), 0.26, col, 12, 0.1)
			for k in 5:      # plates down the throat, a saddle, claws over the wheels
				w.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 1.62 - k * 0.2, -1.38 + k * 0.045 * k * 0.4)), Vector3(0.34 + 0.04 * k, 0.17, 0.1), Color("f0d48a").darkened(0.05 * (k % 2)), 0.04)
			B.cockpit(w, st, 0, 1.5, 0.02, 0.44, 0.44, GOLD)
			for sx in [-1.0, 1.0]:
				for z in [-0.8, 1.0]:
					w.ball(st, Transform3D(Basis.from_scale(Vector3(0.7, 1.0, 1.2)), Vector3(sx * 0.6, 0.72, z)), 0.3, shade, 10, 6)
				for k in 3:
					w.rod(st, Vector3(sx * (0.5 + k * 0.1), 0.66, -1.1), Vector3(sx * (0.5 + k * 0.1), 0.5, -1.36), 0.045, Color("f0e6d0"), 5, 0.0)
				for k in 6:   # scales along the flank
					w.ball(st, Transform3D(Basis.from_scale(Vector3(0.35, 1.0, 1.0)), Vector3(sx * (0.7 - 0.02 * absf(k - 2.5)), 1.04 + 0.1 * (k % 2), -0.35 + k * 0.24)), 0.11, light, 7, 4)
				B.tail(w, st, glow, sx * 0.34, 0.82, 1.5, 0.12, 0.08)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.3), Vector3(0, 1.06, 2.05)), 0.2, 0.0, 0.4, Color("ffd23f"), 4)
			_driver(w, st, 0, 1.0, 0.0, col, skull)
			wheels = [Vector3(-0.78, 0.38, -0.8), Vector3(0.78, 0.38, -0.8), Vector3(-0.82, 0.42, 1.0), Vector3(0.82, 0.42, 1.0)]
			flames = [Vector3(-0.3, 0.7, 1.6), Vector3(0.3, 0.7, 1.6)]
			shadow = Vector2(2.6, 3.8)
		"bumper":      # a fairground bumper car: a round tub in a fat rubber ring, a pole to the sparks overhead
			w.ring(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.42)), Vector3(0, 0.5, 0)), 1.05, 0.2, DARK, 30, 8)
			w.ring(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.4, 1.42)), Vector3(0, 0.62, 0)), 1.07, 0.1, B.CHROME, 30, 5)
			var tub := [[-1.42, 0.5, 0.42, 0.9], [-1.1, 0.86, 0.36, 1.12], [-0.3, 0.98, 0.34, 1.16], [0.7, 0.98, 0.34, 1.3], [1.25, 0.82, 0.36, 1.42], [1.5, 0.5, 0.5, 1.4]]
			B.loft(st, tub, col, 0.7, 20)
			B.stripe(st, tub.slice(0, 3), 0.3, Color.WHITE)
			B.cockpit(w, st, 0, 1.17, 0.15, 0.62, 0.66)
			w.rbox(st, Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 1.4, 0.86)), Vector3(1.0, 0.7, 0.16), shade, 0.07)      # the padded back
			for sx in [-1.0, 1.0]:
				B.lamp(w, st, glow, sx * 0.4, 0.98, -1.24, 0.12)
				B.tail(w, st, glow, sx * 0.5, 1.1, 1.46, 0.14, 0.1)
				w.ball(st, Transform3D(Basis.from_scale(Vector3(0.3, 1.0, 1.0)), Vector3(sx * 0.98, 0.9, -0.3)), 0.2, light, 8, 5)    # a number roundel
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.5, 0.4)), Vector3(0, 0.84, -1.42)), 0.3, Color("ffd23f"), 10, 5)
			w.rod(st, Vector3(0, 1.2, 1.3), Vector3(0, 2.75, 1.1), 0.035, B.CHROME, 7)           # the pole
			w.rod(st, Vector3(0, 2.75, 1.1), Vector3(0, 2.86, 0.7), 0.03, B.CHROME, 6)
			w.rbox(st, w.at(0, 2.88, 0.62), Vector3(0.3, 0.05, 0.22), DARK, 0.02)
			w.ball(glow, w.at(0, 2.96, 0.62), 0.09, Color("9fe0ff"), 7, 4)
			w.ball(glow, w.at(0.12, 3.0, 0.7), 0.045, Color("ffffff"), 5, 3)
			B.wheel_of(w, st, 0, 1.56, -0.4)
			_driver(w, st, 0, 0.92, 0.22, col, skull)
			wheels = [Vector3(-0.6, 0.26, -0.85), Vector3(0.6, 0.26, -0.85), Vector3(-0.6, 0.26, 0.85), Vector3(0.6, 0.26, 0.85)]
			flames = [Vector3(-0.3, 0.7, 1.62), Vector3(0.3, 0.7, 1.62)]
			shadow = Vector2(2.4, 3.3)
		"loco":        # a little steam engine: boiler, funnel, dome, cow-catcher, an open cab behind
			_b(w, st, 0, 0.56, 0.0, 1.5, 0.16, 3.3, DARK)
			w.rod(st, Vector3(0, 1.22, -1.6), Vector3(0, 1.22, 0.35), 0.6, col, 20)                # the boiler
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.35)), Vector3(0, 1.22, -1.6)), 0.6, shade, 18, 8)
			for z in [-1.3, -0.7, -0.1]:
				w.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.22, z)), 0.61, 0.03, GOLD, 22, 5)
			w.cyl(st, w.at(0, 1.74, -1.22), 0.16, 0.2, 0.5, DARK, 12)                              # the funnel
			w.cyl(st, w.at(0, 2.24, -1.22), 0.2, 0.3, 0.14, DARK, 12)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.85, 1.0)), Vector3(0, 1.84, -0.5)), 0.24, GOLD, 12, 6)      # the dome
			w.cyl(st, w.at(0, 1.78, 0.02), 0.07, 0.05, 0.22, GOLD, 8)                              # the whistle
			B.lamp(w, st, glow, 0, 1.9, -1.62, 0.16, GOLD)
			for sx in [-1.0, 1.0]:       # the cow-catcher
				for k in 4:
					w.rod(st, Vector3(sx * (0.1 + 0.2 * k), 0.82, -1.72), Vector3(sx * 0.06 * k, 0.24, -2.1 + 0.03 * k), 0.035, B.CHROME, 5)
				w.rod(st, Vector3(sx * 0.78, 0.84, -1.5), Vector3(sx * 0.78, 0.84, 0.3), 0.045, B.CHROME, 6)                 # running boards and rods
				w.rod(st, Vector3(sx * 0.82, 0.46, -1.0), Vector3(sx * 0.82, 0.5, 1.0), 0.04, B.CHROME, 6)
				w.rbox(st, w.at(sx * 0.7, 0.72, -1.1), Vector3(0.24, 0.3, 0.5), shade, 0.08)                               # cylinders
				B.tail(w, st, glow, sx * 0.5, 0.9, 1.72, 0.12, 0.12)
			B.cab(w, st, 0.74, 1.1, 2.3, 0.4, 1.6, col, 0.0)
			w.rbox(st, w.at(0, 0.98, 1.0), Vector3(1.46, 0.5, 1.3), col, 0.08)
			w.rbox(st, w.at(0, 1.2, 1.5), Vector3(1.1, 0.34, 0.4), Color("1c1c22"), 0.05)             # the coal
			for k in 5:
				w.ball(st, w.at(-0.36 + 0.18 * k, 1.42 + 0.03 * (k % 2), 1.5), 0.12, Color("15151b"), 6, 4)
			B.wheel_of(w, st, 0, 1.52, 0.5)
			_driver(w, st, 0, 0.92, 1.02, col, skull)
			wheels = [Vector3(-0.8, 0.4, -1.15), Vector3(0.8, 0.4, -1.15), Vector3(-0.8, 0.5, 0.95), Vector3(0.8, 0.5, 0.95)]
			flames = [Vector3(0, 2.5, -1.22), Vector3(0, 0.7, 1.9)]
			shadow = Vector2(2.1, 3.7)
		"longship":    # a Viking longship on wheels: a curved hull, a beast's head at the prow, shields, a striped sail
			var hull := [[-1.95, 0.08, 1.2, 1.5], [-1.6, 0.4, 0.62, 1.2], [-0.8, 0.8, 0.44, 1.08], [0.3, 0.86, 0.42, 1.06], [1.3, 0.62, 0.52, 1.16], [1.9, 0.12, 1.1, 1.5]]
			B.loft(st, hull, Color("8a5a30"), 0.75, 18)
			B.stripe(st, hull.slice(1, 5), 0.12, col)
			w.rod(st, Vector3(0, 1.45, -1.9), Vector3(0, 2.3, -2.12), 0.11, Color("8a5a30"), 8, 0.09)    # the prow rises to the head
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.8, 0.8, 1.3)), Vector3(0, 2.36, -2.14)), 0.2, col, 10, 6)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 2.5, -2.08)), 0.05, 0.0, 0.22, Color("f4f0e0"), 5)
			for sx in [-1.0, 1.0]:
				w.ball(glow, w.at(sx * 0.1, 2.4, -2.26), 0.04, Color("ffd23f"), 5, 3)
				for k in 4:              # the shields along the side
					var z := -0.95 + k * 0.62
					w.cyl(st, Transform3D(Basis(Vector3.FORWARD, sx * PI / 2.0), Vector3(sx * 0.84, 1.0, z)), 0.27, 0.27, 0.06, [col, Color("f4f0e0")][k % 2], 14)
					w.ball(st, w.at(sx * 0.92, 1.0, z), 0.08, B.CHROME, 6, 4)
				w.rod(st, Vector3(sx * 0.5, 1.1, 0.5), Vector3(sx * 1.35, 0.7, 0.9), 0.03, Color("b98a4e"), 5)          # an oar a side
				B.tail(w, st, glow, sx * 0.3, 0.9, 1.84, 0.1, 0.1)
			w.rod(st, Vector3(0, 1.45, 1.86), Vector3(0, 2.0, 2.08), 0.09, Color("8a5a30"), 8, 0.05)      # the curled stern
			w.rod(st, Vector3(0, 0.9, -0.5), Vector3(0, 3.3, -0.5), 0.05, Color("6a4424"), 7)             # the mast and its yard
			w.rod(st, Vector3(-1.0, 3.1, -0.5), Vector3(1.0, 3.1, -0.5), 0.04, Color("6a4424"), 6)
			for k in 5:                  # the sail, in stripes, bellied by the wind
				var x0 := -0.95 + k * 0.38
				B.slab(st, [Vector3(x0, 3.05, -0.5), Vector3(x0 + 0.38, 3.05, -0.5), Vector3(x0 + 0.36, 1.75, -0.72), Vector3(x0 + 0.02, 1.75, -0.72)], Vector3(0, 0, 0.012), [col, Color("f4f0e0")][k % 2])
			B.wheel_of(w, st, 0, 1.4, 0.3)
			_driver(w, st, 0, 0.8, 0.9, col, skull)
			wheels = [Vector3(-0.78, 0.36, -1.05), Vector3(0.78, 0.36, -1.05), Vector3(-0.78, 0.36, 1.05), Vector3(0.78, 0.36, 1.05)]
			flames = [Vector3(-0.3, 0.7, 1.95), Vector3(0.3, 0.7, 1.95)]
			shadow = Vector2(2.0, 4.0)
		"plow":        # a snow plough: a stout orange-striped truck behind a great curved blade, a beacon on the cab
			var low := [[-1.3, 0.86, 0.5, 1.3], [-0.9, 0.9, 0.46, 1.36], [0.2, 0.9, 0.46, 1.2], [1.7, 0.86, 0.5, 1.16]]
			B.loft(st, low, col, 0.4)
			B.cab(w, st, 0.78, 1.3, 2.3, -0.7, 0.4, col, 0.2)
			for k in 7:                  # the blade: slats on a curve, leaning forward at the top
				var a := -0.5 + k * 0.2
				w.rbox(st, Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, 0.2 + k * 0.17, -1.72 - 0.26 * sin(k * PI / 6.0))), Vector3(2.7, 0.2, 0.07), Color("ffb020") if k % 2 == 0 else Color("23232b"), 0.02)
			for sx in [-1.0, 1.0]:
				w.rod(st, Vector3(sx * 0.6, 0.6, -1.3), Vector3(sx * 0.8, 0.7, -1.82), 0.06, B.CHROME, 6)
				w.rod(st, Vector3(sx * 0.6, 1.1, -1.2), Vector3(sx * 0.8, 1.0, -1.9), 0.045, DARK, 6)
				B.lamp(w, st, glow, sx * 0.62, 1.52, -1.2, 0.13)
				B.arch(w, st, sx * 0.88, 0.5, -0.85, 0.58, 0.26, shade, 0.1, PI - 0.1)
				B.arch(w, st, sx * 0.88, 0.5, 1.05, 0.58, 0.26, shade, 0.1, PI - 0.1)
				B.tail(w, st, glow, sx * 0.66, 1.0, 1.74, 0.12, 0.2)
				w.rbox(st, w.at(sx * 0.76, 1.3, 1.05), Vector3(0.1, 0.5, 1.3), col, 0.04)
			w.rbox(st, w.at(0, 1.3, 1.68), Vector3(1.6, 0.5, 0.1), col, 0.04)
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.5, 1.0)), Vector3(0, 1.4, 1.02)), 0.66, Color("f4f9ff"), 12, 6)     # its load of snow
			w.cyl(st, w.at(0, 2.34, -0.12), 0.1, 0.1, 0.05, DARK, 8)
			w.ball(glow, w.at(0, 2.46, -0.12), 0.11, Color("ff9a1e"), 8, 5)
			B.wheel_of(w, st, -0.3, 1.5, -0.42)
			_driver(w, st, -0.3, 0.86, 0.1, col, skull)
			wheels = [Vector3(-0.88, 0.5, -0.85), Vector3(0.88, 0.5, -0.85), Vector3(-0.88, 0.5, 1.05), Vector3(0.88, 0.5, 1.05)]
			flames = [Vector3(-0.5, 0.5, 1.85), Vector3(0.5, 0.5, 1.85)]
			shadow = Vector2(2.7, 3.8)
		"comet":       # the Legends Cup's prize: a golden dart that floats, a star on its nose, a burning tail
			var body := [[-2.05, 0.04, 0.9, 1.0], [-1.5, 0.3, 0.72, 1.12], [-0.6, 0.62, 0.6, 1.26], [0.5, 0.7, 0.6, 1.3], [1.3, 0.5, 0.68, 1.2], [1.8, 0.22, 0.8, 1.06]]
			B.loft(st, body, GOLD, 0.8, 20)
			B.stripe(st, body.slice(0, 4), 0.2, col)
			B.cockpit(w, st, 0, 1.28, 0.25, 0.42, 0.6, col)
			for k in 5:                  # the star
				var a := TAU * k / 5.0 + PI / 2.0
				B.slab(st, [Vector3(0, 0.95, -2.08), Vector3(cos(a + 0.63) * 0.14, 0.95 + sin(a + 0.63) * 0.14, -2.08), Vector3(cos(a) * 0.36, 0.95 + sin(a) * 0.36, -2.08), Vector3(cos(a - 0.63) * 0.14, 0.95 + sin(a - 0.63) * 0.14, -2.08)], Vector3(0, 0, 0.03), Color("fff3b0"))
			for sx in [-1.0, 1.0]:
				B.slab(st, [Vector3(sx * 0.5, 0.9, -0.3), Vector3(sx * 1.36, 0.72, 0.9), Vector3(sx * 1.36, 0.72, 1.3), Vector3(sx * 0.55, 0.9, 1.2)], Vector3(0, 0.035, 0), col)     # swept wings
				w.rod(st, Vector3(sx * 1.36, 0.72, 0.7), Vector3(sx * 1.36, 0.72, 1.5), 0.07, GOLD, 7, 0.03)
				w.ball(glow, w.at(sx * 1.36, 0.72, 1.52), 0.07, Color("ffd23f"), 6, 4)
				w.rod(st, Vector3(sx * 0.34, 0.86, 1.5), Vector3(sx * 0.34, 0.86, 1.95), 0.16, DARK, 10, 0.2)      # two burners
				w.cyl(glow, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.34, 0.86, 1.9)), 0.14, 0.14, 0.04, Color("ff9a2e"), 10)
			B.slab(st, [Vector3(0, 1.2, 0.9), Vector3(0, 1.95, 1.75), Vector3(0, 1.95, 1.95), Vector3(0, 1.1, 1.7)], Vector3(0.035, 0, 0), col)       # the tail fin
			w.cyl(glow, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.56, 0)), 0.6, 0.4, 0.1, Color("ffe7a0"), 16)      # the light it floats on
			_driver(w, st, 0, 0.78, 0.3, col, skull, false)
			hover = true
			wheels = []
			flames = [Vector3(-0.34, 0.86, 2.05), Vector3(0.34, 0.86, 2.05)]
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
			# the back, which everybody behind it looks at: a velvet panel, a crown, jewels
			w.rbox(st, w.at(0, 1.9, 1.16), Vector3(1.02, 1.36, 0.06), Color("7a1230"), 0.025)
			w.rbox(st, w.at(0, 1.72, 1.21), Vector3(0.6, 0.14, 0.06), GOLD, 0.025)
			for k in 5:
				var x := -0.24 + k * 0.12
				w.cyl(st, w.at(x, 1.77, 1.21), 0.06, 0.0, 0.3 if k % 2 == 0 else 0.2, GOLD, 5)
				w.ball(st, w.at(x, 1.72, 1.25), 0.035, [Color("ff3a5a"), Color("3aa0ff"), Color("5ac02a"), Color("3aa0ff"), Color("ff3a5a")][k], 7, 4)
			for sx in [-1.0, 1.0]:
				for y in [1.32, 2.46]:
					w.ball(st, w.at(sx * 0.42, y, 1.2), 0.07, Color("3aa0ff"), 8, 5)
				w.rod(st, Vector3(sx * 0.7, 0.62, 1.1), Vector3(sx * 0.7, 2.76, 1.1), 0.075, GOLD.lightened(0.1), 9)
				for k in 5:      # an ermine edge on the platform
					w.ball(st, w.at(sx * 0.93, 0.52, -0.9 + k * 0.5), 0.09, Color("f4f0e8"), 7, 4)
				B.tail(w, st, glow, sx * 0.62, 0.46, 1.42, 0.16, 0.1)
				B.lamp(w, st, glow, sx * 0.6, 0.46, -1.24, 0.09, GOLD)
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

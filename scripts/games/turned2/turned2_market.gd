extends RefCounted

## Turned (3D): the Market Quarter, west of her street and south of the arch: part of the place "street", no loading between
## them. A covered passage bends once, so the street and the market never see each other; turned2_town.gd in_view() leaves
## out the half that is hidden. Here: the passage, the Market Place with its iron hall, the clock tower, the theatre, the
## shops, and the quay on the canal. x runs east, z south, metres, as in turned2_town.gd.

const Kit = preload("res://scripts/games/turned2/turned2_kit.gd")
const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")

const WEST := -52.0
const EAST := -4.0
const TOP := 12.0               # the line of the northern fronts
const QUAY := 42.0
const IRON := Color(0.40, 0.42, 0.44)
const STONE := Color(0.72, 0.72, 0.70)
const TOWER := Vector3(-42.6, 0, 25.4)
const FACE_Y := 15.4            # the middle of the clock

var t                            # turned2_town.gd
var a
var b
var k
var rr := RandomNumberGenerator.new()

func _init(town) -> void:
	t = town
	a = t.a
	b = t.b
	k = Kit.new(b, 1851)
	k.lamps = t.k.lamps            # (one list of lamps, signs and chimneys for the whole place)
	k.signs = t.k.signs
	k.smoke = t.k.smoke
	k.doors = t.k.doors
	rr.seed = 1888

## Is this group in the picture from here? The bend of the passage lies at x -12..-8, z -2..2.
static func in_view(group: String, c: Vector3) -> bool:
	match group:
		"st":
			return not market_side(c) and not (c.x < -5.0 and c.z < -6.0)      # (nor from the way up to the cathedral)
		"mk":
			return c.x < -6.0 or c.x < 0.0 and c.z > 5.3           # (right before the shops of the east row she is east of the bend, and in the middle of the market)
	return true

## Past the bend, on the market's side: nothing of her street can be seen from here.
static func market_side(c: Vector3) -> bool:
	return c.x < -5.0 and c.z > 5.3

func build() -> void:
	var was = t.k
	t.k = k
	b.group = "gate"
	_passage()
	b.group = "mk"
	_place()
	_north_row()
	_east_row()
	_west_side()
	_canal()
	_hall(-34.0, -16.0, 22.0, 31.0)
	_tower()
	_stalls()
	_furniture()
	b.group = ""
	_story()
	t.k = was
	b.xf = Transform3D.IDENTITY

func _home() -> void:
	b.xf = Transform3D.IDENTITY

# ---------------------------------------------------------------- the passage

func _passage() -> void:
	_home()
	t._ground("cobble", -12.2, -2.0, -2.1, 2.1, 0.0, Color(0.86, 0.86, 0.86))
	t._ground("cobble", -12.2, -7.8, 2.1, TOP, 0.0, Color(0.86, 0.86, 0.86))
	t._arch(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-2.0, 0, 6.0)), "", true)
	for n in ["market_open", "market_shut"]:               # its two leaves: folded back, or shut (turned2_city.gd)
		var g = a.single(n, Vector3(-2.5, 0, 0), PI * 0.5)[0]
		g.use("iron", Color(0.34, 0.35, 0.37))
		for s in [-1.0, 1.0]:
			for i in 11:
				var u := 0.06 + i * 0.185
				var top := 4.25 - 0.95 * pow(u / 2.0, 2.0) if n == "market_open" else 3.1 + 1.15 * sqrt(maxf(0.0, 1.0 - pow((2.0 - u) / 2.05, 2.0)))
				var p := Vector3(s * 1.92, 0.05, -0.1 - u) if n == "market_open" else Vector3(s * (2.0 - u), 0.05, 0)
				g.tube([p, Vector3(p.x, top, p.z)], 0.016, 0.016, 5)
				g.lathe(Vector3(p.x, top, p.z), [Vector2(0.03, 0), Vector2(0.03, 0.03), Vector2(0, 0.14)], 5)
			for y in [0.3, 1.5, 2.9]:
				g.box(Vector3(s * 1.92, y, -1.05) if n == "market_open" else Vector3(s * 0.98, y, 0), Vector3(0.05, 0.06, 1.9) if n == "market_open" else Vector3(1.94, 0.06, 0.05), 0.0)
		if n == "market_shut":
			g.box(Vector3(0, 1.32, 0.05), Vector3(0.30, 0.42, 0.10), 0.02)
			g.solid(Vector3(0, 2, 0), Vector3(4.0, 4.0, 0.3))
	t._arch(Transform3D(Basis.IDENTITY, Vector3(-16.0, 0, TOP)), "", true)
	var h := 4.45
	b.use("brick_brown", Color(0.82, 0.76, 0.70))
	b.blocks_sun = true
	b.wall(Vector2(-8.0, -2.0), Vector2(-2.8, -2.0), 0, h)      # (x -12 .. -8: the way up to the cathedral, turned2_tunnels.gd)
	b.wall(Vector2(-12.0, TOP - 0.8), Vector2(-12.0, -2.0), 0, h)
	b.wall(Vector2(-2.8, 2.0), Vector2(-8.0, 2.0), 0, h)
	b.wall(Vector2(-8.0, 2.0), Vector2(-8.0, TOP - 0.8), 0, h)
	b.use("deck", Color(0.34, 0.27, 0.21))                 # planks overhead
	b.quad(Vector3(-12.0, h, -2.0), Vector3(-2.0, h, -2.0), Vector3(-2.0, h, 2.0), Vector3(-12.0, h, 2.0))
	b.quad(Vector3(-12.0, h, 2.0), Vector3(-8.0, h, 2.0), Vector3(-8.0, h, TOP), Vector3(-12.0, h, TOP))
	b.blocks_sun = false
	b.solid(Vector3(-4.9, 2, -2.3), Vector3(6.2, 4, 0.6))
	b.solid(Vector3(-12.3, 2, 5.0), Vector3(0.6, 4, 15.0))
	b.solid(Vector3(-4.0, 2, 7.0), Vector3(8.0, 4, 9.99))
	b.use("varnish", Color(0.20, 0.145, 0.105))            # beams, posts and braces
	for i in 6:
		var x := -3.6 - i * 1.55
		b.box(Vector3(x, h - 0.14, 0), Vector3(0.24, 0.28, 4.0), 0.02)
		if x > -8.0:
			for s in [-1.0, 1.0]:
				b.box(Vector3(x, h * 0.5, s * 1.90), Vector3(0.22, h, 0.20), 0.02)
				b.tube([Vector3(x, 3.45, s * 1.82), Vector3(x, h - 0.22, s * 1.10)], 0.075, 0.075, 6)
	for i in 6:
		var z := 2.6 + i * 1.6
		b.box(Vector3(-10.0, h - 0.14, z), Vector3(4.0, 0.28, 0.24), 0.02)
		for s in [-1.0, 1.0]:
			b.box(Vector3(-10.0 + s * 1.90, h * 0.5, z), Vector3(0.20, h, 0.22), 0.02)
			b.tube([Vector3(-10.0 + s * 1.82, 3.45, z), Vector3(-10.0 + s * 1.10, h - 0.22, z)], 0.075, 0.075, 6)
	b.use("ashlar", Color(0.60, 0.60, 0.58))               # guard stones where the wheels cut the corner
	for q in [Vector3(-7.86, 0, 1.84), Vector3(-11.8, 0, -1.8)]:
		b.lathe(q, [Vector2(0.24, 0), Vector2(0.22, 0.4), Vector2(0.12, 0.62), Vector2(0, 0.68)], 10)
	for q in [Vector3(-6.0, 3.55, 0.0), Vector3(-10.0, 3.55, -0.2), Vector3(-10.0, 3.55, 8.0)]:
		b.use("iron", IRON)
		b.tube([q + Vector3(0, 0.40, 0), q + Vector3(0, 0.95, 0)], 0.012, 0.012, 5)
		k.lantern(q, 0.12, 0.17, 0.34)
		k.lamp(q + Vector3(0, 0.1, 0), 1.0, 7.0, Color("ffab58"), "oil")
	# what is pasted up in here
	bill(Vector3(-11.97, 1.75, -0.85), PI * 0.5, ["GRAND MARKET", "EVERY DAY"], Color("d9cba4"))
	bill(Vector3(-11.97, 1.70, 0.35), PI * 0.5, ["THEATRE ROYAL", "TONIGHT AT EIGHT"], Color("c98f6a"), 0.86)
	bill(Vector3(-11.97, 1.62, 4.10), PI * 0.5, ["LOST", "A GREY DOG"], Color("e0d6b8"), 0.72)
	bill(Vector3(-5.2, 1.70, -1.97), 0.0, ["GAS LIGHT", "FOR EVERY STREET"], Color("b9c0a6"), 0.86)

## A printed bill on a wall: paper, a frame of ink and two lines. It looks along yaw.
func bill(p: Vector3, yaw: float, lines: Array, paper: Color, s: float = 1.0) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), rr.randf_range(-0.03, 0.03)), p)
	b.use("limewash", paper, 0.4)
	b.box(Vector3.ZERO, Vector3(0.78, 1.06, 0.008) * Vector3(s, s, 1), 0.0)
	b.use("cloth", Color(0.05, 0.04, 0.04))
	for q in [[0.0, 0.47, 0.68, 0.014], [0.0, -0.47, 0.68, 0.014], [0.0, 0.05, 0.42, 0.010]]:
		b.box(Vector3(q[0], q[1], 0.0045) * Vector3(s, s, 1), Vector3(q[2] * s, q[3] * s, 0.002), 0.0)
	for i in 5:                                           # small print
		b.box(Vector3(0, -0.10 - i * 0.072, 0.0045) * Vector3(s, s, 1), Vector3(rr.randf_range(0.34, 0.60) * s, 0.016 * s, 0.002), 0.0)
	k.sign_text(lines[0], Vector3(0, 0.29 * s, 0.010), 0.098 * s, Color(0.10, 0.06, 0.05))
	k.sign_text(lines[1], Vector3(0, 0.14 * s, 0.010), 0.060 * s, Color(0.12, 0.08, 0.06))
	b.xf = keep

# ---------------------------------------------------------------- the ground and the fronts

func _place() -> void:
	t._ground("cobble", WEST, EAST, TOP, QUAY, 0.0, Color(1.0, 0.98, 0.95))
	for q in [[WEST, EAST, TOP, TOP + 2.0], [WEST, WEST + 2.0, TOP + 2.0, QUAY - 2.4], [EAST - 2.0, EAST, TOP + 2.0, QUAY - 2.4], [WEST, EAST, QUAY - 2.4, QUAY]]:
		t._ground("flagstone", q[0], q[1], q[2], q[3], 0.010, Color(1.0, 0.98, 0.95))
	b.use("ashlar", Color(0.60, 0.60, 0.58))               # the gutter round it
	for q in [[Vector3((WEST + EAST) * 0.5, 0.012, TOP + 2.08), Vector3(EAST - WEST - 4.0, 0.03, 0.16)], [Vector3((WEST + EAST) * 0.5, 0.012, QUAY - 2.48), Vector3(EAST - WEST - 4.0, 0.03, 0.16)],
			[Vector3(WEST + 2.08, 0.012, (TOP + QUAY) * 0.5), Vector3(0.16, 0.03, QUAY - TOP - 4.6)], [Vector3(EAST - 2.08, 0.012, (TOP + QUAY) * 0.5), Vector3(0.16, 0.03, QUAY - TOP - 4.6)]]:
		b.box(q[0], q[1], 0.0)

func _north_row() -> void:
	var x := -16.0
	for h in [{"who": "sh_courier", "w": 9.0, "floors": 3, "layer": "brick_red", "cols": 3, "hood": "pediment", "roof": "mansard", "shop": {"name": "THE COURIER", "paint": Color("2a2320"), "door": 6.6, "goods": "books", "gold": Color("d8c27a")}},
			{"who": "sh_toys", "w": 8.4, "floors": 4, "layer": "brick_brown", "tint": Color(1.02, 0.94, 0.86), "cols": 3, "hood": "hood", "roof": "gable", "shop": {"name": "TOYS", "paint": Color("5a1f26"), "awning": [Color("7c1f22"), Color("d8ccb0")], "door": 4.2, "goods": "books"}},
			{"who": "sh_tea", "w": 9.6, "floors": 3, "layer": "plaster", "tint": Color(0.84, 0.78, 0.66), "cols": 4, "hood": "flat", "roof": "mansard", "shop": {"name": "TEA & COFFEE", "paint": Color("23402f"), "awning": [Color("2f5a48"), Color("dccfb0")], "door": 2.3, "goods": "bottles", "gold": Color("e0b45c")}},
			{"who": "sh_pawn", "w": 9.0, "floors": 4, "layer": "brick_red", "tint": Color(0.90, 0.84, 0.82), "cols": 3, "hood": "brick", "roof": "parapet", "shop": {"name": "PAWNBROKER", "paint": Color("1f2c3f"), "door": 4.5, "goods": "bottles"}}]:
		x -= h.w
		k.at(x, 0, TOP)
		k.house(h)
		match h.shop.name:
			"THE COURIER":
				_oriel(4.5, 4.35, 2.6, Color("d8ccb0"))
			"TEA & COFFEE":
				_balcony(0.8, 8.8, 3.86)
			"PAWNBROKER":                                      # the three golden balls
				b.use("iron", IRON)
				b.tube([Vector3(1.0, 4.4, 0), Vector3(1.0, 4.4, 1.1)], 0.022, 0.018, 6)
				b.use("iron", Color(2.6, 1.9, 0.85))
				for q in [Vector3(1.0, 4.02, 0.78), Vector3(1.0, 4.02, 1.08), Vector3(1.0, 3.76, 0.93)]:
					b.lathe(q, [Vector2(0, -0.13), Vector2(0.09, -0.09), Vector2(0.13, 0), Vector2(0.09, 0.09), Vector2(0, 0.13)], 12)
					b.tube([q + Vector3(0, 0.13, 0), Vector3(1.0, 4.4, q.z)], 0.006, 0.006, 4)
	_home()

func _east_row() -> void:
	var z := TOP
	for h in [{"who": "mk_e1", "w": 9.6, "floors": 3, "layer": "ashlar", "tint": Color(0.88, 0.86, 0.82), "cols": 3, "door": 1, "hood": "pediment", "roof": "mansard", "depth": 1.9, "rise": 0.32, "door_paint": Color("20343a")},
			{"who": "sh_flour", "w": 10.2, "floors": 3, "layer": "brick_brown", "cols": 3, "hood": "hood", "roof": "mansard", "shop": {"name": "FLOUR & GRAIN", "paint": Color("4a3a24"), "awning": [Color("b8862f"), Color("dccfb0")], "door": 5.1, "goods": "bread"}},
			{"who": "mk_e3", "w": 6.4, "floors": 4, "layer": "brick_red", "cols": 2, "door": 1, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": Color("4a1a1c"), "shut": Color("223a34")}]:
		b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(EAST, 0, z))
		k.house(h)
		if h.w == 6.4:                                        # (it was wider before the bridge was opened: the dice go on as if it still were)
			k.rng.state = 7437413967981032557
		if h.has("depth"):
			_balcony(0.7, 8.9, 3.86)
		z += h.w
	_home()

func _west_side() -> void:
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(WEST, 0, QUAY))
	_theatre()
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(WEST, 0, 27.6))
	k.house({"who": "sh_hats", "w": 15.6, "floors": 3, "layer": "brick_brown", "tint": Color(0.94, 0.88, 0.84), "cols": 5, "hood": "pediment", "roof": "mansard", "shop": {"name": "HATS & GLOVES", "paint": Color("33283f"), "awning": [Color("4a3a5a"), Color("dccfb0")], "door": 7.8, "goods": "cloth"}})
	_oriel(3.1, 4.35, 2.4, Color("d8ccb0"))
	_oriel(12.5, 4.35, 2.4, Color("d8ccb0"))
	_home()

## A glazed bay that hangs over the street from the first floor: its middle x, its lower edge, its width.
func _oriel(x: float, y: float, w: float, paint: Color) -> void:
	var out := 0.75
	var h := 2.5
	var c := [Vector2(-w * 0.5, 0.0), Vector2(-w * 0.5 + 0.55, out), Vector2(w * 0.5 - 0.55, out), Vector2(w * 0.5, 0.0)]
	b.use("paintwood", paint.darkened(0.25))
	for i in 3:
		var p := Vector3(x + c[i].x, 0, c[i].y)
		var q := Vector3(x + c[i + 1].x, 0, c[i + 1].y)
		var up := Vector3.UP
		b.quad(p + up * y, q + up * y, q + up * (y + 0.62), p + up * (y + 0.62))
		b.quad(p + up * (y + h - 0.30), q + up * (y + h - 0.30), q + up * (y + h), p + up * (y + h))
		var along := (q - p).normalized()
		var outw := Vector3(-along.z, 0, along.x) * (1.0 if Vector3(-along.z, 0, along.x).z >= 0.0 else -1.0)
		var turn := Basis(along, up, along.cross(up))
		var ln := p.distance_to(q)
		var np := 3 if i == 1 else 1                          # raised panels under the glass, a moulding above and below it
		b.use("paintwood", paint.lightened(0.10))
		for j in np:
			b.box(p.lerp(q, (j + 0.5) / np) + up * (y + 0.31) + outw * 0.012, Vector3(ln / np - 0.20, 0.36, 0.045), 0.02, turn)
		b.use("paintwood", paint.darkened(0.45))
		for hh in [0.03, 0.62, h - 0.30, h - 0.02]:
			b.box((p + q) * 0.5 + up * (y + hh) + outw * 0.03, Vector3(ln + 0.04, 0.055, 0.09), 0.012, turn)
		b.use("paintwood", paint.darkened(0.25))
	for i in 4:
		b.box(Vector3(x + c[i].x, y + h * 0.5, c[i].y), Vector3(0.09, h, 0.09), 0.012)
	for i in 3:
		var p2 := Vector3(x + c[i].x, 0, c[i].y)
		var q2 := Vector3(x + c[i + 1].x, 0, c[i + 1].y)
		var n := 2 if i == 1 else 1
		for j in range(1, n):
			b.box(p2.lerp(q2, float(j) / n) + Vector3(0, y + h * 0.5, 0), Vector3(0.05, h, 0.05), 0.0)
		k.glass(p2 + Vector3(0, y + 0.62, 0), q2 + Vector3(0, y + h - 0.30, 0), 0.7)
		b.use("paintwood", paint.darkened(0.25))
	b.use("slate", Color(0.8, 0.84, 0.88))                  # its own little roof, and the corbel under it
	for i in 3:
		b.quad(Vector3(x + c[i].x * 1.08, y + h, c[i].y + 0.08), Vector3(x + c[i + 1].x * 1.08, y + h, c[i + 1].y + 0.08), Vector3(x + c[i + 1].x * 0.7, y + h + 0.55, 0.0), Vector3(x + c[i].x * 0.7, y + h + 0.55, 0.0))
	b.use("ashlar", Kit.STONE.darkened(0.1))
	b.poly([Vector3(x + c[3].x, y, c[3].y), Vector3(x + c[2].x, y, c[2].y), Vector3(x + c[1].x, y, c[1].y), Vector3(x + c[0].x, y, c[0].y)], Vector3(1, 0, 0))
	for s in [-1.0, 1.0]:
		b.box(Vector3(x + s * (w * 0.5 - 0.35), y - 0.16, 0.22), Vector3(0.18, 0.32, 0.44), 0.04)
		b.box(Vector3(x + s * (w * 0.5 - 0.35), y - 0.40, 0.11), Vector3(0.18, 0.24, 0.22), 0.04)

## Washing on a line between two walls.
func washing(p0: Vector3, p1: Vector3) -> void:
	var line: Array = []
	for i in 9:
		var u := i / 8.0
		line.append(p0.lerp(p1, u) - Vector3(0, 0.22 * sin(u * PI), 0))
	b.use("cloth", Color(0.34, 0.30, 0.24))
	b.tube(line, 0.007, 0.007, 4)
	var ln := p0.distance_to(p1)
	var d := (p1 - p0) / ln
	var x := 0.35
	while x < ln - 0.5:
		var w := rr.randf_range(0.36, 0.72)
		var h := rr.randf_range(0.5, 1.05)
		var q := p0 + d * x - Vector3(0, 0.22 * sin(x / ln * PI), 0)
		var e := p0 + d * minf(x + w, ln - 0.2) - Vector3(0, 0.22 * sin(minf(x + w, ln - 0.2) / ln * PI), 0)
		var sway := Vector3(-d.z, 0, d.x) * rr.randf_range(-0.10, 0.10)
		b.use("cloth", [Color(0.80, 0.78, 0.72), Color(0.72, 0.68, 0.58), Color(0.42, 0.48, 0.56), Color(0.62, 0.44, 0.40)][rr.randi() % 4])
		var lo := Vector3(0, h, 0) - sway
		b.quad(q - lo, e - lo, e, q)
		b.quad(e - lo, q - lo, q, e)
		x += w + rr.randf_range(0.10, 0.30)

## A narrow stone balcony along a front, on brackets, with an iron rail.
func _balcony(x0: float, x1: float, y: float) -> void:
	b.use("ashlar", Kit.STONE)
	b.box(Vector3((x0 + x1) * 0.5, y, 0.42), Vector3(x1 - x0, 0.14, 0.84), 0.03)
	var n := maxi(3, int((x1 - x0) / 1.6))
	for i in n:
		var x := lerpf(x0 + 0.3, x1 - 0.3, float(i) / (n - 1))
		b.box(Vector3(x, y - 0.20, 0.28), Vector3(0.18, 0.28, 0.52), 0.05)
		b.box(Vector3(x, y - 0.42, 0.14), Vector3(0.18, 0.20, 0.26), 0.05)
	b.use("iron", Color(0.34, 0.36, 0.38))
	for y2 in [0.14, 0.95]:
		b.box(Vector3((x0 + x1) * 0.5, y + y2, 0.78), Vector3(x1 - x0 - 0.08, 0.035, 0.035), 0.0)
		for x in [x0 + 0.05, x1 - 0.05]:
			b.box(Vector3(x, y + y2, 0.40), Vector3(0.035, 0.035, 0.78), 0.0)
	var m := int((x1 - x0) / 0.17)
	for i in m + 1:
		var x := lerpf(x0 + 0.05, x1 - 0.05, float(i) / m)
		b.box(Vector3(x, y + 0.54, 0.78), Vector3(0.016, 0.80, 0.016), 0.0, Basis.IDENTITY, ["+y", "-y"])
	for i in int((x1 - x0) / 1.7):                          # flower boxes on the rail
		var x := x0 + 0.95 + i * 1.7
		b.use("deck", Color(0.40, 0.28, 0.20))
		b.box(Vector3(x, y + 0.86, 0.90), Vector3(0.80, 0.18, 0.20), 0.012)
		k.leaf_ball(Vector3(x, y + 1.02, 0.90), 0.20, 6, 1, Color(0.7, 0.85, 0.62), 0.22)
		blooms(Vector3(x, y + 1.05, 0.96), 0.32, 5, [Color("b8322f"), Color("d9b0b8"), Color("8a4a9a")][i % 3], 0.030)

## A handful of flower heads round a point.
func blooms(p: Vector3, wide: float, n: int, c: Color, r: float = 0.034) -> void:
	for i in n:
		var q := p + Vector3(rr.randf_range(-wide, wide), rr.randf_range(-0.05, 0.10), rr.randf_range(-wide, wide) * 0.45)
		b.use("cloth", c * rr.randf_range(0.75, 1.15))
		b.lathe(q, [Vector2(0, -r * 0.4), Vector2(r, 0), Vector2(r * 0.72, r * 0.55), Vector2(0, r * 0.35)], 6, Basis(Vector3(1, 0, 0), rr.randf_range(-0.5, 0.9)))

func _theatre() -> void:                                   # 14.4 m: an arcade, tall windows, a pediment with a mask in it
	var w := 14.4
	var pale := Color(0.92, 0.88, 0.80)
	var holes: Array = []
	for i in 5:
		holes.append([1.0 + i * 2.65, 2.7 + i * 2.65, 0.0, 3.3])
		holes.append([1.2 + i * 2.65, 2.5 + i * 2.65, 5.0, 7.8])
	b.use("ashlar", pale)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(w, 0), 0, 9.6, holes, 0.5)
	b.wall(Vector2(w, 0), Vector2(w, -8), 0, 9.6)
	b.wall(Vector2(0, -8), Vector2(0, 0), 0, 9.6)
	b.blocks_sun = false
	for i in 5:
		k.glass(Vector3(1.0 + i * 2.65, 0.0, -0.45), Vector3(2.7 + i * 2.65, 3.3, -0.45), 1.0, 0.0, 0.0)
		k.glass(Vector3(1.2 + i * 2.65, 5.0, -0.4), Vector3(2.5 + i * 2.65, 7.8, -0.4), 1.0, 0.3, 0.0)
		b.use("varnish", Color(0.30, 0.10, 0.08))
		for s in [-1.0, 1.0]:
			b.box(Vector3(1.85 + i * 2.65 + s * 0.42, 1.25, -0.38), Vector3(0.80, 2.5, 0.06), 0.012)
		b.box(Vector3(1.85 + i * 2.65, 2.55, -0.38), Vector3(1.70, 0.12, 0.08), 0.01)
		k.surround(1.85 + i * 2.65, 5.0, 1.3, 2.8, "pediment", Color(0.86, 0.82, 0.74))
	for i in 6:
		b.use("ashlar", pale, 0.6)
		b.lathe(Vector3(0.52 + i * 2.65, 0, 0.42), [Vector2(0.36, 0), Vector2(0.36, 0.28), Vector2(0.27, 0.34), Vector2(0.23, 3.55), Vector2(0.33, 3.75), Vector2(0.38, 3.95)], 14)
		b.lathe(Vector3(0.52 + i * 2.65, 4.62, 0.30), [Vector2(0.24, 0), Vector2(0.20, 0.10), Vector2(0.17, 4.1), Vector2(0.25, 4.25), Vector2(0.28, 4.4)], 12)
		b.solid(Vector3(0.52 + i * 2.65, 1.5, 0.42), Vector3(0.6, 3, 0.6))
	b.use("ashlar", pale)
	b.box(Vector3(w * 0.5, 4.24, 0.34), Vector3(w + 0.2, 0.62, 0.95), 0.03)
	b.sweep(Vector3(0, 9.2, 0), Vector3(w, 9.2, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.1, 0.05), Vector2(0.55, 0.3), Vector2(0.55, 0.5), Vector2(0, 0.6)])
	b.poly([Vector3(w * 0.5 - 5.0, 9.75, 0.35), Vector3(w * 0.5 + 5.0, 9.75, 0.35), Vector3(w * 0.5, 12.2, 0.35)])
	for s in [-1.0, 1.0]:
		var p := Vector3(w * 0.5 + s * 5.2, 9.72, 0.0)
		b.sweep(p if s < 0.0 else Vector3(w * 0.5, 12.32, 0.0), Vector3(w * 0.5, 12.32, 0.0) if s < 0.0 else p, Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.42, 0.04), Vector2(0.50, 0.20), Vector2(0, 0.26)], false)
	b.use("iron", Color(2.6, 1.9, 0.85))                    # the mask
	b.lathe(Vector3(w * 0.5, 10.72, 0.36), [Vector2(0.52, 0), Vector2(0.46, 0.12), Vector2(0.25, 0.20), Vector2(0, 0.22)], 16, Basis(Vector3(1, 0, 0), PI * 0.5) * Basis.from_scale(Vector3(0.82, 1, 1.1)))
	b.use("cloth", Color(0.04, 0.03, 0.03))
	for s in [-1.0, 1.0]:
		b.box(Vector3(w * 0.5 + s * 0.17, 10.82, 0.55), Vector3(0.17, 0.08, 0.03), 0.0, Basis(Vector3(0, 0, 1), s * 0.35))
	b.box(Vector3(w * 0.5, 10.50, 0.54), Vector3(0.30, 0.07, 0.03), 0.0)
	b.use("slate")
	b.quad(Vector3(0, 9.7, 0.2), Vector3(w, 9.7, 0.2), Vector3(w, 12.4, -4), Vector3(0, 12.4, -4))
	b.use("paintwood", Color(0.13, 0.035, 0.035))
	b.box(Vector3(w * 0.5, 4.26, 0.84), Vector3(7.4, 0.86, 0.08), 0.02)
	b.use("iron", Color(2.6, 1.9, 0.85))
	for y in [3.87, 4.65]:
		b.box(Vector3(w * 0.5, y, 0.89), Vector3(7.3, 0.035, 0.02), 0.0)
	k.sign_text("THEATRE ROYAL", Vector3(w * 0.5, 4.26, 0.90), 0.62, Color(1.0, 0.80, 0.42))
	for i in 5:                                             # a row of gas jets along the lintel
		k.lantern(Vector3(1.85 + i * 2.65, 3.50, 0.70), 0.08, 0.12, 0.24)
		k.lamp(Vector3(1.85 + i * 2.65, 3.45, 0.95), 0.75, 5.5)
	for q in [[0.52, "OPERA"], [w - 0.52, "THE GREY LADY"]]:
		bill(Vector3(q[0], 1.75, 0.82), 0.0, [q[1], "EIGHT O'CLOCK"], Color("d8c79a"), 0.62)
	b.solid(Vector3(w * 0.5, 4, -4.2), Vector3(w, 8, 8))

# ---------------------------------------------------------------- the hall and the tower

## The iron market hall: ten columns, arched ribs, a slate roof with a raised ridge that lets the light in.
func _hall(x0: float, x1: float, z0: float, z1: float) -> void:
	var mid := (z0 + z1) * 0.5
	var half := (z1 - z0) * 0.5
	var green := Color(0.20, 0.34, 0.30)
	var n := 5
	for i in n:
		var x := lerpf(x0, x1, float(i) / (n - 1))
		for z in [z0, z1]:
			var into := 1.0 if z == z0 else -1.0
			b.use("iron", green)
			b.lathe(Vector3(x, 0, z), [Vector2(0.22, 0), Vector2(0.22, 0.30), Vector2(0.13, 0.42), Vector2(0.10, 0.50), Vector2(0.085, 3.10), Vector2(0.13, 3.18), Vector2(0.17, 3.42), Vector2(0.20, 3.50)], 10)
			b.solid(Vector3(x, 1.5, z), Vector3(0.40, 3.0, 0.40))
			for s in ([1.0] if i == 0 else ([-1.0] if i == n - 1 else [-1.0, 1.0])):       # the brackets with a ring in each
				var arc: Array = []
				for j in 5:
					var u := j / 4.0
					arc.append(Vector3(x + s * (0.08 + 1.05 * u), 2.55 + 0.92 * sin(u * PI * 0.5), z))
				b.tube(arc, 0.032, 0.028, 5)
				_ring(Vector3(x + s * 0.36, 3.20, z), 0.17)
			var rib: Array = []
			for j in 5:
				var u := j / 4.0
				rib.append(Vector3(x, 3.45 + 1.25 * sin(u * PI * 0.5), z + into * (half - 1.1) * u))
			b.tube(rib, 0.045, 0.040, 6)
	b.use("iron", green.lightened(0.05))
	for z in [z0, z1]:
		b.box(Vector3((x0 + x1) * 0.5, 3.58, z), Vector3(x1 - x0 + 0.9, 0.18, 0.16), 0.01)
		var m := int((x1 - x0) / 0.30)                     # the pierced edge that hangs from the gutter
		for i in m:
			b.box(Vector3(x0 + (i + 0.5) * (x1 - x0) / m, 3.40, z + (0.52 if z == z1 else -0.52)), Vector3(0.16, 0.26, 0.02), 0.0, Basis(Vector3(0, 0, 1), PI * 0.25))
	for x in [x0 - 0.35, x1 + 0.35]:
		b.box(Vector3(x, 3.58, mid), Vector3(0.12, 0.18, z1 - z0), 0.01)
	b.blocks_sun = true
	b.use("slate", Color(0.86, 0.90, 0.94))
	var e := 0.55
	for s in [-1.0, 1.0]:
		var zo: float = mid + s * (half + e)
		var zi: float = mid + s * 1.1
		var p := [Vector3(x0 - 0.6, 3.52, zo), Vector3(x1 + 0.6, 3.52, zo), Vector3(x1 + 0.6, 4.85, zi), Vector3(x0 - 0.6, 4.85, zi)]
		if s < 0.0:
			p = [p[1], p[0], p[3], p[2]]
		b.quad(p[0], p[1], p[2], p[3])
		b.quad(p[1] - Vector3(0, 0.04, 0), p[0] - Vector3(0, 0.04, 0), p[3] - Vector3(0, 0.04, 0), p[2] - Vector3(0, 0.04, 0))
		var q := [Vector3(x0 - 0.6, 5.45, mid + s * 1.45), Vector3(x1 + 0.6, 5.45, mid + s * 1.45), Vector3(x1 + 0.6, 6.10, mid), Vector3(x0 - 0.6, 6.10, mid)]
		if s < 0.0:
			q = [q[1], q[0], q[3], q[2]]
		b.quad(q[0], q[1], q[2], q[3])
		b.quad(q[1] - Vector3(0, 0.04, 0), q[0] - Vector3(0, 0.04, 0), q[3] - Vector3(0, 0.04, 0), q[2] - Vector3(0, 0.04, 0))
	b.blocks_sun = false
	for i in n * 2 - 1:                                     # what carries the ridge
		var x := lerpf(x0, x1, float(i) / (n * 2 - 2))
		b.use("iron", green)
		for s in [-1.0, 1.0]:
			b.tube([Vector3(x, 4.80, mid + s * 1.1), Vector3(x, 5.48, mid + s * 1.1)], 0.030, 0.030, 5)
	b.use("paintwood", Color(0.12, 0.20, 0.17))             # a board at each end
	for s in [-1.0, 1.0]:
		var x: float = x0 - 0.45 if s < 0.0 else x1 + 0.45
		b.box(Vector3(x, 4.02, mid), Vector3(0.06, 0.62, 4.4), 0.01)
		k.sign_text("MARKET HALL", Vector3(x + s * 0.045, 4.02, mid), 0.44, Color(0.86, 0.74, 0.46), s * PI * 0.5)
	for i in 4:
		var x := lerpf(x0, x1, (i + 0.5) / 4.0)
		b.use("iron", IRON)
		b.tube([Vector3(x, 3.55, mid), Vector3(x, 5.4, mid)], 0.012, 0.012, 5)
		k.lantern(Vector3(x, 3.10, mid), 0.15, 0.22, 0.42)
		k.lamp(Vector3(x, 3.22, mid), 1.15, 8.0, Color("ffb260"), "oil")

func _ring(p: Vector3, r: float) -> void:
	var pts: Array = []
	for i in 11:
		var u := TAU * i / 10.0
		pts.append(p + Vector3(cos(u) * r, sin(u) * r, 0))
	b.tube(pts, 0.014, 0.014, 4)

## The clock tower: four faces that show the game's own hour (turned2_extras.gd turns the hands).
func _tower() -> void:
	var c := TOWER
	var st := Color(0.80, 0.79, 0.76)
	b.xf = Transform3D(Basis.IDENTITY, c)
	b.use("ashlar", st)
	b.box(Vector3(0, 0.22, 0), Vector3(5.2, 0.44, 5.2), 0.05)
	b.box(Vector3(0, 0.60, 0), Vector3(4.6, 0.36, 4.6), 0.05)
	b.solid(Vector3(0, 0.5, 0), Vector3(5.2, 1.0, 5.2))
	b.solid(Vector3(0, 6, 0), Vector3(3.8, 12.0, 3.8))
	for f in 4:
		b.xf = Transform3D(Basis(Vector3.UP, f * PI * 0.5), c)
		b.use("ashlar", st)
		b.blocks_sun = true
		b.wall(Vector2(-1.8, 1.8), Vector2(1.8, 1.8), 0.7, 13.4, [[1.15, 2.45, 0.3, 3.1], [1.45, 2.15, 5.0, 7.2], [1.45, 2.15, 8.6, 10.8]], 0.45)
		b.wall(Vector2(-2.05, 2.05), Vector2(2.05, 2.05), 13.4, 17.6)
		b.blocks_sun = false
		for s in [-1.0, 1.0]:                                # corner stones
			for i in 20:
				var w := 0.62 if i % 2 == 0 else 0.42
				b.box(Vector3(s * (1.86 - w * 0.5), 1.05 + i * 0.62, 1.83), Vector3(w, 0.56, 0.08), 0.014)
		k.glass(Vector3(-0.35, 5.7, 1.42), Vector3(0.35, 7.9, 1.42), 1.0 if f != 3 else 0.0, 0.0, 0.0)
		k.glass(Vector3(-0.35, 9.3, 1.42), Vector3(0.35, 11.5, 1.42), 0.0, 0.0, 0.0)
		k.surround(0.0, 5.7, 0.7, 2.2, "hood", Kit.STONE)
		b.xf = Transform3D(Basis(Vector3.UP, f * PI * 0.5), c) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.8))
		k.surround(0.0, 5.7, 0.7, 2.2, "hood", Kit.STONE)
		b.use("varnish", Color(0.22, 0.12, 0.08))
		b.box(Vector3(0, 2.35, -0.40), Vector3(1.30, 2.75, 0.08), 0.012)
		if f == 0:
			b.use("iron", Color(2.4, 1.8, 0.85))
			b.box(Vector3(0, 2.02, -0.35), Vector3(0.36, 0.12, 0.02), 0.008)
			b.use("cloth", Color(0.02, 0.02, 0.02))
			b.box(Vector3(0, 2.02, -0.338), Vector3(0.26, 0.026, 0.004), 0.0)
		b.xf = Transform3D(Basis(Vector3.UP, f * PI * 0.5), c)
		b.use("ashlar", st.lightened(0.06))
		for y in [4.3, 13.1]:
			b.sweep(Vector3(-2.0, y, 1.8), Vector3(2.0, y, 1.8), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.12, 0.04), Vector2(0.28, 0.20), Vector2(0.28, 0.34), Vector2(0, 0.42)])
		b.sweep(Vector3(-2.35, 17.4, 2.05), Vector3(2.35, 17.4, 2.05), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.12, 0.05), Vector2(0.36, 0.24), Vector2(0.36, 0.42), Vector2(0, 0.52)])
		# the face
		b.use("iron", Color(0.20, 0.24, 0.24))
		b.lathe(Vector3(0, FACE_Y, 2.05), [Vector2(1.52, 0), Vector2(1.52, 0.10), Vector2(1.36, 0.14), Vector2(1.34, 0.05)], 32, Basis(Vector3(1, 0, 0), PI * 0.5))
		b.mat = "glass"                                      # milk glass with a lamp behind it
		b.tint(Color(0.35, 1.0, 0.0))
		for i in 24:
			var u0 := TAU * i / 24.0
			var u1 := TAU * (i + 1) / 24.0
			var m := Vector3(0, FACE_Y, 2.09)
			var p0 := m + Vector3(cos(u0), sin(u0), 0) * 1.36
			var p1 := m + Vector3(cos(u1), sin(u1), 0) * 1.36
			b.quad(m, p0, p1, m, [Vector2(0.5, 0.5), Vector2(0.52, 0.5), Vector2(0.5, 0.52), Vector2(0.5, 0.5)], 1.0, 1.0)
		b.mat = "s"
		b.use("cloth", Color(0.05, 0.05, 0.05))
		for i in 12:
			var u := TAU * i / 12.0
			var long := 0.30 if i % 3 == 0 else 0.20
			b.box(Vector3(sin(u) * (1.22 - long * 0.5), FACE_Y + cos(u) * (1.22 - long * 0.5), 2.115), Vector3(0.075 if i % 3 == 0 else 0.05, long, 0.02), 0.0, Basis(Vector3(0, 0, 1), -u))
	b.xf = Transform3D(Basis.IDENTITY, c)
	b.use("slate", Color(0.80, 0.86, 0.90))
	b.lathe(Vector3(0, 17.85, 0), [Vector2(3.05, 0), Vector2(2.1, 1.5), Vector2(1.35, 2.2)], 4, Basis(Vector3.UP, PI * 0.25))
	b.use("ashlar", st)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.tube([Vector3(sx * 0.72, 20.0, sz * 0.72), Vector3(sx * 0.72, 22.0, sz * 0.72)], 0.12, 0.12, 7)
	b.use("iron", Color(1.2, 0.85, 0.42))                    # the bell between its four posts
	b.lathe(Vector3(0, 20.5, 0), [Vector2(0.50, 0), Vector2(0.44, 0.14), Vector2(0.32, 0.45), Vector2(0.26, 0.75), Vector2(0.10, 0.88), Vector2(0, 0.90)], 14)
	b.use("slate", Color(0.80, 0.86, 0.90))
	b.lathe(Vector3(0, 21.95, 0), [Vector2(1.45, 0), Vector2(0.75, 0.8), Vector2(0.12, 3.6), Vector2(0, 3.7)], 8, Basis(Vector3.UP, PI * 0.125))
	b.use("iron", Color(2.6, 1.9, 0.85))
	b.lathe(Vector3(0, 25.6, 0), [Vector2(0.03, 0), Vector2(0.03, 0.5), Vector2(0.14, 0.6), Vector2(0.14, 0.75), Vector2(0.02, 0.85), Vector2(0, 1.7)], 8)
	_home()
	for f in 4:                                              # its hands: pieces of their own, all in the same two nodes
		k.lamp(c + Basis(Vector3.UP, f * PI * 0.5) * Vector3(0, FACE_Y, 3.0), 0.55, 5.5, Color("ffe2b0"), "gas")
		for q in [["hour", 0.72, 0.085], ["minute", 1.08, 0.060]]:
			var h: Array = a.single("clock_%s_%d" % [q[0], f], c + Basis(Vector3.UP, f * PI * 0.5) * Vector3(0, FACE_Y, 2.15 + (0.03 if q[0] == "minute" else 0.0)), f * PI * 0.5)
			h[0].use("cloth", Color(0.04, 0.04, 0.05))
			h[0].box(Vector3(0, q[1] * 0.42, 0), Vector3(q[2], q[1], 0.02), 0.0)
			h[0].box(Vector3(0, q[1] * 0.80, 0), Vector3(q[2] * 2.1, q[2] * 2.1, 0.02), 0.0, Basis(Vector3(0, 0, 1), PI * 0.25))
			h[0].lathe(Vector3(0, 0, -0.01), [Vector2(0.09, 0), Vector2(0.09, 0.03), Vector2(0, 0.035)], 10, Basis(Vector3(1, 0, 0), PI * 0.5))

# ---------------------------------------------------------------- the canal

## Past the last house the quay goes on to the bridge.
func _to_the_bridge() -> void:
	_home()
	t._ground("cobble", EAST, 6.5, 38.0, QUAY, 0.0, Color(0.92, 0.91, 0.89))
	b.use("brick_brown", Color(0.80, 0.74, 0.70))           # yard walls behind the houses
	b.blocks_sun = true
	b.wall(Vector2(EAST, 38.45), Vector2(6.5, 38.45), 0, 4.2)
	b.wall(Vector2(6.5, 38.4), Vector2(6.5, QUAY), 0, 4.2)
	b.blocks_sun = false
	b.solid(Vector3(1.25, 2, 38.2), Vector3(10.6, 4, 0.5))
	b.solid(Vector3(6.75, 2, 40.2), Vector3(0.5, 4, 4.2))
	k.railings(Vector3(1.35, 0.02, QUAY - 0.15), Vector3(6.4, 0.02, QUAY - 0.15))
	k.gas_lamp(Vector3(2.2, 0, 39.2), 1.0)
	for q in [[4.6, 39.1, 0.2, "Barrel"], [5.4, 39.2, 0.9, "Crate_Wooden"]]:
		b.prop(q[3], Vector3(q[0], 0.01, q[1]), q[2], 0.95)
		b.solid(Vector3(q[0], 0.5, q[1]), Vector3(0.75, 1.0, 0.75))

## The far bank: a strip of stone before the warehouses, and the mouth of the way to Mill Street (or to the station).
func _far_bank(x: float, gate: String) -> void:
	_home()
	t._ground("flagstone", x - 4.0, x + 4.0, 55.0, 57.2, 0.0, Color(0.86, 0.85, 0.82), 4.0)
	for s in [-1.0, 1.0]:
		b.use("ashlar", STONE)
		b.box(Vector3(x + s * 2.2, 0.72, 56.5), Vector3(0.34, 1.44, 1.3), 0.03)
		b.solid(Vector3(x + s * 2.35, 1.2, 49.0), Vector3(0.34, 4.6, 16.4), 0.0, true)
	t._arch(Transform3D(Basis(Vector3.UP, PI), Vector3(x + 6.0, 0, 57.0)), "", true)
	for n in [gate + "_open", gate + "_shut"]:                 # an iron gate at the foot of the bridge (turned2_city.gd)
		var g = a.single(n, Vector3(x, 0, 41.0), 0.0)[0]
		g.use("iron", Color(0.34, 0.35, 0.37))
		for s in [-1.0, 1.0]:
			g.box(Vector3(s * 2.12, 1.0, 0), Vector3(0.10, 2.0, 0.10), 0.01)
			g.lathe(Vector3(s * 2.12, 2.0, 0), [Vector2(0.09, 0), Vector2(0.11, 0.08), Vector2(0, 0.20)], 8)
			for i in 12:
				var u := 0.10 + i * 0.165
				var p := Vector3(s * 2.06, 0.06, 0.06 + u) if n == gate + "_open" else Vector3(s * (2.06 - u), 0.06, 0)
				g.lathe(p, [Vector2(0.012, 0), Vector2(0.012, 1.62), Vector2(0.024, 1.66), Vector2(0, 1.80)], 5)
			for y in [0.22, 1.05, 1.52]:
				g.box(Vector3(s * 2.06, y, 1.03) if n == gate + "_open" else Vector3(s * 1.03, y, 0), Vector3(0.045, 0.045, 1.94) if n == gate + "_open" else Vector3(1.94, 0.045, 0.045), 0.0)
		if n == gate + "_shut":
			g.box(Vector3(0, 1.05, 0.05), Vector3(0.22, 0.28, 0.08), 0.02)
			g.solid(Vector3(0, 1.5, 0), Vector3(4.4, 3.0, 0.3), 0.0, true)

func _canal() -> void:
	b.use("ashlar", Color(0.58, 0.60, 0.60))               # the edge of the quay
	for i in 44:
		if Tunnels.BRIDGES.any(func(x): return absf(WEST - 0.7 + 1.35 * (i + 0.5) - x) < 2.9):
			continue                                        # (there stands a bridge)
		b.box(Vector3(WEST - 0.7 + 1.35 * (i + 0.5), 0.03, QUAY + 0.32), Vector3(1.33, 0.20, 0.68), 0.03)
	b.mat = "water"
	b.tint(Color.WHITE)
	for i in 9:
		b.quad(Vector3(-86.0 + i * 11.0, -1.15, 55.2), Vector3(-75.0 + i * 11.0, -1.15, 55.2), Vector3(-75.0 + i * 11.0, -1.15, QUAY + 0.6), Vector3(-86.0 + i * 11.0, -1.15, QUAY + 0.6))
	b.mat = "s"
	b.use("rubble", Color(0.55, 0.58, 0.56))                # the wall over there, green at the waterline
	b.wall(Vector2(13.0, 55.0), Vector2(-86.0, 55.0), -1.6, 0.25)
	b.use("grass", Color(0.20, 0.26, 0.18))
	b.wall(Vector2(13.0, 54.98), Vector2(-86.0, 54.98), -1.6, -0.85)
	t._far_row(-84.0, -55.0, 57.0, PI, 11.5, 0.55)
	t._far_row(-43.0, -7.0, 57.0, PI, 11.5, 0.55)
	t._far_row(5.0, 12.0, 57.0, PI, 11.5, 0.55)
	for q in [[-74.0, PI * 0.5, 58.0, 18.0, "brick_brown"], [6.5, -PI * 0.5, 40.0, 18.0, "ashlar"]]:      # houses that stand in the water at both ends
		b.xf = Transform3D(Basis(Vector3.UP, q[1]), Vector3(q[0], -1.3, q[2]))
		k.house({"w": q[3], "floors": 4, "layer": q[4], "cols": 5, "door": -1, "hood": "flat", "roof": "mansard", "lit": 0.5, "pipe": false})
	_home()
	for x in Tunnels.BRIDGES:
		_bridge(x)
	k.railings(Vector3(-46.65, 0.02, QUAY - 0.15), Vector3(-25.4, 0.02, QUAY - 0.15))
	k.railings(Vector3(-22.4, 0.02, QUAY - 0.15), Vector3(EAST + 0.65, 0.02, QUAY - 0.15))
	_to_the_bridge()
	_far_bank(-1.0, "bridge")
	_far_bank(-49.0, "arches")
	Tunnels.draw(b, k, Tunnels.WEST, false, [58.0, 62.0])
	Tunnels.draw(b, k, Tunnels.COAL, false)
	Tunnels.draw(b, k, Tunnels.ARCHES, false)
	_home()
	k.rng.state = -1174418246572776541                       # (what comes after the canal: dice of its own)
	b.solid(Vector3(-23.9, 0.8, QUAY + 0.1), Vector3(3.2, 2.0, 0.3), 0.0, true)
	b.use("ashlar", Color(0.62, 0.63, 0.62))                # steps down to the boats, a chain across them
	for i in 5:
		b.box(Vector3(-23.9, -0.10 - i * 0.22, QUAY + 0.85 + i * 0.30), Vector3(2.8, 0.22, 0.34), 0.02)
	b.use("iron", IRON)
	var chain: Array = []
	for i in 9:
		var u := i / 8.0
		chain.append(Vector3(lerpf(-25.3, -22.5, u), 0.95 - 0.30 * sin(u * PI), QUAY - 0.12))
	b.tube(chain, 0.016, 0.016, 5)
	t._boat(-23.6, 46.2, 0.12)
	t._boat(-29.5, 44.4, -0.05)
	t._boat(-12.0, 44.3, 0.03)
	_barge(-40.0, 47.4)

func _bridge(x: float) -> void:                            # a stone bridge over the canal: over it to Mill Street (turned2_tunnels.gd)
	b.use("ashlar", STONE)
	var n := 12
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var z0 := lerpf(QUAY - 1.0, 56.0, u0)
		var z1 := lerpf(QUAY - 1.0, 56.0, u1)
		var y0 := Tunnels.bridge(x, z0) + 0.004
		var y1 := Tunnels.bridge(x, z1) + 0.004
		var w0 := -1.4 + 2.05 * pow(maxf(0.0, sin(u0 * PI)), 0.6)
		var w1 := -1.4 + 2.05 * pow(maxf(0.0, sin(u1 * PI)), 0.6)
		for s in [-1.0, 1.0]:
			var fx: float = x + s * 2.2
			var p := [Vector3(fx, w0, z0), Vector3(fx, w1, z1), Vector3(fx, y1 + 0.95, z1), Vector3(fx, y0 + 0.95, z0)]
			if s > 0.0:
				p = [p[1], p[0], p[3], p[2]]
			b.quad(p[0], p[1], p[2], p[3])
			b.quad(p[1], p[0], p[3], p[2])
			b.box(Vector3(fx, (y0 + y1) * 0.5 + 1.0, (z0 + z1) * 0.5), Vector3(0.34, 0.14, (z1 - z0) * 1.08), 0.02, Basis(Vector3(1, 0, 0), -atan2(y1 - y0, z1 - z0)))
		b.quad(Vector3(x - 2.2, w1, z1), Vector3(x - 2.2, w0, z0), Vector3(x + 2.2, w0, z0), Vector3(x + 2.2, w1, z1))
		b.use("cobble", Color(0.90, 0.89, 0.87))              # what one walks on
		b.quad(Vector3(x - 2.05, y1, z1), Vector3(x + 2.05, y1, z1), Vector3(x + 2.05, y0, z0), Vector3(x - 2.05, y0, z0))
		b.use("ashlar", STONE)
	for s in [-1.0, 1.0]:                                     # two lamps on the parapet, over the middle of the water
		k.lantern(Vector3(x + s * 2.2, 2.95, 48.5), 0.12, 0.18, 0.34)
		b.use("iron", IRON)
		b.lathe(Vector3(x + s * 2.2, 2.35, 48.5), [Vector2(0.12, 0), Vector2(0.06, 0.10), Vector2(0.035, 0.22), Vector2(0.035, 0.60)], 8)
		b.use("ashlar", STONE)
	k.lamp(Vector3(x, 3.1, 48.5), 1.3, 9.5)

func _barge(x: float, z: float) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, 0.02), Vector3(x, -1.15, z))
	b.use("deck", Color(0.20, 0.24, 0.25))
	b.box(Vector3(0, 0.30, 0), Vector3(11.0, 0.95, 2.6), 0.25)
	b.use("deck", Color(0.45, 0.18, 0.14))
	b.box(Vector3(-3.4, 1.25, 0), Vector3(3.2, 1.10, 1.9), 0.06)
	b.use("slate", Color(0.6, 0.62, 0.62))
	b.box(Vector3(-3.4, 1.86, 0), Vector3(3.5, 0.10, 2.2), 0.03)
	for i in 2:
		k.glass(Vector3(-4.1 + i * 1.1, 1.05, 0.96), Vector3(-3.6 + i * 1.1, 1.50, 0.96), 1.0, 0.0, 0.0)
		k.glass(Vector3(-3.6 + i * 1.1, 1.05, -0.96), Vector3(-4.1 + i * 1.1, 1.50, -0.96), 1.0, 0.0, 0.0)
	b.use("iron", IRON)
	b.tube([Vector3(-4.4, 1.9, 0.5), Vector3(-4.4, 2.7, 0.5)], 0.07, 0.07, 7)
	k.smoke.append(b.xf * Vector3(-4.4, 2.8, 0.5))
	for i in 5:
		b.prop(["Bag", "Crate_Wooden", "Barrel"][i % 3], Vector3(0.2 + i * 0.95, 0.76, 0.35 * (1 if i % 2 else -1)), i * 0.7, 0.9)
	k.lamp(Vector3(-3.2, 1.9, -1.5), 0.6, 4.5, Color("ffa54e"), "oil")
	_home()

# ---------------------------------------------------------------- stalls and all the rest

func _stall(x: float, z: float, yaw: float, c1: Color, c2: Color, goods: Array) -> void:
	k.at(x, 0.01, z, yaw)
	b.prop("Stall_Empty", Vector3.ZERO, 0.0, 1.0)
	b.solid(Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 0.95))
	k.awning(-1.0, 1.0, 2.72, 1.05, c1, c2)
	for i in goods.size():
		b.prop(goods[i], Vector3(-0.60 + i * 0.62, 0.93, 0.05), 0.1 * (i - 1), 0.72)
	_home()

func _stalls() -> void:
	var cream := Color("dccfb0")
	# out in the open, along the shops
	_stall(-21.0, 17.2, 0.0, Color("7c1f22"), cream, ["FarmCrate_Apple", "FarmCrate_Carrot", "FarmCrate_Empty"])
	_stall(-30.5, 17.2, 0.0, Color("2c4a6a"), cream, ["FarmCrate_Carrot", "FarmCrate_Apple", "FarmCrate_Carrot"])
	# under the roof: vegetables, bread, cloth, pots
	_stall(-31.6, 24.0, PI, Color("2f5a48"), cream, ["FarmCrate_Carrot", "FarmCrate_Empty", "FarmCrate_Apple"])
	_stall(-18.4, 24.0, PI, Color("6a3a24"), cream, ["FarmCrate_Apple", "FarmCrate_Apple", "FarmCrate_Carrot"])
	_table(-25.0, 24.0, PI, "pots")
	_table(-31.6, 29.2, 0.0, "bread")
	_table(-25.0, 29.2, 0.0, "cloth")
	_table(-18.4, 29.2, 0.0, "books")
	_flower_stall(-39.0, 33.2)
	b.prop("Barrel_Apples", Vector3(-19.4, 0, 17.4), 0.2)
	b.prop("Barrel", Vector3(-32.2, 0, 17.4), 0.5)
	b.solid(Vector3(-19.4, 0.5, 17.4), Vector3(0.7, 1.0, 0.7))
	b.solid(Vector3(-32.2, 0.5, 17.4), Vector3(0.7, 1.0, 0.7))
	t._cart(-46.6, 19.6, 0.9)
	t._cart(-12.4, 26.4, PI * 0.55)

## A trestle table with a cloth over it, under the roof.
func _table(x: float, z: float, yaw: float, what: String) -> void:
	k.at(x, 0.01, z, yaw)
	b.prop("Table_Large", Vector3.ZERO, 0.0, 0.92)
	b.use("cloth", {"pots": Color(0.46, 0.40, 0.30), "bread": Color(0.80, 0.76, 0.66), "cloth": Color(0.30, 0.20, 0.24), "books": Color(0.22, 0.30, 0.26)}[what])
	b.box(Vector3(0, 0.755, 0), Vector3(2.72, 0.02, 1.08), 0.004)
	b.box(Vector3(0, 0.56, 0.54), Vector3(2.72, 0.40, 0.016), 0.0)
	b.solid(Vector3(0, 0.5, 0), Vector3(2.7, 1.0, 1.05))
	match what:
		"pots":
			for i in 5:
				b.prop(["Vase_4", "Pot_1", "Vase_2", "Pot_1_Lid", "Vase_4"][i], Vector3(-1.05 + i * 0.52, 0.77, -0.05 + 0.18 * (i % 2)), i * 0.8, 0.62 if i % 2 else 0.8)
			for i in 6:
				k.cup(Vector3(-1.1 + i * 0.42, 0.77, 0.38), false)
		"bread":
			for i in 13:
				k.loaf(Vector3(-1.15 + (i % 7) * 0.38, 0.79 + (0.13 if i > 6 else 0.0), -0.12 + (0.26 if i < 7 else 0.12) + 0.05 * (i % 2)), rr.randf_range(0.8, 1.15))
		"cloth":
			for i in 9:
				b.use("cloth", [Color("6a2a2c"), Color("2c3f55"), Color("7a6a48"), Color("3a4a38"), Color("5a3a5a")][i % 5])
				b.box(Vector3(-1.10 + (i % 5) * 0.54, 0.84 + (0.13 if i > 4 else 0.0), 0.02), Vector3(0.46, 0.13, 0.66), 0.035, Basis(Vector3.UP, rr.randf_range(-0.08, 0.08)))
		"books":
			for i in 7:
				b.prop(["Book_Stack_1", "BookGroup_Small_1", "Book_Stack_2", "BookGroup_Small_3"][i % 4], Vector3(-1.05 + i * 0.35, 0.77, 0.10 * (i % 3) - 0.08), rr.randf_range(-0.4, 0.4))
	_home()

## Buckets in three steps, full of flowers: where the flower seller stands.
func _flower_stall(x: float, z: float) -> void:
	k.at(x, 0.01, z, PI * 0.5)
	b.use("deck", Color(0.36, 0.30, 0.24))
	for i in 3:
		b.box(Vector3(0, 0.16 + i * 0.26, 0.55 - i * 0.42), Vector3(2.6, 0.32 + i * 0.52, 0.40), 0.012)
	var kinds := [Color("c23a3a"), Color("e6d9c8"), Color("7a4aa0"), Color("e0b23a"), Color("d98aa0"), Color("4a64b0")]
	for i in 3:
		for j in 4:
			var p := Vector3(-0.98 + j * 0.65, 0.34 + i * 0.52, 0.55 - i * 0.42)
			b.prop("Bucket_Metal", p, j * 1.1, 0.72)
			k.leaf_ball(p + Vector3(0, 0.36, 0), 0.17, 5, 1, Color(0.66, 0.85, 0.58), 0.20)
			blooms(p + Vector3(0, 0.44, 0), 0.17, 8, kinds[(i * 4 + j * 5) % 6], 0.042)
	k.awning(-1.3, 1.3, 2.75, 1.5, Color("5a3a5a"), Color("dccfb0"))
	b.use("varnish", Color(0.32, 0.22, 0.15))
	for s in [-1.28, 1.28]:
		b.box(Vector3(s, 1.38, -0.05), Vector3(0.08, 2.76, 0.08), 0.01)
		b.box(Vector3(s, 1.16, 1.42), Vector3(0.06, 2.32, 0.06), 0.01)
	k.lantern(Vector3(0, 2.05, 0.9), 0.09, 0.13, 0.28)
	k.lamp(Vector3(0, 2.05, 1.1), 0.9, 5.5, Color("ffb668"), "oil")
	b.solid(Vector3(0, 0.6, 0.1), Vector3(2.7, 1.2, 1.4))
	_home()

func _furniture() -> void:
	for q in [[-46.0, 15.0], [-17.6, 14.6], [-6.6, 24.4], [-49.0, 34.4], [-20.6, 40.2], [-10.0, 40.2]]:
		k.gas_lamp(Vector3(q[0], 0, q[1]))
	for q in [["lamp_shops", -28.4, 15.0], ["lamp_cabs", -6.6, 34.6], ["lamp_quay", -36.0, 40.2]]:        # these three have gone out (turned2_city.gd)
		var p := Vector3(q[1], 0, q[2])
		k.gas_lamp(p, 1.0, q[0])
		a.single(q[0], p + Vector3(0, 3.0, 0))[1].flame(Vector3.ZERO, 0.185)
	for q in [[-33.4, 39.6, PI], [-16.0, 39.6, PI], [-13.2, 22.0, PI * 0.5], [-42.6, 21.2, PI]]:
		k.bench(Vector3(q[0], 0.01, q[1]), q[2])
	k.tree(Vector3(-28.0, 0, 38.6), 7.6, 0.85, Color(1.0, 0.94, 0.80))
	k.tree(Vector3(-8.4, 0, 38.8), 8.2, 0.85, Color(1.0, 0.90, 0.76))
	k.tree(Vector3(-48.4, 0, 27.6), 7.8, 0.8, Color(1.0, 0.92, 0.80))
	# the pump and its trough
	k.at(-37.6, 0, 16.4)
	b.use("iron", Color(0.20, 0.32, 0.30))
	b.lathe(Vector3.ZERO, [Vector2(0.24, 0), Vector2(0.24, 0.12), Vector2(0.15, 0.20), Vector2(0.13, 1.15), Vector2(0.18, 1.22), Vector2(0.18, 1.34), Vector2(0.07, 1.52), Vector2(0, 1.62)], 12)
	b.tube([Vector3(0, 1.05, 0.10), Vector3(0, 1.05, 0.34), Vector3(0, 0.90, 0.40)], 0.035, 0.035, 7)
	b.tube([Vector3(0.12, 1.28, 0), Vector3(0.40, 1.42, 0), Vector3(0.62, 1.05, 0)], 0.022, 0.018, 6)
	b.use("ashlar", STONE)
	b.box(Vector3(0, 0.27, 0.62), Vector3(1.5, 0.54, 0.62), 0.05)
	b.use("cloth", Color(0.02, 0.03, 0.03))
	b.box(Vector3(0, 0.545, 0.62), Vector3(1.26, 0.004, 0.40), 0.0)
	b.solid(Vector3(0, 0.6, 0.35), Vector3(1.6, 1.2, 1.2))
	_home()
	# the notice board by the mouth of the passage
	k.at(-19.0, 0.0, TOP + 0.50)
	b.use("varnish", Color(0.27, 0.18, 0.12))
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 1.05, 1.10, 0), Vector3(0.10, 2.20, 0.10), 0.01)
	b.box(Vector3(0, 1.45, 0), Vector3(2.05, 1.20, 0.06), 0.01)
	b.use("slate")
	for s in [-1.0, 1.0]:
		b.box(Vector3(0, 2.26, s * 0.13), Vector3(2.5, 0.04, 0.32), 0.0, Basis(Vector3(1, 0, 0), s * 0.55))
	b.solid(Vector3(0, 1.0, 0), Vector3(2.3, 2.0, 0.24))
	for q in [[-0.62, 1.62, ["NOTICE", "TO ALL"], 0.55], [0.02, 1.38, ["WANTED", "HONEST HANDS"], 0.62], [0.66, 1.60, ["LOST", "PLEASE READ"], 0.50]]:
		bill(Vector3(q[0], q[1], 0.036), 0.0, q[2], [Color("e0d6b8"), Color("d9cba4"), Color("e6dcc4")][int(q[0] + 1.0) % 3], q[3])
	_home()
	# the cab stand
	t._carriage(-10.4, 34.0, PI * 0.5, "horse2")
	b.prop("Bucket_Wooden_1", Vector3(-11.8, 0, 31.0), 0.5)
	b.prop("Bag", Vector3(-9.2, 0, 36.2), 1.1)
	# crates by the shops, sacks before the grain dealer
	for q in [["Crate_Wooden", -25.4, 13.0, 0.2, 0.85], ["Crate_Wooden", -24.6, 13.05, 0.6, 0.75], ["Barrel", -34.6, 13.0, 0.4, 0.95], ["Bag", -5.0, 23.2, 1.2, 1.0], ["Bag", -5.05, 23.9, 0.4, 1.0], ["Bag", -5.0, 24.6, 2.0, 0.9], ["Barrel", -5.0, 30.8, 0.4, 1.0]]:
		b.prop(q[0], Vector3(q[1], 0.01, q[2]), q[3], q[4])
		b.solid(Vector3(q[1], 0.5, q[2]), Vector3(0.7, 1.0, 0.7))
	# the organ: a painted box on two wheels, a handle at its side
	var o: Array = a.single("organ", Vector3(-44.4, 0, 30.2), PI * 0.35)
	var ob = o[0]
	ob.use("paintwood", Color("6a1f22"))
	ob.box(Vector3(0, 1.02, 0), Vector3(1.05, 0.72, 0.58), 0.02)
	ob.use("iron", Color(2.6, 1.9, 0.85))
	for y in [0.70, 1.34]:
		ob.box(Vector3(0, y, 0.0), Vector3(1.09, 0.035, 0.62), 0.006)
	for i in 7:                                             # its pipes
		ob.lathe(Vector3(-0.36 + i * 0.12, 0.80, 0.295), [Vector2(0.032, 0), Vector2(0.032, 0.30 + 0.06 * absf(i - 3.0)), Vector2(0.022, 0.32 + 0.06 * absf(i - 3.0))], 7)
	ob.use("varnish", Color(0.30, 0.20, 0.13))
	for s in [-1.0, 1.0]:
		ob.tube([Vector3(-0.45, 0.62, s * 0.26), Vector3(-1.15, 0.86, s * 0.26)], 0.030, 0.024, 6)
		ob.tube([Vector3(0.40, 0.66, s * 0.20), Vector3(0.46, 0.0, s * 0.24)], 0.030, 0.026, 6)
	ob.use("iron", Color(0.30, 0.30, 0.32))
	for s in [-1.0, 1.0]:
		ob.lathe(Vector3(-0.30, 0.36, s * 0.36) - Vector3(0, 0, 0.02), [Vector2(0.30, 0), Vector2(0.36, 0), Vector2(0.36, 0.04), Vector2(0.30, 0.04), Vector2(0.30, 0)], 18, Basis(Vector3(1, 0, 0), PI * 0.5))
		for i in 4:
			var u := PI * i / 4.0
			ob.tube([Vector3(-0.30 + cos(u) * 0.31, 0.36 + sin(u) * 0.31, s * 0.36), Vector3(-0.30 - cos(u) * 0.31, 0.36 - sin(u) * 0.31, s * 0.36)], 0.012, 0.012, 4)
	ob.solid(Vector3(0, 0.7, 0), Vector3(1.3, 1.4, 0.8))
	for i in 46:
		k.fallen(Vector3(rr.randf_range(WEST + 1.0, EAST - 1.0), 0.012, rr.randf_range(TOP + 1.0, QUAY - 0.6)), rr.randf_range(0.5, 1.0))
	b.use("cloth", Color(0.70, 0.68, 0.60))                  # bunting from the hall to the tower and the shops
	for q in [[Vector3(-34.4, 4.6, 26.5), Vector3(-40.6, 6.2, 25.6)], [Vector3(-25.0, 4.0, 21.5), Vector3(-28.0, 6.0, 12.3)], [Vector3(-15.6, 4.4, 26.5), Vector3(-4.6, 5.6, 26.0)]]:
		var line: Array = []
		for i in 13:
			var u := i / 12.0
			line.append((q[0] as Vector3).lerp(q[1], u) - Vector3(0, 0.55 * sin(u * PI), 0))
		b.use("cloth", Color(0.30, 0.27, 0.22))
		b.tube(line, 0.008, 0.008, 4)
		for i in 12:
			var p0: Vector3 = line[i]
			var p1: Vector3 = line[i + 1]
			var m := (p0 + p1) * 0.5
			var d := (p1 - p0) * 0.36
			b.use("cloth", [Color("7c2a2a"), Color("c9b98a"), Color("2c4a5a"), Color("b8862f")][i % 4])
			b.poly([m + d, m - d, m - Vector3(0, 0.34, 0)])
			b.poly([m - d, m + d, m - Vector3(0, 0.34, 0)])

## Where people stand and walk, what can be looked at.
func _story() -> void:
	a.spot("grinder", -45.1, 31.0, PI * 0.35)
	a.spot("flowers", -38.05, 31.25, PI * 0.45)             # beside her buckets, not behind them
	a.spot("market_baker", -31.6, 28.2, 0.0)
	a.spot("market_books", -18.4, 28.2, 0.0)
	a.spot("market_pots", -25.0, 25.0, PI)
	a.spot("market_greens", -31.6, 25.0, PI)
	a.spot("cabman", -8.4, 32.2, -PI * 0.6)
	a.spot("reader", -16.6, 39.0, PI)
	a.spot("paper_boy", -14.6, 14.4, 0.6)
	a.spot("by_pump", -36.4, 17.6, -PI * 0.7)
	a.spot("window_shopper", -29.4, 13.1, PI)
	a.spot("mk_lamplighter", -26.6, 16.4, 0.5)
	a.spot("bench_quay", -33.4, 39.6, PI)
	a.spot("bench_read", -16.0, 39.6, PI)
	a.spot("grain_dealer", -5.2, 28.6, -PI * 0.5)
	a.spot("flour_boy", -5.7, 22.6, 0.3)
	a.spot("under_clock", -39.4, 28.6, PI * 0.4)
	a.spot("by_rail", -26.2, 41.35, PI)
	a.spot("trail", -6.0, 24.7, 0.0)
	a.spawn("by_chain", -24.7, 41.2, 0.0)
	a.use("canal_steps", -24.2, 41.3, "wait", 1.3, 1.2, Vector3(-23.9, 1.15, 42.4))
	a.use("tower_door", TOWER.x, 28.6, "look", 1.2, 1.5, Vector3(TOWER.x, 2.02, 27.0))
	a.use("market_gate", -1.2, 0.0, "look", 1.5, 1.5, Vector3(-2.4, 1.5, 0.0))
	a.spawn("from_cab", -12.6, 33.0, -PI * 0.5)
	a.paths["mk_round"] = PackedVector3Array([Vector3(-37.4, 0, 19.6), Vector3(-13.6, 0, 19.8), Vector3(-13.8, 0, 33.6), Vector3(-36.6, 0, 34.8)])
	a.paths["mk_quay"] = PackedVector3Array([Vector3(-46.0, 0, 40.9), Vector3(-26.0, 0, 41.0), Vector3(-7.4, 0, 40.9), Vector3(-26.0, 0, 41.2)])
	a.paths["mk_shops"] = PackedVector3Array([Vector3(-13.2, 0, 15.6), Vector3(-26.0, 0, 15.8), Vector3(-41.0, 0, 15.7), Vector3(-26.0, 0, 15.4)])
	a.paths["mk_cross"] = PackedVector3Array([Vector3(-10.2, 0, 13.6), Vector3(-14.4, 0, 21.0), Vector3(-14.6, 0, 37.0), Vector3(-9.0, 0, 28.0)])
	a.paths["mk_barrow"] = PackedVector3Array([Vector3(-12.2, 0, 20.4), Vector3(-36.4, 0, 20.4), Vector3(-37.8, 0, 36.6), Vector3(-15.0, 0, 36.6)])
	a.spawn("from_passage", -10.0, 13.4, 0.0)
	a.spawn("market", -14.0, 20.0, -PI * 0.4)
	a.spawn("bridge", -1.0, 40.0, 0.0)
	a.use("bridge_gate", -1.0, 40.2, "look", 1.6, 1.5, Vector3(-1.0, 1.5, 41.0))
	a.use("arches_gate", -49.0, 40.2, "look", 1.6, 1.5, Vector3(-49.0, 1.5, 41.0))
	a.use("passage_gate", -10.0, -3.4, "look", 1.6, 1.5, Vector3(-10.0, 1.5, -4.4))
	a.use("notice_board", -19.0, 13.5, "read", 1.15, 1.45, Vector3(-19.0, 1.95, 12.6))

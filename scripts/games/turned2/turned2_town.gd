extends RefCounted

## Turned (3D): Vellmoor outdoors. "street" (her house, the bakery with the side lane, The Crooked Lantern,
## the alley, the square with its fountain and church), "harbor" (the quay on the way to the cigar shop) and
## "night_road" (the west gate, the forest path, the priest's house in its vines).
## x runs along the way she walks, z runs south, metres. House fronts on the north side stand on NORTH.

const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Glass = preload("res://scripts/games/turned2/turned2_glasshouse.gd")
const Market = preload("res://scripts/games/turned2/turned2_market.gd")
const Finds = preload("res://scripts/games/turned2/turned2_finds.gd")
const Ways = preload("res://scripts/games/turned2/turned2_tunnels.gd")
const Hatches = preload("res://scripts/games/turned2/turned2_hatches.gd")

const NORTH := -5.8            # the line of the fronts
const SOUTH := 5.8
const KERB := 3.4              # half the width of the road
const WALK := 0.14             # height of the pavement
const IRON := Color(0.40, 0.42, 0.44)
const BLACK := Color("191512")
const GREEN := Color("1c3a30")
const TEAL := Color("1d3b42")
const WINE := Color("4a1a1c")
const FOREST_SEED := -9171804944533414014   # where the dice stand when the forest is planted: the houses before it may change, the trees stay

var a: Area
var b
var k

func plan(area: Area, id: String) -> void:
	a = area
	a.start(id, hash(id))
	b = a.b
	k = a.k
	b.wet = 1.0
	call("_cathedral_hill" if id == "hill" else "_" + id)        # (_hill is the forest's ground)
	Hatches.draw(a, b, k)
	b.xf = Transform3D.IDENTITY

# ---------------------------------------------------------------- shared pieces

func _home() -> void:
	b.xf = Transform3D.IDENTITY

func _north(x: float, z: float = NORTH) -> void:
	k.at(x, WALK, z)

func _south(x: float, z: float = SOUTH) -> void:        # x = its left end as seen from the road, i.e. the east end
	k.at(x, WALK, z, PI)

func _ground(layer: String, x0: float, x1: float, z0: float, z1: float, y: float = 0.0, tint: Color = Color.WHITE, step: float = 9.0) -> void:
	b.xf = Transform3D.IDENTITY
	b.use(layer, tint)
	var nx := maxi(1, roundi((x1 - x0) / step))
	var nz := maxi(1, roundi((z1 - z0) / step))
	for i in nx:
		for j in nz:
			var xa := lerpf(x0, x1, float(i) / nx)
			var xb := lerpf(x0, x1, float(i + 1) / nx)
			var za := lerpf(z0, z1, float(j) / nz)
			var zb := lerpf(z0, z1, float(j + 1) / nz)
			b.quad(Vector3(xa, y, zb), Vector3(xb, y, zb), Vector3(xb, y, za), Vector3(xa, y, za))

## Pavement slabs with a kerb towards the road (side +1: the road is at +z).
func _pavement(x0: float, x1: float, z_wall: float, side: float) -> void:
	var z_kerb := z_wall + side * (absf(z_wall) - KERB)
	_ground("flagstone", x0, x1, minf(z_wall, z_kerb), maxf(z_wall, z_kerb), WALK, Color(1.05, 1.03, 1.0))
	a.floor_at(x0, z_wall - side * 1.0, x1, z_kerb + side * 0.2, WALK)
	b.use("ashlar", Color(0.62, 0.62, 0.60))
	var n := roundi((x1 - x0) / 1.25)
	for i in n:
		b.box(Vector3(x0 + (x1 - x0) * (i + 0.5) / n, WALK * 0.5 + 0.004, z_kerb + side * 0.10), Vector3((x1 - x0) / n - 0.012, WALK, 0.24), 0.022, Basis.IDENTITY, ["-y"])

func _drain(x: float, z: float) -> void:
	b.use("iron", Color(0.34, 0.35, 0.36))
	b.box(Vector3(x, 0.008, z), Vector3(0.62, 0.02, 0.40), 0.0)
	b.use("iron", Color(0.03, 0.03, 0.03))
	for i in 7:
		b.box(Vector3(x - 0.24 + i * 0.08, 0.0195, z), Vector3(0.035, 0.002, 0.30))

## The old graves east of the church, behind their railings: the further in, the older, and the more they lean.
func _churchyard() -> void:
	_home()
	_ground("grass", 108.6, 124.6, -20.35, -12.5, 0.025, Color(0.52, 0.56, 0.46), 4.0)
	# the gravel, from the gate to the last stone
	b.use("gravel", Color(0.72, 0.70, 0.66))
	var way := [Vector2(110.6, -11.6), Vector2(110.7, -14.0), Vector2(112.6, -15.8), Vector2(115.8, -16.3), Vector2(119.0, -16.2), Vector2(122.9, -16.5)]
	for i in way.size() - 1:
		for j in 4:
			var p: Vector2 = way[i].lerp(way[i + 1], j / 4.0)
			var q: Vector2 = way[i].lerp(way[i + 1], (j + 1) / 4.0)
			var n := (q - p).orthogonal().normalized() * 0.62
			b.quad(Vector3(p.x - n.x, 0.034, p.y - n.y), Vector3(q.x - n.x, 0.034, q.y - n.y), Vector3(q.x + n.x, 0.034, q.y + n.y), Vector3(p.x + n.x, 0.034, p.y + n.y))
	k.railings(Vector3(108.5, 0, -12.5), Vector3(109.7, 0, -12.5))
	k.railings(Vector3(111.5, 0, -12.5), Vector3(124.5, 0, -12.5))
	k.railings(Vector3(108.5, 0, -20.0), Vector3(108.5, 0, -12.5))
	b.use("ashlar", Color(0.66, 0.68, 0.70))                 # two posts, and a gate that no longer shuts
	for x in [109.65, 111.55]:
		b.box(Vector3(x, 0.85, -12.5), Vector3(0.34, 1.70, 0.34), 0.03)
		b.lathe(Vector3(x, 1.70, -12.5), [Vector2(0.25, 0), Vector2(0.25, 0.05), Vector2(0.10, 0.12), Vector2(0.17, 0.26), Vector2(0.12, 0.40), Vector2(0, 0.44)], 10)
		b.solid(Vector3(x, 0.9, -12.5), Vector3(0.36, 1.8, 0.36))
	b.use("iron", IRON)
	var hinge := Vector3(111.36, 0.10, -12.5)
	var leaf := Vector3(-0.42, 0, -1.42)
	for y in [0.18, 1.12]:
		b.tube([hinge + Vector3(0, y, 0), hinge + leaf + Vector3(0, y - 0.05, 0)], 0.016, 0.016, 5)
	for i in 10:
		var q := hinge + leaf * (i + 0.5) / 10.0
		b.lathe(q, [Vector2(0.0095, 0.10), Vector2(0.0095, 1.22), Vector2(0.020, 1.25), Vector2(0, 1.38)], 5)
	b.solid(hinge + leaf * 0.5 + Vector3(0, 0.7, 0), Vector3(0.08, 1.4, 1.45), atan2(leaf.x, leaf.z), true)
	# the wall at the far end, and ivy on it
	b.use("brick_brown", Color(0.72, 0.68, 0.64))
	b.blocks_sun = true
	b.wall(Vector2(124.7, -21.0), Vector2(124.7, -12.3), 0, 2.7)
	b.blocks_sun = false
	b.use("ashlar", Color(0.60, 0.61, 0.62))
	b.box(Vector3(124.72, 2.75, -16.65), Vector3(0.36, 0.12, 8.7), 0.03)
	b.solid(Vector3(124.8, 1.4, -16.65), Vector3(0.3, 2.8, 8.7))
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(124.68, 0, -21.0))
	k.ivy(0.4, 8.4, 0.0, 2.6, 0.03, 0.8)
	_home()
	var rr := RandomNumberGenerator.new()                    # (dice of their own: nothing else in the street moves)
	rr.seed = 1644
	for q in [[112.6, -13.7, 0], [114.4, -13.6, 3], [116.3, -13.8, 1], [118.3, -13.7, 2], [120.2, -13.9, 0], [122.2, -13.8, 1],
			[109.6, -15.0, 1], [109.7, -17.0, 0], [118.9, -18.7, 3], [122.4, -19.0, 1]]:
		var old: float = clampf((q[0] - 109.0) / 14.0, 0.0, 1.0)
		_grave(q[0], q[1], q[2], old, rr)
	for what in Finds.STONES:                                 # those whose names the rain has eaten: only the picture is left (errand 8)
		_picture_stone(Finds.STONES[what], Finds.ROW_Z, what)
	_oldest_stone(123.62, -16.6)
	k.tree(Vector3(109.6, 0, -19.0), 7.5, 1.0, Color(0.42, 0.52, 0.42), true, 2)      # a yew by the church wall
	for i in 60:
		k.grass(Vector3(rr.randf_range(109.0, 124.2), 0.03, rr.randf_range(-19.9, -12.9)), rr.randf_range(0.25, 0.55), 3, Color(0.62, 0.66, 0.52))
	for i in 40:
		k.fallen(Vector3(rr.randf_range(109.0, 124.2), 0.035, rr.randf_range(-19.9, -12.9)), rr.randf_range(0.5, 1.0))
	k.gas_lamp(Vector3(107.9, 0, -11.9), 0.8)

## A gravestone: 0 round head, 1 a pointed head, 2 a cross, 3 a table tomb. old 0 .. 1: how far it leans and sinks.
func _grave(x: float, z: float, kind: int, old: float, rr: RandomNumberGenerator) -> void:
	var lean := Basis(Vector3(1, 0, 0), rr.randf_range(-0.05, 0.16) * (0.25 + 1.3 * old)) * Basis(Vector3(0, 0, 1), rr.randf_range(-0.14, 0.14) * (0.2 + 1.3 * old))
	var keep: Transform3D = b.xf
	b.xf = Transform3D(Basis(Vector3.UP, rr.randf_range(-0.12, 0.12)) * lean, Vector3(x, -0.04 - 0.16 * old, z))
	var c := Color(0.62, 0.65, 0.63).lerp(Color(0.44, 0.49, 0.40), old) * rr.randf_range(0.85, 1.12)
	c.a = 1.0
	b.use("ashlar", c, 0.7)
	var h: float = rr.randf_range(0.95, 1.25) - 0.15 * old
	var w: float = rr.randf_range(0.62, 0.78)
	match kind:
		0, 1:
			_slab(w, h, 0.13, 1 if kind == 1 else 0)
			b.box(Vector3(0, 0.05, 0), Vector3(w + 0.16, 0.14, 0.30), 0.02)
			b.use("ashlar", c.darkened(0.45), 0.7)              # what is left of the writing
			for i in 4:
				var ln: float = w * rr.randf_range(0.35, 0.68)
				b.box(Vector3(rr.randf_range(-0.02, 0.02), h * 0.66 - i * 0.10, 0.0655), Vector3(ln, 0.018, 0.002))
		2:
			b.box(Vector3(0, 0.12, 0), Vector3(0.70, 0.26, 0.42), 0.03)
			b.box(Vector3(0, 0.80, 0), Vector3(0.17, 1.25, 0.14), 0.025)
			b.box(Vector3(0, 1.08, 0), Vector3(0.66, 0.17, 0.13), 0.025)
		3:
			b.box(Vector3(0, 0.32, 0.2), Vector3(0.80, 0.66, 1.50), 0.03)
			b.box(Vector3(0, 0.70, 0.2), Vector3(0.98, 0.10, 1.70), 0.03)
	b.xf = keep
	b.solid(Vector3(x, 0.5, z + (0.2 if kind == 3 else 0.0)), Vector3(0.95 if kind == 3 else 0.72, 1.0, 1.65 if kind == 3 else 0.30))

## A stone with a picture on it, in a round hollow: "ship", "anchor", "lamb", "column", "hands".
func _picture_stone(x: float, z: float, what: String) -> void:
	var keep: Transform3D = b.xf
	var lean: float = {"ship": -0.05, "anchor": 0.06, "lamb": 0.03, "column": 0.0, "hands": -0.02}[what]
	b.xf = Transform3D(Basis(Vector3.UP, lean * 0.8) * Basis(Vector3(1, 0, 0), -0.05) * Basis(Vector3(0, 0, 1), lean), Vector3(x, -0.05, z))
	var c := Color(0.55, 0.58, 0.53)
	var light := c.lightened(0.24)
	if what == "column":                                      # a shaft that somebody carved broken
		b.use("ashlar", c, 0.7)
		b.box(Vector3(0, 0.13, 0), Vector3(0.66, 0.28, 0.60), 0.03)
		b.box(Vector3(0, 0.32, 0), Vector3(0.50, 0.12, 0.46), 0.03)
		b.lathe(Vector3(0, 0.38, 0), [Vector2(0.20, 0), Vector2(0.20, 0.05), Vector2(0.165, 0.08), Vector2(0.155, 0.62), Vector2(0.15, 0.80)], 14)
		b.use("ashlar", c.darkened(0.35), 0.7)
		for i in 9:
			var a := PI * i / 8.0
			b.tube([Vector3(cos(a) * 0.163, 0.48, sin(a) * 0.163), Vector3(cos(a) * 0.150, 1.10, sin(a) * 0.150)], 0.010, 0.009, 4)
		b.use("ashlar", light, 0.5)
		for q in [[-0.07, 0.10, 0.4], [0.05, 0.03, -0.5], [0.0, 0.16, 0.9]]:
			b.box(Vector3(q[0], 1.14 + q[1], 0.02), Vector3(0.17, 0.20, 0.18), 0.02, Basis(Vector3(0.3, 0.2, 1).normalized(), q[2]))
		b.use("ashlar", c.darkened(0.45), 0.7)
		for i in 3:
			b.box(Vector3(0, 0.20 - i * 0.055, 0.302), Vector3(0.34 - 0.07 * i, 0.014, 0.003))
		b.xf = keep
		b.solid(Vector3(x, 0.6, z), Vector3(0.62, 1.2, 0.56))
		return
	var small := what == "lamb"
	var w := 0.52 if small else 0.84
	var h := 0.84 if small else 1.26
	b.use("ashlar", c, 0.7)
	_slab(w, h, 0.14, 0)
	b.box(Vector3(0, 0.06, 0), Vector3(w + 0.18, 0.18, 0.34), 0.02)
	var o := Vector3(0, h - w * 0.5 - 0.02, 0.0705)
	var r := w * 0.40
	b.use("ashlar", c.darkened(0.42), 0.7)
	var hollow: Array = []
	for i in 26:
		hollow.append(o + Vector3(cos(TAU * i / 26.0) * r, sin(TAU * i / 26.0) * r, 0.001))
	b.poly(hollow, Vector3(1, 0, 0))
	b.use("ashlar", light, 0.6)
	var ring: Array = []
	for i in 25:
		var a := TAU * i / 24.0
		ring.append(o + Vector3(cos(a) * r, sin(a) * r, 0.004))
	b.tube(ring, 0.014, 0.014, 5)
	match what:
		"ship":
			_relief(o, [Vector2(-0.23, -0.10), Vector2(-0.15, -0.20), Vector2(0.14, -0.20), Vector2(0.23, -0.08), Vector2(0.10, -0.12), Vector2(-0.10, -0.12)], 0.035)
			for m in [[-0.12, 0.13], [0.01, 0.21], [0.13, 0.12]]:
				b.tube([o + Vector3(m[0], -0.13, 0.016), o + Vector3(m[0], m[1] + 0.03, 0.016)], 0.007, 0.005, 5)
				for j in 2:
					var y: float = -0.07 + j * (m[1] + 0.08) * 0.52
					var t: float = (m[1] + 0.06) * 0.42
					_relief(o, [Vector2(m[0] - 0.052, y), Vector2(m[0] + 0.056, y), Vector2(m[0] + 0.040, y + t), Vector2(m[0] - 0.038, y + t)], 0.030)
			for i in 6:
				b.tube([o + Vector3(-0.25 + i * 0.085, -0.225, 0.008), o + Vector3(-0.21 + i * 0.085, -0.208, 0.012), o + Vector3(-0.17 + i * 0.085, -0.225, 0.008)], 0.008, 0.008, 4)
		"anchor":
			b.tube([o + Vector3(0, 0.17, 0.018), o + Vector3(0, -0.21, 0.018)], 0.022, 0.026, 7)
			b.tube([o + Vector3(-0.12, 0.115, 0.018), o + Vector3(0.12, 0.115, 0.018)], 0.018, 0.018, 6)
			b.tube([o + Vector3(-0.19, -0.05, 0.018), o + Vector3(-0.15, -0.15, 0.020), o + Vector3(0, -0.225, 0.022), o + Vector3(0.15, -0.15, 0.020), o + Vector3(0.19, -0.05, 0.018)], 0.020, 0.020, 7)
			for s in [-1.0, 1.0]:
				_relief(o, [Vector2(s * 0.245, -0.075), Vector2(s * 0.195, 0.015), Vector2(s * 0.135, -0.055)] if s < 0.0 else [Vector2(0.135, -0.055), Vector2(0.195, 0.015), Vector2(0.245, -0.075)], 0.032)
			var eye: Array = []
			for i in 13:
				eye.append(o + Vector3(cos(TAU * i / 12.0) * 0.042, 0.215 + sin(TAU * i / 12.0) * 0.042, 0.016))
			b.tube(eye, 0.012, 0.012, 5)
		"lamb":
			var flat := Basis.from_scale(Vector3(1, 1, 0.34))
			for q in [[0.075, -0.045, 0.062], [0.025, -0.030, 0.064], [-0.028, -0.040, 0.060], [0.045, -0.075, 0.058], [-0.015, -0.080, 0.056], [0.095, -0.080, 0.045], [-0.055, 0.000, 0.044]]:
				b.lathe(o + Vector3(q[0], q[1], 0.004), [Vector2(0, -q[2]), Vector2(q[2] * 0.72, -q[2] * 0.70), Vector2(q[2], 0.0), Vector2(q[2] * 0.72, q[2] * 0.70), Vector2(0, q[2])], 10, flat)      # the fleece, lump by lump
			b.lathe(o + Vector3(-0.098, 0.030, 0.012), [Vector2(0, -0.046), Vector2(0.021, -0.034), Vector2(0.032, 0.006), Vector2(0.024, 0.030), Vector2(0, 0.038)], 12, Basis(Vector3(0, 0, 1), -0.95) * Basis.from_scale(Vector3(1, 1, 0.55)))
			b.tube([o + Vector3(-0.068, 0.046, 0.024), o + Vector3(-0.038, 0.020, 0.028)], 0.014, 0.006, 6)              # an ear that hangs down
			b.tube([o + Vector3(-0.060, -0.085, 0.022), o + Vector3(-0.100, -0.108, 0.022), o + Vector3(-0.060, -0.122, 0.020)], 0.013, 0.011, 6)
			b.tube([o + Vector3(0.080, -0.105, 0.022), o + Vector3(0.030, -0.122, 0.022)], 0.014, 0.011, 6)
		"hands":                                                 # his from the left, with a button; hers from the right, with lace
			_relief(o, [Vector2(-0.31, -0.085), Vector2(-0.155, -0.070), Vector2(-0.155, 0.055), Vector2(-0.30, 0.075)], 0.052)
			_relief(o, [Vector2(0.155, -0.070), Vector2(0.31, -0.085), Vector2(0.30, 0.075), Vector2(0.155, 0.055)], 0.046)
			var flat := Basis(Vector3(0, 0, 1), PI * 0.5) * Basis.from_scale(Vector3(1, 1, 0.55))
			b.lathe(o + Vector3(-0.070, -0.004, 0.024), [Vector2(0, -0.110), Vector2(0.040, -0.095), Vector2(0.066, -0.010), Vector2(0.060, 0.060), Vector2(0, 0.100)], 14, flat)
			b.lathe(o + Vector3(0.066, -0.008, 0.026), [Vector2(0, -0.110), Vector2(0.054, -0.060), Vector2(0.060, 0.010), Vector2(0.036, 0.095), Vector2(0, 0.110)], 14, flat)
			for i in 4:                                           # her fingers go over his hand, his thumb over hers
				var drop := 0.030 - i * 0.0245
				b.tube([o + Vector3(0.030, drop, 0.052), o + Vector3(-0.012, drop + 0.003, 0.064), o + Vector3(-0.058, drop - 0.001, 0.062), o + Vector3(-0.088 + absf(i - 1.0) * 0.010, drop - 0.012, 0.046)], 0.0150, 0.0105, 7)
			b.tube([o + Vector3(-0.095, 0.040, 0.044), o + Vector3(-0.040, 0.062, 0.060), o + Vector3(0.020, 0.058, 0.066), o + Vector3(0.058, 0.040, 0.060)], 0.022, 0.0125, 7)
			b.tube([o + Vector3(0.100, 0.040, 0.044), o + Vector3(0.050, 0.066, 0.046)], 0.020, 0.013, 7)
			b.use("ashlar", light.lightened(0.25), 0.5)
			b.lathe(o + Vector3(-0.190, -0.010, 0.054), [Vector2(0.022, 0), Vector2(0.018, 0.008), Vector2(0, 0.010)], 12, Basis(Vector3(1, 0, 0), PI * 0.5))
			for i in 6:                                           # lace
				b.lathe(o + Vector3(0.146, -0.068 + i * 0.024, 0.044), [Vector2(0.015, 0), Vector2(0.011, 0.008), Vector2(0, 0.010)], 8, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.use("ashlar", c.darkened(0.40), 0.7)                      # and what the rain has left of the name
	if what == "ship":
		k.sign_text("S", Vector3(-0.17, 0.40, 0.0715), 0.075, Color(0.13, 0.14, 0.12))
	for i in 2 if small else 3:
		var y := (0.24 if small else 0.40) - i * 0.085
		for j in 3:
			b.box(Vector3((-0.13 if what == "ship" and i == 0 else -0.21 * w / 0.84) + j * 0.17 * w / 0.84, y, 0.0705), Vector3([0.09, 0.05, 0.11][(i + j) % 3] * w / 0.84, 0.010, 0.002))
	b.use("ashlar", Color(0.30, 0.38, 0.22), 0.8)               # moss on the foot
	b.box(Vector3(w * 0.26, 0.185, 0.02), Vector3(w * 0.42, 0.035, 0.20), 0.012)
	b.xf = keep
	b.solid(Vector3(x, 0.5, z), Vector3(w + 0.05, 1.0, 0.32))

## A flat piece with an outline, `d` thick, that stands out from a stone.
func _relief(o: Vector3, pts: Array, d: float) -> void:
	var front: Array = []
	for q in pts:
		front.append(o + Vector3(q.x, q.y, d))
	b.poly(front, Vector3(1, 0, 0))
	for i in pts.size():
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		b.quad(o + Vector3(p.x, p.y, 0.0), o + Vector3(q.x, q.y, 0.0), o + Vector3(q.x, q.y, d), o + Vector3(p.x, p.y, d))

## An upright slab: round or pointed at the top, its front at +z.
func _slab(w: float, h: float, d: float, head: int) -> void:
	var pts: Array = [Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0)]
	var n := 10
	for i in n + 1:
		var t := PI * i / n
		if head == 0:
			pts.append(Vector2(cos(t) * w * 0.5, h - w * 0.5 + sin(t) * w * 0.5))
		else:
			var s := cos(t)
			pts.append(Vector2(s * w * 0.5, h - w * 0.62 + (1.0 - pow(absf(s), 1.7)) * w * 0.62))
	var front: Array = []
	var back: Array = []
	for q in pts:
		front.append(Vector3(q.x, q.y, d * 0.5))
		back.push_front(Vector3(q.x, q.y, -d * 0.5))
	b.poly(front, Vector3(1, 0, 0))
	b.poly(back, Vector3(1, 0, 0))
	for i in pts.size():
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		if p.distance_to(q) > 0.001 and i > 0:
			b.quad(Vector3(p.x, p.y, d * 0.5), Vector3(p.x, p.y, -d * 0.5), Vector3(q.x, q.y, -d * 0.5), Vector3(q.x, q.y, d * 0.5))

## The last one: a woman with her children round her, cut in the stone; every face is broken but one. It faces west, down the path.
func _oldest_stone(x: float, z: float) -> void:
	var keep: Transform3D = b.xf
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3(1, 0, 0), -0.09) * Basis(Vector3(0, 0, 1), 0.045), Vector3(x, -0.10, z))
	var c := Color(0.47, 0.51, 0.44)
	b.use("limewash", c, 0.6)
	_slab(1.62, 2.15, 0.30, 0)
	b.box(Vector3(0, 0.10, 0.02), Vector3(1.86, 0.30, 0.52), 0.05)
	b.use("limewash", c.darkened(0.32), 0.6)                    # the hollow the figures stand in
	b.lathe(Vector3(0, 1.32, 0.151), [Vector2(0.66, 0), Vector2(0, 0.001)], 24, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.box(Vector3(0, 0.98, 0.1515), Vector3(1.32, 0.70, 0.003))
	b.use("limewash", c.lightened(0.12), 0.6)
	b.box(Vector3(0, 0.62, 0.19), Vector3(1.40, 0.07, 0.10), 0.02)
	var folk := [[0.0, 0.655, 1.0, true, 0.0], [-0.26, 0.655, 0.56, true, 0.08], [0.25, 0.655, 0.62, true, -0.08], [-0.44, 0.655, 0.44, true, 0.12], [0.11, 0.655, 0.40, true, 0.0], [-0.12, 0.655, 0.36, true, 0.05]]
	for q in folk:
		_figure(Vector3(q[0], q[1], 0.17), q[2], q[3], q[4])
	_figure(Vector3(0.55, 0.655, 0.17), 0.40, false, -0.02)
	b.use("limewash", c.lightened(0.12), 0.6)
	for s in [-1.0, 1.0]:                                     # her arms, round all of them
		b.tube([Vector3(s * 0.10, 1.40, 0.20), Vector3(s * 0.22, 1.27, 0.235), Vector3(s * 0.33, 1.10, 0.225)], 0.042, 0.030, 6)
	b.use("limewash", c.darkened(0.10), 0.6)                    # the band where the name was
	b.box(Vector3(0, 0.45, 0.156), Vector3(1.18, 0.19, 0.02), 0.006)
	k.sign_text("I  L", Vector3(-0.14, 0.45, 0.170), 0.125, Color(0.10, 0.11, 0.09))
	b.use("limewash", c.darkened(0.42), 0.6)
	for i in 5:                                               # the rest is chisel marks
		b.box(Vector3(0.10 + i * 0.095, 0.45 + 0.018 * (i % 2), 0.1675), Vector3(0.012, 0.11, 0.002), 0.0, Basis(Vector3(0, 0, 1), 0.5 - 0.25 * (i % 3)))
	b.box(Vector3(-0.44, 0.45, 0.1675), Vector3(0.012, 0.12, 0.002), 0.0, Basis(Vector3(0, 0, 1), -0.4))
	b.xf = keep
	b.solid(Vector3(x + 0.05, 1.0, z), Vector3(0.5, 2.2, 1.75))
	# somebody still brings a light: a grave lantern on the ground before it
	k.lantern(Vector3(x - 0.62, 0.05, z + 0.52), 0.055, 0.075, 0.17)
	k.lamp(Vector3(x - 0.66, 0.26, z + 0.50), 0.85, 5.0, Color("ffa54e"), "candle")
	for i in 9:
		k.grass(Vector3(x - 0.42, 0.03, z - 0.8 + i * 0.2), 0.34, 3, Color(0.6, 0.66, 0.5))

## A figure in low relief, `s` tall of a grown one (1.02 m). broken = somebody took a hammer to the face.
func _figure(p: Vector3, s: float, broken: bool, turn: float) -> void:
	var flat := Basis(Vector3(0, 0, 1), turn) * Basis.from_scale(Vector3(1.0, 1.0, 0.42))
	b.use("limewash", Color(0.60, 0.64, 0.56), 0.6)
	b.lathe(p, [Vector2(0.17 * s, 0), Vector2(0.185 * s, 0.03 * s), Vector2(0.135 * s, 0.40 * s), Vector2(0.105 * s, 0.55 * s), Vector2(0.135 * s, 0.72 * s), Vector2(0.115 * s, 0.79 * s), Vector2(0.045 * s, 0.835 * s), Vector2(0.045 * s, 0.86 * s)], 14, flat)
	for i in 3:                                               # the folds of the gown
		b.tube([p + Vector3((i - 1) * 0.095 * s, 0.02, 0.070 * s), p + Vector3((i - 1) * 0.05 * s, 0.50 * s, 0.050 * s)], 0.014 * s, 0.006 * s, 5)
	var hd := p + Vector3(-turn * 0.93 * s, 0.945 * s, 0.0)
	b.lathe(hd, [Vector2(0, -0.095 * s), Vector2(0.050 * s, -0.080 * s), Vector2(0.074 * s, -0.01 * s), Vector2(0.066 * s, 0.055 * s), Vector2(0, 0.095 * s)], 12, Basis.from_scale(Vector3(1, 1, 0.55)))
	if broken:
		b.use("limewash", Color(0.80, 0.82, 0.76), 0.35)
		for i in 5:
			var t := i * 2.4 + p.x * 9.0
			b.box(hd + Vector3(cos(t) * 0.026 * s, sin(t) * 0.034 * s, 0.026 * s), Vector3(0.062, 0.050, 0.030) * s, 0.0, Basis(Vector3(cos(t), sin(t), 0.6).normalized(), t * 1.7))
	else:                                                     # (a nose, a plait: it is a very small face)
		b.box(hd + Vector3(0.030 * s, -0.004 * s, 0.040 * s), Vector3(0.014, 0.030, 0.022) * s, 0.004)
		b.tube([hd + Vector3(-0.055 * s, 0.03 * s, 0.02 * s), hd + Vector3(-0.095 * s, -0.07 * s, 0.03 * s), hd + Vector3(-0.085 * s, -0.19 * s, 0.03 * s)], 0.024 * s, 0.010 * s, 6)
		b.tube([p + Vector3(0.06 * s, 0.68 * s, 0.05 * s), p + Vector3(0.17 * s, 0.52 * s, 0.05 * s)], 0.030 * s, 0.022 * s, 6)

func _litter(x0: float, x1: float, z0: float, z1: float, n: int) -> void:
	for i in n:
		k.fallen(Vector3(k.rng.randf_range(x0, x1), 0.0, k.rng.randf_range(z0, z1)), k.rng.randf_range(0.5, 1.0))

func _fence_line(x0: float, x1: float, z: float, y: float = WALK, h: float = 1.15) -> void:
	k.railings(Vector3(x0, y, z), Vector3(x1, y, z), h)

## A far row of plain blocks with lit windows, so that no street ends in nothing.
func _far_row(x0: float, x1: float, z: float, yaw: float, tall: float, lit: float = 0.4) -> void:
	var x := x0
	var w0: float = b.wet
	while x < x1 - 2.0:
		var w: float = minf(k.rng.randf_range(6.0, 11.0), x1 - x)
		var h: float = tall * k.rng.randf_range(0.75, 1.2)
		k.at(x if yaw == 0.0 else x + w, 0, z, yaw)
		var fl := int(h / 3.2)
		var cols := maxi(2, int(w / 2.6))
		var holes: Array = []
		for f in fl:
			for c in cols:
				var cx := w / cols * (c + 0.5)
				holes.append([cx - 0.45, cx + 0.45, 1.1 + f * 3.1, 2.7 + f * 3.1])
		b.use(["brick_brown", "ashlar", "brick_red"][k.rng.randi() % 3], Color(0.7, 0.7, 0.7))
		b.wall(Vector2(0, 0), Vector2(w, 0), 0, h, holes, 0.12)
		var was: float = k.lit
		k.lit = lit
		for q in holes:
			k.glass(Vector3(q[0], q[2], -0.10), Vector3(q[1], q[3], -0.10))
		k.lit = was
		b.wall(Vector2(w, 0), Vector2(w, -7), 0, h)
		b.wall(Vector2(0, -7), Vector2(0, 0), 0, h)
		b.use("slate")
		var rh: float = k.rng.randf_range(1.8, 3.6)
		b.quad(Vector3(-0.2, h, 0.25), Vector3(w + 0.2, h, 0.25), Vector3(w + 0.2, h + rh, -3.5), Vector3(-0.2, h + rh, -3.5))
		b.use("brick_brown", Color(0.6, 0.6, 0.6))
		b.poly([Vector3(w, h, 0.0), Vector3(w, h, -7), Vector3(w, h + rh, -3.5)])
		b.poly([Vector3(0, h, -7), Vector3(0, h, 0.0), Vector3(0, h + rh, -3.5)])
		if k.rng.randf() < 0.6:
			k.chimney(w * 0.25, h + rh * 0.6, -3.0)
		x += w
	_home()
	b.wet = w0

func _stall(x: float, z: float, yaw: float, c1: Color, c2: Color, goods: Array) -> void:
	k.at(x, WALK, z, yaw)
	b.prop("Stall_Empty", Vector3.ZERO, 0.0, 1.0)
	b.solid(Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 0.95))
	k.awning(-1.0, 1.0, 2.72, 1.05, c1, c2)
	for i in goods.size():
		b.prop(goods[i], Vector3(-0.60 + i * 0.62, 0.93, 0.05), 0.1 * (i - 1), 0.72)
	_home()

func _cart(x: float, z: float, yaw: float) -> void:
	k.at(x, 0, z, yaw)
	b.use("deck", Color(0.62, 0.50, 0.40))
	b.box(Vector3(0, 0.78, 0), Vector3(1.9, 0.07, 1.0), 0.01)
	for s in [-1.0, 1.0]:
		b.box(Vector3(0, 0.98, s * 0.50), Vector3(1.9, 0.36, 0.04), 0.01)
		_wheel(Vector3(-0.15, 0.52, s * 0.62), 0.52)
		b.tube([Vector3(0.9, 0.76, s * 0.30), Vector3(2.3, 0.62, s * 0.28)], 0.035, 0.028, 6)
	b.box(Vector3(-0.94, 0.98, 0), Vector3(0.04, 0.36, 1.0), 0.01)
	b.prop("Barrel", Vector3(-0.45, 0.82, -0.05), 0.4, 0.85)
	b.prop("Bag", Vector3(0.35, 0.82, 0.10), 1.2, 0.85)
	b.solid(Vector3(0.2, 0.7, 0), Vector3(2.4, 1.4, 1.3))
	_home()

func _wheel(p: Vector3, r: float, wood: Color = Color(0.34, 0.24, 0.17)) -> void:
	b.use("varnish", wood)
	b.lathe(p - Vector3(0, 0, 0.035), [Vector2(r - 0.075, 0), Vector2(r, 0), Vector2(r, 0.07), Vector2(r - 0.075, 0.07), Vector2(r - 0.075, 0)], 22, Basis(Vector3(1, 0, 0), PI * 0.5))
	for i in 10:
		var t := TAU * i / 10.0
		b.tube([p, p + Vector3(cos(t), sin(t), 0) * (r - 0.05)], 0.018, 0.015, 5)
	b.use("iron", IRON)
	b.lathe(p - Vector3(0, 0, 0.09), [Vector2(0.0, 0), Vector2(0.05, 0.01), Vector2(0.07, 0.05), Vector2(0.07, 0.13), Vector2(0.05, 0.17), Vector2(0, 0.18)], 12, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.lathe(p - Vector3(0, 0, 0.040), [Vector2(r, 0), Vector2(r + 0.014, 0), Vector2(r + 0.014, 0.08), Vector2(r, 0.08)], 22, Basis(Vector3(1, 0, 0), PI * 0.5))

## The black carriage at the square; its horse is a model of its own (turned2_world.gd).
func _carriage(x: float, z: float, yaw: float, horse: String = "horse") -> void:
	k.at(x, 0, z, yaw)
	b.use("varnish", Color(0.045, 0.045, 0.055))
	var side: Array = [Vector3(-0.72, 0.62, 0), Vector3(0.62, 0.62, 0), Vector3(0.92, 1.05, 0), Vector3(0.80, 1.95, 0), Vector3(-0.92, 1.95, 0), Vector3(-1.02, 1.05, 0)]
	for s in [-1.0, 1.0]:
		var pts: Array = []
		for q in side:
			pts.append(Vector3(q.x, q.y, s * (0.62 if q.y < 1.0 else 0.72)))
		if s < 0.0:
			pts.reverse()
		b.poly(pts, Vector3(1, 0, 0))
		k.glass(Vector3(-0.24 * s, 1.28, s * 0.728), Vector3(0.24 * s, 1.78, s * 0.728), 1.0, 0.6, 0.0)
		b.use("iron", Color(2.0, 1.5, 0.7))
		b.box(Vector3(0, 1.20, s * 0.722), Vector3(1.75, 0.020, 0.014))
		b.box(Vector3(0.36, 1.08, s * 0.728), Vector3(0.09, 0.02, 0.03), 0.006)
		b.use("varnish", Color(0.045, 0.045, 0.055))
	for i in 5:
		var p0: Vector3 = side[(i + 1) % 6]
		var p1: Vector3 = side[(i + 2) % 6]
		var w0 := 0.62 if p0.y < 1.0 else 0.72
		var w1 := 0.62 if p1.y < 1.0 else 0.72
		b.quad(Vector3(p0.x, p0.y, w0), Vector3(p0.x, p0.y, -w0), Vector3(p1.x, p1.y, -w1), Vector3(p1.x, p1.y, w1))
	b.box(Vector3(-0.05, 2.0, 0), Vector3(1.95, 0.09, 1.60), 0.04)
	b.box(Vector3(1.45, 1.10, 0), Vector3(0.55, 0.10, 1.10), 0.03)
	b.box(Vector3(1.22, 1.34, 0), Vector3(0.09, 0.50, 1.10), 0.03)
	b.box(Vector3(1.75, 0.82, 0), Vector3(0.50, 0.06, 1.0), 0.02, Basis(Vector3(0, 0, 1), 0.35))
	for s in [-1.0, 1.0]:
		_wheel(Vector3(-0.92, 0.58, s * 0.86), 0.58, Color(0.12, 0.04, 0.04))
		_wheel(Vector3(1.35, 0.45, s * 0.86), 0.45, Color(0.12, 0.04, 0.04))
		k.lantern(Vector3(0.98, 1.45, s * 0.80), 0.055, 0.08, 0.20)
		b.use("varnish", Color(0.12, 0.05, 0.04))
		b.tube([Vector3(1.6, 0.66, s * 0.30), Vector3(2.4, 0.80, s * 0.42), Vector3(4.2, 1.05, s * 0.42)], 0.032, 0.026, 7)
	k.lamp(Vector3(1.0, 1.55, 0.95), 0.7, 4.5)
	b.use("iron", IRON)
	b.tube([Vector3(-0.92, 0.58, -0.8), Vector3(-0.92, 0.58, 0.8)], 0.03, 0.03, 7)
	b.tube([Vector3(1.35, 0.45, -0.8), Vector3(1.35, 0.45, 0.8)], 0.03, 0.03, 7)
	b.solid(Vector3(0.6, 1.0, 0), Vector3(3.4, 2.0, 1.9))
	b.solid(Vector3(3.4, 0.8, 0), Vector3(2.4, 1.6, 0.9))
	a.spot(horse, x + cos(yaw) * 3.35, z - sin(yaw) * 3.35, yaw + PI * 0.5)
	_home()

func _fountain(x: float, z: float) -> void:
	k.at(x, 0, z)
	b.use("flagstone")
	b.lathe(Vector3.ZERO, [Vector2(3.6, 0), Vector2(3.6, 0.14), Vector2(3.1, 0.14), Vector2(3.1, 0.28), Vector2(2.6, 0.28)], 28)
	b.use("ashlar", Color(0.80, 0.80, 0.78))
	b.lathe(Vector3.ZERO, [Vector2(2.6, 0.28), Vector2(2.6, 0.36), Vector2(2.45, 0.42), Vector2(2.45, 0.78), Vector2(2.62, 0.84), Vector2(2.62, 0.92), Vector2(2.22, 0.92), Vector2(2.22, 0.30)], 28)
	b.lathe(Vector3.ZERO, [Vector2(0.55, 0.25), Vector2(0.55, 0.45), Vector2(0.30, 0.60), Vector2(0.24, 1.20), Vector2(0.36, 1.40), Vector2(1.15, 1.72), Vector2(1.20, 1.80), Vector2(1.05, 1.80), Vector2(0.30, 1.60)], 22)
	b.lathe(Vector3.ZERO, [Vector2(0.24, 1.55), Vector2(0.16, 1.80), Vector2(0.14, 2.20), Vector2(0.26, 2.32), Vector2(0.62, 2.46), Vector2(0.64, 2.52), Vector2(0.50, 2.52), Vector2(0.12, 2.42)], 18)
	# a hooded figure with her hands closed, worn smooth by the rain
	b.lathe(Vector3(0, 2.42, 0), [Vector2(0.20, 0), Vector2(0.23, 0.05), Vector2(0.17, 0.35), Vector2(0.15, 0.62), Vector2(0.19, 0.82), Vector2(0.17, 0.95), Vector2(0.075, 1.02), Vector2(0.115, 1.10), Vector2(0.12, 1.20), Vector2(0.075, 1.30), Vector2(0, 1.34)], 14)
	for s in [-1.0, 1.0]:
		b.tube([Vector3(s * 0.16, 3.26, 0.0), Vector3(s * 0.17, 3.08, 0.10), Vector3(s * 0.02, 3.10, 0.20)], 0.050, 0.035, 7)
	var m: String = b.mat
	b.mat = "water"
	b.tint(Color.WHITE)
	for q in [[2.24, 0.74], [1.08, 1.77], [0.52, 2.50]]:
		b.lathe(Vector3(0, q[1], 0), [Vector2(q[0], 0), Vector2(0, 0.001)], 24)
	b.mat = m
	b.solid(Vector3(0, 0.6, 0), Vector3(5.0, 1.3, 3.4))
	b.solid(Vector3(0, 0.6, 0), Vector3(3.4, 1.3, 5.0))
	b.solid(Vector3(0, 0.6, 0), Vector3(4.4, 1.3, 4.4), PI * 0.25)
	_home()

## The old church: a nave with buttresses and pointed windows, and a square tower with a spire over the door.
func _church(x: float, z: float) -> void:
	k.at(x, 0, z)
	var st := Color(0.66, 0.68, 0.70)
	b.use("ashlar", st)
	b.blocks_sun = true
	b.wall(Vector2(-3.2, 0), Vector2(3.2, 0), 0, 19.0, [[2.2, 4.2, 0.45, 3.4], [2.35, 4.05, 6.4, 10.4], [1.5, 2.9, 13.6, 17.0], [3.5, 4.9, 13.6, 17.0]], 0.5)
	b.wall(Vector2(3.2, 0), Vector2(3.2, -6.4), 0, 19.0, [[2.5, 3.9, 13.6, 17.0]], 0.4)
	b.wall(Vector2(-3.2, -6.4), Vector2(-3.2, 0), 0, 19.0, [[2.5, 3.9, 13.6, 17.0]], 0.4)
	b.wall(Vector2(3.2, -6.4), Vector2(-3.2, -6.4), 0, 19.0)
	b.blocks_sun = false
	for sx in [-1.0, 1.0]:                               # stepped buttresses at the corners
		for q in [[0.0, 5.0, 1.0], [5.0, 10.5, 0.75], [10.5, 16.0, 0.5]]:
			b.box(Vector3(sx * 3.25, (q[0] + q[1]) * 0.5, 0.18 + q[2] * 0.2), Vector3(0.9, q[1] - q[0], q[2] + 0.2), 0.05)
			b.box(Vector3(sx * (3.25 + q[2] * 0.35), (q[0] + q[1]) * 0.5, -0.30), Vector3(q[2] + 0.2, q[1] - q[0], 0.9), 0.05)
	for y in [5.2, 12.3, 18.8]:
		b.sweep(Vector3(-3.3, y, 0), Vector3(3.3, y, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.12, 0.05), Vector2(0.22, 0.16), Vector2(0.22, 0.26), Vector2(0, 0.34)])
	# the pointed doorway: arch over arch
	for i in 4:
		b.use("ashlar", st.lightened(0.05 * i))
		var hw := 1.0 + i * 0.20
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * (hw + 0.08), 1.65, 0.06 + i * 0.10), Vector3(0.18, 3.3, 0.22), 0.04)
			var pts: Array = []
			for j in 7:
				var t := j / 6.0
				pts.append(Vector3(s * (hw + 0.08) * cos(t * PI * 0.5) if j < 6 else 0.0, 3.3 + sin(t * PI * 0.5) * (1.35 + i * 0.20), 0.06 + i * 0.10))
			b.tube(pts, 0.11, 0.11, 6)
	b.use("varnish", Color(0.24, 0.13, 0.08))
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 0.48, 1.90, -0.34), Vector3(0.94, 2.95, 0.09), 0.012)
		b.use("iron", IRON)
		for y in [1.0, 2.0, 2.9]:
			b.box(Vector3(s * 0.45, y, -0.285), Vector3(0.78, 0.07, 0.02), 0.004)
		b.use("varnish", Color(0.24, 0.13, 0.08))
	b.use("ashlar", st)
	b.poly([Vector3(-1.0, 3.38, -0.32), Vector3(1.0, 3.38, -0.32), Vector3(0.72, 4.1, -0.32), Vector3(0, 4.65, -0.32), Vector3(-0.72, 4.1, -0.32)])
	k.glass(Vector3(-0.85, 6.4, -0.45), Vector3(0.85, 10.4, -0.45), 1.0, 0.0, 0.0)
	b.use("ashlar", st.lightened(0.08))
	for i in 3:
		b.box(Vector3(-0.42 + i * 0.42, 8.4, -0.40), Vector3(0.09, 4.0, 0.12), 0.02)
	for i in 5:
		b.box(Vector3(0, 6.9 + i * 0.75, -0.40), Vector3(1.7, 0.06, 0.10), 0.01)
	b.use("deck", Color(0.45, 0.42, 0.38))
	for q in [[-1.0, 0.0], [1.0, 0.0]]:
		for i in 9:
			b.box(Vector3(q[0], 13.8 + i * 0.38, -0.25), Vector3(1.45, 0.05, 0.30), 0.0, Basis(Vector3(1, 0, 0), 0.6))
	# the spire and its corners
	b.use("slate", Color(0.85, 0.88, 0.92))
	b.lathe(Vector3(0, 19.1, -3.2), [Vector2(4.35, 0), Vector2(2.6, 3.2), Vector2(0.0, 15.0)], 8, Basis(Vector3.UP, PI * 0.125))
	b.use("ashlar", st)
	for sx in [-1.0, 1.0]:
		for sz in [-0.1, -6.3]:
			b.box(Vector3(sx * 3.05, 19.9, sz), Vector3(0.7, 1.7, 0.7), 0.05)
			b.lathe(Vector3(sx * 3.05, 20.7, sz), [Vector2(0.48, 0), Vector2(0, 2.3)], 6)
	b.use("iron", IRON)
	b.tube([Vector3(0, 34.0, -3.2), Vector3(0, 35.8, -3.2)], 0.05, 0.04, 6)
	b.box(Vector3(0, 35.2, -3.2), Vector3(0.9, 0.09, 0.09), 0.02)
	# the clock on the tower
	b.use("porcelain", Color(0.86, 0.82, 0.70))
	# the nave behind, along +x
	b.use("ashlar", st.darkened(0.06))
	b.blocks_sun = true
	var holes: Array = []
	for i in 5:
		holes.append([1.6 + i * 3.2, 3.0 + i * 3.2, 2.2, 7.2])
	b.wall(Vector2(3.2, -0.6), Vector2(20.0, -0.6), 0, 9.0, holes, 0.4)
	b.wall(Vector2(20.0, -0.6), Vector2(20.0, -9.0), 0, 9.0)
	b.use("slate")
	b.quad(Vector3(3.2, 9.0, -0.3), Vector3(20.3, 9.0, -0.3), Vector3(20.3, 14.5, -5.0), Vector3(3.2, 14.5, -5.0))
	b.use("ashlar", st.darkened(0.06))
	b.poly([Vector3(20.0, 9.0, -0.6), Vector3(20.0, 9.0, -9.0), Vector3(20.0, 14.3, -5.0)])
	b.blocks_sun = false
	for i in 5:
		k.glass(Vector3(4.8 + i * 3.2, 2.2, -1.0), Vector3(6.2 + i * 3.2, 7.2, -1.0), 1.0, 0.0, 0.0)
		b.use("ashlar", st)
		b.box(Vector3(5.5 + i * 3.2, 4.7, -0.95), Vector3(0.08, 5.0, 0.10), 0.02)
		for s in [-1.0, 1.0]:                            # the arch heads of the windows
			b.poly([Vector3(5.5 + i * 3.2 + s * 0.71, 7.21, -0.62), Vector3(5.5 + i * 3.2 + s * 0.71, 5.6, -0.62), Vector3(5.5 + i * 3.2 + s * 0.55, 6.5, -0.62), Vector3(5.5 + i * 3.2, 7.21, -0.62)] if s > 0.0 else
				[Vector3(5.5 + i * 3.2, 7.21, -0.62), Vector3(5.5 + i * 3.2 - 0.55, 6.5, -0.62), Vector3(5.5 + i * 3.2 - 0.71, 5.6, -0.62), Vector3(5.5 + i * 3.2 - 0.71, 7.21, -0.62)])
	for i in 6:
		b.box(Vector3(3.9 + i * 3.2, 3.2, -0.15), Vector3(0.7, 6.4, 0.9), 0.05)
		b.box(Vector3(3.9 + i * 3.2, 6.7, -0.35), Vector3(0.6, 1.2, 0.5), 0.05)
	b.use("flagstone")
	for i in 3:
		b.box(Vector3(0, 0.075 + i * 0.15, 0.9 - i * 0.32), Vector3(4.6 - i * 0.7, 0.15, 1.4), 0.02)
	k.wall_lamp(Vector3(-1.9, 3.0, 0.1), 0.9, 6.0)
	k.wall_lamp(Vector3(1.9, 3.0, 0.1), 0.9, 6.0)
	b.solid(Vector3(0, 9, -3.2), Vector3(7.4, 18, 6.8))
	b.solid(Vector3(11.6, 5, -4.8), Vector3(17, 10, 9))
	_home()

# ---------------------------------------------------------------- the street and the square

## Which half of the place can be seen from here: her street ("st") or the market behind the bend ("mk").
func in_view(group: String, c: Vector3) -> bool:
	return Market.in_view(group, c)

func _street() -> void:
	b.group = "st"
	var mq := Market.new(self)                              # (its bay windows, balconies and washing are for this street too)
	_ground("dirt", -60.0, 180.0, -70.0, 70.0, -0.09, Color(0.62, 0.62, 0.60), 60.0)   # yards behind the houses
	_ground("cobble", -2.0, 88.0, -KERB, KERB)
	_pavement(-2.0, 30.4, NORTH, 1.0)
	_pavement(33.4, 73.0, NORTH, 1.0)
	_pavement(76.4, 88.0, NORTH, 1.0)
	_pavement(-2.0, 88.0, SOUTH, -1.0)
	b.use("cobble")
	for x in [[30.4, 33.4], [73.0, 76.4]]:
		_ground("cobble", x[0], x[1], NORTH, -KERB, 0.0)
	# north side
	_north(-2.0)
	k.house({"w": 6.0, "floors": 3, "layer": "brick_brown", "cols": 2, "door": -1, "roof": "parapet", "pipe": false})
	_north(4.0)                                           # her house: dark red brick, three steps, a roofed porch
	k.house({"who": "st_her", "w": 8.4, "floors": 3, "layer": "brick_red", "tint": Color(0.80, 0.72, 0.72), "cols": 3, "door": 1, "hood": "pediment", "door_paint": Color("2a1512"), "rise": 0.48, "lit": 0.25})
	_home()                                               # (railings close under the windows, the lamp beside her door)
	_fence_line(4.4, 6.7, NORTH + 0.55)
	_fence_line(9.8, 12.2, NORTH + 0.55)
	k.wall_lamp(Vector3(6.95, 2.60, NORTH + 0.05), 0.9, 6.0)
	_north(12.4)
	k.house({"who": "st_n2", "w": 9.0, "floors": 3, "layer": "ashlar", "tint": Color(0.92, 0.94, 0.95), "cols": 3, "door": 2, "hood": "hood", "door_paint": Color("20343a"), "roof": "mansard", "rise": 0.32})
	mq._oriel(4.5, 4.35, 2.5, Color("d8ccb0"))
	_home()
	_fence_line(12.8, 18.4, NORTH + 0.55)
	_north(21.4)                                          # the bakery, on the corner of the side lane
	k.house({"who": "sh_bakery", "w": 9.0, "floors": 3, "layer": "brick_brown", "tint": Color(1.05, 0.98, 0.92), "cols": 3, "hood": "brick", "roof": "mansard",
		"shop": {"name": "BAKERY", "paint": Color("1f4034"), "awning": [Color("7c1f22"), Color("d8ccb0")], "door": 6.4, "goods": "bread"}})
	k.hanging_sign(0.5, 4.35, "@loaf", Color("1f4034"), Color("e0b45c"))
	_home()
	k.planter(Vector3(22.0, WALK, -5.2), true)              # (one of the tin soldiers has taken up gardening in it)
	b.prop("FarmCrate_Apple", Vector3(29.75, WALK, -5.25), 0.1)
	b.solid(Vector3(29.75, 0.4, -5.25), Vector3(0.7, 0.7, 0.6))
	b.prop("Barrel_Apples", Vector3(23.3, WALK, -5.2), 0.3, 0.85)
	b.solid(Vector3(23.3, 0.5, -5.2), Vector3(0.6, 0.9, 0.6))
	_lane()
	_north(33.4)
	k.house({"who": "st_n4", "w": 9.2, "floors": 3, "layer": "brick_red", "cols": 3, "door": 0, "hood": "hood", "door_paint": Color("20343a"), "roof": "parapet", "rise": 0.32, "shut": Color("223a34")})
	_north(42.6)                                          # the apothecary: her door is shut, and there is always a light (phase 2)
	k.house({"who": "sh_apothecary", "w": 8.4, "floors": 3, "layer": "plaster", "tint": Color(0.80, 0.78, 0.70), "cols": 3, "hood": "flat", "roof": "gable",
		"shop": {"name": "APOTHECARY", "paint": TEAL, "door": 4.2, "goods": "bottles"}})
	k.hanging_sign(0.6, 4.5, "Rx", TEAL, Color("c9a35a"))
	_pub(51.0)
	_north(63.4)                                          # a tailor
	k.house({"who": "sh_tailor", "w": 9.6, "floors": 3, "layer": "ashlar", "tint": Color(0.86, 0.84, 0.80), "cols": 4, "hood": "pediment", "roof": "mansard",
		"shop": {"name": "TAILOR", "paint": Color("23424a"), "awning": [Color("23525a"), Color("d8ccb0")], "door": 2.2, "goods": "cloth", "open": false}})
	k.hanging_sign(9.0, 4.35, "@scissors", Color("23424a"), Color("d8b060"))
	mq._balcony(0.7, 8.9, 3.86)
	_alley()
	_north(76.4)
	k.house({"who": "st_n7", "w": 9.6, "floors": 4, "layer": "brick_brown", "cols": 3, "door": 1, "hood": "hood", "door_paint": WINE, "roof": "mansard", "rise": 0.32})
	mq._oriel(4.8, 4.35, 2.6, Color("c9c4b4"))
	# south side, seen from the road: houses, shops, a garden with railings and big trees
	_south(4.0)                                           # the corner by the arch
	k.house({"w": 6.0, "floors": 3, "layer": "ashlar", "tint": Color(0.84, 0.82, 0.78), "cols": 2, "door": -1, "roof": "parapet", "pipe": false})
	var sx := 4.0
	for h in [{"who": "st_s1", "w": 10.0, "layer": "brick_brown", "cols": 3, "door": 1, "hood": "hood", "roof": "mansard", "rise": 0.32, "door_paint": GREEN},
			{"who": "sh_books", "w": 9.0, "layer": "brick_red", "cols": 3, "hood": "flat", "roof": "parapet", "shop": {"name": "BOOKS", "paint": Color("3a2a1c"), "awning": [Color("3a4a2c"), Color("d8ccb0")], "door": 4.5, "goods": "books"}},
			{"who": "st_s3", "w": 9.6, "layer": "ashlar", "tint": Color(0.9, 0.9, 0.88), "cols": 4, "door": 3, "hood": "pediment", "roof": "mansard", "rise": 0.32, "door_paint": BLACK}]:
		sx += h.w
		_south(sx)
		h["floors"] = 3
		k.house(h)
		if h.get("shop", {}).get("name", "") == "BOOKS":
			mq._oriel(4.5, 4.35, 2.6, Color("d8ccb0"))
	_garden(32.6, 50.0)
	sx = 50.0
	for h in [{"who": "st_s4", "w": 9.0, "layer": "brick_red", "cols": 3, "door": 0, "hood": "brick", "roof": "gable", "rise": 0.32, "door_paint": Color("20343a"), "shut": Color("3a2420")},
			{"who": "sh_clocks", "w": 10.0, "layer": "brick_brown", "cols": 4, "hood": "hood", "roof": "mansard", "shop": {"name": "CLOCKS", "paint": Color("2a1c14"), "door": 5.0, "goods": "bottles", "open": false}},
			{"who": "st_s6", "w": 9.0, "layer": "ashlar", "cols": 3, "door": 1, "hood": "flat", "roof": "parapet", "rise": 0.32, "door_paint": WINE},
			{"who": "st_s7", "w": 8.0, "layer": "brick_red", "tint": Color(0.86, 0.8, 0.78), "cols": 3, "door": 2, "hood": "pediment", "roof": "mansard", "rise": 0.32}]:
		sx += h.w
		_south(sx)
		h["floors"] = 3
		k.house(h)
		if h.get("shop", {}).get("name", "") == "CLOCKS":
			mq._balcony(0.8, 9.2, 3.86)
	_home()
	mq.washing(Vector3(30.4, 6.3, -9.2), Vector3(33.4, 6.4, -9.0))      # over the lane and the alley
	mq.washing(Vector3(30.4, 8.6, -11.4), Vector3(33.4, 8.3, -11.6))
	mq.washing(Vector3(73.0, 6.8, -10.6), Vector3(76.4, 7.0, -10.4))
	# at the west end an arch between two houses: through it to the market (turned2_market.gd)
	_square()
	# the street's furniture
	for x in [2.8, 19.8, 36.4, 49.6, 66.0, 84.0]:
		k.gas_lamp(Vector3(x, WALK, -KERB - 0.35))
	for x in [11.0, 27.6, 43.0, 58.0, 75.0]:
		k.gas_lamp(Vector3(x, WALK, KERB + 0.35))
	for x in [6.0, 17.5, 26.5, 38.8, 56.0, 70.0]:
		_drain(x, -KERB + 0.25)
		_drain(x + 5.0, KERB - 0.25)
	k.tree(Vector3(1.0, WALK, 4.7), 7.4, 0.8)
	k.tree(Vector3(63.0, WALK, 4.7), 6.8, 0.7)
	k.bench(Vector3(16.4, WALK, 5.2), PI)
	k.bench(Vector3(55.0, WALK, 5.2), PI)
	_stall(29.0, 4.9, PI, Color("b8862f"), Color("dccfb0"), ["FarmCrate_Apple", "FarmCrate_Carrot", "FarmCrate_Apple"])
	b.prop("Barrel_Apples", Vector3(27.5, WALK, 5.1), 0.2, 0.9)
	b.prop("Crate_Wooden", Vector3(30.6, WALK, 5.2), 0.3, 0.8)
	b.solid(Vector3(30.6, 0.4, 5.2), Vector3(0.75, 0.9, 0.75))
	_cart(45.5, 2.5, PI)
	b.prop("Barrel", Vector3(50.5, WALK, -5.2), 0.1)
	b.prop("Barrel", Vector3(62.8, WALK, -5.2), 0.7)
	b.prop("Crate_Wooden", Vector3(62.1, WALK, -5.25), 0.2, 0.8)
	b.solid(Vector3(62.5, 0.6, -5.25), Vector3(1.4, 1.2, 0.7))
	for i in 5:
		if i != 2:
			k.bollard(Vector3(87.2, 0.0, -3.0 + i * 1.5))
	_litter(-1.0, 88.0, -3.3, 3.3, 46)
	_litter(-1.0, 88.0, 3.0, 3.4, 40)
	_park(32.6, 50.0)
	_churchyard()
	k.lamp(Vector3(46.8, 1.95, NORTH + 0.75), 0.55, 4.5, Color("ffc58a"), "oil")      # what falls out of the apothecary's window
	# the story
	a.spawn("from_house", 8.2, -3.9, 0.35)
	a.spawn("from_bar", 57.2, -4.2, 0.5)
	a.spawn("from_bakery", 27.8, -4.5, 0.3)
	a.use("house_door", 8.2, -4.35, "enter", 1.15, 1.6, Vector3(8.2, 2.0, NORTH + 0.05))
	a.use("bakery_door", 27.8, -5.1, "enter", 1.0, 1.4, Vector3(27.8, 1.6, NORTH - 0.3))
	a.use("bar_door", 57.2, -5.0, "enter", 1.05, 1.4, Vector3(57.2, 1.7, NORTH - 0.2))
	a.use("alley_door", 74.7, -19.0, "look", 1.1, 1.4, Vector3(74.7, 1.5, -20.0))
	a.trigger("lane", 30.6, -16.0, 33.2, -7.0)
	a.trigger("alley", 73.0, -21.0, 76.4, -8.5)
	a.spot("watcher", 69.2, -4.55, -PI * 0.55, WALK)
	a.spot("vendor", 29.0, 5.45, PI, WALK)
	a.spot("coachman", 97.2, -8.6, 0.4)
	a.spot("lamplighter", 49.0, -4.3, 0.6, WALK)
	a.spot("follower_exit", 62.6, -4.4, 0.0, WALK)
	a.spot("follower_far", 74.6, -4.6, -PI * 0.5, WALK)
	a.spot("lane_mouth", 31.9, -5.0, PI)
	a.spot("lane_hide", 32.4, -8.6, 0.2)
	a.paths["parasol"] = PackedVector3Array([Vector3(14.0, WALK, 4.5), Vector3(26.0, WALK, 4.3), Vector3(47.0, WALK, 4.5), Vector3(61.0, WALK, 4.3)])
	a.paths["newspaper"] = PackedVector3Array([Vector3(35.0, WALK, -4.4), Vector3(48.0, WALK, -4.4)])
	a.paths["gent"] = PackedVector3Array([Vector3(64.0, WALK, 4.4), Vector3(84.0, WALK, 4.5), Vector3(96.0, 0, 9.0), Vector3(84.0, WALK, 4.5)])
	a.paths["maid"] = PackedVector3Array([Vector3(3.0, WALK, 4.3), Vector3(24.0, WALK, 4.5)])
	a.paths["widow"] = PackedVector3Array([Vector3(104.0, 0, -13.0), Vector3(108.0, 0, -3.0), Vector3(118.0, 0, 4.0), Vector3(108.0, 0, -3.0)])
	a.paths["dog"] = PackedVector3Array([Vector3(92.0, 0, 8.0), Vector3(101.0, 0, 11.0), Vector3(112.0, 0, 9.0), Vector3(101.0, 0, 7.0)])
	a.spawn("from_harbor", 46.5, 1.2, -PI * 0.5)            # late, from the other end of the city
	a.spawn("in_park", RAIL, 7.0, 0.0)
	a.spawn("out_park", RAIL, 4.7, PI)
	a.spawn("from_greenhouse", 41.3, 20.6, PI)
	a.use("park_gate", 41.3, 4.95, "look", 1.15, 1.2, Vector3(41.3, 1.25, 5.8))
	a.use("park_rail", RAIL, 4.95, "through", 1.05, 0.9, Vector3(RAIL, 0.95, 5.85))
	a.use("park_rail_in", RAIL, 6.85, "through", 1.0, 0.9, Vector3(RAIL, 0.95, 6.0))
	a.use("greenhouse_door", 41.4, 20.9, "enter", 1.2, 1.4, Vector3(41.7, 1.35, 21.95))
	a.trigger("bench", 35.0, 10.6, 38.4, 14.2)
	# phase 2: the apothecary's door, the church, the stones behind it, the square at midnight
	a.spawn("from_apothecary", 46.8, -4.25, 0.5)
	a.spawn("from_church", 104.0, -17.6, 0.35)
	a.spawn("lesson", 91.2, -1.4, PI * 0.5)
	a.spawn("lesson_again", 78.5, 0.6, PI * 0.5)
	a.use("apothecary_door", 46.8, -4.95, "enter", 1.05, 1.4, Vector3(46.8, 1.6, NORTH - 0.35))
	a.use("church_door", 104.0, -18.75, "enter", 1.35, 1.7, Vector3(104.0, 1.9, -20.7))
	a.spawn("from_new_square", 121.9, 18.6, PI)
	a.use("gatehouse_gate", 121.9, 19.6, "look", 1.6, 1.5, Vector3(121.9, 1.5, 20.6))
	a.spawn("from_quay", 123.4, -9.3, -PI * 0.5)
	a.use("quay_gate", 124.2, -9.3, "look", 1.6, 1.5, Vector3(125.35, 1.5, -9.3))
	a.spot("quay_mid", 135.0, -2.8, 0.0)
	a.use("tower_gate", 98.5, -21.9, "look", 1.5, 1.5, Vector3(98.5, 1.5, -23.2))
	a.use("old_stone", 122.75, -16.6, "look", 1.15, 1.2, Vector3(123.4, 1.25, -16.6))
	a.trigger("yard", 109.4, -19.8, 124.4, -12.9)
	a.spot("yard_witness", 121.7, -15.5, PI * 0.62)
	a.spot("lit_window", 36.0, -1.2, PI * 0.5)
	a.spot("parasol_night", 18.2, -4.55, PI * 0.45, WALK)
	a.spot("sleeper", 99.06, 0.0, PI * 0.5)                 # on the bench, his back to the street she comes from
	a.spot("feed", 98.35, 0.12, PI * 0.5)
	a.spot("teacher", 92.3, -2.5, PI * 0.42)
	a.spot("teacher_near", 97.0, -0.62, PI * 0.42)
	a.spot("in_the_sun", 98.0, 3.2, 0.0)
	a.spot("at_stone", 122.62, -16.6, PI * 0.5)
	a.paths["lamps"] = PackedVector3Array([Vector3(101.6, 0, 5.7), Vector3(111.6, 0, 5.4), Vector3(111.8, 0, -5.4), Vector3(101.6, 0, -5.7)])
	a.paths["parasol_noon"] = PackedVector3Array([Vector3(24.0, WALK, 4.4), Vector3(36.0, WALK, 4.3), Vector3(60.0, WALK, 4.4), Vector3(36.0, WALK, 4.3)])
	for q in [[0.15, -18.90], [0.30, -19.22], [0.45, -19.54]]:
		a.floor_at(101.7, -20.4, 106.3, q[1], q[0])
	a.lawns.append(Rect2(108.6, -20.0, 15.9, 7.4))
	a.trigger("drops", 39.4, 14.0, 43.0, 18.2)
	a.floor_at(32.6, SOUTH + 0.12, 50.0, 40.0, WALK)
	a.lawns.append(Rect2(32.6, 6.0, 17.4, 34.0))
	b.group = ""
	mq.build()
	_furnish(mq)
	a.bounds = AABB(Vector3(-51.5, -1, -21), Vector3(195.5, 12, 62.8))
	a.look = {"fog": 0.0085, "mist": 0.020, "cover": 0.50, "wet": 0.75, "rain": 0.0, "leaves": 1.0, "wind": 1.0, "fog_low": 0.0, "sun": 1.0, "exposure": 1.0, "night_exposure": 1.45,
		"bank": Vector4(56.9, 11.5, 0.5, 0.0)}

## The Crooked Lantern: dark green front, bay window, a lantern hanging askew.
func _pub(x: float) -> void:
	_north(x)
	k.house({"who": "sh_bar", "w": 12.4, "floors": 3, "layer": "brick_brown", "tint": Color(0.86, 0.78, 0.74), "cols": 4, "hood": "hood", "roof": "gable", "lit": 0.7,
		"shop": {"name": "THE CROOKED LANTERN", "paint": Color("17332a"), "awning": [Color("1f4a38"), Color("d8ccb0")], "door": 6.2, "goods": "bottles", "gold": Color("e0b45c")}})
	b.use("iron", IRON)
	k.hanging_sign(1.0, 4.35, "@lantern", Color("17332a"), Color("e0b45c"))
	b.tube([Vector3(11.4, 4.5, 0), Vector3(11.4, 4.5, 1.15)], 0.024, 0.02, 6)
	b.tube([Vector3(11.4, 4.5, 1.05), Vector3(11.44, 4.22, 1.09)], 0.008, 0.008, 4)
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3(0, 0, 1), 0.24), Vector3(11.40, 3.66, 1.08))
	k.lantern(Vector3.ZERO, 0.17, 0.25, 0.46)
	b.xf = keep
	k.lamp(Vector3(11.3, 3.75, 1.25), 1.5, 8.5, Color("ff9a48"))
	for s in [4.4, 8.0]:
		k.wall_lamp(Vector3(s, 2.6, 0.16), 0.8, 5.5)
	_home()

func _lane() -> void:                                     # the side lane by the bakery: three metres wide, blind
	b.use("cobble")
	_ground("cobble", 30.4, 33.4, -17.5, NORTH, 0.0, Color(0.8, 0.8, 0.8))
	b.use("brick_red", Color(0.62, 0.56, 0.56))
	b.blocks_sun = true
	b.wall(Vector2(30.4, -17.5), Vector2(33.4, -17.5), 0, 8.0, [[0.55, 1.55, 0.0, 2.15], [1.95, 2.75, 1.5, 2.7], [0.6, 1.4, 4.4, 5.8], [1.75, 2.55, 4.4, 5.8]], 0.22)
	# (the houses on both sides end at z -14.8: between them and the end wall there was nothing, owner 2027-01-02)
	b.wall(Vector2(30.4, -17.5), Vector2(30.4, -14.5), 0, 8.0)
	b.wall(Vector2(33.4, -14.5), Vector2(33.4, -17.5), 0, 8.0)
	b.use("slate")
	b.quad(Vector3(29.9, 7.9, -17.2), Vector3(33.9, 7.9, -17.2), Vector3(33.9, 10.6, -21.0), Vector3(29.9, 10.6, -21.0))
	b.blocks_sun = false
	b.use("ashlar", Color(0.55, 0.55, 0.53))
	b.box(Vector3(31.9, 7.95, -17.36), Vector3(3.4, 0.20, 0.40), 0.03)
	for q in [[32.75, 1.44, 1.0], [31.4, 4.34, 1.0], [32.55, 4.34, 1.0]]:
		b.box(Vector3(q[0], q[1], -17.42), Vector3(q[2], 0.10, 0.24), 0.02)
	b.box(Vector3(31.45, 0.08, -17.25), Vector3(1.3, 0.16, 0.50), 0.03)
	k.at(31.45, 0.16, -17.5)
	k.door(0, 0, 1.0, 1.99, Color("2a2018"), -0.16, false)       # somebody's back door, bolted from inside
	_home()
	k.glass(Vector3(32.35, 1.5, -17.70), Vector3(33.15, 2.7, -17.70), 0.0, 0.8, 0.0)
	k.glass(Vector3(31.0, 4.4, -17.70), Vector3(31.8, 5.8, -17.70), 1.0, 0.6, 1.0)
	k.glass(Vector3(32.15, 4.4, -17.70), Vector3(32.95, 5.8, -17.70), 0.0, 0.6, 1.0)
	b.solid(Vector3(31.9, 3, -17.7), Vector3(3.4, 6, 0.4))
	b.solid(Vector3(30.2, 3, -16.0), Vector3(0.4, 6, 3.2))
	b.solid(Vector3(33.6, 3, -16.0), Vector3(0.4, 6, 3.2))
	b.prop("Crate_Wooden", Vector3(30.95, 0, -13.5), 0.1)
	b.prop("Crate_Wooden", Vector3(30.9, 0.86, -13.5), 0.4, 0.85)
	b.prop("Barrel", Vector3(30.9, 0, -14.6), 0.4)
	b.prop("Bucket_Wooden_1", Vector3(33.0, 0, -11.0), 0.4)
	b.solid(Vector3(30.9, 0.8, -14.0), Vector3(0.9, 1.6, 2.0))
	b.use("iron", IRON)
	b.tube([Vector3(33.30, 0, -12.0), Vector3(33.30, 8.0, -12.0)], 0.05, 0.05, 7)
	k.wall_lamp(Vector3(32.25, 3.0, -17.48), 0.55, 5.5)
	k.ivy(32.1, 33.3, 2.8, 7.4, -17.44, 0.7)
	b.use("cloth", Color(0.70, 0.68, 0.60))                # washing between the walls
	b.tube([Vector3(30.4, 5.2, -10.5), Vector3(31.9, 5.02, -10.5), Vector3(33.4, 5.2, -10.5)], 0.007, 0.007, 4)
	for i in 4:
		var x := 30.8 + i * 0.58
		b.use("cloth", [Color(0.72, 0.70, 0.62), Color(0.42, 0.47, 0.50), Color(0.70, 0.66, 0.56), Color(0.45, 0.28, 0.24)][i])
		b.quad(Vector3(x, 4.35, -10.48), Vector3(x + 0.46, 4.38, -10.46), Vector3(x + 0.46, 5.06, -10.5), Vector3(x, 5.08, -10.5))
		b.quad(Vector3(x + 0.46, 4.38, -10.47), Vector3(x, 4.35, -10.49), Vector3(x, 5.08, -10.51), Vector3(x + 0.46, 5.06, -10.51))

func _alley() -> void:                                    # where something wakes
	_ground("cobble", 73.0, 76.4, -20.5, NORTH, 0.0, Color(0.72, 0.74, 0.74))
	b.use("brick_brown", Color(0.62, 0.58, 0.56))
	b.blocks_sun = true
	b.wall(Vector2(73.0, -20.5), Vector2(76.4, -20.5), 0, 9.0, [[1.15, 2.25, 0.0, 2.3]], 0.25)
	b.wall(Vector2(73.0, -20.5), Vector2(73.0, -14.6), 0, 9.0)
	b.wall(Vector2(76.4, -14.6), Vector2(76.4, -20.5), 0, 9.0)
	b.blocks_sun = false
	k.at(74.7, 0, -20.5)
	k.door(0, 0, 1.10, 2.3, Color("1d1512"), -0.2, false)
	_home()
	b.solid(Vector3(74.7, 3, -20.7), Vector3(3.6, 6, 0.4))
	b.solid(Vector3(72.8, 3, -17.5), Vector3(0.4, 6, 6.2))
	b.solid(Vector3(76.6, 3, -17.5), Vector3(0.4, 6, 6.2))
	# an arch across the mouth, a stair of iron, bins and old barrels
	b.use("brick_brown", Color(0.72, 0.66, 0.62))
	for i in 11:
		var t := PI * i / 10.0
		b.box(Vector3(74.7 + cos(t) * 1.62, 3.0 + sin(t) * 0.95, -8.0), Vector3(0.42, 0.40, 0.5), 0.0, Basis(Vector3(0, 0, 1), t))
	b.wall(Vector2(73.0, -7.75), Vector2(76.4, -7.75), 4.0, 5.2)
	b.wall(Vector2(76.4, -8.25), Vector2(73.0, -8.25), 4.0, 5.2)
	b.prop("Barrel", Vector3(73.5, 0, -10.2), 0.3)
	b.prop("Barrel", Vector3(73.45, 0, -11.0), 1.3, 0.95)
	b.prop("Crate_Wooden", Vector3(75.9, 0, -13.0), 0.2, 0.9)
	b.prop("Crate_Wooden", Vector3(75.85, 0.77, -13.0), 0.5, 0.75)
	b.prop("Bag", Vector3(75.95, 0, -14.1), 0.8)
	b.solid(Vector3(73.45, 0.45, -10.6), Vector3(0.8, 0.9, 1.6))
	b.solid(Vector3(75.95, 0.7, -13.4), Vector3(0.9, 1.4, 1.9))
	b.use("iron", IRON)
	for i in 12:
		b.box(Vector3(73.42, 2.4 + i * 0.22, -13.6 - i * 0.24), Vector3(0.75, 0.03, 0.22), 0.0)
	b.tube([Vector3(73.80, 3.3, -13.5), Vector3(73.80, 5.9, -16.4)], 0.02, 0.02, 6)
	b.tube([Vector3(76.30, 0, -9.6), Vector3(76.30, 9, -9.6)], 0.05, 0.05, 7)
	k.wall_lamp(Vector3(74.7, 2.95, -20.45), 0.75, 6.5)
	k.ivy(73.1, 74.0, 2.0, 7.0, -20.44, 0.9)
	_litter(73.2, 76.2, -20.0, -7.0, 9)
	b.prop("Rope_1", Vector3(75.4, 0.02, -16.2), 0.3)

func _garden(x0: float, x1: float) -> void:               # the little park behind its railings
	_ground("grass", x0, x1, SOUTH + 0.1, 40.0, WALK, Color(0.80, 0.80, 0.76))
	_fence_line(x0 + 0.1, RAIL - 0.26, SOUTH + 0.1, WALK, PARK_H)      # (owner 2027-01-02: 'make the railing outside the green house bigger/taller')
	_fence_line(RAIL + 0.26, (x0 + x1) * 0.5 - 1.2, SOUTH + 0.1, WALK, PARK_H)
	_fence_line((x0 + x1) * 0.5 + 1.2, x1 - 0.1, SOUTH + 0.1, WALK, PARK_H)
	b.use("ashlar", Color(0.70, 0.70, 0.68))
	for x in [x0 + 0.1, (x0 + x1) * 0.5 - 1.2, (x0 + x1) * 0.5 + 1.2, x1 - 0.1]:
		b.box(Vector3(x, 0.22, SOUTH + 0.1), Vector3(0.62, 0.30, 0.62), 0.04)
		b.box(Vector3(x, 1.38, SOUTH + 0.1), Vector3(0.48, 2.5, 0.48), 0.03)
		b.box(Vector3(x, 2.68, SOUTH + 0.1), Vector3(0.64, 0.14, 0.64), 0.03)
		b.lathe(Vector3(x, 2.75, SOUTH + 0.1), [Vector2(0.10, 0), Vector2(0.20, 0.12), Vector2(0.20, 0.22), Vector2(0.09, 0.36), Vector2(0, 0.40)], 10)
	k.tree(Vector3(x0 + 3.2, WALK, 8.6), 9.5, 1.0)
	k.tree(Vector3(x0 + 9.0, WALK, 10.4), 11.0, 1.0)
	k.tree(Vector3(x1 - 2.6, WALK, 8.2), 9.0, 0.9)
	for i in 26:
		k.grass(Vector3(k.rng.randf_range(x0 + 0.4, x1 - 0.4), WALK, k.rng.randf_range(6.3, 12.0)), k.rng.randf_range(0.35, 0.7), 3 if i % 4 else 4)
	for i in 8:
		k.leaf_ball(Vector3(x0 + 1.0 + i * 2.2, WALK + 0.45, 6.9), 0.55, 12, 1, Color(0.72, 0.85, 0.70), 0.34)
	for i in 16:
		k.fallen(Vector3(k.rng.randf_range(x0, x1), WALK, k.rng.randf_range(6.2, 11.0)), 0.9)
	b.solid(Vector3((x0 + x1) * 0.5, 1.5, 40.0), Vector3(x1 - x0, 3, 0.4))
	_far_row(x0 - 3.0, x1 + 3.0, 41.5, PI, 11.0, 0.5)

const PARK_H := 2.25                                     # the railings of the park: higher than a man
const RAIL := 34.6                                       # where a rail of the park fence is bent aside

## A gravel path along some points.
func _path(pts: Array, w: float, y: float) -> void:
	var line: Array = []
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(0, i - 1)]
		var p3: Vector2 = pts[mini(pts.size() - 1, i + 2)]
		for j in 4:
			line.append((pts[i] as Vector2).cubic_interpolate(pts[i + 1], p0, p3, j / 4.0))
	line.append(pts.back())
	b.use("gravel", Color(0.62, 0.58, 0.52))
	for i in line.size() - 1:
		var d0: Vector2 = ((line[i + 1] as Vector2) - line[maxi(0, i - 1)]).normalized().orthogonal() * w * 0.5
		var d1: Vector2 = ((line[mini(line.size() - 1, i + 2)] as Vector2) - line[i]).normalized().orthogonal() * w * 0.5
		var c := [line[i] + d0, line[i] - d0, line[i + 1] - d1, line[i + 1] + d1]
		b.quad(Vector3(c[0].x, y, c[0].y), Vector3(c[1].x, y, c[1].y), Vector3(c[2].x, y, c[2].y), Vector3(c[3].x, y, c[3].y))

## Behind the railings: a path in from the gate, another from the bent rail, a bench, and at the end the old greenhouse
## that nobody has heated for years (turned2_glasshouse.gd). Its blood trail starts at the fence.
func _park(x0: float, x1: float) -> void:
	_home()
	const Y := WALK
	k.gas_lamp(Vector3(33.3, Y, KERB + 0.35))                # by the bent rail
	var fence := SOUTH + 0.1
	var mid := (x0 + x1) * 0.5
	var iron := Color(0.36, 0.38, 0.40)
	# the gate between its two stone posts: chained, until the gardener comes to work (part 3 over)
	b.use("ashlar", Color(0.55, 0.55, 0.53))
	b.box(Vector3(mid, Y + 0.02, fence), Vector3(2.4, 0.08, 0.40), 0.012)
	_park_gate(Vector3(mid, Y, fence), iron)
	# the bent rail
	b.use("ashlar", Color(0.55, 0.55, 0.53))
	b.box(Vector3(RAIL, Y + 0.10, fence), Vector3(0.54, 0.20, 0.24), 0.02)
	b.use("iron", iron)
	for y in [0.32, PARK_H - 0.12]:
		b.box(Vector3(RAIL, Y + y, fence), Vector3(0.54, 0.038, 0.038), 0.0)
	for q in [[-0.25, -0.13], [0.25, 0.17]]:                          # two of them pushed apart
		b.tube([Vector3(RAIL + q[0] * 0.55, Y + 0.20, fence), Vector3(RAIL + q[0] * 0.95, Y + 0.48, fence + q[1]), Vector3(RAIL + q[0] * 1.02, Y + 0.78, fence + q[1] * 1.1), Vector3(RAIL + q[0] * 0.86, Y + 1.16, fence + q[1] * 0.45), Vector3(RAIL + q[0] * 0.66, Y + 1.50, fence), Vector3(RAIL + q[0] * 0.60, Y + PARK_H, fence)], 0.0125, 0.0115, 6)
	b.use("porcelain", Color(0.17, 0.008, 0.009))                    # where a hand has held on: four fingers, and what ran down
	var on_rail := func(y: float) -> Vector3:
		return Vector3(RAIL + lerpf(0.2375, 0.255, (y - 0.48) / 0.30), Y + y, fence + lerpf(0.170, 0.187, (y - 0.48) / 0.30))
	for q in [[0.742, 0.026, 0.0], [0.712, 0.021, 0.9], [0.683, 0.023, 0.3], [0.656, 0.015, 1.4]]:
		b.tube([on_rail.call(q[0]), on_rail.call(q[0] + q[1] * 0.5) + Vector3(0.0012 * sin(q[2]), 0, -0.0012), on_rail.call(q[0] + q[1])], 0.0128, 0.0126, 8)
	for q in [[0.655, 0.505, -0.0085, -0.0075], [0.690, 0.590, 0.0020, -0.0110], [0.660, 0.560, -0.0110, -0.0010]]:
		var o := Vector3(q[2], 0, q[3])
		b.tube([on_rail.call(q[0]) + o, on_rail.call((q[0] + q[1]) * 0.5) + o * 1.05, on_rail.call(q[1]) + o], 0.0022, 0.0034, 5)
	b.solid(Vector3(RAIL, 0.9, fence), Vector3(0.6, 1.8, 0.2), 0.0, true)
	# walls on both sides, and at the back
	for q in [[Vector2(x0 + 0.12, 40.0), Vector2(x0 + 0.12, 6.0)], [Vector2(x1 - 0.12, 6.0), Vector2(x1 - 0.12, 40.0)], [Vector2(x1, 39.8), Vector2(x0, 39.8)]]:
		b.use("brick_brown", Color(0.72, 0.68, 0.64))
		b.wall(q[0], q[1], Y, Y + 2.3)
		b.use("ashlar", Color(0.55, 0.55, 0.53))
		var a0 := Vector3(q[0].x, Y + 2.35, q[0].y)
		var a1 := Vector3(q[1].x, Y + 2.35, q[1].y)
		b.box((a0 + a1) * 0.5, Vector3(absf(a1.x - a0.x) + 0.34, 0.12, absf(a1.z - a0.z) + 0.34), 0.02)
		b.solid((a0 + a1) * 0.5 - Vector3(0, 1.2, 0), Vector3(absf(a1.x - a0.x) + 0.3, 2.6, absf(a1.z - a0.z) + 0.3))
	# the two paths
	_path([Vector2(mid, 6.1), Vector2(43.3, 8.8), Vector2(43.9, 11.8), Vector2(42.7, 15.2), Vector2(41.5, 18.2), Vector2(mid, 21.9)], 1.9, Y + 0.012)
	var way := [Vector2(RAIL, 6.1), Vector2(33.95, 9.2), Vector2(35.2, 11.9), Vector2(38.0, 13.1), Vector2(40.6, 14.9), Vector2(41.7, 17.4)]
	_path(way, 1.15, Y + 0.016)
	# the bench, and the hand that held on to it
	k.bench(Vector3(36.7, Y, 14.35), PI - 0.12)
	k.gas_lamp(Vector3(38.9, Y, 14.75), 1.15)
	var seat := Vector3(36.36, Y + 0.4805, 14.17)
	k.splash(b, seat, 0.040, 2)
	for i in 4:
		b.use("porcelain", Color(0.125, 0.007, 0.008))
		b.box(seat + Vector3(-0.036 + i * 0.024, 0.001, 0.062 + 0.010 * sin(i * 1.2)), Vector3(0.013, 0.0014, 0.060), 0.0, Basis(Vector3.UP, 0.12 * (i - 1.5)))
	b.tube([seat + Vector3(-0.02, 0.0, -0.05), seat + Vector3(-0.03, -0.045, -0.062)], 0.012, 0.006, 5)
	# drops: a step apart, then closer
	var on := way + [Vector2(41.45, 19.4), Vector2(41.6, 21.4)]
	var gone := 0.0
	var next := 0.4
	var n := 0
	for i in on.size() - 1:
		var ln: float = (on[i] as Vector2).distance_to(on[i + 1])
		while next <= gone + ln:
			var p: Vector2 = (on[i] as Vector2).cubic_interpolate(on[i + 1], on[maxi(0, i - 1)], on[mini(on.size() - 1, i + 2)], (next - gone) / ln)
			k.splash(b, Vector3(p.x + 0.10 * sin(n * 2.1), Y + 0.021, p.y + 0.08 * cos(n * 1.7)), 0.030 + 0.012 * (n % 3) + 0.0012 * n, 2 + n % 3)
			n += 1
			next += lerpf(0.78, 0.36, smoothstep(6.0, 17.0, next))
		gone += ln
	# the greenhouse
	b.xf = Transform3D(Basis.IDENTITY, Vector3(mid - Glass.W * 0.5, Y, 22.0))
	Glass.frame(b, k, 1.25, true)
	_home()
	b.use("flagstone", Color(0.60, 0.61, 0.58))
	b.box(Vector3(mid, Y + 0.02, 21.55), Vector3(1.9, 0.07, 0.75), 0.02)
	b.use("dirt", Color(0.10, 0.10, 0.10))
	b.quad(Vector3(mid - 3.4, Y + 0.02, 35.9), Vector3(mid + 3.4, Y + 0.02, 35.9), Vector3(mid + 3.4, Y + 0.02, 22.1), Vector3(mid - 3.4, Y + 0.02, 22.1))
	b.solid(Vector3(mid, 1.3, 22.4), Vector3(1.6, 2.6, 0.5))
	for q in [[-2.4, 26.0], [2.2, 28.5], [-2.2, 31.0], [2.3, 24.8]]:       # dead things against the glass
		k.leaf_ball(Vector3(mid + q[0], Y + 1.2, q[1]), 0.8, 12, 2, Color(0.55, 0.48, 0.40), 0.5)
	for q in [[34.7, 19.2, 9.5], [48.0, 17.0, 10.5], [35.2, 29.0, 11.0], [47.9, 28.4, 9.5], [36.4, 37.8, 10.0], [46.6, 37.9, 11.0]]:
		k.tree(Vector3(q[0], Y, q[1]), q[2], 0.8)
	for i in 54:
		var g := Vector2(k.rng.randf_range(x0 + 0.5, x1 - 0.5), k.rng.randf_range(12.0, 38.5))
		if absf(g.x - mid) < 4.0 and g.y > 20.5 or g.distance_to(Geometry2D.get_closest_point_to_segment(g, Vector2(35.2, 11.9), Vector2(41.7, 17.4))) < 1.0:
			continue
		k.grass(Vector3(g.x, Y, g.y), k.rng.randf_range(0.35, 0.8), 3 if i % 4 else 4)
	for i in 10:
		var hx: float = mid + (4.35 if i % 2 else -4.35)
		k.leaf_ball(Vector3(hx, Y + 0.5, 23.0 + int(i / 2.0) * 2.7), 0.6, 12, 1, Color(0.66, 0.78, 0.64), 0.36)
	for i in 30:
		k.fallen(Vector3(k.rng.randf_range(x0 + 0.5, x1 - 0.5), Y + 0.014, k.rng.randf_range(7.0, 21.0)), 0.9)

## A front with an arch in the middle, 12 m wide: in its own space it stands on z = 0 and looks to +z, the arch is x 4..8.
## gate: "shut" (nobody passes), "open" (its two leaves folded back) or "" (none).
func _arch(xf: Transform3D, gate: String, trim: bool) -> void:
	var keep: Transform3D = b.xf
	b.xf = xf
	b.use("ashlar", Color(0.74, 0.74, 0.72))
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(12.0, 0), 0, 11.0, [[4.0, 8.0, 0.0, 4.4], [1.3, 2.4, 6.2, 8.2], [5.4, 6.6, 6.2, 8.2], [9.6, 10.7, 6.2, 8.2]], 0.8)
	b.blocks_sun = false
	for i in 13:
		var t := PI * i / 12.0
		b.box(Vector3(6.0 + cos(t) * 2.15, 3.1 + sin(t) * 1.45, 0.05), Vector3(0.42, 0.48, 0.30), 0.02, Basis(Vector3(0, 0, 1), t))
	for q in [1.85, 6.0, 10.15]:
		k.glass(Vector3(q - 0.55, 6.2, -0.4), Vector3(q + 0.55, 8.2, -0.4), 1.0)
		if trim:
			k.surround(q, 6.2, 1.1, 2.0, "hood")
	b.use("ashlar", Color(0.74, 0.74, 0.72))
	b.sweep(Vector3(0, 10.6, 0), Vector3(12.0, 10.6, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.1, 0.05), Vector2(0.3, 0.25), Vector2(0.3, 0.42), Vector2(0, 0.5)])
	b.use("iron", Color(0.34, 0.35, 0.37))
	match gate:
		"shut":
			for i in 24:
				b.tube([Vector3(4.1 + i * 0.165, 0, -0.5), Vector3(4.1 + i * 0.165, 4.3, -0.5)], 0.016, 0.016, 5)
			for y in [0.3, 1.8, 3.1]:
				b.box(Vector3(6.0, y, -0.5), Vector3(4.0, 0.05, 0.05))
			b.solid(Vector3(6.0, 3, -0.4), Vector3(12, 6, 0.9))
		"open":
			for s in [4.10, 7.90]:
				for i in 9:
					b.tube([Vector3(s, 0.05, -0.75 - i * 0.2), Vector3(s, 3.0 - 0.05 * i, -0.75 - i * 0.2)], 0.016, 0.016, 5)
				for y in [0.3, 1.5, 2.6]:
					b.box(Vector3(s, y, -1.55), Vector3(0.05, 0.05, 1.8))
	if gate != "shut":
		b.solid(Vector3(2.0, 3, -0.4), Vector3(4.0, 6, 0.9))
		b.solid(Vector3(10.0, 3, -0.4), Vector3(4.0, 6, 0.9))
	k.wall_lamp(Vector3(3.2, 2.7, 0.0), 0.9, 6.0)
	k.wall_lamp(Vector3(8.8, 2.7, 0.0), 0.9, 6.0)
	b.xf = keep

func _square() -> void:
	_ground("cobble", 88.0, 125.0, -21.0, 21.0)
	b.use("flagstone")
	for i in 24:                                           # a ring of slabs round the fountain
		var t := TAU * i / 24.0
		var u := TAU * (i + 1) / 24.0
		for r in [[4.2, 5.4]]:
			b.quad(Vector3(105 + cos(u) * r[0], 0.006, sin(u) * r[0]), Vector3(105 + cos(t) * r[0], 0.006, sin(t) * r[0]), Vector3(105 + cos(t) * r[1], 0.006, sin(t) * r[1]), Vector3(105 + cos(u) * r[1], 0.006, sin(u) * r[1]))
	_fountain(105.0, 0.0)
	_church(104.0, -20.5)
	# houses round the square
	_north(88.0, -20.5)
	k.house({"who": "sq_n", "w": 9.0, "floors": 4, "layer": "ashlar", "cols": 3, "door": 1, "hood": "pediment", "roof": "mansard", "door_paint": GREEN, "rise": 0.32})
	k.at(86.1, 0, -5.8, PI * 0.5)                          # the west side north of the street
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(88.0, 0, -5.8))
	k.house({"who": "sq_w", "w": 14.7, "floors": 3, "layer": "brick_brown", "cols": 5, "door": 2, "hood": "hood", "roof": "mansard", "depth": 1.9, "rise": 0.32, "door_paint": Color("20343a")})
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(88.0, 0, 20.5))
	k.house({"who": "sh_tearoom", "w": 14.7, "floors": 3, "layer": "brick_red", "cols": 5, "hood": "flat", "roof": "parapet", "depth": 2.0,
		"shop": {"name": "TEA ROOM", "paint": Color("3a2420"), "awning": [Color("6a3a24"), Color("dccfb0")], "door": 7.3, "goods": "bread"}})
	for i in 3:
		k.at(97.2 + i * 9.4, 0, 20.5, PI)
		k.house([{"who": "sq_s1", "w": 9.2, "floors": 4, "layer": "brick_brown", "cols": 3, "door": 1, "hood": "pediment", "roof": "mansard", "rise": 0.32},
			{"who": "sh_flowers", "w": 9.4, "floors": 3, "layer": "ashlar", "cols": 3, "hood": "hood", "roof": "mansard", "shop": {"name": "FLOWERS", "paint": Color("2c4438"), "awning": [Color("2f5a48"), Color("dccfb0")], "door": 4.7}},
			{"who": "sq_s3", "w": 9.4, "floors": 4, "layer": "brick_red", "cols": 3, "door": 0, "hood": "brick", "roof": "gable", "rise": 0.32, "shut": Color("223a34")}][i])
	_arch(Transform3D(Basis(Vector3.UP, PI), Vector3(127.9, 0, 20.5)), "", true)      # the way to the new quarter (turned2_tunnels.gd)
	_home()
	Ways.draw(b, k, Ways.EAST, true)
	k.rng.state = -4426749045704054662                       # (a house stood here: the dice go on as if it still did)
	_iron_gate("gatehouse", Vector3(121.9, 0, 20.75))
	_up_the_hill()
	_way_front(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(125.0, 0, -12.3)), 6.0, 3.0, 7.4, "brick_brown", Color(0.80, 0.74, 0.69))      # down to the harbor
	_iron_gate("quay", Vector3(125.35, 0, -9.3), 2.0, PI * 0.5)
	Ways.draw_link(b, k, Ways.QUAY, "street", false)
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(125.0, 0, -6.3))
	k.house({"who": "sq_e1", "w": 7.3, "floors": 4, "layer": "ashlar", "cols": 3, "door": 1, "hood": "pediment", "roof": "mansard", "rise": 0.32})
	k.rng.state = -7646392413648308884                        # (this house was wider once: the dice go on as if it still were)
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(125.0, 0, 1.0))
	k.house({"who": "sq_e2", "w": 10.0, "floors": 3, "layer": "brick_red", "cols": 3, "door": 1, "hood": "hood", "roof": "mansard", "rise": 0.32})
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(125.0, 0, 11.0))
	k.house({"who": "sq_e3", "w": 9.6, "floors": 4, "layer": "brick_brown", "cols": 3, "door": 0, "hood": "flat", "roof": "parapet", "rise": 0.32})
	_home()
	# the great tree on its round of earth
	b.use("ashlar", Color(0.70, 0.70, 0.68))
	b.lathe(Vector3(116.0, 0, 8.6), [Vector2(1.7, 0), Vector2(1.7, 0.42), Vector2(1.4, 0.42), Vector2(1.4, 0.30)], 20)
	b.use("dirt", Color(0.7, 0.65, 0.6))
	b.lathe(Vector3(116.0, 0.31, 8.6), [Vector2(1.42, 0), Vector2(0, 0.06)], 20)
	b.solid(Vector3(116.0, 0.3, 8.6), Vector3(3.0, 0.7, 3.0))
	k.tree(Vector3(116.0, 0.3, 8.6), 13.0, 1.0, Color(1.0, 0.92, 0.82), true, 3)
	for i in 5:
		k.grass(Vector3(116.0 + k.rng.randf_range(-1.1, 1.1), 0.34, 8.6 + k.rng.randf_range(-1.1, 1.1)), 0.5)
	for p in [[98.0, -4.6], [98.0, 4.6], [112.0, -4.6], [112.0, 4.6]]:
		k.gas_lamp(Vector3(p[0], 0, p[1]))
	for q in [[105.0, 6.6, 0.0], [99.0, 0.0, PI * 0.5], [111.0, 0.0, -PI * 0.5], [116.0, 11.4, PI]]:
		k.bench(Vector3(q[0], 0, q[1]), q[2])
	_carriage(96.0, -10.6, 0.0)
	_stall(100.5, 14.6, PI * 0.9, Color("2f5a48"), Color("dccfb0"), ["FarmCrate_Carrot", "FarmCrate_Apple", "FarmCrate_Empty"])
	_stall(107.5, 15.0, PI, Color("7c1f22"), Color("dccfb0"), ["FarmCrate_Apple", "FarmCrate_Empty", "FarmCrate_Carrot"])
	b.prop("Barrel_Apples", Vector3(102.4, 0, 14.6), 0.0)
	_litter(89.0, 124.0, -14.0, 18.0, 60)
	b.solid(Vector3(125.3, 2, 6.85), Vector3(0.6, 4, 28.3))
	b.solid(Vector3(125.3, 2, -16.15), Vector3(0.6, 4, 9.7))      # (between them the way to the harbor)
	b.solid(Vector3(102.95, 2, 21.0), Vector3(33.9, 4, 1.0))
	b.solid(Vector3(125.2, 2, 21.0), Vector3(2.6, 4, 1.0))
	b.solid(Vector3(92.05, 2, -21.0), Vector3(10.1, 4, 1.0))      # (between them the way beside the tower)
	b.solid(Vector3(103.5, 2, -21.0), Vector3(7.2, 4, 1.0))

## The two ways up to the old town (turned2_tunnels.gd): out of the passage by the market, and between the corner house and the tower.
func _up_the_hill() -> void:
	var g: String = b.group
	var dice: int = k.rng.state                               # (the street goes on with the dice it always had)
	b.group = "gate"
	Ways.draw(b, k, Ways.PASSAGE, false)
	_home()
	_iron_gate("passage", Vector3(-10.0, 0, -4.4))
	b.group = g
	Ways.draw(b, k, Ways.TOWER, true)
	_home()
	b.use("ashlar", Color(0.70, 0.71, 0.72))
	b.blocks_sun = true
	b.wall(Vector2(97.0, -20.5), Vector2(100.5, -20.5), 0, 6.6, [[0.35, 2.65, 0.0, 3.7]], 0.5)
	b.blocks_sun = false
	for i in 9:                                               # the stones of its arch, and the coping over it
		var t := PI * i / 8.0
		b.box(Vector3(98.5 + cos(t) * 1.28, 2.9 + sin(t) * 0.95, -20.46), Vector3(0.34, 0.40, 0.24), 0.02, Basis(Vector3(0, 0, 1), t))
	b.box(Vector3(98.75, 6.66, -20.6), Vector3(3.6, 0.20, 0.6), 0.03)
	b.use("slate")
	b.quad(Vector3(97.0, 6.7, -20.4), Vector3(100.6, 6.7, -20.4), Vector3(100.6, 8.2, -23.6), Vector3(97.0, 8.2, -23.6))
	k.ivy(97.1, 98.0, 0.2, 5.8, -20.45, 0.6)
	_iron_gate("tower", Vector3(98.5, 0, -23.3), 1.4)
	_home()
	k.rng.state = dice

## The two leaves of the park gate, "park_gate_shut" with the chain and "park_gate_open" (turned2_city.gd).
func _park_gate(at: Vector3, iron: Color) -> void:
	for n in ["park_gate_shut", "park_gate_open"]:
		var g = a.single(n, at)[0]
		for s in [-1.0, 1.0]:
			g.xf = Transform3D.IDENTITY
			if n == "park_gate_open":                            # folded back into the park on their hinges
				g.xf = Transform3D(Basis(Vector3.UP, -s * PI * 0.47), Vector3(s * 0.97, 0, 0)) * Transform3D(Basis.IDENTITY, Vector3(-s * 0.97, 0, 0))
			g.xf = g.xf * Transform3D(Basis.from_scale(Vector3(1, 1.28, 1)), Vector3.ZERO)      # (as high as the railings beside it)
			g.use("iron", iron)
			for x in [0.03, 0.95]:
				g.box(Vector3(s * x, 0.98, 0), Vector3(0.045, 1.80, 0.045), 0.006)
			for y in [0.16, 0.86, 1.52]:
				g.box(Vector3(s * 0.49, y, 0), Vector3(0.92, 0.035, 0.035), 0.0)
			for i in 8:
				var x: float = 0.13 + i * 0.105
				var h := 1.70 + 0.34 * (1.0 - x / 0.95)          # higher towards the middle
				g.lathe(Vector3(s * x, 0.14, 0), [Vector2(0.0095, 0), Vector2(0.0095, h - 0.14), Vector2(0.020, h - 0.11), Vector2(0, h + 0.02)], 5)
			for i in 9:                                                 # a scroll in the lower panel
				var t0 := i * 0.62
				var t1 := (i + 1) * 0.62
				g.tube([Vector3(s * (0.49 + cos(t0) * (0.24 - i * 0.022)), 0.51 + sin(t0) * (0.24 - i * 0.022), 0.018), Vector3(s * (0.49 + cos(t1) * (0.24 - (i + 1) * 0.022)), 0.51 + sin(t1) * (0.24 - (i + 1) * 0.022), 0.018)], 0.008, 0.008, 4)
		g.xf = Transform3D.IDENTITY
		if n == "park_gate_open":
			continue
		for i in 15:                                                     # the chain, twice round, and the old lock
			var t := TAU * i / 7.5
			g.use("iron", Color(0.42, 0.33, 0.27))
			g.lathe(Vector3(cos(t) * 0.075, 1.02 + (0.05 if i > 7 else 0.0), sin(t) * 0.060), [Vector2(0.010, -0.018), Vector2(0.017, 0), Vector2(0.010, 0.018)], 6, Basis(Vector3.UP, t) * Basis(Vector3(1, 0, 0), PI * 0.5 * (i % 2)))
		g.use("iron", Color(0.50, 0.40, 0.28))
		g.box(Vector3(0.02, 0.86, -0.082), Vector3(0.085, 0.10, 0.035), 0.010)
		g.tube([Vector3(-0.008, 0.90, -0.082), Vector3(-0.008, 0.96, -0.078), Vector3(0.048, 0.96, -0.078), Vector3(0.048, 0.90, -0.082)], 0.007, 0.007, 5)
		g.solid(Vector3(0, 1.0 - at.y, 0), Vector3(2.4, 2.2, 0.2), 0.0, true)

## Two leaves of iron, 3 m high: "<name>_open" folded back, "<name>_shut" (turned2_city.gd shows the one or the other).
func _iron_gate(what: String, at: Vector3, hw: float = 2.0, yaw: float = 0.0) -> void:
	for n in [what + "_open", what + "_shut"]:
		var g = a.single(n, at, yaw)[0]
		g.xf = Transform3D(Basis.from_scale(Vector3(hw / 2.0, 1, 1)), Vector3.ZERO)
		g.use("iron", Color(0.34, 0.35, 0.37))
		for s in [-1.0, 1.0]:
			for i in 11:
				var u := 0.06 + i * 0.185
				var top := 4.25 - 0.95 * pow(u / 2.0, 2.0) if n == what + "_open" else 3.1 + 1.15 * sqrt(maxf(0.0, 1.0 - pow((2.0 - u) / 2.05, 2.0)))
				var p := Vector3(s * 1.92, 0.05, 0.1 + u) if n == what + "_open" else Vector3(s * (2.0 - u), 0.05, 0)
				g.tube([p, Vector3(p.x, top, p.z)], 0.016, 0.016, 5)
				g.lathe(Vector3(p.x, top, p.z), [Vector2(0.03, 0), Vector2(0.03, 0.03), Vector2(0, 0.14)], 5)
			for y in [0.3, 1.5, 2.9]:
				g.box(Vector3(s * 1.92, y, 1.05) if n == what + "_open" else Vector3(s * 0.98, y, 0), Vector3(0.05, 0.06, 1.9) if n == what + "_open" else Vector3(1.94, 0.06, 0.05), 0.0)
		if n == what + "_shut":
			g.box(Vector3(0, 1.32, -0.05), Vector3(0.30, 0.42, 0.10), 0.02)
			g.xf = Transform3D.IDENTITY
			g.solid(Vector3(0, 2, 0), Vector3(hw * 2.0, 4.0, 0.3))

## A plain front with a gateway 4 m wide in it, the middle of it at `mid`: in its own space it stands on z = 0 and looks to +z, 0 .. w.
func _way_front(xf: Transform3D, w: float, mid: float, h: float, layer: String, tint: Color) -> void:
	b.xf = xf
	b.use(layer, tint)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(w, 0), 0, h, [[mid - 2.0, mid + 2.0, 0.0, 4.4]], 0.5)
	b.wall(Vector2(w, 0), Vector2(w, -2.4), 0, h)
	b.wall(Vector2(0, -2.4), Vector2(0, 0), 0, h)
	b.blocks_sun = false
	_gate_stones(w, mid, h)
	_home()

## The stones round the gateway, the coping over it, and its two lamps.
func _gate_stones(w: float, mid: float, h: float) -> void:
	b.use("ashlar", Color(0.70, 0.70, 0.68))
	for i in 13:
		var t := PI * i / 12.0
		b.box(Vector3(mid + cos(t) * 2.15, 3.1 + sin(t) * 1.45, 0.05), Vector3(0.42, 0.48, 0.30), 0.02, Basis(Vector3(0, 0, 1), t))
	for s in [-1.0, 1.0]:
		for i in 6:
			b.box(Vector3(mid + s * 2.16, 0.26 + i * 0.5, 0.04), Vector3(0.44 if i % 2 else 0.56, 0.46, 0.26), 0.02)
	b.box(Vector3(w * 0.5, h + 0.08, 0.02), Vector3(w, 0.18, 0.70), 0.03)
	k.wall_lamp(Vector3(mid - 2.65, 2.7, 0.0), 0.9, 6.0)
	k.wall_lamp(Vector3(mid + 2.65, 2.7, 0.0), 0.9, 6.0)

## What a square of 1890 has standing about (after everything else: the dice of the houses must fall as they always did).
func _furnish(mq) -> void:
	_home()
	_kiosk(Vector3(119.6, 0, -4.6), -PI * 0.62)
	_column(mq, Vector3(92.4, 0, 9.4))
	_letter_box(Vector3(89.0, 0, 4.9), PI * 0.5)
	_letter_box(Vector3(-20.9, 0.01, 13.75), 0.0)
	_letter_box(Vector3(59.9, WALK, 3.55), PI)
	_trough(Vector3(100.6, 0, -11.4), 0.0)

## A newspaper kiosk: eight-sided, a zinc cupola, the day's papers on a string.
func _kiosk(p: Vector3, yaw: float) -> void:
	k.at(p.x, p.y, p.z, yaw)
	var green := Color(0.10, 0.21, 0.17)
	b.use("ashlar", Color("cfc6b4").darkened(0.25))
	b.lathe(Vector3.ZERO, [Vector2(1.28, 0), Vector2(1.28, 0.10), Vector2(0, 0.10)], 8, Basis(Vector3.UP, PI / 8.0))
	for i in 8:
		var t := Basis(Vector3.UP, i * TAU / 8.0)
		var open_: bool = i == 0
		b.use("paintwood", green)
		b.box(t * Vector3(0, 0.56, 1.02), Vector3(0.86, 0.92, 0.06), 0.01, t)
		b.box(t * Vector3(0, 2.28, 1.02), Vector3(0.86, 0.34, 0.06), 0.01, t)
		b.box((t * Basis(Vector3.UP, PI / 8.0)) * Vector3(0, 1.28, 1.12), Vector3(0.10, 2.36, 0.10), 0.02, t * Basis(Vector3.UP, PI / 8.0))
		b.use("paintwood", green.lightened(0.10))
		b.box(t * Vector3(0, 0.58, 1.055), Vector3(0.62, 0.62, 0.03), 0.02, t)
		b.use("brass", Color(0.80, 0.64, 0.34))
		b.box(t * Vector3(0, 2.10, 1.05), Vector3(0.84, 0.025, 0.05), 0.0, t)
		if open_:
			b.use("varnish", Color(0.34, 0.22, 0.14))       # the counter, and piles of the evening edition
			b.box(t * Vector3(0, 1.06, 1.14), Vector3(0.92, 0.05, 0.42), 0.01, t)
			for j in 3:
				b.use("limewash", [Color("d9cfb2"), Color("cfc4a4"), Color("ded6bd")][j], 0.4)
				b.box(t * Vector3(-0.27 + j * 0.27, 1.12 + j * 0.012, 1.16), Vector3(0.22, 0.07 + j * 0.024, 0.30), 0.004, t * Basis(Vector3.UP, 0.06 * (j - 1)))
		else:
			var g := t * Vector3(-0.42, 1.04, 1.03)
			var h := t * Vector3(0.42, 2.09, 1.03)
			k.glass(g, h, 0.8, 0.0, 0.0)
			b.use("paintwood", green)
			b.box(t * Vector3(0, 1.57, 1.045), Vector3(0.035, 1.05, 0.03), 0.0, t)
			if i in [1, 7]:                                 # papers pegged up outside
				for j in 3:
					b.use("limewash", [Color("d9cfb2"), Color("cbbf9d"), Color("ded6bd")][(i + j) % 3], 0.4)
					b.box(t * Vector3(-0.27 + j * 0.27, 1.72, 1.085), Vector3(0.23, 0.34, 0.006), 0.0, t)
					b.use("cloth", Color(0.06, 0.05, 0.05))
					b.box(t * Vector3(-0.27 + j * 0.27, 1.85, 1.089), Vector3(0.17, 0.030, 0.003), 0.0, t)
					for n in 4:
						b.box(t * Vector3(-0.27 + j * 0.27, 1.79 - n * 0.042, 1.089), Vector3(0.18, 0.010, 0.003), 0.0, t)
	k.sign_text("NEWS", Vector3(0, 2.28, 1.062), 0.20, Color(0.93, 0.80, 0.48))
	b.use("slate", Color(0.62, 0.72, 0.70))
	b.lathe(Vector3.ZERO, [Vector2(1.10, 2.40), Vector2(1.42, 2.44), Vector2(1.42, 2.50), Vector2(1.12, 2.66), Vector2(0.92, 2.92), Vector2(0.50, 3.16), Vector2(0.16, 3.24), Vector2(0.12, 3.40), Vector2(0.20, 3.50), Vector2(0.07, 3.62), Vector2(0.0, 3.95)], 16)
	b.solid(Vector3(0, 1.3, 0), Vector3(2.0, 2.6, 2.0), 0.0)
	k.lamp(Vector3(0, 1.85, 0.4), 0.5, 3.6, Color("ffc58a"), "oil")
	_home()

## A round pillar for bills: playbills, a lost dog, a remedy for everything.
func _column(mq, p: Vector3) -> void:
	k.at(p.x, p.y, p.z)
	b.use("ashlar", Color("cfc6b4").darkened(0.2))
	b.lathe(Vector3.ZERO, [Vector2(0.82, 0), Vector2(0.82, 0.14), Vector2(0.72, 0.30), Vector2(0.66, 0.34)], 20)
	b.use("limewash", Color(0.46, 0.42, 0.34), 0.4)
	b.lathe(Vector3.ZERO, [Vector2(0.64, 0.34), Vector2(0.64, 2.52)], 24)
	b.use("paintwood", Color(0.10, 0.21, 0.17))
	b.lathe(Vector3.ZERO, [Vector2(0.64, 2.50), Vector2(0.80, 2.56), Vector2(0.80, 2.66), Vector2(0.70, 2.72), Vector2(0.58, 3.02), Vector2(0.24, 3.26), Vector2(0.10, 3.30), Vector2(0.14, 3.42), Vector2(0.0, 3.70)], 20)
	var lines := [["THEATRE ROYAL", "TONIGHT AT EIGHT"], ["LOST", "PLEASE READ"], ["GRAND BALL", "MASKS REQUIRED"], ["NOTICE", "TO ALL"], ["THE HOLLOW HOUR", "IN THREE ACTS"], ["WANTED", "HONEST HANDS"]]
	for i in 6:
		var t := i * TAU / 6.0 + 0.2
		mq.bill(Vector3(sin(t) * 0.645, 1.62 + 0.20 * [0.6, -1.0, 0.2, 1.0, -0.4, -0.9][i], cos(t) * 0.645), t, lines[i], [Color("d8cba6"), Color("c9a88a"), Color("b9c3ae"), Color("dcd2b4"), Color("c8b7c4"), Color("d9cba0")][i], [0.80, 0.62, 0.78, 0.60, 0.84, 0.64][i])
	b.solid(Vector3(0, 1.3, 0), Vector3(1.3, 2.6, 1.3))
	_home()

## The red post box, six-sided, a crown of leaves on its lid.
func _letter_box(p: Vector3, yaw: float) -> void:
	k.at(p.x, p.y, p.z, yaw)
	b.use("iron", Color(0.13, 0.12, 0.12))
	b.lathe(Vector3.ZERO, [Vector2(0.29, 0), Vector2(0.29, 0.14), Vector2(0.25, 0.18)], 6, Basis(Vector3.UP, PI / 6.0))
	b.use("paintwood", Color(0.52, 0.075, 0.055))
	b.lathe(Vector3.ZERO, [Vector2(0.25, 0.18), Vector2(0.25, 1.20), Vector2(0.31, 1.24), Vector2(0.31, 1.30), Vector2(0.20, 1.40), Vector2(0.08, 1.46), Vector2(0.05, 1.54), Vector2(0.0, 1.58)], 6, Basis(Vector3.UP, PI / 6.0))
	b.use("cloth", Color(0.015, 0.012, 0.012))
	b.box(Vector3(0, 1.08, 0.222), Vector3(0.20, 0.030, 0.012), 0.0)
	b.use("limewash", Color(0.78, 0.74, 0.62), 0.4)
	b.box(Vector3(0, 0.86, 0.222), Vector3(0.12, 0.15, 0.010), 0.0)
	b.use("brass", Color(0.80, 0.64, 0.34))
	b.box(Vector3(0, 0.86, 0.219), Vector3(0.15, 0.18, 0.008), 0.0)
	b.solid(Vector3(0, 0.7, 0), Vector3(0.5, 1.5, 0.5))
	_home()

## A stone trough for the horses, with a pump's worth of black water in it.
func _trough(p: Vector3, yaw: float) -> void:
	k.at(p.x, p.y, p.z, yaw)
	b.use("ashlar", Color("cfc6b4").darkened(0.1))
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 0.72, 0.12, 0), Vector3(0.26, 0.24, 0.62), 0.03)
		b.box(Vector3(s * 1.02, 0.46, 0), Vector3(0.14, 0.44, 0.80), 0.03)
		b.box(Vector3(0, 0.46, s * 0.34), Vector3(2.0, 0.44, 0.12), 0.03)
	b.box(Vector3(0, 0.30, 0), Vector3(2.0, 0.14, 0.62), 0.0)
	b.use("cloth", Color(0.02, 0.03, 0.03))
	b.box(Vector3(0, 0.60, 0), Vector3(1.92, 0.01, 0.58), 0.0)
	b.solid(Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 0.8))
	_home()

# ---------------------------------------------------------------- the harbor at night

func _harbor() -> void:
	const L := 104.0
	_ground("cobble", -4.0, L, -6.4, 4.4, 0.0, Color(0.92, 0.95, 0.95))
	b.use("ashlar", Color(0.58, 0.60, 0.60))               # the edge of the quay
	for i in 72:
		b.box(Vector3(-4.0 + 1.5 * (i + 0.5), 0.02, 4.75), Vector3(1.48, 0.20, 0.72), 0.03)
	b.quad(Vector3(-4, -3.0, 5.1), Vector3(L, -3.0, 5.1), Vector3(L, 0.05, 5.1), Vector3(-4, 0.05, 5.1))
	b.solid(Vector3(L * 0.5, 1.0, 5.2), Vector3(L + 12, 2.2, 0.4))
	b.mat = "water"
	b.tint(Color.WHITE)
	for i in 12:
		for j in 8:
			b.quad(Vector3(-30 + i * 14.0, -1.25, 5.1 + (j + 1) * 9.0), Vector3(-16 + i * 14.0, -1.25, 5.1 + (j + 1) * 9.0), Vector3(-16 + i * 14.0, -1.25, 5.1 + j * 9.0), Vector3(-30 + i * 14.0, -1.25, 5.1 + j * 9.0))
	b.mat = "s"
	for i in 17:                                            # mooring posts
		var x := 1.0 + i * 6.0
		b.use("iron", Color(0.36, 0.38, 0.40))
		b.lathe(Vector3(x, 0.1, 4.55), [Vector2(0.17, 0), Vector2(0.17, 0.05), Vector2(0.11, 0.10), Vector2(0.10, 0.34), Vector2(0.19, 0.42), Vector2(0.19, 0.48), Vector2(0.10, 0.54), Vector2(0, 0.55)], 10)
	# warehouses, customs house, sheds
	_warehouse(-4.0, 15.0, 9.5, "brick_brown", "ROPE & TAR")
	_warehouse(11.0, 12.0, 8.0, "brick_red", "")
	_sheds(23.5, 34.0)
	_customs(35.0)
	_warehouse(50.0, 14.0, 10.0, "brick_brown", "GRAIN")
	_warehouse(64.4, 12.0, 8.5, "brick_red", "SALT FISH")
	_north(76.8, -6.4)
	b.wet = 1.0
	k.at(76.8, 0, -6.4)
	k.house({"who": "hb_1", "w": 8.4, "floors": 3, "layer": "ashlar", "tint": Color(0.75, 0.78, 0.78), "cols": 3, "door": 1, "hood": "flat", "roof": "gable", "lit": 0.4, "rise": 0.32})
	k.at(85.4, 0, -6.4)                                     # the cigar shop
	k.house({"who": "sh_cigars", "w": 8.2, "floors": 2, "layer": "brick_brown", "tint": Color(0.92, 0.82, 0.76), "cols": 3, "hood": "hood", "roof": "mansard", "lit": 0.3,
		"shop": {"name": "CIGARS", "paint": GREEN, "awning": [Color("7a4a1c"), Color("d8c8a0")], "door": 4.1, "goods": "cigars", "gold": Color("e6b04e")}})
	k.hanging_sign(0.7, 4.2, "@pipe", GREEN, Color("e6b04e"))
	k.wall_lamp(Vector3(2.7, 2.65, 0.16), 1.0, 6.5)
	k.wall_lamp(Vector3(5.5, 2.65, 0.16), 1.0, 6.5)
	k.at(93.8, 0, -6.4)
	k.house({"w": 10.2, "floors": 3, "layer": "brick_red", "tint": Color(0.7, 0.66, 0.66), "cols": 3, "door": -1, "hood": "flat", "roof": "parapet", "lit": 0.2})
	_home()
	b.use("rubble", Color(0.7, 0.7, 0.7))
	var dice: int = k.rng.state                               # (the quay goes on with the dice it always had)
	b.blocks_sun = true
	b.wall(Vector2(L, -6.4), Vector2(L, 5.0), 0, 5.4, [[3.4, 7.4, 0.0, 4.4]], 0.5)      # its gateway: the old road out of the city
	b.wall(Vector2(-4.0, 5.0), Vector2(-4.0, -6.4), 0, 6.0, [[4.0, 8.0, 0.0, 4.4]], 0.5)      # and this one: up to the church square
	b.blocks_sun = false
	for q in [[L + 0.2, 3.0, 4.0], [L + 0.2, -5.0, 4.0], [-4.2, 3.0, 4.0], [-4.2, -5.0, 4.0]]:
		b.solid(Vector3(q[0], 2, q[1]), Vector3(0.4, 5, q[2]))
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(L, 0, -6.4))
	_gate_stones(11.4, 5.4, 5.4)
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-4.0, 0, 5.0))
	_gate_stones(11.4, 6.0, 6.0)
	_home()
	_iron_gate("quay", Vector3(-4.35, 0, -1.0), 2.0, -PI * 0.5)
	_iron_gate("woods", Vector3(L + 0.35, 0, -1.0), 2.0, PI * 0.5)
	Ways.draw_link(b, k, Ways.QUAY, "harbor", false)
	Ways.draw_link(b, k, Ways.WOODS, "harbor", false)
	a.use("quay_gate", -3.2, -1.0, "look", 1.6, 1.5, Vector3(-4.35, 1.5, -1.0))
	a.use("woods_gate", L - 0.8, -1.0, "look", 1.6, 1.5, Vector3(L + 0.35, 1.5, -1.0))
	a.spot("quay_mid", -14.0, -7.5, 0.0)
	a.spot("woods_mid", L + 10.0, -7.5, 0.0)
	k.rng.state = dice
	for x in [4.0, 17.0, 30.0, 44.0, 58.0, 71.0, 83.0, 96.0]:
		k.gas_lamp(Vector3(x, 0, 3.2 if int(x) % 2 == 0 else -5.6), 1.1)
	# what ships leave behind
	var heaps := [[8.0, -4.9], [21.0, 3.0], [27.5, -4.6], [38.0, 3.1], [48.5, -5.0], [54.5, 3.0], [66.0, -5.0], [75.0, 3.0]]
	for i in heaps.size():
		var hx: float = heaps[i][0]
		var hz: float = heaps[i][1]
		match i % 4:
			0:
				b.prop("Crate_Wooden", Vector3(hx, 0, hz), 0.1, 1.1)
				b.prop("Crate_Wooden", Vector3(hx + 1.0, 0, hz + 0.05), -0.1, 1.05)
				b.prop("Crate_Wooden", Vector3(hx + 0.45, 0.96, hz), 0.35)
				b.solid(Vector3(hx + 0.5, 0.9, hz), Vector3(2.0, 1.8, 1.0))
			1:
				for q in [[0.0, 0.0], [0.75, 0.05], [0.35, -0.65]]:
					b.prop("Barrel", Vector3(hx + q[0], 0, hz + q[1]), q[0] * 3.0)
				b.prop("Barrel", Vector3(hx + 0.38, 0.9, hz - 0.18), 0.4)
				b.prop("Rope_2", Vector3(hx + 1.7, 0.02, hz), 0.3, 1.2)
				b.solid(Vector3(hx + 0.4, 0.9, hz - 0.2), Vector3(1.6, 1.8, 1.4))
			2:
				_net(hx, hz)
				b.prop("Bag", Vector3(hx + 1.4, 0, hz), 0.3)
				b.prop("Bag", Vector3(hx + 1.9, 0, hz + 0.25), 1.3, 0.9)
				b.solid(Vector3(hx + 0.6, 0.4, hz), Vector3(2.8, 0.8, 1.1))
			3:
				b.prop("Crate_Metal", Vector3(hx, 0, hz), 0.2)
				b.prop("Chain_Coil", Vector3(hx + 1.2, 0, hz), 0.4)
				b.prop("Rope_3", Vector3(hx - 1.2, 0.03, hz), 0.4)
				b.solid(Vector3(hx, 0.5, hz), Vector3(1.0, 1.0, 1.0))
	for what in Finds.CRATES:                                  # five that stand by themselves, and one of them ticks (errand 10)
		var at: Vector3 = Finds.CRATES[what][0]
		var sg: Array = a.single("crate_" + str(what), at, Finds.CRATES[what][1])
		sg[0].prop("Crate_Wooden", Vector3.ZERO, 0.0, 1.05)
		b.solid(at + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0), Finds.CRATES[what][1])
	_cart(61.0, -3.4, 0.2)
	_carriage(0.5, -4.7, 0.0, "horse2")                      # the cab to the market
	_home()
	_crane(26.0, 4.2)
	_ship(12.0, 13.0, 0.05, 1.0)
	_ship(52.0, 15.5, PI + 0.06, 1.15)
	_ship(86.0, 14.0, 0.02, 0.9)
	_boat(33.0, 7.0, 0.2)
	_boat(36.5, 7.4, -0.15)
	_boat(69.0, 7.1, 0.1)
	_jetty(40.0, 43.0, 12.0)
	_jetty(73.0, 75.6, 10.0)
	_far_row(-40.0, 150.0, 78.0, PI, 13.0, 0.5)            # lights over the water
	_litter(0.0, 100.0, -6.0, 4.0, 18)
	a.spawn("from_city", 0.8, -1.0, PI * 0.5)
	a.spawn("from_shop", 89.5, -4.6, 0.0)
	a.spawn("from_cab", 2.2, -2.4, PI * 0.4)
	a.spawn("from_loft", 18.2, -5.6, 0.0)                         # the red warehouse: the loft under its roof (turned2_shelters.gd)
	a.spot("cabman", 2.5, -3.3, 0.7)
	a.spawn("from_forest", 71.5, -1.0, PI * 0.5)            # at dusk, back from the old man
	a.use("cigar_door", 89.5, -5.6, "enter", 1.1, 1.5, Vector3(89.5, 1.7, -6.8))
	a.trigger("sense1", 12.0, -7, 14.0, 6)
	a.trigger("sense2", 31.0, -7, 33.0, 6)
	a.trigger("sense3", 50.0, -7, 52.0, 6)
	a.trigger("sense4", 69.0, -7, 71.0, 6)
	a.spot("docker_0", 24.4, 2.6, -2.2)
	a.spot("docker_1", 57.0, -4.8, 0.4)
	a.bounds = AABB(Vector3(-24.5, -1, -16.2), Vector3(149, 8, 21))
	a.look = {"fog": 0.030, "fog_day_k": 0.36, "mist": 0.050, "cover": 0.52, "wet": 1.0, "rain": 0.55, "leaves": 0.0, "wind": 1.2, "fog_night": Color("213f4a"), "fog_low": 0.0, "exposure": 1.0, "night_exposure": 1.75, "moon": 1.4, "amb_out": 1.9}

func _warehouse(x: float, w: float, h: float, layer: String, text: String) -> void:
	k.at(x, 0, -6.4)
	var n := int(w / 3.4)
	var holes: Array = [[w * 0.5 - 1.5, w * 0.5 + 1.5, 0.0, 3.2]]
	for i in n:
		var cx := w / n * (i + 0.5)
		holes.append([cx - 0.65, cx + 0.65, 4.9, 6.5])
		if absf(cx - w * 0.5) > 2.4:
			holes.append([cx - 0.65, cx + 0.65, 1.4, 2.9])
	b.use(layer, Color(0.78, 0.74, 0.72))
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(w, 0), 0, h, holes, 0.25)
	b.wall(Vector2(w, 0), Vector2(w, -8), 0, h)
	b.wall(Vector2(0, -8), Vector2(0, 0), 0, h)
	b.poly([Vector3(0, h, 0), Vector3(w, h, 0), Vector3(w * 0.5, h + w * 0.26, 0)])
	b.use("slate")
	b.quad(Vector3(-0.3, h - 0.15, -8), Vector3(-0.3, h - 0.15, 0.3), Vector3(w * 0.5, h + w * 0.26 + 0.1, 0.3), Vector3(w * 0.5, h + w * 0.26 + 0.1, -8))
	b.quad(Vector3(w + 0.3, h - 0.15, 0.3), Vector3(w + 0.3, h - 0.15, -8), Vector3(w * 0.5, h + w * 0.26 + 0.1, -8), Vector3(w * 0.5, h + w * 0.26 + 0.1, 0.3))
	b.blocks_sun = false
	k.lit = 0.3
	for q in holes.slice(1):
		k.glass(Vector3(q[0], q[2], -0.2), Vector3(q[1], q[3], -0.2), -1.0, 0.0, 0.0)
		b.use("iron", IRON)
		for j in 3:
			b.box(Vector3(lerpf(q[0], q[1], (j + 1) / 4.0), (q[2] + q[3]) * 0.5, -0.18), Vector3(0.03, 1.6, 0.03))
		b.box(Vector3((q[0] + q[1]) * 0.5, (q[2] + q[3]) * 0.5, -0.18), Vector3(1.3, 0.03, 0.03))
		b.use("ashlar", Color(0.7, 0.7, 0.68))
		b.box(Vector3((q[0] + q[1]) * 0.5, q[2] - 0.08, 0.04), Vector3(1.55, 0.14, 0.20), 0.02)
	b.use("deck", Color(0.46, 0.38, 0.32))
	for s in [-1.0, 1.0]:                                   # sliding doors with their cross beams
		b.box(Vector3(w * 0.5 + s * 0.76, 1.6, -0.22), Vector3(1.50, 3.2, 0.08), 0.01)
		b.box(Vector3(w * 0.5 + s * 0.76, 1.6, -0.17), Vector3(0.16, 3.4, 0.05), 0.0, Basis(Vector3(0, 0, 1), s * 0.42))
	b.use("iron", IRON)
	b.box(Vector3(w * 0.5, 3.32, 0.05), Vector3(3.6, 0.09, 0.10), 0.01)
	b.use("varnish", Color(0.26, 0.18, 0.13))               # the hoist beam in the gable
	b.box(Vector3(w * 0.5, h + 0.5, 0.7), Vector3(0.22, 0.24, 1.8), 0.02)
	b.use("iron", IRON)
	b.tube([Vector3(w * 0.5, h + 0.4, 1.4), Vector3(w * 0.5, h - 2.0, 1.4)], 0.012, 0.012, 5)
	if text != "":
		b.use("paintwood", Color(0.12, 0.15, 0.15))
		b.box(Vector3(w * 0.5, 3.95, 0.04), Vector3(4.6, 0.62, 0.06), 0.01)
		k.sign_text(text, Vector3(w * 0.5, 3.95, 0.075), 0.40, Color(0.80, 0.74, 0.60))
	b.solid(Vector3(w * 0.5, 4, -4), Vector3(w, 8, 8))
	_home()

func _sheds(x0: float, x1: float) -> void:
	var x := x0
	var i := 0
	while x < x1 - 1.0:
		var w := 3.4
		k.at(x, 0, -6.6 - 0.5 * (i % 2))
		b.use("deck", [Color(0.42, 0.50, 0.50), Color(0.55, 0.44, 0.36), Color(0.40, 0.42, 0.38)][i % 3])
		b.wall(Vector2(0, 0), Vector2(w, 0), 0, 3.0, [[w * 0.5 - 0.5, w * 0.5 + 0.5, 0, 2.1]], 0.1)
		b.wall(Vector2(w, 0), Vector2(w, -4), 0, 3.0)
		b.wall(Vector2(0, -4), Vector2(0, 0), 0, 3.0)
		b.poly([Vector3(0, 3.0, 0), Vector3(w, 3.0, 0), Vector3(w * 0.5, 4.3, 0)])
		b.box(Vector3(w * 0.5, 1.05, -0.12), Vector3(1.0, 2.1, 0.06), 0.01)
		b.use("slate", Color(0.8, 0.8, 0.85))
		b.quad(Vector3(-0.2, 2.85, -4), Vector3(-0.2, 2.85, 0.25), Vector3(w * 0.5, 4.38, 0.25), Vector3(w * 0.5, 4.38, -4))
		b.quad(Vector3(w + 0.2, 2.85, 0.25), Vector3(w + 0.2, 2.85, -4), Vector3(w * 0.5, 4.38, -4), Vector3(w * 0.5, 4.38, 0.25))
		b.solid(Vector3(w * 0.5, 1.5, -2), Vector3(w, 3, 4))
		b.prop("Bucket_Wooden_1", Vector3(w - 0.4, 0, 0.35), 0.4)
		x += w + 0.25
		i += 1
	_home()

func _customs(x: float) -> void:                           # the stone customs house: arcade, columns, a clock
	k.at(x, 0, -6.4)
	var w := 14.4
	var holes: Array = []
	for i in 5:
		holes.append([1.0 + i * 2.65, 2.7 + i * 2.65, 0.0, 3.3])
		holes.append([1.2 + i * 2.65, 2.5 + i * 2.65, 5.0, 7.4])
	b.use("ashlar", Color(0.80, 0.82, 0.82))
	b.wall(Vector2(0, 0), Vector2(w, 0), 0, 9.0, holes, 0.5)
	b.wall(Vector2(w, 0), Vector2(w, -8), 0, 9.0)
	b.wall(Vector2(0, -8), Vector2(0, 0), 0, 9.0)
	for i in 5:
		k.glass(Vector3(1.0 + i * 2.65, 0.0, -0.45), Vector3(2.7 + i * 2.65, 3.3, -0.45), 0.0, 0.0, 0.0)
		k.glass(Vector3(1.2 + i * 2.65, 5.0, -0.4), Vector3(2.5 + i * 2.65, 7.4, -0.4), 1.0 if i in [1, 3] else 0.0, 0.3, 0.0)
		b.use("ashlar", Color(0.86, 0.87, 0.86))
		k.surround(1.85 + i * 2.65, 5.0, 1.3, 2.4, "pediment", Color(0.62, 0.62, 0.60))
	for i in 6:
		b.use("ashlar", Color(0.86, 0.87, 0.86), 0.6)
		b.lathe(Vector3(0.52 + i * 2.65, 0, 0.35), [Vector2(0.34, 0), Vector2(0.34, 0.25), Vector2(0.26, 0.32), Vector2(0.22, 3.6), Vector2(0.32, 3.78), Vector2(0.36, 3.95)], 14)
		b.solid(Vector3(0.52 + i * 2.65, 1.5, 0.35), Vector3(0.6, 3, 0.6))
	b.use("ashlar", Color(0.80, 0.82, 0.82))
	b.box(Vector3(w * 0.5, 4.18, 0.30), Vector3(w + 0.2, 0.46, 0.85), 0.03)
	b.sweep(Vector3(0, 8.7, 0), Vector3(w, 8.7, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.1, 0.05), Vector2(0.45, 0.3), Vector2(0.45, 0.5), Vector2(0, 0.6)])
	b.poly([Vector3(w * 0.5 - 3.6, 9.2, 0.3), Vector3(w * 0.5 + 3.6, 9.2, 0.3), Vector3(w * 0.5, 11.0, 0.3)])
	b.use("slate")
	b.quad(Vector3(0, 9.2, 0.2), Vector3(w, 9.2, 0.2), Vector3(w, 11.6, -4), Vector3(0, 11.6, -4))
	k.sign_text("CUSTOMS", Vector3(w * 0.5, 4.18, 0.735), 0.36, Color(0.16, 0.17, 0.18))
	k.wall_lamp(Vector3(0.95, 2.6, 0.4), 0.9, 6.0)
	k.wall_lamp(Vector3(w - 0.95, 2.6, 0.4), 0.9, 6.0)
	b.solid(Vector3(w * 0.5, 4, -4), Vector3(w, 8, 8))
	_home()

func _net(x: float, z: float) -> void:
	b.use("sack", Color(0.42, 0.46, 0.40))
	b.lathe(Vector3(x, 0, z), [Vector2(0.75, 0), Vector2(0.70, 0.12), Vector2(0.50, 0.30), Vector2(0.26, 0.42), Vector2(0, 0.46)], 12)
	b.use("varnish", Color(0.62, 0.34, 0.16))
	for i in 7:
		var t := i * 0.95
		b.lathe(Vector3(x + cos(t) * 0.52, 0.22 + 0.04 * (i % 3), z + sin(t) * 0.5), [Vector2(0, 0), Vector2(0.06, 0.02), Vector2(0.075, 0.065), Vector2(0.05, 0.11), Vector2(0, 0.125)], 8)

func _crane(x: float, z: float) -> void:
	k.at(x, 0, z)
	b.use("deck", Color(0.42, 0.36, 0.31))
	b.box(Vector3(0, 0.4, -0.3), Vector3(1.6, 0.8, 1.2), 0.03)
	b.tube([Vector3(0, 0.6, -0.3), Vector3(0, 6.6, -0.3)], 0.20, 0.15, 9)
	b.tube([Vector3(0, 2.2, -0.3), Vector3(0.0, 7.6, 4.2)], 0.13, 0.09, 8)
	b.use("iron", IRON)
	b.tube([Vector3(0, 6.5, -0.3), Vector3(0, 7.55, 4.15)], 0.02, 0.02, 5)
	b.tube([Vector3(0, 7.5, 4.15), Vector3(0, 2.4, 4.15)], 0.016, 0.016, 5)
	b.tube([Vector3(0, 2.4, 4.15), Vector3(0.09, 2.22, 4.15), Vector3(0, 2.10, 4.15), Vector3(-0.09, 2.18, 4.15)], 0.022, 0.014, 6)
	_wheel(Vector3(0.95, 1.0, -0.3), 0.42)
	b.solid(Vector3(0, 1.0, -0.4), Vector3(1.8, 2.0, 1.2))
	_home()

## A sailing ship at the quay: lofted hull, deck, masts with furled sails, rigging, a lantern at the stern.
func _ship(x: float, z: float, yaw: float, s: float) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, -1.25, z))
	var ln := 22.0
	var ribs := 15
	var ring := func(i: int) -> Array:
		var t := float(i) / (ribs - 1)
		var px := (t - 0.5) * ln
		var beam := 2.9 * pow(maxf(0.0, sin(PI * clampf(t * 0.94 + 0.06, 0.0, 1.0))), 0.5) * (1.0 if t < 0.9 else 1.0)
		var sheer := 2.5 + 1.5 * pow(absf(t - 0.45) * 2.0, 2.2)
		var out: Array = []
		for q in [[0.10, -1.4], [0.62, -0.7], [0.92, 0.4], [1.0, 1.4], [0.95, sheer]]:
			out.append(Vector3(px, q[1], beam * q[0]))
		return out
	for i in ribs - 1:
		var r0: Array = ring.call(i)
		var r1: Array = ring.call(i + 1)
		for j in 4:
			b.use("deck", Color(0.15, 0.17, 0.18) if j < 3 else Color(0.46, 0.40, 0.32))
			b.quad(r0[j], r1[j], r1[j + 1], r0[j + 1])
			var m := Vector3(1, 1, -1)
			b.quad(r1[j] * m, r0[j] * m, r0[j + 1] * m, r1[j + 1] * m)
		b.use("deck", Color(0.70, 0.60, 0.50))
		var y0: float = r0[4].y - 0.75
		var y1: float = r1[4].y - 0.75
		b.quad(Vector3(r0[4].x, y0, r0[4].z), Vector3(r1[4].x, y1, r1[4].z), Vector3(r1[4].x, y1, -r1[4].z), Vector3(r0[4].x, y0, -r0[4].z))
		b.use("varnish", Color(0.30, 0.20, 0.13))
		for sd in [1.0, -1.0]:
			b.tube([Vector3(r0[4].x, r0[4].y + 0.04, r0[4].z * sd), Vector3(r1[4].x, r1[4].y + 0.04, r1[4].z * sd)], 0.07, 0.07, 6)
	b.use("varnish", Color(0.32, 0.22, 0.15))
	for q in [[-5.6, 13.0], [1.0, 15.5], [7.0, 12.0]]:
		b.tube([Vector3(q[0], 1.0, 0), Vector3(q[0], q[1], 0)], 0.17, 0.08, 9)
		for y in [0.46, 0.68, 0.86]:
			var wd: float = 3.6 * (1.25 - y)
			b.use("varnish", Color(0.32, 0.22, 0.15))
			b.tube([Vector3(q[0] + 0.15, q[1] * y, -wd), Vector3(q[0] + 0.15, q[1] * y, wd)], 0.06, 0.05, 7)
			b.use("cloth", Color(0.62, 0.60, 0.52))
			for i in 7:
				var z0 := -wd * 0.9 + wd * 1.8 * i / 7.0
				b.tube([Vector3(q[0] + 0.19, q[1] * y - 0.12, z0), Vector3(q[0] + 0.22, q[1] * y - 0.20 - 0.05 * (i % 2), z0 + wd * 0.13), Vector3(q[0] + 0.19, q[1] * y - 0.12, z0 + wd * 0.257)], 0.11, 0.11, 6)
		b.use("iron", Color(0.12, 0.12, 0.12))
		for sd in [-1.0, 1.0]:
			for d in [-1.4, -0.5, 0.5, 1.4]:
				b.tube([Vector3(q[0], q[1] * 0.80, 0), Vector3(q[0] + d, 2.7, sd * 2.55)], 0.014, 0.014, 3)
	b.use("varnish", Color(0.32, 0.22, 0.15))
	b.tube([Vector3(9.8, 3.6, 0), Vector3(14.4, 5.4, 0)], 0.13, 0.06, 8)
	b.use("iron", Color(0.12, 0.12, 0.12))
	b.tube([Vector3(14.2, 5.35, 0), Vector3(7.0, 11.0, 0)], 0.014, 0.014, 3)
	b.tube([Vector3(7.0, 11.4, 0), Vector3(1.0, 14.4, 0)], 0.014, 0.014, 3)
	b.tube([Vector3(1.0, 14.0, 0), Vector3(-5.6, 12.0, 0)], 0.014, 0.014, 3)
	b.use("deck", Color(0.40, 0.30, 0.22))
	b.box(Vector3(-7.6, 3.1, 0), Vector3(3.6, 1.6, 3.2), 0.05)
	k.lantern(Vector3(-10.2, 4.7, 0), 0.12, 0.18, 0.40)
	k.lamp(Vector3(-10.2, 5.0, 0), 1.4, 9.0)
	k.glass(Vector3(-8.6, 2.8, 1.62), Vector3(-7.8, 3.5, 1.62), 1.0, 0.0, 0.0)
	k.glass(Vector3(-7.2, 2.8, 1.62), Vector3(-6.4, 3.5, 1.62), 1.0, 0.0, 0.0)
	_home()

func _boat(x: float, z: float, yaw: float) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, -1.25, z))
	b.use("deck", Color(0.40, 0.46, 0.46))
	for i in 8:
		var t0 := i / 8.0
		var t1 := (i + 1) / 8.0
		var w0 := 0.72 * pow(sin(PI * clampf(t0 * 0.85 + 0.15, 0.0, 1.0)), 0.6)
		var w1 := 0.72 * pow(maxf(0.0, sin(PI * clampf(t1 * 0.85 + 0.15, 0.0, 1.0))), 0.6)
		var x0 := (t0 - 0.5) * 3.8
		var x1 := (t1 - 0.5) * 3.8
		for s in [1.0, -1.0]:
			var p := [Vector3(x0, -0.15, s * w0 * 0.55), Vector3(x1, -0.15, s * w1 * 0.55), Vector3(x1, 0.42 + 0.15 * t1 * t1, s * w1), Vector3(x0, 0.42 + 0.15 * t0 * t0, s * w0)]
			b.quad(p[0], p[1], p[2], p[3])
			b.quad(p[1], p[0], p[3], p[2])
		b.quad(Vector3(x0, -0.02, w0 * 0.6), Vector3(x1, -0.02, w1 * 0.6), Vector3(x1, -0.02, -w1 * 0.6), Vector3(x0, -0.02, -w0 * 0.6))
	b.use("varnish", Color(0.36, 0.25, 0.17))
	for q in [-0.9, 0.2, 1.1]:
		b.box(Vector3(q, 0.26, 0), Vector3(0.24, 0.04, 1.25), 0.008)
	b.tube([Vector3(-1.6, 0.36, 0.2), Vector3(1.4, 0.40, 0.45)], 0.025, 0.025, 6)
	_home()

func _jetty(x0: float, x1: float, out: float) -> void:
	b.use("deck", Color(0.60, 0.56, 0.50))
	_ground("deck", x0, x1, 5.1, 5.1 + out, 0.06, Color(0.62, 0.58, 0.52), 3.0)
	b.quad(Vector3(x0, -0.12, 5.1 + out), Vector3(x1, -0.12, 5.1 + out), Vector3(x1, 0.06, 5.1 + out), Vector3(x0, 0.06, 5.1 + out))
	b.quad(Vector3(x1, -0.12, 5.1 + out), Vector3(x1, -0.12, 5.1), Vector3(x1, 0.06, 5.1), Vector3(x1, 0.06, 5.1 + out))
	b.quad(Vector3(x0, -0.12, 5.1), Vector3(x0, -0.12, 5.1 + out), Vector3(x0, 0.06, 5.1 + out), Vector3(x0, 0.06, 5.1))
	for i in 4:
		for x in [x0 + 0.1, x1 - 0.1]:
			b.use("bark", Color(0.6, 0.6, 0.6))
			b.tube([Vector3(x, -3, 6.0 + i * out / 4.0), Vector3(x, 0.75, 6.0 + i * out / 4.0)], 0.15, 0.13, 8)
	k.lantern(Vector3(x1 - 0.1, 0.75, 5.1 + out - 0.8), 0.10, 0.15, 0.32)
	k.lamp(Vector3(x1 - 0.1, 1.0, 5.1 + out - 0.8), 1.0, 7.0)

# ---------------------------------------------------------------- the night road

## The way to the priest: x along the road; it wanders in z. The ground is a strip of cells that follows it.
func _road_z(x: float) -> float:
	if x < 46.0:
		return 0.0
	var t := x - 46.0
	return smoothstep(0.0, 12.0, t) * (5.2 * sin(t * 0.062) + 1.9 * sin(t * 0.17 + 1.0) - 1.6)

func _hill(x: float, d: float) -> float:                    # height beside the path (d = distance from its middle)
	var away := maxf(0.0, absf(d) - 2.6)
	var level := smoothstep(12.0, 7.5, absf(x - 150.0)) * smoothstep(-1.0, -2.0, d) * smoothstep(-17.0, -13.5, d)      # the old man has dug his yard out of the slope: nothing of it lies against the house
	return (0.32 * away * smoothstep(0.0, 5.0, away) + 0.28 * sin(x * 0.31 + d * 0.4) * smoothstep(0.0, 3.0, away)) * (1.0 - level) - 0.02 * smoothstep(1.4, 2.6, absf(d))

## The height of the ground (turned2_area.gd asks; -99 = look in the list of floors).
func height(x: float, z: float) -> float:
	if a.id == "street" and z > 41.0 and z < 56.0 and Ways.on_bridge(x):
		return Ways.bridge(x, z)
	if a.id != "night_road" or x < 42.0:
		return -99.0
	if absf(x - 91.0) < 3.8:
		return 0.08 + 0.22 * sin(PI * clampf((x - 87.4) / 7.13, 0.0, 1.0))
	return maxf(0.0, _hill(x, z - _road_z(x)))

func _night_road() -> void:
	const GATE := 40.0
	const END := 150.0
	_ground("cobble", -5.0, GATE + 4.0, -3.6, 3.6)
	for s in [-1.0, 1.0]:
		_ground("flagstone", -5.0, GATE - 1.0, minf(s * 3.6, s * 5.6), maxf(s * 3.6, s * 5.6), 0.10, Color(0.85, 0.84, 0.80))
		a.floor_at(-5.0, s * 3.6, GATE - 1.0, s * 6.6, 0.10)
		b.use("ashlar", Color(0.55, 0.55, 0.53))
		for i in 32:
			b.box(Vector3(-5.0 + 1.25 * (i + 0.5), 0.05, s * 3.6), Vector3(1.23, 0.12, 0.2), 0.02)
	_last_houses(-5.0)
	for q in [[3.0, -3.9], [13.0, 3.9], [24.0, -3.9], [35.5, 3.9]]:
		k.gas_lamp(Vector3(q[0], 0.1, q[1]))
	b.prop("Barrel", Vector3(8.8, 0.1, -5.0), 0.3)
	b.prop("Crate_Wooden", Vector3(17.6, 0.1, 4.9), 0.2, 0.9)
	b.prop("Bucket_Wooden_1", Vector3(27.0, 0.1, -5.0), 0.2)
	b.solid(Vector3(8.8, 0.5, -5.0), Vector3(0.7, 1, 0.7))
	b.solid(Vector3(17.6, 0.5, 4.9), Vector3(0.9, 1, 0.9))
	_litter(-4.0, GATE, -3.4, 3.4, 26)
	_city_gate(GATE)
	# the land outside
	var cell := 2.4
	var nx := int((END + 26.0 - GATE) / cell)
	var pt := func(i: int, j: int) -> Vector3:
		var px := GATE + 1.4 + i * cell
		var d := (j - 11) * (1.3 + 0.16 * absf(j - 11))
		var y := _hill(px, d) * smoothstep(0.0, 9.0, px - GATE) + 0.0
		if absf(px - 91.0) < 4.2:                                # the bed of the stream
			y -= 1.35 * smoothstep(4.2, 1.6, absf(px - 91.0)) * smoothstep(-0.2, 0.6, absf(d) - 0.9)
		return Vector3(px, y, _road_z(px) + d)
	for i in nx:
		for j in 22:
			var d := absf(j + 0.5 - 11.0) * (1.3 + 0.16 * absf(j + 0.5 - 11.0))
			b.use("dirt" if d < 1.9 else ("leaves" if (d < 5.5 or (i + j) % 5 == 0) else "grass"), Color(0.62, 0.58, 0.54) if d < 1.9 else (Color(0.62, 0.56, 0.50) if d < 5.5 else Color(0.55, 0.60, 0.54)))
			b.quad(pt.call(i, j + 1), pt.call(i + 1, j + 1), pt.call(i + 1, j), pt.call(i, j))
	for i in nx / 2:                                              # a floor under her feet and walls of brambles at the sides
		var px := GATE + 1.4 + (i + 0.5) * cell * 2.0
		var zz := _road_z(px)
		var yaw := -atan2(_road_z(px + 2.4) - _road_z(px - 2.4), 4.8)
		for s in [-1.0, 1.0]:
			b.solid(Vector3(px, 1.5, zz + s * 4.6), Vector3(5.4, 4.0, 0.5), yaw)
	_forest(GATE + 6.0, END + 20.0)
	_stream(91.0)
	_shrine(76.0)
	_stones(110.0)
	_branch_tree(120.0)
	_vine_house(END)
	a.spawn("start", -2.0, 0.0, PI * 0.5)
	a.spawn("from_house", END, _road_z(END) - 3.2, 0.0)          # at dusk, out of the old man's door
	a.spot("branch", 120.0, _road_z(120.0) + 0.9, PI * 0.5)
	a.spot("house", END - 7.0, _road_z(END - 7.0), PI * 0.5)
	a.use("priest_door", END, _road_z(END) - 4.4, "enter", 1.3, 1.5, Vector3(END, 1.7, _road_z(END) - 6.0))
	for q in [["walk1", 6.0], ["walk2", 18.0], ["walk3", 28.0], ["gate", 37.0], ["branch", 118.5], ["house", 141.0]]:
		var zz := _road_z(q[1])
		a.trigger(q[0], q[1], zz - 7.0, q[1] + 2.0, zz + 7.0)
	var path := PackedVector3Array()
	for i in 80:
		var px := lerpf(-2.0, END, i / 79.0)
		path.append(Vector3(px, 0, _road_z(px) + (0.7 if px < GATE - 5.0 else 0.0)))
	path.append(Vector3(END + 1.2, 0, _road_z(END) - 3.0))
	a.paths["road"] = path
	a.bounds = AABB(Vector3(-25.5, -3, -14), Vector3(END + 33, 10, 30))
	a.look = {"fog": 0.034, "mist": 0.055, "cover": 0.44, "wet": 0.65, "rain": 0.0, "leaves": 1.2, "wind": 0.9, "fog_night": Color("1b3640"), "exposure": 1.0, "night_exposure": 2.1, "moon": 1.9, "amb_out": 2.3}

## The last street of the city: brick and stone town houses, tall on the city's side, low in front of the gate.
func _last_houses(x0: float) -> void:
	const SOOT := Color("b9ae9b")
	var north := [
		{"w": 7.2, "floors": 3, "layer": "brick_brown", "tint": Color(0.95, 0.88, 0.84), "cols": 3, "door": 0, "hood": "hood", "roof": "mansard", "door_paint": GREEN},
		{"w": 6.4, "floors": 3, "layer": "ashlar", "tint": Color(0.84, 0.83, 0.80), "cols": 2, "door": 1, "hood": "flat", "roof": "parapet", "door_paint": BLACK},
		{"w": 7.8, "floors": 3, "layer": "brick_red", "tint": Color(0.84, 0.76, 0.75), "cols": 3, "door": 2, "hood": "brick", "roof": "mansard", "door_paint": Color("20343a")},
		{"w": 6.8, "floors": 2, "layer": "brick_brown", "cols": 2, "door": 0, "hood": "hood", "roof": "mansard", "door_paint": WINE},
		{"w": 7.4, "floors": 2, "layer": "brick_red", "cols": 3, "door": 2, "hood": "flat", "roof": "gable", "door_paint": GREEN, "shut": Color("223a34")},
		{"w": 7.0, "floors": 2, "layer": "ashlar", "tint": Color(0.88, 0.87, 0.83), "cols": 3, "door": 1, "hood": "pediment", "roof": "parapet", "door_paint": Color("20343a")}]
	var south := [
		{"w": 7.2, "floors": 3, "layer": "ashlar", "tint": Color(0.86, 0.85, 0.82), "cols": 3, "door": 1, "hood": "hood", "roof": "parapet", "door_paint": WINE},
		{"w": 6.4, "floors": 3, "layer": "brick_red", "cols": 2, "door": 0, "hood": "flat", "roof": "mansard", "door_paint": BLACK, "shut": Color("3a2420")},
		{"w": 7.8, "floors": 2, "layer": "brick_brown", "tint": Color(1.05, 0.98, 0.92), "cols": 3, "door": 1, "hood": "brick", "roof": "gable", "door_paint": GREEN},
		{"w": 6.8, "floors": 2, "layer": "ashlar", "tint": Color(0.82, 0.81, 0.78), "cols": 2, "door": 0, "hood": "flat", "roof": "mansard", "door_paint": Color("20343a")},
		{"w": 7.4, "floors": 2, "layer": "brick_red", "tint": Color(0.86, 0.80, 0.78), "cols": 3, "door": 0, "hood": "hood", "roof": "parapet", "door_paint": BLACK},
		{"w": 7.0, "floors": 2, "layer": "brick_brown", "cols": 3, "door": 1, "hood": "flat", "roof": "mansard", "door_paint": WINE}]
	var x := x0
	for i in 6:
		for h in [north[i], south[i]]:
			h.merge({"stone": SOOT, "rise": 0.32, "depth": 8.0})
		k.at(x, 0.1, -5.6)
		k.house(north[i])
		x += north[i].w
		k.at(x, 0.1, 5.6, PI)
		k.house(south[i])
	_home()
	for s in [-1.0, 1.0]:                                      # garden walls from the last houses to the towers
		var ends := [Vector2(x, s * 5.5), Vector2(x + 1.7, s * 5.5)]
		b.use("brick_brown", Color(0.85, 0.80, 0.78))
		b.wall(ends[0] if s < 0.0 else ends[1], ends[1] if s < 0.0 else ends[0], 0.0, 2.5)
		b.use("ashlar", SOOT)
		b.box(Vector3(x + 0.85, 2.55, s * 5.6), Vector3(1.7, 0.12, 0.40), 0.02)
		b.solid(Vector3(x + 0.85, 1.3, s * 5.7), Vector3(1.7, 2.6, 0.4))
	_arch(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, 0, 6.0)), "", false)        # the way she came, from the harbor
	_iron_gate("woods", Vector3(x0 - 0.35, 0, 0), 2.0, -PI * 0.5)
	Ways.draw_link(b, k, Ways.WOODS, "night_road", false)
	a.use("woods_gate", x0 + 0.8, 0.0, "look", 1.6, 1.5, Vector3(x0 - 0.35, 1.5, 0.0))
	a.spot("woods_mid", x0 - 10.0, 6.5, 0.0)
	k.rng.state = FOREST_SEED

func _city_gate(x: float) -> void:                              # two towers, a pointed arch, plain dark-red banners
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, 0, -9.0))
	var st := Color(0.66, 0.68, 0.70)
	b.use("rubble", st)
	b.wall(Vector2(0, 0), Vector2(18.0, 0), 0, 8.4, [[7.0, 11.0, 0.0, 4.6]], 1.4)
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x + 1.4, 0, 9.0))
	b.wall(Vector2(0, 0), Vector2(18.0, 0), 0, 8.4, [[7.0, 11.0, 0.0, 4.6]], 0.0)
	_home()
	b.quad(Vector3(x, 8.4, 9), Vector3(x + 1.4, 8.4, 9), Vector3(x + 1.4, 8.4, -9), Vector3(x, 8.4, -9))
	for s in [-1.0, 1.0]:
		b.use("rubble", st)
		b.lathe(Vector3(x + 0.7, 0, s * 4.1), [Vector2(1.95, 0), Vector2(1.80, 0.5), Vector2(1.70, 9.6), Vector2(2.0, 10.3), Vector2(2.0, 11.3), Vector2(1.7, 11.3), Vector2(1.7, 10.6), Vector2(0, 10.6)], 18)
		b.use("ashlar", st.lightened(0.08))
		for i in 9:
			var t := TAU * i / 9.0
			b.box(Vector3(x + 0.7 + cos(t) * 1.85, 11.65, s * 4.1 + sin(t) * 1.85), Vector3(0.6, 0.75, 0.40), 0.04, Basis(Vector3.UP, -t + PI * 0.5))
		b.solid(Vector3(x + 0.7, 3, s * 5.4), Vector3(3.6, 6, 6.2))
		for f in [-1.0, 1.0]:                                      # torches and banners on both faces
			k.glass(Vector3(x + 0.7 + f * 1.74, 6.4, s * 4.1 + f * 0.18), Vector3(x + 0.7 + f * 1.74, 7.6, s * 4.1 - f * 0.18), 1.0, 0.0, 0.0)
			b.use("cloth", Color(0.20, 0.035, 0.04))
			var bx: float = x + 0.7 + f * 1.90
			for i in 6:
				var z0: float = s * 4.1 - 0.55 + i * 0.183
				var dz := 0.183
				var bx0 := bx + 0.05 * sin(i * 1.5)
				var bx1 := bx + 0.05 * sin((i + 1) * 1.5)
				var lo := 2.9 + 0.35 * absf(i - 2.5) / 2.5
				var lo1 := 2.9 + 0.35 * absf(i + 1 - 2.5) / 2.5
				b.quad(Vector3(bx0, lo, z0), Vector3(bx1, lo1, z0 + dz), Vector3(bx1, 6.1, z0 + dz), Vector3(bx0, 6.1, z0))
				b.quad(Vector3(bx1, lo1, z0 + dz), Vector3(bx0, lo, z0), Vector3(bx0, 6.1, z0), Vector3(bx1, 6.1, z0 + dz))
			b.use("iron", IRON)
			b.tube([Vector3(x + 0.7 + f * 1.45, 2.2, s * 2.55), Vector3(x + 0.7 + f * 1.75, 2.5, s * 2.45)], 0.03, 0.045, 7)
			k.flame(Vector3(x + 0.7 + f * 1.78, 2.5, s * 2.44), 0.42)
			k.lamp(Vector3(x + 0.7 + f * 1.9, 2.8, s * 2.35), 1.3, 8.0, Color("ff9440"), "fire")
	b.use("ashlar", st.lightened(0.1))
	for f in [-0.03, 1.43]:
		for i in 13:
			var t := PI * i / 12.0
			b.box(Vector3(x + f, 3.0 + sin(t) * 2.1, cos(t) * 2.15), Vector3(0.18, 0.55, 0.50), 0.03, Basis(Vector3(1, 0, 0), -t + PI * 0.5))
	b.use("iron", Color(0.30, 0.31, 0.33))                           # the portcullis, drawn up
	for i in 11:
		b.box(Vector3(x + 0.7, 4.6, -1.9 + i * 0.38), Vector3(0.07, 1.3, 0.07))
		b.lathe(Vector3(x + 0.7, 3.95, -1.9 + i * 0.38), [Vector2(0.0, -0.22), Vector2(0.045, 0)], 5)
	for y in [4.2, 4.7]:
		b.box(Vector3(x + 0.7, y, 0), Vector3(0.05, 0.07, 4.0))
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x + 1.42, 0, 9.0))
	k.ivy(0.5, 5.0, 0.2, 6.5, 0.02, 0.6)
	k.ivy(13.0, 17.5, 0.2, 7.5, 0.02, 0.6)
	_home()

func _forest(x0: float, x1: float) -> void:
	var n := 0
	var x := x0
	while x < x1:
		for s in [-1.0, 1.0]:
			for ring in 3:
				var px: float = x + k.rng.randf_range(-1.6, 1.6)
				var d: float = s * ([5.2, 8.6, 13.0][ring] + k.rng.randf_range(-0.9, 1.6))
				if absf(px - 91.0) < 3.4 and ring < 2:
					continue
				if px > 142.0 and px < 160.0 and s < 0.0 and ring < 2:
					continue
				var y := _hill(px, d)
				var h: float = k.rng.randf_range(7.5, 12.5)
				var bare: float = 0.0 if k.rng.randf() < 0.38 else k.rng.randf_range(0.5, 1.0)
				k.tree(Vector3(px, y - 0.1, _road_z(px) + d), h, bare, Color(0.62, 0.66, 0.62), false, 1 if ring == 0 else 0)
				n += 1
			for i in 5:                                               # what grows by the path
				var gx: float = x + k.rng.randf_range(-2.2, 2.2)
				var gd: float = s * k.rng.randf_range(2.2, 6.5)
				if absf(gx - 91.0) < 2.4:
					continue
				var p := Vector3(gx, _hill(gx, gd) - 0.04, _road_z(gx) + gd)
				match i:
					0, 1:
						k.grass(p, k.rng.randf_range(0.5, 1.0), 4, Color(0.62, 0.72, 0.62))
					2, 3:
						k.grass(p, k.rng.randf_range(0.4, 0.8), 3, Color(0.62, 0.66, 0.58))
					4:
						if k.rng.randf() < 0.5:
							k.leaf_ball(p + Vector3(0, 0.35, 0), 0.6, 10, 1, Color(0.50, 0.58, 0.48), 0.32)
						else:
							b.use("rubble", Color(0.75, 0.78, 0.76), 0.6)
							var r: float = k.rng.randf_range(0.25, 0.6)
							b.lathe(p - Vector3(0, 0.1, 0), [Vector2(r, 0), Vector2(r * 1.08, r * 0.35), Vector2(r * 0.7, r * 0.8), Vector2(0, r * 0.95)], 7, Basis(Vector3.UP, k.rng.randf() * 6.0))
		_litter_path(x)
		x += 4.3

func _litter_path(x: float) -> void:
	for i in 3:
		var px: float = x + k.rng.randf_range(-2.0, 2.0)
		k.fallen(Vector3(px, 0.0, _road_z(px) + k.rng.randf_range(-1.8, 1.8)), k.rng.randf_range(0.6, 1.1))

func _stream(x: float) -> void:
	b.mat = "water"
	b.tint(Color.WHITE)
	var z := _road_z(x)
	for j in 10:
		var z0 := z - 25.0 + j * 5.0
		b.quad(Vector3(x - 3.2, -0.72, z0 + 5.0), Vector3(x + 3.2, -0.72, z0 + 5.0), Vector3(x + 3.2, -0.72, z0), Vector3(x - 3.2, -0.72, z0))
	b.mat = "s"
	# the wooden bridge
	b.use("deck", Color(0.62, 0.54, 0.46))
	for i in 24:                                                       # it bends with the road
		var px := x - 3.6 + i * 0.31
		var y := 0.05 + 0.22 * sin(PI * i / 23.0)
		var bend := atan2(_road_z(px - 0.3) - _road_z(px + 0.3), 0.6)
		b.box(Vector3(px, y, _road_z(px)), Vector3(0.30 / cos(bend) * 0.94, 0.06, 2.5), 0.008, Basis(Vector3.UP, bend + 0.02 * sin(i * 2.3)))
		if i % 3 == 1:
			b.solid(Vector3(px, 0.0, _road_z(px)), Vector3(1.0 / cos(bend), 0.25, 2.6), bend)
	for s in [-1.0, 1.0]:
		b.use("bark", Color(0.8, 0.75, 0.7))
		var rail: Array = []
		for i in 5:
			var px := x - 3.4 + i * 1.7
			var y := 0.05 + 0.22 * sin(PI * i / 4.0)
			var bend := atan2(_road_z(px - 0.3) - _road_z(px + 0.3), 0.6)
			var at: Vector3 = Vector3(px, 0, _road_z(px)) + Vector3(sin(bend), 0, cos(bend)) * s * 1.22
			b.tube([at + Vector3(0, y - 0.4, 0), at + Vector3(0, y + 0.95, 0)], 0.055, 0.045, 7)
			rail.append(at + Vector3(0, y + 0.92, 0))
			if i > 0:
				var a0: Vector3 = rail[i - 1]
				var way: Vector3 = rail[i] - a0
				b.solid((a0 + (rail[i] as Vector3)) * 0.5 - Vector3(0, 0.15, 0), Vector3(Vector2(way.x, way.z).length() + 0.1, 1.6, 0.12), atan2(-way.z, way.x))
		b.tube(rail, 0.045, 0.045, 7)

func _shrine(x: float) -> void:
	var z := _road_z(x) - 3.1
	b.use("rubble", Color(0.85, 0.87, 0.86), 0.7)
	b.box(Vector3(x, 0.55, z), Vector3(0.85, 1.2, 0.65), 0.05)
	b.use("ashlar", Color(0.75, 0.76, 0.74))
	b.box(Vector3(x, 1.22, z), Vector3(1.05, 0.14, 0.85), 0.03)
	for s in [-1.0, 1.0]:
		b.box(Vector3(x + s * 0.36, 1.62, z), Vector3(0.12, 0.70, 0.60), 0.02)
	b.box(Vector3(x, 1.62, z - 0.26), Vector3(0.62, 0.70, 0.08), 0.01)
	b.use("slate")
	b.quad(Vector3(x - 0.62, 1.92, z + 0.45), Vector3(x, 2.42, z + 0.45), Vector3(x, 2.42, z - 0.45), Vector3(x - 0.62, 1.92, z - 0.45))
	b.quad(Vector3(x, 2.42, z + 0.45), Vector3(x + 0.62, 1.92, z + 0.45), Vector3(x + 0.62, 1.92, z - 0.45), Vector3(x, 2.42, z - 0.45))
	b.use("ashlar", Color(0.75, 0.76, 0.74))
	b.poly([Vector3(x - 0.45, 1.96, z + 0.32), Vector3(x + 0.45, 1.96, z + 0.32), Vector3(x, 2.33, z + 0.32)])
	for q in [[-0.14, 0.16], [0.02, 0.22], [0.16, 0.11]]:
		b.use("sack", Color(1.3, 1.2, 0.95))
		b.lathe(Vector3(x + q[0], 1.29, z + 0.10), [Vector2(0.035, 0), Vector2(0.032, q[1]), Vector2(0, q[1] + 0.005)], 8)
		k.flame(Vector3(x + q[0], 1.29 + q[1], z + 0.10), 0.07)
	k.lamp(Vector3(x, 1.65, z + 0.45), 0.8, 5.5, Color("ffa54e"), "candle")
	b.solid(Vector3(x, 1, z), Vector3(1.0, 2, 0.8))
	k.ivy(x - 0.42, x + 0.42, 0.1, 1.1, z + 0.33, 1.2)

func _stones(x: float) -> void:
	var z := _road_z(x) + 6.2
	for i in 7:
		var t := TAU * i / 7.0 + 0.3
		var p := Vector3(x + cos(t) * 3.4, 0, z + sin(t) * 2.9)
		p.y = _hill(p.x, p.z - _road_z(p.x)) - 0.3
		var h: float = k.rng.randf_range(1.5, 2.7)
		b.use("rubble", Color(0.80, 0.84, 0.82), 1.6)
		b.box(p + Vector3(0, h * 0.5, 0), Vector3(0.75, h, 0.42), 0.14, Basis(Vector3.UP, -t) * Basis(Vector3(0, 0, 1), k.rng.randf_range(-0.12, 0.12)))

## The branch over the path that will cut the shopkeeper's arm.
func _branch_tree(x: float) -> void:
	var z := _road_z(x) - 3.6
	var y := _hill(x, -3.6)
	k.tree(Vector3(x, y - 0.1, z), 10.0, 0.0, Color.WHITE, false, 2)
	b.use("bark", Color(0.95, 0.9, 0.86))
	b.tube([Vector3(x, y + 1.9, z), Vector3(x + 0.1, 1.95, z + 1.4), Vector3(x - 0.1, 1.72, z + 2.8), Vector3(x + 0.15, 1.55, z + 4.0)], 0.12, 0.025, 7)
	for q in [[1.6, 0.5, 0.35], [2.4, -0.45, 0.3], [3.1, 0.35, -0.3], [3.6, -0.3, 0.2]]:
		b.tube([Vector3(x, 1.80 - q[0] * 0.06, z + q[0]), Vector3(x + q[1], 1.75 + q[2], z + q[0] + 0.5)], 0.03, 0.006, 5)
	for i in 4:
		k.card(Vector3(x + 0.2 * (i % 2), 1.75, z + 1.6 + i * 0.7), Vector3(0.45, 0.1, 0), Vector3(0, 0.1, 0.45), 2, Color(0.9, 0.9, 0.9), 0.5)

func _vine_house(x: float) -> void:                              # a small stone house, buried in vines, a dim light in the window
	var z := _road_z(x) - 6.0
	b.use("dirt", Color(0.62, 0.58, 0.54))
	b.quad(Vector3(x - 1.2, 0.012, z + 6.2), Vector3(x + 1.6, 0.012, z + 6.2), Vector3(x + 0.8, 0.012, z), Vector3(x - 0.8, 0.012, z))
	k.at(x - 3.6, 0, z)
	var w := 7.6
	b.use("rubble", Color(0.95, 0.94, 0.90))
	b.wall(Vector2(0, 0), Vector2(w, 0), 0, 2.9, [[3.05, 4.15, 0, 2.15], [0.9, 2.1, 0.95, 2.0], [5.3, 6.5, 0.95, 2.0]], 0.35)
	b.wall(Vector2(w, 0), Vector2(w, -5.5), 0, 2.9)
	b.wall(Vector2(0, -5.5), Vector2(0, 0), 0, 2.9)
	b.poly([Vector3(w, 2.9, 0), Vector3(w, 2.9, -5.5), Vector3(w, 5.6, -2.75)])
	b.poly([Vector3(0, 2.9, -5.5), Vector3(0, 2.9, 0), Vector3(0, 5.6, -2.75)])
	b.use("slate", Color(0.75, 0.82, 0.74))
	b.quad(Vector3(-0.35, 2.60, 0.42), Vector3(w + 0.35, 2.60, 0.42), Vector3(w + 0.35, 5.75, -2.75), Vector3(-0.35, 5.75, -2.75))
	b.quad(Vector3(w + 0.35, 2.60, -5.92), Vector3(-0.35, 2.60, -5.92), Vector3(-0.35, 5.75, -2.75), Vector3(w + 0.35, 5.75, -2.75))
	var leaf: Array = a.single("vine_door", b.xf * Vector3(3.6, 0, 0))        # (gone when it opens: turned2_act2.gd)
	leaf[1].door(0, 0, 1.10, 2.15, Color("2c2018"), -0.30, false)
	leaf[0].solid(Vector3(0, 1.1, -0.2), Vector3(1.1, 2.2, 0.12))
	b.use("limewash", Color(0.62, 0.52, 0.40))                                # what one sees of the room behind it
	b.quad(Vector3(2.7, 0, -1.7), Vector3(4.5, 0, -1.7), Vector3(4.5, 2.3, -1.7), Vector3(2.7, 2.3, -1.7))
	b.quad(Vector3(2.7, 0, -0.34), Vector3(2.7, 0, -1.7), Vector3(2.7, 2.3, -1.7), Vector3(2.7, 2.3, -0.34))
	b.quad(Vector3(4.5, 0, -1.7), Vector3(4.5, 0, -0.34), Vector3(4.5, 2.3, -0.34), Vector3(4.5, 2.3, -1.7))
	b.use("deck", Color(0.40, 0.32, 0.25))
	b.quad(Vector3(2.7, 2.3, -1.7), Vector3(4.5, 2.3, -1.7), Vector3(4.5, 2.3, -0.34), Vector3(2.7, 2.3, -0.34))
	b.use("floor", Color(0.60, 0.50, 0.42))
	b.quad(Vector3(2.7, 0.01, 0.0), Vector3(4.5, 0.01, 0.0), Vector3(4.5, 0.01, -1.7), Vector3(2.7, 0.01, -1.7))
	k.shelves(Vector3(3.6, 0, -1.69), 0.0, 1.7, 2.2, "books", 7, Color(0.22, 0.135, 0.09), 0.26)
	a.spots["vine_doorway"] = [b.xf * Vector3(3.6, 0.02, -0.55), 0.0]
	k.sash(1.5, 0.95, 1.2, 1.05, Color(0.34, 0.26, 0.20), -0.25, 3, false)
	k.glass(Vector3(0.95, 1.0, -0.24), Vector3(2.05, 1.95, -0.24), 1.0, 0.5, 1.0)
	k.sash(5.9, 0.95, 1.2, 1.05, Color(0.34, 0.26, 0.20), -0.25, 3, false)
	k.glass(Vector3(5.35, 1.0, -0.24), Vector3(6.45, 1.95, -0.24), 0.0, 0.9, 0.0)
	k.lamp(Vector3(1.5, 1.5, 0.6), 1.1, 6.0, Color("ffab55"), "oil")
	b.use("rubble", Color(0.85, 0.85, 0.82))
	b.box(Vector3(6.6, 5.4, -2.75), Vector3(0.9, 2.6, 0.9), 0.05)
	k.smoke.append(b.xf * Vector3(6.6, 6.9, -2.75))
	k.ivy(0.0, 2.9, 0.0, 3.0, 0.02, 1.5)
	k.ivy(4.3, 7.6, 0.0, 3.0, 0.02, 1.5)
	k.ivy(2.6, 4.7, 2.15, 3.0, 0.02, 2.0)
	for i in 60:                                                    # and over the roof
		var u: float = k.rng.randf()
		var v: float = pow(k.rng.randf(), 1.4) * 0.8
		var p := Vector3(u * w, lerpf(2.7, 5.7, v), lerpf(0.42, -2.75, v) + 0.08)
		var s: float = k.rng.randf_range(0.24, 0.4)
		k.card(p, Vector3(s, 0, 0).rotated(Vector3(0, 0, 1), k.rng.randf() * 6.0), Vector3(0, 0.7 * s, -0.7 * s), 1, Color(0.8, 0.86, 0.76), 0.3)
	b.solid(Vector3(1.525, 2, -2.75), Vector3(3.05, 4, 5.5))
	b.solid(Vector3(5.875, 2, -2.75), Vector3(3.45, 4, 5.5))
	b.solid(Vector3(3.6, 2, -3.6), Vector3(1.1, 4, 3.8))
	b.solid(Vector3(3.6, 3.1, -0.85), Vector3(1.1, 1.9, 1.7))
	b.use("rubble", Color(0.85, 0.85, 0.82))                          # a low garden wall
	for s in [-1.0, 1.0]:
		b.box(Vector3(3.6 + s * 3.6, 0.4, 3.0), Vector3(4.2, 0.9, 0.4), 0.06)
		b.solid(Vector3(3.6 + s * 3.6, 0.6, 3.0), Vector3(4.2, 1.4, 0.4))
	_home()
	b.solid(Vector3(x + 9.0, 1.5, _road_z(x + 9.0)), Vector3(0.4, 4, 12))
	for i in 14:
		k.grass(Vector3(x - 3.4 + k.rng.randf() * 7.2, 0.0, z + 0.3 + k.rng.randf() * 0.7), k.rng.randf_range(0.5, 0.9), 4 if i % 2 else 3, Color(0.7, 0.8, 0.68))

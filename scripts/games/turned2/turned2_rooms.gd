extends RefCounted

## Turned (3D): the insides. Her house ("house": upstairs at 0, the ground floor at LOW under it, one place), The Crooked Lantern
## ("bar"), the cigar shop with its storeroom ("cigar_shop") and the bakery ("bakery").
## The plans follow the owner's paintings of the original (games/turned/art/scenes): the same furniture in
## the same rooms, at real sizes. x runs east, z runs south (towards the street), metres.

const Area = preload("res://scripts/games/turned2/turned2_area.gd")

const WALNUT := Color(0.33, 0.20, 0.125)
const DARKWOOD := Color(0.22, 0.135, 0.09)
const BRASS := Color(2.4, 1.75, 0.8)
const POT := Color(0.36, 0.44, 0.44)
const IRON := Color(0.42, 0.44, 0.46)
const YAW := {"n": 0.0, "e": -PI * 0.5, "s": PI, "w": PI * 0.5}

var a: Area
var b
var k

func plan(area: Area, id: String) -> void:
	a = area
	a.indoor = true
	a.start(id, hash(id))
	b = a.b
	k = a.k
	b.cell = 7.0
	call("_" + id)

# ---------------------------------------------------------------- a room and what is in its walls

## r = [x0, z0, x1, z1]; feats: [{"s": wall, "u": middle along the wall from its start, "w", "h", "y", "k": "window" / "door" / "open" / "fire"}]
func _room(r: Array, h: float, feats: Array, o: Dictionary) -> void:
	var holes := {}
	for f in feats:
		var y: float = f.get("y", 0.0)
		if not holes.has(f.s):
			holes[f.s] = []
		holes[f.s].append([f.u - f.w * 0.5, f.u + f.w * 0.5, y, y + f.h])
	k.room(r[0], r[1], r[2], r[3], 0.0, h, holes, o)
	var wood: Color = o.get("wood", WALNUT)
	for f in feats:
		var p := _on(r, f.s, f.u, f.get("y", 0.0))
		var yaw: float = YAW[f.s]
		match f.k:
			"window":
				# the sky's light that a window lets in (no bounced light is computed on phones)
				k.lamps.append({"pos": b.xf * (p + Basis(Vector3.UP, yaw) * Vector3(0, f.h * 0.55, 0.75)), "color": Color("bccbd2"),
					"energy": 0.95 * f.w * f.h * (0.5 + 0.5 * f.get("open", 0.75)), "range": 7.5, "kind": "day", "shadow": false, "halo": false, "fog": 0.4})
				k.casing(p, f.w, f.h, yaw, wood, true)
				var keep: Transform3D = b.xf
				b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
				k.sash(0, 0, f.w, f.h, f.get("paint", Color("cfc4aa")), -0.09, 2, false)
				b.solid(Vector3(0, f.h * 0.5, -0.12), Vector3(f.w, f.h, 0.12))
				if f.has("lace"):
					_lace(f.w, f.h)
				b.xf = keep
				if f.has("drapes"):
					k.drapes(p, f.w, f.h, yaw, f.drapes, f.get("open", 0.75))
			"door":
				k.casing(p, f.w, f.h, yaw, wood)
				if f.has("open"):
					k.room_door(p, f.w, f.h, yaw, wood.lightened(0.05), f.open, f.get("hinge", -1.0))
				else:
					k.room_door(p, f.w, f.h, yaw, wood.lightened(0.05))
				_threshold(p, f.w, yaw, wood)
			"open":
				k.casing(p, f.w, f.h, yaw, wood)
				_threshold(p, f.w, yaw, wood)
			"front":
				k.casing(p, f.w, f.h, yaw, wood)
				if f.has("loose"):                                          # the door is a piece of its own (her house: it opens)
					b.solid(p + Basis(Vector3.UP, yaw) * Vector3(0, f.h * 0.5, -0.1), Vector3(f.w, f.h, 0.15) if absf(cos(yaw)) > 0.5 else Vector3(0.15, f.h, f.w))
					_threshold(p, f.w, yaw, wood)
					continue
				var keep2: Transform3D = b.xf
				b.xf = keep2 * Transform3D(Basis(Vector3.UP, yaw), p)
				k.door(0, 0, f.w, f.h, f.get("paint", Color("3a1416")), -0.10)
				b.solid(Vector3(0, f.h * 0.5, -0.1), Vector3(f.w, f.h, 0.15))
				b.use("iron", BRASS)
				b.box(Vector3(-f.w * 0.36, 1.32, -0.03), Vector3(0.10, 0.05, 0.05), 0.01)
				b.xf = keep2

func _threshold(p: Vector3, w: float, yaw: float, wood: Color) -> void:
	b.use("varnish", wood)
	b.box(p + Basis(Vector3.UP, yaw) * Vector3(0, -0.02, -0.14), Vector3(w + 0.02, 0.06, 0.30), 0.0, Basis(Vector3.UP, yaw))

func _on(r: Array, s: String, u: float, y: float) -> Vector3:
	match s:
		"n":
			return Vector3(r[0] + u, y, r[1])
		"e":
			return Vector3(r[2], y, r[1] + u)
		"s":
			return Vector3(r[2] - u, y, r[3])
	return Vector3(r[0], y, r[3] - u)

func _lace(w: float, h: float) -> void:
	b.use("cloth", Color(0.95, 0.92, 0.84))
	var n := 13
	for i in n:
		if i % 2 == 1:
			continue
		var x := -w * 0.5 + w * (i + 0.5) / n
		b.quad(Vector3(x - w / n * 0.5, 0.0, 0.0), Vector3(x + w / n * 0.5, 0.0, 0.015), Vector3(x + w / n * 0.5, h * 0.5, 0.015), Vector3(x - w / n * 0.5, h * 0.5, 0.0))
	b.use("iron", BRASS)
	b.tube([Vector3(-w * 0.5, h * 0.5, 0.01), Vector3(w * 0.5, h * 0.5, 0.01)], 0.006, 0.006, 5)

## What stands across the street: real house fronts, seen through the windows. drop = how high up we are.
func _outlook(x: float, z: float, drop: float, near: bool = false) -> void:
	var keep: Transform3D = b.xf
	var w := b.wet as float
	b.wet = 0.6
	var tones := [["brick_red", "hood"], ["brick_brown", "flat"], ["ashlar", "pediment"]]
	for i in 3:
		b.xf = Transform3D(Basis(Vector3.UP, PI), Vector3(x + 13.5 - i * 9.0, -drop, z + 11.4))
		k.house({"w": 9.0, "floors": 3, "layer": tones[i][0], "hood": tones[i][1], "door": 1, "depth": 4.0, "roof": "parapet", "lit": 0.6})
	b.xf = keep
	b.use("cobble")
	b.quad(Vector3(x - 14, -drop, z + 9.2), Vector3(x + 14, -drop, z + 9.2), Vector3(x + 14, -drop, z + 1.6), Vector3(x - 14, -drop, z + 1.6))
	if near:                                                          # seen from the open door too: the pavement over there
		b.use("flagstone", Color(1.05, 1.03, 1.0))
		b.quad(Vector3(x - 14, 0.14 - drop, z + 11.8), Vector3(x + 14, 0.14 - drop, z + 11.8), Vector3(x + 14, 0.14 - drop, z + 9.2), Vector3(x - 14, 0.14 - drop, z + 9.2))
		b.use("ashlar", Color(0.62, 0.63, 0.65))
		b.quad(Vector3(x - 14, 0.14 - drop, z + 9.2), Vector3(x + 14, 0.14 - drop, z + 9.2), Vector3(x + 14, -drop, z + 9.2), Vector3(x - 14, -drop, z + 9.2))
		b.use("flagstone", Color(1.05, 1.03, 1.0))                       # ... and on her side, and what closes the street at both ends
		b.quad(Vector3(x - 14, 0.14 - drop, z + 1.62), Vector3(x + 14, 0.14 - drop, z + 1.62), Vector3(x + 14, 0.14 - drop, z), Vector3(x - 14, 0.14 - drop, z))
		b.use("ashlar", Color(0.62, 0.63, 0.65))
		b.quad(Vector3(x + 14, 0.14 - drop, z + 1.62), Vector3(x - 14, 0.14 - drop, z + 1.62), Vector3(x - 14, -drop, z + 1.62), Vector3(x + 14, -drop, z + 1.62))
		for s in [-1.0, 1.0]:
			b.xf = Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(x + s * 14.0, -drop, z + (0.0 if s > 0.0 else 12.0)))
			k.house({"w": 12.0, "floors": 4, "layer": "brick_brown", "hood": "flat", "door": 1, "depth": 4.0, "roof": "parapet", "lit": 0.45})
		b.xf = keep
	k.gas_lamp(Vector3(x + 2.4, -drop, z + 8.6))
	k.tree(Vector3(x - 5.0, -drop, z + 8.8), 6.0, 0.7, Color.WHITE, false, 1)
	b.solids = b.solids.filter(func(s): return (s[0] as Transform3D).origin.z < z + 0.6)
	b.wet = w

# ---------------------------------------------------------------- pieces of furniture made here

## The bed: carved ends, mattress, pillow and the blanket thrown back on the side she gets out of.
func _bed(x: float, z: float) -> void:
	b.use("varnish", WALNUT)
	for e in [[-1.02, 1.28], [1.02, 0.86]]:
		b.box(Vector3(x + e[0], e[1] * 0.5 + 0.06, z), Vector3(0.07, e[1] - 0.12, 1.30), 0.02)
		for s in [-1.0, 1.0]:
			b.lathe(Vector3(x + e[0], 0, z + s * 0.67), [Vector2(0.045, 0), Vector2(0.05, 0.06), Vector2(0.035, 0.12), Vector2(0.045, 0.3), Vector2(0.045, e[1] - 0.1), Vector2(0.06, e[1] - 0.06), Vector2(0.03, e[1]), Vector2(0.055, e[1] + 0.06), Vector2(0, e[1] + 0.12)], 9)
		b.sweep(Vector3(x + e[0], e[1] - 0.02, z - 0.62), Vector3(x + e[0], e[1] - 0.02, z + 0.62), Vector3(1, 0, 0), [Vector2(-0.05, 0), Vector2(0.05, 0), Vector2(0.03, 0.05), Vector2(-0.03, 0.05)])
	for s in [-1.0, 1.0]:
		b.box(Vector3(x, 0.32, z + s * 0.64), Vector3(2.0, 0.20, 0.05), 0.012)
	b.use("cloth", Color(0.90, 0.85, 0.75))
	b.box(Vector3(x, 0.46, z), Vector3(1.96, 0.24, 1.22), 0.08)
	b.box(Vector3(x - 0.72, 0.63, z), Vector3(0.42, 0.15, 0.78), 0.07, Basis(Vector3(0, 0, 1), 0.22))
	# the blanket: a sheet with folds, thrown back at the south side
	b.use("cloth", Color(0.115, 0.165, 0.26))
	var nx := 15
	var nz := 13
	var pt := func(i: int, j: int) -> Vector3:
		var u := float(i) / (nx - 1)
		var v := float(j) / (nz - 1)
		var px := lerpf(-0.40, 0.95, u) - (1.0 - u) * 0.42 * smoothstep(0.55, 1.0, v) * -1.0
		var pz := lerpf(-0.72, 0.72, v)
		var py := 0.655 + 0.022 * sin(u * 11.0 + v * 5.0) + 0.024 * sin(v * 17.0 - u * 7.0)
		if absf(pz) > 0.56:
			py -= (absf(pz) - 0.56) * 2.2
		py += 0.06 * smoothstep(0.22, 0.0, u) * smoothstep(0.35, 0.8, v)
		return Vector3(x + px, py, z + pz)
	for i in nx - 1:
		for j in nz - 1:
			b.quad(pt.call(i, j + 1), pt.call(i + 1, j + 1), pt.call(i + 1, j), pt.call(i, j))
	b.use("cloth", Color(0.88, 0.83, 0.74))
	for j in nz - 1:
		b.quad(pt.call(0, j + 1) + Vector3(-0.17, 0.0, 0), pt.call(0, j + 1) + Vector3(0.0, 0.02, 0), pt.call(0, j) + Vector3(0.0, 0.02, 0), pt.call(0, j) + Vector3(-0.17, 0.0, 0))
	b.solid(Vector3(x, 0.4, z), Vector3(2.1, 0.8, 1.35))

func _nightstand(x: float, z: float) -> void:
	b.use("varnish", WALNUT)
	b.box(Vector3(x, 0.60, z), Vector3(0.50, 0.035, 0.42), 0.01)
	b.box(Vector3(x, 0.48, z), Vector3(0.44, 0.20, 0.36), 0.008)
	b.box(Vector3(x + 0.225, 0.48, z), Vector3(0.012, 0.13, 0.28), 0.005)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.lathe(Vector3(x + sx * 0.19, 0, z + sz * 0.15), [Vector2(0.014, 0), Vector2(0.024, 0.12), Vector2(0.018, 0.2), Vector2(0.026, 0.38)], 7)
	b.use("iron", BRASS)
	b.lathe(Vector3(x + 0.235, 0.48, z), [Vector2(0.012, 0), Vector2(0.018, 0.02), Vector2(0, 0.03)], 8, Basis(Vector3(0, 0, 1), -PI * 0.5))
	b.solid(Vector3(x, 0.4, z), Vector3(0.5, 0.8, 0.42))

func _wardrobe(x: float, z: float, yaw: float) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	b.use("varnish", WALNUT)
	b.box(Vector3(0, 1.10, 0.28), Vector3(1.30, 2.0, 0.52), 0.015)
	b.box(Vector3(0, 0.07, 0.29), Vector3(1.38, 0.14, 0.58), 0.02)
	b.sweep(Vector3(-0.72, 2.08, 0.54), Vector3(0.72, 2.08, 0.54), Vector3(0, 0, 1), [Vector2(-0.52, 0), Vector2(0.02, 0), Vector2(0.03, 0.05), Vector2(0.10, 0.10), Vector2(0.10, 0.15), Vector2(-0.52, 0.18)])
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 0.31, 1.10, 0.55), Vector3(0.58, 1.80, 0.03), 0.01)
		b.box(Vector3(s * 0.31, 1.48, 0.572), Vector3(0.40, 0.84, 0.022), 0.014)
		b.box(Vector3(s * 0.31, 0.58, 0.572), Vector3(0.40, 0.54, 0.022), 0.014)
	b.use("iron", BRASS)
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 0.055, 1.12, 0.585), Vector3(0.018, 0.14, 0.02), 0.006)
	b.solid(Vector3(0, 1.1, 0.29), Vector3(1.36, 2.2, 0.58))
	b.xf = keep

func _table(x: float, z: float, w: float, d: float, h: float, wood: Color, yaw: float = 0.0, drawers: int = 0) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	b.use("varnish", wood)
	b.box(Vector3(0, h - 0.02, 0), Vector3(w, 0.04, d), 0.012)
	b.box(Vector3(0, h - 0.10, 0), Vector3(w - 0.12, 0.13, d - 0.10), 0.006)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.lathe(Vector3(sx * (w * 0.5 - 0.08), 0, sz * (d * 0.5 - 0.08)), [Vector2(0.020, 0), Vector2(0.032, 0.05), Vector2(0.024, 0.10), Vector2(0.036, 0.35), Vector2(0.030, 0.42), Vector2(0.042, 0.46), Vector2(0.038, h - 0.05)], 8)
	for i in drawers:
		var cx := (i - (drawers - 1) * 0.5) * (w - 0.14) / drawers
		b.box(Vector3(cx, h - 0.10, d * 0.5 - 0.046), Vector3((w - 0.14) / drawers - 0.04, 0.10, 0.014), 0.005)
		b.use("iron", BRASS)
		b.lathe(Vector3(cx, h - 0.10, d * 0.5 - 0.038), [Vector2(0.010, 0), Vector2(0.016, 0.018), Vector2(0, 0.028)], 7, Basis(Vector3(1, 0, 0), PI * 0.5))
		b.use("varnish", wood)
	b.solid(Vector3(0, h * 0.5, 0), Vector3(w, h, d))
	b.xf = keep

func _chair(x: float, z: float, yaw: float, wood: Color = WALNUT, seat: Color = Color(0.26, 0.07, 0.07), solid: bool = true) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	b.use("varnish", wood)
	for s in [-1.0, 1.0]:
		b.lathe(Vector3(s * 0.19, 0, 0.19), [Vector2(0.014, 0), Vector2(0.022, 0.1), Vector2(0.017, 0.18), Vector2(0.024, 0.42)], 7)
		b.tube([Vector3(s * 0.18, 0, -0.22), Vector3(s * 0.18, 0.44, -0.19), Vector3(s * 0.19, 0.75, -0.215), Vector3(s * 0.18, 1.0, -0.27)], 0.018, 0.015, 6)
		b.box(Vector3(s * 0.185, 0.22, 0), Vector3(0.018, 0.022, 0.38))
	b.box(Vector3(0, 0.43, 0), Vector3(0.44, 0.045, 0.43), 0.012)
	for q in [[0.62, -0.203, 0.05], [0.94, -0.258, 0.12]]:
		b.box(Vector3(0, q[0], q[1]), Vector3(0.36, q[2], 0.022), 0.006, Basis(Vector3(1, 0, 0), -0.17))
	for i in 3:
		b.box(Vector3((i - 1) * 0.09, 0.78, -0.23), Vector3(0.022, 0.28, 0.014), 0.004, Basis(Vector3(1, 0, 0), -0.17))
	b.use("cloth", seat)
	b.box(Vector3(0, 0.465, 0.0), Vector3(0.39, 0.05, 0.38), 0.022)
	if solid:
		b.solid(Vector3(0, 0.5, 0), Vector3(0.42, 1.0, 0.44))
	b.xf = keep

## A fireplace on a wall. h / w of the opening; stone or painted wood round it.
func _fireplace(p: Vector3, yaw: float, burning: bool, stone: String = "ashlar", col: Color = Color(0.32, 0.33, 0.34), wide: float = 1.7, tall: float = 3.0) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	var d := 0.42
	b.use(stone, col)
	b.wall(Vector2(-wide * 0.5, d), Vector2(wide * 0.5, d), 0, tall, [[wide * 0.5 - 0.46, wide * 0.5 + 0.46, 0.0, 0.86]], 0.0, 0.7)
	b.wall(Vector2(wide * 0.5, d), Vector2(wide * 0.5, 0), 0, tall)
	b.wall(Vector2(-wide * 0.5, 0), Vector2(-wide * 0.5, d), 0, tall)
	b.use("brick_brown", Color(0.30, 0.27, 0.26))
	b.quad(Vector3(-0.46, 0, 0.04), Vector3(0.46, 0, 0.04), Vector3(0.46, 0.86, 0.04), Vector3(-0.46, 0.86, 0.04))
	b.quad(Vector3(-0.46, 0, d), Vector3(-0.46, 0, 0.04), Vector3(-0.46, 0.86, 0.04), Vector3(-0.46, 0.86, d))
	b.quad(Vector3(0.46, 0, 0.04), Vector3(0.46, 0, d), Vector3(0.46, 0.86, d), Vector3(0.46, 0.86, 0.04))
	b.quad(Vector3(-0.46, 0.86, 0.04), Vector3(0.46, 0.86, 0.04), Vector3(0.46, 0.86, d), Vector3(-0.46, 0.86, d))
	b.use("ashlar", col.lightened(0.18))
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 0.60, 0.50, d + 0.05), Vector3(0.24, 1.0, 0.12), 0.02)
		b.box(Vector3(s * 0.60, 0.09, d + 0.06), Vector3(0.30, 0.18, 0.16), 0.02)
	b.box(Vector3(0, 0.98, d + 0.05), Vector3(1.44, 0.22, 0.12), 0.02)
	b.box(Vector3(0, 1.13, d + 0.09), Vector3(1.72, 0.07, 0.30), 0.02)
	b.use("flagstone", col.lightened(0.05))
	b.box(Vector3(0, 0.025, d + 0.27), Vector3(1.6, 0.05, 0.60), 0.012)
	b.use("iron", IRON)
	for i in 7:
		b.tube([Vector3(-0.27 + i * 0.09, 0.05, d - 0.06), Vector3(-0.27 + i * 0.09, 0.22, d - 0.05)], 0.008, 0.008, 5)
	b.tube([Vector3(-0.30, 0.20, d - 0.05), Vector3(0.30, 0.20, d - 0.05)], 0.009, 0.009, 5)
	k.fire(Vector3(0, 0.02, 0.22), 1.6 if burning else 0.35, not burning)
	b.solid(Vector3(0, tall * 0.5, d * 0.5), Vector3(wide, tall, d + 0.1))
	b.xf = keep

func _frame_clock(x: float, z: float, yaw: float) -> void:      # the tall hall clock, stopped at ten past four
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	var wood := Color(0.34, 0.19, 0.115)
	var dark := DARKWOOD
	var facing := Basis(Vector3(1, 0, 0), PI * 0.5)           # what is turned on a lathe looks into the room
	# the foot: a plinth on four pads, a raised panel, a moulding up to the trunk
	b.use("varnish", dark)
	b.box(Vector3(0, 0.055, 0.175), Vector3(0.60, 0.11, 0.35), 0.018)
	b.use("varnish", wood)
	b.box(Vector3(0, 0.35, 0.165), Vector3(0.53, 0.50, 0.31), 0.012)
	b.box(Vector3(0, 0.35, 0.325), Vector3(0.38, 0.34, 0.026), 0.012)
	b.use("varnish", dark)
	b.box(Vector3(0, 0.35, 0.338), Vector3(0.28, 0.24, 0.016), 0.008)
	b.box(Vector3(0, 0.615, 0.160), Vector3(0.50, 0.035, 0.300), 0.012)
	b.box(Vector3(0, 0.650, 0.152), Vector3(0.445, 0.040, 0.275), 0.014)
	# the trunk: a long door with an open pane, and behind it the pendulum and the two weights
	b.use("varnish", wood)
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 0.190, 1.185, 0.140), Vector3(0.036, 1.04, 0.260), 0.006)
		b.box(Vector3(s * 0.147, 1.185, 0.272), Vector3(0.052, 1.04, 0.030), 0.008)
		b.lathe(Vector3(s * 0.199, 0.70, 0.262), [Vector2(0.020, 0), Vector2(0.020, 0.05), Vector2(0.012, 0.08), Vector2(0.015, 0.45), Vector2(0.012, 0.88), Vector2(0.020, 0.92), Vector2(0.020, 0.97)], 8)
	b.box(Vector3(0, 0.715, 0.272), Vector3(0.25, 0.09, 0.030), 0.008)
	b.box(Vector3(0, 1.665, 0.272), Vector3(0.25, 0.09, 0.030), 0.008)
	for s in [-1.0, 1.0]:                                     # the pane is round at the top
		for i in 4:
			var t := PI * 0.5 * (i + 0.5) / 4.0
			b.box(Vector3(s * (0.121 + 0.018 * cos(t) - 0.018), 1.60 + 0.020 * sin(t) - 0.010 * (3 - i), 0.272), Vector3(0.030 + 0.020 * i, 0.030, 0.026), 0.004)
	b.use("varnish", Color(0.12, 0.07, 0.05))
	b.box(Vector3(0, 1.185, 0.030), Vector3(0.36, 1.04, 0.03))
	b.use("iron", BRASS)
	b.tube([Vector3(0.0, 1.66, 0.165), Vector3(0.0, 0.94, 0.165)], 0.0065, 0.0065, 6)
	b.lathe(Vector3(0, 0.90, 0.150), [Vector2(0.0, -0.016), Vector2(0.070, -0.010), Vector2(0.086, 0.0), Vector2(0.080, 0.012), Vector2(0.052, 0.022), Vector2(0.0, 0.028)], 22, facing)
	for q in [[-0.085, 1.10], [0.085, 1.30]]:
		b.tube([Vector3(q[0], 1.66, 0.11), Vector3(q[0], q[1] + 0.13, 0.11)], 0.003, 0.003, 4)
		b.lathe(Vector3(q[0], q[1] - 0.12, 0.11), [Vector2(0.0, 0), Vector2(0.032, 0.008), Vector2(0.035, 0.02), Vector2(0.035, 0.21), Vector2(0.032, 0.225), Vector2(0.008, 0.235), Vector2(0.006, 0.26)], 12)
	b.box(Vector3(0.147, 1.20, 0.292), Vector3(0.020, 0.060, 0.008), 0.003)      # its keyhole
	# the hood: mouldings, a case with an arched face between two columns
	b.use("varnish", dark)
	b.box(Vector3(0, 1.728, 0.160), Vector3(0.47, 0.040, 0.300), 0.012)
	b.box(Vector3(0, 1.770, 0.168), Vector3(0.56, 0.046, 0.340), 0.016)
	b.use("varnish", wood)
	b.box(Vector3(0, 2.085, 0.145), Vector3(0.50, 0.590, 0.270), 0.010)
	for s in [-1.0, 1.0]:
		b.use("varnish", dark)
		b.lathe(Vector3(s * 0.238, 1.793, 0.305), [Vector2(0.026, 0), Vector2(0.026, 0.03), Vector2(0.017, 0.05), Vector2(0.019, 0.26), Vector2(0.015, 0.50), Vector2(0.024, 0.53), Vector2(0.026, 0.56)], 10)
		b.use("iron", BRASS)
		for y in [1.826, 2.308]:
			b.lathe(Vector3(s * 0.238, y, 0.305), [Vector2(0.022, 0), Vector2(0.026, 0.008), Vector2(0.022, 0.016)], 10)
	const FY := 2.005                                          # the middle of the face
	b.use("iron", Color(1.75, 1.28, 0.60))
	b.box(Vector3(0, FY, 0.283), Vector3(0.400, 0.400, 0.008), 0.0)
	b.lathe(Vector3(0, 2.165, 0.279), [Vector2(0.165, 0), Vector2(0.165, 0.008), Vector2(0, 0.0081)], 26, facing)
	b.use("cloth", Color(0.10, 0.15, 0.24))                   # the sky over it, with the moon that once went round
	b.lathe(Vector3(0, 2.205, 0.286), [Vector2(0.105, 0), Vector2(0.105, 0.002), Vector2(0, 0.0021)], 22, facing)
	b.use("porcelain", Color(0.95, 0.90, 0.74))
	b.lathe(Vector3(0.012, 2.243, 0.288), [Vector2(0.036, 0), Vector2(0.034, 0.003), Vector2(0, 0.006)], 16, facing)
	for q in [[-0.062, 2.232], [-0.040, 2.272], [0.070, 2.226], [0.058, 2.276]]:
		b.lathe(Vector3(q[0], q[1], 0.288), [Vector2(0.0042, 0), Vector2(0, 0.002)], 5, facing)
	b.lathe(Vector3(0, FY, 0.288), [Vector2(0.176, 0), Vector2(0.174, 0.003), Vector2(0, 0.0032)], 32, facing)
	b.use("iron", BRASS)
	b.lathe(Vector3(0, FY, 0.287), [Vector2(0.176, 0), Vector2(0.190, 0.0), Vector2(0.187, 0.012), Vector2(0.176, 0.007)], 32, facing)
	for s in [-1.0, 1.0]:                                     # cast corners
		for t in [-1.0, 1.0]:
			b.lathe(Vector3(s * 0.172, FY + t * 0.172, 0.287), [Vector2(0.022, 0), Vector2(0.014, 0.006), Vector2(0, 0.010)], 8, facing)
	b.use("iron", Color(0.10, 0.10, 0.11))
	const STROKES := ["I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]
	for i in 12:
		var t := TAU * (i + 1) / 12.0
		var turn := Basis(Vector3(0, 0, 1), -t)
		var at := Vector3(sin(t) * 0.140, FY + cos(t) * 0.140, 0.2925)
		var wide := 0.0
		for c in STROKES[i]:
			wide += 0.0085 if c == "I" else 0.0185
		var off := -wide * 0.5
		for c in STROKES[i]:
			if c == "I":
				b.box(at + turn * Vector3(off + 0.00425, 0, 0), Vector3(0.0042, 0.036, 0.0016), 0.0, turn)
				off += 0.0085
			else:
				for s in [-1.0, 1.0]:
					var lean: float = s * (0.20 if c == "V" else 0.38)
					b.box(at + turn * Vector3(off + 0.00925 + (s * 0.0038 if c == "V" else 0.0), 0, 0), Vector3(0.0048 if s < 0.0 else 0.0028, 0.037, 0.0016), 0.0, turn * Basis(Vector3(0, 0, 1), -lean))
				off += 0.0185
	for i in 60:
		if i % 5:
			var t := TAU * i / 60.0
			b.box(Vector3(sin(t) * 0.167, FY + cos(t) * 0.167, 0.2922), Vector3(0.0018, 0.006, 0.0012), 0.0, Basis(Vector3(0, 0, 1), -t))
	for q in [[TAU * (4.0 + 10.0 / 60.0) / 12.0, 0.092, 0.011, 0.018], [TAU * 10.0 / 60.0, 0.142, 0.0065, 0.011]]:      # two blued hands, each with its leaf
		var turn := Basis(Vector3(0, 0, 1), -q[0])
		var dir := Vector3(sin(q[0]), cos(q[0]), 0)
		var mid := Vector3(0, FY, 0.2975)
		b.box(mid + dir * (q[1] * 0.5 - 0.012), Vector3(q[2] * 0.62, q[1] + 0.024, 0.0022), 0.0, turn)
		b.box(mid + dir * q[1] * 0.68, Vector3(q[3], q[3], 0.0024), 0.0, turn * Basis(Vector3(0, 0, 1), PI * 0.25))
	b.lathe(Vector3(0, FY, 0.2955), [Vector2(0.012, 0), Vector2(0.010, 0.006), Vector2(0, 0.008)], 10, facing)
	# the cornice, two swan necks, and brass on the three points
	b.use("varnish", dark)
	b.sweep(Vector3(-0.27, 2.370, 0.285), Vector3(0.27, 2.370, 0.285), Vector3(0, 0, 1), [Vector2(-0.285, 0), Vector2(0.01, 0), Vector2(0.03, 0.02), Vector2(0.055, 0.05), Vector2(0.055, 0.075), Vector2(-0.285, 0.085)])
	b.use("varnish", wood)
	b.box(Vector3(0, 2.50, 0.255), Vector3(0.40, 0.10, 0.040), 0.006)
	b.box(Vector3(0, 2.56, 0.255), Vector3(0.10, 0.10, 0.050), 0.008)
	b.use("varnish", dark)
	for s in [-1.0, 1.0]:
		var neck: Array = []
		for i in 9:
			var u := i / 8.0
			neck.append(Vector3(s * lerpf(0.285, 0.085, u), 2.462 + 0.145 * smoothstep(0.0, 1.0, u), 0.285))
		b.tube(neck, 0.022, 0.017, 7)
	b.use("iron", BRASS)
	for s in [-1.0, 1.0]:
		b.lathe(Vector3(s * 0.082, 2.610, 0.275), [Vector2(0.030, 0), Vector2(0.030, 0.030), Vector2(0.018, 0.040), Vector2(0, 0.044)], 12, facing)
	for q in [[-0.262, 2.455, 0.8], [0.262, 2.455, 0.8], [0.0, 2.610, 1.1]]:
		var f: float = q[2]
		b.lathe(Vector3(q[0], q[1], 0.235), [Vector2(0.026 * f, 0), Vector2(0.026 * f, 0.02 * f), Vector2(0.012 * f, 0.035 * f), Vector2(0.034 * f, 0.075 * f), Vector2(0.030 * f, 0.095 * f), Vector2(0.008 * f, 0.115 * f), Vector2(0, 0.175 * f)], 12)
	b.solid(Vector3(0, 1.3, 0.17), Vector3(0.58, 2.6, 0.36))
	b.xf = keep

func _hanging(x: float, y: float, z: float, drop: float, energy: float, range_: float, shadow: bool = true) -> void:
	b.use("iron", IRON)
	b.tube([Vector3(x, y, z), Vector3(x, y - drop, z)], 0.008, 0.008, 5)
	b.lathe(Vector3(x, y - 0.05, z), [Vector2(0.09, 0), Vector2(0.07, 0.04), Vector2(0.0, 0.05)], 10)
	k.lantern(Vector3(x, y - drop - 0.40, z), 0.10, 0.16, 0.34)
	k.lamp(Vector3(x, y - drop - 0.22, z), energy, range_, Color("ffb866"), "oil")
	k.lamps[-1]["shadow"] = shadow

func _stove(x: float, z: float, yaw: float, h: float) -> void:     # a small cast-iron stove and its pipe
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	b.use("iron", Color(0.34, 0.35, 0.37))
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		b.tube([Vector3(s.x * 0.17, 0.0, s.y * 0.17), Vector3(s.x * 0.13, 0.17, s.y * 0.13)], 0.02, 0.028, 6)
	b.lathe(Vector3(0, 0.16, 0), [Vector2(0.20, 0), Vector2(0.25, 0.03), Vector2(0.23, 0.10), Vector2(0.25, 0.32), Vector2(0.23, 0.52), Vector2(0.26, 0.56), Vector2(0.26, 0.59), Vector2(0.10, 0.63), Vector2(0.09, 0.66)], 14)
	b.box(Vector3(0, 0.40, 0.235), Vector3(0.20, 0.20, 0.03), 0.01)
	b.tube([Vector3(0, 0.78, 0), Vector3(0, h - 0.45, 0), Vector3(0, h - 0.30, -0.10), Vector3(0, h - 0.28, -0.55)], 0.07, 0.07, 10)
	b.solid(Vector3(0, 0.5, 0), Vector3(0.55, 1.0, 0.55))
	b.xf = keep

# ---------------------------------------------------------------- her house, upstairs

## Her house is one place (owner 2026-12-27: "the only loading should be the front door of places"): upstairs at height 0, the
## ground floor LOW metres under it, and stairs she walks on between them.
const LOW := -3.44
## Her walls are painted, one colour to a room (owner 2027-01-02: "wallpaper in the house is horrible. make it a solid color").
const PAINT := {"bedroom": Color(0.60, 0.665, 0.625), "hall": Color(0.50, 0.58, 0.535), "bath": Color(0.72, 0.775, 0.745), "parlour": Color(0.245, 0.405, 0.385), "kitchen": Color(0.90, 0.855, 0.735)}
const RISE := 0.215                    # 16 steps: four from the hall up to a corner landing, twelve along the north wall
const TREAD := 0.225
const CELLAR_X := 6.97                # the middle of the cellar door, under the high end of that flight
const STAIR_X := 9.0                   # where the long flight begins (it climbs west), and the west side of the four steps

func _house() -> void:
	_upstairs()
	a.rugs_low = k.rugs.size()
	a.low = LOW
	a.lift = LOW
	b.xf = Transform3D(Basis.IDENTITY, Vector3(0, LOW, 0))
	_house_down()
	b.xf = Transform3D.IDENTITY
	a.lift = 0.0
	b.group = "land"
	_stairs()
	b.group = "out"
	b.use("slate", Color(0.75, 0.78, 0.82))                          # the lead roof of the deeper ground floor, under her windows
	b.box(Vector3(7.8, -0.10, 5.76), Vector3(16.0, 0.16, 0.84))
	_outlook(7.2, 6.2, 0.45 - LOW, true)
	# her own step, for when the door stands open
	b.xf = Transform3D(Basis.IDENTITY, Vector3(8.14, LOW - 0.45, 6.14))
	b.use("flagstone", Color(1.05, 1.02, 0.98))
	b.box(Vector3(0, 0.215, 0.62), Vector3(2.5, 0.45, 1.36), 0.02)
	for i in 2:
		b.box(Vector3(0, 0.15 * (2 - i) - 0.075, 1.30 + 0.30 * (i + 0.5)), Vector3(2.5, 0.15, 0.30), 0.02)
	b.xf = Transform3D.IDENTITY
	b.group = ""
	a.stairs = Rect2(6.42, 0.0, 3.58, 1.30)
	a.stair_ways = [Vector3(6.50, 1.05, 0.80), Vector3(9.50, LOW + 1.05, 2.00)]
	a.bounds = AABB(Vector3(0, LOW - 1.0, 0), Vector3(15.6, 4.0 - LOW + 1.0, 6.0))

## How high she stands: a floor, or the slope of the stairs.
func floor_height(p: Vector3) -> float:
	var under := p.y < LOW * 0.5
	if p.z < 1.30 and p.x > 6.40 and p.x < 10.0:                      # the long flight and its corner landing
		return LOW + RISE * clampf(5.0 + (STAIR_X - TREAD * 0.5 - p.x) / TREAD, 4.0, 16.0)
	if p.x > STAIR_X - 0.10 and p.x < 10.0 and p.z < 2.20 and under:       # the four steps
		return LOW + RISE * clampf(1.0 + (1.90 - p.z) / 0.24, 0.0, 4.0)
	return LOW if under else 0.0

## Which parts can be seen from a camera at c: a floor hides the rooms on its other side.
func in_view(g: String, c: Vector3) -> bool:
	match g:
		"up":
			return c.y > -1.0
		"down":
			return c.y < 0.0 or (c.x > 5.7 and c.z < 3.6)
	return true

## Her front door, seen from the hall (z towards the hall): the frame, the light over it, and the leaf, shut or swung in.
func _front_door(q, w: float, h: float, open: bool, paint: Color) -> void:
	var dh := h - 0.46
	q.use("paintwood", paint)
	for s in [-1.0, 1.0]:
		q.box(Vector3(s * (w * 0.5 - 0.03), h * 0.5, -0.07), Vector3(0.07, h, 0.12), 0.008)
	q.box(Vector3(0, dh + 0.035, -0.08), Vector3(w, 0.07, 0.11), 0.008)
	q.use("porcelain", Color(0.10, 0.12, 0.15))                       # the fanlight: night, or a grey day, behind old glass
	q.quad(Vector3(-w * 0.5 + 0.06, dh + 0.07, -0.10), Vector3(w * 0.5 - 0.06, dh + 0.07, -0.10), Vector3(w * 0.5 - 0.06, h - 0.02, -0.10), Vector3(-w * 0.5 + 0.06, h - 0.02, -0.10))
	q.use("paintwood", Color("cfc4aa"))
	for i in range(1, 6):
		var t := PI * float(i) / 6.0
		q.box(Vector3(cos(t) * w * 0.2, dh + 0.07 + sin(t) * 0.17, -0.086), Vector3(0.016, 0.36, 0.016), 0.0, Basis(Vector3(0, 0, 1), t - PI * 0.5))
	var hinge := Vector3(w * 0.5 - 0.06, 0, -0.10)
	q.xf = Transform3D(Basis(Vector3.UP, 1.75 if open else 0.0), hinge) * Transform3D(Basis.IDENTITY, -hinge)
	for f in [1.0, -1.0]:                                             # both sides of the leaf
		q.use("paintwood", paint)
		if f > 0.0:
			q.box(Vector3(0, dh * 0.5, -0.10), Vector3(w - 0.12, dh, 0.06), 0.006)
		for col in [-1.0, 1.0]:
			for r in [[0.10, 0.34], [0.42, 0.62], [0.68, 0.94]]:
				q.box(Vector3(col * (w - 0.12) * 0.225, (r[0] + r[1]) * 0.5 * dh, -0.10 + f * 0.034), Vector3((w - 0.12) * 0.33, (r[1] - r[0]) * dh, 0.030), 0.014)
		q.use("iron", Color(2.6, 1.9, 0.85))
		q.lathe(Vector3(-(w - 0.12) * 0.39, dh * 0.46, -0.10 + f * 0.03), [Vector2(0.012, 0), Vector2(0.012, 0.03), Vector2(0.030, 0.045), Vector2(0.026, 0.068), Vector2(0, 0.075)], 10, Basis(Vector3(1, 0, 0), PI * 0.5 * f))
	q.use("iron", Color(0.30, 0.29, 0.28))                            # the lock on the inside, and its key
	q.box(Vector3(-(w - 0.12) * 0.37, dh * 0.53, -0.056), Vector3(0.15, 0.11, 0.035), 0.008)
	q.tube([Vector3(-(w - 0.12) * 0.37, dh * 0.53, -0.04), Vector3(-(w - 0.12) * 0.37, dh * 0.53, 0.012)], 0.006, 0.006, 5)
	q.box(Vector3(-(w - 0.12) * 0.37, dh * 0.53, 0.022), Vector3(0.010, 0.032, 0.022), 0.004)
	q.xf = Transform3D.IDENTITY

## The back of a picture: bare boards, two battens, the cord, and brown writing that the damp has half eaten.
func _back_of_a_picture(q, kit, w: float, h: float) -> void:
	for i in 4:
		q.use("deck", Color(0.86, 0.72, 0.54).darkened(0.08 * (i % 2)))
		q.box(Vector3(-w * 0.5 + w * (i + 0.5) / 4.0, 0, 0.035), Vector3(w / 4.0 - 0.004, h + 0.06, 0.03), 0.003)
	q.use("varnish", Color(0.24, 0.16, 0.10))
	for s in [-1.0, 1.0]:
		q.box(Vector3(s * (w * 0.5 + 0.03), 0, 0.03), Vector3(0.07, h + 0.16, 0.06), 0.008)
		q.box(Vector3(0, s * (h * 0.5 + 0.03), 0.03), Vector3(w + 0.13, 0.07, 0.06), 0.008)
		q.box(Vector3(0, s * h * 0.36, 0.058), Vector3(w, 0.05, 0.018), 0.004)
	q.use("sack", Color(0.85, 0.72, 0.52))
	q.tube([Vector3(-w * 0.40, h * 0.40, 0.07), Vector3(0, h * 0.47, 0.075), Vector3(w * 0.40, h * 0.40, 0.07)], 0.004, 0.004, 5)
	var rr := RandomNumberGenerator.new()
	rr.seed = 1812
	q.use("sack", Color(0.20, 0.11, 0.06))
	for i in 9:                                                       # nine lines of a small brown hand
		var x := -w * 0.40
		var y := h * 0.26 - i * 0.052
		var stop := w * (0.40 if i % 3 != 2 else 0.12)
		while x < stop:
			var ln := rr.randf_range(0.02, 0.07)
			if rr.randf() < 0.84 - 0.05 * i:
				var pts: Array = []
				for j in 7:
					pts.append(Vector3(x + ln * j / 6.0, y + (0.007 if j % 2 else -0.004) + rr.randf_range(-0.003, 0.003), 0.0512))
				q.tube(pts, 0.0011, 0.0011, 3)
			x += ln + 0.014
	kit.sign_text("I T", Vector3(w * 0.10, -h * 0.285, 0.0525), 0.062, Color(0.22, 0.11, 0.05))
	for i in 4:                                                       # and the damp: blots, darker at the rim
		var at := Vector3(-w * 0.30 + i * 0.105, -h * (0.17 + 0.05 * (i % 2)), 0.0506 + 0.0002 * i)
		for ring in 2:
			var blot: Array = []
			for j in 13:
				var t := TAU * j / 13.0
				var far := (0.062 - 0.011 * i) * (1.0 - 0.13 * ring) * (1.0 + 0.16 * sin(t * 2.0 + i * 1.7) + 0.09 * sin(t * 5.0 + i))
				blot.append(at + Vector3(cos(t) * far * 1.25, sin(t) * far, 0.0001 * ring))
			q.use("limewash", Color(0.30, 0.17, 0.09) if ring == 0 else Color(0.40, 0.25, 0.14))
			q.poly(blot, Vector3(1, 0, 0))

## From the hall up to her landing. The cellar door stands under its high end (_house_down).
func _stairs() -> void:
	var oak := Color(0.30, 0.19, 0.12)
	var side := Color(0.25, 0.15, 0.10)
	var paint := Color(0.62, 0.58, 0.50)
	var red := Color(0.27, 0.05, 0.06)
	var e := 10.0
	var mx := (STAIR_X + e) * 0.5
	for i in 4:                                                      # north, up to the corner
		var z: float = 2.02 - i * 0.24
		var y: float = LOW + RISE * (i + 1)
		var deep := 0.24 if i < 3 else 1.30
		b.use("varnish", oak)
		b.box(Vector3(mx, y - 0.018, z - deep * 0.5 + 0.015), Vector3(e - STAIR_X, 0.036, deep + 0.03), 0.008)
		b.use("paintwood", paint)
		b.box(Vector3(mx, y - RISE * 0.5 - 0.018, z - 0.01), Vector3(e - STAIR_X, RISE, 0.02))
		b.use("cloth", red)
		b.box(Vector3(mx, y + 0.005, z - deep * 0.5 + 0.018), Vector3(0.62, 0.010, deep + 0.036))
		b.box(Vector3(mx, y - RISE * 0.5, z + 0.004), Vector3(0.62, RISE, 0.010))
		b.use("varnish", side)
		b.quad(Vector3(STAIR_X, LOW, z - minf(deep, 0.24)), Vector3(STAIR_X, LOW, z), Vector3(STAIR_X, y, z), Vector3(STAIR_X, y, z - minf(deep, 0.24)))
	for j in 12:                                                     # west, up to her floor
		var x := STAIR_X - j * TREAD
		var y := LOW + RISE * (5 + j)
		b.use("paintwood", paint)
		b.box(Vector3(x - 0.01, y - RISE * 0.5 - 0.018, 0.64), Vector3(0.02, RISE, 1.24))
		b.use("cloth", red)
		b.box(Vector3(x + 0.004, y - RISE * 0.5, 0.62), Vector3(0.010, RISE, 0.72))
		if j == 11:
			break                                                    # (the last riser ends at her floor)
		b.use("varnish", oak)
		b.box(Vector3(x - TREAD * 0.5 + 0.012, y - 0.018, 0.65), Vector3(TREAD + 0.03, 0.036, 1.30), 0.008)
		b.use("cloth", red)
		b.box(Vector3(x - TREAD * 0.5 + 0.012, y + 0.005, 0.62), Vector3(TREAD + 0.03, 0.010, 0.72))
		b.use("varnish", side)
		b.quad(Vector3(x - TREAD, LOW, 1.28), Vector3(x, LOW, 1.28), Vector3(x, y, 1.28), Vector3(x - TREAD, y, 1.28))
		if y < -1.05:                                                # (further up the floor above ends the banister)
			b.lathe(Vector3(x - 0.10, y, 1.22), [Vector2(0.016, 0), Vector2(0.011, 0.1), Vector2(0.021, 0.36), Vector2(0.011, 0.66), Vector2(0.015, 0.84)], 6)
	b.use("varnish", side)                                           # under the last steps, down to the hall floor
	b.quad(Vector3(6.28, LOW, 1.28), Vector3(STAIR_X - 11 * TREAD, LOW, 1.28), Vector3(STAIR_X - 11 * TREAD, -0.24, 1.28), Vector3(6.28, -0.24, 1.28))
	# panels on the side of the stairs, their tops cut along the slope
	for i in range(2, 5):
		var x0 := 6.48 + i * 0.50
		var x1 := x0 + 0.40
		var tops: Array = []
		for x in [x0, x1]:
			tops.append(minf(LOW + RISE * (4.5 + (STAIR_X - x) / TREAD) - 0.24, -0.46))
		b.use("varnish", Color(0.20, 0.12, 0.08))
		b.quad(Vector3(x0, LOW + 0.26, 1.286), Vector3(x1, LOW + 0.26, 1.286), Vector3(x1, tops[1], 1.286), Vector3(x0, tops[0], 1.286))
		b.use("varnish", Color(0.33, 0.20, 0.13))
		b.tube([Vector3(x0, LOW + 0.26, 1.285), Vector3(x1, LOW + 0.26, 1.285), Vector3(x1, tops[1], 1.285), Vector3(x0, tops[0], 1.285), Vector3(x0, LOW + 0.26, 1.285)], 0.013, 0.013, 6)
	b.box(Vector3(8.235, LOW + 0.08, 1.29), Vector3(1.53, 0.16, 0.03), 0.008)
	# a gaslight over the corner, for the stairs and the back of the hall
	b.use("iron", BRASS)
	var at := Vector3(9.30, LOW + 2.45, 0.0)
	b.lathe(at, [Vector2(0.06, 0), Vector2(0.05, 0.015), Vector2(0.02, 0.03), Vector2(0, 0.03)], 10, Basis(Vector3(1, 0, 0), PI * 0.5))
	b.tube([at, at + Vector3(0, -0.02, 0.10), at + Vector3(0, 0.06, 0.13)], 0.011, 0.011, 6)
	b.lathe(at + Vector3(0, 0.06, 0.13), [Vector2(0.02, 0), Vector2(0.045, 0.02), Vector2(0.0, 0.03)], 9)
	k.flame(at + Vector3(0, 0.08, 0.13), 0.09)
	k.lamp(at + Vector3(0, 0.12, 0.30), 0.80, 5.0, Color("ffc27c"), "gaslight")
	# handrails and the two posts
	b.use("varnish", DARKWOOD)
	var from := Vector3(STAIR_X - 0.02, LOW + RISE * 5 + 0.86, 1.22)
	var to := Vector3(STAIR_X - 1.62, LOW + RISE * 5 + 0.86 + 1.60 * RISE / TREAD, 1.22)
	b.tube([from, to], 0.034, 0.034, 8)
	b.tube([Vector3(STAIR_X, LOW + RISE * 4 + 0.92, 1.30), Vector3(STAIR_X, LOW + RISE + 0.92, 2.00)], 0.032, 0.032, 8)
	for i in 3:
		b.lathe(Vector3(STAIR_X + 0.02, LOW + RISE * (i + 1), 1.92 - i * 0.24), [Vector2(0.016, 0), Vector2(0.011, 0.1), Vector2(0.021, 0.36), Vector2(0.011, 0.66), Vector2(0.015, 0.90)], 6)
	for q in [[1.24, RISE * 4 + 1.10], [2.04, 1.22]]:
		b.box(Vector3(STAIR_X - 0.01, LOW + q[1] * 0.5, q[0]), Vector3(0.12, q[1], 0.12), 0.012)
		b.lathe(Vector3(STAIR_X - 0.01, LOW + q[1], q[0]), [Vector2(0.07, 0), Vector2(0.07, 0.02), Vector2(0.035, 0.05), Vector2(0.065, 0.11), Vector2(0.0, 0.18)], 10)
	# the edge of the floor above, all round the hole
	b.box(Vector3((6.52 + 9.60) * 0.5, -0.12, 1.31), Vector3(9.60 - 6.52, 0.26, 0.05), 0.01)
	b.box(Vector3(9.615, -0.12, 0.65), Vector3(0.05, 0.26, 1.30), 0.01)
	# what she bumps into: the banister rises with the steps, so the camera can look over it
	b.solid(Vector3(STAIR_X - 0.01, LOW + 0.85, 1.66), Vector3(0.08, 1.7, 0.78))
	for q in [[8.45, 1.10, 2.10], [7.60, 0.60, 2.75], [6.82, 0.98, 3.30]]:
		b.solid(Vector3(q[0], LOW + q[2] * 0.5, 1.27), Vector3(q[1], q[2], 0.08))

func _upstairs() -> void:
	const H := 3.0
	b.group = "up"
	var plaster := Color(0.92, 0.88, 0.80)
	# the bedroom
	var bed := [0.0, 0.0, 5.6, 5.2]
	_room(bed, H, [
		{"s": "s", "u": 1.55, "w": 1.10, "y": 0.72, "h": 1.75, "k": "window", "drapes": Color(0.23, 0.055, 0.06), "lace": 1, "open": 0.82},
		{"s": "s", "u": 4.05, "w": 1.10, "y": 0.72, "h": 1.75, "k": "window", "drapes": Color(0.23, 0.055, 0.06), "lace": 1, "open": 0.70},
		{"s": "e", "u": 3.4, "w": 0.95, "h": 2.15, "k": "door", "open": 1.75, "hinge": 1.0}],
		{"up": ["paint", PAINT.bedroom], "low": ["varnish", Color(0.27, 0.165, 0.11)], "wood": DARKWOOD, "floor": ["floor", Color(0.92, 0.84, 0.78)], "ceiling": ["limewash", plaster]})
	_bed(1.15, 2.0)
	_nightstand(0.34, 3.10)
	k.oil_lamp(Vector3(0.24, 0.62, 3.02), 0.55, 4.5)
	_wardrobe(3.55, 0.0, 0.0)
	k.rug(3.1, 3.0, 2.7, 1.75, 0.0, "rug_green")
	_table(4.05, 4.72, 1.35, 0.62, 0.76, WALNUT, PI, 3)
	b.use("sack", Color(1.25, 1.18, 1.0))
	b.box(Vector3(4.18, 0.768, 4.78), Vector3(0.46, 0.006, 0.32), 0.0, Basis(Vector3.UP, 0.06))
	b.prop("Book_Stack_1", Vector3(4.55, 0.76, 4.80), 0.4)
	b.prop("CandleStick", Vector3(3.62, 0.76, 4.82), 1.0, 0.8)
	k.flame(Vector3(3.62, 0.89, 4.82), 0.045)                 # (it burns: without it the door side of the room is black in the evening)
	k.lamp(Vector3(3.66, 1.06, 4.70), 0.55, 5.0, Color("ffa54e"), "candle")
	k.bottle(Vector3(4.44, 0.76, 4.62), 0.30)
	_chair(4.0, 4.02, 0.10)
	var coat: Array = a.single("coat", Vector3(4.0, 0, 4.02), 0.10)
	_coat_on_chair(coat[0])
	# washstand: marble top, jug and bowl
	_table(2.15, 0.34, 0.80, 0.46, 0.78, WALNUT, 0.0, 2)
	b.use("porcelain", Color(0.85, 0.83, 0.80))
	b.box(Vector3(2.15, 0.79, 0.33), Vector3(0.86, 0.03, 0.50), 0.008)
	b.use("porcelain", Color(0.93, 0.94, 0.95))
	b.lathe(Vector3(2.02, 0.805, 0.36), [Vector2(0.07, 0), Vector2(0.09, 0.02), Vector2(0.17, 0.10), Vector2(0.19, 0.115), Vector2(0.18, 0.115), Vector2(0.08, 0.03), Vector2(0, 0.025)], 18)
	b.lathe(Vector3(2.38, 0.805, 0.32), [Vector2(0.055, 0), Vector2(0.085, 0.06), Vector2(0.085, 0.14), Vector2(0.045, 0.22), Vector2(0.055, 0.28), Vector2(0.050, 0.28), Vector2(0.035, 0.22)], 14)
	b.tube([Vector3(2.46, 1.07, 0.32), Vector3(2.53, 1.03, 0.32), Vector3(2.51, 0.94, 0.32), Vector3(2.46, 0.92, 0.32)], 0.009, 0.009, 6)
	k.picture(Vector3(2.15, 1.72, 0.0), 0.62, 0.44, 0.0, 2)
	_stove(5.10, 0.55, -0.5, H)
	# the calendar, open at Friday
	b.use("sack", Color(1.35, 1.25, 1.05))
	b.box(Vector3(5.585, 1.55, 2.05), Vector3(0.012, 0.46, 0.34), 0.003)
	b.use("cloth", Color(0.42, 0.05, 0.05))
	b.box(Vector3(5.578, 1.73, 2.05), Vector3(0.010, 0.10, 0.34))
	k.sign_text("Friday", Vector3(5.570, 1.73, 2.05), 0.066, Color(0.95, 0.90, 0.78), -PI * 0.5)
	b.use("cloth", Color(0.45, 0.38, 0.30))
	for q in 5:
		b.box(Vector3(5.578, 1.62 - q * 0.062, 2.05), Vector3(0.004, 0.004, 0.29))
	k.picture(Vector3(0.0, 1.75, 2.0), 0.80, 0.56, PI * 0.5, 0)
	b.prop("Chest_Wood", Vector3(2.62, 0, 2.02), PI * 0.5, 0.82)
	b.solid(Vector3(2.62, 0.3, 2.02), Vector3(0.62, 0.6, 1.0))
	b.use("cloth", Color(0.33, 0.28, 0.22))                         # her boots by the bed
	for s in [0.0, 0.14]:
		b.box(Vector3(2.32 + s, 0.05, 3.02), Vector3(0.09, 0.10, 0.25), 0.03, Basis(Vector3.UP, 0.15))
		b.box(Vector3(2.32 + s, 0.17, 2.94), Vector3(0.09, 0.22, 0.10), 0.03, Basis(Vector3.UP, 0.15))
	# the box of matches: on the nightstand, seen once the story asks for it
	var mb: Array = a.single("matches", Vector3(0.44, 0.625, 3.20), 0.5)
	mb[0].use("sack", Color(0.75, 0.20, 0.12))
	mb[0].box(Vector3(0, 0.011, 0), Vector3(0.066, 0.022, 0.042), 0.002)
	mb[0].use("sack", Color(1.4, 1.3, 1.05))
	mb[0].box(Vector3(0, 0.0225, 0), Vector3(0.050, 0.002, 0.028))
	# the landing, with the stairs going down along its north wall (_stairs)
	b.group = "land"
	var land := [5.88, 0.0, 9.60, 5.2]
	var lop := {"up": ["paint", PAINT.hall], "low": ["varnish", Color(0.27, 0.165, 0.11)], "wood": DARKWOOD, "ceiling": ["limewash", plaster]}
	_room(land, H, [{"s": "w", "u": 1.8, "w": 0.95, "h": 2.15, "k": "open"}, {"s": "e", "u": 3.4, "w": 0.95, "h": 2.15, "k": "door", "open": 1.7, "hinge": -1.0},
		{"s": "s", "u": 1.86, "w": 1.10, "y": 0.72, "h": 1.75, "k": "window", "drapes": Color(0.10, 0.17, 0.15), "open": 0.72}], lop)
	b.use("floor", Color(0.92, 0.84, 0.78))
	b.quad(Vector3(5.88, 0, 5.2), Vector3(9.60, 0, 5.2), Vector3(9.60, 0, 1.30), Vector3(5.88, 0, 1.30))
	b.quad(Vector3(5.88, 0, 1.30), Vector3(6.525, 0, 1.30), Vector3(6.525, 0, 0), Vector3(5.88, 0, 0))
	_balusters(Vector3(6.66, 0, 1.30), Vector3(9.56, 0, 1.30), 0.92)
	b.solid(Vector3(8.12, 0.6, 1.30), Vector3(2.96, 1.2, 0.10))
	b.group = "land"
	k.rug(7.7, 3.3, 2.4, 1.15, 0.0, "rug_red")
	_table(9.28, 2.35, 0.80, 0.36, 0.80, WALNUT, -PI * 0.5, 1)
	k.oil_lamp(Vector3(9.30, 0.80, 2.18), 0.75, 5.5)
	b.prop("Vase_4", Vector3(9.30, 0.80, 2.62), 0.0, 0.55, POT)
	k.picture(Vector3(9.60, 1.72, 2.35), 0.52, 0.68, -PI * 0.5, 3)
	k.shelves(Vector3(5.88, 0, 4.55), PI * 0.5, 0.95, 1.85, "books", 4, DARKWOOD, 0.28, 0.42)
	_globe(9.12, 4.72)
	k.picture(Vector3(8.0, 1.85, 0.0), 0.95, 0.62, 0.0, 4)
	# the bathroom
	b.group = "up"
	var bath := [9.88, 0.0, 13.4, 5.2]
	_room(bath, H, [{"s": "w", "u": 1.8, "w": 0.95, "h": 2.15, "k": "open"},
		{"s": "s", "u": 1.55, "w": 0.95, "y": 1.05, "h": 1.40, "k": "window", "lace": 1}],
		{"up": ["paint", PAINT.bath], "low": ["paintwood", Color(0.30, 0.40, 0.37)], "dado": 1.25, "wood": Color(0.75, 0.72, 0.64), "floor": ["checker", Color.WHITE], "ceiling": ["limewash", plaster]})
	_bathroom()
	a.spawn("bed", 1.15, 2.0, 0.0)
	a.spawn("bedside", 1.30, 3.35, 0.6)
	a.use("coat", 4.0, 3.55, "look", 1.15, 1.0, Vector3(4.0, 1.15, 3.80))
	a.use("matches", 0.75, 3.55, "take", 0.95, 0.8, Vector3(0.44, 0.80, 3.20))
	a.use("calendar", 5.1, 2.05, "look", 0.8, 1.6)
	a.use("wardrobe", 3.55, 1.0, "look", 0.85, 1.4)
	a.use("washstand", 2.15, 0.95, "look", 0.75, 1.0)
	a.use("desk", 4.75, 4.15, "look", 0.6, 0.9)
	a.use("bookshelf", 6.55, 4.55, "look", 0.7, 1.2)
	a.use("globe", 8.75, 4.35, "look", 0.7, 1.0, Vector3(9.12, 1.0, 4.72))
	a.use("mirror", 11.0, 0.95, "look", 0.9, 1.5, Vector3(11.0, 1.62, 0.22))
	a.use("cabinet", 12.0, 0.85, "look", 0.55, 1.6)
	a.use("toilet", 12.6, 1.45, "look", 0.65, 0.6)
	a.use("towel", 10.65, 4.45, "look", 0.8, 0.9, Vector3(10.30, 0.98, 4.72))
	a.use("bath", 12.15, 3.6, "look", 0.8, 0.7)
	a.spot("mirror", 11.0, 0.80, PI)
	a.spot("noon_he", 4.55, 3.40, -PI * 0.5)                 # in her bedroom door
	a.spot("noon_door", 5.75, 3.40, PI * 0.5)
	a.spot("noon_landing", 7.75, 4.62, 0.0)                  # ... and then out of her way, at the window of the landing
	a.spot("noon_window", 2.35, 4.05, 0.0)
	a.spots["bed_lie"] = [Vector3(1.15, 0.60, 2.0), PI * 0.5]
	a.spots["bed_sit"] = [Vector3(1.45, 0.16, 2.78), 0.0]
	a.spots["bed_cam_lie"] = [Vector3(0.50, 0.90, 2.0), Vector3(3.0, 1.75, 2.75), 74.0]
	a.spots["bed_cam_sit"] = [Vector3(3.05, 1.15, 4.35), Vector3(1.35, 0.98, 2.75), 46.0]
	a.look = {"indoor": true, "ambient": Color("93a09c"), "amb": 0.52, "ambient_night": Color("2c3a46"), "amb_night": 0.34, "dust": 1.0, "mist": 0.020, "cover": 0.42, "sun": 1.5, "exposure": 1.05}

func _balusters(p: Vector3, q: Vector3, h: float) -> void:
	b.use("varnish", DARKWOOD)
	var n := int(p.distance_to(q) / 0.13)
	for i in n + 1:
		var c := p.lerp(q, float(i) / n)
		b.lathe(c, [Vector2(0.017, 0), Vector2(0.017, 0.12), Vector2(0.011, 0.16), Vector2(0.022, h * 0.42), Vector2(0.011, h * 0.75), Vector2(0.017, h * 0.80), Vector2(0.017, h - 0.04)], 6)
	var d := (q - p).normalized()
	var yaw := atan2(-d.z, d.x)
	b.box((p + q) * 0.5 + Vector3(0, h, 0), Vector3(p.distance_to(q), 0.065, 0.075), 0.022, Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), asin(d.y)))
	for c in [p, q]:
		b.box(c + Vector3(0, h * 0.5 + 0.04, 0), Vector3(0.11, h + 0.08, 0.11), 0.012)
		b.lathe(c + Vector3(0, h + 0.08, 0), [Vector2(0.065, 0), Vector2(0.065, 0.02), Vector2(0.03, 0.04), Vector2(0.055, 0.09), Vector2(0.0, 0.15)], 9)

## Somebody else's coat, hung over her chair.
func _coat_on_chair(q) -> void:
	q.use("cloth", Color(0.075, 0.085, 0.115))
	var n := 11
	var over := func(i: int, j: int) -> Vector3:
		var u := float(i) / (n - 1) * 2.0 - 1.0
		var v := float(j) / 12.0
		var x := u * (0.235 + 0.05 * sin(v * 3.0)) * (1.0 + 0.10 * absf(v - 0.45))
		var fold := 0.018 * sin(u * 9.0 + 1.0)
		if v < 0.52:                                    # down the back of the chair, nearly to the floor
			var t := v / 0.52
			return Vector3(x * 1.12, lerpf(0.10, 1.02, t), -0.33 - 0.06 * sin((1.0 - t) * 2.0) + fold)
		if v < 0.60:
			var t2 := (v - 0.52) / 0.08
			return Vector3(x, 1.02 + 0.035 * sin(t2 * PI), -0.33 + 0.10 * t2)
		var t3 := (v - 0.60) / 0.40
		return Vector3(x * lerpf(1.0, 0.9, t3), lerpf(1.02, 0.52, t3), -0.23 + 0.05 * t3 + 0.10 * t3 * t3 + fold * 0.7)
	for i in n - 1:
		for j in 12:
			var p0: Vector3 = over.call(i, j)
			var p1: Vector3 = over.call(i + 1, j)
			var p2: Vector3 = over.call(i + 1, j + 1)
			var p3: Vector3 = over.call(i, j + 1)
			q.quad(p1, p0, p3, p2)
			q.quad(p0 + Vector3(0, 0, 0.012), p1 + Vector3(0, 0, 0.012), p2 + Vector3(0, 0.0, 0.012), p3 + Vector3(0, 0, 0.012))
	for s in [-1.0, 1.0]:                                  # sleeves hanging at the sides
		q.tube([Vector3(s * 0.22, 0.98, -0.28), Vector3(s * 0.30, 0.86, -0.28), Vector3(s * 0.31, 0.62, -0.26), Vector3(s * 0.29, 0.40, -0.22)], 0.068, 0.056, 9)
		q.box(Vector3(s * 0.09, 0.93, -0.205), Vector3(0.12, 0.20, 0.022), 0.008, Basis(Vector3(0, 0, 1), s * 0.35))
	q.use("iron", Color(2.0, 1.5, 0.7))
	for i in 4:
		q.lathe(Vector3(0.05, 0.56 + i * 0.10, -0.155 - i * 0.02), [Vector2(0.013, 0), Vector2(0.010, 0.006), Vector2(0, 0.007)], 9, Basis(Vector3(1, 0, 0), PI * 0.5))

func _globe(x: float, z: float) -> void:
	b.use("varnish", WALNUT)
	b.lathe(Vector3(x, 0, z), [Vector2(0.17, 0), Vector2(0.17, 0.02), Vector2(0.05, 0.06), Vector2(0.03, 0.12), Vector2(0.045, 0.30), Vector2(0.025, 0.48), Vector2(0.05, 0.56), Vector2(0.02, 0.62)], 12)
	b.use("rubble", Color(0.55, 0.62, 0.40), 0.35)
	var prof: Array = []
	for i in 11:
		var t := PI * i / 10.0
		prof.append(Vector2(maxf(0.0, sin(t)) * 0.17, 0.17 - cos(t) * 0.17))
	b.lathe(Vector3(x, 0.63, z), prof, 18, Basis(Vector3(0, 0, 1), 0.4))
	b.use("iron", BRASS)
	b.lathe(Vector3(x, 0.79, z), [Vector2(0.19, 0), Vector2(0.21, 0), Vector2(0.21, 0.012), Vector2(0.19, 0.012)], 22)
	b.solid(Vector3(x, 0.5, z), Vector3(0.36, 1.0, 0.36))

func _bathroom() -> void:
	# pedestal sink and the mirror
	b.use("porcelain", Color(0.93, 0.94, 0.93))
	b.lathe(Vector3(11.0, 0, 0.30), [Vector2(0.14, 0), Vector2(0.14, 0.03), Vector2(0.085, 0.10), Vector2(0.075, 0.60), Vector2(0.12, 0.70)], 14)
	b.lathe(Vector3(11.0, 0.68, 0.30), [Vector2(0.10, 0), Vector2(0.26, 0.08), Vector2(0.31, 0.15), Vector2(0.31, 0.17), Vector2(0.28, 0.17), Vector2(0.22, 0.10), Vector2(0.05, 0.05), Vector2(0, 0.05)], 22)
	b.box(Vector3(11.0, 0.90, 0.06), Vector3(0.56, 0.12, 0.10), 0.03)
	b.use("iron", BRASS)
	for s in [-0.11, 0.11]:
		b.lathe(Vector3(11.0 + s, 0.85, 0.13), [Vector2(0.018, 0), Vector2(0.014, 0.04), Vector2(0.03, 0.05), Vector2(0.03, 0.065), Vector2(0, 0.07)], 8)
	b.tube([Vector3(11.0, 0.86, 0.10), Vector3(11.0, 0.96, 0.12), Vector3(11.0, 0.96, 0.21), Vector3(11.0, 0.92, 0.22)], 0.012, 0.012, 7)
	b.use("varnish", Color(0.85, 0.62, 0.28))
	for s in [-1.0, 1.0]:
		b.box(Vector3(11.0 + s * 0.375, 1.62, 0.045), Vector3(0.07, 1.07, 0.09), 0.016, Basis.IDENTITY, ["-z"])
		b.box(Vector3(11.0, 1.62 + s * 0.50, 0.045), Vector3(0.82, 0.07, 0.09), 0.016, Basis.IDENTITY, ["-z"])
	a.mirror = {"at": Vector3(11.0, 1.62, 0.062), "w": 0.68, "h": 0.93, "yaw": 0.0}          # (before the dado rail, which ran across the glass)
	for s in [-1.0, 1.0]:
		b.use("iron", BRASS)
		b.tube([Vector3(11.0 + s * 0.62, 1.62, 0.0), Vector3(11.0 + s * 0.62, 1.60, 0.10), Vector3(11.0 + s * 0.62, 1.68, 0.12)], 0.011, 0.011, 6)
		b.lathe(Vector3(11.0 + s * 0.62, 1.68, 0.12), [Vector2(0.02, 0), Vector2(0.045, 0.02), Vector2(0.0, 0.03)], 9)
		k.flame(Vector3(11.0 + s * 0.62, 1.70, 0.12), 0.09)
	k.lamp(Vector3(11.0, 1.95, 0.42), 0.85, 5.0, Color("ffc27c"), "gaslight")
	# the tonic cabinet
	b.use("paintwood", Color(0.72, 0.72, 0.64))
	b.box(Vector3(12.05, 1.62, 0.09), Vector3(0.46, 0.62, 0.17), 0.012)
	b.box(Vector3(12.05, 1.62, 0.18), Vector3(0.38, 0.54, 0.02), 0.01)
	b.use("iron", BRASS)
	b.lathe(Vector3(11.90, 1.60, 0.19), [Vector2(0.010, 0), Vector2(0.015, 0.018), Vector2(0, 0.026)], 7, Basis(Vector3(1, 0, 0), PI * 0.5))
	# the toilet with its high tank and chain, against the east wall
	b.use("porcelain", Color(0.93, 0.94, 0.93))
	b.lathe(Vector3(13.02, 0, 1.45), [Vector2(0.15, 0), Vector2(0.12, 0.05), Vector2(0.10, 0.16), Vector2(0.17, 0.30), Vector2(0.21, 0.38)], 16, Basis.IDENTITY.scaled(Vector3(1.15, 1, 0.92)))
	b.use("varnish", WALNUT)
	b.lathe(Vector3(13.02, 0.38, 1.45), [Vector2(0.13, 0), Vector2(0.215, 0), Vector2(0.215, 0.03), Vector2(0.13, 0.03)], 18, Basis.IDENTITY.scaled(Vector3(1.15, 1, 0.92)))
	b.box(Vector3(13.28, 2.22, 1.45), Vector3(0.20, 0.32, 0.50), 0.015)
	b.use("iron", BRASS)
	b.tube([Vector3(13.30, 2.08, 1.45), Vector3(13.30, 0.40, 1.45)], 0.018, 0.018, 8)
	b.tube([Vector3(13.16, 2.20, 1.66), Vector3(13.16, 1.30, 1.66)], 0.004, 0.004, 4)
	b.use("porcelain", Color(0.9, 0.9, 0.85))
	b.lathe(Vector3(13.16, 1.20, 1.66), [Vector2(0.012, 0), Vector2(0.022, 0.05), Vector2(0.008, 0.10)], 8)
	b.solid(Vector3(13.05, 0.4, 1.45), Vector3(0.65, 0.8, 0.5))
	# the bath: cast iron on claws, white inside, a curtain on a ring
	var m := 26
	for sh in [[0.0, Color(0.93, 0.94, 0.93), true], [0.022, Color(0.10, 0.16, 0.16), false]]:
		b.use("porcelain", sh[1])
		var prof := [[0.16, 0.17], [0.24, 0.20], [0.30, 0.34], [0.34, 0.60], [0.36, 0.62]]
		for j in prof.size() - 1:
			for i in m:
				var pts: Array = []
				for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var t: float = TAU * q[0] / float(m)
					var r: float = prof[q[1]][0] + sh[0]
					var cz := signf(sin(t)) * 0.45 * smoothstep(0.0, 0.4, absf(sin(t)))
					pts.append(Vector3(12.88 + cos(t) * r, prof[q[1]][1] - sh[0] * 0.5, 3.55 + sin(t) * r + cz))
				if sh[2]:
					b.quad(pts[0], pts[1], pts[2], pts[3])
				else:
					b.quad(pts[1], pts[0], pts[3], pts[2])
	b.use("porcelain", Color(0.93, 0.94, 0.93))
	b.box(Vector3(12.88, 0.185, 3.55), Vector3(0.36, 0.03, 1.15), 0.01)
	b.use("iron", BRASS)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.tube([Vector3(12.88 + sx * 0.24, 0.24, 3.55 + sz * 0.55), Vector3(12.88 + sx * 0.31, 0.10, 3.55 + sz * 0.60), Vector3(12.88 + sx * 0.29, 0.02, 3.55 + sz * 0.63)], 0.03, 0.024, 7)
	b.tube([Vector3(12.90, 0.62, 2.72), Vector3(12.90, 0.80, 2.72), Vector3(12.90, 0.80, 2.90)], 0.016, 0.014, 7)
	b.tube([Vector3(13.38, 2.2, 2.55), Vector3(12.42, 2.2, 2.55), Vector3(12.42, 2.2, 4.55), Vector3(13.38, 2.2, 4.55)], 0.012, 0.012, 6)
	b.solid(Vector3(12.88, 0.4, 3.55), Vector3(0.85, 0.8, 1.75))
	b.use("cloth", Color(0.72, 0.76, 0.70))
	for i in 13:                                                     # the curtain, drawn to one end
		var z0 := 3.86 + i * 0.052
		var x0 := 12.42 + (0.035 if i % 2 == 0 else -0.035)
		var x1 := 12.42 + (-0.035 if i % 2 == 0 else 0.035)
		b.quad(Vector3(x0, 0.12, z0), Vector3(x1, 0.12, z0 + 0.052), Vector3(x1, 2.18, z0 + 0.052), Vector3(x0, 2.18, z0))
		b.quad(Vector3(x1 + 0.006, 0.12, z0 + 0.052), Vector3(x0 + 0.006, 0.12, z0), Vector3(x0 + 0.006, 2.18, z0), Vector3(x1 + 0.006, 2.18, z0 + 0.052))
	# the rail with the towel nobody washed
	b.use("varnish", WALNUT)
	for s in [-0.32, 0.32]:
		b.tube([Vector3(10.30 + s, 0, 4.78), Vector3(10.30 + s, 0.94, 4.78)], 0.014, 0.012, 7)
		b.box(Vector3(10.30 + s, 0.02, 4.78), Vector3(0.05, 0.04, 0.30), 0.01)
	for y in [0.62, 0.92]:
		b.tube([Vector3(9.98, y, 4.78), Vector3(10.62, y, 4.78)], 0.012, 0.012, 7)
	b.solid(Vector3(10.30, 0.5, 4.78), Vector3(0.7, 1.0, 0.25))
	var tw: Array = a.single("towel", Vector3(10.30, 0.935, 4.78))
	for i in 9:
		var x0 := -0.23 + i * 0.05
		var f := 0.010 * sin(i * 1.7)
		var blood := smoothstep(4.0, 7.5, float(i))
		for side in [1.0, -1.0]:
			var ln := 0.52 if side < 0.0 else 0.40
			var clean := Color(0.86, 0.82, 0.72)
			var stain := Color(0.23, 0.055, 0.035)
			tw[0].use("cloth", clean.lerp(stain, blood * 0.55))
			var z1: float = -side * (0.020 + f)
			var p := [Vector3(x0, -ln * 0.45, z1), Vector3(x0 + 0.05, -ln * 0.45, -side * (0.020 + 0.010 * sin((i + 1) * 1.7))), Vector3(x0 + 0.05, 0.012, 0), Vector3(x0, 0.012, 0)]
			var q := [Vector3(x0, -ln, z1 * 1.4), Vector3(x0 + 0.05, -ln, -side * 1.4 * (0.020 + 0.010 * sin((i + 1) * 1.7))), p[1], p[0]]
			for w in [p, q]:
				if w == q:
					tw[0].use("cloth", clean.lerp(stain, blood))
				if side < 0.0:
					tw[0].quad(w[0], w[1], w[2], w[3])
				else:
					tw[0].quad(w[1], w[0], w[3], w[2])
	b.prop("Stool", Vector3(12.05, 0, 4.72), 0.3, 0.75)
	b.prop("Bucket_Metal", Vector3(10.2, 0, 0.5), 0.5, 0.8)
	b.use("cloth", Color(0.50, 0.54, 0.48))
	b.box(Vector3(11.75, 0.012, 3.55), Vector3(0.62, 0.022, 1.0), 0.008)

# ---------------------------------------------------------------- her house, ground floor

func _house_down() -> void:
	const H := 3.2
	b.group = "down"
	var plaster := Color(0.92, 0.88, 0.80)
	var parlour := [0.0, 0.0, 6.0, 6.0]
	_room(parlour, H, [
		{"s": "s", "u": 1.70, "w": 1.15, "y": 0.62, "h": 2.0, "k": "window", "drapes": Color(0.05, 0.115, 0.11), "lace": 1, "open": 0.78},
		{"s": "s", "u": 4.30, "w": 1.15, "y": 0.62, "h": 2.0, "k": "window", "drapes": Color(0.05, 0.115, 0.11), "lace": 1, "open": 0.78},
		{"s": "e", "u": 3.7, "w": 1.35, "h": 2.35, "k": "open"}],
		{"up": ["paint", PAINT.parlour], "low": ["varnish", Color(0.25, 0.15, 0.10)], "wood": DARKWOOD, "floor": ["floor", Color(0.86, 0.78, 0.72)], "ceiling": ["limewash", plaster]})
	_fireplace(Vector3(0, 0, 2.9), PI * 0.5, false, "ashlar", Color(0.33, 0.34, 0.36), 1.9, H)
	k.picture(Vector3(0.45, 1.95, 2.9), 0.78, 0.98, PI * 0.5, 6)
	k.candles(Vector3(0.52, 1.165, 2.32), 0.55)
	b.prop("Vase_4", Vector3(0.52, 1.165, 3.45), 0.0, 0.55, POT)
	k.rug(2.7, 3.0, 3.1, 2.3, 0.0, "rug_red")
	k.armchair(Vector3(1.75, 0, 1.75), 0.9, Color(0.075, 0.16, 0.115))
	k.armchair(Vector3(1.75, 0, 4.25), 2.2, Color(0.075, 0.16, 0.115))
	k.armchair(Vector3(4.10, 0, 4.55), PI, Color(0.075, 0.16, 0.115), 3)
	_table(2.95, 3.0, 0.95, 0.60, 0.46, WALNUT)
	b.prop("Book_Stack_2", Vector3(3.15, 0.46, 3.05), 0.5)
	k.cup(Vector3(2.75, 0.46, 2.92), false)
	_piano(2.35, 0.0)
	k.oil_lamp(Vector3(1.86, 1.305, 0.20), 0.85, 6.0)
	b.prop("CandleStick", Vector3(2.85, 1.305, 0.2), 0.0, 0.9)
	k.picture(Vector3(2.35, 2.10, 0.0), 0.95, 0.62, 0.0, 1)
	k.shelves(Vector3(4.75, 0, 0.0), 0.0, 1.7, 2.35, "books", 5, DARKWOOD, 0.30, 0.55)
	_table(0.42, 5.35, 0.62, 0.62, 0.70, WALNUT)
	k.oil_lamp(Vector3(0.42, 0.70, 5.35), 0.7, 5.0)
	k.planter(Vector3(5.55, 0, 5.45))
	# the hall (its ceiling has the hole of the stairs, and its north wall goes up into it)
	b.group = "hall"
	var hall := [6.28, 0.0, 10.0, 6.0]
	_room(hall, H, [{"s": "w", "u": 2.3, "w": 1.35, "h": 2.35, "k": "open"}, {"s": "s", "u": 1.86, "w": 1.12, "h": 2.60, "k": "front", "loose": 1},
		{"s": "e", "u": 4.35, "w": 1.20, "h": 2.30, "k": "open"}],
		{"up": ["paint", PAINT.hall], "low": ["varnish", Color(0.25, 0.15, 0.10)], "wood": DARKWOOD, "floor": ["checker", Color(0.80, 0.80, 0.78)], "skip": "n"})
	b.use("paint", PAINT.hall)
	b.wall(Vector2(6.28, 0), Vector2(10.0, 0), 0.0, -LOW)
	b.solid(Vector3(8.14, 1.75, -0.07), Vector3(3.8, 3.5, 0.14))
	b.use("limewash", plaster)
	for q in [[6.28, 1.30, 10.0, 6.0], [9.60, 0.0, 10.0, 1.30], [6.28, 0.0, 6.52, 1.30]]:
		b.quad(Vector3(q[0], H, q[1]), Vector3(q[2], H, q[1]), Vector3(q[2], H, q[3]), Vector3(q[0], H, q[3]))
	b.solid(Vector3(8.14, H + 0.06, 3.70), Vector3(3.72, 0.12, 4.60))
	k.rug(8.14, 4.0, 1.05, 2.9, 0.0, "rug_red")
	_frame_clock(6.28, 5.35, PI * 0.5)
	_table(6.50, 2.55, 0.90, 0.34, 0.82, WALNUT, PI * 0.5, 2)
	b.prop("Vase_4", Vector3(6.50, 0.82, 2.24), 0.0, 0.7, POT)
	k.leaf_ball(Vector3(6.50, 1.17, 2.22), 0.13, 7, 1, Color(0.95, 1.10, 0.85), 0.18)      # (green: bare twigs looked black in the lamplight)
	var great: Array = a.single("portrait_front", Vector3(6.28, 1.80, 2.55), PI * 0.5)      # her great-grandfather: he can be turned round
	great[1].picture(Vector3.ZERO, 0.60, 0.80, 0.0, 5)
	great = a.single("portrait_back", Vector3(6.28, 1.80, 2.55), PI * 0.5)
	_back_of_a_picture(great[0], great[1], 0.60, 0.80)
	for q in ["front_shut", "front_open"]:
		var d: Array = a.single(q, Vector3(8.14, 0, 6.0), PI)
		_front_door(d[0], 1.12, 2.60, q == "front_open", Color("2a1512"))
	b.prop("Peg_Rack", Vector3(9.38, 1.75, 6.0), PI, 1.0, Color(0.40, 0.33, 0.30))      # dark, like the door
	b.use("cloth", Color(0.10, 0.10, 0.12))
	b.lathe(Vector3(9.45, 1.22, 5.88), [Vector2(0.13, -0.62), Vector2(0.11, -0.3), Vector2(0.09, 0.2), Vector2(0.05, 0.42), Vector2(0.0, 0.46)], 9)
	b.prop("Bucket_Metal", Vector3(9.65, 0, 5.65), 0.4, 0.9)
	b.use("varnish", DARKWOOD)
	for i in 3:
		b.tube([Vector3(9.60 + i * 0.05, 0.1, 5.65), Vector3(9.56 + i * 0.09, 0.88, 5.60 + i * 0.05)], 0.016, 0.012, 6)
	_hanging(8.14, H, 3.7, 0.55, 1.15, 7.5)
	# the cellar door, under the high end of the stairs (owner 2027-01-02: in the east wall it led into the kitchen): four boards in a
	# frame, bars of iron and an old lock
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis.IDENTITY, Vector3(CELLAR_X, 0, 1.285))
	b.use("varnish", DARKWOOD)
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * 0.445, 1.01, 0.030), Vector3(0.09, 2.02, 0.075), 0.008)
	b.box(Vector3(0, 2.065, 0.034), Vector3(1.04, 0.11, 0.09), 0.010)
	b.box(Vector3(0, 0.02, 0.05), Vector3(0.98, 0.04, 0.13), 0.008)
	for i in 4:
		b.use("varnish", Color(0.36, 0.23, 0.145).darkened(0.07 * (i % 2)))
		b.box(Vector3(-0.30 + i * 0.20, 1.02, 0.020), Vector3(0.194, 1.96, 0.030), 0.006)
	b.use("iron", Color(0.36, 0.34, 0.33))
	for y in [0.42, 1.02, 1.66]:
		b.box(Vector3(-0.02, y, 0.041), Vector3(0.74, 0.070, 0.014), 0.004)
		b.lathe(Vector3(-0.395, y - 0.05, 0.045), [Vector2(0.016, 0), Vector2(0.016, 0.10)], 7)
	b.box(Vector3(0.28, 1.02, 0.060), Vector3(0.16, 0.21, 0.045), 0.018)
	b.tube([Vector3(0.22, 1.11, 0.070), Vector3(0.22, 1.22, 0.070), Vector3(0.34, 1.22, 0.070), Vector3(0.34, 1.11, 0.070)], 0.013, 0.013, 6)
	b.xf = keep
	# the kitchen
	b.group = "down"
	var kit := [10.28, 0.0, 15.6, 6.0]
	_room(kit, H, [{"s": "w", "u": 1.65, "w": 1.20, "h": 2.30, "k": "open"}, {"s": "s", "u": 2.5, "w": 1.35, "y": 1.0, "h": 1.45, "k": "window", "lace": 1}],
		{"up": ["paint", PAINT.kitchen], "low": ["paintwood", Color(0.36, 0.42, 0.36)], "dado": 1.1, "wood": Color(0.42, 0.33, 0.24), "floor": ["flagstone", Color(0.95, 0.90, 0.84)], "ceiling": ["limewash", Color(0.86, 0.82, 0.74)]})
	b.use("varnish", Color(0.28, 0.19, 0.13))
	for i in 4:
		b.box(Vector3(11.1 + i * 1.3, H - 0.10, 3.0), Vector3(0.17, 0.20, 6.0), 0.02)
	k.shelves(Vector3(12.15, 0, 0.0), 0.0, 1.9, 2.25, "jars", 5, Color(0.42, 0.33, 0.24), 0.30, 0.75)
	_pantry(14.5, 0.0)
	_range(15.6, 2.7)
	_table(12.75, 3.45, 2.2, 0.95, 0.78, Color(0.46, 0.34, 0.23))
	k.cup(Vector3(12.30, 0.78, 3.25), true)
	k.cup(Vector3(13.15, 0.78, 3.65), false)
	k.candles(Vector3(12.72, 0.78, 3.45), 0.75)
	_chair(12.30, 2.72, 0.05, Color(0.42, 0.31, 0.21))
	_chair(13.15, 4.18, PI - 0.25, Color(0.42, 0.31, 0.21))
	b.use("porcelain", Color(0.86, 0.85, 0.80))                       # the stone sink under the window
	b.box(Vector3(13.1, 0.80, 5.70), Vector3(1.15, 0.24, 0.52), 0.03)
	b.use("brick_red", Color(0.8, 0.75, 0.7))
	for s in [-0.45, 0.45]:
		b.box(Vector3(13.1 + s, 0.34, 5.72), Vector3(0.22, 0.68, 0.42))
	b.solid(Vector3(13.1, 0.5, 5.70), Vector3(1.2, 1.0, 0.55))
	b.use("iron", BRASS)
	b.tube([Vector3(13.1, 0.92, 5.93), Vector3(13.1, 1.12, 5.93), Vector3(13.1, 1.12, 5.74), Vector3(13.1, 1.07, 5.72)], 0.013, 0.013, 7)
	b.prop("Bucket_Wooden_1", Vector3(13.1, 0, 5.55), 0.4)
	b.prop("Bag", Vector3(15.15, 0, 5.45), 0.4, 0.9)
	b.prop("FarmCrate_Carrot", Vector3(14.35, 0, 5.60), PI, 0.9)
	b.prop("Barrel", Vector3(10.75, 0, 5.45), 0.0, 0.9)
	b.solid(Vector3(10.75, 0.4, 5.45), Vector3(0.6, 0.8, 0.6))
	b.solid(Vector3(14.8, 0.35, 5.55), Vector3(1.4, 0.7, 0.6))
	b.use("iron", IRON)
	b.tube([Vector3(11.4, 2.45, 4.3), Vector3(13.9, 2.45, 4.3)], 0.014, 0.014, 6)
	for i in 6:
		var px := 11.6 + i * 0.42
		b.use("iron", Color(2.0, 0.95, 0.5) if i % 2 == 0 else IRON)
		b.tube([Vector3(px, 2.45, 4.3), Vector3(px, 2.22, 4.3)], 0.006, 0.006, 4)
		b.lathe(Vector3(px, 2.05, 4.3), [Vector2(0.0, 0), Vector2(0.10 + 0.012 * i, 0.0), Vector2(0.115 + 0.012 * i, 0.07)], 14, Basis(Vector3(1, 0, 0), PI * 0.5))
	var sc: Array = a.single("scarf", Vector3(2.35, 0.50, 1.02), 0.0)
	_folded_scarf(sc[0])
	a.spawn("from_street", 8.14, 5.0, PI)
	a.spawn("witness", 7.25, 3.9, 1.1)
	a.spot("witness", 7.15, 3.75, 0.9)
	a.spot("stairs_sit", 9.50, 1.50, 0.0, RISE - 0.02)              # on the third step, his feet on the first
	a.spot("stairs_stand", 9.10, 2.42, -0.35)
	a.spot("garlic", 8.55, 2.95, 2.6)
	a.use("fireplace", 0.95, 2.9, "look", 0.8, 0.5, Vector3(0.45, 0.45, 2.9))
	a.use("piano", 3.05, 0.95, "look", 0.7, 1.1)
	a.use("scarf", 2.25, 1.66, "take", 0.95, 0.8, Vector3(2.35, 0.75, 1.02))
	a.use("parlour_books", 4.75, 0.85, "look", 0.8, 1.4)
	a.use("front_door", 8.14, 5.45, "door", 0.95, 1.4, Vector3(8.14, 1.4, 5.85))
	a.use("clock", 6.95, 5.3, "look", 0.7, 1.8)
	a.use("portrait", 7.18, 2.55, "look", 0.75, 1.5, Vector3(6.36, 1.80, 2.55))
	# the visit: three on the step, a parasol on the pavement, and where they sit afterwards
	a.spot("visit_thin", 8.10, 6.78, PI)
	a.spot("visit_grey", 7.60, 7.26, PI - 0.25)
	a.spot("visit_soldier", 8.66, 7.22, PI + 0.25)
	a.spot("visit_parasol", 9.55, 8.75, PI + 0.30, -0.45)
	a.spot("at_the_door", 8.14, 4.85, 0.0)
	a.spots["thin_sit"] = [Vector3(1.75, LOW - 0.02, 1.75), 0.9]
	a.spots["grey_sit"] = [Vector3(4.35, LOW - 0.02, 4.55), PI]
	a.spot("soldier_stand", 1.05, 4.55, 1.35)
	a.spot("parlour_you", 3.35, 2.05, -1.35)
	a.spawn("parlour", 3.75, 2.35, -1.45)
	a.spot("door_he_tries", 8.14, 5.40, 0.0)
	a.spot("at_portrait", 7.05, 2.55, -PI * 0.5)
	a.spot("lilith_he", 7.55, 3.55, -2.7)
	a.spot("silver", 9.15, 14.35, PI + 0.35, -0.45)            # across the road, under the lamp
	a.use("cellar_door", CELLAR_X + 0.10, 1.80, "door", 0.7, 1.2, Vector3(CELLAR_X + 0.10, 1.2, 1.40))
	a.use("pantry", 14.5, 1.0, "look", 0.8, 1.3)
	a.use("shelves", 12.15, 0.85, "look", 0.8, 1.5)
	a.use("stove", 14.65, 2.7, "look", 0.8, 0.9)
	a.use("table", 11.42, 3.45, "look", 0.85, 1.0, Vector3(12.30, 0.98, 3.25))

func _piano(x: float, z: float) -> void:
	b.use("varnish", Color(0.13, 0.075, 0.05))
	b.box(Vector3(x, 0.66, z + 0.16), Vector3(1.50, 1.26, 0.28), 0.015)
	b.box(Vector3(x, 1.285, z + 0.17), Vector3(1.58, 0.04, 0.36), 0.012)
	b.box(Vector3(x, 0.66, z + 0.42), Vector3(1.50, 0.12, 0.30), 0.012)
	for s in [-1.0, 1.0]:
		b.box(Vector3(x + s * 0.72, 0.36, z + 0.42), Vector3(0.07, 0.72, 0.26), 0.012)
		b.box(Vector3(x + s * 0.735, 0.76, z + 0.42), Vector3(0.05, 0.12, 0.30), 0.012)
	b.box(Vector3(x, 1.0, z + 0.315), Vector3(1.10, 0.32, 0.025), 0.01)
	b.use("porcelain", Color(0.90, 0.87, 0.78))
	b.box(Vector3(x, 0.728, z + 0.48), Vector3(1.36, 0.022, 0.15), 0.002)
	b.use("varnish", Color(0.03, 0.03, 0.035))
	for i in 52:
		b.box(Vector3(x - 0.68 + (i + 0.5) * 1.36 / 52.0 + 0.013, 0.7405, z + 0.48), Vector3(0.0016, 0.001, 0.15))
		if i % 7 in [0, 1, 3, 4, 5]:
			b.box(Vector3(x - 0.68 + (i + 1) * 1.36 / 52.0, 0.746, z + 0.452), Vector3(0.012, 0.014, 0.090), 0.002)
	b.use("sack", Color(1.35, 1.25, 1.02))
	b.box(Vector3(x - 0.13, 0.97, z + 0.345), Vector3(0.22, 0.29, 0.004), 0.0, Basis(Vector3(1, 0, 0), -0.12))
	b.box(Vector3(x + 0.11, 0.97, z + 0.347), Vector3(0.22, 0.29, 0.004), 0.0, Basis(Vector3(1, 0, 0), -0.12) * Basis(Vector3(0, 0, 1), 0.02))
	b.solid(Vector3(x, 0.65, z + 0.28), Vector3(1.55, 1.3, 0.58))
	b.use("varnish", Color(0.13, 0.075, 0.05))                         # the stool
	b.lathe(Vector3(x, 0, z + 1.02), [Vector2(0.17, 0), Vector2(0.16, 0.03), Vector2(0.04, 0.07), Vector2(0.03, 0.2), Vector2(0.05, 0.40), Vector2(0.18, 0.44)], 14)
	b.use("cloth", Color(0.25, 0.05, 0.06))
	b.lathe(Vector3(x, 0.44, z + 1.02), [Vector2(0.18, 0), Vector2(0.195, 0.03), Vector2(0.17, 0.055), Vector2(0, 0.062)], 16)
	b.solid(Vector3(x, 0.3, z + 1.02), Vector3(0.36, 0.6, 0.36))

func _folded_scarf(q) -> void:
	q.use("cloth", Color(0.36, 0.05, 0.07))
	for i in 4:
		q.box(Vector3(0.01 * (i % 2), 0.018 + i * 0.028, 0.008 * i), Vector3(0.28 - i * 0.012, 0.030, 0.19), 0.013, Basis(Vector3.UP, 0.12 * i))
	q.box(Vector3(0.10, -0.09, 0.13), Vector3(0.10, 0.24, 0.018), 0.007, Basis(Vector3(1, 0, 0), 0.12))
	for i in 6:
		q.box(Vector3(0.06 + i * 0.016, -0.24, 0.147), Vector3(0.006, 0.07, 0.006))

func _pantry(x: float, z: float) -> void:
	b.use("paintwood", Color(0.42, 0.46, 0.38))
	b.box(Vector3(x, 1.10, z + 0.26), Vector3(1.30, 2.20, 0.50), 0.012)
	b.sweep(Vector3(x - 0.68, 2.18, z + 0.51), Vector3(x + 0.68, 2.18, z + 0.51), Vector3(0, 0, 1), [Vector2(-0.5, 0), Vector2(0.01, 0), Vector2(0.06, 0.06), Vector2(0.06, 0.11), Vector2(-0.5, 0.13)])
	for s in [-1.0, 1.0]:
		for q in [[0.55, 0.84], [1.58, 1.04]]:
			b.box(Vector3(x + s * 0.32, q[0], z + 0.515), Vector3(0.58, q[1], 0.025), 0.006)
			b.box(Vector3(x + s * 0.32, q[0], z + 0.530), Vector3(0.40, q[1] - 0.18, 0.02), 0.012)
	b.use("iron", BRASS)
	for s in [-1.0, 1.0]:
		b.lathe(Vector3(x + s * 0.06, 1.20, z + 0.53), [Vector2(0.012, 0), Vector2(0.018, 0.02), Vector2(0, 0.03)], 8, Basis(Vector3(1, 0, 0), PI * 0.5))
	k.loaf(Vector3(x - 0.3, 2.33, z + 0.30), 1.1)
	b.prop("Pot_1_Lid", Vector3(x + 0.25, 2.33, z + 0.25), 0.3, 0.8)
	b.solid(Vector3(x, 1.1, z + 0.26), Vector3(1.32, 2.2, 0.55))

func _range(x: float, z: float) -> void:                              # the kitchen range, cold for days, against an east wall
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, 0, z))
	b.use("brick_brown", Color(0.62, 0.56, 0.52))
	b.wall(Vector2(-1.05, 0.12), Vector2(1.05, 0.12), 0, 3.2)
	b.use("iron", Color(0.30, 0.31, 0.33))
	b.box(Vector3(0, 0.44, 0.44), Vector3(1.40, 0.80, 0.62), 0.02)
	b.box(Vector3(0, 0.87, 0.45), Vector3(1.48, 0.05, 0.68), 0.015)
	for q in [[-0.42, 0.46, 0.40], [0.42, 0.46, 0.40], [0.0, 0.46, 0.30]]:
		b.box(Vector3(q[0], q[1], 0.765), Vector3(q[2], 0.44, 0.03), 0.012)
	for q in [[-0.40, 0.32], [0.0, 0.32], [0.40, 0.32], [-0.2, 0.58], [0.22, 0.58]]:
		b.lathe(Vector3(q[0], 0.895, q[1]), [Vector2(0.11, 0), Vector2(0.11, 0.008), Vector2(0.03, 0.008), Vector2(0.03, 0.014), Vector2(0, 0.014)], 14)
	b.tube([Vector3(0.5, 0.9, 0.25), Vector3(0.5, 3.2, 0.22)], 0.09, 0.09, 12)
	b.use("iron", BRASS)
	b.tube([Vector3(-0.72, 0.80, 0.84), Vector3(0.72, 0.80, 0.84)], 0.014, 0.014, 7)
	for s in [-0.68, 0.68]:
		b.tube([Vector3(s, 0.80, 0.76), Vector3(s, 0.80, 0.84)], 0.012, 0.012, 6)
	b.prop("Pot_1_Lid", Vector3(-0.38, 0.90, 0.42), 0.3, 0.75)
	b.use("iron", Color(0.40, 0.41, 0.43))
	b.lathe(Vector3(0.22, 0.90, 0.55), [Vector2(0.11, 0), Vector2(0.13, 0.05), Vector2(0.10, 0.13), Vector2(0.05, 0.16), Vector2(0.015, 0.17), Vector2(0.02, 0.19), Vector2(0, 0.195)], 14)
	b.tube([Vector3(0.12, 1.05, 0.55), Vector3(0.22, 1.20, 0.55), Vector3(0.32, 1.05, 0.55)], 0.009, 0.009, 6)
	b.solid(Vector3(0, 0.6, 0.45), Vector3(1.5, 1.2, 0.75))
	b.xf = keep

# ---------------------------------------------------------------- The Crooked Lantern

func _bar() -> void:
	const H := 3.5
	var r := [0.0, 0.0, 13.0, 8.6]
	_room(r, H, [
		{"s": "s", "u": 6.4, "w": 1.20, "h": 2.45, "k": "front", "paint": Color("2a0f0d")},
		{"s": "s", "u": 3.6, "w": 1.5, "y": 0.95, "h": 1.55, "k": "window", "drapes": Color(0.23, 0.05, 0.05), "lace": 1, "open": 0.55},
		{"s": "s", "u": 9.4, "w": 1.5, "y": 0.95, "h": 1.55, "k": "window", "drapes": Color(0.23, 0.05, 0.05), "lace": 1, "open": 0.55}],
		{"up": ["damask", Color(0.34, 0.12, 0.10)], "low": ["varnish", Color(0.20, 0.12, 0.075)], "dado": 1.35, "wood": DARKWOOD, "floor": ["floor", Color(0.66, 0.58, 0.52)], "ceiling": ["limewash", Color(0.62, 0.52, 0.38)]})
	b.use("varnish", Color(0.17, 0.105, 0.07))
	for i in 6:
		b.box(Vector3(1.2 + i * 2.12, H - 0.14, 4.3), Vector3(0.24, 0.28, 8.6), 0.03)
	b.box(Vector3(6.5, H - 0.36, 3.3), Vector3(13.0, 0.22, 0.24), 0.03)
	for x in [3.3, 9.6]:
		b.box(Vector3(x, (H - 0.4) * 0.5, 3.3), Vector3(0.24, H - 0.4, 0.24), 0.03)
		b.solid(Vector3(x, 1.5, 3.3), Vector3(0.26, 3.0, 0.26))
		k.wall_lamp(Vector3(x, 2.1, 3.42), 0.8, 5.5)
	# the long bar
	var y := 1.08
	b.use("varnish", Color(0.24, 0.13, 0.08))
	b.box(Vector3(5.9, y * 0.5, 2.05), Vector3(6.8, y - 0.05, 0.62), 0.012)
	b.box(Vector3(5.9, y, 2.08), Vector3(7.0, 0.07, 0.80), 0.022)
	for i in 8:
		b.box(Vector3(2.95 + i * 0.845, 0.56, 2.375), Vector3(0.64, 0.66, 0.03), 0.018)
	b.box(Vector3(5.9, 0.09, 2.40), Vector3(6.85, 0.18, 0.06), 0.015)
	b.use("iron", BRASS)
	b.tube([Vector3(2.5, 0.22, 2.62), Vector3(9.3, 0.22, 2.62)], 0.024, 0.024, 8)
	for i in 6:
		b.tube([Vector3(2.7 + i * 1.28, 0.22, 2.62), Vector3(2.7 + i * 1.28, 0.16, 2.42)], 0.014, 0.014, 6)
	b.solid(Vector3(5.9, 0.6, 2.06), Vector3(7.0, 1.25, 0.8))
	b.solid(Vector3(2.0, 0.6, 1.05), Vector3(0.12, 1.2, 1.7))
	for i in 3:                                                        # the pump handles
		b.use("iron", BRASS)
		b.lathe(Vector3(5.2 + i * 0.22, y + 0.035, 1.92), [Vector2(0.04, 0), Vector2(0.03, 0.06), Vector2(0.018, 0.14)], 9)
		b.use("porcelain", [Color(0.9, 0.88, 0.8), Color(0.16, 0.25, 0.34), Color(0.36, 0.08, 0.07)][i])
		b.lathe(Vector3(5.2 + i * 0.22, y + 0.17, 1.92), [Vector2(0.018, 0), Vector2(0.026, 0.09), Vector2(0.020, 0.20), Vector2(0, 0.23)], 9)
	for q in [[3.3, 2.15], [6.6, 2.2], [7.4, 2.05], [8.3, 2.25]]:
		b.prop("Mug", Vector3(q[0], y + 0.045, q[1]), q[0] * 3.0, 0.8)
	b.prop("CandleStick_Triple", Vector3(4.35, y + 0.035, 1.98), 0.2, 0.9)
	for i in 3:
		k.flame(Vector3(4.35 + (i - 1) * 0.155, y + 0.45, 1.98 - (i - 1) * 0.03), 0.05)
	k.lamp(Vector3(4.35, y + 0.62, 2.1), 0.45, 3.5, Color("ffa54e"), "candle")
	# the back bar: shelves of bottles round an old mirror
	k.shelves(Vector3(3.75, 0, 0.0), 0.0, 2.3, 2.75, "bottles", 5, Color(0.22, 0.125, 0.08), 0.32, 0.95)
	k.shelves(Vector3(8.05, 0, 0.0), 0.0, 2.3, 2.75, "bottles", 5, Color(0.22, 0.125, 0.08), 0.32, 0.95)
	b.use("varnish", Color(0.22, 0.125, 0.08))
	b.box(Vector3(5.9, 0.50, 0.18), Vector3(1.96, 1.0, 0.34), 0.012)
	k.picture(Vector3(5.9, 1.85, 0.0), 1.5, 1.05, 0.0, 0)
	b.prop("Barrel_Holder", Vector3(1.05, 0, 0.55), 0.0, 1.05)
	b.solid(Vector3(1.05, 0.6, 0.5), Vector3(1.4, 1.2, 0.8))
	# the corner fireplace, burning
	_fireplace(Vector3(13.0, 0, 3.1), -PI * 0.5, true, "rubble", Color(0.62, 0.58, 0.54), 2.3, H)
	b.prop("Mug", Vector3(12.45, 1.165, 2.5), 0.4)
	b.prop("Vase_4", Vector3(12.45, 1.165, 3.7), 0.0, 0.5, POT)
	k.picture(Vector3(12.53, 1.95, 3.1), 0.95, 0.62, -PI * 0.5, 3)
	k.rug(6.4, 5.1, 2.6, 3.4, 0.0, "rug_red", PI * 0.5)
	# tables; people sit at them (spots)
	var seats := [[2.2, 4.6], [2.4, 7.0], [10.6, 4.9], [10.8, 7.2]]
	for i in 4:
		_table(seats[i][0], seats[i][1], 1.15, 0.85, 0.76, Color(0.30, 0.18, 0.11), 0.08 * (i - 1))
		for q in 2:
			_chair(seats[i][0] + (q * 2 - 1) * 0.86, seats[i][1] + 0.05 * q, -(q * 2 - 1) * PI * 0.5, Color(0.26, 0.155, 0.095), Color(0.20, 0.08, 0.05))
			b.prop("Mug", Vector3(seats[i][0] + (q * 2 - 1) * 0.30, 0.765, seats[i][1] + 0.12), q * 3.0 + i, 0.8)
		b.prop("Candle_1" if i % 2 else "Candle_2", Vector3(seats[i][0], 0.765, seats[i][1] - 0.12), 0.0, 0.9)
		k.flame(Vector3(seats[i][0], 0.765 + (0.13 if i % 2 else 0.23), seats[i][1] - 0.12), 0.05)
		k.lamp(Vector3(seats[i][0], 1.18, seats[i][1] - 0.1), 0.42, 3.4, Color("ffa54e"), "candle")
		k.lamps[-1]["shadow"] = false
	_hanging(6.4, H - 0.3, 5.0, 0.45, 1.25, 8.0)
	k.wall_lamp(Vector3(11.4, 2.1, 0.0), 0.8, 5.0)
	# a dart board, a stuffed coat rack, old pictures
	k.picture(Vector3(0.0, 1.95, 4.4), 0.95, 0.65, PI * 0.5, 2)
	k.picture(Vector3(0.0, 1.95, 6.6), 0.55, 0.72, PI * 0.5, 6)
	k.picture(Vector3(13.0, 1.95, 6.2), 0.95, 0.65, -PI * 0.5, 1)
	b.prop("Peg_Rack", Vector3(8.4, 1.85, 8.6), PI)
	b.prop("Barrel", Vector3(12.4, 0, 0.7), 0.3)
	b.prop("Crate_Wooden", Vector3(11.4, 0, 0.6), 0.1)
	b.solid(Vector3(11.9, 0.45, 0.6), Vector3(1.9, 0.9, 1.0))
	_stool_row([3.2, 4.4, 6.9, 8.6], 2.98)
	_outlook(6.5, 8.8, 0.15)
	a.spawn("from_street", 6.6, 7.6, PI)
	a.use("bar_exit", 6.6, 7.95, "door", 0.95, 1.4, Vector3(6.6, 1.4, 8.4))
	a.spot("keeper", 5.6, 1.10, 0.0)
	a.spot("patron_0", 2.2 - 0.86, 4.6, PI * 0.5)
	a.spot("patron_1", 10.6 + 0.86, 4.95, -PI * 0.5)
	a.spot("patron_2", 2.4 + 0.86, 7.05, -PI * 0.5)
	a.spot("patron_3", 8.6, 2.98, PI)
	a.spot("patron_4", 10.8 - 0.86, 7.2, PI * 0.5)
	a.bounds = AABB(Vector3(0, -1, 0), Vector3(13, 4, 8.6))
	a.look = {"indoor": true, "ambient": Color("8a7f70"), "amb": 0.42, "ambient_night": Color("4a3a30"), "amb_night": 0.36, "dust": 1.0, "mist": 0.045, "cover": 0.5, "sun": 1.1, "exposure": 1.12}

func _stool_row(xs: Array, z: float) -> void:
	for x in xs:
		b.use("varnish", Color(0.26, 0.155, 0.095))
		b.lathe(Vector3(x, 0.68, z), [Vector2(0.0, 0.0), Vector2(0.17, 0), Vector2(0.18, 0.02), Vector2(0.17, 0.045), Vector2(0, 0.04)], 14)
		for i in 4:
			var t := TAU * i / 4.0 + 0.4
			b.tube([Vector3(x + cos(t) * 0.20, 0, z + sin(t) * 0.20), Vector3(x + cos(t) * 0.11, 0.69, z + sin(t) * 0.11)], 0.016, 0.018, 6)
		b.lathe(Vector3(x, 0.26, z), [Vector2(0.165, 0), Vector2(0.18, 0.008), Vector2(0.165, 0.016)], 14)
		b.solid(Vector3(x, 0.35, z), Vector3(0.34, 0.7, 0.34))

# ---------------------------------------------------------------- the cigar shop and its storeroom

func _cigar_shop() -> void:
	const H := 3.1
	var shop := [0.0, 0.0, 7.6, 6.2]
	_room(shop, H, [
		{"s": "s", "u": 4.4, "w": 1.05, "h": 2.35, "k": "front", "paint": Color("1c3a30")},
		{"s": "s", "u": 1.7, "w": 1.9, "y": 0.72, "h": 1.75, "k": "window", "paint": Color("1c3a30")},
		{"s": "e", "u": 1.6, "w": 0.95, "h": 2.1, "k": "door", "open": 1.6, "hinge": 1.0}],
		{"up": ["damask", Color(0.16, 0.25, 0.19)], "low": ["varnish", Color(0.27, 0.155, 0.09)], "dado": 1.1, "wood": Color(0.30, 0.17, 0.10), "floor": ["floor", Color(0.80, 0.70, 0.62)], "ceiling": ["limewash", Color(0.78, 0.70, 0.54)]})
	# the counter, glass in front, boxes lit inside
	b.use("varnish", Color(0.31, 0.175, 0.10))
	b.box(Vector3(3.3, 0.16, 1.75), Vector3(3.9, 0.32, 0.62), 0.012)
	b.box(Vector3(3.3, 0.95, 1.75), Vector3(4.0, 0.05, 0.70), 0.014)
	for i in 5:
		b.box(Vector3(1.37 + i * 0.965, 0.62, 2.05), Vector3(0.05, 0.62, 0.04), 0.008)
	b.box(Vector3(3.3, 0.62, 1.45), Vector3(3.9, 0.62, 0.03))
	b.box(Vector3(3.3, 0.62, 1.72), Vector3(3.8, 0.02, 0.50))
	for i in 9:
		k.cigar_box(Vector3(1.62 + i * 0.42, 0.325, 1.80), i % 2 == 0)
		k.cigar_box(Vector3(1.62 + i * 0.42, 0.635, 1.80), i % 3 != 0)
	b.solid(Vector3(3.3, 0.6, 1.75), Vector3(4.0, 1.2, 0.72))
	b.use("iron", BRASS)                                              # the till
	b.box(Vector3(4.75, 1.14, 1.72), Vector3(0.36, 0.32, 0.34), 0.03)
	b.box(Vector3(4.75, 1.34, 1.66), Vector3(0.30, 0.13, 0.12), 0.02)
	for i in 8:
		b.lathe(Vector3(4.63 + (i % 4) * 0.08, 1.24 + (i / 4) * 0.05, 1.90 - (i / 4) * 0.03), [Vector2(0.014, 0), Vector2(0.014, 0.012), Vector2(0, 0.014)], 7, Basis(Vector3(1, 0, 0), 1.0))
	k.oil_lamp(Vector3(1.75, 0.975, 1.70), 0.95, 6.0)
	k.jar(Vector3(2.3, 0.975, 1.66), 1.5)
	k.jar(Vector3(2.55, 0.975, 1.70), 1.3)
	k.shelves(Vector3(1.55, 0, 0.0), 0.0, 2.2, 2.65, "cigars", 6, Color(0.28, 0.16, 0.095), 0.32, 0.72)
	k.shelves(Vector3(4.05, 0, 0.0), 0.0, 2.2, 2.65, "cigars", 6, Color(0.28, 0.16, 0.095), 0.32, 0.72)
	k.shelves(Vector3(0.0, 0, 4.1), PI * 0.5, 2.0, 2.4, "cigars", 5, Color(0.28, 0.16, 0.095), 0.30, 0.6)
	_table(5.3, 3.95, 1.2, 0.75, 0.74, Color(0.30, 0.17, 0.10))
	for i in 3:
		k.cigar_box(Vector3(4.95 + i * 0.34, 0.75, 3.95), true)
	k.rug(2.9, 3.9, 2.4, 1.6, 0.0, "rug_green")
	b.use("varnish", Color(0.18, 0.09, 0.05))                          # the carved figure by the door
	b.lathe(Vector3(6.9, 0, 5.4), [Vector2(0.24, 0), Vector2(0.24, 0.16), Vector2(0.17, 0.2), Vector2(0.20, 0.6), Vector2(0.14, 0.95), Vector2(0.21, 1.25), Vector2(0.07, 1.38), Vector2(0.10, 1.5), Vector2(0.09, 1.62), Vector2(0.17, 1.66), Vector2(0.09, 1.78), Vector2(0, 1.80)], 12)
	b.solid(Vector3(6.9, 0.8, 5.4), Vector3(0.45, 1.6, 0.45))
	k.sign_text("Marrow & Sons", Vector3(2.8, 2.755, 0.42), 0.15, Color(0.85, 0.66, 0.30))
	_hanging(3.2, H, 3.6, 0.40, 1.45, 7.5)
	k.wall_lamp(Vector3(6.3, 2.05, 0.0), 0.95, 5.5)
	k.picture(Vector3(7.6, 1.8, 4.0), 0.80, 0.56, -PI * 0.5, 1)
	# the storeroom
	var st := [7.88, 0.0, 13.2, 6.2]
	_room(st, H, [{"s": "w", "u": 4.6, "w": 0.95, "h": 2.1, "k": "open"}],
		{"up": ["brick_brown", Color(0.72, 0.66, 0.60)], "low": ["brick_brown", Color(0.62, 0.56, 0.52)], "dado": 0.0, "skirt": 0.0, "wood": Color(0.34, 0.24, 0.17), "floor": ["deck", Color(0.80, 0.70, 0.60)], "ceiling": ["deck", Color(0.55, 0.45, 0.36)], "cornice": Color(0.5, 0.42, 0.34)})
	b.use("varnish", Color(0.28, 0.19, 0.13))
	for i in 4:
		b.box(Vector3(8.5 + i * 1.4, H - 0.10, 3.1), Vector3(0.16, 0.20, 6.2), 0.02)
	for r2 in 3:                                                       # tobacco leaves hung up to dry
		var z := 2.9 + r2 * 1.0
		b.use("varnish", Color(0.34, 0.24, 0.17))
		b.tube([Vector3(9.4, 2.62, z), Vector3(13.1, 2.62, z)], 0.016, 0.016, 6)
		for i in 17:
			var x := 9.6 + i * 0.205
			for q in 3:
				var s := k.rng.randf_range(0.17, 0.25) as float
				var t: float = k.rng.randf() * PI
				k.card(Vector3(x, 2.60 - s * 1.05, z), Vector3(cos(t), 0, sin(t)) * s * 0.55, Vector3(0, -s, 0), 0, Color(0.60, 0.42, 0.24), 0.25)
	for q in [[12.65, 5.65, 0.0], [11.9, 5.7, 0.4], [12.7, 4.85, 1.0]]:
		b.prop("Barrel", Vector3(q[0], 0, q[1]), q[2])
		b.solid(Vector3(q[0], 0.45, q[1]), Vector3(0.65, 0.9, 0.65))
	b.prop("Barrel", Vector3(12.3, 0.9, 5.65), 0.7, 0.92)
	b.prop("Crate_Wooden", Vector3(8.45, 0, 5.6), 0.05)
	b.prop("Crate_Wooden", Vector3(9.4, 0, 5.65), -0.1)
	b.prop("Crate_Wooden", Vector3(8.85, 0.86, 5.62), 0.25, 0.9)
	b.prop("Bag", Vector3(10.3, 0, 5.7), 0.5)
	b.prop("Bag", Vector3(10.75, 0, 5.55), 2.0, 0.9)
	b.solid(Vector3(9.4, 0.7, 5.65), Vector3(3.2, 1.4, 1.0))
	# the cot she wakes up on
	b.use("varnish", Color(0.34, 0.24, 0.17))
	for s in [-1.0, 1.0]:
		b.box(Vector3(12.0, 0.36, 0.95 + s * 0.40), Vector3(1.95, 0.06, 0.05), 0.012)
		for e in [-0.90, 0.90]:
			b.tube([Vector3(12.0 + e - 0.10 * s, 0, 0.95 + s * 0.44), Vector3(12.0 + e + 0.10 * s, 0.42, 0.95 - s * 0.38)], 0.022, 0.022, 6)
	b.use("sack", Color(1.05, 1.0, 0.86))
	b.box(Vector3(12.0, 0.40, 0.95), Vector3(1.90, 0.09, 0.78), 0.03)
	b.use("cloth", Color(0.88, 0.84, 0.74))
	b.box(Vector3(12.72, 0.50, 0.95), Vector3(0.36, 0.13, 0.62), 0.05)
	b.use("cloth", Color(0.20, 0.22, 0.17))
	b.box(Vector3(11.45, 0.46, 0.97), Vector3(0.75, 0.07, 0.86), 0.03)
	b.solid(Vector3(12.0, 0.3, 0.95), Vector3(2.0, 0.6, 0.9))
	b.prop("Stool", Vector3(10.55, 0, 1.45), 0.3, 0.85)
	_table(10.2, 0.42, 0.7, 0.45, 0.72, Color(0.34, 0.24, 0.17))
	k.oil_lamp(Vector3(10.2, 0.72, 0.42), 1.0, 6.0)
	k.shelves(Vector3(8.6, 0, 0.0), 0.0, 1.2, 2.0, "jars", 4, Color(0.34, 0.24, 0.17), 0.30)
	k.wall_lamp(Vector3(13.2, 2.1, 3.0), 0.0, 1.0)
	k.lamps[-1]["energy"] = 0.5
	k.lamps[-1]["pos"] = Vector3(12.75, 1.9, 3.0)
	k.lamps[-1]["range"] = 4.5
	_outlook(4.0, 6.4, 0.15)
	a.spawn("from_harbor", 3.2, 5.3, PI)
	a.spawn("storeroom", 11.6, 1.75, -PI * 0.6)
	a.spawn("witness_shop", 4.05, 4.4, PI)
	a.spawn("keeper_stool", 10.55, 1.45, 1.3)
	a.spot("witness_shop", 4.05, 4.3, PI * 0.9)
	a.spot("keeper", 3.2, 1.0, 0.0)
	a.spot("keeper_stool", 10.55, 1.45, 1.25)
	a.spot("cot", 12.0, 0.95, 0.0)
	a.spots["cot_lie"] = [Vector3(12.0, 0.46, 0.95), -PI * 0.5]
	a.spots["cot_sit"] = [Vector3(12.0, 0.02, 1.35), 0.0]
	a.spots["cot_shot"] = [Vector3(12.02, 1.62, 1.98), Vector3(12.52, 0.58, 0.88), 42.0]
	a.use("cigar_exit", 3.2, 5.55, "door", 0.95, 1.4, Vector3(3.2, 1.4, 6.05))
	a.bounds = AABB(Vector3(0, -1, 0), Vector3(13.2, 4, 6.2))
	a.look = {"indoor": true, "ambient": Color("7d8478"), "amb": 0.42, "ambient_night": Color("4a4c42"), "amb_night": 0.72, "dust": 1.0, "mist": 0.050, "cover": 0.6, "sun": 1.1, "exposure": 1.32}

# ---------------------------------------------------------------- the bakery

func _bakery() -> void:
	const H := 3.1
	var r := [0.0, 0.0, 7.4, 6.0]
	_room(r, H, [
		{"s": "s", "u": 5.4, "w": 1.05, "h": 2.35, "k": "front", "paint": Color("1f4034")},
		{"s": "s", "u": 2.4, "w": 2.1, "y": 0.72, "h": 1.75, "k": "window", "paint": Color("1f4034")}],
		{"up": ["flowerpaper", Color(1.0, 0.92, 0.78)], "low": ["paintwood", Color(0.33, 0.44, 0.38)], "dado": 1.15, "wood": Color(0.40, 0.29, 0.19), "floor": ["checker", Color(1, 0.97, 0.92)], "ceiling": ["limewash", Color(0.92, 0.88, 0.78)]})
	b.use("paintwood", Color(0.33, 0.44, 0.38))
	b.box(Vector3(3.6, 0.48, 2.1), Vector3(4.4, 0.92, 0.60), 0.012)
	for i in 5:
		b.box(Vector3(1.84 + i * 0.88, 0.50, 2.415), Vector3(0.66, 0.62, 0.03), 0.016)
	b.use("porcelain", Color(0.88, 0.86, 0.82))
	b.box(Vector3(3.6, 0.96, 2.1), Vector3(4.55, 0.05, 0.72), 0.014)
	b.solid(Vector3(3.6, 0.6, 2.1), Vector3(4.55, 1.2, 0.72))
	for i in 9:
		k.loaf(Vector3(1.75 + i * 0.30, 0.985, 2.05 + 0.10 * (i % 2)), 0.95)
	b.prop("FarmCrate_Apple", Vector3(5.2, 0.985, 2.1), 0.1, 0.8)
	b.use("iron", BRASS)                                              # the scales
	b.lathe(Vector3(4.55, 0.985, 2.05), [Vector2(0.09, 0), Vector2(0.09, 0.015), Vector2(0.018, 0.03), Vector2(0.014, 0.34), Vector2(0.03, 0.36), Vector2(0, 0.40)], 10)
	b.tube([Vector3(4.33, 1.31, 2.05), Vector3(4.77, 1.33, 2.05)], 0.008, 0.008, 5)
	for s in [-0.22, 0.22]:
		b.lathe(Vector3(4.55 + s, 1.14, 2.05), [Vector2(0.0, 0), Vector2(0.06, 0.008), Vector2(0.085, 0.03)], 12)
		for q in 3:
			var t := TAU * q / 3.0
			b.tube([Vector3(4.55 + s, 1.32, 2.05), Vector3(4.55 + s + cos(t) * 0.08, 1.17, 2.05 + sin(t) * 0.08)], 0.002, 0.002, 3)
	for y in [0.55, 1.05, 1.55, 2.05]:                                  # racks of bread behind the counter
		b.use("varnish", Color(0.42, 0.29, 0.18))
		b.box(Vector3(2.15, y, 0.24), Vector3(3.2, 0.035, 0.42), 0.006)
		for i in 9:
			k.loaf(Vector3(0.75 + i * 0.35 + 0.03 * sin(y * 9.0 + i), y + 0.02, 0.26), 0.85 + 0.25 * absf(sin(i * 2.1 + y)))
	for x in [0.55, 2.15, 3.75]:
		b.box(Vector3(x, 1.1, 0.24), Vector3(0.05, 2.2, 0.42), 0.008)
	b.solid(Vector3(2.15, 1.1, 0.24), Vector3(3.3, 2.2, 0.45))
	# the oven in the corner, its mouth glowing
	b.use("brick_red", Color(0.80, 0.72, 0.66))
	b.wall(Vector2(4.6, 1.05), Vector2(7.4, 1.05), 0, H, [[1.0, 1.8, 0.85, 1.35]], 0.35)
	b.use("iron", Color(0.34, 0.34, 0.35))
	b.box(Vector3(6.0, 1.42, 1.08), Vector3(0.98, 0.10, 0.08), 0.012)
	b.box(Vector3(6.0, 0.80, 1.12), Vector3(1.05, 0.08, 0.20), 0.012)
	for i in 6:
		k.flame(Vector3(5.72 + i * 0.11, 0.86, 0.80), 0.20 + 0.06 * (i % 3))
	b.use("iron", Color(0.1, 0.1, 0.1))
	b.quad(Vector3(5.6, 0.85, 0.70), Vector3(6.4, 0.85, 0.70), Vector3(6.4, 1.35, 0.70), Vector3(5.6, 1.35, 0.70))
	k.lamp(Vector3(6.0, 1.10, 1.28), 1.5, 5.5, Color("ff8a3a"), "fire")
	b.solid(Vector3(6.0, 1.5, 0.52), Vector3(2.8, 3.0, 1.1))
	b.prop("Bag", Vector3(6.95, 0, 1.55), 0.3)
	b.prop("Bag", Vector3(6.90, 0, 2.15), 1.8, 0.85)
	b.solid(Vector3(6.95, 0.4, 1.8), Vector3(0.7, 0.8, 1.2))
	_table(0.75, 4.0, 0.8, 0.8, 0.74, Color(0.42, 0.29, 0.18))
	_chair(0.75, 3.25, 0.0, Color(0.42, 0.29, 0.18), Color(0.25, 0.32, 0.26))
	_chair(0.80, 4.78, PI, Color(0.42, 0.29, 0.18), Color(0.25, 0.32, 0.26))
	k.cup(Vector3(0.62, 0.74, 3.9), true)
	b.prop("Table_Plate", Vector3(0.95, 0.745, 4.05), 0.0, 0.8)
	_hanging(3.2, H, 3.9, 0.35, 1.0, 6.5)
	k.picture(Vector3(0.0, 1.85, 4.0), 0.70, 0.50, PI * 0.5, 3)
	_outlook(3.7, 6.2, 0.15)
	a.spawn("from_street", 2.0, 5.1, PI)
	a.use("bakery_exit", 2.0, 5.35, "door", 0.95, 1.4, Vector3(2.0, 1.4, 5.85))
	a.bounds = AABB(Vector3(0, -1, 0), Vector3(7.4, 4, 6))
	a.look = {"indoor": true, "ambient": Color("a39a88"), "amb": 0.60, "ambient_night": Color("4c4438"), "amb_night": 0.42, "dust": 1.0, "mist": 0.030, "cover": 0.5, "sun": 1.4, "exposure": 1.05}

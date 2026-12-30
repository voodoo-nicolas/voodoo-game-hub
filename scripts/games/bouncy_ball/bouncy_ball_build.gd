extends RefCounted

## Ball Climb: the wall and the ledges as meshes, for any wall line (bouncy_ball_path.gd). The wall face is
## 0.7 m behind the ball's line, a ledge reaches 0.8 m in front of it.
## Ledges are made in their own frame (x = towards the player, z = along the wall), so sliding, turning and
## lifting them is only moving a node.

const Geo = preload("res://scripts/games/bouncy_ball/bouncy_ball_geo.gd")
const Mats = preload("res://scripts/games/bouncy_ball/bouncy_ball_mats.gd")
const Climb = preload("res://scripts/games/bouncy_ball/bouncy_ball_climb.gd")
const WALL := -0.70
const IN := -0.76
const OUT := 0.80
# Face shades (vertex colours): depth reads under any light (2026-12-12 look pass, kept).
const TOP := 1.0
const LIP := 1.08
const SIDE := 0.74
const CHAMFER_ := 0.55
const UNDER := 0.40
const END := 0.64
const FOOT := 0.55

## Where along the wall the mesh needs corners: straight parts are one step, bends every ~0.3 m.
static func cuts(path, a: float, b: float, step := 0.32) -> Array:
	var out: Array = [a]
	var s := a
	while s < b - 0.001:
		var e := minf(s + step, b)
		while e < b - 0.001 and path.uniform(s, e) and path.normal(s).dot(path.normal(e)) > 0.9999:
			e = minf(e + step, b)
		out.append(e)
		s = e
	return out

## A strip of wall standing on the line, `out` in front of it, from y0 to y1. Pictures fit a whole number of times.
static func wall(path, y0: float, y1: float, metres: float, out := WALL) -> Array:
	var g = Geo.new()
	var a: float = -path.ext_len
	var b: float = path.length + path.ext_len
	var cs := cuts(path, a, b)
	var run := 0.0
	var runs: Array = [0.0]
	for i in range(1, cs.size()):
		run += _p(path, cs[i], out, 0.0).distance_to(_p(path, cs[i - 1], out, 0.0))
		runs.append(run)
	var reps := maxf(1.0, roundf(run / metres)) if path.closed else run / metres
	var m := run / reps
	var rows := maxi(1, int(ceil((y1 - y0) / 12.0)))
	for j in rows:
		var ya := lerpf(y0, y1, float(j) / rows)
		var yb := lerpf(y0, y1, float(j + 1) / rows)
		for i in cs.size() - 1:
			var p0 := _p(path, cs[i], out, 0.0)
			var p1 := _p(path, cs[i + 1], out, 0.0)
			var n0 := _n(path, cs[i])
			var n1 := _n(path, cs[i + 1])
			var up := Vector3.UP
			var u0: float = runs[i] / m
			var u1: float = runs[i + 1] / m
			g._v3(p0 + up * ya, p1 + up * yb, p1 + up * ya, n0, n1, n1, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(u0, -ya / m), Vector2(u1, -yb / m), Vector2(u1, -ya / m))
			g._v3(p0 + up * ya, p0 + up * yb, p1 + up * yb, n0, n0, n1, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(u0, -ya / m), Vector2(u0, -yb / m), Vector2(u1, -yb / m))
		if not path.closed:   # an open wall has thick ends
			for q in [[a, -1.0], [b, 1.0]]:
				var e0 := _p(path, q[0], out, 0.0)
				var nn := _n(path, q[0])
				var e1 := e0 - nn * 1.6
				g.quad(e0 + Vector3.UP * ya, e1 + Vector3.UP * ya, e1 + Vector3.UP * yb, e0 + Vector3.UP * yb, Color(0.7, 0.7, 0.7), Vector3(-nn.z, 0, nn.x) * float(q[1]),
					[Vector2(0, -ya / m), Vector2(1.6 / m, -ya / m), Vector2(1.6 / m, -yb / m), Vector2(0, -yb / m)])
	return [g, m]

static func _p(path, s: float, out: float, y: float) -> Vector3:
	return path.at(s, out, y)

static func _n(path, s: float) -> Vector3:
	var q: Vector2 = path.normal(s)
	return Vector3(q.x, 0, q.y)

## A moulding all along the wall: a profile [[out, y], ...] from top to bottom, for bands, cornices, kerbs.
static func moulding(path, prof: Array, col: Color, g = null) -> Object:
	if g == null:
		g = Geo.new()
	var cs := cuts(path, -path.ext_len, path.length + path.ext_len, 0.4)
	for i in cs.size() - 1:
		for k in prof.size() - 1:
			var a0 := _p(path, cs[i], prof[k][0], prof[k][1])
			var a1 := _p(path, cs[i + 1], prof[k][0], prof[k][1])
			var b0 := _p(path, cs[i], prof[k + 1][0], prof[k + 1][1])
			var b1 := _p(path, cs[i + 1], prof[k + 1][0], prof[k + 1][1])
			var e := Vector2(prof[k + 1][0] - prof[k][0], prof[k + 1][1] - prof[k][1]).normalized()
			var nn := (_n(path, (cs[i] + cs[i + 1]) * 0.5) * -e.y + Vector3.UP * e.x).normalized()
			g.quad(b0, b1, a1, a0, col, nn, [Vector2(cs[i], 1), Vector2(cs[i + 1], 1), Vector2(cs[i + 1], 0), Vector2(cs[i], 0)])
	return g

## The lid on top of the wall: a tower is closed over its middle, a wall gets its thickness.
static func lid(path, y: float, col: Color, g) -> void:
	var cs := cuts(path, -path.ext_len, path.length + path.ext_len, 0.4)
	var mid := Vector3.ZERO
	if path.closed:
		for s in cs:
			mid += _p(path, s, WALL, y)
		mid /= cs.size()
	for i in cs.size() - 1:
		var a := _p(path, cs[i], WALL, y)
		var b := _p(path, cs[i + 1], WALL, y)
		if path.closed:
			g.tri(a, b, mid, col, Vector3.UP)
		else:
			g.quad(a, b, b - _n(path, cs[i + 1]) * 1.6, a - _n(path, cs[i]) * 1.6, col, Vector3.UP)

## ---- ledges ----

class Frame:
	var inv: Transform3D
	var path
	var s0: float
	func at(z: float, out: float, y: float) -> Vector3:
		return inv * path.at(s0 + z, out, y)
	func n(z: float) -> Vector3:
		var q: Vector2 = path.normal(s0 + z)
		return (inv.basis * Vector3(q.x, 0, q.y)).normalized()

static func frame_of(path, s: float) -> Frame:
	var f := Frame.new()
	f.path = path
	f.s0 = s
	f.inv = path.frame(s).affine_inverse()
	return f

## A slab from -half to half: top, lip, face, chamfer, underside, ends, with feet into the wall.
static func slab(f: Frame, half: float, st: Dictionary, tile: float, g, foot := true, ring := false) -> void:
	var th: float = st.get("th", 0.5)
	var lip: float = st.get("lip", 0.0)
	var ch := minf(0.22, th * 0.45)
	var rl := OUT - 0.16
	var prof := [Vector2(IN, 0), Vector2(rl, 0), Vector2(rl, lip), Vector2(OUT, lip), Vector2(OUT, -th + ch * 0.6), Vector2(OUT - ch, -th), Vector2(IN, -th)]
	var shade := [TOP, LIP, LIP, SIDE, CHAMFER_, UNDER]
	var zs: Array = []
	var cs := cuts(f.path, f.s0 - half, f.s0 + half, 0.3)
	for s in cs:
		zs.append(s - f.s0)
	for i in zs.size() - 1:
		var z0: float = zs[i]
		var z1: float = zs[i + 1]
		var na := f.n((z0 + z1) * 0.5)
		var v := 0.0
		for k in prof.size() - 1:
			var a: Vector2 = prof[k]
			var b: Vector2 = prof[k + 1]
			var d := a.distance_to(b)
			if d < 0.001:
				continue
			var e := (b - a) / d
			var nn := (na * -e.y + Vector3.UP * e.x).normalized()
			var c := Color(shade[k], shade[k], shade[k])
			var uz0 := (f.s0 + z0) / tile
			var uz1 := (f.s0 + z1) / tile
			g.quad(f.at(z0, a.x, a.y), f.at(z1, a.x, a.y), f.at(z1, b.x, b.y), f.at(z0, b.x, b.y), c, nn,
				[Vector2(uz0, v / tile), Vector2(uz1, v / tile), Vector2(uz1, (v + d) / tile), Vector2(uz0, (v + d) / tile)])
			v += d
	if ring:
		return
	for sg in [-1.0, 1.0]:
		var z: float = half * sg
		var along: Vector3 = f.n(z).cross(Vector3.UP) * sg
		var ce := Color(END, END, END)
		for k in range(1, prof.size() - 1):
			g.tri(f.at(z, prof[0].x, prof[0].y), f.at(z, prof[k].x, prof[k].y), f.at(z, prof[k + 1].x, prof[k + 1].y), ce, along,
				Vector2(prof[0].x, prof[0].y) / tile, Vector2(prof[k].x, prof[k].y) / tile, Vector2(prof[k + 1].x, prof[k + 1].y) / tile)
	if foot and st.get("foot", "corbel") == "corbel":
		for z in ([0.0] if half < 0.85 else [-half * 0.55, half * 0.55]):
			_corbel(f, z, th, tile, g)

## A stone bracket: a stepped wedge from the wall out under the ledge.
static func _corbel(f: Frame, z: float, th: float, tile: float, g) -> void:
	for q in [[0.95, 0.0, 0.26], [0.66, 0.26, 0.28], [0.36, 0.54, 0.30]]:
		var o: float = IN + q[0]
		var ya: float = -th - q[1]
		var yb: float = ya - q[2]
		var w := 0.17
		var c := Color(FOOT, FOOT, FOOT)
		var n0 := f.n(z)
		var side := n0.cross(Vector3.UP)
		var uvs := [Vector2(0, 0), Vector2(0.34, 0), Vector2(0.34, q[2]), Vector2(0, q[2])]
		g.quad(f.at(z - w, o, ya), f.at(z + w, o, ya), f.at(z + w, o, yb), f.at(z - w, o, yb), c * 1.25, n0, uvs)
		g.quad(f.at(z - w, o, yb), f.at(z + w, o, yb), f.at(z + w, IN, yb), f.at(z - w, IN, yb), c * 0.7, Vector3.DOWN, uvs)
		for sg in [-1.0, 1.0]:
			g.quad(f.at(z + w * sg, IN, ya), f.at(z + w * sg, o, ya), f.at(z + w * sg, o, yb), f.at(z + w * sg, IN, yb), c, side * sg, uvs)

## Struts, snow, icing, moss, rails, neon: what a place's ledges wear.
static func dress(f: Frame, half: float, st: Dictionary, place: Dictionary, g, seed_: int, ring := false) -> void:
	var th: float = st.get("th", 0.5)
	var band := Color(place.band)
	var edge := Color(place.edge)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	if st.get("foot", "") == "strut":
		var spots: Array = []
		if ring:
			var c := int(f.path.length / 2.4)
			for k in c:
				spots.append(-half + (k + 0.5) * half * 2.0 / c)
		else:
			spots = [0.0] if half < 0.7 else [-half * 0.62, half * 0.62]
		var metal: bool = place.ledge == "tread"
		for z in spots:
			g.tube(f.at(z, IN + 0.05, -th - 0.72), f.at(z, OUT - 0.25, -th + 0.02), 0.055, 0.055, band if metal else Color("7a5030"), 5, false)
			g.box(f.at(z, IN + 0.08, -th - 0.4), Vector3(0.09, 0.85, 0.13), band.darkened(0.15) if metal else Color("6a4428"), _turn(f, z))
	if st.get("trim", "") in ["", "moss"]:   # a light front edge: where to land reads at a glance
		_strip(f, half, OUT + 0.010, float(st.get("lip", 0.0)) + 0.004, -0.075, edge, g)
	match str(st.get("trim", "")):
		"snow":
			var n := maxi(4, int(half * 2.0 / 0.28))
			for k in n:
				var z := -half + (k + 0.5) * half * 2.0 / n
				g.ball(f.at(z, OUT - 0.04, 0.0), Vector3(0.12, 0.10 + rng.randf() * 0.12, half * 1.25 / n), Color("ffffff"), 7, 4)
				if rng.randf() < 0.4:
					var l := rng.randf_range(0.15, 0.4)
					g.tube(f.at(z, OUT - 0.02, -0.06), f.at(z, OUT - 0.02, -0.06 - l), 0.045, 0.0, Color("d8f2ff"), 5, false)
		"drip":
			var n := maxi(4, int(half * 2.0 / 0.3))
			for k in n:
				var z := -half + (k + 0.5) * half * 2.0 / n
				var l := rng.randf_range(0.10, 0.34)
				g.ball(f.at(z, OUT, -0.03 - l * 0.5), Vector3(0.07, 0.10 + l * 0.6, half * 1.1 / n), Color("fffafc"), 7, 5)
			for k in n:   # sprinkles on top, flat
				g.box(f.at(rng.randf_range(-half, half) * 0.9, rng.randf_range(-0.6, 0.7), 0.012), Vector3(0.12, 0.02, 0.04), [Color("ff4a7a"), Color("4ac8ff"), Color("ffd23d"), Color("7ae05a")][k % 4], Basis(Vector3.UP, rng.randf() * TAU))
		"moss":
			var n := maxi(5, int(half * 2.0 / 0.2))
			for k in n:
				var z := -half + (k + rng.randf()) * half * 2.0 / n
				var gc := Color("3f8a34").lerp(Color("9ad84a"), rng.randf())
				var root := f.at(z, OUT - 0.03, 0.02)
				var l := rng.randf_range(0.12, 0.42)
				g.leaf(root, root + Vector3(rng.randf_range(0.02, 0.10), -l, rng.randf_range(-0.08, 0.08)), Vector3(0.01, 0, 0.055), gc, gc.darkened(0.3))
				if k % 3 == 0:
					g.leaf(root, root + Vector3(rng.randf_range(-0.05, 0.08), 0.13, rng.randf_range(-0.05, 0.05)), Vector3(0.0, 0, 0.03), gc.darkened(0.15), gc.lightened(0.15))
		"rail":
			var n := maxi(2, int(half * 2.0 / 0.9))
			_strip(f, half, OUT + 0.012, 0.03, -0.10, edge.darkened(0.12), g)
			for k in n + 1:
				var z := -half + 0.06 + k * (half * 2.0 - 0.12) / n
				g.ball(f.at(z, OUT + 0.02, -0.035), Vector3.ONE * 0.05, band.darkened(0.25), 5, 3)
		"neon":
			_strip(f, half, OUT + 0.014, -0.05, -0.13, Geo.glow(Color(place.win if place.wall == "station" else ("ff5ad8" if seed_ % 2 == 0 else "4af0ff")), 0.95), g)
		"scaffold":
			for z in ([-half * 0.8, half * 0.8] if not ring else []):
				g.tube(f.at(z, OUT - 0.08, -th - 1.3), f.at(z, OUT - 0.08, -th), 0.045, 0.045, Color("c8ccd4"), 6, false)
				g.tube(f.at(z, IN, -th - 1.25), f.at(z, OUT - 0.08, -th - 1.25), 0.04, 0.04, Color("a8acb4"), 5, false)
			if not ring:
				g.tube(f.at(-half * 0.8, OUT - 0.08, -th - 1.25), f.at(half * 0.8, OUT - 0.08, -th - 0.05), 0.035, 0.035, Color("f0b028"), 5, false)

static func _strip(f: Frame, half: float, out: float, ya: float, yb: float, col: Color, g) -> void:
	var cs := cuts(f.path, f.s0 - half, f.s0 + half, 0.3)
	for i in cs.size() - 1:
		var z0: float = cs[i] - f.s0
		var z1: float = cs[i + 1] - f.s0
		g.quad(f.at(z0, out, yb), f.at(z1, out, yb), f.at(z1, out, ya), f.at(z0, out, ya), col, f.n((z0 + z1) * 0.5))

static func _turn(f: Frame, z: float) -> Basis:
	var nn := f.n(z)
	return Basis(nn, Vector3.UP, nn.cross(Vector3.UP))

## The whole ledge: [[geo, material], ...]. mats: the shared materials of this level (bouncy_ball_world.gd).
static func ledge(path, l: Dictionary, place: Dictionary, mats: Dictionary, seed_: int) -> Array:
	var f := frame_of(path, l.base_s)
	var half: float = float(l.w) * 0.5
	var ring: bool = l.w >= path.length
	if ring and path.closed:
		half = path.length * 0.5
	var st: Dictionary = place.style
	var t = Geo.new()
	var g = Geo.new()
	var tm: float = Mats.metres(place.ledge)
	match int(l.kind):
		Climb.NORMAL:
			slab(f, half, st, tm, t, not ring, ring and path.closed)
			dress(f, half, st, place, g, seed_, ring)
			return [[t, mats.ring if ring else mats.ledge], [g, mats.prop]]
		Climb.GOAL:
			slab(f, half, {"th": 0.6, "lip": 0.08, "foot": "corbel"}, 1.8, t)
			_goal(f, half, g, mats.get("skull", false))
			return [[t, mats.goal], [g, mats.prop]]
		Climb.SPIKE:
			slab(f, half, {"th": 0.34, "lip": 0.0, "foot": "corbel"}, tm, t)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			for i in 5:
				for o in [-0.32, 0.34]:
					var z := -half + half * 2.0 * (i + 0.5) / 5.0 + rng.randf_range(-0.05, 0.05)
					var hh := rng.randf_range(0.42, 0.68)
					var tip := f.at(z + rng.randf_range(-0.08, 0.08), o + rng.randf_range(-0.05, 0.08), hh)
					var root := f.at(z, o, -0.02)
					var mid := root.lerp(tip, 0.55)
					g.tube(root, mid, 0.15, 0.125, Geo.glow(mats.spike.darkened(0.35), 0.5), 6, false, false, Geo.glow(mats.spike, 0.7))
					g.tube(mid, tip, 0.125, 0.0, Geo.glow(mats.spike, 0.7), 6, false, false, Geo.glow(mats.spike.lightened(0.6), 0.95))
			return [[t, mats.ledge], [g, mats.prop]]
		Climb.CRUMBLE:   # loose boards on two poles, a bit crooked
			var n := maxi(4, int(half * 2.0 / 0.34))
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			for k in n:
				var z := -half + (k + 0.5) * half * 2.0 / n
				var b := _turn(f, z) * Basis(Vector3.UP, rng.randf_range(-0.09, 0.09)) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
				var sh := rng.randf_range(0.72, 1.05)
				t.box(f.at(z, rng.randf_range(-0.05, 0.06), -0.07), Vector3(rng.randf_range(1.35, 1.6), 0.12, half * 2.0 / n - 0.045), Color(sh, sh, sh), b)
			for o in [-0.42, 0.45]:
				g.tube(f.at(-half, o, -0.19), f.at(half, o, -0.19), 0.055, 0.055, Color("5a3a22"), 5, true)
			for z in [-half * 0.6, half * 0.6]:
				g.tube(f.at(z, IN, -0.75), f.at(z, 0.42, -0.2), 0.045, 0.045, Color("5a3a22"), 5, false)
			return [[t, mats.crumble], [g, mats.prop]]
		Climb.MOVING:
			slab(f, half, {"th": 0.3, "lip": 0.04, "foot": "none"}, 1.4, t)
			_strip(f, half, OUT + 0.014, -0.06, -0.15, Geo.glow(Color("ffe26a"), 0.6), g)
			for sg in [-1.0, 1.0]:   # an arrow each way, and wheels on a rail
				var z: float = half * 0.55 * sg
				for o in [0.0]:
					g.tri(f.at(z + 0.24 * sg, o, 0.012), f.at(z, o - 0.24, 0.012), f.at(z, o + 0.24, 0.012), Color("5a3a10"), Vector3.UP)
				g.tube(f.at(z, IN + 0.02, -0.42), f.at(z, IN + 0.16, -0.42), 0.17, 0.17, Color("4a4a58"), 12)
			return [[t, mats.moving], [g, mats.prop]]
		Climb.LIFT:   # red and yellow, a cable up and a guide on the wall
			slab(f, half, {"th": 0.26, "lip": 0.0, "foot": "none"}, 1.4, t)
			var n := maxi(4, int(half * 2.0 / 0.3))
			for k in n:
				var z0 := -half + k * half * 2.0 / n
				var z1 := z0 + half * 2.0 / n
				g.quad(f.at(z0, OUT + 0.012, -0.24), f.at(z1, OUT + 0.012, -0.24), f.at(z1, OUT + 0.012, -0.02), f.at(z0, OUT + 0.012, -0.02), Color("ffd030") if k % 2 == 0 else Color("e03a30"), f.n(z0))
			for sg in [-1.0, 1.0]:
				var z: float = (half - 0.08) * sg
				g.tube(f.at(z, IN + 0.14, -0.2), f.at(z, IN + 0.14, 6.5), 0.02, 0.02, Color("50505a"), 4, false)
				g.box(f.at(z, IN + 0.14, 0.05), Vector3(0.18, 0.4, 0.14), Color("e03a30"), _turn(f, z))
			g.tri(f.at(0.0, 0.26, 0.012), f.at(-0.2, 0.0, 0.012), f.at(0.2, 0.0, 0.012), Color("fff0a0"), Vector3.UP)
			g.tri(f.at(0.0, -0.36, 0.012), f.at(-0.2, -0.1, 0.012), f.at(0.2, -0.1, 0.012), Color("fff0a0"), Vector3.UP)
			return [[t, mats.lift], [g, mats.prop]]
		Climb.BELT:
			slab(f, half, {"th": 0.24, "lip": 0.0, "foot": "none"}, 1.6, t)
			for sg in [-1.0, 1.0]:
				g.tube(f.at(half * sg, IN, -0.13), f.at(half * sg, OUT, -0.13), 0.14, 0.14, Color("a8b0bc"), 12)
				g.tube(f.at(half * 0.6 * sg, IN, -0.75), f.at(half * 0.6 * sg, 0.5, -0.24), 0.05, 0.05, band_of(place), 5, false)
			_strip(f, half, OUT + 0.012, -0.05, -0.20, Color("d84a34"), g)
			return [[t, mats.belt_l if l.belt < 0.0 else mats.belt_r], [g, mats.prop]]
		Climb.BOUNCE:   # a slab with a fat drop of slime on it
			slab(f, half, {"th": 0.32, "lip": 0.0, "foot": "corbel"}, tm, t)
			var sc: Color = mats.slime
			var n := maxi(3, int(half * 2.0 / 0.5))
			for k in n:
				var z := -half + (k + 0.5) * half * 2.0 / n
				g.ball(f.at(z, 0.02, -0.12), Vector3(0.80, 0.20, half * 1.55 / n), Geo.glow(sc, 0.45), 10, 6, 0.0, 1, Geo.glow(sc.darkened(0.35), 0.3))
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			for k in n * 2:
				var z := -half + (k + 0.5) * half / n
				var len_ := rng.randf_range(0.18, 0.55)
				g.ball(f.at(z, OUT - 0.02, -0.12 - len_ * 0.5), Vector3(0.09, len_ * 0.6, 0.12), Geo.glow(sc, 0.4), 7, 5)
				if k % 2 == 0:
					g.ball(f.at(z, rng.randf_range(-0.4, 0.4), 0.07), Vector3.ONE * rng.randf_range(0.04, 0.08), Geo.glow(sc.lightened(0.6), 0.6), 6, 4)
			return [[t, mats.ledge], [g, mats.prop]]
		Climb.ICE:
			slab(f, half, {"th": 0.42, "lip": 0.0, "foot": "none"}, 2.3, t)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			for k in maxi(4, int(half * 2.0 / 0.26)):
				var z := rng.randf_range(-half, half) * 0.95
				g.tube(f.at(z, OUT - 0.1 - rng.randf() * 0.5, -0.40), f.at(z, OUT - 0.2, -0.45 - rng.randf_range(0.15, 0.6)), 0.075, 0.0, Color("d8f4ff"), 6, false)
			return [[t, mats.ice], [g, mats.prop]]
		Climb.CLOUD:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			var cc := Color("ffffff") if not mats.get("skull", false) else Color("8a6a78")
			var n := maxi(3, int(half * 2.0 / 0.42))
			for k in n:
				var z := -half + (k + 0.5) * half * 2.0 / n
				for o in [-0.36, 0.34]:
					var rr := rng.randf_range(0.42, 0.52)
					g.ball(f.at(z, o, -rr * 0.55 + 0.02), Vector3(rr, rr * 0.62, rr * 0.8), Geo.glow(cc, 0.18), 10, 6, 0.0, 1, Color(0.72, 0.78, 0.95))
			return [[g, mats.prop]]
	return []

static func band_of(place: Dictionary) -> Color:
	return Color(place.band)

## The top: a big waving flag (bouncy_ball_world.gd moves "Cloth"), two lamps and a carpet.
static func _goal(f: Frame, half: float, g, skull: bool) -> void:
	var gold := Color("ffd23d")
	for z in [-half * 0.86, half * 0.86]:
		g.tube(f.at(z, 0.42, 0.0), f.at(z, 0.42, 0.75), 0.06, 0.05, gold, 7)
		g.ball(f.at(z, 0.42, 0.92), Vector3.ONE * 0.19, Geo.glow(Color("fff0a0") if not skull else Color("ff3020"), 1.0), 9, 6)
	_strip(f, half, OUT + 0.014, 0.0, -0.18, Color("ff3b6b") if not skull else Color("3a0008"), g)
	g.tube(f.at(half * 0.45, -0.35, 0.0), f.at(half * 0.45, -0.35, 2.7), 0.06, 0.05, Color("fff4d8"), 8)
	g.ball(f.at(half * 0.45, -0.35, 2.78), Vector3.ONE * 0.13, gold, 8, 6)
	g.tube(f.at(half * 0.45, -0.35, 0.0), f.at(half * 0.45, -0.35, 0.14), 0.24, 0.16, gold, 10)

## The cloth of the flag as a strip of quads, moved every frame.
static func flag_cloth(skull: bool) -> ArrayMesh:
	var g = Geo.new()
	for i in 8:
		for j in 4:
			var c := (Color("ff3b6b") if (i + j) % 2 == 0 else Color("ffffff")) if not skull else (Color("101010") if (i + j) % 2 == 0 else Color("8a0010"))
			g.quad(Vector3(0, -(j + 1) * 0.2, -(i + 1) * 0.17), Vector3(0, -(j + 1) * 0.2, -i * 0.17), Vector3(0, -j * 0.2, -i * 0.17), Vector3(0, -j * 0.2, -(i + 1) * 0.17), c, Vector3.RIGHT)
	return Geo.mesh([[g, null]])

## Things that fall: rock, icicle, book, acorn, bucket.
static func faller(kind: String) -> Object:
	var g = Geo.new()
	match kind:
		"icicle":
			g.tube(Vector3(0, 0.45, 0), Vector3(0, -0.5, 0), 0.26, 0.0, Geo.glow(Color("a8e8ff"), 0.25), 8)
			g.ball(Vector3(0, 0.45, 0), Vector3(0.3, 0.14, 0.3), Color.WHITE, 8, 5)
		"book":
			g.box(Vector3.ZERO, Vector3(0.56, 0.17, 0.72), Color("c03a4a"))
			g.box(Vector3(0.03, 0, 0), Vector3(0.56, 0.12, 0.66), Color("fff2d8"))
			g.box(Vector3(0, 0.09, 0), Vector3(0.2, 0.01, 0.4), Color("ffd048"))
		"acorn":
			g.ball(Vector3(0, -0.06, 0), Vector3(0.27, 0.34, 0.27), Color("c8843c"), 10, 7)
			g.ball(Vector3(0, 0.14, 0), Vector3(0.32, 0.19, 0.32), Color("6a4426"), 10, 6)
			g.tube(Vector3(0, 0.3, 0), Vector3(0.04, 0.46, 0), 0.04, 0.03, Color("6a4426"), 5)
		"bucket":
			g.tube(Vector3(0, -0.3, 0), Vector3(0, 0.26, 0), 0.24, 0.33, Color("e85a30"), 12)
			g.tube(Vector3(0, 0.2, 0), Vector3(0, 0.29, 0), 0.35, 0.35, Color("c8ccd4"), 12)
			g.ring(Vector3(0, 0.27, 0), Vector3.BACK, 0.32, 0.02, Color("8a8e96"), 10, 4, PI, PI)
		_:
			g.ball(Vector3.ZERO, Vector3(0.37, 0.33, 0.36), Color("d8784a"), 9, 6, 0.24, 4, Color("8a4028"))
	return g

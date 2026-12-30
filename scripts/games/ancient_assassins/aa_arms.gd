extends RefCounted

## Amazonia's three weapons, made in code (graphics round 2, 2026-12-29; were a stick with a cone,
## two flat triangles and a smooth ring). Same lengths and grips as before: the engine only knows a point.
## Two surfaces each: "soft" (wood, cord, leather, feathers) and "steel". Colours sit in the corners:
## soft alpha 0 = wound cord; steel alpha = how close to the cutting edge (it shines there, glows in Skull mode).
## Meshes are built once per look and shared.

const AaLand = preload("res://scripts/games/ancient_assassins/aa_land.gd")

const SOFT := """
shader_type spatial;
render_mode cull_disabled;
#noise
void fragment() {
	float cord = 1.0 - COLOR.a;
	float grain = tx(vec2(UV.x * 0.35, UV.y * 0.55)) * 0.7 + tx(vec2(UV.x * 0.9, UV.y * 1.4 + 0.3)) * 0.3;
	float turn = fract(UV.y * 95.0 + UV.x);
	float wound = 0.55 + 0.6 * sin(turn * 3.14159);
	ALBEDO = COLOR.rgb * mix(0.55 + 0.85 * grain, wound, cord);
	ROUGHNESS = mix(0.62, 0.9, cord);
	SPECULAR = 0.3;
}
"""
const STEEL := """
shader_type spatial;
uniform vec4 glow_col : source_color = vec4(0.16, 0.9, 1.0, 1.0);
uniform float glow = 0.0;
#noise
void fragment() {
	float edge = COLOR.a;
	float worn = tx(UV * vec2(1.3, 2.1)) * 0.6 + tx(UV * vec2(4.1, 6.3)) * 0.4;
	ALBEDO = COLOR.rgb * mix(0.6 + 0.6 * worn, 1.1, edge);
	METALLIC = 0.3;
	ROUGHNESS = mix(0.32 + 0.3 * worn, 0.16, edge);
	SPECULAR = 0.7;
	EMISSION = COLOR.rgb * 0.05 + glow_col.rgb * glow * (0.12 + 1.3 * edge);
}
"""

static var _made: Dictionary = {}

static func mesh(w: int, skull: bool, land) -> ArrayMesh:
	var key := "%d_%s" % [w, skull]
	if not _made.has(key):
		var soft := AaLand.Geo.new()
		var steel := AaLand.Geo.new()
		match w:
			0:
				_javelin(soft, steel, skull)
			1:
				_axe(soft, steel, skull)
			_:
				_chakram(soft, steel, skull)
		var am := ArrayMesh.new()
		soft.into(am, land.mat(SOFT))
		steel.into(am, land.mat(STEEL, {"glow": 0.9 if skull else 0.0}))
		_made[key] = am
	return _made[key]

# ---------- shapes ----------

## A triangle whose front faces the way its normals point.
static func _tri(g, p: Array, n: Array, c: Array, uv: Array) -> void:
	var face: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
	var order := [0, 1, 2] if face.dot(n[0] + n[1] + n[2]) >= 0.0 else [0, 2, 1]
	for k in order:
		g.corner(p[k], (n[k] as Vector3).normalized(), c[k], uv[k])

static func _flat(g, p: Array, outward: Vector3, c: Array) -> void:
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	if n.dot(outward) < 0.0:
		n = -n
	var uv: Array = []
	for q in p:
		uv.append(Vector2(q.x + q.y, q.z))
	_tri(g, p, [n, n, n], c, uv)

## Turned on a lathe round Y. prof: [y, radius, colour from here to the next one].
## `ring`: a closed profile round this (radius, y) middle, else a rod.
static func _lathe(g, prof: Array, segs: int, xf: Transform3D, ring = null) -> void:
	for i in prof.size() - 1:
		var y0: float = prof[i][0]
		var r0: float = prof[i][1]
		var y1: float = prof[i + 1][0]
		var r1: float = prof[i + 1][1]
		var c: Color = prof[i][2]
		var c1: Color = prof[i + 1][2] if ring != null else c
		var n := Vector2(y1 - y0, r0 - r1)      # (outwards, along)
		if ring != null:
			if n.dot(Vector2((r0 + r1) * 0.5, (y0 + y1) * 0.5) - (ring as Vector2)) < 0.0:
				n = -n
		elif n.x < 0.0:
			n = -n
		n = n.normalized()
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var up := Vector3(0, 1, 0)
			var p := [xf * (d0 * r0 + up * y0), xf * (d1 * r0 + up * y0), xf * (d1 * r1 + up * y1), xf * (d0 * r1 + up * y1)]
			var m := [xf.basis * (d0 * n.x + up * n.y), xf.basis * (d1 * n.x + up * n.y)]
			var t := [Vector2(float(k) / segs, y0), Vector2(float(k + 1) / segs, y0), Vector2(float(k + 1) / segs, y1), Vector2(float(k) / segs, y1)]
			if r0 > 0.0005:
				_tri(g, [p[0], p[1], p[2]], [m[0], m[1], m[1]], [c, c, c1], [t[0], t[1], t[2]])
			if r1 > 0.0005:
				_tri(g, [p[0], p[2], p[3]], [m[0], m[1], m[0]], [c, c1, c1], [t[0], t[2], t[3]])

## A feather from `at` along `way`, `side` = the way its vane spreads.
static func _feather(g, at: Vector3, way: Vector3, side: Vector3, long: float, wide: float, a: Color, b: Color) -> void:
	var n := way.cross(side).normalized()
	var rows := [[0.0, 0.12], [0.22, 0.85], [0.55, 1.0], [0.8, 0.7], [1.0, 0.0]]
	for i in rows.size() - 1:
		for s in [-1.0, 1.0]:
			var p0: Vector3 = at + way * long * float(rows[i][0])
			var p1: Vector3 = at + way * long * float(rows[i + 1][0])
			var q0: Vector3 = p0 + side * s * wide * float(rows[i][1]) + n * wide * 0.25 * float(rows[i][1])
			var q1: Vector3 = p1 + side * s * wide * float(rows[i + 1][1]) + n * wide * 0.25 * float(rows[i + 1][1])
			var c0 := a.lerp(b, float(rows[i][0]))
			var c1 := a.lerp(b, float(rows[i + 1][0]))
			var nm: Vector3 = (n - side * s * 0.25).normalized()
			_tri(g, [p0, q0, q1], [nm, nm, nm], [c0, c0, c1], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			_tri(g, [p0, q1, p1], [nm, nm, nm], [c0, c1, c1], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

static func _col(hex: String, a: float = 1.0) -> Color:
	return AaLand._lin(Color(hex), a)

# ---------- the three ----------

## 1.8 m along -Z: a leaf blade with a ridge, cord where it is bound in, a red leather grip, feathers, a butt spike.
static func _javelin(soft, steel, skull: bool) -> void:
	var wood := _col("8f5c2e" if not skull else "3a2450")
	var cord := _col("d8b878" if not skull else "8a6ad0", 0.0)
	var grip := _col("a8281e" if not skull else "c01a90", 0.0)
	var gold := _col("e0a83a" if not skull else "ff2bd6", 0.15)
	var iron := _col("b4b8bc" if not skull else "3a5a78", 0.0)
	var edge := _col("eef2f6" if not skull else "9af4ff", 1.0)
	var xf := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)      # +Y of the lathe = -Z
	_lathe(soft, [[-0.72, 0.0125, wood], [-0.3, 0.0165, wood], [-0.135, 0.0175, grip], [-0.13, 0.0215, grip], [0.125, 0.0215, grip],
		[0.13, 0.0175, wood], [0.45, 0.016, wood], [0.565, 0.0145, cord], [0.57, 0.0195, cord], [0.7, 0.0185, cord], [0.705, 0.012, cord], [0.71, 0.0, cord]], 10, xf)
	_lathe(steel, [[-0.82, 0.0, iron], [-0.735, 0.0125, iron], [-0.71, 0.0145, iron], [-0.705, 0.0, iron]], 8, xf)
	for y in [-0.15, 0.14, 0.545]:
		_lathe(steel, [[y, 0.0, gold], [y + 0.002, 0.0225, gold], [y + 0.016, 0.0225, gold], [y + 0.018, 0.0, gold]], 12, xf)
	# The blade: a diamond in section. [along, half width, half thickness]
	var rows := [[0.69, 0.009, 0.009], [0.725, 0.011, 0.0105], [0.75, 0.032, 0.0095], [0.785, 0.045, 0.009], [0.84, 0.04, 0.008], [0.91, 0.024, 0.006], [0.985, 0.0, 0.0]]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for s in [-1.0, 1.0]:
			for t in [-1.0, 1.0]:
				var out := Vector3(s * 0.2, t, 0)
				# Dark by the ridge, ground bright towards the edge.
				var m0 := Vector3(s * a[1] * 0.62, t * a[2] * 0.42, -a[0])
				var m1 := Vector3(s * b[1] * 0.62, t * b[2] * 0.42, -b[0])
				var r0 := Vector3(0, t * a[2], -a[0])
				var r1 := Vector3(0, t * b[2], -b[0])
				var e0 := Vector3(s * a[1], 0, -a[0])
				var e1 := Vector3(s * b[1], 0, -b[0])
				_flat(steel, [r0, m0, m1], out, [iron, iron, iron])
				_flat(steel, [r0, m1, r1], out, [iron, iron, iron])
				_flat(steel, [m0, e0, e1], out, [iron, edge, edge])
				_flat(steel, [m0, e1, m1], out, [iron, edge, iron])
	var tips := [_col("d8261c"), _col("f2b01e"), _col("1c5ac8")] if not skull else [_col("29e6ff"), _col("ff2bd6"), _col("7a5aff")]
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var d := Vector3(cos(a), sin(a), 0)
		_feather(soft, Vector3(0, 0, -0.6) + d * 0.016, (Vector3(0, 0, 1) + d * 0.3).normalized(), d.cross(Vector3(0, 0, 1)), 0.17, 0.018, _col("f4ead8"), tips[k])

## Grip along Y, the bit towards -Z (the way it flies and spins): a bearded crescent, a spike behind, lashed on.
static func _axe(soft, steel, skull: bool) -> void:
	var wood := _col("7a4a24" if not skull else "3a2450")
	var cord := _col("d8b878" if not skull else "8a6ad0", 0.0)
	var grip := _col("5a2a18" if not skull else "c01a90", 0.0)
	var gold := _col("e0a83a" if not skull else "ff2bd6", 0.15)
	var iron := _col("9a9ea2" if not skull else "3a5a78", 0.0)
	var edge := _col("f0f4f8" if not skull else "9af4ff", 1.0)
	_lathe(soft, [[-0.26, 0.0, wood], [-0.255, 0.024, wood], [-0.235, 0.027, wood], [-0.215, 0.021, grip], [-0.21, 0.0245, grip], [-0.03, 0.0225, grip],
		[-0.025, 0.0185, wood], [0.08, 0.0175, wood], [0.105, 0.0175, cord], [0.11, 0.0235, cord], [0.135, 0.0235, cord], [0.14, 0.018, wood],
		[0.225, 0.018, cord], [0.23, 0.0235, cord], [0.252, 0.0235, cord], [0.255, 0.019, wood], [0.275, 0.014, wood], [0.28, 0.0, wood]], 10, Transform3D.IDENTITY)
	_lathe(steel, [[0.142, 0.0, gold], [0.144, 0.0285, gold], [0.15, 0.0285, iron], [0.21, 0.0285, gold], [0.216, 0.0285, gold], [0.218, 0.0, gold]], 12, Transform3D.IDENTITY)
	# The bit: [how far out 0..1, half thickness, colour]; it flares towards the edge.
	var cuts := [[0.0, 0.0125, iron], [0.12, 0.0115, gold], [0.17, 0.011, iron], [0.5, 0.0085, iron], [0.8, 0.0055, iron], [0.82, 0.005, edge], [1.0, 0.0, edge]]
	var at := func(f: float, u: float) -> Vector3:
		var reach := 0.13 + 0.035 * (1.0 - u * u)
		var half := 0.036 + 0.095 * pow(f, 1.9)
		return Vector3(0, 0.18 + u * half - 0.018 * f * maxf(-u, 0.0), -(0.022 + (reach - 0.022) * f))
	var n := 10
	for i in cuts.size() - 1:
		var f0: float = cuts[i][0]
		var f1: float = cuts[i + 1][0]
		var c: Color = cuts[i][2]
		for k in n:
			var u0 := -1.0 + 2.0 * k / n
			var u1 := -1.0 + 2.0 * (k + 1) / n
			for s in [-1.0, 1.0]:
				var t0 := Vector3(s * float(cuts[i][1]), 0, 0)
				var t1 := Vector3(s * float(cuts[i + 1][1]), 0, 0)
				var p0: Vector3 = at.call(f0, u0) + t0
				var p1: Vector3 = at.call(f0, u1) + t0
				var q0: Vector3 = at.call(f1, u0) + t1
				var q1: Vector3 = at.call(f1, u1) + t1
				_flat(steel, [p0, p1, q1], Vector3(s, 0, 0), [c, c, c])
				_flat(steel, [p0, q1, q0], Vector3(s, 0, 0), [c, c, c])
		for u in [-1.0, 1.0]:      # its upper and lower rim
			var a: Vector3 = at.call(f0, u)
			var b: Vector3 = at.call(f1, u)
			var x0 := Vector3(float(cuts[i][1]), 0, 0)
			var x1 := Vector3(float(cuts[i + 1][1]), 0, 0)
			_flat(steel, [a - x0, a + x0, b + x1], Vector3(0, u, 0), [iron, iron, edge])
			_flat(steel, [a - x0, b + x1, b - x1], Vector3(0, u, 0), [iron, edge, edge])
	var tip := Vector3(0, 0.172, 0.125)      # the spike behind
	var foot := [Vector3(0, 0.205, 0.024), Vector3(0.012, 0.18, 0.024), Vector3(0, 0.155, 0.024), Vector3(-0.012, 0.18, 0.024)]
	for k in 4:
		_flat(steel, [foot[k], foot[(k + 1) % 4], tip], (foot[k] + foot[(k + 1) % 4]) * 0.5 - Vector3(0, 0.18, 0.024), [iron, iron, edge])
	for k in 2:
		var s := k * 2.0 - 1.0
		_feather(soft, Vector3(s * 0.02, 0.1, 0.012), Vector3(s * 0.35, -0.9, 0.35).normalized(), Vector3(0, 0.36, 0.93), 0.13, 0.015, _col("f4ead8"),
			_col("d8261c") if not skull else _col("ff2bd6"))

## A war quoit, flat, round Y: ground outer edge, a gold inner rim, dark marks cut into both faces.
static func _chakram(_soft, steel, skull: bool) -> void:
	var iron := _col("8c949e" if not skull else "3a5a78", 0.0)
	var edge := _col("f2f6fa" if not skull else "9af4ff", 1.0)
	var gold := _col("e8ae3c" if not skull else "ff2bd6", 0.2)
	var mark := _col("3a3230" if not skull else "ff2bd6", 0.0 if not skull else 0.8)
	var mid := Vector2(0.12, 0.0)
	_lathe(steel, [[0.0, 0.152, edge], [0.0065, 0.128, edge]], 48, Transform3D.IDENTITY, mid)
	_lathe(steel, [[0.0, 0.152, edge], [-0.0065, 0.128, edge]], 48, Transform3D.IDENTITY, mid)
	_lathe(steel, [[0.0065, 0.128, iron], [0.0075, 0.104, iron]], 48, Transform3D.IDENTITY, mid)
	_lathe(steel, [[-0.0065, 0.128, iron], [-0.0075, 0.104, iron]], 48, Transform3D.IDENTITY, mid)
	_lathe(steel, [[0.0075, 0.106, gold], [0.0105, 0.1, gold], [0.006, 0.0885, gold], [-0.006, 0.0885, gold], [-0.0105, 0.1, gold], [-0.0075, 0.106, gold]], 48, Transform3D.IDENTITY, Vector2(0.098, 0.0))
	for k in 12:
		var a := TAU * k / 12.0
		var d := Vector3(cos(a), 0, sin(a))
		var q := Vector3(-d.z, 0, d.x)
		for s in [-1.0, 1.0]:
			var y := Vector3(0, s * 0.0083, 0)
			_flat(steel, [d * 0.108 + y, d * 0.117 + q * 0.006 + y, d * 0.126 + y], Vector3(0, s, 0), [mark, mark, mark])
			_flat(steel, [d * 0.108 + y, d * 0.126 + y, d * 0.117 - q * 0.006 + y], Vector3(0, s, 0), [mark, mark, mark])

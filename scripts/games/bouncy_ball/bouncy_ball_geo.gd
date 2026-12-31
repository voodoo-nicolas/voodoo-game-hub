extends RefCounted

## Ball Climb: a small mesh kit. Boxes, tubes, balls and leaves are added to one list of triangles with a colour
## per corner, so a whole window, tree or crane is one mesh and one draw call.
## Colours are given as you see them; glow(c, 0.8) makes a colour shine (PROP shader: corner alpha < 1).
## Things on a wall: x = out of the wall, y = up, z = along it.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var tile := 1.0                      # metres per picture for textured parts
var xf := Transform3D.IDENTITY       # everything added goes through this

static func glow(col: Color, k: float) -> Color:
	return Color(col.r, col.g, col.b, 1.0 - k)

func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, nrm := Vector3.ZERO, ua := Vector2.ZERO, ub := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	a = xf * a
	b = xf * b
	d = xf * d
	var m := (xf.basis * nrm).normalized() if nrm != Vector3.ZERO else (d - a).cross(b - a).normalized()
	var lc := col.srgb_to_linear()
	lc.a = col.a
	if (d - a).cross(b - a).dot(m) < 0.0:   # corners run the way the face looks, else it is lit from behind
		var sw := b
		b = d
		d = sw
		var su := ub
		ub = ud
		ud = su
	v.append(a)
	v.append(b)
	v.append(d)
	for i in 3:
		n.append(m)
		c.append(lc)
	uv.append(ua)
	uv.append(ub)
	uv.append(ud)

## Corners in order round the face; nrm = the way it looks (for two-sided things and safe lighting).
func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, nrm := Vector3.ZERO, uvs: Array = []) -> void:
	if uvs.is_empty():
		var u := (b - a).length() / tile
		var w := (d - b).length() / tile
		uvs = [Vector2(0, w), Vector2(u, w), Vector2(u, 0), Vector2(0, 0)]
	tri(a, b, d, col, nrm, uvs[0], uvs[1], uvs[2])
	tri(a, d, e, col, nrm, uvs[0], uvs[2], uvs[3])

func box(at: Vector3, size: Vector3, col: Color, turn := Basis.IDENTITY) -> void:
	var h := size * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[ax] = sg
			var p := Vector3.ZERO
			p[(ax + 1) % 3] = h[(ax + 1) % 3]
			var q := Vector3.ZERO
			q[(ax + 2) % 3] = h[(ax + 2) % 3]
			var o := nn * h[ax]
			if ax == 0:   # keep pictures upright: bottom edge first
				var sw := p
				p = q
				q = sw
			quad(at + turn * (o - p - q), at + turn * (o + p - q), at + turn * (o + p + q), at + turn * (o - p + q), col, turn * nn)

## A tube or cone from a to b.
func tube(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides := 8, caps := true, smooth := true, col2 = null) -> void:
	var ax := (b - a).normalized()
	var s := ax.cross(Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT).normalized()
	var t := ax.cross(s)
	var len_ := (b - a).length()
	var c2: Color = col if col2 == null else col2
	var slope := (r0 - r1) / maxf(len_, 0.001)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := s * cos(a0) + t * sin(a0)
		var d1 := s * cos(a1) + t * sin(a1)
		var n0 := (d0 + ax * slope).normalized()
		var n1 := (d1 + ax * slope).normalized()
		if not smooth:
			n0 = (n0 + n1).normalized()
			n1 = n0
		var u0 := float(i) / sides * roundf(maxf(1.0, TAU * maxf(r0, r1) / tile))
		var u1 := float(i + 1) / sides * roundf(maxf(1.0, TAU * maxf(r0, r1) / tile))
		_v3(a + d0 * r0, a + d1 * r0, b + d1 * r1, n0, n1, n1, col, col, c2, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, -len_ / tile))
		_v3(a + d0 * r0, b + d1 * r1, b + d0 * r1, n0, n1, n0, col, c2, c2, Vector2(u0, 0), Vector2(u1, -len_ / tile), Vector2(u0, -len_ / tile))
		if caps:
			if r1 > 0.001:
				tri(b, b + d0 * r1, b + d1 * r1, c2, ax)
			if r0 > 0.001:
				tri(a, a + d1 * r0, a + d0 * r0, col, -ax)

func _v3(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ca: Color, cb: Color, cd: Color, ua := Vector2.ZERO, ub := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	if (d - a).cross(b - a).dot(na + nb + nd) < 0.0:
		_v3(a, d, b, na, nd, nb, ca, cd, cb, ua, ud, ub)
		return
	for p in [a, b, d]:
		v.append(xf * p)
	for q in [na, nb, nd]:
		n.append((xf.basis * q).normalized())
	for k in [ca, cb, cd]:
		var lc: Color = (k as Color).srgb_to_linear()
		lc.a = k.a
		c.append(lc)
	uv.append(ua)
	uv.append(ub)
	uv.append(ud)

## A ball, or an egg / dome with different radii. lumpy = how far its points wander (rocks, bushes).
func ball(at: Vector3, r: Vector3, col: Color, seg := 8, rings := 5, lumpy := 0.0, seed_ := 1, col2 = null) -> void:
	var pts: Array = []
	var c2: Color = col if col2 == null else col2
	for j in rings + 1:
		var row: Array = []
		var th := PI * j / rings
		for i in seg + 1:
			var ph := TAU * (i % seg) / seg
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var k := 1.0
			if lumpy > 0.0:
				k += lumpy * (_h((i % seg) * 7 + j * 31 + seed_ * 101) * 2.0 - 1.0) * (0.0 if j == 0 or j == rings else 1.0)
			row.append([at + d * r * k, (d / r).normalized(), c2.lerp(col, cos(th) * 0.5 + 0.5), Vector2(float(i) / seg * maxf(1.0, roundf(TAU * r.x / tile)), -cos(th) * r.y / tile)])
		pts.append(row)
	for j in rings:
		for i in seg:
			var a: Array = pts[j][i]
			var b: Array = pts[j][i + 1]
			var d2: Array = pts[j + 1][i + 1]
			var e: Array = pts[j + 1][i]
			if lumpy > 0.0:   # rocks are flat-faced
				tri(a[0], b[0], d2[0], a[2], -(b[0] - a[0]).cross(d2[0] - a[0]).normalized() if j > 0 else a[1], a[3], b[3], d2[3])
				if j < rings - 1:
					tri(a[0], d2[0], e[0], e[2], -(d2[0] - a[0]).cross(e[0] - a[0]).normalized(), a[3], d2[3], e[3])
			else:
				if j > 0:
					_v3(a[0], b[0], d2[0], a[1], b[1], d2[1], a[2], b[2], d2[2], a[3], b[3], d2[3])
				if j < rings - 1:
					_v3(a[0], d2[0], e[0], a[1], d2[1], e[1], a[2], d2[2], e[2], a[3], d2[3], e[3])

## A ring (torus) with its axis along `ax`.
func ring(at: Vector3, ax: Vector3, r: float, thick: float, col: Color, seg := 14, sides := 5, arc := TAU, from := 0.0) -> void:
	var s := ax.cross(Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT).normalized()
	var t := ax.cross(s).normalized()
	for i in seg:
		var a0 := from + arc * i / seg
		var a1 := from + arc * (i + 1) / seg
		tube(at + (s * cos(a0) + t * sin(a0)) * r, at + (s * cos(a1) + t * sin(a1)) * r, thick, thick, col, sides, false)

## A leaf / cloth: two-sided, from root to tip, with a little fold.
func leaf(root: Vector3, tip: Vector3, wide: Vector3, col: Color, col2: Color) -> void:
	var mid := root.lerp(tip, 0.45)
	var nn := (tip - root).cross(wide).normalized()
	_v3(root, mid + wide, tip, nn, nn, nn, col, col2, col2)
	_v3(root, tip, mid - wide, nn, nn, nn, col, col2, col2)

static func _h(k: int) -> float:
	return fposmod(sin(float(k) * 12.9898) * 43758.5453, 1.0)

func empty() -> bool:
	return v.is_empty()

func arrays() -> Array:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	return a

## One mesh out of [[geo, material], ...].
static func mesh(parts: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for p in parts:
		if p[0].empty():
			continue
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p[0].arrays())
		m.surface_set_material(m.get_surface_count() - 1, p[1])
	return m

extends RefCounted

## Builds the shapes of Pool's 3D table and hall in code (pool_world.gd): everything with one material goes into
## one mesh, so the whole room is a handful of draw calls.

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()

## One triangle; the corners are put in the order Godot draws from the side the normals point to.
func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var flip := (b - a).cross(c - a).dot(na + nb + nc) > 0.0
	v.append(a); n.append(na); uv.append(ua)
	if flip:
		v.append(c); n.append(nc); uv.append(uc)
		v.append(b); n.append(nb); uv.append(ub)
	else:
		v.append(b); n.append(nb); uv.append(ub)
		v.append(c); n.append(nc); uv.append(uc)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	tri(a, b, c, na, nb, nc, ua, ub, uc)
	tri(a, c, d, na, nc, nd, ua, uc, ud)

## A box; the grain (uv.y) runs along its longest side.
func box(at: Vector3, size: Vector3, xf := Transform3D()) -> void:
	var h := size / 2.0
	var long := 0 if size.x >= size.y and size.x >= size.z else (1 if size.y >= size.z else 2)
	for axis in 3:
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for sgn in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[axis] = sgn
			var p: Array = []
			var u: Array = []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var q := Vector3.ZERO
				q[axis] = sgn * h[axis]
				q[a1] = k[0] * h[a1]
				q[a2] = k[1] * h[a2]
				var along: float = q[long]
				var across: float = q[a1] if a1 != long else q[a2]
				if axis == long:
					along = q[a1]
					across = q[a2]
				u.append(Vector2(across + at.x + at.y, along))
				p.append(xf * (at + q))
			var wn := (xf.basis * nn).normalized()
			quad(p[0], p[1], p[2], p[3], wn, wn, wn, wn, u[0], u[1], u[2], u[3])

## A turned shape: profile = [radius, height] from bottom to top, spun round the y axis of xf.
func lathe(profile: Array, xf: Transform3D, seg := 18, inside := false) -> void:
	var sgn := -1.0 if inside else 1.0
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var d := b - a
		if d.length() < 0.00001:
			continue
		var nn := Vector2(d.y, -d.x).normalized() * sgn   # out from the axis
		var pn := nn
		var qn := nn
		# soft shading where the outline bends gently
		if i > 0:
			var e: Vector2 = a - profile[i - 1]
			var en := Vector2(e.y, -e.x).normalized() * sgn
			if en.dot(nn) > 0.7:
				pn = (en + nn).normalized()
		if i < profile.size() - 2:
			var f: Vector2 = profile[i + 2] - b
			var fn := Vector2(f.y, -f.x).normalized() * sgn
			if fn.dot(nn) > 0.7:
				qn = (fn + nn).normalized()
		for s in seg:
			var t0 := TAU * s / seg
			var t1 := TAU * (s + 1) / seg
			var c0 := Vector3(cos(t0), 0, sin(t0))
			var c1 := Vector3(cos(t1), 0, sin(t1))
			var up := Vector3.UP
			quad(xf * (c0 * a.x + up * a.y), xf * (c1 * a.x + up * a.y), xf * (c1 * b.x + up * b.y), xf * (c0 * b.x + up * b.y),
				(xf.basis * (c0 * pn.x + up * pn.y)).normalized(), (xf.basis * (c1 * pn.x + up * pn.y)).normalized(),
				(xf.basis * (c1 * qn.x + up * qn.y)).normalized(), (xf.basis * (c0 * qn.x + up * qn.y)).normalized(),
				Vector2(float(s) / seg * 0.3, a.y), Vector2(float(s + 1) / seg * 0.3, a.y), Vector2(float(s + 1) / seg * 0.3, b.y), Vector2(float(s) / seg * 0.3, b.y))

## An outline (x, z in metres) pulled up from y0 to y1 with a rounded top edge. grain_z: the wood runs along z.
func prism(outline: PackedVector2Array, y0: float, y1: float, bevel: float, grain_z := true) -> void:
	var poly := outline.duplicate()
	var area := 0.0
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()])
	if area < 0.0:
		poly.reverse()
	var m := poly.size()
	var en: Array = []            # outward normal of the edge i -> i + 1
	for i in m:
		var d := (poly[(i + 1) % m] - poly[i]).normalized()
		en.append(Vector2(d.y, -d.x))
	var inner := PackedVector2Array()
	for i in m:
		var a: Vector2 = en[(i + m - 1) % m]
		var b: Vector2 = en[i]
		inner.append(poly[i] - (a + b) / maxf(0.35, 1.0 + a.dot(b)) * bevel)
	for i in m:
		var j := (i + 1) % m
		var e: Vector2 = en[i]
		var na := e
		var nb := e
		if (en[(i + m - 1) % m] as Vector2).dot(e) > 0.75:   # part of an arc: soft
			na = ((en[(i + m - 1) % m] as Vector2) + e).normalized()
		if (en[j] as Vector2).dot(e) > 0.75:
			nb = ((en[j] as Vector2) + e).normalized()
		var n0 := Vector3(na.x, 0, na.y)
		var n1 := Vector3(nb.x, 0, nb.y)
		var ring: Array = [[0.0, y0, 0.0]]
		for s in 4:                 # quarter round, three steps
			var t := s / 3.0 * PI / 2.0
			ring.append([1.0 - cos(t), y1 - bevel * (1.0 - sin(t)), t])
		for s in ring.size() - 1:
			var lo: Array = ring[s]
			var hi: Array = ring[s + 1]
			var pts: Array = []
			var ns: Array = []
			for c in [[i, lo, n0], [j, lo, n1], [j, hi, n1], [i, hi, n0]]:
				var q: Vector2 = poly[c[0]].lerp(inner[c[0]], c[1][0])
				pts.append(Vector3(q.x, c[1][1], q.y))
				ns.append(((c[2] as Vector3) * cos(c[1][2]) + Vector3.UP * sin(c[1][2])).normalized())
			quad(pts[0], pts[1], pts[2], pts[3], ns[0], ns[1], ns[2], ns[3], _uv(pts[0], grain_z), _uv(pts[1], grain_z), _uv(pts[2], grain_z), _uv(pts[3], grain_z))
	flat(inner, y1, grain_z)

## A flat face looking up.
func flat(poly: PackedVector2Array, y: float, grain_z := true) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		push_error("pool_mesh: outline does not fill")
	var up := Vector3.UP
	for i in range(0, idx.size(), 3):
		var p: Array = []
		for k in 3:
			p.append(Vector3(poly[idx[i + k]].x, y, poly[idx[i + k]].y))
		tri(p[0], p[1], p[2], up, up, up, _uv(p[0], grain_z), _uv(p[1], grain_z), _uv(p[2], grain_z))

func _uv(p: Vector3, grain_z: bool) -> Vector2:
	return Vector2(p.x + p.y, p.z) if grain_z else Vector2(p.z + p.y, p.x)

func mesh() -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

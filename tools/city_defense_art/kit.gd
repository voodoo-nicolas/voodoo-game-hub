extends RefCounted
## Modelling helpers of the City Defense studio: blocks, lathed bodies, wings, and one surface shader.
## Units: 1 = 10 screen units of the game. Planes look towards +X.

const SURF := preload("res://surf.gdshader")
var at: Node3D          # where the next piece goes
var rng := RandomNumberGenerator.new()

func m(c, o: Dictionary = {}) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = SURF
	s.set_shader_parameter("col_a", Color(c))
	s.set_shader_parameter("col_b", Color(o.get("b", Color(c).darkened(0.35))))
	for k in o:
		if k != "b":
			var v = o[k]
			s.set_shader_parameter(k, Color(v) if v is String else v)
	return s

func hull(c, b, px := 0.8, py := 0.55, o: Dictionary = {}) -> ShaderMaterial:
	var d := {"mode": 3, "b": b, "grid": Vector4(px, py, 0, 0), "rough": 0.42, "metal": 0.35, "seed": rng.randf() * 9.0}
	d.merge(o, true)
	return m(c, d)

func lamp(c, k := 3.0) -> ShaderMaterial:
	return m(Color(c).darkened(0.3), {"glow": Color(c), "glow_k": k})

func put(mesh: Mesh, p: Vector3, mat: Material, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	i.position = p
	i.rotation_degrees = rot
	i.scale = sc
	at.add_child(i)
	return i

func group(p := Vector3.ZERO, rot := Vector3.ZERO, sc := 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = p
	n.rotation_degrees = rot
	n.scale = Vector3.ONE * sc
	at.add_child(n)
	return n

## A block standing on p (p = middle of its foot).
func box(p: Vector3, s: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := s * 0.5
	for f in [[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
			[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
			[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]:
		var o := Vector3(0, h.y, 0) + (f[0] as Vector3) * h
		var u: Vector3 = f[1] * h
		var v: Vector3 = f[2] * h
		_quad(st, o - u - v, o + u - v, o + u + v, o - u + v, f[0])
	return put(st.commit(), p, mat, rot)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for q in [a, c, b, a, d, c]:
		st.set_normal(n)
		st.add_vertex(q)

func cyl(p: Vector3, r0: float, r1: float, h: float, mat: Material, rot := Vector3.ZERO, seg := 24) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = seg
	var g := group(p, rot)
	var was := at
	at = g
	var i := put(c, Vector3(0, h * 0.5, 0), mat)
	at = was
	return i

func ball(p: Vector3, r: float, mat: Material, sc := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 32
	s.rings = 16
	return put(s, p, mat, rot, sc)

func dome(p: Vector3, r: float, h: float, mat: Material, seg := 32) -> MeshInstance3D:
	var pts: Array = []
	for i in 13:
		var a := PI * 0.5 * i / 12.0
		pts.append([h * sin(a), 0.0, r * cos(a), r * cos(a)])
	var i := loft(pts, mat, 2.0, seg)
	i.rotation_degrees = Vector3(0, 0, 90)
	i.position = p
	return i

## A bar from a to b.
func rod(a: Vector3, b: Vector3, r: float, mat: Material, seg := 10) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = seg
	var i := put(c, (a + b) * 0.5, mat)
	var d := (b - a).normalized()
	if absf(d.y) < 0.9999:
		i.quaternion = Quaternion(Vector3.UP, d)
	return i

## A body along X through stations [x, y, half height, half width]; e = squareness (2 = round).
func loft(st_: Array, mat: Material, e := 2.0, seg := 28) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in st_.size() - 1:
		for j in seg:
			var q := [_ring(st_[i], j, seg, e), _ring(st_[i], j + 1, seg, e), _ring(st_[i + 1], j + 1, seg, e), _ring(st_[i + 1], j, seg, e)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[k])
	st.index()
	st.generate_normals()
	var i := put(st.commit(), Vector3.ZERO, mat)
	return i

func _ring(s: Array, j: int, seg: int, e: float) -> Vector3:
	var a := TAU * (j % seg) / seg
	var c := cos(a)
	var n := sin(a)
	return Vector3(s[0], s[1] + signf(c) * pow(absf(c), 2.0 / e) * maxf(s[2], 0.001), signf(n) * pow(absf(n), 2.0 / e) * maxf(s[3], 0.001))

## A wing or fin: leading edge from a to b, chords ca / cb running back (-X).
func wing(a: Vector3, ca: float, b: Vector3, cb: float, th: float, mat: Material) -> MeshInstance3D:
	var span := (b - a)
	span.x = 0.0
	var up := span.normalized().cross(Vector3.RIGHT).normalized()
	var prof := [[0.0, 0.0], [0.08, 0.5], [0.35, 0.8], [0.7, 0.45], [1.0, 0.03], [0.7, -0.3], [0.35, -0.45], [0.08, -0.35]]
	var ra: Array = []
	var rb: Array = []
	for p in prof:
		ra.append(a + Vector3(-ca * p[0], 0, 0) + up * th * p[1])
		rb.append(b + Vector3(-cb * p[0], 0, 0) + up * th * p[1] * maxf(0.3, cb / ca))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := prof.size()
	var side := signf((span.cross(Vector3.RIGHT)).dot(up))
	for i in n:
		var j := (i + 1) % n
		var nn: Vector3 = (ra[j] - ra[i]).cross(rb[i] - ra[i]).normalized()
		if nn.dot(ra[i] + ra[j] - (ra[0] + ra[4])) < 0.0:
			nn = -nn
		_quad(st, ra[i], ra[j], rb[j], rb[i], nn)
	for r in [[ra, -span.normalized()], [rb, span.normalized()]]:
		for i in range(1, n - 1):
			for v in [r[0][0], r[0][i], r[0][i + 1]]:
				st.set_normal(r[1])
				st.add_vertex(v)
	return put(st.commit(), Vector3.ZERO, mat)

## A flat shape (points in XY) pulled out along Z by d.
func slab(pts: PackedVector2Array, d: float, p: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(pts)
	for z in [d * 0.5, -d * 0.5]:
		for i in tri:
			st.set_normal(Vector3(0, 0, signf(z)))
			st.add_vertex(Vector3(pts[i].x, pts[i].y, z))
	var mid := Vector2.ZERO
	for q in pts:
		mid += q / pts.size()
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var n := (b - a).orthogonal().normalized()
		if n.dot((a + b) * 0.5 - mid) < 0.0:
			n = -n
		_quad(st, Vector3(a.x, a.y, -d * 0.5), Vector3(b.x, b.y, -d * 0.5), Vector3(b.x, b.y, d * 0.5), Vector3(a.x, a.y, d * 0.5), Vector3(n.x, n.y, 0))
	return put(st.commit(), p, mat, rot)

## A gable roof over a w x d block at p (its middle), h high, ridge along X (or Z).
func gable(p: Vector3, w: float, d: float, h: float, mat: Material, wall: Material, along_x := true) -> void:
	var o := 0.25
	if along_x:
		slab(PackedVector2Array([Vector2(-d / 2, 0), Vector2(d / 2, 0), Vector2(0, h)]), w - 0.1, p, wall, Vector3(0, 90, 0))
		var L := Vector2(d / 2 + o, h * (1.0 + 2.0 * o / d)).length()
		var a := rad_to_deg(atan2(h, d / 2))
		for s in [1.0, -1.0]:
			var g := group(p + Vector3(0, h + 0.06, 0), Vector3(a * s, 0, 0))
			var was := at
			at = g
			box(Vector3(0, -0.08, s * L / 2), Vector3(w + o * 2, 0.16, L), mat)
			at = was
	else:
		var g2 := group(p, Vector3(0, 90, 0))
		var was2 := at
		at = g2
		gable(Vector3.ZERO, d, w, h, mat, wall, true)
		at = was2

## A pyramid roof / spire.
func spire(p: Vector3, r: float, h: float, mat: Material, seg := 4) -> void:
	cyl(p, r, 0.02, h, mat, Vector3(0, 45 if seg == 4 else 0, 0), seg)

var _glb := {}
## A model of the 3D library, h high, repainted with the studio's surface.
func model(path: String, p: Vector3, h: float, yaw := 0.0, tint := Color.WHITE) -> void:
	if not path in _glb:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path, state) != OK:
			push_error("no model " + path)
			return
		var n: Node3D = doc.generate_scene(state)
		_glb[path] = n
	var i: Node3D = _glb[path].duplicate()
	at.add_child(i)
	var bb := AABB()
	var first := true
	for x in i.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var q: Node = x
		while q != i:
			t = (q as Node3D).transform * t
			q = q.get_parent()
		var b: AABB = t * (x as MeshInstance3D).get_aabb()
		bb = b if first else bb.merge(b)
		first = false
		for s in (x as MeshInstance3D).mesh.get_surface_count():
			var o = (x as MeshInstance3D).mesh.surface_get_material(s)
			var c: Color = o.albedo_color if o is BaseMaterial3D else Color.GRAY
			(x as MeshInstance3D).set_surface_override_material(s, m(c * tint, {"rough": 0.9, "grime": 0.5}))
	var k := h / maxf(bb.size.y, 0.001)
	i.scale = Vector3.ONE * k
	i.rotation_degrees.y = yaw
	i.position = p - Vector3(0, bb.position.y * k, 0)

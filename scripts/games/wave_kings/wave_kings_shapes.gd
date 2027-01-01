extends Node3D

## Wave Kings: shapes made in code. Boxes, tubes, balls and library models, added to one SurfaceTool as vertex-coloured
## triangles, so a whole scene is a handful of meshes. (The same helpers as Road Rage's world file: packs cannot share code.)

const MODELS := "res://games/wave_kings/models/"
static var _model_cache := {}       # model name -> [[PackedVector3Array, PackedVector3Array, Color, leaf kind]...]

static func new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, nrm: Vector3 = Vector3.ZERO) -> void:
	if nrm == Vector3.ZERO:
		nrm = (b - a).cross(d - a).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(nrm)
		st.add_vertex(v)

static func box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)]]
	var tall := size.y > 1.6   # walls and towers grow darker towards the ground
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1] * h
		var v: Vector3 = f[2] * h
		var c: Vector3 = n * h
		var shade := col if n.y > 0.5 else (col.darkened(0.28) if n.y < -0.5 else col.darkened(0.1 + 0.08 * absf(n.x)))
		var low := shade.darkened(0.16) if tall and absf(n.y) < 0.5 else shade
		var wn := (xf.basis * n).normalized()
		for p in [c - u - v, c + u - v, c + u + v, c - u - v, c + u + v, c - u + v]:
			st.set_color(low if p.y < 0.0 else shade)
			st.set_normal(wn)
			st.add_vertex(xf * p)

## A box with rounded edges (radius `r`): each face is a 3 x 3 grid whose outer rows bend round the
## edge, with smooth normals, so the light rolls over it. Vehicles are made of these.
static func rbox(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, r: float = 0.08) -> void:
	var h := size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.96)
	var inner := h - Vector3(r, r, r)
	for axis in 3:
		var ua := (axis + 1) % 3
		var va := (axis + 2) % 3
		var us := [-h[ua], -inner[ua], inner[ua], h[ua]]
		var vs := [-h[va], -inner[va], inner[va], h[va]]
		for sgn in [-1.0, 1.0]:
			var pts: Array = []
			var nrm: Array = []
			var cols: Array = []
			for iv in 4:
				for iu in 4:
					var p := Vector3.ZERO
					p[axis] = sgn * h[axis]
					p[ua] = us[iu]
					p[va] = vs[iv]
					var c := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
					var n := (p - c).normalized()
					pts.append(xf * (c + n * r))
					nrm.append((xf.basis * n).normalized())
					# the old box's painted light, bent round the corners: top bright, sides a little darker, underside dark
					cols.append(col.darkened(0.28 * maxf(-n.y, 0.0) + (0.1 + 0.08 * absf(n.x)) * (1.0 - absf(n.y))))
			for iv in 3:
				for iu in 3:
					var i0 := iv * 4 + iu
					for k in [i0, i0 + 1, i0 + 5, i0, i0 + 5, i0 + 4]:
						st.set_color(cols[k])
						st.set_normal(nrm[k])
						st.add_vertex(pts[k])

## A tube / cone standing on y = 0 (r1 at the bottom, r2 at the top), with a lid when r2 > 0.
static func cyl(st: SurfaceTool, xf: Transform3D, r1: float, r2: float, h: float, col: Color, seg: int = 8) -> void:
	var foot := col.darkened(0.14) if h > 1.2 else col   # tall things stand in their own shade
	var slope := (r1 - r2) / maxf(h, 0.001)              # a cone's sides lean: so do its normals
	for s in seg:
		var a0 := TAU * s / seg
		var a1 := TAU * (s + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var pts := [d0 * r1, d1 * r1, d1 * r2 + Vector3(0, h, 0), d0 * r1, d1 * r2 + Vector3(0, h, 0), d0 * r2 + Vector3(0, h, 0)]
		var nrm := [d0, d1, d1, d0, d1, d0]
		var low := [true, true, false, true, false, false]
		for i in 6:
			st.set_color(foot if low[i] else col)
			st.set_normal((xf.basis * ((nrm[i] as Vector3) + Vector3(0, slope, 0))).normalized())
			st.add_vertex(xf * pts[i])
		if r2 > 0.0:
			for p in [Vector3(0, h, 0), d0 * r2 + Vector3(0, h, 0), d1 * r2 + Vector3(0, h, 0)]:
				st.set_color(col.lightened(0.08))
				st.set_normal((xf.basis * Vector3.UP).normalized())
				st.add_vertex(xf * p)

static func ball(st: SurfaceTool, xf: Transform3D, r: float, col: Color, seg: int = 8, rings: int = 5) -> void:
	# a little rounder than asked, and shaded from a bright crown to a darker underside
	seg += 2
	rings += 1
	for i in rings:
		var p0 := PI * i / rings
		var p1 := PI * (i + 1) / rings
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var q := [Vector3(sin(p0) * cos(a0), cos(p0), sin(p0) * sin(a0)), Vector3(sin(p0) * cos(a1), cos(p0), sin(p0) * sin(a1)),
				Vector3(sin(p1) * cos(a1), cos(p1), sin(p1) * sin(a1)), Vector3(sin(p1) * cos(a0), cos(p1), sin(p1) * sin(a0))]
			for k in [0, 1, 2, 0, 2, 3]:
				var up: float = (q[k] as Vector3).y
				st.set_color(col.lightened(0.07 * up) if up > 0.0 else col.darkened(-0.2 * up))
				st.set_normal((xf.basis * q[k]).normalized())
				st.add_vertex(xf * (q[k] * r))

## A ring (a tyre, a steering wheel, a hoop) lying flat round the y axis: `r` to the middle of the
## tube, `t` the tube's own radius.
static func ring(st: SurfaceTool, xf: Transform3D, r: float, t: float, col: Color, seg: int = 14, sides: int = 6) -> void:
	for s in seg:
		for k in sides:
			var q: Array = []
			var nn: Array = []
			for c in [[s, k], [s + 1, k], [s + 1, k + 1], [s, k + 1]]:
				var a: float = TAU * float(c[0]) / seg
				var b: float = TAU * float(c[1]) / sides
				var n := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				q.append(Vector3(cos(a) * r, 0, sin(a) * r) + n * t)
				nn.append(n)
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal((xf.basis * nn[i]).normalized())
				st.add_vertex(xf * q[i])

## A tube from point a to point b (an arm, a pipe, a strut).
static func rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, seg: int = 6, r2: float = -1.0) -> void:
	var d := b - a
	var up := d.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	cyl(st, Transform3D(Basis(side, up, side.cross(up)), a), r, r if r2 < 0.0 else r2, d.length(), col, seg)

## A model from the library (games/wave_kings/models/<name>.glb), added to `st` like any other
## shape: its triangles take their material's colour as vertex colours, so it is lit, dimmed and
## instanced exactly like the code-built scenery. `leaf`: another colour for its leaves (blossom,
## autumn). Returns false when the file is not there (the caller then builds its old shape).
static func model(st: SurfaceTool, name: String, xf: Transform3D, dim: float = 0.0, leaf = null) -> bool:
	if not _model_cache.has(name):
		_model_cache[name] = _read_model(name)
	var parts: Array = _model_cache[name]
	if parts.is_empty():
		return false
	var box: AABB = _model_cache[name + "#box"]
	for part in parts:
		var col: Color = part[2]
		var kind: int = part[3]   # 0 = wood, rock, snow...; 1 = leaves; 2 = the darker leaves; 3 = the lighter ones; 4 = stone
		if kind == 4:                 # stone takes the colour of the country's own rock
			if leaf != null:
				col = leaf
		elif kind > 0:
			# the pack's greens are dull: every leaf takes the theme's colour (or the model's own, brightened)
			var want: Color = leaf if leaf != null else Color("4aa544")
			col = want if kind == 1 else (want.darkened(0.22) if kind == 2 else want.lightened(0.18))
		col = col.darkened(dim)
		var vs: PackedVector3Array = part[0]
		var ns: PackedVector3Array = part[1]
		for i in vs.size():
			# crowns are lit from above: the foot of the model a little darker
			var up := clampf((vs[i].y - box.position.y) / maxf(box.size.y, 0.01), 0.0, 1.0)
			st.set_color(col.darkened(0.2 * (1.0 - up)))
			st.set_normal((xf.basis * ns[i]).normalized())
			st.add_vertex(xf * vs[i])
	return true

## The same, stood on the ground at (x, z) and scaled so it is `h` metres tall.
static func plant(st: SurfaceTool, name: String, h: float, dim: float = 0.0, leaf = null, x: float = 0.0, z: float = 0.0, yaw: float = 0.0) -> bool:
	if not _model_cache.has(name):
		_model_cache[name] = _read_model(name)
	if (_model_cache[name] as Array).is_empty():
		return false
	var box: AABB = _model_cache[name + "#box"]
	var k := h / maxf(box.size.y, 0.01)
	var mid := box.position + box.size / 2.0
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(k, k, k))
	return model(st, name, Transform3D(b, Vector3(x, 0, z) - b * Vector3(mid.x, box.position.y, mid.z)), dim, leaf)

## The models' own materials are never drawn, but thrown away while their shader is still being compiled the game stands
## still until it is done (5 s on a first start, 2026-12-31).
static var _model_mats: Array = []
static func _read_model(name: String) -> Array:
	var path := MODELS + name + ".glb"
	if not ResourceLoader.exists(path):
		return []
	var scene := load(path) as PackedScene
	if scene == null:
		return []
	var root := scene.instantiate()
	var parts: Array = []
	var box := AABB()
	var first := true
	var todo: Array = [[root, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var it: Array = todo.pop_back()
		var node: Node = it[0]
		var xf: Transform3D = it[1]
		if node is Node3D:
			xf = xf * (node as Node3D).transform
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mesh: Mesh = (node as MeshInstance3D).mesh
			for si in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(si)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms = arr[Mesh.ARRAY_NORMAL]
				var idx = arr[Mesh.ARRAY_INDEX]
				var mat := mesh.surface_get_material(si)
				_model_mats.append(mat)
				var col := Color(0.6, 0.6, 0.6)
				if mat is BaseMaterial3D:
					col = (mat as BaseMaterial3D).albedo_color
				var mname := (str(mat.resource_name) if mat != null else "").to_lower()
				var kind := 0
				if mname in ["green", "orange"]:
					kind = 1
				elif mname == "darkgreen":
					kind = 2
				elif mname == "lightorange":
					kind = 3
				elif mname == "snow":
					col = Color("f4f8ff")
				elif mname in ["wood", "coconuts"]:
					col = Color("7a5230") if mname == "wood" else Color("5a3a22")
				elif mname == "rock":
					col = Color("8a8f96")
					kind = 4
				elif mname == "yellow":
					col = Color("f0c83a")
				elif mname == "cyan":
					col = Color("e85a8a")    # the flowers' other colour: pink reads better than the pack's dark teal
				elif mname == "white":
					col = Color("efe9dc")
				var vs := PackedVector3Array()
				var ns := PackedVector3Array()
				var count: int = idx.size() if idx != null and idx.size() > 0 else verts.size()
				for i in count:
					var vi: int = idx[i] if idx != null and idx.size() > 0 else i
					var v: Vector3 = xf * verts[vi]
					vs.append(v)
					ns.append((xf.basis * (norms[vi] if norms != null and norms.size() > vi else Vector3.UP)).normalized())
					if first:
						box = AABB(v, Vector3.ZERO)
						first = false
					else:
						box = box.expand(v)
				parts.append([vs, ns, Color(col.r, col.g, col.b), kind])
		for ch in node.get_children():
			todo.append([ch, xf])
	root.free()
	_model_cache[name + "#box"] = box
	return parts

static func at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))

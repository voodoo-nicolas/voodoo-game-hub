extends SceneTree

## Bakes the reef fish of Beached (id beached2) from Quaternius' Cute Fish pack (CC0) into small one-surface meshes
## with the colours in the vertices, so a whole school is one MultiMesh and one draw call (beached2_wildlife.gd).
## Every fish looks along +Z, its middle is at the origin and it is 1 m long.
##   godot --headless --path . --script res://tools/bake_beached2_fish.gd
const SRC := "D:/dev/3d/quaternius/cutefish/FBX/"
const OUT := "res://games/beached2/models/reef/"
const FISH := ["Clownfish", "BlueTang", "YellowTang", "MoorishIdol", "ParrotFish", "ButterflyFish", "Puffer", "Shark"]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for f in FISH:
		var doc := FBXDocument.new()
		var st := FBXState.new()
		if doc.append_from_file(SRC + f + ".fbx", st) != OK:
			print("BAKE cannot read ", f)
			continue
		var root: Node = doc.generate_scene(st)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		_walk(root, Transform3D.IDENTITY, verts, norms, cols)
		var box := AABB(verts[0], Vector3.ZERO)
		for v in verts:
			box = box.expand(v)
		var s := 1.0 / maxf(box.size.x, maxf(box.size.y, box.size.z))
		var along_x := box.size.x > box.size.z
		for i in verts.size():
			var v := (verts[i] - box.get_center()) * s
			verts[i] = Vector3(-v.z, v.y, v.x) if along_x else v
			if along_x:
				norms[i] = Vector3(-norms[i].z, norms[i].y, norms[i].x)
		var tool_ := SurfaceTool.new()
		tool_.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in verts.size():
			tool_.set_color(cols[i])
			tool_.set_normal(norms[i])
			tool_.add_vertex(verts[i])
		tool_.index()
		var mesh := tool_.commit()
		ResourceSaver.save(mesh, OUT + f.to_lower() + ".res", ResourceSaver.FLAG_COMPRESS)
		print("BAKE %s: %d triangles, box %s, along x %s" % [f, verts.size() / 3, box.size, along_x])
		root.free()
	quit()

func _walk(n: Node, xf: Transform3D, verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray) -> void:
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	var mesh: Mesh = null
	if n is MeshInstance3D:
		mesh = n.mesh
	elif n is ImporterMeshInstance3D:
		mesh = n.mesh.get_mesh()
	if mesh:
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var uv = a[Mesh.ARRAY_TEX_UV]
			var vc = a[Mesh.ARRAY_COLOR]
			var idx = a[Mesh.ARRAY_INDEX]
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			var c := mat.albedo_color if mat else Color.WHITE
			var img: Image = null
			if mat and mat.albedo_texture:
				img = mat.albedo_texture.get_image()
				if img.is_compressed():
					img.decompress()
			var order = idx if idx != null and idx.size() > 0 else range(v.size())
			for i in order:
				verts.append(here * v[i])
				norms.append((here.basis.inverse().transposed() * nn[i]).normalized())
				var k := c
				if img and uv != null and uv.size() > i:
					k = c * img.get_pixel(int(fposmod(uv[i].x, 1.0) * (img.get_width() - 1)), int(fposmod(uv[i].y, 1.0) * (img.get_height() - 1)))
				elif vc != null and vc.size() > i and mat and mat.vertex_color_use_as_albedo:
					k = c * vc[i]
				cols.append(k.srgb_to_linear())
	for ch in n.get_children():
		_walk(ch, here, verts, norms, cols)

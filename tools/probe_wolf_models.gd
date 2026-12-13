extends SceneTree
## Prints size, mesh / surface / vertex counts and animations of every Stonewater model.
func _initialize() -> void:
	var d := "res://games/wolf_pack/models/"
	for f in DirAccess.get_files_at(d):
		if not f.ends_with(".glb"):
			continue
		var n: Node3D = (load(d + f) as PackedScene).instantiate()
		var box := AABB()
		var first := true
		var verts := 0
		var surfs := 0
		var mats := []
		var stack: Array = [[n, n.transform]]
		while stack.size() > 0:
			var it = stack.pop_back()
			var nd: Node = it[0]
			if nd is MeshInstance3D and nd.mesh != null:
				var bb: AABB = (it[1] as Transform3D) * nd.mesh.get_aabb()
				box = bb if first else box.merge(bb)
				first = false
				for s in nd.mesh.get_surface_count():
					surfs += 1
					verts += nd.mesh.surface_get_array_len(s)
					var m = nd.mesh.surface_get_material(s)
					if m is BaseMaterial3D:
						mats.append("%s#%s%s" % [m.resource_name, m.albedo_color.to_html(false), "T" if m.albedo_texture else ""])
			for ch in nd.get_children():
				if ch is Node3D:
					stack.append([ch, (it[1] as Transform3D) * ch.transform])
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		print(f, " size=", box.size.snapped(Vector3(0.01, 0.01, 0.01)), " min=", box.position.snapped(Vector3(0.01, 0.01, 0.01)), " surf=", surfs, " v=", verts, " ", mats, " ", ap.get_animation_list() if ap else "")
		n.free()
	quit()

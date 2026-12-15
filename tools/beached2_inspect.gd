extends SceneTree

## Beached 2 dev helper: prints the node tree of the character files and the size of every model.
##   godot --headless --path . --script res://tools/beached2_inspect.gd

func _tree(n: Node, depth: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		extra = "  mesh surfaces %d  skin %s  skeleton %s" % [n.mesh.get_surface_count(), n.skin != null, n.skeleton]
	if n is Skeleton3D:
		extra = "  bones %d" % n.get_bone_count()
	print("  ".repeat(depth), n.name, " [", n.get_class(), "]", extra)
	if depth < 4:
		for c in n.get_children():
			if not (c is BoneAttachment3D) or depth < 3:
				_tree(c, depth + 1)

func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is Node3D:
		xf = xf * n.transform
	if n is MeshInstance3D and n.mesh:
		var b: AABB = xf * n.mesh.get_aabb()
		acc[0] = b if acc[0] == null else acc[0].merge(b)
	for c in n.get_children():
		_aabb(c, xf, acc)

func _init() -> void:
	for f in DirAccess.get_files_at("res://scripts/games/beached2"):
		if f.ends_with(".gd"):
			var sc = load("res://scripts/games/beached2/" + f)
			print("script ", f, " -> ", "ok" if sc != null and sc.can_instantiate() else "BROKEN")
	var base := "res://games/beached2/models/"
	for f in ["chars/Superhero_Female_FullBody.gltf", "chars/Female_Peasant.gltf", "chars/Hair_Long.gltf", "chars/Male_Ranger.gltf"]:
		print("== ", f)
		var s: Node = load(base + f).instantiate()
		_tree(s, 0)
		s.free()
	for kit in ["ksurv", "kpir", "knat", "qpir"]:
		var line: String = str(kit) + ": "
		for f in DirAccess.get_files_at(base + kit):
			if not f.ends_with(".glb"):
				continue
			var s: Node = load(base + kit + "/" + f).instantiate()
			var acc := [null]
			_aabb(s, Transform3D.IDENTITY, acc)
			if acc[0] != null:
				var b: AABB = acc[0]
				line += "%s %.1fx%.1fx%.1f y0 %.1f | " % [f.get_basename(), b.size.x, b.size.y, b.size.z, b.position.y]
			s.free()
		print(line)
	quit()

extends SceneTree
## Ball Climb: builds the 3D world of levels without a window (script faults, build times, triangle counts).
##   godot --headless --path . --script res://tools/test_ball_climb_world.gd -- [level,level,...]
const Climb = preload("res://scripts/games/bouncy_ball/bouncy_ball_climb.gd")

func _initialize() -> void:
	var World = load("res://scripts/games/bouncy_ball/bouncy_ball_world.gd")
	var a := OS.get_cmdline_user_args()
	var list: Array = Array(a[0].split(",")) if a.size() > 0 else range(1, 101, 5)
	var c = Climb.new()
	c.reset(int(list[0]))
	var w = World.new()
	root.add_child(w)
	await process_frame
	w.setup(c)
	for q in list:
		for skull in ([false, true] if a.size() == 0 and int(q) == 1 else [false]):
			c.reset(int(q))
			w.voodoo = skull
			var t0 := Time.get_ticks_msec()
			w.rebuild()
			var tris := [0]
			var nodes := [0]
			_count(w.level_root, tris, nodes)
			for i in 30:
				c.step(1.0 / 60.0)
				w._sync(1.0 / 60.0, false)
			print("WORLD %s %s: %d ms (level part %d), %d nodes, %d k tris" % [q, c.place.name, Time.get_ticks_msec() - t0, w.build_ms, nodes[0], tris[0] / 1000])
			await process_frame
	quit()

func _count(n: Node, tris: Array, nodes: Array) -> void:
	nodes[0] += 1
	var m: Mesh = null
	var k := 1
	if n is MeshInstance3D:
		m = n.mesh
	elif n is MultiMeshInstance3D:
		m = n.multimesh.mesh
		k = n.multimesh.instance_count
	if m is ArrayMesh:
		for s in m.get_surface_count():
			tris[0] += m.surface_get_array_len(s) / 3 * k
	for ch in n.get_children():
		_count(ch, tris, nodes)

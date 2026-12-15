extends SceneTree
## Beached 2: pictures of the Mixamo castaway on her own (front, back, poses) to judge the look and the clips.
##   godot --path . --resolution 1280x720 --script res://tools/shot_beached2_woman.gd -- <out folder> [look]
const Castaway = preload("res://scripts/games/beached2/beached2_castaway.gd")

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var look: String = args[1] if args.size() > 1 else "female5"
	DirAccess.make_dir_recursive_absolute(out)
	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.72, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	world.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.86, 0.78, 0.6)
	floor_mi.material_override = fm
	world.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.fov = 32.0
	world.add_child(cam)
	var c = Castaway.new()
	c.look = look
	world.add_child(c)
	await _wait(6)
	print("SHOT mix: ", c._mix, " toon: ", c._toon, " scale: ", c.rig.scale, " clips: ", c._ap.get_animation_list().size() if c._ap else 0)
	var views := [["front", 0.0, "Idle"], ["face", 0.0, "Idle"], ["side", 90.0, "Idle"], ["back", 180.0, "Idle"], ["walk", 35.0, "Walking"], ["run", 60.0, "Running"],
		["dance", 20.0, "Belly_Dance"], ["sit", 30.0, "Sitting_Idle"], ["chop", 40.0, "Standing_Melee_Attack_Downward"],
		["fish", 50.0, "Fishing_Cast"], ["sleep", 30.0, "Sleeping_Idle"], ["pick", 30.0, "Picking_Up"], ["dig", 30.0, "Digging"],
		["swim", 60.0, "Swimming"], ["dying", 30.0, "Dying"]]
	for v in views:
		var ang := deg_to_rad(float(v[1]))
		cam.position = Vector3(sin(ang) * 4.6, 1.25, cos(ang) * 4.6)
		cam.look_at(Vector3(0, 0.85, 0))
		if str(v[0]) == "face":
			cam.position = Vector3(0.25, 1.42, 1.3)
			cam.look_at(Vector3(0, 1.4, 0))
		if c._ap and c._ap.has_animation(str(v[2])):
			c.set_process(false)
			c._ap.play(str(v[2]))
			c._ap.seek(minf(c._ap.get_animation(str(v[2])).length * 0.45, 3.0), true)
		await _wait(4)
		root.get_texture().get_image().save_png(out + "/woman_" + str(v[0]) + ".png")
		print("SHOT ", v[0])
	quit()

extends SceneTree
## Sniper Shot: a line-up of the women, and one of them in every pose, to look at.
##   godot --path . --audio-driver Dummy --resolution 1600x900 --script res://tools/shot_sniper_shot_women.gd -- <out dir>
const Woman = preload("res://scripts/games/sniper_shot/sniper_shot_woman.gd")
const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")

func _initialize() -> void:
	_run(OS.get_cmdline_user_args()[0])

func _run(out: String) -> void:
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("7fb6c9")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("cfe0ee")
	env.environment.ambient_light_energy = 0.55
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.1
	w.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 28
	w.add_child(cam)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(30, 30)
	floor_.material_override = StandardMaterial3D.new()
	floor_.material_override.albedo_color = Color("d8c79a")
	w.add_child(floor_)
	var all := []
	for i in 8:
		var g := Woman.new()
		w.add_child(g)
		g.build(Data.WOMEN[i], Data.RIFLES[i % 6])
		g.position.x = (i - 3.5) * 0.95
		all.append(g)
	cam.position = Vector3(0, 1.3, 9.6)
	cam.look_at(Vector3(0, 0.95, 0))
	await _wait(40)
	await _save(out + "/lineup.png")
	for g in all:
		g.rotation.y = PI
	await _wait(5)
	await _save(out + "/lineup_back.png")
	var poses := ["aim", "crouch_aim", "crouch", "crouch_run", "prone", "crawl", "run", "cheer"]
	for i in 8:
		all[i].rotation.y = deg_to_rad(55)
		all[i].position.x = (i - 3.5) * 1.15
		all[i].pose(poses[i])
	cam.position = Vector3(0, 1.5, 11.0)
	cam.look_at(Vector3(0, 0.85, 0))
	await _wait(90)
	await _save(out + "/poses.png")
	for i in 8:
		all[i].visible = i in [2, 6]
	all[2].position = Vector3(-0.35, 0, 0)
	all[6].position = Vector3(0.4, 0, 0)
	for i in [2, 6]:
		all[i].pose("idle")
		all[i].rotation.y = 0.15
	cam.position = Vector3(0, 1.5, 2.6)
	cam.look_at(Vector3(0, 1.38, 0))
	await _wait(60)
	await _save(out + "/close.png")
	cam.position = Vector3(0, 0.55, 1.9)
	cam.look_at(Vector3(0, 0.25, 0))
	await _wait(10)
	await _save(out + "/feet.png")
	for i in 8:
		all[i].visible = i < 4
		all[i].pose("idle")
		all[i].position = Vector3((i - 1.5) * 0.36, 0, 0)
		all[i].rotation.y = 0.1
	cam.position = Vector3(0, 1.62, 2.0)
	cam.look_at(Vector3(0, 1.6, 0))
	await _wait(50)
	await _save(out + "/faces.png")
	quit()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _save(p: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(p)
	print("saved ", p)

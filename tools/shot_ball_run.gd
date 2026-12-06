extends SceneTree
## Ball Run screenshots: godot --path . --resolution 540x1170 --script res://tools/shot_ball_run.gd -- <out_dir>
## Landing, play (Classic) at a few distances, Skull Mode, Shop.
func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _snap(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	change_scene_to_file("res://scenes/games/ball_run/ball_run.tscn")
	await _wait(30)
	var g = current_scene
	_snap(out, "landing")
	g._start(1)
	g.home.visible = false
	paused = false
	g.engine.shield_t = 999.0
	Engine.time_scale = 3.0
	var shots := {120.0: "play_1", 380.0: "play_2", 650.0: "play_3"}
	for at in shots:
		var guard := 0
		while g.engine.dist < at and guard < 4000:
			g.engine.shield_t = 999.0
			g.shield = true
			if g.engine.kind_at(g.engine.s + 2.0) == 0 and g.engine.on_ground():
				g.engine.jump()
			if g.engine.over:
				g.engine.revive()
			await _wait(1)
			guard += 1
		Engine.time_scale = 1.0
		await _wait(2)
		_snap(out, shots[at])
		Engine.time_scale = 3.0
	g._set_skin("voodoo")
	g.engine.shield_t = 0.0
	g.engine.boost_t = 0.0
	await _wait(40)
	_snap(out, "skull")
	g._set_skin("classic")
	g.progress["wallet"] = 150
	Engine.time_scale = 1.0
	g.home.visible = true
	g._open_shop()
	await _wait(10)
	_snap(out, "shop")
	quit()

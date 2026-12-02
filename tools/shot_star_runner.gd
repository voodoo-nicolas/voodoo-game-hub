extends SceneTree
## Star Runner Reloaded screenshots: godot --path . --resolution 540x1170 --script res://tools/shot_star_runner.gd -- <out_dir>
## Landing, the three stage looks in the 3D city, a boss, Skull Mode, Retro look.
func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _snap(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func _fly(g, frames: int) -> void:
	for i in frames:
		g.engine.invuln = 9.0 if i < frames - 2 else 0.0
		g.engine.shield = 100
		g.engine.steer(Vector2(sin(i * 0.05) * 0.02, 0.0))
		await process_frame

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	change_scene_to_file("res://scenes/games/star_runner/star_runner.tscn")
	await _wait(40)
	var g = current_scene
	_snap(out, "landing")
	if not g.city_view:
		g._toggle_look()
	g._new_game(1)
	g.home.visible = false
	paused = false
	await _fly(g, 240)
	_snap(out, "planet")
	g.engine.stage = 2
	g.engine.start_stage()
	await _fly(g, 240)
	_snap(out, "belt")
	g.engine.stage = 3
	g.engine.start_stage()
	await _fly(g, 240)
	_snap(out, "space")
	g.engine.stage = 1
	g.engine.start_stage()
	g.engine.stage_t = 47.0
	await _fly(g, 200)
	_snap(out, "boss")
	g._set_skin("voodoo")
	await _fly(g, 60)
	_snap(out, "skull")
	g._set_skin("classic")
	g._toggle_look()
	await _fly(g, 30)
	_snap(out, "retro")
	g._toggle_look()
	quit()

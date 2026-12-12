extends SceneTree

## Thrust in action: the computer flies both craft (attract mode) so the speed feel can be seen.
##   godot --path . --resolution 1280x720 --script res://tools/shot_thrust_action.gd -- <out_dir> [theme ...]
## Saves a few frames per land; the battle save is removed afterwards.

var game: Control

func _initialize() -> void:
	_run()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://thrust_shots"
	var themes: Array = args.slice(1) if args.size() > 1 else ["valley", "desert", "glacier", "volcano"]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var had_save := FileAccess.file_exists("user://hover_duel_save.json")
	await _wait(3)
	change_scene_to_file("res://scenes/games/hover_duel/hover_duel.tscn")
	await _wait(25)
	game = current_scene
	for th in themes:
		game.home.play_now(game._new_vs.bind(1))
		game.briefing = false
		game.brief_dialog.visible = false
		game.engine.reset(th, 321, ["skimmer", "hornet"], [3, 3])
		game._rebuild_terrain()
		game.started = true
		game.zoom = 0.0
		for q in 4:
			await _wait(70)
			game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%d.png" % [th, q]))
			print("SHOT ", th, " ", q, " zh0=", game.engine.crafts[0].zh, " v=", game.engine.crafts[0].v.length())
	game.started = false
	if not had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://hover_duel_save.json"))
	quit()

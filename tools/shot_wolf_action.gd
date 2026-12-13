extends SceneTree

## Stonewater in action: starts a campaign mission and saves frames while the hero runs about.
##   godot --path . --resolution 1280x720 --script res://tools/shot_wolf_action.gd -- <out_dir> <mission id> [<mission id> ...]
## Needs a window (no --headless). Removes the hunt save afterwards.

var game: Control

func _initialize() -> void:
	_run()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://wolf_shots"
	var ids: Array = args.slice(1) if args.size() > 1 else ["c01", "c03"]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var had_save := FileAccess.file_exists("user://wolf_pack_save.json")
	await _wait(3)
	change_scene_to_file("res://scenes/games/wolf_pack/wolf_pack.tscn")
	await _wait(25)
	game = current_scene
	# Optional view levels: ids like "c01@1@3" = mission, view index, zoom index (see VIEWS / ZOOMS in the game).
	for id_arg in ids:
		var parts: PackedStringArray = str(id_arg).split("@")
		var id: String = parts[0]
		if parts.size() > 1:
			game.view_i = int(parts[1])
			game.zoom_i = int(parts[2]) if parts.size() > 2 else 2
		var m: Dictionary = game.Data.mission(id)
		game.home.play_now(game._start_setup.bind({"kind": "campaign", "mission": id, "rank": int(m.rank)}))
		await _wait(20)
		for q in 4:
			for i in 50:
				# Run toward the current order marker (or prey), a cheap autopilot.
				var mk = game.engine.order_marker()
				var dirv := Vector2.RIGHT.rotated(q * 1.3 + game.engine.time * 0.2)
				if mk != null:
					dirv = (mk - game.engine.hero.p).normalized()
				Input.action_release("ui_accept")
				game.engine.hero.v = dirv * 300.0
				await process_frame
			game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%d.png" % [id, q]))
			print("SHOT ", id, " ", q, " pos=", game.engine.hero.p, " order=", game.engine.order_i)
	game.started = false
	if not had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://wolf_pack_save.json"))
	quit()

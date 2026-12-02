extends SceneTree

## Archery Master: Landing + aiming (bow) + zoomed-in screenshots.
##   godot --path . --resolution 450x1000 --script res://tools/shot_archery.gd -- <out_dir>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://archery_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_go(out_dir)

func _snap(out_dir: String, nm: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))
	print("SHOT ", nm)

func _go(out_dir: String) -> void:
	for i in 3:
		await process_frame
	change_scene_to_file("res://scenes/games/archery/archery.tscn")
	for i in 90:
		await process_frame
	_snap(out_dir, "landing")
	var g = current_scene
	g.home.play_now(g._new_game.bind(0))
	for i in 30:
		await process_frame
	_snap(out_dir, "aim")
	g._fire(Vector2(0.1, 0.1))
	for i in 50:
		await process_frame
	_snap(out_dir, "zoom")
	quit()

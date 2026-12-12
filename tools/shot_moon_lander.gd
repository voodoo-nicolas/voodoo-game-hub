extends SceneTree

## Moon Lander RELOADED: screenshots of chosen levels, mid-flight near the ground
## (owner 2026-12-11: check the look of a world without flying there).
##   godot --path . --resolution 720x1280 --script res://tools/shot_moon_lander.gd -- <out_dir> <level> [<level> ...]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: -- <out_dir> <level>...")
		quit(2)
		return
	_run(args[0], args.slice(1))

func _run(out_dir: String, levels: Array) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for i in 3:
		await process_frame
	change_scene_to_file("res://scenes/games/moon_lander/moon_lander.tscn")
	for i in 20:
		await process_frame
	var g = current_scene
	g._start(true)
	if g.home:
		g.home.hide_home()
	for lv in levels:
		var e = g.engine
		e.level = int(lv)
		e.new_terrain()
		g.view.setup(e)
		# Hover low over the ×5 pad (the deepest spot) so the rock fills the view.
		var p: Dictionary = e.pads[0]
		e.pos = Vector2((p.x0 + p.x1) / 2.0 + 260.0, p.y - 220.0)
		e.vel = Vector2.ZERO
		g.view.reset_camera(e)
		g._update_hud()
		for k in 40:
			e.pos = Vector2((p.x0 + p.x1) / 2.0 + 260.0, p.y - 220.0)
			e.vel = Vector2.ZERO
			e.fuel = e.max_fuel()
			e.state = "flying"
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png(out_dir.path_join("level_%s.png" % lv))
		print("shot level ", lv, " ", e.world().name, " ", e.kind)
	quit(0)

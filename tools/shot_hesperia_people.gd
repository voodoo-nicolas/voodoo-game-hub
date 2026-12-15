extends SceneTree
## Hesperia cartoon people check (2026-12-14): hero (male / female) among the cove villagers, a swing,
## the inn and the shop.
##   godot --path . --resolution 1280x720 --script res://tools/shot_hesperia_people.gd -- <out_dir>
## Shares the user's real save: it is backed up and put back at the end.

var out := "user://shots_hesperia_people"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _shot(name: String, frames: int = 12) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)

func _run() -> void:
	var WS = load("res://scripts/games/hesperia/world_state.gd")
	var had := FileAccess.file_exists(WS.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(WS.SAVE_PATH) if had else ""
	for male in [true, false]:
		var g = load("res://scenes/games/hesperia/hesperia.tscn").instantiate()
		root.add_child(g)
		for i in 5:
			await process_frame
		g.new_journey()
		for i in 5:
			await process_frame
		var cr = g.get_node("HesperiaCreate")
		cr._pick_body(male)
		cr._next()
		for i in 20:
			await process_frame
		cr.edit.text = "Ione"
		cr._next()
		for i in 30:
			await process_frame
		g.game.ui.close()
		g.game.prologue_running = false
		WS.set_flag("prologue_done")
		WS.add_item("gaff")
		var tag := "m" if male else "f"
		g.game._load_area("b7", Vector2(15.5 * 16, 25 * 16))
		g.game.ui.close()
		await _shot(tag + "1_village", 40)
		g.game.player._press_a()
		await _shot(tag + "2_swing", 6)
		if male:
			g.game._load_area("b7", Vector2(9 * 16, 20 * 16))
			g.game.ui.close()
			await _shot(tag + "3_baker_nonna", 30)
			g.game._load_area("b7_inn", Vector2(7.5 * 16, 5 * 16))
			g.game.ui.close()
			await _shot(tag + "4_inn", 30)
			g.game._load_area("b7_shop", Vector2(7 * 16, 6.5 * 16))
			g.game.ui.close()
			await _shot(tag + "5_shop", 30)
		g.queue_free()
		for i in 5:
			await process_frame
	if had:
		var f := FileAccess.open(WS.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	quit()

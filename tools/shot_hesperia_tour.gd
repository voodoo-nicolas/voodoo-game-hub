extends SceneTree
## Hesperia art/tile audit: one screenshot per area of the slice (overworld, interiors, dungeons, bosses).
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tools/shot_hesperia_tour.gd -- <out_dir>
## Shares the user's real save: it is backed up and put back at the end.

var out := "user://shots_hesperia_tour"
const SPOTS := [
	["b7", Vector2(256, 300), "cove_village"], ["b7", Vector2(120, 380), "cove_shore"], ["b7", Vector2(400, 120), "cove_north"],
	["b6", Vector2(256, 200), "cliffs"], ["b6", Vector2(256, 380), "cliffs_south"],
	["c7", Vector2(200, 200), "marsh"], ["c7", Vector2(150, 330), "marsh_south"],
	["b7_inn", Vector2(120, 110), "inn"], ["b7_shop", Vector2(120, 110), "shop"],
	["d0_r1", Vector2(200, 180), "gull_cave"], ["d0_r2", Vector2(200, 120), "gull_cave_2"], ["d0_boss", Vector2(200, 160), "crab_lair"],
	["d1_r1", Vector2(200, 180), "sanctum"], ["d1_r2", Vector2(200, 120), "sanctum_2"], ["d1_boss", Vector2(200, 170), "hydra"],
]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _shot(name: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)

func _run() -> void:
	var WS = load("res://scripts/games/hesperia/world_state.gd")
	var had := FileAccess.file_exists(WS.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(WS.SAVE_PATH) if had else ""
	var g = load("res://scenes/games/hesperia/hesperia.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.new_journey()
	var card = g.get_node("HesperiaCard")
	g._on_look_picked(card, true, "brown")
	var ed = g.find_children("*", "LineEdit", true, false).filter(func(n): return not n.is_queued_for_deletion() and n.is_visible_in_tree())[0]
	ed.text = "Ione"
	g._on_name_done(ed.get_parent().get_parent().get_parent(), ed, true, "brown", true)
	for i in 30:
		await process_frame
	g.game.ui.close()
	g.game.prologue_running = false
	WS.set_flag("prologue_done")
	WS.add_item("gaff")
	WS.add_item("torch")
	for s in SPOTS:
		g.game._load_area(s[0], s[1])
		g.game.ui.close()
		await _shot(s[2])
	if had:
		var f := FileAccess.open(WS.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	quit()

extends SceneTree
## Evolution §19f box audit (STANDARDS §19f): every menu screen, every pop-up, the pause menu and the in-game
## 🧬 screen, so the boxes can be counted on the pictures. Run on a throwaway user:// folder (APPDATA pointed
## at a temp dir): it starts a run and fakes progress with the dev functions.
##   godot --path . --fixed-fps 60 --resolution 1540x720 --script res://tools/shot_evolution_boxes.gd -- <out_dir> [text_size 0|2]

var g
var out := ""

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, frames: int = 30) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _close_popups() -> void:
	g._popup_queue.clear()
	g.popup.visible = false
	paused = false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	if args.size() > 1:
		var st := root.get_node_or_null("Settings")
		if st != null and st.has_method("set_text_size"):
			st.set_text_size(int(args[1]))
	set_meta("intro_left_evolution", Time.get_ticks_msec() + 1000000000)  # skip the intro film
	change_scene_to_file("res://scenes/games/evolution/evolution.tscn")
	await _wait(40)
	g = current_scene
	for ch in g.get_children():            # the intro film, if it still came up
		if ch is CanvasLayer and ch.layer == 99:
			ch.queue_free()
	var cloud = g.get_node_or_null("cloud")
	if cloud != null:
		cloud.queue_free()
	await _shot("00_landing", 60)
	for s in ["difficulty", "creature", "records", "options", "howto"]:
		g.home.go_screen(s)
		await _shot("01_" + s, 50)
		g.home.go_screen("landing")
		await _wait(20)
	# a run: a size-6 creature with a few traits and DNA to spend
	g.review_play()
	paused = false
	await _wait(20)
	_close_popups()
	g.engine.dev_dna(60)
	g._update_hud()
	await _shot("10_play_hud", 60)
	g._show_popup("Size 6!", "You grew. Bigger creatures notice you now, and smaller ones flee.")
	await _shot("11_popup", 40)
	_close_popups()
	g._open_info()
	await _shot("20_tree_overview", 40)
	g.screens._on_node_selected("fins")
	await _shot("21_tree_trait", 30)
	g.screens._on_node_selected("plan_marlin")
	await _shot("22_tree_plan", 30)
	g.screens._show_tab(false)
	await _shot("23_creature_tab", 30)
	g.screens.close()
	g._on_screens_closed()
	paused = false
	await _wait(10)
	g._toggle_dev()
	await _shot("30_dev_panel", 20)
	g._toggle_dev()
	g._on_pause()
	await _shot("40_pause", 40)
	g.home._on_restart()            # the kit closes the pause menu, the game asks first
	await _shot("41_restart_dialog", 30)
	g._restart_no()
	await _wait(10)
	paused = false
	g.prefs["hardcore"] = true
	g.endless = false
	g._game_over()
	await _shot("50_game_over", 40)
	quit()

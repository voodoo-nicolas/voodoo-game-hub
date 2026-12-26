extends SceneTree

## lot_escape tier perks (2026-12-25): one help that sets no records, Resume, hidden while paused, a background for subscribers.
##   python tools/solo_run.py "" res://tools/test_lot_escape_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/lot_escape/home_kit.gd")

var out := ""
var fails := 0
var g: Control

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("SOLO FAIL: ", what)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(n: String, secs := 0.8) -> void:
	await create_timer(secs).timeout
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _stat(k: String) -> int:
	return int(g.info.get_stat(k))

func _on(n: Node, what: String) -> void:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			ok(g.get_global_rect().grow(2.0).encloses((b as Button).get_global_rect()), "on screen: " + what + " " + (b as Button).text)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/lot_escape/lot_escape.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.home.play_now(func(): g._load_level(1))
	await _shot("2_play", 0.8)
	_on(g, "play")
	g.home.pause()
	await _wait(4)
	ok(g.holder.modulate.a == 0.0, "hidden while paused")
	await _shot("2b_pause")
	g.home.resume_play()
	await _wait(3)
	ok(g.holder.modulate.a == 1.0, "back after the pause")
	var h: Array = g.engine.hint()
	g.engine.slide(int(h[0]), int(h[1]))
	g._refresh()
	ok(g.home.try_help(g._help_hint), "the help works")
	ok(Kit.helps_left("lot_escape") == 0, "one help")
	await _shot("2c_hint", 0.4)
	g.home.go_home()
	await _wait(60)
	g = current_scene
	await _shot("2d_landing_resume")
	g.home.play_now(g._load_saved_game)
	await _wait(5)
	ok(g.helped and g.engine.moves == 1, "Resume: the same puzzle, the help still counted")
	var before := _stat("Levels cleared")
	g._solve_all()
	await _shot("3_solved_helped", 1.2)
	ok(_stat("Levels cleared") == before, "solved with a help: no record")
	g.home.play_now(func(): g._load_level(1))
	g._solve_all()
	await _shot("4_solved", 1.2)
	ok(_stat("Levels cleared") == before + 1, "solved alone: it counts")
	Kit.access_test = 1
	g.extras.pick(1)
	g._set_skin("classic")
	g.home.play_now(func(): g._load_level(1))
	await _shot("5_look", 0.8)
	Kit.access_test = 0
	g.extras.queue_redraw()
	Kit.access_test = 1
	g._open_shop()
	await _shot("6_shop_sub", 0.5)
	g._shop_pick("gold")
	ok(g.car_id == "gold" and not g.owned.has("gold"), "a subscriber drives any car")
	Kit.access_test = 0
	g._open_shop()
	await _shot("6b_shop", 0.5)
	g.shop_panel.hide()
	g._open_select()
	await _shot("7_levels", 0.5)
	g.home.hide_home()
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await process_frame
	if g.select_panel.visible or g.home.pause_overlay.visible:
		fails += 1
		print("FAIL  Back on Levels must only close Levels")
	else:
		print("ok    Back closes Levels")
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

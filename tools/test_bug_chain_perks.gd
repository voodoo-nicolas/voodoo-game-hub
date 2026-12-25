extends SceneTree

## Bug Chain tier perks (2026-12-24): Continue once a game (records stay), leaving after a lost life neither skips the level nor saves the life, launchers for subscribers.
##   python tools/solo_run.py "" res://tools/test_bug_chain_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/bug_chain/home_kit.gd")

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

func _inside(c: Control, what: String) -> void:
	ok(g.get_global_rect().grow(2.0).encloses(c.get_global_rect()), "on screen: " + what)

func _buttons(n: Node, what: String) -> void:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			_inside(b, what + " " + (b as Button).text)

func _pit() -> void:
	g.engine.losing = true

func _lose_all() -> void:
	var guard := 0
	while not g.over and guard < 4000:
		guard += 1
		if g.between:
			g._retry_level()
		_pit()
		g._process(0.05)
	await _wait(3)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/bug_chain/bug_chain.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("bug_chain") == 1, "free: one Continue")
	_buttons(g.home, "Landing")
	g.home.play_now(g._new_run.bind("campaign", 6))
	await _wait(5)
	await _shot("2_play", 5.0)
	_inside(g.score_label, "score")
	_inside(g.info_label, "level line")
	var before: int = g.lives
	_pit()
	g._save_game()   # what leaving does while the chain slides into the pit
	ok(g.lives == before - 1, "leaving during the slide still costs the life")
	g._load_saved_game()
	ok(g.level == 6 and g.lives == before - 1, "resume: the same level, one life less")
	g.engine.score = 700
	await _lose_all()
	ok(g.over and _stat("Best score") == 700, "the record counts")
	await _shot("3_over", 1.8)
	_buttons(g.end_dialog, "card")
	g._on_over_main()
	await _wait(3)
	ok(g.helped and not g.over and g.lives == 1 and g.level == 6 and g.engine.score == 700, "Continue: one life, same level, same score")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.engine.score == 700, "resume keeps the score and the used Continue")
	g._level_cleared()
	await _shot("4_cleared", 0.8)
	_buttons(g.win_dialog, "cleared card")
	ok(_stat("Levels cleared") == 0 and _stat("Best score") == 700 and g._reached() == 7, "a helped level opens the next, no record")
	g._load_saved_game()
	ok(g.level == 7, "leaving after a cleared level goes on with the next one")
	await _lose_all()
	ok(_stat("Best score") == 700 and not g._may_continue(), "only once a game, no record")
	await _shot("5_over_helped", 1.0)
	g._new_run("endless", 1)
	g.lives = 1
	_pit()
	g._save_game()
	ok(g.over and not FileAccess.file_exists(g.SAVE_PATH), "leaving during the last lost life ends the game")
	g._on_over_second()
	await _shot("5b_no_help_left", 1.0)
	_buttons(g.end_dialog, "card, no help")
	g.home.show_home()
	g._open_level_select()
	await _shot("6_levels", 0.8)
	g.home.play_now(g._new_run.bind("campaign", 26))
	g.pad = 1
	ok(g._pad_look() == g.PADS[0], "free: the leaf launcher")
	Kit.access_test = 1
	ok(g._pad_look() == g.PADS[1] and Kit.helps_left("bug_chain") == 4, "subscriber: golden launcher, five a day (one is used)")
	await _shot("7_golden", 4.0)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

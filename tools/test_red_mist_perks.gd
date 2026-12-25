extends SceneTree

## Red Mist tier perks (2026-12-24): one Spotter that sets no record, tags and tutorial kept right, leaving after the last shot counts, gear 25% off for subscribers.
##   python tools/solo_run.py "" res://tools/test_red_mist_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/red_mist/home_kit.gd")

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
	change_scene_to_file("res://scenes/games/red_mist/red_mist.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("red_mist") == 1, "free: one Continue")
	_on(g.home, "Landing")
	g._open_contracts()
	await _shot("1b_contracts")
	g.home.show_home()
	g._open_armory()
	await _shot("1c_armory")
	g.home.show_home()
	# the tutorial leaves nothing behind
	g.home.play_now(g._start_tutorial)
	await _shot("1d_tutorial")
	_on(g.coach, "tutorial")
	g._save_game()
	g._coach_skip()
	await _wait(40)
	g = current_scene   # Home reloads the game
	ok(not FileAccess.file_exists(g.SAVE_PATH), "no fake contract after the tutorial")
	g._load_progress()
	ok(g.progress.get("tut_done", false), "the tutorial is remembered")
	g.home.play_now(g._start_contract.bind(0))
	await _shot("2_brief")
	_on(g.brief_panel, "briefing")
	g._on_begin()
	await _shot("3_play", 1.5)
	for b in [g.fire_btn, g.hold_btn, g.tag_btn, g.pause_btn, g.help_btn]:
		ok(g.get_global_rect().encloses(b.get_global_rect()), "on screen " + b.text)
	ok(Kit.helps_left("red_mist") == 1, "free: one Spotter")
	g.engine.score = 40
	g.tagged[1] = true
	g.tags_made = 1
	g._on_spotter()
	ok(g.helped and g.clean_score == 40 and Kit.helps_left("red_mist") == 0, "the Spotter marks the run")
	g._set_zoom(6.0)
	await _shot("4_scope", 1.0)
	g._save_game()
	g.tagged.clear()
	g._load_saved_game()
	ok(g.helped and g.clean_score == 40 and g.tagged.has(1) and g.spotter_t > 0.0, "Resume keeps the tags and the mark")
	for tg in g.engine.targets:
		if not tg.civ:
			tg.state = "down"
			tg.down_t = 1.0
	g.engine.kills = g.engine.count_targets()
	g.engine.shots = 5
	g.engine.hits = 5
	g.engine.score = 900
	g.engine._end(true, "done")
	g._save_game()   # what leaving in the slow motion does
	ok(g.result_shown and int(g.progress.stars["0"]) == 1 and int(g.progress.reached) == 1, "leaving after the last shot counts; 1 star with the Spotter")
	ok(_stat("Best score") == 40 and _stat("Perfect contracts") == 0, "best score from before the Spotter")
	await _shot("5_won", 1.0)
	_on(g.end_dialog, "result")
	g._start_contract(0)
	ok(not g.helped, "a new try is clean")
	g._on_begin()
	g.engine.score = 500
	g.engine._end(false, "time")
	g._show_result()
	ok(_stat("Best score") == 500, "a clean run counts in full")
	await _shot("6_lost", 1.0)
	_on(g.end_dialog, "result lost")
	g.progress.cash = 350
	g._buy("scope", g.home.card("x"))
	ok(int(g.progress.kit.get("scope", 0)) == 0, "free: 400 is the price")
	g.prefs["reticle"] = 3
	ok(g._dot_index() == 0, "free: subscriber dots off")
	Kit.access_test = 1
	ok(g._dot_index() == 3 and g._cost(400) == 300, "subscriber: dots, 25% off")
	g._buy("scope", g.home.card("x"))
	ok(int(g.progress.kit.get("scope", 0)) == 1 and int(g.progress.cash) == 50, "bought for 300")
	g.home.show_home()
	g._open_armory()
	await _shot("7_armory_sub")
	g.home.show_home()
	g.home.play_now(g._start_contract.bind(1))
	g._on_begin()
	await _wait(5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

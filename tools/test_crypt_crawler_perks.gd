extends SceneTree

## Crypt Crawler tier perks (2026-12-24): Continue once a run (records stay), leaving while falling counts, torch colours, wide view.
##   python tools/solo_run.py "" res://tools/test_crypt_crawler_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/crypt_crawler/home_kit.gd")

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

func _die() -> void:
	var guard := 0
	while g.started and guard < 4000:
		guard += 1
		if g.engine.state == "play":
			g.engine.lives = 1
			g.engine.state = "dead"
			g.after = 0.1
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
	change_scene_to_file("res://scenes/games/crypt_crawler/crypt_crawler.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("crypt_crawler") == 1, "free: one Continue")
	g._open_story()
	await _shot("1b_story", 1.0)
	g.home.play_now(g._new_game.bind(1))
	await _wait(5)
	await _shot("2_play", 1.5)
	g.engine.score = 300
	await _die()
	ok(not g.started and _stat("Best score") == 300 and _stat("Games played") == 1, "the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(2)
	ok(g.helped and g.started and g.engine.hp == 100 and g.engine.score == 300, "Continue: full health, same score")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.engine.score == 300, "resume keeps the score and the used Continue")
	g.engine.score = 900
	await _die()
	ok(_stat("Best score") == 300 and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a run")
	await _shot("4_over_helped", 1.8)
	g._new_game(1)
	g._save_game()
	g.engine.state = "dead"
	g._save_game()   # what leaving does
	ok(not g.started and not FileAccess.file_exists(g.SAVE_PATH), "leaving while falling ends the run")
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._new_story(0)
	await _shot("5b_chapter", 0.8)
	var go: Control = g.story_card.find_child("StoryGo", true, false)
	ok(g.get_global_rect().encloses(go.get_global_rect()), "the story card's Continue button is on screen")
	g._close_story()
	g.torch = 1
	ok(g._tint() == (g.TINT_VOODOO if g.skin == "voodoo" else g.TINT_CLASSIC), "free: the usual torch")
	Kit.access_test = 1
	g._on_torch(1)
	ok(Kit.helps_left("crypt_crawler") == 4, "subscriber: five a day (one is used)")
	await _shot("6_emerald", 1.0)
	g._on_torch(2)
	await _shot("7_ice", 0.6)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

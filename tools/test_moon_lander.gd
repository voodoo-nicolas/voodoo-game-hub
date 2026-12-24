extends SceneTree

## Moon Lander tier perks (2026-12-24): flights with the real engine, Continue once a game (records stay as they
## were), leaving during the last crash ends the game, lander paints for subscribers, both modes and looks.
##   python tools/solo_run.py "" res://tools/test_moon_lander.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/moon_lander/home_kit.gd")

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

## Falls without the engine until every lander is gone.
func _crash_all() -> void:
	var guard := 0
	while g.started and guard < 4000:
		guard += 1
		g.engine.vel.y = maxf(g.engine.vel.y, 90.0)   # never soft enough to land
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
	change_scene_to_file("res://scenes/games/moon_lander/moon_lander.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("moon_lander") == 1, "free: one Continue")
	g.home.play_now(g._new_game)
	await _wait(5)
	g._hold("thrust", true)
	await _shot("2_classic", 0.5)
	g._hold("thrust", false)
	g.engine.score = 300
	await _crash_all()
	ok(not g.started and _stat("Best score") == 300 and _stat("Games played") == 1, "Classic: the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(2)
	ok(g.helped and g.started and g.engine.landers == 3 and g.engine.score == 300, "Continue: three landers, same score")
	g.engine.score = 900
	await _crash_all()
	ok(_stat("Best score") == 300 and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a game")
	await _shot("4_over_helped", 1.8)
	g._new_reloaded()
	await _wait(5)
	g.engine.score = 450
	g._save_game()
	g._load_saved_game()
	ok(g.reloaded and g.engine.score == 450 and not g.helped, "resume: RELOADED, same score")
	g.engine.landers = 1
	var guard := 0
	while g.engine.state == "flying" and guard < 4000:
		guard += 1
		g._process(0.05)
	g._save_game()   # what leaving does
	ok(not g.started and _stat("RELOADED best score") == 450 and not FileAccess.file_exists(g.SAVE_PATH), "leaving during the last crash ends the game")
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._new_reloaded()
	g.paint = 1
	ok(g._paint() == g.PAINTS[0], "free: the usual lander")
	Kit.access_test = 1
	ok(g._paint() != g.PAINTS[0] and Kit.helps_left("moon_lander") == 4, "subscriber: ruby lander, five a day (one is used)")
	g._on_paint(1)
	g._hold("thrust", true)
	await _shot("6_ruby", 0.8)
	g._hold("thrust", false)
	g._on_paint(2)
	g._new_game()
	await _shot("7_violet_classic", 0.8)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

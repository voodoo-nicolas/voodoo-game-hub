extends SceneTree

## Sky Hop tier perks (2026-12-24): Continue once a climb in both modes (records stay), hopper colours for subscribers.
##   python tools/solo_run.py "" res://tools/test_sky_hop.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/sky_hop/home_kit.gd")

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

## A first start: the tower waits behind a card (warm_start.gd) until its shaders are made.
func _reloaded() -> void:
	g._start_reloaded()
	var until := Time.get_ticks_msec() + 120000
	while (g.warm.busy or not g.started) and Time.get_ticks_msec() < until:
		await process_frame

func _fall() -> void:
	var guard := 0
	while g.started and guard < 4000:
		guard += 1
		if g.mode == "reloaded":
			g.tower.hearts = 1
			g.tower.shield = false
			g.tower.rocket = 0.0
			g.tower.py = -50.0
		else:
			g.engine.py = g.engine.cam - 50.0
			g.engine.vy = -10.0
		g._process(0.02)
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
	change_scene_to_file("res://scenes/games/sky_hop/sky_hop.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("sky_hop") == 1, "free: one Continue")
	g._set_pick("classic")
	g.home.play_now(g._new_game)
	await _wait(5)
	await _shot("2_classic", 1.0)
	g.engine.best = 300.0
	await _fall()
	ok(not g.started and _stat("Best score") == 300 and _stat("Games played") == 1, "Classic: the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(2)
	ok(g.helped and g.started and not g.engine.over, "Continue: hopping again")
	for i in 30:
		g._process(0.03)
	ok(g.started, "the new ledge holds")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.engine.score() >= 300, "resume keeps the height and the used Continue")
	g.engine.best = 900.0
	await _fall()
	ok(_stat("Best score") == 300 and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a climb")
	await _shot("4_over_helped", 1.8)
	await _reloaded()
	await _wait(5)
	await _shot("5_reloaded", 1.5)
	await _fall()
	ok(not g.started and _stat("Games played") == 2, "Reloaded: out of hearts")
	g._on_over_second()
	await _shot("5b_no_help_left", 1.8)
	await _reloaded()
	g.hopper_set = 1
	ok(g._hopper_color() == g.HOPPER, "free: the usual hopper")
	Kit.access_test = 1
	ok(g._hopper_color() != g.HOPPER and Kit.helps_left("sky_hop") == 4, "subscriber: rose, five a day (one is used)")
	await _fall()
	g._on_over_main()
	while g.warm.busy:
		await process_frame
	ok(g.started and g.tower.hearts == 3 and g.helped, "Reloaded Continue: three hearts")
	g._on_hopper_set(1)
	await _shot("6_rose_reloaded", 1.0)
	g.review_win()
	await _shot("6b_win", 1.8)
	ok(_stat("Best level (Reloaded)") == 0, "a helped level opens the next one but sets no record")
	g._on_hopper_set(2)
	g._new_game()
	g.engine.cam = 1500.0
	g.engine.best = 1500.0
	g.engine.py = 1560.0
	g.engine.top_y = 1500.0
	await _shot("7_mint_high", 0.6)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

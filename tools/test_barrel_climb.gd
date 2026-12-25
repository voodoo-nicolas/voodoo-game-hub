extends SceneTree

## Barrel Climb tier perks (2026-12-24): Continue once a game (records stay), leaving during the last lost life ends the game, outfits.
##   python tools/solo_run.py "" res://tools/test_barrel_climb.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/barrel_climb/home_kit.gd")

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

func _lose_all() -> void:
	var guard := 0
	while g.started and guard < 4000:
		guard += 1
		if g.engine.state == "play":
			g.engine.bonus = 0
			var ev: Array = []
			g.engine._die(ev, "hit")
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
	change_scene_to_file("res://scenes/games/barrel_climb/barrel_climb.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("barrel_climb") == 1, "free: one Continue")
	g.home.play_now(g._new_game.bind(1))
	await _wait(5)
	await _shot("2_play", 4.0)
	g.engine.score = 300
	await _lose_all()
	ok(not g.started and _stat("Best score") == 300 and _stat("Games played") == 1, "the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(2)
	ok(g.helped and g.started and g.engine.lives == 1 and g.engine.score == 300, "Continue: one life, same score")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.engine.score == 300, "resume keeps the score and the used Continue")
	g.engine.score = 900
	await _lose_all()
	ok(_stat("Best score") == 300 and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a game")
	await _shot("4_over_helped", 1.8)
	g._new_game(2)
	g.engine.lives = 1
	var ev: Array = []
	g.engine._die(ev, "hit")
	g._save_game()   # what leaving does
	ok(not g.started and not FileAccess.file_exists(g.SAVE_PATH), "leaving during the last lost life ends the game")
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._new_game(1)
	g.outfit = 1
	ok(g._outfit() == g.OUTFITS[0], "free: the usual outfit")
	Kit.access_test = 1
	ok(g._outfit() == g.OUTFITS[1] and Kit.helps_left("barrel_climb") == 4, "subscriber: gold outfit, five a day (one is used)")
	g._on_outfit(1)
	await _shot("6_gold", 5.0)
	g._on_outfit(2)
	g.engine.hammer_t = 5.0
	await _shot("7_mint", 0.5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

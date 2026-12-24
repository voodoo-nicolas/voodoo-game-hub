extends SceneTree

## Air Hockey tier perks (2026-12-24): no help in a match, your own mallet colour for subscribers, no more focus-out play.
##   python tools/solo_run.py "" res://tools/test_air_hockey_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/air_hockey/home_kit.gd")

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

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/air_hockey/air_hockey.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.home.play_now(g._new_game.bind(1))
	await _wait(5)
	await _shot("2_play", 2.0)
	ok(g.home.cfg.get("helps", []).is_empty(), "no help in a match")
	g.engine.score = [3, 2]
	g._save_game()
	g._load_saved_game()
	ok(g.engine.score == [3, 2], "resume keeps the score")
	g.mallet_set = 1
	ok(g._p_color(0) == g.P_COLORS[0], "free: the red mallet")
	Kit.access_test = 1
	ok(g._p_color(0) == g.MALLETS[1][1], "subscriber: gold mallet")
	g._on_mallet_set(1)
	await _shot("3_gold", 1.5)
	g._on_mallet_set(2)
	g.engine.score = [7, 2]
	g.score_bar.set_score(g.engine.score, true, false)
	g.engine.winner = 1
	g._process(0.02)
	ok(not g.started and _stat("Wins") == 1, "a win counts")
	await _shot("4_over", 2.0)
	g._new_game(-1)
	ok(g._p_color(0) == g.P_COLORS[0], "two players: red and blue")
	await _shot("5_two", 1.0)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

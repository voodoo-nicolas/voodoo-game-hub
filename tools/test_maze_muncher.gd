extends SceneTree

## Maze Muncher tier perks (2026-12-24): a real run through the maze with the game's own steering, Continue once a game
## (records stay as they were), Resume, muncher colours for subscribers, both looks, portrait and sideways.
##   python tools/solo_run.py "" res://tools/test_maze_muncher.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/maze_muncher/home_kit.gd")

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

## Steers towards the nearest dot for `secs` of game time.
func _munch(secs: float) -> void:
	g.ready_t = 0.0
	for i in int(secs * 60.0):
		if i % 8 == 0:
			var p: Vector2i = g.engine.player.t
			var best := Vector2i.ZERO
			var bd := INF
			for d in g.engine.DIRS:
				if not g.engine._open(p + d, false, false):
					continue
				for t in g.engine.dots:
					var k := Vector2(t - p - d).length()
					if k < bd:
						bd = k
						best = d
			g._steer(best)
		g.engine.step(1.0 / 60.0)
		if g.engine.over:
			return
	g._update_hud()

func _lose() -> void:
	var guard := 0
	g.ready_t = 0.0
	while not g.engine.over and guard < 60 * 60 * 5:
		guard += 1
		if g.engine.dying <= 0.0:
			g.engine.lives = 1
		g.engine.step(1.0 / 60.0)
	g._game_over()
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
	change_scene_to_file("res://scenes/games/maze_muncher/maze_muncher.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("maze_muncher") == 1, "free: one Continue")
	g.home.play_now(g._new_game)
	await _wait(5)
	_munch(3.0)
	ok(g.engine.score > 0, "dots are eaten")
	await _shot("2_play", 0.3)
	g._save_game()
	var was: int = g.engine.score
	var n: int = g.engine.dots.size()
	g._load_saved_game()
	ok(g.engine.score == was and g.engine.dots.size() == n, "resume: same score, same dots")
	await _lose()
	was = g.engine.score
	ok(not g.started and _stat("Best score") == was and _stat("Games played") == 1, "game over: the record counts")
	await _shot("3_over", 1.8)
	n = g.engine.dots.size()
	g._on_over_main()
	await _wait(2)
	ok(g.helped and g.started and not g.engine.over and g.engine.lives == 3 and g.engine.dots.size() == n, "Continue: three lives, same maze")
	_munch(4.0)
	g.engine.score = was + 500
	await _lose()
	ok(_stat("Best score") == was and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a game")
	await _shot("4_over_helped", 1.8)
	g._new_game()
	await _lose()
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._new_game()
	g.muncher_set = 1
	ok(g._player_color() == g.PLAYER, "free: the usual muncher")
	Kit.access_test = 1
	ok(g._player_color() != g.PLAYER and Kit.helps_left("maze_muncher") == 4, "subscriber: rose muncher, five a day (one is used)")
	g._on_muncher(1)
	_munch(2.0)
	g.engine.fright = 5.0
	await _shot("6_rose", 0.1)
	g._on_muncher(2)
	await _shot("7_lime", 0.1)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

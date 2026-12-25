extends SceneTree

## Gem Match tier perks (2026-12-24): a round played with real swaps, Continue once a round (records stay as they
## were), Resume, gem colours for subscribers.
##   python tools/solo_run.py "" res://tools/test_gem_match.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/gem_match/home_kit.gd")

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

## Makes `n` swaps the way a finger does, through the board's own input.
func _play(n: int) -> void:
	for k in n:
		var guard := 0
		while g.state != g.State.IDLE and guard < 600:
			guard += 1
			await process_frame
		g._hint_now()
		var pair: Array = g.hint_pair.duplicate()
		if pair.size() != 2:
			continue
		var at: Vector2 = g._origin() + (g._cell_pos(pair[0]) + Vector2(0.5, 0.5)) * g._cell()
		var to: Vector2 = g._origin() + (g._cell_pos(pair[1]) + Vector2(0.5, 0.5)) * g._cell()
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = at
		g._on_board_input(e)
		var m := InputEventMouseMotion.new()
		m.position = to
		g._on_board_input(m)
		await process_frame

func _run_out() -> void:
	g.hold = 0.0
	g.engine.time_left = 0.01
	var guard := 0
	while g.state != g.State.OVER and guard < 900:
		guard += 1
		await process_frame

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/gem_match/gem_match.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("gem_match") == 1, "free: one Continue")
	g.home.play_now(g._start)
	await _play(5)
	ok(g.engine.score > 0, "swaps score")
	await _shot("2_play", 0.3)
	# leave and come back
	var guard := 0
	while g.state != g.State.IDLE and guard < 600:
		guard += 1
		await process_frame
	g._save_game()
	var was: int = g.engine.score
	var grid: Array = g.engine.grid.duplicate()
	var left: float = g.engine.time_left
	g._start()
	g.SaveUtil.write(g.SAVE_PATH, {"grid": grid, "score": was, "time": left, "best_chain": 1, "helped": false})
	g._load_saved_game()
	ok(g.engine.score == was and g.engine.grid == grid and absf(g.engine.time_left - left) < 0.1, "resume: same board, score and clock")
	await create_timer(0.5).timeout
	ok(absf(g.engine.time_left - left) < 0.1, "the clock waits a moment after Resume")
	await _run_out()
	var first: int = g.engine.score
	ok(g.state == g.State.OVER and _stat("Best score") == first and _stat("Games played") == 1, "time out: the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(3)
	ok(g.helped and g.state == g.State.IDLE and g.engine.time_left > 19.0, "Continue: twenty seconds more")
	await _play(4)
	ok(g.engine.score > first, "play goes on")
	await _run_out()
	ok(_stat("Best score") == first and _stat("Games played") == 1 and g.best == first, "a Continue changes no record")
	ok(not g._may_continue(), "only once a round")
	await _shot("4_over_helped", 1.8)
	g._start()
	await _run_out()
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._start()
	g.hold = 999.0
	g.gem_set = 1
	ok(g._gems() == g.JEWELS, "free: the usual gems")
	Kit.access_test = 1
	ok(g._gems() != g.JEWELS and Kit.helps_left("gem_match") == 4, "subscriber: pastel gems, five a day (one is used), not %d" % Kit.helps_left("gem_match"))
	await _shot("6_pastel")
	g._on_gem_set(2)
	await _shot("7_neon")
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

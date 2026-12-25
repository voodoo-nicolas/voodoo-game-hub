extends SceneTree

## Bubble Pop tier perks (2026-12-24): real shots through the board's own input, Continue once a game (records stay as
## they were), Resume, bubble colours for subscribers, both looks.
##   python tools/solo_run.py "" res://tools/test_bubble_pop.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/bubble_pop/home_kit.gd")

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

## Fires `n` shots straight at a bubble of the loaded colour (or just up when there is none).
func _fire(n: int) -> void:
	for k in n:
		var to := Vector2(g.BubbleEngine.COLS, 2.0)
		for r in g.BubbleEngine.ROWS:
			for c in g.engine.row_len(r):
				if g.engine.grid[r][c] == g.cur:
					to = g.engine.center(r, c)
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = g._origin() + to * g._radius()
			g._on_board_input(e)
		var guard := 0
		while g.flying and guard < 600:
			guard += 1
			await process_frame

## Lets the ceiling come down until the pile reaches the line.
func _lose() -> void:
	for i in 20:
		if g.over:
			return
		g.engine.push_row(g.rng)
		if g.engine.lost():
			g._game_over()

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/bubble_pop/bubble_pop.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("bubble_pop") == 1, "free: one Continue")
	g.home.play_now(g._new_game.bind(1))
	await _wait(10)
	await _fire(12)
	ok(g.engine.score > 0, "shots pop bubbles")
	await _shot("2_play", 0.3)
	g._save_game()
	var grid: Array = g.engine.grid.duplicate(true)
	var was: int = g.engine.score
	g.home.go_home()
	await _wait(30)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	ok(FileAccess.file_exists(g.SAVE_PATH), "the save is still there after Home")
	await _shot("2b_landing_resume")
	g.home.play_now(g._load_saved_game)
	ok(g.engine.score == was and g.engine.grid == grid, "resume: same bubbles, same score")
	_lose()
	ok(g.over and _stat("Best score") == was and _stat("Games played") == 1, "the line: the record counts")
	await _shot("3_over", 1.8)
	var before: int = g.engine.count()
	g._on_over_main()
	await _wait(2)
	ok(g.helped and not g.over and not g.engine.lost() and g.engine.count() < before, "Continue: the lower half falls")
	await _shot("3b_continued", 0.2)
	await _fire(12)
	ok(g.engine.score > was, "play goes on")
	_lose()
	ok(_stat("Best score") == was and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a game")
	await _shot("4_over_helped", 1.8)
	g._restart()
	_lose()
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._new_game(2)
	g.bubble_set = 1
	ok(g._pal() == g.PALETTE, "free: the usual colours")
	Kit.access_test = 1
	ok(g._pal() != g.PALETTE and Kit.helps_left("bubble_pop") == 4, "subscriber: pastel, five a day (one is used)")
	g._on_bubble_set(1)
	await _shot("6_pastel")
	g._on_bubble_set(2)
	await _shot("7_planets")
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

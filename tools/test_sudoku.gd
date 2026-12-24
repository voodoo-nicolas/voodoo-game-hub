extends SceneTree

## Sudoku: the generator (one solution each, the daily puzzle the same every time, Master harder than the
## hint techniques) and the tier rules (hint 1 / 5, no records with a hint, archive + Master for subscribers).
##   python tools/solo_run.py "" res://tools/test_sudoku.gd <out_dir> [look es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Gen = preload("res://scripts/games/sudoku/sudoku_generator.gd")
const Daily = preload("res://scripts/games/sudoku/sudoku_daily.gd")
const Kit = preload("res://scripts/games/sudoku/home_kit.gd")

var out := ""
var fails := 0
var game: Control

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

func _shot(n: String) -> void:
	await create_timer(0.7).timeout   # past the screen fades
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _clues(p: Array) -> int:
	var n := 0
	for row in p:
		for v in row:
			n += 1 if v != 0 else 0
	return n

func _generator() -> void:
	for d in ["easy", "medium", "hard", "expert"]:
		var g: Dictionary = Gen.generate_puzzle(d)
		ok(Gen._count_solutions(g.puzzle) == 1, d + ": exactly one solution")
	var stuck := 0
	var slow := 0
	for i in 4:
		var t := Time.get_ticks_msec()
		var m: Dictionary = Gen.generate_puzzle("master", 100 + i)
		slow = maxi(slow, Time.get_ticks_msec() - t)
		ok(Gen._count_solutions(m.puzzle) == 1, "master: exactly one solution")
		stuck += 0 if Gen.solved_by_hints(m.puzzle) else 1
	ok(stuck == 4, "master: harder than the hints can finish (%d of 4)" % stuck)
	print("SOLO master slowest ms ", slow)
	var seen := {}
	for back in 7:
		var day := Daily.date(back)
		var a: Dictionary = Gen.generate_puzzle(Daily.level(day), Daily.seed_of(day))
		var b: Dictionary = Gen.generate_puzzle(Daily.level(day), Daily.seed_of(day))
		ok(a.puzzle == b.puzzle and Gen._count_solutions(a.puzzle) == 1, "daily %s: the same puzzle twice, one solution" % day)
		seen[str(a.puzzle)] = true
	ok(seen.size() == 7, "seven days, seven puzzles")
	ok(Daily.level("2026-12-27") == "expert" and Daily.level("2026-12-28") == "easy", "Sunday expert, Monday easy")

func _playing(secs: float = 60.0) -> void:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while not game.game_active and Time.get_ticks_msec() < end:
		await process_frame
	ok(game.game_active, "the puzzle starts")

func _solve(leave: int = 0) -> void:
	var left := []
	for r in 9:
		for c in 9:
			if game.cells[r][c].value != game.solution[r][c]:
				left.append([r, c])
	for i in left.size() - leave:
		game._place_number(left[i][0], left[i][1], game.solution[left[i][0]][left[i][1]])

func _open() -> void:
	change_scene_to_file("res://scenes/games/sudoku/sudoku.tscn")
	await _wait(25)
	game = current_scene
	paused = true

## The screens only (extra word "look"), with any of: es, big (text 1.4), skull.
func _look(args: Array) -> void:
	if "es" in args:
		TranslationServer.set_locale("es")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	await _open()
	if "skull" in args:
		game._set_skin("voodoo")
	await _shot("1_landing")
	game.home.go_screen("level")
	await _shot("2_levels")
	game.home.go_screen("daily")
	await _shot("3_daily")
	game.home.start_mode(game.home.cfg.modes[1])
	await _playing()
	game.selected = Vector2i(4, 4)
	game._refresh_highlights()
	await _shot("4_play")
	game._on_hint_pressed()
	game._on_hint_pressed()
	await _shot("5_hint_why")
	game._clear_hint()
	game.home.pause()
	await _shot("6_pause")
	game.home.resume_play()
	_solve()
	await create_timer(5.0).timeout
	await _shot("7_result")
	game.win_dialog.visible = false
	game._show_stats()
	await _shot("8_stats")
	print("SOLO OK")
	quit(0)

func _run() -> void:
	await _wait(3)
	var args := Array(OS.get_cmdline_user_args())
	if "look" in args:
		await _look(args)
		return
	_generator()
	await create_timer(2.5).timeout   # a slow start opens the hub by itself first
	Kit.access_test = 0
	await create_timer(3.0).timeout   # the live list arrives, then: a shop to offer from
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	await _open()
	var menu = game.home.find_child("Carousel", true, false)
	ok(menu != null and menu.pic != null, "the owner's picture is on the Landing")
	await _shot("1_landing")
	game.home.go_screen("level")
	await _shot("2_levels")
	game.home.go_screen("daily")
	await _shot("3_daily")
	var card_from := current_scene.get_child_count()
	menu._play_day(3)
	await _wait(5)
	ok(menu.kit.can_offer() and current_scene.get_child_count() > card_from and not game.game_active, "a past day opens the hub's card for a free player")
	await _shot("3b_offer")
	for c in current_scene.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("paywall.gd"):
			c._later.pressed.emit()
	await _wait(5)
	# free player: a normal puzzle, one hint, then the wait
	game.home.start_mode(game.home.cfg.modes[1])
	await _playing()
	ok(Kit.helps_left("sudoku") == 1, "a free player has one hint")
	await _shot("4_play")
	game._on_hint_pressed()
	await _shot("5_hint")
	ok(game.helped and Kit.helps_left("sudoku") == 0, "the hint is spent")
	game._on_hint_pressed()   # the why: free
	game._clear_hint()
	game._on_hint_pressed()
	ok(game.current_hint.is_empty() and game.game_active, "no hint left: a message, play goes on")
	await _shot("6_no_hints")
	game.home.pause()
	await _shot("7_pause")
	var d = game.SaveUtil.read(game.SAVE_PATH)
	ok(d is Dictionary and bool(d.helped) and str(d.daily) == "", "the pause saved it, hint and all")
	game.home.resume_play()
	paused = false
	_solve()
	ok(game.win_dialog.visible, "solved: the result card")
	await _shot("8_result")
	ok(int(game._stat("Best score", 0)) == 0 and game._stat("_best_time_medium", null) == null, "a puzzle with a hint sets no records")
	# without a hint it does
	game.win_dialog.visible = false
	game._start_new_game("medium")
	await _wait(2)
	game.game_active = false
	await _playing()
	_solve()
	var best := int(game._stat("Best score", 0))
	ok(best > 0, "a clean solve sets the best score")
	# Master: refused to a free player, open to a subscriber, off the shared board
	game.win_dialog.visible = false
	game.game_active = false
	game._start_new_game("master")
	await _playing()
	ok(game.difficulty == "expert", "a free player never gets Master")
	Kit.access_test = 1
	ok(Kit.helps_left("sudoku") == 4, "a subscriber has 5 hints a day, one used today")
	game.game_active = false
	game._start_new_game("master")
	await _playing()
	ok(game.difficulty == "master", "a subscriber plays Master")
	await _shot("9_master")
	game.score = 99999
	_solve()
	ok(int(game._stat("Best score", 0)) == best, "a Master score stays off the shared board")
	ok(int(game._stat("_best_score_master", 0)) > 0, "Master keeps its own best")
	game.win_dialog.visible = false
	game._show_stats()
	await _shot("10_stats")
	game.stats_overlay.visible = false
	# the daily: saved apart, the same puzzle after Restart, its own time
	game.game_active = false
	var day := Daily.date()
	game._start_daily(day)
	await _playing()
	var first: String = str(game.puzzle)
	_solve(3)
	game._save_game()
	ok(Daily.saved_day() == day, "the daily has its own save")
	game.game_active = false
	game._start_daily(day)
	ok(str(game.puzzle) == first and game.game_active, "it goes on where it was")
	game._restart()
	await _playing()
	ok(str(game.puzzle) == first and game.daily_day == day, "Restart: the same daily")
	_solve()
	ok(Daily.solved(day) > 0 and Daily.saved_day() == "", "solved: marked, save gone")
	ok(int(game._stat("Best score", 0)) == best and int(game._stat("Daily puzzles solved", 0)) == 1, "the daily sets no shared record")
	await _shot("11_daily_result")
	await _open()
	game.home.go_screen("daily")
	await _shot("12_daily_done")
	game.home.find_child("Carousel", true, false)._play_day(1)
	await _playing()
	ok(game.daily_day == Daily.date(1), "a subscriber plays yesterday's")
	print("SOLO OK" if fails == 0 else "SOLO FAIL: %d" % fails)
	quit(1 if fails else 0)

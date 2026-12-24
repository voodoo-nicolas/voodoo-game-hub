extends SceneTree

## Snake: the Continue help (engine rules + the real scene), the record rule, the save. Use a throwaway APPDATA.
## godot --headless --path . --script res://tools/test_snake_continue.gd

const Kit = preload("res://scripts/games/snake/home_kit.gd")
const Rules = preload("res://scripts/games/snake/snake_engine.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

## Solo rounds of many lengths to a crash: every Continue leaves a legal snake that can still move.
func rules() -> void:
	var tried := 0
	var longest := 0
	for seed_ in 40:
		seed(seed_)
		var e = Rules.new()
		e.reset(9, 10)
		for i in 700:
			e.set_direction(0, e.ai_direction(0) if randf() < 0.97 else randi() % 4)
			if e.step():
				break
		if not e.game_over or e.snakes[0].alive:
			continue
		tried += 1
		var n: int = e.snake.size()
		longest = maxi(longest, n)
		var sc: int = e.score
		ok(e.revive() and e.score == sc and e.snake.size() >= 3 and e.snake.size() <= maxi(3, n / 2), "revive %d" % seed_)
		var open: Array = Rules.DELTA.keys().filter(func(d): return d != Rules.OPPOSITE[e.snakes[0].dir] and not e.start_blocked(0, d))
		ok(not open.is_empty(), "a way out %d" % seed_)
		if not open.is_empty():
			e.set_direction(0, open[0])
			ok(not e.step(), "first step is safe %d" % seed_)
	print("rules: %d crashes, longest snake %d" % [tried, longest])
	ok(tried >= 20 and longest >= 15, "enough rounds tried")
	var v = Rules.new()
	v.reset(22, 30, 2)
	v.game_over = true
	v.snakes[0].alive = false
	ok(not v.revive(), "no Continue in versus")

## Sets a waiting snake off, then runs it straight into a wall.
func crash(g) -> void:
	for i in 200:
		if not g.running:
			return
		for d in Rules.DELTA:
			if g.running and g.waiting_start:
				g._steer(0, d)
		if g.running:
			g._on_step()

func _run() -> void:
	await process_frame
	rules()
	Kit.access_test = 0
	var g = load("res://scenes/games/snake/snake.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var id: String = g.home._game_id()
	ok(Kit.daily_helps and Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), "one help, not in the pause menu")
	g._start_game(g.Mode.SOLO)
	g.engine.snakes[0].score = 12
	crash(g)
	var s0: int = g.engine.score
	ok(not g.running and g.game_over_dialog.visible and g.best_score == s0 and int(g.info.stats.get("Best score", -1)) == s0, "round ends, record set")
	ok(g.over_main.text.begins_with(g.tr("CONTINUE")) and g.over_second.visible, "Continue leads")
	g._on_over_main()
	ok(g.running and g.waiting_start and g.helped and g.step_timer.is_stopped() and Kit.helps_left(id) == 0, "waiting for a swipe, help spent")
	g._steer(0, g.engine.snakes[0].dir)
	ok(g.waiting_start and g.step_timer.is_stopped(), "swiping into the wall keeps waiting")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.running and g.waiting_start, "a saved round remembers its Continue")
	g.engine.snakes[0].score = 99
	crash(g)
	ok(not g.running and g.best_score == s0 and int(g.info.stats.get("Best score", -1)) == s0, "record stays as it was")
	ok(int(g.info.stats.get("Games played", -1)) == 1 and not g.over_second.visible, "one round counted, no second Continue")
	g._on_over_main()
	ok(g.running and not g.helped and g.engine.score < 5, "Play Again is a clean round")
	crash(g)
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, "out of helps: Play Again leads")
	g._on_over_second()
	ok(not g.running and g.help_out.visible and g.help_out.text == Kit.help_out_text(id), "the wait is shown")
	Kit.access_test = 1
	g._start_game(g.Mode.VS_CPU)
	g._review_crash()
	ok(not g.over_second.visible and g.over_main.text == g.tr("Play Again"), "no help against the computer, subscriber or not")
	ok(Kit.helps_left(id) == 4, "subscriber: 5 a day, one used")
	print("continue: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

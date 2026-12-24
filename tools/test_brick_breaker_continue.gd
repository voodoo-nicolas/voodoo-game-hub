extends SceneTree

## Brick Breaker: Continue (rules + the real scene, both modes), the record rule, save / Resume, broken saves.
## Use a throwaway APPDATA. godot --headless --path . --script res://tools/test_brick_breaker_continue.gd

const Kit = preload("res://scripts/games/brick_breaker/home_kit.gd")
const Rules = preload("res://scripts/games/brick_breaker/brick_breaker_engine.gd")
const SAVE := "user://brick_breaker_save.json"
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

## A save and back through JSON gives the same game, then both play on alike.
func rules() -> void:
	for seed_ in 12:
		seed(seed_)
		var e = Rules.new()
		e.reloaded = seed_ % 2 == 1
		e.field.x = 600.0 if seed_ % 3 else 1500.0
		e.reset()
		e.rng.seed = seed_
		e.level = 1 + seed_
		e._build_level()
		if e.reloaded:
			for k in ["wide", "slow", "shield"]:
				e.apply_power(k)
		e.launch()
		for i in 400:
			e.set_paddle(e.ball.x + 30.0 * sin(i))
			if e.step(1.0 / 60.0) != "":
				break
		var f = Rules.new()
		ok(f.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))), "save %d loads" % seed_)
		ok(f.bricks.size() == e.bricks.size() and f.score == e.score and f.level == e.level and f.lives == e.lives and f.shield == e.shield and f.timers.size() == e.timers.size() and f.balls.size() == e.balls.size() and f.stuck == e.stuck and f.powerups.size() == e.powerups.size() and is_equal_approx(f.paddle_x, e.paddle_x), "save %d is the same game" % seed_)
		var same := true
		for i in e.bricks.size():
			var a: Dictionary = e.bricks[i]
			var b: Dictionary = f.bricks[i]
			same = same and (a.rect as Rect2).is_equal_approx(b.rect) and a.poly.size() == b.poly.size() and a.hp == b.hp and a.max_hp == b.max_hp and a.steel == b.steel and a.tnt == b.tnt and a.cut == b.cut and a.row == b.row
		ok(same, "save %d: every brick" % seed_)
		if not e.reloaded:   # Classic has no chance in play: the same path
			for i in 60:
				e.step(1.0 / 60.0)
				f.step(1.0 / 60.0)
			ok(e.ball.distance_to(f.ball) < 1.0 and e.score == f.score, "save %d plays on alike" % seed_)
		# Continue
		var n: int = e.bricks.size()
		var sc: int = e.score
		e.lives = 0
		e.balls.clear()
		e.revive()
		ok(e.lives == 3 and e.stuck and e.balls.size() == 1 and e.bricks.size() == n and e.score == sc and e.timers.is_empty(), "revive %d" % seed_)
		e.launch()
		ok(e.step(1.0 / 60.0) == "" and e.vel.y < 0.0, "revive %d plays" % seed_)

func lose(g) -> void:
	g.engine.lives = 1
	g.engine.stuck = false
	g.engine.shield = 0
	g.engine.balls = [{"p": Vector2(300, 1005), "v": Vector2(0, 600)}]
	for i in 4:
		g._process(1.0 / 60.0)

func scene(r: bool, key: String, stat: String) -> void:
	var mode := "reloaded" if r else "classic"
	Kit.access_test = 0
	DirAccess.remove_absolute("user://helps.json")
	var g = load("res://scenes/games/brick_breaker/brick_breaker.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.set_process(false)
	var id: String = g.home._game_id()
	var played := int(g.info.stats.get("Games played", 0))
	ok(Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), mode + ": one help, not in the pause menu")
	g._start_mode(r)
	g.engine.score = 99999999
	g.engine.lives = 9
	g._update_info()
	await process_frame
	ok(g.info_label.get_combined_minimum_size().x <= g.size.x, mode + ": the score line fits the screen")
	g._start_mode(r)
	ok(g.last_reloaded == r and not FileAccess.file_exists(SAVE), mode + ": clean start, mode remembered")
	g.engine.score = 500
	lose(g)
	ok(not g.running and g.over_dialog.visible and g.get(key) == 500 and int(g.info.stats.get(stat, -1)) == 500, mode + ": ends, record set")
	ok(not FileAccess.file_exists(SAVE), mode + ": no Resume after the end")
	ok(g.over_main.text.begins_with("CONTINUE") and g.over_second.visible, mode + ": Continue leads")
	g._on_over_main()
	ok(g.running and g.helped and not g.over_dialog.visible and g.engine.lives == 3 and Kit.helps_left(id) == 0, mode + ": plays on, help spent")
	g.engine.launch()
	g.engine.score = 700
	g._save_game()
	g.helped = false
	g._load_saved_game()
	ok(g.helped and g.running and g.engine.score == 700 and g.reloaded == r and g.hold > 0.5, mode + ": Resume, Continue remembered")
	var p: Vector2 = g.engine.ball
	g._process(0.1)
	ok(g.engine.ball == p, mode + ": the ball waits")
	g.engine.score = 9000
	g.hold = 0.0
	lose(g)
	ok(not g.running and g.get(key) == 500 and int(g.info.stats.get(stat, -1)) == 500, mode + ": record stays as it was")
	ok(int(g.info.stats.get("Games played", -1)) == played + 1 and not g.over_second.visible, mode + ": one game counted, no second Continue")
	g._on_over_main()
	ok(g.running and not g.helped and g.engine.score == 0 and g.reloaded == r, mode + ": Play Again is a clean game, same mode")
	lose(g)
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, mode + ": out of helps, Play Again leads")
	var wait := [Kit.help_out_text(id)]   # before and after: the minute may turn in between
	g._on_over_second()
	wait.append(Kit.help_out_text(id))
	ok(not g.running and g.help_out.visible and wait.has(g.help_out.text), mode + ": the wait is shown")
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, mode + ": subscriber 5 a day, one used")
	for d in ["{", "{}", "[]", '{"bricks":[[1]],"balls":[[1,2,3,4]],"lives":2}', '{"bricks":[[1,1,1,1,1,-1,0]],"balls":[[1,2,3,4]],"lives":2}', '{"bricks":[[1,1,1,1,0,-1,0]],"balls":[],"lives":2}']:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(d)
		f.close()
		g._load_saved_game()
		ok(g.running and g.engine.score == 0 and g.engine.bricks.size() > 20 and g.engine.lives == 3, mode + ": broken save " + d)
	g.queue_free()
	await process_frame

func _run() -> void:
	await process_frame
	rules()
	await scene(false, "best", "Best score")
	await scene(true, "best_reloaded", "Reloaded best")
	print("continue: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

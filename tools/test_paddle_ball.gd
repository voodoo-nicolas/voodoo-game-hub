extends SceneTree

## Paddle Ball: a match saved and resumed, broken saves, the result counted once, the last level remembered,
## no help, music asked for, effects that never touch the match. Use a throwaway APPDATA.
## godot --headless --path . --script res://tools/test_paddle_ball.gd

const Rules = preload("res://scripts/games/paddle_ball/paddle_ball_engine.gd")
const SAVE := "user://paddle_ball_save.json"
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

func open() -> Node:
	var g = load("res://scenes/games/paddle_ball/paddle_ball.tscn").instantiate()
	root.add_child(g)
	for i in 4:
		await process_frame
	g.set_process(false)   # the test moves the clock itself
	return g

func write(d) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d) if not d is String else d)
	f.close()

func _run() -> void:
	await process_frame
	var g = await open()
	ok(g.difficulty == 1, "first time: Medium")
	ok(g.home._pause_helps().is_empty(), "no help in the pause menu")
	g._start_level(2)
	ok(g.running and g.engine.cpu_speed == 600.0, "Hard starts")
	# the same match with and without the scene's effects: the simulation is untouched
	seed(3)
	g.engine.reset(2)
	seed(3)
	var e = Rules.new()
	e.reset(2)
	var same := true
	for i in 600:
		var x := 300.0 + 200.0 * sin(i * 0.05)
		g.engine.set_player_x(x)
		e.set_player_x(x)
		seed(i)
		g._process(1.0 / 60.0)
		seed(i)
		e.step(1.0 / 60.0)
		if e.scores != g.engine.scores:
			break   # a serve draws a random angle: the streams part here
		same = same and e.ball.is_equal_approx(g.engine.ball)
	ok(same, "effects do not change the match")
	ok(g.trail.size() <= 9 and g.sparks.size() < 200, "effects stay small")
	# save, leave, come back
	g.engine.scores = [4, 3]
	g.engine.ball = Vector2(200, 400)
	g.engine.vel = Vector2(100, 700)
	g._save_game()
	ok(FileAccess.file_exists(SAVE) and g._resume_text() == "4 – 3", "a match in play is saved")
	g.queue_free()
	await process_frame
	g = await open()
	ok(g.difficulty == 2, "the last level is remembered")
	g._load_saved_game()
	ok(g.running and g.engine.scores == [4, 3] and g.engine.ball.is_equal_approx(Vector2(200, 400)) and g.engine.vel.is_equal_approx(Vector2(100, 700)) and g.engine.cpu_speed == 600.0, "resume: same score, ball and level")
	ok(g.engine.serve_wait > 0.5 and FileAccess.file_exists(SAVE), "resume: a moment to get ready, save kept")
	# the end
	var wins := int(g.info.stats.get("Wins", 0))
	g.engine.scores = [6, 3]
	g.engine.ball = Vector2(300, -11)
	g.engine.vel = Vector2(0, -900)
	g.engine.serve_wait = 0.0
	g.engine.cpu_x = 60.0
	for i in 5:
		g._process(1.0 / 60.0)
	ok(not g.running and g.end_dialog.visible and int(g.info.stats.get("Wins", 0)) == wins + 1, "7 points wins, counted once")
	ok(not FileAccess.file_exists(SAVE), "a finished match leaves no Resume")
	g._save_game()
	ok(not FileAccess.file_exists(SAVE), "and none is written afterwards")
	# broken saves start a clean match
	for d in ["not json", {}, {"scores": [1]}, {"scores": [1, 2], "ball": [1, 2], "vel": [0, 0]}]:
		write(d)
		g._load_saved_game()
		ok(g.running and g.engine.scores == [0, 0], "broken save %s" % str(d))
	print("paddle_ball: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

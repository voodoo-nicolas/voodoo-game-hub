extends SceneTree

## Road Hopper: save / Resume, Continue (three lives, same level), the record rule, events for the sounds, arrows'
## place, broken saves. Use a throwaway APPDATA. godot --headless --path . --script res://tools/test_frog_crossing.gd

const Kit = preload("res://scripts/games/frog_crossing/home_kit.gd")
const Rules = preload("res://scripts/games/frog_crossing/frog_crossing_engine.gd")
const SAVE := "user://frog_crossing_save.json"
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

func rules() -> void:
	for n in 12:
		seed(n)
		var w := "game %d: " % n
		var e = Rules.new()
		e.reset()
		e.level = 1 + n
		e._build_lanes()
		for i in 60 * (3 + n):
			e.step(1.0 / 60.0)
		e.lives = 2
		e.score = 90 * n
		e.homes = [n % 2 == 0, true, false, n % 3 == 0, false]
		if n % 2:   # half of them saved on a log
			e.frog = Vector2(clampf(Rules.object_x(e.lanes[3].objects[0]) + 0.5, 0.0, 10.0), 3)
			e.lanes[3].objects[0].x = e.frog.x + 1.5
		var f = Rules.new()
		ok(f.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))), w + "save loads")
		ok(f.level == e.level and f.score == e.score and f.lives == 2 and f.homes == e.homes and f.best_row == e.best_row and f.frog.distance_to(e.frog) < 0.001 and absf(f.time_left - e.time_left) < 0.001, w + "same game")
		for i in 60:
			e.step(1.0 / 60.0)
			f.step(1.0 / 60.0)
		var same := true
		for r in Rules.ROWS:
			for k in e.lanes[r].objects.size():
				var d: float = absf(Rules.object_x(e.lanes[r].objects[k]) - Rules.object_x(f.lanes[r].objects[k]))
				same = same and (d < 0.01 or d > 14.99) and e.lanes[r].speed == f.lanes[r].speed and e.lanes[r].objects[k].len == f.lanes[r].objects[k].len
		ok(same and e.lives == f.lives and f.frog.distance_to(e.frog) < 0.01, w + "plays on alike")
		e.lives = 1
		e.over = false
		e._die("road")
		ok(e.over, w + "last life ends it")
		var h: Array = e.homes.duplicate()
		var sc: int = e.score
		e.revive()
		ok(not e.over and e.lives == 3 and e.homes == h and e.score == sc and e.level == 1 + n and e.frog == Vector2(5, 12) and e.time_left == Rules.LIFE_TIME, w + "revive: same level")
	# events: a home, the hedge, a level
	var e = Rules.new()
	e.reset()
	e.frog = Vector2(1, 1)
	e.hop(Vector2i(0, -1))
	ok(e.homes[0] and e.events.map(func(x): return x[0]) == ["home"], "home event")
	e.events.clear()
	e.frog = Vector2(2, 1)
	e.hop(Vector2i(0, -1))
	ok(e.lives == 2 and e.events.map(func(x): return x[0]) == ["hedge"], "hedge event")
	e.events.clear()
	e.homes = [true, true, true, true, false]
	e.frog = Vector2(9, 1)
	e.hop(Vector2i(0, -1))
	ok(e.level == 2 and e.events.map(func(x): return x[0]) == ["home", "level"], "level event")

func lose(g) -> void:
	g.hold = 0.0
	g.engine.lives = 1
	g.engine.time_left = 0.001
	g._process(1.0 / 60.0)

func scene() -> void:
	root.size = Vector2i(720, 1280)
	Kit.access_test = 0
	DirAccess.remove_absolute("user://helps.json")
	var g = load("res://scenes/games/frog_crossing/frog_crossing.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.set_process(false)
	var id: String = g.home._game_id()
	var played := int(g.info.stats.get("Games played", 0))
	ok(Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), "one help, not in the pause menu")
	ok(g.pad_box.get_parent() == g.pad_home, "arrows under the board")
	root.size = Vector2i(1540, 720)
	for i in 3:
		await process_frame
	ok(g.pad_box.get_parent() == g.mid, "wide: arrows beside it")
	root.size = Vector2i(720, 1280)
	for i in 3:
		await process_frame
	ok(g.pad_box.get_parent() == g.pad_home and g.pad_box.get_index() == g.pad_home.get_child_count() - 1, "and back under it")
	g._save_game()
	ok(not FileAccess.file_exists(SAVE), "nothing saved before play")
	g._start()
	g.engine.score = 99999999
	g.engine.lives = 9
	g._update_info()
	await process_frame
	ok(g.info_label.get_combined_minimum_size().x <= g.size.x, "the score line fits")
	g._start()
	g.engine.score = 500
	lose(g)
	ok(not g.running and g.over_dialog.visible and g.best == 500 and int(g.info.stats.get("Best score", -1)) == 500, "ends, record set")
	ok(not FileAccess.file_exists(SAVE), "no Resume after the end")
	ok(g.over_main.text.begins_with("CONTINUE") and g.over_second.visible, "Continue leads")
	g.engine.homes[2] = true
	g._on_over_main()
	ok(g.running and g.helped and not g.over_dialog.visible and g.engine.lives == 3 and g.engine.homes[2] and g.engine.score == 500 and Kit.helps_left(id) == 0, "plays on, help spent")
	g.engine.score = 700
	g.engine.level = 4
	g.engine._build_lanes()
	g._save_game()
	g.queue_free()
	await process_frame
	g = load("res://scenes/games/frog_crossing/frog_crossing.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.set_process(false)
	ok(FileAccess.file_exists(SAVE) and g._resume_text() == g.tr("Level %d") % 4, "opening the game keeps the saved one")
	g._load_saved_game()
	ok(g.helped and g.running and g.engine.score == 700 and g.engine.level == 4 and g.hold > 0.5, "Resume, Continue remembered")
	var x: float = g.engine.lanes[8].objects[0].x
	g._process(0.1)
	ok(g.engine.lanes[8].objects[0].x == x, "the cars wait a moment")
	g._hop(Vector2i(1, 0))
	g._process(0.05)
	ok(g.engine.lanes[8].objects[0].x != x and g.engine.frog.x == 6.0, "a hop starts it at once")
	g.engine.score = 9000
	lose(g)
	ok(not g.running and g.best == 500 and int(g.info.stats.get("Best score", -1)) == 500, "record stays as it was")
	ok(int(g.info.stats.get("Games played", -1)) == played + 1 and not g.over_second.visible, "one game counted, no second Continue")
	g._on_over_main()
	ok(g.running and not g.helped and g.engine.score == 0 and g.engine.level == 1, "Play Again is a clean game")
	g.engine.lives = 1   # the last life lost by a jump into the hedge
	g.engine.frog = Vector2(2, 1)
	g._hop(Vector2i(0, -1))
	g._process(1.0 / 60.0)
	ok(not g.running and g.over_dialog.visible, "the hedge ends it too")
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, "out of helps, Play Again leads")
	var wait := [Kit.help_out_text(id)]   # before and after: the minute may turn in between
	g._on_over_second()
	wait.append(Kit.help_out_text(id))
	ok(not g.running and g.help_out.visible and wait.has(g.help_out.text), "the wait is shown")
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, "subscriber 5 a day, one used")
	g.engine.reset()
	var good: Dictionary = JSON.parse_string(JSON.stringify(g.engine.to_dict()))
	for k in [["lives", 0], ["level", 0], ["frog", [50, 5]], ["frog", [5, 0]], ["homes", [1]], ["lanes", []], ["lanes", [1, 2]], ["frog", "x"], ["", 0]]:
		var d := good.duplicate(true)
		d["score"] = 5
		d[k[0]] = k[1]
		if k[0] == "":
			d = {}
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		g._load_saved_game()
		ok(g.running and g.engine.score == 0 and g.engine.lives == 3 and g.engine.level == 1 and g.engine.frog == Vector2(5, 12), "broken save %s" % [k])

func _run() -> void:
	await process_frame
	rules()
	await scene()
	print("frog_crossing: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

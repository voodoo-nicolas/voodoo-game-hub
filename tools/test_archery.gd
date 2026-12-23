extends SceneTree

## Headless check of Archery Master (owner 2026-12-05 additions): duel distances, gold streaks,
## Bingo cards and lines, Rush scoring with the moving bonus target, CPU Bingo play, then the
## real scene plays a short match in every mode (draw code runs, nothing errors).
## godot --headless --path . --script res://tools/test_archery.gd
## Note: plays the real scene, so it adds to this PC's Archery stats (docs/claude/games-notes.md).

const E = preload("res://scripts/games/archery/archery_engine.gd")
var fails := 0

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)

func _initialize() -> void:
	_engine_tests()
	_run_scene()

func _engine_tests() -> void:
	var e = E.new()
	# Duel: distance plan per arrow, the same for both players; wind drift grows with distance.
	e.reset(11, "duel")
	var seen: Array = []
	while not e.over and e.shots[0].size() + e.shots[1].size() < 12:
		seen.append(e.dist)
		e.shoot(Vector2.ZERO)
	var want: Array = []
	for d in E.DIST_PLAN:
		want.append(d)
		want.append(d)
	_check(seen == want, "duel distances %s, want %s" % [seen, want])
	e.reset(12, "duel")
	e.wind = 4.0
	e.dist = 18
	var near: float = e.drift().x
	e.dist = 70
	var far: float = e.drift().x
	_check(far > near * 3.5, "drift should grow with distance (%f vs %f)" % [near, far])
	e.wind_k = 0.7
	_check(absf(e.drift().x - far * 0.7) < 0.0001, "bow wind share")
	# Streaks: gold, gold, miss.
	e.reset(13, "duel")
	e.wind = 0.0
	e.dist = 30
	var r1: Dictionary = e.shoot(Vector2.ZERO)   # P1 10
	e.wind = 0.0
	e.shoot(Vector2(0.95, 0))                    # P2 1
	e.wind = 0.0
	var r2: Dictionary = e.shoot(Vector2(0.15, 0))  # P1 9
	_check(r1.gold and r1.streak == 1 and r2.gold and r2.streak == 2, "gold streak %s %s" % [r1, r2])
	e.wind = 0.0
	e.shoot(Vector2.ZERO)
	e.wind = 0.0
	var r3: Dictionary = e.shoot(Vector2(2, 0))
	_check(r3.streak == 0 and e.best_streak[0] == 2, "streak resets on a miss")
	# Bingo: marking, line win, arrows cap.
	e.reset(14, "bingo")
	_check(e.cards[0].size() == 9 and e.cards[0].duplicate().filter(func(v): return v >= 2 and v <= 10).size() == 9, "bingo card values")
	var line: Array = E.BINGO_LINES[0]
	var guard := 0
	while not e.over and guard < 40:
		guard += 1
		e.wind = 0.0
		if e.turn == 0:
			var need: int = 10
			for c in line:
				if not e.marks[0][c]:
					need = int(e.cards[0][c])
					break
			var res: Dictionary = e.shoot(Vector2((10 - need + 0.5) * 0.1, 0))
			_check(int(res.pts) == need, "aimed ring %d got %d" % [need, int(res.pts)])
		else:
			e.shoot(Vector2(3, 3))   # the bot misses
	_check(e.over and e.winner == 0 and e.bingo_line == line, "bingo line win (%s, %s)" % [e.winner, e.bingo_line])
	e.reset(15, "bingo")
	while not e.over:
		e.shoot(Vector2(3, 3))
	_check(e.winner == 2 and e.shots[0].size() == E.BINGO_ARROWS, "bingo all misses = draw after %d" % E.BINGO_ARROWS)
	# CPU Bingo: Normal finishes a line within the arrows most of the time.
	var lines := 0
	for s in 200:
		e.reset(100 + s, "bingo")
		while not e.over:
			e.shoot(e.cpu_aim(1))
		if not e.bingo_line.is_empty():
			lines += 1
	print("bingo: %d / 200 games end on a line" % lines)
	_check(lines > 100, "bingo should usually end on a line")
	# Rush: distance steps, bonus target hits score BONUS_PTS.
	e.reset(16, "rush")
	_check(e.dist == 18, "rush starts at 18 m")
	e.rush_tick(31.0)
	_check(e.dist == 50, "rush at 31 s = 50 m (got %d)" % e.dist)
	e.wind = 0.0
	var land := 20.0
	var b: Vector2 = E.bonus_at(land)
	var rb: Dictionary = e.shoot(b, land)
	_check(rb.bonus and rb.pts == E.BONUS_PTS and e.score[0] == E.BONUS_PTS, "bonus hit %s" % rb)
	e.wind = 0.0
	var rn: Dictionary = e.shoot(b, 5.0)   # before the bonus target shows: a miss
	_check(not rn.bonus and rn.pts == 0, "no bonus before 10 s")
	_check(not e.over and e.turn == 0, "rush stays on player 1 until the clock ends")
	# Save / resume (2026-12-14): to_dict -> from_dict keeps the whole match, in every mode.
	for md in ["duel", "bingo", "rush"]:
		var e1 = E.new()
		e1.reset(77, md)
		if md == "rush":
			e1.rush_tick(12.0)
		for i in 5:
			e1.shoot(Vector2(0.1 * i, -0.05 * i), 12.0)
		var d: Dictionary = JSON.parse_string(JSON.stringify(e1.to_dict()))
		var e2 = E.new()
		_check(e2.from_dict(d), "%s: from_dict accepts its own save" % md)
		_check(e2.score == e1.score and e2.turn == e1.turn and e2.dist == e1.dist and e2.shots[0].size() == e1.shots[0].size(),
			"%s: resumed match matches (%s vs %s)" % [md, e2.score, e1.score])
		_check(e2.cards == e1.cards and e2.marks == e1.marks and is_equal_approx(e2.rush_time, e1.rush_time), "%s: cards / clock kept" % md)
	_check(not E.new().from_dict({}), "from_dict refuses junk")

func _run_scene() -> void:
	var scene: Control = load("res://scenes/games/archery/archery.tscn").instantiate()
	root.add_child(scene)
	root.size = Vector2i(720, 1560)
	scene.size = Vector2(720, 1560)
	await process_frame
	await process_frame
	for spec in [[1, "duel"], [-1, "duel"], [1, "bingo"], [0, "rush"]]:
		scene._new_game(spec[0], spec[1])
		var frames := 0
		while scene.state != "end" and frames < 6000:
			frames += 1
			match str(scene.state):
				"idle":
					scene._fire(Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)))
				"pass":
					scene._on_ready()
			scene._process(0.05)
			scene.queue_redraw()
			await process_frame
		_check(scene.state == "end", "%s: match did not end (%d frames)" % [spec, frames])
		print("%s ended: %s %s" % [spec, scene.end_word, scene.end_score.text.replace("\n", " / ")])
	# Scene save / resume: three arrows into a Hard duel, leave, come back.
	scene._new_game(2, "duel")
	for k in 600:
		if scene.engine.shots[0].size() + scene.engine.shots[1].size() >= 3 and scene.state == "idle":
			break
		if scene.state == "idle":
			scene._fire(Vector2.ZERO)
		scene._process(0.05)
	var score_before: Array = scene.engine.score.duplicate()
	scene._save_game()
	_check(FileAccess.file_exists(scene.SAVE_PATH), "leaving a match saves it")
	_check(scene._resume_text().begins_with(scene.tr("Hard")), "resume text names the level: %s" % scene._resume_text())
	scene.engine.reset()
	scene.cpu_level = 0
	scene._load_saved_game()
	_check(scene.cpu_level == 2 and scene.engine.score == score_before and scene.started, "resumed: level %d score %s" % [scene.cpu_level, scene.engine.score])
	scene._restart()
	_check(not FileAccess.file_exists(scene.SAVE_PATH), "a new match drops the save")
	var body := VBoxContainer.new()
	scene.home.add_child(body)
	scene._add_bow_options(body)
	_check(body.get_child_count() >= 1 + E.ARROWS, "bow options built")
	scene._pick_bow(0)
	# Feather colours: a subscriber's extra, looks only; two players on one phone keep the score bar's colours.
	var kit = scene.HomeKit
	kit.access_test = 0
	scene.feather = 0
	scene._pick_feather(2)
	_check(scene.feather == 0 and scene.feather_col == scene.FEATHERS[0], "free player: locked colour stays locked")
	kit.access_test = 1
	scene._pick_feather(2)
	scene.cpu_level = 1
	_check(scene._arrow_col(0) == scene.FEATHERS[2] and scene._arrow_col(1) == scene.P_COLORS[1], "subscriber: own arrows only")
	scene.cpu_level = -1
	scene.game_mode = "duel"
	_check(scene._arrow_col(0) == scene.P_COLORS[0], "2 players: score bar colours")
	scene._load_bow()
	_check(scene.feather == 2, "the choice is kept")
	kit.access_test = 0
	scene._load_bow()
	_check(scene.feather_col == scene.FEATHERS[0] and scene.feather == 2, "subscription over: red again, choice remembered")
	kit.access_test = 1
	scene._pick_feather(0)
	kit.access_test = -1
	print("archery test: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)

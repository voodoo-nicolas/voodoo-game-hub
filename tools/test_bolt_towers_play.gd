extends SceneTree

## Bolt Towers, the real scene: taps, quick taps while nuts fly, undo, save / resume, stuck card, win,
## the hint (free / used up / subscriber / from a dead end / from the pause menu), its ranked rule, finishes.
## Use a throwaway APPDATA:  godot --headless --path . --script res://tools/test_bolt_towers_play.gd

const E = preload("res://scripts/games/bolt_towers/bolt_towers_engine.gd")
var bad := 0
var g
var kit

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func settle() -> void:
	for i in 2000:
		if not g.world.busy():
			break
		g.world._process(0.05)   # headless frames are very short
	await frames(2)

func answer() -> Array:
	var e := E.new()
	e.from_save(JSON.parse_string(JSON.stringify(g.engine.to_save())))
	e.solver_start([], [], 8000)
	while e.solver_step(200) == 0:
		pass
	return e.solution

func open() -> void:
	g = load("res://scenes/games/bolt_towers/bolt_towers.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	if g.info and g.info.has_method("close"):
		g.info.close()

func matches() -> bool:
	var w = g.world
	return w.shown_b == g.engine.bolts and w.shown_h == g.engine.hidden and w.shown_gone == g.engine.gone

func _run() -> void:
	await process_frame
	kit = load("res://scripts/games/bolt_towers/home_kit.gd")
	kit.access_test = 0
	for f in ["helps.json", "bolt_towers_save.json", "bolt_towers_progress.json", "bolt_towers_prefs.json", "stats_bolt_towers.json"]:
		DirAccess.remove_absolute("user://" + f)
	await open()
	ok(kit.daily_helps and kit.helps_left("bolt_towers") == 1, "a free player has one hint")

	# level 1 by taps
	g.home.play_now(g._start_level.bind(1))
	await frames(3)
	for m in answer():
		g._on_bolt(m[0])
		ok(g.world.selected == m[0], "tap lifts the nuts")
		g._on_bolt(m[1])
		ok(g.world.selected == -1, "second tap moves them")
	ok(g.engine.won(), "level 1 cleared")
	ok(not g.end_dialog.visible, "the card waits for the nuts")
	await settle()
	ok(g.end_dialog.visible and matches(), "win card after the last nut, view = rules")
	ok(g.stars_of(1) == 3 and int(g.progress.next) == 2, "3 stars, next level open")
	ok(not FileAccess.file_exists("user://bolt_towers_save.json"), "no save left of a finished level")

	# a big level, tapping without waiting for the nuts, undo in the air
	var lv: int = mini(120, g._levels().size())
	g._start_level(lv)
	var way := answer()
	for i in 12:
		g._on_bolt(way[i][0])
		g._on_bolt(way[i][1])
		g.world._process(0.03)
	ok(g.engine.moves == 12, "12 quick moves count (%d)" % g.engine.moves)
	await settle()
	ok(matches(), "after quick moves view = rules")
	for i in range(12, 16):
		g._on_bolt(way[i][0])
		g._on_bolt(way[i][1])
	g._on_undo()
	ok(matches() and g.engine.moves == 15, "undo with nuts in the air")

	# leave and come back
	var was: Dictionary = g.engine.to_save()
	g.queue_free()
	await frames(3)
	await open()
	ok(g._resume_text() == g.tr("Level %d") % lv, "Resume names the level")
	g.home.play_now(g._load_saved_game)
	await frames(2)
	ok(g.engine.bolts == was.bolts and g.engine.moves == 15 and g.level == lv, "resume brings the level back")
	g._on_undo()
	ok(g.engine.moves == 14, "undo works after resume")

	# the hint
	await _hint()
	ok(g.hinted and g.world._hint.size() == 2, "the hint glows")
	ok(kit.helps_left("bolt_towers") == 0, "the free hint is used")
	var h: Array = g.world._hint.duplicate()
	ok(g.engine.can_move(h[0], h[1]) > 0, "the hint is a legal move")
	g._on_bolt(h[0])
	g._on_bolt(h[1])
	ok(g.engine.moves == 15 and g.playing, "play goes on after a hint")
	g._on_hint()
	await frames(3)
	ok(not g._solving and g.world._hint.is_empty(), "no second hint for a free player")
	g._on_bolt(h[1] if g.engine.top_run(h[1]) > 0 else h[0])
	g.world.deselect()

	# a level finished with a hint: next opens, no stars
	kit.access_test = 1
	ok(kit.helps_left("bolt_towers") == 4, "subscriber: five a day, one used today (%d)" % kit.helps_left("bolt_towers"))
	g._start_level(2)
	await _hint()
	for m in answer():
		g._on_bolt(m[0])
		g._on_bolt(m[1])
	await settle()
	ok(g.end_dialog.visible and g.stars_of(2) == 0 and int(g.progress.next) == 3, "hinted win: next opens, no stars")
	ok(int(g.info.stats.get("Total stars", 0)) == 3, "hinted win leaves the board number alone")

	# from a dead end the hint goes back
	g._start_level(mini(30, g._levels().size()))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 60:
		var can := []
		for a in g.engine.bolts.size():
			for b in g.engine.bolts.size():
				if g.engine.useful(a, b):
					can.append([a, b])
		if can.is_empty() or g.engine.won():
			break
		var m: Array = can[rng.randi() % can.size()]
		g._move(m[0], m[1])
		g.world._process(0.05)
	var had: int = g.engine.moves
	print("  random play: %d moves, stuck %s" % [had, not g.engine.any_useful()])
	await settle()
	if g._closing == 2:
		await frames(2)
		ok(g.stuck_dialog.visible, "no-moves card")
		g.stuck_dialog.visible = false
		g._on_undo()
	await _hint()
	ok(g.hinted and g.world._hint.size() == 2 and g.engine.can_move(g.world._hint[0], g.world._hint[1]) > 0, "hint from a lost position (went back %d)" % (had - g.engine.moves))
	ok(answer().size() > 0, "the position after the hint can be won")

	# from the pause menu
	g._start_level(5)
	ok(g._hint_now() and g.hinted, "hint asked for in the pause menu")

	# finishes
	kit.access_test = 1
	g._pick_finish(2)
	ok(g.world.finish == 2, "subscriber wears the finish")
	kit.access_test = 0
	g._pick_finish(1)
	ok(g.finish_worn() == 0 and g.finish == 2, "free player: paint, the pick is kept")
	g._pick_marks(1)
	g._pick_marks(0)

	# endless and skins
	for id in ["voodoo", "classic"]:
		g._set_skin(id)
	g._start_level(E.LEVEL_COUNT + 3)
	ok(g.mode == "endless" and answer().size() > 0, "endless level can be won")
	g.progress.stars[str(E.LEVEL_COUNT)] = 1
	ok(g.next_text() == g.tr("Endless %d") % 1, "after the last level PLAY goes on with Endless")
	paused = false
	g.queue_free()
	await frames(3)
	print("bolt_towers play: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

func _hint() -> void:
	g._on_hint()
	for i in 3000:
		if not g._solving:
			break
		await process_frame

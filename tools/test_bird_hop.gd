extends SceneTree

## Bird Hop: gap sizes as before, pillars ready beyond wide windows, save / Resume, Continue once a flight, the
## record rule, broken saves. Use a throwaway APPDATA. godot --headless --path . --script res://tools/test_bird_hop.gd

const Kit = preload("res://scripts/games/bird_hop/home_kit.gd")
const Rules = preload("res://scripts/games/bird_hop/bird_hop_engine.gd")
const SAVE := "user://bird_hop_save.json"
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

## A simple pilot; it never dies (a crash is undone) so long flights can be watched.
func fly(e, secs: float) -> void:
	for i in int(secs * 60.0):
		var next: Dictionary = {}
		for p in e.pillars:
			if p.x + Rules.PILLAR_W > Rules.BIRD_X - 30.0:
				next = p
				break
		if e.bird_y > next.gap_y + next.gap * 0.2 and e.vel > -100.0:
			e.flap()
		e.step(1.0 / 60.0)
		if e.dead:
			e.dead = false
			e.bird_y = next.gap_y
			e.vel = 0.0

func rules() -> void:
	for view in [0.0, 640.0, 1700.0, 2500.0, 3400.0]:
		seed(7)
		var e = Rules.new()
		e.view_w = view
		e.reset()
		ok(e.pillars[0].x == 800.0 and e.pillars.size() >= 4, "view %d: starts as before" % view)
		e.flap()
		var seen := {}
		var beyond := true
		for k in 40:
			fly(e, 1.0)
			beyond = beyond and e.pillars.back().x >= view
			for i in e.pillars.size():
				var p: Dictionary = e.pillars[i]
				seen[p.n] = p.gap
				if i > 0:   # (the speed-up on each point moves the pillars behind it a hair, as always)
					ok(absf(p.x - e.pillars[i - 1].x - Rules.SPACING) < 0.1, "view %d: even spacing" % view)
		ok(beyond, "view %d: a pillar always waits beyond the edge" % view)
		# before 2026-12-24: the first four at score 0, pillar n (from 4 on) built at score n - 3
		var same := true
		for n in seen:
			same = same and is_equal_approx(seen[n], maxf(210.0, 280.0 - maxi(0, n - 3) * 3.0))
		ok(same and seen.size() > 25, "view %d: gaps as before (%d pillars)" % [view, seen.size()])
		# save and back through JSON: the same flight, and it goes on alike
		e.vel = -200.0
		var f = Rules.new()
		f.view_w = view
		ok(f.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))), "view %d: save loads" % view)
		ok(f.score == e.score and f.made == e.made and f.pillars.size() == e.pillars.size() and is_equal_approx(f.bird_y, e.bird_y), "view %d: same flight" % view)
		for i in 12:
			e.step(1.0 / 60.0)
			f.step(1.0 / 60.0)
		ok(is_equal_approx(e.bird_y, f.bird_y) and absf(e.pillars[0].x - f.pillars[0].x) < 0.01 and e.dead == f.dead, "view %d: flies on alike" % view)
	# Continue from a crash into any pillar or the ground: at least a second of flight without a wall in the way
	for seed_ in 40:
		seed(seed_)
		var e = Rules.new()
		e.reset()
		e.flap()
		for i in 60 * 60:
			if randf() < 0.045:
				e.flap()
			e.step(1.0 / 60.0)
			if e.dead:
				break
		var sc: int = e.score
		ok(e.dead, "flight %d ends" % seed_)
		e.revive()
		ok(not e.dead and e.score == sc, "revive %d" % seed_)
		e.flap()
		for i in 60:
			if e.bird_y > 480.0 and e.vel > 0.0:
				e.flap()
			e.step(1.0 / 60.0)
		ok(not e.dead, "revive %d: a second of clear air" % seed_)

func crash(g) -> void:
	g.waiting = false
	g.engine.started = true
	g.engine.bird_y = Rules.GROUND
	g.engine.vel = 100.0
	g._process(1.0 / 60.0)

func scene() -> void:
	Kit.access_test = 0
	DirAccess.remove_absolute("user://helps.json")
	var g = load("res://scenes/games/bird_hop/bird_hop.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.set_process(false)
	var id: String = g.home._game_id()
	var played := int(g.info.stats.get("Games played", 0))
	ok(Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), "one help, not in the pause menu")
	g._start()
	g._save_game()
	ok(not FileAccess.file_exists(SAVE), "nothing saved before the first tap")
	g._flap()
	g.engine.score = 20
	g._save_game()
	ok(g._resume_text() == g.tr("Score: %d") % 20, "a flight in play is saved")
	crash(g)
	ok(g.engine.dead and g.over_dialog.visible and g.best == 20 and int(g.info.stats.get("Best score", -1)) == 20, "crash: ends, record set")
	ok(not FileAccess.file_exists(SAVE), "no Resume after a crash")
	ok(g.over_main.text.begins_with("CONTINUE") and g.over_second.visible, "Continue leads")
	g._on_over_main()
	ok(not g.engine.dead and g.helped and g.waiting and not g.over_dialog.visible and g.engine.score == 20 and Kit.helps_left(id) == 0, "flies on, help spent")
	var y: float = g.engine.bird_y
	for i in 30:
		g._process(1.0 / 60.0)
	ok(g.engine.bird_y == y, "it waits for the first tap")
	g._flap()
	g._process(1.0 / 60.0)
	ok(g.engine.bird_y < y, "then flies")
	g.engine.score = 30
	g._save_game()
	g.queue_free()
	await process_frame
	g = load("res://scenes/games/bird_hop/bird_hop.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.set_process(false)
	ok(FileAccess.file_exists(SAVE), "opening the game keeps the saved flight")
	g._load_saved_game()
	ok(g.helped and g.waiting and g.engine.score == 30 and g.engine.started, "Resume, Continue remembered")
	g.engine.score = 90
	crash(g)
	ok(g.engine.dead and g.best == 20 and int(g.info.stats.get("Best score", -1)) == 20, "record stays as it was")
	ok(int(g.info.stats.get("Games played", -1)) == played + 1 and not g.over_second.visible, "one game counted, no second Continue")
	g._on_over_main()
	ok(not g.engine.dead and not g.helped and g.engine.score == 0 and not g.engine.started, "Play Again is a clean flight")
	crash(g)
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, "out of helps, Play Again leads")
	var wait := [Kit.help_out_text(id)]   # before and after: the minute may turn in between
	g._on_over_second()
	wait.append(Kit.help_out_text(id))
	ok(g.help_out.visible and wait.has(g.help_out.text), "the wait is shown")
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, "subscriber 5 a day, one used")
	for d in ["{", "[]", "{}", '{"pillars":[[1]]}', '{"pillars":[[500,400,250,0,1],[100,400,250,0,2]]}', '{"pillars":[[500,400,20,0,1],[900,400,250,0,2]]}']:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(d)
		f.close()
		g._load_saved_game()
		ok(g.engine.score == 0 and not g.engine.dead and not g.engine.started and g.engine.pillars.size() >= 4, "broken save " + d)

func _run() -> void:
	await process_frame
	rules()
	await scene()
	print("bird_hop: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

extends SceneTree

## Block Drop: the Continue help (both engines + the real scene), the record rule, the save. Use a throwaway APPDATA.
## godot --headless --path . --script res://tools/test_block_drop_continue.gd

const Kit = preload("res://scripts/games/block_drop/home_kit.gd")
const Rules = preload("res://scripts/games/block_drop/block_drop_engine.gd")
const Sand = preload("res://scripts/games/block_drop/block_drop_sand.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

func settle(s) -> void:
	for i in 4000:
		if not s.settling:
			return
		s.sand_step()
	ok(false, "sand settles")

## Games on every board size to the top: after a Continue the piece fits, the top half is empty, the rest is kept.
func rules() -> void:
	var n := 0
	for size in [[10, 20], [12, 24], [14, 28]]:
		for seed_ in 12:
			seed(seed_)
			var e = Rules.new()
			e.configure(size[0], size[1])
			e.reset()
			for i in 600:
				if e.over:
					break
				e.rotate(1 if randf() < 0.5 else -1)
				for k in randi() % 4:
					e.move(1 if i % 2 else -1)
				e.hard_drop()
			ok(e.over, "classic game ends")
			var half: int = e.w * (e.h / 2)
			var low: Array = e.well.slice(half)
			var was := [e.score, e.lines, e.level, e.piece, e.next_piece]
			e.revive()
			ok(not e.over and e._fits(e.piece, e.rot, e.pos) and e.well.slice(half) == low and e.well.slice(0, half).count(0) == half, "classic revive %d" % seed_)
			ok(was == [e.score, e.lines, e.level, e.piece, e.next_piece], "classic: score and pieces kept")
			for i in 3:
				e.hard_drop()
			ok(not e.over, "classic: room for three more pieces")
			n += 1
		for mix in [false, true]:
			var s = Sand.new()
			s.configure(size[0], size[1], 1, 1.4, 3, mix)
			s.reset(size[0])
			for y in range(Sand.G * 2, s.gh):   # stripes: a full well with nothing to clear
				for x in s.gw:
					s.grains[y * s.gw + x] = 1 + (x / 5) % 3
			s.hard_drop()
			settle(s)
			ok(s.over, "sand game ends")
			var sc: int = s.score
			s.revive()
			ok(not s.over and s._fits(s.piece, s.rot, s.pos) and s.score == sc, "sand revive")
			settle(s)
			ok(not s.over and s._fits(s.piece, s.rot, s.pos), "sand: the piece still fits once it settled")
			var y0: int = s.pos.y
			s.tick()
			ok(s.pos.y == y0 + 1, "sand: it falls again")
			n += 1
	print("rules: %d games" % n)

func finish(g) -> void:
	g._g().over = true
	if g.mode == "sand":
		g._sand_over()
	else:
		g._after_lock(0)

func scene(mode: String, key: String, stat: String) -> void:
	Kit.access_test = 0
	DirAccess.remove_absolute("user://helps.json")
	var g = load("res://scenes/games/block_drop/block_drop.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var id: String = g.home._game_id()
	var played := int(g.info.stats.get("Games played", 0))
	ok(Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), mode + ": one help, not in the pause menu")
	{"classic": g._start_level.bind(0), "sand": g._start_reloaded, "mix": g._start_mix}[mode].call()
	g._g().score = 500
	finish(g)
	ok(not g.running and g.over_dialog.visible and g.get(key) == 500 and int(g.info.stats.get(stat, -1)) == 500, mode + ": ends, record set")
	ok(g.over_main.text.begins_with(g.tr("CONTINUE")) and g.over_second.visible, mode + ": Continue leads")
	g._on_over_main()
	ok(g.running and g.helped and not g.over_dialog.visible and not g.gravity.is_stopped() and Kit.helps_left(id) == 0, mode + ": plays on, help spent")
	g._save_game()
	g.helped = false
	g._load_saved_game()
	ok(g.helped and g.running and g._g().score == 500, mode + ": a saved game remembers its Continue")
	g._g().score = 9000
	finish(g)
	ok(not g.running and g.get(key) == 500 and int(g.info.stats.get(stat, -1)) == 500, mode + ": record stays as it was")
	ok(int(g.info.stats.get("Games played", -1)) == played + 1 and not g.over_second.visible, mode + ": one game counted, no second Continue")
	g._on_over_main()
	ok(g.running and not g.helped and g._g().score == 0, mode + ": Play Again is a clean game")
	finish(g)
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, mode + ": out of helps, Play Again leads")
	g._on_over_second()
	ok(not g.running and g.help_out.visible and g.help_out.text == Kit.help_out_text(id), mode + ": the wait is shown")
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, mode + ": subscriber 5 a day, one used")
	g.queue_free()
	await process_frame

func _run() -> void:
	await process_frame
	rules()
	await scene("classic", "best", "Best score")
	await scene("sand", "best_sand", "Reloaded best")
	await scene("mix", "best_mix", "Colour Mix best")
	print("continue: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

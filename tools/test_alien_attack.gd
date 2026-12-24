extends SceneTree

## Alien Attack: save / Resume, Continue (three lives, same wave), the record rule, broken saves, the wave chime's
## order, no play behind the rotate hint. Use a throwaway APPDATA.
## godot --headless --path . --script res://tools/test_alien_attack.gd

const Kit = preload("res://scripts/games/alien_attack/home_kit.gd")
const Rules = preload("res://scripts/games/alien_attack/alien_attack_engine.gd")
const SAVE := "user://alien_attack_save.json"
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

func rules() -> void:
	for seed_ in 10:
		seed(seed_)
		var e = Rules.new()
		e.reset()
		e.wave = 1 + seed_
		e._new_wave()
		var kills := 0
		for i in 60 * (8 + seed_):
			e.set_ship(500.0 + 420.0 * sin(i * 0.02))
			e.lives = 3
			e.step(1.0 / 60.0)
			kills += e.killed.size()
		var w := "game %d: " % seed_
		ok(kills > 3 and not e.over, w + "aliens shot, still going")
		e.lives = 2
		var f = Rules.new()
		ok(f.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))), w + "save loads")
		ok(f.score == e.score and f.wave == e.wave and f.lives == 2 and f.alive_count() == e.alive_count() and f.shield_blocks.size() == e.shield_blocks.size() and f.bombs.size() == e.bombs.size() and f.shots.size() == e.shots.size(), w + "same game")
		var hp := [0, 0]
		for b in e.shield_blocks:
			hp[0] += b.hp
		for b in f.shield_blocks:
			hp[1] += b.hp
		ok(hp[0] == hp[1], w + "same shields")
		for k in [e, f]:   # chance starts alike: the same path
			seed(99)
			for i in 90:
				k.step(1.0 / 60.0)
		ok(e.score == f.score and e.march_offset.distance_to(f.march_offset) < 0.1 and e.lives == f.lives and e.alive_count() == f.alive_count(), w + "plays on alike")
		# Continue, also after the aliens have landed
		e.march_offset.y = 420.0
		if seed_ % 2:
			ok(e.step(1.0 / 60.0) == "over", w + "landing ends it")
		e.over = true
		e.lives = 0
		var n: int = e.alive_count()
		var sc: int = e.score
		var sh: int = e.shield_blocks.size()
		e.revive()
		ok(not e.over and e.lives == 3 and e.alive_count() == n and e.score == sc and e.wave == f.wave and e.shield_blocks.size() == sh, w + "revive: same wave")
		var lost := false
		for i in 60 * 5:
			lost = e.step(1.0 / 60.0) == "over" or lost
		ok(not lost, w + "revive: five seconds safe standing still")
	# the last alien: score and wave in one step
	var e = Rules.new()
	e.reset()
	for a in e.aliens:
		a.alive = false
	e.aliens[54].alive = true
	e.shots = [e.alien_rect(e.aliens[54]).get_center() + Vector2(0, 13)]
	ok(e.step(1.0 / 60.0) == "wave" and e.score == 10 and e.wave == 2 and e.killed.size() == 1 and e.alive_count() == 55, "last alien: next wave")

func lose(g) -> void:
	g.hold = 0.0
	g.engine.hit_flash = 0.0
	g.engine.lives = 1
	g.engine.bombs = [Vector2(g.engine.ship_x, Rules.SHIP_Y - 10)]
	g._process(1.0 / 60.0)

func scene() -> void:
	root.size = Vector2i(1280, 720)
	Kit.access_test = 0
	DirAccess.remove_absolute("user://helps.json")
	var g = load("res://scenes/games/alien_attack/alien_attack.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.set_process(false)
	var id: String = g.home._game_id()
	var played := int(g.info.stats.get("Games played", 0))
	g.home._on_skin_pick(1)
	ok(g.voodoo_on and g.skull_sheet != null, "Skull mode: skulls")
	g.home._on_skin_pick(0)
	ok(not g.voodoo_on, "Classic: aliens")
	ok(Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), "one help, not in the pause menu")
	g._save_game()
	ok(not FileAccess.file_exists(SAVE), "nothing saved before play")
	g._start()
	g.engine.score = 99999999
	g.engine.lives = 9
	g._update_info()
	await process_frame
	var font: Font = g.info_label.get_theme_font("font")
	ok(font.get_string_size(g.info_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, g.info_label.get_theme_font_size("font_size")).x <= g.info_label.size.x, "the score line fits")
	g._start()
	g.engine.score = 500
	lose(g)
	ok(not g.running and g.over_dialog.visible and g.best == 500 and int(g.info.stats.get("Best score", -1)) == 500, "ends, record set")
	ok(not FileAccess.file_exists(SAVE), "no Resume after the end")
	ok(g.over_main.text.begins_with("CONTINUE") and g.over_second.visible, "Continue leads")
	g._on_over_main()
	ok(g.running and g.helped and not g.over_dialog.visible and g.engine.lives == 3 and g.engine.score == 500 and Kit.helps_left(id) == 0, "plays on, help spent")
	g.engine.score = 700
	g.engine.wave = 6
	g._save_game()
	g.queue_free()
	await process_frame
	g = load("res://scenes/games/alien_attack/alien_attack.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g.set_process(false)
	ok(FileAccess.file_exists(SAVE) and g._resume_text() == g.tr("Wave %d") % 6, "opening the game keeps the saved one")
	g._load_saved_game()
	ok(g.helped and g.running and g.engine.score == 700 and g.engine.wave == 6 and g.hold > 0.5, "Resume, Continue remembered")
	var m: Vector2 = g.engine.march_offset
	g._process(0.1)
	ok(g.engine.march_offset == m, "the aliens wait a moment")
	g.hold = 0.0
	root.size = Vector2i(405, 720)
	await process_frame
	g._process(0.1)
	ok(g.rotate_hint.visible and g.engine.march_offset == m, "nothing moves behind the rotate hint")
	root.size = Vector2i(1280, 720)
	await process_frame
	g._process(0.1)
	ok(not g.rotate_hint.visible and g.engine.march_offset != m, "then it plays on")
	g.engine.score = 9000
	lose(g)
	ok(not g.running and g.best == 500 and int(g.info.stats.get("Best score", -1)) == 500, "record stays as it was")
	ok(int(g.info.stats.get("Games played", -1)) == played + 1 and not g.over_second.visible, "one game counted, no second Continue")
	g._on_over_main()
	ok(g.running and not g.helped and g.engine.score == 0 and g.engine.wave == 1, "Play Again is a clean game")
	lose(g)
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, "out of helps, Play Again leads")
	var wait := [Kit.help_out_text(id)]   # before and after: the minute may turn in between
	g._on_over_second()
	wait.append(Kit.help_out_text(id))
	ok(not g.running and g.help_out.visible and wait.has(g.help_out.text), "the wait is shown")
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, "subscriber 5 a day, one used")
	var base := '"march":[0,0],"shots":[],"bombs":[],"shields":[]'
	for d in ["{", "[]", "{}", '{"lives":2,"wave":1,"alive":[],%s}' % base, '{"lives":2,"wave":1,"alive":[99],%s}' % base, '{"lives":0,"wave":1,"alive":[1],%s}' % base, '{"lives":2,"wave":1,"alive":[1],"march":[0],"shots":[],"bombs":[],"shields":[]}', '{"lives":2,"wave":1,"alive":["a"],%s}' % base]:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(d)
		f.close()
		g._load_saved_game()
		ok(g.running and g.engine.score == 0 and g.engine.alive_count() == 55 and g.engine.lives == 3 and g.engine.wave == 1, "broken save " + d)

func _run() -> void:
	await process_frame
	rules()
	await scene()
	print("alien_attack: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

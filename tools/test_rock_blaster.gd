extends SceneTree

## Rock Blaster tier perks (2026-12-24): a wave fought by a simple gunner, Continue once a game (records stay as they
## were), Resume, ship colours for subscribers, both looks.
##   python tools/solo_run.py "" res://tools/test_rock_blaster.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/rock_blaster/home_kit.gd")

var out := ""
var fails := 0
var g: Control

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

func _shot(n: String, secs := 0.8) -> void:
	await create_timer(secs).timeout
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _stat(k: String) -> int:
	return int(g.info.get_stat(k))

## Shoots at the nearest rock for `secs` of game time.
func _fight(secs: float) -> void:
	for i in int(secs * 60.0):
		var near: Variant = null
		for r in g.engine.rocks:
			if near == null or r.p.distance_to(g.engine.ship_pos) < near.distance_to(g.engine.ship_pos):
				near = r.p
		g.engine.safe = 1.0
		g.engine.step(1.0 / 60.0, near, false, true)
	g._update_hud()

## Flies into a rock until the ships are gone.
func _crash() -> void:
	var guard := 0
	while not g.engine.over and guard < 3000:
		guard += 1
		g.engine.safe = 0.0
		if g.engine.alive and not g.engine.rocks.is_empty():
			g.engine.ship_pos = g.engine.rocks[0].p
		g.engine.step(1.0 / 60.0, null, false, false)
	await _wait(5)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/rock_blaster/rock_blaster.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("rock_blaster") == 1, "free: one Continue")
	g.home.play_now(g._new_game)
	await _wait(5)
	_fight(8.0)
	ok(g.engine.score > 0, "shots split rocks")
	await _shot("2_play", 0.1)
	g._save_game()
	var was: int = g.engine.score
	var n: int = g.engine.rocks.size()
	g._load_saved_game()
	ok(g.engine.score == was and g.engine.rocks.size() == n and g.engine.safe > 1.0, "resume: same score, same rocks, a safe moment")
	await _crash()
	was = g.engine.score
	ok(not g.started and _stat("Best score") == was and _stat("Games played") == 1, "game over: the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(2)
	ok(g.helped and not g.engine.over and g.engine.lives == 3 and g.engine.safe > 2.0, "Continue: three ships, a safe moment")
	_fight(6.0)
	ok(g.engine.score > was, "play goes on")
	await _crash()
	ok(_stat("Best score") == was and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a game")
	await _shot("4_over_helped", 1.8)
	g._new_game()
	await _crash()
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._new_game()
	g.ship_set = 1
	ok(g._ship_color() == g.SHIP_COLOR, "free: the usual ship")
	Kit.access_test = 1
	ok(g._ship_color() != g.SHIP_COLOR and Kit.helps_left("rock_blaster") == 4, "subscriber: gold ship, five a day (one is used)")
	g._on_ship_set(1)
	_fight(12.0)
	g.engine.safe = 0.0
	await _shot("6_gold", 0.05)
	g._on_ship_set(2)
	g.engine.safe = 0.0
	await _shot("7_ruby", 0.05)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

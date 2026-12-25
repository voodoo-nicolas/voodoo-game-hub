extends SceneTree

## Mini Golf 3D tier perks (2026-12-24): Mulligan once, a taken-back hole and round set no record, ball colours for subscribers.
##   python tools/solo_run.py "" res://tools/test_mini_golf_3d.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/mini_golf_3d/home_kit.gd")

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

func _still() -> void:
	for i in 80:
		if g.world.at_rest():
			return
		await create_timer(0.1).timeout

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/mini_golf_3d/mini_golf_3d.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("mini_golf_3d") == 1, "free: one Continue")
	ok(Kit.helps_left("mini_golf_3d") == 1, "free: one Mulligan")
	g.home.play_now(g._new_game)
	await _wait(5)
	await _still()
	await _shot("2_play")
	ok(g.get_global_rect().encloses(g.undo_btn.get_global_rect()), "undo on screen")
	g.world.putt(PI, 0.12)
	await create_timer(0.5).timeout
	await _still()
	ok(g.world.strokes == 1, "one stroke")
	g._on_undo()
	await _wait(3)
	ok(g.world.strokes == 0 and g.helped and g.helped_hole == 0, "putt taken back, round marked")
	ok(Kit.helps_left("mini_golf_3d") == 0, "free: the one help is used")
	g._load_saved_game()
	ok(g.helped and g.helped_hole == 0, "Resume keeps the mark")
	g.world.strokes = 1
	g.world._sink()
	await _shot("3_holed", 1.2)
	ok(_stat("Holes in one") == 0 and _stat("Birdies or better") == 0, "no hole in one after a Mulligan")
	g._next_hole()
	await _wait(3)
	g.world.strokes = 1
	g.world._sink()
	ok(_stat("Holes in one") == 1, "the next hole counts again")
	g._next_hole()
	await _wait(3)
	g.world.strokes = 2
	g._restart_hole()
	await _wait(3)
	ok(g.helped_hole == 2 and g.world.strokes == 0, "a restarted hole counts no birdie")
	while g.engine.hole() < g.engine.holes().size() - 1:
		g.engine.record(2)
	g.world.load_hole(g.engine.hole(), g.engine.course)
	g.world.strokes = 2
	g.world._sink()
	await _shot("4_over", 1.4)
	ok(_stat("Rounds played") == 1 and _stat("Best round: Candy Clouds") == 0, "helped round: no best")
	g._next_hole()
	await _wait(3)
	ok(not g.helped, "a new round is clean")
	g.pick = 1
	g._new_game()
	while g.engine.hole() < g.engine.holes().size() - 1:
		g.engine.record(2)
	g.world.load_hole(g.engine.hole(), 1)
	g.world.strokes = 2
	g.world._sink()
	await _wait(3)
	ok(_stat("Best round: Pirate Cove") > 0, "a clean round sets a best")
	g._restart_hole()
	ok(g.engine.course == 1 and g.engine.hole() == 0, "Restart after the last hole stays on the course")
	g._on_ball_set(1)
	ok(g.ball_set == 0, "free: colours locked")
	await _wait(5)
	g.get_child(g.get_child_count() - 1).queue_free()   # the offer card
	await _wait(10)
	Kit.access_test = 1
	ok(Kit.helps_left("mini_golf_3d") >= 4, "subscriber: five a day (one is gone)")
	g._on_ball_set(1)
	g._new_game()
	await _still()
	await _shot("5_gold")
	ok(g.world.ball_mat.albedo_color == g.BALLS[1][1], "gold ball")
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

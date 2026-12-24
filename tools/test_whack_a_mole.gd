extends SceneTree

## Bop the Mole tier perks (2026-12-24): moles hit through the holes' own buttons, Continue once a round (records stay
## as they were), Resume, the mole's fur for subscribers.
##   python tools/solo_run.py "" res://tools/test_whack_a_mole.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/whack_a_mole/home_kit.gd")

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

## Hits the next `n` moles.
func _hit(n: int) -> void:
	for k in n:
		var t := 0.0
		while g.engine.active_hole < 0 and t < 5.0:
			await create_timer(0.05).timeout
			t += 0.05
		if g.engine.active_hole >= 0:
			g.hole_buttons[g.engine.active_hole].pressed.emit()

func _run_out() -> void:
	g.hold = 0.0
	g.engine.time_remaining = 0.01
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
	change_scene_to_file("res://scenes/games/whack_a_mole/whack_a_mole.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("whack_a_mole") == 1, "free: one Continue")
	g.home.play_now(g._start_round)
	await _hit(3)
	ok(g.engine.score == 3, "three hits, three points")
	g.review_mole()
	await _shot("2_play", 0.05)
	g._save_game()
	var left: float = g.engine.time_remaining
	g.engine.reset()
	g._load_saved_game()
	ok(g.engine.score == 3 and absf(g.engine.time_remaining - left) < 0.1 and g.engine.running, "resume: same score and clock")
	await _hit(1)
	ok(g.engine.score == 4, "moles come after Resume")
	await _run_out()
	ok(not g.engine.running and _stat("Best score") == 4 and _stat("Rounds played") == 1, "time out: the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(2)
	ok(g.helped and g.engine.running and g.engine.time_remaining > 9.0 and g.engine.score == 4, "Continue: ten seconds more")
	await _hit(2)
	ok(g.engine.score == 6, "play goes on")
	await _run_out()
	ok(g.best_score == 4 and _stat("Best score") == 4 and _stat("Rounds played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a round")
	await _shot("4_over_helped", 1.8)
	g._start_round()
	await _run_out()
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._start_round()
	g.hold = 999.0
	g.fur_set = 1
	ok(g._fur() == g.FURS[0], "free: the usual mole")
	Kit.access_test = 1
	ok(g._fur() == g.FURS[1] and Kit.helps_left("whack_a_mole") == 4, "subscriber: golden mole, five a day (one is used)")
	g._on_fur(1)
	g.review_mole()
	await _shot("6_golden", 0.05)
	g._on_fur(2)
	g.review_mole()
	await _shot("7_snowy", 0.05)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

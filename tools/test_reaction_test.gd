extends SceneTree

## Reaction Test (2026-12-24): real waits and taps on the pad's own button, false start, Restart while the light waits,
## the last five times, pad looks for subscribers. No helps in this game (hub.py NO_HELPS).
##   python tools/solo_run.py "" res://tools/test_reaction_test.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/reaction_test/home_kit.gd")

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

func _tap() -> void:
	for c in g.pad.get_children():
		if c is Button:
			c.button_down.emit()

func _until_ready() -> void:
	var t := 0.0
	while g.engine.state != g.ReactionEngine.State.READY and t < 6.0:
		await create_timer(0.02).timeout
		t += 0.02

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/reaction_test/reaction_test.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.home.play_now(g._start_test)
	await _shot("2_start")
	_tap()
	ok(g.engine.state == g.ReactionEngine.State.WAITING, "a tap arms the test")
	await _shot("3_wait", 0.1)
	_tap()
	ok(g.engine.state == g.ReactionEngine.State.TOO_EARLY and g.times.is_empty(), "too soon: a false start, no time")
	_tap()
	await _until_ready()
	await _shot("4_now", 0.0)
	_tap()
	ok(g.times.size() == 1 and _stat("Tests taken") == 1 and _stat("Fastest reaction (ms)") == int(g.times[0]), "a time counts")
	_tap()
	g._start_test()
	await create_timer(4.3).timeout
	ok(g.engine.state == g.ReactionEngine.State.IDLE, "Restart: the old light never turns green")
	g.review_over()
	ok(g.times.size() == 5, "the last five are kept")
	await _shot("5_result", 0.1)
	g.pad_look = 1
	ok(g._look() == 0, "free: the plain pad")
	Kit.access_test = 1
	ok(g._look() == 1, "subscriber: the traffic light")
	g._on_pad_look(1)
	_tap()
	await _until_ready()
	await _shot("6_traffic", 0.0)
	_tap()
	g._on_pad_look(2)
	_tap()
	await _shot("7_lightning", 0.1)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

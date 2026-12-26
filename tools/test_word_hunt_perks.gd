extends SceneTree

## word_hunt tier perks (2026-12-25): +20 seconds once, no records with it, hidden while paused, a background for subscribers.
##   python tools/solo_run.py "" res://tools/test_word_hunt_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/word_hunt/home_kit.gd")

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

func _on(n: Node, what: String) -> void:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			ok(g.get_global_rect().grow(2.0).encloses((b as Button).get_global_rect()), "on screen: " + what + " " + (b as Button).text)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/word_hunt/word_hunt.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.home.play_now(g._play_round)
	await _wait(3)
	var w: Array = g.engine.all_words()
	for k in 3:
		g.path = g.engine.find_path(w[k])
		g._submit()
	await _shot("2_play", 0.8)
	_on(g, "play")
	g.home.pause()
	await _wait(4)
	ok(g.board.modulate.a == 0.0, "hidden while paused")
	await _shot("2b_pause")
	g.home.resume_play()
	await _wait(3)
	ok(g.board.modulate.a == 1.0, "back after the pause")
	var t: float = g.time_left
	ok(g.home.try_help(g._help_time), "the help works")
	ok(g.time_left > t + 15.0, "20 seconds more")
	ok(Kit.helps_left("word_hunt") == 0, "one help")
	var before := _stat("Rounds played")
	g._end_round()
	await _shot("3_helped", 1.0)
	ok(_stat("Rounds played") == before, "a round with extra time: no record")
	g._show_missed()
	g.end_dialog.visible = false
	await _shot("3b_missed", 0.6)
	g._play_round()
	g._end_round()
	await _shot("4_over", 1.0)
	ok(_stat("Rounds played") == before + 1, "a round alone: it counts")
	g._show_start()
	await _shot("4b_start", 0.6)
	g.home.go_home()
	await _wait(60)
	g = current_scene
	Kit.access_test = 1
	g.extras.pick(1)
	g._set_skin("classic")
	g.home.play_now(func(): g._play_round())
	await _shot("5_look", 0.8)
	Kit.access_test = 0
	g.extras.queue_redraw()
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

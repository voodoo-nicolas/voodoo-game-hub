extends SceneTree

## sketch_it tier perks (2026-12-25): no help (teams against each other), the drawing hidden while paused, Resume keeps the scores, a background for subscribers.
##   python tools/solo_run.py "" res://tools/test_sketch_it_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/sketch_it/home_kit.gd")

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
	change_scene_to_file("res://scenes/games/sketch_it/sketch_it.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.home.play_now(func(): g._new_game(2))
	await _shot("2_handoff", 0.6)
	g._show_word()
	await _shot("2a_word", 0.6)
	g._start_drawing()
	for k in 3:
		var pts := PackedVector2Array()
		for i in 120:
			pts.append(g.canvas.size * Vector2(0.15 + 0.7 * i / 120.0, 0.3 + 0.2 * k + 0.1 * sin(i * 0.12)))
		g.strokes.append({"c": g.INKS[k + 1], "w": g.WIDTHS[k % 2], "p": pts})
	await _shot("2b_draw", 0.6)
	_on(g, "play")
	g.home.pause()
	await _wait(4)
	ok(g.canvas.modulate.a == 0.0, "hidden while paused")
	await _shot("2c_pause")
	g.home.resume_play()
	await _wait(3)
	ok(g.canvas.modulate.a == 1.0, "back after the pause")
	var before := _stat("Drawings guessed")
	g._on_guessed()
	await _shot("3_guessed", 0.6)
	ok(_stat("Drawings guessed") == before + 1, "it counts")
	g.home.go_home()
	await _wait(60)
	g = current_scene
	g.home.play_now(g._load_saved_game)
	await _wait(5)
	ok(g.engine.scores[0] == 1, "Resume: the same scores")
	g.engine.scores[0] = 5
	g._game_over(0)
	await _shot("4_over", 1.0)
	Kit.access_test = 1
	g.extras.pick(1)
	g._set_skin("classic")
	g.home.play_now(func(): g._review_drawing())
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

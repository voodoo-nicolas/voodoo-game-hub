extends SceneTree

## trivia tier perks (2026-12-25): one help that raises no record, Resume, nothing to read while paused, a background for subscribers.
##   python tools/solo_run.py "" res://tools/test_trivia.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/trivia/home_kit.gd")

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
	change_scene_to_file("res://scenes/games/trivia/trivia.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	Kit.access_test = 0
	g.review_play()
	await _wait(4)
	await _shot("2_play", 0.6)
	g.engine.score = 7
	g.home.pause()
	await _wait(5)
	ok(g.play_box.modulate.a == 0.0, "hidden while paused")
	await _shot("2b_pause")
	g.home.resume_play()
	await _wait(3)
	ok(g.play_box.modulate.a == 1.0, "back after the pause")
	ok(g.home.try_help(g._help_fifty), "the help works")
	ok(g.helped and int(g.clean.score) == 7 and Kit.helps_left("trivia") == 0, "one help, the score before it is kept")
	g.engine.score = 50
	var q0: int = g.engine.index
	g.home.go_home()
	await _wait(60)
	g = current_scene
	ok(FileAccess.file_exists(g.SAVE_PATH), "leaving keeps the game")
	await _shot("2c_landing_resume")
	g.home.play_now(g._load_saved_game)
	await _wait(3)
	ok(g.engine.score == 50 and g.helped and int(g.clean.score) == 7, "Resume: same score, help still counted")
	ok(g.engine.index == q0 and g.answering, "the same question")
	g._finish()
	await _shot("3_over", 0.6)
	ok(_stat("Best score") == 7, "the record is the score before the help")
	ok(not FileAccess.file_exists(g.SAVE_PATH), "a finished game leaves no Resume")
	Kit.access_test = 1
	g._on_back(1)
	g._set_skin("classic")
	g.review_play()
	await _shot("4_sunset", 0.8)
	Kit.access_test = 0
	g.look_bg.queue_redraw()
	g._finish()
	g._start_game("mixed")
	ok(g.engine.total() == 10, "Play again keeps the topic")
	g.answer_buttons[0].pressed.emit()
	g._start_game("mixed")
	await _wait(170)
	ok(g.engine.index == 0, "an old answer's timer does not skip a question")
	g._show_topics()
	await _shot("5_topics")
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

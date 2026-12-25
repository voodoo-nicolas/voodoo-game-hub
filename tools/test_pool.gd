extends SceneTree

## Pool tier perks (2026-12-24): no help, a shot left mid-roll is played out, cues for subscribers, wide layout.
##   python tools/solo_run.py "" res://tools/test_pool.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/pool/home_kit.gd")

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

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/pool/pool.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	for b in g.home.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			ok(g.get_global_rect().grow(2.0).encloses((b as Control).get_global_rect()), "Landing row on screen: " + (b as Button).text)
	g.home.play_now(g._new_game.bind(1))
	await _wait(5)
	await _shot("2_play", 1.0)
	for c in [g.shoot_btn, g.power_bar, g.spin_btn, g.nudges[0], g.nudges[1], g.p_labels[1]]:
		ok(g.get_global_rect().encloses((c as Control).get_global_rect()), "on screen: %s" % c)
	ok(g.home.cfg.get("helps", []).is_empty(), "no help in a match")
	g._new_game(-1)
	seed(3)
	g._shoot(Vector2(0.02, -1).normalized(), 0.9, Vector2.ZERO)
	await _wait(12)
	ok(g.engine.moving, "the break is rolling")
	g._save_game()
	var guard := 0
	while g.phase == "roll" and guard < 6000:
		guard += 1
		g._process(0.02)
	var after: Dictionary = {}
	for b in g.engine.balls:
		after[b.n] = [b.in, b.p]
	var turn: int = g.engine.turn
	g._load_saved_game()
	ok(g.phase == "roll" and g.engine.moving, "Resume plays the shot out")
	guard = 0
	while g.phase == "roll" and guard < 6000:
		guard += 1
		g._process(0.02)
	ok(g.phase == "aim" and not g.engine.moving, "and the game goes on after it")
	ok(not g.engine.break_shot, "the break is not given back")
	print("same turn: ", turn == g.engine.turn)
	await _shot("3_after_break", 0.8)
	g.review_spin()
	await _shot("4_spin", 0.8)
	ok(g.get_global_rect().encloses((g.spin_panel.find_child("SpinDone", true, false) as Control).get_global_rect()), "the spin panel's Done is on screen")
	g.spin_panel.visible = false
	g._new_game(1)
	g._game_over({"winner": 0, "foul": false})
	await _shot("5_over", 1.8)
	ok(_stat("Wins") == 1, "a win counts")
	g._new_game(1)
	g.cue_set = 1
	ok(g._cue_look() == g.CUES[0], "free: the plain cue")
	Kit.access_test = 1
	g._on_cue_set(1)
	ok(g._cue_look() == g.CUES[1], "subscriber: the picked cue")
	await _shot("6_ruby", 0.8)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

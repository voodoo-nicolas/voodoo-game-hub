extends SceneTree

## Mini Golf tier perks (2026-12-24): Mulligan (no records on that hole and round), leaving while the ball drops, ball colours, both cards.
##   python tools/solo_run.py "" res://tools/test_mini_golf_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/mini_golf/home_kit.gd")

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

func _hole_out(n: int) -> void:
	g.engine.strokes = n
	g.engine.holed = true
	g.engine.moving = false
	g.phase = "holed"
	g.phase_t = 0.05

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/mini_golf/mini_golf.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	var land = g.home.find_child("Icons", true, false)
	ok(land != null and g.get_global_rect().encloses(land.get_global_rect()), "the Landing's icons are on screen")
	ok(Kit.helps_left("mini_golf") == 1, "free: one Continue")
	g.course = 0
	g.home.play_now(g._new_game.bind(1))
	await _wait(5)
	await _shot("2_play", 1.0)
	ok(g.undo_btn.visible, "the undo button shows in a solo round")
	ok(not g._help_mulligan(), "nothing to take back before the first putt")
	var from: Vector2 = g.engine.ball
	g.mulligan = {"ball": from, "strokes": 0, "hole": 0}
	g.engine.place(from + Vector2(0, -200))
	g.engine.strokes = 1
	g.home.try_help(g._help_mulligan)
	ok(g.engine.ball == from and g.engine.strokes == 0 and g.helped and g.helped_hole == 0, "Mulligan: ball and stroke back")
	ok(Kit.helps_left("mini_golf") == 0, "free: the one help is used")
	_hole_out(1)
	await _shot("3_card", 1.2)
	ok(_stat("Holes in one") == 0 and _stat("Birdies or better") == 0, "no birdie on a hole with a Mulligan")
	g._on_card_button()
	ok(g.pos_in_course == 1, "next hole")
	g.engine.strokes = 1
	g.engine.holed = true
	g.phase = "holed"
	g.phase_t = 1.0
	g._save_game()   # what leaving does while the ball drops
	g._load_saved_game()
	ok(g.pos_in_course == 2 and g.scores[0][1] == 1 and g.helped, "leaving while the ball drops keeps the hole")
	ok(_stat("Birdies or better") == 1, "a clean hole counts its birdie")
	for i in 7:
		_hole_out(2)
		await _wait(12)
		if g.pos_in_course < 8:
			g._on_card_button()
	await _shot("4_over", 1.6)
	ok(g.phase == "over" and _stat("Best round (Front 9)") == 0 and _stat("Rounds played") == 1, "a helped round sets no record")
	ok(g.get_global_rect().encloses(g.card_home.get_global_rect()), "the whole card is on screen")
	g._on_card_button()
	ok(g.started and not g.helped and g.pos_in_course == 0, "Play Again starts a clean round")
	for i in 9:
		_hole_out(2)
		await _wait(12)
		if g.pos_in_course < 8:
			g._on_card_button()
	ok(_stat("Best round (Front 9)") == 18, "a clean round is the record")
	g._new_game(4)
	ok(not g.undo_btn.visible, "no undo when passing the phone")
	await _shot("5_four", 0.8)
	for p in 4:
		_hole_out(2 + p)
		await _wait(12)
	await _shot("6_card_four", 0.8)
	g.review_card_four()
	await _shot("6b_over_four", 0.8)
	for c in [g.card_title, g.card_btn, g.card_home]:
		ok(g.get_global_rect().encloses((c as Control).get_global_rect()), "four-player end card: %s is on screen" % c.name)
	g._new_game(1)
	g.ball_set = 1
	ok(g._ball_color() == Color.WHITE, "free: a white ball")
	Kit.access_test = 1
	g._on_ball_set(1)
	await _shot("7_gold", 0.8)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

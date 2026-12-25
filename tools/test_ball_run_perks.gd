extends SceneTree

## Ball Run tier perks (2026-12-24): one Shield that raises no record, gems and distance kept on leaving, looks free for subscribers.
##   python tools/solo_run.py "" res://tools/test_ball_run_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/ball_run/home_kit.gd")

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
	root.get_tree().set_meta("intro_left_ball_run", Time.get_ticks_msec())   # no film
	change_scene_to_file("res://scenes/games/ball_run/ball_run.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("ball_run") == 1, "free: one Continue")
	g._open_shop()
	await _shot("1b_shop")
	g._buy_ball(1)
	ok(int(g.progress.ball) == 0 and g.shop_note.text != "", "no coins, no ball")
	g.shop_overlay.hide()
	g.home.show_home()
	g.home.play_now(g._start.bind(1))
	await _wait(20)
	for b in [g.help_btn]:
		ok(g.get_global_rect().encloses(b.get_global_rect()), "help on screen")
	await _shot("2_play", 1.0)
	ok(Kit.helps_left("ball_run") == 1, "free: one Shield")
	g._on_help()
	ok(g.shield and Kit.helps_left("ball_run") == 0, "Shield up")
	g._on_help()
	g.engine.dist = 300.0
	g.engine.gems = 7
	g.engine.over = true
	g._on_over()
	await _wait(3)
	ok(not g.shield and g.saved and g.clean_dist >= 299 and g.started, "the Shield saves once and marks the run")
	g.engine.dist = 900.0
	g.home.pause()
	await _wait(5)
	ok(int(g.progress.wallet) == 7, "pausing banks the gems")
	ok(_stat("Best distance") >= 299 and _stat("Best distance") < 320, "records count up to the Shield")
	g._save_game()
	ok(int(g.progress.wallet) == 7, "gems are paid once")
	g.home.resume_play() if g.home.has_method("resume_play") else g.home.play_now(func(): pass)
	paused = false
	g.lives = 1
	g.engine.over = true
	g._on_over()
	await _wait(120)
	ok(g.end_dialog.visible and int(g.progress.wallet) == 7, "run over, nothing paid twice")
	await _shot("3_over")
	for b in g.end_dialog.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text != "":
			ok(g.get_global_rect().grow(2.0).encloses(b.get_global_rect()), "on screen " + b.text)
	g._new_run()
	ok(not g.saved, "a new run is clean")
	g.engine.dist = 420.0
	g.lives = 1
	g.engine.over = true
	g._on_over()
	await _wait(120)
	ok(_stat("Best distance") >= 420, "a clean run counts in full")
	Kit.access_test = 1
	g._open_shop()
	g._buy_ball(12)
	g._buy_fx(1)
	ok(g._worn_ball() == 12 and g._worn_fx() == 1 and int(g.progress.wallet) == 7 and not g.progress.owned.has(str(g.BALLS[12].id)), "subscriber: every look, no coins")
	await _shot("4_shop_sub")
	g.shop_overlay.hide()
	Kit.access_test = 0
	ok(g._worn_ball() == 0 and g._worn_fx() == 0, "subscription over: the first ball again")
	Kit.access_test = 1
	g._new_run()
	await _wait(5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

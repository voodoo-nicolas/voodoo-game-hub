extends SceneTree

## Ball Climb tier perks (2026-12-24): one Continue that raises no record, coins and height kept on leaving, looks free and upgrades 25% off for subscribers.
##   python tools/solo_run.py "" res://tools/test_bouncy_ball.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/bouncy_ball/home_kit.gd")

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
	change_scene_to_file("res://scenes/games/bouncy_ball/bouncy_ball.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("bouncy_ball") == 1, "free: one Continue")
	g._open_shop()
	await _shot("1b_shop")
	g._buy_ball(1)
	ok(g._worn("ball") == 0 and g.shop_note.text != "", "no coins, no ball")
	g.shop_overlay.hide()
	g._open_levels()
	await _shot("1c_levels")
	g.home.show_home()
	# Classic
	g.home.play_now(g._start.bind(1))
	await _shot("2_classic", 1.0)
	g.engine.best_y = 12.0
	g.home.pause()
	await _wait(3)
	ok(_stat("Best height") == 120, "pausing keeps the height")
	g.home.resume_play()
	g.engine.over = true
	g._game_over()
	await _wait(80)
	await _shot("3_over")
	_on(g.end_dialog, "over")
	g._on_continue()
	ok(g.started and g.helped and not g.engine.over and Kit.helps_left("bouncy_ball") == 0, "Continue: a pad catches the ball")
	g.engine.best_y = 40.0
	g.engine.over = true
	g._game_over()
	await _wait(80)
	ok(_stat("Best height") == 120 and _stat("Games played") == 1, "records from before the Continue")
	ok(not g.cont_btn.visible, "once a run")
	# Reloaded
	Kit.access_test = 1
	g._start_reloaded()
	await _shot("4_reloaded", 2.0)
	g.climb.coins = 6
	g.home.pause()
	await _wait(3)
	ok(int(g.progress.wallet) == 6, "pausing banks the coins")
	g.home.resume_play()
	g.climb.hearts = 0
	g.climb.over = true
	g._climb_over(false)
	await _wait(80)
	ok(int(g.progress.wallet) == 6, "not paid twice")
	g._on_continue()
	ok(g.started and g.climb.hearts == 1 and not g.climb.over, "Reloaded: one heart on the last safe ledge")
	g.climb.won = true
	g._climb_over(true)
	await _wait(80)
	ok(int(g.progress.level) == 2 and _stat("Best level (Reloaded)") == 0 and int(g.progress.wallet) == 12, "the next level opens, the record does not move")
	await _shot("5_win")
	_on(g.win_dialog, "win")
	g._next_level()
	ok(g.climb.level == 2 and not g.helped, "on to the next level, clean")
	g._buy_ball(3)
	g._buy_trail(2)
	ok(g._worn("ball") == 3 and g._worn("trail") == 2 and int(g.progress.wallet) == 12 and g.progress.owned.is_empty(), "subscriber: every look")
	ok(g._cost(g.UPGRADES[0], 0) == 23, "subscriber: upgrades 25% off")
	g._open_shop()
	await _shot("6_shop_sub")
	g.shop_overlay.hide()
	Kit.access_test = 0
	ok(g._worn("ball") == 0 and g._worn("trail") == 0 and g._cost(g.UPGRADES[0], 0) == 30, "free again")
	g._new_game()
	await _wait(5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

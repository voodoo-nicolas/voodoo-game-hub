extends SceneTree

## Ball Drop tier perks (2026-12-24): one Continue that raises no record, coins and floors kept on leaving, balls free and upgrades 25% off for subscribers.
##   python tools/solo_run.py "" res://tools/test_tower_drop.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/tower_drop/home_kit.gd")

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

## 2026-12-29: worlds, stars, crystals, The Abyss, trails, the level map; pictures of real play by the rules test's player.
func _new_things() -> void:
	g.home.show_home()
	paused = false
	var Player = load("res://tools/test_tower_drop_rules.gd")
	g.progress["level"] = 34
	g.progress["stars"] = {"31": 3, "32": 2, "33": 1}
	g.progress["wallet"] = 500
	Kit.access_test = 0
	g._buy_trail(2)
	ok(g._worn_trail() == 2 and int(g.progress.wallet) == 460 and g.world.trail_shape == 2, "a trail is bought and worn")
	g._buy_up("magnet")
	ok(g._up("magnet") == 1, "Crystal Magnet")
	var before := int(g.progress.wallet)
	g.home.play_now(g._start_reloaded)
	await _wait(3)
	g.play_level = 33
	g._new_game()
	ok(g.helix.level == 33 and g.helix.world == 3 and g.helix.magnet == 1, "level 33: Jungle Temple")
	g.helix.gems = g.helix.gems_all
	g.helix.won = true
	g.helix.over = true
	g._level_over(true)
	await _wait(80)
	ok(int(g.progress.stars["33"]) == 3 and int(g.progress.wallet) == before + 5 + 33 + 5 + 10, "three stars, two of them new: 10 coins (%d)" % (int(g.progress.wallet) - before))
	await _shot("10_win_stars")
	_on(g.win_dialog, "win")
	g._load_progress()
	ok(int(g.progress.stars["33"]) == 3 and int(g.progress.trail) == 2, "stars and trail are saved")
	g._start_abyss()
	ok(g.mode == "abyss" and g.helix.endless and g.view_box.visible, "The Abyss starts")
	await _play_a_bit(Player, 9.0)
	await _shot("11_abyss", 0.0)
	g.helix.laser = g.helix.y + 1.6
	await _shot("12_abyss_laser", 0.05)
	g.helix.passed = maxi(g.helix.passed, 7)
	for i in 80:   # held on the ball: set only once, a slow frame lets a falling ball drop out from under it
		if g.started:
			g.helix.laser = g.helix.y
		await process_frame
	ok(not g.started and _stat("Best depth (Abyss)") >= 7, "the laser ends it, the depth is kept")
	await _shot("13_abyss_over")
	_on(g.end_dialog, "abyss over")
	for lv in [3, 14, 25, 36, 47, 58, 69, 77]:
		g.play_level = lv
		g.mode = "reloaded"
		g._new_game()
		await _play_a_bit(Player, 2.6)
		await _shot("play_%d" % lv, 0.0)
	for w in 3:
		g._start(1)
		g.engine.depth = w * 50 + 27
		for k in 12:
			g.engine.floors[k] = g.engine._make_floor(20 + k)
		g.engine.room = 1.9 - w * 0.4
		await _wait(12)
		g._slam()
		await _shot("classic_%d" % w, 0.12)
	g.home.show_home()
	await _wait(3)
	g._open_levels()
	await _shot("14_levels")
	var map: Control = g.home.find_children("*", "", true, false).filter(func(n): return n.has_method("world_name"))[0]
	map.turn(-1)
	await _shot("14b_levels", 0.3)
	ok(map.page == 2, "the map turns its page")
	map.turn(-1)
	map.turn(-1)
	await _shot("14c_levels", 0.3)
	var sc: ScrollContainer = map.get_parent().get_parent()
	ok(sc.get_v_scroll_bar().max_value <= sc.size.y + 1.0, "the map does not scroll")
	_on(map, "map")

func _play_a_bit(Player, secs: float) -> void:
	var p = Player.new()
	var t := 0.0
	while t < secs and not g.helix.over:
		g.helix.turn(p.steer(g.helix, 5.0, 0.03))
		g.helix.hearts = 3
		await process_frame
		t += root.get_process_delta_time()
	p.free()

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	root.get_tree().set_meta("intro_left_tower_drop", Time.get_ticks_msec())   # no film
	change_scene_to_file("res://scenes/games/tower_drop/tower_drop.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("tower_drop") == 1, "free: one Continue")
	g._open_shop()
	await _shot("1b_shop")
	g._buy_ball(1)
	ok(g._worn_ball() == 0 and g.shop_note.text != "", "no coins, no ball")
	g.shop_overlay.hide()
	g._open_levels()
	await _shot("1c_levels")
	g.home.show_home()
	# Classic
	g.home.play_now(g._start.bind(1))
	await _shot("2_classic", 1.0)
	g.engine.depth = 12
	g.engine.score = 20
	g.home.pause()
	await _wait(3)
	ok(int(g.progress.wallet) == 2 and _stat("Best floors") == 12, "pausing banks coins and floors")
	g.home.resume_play()
	g.engine.over = true
	g._game_over()
	await _wait(80)
	ok(g.end_dialog.visible and int(g.progress.wallet) == 2, "nothing paid twice")
	await _shot("3_over")
	_on(g.end_dialog, "over")
	g._on_continue()
	ok(g.started and g.helped and not g.engine.over and g.engine.room > 1.0 and Kit.helps_left("tower_drop") == 0, "Continue: same floor, crusher up")
	g.engine.depth = 40
	g.engine.score = 90
	g.engine.over = true
	g._game_over()
	await _wait(80)
	ok(_stat("Best floors") == 12 and _stat("Best score (Normal)") == 20 and _stat("Games played") == 1, "records from before the Continue")
	ok(_stat("Floors dropped") == 40 and int(g.progress.wallet) == 8, "floors and coins counted once")
	ok(not g.cont_btn.visible, "once a run")
	# Reloaded
	Kit.access_test = 1
	g._start_reloaded()
	await _shot("4_reloaded", 1.0)
	g.helix.hearts = 0
	g.helix.over = true
	g._level_over(false)
	await _wait(80)
	g._on_continue()
	ok(g.started and g.helix.hearts == 1 and not g.helix.over, "Reloaded: one heart on the same ring")
	g.helix.won = true
	g.helix.over = true
	g._level_over(true)
	await _wait(80)
	ok(int(g.progress.level) == 2 and _stat("Best level (Reloaded)") == 0, "the next level opens, the record does not move")
	await _shot("5_win")
	_on(g.win_dialog, "win")
	g._again()
	ok(g.helix.level == 2 and not g.helped, "on to the next level, clean")
	var before := int(g.progress.wallet)
	g._buy_ball(7)
	ok(g._worn_ball() == 7 and int(g.progress.wallet) == before and not g.progress.owned.has("gold"), "subscriber: every ball")
	ok(g._cost(g.UPGRADES[0], 0) == 19, "subscriber: upgrades 25% off")
	g._open_shop()
	await _shot("6_shop_sub")
	g.shop_overlay.hide()
	Kit.access_test = 0
	ok(g._worn_ball() == 0 and g._cost(g.UPGRADES[0], 0) == 25, "free again")
	g._new_game()
	await _wait(5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	await _new_things()
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

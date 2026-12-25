extends SceneTree

## Tilt Maze tier perks (2026-12-24): a hinted maze does not count on the board, the shop is free for subscribers, wide layout.
##   python tools/solo_run.py "" res://tools/test_tilt_maze_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/tilt_maze/home_kit.gd")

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

func _inside(c: Control, what: String) -> void:
	ok(g.get_global_rect().grow(2.0).encloses(c.get_global_rect()), "on screen: " + what)

func _clear() -> void:
	g.ready_t = 0.0
	g._on_solved()

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/tilt_maze/tilt_maze.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("tilt_maze") == 1, "free: one Continue")
	for b in g.home.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			_inside(b, "Landing " + (b as Button).text)
	g.home.play_now(g._start_level.bind(1))
	await _wait(5)
	await _shot("2_play", 1.4)
	for c in [g.hint_btn, g.title_label, g.status_label, g.tip_label]:
		_inside(c, str(c))
		ok(c.size.x > 60.0, "wide enough to read: %s" % c)
	g.home.try_help(g._hint_now)
	ok(g.hinted and Kit.helps_left("tilt_maze") == 0, "the free hint is used")
	await _shot("3_hint", 0.6)
	g._save_game()
	g._load_saved_game()
	ok(g.hinted, "resume remembers the hint")
	g._restart()
	ok(g.hinted, "restart does not wash the hint away")
	_clear()
	await _shot("4_solved", 2.6)
	for b in g.end_card.find_children("*", "Button", true, false):
		_inside(b, "card " + (b as Button).text)
	ok(_stat("Mazes cleared") == 0 and g._unlocked(2), "a hinted maze opens the next but does not count")
	g._start_level(2)
	_clear()
	await _wait(5)
	ok(_stat("Mazes cleared") == 1, "a maze without a hint counts")
	await create_timer(2.4).timeout
	g._open_map(false)
	await _shot("5_map", 0.8)
	for b in g.map_layer.find_children("*", "Button", true, false):
		ok((b as Control).get_global_rect().end.x <= g.size.x + 1.0, "level button inside the width")
	g._close_map()
	g._close_end()
	var Shop = g.Shop
	g.progress["coins"] = 120
	ok(not Shop.owns(g.progress, "marble", "ruby") and Shop.pick(g.progress, "marble", "ruby") and Shop.coins(g.progress) == 20, "free: a marble costs its coins")
	g.home.show_home()
	g._open_shop()
	await _shot("6_shop", 0.8)
	Kit.access_test = 1
	ok(Shop.pick(g.progress, "marble", "galaxy") and Shop.coins(g.progress) == 20 and Shop.equipped(g.progress, "marble") == "galaxy", "subscriber: every marble is free")
	g._fill_shop()
	await _shot("7_shop_sub", 0.6)
	Kit.access_test = 0
	ok(Shop.equipped(g.progress, "marble") == "steel" and Shop.owns(g.progress, "marble", "ruby"), "after the subscription: bought marbles stay, the others go")
	g.home.play_now(g._start_level.bind(12))
	await _wait(5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

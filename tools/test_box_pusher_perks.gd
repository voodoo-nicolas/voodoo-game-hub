extends SceneTree

## box_pusher tier perks (2026-12-25): one Skip that counts for nothing, the steps kept on Resume, hidden while paused, a background for subscribers.
##   python tools/solo_run.py "" res://tools/test_box_pusher_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/box_pusher/home_kit.gd")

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
	change_scene_to_file("res://scenes/games/box_pusher/box_pusher.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.unlocked = 6
	g.home.play_now(func(): g._load_level(6))
	await _shot("2_play", 0.8)
	_on(g, "play")
	g.home.pause()
	await _wait(4)
	ok(g.board.modulate.a == 0.0, "hidden while paused")
	await _shot("2b_pause")
	g.home.resume_play()
	await _wait(3)
	ok(g.board.modulate.a == 1.0, "back after the pause")
	for k in 40:
		g._on_move(randi() % 4)
		if g.win_dialog.visible:
			g._load_level(6)
	var at: Array = [g.engine.player, g.engine.moves, g.engine.pushes, g.engine.boxes.keys()]
	at[3].sort()
	g.home.go_home()
	await _wait(60)
	g = current_scene
	await _shot("2d_landing_resume")
	g.home.play_now(g._refresh)
	await _wait(5)
	var now: Array = [g.engine.player, g.engine.moves, g.engine.pushes, g.engine.boxes.keys()]
	now[3].sort()
	ok(g.level == 6 and at == now, "Resume: the same steps")
	var before := _stat("Levels solved")
	ok(g.home.try_help(g._help_skip), "the help works")
	ok(Kit.helps_left("box_pusher") == 0, "one help")
	ok(g.level == 7 and _stat("Levels solved") == before, "skipped: it does not count")
	g._solve_all()
	await _shot("4_solved", 1.2)
	ok(_stat("Levels solved") == before + 1, "solved: it counts")
	Kit.access_test = 1
	g.extras.pick(1)
	g._set_skin("classic")
	g.home.play_now(func(): g._load_level(4))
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

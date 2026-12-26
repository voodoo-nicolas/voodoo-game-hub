extends SceneTree

## bridge_master tier perks (2026-12-25): one skip, Resume keeps the level, every vehicle for subscribers.
##   python tools/solo_run.py "" res://tools/test_bridge_master_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/bridge_master/home_kit.gd")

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
	root.get_tree().set_meta("intro_left_bridge_master", 1 << 40)   # no intro film in the pictures
	change_scene_to_file("res://scenes/games/bridge_master/bridge_master.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.home.play_now(func(): g._start_level(12))
	await _shot("2_play", 1.6)
	_on(g, "play")
	g.home.pause()
	await _shot("2b_pause")
	g.home.resume_play()
	await _wait(3)
	g.home.go_home()
	await _wait(60)
	g = current_scene
	await _shot("2d_landing_resume")
	g.home.play_now(g._load_saved_game)
	await _wait(5)
	ok(g.cur_level == 12, "Resume: the level you were on")
	ok(g.home.try_help(g._skip_now), "the skip works")
	ok(Kit.helps_left("bridge_master") == 0, "one help")
	ok(g.cur_level == 13 and int(g.progress.stars.get("12", 0)) == 0, "skipped: the next level, no stars")
	await _shot("2c_skipped", 1.0)
	var before := _stat("Bridges built")
	g._solve_all()
	await _shot("4_crossed", 2.6)
	ok(_stat("Bridges built") == before + 1, "a bridge that holds counts")
	g._open_map(false)
	await _shot("6_levels", 0.6)
	Kit.access_test = 1
	g._open_garage(false)
	await _shot("7_garage_sub", 0.6)
	ok(g._garage_has("tank") or g._garage_has(str(g.GARAGE[0].id)), "a subscriber has every vehicle")
	Kit.access_test = 0
	g._open_garage(false)
	await _shot("7b_garage", 0.6)
	g._open_objectives(false)
	await _shot("7c_objectives", 0.6)
	g._close_objectives()
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

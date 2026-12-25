extends SceneTree

## City Defense tier perks (2026-12-24): Continue once a game (Classic Mode) or mission (RELOADED), records stay as they
## were, Resume keeps "helped", burst colours for subscribers.
##   python tools/solo_run.py "" res://tools/test_city_defense.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/city_defense/home_kit.gd")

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

func _main(d: Control) -> Button:
	return d.find_child("Main", true, false)

## Nobody defends: the wave runs until the last city falls.
func _fall() -> void:
	for c in g.engine.cities:
		c.alive = false
	g.engine.enemies = []
	g.engine.to_launch = 0
	g.engine.shots = []
	g.engine.blasts = []
	await _wait(5)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/city_defense/city_defense.tscn")
	await _wait(25)
	g = current_scene
	await _shot("1_landing")
	ok(Kit.helps_left("city_defense") == 1, "free: one Continue")
	# RELOADED
	g.home.play_now(g._start_reloaded.bind(0))
	await _wait(10)
	var e = g.rl.engine
	ok(e.slots.any(func(s): return s.kind == "cannon"), "mission 1 starts with a cannon")
	e.go()
	for i in 60:
		e.fire(Vector2(e.size.x * 0.5, e.size.y * 0.3))
		await process_frame
	await _shot("2_reloaded", 0.5)
	e.earned = 500
	e.integrity = 0
	await _wait(5)
	ok(g.rl.result_done and _stat("Missions lost (Reloaded)") == 1, "RELOADED: the mission is lost")
	await _shot("3_lost", 1.5)
	_main(g.rl.end_dialog).pressed.emit()
	await _wait(5)
	ok(e.helped and e.integrity == 50 and e.can_play() and not g.rl.result_done, "RELOADED Continue: half strength, on it goes")
	ok(Kit.helps_left("city_defense") == 0, "the help is used")
	var kept: Dictionary = g._read_save()
	ok(bool(kept.get("rl", {}).get("helped", false)), "the save knows about the Continue")
	await _shot("4_continued", 0.3)
	e.integrity = 0
	await _wait(5)
	ok(g.rl.result_done and _stat("Missions lost (Reloaded)") == 1, "the second fall is the same mission")
	await _shot("5_lost_again", 1.5)
	g.rl.start(0)
	ok(not e.helped, "a retry starts clean")
	e.revive()
	g.rl._mission_won(80)
	ok(_stat("Best Reloaded score") == 0 and _stat("Missions cleared (Reloaded)") == 1, "won with a Continue: the next mission opens, no record")
	await _shot("6_won_helped", 1.5)
	g.rl._close_end()
	g.rl.start(0)
	e.integrity = 0
	await _wait(5)
	await _shot("7_no_help_left", 1.5)
	# Classic Mode, with the subscriber's helps
	Kit.access_test = 1
	g._new_classic()
	g._on_burst(1)
	ok(g.rl.burst == g.BURSTS[1][1], "subscriber: violet bursts")
	await _wait(5)
	g.break_left = 0.0
	for i in 40:
		g.engine.fire(Vector2(g.engine.size.x * (0.2 + 0.015 * i), g.engine.size.y * 0.4))
		await _wait(2)
	await _shot("8_classic", 0.4)
	g.engine.score = 3000
	await _fall()
	ok(not g.started and _stat("Best score") == 3000 and _stat("Games played") == 1, "Classic: the record counts")
	_main(g.end_dialog).pressed.emit()
	await _wait(3)
	ok(g.helped and g.started and g.engine.cities_left() == 3 and g.engine.wave == 1, "Classic Continue: three cities, same wave")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.engine.cities_left() == 3, "resume keeps it")
	g.engine.score = 9000
	await _fall()
	ok(_stat("Best score") == 3000 and _stat("Games played") == 1, "a Continue changes no record")
	await _shot("9_classic_helped", 1.5)
	Kit.access_test = 0
	g._new_classic()
	g.home.pause()
	await _shot("a_pause")
	g.home._show_options()
	await _shot("b_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

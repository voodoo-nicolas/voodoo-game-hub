extends SceneTree

## Stack Tower tier perks (2026-12-24): real drops, Continue once a game (records stay as they were), Resume,
## slab colours for subscribers, both looks.
##   python tools/solo_run.py "" res://tools/test_stack_tower.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/stack_tower/home_kit.gd")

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

## Drops `n` slabs, `off` units beside the edge of the tower.
func _drops(n: int, off: float) -> void:
	for i in n:
		g.engine.cur_x = g.engine.layers[-1][0] + (off if i % 2 == 0 else -off)
		g._drop()
		await _wait(2)

func _miss() -> void:
	g.engine.cur_x = g.engine.layers[-1][0] + g.engine.layers[-1][1] + 5.0
	g._drop()
	await _wait(2)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/stack_tower/stack_tower.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("stack_tower") == 1, "free: one Continue")
	g.home.play_now(g._new_game)
	await _wait(5)
	await _drops(9, 7.0)
	await _drops(2, 0.5)
	ok(g.engine.score == 11 and g.engine.streak == 2, "eleven slabs, two perfect")
	await _shot("2_play", 0.1)
	g._save_game()
	var layers: Array = g.engine.layers.duplicate(true)
	g._load_saved_game()
	ok(g.engine.score == 11 and g.engine.layers.size() == layers.size(), "resume: the same tower")
	await _miss()
	ok(not g.started and _stat("Best score") == 11 and _stat("Games played") == 1, "a miss: the record counts")
	await _shot("3_over", 2.4)
	g._on_over_main()
	await _wait(2)
	ok(g.helped and g.started and g.engine.layers[-1][1] >= 40.0, "Continue: the top is wide again")
	await _shot("3b_continued", 0.2)
	await _drops(5, 3.0)
	await _miss()
	ok(g.engine.score == 16 and _stat("Best score") == 11 and _stat("Games played") == 1, "a Continue changes no record")
	ok(not g._may_continue(), "only once a game")
	await _shot("4_over_helped", 2.4)
	g._new_game()
	await _miss()
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._new_game()
	g.slab_set = 1
	ok(g._slab_col(3) == g._hue(3), "free: the usual colours")
	Kit.access_test = 1
	ok(g._slab_col(3) != g._hue(3) and Kit.helps_left("stack_tower") == 4, "subscriber: sunset, five a day (one is used)")
	g._on_slab_set(1)
	await _drops(14, 2.0)
	await _shot("6_sunset", 0.6)
	g._on_slab_set(2)
	await _shot("7_ice", 0.1)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

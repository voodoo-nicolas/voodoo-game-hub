extends SceneTree

## Memory Lights tier perks (2026-12-24): levels answered through the pads, Continue once a game (records stay as they
## were), Resume, pad colours for subscribers, both looks.
##   python tools/solo_run.py "" res://tools/test_simon.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/simon/home_kit.gd")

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

func _ready_for_taps() -> void:
	var t := 0.0
	while not g.accepting_input and t < 30.0:
		await create_timer(0.05).timeout
		t += 0.05

## Answers `n` levels correctly.
func _levels(n: int) -> void:
	for k in n:
		await _ready_for_taps()
		for v in g.engine.sequence.duplicate():
			g._on_pad_pressed(v)
			await create_timer(0.05).timeout

func _wrong() -> void:
	await _ready_for_taps()
	g._on_pad_pressed((int(g.engine.sequence[0]) + 1) % 4)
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
	change_scene_to_file("res://scenes/games/simon/simon.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("simon") == 1, "free: one Continue")
	g.home.play_now(g._start_game)
	await _shot("2_light", 0.15)
	await _levels(2)
	ok(g.best_level == 2 and g.engine.sequence.size() >= 2, "two levels repeated: best level 2")
	await _ready_for_taps()
	await _shot("2_play", 0.3)
	ok(g.engine.level == 3, "level 3 on")
	# leave and come back
	g._save_game()
	var seq: Array = g.engine.sequence.duplicate()
	g.engine.reset()
	g._load_saved_game()
	ok(g.engine.sequence == seq and g.engine.level == 3, "resume: same lights, same level")
	await _wrong()
	ok(g.engine.game_over and _stat("Best level") == 2 and _stat("Games played") == 1, "a mistake ends it: the record counts")
	await _shot("3_over", 1.8)
	g._on_over_main()
	await _wait(3)
	ok(g.helped and not g.engine.game_over and g.engine.sequence == seq, "Continue: the same lights again")
	await _levels(2)
	await _ready_for_taps()
	ok(g.engine.level == 5, "play goes on")
	ok(g.best_level == 2, "a Continue changes no best level")
	await _wrong()
	ok(_stat("Best level") == 2 and _stat("Games played") == 1, "nor any other record")
	ok(not g._may_continue(), "only once a game")
	await _shot("4_over_helped", 1.8)
	g._start_game()
	await _wrong()
	g._on_over_second()
	await _shot("5_no_help_left", 1.8)
	g._start_game()
	g.pad_set = 1
	ok(g._colors() == g.PAD_COLORS, "free: the usual colours")
	Kit.access_test = 1
	ok(g._colors() != g.PAD_COLORS and Kit.helps_left("simon") == 4, "subscriber: candy pads, five a day (one is used)")
	g._on_pad_set(1)
	await _shot("6_candy")
	g._on_pad_set(2)
	g._set_lit(3, true)
	await _shot("7_jewels", 0.1)
	g._set_lit(3, false)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

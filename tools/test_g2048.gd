extends SceneTree

## 2048 tier perks (2026-12-24): undo 1 / 5, a run with an undo keeps the score from before it, tile colours
## for subscribers, save and resume.
##   python tools/solo_run.py "" res://tools/test_g2048.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/g2048/home_kit.gd")
const FULL := [[2, 4, 2, 4], [4, 2, 4, 2], [2, 4, 2, 4], [4, 2, 8, 8]]   # one merge left (the bottom right pair)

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

func _shot(n: String) -> void:
	await create_timer(0.7).timeout
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _stat(k: String) -> int:
	return int(g.info.get_stat(k))

func _over(score: int) -> void:
	g.engine.score = score
	g.game_active = true
	g._show_end("Game Over", false)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	if "es" in args:
		TranslationServer.set_locale("es")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/g2048/g2048.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	g.home.start_mode(g.home.cfg.modes[0])
	await _wait(5)
	ok(Kit.helps_left("g2048") == 1, "free: one undo")
	g.engine.grid = FULL.duplicate(true)
	g.engine.score = 900
	g._render()
	await _shot("2_play")
	# an undo in the middle of a run
	g.undo_state = {}
	g._try_move("left")
	ok(not g.undo_state.is_empty(), "a move can be taken back")
	var s1: int = g.engine.score
	ok(g._help_undo() and g.helped_at == s1 and g.engine.score == 900, "undo: back to the old board, the run is marked")
	g._save_game()
	g._start_new_game()
	ok(g.helped_at == -1, "a new run is clean")
	ok(g._load_saved_game() and g.helped_at == s1, "resume keeps the mark")
	_over(9000)
	ok(_stat("Best score") == s1 and _stat("Games played") == 1, "an undone run counts with its score before the undo (%d)" % _stat("Best score"))
	await _shot("3_over_undo")
	g._start_new_game()
	# a plain run
	g._try_move("left")
	g._try_move("up")
	_over(5000)
	ok(_stat("Best score") == 5000 and _stat("Games played") == 2, "a plain run sets the record")
	await _shot("4_over")
	ok(g._help_undo() and g.game_active, "undo after Game Over plays on")
	_over(8000)
	ok(_stat("Best score") == 5000 and _stat("Games played") == 2, "playing on after it changes no record and counts once")
	g._start_new_game()
	g.engine.grid = [[2048, 1024, 512, 256], [16, 32, 64, 128], [8, 4, 2, 0], [0, 0, 0, 0]]
	g._render()
	await _shot("5_tiles")
	g._show_end(g.tr("You reached 2048!"), true)
	await _shot("6_reached")
	g.end_dialog.visible = false
	# tile colours
	g.tile_set = "ocean"
	ok(g._tiles_now() == g.CLASSIC_TILES, "free: the usual colours")
	Kit.access_test = 1
	ok(g._tiles_now() == g.TILE_SETS.ocean and Kit.helps_left("g2048") == 5, "subscriber: the sea colours, five undos")
	g._render()
	await _shot("7_sea")
	g._on_tile_set(2)
	await _shot("8_candy")
	Kit.access_test = 0
	g._render()
	g.home.pause()
	await _shot("9_pause")
	g.home._show_options() if g.home.has_method("_show_options") else null
	await _shot("a_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

extends SceneTree

## Chess tier perks (2026-12-24): hint 1 / 5, a game with a hint counts for nothing, every board and piece
## set while subscribed (and only what was bought afterwards).
##   python tools/solo_run.py "" res://tools/test_chess_perks.gd <out_dir> [look es big skull] --timeout 200
## "look" = pictures of the screens only. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/chess/home_kit.gd")
const E = preload("res://scripts/games/chess/chess_engine.gd")
const MATE := "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1"   # Ra8 is mate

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

func _mate() -> void:
	var a := E.square_from_name("a1")
	g._on_square_pressed(a.x, a.y)
	var b := E.square_from_name("a8")
	g._on_square_pressed(b.x, b.y)
	await _wait(3)

func _wins() -> int:
	return int(g.info.stats.get("Wins", 0))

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
	change_scene_to_file("res://scenes/games/chess/chess.tscn")
	await _wait(25)
	g = current_scene
	if "look" in args:
		await _look(args)
	else:
		await _perks()
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)

func _perks() -> void:
	ok(Kit.helps_left("chess") == 1, "free: one help")
	g._begin_fen(MATE, 0)
	await _wait(5)
	var w := _wins()
	var r: int = g.progress.rating()
	var p: int = g.progress.points()
	await _mate()
	ok(g.engine.game_over and _wins() == w + 1 and g.progress.rating() != r and g.progress.points() > p, "a plain win counts")
	g._begin_fen(MATE, 0)
	await _wait(5)
	ok(not g.helped, "a new game starts without a hint")
	ok(g._help_move() and g.helped, "the hint plays a move and marks the game")
	g._begin_fen(MATE, 0)
	await _wait(5)
	g.helped = true
	w = _wins()
	r = g.progress.rating()
	p = g.progress.points()
	await _mate()
	ok(g.engine.game_over and _wins() == w and g.progress.rating() == r and g.progress.points() == p, "a win with a hint counts for nothing")
	await _shot("p1_result_hint")
	g.result_dialog.visible = false
	# looks
	g.progress.data.owned = ["board:wood", "pieces:staunton", "board:ocean"]
	g.progress.data.points = 0
	ok(not g.progress.buy("board", "gothic") and g.progress.board_id() != "gothic", "free: a dear board stays locked")
	Kit.access_test = 1
	ok(Kit.helps_left("chess") == 5, "subscriber: five helps")
	ok(g.progress.buy("board", "gothic") and g.progress.board_id() == "gothic" and g.progress.points() == 0, "subscriber: every board, no points spent")
	ok(g.progress.buy("pieces", "glass") and g.progress.pieces_id() == "glass", "subscriber: every piece set")
	ok(not g.progress.owns("board", "gothic"), "a borrowed board is not written down as bought")
	Kit.access_test = 0
	ok(g.progress.board_id() == "wood" and g.progress.pieces_id() == "staunton", "the subscription over: back to the free ones")
	ok(g.progress.buy("board", "ocean") and g.progress.board_id() == "ocean", "what was bought stays")

func _look(args: Array) -> void:
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("01_landing")
	var i := 2
	for s in ["modes", "level", "clock", "friends", "learn"]:
		g.home.go_screen(s)
		await _shot("%02d_%s" % [i, s])
		i += 1
	for e in [["shop", g._open_shop], ["puzzles", g._open_puzzles], ["lessons", g._open_lessons], ["ongoing", g._open_ongoing]]:
		e[1].call()
		await _shot("%02d_%s" % [i, e[0]])
		g.home._close_overlays()
		i += 1
	g.home.start_mode({"action": g._new_vs_cpu.bind(0)})
	await create_timer(1.5).timeout
	await _shot("%02d_play" % i)
	g.home.pause()
	await _shot("%02d_pause" % (i + 1))
	g.home.resume_play()
	g._on_resign()
	await _shot("%02d_ask" % (i + 2))
	g._do_resign()
	await create_timer(4.0).timeout
	await _shot("%02d_result" % (i + 3))

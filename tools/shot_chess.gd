extends SceneTree

## Chess on the board, for looking at (2026-12-31): a same-phone game with pieces lost on both sides, a king in
## check, a picked piece, every shop board and piece set, the Skull look.
##   python tools/solo_run.py "" res://tools/shot_chess.gd <out_dir> [big es sets] --size 720x1280 --timeout 120

const E = preload("res://scripts/games/chess/chess_engine.gd")
const LOST := "r2q1rk1/pp3ppp/2n1bn2/3p4/1b1P4/2N1B3/PP3PPP/R2QKBNR w KQ - 0 1"
const FEW := "3r2k1/5pp1/7p/8/8/2n5/5PPP/4R1K1 w - - 0 1"

var out := ""
var g: Control

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func _shot(n: String) -> void:
	await create_timer(0.4).timeout
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _tap(sq: String) -> void:
	var s := E.square_from_name(sq)
	g._on_square_pressed(s.x, s.y)

## Same phone: each strip holds its own side's lost pieces, in that side's colour, shown on screen.
func _check_lost(what: String) -> void:
	for i in 2:
		var side: int = -g._bottom_side() if i == 0 else g._bottom_side()
		var row = g.strips[i].captured
		if row.types != g.engine.lost_pieces(side) or row.white != (side == E.WHITE) or not row.is_visible_in_tree() or row.size.x < 200:
			print("SOLO FAIL: ", what, " strip ", i, " ", row.types, row.size)
		else:
			print("SOLO ok ", what, " strip ", i, ": ", row.types.size(), " pieces, row ", row.size)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	for i in 3:
		await process_frame
	if "es" in args:
		TranslationServer.set_locale("es")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	change_scene_to_file("res://scenes/games/chess/chess.tscn")
	for i in 25:
		await process_frame
	g = current_scene
	g.home.start_mode({"action": g._new_two_player})
	await create_timer(1.2).timeout
	await _shot("1_start")
	g._begin_fen(LOST, -1)
	g.mode = "local"
	g._render()
	_tap("f1")
	await _shot("2_lost")
	_check_lost("2_lost")
	g._begin_fen(FEW, -1)
	g.mode = "local"
	g._render()
	await _shot("3_most_lost")
	_check_lost("3_most_lost")
	_tap("e1")
	_tap("e8")
	await _shot("4_check")
	if "sets" in args:
		g._begin_fen(LOST, -1)
		g.mode = "local"
		for i in g.ChessStyles.BOARDS.size():
			g.progress.data.board = g.ChessStyles.BOARDS[i].id
			g.progress.data.owned.append("board:" + g.ChessStyles.BOARDS[i].id)
			var p: Dictionary = g.ChessStyles.PIECES[i % g.ChessStyles.PIECES.size()]
			g.progress.data.pieces = p.id
			g.progress.data.owned.append("pieces:" + p.id)
			g._render()
			await _shot("5_%s_%s" % [g.progress.board_id(), g.progress.pieces_id()])
	g._set_skin("voodoo")
	await _shot("6_skull")
	print("SOLO OK")
	quit()

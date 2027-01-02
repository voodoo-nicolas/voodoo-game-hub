extends SceneTree
## Chess 3D without a window. Parts can run side by side: -- world <seed>   |   -- flat <seed>   |   -- rules [full]   |   -- match   |   -- lessons   |   -- game
##   sets:  the basic set's folder is sound; made-up sets that leave things out get them from the basic set; a set
##          with a broken folder is told so; whole random games with another set on the board; only the set in use
##          is kept in memory
##   lessons: every lesson board and 400 days of Daily Lessons: a legal set-up, the hint solves it, the par is the
##          fewest moves; each one is then played through a match, as the screen does; points and the shop
##   flat:  the same for the 2D view, which keeps its own copy of the position and changes it only from a move's
##          events: after every move of whole random games it holds exactly the engine's position
##   world: whole random games through the 3D view: after every move the figures stand exactly where the engine's
##          pieces stand, nothing is left over, also when the move is cut short; plus castling, en passant, promotion
##   rules: the rules are right: perft counts on the six standard positions (about 40 s; `full` = all 20 counts,
##          about 2.5 min), every kind of draw, the special moves, the computer's promotions
##   match: the events of a game (chess_3d_match.gd), take-back, clocks, resign, save and load
##   rules, match and world also run from a small copy without import or lock: tools/chess_3d_copy.py
##   game:  the real scene: a game against the computer, undo, save and resume, checkmate (throwaway APPDATA!)
const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
const World = preload("res://scripts/games/chess_3d/chess_3d_world.gd")
const Match = preload("res://scripts/games/chess_3d/chess_3d_match.gd")
const Flat = preload("res://scripts/games/chess_3d/chess_3d_flat.gd")
const Lessons = preload("res://scripts/games/chess_3d/chess_3d_lessons.gd")
const Sets = preload("res://scripts/games/chess_3d/chess_3d_sets.gd")
const Progress = preload("res://scripts/games/chess_3d/chess_3d_progress.gd")
var bad := 0
var done := 0

func _initialize() -> void:
	_run()

var _trace := OS.has_environment("CHESS_TEST_TRACE")

func check(ok: bool, what: String) -> void:
	if _trace:                     # CHESS_TEST_TRACE=1: every check is printed, to find where a crash comes
		print("  . ", what)
	done += 1
	if not ok:
		bad += 1
		print("FAIL ", what)

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	match a[0] if a.size() > 0 else "world":
		"world": await _world(int(a[1]) if a.size() > 1 else 1, a[2] if a.size() > 2 else "")
		"flat": await _flat(int(a[1]) if a.size() > 1 else 1)
		"lessons": _lessons()
		"sets": await _sets(int(a[1]) if a.size() > 1 else 1)
		"rules": _rules(a.size() > 1 and a[1] == "full")
		"match": _match()
		"game": await _game()
		"levels": await _levels(int(a[1]) if a.size() > 1 else 1, int(a[2]) if a.size() > 2 else 0)
		"ends": await _ends()
	print("TEST %s: %d checks, %d failed" % [a, done, bad])
	quit(1 if bad > 0 else 0)

## Every position reachable in `depth` half-moves, a promotion counted once per piece: the standard count.
func perft(e: E, side: int, depth: int) -> int:
	if depth == 0:
		return 1
	var n := 0
	for r in 8:
		for c in 8:
			if e.owner_of(e.board[r][c]) != side:
				continue
			var from := Vector2i(r, c)
			for m in e._pseudo_legal_moves_for(r, c):
				for k in ([E.QUEEN, E.ROOK, E.BISHOP, E.KNIGHT] if m.promotes else [E.QUEEN]):
					var rec: Dictionary = e._make_move_raw(from, m, k)
					if not e.is_in_check(side):
						n += perft(e, -side, depth - 1)
					e._unmake_move_raw(rec)
	return n

## The published perft numbers (chessprogramming.org "Perft Results"), positions 1 to 6.
const PERFT := [
	["start", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", [20, 400, 8902, 197281], 3],
	["kiwipete", "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", [48, 2039, 97862], 2],
	["position 3", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", [14, 191, 2812, 43238], 4],
	["position 4", "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", [6, 264, 9467], 3],
	["position 5", "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", [44, 1486, 62379], 2],
	["position 6", "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", [46, 2079, 89890], 2],
]

func at(fen: String) -> E:
	var e := E.new()
	e.load_fen(fen)
	return e

func go(e: E, list: Array) -> Dictionary:
	var r := {}
	for u in list:
		var m := E.parse_uci(u)
		r = e.move(m.from, m.to, m.promo if m.promo > 0 else E.QUEEN)
	return r

func _rules(full: bool) -> void:
	for p in PERFT:
		var e := at(p[1])
		for d in (p[2].size() if full else int(p[3])):
			var n := perft(e, e.current_player, d + 1)
			check(n == p[2][d], "perft %s depth %d: %d, should be %d" % [p[0], d + 1, n, p[2][d]])
	# the ends of a game
	var e := E.new()
	e.reset()
	go(e, ["f2f3", "e7e5", "g2g4", "d8h4"])
	check(e.game_over and e.result_reason == "checkmate" and e.winner == E.BLACK, "fool's mate")
	e = at("7k/8/6K1/8/8/8/8/5Q2 w - - 0 1")
	go(e, ["f1f7"])
	check(e.game_over and e.result_reason == "stalemate" and e.winner == 0, "stalemate")
	e = E.new()
	e.reset()
	go(e, ["g1f3", "g8f6", "f3g1", "f6g8", "g1f3", "g8f6", "f3g1"])
	check(not e.game_over, "no draw before the third time")
	go(e, ["f6g8"])
	check(e.game_over and e.result_reason == "draw_repetition", "the same position three times")
	# a double step nobody can take does not make a new position: the one after 1.a4 counts as the first time
	e = E.new()
	e.reset()
	go(e, ["a2a4", "g8f6", "g1f3", "f6g8", "f3g1"])
	check(not e.game_over, "after 1.a4 and the knights out and back: twice")
	go(e, ["g8f6", "g1f3", "f6g8", "f3g1"])
	check(e.game_over and e.result_reason == "draw_repetition", "and once more: the third time, counted from 1.a4")
	e = at("4k3/8/8/8/1p6/8/P7/4K1Nn w - - 0 1")
	go(e, ["a2a4"])        # Black's b4 pawn may take on a3: a different position from the same one without that right
	var with_right := e.position_key()
	go(e, ["h1g3", "g1h3", "g3h1", "h3g1"])
	check(e.position_key() != with_right, "a real en-passant right makes a different position")
	e = at("4k3/8/8/8/8/8/P7/4K1Nn w - - 0 1")
	go(e, ["a2a4"])        # nobody can take on a3
	var no_right := e.position_key()
	go(e, ["h1g3", "g1h3", "g3h1", "h3g1"])
	check(e.position_key() == no_right, "a double step nobody can take is the same position again")
	e = at("8/8/4k3/8/8/4K3/8/R7 w - - 98 60")
	go(e, ["a1a2"])
	check(not e.game_over, "99 half-moves: no draw yet")
	go(e, ["e6e7"])
	check(e.game_over and e.result_reason == "draw_50move", "50 moves without a capture or a pawn move")
	e = at("8/8/4k3/8/8/8/1r2K3/B7 w - - 0 1")
	go(e, ["a1b2"])
	check(e.game_over and e.result_reason == "draw_insufficient_material", "king and bishop against king")
	for f in [["8/8/4k3/8/8/4K3/8/N6n w - - 0 1", true, "knight each"], ["8/8/4k3/8/8/4K3/8/NN6 w - - 0 1", true, "two knights"],
			["8/8/4k3/8/8/4K3/8/BN6 w - - 0 1", false, "bishop and knight"], ["8/8/4k3/8/8/4K3/8/B1B5 w - - 0 1", true, "bishops on one colour"],
			["8/8/4k3/8/8/4K3/8/BB6 w - - 0 1", false, "bishops on both colours"], ["8/8/4k3/8/8/4K3/P7/8 w - - 0 1", false, "a pawn"],
			["8/8/4k3/8/8/4K3/8/R7 w - - 0 1", false, "a rook"]]:
		check(at(f[0])._is_insufficient_material() == f[1], "enough to mate, %s: draw %s" % [f[2], f[1]])
	e = at("8/8/4k3/8/8/4K3/8/R7 w - - 0 1")
	e.flag_fall(E.BLACK)
	check(e.winner == E.WHITE and e.result_reason == "timeout", "out of time against a rook: lost")
	e = at("8/8/4k3/8/8/4K3/8/N7 w - - 0 1")
	e.flag_fall(E.BLACK)
	check(e.winner == 0 and e.result_reason == "draw_timeout", "out of time against a lone knight: a draw")
	# the special moves
	e = at("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
	check(go(e, ["e1g1"]).is_castle and e.board[7][5] == E.ROOK and e.board[7][6] == E.KING, "castling short")
	check(go(e, ["e8c8"]).is_castle and e.board[0][3] == -E.ROOK and e.board[0][2] == -E.KING, "castling long")
	for f in [["r3k2r/8/8/8/8/8/8/R3K1NR w KQkq - 0 1", "e1g1", "a piece in the way"], ["4k3/8/8/8/8/8/8/R3K2r w Q - 0 1", "e1c1", "out of check"],
			["3rk3/8/8/8/8/8/8/R3K3 w Q - 0 1", "e1c1", "through an attacked square"], ["2r1k3/8/8/8/8/8/8/R3K3 w Q - 0 1", "e1c1", "into check"],
			["4k3/8/8/8/8/8/8/R3K3 w - - 0 1", "e1c1", "without the right"]]:
		check(not go(at(f[0]), [f[1]]).valid, "no castling " + f[2])
	check(go(at("1r2k3/8/8/8/8/8/8/R3K3 w Q - 0 1"), ["e1c1"]).valid, "castling long while b1 is attacked")
	e = at("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
	check(go(e, ["e5d6"]).is_en_passant and e.board[3][3] == 0, "en passant takes the pawn beside it")
	e = at("4k3/8/8/3pP3/8/8/8/4K3 w - - 0 1")
	check(not go(e, ["e5d6"]).valid, "no en passant a move late")
	e = at("8/8/8/KPp4r/8/8/8/4k3 w - c6 0 1")
	check(not go(e, ["b5c6"]).valid, "no en passant that opens the king to a rook")
	for k in [[E.QUEEN, "q"], [E.ROOK, "r"], [E.BISHOP, "b"], [E.KNIGHT, "n"]]:
		e = at("8/P7/8/8/8/8/k6K/8 w - - 0 1")
		check(go(e, ["a7a8" + k[1]]).promotes and e.board[0][0] == k[0], "a pawn becomes piece %d" % k[0])
	# a game as text, out and back in (parse_pgn makes an engine of its own: it must be Chess 3D's)
	var game_text := E.make_pgn({"White": "A", "Black": "B"}, ["e4", "e5", "Qh5", "Nc6", "Bc4", "Nf6", "Qxf7#"], "1-0")
	var back: Dictionary = E.parse_pgn(game_text)
	check(not back.is_empty() and back.ucis == ["e2e4", "e7e5", "d1h5", "b8c6", "f1c4", "g8f6", "h5f7"] and back.result == "1-0" and str(back.error) == "",
		"a PGN is written and read back")
	back = E.parse_pgn("[FEN \"4k3/8/8/8/8/8/4P3/4K3 w - - 0 1\"]\n\n1. e4 Kd7 2. e5 *")
	check(not back.is_empty() and back.ucis.size() == 3 and back.fen.begins_with("4k3"), "and one from a set-up position")
	# the computer
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	e = at("7b/5Ppk/6pp/8/2B5/8/8/7K w - - 0 1")      # f8=N is mate, f8=Q is not
	var mv: Dictionary = e.clone().cpu_move(2, rng)
	check(int(mv.get("promo", 0)) == E.KNIGHT and E.square_name(mv.to) == "f8", "the computer takes a knight when that is mate: %s" % [mv])
	e = at("8/P7/8/8/8/8/k6K/8 w - - 0 1")
	mv = e.clone().cpu_move(2, rng)
	check(int(mv.get("promo", 0)) == E.QUEEN, "and a queen otherwise: %s" % [mv])
	for lv in 3:
		e = E.new()
		e.reset()
		for n in 12:
			if e.game_over:
				break
			mv = e.clone().cpu_move(lv, rng)
			check(not mv.is_empty() and e.move(mv.from, mv.to, int(mv.promo)).valid, "level %d: the computer's move %d is legal" % [lv, n])

# ---------- the match: events, take-back, clocks, save ----------

var _seen: Array = []
func _note(ev, kind: String) -> void:
	_seen.append(kind if not ev is Dictionary else str(ev.type))

func listen(m: Match) -> void:
	_seen = []
	for s in ["moved", "captured", "castled", "promoted", "checked", "mated", "drawn"]:
		m.connect(s, _note.bind(s))
	m.turn.connect(func(_t): _seen.append("turn"))
	m.ended.connect(func(w, why): _seen.append("ended %d %s" % [w, why]))
	m.rewound.connect(func(): _seen.append("rewound"))

func _match() -> void:
	var m := Match.new()
	listen(m)
	m.start({"mode": "local"})
	check(_seen == ["rewound"] and m.human_to_move() and not m.computer_to_move(), "a new game on one phone")
	_seen = []
	var t: Dictionary = m.play_uci("e2e4")
	check(_seen == ["move", "turn"] and t.san == "e4" and t.ply == 1 and t.side == E.WHITE, "a plain move: %s" % [_seen])
	check(m.play_uci("e2e4").is_empty() and m.ucis.size() == 1, "a move that is not legal changes nothing")
	m.play_uci("d7d5")
	_seen = []
	t = m.play_uci("e4d5")
	var cap := Match.event_of(t, "capture")
	check(_seen == ["move", "capture", "turn"] and cap.attacker == E.PAWN and cap.victim == -E.PAWN and cap.square == E.square_from_name("d5"),
		"a capture names attacker and victim: %s" % [_seen])
	m.start({"mode": "local", "fen": "r3k2r/8/8/3pP3/8/8/8/R3K2R w KQkq d6 0 1"})
	t = m.play_uci("e5d6")
	cap = Match.event_of(t, "capture")
	check(cap.en_passant and cap.square == E.square_from_name("d5") and t.san == "exd6", "en passant: the victim's own square")
	m.play_uci("e8g8")
	_seen = []
	t = m.play_uci("e1c1")
	var cas := Match.event_of(t, "castle")
	check(_seen == ["move", "castle", "turn"] and not cas.king_side and cas.rook_from == E.square_from_name("a1") and cas.rook_to == E.square_from_name("d1") and t.san == "O-O-O",
		"castling moves the rook: %s" % [_seen])
	m.start({"mode": "local", "fen": "3rk3/4P3/8/8/8/8/8/4K3 w - - 0 1"})
	_seen = []
	t = m.play_uci("e7d8r")
	check(_seen == ["move", "capture", "promote", "check", "turn"] and Match.event_of(t, "promote").into == E.ROOK and t.uci == "e7d8r",
		"capture, promotion and check in one move: %s" % [_seen])
	m.start({"mode": "local"})
	for u in ["f2f3", "e7e5", "g2g4"]:
		m.play_uci(u)
	_seen = []
	t = m.play_uci("d8h4")
	check(_seen == ["move", "mate", "turn", "ended -1 checkmate"] and t.san == "Qh4#" and m.over(), "mate: %s" % [_seen])
	check(m.play_uci("a2a3").is_empty(), "no move after the end")
	m.start({"mode": "local", "fen": "7k/8/6K1/8/8/8/8/5Q2 w - - 0 1"})
	_seen = []
	m.play_uci("f1f7")
	check(_seen == ["move", "draw", "turn", "ended 0 stalemate"], "a draw: %s" % [_seen])
	# resign, agreed draw
	m.start({"mode": "local"})
	_seen = []
	m.resign(E.WHITE)
	check(_seen == ["ended -1 resign"] and m.over(), "resigning")
	m.start({"mode": "local"})
	_seen = []
	m.agree_draw()
	check(_seen == ["draw", "ended 0 draw_agreed"], "an agreed draw: %s" % [_seen])
	# clocks
	m.start({"mode": "local", "clock_limit": 60, "increment": 2})
	m.tick(5.0)
	check(is_equal_approx(m.clocks[E.WHITE], 60.0), "the clocks wait for the first move")
	m.play_uci("e2e4")
	check(is_equal_approx(m.clocks[E.WHITE], 62.0), "the increment is added")
	m.tick(10.0)
	check(is_equal_approx(m.clocks[E.BLACK], 50.0) and is_equal_approx(m.clocks[E.WHITE], 62.0), "only the side to move loses time")
	_seen = []
	m.tick(51.0)
	check(_seen == ["ended 1 timeout"] and m.engine.winner == E.WHITE, "out of time: %s" % [_seen])
	m.start({"mode": "local", "fen": "8/8/4k3/4p3/8/4K3/8/N7 w - - 0 1", "clock_limit": 10})
	m.play_uci("a1b3")
	_seen = []
	m.tick(11.0)
	check(_seen == ["draw", "ended 0 draw_timeout"], "out of time against a lone knight: %s" % [_seen])
	m.start({"mode": "local"})
	m.play_uci("e2e4")
	m.tick(3.0)
	check(is_equal_approx(m.clocks[E.BLACK], 3.0), "without a limit the clocks count the time used")
	# take-back
	m.start({"mode": "cpu", "side": E.WHITE, "level": 0})
	check(m.takeback_size() == 0 and not m.take_back(), "nothing to take back yet")
	m.play_uci("e2e4")
	check(m.computer_to_move() and not m.human_to_move() and m.takeback_size() == 1, "the computer to move")
	m.play_uci("e7e5")
	m.play_uci("g1f3")
	m.play_uci("b8c6")
	_seen = []
	check(m.take_back() and m.ucis == ["e2e4", "e7e5"] and m.sans == ["e4", "e5"] and m.helped and m.takebacks == 1 and _seen == ["rewound"],
		"against the computer a take-back undoes my move and its answer")
	check(m.last.uci == "e7e5" and m.to_move() == E.WHITE, "and leaves me to move")
	m.start({"mode": "cpu", "side": E.BLACK, "level": 0})
	m.play_uci("e2e4")
	check(m.takeback_size() == 0, "as Black: the computer's opening move stays")
	m.play_uci("e7e5")
	m.play_uci("g1f3")
	check(m.take_back() and m.ucis == ["e2e4"], "as Black: back to my first turn")
	m.start({"mode": "local"})
	m.play_uci("e2e4")
	m.play_uci("e7e5")
	check(m.take_back() and m.ucis == ["e2e4"], "on one phone a take-back undoes one move")
	m.start({"mode": "cpu", "side": E.WHITE})
	for u in ["f2f3", "e7e5", "g2g4", "d8h4"]:
		m.play_uci(u)
	check(m.over() and m.take_back() and not m.over() and m.ucis == ["f2f3", "e7e5"], "a take-back after being mated")
	# save and load
	m.start({"mode": "cpu", "side": E.BLACK, "level": 2, "clock_limit": 300, "increment": 3})
	for u in ["e2e4", "c7c5", "g1f3"]:
		m.play_uci(u)
	m.tick(7.0)
	m.helped = true
	var text := JSON.stringify(m.to_save())
	var fen := m.engine.to_fen()
	var two := Match.new()
	check(two.from_save(JSON.parse_string(text)), "a saved game loads")
	check(two.engine.to_fen() == fen and two.ucis == m.ucis and two.sans == m.sans and two.mode == "cpu" and two.side == E.BLACK and two.level == 2
		and two.helped and two.clock_limit == 300 and two.increment == 3 and is_equal_approx(two.clocks[E.BLACK], m.clocks[E.BLACK]),
		"and is the same game")
	check(two.from_save({"moves": ["e2e4", "e7e5"], "level": 0, "side": 1, "helped": false}) and two.ucis.size() == 2 and two.mode == "cpu",
		"a save from before the match layer loads")
	check(not two.from_save({"level": 1}) and not two.from_save(null), "rubbish is refused")
	check(two.from_save({"moves": ["e2e4", "e7e5", "a1a8", "g1f3"]}) and two.ucis == ["e2e4", "e7e5"], "a broken move list stops at the last legal move")
	m.start({"mode": "local", "fen": "4k3/8/8/8/8/8/4P3/4K3 b - - 0 1"})
	m.play_uci("e8d7")
	two.from_save(JSON.parse_string(JSON.stringify(m.to_save())))
	check(two.engine.to_fen() == m.engine.to_fen() and two.start_fen == m.start_fen, "a game from a set-up position loads")

func same(w: Node3D, e: E, what: String) -> void:
	var n := 0
	for r in 8:
		for c in 8:
			var v := int(e.board[r][c])
			var f = w.figures.get(Vector2i(r, c))
			if v == 0:
				check(f == null, what + ": empty square")
				continue
			n += 1
			check(f != null and f.type == absi(v) and f.side == signi(v), what + ": right figure")
			if f != null:
				check(f.position.distance_to(World.spot(Vector2i(r, c))) < 0.02, what + ": stands on its square %s %s" % [f.type, f.position])
				check(f.at_rest() or e.game_over, what + ": at rest, plays " + f.clip)
	check(w.figures.size() == n and w._loose.is_empty() and not w.busy(), what + ": nothing left over")

## A made-up set in a folder of its own: `files` = [basic file, name in the set].
func _fixture(root_dir: String, id: String, manifest: Dictionary, files: Array = []) -> void:
	var dir := root_dir.path_join(id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	manifest["id"] = id
	var f := FileAccess.open(dir.path_join("set.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest))
	f.close()
	for pair in files:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(Sets.ROOT + "basic/" + str(pair[0])), ProjectSettings.globalize_path(dir.path_join(str(pair[1]))))

func _sets(seed_value: int) -> void:
	seed(seed_value)
	var Figure = World.Figure
	var shipped: Array = Sets.all()
	check(not shipped.is_empty() and str(shipped[0].id) == "basic", "the basic set is there, and first")
	for m in shipped:
		var bad: Array = Sets.problems(str(m.id))
		check(bad.is_empty(), "set %s: %s" % [m.id, ", ".join(bad)])
		check(Sets.text(m) != "" and str(m.get("name_es", "")) != "", "set %s has a name in both languages" % m.id)
		var u = m.get("unlock")
		check(u is Array and not u.is_empty(), "set %s says how it is unlocked" % m.id)
	check((shipped[0].unlock as Array).any(func(x): return str(x.get("type", "")) == "free"), "the basic set is free")
	_unlock_rules(shipped)
	var basic: Dictionary = Sets.kit("basic")
	check(Sets.kit("no_such_set").id == "basic", "a set that is gone gives the basic set")
	check(basic.pieces[1][2].mount.bone == "Torso2" and basic.pieces[-1][4].stone and basic.pieces[1][3].ranged and basic.fight[1].size() == 2
		and basic.answer[5] == "slice" and basic.signature.has("5>5") and basic.recolour, "the basic set's data reads as the game was")
	# made-up sets
	var tmp := "user://test_chess_3d_sets"
	_fixture(tmp, "bare", {"name": "Bare", "name_es": "Pelado", "unlock": [{"type": "purchase"}]})
	_fixture(tmp, "mixed", {"name": "Mixed", "name_es": "Mezcla", "unlock": [{"type": "purchase"}], "anims": "moves",
		"clips": {"slash": "chop", "idle": "idle2"},
		"pieces": {"king": {"model": "chief", "size": 0.7, "idle": "idle"}, "pawn": {"model": "grunt", "size": 0.3}},
		"dark": {"pieces": {"pawn": {"model": "imp", "size": 0.33, "deaths": ["death2"]}}},
		"look": {"dark": {"cloth": "00ff00"}},
		"fight": {"pawn": [["no_such_clip", "hit"], ["stab", "kill"]]},
		"signature": {"pawn>queen": [["leap", "kill"]]},
		"board": {"light": "ffeecc", "dark": "334455"}, "sfx": {"sword/clash": "impact/wood_heavy"}},
		[["bishop.scn", "chief.scn"], ["pawn.scn", "grunt.scn"], ["rider.scn", "imp.scn"], ["people.res", "moves.res"]])
	_fixture(tmp, "broken", {"name": "Broken", "unlock": [], "pieces": {"rook": {"model": "nothing_here"}, "dragon": {}},
		"fight": {"queen": [["slash", "block"]], "wizard": []}})
	_fixture(tmp, "other_name", {"name": "X"})
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp.path_join("other_name")), ProjectSettings.globalize_path(tmp.path_join("misfiled")))
	Sets.roots = [Sets.ROOT, tmp + "/"]
	Sets.reset()
	var ids: Array = Sets.all().map(func(m): return str(m.id))
	check(ids[0] == "basic" and ids.has("bare") and ids.has("mixed") and ids.has("broken") and not ids.has("other_name") and not ids.has("misfiled"),
		"sets are found by their folders; a folder whose name is not its id is left out: %s" % str(ids))
	check(Sets.problems("bare").is_empty(), "a set with a name and nothing else is whole: %s" % str(Sets.problems("bare")))
	var bare: Dictionary = Sets.kit("bare")
	var same_as_basic := true
	for army in [1, -1]:
		for type in Sets.NAMES:
			same_as_basic = same_as_basic and bare.pieces[army][type].scene == basic.pieces[army][type].scene and bare.pieces[army][type].anims == basic.pieces[army][type].anims
	check(same_as_basic and bare.fight == basic.fight and bare.answer == basic.answer and bare.look[1].cloth == basic.look[1].cloth and not bare.recolour,
		"what it leaves out is the basic set's: figures, clips, fights, colours")
	check(Sets.problems("mixed").is_empty(), "the mixed set is whole: %s" % str(Sets.problems("mixed")))
	var mixed: Dictionary = Sets.kit("mixed")
	check(mixed.pieces[1][6].scene.ends_with("mixed/chief.scn") and mixed.pieces[1][6].anims.ends_with("mixed/moves.res") and is_equal_approx(mixed.pieces[1][6].size, 0.7),
		"its own king comes from its own folder, with its own clips")
	check(mixed.pieces[1][5].scene == basic.pieces[1][5].scene and mixed.pieces[1][5].anims == basic.pieces[1][5].anims and mixed.pieces[1][5].clips.is_empty(),
		"the queen it does not have is the basic set's, with the basic set's clips")
	check(mixed.pieces[1][1].scene.ends_with("grunt.scn") and mixed.pieces[-1][1].scene.ends_with("imp.scn") and mixed.pieces[-1][1].deaths == ["death2"]
		and is_equal_approx(mixed.pieces[-1][1].size, 0.33), "the dark army may have figures of its own")
	check(mixed.look[-1].cloth == Color("00ff00") and mixed.look[-1].metal == basic.look[-1].metal and mixed.look[1].cloth == basic.look[1].cloth, "one colour changed, the rest kept")
	check(mixed.signature.has("1>5") and mixed.board.light == Color("ffeecc") and mixed.sfx["sword/clash"] == "impact/wood_heavy", "signature kill, board and sounds are read")
	var bad: Array = Sets.problems("broken")
	print("the broken set: ", bad)
	check(bad.size() >= 5 and not str(bad).contains("people.res") and str(bad).contains("nothing_here") and str(bad).contains("dragon") and str(bad).contains("wizard") and str(bad).contains("kill") and str(bad).contains("unlock"),
		"a broken folder is told what is wrong with it")
	# the mixed set on the board: whole games, fights and all
	var w := World.new()
	root.add_child(w)
	w.set_process(false)
	w.use_set(mixed)
	var game := Match.new()
	game.start({"mode": "local"})
	w.show_board(game.engine.board)
	check(Figure.kit.id == "mixed" and Figure.LOOK[-1].cloth == Color("00ff00"), "the set is in use, with its colours")
	var king = w.figures[Vector2i(7, 4)]
	var pawn = w.figures[Vector2i(6, 0)]
	check(is_equal_approx(king.body.scale.x, 0.7) and king._clip("slash") == "chop" and king._clip("idle") == "idle2", "its king has its size, and its own names for the clips")
	check(pawn._clip("no_such_clip") == "" and pawn._clip("spin2") == "spin2" and pawn._clip("stab") == "stab", "a clip nobody has is not played")
	check(w.figures[Vector2i(1, 0)].cfg.scene.ends_with("imp.scn") and w.figures[Vector2i(0, 3)].cfg.scene == basic.pieces[-1][5].scene, "dark pawns are imps, the dark queen the basic one")
	var loaded: Array = Figure._scenes.keys()
	var named := {}
	for army in Figure.kit.pieces:
		for cfg in Figure.kit.pieces[army].values():
			for p in cfg.scenes:
				named[p] = true
			if not cfg.get("mount", {}).is_empty():
				named[cfg.mount.scene] = true
	check(loaded.size() == named.size() and loaded.all(func(p): return named.has(p)) and loaded.all(func(p): return str(p).contains("/mixed/") or str(p).contains("/basic/")), "figures in memory: %d files" % loaded.size())
	var until := Time.get_ticks_msec() + 30000
	var moves := 0
	for g in 4:
		game.start({"mode": "local"})
		var e: E = game.engine
		w.show_board(e.board)
		var n := 0
		while not e.game_over and n < 140 and Time.get_ticks_msec() < until:
			var all: Array = e.get_all_legal_moves(e.current_player)
			var caps := all.filter(func(x): return x.move.is_capture)
			var m: Dictionary = (caps if not caps.is_empty() and randf() < 0.6 else all).pick_random()
			w.play(game.play(m.from, m.move.to, [5, 4, 3, 2].pick_random()))
			n += 1
			moves += 1
			if n == 20:            # the set changes in the middle of a game: every figure stands where it stood
				w.use_set(bare if g % 2 == 0 else basic)
				same(w, e, "after a change of set")
				check(w.figures.values().all(func(f): return f.cfg.scene.contains("/basic/")) and not Figure._scenes.keys().any(func(p): return str(p).contains("/mixed/")),
					"the old set's figures are let go")
				w.use_set(mixed)
			w.finish()
			same(w, e, "mixed set, game %d move %d" % [g, n])
		await process_frame
	print("moves with the mixed set: %d" % moves)
	check(moves > 100, "whole games were played with it")
	w.use_set(basic)
	w.queue_free()
	Sets.roots = [Sets.ROOT]
	Sets.reset()
	var da := DirAccess.open(tmp)
	for d in da.get_directories():
		for file in DirAccess.get_files_at(tmp.path_join(d)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp.path_join(d).path_join(file)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp.path_join(d)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))

## Who may use a set: the rule alone (chess_3d_sets.gd), asked with made-up facts.
func _unlock_rules(shipped: Array) -> void:
	var none := {"items": {}, "games": {}, "flags": {}, "live": {}, "day": "06-15"}
	var paid := {"id": "paid", "unlock": [{"type": "purchase"}]}
	var linked := {"id": "linked", "unlock": [{"type": "purchase"}, {"type": "ownsGame", "game": "ink_ninja"}, {"type": "achievement", "game": "crypt_crawler", "flag": "story"}]}
	var earned := {"id": "earned", "earnOnly": true, "unlock": [{"type": "purchase"}, {"type": "achievement", "game": "crypt_crawler", "flag": "story"}]}
	var yule := {"id": "yule", "unlock": [{"type": "purchase"}, {"type": "season", "from": "12-01", "to": "01-06"}]}
	check(Sets.sku(paid) == "chess_set_paid" and Sets.sku({"id": "x", "unlock": [{"type": "purchase", "sku": "chess_set_other"}]}) == "chess_set_other", "a set's product id")
	check(Sets.open_by({"id": "b", "unlock": [{"type": "free"}]}, none) == "free" and Sets.is_free({"id": "b", "unlock": [{"type": "free"}]}), "free is open to all")
	check(Sets.open_by(paid, none) == "" and not Sets.is_free(paid), "a paid set is locked with nothing in hand")
	check(Sets.open_by(paid, {"items": {"chess_set_paid": true}}) == "purchase", "bought: open")
	check(Sets.open_by(paid, {"items": {"chess_set_linked": true}, "games": {"ink_ninja": true}, "flags": {"crypt_crawler/story": true}}) == "", "another set's purchase, a game, a badge: not this set")
	check(Sets.open_by(linked, {"games": {"ink_ninja": true}}) == "ownsGame", "owning the linked game opens it")
	check(Sets.open_by(linked, {"games": {"chess": true}}) == "", "owning another game does not")
	check(Sets.open_by(linked, {"flags": {"crypt_crawler/story": true}}) == "achievement", "the badge opens it")
	check(Sets.open_by(linked, {"flags": {"crypt_crawler/other": true, "ink_ninja/story": true}}) == "", "another badge does not")
	check(Sets.open_by(linked, {"items": {"chess_set_linked": true}, "flags": {"crypt_crawler/story": true}}) == "achievement", "bought AND earned: kept as earned, the one that stays")
	check(Sets.entries(earned).size() == 1 and Sets.open_by(earned, {"items": {"chess_set_earned": true}}) == "", "earn only: no purchase way in")
	check(Sets.open_by(earned, {"flags": {"crypt_crawler/story": true}}) == "achievement", "earn only: the badge")
	for day in ["12-01", "12-25", "12-31", "01-01", "01-06"]:
		check(Sets.open_by(yule, {"day": day}) == "season", "a season set is open on " + day)
	for day in ["11-30", "01-07", "06-15", "", "1-1"]:
		check(Sets.open_by(yule, {"day": day}) == "", "and closed on '%s'" % day)
	check(Sets.in_season("07-04", "07-01", "07-31") and not Sets.in_season("08-01", "07-01", "07-31"), "a season inside one year")
	check(Sets.open_by({"id": "s", "unlock": [{"type": "subscriber"}]}, {"items": {}, "games": {}, "subscriber": true}) == "", "a subscription opens no set (owner): the entry type is not known")
	check(Sets.open_by({"id": "s", "unlock": "free"}, none) == "" and Sets.open_by({"id": "s"}, none) == "", "a broken unlock list opens nothing")
	check(not Sets.linked_live(linked.unlock[1], none) and Sets.linked_live(linked.unlock[1], {"live": {"ink_ninja": true}}), "is the linked game out yet")
	for m in shipped:
		for e in m.get("unlock", []):
			check(e is Dictionary and Sets.TYPES.has(str(e.get("type", ""))), "set %s: unlock type %s is known" % [m.id, str(e.get("type", "")) if e is Dictionary else "?"])
			if e is Dictionary and ["ownsGame", "achievement"].has(str(e.get("type", ""))):
				check(str(e.get("game", "")) != "" and (str(e.type) == "ownsGame" or str(e.get("flag", "")) != ""), "set %s: the linked game (and badge) is named" % m.id)
		check(Sets.is_free(m) or not Sets.entries(m).is_empty(), "set %s can be had some way" % m.id)

func _lessons() -> void:
	var n := 0
	for entry in Lessons.all_lessons():
		var l: Dictionary = entry.lesson
		check(l.has("intro") and l.has("title"), l.id + ": title and intro")
		for i in l.boards.size():
			_lesson_board(l.boards[i], "%s #%d" % [l.id, i + 1])
			_lesson_through_match(l.boards[i], "%s #%d" % [l.id, i + 1])
			n += 1
	print("lesson boards: %d" % n)
	check(n == Lessons.board_count() and n >= 40, "board_count")
	var seen := {}
	for day in range(20000, 20400):
		var picks: Array = Lessons.daily_boards(day)
		check(picks.size() == 3, "daily %d has 3 boards" % day)
		for b in picks:
			if not seen.has(b.fen):
				_lesson_through_match(b, "daily %d %s" % [day, b.fen])
			seen[b.fen] = true
			_lesson_board(b, "daily %d %s" % [day, b.fen])
	print("different daily boards over 400 days: %d" % seen.size())
	check(seen.size() >= 30, "daily lessons vary")
	# points, the shop, the daily streak
	var tmp := "user://test_chess_3d_progress.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var p = Progress.new(tmp)
	p.data["points"] = 100
	check(not p.buy("board", "walnut"), "can't buy what costs more than you have")
	check(p.buy("board", "tournament") and p.points() == 20 and p.board_id() == "tournament", "buy and use a board")
	check(p.mark_solved("rook_1") and not p.mark_solved("rook_1") and p.is_solved("rook_1"), "a board counts once")
	check(p.mark_lesson_done("rook") and not p.mark_lesson_done("rook"), "a lesson counts once")
	check(p.finish_daily() == Progress.POINTS_DAILY and p.daily_streak() == 1 and p.finish_daily() == 0, "the Daily Lesson pays once a day")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))

## The board as data: what tools/test_chess_lessons.gd checks for Chess, on Chess 3D's own copies.
func _lesson_board(b: Dictionary, what: String) -> void:
	var e := E.new()
	e.load_fen(b.fen)
	check(e.current_player == E.WHITE, what + ": White to move")
	check(not e.is_in_check(E.BLACK), what + ": Black not in check at the start")
	var goal: String = b.goal
	check(goal == "escape" or not e.is_in_check(E.WHITE), what + ": White not in check unless escaping")
	check(str(b.get("text", "")) != "", what + ": has a task")
	for u in b.get("solution", []):
		check(E.parse_uci(u).size() == 3, what + ": solution " + u + " parses")
	match goal:
		"collect":
			var path: Array = Lessons.collect_solution(e, b.get("stars", []), 8)
			check(not path.is_empty(), what + ": can be finished")
			check(path.size() == int(b.par), what + ": par %d = fewest moves %d" % [int(b.par), path.size()])
		"move":
			check(not b.solution.is_empty() and b.has("why"), what + ": solution and why")
			for u in b.solution:
				var m := E.parse_uci(u)
				check(e.clone().move(m.from, m.to, m.promo if m.promo > 0 else E.QUEEN).get("valid", false), what + ": " + u + " is legal")
		"check":
			var m := E.parse_uci(b.solution[0])
			var c = e.clone()
			check(c.move(m.from, m.to).get("valid", false) and c.is_in_check(E.BLACK), what + ": hint gives check")
		"escape":
			check(e.is_in_check(E.WHITE), what + ": White starts in check")
			var m := E.parse_uci(b.solution[0])
			var piece: int = e.board[m.from.x][m.from.y]
			var target: int = e.board[m.to.x][m.to.y]
			check(e.clone().move(m.from, m.to).get("valid", false), what + ": hint is legal")
			match str(b.by):
				"king": check(absi(piece) == E.KING, what + ": hint moves the king")
				"capture": check(target < 0, what + ": hint captures")
				"block": check(absi(piece) != E.KING and target == 0, what + ": hint blocks")
		"mate1":
			check(not e.mates_in_one().is_empty(), what + ": has a mate in one")
			var m := E.parse_uci(b.solution[0])
			check(e.clone().move(m.from, m.to).get("result_reason", "") == "checkmate", what + ": hint mates")
		"mate2":
			check(e.mates_in_one().is_empty(), what + ": no mate in one")
			var m := E.parse_uci(b.solution[0])
			check(e.forces_mate_in_two(m.from, m.to), what + ": first hint forces mate in two")
			var c = e.clone()
			c.move(m.from, m.to)
			var any_mate := true
			for reply in c.get_all_legal_moves(E.BLACK):
				var c2 = c.clone()
				c2.move(reply.from, reply.move.to)
				if c2.mates_in_one().is_empty():
					any_mate = false
			check(any_mate, what + ": every reply allows mate")
		_:
			check(false, what + ": unknown goal " + goal)

## The same board the way the screen plays it: a match started "free" from its position, the hint's moves as turns
## with events (boards without kings included), and a flat board that follows them.
func _lesson_through_match(b: Dictionary, what: String) -> void:
	var m := Match.new()
	m.start({"mode": "local", "fen": b.fen, "free": true})
	var e: E = m.engine
	check(m.start_fen == str(b.fen) and e.to_fen(1).split(" ")[0] == str(b.fen).split(" ")[0], what + ": the match stands on the board's position")
	var f := Flat.new()
	f.mute = true
	f.plain = true
	f.show_board(e.board)
	var list: Array = []
	match str(b.goal):
		"collect":
			list = Lessons.collect_solution(e, b.get("stars", []), 8)
		_:
			list = [b.solution[0]] if b.has("solution") else []
	var stars: Array = (b.get("stars", []) as Array).duplicate()
	for u in list:
		var mv := E.parse_uci(u)
		var t: Dictionary = m.play(mv.from, mv.to, mv.promo if mv.promo > 0 else E.QUEEN)
		check(not t.is_empty() and not Match.event_of(t, "move").is_empty(), what + ": %s is a turn with events" % u)
		f.play(t)
		f.finish()
		stars.erase(E.square_name(mv.to))
		if str(b.goal) == "collect":       # Black never moves
			e.current_player = E.WHITE
			e.game_over = false
			e.winner = 0
			e.result_reason = ""
	var same := true
	for r in 8:
		for c in 8:
			same = same and int(f.board[r][c]) == int(e.board[r][c])
	check(same, what + ": the flat board followed")
	if str(b.goal) == "collect":
		check(Lessons.collect_done(e.board, stars), what + ": collected through the match")
	f.free()

func same_flat(f: Flat, e: E, what: String) -> void:
	var ok := f.board.size() == 8 and not f.busy()
	for r in 8:
		for c in 8:
			ok = ok and int(f.board[r][c]) == int(e.board[r][c])
	check(ok, what + ": the flat board holds the engine's position")

func _flat(seed_value: int) -> void:
	seed(seed_value)
	var f := Flat.new()
	f.size = Vector2(640, 640)
	f.mute = true
	root.add_child(f)
	var heard := [0]
	f.settled.connect(func(): heard[0] += 1)
	for spec in [["r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "e1g1"], ["r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1", "e8c8"],
			["4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "e5d6"], ["3rk3/4P3/8/8/8/8/8/4K3 w - - 0 1", "e7d8n"], ["4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8q"]]:
		var g := Match.new()
		g.start({"mode": "local", "fen": spec[0]})
		f.show_board(g.engine.board)
		f.play(g.play_uci(spec[1]))
		check(f.busy(), spec[1] + ": on its way")
		f.finish()
		same_flat(f, g.engine, spec[1])
	check(heard[0] == 5, "each move settles once: %d" % heard[0])
	# squares and taps, from both sides of the board
	for flip in [false, true]:
		f.flipped = flip
		var all_ok := true
		for r in 8:
			for c in 8:
				all_ok = all_ok and f.square_at(f.square_rect(Vector2i(r, c)).get_center()) == Vector2i(r, c)
		check(all_ok, "every square is found under its own middle (flipped %s)" % flip)
	check(f.square_at(Vector2(2, 2)) == Flat.NONE, "the rim is no square")
	f.flipped = false
	var taps: Array = []
	f.tapped.connect(func(sq): taps.append(sq))
	var g0 := Match.new()
	g0.start({"mode": "local"})
	f.show_board(g0.engine.board)
	var e2 := Vector2i(6, 4)
	var e4 := Vector2i(4, 4)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = f.square_rect(e2).get_center()
	f._gui_input(press)
	check(taps == [e2], "a press picks: %s" % [taps])
	f.set_marks({e2: Flat.Mark.PICKED, e4: Flat.Mark.DOT})
	f.legal = [e4]
	f._gui_input(press)
	check(taps == [e2], "a press on the picked piece waits (it may be dragged)")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = f.square_rect(e4).get_center()
	f._gui_input(drag)
	check(f.dragging, "it is dragged")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = drag.position
	f._gui_input(up)
	check(taps == [e2, e4] and not f.dragging, "and dropped on a square it may go to: %s" % [taps])
	f._gui_input(press)
	up.position = press.position
	f._gui_input(up)
	check(taps == [e2, e4, e2], "a tap on the picked piece puts it down")
	# whole games: sliding, cut short by the next move, and with animation off
	var until := Time.get_ticks_msec() + 30000
	var moves := 0
	for g in 40:
		var game := Match.new()
		game.start({"mode": "local"})
		var e: E = game.engine
		f.show_board(e.board)
		f.plain = g % 3 == 2
		f.pace = 2.5 if g % 3 == 1 else 1.0
		var n := 0
		while not e.game_over and n < 200 and Time.get_ticks_msec() < until:
			var all: Array = e.get_all_legal_moves(e.current_player)
			var caps := all.filter(func(x): return x.move.is_capture)
			var m: Dictionary = (caps if not caps.is_empty() and randf() < 0.5 else all).pick_random()
			f.play(game.play(m.from, m.move.to, [5, 4, 3, 2].pick_random()))
			n += 1
			moves += 1
			if n % 5 == 0:
				continue                   # the next move cuts this one short
			if n % 5 == 1:
				await process_frame        # it slides for a frame (animation off: it settles by itself)
			f.finish()
			same_flat(f, e, "game %d move %d" % [g, n])
		if e.game_over and e.winner != 0:
			check(f._fallen == e.find_king(-e.winner), "the beaten king lies down")
	print("flat: %d moves" % moves)
	f.queue_free()

## `set_id`: whole games with that set on the board (`-- world 3 pirates`); "" = the basic set.
func _world(seed_value: int, set_id: String = "") -> void:
	seed(seed_value)
	var w := World.new()
	root.add_child(w)
	w.set_process(false)
	if set_id != "":
		check(Sets.has(set_id) and Sets.problems(set_id).is_empty(), "set %s is whole: %s" % [set_id, ", ".join(Sets.problems(set_id))])
		w.use_set(Sets.kit(set_id))
		check(str(World.Figure.kit.id) == set_id, "the set is on the board")
	var longest := 0.0
	for spec in [["r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "e1g1"], ["r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1", "e8c8"],
			["4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "e5d6"], ["3rk3/4P3/8/8/8/8/8/4K3 w - - 0 1", "e7d8n"], ["4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8q"]]:
		var g := Match.new()
		g.start({"mode": "local", "fen": spec[0]})
		w.show_board(g.engine.board)
		var t: Dictionary = g.play_uci(spec[1])
		check(not t.is_empty(), "legal " + spec[1])
		w.play(t)
		w.finish()
		same(w, g.engine, spec[1])
	var kills := {}
	var until := Time.get_ticks_msec() + 35000
	for g in 6:
		var game := Match.new()
		game.start({"mode": "local"})
		var e: E = game.engine
		w.show_board(e.board)
		w.full_fights = g % 3 != 2
		var n := 0
		while not e.game_over and n < 160 and Time.get_ticks_msec() < until:
			var all: Array = e.get_all_legal_moves(e.current_player)
			var caps := all.filter(func(x): return x.move.is_capture)
			var m: Dictionary = (caps if not caps.is_empty() and randf() < 0.6 else all).pick_random()
			var t: Dictionary = game.play(m.from, m.move.to, [5, 4, 3, 2].pick_random())
			w.play(t)
			var cap := Match.event_of(t, "capture")
			if not cap.is_empty():
				kills["%d>%d" % [absi(cap.attacker), absi(cap.victim)]] = true
			n += 1
			longest = maxf(longest, w._end)
			if n % 7 == 0:
				for k in 9:
					w._run_plan(0.05)      # the next move cuts this one short
				continue
			w.finish()
			same(w, e, "game %d move %d" % [g, n])
		await process_frame
	print("fights seen: %d kinds of 30, longest move %.1f s" % [kills.size(), longest])
	check(longest < 12.0, "no move takes longer than 12 s")

func _wait(what: Callable, secs: float) -> bool:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		if what.call():
			return true
		await process_frame
	return what.call()

func _game() -> void:
	change_scene_to_file("res://scenes/games/chess_3d/chess_3d.tscn")
	await _wait(func(): return current_scene != null and current_scene.get("home") != null, 20.0)
	var g = current_scene
	if g.info and g.info.has_method("close"):
		g.info.close()
	await _wait(func(): return g._show_at > g.SHOW_FROM, 6.0)
	check(g._show and g._show_at > g.SHOW_FROM, "the Landing's battle plays")
	var e := E.new()
	e.reset()
	for u in g.SHOW:
		var m := E.parse_uci(u)
		check(e.move(m.from, m.to).valid, "the Landing's move " + u)
	g.pick_army(1)
	g.pick_clock(0)
	g.home.play_now(g.start_cpu.bind(0))
	await _wait(func(): return g.playing, 3.0)
	check(not paused and not g._show and g.playing, "a game runs")
	for n in 3:
		await _wait(func(): return g._my_turn(), 12.0)
		check(g._my_turn(), "my turn %d" % n)
		var m: Dictionary = g.engine.get_all_legal_moves(1)[n * 3]
		g._on_square(m.from)
		check(g.picked == m.from and m.move.to in g.world.legal, "picked")
		g._on_square(m.move.to)
		check(g.moves.size() == n * 2 + 1, "my move is made")
		g.world.finish()
	await _wait(func(): return g._my_turn(), 12.0)
	check(g.moves.size() == 6, "three moves each, got %d" % g.moves.size())
	var before: String = g.engine.to_fen()
	var saved: Array = g.moves.duplicate()
	g._new_game.call_deferred()
	await process_frame
	await process_frame
	check(g.moves.is_empty(), "new game")
	g._load_saved_game()
	check(g.engine.to_fen() == before and g.moves == saved, "resume gives the same position")
	g._on_undo()
	check(g.moves.size() == 4 and g._my_turn() and g.helped, "undo takes back two moves")
	check(g._hint_now() and g.hint.size() == 2, "a hint glows")
	var fig = g.World.Figure
	g.playing = false          # as on the menus: the colour goes to the army picked for the next game
	for a in [1, -1]:
		g.side = a
		for i in fig.COLORS.size():
			g.pick_color(i)
			check(fig.LOOK[a].cloth == fig.COLORS[i][1] and fig.LOOK[-a].cloth != fig.LOOK[a].cloth, "colour %d for army %d" % [i, a])
			check(fig.shared(a).get_shader_parameter("cloth") == fig.LOOK[a].cloth, "the figures wear it")
	g.color = 0
	g._load_prefs()
	check(g.color == fig.COLORS.size() - 1, "the colour is kept")
	g.pick_army(1)
	g._new_game()
	g.pick_army(-1)
	g._new_game()
	await _wait(func(): return g._my_turn(), 12.0)
	check(g.moves.size() == 1 and g.world.flipped, "the dark army: the computer opens")
	# giving up against the computer
	g._on_resign()
	check(g.ask_dialog.visible, "resigning asks first")
	g.ask_dialog.visible = false
	g._ask_done()
	g.world.finish()
	await _wait(func(): return g.end_dialog.visible, 5.0)
	check(g.end_dialog.visible and g.engine.result_reason == "resign" and g.engine.winner == 1 and not g.playing, "giving up ends the game: %s" % g.engine.result_reason)
	check(g.progress.record("black_loss") == 1 and g.progress.rating() < 1200, "a lost game is in the record and the rating")
	# two players on one phone, with a clock
	g.pick_clock(4)
	g.start_two()
	check(g.playing and g.game.mode == "local" and not g.world.flipped and g.game.clock_limit == 180 and g.game.increment == 2, "two players: 3+2")
	check(g.quick_text().contains("3+2") and g.last_mode == "local", "PLAY would start the same again: %s" % g.quick_text())
	g._run_clock(5.0)
	check(is_equal_approx(g.game.clocks[1], 180.0), "the clock waits for the first move")
	for u in ["e2e4", "e7e5"]:
		var m2 := E.parse_uci(u)
		check(g._my_turn(), "both sides are played by hand")
		g._on_square(m2.from)
		g._on_square(m2.to)
		g.world.finish()
	check(g.moves.size() == 2 and is_equal_approx(g.game.clocks[1], 182.0), "two moves, the increment is added")
	g._run_clock(4.0)
	check(is_equal_approx(g.game.clocks[1], 178.0) and g.rows[1].clock == "2:58" and g.rows[1].running and not g.rows[0].running, "White's clock runs: %s" % g.rows[1].clock)
	check(g.state_label.text == g.tr("White to move"), "the line says whose move it is")
	g._on_undo()
	check(g.moves.size() == 1 and g.game.to_move() == -1, "on one phone a take-back undoes one move")
	g._on_draw()
	check(g.ask_dialog.visible, "a draw is asked of both players")
	g.ask_dialog.visible = false
	g._ask_yes = Callable()
	var saved2: Dictionary = g.game.to_save()
	check(saved2.mode == "local" and int(saved2.clock_limit) == 180, "the save knows the mode and the clock")
	g._run_clock(200.0)
	g.world.finish()
	await _wait(func(): return g.end_dialog.visible, 5.0)
	check(g.end_dialog.visible and g.engine.result_reason == "timeout" and g.engine.winner == 1, "Black ran out of time")
	check(g._dialog_title(g.end_dialog).text == g.tr("White wins!"), "the card says who won")
	g.pick_clock(0)
	g.last_mode = "cpu"
	g.pick_army(1)
	check(g.progress.points() == 0, "no points yet")
	g.review_win()
	await _wait(func(): return g.end_dialog.visible, 5.0)
	check(g.end_dialog.visible and g.engine.winner == 1 and g.slot_id == "" and not g.playing, "checkmate ends the game")
	check(g.progress.points() == 15 and g.progress.record("white_win") == 1, "a clean win on Normal earns 15 points: %d" % g.progress.points())
	var kept = load("res://scripts/games/chess_3d/chess_3d_progress.gd")
	var both: Dictionary = kept.merge({"owned": ["board:wood"], "sets": {"pirates": {"how": "purchase"}}, "points": 5},
		{"owned": ["board:wood", "board:ocean"], "solved_list": ["a", "b"], "sets": {"crypt": {"how": "achievement"}}, "points": 40})
	check(both.sets.has("pirates") and both.sets.has("crypt") and both.owned.has("board:ocean") and int(both.points) == 40, "device and account copies are merged, no set is lost")
	# My Games, and a game's text for other chess apps
	var Arch = load("res://scripts/games/chess_3d/chess_3d_archive.gd")
	var Slots = load("res://scripts/games/chess_3d/chess_3d_slots.gd")
	check(Slots.load_all().size() == 1 and g._resume_text() == g.tr("Easy"), "the game left for a new one is still going: RESUME has it")
	for sl in Slots.load_all():
		g.shelf.drop(str(sl.id))
	var kept_games: Array = Arch.load_all()
	check(kept_games.size() == 3 and kept_games[0].result == "1-0" and kept_games[0].white == g.tr("You"), "the finished games are in My Games: %d" % kept_games.size())
	var pgn: String = g.shelf.pgn_for(kept_games[0])
	check(pgn.contains("Qxf7#") and pgn.contains("[Result \"1-0\"]") and pgn.contains("[White "), "its PGN: %s" % pgn.replace("\n", " / "))
	check(not E.parse_pgn(pgn).is_empty() and E.parse_pgn(pgn).sans.size() == 7, "and the PGN reads back")
	check(Slots.load_all().is_empty() and not FileAccess.file_exists(g.SAVE_PATH), "no game is going")
	# the film: the game again on the board
	g._replay_last()
	check(not g.film.is_empty() and g.moves.is_empty() and not g.playing and g.film.ucis.size() == 7 and not g.end_dialog.visible, "the film starts at the first position")
	check(g.film_buttons[0].visible and not g.hint_btn.visible and g.move_line.visible, "the film has its own buttons")
	g._film_step(1)
	g.world.finish()
	check(g.moves.size() == 1 and g.world.figures.has(E.square_from_name("e4")), "a step forward is played on the board")
	g._film_step(100000)
	check(g.moves.size() == 7 and g.engine.game_over and not g.end_dialog.visible and Arch.load_all().size() == 3, "to the end: no result card, nothing counted twice")
	g._film_step(-2)
	check(g.moves.size() == 5 and g.world.figures.has(E.square_from_name("h5")), "two steps back")
	g._film_toggle()
	check(g.film.auto and g.moves.size() == 6, "it plays itself")
	g.world.rush()
	await _wait(func(): return g.moves.size() == 7, 15.0)
	check(g.moves.size() == 7, "to the last move")
	g._copy_fen()
	check(DisplayServer.clipboard_get().begins_with("r1bqkb1r/pppp1Qpp") or DisplayServer.clipboard_get() == "", "the position can be copied: %s" % DisplayServer.clipboard_get())
	check(not FileAccess.file_exists(g.SAVE_PATH) and g.progress.record("white_win") == 1, "a film is not a game: no save, no second win")
	# two games going at once, and a pasted position
	g.pick_army(1)
	g.start_cpu(0)
	await _wait(func(): return g._my_turn(), 12.0)
	g._on_square(E.square_from_name("d2"))
	g._on_square(E.square_from_name("d4"))
	g.world.finish()
	var first_slot: String = g.slot_id
	await _wait(func(): return g._my_turn(), 12.0)
	g.start_two()
	g._on_square(E.square_from_name("c2"))
	g._on_square(E.square_from_name("c4"))
	g.world.finish()
	check(Slots.load_all().size() == 2 and g.slot_id != first_slot and first_slot != "", "two games going, each in its slot")
	check(g._resume_text() == g.tr("2 Players"), "RESUME opens the last one played: %s" % g._resume_text())
	check(g.shelf.slot_text(Slots.find(first_slot).data, 0.0).contains(g.tr("your move")), "the list says whose move it is: %s" % g.shelf.slot_text(Slots.find(first_slot).data, 0.0))
	g.shelf._resume(first_slot)
	check(g.game.mode == "cpu" and g.moves.size() == 2 and g.slot_id == first_slot and g.moves[0] == "d2d4", "the other game opens where it was left")
	g.start_position("4k3/8/8/8/8/8/4P3/4K3 b - - 0 1", -1)
	check(g.playing and g.game.start_fen != "" and g.game.to_move() == -1 and g.world.figures.size() == 3, "a pasted position is on the board, Black to move")
	g._on_square(E.square_from_name("e8"))
	g._on_square(E.square_from_name("d7"))
	g.world.finish()
	check(Slots.load_all().size() == 3 and g.shelf.to_move_in(Slots.find(g.slot_id).data) == 1, "it is kept as a third game")
	for i in 3:
		Slots.upsert("filler%d" % i, {"moves": ["e2e4"], "mode": "local"})
	check(Slots.is_full() and g.shelf.full(Callable()), "six games: a new one asks which to replace")
	g.shelf._pending_start = Callable()
	var on_board: int = g.moves.size()
	g._new_game()
	check(Slots.load_all().size() == 6 and g.moves.size() == on_board and g.shelf._pending_start.is_valid(), "with a full list nothing starts until one is picked")
	g.shelf._pending_start = Callable()
	for i in 3:
		g.shelf.drop("filler%d" % i)
	g.game.resign(g.game.to_move())
	g.world.finish()
	check(Slots.load_all().size() == 2 and g._resume_text() != "", "a finished game frees its slot; RESUME has the next one")
	# the 2D view: the same screen, the other stage
	g._pick_view(1)
	check(g.stage == g.flat and g.flat.visible and not g.view_box.visible and not g.view_btn.visible, "Options > Board view > 2D: the flat board is up")
	check(g.view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "and the 3D picture is no longer made")
	g.start_two()
	for uci in ["e2e4", "e7e5", "d1h5", "b8c6", "f1c4", "g8f6"]:
		g._on_square(E.square_from_name(uci.substr(0, 2)))
		g._on_square(E.square_from_name(uci.substr(2, 2)))
		check(g.flat.busy(), uci + " slides")
		g.flat.finish()
	var flat_ok := true
	for r in 8:
		for c in 8:
			flat_ok = flat_ok and int(g.flat.board[r][c]) == int(g.engine.board[r][c])
	check(flat_ok and g.moves.size() == 6, "six moves on the flat board, as in the engine")
	check(g.flat.mark_at(E.square_from_name("f6")) == World.Mark.LAST, "the last move is marked")
	g._on_square(E.square_from_name("h5"))
	check(g.flat.mark_at(E.square_from_name("h5")) == World.Mark.PICKED and g.flat.mark_at(E.square_from_name("f7")) == World.Mark.RING, "a picked piece shows where it may go")
	g._pick_view(0)
	check(g.stage == g.world and g.world.figures.has(E.square_from_name("h5")) and g.world.figures.size() == 32 and g.picked == E.square_from_name("h5"), "back to 3D in the middle of a move: same position, same pick")
	g._pick_view(1)
	g._on_square(E.square_from_name("f7"))
	g.flat.finish()
	check(g.end_dialog.visible and g.engine.winner == 1 and g.flat._fallen == E.square_from_name("e8"), "checkmate on the flat board: the king lies down, the result card is up")
	g._pick_view(0)
	# animation speed
	check(g.anim_mode() == 0 and g.world.pace == 1.0 and not g.world.plain, "animation: full until chosen")
	g._pick_anim(1)
	check(g.world.pace == 2.5 and g.flat.pace == 2.5, "fast")
	g._pick_anim(2)
	g.start_two()
	g._on_square(E.square_from_name("e2"))
	g._on_square(E.square_from_name("e4"))
	check(g.world.busy(), "animation off: the move is made")
	await process_frame
	await process_frame
	var pawn = g.world.figures.get(E.square_from_name("e4"))
	check(not g.world.busy() and pawn != null and pawn.position.distance_to(World.spot(E.square_from_name("e4"))) < 0.02, "and stands there at once, with nothing to wait for")
	g._pick_anim(0)
	var prefs = JSON.parse_string(FileAccess.get_file_as_string(g.PREFS_PATH))
	check(int(prefs.view) == 0 and int(prefs.anim) == 0, "both choices are kept")
	# lessons: a board is a match too, judged move by move
	var before_points: int = g.progress.points()
	var slots_before: int = Slots.load_all().size()
	var arch_before: int = Arch.load_all().size()
	g.school.start("rook")
	check(g.school.on and g.school.board_i == 0 and g.school.stars.size() == 3 and g.world.figures.size() == 1 and not g.rows[0].visible and g.school.task.visible,
		"the Rook lesson: one rook, three stars, the lesson's words instead of the game's rows")
	check(g.world.mark_at(E.square_from_name("a6")) == World.Mark.STAR, "a star lies on its square")
	var guard := 0
	while not g.school.solved and guard < 8:
		guard += 1
		var path: Array = Lessons.collect_solution(g.engine, g.school.stars)
		var mv := E.parse_uci(path[0])
		g._on_square(mv.from)
		g._on_square(mv.to)
		g.world.finish()
	check(g.school.solved and guard == 3 and g.school.next_btn.visible and g.progress.points() == before_points + Progress.POINTS_BOARD, "three moves collect the stars: solved at par, +%d points" % Progress.POINTS_BOARD)
	g.school.next()
	check(g.school.board_i == 1 and not g.school.solved and g.world.figures.size() == 4, "the next board: capture three pawns")
	g.school.hint()
	check(g.hint.size() == 2 and g.school.hint_used and g.world.mark_at(g.hint[1]) == World.Mark.HINT, "a hint glows")
	guard = 0
	while not g.school.solved and guard < 8:
		guard += 1
		var path2: Array = Lessons.collect_solution(g.engine, g.school.stars)
		var mv2 := E.parse_uci(path2[0])
		g._on_square(mv2.from)
		g._on_square(mv2.to)
		g.world.finish()
	check(g.school.solved and g.progress.points() == before_points + Progress.POINTS_BOARD + Progress.POINTS_BOARD / 2, "with a hint: half the points")
	g.school.next()
	check(g.school.board_i == 2 and g.engine.board[7][1] == E.ROOK, "the third board: a skewer")
	g._on_square(E.square_from_name("b1"))
	g._on_square(E.square_from_name("b2"))
	g.world.finish()
	check(g.school.busy and not g.school.solved and g.school.note.text == g.tr("Not this time. Try again.") and not g._my_turn(), "a wrong move: told so, and no moving meanwhile")
	await _wait(func(): return not g.school.busy, 40.0)     # the timer counts game time: slow without a window
	check(g.engine.board[7][1] == E.ROOK and g.world.figures.has(E.square_from_name("b1")) and g.moves.is_empty(), "then it is taken back")
	g._on_square(E.square_from_name("b1"))
	g._on_square(E.square_from_name("e1"))
	g.world.finish()
	check(g.school.solved and g.school.note.text.begins_with(g.tr("A skewer!")), "the right move: solved, with the why")
	g.school.next()
	check(g.lesson_dialog.visible and g.progress.lesson_done("rook") and g.progress.points() == before_points + 2 * Progress.POINTS_BOARD + Progress.POINTS_BOARD / 2 + Progress.POINTS_LESSON,
		"the lesson is complete: its bonus, and the card")
	check(Slots.load_all().size() == slots_before and Arch.load_all().size() == arch_before, "a lesson is not a game: no slot, no entry in My Games (%d)" % Arch.load_all().size())
	g._next_lesson()
	check(g.school.on and str(g.school.lesson.id) == "bishop" and not g.lesson_dialog.visible, "Next lesson goes on to the Bishop")
	# a mate in two: Black answers by itself
	var m2: Dictionary = {}
	for entry in Lessons.all_lessons():
		for b in entry.lesson.boards:
			if str(b.goal) == "mate2" and m2.is_empty():
				m2 = b
	g.school.daily = true
	g.school.lesson = {"id": "daily", "title": "Daily Lesson", "intro": "x", "boards": [m2]}
	g.school.load_board(0)
	var first := E.parse_uci(m2.solution[0])
	g._on_square(first.from)
	g._on_square(first.to)
	g.world.finish()
	check(g.school.step == 1 and g.school.busy, "mate in two: the first move forces it, Black is about to answer")
	await _wait(func(): return g.school.step == 2, 40.0)
	g.world.finish()
	check(g.school.step == 2 and g.moves.size() == 2 and not g.school.busy, "Black answered")
	var mate: Dictionary = g.engine.mates_in_one()[0]
	g._on_square(mate.from)
	g._on_square(mate.to)
	g.world.finish()
	check(g.school.solved and not g.end_dialog.visible, "and the mate solves the board, with no result card of a game")
	g.school.next()
	check(g.lesson_dialog.visible and g.progress.daily_streak() == 1, "the Daily Lesson counts for today's streak")
	# the shop and the looks
	g.progress.data["points"] = 300
	g.progress.buy("board", "tournament")
	g.apply_look()
	check(str(g.flat.board_style.id) == "tournament" and g.world._board_mat.get_shader_parameter("light_a") != null, "a bought board shows in both views")
	g._set_skin("voodoo")
	check(g.flat.voodoo and str(g.flat.board_style.id) == "voodoo" and float(g.world._board_mat.get_shader_parameter("neon")) == 1.0, "Skull mode: the neon board in both views")
	g._set_skin("classic")
	g.progress.equip("board", "wood")
	g.apply_look()
	check(not g.flat.voodoo and g.world._board_mat.get_shader_parameter("light_a") == null, "and back to the board as built")
	g.start_two()
	check(not g.school.on and not g.school.task.visible and g.rows[0].visible and g.world.figures.size() == 32, "a game after a lesson: the lesson's words are gone")
	g.home.go_home()       # loads the scene again
	await _wait(func(): return current_scene != null and is_instance_valid(current_scene) and current_scene.get("_show") == true, 15.0)
	check(current_scene != null and current_scene.get("_show") == true, "the Landing's battle again")
	await _sets_on_screen(current_scene)

## The SETS card on the real screen, with a made-up paid set and made-up facts (no store in a test).
## The bug-test pass: a WHOLE game against the computer at every level, in both views, on the real screen, at each
## animation speed and with every shipped set (`-- levels <seed>`; several minutes). A bot sits in the player's
## chair and taps squares as a player does: against Easy it plays like Hard (the player wins), against Hard like
## Easy (the player loses), against Normal like Normal. Each game is left and resumed once from its save.
## `part` 1 or 2: only the first or the last three of the six games, so that the halves can run side by side; 0 = all.
## The seed also says which set comes first: 1 and 3 together show all eight.
func _levels(seed_value: int, part: int = 0) -> void:
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	change_scene_to_file("res://scenes/games/chess_3d/chess_3d.tscn")
	await _wait(func(): return current_scene != null and current_scene.get("home") != null, 20.0)
	var g = current_scene
	if g.info and g.info.has_method("close"):
		g.info.close()
	var keys := ["white_win", "white_draw", "white_loss", "black_win", "black_draw", "black_loss"]
	var total := func() -> int:
		var n := 0
		for k in keys:
			n += g.progress.record(k)
		return n
	var sets: Array = Sets.all().map(func(m): return str(m.id))
	var ends := {}
	var n_game := -1
	var first := true
	g.pick_clock(0)
	for lv in g.LEVELS.size():
		for flat in [false, true]:
			n_game += 1
			if part > 0 and n_game / 3 != part - 1:
				continue
			var what := "%s, %s view" % [g.LEVELS[lv], "2D" if flat else "3D"]
			var army: int = 1 if n_game % 2 == 0 else -1
			var set_id := str(sets[(n_game + seed_value - 1) % sets.size()])
			var before: int = total.call()
			g.pick_army(army)
			g._trial_next = "" if set_id == Sets.BASIC else set_id
			if first:
				first = false
				g.home.play_now(g.start_cpu.bind(lv))
			else:
				g.end_dialog.visible = false
				g.start_cpu(lv)
			await _wait(func(): return g.playing, 5.0)
			g._pick_view(1 if flat else 0)
			g._pick_anim(n_game % 3)
			check(g.playing and g.game.level == lv and g.view_2d == flat and str(World.Figure.kit.id) == set_id, what + ": the game runs, set " + set_id)
			var bot: int = 2 - lv
			var plies := 0
			var resumed := false
			var started := Time.get_ticks_msec()
			while g.playing and plies < 170:
				if not await _wait(func(): return g._my_turn() or not g.playing, 60.0):
					check(false, what + ": stuck waiting for the computer at move %d" % g.moves.size())
					break
				if not g.playing:
					break
				if not resumed and g.moves.size() >= 12:      # away and back: the save gives the same game
					resumed = true
					var fen: String = g.engine.to_fen()
					var list: Array = g.moves.duplicate()
					g._save_game()
					g._load_saved_game()
					check(g.engine.to_fen() == fen and g.moves == list and g.playing and g.game.level == lv, what + ": left and resumed, the same game")
					await _wait(func(): return g._my_turn(), 10.0)
				var mv: Dictionary = g.engine.clone().cpu_move(bot, rng)
				var had: int = g.moves.size()
				g._on_square(mv.from)
				g._on_square(mv.to)
				if g.promo_dialog.visible:
					g._promote(int(mv.get("promo", E.QUEEN)))
				check(g.moves.size() == had + 1, what + ": the tapped move %d is played" % (had + 1))
				if g.moves.size() != had + 1:
					break
				plies += 1
			if g.playing:                                       # a game that will not end: the player gives up
				await _wait(func(): return g._my_turn(), 60.0)
				g._on_resign()
				g.ask_dialog.visible = false
				g._ask_done()
			await _wait(func(): return g.end_dialog.visible, 30.0)
			if g.stage.busy():
				g.stage.finish()
			var reason: String = g.engine.result_reason
			ends[reason] = int(ends.get(reason, 0)) + 1
			check(g.end_dialog.visible and not g.playing and g.engine.game_over, what + ": the game ends with its card (%s)" % reason)
			check(total.call() == before + (0 if g.helped else 1), what + ": counted once")
			if flat:
				same_flat(g.flat, g.engine, what + ": the last position")
			else:
				same(g.world, g.engine, what + ": the last position")
			print("  %s: %d moves, %s, winner %d, as %s, set %s, speed %s, %.0f s" % [what, g.moves.size(), reason, g.engine.winner,
				"light" if army == 1 else "dark", set_id, g.ANIMS[n_game % 3], (Time.get_ticks_msec() - started) / 1000.0])
	g.end_dialog.visible = false
	g._pick_view(0)
	g._pick_anim(0)
	print("endings seen: ", ends)

## Every special move and every way a game ends, tapped on the real screen in both views (`-- ends`): two players
## on one phone from a set position, so nothing waits for the computer.
func _ends() -> void:
	change_scene_to_file("res://scenes/games/chess_3d/chess_3d.tscn")
	await _wait(func(): return current_scene != null and current_scene.get("home") != null, 20.0)
	var g = current_scene
	if g.info and g.info.has_method("close"):
		g.info.close()
	# [what, position ("" = the start), the taps, how it ends ("" = it goes on), winner, a square and the piece on it]
	var cases := [
		["checkmate", "", ["f2f3", "e7e5", "g2g4", "d8h4"], "checkmate", E.BLACK, "", 0],
		["stalemate", "7k/8/5QK1/8/8/8/8/8 w - - 0 1", ["f6f7"], "stalemate", 0, "", 0],
		["the same position three times", "", ["g1f3", "g8f6", "f3g1", "f6g8", "g1f3", "g8f6", "f3g1", "f6g8"], "draw_repetition", 0, "", 0],
		["fifty moves", "8/8/4k3/8/8/4K3/8/R7 w - - 98 60", ["a1a2", "e6e7"], "draw_50move", 0, "", 0],
		["too little to mate", "8/8/4k3/8/8/8/1r2K3/B7 w - - 0 1", ["a1b2"], "draw_insufficient_material", 0, "", 0],
		# the rook that has just castled looks down the file the other king would cross: each army castles its own way
		["castling: light short, dark long", "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", ["e1g1", "e8c8"], "", 0, "d8", E.ROOK],
		["castling: light long, dark short", "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", ["e1c1", "e8g8"], "", 0, "f8", E.ROOK],
		["taking in passing", "4k3/3p4/8/4P3/8/8/8/4K3 b - - 0 1", ["d7d5", "e5d6"], "", 0, "d5", 0],
		# the dark pawn keeps the game alive: a bishop or a knight alone cannot mate, and that is a draw at once
		["a pawn becomes a queen", "8/P6k/8/8/8/7p/8/K7 w - - 0 1", ["a7a8q"], "", 0, "a8", E.QUEEN],
		["a pawn becomes a rook", "8/P6k/8/8/8/7p/8/K7 w - - 0 1", ["a7a8r"], "", 0, "a8", E.ROOK],
		["a pawn becomes a bishop", "8/P6k/8/8/8/7p/8/K7 w - - 0 1", ["a7a8b"], "", 0, "a8", E.BISHOP],
		["a pawn becomes a knight", "8/P6k/8/8/8/7p/8/K7 w - - 0 1", ["a7a8n"], "", 0, "a8", E.KNIGHT],
		["a pawn becomes a lone knight: a draw", "8/P6k/8/8/8/8/8/K7 w - - 0 1", ["a7a8n"], "draw_insufficient_material", 0, "", 0],
		["the dark pawn becomes a queen", "k7/8/8/8/8/8/p6K/8 b - - 0 1", ["a2a1q"], "", 0, "a1", E.QUEEN],
	]
	var first := true
	for flat in [false, true]:
		for speed in ([0, 2] if not flat else [0]):
			for c in cases:
				var what := "%s, %s view%s" % [c[0], "2D" if flat else "3D", ", animation off" if speed == 2 else ""]
				g.end_dialog.visible = false
				g.last_mode = "local"
				var cfg := {"mode": "local", "fen": c[1], "side": E.WHITE, "clock_limit": 0, "increment": 0}
				if first:                       # off the Landing, as PLAY does: the tree is paused under it
					first = false
					g.home.play_now(g._start.bind(cfg))
				else:
					g._start(cfg)
				await _wait(func(): return g.playing, 5.0)
				g._pick_view(1 if flat else 0)
				g._pick_anim(speed)
				check(g.playing and g.game.mode == "local", what + ": the board is set")
				var all_played := true
				for u in c[2]:
					if not await _wait(func(): return g._my_turn(), 20.0):
						all_played = false
						break
					var m := E.parse_uci(u)
					var had: int = g.moves.size()
					g._on_square(m.from)
					g._on_square(m.to)
					if g.promo_dialog.visible:
						g._promote(int(m.get("promo", E.QUEEN)))
					elif u.length() == 5:
						check(false, what + ": no card asks what the pawn becomes")
					all_played = all_played and g.moves.size() == had + 1
				check(all_played, what + ": every tap is a move")
				if str(c[3]) != "":
					await _wait(func(): return g.end_dialog.visible, 30.0)
					check(g.end_dialog.visible and not g.playing and g.engine.result_reason == str(c[3]) and g.engine.winner == int(c[4]),
						what + ": it ends (%s, winner %d)" % [g.engine.result_reason, g.engine.winner])
				else:
					await _wait(func(): return not g.stage.busy(), 30.0)
					check(g.playing and not g.engine.game_over, what + ": the game goes on")
					var sq: Vector2i = E.square_from_name(str(c[5]))
					check(absi(int(g.engine.board[sq.x][sq.y])) == int(c[6]), what + ": %s holds piece %d, got %d" % [c[5], c[6], g.engine.board[sq.x][sq.y]])
				if g.stage.busy():
					g.stage.finish()
				if flat:
					same_flat(g.flat, g.engine, what)
				else:
					same(g.world, g.engine, what)
				if g.slot_id != "":
					g.shelf.drop(g.slot_id)
					g.slot_id = ""
	g.playing = false
	g.end_dialog.visible = false
	g._pick_view(0)
	g._pick_anim(0)

func _sets_on_screen(g) -> void:
	var tmp := "user://test_chess_3d_sets2"
	_fixture(tmp, "paid", {"name": "Paid", "name_es": "De pago", "order": 5, "recolour": false, "board": {"light": "c9d6c0", "dark": "31402f"},
		"unlock": [{"type": "purchase"}, {"type": "ownsGame", "game": "ink_ninja"}, {"type": "achievement", "game": "crypt_crawler", "flag": "story"}]})
	Sets.roots = [Sets.ROOT, tmp]
	Sets.reset()
	var W = g.Wardrobe
	var Figure = World.Figure
	W.facts_test = {"fresh": true, "items": {}, "games": {}, "flags": {}, "live": {"ink_ninja": true}, "day": "06-15"}
	g.progress.lock_set("paid")
	g.progress.use_set("basic")
	check(g.wardrobe.sync(false).is_empty() and not g.wardrobe.usable("paid") and g.wardrobe.usable("basic"), "a set nobody gave is locked; the basic set is open")
	check(g.find_child("Sets", true, false) != null, "the Landing has the SETS button")
	g.wardrobe.open()
	var card: Node = g.wardrobe.body
	await process_frame
	check(g.wardrobe.page == "basic" and card.find_child("set_basic", true, false) != null and card.find_child("set_paid", true, false) == null,
		"the card opens on the set in use, one set at a time")
	check(card.find_child("use_basic", true, false) != null and card.find_child("use_basic", true, false).disabled and card.find_child("buy_basic", true, false) == null,
		"the basic set is the one in use, with nothing to buy")
	check(card.find_child("prev", true, false) != null and card.find_child("next", true, false) != null, "arrows turn to the other sets")
	card.find_child("next", true, false).pressed.emit()
	await process_frame
	await process_frame
	check(g.wardrobe.page == str(Sets.all()[1].id) and card.find_child("set_basic", true, false) == null, "the arrow turns to the next set")
	g.wardrobe.show_set("paid")
	await process_frame
	await process_frame
	check(card.find_child("buy_paid", true, false) != null and card.find_child("try_paid", true, false) != null and card.find_child("use_paid", true, false) == null,
		"a locked set offers Buy and Try, not Use")
	var m: Dictionary = Sets.manifest("paid")
	var lines: Array = Sets.entries(m).map(func(e): return g.wardrobe.way_text(e, m, W.facts_test, false))
	check(lines.size() == 3 and str(lines[1][0]).contains("Ink Ninja") and not bool(lines[1][1]), "the card says: free if you own the linked game")
	check(str(lines[2][0]).contains("coming soon") and str(lines[2][0]).contains("Crypt Crawler"), "a linked game that is not out reads 'coming soon'")
	# try it for one game
	g.wardrobe._try("paid")
	await _wait(func(): return g.playing and g.trial_set == "paid", 5.0)
	check(g.playing and g.trial_set == "paid" and str(Figure.kit.id) == "paid" and g.game.mode == "cpu", "trying a set: one game against the computer, with it on the board")
	check(g.progress.set_id() == "basic" and not g.wardrobe.usable("paid"), "trying gives nothing to keep")
	check(g.world._board_mat.get_shader_parameter("light_a") != null, "the set's own board is on the table")
	g.start_two()
	check(g.trial_set == "" and str(Figure.kit.id) == "basic" and g.world.figures.size() == 32, "the next game is back on the player's own set")
	# bought
	W.facts_test.items = {"chess_set_paid": true}
	var opened: Array = g.wardrobe.sync(false)
	check(opened == ["paid"] and g.wardrobe.usable("paid") and str(g.progress.set_record("paid").get("how", "")) == "purchase", "bought: open, and kept with how it was got")
	check(g.wardrobe.sync(false).is_empty(), "asked again: nothing new")
	g.wardrobe._use("paid")
	check(g.progress.set_id() == "paid" and str(Figure.kit.id) == "paid" and g.world.figures.size() == 32, "Use puts it on the board")
	lines = Sets.entries(m).map(func(e): return g.wardrobe.way_text(e, m, W.facts_test, true))
	check(bool(lines[0][1]) and not bool(lines[1][1]), "the card marks the way it was got")
	# no answer from the store: the last word holds; a refund: locked again
	W.facts_test.items = {}
	W.facts_test.fresh = false
	g.wardrobe.sync(false)
	check(g.wardrobe.usable("paid") and g.progress.set_id() == "paid", "offline, a bought set stays")
	W.facts_test.fresh = true
	g.wardrobe.sync(false)
	check(not g.wardrobe.usable("paid") and g.progress.set_id() == "basic" and str(Figure.kit.id) == "basic", "refunded: locked again, and the board is back on the basic set")
	# the linked game, then its badge
	W.facts_test.games = {"ink_ninja": true}
	opened = g.wardrobe.sync(false)          # every set that game opens: the made-up one and the Ink Clan
	check(opened.has("paid") and str(g.progress.set_record("paid").how) == "ownsGame", "owning the linked game opens it")
	check(not Sets.has("ninja") or (opened.has("ninja") and g.wardrobe.usable("ninja")), "and the shipped set that names the same game")
	lines = Sets.entries(m).map(func(e): return g.wardrobe.way_text(e, m, W.facts_test, true))
	check(bool(lines[1][1]) and str(lines[0][0]).contains("Buy") and not bool(lines[0][1]), "got another way: the purchase line is no longer the way in")
	W.facts_test.flags = {"crypt_crawler/story": true}
	g.wardrobe.sync(false)
	check(str(g.progress.set_record("paid").how) == "achievement", "earned as well: kept as earned")
	W.facts_test.games = {}
	W.facts_test.flags = {}
	g.wardrobe.sync(false)
	check(g.wardrobe.usable("paid"), "an earned set stays for good")
	# a set that is gone from the pack: the board falls back
	g.wardrobe._use("paid")
	Sets.roots = [Sets.ROOT]
	Sets.reset()
	g.wardrobe.sync(false)
	check(g.progress.set_id() == "basic" and str(Figure.kit.id) == "basic", "a set that no longer exists: back to the basic set")
	for id in ["paid", "ninja", "crypt"]:
		g.progress.lock_set(id)
	W.facts_test = {}
	for file in DirAccess.get_files_at(tmp.path_join("paid")):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp.path_join("paid").path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp.path_join("paid")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))

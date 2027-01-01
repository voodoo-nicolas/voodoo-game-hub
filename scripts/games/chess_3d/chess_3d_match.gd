extends RefCounted

## Chess 3D: one game of chess as data and events. No nodes, no drawing: the 3D view, the flat view, the
## sounds and the stats all listen to the same events (owner 2026-12-31: "zero rendering code in the engine.
## It emits events: move, capture(attacker, victim), check, castle, promote, mate, draw").
## Rules: chess_3d_engine.gd. Tested without a window: tools/test_chess_3d.gd -- match.
##
## A move gives ONE turn: {"ply", "side", "uci", "san", "events": [event, ...]}, and every event in it is also
## sent on its own signal, in this order:
##   move     {"type", "piece", "from", "to"}
##   capture  {"type", "attacker", "victim", "from", "square", "en_passant"}   (square = where the victim stood)
##   castle   {"type", "king_side", "rook_from", "rook_to"}
##   promote  {"type", "square", "into"}
##   check    {"type", "king"}                                                 (not sent with a mate)
##   mate     {"type", "winner"}
##   draw     {"type", "reason"}
## `piece`, `attacker`, `victim` are the engine's signed pieces (+ White, - Black), squares Vector2i(row, column).
## `ended` follows every end, also the ones that are no move: resigning, an agreed draw, a clock running out.

const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
const NONE := Vector2i(-1, -1)
const SAVE_VERSION := 2

signal moved(ev: Dictionary)
signal captured(ev: Dictionary)
signal castled(ev: Dictionary)
signal promoted(ev: Dictionary)
signal checked(ev: Dictionary)
signal mated(ev: Dictionary)
signal drawn(ev: Dictionary)
## The whole move at once, after its single events: what a view stages.
signal turn(t: Dictionary)
## Every end of a game: the winner (engine's WHITE / BLACK, 0 = a draw) and the engine's reason.
signal ended(winner: int, reason: String)
## The position jumped (a take-back, a loaded game): a view shows the board afresh.
signal rewound

var engine: E
## "cpu" = against the computer; "local" = two players on one phone.
var mode := "cpu"
var level := 1
## Against the computer: the player's army. On one phone: the army that starts at the bottom.
var side := E.WHITE
## "" = the usual start; else the position the game began from.
var start_fen := ""
## The game's moves from the start: "e2e4", "e7e8q"; and the same in notation ("e4", "e8=Q+").
var ucis: Array = []
var sans: Array = []
## A hint or a take-back was used: the game counts for no win.
var helped := false
var takebacks := 0
## Seconds each side starts with (0 = no limit: the clocks count up) and seconds added per move.
var clock_limit := 0
var increment := 0
var clocks := {E.WHITE: 0.0, E.BLACK: 0.0}
## The last move's turn ({} before the first move and after a rewind to the start).
var last := {}

func _init() -> void:
	engine = E.new()
	engine.reset()

# ---------- starting ----------

## A new game. cfg: mode, level, side, fen, clock_limit, increment (all optional).
func start(cfg: Dictionary = {}) -> void:
	mode = "local" if str(cfg.get("mode", "cpu")) == "local" else "cpu"
	level = clampi(int(cfg.get("level", level)), 0, 2)
	side = E.BLACK if int(cfg.get("side", E.WHITE)) < 0 else E.WHITE
	start_fen = str(cfg.get("fen", ""))
	if start_fen != "" and not bool(cfg.get("free", false)) and not E.is_valid_fen(start_fen):   # "free": a lesson board, kings or not
		start_fen = ""
	clock_limit = maxi(0, int(cfg.get("clock_limit", 0)))
	increment = maxi(0, int(cfg.get("increment", 0)))
	helped = false
	takebacks = 0
	_to_start()
	reset_clocks()
	rewound.emit()

func _to_start() -> void:
	engine = E.new()
	if start_fen != "":
		engine.load_fen(start_fen)
	else:
		engine.reset()
	ucis = []
	sans = []
	last = {}

func reset_clocks() -> void:
	var t := float(clock_limit)
	clocks = {E.WHITE: t, E.BLACK: t}

# ---------- questions ----------

func over() -> bool:
	return engine.game_over

func to_move() -> int:
	return engine.current_player

func vs_computer() -> bool:
	return mode == "cpu"

## May a person move the pieces of the side to move?
func human_to_move() -> bool:
	return not engine.game_over and (mode == "local" or engine.current_player == side)

func computer_to_move() -> bool:
	return not engine.game_over and mode == "cpu" and engine.current_player != side

## The move number as players count it (both sides' moves make one).
func move_number() -> int:
	return ucis.size() / 2 + 1

# ---------- a move ----------

## Plays a legal move of the side to move. Returns its turn, or {} when the move is not legal.
func play(from: Vector2i, to: Vector2i, promo: int = E.QUEEN) -> Dictionary:
	if engine.game_over:
		return {}
	if promo < E.KNIGHT or promo > E.QUEEN:
		promo = E.QUEEN
	var mover := engine.current_player
	var san := engine.san(from, to, promo)
	var r: Dictionary = engine.move(from, to, promo)
	if not r.valid:
		return {}
	var rec: Dictionary = engine.move_history[-1]
	ucis.append(E.uci(from, to, promo if r.promotes else 0))
	sans.append(san + engine.san_suffix())
	if clock_limit > 0 and increment > 0 and not engine.game_over:
		clocks[mover] += increment
	var events: Array = [{"type": "move", "piece": int(rec.piece), "from": from, "to": to}]
	if int(rec.captured_piece) != 0:
		events.append({"type": "capture", "attacker": int(rec.piece), "victim": int(rec.captured_piece), "from": from,
			"square": rec.captured_square, "en_passant": bool(rec.is_en_passant)})
	if rec.is_castle:
		events.append({"type": "castle", "king_side": to.y == 6, "rook_from": rec.castle_rook_from, "rook_to": rec.castle_rook_to})
	if r.promotes:
		events.append({"type": "promote", "square": to, "into": promo})
	if engine.game_over:
		if engine.result_reason == "checkmate":
			events.append({"type": "mate", "winner": engine.winner})
		else:
			events.append({"type": "draw", "reason": engine.result_reason})
	elif engine.is_in_check(engine.current_player):
		events.append({"type": "check", "king": engine.find_king(engine.current_player)})
	last = {"ply": ucis.size(), "side": mover, "uci": ucis[-1], "san": sans[-1], "events": events}
	for ev in events:
		match str(ev.type):
			"move": moved.emit(ev)
			"capture": captured.emit(ev)
			"castle": castled.emit(ev)
			"promote": promoted.emit(ev)
			"check": checked.emit(ev)
			"mate": mated.emit(ev)
			"draw": drawn.emit(ev)
	turn.emit(last)
	if engine.game_over:
		ended.emit(engine.winner, engine.result_reason)
	return last

## A move as text: "e2e4", "e7e8n".
func play_uci(u: String) -> Dictionary:
	var m := E.parse_uci(u)
	if m.is_empty():
		return {}
	return play(m.from, m.to, m.promo if m.promo > 0 else E.QUEEN)

## One event of a turn by its type, or {}.
static func event_of(t: Dictionary, type: String) -> Dictionary:
	for ev in t.get("events", []):
		if str(ev.type) == type:
			return ev
	return {}

# ---------- ends that are no move ----------

func resign(player: int) -> void:
	if engine.game_over:
		return
	engine.resign(player)
	ended.emit(engine.winner, engine.result_reason)

func agree_draw() -> void:
	if engine.game_over:
		return
	engine.agree_draw()
	drawn.emit({"type": "draw", "reason": engine.result_reason})
	ended.emit(0, engine.result_reason)

## Runs the clock of the side to move. With a limit it counts down and, at zero, ends the game (a loss, or a
## draw when the other side has nothing left to mate with); without one it counts the time used.
## The first move starts the clocks.
func tick(dt: float) -> void:
	if engine.game_over or ucis.is_empty():
		return
	var p := engine.current_player
	if clock_limit <= 0:
		clocks[p] += dt
		return
	clocks[p] = maxf(0.0, clocks[p] - dt)
	if clocks[p] <= 0.0:
		engine.flag_fall(p)
		if engine.winner == 0:
			drawn.emit({"type": "draw", "reason": engine.result_reason})
		ended.emit(engine.winner, engine.result_reason)

# ---------- take-back ----------

## How many half-moves a take-back undoes now: against the computer back to the player's last own turn,
## on one phone the last move. 0 = nothing to take back.
func takeback_size() -> int:
	var n := 1
	if mode == "cpu":
		n = 2 if engine.current_player == side else 1
		if engine.game_over and engine.current_player == side:
			n = 2          # the computer's move ended it: back to before my move
		elif engine.game_over:
			n = 1          # my move ended it
	if ucis.size() < n:
		return 0
	if mode == "cpu" and (ucis.size() - n) % 2 != _first_mover_offset():
		return 0       # it would leave the computer to move from a position it already answered
	return n

## Who made the game's first move: White, unless it began from a set-up position with Black to move.
func first_to_move() -> int:
	if start_fen == "":
		return E.WHITE
	var e := E.new()
	e.load_fen(start_fen)
	return e.current_player

## 0 when the player's side makes the even half-moves (0, 2, ...), 1 when the odd ones.
func _first_mover_offset() -> int:
	return 0 if first_to_move() == side else 1

func take_back() -> bool:
	var n := takeback_size()
	if n <= 0:
		return false
	takebacks += 1
	helped = true
	rebuild(ucis.size() - n)
	return true

## The game again from its start up to half-move `k`. Clocks stay as they are.
func rebuild(k: int) -> void:
	var keep: Array = ucis.slice(0, clampi(k, 0, ucis.size()))
	_replay(keep)
	rewound.emit()

## Plays `list` from the start without sending events; stops at the first move that is not legal.
func _replay(list: Array) -> void:
	_to_start()
	for u in list:
		var m := E.parse_uci(str(u))
		if m.is_empty():
			break
		var promo: int = m.promo if m.promo > 0 else E.QUEEN
		var san := engine.san(m.from, m.to, promo)
		if not engine.move(m.from, m.to, promo).valid:
			break
		ucis.append(str(u))
		sans.append(san + engine.san_suffix())
	last = {}
	if not ucis.is_empty():
		var m2 := E.parse_uci(str(ucis[-1]))
		last = {"ply": ucis.size(), "side": -engine.current_player, "uci": ucis[-1], "san": sans[-1],
			"events": [{"type": "move", "piece": int(engine.board[m2.to.x][m2.to.y]), "from": m2.from, "to": m2.to}]}

# ---------- save ----------

## Everything needed to go on later (JSON-safe). The position is not stored: the moves are played again.
func to_save() -> Dictionary:
	return {"v": SAVE_VERSION, "mode": mode, "level": level, "side": side, "fen": start_fen, "moves": ucis.duplicate(),
		"helped": helped, "takebacks": takebacks, "clock_limit": clock_limit, "increment": increment,
		"clocks": [clocks[E.WHITE], clocks[E.BLACK]]}

## False when `d` is no saved game. Saves from before the match layer (moves, level, side, helped) load too.
func from_save(d) -> bool:
	if not d is Dictionary or not d.get("moves") is Array:
		return false
	mode = "local" if str(d.get("mode", "cpu")) == "local" else "cpu"
	level = clampi(int(d.get("level", 1)), 0, 2)
	side = E.BLACK if int(d.get("side", 1)) < 0 else E.WHITE
	start_fen = str(d.get("fen", ""))
	if start_fen != "" and not E.is_valid_fen(start_fen):
		start_fen = ""
	helped = bool(d.get("helped", false))
	takebacks = int(d.get("takebacks", 0))
	clock_limit = maxi(0, int(d.get("clock_limit", 0)))
	increment = maxi(0, int(d.get("increment", 0)))
	_replay(d.moves)
	reset_clocks()
	var c = d.get("clocks", [])
	if c is Array and c.size() == 2:
		clocks = {E.WHITE: float(c[0]), E.BLACK: float(c[1])}
	rewound.emit()
	return true

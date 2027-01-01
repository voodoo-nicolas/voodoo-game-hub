extends RefCounted

## Chess 3D's rules and computer player. Copied from Chess (scripts/games/chess/chess_engine.gd) and, since
## 2026-12-31 (owner: the two games share nothing), its own file: a change here never touches Chess, and the
## other way round. Proven by tools/test_chess_3d.gd -- rules (perft counts + known positions).
## Differs from Chess's in: position_key (an en-passant square counts only when a pawn can take there) and
## cpu_move (the computer may promote to a knight or a rook; the answer carries "promo").

## Signed-int board: 0 empty, positive = White, negative = Black, magnitude =
## piece type. Row 0 is Black's back rank, row 7 is White's -- White moves
## "up" (decreasing row) toward row 0, mirroring Checkers' P1-at-the-bottom
## convention (White = player 1 = positive).
const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6

const WHITE := 1
const BLACK := -1

const KNIGHT_OFFSETS := [
	Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, -2), Vector2i(-1, 2),
	Vector2i(1, -2), Vector2i(1, 2), Vector2i(2, -1), Vector2i(2, 1),
]
const KING_OFFSETS := [
	Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1),
	Vector2i(0, -1), Vector2i(0, 1),
	Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
]
const BISHOP_DIRS := [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]
const ROOK_DIRS := [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]

var board: Array = []  # 8x8 ints
var current_player: int = WHITE
var castling_rights: Dictionary = {}  # "K","Q","k","q" -> bool
var en_passant_target: Vector2i = Vector2i(-1, -1)
var halfmove_clock: int = 0
var move_history: Array = []
var game_over: bool = false
var winner: int = 0  # 0 = none/draw, else WHITE or BLACK
var result_reason: String = ""  # "checkmate" | "stalemate" | "draw_50move" | "draw_insufficient_material" | "draw_repetition"
## How many times each position (see position_key) has occurred, for the
## threefold-repetition draw.
var position_counts: Dictionary = {}

func reset() -> void:
	board = []
	for r in range(8):
		var row: Array = []
		for c in range(8):
			row.append(0)
		board.append(row)

	var back_rank := [ROOK, KNIGHT, BISHOP, QUEEN, KING, BISHOP, KNIGHT, ROOK]
	for c in range(8):
		board[0][c] = -back_rank[c]
		board[1][c] = -PAWN
		board[6][c] = PAWN
		board[7][c] = back_rank[c]

	current_player = WHITE
	castling_rights = {"K": true, "Q": true, "k": true, "q": true}
	en_passant_target = Vector2i(-1, -1)
	halfmove_clock = 0
	move_history = []
	game_over = false
	winner = 0
	result_reason = ""
	position_counts = {}
	record_position()

## Same pieces on the same squares, same side to move, same castling and
## en-passant rights = the same position for repetition purposes.
func position_key() -> String:
	return "%s|%d|%s|%s" % [str(board), current_player, str(castling_rights), str(_en_passant_open())]

## The en-passant square, but only when the side to move has a pawn that may really take there. Two positions
## that differ only in a square nobody can use are the same position for the repetition rule.
func _en_passant_open() -> Vector2i:
	var ep := en_passant_target
	if ep.x < 0:
		return ep
	var dir: int = -1 if current_player == WHITE else 1
	var r: int = ep.x - dir
	for dc in [-1, 1]:
		var c: int = ep.y + dc
		if not _in_bounds(r, c) or board[r][c] != PAWN * current_player:
			continue
		var m := _blank_move(ep)
		m.is_capture = true
		m.is_en_passant = true
		var rec: Dictionary = _make_move_raw(Vector2i(r, c), m, QUEEN)
		var safe := not is_in_check(current_player)
		_unmake_move_raw(rec)
		if safe:
			return ep
	return Vector2i(-1, -1)

func record_position() -> void:
	var key := position_key()
	position_counts[key] = int(position_counts.get(key, 0)) + 1

func _in_bounds(r: int, c: int) -> bool:
	return r >= 0 and r < 8 and c >= 0 and c < 8

func _owner(v: int) -> int:
	if v == 0:
		return 0
	return WHITE if v > 0 else BLACK

## Public alias of _owner() for UI code -- e.g. deciding if a tapped square
## holds a piece belonging to the side to move.
func owner_of(v: int) -> int:
	return _owner(v)

## Public alias of _find_king() for UI code -- e.g. highlighting a king that's
## in check.
func find_king(player: int) -> Vector2i:
	return _find_king(player)

func _piece_type(v: int) -> int:
	return absi(v)

# ---------- pseudo-legal move generation ----------
# Each move is {to, is_capture, is_en_passant, is_castle, is_double_step, promotes}.
# None of this filters for king safety -- legal_moves_for() does that.

func _pseudo_legal_moves_for(r: int, c: int) -> Array:
	var v: int = board[r][c]
	if v == 0:
		return []
	var owner: int = _owner(v)
	var ptype: int = _piece_type(v)
	var moves: Array = []

	match ptype:
		PAWN:
			moves = _pawn_moves(r, c, owner)
		KNIGHT:
			for off in KNIGHT_OFFSETS:
				_try_add_step(moves, r, c, off, owner)
		BISHOP:
			_add_sliding_moves(moves, r, c, owner, BISHOP_DIRS)
		ROOK:
			_add_sliding_moves(moves, r, c, owner, ROOK_DIRS)
		QUEEN:
			_add_sliding_moves(moves, r, c, owner, BISHOP_DIRS)
			_add_sliding_moves(moves, r, c, owner, ROOK_DIRS)
		KING:
			for off in KING_OFFSETS:
				_try_add_step(moves, r, c, off, owner)
			_add_castle_moves(moves, r, c, owner)

	return moves

func _blank_move(to: Vector2i) -> Dictionary:
	return {"to": to, "is_capture": false, "is_en_passant": false, "is_castle": false, "is_double_step": false, "promotes": false}

func _try_add_step(moves: Array, r: int, c: int, off: Vector2i, owner: int) -> void:
	var nr: int = r + off.x
	var nc: int = c + off.y
	if not _in_bounds(nr, nc):
		return
	var target: int = board[nr][nc]
	if _owner(target) == owner:
		return
	var m := _blank_move(Vector2i(nr, nc))
	m.is_capture = target != 0
	moves.append(m)

func _add_sliding_moves(moves: Array, r: int, c: int, owner: int, dirs: Array) -> void:
	for d in dirs:
		var nr: int = r + d.x
		var nc: int = c + d.y
		while _in_bounds(nr, nc):
			var target: int = board[nr][nc]
			if _owner(target) == owner:
				break
			var m := _blank_move(Vector2i(nr, nc))
			m.is_capture = target != 0
			moves.append(m)
			if target != 0:
				break
			nr += d.x
			nc += d.y

func _pawn_moves(r: int, c: int, owner: int) -> Array:
	var moves: Array = []
	var dir: int = -1 if owner == WHITE else 1
	var start_row: int = 6 if owner == WHITE else 1
	var promo_row: int = 0 if owner == WHITE else 7

	var one_r: int = r + dir
	if _in_bounds(one_r, c) and board[one_r][c] == 0:
		var m := _blank_move(Vector2i(one_r, c))
		m.promotes = one_r == promo_row
		moves.append(m)
		var two_r: int = r + dir * 2
		if r == start_row and board[two_r][c] == 0:
			var m2 := _blank_move(Vector2i(two_r, c))
			m2.is_double_step = true
			moves.append(m2)

	for dc in [-1, 1]:
		var nc: int = c + dc
		var nr: int = r + dir
		if not _in_bounds(nr, nc):
			continue
		var target: int = board[nr][nc]
		if target != 0 and _owner(target) != owner:
			var m := _blank_move(Vector2i(nr, nc))
			m.is_capture = true
			m.promotes = nr == promo_row
			moves.append(m)
		elif target == 0 and Vector2i(nr, nc) == en_passant_target:
			var m3 := _blank_move(Vector2i(nr, nc))
			m3.is_capture = true
			m3.is_en_passant = true
			moves.append(m3)

	return moves

func _add_castle_moves(moves: Array, r: int, c: int, owner: int) -> void:
	var back_row: int = 7 if owner == WHITE else 0
	if r != back_row or c != 4:
		return

	var king_flag: String = "K" if owner == WHITE else "k"
	var queen_flag: String = "Q" if owner == WHITE else "q"
	var enemy: int = -owner

	if castling_rights.get(king_flag, false):
		if board[back_row][5] == 0 and board[back_row][6] == 0:
			if not _is_square_attacked(back_row, 4, enemy) and not _is_square_attacked(back_row, 5, enemy) and not _is_square_attacked(back_row, 6, enemy):
				var m := _blank_move(Vector2i(back_row, 6))
				m.is_castle = true
				moves.append(m)

	if castling_rights.get(queen_flag, false):
		if board[back_row][1] == 0 and board[back_row][2] == 0 and board[back_row][3] == 0:
			if not _is_square_attacked(back_row, 4, enemy) and not _is_square_attacked(back_row, 3, enemy) and not _is_square_attacked(back_row, 2, enemy):
				var m := _blank_move(Vector2i(back_row, 2))
				m.is_castle = true
				moves.append(m)

# ---------- attack detection ----------

## Is (r,c) attacked by any of by_player's pieces, on the current board?
## The single shared primitive for check detection and castling legality.
func _is_square_attacked(r: int, c: int, by_player: int) -> bool:
	var pawn_dir: int = -1 if by_player == WHITE else 1
	var pr: int = r - pawn_dir
	for dc in [-1, 1]:
		var pc: int = c + dc
		if _in_bounds(pr, pc) and board[pr][pc] == PAWN * by_player:
			return true

	for off in KNIGHT_OFFSETS:
		var nr: int = r + off.x
		var nc: int = c + off.y
		if _in_bounds(nr, nc) and board[nr][nc] == KNIGHT * by_player:
			return true

	for off in KING_OFFSETS:
		var nr2: int = r + off.x
		var nc2: int = c + off.y
		if _in_bounds(nr2, nc2) and board[nr2][nc2] == KING * by_player:
			return true

	for d in BISHOP_DIRS:
		var nr3: int = r + d.x
		var nc3: int = c + d.y
		while _in_bounds(nr3, nc3):
			var v: int = board[nr3][nc3]
			if v != 0:
				if _owner(v) == by_player and (_piece_type(v) == BISHOP or _piece_type(v) == QUEEN):
					return true
				break
			nr3 += d.x
			nc3 += d.y

	for d in ROOK_DIRS:
		var nr4: int = r + d.x
		var nc4: int = c + d.y
		while _in_bounds(nr4, nc4):
			var v: int = board[nr4][nc4]
			if v != 0:
				if _owner(v) == by_player and (_piece_type(v) == ROOK or _piece_type(v) == QUEEN):
					return true
				break
			nr4 += d.x
			nc4 += d.y

	return false

func _find_king(player: int) -> Vector2i:
	for r in range(8):
		for c in range(8):
			if board[r][c] == KING * player:
				return Vector2i(r, c)
	return Vector2i(-1, -1)

func is_in_check(player: int) -> bool:
	var king_pos: Vector2i = _find_king(player)
	if king_pos.x < 0:
		return false
	return _is_square_attacked(king_pos.x, king_pos.y, -player)

# ---------- make / unmake ----------
# Shared by legal_moves_for()'s king-safety filter and (Phase 3) the AI's
# search tree, so legality-checking and AI search can never disagree.

func _make_move_raw(from: Vector2i, move: Dictionary, promotion_piece: int = QUEEN) -> Dictionary:
	var piece: int = board[from.x][from.y]
	var owner: int = _owner(piece)
	var to: Vector2i = move.to

	var captured_piece: int = 0
	var captured_square := Vector2i(-1, -1)
	if move.is_en_passant:
		captured_square = Vector2i(from.x, to.y)
		captured_piece = board[captured_square.x][captured_square.y]
		board[captured_square.x][captured_square.y] = 0
	elif move.is_capture:
		captured_square = to
		captured_piece = board[to.x][to.y]

	var castle_rook_from := Vector2i(-1, -1)
	var castle_rook_to := Vector2i(-1, -1)
	if move.is_castle:
		var back_row: int = from.x
		if to.y == 6:
			castle_rook_from = Vector2i(back_row, 7)
			castle_rook_to = Vector2i(back_row, 5)
		else:
			castle_rook_from = Vector2i(back_row, 0)
			castle_rook_to = Vector2i(back_row, 3)
		board[castle_rook_to.x][castle_rook_to.y] = board[castle_rook_from.x][castle_rook_from.y]
		board[castle_rook_from.x][castle_rook_from.y] = 0

	var record := {
		"from": from, "to": to, "piece": piece,
		"captured_piece": captured_piece, "captured_square": captured_square,
		"is_castle": move.is_castle, "castle_rook_from": castle_rook_from, "castle_rook_to": castle_rook_to,
		"is_en_passant": move.is_en_passant,
		"promoted": move.promotes,
		"prev_castling_rights": castling_rights.duplicate(),
		"prev_en_passant_target": en_passant_target,
		"prev_halfmove_clock": halfmove_clock,
	}

	board[from.x][from.y] = 0
	board[to.x][to.y] = (promotion_piece * owner) if move.promotes else piece

	_update_castling_rights_after_move(from, piece, captured_piece, captured_square)

	if move.is_double_step:
		en_passant_target = Vector2i((from.x + to.x) / 2, from.y)
	else:
		en_passant_target = Vector2i(-1, -1)

	if _piece_type(piece) == PAWN or move.is_capture:
		halfmove_clock = 0
	else:
		halfmove_clock += 1

	return record

func _unmake_move_raw(record: Dictionary) -> void:
	var from: Vector2i = record.from
	var to: Vector2i = record.to

	if record.is_castle:
		board[record.castle_rook_from.x][record.castle_rook_from.y] = board[record.castle_rook_to.x][record.castle_rook_to.y]
		board[record.castle_rook_to.x][record.castle_rook_to.y] = 0

	board[from.x][from.y] = record.piece
	board[to.x][to.y] = 0
	if record.captured_piece != 0:
		board[record.captured_square.x][record.captured_square.y] = record.captured_piece

	castling_rights = record.prev_castling_rights.duplicate()
	en_passant_target = record.prev_en_passant_target
	halfmove_clock = record.prev_halfmove_clock

func _update_castling_rights_after_move(from: Vector2i, piece: int, captured_piece: int, captured_square: Vector2i) -> void:
	var ptype: int = _piece_type(piece)
	if ptype == KING:
		if piece > 0:
			castling_rights["K"] = false
			castling_rights["Q"] = false
		else:
			castling_rights["k"] = false
			castling_rights["q"] = false
	elif ptype == ROOK:
		_revoke_rook_right(from, piece > 0)
	if captured_piece != 0 and _piece_type(captured_piece) == ROOK:
		_revoke_rook_right(captured_square, captured_piece > 0)

func _revoke_rook_right(square: Vector2i, is_white: bool) -> void:
	var back_row: int = 7 if is_white else 0
	if square.x != back_row:
		return
	if square.y == 0:
		castling_rights[("Q" if is_white else "q")] = false
	elif square.y == 7:
		castling_rights[("K" if is_white else "k")] = false

# ---------- public legality API ----------

func legal_moves_for(r: int, c: int) -> Array:
	var piece: int = board[r][c]
	if piece == 0 or _owner(piece) != current_player:
		return []
	var owner: int = current_player
	var legal: Array = []
	for move in _pseudo_legal_moves_for(r, c):
		var record: Dictionary = _make_move_raw(Vector2i(r, c), move, QUEEN)
		if not is_in_check(owner):
			legal.append(move)
		_unmake_move_raw(record)
	return legal

## {from: Vector2i, move: Dictionary} for every legal move `player` has.
func get_all_legal_moves(player: int) -> Array:
	var out: Array = []
	for r in range(8):
		for c in range(8):
			if _owner(board[r][c]) == player:
				for m in legal_moves_for(r, c):
					out.append({"from": Vector2i(r, c), "move": m})
	return out

func is_promotion_move(from: Vector2i, to: Vector2i) -> bool:
	for m in legal_moves_for(from.x, from.y):
		if m.to == to:
			return m.promotes
	return false

## Returns {valid} or {valid, is_capture, is_en_passant, is_castle, promotes,
## game_over, result_reason, winner}.
func move(from: Vector2i, to: Vector2i, promotion_piece: int = QUEEN) -> Dictionary:
	if game_over:
		return {"valid": false}

	var chosen = null
	for m in legal_moves_for(from.x, from.y):
		if m.to == to:
			chosen = m
			break
	if chosen == null:
		return {"valid": false}

	var record: Dictionary = _make_move_raw(from, chosen, promotion_piece)
	record["promotion_piece"] = promotion_piece if chosen.promotes else 0
	move_history.append(record)

	current_player = -current_player
	record_position()
	_update_game_over_status()

	return {
		"valid": true,
		"is_capture": chosen.is_capture,
		"is_en_passant": chosen.is_en_passant,
		"is_castle": chosen.is_castle,
		"promotes": chosen.promotes,
		"game_over": game_over,
		"result_reason": result_reason,
		"winner": winner,
	}

# ---------- game-over detection ----------

func _update_game_over_status() -> void:
	if get_all_legal_moves(current_player).is_empty():
		game_over = true
		if is_in_check(current_player):
			result_reason = "checkmate"
			winner = -current_player
		else:
			result_reason = "stalemate"
			winner = 0
		return

	if int(position_counts.get(position_key(), 0)) >= 3:
		game_over = true
		result_reason = "draw_repetition"
		winner = 0
		return

	if halfmove_clock >= 100:
		game_over = true
		result_reason = "draw_50move"
		winner = 0
		return

	if _is_insufficient_material():
		game_over = true
		result_reason = "draw_insufficient_material"
		winner = 0
		return

	game_over = false
	result_reason = ""
	winner = 0

## Per-side test: could this side, in principle, ever force checkmate with
## its current material alone (ignoring the opponent's material entirely)?
## If neither side can, the game is an automatic draw. Any pawn/rook/queen is
## always sufficient; among minors, a bishop pair on opposite-colored squares
## or a bishop+knight pair can force mate, but 2+ knights alone or 2+ bishops
## on the same color cannot (this matches the common convention used by
## chess engines/software, e.g. python-chess's is_insufficient_material()).
func _is_insufficient_material() -> bool:
	return not _side_has_mating_material(WHITE) and not _side_has_mating_material(BLACK)

func _side_has_mating_material(player: int) -> bool:
	var bishops_light := 0
	var bishops_dark := 0
	var knights := 0
	for r in range(8):
		for c in range(8):
			var v: int = board[r][c]
			if _owner(v) != player:
				continue
			var ptype: int = _piece_type(v)
			if ptype == PAWN or ptype == ROOK or ptype == QUEEN:
				return true
			if ptype == BISHOP:
				if (r + c) % 2 == 0:
					bishops_dark += 1
				else:
					bishops_light += 1
			elif ptype == KNIGHT:
				knights += 1

	if bishops_light > 0 and bishops_dark > 0:
		return true
	if (bishops_light + bishops_dark) > 0 and knights > 0:
		return true
	return false

# ---------- computer opponent ----------
# Alpha-beta over the same make/unmake the legality filter uses. Depth per
# level is small (GDScript is slow); a short capture-only search at the
# leaves stops it from hanging pieces at the horizon.

const _VALUE := [0, 100, 320, 330, 500, 900, 0]
## Deepest search and thinking time (ms) per level: easy, medium, hard.
## Iterative deepening: when time runs out, the deepest finished search wins.
const _CPU_DEPTH := [1, 3, 5]
const _CPU_BUDGET_MS := [400, 700, 1600]
const _CPU_SLIP := [0.35, 0.05, 0.0]
const _Q_DEPTH := [0, 2, 3]
const _MATE := 100000
## Centre bonus by distance from the middle, for knights, bishops and the queen.
const _CENTRE := [
	[0, 1, 2, 3, 3, 2, 1, 0],
	[1, 3, 4, 5, 5, 4, 3, 1],
	[2, 4, 6, 7, 7, 6, 4, 2],
	[3, 5, 7, 9, 9, 7, 5, 3],
	[3, 5, 7, 9, 9, 7, 5, 3],
	[2, 4, 6, 7, 7, 6, 4, 2],
	[1, 3, 4, 5, 5, 4, 3, 1],
	[0, 1, 2, 3, 3, 2, 1, 0],
]

var _q_limit: int = 0
var _deadline: int = 0
var _aborted: bool = false

func clone():
	var e = get_script().new()
	e.board = []
	for row in board:
		e.board.append(row.duplicate())
	e.current_player = current_player
	e.castling_rights = castling_rights.duplicate()
	e.en_passant_target = en_passant_target
	e.halfmove_clock = halfmove_clock
	e.game_over = game_over
	return e

## {from, to, promo} for the side to move, or {} if it has no move. `promo` is the piece a pawn
## becomes (QUEEN unless a knight or a rook does better: a knight's check, a queen that would
## stalemate). Run it on a clone() -- the game does, in a thread.
func cpu_move(level: int, rng: RandomNumberGenerator) -> Dictionary:
	level = clampi(level, 0, 2)
	var side := current_player
	var moves := _legal_all(side)
	if moves.is_empty():
		return {}
	if rng.randf() < _CPU_SLIP[level]:
		var pick: Dictionary = moves[rng.randi() % moves.size()]
		return {"from": pick.from, "to": pick.move.to, "promo": QUEEN}
	# a promotion is tried as a queen (first, so it wins a tie), a knight and a rook; deeper in the
	# search every promotion is a queen
	var under: Array = []
	for m in moves:
		if m.move.promotes:
			for piece in [KNIGHT, ROOK]:
				under.append({"from": m.from, "move": m.move, "promo": piece})
	moves.append_array(under)
	_q_limit = _Q_DEPTH[level]
	_deadline = Time.get_ticks_msec() + _CPU_BUDGET_MS[level]
	_aborted = false
	_order(moves)
	var chosen: Dictionary = moves[0]
	for depth in range(1, _CPU_DEPTH[level] + 1):
		var best_score := -_MATE * 2
		var best: Array = []
		var alpha := -_MATE * 2
		for m in moves:
			var rec: Dictionary = _make_move_raw(m.from, m.move, int(m.get("promo", QUEEN)))
			var s: int = -_negamax(-side, depth - 1, -_MATE * 2, -alpha + 1, 1)
			_unmake_move_raw(rec)
			if _aborted:
				break
			m["s"] = s
			if s > best_score:
				best_score = s
				best = [m]
			elif s == best_score:
				best.append(m)
			alpha = maxi(alpha, s)
		if _aborted or best.is_empty():
			break
		# among equal moves a queen beats a smaller piece
		var queens := best.filter(func(x): return not x.has("promo"))
		if not queens.is_empty():
			best = queens
		chosen = best[rng.randi() % best.size()]
		if best_score >= _MATE - 100:
			break  # a forced mate: no need to look further
		# the next, deeper pass looks at this pass's best moves first
		moves.sort_custom(func(a, b): return a.get("s", -_MATE * 3) > b.get("s", -_MATE * 3))
	return {"from": chosen.from, "to": chosen.move.to, "promo": int(chosen.get("promo", QUEEN))}

func _negamax(side: int, depth: int, alpha: int, beta: int, ply: int) -> int:
	if _aborted or Time.get_ticks_msec() > _deadline:
		_aborted = true
		return 0
	if depth <= 0:
		return _quiesce(side, alpha, beta, _q_limit)
	var moves := _legal_all(side)
	if moves.is_empty():
		return -_MATE + ply if is_in_check(side) else 0
	_order(moves)
	for m in moves:
		var rec: Dictionary = _make_move_raw(m.from, m.move, QUEEN)
		var s: int = -_negamax(-side, depth - 1, -beta, -alpha, ply + 1)
		_unmake_move_raw(rec)
		if s > alpha:
			alpha = s
		if alpha >= beta:
			break
	return alpha

## Captures only, so a search never stops in the middle of a trade.
func _quiesce(side: int, alpha: int, beta: int, depth: int) -> int:
	if _aborted or Time.get_ticks_msec() > _deadline:
		_aborted = true
		return 0
	var stand := _evaluate(side)
	if depth <= 0 or stand >= beta:
		return maxi(alpha, stand) if stand < beta else stand
	alpha = maxi(alpha, stand)
	var caps: Array = []
	for m in _legal_all(side):
		if m.move.is_capture:
			caps.append(m)
	_order(caps)
	for m in caps:
		var rec: Dictionary = _make_move_raw(m.from, m.move, QUEEN)
		var s: int = -_quiesce(-side, -beta, -alpha, depth - 1)
		_unmake_move_raw(rec)
		if s > alpha:
			alpha = s
		if alpha >= beta:
			break
	return alpha

func _legal_all(side: int) -> Array:
	var out: Array = []
	for r in range(8):
		for c in range(8):
			if _owner(board[r][c]) != side:
				continue
			var from := Vector2i(r, c)
			for m in _pseudo_legal_moves_for(r, c):
				var rec: Dictionary = _make_move_raw(from, m, QUEEN)
				if not is_in_check(side):
					out.append({"from": from, "move": m})
				_unmake_move_raw(rec)
	return out

## Best-first: big captures by small pieces, then promotions, then the rest.
func _order(moves: Array) -> void:
	for m in moves:
		var key := 0
		if m.move.is_capture:
			var victim: int = absi(board[m.move.to.x][m.move.to.y])
			key = 10 * _VALUE[victim if victim > 0 else PAWN] - _VALUE[absi(board[m.from.x][m.from.y])] / 10 + 1000
		if m.move.promotes:
			key += 900
		m["k"] = key
	moves.sort_custom(func(a, b): return a.k > b.k)

## Material plus position, from `side`'s point of view. When one side is
## well ahead with few pieces left, it also gets points for pushing the
## other king to the edge and bringing its own king close (so it can mate).
func _evaluate(side: int) -> int:
	var s := 0
	var material := 0
	var pieces := 0
	var kings := {}
	for r in range(8):
		for c in range(8):
			var v: int = board[r][c]
			if v == 0:
				continue
			var t: int = absi(v)
			var worth: int = _VALUE[t]
			match t:
				PAWN:
					worth += (6 - r if v > 0 else r - 1) * 6 + (4 if c >= 2 and c <= 5 else 0)
				KNIGHT, BISHOP:
					worth += _CENTRE[r][c] * 3
				QUEEN:
					worth += _CENTRE[r][c]
				KING:
					var home: int = 7 if v > 0 else 0
					worth += 15 if r == home and (c <= 2 or c >= 6) else (0 if r == home else -10)
			s += worth if v * side > 0 else -worth
			if t == KING:
				kings[1 if v > 0 else -1] = Vector2i(r, c)
			else:
				pieces += 1
				material += _VALUE[t] * (1 if v * side > 0 else -1)
	if pieces <= 8 and absi(material) >= 300 and kings.size() == 2:
		var strong: int = side if material > 0 else -side
		var weak_k: Vector2i = kings[-strong]
		var strong_k: Vector2i = kings[strong]
		var edge: int = maxi(absi(weak_k.x * 2 - 7), absi(weak_k.y * 2 - 7))  # 1 centre .. 7 edge
		var close: int = 14 - (absi(weak_k.x - strong_k.x) + absi(weak_k.y - strong_k.y))
		var bonus := edge * 10 + close * 4
		s += bonus if strong == side else -bonus
	return s

# ---------- positions as text: FEN, square names, UCI, SAN ----------

const FEN_PIECES := {"p": PAWN, "n": KNIGHT, "b": BISHOP, "r": ROOK, "q": QUEEN, "k": KING}
const FILES := "abcdefgh"
## Letters for Standard Algebraic Notation (a pawn has none).
const SAN_LETTERS := ["", "", "N", "B", "R", "Q", "K"]
## A full set, for counting what each side has lost.
const FULL_SET := {PAWN: 8, KNIGHT: 2, BISHOP: 2, ROOK: 2, QUEEN: 1}
## Material in pawns, the way players count it.
const PIECE_POINTS := [0, 1, 3, 3, 5, 9, 0]

## Sets up a position from FEN: pieces, side to move, castling rights, en
## passant square, halfmove clock (the last three optional). Row 0 of
## `board` is rank 8. Used by the lessons.
func load_fen(fen: String) -> void:
	var parts := fen.strip_edges().split(" ", false)
	board = []
	for r in range(8):
		var row: Array = []
		for c in range(8):
			row.append(0)
		board.append(row)
	var ranks := parts[0].split("/") if parts.size() > 0 else PackedStringArray()
	for r in range(mini(8, ranks.size())):
		var c := 0
		for ch in ranks[r]:
			if ch.is_valid_int():
				c += int(ch)
			elif c < 8:
				var t: int = FEN_PIECES.get(ch.to_lower(), 0)
				board[r][c] = t if ch == ch.to_upper() else -t
				c += 1
	current_player = BLACK if parts.size() > 1 and parts[1] == "b" else WHITE
	var cr: String = parts[2] if parts.size() > 2 else "-"
	castling_rights = {"K": "K" in cr, "Q": "Q" in cr, "k": "k" in cr, "q": "q" in cr}
	en_passant_target = square_from_name(parts[3]) if parts.size() > 3 else Vector2i(-1, -1)
	halfmove_clock = int(parts[4]) if parts.size() > 4 else 0
	move_history = []
	game_over = false
	winner = 0
	result_reason = ""
	position_counts = {}
	record_position()

## "e4" for a square (row 0 = rank 8, column 0 = the a-file).
static func square_name(sq: Vector2i) -> String:
	if sq.x < 0 or sq.x > 7 or sq.y < 0 or sq.y > 7:
		return "-"
	return FILES[sq.y] + str(8 - sq.x)

## The square for "e4", or (-1, -1).
static func square_from_name(n: String) -> Vector2i:
	if n.length() != 2:
		return Vector2i(-1, -1)
	var c := FILES.find(n[0])
	var rank := int(n[1]) if n[1].is_valid_int() else 0
	if c < 0 or rank < 1 or rank > 8:
		return Vector2i(-1, -1)
	return Vector2i(8 - rank, c)

## "e2e4", or "e7e8n" for a promotion to a knight.
static func uci(from: Vector2i, to: Vector2i, promotion_piece: int = 0) -> String:
	var s := square_name(from) + square_name(to)
	if promotion_piece > 0:
		s += str(SAN_LETTERS[promotion_piece]).to_lower()
	return s

## {from, to, promo} for "e2e4" / "e7e8n" (promo 0 = none given), {} if malformed.
static func parse_uci(u: String) -> Dictionary:
	if u.length() < 4:
		return {}
	var from := square_from_name(u.substr(0, 2))
	var to := square_from_name(u.substr(2, 2))
	if from.x < 0 or to.x < 0:
		return {}
	var promo := 0
	if u.length() > 4:
		promo = int(FEN_PIECES.get(u[4].to_lower(), 0))
	return {"from": from, "to": to, "promo": promo}

## Standard Algebraic Notation for a legal move of the side to move, worked
## out BEFORE it is played: "Nbd7", "exd5", "O-O", "e8=Q". Add san_suffix()
## (+ or #) right after playing it. "" if the move isn't legal.
func san(from: Vector2i, to: Vector2i, promotion_piece: int = QUEEN) -> String:
	var piece: int = board[from.x][from.y]
	var chosen = null
	for m in legal_moves_for(from.x, from.y):
		if m.to == to:
			chosen = m
			break
	if chosen == null:
		return ""
	if chosen.is_castle:
		return "O-O" if to.y == 6 else "O-O-O"
	var t := _piece_type(piece)
	if t == PAWN:
		var p: String = (FILES[from.y] + "x") if chosen.is_capture else ""
		p += square_name(to)
		if chosen.promotes:
			p += "=" + str(SAN_LETTERS[promotion_piece])
		return p
	var s: String = SAN_LETTERS[t]
	# Another piece of the same kind that could also go there: name the file,
	# else the rank, else both.
	var other := false
	var same_file := false
	var same_rank := false
	for r in range(8):
		for c in range(8):
			if Vector2i(r, c) == from or board[r][c] != piece:
				continue
			for m in legal_moves_for(r, c):
				if m.to == to:
					other = true
					same_file = same_file or c == from.y
					same_rank = same_rank or r == from.x
	if other:
		if not same_file:
			s += FILES[from.y]
		elif not same_rank:
			s += str(8 - from.x)
		else:
			s += square_name(from)
	if chosen.is_capture:
		s += "x"
	return s + square_name(to)

## "#" if the move just played was checkmate, "+" if check, else "".
func san_suffix() -> String:
	if game_over and result_reason == "checkmate":
		return "#"
	return "+" if is_in_check(current_player) else ""

# ---------- material and captured pieces ----------

## Material in pawns (queen 9, rook 5, bishop and knight 3, pawn 1).
func material(player: int) -> int:
	var n := 0
	for r in range(8):
		for c in range(8):
			if _owner(board[r][c]) == player:
				n += PIECE_POINTS[_piece_type(board[r][c])]
	return n

## The piece types `player` has lost, biggest first, counted from the board
## against a full set (a promoted pawn counts as a pawn gone, not a capture).
func lost_pieces(player: int) -> Array:
	var have := {PAWN: 0, KNIGHT: 0, BISHOP: 0, ROOK: 0, QUEEN: 0}
	for r in range(8):
		for c in range(8):
			var v: int = board[r][c]
			if _owner(v) == player and have.has(_piece_type(v)):
				have[_piece_type(v)] += 1
	var promoted := 0
	for t in [KNIGHT, BISHOP, ROOK, QUEEN]:
		promoted += maxi(0, have[t] - FULL_SET[t])
	var out: Array = []
	for t in [QUEEN, ROOK, BISHOP, KNIGHT]:
		for i in range(maxi(0, FULL_SET[t] - have[t])):
			out.append(t)
	for i in range(maxi(0, FULL_SET[PAWN] - have[PAWN] - promoted)):
		out.append(PAWN)
	return out

# ---------- clocks ----------

## `player`'s clock ran out: the other side wins, unless it has nothing left
## that could ever checkmate -- then it is a draw (the usual rule).
func flag_fall(player: int) -> void:
	game_over = true
	if _side_has_mating_material(-player):
		result_reason = "timeout"
		winner = -player
	else:
		result_reason = "draw_timeout"
		winner = 0

# ---------- evaluation bar and lesson checks ----------

## Every move of the side to move that checkmates at once:
## [{from, to, promo}] (promotions tried as queen and knight).
func mates_in_one() -> Array:
	var side := current_player
	var out: Array = []
	for m in _legal_all(side):
		var promos: Array = [QUEEN, KNIGHT] if m.move.promotes else [QUEEN]
		for p in promos:
			var rec: Dictionary = _make_move_raw(m.from, m.move, p)
			if is_in_check(-side) and _legal_all(-side).is_empty():
				out.append({"from": m.from, "to": m.move.to, "promo": p if m.move.promotes else 0})
			_unmake_move_raw(rec)
	return out

## The other side's replies after a move by the side to move, each with how
## many mates in one the mover then has: [{from, to, mates}]. Empty when the
## move itself ends the game. Leaves the position as it was.
func replies_after(from: Vector2i, to: Vector2i, promotion_piece: int = QUEEN) -> Array:
	var side := current_player
	var chosen = null
	for m in legal_moves_for(from.x, from.y):
		if m.to == to:
			chosen = m
			break
	if chosen == null:
		return []
	var rec: Dictionary = _make_move_raw(from, chosen, promotion_piece)
	var out: Array = []
	for reply in _legal_all(-side):
		var rec2: Dictionary = _make_move_raw(reply.from, reply.move, QUEEN)
		out.append({"from": reply.from, "to": reply.move.to, "mates": mates_in_one().size()})
		_unmake_move_raw(rec2)
	_unmake_move_raw(rec)
	return out

## Does this move force mate in two (or mate at once)? For the lessons: any
## move that does counts, not only the one in the hint.
func forces_mate_in_two(from: Vector2i, to: Vector2i, promotion_piece: int = QUEEN) -> bool:
	for m in mates_in_one():
		if m.from == from and m.to == to:
			return true
	var replies := replies_after(from, to, promotion_piece)
	if replies.is_empty():
		return false  # stalemate, or not a legal move
	for r in replies:
		if int(r.mates) == 0:
			return false
	return true

## How the game stands for the evaluation bar, from White's side:
## {"score": pawns (+1.5 = White is better), "mate": +1 White / -1 Black
## has a mate in one, 0 = none seen}. A short capture search, so a piece
## left hanging shows; it stops after `budget_ms`.
func evaluation(budget_ms: int = 150) -> Dictionary:
	if game_over:
		return {"score": 0.0, "mate": 0, "over": winner}
	var side := current_player
	_deadline = Time.get_ticks_msec() + budget_ms
	_aborted = false
	if _checking_mate(side):
		return {"score": 0.0, "mate": side}
	_aborted = false
	var s: int = _quiesce(side, -_MATE, _MATE, 3)
	if _aborted:
		s = _evaluate(side)
	return {"score": float(s * side) / 100.0, "mate": 0}

## A quick look for a mate in one (within the evaluation's time budget).
func _checking_mate(side: int) -> bool:
	for m in _legal_all(side):
		if Time.get_ticks_msec() > _deadline:
			return false
		var rec: Dictionary = _make_move_raw(m.from, m.move, QUEEN)
		var mate: bool = is_in_check(-side) and _legal_all(-side).is_empty()
		_unmake_move_raw(rec)
		if mate:
			return true
	return false

# ---------- Phase A (2026-11-25): resign, draw by agreement, FEN out, SAN in, PGN ----------

const START_FEN := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

## `player` gives up: the other side wins.
func resign(player: int) -> void:
	game_over = true
	winner = -player
	result_reason = "resign"

## Both players agreed to a draw.
func agree_draw() -> void:
	game_over = true
	winner = 0
	result_reason = "draw_agreed"

## The current position as FEN. `fullmove` is the move number to write.
func to_fen(fullmove: int = 1) -> String:
	var ranks: PackedStringArray = []
	for r in range(8):
		var s := ""
		var empty := 0
		for c in range(8):
			var v: int = board[r][c]
			if v == 0:
				empty += 1
				continue
			if empty > 0:
				s += str(empty)
				empty = 0
			var letter: String = "pnbrqk"[absi(v) - 1]
			s += letter.to_upper() if v > 0 else letter
		if empty > 0:
			s += str(empty)
		ranks.append(s)
	var cr := ""
	for k in ["K", "Q", "k", "q"]:
		if castling_rights.get(k, false):
			cr += k
	return "%s %s %s %s %d %d" % ["/".join(ranks), "w" if current_player == WHITE else "b",
		cr if cr != "" else "-", square_name(en_passant_target), halfmove_clock, maxi(1, fullmove)]

## Is this text a FEN this engine can play from (both kings, 8 ranks)?
static func is_valid_fen(fen: String) -> bool:
	var parts := fen.strip_edges().split(" ", false)
	if parts.is_empty():
		return false
	var ranks := parts[0].split("/")
	if ranks.size() != 8:
		return false
	var kings := {"K": 0, "k": 0}
	for rank in ranks:
		var n := 0
		for ch in rank:
			if ch.is_valid_int():
				n += int(ch)
			elif FEN_PIECES.has(ch.to_lower()):
				n += 1
				if kings.has(ch):
					kings[ch] += 1
			else:
				return false
		if n != 8:
			return false
	if parts.size() > 1 and not parts[1] in ["w", "b"]:
		return false
	return kings.K == 1 and kings.k == 1

## The legal move a SAN token names ("Nf3", "exd5", "O-O", "e8=Q+"), as
## {from, to, promo}; {} if no legal move matches.
func move_from_san(token: String) -> Dictionary:
	var want := token.strip_edges().replace("0-0-0", "O-O-O").replace("0-0", "O-O")
	for ch in ["+", "#", "!", "?"]:
		want = want.replace(ch, "")
	if want == "":
		return {}
	for e in get_all_legal_moves(current_player):
		var promo: int = QUEEN
		if e.move.promotes:
			var eq := want.find("=")
			var letter: String = want.substr(eq + 1, 1) if eq >= 0 else want.right(1)
			promo = int(FEN_PIECES.get(letter.to_lower(), QUEEN))
		var s := san(e.from, e.move.to, promo)
		if s == want or (e.move.promotes and s.replace("=", "") == want.replace("=", "")):
			return {"from": e.from, "to": e.move.to, "promo": promo if e.move.promotes else 0}
	return {}

## PGN result token for a finished (or unfinished) game.
func result_token() -> String:
	if not game_over:
		return "*"
	return "1-0" if winner == WHITE else ("0-1" if winner == BLACK else "1/2-1/2")

## A PGN game: `headers` {name: value} (Seven Tag Roster filled in if
## missing), the moves in SAN, the result token. `fen` = the start position
## when it isn't the usual one.
static func make_pgn(headers: Dictionary, sans: Array, result: String, fen: String = "") -> String:
	var h := {"Event": "Casual game", "Site": "-", "Date": "????.??.??", "Round": "-",
		"White": "White", "Black": "Black", "Result": result}
	for k in headers:
		h[k] = str(headers[k])
	var black_first := false
	if fen != "" and fen != START_FEN:
		h["SetUp"] = "1"
		h["FEN"] = fen
		var fp := fen.split(" ", false)
		black_first = fp.size() > 1 and fp[1] == "b"
	var lines: PackedStringArray = []
	for k in h:
		lines.append("[%s \"%s\"]" % [k, str(h[k]).replace("\"", "'")])
	lines.append("")
	var parts: PackedStringArray = []
	var n := 1
	var fp2 := fen.split(" ", false) if fen != "" else PackedStringArray()
	if fp2.size() > 5 and fp2[5].is_valid_int():
		n = maxi(1, int(fp2[5]))
	var white_turn := not black_first
	if black_first and not sans.is_empty():
		parts.append("%d..." % n)
	for s in sans:
		if white_turn:
			parts.append("%d." % n)
		parts.append(str(s))
		if not white_turn:
			n += 1
		white_turn = not white_turn
	parts.append(result)
	# Wrap the movetext at ~80 characters, as PGN asks.
	var line := ""
	for p in parts:
		if line.length() + p.length() + 1 > 80:
			lines.append(line)
			line = p
		else:
			line = p if line == "" else line + " " + p
	if line != "":
		lines.append(line)
	return "\n".join(lines) + "\n"

## Reads the first game of a PGN: {headers, fen, ucis: ["e2e4"...], sans,
## result} with every move checked by playing it; {} if no move could be
## read and there is no FEN either. Stops at the first move it can't play
## ("error" then says which).
static func parse_pgn(text: String) -> Dictionary:
	var headers := {}
	var body := ""
	for raw in text.split("\n"):
		var ln := raw.strip_edges()
		if ln.begins_with("[") and ln.ends_with("]"):
			var inner := ln.substr(1, ln.length() - 2)
			var sp := inner.find(" ")
			if sp > 0:
				headers[inner.substr(0, sp)] = inner.substr(sp + 1).strip_edges().trim_prefix("\"").trim_suffix("\"")
		elif not ln.begins_with("%"):
			body += ln + " "
	# Drop {comments}, ;comments and (variations).
	var clean := ""
	var depth := 0
	var in_brace := false
	for ch in body:
		if in_brace:
			in_brace = ch != "}"
		elif ch == "{":
			in_brace = true
		elif ch == "(":
			depth += 1
		elif ch == ")":
			depth = maxi(0, depth - 1)
		elif depth == 0:
			clean += ch
	var semi := clean.find(";")
	if semi >= 0:
		clean = clean.substr(0, semi)
	var e = load("res://scripts/games/chess_3d/chess_3d_engine.gd").new()   # its own file, never Chess's
	var fen := str(headers.get("FEN", ""))
	if fen != "" and is_valid_fen(fen):
		e.load_fen(fen)
	else:
		fen = ""
		e.reset()
	var ucis: Array = []
	var sans: Array = []
	var result := str(headers.get("Result", "*"))
	var error := ""
	for tok in clean.split(" ", false):
		var t: String = tok
		if t in ["1-0", "0-1", "1/2-1/2", "*"]:
			result = t
			break
		if t.begins_with("$"):
			continue
		var dot := t.rfind(".")
		if dot >= 0:
			t = t.substr(dot + 1)
		if t == "":
			continue
		var m: Dictionary = e.move_from_san(t)
		if m.is_empty():
			error = t
			break
		var s: String = e.san(m.from, m.to, m.promo if m.promo > 0 else QUEEN)
		e.move(m.from, m.to, m.promo if m.promo > 0 else QUEEN)
		sans.append(s + e.san_suffix())
		ucis.append(uci(m.from, m.to, m.promo))
	if ucis.is_empty() and fen == "":
		return {}
	return {"headers": headers, "fen": fen, "ucis": ucis, "sans": sans, "result": result, "error": error}

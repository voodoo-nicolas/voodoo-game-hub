extends Control

## Chess 3D's 2D view: the classic flat board (copied from Chess's chess_board_view.gd 2026-12-31, its own file since).
## It is the second renderer on the match's events (chess_3d_match.gd); the first is the 3D world (chess_3d_world.gd),
## and both answer to the same calls, so the screen talks to "the stage" and never asks which one it is:
##     show_board(board)   a position, at once
##     play(turn)          one move from its events: the piece slides, a taken piece fades, a beaten king falls
##     set_marks(marks)    square -> Mark (the world's numbers)
##     busy() finish() rush() give_up(winner) set_coords(on)
##     signals tapped(square), settled
## It keeps its own 8x8 copy of the position and changes it only from events: nothing here reads the engine.
## The board is the largest square that fits the Control. Pieces: chess_3d_pieces.gd; looks: chess_3d_styles.gd.

signal tapped(sq: Vector2i)
signal settled

const Pieces = preload("res://scripts/games/chess_3d/chess_3d_pieces.gd")
const SoundLib = preload("res://scripts/games/chess_3d/sound_lib.gd")
const NONE := Vector2i(-1, -1)
enum Mark { NO, PICKED, DOT, RING, LAST, CHECK, HINT, STAR }   # as in chess_3d_world.gd
const KING := 6
const SLIDE := 0.22               # seconds a piece takes at full speed

## Wood (left half) and marble (right half), alpha only: tools/chess_pieces_bake.py.
const GRAIN := "res://games/chess_3d/grain.png"
var _grain: Texture2D

var board: Array = []           # 8x8 ints, its own copy
var flipped := false            # Black at the bottom
var interactive := true
var legal: Array = []           # squares the picked piece may go to
var coords := true
var voodoo := false             # the Skull look: neon lines, no wood
var board_style: Dictionary = {}
var piece_style: Dictionary = {}  # {"white": {...}, "black": {...}}
var pace := 1.0                 # 1 full speed, 2.5 fast
var plain := false              # animation off: pieces are simply there
var mute := false

var _marks: Dictionary = {}
var _slides: Array = []         # [piece, from, to]: on their way (the board already has them on `to`)
var _ghosts: Array = []         # [piece, square]: taken, fading
var _fallen := NONE             # the square of a king that lies down
var _busy := false
var anim_t: float = 1.0:
	set(v):
		anim_t = v
		queue_redraw()
var _tween: Tween
## Dragging: where the press began, the pointer now, and whether it moved far enough to count as a drag.
## A dropped piece doesn't slide (it is already there).
var _press_sq := NONE
var _press_pos := Vector2.ZERO
var _drag_pos := Vector2.ZERO
var dragging := false
var _dropped := false
var _was_picked := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	if ResourceLoader.exists(GRAIN):
		_grain = load(GRAIN)

# ---------- what the screen asks of a stage ----------

func show_board(b: Array) -> void:
	_stop()
	board = []
	for r in 8:
		board.append((b[r] as Array).duplicate())
	_fallen = NONE
	queue_redraw()

func set_marks(marks: Dictionary) -> void:
	_marks = marks.duplicate()
	queue_redraw()

func mark_at(sq: Vector2i) -> int:
	return int(_marks.get(sq, Mark.NO))

func set_coords(on: bool) -> void:
	coords = on
	queue_redraw()

func busy() -> bool:
	return _busy

func rush() -> void:
	finish()

## What is still moving arrives at once.
func finish() -> void:
	if _busy:
		_done()

## An end that is no move (time ran out, a player gave up): the beaten king lies down.
func give_up(winner: int) -> void:
	_lay_king(-winner)
	queue_redraw()

func _lay_king(army: int) -> void:
	_fallen = NONE
	for r in 8:
		for c in 8:
			if board[r][c] == KING * army:
				_fallen = Vector2i(r, c)

## One move, from the match's events.
func play(t: Dictionary) -> void:
	if board.size() != 8:
		return
	finish()
	var mv := {}
	var took := false
	var castled := false
	var winner := 0
	_slides = []
	_ghosts = []
	for ev in t.get("events", []):
		match str(ev.type):
			"move":
				mv = ev
			"capture":
				took = true
				var at: Vector2i = ev.square
				_ghosts.append([board[at.x][at.y], at])
				board[at.x][at.y] = 0
			"mate":
				winner = int(ev.winner)
	if mv.is_empty():
		return
	var from: Vector2i = mv.from
	var to: Vector2i = mv.to
	var piece: int = board[from.x][from.y]
	board[from.x][from.y] = 0
	board[to.x][to.y] = piece
	_slides.append([piece, from, to])
	for ev in t.get("events", []):
		match str(ev.type):
			"castle":
				castled = true
				var rf: Vector2i = ev.rook_from
				var rt: Vector2i = ev.rook_to
				var rook: int = board[rf.x][rf.y]
				board[rf.x][rf.y] = 0
				board[rt.x][rt.y] = rook
				_slides.append([rook, rf, rt])
			"promote":
				board[to.x][to.y] = int(ev.into) * (1 if piece > 0 else -1)   # the pawn slides; the new piece stands at the end
	_fallen = NONE
	if winner != 0:
		_lay_king(-winner)
	if not mute:
		# wooden pieces on a board: a light tap, a heavier one for a capture or castling
		if took:
			SoundLib.play(self, "impact/wood_medium", 0.0, "game")
		elif castled:
			SoundLib.play(self, "impact/wood_heavy", -4.0, "game")
		else:
			SoundLib.play(self, "impact/wood_light", 0.0, "game")
	_busy = true
	if _tween:
		_tween.kill()
	if plain or _dropped:
		anim_t = 1.0
		_done.call_deferred()      # never inside play(): the screen finishes its own turn first, as with the 3D world
		return
	anim_t = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "anim_t", 1.0, SLIDE / maxf(pace, 0.1)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_callback(_done)

func _stop() -> void:
	if _tween:
		_tween.kill()
	_tween = null
	_slides = []
	_ghosts = []
	anim_t = 1.0
	_busy = false

func _done() -> void:
	if not _busy:
		return
	_stop()
	settled.emit()

# ---------- where things are ----------

## Size of the whole board (frame included) and of one square, and the board's top-left corner.
func _metrics() -> Dictionary:
	var total: float = floorf(minf(size.x, size.y))
	var frame: float = floorf(total * 0.025)
	var cell: float = (total - frame * 2.0) / 8.0
	var origin := Vector2(floorf((size.x - total) / 2.0), floorf((size.y - total) / 2.0))
	return {"total": total, "frame": frame, "cell": cell, "origin": origin, "inner": origin + Vector2(frame, frame)}

## Board square -> its rectangle on screen.
func square_rect(sq: Vector2i) -> Rect2:
	var m := _metrics()
	var vr: int = 7 - sq.x if flipped else sq.x
	var vc: int = 7 - sq.y if flipped else sq.y
	return Rect2(m.inner + Vector2(vc, vr) * m.cell, Vector2(m.cell, m.cell))

## The board square under a point in this Control, or NONE.
func square_at(pos: Vector2) -> Vector2i:
	var m := _metrics()
	var p: Vector2 = (pos - m.inner) / m.cell
	if p.x < 0 or p.y < 0 or p.x >= 8 or p.y >= 8:
		return NONE
	var vr := int(p.y)
	var vc := int(p.x)
	return Vector2i(7 - vr if flipped else vr, 7 - vc if flipped else vc)

## A tap picks a piece or sends it to a marked square; a picked piece can also be dragged there.
func _gui_input(event: InputEvent) -> void:
	if not interactive or board.size() != 8:
		return
	# Phones send each tap twice (touch + emulated mouse): the mouse one only.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var sq := square_at(event.position)
		if event.pressed:
			dragging = false
			_press_sq = sq
			_press_pos = event.position
			if sq == NONE:
				return
			accept_event()
			_was_picked = mark_at(sq) == Mark.PICKED
			if not _was_picked:          # a picked piece waits: it may be dragged, or let go to put it down
				tapped.emit(sq)
			return
		# Let go.
		var from := _press_sq
		_press_sq = NONE
		if dragging:
			dragging = false
			queue_redraw()
			if sq != NONE and sq != from and sq in legal:
				_dropped = true
				tapped.emit(sq)
				_dropped = false
			accept_event()
		elif sq != NONE and sq == from and _was_picked:
			tapped.emit(sq)
	elif event is InputEventMouseMotion and _press_sq != NONE and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if not dragging:
			var far: bool = event.position.distance_to(_press_pos) > _metrics().cell * 0.25
			if far and mark_at(_press_sq) == Mark.PICKED and board[_press_sq.x][_press_sq.y] != 0:
				dragging = true
		if dragging:
			_drag_pos = event.position
			queue_redraw()
			accept_event()

# ---------- drawing ----------

func _draw() -> void:
	if board.size() != 8:
		return
	var m := _metrics()
	var light: Color = board_style.get("light", Color("f0d9b5"))
	var dark: Color = board_style.get("dark", Color("b58863"))
	var frame_col: Color = board_style.get("frame", Color("6b4423"))
	var outer := Rect2(m.origin, Vector2(m.total, m.total))
	if voodoo:
		draw_rect(outer, Color(0.02, 0.03, 0.07))
	else:
		_draw_frame(outer, m, frame_col)
	for r in range(8):
		for c in range(8):
			var rect := square_rect(Vector2i(r, c))
			var is_dark: bool = (r + c) % 2 == 1
			draw_rect(rect, dark if is_dark else light)
			if voodoo:
				continue
			if _grain:
				_draw_grain(rect, r * 8 + c, is_dark, board_style.get("veins", false))
	if not voodoo:
		_draw_light(m)
	else:
		var glow: Color = board_style.get("frame", Color("29e6ff"))
		var lines := PackedVector2Array()
		for i in range(9):
			var x: float = m.inner.x + i * m.cell
			var y: float = m.inner.y + i * m.cell
			lines.append_array([Vector2(x, m.inner.y), Vector2(x, m.inner.y + m.cell * 8), Vector2(m.inner.x, y), Vector2(m.inner.x + m.cell * 8, y)])
		draw_multiline(lines, Color(glow, 0.18), 1.0)
		draw_rect(Rect2(m.inner, Vector2(m.cell * 8, m.cell * 8)), Color(glow, 0.8), false, 2.0)
	# Marks under the pieces: the last move, the picked piece, a king in check, the hint.
	var mark := Color("f6d743") if not voodoo else Color("ffae2b")
	for sq in _marks:
		var rect := square_rect(sq)
		match int(_marks[sq]):
			Mark.LAST:
				draw_rect(rect, Color(mark, 0.33))
			Mark.PICKED:
				draw_rect(rect, Color(mark, 0.55))
			Mark.CHECK:
				draw_rect(rect, Color(0.9, 0.08, 0.06, 0.45))
				draw_rect(rect.grow(-rect.size.x * 0.06), Color(0.98, 0.14, 0.1, 0.6), false, maxf(3.0, m.cell * 0.07))
			Mark.HINT:
				draw_rect(rect.grow(-2), Color("2bff88"), false, maxf(3.0, m.cell * 0.06))
			Mark.STAR:
				_draw_star(rect)
	if coords:
		_draw_coords(m, light, dark)
	# Pieces, the far rows first: a tall piece stands in front of the one behind it. Moving ones last, on top.
	var moving := {}
	if anim_t < 1.0:
		for s in _slides:
			moving[s[2]] = true
		for gh in _ghosts:
			if not moving.has(gh[1]) or anim_t < 0.7:
				_draw_piece(gh[0], square_rect(gh[1]), 1.0 - anim_t)
	for i in range(8):
		var r: int = 7 - i if flipped else i
		for c in range(8):
			var sq := Vector2i(r, c)
			var v: int = board[r][c]
			if v == 0 or moving.has(sq) or (dragging and sq == _press_sq):
				continue
			if sq == _fallen:
				_draw_lying(v, square_rect(sq))
			else:
				_draw_piece(v, square_rect(sq))
	if anim_t < 1.0:
		for s in _slides:
			var a := square_rect(s[1])
			var b := square_rect(s[2])
			var lift: float = sin(anim_t * PI) * m.cell * 0.10  # picked up and put down
			_draw_piece(s[0], Rect2(a.position.lerp(b.position, anim_t) - Vector2(0, lift), b.size))
	# Where the picked piece can go: a dot, or a ring round a capture. Discs and rings as rects and lines (cheap to draw).
	var dot := Color(0, 0, 0, 0.28) if not voodoo else Color("7dff3a", 0.6)
	for sq in _marks:
		var kind := int(_marks[sq])
		if kind != Mark.DOT and kind != Mark.RING:
			continue
		var dr := square_rect(sq)
		if kind == Mark.RING:
			draw_arc(dr.get_center(), dr.size.x * 0.44, 0, TAU, 32, dot, maxf(3.0, dr.size.x * 0.08), true)
		else:
			draw_circle(dr.get_center(), dr.size.x * 0.15, dot, true, -1.0, true)
	# The dragged piece, a little bigger, under the finger (drawn last, on top).
	if dragging and _press_sq != NONE and board[_press_sq.x][_press_sq.y] != 0:
		var hover := square_at(_drag_pos)
		if hover != NONE:
			draw_rect(square_rect(hover), Color(1, 1, 1, 0.18))
		var big: float = m.cell * 1.25
		_draw_piece(board[_press_sq.x][_press_sq.y], Rect2(_drag_pos - Vector2(big, big * 1.25) / 2.0, Vector2(big, big)))

func _draw_piece(v: int, rect: Rect2, alpha: float = 1.0) -> void:
	var white: bool = v > 0
	var style: Dictionary = piece_style.get("white" if white else "black", {})
	var r := rect.grow(rect.size.x * 0.10)  # the lit pieces keep their own margin
	r.position.y -= rect.size.x * 0.085
	if alpha < 1.0:
		style = style.duplicate()
		for key in ["light", "dark", "line", "shine", "glow"]:
			if style.has(key):
				style[key] = Color(style[key], (style[key] as Color).a * alpha)
		style["gloss"] = float(style.get("gloss", 0.8)) * alpha
	Pieces.draw(self, absi(v), white, r, style, not voodoo and alpha >= 1.0)

## A beaten king, on its side.
func _draw_lying(v: int, rect: Rect2) -> void:
	draw_set_transform(rect.get_center() + Vector2(0, rect.size.y * 0.12), PI * 0.5, Vector2.ONE)
	_draw_piece(v, Rect2(-rect.size * 0.5, rect.size))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A lesson's star: a square to step on.
func _draw_star(rect: Rect2) -> void:
	var c := rect.get_center()
	var outer_r := rect.size.x * 0.32
	var pts := PackedVector2Array()
	for i in range(10):
		var a := -PI / 2.0 + i * PI / 5.0
		var rad := outer_r if i % 2 == 0 else outer_r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, Color("ffcc33"))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color("7a4a00"), maxf(1.5, rect.size.x * 0.03), true)

## The rim: wood or stone with a bevel, a shadow on the table and a thin inlay round the squares.
func _draw_frame(outer: Rect2, m: Dictionary, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(m.frame * 0.35))
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = int(maxf(6.0, m.frame * 0.9))
	sb.shadow_offset = Vector2(0, m.frame * 0.3)
	draw_style_box(sb, outer)
	if _grain:
		var off := 512.0 if board_style.get("veins", false) else 0.0
		for k in 4:
			var strip: Rect2 = [Rect2(outer.position, Vector2(m.total, m.frame)), Rect2(outer.position + Vector2(0, m.total - m.frame), Vector2(m.total, m.frame)),
				Rect2(outer.position + Vector2(0, m.frame), Vector2(m.frame, m.total - m.frame * 2)), Rect2(outer.position + Vector2(m.total - m.frame, m.frame), Vector2(m.frame, m.total - m.frame * 2))][k]
			# (a turned region: the grain runs along each side of the rim)
			draw_texture_rect_region(_grain, strip, Rect2(off + 4, 20 + k * 110, 500, 40) if k < 2 else Rect2(off + 20 + k * 90, 4, 40, 500), Color(0, 0, 0, 0.5), false)
	var w: float = maxf(1.0, m.frame * 0.14)
	var tl: Vector2 = outer.position + Vector2(w, w) * 1.2
	var br: Vector2 = outer.end - Vector2(w, w) * 1.2
	draw_line(tl, Vector2(br.x, tl.y), Color(1, 1, 1, 0.28), w)
	draw_line(tl, Vector2(tl.x, br.y), Color(1, 1, 1, 0.16), w)
	draw_line(Vector2(tl.x, br.y), br, Color(0, 0, 0, 0.4), w)
	draw_line(Vector2(br.x, tl.y), br, Color(0, 0, 0, 0.3), w)
	draw_rect(Rect2(m.inner, Vector2(m.cell, m.cell) * 8).grow(w * 1.2), Color(col.lerp(Color("ffdf9a"), 0.55), 0.9), false, w)

## A square's own piece of wood or stone: the same picture, another part of it each time.
func _draw_grain(rect: Rect2, i: int, is_dark: bool, stone: bool) -> void:
	var span: float = 250.0 if stone else 150.0
	var x: float = (512.0 if stone else 0.0) + 4.0 + float((i * 137) % int(504.0 - span))
	var y: float = 4.0 + float((i * 211) % int(504.0 - span))
	var col := Color(0, 0, 0, 0.20 if is_dark else 0.07)
	if stone:
		col = Color(1, 1, 1, 0.34) if is_dark else Color(0.1, 0.09, 0.08, 0.32)
	draw_texture_rect_region(_grain, rect, Rect2(x, y, span, span), col)

## Light from the upper left, over the whole board: a corner-coloured quad.
func _draw_light(m: Dictionary) -> void:
	var a: Vector2 = m.inner
	var s: float = m.cell * 8.0
	draw_polygon(PackedVector2Array([a, a + Vector2(s, 0), a + Vector2(s, s), a + Vector2(0, s)]),
		PackedColorArray([Color(1, 0.96, 0.85, 0.16), Color(0.5, 0.45, 0.4, 0.04), Color(0, 0, 0, 0.22), Color(0.3, 0.27, 0.25, 0.06)]))
	# The rim stands a little higher than the squares: its shadow along the top and the left.
	var d: float = m.cell * 0.09
	draw_polygon(PackedVector2Array([a, a + Vector2(s, 0), a + Vector2(s, d), a + Vector2(0, d)]),
		PackedColorArray([Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	draw_polygon(PackedVector2Array([a, a + Vector2(d, 0), a + Vector2(d, s), a + Vector2(0, s)]),
		PackedColorArray([Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.3)]))

func _draw_coords(m: Dictionary, light: Color, dark: Color) -> void:
	var font := ThemeDB.fallback_font
	var fs := int(maxf(10.0, m.cell * 0.2))
	var pad: float = m.cell * 0.06
	for i in range(8):
		# Files along the bottom row, ranks down the left column (as seen).
		var file_sq := Vector2i(0 if flipped else 7, 7 - i if flipped else i)
		var fr := square_rect(file_sq)
		var on_dark: bool = (file_sq.x + file_sq.y) % 2 == 1
		var col: Color = (light if on_dark else dark.darkened(0.25)) if not voodoo else Color("29e6ff", 0.75)
		draw_string(font, Vector2(fr.end.x - pad - font.get_string_size("h", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, fr.end.y - pad),
			"abcdefgh"[file_sq.y], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		var rank_sq := Vector2i(7 - i if flipped else i, 7 if flipped else 0)
		var rr := square_rect(rank_sq)
		on_dark = (rank_sq.x + rank_sq.y) % 2 == 1
		col = (light if on_dark else dark.darkened(0.25)) if not voodoo else Color("29e6ff", 0.75)
		draw_string(font, rr.position + Vector2(pad, pad + font.get_ascent(fs)), str(8 - rank_sq.x),
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

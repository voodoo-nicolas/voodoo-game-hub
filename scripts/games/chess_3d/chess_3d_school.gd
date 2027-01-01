extends RefCounted

## Chess 3D's lessons, the Daily Lesson and the points shop (copied from Chess's screens 2026-12-31, its own file).
## A lesson board is an ordinary match started from the board's position (chess_3d_match.gd, "free": no kings
## needed), so a lesson is shown by whichever view is up, fights and all. What is different from a game is here:
##   - every move of the player is judged against the board's goal (chess_3d_lessons.gd); the verdict is spoken
##     once the move has been shown (`settled`), a wrong move is then taken back;
##   - on "collect" boards Black never moves; on "mate2" boards Black gives its most stubborn answer;
##   - nothing is saved, counted as a game or kept among the ongoing games.
## Points: a board solved the first time, a bonus for a whole lesson, the Daily Lesson once a day. They buy board
## and piece looks in the shop (chess_3d_styles.gd). A hint is free here and halves the board's points.

const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
const Lessons = preload("res://scripts/games/chess_3d/chess_3d_lessons.gd")
const Progress = preload("res://scripts/games/chess_3d/chess_3d_progress.gd")
const Styles = preload("res://scripts/games/chess_3d/chess_3d_styles.gd")
const Pieces = preload("res://scripts/games/chess_3d/chess_3d_pieces.gd")
const Shelf = preload("res://scripts/games/chess_3d/chess_3d_shelf.gd")
const HomeKit = preload("res://scripts/games/chess_3d/home_kit.gd")
const SoundLib = preload("res://scripts/games/chess_3d/sound_lib.gd")
const REPLY_DELAY := 0.6
const UNDO_DELAY := 0.9
const CALM := Color(0.8, 0.85, 0.95)
const GOOD := Color("7dff3a")
const BAD := Color("ff6a5a")
const NONE := Vector2i(-1, -1)

var g                              # the game screen (chess_3d_game.gd)
var on := false
var daily := false
var lesson: Dictionary = {}
var board_i := 0
var stars: Array = []              # square names still to step on
var count := 0                     # moves made on a "collect" board
var hint_used := false
var solved := false
var step := 0                      # mate in two: 0 the first move, 1 Black answering, 2 the mate
var earned := 0                    # points in this run of the lesson
var busy := false                  # a move is being shown, a wrong one is about to go back, or Black is answering
var reopen := false                # back on the Landing, open the lesson list again
var _pending := ""                 # what the timer does: "undo" / "reply"
var _snap: Dictionary = {}
var _verdict := Callable()         # what to say once the move has been shown
var timer: Timer
var task: Label
var note: Label
var hint_btn: Button
var retry_btn: Button
var next_btn: Button
var shop_body: VBoxContainer

func _init(screen) -> void:
	g = screen

## The game's own translation (Object.tr is taken).
func t(text: String) -> String:
	return g.tr(text)

## The lesson's own words and buttons; the screen places them (chess_3d_game.gd _fit).
func build(actions: BoxContainer) -> void:
	timer = Timer.new()
	timer.one_shot = true
	timer.timeout.connect(_on_timer)
	g.add_child(timer)
	task = _words(24, Color(0.98, 0.95, 0.88))
	note = _words(21, CALM)
	hint_btn = g._button(t("💡 Hint"), hint)
	retry_btn = g._button(t("↺ Retry"), retry)
	next_btn = g._button(t("Next ›"), next)
	hint_btn.name = "LessonHint"
	retry_btn.name = "LessonRetry"
	next_btn.name = "LessonNext"
	next_btn.add_theme_color_override("font_color", GOOD)
	for b in [hint_btn, retry_btn, next_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.visible = false
		actions.add_child(b)

func _words(font_size: int, ink: Color) -> Label:
	var l: Label = HomeKit.label("", font_size, ink, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.visible = false
	g.add_child(l)
	return l

## How tall the words are in a column `w` wide.
func words_height(w: float) -> float:
	var h := 0.0
	for l in [task, note]:
		if l.text != "":
			var f: Font = l.get_theme_font("font")
			h += f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, w, l.get_theme_font_size("font_size")).y + 6.0
	return h

func place_words(r: Rect2) -> void:
	var y := r.position.y
	for l in [task, note]:
		var f: Font = l.get_theme_font("font")
		var h: float = f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, l.get_theme_font_size("font_size")).y if l.text != "" else 0.0
		l.position = Vector2(r.position.x, y)
		l.size = Vector2(r.size.x, h)
		y += h + 6.0

func show_parts() -> void:
	for l in [task, note]:
		l.visible = on
	hint_btn.visible = on
	retry_btn.visible = on
	next_btn.visible = on and solved

# ---------- the list, and starting ----------

## Every lesson, by category, with how far the player has got.
func open_list() -> void:
	var parts: Array = g.home.card(t("Lessons"))
	var body: VBoxContainer = parts[1]
	SoundLib.play(g, "rpg/book_open", -6.0)
	body.add_child(HomeKit.label(t("⭐ %d points · spend them in the Shop") % g.progress.points(), 24, HomeKit.GOLD, true))
	body.add_child(HomeKit.label(t("Each board solved the first time earns points; a hint halves them. Finishing a lesson earns a bonus."), 21, HomeKit.DIM, true))
	for cat in Lessons.CATEGORIES:
		body.add_child(g.home.section(t(cat.title)))
		for l in cat.lessons:
			var done := 0
			for i in l.boards.size():
				if g.progress.is_solved(Lessons.board_key(l.id, i)):
					done += 1
			var mark: String = "  ✓" if g.progress.lesson_done(l.id) else ""
			var b := Shelf.row_button(t(l.title) + mark + "\n" + t("%d of %d boards") % [done, l.boards.size()], HomeKit.BUTTON, 24, 88)
			b.name = "lesson_" + str(l.id)
			b.pressed.connect(_picked.bind(str(l.id)))
			body.add_child(b)
	g.home.show_card(parts[0])

func _picked(lesson_id: String) -> void:
	g.home.play_now(start.bind(lesson_id))

func start(lesson_id: String) -> void:
	var l: Dictionary = Lessons.find(lesson_id)
	if l.is_empty():
		return
	daily = false
	lesson = l
	earned = 0
	board_i = 0          # carry on at the first board not solved yet
	for i in l.boards.size():
		if not g.progress.is_solved(Lessons.board_key(l.id, i)):
			board_i = i
			break
	on = true
	load_board(board_i)

func start_daily() -> void:
	daily = true
	lesson = {"id": "daily", "title": "Daily Lesson", "boards": Lessons.daily_boards(Progress.day_number(Progress.today())),
		"intro": "Three boards: a tactic and two checkmates. Solve them all to keep your streak."}
	earned = 0
	board_i = 0
	on = true
	load_board(0)

## Leaves the lesson: a game, a replay or the Landing takes the board.
func stop() -> void:
	if not on:
		return
	on = false
	busy = false
	solved = false
	stars = []
	_verdict = Callable()
	timer.stop()
	show_parts()

func load_board(i: int) -> void:
	board_i = clampi(i, 0, lesson.boards.size() - 1)
	var b: Dictionary = lesson.boards[board_i]
	stars = (b.get("stars", []) as Array).duplicate()
	count = 0
	hint_used = false
	solved = false
	step = 0
	busy = false
	_verdict = Callable()
	timer.stop()
	task.text = t(b.text)
	note.text = t(lesson.intro)
	note.add_theme_color_override("font_color", CALM)
	hint_btn.disabled = false
	next_btn.text = t("Next ›") if board_i + 1 < lesson.boards.size() else t("Finish ✓")
	if g.info and g.info.has_method("level_start"):      # the kit counts the wrong tries of this board (STANDARDS §6b.4)
		g.info.level_start("%s:%d" % [lesson.get("id", "lesson"), board_i])
	g.begin_lesson_board(str(b.fen))

## The line under the title.
func head() -> String:
	var b: Dictionary = lesson.boards[board_i]
	var s: String = t("Board %d of %d") % [board_i + 1, lesson.boards.size()]
	if str(b.goal) == "collect":
		s += " · " + t("Par: %d moves") % int(b.par)
	return s

func say(text: String, ink: Color) -> void:
	note.text = text
	note.add_theme_color_override("font_color", ink)
	g._fit()

# ---------- a move, judged ----------

func _snapshot() -> Dictionary:
	var e: E = g.engine
	var b: Array = []
	for row in e.board:
		b.append(row.duplicate())
	return {"board": b, "player": e.current_player, "rights": e.castling_rights.duplicate(), "ep": e.en_passant_target,
		"half": e.halfmove_clock, "counts": e.position_counts.duplicate(), "stars": stars.duplicate(),
		"plies": g.game.ucis.size(), "history": e.move_history.size()}

func _restore(s: Dictionary) -> void:
	var e: E = g.engine
	e.board = s.board
	e.current_player = s.player
	e.castling_rights = s.rights
	e.en_passant_target = s.ep
	e.halfmove_clock = s.half
	e.position_counts = s.counts
	e.game_over = false
	e.winner = 0
	e.result_reason = ""
	e.move_history.resize(mini(e.move_history.size(), int(s.history)))
	stars = s.stars
	g.game.ucis.resize(mini(g.game.ucis.size(), int(s.plies)))
	g.game.sans.resize(mini(g.game.sans.size(), int(s.plies)))
	g.game.last = {}

## The player's move on a lesson board: played (the view shows it), then judged against the board's goal.
func move(from: Vector2i, to: Vector2i, promo: int) -> void:
	if not on or busy or solved:
		return
	var b: Dictionary = lesson.boards[board_i]
	var goal := str(b.goal)
	var e: E = g.engine
	var before := _snapshot()
	var piece: int = e.board[from.x][from.y]
	var target: int = e.board[to.x][to.y]
	var forces: bool = goal == "mate2" and step == 0 and e.forces_mate_in_two(from, to, promo)
	busy = true
	if g.game.play(from, to, promo).is_empty():
		busy = false
		return
	var reason: String = e.result_reason
	match goal:
		"collect":
			count += 1
			var name: String = E.square_name(to)
			if stars.has(name):
				stars.erase(name)
				g._sfx("pickup")
			# Black never moves here: it is White's turn again
			e.current_player = E.WHITE
			e.game_over = false
			e.winner = 0
			e.result_reason = ""
			if Lessons.collect_done(e.board, stars):
				_verdict = _board_done.bind(count <= int(b.par))
			else:
				_verdict = say.bind(t("Moves: %d (par %d)") % [count, int(b.par)], CALM)
		"move":
			_verdict = _board_done.bind(true) if _matches(b, from, to, promo) else _wrong.bind(before, t("Not this time. Try again."))
		"check":
			_verdict = _board_done.bind(true) if e.is_in_check(E.BLACK) or reason == "checkmate" \
				else _wrong.bind(before, t("That's not check: no piece attacks the black king."))
		"escape":
			var how := "king" if absi(piece) == E.KING else ("capture" if target != 0 else "block")
			if how == str(b.by):
				_verdict = _board_done.bind(true)
			else:
				var ask: Dictionary = {"king": "That works too, but this time move the king.",
					"block": "That works too, but this time block the check with a piece.",
					"capture": "That works too, but this time capture the attacker."}
				_verdict = _wrong.bind(before, t(ask.get(str(b.by), "Try again.")))
		"mate1":
			_verdict = _judge_mate.bind(reason, before)
		"mate2":
			if step == 0:
				if reason == "checkmate":
					_verdict = _board_done.bind(true)
				elif forces:
					step = 1
					_verdict = _wait_reply
				else:
					_verdict = _wrong.bind(before, t("That doesn't force mate. Look for checks."))
			else:
				_verdict = _judge_mate.bind(reason, before)
	g._refresh()

## The view has shown the move: now the verdict.
func settled() -> void:
	busy = false
	var v := _verdict
	_verdict = Callable()
	if v.is_valid():
		v.call()
	show_parts()
	g._refresh()

func _judge_mate(reason: String, before: Dictionary) -> void:
	if reason == "checkmate":
		_board_done(true)
	elif reason == "stalemate":
		_wrong(before, t("Stalemate! Black has no legal move and isn't in check: that's a draw. Try again."))
	else:
		_wrong(before, t("Not checkmate yet. Try again."))

func _matches(b: Dictionary, from: Vector2i, to: Vector2i, promo: int) -> bool:
	for u in b.get("solution", []):
		var m := E.parse_uci(u)
		if m.from == from and m.to == to and (m.promo == 0 or m.promo == promo):
			return true
	return false

## A wrong move: say why, then take it back.
func _wrong(before: Dictionary, why: String) -> void:
	say(why, BAD)
	g._sfx("invalid")
	if g.info and g.info.has_method("fail"):
		g.info.fail()
	busy = true
	_snap = before
	_pending = "undo"
	timer.start(UNDO_DELAY)

func _wait_reply() -> void:
	say(t("Good move! Black answers..."), GOOD)
	busy = true
	_pending = "reply"
	timer.start(REPLY_DELAY)

func _on_timer() -> void:
	if not on:
		return
	var what := _pending
	_pending = ""
	busy = false
	if what == "undo":
		_restore(_snap)
		g.lesson_board_back()
	elif what == "reply":
		_black_reply()

## Mate in two: Black plays its most stubborn answer (the one leaving White the fewest mates), then White must mate.
func _black_reply() -> void:
	var e: E = g.engine
	var best: Dictionary = {}
	var fewest := 1 << 30
	for mv in e.get_all_legal_moves(E.BLACK):
		var c = e.clone()
		c.move(mv.from, mv.move.to)
		var n: int = c.mates_in_one().size()
		if n < fewest:
			fewest = n
			best = {"from": mv.from, "to": mv.move.to}
	if best.is_empty():
		return
	step = 2
	busy = true
	_verdict = say.bind(t("Now checkmate!"), GOOD)
	g.game.play(best.from, best.to)
	g._refresh()

## The board's goal is met: points the first time, the "why", and Next.
func _board_done(full: bool) -> void:
	solved = true
	var b: Dictionary = lesson.boards[board_i]
	var text: String = t(str(b.get("why", "Solved!")))
	if not daily and g.progress.mark_solved(Lessons.board_key(lesson.id, board_i)):
		var pts: int = Progress.POINTS_HARD_BOARD if str(b.goal) == "mate2" else Progress.POINTS_BOARD
		if hint_used or not full:
			pts /= 2
		if g.info:
			g.info.add("Lessons solved")
		earned += pts
		g.progress.earn(pts)
		text += "  " + t("+%d ⭐") % pts
	elif str(b.goal) == "collect" and not full:
		text += "  " + t("Can you do it in %d moves?") % int(b.par)
	say(text, GOOD)
	g._sfx("record")
	hint_btn.disabled = true

func next() -> void:
	if not on or not solved:
		return
	if board_i + 1 < lesson.boards.size():
		load_board(board_i + 1)
	else:
		_complete()

func _complete() -> void:
	var lines: Array = []
	var nxt: Dictionary = {}
	if daily:
		var pts: int = g.progress.finish_daily()
		if pts > 0:
			if g.info:
				g.info.add("Daily lessons")          # the points are already paid: progress.finish_daily() earns them
			lines.append(t("Daily lesson done!"))
			lines.append(t("Streak: %d days") % g.progress.daily_streak())
			lines.append(t("+%d ⭐ points") % pts)
		else:
			lines.append(t("Done again! Points come once a day: new boards tomorrow."))
	else:
		if g.progress.mark_lesson_done(lesson.id):
			earned += Progress.POINTS_LESSON
			g.progress.earn(Progress.POINTS_LESSON)
		lines.append(t("Lesson complete!"))
		if earned > 0:
			lines.append(t("+%d ⭐ points") % earned)
		nxt = Lessons.next_lesson(lesson.id)
	lines.append(t("⭐ %d points to spend in the Shop") % g.progress.points())
	g.show_lesson_end("\n".join(lines), nxt)

func retry() -> void:
	if on:
		load_board(board_i)

## A free hint: the piece and the square glow. Half the board's points.
func hint() -> void:
	if not on or solved or busy:
		return
	var b: Dictionary = lesson.boards[board_i]
	var u := ""
	match str(b.goal):
		"collect":
			var path: Array = Lessons.collect_solution(g.engine, stars)
			if not path.is_empty():
				u = path[0]
		"mate2":
			if step == 2:
				var mates: Array = g.engine.mates_in_one()
				if not mates.is_empty():
					u = E.uci(mates[0].from, mates[0].to)
			else:
				u = b.solution[0]
		_:
			u = b.solution[0] if b.has("solution") else ""
	if u == "":
		say(t("No hint from here: tap ↺ Retry."), BAD)
		return
	hint_used = true
	var m := E.parse_uci(u)
	g.picked = NONE              # the player taps the piece, then the square
	g.hint = [m.from, m.to]
	var text := t("Hint: move the glowing piece to the glowing square. (Half points)")
	if m.promo > 0 and m.promo != E.QUEEN:      # the board can't show which piece to pick
		text += "\n" + (t("Then pick the rook.") if m.promo == E.ROOK else (t("Then pick the bishop.") if m.promo == E.BISHOP else t("Then pick the knight.")))
	say(text, CALM)
	g._refresh()

# ---------- the shop ----------

func open_shop() -> void:
	var parts: Array = g.home.card(t("Shop"))
	shop_body = parts[1]
	_fill_shop()
	g.home.show_card(parts[0])

func _fill_shop() -> void:
	for c in shop_body.get_children():
		c.queue_free()
	shop_body.add_child(HomeKit.label(t("⭐ %d points") % g.progress.points(), 30, HomeKit.GOLD))
	shop_body.add_child(HomeKit.label(t("Earn points in Lessons, the Daily Lesson and by beating the computer. A board shows in both views; the pieces are those of the 2D board (Options > Board view)."), 21, HomeKit.DIM, true))
	shop_body.add_child(g.home.section("Boards"))
	for b in Styles.BOARDS:
		shop_body.add_child(_shop_row("board", b))
	shop_body.add_child(g.home.section("2D pieces"))
	for p in Styles.PIECES:
		shop_body.add_child(_shop_row("pieces", p))

func _shop_row(kind: String, item: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(96, 96)
	pic.draw.connect(_draw_swatch.bind(pic, kind, str(item.id)))
	row.add_child(pic)
	var name_l: Label = HomeKit.label(t(item.name), 26, HomeKit.WHITE, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	var owned: bool = g.progress.can_use(kind, item.id)
	var in_use: bool = (g.progress.board_id() if kind == "board" else g.progress.pieces_id()) == item.id
	var text: String
	var color: Color = HomeKit.BUTTON
	if in_use:
		text = t("✓ In use")
	elif owned:
		text = t("Use")
	else:
		text = "⭐ %d" % int(item.price)
		color = HomeKit.GO if g.progress.points() >= int(item.price) else HomeKit.BUTTON
	var b := Shelf.word_button(text, color, 22, 64)
	b.name = "shop_" + kind + "_" + str(item.id)
	b.custom_minimum_size.x = 150
	b.disabled = in_use or (not owned and g.progress.points() < int(item.price))
	b.pressed.connect(_shop_pick.bind(kind, str(item.id)))
	row.add_child(b)
	return row

func _shop_pick(kind: String, id: String) -> void:
	var had: bool = g.progress.owns(kind, id)
	if g.progress.buy(kind, id):
		if not had:
			SoundLib.play(g, "rpg/handle_coins")
		_fill_shop()
		g.apply_look()

## A 2x2 corner of a board, or a king and a knight from a piece set on wood.
func _draw_swatch(pic: Control, kind: String, id: String) -> void:
	var b: Dictionary = Styles.board(id) if kind == "board" else Styles.BOARDS[0]
	var s: float = pic.size.x / 2.0
	pic.draw_rect(Rect2(Vector2.ZERO, pic.size).grow(2), b.frame)
	for r in 2:
		for c in 2:
			pic.draw_rect(Rect2(Vector2(c, r) * s, Vector2(s, s)), b.dark if (r + c) % 2 == 1 else b.light)
	var st: Dictionary = Styles.pieces(id if kind == "pieces" else g.progress.pieces_id())
	Pieces.draw(pic, E.KING, true, Rect2(Vector2(0, s), Vector2(s, s)), st.white, true)
	Pieces.draw(pic, E.KNIGHT, false, Rect2(Vector2(s, 0), Vector2(s, s)), st.black, true)

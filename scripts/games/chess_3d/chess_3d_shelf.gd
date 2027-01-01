extends RefCounted

## Chess 3D's kept games, as the kit's cards (copied from Chess's screens 2026-12-31, its own file):
##   Ongoing Games: up to six games against the computer or on one phone, each where it was left
##     (chess_3d_slots.gd). user://chess_3d_save.json stays "the game RESUME opens".
##   My Games: the last 50 finished games (chess_3d_archive.gd); a tap replays one ON THE BOARD, with its fights
##     (chess_3d_game.gd "the film"). A game (PGN) or a position (FEN) copied in another chess app can be pasted.
## Lists are rows with a hairline, no boxes (STANDARDS §19f).

const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
const Slots = preload("res://scripts/games/chess_3d/chess_3d_slots.gd")
const Archive = preload("res://scripts/games/chess_3d/chess_3d_archive.gd")
const HomeKit = preload("res://scripts/games/chess_3d/home_kit.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const BRAND_PATH := "res://scripts/common/brand.gd"
const LEVELS := ["Easy", "Normal", "Hard"]

var g                              # the game screen (chess_3d_game.gd)
var ongoing_body: VBoxContainer
var archive_card: Control
var archive_body: VBoxContainer
var _pending_start := Callable()

func _init(screen) -> void:
	g = screen

## The game's own translation (Object.tr is taken).
func t(text: String) -> String:
	return g.tr(text)

static func word_button(text: String, col: Color, font_size: int = 28, height: float = 72) -> Button:
	var b := HomeKit.neon_button(text, col, font_size, height)
	HomeKit.bare_button(b, col)
	b.add_theme_color_override("font_color", HomeKit.GO.lerp(Color.WHITE, 0.35) if col == HomeKit.GO else Color(0.96, 0.93, 0.86))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	return b

static func row_button(text: String, col: Color, font_size: int = 28, height: float = 72) -> Button:
	var b := word_button(text, col, font_size, height)
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = Color(1, 0.85, 0.55, 0.22)
	line.border_width_bottom = 1
	line.set_content_margin_all(8)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, line)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = 0
	return b

# ---------- ongoing games ----------

## A save from before the slots becomes the first slot.
func migrate() -> void:
	if Slots.exists():
		return
	var data = SaveUtil.read(g.SAVE_PATH)
	if data is Dictionary and data.get("moves") is Array:
		if str(data.get("slot", "")) == "":
			data["slot"] = Slots.new_id()
			SaveUtil.write(g.SAVE_PATH, data)
		Slots.upsert(str(data.slot), data)
	else:
		Slots._write([], Slots.PATH)

## The game on the board was saved: it keeps its slot.
func keep(id: String, data: Dictionary) -> void:
	Slots.upsert(id, data)

## A game ended or was given up for a new one: its slot is free, RESUME opens the most recent one still going.
func drop(id: String) -> void:
	if id != "":
		Slots.remove(id)
	var cur = SaveUtil.read(g.SAVE_PATH)
	if not cur is Dictionary or str(cur.get("slot", "")) == id:
		SaveUtil.delete(g.SAVE_PATH)
		var all := Slots.sorted()
		if not all.is_empty():
			SaveUtil.write(g.SAVE_PATH, all[0].data)

## True if every slot is taken: the replace picker opens, and `then` runs once one is freed.
## Closing the picker goes back to the Landing.
func full(then: Callable) -> bool:
	if not Slots.is_full():
		return false
	_pending_start = then
	var parts: Array = g.home.card(t("All 6 games in use"))
	var card: Control = parts[0]
	var body: VBoxContainer = parts[1]
	body.add_child(HomeKit.label(t("Pick a game to replace. It is deleted and the new game takes its place."), 22, HomeKit.DIM, true))
	for sl in Slots.sorted():
		var b := row_button(slot_text(sl.data, float(sl.get("updated", 0))), HomeKit.BUTTON, 21, 62)
		b.pressed.connect(_replace.bind(str(sl.id), card))
		body.add_child(b)
	card.tree_exiting.connect(_picker_closed)
	g.home.show_card(card)
	return true

func _replace(id: String, card: Control) -> void:
	var then := _pending_start
	_pending_start = Callable()
	drop(id)
	g.home.close_card(card)
	if then.is_valid():
		then.call()

func _picker_closed() -> void:
	if _pending_start.is_valid():
		_pending_start = Callable()
		g.home.show_home()

## Whose move it is in a saved game: the first mover, then turn about.
static func to_move_in(d: Dictionary) -> int:
	var first := E.WHITE
	var fen := str(d.get("fen", ""))
	if fen != "" and fen.split(" ").size() > 1 and fen.split(" ")[1] == "b":
		first = E.BLACK
	var n: int = (d.get("moves", []) as Array).size()
	return first if n % 2 == 0 else -first

## One line about a kept game: who, move number, whose turn, clock, when.
func slot_text(d: Dictionary, updated: float) -> String:
	var two := str(d.get("mode", "cpu")) == "local"
	var who: String = t("2 Players") if two else t("vs Computer (%s)") % t(LEVELS[clampi(int(d.get("level", 1)), 0, 2)])
	var mover := to_move_in(d)
	var turn: String
	if two:
		turn = t("White to move") if mover == E.WHITE else t("Black to move")
	else:
		turn = t("your move") if mover == (E.BLACK if int(d.get("side", 1)) < 0 else E.WHITE) else t("computer's move")
	var line := "%s · %s · %s" % [who, t("move %d") % ((d.get("moves", []) as Array).size() / 2 + 1), turn]
	var limit := int(d.get("clock_limit", 0))
	var cl = d.get("clocks", [])
	if limit > 0 and cl is Array and cl.size() == 2:
		var secs := int(ceil(float(cl[0] if mover == E.WHITE else cl[1])))
		line += " · ⏱ %d:%02d" % [secs / 60, secs % 60]
	if updated > 0:
		var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		line += "\n" + Time.get_datetime_string_from_unix_time(int(updated) + bias, true).substr(0, 16)
	return line

func open_ongoing() -> void:
	var parts: Array = g.home.card(t("Ongoing Games"))
	ongoing_body = parts[1]
	_fill_ongoing()
	g.home.show_card(parts[0])

func _fill_ongoing() -> void:
	for c in ongoing_body.get_children():
		c.queue_free()
	var all := Slots.sorted()
	ongoing_body.add_child(HomeKit.label(t("%d of %d in use") % [all.size(), Slots.MAX], 24, HomeKit.GOLD))
	if all.is_empty():
		ongoing_body.add_child(HomeKit.label(t("No games going. Start one from Computer or 2 Players."), 24, HomeKit.WHITE, true))
	for sl in all:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var b := row_button(slot_text(sl.data, float(sl.get("updated", 0))), HomeKit.GO, 21, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_resume.bind(str(sl.id)))
		row.add_child(b)
		var del := word_button("🗑", HomeKit.BUTTON, 24, 72)
		del.custom_minimum_size.x = 84
		del.pressed.connect(_delete_pressed.bind(del, str(sl.id)))
		row.add_child(del)
		ongoing_body.add_child(row)

## 🗑 asks once ("Delete?"); the second tap deletes.
func _delete_pressed(b: Button, id: String) -> void:
	if not b.has_meta("armed"):
		b.set_meta("armed", true)
		b.text = t("Delete?")
		b.custom_minimum_size.x = 150
		return
	drop(id)
	_fill_ongoing()

func _resume(id: String) -> void:
	var sl := Slots.find(id)
	if sl.is_empty():
		_fill_ongoing()
		return
	SaveUtil.write(g.SAVE_PATH, sl.data)
	g.home.play_now(g._load_saved_game)

# ---------- my games ----------

## The text a chess app reads (PGN) for an entry of My Games.
static func pgn_for(e: Dictionary) -> String:
	var site := "-"
	if ResourceLoader.exists(BRAND_PATH):
		var b = load(BRAND_PATH)
		site = str(b.get("NAME")) if b.get("NAME") != null else "-"
	var headers := {"Event": "Casual game", "Site": site, "Date": str(e.get("date", "")).replace("-", "."),
		"White": str(e.get("white", "White")), "Black": str(e.get("black", "Black"))}
	return E.make_pgn(headers, e.get("sans", []), str(e.get("result", "*")), str(e.get("fen", "")))

func add(entry: Dictionary) -> void:
	if not (entry.get("sans", []) as Array).is_empty():
		Archive.add(entry)

func open_archive() -> void:
	var parts: Array = g.home.card(t("My Games"))
	archive_card = parts[0]
	archive_body = parts[1]
	_fill_archive("")
	g.home.show_card(archive_card)

func _fill_archive(note: String) -> void:
	for c in archive_body.get_children():
		c.queue_free()
	var paste := word_button(t("📥 Paste PGN or FEN"), HomeKit.BUTTON, 24, 62)
	paste.pressed.connect(_on_paste)
	archive_body.add_child(paste)
	if note != "":
		archive_body.add_child(HomeKit.label(note, 22, HomeKit.GOLD, true))
	var games := Archive.load_all()
	if games.is_empty():
		archive_body.add_child(HomeKit.label(t("No finished games yet."), 24, HomeKit.WHITE, true))
	for e in games:
		if not (e is Dictionary):
			continue
		var n: int = int(ceil((e.get("sans", []) as Array).size() / 2.0))
		var b := row_button("%s   %s – %s   %s · %s" % [str(e.get("date", "")), str(e.get("white", "")),
			str(e.get("black", "")), str(e.get("result", "*")), t("%d moves") % n], HomeKit.BUTTON, 21, 58)
		b.pressed.connect(_replay.bind(e))
		archive_body.add_child(b)

func _replay(e: Dictionary) -> void:
	if archive_card and is_instance_valid(archive_card):
		g.home.close_card(archive_card)
	g.open_film(e)

func _on_paste() -> void:
	var text := DisplayServer.clipboard_get().strip_edges()
	if text == "":
		_fill_archive(t("The clipboard is empty: copy a PGN or a FEN first."))
		return
	if not "\n" in text and E.is_valid_fen(text):
		var probe := E.new()
		probe.load_fen(text)
		if probe.get_all_legal_moves(probe.current_player).is_empty():
			_fill_archive(t("No legal move in that position: nothing to play."))
			return
		_fill_archive(t("Position read. Play it:"))
		var specs := [["vs Computer: Easy", 0], ["vs Computer: Normal", 1], ["vs Computer: Hard", 2], ["2 Players", -1]]
		for i in specs.size():
			var b := word_button(t(specs[i][0]), HomeKit.GO, 24, 62)
			b.pressed.connect(_start_from_fen.bind(text, specs[i][1]))
			archive_body.add_child(b)
			archive_body.move_child(b, 2 + i)
		return
	var game: Dictionary = E.parse_pgn(text)
	if game.is_empty():
		_fill_archive(t("That isn't a game (PGN) or a position (FEN) this app can read."))
		return
	var h: Dictionary = game.headers
	var e := {"date": str(h.get("Date", Time.get_date_string_from_system())).replace(".", "-"),
		"white": str(h.get("White", "White")), "black": str(h.get("Black", "Black")),
		"result": str(game.result), "reason": "", "fen": str(game.fen), "ucis": game.ucis, "sans": game.sans, "mode": "import", "cpu": -1}
	Archive.add(e)
	_replay(e)

func _start_from_fen(fen: String, level: int) -> void:
	if archive_card and is_instance_valid(archive_card):
		g.home.close_card(archive_card)
	g.home.play_now(g.start_position.bind(fen, level))

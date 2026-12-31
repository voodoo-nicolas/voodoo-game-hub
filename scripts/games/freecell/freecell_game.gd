extends Control

## FreeCell -- tap a card (or a free-cell card) to send it to the best spot:
## foundation first, then another column, then a free cell. Cards that are
## no longer needed fly to the foundations by themselves.

## Landing menu style: S7 Diegetic Cinema (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/freecell/menu_styles.gd")
const FCEngine = preload("res://scripts/games/freecell/freecell_engine.gd")
const HomeKit = preload("res://scripts/games/freecell/home_kit.gd")
const SoundLib = preload("res://scripts/games/freecell/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"card_deal": "casino/card_place", "card_place": "casino/card_place", "card_flip": "casino/card_slide", "card_shuffle": "casino/card_shuffle"}
const Cards = preload("res://scripts/games/freecell/freecell_cards.gd")
const CardBacks = preload("res://scripts/games/freecell/card_backs.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_FELT := Color(0.03, 0.04, 0.1)
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://freecell_save.json"

var result_recorded := false  # this deal's result is already in the stats
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: FCEngine
var board: Control
var info_label: Label
var win_dialog: ColorRect
## A 💡 Hint was used in this deal: the win is not counted on the board or as a record (§17.2c).
var helped := false
var started := false  # a deal is on (not just the one behind Home)
var flash_timer: Timer
var flash := Vector2i(-2, -2)   # (column or -1 for cell, index)

func _ready() -> void:
	preload("res://scripts/games/freecell/freecell_i18n.gd").install(self)
	Orientation.lock_portrait()
	# portrait-only ok: one centred table, sized by the window's height too, so a wide window shows all of it
	engine = FCEngine.new()
	_build_ui()
	_start_new_game()
	started = false
	_table_music()  # [Dec-2026 audit] music from the shared library (owner OK 2026-12-17)

## Background music from the hub's Music library (calm); apps without Music play none.
func _table_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 3, 2.0)

## Look (STANDARDS §9): "classic" = traditional ivory cards on green felt (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
var skin: String = "classic"
var bg: ColorRect

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = HomeKit.CLASSIC.felt_dark if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	Cards.classic = skin == "classic"
	_redraw_cards()

func _redraw_cards() -> void:
	for n in find_children("*", "CanvasItem", true, false):
		n.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(96, 64)
	HomeKit.bare_button(hub_btn, HomeKit.CYAN)  # §19f: a bare icon
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🆓 FreeCell")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var new_btn := Button.new()
	new_btn.text = tr("New")
	new_btn.add_theme_font_size_override("font_size", 26)
	new_btn.custom_minimum_size = Vector2(96, 64)
	HomeKit.bare_button(new_btn, HomeKit.CYAN)  # §19f
	new_btn.pressed.connect(_start_new_game)
	bar.add_child(new_btn)

	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 24)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(info_label)

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 30)
	cm.add_child(controls)
	root.add_child(cm)
	var undo_btn := Button.new()
	undo_btn.text = tr("↶ Undo")
	undo_btn.custom_minimum_size = Vector2(220, 68)
	undo_btn.add_theme_font_size_override("font_size", 26)
	HomeKit.bare_button(undo_btn, HomeKit.CYAN)  # §19f
	undo_btn.pressed.connect(_on_undo)
	controls.add_child(undo_btn)

	flash_timer = Timer.new()
	flash_timer.one_shot = true
	flash_timer.wait_time = 0.25
	flash_timer.timeout.connect(_clear_flash)
	add_child(flash_timer)

	win_dialog = UI.build_dialog(tr("You Win!"), [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(win_dialog)
	_bare_dialog(win_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/freecell/freecell_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

## §19f: only the first button of the result card keeps its box.
func _bare_dialog(d: Control) -> void:
	for b in d.find_children("*", "Button", true, false).slice(1):
		HomeKit.bare_button(b, HomeKit.BUTTON)

## The time played is saved with the game. False for a game saved before that was so: its time is not known, so it sets no Best time.
var _clock_known := true

func _start_new_game() -> void:
	_clock_known = true
	helped = false
	started = true
	result_recorded = false
	if info:
		info.start_clock()
	engine.new_game()
	_sfx("card_shuffle")
	engine.auto_foundation()
	win_dialog.visible = false
	_refresh()

func _on_undo() -> void:
	engine.undo()
	_refresh()

func _refresh() -> void:
	info_label.text = tr("Moves: %d   Free cells: %d") % [engine.moves, engine.free_cells()]
	board.queue_redraw()

func _clear_flash() -> void:
	flash = Vector2i(-2, -2)
	board.queue_redraw()

# ---------- geometry ----------

func _card_size() -> Vector2:
	var w: float = floor((board.size.x - 16.0) / 8.0) - 6.0
	w = minf(w, floor(board.size.y * 0.24 / 1.4))  # wide windows: capped by the height too (§8.4)
	return Vector2(w, floor(w * 1.4))

func _col_x(c: int) -> float:
	var cw: float = _card_size().x + 6.0
	return (board.size.x - cw * 8.0) / 2.0 + c * cw + 3.0

func _tableau_top() -> float:
	return _card_size().y + 30.0

func _gap(c: int) -> float:
	var cs := _card_size()
	var n: int = engine.cols[c].size()
	var avail: float = board.size.y - _tableau_top() - cs.y - 8.0
	return min(cs.y * 0.32, avail / max(1, n - 1))

func _draw_board() -> void:
	if engine.cols.is_empty():
		return
	var cs := _card_size()
	for i in 4:
		var rect := Rect2(Vector2(_col_x(i), 8), cs)
		Cards.draw_card(board, rect, engine.cells[i], true, flash == Vector2i(-1, i))
		var f: int = engine.found[i]
		var frect := Rect2(Vector2(_col_x(4 + i), 8), cs)
		if f == 0:
			Cards.draw_card(board, frect, -1)
			board.draw_string(ThemeDB.fallback_font, frect.position + Vector2(0, cs.y * 0.62), Cards.SUITS[i],
				HORIZONTAL_ALIGNMENT_CENTER, cs.x, int(cs.x * 0.45), Color(1, 1, 1, 0.3))
		else:
			Cards.draw_card(board, frect, i * 13 + f - 1)
	for c in 8:
		var col: Array = engine.cols[c]
		var x := _col_x(c)
		if col.is_empty():
			Cards.draw_card(board, Rect2(Vector2(x, _tableau_top()), cs), -1)
			continue
		var g := _gap(c)
		for k in col.size():
			Cards.draw_card(board, Rect2(Vector2(x, _tableau_top() + k * g), cs), col[k], true, flash == Vector2i(c, k))

func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if win_dialog.visible:
		return
	var cs := _card_size()
	var pos: Vector2 = event.position
	if pos.x < _col_x(0) - 12.0 or pos.x > _col_x(7) + cs.x + 12.0:
		return
	var c := clampi(int((pos.x - _col_x(0)) / (cs.x + 6.0)), 0, 7)
	if pos.y < _tableau_top() - 10.0:
		if c < 4 and engine.cells[c] != -1:
			if engine.auto_move(-1, 0, c):
				_sfx("card_place")
				_after_change()
			else:
				_flash(Vector2i(-1, c))
		return
	var col: Array = engine.cols[c]
	if col.is_empty():
		return
	var g := _gap(c)
	var k := clampi(int((pos.y - _tableau_top()) / g), 0, col.size() - 1)
	if pos.y > _tableau_top() + (col.size() - 1) * g + cs.y:
		return
	var start := engine.run_start(c)
	if k < start:
		_flash(Vector2i(c, k))
		return
	if engine.auto_move(c, k):
		_sfx("card_place")
		_after_change()
	else:
		_flash(Vector2i(c, k))

func _flash(v: Vector2i) -> void:
	flash = v
	flash_timer.start()
	board.queue_redraw()

func _after_change() -> void:
	_refresh()
	if engine.is_won():
		SaveUtil.delete(SAVE_PATH)
		win_dialog.get_meta("message_label").text = tr("Solved in %d moves!") % engine.moves
		if helped:
			win_dialog.get_meta("message_label").text += "\n" + tr("Won with a hint: not counted in the records.")
		if info and not result_recorded and not helped:
			result_recorded = true
			info.add("Games won")
			info.celebrate("You win!")
			var secs: float = info.stop_clock()
			var fast: bool = _clock_known and info.low("Best time", secs)
			var few: bool = info.low("Fewest moves", engine.moves)
			if _clock_known:
				win_dialog.get_meta("message_label").text += "\n" + tr("Time: %d:%02d") % [int(secs) / 60, int(secs) % 60]
			if fast or few:
				win_dialog.get_meta("message_label").text += "  ·  " + tr("New best!")
		win_dialog.visible = true

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/freecell/freecell_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # §19f: pause menu as bare words
		"daily_helps": true,  # money model (owner 2026-12-23): 1 hint per 12 h, subscribers 5 a day
		# Menu style (docs/MENU_STYLES.md): S7 Diegetic Cinema; colours analogous cyan/blue/indigo.
		"landing": "cinema",
		"landing_style": MenuStyles,
		"title_font": "res://games/freecell/title.ttf",
		"title_colors": [Color("4ddcff"), Color("3a8cff"), Color("7a6cff")],
		"landing_colors": [Color("040814"), Color("0c1630")],
		"menu_color": Color("4ddcff"),
		"help": preload("res://scripts/games/freecell/freecell_help.gd"),
		"info": info,
		"play_look": "fan", "play_color": Color("3a8cff"),  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"subtitle": "Four free cells. Almost every deal can be won.",
		"logo": _draw_home_logo,
		"modes": [{"text": "🃏  New deal", "sub": "Solitaire", "action": _new_deal}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": func(): return tr("Moves: %d") % int((SaveUtil.read(SAVE_PATH) if SaveUtil.read(SAVE_PATH) else {}).get("moves", 0)),
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Makes one good move for you. A deal won with a hint does not count in Games won or the best times.", "action": _help_move}],
		"board": "Games won",
		"board_note": "Deals won, all time.",
	})
	add_child(home)
	CardBacks.refresh(HomeKit.full_access())

## Reviews for hub.py boxes (tools/box_steps.json).
func review_win() -> void:
	for c in 8:
		engine.cols[c] = []
	engine.cells = [-1, -1, -1, -1]
	engine.found = [13, 13, 13, 13]
	engine.moves = 94
	_after_change()

func review_long() -> void:
	engine.cols[2] = []
	for i in 18:
		engine.cols[2].append((12 - i % 13) + 13 * (i % 2))
	engine.cells = [3, 17, 30, -1]
	_refresh()

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y * 0.8, 140.0)
	var w := h * 0.68
	var o := Vector2(c.size.x / 2.0 - w * 2.2, c.size.y / 2.0 - h / 2.0)
	for i in 4:
		var r := Rect2(o + Vector2(i * w * 1.1, 0), Vector2(w, h))
		if i < 2:
			Cards.draw_card(c, r, -1)
		else:
			Cards.draw_card(c, r, [12, 51][i - 2])

func _new_deal() -> void:
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or win_dialog.visible:
		return
	var d := {"cols": engine.cols, "cells": engine.cells, "found": engine.found, "moves": engine.moves, "helped": helped}
	if info and _clock_known:
		d["secs"] = info._clock
	SaveUtil.write(SAVE_PATH, d)

static func _ints(a: Variant) -> Array:
	var out: Array = []
	for v in a:
		out.append(int(v))
	return out

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_start_new_game()
		return
	_start_new_game()
	_clock_known = d.has("secs")
	if info and _clock_known:
		info._clock = float(d.secs)
	engine.cols = []
	for col in d.cols:
		engine.cols.append(_ints(col))
	engine.cells = _ints(d.cells)
	engine.found = _ints(d.found)
	engine.moves = int(d.get("moves", 0))
	helped = bool(d.get("helped", false))
	engine.history = []
	_refresh()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: a card up to its foundation, else a run onto a column it fits.
func _help_move() -> bool:
	if not started or win_dialog.visible or engine.is_won():
		return false
	for i in 4:
		if engine.cells[i] != -1 and engine.can_found(engine.cells[i]) and engine.auto_move(-1, 0, i):
			return _help_done()
	for c in 8:
		var col: Array = engine.cols[c]
		if not col.is_empty() and engine.can_found(col.back()) and engine.auto_move(c, col.size() - 1):
			return _help_done()
	for c in 8:
		var col: Array = engine.cols[c]
		if col.is_empty():
			continue
		for k in range(maxi(engine.run_start(c), 0), col.size()):
			for to in 8:
				if to != c and not engine.cols[to].is_empty() and engine.fits_on(col[k], to) \
						and col.size() - k <= engine.max_run(-1) and engine.auto_move(c, k):
					return _help_done()
	for i in 4:
		if engine.cells[i] == -1:
			continue
		for to in 8:
			if not engine.cols[to].is_empty() and engine.fits_on(engine.cells[i], to) and engine.auto_move(-1, 0, i):
				return _help_done()
	return false

func _help_done() -> bool:
	helped = true
	_sfx("card_place")
	_after_change()
	return true

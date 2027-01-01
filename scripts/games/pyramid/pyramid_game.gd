extends Control

## Pyramid Solitaire -- tap two uncovered cards that add up to 13 (a King goes
## alone). Tap the stock to turn a card onto the waste pile.

## Landing menu style: S4 Monument (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/pyramid/menu_styles.gd")
const PyrEngine = preload("res://scripts/games/pyramid/pyramid_engine.gd")
const HomeKit = preload("res://scripts/games/pyramid/home_kit.gd")
const SoundLib = preload("res://scripts/games/pyramid/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"card_deal": "casino/card_place", "card_place": "casino/card_place", "card_flip": "casino/card_slide", "card_shuffle": "casino/card_shuffle"}
const Cards = preload("res://scripts/games/pyramid/pyramid_cards.gd")
const CardBacks = preload("res://scripts/games/pyramid/card_backs.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_FELT := Color(0.03, 0.04, 0.1)
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://pyramid_save.json"
const WASTE := 100
const STOCK := 200

var result_recorded := false  # this deal's result is already in the stats
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: PyrEngine
var board: Control
var info_label: Label
var end_dialog: ColorRect
## A 💡 Hint was used in this deal: a pyramid cleared with it is not counted on the board (§17.2c).
var helped := false
var started := false  # a game is on (not just the one behind Home)
var selected: int = -1

func _ready() -> void:
	preload("res://scripts/games/pyramid/pyramid_i18n.gd").install(self)
	Orientation.lock_portrait()
	# portrait-only ok: one centred table, sized by the window's height too, so a wide window shows all of it
	engine = PyrEngine.new()
	_build_ui()
	_start_new_game()
	started = false
	_table_music()  # [Dec-2026 audit] music from the shared library (owner OK 2026-12-17)

## Background music from the hub's Music library (calm); apps without Music play none.
func _table_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 1, 2.0)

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
	HomeKit.bare_button(hub_btn, HomeKit.GOLD)  # §19f: a bare icon
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🔺 Pyramid")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var new_btn := Button.new()
	new_btn.text = tr("New")
	new_btn.add_theme_font_size_override("font_size", 26)
	new_btn.custom_minimum_size = Vector2(96, 64)
	HomeKit.bare_button(new_btn, HomeKit.GOLD)  # §19f
	new_btn.pressed.connect(_start_new_game)
	bar.add_child(new_btn)

	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 24)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD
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
	HomeKit.bare_button(undo_btn, HomeKit.GOLD)  # §19f
	undo_btn.pressed.connect(_on_undo)
	controls.add_child(undo_btn)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("↶ Undo"), "action": _on_undo},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_bare_dialog(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/pyramid/pyramid_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

## §19f: only the first button of the result card keeps its box.
func _bare_dialog(d: Control) -> void:
	for b in d.find_children("*", "Button", true, false).slice(1):
		HomeKit.bare_button(b, HomeKit.BUTTON)

func _start_new_game() -> void:
	helped = false
	started = true
	result_recorded = false
	engine.new_game()
	_sfx("card_shuffle")
	selected = -1
	end_dialog.visible = false
	_refresh()

func _on_undo() -> void:
	engine.undo()
	selected = -1
	end_dialog.visible = false
	_refresh()

func _refresh() -> void:
	info_label.text = tr("Pairs that add to 13 · J=11 Q=12 K=13\nPass %d of %d · %d left in the pyramid") % [
		engine.pass_no, PyrEngine.PASSES, 28 - engine.pyramid.count(-1)]
	board.queue_redraw()
	if engine.is_won():
		end_dialog.get_meta("message_label").text = tr("You cleared the pyramid!")
		_record_result("win")
		end_dialog.visible = true
	elif engine.is_stuck():
		end_dialog.get_meta("message_label").text = tr("No moves left.")
		_record_result("loss")
		end_dialog.visible = true

func _record_result(outcome: String) -> void:
	SaveUtil.delete(SAVE_PATH)
	if not info or result_recorded:
		return
	result_recorded = true
	if helped and outcome == "win":
		end_dialog.get_meta("message_label").text += "\n" + tr("Won with a hint: not counted in the records.")
		return
	info.result(outcome)
	end_dialog.get_meta("message_label").text += "\n" + info.summary()

# ---------- geometry ----------

## A sideways window: the stock and waste go beside the pyramid, so the cards can be bigger.
func _wide() -> bool:
	return board.size.x > board.size.y * 1.6

func _card_size() -> Vector2:
	var w: float = floor(min((board.size.x - 20.0) / 7.3, (board.size.y - 20.0) / 7.2))
	if _wide():
		w = floor(minf(board.size.x / 14.0, (board.size.y - 20.0) / 5.6))
	return Vector2(w, floor(w * 1.4))

func _slot_rect(p: int) -> Rect2:
	var cs := _card_size()
	var r := PyrEngine._row_of(p)
	var i := p - PyrEngine.index(r, 0)
	var gap := cs.x * 1.04
	var x := board.size.x / 2.0 - (r + 1) * gap / 2.0 + i * gap
	return Rect2(Vector2(x, 8 + r * cs.y * 0.5), cs)

func _stock_rect() -> Rect2:
	var cs := _card_size()
	if _wide():
		return Rect2(Vector2(board.size.x / 2.0 + cs.x * 4.2, 8 + cs.y * 1.5), cs)
	var y := 8 + 6 * cs.y * 0.5 + cs.y + 30.0
	return Rect2(Vector2(board.size.x / 2.0 - cs.x * 1.3, y), cs)

func _waste_rect() -> Rect2:
	var cs := _card_size()
	var s := _stock_rect()
	return Rect2(s.position + Vector2(cs.x * 1.6, 0), cs)

func _draw_board() -> void:
	if engine.pyramid.is_empty():
		return
	for p in 28:
		if engine.pyramid[p] == -1:
			continue
		var free := engine.is_free(p)
		Cards.draw_card(board, _slot_rect(p), engine.pyramid[p], true, p == selected, not free)
	if engine.stock.is_empty():
		Cards.draw_card(board, _stock_rect(), -1)
		if engine.can_draw():
			board.draw_string(ThemeDB.fallback_font, _stock_rect().position + Vector2(0, _stock_rect().size.y * 0.6), "↺",
				HORIZONTAL_ALIGNMENT_CENTER, _stock_rect().size.x, 40, Color(1, 1, 1, 0.6))
	else:
		Cards.draw_card(board, _stock_rect(), 0, false)
	var w := _waste_rect()
	if engine.waste.is_empty():
		Cards.draw_card(board, w, -1)
	else:
		Cards.draw_card(board, w, engine.waste.back(), true, selected == WASTE)
	var font: Font = ThemeDB.fallback_font
	# 40 wider than the card on each side: the number was cut off under small cards
	board.draw_string(font, _stock_rect().position + Vector2(-40, _stock_rect().size.y + 26), tr("Stock: %d") % engine.stock.size(),
		HORIZONTAL_ALIGNMENT_CENTER, _stock_rect().size.x + 80, 20, Color(0.85, 0.9, 0.85))

func _slot_at(pos: Vector2) -> int:
	if _stock_rect().has_point(pos):
		return STOCK
	if _waste_rect().has_point(pos):
		return WASTE
	# topmost (lowest row drawn last) first
	for p in range(27, -1, -1):
		if engine.pyramid[p] != -1 and _slot_rect(p).has_point(pos):
			return p
	return -1

func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if end_dialog.visible:
		return
	var slot := _slot_at(event.position)
	if slot == STOCK:
		selected = -1
		engine.draw()
		_sfx("card_flip")
		_refresh()
		return
	if slot == -1 or engine.card_at(slot) == -1:
		selected = -1
		board.queue_redraw()
		return
	if PyrEngine.rank(engine.card_at(slot)) == 13:
		engine.try_remove(slot)
		_sfx("merge")
		selected = -1
	elif selected == -1 or selected == slot:
		selected = -1 if selected == slot else slot
	elif engine.try_remove(selected, slot):
		_sfx("merge")
		selected = -1
	else:
		selected = slot
	_refresh()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/pyramid/pyramid_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # §19f: pause menu as bare words
		"daily_helps": true,  # money model (owner 2026-12-23): 1 hint per 12 h, subscribers 5 a day
		"options": _add_card_backs,
		# Menu style (docs/MENU_STYLES.md): S4 Monument; colours analogous sand/gold/orange.
		"landing": "monument",
		"landing_style": MenuStyles,
		"title_font": "res://games/pyramid/title.ttf",
		"title_colors": [Color("ffd27a"), Color("ffb03c"), Color("ff7a3c")],
		"landing_colors": [Color("1a0e04"), Color("3a2208")],
		"menu_color": Color("ffb03c"),
		"help": preload("res://scripts/games/pyramid/pyramid_help.gd"),
		"info": info,
		"play_look": "pyramid", "play_color": Color("e8b25a"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Pair cards that add up to 13 and clear the pyramid.",
		"logo": _draw_home_logo,
		"modes": [{"text": "🔺  New game", "sub": "Solitaire", "action": _fresh_game}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Removes a pair that adds up to 13 (or a King) for you. A pyramid cleared with a hint does not count in your wins.", "action": _help_move}],
		"board": "Wins",
		"board_note": "Pyramids cleared.",
	})
	add_child(home)
	CardBacks.refresh(HomeKit.full_access())

## ⚙ Options: the card backs (subscriber looks).
func _add_card_backs(body: VBoxContainer) -> void:
	CardBacks.add_options(home, body, _redraw_cards)

## Reviews for hub.py boxes (tools/box_steps.json).
func review_win() -> void:
	for p in 28:
		engine.pyramid[p] = -1
	_refresh()

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y * 0.42, 70.0)
	var w := h * 0.7
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	var cards := [[0, 0, 12], [-1, 1, 7], [1, 1, 18], [-2, 2, 3], [0, 2, 47], [2, 2, 22]]
	for cd in cards:
		var r := Rect2(ctr + Vector2(cd[0] * w * 0.55 - w / 2.0, (cd[1] - 1.5) * h * 0.55), Vector2(w, h))
		Cards.draw_card(c, r, cd[2])

func _fresh_game() -> void:
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or end_dialog.visible or engine.is_won() or engine.is_stuck():
		return
	SaveUtil.write(SAVE_PATH, {"pyramid": engine.pyramid, "stock": engine.stock, "waste": engine.waste, "pass": engine.pass_no, "helped": helped})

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
	engine.pyramid = _ints(d.pyramid)
	engine.stock = _ints(d.stock)
	engine.waste = _ints(d.waste)
	engine.pass_no = int(d.get("pass", 1))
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

## 💡 help: removes a King, or two free cards that add up to 13.
func _help_move() -> bool:
	if not started or end_dialog.visible or engine.is_won():
		return false
	var free: Array = []
	for p in 28:
		if engine.is_free(p):
			free.append(p)
	if not engine.waste.is_empty():
		free.append(100)
	for a in free:
		if PyrEngine.rank(engine.card_at(a)) == 13 and engine.try_remove(a):
			return _help_done()
	for i in free.size():
		for j in range(i + 1, free.size()):
			if engine.try_remove(free[i], free[j]):
				return _help_done()
	return false

func _help_done() -> bool:
	helped = true
	_sfx("merge")
	selected = -1
	_refresh()
	return true

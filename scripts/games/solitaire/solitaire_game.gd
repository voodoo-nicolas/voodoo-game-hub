extends Control

## Landing menu style: S4 Monument (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/solitaire/menu_styles.gd")
const SolitaireEngine = preload("res://scripts/games/solitaire/solitaire_engine.gd")
const HomeKit = preload("res://scripts/games/solitaire/home_kit.gd")
const SoundLib = preload("res://scripts/games/solitaire/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"card_deal": "casino/card_place", "card_place": "casino/card_place", "card_flip": "casino/card_slide", "card_shuffle": "casino/card_shuffle"}
const CardData = preload("res://scripts/games/solitaire/card_data.gd")
const CardView = preload("res://scripts/games/solitaire/card_view.gd")
const CardBacks = preload("res://scripts/games/solitaire/card_backs.gd")
const Victory = preload("res://scripts/games/solitaire/solitaire_victory.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://solitaire_save.json"
## Every win, newest first: {"d": unix time, "t": seconds, "m": moves}.
const HISTORY_PATH := "user://solitaire_history.json"
const HISTORY_MAX := 200

const CARD_W := 84
const CARD_H := 118
const COL_GAP := 10
const ROW_GAP := 20
const FAN := 28
const BOARD_WIDTH := 7 * CARD_W + 6 * COL_GAP  # 648
const BOARD_HEIGHT := CARD_H + ROW_GAP + 18 * FAN + CARD_H  # generous room for deep piles

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine

var selected_pile: String = ""
var selected_pile_index: int = -1
var selected_card_index: int = -1

var board_area: Control
var board_holder: Control
var board_scroll: ScrollContainer
var timer_label: Label
var moves_label: Label
var undo_button: Button
var victory  # solitaire_victory.gd: the cascade + results panel
var pause_dialog: Control
var neon_bg: Control
var felt_bg: ColorRect
const FELT := Color(0.05, 0.34, 0.17)
const STYLE_PATH := "user://solitaire_style.json"

var elapsed_seconds: float = 0.0
## A 💡 Hint was used in this deal: its win goes in the History, not on the board or the records (§17.2c).
var helped: bool = false
## Double-click / double-tap: a second press on the same card this soon after
## the first sends it to its foundation.
const DOUBLE_TAP_MS := 400
## Finishing by itself: every card flies to its foundation, a new one
## taking off every FLY_GAP seconds, so several are in the air at once.
const FLY_TIME := 0.26
const FLY_GAP := 0.035
var last_press: Array = []  # [pile, pile_index, card_index, ticks_msec]
## Finishing by itself (every card face up, stock and waste empty). Input is
## ignored meanwhile; the tween belongs to this scene, so leaving stops it.
var autoplaying: bool = false
var autoplay_tween: Tween
var timer_running: bool = false
var game_active: bool = false

func _ready() -> void:
	preload("res://scripts/games/solitaire/solitaire_i18n.gd").install(self)
	Orientation.lock_portrait()
	# portrait-only ok: one centred table, sized by the window's height too, so a wide window shows all of it
	engine = SolitaireEngine.new()
	_build_ui()
	_start_new_game()  # a deal behind the Home screen; Resume / New deal there
	_chill_music()

## Chill background music from the hub's Music library (apps before v0.33 play none).
func _chill_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 0, 2.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _process(delta: float) -> void:
	if timer_running:
		elapsed_seconds += delta
		timer_label.text = _format_time(elapsed_seconds)

func _format_time(s: float) -> String:
	var total := int(s)
	return "%02d:%02d" % [int(total / 60), total % 60]

# ---------- UI construction ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	neon_bg = HomeKit.backdrop()
	add_child(neon_bg)
	felt_bg = ColorRect.new()
	felt_bg.color = FELT
	felt_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	felt_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(felt_bg)
	var style = SaveUtil.read(STYLE_PATH)
	CardView.classic = style == null or str(style.get("cards", "classic")) != "neon"
	_apply_card_style()

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 16)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_margin.add_child(top_bar)

	var pause_button := Button.new()
	pause_button.text = "⏸"
	pause_button.custom_minimum_size = Vector2(96, 64)
	pause_button.add_theme_font_size_override("font_size", 34)
	HomeKit.bare_button(pause_button, HomeKit.LIME)  # §19f: a bare icon
	pause_button.pressed.connect(_on_pause_pressed)
	top_bar.add_child(pause_button)

	timer_label = _stat_label("00:00")
	moves_label = _stat_label(tr("Moves: 0"))
	for l in [timer_label, moves_label]:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top_bar.add_child(l)

	undo_button = Button.new()
	undo_button.text = tr("Undo")
	undo_button.custom_minimum_size = Vector2(96, 64)
	HomeKit.bare_button(undo_button, HomeKit.LIME)  # §19f
	undo_button.pressed.connect(_on_undo_pressed)
	top_bar.add_child(undo_button)

	board_scroll = ScrollContainer.new()
	board_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The board shrinks to the screen width instead of scrolling sideways.
	board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# A finger drag on a card must lift it, not scroll the board: scrolling only starts
	# once the finger has moved well past the drag threshold.
	board_scroll.scroll_deadzone = 48
	root.add_child(board_scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_scroll.add_child(center)

	# board_area keeps the fixed 648-wide layout and is scaled down to fit;
	# the holder reserves the scaled size so the containers lay out around it.
	board_holder = Control.new()
	center.add_child(board_holder)
	board_area = Control.new()
	board_area.custom_minimum_size = Vector2(BOARD_WIDTH, BOARD_HEIGHT)
	board_area.size = Vector2(BOARD_WIDTH, BOARD_HEIGHT)
	board_holder.add_child(board_area)
	board_scroll.resized.connect(_fit_board)

	_build_win_dialog()
	_build_pause_dialog()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/solitaire/solitaire_help.gd"))
		info.stats["_seen"] = 1  # How to Play is on the Landing; no card before it (owner 2026-10-07)
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

## Classic (white cards on green felt, the default) or Neon cards.
func _apply_card_style() -> void:
	# The shared felt texture (kit backdrop) shows in both; the flat felt is only
	# the fallback on apps that don't have the texture yet.
	var textured: bool = HomeKit.bg_texture() != null
	felt_bg.visible = CardView.classic and not textured
	neon_bg.visible = textured or not CardView.classic

func _pick_card_style(i: int) -> void:
	CardView.classic = i == 0
	SaveUtil.write(STYLE_PATH, {"cards": "classic" if CardView.classic else "neon"})
	_apply_card_style()
	_render()

## The kit's Look (Options): Classic = these white cards on felt, Voodoo =
## the neon cards with voodoo-doll backs. Same file as before, so a player's
## earlier "neon" pick carries over (_current_skin).
func _set_skin(name: String) -> void:
	var classic := name != "voodoo"
	if classic == CardView.classic:
		return
	_pick_card_style(0 if classic else 1)

func _current_skin() -> String:
	return "classic" if CardView.classic else "voodoo"

func _add_style_picker(box: VBoxContainer) -> void:
	box.add_child(home.section("Cards"))
	box.add_child(home.choice_row(["Classic", "Neon"], 0 if CardView.classic else 1, _pick_card_style))

func _fit_board() -> void:
	var avail: float = board_scroll.size.x - 8.0
	# Also by the height left under the bar: a wide window used to cut the long columns off (§8.4).
	var need := _board_need()
	var s: float = clampf(minf(avail / BOARD_WIDTH, (board_scroll.size.y - 8.0) / need), 0.3, 1.25)
	board_area.scale = Vector2(s, s)
	board_holder.custom_minimum_size = Vector2(BOARD_WIDTH, need) * s

## Height of the board as dealt now: the top row and the longest column.
func _board_need() -> float:
	var longest := 1
	for pile in engine.tableau:
		longest = maxi(longest, pile.size())
	# (never shorter than a 12-card column, so the cards don't change size at every move)
	return CARD_H + ROW_GAP + (maxi(longest, 12) - 1) * FAN + CARD_H + 12.0

func _stat_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	return l

func _build_win_dialog() -> void:
	victory = Victory.new()
	add_child(victory)
	victory.new_deal.connect(_on_victory_new_deal)
	victory.show_history.connect(_show_history)
	victory.show_leaderboard.connect(_on_victory_leaderboard)
	victory.go_home.connect(_go_home)

func _on_victory_new_deal() -> void:
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _on_victory_leaderboard() -> void:
	home._show_leaderboard()

func _build_pause_dialog() -> void:
	pause_dialog = ColorRect.new()
	pause_dialog.color = Color(0, 0, 0, 0.75)
	pause_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_dialog.visible = false
	add_child(pause_dialog)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_dialog.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.14, 0.18)
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_left = 16
	sb.corner_radius_bottom_right = 16
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := Label.new()
	title.text = tr("Paused")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HomeKit.LIME.lerp(Color.WHITE, 0.7))
	title.add_theme_color_override("font_outline_color", Color(HomeKit.LIME, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var resume_btn := Button.new()
	resume_btn.text = tr("Resume")
	resume_btn.custom_minimum_size = Vector2(220, 48)
	resume_btn.pressed.connect(_on_resume_pressed)
	box.add_child(resume_btn)

	var new_deal_btn := Button.new()
	new_deal_btn.text = tr("New Deal")
	new_deal_btn.custom_minimum_size = Vector2(220, 44)
	new_deal_btn.pressed.connect(func():
		pause_dialog.visible = false
		SaveUtil.delete(SAVE_PATH)
		_start_new_game()
	)
	box.add_child(new_deal_btn)

	var exit_btn := Button.new()
	exit_btn.text = tr("Exit to Hub")
	exit_btn.custom_minimum_size = Vector2(220, 44)
	exit_btn.pressed.connect(func():
		_save_game()
		get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")
	)
	box.add_child(exit_btn)

# ---------- game flow ----------

func _start_new_game() -> void:
	_stop_autoplay()
	engine.new_game()
	elapsed_seconds = 0.0
	helped = false
	timer_running = true
	game_active = true
	_clear_selection()
	victory.stop()
	board_area.visible = true
	_render()

func _on_pause_pressed() -> void:
	home.pause()

func _on_resume_pressed() -> void:
	pause_dialog.visible = false
	timer_running = true

func _on_undo_pressed() -> void:
	if autoplaying or not game_active or not engine.can_undo():
		return
	engine.undo()
	_clear_selection()
	_render()

func _clear_selection() -> void:
	selected_pile = ""
	selected_pile_index = -1
	selected_card_index = -1

func _col_x(col: int) -> float:
	return col * (CARD_W + COL_GAP)

# ---------- rendering ----------

func _render() -> void:
	for child in board_area.get_children():
		board_area.remove_child(child)
		child.queue_free()

	# stock (column 0)
	var stock_view := CardView.new()
	stock_view.setup("stock", 0, 0)
	stock_view.position = Vector2(_col_x(0), 0)
	if engine.stock.is_empty():
		stock_view.show_empty_slot()
	else:
		stock_view.show_face_down()
	stock_view.card_pressed.connect(_on_card_pressed)
	stock_view.drag_started.connect(_on_drag_started)
	board_area.add_child(stock_view)

	# waste (column 1)
	if engine.waste.is_empty():
		var empty_waste := CardView.new()
		empty_waste.setup("waste", 0, -1)
		empty_waste.position = Vector2(_col_x(1), 0)
		empty_waste.show_empty_slot()
		empty_waste.card_pressed.connect(_on_card_pressed)
		empty_waste.drag_started.connect(_on_drag_started)
		board_area.add_child(empty_waste)
	else:
		var top_index: int = engine.waste.size() - 1
		var waste_view := CardView.new()
		waste_view.setup("waste", 0, top_index)
		waste_view.position = Vector2(_col_x(1), 0)
		waste_view.show_face_up(engine.waste[top_index])
		waste_view.set_selected(selected_pile == "waste")
		waste_view.card_pressed.connect(_on_card_pressed)
		waste_view.drag_started.connect(_on_drag_started)
		board_area.add_child(waste_view)

	# foundations (columns 3..6)
	for s in range(4):
		var fview := CardView.new()
		fview.setup("foundation", s, engine.foundations[s].size() - 1)
		fview.position = Vector2(_col_x(3 + s), 0)
		if engine.foundations[s].is_empty():
			fview.show_empty_slot()
		else:
			fview.show_face_up(engine.foundations[s].back())
		fview.card_pressed.connect(_on_card_pressed)
		fview.drag_started.connect(_on_drag_started)
		board_area.add_child(fview)

	# tableau
	var tableau_top: float = CARD_H + ROW_GAP
	for col in range(7):
		var pile: Array = engine.tableau[col]
		if pile.is_empty():
			var empty_col := CardView.new()
			empty_col.setup("tableau", col, -1)
			empty_col.position = Vector2(_col_x(col), tableau_top)
			empty_col.show_empty_slot()
			empty_col.card_pressed.connect(_on_card_pressed)
			empty_col.drag_started.connect(_on_drag_started)
			board_area.add_child(empty_col)
			continue
		for i in range(pile.size()):
			var cview := CardView.new()
			cview.setup("tableau", col, i)
			cview.position = Vector2(_col_x(col), tableau_top + i * FAN)
			var card = pile[i]
			if card.face_up:
				cview.show_face_up(card)
				cview.set_selected(selected_pile == "tableau" and selected_pile_index == col and selected_card_index == i)
			else:
				cview.show_face_down()
			cview.card_pressed.connect(_on_card_pressed)
			cview.drag_started.connect(_on_drag_started)
			board_area.add_child(cview)

	moves_label.text = tr("Moves: %d") % engine.move_count
	_fit_board()

# ---------- interaction ----------

func _on_card_pressed(pile: String, pile_index: int, card_index: int) -> void:
	if autoplaying:
		return
	var now := Time.get_ticks_msec()
	var is_double: bool = not last_press.is_empty() and last_press[0] == pile and last_press[1] == pile_index \
		and last_press[2] == card_index and now - int(last_press[3]) <= DOUBLE_TAP_MS
	last_press = [] if is_double else [pile, pile_index, card_index, now]
	if is_double and _send_to_foundation(pile, pile_index, card_index):
		_clear_selection()
		_after_move()
		return

	if pile == "stock":
		var recycling: bool = engine.stock.is_empty()
		engine.draw_from_stock()
		# A card sliding off the deck; the waste going back under it is a softer shuffle.
		_sfx("card_shuffle" if recycling else "card_deal")
		_clear_selection()
		_render()
		return

	if selected_pile == "":
		_try_select(pile, pile_index, card_index)
		return

	# tapping the currently-selected card again deselects it
	if selected_pile == pile and selected_pile_index == pile_index and selected_card_index == card_index:
		_clear_selection()
		_render()
		return

	var moved := _try_move_to(pile, pile_index)
	if moved:
		_clear_selection()
		_after_move()
		return
	# not a valid destination -- maybe they're picking a new source instead
	_try_select(pile, pile_index, card_index)
	_render()

## The top card of a tableau column (or the waste) straight to its foundation.
func _send_to_foundation(pile: String, pile_index: int, card_index: int) -> bool:
	if pile == "waste":
		return engine.move_waste_to_foundation()
	if pile == "tableau" and card_index >= 0 and card_index == engine.tableau[pile_index].size() - 1:
		return engine.move_tableau_to_foundation(pile_index)
	return false

func _after_move() -> void:
	_sfx("card_place")
	_render()
	if engine.is_won():
		_record_win()
		_show_win()
	elif _can_autocomplete():
		_start_autoplay()

## Like the classic Windows game: once nothing is hidden and the stock is
## used up, the rest is a formality, so the cards fly up by themselves.
func _can_autocomplete() -> bool:
	if not engine.stock.is_empty() or not engine.waste.is_empty():
		return false
	for pile in engine.tableau:
		for c in pile:
			if not c.face_up:
				return false
	return true

## The game is decided, so it's recorded now; the board keeps showing the
## old layout while the cards fly (they land on top of the foundations),
## then one _render() shows the result.
func _start_autoplay() -> void:
	autoplaying = true
	var flights: Array = []  # [card, column, index in column]
	while not engine.is_won():
		# lowest card that can go up first, so every foundation fills evenly
		var best_col := -1
		for col in range(7):
			var pile: Array = engine.tableau[col]
			if pile.is_empty():
				continue
			var card = pile.back()
			if engine._can_place_on_foundation(card, card.suit) and (best_col < 0 or card.rank < engine.tableau[best_col].back().rank):
				best_col = col
		if best_col < 0:
			break  # can't happen with everything face up, but never hang
		var idx: int = engine.tableau[best_col].size() - 1
		flights.append([engine.tableau[best_col][idx], best_col, idx])
		engine.move_tableau_to_foundation(best_col)
	if not engine.is_won():
		autoplaying = false
		_render()
		return
	_record_win()
	autoplay_tween = create_tween().set_parallel(true)
	for i in flights.size():
		var card = flights[i][0]
		var col: int = flights[i][1]
		var idx: int = flights[i][2]
		var source: Control = null
		for child in board_area.get_children():
			if child.pile == "tableau" and child.pile_index == col and child.card_index == idx:
				source = child
		var flyer := CardView.new()
		flyer.setup("flying", -1, -1)
		flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flyer.position = Vector2(_col_x(col), CARD_H + ROW_GAP + idx * FAN)
		flyer.show_face_up(card)
		flyer.visible = false
		board_area.add_child(flyer)
		var t0: float = i * FLY_GAP
		autoplay_tween.tween_callback(_launch_flyer.bind(source, flyer)).set_delay(t0)
		autoplay_tween.tween_property(flyer, "position", Vector2(_col_x(3 + card.suit), 0), FLY_TIME) \
			.set_delay(t0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		autoplay_tween.tween_callback(_sfx.bind("card_place")).set_delay(t0 + FLY_TIME)
	autoplay_tween.chain().tween_callback(_finish_autoplay)

func _launch_flyer(source: Control, flyer: Control) -> void:
	if is_instance_valid(source):
		source.visible = false
	flyer.visible = true

func _finish_autoplay() -> void:
	autoplaying = false
	_render()
	_show_win()

func _stop_autoplay() -> void:
	autoplaying = false
	if autoplay_tween:
		autoplay_tween.kill()

# ---------- drag and drop ----------
# Tapping still works (select, then tap the destination). Dragging a face-up
# tableau card (with the cards on it) or the waste card lifts it; dropping on
# a column or foundation plays the move if the rules allow it, otherwise it
# snaps back. Mouse events only: a phone's touch is emulated as the mouse.

var _drag: Dictionary = {}  # pile, pile_index, card_index, ghost, grab (board units)

func _on_drag_started(pile: String, pile_index: int, card_index: int) -> void:
	if autoplaying or not _drag.is_empty() or not game_active:
		return
	var cards: Array = []
	if pile == "tableau" and card_index >= 0 and engine.tableau[pile_index][card_index].face_up:
		cards = engine.tableau[pile_index].slice(card_index)
	elif pile == "waste" and card_index >= 0:
		cards = [engine.waste[card_index]]
	else:
		return
	var scale_k: float = board_area.scale.x
	var ghost := Control.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.z_index = 100
	ghost.scale = Vector2(scale_k, scale_k)
	for i in cards.size():
		var cv := CardView.new()
		cv.setup("drag", -1, -1)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.position = Vector2(0, i * FAN)
		cv.show_face_up(cards[i])
		ghost.add_child(cv)
	add_child(ghost)
	# Hide the lifted cards on the board.
	for child in board_area.get_children():
		if child.pile == pile and child.pile_index == pile_index and child.card_index >= card_index:
			child.visible = false
	var source_pos := Vector2.ZERO
	if pile == "tableau":
		source_pos = Vector2(_col_x(pile_index), CARD_H + ROW_GAP + card_index * FAN)
	else:
		source_pos = Vector2(_col_x(1), 0)
	var grab: Vector2 = board_area.get_local_mouse_position() - source_pos
	_drag = {"pile": pile, "pile_index": pile_index, "card_index": card_index, "ghost": ghost, "grab": grab}
	_clear_selection()
	_move_ghost()
	_sfx("card_flip")

func _move_ghost() -> void:
	var ghost: Control = _drag.ghost
	ghost.global_position = get_global_mouse_position() - _drag.grab * board_area.scale.x

## Drag detection lives here, not only in the cards' own _gui_input: on a phone the
## touch is also seen by the ScrollContainer around the board, and the cards never
## got the motion they need. _input sees the (emulated) mouse first, whatever is under it.
var _press: Dictionary = {}  # a possible drag: pile, pile_index, card_index, at (viewport px)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = _source_under(get_global_mouse_position()) if _drag.is_empty() and not autoplaying and game_active else {}
			if not _press.is_empty():
				_press["at"] = get_global_mouse_position()
		else:
			_press = {}
			if not _drag.is_empty():
				_drop()
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if not _drag.is_empty():
			_move_ghost()
		elif not _press.is_empty() and get_global_mouse_position().distance_to(_press.at) > CardView.DRAG_START:
			var p: Dictionary = _press
			_press = {}
			_on_drag_started(p.pile, p.pile_index, p.card_index)
		return
	# While a card is lifted the board must not scroll under it.
	if not _drag.is_empty() and (event is InputEventScreenDrag or event is InputEventScreenTouch):
		get_viewport().set_input_as_handled()

## The card under a screen point if it can be lifted (face-up tableau card or the waste top).
func _source_under(p: Vector2) -> Dictionary:
	var kids := board_area.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var v = kids[i]
		if not v.visible or v.card_index < 0:
			continue
		var local: Vector2 = v.get_global_transform().affine_inverse() * p
		if Rect2(Vector2.ZERO, v.size).has_point(local):
			if v.pile == "tableau" and engine.tableau[v.pile_index][v.card_index].face_up:
				return {"pile": "tableau", "pile_index": v.pile_index, "card_index": v.card_index}
			if v.pile == "waste":
				return {"pile": "waste", "pile_index": 0, "card_index": v.card_index}
			return {}
	return {}

## Where the lifted card's centre is: a foundation (top row, columns 3-6) or a
## tableau column (columns 0-6, below the top row).
func _drop() -> void:
	var d := _drag
	_drag = {}
	d.ghost.queue_free()
	var centre: Vector2 = board_area.get_local_mouse_position() - d.grab + Vector2(CARD_W, CARD_H) / 2.0
	var col: int = floori(centre.x / (CARD_W + COL_GAP))
	var moved := false
	if col >= 0 and col <= 6:
		selected_pile = d.pile
		selected_pile_index = d.pile_index
		selected_card_index = d.card_index
		if centre.y < CARD_H + ROW_GAP / 2.0:
			if col >= 3:
				moved = _try_move_to("foundation", col - 3)
		else:
			moved = _try_move_to("tableau", col)
	_clear_selection()
	if moved:
		_after_move()
	else:
		_sfx("invalid")
		_render()

func _try_select(pile: String, pile_index: int, card_index: int) -> void:
	if pile == "tableau" and card_index >= 0 and engine.tableau[pile_index][card_index].face_up:
		selected_pile = "tableau"
		selected_pile_index = pile_index
		selected_card_index = card_index
		_render()
	elif pile == "waste" and card_index >= 0:
		selected_pile = "waste"
		selected_pile_index = 0
		selected_card_index = card_index
		_render()
	# foundations and empty/face-down cells aren't valid selection sources

func _try_move_to(dest_pile: String, dest_index: int) -> bool:
	if selected_pile == "tableau":
		if dest_pile == "tableau":
			return engine.move_tableau_to_tableau(selected_pile_index, selected_card_index, dest_index)
		elif dest_pile == "foundation":
			# only the top card of the tableau pile can go to a foundation
			if selected_card_index == engine.tableau[selected_pile_index].size() - 1:
				return engine.move_tableau_to_foundation(selected_pile_index)
			return false
	elif selected_pile == "waste":
		if dest_pile == "tableau":
			return engine.move_waste_to_tableau(dest_index)
		elif dest_pile == "foundation":
			return engine.move_waste_to_foundation()
	return false

var _last_win: Dictionary = {}

## Stats, history and the save, once per game (the cards may still be flying).
func _record_win() -> void:
	timer_running = false
	game_active = false
	SaveUtil.delete(SAVE_PATH)
	var history := _read_history()
	var win := {"d": int(Time.get_unix_time_from_system()), "t": int(elapsed_seconds), "m": engine.move_count}
	if helped:
		win["h"] = true
	history.push_front(win)
	if history.size() > HISTORY_MAX:
		history.resize(HISTORY_MAX)
	SaveUtil.write(HISTORY_PATH, {"wins": history})
	_last_win = {"time": int(elapsed_seconds), "moves": engine.move_count, "wins": history.size(), "win_no": history.size()}
	_last_win.helped = helped
	if info and helped:
		_last_win.wins = int(info.stats.get("Games won", 0))
	elif info:
		info.add("Games won")
		_last_win.best_time = info.low("Best time", int(elapsed_seconds))
		_last_win.best_moves = info.low("Fewest moves", engine.move_count)
		_last_win.wins = int(info.stats.get("Games won", history.size()))
		_last_win.win_no = _last_win.wins

func _show_win() -> void:
	_sfx("record" if _last_win.get("best_time", false) or _last_win.get("best_moves", false) else "win")
	if info and info.has_method("_buzz"):
		info._buzz()
	var to_me: Transform2D = victory.get_global_transform().affine_inverse() * board_area.get_global_transform()
	var slots: Array = []
	for s in 4:
		var p: Vector2 = to_me * Vector2(_col_x(3 + s), 0)
		slots.append(Rect2(p, to_me * Vector2(_col_x(3 + s) + CARD_W, CARD_H) - p))
	board_area.visible = false
	victory.start(engine.foundations, slots, _last_win)

func _read_history() -> Array:
	var data = SaveUtil.read(HISTORY_PATH)
	if data is Dictionary and data.get("wins") is Array:
		return data.wins
	return []

## 📜 History: the totals, then every win (newest first), bests marked.
func _show_history() -> void:
	var parts: Array = home._overlay(tr("📜 History"), HomeKit.PURPLE, true)
	parts[0].visible = true
	var body: VBoxContainer = parts[1]
	var wins := _read_history()
	var total: int = int(info.stats.get("Games won", wins.size())) if info else wins.size()
	var best_t := -1
	var best_m := -1
	var sum_t := 0
	for w in wins:
		var t := int(w.get("t", 0))
		var m := int(w.get("m", 0))
		sum_t += t
		if w.get("h", false):
			continue  # won with a hint: no record
		best_t = t if best_t < 0 else mini(best_t, t)
		best_m = m if best_m < 0 else mini(best_m, m)
	body.add_child(home._row(tr("Games won"), str(total), HomeKit.WHITE, HomeKit.LIME, true))
	if best_t >= 0:
		body.add_child(home._row(tr("Best time"), _format_clock(best_t), HomeKit.WHITE, HomeKit.CYAN))
		body.add_child(home._row(tr("Fewest moves"), str(best_m), HomeKit.WHITE, HomeKit.PINK))
	if not wins.is_empty():
		body.add_child(home._row(tr("Average time"), _format_clock(roundi(float(sum_t) / wins.size())), HomeKit.WHITE, HomeKit.CYAN))
	body.add_child(HomeKit.gap(6))
	body.add_child(home._section(tr("Recent wins")))
	if wins.is_empty():
		body.add_child(HomeKit.label(tr("No wins yet. Finish a deal and it shows up here."), 24, HomeKit.DIM, true))
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	for i in wins.size():
		var w: Dictionary = wins[i]
		var t := int(w.get("t", 0))
		var m := int(w.get("m", 0))
		var when: Dictionary = Time.get_datetime_dict_from_unix_time(int(w.get("d", 0)) + bias)
		var date := "%04d-%02d-%02d  %02d:%02d" % [when.year, when.month, when.day, when.hour, when.minute]
		body.add_child(_history_row(maxi(total, wins.size()) - i, date, t, m, t == best_t and not w.get("h", false), m == best_m and not w.get("h", false), w.get("h", false)))
	if total > wins.size():
		body.add_child(HomeKit.label(tr("Wins from before the history was kept: %d") % (total - wins.size()), 22, HomeKit.DIM, true))

## One win: number and date on the left, time and moves on the right; a
## best time or fewest moves is gold.
func _history_row(n: int, date: String, t: int, m: int, best_time: bool, best_moves: bool, hinted: bool = false) -> Control:
	var star: bool = best_time or best_moves
	var edge: Color = HomeKit.GOLD if star else HomeKit.PURPLE
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	# (a framed card per win until 2026-12-24; now a line under each: §19f)
	sb.bg_color = Color(edge, 0.0)
	sb.border_color = Color(edge, 0.8) if star else Color(1, 1, 1, 0.14)
	sb.border_width_bottom = 2 if star else 1
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	panel.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	row.add_child(left)
	left.add_child(HomeKit.label(("★ " if star else "") + "#%d" % n, 28, HomeKit.GOLD if star else HomeKit.WHITE))
	left.add_child(HomeKit.label(date + ("  💡" if hinted else ""), 20, HomeKit.DIM))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 0)
	row.add_child(right)
	var tl := HomeKit.label(_format_clock(t), 28, HomeKit.GOLD if best_time else HomeKit.CYAN)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(tl)
	var ml := HomeKit.label(tr("%d moves") % m, 20, HomeKit.GOLD if best_moves else HomeKit.DIM)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(ml)
	return panel

func _format_clock(s: int) -> String:
	return "%d:%02d" % [int(s / 60), s % 60]

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.play(sound)

# ---------- save / load ----------

func _serialize_pile(pile: Array) -> Array:
	var out := []
	for c in pile:
		out.append({"rank": c.rank, "suit": c.suit, "face_up": c.face_up})
	return out

func _deserialize_pile(data: Array) -> Array:
	var out := []
	for d in data:
		out.append(CardData.new(int(d.rank), int(d.suit), bool(d.face_up)))
	return out

func _save_game() -> void:
	if not game_active:
		return
	var tableau_data := []
	for pile in engine.tableau:
		tableau_data.append(_serialize_pile(pile))
	var foundations_data := []
	for pile in engine.foundations:
		foundations_data.append(_serialize_pile(pile))

	SaveUtil.write(SAVE_PATH, {
		"tableau": tableau_data,
		"foundations": foundations_data,
		"stock": _serialize_pile(engine.stock),
		"waste": _serialize_pile(engine.waste),
		"move_count": engine.move_count,
		"elapsed_seconds": elapsed_seconds,
		"helped": helped,
	})

## Returns true if a saved game was found and loaded.
func _load_saved_game() -> bool:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null:
		return false

	engine.tableau = []
	for pile in data.tableau:
		engine.tableau.append(_deserialize_pile(pile))
	engine.foundations = []
	for pile in data.foundations:
		engine.foundations.append(_deserialize_pile(pile))
	engine.stock = _deserialize_pile(data.stock)
	engine.waste = _deserialize_pile(data.waste)
	engine.move_count = int(data.move_count)

	elapsed_seconds = float(data.elapsed_seconds)
	helped = bool(data.get("helped", false))
	timer_running = true
	game_active = true
	_clear_selection()
	victory.stop()
	board_area.visible = true
	pause_dialog.visible = false
	_render()
	return true

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/solitaire/solitaire_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # §19f: pause menu as bare words
		"daily_helps": true,  # money model (owner 2026-12-23): 1 hint per 12 h, subscribers 5 a day
		"options": _add_card_backs,
		# Menu style (docs/MENU_STYLES.md): S4 Monument; colours palette: felt green, gold, ivory.
		"landing": "monument",
		"landing_style": MenuStyles,
		"title_font": "res://games/solitaire/title.ttf",
		"title_colors": [Color("ffd23c"), Color("f4ecd8")],
		"landing_colors": [Color("0b2a1c"), Color("145a38")],
		"menu_color": Color("ffd23c"),
		"help": preload("res://scripts/games/solitaire/solitaire_help.gd"),
		"info": info,
		"play_look": "crown", "play_color": Color("e8b93a"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"subtitle": "Classic Klondike: build up the foundations from Ace to King.",
		"logo": _draw_home_logo,
		"modes": [{"text": "🃏  New deal", "sub": "Draw one", "action": _fresh_deal}],
		"save_path": SAVE_PATH,
		"resume": _resume_saved,
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Makes one good move for you. A deal won with a hint goes in your History, not in Games won or the records.", "action": _help_move}],
		"board": "Games won",
		"board_note": "Games won, all time.",
		"more": [["📜 History", HomeKit.PURPLE, _show_history]],
		# The card look moved to ⚙ Options → Look (STANDARDS §9); the old
		# "Cards" picker (_add_style_picker) is kept for reference.
	})
	add_child(home)
	CardBacks.refresh(HomeKit.full_access())

## ⚙ Options: the card backs (subscriber looks).
func _add_card_backs(body: VBoxContainer) -> void:
	CardBacks.add_options(home, body, _render)

## Reviews for hub.py boxes (tools/box_steps.json).
func review_win() -> void:
	for s in 4:
		engine.foundations[s] = []
		for r in range(1, 14):
			engine.foundations[s].append(CardData.new(r, s, true))
	elapsed_seconds = 257
	engine.move_count = 121
	_record_win()
	_show_win()
	victory._show_panel()

func review_long() -> void:
	engine.tableau[6] = []
	for i in 6:
		engine.tableau[6].append(CardData.new(i + 1, 0, false))
	for r in range(13, 0, -1):
		engine.tableau[6].append(CardData.new(r, r % 2, true))
	_render()

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	# all four aces stay inside the box: 4 cards and 3 gaps are 4.3 card widths
	var h := minf(minf(c.size.y * 0.8, 140.0), c.size.x * 0.96 / (4.3 * 0.68))
	if size.x > size.y:
		h *= 0.85   # with the shift below: clear of the Skull badge
	var w := h * 0.68
	var o := Vector2(c.size.x / 2.0 - w * 2.15, c.size.y / 2.0 - h / 2.0)
	if size.x > size.y:   # a sideways window: clear of the Skull badge in the corner
		o.x = maxf(0.0, o.x - 150.0)
	var suits := ["♠", "♥", "♦", "♣"]
	for i in 4:
		var r := Rect2(o + Vector2(i * w * 1.1, 0), Vector2(w, h))
		var red: bool = i == 1 or i == 2
		c.draw_rect(r, Color(0.05, 0.07, 0.15))
		HomeKit.glow_rect(c, r, HomeKit.PINK if red else HomeKit.CYAN, 2.0)
		HomeKit.glow_text(c, r.get_center() + Vector2(0, -h * 0.12), "A", int(h * 0.3), Color.WHITE)
		HomeKit.glow_text(c, r.get_center() + Vector2(0, h * 0.2), suits[i], int(h * 0.26), HomeKit.PINK if red else HomeKit.CYAN)

func _fresh_deal() -> void:
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _resume_saved() -> void:
	if not _load_saved_game():
		_start_new_game()

# ---------- helps (STANDARDS §17) ----------

## 💡 help: makes one useful move: a card up to its foundation, a run that
## uncovers a face-down card, or the waste card onto the tableau.
func _help_move() -> bool:
	if not game_active or autoplaying or engine.is_won():
		return false
	var moved := false
	for c in 7:
		if not moved and engine.move_tableau_to_foundation(c):
			moved = true
	if not moved and engine.move_waste_to_foundation():
		moved = true
	if not moved:
		for c in 7:
			var col: Array = engine.tableau[c]
			var k := -1
			for i in col.size():
				if col[i].face_up:
					k = i
					break
			if k <= 0 or moved:
				continue  # nothing hidden under this run (or a king alone)
			for to in 7:
				if not moved and engine.move_tableau_to_tableau(c, k, to):
					moved = true
	if not moved:
		for to in 7:
			if not moved and engine.move_waste_to_tableau(to):
				moved = true
	if not moved and not (engine.stock.is_empty() and engine.waste.is_empty()):
		# Nothing to play: the move is to turn the next card of the stock.
		engine.draw_from_stock()
		_sfx("card_deal")
		helped = true
		_clear_selection()
		_render()
		return true
	if not moved:
		return false
	helped = true
	timer_running = true
	_clear_selection()
	_after_move()
	return true

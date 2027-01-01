extends Control

## Yacht Dice -- roll up to three times, tap dice to hold them, then tap a box
## on the scorecard to score this turn. Solo, or 2-4 players passing the
## phone: each has their own scorecard and they take turns.

## Landing menu style: S9 Arcade Marquee (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/yacht/menu_styles.gd")
const YEngine = preload("res://scripts/games/yacht/yacht_engine.gd")
const HomeKit = preload("res://scripts/games/yacht/home_kit.gd")
## Dec-2026 audit: shaded, tumbling dice (dice kit) and recorded sounds (shared library).
const DiceKit = preload("res://scripts/games/yacht/dice_kit.gd")
const SoundLib = preload("res://scripts/games/yacht/sound_lib.gd")
const LIB_SOUNDS := {"dice_roll": "casino/dice_throw", "toggle": "casino/dice_grab", "merge": "casino/chips_stack"}
## Yacht's own dice: ivory with navy pips (Classic); cyan outline (Skull look).
const DIE_BODY := Color("f6f1e6")
const DIE_PIP := Color("14305a")
const ROLL_TIME := 0.4  # how long the dice tumble on screen (look only)
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const BEST_PATH := "user://yacht_best.json"
const SAVE_PATH := "user://yacht_save.json"
const PIPS := {1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]]}

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: YEngine
var dice_row: Control
var roll_btn: Button
var total_label: Label
var hint_label: Label
var cat_buttons: Dictionary = {}
var end_dialog: ColorRect
var started := false  # a game is on (not just the one behind Home)
var helped := false   # the Extra roll was used in this game: it can't set a record (STANDARDS §17.2c)
var best: int = 0
var shake: float = 0.0
var body_box: BoxContainer
var dice_side: VBoxContainer
var bonus_bar: ProgressBar
var flash: Label
var flash_tween: Tween
## Pass-and-play: how many players, whose turn, and each one's scorecard
## ({"scores", "bonus"}); the engine holds the current player's card.
var players: int = 1
var turn: int = 0
var cards: Array = []
const P_COLORS := [Color("29e6ff"), Color("ff2bd6"), Color("7dff3a"), Color("ffae2b")]

func _ready() -> void:
	preload("res://scripts/games/yacht/yacht_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = YEngine.new()
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = int(data.get("best", 0))
	_build_ui()
	_start()
	started = false

func _names() -> Dictionary:
	return {"ones": tr("Ones"), "twos": tr("Twos"), "threes": tr("Threes"), "fours": tr("Fours"), "fives": tr("Fives"),
		"sixes": tr("Sixes"), "three_kind": tr("3 of a Kind"), "four_kind": tr("4 of a Kind"), "full_house": tr("Full House"),
		"small_straight": tr("Small Straight"), "large_straight": tr("Large Straight"), "yacht": tr("Yacht"), "chance": tr("Chance")}

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)

	#var root := VBoxContainer.new()
	#root.set_anchors_preset(Control.PRESET_FULL_RECT)
	#root.add_theme_constant_override("separation", 12)
	#add_child(root)
	# Dec-2026 audit: the top bar stays on top; under it the dice side and the score card sit
	# one above the other on a phone and side by side on a wide (PC) window.
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	add_child(page)
	var root := page
	body_box = BoxContainer.new()
	body_box.vertical = true
	body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_box.add_theme_constant_override("separation", 12)
	dice_side = VBoxContainer.new()
	dice_side.add_theme_constant_override("separation", 12)
	dice_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.add_child(dice_side)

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
	HomeKit.bare_button(hub_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		hub_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🎲 Yacht Dice")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	HomeKit.bare_button(restart_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		restart_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.add_theme_font_size_override("font_size", 26)
	restart_btn.pressed.connect(_start)
	bar.add_child(restart_btn)

	root.add_child(body_box)
	root = dice_side
	total_label = Label.new()
	total_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # Spanish at text size 1.4 pushed the page off the phone
	total_label.add_theme_font_size_override("font_size", 28)
	total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(total_label)

	# How close the upper section is to its 63-point bonus.
	var bc := CenterContainer.new()
	root.add_child(bc)
	bonus_bar = ProgressBar.new()
	bonus_bar.max_value = YEngine.UPPER_BONUS_AT
	bonus_bar.show_percentage = false
	bonus_bar.custom_minimum_size = Vector2(320, 12)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.16)
	bar_bg.set_corner_radius_all(6)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = DiceKit.GOLD
	bar_fill.set_corner_radius_all(6)
	bonus_bar.add_theme_stylebox_override("background", bar_bg)
	bonus_bar.add_theme_stylebox_override("fill", bar_fill)
	bc.add_child(bonus_bar)

	dice_row = Control.new()
	dice_row.custom_minimum_size = Vector2(0, 170)
	dice_row.mouse_filter = Control.MOUSE_FILTER_STOP
	dice_row.draw.connect(_draw_dice)
	dice_row.gui_input.connect(_on_dice_input)
	root.add_child(dice_row)

	hint_label = Label.new()
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_font_size_override("font_size", 24)
	hint_label.add_theme_color_override("font_color", Color(0.8, 0.9, 0.85))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint_label)

	var rc := CenterContainer.new()
	root.add_child(rc)
	roll_btn = Button.new()
	roll_btn.custom_minimum_size = Vector2(320, 80)
	roll_btn.add_theme_font_size_override("font_size", 30)
	roll_btn.pressed.connect(_on_roll)
	roll_btn.set_meta("sfx", "")  # _on_roll rattles the dice instead of a tap
	rc.add_child(roll_btn)

	# "YACHT!" and "+25" pop over the dice (never takes a tap).
	flash = Label.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.add_theme_font_size_override("font_size", 64)
	flash.add_theme_color_override("font_color", DiceKit.GOLD)
	flash.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	flash.add_theme_constant_override("outline_size", 10)
	flash.modulate.a = 0.0
	dice_row.add_child(flash)

	var gm := MarginContainer.new()
	gm.add_theme_constant_override("margin_left", 16)
	gm.add_theme_constant_override("margin_right", 16)
	gm.add_theme_constant_override("margin_bottom", 30)
	gm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.add_child(gm)
	resized.connect(_fit_window)
	_fit_window()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	gm.add_child(grid)
	for cat in YEngine.CATEGORIES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# STANDARDS §19f: the 13 score rows are lines on a card, not 13 boxes (a hairline under each).
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			var line := StyleBoxFlat.new()
			line.bg_color = Color(1, 1, 1, 0.07 if st == "pressed" else 0.0)
			line.border_color = Color(1, 1, 1, 0.3 if st == "hover" else 0.16)
			line.border_width_bottom = 2
			line.content_margin_left = 10
			line.content_margin_right = 6
			b.add_theme_stylebox_override(st, line)
		b.pressed.connect(_on_category.bind(cat))
		grid.add_child(b)
		cat_buttons[cat] = b

	end_dialog = UI.build_dialog(tr("Game Over"), [
		{"text": tr("Play Again"), "action": _start},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	DiceKit.plain_dialog(end_dialog, HomeKit, [hint_label, roll_btn])
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/yacht/yacht_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best > 0:
			info.high("Best score", best)
	add_child(SettingsDrawer.new())

## Phone: dice above the score card. Wide window (PC): dice left, score card right.
func _fit_window() -> void:
	if body_box == null:
		return
	var wide: bool = size.x > size.y * 1.15
	body_box.vertical = not wide
	dice_side.size_flags_vertical = Control.SIZE_SHRINK_CENTER if wide else Control.SIZE_FILL
	dice_side.size_flags_stretch_ratio = 0.8 if wide else 1.0

## A short word over the dice that grows and fades.
func _pop(text: String, color: Color = DiceKit.GOLD, big: bool = false) -> void:
	if flash == null:
		return
	flash.text = text
	flash.add_theme_color_override("font_color", color)
	flash.add_theme_font_size_override("font_size", 76 if big else 56)
	flash.pivot_offset = flash.size / 2.0
	flash.scale = Vector2(0.6, 0.6)
	flash.modulate.a = 1.0
	if flash_tween:
		flash_tween.kill()
	flash_tween = create_tween()
	flash_tween.tween_property(flash, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	flash_tween.tween_interval(0.9 if big else 0.45)
	flash_tween.tween_property(flash, "modulate:a", 0.0, 0.3)

func _start() -> void:
	started = true
	helped = false
	DiceKit.show_helps(home, players == 1)
	engine.reset()
	turn = 0
	cards = []
	for i in players:
		cards.append({"scores": {}, "bonus": 0})
	end_dialog.visible = false
	_refresh()

## Stores the current scorecard and hands the dice to the next player.
func _next_player() -> void:
	cards[turn] = {"scores": engine.scores.duplicate(), "bonus": engine.yacht_bonus}
	turn = (turn + 1) % players
	engine.scores = cards[turn].scores.duplicate()
	engine.yacht_bonus = int(cards[turn].bonus)

func _card_total(i: int) -> int:
	var e := YEngine.new()
	e.scores = cards[i].scores
	e.yacht_bonus = int(cards[i].bonus)
	return e.total()

func _multi_over() -> void:
	SaveUtil.delete(SAVE_PATH)
	var order: Array = range(players)
	order.sort_custom(func(a, b): return _card_total(a) > _card_total(b))
	var lines: Array = []
	for i in order:
		lines.append(tr("Player %d") % (i + 1) + ": %d" % _card_total(i))
	var top: int = _card_total(order[0])
	var tied: bool = players > 1 and _card_total(order[1]) == top
	var head := tr("It's a tie!") if tied else tr("Player %d wins!") % (order[0] + 1)
	if info:
		info.add("Multiplayer games")
		info.celebrate(head)
	end_dialog.get_meta("message_label").text = head + "\n" + "\n".join(lines)
	end_dialog.visible = true

func _process(delta: float) -> void:
	if shake > 0.0:
		shake -= delta
		dice_row.queue_redraw()
		if shake <= 0.0 and engine.has_rolled() and engine.is_yacht(engine.dice):
			_pop(tr("Yacht").to_upper() + "!", DiceKit.GOLD, true)
			SoundLib.play(self, "jingles/win_succeeded", -6.0)

func _on_roll() -> void:
	if engine.roll():
		#shake = 0.25
		shake = ROLL_TIME
		_sfx("dice_roll")
		_refresh()

func _on_category(cat: String) -> void:
	var bonus_before := engine.yacht_bonus
	var upper_before := engine.upper_total()
	if engine.use(cat):
		_sfx("merge")
		var got: int = int(engine.scores[cat]) + engine.yacht_bonus - bonus_before
		if upper_before < YEngine.UPPER_BONUS_AT and engine.upper_total() >= YEngine.UPPER_BONUS_AT:
			_pop("+%d  ·  +%d" % [got, YEngine.UPPER_BONUS], DiceKit.GOLD, true)
			SoundLib.play(self, "jingles/win_succeeded", -6.0)
		else:
			_pop("+%d" % got, DiceKit.GOLD if got > 0 else Color(0.8, 0.85, 0.9))
		if players > 1:
			var last_turn: bool = turn == players - 1 and engine.is_over()
			if last_turn:
				cards[turn] = {"scores": engine.scores.duplicate(), "bonus": engine.yacht_bonus}
				_refresh()
				_multi_over()
				return
			_next_player()
			_refresh()
			return
		_refresh()
		if engine.is_over():
			SaveUtil.delete(SAVE_PATH)
			var t := engine.total()
			if t > best and not helped:
				best = t
				SaveUtil.write(BEST_PATH, {"best": best})
			if info:
				info.add("Games played")
				info.best("Best score", best)
			end_dialog.get_meta("message_label").text = tr("Final score: %d") % t + "\n" + tr("Best: %d") % best
			if helped:
				end_dialog.get_meta("message_label").text += "\n" + tr("You used a help: this game sets no record.")
			end_dialog.visible = true

func _refresh() -> void:
	var names := _names()
	var up := engine.upper_total()
	total_label.text = tr("Total: %d   Upper: %d/63   Best: %d") % [engine.total(), up, best]
	total_label.remove_theme_color_override("font_color")
	if players > 1:
		var others: Array = []
		for i in players:
			if i != turn:
				others.append("P%d %d" % [i + 1, _card_total(i)])
		total_label.text = tr("Player %d: %d") % [turn + 1, engine.total()] + "   ·   " + "  ".join(others)
		total_label.add_theme_color_override("font_color", P_COLORS[turn])
	if bonus_bar:
		bonus_bar.value = minf(up, YEngine.UPPER_BONUS_AT)
		bonus_bar.tooltip_text = "%d / %d" % [up, YEngine.UPPER_BONUS_AT]
	roll_btn.disabled = not engine.can_roll()
	roll_btn.text = tr("🎲 Roll (%d left)") % engine.rolls_left
	if not engine.has_rolled() and players > 1:
		hint_label.text = tr("Player %d, roll the dice!") % (turn + 1)
	elif not engine.has_rolled():
		hint_label.text = tr("Roll the dice to start your turn.")
	elif engine.rolls_left > 0:
		hint_label.text = tr("Tap dice to hold them, roll again, or pick a box.")
	else:
		hint_label.text = tr("Pick a box to score.")
	for cat in YEngine.CATEGORIES:
		var b: Button = cat_buttons[cat]
		if engine.scores.has(cat):
			b.text = "✓ %s: %d" % [names[cat], engine.scores[cat]]
			b.disabled = true
			b.add_theme_color_override("font_disabled_color", Color(1, 0.86, 0.45, 0.9))
		else:
			var preview := YEngine.score_for(cat, engine.dice) if engine.has_rolled() else 0
			b.text = "%s: %s" % [names[cat], str(preview) if engine.has_rolled() else "–"]
			b.disabled = not engine.has_rolled()
			# What the dice are worth here now: bright when it scores, quiet when it would be a 0.
			b.add_theme_color_override("font_color", Color.WHITE if preview > 0 else Color(1, 1, 1, 0.55))
			b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	dice_row.queue_redraw()

func _die_rect(i: int) -> Rect2:
	var s: float = min(120.0, (dice_row.size.x - 60.0) / 5.0 - 12.0)
	var total := 5 * s + 4 * 16.0
	var x := (dice_row.size.x - total) / 2.0 + i * (s + 16.0)
	#return Rect2(Vector2(x, (dice_row.size.y - s) / 2.0), Vector2(s, s))
	return Rect2(Vector2(x, (dice_row.size.y - s) / 2.0 - 8.0), Vector2(s, s))

## Look (STANDARDS §9): "classic" = ivory dice on green felt (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
var skin: String = "classic"
var bg: ColorRect

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = HomeKit.CLASSIC.felt_dark if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if dice_row:
		dice_row.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

## Dec-2026 audit: the dice are drawn by the dice kit (shadow, thick edge, tumble, held ring).
## The flat white squares they replace are kept below.
func _draw_dice() -> void:
	var wear := DiceKit.wear(HomeKit, DIE_BODY, DIE_PIP)  # a subscriber's dice colour
	for i in 5:
		var r := _die_rect(i)
		var rolling: bool = shake > 0.0 and not engine.held[i]
		DiceKit.draw(dice_row, r, engine.dice[i], {"classic": _is_classic(), "body": wear[0], "pip": wear[1],
			"neon": HomeKit.CYAN, "mark": engine.held[i], "blank": not engine.has_rolled(), "dim": not engine.has_rolled(),
			"t": DiceKit.left(shake, ROLL_TIME) if rolling else 0.0, "seed": i})
		if engine.held[i]:
			dice_row.draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.end.y + 26), tr("Held").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, DiceKit.fit_size(ThemeDB.fallback_font, tr("Held").to_upper(), r.size.x, 18), Color(1, 0.8, 0.2))

#func _draw_dice() -> void:
#	for i in 5:
#		var r := _die_rect(i)
#		if shake > 0.0 and not engine.held[i]:
#			r.position += Vector2(randf_range(-4, 4), randf_range(-4, 4))
#		var sb := StyleBoxFlat.new()
#		sb.bg_color = Color(0.97, 0.97, 0.95) if engine.has_rolled() else Color(0.6, 0.65, 0.63)
#		sb.set_corner_radius_all(int(r.size.x * 0.16))
#		if engine.held[i]:
#			sb.set_border_width_all(6)
#			sb.border_color = Color(1, 0.8, 0.2)
#		dice_row.draw_style_box(sb, r)
#		if engine.has_rolled():
#			for sp in PIPS[engine.dice[i]]:
#				var p := r.position + Vector2(0.22 + sp[0] * 0.28, 0.22 + sp[1] * 0.28) * r.size.x
#				dice_row.draw_circle(p, r.size.x * 0.085, Color(0.12, 0.12, 0.14))
#		if engine.held[i]:
#			dice_row.draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.end.y + 22), tr("Held").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(1, 0.8, 0.2))


func _on_dice_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in 5:
			if _die_rect(i).has_point(event.position):
				var was: bool = engine.held[i]
				engine.toggle_hold(i)
				if engine.held[i] != was:
					_sfx("toggle" if engine.held[i] else "back")
				dice_row.queue_redraw()
				return

## Plays a sound from the app's library (silent on apps from before v0.23).
func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/yacht/yacht_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		# Menu style (docs/MENU_STYLES.md): S9 Arcade Marquee, own title font + colours.
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_font": "res://games/yacht/title.ttf",
		"title_colors": [Color("ff4fd8"), Color("4fe9ff"), Color("ffe34f")],
		"landing_colors": [Color("07021a"), Color("200a44")],
		"help": preload("res://scripts/games/yacht/yacht_help.gd"),
		"info": info,
		"play_look": "die", "play_color": Color("e0594a"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Five dice, three rolls, thirteen boxes to fill.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🎲  New game", "sub": "Solo, beat your best", "action": _fresh_game.bind(1)},
			{"text": "👥 2", "row": "players", "multi": true, "color": P_COLORS[0], "action": _fresh_game.bind(2)},
			{"text": "👥 3", "row": "players", "multi": true, "color": P_COLORS[1], "action": _fresh_game.bind(3)},
			{"text": "👥 4", "row": "players", "multi": true, "color": P_COLORS[2], "action": _fresh_game.bind(4)},
		],
		"multi_heading": "Players on one phone",
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _start,
		"daily_helps": true,  # money model (tier perks 2026-12-24): 1 help / 12 h, subscriber 5 a day
		"options": _add_dice_options,
		"helps": [{"text": "🎲 Extra roll", "how": "Gives you one more roll this turn. A game with a help sets no record.", "action": _help_roll}],
		"board_note": "Your best total.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var s := minf(c.size.y * 0.4, 62.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	for i in 5:
		var r := Rect2(ctr + Vector2((i - 2.5) * s * 1.15, -s / 2.0 + (i % 2) * s * 0.2), Vector2(s, s))
		HomeKit.glow_rect(c, r, HomeKit.GOLD if i != 2 else HomeKit.CYAN, 2.0, 0.12)
		for sp in [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]]:
			c.draw_circle(r.position + Vector2(0.22 + sp[0] * 0.28, 0.22 + sp[1] * 0.28) * s, s * 0.08, Color.WHITE)

func _fresh_game(n: int = 1) -> void:
	players = n
	SaveUtil.delete(SAVE_PATH)
	_start()

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var n := int(d.get("players", 1))
	var left := tr("%d boxes left") % (13 - d.scores.size())
	return left if n <= 1 else tr("%d players") % n + "   ·   " + left

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or engine.is_over():
		return
	SaveUtil.write(SAVE_PATH, {"dice": engine.dice, "held": engine.held, "rolls": engine.rolls_left, "rolled": engine.rolled, "scores": engine.scores, "bonus": engine.yacht_bonus,
		"players": players, "turn": turn, "cards": cards, "helped": helped})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_start()
		return
	players = clampi(int(d.get("players", 1)), 1, 4)
	_start()
	if players > 1:
		var saved: Array = d.get("cards", [])
		for i in mini(saved.size(), players):
			var sc := {}
			for k in saved[i].get("scores", {}):
				sc[str(k)] = int(saved[i].scores[k])
			cards[i] = {"scores": sc, "bonus": int(saved[i].get("bonus", 0))}
		turn = clampi(int(d.get("turn", 0)), 0, players - 1)
	engine.dice = []
	for v in d.dice:
		engine.dice.append(int(v))
	engine.held = []
	for v in d.held:
		engine.held.append(bool(v))
	engine.rolls_left = int(d.rolls)
	engine.rolled = bool(d.get("rolled", engine.rolls_left < 3))
	engine.scores = {}
	for k in d.scores:
		engine.scores[str(k)] = int(d.scores[k])
	engine.yacht_bonus = int(d.get("bonus", 0))
	helped = bool(d.get("helped", false))
	_refresh()

# ---------- helps (STANDARDS §17) ----------

## 🎲 help: one more roll this turn (once you have rolled).
func _help_roll() -> bool:
	if not started or players > 1 or engine.is_over() or not engine.has_rolled():
		return false
	engine.rolls_left += 1
	helped = true
	_sfx("powerup")
	_refresh()
	return true

## ⚙ Options: the dice colours for subscribers (dice kit).
func _add_dice_options(box: VBoxContainer) -> void:
	DiceKit.add_options(home, HomeKit, box, DIE_BODY, DIE_PIP)

# ---------- review steps (tools/box_steps.json; never called by the game) ----------

func review_play() -> void:
	home.hide_home()
	_fresh_game(1)
	engine.roll()
	engine.dice = [3, 3, 5, 3, 6]
	engine.held = [true, true, false, true, false]
	engine.scores = {"ones": 3, "full_house": 25, "sixes": 18}
	_refresh()

func review_multi() -> void:
	home.hide_home()
	_fresh_game(4)
	engine.roll()
	_refresh()

func review_over() -> void:
	home.hide_home()
	_fresh_game(1)
	engine.scores = {}
	for cat in YEngine.CATEGORIES:
		engine.scores[cat] = 15
	engine.scores.erase("chance")
	engine.roll()
	helped = true
	_on_category("chance")

func review_options() -> void:
	if OS.get_environment("HUB_SUB") == "":
		HomeKit.access_test = 1  # as a subscriber: the dice colours show
	home._show_options()

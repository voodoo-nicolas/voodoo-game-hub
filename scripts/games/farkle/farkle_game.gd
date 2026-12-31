extends Control

## Farkle vs the computer -- tap scoring dice to set them aside, then roll the
## rest or bank your points.

const FEngine = preload("res://scripts/games/farkle/farkle_engine.gd")
## Landing menu style: S10 Bento Grid (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/farkle/menu_styles.gd")
const HomeKit = preload("res://scripts/games/farkle/home_kit.gd")
## Dec-2026 audit: shaded, tumbling dice (dice kit) and recorded sounds (shared library).
const DiceKit = preload("res://scripts/games/farkle/dice_kit.gd")
const SoundLib = preload("res://scripts/games/farkle/sound_lib.gd")
## Farkle's own dice: casino red with cream pips (Classic); cyan outline (Skull look).
const DIE_BODY := Color("c4252c")
const DIE_PIP := Color("fff3d6")
const ROLL_TIME := 0.4  # how long the dice tumble on screen (look only)
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://farkle_save.json"

const PIPS := {1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]]}

var result_recorded := false  # this game's result is already in the stats
var helped := false   # a help was used in this game: a win does not count (STANDARDS §17.2c)
var started := false  # a game is on (not just the one behind Home)
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: FEngine
var table: Control
var score_label: Label
var status_label: Label
var roll_btn: Button
var bank_btn: Button
var cpu_timer: Timer
var end_dialog: ColorRect
var selected: Array = []
## Two players on one phone: the second player is a person, not the computer.
var two_player := false
var rolled := false      # the human has rolled at least once this turn
var farkled := false
var cpu_phase := ""
var shake: float = 0.0
var race_bars: Array = []
var flash: Label
var flash_tween: Tween

func _ready() -> void:
	preload("res://scripts/games/farkle/farkle_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = FEngine.new()
	_build_ui()
	_start()
	started = false  # the game behind Home isn't worth saving

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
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
	HomeKit.bare_button(hub_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		hub_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🎯 Farkle")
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

	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 28)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # Spanish at text size 1.4 pushed the page off the phone
	root.add_child(score_label)
	# The race to 10,000: one thin bar per player.
	var race := VBoxContainer.new()
	race.add_theme_constant_override("separation", 4)
	var race_m := MarginContainer.new()
	race_m.add_theme_constant_override("margin_left", 40)
	race_m.add_theme_constant_override("margin_right", 40)
	race_m.add_child(race)
	root.add_child(race_m)
	for col in [HomeKit.CYAN, HomeKit.PINK]:
		var pb := ProgressBar.new()
		pb.max_value = FEngine.TARGET
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 10)
		var pb_bg := StyleBoxFlat.new()
		pb_bg.bg_color = Color(1, 1, 1, 0.14)
		pb_bg.set_corner_radius_all(5)
		var pb_fill := StyleBoxFlat.new()
		pb_fill.bg_color = col
		pb_fill.set_corner_radius_all(5)
		pb.add_theme_stylebox_override("background", pb_bg)
		pb.add_theme_stylebox_override("fill", pb_fill)
		race.add_child(pb)
		race_bars.append(pb)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 26)
	status_label.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_label.custom_minimum_size = Vector2(0, 76)
	root.add_child(status_label)

	table = Control.new()
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.mouse_filter = Control.MOUSE_FILTER_STOP
	table.draw.connect(_draw_table)
	table.gui_input.connect(_on_table_input)
	table.resized.connect(table.queue_redraw)
	root.add_child(table)
	# "FARKLE!" and "+350" pop over the dice (never takes a tap).
	flash = Label.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	flash.add_theme_constant_override("outline_size", 10)
	flash.modulate.a = 0.0
	table.add_child(flash)

	var rules := Label.new()
	rules.text = tr("1 = 100 · 5 = 50 · three of a kind = face × 100 (1s = 1000), each extra doubles · straight or three pairs = 1500")
	rules.add_theme_font_size_override("font_size", 24)
	rules.add_theme_color_override("font_color", Color(0.75, 0.85, 0.8))
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD
	var rules_pad := StyleBoxEmpty.new()  # Dec-2026 audit: the text ran edge to edge on a phone
	rules_pad.content_margin_left = 24
	rules_pad.content_margin_right = 24
	rules.add_theme_stylebox_override("normal", rules_pad)
	root.add_child(rules)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_bottom", 30)
	rm.add_theme_constant_override("margin_left", 14)
	rm.add_theme_constant_override("margin_right", 14)
	rm.add_child(row)
	root.add_child(rm)
	roll_btn = Button.new()
	roll_btn.custom_minimum_size = Vector2(200, 76)
	roll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll_btn.add_theme_font_size_override("font_size", 26)
	roll_btn.pressed.connect(_on_roll)
	row.add_child(roll_btn)
	bank_btn = Button.new()
	bank_btn.custom_minimum_size = Vector2(200, 76)
	bank_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bank_btn.add_theme_font_size_override("font_size", 26)
	bank_btn.pressed.connect(_on_bank)
	row.add_child(bank_btn)
	# Dec-2026 audit (§8.6): on a wide (PC) window the stack left the dice set aside no room.
	DiceKit.side_by_side(self, root, table, [status_label, rules, rm])  # wide window

	cpu_timer = Timer.new()
	cpu_timer.one_shot = true
	cpu_timer.wait_time = 1.0
	cpu_timer.timeout.connect(_cpu_step)
	add_child(cpu_timer)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _start},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	DiceKit.plain_dialog(end_dialog, HomeKit, [status_label, roll_btn, bank_btn])
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/farkle/farkle_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _process(delta: float) -> void:
	if shake > 0.0:
		shake -= delta
		table.queue_redraw()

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
	flash_tween.tween_interval(0.9 if big else 0.5)
	flash_tween.tween_property(flash, "modulate:a", 0.0, 0.3)

## Dice hit the table: tumble + the recorded throw.
func _throw_fx() -> void:
	shake = ROLL_TIME
	SoundLib.play(self, "casino/dice_throw", -4.0)

func _sfx(sound: String) -> void:
	var sx = get_node_or_null("/root/Sfx")
	if sx:
		sx.play(sound)

func _start() -> void:
	started = true
	helped = false
	DiceKit.show_helps(home, not two_player)
	result_recorded = false
	cpu_timer.stop()
	engine.reset()
	end_dialog.visible = false
	_begin_human()

func _begin_human() -> void:
	selected = []
	rolled = false
	farkled = false
	status_label.text = (tr("%s: roll the dice!") % _who()) if two_player else tr("Your turn — roll the dice!")
	_refresh()

func _selection_values() -> Array:
	var out: Array = []
	for i in selected:
		out.append(engine.dice[i])
	return out

func _refresh() -> void:
	if two_player:
		score_label.text = tr("Player 1: %d   ·   Player 2: %d   (to %d)") % [engine.scores[0], engine.scores[1], FEngine.TARGET]
	else:
		score_label.text = tr("You: %d   ·   Computer: %d   (to %d)") % [engine.scores[0], engine.scores[1], FEngine.TARGET]
	for i in race_bars.size():
		race_bars[i].value = mini(int(engine.scores[i]), FEngine.TARGET)
	var mine: bool = _person() and engine.winner == -1 and not farkled
	var sel_score := FEngine.score_of(_selection_values())
	if not rolled:
		roll_btn.text = tr("🎲 Roll")
		roll_btn.disabled = not mine
		bank_btn.text = tr("Bank")
		bank_btn.disabled = true
	else:
		var left: int = engine.dice.size() - selected.size()
		roll_btn.text = tr("Keep & roll %d") % (left if left > 0 else 6)
		roll_btn.disabled = not mine or sel_score <= 0
		bank_btn.text = tr("Bank %d") % (engine.turn_points + max(0, sel_score))
		bank_btn.disabled = not mine or sel_score <= 0
	if mine and rolled:
		if selected.is_empty():
			status_label.text = tr("Turn: %d — tap scoring dice to set them aside.") % engine.turn_points
		elif sel_score <= 0:
			status_label.text = tr("Those dice don't all score.")
		else:
			status_label.text = tr("Selected: %d  (turn total %d)") % [sel_score, engine.turn_points + sel_score]
	table.queue_redraw()

func _on_roll() -> void:
	if not _person() or farkled:
		return
	if rolled:
		if not engine.keep(selected):
			return
	selected = []
	rolled = true
	var bust: bool = engine.roll()
	_throw_fx()
	if bust:
		farkled = true
		_pop(tr("Farkle").to_upper() + "!", Color("ff5a5a"), true)
		_sfx("lose")
		status_label.text = tr("Farkle! No scoring dice — you lose this turn's points.")
		_refresh()
		cpu_phase = "handover"
		cpu_timer.wait_time = 1.8
		cpu_timer.start()
		return
	_refresh()

func _on_bank() -> void:
	if not _person() or not engine.keep(selected):
		return
	selected = []
	var banked: int = engine.turn_points
	engine.bank()
	_pop("+%d" % banked)
	SoundLib.play(self, "casino/chips_stack", -4.0)
	if _check_winner():
		return
	if two_player:
		_begin_human()
	else:
		_start_cpu()

func _start_cpu() -> void:
	rolled = false
	farkled = false
	cpu_phase = "roll"
	status_label.text = tr("Computer's turn...")
	_refresh()
	cpu_timer.wait_time = 1.0
	cpu_timer.start()

func _cpu_step() -> void:
	match cpu_phase:
		"handover":
			engine.end_turn()
			if two_player:
				_begin_human()
			else:
				_start_cpu()
			return
		"roll":
			var cpu_bust: bool = engine.roll()
			_throw_fx()
			if cpu_bust:
				_pop(tr("Farkle").to_upper() + "!", Color("ff5a5a"), true)
				status_label.text = tr("Computer farkled!")
				cpu_phase = "done"
			else:
				selected = engine.cpu_keep_indices()
				status_label.text = tr("Computer keeps %d points.") % FEngine.score_of(_selection_values())
				cpu_phase = "keep"
		"keep":
			engine.keep(selected)
			selected = []
			if engine.cpu_should_bank():
				status_label.text = tr("Computer banks %d.") % engine.turn_points
				_pop("+%d" % engine.turn_points, HomeKit.PINK)
				SoundLib.play(self, "casino/chips_stack", -4.0)
				engine.scores[1] += engine.turn_points
				if engine.scores[1] >= FEngine.TARGET:
					engine.winner = 1
				cpu_phase = "done"
			else:
				status_label.text = tr("Computer rolls again (turn: %d).") % engine.turn_points
				cpu_phase = "roll"
		"done":
			if _check_winner():
				return
			engine.end_turn()
			_begin_human()
			return
	_refresh()
	cpu_timer.wait_time = 1.1
	cpu_timer.start()

func _check_winner() -> bool:
	if engine.winner == -1:
		return false
	SaveUtil.delete(SAVE_PATH)
	_refresh()
	if two_player:
		var msg := tr("Player %d wins!") % (engine.winner + 1)
		if info and not result_recorded:
			result_recorded = true
			info.add("Player 1 wins" if engine.winner == 0 else "Player 2 wins")
			info.celebrate(msg)
		end_dialog.get_meta("message_label").text = msg
		end_dialog.visible = true
		return true
	end_dialog.get_meta("message_label").text = (tr("You win!") if engine.winner == 0 else tr("You lose!")) + _record_result("win" if engine.winner == 0 else "loss")
	end_dialog.visible = true
	return true

# ---------- drawing ----------

func _die_size() -> float:
	return min(110.0, (table.size.x - 80.0) / 6.0 - 10.0)

## Dec-2026 audit: where the dice in hand sit. A phone gets two rows of big dice,
## a wide window one row; drawing and taps both read this.
func _tall() -> bool:
	return table.size.x < table.size.y * 1.3

func _hand_size() -> float:
	if _tall():
		return minf(170.0, minf((table.size.x - 170.0) / 3.0 - 26.0, table.size.y * 0.21))
	return minf(120.0, minf((table.size.x - 80.0) / 6.0 - 10.0, table.size.y * 0.36))

func _hand_rect(i: int, n: int) -> Rect2:
	var s := _hand_size()
	if not _tall():
		return _die_rect(i, n, table.size.y * 0.2, s)
	var per: int = 3 if n > 3 else n
	var row: int = i / per
	var in_row: int = mini(per, n - row * per)
	var gap := 26.0
	var total := in_row * s + (in_row - 1) * gap
	return Rect2(Vector2((table.size.x - total) / 2.0 + (i % per) * (s + gap), table.size.y * 0.09 + row * (s + gap)), Vector2(s, s))

## The tray around the dice in hand.
func _tray_rect() -> Rect2:
	var s := _hand_size()
	if _tall():
		var w := 3.0 * s + 2.0 * 26.0
		return Rect2((table.size.x - w) / 2.0, table.size.y * 0.09, w, 2.0 * s + 26.0).grow(s * 0.24)
	var w2 := 6.0 * s + 5.0 * 14.0
	return Rect2((table.size.x - w2) / 2.0, table.size.y * 0.2, w2, s).grow(s * 0.24)

func _die_rect(i: int, n: int, y: float, s: float) -> Rect2:
	var total := n * s + (n - 1) * 14.0
	return Rect2(Vector2((table.size.x - total) / 2.0 + i * (s + 14.0), y), Vector2(s, s))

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
	if table:
		table.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

## Dec-2026 audit: dice drawn by the dice kit (shadow, thick edge, tumble, ring on picked dice).
## The flat dice they replace are kept below.
func _draw_die(r: Rect2, v: int, hilite: bool, dim: bool, seed_i: int = -1) -> void:
	var wear := DiceKit.wear(HomeKit, DIE_BODY, DIE_PIP)  # a subscriber's dice colour
	DiceKit.draw(table, r, v, {"classic": _is_classic(), "body": wear[0], "pip": wear[1], "neon": HomeKit.CYAN,
		"mark": hilite, "dim": dim, "t": DiceKit.left(shake, ROLL_TIME) if seed_i >= 0 else 0.0, "seed": maxi(seed_i, 0)})

#func _draw_die(r: Rect2, v: int, hilite: bool, dim: bool) -> void:
#	var col: Color = HomeKit.GOLD if hilite else HomeKit.CYAN
#	var sb := HomeKit.neon_box(col, "pressed" if hilite else "normal")
#	sb.bg_color = Color(col, 0.28 if hilite else 0.08)
#	sb.set_border_width_all(4 if hilite else 2)
#	sb.set_corner_radius_all(int(r.size.x * 0.16))
#	if dim:
#		sb.border_color = Color(col, 0.4)
#		sb.shadow_size = 0
#	var pip := Color(1, 1, 1, 0.45 if dim else 1.0)
#	if _is_classic():
#		sb = StyleBoxFlat.new()
#		sb.bg_color = Color("b9b3a3") if dim else Color("f4efe4")
#		sb.set_corner_radius_all(int(r.size.x * 0.16))
#		sb.border_color = HomeKit.CLASSIC.yellow if hilite else Color("b9b3a3")
#		sb.set_border_width_all(5 if hilite else 2)
#		sb.shadow_color = Color(0, 0, 0, 0.3)
#		sb.shadow_size = 3
#		sb.shadow_offset = Vector2(1, 2)
#		pip = HomeKit.CLASSIC.ink
#	table.draw_style_box(sb, r)
#	for sp in PIPS[v]:
#		table.draw_circle(r.position + Vector2(0.22 + sp[0] * 0.28, 0.22 + sp[1] * 0.28) * r.size.x, r.size.x * 0.085, pip)


func _draw_table() -> void:
	var font: Font = ThemeDB.fallback_font
	#var s := _die_size()
	#var y := table.size.y * 0.3
	var s := _hand_size()
	DiceKit.tray(table, _tray_rect(), {"classic": _is_classic(), "felt": Color("1c4f38"), "rim": Color("6a2f1c"), "neon": HomeKit.CYAN})
	for i in engine.dice.size():
		#_draw_die(_die_rect(i, engine.dice.size(), y, s), engine.dice[i], selected.has(i), farkled)
		_draw_die(_hand_rect(i, engine.dice.size()), engine.dice[i], selected.has(i), farkled and shake <= 0.0, i if shake > 0.0 else -1)
	if not engine.kept.is_empty():
		var ky: float = _tray_rect().end.y + 44.0
		table.draw_string(font, Vector2(0, ky), tr("Set aside:"), HORIZONTAL_ALIGNMENT_CENTER, table.size.x, 26, Color(0.8, 0.9, 0.85))
		var ks := minf(s * 0.6, (table.size.y - ky - 20.0))
		for i in engine.kept.size():
			_draw_die(_die_rect(i, engine.kept.size(), ky + 14.0, ks), engine.kept[i], false, true)

func _on_table_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not _person() or not rolled or farkled:
		return
	#var s := _die_size()
	for i in engine.dice.size():
		#if _die_rect(i, engine.dice.size(), table.size.y * 0.3, s).has_point(event.position):
		if _hand_rect(i, engine.dice.size()).has_point(event.position):
			if selected.has(i):
				selected.erase(i)
			else:
				selected.append(i)
			SoundLib.play(self, "casino/chip_lay", -4.0)
			_refresh()
			return


## Records this game's result in the stats once (end checks can run again
## after a game is over) and returns the recap line for the end screen.
func _record_result(outcome: String) -> String:
	if not info:
		return ""
	if not result_recorded:
		result_recorded = true
		if helped and outcome == "win":
			info.celebrate(tr("You win!"))  # no Wins, no streak: the board only counts wins without a help
		else:
			info.result(outcome)
	if helped and outcome == "win":
		return "\n" + tr("You used a help: this win doesn't count on the board.")
	return "\n" + info.summary()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/farkle/farkle_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		# Menu style (docs/MENU_STYLES.md): S10 Bento Grid; colours complementary gold/indigo.
		"landing": "bento",
		"landing_style": MenuStyles,
		"title_font": "res://games/farkle/title.ttf",
		"title_colors": [Color("ffc83c"), Color("5a6bff")],
		"landing_colors": [Color("0e1030"), Color("1c2058")],
		"menu_color": Color("ffc83c"),
		"help": preload("res://scripts/games/farkle/farkle_help.gd"),
		"info": info,
		"play_look": "die", "play_color": Color("ffc83c"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Push your luck with six dice. First to 10,000 wins.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🤖 vs Computer", "sub": "First to 10,000", "action": _new_game.bind(false)},
			{"text": "👥 2 Players", "sub": "Take turns on one phone", "multi": true, "action": _new_game.bind(true)},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _start,
		"daily_helps": true,  # money model (tier perks 2026-12-24): 1 help / 12 h, subscriber 5 a day
		"options": _add_dice_options,
		"helps": [{"text": "💡 Hint", "how": "Picks the best scoring dice to keep from your roll. A win with a help doesn't count on the board.", "action": _help_keep}],
		"board": "Wins",
		"board_note": "Games won against the computer.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var s := minf(c.size.y * 0.42, 70.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0 - (s * 0.35 if size.x < size.y else 0.0))  # clear of the Skull Mode badge
	var faces := [5, 1, 3]
	for i in 3:
		var r := Rect2(ctr + Vector2((i - 1) * s * 1.25 - s / 2.0, -s / 2.0 + (i % 2) * s * 0.25 - s * 0.1), Vector2(s, s))
		c.draw_set_transform(r.get_center(), [-0.2, 0.1, 0.25][i], Vector2.ONE)
		var rr := Rect2(-r.size / 2.0, r.size)
		HomeKit.glow_rect(c, rr, [HomeKit.CYAN, HomeKit.GOLD, HomeKit.PINK][i], 2.5, 0.12)
		for sp in PIPS[faces[i]]:
			c.draw_circle(rr.position + Vector2(0.22 + sp[0] * 0.28, 0.22 + sp[1] * 0.28) * s, s * 0.08, Color.WHITE)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _new_game(two: bool) -> void:
	two_player = two
	SaveUtil.delete(SAVE_PATH)
	_start()

# ---------- save / resume ----------
# Saved between rolls: the scores, whose turn it is and, on a person's turn,
# the dice in front of them. The computer's turn starts over on Resume.

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or engine == null or engine.winner != -1:
		return
	var d := {"two": two_player, "scores": engine.scores, "turn": engine.turn, "helped": helped}
	if farkled:
		d.turn = 1 - engine.turn  # the turn was already lost
	elif not _person() and cpu_phase == "done":
		d.turn = 0  # the computer has banked or farkled: Resume gave it a second turn
	elif _person() and rolled:
		d["dice"] = engine.dice
		d["kept"] = engine.kept
		d["points"] = engine.turn_points
	SaveUtil.write(SAVE_PATH, d)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	two_player = d != null and bool(d.get("two", false))
	_start()
	if d == null:
		return
	for i in 2:
		engine.scores[i] = int(d.scores[i])
	engine.turn = clampi(int(d.get("turn", 0)), 0, 1)
	helped = bool(d.get("helped", false))
	if not _person():
		_start_cpu()
		return
	_begin_human()
	if d.has("dice"):
		engine.dice = []
		for v in d.dice:
			engine.dice.append(int(v))
		engine.kept = []
		for v in d.kept:
			engine.kept.append(int(v))
		engine.turn_points = int(d.points)
		rolled = true
		_refresh()

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	return "%d – %d" % [int(d.scores[0]), int(d.scores[1])]

## Is a person (not the computer) to move?
func _person() -> bool:
	return engine.turn == 0 or two_player

func _who() -> String:
	return tr("Player %d") % (engine.turn + 1)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: selects the scoring dice the computer would keep from your roll.
func _help_keep() -> bool:
	if not started or two_player or not _person() or not rolled or farkled or engine.dice.is_empty():
		return false
	var keep: Array = engine.cpu_keep_indices()
	if keep.is_empty():
		return false
	selected = keep
	helped = true
	_refresh()
	status_label.text = "💡 " + tr("Keep the marked dice: %d points.") % FEngine.score_of(_selection_values())
	return true

## ⚙ Options: the dice colours for subscribers (dice kit).
func _add_dice_options(box: VBoxContainer) -> void:
	DiceKit.add_options(home, HomeKit, box, DIE_BODY, DIE_PIP)

# ---------- review steps (tools/box_steps.json; never called by the game) ----------

func review_options() -> void:
	if OS.get_environment("HUB_SUB") == "":
		HomeKit.access_test = 1  # as a subscriber: the dice colours show
	home._show_options()

func review_play() -> void:
	home.hide_home()
	_new_game(false)
	engine.scores = [3450, 4100]
	engine.kept = [1, 5]
	engine.turn_points = 150
	engine.dice = [5, 2, 3, 1]
	selected = [3]
	rolled = true
	_refresh()

func review_multi() -> void:
	home.hide_home()
	_new_game(true)

func review_over() -> void:
	home.hide_home()
	_new_game(false)
	helped = true
	engine.scores = [10250, 8100]
	engine.winner = 0
	_check_winner()

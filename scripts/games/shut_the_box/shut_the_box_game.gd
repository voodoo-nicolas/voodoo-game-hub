extends Control

## Shut the Box -- roll, then tap tiles that add up to the roll; they flip
## down as soon as the sum is right. Solo (chase a low score) or vs Computer
## (you play your round, then it plays its own; lower score wins).

const STBEngine = preload("res://scripts/games/shut_the_box/shut_the_box_engine.gd")
## Landing menu style: S4 Monument (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/shut_the_box/menu_styles.gd")
const HomeKit = preload("res://scripts/games/shut_the_box/home_kit.gd")
## Dec-2026 audit: shaded, tumbling dice in a wooden box (dice kit) and recorded sounds (shared library).
const DiceKit = preload("res://scripts/games/shut_the_box/dice_kit.gd")
const SoundLib = preload("res://scripts/games/shut_the_box/sound_lib.gd")
const LIB_SOUNDS := {"dice_roll": "casino/dice_throw"}
## Shut the Box's own dice: cream with walnut pips (Classic); cyan outline (Skull look).
const DIE_BODY := Color("f2e2c0")
const DIE_PIP := Color("4a2a12")
const ROLL_TIME := 0.4  # how long the dice tumble on screen (look only)
var shake: float = 0.0

func _process(delta: float) -> void:
	if shake > 0.0:
		shake -= delta
		board.queue_redraw()
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://shut_the_box_save.json"
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const PIPS := {1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]]}
const COLOR_FELT := Color(0.03, 0.04, 0.1)
const COLOR_WOOD := Color("ffae2b")
const COLOR_WOOD_DOWN := Color(0.4, 0.28, 0.1)

var started := false  # a round is on (not just the one behind Home)
var helped := false   # a help was used in this game: the round does not count (STANDARDS §17.2c)
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: STBEngine
var vs_computer := true
var phase := "roll"       # roll | pick | cpu | over
var selected: Array = []
var player_score := -1    # your finished round, while the computer plays

var board: Control
var status_label: Label
var mode_btn: Button
var roll_btn: Button
var roll_one_btn: Button
var cpu_timer: Timer
var end_dialog: ColorRect
## Two players on one phone: Player 1 plays a full round, then Player 2.
var two_player := false
var p2_turn := false

func _ready() -> void:
	preload("res://scripts/games/shut_the_box/shut_the_box_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = STBEngine.new()
	_build_ui()
	_start_new_game()
	started = false

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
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
	title.text = tr("📦 Shut the Box")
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
	restart_btn.pressed.connect(_start_new_game)
	bar.add_child(restart_btn)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 27)
	status_label.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_label.custom_minimum_size = Vector2(0, 100)
	root.add_child(status_label)

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_bottom", 36)
	rm.add_theme_constant_override("margin_left", 24)
	rm.add_theme_constant_override("margin_right", 24)
	rm.add_child(rows)
	root.add_child(rm)
	var roll_row := HBoxContainer.new()
	roll_row.add_theme_constant_override("separation", 14)
	rows.add_child(roll_row)
	roll_btn = _button(tr("🎲🎲 Roll"), _on_roll.bind(false))
	roll_row.add_child(roll_btn)
	roll_one_btn = _button(tr("🎲 Roll one die"), _on_roll.bind(true))
	roll_row.add_child(roll_one_btn)
	mode_btn = _button("", _toggle_mode)
	HomeKit.bare_button(mode_btn, HomeKit.BUTTON)  # STANDARDS §19f: only the two Roll buttons keep a box
	rows.add_child(mode_btn)
	# Dec-2026 audit (§8.6): a wide (PC) window gets the board on the left and the rest on the right.
	DiceKit.side_by_side(self, root, board, [status_label, rm])  # wide window

	cpu_timer = Timer.new()
	cpu_timer.wait_time = 0.8
	cpu_timer.timeout.connect(_cpu_step)
	add_child(cpu_timer)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	DiceKit.plain_dialog(end_dialog, HomeKit, [roll_btn, roll_one_btn, mode_btn])
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/shut_the_box/shut_the_box_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 76)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(action)
	return b

# ---------- flow ----------

func _start_new_game() -> void:
	cpu_timer.stop()
	started = true
	helped = false
	DiceKit.show_helps(home, not two_player)
	engine.reset()
	phase = "roll"
	selected = []
	player_score = -1
	p2_turn = false
	end_dialog.visible = false
	_refresh(tr("Player 1: roll the dice!") if two_player else tr("Roll the dice to start."))

func _toggle_mode() -> void:
	vs_computer = not vs_computer
	_start_new_game()

func _on_roll(one_die: bool) -> void:
	if phase != "roll":
		return
	engine.roll(one_die)
	shake = ROLL_TIME
	_sfx("dice_roll")
	selected = []
	if engine.can_play():
		phase = "pick"
		_refresh(tr("You rolled %d — tap tiles that add up to %d.") % [engine.total, engine.total])
	else:
		_end_player_round()

func _on_board_input(event: InputEvent) -> void:
	if phase != "pick":
		return
	var pos := Vector2(-1, -1)
	# Mouse only: a phone sends each tap as a ScreenTouch AND an emulated
	# mouse click, and handling both selected then unselected the tile.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	else:
		return
	for n in range(1, STBEngine.TILES + 1):
		if _tile_rect(n).has_point(pos) and engine.up[n]:
			if selected.has(n):
				selected.erase(n)
			else:
				selected.append(n)
			SoundLib.play(self, "ui/click", -6.0)
			_after_pick()
			return

func _after_pick() -> void:
	var sum := 0
	for n in selected:
		sum += n
	if sum == engine.total and engine.flip(selected):
		selected = []
		SoundLib.play(self, "impact/wood_light", -2.0)
		if engine.is_shut():
			_end_player_round()
			return
		phase = "roll"
		_refresh(tr("Roll again!"))
	elif sum > engine.total:
		selected = []
		_refresh(tr("Too much — those add up to more than %d. Try again.") % engine.total)
	else:
		_refresh(tr("You rolled %d — tap tiles that add up to %d.") % [engine.total, engine.total] + "\n" + tr("Selected: %d") % sum)

func _end_player_round() -> void:
	if two_player:
		if not p2_turn:
			player_score = engine.score()
			if player_score == 0:
				_finish()
				return
			p2_turn = true
			engine.reset()
			phase = "roll"
			selected = []
			_refresh(tr("Player 1 scored %d. Player 2: roll the dice!") % player_score)
			return
		_finish()
		return
	player_score = engine.score()
	if not vs_computer or engine.is_shut():
		_finish()
		return
	phase = "cpu"
	_refresh(tr("No tiles add up to %d. Your score: %d.\nNow the computer plays…") % [engine.total, player_score])
	engine.reset()
	cpu_timer.start()

func _cpu_step() -> void:
	if phase != "cpu":
		cpu_timer.stop()
		return
	if engine.total == 0:
		engine.roll(engine.cpu_wants_one_die())
		shake = ROLL_TIME
		_sfx("dice_roll")
		if not engine.can_play():
			cpu_timer.stop()
			_finish()
			return
		_refresh(tr("Your score: %d · Computer rolled %d…") % [player_score, engine.total])
	else:
		var pick := engine.best_combo()
		engine.flip(pick)
		SoundLib.play(self, "impact/wood_light", -2.0)
		if engine.is_shut():
			cpu_timer.stop()
			_finish()
			return
		_refresh(tr("Your score: %d · Computer flips %s.") % [player_score, ", ".join(PackedStringArray(pick.map(func(n): return str(n))))])

func _finish() -> void:
	phase = "over"
	SaveUtil.delete(SAVE_PATH)
	var msg: String
	if two_player:
		var p2 := engine.score() if p2_turn else 99
		if player_score == 0:
			msg = tr("Player 1 shut the box!")
		elif p2 == 0:
			msg = tr("Player 2 shut the box!")
		elif player_score == p2:
			msg = tr("It's a draw!") + "  %d – %d" % [player_score, p2]
		else:
			msg = tr("Player %d wins!") % (1 if player_score < p2 else 2) + "  %d – %d" % [player_score, p2]
		if info:
			info.add("2-player games")
			if player_score == 0 or p2 == 0:
				info.add("Boxes shut")
			info.celebrate(msg)
		_refresh(msg)
		end_dialog.get_meta("message_label").text = msg
		end_dialog.visible = true
		return
	if not vs_computer:
		msg = tr("You shut the box!") if player_score == 0 else tr("Your score: %d") % player_score
		if info:
			info.add("Rounds played")
			if helped:  # no board, no record with a help
				if player_score == 0:
					info.celebrate("Solved!")
				msg += "\n" + tr("You used a help: this round doesn't count on the board.")
			elif player_score == 0:
				info.add("Boxes shut")
				info.celebrate("Solved!")
			elif info.low("Lowest score", player_score) and player_score > 0:
				msg += "\n" + tr("New best!")
	else:
		var cpu_score := engine.score() if player_score != 0 else 99
		var outcome := "draw"
		if player_score == 0:
			msg = tr("You shut the box!")
			outcome = "win"
		elif cpu_score == 0:
			msg = tr("The computer shut the box!")
			outcome = "loss"
		else:
			msg = tr("You %d · Computer %d") % [player_score, cpu_score] + "\n"
			outcome = "win" if player_score < cpu_score else ("loss" if player_score > cpu_score else "draw")
			msg += {"win": tr("You win!"), "loss": tr("You lose!"), "draw": tr("It's a draw!")}[outcome]
		if info:
			if player_score == 0 and not helped:
				info.add("Boxes shut")
			if helped and outcome == "win":  # the board and the wins only count rounds without a help
				info.celebrate(tr("You win!"))
				msg += "\n" + tr("You used a help: this round doesn't count on the board.")
			else:
				info.result(outcome)
				msg += "\n" + info.summary()
	_refresh(msg.split("\n")[0])
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

func _refresh(text: String) -> void:
	status_label.text = text
	roll_btn.disabled = phase != "roll"
	roll_one_btn.disabled = phase != "roll" or not engine.can_roll_one_die()
	mode_btn.text = tr("Mode: vs Computer") if vs_computer else tr("Mode: Solo")
	mode_btn.visible = not two_player
	board.queue_redraw()

# ---------- drawing ----------

func _tile_rect(n: int) -> Rect2:
	var w: float = (board.size.x - 40.0) / STBEngine.TILES
	var h: float = minf(w * 2.1, board.size.y * 0.42)
	#return Rect2(Vector2(20.0 + (n - 1) * w + 3.0, board.size.y * 0.08), Vector2(w - 6.0, h))
	# Dec-2026 audit: the row stays inside the box's rim and is never wider than 9 tiles of 150.
	w = minf((board.size.x - 76.0) / STBEngine.TILES, 150.0)
	h = minf(w * 2.1, board.size.y * 0.42)
	return Rect2(Vector2((board.size.x - w * STBEngine.TILES) / 2.0 + (n - 1) * w + 3.0, board.size.y * 0.1), Vector2(w - 6.0, h))

## Look (STANDARDS §9): "classic" = wooden tiles and ivory dice (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
var skin: String = "classic"
var bg: ColorRect

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = HomeKit.CLASSIC.felt_dark if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if board:
		board.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

func _draw_board() -> void:
	var font: Font = ThemeDB.fallback_font
	# Dec-2026 audit: the tiles and the dice sit in one wooden box with a felt floor.
	DiceKit.tray(board, Rect2(6.0, board.size.y * 0.02, board.size.x - 12.0, board.size.y * 0.96), {"classic": _is_classic(),
		"felt": Color("1d4a38"), "rim": Color("6b4423"), "neon": COLOR_WOOD})
	if _is_classic():
		# The rod the tiles hang on.
		var t1 := _tile_rect(1)
		var t9 := _tile_rect(STBEngine.TILES)
		board.draw_rect(Rect2(t1.position.x - 6.0, t1.position.y + t1.size.y * 0.52, t9.end.x - t1.position.x + 12.0, 6.0), Color("2e1c0e"))
	for n in range(1, STBEngine.TILES + 1):
		var r := _tile_rect(n)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		if _is_classic():
			if engine.up[n]:
				sb.bg_color = HomeKit.CLASSIC.wood_light
				sb.border_color = HomeKit.CLASSIC.yellow if selected.has(n) else HomeKit.CLASSIC.wood_frame
				sb.set_border_width_all(5 if selected.has(n) else 3)
				sb.shadow_color = Color(0, 0, 0, 0.3)
				sb.shadow_size = 3
				sb.shadow_offset = Vector2(1, 2)
			else:
				sb.bg_color = HomeKit.CLASSIC.wood_frame.darkened(0.3)
				sb.border_color = HomeKit.CLASSIC.wood_frame
				sb.set_border_width_all(2)
				r = Rect2(r.position + Vector2(0, r.size.y * 0.55), Vector2(r.size.x, r.size.y * 0.45))
		elif engine.up[n]:
			var rim: Color = HomeKit.CYAN if selected.has(n) else COLOR_WOOD
			sb.bg_color = Color(rim, 0.3 if selected.has(n) else 0.14)
			sb.border_color = rim
			sb.set_border_width_all(5 if selected.has(n) else 3)
			sb.shadow_color = Color(rim, 0.4)
			sb.shadow_size = 8
		else:
			sb.bg_color = Color(0.08, 0.06, 0.04)
			sb.border_color = COLOR_WOOD_DOWN
			sb.set_border_width_all(2)
			r = Rect2(r.position + Vector2(0, r.size.y * 0.55), Vector2(r.size.x, r.size.y * 0.45))
		board.draw_style_box(sb, r)
		var fs := int(r.size.x * 0.62)
		var col := Color(1, 0.95, 0.85) if engine.up[n] else COLOR_WOOD_DOWN
		if _is_classic():
			col = HomeKit.CLASSIC.ink if engine.up[n] else HomeKit.CLASSIC.wood_dark
		board.draw_string(font, Vector2(r.position.x, r.position.y + r.size.y / 2.0 + fs * 0.35), str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)
	# dice
	#var s: float = minf(120.0, board.size.x * 0.2)
	#var y: float = board.size.y * 0.68
	var s: float = minf(minf(150.0, board.size.x * 0.22), board.size.y * 0.26)
	var y: float = board.size.y * 0.62
	var n_dice: int = engine.dice.size()
	for i in n_dice:
		var total_w: float = n_dice * s + (n_dice - 1) * 30.0
		_draw_die(Rect2(Vector2((board.size.x - total_w) / 2.0 + i * (s + 30.0), y), Vector2(s, s)), engine.dice[i], i)
	# The number to make, big, once the dice have settled.
	if n_dice > 0 and engine.total > 0 and shake <= 0.0:
		var fs := int(s * 0.5)
		var total_w2: float = n_dice * s + (n_dice - 1) * 30.0
		board.draw_string(font, Vector2((board.size.x + total_w2) / 2.0 + 18.0, y + s * 0.5 + fs * 0.35), "= %d" % engine.total, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.9, 0.55))

## Dec-2026 audit: dice drawn by the dice kit. The flat dice they replace are kept below.
func _draw_die(r: Rect2, v: int, seed_i: int = 0) -> void:
	var wear := DiceKit.wear(HomeKit, DIE_BODY, DIE_PIP)  # a subscriber's dice colour
	DiceKit.draw(board, r, v, {"classic": _is_classic(), "body": wear[0], "pip": wear[1], "neon": HomeKit.CYAN,
		"t": DiceKit.left(shake, ROLL_TIME), "seed": seed_i})

#func _draw_die(r: Rect2, v: int) -> void:
#	var sb := HomeKit.neon_box(HomeKit.CYAN)
#	sb.bg_color = Color(HomeKit.CYAN, 0.1)
#	sb.set_corner_radius_all(int(r.size.x * 0.16))
#	var pip := Color.WHITE
#	var hilite := false
#	if _is_classic():
#		sb = StyleBoxFlat.new()
#		sb.bg_color = Color("f4efe4")
#		sb.set_corner_radius_all(int(r.size.x * 0.16))
#		sb.border_color = Color("b9b3a3")
#		sb.set_border_width_all(5 if hilite else 2)
#		sb.shadow_color = Color(0, 0, 0, 0.3)
#		sb.shadow_size = 3
#		sb.shadow_offset = Vector2(1, 2)
#		pip = HomeKit.CLASSIC.ink
#	board.draw_style_box(sb, r)
#	for sp in PIPS[v]:
#		board.draw_circle(r.position + Vector2(0.22 + sp[0] * 0.28, 0.22 + sp[1] * 0.28) * r.size.x, r.size.x * 0.085, pip)


# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/shut_the_box/shut_the_box_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		# Menu style (docs/MENU_STYLES.md): S4 Monument; colours analogous amber/orange/cream.
		"landing": "monument",
		"landing_style": MenuStyles,
		"title_font": "res://games/shut_the_box/title.ttf",
		"title_colors": [Color("ffb347"), Color("ff7f3a"), Color("f2dcae")],
		"landing_colors": [Color("1e1208"), Color("3a2412")],
		"menu_color": Color("ffb347"),
		"help": preload("res://scripts/games/shut_the_box/shut_the_box_help.gd"),
		"info": info,
		"play_look": "flaps", "play_color": Color("c98a4a"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Roll the dice and flip down tiles that add up. Shut them all!",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🎲 Solo", "sub": "Lowest score you can", "row": "solo", "action": _new_mode.bind("solo")},
			{"text": "🤖 vs Computer", "sub": "Lower score wins", "row": "solo", "action": _new_mode.bind("cpu")},
			{"text": "👥 2 Players", "sub": "Take turns on one phone", "multi": true, "action": _new_mode.bind("two")},
		],
		"restart": _start_new_game,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"daily_helps": true,  # money model (tier perks 2026-12-24): 1 help / 12 h, subscriber 5 a day
		"options": _add_dice_options,
		"helps": [{"text": "💡 Hint", "how": "Shuts the best tiles for this roll. A round with a help doesn't count on the board.", "action": _help_pick}],
		"board": "Boxes shut",
		"board_note": "Times you shut the box, all time.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var w := minf(c.size.x * 0.8, 360.0) / 9.0
	var o := Vector2(c.size.x / 2.0 - w * 4.5, c.size.y / 2.0 - w)
	o -= Vector2(w * 0.8, 0) if size.x > size.y else Vector2(0, w * 0.9)  # clear of the Skull Mode badge
	for n in 9:
		var up: bool = n in [0, 3, 4, 7]
		var r := Rect2(o + Vector2(n * w + 2, 0 if up else w * 1.1), Vector2(w - 4, w * 2.0 if up else w * 0.9))
		HomeKit.glow_rect(c, r, HomeKit.GOLD if up else Color(HomeKit.GOLD, 0.4), 2.0, 0.15)
		if up:
			HomeKit.glow_text(c, r.get_center(), str(n + 1), int(w * 0.6), Color.WHITE)

func _new_mode(m: String) -> void:
	vs_computer = m == "cpu"
	two_player = m == "two"
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: shuts the best tiles for this roll.
func _help_pick() -> bool:
	if phase != "pick" or two_player:
		return false
	var combo: Array = engine.best_combo()
	if combo.is_empty():
		return false
	selected = combo.duplicate()
	helped = true
	_after_pick()
	return true

# ---------- save / resume (N5; tier-perks pass 2026-12-24) ----------
# The round as it stands: the tiles, the roll to play, whose round it is. The computer's round goes on from there.

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or engine == null or phase == "over":
		return
	if phase == "roll" and engine.score() == 45 and not p2_turn:
		return  # nothing played yet
	SaveUtil.write(SAVE_PATH, {"cpu": vs_computer, "two": two_player, "phase": phase, "up": engine.up, "dice": engine.dice,
		"total": engine.total, "player_score": player_score, "p2": p2_turn, "helped": helped})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not d.get("up") is Array or d.up.size() != STBEngine.TILES + 1:
		_start_new_game()
		return
	vs_computer = bool(d.get("cpu", true))
	two_player = bool(d.get("two", false))
	_start_new_game()
	for n in range(1, STBEngine.TILES + 1):
		engine.up[n] = bool(d.up[n])
	engine.dice = []
	for v in d.get("dice", []):
		engine.dice.append(clampi(int(v), 1, 6))
	engine.total = int(d.get("total", 0))
	player_score = int(d.get("player_score", -1))
	p2_turn = bool(d.get("p2", false))
	helped = bool(d.get("helped", false))
	phase = str(d.get("phase", "roll"))
	match phase:
		"pick":
			_refresh(tr("You rolled %d — tap tiles that add up to %d.") % [engine.total, engine.total])
		"cpu":
			_refresh(tr("Your score: %d") % player_score)
			cpu_timer.start()
		_:
			phase = "roll"
			_refresh(tr("Roll again!"))

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not d.get("up") is Array:
		return ""
	return tr("Tiles still up: %d") % d.up.slice(1).count(true)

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
	_new_mode("cpu")
	engine.up = [false, true, true, true, false, true, true, true, false, false]
	engine.dice = [3, 5]
	engine.total = 8
	phase = "pick"
	selected = [3]
	_refresh(tr("You rolled %d — tap tiles that add up to %d.") % [8, 8] + "\n" + tr("Selected: %d") % 3)

func review_multi() -> void:
	home.hide_home()
	_new_mode("two")

func review_over() -> void:
	home.hide_home()
	_new_mode("solo")
	engine.up = [false, true, true, false, false, false, false, false, false, false]
	helped = true
	player_score = 3
	_finish()

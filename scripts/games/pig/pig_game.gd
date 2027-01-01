extends Control

## Pig -- roll the die and keep adding up, or hold to bank your turn total.
## Roll a 1 and you lose the lot. First to the goal wins. Big Pig uses two
## dice (a single 1 ends the turn, snake eyes wipes your score). Against the
## computer at three levels, or 2-4 players passing the phone.

const PigEngine = preload("res://scripts/games/pig/pig_engine.gd")
const HELP = preload("res://scripts/games/pig/pig_help.gd")
## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/pig/menu_styles.gd")
const HomeKit = preload("res://scripts/games/pig/home_kit.gd")
## Dec-2026 audit: shaded, tumbling dice in a tray (dice kit) and recorded sounds (shared library).
const DiceKit = preload("res://scripts/games/pig/dice_kit.gd")
const SoundLib = preload("res://scripts/games/pig/sound_lib.gd")
const LIB_SOUNDS := {"dice_roll": "casino/dice_grab", "dice_land": "casino/die_throw", "chip": "casino/chips_stack"}
## Pig's own dice: piglet pink with plum pips (Classic); cyan / pink outline (Skull look).
const DIE_BODY := Color("ff9fc0")
const DIE_PIP := Color("5a1236")
const ROLL_TICKS := 9  # the roll animation's ticks (anim_ticks starts here)
var flash: Label
var flash_tween: Tween

## A short word over the dice that grows and fades.
func _pop(text: String, color: Color) -> void:
	if flash == null:
		return
	flash.text = text
	flash.add_theme_color_override("font_color", color)
	flash.pivot_offset = flash.size / 2.0
	flash.scale = Vector2(0.6, 0.6)
	flash.modulate.a = 1.0
	if flash_tween:
		flash_tween.kill()
	flash_tween = create_tween()
	flash_tween.tween_property(flash, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	flash_tween.tween_interval(0.55)
	flash_tween.tween_property(flash, "modulate:a", 0.0, 0.3)
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://pig_save.json"
const PIPS := {1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]]}
const DICE_CHOICES := ["One die", "Two dice"]
const GOAL_CHOICES := ["50 points", "100 points"]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Landing + pause menu
var engine: PigEngine
var bg: ColorRect
var skin: String = "classic"
var score_row: HBoxContainer
var table: Control
var message_label: Label
var roll_btn: Button
var hold_btn: Button
var end_dialog: ColorRect
var anim_timer: Timer
var cpu_timer: Timer
var dice_pick: int = 0
var goal_pick: int = 1
var playing: bool = false
var busy: bool = false
var anim_ticks: int = 0
var anim_faces: Array = []
var vs_cpu: bool = true
var helped := false   # a help was used in this game: a win does not count (STANDARDS §17.2c)
var banked_best: int = 0

func _ready() -> void:
	preload("res://scripts/games/pig/pig_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = PigEngine.new()
	engine.new_game("pig", 100, 2, [false, true], 1)
	_build_ui()
	_lively_music()

## Lively background music from the hub's Music library (apps before v0.33 play none).
func _lively_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("lively", self, 2, 2.0)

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
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	HomeKit.bare_button(pause_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		pause_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.add_theme_font_size_override("font_size", 30)
	pause_btn.pressed.connect(_on_pause_home)
	bar.add_child(pause_btn)
	var title := Label.new()
	title.text = tr("🐷 Pig")
	title.add_theme_font_size_override("font_size", 34)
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
	restart_btn.pressed.connect(_restart)
	bar.add_child(restart_btn)

	var sm := MarginContainer.new()
	sm.add_theme_constant_override("margin_left", 12)
	sm.add_theme_constant_override("margin_right", 12)
	root.add_child(sm)
	score_row = HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 8)
	sm.add_child(score_row)

	table = Control.new()
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.draw.connect(_draw_table)
	root.add_child(table)
	# "+18" pops over the table when a turn is banked (never takes a tap).
	flash = Label.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flash.add_theme_font_size_override("font_size", 60)
	flash.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	flash.add_theme_constant_override("outline_size", 10)
	flash.modulate.a = 0.0
	table.add_child(flash)

	message_label = Label.new()
	message_label.add_theme_font_size_override("font_size", 26)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.custom_minimum_size = Vector2(0, 70)
	root.add_child(message_label)

	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_bottom", 36)
	bm.add_theme_constant_override("margin_left", 16)
	bm.add_theme_constant_override("margin_right", 16)
	root.add_child(bm)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bm.add_child(row)
	roll_btn = Button.new()
	roll_btn.text = tr("🎲 Roll")
	roll_btn.custom_minimum_size = Vector2(0, 96)
	roll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll_btn.add_theme_font_size_override("font_size", 32)
	roll_btn.set_meta("sfx", "")
	roll_btn.pressed.connect(_on_roll)
	row.add_child(roll_btn)
	hold_btn = Button.new()
	hold_btn.custom_minimum_size = Vector2(0, 96)
	hold_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hold_btn.add_theme_font_size_override("font_size", 32)
	hold_btn.pressed.connect(_on_hold)
	row.add_child(hold_btn)
	# Dec-2026 audit (§8.6): a wide (PC) window gets the board on the left and the rest on the right.
	DiceKit.side_by_side(self, root, table, [sm, message_label, bm], 0.75)  # wide window

	anim_timer = Timer.new()
	anim_timer.wait_time = 0.07
	anim_timer.timeout.connect(_on_anim_tick)
	add_child(anim_timer)
	cpu_timer = Timer.new()
	cpu_timer.one_shot = true
	cpu_timer.timeout.connect(_cpu_step)
	add_child(cpu_timer)

	end_dialog = UI.build_dialog(tr("Game over"), [
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	DiceKit.plain_dialog(end_dialog, HomeKit, [roll_btn, hold_btn])
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in 3:
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "sub": "vs Computer", "row": "lvl", "action": _new_vs_cpu.bind(i)})
	for n in [2, 3, 4]:
		modes.append({"text": "👥 %d Players" % n, "sub": "One phone", "multi": true, "row": "players", "action": _new_local.bind(n)})
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		# Menu style (docs/MENU_STYLES.md): S6 Stone Slabs; colours analogous pinks.
		"landing": "slabs",
		"landing_style": MenuStyles,
		"title_font": "res://games/pig/title.ttf",
		"title_colors": [Color("ff5c8a"), Color("ff7ab6"), Color("ffb3d1")],
		"landing_colors": [Color("2a0c1c"), Color("4a1834")],
		"menu_color": Color("ff7ab6"),
		"help": HELP,
		"info": info,
		"play_look": "pig", "play_color": Color("ff9ab8"),  # STANDARDS §9.8a
		"accent": HomeKit.PINK,
		"subtitle": "Roll again, or hold? Don't get greedy.",
		"logo": _draw_home_logo,
		"modes": modes,
		"extra": _add_options,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"daily_helps": true,  # money model (tier perks 2026-12-24): 1 help / 12 h, subscriber 5 a day
		"options": _add_dice_options,
		"helps": [{"text": "💡 Hint", "how": "Tells you whether to roll again or hold. A win with a help doesn't count on the board.", "action": _help_advice}],
		"board": "Wins",
		"board_note": "Games won against the computer.",
	})
	add_child(home)
	if info:
		add_child(info)

func _add_options(box: VBoxContainer) -> void:
	box.add_child(home.section("Dice"))
	box.add_child(home.choice_row(DICE_CHOICES, dice_pick, _set_dice))
	box.add_child(home.section("Play to"))
	box.add_child(home.choice_row(GOAL_CHOICES, goal_pick, _set_goal))

func _set_dice(i: int) -> void:
	dice_pick = i

func _set_goal(i: int) -> void:
	goal_pick = i

# ---------- looks ----------

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = HomeKit.CLASSIC.table if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if playing:
		_render()

func _is_classic() -> bool:
	return skin == "classic"

## "You win!" but "Computer wins!": the sentence for the person playing the computer, or for a named player.
func _by(who: int, you: String, other: String) -> String:
	return you if vs_cpu and who == 0 else other

func _name_of(i: int) -> String:
	if vs_cpu:
		return tr("You") if i == 0 else tr("Computer")
	return tr("Player %d") % (i + 1)

func _player_color(i: int) -> Color:
	if _is_classic():
		return [HomeKit.CLASSIC.red, HomeKit.CLASSIC.blue, HomeKit.CLASSIC.yellow, Color("3fa34d")][i]
	return [HomeKit.PINK, HomeKit.CYAN, HomeKit.GOLD, HomeKit.LIME][i]

func _human_turn() -> bool:
	return not bool(engine.is_cpu[engine.turn])

# ---------- rendering ----------

func _render() -> void:
	for c in score_row.get_children():
		score_row.remove_child(c)
		c.queue_free()
	for i in engine.players:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		var col := _player_color(i)
		var active: bool = i == engine.turn and not engine.over
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(4 if active else 2)
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		if _is_classic():
			sb.bg_color = Color("f4efe4") if active else Color("cfc9b8")
			sb.border_color = col
		else:
			sb.bg_color = Color(col, 0.25 if active else 0.1)
			sb.border_color = col if active else Color(col, 0.5)
		# STANDARDS §19f: the score is bare text; a line in the player's colour marks whose turn it is.
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_border_width_all(0)
		sb.border_width_bottom = 5 if active else 0
		sb.border_color = col
		sb.set_corner_radius_all(0)
		p.add_theme_stylebox_override("panel", sb)
		var l := Label.new()
		l.text = "%s\n%d" % [_name_of(i), engine.scores[i]]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 24)
		#l.add_theme_color_override("font_color", HomeKit.CLASSIC.ink if _is_classic() else Color.WHITE)
		l.add_theme_color_override("font_color", Color.WHITE if active else Color(1, 1, 1, 0.6))  # §19f: no ivory panel behind it now
		#p.add_child(l)
		# Dec-2026 audit: a bar under each score shows how close that player is to the goal.
		var col_box := VBoxContainer.new()
		col_box.add_theme_constant_override("separation", 4)
		col_box.add_child(l)
		var pm := MarginContainer.new()
		pm.add_theme_constant_override("margin_left", 12)
		pm.add_theme_constant_override("margin_right", 12)
		var pb := ProgressBar.new()
		pb.max_value = engine.goal
		pb.value = mini(int(engine.scores[i]), engine.goal)
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 8)
		var pb_bg := StyleBoxFlat.new()
		pb_bg.bg_color = Color(0, 0, 0, 0.18) if _is_classic() else Color(1, 1, 1, 0.14)
		pb_bg.set_corner_radius_all(4)
		var pb_fill := StyleBoxFlat.new()
		pb_fill.bg_color = col
		pb_fill.set_corner_radius_all(4)
		pb.add_theme_stylebox_override("background", pb_bg)
		pb.add_theme_stylebox_override("fill", pb_fill)
		pm.add_child(pb)
		col_box.add_child(pm)
		p.add_child(col_box)
		score_row.add_child(p)
	var mine := _human_turn() and not busy and not engine.over and playing
	roll_btn.disabled = not mine
	hold_btn.disabled = not mine or engine.turn_total <= 0
	hold_btn.text = tr("✋ Hold  +%d") % engine.turn_total if engine.turn_total > 0 else tr("✋ Hold")
	table.queue_redraw()

func _die_size() -> float:
	var n := engine.dice_count()
	#return minf(150.0, (table.size.x - 80.0) / n - 20.0)
	# Dec-2026 audit: also capped by the table's height (label + tray + turn total must fit a PC window).
	return minf(minf(170.0, (table.size.x - 120.0) / n - 24.0), (table.size.y - 110.0) / 1.6)

## Dec-2026 audit: dice drawn by the dice kit; they tumble while the roll animation runs.
## The flat dice they replace are kept below.
func _draw_die(r: Rect2, v: int, dim: bool, seed_i: int = 0) -> void:
	var wear := DiceKit.wear(HomeKit, DIE_BODY, DIE_PIP)  # a subscriber's dice colour
	DiceKit.draw(table, r, v, {"classic": _is_classic(), "body": wear[0], "pip": wear[1],
		"neon": HomeKit.PINK if dim else HomeKit.CYAN, "dim": dim and _is_classic(),
		"t": float(anim_ticks) / ROLL_TICKS if busy else 0.0, "seed": seed_i})

#func _draw_die(r: Rect2, v: int, dim: bool) -> void:
#	var sb := StyleBoxFlat.new()
#	sb.set_corner_radius_all(int(r.size.x * 0.18))
#	var pip: Color
#	if _is_classic():
#		sb.bg_color = Color("f4efe4")
#		sb.border_color = Color("b9b3a3")
#		sb.set_border_width_all(3)
#		sb.shadow_color = Color(0, 0, 0, 0.35)
#		sb.shadow_size = 5
#		sb.shadow_offset = Vector2(2, 3)
#		pip = HomeKit.CLASSIC.ink
#		if dim:
#			sb.bg_color = Color("d8d2c2")
#	else:
#		var col := HomeKit.CYAN if not dim else HomeKit.PINK
#		sb.bg_color = Color(col, 0.12)
#		sb.border_color = col
#		sb.set_border_width_all(4)
#		sb.shadow_color = Color(col, 0.4)
#		sb.shadow_size = 8
#		pip = Color.WHITE
#	table.draw_style_box(sb, r)
#	for sp in PIPS[clampi(v, 1, 6)]:
#		table.draw_circle(r.position + Vector2(0.22 + sp[0] * 0.28, 0.22 + sp[1] * 0.28) * r.size.x, r.size.x * 0.085, pip)


func _draw_table() -> void:
	if engine == null:
		return
	var font: Font = ThemeDB.fallback_font
	var s := _die_size()
	var n := engine.dice_count()
	var total: float = n * s + (n - 1) * 24.0
	#var y: float = table.size.y * 0.5 - s * 0.7
	var y: float = (table.size.y - (1.6 * s + 94.0)) / 2.0 + 24.0 + s * 0.3
	var faces: Array = anim_faces if busy else engine.dice
	DiceKit.tray(table, Rect2((table.size.x - total) / 2.0, y, total, s).grow(s * 0.3), {"classic": _is_classic(),
		"felt": Color("5b2242"), "rim": Color("2d0f20"), "neon": HomeKit.PINK})
	if faces.size() == n:
		for i in n:
			var bust: bool = not busy and engine.last != "ok" and engine.last != "" and int(faces[i]) == 1
			#_draw_die(Rect2(Vector2((table.size.x - total) / 2.0 + i * (s + 24.0), y), Vector2(s, s)), int(faces[i]), bust)
			_draw_die(Rect2(Vector2((table.size.x - total) / 2.0 + i * (s + 24.0), y), Vector2(s, s)), int(faces[i]), bust, i)
	var col := Color.WHITE
	#table.draw_string(font, Vector2(0, y - 24.0), tr("This turn"), HORIZONTAL_ALIGNMENT_CENTER, table.size.x, 24, Color(1, 1, 1, 0.65))
	#table.draw_string(font, Vector2(0, y + s + 74.0), str(engine.turn_total), HORIZONTAL_ALIGNMENT_CENTER, table.size.x, 64, col)
	table.draw_string(font, Vector2(0, y - s * 0.3 - 12.0), tr("This turn"), HORIZONTAL_ALIGNMENT_CENTER, table.size.x, 24, Color(1, 1, 1, 0.65))
	table.draw_string(font, Vector2(0, y + s * 1.3 + 62.0), str(engine.turn_total), HORIZONTAL_ALIGNMENT_CENTER, table.size.x, 64, col)

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y * 0.5, 60.0)
	var mid := c.size / 2.0
	for i in 2:
		var r := Rect2(mid + Vector2((i - 1) * k * 1.3 + k * 0.1, -k * 0.5), Vector2(k, k))
		HomeKit.glow_rect(c, r, HomeKit.PINK if i == 0 else HomeKit.CYAN, 3.0, 0.12)
		for sp in PIPS[[1, 4][i]]:
			HomeKit.glow_circle(c, r.position + Vector2(0.22 + sp[0] * 0.28, 0.22 + sp[1] * 0.28) * k, k * 0.085, Color.WHITE, 2.0, 1.0)

# ---------- play ----------

func _on_roll() -> void:
	if busy or engine.over or not playing or not _human_turn():
		return
	_start_roll()

func _start_roll() -> void:
	busy = true
	#anim_ticks = 9
	anim_ticks = ROLL_TICKS
	_sfx("dice_roll")
	message_label.text = ""
	_render()
	anim_timer.start()

func _on_anim_tick() -> void:
	anim_ticks -= 1
	anim_faces = []
	for i in engine.dice_count():
		anim_faces.append(randi_range(1, 6))
	if anim_ticks > 0:
		table.queue_redraw()
		return
	anim_timer.stop()
	busy = false
	var who := engine.turn
	var outcome := engine.roll()
	_sfx("dice_land")
	match outcome:
		"ok":
			message_label.text = _by(who, tr("You rolled %d — keep going or hold?") % _sum(engine.dice), tr("%s rolled %d — keep going or hold?") % [_name_of(who), _sum(engine.dice)]) if _human_turn() else tr("%s rolled %d.") % [_name_of(who), _sum(engine.dice)]
		"bust":
			_sfx("buzzer")
			message_label.text = _by(who, tr("You rolled a 1 — turn over, nothing banked."), tr("%s rolled a 1 — turn over, nothing banked.") % _name_of(who))
			if info and not engine.is_cpu[who]:
				info.add("Pig outs")
		"snake":
			_sfx("lose")
			message_label.text = _by(who, tr("Snake eyes! You lose the whole score."), tr("Snake eyes! %s loses the whole score.") % _name_of(who))
	_render()
	_after_step()

func _sum(faces: Array) -> int:
	var t := 0
	for f in faces:
		t += int(f)
	return t

func _on_hold() -> void:
	if busy or engine.over or not playing or not _human_turn() or engine.turn_total <= 0:
		return
	_do_hold()

func _do_hold() -> void:
	var who := engine.turn
	var banked := engine.turn_total
	engine.hold()
	_sfx("chip")
	_pop("+%d" % banked, _player_color(who))
	message_label.text = _by(who, tr("You banked %d.") % banked, tr("%s banked %d.") % [_name_of(who), banked])
	if info and not engine.is_cpu[who] and not helped:
		info.high("Biggest turn", banked)
	_render()
	_after_step()

func _after_step() -> void:
	_save_game()
	if engine.over:
		_game_over()
		return
	if bool(engine.is_cpu[engine.turn]):
		cpu_timer.start(1.0)

func _cpu_step() -> void:
	if not playing or engine.over or not bool(engine.is_cpu[engine.turn]) or busy:
		return
	if engine.turn_total > 0 and engine.cpu_should_hold():
		_do_hold()
	else:
		_start_roll()

func _game_over() -> void:
	playing = false
	SaveUtil.delete(SAVE_PATH)
	var w := engine.winner
	var msg := _by(w, tr("You win!"), tr("%s wins!") % _name_of(w)) + "\n"
	for i in engine.players:
		msg += "\n" + "%s: %d" % [_name_of(i), engine.scores[i]]
	if vs_cpu:
		if helped and w == 0:  # no Wins, no streak: the board only counts wins without a help
			msg += "\n\n" + tr("You used a help: this win doesn't count on the board.")
			if info:
				info.celebrate(tr("You win!"))
		elif info:
			info.result("win" if w == 0 else "loss")
	elif info:
		info.add("Two-player games")
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true
	_render()

# ---------- Landing (home_kit.gd) ----------

func _setup(n: int, cpu: Array, lvl: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	vs_cpu = cpu.has(true)
	helped = false
	engine.new_game("big" if dice_pick == 1 else "pig", PigEngine.GOALS[goal_pick], n, cpu, lvl)
	_begin()

func _new_vs_cpu(level: int) -> void:
	_setup(2, [false, true], level)

func _new_local(n: int) -> void:
	_setup(n, [], 1)

func _restart() -> void:
	dice_pick = 1 if engine.variant == "big" else 0
	goal_pick = PigEngine.GOALS.find(engine.goal)
	if goal_pick < 0:
		goal_pick = 1
	_setup(engine.players, engine.is_cpu.duplicate(), engine.level)

func _begin() -> void:
	playing = true
	busy = false
	DiceKit.show_helps(home, vs_cpu)
	anim_timer.stop()
	cpu_timer.stop()
	end_dialog.visible = false
	message_label.text = tr("%s: roll to start.") % _name_of(engine.turn)
	_render()
	_save_game()
	if bool(engine.is_cpu[engine.turn]):
		cpu_timer.start(0.8)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

# ---------- save / resume ----------

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if engine == null or not playing or engine.over:
		return
	var d: Dictionary = engine.to_dict()
	d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var sc: Array = d.get("scores", [])
	var parts: Array = []
	for v in sc:
		parts.append(str(int(v)))
	return " - ".join(parts)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not engine.from_dict(d) or engine.over:
		_new_vs_cpu(1)
		return
	vs_cpu = engine.is_cpu.has(true)
	helped = bool(d.get("helped", false))
	_begin()
	message_label.text = tr("%s: your turn.") % _name_of(engine.turn)

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: roll or hold? (the Hard computer's rule).
func _help_advice() -> bool:
	if busy or engine.over or not playing or not vs_cpu or not _human_turn():
		return false
	# Always the best player's rule: on Easy the hint used to give the Easy computer's weak advice.
	var lvl: int = engine.level
	engine.level = 2
	var hold: bool = engine.turn_total > 0 and engine.cpu_should_hold()
	engine.level = lvl
	helped = true
	message_label.text = "💡 " + (tr("Hold now: bank your %d points.") % engine.turn_total if hold else tr("Roll again: it is worth the risk."))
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
	_new_vs_cpu(1)
	engine.scores = [42, 57]
	engine.turn_total = 14
	engine.dice = [5]
	engine.last = "ok"
	_render()

func review_multi() -> void:
	home.hide_home()
	_new_local(4)

func review_over() -> void:
	home.hide_home()
	_new_vs_cpu(1)
	helped = true
	engine.scores = [100, 57]
	engine.winner = 0
	engine.over = true
	_game_over()

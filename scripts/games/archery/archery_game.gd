extends Control

## Archery Master: six arrows each, closest to the middle wins. Drag to aim, let go to
## fire, read the wind. Vs the computer (Easy/Normal/Hard) or two players passing the phone.
## All art is drawn in code (flat-vector scenery, target, bow), nothing imported.
## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md): casual flat-vector look.

const ArcheryEngine = preload("res://scripts/games/archery/archery_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const HomeKit = preload("res://scripts/games/archery/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/archery/archery_help.gd")
const TITLE_FOR_HOME := HELP.TITLE

const LEVELS := ["Easy", "Normal", "Hard"]
const P_COLORS := [Color("ff5a4e"), Color("12b8ff")]
const FLY_TIME := 0.42
const SHOW_TIME := 1.4
const ZOOM_MAX := 2.1    # camera push-in on the hit, like the reference game

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var cpu_level: int = 1   # -1 = two players
var started := false
var result_recorded := false

# turn state: "idle" (waiting for finger), "draw", "fly", "show", "cpu", "pass", "end"
var state := "idle"
var aim := Vector2.ZERO       # target units
var hold_t := 0.0
var sway_t := 0.0
var fly_t := 0.0
var show_t := 0.0
var cpu_t := 0.0
var cpu_goal := Vector2.ZERO
var last_shot: Dictionary = {}
var dragging := false

var end_dialog: Control
var pass_cover: Control
var pass_label: Label
var panel_box := StyleBoxFlat.new()

func _ready() -> void:
	preload("res://scripts/games/archery/archery_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = ArcheryEngine.new()
	panel_box.bg_color = Color(0.25, 0.27, 0.33)
	panel_box.set_corner_radius_all(16)
	_build_ui()
	engine.reset()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	resized.connect(queue_redraw)

	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.position = Vector2(16, 20)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)

	# Pass-and-play cover: opaque so the next player can't see the last aim.
	pass_cover = ColorRect.new()
	pass_cover.color = Color("23304a")
	pass_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	pass_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	pass_cover.visible = false
	var pc := CenterContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pass_cover.add_child(pc)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 24)
	pc.add_child(pv)
	pass_label = Label.new()
	pass_label.add_theme_font_size_override("font_size", 40)
	pass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pass_label)
	var ready_btn := Button.new()
	ready_btn.text = tr("I'm ready")
	ready_btn.custom_minimum_size = Vector2(300, 90)
	ready_btn.add_theme_font_size_override("font_size", 34)
	ready_btn.pressed.connect(_on_ready)
	pv.add_child(ready_btn)
	add_child(pass_cover)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	modes.append({"text": "👥 2 Players", "sub": "Pass the phone", "multi": true, "action": _new_game.bind(-1)})
	home = HomeKit.new({
		"landing": "slabs",
		"help": HELP,
		"info": info,
		"accent": P_COLORS[0],
		"solo_heading": "vs Computer",
		"subtitle": "Read the wind. Hit the gold.",
		"logo": _draw_home_logo,
		"modes": modes,
		"restart": _restart,
		"board": "Wins",
		"board_note": "Games won against the computer, at any level.",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- flow ----------

func _new_game(level: int) -> void:
	cpu_level = level
	_restart()

func _restart() -> void:
	engine.reset()
	started = true
	result_recorded = false
	end_dialog.visible = false
	last_shot = {}
	_begin_turn()

func _name_of(p: int) -> String:
	if cpu_level >= 0:
		return tr("YOU") if p == 0 else tr("BOT")
	return tr("P1") if p == 0 else tr("P2")

func _begin_turn() -> void:
	dragging = false
	hold_t = 0.0
	if cpu_level >= 0 and engine.turn == 1:
		state = "cpu"
		cpu_t = 0.0
		cpu_goal = engine.cpu_aim(cpu_level)
		aim = Vector2(engine.rng.randf_range(-0.5, 0.5), 0.9)
	elif cpu_level < 0 and (engine.shots[0].size() + engine.shots[1].size()) > 0:
		state = "pass"
		pass_label.text = tr("Pass the phone to %s") % _name_of(engine.turn)
		pass_cover.visible = true
	else:
		_start_aiming()

func _start_aiming() -> void:
	state = "idle"
	aim = Vector2(engine.rng.randf_range(-0.35, 0.35), engine.rng.randf_range(0.35, 0.6))

func _on_ready() -> void:
	pass_cover.visible = false
	_start_aiming()

func _fire(at: Vector2) -> void:
	last_shot = engine.shoot(at)
	last_shot["aim"] = at
	state = "fly"
	fly_t = 0.0
	_sfx("tick")

func _process(delta: float) -> void:
	if not started:
		return
	delta = minf(delta, 0.05)
	sway_t += delta
	match state:
		"draw":
			hold_t += delta
		"fly":
			fly_t += delta
			if fly_t >= FLY_TIME:
				state = "show"
				show_t = 0.0
				_sfx("hit" if int(last_shot["pts"]) > 0 else "tick")
		"show":
			show_t += delta
			if show_t >= SHOW_TIME:
				if engine.over:
					_game_over()
				else:
					_begin_turn()
		"cpu":
			cpu_t += delta
			# Think for a moment, then steady the crosshair onto its goal and release.
			var k := clampf((cpu_t - 0.8) / 1.0, 0.0, 1.0)
			aim = aim.lerp(cpu_goal, minf(1.0, delta * 5.0 * k))
			if cpu_t >= 2.0:
				_fire(cpu_goal)
	queue_redraw()

func _game_over() -> void:
	result_recorded = true
	started = false
	state = "end"
	var w: int = engine.winner
	var msg: String
	var total: int = engine.score[0]
	if cpu_level >= 0:
		if w == 0:
			msg = tr("You win!")
		elif w == 1:
			msg = tr("The computer wins!")
		else:
			msg = tr("It's a draw!")
		if info:
			info.result("win" if w == 0 else ("loss" if w == 1 else "draw"))
			info.high("Best match score", total)
			if w == 0:
				info.add("Wins (%s)" % LEVELS[cpu_level])
			msg += "\n" + info.summary(["Wins", "Losses", "Draws"])
	else:
		if w == 2:
			msg = tr("It's a draw!")
		else:
			msg = tr("%s wins!") % _name_of(w)
		if info:
			info.add("2-player games")
			if w != 2:
				info.celebrate(msg)
	msg = "%d : %d\n" % [engine.score[0], engine.score[1]] + msg
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

# ---------- input (mouse only: phones also send emulated mouse for touches) ----------

func _target_r() -> float:
	return minf(size.x * 0.40, size.y * 0.27)

func _on_input(event: InputEvent) -> void:
	if not started:
		return
	var human: bool = state == "idle" or state == "draw"
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and human:
			dragging = true
			state = "draw"
			hold_t = 0.0
		elif not event.pressed and dragging and state == "draw":
			dragging = false
			_fire(_shown_aim())
	elif event is InputEventMouseMotion and dragging and state == "draw":
		aim += event.relative / _target_r()
		aim = aim.limit_length(1.6)

func _sway() -> Vector2:
	var amp := minf(0.04 + 0.025 * hold_t, 0.22)
	return Vector2(sin(sway_t * 1.9), cos(sway_t * 2.6 + 1.0)) * amp

func _shown_aim() -> Vector2:
	if state == "cpu":
		return aim + Vector2(sin(sway_t * 1.9), cos(sway_t * 2.6)) * 0.03
	return aim + _sway()

# ---------- drawing ----------

func _tc() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.47)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.62
	# Sky, mountains, grass.
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, horizon), Vector2(0, horizon)]),
		PackedColorArray([Color("19c5f5"), Color("19c5f5"), Color("d6fbff"), Color("d6fbff")]))
	for m in [[0.05, 0.45], [0.38, 0.62], [0.82, 0.4]]:
		var cx: float = w * m[0]
		var mh: float = h * 0.27 * m[1] / 0.62
		draw_colored_polygon(PackedVector2Array([Vector2(cx - mh * 0.9, horizon), Vector2(cx, horizon - mh), Vector2(cx + mh * 0.9, horizon)]),
			Color("86d3df"))
	draw_rect(Rect2(0, horizon, w, h - horizon), Color("75c944"))
	# Camera push-in on the hit after each shot: scenery + board + arrows scale around it.
	var z := _zoom()
	if z > 1.001:
		var hit: Vector2 = _tc() + (last_shot["pos"] as Vector2) * _target_r()
		draw_set_transform(size * 0.5 - hit * z, 0.0, Vector2(z, z))
	var base := Vector2(w * 0.5, horizon)
	draw_line(base, Vector2(w * 0.5, h), Color.WHITE, 8.0)
	draw_line(base + Vector2(-w * 0.1, 0), Vector2(-w * 0.2, h), Color(1, 1, 1, 0.9), 4.0)
	draw_line(base + Vector2(w * 0.1, 0), Vector2(w * 1.2, h), Color(1, 1, 1, 0.9), 4.0)
	# Bushes and trees.
	for t in [[0.08, 1.0], [0.9, 0.8], [0.62, 0.5], [0.3, 0.55]]:
		_tree(Vector2(w * t[0], horizon), t[1])
	_draw_target()
	_draw_arrows()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_crosshair()
	_draw_bow()
	_draw_hud()

## 1.0 while aiming; during "show" eases in to ZOOM_MAX, holds, eases back out.
func _zoom() -> float:
	if state != "show" or last_shot.is_empty():
		return 1.0
	var k := clampf(minf(show_t / 0.3, (SHOW_TIME - show_t) / 0.3), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return lerpf(1.0, ZOOM_MAX, k)

func _tree(foot: Vector2, s: float) -> void:
	var u := size.x * 0.12 * s
	draw_rect(Rect2(foot.x - u * 0.12, foot.y - u * 0.9, u * 0.24, u * 0.9), Color("a85a42"))
	draw_rect(Rect2(foot.x - u * 0.5, foot.y - u * 1.6, u, u * 0.8), Color("2fb54a"))
	draw_rect(Rect2(foot.x - u * 0.32, foot.y - u * 1.5, u * 0.4, u * 0.25), Color("78cf46"))
	draw_circle(foot + Vector2(u * 0.7, 0), u * 0.35, Color("2fb54a"))

func _draw_target() -> void:
	var c := _tc()
	var r := _target_r()
	# Wooden board with legs and shadow.
	draw_rect(Rect2(c.x - r * 1.18 + 6, c.y + r * 1.18 + 2, r * 2.36, r * 0.1), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(c.x - r * 0.9, c.y + r * 1.1, r * 0.28, r * 0.35), Color("a85a42"))
	draw_rect(Rect2(c.x + r * 0.62, c.y + r * 1.1, r * 0.28, r * 0.35), Color("a85a42"))
	draw_rect(Rect2(c.x - r * 1.18, c.y - r * 1.18, r * 2.36, r * 2.36), Color("111111"))
	draw_rect(Rect2(c.x - r * 1.15, c.y - r * 1.15, r * 2.3, r * 2.3), Color("a4573d"))
	for i in 6:
		draw_rect(Rect2(c.x - r * 1.15 + i * r * 0.46, c.y - r * 1.15, r * 0.23, r * 2.3), Color(0.55, 0.26, 0.17, 0.35))
	# Rings: white, dark, light-blue, red, yellow (two 0.2 bands each).
	var cols := [Color("e9e4dc"), Color("34405c"), Color("14b8ec"), Color("ee5545"), Color("fdc650")]
	for i in 5:
		draw_circle(c, r * (1.0 - i * 0.2), cols[i])
	for i in range(1, 10):
		draw_arc(c, r * i * 0.1, 0.0, TAU, 48, Color(0, 0, 0, 0.18), 1.2)
	draw_arc(c, r, 0.0, TAU, 64, Color("111111"), 3.0)

func _arrow_at(p: Vector2, col: Color) -> void:
	var tail := p + Vector2(18, 26) * (_target_r() / 220.0)
	draw_line(p, tail, Color("6b3a28"), 3.0)
	for off in [Vector2(-8, 3), Vector2(8, -3), Vector2(0, 9)]:
		draw_line(tail, tail + off * (_target_r() / 220.0) * 1.4, col, 2.5)
	draw_circle(p, 2.5, Color("333333"))

func _draw_arrows() -> void:
	var c := _tc()
	var r := _target_r()
	for p in 2:
		var n: int = engine.shots[p].size()
		for i in n:
			if state in ["fly"] and i == n - 1 and not last_shot.is_empty() and int(last_shot["player"]) == p:
				continue
			_arrow_at(c + engine.shots[p][i]["pos"] * r, P_COLORS[p])
	if state == "fly" and not last_shot.is_empty():
		var t := clampf(fly_t / FLY_TIME, 0.0, 1.0)
		var from := Vector2(size.x * 0.55, size.y * 0.95)
		var to: Vector2 = c + last_shot["pos"] * r
		var pos := from.lerp(to, t * t * (3.0 - 2.0 * t))
		var s := lerpf(2.0, 0.4, t)
		draw_line(pos, pos + Vector2(14, 60) * s, Color("6b3a28"), 4.0 * s)
		draw_line(pos + Vector2(14, 60) * s, pos + Vector2(20, 76) * s, P_COLORS[int(last_shot["player"])], 6.0 * s)
	if state == "show" and not last_shot.is_empty():
		var pts: int = last_shot["pts"]
		var a := 1.0 - show_t / SHOW_TIME
		var at: Vector2 = c + last_shot["pos"] * r
		var f := ThemeDB.fallback_font
		var txt := "+%d" % pts if pts > 0 else tr("Miss")
		draw_string_outline(f, at + Vector2(-40, -26 - show_t * 40), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, 10, Color(0.1, 0.15, 0.25, a))
		draw_string(f, at + Vector2(-40, -26 - show_t * 40), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(1, 1, 1, a))
		draw_arc(at, r * 0.12 + show_t * r * 0.25, 0.0, TAU, 32, Color(1, 0.8, 0.3, a), 6.0)

func _draw_crosshair() -> void:
	if state != "idle" and state != "draw" and state != "cpu":
		return
	var c := _tc()
	var r := _target_r()
	var p := c + _shown_aim() * r
	var col: Color = P_COLORS[engine.turn]
	draw_arc(p, 18.0, 0.0, TAU, 24, col, 3.0)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		draw_line(p + d * 10.0, p + d * 30.0, col, 4.0)
	if state == "idle" and cpu_level < 0 or state == "idle":
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, size.y * 0.86), tr("Drag to aim, release to fire"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Color(0.1, 0.2, 0.1, 0.8))

func _draw_bow() -> void:
	# A chunky bow on the right edge, pulled back while you hold.
	if state == "pass" or state == "end":
		return
	var col: Color = P_COLORS[engine.turn]
	var x := size.x + 20.0 - (minf(hold_t, 1.0) * 14.0 if state == "draw" else 0.0)
	var top := size.y * 0.62
	var bot := size.y * 1.0
	var mid := (top + bot) * 0.5
	var pts := PackedVector2Array()
	for i in 11:
		var t := float(i) / 10.0
		var yy := lerpf(top, bot, t)
		pts.append(Vector2(x - 70.0 * sin(t * PI) - 0.0, yy))
	draw_polyline(pts, Color("111111"), 26.0)
	draw_polyline(pts, col, 18.0)
	draw_rect(Rect2(x - 100.0, mid - 12.0, 90.0, 24.0), Color("6b3a28"))

func _draw_hud() -> void:
	var f := ThemeDB.fallback_font
	var w := size.x
	var pw := minf(w * 0.56, 520.0)
	var px := (w - pw) * 0.5
	draw_style_box(panel_box, Rect2(px, 24, pw, 104))
	var lvl: String = LEVELS[cpu_level] if cpu_level >= 0 else "2P"
	draw_string(f, Vector2(px, 52), tr(lvl).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, pw, 22, Color(0.8, 0.82, 0.88))
	draw_string(f, Vector2(px, 108), "VS", HORIZONTAL_ALIGNMENT_CENTER, pw, 40, Color.WHITE)
	draw_string(f, Vector2(px + 18, 62), _name_of(0), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P_COLORS[0])
	draw_string(f, Vector2(px + 18, 112), str(engine.score[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 50, P_COLORS[0])
	draw_string(f, Vector2(px, 62), _name_of(1), HORIZONTAL_ALIGNMENT_RIGHT, pw - 18, 26, P_COLORS[1])
	draw_string(f, Vector2(px, 112), str(engine.score[1]), HORIZONTAL_ALIGNMENT_RIGHT, pw - 18, 50, P_COLORS[1])
	# Turn banner with arrows left.
	var turn_txt: String
	if engine.sudden and not engine.over:
		turn_txt = tr("SUDDEN DEATH")
	elif state == "cpu":
		turn_txt = tr("BOT'S TURN")
	else:
		turn_txt = tr("%s'S TURN") % _name_of(engine.turn)
	draw_style_box(panel_box, Rect2(px, 140, pw, 70))
	draw_string(f, Vector2(px, 190), turn_txt, HORIZONTAL_ALIGNMENT_CENTER, pw, 40, P_COLORS[engine.turn])
	draw_string(f, Vector2(px, 232), tr("Arrows left: %d / %d") % [engine.arrows_left(engine.turn), ArcheryEngine.ARROWS + engine.sudden_round],
		HORIZONTAL_ALIGNMENT_CENTER, pw, 24, Color(0.1, 0.2, 0.3, 0.85))
	# Wind pill under the board.
	var wc := Vector2(w * 0.5, size.y * 0.47 - _target_r() * 1.18 - 46.0)
	draw_style_box(panel_box, Rect2(wc.x - 110, wc.y - 34, 220, 68))
	var dir := signf(engine.wind)
	var strong := absf(engine.wind) / ArcheryEngine.WIND_MAX
	for i in 3:
		var ax := wc.x - 84 + i * 20.0
		var on := strong > i * 0.33 + 0.05
		var cc := Color("ff6a5c") if on else Color(1, 1, 1, 0.25)
		if dir >= 0:
			draw_polyline(PackedVector2Array([Vector2(ax, wc.y - 12), Vector2(ax + 12, wc.y), Vector2(ax, wc.y + 12)]), cc, 5.0)
		else:
			draw_polyline(PackedVector2Array([Vector2(ax + 12, wc.y - 12), Vector2(ax, wc.y), Vector2(ax + 12, wc.y + 12)]), cc, 5.0)
	draw_string(f, Vector2(wc.x - 10, wc.y - 4), tr("Wind"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	draw_string(f, Vector2(wc.x - 10, wc.y + 26), "%.1f" % absf(engine.wind), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)

func _draw_home_logo(c: Control) -> void:
	HomeKit.glow_text(c, c.size / 2.0, "🏹", int(c.size.y * 0.6), HomeKit.CYAN)

# ---------- pause ----------

func _on_pause() -> void:
	dragging = false
	home.pause()

func _go_home() -> void:
	home.go_home()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

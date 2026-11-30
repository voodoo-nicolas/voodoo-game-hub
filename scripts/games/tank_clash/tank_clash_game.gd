extends Control

## Tank Clash: top-down tank duel, vs CPU or 2 players on one phone.
## Own design (2026-11-30).
## Landing menu style: S1 Corner Ghost ("ghost", docs/MENU_STYLES.md): a dark battle
## mood; the two games before used the slabs and the cinema.

const TcEngine = preload("res://scripts/games/tank_clash/tank_clash_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const MenuStyles = preload("res://scripts/games/tank_clash/menu_styles.gd")
const HomeKit = preload("res://scripts/games/tank_clash/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/tank_clash/tank_clash_help.gd")
const TANK_COLORS := [Color("3d8bff"), Color("e8333f")]
const LEVEL_NAMES := ["Easy", "Normal", "Hard"]

var info = null
var home
var engine
var started := false
var two_players := false
var cpu := 1
var skin := "classic"
var touches := {}            # index -> {"from", "at", "t", "player"}
var clock := 0.0
var banner := ""
var banner_t := 0.0
var shake := 0.0

var field: Control
var score_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/tank_clash/tank_clash_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = TcEngine.new()
	engine.new_match(1, 9)
	_build_ui()
	_music("action")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := ColorRect.new()
	bg.color = Color("2b3a22")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	field = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_input)
	add_child(field)
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 32)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(76, 0)
	bar.add_child(spacer)
	end_dialog = UI.build_dialog("", [
		{"text": tr("Play again"), "action": _rematch},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "ghost",
		"landing_style": MenuStyles,
		"title_colors": [Color("e8333f"), Color("ffb43c"), Color("3d8bff")],
		"landing_colors": [Color("10140c"), Color("2b3a22")],
		"menu_color": Color("ffb43c"),
		"help": HELP,
		"info": info,
		"accent": Color("ffb43c"),
		"subtitle": "Drive, bounce your shells, blow the barrels. Best of five.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Easy"), "sub": "Vs CPU", "action": _start_cpu.bind(0)},
			{"text": "▶  " + tr("Normal"), "sub": "Vs CPU", "action": _start_cpu.bind(1)},
			{"text": "▶  " + tr("Hard"), "sub": "Vs CPU", "action": _start_cpu.bind(2)},
			{"text": "2 Players", "row": "multi", "multi": true, "action": _start_two},
		],
		"restart": _rematch,
		"helps": [{"text": "🔧 Repair", "how": "Brings your tank (the blue one) back to full armour.", "action": _help_repair}],
		"board": "Matches won",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

func _start_cpu(lv: int) -> void:
	two_players = false
	cpu = lv
	_rematch()

func _start_two() -> void:
	two_players = true
	_rematch()

func _rematch() -> void:
	engine.new_match(-1 if two_players else cpu)
	started = true
	touches.clear()
	end_dialog.visible = false
	_show_banner(tr("Round %d") % 1)
	_update()

func _help_repair() -> void:
	if started:
		engine.tanks[0].hp = 100

func _show_banner(t: String) -> void:
	banner = t
	banner_t = 1.2

func _update() -> void:
	var a := tr("Blue") + " %d" % engine.wins[0]
	var b := "%d " % engine.wins[1] + (tr("Red") if two_players else tr("CPU"))
	score_label.text = a + "  —  " + b

func _process(delta: float) -> void:
	clock += delta
	banner_t = maxf(0.0, banner_t - delta)
	shake = maxf(0.0, shake - delta)
	if started:
		_apply_controls()
		var ev: Array = engine.step(minf(delta, 0.04))
		for e in ev:
			match e:
				"fire":
					_sfx("shoot")
				"hit":
					_sfx("hit")
					shake = 0.2
				"boom":
					_sfx("explode")
					shake = 0.4
				"bounce":
					_sfx("tick")
				"crate":
					_sfx("place")
				"round":
					_round_done()
	field.queue_redraw()

func _round_done() -> void:
	_update()
	if engine.match_over:
		_match_over()
		return
	var who := tr("Blue") if engine.round_winner == 0 else (tr("Red") if two_players else tr("CPU"))
	_show_banner(tr("%s wins the round") % who)
	var t := create_tween()
	t.tween_interval(1.6)
	t.tween_callback(_next_round)

func _next_round() -> void:
	if not started:
		return
	engine.new_round()
	_show_banner(tr("Round %d") % (engine.wins[0] + engine.wins[1] + 1))

func _match_over() -> void:
	started = false
	var blue_won: bool = engine.wins[0] > engine.wins[1]
	var msg: String
	if two_players:
		msg = tr("Blue wins the match!") if blue_won else tr("Red wins the match!")
	else:
		msg = tr("You win the match!") if blue_won else tr("The CPU wins the match.")
	msg += "\n%d — %d" % [engine.wins[0], engine.wins[1]]
	if info:
		info.add("Games played")
		if two_players:
			info.add("Multiplayer matches")
		else:
			info.result("win" if blue_won else "loss")
			if blue_won:
				info.add("Matches won")
				info.add("Wins (%s)" % LEVEL_NAMES[cpu])
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- input ----------
# Each player holds a finger on their own half: drag = drive that way (a stick
# that starts where the finger went down); a quick tap = fire. 1 player: the
# whole screen is yours. The top player's stick is turned round (they sit opposite).

func _player_for(p: Vector2) -> int:
	if not two_players:
		return 0
	return 1 if p.y < field.size.y / 2.0 else 0

func _on_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventScreenTouch:
		_touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		if touches.has(event.index):
			touches[event.index].at = event.position
	elif not DisplayServer.is_touchscreen_available():
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_touch(-1, event.position, event.pressed)
		elif event is InputEventMouseMotion and touches.has(-1):
			touches[-1].at = event.position

func _touch(idx: int, p: Vector2, pressed: bool) -> void:
	if pressed:
		touches[idx] = {"from": p, "at": p, "t": clock, "player": _player_for(p)}
	elif touches.has(idx):
		var tch: Dictionary = touches[idx]
		if clock - float(tch.t) < 0.25 and (tch.at as Vector2).distance_to(tch.from) < 30.0:
			engine.tanks[int(tch.player)].fire = true
		touches.erase(idx)

func _apply_controls() -> void:
	var wish := [Vector2.ZERO, Vector2.ZERO]
	for k in touches:
		var tch: Dictionary = touches[k]
		var d: Vector2 = (tch.at - tch.from) / 80.0
		if d.length() < 0.2:
			continue
		var pl := int(tch.player)
		wish[pl] = (-d if pl == 1 else d).limit_length(1.0)
	# Keyboard for player 1 on PC: arrows / WASD drive, Space fires.
	var kb := Vector2(float(Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)))
	if kb != Vector2.ZERO:
		wish[0] = kb.normalized()
	engine.tanks[0].drive = _to_world_dir(wish[0])
	if two_players:
		engine.tanks[1].drive = _to_world_dir(wish[1])

func _unhandled_input(event: InputEvent) -> void:
	if started and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		engine.tanks[0].fire = true

func _to_world_dir(v: Vector2) -> Vector2:
	return v   # the arena is drawn unrotated, so screen and world directions match

# ---------- drawing ----------

func _geom() -> Dictionary:
	var s := field.size
	var k := minf(s.x / TcEngine.W, (s.y - 100.0) / TcEngine.H)
	return {"k": k, "o": Vector2((s.x - TcEngine.W * k) / 2.0, 90.0 + (s.y - 100.0 - TcEngine.H * k) / 2.0)}

func _draw_field() -> void:
	var g := _geom()
	var off := Vector2(randf_range(-5, 5), randf_range(-5, 5)) * (shake / 0.4)
	field.draw_set_transform(g.o + off, 0.0, Vector2(g.k, g.k))
	var voodoo := skin == "voodoo"
	var ground := Color("6b8a4a") if not voodoo else Color("120a1c")
	field.draw_rect(Rect2(0, 0, TcEngine.W, TcEngine.H), ground)
	var tiles := PackedVector2Array()
	for x in range(0, int(TcEngine.W) + 1, 60):
		tiles.append_array([Vector2(x, 0), Vector2(x, TcEngine.H)])
	for y in range(0, int(TcEngine.H) + 1, 60):
		tiles.append_array([Vector2(0, y), Vector2(TcEngine.W, y)])
	field.draw_multiline(tiles, Color(0, 0, 0, 0.08) if not voodoo else Color(0.4, 0.2, 1.0, 0.15), 1.0)
	field.draw_rect(Rect2(0, 0, TcEngine.W, TcEngine.H), Color("3a2a1a") if not voodoo else Color("b04dff"), false, 8.0)
	for rc in engine.wall_rects():
		field.draw_rect(Rect2(rc.position + Vector2(5, 7), rc.size), Color(0, 0, 0, 0.3))
		field.draw_rect(rc, Color("8a7a6a") if not voodoo else Color("2a1040"))
		field.draw_rect(Rect2(rc.position, Vector2(rc.size.x, 6)), Color("aa9a8a") if not voodoo else Color("6b2bd6"))
	for c in engine.crates:
		var r := Rect2(c.pos - Vector2(18, 18), Vector2(36, 36))
		field.draw_rect(r, Color("b07a3a") if c.hp >= 2 else Color("8a5a2a"))
		field.draw_rect(r, Color("5a3a1a"), false, 3.0)
		field.draw_line(r.position, r.end, Color("5a3a1a"), 3.0)
	for b in engine.barrels:
		if b.alive:
			field.draw_circle(b.pos, 15.0, Color("c62a2a"))
			field.draw_arc(b.pos, 15.0, 0, TAU, 16, Color("ffd23d"), 3.0)
			field.draw_line(b.pos + Vector2(-6, -6), b.pos + Vector2(6, 6), Color("ffd23d"), 3.0)
			field.draw_line(b.pos + Vector2(6, -6), b.pos + Vector2(-6, 6), Color("ffd23d"), 3.0)
	for i in 2:
		_draw_tank(engine.tanks[i], TANK_COLORS[i])
	for s in engine.shells:
		field.draw_circle(s.pos, TcEngine.SHELL_R + 2.0, Color(1, 0.9, 0.4))
	for bl in engine.blasts:
		var k: float = bl.t / 0.6
		field.draw_circle(bl.pos, TcEngine.BLAST_R * (0.4 + k * 0.6), Color(1.0, 0.6, 0.1, 0.6 * (1.0 - k)))
	field.draw_set_transform(Vector2.ZERO)
	# Health bars at the top.
	var s := field.size
	for i in 2:
		var hp: float = clampf(engine.tanks[i].hp / 100.0, 0.0, 1.0)
		var r2 := Rect2(Vector2(16 + i * (s.x / 2.0), s.y - 34), Vector2(s.x / 2.0 - 32, 14))
		if i == 1 and two_players:
			r2.position.y = 100
		field.draw_rect(r2, Color(0, 0, 0, 0.5))
		field.draw_rect(Rect2(r2.position, Vector2(r2.size.x * hp, r2.size.y)), TANK_COLORS[i])
	# Sticks under the fingers.
	for k2 in touches:
		var tch: Dictionary = touches[k2]
		field.draw_arc(tch.from, 60.0, 0, TAU, 24, Color(1, 1, 1, 0.25), 2.0)
		field.draw_circle((tch.from as Vector2) + ((tch.at - tch.from) as Vector2).limit_length(60.0), 18.0, Color(1, 1, 1, 0.3))
	if two_players:
		field.draw_dashed_line(Vector2(0, s.y / 2.0), Vector2(s.x, s.y / 2.0), Color(1, 1, 1, 0.15), 2.0, 12.0)
	if banner_t > 0.0:
		HomeKit.glow_text(field, s / 2.0, banner, 40, Color(HomeKit.GOLD, minf(1.0, banner_t * 2.0)))

func _draw_tank(t: Dictionary, col: Color) -> void:
	if t.hp <= 0:
		field.draw_circle(t.pos, TcEngine.TANK_R, Color(0.15, 0.15, 0.15))
		return
	var p: Vector2 = t.pos
	field.draw_set_transform(_geom().o + p * _geom().k, t.ang, Vector2(_geom().k, _geom().k))
	field.draw_rect(Rect2(-24, -20, 48, 40), Color(0, 0, 0, 0.3))
	field.draw_rect(Rect2(-24, -22, 48, 10), Color(0.15, 0.15, 0.15))
	field.draw_rect(Rect2(-24, 12, 48, 10), Color(0.15, 0.15, 0.15))
	field.draw_rect(Rect2(-20, -14, 40, 28), col)
	field.draw_set_transform(_geom().o + p * _geom().k, t.turret, Vector2(_geom().k, _geom().k))
	field.draw_rect(Rect2(0, -4, 34, 8), col.darkened(0.4))
	field.draw_circle(Vector2.ZERO, 11.0, col.lightened(0.2))
	field.draw_set_transform(_geom().o, 0.0, Vector2(_geom().k, _geom().k))

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var o := s / 2.0
	var k := minf(s.x, s.y) / 160.0
	c.draw_set_transform(o, -0.4, Vector2(k, k))
	c.draw_rect(Rect2(-40, -34, 80, 16), Color(0.15, 0.15, 0.15))
	c.draw_rect(Rect2(-40, 18, 80, 16), Color(0.15, 0.15, 0.15))
	c.draw_rect(Rect2(-34, -22, 68, 44), Color("3d8bff"))
	c.draw_rect(Rect2(0, -6, 60, 12), Color("1f4f9a"))
	c.draw_circle(Vector2.ZERO, 18, Color("6aa8ff"))
	c.draw_set_transform(Vector2.ZERO)

## A match is a few minutes, so it isn't saved (How to Play says so); ⏸ freezes it.
func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _set_skin(name_: String) -> void:
	skin = name_

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

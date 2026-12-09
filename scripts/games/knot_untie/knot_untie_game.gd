extends Control

## Knot Untie: drag rope ends to free pegs until no ropes cross. Own design (2026-11-30).
## Landing menu style: S9 Arcade Marquee ("marquee", docs/MENU_STYLES.md): bright,
## playful title for a relaxed puzzle; Maze Paint (the game before) uses the ring.

const KuEngine = preload("res://scripts/games/knot_untie/knot_untie_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/knot_untie/menu_styles.gd")
const HomeKit = preload("res://scripts/games/knot_untie/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/knot_untie/knot_untie_help.gd")
const SAVE_PATH := "user://knot_untie_save.json"
const PROGRESS_PATH := "user://knot_untie_progress.json"
const ROPE_COLORS := [Color("ff4d4d"), Color("3d8bff"), Color("ffc93d"), Color("3ddc84"), Color("b45cff"), Color("ff7ac8"),
	Color("37d4e6"), Color("ff8a2e"), Color("9be23d"), Color("6d6dff"), Color("ffffff"), Color("c88a5a"), Color("ff5c9a"), Color("5cffd6")]

var info = null
var home
var engine
var started := false
var mode := "campaign"
var progress := {"level": 1, "stars": {}, "daily": "", "streak": 0}
var skin := "classic"
var drag_rope := -1
var drag_end := 0
var drag_pos := Vector2.ZERO
var won_t := -1.0
var clock := 0.0
var vanish := {}  # rope -> seconds since it was sucked away (drawn shrinking into one end)
var help_bar: HBoxContainer

var field: Control
var title_label: Label
var moves_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/knot_untie/knot_untie_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = KuEngine.new()
	_load_progress()
	_build_ui()
	engine.load_level(int(progress.level))
	_music("calm")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(mid)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(title_label)
	moves_label = Label.new()
	moves_label.add_theme_font_size_override("font_size", 22)
	moves_label.add_theme_color_override("font_color", HomeKit.DIM)
	moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(moves_label)
	var undo_btn := Button.new()
	undo_btn.text = "↶"
	undo_btn.custom_minimum_size = Vector2(76, 64)
	undo_btn.pressed.connect(_undo)
	bar.add_child(undo_btn)

	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	root.add_child(field)
	help_bar = HBoxContainer.new()
	help_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	help_bar.add_theme_constant_override("separation", 14)
	root.add_child(help_bar)
	var hint := Label.new()
	hint.text = tr("Drag a rope's end: it goes over the others. Uncrossed ropes vanish.")
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", HomeKit.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_bottom", 26)
	hm.add_theme_constant_override("margin_left", 16)
	hm.add_theme_constant_override("margin_right", 16)
	hm.add_child(hint)
	root.add_child(hm)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next level"), "action": _next_level},
		{"text": tr("Play again"), "action": _replay},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_colors": [Color("ff4d4d"), Color("ffc93d"), Color("3d8bff")],
		"landing_colors": [Color("101522"), Color("1c2438")],
		"menu_color": Color("ffc93d"),
		"help": HELP,
		"info": info,
		"accent": Color("ffc93d"),
		"subtitle": "Move the ends. Free every rope.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Levels"), "action": _start_campaign},
			{"text": "📅  " + tr("Daily knot"), "sub": "A new one every day", "action": _start_daily},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _replay,
		"helps": [
			{"text": "💡 Loosen a rope", "how": "Moves one end of a tangled rope to a peg where it crosses fewer ropes (not counted as a move).", "action": _help_loosen},
			{"text": "✂ Cut a rope", "how": "Cuts away the rope that crosses the most others.", "action": _help_cut},
			{"text": "🔓 Pull a nail", "how": "Frees the nailed ends of one rope so they can move.", "action": _help_unnail},
		],
		"board": "Knots untied",
	})
	add_child(home)
	help_bar.add_child(home.help_button("✂ ", _help_cut))
	help_bar.add_child(home.help_button("🔓 ", _help_unnail))
	help_bar.add_child(home.help_button("💡 ", _help_loosen))
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- progress ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		for k in progress:
			if d.has(k):
				progress[k] = d[k]

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)

static func _today() -> String:
	return Time.get_date_string_from_system()

# ---------- flow ----------

func _start_campaign() -> void:
	mode = "campaign"
	_start_level(int(progress.level))

func _start_daily() -> void:
	mode = "daily"
	SaveUtil.delete(SAVE_PATH)
	var day_seed := hash(_today() + "knot")
	engine.load_seed({"shape": KuEngine.SHAPES[absi(day_seed) % KuEngine.SHAPES.size()], "size": 6, "ropes": 13, "scramble": 12, "reach": 3.6, "nails": 3}, day_seed)
	_begin()

func _start_level(lv: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.load_level(lv)
	_begin()

func _begin() -> void:
	started = true
	won_t = -1.0
	drag_rope = -1
	vanish.clear()
	end_dialog.visible = false
	_update()

func _replay() -> void:
	if mode == "daily":
		_start_daily()
	else:
		_start_level(engine.level)

func _next_level() -> void:
	mode = "campaign"
	_start_level(int(progress.level))

func _update() -> void:
	title_label.text = tr("Daily knot") if mode == "daily" else tr("Level %d") % engine.level
	moves_label.text = tr("Moves %d · Par %d") % [engine.moves, engine.par] + "   " + tr("Ropes left: %d") % engine.alive()
	field.queue_redraw()

# ---------- input ----------

func _geom() -> Dictionary:
	var s := field.size
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in engine.pegs:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var span := (hi - lo).max(Vector2.ONE)
	var gap := minf((s.x - 70.0) / span.x, (s.y - 70.0) / span.y)
	gap = minf(gap, minf(s.x, s.y) / 3.0)
	var o := (s - (hi - lo) * gap) / 2.0 - lo * gap
	return {"gap": gap, "o": o}

func _peg_screen(i: int, g: Dictionary) -> Vector2:
	return g.o + engine.peg_pos(i) * g.gap

func _peg_at(p: Vector2, g: Dictionary) -> int:
	var best := -1
	var bd: float = g.gap * 0.45
	for i in engine.peg_count():
		var d := _peg_screen(i, g).distance_to(p)
		if d < bd:
			bd = d
			best = i
	return best

func _on_field_input(event: InputEvent) -> void:
	if not started or won_t >= 0.0:
		return
	var g := _geom()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var peg := _peg_at(event.position, g)
			if peg < 0:
				return
			var r: int = engine.occupied(peg)
			if r < 0:
				return
			var e := 0 if engine.ropes[r][0] == peg else 1
			if not engine.can_move(r, e):
				_sfx("invalid")
				return
			drag_rope = r
			drag_end = e
			drag_pos = event.position
			engine.lift(r)  # picked up: it goes over every rope it crosses
			_sfx("tap")
			field.queue_redraw()
		elif drag_rope >= 0:
			var to := _peg_at(event.position, g)
			if engine.move_end(drag_rope, drag_end, to):
				_sfx("place")
			drag_rope = -1
			_after_change()
	elif event is InputEventMouseMotion and drag_rope >= 0:
		drag_pos = event.position
		field.queue_redraw()

## Sucks away the ropes nothing crosses any more, then checks the win.
func _after_change() -> void:
	var freed: Array = engine.settle()
	for r in freed:
		vanish[r] = 0.0
	if not freed.is_empty():
		_sfx("match")
	_update()
	_check_win()

func _undo() -> void:
	if started and won_t < 0.0 and engine.undo():
		vanish.clear()
		_update()

func _help_cut() -> bool:
	if not started or won_t >= 0.0:
		return false
	var best := -1
	var most := 0
	for r in engine.ropes.size():
		var n: int = engine.crossings_of(r)
		if n > most:
			most = n
			best = r
	if best < 0:
		return false
	engine.cut(best)
	vanish[best] = 0.0
	_after_change()
	return true

func _help_unnail() -> bool:
	if not started or won_t >= 0.0:
		return false
	var best := -1
	var most := -1
	for r in engine.ropes.size():
		if engine.gone[r] or (engine.can_move(r, 0) and engine.can_move(r, 1)):
			continue
		var n: int = engine.crossings_of(r)
		if n > most:
			most = n
			best = r
	if best < 0:
		return false
	engine.unnail(best)
	_update()
	return true

func _help_loosen() -> bool:
	if not started or won_t >= 0.0:
		return false
	var best := []
	var best_gain := 0
	var before: int = engine.total_crossings()
	for r in engine.ropes.size():
		if not engine.is_tangled(r):
			continue
		for e in 2:
			if not engine.can_move(r, e):
				continue
			var old: int = engine.ropes[r][e]
			for to in engine.peg_count():
				if engine.occupied(to) >= 0:
					continue
				engine.ropes[r][e] = to
				var gain: int = before - engine.total_crossings()
				engine.ropes[r][e] = old
				if gain > best_gain:
					best_gain = gain
					best = [r, e, to]
	if best.is_empty():
		return false
	engine.ropes[best[0]][best[1]] = best[2]
	engine.lift(best[0])
	_after_change()
	return true

func _check_win() -> void:
	if not engine.solved() or won_t >= 0.0:
		return
	won_t = 0.0
	started = false
	SaveUtil.delete(SAVE_PATH)
	var st: int = engine.stars()
	var msg := "★".repeat(st) + "☆".repeat(3 - st) + "\n" + tr("Moves %d · Par %d") % [engine.moves, engine.par]
	if info:
		info.result("win")
		info.add("Knots untied")
		info.add("Games played")
		if engine.moves <= engine.par:
			info.add("Par or better")
	else:
		_sfx("win")
	if mode == "campaign":
		progress.stars[str(engine.level)] = maxi(int(progress.stars.get(str(engine.level), 0)), st)
		if engine.level >= int(progress.level):
			progress.level = mini(engine.level + 1, KuEngine.MAX_LEVEL)
		if info:
			info.high("Highest level", engine.level)
	else:
		var day := _today()
		if str(progress.daily) != day:
			var yday := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
			progress.streak = int(progress.streak) + 1 if str(progress.daily) == yday else 1
			progress.daily = day
			if info:
				info.high("Daily streak", int(progress.streak))
		msg += "\n" + tr("Daily streak: %d") % int(progress.streak)
	_save_progress()
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

func _process(delta: float) -> void:
	clock += delta
	if not vanish.is_empty():
		for r in vanish.keys():
			vanish[r] += delta
			if vanish[r] > 0.5:
				vanish.erase(r)
		field.queue_redraw()
	if won_t >= 0.0:
		won_t += delta
		field.queue_redraw()

# ---------- drawing ----------

func _draw_rope(a: Vector2, b: Vector2, col: Color, w: float, tangled: bool) -> void:
	field.draw_line(a + Vector2(3, 5), b + Vector2(3, 5), Color(0, 0, 0, 0.25), w)
	field.draw_line(a, b, col.darkened(0.25), w)
	field.draw_line(a, b, col, w * 0.62)
	var n := (b - a).orthogonal().normalized() * w * 0.18
	field.draw_line(a - n, b - n, col.lightened(0.45), w * 0.16)
	if tangled and skin == "voodoo":
		field.draw_line(a, b, Color(col, 0.25), w * 1.8)

func _draw_field() -> void:
	if engine.ropes.is_empty():
		return
	var g := _geom()
	var gap: float = g.gap
	var voodoo := skin == "voodoo"
	field.draw_rect(Rect2(Vector2.ZERO, field.size), Color("140b1c") if voodoo else Color("f4e4dc"))
	var peg_r := gap * 0.2
	for i in engine.peg_count():
		var p := _peg_screen(i, g)
		field.draw_circle(p, peg_r, Color("2a1e38") if voodoo else Color("b9aaa3"))
		field.draw_circle(p + Vector2(0, -peg_r * 0.25), peg_r * 0.7, Color("3a2a4e") if voodoo else Color("cdbfb8"))
	var w := clampf(gap * 0.16, 7.0, 18.0)
	# Ropes being sucked away: the far end runs into the near one, then the ball shrinks.
	for r in vanish:
		var col: Color = ROPE_COLORS[r % ROPE_COLORS.size()]
		var t: float = clampf(vanish[r] / 0.5, 0.0, 1.0)
		var a := _peg_screen(engine.ropes[r][0], g)
		var b := _peg_screen(engine.ropes[r][1], g)
		var bb := b.lerp(a, minf(1.0, t * 1.6))
		_draw_rope(a, bb, Color(col, 1.0 - t * 0.5), w, false)
		field.draw_circle(a, peg_r * (1.05 - t), col)
	# Live ropes bottom first: the last one lifted lies over the rest; each rope's
	# ends are drawn with it so a rope on top also covers the balls below it.
	for r in engine.order:
		if engine.gone[r]:
			continue
		var col: Color = ROPE_COLORS[r % ROPE_COLORS.size()]
		var a := _peg_screen(engine.ropes[r][0], g)
		var b := _peg_screen(engine.ropes[r][1], g)
		if r == drag_rope:
			if drag_end == 0:
				a = drag_pos
			else:
				b = drag_pos
		_draw_rope(a, b, col, w, engine.is_tangled(r))
		var tangled: bool = engine.is_tangled(r)
		for e in 2:
			var p := a if e == 0 else b
			if r == drag_rope and e == drag_end:
				p = drag_pos
			var rad := peg_r * (1.05 + (0.08 * sin(clock * 6.0) if tangled else 0.0))
			field.draw_circle(p + Vector2(2, 4), rad, Color(0, 0, 0, 0.3))
			field.draw_circle(p, rad, col.darkened(0.2))
			field.draw_circle(p - Vector2(rad, rad) * 0.25, rad * 0.45, col.lightened(0.4))
			if not engine.can_move(r, e):
				field.draw_circle(p, rad * 0.45, Color("4a4a50"))
				field.draw_circle(p, rad * 0.3, Color("a8a8b0"))
	if won_t >= 0.0:
		HomeKit.glow_text(field, field.size / 2.0, tr("Untangled!"), 56, Color(HomeKit.GOLD, clampf(won_t * 2.0, 0.0, 1.0)))

func _draw_home_logo(c: Control) -> void:
	var s := minf(c.size.x, c.size.y) / 5.0
	var o := c.size / 2.0
	var pts := [[Vector2(-2, -1), Vector2(2, 1)], [Vector2(-2, 1), Vector2(2, -1)], [Vector2(-1, -1.5), Vector2(1, 1.5)]]
	for i in pts.size():
		var a: Vector2 = o + pts[i][0] * s
		var b: Vector2 = o + pts[i][1] * s
		var col: Color = ROPE_COLORS[i]
		c.draw_line(a, b, col.darkened(0.25), s * 0.3)
		c.draw_line(a, b, col, s * 0.18)
		c.draw_circle(a, s * 0.28, col)
		c.draw_circle(b, s * 0.28, col)

# ---------- pause / save / skins ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or won_t >= 0.0:
		return
	SaveUtil.write(SAVE_PATH, {"mode": mode, "engine": engine.to_dict()})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	return tr("Daily knot") if str(d.get("mode", "")) == "daily" else tr("Level %d") % int(d.get("engine", {}).get("level", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not d.has("engine"):
		_start_campaign()
		return
	mode = str(d.get("mode", "campaign"))
	engine.from_dict(d.engine)
	_begin()

func _set_skin(name_: String) -> void:
	skin = name_
	if field:
		field.queue_redraw()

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

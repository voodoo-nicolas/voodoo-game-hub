extends Control

## Knot Untie: drag rope ends to free pegs until no ropes cross. Own design (2026-11-30).
## Landing menu style: S9 Arcade Marquee ("marquee", docs/MENU_STYLES.md): bright,
## playful title for a relaxed puzzle; Maze Paint (the game before) uses the ring.

const KuEngine = preload("res://scripts/games/knot_untie/knot_untie_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Carousel = preload("res://scripts/games/knot_untie/knot_untie_carousel.gd")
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
const SEGS := 18
var sim := {}      # rope -> {"p","q": PackedVector2Array (verlet points), "len": rest length, "ea","eb": smoothed end positions}
var pairs: Array = []  # [i, j] of live ropes that cross (cached, rebuilt on every change)
var _tex := {}     # cached generated textures (ring ends, nails, holes)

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
	var bar_gap := Control.new()  # same width as ⏸ so the title stays centred
	bar_gap.custom_minimum_size = Vector2(76, 64)
	bar.add_child(bar_gap)

	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	root.add_child(field)
	help_bar = HBoxContainer.new()
	help_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	help_bar.add_theme_constant_override("separation", 22)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_top", 6)
	bm.add_theme_constant_override("margin_bottom", 30)
	bm.add_child(help_bar)
	root.add_child(bm)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next level"), "action": _next_level},
		{"text": tr("Play again"), "action": _replay},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"no_rotate": true,  # portrait-locked
		"help": HELP,
		"info": info,
		"accent": Color("ffc93d"),
		"subtitle": "Move the ends. Free every rope.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Levels"), "key": "campaign", "action": _start_campaign},
			{"text": "📅  " + tr("Daily knot"), "key": "daily", "action": _start_daily},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _replay,
		"helps": [
			{"text": "💡 Loosen a rope", "how": "Moves one end of a tangled rope to a peg where it crosses fewer ropes (not counted as a move).", "action": _help_loosen},
			{"text": "✂ Cut a rope", "how": "Cuts away the rope that crosses the most others.", "action": _help_cut},
			{"text": "🔓 Pull a nail", "how": "Frees the nailed ends of one rope so they can move.", "action": _help_unnail},
		],
		"board": "Knots untied",
	})
	add_child(home)
	# Sleek bar: four round icon buttons (undo, cut, unnail, loosen), nothing else under the board.
	var undo_btn := Button.new()
	undo_btn.focus_mode = Control.FOCUS_NONE
	undo_btn.text = "↶"
	undo_btn.pressed.connect(_undo)
	help_bar.add_child(_icon_button(undo_btn))
	help_bar.add_child(_icon_button(home.help_button("✂", _help_cut)))
	help_bar.add_child(_icon_button(home.help_button("🔓", _help_unnail)))
	help_bar.add_child(_icon_button(home.help_button("💡", _help_loosen)))
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

func _icon_button(b: Button) -> Button:
	b.custom_minimum_size = Vector2(92, 92)
	b.add_theme_font_size_override("font_size", 30)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.14 if st != "pressed" else 0.28)
		sb.set_corner_radius_all(46)
		sb.set_border_width_all(2)
		sb.border_color = Color(1, 1, 1, 0.35)
		b.add_theme_stylebox_override(st, sb)
	return b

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
	sim.clear()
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

func _rebuild_pairs() -> void:
	pairs.clear()
	for i in engine.ropes.size():
		for j in range(i + 1, engine.ropes.size()):
			if engine.ropes_clash(i, j):
				pairs.append([i, j])

func _update() -> void:
	_rebuild_pairs()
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
	# room for the rings at the edge: a third of a gap beyond the outer pegs on every side
	var gap := minf((s.x - 24.0) / (span.x + 0.8), (s.y - 24.0) / (span.y + 0.8))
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
			drag_pos = _clamp_drag(event.position, g)
			engine.hold(r)  # picked up: it keeps its place in the weave, no passing through
			_sfx("tap")
			field.queue_redraw()
		elif drag_rope >= 0:
			var to := _peg_at(event.position, g)
			if engine.move_end(drag_rope, drag_end, to):
				_sfx("place")
			elif to >= 0 and engine.occupied(to) < 0 and not engine.can_reach(drag_rope, drag_end, to):
				_sfx("invalid")  # too far for this rope: it snaps back
			engine.drop()
			drag_rope = -1
			_after_change()
	elif event is InputEventMouseMotion and drag_rope >= 0:
		drag_pos = _clamp_drag(event.position, g)
		field.queue_redraw()

## A rope with a max length can't be stretched past it: the end stops at the limit.
func _clamp_drag(pos: Vector2, g: Dictionary) -> Vector2:
	var lim: float = engine.max_len(drag_rope) if drag_rope >= 0 else INF
	if lim == INF:
		return pos
	var other := _peg_screen(engine.ropes[drag_rope][1 - drag_end], g)
	var d := pos - other
	var maxd: float = lim * g.gap
	return other + d.normalized() * maxd if d.length() > maxd else pos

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
				if engine.occupied(to) >= 0 or not engine.can_reach(r, e, to):
					continue
				engine.ropes[r][e] = to
				var gain: int = before - engine.total_crossings()
				engine.ropes[r][e] = old
				if gain > best_gain:
					best_gain = gain
					best = [r, e, to]
	if best.is_empty():
		return false
	var keys_before: Dictionary = engine.clash_keys(best[0])
	engine.ropes[best[0]][best[1]] = best[2]
	engine.settle_layers(best[0], keys_before)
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
	if started or won_t >= 0.0 or not vanish.is_empty():
		_step_ropes(minf(delta, 1.0 / 30.0))
		field.queue_redraw()
	if not vanish.is_empty():
		for r in vanish.keys():
			vanish[r] += delta
			if vanish[r] > 0.5:
				vanish.erase(r)
		field.queue_redraw()
	if won_t >= 0.0:
		won_t += delta
		field.queue_redraw()

# ---------- rope physics ----------
# Each rope is a chain of points pinned at both ends. It is a little longer than the
# gap between its pegs, so it hangs, sways and curls like real rope, and it is springy:
# dragging an end far stretches it, letting go snaps it back.

func _end_pos(r: int, e: int, g: Dictionary) -> Vector2:
	if r == drag_rope and e == drag_end:
		return drag_pos
	return _peg_screen(engine.ropes[r][e], g)

func _new_sim(a: Vector2, b: Vector2, rest: float) -> Dictionary:
	var p := PackedVector2Array()
	for i in SEGS:
		p.append(a.lerp(b, float(i) / (SEGS - 1)) + Vector2(0, sin(PI * i / (SEGS - 1)) * rest * 0.04))
	return {"p": p, "q": p.duplicate(), "len": rest, "ea": a, "eb": b}

func _step_ropes(dt: float) -> void:
	if engine.ropes.is_empty() or field.size.x < 10.0:
		return
	var g := _geom()
	var gap: float = g.gap
	for r in engine.ropes.size():
		if engine.gone[r] and not vanish.has(r):
			continue
		var pa := _peg_screen(engine.ropes[r][0], g)
		var pb := _peg_screen(engine.ropes[r][1], g)
		var rest := pa.distance_to(pb) * 1.04 + gap * 0.10
		var lim: float = engine.max_len(r)
		if lim != INF:
			rest = minf(rest, lim * gap)  # a limited rope never hangs longer than its max
		var a := _end_pos(r, 0, g)
		var b := _end_pos(r, 1, g)
		var sm = sim.get(r)
		if sm == null:
			sm = _new_sim(a, b, rest)
			sim[r] = sm
		sm["len"] = lerpf(sm.len, rest, minf(1.0, dt * 4.0))
		var k := minf(1.0, dt * (45.0 if r == drag_rope else 16.0))  # an ended rope snaps into its peg
		sm["ea"] = sm.ea.lerp(a, k)
		sm["eb"] = sm.eb.lerp(b, k)
		_verlet(sm, dt, gap, r)

func _verlet(sm: Dictionary, dt: float, gap: float, r: int) -> void:
	var p: PackedVector2Array = sm.p
	var q: PackedVector2Array = sm.q
	var n := p.size()
	var seg: float = sm.len / (n - 1)
	var grav := gap * 7.0
	for i in range(1, n - 1):
		var v := (p[i] - q[i]) * 0.95
		q[i] = p[i]
		var ph := r * 1.9 + i * 0.55
		var sway := Vector2(sin(clock * 1.7 + ph), cos(clock * 1.3 + ph * 1.3)) * gap * 1.3
		p[i] += v + (Vector2(0, grav) + sway) * dt * dt
	p[0] = sm.ea
	p[n - 1] = sm.eb
	for _it in 10:
		for i in n - 1:
			var d := p[i + 1] - p[i]
			var l := d.length()
			if l < 0.0001:
				continue
			var c := d * ((l - seg) / l) * 0.9  # a bit under 1: the rope stretches
			if i == 0:
				p[1] -= c
			elif i == n - 2:
				p[i] += c
			else:
				p[i] += c * 0.5
				p[i + 1] -= c * 0.5
		# Bending: a rope curves, it doesn't fold into a sharp point.
		for i in n - 2:
			var d2 := p[i + 2] - p[i]
			var l2 := d2.length()
			var minl := seg * 1.85
			if l2 < minl and l2 > 0.0001:
				var push := d2 * ((minl - l2) / l2) * 0.25
				if i > 0:
					p[i] -= push
				if i + 2 < n - 1:
					p[i + 2] += push
		p[0] = sm.ea
		p[n - 1] = sm.eb
	sm["p"] = p
	sm["q"] = q

# ---------- generated pictures ----------

func _ring_tex(col: Color) -> ImageTexture:
	## A life-ring end: striped, with a hole the rope goes into.
	var key := "ring" + col.to_html()
	if _tex.has(key):
		return _tex[key]
	var n := 72
	var c := (n - 1) / 2.0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var edge := col.darkened(0.55)
	for y in n:
		for x in n:
			var v := Vector2(x - c, y - c)
			var d := v.length() / c
			var alpha := minf(clampf((1.0 - d) * c * 0.8, 0.0, 1.0), clampf((d - 0.34) * c * 0.8, 0.0, 1.0))
			var px := edge
			if d < 0.9 and d > 0.43:
				var sector := int((atan2(v.y, v.x) + PI) / (TAU / 8.0)) % 2
				px = col if sector == 0 else Color(0.97, 0.97, 1.0)
				if d < 0.5 or d > 0.82:
					px = px.darkened(0.12)
			img.set_pixel(x, y, Color(px, alpha))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func _nail_tex() -> ImageTexture:
	if _tex.has("nail"):
		return _tex["nail"]
	var n := 72
	var c := (n - 1) / 2.0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2(x - c, y - c)
			var d := v.length() / c
			var px := Color(0.12, 0.12, 0.14).lerp(Color(0.3, 0.3, 0.34), clampf(1.0 - d, 0.0, 1.0) * 0.6)
			for k in 6:
				if (v - Vector2.from_angle(TAU * k / 6.0) * c * 0.68).length() < c * 0.13:
					px = Color(0.95, 0.95, 0.95)
			img.set_pixel(x, y, Color(px, clampf((1.0 - d) * c * 0.8, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_tex["nail"] = t
	return t

func _hole_tex() -> ImageTexture:
	var key := "hole" + skin
	if _tex.has(key):
		return _tex[key]
	var voodoo := skin == "voodoo"
	var n := 64
	var c := (n - 1) / 2.0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var base := Color("2a1e38") if voodoo else Color("e3c488")
	var rim := Color("4a3a60") if voodoo else Color("f4dcaa")
	for y in n:
		for x in n:
			var v := Vector2(x - c, y - c)
			var d := v.length() / c
			var shade := clampf(0.5 - v.y / c * 0.5, 0.0, 1.0)  # darker at the top: a hollow
			var px := base.darkened(0.16 * shade)
			if d > 0.88:
				px = rim
			img.set_pixel(x, y, Color(px, clampf((1.0 - d) * c * 0.8, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

# ---------- drawing ----------

func _tex_at(t: Texture2D, p: Vector2, rad: float) -> void:
	field.draw_texture_rect(t, Rect2(p - Vector2(rad, rad), Vector2(rad, rad) * 2.0), false)

func _rope_pts(r: int) -> PackedVector2Array:
	var sm = sim.get(r)
	return sm.p if sm != null else PackedVector2Array()

## The rope as a tube: soft shadow, dark edge, body, highlight.
func _draw_tube(pts: PackedVector2Array, col: Color, w: float, shadow: float, alpha := 1.0) -> void:
	if pts.size() < 2:
		return
	if shadow > 0.0:
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(shadow, shadow * 1.5))
		field.draw_polyline(sh, Color(0, 0, 0, 0.2 * alpha), w)
	field.draw_polyline(pts, Color(col.darkened(0.55), alpha), w)
	field.draw_polyline(pts, Color(col, alpha), w * 0.76)
	var hl := PackedVector2Array()
	for p in pts:
		hl.append(p + Vector2(-w * 0.12, -w * 0.16))
	field.draw_polyline(hl, Color(col.lightened(0.5), alpha * 0.85), w * 0.2)

func _draw_ends(r: int, g: Dictionary, rad: float, col: Color) -> void:
	var pts := _rope_pts(r)
	for e in 2:
		var p: Vector2 = _end_pos(r, e, g)
		if pts.size() > 0:
			p = pts[0] if e == 0 else pts[pts.size() - 1]
		var lifted := r == drag_rope and e == drag_end
		if lifted:
			_tex_at(_ring_tex(Color.BLACK), p + Vector2(5, 9), rad * 1.1)  # shadow under the lifted ring
		if engine.can_move(r, e):
			_tex_at(_ring_tex(col), p, rad * (1.12 if lifted else 1.0))
		else:
			_tex_at(_nail_tex(), p, rad)

func _draw_field() -> void:
	if engine.ropes.is_empty():
		return
	var g := _geom()
	var gap: float = g.gap
	var voodoo := skin == "voodoo"
	field.draw_rect(Rect2(Vector2.ZERO, field.size), Color("140b1c") if voodoo else Color("fbe3b0"))
	# soft shadow under the leather bars: the board sits inside its frame
	var fw := field.size.x
	var clear := Color(0, 0, 0, 0)
	var shade := Color(0, 0, 0, 0.22 if not voodoo else 0.4)
	field.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(fw, 0), Vector2(fw, 16), Vector2(0, 16)]), PackedColorArray([shade, shade, clear, clear]))
	var fh := field.size.y
	field.draw_polygon(PackedVector2Array([Vector2(0, fh - 16), Vector2(fw, fh - 16), Vector2(fw, fh), Vector2(0, fh)]), PackedColorArray([clear, clear, shade, shade]))
	var peg_r := gap * 0.32
	var hole := _hole_tex()
	for i in engine.peg_count():
		_tex_at(hole, _peg_screen(i, g), peg_r)
	var w := clampf(gap * 0.2, 9.0, 26.0)
	# Ropes being sucked away: the far end runs into the near one, then it shrinks away.
	for r in vanish:
		var pts := _rope_pts(r)
		if pts.size() < 2:
			continue
		var col: Color = ROPE_COLORS[r % ROPE_COLORS.size()]
		var t: float = clampf(vanish[r] / 0.5, 0.0, 1.0)
		var shrunk := PackedVector2Array()
		for p in pts:
			shrunk.append(p.lerp(pts[0], minf(1.0, t * 1.5)))
		_draw_tube(shrunk, col, w * (1.0 - t * 0.5), 0.0, 1.0 - t)
		_tex_at(_ring_tex(col), pts[0], peg_r * (1.0 - t) * 1.0)
	# Live ropes, bottom first; the one being dragged is held on top of everything.
	var draw_order: Array = []
	for r in engine.order:
		if not engine.gone[r] and r != drag_rope:
			draw_order.append(r)
	if drag_rope >= 0 and not engine.gone[drag_rope]:
		draw_order.append(drag_rope)
	var rank := {}
	for i in draw_order.size():
		rank[draw_order[i]] = i
	for r in draw_order:
		var col: Color = ROPE_COLORS[r % ROPE_COLORS.size()]
		_draw_ends(r, g, peg_r, col)
		_draw_tube(_rope_pts(r), col, w, 6.0 if r == drag_rope else 2.0)
	# Woven look: where the rope that should lie on top was drawn first, draw its
	# piece around the crossing again, over the other one.
	for pr in pairs:
		var i: int = pr[0]
		var j: int = pr[1]
		if not rank.has(i) or not rank.has(j):
			continue
		var top: int = engine.top_of(i, j)
		var low: int = j if top == i else i
		if rank[top] > rank[low]:
			continue
		_draw_patch(top, low, g, w)
	# Where the dragged end would land.
	if drag_rope >= 0:
		var lim: float = engine.max_len(drag_rope)
		if lim != INF:  # how far this rope reaches
			field.draw_arc(_peg_screen(engine.ropes[drag_rope][1 - drag_end], g), lim * gap, 0.0, TAU, 64, Color(1, 1, 1, 0.22), 2.0)
		var near := _peg_at(drag_pos, g)
		if near >= 0 and (engine.occupied(near) < 0 or near == engine.ropes[drag_rope][drag_end]) and engine.can_reach(drag_rope, drag_end, near):
			field.draw_arc(_peg_screen(near, g), peg_r * 1.12, 0.0, TAU, 28, Color(1, 1, 1, 0.8), 3.0)
	if won_t >= 0.0:
		HomeKit.glow_text(field, field.size / 2.0, tr("Untangled!"), 56, Color(HomeKit.GOLD, clampf(won_t * 2.0, 0.0, 1.0)))

func _draw_patch(top: int, low: int, g: Dictionary, w: float) -> void:
	var pt := _rope_pts(top)
	var pl := _rope_pts(low)
	if pt.size() < 2 or pl.size() < 2:
		return
	var n := pt.size()
	var ta := _end_pos(top, 0, g)
	var tb := _end_pos(top, 1, g)
	var la := _end_pos(low, 0, g)
	var lb := _end_pos(low, 1, g)
	var x = Geometry2D.segment_intersects_segment(ta, tb, la, lb) if top != drag_rope and low != drag_rope else null
	var kt := 0
	var kl := 0
	var span := n
	if x != null:
		kt = clampi(roundi(ta.distance_to(x) / maxf(ta.distance_to(tb), 1.0) * (n - 1)), 0, n - 2)
		kl = clampi(roundi(la.distance_to(x) / maxf(la.distance_to(lb), 1.0) * (n - 1)), 0, n - 2)
		span = 5
	var hit := -1
	for a in range(maxi(0, kt - span), mini(n - 1, kt + span + 1)):
		for b in range(maxi(0, kl - span), mini(n - 1, kl + span + 1)):
			if Geometry2D.segment_intersects_segment(pt[a], pt[a + 1], pl[b], pl[b + 1]) != null:
				hit = a
				break
		if hit >= 0:
			break
	if hit < 0:
		return
	var col: Color = ROPE_COLORS[top % ROPE_COLORS.size()]
	var piece := pt.slice(maxi(0, hit - 2), mini(n, hit + 4))
	# a thicker dark edge first so the top rope clearly rides over the other
	field.draw_polyline(piece, Color(col.darkened(0.6), 0.9), w * 1.08)
	field.draw_polyline(piece, col, w * 0.76)
	var hl := PackedVector2Array()
	for p in piece:
		hl.append(p + Vector2(-w * 0.12, -w * 0.16))
	field.draw_polyline(hl, Color(col.lightened(0.5), 0.85), w * 0.2)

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

func _play_text() -> String:
	return tr("Level %d") % int(progress.level)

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

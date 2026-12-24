extends RefCounted

## Digit Danger menus: carousel standard, stock tier (menu-redesign skill), on the shared menu_carousel.gd.
## Landing (PLAY / RESUME + LEVELS + records + options) -> LEVELS (pages of bare numbers, sideways).
## Thread motif: a circled digit and a struck-out one. Colours: caution yellow and red on charcoal.

const Base = preload("res://scripts/games/digit_danger/menu_carousel.gd")
const Engine_ = preload("res://scripts/games/digit_danger/digit_danger_engine.gd")
const ACCENT := Color("ffc928")
const RED := Color("ff5a4d")
const DARK := Color("14171f")
const NEON := Color("7dffb0")   # Skull look
const NIGHT := Color("07060d")
const TITLE_FONT := "res://games/digit_danger/title.ttf"
const PER_PAGE := 20

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

static func thread() -> Control:
	var a := Art.new("thread")
	a.custom_minimum_size = Vector2(120, 90)
	return a


class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var grid: GridContainer
	var prev_btn: Button
	var next_btn: Button
	var page := 0
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("hero"))
		corner(land, "←", kit._on_hub_pressed)
		var t := title(land, kit.tr("Digit Danger").to_upper())
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
		t.add_theme_color_override("font_color", ACCENT)
		play_btn = go_button("Play", _on_play, 132)
		land.add_child(play_btn)
		play_sub = kit.label("", 26, Color(1, 1, 1, 0.85), false, true)
		play_sub.name = "PlaySub"
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		play_sub.add_theme_constant_override("outline_size", 8)
		land.add_child(play_sub)
		var lv := pill(kit.tr("Levels").to_upper(), ACCENT, 34, 96, false)
		lv.name = "Levels"
		kit.role(lv, "primary")
		lv.pressed.connect(_open_levels)
		unbox(lv, ACCENT.lerp(Color.WHITE, 0.4))
		land.add_child(lv)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		# LEVELS: one page of numbers at a time, turned sideways with the arrows
		var ls := add_screen("levels", "levels", _hero("plain"))
		corner(ls, "←", kit.back_screen)
		title(ls, kit.tr("Levels").to_upper())
		grid = GridContainer.new()
		grid.name = "Grid"
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		ls.add_child(grid)
		for i in PER_PAGE:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
			kit.role(b, "choice")
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.pressed.connect(_pick.bind(i))
			b.draw.connect(_draw_level.bind(b, i))
			grid.add_child(b)
		prev_btn = round_button("◀", 96)
		prev_btn.name = "Prev"
		next_btn = round_button("▶", 96)
		next_btn.name = "Next"
		for b in [prev_btn, next_btn]:
			unbox(b, ACCENT)
			kit.role(b, "nav")
			ls.add_child(b)
		prev_btn.pressed.connect(_turn.bind(-1))
		next_btn.pressed.connect(_turn.bind(1))

	func _hero(id: String) -> Control:
		var h := Art.new(id)
		heroes["landing" if id == "hero" else "levels"] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return h

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id or (id == "" and k == "landing")
		refresh()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _has_save() -> bool:
		return FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	func refresh() -> void:
		if play_btn == null:
			return
		play_btn.text = kit.tr("Resume").to_upper() if _has_save() else kit.tr("Play").to_upper()
		var skull: bool = str(g.get("skin")) == "voodoo"
		screens["landing"].get_node("Keyword").add_theme_color_override("font_color", NEON if skull else ACCENT)
		for h in heroes.values():
			h.skull = skull
			h.queue_redraw()
		play_sub.text = g._resume_text() if _has_save() else g.tr("Level %d") % g.next_level()
		_fill()

	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			kit.start_mode(kit.cfg.modes[0])

	func _open_levels() -> void:
		page = (g.next_level() - 1) / PER_PAGE
		kit.go_screen("levels")

	func _last_page() -> int:
		return (g.next_level() - 1) / PER_PAGE   # every page up to the furthest level reached

	func _turn(by: int) -> void:
		page = clampi(page + by, 0, _last_page())
		_fill()

	func _level_at(i: int) -> int:
		return page * PER_PAGE + i + 1

	func _fill() -> void:
		if grid == null:
			return
		page = clampi(page, 0, _last_page())
		prev_btn.visible = page > 0
		next_btn.visible = page < _last_page()
		for i in PER_PAGE:
			var b: Button = grid.get_child(i)
			var lv := _level_at(i)
			b.modulate.a = 1.0 if lv <= Engine_.level_count() else 0.0
			b.disabled = lv > int(g.unlocked) or lv > Engine_.level_count()
			b.queue_redraw()

	func _pick(i: int) -> void:
		kit.play_now(g.start_level.bind(_level_at(i)))

	## A bare number with its hearts-as-stars under it; danger levels are red with a warning triangle.
	func _draw_level(b: Button, i: int) -> void:
		var lv := _level_at(i)
		var font := b.get_theme_font("font")
		var fs := int(minf(b.size.y * 0.42, b.size.x * 0.36))
		var danger := Engine_.is_danger(lv)
		var open: bool = lv <= int(g.unlocked)
		var col := RED.lightened(0.25) if danger else Color.WHITE
		if open and lv == int(g.next_level()):
			col = GO
		if not open:
			col = Color(col, 0.38)
		var c := b.size / 2.0
		if danger:
			var k := fs * 0.3
			var top := Vector2(c.x, c.y - fs * 0.98)
			b.draw_colored_polygon(PackedVector2Array([top, top + Vector2(k, k * 1.6), top + Vector2(-k, k * 1.6)]), Color(ACCENT, col.a))
			b.draw_line(top + Vector2(0, k * 0.55), top + Vector2(0, k * 1.05), DARK, 3.0)
			b.draw_rect(Rect2(top + Vector2(-1.5, k * 1.22), Vector2(3, 3)), DARK)
		b.draw_string(font, Vector2(0, c.y + fs * 0.32), str(lv), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, fs, col)
		if g.solved(lv):
			var st: int = g.stars_of(lv)
			b.draw_string(font, Vector2(0, c.y + fs * 0.98), "★".repeat(st) + "☆".repeat(3 - st), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, int(fs * 0.5), ACCENT)

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var kw: Control = land.get_node("Keyword")
		var y0 := s.y * 0.6
		if wide:   # the drawn board stands on the left, the menu on the right
			colw = minf(s.x * 0.42, 520.0)
			cx = s.x * 0.73 - colw / 2.0
			y0 = s.y * 0.36
			kw.position = Vector2(cx - 20.0, y0 - 150.0)
			kw.size = Vector2(colw + 40.0, 130.0)
			var free := s.x - 130.0 - (cx + colw / 2.0)   # the Skull badge sits top right
			if kw.size.x / 2.0 > free:
				kw.size.x = free * 2.0
				kw.position.x = cx + colw / 2.0 - free
		else:
			kw.position = Vector2(24.0, maxf(s.y * 0.1, 104.0))
			kw.size = Vector2(s.x - 48.0, 130.0)
		Base.fit(kw, 104, kw.size.x - 20.0)
		# big text leaves less room: the column shrinks to what is left above the footer
		var q := clampf((s.y - 52.0 - y0) / 384.0, 0.6, 1.0)
		play_btn.custom_minimum_size.y = 0.0
		play_btn.size = Vector2(colw, 132.0 * q)
		play_btn.position = Vector2(cx, y0)
		play_sub.position = Vector2(cx, y0 + 136.0 * q)
		play_sub.size = Vector2(colw, 36)
		var lv: Control = land.get_node("Levels")
		lv.custom_minimum_size.y = 0.0
		lv.size = Vector2(colw * 0.7, 96.0 * q)
		lv.position = Vector2(cx + colw * 0.15, y0 + 184.0 * q)
		var x := cx + colw / 2.0 - 108.0
		for id in ["Records", "Options"]:
			var ic: Control = land.get_node(id)
			ic.custom_minimum_size = Vector2(96, 96.0 * q)
			ic.size = ic.custom_minimum_size
			ic.position = Vector2(x, y0 + 284.0 * q)
			x += 120.0
		var ls: Control = screens["levels"]
		var th: Control = ls.get_node("Thread")
		th.visible = not wide
		grid.columns = 5 if not wide else 7
		if wide:
			grid.position = Vector2(140.0, s.y * 0.24)
			grid.size = Vector2(s.x - 280.0, s.y * 0.7)
			prev_btn.position = Vector2(24.0, s.y * 0.55 - 48.0)
			next_btn.position = Vector2(s.x - 120.0, s.y * 0.55 - 48.0)
		else:
			grid.position = Vector2(24.0, s.y * 0.26)
			grid.size = Vector2(s.x - 48.0, s.y * 0.54)
			prev_btn.position = Vector2(s.x * 0.25 - 48.0, s.y * 0.83)
			next_btn.position = Vector2(s.x * 0.75 - 48.0, s.y * 0.83)
		for h in heroes.values():
			h.queue_redraw()


## The menu pictures, drawn in code. kind: hero (Landing board), plain (tape only), thread.
class Art extends Control:
	const TILES := [Color("ff9e9e"), Color("9fd0ff"), Color("f7e08a"), Color("b9b4ff"), Color("a9e6b4")]
	const PIC := [7, 3, 9, 2, 5,  4, 8, 1, 6, 3,  9, 2, 7, 4, 8,  5, 6, 3, 9, 1,  2, 8, 4, 7, 6]
	const AREA := [0, 0, 1, 1, 1,  0, 0, 1, 2, 2,  3, 0, 4, 2, 2,  3, 3, 4, 4, 2,  3, 3, 4, 4, 4]
	const FATE := [1, 0, 0, 1, 1,  0, 1, 1, 0, 0,  1, 0, 1, 1, 0,  0, 1, 0, 1, 1,  1, 0, 1, 0, 1]
	var kind := ""
	var skull := false
	var t := 0.0
	var wait := 0.0

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## The Landing board plays itself, slowly: a digit is circled or erased every 0.7 s, then it starts over.
	func _process(delta: float) -> void:
		if kind != "hero" or not is_visible_in_tree() or _still():
			return
		t += delta
		wait -= delta
		if wait <= 0.0:
			wait = 0.05
			queue_redraw()

	func _still() -> bool:
		var st := get_node_or_null("/root/Settings")
		return st != null and "reduce_motion" in st and bool(st.reduce_motion)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind == "thread":
			var r := minf(s.x / 4.0, s.y / 2.9)
			_digit(Vector2(s.x / 2.0 - r * 1.15, s.y / 2.0), r, 7, 1, 1.0, Color.WHITE)
			_digit(Vector2(s.x / 2.0 + r * 1.15, s.y / 2.0), r, 4, 0, 0.55, Color.WHITE)
			return
		draw_rect(Rect2(Vector2.ZERO, s), NIGHT if skull else DARK)
		if kind != "hero":   # the Landing has its footer down there
			_tape(Vector2(0, s.y - 22.0), s.x, 22.0)
		_tape(Vector2.ZERO, s.x, 22.0)
		if kind == "hero":
			_board(s)
		elif kind == "hub":
			_board(s, Vector2(s.x * 0.66, s.y * 0.5), s.y * 0.8, 17.0)

	## Caution tape: slanted black stripes on yellow.
	func _tape(at: Vector2, w: float, h: float) -> void:
		draw_rect(Rect2(at, Vector2(w, h)), NEON if skull else ACCENT)
		var x := -h
		var pts := PackedVector2Array()
		while x < w + h:
			for k in 5:
				pts.append_array([at + Vector2(x + k * 4.0, h), at + Vector2(x + k * 4.0 + h, 0)])
			x += 44.0
		draw_multiline(pts, NIGHT if skull else DARK, 4.5)

	## `at` / `width` / `settled`: the still picture for the hub (tools/shot_digit_danger_art.gd).
	func _board(s: Vector2, at := Vector2.ZERO, width := 0.0, settled := -1.0) -> void:
		var wide := s.x > s.y * 1.2
		var side := minf(s.x * 0.44, s.y * 0.72) if wide else minf(s.x * 0.72, s.y * 0.34)
		var o := Vector2(s.x * 0.27 - side / 2.0, (s.y - side) / 2.0) if wide else Vector2((s.x - side) / 2.0, s.y * 0.225)
		if width > 0.0:
			side = width
			o = at - Vector2(side, side) / 2.0
		var c := side / 5.0
		var step := 99.0 if _still() else fmod(t / 0.7, 34.0)
		if settled >= 0.0:
			step = settled
		for i in 25:
			var p := o + Vector2(i % 5, i / 5) * c
			draw_rect(Rect2(p + Vector2(2, 2), Vector2(c - 4, c - 4)), TILES[AREA[i]].darkened(0.75) if skull else TILES[AREA[i]])
			var turn := (i * 7) % 25   # the order the digits are settled in
			_digit(p + Vector2(c, c) / 2.0, c * 0.4, PIC[i], FATE[i], clampf(step - turn, 0.0, 1.0), NEON if skull else DARK)

	## A digit being settled: k 0 -> 1 draws its circle (fate 1) or fades it out under a stroke (fate 0).
	func _digit(at: Vector2, r: float, d: int, fate: int, k: float, col: Color) -> void:
		var font := get_theme_default_font()
		var fs := int(r * 1.35)
		var ink := col if fate == 1 else Color(col, 1.0 - k)
		draw_string(font, at + Vector2(-r, fs * 0.36), str(d), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, ink)
		if k <= 0.0:
			return
		if fate == 1:
			draw_arc(at, r, -PI / 2.0, -PI / 2.0 + TAU * k, 28, col, maxf(3.0, r * 0.12))
		elif k < 1.0:
			draw_line(at + Vector2(-r, r) * 0.7, at + Vector2(-r, r).lerp(Vector2(r, -r), k) * 0.7, RED, maxf(3.0, r * 0.16))

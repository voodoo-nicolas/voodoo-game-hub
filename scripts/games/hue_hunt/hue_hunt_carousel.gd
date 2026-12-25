extends RefCounted

## Camera Hunter menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24).
## Landing: the owner's picture whole, never cropped (its painted title is the title), PLAY, 🏆 and ⚙, with
## dust in the lamplight and a viewfinder looking for focus around it. PLAY opens one setup screen: the ways to hunt and the Color Book as pictures.
## Built on the shared base menu_carousel.gd. Thread motif: a viewfinder over changing colours.

const Base = preload("res://scripts/games/hue_hunt/menu_carousel.gd")
const ACCENT := Color("ffb24a")
const LANDING_ART := "res://games/hue_hunt/landing_bg.jpg"

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("thread")


class Menu extends Base:
	const TITLE_PAINTED := true   # the picture has the game's name painted in
	var play_btn: Button
	var new_btn: Button
	var heroes := {}
	var rows: VBoxContainer
	var doors: Array = []

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	## Records ▸ Badges: the kit frames every badge; here they are bare rows (STANDARDS §19f, 2026-12-24).
	func _bare_badges() -> void:
		var box: Node = kit.get("ach_box")
		if box and not box.child_entered_tree.is_connected(_bare_badge):
			box.child_entered_tree.connect(_bare_badge)

	func _bare_badge(n: Node) -> void:
		if n is PanelContainer:
			var none := StyleBoxEmpty.new()
			none.set_content_margin_all(8)
			n.add_theme_stylebox_override("panel", none)

	func build_screens() -> void:
		_bare_badges.call_deferred()
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		var t := title(land, kit.tr("Camera Hunter").to_upper())
		t.visible = not (TITLE_PAINTED and ResourceLoader.exists(LANDING_ART))
		play_btn = go_button("Play", _on_play, 132)
		land.add_child(play_btn)
		new_btn = pill(kit.tr("New game").to_upper(), ACCENT, 34, 96, false)
		new_btn.name = "NewGame"
		kit.role(new_btn, "primary")
		new_btn.pressed.connect(kit.go_screen.bind("setup"))
		unbox(new_btn, ACCENT.lerp(Color.WHITE, 0.4))
		land.add_child(new_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		var st := add_screen("setup", "setup", _hero("setup"))
		corner(st, "←", kit.back_screen)
		title(st, kit.tr("New game").to_upper())
		rows = VBoxContainer.new()
		rows.name = "Rows"
		rows.add_theme_constant_override("separation", 10)
		st.add_child(rows)
		for i in _modes().size():
			_mode_door(st, i)

	func _hero(id: String) -> Control:
		var h := Art.new("hero_" + id)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return h

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id or (id == "" and k == "landing")
		if id == "setup":
			_fill_rows()
		elif id in ["", "landing"]:
			play_btn.text = kit.tr("Resume").to_upper() if _has_save() else kit.tr("Play").to_upper()
			new_btn.visible = _has_save()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			kit.go_screen("setup")

	func _modes() -> Array:
		return kit._solo + kit.cfg.get("play", []) + [{"text": "📖 Color Book", "card": true, "action": kit.cfg.more[0][2]}]

	func _fill_rows() -> void:
		for c in rows.get_children():
			rows.remove_child(c)
			c.queue_free()
		if kit.cfg.has("extra"):
			kit.cfg.extra.call(rows)
		call_deferred("_layout")

	## A mode as its picture, its name and one line; no frame (§19f). Tapping it starts the game.
	func _mode_door(parent: Control, i: int) -> void:
		var m: Dictionary = _modes()[i]
		var words: PackedStringArray = str(kit.tr(str(m.text))).split(" ", false)
		var b := pill("", ACCENT, 30, 120, false)
		b.name = "Mode%d" % i
		kit.role(b, "choice")
		b.pressed.connect(_hunt.bind(i))
		unbox(b, Color.WHITE)
		b.button_down.connect(_door_held.bind(b, true))
		b.button_up.connect(_door_held.bind(b, false))
		var a := Art.new("door:" + words[0])
		a.name = "Pic"
		b.add_child(a)
		words.remove_at(0)
		var w: Label = kit.label(" ".join(words).to_upper(), 40, Color.WHITE, false, true)
		w.name = "Word"
		var l: Label = kit.label(kit.tr(str(m.get("sub", ""))), 26, Color(0.9, 0.9, 1.0), true)
		l.name = "Line"
		for x in [w, l]:
			x.mouse_filter = Control.MOUSE_FILTER_IGNORE
			x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			x.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			x.add_theme_constant_override("outline_size", 8)
			b.add_child(x)
		w.clip_text = true
		parent.add_child(b)
		doors.append(b)

	## Free Hunt, hosting, joining and the Color Book open a card over the menu; the others start at once.
	func _hunt(i: int) -> void:
		var m: Dictionary = _modes()[i]
		if m.get("card", false):
			m.action.call()
		else:
			kit.start_mode(m)

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var pic := Art.pic_rect(s)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := maxf(pic.end.y + 30.0, s.y * 0.6)
		if wide:   # the picture on the left, the menu beside it
			var x0 := pic.end.x
			colw = minf(s.x - x0 - 56.0, 420.0)
			cx = x0 + (s.x - x0 - colw) / 2.0
			y0 = s.y * 0.36
		var kw: Control = land.get_node("Keyword")
		kw.position = Vector2(cx, (y0 if wide else pic.position.y) - 110.0)
		kw.size = Vector2(colw, 100)
		Base.fit(kw, 80, colw)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		new_btn.size = Vector2(colw * 0.7, 96)
		new_btn.position = Vector2(cx + colw * 0.15, y0 + 144.0)
		var iy := y0 + 144.0 + 96.0 + 10.0
		if not wide:
			iy = minf(iy, s.y - 176.0)
		land.get_node("Records").position = Vector2(cx + colw / 2.0 - 108.0, iy)
		land.get_node("Options").position = Vector2(cx + colw / 2.0 + 12.0, iy)
		_layout_setup(s, wide)

	func _layout_setup(s: Vector2, wide: bool) -> void:
		var st: Control = screens["setup"]
		var kw: Control = st.get_node("Keyword")
		var th: Control = st.get_node("Thread")
		th.position = Vector2(s.x * 0.3, kw.position.y + kw.size.y + 8.0)
		th.size = Vector2(s.x * 0.4, s.y * (0.13 if wide else 0.15))
		var top := th.position.y + th.size.y + 16.0
		var w := minf(s.x - 48.0, 900.0 if wide else 640.0)
		rows.position = Vector2((s.x - w) / 2.0, top)
		rows.size = Vector2(w, 0)
		th.visible = not wide   # six doors need the height
		if wide:
			top = kw.position.y + kw.size.y + 10.0
			w = minf(s.x - 48.0, 1300.0)
		var n := doors.size()
		var cols := 3 if wide else 2
		var lines := ceili(float(n) / cols)
		var dw := w / cols
		var dh := (s.y - top - 24.0) / lines
		var fs := 40
		for i in n:
			var d: Button = doors[i]
			var word: Label = d.get_node("Word")
			var line: Label = d.get_node("Line")
			var pc: Control = d.get_node("Pic")
			d.custom_minimum_size = Vector2.ZERO
			d.position = Vector2((s.x - w) / 2.0 + (i % cols) * dw + 6.0, top + (i / cols) * dh)
			d.size = Vector2(dw - 12.0, dh - 8.0)
			pc.position = Vector2.ZERO
			pc.size = Vector2(d.size.x, d.size.y - 116.0)
			word.position = Vector2(4, d.size.y - 116.0)
			word.size = Vector2(d.size.x - 8.0, 48)
			line.position = Vector2(4, d.size.y - 68.0)
			line.size = Vector2(d.size.x - 8.0, 66)
			line.add_theme_font_size_override("font_size", 22)
			var font := word.get_theme_font("font")
			while fs > 16 and font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > word.size.x - 8.0:
				fs -= 1
		for d in doors:   # one size for the names
			(d.get_node("Word") as Label).add_theme_font_size_override("font_size", fs)


## The menu pictures: the owner's painting on the Landing, the rest drawn in code.
## kind: hero_landing, hero_setup, thread, door:<emoji>.
class Art extends Control:
	const DEEP := Color("160d06")
	const PIC := Vector2(835, 466)
	## Where the painting glows (0..1 of the picture), colour, radius (of the picture's width).
	const LIGHTS := [[Vector2(0.915, 0.1), Color("ffd890"), 0.1], [Vector2(0.21, 0.75), Color("8a6aff"), 0.06]]
	static var disc: Texture2D
	var kind := ""
	var t := 0.0
	var calm := false
	var pic: Texture2D = null

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
		calm = d is Dictionary and bool(d.get("reduce", false))   # ✨ Effects: Reduced -> one still picture
		if disc == null:
			var g := GradientTexture2D.new()
			g.gradient = Gradient.new()
			g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
			g.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			g.fill = GradientTexture2D.FILL_RADIAL
			g.fill_from = Vector2(0.5, 0.5)
			g.fill_to = Vector2(0.5, 0.0)
			disc = g
		if kind == "hero_landing" and ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

	func _process(delta: float) -> void:
		if not calm and is_visible_in_tree():
			t += delta
			queue_redraw()

	## The picture whole: under the ← corner in an upright window, on the left in a wide one.
	static func pic_rect(s: Vector2) -> Rect2:
		if s.x > s.y * 1.2:
			var sz := PIC * minf(s.x * 0.64 / PIC.x, (s.y - 124.0) / PIC.y)
			return Rect2(Vector2(s.x * 0.02, (s.y - sz.y) / 2.0 + 24.0), sz)
		var sp := PIC * minf(s.x / PIC.x, s.y * 0.45 / PIC.y)
		return Rect2(Vector2((s.x - sp.x) / 2.0, maxf(150.0, s.y * 0.35 - sp.y / 2.0)), sp)

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(disc, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _glyph(txt: String, c: Vector2, fs: int, col: Color = Color.WHITE) -> void:
		var f := get_theme_default_font()
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, c + Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind.begins_with("hero"):
			draw_rect(Rect2(Vector2.ZERO, s), DEEP)
			_around(s)
			if kind == "hero_landing":
				_painted(s)
		elif kind == "thread":
			_thread(s / 2.0, minf(s.x / 2.6, s.y) * 0.46)
		elif kind.begins_with("door:"):
			var u := minf(s.x, s.y)
			var c := s / 2.0 + Vector2(0, sin(t * 1.6 + float(kind.hash() % 7)) * u * 0.03)
			_glow(c, u * (0.55 + 0.03 * sin(t * 2.0)), Color(ACCENT, 0.35))
			_glyph(kind.trim_prefix("door:"), c, int(u * 0.56))

	func _painted(s: Vector2) -> void:
		if pic == null:
			return
		var r := pic_rect(s)
		draw_texture_rect(pic, r, false)
		for i in LIGHTS.size():   # light on top of the painting, breathing
			var k := 0.5 + 0.5 * sin(t * (1.7 + i * 0.5) + i * 2.0)
			_glow(r.position + LIGHTS[i][0] * r.size, r.size.x * float(LIGHTS[i][2]) * (1.0 + 0.4 * k), Color(LIGHTS[i][1], 0.08 + 0.2 * k))
		# the picture's edges melt into the dark (a thin rim: nothing painted is hidden)
		var n := 8
		var e := r.size.y * 0.03
		for i in n:
			var c := Color(DEEP, 1.0 - float(i) / n)
			var a := e * i / n
			var w := e / n + 1.0
			draw_rect(Rect2(r.position.x, r.position.y - 1.0 + a, r.size.x, w), c)
			draw_rect(Rect2(r.position.x, r.end.y + 1.0 - a - w, r.size.x, w), c)
			if r.size.x < s.x - 2.0:
				draw_rect(Rect2(r.position.x - 1.0 + a, r.position.y, w, r.size.y), c)
				draw_rect(Rect2(r.end.x + 1.0 - a - w, r.position.y, w, r.size.y), c)

	## Dust drifting through the lamp's light, and a viewfinder that hunts for focus.
	func _around(s: Vector2) -> void:
		var m := maxf(s.x, s.y)
		_glow(Vector2(s.x * 0.95, s.y * 0.02), m * 0.55, Color(1.0, 0.65, 0.25, 0.32))
		_glow(Vector2(s.x * 0.05, s.y), m * 0.4, Color(0.7, 0.15, 0.1, 0.25))
		for i in 26:
			var life := fposmod(i * 0.271 + t * (0.02 + 0.008 * (i % 3)), 1.0)
			var p := Vector2(fposmod(i * 0.618 + life * 0.12, 1.0) * s.x, s.y * (life * 1.05 - 0.02) + sin(t * 0.6 + i) * 12.0)
			_glow(p, 3.0 + 2.0 * (i % 3), Color(1.0, 0.85, 0.6, 0.6 * sin(life * PI)))
		var k := 0.5 + 0.5 * sin(t * 0.5)
		_brackets(Rect2(s * 0.04, s * 0.92).grow(-10.0 * k), minf(s.x, s.y) * 0.06, Color(1, 1, 1, 0.12 + 0.12 * k), 3.0)

	func _brackets(r: Rect2, l: float, col: Color, w: float) -> void:
		var pts := PackedVector2Array()
		for c in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [r.end, -1, -1], [Vector2(r.position.x, r.end.y), 1, -1]]:
			pts.append_array([c[0], c[0] + Vector2(l * c[1], 0), c[0], c[0] + Vector2(0, l * c[2])])
		draw_multiline(pts, col, w)

	## A viewfinder over a swatch that runs through the colours.
	func _thread(c: Vector2, r: float) -> void:
		var col := Color.from_hsv(fposmod(t * 0.08, 1.0), 0.75, 1.0)
		var k := 0.5 + 0.5 * sin(t * 2.0)
		_glow(c, r * 1.4, Color(col, 0.35))
		draw_circle(c, r * 0.5, col)
		_brackets(Rect2(c - Vector2(1.25, 0.9) * r, Vector2(2.5, 1.8) * r).grow(-r * 0.12 * k), r * 0.4, Color.WHITE, 4.0)

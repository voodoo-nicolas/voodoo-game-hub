extends RefCounted

## Tarot of Destiny menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24;
## was the painted "list" Landing, landing_styles.gd: 11 framed rows and icons).
## Landing: the owner's two table pictures whole (upright and wide) with his painted title (in Spanish the name is
## text), PLAY, 🏆 and ⚙, mist and gold dust around them. PLAY opens one setup screen: the readings and the
## Collection as pictures. Built on the shared base menu_carousel.gd. Thread motif: three cards turning over.

const Base = preload("res://scripts/games/tarot/menu_carousel.gd")
const ACCENT := Color("e0bf4d")
const TALL_ART := "res://games/tarot/landing_portrait.jpg"
const WIDE_ART := "res://games/tarot/landing_wide.jpg"
const TITLE_ART := "res://games/tarot/landing_title.webp"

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
	var play_btn: Button
	var title_pic: TextureRect = null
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
		var t := title(land, kit.tr("Tarot of Destiny").to_upper())
		if ResourceLoader.exists(TITLE_ART):
			title_pic = TextureRect.new()
			title_pic.texture = load(TITLE_ART)
			title_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			title_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			title_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			land.add_child(title_pic)
			title_pic.visible = kit.tr("Tarot of Destiny") == "Tarot of Destiny"   # painted in English
			t.visible = not title_pic.visible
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
		return kit._solo + [{"text": "📖 Collection", "sub": "The cards you have turned", "card": true, "action": kit.cfg.more[0][2]}]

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

	## The Collection opens a card over the menu; a reading starts at once.
	func _hunt(i: int) -> void:
		var m: Dictionary = _modes()[i]
		if m.get("card", false):
			m.action.call()
		else:
			kit.start_mode(m)

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var pic := (heroes["landing"] as Art).pic_rect(s)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := minf(s.y * 0.75, s.y - 266.0)   # below the wooden box of the upright picture, 🏆 ⚙ under it
		if wide:   # the picture on the left, the menu beside it
			var x0 := pic.end.x
			colw = minf(s.x - x0 - 56.0, 420.0)
			cx = x0 + (s.x - x0 - colw) / 2.0
			y0 = s.y * 0.44
		var kw: Control = land.get_node("Keyword")
		kw.position = Vector2(cx, (y0 if wide else pic.position.y) - 110.0)
		kw.size = Vector2(colw, 100)
		if not wide:   # on the dark top of the upright picture, under the ← and the Skull Mode badge
			kw.position.y = 126.0
		Base.fit(kw, 80, colw)
		if title_pic:
			title_pic.size = Vector2(colw, colw * 190.0 / 736.0)
			title_pic.position = Vector2(cx, y0 - title_pic.size.y - 24.0 if wide else 118.0)
		play_btn.custom_minimum_size.y = 132.0 if wide else 110.0
		play_btn.size = Vector2(colw, play_btn.custom_minimum_size.y)
		play_btn.position = Vector2(cx, y0)
		new_btn.size = Vector2(colw * 0.7, 96)
		new_btn.position = Vector2(cx + colw * 0.15, y0 + 144.0)
		var iy := y0 + 144.0 + 96.0 + 10.0
		if not wide:
			iy = s.y - 150.0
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
	const DEEP := Color("0b0918")
	## Flames and the crystal ball (0..1 of the picture), colour, radius (of the picture's width).
	const TALL_LIGHTS := [[Vector2(0.175, 0.30), Color("ffb050"), 0.13], [Vector2(0.83, 0.31), Color("9fb4ff"), 0.16]]
	const WIDE_LIGHTS := [[Vector2(0.19, 0.15), Color("ffb050"), 0.08], [Vector2(0.257, 0.255), Color("ffb050"), 0.07], [Vector2(0.212, 0.35), Color("ffb050"), 0.06], [Vector2(0.80, 0.28), Color("ffb050"), 0.08]]
	static var disc: Texture2D
	var kind := ""
	var t := 0.0
	var calm := false
	var tall: Texture2D = null
	var wide_pic: Texture2D = null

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
		if kind == "hero_landing":
			if ResourceLoader.exists(TALL_ART):
				tall = load(TALL_ART) as Texture2D
			if ResourceLoader.exists(WIDE_ART):
				wide_pic = load(WIDE_ART) as Texture2D

	func _process(delta: float) -> void:
		if not calm and is_visible_in_tree():
			t += delta
			queue_redraw()

	func _pic(s: Vector2) -> Texture2D:
		return wide_pic if s.x > s.y * 1.2 and wide_pic != null else tall

	## The picture whole: almost the full screen in an upright window, on the left in a wide one.
	func pic_rect(s: Vector2) -> Rect2:
		var p := _pic(s)
		var ps: Vector2 = p.get_size() if p != null else Vector2(720, 1280)
		if s.x > s.y * 1.2:
			var sz := ps * minf(s.x * 0.64 / ps.x, (s.y - 124.0) / ps.y)
			return Rect2(Vector2(s.x * 0.02, (s.y - sz.y) / 2.0 + 24.0), sz)
		var sp := ps * minf(s.x / ps.x, s.y / ps.y)
		return Rect2((s - sp) / 2.0, sp)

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
		var pic := _pic(s)
		var lights: Array = WIDE_LIGHTS if pic == wide_pic and pic != tall else TALL_LIGHTS
		if pic == null:
			return
		var r := pic_rect(s)
		draw_texture_rect(pic, r, false)
		for i in lights.size():   # light on top of the painting, breathing
			var k := 0.5 + 0.5 * sin(t * (1.7 + i * 0.5) + i * 2.0)
			_glow(r.position + lights[i][0] * r.size, r.size.x * float(lights[i][2]) * (1.0 + 0.4 * k), Color(lights[i][1], 0.08 + 0.2 * k))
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

	## Violet mist and gold dust.
	func _around(s: Vector2) -> void:
		var m := maxf(s.x, s.y)
		for i in 7:
			var x := fposmod(i * 0.381966 + t * (0.007 + 0.002 * (i % 3)), 1.3) - 0.15
			_glow(Vector2(x * s.x, s.y * (0.15 + 0.8 * fposmod(i * 0.618, 1.0))), m * 0.26, Color(0.4, 0.28, 0.75, 0.2))
		for i in 26:
			var life := fposmod(i * 0.271 + t * (0.02 + 0.008 * (i % 3)), 1.0)
			var p := Vector2(fposmod(i * 0.618, 1.0) * s.x + sin(t * 0.6 + i) * 14.0, s.y * (1.03 - life))
			_glow(p, 3.0 + 2.0 * (i % 3), Color(ACCENT, 0.7 * sin(life * PI)))

	## Three cards turning over one after the other.
	func _thread(c: Vector2, r: float) -> void:
		_glow(c, r * 1.6, Color(0.5, 0.35, 0.95, 0.3))
		for i in 3:
			var turn := cos(clampf(fposmod(t * 0.35 - i * 0.12, 1.0) * 4.0, 0.0, 1.0) * TAU)
			var up := turn < 0.0
			draw_set_transform(c + Vector2((i - 1) * r * 0.95, 0), 0.0, Vector2(maxf(absf(turn), 0.04), 1.0))
			var q := Rect2(-r * 0.4, -r * 0.62, r * 0.8, r * 1.24)
			draw_rect(q, Color("f3e6c8") if up else Color("2c1a5e"))
			draw_rect(q, ACCENT, false, 3.0)
			_glyph(["🌙", "⭐", "☀️"][i] if up else "✦", Vector2.ZERO, int(r * 0.5), Color.WHITE if up else ACCENT)
		draw_set_transform(Vector2.ZERO)

extends RefCounted

## Fastest Finger menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24).
## Landing: the owner's picture whole, never cropped (its painted title is the title), PLAY, 🏆 and ⚙, with
## slow blue show rays around it. PLAY opens one setup screen: players and the challenge, then START.
## Built on the shared base menu_carousel.gd. Thread motif: the red buzzer.

const Base = preload("res://scripts/games/fastest_finger/menu_carousel.gd")
const ACCENT := Color("ffd23c")
const LANDING_ART := "res://games/fastest_finger/landing_bg.jpg"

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
	var pick := 0   # the chosen number of players (index into _modes)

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
		var t := title(land, kit.tr("Fastest Finger").to_upper())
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
		var go := go_button("Start", _go)
		st.add_child(go)
		var last := str(kit._prefs.get("last", ""))
		for i in _modes().size():   # the number of players used last time
			if str(kit._mode_key(_modes()[i])) == last:
				pick = i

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
		return kit._solo + kit._multi

	func _fill_rows() -> void:
		for c in rows.get_children():
			rows.remove_child(c)
			c.queue_free()
		rows.add_child(kit.section("Players"))
		var names: Array = []
		for m in _modes():
			var digits := str(m.text).to_int()   # "👥 3 Players" -> 3, "🧑 Play alone" -> 0
			names.append(str(maxi(1, digits)))
		rows.add_child(kit.choice_row(names, pick, func(i): pick = i))
		if kit.cfg.has("extra"):
			kit.cfg.extra.call(rows)
		call_deferred("_layout")

	func _go() -> void:
		kit.start_mode(_modes()[pick])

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
		var used := rows.get_combined_minimum_size().y
		var go: Control = st.get_node("Start")
		var gw := minf(w, 620.0)
		th.visible = top + used + 160.0 <= s.y   # a low window: the rows and Start need its height
		if not th.visible:
			top = th.position.y
			rows.position.y = top
		go.size = Vector2(gw, 120)
		go.position = Vector2((s.x - gw) / 2.0, minf(maxf(top + used + 40.0, s.y * 0.66), s.y - 140.0))


## The menu pictures: the owner's painting on the Landing, the rest drawn in code.
## kind: hero_landing, hero_setup, thread.
class Art extends Control:
	const DEEP := Color("0a1a5c")
	const PIC := Vector2(1536, 1024)
	## Where the painting glows (0..1 of the picture), colour, radius (of the picture's width).
	const LIGHTS := [[Vector2(0.5, 0.8), Color("ffe03c"), 0.12], [Vector2(0.5, 0.02), Color("6ad8ff"), 0.12]]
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

	## The show's rays turning behind the picture.
	func _around(s: Vector2) -> void:
		var c := Vector2(s.x * 0.5, s.y * 0.42)
		var far := s.length()
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in 12:
			var a := TAU * i / 12.0 + t * 0.05
			pts.append_array([c, c + Vector2.from_angle(a) * far, c + Vector2.from_angle(a + TAU / 24.0) * far])
			cols.append_array([Color(0.2, 0.55, 1.0, 0.5), Color(0.2, 0.55, 1.0, 0.1), Color(0.2, 0.55, 1.0, 0.1)])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(range(36)), pts, cols)
		_glow(c, maxf(s.x, s.y) * 0.4, Color(0.4, 0.75, 1.0, 0.3))

	## The red buzzer, pressed now and then with a flash.
	func _thread(c: Vector2, r: float) -> void:
		var hit := maxf(0.0, 1.0 - fposmod(t, 2.4) * 2.5)
		if hit > 0.0:
			_glow(c, r * (1.2 + hit), Color(1.0, 0.85, 0.25, 0.7 * hit))
		var o := c + Vector2(0, r * 0.3)
		draw_set_transform(o, 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2(0, r * 0.7), r * 1.25, Color("10183a"))
		draw_arc(Vector2(0, r * 0.7), r * 1.12, 0.0, TAU, 48, Color("39b8ff"), 5.0, true)
		draw_circle(Vector2(0, r * 0.35), r * 0.95, Color("9c1010"))
		draw_circle(Vector2(0, -r * 0.6 * (1.0 - 0.6 * hit)), r * 0.95, Color("ff3324"))
		draw_circle(Vector2(-r * 0.25, -r * 0.8 * (1.0 - 0.6 * hit)), r * 0.35, Color(1, 0.75, 0.7, 0.55))
		draw_set_transform(Vector2.ZERO)

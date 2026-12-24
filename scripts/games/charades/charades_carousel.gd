extends RefCounted

## Charades menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24): one PLAY, 🏆 and
## ⚙ on one screen. The owner's picture whole, never cropped (its painted title is the title): the wide cut sideways
## (the game is played sideways), the tall one in an upright window. Two stage lights sweep behind it.
## Built on the shared base menu_carousel.gd. Thread motif: the phone, tilting.

const Base = preload("res://scripts/games/charades/menu_carousel.gd")
const ACCENT := Color("ffe14d")
const TALL_ART := "res://games/charades/landing_owner.jpg"
const WIDE_ART := "res://media/hub/game_art/charades/hero.webp"   # APK-side: older apps show the tall one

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
	var hero: Control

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
		hero = Art.new("hero")
		add_child(hero)
		move_child(hero, 0)
		hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var land := add_screen("landing", "landing", hero)
		corner(land, "←", kit._on_hub_pressed)
		var t := title(land, kit.tr("Charades").to_upper())
		t.visible = not ResourceLoader.exists(TALL_ART)   # the title is painted into both pictures
		play_btn = go_button("Play", _on_play, 132)
		land.add_child(play_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)

	func on_screen(id: String) -> void:
		super(id)
		hero.visible = id in ["", "landing"]
		play_btn.text = kit.tr("Play").to_upper()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _on_play() -> void:
		kit.start_mode((kit._solo + kit._multi)[0])

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var pic: Rect2 = hero.pic_rect(s)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := minf(s.y * 0.72, s.y - 290.0)   # on the stage floor of the tall picture, 🏆 ⚙ under it
		if wide:   # the picture on the left, the menu beside it
			var x0 := pic.end.x
			colw = minf(s.x - x0 - 56.0, 420.0)
			cx = x0 + (s.x - x0 - colw) / 2.0
			y0 = s.y * 0.44
		var kw: Control = land.get_node("Keyword")
		kw.position = Vector2(cx, y0 - 110.0)
		kw.size = Vector2(colw, 100)
		Base.fit(kw, 80, colw)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		var iy := y0 + 132.0 + 26.0
		if not wide:
			iy = minf(iy, s.y - 150.0)
		land.get_node("Records").position = Vector2(cx + colw / 2.0 - 108.0, iy)
		land.get_node("Options").position = Vector2(cx + colw / 2.0 + 12.0, iy)


## The menu pictures: the owner's painting on the Landing, the rest drawn in code. kind: hero, thread.
class Art extends Control:
	const DEEP := Color("14081f")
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
		if kind == "hero":
			if ResourceLoader.exists(TALL_ART):
				tall = load(TALL_ART) as Texture2D
			if ResourceLoader.exists(WIDE_ART):
				wide_pic = load(WIDE_ART) as Texture2D

	## A soft round light, one small texture.
	static func soft_disc() -> Texture2D:
		if disc == null:
			var g := GradientTexture2D.new()
			g.gradient = Gradient.new()
			g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
			g.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			g.fill = GradientTexture2D.FILL_RADIAL
			g.fill_from = Vector2(0.5, 0.5)
			g.fill_to = Vector2(0.5, 0.0)
			disc = g
		return disc

	func _process(delta: float) -> void:
		if not calm and is_visible_in_tree():
			t += delta
			queue_redraw()

	func _pic(s: Vector2) -> Texture2D:
		return wide_pic if s.x > s.y * 1.2 and wide_pic != null else tall

	## The picture whole: almost the full screen in an upright window, on the left in a wide one.
	func pic_rect(s: Vector2) -> Rect2:
		var p := _pic(s)
		var ps: Vector2 = p.get_size() if p != null else Vector2(768, 1376)
		if s.x > s.y * 1.2:
			var sz := ps * minf(s.x * 0.64 / ps.x, (s.y - 124.0) / ps.y)
			return Rect2(Vector2(maxf(s.x * 0.02, s.x * 0.34 - sz.x / 2.0), (s.y - sz.y) / 2.0 + 24.0), sz)
		var sp := ps * minf(s.x / ps.x, s.y / ps.y)
		return Rect2((s - sp) / 2.0, sp)

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(soft_disc(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind == "thread":
			_phone(s / 2.0, minf(s.x / 2.6, s.y) * 0.46)
			return
		draw_rect(Rect2(Vector2.ZERO, s), DEEP)
		var m := maxf(s.x, s.y)
		_glow(Vector2(s.x * 0.5, s.y * 1.05), m * 0.5, Color(0.85, 0.35, 0.15, 0.35))
		_beams(s)
		_painted()

	## Two stage lights sweeping from the top corners.
	func _beams(s: Vector2) -> void:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var far := s.length()
		for k in 2:
			var o := Vector2(s.x * (0.06 + 0.88 * k), -20.0)
			var a := PI / 2.0 + (0.5 if k == 0 else -0.5) * -1.0 + sin(t * 0.45 + k * 1.8) * 0.35
			var c := Color("b066ff") if k == 0 else ACCENT
			pts.append_array([o, o + Vector2.from_angle(a - 0.13) * far, o + Vector2.from_angle(a + 0.13) * far])
			cols.append_array([Color(c, 0.5), Color(c, 0.0), Color(c, 0.0)])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(range(6)), pts, cols)

	func _painted() -> void:
		var pic := _pic(size)
		if pic == null:
			return
		var r := pic_rect(size)
		draw_texture_rect(pic, r, false)
		for i in 3:   # the stage lamps at the top of both paintings, breathing
			var k := 0.5 + 0.5 * sin(t * (1.6 + i * 0.4) + i * 2.0)
			_glow(r.position + Vector2(0.08 + 0.42 * i, 0.05) * r.size, r.size.x * 0.09 * (1.0 + 0.4 * k), Color(1.0, 0.9, 0.6, 0.08 + 0.18 * k))
		# the picture's edges melt into the dark (nothing painted is hidden)
		var n := 8
		var e := r.size.y * 0.03
		for i in n:
			var c := Color(DEEP, 1.0 - float(i) / n)
			var a := e * i / n
			var w := e / n + 1.0
			draw_rect(Rect2(r.position.x, r.position.y - 1.0 + a, r.size.x, w), c)
			draw_rect(Rect2(r.position.x, r.end.y + 1.0 - a - w, r.size.x, w), c)
			if r.size.x < size.x - 2.0:
				draw_rect(Rect2(r.position.x - 1.0 + a, r.position.y, w, r.size.y), c)
				draw_rect(Rect2(r.end.x + 1.0 - a - w, r.position.y, w, r.size.y), c)

	## The phone on its side, tilting for got it (green) and pass (orange).
	func _phone(c: Vector2, r: float) -> void:
		var tilt := sin(t * 1.4)
		var col := Color("4be36a") if tilt > 0.0 else Color("ff9a3a")
		_glow(c, r * 1.6, Color(col, 0.15 + 0.25 * absf(tilt)))
		draw_set_transform(c, 0.0, Vector2(1.0, 1.0 - 0.45 * absf(tilt)))
		var q := Rect2(-r * 1.2, -r * 0.65, r * 2.4, r * 1.3)
		draw_rect(q, Color("14081f"))
		draw_rect(q, col.lerp(Color.WHITE, 0.3), false, 4.0)
		var f := get_theme_default_font()
		var g := "✓" if tilt > 0.0 else "✗"
		var fs := int(r)
		var w := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(-w / 2.0, fs * 0.36), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		draw_set_transform(Vector2.ZERO)

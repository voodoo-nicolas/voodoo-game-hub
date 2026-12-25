extends RefCounted

## Party Spinner menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24): the
## S9 Bento tile over a drawn wheel became one PLAY, 🏆 and ⚙ on one screen, with the owner's picture whole, never
## cropped (its painted title is the title) and confetti in the mat's four colours falling around it.
## Built on the shared base menu_carousel.gd. Thread motif: the wheel, turning.

const Base = preload("res://scripts/games/party_spinner/menu_carousel.gd")
const ACCENT := Color("ffd23c")
const LANDING_ART := "res://games/party_spinner/landing_bg.jpg"
const FOUR := [Color("ff3b6b"), Color("29a8ff"), Color("ffd23a"), Color("7dff3a")]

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
		var t := title(land, kit.tr("Party Spinner").to_upper())
		t.visible = not ResourceLoader.exists(LANDING_ART)   # the title is painted into the picture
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
		var pic := Art.pic_rect(s)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := maxf(pic.end.y + 36.0, s.y * 0.62)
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
			iy = minf(iy, s.y - 176.0)
		land.get_node("Records").position = Vector2(cx + colw / 2.0 - 108.0, iy)
		land.get_node("Options").position = Vector2(cx + colw / 2.0 + 12.0, iy)


## The menu pictures: the owner's painting on the Landing, the rest drawn in code. kind: hero, thread.
class Art extends Control:
	const DEEP := Color("1a0b36")
	const PIC := Vector2(1248, 832)
	## Lights over the painting (0..1 of the picture): the wheel's pointer, the two spotlights, the sign.
	const LIGHTS := [[Vector2(0.5, 0.14), Color("ffd23a"), 0.05], [Vector2(0.24, 0.62), Color("b48cff"), 0.05],
		[Vector2(0.76, 0.62), Color("8ce0ff"), 0.05], [Vector2(0.5, 0.86), Color("d08cff"), 0.09]]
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
		if kind == "hero" and ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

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

	## The picture whole: under the ← corner in an upright window, on the left in a wide one.
	static func pic_rect(s: Vector2) -> Rect2:
		if s.x > s.y * 1.2:
			var sz := PIC * minf(s.x * 0.64 / PIC.x, (s.y - 124.0) / PIC.y)
			return Rect2(Vector2(s.x * 0.02, (s.y - sz.y) / 2.0 + 24.0), sz)
		var sp := PIC * minf(s.x / PIC.x, s.y * 0.5 / PIC.y)
		return Rect2(Vector2((s.x - sp.x) / 2.0, maxf(130.0, s.y * 0.35 - sp.y / 2.0)), sp)

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(soft_disc(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind == "thread":
			_wheel(s / 2.0, minf(s.x, s.y) * 0.46)
			return
		draw_rect(Rect2(Vector2.ZERO, s), DEEP)
		var m := maxf(s.x, s.y)
		_glow(Vector2(s.x * 0.95, s.y * 0.1), m * 0.4, Color(0.2, 0.45, 1.0, 0.3))
		_glow(Vector2(s.x * 0.8, s.y * 0.95), m * 0.42, Color(1.0, 0.2, 0.6, 0.28))
		_glow(Vector2(s.x * 0.05, s.y * 0.85), m * 0.35, Color(0.55, 0.25, 1.0, 0.3))
		_confetti(s)
		_painted()

	## Paper squares falling and turning, behind the picture and the menu.
	func _confetti(s: Vector2) -> void:
		for i in 60:
			var k := 0.6 + 0.4 * fposmod(i * 0.618, 1.0)
			var y := fposmod(i * 0.2713 + t * 0.045 * k, 1.0) * (s.y + 40.0) - 20.0
			var x := fposmod(i * 0.381966, 1.0) * s.x + sin(t * k + i) * 14.0
			var turn := absf(cos(t * 2.0 * k + i))
			draw_rect(Rect2(x, y, 7.0 * k + 2.0, (12.0 * k) * (0.2 + 0.8 * turn)), Color(FOUR[i % 4], 0.35 + 0.35 * k))

	func _painted() -> void:
		if pic == null:
			return
		var r := pic_rect(size)
		draw_texture_rect(pic, r, false)
		for i in LIGHTS.size():   # light on top of the painting, breathing
			var k := 0.5 + 0.5 * sin(t * (1.7 + i * 0.5) + i * 2.0)
			_glow(r.position + LIGHTS[i][0] * r.size, r.size.x * float(LIGHTS[i][2]) * (1.0 + 0.4 * k), Color(LIGHTS[i][1], 0.1 + 0.22 * k))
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

	## A small wheel in the four colours, turning, under its pointer.
	func _wheel(c: Vector2, r: float) -> void:
		_glow(c, r * 1.5, Color(ACCENT, 0.25))
		for q in 8:
			var a0 := TAU * q / 8.0 + t * 0.6
			var pts := PackedVector2Array([c])
			for k in 5:
				pts.append(c + Vector2.from_angle(a0 + TAU / 8.0 * k / 4.0) * r)
			draw_colored_polygon(pts, Color(FOUR[q % 4], 0.9))
		draw_circle(c, r * 0.2, DEEP)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.72), c + Vector2(-r * 0.16, -r * 1.06), c + Vector2(r * 0.16, -r * 1.06)]), Color.WHITE)

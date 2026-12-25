extends RefCounted

## Blackjack menus on the carousel standard, stock tier (Dec-2026 audit, 2026-12-24): one way to play, so one
## screen: PLAY, 🏆 and ⚙ around the owner's neon table (whole, never cropped). Before: the kit's compact stack.
## Built on the shared base menu_carousel.gd. Thread motif: an ace and a king.

const Base = preload("res://scripts/games/blackjack/menu_carousel.gd")
const ACCENT := Color("ffcf4a")
const VIOLET := Color("c04dff")
const SKY := Color("3cb4ff")
const ART := "res://games/blackjack/landing_owner.jpg"
const TITLE_FONT := "res://games/blackjack/title.ttf"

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

static func thread() -> Control:
	return Art.new("thread")


class Menu extends Base:
	var play_btn: Button
	var chips: Label

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var hero := Art.new("hero")
		add_child(hero)
		move_child(hero, 0)
		hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var land := add_screen("landing", "landing", hero)
		corner(land, "←", kit._on_hub_pressed)
		var t := title(land, kit.tr("Blackjack").to_upper())
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
		chips = kit.label("", 34, Color.WHITE, false, true)
		chips.name = "Chips"
		chips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chips.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		chips.add_theme_constant_override("outline_size", 10)
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		land.add_child(chips)
		play_btn = go_button("Play", _on_play, 112)
		land.add_child(play_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)

	func on_screen(id: String) -> void:
		super(id)
		if g != null and g.has_method("chips_line"):
			chips.text = g.chips_line()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func refresh() -> void:
		on_screen("landing")

	func _on_play() -> void:
		kit.start_mode(kit._solo[0])

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var kw: Control = land.get_node("Keyword")
		var pic := Art.pic_rect(s)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := s.y - 218.0   # under the painted cards; the kit's footer keeps the last strip
		var kh := minf(s.y * 0.11, 120.0)
		if wide:   # the menu beside the picture
			colw = minf(pic.position.x - 96.0, 620.0)
			cx = (pic.position.x - colw) / 2.0
			y0 = s.y * 0.56
			kw.position = Vector2(cx, s.y * 0.27)
		else:      # the title on the dark chair back
			kw.position = Vector2(24.0, s.y * 0.125)
		kw.size = Vector2(colw if wide else s.x - 48.0, kh * 1.35)
		Base.fit(kw, int(kh), kw.size.x)
		chips.size = Vector2(kw.size.x, 48)
		chips.position = Vector2(kw.position.x, kw.position.y + kw.size.y + 4.0)
		play_btn.size = Vector2(colw - 232.0, 112)
		play_btn.position = Vector2(cx + 116.0, y0)
		land.get_node("Records").position = Vector2(cx + 4.0, y0 + 8.0)
		land.get_node("Options").position = Vector2(cx + colw - 100.0, y0 + 8.0)


## The menu pictures. kind: hero (the owner's painting, light moving on top of it), thread (drawn in code).
class Art extends Control:
	const DEEP := Color("07030f")
	const SRC := Vector2(476, 1024)
	static var disc: Texture2D
	var kind := ""
	var t := 0.0
	var calm := false
	var pic: Texture2D = null

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)
		_restart()
		if disc == null:
			var gt := GradientTexture2D.new()
			gt.gradient = Gradient.new()
			gt.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
			gt.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(0.5, 0.0)
			disc = gt
		if kind == "hero" and ResourceLoader.exists(ART):
			pic = load(ART) as Texture2D

	func _restart() -> void:
		t = 0.0
		# ✨ Effects: Reduced -> one still picture
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
		calm = d is Dictionary and bool(d.get("reduce", false))
		queue_redraw()

	func _process(delta: float) -> void:
		if kind == "hero" and not calm and is_visible_in_tree():
			t += delta
			queue_redraw()

	## The picture whole, as big as the window allows; in a wide window right of the menu.
	static func pic_rect(s: Vector2) -> Rect2:
		var sz := SRC * minf(s.x / SRC.x, s.y / SRC.y)
		var x := (s.x - sz.x) / 2.0
		if s.x > s.y * 1.2:
			x = s.x * 0.70 - sz.x / 2.0
		return Rect2(Vector2(x, (s.y - sz.y) / 2.0), sz)

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(disc, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind == "thread":
			_thread(s)
			return
		draw_rect(Rect2(Vector2.ZERO, s), DEEP)
		var r := pic_rect(s)
		_glow(r.get_center(), r.size.y * 0.8, Color(VIOLET, 0.16))
		if pic != null:
			draw_texture_rect(pic, r, false)
		# where the window is wider than the picture its edges melt into the dark
		if r.position.x > 1.0:
			var e := r.size.x * 0.08
			for i in 12:
				var c := Color(DEEP, 1.0 - i / 12.0)
				draw_rect(Rect2(r.position.x - 1.0 + e * i / 12.0, 0, e / 12.0 + 1.0, s.y), c)
				draw_rect(Rect2(r.end.x - e * (i + 1) / 12.0, 0, e / 12.0 + 1.0, s.y), c)
		_light(s, r)

	## Light on top of the painting: the skull's eyes breathe, sparks rise from the table.
	func _light(s: Vector2, r: Rect2) -> void:
		var u := r.size.x
		var a := 0.5 + 0.5 * sin(t * 1.7)
		for x in [0.405, 0.625]:
			_glow(r.position + Vector2(x, 0.448) * r.size, u * (0.07 + 0.02 * a), Color(VIOLET, 0.25 + 0.3 * a))
		_glow(r.position + Vector2(0.515, 0.402) * r.size, u * 0.05, Color(1.0, 0.6, 1.0, 0.15 + 0.25 * a))
		for i in 18:
			var k := fposmod(i * 0.381966 + t * (0.05 + 0.02 * (i % 3)), 1.0)
			var p := Vector2(r.position.x + fposmod(i * 0.618034, 1.0) * u + sin(t + i) * u * 0.02, s.y * (0.66 - 0.5 * k))
			_glow(p, u * 0.012, Color([SKY, VIOLET, ACCENT][i % 3], 0.8 * sin(k * PI)))

	func _thread(s: Vector2) -> void:
		var h := s.y * 0.8
		var w := h * 0.7
		var font := ThemeDB.fallback_font
		for spec in [[-0.2, -w * 0.36, "A", SKY], [0.18, w * 0.36, "K", VIOLET]]:
			draw_set_transform(s / 2.0 + Vector2(spec[1], 0), spec[0], Vector2.ONE)
			var card := Rect2(Vector2(-w, -h) / 2.0, Vector2(w, h))
			draw_rect(card, Color(DEEP, 0.95))
			draw_rect(card, spec[3], false, 3.0)
			var fs := int(h * 0.5)
			draw_string(font, Vector2(-w / 2.0, fs * 0.36), spec[2], HORIZONTAL_ALIGNMENT_CENTER, w, fs, ACCENT)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

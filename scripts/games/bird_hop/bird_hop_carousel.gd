extends RefCounted

## Bird Hop menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24): the slabs
## of S6 became one PLAY (Resume when a flight is saved), 🏆 and ⚙. One way to play, so one screen: the Landing.
## The owner's painting: his tall cut on upright screens, the full picture in wide windows; both whole, never cropped.
## Built on the shared base menu_carousel.gd. Thread motif: a bird between two pairs of pillars.

const Base = preload("res://scripts/games/bird_hop/menu_carousel.gd")
const ACCENT := Color("ffc83c")
const SKY := Color("3cd2ff")
const VIOLET := Color("c04dff")
const TALL_ART := "res://games/bird_hop/landing_owner.jpg"
const WIDE_ART := "res://games/bird_hop/landing_bg.jpg"
const TITLE_FONT := "res://games/bird_hop/title.ttf"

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

	func build_screens() -> void:
		hero = Art.new("hero")
		add_child(hero)
		move_child(hero, 0)
		hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var land := add_screen("landing", "landing", hero)
		corner(land, "←", kit._on_hub_pressed)
		var t := title(land, kit.tr("Bird Hop").to_upper())
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
		t.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.2, 0.95))
		t.add_theme_constant_override("outline_size", 18)
		var room := StyleBoxEmpty.new()   # headroom: this font's accents (PÁJARO) stand above the line and were cut off
		room.content_margin_top = 26
		t.add_theme_stylebox_override("normal", room)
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
		play_btn.text = kit.tr("Resume").to_upper() if _has_save() else kit.tr("Play").to_upper()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			kit.start_mode(kit._solo[0])

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var kw: Control = land.get_node("Keyword")
		var colw := minf(s.x - 96.0, 520.0)
		var cx := (s.x - colw) / 2.0
		var y0 := s.y * 0.665
		var kh := minf(s.y * 0.13, 130.0)
		if wide:   # the painted pipes start at 39% of the picture: the menu takes the part before them
			var pic := Art.pic_rect(s)
			var free := pic.position.x + pic.size.x * 0.385
			colw = minf(free - 48.0, 440.0)
			cx = (free - colw) / 2.0 + 6.0
			y0 = s.y * 0.46
			kw.position = Vector2(cx, s.y * 0.22)
			kw.size = Vector2(colw, kh * 1.3 + 26.0)
		else:
			kw.position = Vector2(24.0, maxf(116.0, s.y * 0.1))
			kw.size = Vector2(s.x - 48.0, kh * 1.3 + 26.0)
		Base.fit(kw, int(kh), kw.size.x)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		var iy := y0 + 132.0 + 26.0
		if not wide:
			iy = clampf(s.y * 0.81, iy, maxf(iy, s.y - 176.0))
		land.get_node("Records").position = Vector2(cx + colw / 2.0 - 108.0, iy)
		land.get_node("Options").position = Vector2(cx + colw / 2.0 + 12.0, iy)


## The menu pictures. kind: hero (the owner's painting, light moving on top of it), thread (drawn in code).
class Art extends Control:
	const DEEP := Color("0b0526")
	const TALL := Vector2(357, 768)
	const WIDE := Vector2(1408, 768)
	## The bird's middle in each picture (0..1): the streaks of light start there.
	const BIRD_TALL := Vector2(0.6, 0.42)
	const BIRD_WIDE := Vector2(0.55, 0.42)
	static var disc: Texture2D
	var kind := ""
	var t := 0.0
	var calm := false
	var tall: Texture2D = null
	var full: Texture2D = null

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)
		_restart()
		if disc == null:
			var g := GradientTexture2D.new()
			g.gradient = Gradient.new()
			g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
			g.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			g.fill = GradientTexture2D.FILL_RADIAL
			g.fill_from = Vector2(0.5, 0.5)
			g.fill_to = Vector2(0.5, 0.0)
			disc = g
		if kind == "hero":
			if ResourceLoader.exists(TALL_ART):
				tall = load(TALL_ART) as Texture2D
			if ResourceLoader.exists(WIDE_ART):
				full = load(WIDE_ART) as Texture2D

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

	## The picture whole, as big as the window allows.
	static func pic_rect(s: Vector2) -> Rect2:
		var src := WIDE if s.x > s.y * 1.2 else TALL
		var sz := src * minf(s.x / src.x, s.y / src.y)
		return Rect2((s - sz) / 2.0, sz)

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
		var wide := s.x > s.y * 1.2
		var r := pic_rect(s)
		var pic: Texture2D = full if wide else tall
		if pic != null:
			draw_texture_rect(pic, r, false)
		_melt(s, r)
		if wide:   # the part before the pipes darkens under the menu
			var fw := r.position.x + r.size.x * 0.44
			for i in 16:
				draw_rect(Rect2(fw * i / 16.0, 0, fw / 16.0 + 1.0, s.y), Color(DEEP, 0.78 * pow(1.0 - i / 16.0, 0.6)))
		else:      # and the foot of the tall picture under PLAY
			for i in 12:
				draw_rect(Rect2(0, s.y * (0.62 + 0.38 * i / 12.0), s.x, s.y * 0.38 / 12.0 + 1.0), Color(DEEP, 0.55 * minf(1.0, i / 6.0)))
		_light(s, r, r.position + (BIRD_WIDE if wide else BIRD_TALL) * r.size)

	## Where the window is wider or taller than the picture, its edge melts into the night.
	func _melt(s: Vector2, r: Rect2) -> void:
		var n := 12
		if r.position.x > 1.0:
			var e := r.size.x * 0.09
			for i in n:
				var c := Color(DEEP, 1.0 - float(i) / n)
				draw_rect(Rect2(r.position.x - 1.0 + e * i / n, 0, e / n + 1.0, s.y), c)
				draw_rect(Rect2(r.end.x - e * (i + 1) / n, 0, e / n + 1.0, s.y), c)
		if r.position.y > 1.0:
			var e := r.size.y * 0.06
			for i in n:
				var c := Color(DEEP, 1.0 - float(i) / n)
				draw_rect(Rect2(0, r.position.y - 1.0 + e * i / n, s.x, e / n + 1.0), c)
				draw_rect(Rect2(0, r.end.y - e * (i + 1) / n, s.x, e / n + 1.0), c)

	## Light on top of the painting: the bird breathes, streaks fly past it, stars twinkle.
	func _light(s: Vector2, r: Rect2, bird: Vector2) -> void:
		var u := minf(s.x, s.y)
		_glow(bird, u * (0.24 + 0.02 * sin(t * 2.2)), Color(ACCENT, 0.1 + 0.05 * sin(t * 2.2)))
		var streaks := PackedVector2Array()
		var cols := PackedColorArray()
		for i in 12:
			var k := fposmod(i * 0.381966 + t * (0.22 + 0.05 * (i % 3)), 1.0)
			var y := bird.y + (fposmod(i * 0.271, 1.0) - 0.4) * u * 0.42 + k * u * 0.1
			var x := bird.x - u * 0.12 - k * u * 0.75
			var l := u * (0.03 + 0.05 * k)
			streaks.append_array([Vector2(x, y), Vector2(x + l, y - l * 0.3)])
			cols.append(Color([SKY, ACCENT, VIOLET][i % 3], 0.75 * sin(k * PI)))
		draw_multiline_colors(streaks, cols, maxf(2.0, u * 0.004))
		for i in 14:
			var p := Vector2(fposmod(i * 0.618034, 1.0) * s.x, r.position.y + r.size.y * (0.04 + 0.4 * fposmod(i * 0.271, 1.0)))
			var a := pow(0.5 + 0.5 * sin(t * (1.1 + 0.3 * (i % 4)) + i * 1.7), 3.0)
			_glow(p, u * (0.006 + 0.008 * a), Color(1, 1, 1, 0.65 * a))

	func _thread(s: Vector2) -> void:
		var u := minf(s.x / 8.0, s.y / 2.4)
		var c := s / 2.0
		for side in [-1.0, 1.0]:
			var x: float = c.x + side * 2.3 * u - 0.22 * u
			var gap: float = -0.12 * side * u
			for r in [Rect2(x, c.y - 1.15 * u, 0.44 * u, 0.62 * u + gap), Rect2(x, c.y + 0.5 * u + gap, 0.44 * u, 0.65 * u - gap)]:
				draw_rect(r.grow(u * 0.05), Color(SKY if side < 0 else VIOLET, 0.25), false, 3.0)
				draw_rect(r, SKY if side < 0 else VIOLET, false, 2.0)
		for i in 5:
			draw_circle(c + Vector2(-1.5 + i * 0.25, 0.22 * sin(i * 0.9)) * u, u * 0.03 * (i + 1) * 0.6, Color(ACCENT, 0.15 * (i + 1)))
		draw_circle(c, u * 0.3, Color(ACCENT, 0.25))
		draw_circle(c, u * 0.21, ACCENT)
		draw_circle(c + Vector2(0.08, -0.06) * u, u * 0.05, DEEP)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0.18, -0.03) * u, c + Vector2(0.4, 0.05) * u, c + Vector2(0.17, 0.11) * u]), Color("ff4f9a"))
		draw_polyline(PackedVector2Array([c + Vector2(-0.02, 0.05) * u, c + Vector2(-0.3, -0.2) * u, c + Vector2(-0.16, 0.12) * u]), SKY, 2.5)

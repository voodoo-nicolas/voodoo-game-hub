extends RefCounted

## Road Hopper menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24): the
## stickers of S11 became one PLAY (Resume when a game is saved), 🏆 and ⚙ on one screen over the owner's picture,
## whole, never cropped. In a wide window the river and the road run on past the picture's edges (drawn in code).
## Built on the shared base menu_carousel.gd. Thread motif: the frog between two lily pads.

const Base = preload("res://scripts/games/frog_crossing/menu_carousel.gd")
const ACCENT := Color("a6e22e")
const GREEN := Color("4cd964")
const YELLOW := Color("ffe14a")
const TITLE_FONT := "res://games/frog_crossing/title.ttf"
const LANDING_ART := "res://games/frog_crossing/landing_bg.jpg"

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
		var t := title(land, kit.tr("Road Hopper").to_upper())
		t.add_theme_constant_override("outline_size", 18)
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
		var room := StyleBoxEmpty.new()   # headroom for accents (Bird Hop's lesson)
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
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		var kh := minf(s.y * 0.13, 130.0)
		if wide:   # the menu beside the picture
			var free := Art.pic_rect(s).position.x
			var colw := minf(free - 72.0, 560.0)
			var cx := (free - colw) / 2.0
			kw.position = Vector2(cx, s.y * 0.17)
			kw.size = Vector2(colw, kh * 1.3 + 26.0)
			Base.fit(kw, int(kh), colw)
			var pw := minf(colw, 440.0)
			play_btn.size = Vector2(pw, 132)
			play_btn.position = Vector2((free - pw) / 2.0, s.y * 0.44)
			rec.position = Vector2(free / 2.0 - 108.0, s.y * 0.44 + 158.0)
			opt.position = Vector2(free / 2.0 + 12.0, s.y * 0.44 + 158.0)
			return
		kw.position = Vector2(24.0, maxf(112.0, s.y * 0.085))
		kw.size = Vector2(s.x - 48.0, kh * 1.3 + 26.0)
		Base.fit(kw, int(kh), kw.size.x)
		# PLAY on the river; 🏆 and ⚙ in the grass, one on each side of the painted frog
		var r := Art.pic_rect(s)
		var w := minf(s.x - 120.0, 520.0)
		play_btn.size = Vector2(w, 132)
		play_btn.position = Vector2((s.x - w) / 2.0, r.position.y + r.size.y * 0.385)
		var y := minf(r.position.y + r.size.y * 0.83, s.y - 200.0)
		rec.position = Vector2(s.x * 0.5 - r.size.x * 0.36 - 48.0, y)
		opt.position = Vector2(s.x * 0.5 + r.size.x * 0.36 - 48.0, y)


## The menu pictures. kind: hero (the owner's painting, light moving on top of it, the world going on beside it),
## thread (drawn in code).
class Art extends Control:
	const NIGHT := Color("0a1433")
	const PIC := Vector2(992, 1586)
	## Bands of the painting (0..1 of its height): sky to 0.21, water to 0.53, kerb to 0.56, road to 0.79, grass.
	const BANDS := [[0.0, 0.17, Color("0d1c4a")], [0.17, 0.215, Color("173016")], [0.215, 0.53, Color("0b2c63")], [0.53, 0.565, Color("22381a")], [0.565, 0.79, Color("1c1f2a")], [0.79, 1.0, Color("16300f")]]
	const MOON := Vector2(0.717, 0.06)
	const LAMPS := [Vector2(0.075, 0.6), Vector2(0.34, 0.6), Vector2(0.76, 0.605), Vector2(0.98, 0.605), Vector2(0.6, 0.69), Vector2(0.83, 0.685), Vector2(0.27, 0.715)]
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
			var g := GradientTexture2D.new()
			g.gradient = Gradient.new()
			g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
			g.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			g.fill = GradientTexture2D.FILL_RADIAL
			g.fill_from = Vector2(0.5, 0.5)
			g.fill_to = Vector2(0.5, 0.0)
			disc = g
		if kind == "hero" and ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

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

	## The picture whole: at the bottom of an upright window (a taller phone shows more night sky above it), on the
	## right in a wide one.
	static func pic_rect(s: Vector2) -> Rect2:
		var sz := PIC * minf(s.x / PIC.x, s.y / PIC.y)
		if s.x > s.y * 1.2:
			return Rect2(Vector2(s.x - sz.x - (s.x - sz.x) * 0.16, 0.0), sz)
		return Rect2(Vector2((s.x - sz.x) / 2.0, s.y - sz.y), sz)

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(disc, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind == "thread":
			_thread(s)
			return
		draw_rect(Rect2(Vector2.ZERO, s), NIGHT)
		var r := pic_rect(s)
		if r.position.x > 1.0:
			_beside(s, r)
		elif r.position.y > 1.0:
			for i in 40:
				var p := Vector2(fposmod(i * 0.381966, 1.0) * s.x, fposmod(i * 0.2713, 1.0) * r.position.y)
				draw_rect(Rect2(p, Vector2.ONE * (2 + i % 2)), Color(0.85, 0.9, 1.0, 0.35 + 0.3 * sin(t * 2.0 + i)))
		if pic != null:
			draw_texture_rect(pic, r, false)
		_melt(s, r)
		_light(s, r)

	## The world past the picture's edges: the same bands, logs drifting on the river, cars driving by.
	func _beside(s: Vector2, r: Rect2) -> void:
		for b in BANDS:
			draw_rect(Rect2(0, r.position.y + r.size.y * b[0], s.x, r.size.y * (b[1] - b[0]) + 1.0), b[2])
		var h := r.size.y
		for i in 30:
			var p := Vector2(fposmod(i * 0.381966, 1.0) * s.x, fposmod(i * 0.2713, 1.0) * h * 0.15)
			draw_rect(Rect2(p, Vector2.ONE * 2.0), Color(0.85, 0.9, 1.0, 0.35 + 0.3 * sin(t * 2.0 + i)))
		for i in 26:   # moonlight on the water
			var x := fposmod(fposmod(i * 0.381966, 1.0) * s.x + t * 14.0 * (1 + i % 3), s.x)
			draw_rect(Rect2(x, r.position.y + h * (0.235 + 0.285 * fposmod(i * 0.2713, 1.0)), h * 0.045, 2.0), Color(0.6, 0.8, 1.0, 0.22))
		for i in 4:   # logs
			var l := h * (0.2 if i % 2 else 0.27)
			var x := fposmod(i * 0.37 * s.x + t * h * 0.03 * (1.0 if i % 2 else -1.0), s.x + l) - l
			var log := Rect2(x, h * (0.255 + 0.07 * i), l, h * 0.034)
			draw_rect(Rect2(log.position + Vector2(0, log.size.y * 0.8), Vector2(l, log.size.y * 0.5)), Color(0, 0, 0.05, 0.35))
			draw_rect(log, Color("5b3418"))
			draw_rect(Rect2(log.position, Vector2(l, log.size.y * 0.3)), Color("8a5630"))
			draw_rect(Rect2(log.end - Vector2(h * 0.014, log.size.y), Vector2(h * 0.014, log.size.y)), Color("b98a55"))
		for i in 24:   # the line between the lanes
			draw_rect(Rect2(s.x * i / 24.0, h * 0.675, s.x / 48.0, 3.0), Color(1, 1, 1, 0.4))
		for i in 4:   # cars: two each way
			var right := i % 2 == 1
			var l := h * 0.13
			var dir := 1.0 if right else -1.0
			var x := fposmod(i * 0.29 * s.x + dir * t * h * (0.1 + 0.02 * i), s.x + l * 3.0) - l * 1.5
			var y := h * (0.735 if right else 0.625)
			var col: Color = [Color("b3261e"), Color("2456b8"), Color("d99a16"), Color("4f6b2a")][i]
			var front := x + dir * l * 0.5
			_glow(Vector2(front + dir * l * 0.35, y + l * 0.12), l * 0.5, Color(1.0, 0.85, 0.45, 0.35))
			draw_rect(Rect2(x - l * 0.5, y - l * 0.06, l, l * 0.22), col)
			draw_rect(Rect2(x - l * 0.25, y - l * 0.22, l * 0.5, l * 0.17), col.darkened(0.25))
			draw_rect(Rect2(x - l * 0.2, y - l * 0.19, l * 0.4, l * 0.12), Color(0.5, 0.7, 0.9, 0.7))
			for wx in [-0.3, 0.3]:
				_glow(Vector2(x + wx * l, y + l * 0.17), l * 0.15, Color(0, 0, 0, 1))
			_glow(Vector2(front, y + l * 0.03), l * 0.1, Color(1, 0.95, 0.7))
			_glow(Vector2(x - dir * l * 0.5, y + l * 0.03), l * 0.09, Color(1, 0.15, 0.1))
		draw_rect(Rect2(0, 0, r.position.x, s.y), Color(0.01, 0.02, 0.06, 0.34))   # a step darker than the painting: the menu reads

	## Where the window is bigger than the picture its edge melts away (a narrow strip: nothing painted is hidden).
	func _melt(s: Vector2, r: Rect2) -> void:
		var n := 10
		if r.position.x > 1.0:
			var e := r.size.x * 0.035
			for b in BANDS:
				var y: float = r.position.y + r.size.y * float(b[0])
				var bh: float = r.size.y * float(b[1] - b[0]) + 1.0
				for i in n:
					var c := Color((b[2] as Color).darkened(0.34), 1.0 - float(i) / n)
					draw_rect(Rect2(r.position.x - 1.0 + e * i / n, y, e / n + 1.0, bh), c)
					draw_rect(Rect2(r.end.x - e * (i + 1) / n, y, e / n + 1.0, bh), Color(b[2], c.a))
		elif r.position.y > 1.0:
			var e := r.size.y * 0.05
			for i in n:
				draw_rect(Rect2(0, r.position.y - 1.0 + e * i / n, s.x, e / n + 1.0), Color(NIGHT, 1.0 - float(i) / n))

	## Light on top of the painting: the moon breathes, headlights flicker, the water glitters, fireflies in the grass.
	func _light(_s: Vector2, r: Rect2) -> void:
		var u := r.size.x
		_glow(r.position + MOON * r.size, u * (0.17 + 0.02 * sin(t * 1.1)), Color(1.0, 0.95, 0.75, 0.22 + 0.07 * sin(t * 1.1)))
		for i in LAMPS.size():
			_glow(r.position + LAMPS[i] * r.size, u * 0.05, Color(1.0, 0.6, 0.25, 0.22 + 0.14 * sin(t * 3.0 + i * 1.9)))
		for i in 12:
			var a := pow(0.5 + 0.5 * sin(t * (1.3 + 0.2 * (i % 4)) + i * 1.7), 3.0)
			var p := Vector2(0.35 + 0.5 * fposmod(i * 0.381966, 1.0), 0.23 + 0.12 * fposmod(i * 0.271, 1.0))
			_glow(r.position + p * r.size, u * (0.006 + 0.01 * a), Color(0.8, 0.92, 1.0, 0.8 * a))
		for i in 10:
			var k := t * (0.25 + 0.05 * (i % 3)) + i * 2.4
			var p := Vector2(fposmod(i * 0.618034, 1.0) + 0.04 * sin(k), 0.82 + 0.14 * fposmod(i * 0.37, 1.0) + 0.02 * cos(k * 1.3))
			var a := maxf(0.0, sin(k * 1.7))
			_glow(r.position + p * r.size, u * 0.022, Color(0.75, 1.0, 0.35, 0.55 * a))
			_glow(r.position + p * r.size, u * 0.007, Color(0.95, 1.0, 0.7, a))

	func _thread(s: Vector2) -> void:
		var u := minf(s.x / 7.0, s.y / 2.2)
		var c := s / 2.0
		for side in [-1.0, 1.0]:
			draw_circle(c + Vector2(side * 2.2, 0.45) * u, u * 0.42, Color(GREEN, 0.35))
			draw_circle(c + Vector2(side * 2.2 - 0.12, 0.35) * u, u * 0.1, Color("ff9ac0"))
		for i in 5:
			draw_circle(c + Vector2(-1.6 + i * 0.26, 0.2 - 0.42 * sin((i + 1) * 0.42)) * u, u * 0.045, Color(YELLOW, 0.2 + 0.14 * i))
		var f := c + Vector2(0, -0.15) * u
		for x in [-1.0, 1.0]:
			draw_circle(f + Vector2(x * 0.38, 0.28) * u, u * 0.14, GREEN.darkened(0.25))
		draw_circle(f, u * 0.4, GREEN)
		for x in [-1.0, 1.0]:
			draw_circle(f + Vector2(x * 0.18, -0.35) * u, u * 0.14, Color.WHITE)
			draw_circle(f + Vector2(x * 0.18, -0.38) * u, u * 0.07, Color.BLACK)

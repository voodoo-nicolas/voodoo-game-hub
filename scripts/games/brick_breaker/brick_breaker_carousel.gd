extends RefCounted

## Brick Breaker menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24): the
## pills of S9 Marquee became one PLAY (Resume when a game is saved, else the last mode played), MODES, 🏆 and ⚙.
## Screens: Landing (the owner's picture, whole, never cropped; its painted title is the title) -> MODES (Classic /
## Reloaded, each with its picture and one short line).
## Built on the shared base menu_carousel.gd. Thread motif: a ball leaving a gap in a row of bricks.

const Base = preload("res://scripts/games/brick_breaker/menu_carousel.gd")
const ACCENT := Color("ff9a2e")
const RED := Color("ff4a3a")
const BLUE := Color("3aa8ff")
const LIME := Color("4be36a")
const GOLD := Color("ffd23c")
const LANDING_ART := "res://games/brick_breaker/landing_bg.jpg"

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
	var heroes := {}
	var doors: Array = []

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		var t := title(land, kit.tr("Brick Breaker").to_upper())
		t.visible = not ResourceLoader.exists(LANDING_ART)   # the title is painted into the picture
		play_btn = go_button("Play", _on_play, 132)
		land.add_child(play_btn)
		var modes := pill(kit.tr("Modes").to_upper(), ACCENT, 34, 96, false)
		modes.name = "Modes"
		kit.role(modes, "primary")
		modes.pressed.connect(kit.go_screen.bind("modes"))
		unbox(modes, ACCENT.lerp(Color.WHITE, 0.4))
		land.add_child(modes)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		var ms := add_screen("modes", "modes", _hero("modes"))
		corner(ms, "←", kit.back_screen)
		title(ms, kit.tr("Modes").to_upper())
		_mode_door(ms, 0, "Classic", "Three lives, level after level", "classic")
		_mode_door(ms, 1, "Reloaded", "Power-ups, multi-ball, explosions. Wild!", "reloaded")

	## A mode as its picture, its name and one line; no frame (§19f).
	func _mode_door(parent: Control, i: int, word: String, line: String, art: String) -> void:
		var b := pill("", ACCENT, 30, 120, false)
		b.name = "Mode_" + art
		kit.role(b, "choice")
		b.pressed.connect(_start.bind(i))
		unbox(b, Color.WHITE)
		b.button_down.connect(_door_held.bind(b, true))
		b.button_up.connect(_door_held.bind(b, false))
		var a := Art.new(art)
		a.name = "Pic"
		b.add_child(a)
		var w: Label = kit.label(kit.tr(word).to_upper(), 44, Color.WHITE, false, true)
		w.name = "Word"
		var l: Label = kit.label(kit.tr(line), 26, Color(0.85, 0.88, 1.0), true)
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
		if id == "landing" or id == "":
			play_btn.text = kit.tr("Resume").to_upper() if _has_save() else kit.tr("Play").to_upper()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	## PLAY = the saved game, else a new one in the last mode played.
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			_start(1 if g.last_reloaded else 0)

	func _start(i: int) -> void:
		kit.start_mode(kit._solo[i])

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var pic := Art.pic_rect(s)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := maxf(pic.end.y + 24.0, s.y * 0.6)
		if wide:   # the picture on the left, the menu beside it
			var x0 := pic.end.x
			colw = minf(s.x - x0 - 56.0, 420.0)
			cx = x0 + (s.x - x0 - colw) / 2.0
			y0 = s.y * 0.32
		var kw: Control = land.get_node("Keyword")
		kw.position = Vector2(cx, y0 - 110.0)
		kw.size = Vector2(colw, 100)
		Base.fit(kw, 80, colw)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		var m: Control = land.get_node("Modes")
		m.size = Vector2(colw * 0.7, 96)
		m.position = Vector2(cx + colw * 0.15, y0 + 146.0)
		var iy := y0 + 146.0 + 96.0 + 14.0
		if not wide:
			iy = maxf(iy, s.y - 176.0)
		land.get_node("Records").position = Vector2(cx + colw / 2.0 - 108.0, iy)
		land.get_node("Options").position = Vector2(cx + colw / 2.0 + 12.0, iy)
		_layout_modes(s, wide)

	func _layout_modes(s: Vector2, wide: bool) -> void:
		var ms: Control = screens["modes"]
		var kw: Control = ms.get_node("Keyword")
		var th: Control = ms.get_node("Thread")
		th.position.y = kw.position.y + kw.size.y + 6.0
		th.size.y = s.y * 0.07
		var top := th.position.y + th.size.y + 14.0
		var room := s.y * 0.95 - top
		var n := doors.size()
		var dw := minf((s.x - 80.0) / n, 520.0) if wide else minf(s.x - 48.0, 640.0)
		var dh := room if wide else room / n
		var fs := 50
		for i in n:
			var d: Button = doors[i]
			var pic: Control = d.get_node("Pic")
			var w: Label = d.get_node("Word")
			var l: Label = d.get_node("Line")
			d.custom_minimum_size = Vector2.ZERO
			d.size = Vector2(dw, dh - 12.0)
			d.position = Vector2(s.x / 2.0 + (i - n / 2.0) * dw, top) if wide else Vector2((s.x - dw) / 2.0, top + i * dh)
			pic.position = Vector2(20, 0)
			pic.size = Vector2(dw - 40.0, d.size.y - 146.0)
			w.position = Vector2(8, d.size.y - 142.0)
			w.size = Vector2(dw - 16.0, 62)
			l.position = Vector2(8, d.size.y - 80.0)
			l.size = Vector2(dw - 16.0, 72)
			var font := w.get_theme_font("font")
			while fs > 16 and font.get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w.size.x - 8.0:
				fs -= 1
		for d in doors:   # one size for both names
			(d.get_node("Word") as Label).add_theme_font_size_override("font_size", fs)


## The menu pictures: the owner's painting on the Landing, the rest drawn in code (rects, lines and one soft disc).
## kind: thread, hero_landing, hero_modes, classic / reloaded (doors).
class Art extends Control:
	const DEEP := Color("040a26")
	const PIC := Vector2(1264, 848)
	const COLS := [RED, GOLD, LIME, BLUE]
	## Where the painting glows (0..1 of the picture): the two bursts and the paddle.
	const LIGHTS := [[Vector2(0.645, 0.415), Color("ffb03a")], [Vector2(0.325, 0.78), Color("ff8a2a")], [Vector2(0.35, 0.42), Color("5ad0ff")]]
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
		if kind == "hero_landing" and ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

	func _restart() -> void:
		t = 0.0
		# ✨ Effects: Reduced -> one still picture
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
		calm = d is Dictionary and bool(d.get("reduce", false))
		queue_redraw()

	func _process(delta: float) -> void:
		if not calm and kind != "thread" and is_visible_in_tree():
			t += delta
			queue_redraw()

	## The picture whole: under the ← corner in an upright window, on the left in a wide one.
	static func pic_rect(s: Vector2) -> Rect2:
		if s.x > s.y * 1.2:
			var sz := PIC * minf(s.x * 0.64 / PIC.x, (s.y - 130.0) / PIC.y)
			return Rect2(Vector2(s.x * 0.02, (s.y - sz.y) / 2.0 + 24.0), sz)
		var sp := PIC * minf(s.x / PIC.x, s.y * 0.45 / PIC.y)
		return Rect2(Vector2((s.x - sp.x) / 2.0, maxf(130.0, s.y * 0.35 - sp.y / 2.0)), sp)

	func _brick(r: Rect2, col: Color, a: float = 1.0) -> void:
		draw_rect(r, Color(col.darkened(0.45), a))
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.3)), Color(col.lightened(0.15), a))
		draw_rect(r, Color(col, a), false, maxf(1.5, r.size.y * 0.1))

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(disc, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _ball(c: Vector2, r: float, col: Color) -> void:
		_glow(c, r * 3.0, Color(col, 0.7))
		draw_circle(c, r, col.lerp(Color.WHITE, 0.75))

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"hero_landing":
				draw_rect(Rect2(Vector2.ZERO, s), DEEP)
				_painted(s)
				_embers(s, 26)
			"hero_modes":
				draw_rect(Rect2(Vector2.ZERO, s), DEEP)
				_embers(s, 14)
			"thread":
				var u := minf(s.x / 9.0, s.y / 2.4)
				var o := Vector2(s.x / 2.0 - 3.5 * u, s.y / 2.0 - u * 0.9)
				for i in 7:
					if i != 4:
						_brick(Rect2(o + Vector2(i * u + 2, 0), Vector2(u - 4, u * 0.5)), COLS[i % 4])
				for i in 4:
					_glow(o + Vector2(4.05 + i * 0.16, 1.55 - i * 0.3) * u, u * (0.12 + 0.05 * i), Color(ACCENT, 0.3 + 0.15 * i))
				_ball(o + Vector2(4.75, 0.2) * u, u * 0.17, ACCENT)
			_:
				_door(s)

	func _painted(s: Vector2) -> void:
		if pic == null:
			return
		var r := pic_rect(s)
		draw_texture_rect(pic, r, false)
		# light on top of the painting: the bursts breathe
		for i in LIGHTS.size():
			var k := 0.5 + 0.5 * sin(t * (2.1 + i * 0.7) + i * 2.0)
			_glow(r.position + LIGHTS[i][0] * r.size, r.size.x * (0.07 + 0.03 * k), Color(LIGHTS[i][1], 0.1 + 0.2 * k))
		# the picture's edges melt into the dark (24 px at most: nothing painted is hidden)
		var n := 8
		var e := r.size.y * 0.035
		for i in n:
			var c := Color(DEEP, 1.0 - float(i) / n)
			var a := e * i / n
			var w := e / n + 1.0
			draw_rect(Rect2(r.position.x, r.position.y - 1.0 + a, r.size.x, w), c)
			draw_rect(Rect2(r.position.x, r.end.y + 1.0 - a - w, r.size.x, w), c)
			if r.size.x < s.x - 2.0:
				draw_rect(Rect2(r.position.x - 1.0 + a, r.position.y, w, r.size.y), c)
				draw_rect(Rect2(r.end.x + 1.0 - a - w, r.position.y, w, r.size.y), c)

	## Sparks drifting up, orange on the left, blue on the right, as in the painting.
	func _embers(s: Vector2, n: int) -> void:
		for i in n:
			var x := fposmod(i * 0.381966, 1.0)
			var life := fposmod(i * 0.271 + t * (0.05 + 0.02 * (i % 4)), 1.0)
			var p := Vector2(x * s.x + sin(t * 0.8 + i) * 14.0, s.y * (1.02 - life))
			var col := ACCENT if x < 0.5 else BLUE
			_glow(p, minf(s.x, s.y) * (0.006 + 0.004 * (i % 3)), Color(col, 0.75 * sin(life * PI)))

	## A triangle wave 0..1..0.
	static func tri(x: float) -> float:
		return 1.0 - absf(fposmod(x, 2.0) - 1.0)

	func _door(s: Vector2) -> void:
		var re := kind == "reloaded"
		var u := minf(s.x / 8.0, s.y / 4.7)
		var o := Vector2(s.x / 2.0 - 4.0 * u, s.y / 2.0 - 2.35 * u)
		var boom := o + Vector2(5.0, 1.0) * u
		var pulse := fposmod(t * 0.6, 1.0)
		for row in 4:
			for x in 8:
				var c := o + Vector2(x + 0.5, row * 0.5 + 0.25) * u
				if re:
					var d := c - boom
					if d.length() < u * 1.15:
						continue   # the hole
					if d.length() < u * 2.0:   # thrown outwards
						c += d.normalized() * u * 0.12 * (1.0 + sin(t * 3.0))
				elif [Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 2)].has(Vector2i(x, row)):
					continue
				_brick(Rect2(c - Vector2(0.46, 0.21) * u, Vector2(0.92, 0.42) * u), COLS[(row + (x if re else 0)) % 4])
		var py := o.y + 4.45 * u
		if not re:
			var bx := lerpf(1.4, 6.6, tri(t * 0.37 + 0.55))
			var by := lerpf(4.22, 2.2, tri(t * 0.9 + 0.5))
			_ball(o + Vector2(bx, by) * u, u * 0.16, BLUE)
			_paddle(Vector2(o.x + bx * u, py), u, Color("38f0ff"))
			return
		_glow(boom, u * (1.1 + 0.5 * pulse), Color("ffb03a"))
		_glow(boom, u * 0.6, Color(1, 1, 1, 0.9))
		var rays := PackedVector2Array()
		for i in 14:
			var dir := Vector2.from_angle(i * TAU / 14.0 + 0.2 * (i % 3))
			rays.append_array([boom + dir * u * (0.5 + pulse), boom + dir * u * (0.8 + pulse * 1.5)])
		draw_multiline(rays, Color(GOLD, 1.0 - pulse), 3.0)
		for i in 3:
			_ball(o + Vector2(lerpf(0.8, 7.2, tri(t * (0.3 + 0.07 * i) + i * 0.63 + 0.3)), lerpf(4.2, 2.3, tri(t * 0.8 + i * 0.45))) * u, u * 0.14, ACCENT)
		var cy := lerpf(2.2, 3.9, fposmod(t * 0.35 + 0.4, 1.0))   # a falling power-up
		var cap := Rect2(o + Vector2(1.3, cy) * u, Vector2(1.0, 0.45) * u)
		draw_rect(cap, Color("0b3a1a"))
		draw_rect(cap, Color("3aff6a"), false, 2.5)
		var m := cap.get_center()
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -0.13) * u, m + Vector2(0.15, 0.1) * u, m + Vector2(-0.15, 0.1) * u]), Color("3aff6a"))
		_paddle(Vector2(o.x + lerpf(2.6, 5.4, tri(t * 0.3)) * u, py), u, Color("ff5ad2"))

	func _paddle(c: Vector2, u: float, col: Color) -> void:
		var r := Rect2(c - Vector2(0.85, 0.12) * u, Vector2(1.7, 0.24) * u)
		draw_rect(r.grow(u * 0.1), Color(col, 0.2))
		draw_rect(r, col)

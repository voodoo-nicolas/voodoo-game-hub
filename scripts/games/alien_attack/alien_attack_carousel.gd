extends RefCounted

## Alien Attack menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24): the
## text list of S1 Corner Ghost became one PLAY (Resume when a game is saved), 🏆 and ⚙ on one screen: the owner's
## picture whole, never cropped (its painted title is the title), rows of invaders marching beside or below it.
## Built on the shared base menu_carousel.gd. Thread motif: an invader over the cannon's shot.

const Base = preload("res://scripts/games/alien_attack/menu_carousel.gd")
const ACCENT := Color("9cff3a")
const CYAN := Color("35e6ff")
const VIOLET := Color("c03cff")
const LANDING_ART := "res://games/alien_attack/landing_bg.jpg"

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

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		var t := title(land, kit.tr("Alien Attack").to_upper())
		t.visible = not ResourceLoader.exists(LANDING_ART)   # the title is painted into the picture
		play_btn = go_button("Play", _on_play, 132)
		land.add_child(play_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)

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

	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			kit.start_mode(kit._solo[0])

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


## The menu pictures: the owner's painting on the Landing, the rest drawn in code (rects, lines and one soft disc).
## kind: thread, hero_landing.
class Art extends Control:
	const DEEP := Color("070214")
	const PIC := Vector2(1448, 1086)
	## Lights over the painting (0..1 of the picture): the two saucers' beams, the ship's three flames.
	const LIGHTS := [[Vector2(0.133, 0.18), Color("6bff3a"), 0.05], [Vector2(0.934, 0.30), Color("6bff3a"), 0.035],
		[Vector2(0.448, 0.95), Color("39b8ff"), 0.035], [Vector2(0.502, 0.95), Color("39b8ff"), 0.045], [Vector2(0.556, 0.95), Color("39b8ff"), 0.035]]
	const SPRITES := [
		["..#..#..", "...##...", "..####..", ".##.##.#", "########", "#.#..#.#"],
		["..#..#..", "#..##..#", "#.####.#", "###.##.#", ".######.", ".#....#."],
	]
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
		if kind == "hero_landing" and ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

	## A soft round light, one small texture (the game draws with it too).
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
			var sz := PIC * minf(s.x * 0.62 / PIC.x, (s.y - 124.0) / PIC.y)
			return Rect2(Vector2(s.x * 0.02, (s.y - sz.y) / 2.0 + 24.0), sz)
		var sp := PIC * minf(s.x / PIC.x, s.y * 0.5 / PIC.y)
		return Rect2(Vector2((s.x - sp.x) / 2.0, maxf(130.0, s.y * 0.35 - sp.y / 2.0)), sp)

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(soft_disc(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	## One pixel invader, u = its width; two frames that step in time.
	func _invader(c: Vector2, u: float, col: Color, frame: int) -> void:
		var px := u / 8.0
		var o := c - Vector2(4, 3) * px
		for y in 6:
			var line: String = SPRITES[frame][y]
			for x in 8:
				if line[x] == "#":
					draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px + 0.5, px + 0.5)), col)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"hero_landing":
				draw_rect(Rect2(Vector2.ZERO, s), DEEP)
				_sky(s)
				_painted(s)
				_march(s)
			"thread":
				var u := minf(s.x / 5.0, s.y / 1.6)
				var c := s / 2.0
				for i in 3:
					_glow(c + Vector2(i - 1, -0.2) * u * 1.5, u * 0.9, Color([VIOLET, ACCENT, CYAN][i], 0.3))
					_invader(c + Vector2(i - 1, -0.2) * u * 1.5, u, [VIOLET, ACCENT, CYAN][i], i % 2)
				draw_rect(Rect2(c + Vector2(-0.04, 0.35) * u, Vector2(0.08, 0.4) * u), CYAN)

	## Night with violet and blue clouds and stars drifting down.
	func _sky(s: Vector2) -> void:
		var m := maxf(s.x, s.y)
		_glow(Vector2(s.x * 0.9, s.y * 0.25), m * 0.35, Color(0.15, 0.3, 1.0, 0.22))
		_glow(Vector2(s.x * 0.75, s.y * 0.95), m * 0.4, Color(0.75, 0.15, 1.0, 0.25))
		_glow(Vector2(s.x * 0.1, s.y * 0.8), m * 0.3, Color(0.9, 0.15, 0.7, 0.16))
		for i in 70:
			var k := i % 3
			var p := Vector2(fposmod(i * 0.381966, 1.0) * s.x, fposmod(i * 0.2713 + t * (0.006 + 0.006 * k), 1.0) * s.y)
			draw_rect(Rect2(p, Vector2.ONE * (1.5 + k)), Color(0.85, 0.9, 1.0, (0.3 + 0.2 * k) * (0.75 + 0.25 * sin(t * 2.0 + i))))

	## Invaders in the free room: two rows above PLAY in a wide window (clear of the skull badge), one under the buttons upright. They march as
	## in the game: step, step, and a shot climbs towards them.
	func _march(s: Vector2) -> void:
		var r := pic_rect(s)
		var wide := s.x > s.y * 1.2
		var area := Rect2(r.end.x + 40.0, s.y * 0.2, s.x - r.end.x - 80.0, s.y * 0.2) if wide else Rect2(40, s.y * 0.875, s.x - 80.0, s.y * 0.06)
		var u := minf(minf(area.size.x / 8.6, area.size.y / (2.3 if wide else 1.0)), 62.0)
		var step := int(t * 2.0)
		var sway := (absf(fposmod(step * 0.25, 4.0) - 2.0) - 1.0) * u * 0.6
		for row in (2 if wide else 1):
			for i in 5:
				var c := Vector2(area.get_center().x + (i - 2) * u * 1.45 + sway, area.position.y + u * (0.5 + row * 1.15))
				var col: Color = [VIOLET, ACCENT][row]
				_glow(c, u * 0.95, Color(col, 0.22))
				_invader(c, u, Color(col, 0.95 if wide else 0.7), step % 2)

	func _painted(s: Vector2) -> void:
		if pic == null:
			return
		var r := pic_rect(s)
		draw_texture_rect(pic, r, false)
		# light on top of the painting: beams and flames breathe
		for i in LIGHTS.size():
			var k := 0.5 + 0.5 * sin(t * (2.1 + i * 0.7) + i * 2.0)
			_glow(r.position + LIGHTS[i][0] * r.size, r.size.x * float(LIGHTS[i][2]) * (1.0 + 0.4 * k), Color(LIGHTS[i][1], 0.15 + 0.25 * k))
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

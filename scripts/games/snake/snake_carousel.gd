extends RefCounted

## Snake menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-23): the
## nine small text rows of S9 Cinema became one PLAY (Resume when a round is saved), MODES, 🏆 and ⚙.
## Screens: Landing (the owner's picture, whole, never cropped) -> MODES (Solo / Computer / 2 Players / Online).
## Built on the shared base menu_carousel.gd. Thread motif: a little snake gliding to its food.

const Base = preload("res://scripts/games/snake/menu_carousel.gd")
const ACCENT := Color("8cff3a")
const PINK := Color("ff3ec8")
const BLUE := Color("3ee0ff")
const GLOW := Color("ffb347")
const LANDING_ART := "res://games/snake/landing_bg.jpg"
const TITLE_FONT := "res://games/snake/title.ttf"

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
	var online_door: Button
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		_titled(title(land, kit.tr("Snake").to_upper()))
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
		# MODES: who you play, four doors in two rows
		var ms := add_screen("modes", "modes", _hero("modes"))
		corner(ms, "←", kit.back_screen)
		title(ms, kit.tr("Modes").to_upper())
		var row := door_row(ms)
		door(row, kit.tr("Solo").to_upper(), Art.new("solo"), _start.bind(kit._solo, "Solo"))
		door(row, kit.tr("Computer").to_upper(), Art.new("cpu"), _start.bind(kit._solo, "Computer"))
		var row2 := door_row(ms)
		row2.name = "Doors2"
		door(row2, kit.tr("2 PLAYERS"), Art.new("two"), _start.bind(kit._multi, "2 Players"))
		online_door = door(row2, kit.tr("🌐 Online").trim_prefix("🌐 ").to_upper(), Art.new("net"), _start.bind(kit._multi, "Online"))
		online_door.visible = not _mode(kit._multi, "Online").is_empty()

	func _titled(l: Label) -> void:
		if ResourceLoader.exists(TITLE_FONT):
			l.add_theme_font_override("font", load(TITLE_FONT))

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

	## PLAY = the saved round, else a solo round.
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			_start(kit._solo, "Solo")

	## The cfg "modes" entry whose (English) text holds `word`.
	func _mode(list: Array, word: String) -> Dictionary:
		for m in list:
			if word in str(m.get("text", "")):
				return m
		return {}

	func _start(list: Array, word: String) -> void:
		var m := _mode(list, word)
		if not m.is_empty():
			kit.start_mode(m)

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		if wide:   # the painted snake lies on the left: the menu goes on the empty right half
			colw = minf(s.x * 0.4, 440.0)
			cx = s.x * 0.72 - colw / 2.0
		var kw: Control = land.get_node("Keyword")
		var kh := minf(s.y * 0.13, 150.0)
		var y0 := s.y * (0.42 if wide else 0.6)
		if wide:
			kw.position = Vector2(cx, s.y * 0.16)
			kw.size = Vector2(colw, kh * 1.3)
		else:
			kw.position = Vector2(24.0, Art.pic_rect(s).end.y + 8.0)
			kw.size = Vector2(s.x - 48.0, kh * 1.3)
		Base.fit(kw, int(kh), kw.size.x)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		var m: Control = land.get_node("Modes")
		m.size = Vector2(colw * 0.7, 96)
		m.position = Vector2(cx + colw * 0.15, y0 + 146.0)
		var iy := y0 + 146.0 + 96.0 + 14.0
		if not wide:
			iy = maxf(iy, s.y - 170.0)
		land.get_node("Records").position = Vector2(cx + colw / 2.0 - 108.0, iy)
		land.get_node("Options").position = Vector2(cx + colw / 2.0 + 12.0, iy)
		var ms: Control = screens["modes"]
		var a: Control = ms.get_node("Doors")
		var b: Control = ms.get_node("Doors2")
		var th: Control = ms.get_node("Thread")
		th.position.y = maxf(th.position.y, ms.get_node("Keyword").position.y + ms.get_node("Keyword").size.y + 6.0)
		if wide:   # all four side by side
			var w := minf((s.x - 80.0) / 2.0, 520.0)
			a.size = Vector2(w, s.y * 0.4)
			b.size = a.size
			a.position = Vector2(s.x / 2.0 - w - 7.0, s.y * 0.34)
			b.position = Vector2(s.x / 2.0 + 7.0, s.y * 0.34)
		else:
			var dw := minf(s.x - 48.0, 620.0)
			a.size = Vector2(dw, s.y * 0.27)
			b.size = a.size
			a.position = Vector2((s.x - dw) / 2.0, s.y * 0.27)
			b.position = Vector2((s.x - dw) / 2.0, s.y * 0.58)
		for r in [a, b]:
			for d in r.get_children():
				d.custom_minimum_size.y = r.size.y


## The menu pictures: the owner's painting on the Landing, the rest drawn in code.
## kind: thread, hero_landing, hero_modes, solo / cpu / two / net (doors).
class Art extends Control:
	const DEEP := Color("03130d")
	const PIC := Vector2(1280, 787)
	const GREEN := Color("4dd966")
	const SKY := Color("4d99ff")
	var kind := ""
	var t := 0.0
	var pic: Texture2D = null

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)
		if kind == "hero_landing" and ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

	func _restart() -> void:
		t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if kind != "hero_modes" and is_visible_in_tree() and t < 1.5:
			t += delta
			queue_redraw()

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	## The picture whole: across the top of an upright window, full height and centred in a wide one.
	static func pic_rect(s: Vector2) -> Rect2:
		var sz := PIC * minf(s.x / PIC.x, s.y / PIC.y)
		return Rect2(Vector2((s.x - sz.x) / 2.0, 0.0), sz)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"hero_landing":
				_painted(s)
			"hero_modes":
				draw_rect(Rect2(Vector2.ZERO, s), DEEP)
				_grid(s)
			"thread":
				var k := _ease(t / 0.8)
				var u := minf(s.x / 9.0, s.y / 4.0)
				var o := Vector2(s.x / 2.0 - u * 3.5 - s.x * 0.2 * (1.0 - k), s.y / 2.0)
				_snake([o, o + Vector2(u * 2, 0), o + Vector2(u * 2, -u), o + Vector2(u * 5, -u)], GREEN, u * 0.6)
				_food(Vector2(s.x / 2.0 + u * 3.3, s.y / 2.0 - u), u * 0.32)
			_:
				_door(s)

	func _grid(s: Vector2) -> void:
		var step := 64.0
		var pts := PackedVector2Array()
		var x := step
		while x < s.x:
			pts.append_array([Vector2(x, 0), Vector2(x, s.y)])
			x += step
		var y := step
		while y < s.y:
			pts.append_array([Vector2(0, y), Vector2(s.x, y)])
			y += step
		draw_multiline(pts, Color(GREEN, 0.07), 1.0)

	func _painted(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), DEEP)
		_grid(s)
		if pic == null:
			return
		var r := pic_rect(s)
		draw_texture_rect(pic, r, false)
		var n := 14
		if r.end.y < s.y - 4.0:   # upright: the lower edge fades into the grid's dark green
			var fh := r.size.y * 0.16
			for i in n:
				draw_rect(Rect2(0, r.end.y - fh + fh * i / n, s.x, fh / n + 1.0), Color(DEEP, float(i + 1) / n))
		if r.size.x < s.x - 4.0:   # wide: both sides fade
			var fw := r.size.x * 0.06
			for i in n:
				var a := float(i + 1) / n
				draw_rect(Rect2(r.position.x + fw - fw * (i + 1) / n, 0, fw / n + 1.0, s.y), Color(DEEP, a))
				draw_rect(Rect2(r.end.x - fw + fw * i / n, 0, fw / n + 1.0, s.y), Color(DEEP, a))

	func _food(c: Vector2, r: float) -> void:
		draw_circle(c, r * 2.0, Color(GLOW, 0.18))
		draw_circle(c, r, GLOW)

	## A rounded snake along `pts` (tail first), eyes looking the way it goes.
	func _snake(pts: Array, col: Color, w: float) -> void:
		var p := PackedVector2Array(pts)
		draw_polyline(p, Color(col, 0.22), w * 1.9)
		draw_polyline(p, col, w)
		for i in p.size() - 1:
			draw_circle(p[i], w / 2.0, col)
		var head := p[p.size() - 1]
		var d := (head - p[p.size() - 2]).normalized()
		var side := Vector2(-d.y, d.x)
		draw_circle(head, w * 0.72, col.lightened(0.3))
		for k in [-1.0, 1.0]:
			var e: Vector2 = head + d * w * 0.2 + side * k * w * 0.32
			draw_circle(e, w * 0.17, Color.WHITE)
			draw_circle(e + d * w * 0.06, w * 0.09, Color.BLACK)

	func _door(s: Vector2) -> void:
		var k := _ease(t / 0.6)
		var c := s / 2.0
		var u := minf(s.x, s.y) / 7.0
		var w := u * 0.75
		match kind:
			"solo":
				_snake([c + Vector2(-3 * u, 1.5 * u), c + Vector2(-u, 1.5 * u), c + Vector2(-u, 0), c + Vector2((-0.8 + 1.8 * k) * u, 0)], GREEN, w)
				_food(c + Vector2(2.4 * u, 0), u * 0.42)
			"cpu":   # the blue one is a machine: an aerial on its head
				var h := c + Vector2((1.0 - 1.2 * k) * u, -1.2 * u)
				_snake([c + Vector2(-3 * u, 1.6 * u), c + Vector2((-1.0 + 1.6 * k) * u, 1.6 * u)], GREEN, w)
				_snake([c + Vector2(3 * u, 0.4 * u), c + Vector2(3 * u, -1.2 * u), h], SKY, w)
				draw_line(h + Vector2(0, -w * 0.6), h + Vector2(0, -w * 1.6), SKY.lightened(0.3), 3.0)
				draw_circle(h + Vector2(0, -w * 1.7), w * 0.2, PINK)
			"two":
				_snake([c + Vector2(-1.4 * u, 2.6 * u), c + Vector2(-1.4 * u, (1.4 - 1.6 * k) * u)], GREEN, w)
				_snake([c + Vector2(1.4 * u, -2.6 * u), c + Vector2(1.4 * u, (-1.4 + 1.6 * k) * u)], SKY, w)
			"net":
				var r := 2.0 * u
				var col := Color(BLUE, 0.85)
				draw_arc(c, r, 0, TAU, 40, col, 3.0)
				for q in [0.45, 0.0]:
					var e := PackedVector2Array()
					for i in 33:
						var a := TAU * i / 32.0
						e.append(c + Vector2(cos(a) * r * q, sin(a) * r))
					draw_polyline(e, col, 2.0)
				draw_line(c - Vector2(r, 0), c + Vector2(r, 0), col, 2.0)
				_snake([c + Vector2(-3 * u, 1.2 * u), c + Vector2(-3 * u, 2.5 * u), c + Vector2((-1.0 + 2.6 * k) * u, 2.5 * u)], GREEN, w * 0.8)

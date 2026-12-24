extends RefCounted

## Block Drop menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24): the
## boxes of S10 Bento became one PLAY (Resume when a game is saved), MODES, 🏆 and ⚙.
## Screens: Landing (the owner's picture, whole, never cropped) -> MODES (Classic / Reloaded / Colour Mix, each with
## its picture and one short line; the board size underneath).
## Built on the shared base menu_carousel.gd. Thread motif: a piece dropping into its gap.

const Base = preload("res://scripts/games/block_drop/menu_carousel.gd")
const ACCENT := Color("ffd23c")
const PINK := Color("ff2bd6")
const CYAN := Color("29e6ff")
const LIME := Color("7dff3a")
const AMBER := Color("ffae2b")
const VIOLET := Color("9b4dff")
const LANDING_ART := "res://games/block_drop/landing_bg.jpg"
const TITLE_FONT := "res://games/block_drop/title.ttf"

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
		var t := title(land, kit.tr("Block Drop").to_upper())
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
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
		# MODES: three pictures, one short line each
		var ms := add_screen("modes", "modes", _hero("modes"))
		corner(ms, "←", kit.back_screen)
		title(ms, kit.tr("Modes").to_upper())
		_mode_door(ms, "Classic", "Classic", "Fill whole rows", "classic")
		_mode_door(ms, "Reloaded", "Reloaded", "Blocks turn to sand", "sand")
		_mode_door(ms, "Colour Mix", "COLOUR MIX", "Blue and yellow make green", "mix")
		var bl: Label = kit.label(kit.tr("Board"), 26, ACCENT.lerp(Color.WHITE, 0.4), false)
		bl.name = "BoardLabel"
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ms.add_child(bl)
		var row: HBoxContainer = kit.choice_row(g.BOARDS.map(func(b): return b[0]), g.board_size, g._pick_board)
		row.name = "Board"
		ms.add_child(row)

	## A mode as its picture, its name and one line; no frame (§19f).
	func _mode_door(parent: Control, mode: String, word: String, line: String, art: String) -> void:
		var b := pill("", ACCENT, 30, 120, false)
		b.name = "Mode_" + art
		kit.role(b, "choice")
		b.pressed.connect(_start.bind(mode))
		unbox(b, Color.WHITE)
		b.button_down.connect(_door_held.bind(b, true))
		b.button_up.connect(_door_held.bind(b, false))
		var a := Art.new(art)
		a.name = "Pic"
		b.add_child(a)
		var w: Label = kit.label(kit.tr(word).to_upper(), 44, Color.WHITE, false, true)
		w.name = "Word"
		var l: Label = kit.label(kit.tr(line), 26, Color(0.8, 0.85, 1.0), true)
		l.name = "Line"
		for x in [w, l]:
			x.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

	## PLAY = the saved game, else a Classic one.
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			_start("Classic")

	## Starts the cfg "modes" entry whose (English) text holds `word`.
	func _start(word: String) -> void:
		for m in kit._solo:
			if word in str(m.get("text", "")):
				kit.start_mode(m)
				return

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var pic := Art.pic_rect(s)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := s.y * 0.61
		var kh := minf(s.y * 0.13, 130.0)
		var kw: Control = land.get_node("Keyword")
		if wide:   # the painted stack stands right of the middle: the menu takes the left third
			var free := pic.position.x + pic.size.x * 0.335
			colw = minf(free - 48.0, 440.0)
			cx = (free - colw) / 2.0 + 8.0
			y0 = s.y * 0.42
			kw.position = Vector2(cx, s.y * 0.2)
			kw.size = Vector2(colw, kh * 1.3)
		else:      # title, picture, PLAY from the top down
			kw.position = Vector2(24.0, pic.position.y - kh * 1.3)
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
		_layout_modes(s, wide)

	func _layout_modes(s: Vector2, wide: bool) -> void:
		var ms: Control = screens["modes"]
		var kw: Control = ms.get_node("Keyword")
		var th: Control = ms.get_node("Thread")
		th.position.y = kw.position.y + kw.size.y + 6.0
		th.size.y = s.y * 0.09
		var board: Control = ms.get_node("Board")
		var bl: Control = ms.get_node("BoardLabel")
		var bw := minf(s.x - 48.0, 560.0)
		var bh := maxf(80.0, board.get_combined_minimum_size().y)
		board.size = Vector2(bw, bh)
		board.position = Vector2((s.x - bw) / 2.0, s.y - bh - s.y * 0.04)
		bl.size = Vector2(bw, 40)
		bl.position = Vector2(board.position.x, board.position.y - 44.0)
		var top := th.position.y + th.size.y + 10.0
		var room := bl.position.y - 10.0 - top
		var n := doors.size()
		var dw := minf((s.x - 80.0) / n, 400.0) if wide else minf(s.x - 48.0, 640.0)
		var fs := 44
		for i in n:
			var d: Button = doors[i]
			var pic: Control = d.get_node("Pic")
			var w: Label = d.get_node("Word")
			var l: Label = d.get_node("Line")
			d.custom_minimum_size = Vector2.ZERO
			if wide:   # three side by side: picture on top
				d.size = Vector2(dw, room)
				d.position = Vector2(s.x / 2.0 + (i - n / 2.0) * dw, top)
				pic.position = Vector2(20, 0)
				pic.size = Vector2(dw - 40.0, room - 130.0)
				w.position = Vector2(8, room - 126.0)
				l.position = Vector2(8, room - 70.0)
				w.size = Vector2(dw - 16.0, 56)
				l.size = Vector2(dw - 16.0, 66)
			else:      # three rows: picture on the left
				d.size = Vector2(dw, room / n)
				d.position = Vector2((s.x - dw) / 2.0, top + i * room / n)
				var pw := dw * 0.38
				pic.position = Vector2(0, 8)
				pic.size = Vector2(pw, room / n - 16.0)
				w.position = Vector2(pw + 20.0, room / n * 0.5 - 62.0)
				l.position = Vector2(pw + 20.0, room / n * 0.5)
				w.size = Vector2(dw - pw - 20.0, 58)
				l.size = Vector2(dw - pw - 20.0, 70)
			for x in [w, l]:
				x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if wide else HORIZONTAL_ALIGNMENT_LEFT
			var font := w.get_theme_font("font")
			while fs > 16 and font.get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w.size.x - 8.0:
				fs -= 1
		for d in doors:   # one size for the three names
			(d.get_node("Word") as Label).add_theme_font_size_override("font_size", fs)


## The menu pictures: the owner's painting on the Landing, the rest drawn in code (rects only, cheap).
## kind: thread, hero_landing, hero_modes, classic / sand / mix (doors).
class Art extends Control:
	const DEEP := Color("070318")
	const PIC := Vector2(1408, 768)
	const COLS := [PINK, LIME, AMBER, CYAN, VIOLET]
	const SHAPES := [[Vector2(0, 0), Vector2(0, 1), Vector2(0, 2), Vector2(1, 2)], [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)],
		[Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(2, 1)], [Vector2(0, 0), Vector2(0, 1), Vector2(0, 2), Vector2(0, 3)]]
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

	func _restart() -> void:
		t = 0.0
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
		calm = d is Dictionary and bool(d.get("reduce", false))
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var hero := kind.begins_with("hero")
		if (hero and not _calm()) or (not hero and t < 1.5):
			t += delta
			queue_redraw()

	## ✨ Effects: Reduced -> the falling pieces stand still.
	func _calm() -> bool:
		return calm

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	## The picture whole: under the title in an upright window, against the right edge in a wide one.
	static func pic_rect(s: Vector2) -> Rect2:
		var sz := PIC * minf(s.x / PIC.x, s.y / PIC.y)
		if s.x > s.y * 1.2:
			return Rect2(Vector2(s.x - sz.x, (s.y - sz.y) / 2.0), sz)
		return Rect2(Vector2((s.x - sz.x) / 2.0, s.y * 0.59 - sz.y), sz)

	func _cell(r: Rect2, col: Color, a: float = 1.0) -> void:
		r = r.grow(-r.size.x * 0.07)
		draw_rect(r, Color(col, 0.2 * a))
		draw_rect(r, Color(col, a), false, maxf(2.0, r.size.x * 0.09))
		draw_rect(r.grow(r.size.x * 0.07), Color(col, 0.2 * a), false, maxf(2.0, r.size.x * 0.1))

	func _piece(shape: int, at: Vector2, k: float, col: Color, a: float = 1.0) -> void:
		for c in SHAPES[shape]:
			_cell(Rect2(at + c * k, Vector2(k, k)), col, a)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"hero_landing", "hero_modes":
				draw_rect(Rect2(Vector2.ZERO, s), DEEP)
				_rain(s, 0.17 if kind == "hero_landing" else 0.1)
				if kind == "hero_landing":
					_painted(s)
			"thread":
				var u := minf(s.x / 7.0, s.y / 3.0)
				var o := Vector2(s.x / 2.0 - 2.5 * u, s.y - 2.0 * u)
				for x in [0, 1, 3, 4]:
					_cell(Rect2(o + Vector2(x, 1) * u, Vector2(u, u)), COLS[x])
				_cell(Rect2(o + Vector2(2, -1.0 + 2.0 * _ease(t / 0.8)) * u, Vector2(u, u)), COLS[2])
			_:
				_door(s)

	## Faint pieces falling behind everything.
	func _rain(s: Vector2, a: float) -> void:
		var k := minf(s.x, s.y) * 0.045
		for i in 9:
			var span := s.y + k * 5.0
			var y := fposmod(span * (i * 0.37) + t * (26.0 + 7.0 * (i % 4)), span) - k * 4.0
			_piece(i % 4, Vector2(s.x * fposmod(0.06 + i * 0.29, 0.94), y), k, COLS[i % 5], a)

	func _painted(s: Vector2) -> void:
		if pic == null:
			return
		var r := pic_rect(s)
		var n := 16
		draw_texture_rect(pic, r, false)
		if s.x > s.y * 1.2:   # wide: the left third darkens under the menu, the picture's own edge melts away
			var fw := r.size.x * 0.4
			for i in n:
				draw_rect(Rect2(r.position.x + fw * i / n, 0, fw / n + 1.0, s.y), Color(DEEP, 0.85 * pow(1.0 - float(i) / n, 0.7)))
			var ew := r.size.x * 0.06
			if r.position.x > 4.0:
				for i in n:
					draw_rect(Rect2(r.position.x - 1.0 + ew * i / n, 0, ew / n + 1.0, s.y), Color(DEEP, 1.0 - float(i) / n))
		else:                 # upright: the top and bottom edges melt into the dark
			var fh := r.size.y * 0.1
			for i in n:
				var a := 1.0 - float(i) / n
				draw_rect(Rect2(0, r.position.y - 1.0 + fh * i / n, s.x, fh / n + 1.0), Color(DEEP, a))
				draw_rect(Rect2(0, r.end.y + 1.0 - fh * (i + 1) / n, s.x, fh / n + 1.0), Color(DEEP, a))

	## A slope of coloured grains: columns of small squares, `h` cells high.
	func _sand(o: Vector2, q: float, heights: Array, pick: Callable) -> void:
		for x in heights.size():
			for y in int(heights[x]):
				var c: Color = pick.call(x, y)
				draw_rect(Rect2(o + Vector2(x * q, -(y + 1) * q), Vector2(q, q)), c.darkened(0.22 * float((x * 7 + y * 13) % 5) / 4.0))

	func _door(s: Vector2) -> void:
		var k := _ease(t / 0.7)
		var u := minf(s.x / 7.0, s.y / 6.0)
		var o := Vector2(s.x / 2.0 - 3.0 * u, s.y / 2.0 + 2.8 * u)   # bottom left of the pile
		match kind:
			"classic":   # one gap left in the row: the long piece is on its way
				for c in [[0, 1, 0], [1, 1, 0], [2, 1, 3], [4, 1, 4], [5, 1, 4], [0, 2, 0], [1, 2, 1], [2, 2, 1], [4, 2, 4], [5, 2, 2], [1, 3, 1]]:
					_cell(Rect2(o + Vector2(c[0], -c[1]) * u, Vector2(u, u)), COLS[c[2]])
				_piece(3, o + Vector2(3, -5.6 + 1.6 * k) * u, u, AMBER)
			"sand":      # the piece's lower half has already crumbled
				var q := u / 4.0
				var hs: Array = []
				for x in 24:
					hs.append(int(4 + 6.0 * k * exp(-pow((x - 14) / 5.0, 2.0)) + 2.0 * sin(x * 0.5)))
				_sand(o, q, hs, func(x, y): return AMBER if y > 3 + int(2.0 * sin(x * 0.5)) else (CYAN if x < 11 else PINK))
				_piece(1, o + Vector2(2.5, -5.4 + 0.5 * k) * u, u, AMBER)
				for i in 14:
					draw_rect(Rect2(o + Vector2(2.7 + 0.13 * i, -3.0 + 0.28 * ((i * 5) % 4)) * u, Vector2(q, q)), AMBER)
			"mix":       # a blue drop and a yellow one, green where they meet
				var q := u / 4.0
				var hs: Array = []
				for x in 24:
					hs.append(int(3 + 7.0 * exp(-pow((x - 11.5) / 6.0, 2.0))))
				_sand(o, q, hs, func(x, _y): return Color("2b8cff") if x < 8 else (Color("ffe03a") if x > 15 else LIME))
				_cell(Rect2(o + Vector2(0.6 + 1.2 * k, -4.6) * u, Vector2(u, u) * 1.2), Color("2b8cff"))
				_cell(Rect2(o + Vector2(4.2 - 1.2 * k, -4.6) * u, Vector2(u, u) * 1.2), Color("ffe03a"))

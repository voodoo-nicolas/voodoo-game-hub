extends RefCounted

## Paddle Ball menus on the carousel standard, STOCK tier (menu-redesign skill; Dec-2026 audit, 2026-12-24):
## the boxed rail became one PLAY (Resume when a match is saved, else a match at the last level), LEVEL, 🏆 and ⚙.
## Screens: Landing (a neon court in perspective with a live rally) -> LEVEL (Easy / Medium / Hard: the computer's
## paddle gets quicker). Built on the shared base menu_carousel.gd. Thread motif: paddle, ball, paddle.

const Base = preload("res://scripts/games/paddle_ball/menu_carousel.gd")
const ACCENT := Color("3ee0ff")
const CORAL := Color("ff4f9a")
const TITLE_FONT := "res://games/paddle_ball/title.ttf"
const LEVELS := ["Easy", "Medium", "Hard"]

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
		var t := title(land, kit.tr("Paddle Ball").to_upper())
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
		play_btn = go_button("Play", _on_play, 132)
		land.add_child(play_btn)
		var lv := pill(kit.tr("Level").to_upper(), ACCENT, 34, 96, false)
		lv.name = "Level"
		kit.role(lv, "primary")
		lv.pressed.connect(kit.go_screen.bind("level"))
		unbox(lv, ACCENT.lerp(Color.WHITE, 0.4))
		land.add_child(lv)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		# LEVEL: how quick the computer is
		var ls := add_screen("level", "setup", _hero("level"))
		corner(ls, "←", kit.back_screen)
		title(ls, kit.tr("Level").to_upper())
		var row := door_row(ls)
		for i in LEVELS.size():
			doors.append(door(row, kit.tr(LEVELS[i]).to_upper(), Art.new("level%d" % i), _start.bind(i)))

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
		for i in doors.size():
			mark(doors[i], i == int(g.difficulty))

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	## PLAY = the saved match, else a new one at the last level played.
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			_start(int(g.difficulty))

	func _start(level: int) -> void:
		kit.start_mode(kit._solo[clampi(level, 0, kit._solo.size() - 1)])

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var land: Control = screens["landing"]
		var kw: Control = land.get_node("Keyword")
		var kh := minf(s.y * 0.14, 130.0)
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := s.y * 0.63
		if wide:   # the court on the left half, the menu on the right
			colw = minf(s.x * 0.4, 440.0)
			cx = s.x * 0.75 - colw / 2.0
			y0 = s.y * 0.42
			kw.position = Vector2(s.x * 0.52, s.y * 0.2)
			kw.size = Vector2(s.x * 0.46, kh * 1.3)
		else:
			kw.position = Vector2(24.0, 138.0)   # under the ← corner and the Skull badge
			kw.size = Vector2(s.x - 48.0, 92.0)
		Base.fit(kw, int(kh), kw.size.x)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		var m: Control = land.get_node("Level")
		m.size = Vector2(colw * 0.7, 96)
		m.position = Vector2(cx + colw * 0.15, y0 + 146.0)
		var iy := y0 + 146.0 + 96.0 + 14.0
		if not wide:
			iy = maxf(iy, s.y - 176.0)
		land.get_node("Records").position = Vector2(cx + colw / 2.0 - 108.0, iy)
		land.get_node("Options").position = Vector2(cx + colw / 2.0 + 12.0, iy)
		var ls: Control = screens["level"]
		var th: Control = ls.get_node("Thread")
		th.position.y = ls.get_node("Keyword").position.y + ls.get_node("Keyword").size.y + 6.0
		var row: Control = ls.get_node("Doors")
		var dw := minf(s.x - 48.0, 900.0 if wide else 640.0)
		row.size = Vector2(dw, s.y * 0.44)
		row.position = Vector2((s.x - dw) / 2.0, s.y * 0.34)
		for d in row.get_children():
			d.custom_minimum_size.y = row.size.y


## The menu pictures, all drawn in code. kind: thread, hero_landing, hero_level, level0..2 (doors).
class Art extends Control:
	const DEEP := Color("03060f")
	var kind := ""
	var t := 0.0
	var calm := false

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)
		_restart()

	func _restart() -> void:
		t = 0.0
		# ✨ Effects: Reduced -> one still picture
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
		calm = d is Dictionary and bool(d.get("reduce", false))
		queue_redraw()

	func _process(delta: float) -> void:
		if not calm and kind != "hero_level" and kind != "thread" and is_visible_in_tree():
			t += delta
			queue_redraw()

	func _glow_line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
		draw_line(a, b, Color(col, 0.1), w * 5.0)
		draw_line(a, b, Color(col, 0.28), w * 2.4)
		draw_line(a, b, col, w)

	func _ball(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c, r * 2.1, Color(col, 0.16))
		draw_circle(c, r * 1.4, Color(col, 0.3))
		draw_circle(c, r, Color.WHITE)

	## A ball going to and fro: 0..1 along the court (0 = far end), and across.
	static func rally(time: float, k: float) -> Vector2:
		var p := fposmod(time * k + 0.3, 2.0)
		var y := p if p < 1.0 else 2.0 - p
		return Vector2(0.5 + 0.32 * sin(time * k * 1.7 + 0.8), y)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"hero_landing":
				draw_rect(Rect2(Vector2.ZERO, s), DEEP)
				_court(s)
			"hero_level":
				draw_rect(Rect2(Vector2.ZERO, s), DEEP)
				var pts := PackedVector2Array()
				for i in 24:
					pts.append_array([Vector2(s.x * i / 23.0, 0), Vector2(s.x * i / 23.0, s.y)])
				draw_multiline(pts, Color(ACCENT, 0.05), 1.0)
			"thread":
				var u := minf(s.x / 8.0, s.y / 2.0)
				var c := s / 2.0
				_glow_line(c + Vector2(-3 * u, -u * 0.6), c + Vector2(-3 * u, u * 0.6), CORAL, 5.0)
				_glow_line(c + Vector2(3 * u, -u * 0.6), c + Vector2(3 * u, u * 0.6), ACCENT, 5.0)
				for i in 5:
					draw_circle(c + Vector2(-1.8 + i * 0.6, 0.0) * u, u * 0.05 * (i + 1), Color(1, 1, 1, 0.12 * (i + 1)))
				_ball(c + Vector2(1.3 * u, 0), u * 0.26, ACCENT)
			_:
				_door(s, int(kind.right(1)))

	## The court seen from behind your paddle.
	func _court(s: Vector2) -> void:
		var wide := s.x > s.y * 1.2
		var r := Rect2(s.x * 0.04, s.y * 0.13, s.x * 0.46, s.y * 0.75) if wide else Rect2(s.x * 0.05, 244.0, s.x * 0.9, s.y * 0.605 - 244.0)
		var mid := r.position.x + r.size.x / 2.0
		# x, y in 0..1 on the court -> screen; far end narrower, rows closer together
		var at := func(x: float, y: float) -> Vector2:
			var d := pow(y, 1.35)
			return Vector2(mid + (x - 0.5) * r.size.x * lerpf(0.46, 1.0, d), r.position.y + r.size.y * d)
		var floor_pts := PackedVector2Array([at.call(0.0, 0.0), at.call(1.0, 0.0), at.call(1.0, 1.0), at.call(0.0, 1.0)])
		draw_polygon(floor_pts, PackedColorArray([Color("2a0c26"), Color("2a0c26"), Color("06303e"), Color("06303e")]))
		var far := PackedVector2Array()
		var near := PackedVector2Array()
		for i in range(1, 8):
			far.append_array([at.call(i / 8.0, 0.0), at.call(i / 8.0, 0.5)])
			near.append_array([at.call(i / 8.0, 0.5), at.call(i / 8.0, 1.0)])
		for i in range(1, 6):
			far.append_array([at.call(0.0, i / 12.0), at.call(1.0, i / 12.0)])
			near.append_array([at.call(0.0, 0.5 + i / 12.0), at.call(1.0, 0.5 + i / 12.0)])
		draw_multiline(far, Color(CORAL, 0.16), 1.0)
		draw_multiline(near, Color(ACCENT, 0.16), 1.0)
		for x in [0.0, 1.0]:
			_glow_line(at.call(x, 0.0), at.call(x, 0.5), CORAL, 3.0)
			_glow_line(at.call(x, 0.5), at.call(x, 1.0), ACCENT, 3.0)
		_glow_line(at.call(0.0, 0.0), at.call(1.0, 0.0), CORAL, 3.0)
		_glow_line(at.call(0.0, 1.0), at.call(1.0, 1.0), ACCENT, 3.0)
		_glow_line(at.call(0.0, 0.5), at.call(1.0, 0.5), Color("b07cff"), 2.0)
		var k := 0.75
		var b := rally(t, k)
		var fy := lerpf(0.1, 0.9, b.y)
		for i in range(9, 0, -1):   # the trail
			var o := rally(t - i * 0.022, k)
			draw_circle(at.call(o.x, lerpf(0.1, 0.9, o.y)), r.size.x * 0.017 * (1.0 - i / 11.0), Color(ACCENT, 0.3 * (1.0 - i / 10.0)))
		var fx := lerpf(0.5, b.x, 0.9)
		_glow_line(at.call(fx - 0.11, 0.07), at.call(fx + 0.11, 0.07), CORAL, 8.0)
		_glow_line(at.call(fx - 0.11, 0.94), at.call(fx + 0.11, 0.94), ACCENT, 12.0)
		_ball(at.call(b.x, fy), r.size.x * lerpf(0.014, 0.026, fy), Color.WHITE)

	## A small court per level: more speed lines and a quicker rally.
	func _door(s: Vector2, lv: int) -> void:
		var h := minf(s.y, s.x * 1.5)
		var r := Rect2((s.x - h * 0.6) / 2.0, (s.y - h) / 2.0, h * 0.6, h)
		var col: Color = [Color("7dff3a"), ACCENT, CORAL][lv]
		for e in [[r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
			_glow_line(e[0], e[1], Color(col, 0.7), 2.0)
		draw_dashed_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color(col, 0.5), 2.0, 8.0)
		var k: float = [0.6, 1.0, 1.7][lv]
		var b := rally(t, k)
		var fy := lerpf(0.1, 0.9, b.y)
		for i in range(4 + lv * 3, 0, -1):
			var o := rally(t - i * 0.03, k)
			draw_circle(r.position + Vector2(o.x, lerpf(0.1, 0.9, o.y)) * r.size, r.size.x * 0.045 * (1.0 - i / 12.0), Color(col, 0.35 * (1.0 - i / 12.0)))
		var half := 0.17
		var cpu := lerpf(0.5, b.x, [0.45, 0.75, 1.0][lv])
		_glow_line(r.position + Vector2(cpu - half, 0.05) * r.size, r.position + Vector2(cpu + half, 0.05) * r.size, col, 6.0)
		_glow_line(r.position + Vector2(b.x - half, 0.95) * r.size, r.position + Vector2(b.x + half, 0.95) * r.size, Color.WHITE, 6.0)
		_ball(r.position + Vector2(b.x, fy) * r.size, r.size.x * 0.055, col)

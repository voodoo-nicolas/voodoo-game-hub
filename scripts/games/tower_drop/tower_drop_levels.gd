extends Control

## Ball Drop's level map (2026-12-29): one world a page, its own backdrop, ten platforms stepping down round the
## pillar with their stars. ‹ › or a swipe turns the page. Lives inside a kit card (tower_drop_game.gd _open_levels).

const Helix = preload("res://scripts/games/tower_drop/tower_drop_helix.gd")
const Looks = preload("res://scripts/games/tower_drop/tower_drop_looks.gd")
const HomeKit = preload("res://scripts/games/tower_drop/home_kit.gd")

signal picked(level: int)

var page := 0
var pages := 1
var reached := 1
var stars := {}
var skull := false
var back: ColorRect            # the card's backdrop, painted with the world's sky
var spots: Array = []          # ten places, for the drawing
var nodes: Array = []
var prev_btn: Button
var next_btn: Button
var drag := 0.0
var dragging := false

func setup(p_reached: int, p_stars: Dictionary, p_pages: int, p_back: ColorRect, p_skull: bool) -> void:
	reached = p_reached
	stars = p_stars
	pages = p_pages
	back = p_back
	skull = p_skull
	page = clampi((reached - 1) / Helix.PER_WORLD, 0, pages - 1)
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in Helix.PER_WORLD:
		var b := _plain("", 30)
		b.pressed.connect(_on_node.bind(i))
		nodes.append(b)
	prev_btn = _plain("‹", 60)
	next_btn = _plain("›", 60)
	prev_btn.pressed.connect(turn.bind(-1))
	next_btn.pressed.connect(turn.bind(1))
	resized.connect(_place)
	_show_page()

func _plain(t: String, fs: int) -> Button:
	var b := Button.new()
	b.text = t
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	HomeKit.bare_button(b, Color.WHITE)
	b.add_theme_font_size_override("font_size", fs)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 8)
	add_child(b)
	return b

func turn(d: int) -> void:
	var p := clampi(page + d, 0, pages - 1)
	if p != page:
		page = p
		_show_page()

func world() -> int:
	return page % Helix.WORLDS

func world_name() -> String:
	var lap := page / Helix.WORLDS
	return tr(str(Looks.WORLDS[world()].name)) + ("" if lap == 0 else " " + ["II", "III", "IV", "V", "VI", "VII"][mini(lap - 1, 5)])

func _show_page() -> void:
	if back:
		var m := Looks.mat("sky2d", world())
		Looks.paint(m, world(), skull)
		m.set_shader_parameter("depth_m", page * 31.0)
		m.set_shader_parameter("aspect", back.size.x / maxf(1.0, back.size.y))
		back.material = m
	for i in nodes.size():
		var lv := page * Helix.PER_WORLD + i + 1
		nodes[i].text = str(lv) if lv <= reached else "🔒"
		nodes[i].disabled = lv > reached
	prev_btn.disabled = page == 0
	next_btn.disabled = page >= pages - 1
	_place()

func _place() -> void:
	if back and back.material:
		(back.material as ShaderMaterial).set_shader_parameter("aspect", back.size.x / maxf(1.0, back.size.y))
	spots.clear()
	var s := size
	var wide := s.x > s.y * 1.3
	var top := 96.0
	for i in nodes.size():
		var p: Vector2
		if wide:   # sideways: two waves across
			p = Vector2(s.x * (0.09 + 0.091 * i), top + (s.y - top) * (0.30 if i % 2 == 0 else 0.68))
		else:      # upright: down the pillar, left, right
			p = Vector2(s.x * (0.5 + 0.27 * (-1.0 if i % 2 == 0 else 1.0)), top + (s.y - top) * (0.07 + 0.092 * i))
		spots.append(p)
		var b: Button = nodes[i]
		b.size = Vector2(130, 76)
		b.position = p - b.size / 2.0 + Vector2(0, 6)
	for b in [prev_btn, next_btn]:
		b.size = Vector2(90, 84)
	prev_btn.position = Vector2(0, 0)
	next_btn.position = Vector2(s.x - 90.0, 0)
	queue_redraw()

func _on_node(i: int) -> void:
	if absf(drag) < 30.0:
		picked.emit(page * Helix.PER_WORLD + i + 1)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
		if e.pressed:
			drag = 0.0
	elif e is InputEventMouseMotion and dragging:
		drag += e.relative.x
		if absf(drag) > 90.0:
			dragging = false
			turn(-1 if drag > 0.0 else 1)

func _draw() -> void:
	if spots.is_empty():
		return
	var d: Dictionary = Looks.WORLDS[world()]
	var a := Color(str(d.a)) if not skull else Color("8a5cff")
	var b := Color(str(d.b)) if not skull else Color("39ff88")
	var slab := Color(str(d.slab)) if not skull else Color("2a1640")
	var font := get_theme_font("font", "Label")
	_mid(font, world_name(), Vector2(size.x / 2.0, 34), 40, Color.WHITE, size.x - 190.0)
	var got := 0
	for i in Helix.PER_WORLD:
		got += int(stars.get(str(page * Helix.PER_WORLD + i + 1), 0))
	_mid(font, "★ %d/%d" % [got, Helix.PER_WORLD * 3], Vector2(size.x / 2.0, 74), 24, HomeKit.GOLD, size.x - 190.0)
	# The way down: a glowing thread from platform to platform.
	for i in spots.size() - 1:
		var open := page * Helix.PER_WORLD + i + 2 <= reached
		draw_line(spots[i], spots[i + 1], Color(a, 0.22 if open else 0.08), 14.0)
		draw_line(spots[i], spots[i + 1], Color(a, 0.95 if open else 0.22), 3.0)
	var soft := Looks.soft_tex()
	for i in spots.size():
		var lv := page * Helix.PER_WORLD + i + 1
		var open := lv <= reached
		var rim := a if i % 2 == 0 else b
		var p: Vector2 = spots[i] + Vector2(0, 8)
		if lv == reached:
			draw_texture_rect(soft, Rect2(p - Vector2(130, 80), Vector2(260, 160)), false, Color(rim, 0.8))
		var k := 1.0 if open else 0.45
		draw_set_transform(p, 0.0, Vector2(1.0, 0.44))
		draw_circle(Vector2(0, 26), 62.0, rim.darkened(0.55) * Color(k, k, k, 1.0))
		draw_circle(Vector2.ZERO, 62.0, rim * Color(k, k, k, 1.0))
		draw_circle(Vector2.ZERO, 56.0, slab.darkened(0.25) * Color(k, k, k, 1.0))
		draw_set_transform(Vector2.ZERO)
		if open:
			var n := int(stars.get(str(lv), 0))
			_mid(font, "★★★".substr(0, n), p + Vector2(0, 50), 26, HomeKit.GOLD, 140.0)

func _mid(font: Font, t: String, at: Vector2, fs: int, c: Color, room: float) -> void:
	if t == "":
		return
	while fs > 14 and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 2
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(at.x - w / 2.0, at.y + font.get_ascent(fs) / 2.0)
	draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(0, 0, 0, 0.8))
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

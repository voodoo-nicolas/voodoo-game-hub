extends Control

## Moon Lander RELOADED's result card: three stars (or a medal), a few lines, one green button and bare words
## under it (§19f). The game fills it with `open` and gets the picked word back.

const HomeKit = preload("res://scripts/games/moon_lander/home_kit.gd")
const GO := Color("2bd46a")
const GOLD := Color("ffc94a")

signal picked(what: String)

var title: Label
var art: Control
var lines: Label
var help_out: Label
var main_btn: Button
var row: HBoxContainer
var col: VBoxContainer
var stars := -1                   # 0..3; -1 = none
var medal := -1                   # 0..3; -1 = none
var _t := 0.0
var _main := ""

func _init() -> void:
	name = "Result"
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	cc.add_child(col)
	title = HomeKit.label("", 60, Color.WHITE, true)
	_line(title)
	col.add_child(title)
	art = Control.new()
	art.custom_minimum_size = Vector2(0, 130)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(_draw_art)
	col.add_child(art)
	lines = HomeKit.label("", 30, Color(0.88, 0.92, 1.0), true)
	_line(lines)
	col.add_child(lines)
	help_out = HomeKit.label("", 26, GOLD, true)
	_line(help_out)
	help_out.mouse_filter = Control.MOUSE_FILTER_STOP
	help_out.visible = false
	col.add_child(help_out)
	main_btn = Button.new()
	main_btn.name = "Main"
	main_btn.focus_mode = Control.FOCUS_NONE
	main_btn.custom_minimum_size = Vector2(0, 112)
	main_btn.add_theme_font_size_override("font_size", 42)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = GO.darkened(0.2) if st == "pressed" else (GO.lightened(0.12) if st == "hover" else GO)
		sb.set_corner_radius_all(56)
		sb.content_margin_left = 30
		sb.content_margin_right = 30
		main_btn.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		main_btn.add_theme_color_override(k, Color("06140b"))
	main_btn.pressed.connect(_on_main)
	col.add_child(main_btn)
	row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	col.add_child(row)
	resized.connect(_fit)
	_fit()

func _line(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
	l.add_theme_constant_override("outline_size", 10)

func _fit() -> void:
	if col:
		col.custom_minimum_size.x = minf(size.x - 60.0, 600.0)

## d: title, stars / medal, lines, main [id, words], more [[id, words, dim]...]
func open(d: Dictionary) -> void:
	title.text = str(d.title)
	stars = int(d.get("stars", -1))
	medal = int(d.get("medal", -1))
	art.visible = stars >= 0 or medal > 0
	lines.text = str(d.get("lines", ""))
	help_out.visible = false
	_main = str(d.main[0])
	main_btn.text = str(d.main[1])
	for c in row.get_children():
		c.queue_free()
	for m in d.get("more", []):
		var b := Button.new()
		b.name = str(m[0]).capitalize()
		b.text = str(m[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(96, 96)
		b.add_theme_font_size_override("font_size", 28)
		HomeKit.bare_button(b, Color.WHITE)
		b.modulate.a = 0.65 if m.size() > 2 and m[2] else 1.0
		b.pressed.connect(_pick.bind(str(m[0])))
		row.add_child(b)
	_t = 0.0
	visible = true
	modulate.a = 0.0

func _on_main() -> void:
	_pick(_main)

func _pick(what: String) -> void:
	picked.emit(what)

func say_out(text: String) -> void:
	help_out.text = text
	help_out.visible = true

func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	modulate.a = minf(1.0, _t * 4.0)
	if art.visible and _t < 2.4:
		art.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.05, 0.62))

static func star(c: CanvasItem, at: Vector2, r: float, col_: Color, turn: float = 0.0) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(at + Vector2.UP.rotated(turn + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.46))
	c.draw_colored_polygon(p, col_)

func _draw_art() -> void:
	var c := art.size / 2.0
	if medal > 0:
		var k := clampf(_t * 3.0, 0.0, 1.0)
		var m: Color = [Color.WHITE, Color("c98a52"), Color("cfd6e2"), GOLD][medal]
		for s in [-1.0, 1.0]:
			art.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 8, -20), c + Vector2(s * 44, -66), c + Vector2(s * 18, -66), c + Vector2(-s * 6, -20)]), Color("3a6fd8") if s < 0 else Color("d84a4a"))
		art.draw_circle(c + Vector2(0, 14), 48.0 * k, m.darkened(0.35))
		art.draw_circle(c + Vector2(0, 14), 41.0 * k, m)
		star(art, c + Vector2(0, 14), 26.0 * k, m.lightened(0.45))
		return
	for i in 3:
		var at := c + Vector2((i - 1) * 118.0, 10.0 if i != 1 else -6.0)
		var r := 46.0 if i != 1 else 56.0
		star(art, at, r, Color(1, 1, 1, 0.16))
		if i < stars:
			var k := clampf((_t - 0.35 - i * 0.32) * 4.0, 0.0, 1.0)
			if k > 0.0:
				var pop := 1.0 + 0.5 * sin(k * PI)
				star(art, at, r * k * pop, GOLD.darkened(0.25), (1.0 - k) * 1.5)
				star(art, at, r * 0.8 * k * pop, GOLD.lightened(0.15), (1.0 - k) * 1.5)

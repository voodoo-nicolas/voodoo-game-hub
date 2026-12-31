extends Control

## Moon Lander's own look for its main button (PLAY, START, NEXT, the hangar's): no box, the word standing in the light
## of a landing pad, lamps running to the middle. Owner 2026-12-30: "get rid of the green play button".
## `dress(button)` turns any button into one; what it does stays as it was.

const TITLE_FONT := "res://games/moon_lander/title.ttf"
const AMBER := Color("ffb02e")
const PAD_H := 30.0               # room the pad takes at the bottom

var t := 0.0
var fs := 58                      # the word's full size; a long one (Spanish) gets as big as fits
var _word := ""
var _wide := -1.0

## fs = size of the word, under = room for a second line between the word and the pad.
static func dress(b: Button, fs: int, under: float = 0.0) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_bottom = PAD_H + under
		b.add_theme_stylebox_override(st, sb)
	if ResourceLoader.exists(TITLE_FONT):
		b.add_theme_font_override("font", load(TITLE_FONT))
	b.add_theme_font_size_override("font_size", fs)
	for k in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, AMBER.lerp(Color.WHITE, 0.3))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	b.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
	b.add_theme_constant_override("outline_size", 16)
	var p: Control = load("res://scripts/games/moon_lander/moon_lander_plate.gd").new()
	p.name = "Plate"
	p.fs = fs
	b.clip_text = true             # else a long word pushes the button wider than its place
	p.show_behind_parent = true
	b.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if is_visible_in_tree():
		t += dt
		_fit_word()
		queue_redraw()

func _fit_word() -> void:
	var b := get_parent() as Button
	if b == null or (b.text == _word and is_equal_approx(b.size.x, _wide)):
		return
	_word = b.text
	_wide = b.size.x
	var n := fs
	while n > 24 and b.get_theme_font("font").get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > _wide - 40.0:
		n -= 2
	b.add_theme_font_size_override("font_size", n)

func _draw() -> void:
	var b := get_parent() as Button
	if b == null or size.x < 40.0:
		return
	var off := b.disabled
	var held := b.button_pressed or b.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
	var c := Color("8a90a4") if off else AMBER
	var w := minf(size.x - 40.0, 460.0)
	var x0 := (size.x - w) / 2.0
	var x1 := x0 + w
	var y := size.y - 20.0 + (3.0 if held else 0.0)
	# the light over the pad
	var a := 0.08 if off else (0.42 if held else 0.27 + 0.03 * sin(t * 2.0))
	draw_polygon(PackedVector2Array([Vector2(x0 + 14, y), Vector2(x0 + 54, 0), Vector2(x1 - 54, 0), Vector2(x1 - 14, y)]),
		PackedColorArray([Color(c, a), Color(c, 0.0), Color(c, 0.0), Color(c, a)]))
	# legs, deck, a bright edge
	for x in [x0 + 26.0, x1 - 26.0]:
		var s := signf(size.x / 2.0 - x)
		draw_line(Vector2(x, y + 6), Vector2(x - s * 12.0, y + 18), Color("6b7284"), 5.0)
		draw_line(Vector2(x, y + 6), Vector2(x + s * 12.0, y + 18), Color("6b7284"), 5.0)
	draw_rect(Rect2(x0 - 3, y - 3, w + 6, 14), Color(0.01, 0.02, 0.06, 0.8))
	draw_rect(Rect2(x0, y, w, 8), Color("aeb4c4"))
	draw_rect(Rect2(x0, y, w, 3), c)
	if off:
		return
	var n := 5
	for i in n:                      # lamps, from the ends to the middle
		var on := fposmod(t * 1.4 - float(i) / n, 1.0) < 0.35
		for s in [0.0, 1.0]:
			var x := lerpf(x0 + 10.0 if s == 0.0 else x1 - 10.0, size.x / 2.0, i / float(n) * 0.96)
			draw_rect(Rect2(x - 4, y + 2, 8, 5), Color.WHITE if on else c.darkened(0.45))

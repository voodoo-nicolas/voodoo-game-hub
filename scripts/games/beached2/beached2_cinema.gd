extends Control

## The Home Cinema's screen (Grand Project GP12, 2026-12-16): a candle-lit sailcloth sheet with shadow
## puppets (a crab, a gull, a palm) acting out a bottle note. The note is the film's script, shown under
## the title. Drawn with draw_rect / draw_texture_rect only.

const CRAB := "res://games/beached2/art/crab_0.png"

var title := ""
var note := ""
var _t := 0.0
var _crab: Texture2D
var _text: Label

func _ready() -> void:
	custom_minimum_size = Vector2(520, 380)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(CRAB):
		_crab = load(CRAB)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 20)
	_text.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	add_child(_text)
	_text.text = "🎬 " + tr(title) + "\n\n\"" + tr(note) + "\""

func _process(dt: float) -> void:
	_t += dt
	_text.position = Vector2(16, size.y * 0.66)
	_text.size = Vector2(size.x - 32, size.y * 0.34)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.04))
	var flick := 0.9 + 0.06 * sin(_t * 13.0) + 0.04 * sin(_t * 7.3)      # candlelight
	var sheet := Rect2(Vector2(size.x * 0.06, 10), Vector2(size.x * 0.88, size.y * 0.6))
	draw_rect(sheet, Color(0.95, 0.82, 0.6) * flick)
	draw_rect(sheet.grow(-sheet.size.y * 0.04), Color(1.0, 0.9, 0.7) * flick)
	var shadow := Color(0.08, 0.06, 0.05, 0.92)
	# a palm on the left: a trunk and five fronds
	var base := sheet.position + Vector2(sheet.size.x * 0.12, sheet.size.y)
	draw_rect(Rect2(base + Vector2(-5, -sheet.size.y * 0.62), Vector2(10, sheet.size.y * 0.62)), shadow)
	var top := base + Vector2(0, -sheet.size.y * 0.62)
	for k in 5:      # five fronds fanning out and drooping, swaying a little
		var a := PI + PI * k / 4.0 + 0.06 * sin(_t * 1.5 + k)
		var mid := top + Vector2(cos(a), sin(a) * 0.45) * 34.0
		var tip := top + Vector2(cos(a) * 66.0, sin(a) * 18.0 + 22.0)
		draw_line(top, mid, shadow, 7.0)
		draw_line(mid, tip, shadow, 5.0)
	# the crab walks to and fro along the bottom, the gull bobs across the top
	if _crab:
		var cx := sheet.position.x + sheet.size.x * (0.35 + 0.3 * sin(_t * 0.6))
		var cw := sheet.size.x * 0.16
		draw_texture_rect(_crab, Rect2(Vector2(cx, sheet.end.y - cw * 0.75 - 4.0 - absf(sin(_t * 6.0)) * 6.0), Vector2(cw, cw * 0.75)), false, shadow)
	var gx := sheet.position.x + fmod(_t * 60.0, sheet.size.x + 80.0) - 40.0
	var gy := sheet.position.y + sheet.size.y * 0.25 + sin(_t * 2.0) * 8.0
	var flap := sin(_t * 8.0) * 10.0
	if gx > sheet.position.x and gx < sheet.end.x:
		draw_line(Vector2(gx - 26, gy - flap), Vector2(gx, gy), shadow, 5.0)
		draw_line(Vector2(gx, gy), Vector2(gx + 26, gy - flap), shadow, 5.0)

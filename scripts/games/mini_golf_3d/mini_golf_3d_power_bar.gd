extends Control

## Mini Golf 3D's power slider: a chunky meter along the bottom of the screen
## (green -> yellow -> red) with a big knob. Touch or drag anywhere on it: the
## power jumps to the finger, so it works on a phone without hunting for a tiny
## grabber (the old HSlider's was too small to catch). Handles mouse events and
## real touch events both (a phone may send either; setting the same value
## twice does no harm).

signal value_changed(v: float)

const MIN_V := 0.05
const MAX_V := 1.0
const SEGMENTS := 20
const LOW := Color("#3ee07a")
const MID := Color("#ffd23f")
const HIGH := Color("#ff4f6d")
const INK := Color("#2a1e3a")

var value := 0.5
var caption := "Power %d%%"   # translated by the game (tr) before it is set
var held := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE

func set_value_no_signal(v: float) -> void:
	value = clampf(v, MIN_V, MAX_V)
	queue_redraw()

func set_value(v: float) -> void:
	var nv := clampf(snappedf(v, 0.01), MIN_V, MAX_V)
	if is_equal_approx(nv, value):
		return
	value = nv
	queue_redraw()
	value_changed.emit(value)

func _track() -> Rect2:
	var pad := size.y * 0.5
	return Rect2(Vector2(pad, size.y * 0.42), Vector2(maxf(size.x - pad * 2.0, 1.0), size.y * 0.42))

func _from_x(x: float) -> float:
	var t := _track()
	return lerpf(MIN_V, MAX_V, clampf((x - t.position.x) / t.size.x, 0.0, 1.0))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		held = e.pressed
		if e.pressed:
			set_value(_from_x(e.position.x))
		accept_event()
	elif e is InputEventMouseMotion and held:
		set_value(_from_x(e.position.x))
		accept_event()
	elif e is InputEventScreenTouch and e.index == 0:
		held = e.pressed
		if e.pressed:
			set_value(_from_x(e.position.x))
		accept_event()
	elif e is InputEventScreenDrag and e.index == 0:
		set_value(_from_x(e.position.x))
		accept_event()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		held = false

static func color_at(t: float) -> Color:
	return LOW.lerp(MID, t * 2.0) if t < 0.5 else MID.lerp(HIGH, (t - 0.5) * 2.0)

func _draw() -> void:
	var t := _track()
	var r := t.size.y / 2.0
	# the track: a dark rounded groove with an ink rim
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.08, 0.05, 0.14, 0.8)
	groove.border_color = INK
	groove.set_border_width_all(4)
	groove.set_corner_radius_all(int(r))
	draw_style_box(groove, t.grow(4))
	# chunky segments up to the value (draw_rect is cheap)
	var f := (value - MIN_V) / (MAX_V - MIN_V)
	var inner := t.grow(-5)
	var seg_w := inner.size.x / SEGMENTS
	for i in SEGMENTS:
		var a := float(i) / SEGMENTS
		if a >= f:
			break
		var c := color_at(a + 0.5 / SEGMENTS)
		var sr := Rect2(inner.position.x + i * seg_w + 1.5, inner.position.y, seg_w - 3.0, inner.size.y)
		draw_rect(sr, c)
		draw_rect(Rect2(sr.position, Vector2(sr.size.x, sr.size.y * 0.3)), c.lightened(0.35))
	# the knob: a big golf ball riding the bar
	var kx := t.position.x + t.size.x * f
	var kc := Vector2(kx, t.get_center().y)
	var kr := size.y * (0.4 if held else 0.36)
	draw_circle(kc + Vector2(0, 4), kr, Color(0, 0, 0, 0.35))
	draw_circle(kc, kr, INK)
	draw_circle(kc, kr - 4.0, Color("#fffaf0"))
	draw_circle(kc, kr * 0.42, color_at(f))
	draw_circle(kc + Vector2(-kr * 0.3, -kr * 0.32), kr * 0.18, Color(1, 1, 1, 0.9))
	# the caption above the bar, with an ink outline
	var font := get_theme_default_font()
	var fs := int(clampf(size.y * 0.3, 18.0, 34.0))
	var txt := caption % roundi(value * 100.0)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(t.position.x + (t.size.x - w) / 2.0, t.position.y - fs * 0.35)
	draw_string_outline(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, INK)
	draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

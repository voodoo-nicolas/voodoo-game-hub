extends Control

## The "Try this on / Skull Mode" badge on the Landing cover (owner's animation
## D:/Dev/hub/skullmode smaller.svg, 2026-12-01, redrawn here): a toggle slides
## on, turns red and a skull pops out of it, on a 3 s loop. Tap it to switch
## skins (Classic <-> Voodoo = Guess the Person <-> Guess the Criminal).
## In Voodoo the skull stays out and the toggle stays red.
## Drawn in the SVG's 400 x 400 units, scaled to the control's size.

signal toggled_skin

const PERIOD := 3.0
const INK := Color("111111")
const BONE := Color("f4f1e8")
const RED := Color("d11a1a")
const GREY := Color("555555")

var on := false   # Voodoo skin is on
var t := 0.0
var reduced := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fx = get_node_or_null("/root/Settings")
	if fx and "reduce_motion" in fx:
		reduced = bool(fx.reduce_motion)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t = fmod(t + delta, PERIOD)
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		toggled_skin.emit()

## Linear keyframes [[p, value], ...] over p in 0..1 (the SVG's percentages).
static func _key(p: float, keys: Array) -> float:
	if p <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if p <= keys[i][0]:
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			return lerpf(a[1], b[1], (p - a[0]) / maxf(0.0001, b[0] - a[0]))
	return keys[-1][1]

func _draw() -> void:
	var k := minf(size.x, size.y) / 400.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var p := t / PERIOD
	var red_mix := 1.0
	var track_a := 0.0
	var knob_x := 100.0
	var knob_a := 0.0
	var skull_a := 1.0
	var skull_s := 1.0
	var skull_off := 0.0  # 1 = tucked into the knob
	if not on and not reduced:
		red_mix = _key(p, [[0.0, 0.0], [0.12, 0.0], [0.24, 1.0], [0.91, 1.0], [0.98, 0.0]])
		track_a = _key(p, [[0.0, 1.0], [0.24, 1.0], [0.32, 0.0], [0.86, 0.0], [0.91, 1.0]])
		knob_x = _key(p, [[0.0, 0.0], [0.12, 0.0], [0.24, 100.0], [0.91, 100.0], [0.98, 0.0]])
		knob_a = _key(p, [[0.0, 1.0], [0.28, 1.0], [0.30, 0.0], [0.87, 0.0], [0.89, 1.0]])
		skull_a = _key(p, [[0.0, 0.0], [0.28, 0.0], [0.30, 1.0], [0.87, 1.0], [0.89, 0.0]])
		skull_s = _key(p, [[0.0, 0.33], [0.30, 0.33], [0.38, 1.2], [0.44, 0.95], [0.50, 1.0], [0.80, 1.0], [0.87, 0.33]])
		skull_off = _key(p, [[0.0, 1.0], [0.30, 1.0], [0.38, 0.0], [0.80, 0.0], [0.87, 1.0]])
	elif not on:
		red_mix = 0.0
		track_a = 1.0
		knob_x = 0.0
		knob_a = 1.0
		skull_a = 0.0
	else:
		skull_s = 1.0 + (0.0 if reduced else sin(t * TAU / PERIOD) * 0.03)
	_arc_text(tr("Back to normal") if on else tr("Try this on"), Vector2(200, 206), 95.0, true, 40)
	# toggle
	if track_a > 0.01:
		var tc := GREY.lerp(RED, red_mix)
		_pill(Rect2(120, 176, 160, 60), Color(tc, track_a), Color(INK, track_a))
	if knob_a > 0.01:
		draw_circle(Vector2(150 + knob_x, 206), 25.5, Color(INK, knob_a))
		draw_circle(Vector2(150 + knob_x, 206), 21.5, Color(BONE, knob_a))
	if skull_a > 0.01:
		_skull(Vector2(200, 210), skull_s, Vector2(50, -4) * skull_off, skull_a)
	_arc_text(tr("Skull Mode"), Vector2(200, 206), 128.0, false, 40)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _pill(r: Rect2, fill: Color, edge: Color) -> void:
	for pass_ in 2:
		var g := 2.5 if pass_ == 0 else 0.0
		var c := edge if pass_ == 0 else fill
		var q := r.grow(g)
		var h := q.size.y / 2.0
		draw_rect(Rect2(q.position + Vector2(h, 0), Vector2(q.size.x - h * 2.0, q.size.y)), c)
		draw_circle(q.position + Vector2(h, h), h, c)
		draw_circle(q.position + Vector2(q.size.x - h, h), h, c)

## The SVG skull, scaled about its origin (200, 210) and shifted by off.
func _skull(origin: Vector2, s: float, off: Vector2, a: float) -> void:
	var m := func(v: Vector2) -> Vector2: return origin + (v - origin) * s + off
	var ink := Color(INK, a)
	var bone := Color(BONE, a)
	# outline then bone: cranium + jaw block
	draw_circle(m.call(Vector2(200, 208)), 74.5 * s, ink)
	draw_rect(Rect2(m.call(Vector2(149.5, 228)), Vector2(101, 46.5) * s), ink)
	draw_circle(m.call(Vector2(200, 208)), 70.0 * s, bone)
	draw_rect(Rect2(m.call(Vector2(152, 230)), Vector2(96, 42) * s), bone)
	draw_circle(m.call(Vector2(174, 208)), 18.0 * s, ink)
	draw_circle(m.call(Vector2(226, 208)), 18.0 * s, ink)
	draw_colored_polygon(PackedVector2Array([m.call(Vector2(200, 225)), m.call(Vector2(209, 242)), m.call(Vector2(191, 242))]), ink)
	var lines := PackedVector2Array()
	for x in [184.0, 200.0, 216.0]:
		lines.append(m.call(Vector2(x, 255)))
		lines.append(m.call(Vector2(x, 272)))
	draw_multiline(lines, ink, maxf(1.0, 4.0 * s))

## Text along a circle: the top half (reads over the top) or the bottom half
## (reads under the bottom), white with a thick black outline.
func _arc_text(text: String, ctr: Vector2, r: float, top: bool, fs: int) -> void:
	var font := get_theme_default_font()
	var widths: Array = []
	var total := 0.0
	for ch in text:
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 2.0
		widths.append(w)
		total += w
	var ang := total / r
	var a := (-PI / 2.0 - ang / 2.0) if top else (PI / 2.0 + ang / 2.0)
	var dir := 1.0 if top else -1.0
	var k := minf(size.x, size.y) / 400.0
	for i in text.length():
		var w: float = widths[i]
		var mid := a + dir * (w / 2.0) / r
		var pos := ctr + Vector2(cos(mid), sin(mid)) * r
		var rot := mid + PI / 2.0 if top else mid - PI / 2.0
		draw_set_transform(pos * k, rot, Vector2(k, k))
		var base := Vector2(-w / 2.0 + 1.0, 0.0)
		draw_char_outline(font, base, text[i], fs, 12, INK)
		draw_char(font, base, text[i], fs, Color.WHITE)
		a += dir * w / r
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))

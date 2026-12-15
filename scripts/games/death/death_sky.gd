extends Node2D

## DEATH sky, drawn in screen space behind the world: a dusk gradient, a
## big moon, twinkling stars and two lines of graveyard hills (crosses,
## dead trees) that slide slower than the ground (parallax), plus low mist.
## Cheap on purpose: one gradient picture, two polygons, a handful of
## rectangles and lines (docs gotcha: few draw_colored_polygon calls).

var size := Vector2(1280, 720)
var focus := Vector2.ZERO     # camera centre in world units
var zoom := 1.0
var time := 0.0
var _grad: GradientTexture2D
var _disc: GradientTexture2D
var _stars := []
var _far := PackedVector2Array()
var _near := PackedVector2Array()
var _far_marks := PackedVector2Array()
var _near_marks := PackedVector2Array()
const SPAN := 4096.0          # hill lines repeat every SPAN screen units

func _ready() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.07, 0.05, 0.14), Color(0.2, 0.11, 0.26), Color(0.42, 0.22, 0.32)])
	_grad = GradientTexture2D.new()
	_grad.gradient = g
	_grad.fill_from = Vector2(0, 0)
	_grad.fill_to = Vector2(0, 1)
	_grad.width = 4
	_grad.height = 256
	var d := Gradient.new()
	d.set_color(0, Color(1, 1, 1, 1))
	d.set_color(1, Color(1, 1, 1, 0))
	_disc = GradientTexture2D.new()
	_disc.gradient = d
	_disc.fill = GradientTexture2D.FILL_RADIAL
	_disc.fill_from = Vector2(0.5, 0.5)
	_disc.fill_to = Vector2(1.0, 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 90:
		_stars.append([rng.randf(), rng.randf() * 0.6, rng.randf_range(1.0, 2.6), rng.randf() * TAU])
	_far = _hills(rng, 330.0, 90.0, _far_marks, 0.9)
	_near = _hills(rng, 250.0, 120.0, _near_marks, 1.3)

## A hill line over SPAN (y = height above the horizon) with cross / tree marks.
func _hills(rng: RandomNumberGenerator, base: float, amp: float, marks: PackedVector2Array, mark_k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var x := 0.0
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	while x <= SPAN * 2.0:
		var y := base + sin(x / 260.0 + ph1) * amp * 0.6 + sin(x / 97.0 + ph2) * amp * 0.25
		pts.append(Vector2(x, y))
		if rng.randf() < 0.22:
			marks.append(Vector2(x, y))
			marks.append(Vector2(rng.randf_range(0.6, 1.4) * mark_k, float(rng.randi_range(0, 2))))
		x += 32.0
	return pts

func _process(dt: float) -> void:
	time += dt
	queue_redraw()

func _draw() -> void:
	draw_texture_rect(_grad, Rect2(Vector2.ZERO, size), false)
	for s in _stars:
		var a: float = 0.45 + 0.55 * absf(sin(time * 0.8 + s[3]))
		var p := Vector2(fposmod(s[0] * size.x - focus.x * 0.02, size.x), s[1] * size.y)
		draw_rect(Rect2(p, Vector2(s[2], s[2])), Color(1, 0.95, 0.85, a))
	var moon := Vector2(size.x * 0.78 - focus.x * 0.03, size.y * 0.2 - focus.y * 0.02)
	var mr := size.y * 0.09
	draw_texture_rect(_disc, Rect2(moon - Vector2(mr, mr) * 3.5, Vector2(mr, mr) * 7.0), false, Color(0.95, 0.75, 0.9, 0.22))
	draw_circle(moon, mr, Color(0.96, 0.93, 0.84))
	draw_circle(moon + Vector2(mr * 0.3, -mr * 0.2), mr * 0.22, Color(0.86, 0.82, 0.74))
	draw_circle(moon + Vector2(-mr * 0.35, mr * 0.3), mr * 0.14, Color(0.86, 0.82, 0.74))
	var horizon := size.y * 0.62 - (focus.y - 600.0) * zoom * 0.15
	_draw_line_of(_far, _far_marks, 0.18, horizon, Color(0.17, 0.1, 0.22))
	_draw_line_of(_near, _near_marks, 0.4, horizon + size.y * 0.12, Color(0.11, 0.07, 0.15))
	var mist := horizon + size.y * 0.2
	draw_texture_rect(_disc, Rect2(Vector2(-size.x * 0.3, mist - size.y * 0.12), Vector2(size.x * 1.6, size.y * 0.3)), false, Color(0.6, 0.45, 0.65, 0.18))

func _draw_line_of(pts: PackedVector2Array, marks: PackedVector2Array, par: float, horizon: float, col: Color) -> void:
	var shift := fposmod(focus.x * zoom * par, SPAN)
	var poly := PackedVector2Array()
	for p in pts:
		var x := p.x - shift
		if x < -64.0 or x > size.x + 64.0:
			continue
		poly.append(Vector2(x, horizon - p.y * 0.5 + 120.0))
	if poly.size() < 2:
		return
	poly.append(Vector2(poly[poly.size() - 1].x, size.y + 10))
	poly.append(Vector2(poly[0].x, size.y + 10))
	draw_colored_polygon(poly, col)
	var lines := PackedVector2Array()
	for k in range(0, marks.size(), 2):
		var m := marks[k]
		var x2 := m.x - shift
		if x2 < -40.0 or x2 > size.x + 40.0:
			continue
		var base := Vector2(x2, horizon - m.y * 0.5 + 122.0)
		var s: float = marks[k + 1].x * 14.0
		if int(marks[k + 1].y) == 2:      # dead tree
			lines.append_array([base, base + Vector2(0, -s * 3.0), base + Vector2(0, -s * 2.0), base + Vector2(-s, -s * 2.8),
					base + Vector2(0, -s * 2.4), base + Vector2(s * 0.9, -s * 3.2)])
		else:                              # cross
			lines.append_array([base, base + Vector2(0, -s * 1.6), base + Vector2(-s * 0.5, -s * 1.15), base + Vector2(s * 0.5, -s * 1.15)])
	if not lines.is_empty():
		draw_multiline(lines, col, 3.0)

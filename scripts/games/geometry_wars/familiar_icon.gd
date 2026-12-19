extends Control

## A familiar's picture on the campaign map (owner, 2026-12-18: "replace the
## emojis with better images"; was the emoji 🐦 🦋 🐂 🦉 🦇 🔥 in a blue box).
## Drawn, not a font glyph: a filled silhouette with a soft rim so the dark
## ones still read on the black sky. Raven and moth dark grey, the bull is a
## pair of bull horns, curving up. The name sits underneath; the picked one glows gold.
## Tap = `pressed`.

signal pressed

const ShipShape = preload("res://scripts/games/geometry_wars/geometry_wars_ship.gd")

const NAME_SIZE := 19
const PIC := 76.0          # the picture's box, in pixels

var kind := "attack"
var title := ""
var picked := false
var _t := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(PIC + 30.0, PIC + NAME_SIZE + 18.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()

## Mouse only: a phone's tap also arrives as a mouse click.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		pressed.emit()
		accept_event()

func _draw() -> void:
	var c := Vector2(size.x / 2.0, PIC / 2.0 + 4.0)
	var s := PIC * 0.42
	if picked:
		# A soft gold halo under the picked one, breathing.
		var a := 0.22 + 0.08 * sin(_t * 2.5)
		for i in 4:
			draw_circle(c, s * (1.25 - i * 0.12), Color(1.0, 0.82, 0.35, a * 0.35))
	var bob := sin(_t * 2.0 + kind.length()) * 2.0
	draw_icon(self, kind, c + Vector2(0, bob), s, _t)
	var font := get_theme_default_font()
	var col := Color(1.0, 0.84, 0.4) if picked else Color(0.82, 0.84, 0.9)
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	var at := Vector2((size.x - w) / 2.0, PIC + NAME_SIZE + 8.0)
	draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, 5, Color(0, 0, 0, 0.9))
	draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, col)

## One familiar's picture, centred at `c`, about 2 * s across. Used by the
## familiar row and its card.
static func draw_icon(ci: CanvasItem, k: String, c: Vector2, s: float, t: float) -> void:
	match k:
		"attack":
			_raven(ci, c, s, t)
		"collect":
			_moth(ci, c, s, t)
		"ram":
			_horns(ci, c, s)
		"snipe":
			_owl(ci, c, s, t)
		"defend":
			_bat(ci, c, s, t)
		"sweep":
			_wisp(ci, c, s, t)
		"ship":
			_ship(ci, c, s, t)

## Your own ship, the demon skull, mouth up (the ship upgrades, 2026-12-19).
static func _ship(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	var k := s * 1.05
	var xf := Transform2D(-PI / 2.0, Vector2(k, k), 0.0, c)
	var root: Vector2 = xf * ShipShape.FLAME_ROOT
	var fl := 0.8 + 0.2 * sin(t * 14.0)
	ci.draw_colored_polygon(PackedVector2Array([root + Vector2(-k * 0.16, 0), root + Vector2(k * 0.16, 0), root + Vector2(0, k * 0.75 * fl)]), Color(1.0, 0.3, 0.3, 0.8))
	var body := PackedVector2Array()
	for v in ShipShape.OUTLINE:
		body.append(xf * Vector2(v))
	if Geometry2D.triangulate_polygon(body).size() > 0:
		ci.draw_colored_polygon(body, Color(0.05, 0.07, 0.12))
	for slit in ShipShape.SLITS:
		var sp := PackedVector2Array()
		for v in slit:
			sp.append(xf * Vector2(v))
		if Geometry2D.triangulate_polygon(sp).size() > 0:
			ci.draw_colored_polygon(sp, Color(1.0, 0.25, 0.35))
	var line := body.duplicate()
	line.append(body[0])
	ci.draw_polyline(line, Color(0.7, 0.95, 1.0), 2.0, true)

## A filled shape with a rim line round it (the rim is what shows on black).
static func _shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, rim: Color, w: float = 2.0) -> void:
	ci.draw_colored_polygon(pts, fill)
	var line := pts.duplicate()
	line.append(pts[0])
	ci.draw_polyline(line, rim, w, true)

static func _pts(c: Vector2, s: float, raw: Array, flip: bool = false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in raw:
		var v := Vector2(float(p[0]), float(p[1]))
		if flip:
			v.x = -v.x
		out.append(c + v * s)
	return out

static func _mirror(c: Vector2, s: float, half: Array) -> PackedVector2Array:
	# `half` runs from the top centre down the right side to the bottom centre.
	var out := _pts(c, s, half)
	for i in range(half.size() - 2, 0, -1):
		var p: Array = half[i]
		out.append(c + Vector2(-float(p[0]), float(p[1])) * s)
	return out

## Raven: a black bird with its wings spread, head to one side, a sharp beak.
static func _raven(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	var fill := Color(0.13, 0.13, 0.16)
	var rim := Color(0.55, 0.57, 0.66)
	var f := sin(t * 3.0) * 0.08
	for side in [1.0, -1.0]:
		var wing := [[0.1, -0.05], [0.45, -0.38 - f], [0.8, -0.55 - f], [1.0, -0.5 - f], [0.88, -0.36 - f],
			[0.95, -0.3 - f], [0.78, -0.2 - f], [0.84, -0.12 - f], [0.62, -0.06], [0.66, 0.02], [0.4, 0.08], [0.1, 0.12]]
		_shape(ci, _pts(c, s, wing, side < 0.0), fill, rim, 1.8)
	# body + tail
	_shape(ci, _pts(c, s, [[0.0, -0.18], [0.16, -0.04], [0.14, 0.3], [0.26, 0.62], [0.0, 0.52], [-0.26, 0.62], [-0.14, 0.3], [-0.16, -0.04]]), fill, rim, 1.8)
	# head and beak
	ci.draw_circle(c + Vector2(0.0, -0.26) * s, 0.17 * s, fill)
	ci.draw_arc(c + Vector2(0.0, -0.26) * s, 0.17 * s, -PI * 1.05, PI * 0.05, 16, rim, 1.8, true)
	_shape(ci, _pts(c, s, [[0.12, -0.32], [0.42, -0.26], [0.12, -0.2]]), Color(0.3, 0.3, 0.34), rim, 1.4)
	ci.draw_circle(c + Vector2(0.06, -0.3) * s, 0.035 * s, Color(1.0, 0.85, 0.45))

## Moth: dark grey wings, big upper pair and small lower pair, pale eye spots.
static func _moth(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	var fill := Color(0.26, 0.26, 0.29)
	var rim := Color(0.62, 0.63, 0.7)
	var flap := 1.0 - 0.12 * (0.5 + 0.5 * sin(t * 5.0))
	for side in [1.0, -1.0]:
		var up := PackedVector2Array()
		var lo := PackedVector2Array()
		for i in 14:
			var a := TAU * i / 14.0
			up.append(c + Vector2(side * (0.48 + cos(a) * 0.46) * flap, -0.22 + sin(a) * 0.38) * s)
			lo.append(c + Vector2(side * (0.32 + cos(a) * 0.28) * flap, 0.32 + sin(a) * 0.26) * s)
		_shape(ci, up, fill, rim, 1.8)
		_shape(ci, lo, fill, rim, 1.6)
		ci.draw_circle(c + Vector2(side * 0.52 * flap, -0.24) * s, 0.13 * s, Color(0.5, 0.5, 0.55))
		ci.draw_circle(c + Vector2(side * 0.52 * flap, -0.24) * s, 0.06 * s, Color(0.85, 0.85, 0.9))
		ci.draw_polyline(_pts(c, s, [[side * 0.04, -0.4], [side * 0.18, -0.66], [side * 0.3, -0.74]]), rim, 1.4, true)
	_shape(ci, _pts(c, s, [[0.0, -0.44], [0.09, -0.3], [0.08, 0.36], [0.0, 0.5], [-0.08, 0.36], [-0.09, -0.3]]), Color(0.18, 0.18, 0.2), rim, 1.6)

## Bull: a pair of curved horns, bone at the base going dark at the tips.
## A point along a bull horn, k 0 (brow) .. 1 (tip): out sideways, then sweeping up.
static func _horn_at(k: float) -> Vector2:
	return Vector2(0.2 + 0.72 * sin(k * PI * 0.62) / sin(PI * 0.62), 0.18 - 0.9 * k * k)

static func _horns(ci: CanvasItem, c: Vector2, s: float) -> void:
	var bone := Color(0.93, 0.87, 0.74)
	var tip := Color(0.35, 0.3, 0.26)
	var rim := Color(0.25, 0.2, 0.16)
	for side in [1.0, -1.0]:
		var outer := []
		var inner := []
		var n := 12
		for i in n + 1:
			var k := float(i) / n
			# Bull horns (owner 2026-12-18: the first ones curled down like a ram's):
			# out sideways from the brow, then sweeping up, the tip turning a little in.
			var p := _horn_at(k)
			# thickness across the curve, not straight up and down (that crossed over itself
			# where the horn turns upward: the shape would not fill)
			var tg := (_horn_at(minf(k + 0.01, 1.0)) - _horn_at(maxf(k - 0.01, 0.0))).normalized()
			var nrm := Vector2(tg.y, -tg.x)
			var th := lerpf(0.17, 0.01, k)
			outer.append([p.x + nrm.x * th, p.y + nrm.y * th])
			inner.append([p.x - nrm.x * th, p.y - nrm.y * th])
		inner.reverse()
		var all := outer + inner
		var pts := _pts(c, s, all, side < 0.0)
		var cols := PackedColorArray()
		for i in all.size():
			var k := float(i if i <= n else all.size() - 1 - i) / n
			cols.append(bone.lerp(tip, k * k))
		ci.draw_polygon(pts, cols)
		var line := pts.duplicate()
		line.append(pts[0])
		ci.draw_polyline(line, rim, 1.6, true)
		# rings at the base
		for j in 3:
			var q: Array = outer[j + 1]
			var w: Array = inner[inner.size() - 2 - j]
			ci.draw_line(c + Vector2(float(q[0]) * side, float(q[1])) * s, c + Vector2(float(w[0]) * side, float(w[1])) * s, Color(0.7, 0.62, 0.5), 1.2, true)
	# the brow they grow from
	_shape(ci, _pts(c, s, [[-0.3, 0.12], [0.3, 0.12], [0.22, 0.34], [-0.22, 0.34]]), Color(0.3, 0.22, 0.17), rim, 1.4)

## Owl: a round amber body, ear tufts, two big eyes that blink now and then.
static func _owl(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	var body := Color(0.55, 0.38, 0.22)
	var rim := Color(0.95, 0.75, 0.45)
	var half := [[0.0, -0.62], [0.2, -0.6], [0.42, -0.86], [0.5, -0.5], [0.62, -0.1], [0.58, 0.34], [0.36, 0.66], [0.0, 0.74]]
	_shape(ci, _mirror(c, s, half), body, rim, 1.8)
	ci.draw_circle(c + Vector2(0, 0.36) * s, 0.3 * s, Color(0.75, 0.58, 0.38))
	var blink := fmod(t, 4.0) > 3.85
	for side in [1.0, -1.0]:
		var e := c + Vector2(side * 0.25, -0.22) * s
		ci.draw_circle(e, 0.22 * s, Color(0.95, 0.9, 0.8))
		if blink:
			ci.draw_line(e - Vector2(0.18, 0) * s, e + Vector2(0.18, 0) * s, Color(0.2, 0.12, 0.08), 2.0, true)
		else:
			ci.draw_circle(e, 0.14 * s, Color(1.0, 0.7, 0.15))
			ci.draw_circle(e, 0.07 * s, Color(0.05, 0.03, 0.02))
	_shape(ci, _pts(c, s, [[-0.07, -0.06], [0.07, -0.06], [0.0, 0.08]]), Color(0.95, 0.7, 0.25), Color(0.4, 0.25, 0.1), 1.2)

## Bat: a purple-black body with scalloped wings.
static func _bat(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	var fill := Color(0.2, 0.12, 0.26)
	var rim := Color(0.7, 0.5, 0.85)
	var f := sin(t * 6.0) * 0.07
	for side in [1.0, -1.0]:
		var wing := [[0.12, -0.18], [0.5, -0.42 - f], [0.98, -0.34 - f], [0.92, 0.02 - f], [0.72, -0.08],
			[0.62, 0.18], [0.42, 0.02], [0.3, 0.24], [0.12, 0.1]]
		_shape(ci, _pts(c, s, wing, side < 0.0), fill, rim, 1.8)
	var head := [[0.0, -0.3], [0.08, -0.32], [0.16, -0.5], [0.18, -0.2], [0.16, 0.2], [0.0, 0.32]]
	_shape(ci, _mirror(c, s, head), Color(0.16, 0.09, 0.2), rim, 1.6)
	for side in [1.0, -1.0]:
		ci.draw_circle(c + Vector2(side * 0.07, -0.16) * s, 0.035 * s, Color(1.0, 0.35, 0.4))

## Wisp: a flickering flame, blue heart, orange edge.
static func _wisp(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	for layer in 3:
		var k := 1.0 - layer * 0.28
		var pts := PackedVector2Array()
		var n := 18
		for i in n:
			var a := TAU * i / n
			var wob := 0.06 * sin(t * 7.0 + i * 1.7 + layer)
			var r := (0.42 + wob) * k
			var p := Vector2(cos(a) * r, sin(a) * r * 0.9 + 0.18)
			if p.y < 0.18:
				# stretch the top into a point
				p.y -= (0.18 - p.y) * 1.3 * (1.0 - absf(cos(a)))
			pts.append(c + p * s)
		var col: Color = [Color(1.0, 0.5, 0.15, 0.9), Color(1.0, 0.8, 0.3, 0.95), Color(0.55, 0.85, 1.0)][layer]
		ci.draw_colored_polygon(pts, col)

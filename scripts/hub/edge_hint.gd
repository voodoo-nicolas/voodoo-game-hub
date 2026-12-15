extends Control

## Layout D: what shows at the left edge while the side rail is hidden (owner 2026-11-21).
## A glowing line down the edge that pulses, and ripples that leave it toward the centre of
## the screen, so players see there is something to drag out. Owner 2026-12-15: the ripples are
## no longer half circles but wavy lines down the edge that travel out from the side and fade,
## and the whole hint fades out when the menu opens and back in when it closes (fade_to). Reduce motion / Menu animations
## off: the line only, still. Draws only; never takes input (layout_d.gd reads the drag).

const PERIOD := 2.4          # s per pulse; a ripple leaves at each pulse's peak
const RIPPLES := 2           # ripples in flight at once (staggered by PERIOD / RIPPLES)

var u := 1.0                 # canvas units per dp (layout_d.dp)
var color := Color(0.4, 0.75, 1.0)
var still := false
var _t := 0.0
var _fade: Tween
var _want := true

## Shown (menu hidden) or not (menu out): fades instead of popping. Still mode: at once.
func fade_to(on: bool) -> void:
	if on == _want and visible == on:
		return
	_want = on
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if still or not is_inside_tree():
		visible = on
		modulate.a = 1.0
		return
	if on:
		if not visible:
			modulate.a = 0.0
			visible = true
		_fade = create_tween()
		_fade.tween_property(self, "modulate:a", 1.0, 0.6)
	else:
		_fade = create_tween()
		_fade.tween_property(self, "modulate:a", 0.0, 0.45)
		_fade.tween_callback(hide)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1   # over the tiles (the rail, when out, hides this)
	set_process(not still)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t = fmod(_t + delta, PERIOD * 100.0)
	queue_redraw()

func _draw() -> void:
	var h := size.y
	var cy := h / 2.0
	var pulse := 0.5 if still else 0.5 + 0.5 * sin(_t / PERIOD * TAU)
	var x := 1.5 * u
	# The line: brightest in the middle, fading toward the top and bottom.
	var segs := 24
	for i in segs:
		var y0 := h * float(i) / segs
		var y1 := h * float(i + 1) / segs
		var mid := 1.0 - absf((y0 + y1) / 2.0 - cy) / cy       # 0 at the ends, 1 in the middle
		var a := (0.55 + 0.45 * pulse) * (0.3 + 0.7 * mid)
		for g in [[16.0, 0.10], [8.0, 0.22], [3.0, 1.0]]:     # soft glow, then the core
			var w: float = g[0] * u
			draw_rect(Rect2(0, y0, x + w / 2.0, y1 - y0), Color(color, a * float(g[1])))
	if still:
		return
	# Ripples: a wavy line down the edge (brightest in the middle, like the line) that leaves the
	# side, drifts toward the centre and fades. One multiline per pass (cheap: CLAUDE.md draw costs).
	var steps := 32
	for r in RIPPLES:
		var p := fmod(_t / PERIOD + float(r) / RIPPLES, 1.0)
		var x0 := 3.0 * u + p * 120.0 * u
		var amp := (3.0 + 6.0 * p) * u
		var fade := (1.0 - p) * 0.85
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var prev := Vector2.ZERO
		for i in steps + 1:
			var y := h * float(i) / steps
			var pt := Vector2(x0 + amp * sin(y / h * TAU * 2.5 - _t * 2.2), y)
			if i > 0:
				var mid := 1.0 - absf((y + prev.y) / 2.0 - cy) / cy
				pts.append(prev)
				pts.append(pt)
				cols.append(Color(color, fade * mid * mid))
			prev = pt
		var glow := PackedColorArray()
		for c in cols:
			glow.append(Color(c, c.a * 0.25))
		draw_multiline_colors(pts, glow, maxf(2.0, 7.0 * u))
		draw_multiline_colors(pts, cols, maxf(1.0, 2.5 * u))

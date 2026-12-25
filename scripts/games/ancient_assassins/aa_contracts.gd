extends Control

## Amazonia's Contracts ladder (owner, 2026-12-13): the 8 rivals as stops on a
## winding jungle trail (STANDARDS level select = a path, never a list), climbing
## from the Lagoon at the foot to the Great Falls at the top. Each stop is a
## medallion in the rival's colour with her initial, her place beside it and the
## stars you hold there; a stop opens once the one before it is won. Tap a stop
## to pick it; the game shows who waits there and a Start button under the trail.
## Drawn in code, no scrolling. Wide screens (PC) run the trail left to right.

const GOLD := Color("ffc24a")
const NODE_R := 34.0

var stops: Array = []        # [{"place": String, "name": String, "col": Color, "stars": int, "open": bool}]
var picked := 0
var on_pick: Callable
var title_font: Font
var ui_font: Font
var _t := 0.0

func setup(p_stops: Array, p_picked: int, p_on_pick: Callable, p_title_font: Font, p_ui_font: Font) -> void:
	stops = p_stops
	picked = p_picked
	on_pick = p_on_pick
	title_font = p_title_font
	ui_font = p_ui_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS   # the Landing pauses the tree
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 260)
	resized.connect(queue_redraw)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _wide() -> bool:
	return size.x > size.y * 1.25 and size.x >= 700.0

## Everything shrinks together when the trail has little height (text size Extra large, a squat window).
func _k() -> float:
	return clampf((size.y - 90.0) / 110.0, 0.5, 1.0) if _wide() else clampf(size.y / 520.0, 0.55, 1.0)

func _r() -> float:
	return NODE_R * _k()

## Centre of stop i: a climb in portrait, a walk left to right on a wide screen.
func at(i: int) -> Vector2:
	var n := maxi(1, stops.size() - 1)
	var u := float(i) / n
	var sway := sin(i * 1.9 + 0.6)
	if _wide():
		return Vector2(lerpf(_r() + 40.0, size.x - _r() - 40.0, u), size.y * 0.5 + maxf(0.0, minf(size.y * 0.2, size.y * 0.5 - 46.0 - _r())) * sway)
	return Vector2(size.x * (0.5 + 0.27 * sway), lerpf(size.y - _r() - 26.0, _r() + 8.0, u))

func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton):
		return
	var mb := ev as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	for i in stops.size():
		if at(i).distance_to(mb.position) <= _r() + 16.0 and bool(stops[i].open):
			picked = i
			if on_pick.is_valid():
				on_pick.call(i)
			queue_redraw()
			accept_event()
			return

func _fit(font: Font, text: String, fs: int, w: float) -> int:
	while fs > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

func _draw() -> void:
	if stops.is_empty() or size.x < 10.0:
		return
	var font: Font = ui_font if ui_font else get_theme_default_font()
	var tfont: Font = title_font if title_font else font
	# The trail: a smooth line through the stops, gold as far as you have opened it.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var last_open := 0
	for i in stops.size():
		if bool(stops[i].open):
			last_open = i
	for i in stops.size() - 1:
		var a := at(i)
		var b := at(i + 1)
		var bend := (b - a).orthogonal().normalized() * (10.0 if i % 2 == 0 else -10.0)
		for k in 12:
			var u := k / 12.0
			pts.append(a.lerp(b, u) + bend * sin(u * PI))
			cols.append(Color(GOLD, 0.85) if i < last_open else Color(1, 1, 1, 0.22))
	pts.append(at(stops.size() - 1))
	cols.append(cols[cols.size() - 1])
	draw_polyline_colors(pts, cols, 5.0, true)
	var n_gaps := maxi(1, stops.size() - 1)
	var low_y := 0.0
	var high_y := size.y
	for i in stops.size():
		low_y = maxf(low_y, at(i).y)
		high_y = minf(high_y, at(i).y)
	for i in stops.size():
		var s: Dictionary = stops[i]
		var c := at(i)
		var open := bool(s.open)
		var col: Color = s.col
		var sel := i == picked
		if sel:
			var pulse := 0.5 + 0.5 * sin(_t * 4.0)
			draw_circle(c, _r() + 9.0 + pulse * 4.0, Color(GOLD, 0.22 + 0.12 * pulse))
		draw_circle(c, _r() + 3.0, GOLD if sel else (Color(1, 1, 1, 0.75) if open else Color(1, 1, 1, 0.25)))
		draw_circle(c, _r(), col.darkened(0.3) if open else Color(0.13, 0.14, 0.13))
		if open:
			draw_circle(c + Vector2(-7, -8), _r() * 0.5, Color(col.lightened(0.25), 0.45))
			var ini := str(s.name).substr(0, 1)
			var ifs := int(34 * _k())
			var w := tfont.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, ifs).x
			draw_string_outline(tfont, c + Vector2(-w / 2.0, ifs * 0.35), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, ifs, 5, Color(0, 0, 0, 0.7))
			draw_string(tfont, c + Vector2(-w / 2.0, ifs * 0.35), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, ifs, Color.WHITE)
		else:
			# a padlock: the body and its shackle
			draw_rect(Rect2(c.x - 10, c.y - 3, 20, 15), Color(1, 1, 1, 0.5))
			draw_arc(c + Vector2(0, -3), 7.0, PI, TAU, 12, Color(1, 1, 1, 0.5), 3.0, true)
		# Her place beside the stop (on the roomier side), the stars under the name.
		var right := c.x < size.x * 0.5
		var room := (size.x - c.x if right else c.x) - _r() - 16.0
		if _wide():
			room = (size.x - _r() * 2.0 - 80.0) / n_gaps * 2.0 - 20.0   # every second name shares a line
		var label := "%d · %s" % [i + 1, str(s.place)]   # the game passes it translated
		var fs := _fit(font, label, int(25 * _k()), room - 16.0)
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := Vector2(c.x + _r() + 12.0 if right else c.x - _r() - 12.0 - tw, c.y - 2.0)
		if _wide():
			# under / over all the stops in turn, so a name never runs into the next stop
			tp = Vector2(clampf(c.x - tw / 2.0, 4.0, size.x - tw - 4.0), low_y + _r() + 26.0 if i % 2 == 0 else high_y - _r() - 34.0)
			draw_line(Vector2(c.x, c.y + _r() + 3.0) if i % 2 == 0 else Vector2(c.x, high_y - _r() - 8.0),
				Vector2(c.x, low_y + _r() + 6.0) if i % 2 == 0 else Vector2(c.x, c.y - _r() - 3.0), Color(1, 1, 1, 0.25), 2.0)
		var tc := (GOLD if sel else Color("f3e6c8")) if open else Color(1, 1, 1, 0.8)
		# §19f: no plate behind the name (one each until 2026-12-24); a gold line under the picked one
		if sel:
			draw_line(Vector2(tp.x, tp.y + 34.0), Vector2(tp.x + maxf(tw, 70.0), tp.y + 34.0), Color(GOLD, 0.9), 3.0)
		draw_string_outline(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.85))
		draw_string(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
		var sx := tp.x + 10.0 if (right or _wide()) else tp.x + tw - 10.0 - 48.0
		for k in 3:
			_star(Vector2(sx + k * 24.0, tp.y + 19.0), 10.0, GOLD if k < int(s.stars) else Color(1, 1, 1, 0.2 if open else 0.1))

func _star(centre: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + k * PI / 5.0
		pts.append(centre + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)

extends Control

## Rust Pilot: before a mission that begins outside the city wall you see the city from above and choose your way in (pack 6).
## Three marks on the wall, a line to each name; the one you picked tells who guards it and what lies behind it. GO, or the
## same mark once more, takes it. Mouse, finger, 1 2 3 / arrows / Enter, gamepad.

const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const AMBER := Color("ffb347")
const BONE := Color("eef3f2")
const RED := Color("ff4a36")
const YELLOW := Color("ffd84a")
const GO := Color("2bd46a")
const INK := Color("07090c")

var game
var at := 0
var t := 0.0
var go: Button
var back: Button
var _held := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func _ready() -> void:
	go = Button.new()
	go.name = "Go"
	go.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = GO if st != "pressed" else GO.darkened(0.2)
		sb.set_corner_radius_all(46)
		go.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		go.add_theme_color_override(k, INK)
	go.pressed.connect(_take)
	add_child(go)
	back = Button.new()
	back.name = "Home"
	back.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus"]:
		back.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	back.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	back.add_theme_constant_override("outline_size", 8)
	back.pressed.connect(func(): game.on_home())
	add_child(back)
	resized.connect(_place)

func open() -> void:
	t = 0.0
	at = 0
	visible = true
	go.text = tr("GO IN")
	back.text = "🏠 " + tr("Home")
	_place()
	if not go.has_node("PlayPlate"):                         # the same look as PLAY, START and RESUME
		go.set_meta("go", true)
		go.custom_minimum_size = go.size
		game.home.dress_play(go)

func _u() -> float:
	return minf(size.y / 720.0, size.x / 1000.0) if size.x > size.y else minf(size.x / 620.0, size.y / 1100.0)

func _inset() -> Vector2:
	return Vector2(maxf(30.0, size.x * 0.03), maxf(22.0, size.y * 0.03))

func _place() -> void:
	if go == null:
		return
	var u := _u()
	go.add_theme_font_size_override("font_size", int(38 * maxf(u, 0.8)))
	back.add_theme_font_size_override("font_size", int(28 * maxf(u, 0.8)))
	go.size = Vector2(minf(size.x * 0.5, 330.0 * maxf(u, 0.8)), maxf(72.0, 88.0 * u))
	go.position = Vector2((size.x - go.size.x) * 0.5, size.y - go.size.y - _inset().y - 4.0)
	back.size = Vector2(back.get_minimum_size().x + 20.0, maxf(64.0, 66.0 * u))
	back.position = Vector2(_inset().x - 8.0, _inset().y - 10.0)

func _take() -> void:
	if visible and t > 0.3:
		visible = false
		game.on_entry(at)

func _pick(i: int) -> void:
	i = clampi(i, 0, 2)
	if i == at:
		return
	at = i
	game.sound_tap()

func _process(dt: float) -> void:
	if is_visible_in_tree():
		t += dt
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and t > 0.3:
		var best := -1
		var near := 120.0 * maxf(_u(), 0.7)
		for i in 3:
			var d: float = minf(_spot(i).distance_to(e.position), minf(_tag(i).distance_to(e.position), _tag(i).lerp(_spot(i), 0.5).distance_to(e.position)))
			if d < near:
				near = d
				best = i
		if best == at:
			_take()
		elif best >= 0:
			_pick(best)
		accept_event()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or t < 0.3:
		return
	var side := [2, 0, 1]                                     # from left to right on the picture
	if e is InputEventKey and e.pressed and not e.echo or e is InputEventJoypadButton and e.pressed or e is InputEventJoypadMotion:
		if e is InputEventJoypadMotion:
			if e.axis != JOY_AXIS_LEFT_X:
				return
			var now := signf(e.axis_value) if absf(e.axis_value) > 0.6 else 0.0
			if now != 0.0 and now != _held:
				_step(int(now))
			_held = now
			return
		if e is InputEventKey and e.keycode in [KEY_1, KEY_2, KEY_3]:
			_pick(side[e.keycode - KEY_1])
		elif e.is_action_pressed("ui_left") or e is InputEventKey and e.keycode == KEY_A:
			_step(-1)
		elif e.is_action_pressed("ui_right") or e is InputEventKey and e.keycode == KEY_D:
			_step(1)
		elif e.is_action_pressed("ui_accept"):
			_take()
		else:
			return
		get_viewport().set_input_as_handled()

func _step(d: int) -> void:
	var order := _order()
	_pick(order[clampi(order.find(at) + d, 0, 2)])

func _order() -> Array:
	var l := [0, 1, 2]
	l.sort_custom(func(a, b): return _spot(a).x < _spot(b).x)
	return l

## Where way i is on the screen.
func _spot(i: int) -> Vector2:
	return game.world.spot(game.engine.map.gates[i].in + Vector3(0, 6.0, 0)) + game.box.position

## Its name hangs over it, inside the screen and clear of the others.
func _tag(i: int) -> Vector2:
	var u := _u()
	var p := _spot(i) + Vector2(0, -118.0 * u)
	var order := _order()
	var half := size.x / 6.0 if size.x > size.y else 100.0 * u
	p.x = clampf(p.x, half, size.x - half)
	if size.x <= size.y:                                     # a tall screen: the names stand one over the other
		p.y = _spot(i).y - (90.0 + 74.0 * order.find(i)) * u
	else:                                                    # straight over its mark, unless a neighbour stands there too
		var n := order.find(i)
		for other in [n - 1, n + 1]:
			if other >= 0 and other < 3:
				var q := _spot(order[other])
				if absf(q.y - _spot(i).y) < 60.0 * u and absf(q.x - _spot(i).x) < half * 1.25:
					p.x = clampf(p.x + signf(n - other) * (half * 1.25 - absf(q.x - _spot(i).x)) * 0.5, half, size.x - half)
	return p

func _fit(f: Font, s: String, fs: float, w: float) -> int:
	var k := int(fs)
	while k > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x > w:
		k -= 1
	return k

func _say(f: Font, p: Vector2, s: String, fs: float, c: Color, w: float) -> void:
	var k := _fit(f, s, fs, w)
	draw_string_outline(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w, k, maxi(5, int(k * 0.3)), Color(0, 0, 0, 0.8 * c.a))
	draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w, k, c)

func _draw() -> void:
	if game == null or game.engine == null or game.engine.map.gates.size() < 3:
		return
	var f := get_theme_default_font()
	var u := _u()
	var a := clampf(t * 2.5, 0.0, 1.0)
	var c0 := Color(INK, 0.0)
	var c1 := Color(INK, 0.86)
	var h := size.y * 0.24
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h)]), PackedColorArray([c1, c1, c0, c0]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - h * 1.5), Vector2(size.x, size.y - h * 1.5), size, Vector2(0, size.y)]), PackedColorArray([c0, c0, c1, c1]))
	_say(f, Vector2(size.x * 0.5, _inset().y + 56.0 * u if size.x > size.y else back.position.y + back.size.y + 62.0 * u), tr("YOUR WAY IN"), 62.0 * u, Color(BONE, a), size.x - 2.0 * (back.size.x + _inset().x) - 20.0 if size.x > size.y else size.x * 0.9)
	for i in 3:
		var on: bool = i == at
		var c := AMBER if on else BONE
		var p := _spot(i)
		var q := _tag(i)
		var k := clampf(t * 3.0 - 0.4 * _order().find(i), 0.0, 1.0)
		var r := (17.0 + (4.0 * sin(t * 5.0) if on else 0.0)) * u
		draw_line(q + Vector2(0, 14 * u), p - Vector2(0, r), Color(0, 0, 0, 0.6 * k), 6.0 * u)
		draw_line(q + Vector2(0, 14 * u), p - Vector2(0, r), Color(c, k), 2.6 * u)
		draw_arc(p, r, 0.0, TAU, 28, Color(0, 0, 0, 0.6 * k), 8.0 * u)
		draw_arc(p, r, 0.0, TAU, 28, Color(c, k), 4.0 * u)
		if on:
			draw_circle(p, r * 0.45, Color(c, k))
		_say(f, q, tr(Data.WAYS_IN[i].name), (34.0 if on else 27.0) * u, Color(c, k * (1.0 if on else 0.85)), size.x / 3.0 - 16.0 if size.x > size.y else size.x * 0.6)
	var y := go.position.y - 54.0 * u                          # what the picked one means
	var way: Dictionary = Data.WAYS_IN[at]
	for i in 2:
		var s: String = tr(way.guard if i == 0 else way.gift)
		var c := RED if i == 0 else YELLOW
		var w := size.x * (0.44 if size.x > size.y else 0.86)
		var k := _fit(f, s, 26.0 * u, w - 40.0 * u)
		var long := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x
		var o := Vector2((size.x - long) * 0.5 + 16.0 * u, y + i * 34.0 * u)
		var m := o + Vector2(-24, -9) * u
		if i == 0:
			for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
				draw_line(m - d * 8.0 * u, m + d * 8.0 * u, Color(c, a), 4.0 * u)
		else:
			draw_rect(Rect2(m - Vector2(7, 7) * u, Vector2(14, 14) * u), Color(c, a))
		draw_string_outline(f, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, k, 8, Color(0, 0, 0, 0.8 * a))
		draw_string(f, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, k, Color(BONE, a))

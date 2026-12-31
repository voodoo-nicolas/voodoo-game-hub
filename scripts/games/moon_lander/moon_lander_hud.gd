extends Control

## Moon Lander RELOADED's readouts, drawn over the 3D view: fuel and hull, the three numbers that decide a landing
## (each with a tick or a warning, never colour alone), wind, the task, an arrow to it, what a pad pays, the way
## the lander is falling, a small map, what lies below when that is off the picture, and the words for what just happened. Reads the engine, changes nothing.

const HomeKit = preload("res://scripts/games/moon_lander/home_kit.gd")
const Rules = preload("res://scripts/games/moon_lander/moon_lander_reloaded.gd")
const OK := Color("7dffa0")
const BAD := Color("ff6a5a")
const SOFT := Color(0.86, 0.9, 1.0)
const GOLD := Color("ffc94a")
const ICE := Color("6fd0ff")

var e
var world                         # moon_lander_world.gd
var show_path := true
var dev := false                  # the testing panel was used
var head := ""                    # top middle: the clock, or score and landers
var top := 96.0                   # room for the pause button's row
var bottom := 300.0               # room the thumbs need (upright phones)
var big := ""                     # the banner
var big_sub := ""
var big_col := Color.WHITE
var big_t := 0.0
var hit := 0.0                    # red at the edges after a hit
var _map := PackedVector2Array()  # the ground line of the small map
var _map_of = null
var _map_box := Rect2()           # where it stands
var _map_y := Vector2.ZERO        # the heights it shows (engine units, top and bottom)
var _scope := 0.0                 # 0..1: how far the "what is below" picture is in
var _t := 0.0
## The two maps are children of the same kind that draw only their part, every third / second frame (they cost more
## than the words, and a weak phone feels it).
var part := ""
var _parts: Array = []
var _frame := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	if part != "":
		return
	for p in ["mini", "below"]:
		var c: Control = get_script().new()
		c.part = p
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_parts.append(c)

func _tick_parts() -> void:
	_frame += 1
	for c in _parts:
		for k in ["e", "world", "_t", "_scope", "top", "bottom"]:
			c.set(k, get(k))
	_parts[1].visible = _scope > 0.01
	if _frame % 3 == 0:
		_parts[0].queue_redraw()
	if _frame % 2 == 0:
		_parts[1].queue_redraw()

func say(text: String, sub: String = "", col: Color = Color.WHITE, secs: float = 2.2) -> void:
	big = text
	big_sub = sub
	big_col = col
	big_t = secs

func tick(dt: float) -> void:
	_t += dt
	big_t = maxf(0.0, big_t - dt)
	hit = maxf(0.0, hit - dt * 2.2)
	if e != null and world != null:
		_scope = move_toward(_scope, 1.0 if _blind() else 0.0, dt * 4.0)
		if not _parts.is_empty():
			_tick_parts()
	queue_redraw()

## The ground right under the lander is off the picture (or under the thumbs).
func _blind() -> bool:
	if e.state != "flying" or not e.docked.is_empty():
		return false
	var y: float = world.on_screen(Vector2(e.pos.x, e.ground_at(e.pos.x))).y
	return y > size.y - (56.0 if size.x > size.y else bottom - 20.0)

func _font() -> Font:
	return get_theme_font("font", "Label")

func _text(at: Vector2, s: String, fs: int, col: Color, w: float = -1.0, al: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string_outline(_font(), at, s, al, w, fs, maxi(4, int(fs / 4.0)), Color(0.01, 0.02, 0.06, 0.8 * col.a))
	draw_string(_font(), at, s, al, w, fs, col)

## One line across the middle, as big as fits.
func _middle(y: float, s: String, fs: int, col: Color, room: float) -> void:
	while fs > 16 and _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 2
	_text(Vector2(0, y), s, fs, col, size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	if e == null or world == null:
		return
	var s := size
	var wide := s.x > s.y
	var u := clampf(s.x / 600.0, 0.85, 1.1)
	if part != "":
		if part == "mini":
			_mini(s, u)
		elif _scope > 0.01:
			_below(s, u, wide)
		return
	if hit > 0.0:
		var c := Color(1.0, 0.15, 0.1, hit * 0.42)
		var o := Color(c, 0.0)
		var b := 110.0
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(b, 0), Vector2(b, s.y), Vector2(0, s.y)]), PackedColorArray([c, o, o, c]))
		draw_polygon(PackedVector2Array([Vector2(s.x - b, 0), Vector2(s.x, 0), s, Vector2(s.x - b, s.y)]), PackedColorArray([o, c, c, o]))
	if e.state in ["flying", "landed"]:
		_draw_world_marks(s)
	_middle(66.0, head, 42, Color.WHITE, s.x - 240.0)
	if dev:
		_middle(90.0, "DEV", 20, Color("ff4f9a"), 200.0)
	_bars(Vector2(20, top), u)
	_task(s, wide)
	if big_t > 0.0 and big != "":
		var a := clampf(big_t * 3.0, 0.0, 1.0)
		var y := s.y * (0.44 if not wide else 0.36)     # under the lander, where a flight starts
		_middle(y, big, 62, Color(big_col, a), s.x - 60.0)
		if big_sub != "":
			_middle(y + 46.0, big_sub, 30, Color(SOFT, a), s.x - 60.0)
	elif e.state == "flying" and e.fuel < e.max_fuel() * 0.2 and e.mode != "race" and fmod(_t, 0.9) < 0.6:
		_middle(s.y * 0.44, tr("Out of fuel!") if e.fuel <= 0.0 else tr("Fuel is low"), 36, BAD, s.x - 60.0)

func _bars(o: Vector2, u: float) -> void:
	var w := 190.0 * u
	var fs := int(24 * u)
	var row := 31.0 * u
	var y := o.y
	if e.mode != "race":
		_bar(Vector2(o.x, y), w, e.fuel / e.max_fuel(), GOLD, tr("Fuel"), fs)
		y += row
	_bar(Vector2(o.x, y), w, e.hull / e.max_hull(), ICE, tr("Hull"), fs)
	y += row + 4.0
	var rel: float = e.vel.x
	# words, not arrows: the app's small web font has no arrow letters
	for q in [["Down: %d", e.vel.y, e.safe_vy()], ["Sideways: %d", absf(rel), e.safe_vx()], ["Tilt: %d°", rad_to_deg(absf(e.angle)), rad_to_deg(e.safe_tilt())]]:
		var good: bool = q[1] <= q[2]
		_mark(Vector2(o.x + fs * 0.45, y + fs * 0.62), fs * 0.36, good)
		_text(Vector2(o.x + fs * 1.25, y + fs), tr(q[0]) % int(maxf(0.0, q[1])), fs, OK if good else BAD)
		y += row
	if float(e.world().wind) > 0.0:
		var wv: float = e.wind_now()
		var x := o.x + 6.0
		var n := clampi(int(ceil(absf(wv) / 5.0)), 1, 4)
		for i in n:
			var cx := x + (i if wv > 0 else n - 1 - i) * 15.0 * u + 8.0
			var d := 7.0 * u * (1.0 if wv >= 0 else -1.0)
			draw_polyline(PackedVector2Array([Vector2(cx - d, y + 6), Vector2(cx + d, y + 15), Vector2(cx - d, y + 24)]), Color(SOFT, 0.95), 4.0)
		_text(Vector2(x + n * 15.0 * u + 18.0, y + fs), tr("Wind"), fs - 3, Color(SOFT, 0.8))

## A tick or a warning sign, drawn (not every phone has the letters).
func _mark(c: Vector2, r: float, good: bool) -> void:
	if good:
		var p := PackedVector2Array([c + Vector2(-r, 0), c + Vector2(-r * 0.25, r * 0.8), c + Vector2(r * 1.1, -r * 0.9)])
		draw_polyline(p, Color(0, 0, 0, 0.7), 8.0)
		draw_polyline(p, OK, 4.0)
	else:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r * 1.3, r), c + Vector2(-r * 1.3, r)]), BAD)
		draw_rect(Rect2(c + Vector2(-1.5, -r * 0.5), Vector2(3, r * 0.75)), Color(0.15, 0.02, 0.02))
		draw_rect(Rect2(c + Vector2(-1.5, r * 0.45), Vector2(3, 3)), Color(0.15, 0.02, 0.02))

func _bar(o: Vector2, w: float, k: float, col: Color, name_: String, fs: int) -> void:
	k = clampf(k, 0.0, 1.0)
	var h := 14.0
	var y := o.y + 5.0
	draw_rect(Rect2(o.x - 2, y - 2, w + 4, h + 4), Color(0.01, 0.02, 0.06, 0.6))
	draw_rect(Rect2(o.x, y, w, h), Color(1, 1, 1, 0.13))
	draw_rect(Rect2(o.x, y, w * k, h), col if k > 0.25 else (BAD if fmod(_t, 0.5) < 0.3 else col))
	draw_rect(Rect2(o.x, y, w * k, 4.0), Color(1, 1, 1, 0.35))
	_text(Vector2(o.x + w + 12.0, y + h), name_, fs - 3, Color(SOFT, 0.85))

func _task(s: Vector2, wide: bool) -> void:
	if e.state != "flying":
		return
	var t := task_text()
	if t == "" or (big_t > 0.0 and big_sub == t):
		return
	_middle(s.y - (30.0 if wide else bottom), t, 30, Color.WHITE, s.x - (560.0 if wide else 60.0))

func task_text() -> String:
	match e.mission:
		"collect": return tr("Crystals %d / %d") % [e.got, e.need] if e.got < e.need else tr("Now land on any pad")
		"rescue":
			if e.aboard > 0:
				return tr("%d aboard: fly them to the base") % e.aboard if e.aboard >= e.SEATS or e.got + e.aboard >= e.need else tr("%d aboard, %d still waiting") % [e.aboard, e.need - e.got - e.aboard]
			return tr("Pick up the crew: %d / %d") % [e.got, e.need]
		"cargo": return tr("Bring the crate to the base") if e.cargo > 0 else tr("Fetch the crates: %d / %d") % [e.got, e.need]
		"race": return tr("Gate %d / %d") % [e.gate_i + 1, e.gates.size()] if e.gate_i < e.gates.size() else tr("Now land on any pad")
		"precision": return tr("Land on the ×5 pad")
		"fuel": return tr("Little fuel: reach the ×5 pad")
	return tr("Land on any pad") if e.mode == "campaign" else ""

func _draw_world_marks(s: Vector2) -> void:
	# what each pad pays
	for i in e.pads.size():
		var p: Dictionary = e.pads[i]
		var at: Vector2 = world.on_screen(Vector2((p.x0 + p.x1) / 2.0, p.y + 34.0))
		if Rect2(Vector2.ZERO, s).has_point(at):
			var on: bool = e.mission in ["land", "collect", "race"] or e.goal_pad == i
			_text(at + Vector2(-60, 10), "×%d" % p.mult, 30, OK if on else Color(SOFT, 0.75), 120, HORIZONTAL_ALIGNMENT_CENTER)
	if e.state != "flying":
		return
	if e.docked.is_empty() and _scope < 1.0 and e.altitude() > 50.0:      # the spot right under it
		var from: Vector2 = world.on_screen(e.pos + Vector2(0, 26))
		var to: Vector2 = world.on_screen(Vector2(e.pos.x, e.ground_at(e.pos.x)))
		var c := Color(1, 1, 1, 0.3 * (1.0 - _scope))
		draw_line(from, to, c, 2.0)
		draw_line(to - Vector2(16, 0), to + Vector2(16, 0), Color(c, c.a * 2.4), 4.0)
	if show_path and e.docked.is_empty():
		var i := 0
		for q in e.path_ahead():
			i += 1
			if i % 2 == 0:
				var c: Vector2 = world.on_screen(q)
				draw_rect(Rect2(c - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1, 1, 1, 0.75 - i * 0.04))
	# the way to go
	var g: Dictionary = e.goal()
	if g.is_empty() or not e.docked.is_empty():
		return
	var a: Vector2 = world.on_screen(g.pos)
	var m: Vector2 = world.on_screen(e.pos)
	var foot: float = (90.0 if s.x > s.y else bottom + 50.0) + _scope * 130.0
	var room := Rect2(Vector2(54, top + 236.0), s - Vector2(108, top + 236.0 + foot))
	var col := {"crystal": ICE, "person": Color("ffb45a"), "crate": Color("ffb45a"), "gate": GOLD}.get(g.kind, OK) as Color
	var seen := Rect2(Vector2(40, 60), s - Vector2(80, 60.0 + (50.0 if s.x > s.y else bottom)))
	if not seen.has_point(a) or (_scope > 0.5 and a.y > room.end.y):
		var d := (a - m).normalized()
		var at := Vector2(clampf(a.x, room.position.x, room.end.x), clampf(a.y, room.position.y, room.end.y))
		var n := Vector2(-d.y, d.x)
		var k := 1.0 + 0.12 * sin(_t * 6.0)
		for q in [[1.35, Color(0.01, 0.02, 0.06, 0.8)], [1.0, col]]:
			var r: float = 24.0 * k * q[0]
			draw_colored_polygon(PackedVector2Array([at + d * r, at - d * r * 0.7 + n * r * 0.8, at - d * r * 0.3, at - d * r * 0.7 - n * r * 0.8]), q[1])
		_text(at - d * 48.0 + Vector2(-60, 9), "%d" % int(e.pos.distance_to(g.pos) / 10.0), 24, Color(col, 0.95), 120, HORIZONTAL_ALIGNMENT_CENTER)

## A filled piece of ground from its top line down to `floor_y` (triangles: any line will do, a polygon may not).
func _ground(line: PackedVector2Array, floor_y: float, col: Color) -> void:
	if line.size() < 2:
		return
	var pts := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in line.size():
		pts.append(line[i])
		pts.append(Vector2(line[i].x, floor_y))
		if i > 0:
			var k := i * 2
			idx.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, PackedColorArray([col]))

const EARTH := Color("5b6894")
const DARK := Color(0.01, 0.02, 0.06, 0.66)

func _goal_pad(i: int) -> bool:
	return e.mission in ["land", "collect", "race"] or i == e.goal_pad

## Where the meteor on its way comes down (x), or -1.
func _meteor_at() -> float:
	var m: Dictionary = e.meteor() if e.state == "flying" else {}
	return m.to.x if not m.is_empty() and m.k < 1.0 else -1.0

func _on_map(p: Vector2) -> Vector2:
	return Vector2(_map_box.position.x + p.x / e.size.x * _map_box.size.x,
		clampf(remap(p.y, _map_y.x, _map_y.y, _map_box.position.y, _map_box.end.y), _map_box.position.y + 7.0, _map_box.end.y))

## The whole map, small, top right: as wide as it is high (until 2026-12-30 it was squeezed flat: the owner found it
## unclear). Solid ground, the pads you can use in green with a flag, what is still to fetch, the frame of the
## picture you see, a line to the next goal and the lander as a white arrowhead.
func _mini(s: Vector2, u: float) -> void:
	var w := 250.0 * u
	if _map_of != e.terrain or not is_equal_approx(_map_box.size.x, w) or not is_equal_approx(_map_box.end.x, s.x - 20.0):
		_map_of = e.terrain
		var low := 0.0
		for p in e.terrain:
			low = maxf(low, p.y)
		_map_y = Vector2(maxf(0.0, e.highest_point() - 420.0), low + 90.0)
		_map_box = Rect2(s.x - w - 20.0, top, w, clampf((_map_y.y - _map_y.x) * w / e.size.x, 130.0 * u, 200.0 * u))
		_map = PackedVector2Array()
		for i in range(0, e.terrain.size(), 2):
			_map.append(_on_map(e.terrain[i]))
	var b := _map_box
	draw_rect(b, DARK)
	_ground(_map, b.end.y, EARTH)
	draw_polyline(_map, Color(SOFT, 0.95), 2.5)
	# the part you see
	var v: Rect2 = world.view_rect()
	var a := _on_map(v.position)
	var z := _on_map(v.end)
	a.x = maxf(a.x, b.position.x)
	z.x = minf(z.x, b.end.x)
	draw_rect(Rect2(a, z - a), Color(1, 1, 1, 0.10))
	draw_rect(Rect2(a, z - a), Color(1, 1, 1, 0.45), false, 1.5)
	var me := _on_map(e.pos)
	var g: Dictionary = e.goal() if e.state == "flying" else {}
	if not g.is_empty():
		draw_dashed_line(me, _on_map(g.pos), Color(1, 1, 1, 0.55), 2.0, 6.0)
	for i in e.pads.size():
		var p: Dictionary = e.pads[i]
		var on := _goal_pad(i)
		var c: Color = OK if on else Color(SOFT, 0.6)
		var l := _on_map(Vector2(p.x0, p.y))
		var r := _on_map(Vector2(p.x1, p.y))
		draw_line(l - Vector2(2, 0), r + Vector2(2, 0), DARK, 9.0)
		draw_line(l - Vector2(1, 0), r + Vector2(1, 0), c, 6.0)
		if on:                         # a flag
			var f := (l + r) / 2.0
			draw_line(f, f - Vector2(0, 18), OK, 2.5)
			draw_colored_polygon(PackedVector2Array([f - Vector2(0, 19), f + Vector2(12, -14), f - Vector2(0, 9)]), OK)
	for q in e.zones:
		if q.wait > 0 or q.crate > 0:
			_spot(_on_map(Vector2((q.x0 + q.x1) / 2.0, q.y)) - Vector2(0, 6), "person" if q.wait > 0 else "crate", 1.0)
	for it in e.items:
		if not it.taken and it.kind in ["crystal", "fuel"]:
			_spot(_on_map(it.pos), it.kind, 1.0)
	for i in range(mini(e.gate_i + 1, e.gates.size() - 1), e.gate_i - 1, -1):
		if i >= 0 and i < e.gates.size():
			draw_arc(_on_map(e.gates[i].pos), 8.0 if i == e.gate_i else 5.0, 0.0, TAU, 18, Color(GOLD, 1.0 if i == e.gate_i else 0.5), 3.0)
	for q in e.wells:
		draw_arc(_on_map(q.pos), 7.0, 0.0, TAU, 16, Color("c78aff"), 2.5)
	var mx := _meteor_at()
	if mx >= 0.0 and fmod(_t, 0.3) < 0.2:
		_cross(_on_map(Vector2(mx, e.ground_at(mx))), 6.0)
	if not g.is_empty():
		draw_arc(_on_map(g.pos), 11.0 + 2.5 * sin(_t * 6.0), 0.0, TAU, 20, Color.WHITE, 2.0)
	_arrowhead(me, e.angle, 1.0)

## Something to fetch: a crystal is a diamond, a can stands up, a person has a head, a crate is square.
func _spot(at: Vector2, kind: String, k: float) -> void:
	for q in [[k * 1.35, DARK], [k, {"crystal": ICE, "fuel": GOLD}.get(kind, Color("ffb45a"))]]:
		var r: float = 7.0 * q[0]
		match kind:
			"crystal": draw_colored_polygon(PackedVector2Array([at - Vector2(0, r), at + Vector2(r * 0.75, 0), at + Vector2(0, r), at - Vector2(r * 0.75, 0)]), q[1])
			"fuel": draw_rect(Rect2(at - Vector2(r * 0.6, r * 0.85), Vector2(r * 1.2, r * 1.7)), q[1])
			"person":
				draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.75, r), at + Vector2(0, -r * 0.5), at + Vector2(r * 0.75, r)]), q[1])
				draw_circle(at - Vector2(0, r * 0.75), r * 0.5, q[1])
			_: draw_rect(Rect2(at - Vector2(r, r) * 0.75, Vector2(r, r) * 1.5), q[1])

func _cross(at: Vector2, r: float) -> void:
	for q in [[7.0, DARK], [3.5, BAD]]:
		draw_line(at - Vector2(r, r), at + Vector2(r, r), q[1], q[0])
		draw_line(at + Vector2(-r, r), at + Vector2(r, -r), q[1], q[0])

func _arrowhead(at: Vector2, turn: float, k: float) -> void:
	for q in [[1.5, Color(0.01, 0.02, 0.06, 0.95)], [1.0, Color.WHITE]]:
		var p := PackedVector2Array()
		for v in [Vector2(0, -11), Vector2(8, 8), Vector2(0, 4), Vector2(-8, 8)]:
			p.append(at + (v * k * q[0]).rotated(turn))
		draw_colored_polygon(p, q[1])

## What lies under the lander when that is off the picture (owner 2026-12-30: "flying blind"): the ground below it,
## left and right of it, with the pads, and a mark where it comes down as it moves now.
const BELOW_WIDE := 760.0
func _below(s: Vector2, u: float, wide: bool) -> void:
	var w := minf(330.0 * u, s.x - 60.0)
	var h := 118.0 * u
	var al := _scope
	var b := Rect2((s.x - w) / 2.0, s.y - (78.0 if wide else bottom + 48.0) - h + (1.0 - al) * 30.0, w, h)
	var k := w / BELOW_WIDE
	var here: float = e.ground_at(e.pos.x)
	var y0 := b.position.y + h * 0.66 - here * k          # the ground right below always at the same height
	var x0: float = b.get_center().x - e.pos.x * k
	var line := PackedVector2Array()
	var n := 48
	for i in n + 1:
		var x := b.position.x + w * i / n
		line.append(Vector2(x, clampf(y0 + e.ground_at((x - x0) / k) * k, b.position.y + 3.0, b.end.y)))
	var l: float = clampf(x0, b.position.x, b.end.x)             # past the edge of the map there is nothing
	var r: float = clampf(x0 + e.size.x * k, b.position.x, b.end.x)
	draw_rect(b, Color(DARK, DARK.a * al))
	_ground(line, b.end.y, Color(EARTH, al))
	draw_polyline(line, Color(SOFT, al), 3.0)
	if l > b.position.x:
		draw_rect(Rect2(b.position, Vector2(l - b.position.x, h)), Color(0.01, 0.02, 0.06, al))
	if r < b.end.x:
		draw_rect(Rect2(r, b.position.y, b.end.x - r, h), Color(0.01, 0.02, 0.06, al))
	var mid := b.get_center().x
	for i in e.pads.size():
		var p: Dictionary = e.pads[i]
		var p0: float = maxf(x0 + p.x0 * k, b.position.x)
		var p1: float = minf(x0 + p.x1 * k, b.end.x)
		if p1 - p0 < 6.0:
			continue
		if y0 + p.y * k < b.position.y + 8.0:              # up on a rim, above this picture
			continue
		var py: float = clampf(y0 + p.y * k, b.position.y + 26.0, b.end.y - 4.0)
		var c := Color(OK if _goal_pad(i) else SOFT, al)
		draw_line(Vector2(p0, py), Vector2(p1, py), c, 7.0)
		_text(Vector2((p0 + p1) / 2.0 - 40.0, py - 8.0), "×%d" % p.mult, 22, c, 80, HORIZONTAL_ALIGNMENT_CENTER)
	for q in e.zones:
		var zx: float = x0 + (q.x0 + q.x1) / 2.0 * k
		if (q.wait > 0 or q.crate > 0) and y0 + q.y * k > b.position.y + 8.0 and zx > b.position.x + 8.0 and zx < b.end.x - 8.0:
			_spot(Vector2(zx, clampf(y0 + q.y * k, b.position.y + 20.0, b.end.y) - 9.0), "person" if q.wait > 0 else "crate", 1.3)
	for q in e.vents:
		var vx: float = x0 + q.x * k
		if vx > b.position.x + 8.0 and vx < b.end.x - 8.0 and y0 + q.y * k > b.position.y + 8.0:
			var vy: float = clampf(y0 + q.y * k, b.position.y + 24.0, b.end.y)
			draw_colored_polygon(PackedVector2Array([Vector2(vx - 5, vy), Vector2(vx, vy - 20.0), Vector2(vx + 5, vy)]), Color(ICE if q.kind == "ice" else BAD, al * (0.5 + 0.5 * e.vent_power(q))))
	var mx := _meteor_at()
	if mx >= 0.0 and absf(mx - e.pos.x) * k < w / 2.0 - 10.0 and fmod(_t, 0.3) < 0.2:
		_cross(Vector2(x0 + mx * k, clampf(y0 + e.ground_at(mx) * k, b.position.y + 10.0, b.end.y - 6.0)), 8.0)
	# straight down, and where it comes down as it moves now
	draw_dashed_line(Vector2(mid, b.position.y + 4.0), Vector2(mid, b.position.y + h * 0.66), Color(1, 1, 1, 0.75 * al), 2.0, 7.0)
	var fx: float = clampf(x0 + e.falls_to() * k, b.position.x + 12.0, b.end.x - 12.0)
	var fy: float = clampf(y0 + e.ground_at((fx - x0) / k) * k, b.position.y + 22.0, b.end.y - 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(fx, fy - 4), Vector2(fx - 9, fy - 20), Vector2(fx + 9, fy - 20)]), Color(1, 1, 1, al))
	_text(b.position + Vector2(10, 26), tr("Height: %d") % int(e.altitude() / 10.0), 22, Color(1, 1, 1, al))

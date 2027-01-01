extends Control

## Moon Lander RELOADED's readouts, drawn over the 3D view: fuel and hull, the three numbers that decide a landing
## (each with a tick or a warning, never colour alone), wind, the task, an arrow to it, what a pad pays, the way
## the lander is falling, the height over what lies below, a small map, and the words for what just happened. Reads the engine, changes nothing.
## (2026-12-30 to 31 a second picture in the middle showed the ground below; the owner: "it cannot be in the middle, remove it".)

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
var _bars_low := 0.0              # where the readouts on the left end
var _t := 0.0
## The map is a child of the same kind that draws only itself, every third frame (it costs more than the words, and a
## weak phone feels it).
var part := ""
var _parts: Array = []
var _frame := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	if part != "":
		return
	for p in ["mini"]:
		var c: Control = get_script().new()
		c.part = p
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_parts.append(c)

func _tick_parts() -> void:
	_frame += 1
	for c in _parts:
		for k in ["e", "world", "_t", "top", "bottom"]:
			c.set(k, get(k))
	if _frame % 3 == 0:
		_parts[0].queue_redraw()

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
		if not _parts.is_empty():
			_tick_parts()
	queue_redraw()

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
		_mini(s, u)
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
	y = _height(Vector2(o.x, y), fs, w)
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
		y += row
	_bars_low = y

## The distance sensor (owner 2026-12-31: "giving your altitude relative to the surface below"): how far the feet are from
## whatever lies straight below, pad, rock or lava. A beam that hits the ground, the metres, and a strip that empties over the last 100 m.
const NEAR := 100.0               # metres the strip shows
func _height(o: Vector2, fs: int, w: float) -> float:
	var m: float = e.altitude() / 10.0
	var over: String = e.liquid() if e.wet(e.pos.x) else ""
	var col := Color.WHITE
	if over != "":
		col = BAD if fmod(_t, 0.6) < 0.4 or m > 30.0 else Color("ffb45a")
	var big_ := fs + 6
	var c := Vector2(o.x + fs * 0.45, o.y + big_ * 0.55)
	var r := fs * 0.42
	for q in [[Color(0, 0, 0, 0.7), 7.0], [col, 3.0]]:
		draw_line(c + Vector2(-r, r * 1.1), c + Vector2(r, r * 1.1), q[0], q[1])
		draw_line(c + Vector2(0, -r * 1.2), c + Vector2(0, r * 0.2), q[0], q[1])
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, 0), c + Vector2(r * 0.6, 0), c + Vector2(0, r * 0.85)]), col)
	_text(Vector2(o.x + fs * 1.25, o.y + big_), tr({"lava": "Lava: %d m", "acid": "Acid: %d m"}.get(over, "Height: %d m")) % int(m), big_, col)
	var y := o.y + big_ + 9.0
	var k := clampf(m / NEAR, 0.0, 1.0)
	draw_rect(Rect2(o.x - 2, y - 2, w + 4, 9), Color(0.01, 0.02, 0.06, 0.6))
	draw_rect(Rect2(o.x, y, w, 5), Color(1, 1, 1, 0.13))
	draw_rect(Rect2(o.x, y, w * k, 5), Color(col, 0.9))
	for i in range(1, 4):
		draw_rect(Rect2(o.x + w * i / 4.0 - 1.0, y, 2, 5), Color(0.01, 0.02, 0.06, 0.8))
	return y + 13.0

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
		var line := s.y - (30.0 if s.x > s.y else bottom) - 10.0      # the task's words stand there
		if absf(at.y - line) < 34.0:
			at.y = line + 38.0
		if Rect2(Vector2.ZERO, s).has_point(at):
			var on: bool = e.mission in ["land", "collect", "race"] or e.goal_pad == i
			_text(at + Vector2(-60, 10), "×%d" % p.mult, 30, OK if on else Color(SOFT, 0.75), 120, HORIZONTAL_ALIGNMENT_CENTER)
	if e.state != "flying":
		return
	if e.docked.is_empty() and e.altitude() > 50.0:      # the spot right under it
		var from: Vector2 = world.on_screen(e.pos + Vector2(0, 26))
		var to: Vector2 = world.on_screen(Vector2(e.pos.x, e.ground_at(e.pos.x)))
		var c := Color(BAD, 0.55) if e.wet(e.pos.x) else Color(1, 1, 1, 0.3)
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
	var foot: float = (90.0 if s.x > s.y else bottom + 50.0)
	var head_ := maxf(_bars_low + 40.0, _map_low() + 44.0)
	var room := Rect2(Vector2(54, head_), s - Vector2(108, head_ + foot))
	var col := {"crystal": ICE, "person": Color("ffb45a"), "crate": Color("ffb45a"), "gate": GOLD}.get(g.kind, OK) as Color
	var seen := Rect2(Vector2(40, 60), s - Vector2(80, 60.0 + (50.0 if s.x > s.y else bottom)))
	if not seen.has_point(a):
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

func _map_low() -> float:
	return _parts[0]._map_box.end.y if not _parts.is_empty() else 0.0

## The whole map, top right, in true proportions. The ground in this world's colour, lava and acid as what they are, the
## pads you can use as green decks with what they pay, what is still to fetch, a line straight down from the lander and a
## mark where it comes down as it moves now, corners round the part you see, a dashed line to the next goal.
## (2026-12-31, owner: "make the one on the right a little better": bigger, framed, lava, ×2 ×3 ×5, the two lines down.)
func _mini(s: Vector2, u: float) -> void:
	var words := 0.0                 # the names of the two bars on the left keep their room (Spanish is longer)
	for n in ["Fuel", "Hull"]:
		words = maxf(words, _font().get_string_size(tr(n), HORIZONTAL_ALIGNMENT_LEFT, -1, int(24 * u) - 3).x)
	var w := minf(290.0 * u, s.x - 20.0 - (32.0 + 190.0 * u + words + 16.0))
	if _map_of != e.terrain or not is_equal_approx(_map_box.size.x, w) or not is_equal_approx(_map_box.end.x, s.x - 20.0) or not is_equal_approx(_map_box.position.y, top):
		_map_of = e.terrain
		var low := 0.0
		for p in e.terrain:
			low = maxf(low, p.y)
		if e.lake_y > 0.0:
			low = minf(low, e.lake_y + 60.0)
		_map_y = Vector2(maxf(0.0, e.highest_point() - 420.0), low + 90.0)
		_map_box = Rect2(s.x - w - 20.0, top, w, clampf((_map_y.y - _map_y.x) * w / e.size.x, 150.0 * u, 214.0 * u))
		_map = PackedVector2Array()
		for i in range(0, e.terrain.size(), 2):
			_map.append(_on_map(e.terrain[i]))
		var look: Dictionary = world.look
		_earth = Color(look.c2).lerp(Color(look.side), 0.3)
		_earth = _earth.lightened(maxf(0.0, 0.36 - _earth.get_luminance()))
	var b := _map_box
	draw_style_box(_frame_box(), b.grow(5.0))
	for i in range(1, 4):                   # a faint grid: a sense of distance
		var gx := b.position.x + b.size.x * i / 4.0
		draw_line(Vector2(gx, b.position.y), Vector2(gx, b.end.y), Color(1, 1, 1, 0.06), 1.0)
	var liquid: String = e.liquid()
	if liquid != "":
		var ly := _on_map(Vector2(0, e.lake_y)).y
		var lc := Color("ff5a14") if liquid == "lava" else Color("8cf02a")
		draw_rect(Rect2(b.position.x, ly, b.size.x, b.end.y - ly), lc.lerp(Color.WHITE, 0.08 + 0.08 * sin(_t * 3.0)))
		draw_line(Vector2(b.position.x, ly), Vector2(b.end.x, ly), lc.lightened(0.55), 2.0)
	_ground(_map, b.end.y, _earth)
	draw_polyline(_map, Color(1, 1, 1, 0.95), 2.0)
	for q in e.vents:
		var vp := _on_map(Vector2(q.x, q.y))
		draw_colored_polygon(PackedVector2Array([vp + Vector2(-3.5, 0), vp + Vector2(0, -8.0 - 9.0 * e.vent_power(q)), vp + Vector2(3.5, 0)]), ICE if q.kind == "ice" else (Color("ff8a3a") if q.kind == "lava" else Color("a8ff4a")))
	# corners round the part you see
	var v: Rect2 = world.view_rect()
	var a := _on_map(v.position)
	var z := _on_map(v.end)
	a = Vector2(clampf(a.x, b.position.x, b.end.x), maxf(b.position.y, a.y - 7.0 if a.y <= b.position.y + 7.0 else a.y))
	z.x = clampf(z.x, b.position.x, b.end.x)
	if z.y - a.y > 12.0:
		draw_rect(Rect2(a, z - a), Color(1, 1, 1, 0.07))
		for q in [[a, 1, 1], [Vector2(z.x, a.y), -1, 1], [Vector2(a.x, z.y), 1, -1], [z, -1, -1]]:
			draw_line(q[0], q[0] + Vector2(11.0 * q[1], 0), Color(1, 1, 1, 0.75), 2.0)
			draw_line(q[0], q[0] + Vector2(0, 11.0 * q[2]), Color(1, 1, 1, 0.75), 2.0)
	var me := _on_map(e.pos)
	var g: Dictionary = e.goal() if e.state == "flying" else {}
	if not g.is_empty():
		draw_dashed_line(me, _on_map(g.pos), Color(OK if g.kind == "pad" else GOLD, 0.7), 2.0, 6.0)
	if e.state == "flying" and e.docked.is_empty():
		var under := _on_map(Vector2(e.pos.x, e.ground_at(e.pos.x)))
		draw_line(me, under, Color(BAD if e.wet(e.pos.x) else Color.WHITE, 0.55), 1.5)
		var fx: float = e.falls_to()
		var f := _on_map(Vector2(fx, e.ground_at(fx))) - Vector2(0, 2)
		draw_colored_polygon(PackedVector2Array([f, f + Vector2(-6, -10), f + Vector2(6, -10)]), BAD if e.wet(fx) else Color.WHITE)
	var tags: Array = []
	for i in e.pads.size():
		var p: Dictionary = e.pads[i]
		var on := _goal_pad(i)
		var c: Color = OK if on else Color(SOFT, 0.7)
		var l := _on_map(Vector2(p.x0, p.y))
		var r := _on_map(Vector2(p.x1, p.y))
		draw_line(l - Vector2(3, 0), r + Vector2(3, 0), Color(DARK, 0.95), 9.0)
		draw_line(l - Vector2(2, 0), r + Vector2(2, 0), c, 5.0)
		var tag := Vector2(clampf((l.x + r.x) / 2.0, b.position.x + 16.0, b.end.x - 16.0), l.y - 7.0)
		if not g.is_empty() and g.kind == "pad" and absf(g.pos.x - (p.x0 + p.x1) / 2.0) < 2.0:
			tag.y -= 9.0                    # over the ring round the goal
		for t in tags:
			if absf(t.x - tag.x) < 30.0 and absf(t.y - tag.y) < 17.0:
				tag.y = t.y - 17.0
		tags.append(tag)
		_text(tag - Vector2(22, 0), "×%d" % p.mult, 19 if on else 16, c, 44, HORIZONTAL_ALIGNMENT_CENTER)
	for q in e.zones:
		if q.wait > 0 or q.crate > 0:
			_spot(_on_map(Vector2((q.x0 + q.x1) / 2.0, q.y)) - Vector2(0, 7), "person" if q.wait > 0 else "crate", 1.15)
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
		draw_arc(_on_map(g.pos), 12.0 + 2.5 * sin(_t * 6.0), 0.0, TAU, 20, Color.WHITE, 2.0)
	_arrowhead(me, e.angle, 1.15)

var _earth := Color("5b6894")
static var _box: StyleBoxFlat
static func _frame_box() -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.bg_color = Color(0.015, 0.03, 0.075, 0.90)
		_box.border_color = Color(0.62, 0.78, 1.0, 0.55)
		_box.set_border_width_all(2)
		_box.set_corner_radius_all(9)
	return _box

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

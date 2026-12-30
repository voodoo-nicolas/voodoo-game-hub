extends Control

## Moon Lander RELOADED's readouts, drawn over the 3D view: fuel and hull, the three numbers that decide a landing
## (each with a tick or a warning, never colour alone), wind, the task, an arrow to it, what a pad pays, the way
## the lander is falling, a small map, and the words for what just happened. Reads the engine, changes nothing.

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
var head := ""                    # top middle: the clock, or score and landers
var top := 96.0                   # room for the pause button's row
var bottom := 300.0               # room the thumbs need (upright phones)
var big := ""                     # the banner
var big_sub := ""
var big_col := Color.WHITE
var big_t := 0.0
var hit := 0.0                    # red at the edges after a hit
var _map := PackedVector2Array()
var _map_of = null
var _map_size := Vector2.ZERO
var _t := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func say(text: String, sub: String = "", col: Color = Color.WHITE, secs: float = 2.2) -> void:
	big = text
	big_sub = sub
	big_col = col
	big_t = secs

func tick(dt: float) -> void:
	_t += dt
	big_t = maxf(0.0, big_t - dt)
	hit = maxf(0.0, hit - dt * 2.2)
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
	if hit > 0.0:
		var c := Color(1.0, 0.15, 0.1, hit * 0.42)
		var o := Color(c, 0.0)
		var b := 110.0
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(b, 0), Vector2(b, s.y), Vector2(0, s.y)]), PackedColorArray([c, o, o, c]))
		draw_polygon(PackedVector2Array([Vector2(s.x - b, 0), Vector2(s.x, 0), s, Vector2(s.x - b, s.y)]), PackedColorArray([o, c, c, o]))
	if e.state in ["flying", "landed"]:
		_draw_world_marks(s)
	_middle(66.0, head, 42, Color.WHITE, s.x - 240.0)
	_bars(Vector2(20, top), u)
	_mini(s, u)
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
	var room := Rect2(Vector2(54, top + 210.0), s - Vector2(108, top + 210.0 + (90.0 if s.x > s.y else bottom + 50.0)))
	var col := {"crystal": ICE, "person": Color("ffb45a"), "crate": Color("ffb45a"), "gate": GOLD}.get(g.kind, OK) as Color
	if not room.has_point(a):
		var d := (a - m).normalized()
		var at := Vector2(clampf(a.x, room.position.x, room.end.x), clampf(a.y, room.position.y, room.end.y))
		var n := Vector2(-d.y, d.x)
		var k := 1.0 + 0.12 * sin(_t * 6.0)
		for q in [[1.35, Color(0.01, 0.02, 0.06, 0.8)], [1.0, col]]:
			var r: float = 24.0 * k * q[0]
			draw_colored_polygon(PackedVector2Array([at + d * r, at - d * r * 0.7 + n * r * 0.8, at - d * r * 0.3, at - d * r * 0.7 - n * r * 0.8]), q[1])
		_text(at - d * 48.0 + Vector2(-60, 9), "%d" % int(e.pos.distance_to(g.pos) / 10.0), 24, Color(col, 0.95), 120, HORIZONTAL_ALIGNMENT_CENTER)

## The whole map, small, top right.
func _mini(s: Vector2, u: float) -> void:
	var w := 230.0 * u
	var h := 84.0 * u
	var o := Vector2(s.x - w - 20.0, top)
	var k := Vector2(w / e.size.x, h / e.size.y)
	if _map_of != e.terrain or _map_size != Vector2(w, h):
		_map_of = e.terrain
		_map_size = Vector2(w, h)
		_map = PackedVector2Array()
		for i in range(0, e.terrain.size(), 2):
			_map.append(e.terrain[i] * k)
	draw_set_transform(o)
	draw_polyline(_map, Color(0.01, 0.02, 0.06, 0.55), 7.0)
	draw_polyline(_map, Color(SOFT, 0.9), 2.5)
	draw_set_transform(Vector2.ZERO)
	for i in e.pads.size():
		var p: Dictionary = e.pads[i]
		draw_line(o + Vector2(p.x0, p.y) * k - Vector2(2, 2), o + Vector2(p.x1, p.y) * k + Vector2(2, -2), OK if e.mission in ["land", "collect", "race"] or i == e.goal_pad else Color(SOFT, 0.7), 5.0)
	for z in e.zones:
		if z.wait > 0 or z.crate > 0:
			draw_rect(Rect2(o + Vector2((z.x0 + z.x1) / 2.0, z.y) * k - Vector2(3, 8), Vector2(6, 8)), Color("ffb45a"))
	for it in e.items:
		if not it.taken and it.kind in ["crystal", "fuel"]:
			draw_rect(Rect2(o + it.pos * k - Vector2(2.5, 2.5), Vector2(5, 5)), ICE if it.kind == "crystal" else GOLD)
	if e.gate_i < e.gates.size():
		draw_rect(Rect2(o + e.gates[e.gate_i].pos * k - Vector2(4, 4), Vector2(8, 8)), GOLD)
	var me: Vector2 = o + e.pos * k
	var pulse := 5.0 + 1.5 * sin(_t * 7.0)
	draw_rect(Rect2(me - Vector2(pulse, pulse), Vector2(pulse, pulse) * 2.0), Color(0.01, 0.02, 0.06, 0.8))
	draw_rect(Rect2(me - Vector2(4, 4), Vector2(8, 8)), Color.WHITE)

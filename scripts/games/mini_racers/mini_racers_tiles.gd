extends RefCounted

## Mini Racers: the drawn parts of the menus and the race screen: item pictures, the house cut open like a doll's house,
## instant photos (modes, courses), the Garage's rows, the Shop's cards, the thimble trophies. Each is one Control that
## finds out itself what was tapped. Pictures: games/mini_racers/pics/ (taken in the game: tools/bake_mini_racers.gd).

const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Eng = preload("res://scripts/games/mini_racers/mini_racers_engine.gd")
const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")
const Unlocks = preload("res://scripts/games/mini_racers/mini_racers_unlocks.gd")
const PICS := "res://games/mini_racers/pics/%s.webp"
const METALS := [Color("ffc81e"), Color("d3dbe6"), Color("d98a4a")]

static var _pics := {}
static var _maps := {}      # course index -> its outline in 0..1

static func pic(name: String) -> Texture2D:
	if not _pics.has(name):
		_pics[name] = load(PICS % name) if ResourceLoader.exists(PICS % name) else null
	return _pics[name]

static func course_pic(ti: int) -> Texture2D:
	return pic("course_" + str(Tracks.TRACKS[ti].id))

static func map_points(ti: int) -> PackedVector2Array:
	if _maps.has(ti):
		return _maps[ti]
	var t := Tracks.build(ti)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in t.pos:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var span := maxf(hi.x - lo.x, hi.y - lo.y)
	var off := (Vector2(span, span) - (hi - lo)) / 2.0
	var pts := PackedVector2Array()
	for i in range(0, t.n, 4):
		pts.append((Vector2(t.pos[i].x, t.pos[i].z) - lo + off) / span)
	pts.append(pts[0])
	_maps[ti] = pts
	return pts

## A picture filling a shape: cut, never stretched. `zoom` > 1 looks closer; cx, cy = what stays in the middle.
static func photo(c: CanvasItem, tex: Texture2D, p: PackedVector2Array, tint: Color = Color.WHITE, zoom: float = 1.0, cy: float = 0.5, cx: float = 0.5) -> void:
	if tex == null:
		c.draw_colored_polygon(p, Color(0.45, 0.36, 0.42) * tint)
		return
	var lo := p[0]
	var hi := p[0]
	for q in p:
		lo = lo.min(q)
		hi = hi.max(q)
	var ts := tex.get_size()
	var sz := hi - lo
	var k := maxf(sz.x / ts.x, sz.y / ts.y) * zoom
	var part := sz / (ts * k)
	var o := Vector2(clampf(cx - part.x / 2.0, 0.0, 1.0 - part.x), clampf(cy - part.y / 2.0, 0.0, 1.0 - part.y))
	var uv := PackedVector2Array()
	for q in p:
		uv.append(o + (q - lo) / sz * part)
	c.draw_colored_polygon(p, tint, uv, tex)

static func quad(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

static func outline_of(c: CanvasItem, ti: int, r: Rect2, w: float, mirror: bool = false) -> void:
	var side := minf(r.size.x, r.size.y)
	var o := r.position + (r.size - Vector2(side, side)) / 2.0
	var pts := PackedVector2Array()
	for p in map_points(ti):
		pts.append(o + Vector2(1.0 - p.x if mirror else p.x, p.y) * side)
	c.draw_polyline(pts, Color(S.INK, 0.85), w * 2.4, true)
	c.draw_polyline(pts, Color.WHITE, w, true)

# ---------- the thimble: what a cup is ----------

static func thimble(c: CanvasItem, foot: Vector2, h: float, metal: int) -> void:
	var col: Color = METALS[clampi(metal, 0, 2)]
	var w := h * 0.42
	# a cotton reel for a foot
	S.plain(c, Rect2(foot + Vector2(-w * 0.95, -h * 0.1), Vector2(w * 1.9, h * 0.1)), Color("8a5a34"), h * 0.03)
	S.plain(c, Rect2(foot + Vector2(-w * 0.62, -h * 0.26), Vector2(w * 1.24, h * 0.17)), S.RED, h * 0.02)
	for i in 3:
		c.draw_line(foot + Vector2(-w * 0.62, -h * (0.14 + 0.04 * i)), foot + Vector2(w * 0.62, -h * (0.125 + 0.04 * i)), Color(1, 1, 1, 0.35), h * 0.008)
	S.plain(c, Rect2(foot + Vector2(-w * 0.95, -h * 0.34), Vector2(w * 1.9, h * 0.09)), Color("a8703f"), h * 0.03)
	var pts := PackedVector2Array([Vector2(-w * 0.86, -h * 0.34), Vector2(-w * 0.62, -h * 0.84)])
	for k in 9:
		var a := PI + PI * k / 8.0
		pts.append(Vector2(cos(a) * w * 0.6, -h * 0.84 + sin(a) * h * 0.15))
	pts.append_array([Vector2(w * 0.62, -h * 0.84), Vector2(w * 0.86, -h * 0.34)])
	var at := PackedVector2Array()
	var cols := PackedColorArray()
	for p in pts:
		at.append(foot + p)
		cols.append(col.lightened(0.28).lerp(col.darkened(0.4), clampf(p.x / w * 0.5 + 0.5, 0.0, 1.0)))
	c.draw_polygon(at, cols)
	for row in 5:          # its dimples
		var y := -h * (0.47 + 0.085 * row)
		var half := w * lerpf(0.74, 0.56, row / 4.0)
		for k in 6:
			c.draw_circle(foot + Vector2(half * (k - 2.5 + 0.25 * (row % 2)) / 2.9, y), h * 0.013, col.darkened(0.42))
	S.plain(c, Rect2(foot + Vector2(-w * 0.92, -h * 0.42), Vector2(w * 1.84, h * 0.085)), col.lightened(0.12), h * 0.04)
	c.draw_line(foot + Vector2(-w * 0.42, -h * 0.47), foot + Vector2(-w * 0.32, -h * 0.86), Color(1, 1, 1, 0.55), h * 0.03)

# ---------- item pictures (race screen, How to Play) ----------

static func _ell(cx: float, cy: float, rx: float, ry: float, n: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		pts.append(Vector2(cx + cos(TAU * k / n) * rx, cy + sin(TAU * k / n) * ry))
	return pts

static func _rr(x: float, y: float, w: float, h: float, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for corner in 4:
		var cx := x + (w - rad if corner in [0, 3] else rad)
		var cy := y + (h - rad if corner in [0, 1] else rad)
		for k in 5:
			var a := corner * PI / 2.0 + k * PI / 8.0
			pts.append(Vector2(cx + cos(a) * rad, cy + sin(a) * rad))
	return pts

static func _shape(c: CanvasItem, pts: PackedVector2Array, col: Color, ink: float = 0.11) -> void:
	if ink > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		c.draw_polyline(loop, S.INK, ink, true)
	c.draw_colored_polygon(pts, col)

static func _soda(c: CanvasItem) -> void:
	for k in 5:
		c.draw_circle(Vector2(-0.3 + 0.15 * k, -0.98 + 0.12 * absf(k - 2.0)), 0.13, Color(1, 1, 1, 0.95))
	_shape(c, _rr(-0.13, -0.86, 0.26, 0.4, 0.06), Color("bfe8a8"))
	_shape(c, PackedVector2Array([Vector2(-0.13, -0.5), Vector2(0.13, -0.5), Vector2(0.36, -0.12), Vector2(0.36, 0.8), Vector2(0.28, 0.9), Vector2(-0.28, 0.9), Vector2(-0.36, 0.8), Vector2(-0.36, -0.12)]), Color("7ed66a"))
	_shape(c, _rr(-0.36, 0.06, 0.72, 0.46, 0.03), Color("ff7a3c"), 0.0)
	_shape(c, _ell(0, 0.29, 0.17, 0.17, 14), S.PAPER, 0.0)
	_shape(c, _rr(-0.26, -0.1, 0.09, 0.8, 0.04), Color(1, 1, 1, 0.6), 0.0)

static func draw_item(c: CanvasItem, item: int, r: Rect2) -> void:
	var o := r.get_center()
	var s := minf(r.size.x, r.size.y) / 2.0
	var sc := Vector2(s, s)
	c.draw_set_transform(o, 0.0, sc)
	match item:
		Eng.NITRO:
			for k in 3:
				c.draw_line(Vector2(-0.95, -0.2 + k * 0.32), Vector2(-0.6 - 0.1 * (k % 2), -0.2 + k * 0.32), Color(1, 1, 1, 0.8), 0.08, true)
			c.draw_set_transform(o + Vector2(0.1, 0.06) * s, 0.42, sc * 0.9)
			_soda(c)
		Eng.TRIPLE:
			for k in [0, 2, 1]:
				c.draw_set_transform(o + Vector2((k - 1) * 0.5, 0.1 * absf(k - 1.0) + 0.06) * s, (k - 1) * 0.3, sc * 0.74)
				_soda(c)
		Eng.SEEKER:      # a tin mouse with a key in its back
			c.draw_arc(Vector2(-0.85, 0.2), 0.26, PI * 0.1, PI * 1.1, 10, Color("ff9ab0"), 0.09, true)
			_shape(c, _ell(0.18, -0.74, 0.14, 0.17, 12), S.GOLD)
			_shape(c, _ell(-0.14, -0.74, 0.14, 0.17, 12), S.GOLD)
			c.draw_line(Vector2(0.02, -0.7), Vector2(0.02, -0.3), S.INK, 0.14)
			c.draw_line(Vector2(0.02, -0.7), Vector2(0.02, -0.3), S.GOLD, 0.07)
			var body := PackedVector2Array([Vector2(-0.66, 0.52)])
			for k in 11:
				var a := PI + PI * k / 10.0
				body.append(Vector2(cos(a) * 0.68 + 0.02, 0.3 + sin(a) * 0.66))
			body.append_array([Vector2(0.94, 0.44), Vector2(0.86, 0.54)])
			_shape(c, body, Color("8d9bb8"))
			c.draw_arc(Vector2(0.02, 0.3), 0.5, PI * 1.12, PI * 1.5, 10, Color(1, 1, 1, 0.55), 0.09, true)
			_shape(c, _ell(0.34, -0.12, 0.22, 0.24, 16), Color("ffb4c4"))
			c.draw_circle(Vector2(0.66, 0.2), 0.08, S.INK)
			c.draw_circle(Vector2(0.95, 0.47), 0.09, S.RED)
			for x in [-0.36, 0.42]:
				_shape(c, _ell(x, 0.62, 0.2, 0.2, 14), S.RED)
				c.draw_circle(Vector2(x, 0.62), 0.07, S.PAPER)
		Eng.BOUNCER:      # a glass marble with a twist in it
			_shape(c, _ell(0, 0, 0.8, 0.8, 30), Color("59c7f2"), 0.13)
			for k in 3:
				var tw := PackedVector2Array()
				for q in 13:
					var u := q / 12.0 * 2.0 - 1.0
					tw.append(Vector2(sin(u * 2.4 + k * 0.9 - 0.8) * 0.5 * sqrt(1.0 - u * u * 0.9), u * 0.66))
				c.draw_polyline(tw, [Color("ff7a3c"), Color("ffe14a"), Color("ffffff")][k], 0.15, true)
			c.draw_arc(Vector2.ZERO, 0.68, PI * 0.05, PI * 0.65, 14, Color("1f6fae", 0.6), 0.12, true)
			_shape(c, _ell(-0.32, -0.38, 0.17, 0.12, 12), Color(1, 1, 1, 0.9), 0.0)
		Eng.SLICK:      # butter on its dish
			_shape(c, _ell(0, 0.5, 0.94, 0.28, 26), Color("bfe3f4"))
			_shape(c, _ell(0, 0.44, 0.76, 0.18, 24), Color("e9f7ff"), 0.0)
			_shape(c, PackedVector2Array([Vector2(-0.62, -0.22), Vector2(-0.3, -0.46), Vector2(0.66, -0.46), Vector2(0.66, 0.2), Vector2(0.36, 0.46), Vector2(-0.62, 0.46)]), Color("ffd84a"))
			_shape(c, PackedVector2Array([Vector2(-0.62, -0.22), Vector2(-0.3, -0.46), Vector2(0.66, -0.46), Vector2(0.36, -0.22)]), Color("fff0a0"), 0.0)
			_shape(c, PackedVector2Array([Vector2(0.36, -0.22), Vector2(0.66, -0.46), Vector2(0.66, 0.2), Vector2(0.36, 0.46)]), Color("e8b52e"), 0.0)
			c.draw_line(Vector2(-0.5, -0.06), Vector2(0.1, -0.06), Color(1, 1, 1, 0.7), 0.08)
		Eng.SHIELD:      # a soap bubble with a car's worth of room
			c.draw_circle(Vector2.ZERO, 0.8, Color(0.55, 0.9, 1.0, 0.35))
			c.draw_arc(Vector2.ZERO, 0.8, 0.0, TAU, 36, S.INK, 0.2, true)
			for k in 4:
				c.draw_arc(Vector2.ZERO, 0.8, TAU * k / 4.0, TAU * (k + 1) / 4.0 + 0.05, 12, [Color("6be3ff"), Color("ff9ae0"), Color("ffe58a"), Color("9affc0")][k], 0.12, true)
			c.draw_arc(Vector2.ZERO, 0.58, PI * 1.05, PI * 1.5, 12, Color(1, 1, 1, 0.9), 0.1, true)
			c.draw_circle(Vector2(0.34, 0.38), 0.08, Color(1, 1, 1, 0.8))
		Eng.SKYFALL:      # a fly swatter coming down
			for k in 3:
				c.draw_arc(Vector2(0.62, 0.62), 0.24 + 0.17 * k, PI * 1.08, PI * 1.42, 6, Color(1, 1, 1, 0.75 - 0.18 * k), 0.07, true)
			c.draw_set_transform(o + Vector2(-0.06, 0.02) * s, -0.62, sc)
			c.draw_line(Vector2(0, 0.0), Vector2(0, 1.02), S.INK, 0.24)
			c.draw_line(Vector2(0, 0.0), Vector2(0, 0.98), Color("d8dce6"), 0.12)
			_shape(c, _rr(-0.5, -1.0, 1.0, 1.02, 0.2), S.RED)
			for k in 4:
				c.draw_line(Vector2(-0.32 + k * 0.215, -0.86), Vector2(-0.32 + k * 0.215, -0.12), S.RED.darkened(0.45), 0.055)
				c.draw_line(Vector2(-0.38, -0.8 + k * 0.215), Vector2(0.38, -0.8 + k * 0.215), S.RED.darkened(0.45), 0.055)
	c.draw_set_transform(Vector2.ZERO)

# ---------- the little convertible, from the side ----------

## Drives through every menu: the thread. `t` turns the wheels.
static func draw_car(c: CanvasItem, r: Rect2, col: Color, t: float, cap: Color = Color("e03a2c")) -> void:
	var k := minf(r.size.x / 3.3, r.size.y / 1.9)
	var o := r.get_center() + Vector2(0, k * 0.24)
	var stripe := Cars.second(col)
	c.draw_set_transform(o, 0.0, Vector2(k, k))
	c.draw_colored_polygon(_ell(0, 0.62, 1.6, 0.13, 24), Color(0.05, 0.02, 0.1, 0.35))
	c.draw_set_transform(o + Vector2(0, sin(t * 9.0) * 0.012 * k), sin(t * 7.0) * 0.006, Vector2(k, k))
	# the driver: shoulders, head, cap
	_shape(c, _rr(-0.34, -0.5, 0.42, 0.5, 0.14), Color("f6f0e0"), 0.07)
	_shape(c, _ell(-0.1, -0.68, 0.23, 0.24, 18), Color("e8b48c"), 0.07)
	_shape(c, PackedVector2Array([Vector2(-0.35, -0.72), Vector2(-0.31, -0.9), Vector2(-0.14, -0.98), Vector2(0.04, -0.93), Vector2(0.11, -0.8), Vector2(0.34, -0.76), Vector2(0.32, -0.7), Vector2(0.08, -0.72)]), cap, 0.06)
	c.draw_line(Vector2(0.5, -0.24), Vector2(0.3, -0.66), S.INK, 0.12, true)      # the windscreen
	c.draw_line(Vector2(0.5, -0.24), Vector2(0.3, -0.66), Color("dff4ff"), 0.05, true)
	c.draw_line(Vector2(0.14, -0.3), Vector2(0.3, -0.18), S.INK, 0.07, true)
	# long bonnet, short tail
	var body := PackedVector2Array([Vector2(-1.52, 0.3), Vector2(-1.56, -0.06), Vector2(-1.4, -0.24), Vector2(-0.95, -0.3), Vector2(-0.42, -0.22), Vector2(0.42, -0.24), Vector2(0.9, -0.24), Vector2(1.34, -0.14), Vector2(1.56, 0.04), Vector2(1.56, 0.26), Vector2(1.46, 0.36), Vector2(-1.4, 0.36)])
	_shape(c, body, col, 0.09)
	_shape(c, PackedVector2Array([Vector2(-1.5, 0.2), Vector2(1.56, 0.2), Vector2(1.46, 0.36), Vector2(-1.4, 0.36)]), col.darkened(0.28), 0.0)
	c.draw_line(Vector2(-1.48, 0.1), Vector2(1.5, 0.1), stripe, 0.09)
	c.draw_polyline(PackedVector2Array([Vector2(0.46, -0.2), Vector2(0.9, -0.2), Vector2(1.32, -0.1)]), Color(1, 1, 1, 0.55), 0.05, true)
	c.draw_polyline(PackedVector2Array([Vector2(-1.36, -0.18), Vector2(-0.95, -0.25), Vector2(-0.5, -0.18)]), Color(1, 1, 1, 0.45), 0.05, true)
	_shape(c, _ell(1.42, 0.02, 0.1, 0.11, 12), Color("fff3b0"), 0.05)
	_shape(c, _rr(-1.57, -0.02, 0.1, 0.14, 0.03), S.RED, 0.04)
	for x: float in [-0.93, 0.98]:
		c.draw_circle(Vector2(x, 0.34), 0.37, S.INK)
		c.draw_circle(Vector2(x, 0.34), 0.3, Color("34323f"))
		c.draw_circle(Vector2(x, 0.34), 0.19, Color("e6eaf2"))
		for q in 5:
			c.draw_line(Vector2(x, 0.34), Vector2(x, 0.34) + Vector2.from_angle(t * 9.0 + q * TAU / 5.0) * 0.18, Color("7f879a"), 0.05)
		c.draw_circle(Vector2(x, 0.34), 0.06, S.RED)
	c.draw_set_transform(Vector2.ZERO)

## The car as a Control; it drives in from the left whenever it is shown.
class CarArt extends Control:
	const T = preload("res://scripts/games/mini_racers/mini_racers_tiles.gd")
	const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
	var col := Color("1f55c4")
	var cap := Color("e03a2c")
	var t := 0.0
	var word := ""
	var came := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			came = minf(came + d * 1.5, 1.0)
			queue_redraw()
		else:
			came = 0.0

	func _draw() -> void:
		if size.x < 8.0:
			return
		var u := 1.0 - pow(1.0 - came, 3.0)
		var far := global_position.x + size.x
		var h := size.y * (0.74 if word != "" else 1.0)
		T.draw_car(self, Rect2(-far * (1.0 - u), 0, size.x, h), col, t * (1.0 if u >= 1.0 else 3.0), cap)
		if word != "":
			S.text(self, Vector2(0, size.y - 4.0), word, int(clampf(size.y * 0.25, 14.0, 26.0)), Color.WHITE, size.x, HORIZONTAL_ALIGNMENT_CENTER)

# ---------- tap areas shared by the drawn grids ----------

class Tiles extends Control:
	const T = preload("res://scripts/games/mini_racers/mini_racers_tiles.gd")
	const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
	var cells: Array = []         # Rect2 of each tile
	var over := -1
	var t := 0.0
	var on_pick: Callable
	var skull := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		mouse_exited.connect(_left)
		resized.connect(place)

	func _left() -> void:
		over = -1

	func place() -> void:
		pass

	func hit(p: Vector2) -> int:
		for i in cells.size():
			if (cells[i] as Rect2).has_point(p):
				return i
		return -1

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion:
			over = hit(ev.position)
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			var i := hit(ev.position)
			if i >= 0:
				picked(i, ev.position)
			accept_event()

	func picked(i: int, _at: Vector2) -> void:
		if on_pick.is_valid():
			on_pick.call(i)

# ---------- the house ----------

## The house cut open: attic, bathroom and playroom, kitchen and living room, and the garden with its greenhouse.
## Cells 0-5 are the cups in their order (Tracks.CUPS); 6 is the weathervane on the roof: the Whole House Cup.
class House extends Tiles:
	const ROOMS := ["kitchen", "garden", "living", "play", "bath", "attic"]
	const ART := {"kitchen": ["crumbs", 0.5, 0.5], "garden": ["backyard", 0.5, 0.5], "living": ["rug", 0.5, 0.5], "play": ["toybox", 0.5, 0.5], "bath": ["bubbles", 0.5, 0.5], "attic": ["cobweb", 0.5, 0.45]}
	var labels := true            # as a menu (names, trophies, locks) or just the picture
	var pick := -1
	var state: Array = []         # per cup {"open", "place", "name"}
	var car_col := Color("1f55c4")
	var car_cap := Color("e03a2c")
	var shapes := {}              # room -> its outline
	var h := Rect2()              # the whole house with roof
	var ground := 0.0
	var roof := PackedVector2Array()
	var vane := Vector2.ZERO
	var light: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var _drawn := {}

	func _init() -> void:
		super()

	func place() -> void:
		cells.clear()
		if size.x < 40.0 or size.y < 40.0:
			return
		var asp := 1.42      # width : height, with the greenhouse
		var w := minf(size.x * 0.98, size.y * 0.97 * asp)
		var hh := w / asp
		h = Rect2((size.x - w) / 2.0, size.y - hh - size.y * 0.015, w, hh)
		ground = h.end.y - hh * 0.045
		var x0 := h.position.x + w * 0.02
		var x1 := h.position.x + w * 0.735
		var gx := h.end.x - w * 0.005
		var floors := [h.position.y + hh * 0.335, h.position.y + hh * 0.635, ground]
		var wall := w * 0.014
		var mid := (x0 + x1) / 2.0
		shapes = {
			"bath": T.quad(Rect2(x0 + wall, floors[0] + wall, mid - x0 - wall * 1.5, floors[1] - floors[0] - wall * 1.5)),
			"play": T.quad(Rect2(mid + wall * 0.5, floors[0] + wall, x1 - mid - wall * 1.5, floors[1] - floors[0] - wall * 1.5)),
			"kitchen": T.quad(Rect2(x0 + wall, floors[1] + wall * 0.5, mid - x0 - wall * 1.5, floors[2] - floors[1] - wall * 1.5)),
			"living": T.quad(Rect2(mid + wall * 0.5, floors[1] + wall * 0.5, x1 - mid - wall * 1.5, floors[2] - floors[1] - wall * 1.5)),
		}
		var top := Vector2(mid, h.position.y + hh * 0.03)
		var eave := h.position.y + hh * 0.335
		roof = PackedVector2Array([Vector2(x0 - w * 0.03, eave + wall), top, Vector2(x1 + w * 0.03, eave + wall)])
		var run: float = (x1 - x0) / 2.0
		shapes["attic"] = PackedVector2Array([Vector2(x0 + run * 0.2, eave - wall * 0.2), Vector2(mid - run * 0.17, top.y + hh * 0.105), Vector2(mid + run * 0.17, top.y + hh * 0.105), Vector2(x1 - run * 0.2, eave - wall * 0.2)])
		# the greenhouse leans on the wall, its glass roof slopes away
		var gt := h.position.y + hh * 0.5
		shapes["garden"] = PackedVector2Array([Vector2(x1 + wall, gt), Vector2(gx, gt + hh * 0.13), Vector2(gx, ground - wall), Vector2(x1 + wall, ground - wall)])
		vane = Vector2(x1 - run * 0.44, h.position.y + hh * 0.1)
		for id in ROOMS:
			var lo: Vector2 = shapes[id][0]
			var hi := lo
			for p in shapes[id]:
				lo = lo.min(p)
				hi = hi.max(p)
			cells.append(Rect2(lo, hi - lo))
		var vr := maxf(w * 0.066, 50.0)
		cells.append(Rect2(Vector2(h.end.x - vr * 2.1, h.position.y + hh * 0.04), Vector2(vr * 2.0, vr * 2.0)))

	func hit(p: Vector2) -> int:
		if cells.size() > 6 and (cells[6] as Rect2).has_point(p):
			return 6
		for i in ROOMS.size():
			if shapes.has(ROOMS[i]) and Geometry2D.is_point_in_polygon(p, shapes[ROOMS[i]]):
				return i
		return -1

	func _open(i: int) -> bool:
		return not labels or i >= state.size() or bool(state[i].open)

	func _process(d: float) -> void:
		super(d)
		for i in 7:
			var want := 1.0 if not labels else (1.0 if i == pick else (0.62 if i != over else 0.85))
			light[i] = move_toward(float(light[i]), want if _open(i) else 0.22, d * 3.0)

	func _draw() -> void:
		if cells.size() < 7:
			return
		var w := h.size.x
		var wall := w * 0.014
		var paper: Color = S.PAPER if not skull else Color("4a3a66")
		var line: Color = S.INK if not skull else Color("0c0714")
		var tile: Color = Color("c4523c") if not skull else Color("3a2358")
		# a hedge and grass to stand on
		for i in 13:
			var hx := h.position.x - w * 0.04 + w * 1.08 * i / 12.0
			draw_circle(Vector2(hx, ground - w * 0.012), w * (0.034 + 0.012 * sin(i * 2.3)), Color("4f9a45") if not skull else Color("20402a"))
		S.plain(self, Rect2(h.position.x - w * 0.05, ground - wall * 0.4, w * 1.1, h.end.y - ground + size.y * 0.02), Color("6fc25a") if not skull else Color("27502c"), wall * 0.6)
		# chimney with smoke, roof, walls
		var ch := Rect2(roof[1].x - w * 0.2, h.position.y + h.size.y * 0.045, w * 0.055, h.size.y * 0.2)
		for i in 4:
			var u := fmod(t * 0.22 + i / 4.0, 1.0)
			draw_circle(ch.position + Vector2(ch.size.x * 0.5 + sin(u * 5.0 + i) * w * 0.012 + u * w * 0.03, -u * h.size.y * 0.11), w * (0.008 + 0.016 * u), Color(1, 1, 1, 0.5 * (1.0 - u)))
		draw_rect(ch.grow(wall * 0.3), line)
		draw_rect(ch, tile.darkened(0.15))
		draw_rect(Rect2(ch.position - Vector2(wall * 0.5, wall * 0.6), Vector2(ch.size.x + wall, wall)), paper.darkened(0.1))
		var big := PackedVector2Array([roof[0] + Vector2(-wall, wall * 0.5), roof[1] + Vector2(0, -wall * 1.6), roof[2] + Vector2(wall, wall * 0.5)])
		draw_colored_polygon(big, line)
		draw_colored_polygon(roof, tile)
		for i in 7:      # rows of tiles
			var u := (i + 1) / 8.0
			var a := roof[1].lerp(roof[0], u)
			var b := roof[1].lerp(roof[2], u)
			draw_line(a, b, tile.darkened(0.28), wall * 0.22)
			var n := 3 + i * 3
			for q in n:
				var p := a.lerp(b, (q + (0.5 if i % 2 == 0 else 0.0)) / n)
				draw_line(p, p + Vector2(0, (roof[0].y - roof[1].y) / 8.0), tile.darkened(0.28), wall * 0.16)
		var k0: Vector2 = shapes.bath[0] - Vector2(wall, wall)
		var k1: Vector2 = shapes.living[2] + Vector2(wall, wall)
		draw_rect(Rect2(k0, k1 - k0).grow(wall * 0.35), line)
		draw_rect(Rect2(k0, k1 - k0), paper)
		# the greenhouse
		var g: PackedVector2Array = shapes.garden
		var frame := PackedVector2Array([g[0] + Vector2(-wall, -wall), g[1] + Vector2(wall, -wall * 0.4), g[2] + Vector2(wall, wall), g[3] + Vector2(-wall, wall)])
		draw_colored_polygon(frame, line)
		for i in 4:
			frame[i] = frame[i].lerp((g[0] + g[2]) / 2.0, 0.012)
		draw_colored_polygon(frame, Color("8fd0a0") if not skull else Color("3c6a4a"))
		var af: PackedVector2Array = shapes.attic
		var rim := PackedVector2Array()
		var ac := (af[0] + af[2]) / 2.0
		for p in af:
			rim.append(p + (p - ac).normalized() * wall * 0.9)
		draw_colored_polygon(rim, paper)
		for i in ROOMS.size():
			_room(i, wall, line)
		for i in 3:      # the greenhouse's bars
			var u := (i + 1) / 4.0
			draw_line(g[0].lerp(g[1], u), g[3].lerp(g[2], u), Color("d8f2dc", 0.8) if not skull else Color("5a8a68"), wall * 0.3)
		draw_line(g[0].lerp(g[3], 0.42), g[1].lerp(g[2], 0.3), Color("d8f2dc", 0.8) if not skull else Color("5a8a68"), wall * 0.3)
		if labels:
			for i in 7:
				_tag(i)
		else:
			_guests()
			_drive()

	## The Landing: who else lives here. A cat on the roof, a spider on its thread, ants on the lawn.
	func _guests() -> void:
		var w := h.size.x
		var ink := Color("2b2233")
		var u := 0.52
		var foot := roof[1].lerp(roof[2], u)
		var k := w * 0.034
		var fur := Color("e8a04a") if not skull else Color("5a4a80")
		var dark := fur.darkened(0.35)
		var tail := PackedVector2Array()
		for i in 9:
			var q := i / 8.0
			tail.append(foot + Vector2(k * (0.7 + q * 0.75), k * (0.35 + q * 1.1 - q * q * 0.3)) + Vector2(sin(t * 1.6 + q * 2.6) * k * 0.35 * q, 0))
		draw_polyline(tail, ink, k * 0.42, true)
		draw_polyline(tail, fur, k * 0.26, true)
		draw_set_transform(foot + Vector2(0, k * 0.5), 0.0, Vector2(k, k))
		T._shape(self, T._ell(0.0, -0.95, 0.78, 1.0, 22), fur, 0.12)
		for i in 3:
			draw_line(Vector2(0.72 - i * 0.05, -0.6 - i * 0.36), Vector2(0.34, -0.55 - i * 0.36), dark, 0.13)
		var tip := sin(t * 0.7) * 0.1
		for x: float in [-0.75, 0.05]:
			T._shape(self, PackedVector2Array([Vector2(x + tip, -2.2), Vector2(x + 0.12 + tip, -2.95), Vector2(x + 0.56 + tip, -2.4)]), fur, 0.12)
		T._shape(self, T._ell(-0.12 + tip, -1.95, 0.72, 0.6, 22), fur, 0.12)
		var shut := fmod(t, 3.7) < 0.14
		for x: float in [-0.42, 0.14]:
			if shut:
				draw_line(Vector2(x - 0.13 + tip, -1.98), Vector2(x + 0.13 + tip, -1.98), ink, 0.08)
			else:
				draw_circle(Vector2(x + tip, -1.98), 0.16, Color("d8ff7a"))
				draw_line(Vector2(x + tip, -2.1), Vector2(x + tip, -1.86), ink, 0.09)
		draw_circle(Vector2(-0.15 + tip, -1.74), 0.07, Color("d8607a"))
		draw_set_transform(Vector2.ZERO)
		# the spider under the eave: down, a look, and up again
		var hook := roof[2] + Vector2(-w * 0.012, h.size.y * 0.012)
		var dip := (0.5 - 0.5 * cos(t * 0.6)) * h.size.y * 0.1 + h.size.y * 0.035
		var at := hook + Vector2(sin(t * 0.9) * w * 0.004, dip)
		draw_line(hook, at, Color(1, 1, 1, 0.8), maxf(1.5, w * 0.002))
		var r := w * 0.0125
		for side: float in [-1.0, 1.0]:
			for i in 4:
				var a := -0.7 + i * 0.48 + sin(t * 5.0 + i) * 0.08
				var knee := at + Vector2(side * cos(a) * r * 1.7, sin(a) * r * 1.7 - r * 0.5)
				draw_polyline(PackedVector2Array([at, knee, knee + Vector2(side * r * 0.45, r * 1.0)]), ink, r * 0.26, true)
		draw_circle(at, r, ink)
		draw_circle(at + Vector2(0, r * 0.95), r * 0.62, ink)
		for x: float in [-0.24, 0.24]:
			draw_circle(at + Vector2(x * r, r * 1.05), r * 0.2, Color.WHITE)
		# ants, all the way across the lawn
		var ar := w * 0.006
		for i in 9:
			var x := size.x - fmod(t * w * 0.022 + i * w * 0.034, size.x + w * 0.4)
			var y := lerpf(ground, h.end.y, 0.35) + sin(x * 0.03) * ar * 0.8
			for q in 3:
				draw_circle(Vector2(x + (q - 1) * ar * 1.7, y - (ar * 0.3 if q == 1 else 0.0)), ar * [1.0, 0.7, 1.15][q], Color("7a2e1c"))
			for q in 3:
				var lx := x + (q - 1) * ar * 0.9
				draw_line(Vector2(lx, y), Vector2(lx + sin(t * 16.0 + q * 2.1 + i) * ar, y + ar * 1.8), Color("5a1f14"), maxf(1.0, ar * 0.3))

	func _room(i: int, wall: float, line: Color) -> void:
		var id: String = ROOMS[i]
		var art: Array = ART[id]
		var lit: float = light[i]
		var tint := Color(1, 1, 1).lerp(Color(0.32, 0.3, 0.5), 1.0 - lit)
		if skull:
			tint = tint * Color(0.72, 0.95, 0.72)
		tint.a = 1.0
		var p: PackedVector2Array = shapes[id]
		T.photo(self, T.pic("course_" + str(art[0])), p, tint, 1.04 + 0.03 * sin(t * 0.4 + i), float(art[2]), float(art[1]) + 0.05 * sin(t * 0.23 + i * 2.0))
		var loop := p.duplicate()
		loop.append(p[0])
		draw_polyline(loop, Color(line, 0.75), wall * 0.3, true)
		if labels and i == pick:
			draw_polyline(loop, Color.WHITE, wall * 1.1, true)
			draw_polyline(loop, S.accent(skull), wall * 0.6, true)

	## A room's name on tape, the thimble won there, or a lock. The seventh: the Whole House Cup, a medal in the sky.
	func _tag(i: int) -> void:
		if i >= state.size():
			return
		var r: Rect2 = cells[i]
		var st: Dictionary = state[i]
		var fs := int(clampf(h.size.x * 0.031, 15.0, 32.0))
		var c := r.get_center()
		if i == 6:
			var rad := r.size.x / 2.0
			for q in 12:
				var a := TAU * q / 12.0 + t * 0.12
				draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a - 0.13) * rad * 0.8, c + Vector2.from_angle(a) * rad * 1.12, c + Vector2.from_angle(a + 0.13) * rad * 0.8]), Color(S.GOLD, 0.9 if st.open else 0.3))
			draw_circle(c, rad * 0.9, Color.WHITE if i != pick else S.accent(skull))
			draw_circle(c, rad * 0.8, S.GOLD if st.open else Color("7a7596"))
			var k := rad * 0.42
			var dark := S.INK if st.open else Color("4a4666")
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 1.25, -k * 0.05), c + Vector2(0, -k * 1.15), c + Vector2(k * 1.25, -k * 0.05)]), dark)
			draw_rect(Rect2(c + Vector2(-k * 0.85, -k * 0.1), Vector2(k * 1.7, k * 1.0)), dark)
			draw_rect(Rect2(c + Vector2(-k * 0.22, k * 0.3), Vector2(k * 0.44, k * 0.6)), S.GOLD if st.open else Color("7a7596"))
		if i != 6:
			var tw := minf(S.wide(self, str(st.name), fs) + fs * 1.3, r.size.x * 0.96)
			var tr_ := Rect2(c.x - tw / 2.0, r.end.y - fs * 1.75, tw, fs * 1.42)
			S.tape(self, tr_, S.TAPE if i != pick else S.accent(skull).lightened(0.25), 0.02 * (1 if i % 2 == 0 else -1))
			S.text(self, tr_.position + Vector2(8.0, fs * 1.07), str(st.name), fs, S.INK, tw - 16.0, HORIZONTAL_ALIGNMENT_CENTER, 0)
		if not bool(st.open):
			draw_circle(c + Vector2(0, -fs * 0.2 if i != 6 else 0.0), fs * 1.15, Color(S.INK, 0.72))
			S.lock(self, c + Vector2(0, -fs * 0.25 if i != 6 else 0.0), fs * 0.62, S.PAPER)
		elif int(st.place) <= 3:
			T.thimble(self, Vector2(r.end.x - fs * 1.1, r.end.y - (fs * 1.9 if i != 6 else 0.0)), fs * 2.6, int(st.place) - 1)

	## The Landing: a car drives over the grass past the house, again and again, a ladybug behind it.
	func _drive() -> void:
		var w := h.size.x
		var u := fmod(t * 0.13, 1.0)
		var x := lerpf(-w * 0.2, size.x + w * 0.1, u)
		var ch := w * 0.085
		T.draw_car(self, Rect2(x - ch * 0.9, ground - ch * 0.62, ch * 1.75, ch), car_col, t * 2.0, car_cap)
		for i in 3:
			var q := fmod(t * 1.7 + i / 3.0, 1.0)
			draw_circle(Vector2(x - ch * (0.95 + q * 0.6), ground + ch * 0.2 - q * ch * 0.2), ch * (0.05 + 0.1 * q), Color(1, 1, 1, 0.45 * (1.0 - q)))

# ---------- instant photos ----------

## One photo with a white rim and a word under it: Races, Multiplayer.
class PicPanel extends Button:
	const T = preload("res://scripts/games/mini_racers/mini_racers_tiles.gd")
	const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
	var word := ""
	var pic_: Texture2D
	var sign_ := ""               # what lies on the photo: cup / flag / clock / duo / host / join
	var skull := false
	var tilt := 0.0
	var t := 0.0
	var hot := 0.0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			hot = move_toward(hot, 1.0 if is_hovered() or is_pressed() else 0.0, d * 5.0)
			queue_redraw()

	func _draw() -> void:
		if size.x < 20.0:
			return
		var c := size / 2.0
		draw_set_transform(c, tilt * (1.0 - hot) + 0.006 * sin(t * 1.3 + tilt * 90.0), Vector2.ONE * (1.0 + 0.025 * hot - (0.03 if is_pressed() else 0.0)))
		var r := Rect2(-c, size)
		draw_style_box(S.box(S.paper(skull).lightened(0.35 if not skull else 0.0), 8.0, Color.TRANSPARENT, 0.0, 12.0), r)
		var m := minf(size.x, size.y) * 0.045
		var foot := clampf(size.y * 0.2, 54.0, 104.0)
		var ph := Rect2(r.position + Vector2(m, m), size - Vector2(m * 2.0, m + foot))
		T.photo(self, pic_, T.quad(ph), Color.WHITE if not skull else Color(0.7, 0.95, 0.7), 1.05 + 0.05 * sin(t * 0.35) + 0.05 * hot)
		draw_rect(ph, Color(S.INK, 0.25), false, 2.0)
		S.text(self, Vector2(r.position.x + m, r.end.y - foot * 0.3), word, int(foot * 0.58), S.ink(skull) if hot < 0.5 else S.accent(skull).darkened(0.15 if not skull else 0.0), size.x - m * 2.0, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.tape(self, Rect2(-size.x * 0.13, r.position.y - 12.0, size.x * 0.26, 26.0), Color(S.TAPE, 0.92), tilt * 2.0)
		var q := clampf(minf(ph.size.x, ph.size.y) * 0.17, 26.0, 62.0)
		_mark(Vector2(ph.end.x - q * 1.25, ph.end.y - q * 1.15), q)

	func _mark(c: Vector2, r: float) -> void:
		match sign_:
			"cup":
				T.thimble(self, c + Vector2(0, r * 1.05), r * 2.6, 0)
			"flag":
				draw_line(c + Vector2(-r * 0.8, -r), c + Vector2(-r * 0.8, r), S.INK, r * 0.24)
				draw_line(c + Vector2(-r * 0.8, -r), c + Vector2(-r * 0.8, r), Color.WHITE, r * 0.12)
				for row in 3:
					for col in 4:
						var wave := sin(t * 5.0 + col * 0.9) * r * 0.08
						draw_rect(Rect2(c + Vector2(-r * 0.7 + col * r * 0.45, -r * 0.95 + row * r * 0.4 + wave), Vector2(r * 0.46, r * 0.41)), Color.WHITE if (row + col) % 2 == 0 else S.INK)
			"ko":         # a bang with a cross in it: the last one is out
				for ring in 2:
					var star := PackedVector2Array()
					for i in 20:
						star.append(c + Vector2.from_angle(i * TAU / 20.0 + sin(t * 1.5) * 0.08) * r * ([1.32, 0.95] if ring == 0 else [1.14, 0.8])[i % 2])
					draw_colored_polygon(star, S.INK if ring == 0 else S.RED)
				for d in [-1.0, 1.0]:
					draw_line(c + Vector2(-0.4 * d, -0.4) * r, c + Vector2(0.4 * d, 0.4) * r, Color.WHITE, r * 0.24, true)
			"clock":      # a kitchen timer
				draw_circle(c, r * 1.08, S.INK)
				draw_circle(c, r, S.RED)
				draw_circle(c, r * 0.72, S.PAPER)
				S.plain(self, Rect2(c + Vector2(-r * 0.2, -r * 1.35), Vector2(r * 0.4, r * 0.36)), S.RED, r * 0.1)
				draw_line(c, c + Vector2.from_angle(t * 2.0) * r * 0.56, S.INK, r * 0.14, true)
				draw_circle(c, r * 0.12, S.INK)
			"duo":
				for i in 2:
					var o := c + Vector2((i * 1.3 - 0.9) * r, 0)
					draw_circle(o + Vector2(0, -r * 0.35), r * 0.5, S.INK)
					draw_circle(o + Vector2(0, -r * 0.35), r * 0.4, [S.RED, S.SKY][i])
					S.plain(self, Rect2(o + Vector2(-r * 0.66, r * 0.05), Vector2(r * 1.32, r * 0.9)), S.INK, r * 0.4)
					S.plain(self, Rect2(o + Vector2(-r * 0.56, r * 0.15), Vector2(r * 1.12, r * 0.74)), [S.RED, S.SKY][i], r * 0.34)
			"host", "join":
				draw_circle(c, r * 1.08, S.INK)
				draw_circle(c, r, S.GO if sign_ == "host" else S.GOLD)
				if sign_ == "host":
					draw_line(c - Vector2(r * 0.5, 0), c + Vector2(r * 0.5, 0), Color.WHITE, r * 0.26)
					draw_line(c - Vector2(0, r * 0.5), c + Vector2(0, r * 0.5), Color.WHITE, r * 0.26)
				else:
					draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.35, -r * 0.55), c + Vector2(r * 0.62, 0), c + Vector2(-r * 0.35, r * 0.55)]), S.INK)

## A room's courses, or a cup's races: small instant photos in a row. races: [{"track", "name", "bits", "best", "mirror", "tag"}]
class RaceCards extends Tiles:
	var races: Array = []
	var pick := -1

	func show_races(p: Array, p_pick: int) -> void:
		races = p
		pick = p_pick
		place()

	func place() -> void:
		cells.clear()
		var n := races.size()
		if n == 0 or size.x < 20.0:
			return
		var rows := 1
		if size.y > size.x * 0.95:      # upright: one under the other, or two by two
			rows = n if n <= 3 else 3
		elif n > 3 and size.y > size.x * 0.42:
			rows = 2
		var cols := int(ceil(float(n) / rows))
		var gap := 16.0
		var w := (size.x - gap * (cols - 1)) / cols
		var h := (size.y - gap * (rows - 1)) / rows
		w = minf(w, h * 1.9)
		var x0 := (size.x - w * cols - gap * (cols - 1)) / 2.0
		for i in n:
			cells.append(Rect2(x0 + (i % cols) * (w + gap), (i / cols) * (h + gap), w, h))

	func _draw() -> void:
		for i in mini(cells.size(), races.size()):
			var d: Dictionary = races[i]
			var r: Rect2 = cells[i]
			var on := i == pick
			if on:
				S.plain(self, r.grow(6.0), S.accent(skull), 14.0)
			draw_style_box(S.box(S.paper(skull).lightened(0.35 if not skull else 0.0), 8.0, Color.TRANSPARENT, 0.0, 8.0), r)
			var m := 8.0
			var foot := clampf(r.size.y * 0.24, 40.0, 84.0)
			var ph := Rect2(r.position + Vector2(m, m), r.size - Vector2(m * 2.0, m + foot))
			var tint := Color.WHITE if (on or pick < 0 or i == over) else Color(0.78, 0.76, 0.84)
			T.photo(self, T.course_pic(int(d.track)), T.quad(ph), tint if not skull else tint * Color(0.72, 0.95, 0.72), 1.04 + (0.04 * sin(t * 0.5) if on else 0.0))
			var mside := minf(ph.size.y * 0.5, ph.size.x * 0.34)
			if ph.size.y > 60.0:
				T.outline_of(self, int(d.track), Rect2(ph.end.x - mside - 12.0, ph.position.y + 12.0, mside, mside), maxf(2.0, mside * 0.03), bool(d.get("mirror", false)))
			if str(d.get("tag", "")) != "":
				var ts := int(clampf(foot * 0.36, 15.0, 26.0))
				var tw := S.wide(self, str(d.tag), ts) + 22.0
				S.tape(self, Rect2(ph.position + Vector2(-4.0, 8.0), Vector2(tw, ts * 1.5)))
				S.text(self, ph.position + Vector2(6.0, 8.0 + ts * 1.1), str(d.tag), ts, S.INK, -1.0, HORIZONTAL_ALIGNMENT_LEFT, 0)
			var bits := "  ·  ".join(PackedStringArray((d.get("bits", []) as Array)))
			var best := str(d.get("best", ""))
			if best != "":
				bits = best if bits == "" else bits + "  ·  " + best
			var fs := int(foot * (0.46 if bits != "" else 0.56))
			S.text(self, Vector2(r.position.x + m, r.end.y - foot * (0.5 if bits != "" else 0.28)), str(d.name), fs, S.ink(skull), r.size.x - m * 2.0, HORIZONTAL_ALIGNMENT_CENTER, 0)
			if bits != "":
				S.text(self, Vector2(r.position.x + m, r.end.y - foot * 0.14), bits, int(foot * 0.32), Color(S.ink(skull), 0.75) if best == "" else S.accent(skull).darkened(0.25 if not skull else 0.0), r.size.x - m * 2.0, HORIZONTAL_ALIGNMENT_CENTER, 0)

# ---------- pictures of what can be worn ----------

## A car (photo), a driver's head, a paint swatch or a trail, in r.
static func draw_ware(c: Control, kind: String, id: String, r: Rect2, t: float = 0.0) -> void:
	var s := minf(r.size.x, r.size.y)
	var o := r.get_center()
	match kind:
		"car":
			var tex := pic("car_" + id)
			if tex != null:
				var ts := tex.get_size()
				var k := minf(r.size.x / ts.x, r.size.y / ts.y)
				c.draw_texture_rect(tex, Rect2(o - ts * k / 2.0, ts * k), false)
			else:
				draw_car(c, r, Cars.paint(Cars.index_of(id)), 0.0)
		"racer":
			var d := Cars.driver(id)
			c.draw_set_transform(o + Vector2(0, s * 0.06), 0.0, Vector2(s, s) * 0.5)
			_shape(c, _rr(-0.62, 0.42, 1.24, 0.62, 0.3), d.shirt, 0.07)
			_shape(c, _ell(0, 0.02, 0.5, 0.52, 26), d.skin, 0.07)
			_shape(c, PackedVector2Array([Vector2(-0.54, -0.1), Vector2(-0.5, -0.46), Vector2(-0.26, -0.72), Vector2(0.08, -0.76), Vector2(0.36, -0.6), Vector2(0.5, -0.3), Vector2(0.84, -0.18), Vector2(0.8, -0.05), Vector2(0.2, -0.12)]), d.cap, 0.07)
			c.draw_arc(Vector2(-0.12, -0.34), 0.26, PI * 1.1, PI * 1.6, 8, Color(1, 1, 1, 0.45), 0.07, true)
			for x: float in [-0.12, 0.26]:
				c.draw_circle(Vector2(x, 0.08), 0.065, S.INK)
			c.draw_arc(Vector2(0.08, 0.2), 0.16, PI * 0.15, PI * 0.85, 8, S.INK, 0.05, true)
			c.draw_set_transform(Vector2.ZERO)
		"color":
			var col := Unlocks.color_of(id)
			S.sticker(c, Rect2(o - Vector2(s, s) * 0.42, Vector2(s, s) * 0.84), col, s * 0.2)
			var st := Cars.second(col)
			for x: float in [-0.11, 0.03]:
				c.draw_rect(Rect2(o + Vector2(x * s, -s * 0.42 + 4.0), Vector2(s * 0.08, s * 0.84 - 8.0)), st)
			c.draw_arc(o + Vector2(-s * 0.12, -s * 0.12), s * 0.2, PI, PI * 1.5, 8, Color(1, 1, 1, 0.55), s * 0.04, true)
		"trail":
			_trail_art(c, id, o, s * 0.5, t)

static func _trail_art(c: Control, id: String, o: Vector2, s: float, t: float) -> void:
	var cols: Array = {"none": [Color(0.6, 0.58, 0.7)], "bubbles": [Color("8fe6ff"), Color("ffb0ea")], "petals": [Color("ff9ac4"), Color("ffd0e2")], "sparks": [Color("ffd23f"), Color("ff8a2a")],
		"hearts": [Color("ff4a6a"), Color("ff9ab0")], "snow": [Color.WHITE, Color("bfe6ff")], "bolts": [Color("ffe14a"), Color("fff6b0")], "notes": [Color("b48cff"), Color("6be3ff")],
		"coins": [S.GOLD, Color("ffe89a")], "fire": [Color("ff5a1a"), Color("ffc01e")], "ice": [Color("9fe8ff"), Color("e8fbff")], "stars": [Color("ffe14a"), Color.WHITE],
		"rainbow": [Color("ff5a5a"), Color("ffd23f"), Color("5fd24a"), Color("4ab4ff"), Color("b06bff")], "leaves": [Color("e8742a"), Color("c23b2a")], "golddust": [Color("ffd65a"), Color("fff0b0")],
		"aurora": [Color("5affc0"), Color("8a7aff")]}.get(id, [Color.WHITE])
	if id == "none":
		c.draw_arc(o, s * 0.55, 0.0, TAU, 28, cols[0], s * 0.14, true)
		c.draw_line(o + Vector2(-s, s) * 0.38, o + Vector2(s, -s) * 0.38, cols[0], s * 0.14, true)
		return
	for i in 7:
		var u := (i + 0.5) / 7.0
		var p := o + Vector2(lerpf(0.75, -0.8, u) * s, (sin(i * 2.1 + t * 2.0) * 0.4 + 0.12) * s * (0.4 + u * 0.7))
		var r := s * lerpf(0.26, 0.09, u)
		var col: Color = cols[i % cols.size()]
		c.draw_circle(p, r * 1.18, Color(S.INK, 0.5))
		match id:
			"bubbles":
				c.draw_circle(p, r, Color(col, 0.5))
				c.draw_arc(p, r, 0, TAU, 16, Color.WHITE, r * 0.2, true)
			"sparks", "stars", "ice", "snow", "bolts":
				var pts := PackedVector2Array()
				var tips := {"stars": 5, "snow": 6, "ice": 4, "sparks": 4, "bolts": 3}[id] as int
				for q in tips * 2:
					pts.append(p + Vector2.from_angle(TAU * q / (tips * 2.0) - PI / 2.0) * r * (1.2 if q % 2 == 0 else 0.5))
				c.draw_colored_polygon(pts, col)
			"hearts":
				c.draw_circle(p + Vector2(-r * 0.4, -r * 0.2), r * 0.5, col)
				c.draw_circle(p + Vector2(r * 0.4, -r * 0.2), r * 0.5, col)
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.86, 0), p + Vector2(r * 0.86, 0), p + Vector2(0, r)]), col)
			"notes":
				c.draw_circle(p + Vector2(-r * 0.2, r * 0.4), r * 0.5, col)
				c.draw_line(p + Vector2(r * 0.25, r * 0.4), p + Vector2(r * 0.25, -r * 0.9), col, r * 0.24)
			"petals", "leaves", "fire":
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.1), p + Vector2(r * 0.7, 0), p + Vector2(0, r), p + Vector2(-r * 0.7, 0)]), col)
			_:
				c.draw_circle(p, r, col)

# ---------- the Garage: what you drive ----------

## One row per kind with ‹ › round what is worn.
class WearRows extends Tiles:
	var kinds: Array = []
	var names := {}               # kind -> [word for the kind, name of what is worn, how many are owned]
	var ids := {}
	var on_step: Callable

	func place() -> void:
		cells.clear()
		var n := kinds.size()
		for i in n:
			var h := size.y / n
			cells.append(Rect2(0, i * h, size.x, h - 10.0))

	func picked(i: int, at: Vector2) -> void:
		if on_step.is_valid():
			on_step.call(kinds[i], -1 if at.x < size.x / 2.0 else 1)

	func _draw() -> void:
		for i in mini(cells.size(), kinds.size()):
			var r: Rect2 = cells[i]
			var kind: String = kinds[i]
			if not names.has(kind):
				continue
			var nm: Array = names[kind]
			var many: bool = int(nm[2]) > 1
			S.sticker(self, r.grow(-2.0), Color(S.paper(skull), 0.96), minf(r.size.y * 0.3, 26.0))
			var a := r.size.y * 0.9
			var icon := Rect2(r.position.x + a * 0.72, r.position.y + r.size.y * 0.1, a * 1.1, r.size.y * 0.8)
			T.draw_ware(self, kind, str(ids[kind]), icon, t)
			var x := icon.end.x + 10.0
			var w := r.end.x - a * 0.7 - x
			S.text(self, Vector2(x, r.position.y + r.size.y * 0.36), str(nm[0]), int(r.size.y * 0.21), Color(S.ink(skull), 0.65), w, HORIZONTAL_ALIGNMENT_LEFT, 0)
			S.text(self, Vector2(x, r.position.y + r.size.y * 0.74), str(nm[1]), int(r.size.y * 0.36), S.ink(skull), w, HORIZONTAL_ALIGNMENT_LEFT, 0)
			for d: float in [-1.0, 1.0]:
				var c := Vector2(r.position.x + a * 0.38 if d < 0 else r.end.x - a * 0.38, r.get_center().y)
				var k := r.size.y * 0.2
				var pts := PackedVector2Array([c + Vector2(-d * k * 0.5, -k), c + Vector2(d * k * 0.6, 0), c + Vector2(-d * k * 0.5, k)])
				draw_polyline(pts, S.accent(skull) if many else Color(S.ink(skull), 0.2), k * 0.42, true)

# ---------- the Shop ----------

## What there is to get, eight or so on a page. state(i) -> "own" / "buy" / "earn" / "free".
class Plates extends Tiles:
	var kind := "car"
	var pick := 0
	var page := 0
	var cols := 4
	var rows := 2
	var state: Callable

	func pages() -> int:
		return maxi(1, int(ceil(float(Unlocks.wares(kind).size()) / (cols * rows))))

	func open_at(i: int) -> void:
		pick = i
		page = i / (cols * rows)
		place()

	func place() -> void:
		cells.clear()
		var gap := 12.0
		var w := (size.x - gap * (cols - 1)) / cols
		var h := (size.y - gap * (rows - 1)) / rows
		for i in mini(cols * rows, Unlocks.wares(kind).size() - page * cols * rows):
			cells.append(Rect2((i % cols) * (w + gap), (i / cols) * (h + gap), w, h))

	func picked(i: int, _at: Vector2) -> void:
		if on_pick.is_valid():
			on_pick.call(page * cols * rows + i)

	func _draw() -> void:
		var all: Array = Unlocks.wares(kind)
		S.plain(self, Rect2(-10.0, -98.0, size.x + 20.0, 92.0), Color(S.INK, 0.72), 22.0)      # behind the four words over it
		for c in cells.size():
			var i := page * cols * rows + c
			if i >= all.size():
				continue
			var r: Rect2 = cells[c]
			var st: String = state.call(i)
			S.sticker(self, r.grow(-3.0), S.paper(skull) if st != "own" else S.paper(skull).lerp(S.GO, 0.25), 18.0, 5.0, S.accent(skull) if i == pick else Color.WHITE)
			var foot := clampf(r.size.y * 0.26, 24.0, 40.0)
			T.draw_ware(self, kind, str(all[i].id), Rect2(r.position + Vector2(12, 10), r.size - Vector2(24, foot + 14.0)), t if i == pick else 0.0)
			var y := r.end.y - foot * 0.42
			var fs := int(foot * 0.72)
			match st:
				"own":
					var o := Vector2(r.get_center().x, y - fs * 0.3)
					draw_polyline(PackedVector2Array([o + Vector2(-fs * 0.45, 0), o + Vector2(-fs * 0.1, fs * 0.35), o + Vector2(fs * 0.5, -fs * 0.4)]), S.GO.darkened(0.2), fs * 0.24, true)
				"earn":
					S.text(self, Vector2(r.position.x, y), "★", fs, S.TANG, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, 0)
				_:
					var word := str(int(all[i].price))
					var w := S.wide(self, word, fs) + fs
					S.coin(self, Vector2(r.get_center().x - w / 2.0 + fs * 0.4, y - fs * 0.34), fs * 0.4)
					S.text(self, Vector2(r.get_center().x - w / 2.0 + fs, y), word, fs, S.ink(skull), -1.0, HORIZONTAL_ALIGNMENT_LEFT, 0)

# ---------- the head of a screen ----------

## The screen's name on a strip of tape, and what is in the purse.
class TopBar extends Control:
	const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
	var head := ""
	var coins := -1
	var skull := false
	var left := 0.0
	var lbl := Label.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.name = "Keyword2"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(lbl)

	func place() -> void:
		var h := size.y
		var right := 200.0 if coins >= 0 else 20.0
		var room := size.x - left - right
		var f: Font = S.font(self, true)
		var fs := int(h * 0.7)
		while fs > 18 and f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room - 8.0:
			fs -= 1
		lbl.text = head
		lbl.add_theme_font_override("font", f)
		lbl.add_theme_font_size_override("font_size", fs)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", S.INK)
		lbl.add_theme_constant_override("outline_size", int(fs * 0.3))
		var w := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10.0
		var x := clampf((size.x - w) / 2.0, left, maxf(left, size.x - right - w))      # in the middle when it fits
		lbl.position = Vector2(x, 0)
		lbl.size = Vector2(minf(w, room), h)
		queue_redraw()

	func _draw() -> void:
		if coins >= 0:
			var w := 178.0
			var r := Rect2(size.x - w - 14.0, size.y * 0.16, w, size.y * 0.64)
			S.sticker(self, r, S.paper(skull))
			S.coin(self, r.position + Vector2(r.size.y * 0.56, r.size.y * 0.5), r.size.y * 0.32)
			S.text(self, r.position + Vector2(r.size.y, r.size.y * 0.68), str(coins), int(r.size.y * 0.52), S.ink(skull), w - r.size.y - 12.0, HORIZONTAL_ALIGNMENT_LEFT, 0)

## The way back: a round sticker with an arrow.
class BackButton extends Button:
	const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
	var skull := false

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _draw() -> void:
		var c := size / 2.0
		var k := size.y * 0.17
		var col := Color.WHITE if not (is_hovered() or is_pressed()) else S.accent(skull)
		var pts := PackedVector2Array([c + Vector2(k * 0.4, -k * 1.2), c + Vector2(-k * 0.8, 0), c + Vector2(k * 0.4, k * 1.2)])
		draw_polyline(pts, S.INK, k * 1.15, true)
		for p in pts:
			draw_circle(p, k * 0.57, S.INK)
		draw_polyline(pts, col, k * 0.6, true)
		for p in pts:
			draw_circle(p, k * 0.3, col)

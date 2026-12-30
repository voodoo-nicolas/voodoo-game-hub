extends RefCounted

## Wave Kings: the drawn parts of the menu screens: the head of a screen (its name painted big, a little race boat that
## runs along under it), the leaning photo panels standing in the water, the course cards with that course's own water at
## their foot, the six trophies on their pontoons in a sea that gets rougher from cup to cup, and the plates of the
## Garage. Each is one Control that finds out itself what was tapped. Pictures: games/wave_kings/pics/
## (tools/bake_wave_kings.gd makes them with the game).

const S = preload("res://scripts/games/wave_kings/wave_kings_style.gd")
const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const Unlocks = preload("res://scripts/games/wave_kings/wave_kings_unlocks.gd")
const PICS := "res://games/wave_kings/pics/%s.webp"

static var _maps := {}      # track index -> its outline in 0..1
static var _hills := {}     # track index -> how high its river stands along the way, 1 at the start
static var _pics := {}

static func pic(name: String) -> Texture2D:
	if not _pics.has(name):
		_pics[name] = load(PICS % name) if ResourceLoader.exists(PICS % name) else null
	return _pics[name]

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
	for k in range(0, int(t.fin) if t.way else int(t.n), 3 if t.n < 900 else 8):
		pts.append((Vector2(t.pos[k].x, t.pos[k].z) - lo + off) / span)
	if not t.way:
		pts.append(pts[0])
	_maps[ti] = pts
	return pts

## A river's way down, from 1 to 0, with its waterfalls (a round course: always 0.5).
static func fall(ti: int) -> PackedFloat32Array:
	if _hills.has(ti):
		return _hills[ti]
	var out := PackedFloat32Array()
	if not Tracks.one_way(ti):
		out.resize(60)
		out.fill(0.5)
	else:
		var t := Tracks.build(ti)
		var hi: float = t.level[0]
		var lo: float = t.level[int(t.fin) - 1]
		for i in 60:
			out.append((float(t.level[int(i * (int(t.fin) - 1) / 59.0)]) - lo) / maxf(hi - lo, 1.0))
	_hills[ti] = out
	return out

## The water of a course seen from the side, u = 0..1 along it, 0..1 high: as rough as it really is, and moving.
static func swell(ti: int, u: float, t: float, mirror: bool = false) -> float:
	var f := fall(ti)
	var x := (1.0 - u) if mirror else u
	var h: float = lerpf(f[int(x * 58.9)], f[int(x * 58.9) + 1], fmod(x * 58.9, 1.0))
	var rough := clampf(float(Tracks.TRACKS[ti].sea) * 1.1 + 0.06, 0.06, 0.75)
	return clampf(h * (0.55 if Tracks.one_way(ti) else 0.5) + rough * (0.32 * sin(u * 15.0 - t * 1.3) + 0.2 * sin(u * 29.0 + t * 1.9 + ti)), -0.2, 1.1)

## A picture filling any four-cornered shape: cut, never stretched. `zoom` > 1 looks closer, `cy` = which height of
## the picture stays in the middle.
static func photo(c: CanvasItem, tex: Texture2D, p: PackedVector2Array, tint: Color = Color.WHITE, zoom: float = 1.0, cy: float = 0.5, cx: float = 0.5) -> void:
	if tex == null:
		c.draw_colored_polygon(p, Color(0.05, 0.22, 0.32, tint.a))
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

static func whole(c: CanvasItem, tex: Texture2D, r: Rect2, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var ts := tex.get_size()
	var k := minf(r.size.x / ts.x, r.size.y / ts.y)
	c.draw_texture_rect(tex, Rect2(r.get_center() - ts * k / 2.0, ts * k), false, tint)

static func outline_of(c: CanvasItem, ti: int, r: Rect2, w: float, mirror: bool = false, col: Color = Color.WHITE) -> void:
	var side := minf(r.size.x, r.size.y)
	var o := r.position + (r.size - Vector2(side, side)) / 2.0
	var pts := PackedVector2Array()
	for p in map_points(ti):
		pts.append(o + Vector2(1.0 - p.x if mirror else p.x, p.y) * side)
	c.draw_polyline(pts, Color(0.01, 0.05, 0.08, 0.8 * col.a), w * 2.3, true)
	c.draw_polyline(pts, col, w, true)
	var d := (pts[1] - pts[0]).normalized()
	var n := Vector2(-d.y, d.x)
	if Tracks.one_way(ti):                 # a dot where it starts, a flag where it ends
		c.draw_circle(pts[0], w * 1.7, Color(0.01, 0.05, 0.08, 0.8 * col.a))
		c.draw_circle(pts[0], w * 1.15, S.AQUA)
		var e := pts[-1]
		c.draw_line(e, e - Vector2(0, w * 5.5), Color(0.01, 0.05, 0.08, col.a), w * 1.6)
		c.draw_line(e, e - Vector2(0, w * 5.5), col, w * 0.7)
		c.draw_colored_polygon(PackedVector2Array([e - Vector2(0, w * 5.8), e + Vector2(w * 3.6, -w * 4.4), e - Vector2(0, w * 3.0)]), S.AQUA)
		return
	c.draw_line(pts[0] - n * w * 1.9, pts[0] + n * w * 1.9, S.AQUA, w * 1.1)

## The four bold corners round what is picked (gold).
static func corners(c: CanvasItem, r: Rect2, arm: float, w: float, col: Color) -> void:
	for sx in [0.0, 1.0]:
		for sy in [0.0, 1.0]:
			var p := r.position + r.size * Vector2(sx, sy)
			var dx := Vector2(arm if sx == 0.0 else -arm, 0)
			var dy := Vector2(0, arm if sy == 0.0 else -arm)
			var pts := PackedVector2Array([p + dx, p, p + dy])
			c.draw_polyline(pts, Color(0, 0, 0, 0.7), w + 4.0)
			c.draw_polyline(pts, col, w)

static func medal(c: Control, at: Vector2, r: float, place: int) -> void:
	var col: Color = [S.GOLD, Color("dfe6ee"), Color("e08a4a")][clampi(place - 1, 0, 2)]
	c.draw_circle(at, r * 1.16, Color(0.01, 0.05, 0.08, 0.9))
	c.draw_circle(at, r, col)
	c.draw_arc(at, r * 0.78, 0.0, TAU, 24, col.darkened(0.3), r * 0.1, true)
	S.text(c, at + Vector2(-r, r * 0.42), str(place), int(r * 1.15), Color("2a2408"), r * 2.0, HORIZONTAL_ALIGNMENT_CENTER, 0)

# ---------- the little race boat (the menus' thread) ----------

## A race boat from the side, going right: hull, stripe, windscreen, somebody at the wheel, spray behind it. `r` = half
## its length, `at` = its middle at the waterline, `a` = how far it has come (it lifts and dips with it).
static func skiff(c: CanvasItem, at: Vector2, r: float, a: float, col: Color = Color("ff5a3c"), alpha: float = 1.0) -> void:
	var tilt := -0.10 + 0.05 * sin(a * 0.9)
	var o := at + Vector2(0, -r * 0.10 + r * 0.06 * sin(a * 0.9 + 1.0))
	var x := Vector2(cos(tilt), sin(tilt)) * r
	var y := Vector2(-sin(tilt), cos(tilt)) * r
	var put := func(list: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in list:
			out.append(o + x * float(p[0]) + y * float(p[1]))
		return out
	var sp := PackedVector2Array()                             # the spray
	for i in 9:
		var u := fposmod(i / 9.0 + a * 0.23, 1.0)
		var p := at + Vector2(-r * (0.9 + 1.3 * u), -r * (0.55 * sin(PI * minf(u * 1.25, 1.0)) * (0.5 + 0.5 * fposmod(i * 0.37, 1.0))))
		sp.append(p)
		sp.append(p + Vector2(-r * 0.16, -r * 0.05 + r * 0.16 * u))
	c.draw_multiline(sp, Color(1, 1, 1, 0.85 * alpha), maxf(1.5, r * 0.11))
	c.draw_colored_polygon(put.call([[-1.0, -0.30], [0.35, -0.34], [1.16, -0.40], [0.72, 0.12], [-0.98, 0.16]]), Color(0.01, 0.06, 0.1, alpha))
	c.draw_colored_polygon(put.call([[-0.93, -0.24], [0.35, -0.28], [1.02, -0.35], [0.80, -0.10], [-0.92, -0.06]]), Color(col, alpha))
	c.draw_colored_polygon(put.call([[-0.92, -0.04], [0.78, -0.08], [0.66, 0.07], [-0.92, 0.10]]), Color(1, 1, 1, alpha))
	c.draw_colored_polygon(put.call([[0.10, -0.32], [0.36, -0.32], [0.16, -0.62], [0.06, -0.62]]), Color(0.55, 0.86, 1.0, 0.9 * alpha))
	c.draw_colored_polygon(put.call([[-1.18, -0.44], [-0.94, -0.44], [-0.94, 0.0], [-1.10, 0.12]]), Color(0.12, 0.14, 0.18, alpha))
	c.draw_circle(o + x * -0.18 + y * -0.56, r * 0.19, Color(0.01, 0.06, 0.1, alpha))
	c.draw_circle(o + x * -0.18 + y * -0.56, r * 0.14, Color(1.0, 0.82, 0.25, alpha))

# ---------- the head of a screen ----------

class Head extends Control:
	const T = preload("res://scripts/games/wave_kings/wave_kings_tiles.gd")
	var head := ""
	var coins := -1
	var skull := false
	var back_w := 128.0
	var big := 0.8           # height of the letters, of the head's
	var lbl := Label.new()
	var t := 9.0             # since the screen came in: the boat runs along under the name

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.05, 0.08, 0.9))
		add_child(lbl)

	func _wide() -> float:
		return S.title_font(self).get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")).x

	## Where the name and its boat end.
	func end_x() -> float:
		return back_w + 20.0 + _wide() + size.y * 0.3 * 2.9

	func place() -> void:
		var h := size.y
		var f: Font = S.title_font(self)
		var room := size.x - back_w - 20.0 - (h * 1.3) - (0.0 if coins < 0 else 180.0)
		var fs := int(h * big)
		while fs > 16 and f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		lbl.text = head
		lbl.add_theme_font_override("font", f)
		lbl.add_theme_font_size_override("font_size", fs)
		lbl.add_theme_constant_override("outline_size", int(fs * 0.2))
		lbl.position = Vector2(back_w + 20.0, 0)
		lbl.size = Vector2(maxf(room, 10.0), h * 0.92)
		queue_redraw()

	func _process(d: float) -> void:
		if is_visible_in_tree() and t < 1.6:
			t += d
			queue_redraw()

	func _draw() -> void:
		var h := size.y
		var tone: Color = S.accent(skull)
		var u := 1.0 - pow(1.0 - clampf(t / 0.8, 0.0, 1.0), 3.0)
		var x0 := back_w + 20.0
		var r := h * 0.27
		var x := x0 + (_wide() + r * 1.9) * u
		S.wash(self, Rect2(x0, h * 0.86, maxf(x - x0 - r, 1.0), h * 0.16), Color(tone, 0.9), t * 0.5)
		T.skiff(self, Vector2(x, h * 0.93), r, 1.0 + t * 5.0, Color("ff5a3c") if not skull else tone)
		if coins >= 0:
			var word := str(coins)
			var fs := int(h * 0.42)
			var w := S.wide(self, word, fs)
			S.text(self, Vector2(size.x - w - 34.0, h * 0.62), word, fs, Color.WHITE)
			S.coin(self, Vector2(size.x - w - 62.0, h * 0.47), h * 0.22)

## The way back: a wave at the screen's edge with an arrow cut into it.
class BackButton extends Button:
	var skull := false

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _draw() -> void:
		var col: Color = S.accent(skull)
		if is_pressed():
			col = col.darkened(0.25)
		elif is_hovered():
			col = col.lightened(0.25)
		var r := Rect2(0, size.y * 0.12, size.x, size.y * 0.76)
		S.fill(self, S.curl(r, size.x * 0.26), col)
		var c := Vector2(size.x * 0.36, size.y * 0.5)
		var q := size.y * 0.2
		draw_colored_polygon(PackedVector2Array([c + Vector2(-q * 1.2, 0), c + Vector2(0, -q), c + Vector2(0, -q * 0.38), c + Vector2(q * 1.3, -q * 0.38), c + Vector2(q * 1.3, q * 0.38), c + Vector2(0, q * 0.38), c + Vector2(0, q)]), S.NIGHT)

# ---------- the photo panels (Race, Multiplayer) ----------

## A leaning photo that stands in the water like a sail: what it is lies written in the water at its foot.
class Band extends Button:
	const T = preload("res://scripts/games/wave_kings/wave_kings_tiles.gd")
	const LEAN_X := 0.055         # of the height
	var word := ""
	var tex: Texture2D = null
	var sign_ := ""               # cup / flag / clock / duo / host / join
	var skull := false
	var cy := 0.45                # which height of the photo it shows
	var nr := 0
	var t := 0.0
	var hot := 0.0
	var slid := 0.0               # it comes up out of the water when the screen opens
	var wait := 0.0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func enter(after: float) -> void:
		slid = 0.0
		wait = after

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			wait -= d
			if wait <= 0.0:
				slid = move_toward(slid, 1.0, d * 2.6)
			hot = move_toward(hot, 1.0 if is_hovered() or is_pressed() else 0.0, d * 5.0)
			queue_redraw()

	func _draw() -> void:
		if size.x < 40.0 or slid <= 0.0:
			return
		var up := 1.0 - pow(1.0 - slid, 3.0)
		var wide := size.x > size.y * 1.6            # upright phones: three wide ones over each other
		var foot := clampf(size.y * (0.24 if not wide else 0.36), 74.0, 132.0)
		var line := size.y - foot                       # the waterline
		var top := lerpf(line, 10.0 - 8.0 * hot, up)
		var tone: Color = S.accent(skull)
		var lean := (line - top) * LEAN_X
		var a := Vector2(lean, top)
		var b := Vector2(size.x, top)
		var wave: Array = []
		for i in 25:
			var u := i / 24.0
			var x := lerpf(size.x - lean * 0.2, 0.0, u)
			wave.append(Vector2(x, line + 9.0 * sin(x * 0.021 + t * 1.5 + nr * 2.0) + 4.0 * sin(x * 0.05 - t * 2.1)))
		var pts := PackedVector2Array([a, b])
		for p in wave:
			pts.append(p)
		var shade := PackedVector2Array()
		for p in pts:
			shade.append(p + Vector2(7, 8))
		draw_colored_polygon(shade, Color(0, 0.03, 0.06, 0.45))
		T.photo(self, tex, pts, Color.WHITE if not is_pressed() else Color(0.75, 0.75, 0.75), 1.03 + 0.02 * sin(t * 0.3 + nr) + hot * 0.05, cy, 0.5)
		# the water in front of its foot
		var low := PackedVector2Array(wave)
		low.append(Vector2(0, size.y))
		low.append(Vector2(size.x - lean * 0.2, size.y))
		var deep := Color(0.01, 0.1, 0.16, 0.94)
		draw_colored_polygon(low, deep)
		draw_polyline(PackedVector2Array(wave), Color(tone.lerp(S.GOLD, hot), 1.0), 5.0 + 3.0 * hot, true)
		if hot > 0.01:
			draw_polyline(PackedVector2Array([wave[-1], a, b, wave[0]]), Color(S.GOLD, hot), 5.0, true)
		var fs := int(clampf(foot * 0.42, 24.0, 50.0))
		var m := foot * 0.32
		if wide:
			_mark(Vector2(m * 1.7, line + foot * 0.54), m, tone)
			S.text(self, Vector2(m * 3.2, line + foot * 0.54 + fs * 0.36), word, fs, Color.WHITE.lerp(S.GOLD, hot), size.x - m * 3.6)
		else:
			_mark(Vector2(size.x * 0.5, line - 6.0 + 4.0 * sin(t * 1.5 + nr)), clampf(size.x * 0.13, 30.0, 54.0), tone)
			S.text(self, Vector2(10.0, size.y - foot * 0.22), word, fs, Color.WHITE.lerp(S.GOLD, hot), size.x - 24.0, HORIZONTAL_ALIGNMENT_CENTER)

	func _mark(c: Vector2, r: float, tone: Color) -> void:
		match sign_:
			"cup":
				var cup: Texture2D = T.pic("cup_kings_gold")
				if cup != null:
					T.whole(self, cup, Rect2(c - Vector2(r, r) * 1.3, Vector2(r, r) * 2.6))
			"flag":
				draw_line(c + Vector2(-r * 0.8, -r), c + Vector2(-r * 0.8, r * 0.9), Color.WHITE, r * 0.14)
				for row in 3:
					for col in 4:
						var wave := sin(t * 5.0 + col * 0.9) * r * 0.08
						draw_rect(Rect2(c + Vector2(-r * 0.7 + col * r * 0.45, -r * 0.95 + row * r * 0.4 + wave), Vector2(r * 0.46, r * 0.41)), Color.WHITE if (row + col) % 2 == 0 else S.NIGHT)
			"clock":
				draw_circle(c, r, Color(0.01, 0.05, 0.08, 0.85))
				draw_arc(c, r * 0.88, 0.0, TAU, 32, Color.WHITE, r * 0.16, true)
				draw_rect(Rect2(c + Vector2(-r * 0.14, -r * 1.3), Vector2(r * 0.28, r * 0.26)), Color.WHITE)
				draw_arc(c, r * 0.6, -PI / 2.0, -PI / 2.0 + fmod(t * 2.0, TAU), 24, Color(tone, 0.9), r * 0.18, true)
				draw_line(c, c + Vector2.from_angle(t * 2.0 - PI / 2.0) * r * 0.66, Color.WHITE, r * 0.12, true)
			"duo":
				for i in 2:
					var o := c + Vector2((i * 1.3 - 0.65) * r, 0)
					T.skiff(self, o + Vector2(0, r * (0.7 * i - 0.1)), r * 0.72, t * 5.0 + i, [S.RED, S.GOLD][i])
			"host", "join":
				T.skiff(self, c + Vector2(0, r * 0.3), r * 0.95, t * 5.0, tone)
				var o := c + Vector2(r * 0.7, r * 0.6)
				draw_circle(o, r * 0.46, S.GO if sign_ == "host" else S.GOLD)
				if sign_ == "host":
					draw_rect(Rect2(o - Vector2(r * 0.26, r * 0.07), Vector2(r * 0.52, r * 0.14)), S.NIGHT)
					draw_rect(Rect2(o - Vector2(r * 0.07, r * 0.26), Vector2(r * 0.14, r * 0.52)), S.NIGHT)
				else:
					draw_colored_polygon(PackedVector2Array([o + Vector2(-r * 0.17, -r * 0.27), o + Vector2(r * 0.28, 0), o + Vector2(-r * 0.17, r * 0.27)]), S.NIGHT)

# ---------- tap areas shared by the drawn grids ----------

class Tiles extends Control:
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

# ---------- course cards ----------

## races: [{"track", "mirror", "tag", "name", "bits": [[text, colour]], "best", "medal", "lock"}]
## The water at the foot of a card is the course itself, seen from the side: how rough it is, and where a river falls.
class CourseCards extends Tiles:
	const T = preload("res://scripts/games/wave_kings/wave_kings_tiles.gd")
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
		var c := n if size.x > size.y * 1.25 else (1 if n < 4 else 2)
		if n > 4 and size.x < size.y * 2.2:
			c = 3 if size.x > size.y else 2
		var rows := ceili(n / float(c))
		var gap := 18.0
		var w := (size.x - gap * (c - 1)) / c
		var h := (size.y - gap * (rows - 1)) / rows
		w = minf(w, h * 1.9) if rows == 1 else w
		for i in n:
			var in_row := mini(c, n - (i / c) * c)
			var x0 := (size.x - in_row * w - (in_row - 1) * gap) / 2.0
			cells.append(Rect2(x0 + (i % c) * (w + gap), (i / c) * (h + gap), w, h))

	func _draw() -> void:
		var tone: Color = S.accent(skull)
		var earth := Color(0.01, 0.1, 0.16, 0.95)
		for i in mini(races.size(), cells.size()):
			var r: Rect2 = cells[i]
			var it: Dictionary = races[i]
			var ti := int(it.track)
			var small := r.size.y < 150.0 or r.size.x < 230.0
			var on := i == pick
			var hot := over == i
			var lock: bool = it.get("lock", false)
			if on:      # it comes forward
				r = r.grow(5.0 + 1.5 * sin(t * 4.0))
			var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
			draw_rect(Rect2(r.position + Vector2(3, 7), r.size), Color(0, 0, 0, 0.5))
			T.photo(self, T.pic("track_" + str(Tracks.TRACKS[ti].id)), box, Color(0.42, 0.4, 0.4) if lock else (Color.WHITE if hot or on or pick < 0 else Color(0.74, 0.72, 0.7)), 1.12 if hot else 1.04, 0.45)
			# the water
			var foot := clampf(r.size.y * 0.3, 40.0, 84.0)
			var up := minf(r.size.y * 0.24, 90.0)
			var pts := PackedVector2Array([Vector2(r.position.x, r.end.y)])
			var ridge := PackedVector2Array()
			for k in 60:
				var h := T.swell(ti, k / 59.0, t, it.get("mirror", false))
				ridge.append(Vector2(r.position.x + r.size.x * k / 59.0, r.end.y - foot - h * up))
			pts.append_array(ridge)
			pts.append(r.end)
			draw_colored_polygon(pts, earth)
			draw_polyline(ridge, tone if not lock else Color(1, 1, 1, 0.4), 3.0, true)
			if hot or on:      # somebody is out on it
				var u := fmod(t * 0.16, 1.0) * 58.0
				var p := ridge[int(u)].lerp(ridge[int(u) + 1], fmod(u, 1.0))
				T.skiff(self, p, 15.0, t * 7.0, S.GOLD)
			# from above, in the corner
			var mw := minf(r.size.y - foot - up * 0.7, r.size.x * 0.42) * 0.9
			T.outline_of(self, ti, Rect2(r.end.x - mw - 12.0, r.position.y + 10.0, mw, mw), clampf(mw * 0.04, 2.0, 5.0), it.get("mirror", false), Color(1, 1, 1, 0.95 if not lock else 0.5))
			var tag := str(it.get("tag", ""))
			if tag != "":
				var tf := int(clampf(r.size.y * 0.1, 14.0, 22.0))
				var tw := S.wide(self, tag, tf) + 34.0
				S.fill(self, S.curl(Rect2(r.position, Vector2(tw, tf * 1.55)), 16.0), S.GOLD)
				S.text(self, r.position + Vector2(9, tf * 1.16), tag, tf, S.NIGHT, -1.0, HORIZONTAL_ALIGNMENT_LEFT, 0)
			if int(it.get("medal", 0)) > 0:
				T.medal(self, r.position + Vector2(30.0, 30.0), 18.0, int(it.medal))
			var fs := int(clampf(foot * 0.42, 16.0, 30.0))
			var bits: Array = it.get("bits", [])
			var one_row: bool = small or (bits.is_empty() and str(it.get("best", "")) == "")
			S.text(self, Vector2(r.position.x + 12.0, r.end.y - fs * (0.6 if one_row else 1.32)), str(it.name), fs, Color.WHITE, r.size.x - 22.0)
			if not one_row:
				var y := r.end.y - fs * 0.38
				var f2 := int(fs * 0.68)
				var x := r.position.x + 13.0
				for bit in bits:
					S.text(self, Vector2(x, y), str(bit[0]), f2, bit[1])
					x += S.wide(self, str(bit[0]), f2) + f2
				if str(it.get("best", "")) != "":
					S.text(self, Vector2(r.position.x + r.size.x * 0.5, y), str(it.best), f2, S.GOLD, r.size.x * 0.5 - 14.0, HORIZONTAL_ALIGNMENT_RIGHT)
			if lock:
				S.lock(self, Vector2(r.position.x + r.size.x * 0.3, r.position.y + (r.size.y - foot) * 0.42), minf(r.size.y * 0.13, 32.0), Color.WHITE)
			if on:
				draw_rect(r, S.GOLD, false, 5.0)

# ---------- the regatta ----------

## cups: [{"id", "open", "place"}]: one sea from left to right, calm at the first cup and high at the last; every trophy
## stands on its own pontoon and rides the waves.
class Regatta extends Tiles:
	const T = preload("res://scripts/games/wave_kings/wave_kings_tiles.gd")
	var cups: Array = []
	var pick := 0
	var pop := 0.0

	func show_cups(p: Array, p_pick: int) -> void:
		if p_pick != pick:
			pop = 1.0
		cups = p
		pick = p_pick
		place()

	func place() -> void:
		cells.clear()
		var n := cups.size()
		if n == 0 or size.x < 20.0:
			return
		for i in n:
			cells.append(Rect2(i * size.x / n, 0, size.x / n, size.y))

	func _process(d: float) -> void:
		pop = maxf(0.0, pop - d * 3.0)
		super(d)

	## The height of the water at x (0..1), pixels up from the lower edge.
	func _up(x: float) -> float:
		var big := 0.012 + 0.075 * x * x
		return size.y * (0.20 + 0.05 * x + big * sin(x * 17.0 - t * 1.1) + big * 0.45 * sin(x * 39.0 + t * 1.7))

	func _draw() -> void:
		if cells.is_empty():
			return
		var tone: Color = S.accent(skull)
		var pts := PackedVector2Array([Vector2(0, size.y)])
		var edge := PackedVector2Array()
		for i in 81:
			var x := i / 80.0
			edge.append(Vector2(x * size.x, size.y - _up(x)))
		pts.append_array(edge)
		pts.append(size)
		# far water behind, then the row the pontoons float on; what is open is lit, the rest lies in the dark
		var back := PackedVector2Array([Vector2(0, size.y)])
		for i in 41:
			var x := i / 40.0
			back.append(Vector2(x * size.x, size.y - _up(fmod(x + 0.07, 1.0)) * 1.12 - size.y * 0.035))
		back.append(size)
		draw_colored_polygon(back, Color("0b5269", 0.8) if not skull else Color("2a1746", 0.8))
		var sea := Color("063449") if not skull else Color("150b24")
		var last := 0
		for i in cups.size():
			if cups[i].open:
				last = i
		var upto := int(80.0 * (last + 0.5) / cups.size())
		_pontoons()
		draw_colored_polygon(pts, Color(sea, 0.9))
		draw_polyline(edge, Color(1, 1, 1, 0.25), 4.0, true)
		draw_polyline(edge.slice(0, upto + 1), tone, 5.0, true)
		var ride := fmod(t * 0.05, 1.0) * upto
		var at := edge[int(ride)].lerp(edge[mini(int(ride) + 1, 80)], fmod(ride, 1.0))
		T.skiff(self, at + Vector2(0, 3.0), 15.0, t * 6.0, S.GOLD)

	func _pontoons() -> void:
		for i in cups.size():
			var r: Rect2 = cells[i]
			var it: Dictionary = cups[i]
			var on := i == pick
			var cx := (i + 0.5) / cups.size()
			var foot := Vector2(cx * size.x, size.y - _up(cx) + 5.0)
			if on:
				draw_polygon(PackedVector2Array([Vector2(foot.x - r.size.x * 0.1, 0), Vector2(foot.x + r.size.x * 0.1, 0), Vector2(foot.x + r.size.x * 0.46, foot.y), Vector2(foot.x - r.size.x * 0.46, foot.y)]), PackedColorArray([Color(1, 0.9, 0.65, 0.36), Color(1, 0.9, 0.65, 0.36), Color(1, 0.8, 0.5, 0.02), Color(1, 0.8, 0.5, 0.02)]))
			var tilt := (_up(cx + 0.02) - _up(cx - 0.02)) / (size.x * 0.04) * 0.6
			var ax := Vector2(cos(tilt), -sin(tilt)) * r.size.x * 0.3
			var ay := Vector2(0, 1)
			for q in [-0.7, 0.7]:      # two barrels carry it
				draw_circle(foot + ax * q + ay * 4.0, r.size.x * 0.05 + 4.0, Color("e8542f") if it.open else Color("5a6672"))
			draw_colored_polygon(PackedVector2Array([foot - ax - ay * 12.0, foot + ax - ay * 12.0, foot + ax + ay * 2.0, foot - ax + ay * 2.0]), (Color("e9eef2") if it.open else Color("7c8894")) if not on else S.GOLD)
			foot.y -= 11.0
			var won: bool = int(it.place) <= 3
			var metal: String = ["gold", "silver", "bronze"][int(it.place) - 1] if won else ("gold" if it.open else "silver")
			var tex := T.pic("cup_%s_%s" % [it.id, metal])
			var h := size.y * ((0.56 + 0.04 * pop) if on else (0.44 if over != i else 0.48))
			if tex != null:
				var ts := tex.get_size()
				h = minf(h, r.size.x * 1.05 * ts.y / ts.x)
				var w := h * ts.x / ts.y
				var tint := Color.WHITE
				if not it.open:
					tint = Color(0.3, 0.26, 0.26)
				elif not won:
					tint = Color(0.72, 0.68, 0.64) if not on else Color(0.95, 0.93, 0.9)
				draw_texture_rect(tex, Rect2(foot.x - w / 2.0, foot.y - h + h * 0.015, w, h), false, tint)
				if won and it.open:
					var g := fmod(t * 0.45 + i * 0.37, 2.4)
					if g < 1.0:
						var p := Vector2(foot.x - w * 0.3 + w * 0.6 * g, foot.y - h * 0.82)
						var s := h * 0.07 * sin(g * PI)
						for d in [Vector2(1, 0), Vector2(0, 1)]:
							draw_line(p - d * s, p + d * s, Color.WHITE, 2.5)
			if not it.open:
				S.lock(self, foot - Vector2(0, h * 0.5), minf(r.size.x * 0.11, 20.0), Color(1, 1, 1, 0.9))
			elif won:
				T.medal(self, foot + Vector2(r.size.x * 0.27, -14.0), minf(r.size.x * 0.12, 17.0), int(it.place))

# ---------- the Garage's plates ----------

## One page of things to wear, as rounded plates in rows. items: Unlocks.list(kind); state(i) -> "worn" / "own" / "buy" / "free" (to a subscriber) / "earn".
class Plates extends Tiles:
	const T = preload("res://scripts/games/wave_kings/wave_kings_tiles.gd")
	var kind := "boat"
	var pick := 0
	var page := 0
	var cols := 4
	var rows := 3
	var shop := false          # the Shop's wares; else what the player has (`mine`)
	var mine: Array = []
	var state: Callable
	var on_page: Callable
	var _plate: StyleBoxFlat

	func _init() -> void:
		super()
		_plate = StyleBoxFlat.new()
		_plate.set_corner_radius_all(20)
		_plate.set_border_width_all(0)
		_plate.border_width_bottom = 5

	func items() -> Array:
		return Unlocks.wares(kind) if shop else mine

	func per() -> int:
		return cols * rows

	func pages() -> int:
		return ceili(items().size() / float(per()))

	func open_at(i: int) -> void:
		pick = i
		page = i / per()

	func place() -> void:
		cells.clear()
		var gap := 14.0
		var w := (size.x - gap * (cols - 1)) / cols
		var h := (size.y - 22.0 - gap * (rows - 1)) / rows
		for i in per():
			cells.append(Rect2((i % cols) * (w + gap), (i / cols) * (h + gap), w, h))

	func hit(p: Vector2) -> int:
		if p.y > size.y - 20.0:
			return -1
		var i := super(p)
		return i if i >= 0 and page * per() + i < items().size() else -1

	func picked(i: int, _at: Vector2) -> void:
		on_pick.call(page * per() + i)

	func _draw() -> void:
		var tone: Color = S.accent(skull)
		var all: Array = items()
		for c in cells.size():
			var i := page * per() + c
			var r: Rect2 = cells[c]
			var there := i < all.size()
			var on := there and i == pick
			if not there:
				continue
			var st := str(state.call(i))
			_plate.bg_color = Color(0.02, 0.11, 0.17, 0.82) if not on else Color(0.05, 0.3, 0.42, 0.95)
			if over == c and not on:
				_plate.bg_color = _plate.bg_color.lightened(0.1)
			_plate.border_color = Color(tone, 0.55) if not on else S.GOLD
			draw_style_box(_plate, r)
			var foot := clampf(r.size.y * 0.24, 22.0, 34.0)
			_thing(all[i], i, Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 10 + foot)), st)
			var fs := int(foot * 0.62)
			var y := r.end.y - foot * 0.36
			match st:
				"worn":
					S.text(self, Vector2(r.position.x + 6.0, y), tr("In use").to_upper(), fs, S.GO, r.size.x - 12.0, HORIZONTAL_ALIGNMENT_CENTER, 3)
				"own":
					var c0 := Vector2(r.get_center().x, y - fs * 0.35)
					draw_polyline(PackedVector2Array([c0 + Vector2(-9, 0), c0 + Vector2(-2, 7), c0 + Vector2(11, -8)]), S.GO, 4.0, true)
				"buy", "free":      # a subscriber sees the price too
					var price := str(int(all[i].price))
					var w := S.wide(self, price, fs) + fs * 1.1
					S.coin(self, Vector2(r.get_center().x - w / 2.0 + fs * 0.4, y - fs * 0.35), fs * 0.42)
					S.text(self, Vector2(r.get_center().x - w / 2.0 + fs * 1.0, y), price, fs, S.GOLD, -1.0, HORIZONTAL_ALIGNMENT_LEFT, 3)
				"earn":
					_starlet(Vector2(r.get_center().x, y - fs * 0.35), fs * 0.62, S.GOLD)
			if on:
				var b := 1.5 + 1.5 * sin(t * 5.0)
				T.corners(self, r.grow(3.0 + b), minf(r.size.x, r.size.y) * 0.24, 6.0, S.GOLD)
		# which page this is
		var n := pages()
		if n > 1:
			for p in n:
				S.fill(self, S.strip(Rect2(size.x / 2.0 + (p - n / 2.0) * 34.0, size.y - 9.0, 26.0, 8.0)), S.GOLD if p == page else Color(1, 1, 1, 0.3))

	func _starlet(c: Vector2, r: float, col: Color) -> void:
		var p := PackedVector2Array()
		for i in 10:
			p.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * r * (1.0 if i % 2 == 0 else 0.45))
		draw_colored_polygon(p, col)

	func _thing(it: Dictionary, i: int, r: Rect2, st: String) -> void:
		var tint := Color.WHITE if st != "earn" else Color(0.5, 0.55, 0.66)
		match kind:
			"boat", "rider":
				T.whole(self, T.pic(("boat_" if kind == "boat" else "rider_") + str(it.id)), r, tint)
			"color":
				var c := r.get_center()
				var q := minf(r.size.x, r.size.y) * 0.4
				var col: Color = it.col
				# a splash of paint in a round pot
				draw_circle(c + Vector2(0, 3), q * 1.12, Color(0, 0, 0, 0.45))
				draw_circle(c, q * 1.1, Color("cfd8e6") if st != "earn" else Color("6a7486"))
				draw_circle(c, q * 0.95, col.darkened(0.25))
				draw_circle(c + Vector2(0, q * 0.06), q * 0.86, col)
				draw_arc(c, q * 0.62, PI * 1.05, PI * 1.5, 12, Color(1, 1, 1, 0.75 if it.get("shine", false) else 0.35), q * 0.18, true)
				if st == "earn":
					draw_circle(c, q * 1.1, Color(0.04, 0.06, 0.12, 0.45))
			"trail":
				T.trail(self, str(it.id), r, t, st == "earn")

## What flies up behind the boat, moving.
static func trail(c: CanvasItem, id: String, r: Rect2, t: float, dim: bool) -> void:
	var a := 1.0 if not dim else 0.45
	var o := Vector2(r.end.x - r.size.x * 0.14, r.get_center().y + r.size.y * 0.16)
	var wr := minf(r.size.x, r.size.y) * 0.2
	if id != "none":
		for i in 12:
			var u := fmod(i / 12.0 + t * 0.55, 1.0)
			var p := o + Vector2(-u * r.size.x * 0.74 - wr * 0.6, sin(i * 2.3 + t * 2.0) * r.size.y * 0.13 * (0.4 + u) - u * r.size.y * 0.14)
			var s := wr * (0.36 + 0.3 * absf(sin(i * 1.7))) * (1.0 - u * 0.55)
			var q := a * (1.0 - u * u)
			match id:
				"bubbles":
					c.draw_arc(p, s, 0.0, TAU, 14, Color(0.6, 0.9, 1.0, q), 2.5, true)
				"petals":
					c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s, 0), p + Vector2(0, -s * 0.6), p + Vector2(s, 0), p + Vector2(0, s * 0.6)]), Color(1.0, 0.62, 0.78, q))
				"sparks":
					c.draw_line(p, p + Vector2(-s * 2.0, s * 0.6), Color(1.0, 0.85, 0.3, q), 3.0)
				"coins":
					c.draw_circle(p, s * 0.95, Color(0.85, 0.55, 0.05, q))
					c.draw_circle(p, s * 0.7, Color(1.0, 0.82, 0.2, q))
				"fire":
					c.draw_circle(p, s * 1.25, Color(1.0, 0.35 + 0.4 * (1.0 - u), 0.1, q * 0.75))
				"ice":
					for k in 3:
						var d := Vector2.from_angle(PI * k / 3.0 + i) * s
						c.draw_line(p - d, p + d, Color(0.75, 0.95, 1.0, q), 2.0)
				"stars":
					var st := PackedVector2Array()
					for k in 10:
						st.append(p + Vector2.from_angle(TAU * k / 10.0 + t) * s * (1.2 if k % 2 == 0 else 0.5))
					c.draw_colored_polygon(st, Color(1.0, 0.95, 0.5, q))
				"rainbow":
					for k in 5:
						c.draw_line(p + Vector2(-s * 2.2, (k - 2) * wr * 0.22), p + Vector2(s, (k - 2) * wr * 0.22), Color.from_hsv(k / 6.0, 0.8, 1.0, q * 0.8), wr * 0.2)
	skiff(c, o + Vector2(0, wr * 0.4), wr * 1.35, t * 5.0, Color("ff5a3c"), a)

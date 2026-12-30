extends Control

## The Hunt: everything drawn over the 3D view, bare words and thin lines, no boxes. Three pictures: walking (compass,
## wind, what you can hear, tracks), the scope (lens, cross, hold-over marks, breath, what you look at) and the film
## (organ names with lines to them, what was hit and why it matters). Reads the game and the rules, changes nothing.

const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const E = preload("res://scripts/games/sniper_hold/sniper_hold_engine.gd")
const GOLD := Color("ffc857")
const BONE := Color("f6ecd6")
const RED := Color("ff5a48")
const GREEN := Color("7fdc7a")
const BLUE := Color("8fd2ff")
const DARK := Color(0.02, 0.03, 0.04)

var game
var f: Font
var u := 1.0                     # size of everything: 1 on a 720-high screen
var said: Array = []             # what is heard: {yaw, text, t, col}
var cards: Array = []            # what was won: {head, col, lines, t}
var note := ""                   # one line in the middle: a hint or what just happened
var note_col := BONE
var note_t := 0.0
var clock := 0.0
var name_k := 0.0                # how far the name of the watched animal has faded in

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reset() -> void:
	said.clear()
	cards.clear()
	note_t = 0.0

func say(text: String, col: Color = BONE, secs: float = 3.2) -> void:
	note = text
	note_col = col
	note_t = secs

func heard(yaw: float, text: String, col: Color) -> void:
	said = said.filter(func(s): return s.text != text)
	said.append({"yaw": yaw, "text": text, "t": 5.0, "col": col})
	if said.size() > 3:
		said.pop_front()

func card(head: String, col: Color, lines: Array) -> void:
	cards = [{"head": head, "col": col, "lines": lines, "t": 5.0}]

## The glass itself is a shader behind these lines (sniper_hold_lens.gd): the tube, the soft edge, the dark crescent of an eye
## that is not quite behind it.
func _glass() -> void:
	var g: ColorRect = game.lens.glass
	g.visible = game.phase == "hunt" and game.engine.scoped
	if g.visible:
		g.size = size
		g.material.set_shader_parameter("px", size)
		g.material.set_shader_parameter("r", lens())
		var s: Vector2 = game.engine.sway()
		g.material.set_shader_parameter("off", (Vector2(s.x, -s.y) * 1100.0 * u).limit_length(lens() * 0.16))

func tick(dt: float) -> void:
	clock += dt
	_glass()
	note_t = maxf(note_t - dt, 0.0)
	for l in [said, cards]:
		for s in l.duplicate():
			s.t -= dt
			if s.t <= 0.0:
				l.erase(s)
	queue_redraw()

# ------------------------------------------------ pieces

func text(at: Vector2, s: String, fs: float, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	var n := maxi(12, int(fs * u))
	if w > 0.0:
		while n > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > w:
			n -= 1
	draw_string_outline(f, at, s, align, w, n, maxi(4, int(n * 0.28)), Color(0, 0, 0, 0.75 * col.a))
	draw_string(f, at, s, align, w, n, col)

func mid(y: float, s: String, fs: float, col: Color, w: float = 0.0) -> void:
	var ww := size.x * 0.92 if w <= 0.0 else w
	text(Vector2((size.x - ww) * 0.5, y), s, fs, col, HORIZONTAL_ALIGNMENT_CENTER, ww)

func tri(a: Vector2, dir: Vector2, r: float, col: Color) -> void:
	var s := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([a + dir * r, a - dir * r * 0.7 + s * r * 0.75, a - dir * r * 0.7 - s * r * 0.75]), col)

func _draw() -> void:
	if game == null or f == null:
		f = get_theme_default_font()
	if game == null or game.phase == "":
		return
	u = clampf(size.y / 720.0, 0.72, 1.5)
	if size.y > size.x:
		u = clampf(size.x / 720.0, 0.72, 1.3)
	match game.phase:
		"load":
			_loading()
		"film":
			_film()
		"hunt":
			var e = game.engine
			if e.scoped:
				_scope(e)
			_top(e)
			if not e.scoped:
				_walk(e)
			_bottom(e)
			_words(e)

func _loading() -> void:
	var r: Dictionary = Data.REGIONS[game.region]
	draw_rect(Rect2(Vector2.ZERO, size), Color("0d120e"))
	var k: float = game.load_k
	mid(size.y * 0.36, tr(r.name).to_upper(), 64, BONE)
	mid(size.y * 0.36 + 46 * u, tr(r.place), 28, GOLD)
	var w := size.x * 0.34
	var a := Vector2((size.x - w) * 0.5, size.y * 0.58)
	draw_line(a, a + Vector2(w, 0), Color(1, 1, 1, 0.18), 5 * u)
	draw_line(a, a + Vector2(w * k, 0), GOLD, 5 * u)
	mid(size.y * 0.74, game.load_tip, 25, Color(BONE, 0.9), size.x * 0.8)
	mid(size.y - 24 * u, Data.VERSION, 18, Color(BONE, 0.5))

# ------------------------------------------------ the top of the picture

func bearing_x(e, yaw: float) -> float:
	return wrapf(e.yaw - yaw, -PI, PI)

func _top(e) -> void:
	# compass
	var half := minf(size.x * 0.21, 270.0 * u)
	var c := Vector2(size.x * 0.5, 34 * u)
	var span := deg_to_rad(75.0)
	for i in 24:
		var y := -i * PI / 12.0
		var d := bearing_x(e, y)
		if absf(d) > span:
			continue
		var x := c.x + d / span * half
		var a := 1.0 - pow(absf(d) / span, 2.0)
		if i % 6 == 0:
			text(Vector2(x - 20 * u, c.y + 9 * u), tr(["N", "E", "S", "W"][i / 6]), 25, Color(BONE if i > 0 else RED, a), HORIZONTAL_ALIGNMENT_CENTER, 40 * u)
		else:
			draw_line(Vector2(x, c.y - 5 * u), Vector2(x, c.y + (5 if i % 3 == 0 else 1) * u), Color(BONE, a * 0.8), 2 * u)
	draw_line(Vector2(c.x, c.y + 16 * u), Vector2(c.x, c.y + 24 * u), GOLD, 3 * u)
	# animals you know, on the compass: white = calm, yellow = head up, red = it knows
	for a in e.animals:
		if not a.spotted or not e.alive(a):
			continue
		var d := bearing_x(e, atan2(-(a.pos.x - e.pos.x), -(a.pos.z - e.pos.z)))
		if absf(d) < span:
			var col := BONE if a.sus < 0.3 else (GOLD if a.sus < 0.99 and a.state in ["graze", "walk", "called", "alert"] else RED)
			draw_circle(Vector2(c.x + d / span * half, c.y + 20 * u), 4.5 * u, col)
	# what you hear
	for s in said:
		var d := clampf(bearing_x(e, s.yaw), -span, span)
		var x := c.x + d / span * half
		var a := minf(s.t, 1.0)
		for k in 3:
			var r := (6.0 + k * 6.0 + fmod(clock * 9.0, 6.0)) * u
			draw_arc(Vector2(x, c.y + 40 * u), r, -PI * 0.8, -PI * 0.2, 10, Color(s.col, a * (1.0 - r / (26.0 * u))), 2.5 * u)
	if not said.is_empty():
		var s: Dictionary = said[-1]
		mid(c.y + 66 * u, s.text, 22, Color(s.col, minf(s.t, 1.0)), size.x * 0.5)
	# the wind: where it blows, seen from where you look
	var w := Vector2(size.x - 60 * u, 44 * u)
	var ang: float = atan2(e.wind.y, e.wind.x) + e.yaw            # 0 = to your right on the picture
	var dir := Vector2(cos(ang), sin(ang))
	var bad := _smelled(e)
	var wc := RED if bad else BLUE
	draw_line(w - dir * 19 * u, w + dir * 9 * u, Color(0, 0, 0, 0.55), 8 * u)
	tri(w + dir * 14 * u, dir, 13 * u, Color(0, 0, 0, 0.55))
	draw_line(w - dir * 17 * u, w + dir * 8 * u, wc, 4 * u)
	tri(w + dir * 14 * u, dir, 9 * u, wc)
	text(w + Vector2(-150 * u, 9 * u), "%.0f m/s" % maxf(1.0, e.wind.length()), 22, wc, HORIZONTAL_ALIGNMENT_RIGHT, 122 * u)
	text(Vector2(size.x - 330 * u, 88 * u), str(e.points), 36, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 306 * u)
	var left := int(maxf(e.time_left, 0.0))
	text(Vector2(size.x - 330 * u, 118 * u), "%d:%02d" % [left / 60, left % 60], 24, RED if left < 60 else BONE, HORIZONTAL_ALIGNMENT_RIGHT, 306 * u)

## Does the wind carry you to an animal you have already seen?
func _smelled(e) -> bool:
	for a in e.animals:
		if a.spotted and e.alive(a):
			var to := Vector2(e.pos.x - a.pos.x, e.pos.z - a.pos.z)
			if to.length() < e.smell_of(a, Data.animal(a.id), to) * 1.15:
				return true
	return false

# ------------------------------------------------ walking

func _walk(e) -> void:
	var c := size * 0.5
	draw_circle(c, 2.6 * u, Color(BONE, 0.8))
	# prints underfoot
	var k: Dictionary = e.track_here()
	if not k.is_empty():
		var d := bearing_x(e, k.yaw - PI * 0.5)
		var at := Vector2(size.x * 0.5, size.y * 0.70)
		var dir := Vector2(sin(d), -cos(d) * 0.55).normalized()
		tri(at + dir * 26 * u, dir, 13 * u, GOLD)
		var fresh := tr("quite fresh") if k.age < 0.34 else (tr("an hour old") if k.age < 0.7 else tr("quite old"))
		mid(at.y + 34 * u, tr("%s tracks") % tr(Data.animal(k.id).name) + "  ·  " + fresh, 23, GOLD, size.x * 0.44)
	if e.helped > 0.0:
		_eagle(e)

func _eagle(e) -> void:
	var a: Dictionary = e.nearest_game()
	if a.is_empty():
		return
	var cam: Camera3D = game.world.cam
	var p: Vector3 = e.middle(a)
	var s := Vector2(cam.get_viewport().get_visible_rect().size)
	var at := cam.unproject_position(p) / s * size
	var d: float = Vector2(a.pos.x - e.pos.x, a.pos.z - e.pos.z).length()
	var behind := cam.is_position_behind(p)
	var room := Rect2(Vector2.ONE * 60 * u, size - Vector2.ONE * 120 * u)
	if behind or not room.has_point(at):
		var b := bearing_x(e, atan2(-(a.pos.x - e.pos.x), -(a.pos.z - e.pos.z)))
		at = Vector2(size.x * 0.5 + signf(b) * size.x * 0.36, size.y * 0.42)
		tri(at, Vector2(signf(b), 0), 18 * u, GOLD)
	else:
		var r := 13.0 * u
		draw_polyline(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0), at + Vector2(0, -r)]), GOLD, 3 * u)
	text(at + Vector2(-110 * u, 44 * u), "%s  %d m" % [tr(Data.animal(a.id).name), int(d)], 21, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 220 * u)

# ------------------------------------------------ the scope

func lens() -> float:
	return minf(size.y * 0.47, size.x * 0.40)

func _scope(e) -> void:
	var c := size * 0.5
	var r := lens()
	var ink := Color(0.02, 0.02, 0.02, 0.92)
	var fov: float = deg_to_rad(game.world.cam.fov)
	var px := size.y * 0.5 / tan(fov * 0.5)
	for s in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		draw_line(c + s * 9 * u, c + s * r * 0.5, ink, 1.6 * u)
		draw_line(c + s * r * 0.5, c + s * r * 0.985, ink, 6 * u)
	draw_circle(c, 2.0 * u, RED if e.bolt <= 0.0 else Color(0.4, 0.1, 0.1))
	# how far to hold over
	var last := 0.0
	for d in [100, 200, 300, 400]:
		var y: float = tan(e.hold_over(d)) * px
		if y < last + 15 * u or y > r * 0.8:
			continue
		last = y
		draw_line(c + Vector2(-9 * u, y), c + Vector2(9 * u, y), ink, 2 * u)
		text(c + Vector2(13 * u, y + 6 * u), str(d), 15, Color(BONE, 0.9))
	# breath: a ring that empties while you hold it
	var br := r + 16 * u
	draw_arc(c, br, PI * 0.80, PI * 1.20, 24, Color(1, 1, 1, 0.14), 6 * u)
	var full: float = PI * 0.40 * e.lungs
	draw_arc(c, br, PI * 1.20 - PI * 0.40, PI * 0.80 + full, 24, RED if e.gasp > 0.0 or e.lungs < 0.25 else (GREEN if e.holding else BLUE), 6 * u)
	# what the cross rests on
	var a = e.focus
	name_k = move_toward(name_k, 1.0 if a != null and a.spotted else 0.0, 0.12)
	if a == null:
		text(c + Vector2(-r * 0.6, -r * 0.62), "x%.1f" % e.zoom, 20, Color(BONE, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r * 1.2)
		return
	var dist := int(e.eye().distance_to(e.middle(a)))
	var y0 := c.y - r * 0.66
	var w := r * 1.3
	if not a.spotted:
		text(Vector2(c.x - w * 0.5, y0), "%d m" % dist, 24, BONE, HORIZONTAL_ALIGNMENT_CENTER, w)
		var k: float = clampf(a.seen / E.SPOT_T, 0.0, 1.0)
		draw_arc(c, 34 * u, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(GOLD, 0.8), 3 * u)
		return
	var d: Dictionary = Data.animal(a.id)
	if not Data.legal(a.id):
		text(Vector2(c.x - w * 0.5, y0), tr(d.name), 26, RED, HORIZONTAL_ALIGNMENT_CENTER, w)
		text(Vector2(c.x - w * 0.5, y0 + 28 * u), tr("PROTECTED: do not shoot"), 23, RED, HORIZONTAL_ALIGNMENT_CENTER, w)
		return
	text(Vector2(c.x - w * 0.5, y0), "%s  ·  %d m" % [tr(d.name), dist], 26, BONE, HORIZONTAL_ALIGNMENT_CENTER, w)
	var gap: int = int(d.size) - int(e.rifle.power)
	if gap >= 2:
		text(Vector2(c.x - w * 0.5, y0 + 28 * u), tr("This rifle is far too small"), 21, RED, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif gap == 1:
		text(Vector2(c.x - w * 0.5, y0 + 28 * u), tr("Small rifle: only the heart will do"), 21, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif gap <= -2:
		text(Vector2(c.x - w * 0.5, y0 + 28 * u), tr("Rifle too big: half the points"), 21, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif a.state == "alert":
		text(Vector2(c.x - w * 0.5, y0 + 28 * u), tr("It has noticed something"), 21, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)

# ------------------------------------------------ below

func _bottom(e) -> void:
	var c := Vector2(size.x * 0.5, size.y - 26 * u)
	# rounds in the rifle, rounds in the pocket
	var n: int = mini(e.mag, e.rounds)
	var x := c.x - (n * 12.0 - 4.0) * u * 0.5
	for i in n:
		var p := Vector2(x + i * 12 * u, c.y - 8 * u)
		draw_line(p + Vector2(0, 11 * u), p - Vector2(0, 5 * u), Color("d9a441"), 6 * u)
		draw_circle(p - Vector2(0, 5 * u), 3 * u, Color("b9683a"))
	text(Vector2(c.x + (n * 6.0 + 10.0) * u, c.y + 4 * u), "+%d" % maxi(0, e.rounds - n), 20, Color(BONE, 0.85))
	text(Vector2(c.x - 200 * u, c.y - 24 * u), tr(e.rifle.name), 21, Color(BONE, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 400 * u)
	# tags: how many you may still take
	var tx := c.x - (n * 6.0 + 26.0) * u
	for i in Data.TAGS:
		var p := Vector2(tx - i * 20 * u, c.y - 3 * u)
		var on: bool = i < e.tags
		draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -9) * u, p + Vector2(6, -9) * u, p + Vector2(6, 5) * u, p + Vector2(0, 11) * u, p + Vector2(-6, 5) * u]), GREEN if on else Color(1, 1, 1, 0.22))
	# crouching and the noise you make
	if not e.scoped:
		var ear := c + Vector2(0, -58 * u)
		for i in 3:
			if e.noise > [0.12, 0.5, 1.1][i]:
				for s in [-1.0, 1.0]:
					draw_arc(ear, (12 + i * 9) * u, -0.6 if s > 0 else PI - 0.6, 0.6 if s > 0 else PI + 0.6, 10, Color(RED if i == 2 else (GOLD if i == 1 else BONE), 0.85), 3 * u)
		if e.crouch:
			draw_arc(ear, 6 * u, PI, TAU, 10, GREEN, 4 * u)

func _words(e) -> void:
	if note_t > 0.0:
		mid(size.y * (0.86 if e.scoped else (0.30 if cards.is_empty() else 0.44)), note, 27, Color(note_col, minf(note_t * 2.0, 1.0)), size.x * (0.62 if e.scoped else 0.8))
	for k in cards:
		var a := minf(k.t, 1.0)
		var y := size.y * 0.24
		mid(y, k.head, 46, Color(k.col, a))
		for l in k.lines:
			y += 32 * u
			mid(y, l, 24, Color(BONE, a), size.x * 0.7)

# ------------------------------------------------ the film

const LABELS := ["brain", "spine", "kidneys", "lungs", "heart", "liver", "stomach", "guts"]

func _film() -> void:
	var s: Dictionary = game.film_now
	var ev: Dictionary = game.film_ev
	if s.is_empty() or ev.is_empty():
		return
	# two dark bars, like a cinema
	var bar := size.y * 0.085
	draw_rect(Rect2(0, 0, size.x, bar), Color.BLACK)
	draw_rect(Rect2(0, size.y - bar, size.x, bar), Color.BLACK)
	var card_: Dictionary = ev.card
	var d: Dictionary = Data.animal(card_.id)
	if s.part == "fly":
		mid(size.y - bar * 0.32, "%d m" % int(card_.d), 28, BONE)
		return
	var organ: String = card_.organ
	var o: Dictionary = Data.ORGANS[organ]
	var show: float = clampf((s.glass - 0.5) * 2.0, 0.0, 1.0)
	var hot := smoothstep(0.35, 0.6, float(s.k))
	labels(s.spots, organ if hot > 0.0 else "", show)
	if hot <= 0.0:
		return
	var good: bool = ev.kill and card_.legal
	var head := tr(o.name).to_upper()
	var col := Color(o.col) if good else (RED if not card_.legal else GOLD)
	if good:
		head += "  x%s" % str(snappedf(o.mult, 0.1)).trim_suffix(".0")
	text(Vector2(size.x * 0.04, bar + 66 * u), head, 58, Color(col, hot), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.6)
	var line := "%s  ·  %d m" % [tr(d.name), int(card_.d)]
	text(Vector2(size.x * 0.04, bar + 102 * u), line, 26, Color(BONE, hot), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.6)
	if card_.pts != 0:
		text(Vector2(size.x * 0.56, bar + 66 * u), "%+d" % card_.pts, 58, Color(GOLD if card_.pts > 0 else RED, hot), HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.40)
	var teach := tr(Data.ORGAN_FACTS[organ])
	if not card_.legal:
		teach = tr("A protected animal. The hunt is over.")
	elif card_.small:
		teach = tr("The rifle is too small for this animal: it got away.")
	mid(size.y - bar - 18 * u, teach, 27, Color(BONE, hot), size.x * 0.92)

## The organs' names round a see-through animal, each with a line to its place. spots: organ -> 0..1 of the picture.
func labels(spots: Dictionary, hit: String, a: float, room: Rect2 = Rect2()) -> void:
	if a <= 0.0 or spots.is_empty():
		return
	if room.size.x <= 0.0:
		room = Rect2(size.x * 0.05, size.y * 0.30, size.x * 0.90, size.y * 0.49)
	var up: Array = []
	var low: Array = []
	for k in LABELS:
		if spots.has(k):
			var at: Vector2 = spots[k] * size
			(up if k in ["brain", "spine", "kidneys", "lungs"] else low).append([k, at])
	for row in [up, low]:
		row.sort_custom(func(p, q): return p[1].x < q[1].x)
		var y := room.position.y if row == up else room.end.y
		var gap := 24 * u
		var xs: Array = []
		var ws: Array = []
		for l in row:
			var fs := int((30 if l[0] == hit else 22) * u)
			ws.append(f.get_string_size(tr(Data.ORGANS[l[0]].name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			xs.append(l[1].x)
		for pass_ in 24:                                  # push the names apart
			for i in range(1, row.size()):
				var need: float = (ws[i] + ws[i - 1]) * 0.5 + gap
				var miss: float = need - (xs[i] - xs[i - 1])
				if miss > 0.0:
					xs[i - 1] -= miss * 0.5
					xs[i] += miss * 0.5
			for i in row.size():
				xs[i] = clampf(xs[i], room.position.x + ws[i] * 0.5, room.end.x - ws[i] * 0.5)
		for i in row.size():
			var k: String = row[i][0]
			var on := k == hit
			var col := Color(Color(Data.ORGANS[k].col).lightened(0.25), a) if on or hit == "" else Color(BONE, a * 0.6)
			var end := Vector2(xs[i], y + (10 * u if row == up else -28 * u))
			draw_line(end, row[i][1], Color(col, a * (0.95 if on else 0.4)), (3.0 if on else 1.5) * u, true)
			draw_circle(row[i][1], (6 if on else 3) * u, col)
			text(Vector2(xs[i] - ws[i] * 0.5 - 20 * u, y), tr(Data.ORGANS[k].name), 30 if on else 22, col, HORIZONTAL_ALIGNMENT_CENTER, ws[i] + 40 * u)

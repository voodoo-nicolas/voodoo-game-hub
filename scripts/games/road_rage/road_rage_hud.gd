extends Control

## Road Rage: what one player sees over the race (moved out of road_rage_game.gd and redrawn 2026-12-26 after the
## owner's reference picture): slanted strips of dark glass in the upper corners (lap and clock, place and coins), a
## round map and a round rev counter with the speed in it, the item slot in the kart's colour, the start lights, and
## signs that float over the next checkpoint and the finish.

const Eng = preload("res://scripts/games/road_rage/road_rage_engine.gd")
const World = preload("res://scripts/games/road_rage/road_rage_world.gd")
const S = preload("res://scripts/games/road_rage/road_rage_style.gd")
const RED := S.RED
const GOLD := S.GOLD
const GO := S.GO
const FROM := PI * 0.75        # the rev counter's needle at 0 ...
const SWEEP := PI * 1.5        # ... and how far round it can go

var game
var player := 0
var msg := ""
var msg_col := Color.WHITE
var msg_t := 0.0
var flash := 0.0
var slot_pop := 0.0      # 1 the moment an item lands in the slot, runs down to 0
var slot_had := false
var split := ""          # "CHECKPOINT 1  +0.42"
var split_col := Color.WHITE
var split_t := 0.0
var _map_id := ""
var _map: PackedVector2Array
var _map_lo := Vector2.ZERO
var _map_span := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reset() -> void:
	msg = ""
	msg_t = 0.0
	flash = 0.0
	slot_pop = 0.0
	slot_had = false
	split_t = 0.0

func say(text: String, col: Color) -> void:
	msg = text
	msg_col = col
	msg_t = 1.6

func say_split(text: String, col: Color) -> void:
	split = text
	split_col = col
	split_t = 2.2

func _process(d: float) -> void:
	if visible:
		msg_t = maxf(0.0, msg_t - d)
		split_t = maxf(0.0, split_t - d)
		flash = maxf(0.0, flash - d * 2.0)
		slot_pop = maxf(0.0, slot_pop - d * 2.6)
		var e = game.engine
		if e != null and player < e.karts.size():
			var k = e.kart(player)
			var has: bool = k.item >= 0 and k.roul <= 0.0
			if has and not slot_had:
				slot_pop = 1.0
			slot_had = has
		queue_redraw()

func _text(at: Vector2, txt: String, fs: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	S.text(self, at, txt, fs, col, w, align)

func _slot(k, slot: Rect2, side: float, u: float) -> void:
	var held: bool = k.item >= 0 and k.roul <= 0.0
	var paint := Color("e23b2e")
	if game.world.looks.has(player):
		paint = game.world.looks[player].get("col", paint)
	if paint.get_luminance() < 0.12:
		paint = paint.lightened(0.18)   # the black paint still has to read as metal
	var sx := slot.position.x
	var sy := slot.position.y
	if held or slot_pop > 0.0:   # the glow round the frame: steady while held, strong at the pick-up
		var beat: float = 0.7 + 0.3 * sin(game.world.clock * 4.0) + slot_pop * 1.6
		for ring in 3:
			var g := (3.0 + ring * 4.5 + slot_pop * 6.0) * u
			var halo: PackedVector2Array = game._rr(sx - g, sy - g, side + g * 2.0, side + g * 2.0, side * 0.24 + g)
			halo.append(halo[0])
			draw_polyline(halo, Color(paint.lightened(0.45), minf(0.9, (0.34 - ring * 0.1) * beat)), 5.0 * u, true)
	draw_colored_polygon(game._rr(sx - 3.0 * u, sy - 3.0 * u, side + 6.0 * u, side + 8.0 * u, side * 0.25), Color(0.05, 0.04, 0.09))
	draw_colored_polygon(game._rr(sx, sy, side, side, side * 0.22), paint.darkened(0.42))            # the frame's lower lip
	draw_colored_polygon(game._rr(sx, sy, side, side * 0.93, side * 0.22), paint)                    # its face
	draw_colored_polygon(game._rr(sx + side * 0.06, sy + side * 0.035, side * 0.88, side * 0.2, side * 0.09), Color(paint.lightened(0.55), 0.85))   # light along the top
	draw_colored_polygon(game._rr(sx + side * 0.115, sy + side * 0.105, side * 0.77, side * 0.75, side * 0.15), paint.darkened(0.55))  # the bevel into the window
	draw_colored_polygon(game._rr(sx + side * 0.145, sy + side * 0.14, side * 0.71, side * 0.69, side * 0.12), Color(0.07, 0.06, 0.13, 0.94))
	draw_colored_polygon(game._rr(sx + side * 0.19, sy + side * 0.17, side * 0.62, side * 0.2, side * 0.09), Color(1, 1, 1, 0.07))
	for bolt in 4:   # a bolt in each corner
		var bp := Vector2(sx + side * (0.115 if bolt % 2 == 0 else 0.885), sy + side * (0.11 if bolt < 2 else 0.83))
		draw_rect(Rect2(bp - Vector2.ONE * side * 0.035, Vector2.ONE * side * 0.07), paint.darkened(0.6))
		draw_rect(Rect2(bp - Vector2.ONE * side * 0.035, Vector2.ONE * side * 0.04), paint.lightened(0.6))
	var inner := Rect2(sx + side * 0.17, sy + side * 0.16, side * 0.66, side * 0.66)
	if k.roul > 0.0:
		game.draw_item(self, int(k.roul * 14.0) % Eng.ITEM_NAMES.size(), inner)
	elif k.item >= 0:
		# it pops in (small, past its size, back), then breathes a little so it catches the eye
		var t := 1.0 - slot_pop
		var grow := (0.35 + 0.65 * minf(t * 2.5, 1.0)) + 0.3 * sin(t * PI) if slot_pop > 0.0 else 1.0 + 0.03 * sin(game.world.clock * 5.0)
		game.draw_item(self, k.item, inner.grow(inner.size.x * 0.5 * (grow - 1.0)))
		if slot_pop > 0.0:
			draw_colored_polygon(game._rr(sx + side * 0.145, sy + side * 0.14, side * 0.71, side * 0.69, side * 0.12), Color(1, 1, 1, slot_pop * slot_pop * 0.55))
		if k.item == Eng.TRIPLE and k.item_n < 3:
			_text(slot.position + Vector2(6, side - 8), "x%d" % k.item_n, int(24 * u), GOLD)
	else:
		var font := get_theme_default_font()
		var fs := int(side * 0.56)
		draw_string(font, Vector2(sx, sy + side * 0.5 + fs * 0.34), "?", HORIZONTAL_ALIGNMENT_CENTER, side, fs, Color(1, 1, 1, 0.2))

# ---------- the strips ----------

## A strip of glass flush with the left (or right) edge, with a bright end piece.
func _glass(y: float, w: float, h: float, right: bool, tone: Color) -> Rect2:
	var r := Rect2(size.x - w if right else 0.0, y, w, h)
	S.fill(self, S.strip(r, right, not right), Color(0.03, 0.05, 0.11, 0.78 if not right else 0.6), Color(0.03, 0.05, 0.11, 0.6 if not right else 0.78))
	var bar := Rect2(r.position.x, y, 5.0, h) if right else Rect2(r.end.x - 5.0, y, 5.0, h)
	S.fill(self, S.strip(bar), tone)
	return r

## A dial's round glass with a lit rim.
func _dial(c: Vector2, r: float, tone: Color) -> void:
	draw_circle(c, r + 4.0, Color(0.01, 0.02, 0.05, 0.55))
	draw_circle(c, r, Color(0.03, 0.06, 0.13, 0.82))
	draw_arc(c, r, 0.0, TAU, 48, Color(tone, 0.75), 2.5, true)

func _revs(c: Vector2, r: float, k, e, grid: bool, tone: Color) -> void:
	var hot: bool = k.cooked and (grid or k.stall_t > 0.0)
	_dial(c, r, RED if hot else tone)
	var y0 := FROM + SWEEP * Eng.REV_YELLOW
	var r0 := FROM + SWEEP * Eng.REV_RED
	var end := FROM + SWEEP
	var band := r * 0.13
	var rr := r - band * 0.9
	var glow := 0.65 + 0.35 * sin(game.world.clock * 9.0)
	var yellow: bool = k.rev >= Eng.REV_YELLOW and k.rev <= Eng.REV_RED
	if grid:
		draw_arc(c, rr, FROM, y0, 28, Color(1, 1, 1, 0.16), band, true)
	draw_arc(c, rr, y0, r0, 14, Color(GOLD, 1.0 if (grid and yellow) else (0.9 if grid else 0.55)), band * (1.5 if grid and yellow else 1.0), true)
	draw_arc(c, rr, r0, end, 10, Color(RED, glow if hot else 0.9), band, true)
	# ticks 0..8 (thousand a minute) with their numbers
	var ticks := PackedVector2Array()
	var f := S.font(self, false)
	var fs := int(maxf(9.0, r * 0.17))
	for i in 17:
		var a := FROM + SWEEP * i / 16.0
		var d := Vector2.from_angle(a)
		ticks.append(c + d * (r - band * 1.5))
		ticks.append(c + d * (r - band * (2.4 if i % 2 == 0 else 1.95)))
		if i % 2 == 0 and r > 44.0:
			var n := str(i / 2)
			var at := c + d * (r - band * 3.3) + Vector2(-fs * 0.3, fs * 0.36)
			draw_string(f, at, n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ff8a80") if i / 16.0 >= Eng.REV_RED else Color(1, 1, 1, 0.75))
	draw_multiline(ticks, Color(1, 1, 1, 0.8), 2.0)
	# the needle (it trembles at the limiter)
	var rev: float = k.rev + (0.012 * sin(game.world.clock * 90.0) if k.rev > 0.95 else 0.0)
	var na := Vector2.from_angle(FROM + SWEEP * clampf(rev, 0.0, 1.02))
	var ns := Vector2(-na.y, na.x)
	draw_colored_polygon(PackedVector2Array([c + na * (r - band * 1.1), c + na * r * 0.42 + ns * r * 0.055, c + na * r * 0.42 - ns * r * 0.055]), Color("ff4b3a") if not (grid and yellow) else GOLD)
	# in the middle: speed, or on the grid the revs
	if grid:
		S.text(self, c + Vector2(-r * 0.5, r * 0.14), "%.1f" % (rev * 8.0), int(r * 0.42), GOLD if yellow else (RED if k.rev > Eng.REV_RED or hot else Color.WHITE), r, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.text(self, c + Vector2(-r * 0.5, r * 0.66), "x1000", int(maxf(9.0, r * 0.16)), Color(1, 1, 1, 0.7), r, HORIZONTAL_ALIGNMENT_CENTER, 0)
	else:
		S.text(self, c + Vector2(-r * 0.5, r * 0.16), str(int(absf(k.f) * 6.0)), int(r * 0.5), Color.WHITE, r, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.text(self, c + Vector2(-r * 0.5, r * 0.4), "km/h", int(maxf(9.0, r * 0.18)), Color(1, 1, 1, 0.7), r, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.text(self, c + Vector2(-r * 0.5, r * 0.8), str(e.gear_of(k)) if k.f > -0.5 else "R", int(r * 0.34), tone, r, HORIZONTAL_ALIGNMENT_CENTER, 0)

# ---------- the map ----------

func _map_at(p: Vector2, c: Vector2, r: float) -> Vector2:
	return c + (p - _map_lo) / _map_span * r * 1.36

func _chart(c: Vector2, r: float, e, tone: Color) -> void:
	var tr_: Dictionary = e.track
	var id := str(tr_.id) + str(tr_.mirror)
	if _map_id != id:
		_map_id = id
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		_map = PackedVector2Array()
		for i in range(0, tr_.n, 3 if tr_.n < 900 else 8):
			var p := Vector2(tr_.pos[i].x, tr_.pos[i].z)
			lo = lo.min(p)
			hi = hi.max(p)
			_map.append(p)
		_map.append(_map[0])
		_map_lo = (lo + hi) / 2.0
		# (the farthest corner stays inside the round glass)
		_map_span = 1.0
		for p in _map:
			_map_span = maxf(_map_span, p.distance_to(_map_lo) * 1.68)
	_dial(c, r, tone)
	var u := r / 78.0
	var pts := PackedVector2Array()
	for p in _map:
		pts.append(_map_at(p, c, r))
	draw_polyline(pts, Color(0, 0, 0, 0.6), 8.0 * u, true)
	draw_polyline(pts, Color(0.92, 0.96, 1.0, 0.95), 4.0 * u, true)
	for ci in tr_.cuts.size():      # a shortcut shows once it has been found
		if game.prefs.found.has("%s:%d" % [tr_.id, ci]):
			var cut: Dictionary = tr_.cuts[ci]
			var way := PackedVector2Array()
			for i in range(0, cut.n, 4):
				way.append(_map_at(Vector2(cut.pos[i].x, cut.pos[i].z), c, r))
			draw_polyline(way, Color(0.4, 1.0, 0.55, 0.9), 2.5 * u)
	# checkpoints: a bar across the road; the finish: chequers
	var marks: Array = []
	if e.rule == "ko":
		for i in range(e.ko_next, e.karts.size() - 2):
			marks.append([posmod(int(e.ko_at(i)), int(tr_.n)), RED if i == e.ko_next else Color(RED, 0.45)])
	else:
		var k = e.kart(player)
		var per: int = tr_.checks.size() + 1
		for i in tr_.checks.size():
			marks.append([int(tr_.checks[i]), tone if k.check % per <= i else Color(tone, 0.4)])
	for m in marks:
		_bar(tr_, int(m[0]), c, r, u, m[1])
	_bar(tr_, 0, c, r, u * 1.25, Color.WHITE)
	var p0 := _map_at(Vector2(tr_.pos[0].x, tr_.pos[0].z), c, r)
	var side: Vector2 = tr_.right[0]
	for q in 3:
		draw_rect(Rect2(p0 + side * (q - 1) * 4.4 * u - Vector2.ONE * 1.3 * u, Vector2.ONE * 2.6 * u), Color("14121c"))
	for g in game.world.ghosts:
		if g.view.visible:
			draw_rect(Rect2(_map_at(g.k.pos, c, r) - Vector2(3.5, 3.5) * u, Vector2(7, 7) * u), game.world.GHOST_COLORS[g.kind])
	for o in e.karts:
		if o.out or o.id == player:
			continue
		draw_rect(Rect2(_map_at(o.pos, c, r) - Vector2(4, 4) * u, Vector2(8, 8) * u), Color(0.02, 0.03, 0.07))
		draw_rect(Rect2(_map_at(o.pos, c, r) - Vector2(3, 3) * u, Vector2(6, 6) * u), game.kart_color(o.id))
	var me = e.kart(player)          # you: an arrow the way you drive
	var mp := _map_at(me.pos, c, r)
	var d := Vector2.from_angle(me.a)
	var s := Vector2(-d.y, d.x)
	for z in [[1.45, Color(0.02, 0.03, 0.07)], [1.15, Color.WHITE], [0.8, game.kart_color(player)]]:
		var q: float = float(z[0]) * u
		draw_colored_polygon(PackedVector2Array([mp + d * 9.0 * q, mp - d * 6.0 * q + s * 6.5 * q, mp - d * 3.0 * q, mp - d * 6.0 * q - s * 6.5 * q]), z[1])

func _bar(tr_: Dictionary, i: int, c: Vector2, r: float, u: float, col: Color) -> void:
	var p := _map_at(Vector2(tr_.pos[i].x, tr_.pos[i].z), c, r)
	var s: Vector2 = tr_.right[i]
	draw_line(p - s * 7.5 * u, p + s * 7.5 * u, Color(0.02, 0.03, 0.07), 5.5 * u)
	draw_line(p - s * 6.5 * u, p + s * 6.5 * u, col, 3.2 * u)

# ---------- signs over the road ----------

## Where the road's sample i shows on this player's screen, and how far it is along the road; null when it is behind.
func _see(e, i: int, lift: float) -> Variant:
	if player >= game.world.cams.size() and game.mode == "versus":
		return null
	var cam: Camera3D = game.world.cams[player if game.mode == "versus" else 0].cam
	var p: Vector3 = e.track.pos[posmod(i, int(e.track.n))] + Vector3(0, lift, 0)
	if cam.is_position_behind(p):
		return null
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x <= 0.0:
		return null
	return cam.unproject_position(p) * size / vp

func _signs(k, e, u: float, tone: Color) -> void:
	if e.t < 0.5 or k.finished or k.out or k.br >= 0:
		return
	var n: int = e.track.n
	var goal: float
	var finish := false
	if e.rule == "ko":
		goal = e.ko_at(mini(e.ko_next, e.karts.size() - 2))
		finish = goal >= e.laps * n - 2
	else:
		goal = e._check_goal(k.check)
		finish = goal >= e.laps * n - 1
		if not finish and fmod(goal, float(n)) == 0.0:
			tone = Color.WHITE       # the line, with laps to go
	var far: float = (goal - k.prog - k.along) * float(e.track.step)
	if far < 26.0 or far > (330.0 if finish else 210.0):
		return
	var at = _see(e, int(goal), 9.5)
	if at == null or at.x < 30.0 or at.x > size.x - 30.0:
		return
	at.y = clampf(at.y, size.y * 0.2, size.y * 0.6)
	var a := clampf((far - 26.0) / 20.0, 0.0, 1.0) * clampf(((330.0 if finish else 210.0) - far) / 40.0, 0.0, 1.0)
	var s := (15.0 if finish else 10.0) * u
	if finish or tone == Color.WHITE:
		var bob: float = sin(game.world.clock * 3.0) * 2.0
		var o: Vector2 = at + Vector2(0, bob)
		draw_circle(o, s * 1.35, Color(0.02, 0.03, 0.07, 0.75 * a))
		draw_line(o + Vector2(-s * 0.62, -s * 0.8), o + Vector2(-s * 0.62, s * 0.85), Color(1, 1, 1, a), 2.0)
		S.chequers(self, Rect2(o + Vector2(-s * 0.6, -s * 0.8), Vector2(s * 1.3, s * 0.95)), 4, 3, Color(1, 1, 1, a), Color(0.08, 0.08, 0.12, a), 0.0)
	else:
		var col := RED if e.rule == "ko" else tone
		draw_colored_polygon(PackedVector2Array([at + Vector2(-s, -s * 0.9), at + Vector2(s, -s * 0.9), at + Vector2(0, s * 0.5)]), Color(col, a))
	S.text(self, at + Vector2(-60, s * 2.6), "%d m" % (int(far / 10.0) * 10), int(14 * u), Color(1, 1, 1, a), 120.0, HORIZONTAL_ALIGNMENT_CENTER, 4)

# ---------- the start ----------

func _lights(e, u: float) -> void:
	if e.t < -3.05 or e.t > 1.1:
		return
	var go: bool = e.t >= 0.0
	var a := 1.0 if e.t < 0.7 else clampf((1.1 - e.t) / 0.4, 0.0, 1.0)
	var r := 25.0 * u
	var w := r * 8.6
	var c := Vector2(size.x / 2.0, maxf(size.y * 0.2, 104.0 + r * 1.6))
	S.fill(self, S.strip(Rect2(c.x - w / 2.0 - 4.0, c.y - r * 1.55 - 4.0, w + 8.0, r * 3.1 + 8.0), true, true, 0.12), Color(0, 0, 0, 0.55 * a))
	S.fill(self, S.strip(Rect2(c.x - w / 2.0, c.y - r * 1.55, w, r * 3.1), true, true, 0.12), Color(0.1, 0.11, 0.15, 0.95 * a))
	for i in 3:
		var p := c + Vector2((i - 1) * r * 2.6, 0)
		var lit: bool = go or e.t >= -3.0 + i
		var col := (GO if go else Color("ff2a1f")) if lit else Color(0.2, 0.06, 0.07)
		if lit:
			for g in 3:
				draw_circle(p, r * (1.25 + g * 0.28), Color(col, (0.2 - g * 0.055) * a))
		draw_circle(p, r * 1.12, Color(0.02, 0.02, 0.04, a))
		draw_circle(p, r, Color(col, a))
		if lit:
			draw_circle(p - Vector2(r * 0.25, r * 0.3), r * 0.42, Color(1, 1, 1, 0.35 * a))

func _draw() -> void:
	var e = game.engine
	if e == null or player >= e.karts.size():
		return
	var k = e.kart(player)
	var s := size
	var u := clampf(minf(s.x / 900.0, s.y / 620.0), 0.6, 1.5)
	var tone: Color = S.accent(game.world._voodoo())
	var clock: float = game.world.clock
	var tx := u * (1.2 if s.y > s.x and game.mode != "versus" else 1.0)        # (the text size setting scales the whole screen)
	var top := 26.0 if game.mode != "versus" else 100.0      # (two players: under the pause bars)
	# speed lines while boosting
	if (k.boost_t > 0.0 or k.rage_t > 0.0) and k.fall_t <= 0.0:
		var lines := PackedVector2Array()
		var c := s / 2.0
		for i in 18:
			var a := TAU * i / 18.0 + sin(clock * 31.0 + i) * 0.2
			var dir := Vector2(cos(a), sin(a))
			lines.append(c + dir * s.length() * 0.38)
			lines.append(c + dir * s.length() * 0.62)
		var ebb := clampf(maxf(k.boost_t, k.rage_t) / 0.5, 0.0, 1.0)   # they thin out as the boost runs down
		draw_multiline(lines, Color(1, 1, 1, 0.35 * ebb) if k.rage_t <= 0.0 else Color(1, 0.3, 0.2, 0.5 * ebb), 3.0)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 0.8, flash * 0.6))
	_signs(k, e, u, tone)
	var rush: bool = e.rule == "coins"
	var small: bool = s.x < 620.0
	# ---- upper left: lap and clock
	var wide := minf(236.0 * tx, s.x * (0.5 if small else 0.32)) if not small else minf(196.0 * tx, s.x * 0.36)
	var h1 := 42.0 * tx
	var h2 := 29.0 * tx
	_glass(top, wide, h1, false, tone)
	var lap := clampi(e.lap_of(k) + 1, 1, e.laps)
	if rush:
		S.coin(self, Vector2(18.0 + 12.0 * tx, top + h1 / 2.0), 12.0 * tx)
		_text(Vector2(26.0 + 26.0 * tx, top + h1 * 0.76), str(e.coins_got), int(31 * tx), GOLD, HORIZONTAL_ALIGNMENT_LEFT, wide - 60.0 * tx)
	else:
		_text(Vector2(18, top + h1 * 0.76), tr("LAP %d/%d") % [lap, e.laps], int(30 * tx), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, wide - 26.0)
	var time: float = k.finish_time if k.finished else maxf(e.t, 0.0)
	if rush:
		time = e.time_left
	_glass(top + h1 + 5.0, wide * 0.82, h2, false, GOLD)
	_text(Vector2(18, top + h1 + 5.0 + h2 * 0.77), game.time_text(time), int(21 * tx), RED if rush and time < 10.0 and fmod(time, 1.0) > 0.5 else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, wide * 0.82 - 24.0)
	var y := top + h1 + h2 + 10.0 + 22.0 * tx
	if e.rule == "ko" and not k.out:
		# how many are still in, and a warning while you are the one who would go
		var left: int = e.ko_alive()
		_text(Vector2(18, y), tr("%d karts left") % left, int(19 * tx), GOLD, HORIZONTAL_ALIGNMENT_LEFT, wide)
		y += 26.0 * tx
		if k.place == left and left > 1 and e.t > 3.0:
			_text(Vector2(0, s.y * 0.24), tr("LAST: you are about to be out!"), int(26 * tx), Color(1.0, 0.35, 0.3, 0.65 + 0.35 * sin(clock * 9.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	var got: int = int(game.race_coins.hits) + int(game.race_coins.slip)
	if got > 0 and not rush:        # coins won on the road so far
		S.coin(self, Vector2(18.0 + 9.0 * tx, y - 7.0 * tx), 9.0 * tx)
		_text(Vector2(26.0 + 18.0 * tx, y), "+%d" % got, int(20 * tx), GOLD)
	# ---- upper right: the place (and who you are); in a time trial the time to beat and who else is out there
	if not e.time_trial and not k.out:
		var ww := minf(210.0 * tx, s.x * 0.36)
		var r := _glass(top, ww, h1 * 1.24, true, GOLD if k.place == 1 else tone)
		var place: String = game.ordinal(k.place)
		var pc: Color = [GOLD, Color("dfe6ee"), Color("ffa860"), Color.WHITE, Color.WHITE, Color.WHITE][clampi(k.place - 1, 0, 5)]
		var of := " / %d" % (e.ko_alive() if e.rule == "ko" else e.karts.size())
		var fs2 := int(20 * tx)
		var ow := S.wide(self, of, fs2)
		_text(Vector2(r.end.x - ow - 14.0, top + h1 * 0.92), of, fs2, Color(1, 1, 1, 0.8))
		_text(Vector2(r.position.x + 12.0, top + h1 * 0.96), place, int(44 * tx), pc, HORIZONTAL_ALIGNMENT_RIGHT, ww - ow - 28.0)
		if mode_name() != "":
			_glass(top + h1 * 1.24 + 5.0, ww * 0.82, h2 * 0.92, true, Color(1, 1, 1, 0.6))
			_text(Vector2(s.x - ww * 0.82 + 12.0, top + h1 * 1.24 + 5.0 + h2 * 0.7), mode_name(), int(17 * tx), Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_RIGHT, ww * 0.82 - 26.0)
	if game.mode == "trial":
		var best: float = game.best_time(game.track_i)
		if best > 0.0:
			var bw := minf(236.0 * tx, s.x * 0.36)
			_glass(top, bw, h1, true, GOLD)
			_text(Vector2(s.x - bw + 12.0, top + h1 * 0.72), tr("Best %s") % game.time_text(best), int(24 * tx), GOLD, HORIZONTAL_ALIGNMENT_RIGHT, bw - 26.0)
		var gy := top + h1 + 24.0 * tx
		for g in game.ghosts.of_cached(str(e.track.id)) if bool(game.prefs.ghosts) else []:
			var who_: String = tr("Your ghost") if g.kind == "mine" else ((tr("World") if g.kind == "world" else tr("Dev team")) + " · " + str(g.name))
			_text(Vector2(s.x * 0.5, gy), who_ + "  " + game.time_text(int(g.ms) / 1000.0), int(17 * tx), game.world.GHOST_COLORS[g.kind], HORIZONTAL_ALIGNMENT_RIGHT, s.x * 0.5 - 18.0)
			gy += 22 * tx
	# ---- the item slot (beside the pause bars: left of centre); empty hands on the grid need none
	var side := 86.0 * u
	var slot := Rect2(s.x / 2.0 - side - (56.0 if game.mode != "versus" else 0.0), top - 4.0, side, side)
	if small:
		slot.position = Vector2(s.x / 2.0 - side / 2.0, top + 66.0)
	if game.mode == "versus":
		slot.position = Vector2(s.x / 2.0 - side / 2.0, top + 40.0 * u)
	# draw_rect(slot, Color(0.05, 0.04, 0.1, 0.55))
	# draw_rect(slot, Color.WHITE if k.item >= 0 else Color(1, 1, 1, 0.45), false, 4.0)
	# a rounded slot: dark glass, a gold rim once it holds something (it was a square with a white line)
	# 2026-12-25 (owner): a chunky metal frame in the kart's colour, a faint "?" while empty,
	# the item pops in and the frame glows. The slot before that (dark glass, thin rim):
	# var frame: PackedVector2Array = game._rr(slot.position.x, slot.position.y, side, side, side * 0.22)
	# draw_colored_polygon(frame, Color(0.05, 0.04, 0.1, 0.6))
	# draw_colored_polygon(game._rr(slot.position.x + side * 0.08, slot.position.y + side * 0.06, side * 0.84, side * 0.3, side * 0.14), Color(1, 1, 1, 0.07))
	# frame.append(frame[0])
	# var held: bool = k.item >= 0 and k.roul <= 0.0
	# draw_polyline(frame, GOLD if held else Color(1, 1, 1, 0.5), (5.0 if held else 3.5) * u, true)
	# if k.roul > 0.0:
	# game.draw_item(self, int(k.roul * 14.0) % Eng.ITEM_NAMES.size(), slot.grow(-13.0 * u))
	# elif k.item >= 0:
	# # the picture breathes a little, so a held item catches the eye
	# game.draw_item(self, k.item, slot.grow((-13.0 + 2.0 * sin(game.world.clock * 5.0)) * u))
	# if k.item == Eng.TRIPLE and k.item_n < 3:
	# _text(slot.position + Vector2(6, side - 8), "x%d" % k.item_n, int(24 * u), GOLD)
	if (not e.boxes.is_empty() or k.item >= 0) and e.t > 1.1:      # Coin Rush and Time Trial have no items: no slot
		_slot(k, slot, side, u)
	# ---- the two dials. With buttons on the glass they sit higher, out of the thumbs' way
	var thumbs: bool = game.thumbs()
	var mr := 78.0 * u
	var rr := 86.0 * u
	var map_c := Vector2(22.0 + mr, s.y - 22.0 - mr)
	var rev_c := Vector2(s.x - 22.0 - rr, s.y - 22.0 - rr)
	if thumbs:
		mr = 62.0 * u
		rr = 64.0 * u
		var up: bool = s.y > s.x
		map_c = Vector2(mr + 18.0, maxf(s.y * (0.25 if up else 0.36), y + 14.0 + mr))
		rev_c = Vector2(s.x - rr - 18.0, maxf(s.y * (0.25 if up else 0.36), top + h1 * 1.24 + h2 + 24.0 + rr))
	_chart(map_c, mr, e, tone)
	# on the grid the rev counter is the thing to watch: it is larger until GO, on the right where it stays
	# (it waited in the middle until 2026-12-26; owner: it covers the car)
	var fly := smoothstep(0.5, 1.15, e.t)
	var grid_r := 98.0 * u
	var grid_c := Vector2(s.x - grid_r - 18.0, s.y - 22.0 - grid_r if not thumbs else rev_c.y - rr + grid_r)      # grows out of its corner
	_revs(grid_c.lerp(rev_c, fly), lerpf(grid_r, rr, fly), k, e, e.t < 0.0, tone)
	if e.t < 0.0 and e.t > -3.4 and int(game.prefs.get("starts", 0)) < 4 and not k.cooked:      # the first few races say what to do with it
		if thumbs and s.x > s.y:      # a phone held sideways: between the stick and the buttons
			_text(Vector2(s.x * 0.28, s.y * 0.85), tr("Keep the needle in the yellow"), int(22 * tx), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x * 0.44)
		else:
			_text(Vector2(s.x * 0.4, grid_c.y - grid_r - 14.0 if not thumbs else grid_c.y + grid_r + 30.0 * tx), tr("Keep the needle in the yellow"), int(22 * tx), GOLD, HORIZONTAL_ALIGNMENT_RIGHT, s.x * 0.6 - 18.0)
	# drift charge
	if k.drift != 0:
		var bw := 200.0 * u
		var lv: int = k.turbo_level()
		var lo: float = 0.0 if lv == 0 else Eng.DRIFT_LEVELS[lv - 1]
		var hi: float = Eng.DRIFT_LEVELS[mini(lv, 2)]
		var part := 1.0 if lv >= 3 else clampf((k.charge - lo) / (hi - lo), 0.0, 1.0)
		var bar := Rect2(s.x / 2.0 - bw / 2.0, s.y * 0.82, bw, 13.0 * u)
		S.fill(self, S.strip(bar.grow(4.0), true, true, 0.6), Color(0.02, 0.03, 0.07, 0.7))
		if lv > 0:
			S.fill(self, S.strip(bar, true, true, 0.6), World.TURBO_COLORS[lv - 1].darkened(0.35))
		if part > 0.02:
			S.fill(self, S.strip(Rect2(bar.position, Vector2(bw * part, bar.size.y)), true, true, 0.6), World.TURBO_COLORS[mini(lv, 2)])
	if k.drafting:
		_text(Vector2(0, s.y * 0.78), tr("Slipstream").to_upper(), int(20 * tx), Color(0.6, 0.9, 1.0, 0.6 + 0.4 * sin(clock * 12.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if split_t > 0.0 and e.t > 0.0:
		var a := clampf(split_t * 2.0, 0.0, 1.0)
		var fs := int(24 * tx)
		var sw := minf(S.wide(self, split, fs) + 44.0, s.x * 0.9)
		var sy := maxf(s.y * 0.215, slot.end.y + 12.0)
		S.fill(self, S.strip(Rect2(s.x / 2.0 - sw / 2.0, sy, sw, fs * 1.6)), Color(0.03, 0.05, 0.11, 0.78 * a))
		S.fill(self, S.strip(Rect2(s.x / 2.0 - sw / 2.0, sy, 6.0, fs * 1.6)), Color(split_col, a))
		_text(Vector2(s.x / 2.0 - sw / 2.0 + 12.0, sy + fs * 1.16), split, fs, Color(split_col, a), HORIZONTAL_ALIGNMENT_CENTER, sw - 18.0)
	_lights(e, u)
	if e.t < 0.0 and game._hold <= 0.0:      # what kind of race this is
		var kind := {"ko": tr("KNOCKOUT: the last one at each red gate is out"), "coins": tr("COIN RUSH: one lap, grab all you can")}.get(e.rule, "") as String
		var ly := maxf(s.y * 0.2, 104.0 + 25.0 * u * 1.6) + 25.0 * u * 1.55 + 34.0 * tx
		_text(Vector2(0, ly), tr(str(e.track.name)), int(30 * tx), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		if kind != "":
			_text(Vector2(0, ly + 28.0 * tx), kind, int(20 * tx), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if game._hold > 0.0:
		_text(Vector2(0, s.y * 0.46), str(int(ceil(game._hold))), int(130 * u), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		return
	# messages (the countdown's figures went on 2026-12-26: the lights count)
	if k.wrong_t > 1.0 and int(clock * 4.0) % 2 == 0:
		_text(Vector2(0, s.y * 0.46), tr("WRONG WAY"), int(60 * u), RED, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	elif msg_t > 0.0:
		_text(Vector2(0, s.y * (0.38 if e.t > 1.2 else 0.46)), msg, int(50 * u), Color(msg_col, clampf(msg_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	elif e.t >= 0.0 and e.t < 0.9:
		_text(Vector2(0, s.y * 0.46), tr("GO!"), int(120 * u), GO, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if k.finished and not game.result.visible and not e.time_trial:
		_text(Vector2(0, s.y * 0.62), game.ordinal(k.place), int(110 * u), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)

## Under the place: which race of the cup this is, or your name.
func mode_name() -> String:
	if game.mode == "gp" and not game.gp.is_empty():
		return tr("Race %d/%d") % [int(game.gp.race) + 1, game.Tracks.CUPS[int(game.gp.cup)].tracks.size()]
	return game.kart_name(player)

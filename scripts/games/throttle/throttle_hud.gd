extends Control

## Throttle: what one rider sees over the race. Upper left the place (or the lap time in practice) and the lap; upper
## right the map; at the bottom the rev counter with the speed in it and the nitro tank beside it. In the air a small
## level shows how the bike lies against the ground it is falling to; tricks and landings pop up over the bike.

const Eng = preload("res://scripts/games/throttle/throttle_engine.gd")
const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const S = preload("res://scripts/games/throttle/throttle_style.gd")
const RED := S.RED
const GOLD := S.GOLD
const GO := S.GO
const FROM := PI * 0.75        # the rev counter's needle at 0 ...
const SWEEP := PI * 1.5        # ... and how far round it can go
const DARK := Color(0.09, 0.055, 0.035, 0.8)

var game
var player := 0
var msg := ""
var msg_col := Color.WHITE
var msg_t := 0.0
var split := ""          # "CHECKPOINT 1  +0.42"
var split_col := Color.WHITE
var split_t := 0.0
var trick := ""          # the tricks of the last jump, and what they gave
var trick_pts := 0
var trick_t := 0.0
var tank_pop := 0.0
var fall_t := 9.0        # seconds to the ground (asked for a few times a second)
var _ask := 0.0
var level := 0.0         # the slope waiting below
var _map_id := ""
var _map: PackedVector2Array
var _map_lo := Vector2.ZERO
var _map_span := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reset() -> void:
	msg = ""
	msg_t = 0.0
	split_t = 0.0
	trick_t = 0.0
	tank_pop = 0.0

func say(text: String, col: Color) -> void:
	msg = text
	msg_col = col
	msg_t = 1.6

func say_split(text: String, col: Color) -> void:
	split = text
	split_col = col
	split_t = 2.2

func say_trick(names: Array, pts: int) -> void:
	trick = "  +  ".join(PackedStringArray(names))
	trick_pts = pts
	trick_t = 2.4

func _process(d: float) -> void:
	if not visible:
		return
	msg_t = maxf(0.0, msg_t - d)
	split_t = maxf(0.0, split_t - d)
	trick_t = maxf(0.0, trick_t - d)
	tank_pop = maxf(0.0, tank_pop - d * 1.6)
	var e = game.engine
	if e != null and player < e.bikes.size():
		var b = e.bike(player)
		_ask -= d
		if b.air and _ask <= 0.0:
			_ask = 0.1
			fall_t = e.time_to_ground(b)
			var ds: float = (e.track.dir[b.idx] as Vector2).dot(b.vel) / float(e.track.step)
			var at: float = b.s + ds * fall_t
			var sp := maxf(b.vel.length(), 4.0)
			level = atan2(Tracks.ground(e.track, at + ds / sp, b.d) - Tracks.ground(e.track, at - ds / sp, b.d), 2.0)
	queue_redraw()

func _text(at: Vector2, txt: String, fs: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	S.text(self, at, txt, fs, col, w, align)

func _dial(c: Vector2, r: float, tone: Color) -> void:
	draw_circle(c, r + 4.0, Color(0.03, 0.02, 0.01, 0.55))
	draw_circle(c, r, Color(0.09, 0.06, 0.04, 0.84))
	draw_arc(c, r, 0.0, TAU, 48, Color(tone, 0.8), 3.0, true)

func _revs(c: Vector2, r: float, b, e, grid: bool, tone: Color) -> void:
	var hot: bool = b.cooked and (grid or b.stall_t > 0.0)
	_dial(c, r, RED if hot else tone)
	var y0 := FROM + SWEEP * Eng.REV_YELLOW
	var r0 := FROM + SWEEP * Eng.REV_RED
	var end := FROM + SWEEP
	var band := r * 0.13
	var rr := r - band * 0.9
	var clock: float = game.world.clock
	var rev: float = e.revs_of(b)
	var yellow: bool = rev >= Eng.REV_YELLOW and rev <= Eng.REV_RED
	draw_arc(c, rr, y0, r0, 14, Color(GOLD, 1.0 if (grid and yellow) else (0.9 if grid else 0.5)), band * (1.5 if grid and yellow else 1.0), true)
	draw_arc(c, rr, r0, end, 10, Color(RED, 0.65 + 0.35 * sin(clock * 9.0) if hot else 0.9), band, true)
	var ticks := PackedVector2Array()
	for i in 21:
		var d := Vector2.from_angle(FROM + SWEEP * i / 20.0)
		ticks.append(c + d * (r - band * 1.5))
		ticks.append(c + d * (r - band * (2.5 if i % 2 == 0 else 1.95)))
	draw_multiline(ticks, Color(1, 0.95, 0.88, 0.8), 2.0)
	rev += 0.012 * sin(clock * 90.0) if rev > 0.93 else 0.0
	var na := Vector2.from_angle(FROM + SWEEP * clampf(rev, 0.0, 1.02))
	var ns := Vector2(-na.y, na.x)
	draw_colored_polygon(PackedVector2Array([c + na * (r - band * 1.1), c + na * r * 0.42 + ns * r * 0.06, c + na * r * 0.42 - ns * r * 0.06]), Color("ff4b3a") if not (grid and yellow) else GOLD)
	if grid:
		S.text(self, c + Vector2(-r * 0.5, r * 0.14), "%.1f" % (rev * 12.0), int(r * 0.42), GOLD if yellow else (RED if rev > Eng.REV_RED or hot else Color.WHITE), r, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.text(self, c + Vector2(-r * 0.5, r * 0.66), "x1000", int(maxf(9.0, r * 0.16)), Color(1, 1, 1, 0.7), r, HORIZONTAL_ALIGNMENT_CENTER, 0)
	else:
		S.text(self, c + Vector2(-r * 0.5, r * 0.16), str(int(absf(b.f) * 3.6)), int(r * 0.5), Color.WHITE, r, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.text(self, c + Vector2(-r * 0.5, r * 0.4), "km/h", int(maxf(9.0, r * 0.18)), Color(1, 1, 1, 0.7), r, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.text(self, c + Vector2(-r * 0.5, r * 0.8), str(e.gear_of(b)) if b.f > -0.5 else "R", int(r * 0.34), tone, r, HORIZONTAL_ALIGNMENT_CENTER, 0)

## The nitro: a tank that fills from the bottom.
func _tank(r: Rect2, b, clock: float) -> void:
	var full: bool = b.boost >= 1.0
	var glow := tank_pop + (0.35 + 0.35 * sin(clock * 7.0) if full else 0.0) + (0.6 if b.boosting else 0.0)
	var col := S.SKY if not b.boosting else Color.WHITE
	if glow > 0.05:
		draw_rect(r.grow(7.0), Color(S.SKY, minf(0.45, glow * 0.4)))
	draw_rect(r.grow(4.0), Color(0.03, 0.02, 0.01, 0.75))
	draw_rect(Rect2(r.position.x + r.size.x * 0.3, r.position.y - 11.0, r.size.x * 0.4, 8.0), Color("d8dde4"))
	draw_rect(r, Color(0.1, 0.16, 0.22, 0.9))
	var h: float = r.size.y * clampf(b.boost, 0.0, 1.0)
	if h > 1.0:
		draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x, h), col.darkened(0.12))
		draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x * 0.34, h), col.lightened(0.35))
		draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x, 3.0), Color.WHITE)
	for i in [1, 2, 3]:
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y * i / 4.0, r.size.x * 0.4, 2.0), Color(0, 0, 0, 0.55))
	S.text(self, Vector2(r.position.x - 20.0, r.end.y + r.size.x * 0.75), "N", int(r.size.x * 0.75), col, r.size.x + 40.0, HORIZONTAL_ALIGNMENT_CENTER, 3)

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
		for k in range(0, tr_.n, 5):
			var i := posmod(int(tr_.end) + k, int(tr_.n)) if tr_.way else k      # one way: from its beginning to its end
			var p := Vector2(tr_.pos[i].x, tr_.pos[i].z)
			lo = lo.min(p)
			hi = hi.max(p)
			_map.append(p)
		if not tr_.way:
			_map.append(_map[0])
		_map_lo = (lo + hi) / 2.0
		_map_span = 1.0
		for p in _map:
			_map_span = maxf(_map_span, p.distance_to(_map_lo) * 1.68)
	_dial(c, r, tone)
	var u := r / 78.0
	var pts := PackedVector2Array()
	for p in _map:
		pts.append(_map_at(p, c, r))
	draw_polyline(pts, Color(0, 0, 0, 0.6), 8.0 * u, true)
	draw_polyline(pts, Color("e0a468"), 4.0 * u, true)
	for f in tr_.feats:      # water and lava on the way
		if f.kind in ["stream", "lava", "river", "gorge"]:
			_bar(tr_, posmod(int(f.i) + int(f.n) / 2, int(tr_.n)), c, r, u * 0.8, Color("4aa8ff") if f.kind in ["stream", "river"] else Color("ff5a1a"))
	var b = e.bike(player)
	var per: int = tr_.checks.size() + 1
	for i in tr_.checks.size():
		_bar(tr_, int(tr_.checks[i]), c, r, u, Color.WHITE if b.check % per <= i else Color(1, 1, 1, 0.35))
	_bar(tr_, 0, c, r, u * 1.25, Color.WHITE)
	var at_end: int = posmod(int(tr_.fin), int(tr_.n))
	if at_end != 0:
		_bar(tr_, at_end, c, r, u * 1.25, Color.WHITE)
	var p0 := _map_at(Vector2(tr_.pos[at_end].x, tr_.pos[at_end].z), c, r)
	var side: Vector2 = tr_.right[at_end]
	for q in 3:
		draw_rect(Rect2(p0 + side * (q - 1) * 4.4 * u - Vector2.ONE * 1.3 * u, Vector2.ONE * 2.6 * u), Color("14121c"))
	for g in game.world.ghosts:
		if g.view.visible:
			draw_rect(Rect2(_map_at(g.b.pos, c, r) - Vector2(3.5, 3.5) * u, Vector2(7, 7) * u), game.world.GHOST_COLORS[g.kind])
	for o in e.bikes:
		if o.out or o.gone or o.id == player:
			continue
		draw_rect(Rect2(_map_at(o.pos, c, r) - Vector2(4, 4) * u, Vector2(8, 8) * u), Color(0.05, 0.03, 0.02))
		draw_rect(Rect2(_map_at(o.pos, c, r) - Vector2(3, 3) * u, Vector2(6, 6) * u), game.bike_color(o.id))
	var mp := _map_at(b.pos, c, r)
	var d := Vector2.from_angle(b.a)
	var s := Vector2(-d.y, d.x)
	for z in [[1.45, Color(0.05, 0.03, 0.02)], [1.15, Color.WHITE], [0.8, game.bike_color(player)]]:
		var q: float = float(z[0]) * u
		draw_colored_polygon(PackedVector2Array([mp + d * 9.0 * q, mp - d * 6.0 * q + s * 6.5 * q, mp - d * 3.0 * q, mp - d * 6.0 * q - s * 6.5 * q]), z[1])

func _bar(tr_: Dictionary, i: int, c: Vector2, r: float, u: float, col: Color) -> void:
	var p := _map_at(Vector2(tr_.pos[i].x, tr_.pos[i].z), c, r)
	var s: Vector2 = tr_.right[i]
	draw_line(p - s * 7.5 * u, p + s * 7.5 * u, Color(0.05, 0.03, 0.02), 5.5 * u)
	draw_line(p - s * 6.5 * u, p + s * 6.5 * u, col, 3.2 * u)

# ---------- in the air ----------

## The bike against the ground it is falling to: green when the wheels will meet it flat.
func _level(c: Vector2, r: float, b) -> void:
	var a := 0.35 + 0.65 * clampf((1.2 - fall_t) / 0.6, 0.0, 1.0)
	var off := absf(wrapf(b.pitch - level, -PI, PI))
	var col := GO if off < 0.34 else (GOLD if off < 0.7 else RED)
	var g := Vector2(cos(level), -sin(level))
	var gn := Vector2(-g.y, g.x)
	var foot := c + gn * r * 0.42
	draw_line(foot - g * r, foot + g * r, Color(0.05, 0.03, 0.02, 0.8 * a), 9.0)
	draw_line(foot - g * r, foot + g * r, Color("e0a468", a), 5.0)
	var p := Vector2(cos(b.pitch), -sin(b.pitch))
	var up := Vector2(p.y, -p.x)
	draw_line(c - p * r * 0.6, c + p * r * 0.6, Color(0.05, 0.03, 0.02, 0.8 * a), 11.0)
	draw_line(c - p * r * 0.6, c + p * r * 0.6, Color(col, a), 6.0)
	for sx in [-0.55, 0.55]:
		draw_circle(c + p * r * sx, r * 0.2, Color(0.05, 0.03, 0.02, a))
		draw_circle(c + p * r * sx, r * 0.14, Color(col, a))
	draw_circle(c + up * r * 0.36 - p * r * 0.08, r * 0.14, Color(col, a))      # the rider's head says which way is up

# ---------- the start ----------

func _lights(e, u: float) -> void:
	if e.t < -3.05 or e.t > 1.1:
		return
	var go: bool = e.t >= 0.0
	var a := 1.0 if e.t < 0.7 else clampf((1.1 - e.t) / 0.4, 0.0, 1.0)
	var r := 25.0 * u
	var w := r * 8.6
	var c := Vector2(size.x / 2.0, maxf(size.y * 0.2, 104.0 + r * 1.6))
	draw_rect(Rect2(c.x - w / 2.0 - 5.0, c.y - r * 1.55 - 5.0, w + 10.0, r * 3.1 + 10.0), Color(0, 0, 0, 0.55 * a))
	draw_rect(Rect2(c.x - w / 2.0, c.y - r * 1.55, w, r * 3.1), Color(0.14, 0.1, 0.08, 0.95 * a))
	for i in 3:
		var p := c + Vector2((i - 1) * r * 2.6, 0)
		var lit: bool = go or e.t >= -3.0 + i
		var col := (GO if go else Color("ff2a1f")) if lit else Color(0.2, 0.06, 0.05)
		if lit:
			draw_circle(p, r * 1.5, Color(col, 0.22 * a))
		draw_circle(p, r * 1.12, Color(0.03, 0.02, 0.01, a))
		draw_circle(p, r, Color(col, a))
		if lit:
			draw_circle(p - Vector2(r * 0.25, r * 0.3), r * 0.42, Color(1, 1, 1, 0.35 * a))

func _draw() -> void:
	var e = game.engine
	if e == null or player >= e.bikes.size():
		return
	var b = e.bike(player)
	var s := size
	var u := clampf(minf(s.x / 900.0, s.y / 620.0), 0.6, 1.5)
	var tone: Color = S.accent(game.world._voodoo())
	var clock: float = game.world.clock
	var top := 26.0 if game.mode != "versus" else 100.0      # (two players: under the pause bars)
	var practice: bool = e.rule == "free"
	var small: bool = s.x < 620.0
	# speed lines while the nitro burns
	if b.boosting or b.kick_t > 0.45:
		var rays := PackedVector2Array()
		var c := s / 2.0
		for i in 18:
			var dir := Vector2.from_angle(TAU * i / 18.0 + sin(clock * 31.0 + i) * 0.2)
			rays.append(c + dir * s.length() * 0.38)
			rays.append(c + dir * s.length() * 0.62)
		draw_multiline(rays, Color(1, 1, 1, 0.32), 3.0)
	# ---- upper left
	var wide := minf(270.0 * u, s.x * (0.42 if small else 0.32))
	var h1 := 62.0 * u
	var h2 := 32.0 * u
	var x := 20.0
	S.fill(self, S.torn(Rect2(0, top, wide, h1), h1 * 0.4), DARK)
	draw_rect(Rect2(0, top, 6.0, h1), tone)
	var now: float = b.finish_time if b.finished else maxf(e.t, 0.0)
	if practice:
		now = maxf(e.t - b.lap_t0, 0.0) if b.again_t <= 0.0 else float(b.laps_done[-1])
		_text(Vector2(x, top + h1 * 0.72), game.time_text(now), int(44 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, wide - 40.0 * u)
	elif not b.out:
		var place: String = game.ordinal(b.place)
		var pc: Color = S.MEDALS[b.place - 1] if b.place <= 3 else Color.WHITE
		var fs1 := int(52 * u)
		_text(Vector2(x, top + h1 * 0.78), place, fs1, pc)
		_text(Vector2(x + S.wide(self, place, fs1) + 10.0, top + h1 * 0.78), "/ %d" % (e.bikes.size() - e.out_count), int(24 * u), Color(1, 1, 1, 0.8))
	else:
		_text(Vector2(x, top + h1 * 0.72), tr("OUT"), int(44 * u), RED)
	var y := top + h1 + 6.0
	S.fill(self, S.torn(Rect2(0, y, wide * 0.88, h2), h2 * 0.5), DARK)
	var row := ""
	if practice:
		row = (tr("RUN %d") if e.track.way else tr("LAP %d")) % maxi(b.laps_done.size() + (1 if b.again_t <= 0.0 else 0), 1)
	elif e.track.way:
		row = (tr("%d m to go") % (int(e.to_go(b) / 10.0) * 10)) + "   " + game.time_text(now)
	else:
		row = (tr("LAP %d/%d") % [mini(e.lap_of(b) + 1, e.laps), e.laps]) + "   " + game.time_text(now)
	_text(Vector2(x, y + h2 * 0.75), row, int(21 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, wide * 0.88 - 34.0 * u)
	y += h2 + 26.0 * u
	if practice:
		var best: float = game.best_time(game.track_i)
		if best > 0.0:
			_text(Vector2(x, y), tr("Best %s") % game.time_text(best), int(21 * u), Color("4fe0ff"), HORIZONTAL_ALIGNMENT_LEFT, wide)
			y += 27.0 * u
		var aim: Array = game.next_medal(game.track_i)      # the lap that is worth the next medal
		if not aim.is_empty():
			draw_circle(Vector2(x + 9.0 * u, y - 7.0 * u), 9.0 * u, S.MEDALS[int(aim[0]) - 1])
			_text(Vector2(x + 26.0 * u, y), game.time_text(float(aim[1])), int(21 * u), S.MEDALS[int(aim[0]) - 1], HORIZONTAL_ALIGNMENT_LEFT, wide)
			y += 27.0 * u
	elif e.rule == "ko" and not b.out:
		var left: int = e.bikes.size() - e.out_count
		if b.place == left and left > 1 and e.t > 3.0 and not b.finished:
			_text(Vector2(0, s.y * 0.27), tr("LAST: you are about to be out!"), int(26 * u), Color(1.0, 0.35, 0.3, 0.65 + 0.35 * sin(clock * 9.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if b.trick_pts > 0:
		_text(Vector2(x, y), tr("Tricks %d") % b.trick_pts, int(20 * u), GOLD, HORIZONTAL_ALIGNMENT_LEFT, wide)
		y += 26.0 * u
	# ---- the dials. With buttons on the glass they sit higher, out of the thumbs' way
	var thumbs: bool = game.thumbs()
	var mr := 74.0 * u
	var rr := 82.0 * u
	var map_c := Vector2(s.x - 20.0 - mr, top + mr)
	var rev_c := Vector2(s.x - 22.0 - rr, s.y - 22.0 - rr)
	var tank := Rect2(rev_c.x - rr - 52.0 * u, s.y - 48.0 * u - 112.0 * u, 26.0 * u, 112.0 * u)
	if thumbs:
		mr = 60.0 * u
		rr = 58.0 * u
		map_c = Vector2(mr + 18.0, minf(y + 4.0 + mr, s.y * 0.5))
		rev_c = Vector2(s.x - rr - 18.0, top + rr)
		tank = Rect2(rev_c.x - rr - 38.0 * u, rev_c.y - 38.0 * u, 20.0 * u, 76.0 * u)
	_chart(map_c, mr, e, tone)
	if game.mode == "cup" and not game.cup.is_empty() and not thumbs:
		_text(Vector2(map_c.x - mr - 60.0, map_c.y + mr + 24.0 * u), tr("Race %d/%d") % [int(game.cup.race) + 1, game.Tracks.CUPS[int(game.cup.cup)].tracks.size()], int(18 * u), Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, mr * 2.0 + 74.0)
	elif game.mode in ["versus", "online"] and not thumbs:
		_text(Vector2(map_c.x - mr - 60.0, map_c.y + mr + 24.0 * u), game.bike_name(player), int(18 * u), Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, mr * 2.0 + 74.0)
	# on the grid the rev counter is the thing to watch: it is larger until GO, on the right where it stays (never in
	# the middle: it would cover the bike; owner, Road Rage 2026-12-26)
	var fly := smoothstep(0.5, 1.15, e.t)
	var grid_r := 98.0 * u
	var grid_c := Vector2(s.x - grid_r - 18.0, s.y - 22.0 - grid_r if not thumbs else rev_c.y - rr + grid_r)
	_revs(grid_c.lerp(rev_c, fly), lerpf(grid_r, rr, fly), b, e, e.t < 0.0, tone)
	if fly > 0.95:
		_tank(tank, b, clock)
	if e.t < 0.0 and e.t > -3.4 and int(game.prefs.get("starts", 0)) < 4 and not b.cooked:
		_text(Vector2(s.x * 0.4, grid_c.y - grid_r - 14.0 if not thumbs else grid_c.y + grid_r + 30.0 * u), tr("Keep the needle in the yellow"), int(22 * u), GOLD, HORIZONTAL_ALIGNMENT_RIGHT, s.x * 0.6 - 18.0)
	# ---- over the bike
	if b.air and b.air_t > 0.3 and b.crash_t <= 0.0:
		_level(Vector2(s.x / 2.0, s.y * 0.3), 40.0 * u, b)
	if b.trick >= 0:
		_text(Vector2(0, s.y * 0.4), tr(str(Eng.TRICKS[b.trick][0])).to_upper(), int(32 * u), Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	elif trick_t > 0.0:
		var a := clampf(trick_t * 2.0, 0.0, 1.0)
		var grow := 1.0 + 0.5 * maxf(0.0, trick_t - 2.2) * 5.0
		_text(Vector2(0, s.y * 0.38), trick.to_upper(), int(34 * u), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		_text(Vector2(0, s.y * 0.38 + 44.0 * u), "+%d" % trick_pts, int(40 * u * grow), Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if split_t > 0.0 and e.t > 0.0:
		var a := clampf(split_t * 2.0, 0.0, 1.0)
		var fs := int(24 * u)
		var sw := minf(S.wide(self, split, fs) + 56.0, s.x * 0.9)
		var sy := maxf(s.y * 0.16, top + 74.0)
		S.fill(self, S.torn(Rect2(s.x / 2.0 - sw / 2.0, sy, sw, fs * 1.6), 14.0), Color(0.09, 0.055, 0.035, 0.82 * a))
		draw_rect(Rect2(s.x / 2.0 - sw / 2.0, sy, 6.0, fs * 1.6), Color(split_col, a))
		_text(Vector2(s.x / 2.0 - sw / 2.0 + 10.0, sy + fs * 1.16), split, fs, Color(split_col, a), HORIZONTAL_ALIGNMENT_CENTER, sw - 24.0)
	_lights(e, u)
	if e.t < 0.0 and game._hold <= 0.0:      # where, and what kind of race this is
		var kind := (tr("KNOCKOUT: the last one at each checkpoint is out") if e.track.way else tr("KNOCKOUT: the last one over the line each lap is out")) if e.rule == "ko" else (tr("One way, from A to B") if e.track.way else "")
		var ly := maxf(s.y * 0.2, 104.0 + 25.0 * u * 1.6) + 25.0 * u * 1.55 + 36.0 * u
		_text(Vector2(0, ly), tr(str(e.track.name)).to_upper(), int(32 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		if kind != "":
			_text(Vector2(0, ly + 28.0 * u), kind, int(20 * u), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if game._hold > 0.0:
		_text(Vector2(0, s.y * 0.46), str(int(ceil(game._hold))), int(130 * u), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		return
	# ---- the training ground talks to you
	var hint: String = ""
	if e.t > 0.6:
		hint = game.lesson(b) if e.track.school else (game.warn(b) if game.mode != "versus" else "")
	if hint != "":
		var fs := int(26 * u)
		var hw := minf(S.wide(self, hint, fs) + 70.0, s.x * 0.92)
		if not thumbs and hw > s.x * 0.54:                 # clear of the nitro tube on the right
			fs = int(fs * s.x * 0.54 / hw)
			hw = s.x * 0.54
		var hy := s.y * (0.6 if thumbs else 0.74)
		S.fill(self, S.torn(Rect2(s.x / 2.0 - hw / 2.0, hy, hw, fs * 1.9), 16.0), Color(0.09, 0.055, 0.035, 0.85))
		draw_rect(Rect2(s.x / 2.0 - hw / 2.0, hy, 6.0, fs * 1.9), tone)
		_text(Vector2(s.x / 2.0 - hw / 2.0 + 14.0, hy + fs * 1.3), hint, fs, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, hw - 34.0)
	if b.wobble > 0.14 and b.crash_t <= 0.0 and e.track.run[b.idx] > 0.0:      # it is running away with you
		var a := clampf((float(b.wobble) - 0.14) * 4.0, 0.0, 1.0)
		var jig := Vector2(sin(clock * 41.0), cos(clock * 37.0)) * 5.0 * float(b.wobble)
		var bw := 230.0 * u
		var by := s.y * 0.4
		_text(Vector2(0, by) + jig, tr("BRAKE!"), int(50 * u), Color(RED, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		draw_rect(Rect2(s.x / 2.0 - bw / 2.0, by + 12.0 * u, bw, 9.0 * u), Color(0, 0, 0, 0.5 * a))
		draw_rect(Rect2(s.x / 2.0 - bw / 2.0, by + 12.0 * u, bw * b.wobble, 9.0 * u), Color(GOLD.lerp(RED, b.wobble), a))
	elif b.wrong_t > 1.0 and int(clock * 4.0) % 2 == 0:
		_text(Vector2(0, s.y * 0.5), tr("WRONG WAY"), int(60 * u), RED, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	elif msg_t > 0.0:
		_text(Vector2(0, s.y * 0.52), msg, int(46 * u), Color(msg_col, clampf(msg_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	elif e.t >= 0.0 and e.t < 0.9:
		_text(Vector2(0, s.y * 0.52), tr("GO!"), int(120 * u), GO, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if b.finished and not game.result.visible and not practice:
		_text(Vector2(0, s.y * 0.66), game.ordinal(b.place), int(110 * u), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)

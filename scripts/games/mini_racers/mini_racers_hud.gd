extends Control

## Mini Racers: what one player sees over the race: lap and clock on masking tape, the place as a big sticker word, a map
## on a paper coaster, a kitchen dial for speed (revs on the grid), the item in its paper bag, start lights, signs over
## the next flag, and the spider's legs round the edge of the screen when it jumps out.

const Eng = preload("res://scripts/games/mini_racers/mini_racers_engine.gd")
const World = preload("res://scripts/games/mini_racers/mini_racers_world.gd")
const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
const T = preload("res://scripts/games/mini_racers/mini_racers_tiles.gd")
const TURBO := [Color("5ab8ff"), Color("ff9a2e"), Color("c06bff")]
const FROM := PI * 0.75        # the dial's needle at 0 ...
const SWEEP := PI * 1.5        # ... and how far round it can go

var game
var player := 0
var msg := ""
var msg_col := Color.WHITE
var msg_t := 0.0
var flash := 0.0
var scare := 0.0         # 1 when the spider jumps out, runs down to 0
var slot_pop := 0.0      # 1 the moment an item lands in the slot
var slot_had := false
var split := ""          # "FLAG 1  +0.42"
var split_col := Color.WHITE
var split_t := 0.0
var _map_id := ""
var _map: PackedVector2Array
var _map_mid := Vector2.ZERO
var _map_span := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func reset() -> void:
	msg = ""
	msg_t = 0.0
	flash = 0.0
	scare = 0.0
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
		scare = maxf(0.0, scare - d * 0.75)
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

func _skull() -> bool:
	return game.world.skull()

# ---------- the item ----------

func _slot(k, slot: Rect2, u: float) -> void:
	var held: bool = k.item >= 0 and k.roul <= 0.0
	var paint: Color = game.kart_color(player)
	if held or slot_pop > 0.0:
		var beat: float = 0.7 + 0.3 * sin(game.world.clock * 4.0) + slot_pop * 1.4
		S.plain(self, slot.grow((7.0 + slot_pop * 9.0) * u), Color(S.GOLD, minf(0.75, 0.4 * beat)), slot.size.x * 0.34)
	S.sticker(self, slot, S.paper(_skull()) if held or k.roul > 0.0 else Color(S.paper(_skull()), 0.55), slot.size.x * 0.28, 5.0 * u, paint if held else Color.WHITE)
	var inner := slot.grow(-slot.size.x * 0.15)
	if k.roul > 0.0:
		T.draw_item(self, int(k.roul * 14.0) % Eng.ITEM_NAMES.size(), inner)
	elif k.item >= 0:
		var t := 1.0 - slot_pop
		var grow := (0.35 + 0.65 * minf(t * 2.5, 1.0)) + 0.3 * sin(t * PI) if slot_pop > 0.0 else 1.0 + 0.04 * sin(game.world.clock * 5.0)
		T.draw_item(self, k.item, inner.grow(inner.size.x * 0.5 * (grow - 1.0)))
		if k.item == Eng.TRIPLE and k.item_n < 3:
			_text(slot.position + Vector2(slot.size.x * 0.62, slot.size.y * 0.98), "x%d" % k.item_n, int(26 * u), S.GOLD)
	else:
		S.text(self, slot.position + Vector2(0, slot.size.y * 0.7), "?", int(slot.size.y * 0.56), Color(S.ink(_skull()), 0.35), slot.size.x, HORIZONTAL_ALIGNMENT_CENTER, 0)

# ---------- the dial ----------

func _disc(c: Vector2, r: float, rim: Color) -> void:
	draw_circle(c + Vector2(0, r * 0.05), r * 1.09, Color(0.05, 0.02, 0.1, 0.3))
	draw_circle(c, r * 1.05, Color.WHITE)
	draw_circle(c, r * 0.99, rim)
	draw_circle(c, r * 0.9, S.paper(_skull()))

func _dial(c: Vector2, r: float, k, e, grid: bool) -> void:
	var hot: bool = k.cooked and (grid or k.stall_t > 0.0)
	var ink: Color = S.ink(_skull())
	_disc(c, r, S.RED if hot else S.accent(_skull()))
	var y0 := FROM + SWEEP * Eng.REV_YELLOW
	var r0 := FROM + SWEEP * Eng.REV_RED
	var yellow: bool = k.rev >= Eng.REV_YELLOW and k.rev <= Eng.REV_RED
	var band := r * 0.12
	var rr := r * 0.8
	if grid:
		draw_arc(c, rr, y0, r0, 14, S.GOLD if not yellow else Color("ffae00"), band * (1.6 if yellow else 1.1), true)
		draw_arc(c, rr, r0, FROM + SWEEP, 10, S.RED, band * 1.1, true)
	var ticks := PackedVector2Array()
	for i in 13:
		var d := Vector2.from_angle(FROM + SWEEP * i / 12.0)
		ticks.append(c + d * r * 0.86)
		ticks.append(c + d * r * (0.7 if i % 3 == 0 else 0.77))
	draw_multiline(ticks, Color(ink, 0.8), maxf(2.0, r * 0.03))
	var u: float = k.rev + (0.012 * sin(game.world.clock * 90.0) if k.rev > 0.95 else 0.0)
	if not grid:
		u = clampf(absf(k.f) / 46.0, 0.0, 1.02)
	var na := Vector2.from_angle(FROM + SWEEP * clampf(u, 0.0, 1.02))
	var ns := Vector2(-na.y, na.x)
	draw_colored_polygon(PackedVector2Array([c + na * r * 0.8, c - na * r * 0.16 + ns * r * 0.07, c - na * r * 0.16 - ns * r * 0.07]), S.RED if not (grid and yellow) else S.GO)
	draw_circle(c, r * 0.1, ink)
	if grid:
		S.text(self, c + Vector2(-r * 0.6, r * 0.62), "%.1f" % (u * 8.0), int(r * 0.36), S.RED if k.rev > Eng.REV_RED or hot else ink, r * 1.2, HORIZONTAL_ALIGNMENT_CENTER, 0)
	else:      # a car of six centimetres at this pace: the speed it feels like
		S.text(self, c + Vector2(-r * 0.6, r * 0.56), str(int(absf(k.f) * 6.0)), int(r * 0.42), ink, r * 1.2, HORIZONTAL_ALIGNMENT_CENTER, 0)
		S.text(self, c + Vector2(-r * 0.5, r * 0.76), "km/h", int(maxf(9.0, r * 0.17)), Color(ink, 0.7), r, HORIZONTAL_ALIGNMENT_CENTER, 0)

# ---------- the map ----------

func _map_at(p: Vector2, c: Vector2, r: float) -> Vector2:
	return c + (p - _map_mid) / _map_span * r * 1.42

func _chart(c: Vector2, r: float, e) -> void:
	var tr_: Dictionary = e.track
	var id := str(tr_.id) + str(tr_.mirror)
	if _map_id != id:
		_map_id = id
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		_map = PackedVector2Array()
		for i in range(0, tr_.n, 3):
			var p := Vector2(tr_.pos[i].x, tr_.pos[i].z)
			lo = lo.min(p)
			hi = hi.max(p)
			_map.append(p)
		_map.append(_map[0])
		_map_mid = (lo + hi) / 2.0
		_map_span = 1.0
		for p in _map:
			_map_span = maxf(_map_span, p.distance_to(_map_mid) * 1.9)
	var ink: Color = S.ink(_skull())
	_disc(c, r, S.SKY if not _skull() else S.LIME)
	var u := r / 78.0
	var pts := PackedVector2Array()
	for p in _map:
		pts.append(_map_at(p, c, r))
	draw_polyline(pts, ink, 7.0 * u, true)
	draw_polyline(pts, Color.WHITE if not _skull() else Color("6a4aa0"), 3.6 * u, true)
	# where the animals are: a paw print's worth of warning
	for b in e.beasts:
		if str(b.kind) in ["cat", "dog", "spider"]:
			var bp := _map_at(b.pos, c, r)
			draw_circle(bp, 5.4 * u, S.RED)
			S.text(self, bp + Vector2(-6.0 * u, 4.0 * u), "!", int(maxf(9.0, 11.0 * u)), Color.WHITE, 12.0 * u, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var marks: Array = []
	if e.rule == "ko":
		for i in range(e.ko_next, e.karts.size() - 2):
			marks.append([posmod(int(e.ko_at(i)), int(tr_.n)), S.RED if i == e.ko_next else Color(S.RED, 0.45)])
	else:
		var k = e.kart(player)
		var per: int = tr_.checks.size() + 1
		for i in tr_.checks.size():
			marks.append([int(tr_.checks[i]), S.TANG if k.check % per <= i else Color(S.TANG, 0.4)])
	for m in marks:
		_bar(tr_, int(m[0]), c, r, u, m[1])
	var p0 := _map_at(Vector2(tr_.pos[0].x, tr_.pos[0].z), c, r)
	S.chequers(self, Rect2(p0 - Vector2(6, 6) * u, Vector2(12, 12) * u), 3, 3, Color.WHITE, S.INK)
	for g in game.world.ghosts:
		if g.view.visible:
			draw_circle(_map_at(g.k.pos, c, r), 4.0 * u, game.world.GHOST_COLORS[g.kind])
	for o in e.karts:
		if o.out or o.id == player:
			continue
		var op := _map_at(o.pos, c, r)
		draw_circle(op, 5.0 * u, S.INK)
		draw_circle(op, 3.8 * u, game.kart_color(o.id))
	var me = e.kart(player)          # you: an arrow the way you drive
	var mp := _map_at(me.pos, c, r)
	var d := Vector2.from_angle(me.a)
	var s := Vector2(-d.y, d.x)
	for z in [[1.45, S.INK], [1.15, Color.WHITE], [0.8, game.kart_color(player)]]:
		var q: float = float(z[0]) * u
		draw_colored_polygon(PackedVector2Array([mp + d * 9.0 * q, mp - d * 6.0 * q + s * 6.5 * q, mp - d * 3.0 * q, mp - d * 6.0 * q - s * 6.5 * q]), z[1])

func _bar(tr_: Dictionary, i: int, c: Vector2, r: float, u: float, col: Color) -> void:
	var p := _map_at(Vector2(tr_.pos[i].x, tr_.pos[i].z), c, r)
	var s: Vector2 = tr_.right[i]
	draw_line(p - s * 7.5 * u, p + s * 7.5 * u, S.INK, 5.5 * u)
	draw_line(p - s * 6.5 * u, p + s * 6.5 * u, col, 3.2 * u)

# ---------- signs over the road ----------

func _see(e, i: int, lift: float) -> Variant:
	var ci := player if game.mode == "versus" else 0
	if ci >= game.world.cams.size():
		return null
	var cam: Camera3D = game.world.cams[ci].cam
	var p: Vector3 = e.track.pos[posmod(i, int(e.track.n))] + Vector3(0, lift, 0)
	if cam.is_position_behind(p):
		return null
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x <= 0.0:
		return null
	return cam.unproject_position(p) * size / vp

func _signs(k, e, u: float) -> void:
	if e.t < 0.5 or k.finished or k.out:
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
	var far: float = (goal - k.prog - k.along) * float(Eng.Tracks.STEP)
	var most := 300.0 if finish else 190.0
	if far < 26.0 or far > most:
		return
	var at = _see(e, int(goal), 9.5)
	if at == null or at.x < 30.0 or at.x > size.x - 30.0:
		return
	at.y = clampf(at.y, size.y * 0.2, size.y * 0.6)
	var a := clampf((far - 26.0) / 20.0, 0.0, 1.0) * clampf((most - far) / 40.0, 0.0, 1.0)
	var s := (17.0 if finish else 12.0) * u
	draw_circle(at, s * 1.45, Color(1, 1, 1, 0.95 * a))
	if finish or fmod(goal, float(n)) == 0.0:
		S.chequers(self, Rect2(at - Vector2(s, s * 0.8), Vector2(s * 2.0, s * 1.6)), 4, 3, Color(1, 1, 1, a), Color(S.INK, a))
	else:
		var col: Color = S.RED if e.rule == "ko" else S.TANG
		draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.5, -s), at + Vector2(s * 0.8, -s * 0.45), at + Vector2(-s * 0.5, s * 0.1)]), Color(col, a))
		draw_line(at + Vector2(-s * 0.55, -s), at + Vector2(-s * 0.55, s), Color(S.INK, a), s * 0.2)
	S.text(self, at + Vector2(-60, s * 2.6), "%d m" % (int(far / 10.0) * 10), int(16 * u), Color(1, 1, 1, a), 120.0, HORIZONTAL_ALIGNMENT_CENTER)

# ---------- the start ----------

func _lights(e, u: float) -> void:
	if e.t < -3.05 or e.t > 1.1:
		return
	var go: bool = e.t >= 0.0
	var a := 1.0 if e.t < 0.7 else clampf((1.1 - e.t) / 0.4, 0.0, 1.0)
	var r := 25.0 * u
	var c := Vector2(size.x / 2.0, maxf(size.y * 0.2, 104.0 + r * 1.6))
	S.plain(self, Rect2(c - Vector2(r * 4.4, r * 1.6), Vector2(r * 8.8, r * 3.2)), Color(1, 1, 1, a), r * 1.5)
	S.plain(self, Rect2(c - Vector2(r * 4.2, r * 1.4), Vector2(r * 8.4, r * 2.8)), Color(S.INK, a), r * 1.35)
	for i in 3:
		var p := c + Vector2((i - 1) * r * 2.6, 0)
		var lit: bool = go or e.t >= -3.0 + i
		var col: Color = (S.GO if go else Color("ff3a30")) if lit else Color("4a3a56")
		if lit:
			draw_circle(p, r * 1.22, Color(col, 0.35 * a))
		draw_circle(p, r, Color(col, a))
		if lit:
			draw_circle(p - Vector2(r * 0.3, r * 0.34), r * 0.3, Color(1, 1, 1, 0.6 * a))

# ---------- eek ----------

## Hairy legs reach in from the corners and curl back.
func _spider_legs() -> void:
	var s := size
	var reach := smoothstep(0.0, 0.25, 1.0 - scare) * smoothstep(0.0, 0.5, scare)
	var dark := Color(0.06, 0.03, 0.08, 0.95)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.12, 0.0, 0.06, 0.34 * reach))
	for i in 8:
		var left := i < 4
		var root := Vector2(-20.0 if left else s.x + 20.0, s.y * (0.05 + 0.28 * (i % 4)))
		var into := 1.0 if left else -1.0
		var wob := sin(scare * 26.0 + i * 1.7) * 14.0
		var knee := root + Vector2(into * s.x * 0.15 * reach, -s.y * 0.12 + wob)
		var tip := root + Vector2(into * s.x * (0.27 + 0.03 * (i % 2)) * reach, s.y * 0.11 - wob)
		var fat := s.y * 0.034
		draw_line(root, knee, dark, fat, true)
		draw_line(knee, tip, dark, fat * 0.66, true)
		draw_circle(knee, fat * 0.62, dark)
		var hairs := PackedVector2Array()
		for q in 14:
			var u := q / 13.0
			var p := root.lerp(knee, u * 2.0) if u < 0.5 else knee.lerp(tip, u * 2.0 - 1.0)
			var h := fat * (1.0 if q % 2 == 0 else -1.0)
			hairs.append(p)
			hairs.append(p + Vector2(into * h * 0.5, h * 0.95))
		draw_multiline(hairs, dark, 3.0)

func _draw() -> void:
	var e = game.engine
	if e == null or player >= e.karts.size():
		return
	var k = e.kart(player)
	var s := size
	var u := clampf(minf(s.x / 900.0, s.y / 620.0), 0.6, 1.5)
	var clock: float = game.world.clock
	var duo: bool = game.mode == "versus"
	var tx := u * (1.2 if s.y > s.x and not duo else 1.0)
	var top := 22.0 if not duo else 96.0      # (two players: under the pause bars)
	if k.boost_t > 0.0 and k.fall_t <= 0.0:      # the air rushes by
		var lines := PackedVector2Array()
		var c := s / 2.0
		for i in 18:
			var dir := Vector2.from_angle(TAU * i / 18.0 + sin(clock * 31.0 + i) * 0.2)
			lines.append(c + dir * s.length() * 0.38)
			lines.append(c + dir * s.length() * 0.62)
		draw_multiline(lines, Color(1, 1, 1, 0.35 * clampf(k.boost_t / 0.5, 0.0, 1.0)), 3.0)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 0.8, flash * 0.6))
	if scare > 0.0:
		_spider_legs()
	_signs(k, e, u)
	var rush: bool = e.rule == "coins"
	var small: bool = s.x < 620.0
	# ---- upper left: lap on tape, the clock under it
	var h1 := 40.0 * tx
	var w1 := 176.0 * tx
	var y := top
	S.tape(self, Rect2(-8.0, y, w1 + 8.0, h1), S.TAPE, -0.012)
	if rush:
		S.coin(self, Vector2(16.0 + 13.0 * tx, y + h1 / 2.0), 13.0 * tx)
		S.text(self, Vector2(24.0 + 28.0 * tx, y + h1 * 0.76), str(e.coins_got), int(31 * tx), S.INK, w1 - 60.0 * tx, HORIZONTAL_ALIGNMENT_LEFT, 0)
	else:
		S.text(self, Vector2(16, y + h1 * 0.75), tr("LAP %d/%d") % [clampi(e.lap_of(k) + 1, 1, e.laps), e.laps], int(30 * tx), S.INK, w1 - 28.0, HORIZONTAL_ALIGNMENT_LEFT, 0)
	var time: float = k.finish_time if k.finished else maxf(e.t, 0.0)
	if rush:
		time = e.time_left
	y += h1 + 30.0 * tx
	_text(Vector2(16, y), game.time_text(time), int(28 * tx), S.RED if rush and time < 10.0 and fmod(time, 1.0) > 0.5 else Color.WHITE)
	y += 28.0 * tx
	if e.rule == "ko" and not k.out:
		var left: int = e.ko_alive()
		_text(Vector2(16, y), tr("%d cars left") % left, int(21 * tx), S.GOLD)
		y += 28.0 * tx
		if k.place == left and left > 1 and e.t > 3.0:
			_text(Vector2(0, s.y * 0.24), tr("LAST: you are about to be out!"), int(28 * tx), Color(1.0, 0.4, 0.35, 0.65 + 0.35 * sin(clock * 9.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	var got: int = int(game.race_coins.hits) + int(game.race_coins.slip)
	if got > 0 and not rush:
		S.coin(self, Vector2(16.0 + 10.0 * tx, y - 7.0 * tx), 10.0 * tx)
		_text(Vector2(24.0 + 20.0 * tx, y), "+%d" % got, int(22 * tx), S.GOLD)
		y += 26.0 * tx
	# ---- upper right: the place, big; in a time trial what there is to beat
	var ry := top + 62.0 * tx
	if not e.time_trial and not k.out:
		var pc: Color = [S.GOLD, Color("e8eef6"), Color("ffb070"), Color.WHITE, Color.WHITE, Color.WHITE][clampi(k.place - 1, 0, 5)]
		var of := "/%d" % (e.ko_alive() if e.rule == "ko" else e.karts.size())
		var ow := S.wide(self, of, int(26 * tx))
		_text(Vector2(s.x - ow - 18.0, ry - 4.0), of, int(26 * tx), Color.WHITE)
		S.text(self, Vector2(s.x * 0.5, ry), game.ordinal(k.place), int(66 * tx), pc, s.x * 0.5 - ow - 26.0, HORIZONTAL_ALIGNMENT_RIGHT, 14.0 * tx, true)
		if mode_name() != "":
			_text(Vector2(s.x * 0.6, ry + 30.0 * tx), mode_name(), int(20 * tx), Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, s.x * 0.4 - 18.0)
	if game.mode == "trial":
		var best: float = game.best_time(game.track_i)
		var gy := top + 30.0 * tx
		if best > 0.0:
			_text(Vector2(s.x * 0.5, gy), tr("Best %s") % game.time_text(best), int(28 * tx), S.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, s.x * 0.5 - 18.0)
			gy += 30.0 * tx
		for g in game.ghosts.of_cached(str(e.track.id)) if bool(game.prefs.ghosts) else []:
			var who_: String = tr("Your ghost") if g.kind == "mine" else ((tr("World") if g.kind == "world" else tr("Dev team")) + " · " + str(g.name))
			_text(Vector2(s.x * 0.5, gy), who_ + "  " + game.time_text(int(g.ms) / 1000.0), int(19 * tx), game.world.GHOST_COLORS[g.kind], HORIZONTAL_ALIGNMENT_RIGHT, s.x * 0.5 - 18.0)
			gy += 24 * tx
	# ---- the item (beside the pause bars)
	var side := 84.0 * u
	var slot := Rect2(s.x / 2.0 - side - (58.0 if not duo else 0.0), top, side, side)
	if small:
		slot.position = Vector2(s.x / 2.0 - side / 2.0, top + 72.0)
	if duo:
		slot.position = Vector2(s.x / 2.0 - side / 2.0, top + 40.0 * u)
	if (not e.boxes.is_empty() or k.item >= 0) and e.t > 1.1:
		_slot(k, slot, u)
	# ---- the map and the dial. With buttons on the glass they sit higher, out of the thumbs' way
	var thumbs: bool = game.thumbs()
	var mr := 80.0 * u
	var rr := 80.0 * u
	var map_c := Vector2(20.0 + mr, s.y - 20.0 - mr)
	var dial_c := Vector2(s.x - 20.0 - rr, s.y - 20.0 - rr)
	if thumbs:
		mr = 62.0 * u
		rr = 60.0 * u
		var up: bool = s.y > s.x
		map_c = Vector2(mr + 18.0, maxf(s.y * (0.25 if up else 0.36), y + 10.0 + mr))
		dial_c = Vector2(s.x - rr - 18.0, maxf(s.y * (0.25 if up else 0.36), ry + 44.0 * tx + rr))
	_chart(map_c, mr, e)
	# on the grid the needle is the thing to watch: the dial is larger until GO
	var fly := smoothstep(0.5, 1.15, e.t)
	var grid_r := 98.0 * u
	var grid_c := Vector2(s.x - grid_r - 20.0, s.y - 22.0 - grid_r if not thumbs else dial_c.y - rr + grid_r)
	_dial(grid_c.lerp(dial_c, fly), lerpf(grid_r, rr, fly), k, e, e.t < 0.0)
	if e.t < 0.0 and e.t > -3.4 and int(game.prefs.get("starts", 0)) < 4 and not k.cooked:      # the first few races say what to do with it
		var hint := tr("Keep the needle in the yellow")
		if thumbs and s.x > s.y:
			_text(Vector2(s.x * 0.28, s.y * 0.95), hint, int(25 * tx), S.GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x * 0.44)
		else:
			_text(Vector2(s.x * 0.4, grid_c.y - grid_r - 18.0 if not thumbs else grid_c.y + grid_r + 32.0 * tx), hint, int(25 * tx), S.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, s.x * 0.6 - 18.0)
	if k.drift != 0:      # how much the drift has saved up
		var bw := 200.0 * u
		var lv: int = k.turbo_level()
		var lo: float = 0.0 if lv == 0 else Eng.DRIFT_LEVELS[lv - 1]
		var hi: float = Eng.DRIFT_LEVELS[mini(lv, 2)]
		var part := 1.0 if lv >= 3 else clampf((k.charge - lo) / (hi - lo), 0.0, 1.0)
		var bar := Rect2(s.x / 2.0 - bw / 2.0, s.y * 0.82, bw, 16.0 * u)
		S.plain(self, bar.grow(5.0), Color.WHITE, bar.size.y)
		S.plain(self, bar.grow(1.0), S.INK if lv == 0 else (TURBO[lv - 1] as Color).darkened(0.35), bar.size.y * 0.5)
		if part > 0.08:
			S.plain(self, Rect2(bar.position, Vector2(bw * part, bar.size.y)), TURBO[mini(lv, 2)], bar.size.y * 0.5)
	if k.drafting:
		_text(Vector2(0, s.y * 0.78), tr("Slipstream").to_upper(), int(23 * tx), Color(0.7, 0.93, 1.0, 0.6 + 0.4 * sin(clock * 12.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if split_t > 0.0 and e.t > 0.0:
		var a := clampf(split_t * 2.0, 0.0, 1.0)
		_text(Vector2(0, maxf(s.y * 0.215, slot.end.y + 34.0 * tx)), split, int(27 * tx), Color(split_col, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_lights(e, u)
	if e.t < 0.0 and game._hold <= 0.0:      # which course, and what kind of race
		var kind := {"ko": tr("KNOCKOUT: the last one at each red flag is out"), "coins": tr("COIN RUSH: one lap, grab all you can")}.get(e.rule, "") as String
		var ly := maxf(s.y * 0.2, 104.0 + 25.0 * u * 1.6) + 25.0 * u * 1.6 + 40.0 * tx
		S.text(self, Vector2(0, ly), tr(str(e.track.name)), int(36 * tx), Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER, -1.0, true)
		if kind != "":
			_text(Vector2(0, ly + 32.0 * tx), kind, int(23 * tx), S.GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if game._hold > 0.0:
		S.text(self, Vector2(0, s.y * 0.46), str(int(ceil(game._hold))), int(130 * u), S.GOLD, s.x, HORIZONTAL_ALIGNMENT_CENTER, -1.0, true)
		return
	if k.wrong_t > 1.0 and int(clock * 4.0) % 2 == 0:
		S.text(self, Vector2(0, s.y * 0.46), tr("WRONG WAY"), int(62 * u), S.RED, s.x, HORIZONTAL_ALIGNMENT_CENTER, -1.0, true)
	elif msg_t > 0.0:
		var pop := 1.0 + 0.35 * clampf((msg_t - 1.4) * 5.0, 0.0, 1.0)
		S.text(self, Vector2(0, s.y * (0.38 if e.t > 1.2 else 0.46)), msg, int(50 * u * pop), Color(msg_col, clampf(msg_t * 2.0, 0.0, 1.0)), s.x, HORIZONTAL_ALIGNMENT_CENTER, -1.0, true)
	elif e.t >= 0.0 and e.t < 0.9:
		S.text(self, Vector2(0, s.y * 0.46), tr("GO!"), int(120 * u), S.GO, s.x, HORIZONTAL_ALIGNMENT_CENTER, -1.0, true)
	if k.finished and not game.result.visible and not e.time_trial:
		S.text(self, Vector2(0, s.y * 0.62), game.ordinal(k.place), int(110 * u), S.GOLD, s.x, HORIZONTAL_ALIGNMENT_CENTER, -1.0, true)

## Under the place: which race of the cup this is, or your name.
func mode_name() -> String:
	if game.mode == "gp" and not game.gp.is_empty():
		return tr("Race %d/%d") % [int(game.gp.race) + 1, game.Tracks.CUPS[int(game.gp.cup)].tracks.size()]
	return game.kart_name(player)

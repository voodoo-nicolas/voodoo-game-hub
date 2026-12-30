extends Control

## TechWars: what the visor shows. Bars and marks are thin lines and segments on the glass, no boxes; the frame of the
## helmet round it swings a little when you turn. Reads the game and the rules, changes nothing.

const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const AMBER := Color("ffb347")
const ICE := Color("8fe8ff")
const BONE := Color("eef3f2")
const RED := Color("ff4a36")
const GREEN := Color("55f09a")
const DARK := Color(0.02, 0.025, 0.03)
const BOOT := 2.4                # seconds the suit takes to wake up

var game
var f: Font
var u := 1.0                     # size of everything: 1 on a 720-high screen
var main := ICE                  # the colour of the glass (Skull mode: green)
var clock := 0.0
var boot := 9.0
var note := ""                   # one line in the middle
var note_col := BONE
var note_t := 0.0
var talk := ""                   # the radio
var talk_t := 0.0
var talk_age := 0.0
var feeds: Array = []            # online: who got whom [text, colour, seconds]
var pops: Array = []             # points that rise: {p, text, t, col}
var marks: Array = []            # where a hit came from: {from, t}
var hit_t := 0.0                 # the little cross that says "hit"
var hit_kind := 0
var red := 0.0
var crack := 0.0
var shown := {"hp": 1.0, "shield": 1.0, "score": 0.0}
var frame: Frame
var glass: Cracks

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	glass = Cracks.new()
	add_child(glass)
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame = Frame.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.show_behind_parent = true
	glass.show_behind_parent = true

func reset() -> void:
	note_t = 0.0
	talk_t = 0.0
	pops.clear()
	feeds.clear()
	marks.clear()
	hit_t = 0.0
	red = 0.0
	boot = 9.0
	shown = {"hp": 1.0, "shield": 1.0, "score": 0.0}

func start(short: bool) -> void:
	boot = BOOT - 0.7 if short else 0.0

func say(text_: String, col: Color = BONE, secs: float = 2.6) -> void:
	note = text_
	note_col = col
	note_t = secs

func radio(text_: String) -> void:
	talk = text_
	talk_age = 0.0
	talk_t = 3.0 + text_.length() * 0.055

func feed(text_: String, col: Color) -> void:
	feeds.push_front([text_, col, 6.0])
	feeds = feeds.slice(0, 4)

func pop(p: Vector3, text_: String, col: Color) -> void:
	pops.append({"p": p, "text": text_, "t": 1.3, "col": col})
	if pops.size() > 8:
		pops.pop_front()

func hurt_from(from: Vector3, d: float) -> void:
	red = minf(1.0, red + 0.25 + d * 0.03)
	for m in marks:
		if m.from.distance_to(from) < 5.0:
			m.t = 1.2
			return
	marks.append({"from": from, "t": 1.2})
	if marks.size() > 5:
		marks.pop_front()

func hit(kind: int) -> void:
	if hit_t <= 0.05 or kind >= hit_kind:
		hit_kind = kind
	hit_t = 0.16 if kind < 2 else 0.4

func tick(dt: float) -> void:
	clock += dt
	boot += dt
	note_t = maxf(0.0, note_t - dt)
	talk_t = maxf(0.0, talk_t - dt)
	talk_age += dt
	hit_t = maxf(0.0, hit_t - dt)
	red = maxf(0.0, red - dt * 1.4)
	for x in feeds.duplicate():
		x[2] -= dt
		if x[2] <= 0.0:
			feeds.erase(x)
	for l in [pops, marks]:
		for s in l.duplicate():
			s.t -= dt
			if s.t <= 0.0:
				l.erase(s)
	var e = game.engine
	var on: bool = e != null and game.phase in ["fight", "end"]
	frame.visible = on
	glass.visible = on and e.hp < e.hp_max * 0.45
	if on:
		main = GREEN if game.skin == "voodoo" else ICE
		shown.hp = lerpf(shown.hp, e.hp / e.hp_max, minf(1.0, dt * 8.0))
		shown.shield = lerpf(shown.shield, e.shield / e.shield_max, minf(1.0, dt * 10.0))
		shown.score = lerpf(shown.score, e.score, minf(1.0, dt * 7.0))
		var w = game.world
		frame.position = Vector2(clampf(w._turn.x * 7.0, -26, 26), clampf(-w._turn.y * 6.0 - w.land_dip * 16.0, -20, 20)) * u + Vector2(sin(clock * 41.0), cos(clock * 37.0)) * w.shake * w.shake * 7.0
		frame.scale = Vector2.ONE * 1.05
		frame.pivot_offset = size * 0.5
		glass.modulate.a = clampf((0.45 - e.hp / e.hp_max) * 2.6, 0.0, 0.85)
	queue_redraw()

# ------------------------------------------------ pieces

func text(at: Vector2, s: String, fs: float, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	var n := maxi(12, int(fs * u))
	if w > 0.0:
		while n > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > w:
			n -= 1
	draw_string_outline(f, at, s, align, w, n, maxi(4, int(n * 0.26)), Color(0, 0, 0, 0.7 * col.a))
	draw_string(f, at, s, align, w, n, col)

func mid(y: float, s: String, fs: float, col: Color, w: float = 0.0) -> void:
	var ww := size.x * 0.6 if w <= 0.0 else w
	text(Vector2((size.x - ww) * 0.5, y), s, fs, col, HORIZONTAL_ALIGNMENT_CENTER, ww)

func _tri(a: Vector2, dir: Vector2, r: float, col: Color) -> void:
	var s := Vector2(-dir.y, dir.x)
	draw_primitive(PackedVector2Array([a + dir * r, a - dir * r * 0.7 + s * r * 0.75, a - dir * r * 0.7 - s * r * 0.75]), PackedColorArray([col, col, col]), PackedVector2Array())

## A bar made of leaning segments.
func _bar(at: Vector2, w: float, h: float, k: float, n: int, col: Color, lost: float = 0.0) -> void:
	var gap := 3.0 * u
	var one := (w - gap * (n - 1)) / n
	for i in n:
		var a := float(i) / n
		var on := clampf((k - a) * n, 0.0, 1.0)
		var was := clampf((lost - a) * n, 0.0, 1.0)
		var x := at.x + i * (one + gap)
		draw_line(Vector2(x, at.y + h * 0.5), Vector2(x + one, at.y + h * 0.5), Color(DARK, 0.55), h + 3.0)
		if was > on:
			draw_line(Vector2(x, at.y + h * 0.5), Vector2(x + one * was, at.y + h * 0.5), Color(RED, 0.9), h)
		if on > 0.0:
			draw_line(Vector2(x, at.y + h * 0.5), Vector2(x + one * on, at.y + h * 0.5), col, h)

## A bent bar beside the cross: from = the angle of its low end, going up.
func _bow(o: Vector2, r: float, left: bool, k: float, col: Color) -> void:
	var back := PackedVector2Array()
	var full := PackedVector2Array()
	for i in 13:
		var a := lerpf(0.62, -0.62, i / 12.0)
		var d := Vector2(-cos(a) if left else cos(a), sin(a))
		back.append(o + d * r)
		if i / 12.0 <= k:
			full.append(o + d * r)
	if full.size() > 0 and full.size() < 13:
		var a := lerpf(0.62, -0.62, k)
		full.append(o + Vector2(-cos(a) if left else cos(a), sin(a)) * r)
	draw_polyline(back, Color(DARK, 0.45), 6.5 * u)
	draw_polyline(back, Color(col, 0.20), 3.5 * u)
	if full.size() > 1:
		draw_polyline(full, col, 3.8 * u)

# ------------------------------------------------ the picture

func _draw() -> void:
	f = get_theme_default_font()
	u = clampf(minf(size.y / 720.0, size.x / 1000.0), 0.55, 1.6)
	if game == null:
		return
	if game.phase == "load":
		_loading()
		return
	var e = game.engine
	if e == null or not (game.phase in ["fight", "end"]):
		return
	if red > 0.01:
		_edge(Color(RED, red * 0.42))
	elif e.hp < e.hp_max * 0.3 and not e.over:
		_edge(Color(RED, 0.12 + 0.08 * sin(clock * 5.0)))
	if e.over and e.hp <= 0.0:
		_edge(Color(0, 0, 0, 0.8))
	elif e.hp <= 0.0:                                 # online: down for a moment
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
		mid(size.y * 0.44, tr("SUIT DOWN"), 52, RED)
		mid(size.y * 0.52, tr("Back in %d") % maxi(1, ceili(e.down_t)), 28, BONE)
	if game.phase == "end":
		return
	var k := clampf((boot - 1.95) * 2.5, 0.0, 1.0)
	if k > 0.0:
		_foes(e, k)
		_cross(e, k)
		_body(e, k)
		_radar(e, k)
		_goal(e, k)
		_light(e, k)
		for i in feeds.size():
			text(Vector2(34, 128 + i * 30) * u, feeds[i][0], 21, Color(feeds[i][1], k * clampf(feeds[i][2], 0.0, 1.0)))
		_from(e)
		for p in pops:
			var at: Vector2 = game.world.spot(p.p)
			if at.x >= 0.0:
				text(at + Vector2(-150 * u, (p.t - 1.3) * 60.0 * u), p.text, 24, Color(p.col, clampf(p.t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 300 * u)
	if boot < BOOT:
		_wake()
	if note_t > 0.0 and k > 0.5:
		mid(size.y * 0.30, note, 32, Color(note_col, clampf(note_t * 2.0, 0.0, 1.0)))
	if talk_t > 0.0 and k > 0.3:
		_radio()

func _edge(c: Color) -> void:
	var z := Color(c, 0.0)
	var w := size.x * 0.20
	var h := size.y * 0.24
	for r in [[Vector2(0, 0), Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y), [c, z, z, c]], [Vector2(size.x - w, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x - w, size.y), [z, c, c, z]],
			[Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h), [c, c, z, z]], [Vector2(0, size.y - h), Vector2(size.x, size.y - h), size, Vector2(0, size.y), [z, z, c, c]]]:
		draw_polygon(PackedVector2Array([r[0], r[1], r[2], r[3]]), PackedColorArray(r[4]))

func _cross(e, k: float) -> void:
	var o := size * 0.5
	var col := main
	if e.aim_robot != null:
		col = RED if e.aim_part in ["core", ""] or e.aim_robot.parts[e.aim_part].k < 1.3 else AMBER
	if e.melted:
		col = Color(BONE, 0.35)
	col.a *= k
	var spread: float = 9.0 + 9.0 * game.world.kick[0]
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		draw_line(o + d * spread * u, o + d * (spread + 11.0) * u, Color(DARK, 0.6 * k), 5.0 * u)
		draw_line(o + d * spread * u, o + d * (spread + 11.0) * u, col, 2.4 * u)
	draw_line(o - Vector2(1.6, 0) * u, o + Vector2(1.6, 0) * u, col, 3.2 * u)
	# energy on the left, heat on the right
	var hot: float = e.heat / 100.0
	_bow(o, 92 * u, true, e.energy / 100.0, Color(main if e.energy > 34.0 else AMBER, 0.9 * k))
	var hc := AMBER.lerp(RED, clampf((hot - 0.5) * 2.0, 0.0, 1.0))
	if e.melted and fmod(clock, 0.3) < 0.15:
		hc = BONE
	_bow(o, 92 * u, false, hot, Color(hc, 0.9 * k))
	if e.melted:
		mid(o.y + 128 * u, tr("OVERHEATED"), 26, RED if fmod(clock, 0.4) < 0.26 else Color(RED, 0.4))
	# hit: a small x, bigger when something falls
	if hit_t > 0.0:
		var a := clampf(hit_t * 6.0, 0.0, 1.0)
		var c: Color = [BONE, AMBER, RED][hit_kind]
		var r0: float = [9.0, 11.0, 15.0][hit_kind] * u
		var r1: float = [17.0, 21.0, 30.0][hit_kind] * u
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(o + d * r0 * 0.7, o + d * r1 * 0.7, Color(c, a), 3.2 * u)

func _body(e, k: float) -> void:
	var w := 330.0 * u
	var at := Vector2((size.x - w) * 0.5, size.y - 74.0 * u)
	var hp: float = e.hp / e.hp_max
	_bar(at + Vector2(0, 24 * u), w, 16 * u, hp * k, 10, BONE if hp > 0.35 else (RED if fmod(clock, 0.6) < 0.4 else AMBER), shown.hp)
	_bar(at + Vector2(0, 8 * u), w, 7 * u, e.shield / e.shield_max * k, 10, main if e.quiet > 0.3 else BONE)
	text(at + Vector2(w + 14 * u, 40 * u), str(ceili(e.hp)), 26, Color(BONE, k))
	# a cross for the armor, drawn
	var c := at + Vector2(-22 * u, 32 * u)
	draw_line(c - Vector2(9, 0) * u, c + Vector2(9, 0) * u, Color(BONE, k), 6 * u)
	draw_line(c - Vector2(0, 9) * u, c + Vector2(0, 9) * u, Color(BONE, k), 6 * u)
	# the arms: how soon they fire again
	for i in 2:
		var a: Dictionary = e.arms[i]
		if a.gap < 0.6:
			continue
		var ready: float = 1.0 - clampf(e.wait[i] / a.gap, 0.0, 1.0)
		var x := size.x * 0.5 + (1.0 if i == 0 else -1.0) * 128.0 * u
		var y := size.y * 0.5 + 44.0 * u
		draw_line(Vector2(x - 18 * u, y), Vector2(x + 18 * u, y), Color(DARK, 0.5 * k), 7 * u)
		draw_line(Vector2(x - 18 * u, y), Vector2(x - 18 * u + 36 * u * ready, y), Color(main if ready >= 1.0 else AMBER, 0.9 * k), 4 * u)

## Marks on the robots: a corner bracket round the one you aim at, a line for its life, arrows to those you do not see.
func _foes(e, k: float) -> void:
	var o := size * 0.5
	var ring := minf(size.x, size.y) * 0.36
	for r in e.robots:
		if r.state == "dead":
			continue
		var mid3: Vector3 = e.middle(r)
		var d: float = mid3.distance_to(e.pos)
		var at: Vector2 = game.world.spot(mid3)
		var seen := at.x >= 0.0 and at.x <= size.x and at.y >= 0.0 and at.y <= size.y
		var col := RED if r.team == 1 else ICE
		var goal: bool = r.kind in ["core", "beacon"] or r.boss
		if r.has("seat"):
			if not r.sees and r != e.aim_robot:
				continue                                  # no looking through walls at other pilots
			if seen:
				text(at + Vector2(-130 * u, -clampf(r.big / maxf(d, 1.0) * size.y * 0.8, 14.0 * u, size.y * 0.42) - 24 * u), str(r.get("name", "")), 20, Color(BONE, 0.95 * k), HORIZONTAL_ALIGNMENT_CENTER, 260 * u)
		if not seen:
			var to: Vector3 = mid3 - e.pos
			var a: float = atan2(to.x, -to.z) + e.yaw
			var dir := Vector2(sin(a), -cos(a))
			if d < 75.0 or goal:
				_tri(o + dir * ring, dir, (11.0 if not goal else 15.0) * u, Color(col if r.kind != "core" else AMBER, (0.85 if r.act != "" or goal else 0.5) * k))
			continue
		var px: float = clampf(r.big / maxf(d, 1.0) * size.y / (2.0 * tan(deg_to_rad(game.world.cam.fov * 0.5))) * 1.15, 14.0 * u, size.y * 0.42)
		if r == e.aim_robot or r.boss or r.kind in ["core", "beacon"]:
			var c := Color(col if r.kind != "core" else AMBER, (0.95 if r == e.aim_robot else 0.45) * k)
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var p: Vector2 = at + q * px
				draw_line(p, p - Vector2(q.x * px * 0.35, 0), c, 2.4 * u)
				draw_line(p, p - Vector2(0, q.y * px * 0.35), c, 2.4 * u)
		if r.team == 1 and (r == e.aim_robot or r.hp < r.max or r.has("seat")) and not r.boss:
			var w := maxf(px * 1.2, 34.0 * u)
			var y := at.y - px - 9.0 * u
			draw_line(Vector2(at.x - w * 0.5, y), Vector2(at.x + w * 0.5, y), Color(DARK, 0.6 * k), 7 * u)
			draw_line(Vector2(at.x - w * 0.5, y), Vector2(at.x - w * 0.5 + w * r.hp / r.max, y), Color(RED, 0.95 * k), 4 * u)
		elif r.kind == "core":
			text(Vector2(at.x - 90 * u, maxf(at.y - px - 12 * u, 104 * u)), "%d m" % int(d), 19, Color(AMBER, 0.9 * k), HORIZONTAL_ALIGNMENT_CENTER, 180 * u)
		if r == e.locked and r != e.aim_robot and e.arms[1].kind == "missile":
			for i in 4:                                  # the missiles want this one
				var a0 := i * PI * 0.5
				var p0 := at + Vector2(cos(a0), sin(a0)) * px * 1.15
				var p1 := at + Vector2(cos(a0 + PI * 0.5), sin(a0 + PI * 0.5)) * px * 1.15
				draw_line(p0, p0.lerp(p1, 0.36), Color(AMBER, 0.7 * k), 2.2 * u)
				draw_line(p1, p1.lerp(p0, 0.36), Color(AMBER, 0.7 * k), 2.2 * u)
	if e.aim_robot != null and e.aim_robot.state != "dead":
		var r = e.aim_robot
		var x := size.x * 0.5 + 170.0 * u
		var y := size.y * 0.5 - 62.0 * u
		text(Vector2(x, y), tr(Data.ROBOTS[r.kind].name) if not r.has("seat") else str(r.get("name", "")), 21, Color(BONE, 0.95 * k))
		if e.aim_part != "core" and e.aim_part != "" and not r.has("seat"):
			var p: Dictionary = r.parts[e.aim_part]
			text(Vector2(x, y + 24 * u), part_name(e.aim_part), 18, Color(AMBER if p.k > 1.3 else BONE, 0.9 * k))
			_bar(Vector2(x, y + 31 * u), 92 * u, 5 * u, p.hp / p.max, 5, AMBER)
	# a beam is being aimed at you
	for r in e.robots:
		if r.act == "lance" and r.state != "dead" and not (r.at_beacon and e.beacon() != null):
			var fast := 0.14 if r.act_t < 0.5 else 0.34
			mid(size.y * 0.5 - 140 * u, tr("DASH!") if r.act_t < 0.55 else tr("BEAM LOCK"), 34 if r.act_t < 0.55 else 24, RED if fmod(clock, fast) < fast * 0.6 else Color(RED, 0.25))
			break
	for w in e.waves_out:
		var far: float = Vector2(w.p.x - e.pos.x, w.p.z - e.pos.z).length() - w.r
		if far > 0.0 and far < 26.0 and not w.hit:
			mid(size.y * 0.5 - 140 * u, tr("JUMP!"), 34, AMBER if fmod(clock, 0.16) < 0.1 else Color(AMBER, 0.3))
			break

func part_name(k: String) -> String:
	match k:
		"head":
			return tr("Robot head")
		"arm_r", "arm_l":
			return tr("Arm")
		"leg_r", "leg_l":
			return tr("Leg")
		"plate":
			return tr("Shield plate")
		"reactor":
			return tr("Reactor")
	return ""

func _radar(e, k: float) -> void:
	var r := 62.0 * u
	var o := Vector2(size.x - r - 34.0 * u, r + 34.0 * u)
	var pts := PackedVector2Array()
	for i in 33:
		var a := i * TAU / 32.0
		pts.append(o + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Color(DARK, 0.42 * k))
	draw_polyline(pts, Color(main, 0.55 * k), 2.0 * u)
	var half := deg_to_rad(game.world.cam.fov * size.aspect() * 0.5) * 0.8
	for s in [-1, 1]:
		draw_line(o, o + Vector2(sin(half * s), -cos(half * s)) * r * 0.96, Color(main, 0.22 * k), 1.5 * u)
	var sweep := fmod(clock * 1.6, TAU)
	draw_line(o, o + Vector2(sin(sweep), -cos(sweep)) * r * 0.96, Color(main, 0.30 * k), 2.0 * u)
	for x in e.robots:
		if x.state == "dead" or x.has("seat") and not x.sees and x.pos.distance_to(e.pos) > 35.0:
			continue
		var to: Vector2 = Vector2(x.pos.x - e.pos.x, x.pos.z - e.pos.z).rotated(e.yaw) / 90.0
		var at: Vector2 = o + to.limit_length(0.94) * r
		var big: float = 3.2 + (2.2 if x.boss or x.kind in ["core", "beacon"] else 0.0)
		draw_rect(Rect2(at - Vector2.ONE * big * u, Vector2.ONE * big * 2.0 * u), Color(ICE if x.team == 0 else (AMBER if x.kind == "core" else RED), k))
	for d in e.drops:
		var at: Vector2 = o + (Vector2(d.p.x - e.pos.x, d.p.z - e.pos.z).rotated(e.yaw) / 90.0).limit_length(0.94) * r
		draw_line(at - Vector2(4, 0) * u, at + Vector2(4, 0) * u, Color(GREEN, k), 3 * u)
		draw_line(at - Vector2(0, 4) * u, at + Vector2(0, 4) * u, Color(GREEN, k), 3 * u)
	if e.point_i < e.points.size():
		var at: Vector2 = o + (Vector2(e.points[e.point_i].x - e.pos.x, e.points[e.point_i].z - e.pos.z).rotated(e.yaw) / 90.0).limit_length(0.94) * r
		draw_rect(Rect2(at - Vector2.ONE * 5.0 * u, Vector2.ONE * 10.0 * u), Color(AMBER, k))
	_tri(o, Vector2(0, -1), 6.0 * u, Color(BONE, k))
	if e.spec.type != "battle":
		text(Vector2(o.x - r, o.y + r + 28 * u), str(int(round(shown.score))), 26, Color(BONE, k), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)

func _goal(e, k: float) -> void:
	var y := 46.0 * u
	var line := ""
	match str(e.spec.type):
		"clear":
			line = tr("Wave %d / %d") % [clampi(e.wave + 1, 1, e.spec.waves.size()), e.spec.waves.size()]
		"hold":
			line = tr("Hold the Beacon") + "   %d:%02d" % [int(ceil(e.hold_t)) / 60, int(ceil(e.hold_t)) % 60]
		"cores":
			line = tr("Reactors left: %d") % e.cores_left()
		"survival":
			line = tr("Wave %d") % maxi(1, e.wave + 1)
		"go":
			line = tr("Rustblooms: %d / %d") % [e.point_i, e.points.size()]
		"run":
			line = tr("Lights: %d / %d") % [e.point_i, e.points.size()] + "   %d:%02d" % [int(ceil(e.hold_t)) / 60, int(ceil(e.hold_t)) % 60]
		"battle":
			var s := int(ceil(e.left))
			line = "%d:%02d" % [s / 60, s % 60]
			_table(e, k, y + 34.0 * u)
	var big: Array = []
	for r in e.robots:
		if r.boss and r.state != "dead" and r.state != "drop" or r.kind == "beacon" and r.state != "dead":
			big.append(r)
	if e.goals.size() > 1 and e.mission >= 0:
		mid(32.0 * u, tr("Objective %d / %d") % [e.stage + 1, e.goals.size()], 23, Color(AMBER, 0.95 * k), size.x * 0.40)
		y += 16.0 * u
	if line != "":
		mid(y, line, 25, Color(BONE, 0.95 * k), size.x * 0.44)
		y += 14.0 * u
	for r in big:
		var w := minf(size.x * 0.40, 460.0 * u)
		if r.boss:
			mid(y, tr(Data.ROBOTS[r.kind].name).to_upper(), 23, Color(BONE, k), w)
			y += 11.0 * u
		_bar(Vector2((size.x - w) * 0.5, y), w, 10 * u, r.hp / r.max, 20, RED if r.boss else ICE)
		y += 36.0 * u

## Online: everybody's take-downs in one row, the best one hot.
func _table(e, k: float, y: float) -> void:
	var n: int = e.people
	var w := minf(size.x * 0.62, 760.0 * u) / n
	var top := 1
	for s in n:
		top = maxi(top, e.kills_of(s))
	for s in n:
		var c := BONE if e.kills_of(s) < top else AMBER
		if not e.is_there(s):
			c = Color(BONE, 0.35)
		text(Vector2(size.x * 0.5 + (s - n * 0.5) * w + 8 * u, y), "%s  %d" % [game._name(s), e.kills_of(s)], 23 if s != game.my_seat else 26, Color(c, c.a * k), HORIZONTAL_ALIGNMENT_CENTER, w - 16 * u)

## A run: where the next light is.
func _light(e, k: float) -> void:
	if not e.spec.type in ["run", "go"] or e.point_i >= e.points.size() or e.over:
		return
	var p: Vector3 = e.points[e.point_i] + Vector3(0, 3.0, 0)
	var d: float = Vector2(p.x - e.pos.x, p.z - e.pos.z).length()
	var at: Vector2 = game.world.spot(p)
	var hue: Color = Color("ff9ac6") if e.spec.type == "go" else AMBER
	if at.x >= 0.0 and at.x <= size.x and at.y >= 0.0 and at.y <= size.y:
		at.y = maxf(at.y, 150.0 * u)
		for q in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:      # a diamond
			var a: Vector2 = at + q * 15.0 * u
			draw_line(a, at + Vector2(-q.y, q.x) * 15.0 * u, Color(hue, k), 3.0 * u)
		text(at + Vector2(-90 * u, -24 * u), "%d m" % int(d), 21, Color(hue, k), HORIZONTAL_ALIGNMENT_CENTER, 180 * u)
		return
	var to: Vector3 = p - e.pos
	var a: float = atan2(to.x, -to.z) + e.yaw
	var dir := Vector2(sin(a), -cos(a))
	var ring := minf(size.x, size.y) * 0.36
	_tri(size * 0.5 + dir * ring, dir, 17.0 * u, Color(hue, k))
	text(size * 0.5 + dir * (ring - 34.0 * u) + Vector2(-60 * u, 7 * u), "%d m" % int(d), 19, Color(hue, k), HORIZONTAL_ALIGNMENT_CENTER, 120 * u)

## Where a hit came from: a red wedge on a ring round the cross.
func _from(e) -> void:
	var o := size * 0.5
	for m in marks:
		var to: Vector3 = m.from - e.pos
		var a: float = atan2(to.x, -to.z) + e.yaw
		var c := Color(RED, clampf(m.t * 1.4, 0.0, 0.95))
		var r := 150.0 * u
		var pts := PackedVector2Array()
		for i in 7:
			var b: float = a + (i / 6.0 - 0.5) * 0.55
			pts.append(o + Vector2(sin(b), -cos(b)) * r)
		draw_polyline(pts, c, 8.0 * u)

func _radio() -> void:
	var a := clampf(talk_t * 2.0, 0.0, 1.0)
	var w := minf(size.x * 0.46, 640.0 * u)
	var x := (size.x - w) * 0.5
	var y := size.y - 142.0 * u
	var words := talk.substr(0, int(talk_age * 46.0))
	var fs := maxi(12, int(22 * u))
	var h := f.get_multiline_string_size(talk, HORIZONTAL_ALIGNMENT_CENTER, w, fs).y
	y -= h
	for i in 5:                                       # a voice on the air
		var up := (4.0 + 9.0 * absf(sin(clock * (7.0 + i * 2.3) + i))) * u if talk_age * 46.0 < talk.length() else 2.0 * u
		draw_line(Vector2(size.x * 0.5 + (i - 2) * 7.0 * u, y - 8 * u - up), Vector2(size.x * 0.5 + (i - 2) * 7.0 * u, y - 8 * u + up * 0.2), Color(AMBER, a), 3.0 * u)
	draw_multiline_string_outline(f, Vector2(x, y + fs), words, HORIZONTAL_ALIGNMENT_CENTER, w, fs, -1, maxi(4, int(fs * 0.3)), Color(0, 0, 0, 0.75 * a))
	draw_multiline_string(f, Vector2(x, y + fs), words, HORIZONTAL_ALIGNMENT_CENTER, w, fs, -1, Color(AMBER.lerp(BONE, 0.45), a))

## The suit wakes up: dark, a line of light, the picture opens, the parts report.
func _wake() -> void:
	var open := smoothstep(0.55, 1.25, boot)
	var h := size.y * 0.5 * (1.0 - open)
	draw_rect(Rect2(0, 0, size.x, h), Color(DARK, 1.0))
	draw_rect(Rect2(0, size.y - h, size.x, h), Color(DARK, 1.0))
	var line := smoothstep(0.15, 0.5, boot)
	if open < 1.0:
		for y in [h, size.y - h]:
			draw_line(Vector2(size.x * 0.5 * (1.0 - line), y), Vector2(size.x * 0.5 * (1.0 + line), y), Color(main, 0.9), 3.0 * u)
	var words := [tr("REACTOR"), tr("ARMS"), tr("SHIELD"), tr("TARGETING")]
	for i in words.size():
		var t := boot - 0.7 - i * 0.22
		if t > 0.0:
			var a := clampf((BOOT - 0.35 - boot) * 4.0, 0.0, 1.0)
			text(Vector2(size.x * 0.5 - 150 * u, size.y * 0.5 + (i - 1.2) * 34 * u), words[i], 22, Color(main, a))
			text(Vector2(size.x * 0.5 + 10 * u, size.y * 0.5 + (i - 1.2) * 34 * u), tr("ON") if t > 0.16 else "...", 22, Color(GREEN if t > 0.16 else main, a), HORIZONTAL_ALIGNMENT_RIGHT, 140 * u)

func _loading() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DARK)
	var z: int = game.load_zone
	var pic: Texture2D = game.zone_picture(z)
	if pic != null:
		var p := pic.get_size()
		var k: float = maxf(size.x / p.x, size.y / p.y) * (1.02 + 0.03 * game.load_k)
		draw_texture_rect(pic, Rect2((size - p * k) * 0.5, p * k), false, Color(0.62, 0.62, 0.62))
	var c0 := Color(DARK, 0.0)
	var c1 := Color(DARK, 0.92)
	draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.45), Vector2(size.x, size.y * 0.45), size, Vector2(0, size.y)]), PackedColorArray([c0, c0, c1, c1]))
	mid(size.y * 0.66, game.load_title, 52, BONE, size.x * 0.86)
	mid(size.y * 0.735, tr(Data.ZONES[z].name), 25, AMBER)
	mid(size.y * 0.82, game.load_tip, 21, Color(BONE, 0.8), size.x * 0.8)
	var w := size.x * 0.34
	_bar(Vector2((size.x - w) * 0.5, size.y * 0.89), w, 9 * u, game.load_k, 24, AMBER)
	text(Vector2(size.x - 190 * u, size.y - 18 * u), Data.VERSION, 16, Color(BONE, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, 170 * u)

## The rim of the helmet: drawn once a size, only moved after that.
class Frame extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var k := minf(h / 720.0, w / 1000.0)
		var dark := Color("0b0d0f")
		var lit := Color("23282c")
		var m := 90.0 * k                              # reaches past the edge: the frame swings
		# top: a brow, deeper at the corners; bottom: a sill
		var top := [Vector2(-m, -m), Vector2(w + m, -m), Vector2(w + m, 74 * k), Vector2(w - 26 * k, 64 * k), Vector2(w - 120 * k, 15 * k), Vector2(w * 0.62, 7 * k), Vector2(w * 0.58, 15 * k), Vector2(w * 0.42, 15 * k), Vector2(w * 0.38, 7 * k), Vector2(120 * k, 15 * k), Vector2(26 * k, 64 * k), Vector2(-m, 74 * k)]
		draw_colored_polygon(PackedVector2Array(top), dark)
		draw_polyline(PackedVector2Array(top.slice(2, 12)), lit, 4.0 * k)
		var low := [Vector2(w + m, h + m), Vector2(-m, h + m), Vector2(-m, h - 84 * k), Vector2(20 * k, h - 74 * k), Vector2(104 * k, h - 17 * k), Vector2(w * 0.32, h - 11 * k), Vector2(w * 0.355, h - 2 * k), Vector2(w * 0.645, h - 2 * k), Vector2(w * 0.68, h - 11 * k), Vector2(w - 104 * k, h - 17 * k), Vector2(w - 20 * k, h - 74 * k), Vector2(w + m, h - 84 * k)]
		draw_colored_polygon(PackedVector2Array(low), dark)
		draw_polyline(PackedVector2Array(low.slice(2, 12)), lit, 4.0 * k)
		for s in [-1.0, 1.0]:
			var x := 0.0 if s < 0 else w
			var side := PackedVector2Array([Vector2(x + s * m, -m), Vector2(x - s * 26 * k, 60 * k), Vector2(x - s * 9 * k, h * 0.30), Vector2(x - s * 9 * k, h * 0.68), Vector2(x - s * 22 * k, h - 72 * k), Vector2(x + s * m, h + m)])
			draw_colored_polygon(side, dark)
			draw_polyline(side.slice(1, 5), lit, 4.0 * k)
			for i in 3:                                # bolts
				draw_circle(Vector2(x - s * (44 + i * 26) * k, (36 - i * 11.0) * k), 3.6 * k, lit)

## Cracks in the glass, the same ones each time.
class Cracks extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var rn := RandomNumberGenerator.new()
		rn.seed = 12
		var lines := PackedVector2Array()
		for c in [Vector2(0.10, 0.24), Vector2(0.88, 0.66)]:
			var o: Vector2 = c * size
			for i in 9:
				var a := i * TAU / 9.0 + rn.randf_range(-0.25, 0.25)
				var p := o
				for j in 5:
					a += rn.randf_range(-0.35, 0.35)
					var q := p + Vector2(cos(a), sin(a)) * size.y * rn.randf_range(0.02, 0.075)
					lines.append_array([p, q])
					if rn.randf() < 0.4:
						lines.append_array([q, q + Vector2(cos(a + 1.3), sin(a + 1.3)) * size.y * 0.035])
					p = q
		draw_multiline(lines, Color(0, 0, 0, 0.5), 4.0)
		draw_multiline(lines, Color(0.85, 0.95, 1.0, 0.75), 1.6)

extends Control

## TechWars: what the visor shows. Bars and marks are thin lines and segments on the glass, no boxes; the frame of the
## helmet round it swings a little when you turn. Reads the game and the rules, changes nothing.
## Top: a compass band in degrees with everything that matters on it, under it what to do (DESTROY red, PROTECT blue, GATHER
## pink, REACH yellow; the same colours on the marks in the world and on the map). Top right: a map of the streets that turns
## with you. Top left: the target, piece by piece. Beside the cross two ladders: speed with jets and running energy on the
## left, height with heat on the right; the rounds of both arms, how far it is to what the cross lies on.
## Bottom (since pack 5): a dashboard of metal (techwars_cockpit.gd): your suit with armor and shield, the heat dial, the
## table of weapons. The Wasp and the Eagle have a picture of their own.

const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const AMBER := Color("ffb347")
const ICE := Color("8fe8ff")
const BONE := Color("eef3f2")
const RED := Color("ff4a36")
const GREEN := Color("55f09a")
const YELLOW := Color("ffd84a")
const PINK := Color("ff9ac6")
const BLUE := Color("5cc4ff")
const DARK := Color(0.02, 0.025, 0.03)
const Cockpit = preload("res://scripts/games/techwars/techwars_cockpit.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")
## What to do, by kind of objective: [the word, what with, colour, sign].
const TASKS := {
	"clear": ["DESTROY", "every machine", RED, "x"],
	"hunt": ["DESTROY", "the hunter", RED, "x"],
	"boss": ["DESTROY", "the boss", RED, "x"],
	"cores": ["DESTROY", "the Reactors", RED, "x"],
	"hold": ["PROTECT", "the Beacon", BLUE, "shield"],
	"escort": ["PROTECT", "the Hauler", BLUE, "shield"],
	"go": ["GATHER", "the Rustblooms", PINK, "flower"],
	"run": ["REACH", "the lights", YELLOW, "flag"],
	"in": ["REACH", "the city", YELLOW, "flag"],
	"survival": ["SURVIVE", "as long as you can", AMBER, "x"],
}
const BOOT := 2.4                # seconds the suit takes to wake up

var game
var f: Font
var u := 1.0                     # size of everything: 1 on a 720-high screen
var least := 12                  # the smallest letters (the dashboard may go lower: its words are few and always the same)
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
var mini: Mini
var task_t := 9.0                # seconds since this objective was announced
var _dash: ArrayMesh
var _ring: ArrayMesh
var _plate: Array = []
var target = null                # the robot on the target screen: the last one the cross was on
var target_t := 0.0
var song := ""
var song_t := 0.0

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
	mini = Mini.new()
	mini.hud = self
	add_child(mini)
	mini.show_behind_parent = true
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
	task_t = 9.0
	mini.old = true
	target = null
	target_t = 0.0

## The objective, big, for a moment.
func announce() -> void:
	task_t = 0.0

func now_song(title: String) -> void:
	song = title
	song_t = 7.0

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
	task_t += dt
	song_t = maxf(0.0, song_t - dt)
	hit_t = maxf(0.0, hit_t - dt)
	red = maxf(0.0, red - dt * 1.4)
	target_t = maxf(0.0, target_t - dt)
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
	mini.visible = on and game.phase == "fight" and boot > 2.0 and e.wasp == null and e.over_t <= 0.0 and e.hp > 0.0
	if mini.visible:
		mini.follow(e)
	glass.visible = on and e.hp < e.hp_max * 0.45
	if on:
		main = GREEN if game.skin == "voodoo" else ICE
		shown.hp = lerpf(shown.hp, e.hp / e.hp_max, minf(1.0, dt * 8.0))
		shown.shield = lerpf(shown.shield, e.shield / e.shield_max, minf(1.0, dt * 10.0))
		shown.score = lerpf(shown.score, e.score, minf(1.0, dt * 7.0))
		if e.aim_robot != null and e.aim_robot.team == 1:
			target = e.aim_robot
			target_t = 3.0
		var w = game.world
		frame.position = Vector2(clampf(w._turn.x * 7.0, -26, 26), clampf(-w._turn.y * 6.0 - w.land_dip * 16.0, -20, 20)) * u + Vector2(sin(clock * 41.0), cos(clock * 37.0)) * w.shake * w.shake * 7.0
		frame.scale = Vector2.ONE * 1.05
		frame.pivot_offset = size * 0.5
		glass.modulate.a = clampf((0.45 - e.hp / e.hp_max) * 2.6, 0.0, 0.85)
	queue_redraw()

# ------------------------------------------------ pieces

func text(at: Vector2, s: String, fs: float, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	var n := maxi(least, int(fs * u))
	if w > 0.0:
		while n > least and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > w:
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

## A standing bar, filled from below.
func _tube(x: float, y0: float, y1: float, k: float, w: float, col: Color) -> void:
	draw_line(Vector2(x, y0), Vector2(x, y1), Color(DARK, 0.5 * col.a), w + 3.0 * u)
	draw_line(Vector2(x, y0), Vector2(x, y1), Color(col, 0.16 * col.a), w)
	if k > 0.0:
		draw_line(Vector2(x, y1), Vector2(x, lerpf(y1, y0, clampf(k, 0.0, 1.0))), col, w)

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
	if e.wasp != null and not e.over:
		_wasp_view(e)
		_song(1.0)
		return
	if game.world._over > 0.35 and not e.over:
		_eagle_view(e)
		return
	if k <= 0.0:
		_console(e, 0.0)
	else:
		_foes(e, k)
		_console(e, k)
		_cross(e, k)
		_ladders(e, k)
		_arms(e, k)
		_target(e, k)
		_radar(e, k)
		_goal(e, k)
		_compass(e, k)
		_light(e, k)
		_things(e, k)
		_task(e, k)
		_song(k)
		for i in feeds.size():
			text(Vector2(34, 272 + i * 30) * u, feeds[i][0], 21, Color(feeds[i][1], k * clampf(feeds[i][2], 0.0, 1.0)))
		_from(e)
		for p in pops:
			var at: Vector2 = game.world.spot(p.p)
			if at.x >= 0.0:
				text(at + Vector2(-150 * u, (p.t - 1.3) * 60.0 * u), p.text, 24, Color(p.col, clampf(p.t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 300 * u)
	if boot < BOOT:
		_wake()
	if note_t > 0.0 and k > 0.5 and task_t > 3.4:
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
	draw_mesh(_ring, null, Transform2D(0.0, Vector2.ONE * u * (1.0 + 0.10 * game.world.kick[0]), 0.0, o), Color(col, 0.85 * col.a))
	if e.aim_dist < 199.0:                             # how far it is to what the cross lies on
		text(o + Vector2(-60, 88) * u, "%d m" % int(e.aim_dist), 19, Color(col, 0.95 * k), HORIZONTAL_ALIGNMENT_CENTER, 120 * u)
	if e.night and not e.melted:
		var seen: bool = e.loud > 0.0 or e.robots.any(func(q): return q.team == 1 and q.state == "walk" and q.sees and q.kind != "core")
		mid(o.y + 128 * u, tr("THEY SEE YOU") if seen else (tr("UNDER A LAMP") if e.lit else tr("UNSEEN")), 17, Color(RED if seen else (AMBER if e.lit else GREEN), 0.9 * k))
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

## The two ladders beside the cross: speed (with jets and running energy) and height (with heat). The scales run past a
## fixed pointer, like in a plane.
func _ladders(e, k: float) -> void:
	var o := size * 0.5
	var y0 := o.y - 104.0 * u
	var y1 := o.y + 104.0 * u
	var kmh: float = Vector2(e.vel.x, e.vel.z).length() * 3.6
	var hot: float = e.heat / 100.0
	var hc := AMBER.lerp(RED, clampf((hot - 0.5) * 2.0, 0.0, 1.0))
	if e.melted and fmod(clock, 0.3) < 0.15:
		hc = BONE
	for s in [-1.0, 1.0]:
		var x: float = o.x + s * 214.0 * u
		var value: float = kmh if s < 0.0 else maxf(0.0, e.pos.y)
		var step := 5.0 if s < 0.0 else 2.0
		var gap := 17.0 * u
		var lines := PackedVector2Array([Vector2(x - s * 16 * u, y0), Vector2(x, y0), Vector2(x, y0), Vector2(x, y1), Vector2(x, y1), Vector2(x - s * 16 * u, y1)])
		var first := int(ceil((value / step) - 5.9))
		for n in range(maxi(0, first), first + 13):
			var y: float = o.y - (n * step - value) / step * gap
			if y > y0 + 2.0 and y < y1 - 2.0:
				lines.append_array([Vector2(x, y), Vector2(x + s * (13.0 if n % 5 == 0 else 7.0) * u, y)])
				if n % 5 == 0 and absf(y - o.y) > 22.0 * u:
					text(Vector2(x + (17.0 if s > 0.0 else -77.0) * u, y + 5 * u), str(int(n * step)), 13, Color(main, 0.7 * k), HORIZONTAL_ALIGNMENT_LEFT if s > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT, 60 * u)
		draw_multiline(lines, Color(0, 0, 0, 0.45 * k), 4.6 * u)
		draw_multiline(lines, Color(main, 0.9 * k), 2.0 * u)
		_tri(Vector2(x + s * 11.0 * u, o.y), Vector2(-s, 0), 8.0 * u, Color(BONE, k))
		var line := "%d" % int(round(value)) + (" km/h" if s < 0.0 else " m")
		text(Vector2(x + (24.0 if s > 0.0 else -154.0) * u, o.y + 8 * u), line, 23, Color(BONE, 0.95 * k), HORIZONTAL_ALIGNMENT_LEFT if s > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT, 130 * u)
		text(Vector2(x + (0.0 if s > 0.0 else -130.0) * u, y0 - 8 * u), tr("HEIGHT") if s > 0.0 else tr("SPEED"), 13, Color(main, 0.8 * k), HORIZONTAL_ALIGNMENT_LEFT if s > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT, 130 * u)
	var xl := o.x - 214.0 * u
	var run_c := GREEN if main != GREEN else ICE       # never the colour of the jets beside it
	var jet: float = e.fuel / e.jet_max
	var run: float = e.energy / e.run_max
	_tube(xl + 13 * u, y0 + 8 * u, y1 - 8 * u, jet, 8.0 * u, Color(main if jet > 0.2 else RED, 0.95 * k))
	_tube(xl + 28 * u, y0 + 8 * u, y1 - 8 * u, run, 8.0 * u, Color(run_c if e.energy > 34.0 else AMBER, 0.95 * k))
	_tube(o.x + 200.0 * u, y0 + 8 * u, y1 - 8 * u, hot, 10.0 * u, Color(hc, 0.95 * k))
	text(Vector2(xl - 130 * u, y1 + 18 * u), tr("JETS"), 14, Color(main if jet > 0.2 else RED, 0.9 * k), HORIZONTAL_ALIGNMENT_RIGHT, 136 * u)
	text(Vector2(xl + 18 * u, y1 + 18 * u), tr("RUN"), 14, Color(run_c if e.energy > 34.0 else AMBER, 0.9 * k), HORIZONTAL_ALIGNMENT_LEFT, 80 * u)
	text(Vector2(o.x + 186 * u, y1 + 18 * u), tr("HEAT"), 14, Color(hc, 0.9 * k), HORIZONTAL_ALIGNMENT_LEFT, 100 * u)

func _is_dry(e, i: int) -> bool:
	return e.ammo[i] < (1.0 if e.arms[i].gap > 0.0 else 3.0)

func _round_col(e, i: int) -> Color:
	if _is_dry(e, i):
		return Color(RED, 0.4 if fmod(clock, 0.5) < 0.2 else 1.0)
	return AMBER if e.ammo[i] / e.ammo_max[i] < 0.25 else BONE

## Under the cross, where the eye is: rounds left in both arms, and how soon a slow one fires again.
func _arms(e, k: float) -> void:
	for i in 2:
		var a: Dictionary = e.arms[i]
		var side := 1.0 if i == 0 else -1.0
		var x := size.x * 0.5 + side * 84.0 * u
		var y := size.y * 0.5 + 84.0 * u
		var c := _round_col(e, i)
		var how := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		text(Vector2(x - (0.0 if i == 0 else 90.0 * u), y), str(int(e.ammo[i])), 27, Color(c, c.a * k), how, 90 * u)
		if _is_dry(e, i):
			text(Vector2(x - (0.0 if i == 0 else 90.0 * u), y + 18 * u), tr("EMPTY"), 14, Color(c, 0.85 * k), how, 90 * u)
		elif a.gap >= 0.6:
			var ready: float = 1.0 - clampf(e.wait[i] / a.gap, 0.0, 1.0)
			draw_line(Vector2(x, y + 10 * u), Vector2(x + side * 56 * u, y + 10 * u), Color(DARK, 0.5 * k), 6 * u)
			draw_line(Vector2(x, y + 10 * u), Vector2(x + side * 56 * u * ready, y + 10 * u), Color(main if ready >= 1.0 else AMBER, 0.9 * k), 3.4 * u)
	_gear(e, k)

## The colour of a piece of armor by what is left of it.
func _worn(x: float) -> Color:
	return main if x > 0.66 else (AMBER if x > 0.33 else RED)

## A machine as its pieces, seen from the front: `parts` as in the rules, `left` = id -> 0..1 (0 = shot off).
const SHAPE := {"core": Vector2(0.98, 0.98), "head": Vector2(0.80, 0.62), "arm_r": Vector2(0.58, 1.35), "arm_l": Vector2(0.58, 1.35), "leg_r": Vector2(0.62, 1.42), "leg_l": Vector2(0.62, 1.42), "plate": Vector2(0.92, 1.0), "reactor": Vector2(0.8, 0.8)}

func _figure(parts: Dictionary, left: Dictionary, o: Vector2, half: Vector2, k: float, aimed := "") -> void:
	var a := Vector2(INF, INF)
	var b := -a
	for id in parts:
		var h: Vector2 = SHAPE.get(id, Vector2.ONE) * parts[id].r
		var c := Vector2(-parts[id].c.x, -parts[id].c.y)
		a = Vector2(minf(a.x, c.x - h.x), minf(a.y, c.y - h.y))
		b = Vector2(maxf(b.x, c.x + h.x), maxf(b.y, c.y + h.y))
	var z := minf(half.x * 2.0 / maxf(0.1, b.x - a.x), half.y * 2.0 / maxf(0.1, b.y - a.y))
	for id in ["leg_r", "leg_l", "core", "arm_r", "arm_l", "head", "reactor", "plate"]:
		if not parts.has(id):
			continue
		var x: float = left.get(id, 1.0)
		var c := _worn(x)
		var h: Vector2 = SHAPE.get(id, Vector2.ONE) * parts[id].r * z
		var at := o + (Vector2(-parts[id].c.x, -parts[id].c.y) - (a + b) * 0.5) * z
		var t := Transform2D(0.0, h, 0.0, at)
		if x <= 0.0:                                   # shot off: only a trace of it
			draw_mesh(_plate[1], null, t, Color(RED, 0.22 * k))
			continue
		if id == "plate":
			c = BLUE if x > 0.33 else RED
		else:
			draw_mesh(_plate[0], null, t, Color(c, (0.50 if id != aimed else 0.85) * k))
		draw_mesh(_plate[1], null, t, Color(c if id != aimed else BONE, k))

## Top left: what the cross was on last, piece by piece, so you see what to shoot next.
func _target(e, k: float) -> void:
	if target == null or target_t <= 0.0 or e.jammed:
		return
	var r = target
	var a := k * clampf(target_t * 2.0, 0.0, 1.0)
	var o := Vector2(34, 100) * u
	var h := 112.0 * u
	draw_rect(Rect2(o, Vector2(248 * u, h)), Color(0.01, 0.03, 0.035, 0.42 * a))
	draw_multiline(PackedVector2Array([o, o + Vector2(248 * u, 0), o, o + Vector2(0, 16 * u), o + Vector2(248 * u, 0), o + Vector2(248 * u, 16 * u), o + Vector2(0, h), o + Vector2(248 * u, h), o + Vector2(0, h), o + Vector2(0, h - 16 * u), o + Vector2(248 * u, h), o + Vector2(248 * u, h - 16 * u)]), Color(RED, 0.8 * a), 2.0 * u)
	var left := {}
	for id in r.parts:
		left[id] = r.hp / r.max if id == "core" else clampf(r.parts[id].hp / maxf(1.0, r.parts[id].max), 0.0, 1.0)
	var dead: bool = r.state == "dead"
	if dead:
		for id in left:
			left[id] = 0.0
	_figure(r.parts, left, o + Vector2(50 * u, h * 0.5), Vector2(41, 47) * u, a, e.aim_part if r == e.aim_robot else "")
	var x := o.x + 100 * u
	text(Vector2(x, o.y + 25 * u), str(r.get("name", "")) if r.has("seat") else Data.title(r), 19, Color(BONE, a), HORIZONTAL_ALIGNMENT_LEFT, 140 * u)
	if dead:
		text(Vector2(x, o.y + 58 * u), tr("DESTROYED"), 19, Color(RED, a), HORIZONTAL_ALIGNMENT_LEFT, 140 * u)
		return
	var life: float = r.hp / r.max
	text(Vector2(x, o.y + 57 * u), "%d%%" % ceili(life * 100.0), 27, Color(_worn(life), a))
	text(Vector2(x + 70 * u, o.y + 56 * u), "%d m" % int(r.pos.distance_to(e.pos)), 18, Color(BONE, 0.85 * a))
	_bar(Vector2(x, o.y + 65 * u), 136 * u, 6 * u, life, 10, Color(_worn(life), a))
	var line := ""
	var lc := Color(AMBER, a)
	if r == e.aim_robot and r.parts.has(e.aim_part) and e.aim_part != "core":
		line = part_name(e.aim_part)
		if r.parts[e.aim_part].k > 1.3:
			line += "  ·  " + tr("WEAK SPOT")
		else:
			lc = Color(BONE, 0.9 * a)
	text(Vector2(x, o.y + 95 * u), line, 15, lc, HORIZONTAL_ALIGNMENT_LEFT, 142 * u)

## The dashboard: metal first, then what its three screens show.
func _console(e, k: float) -> void:
	if _dash == null:
		_dash = Cockpit.dash()
		_ring = Cockpit.reticle()
		_plate = Cockpit.plate()
	var at := Vector2(size.x * 0.5, size.y + 4.0 * u) + frame.position * 0.8
	var full := u
	if game._touch() or game.show_pad:                 # smaller where the buttons would lie on it
		u *= clampf((size.x * 0.5 / u - 396.0) / 330.0, 0.70, 1.0)
	draw_mesh(_dash, null, Transform2D(0.0, Vector2.ONE * u, 0.0, at))
	if k > 0.0:
		least = 9
		_screens(e, k, at)
		least = 12
	u = full

func _screens(e, k: float, at: Vector2) -> void:
	# your own suit: armor outside, shield round it, the number below
	var o := at + Cockpit.SUIT * u
	var hp: float = e.hp / e.hp_max
	var low: bool = hp <= 0.35 and fmod(clock, 0.6) < 0.35
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 34:
		var d := Vector2.from_angle(deg_to_rad(132.0 + 276.0 * i / 33.0))
		pts.append_array([o + d * 50 * u, o + d * 57 * u, o + d * 40 * u, o + d * 47 * u])
		var part := (i + 0.5) / 34.0
		cols.append(Color(main if e.quiet > 0.3 else BONE, k) if part < shown.shield else Color(main, 0.13 * k))
		cols.append(Color(_worn(hp) if not low else BONE, k) if part < hp * k else (Color(RED, 0.9 * k) if part < shown.hp else Color(main, 0.13 * k)))
	draw_multiline_colors(pts, cols, 3.2 * u)
	var own := {"core": hp, "head": hp, "leg_r": hp, "leg_l": hp}
	for i in 2:                                        # an arm without rounds is a dead arm
		own["arm_r" if i == 0 else "arm_l"] = 0.2 if _is_dry(e, i) else (minf(hp, 0.5) if e.ammo[i] / e.ammo_max[i] < 0.25 else hp)
	var turned := {}
	for id in Data.BODIES.biped:                       # seen from behind, as you wear it
		var q: Array = Data.BODIES.biped[id]
		turned[id] = {"c": Vector3(-q[0].x, q[0].y, 0), "r": q[1]}
	_figure(turned, own, o + Vector2(0, -9 * u), Vector2(27, 26) * u, k)
	text(o + Vector2(-45, 41) * u, str(ceili(e.hp)), 25, Color(BONE if hp > 0.35 else RED, k), HORIZONTAL_ALIGNMENT_CENTER, 90 * u)
	_sign("shield", o + Vector2(-18, 52) * u, 5.5 * u, Color(main, k))
	text(o + Vector2(-9, 57) * u, str(ceili(e.shield)), 16, Color(main if e.quiet > 0.3 else BONE, k))
	# the heat dial
	o = at + Cockpit.HEAT * u
	var hot: float = clampf(e.heat / 100.0, 0.0, 1.0)
	pts = PackedVector2Array()
	cols = PackedColorArray()
	for i in 25:
		var d := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * i / 24.0))
		pts.append_array([o + d * (29.0 if i % 6 == 0 else 33.0) * u, o + d * 39 * u])
		cols.append(Color(AMBER.lerp(RED, clampf(i / 24.0 * 2.0 - 0.8, 0.0, 1.0)), (1.0 if i / 24.0 <= hot else 0.32) * k))
	draw_multiline_colors(pts, cols, 2.6 * u)
	var tip := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * hot))
	draw_line(o - tip * 8 * u, o + tip * 31 * u, Color(0, 0, 0, 0.5 * k), 5.0 * u)
	draw_line(o - tip * 8 * u, o + tip * 31 * u, Color("ff8a3c") if not e.melted or fmod(clock, 0.3) < 0.15 else BONE, 2.8 * u)
	text(o + Vector2(-32, 38) * u, tr("HEAT"), 13, Color(AMBER if hot < 0.75 else RED, k), HORIZONTAL_ALIGNMENT_CENTER, 64 * u)
	# the table of weapons: rounds, how far they reach (bright when the target is near enough), the bar = ready again
	o = at + (Cockpit.GUNS - Cockpit.GUNS_HALF) * u
	var w := Cockpit.GUNS_HALF.x * 2.0 * u
	text(o + Vector2(10 * u, 17 * u), tr("ARMS"), 13, Color(main, 0.75 * k))
	text(o + Vector2(w - 158 * u, 17 * u), tr("ROUNDS"), 13, Color(main, 0.75 * k), HORIZONTAL_ALIGNMENT_RIGHT, 90 * u)
	text(o + Vector2(w - 88 * u, 17 * u), tr("RANGE"), 13, Color(main, 0.75 * k), HORIZONTAL_ALIGNMENT_RIGHT, 80 * u)
	draw_line(o + Vector2(8, 22) * u, o + Vector2(w - 8 * u, 22 * u), Color(main, 0.5 * k), 1.5 * u)
	for n in 2:
		var i := 1 - n                                 # the left arm on the left button comes first, as you see them
		var g: Dictionary = e.arms[i]
		var y := (41.0 + n * 32.0) * u
		var c := _round_col(e, i)
		var near: bool = e.aim_dist <= g.reach
		text(o + Vector2(10 * u, y), tr(g.name), 16, Color(c, c.a * k), HORIZONTAL_ALIGNMENT_LEFT, w - 106 * u)
		text(o + Vector2(w - 118 * u, y), str(int(e.ammo[i])), 17, Color(c, c.a * k), HORIZONTAL_ALIGNMENT_RIGHT, 50 * u)
		text(o + Vector2(w - 60 * u, y), "%d m" % int(g.reach), 15, Color(GREEN if near else BONE, (0.95 if near else 0.5) * k), HORIZONTAL_ALIGNMENT_RIGHT, 52 * u)
		var ready: float = 1.0 - clampf(e.wait[i] / maxf(0.05, g.gap), 0.0, 1.0) if g.gap >= 0.6 else (0.0 if e.melted else 1.0)
		if _is_dry(e, i):
			ready = 0.0
		draw_line(o + Vector2(10 * u, y + 8 * u), o + Vector2(w - 10 * u, y + 8 * u), Color(main, 0.16 * k), 3.0 * u)
		draw_line(o + Vector2(10 * u, y + 8 * u), o + Vector2(10 * u + (w - 20 * u) * ready, y + 8 * u), Color(main if ready >= 1.0 else AMBER, 0.85 * k), 3.0 * u)

## The drone and the night glasses, under the map: a word, how long it still takes, and its key on a PC.
func _gear(e, k: float) -> void:
	if e.spec.type == "battle" and e.kit.get("drone", "") == "":
		return
	var x := size.x - 300.0 * u
	var y := 252.0 * u
	var keys: bool = not game._touch() and not game._gamepad()
	var on: bool = e.gunner_t > 0.0 or e.medic_t > 0.0 or e.decoy != null or e.scan_t > 0.0
	var c := GREEN if on else (BONE if e.drone_wait <= 0.0 else Color(BONE, 0.55))
	var line: String = tr(Data.drone(e.drone_id()).name)
	if e.drone_wait > 0.0:
		line += "  %d" % ceili(e.drone_wait)
	elif keys:
		line += "  [F]"
	text(Vector2(x, y), line, 19, Color(c, c.a * k), HORIZONTAL_ALIGNMENT_RIGHT, 266 * u)
	if e.night or e.nv:
		text(Vector2(x, y + 25 * u), tr("Night vision") + ("  [V]" if keys else ""), 19, Color(GREEN if e.nv else BONE, k), HORIZONTAL_ALIGNMENT_RIGHT, 266 * u)

## Marks on the robots: a corner bracket round the one you aim at, a line for its life, arrows to those you do not see.
func _foes(e, k: float) -> void:
	var o := size * 0.5
	var ring := minf(size.x, size.y) * 0.36
	var last: bool = e.spec.type in ["clear", "hunt", "boss"] and e.alive() <= 3     # the last ones are always marked
	for r in e.robots:
		if r.state == "dead":
			continue
		var mid3: Vector3 = e.middle(r)
		var d: float = mid3.distance_to(e.pos)
		var at: Vector2 = game.world.spot(mid3)
		var seen := at.x >= 0.0 and at.x <= size.x and at.y >= 0.0 and at.y <= size.y
		var col := RED if r.team == 1 else ICE
		if r.team == 0 and not r.has("seat"):
			continue                                      # what you protect has its own mark (_things)
		if r.hid > 0.5 and e.scan_t <= 0.0:
			continue
		var goal: bool = r.kind == "core" or r.boss or last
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
				_tri(o + dir * ring, dir, (11.0 if not goal else 15.0) * u, Color(col, (0.85 if r.act != "" or goal else 0.5) * k))
			continue
		var px: float = clampf(r.big / maxf(d, 1.0) * size.y / (2.0 * tan(deg_to_rad(game.world.cam.fov * 0.5))) * 1.15, 14.0 * u, size.y * 0.42)
		if r == e.aim_robot or r.boss or r.kind == "core":
			var c := Color(col, (0.95 if r == e.aim_robot else 0.45) * k)
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var p: Vector2 = at + q * px
				draw_line(p, p - Vector2(q.x * px * 0.35, 0), c, 2.4 * u)
				draw_line(p, p - Vector2(0, q.y * px * 0.35), c, 2.4 * u)
		if r.team == 1 and (r == e.aim_robot or r.hp < r.max or r.has("seat")) and not r.boss:
			var w := maxf(px * 1.2, 34.0 * u)
			var y := at.y - px - 9.0 * u
			draw_line(Vector2(at.x - w * 0.5, y), Vector2(at.x + w * 0.5, y), Color(DARK, 0.6 * k), 7 * u)
			draw_line(Vector2(at.x - w * 0.5, y), Vector2(at.x - w * 0.5 + w * r.hp / r.max, y), Color(RED, 0.95 * k), 4 * u)
		if r.kind == "core" or last and d > 40.0 or e.scan_t > 0.0 and not r.sees:
			var y := maxf(at.y - px - 14 * u, 150 * u)
			_sign("x", Vector2(at.x, y - 22 * u), 8.0 * u, Color(RED, 0.9 * k))
			text(Vector2(at.x - 90 * u, y), "%d m" % int(d), 18, Color(RED.lerp(BONE, 0.35), 0.95 * k), HORIZONTAL_ALIGNMENT_CENTER, 180 * u)
		if r == e.locked and r != e.aim_robot and (e.arms[0].kind == "missile" or e.arms[1].kind == "missile"):
			for i in 4:                                  # the missiles want this one
				var a0 := i * PI * 0.5
				var p0 := at + Vector2(cos(a0), sin(a0)) * px * 1.15
				var p1 := at + Vector2(cos(a0 + PI * 0.5), sin(a0 + PI * 0.5)) * px * 1.15
				draw_line(p0, p0.lerp(p1, 0.36), Color(AMBER, 0.7 * k), 2.2 * u)
				draw_line(p1, p1.lerp(p0, 0.36), Color(AMBER, 0.7 * k), 2.2 * u)
	if e.aim_robot == null and e.aim_box >= 0 and e.aim_box < e.map.boxes.size() and e.aim_dist < 130.0:
		var b: Dictionary = e.map.boxes[e.aim_box]
		if not b.gone and b.max < 1e8 and b.hp < b.max:     # this house is coming down
			mid(size.y * 0.5 - 88.0 * u, tr("Bridge") if b.k in ["bridge", "road"] else tr("Building"), 19, Color(BONE, 0.9 * k), 200 * u)
			_bar(Vector2(size.x * 0.5 - 46 * u, size.y * 0.5 - 81.0 * u), 92 * u, 5 * u, b.hp / b.max, 5, YELLOW)
	# a beam is being aimed at you
	for r in e.robots:
		if r.act == "lance" and r.state != "dead" and not (r.at_beacon and e.beacon() != null):
			var fast := 0.14 if r.act_t < 0.5 else 0.34
			mid(size.y * 0.5 + (-140 if task_t > 3.4 else 150) * u, tr("DASH!") if r.act_t < 0.55 else tr("BEAM LOCK"), 34 if r.act_t < 0.55 else 24, RED if fmod(clock, fast) < fast * 0.6 else Color(RED, 0.25))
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

const MINI_R := 78.0

func map_middle() -> Vector2:
	return Vector2(size.x - (MINI_R + 34.0) * u, (MINI_R + 30.0) * u)

func map_reach(e) -> float:
	return 58.0 + float(e.st.get("sight", 0.0)) * 0.7

## What stands on the map (the streets themselves are Mini, one picture that turns).
func _radar(e, k: float) -> void:
	var r := MINI_R * u
	var o := map_middle()
	var far := map_reach(e)
	var pts := PackedVector2Array()
	for i in 41:
		var a := i * TAU / 40.0
		pts.append(o + Vector2(cos(a), sin(a)) * r)
	draw_polyline(pts, Color(main, 0.6 * k), 2.4 * u)
	var rim := PackedVector2Array()                    # a rim of degrees that turns with you, north marked
	for i in 36:
		var d := Vector2.from_angle(i * TAU / 36.0 - PI * 0.5 + e.yaw)
		rim.append_array([o + d * r * 1.03, o + d * r * (1.12 if i % 9 == 0 else 1.07)])
	for q in [0.33, 0.66]:                             # a cross of lines and two rings of dashes: how far
		for i in 16:
			rim.append_array([o + Vector2.from_angle(i * TAU / 16.0) * r * q, o + Vector2.from_angle((i + 0.4) * TAU / 16.0) * r * q])
	draw_multiline(rim, Color(main, 0.5 * k), 1.7 * u)
	var nd := Vector2.from_angle(-PI * 0.5 + e.yaw)
	text(o + nd * r * 0.88 + Vector2(-15, 5) * u, tr("N"), 15, Color(BONE, 0.95 * k), HORIZONTAL_ALIGNMENT_CENTER, 30 * u)
	if e.jammed:
		if fmod(clock, 0.8) < 0.55:
			text(o + Vector2(-r, 8 * u), tr("NO SIGNAL"), 20, Color(RED, k), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
	else:
		var half := deg_to_rad(game.world.cam.fov * size.aspect() * 0.5) * 0.8
		draw_multiline(PackedVector2Array([o, o + Vector2(sin(half), -cos(half)) * r * 0.96, o, o + Vector2(-sin(half), -cos(half)) * r * 0.96]), Color(main, 0.30 * k), 1.6 * u)
		for x in e.robots:
			if x.state == "dead" or x.has("seat") and not x.sees and x.pos.distance_to(e.pos) > 35.0 or x.hid > 0.5 and e.scan_t <= 0.0:
				continue
			var at := _on_map(e, x.pos, o, r, far)
			if x.team == 0 and not x.has("seat"):
				_sign("shield", at, 8.0 * u, Color(BLUE, k))
				continue
			var big: float = (3.0 + (2.4 if x.boss or x.kind == "core" else (1.2 if x.cap else (-1.0 if x.kind == "mite" else 0.0)))) * u
			var c := (YELLOW if x.cap else RED) if x.team == 1 else ICE
			if x.kind == "core":
				_sign("x", at, 6.0 * u, Color(c, k))
			else:
				draw_rect(Rect2(at - Vector2.ONE * (big + 1.4 * u), Vector2.ONE * (big + 1.4 * u) * 2.0), Color(DARK, 0.8 * k))
				draw_rect(Rect2(at - Vector2.ONE * big, Vector2.ONE * big * 2.0), Color(c, k))
		for d in e.drops:
			var at := _on_map(e, d.p, o, r, far)
			var c := YELLOW if d.get("k", "") == "ammo" else GREEN
			draw_line(at - Vector2(4, 0) * u, at + Vector2(4, 0) * u, Color(c, k), 3 * u)
			draw_line(at - Vector2(0, 4) * u, at + Vector2(0, 4) * u, Color(c, k), 3 * u)
		if e.crate != null and (e.scan_t > 0.0 or e.crate.p.distance_to(e.pos) < 45.0):
			draw_rect(Rect2(_on_map(e, e.crate.p, o, r, far) - Vector2.ONE * 4.5 * u, Vector2.ONE * 9.0 * u), Color(YELLOW, k))
		if e.point_i < e.points.size():
			_sign("flower" if e.spec.type == "go" else "flag", _on_map(e, e.points[e.point_i], o, r, far), 8.0 * u, Color(TASKS[e.spec.type][2], k))
	_tri(o, Vector2(0, -1), 7.0 * u, Color(BONE, k))
	if e.spec.type != "battle":
		text(Vector2(o.x - r, o.y + r + 26 * u), str(int(round(shown.score))), 24, Color(BONE, k), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)

func _on_map(e, p: Vector3, o: Vector2, r: float, far: float) -> Vector2:
	return o + (Vector2(p.x - e.pos.x, p.z - e.pos.z).rotated(e.yaw) / far).limit_length(0.93) * r

## Small signs: x = destroy, shield = protect, flower, flag, box.
func _sign(kind: String, at: Vector2, r: float, col: Color) -> void:
	var back := Color(0, 0, 0, 0.6 * col.a)
	match kind:
		"x":
			for w in [[back, 0.75], [col, 0.42]]:
				draw_line(at - Vector2(r, r) * 0.8, at + Vector2(r, r) * 0.8, w[0], r * w[1])
				draw_line(at - Vector2(r, -r) * 0.8, at + Vector2(r, -r) * 0.8, w[0], r * w[1])
		"shield":
			var tone := PackedColorArray([col, col, col, col])
			draw_primitive(PackedVector2Array([at + Vector2(-0.86, -0.9) * r, at + Vector2(0.86, -0.9) * r, at + Vector2(0.80, 0.2) * r, at + Vector2(-0.80, 0.2) * r]), tone, PackedVector2Array())
			draw_primitive(PackedVector2Array([at + Vector2(-0.80, 0.2) * r, at + Vector2(0.80, 0.2) * r, at + Vector2(0, 1.1) * r]), PackedColorArray([col, col, col]), PackedVector2Array())
			draw_line(at + Vector2(0, -0.55) * r, at + Vector2(0, 0.45) * r, back, r * 0.26)
			draw_line(at + Vector2(-0.42, -0.18) * r, at + Vector2(0.42, -0.18) * r, back, r * 0.26)
		"flower":
			for i in 5:
				var d := Vector2.from_angle(i * TAU / 5.0 - PI * 0.5)
				_tri(at + d * r * 0.45, d, r * 0.62, col)
			draw_rect(Rect2(at - Vector2.ONE * r * 0.24, Vector2.ONE * r * 0.48), Color(YELLOW, col.a))
		"flag":
			for q in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
				draw_line(at + q * r, at + Vector2(-q.y, q.x) * r, back, r * 0.55)
			for q in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
				draw_line(at + q * r, at + Vector2(-q.y, q.x) * r, col, r * 0.34)
		"box":
			draw_rect(Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0), back)
			draw_rect(Rect2(at - Vector2.ONE * r * 0.75, Vector2.ONE * r * 1.5), col)

## The band of the compass: 130 degrees of it, with a mark for all that counts.
func _compass(e, k: float) -> void:
	var w := minf(size.x * 0.42, 540.0 * u)
	var y := 40.0 * u
	var half := deg_to_rad(65.0)
	var x0 := size.x * 0.5
	var ticks := PackedVector2Array()
	for i in 24:
		var off := wrapf(i * TAU / 24.0 + e.yaw, -PI, PI)
		if absf(off) < half:
			var x := x0 + off / half * w * 0.5
			ticks.append_array([Vector2(x, y), Vector2(x, y - (11.0 if i % 3 == 0 else 6.0) * u)])
			if i % 3 == 0:
				var a := (1.0 - absf(off) / half * 0.7) * k
				text(Vector2(x - 40 * u, y - 12 * u), tr(["N", "NE", "E", "SE", "S", "SW", "W", "NW"][i / 3]), 18 if i % 6 == 0 else 14, Color(BONE, a), HORIZONTAL_ALIGNMENT_CENTER, 80 * u)
			elif absf(off) > 0.09:                     # every 15 degrees a number, but not under the pointer
				text(Vector2(x - 30 * u, y - 9 * u), str(i * 15), 13, Color(main, (1.0 - absf(off) / half * 0.7) * 0.8 * k), HORIZONTAL_ALIGNMENT_CENTER, 60 * u)
	draw_line(Vector2(x0 - w * 0.5, y + 1.0), Vector2(x0 + w * 0.5, y + 1.0), Color(DARK, 0.5 * k), 5.0 * u)
	draw_line(Vector2(x0 - w * 0.5, y), Vector2(x0 + w * 0.5, y), Color(main, 0.55 * k), 2.0 * u)
	if not ticks.is_empty():
		draw_multiline(ticks, Color(main, 0.8 * k), 2.0 * u)
	_tri(Vector2(x0, y + 7 * u), Vector2(0, -1), 6.0 * u, Color(BONE, k))
	text(Vector2(x0 - 40 * u, y + 27 * u), "%03d" % (int(round(rad_to_deg(wrapf(-e.yaw, 0.0, TAU)))) % 360), 17, Color(main, 0.95 * k), HORIZONTAL_ALIGNMENT_CENTER, 80 * u)
	if e.jammed:
		return
	for r in e.robots:
		if r.state == "dead" or r.has("seat") and not r.sees or r.hid > 0.5 and e.scan_t <= 0.0:
			continue
		if r.team == 0:
			if not r.has("seat"):
				_on_band(e, r.pos, "shield", BLUE, 9.0, w, y, half, k, true)
		elif r.kind == "core":
			_on_band(e, r.pos, "x", RED, 7.0, w, y, half, k, true)
		else:
			_on_band(e, r.pos, "", RED, 5.0 if not r.boss else 9.0, w, y, half, k * clampf(1.3 - r.pos.distance_to(e.pos) / 130.0, 0.3, 1.0), r.boss)
	if _now(e) == "in":
		_on_band(e, _gate(e), "flag", YELLOW, 9.0, w, y, half, k, true)
	elif e.point_i < e.points.size():
		_on_band(e, e.points[e.point_i], TASKS[e.spec.type][3], TASKS[e.spec.type][2], 9.0, w, y, half, k, true)
	if e.crate != null and (e.scan_t > 0.0 or e.crate.p.distance_to(e.pos) < 45.0):
		_on_band(e, e.crate.p, "box", YELLOW, 6.0, w, y, half, k, true)

func _on_band(e, p: Vector3, kind: String, c: Color, r: float, w: float, y: float, half: float, k: float, stay: bool) -> void:
	var off := wrapf(atan2(p.x - e.pos.x, -(p.z - e.pos.z)) + e.yaw, -PI, PI)
	if absf(off) > half:
		if not stay:
			return
		off = half * signf(off) * 1.03                    # behind you: it waits at the end of the band
	var at := Vector2(size.x * 0.5 + off / half * w * 0.5, y + 1.0)
	if kind == "":
		_tri(at + Vector2(0, -3 * u), Vector2(0, 1), r * u, Color(c, k))
	else:
		_sign(kind, at, r * u, Color(c, k))

## The kind of objective; "in" while you are still outside the wall.
func _now(e) -> String:
	return "in" if not e.inside and e.entry >= 0 else str(e.spec.type)

func _gate(e) -> Vector3:
	return e.map.gates[e.entry].in

## The objective in big letters, when it begins.
func _task(e, k: float) -> void:
	var now := _now(e)
	if task_t > 3.4 or not TASKS.has(now):
		return
	var q: Array = TASKS[now]
	var a := clampf(task_t * 5.0, 0.0, 1.0) * clampf((3.4 - task_t) * 2.5, 0.0, 1.0) * k
	var y := size.y * 0.30
	_sign(q[3], Vector2(size.x * 0.5, y - 66 * u), 21.0 * u * (1.0 + 0.5 * maxf(0.0, 0.25 - task_t) * 4.0), Color(q[2], a))
	mid(y, tr(q[0]), 60, Color(q[2], a))
	var what: String = tr(q[1])
	if now in ["boss", "hunt"]:
		for r in e.robots:
			if r.boss and r.state != "dead":
				what = tr(Data.ROBOTS[r.kind].name)
	mid(y + 38 * u, what, 28, Color(BONE, a))

## What you look after, with its life over it; the yellow crate when it is near.
func _things(e, k: float) -> void:
	for r in e.robots:
		if r.team != 0 or r.has("seat") or r.state == "dead":
			continue
		var p: Vector3 = r.pos + Vector3(0, 6.5 if r.kind == "hauler" else 9.0, 0)
		var at := _mark(e, p, "shield", BLUE, k, tr("PROTECT"))
		if at.x >= 0.0:
			var low: bool = r.hp < r.max * 0.5
			_bar(at + Vector2(-46 * u, 14 * u), 92 * u, 7 * u, r.hp / r.max, 8, BLUE if not low else (RED if fmod(clock, 0.5) < 0.3 else AMBER))
	if e.crate != null and (e.scan_t > 0.0 or e.crate.p.distance_to(e.pos) < 34.0):
		_mark(e, e.crate.p + Vector3(0, 2.4, 0), "box", YELLOW, k, tr("CRATE"))

## A sign over something in the world, or an arrow on the ring when it is out of sight. Returns where, or (-1, -1).
func _mark(e, p: Vector3, kind: String, c: Color, k: float, word: String) -> Vector2:
	var d: float = Vector2(p.x - e.pos.x, p.z - e.pos.z).length()
	var at: Vector2 = game.world.spot(p)
	if at.x >= 0.0 and at.x <= size.x and at.y >= 0.0 and at.y <= size.y:
		at.y = maxf(at.y, 176.0 * u)
		_sign(kind, at + Vector2(0, -12 * u), 13.0 * u, Color(c, k))
		text(at + Vector2(-110 * u, -36 * u), "%s  %d m" % [word, int(d)], 19, Color(c, k), HORIZONTAL_ALIGNMENT_CENTER, 220 * u)
		return at
	var to: Vector3 = p - e.pos
	var a: float = atan2(to.x, -to.z) + e.yaw
	var dir := Vector2(sin(a), -cos(a))
	var ring := minf(size.x, size.y) * 0.36
	_tri(size * 0.5 + dir * ring, dir, 17.0 * u, Color(c, k))
	_sign(kind, size * 0.5 + dir * (ring - 30.0 * u), 9.0 * u, Color(c, k))
	text(size * 0.5 + dir * (ring - 58.0 * u) + Vector2(-60 * u, 7 * u), "%d m" % int(d), 18, Color(c, k), HORIZONTAL_ALIGNMENT_CENTER, 120 * u)
	return Vector2(-1, -1)

func _song(k: float) -> void:
	if song_t <= 0.0 or song == "":
		return
	var a := clampf(song_t, 0.0, 1.0) * clampf((7.0 - song_t) * 3.0, 0.0, 1.0) * k
	var o := Vector2(46, 250) * u
	for i in 2:                                          # two notes, drawn
		var x := o.x + i * 11.0 * u
		draw_line(Vector2(x, o.y - 18 * u), Vector2(x, o.y - 2 * u), Color(PINK, a), 2.6 * u)
		draw_line(Vector2(x - 6 * u, o.y - 2 * u), Vector2(x, o.y - 3 * u), Color(PINK, a), 6.0 * u)
	draw_line(Vector2(o.x, o.y - 17 * u), Vector2(o.x + 11 * u, o.y - 19 * u), Color(PINK, a), 4.0 * u)
	text(o + Vector2(24, 0) * u, song, 20, Color(BONE, a), HORIZONTAL_ALIGNMENT_LEFT, 300 * u)
	if not game._touch() and not game._gamepad():
		text(o + Vector2(24, 22) * u, tr("N: next song   B: play it less"), 14, Color(BONE, 0.7 * a), HORIZONTAL_ALIGNMENT_LEFT, 300 * u)

# ------------------------------------------------ through the eyes of a drone

func _frame_marks(c: Color) -> void:
	var m := Vector2(70, 56) * u
	for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p := Vector2(lerpf(m.x, size.x - m.x, q.x), lerpf(m.y, size.y - m.y, q.y))
		var d := Vector2(1.0 - 2.0 * q.x, 1.0 - 2.0 * q.y)
		draw_line(p, p + Vector2(d.x * 70 * u, 0), c, 3.0 * u)
		draw_line(p, p + Vector2(0, d.y * 50 * u), c, 3.0 * u)

func _wasp_view(e) -> void:
	var o := size * 0.5
	_frame_marks(Color(AMBER, 0.8))
	for r in e.robots:
		if r.state == "dead":
			continue
		var at: Vector2 = game.world.spot(e.middle(r))
		if at.x < 0.0 or at.x > size.x or at.y < 0.0 or at.y > size.y:
			continue
		var d: float = e.middle(r).distance_to(e.wasp.p)
		var c := RED if r.team == 1 else BLUE
		var h := clampf(r.big / maxf(d, 1.0) * size.y * 0.6, 9.0 * u, size.y * 0.4)
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_line(at + q * h, at + q * h - Vector2(q.x * h * 0.4, 0), Color(c, 0.9), 2.2 * u)
			draw_line(at + q * h, at + q * h - Vector2(0, q.y * h * 0.4), Color(c, 0.9), 2.2 * u)
		text(at + Vector2(-60 * u, -h - 6 * u), "%d m" % int(d), 16, Color(c.lerp(BONE, 0.4), 0.95), HORIZONTAL_ALIGNMENT_CENTER, 120 * u)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		draw_line(o + d * 14 * u, o + d * 34 * u, AMBER, 2.6 * u)
	draw_line(o - Vector2(1.6, 0) * u, o + Vector2(1.6, 0) * u, AMBER, 3.4 * u)
	mid(92 * u, tr("WASP"), 34, AMBER)
	var left: float = clampf(e.wasp.t / 9.0, 0.0, 1.0)
	var w := minf(size.x * 0.34, 400.0 * u)
	_bar(Vector2((size.x - w) * 0.5, 106 * u), w, 9 * u, left, 18, AMBER if left > 0.3 else RED)
	mid(size.y - 78 * u, tr("Steer it into them. FIRE blows it up now."), 22, BONE)

func _eagle_view(e) -> void:
	_frame_marks(Color(main, 0.8))
	mid(92 * u, tr("EAGLE"), 34, main)
	var n := 0
	for r in e.robots:
		if r.state == "dead":
			continue
		var at: Vector2 = game.world.spot(r.pos)
		if at.x < 0.0:
			continue
		if r.team == 0:
			_sign("shield", at, 13.0 * u, BLUE)
			continue
		n += 1
		if r.kind == "core":
			_sign("x", at, 12.0 * u, RED)
			continue
		var h: float = (7.0 + 5.0 * r.size) * u
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_line(at + q * h, at + q * h - Vector2(q.x * h * 0.7, 0), RED, 2.6 * u)
			draw_line(at + q * h, at + q * h - Vector2(0, q.y * h * 0.7), RED, 2.6 * u)
	if e.crate != null:
		var at: Vector2 = game.world.spot(e.crate.p)
		_sign("box", at, 9.0 * u, YELLOW)
		text(at + Vector2(-80 * u, -16 * u), tr("CRATE"), 17, YELLOW, HORIZONTAL_ALIGNMENT_CENTER, 160 * u)
	if e.point_i < e.points.size():
		_sign(TASKS[e.spec.type][3], game.world.spot(e.points[e.point_i]), 13.0 * u, TASKS[e.spec.type][2])
	_tri(game.world.spot(e.pos), Vector2(0, -1), 14.0 * u, BONE)
	mid(size.y - 104 * u, tr("%d machines on the field") % n, 24, BONE)
	mid(size.y - 76 * u, tr("They stay marked for a while. Launch again to come back."), 18, Color(BONE, 0.8))

func _goal(e, k: float) -> void:
	var y := 94.0 * u
	var line := ""
	var clock_ := "%d:%02d" % [int(ceil(e.hold_t)) / 60, int(ceil(e.hold_t)) % 60]
	match _now(e):
		"in":
			line = tr(Data.WAYS_IN[e.entry].name) + "  %d m" % int(Vector2(_gate(e).x - e.pos.x, _gate(e).z - e.pos.z).length())
		"clear":
			line = tr("Wave %d / %d") % [clampi(e.wave + 1, 1, e.spec.waves.size()), e.spec.waves.size()]
			if e.wave >= 0:
				line += "  ·  " + tr("%d left") % e.alive()
		"hold":
			line = tr("Beacon") + "  " + clock_
		"escort":
			line = tr("Hauler") + "  " + tr("%d m to go") % int(maxf(0.0, (e.route.size() - 1 - e.route_i) * Map.CELL))
		"cores":
			line = tr("Reactors left: %d") % e.cores_left()
		"survival":
			line = tr("Wave %d") % maxi(1, e.wave + 1)
		"go":
			line = tr("Rustblooms: %d / %d") % [e.point_i, e.points.size()]
		"run":
			line = tr("Lights: %d / %d") % [e.point_i, e.points.size()] + "  " + clock_
		"battle":
			var s := int(ceil(e.left))
			line = "%d:%02d" % [s / 60, s % 60]
			_table(e, k, y + 34.0 * u)
	var big: Array = []
	for r in e.robots:
		if r.boss and r.state != "dead" and r.state != "drop":
			big.append(r)
	if TASKS.has(_now(e)):                               # the word for what to do, then how far it is
		var q: Array = TASKS[_now(e)]
		var word: String = tr(q[0])
		var fs := int(24 * u)
		var wa := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var wb := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (size.x - wa - wb - 40.0 * u) * 0.5
		_sign(q[3], Vector2(x + 8 * u, y - 8 * u), 9.0 * u, Color(q[2], k))
		text(Vector2(x + 24 * u, y), word, 24, Color(q[2], k))
		text(Vector2(x + wa + 40 * u, y), line, 24, Color(BONE, 0.95 * k))
		y += 22.0 * u
		if e.goals.size() > 1 and e.mission >= 0:
			mid(y, tr("Objective %d / %d") % [e.stage + 1, e.goals.size()], 16, Color(BONE, 0.7 * k), size.x * 0.40)
			y += 14.0 * u
	elif line != "":
		mid(y, line, 25, Color(BONE, 0.95 * k), size.x * 0.44)
		y += 14.0 * u
	for r in big:
		var w := minf(size.x * 0.36, 420.0 * u)
		mid(y + 8 * u, tr(Data.ROBOTS[r.kind].name).to_upper(), 21, Color(BONE, k), w)
		_bar(Vector2((size.x - w) * 0.5, y + 15 * u), w, 9 * u, r.hp / r.max, 20, RED)
		y += 42.0 * u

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

## A walk or a run: where the next bloom or light is.
func _light(e, k: float) -> void:
	if _now(e) == "in":
		_mark(e, _gate(e) + Vector3(0, 5.0, 0), "flag", YELLOW, k, tr("REACH"))
		return
	if not e.spec.type in ["run", "go"] or e.point_i >= e.points.size() or e.over:
		return
	var q: Array = TASKS[e.spec.type]
	_mark(e, e.points[e.point_i] + Vector3(0, 3.6, 0), q[3], q[2], k, tr(q[0]))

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
	var y := size.y - 168.0 * u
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
	var _mesh: ArrayMesh

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:                              # one ready-made mesh (techwars_cockpit.gd), made anew only for a new size
		_mesh = Cockpit.frame(size.x, size.y, minf(size.y / 720.0, size.x / 1000.0))      # kept: a mesh let go is not drawn
		draw_mesh(_mesh, null)

## The streets round you, turning with you: one picture of the field, cut round by a shader.
class Mini extends Control:
	var hud
	var old := true
	var tex: ImageTexture
	var _gone := -1
	var _map = null

	const CODE := """
shader_type canvas_item;
uniform sampler2D field : filter_linear, repeat_disable;
uniform vec2 at;
uniform float yaw;
uniform float reach;
uniform float jam;
uniform vec4 tint : source_color;
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	if (d > 1.0) discard;
	float s = sin(yaw), c = cos(yaw);
	vec2 w = vec2(q.x * c + q.y * s, -q.x * s + q.y * c);
	vec2 uv = at + w * reach;
	vec4 m = texture(field, uv);
	float in_it = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec3 col = mix(vec3(0.02, 0.025, 0.03), m.rgb, in_it);
	float n = fract(sin(dot(floor(q * 38.0) + floor(TIME * 14.0), vec2(12.98, 78.23))) * 43758.5);
	col = mix(col, vec3(n * 0.45), jam);
	COLOR = vec4(col + tint.rgb * 0.05, 0.74 - 0.20 * smoothstep(0.8, 1.0, d));
}
"""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = CODE
		material = m

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

	func follow(e) -> void:
		var r: float = MINI_R * hud.u
		if size.x != r * 2.0:
			size = Vector2.ONE * r * 2.0
			queue_redraw()
		position = hud.map_middle() - Vector2.ONE * r
		if old or _map != e.map or _gone != e.map.fell.size():
			_paint(e.map, Color(hud.main))
			_map = e.map
			_gone = e.map.fell.size()
			old = false
		var all := Map.HALF * 2.0
		material.set_shader_parameter("at", Vector2(e.pos.x + Map.HALF, e.pos.z + Map.HALF) / all)
		material.set_shader_parameter("yaw", e.yaw)
		material.set_shader_parameter("reach", hud.map_reach(e) / all)
		material.set_shader_parameter("jam", 1.0 if e.jammed else 0.0)

	func _paint(map, tint: Color) -> void:
		var n := 512
		var q := n / (Map.HALF * 2.0)
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		img.fill(Color("171b1d"))
		if absf(map.canal) < Map.HALF:
			img.fill_rect(Rect2i(0, int((map.canal - Map.BANK + Map.HALF) * q), n, int(Map.BANK * 2.0 * q)), Color("8a3a12") if map.hot else Color("1d4a66"))
		for b in map.boxes:
			if b.gone:
				continue
			var c := Color("4a4038") if b.k in ["rubble", "log"] else (Color("59646a") if b.k in ["bridge", "road"] else tint.darkened(0.62).lerp(tint, clampf(b.b.y / 50.0, 0.0, 0.45)))
			var box := Rect2i(Vector2i(Vector2(b.a.x + Map.HALF, b.a.z + Map.HALF) * q), Vector2i((Vector2(b.b.x - b.a.x, b.b.z - b.a.z) * q).ceil()))
			img.fill_rect(box, c)
		tex = ImageTexture.create_from_image(img)
		material.set_shader_parameter("field", tex)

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

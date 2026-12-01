extends RefCounted

## Water Flow (own levels and rules, 2026-11-30): draw lines with your finger
## to steer the water from the tap into the glass. Press Pour, the tap lets
## out drops, and the glass must fill to the line. Ink is limited; less ink =
## more stars. Some levels have walls, a second glass or a blocker.
## World: 600 x 900 units. Pure logic.

const W := 600.0
const H := 900.0
const DROP_R := 7.0
const GRAVITY := 900.0
const DROPS := 160
const POUR_RATE := 60.0      # drops per second
const LINE_T := 6.0          # half thickness of a drawn line
const BOUNCE := 0.15
const FRICTION := 0.995

## Levels: tap [x, y], glass [x_centre, y_bottom, width, height], walls [[x0,y0,x1,y1], ...]
## (thick segments), need (fraction of DROPS in the glass), ink (max line length).
const LEVELS := [
	{"tap": [120, 120], "glass": [460, 860, 120, 130], "walls": [], "need": 0.21, "ink": 900},
	{"tap": [300, 100], "glass": [120, 860, 120, 130], "walls": [[200, 420, 600, 420]], "need": 0.21, "ink": 900},
	{"tap": [480, 100], "glass": [480, 860, 120, 130], "walls": [[380, 380, 600, 380]], "need": 0.21, "ink": 900},
	{"tap": [300, 90], "glass": [300, 860, 110, 140], "walls": [[150, 350, 450, 350]], "need": 0.21, "ink": 900},
	{"tap": [80, 100], "glass": [520, 600, 110, 120], "walls": [[400, 600, 600, 600]], "need": 0.18, "ink": 1000},
	{"tap": [300, 90], "glass": [300, 860, 100, 140], "walls": [[200, 300, 300, 420], [300, 420, 400, 300], [100, 650, 250, 650], [350, 650, 500, 650]], "need": 0.19, "ink": 1000},
	{"tap": [520, 90], "glass": [300, 860, 100, 130], "walls": [[200, 250, 200, 750], [400, 250, 400, 750]], "need": 0.17, "ink": 1100},
	{"tap": [300, 90], "glass": [530, 420, 100, 110], "walls": [[0, 600, 600, 600]], "need": 0.15, "ink": 1000},
	{"tap": [300, 90], "glass": [80, 860, 100, 130], "walls": [[0, 420, 260, 420], [340, 420, 600, 420], [150, 650, 600, 650]], "need": 0.17, "ink": 1200},
	{"tap": [300, 90], "glass": [300, 860, 90, 140], "walls": [[120, 250, 260, 330], [480, 250, 340, 330], [60, 500, 260, 560], [540, 500, 340, 560]], "need": 0.17, "ink": 1000},
	{"tap": [520, 90], "glass": [300, 520, 100, 110], "walls": [[150, 640, 450, 640], [300, 150, 300, 350]], "need": 0.15, "ink": 1100},
	{"tap": [80, 90], "glass": [520, 420, 90, 110], "walls": [[200, 250, 200, 600], [400, 400, 400, 900]], "need": 0.13, "ink": 1300},
	{"tap": [300, 90], "glass": [100, 600, 100, 110], "walls": [[0, 700, 600, 700], [250, 300, 350, 300]], "need": 0.15, "ink": 1000},
	{"tap": [80, 90], "glass": [300, 860, 100, 130], "walls": [[200, 200, 200, 500], [400, 350, 400, 700], [0, 650, 150, 650]], "need": 0.17, "ink": 1200},
	{"tap": [80, 90], "glass": [80, 860, 100, 130], "walls": [[200, 150, 200, 800], [0, 450, 120, 450]], "need": 0.17, "ink": 1400},
	{"tap": [300, 90], "glass": [300, 600, 100, 110], "walls": [[150, 720, 450, 720], [100, 300, 250, 300], [350, 300, 500, 300]], "need": 0.15, "ink": 1100},
	{"tap": [500, 90], "glass": [300, 860, 90, 130], "walls": [[380, 200, 380, 520], [220, 300, 220, 700], [0, 750, 150, 750], [450, 750, 600, 750]], "need": 0.16, "ink": 1400},
	{"tap": [300, 90], "glass": [100, 450, 90, 110], "walls": [[0, 560, 400, 560], [300, 200, 600, 200], [200, 250, 200, 380]], "need": 0.13, "ink": 1200},
	{"tap": [520, 90], "glass": [520, 520, 90, 110], "walls": [[380, 150, 380, 600], [380, 640, 600, 640]], "need": 0.13, "ink": 1300},
	{"tap": [80, 90], "glass": [300, 860, 80, 130], "walls": [[0, 250, 220, 250], [380, 250, 600, 250], [0, 500, 220, 500], [380, 500, 600, 500], [150, 720, 230, 720], [370, 720, 450, 720]], "need": 0.14, "ink": 1300},
	{"tap": [300, 90], "glass": [520, 860, 90, 130], "walls": [[200, 150, 200, 450], [400, 300, 400, 650], [0, 600, 300, 600]], "need": 0.16, "ink": 1500},
	{"tap": [300, 90], "glass": [300, 860, 80, 130], "walls": [[100, 200, 260, 280], [500, 200, 340, 280], [0, 420, 220, 420], [380, 420, 600, 420], [100, 600, 260, 680], [500, 600, 340, 680]], "need": 0.14, "ink": 1500},
	# ---- levels 23-44: generated and solved by tools/gen_water_flow.gd (owner 2026-11-30: more levels) ----
	{"tap": [300, 90], "glass": [330, 533, 108, 120], "walls": [[289, 544, 556, 565], [73, 607, 253, 640]], "need": 0.17, "ink": 800},
	{"tap": [300, 90], "glass": [354, 627, 110, 120], "walls": [[95, 221, 248, 185], [122, 722, 425, 689], [208, 627, 443, 602]], "need": 0.18, "ink": 800},
	{"tap": [300, 90], "glass": [345, 667, 111, 120], "walls": [[318, 406, 599, 378], [324, 253, 324, 383]], "need": 0.18, "ink": 800},
	{"tap": [300, 90], "glass": [371, 602, 87, 120], "walls": [[364, 400, 600, 372], [327, 293, 585, 239], [319, 671, 600, 685]], "need": 0.14, "ink": 800},
	{"tap": [300, 90], "glass": [267, 725, 114, 120], "walls": [[292, 167, 292, 412], [252, 292, 252, 482], [275, 160, 275, 264]], "need": 0.18, "ink": 800},
	{"tap": [300, 90], "glass": [452, 717, 101, 120], "walls": [[422, 164, 422, 352], [295, 689, 562, 646], [327, 280, 600, 298], [183, 733, 394, 697]], "need": 0.16, "ink": 800},
	{"tap": [80, 90], "glass": [330, 728, 89, 120], "walls": [[150, 739, 301, 727], [426, 83, 426, 260], [352, 249, 539, 274], [359, 472, 600, 518]], "need": 0.14, "ink": 800},
	{"tap": [80, 90], "glass": [442, 650, 93, 120], "walls": [[380, 65, 380, 306], [312, 717, 522, 708], [177, 551, 470, 544]], "need": 0.15, "ink": 800},
	{"tap": [80, 90], "glass": [197, 860, 106, 120], "walls": [[303, 528, 303, 686], [218, 657, 484, 611], [311, 754, 574, 722]], "need": 0.17, "ink": 900},
	{"tap": [300, 90], "glass": [279, 860, 100, 120], "walls": [[269, 692, 443, 719], [337, 417, 600, 427]], "need": 0.16, "ink": 900},
	{"tap": [520, 90], "glass": [373, 843, 104, 120], "walls": [[64, 587, 237, 565], [37, 259, 223, 247], [183, 379, 475, 337]], "need": 0.17, "ink": 950},
	{"tap": [520, 90], "glass": [338, 860, 91, 120], "walls": [[360, 163, 360, 336], [385, 11, 385, 227]], "need": 0.15, "ink": 950},
	{"tap": [80, 90], "glass": [378, 835, 85, 120], "walls": [[331, 235, 331, 448], [269, 350, 506, 328]], "need": 0.14, "ink": 950},
	{"tap": [520, 90], "glass": [287, 860, 98, 120], "walls": [[68, 421, 283, 398], [208, 97, 208, 290]], "need": 0.16, "ink": 1000},
	{"tap": [520, 90], "glass": [338, 860, 96, 120], "walls": [[353, 267, 353, 451], [124, 514, 429, 550]], "need": 0.15, "ink": 1000},
	{"tap": [520, 90], "glass": [216, 860, 114, 120], "walls": [[285, 669, 506, 689], [298, 311, 298, 487], [273, 52, 273, 262]], "need": 0.18, "ink": 1050},
	{"tap": [80, 90], "glass": [487, 860, 86, 120], "walls": [[267, 248, 534, 239], [223, 436, 223, 568]], "need": 0.14, "ink": 1050},
	{"tap": [300, 90], "glass": [100, 860, 91, 120], "walls": [[177, 487, 177, 587], [285, 147, 285, 265]], "need": 0.15, "ink": 1100},
	{"tap": [80, 90], "glass": [476, 860, 115, 120], "walls": [[372, 316, 372, 547], [331, 634, 536, 659]], "need": 0.18, "ink": 1150},
	{"tap": [520, 90], "glass": [175, 860, 85, 120], "walls": [[169, 608, 339, 549], [371, 489, 600, 449]], "need": 0.14, "ink": 1150},
	{"tap": [520, 90], "glass": [211, 860, 96, 120], "walls": [[389, 318, 389, 492], [323, 388, 600, 377]], "need": 0.15, "ink": 1150},
	{"tap": [80, 90], "glass": [499, 852, 102, 120], "walls": [[277, 449, 277, 659], [237, 684, 458, 673], [368, 314, 368, 501]], "need": 0.16, "ink": 1350},
]

var level := 0
var lines: Array = []        # drawn polylines (PackedVector2Array)
var ink_used := 0.0
var drops: Array = []        # [pos, vel] pairs as Vector2 x2
var released := 0
var pouring := false
var pour_t := 0.0
var settle_t := 0.0
var finished := false
var won := false

func load_level(i: int) -> void:
	level = clampi(i, 0, LEVELS.size() - 1)
	lines.clear()
	ink_used = 0.0
	reset_water()

func reset_water() -> void:
	drops.clear()
	released = 0
	pouring = false
	pour_t = 0.0
	settle_t = 0.0
	finished = false
	won = false

func spec() -> Dictionary:
	return LEVELS[level]

func ink_left() -> float:
	return maxf(0.0, float(spec().ink) - ink_used)

## Adds a line (clipped to the ink left); returns the length used.
func add_line(pts: PackedVector2Array) -> float:
	if pouring or pts.size() < 2:
		return 0.0
	var out := PackedVector2Array([pts[0]])
	var used := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i].distance_to(out[-1])
		if used + seg > ink_left():
			break
		used += seg
		out.append(pts[i])
	if out.size() >= 2:
		lines.append(out)
		ink_used += used
	return used

func undo_line() -> void:
	if pouring or lines.is_empty():
		return
	var l: PackedVector2Array = lines.pop_back()
	for i in range(1, l.size()):
		ink_used -= l[i].distance_to(l[i - 1])
	ink_used = maxf(0.0, ink_used)

func pour() -> void:
	if not pouring:
		pouring = true

## The glass as three thick segments (left wall, bottom, right wall).
func glass_segs() -> Array:
	var g: Array = spec().glass
	var cx: float = g[0]
	var by: float = g[1]
	var hw: float = g[2] / 2.0
	var gh: float = g[3]
	return [[Vector2(cx - hw - 8, by - gh), Vector2(cx - hw, by)], [Vector2(cx - hw, by), Vector2(cx + hw, by)], [Vector2(cx + hw, by), Vector2(cx + hw + 8, by - gh)]]

func in_glass(p: Vector2) -> bool:
	var g: Array = spec().glass
	return absf(p.x - float(g[0])) < float(g[2]) / 2.0 + 4.0 and p.y > float(g[1]) - float(g[3]) and p.y < float(g[1])

func count_in_glass() -> int:
	var n := 0
	for d in drops:
		if in_glass(d[0]):
			n += 1
	return n

func fill() -> float:
	return float(count_in_glass()) / (float(DROPS) * float(spec().need))

func _all_segs() -> Array:
	var out: Array = []
	for w in spec().walls:
		out.append([Vector2(w[0], w[1]), Vector2(w[2], w[3]), 9.0])
	for gs in glass_segs():
		out.append([gs[0], gs[1], 5.0])
	for l in lines:
		for i in range(1, l.size()):
			out.append([l[i - 1], l[i], LINE_T])
	return out

func step(dt: float) -> void:
	if not pouring or finished:
		return
	var segs := _all_segs()
	var tap: Array = spec().tap
	pour_t += dt
	while released < DROPS and released < int(pour_t * POUR_RATE):
		# [2026-12-01] a tighter jet (was x +-6, vx +-20, vy 60) so the pour reads as one stream
		drops.append([Vector2(float(tap[0]) + randf_range(-2, 2), float(tap[1]) + 20.0), Vector2(randf_range(-8, 8), 80.0)])
		released += 1
	var sub := 2
	var h := dt / sub
	for _s in sub:
		for d in drops:
			d[1] += Vector2(0, GRAVITY * h)
			d[1] *= FRICTION
			d[0] += d[1] * h
			for sg in segs:
				var q := Geometry2D.get_closest_point_to_segment(d[0], sg[0], sg[1])
				var diff: Vector2 = d[0] - q
				var dist := diff.length()
				var minr: float = DROP_R + float(sg[2])
				if dist < minr and dist > 0.0001:
					var nn := diff / dist
					d[0] = q + nn * minr
					var vn: float = d[1].dot(nn)
					if vn < 0.0:
						d[1] -= (1.0 + BOUNCE) * vn * nn
		_separate()
	drops = drops.filter(func(d): return d[0].y < H + 40.0 and d[0].x > -40.0 and d[0].x < W + 40.0)
	if released >= DROPS:
		var moving := 0
		for d in drops:
			if d[1].length() > 40.0 and not in_glass(d[0]):
				moving += 1
		settle_t = settle_t + dt if moving < 4 else 0.0
		if settle_t > 1.0 or pour_t > 14.0:
			finished = true
			won = fill() >= 1.0

## Drops push each other apart (a coarse grid keeps it cheap).
func _separate() -> void:
	var cell := DROP_R * 2.0
	var grid := {}
	for i in drops.size():
		var p: Vector2 = drops[i][0]
		var k := Vector2i(int(p.x / cell), int(p.y / cell))
		if not grid.has(k):
			grid[k] = []
		grid[k].append(i)
	for i in drops.size():
		var p: Vector2 = drops[i][0]
		var k := Vector2i(int(p.x / cell), int(p.y / cell))
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var kk := k + Vector2i(dx, dy)
				if not grid.has(kk):
					continue
				for j in grid[kk]:
					if j <= i:
						continue
					var diff: Vector2 = drops[j][0] - drops[i][0]
					var dd := diff.length()
					if dd < DROP_R * 2.0 and dd > 0.0001:
						var push := diff / dd * (DROP_R * 2.0 - dd) * 0.5
						drops[i][0] -= push
						drops[j][0] += push

## Stars: 3 with at most half the ink, 2 with at most 80%, 1 otherwise.
func stars() -> int:
	var k := ink_used / float(spec().ink)
	return 3 if k <= 0.5 else (2 if k <= 0.8 else 1)

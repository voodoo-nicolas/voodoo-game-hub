extends SceneTree

## Water Flow solvability check: for every level a bot searches a downhill path on a
## coarse grid from under the tap to above the glass (keeping clear of walls), draws
## it as one ink line within the level's ink, pours and must fill the glass.
##   godot --headless --path . --script res://tools/test_water_flow.gd [first] [last]

const E = preload("res://scripts/games/water_flow/water_flow_engine.gd")
const CELL := 30.0

func _init() -> void:
	if " ".join(OS.get_cmdline_args()).contains("gen_water_flow"):
		return   # used as a library by gen_water_flow.gd
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args().slice(OS.get_cmdline_args().find("--script") + 2)
	var first := int(args[0]) if args.size() > 0 else 0
	var last := int(args[1]) if args.size() > 1 else E.LEVELS.size() - 1
	var fails := 0
	for i in range(first, last + 1):
		if E.LEVELS[i].has("glasses"):
			continue   # several glasses / liquids: tools/test_water_flow_multi.gd checks those
		var res := _solve(i)
		print("level %d: %s" % [i + 1, res])
		if not res.begins_with("ok"):
			fails += 1
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)

func _clear(e, p: Vector2, r: float) -> bool:
	if p.x < r or p.x > E.W - r or p.y > E.H - r:
		return false
	for w in e.spec().walls:
		var q := Geometry2D.get_closest_point_to_segment(p, Vector2(w[0], w[1]), Vector2(w[2], w[3]))
		if q.distance_to(p) < r + 9.0:
			return false
	for gs in e.glass_segs():
		if Geometry2D.get_closest_point_to_segment(p, gs[0], gs[1]).distance_to(p) < r:
			return false
	return true

func _seg_clear(e, a: Vector2, b: Vector2, r: float) -> bool:
	var n := int(a.distance_to(b) / 8.0) + 1
	for k in n + 1:
		if not _clear(e, a.lerp(b, float(k) / n), r):
			return false
	return true

## Downhill paths (each step goes down one row and 0..2 columns sideways), best = shortest.
func _paths(e, start: Vector2, goal: Vector2) -> Array:
	var out: Array = []
	var frontier := [[start]]
	var seen := {}
	while not frontier.is_empty() and out.size() < 6:
		var path: Array = frontier.pop_front()
		var p: Vector2 = path[-1]
		if p.y >= goal.y - CELL * 0.5 and absf(p.x - goal.x) <= CELL:
			out.append(path)
			continue
		if p.y > goal.y:
			continue
		var opts: Array = []
		for dx in [-3, -2, -1, 0, 1, 2, 3]:
			var q := p + Vector2(dx * CELL, CELL)
			var key := Vector2i(int(q.x / CELL), int(q.y / CELL))
			if seen.get(key, 0) >= 2 or not _seg_clear(e, p, q, 22.0):
				continue
			opts.append([absf((q.x - goal.x)) - absf(p.x - goal.x), q, key])
		opts.sort_custom(func(a, b): return a[0] < b[0])
		for o in opts:
			seen[o[2]] = seen.get(o[2], 0) + 1
			frontier.append(path + [o[1]])
	return out

func _len(c: Array) -> float:
	var l := 0.0
	for k in range(1, c.size()):
		l += (c[k] as Vector2).distance_to(c[k - 1])
	return l

## Every segment goes downhill (at least ~8 degrees) and keeps clear of walls.
func _ok_path(e, c: Array) -> bool:
	for k in range(1, c.size()):
		var a: Vector2 = c[k - 1]
		var b: Vector2 = c[k]
		if b.y - a.y < absf(b.x - a.x) * 0.15 or not _seg_clear(e, a, b, 20.0):
			return false
	return true

var custom := {}

class Custom extends "res://scripts/games/water_flow/water_flow_engine.gd":
	var lv := {}
	func spec() -> Dictionary:
		return lv

## Solves a level dictionary that is not in LEVELS; "" if the bot finds no way.
func solve_spec(lv: Dictionary) -> String:
	var e := Custom.new()
	e.lv = lv
	e.load_level(0)
	var g: Array = lv.glass
	var tap := Vector2(lv.tap[0], lv.tap[1])
	for gx in [-0.35, 0.35, 0.0]:
		var r := _try_goal(e, -1, lv, tap, Vector2(float(g[0]) + gx * float(g[2]), float(g[1]) - float(g[3]) - 25.0))
		if r != "" and int(r.get_slice("ink ", 1).get_slice(" ", 0)) <= int(float(lv.ink) * 0.7):
			return r
	return ""

func _solve(i: int) -> String:
	var e = E.new()
	e.load_level(i)
	var s: Dictionary = e.spec()
	var g: Array = s.glass
	var tap := Vector2(s.tap[0], s.tap[1])
	for gx in [-0.35, 0.35, 0.0]:
		var r := _try_goal(e, i, s, tap, Vector2(float(g[0]) + gx * float(g[2]), float(g[1]) - float(g[3]) - 25.0))
		if r != "":
			return r
	# [2026-12-01] walls are solid now (water used to slip through the glass side):
	# also try ramps whose end dips into the glass mouth, as a player would draw them
	for gx in [0.0, -0.2, 0.2]:
		var r := _try_goal(e, i, s, tap, Vector2(float(g[0]) + gx * float(g[2]), float(g[1]) - float(g[3]) + 5.0))
		if r != "":
			return r
	return "NO SOLUTION FOUND"

func _try_goal(e, i: int, s: Dictionary, tap: Vector2, goal: Vector2) -> String:
	for sx in [0.0, -30.0, 30.0]:
		var start := tap + Vector2(sx, 70.0)
		if not _clear(e, start, 20.0):
			continue
		var cands: Array = [[start, goal]]
		for wx in range(30, int(E.W), 45):
			for wy in range(int(start.y) + 30, int(goal.y), 45):
				var wp := Vector2(wx, wy)
				cands.append([start, wp, goal])
		cands = cands.filter(func(c): return _ok_path(e, c))
		cands.sort_custom(func(a, b): return _len(a) < _len(b))
		for path in cands.slice(0, 12):
			# The line runs under the path, so the water rolls on it.
			var pts := PackedVector2Array()
			for p in path:
				pts.append(p + Vector2(0, 22.0))
			var length := 0.0
			for k in range(1, pts.size()):
				length += pts[k].distance_to(pts[k - 1])
			if length > float(s.ink):
				continue
			e.load_level(maxi(i, 0))
			e.add_line(pts)
			e.pour()
			var t := 0
			while not e.finished and t < 1200:
				e.step(1.0 / 60.0)
				t += 1
			if e.won:
				return "ok (ink %d of %d, %d in glass)" % [int(length), int(s.ink), e.count_in_glass()]
	return ""

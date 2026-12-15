extends SceneTree

## Water Flow: (1) layout lint for every level: no wall, gate or plate may cut through a glass or sit on a
## tap (level 30 once had a shelf through its glass); (2) every level with a "sol" entry (the drawn lines, in
## world units) is played three times with different random pours and must be won.
##   godot --headless --path . --script res://tools/test_water_flow_sol.gd [first] [last]

const E = preload("res://scripts/games/water_flow/water_flow_engine.gd")

func _init() -> void:
	var fails := 0
	for i in E.LEVELS.size():
		var e = E.new()
		e.load_level(i)
		for msg in _lint(e):
			print("level %d: LINT %s" % [i + 1, msg])
			fails += 1
	for i in E.LEVELS.size():
		var sp: Dictionary = E.LEVELS[i]
		if not sp.has("sol"):
			continue
		var worst := INF
		var bad := ""
		for sd in [1, 2, 3]:
			seed(sd)
			var e = E.new()
			e.load_level(i)
			for l in sp.sol:
				var pts := PackedVector2Array()
				for q in l:
					pts.append(Vector2(q[0], q[1]))
				e.add_line(pts)
			e.pour()
			var t := 0.0
			while not e.finished and t < 20.0:
				e.step(1.0 / 30.0)
				t += 1.0 / 30.0
			worst = minf(worst, e.fill())
			if not e.won:
				bad = " FAIL seed %d fill %d%%" % [sd, int(e.fill() * 100.0)]
		print("level %d: worst fill %d%%%s" % [i + 1, int(worst * 100.0), bad])
		if bad != "":
			fails += 1
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)

## Problems in a level's layout, as strings.
func _lint(e) -> Array:
	var out: Array = []
	var solid: Array = []   # [a, b, name]
	for w in e.walls():
		solid.append([Vector2(w[0], w[1]), Vector2(w[2], w[3]), "wall"])
	for g in e.gates():
		solid.append([Vector2(g[0], g[1]), Vector2(g[2], g[3]), "gate"])
	for p in e.plates():
		solid.append([Vector2(float(p[0]) - float(p[2]) / 2.0, p[1]), Vector2(float(p[0]) + float(p[2]) / 2.0, p[1]), "plate"])
	for gi in e.glasses().size():
		var g: Array = e.glasses()[gi]
		var rect := Rect2(float(g[0]) - float(g[2]) / 2.0 - 4.0, float(g[1]) - float(g[3]), float(g[2]) + 8.0, float(g[3]))
		for s in solid:
			if absf(s[0].y - float(g[1])) <= 3.0 and absf(s[1].y - float(g[1])) <= 3.0:
				continue   # a shelf the glass stands on
			if _seg_in_rect(s[0], s[1], rect):
				out.append("%s %s runs through glass %d" % [s[2], [s[0], s[1]], gi + 1])
		for gs in e.glass_segs(gi):
			for s in solid:
				if absf(s[0].y - float(g[1])) <= 3.0 and absf(s[1].y - float(g[1])) <= 3.0:
					continue
				var d := _seg_dist(gs[0], gs[1], s[0], s[1])
				if d < 22.0:
					out.append("%s %s touches glass %d (%.0f)" % [s[2], [s[0], s[1]], gi + 1, d])
	for t in e.taps():
		for s in solid:
			if Geometry2D.get_closest_point_to_segment(Vector2(t[0], t[1]), s[0], s[1]).distance_to(Vector2(t[0], t[1])) < 40.0:
				out.append("%s %s sits on the tap" % [s[2], [s[0], s[1]]])
	return out

func _seg_in_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var c := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
	for k in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[k], c[(k + 1) % 4]) != null:
			return true
	return false

func _seg_dist(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return 0.0
	return minf(minf(Geometry2D.get_closest_point_to_segment(a, c, d).distance_to(a), Geometry2D.get_closest_point_to_segment(b, c, d).distance_to(b)),
		minf(Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c), Geometry2D.get_closest_point_to_segment(d, a, b).distance_to(d)))

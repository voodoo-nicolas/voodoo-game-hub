extends SceneTree

## Mini Golf holes check (games-notes.md): a brute-force bot plays every hole.
## Each stroke tries a fan of directions x powers, simulates each putt and keeps
## the one that ends closest to the cup by grid BFS distance. Every hole must be
## holed within MAX_STROKES, and the ball must never leave the outline.
##   godot --headless --path . --script res://tools/test_mini_golf.gd [first_hole]

const E = preload("res://scripts/games/mini_golf/mini_golf_engine.gd")
const CELL := 10.0

func _init() -> void:
	var first := 0
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		first = int(args[0])
	var fails := 0
	for i in range(first, E.HOLES.size()):
		var res := _play(i)
		print("hole %d par %d: %s" % [i + 1, E.HOLES[i].par, str(res)])
		if res.strokes < 0 or res.escaped:
			fails += 1
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)

func _bfs(e) -> Dictionary:
	var dist := {}
	var cup: Vector2 = e.cup()
	var start := Vector2i(int(cup.x / CELL), int(cup.y / CELL))
	dist[start] = 0
	var q := [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if dist.has(n):
				continue
			var p := Vector2(n) * CELL
			if p.x < 0 or p.y < 0 or p.x > E.W or p.y > E.H or not e.valid_spot(p):
				continue
			var wet := false
			for w in e.hole.get("water", []):
				if E.in_rect(p, w):
					wet = true
			if wet:
				continue
			dist[n] = dist[c] + 1
			q.append(n)
	return dist

func _score(dist: Dictionary, p: Vector2) -> float:
	var c := Vector2i(int(round(p.x / CELL)), int(round(p.y / CELL)))
	return float(dist.get(c, 9999))

func _sim(e, dir: Vector2, power: float) -> Dictionary:
	var esc := false
	e.shoot(dir, power)
	var n := 0
	while e.moving and n < 3000:
		e.step(1.0 / 60.0)
		if not Geometry2D.is_point_in_polygon(e.ball, e.poly):
			esc = true
		n += 1
	return {"ball": e.ball, "holed": e.holed, "esc": esc}

func _play(i: int) -> Dictionary:
	var e = E.new()
	e.load_hole(i)
	var dist := _bfs(e)
	var escaped := false
	for stroke in E.MAX_STROKES:
		var best_s := INF
		var best := []
		for a in 72:
			var dir := Vector2.RIGHT.rotated(TAU * a / 72.0)
			for pw in [0.15, 0.25, 0.35, 0.45, 0.6, 0.75, 0.9]:
				var sim = E.new()
				sim.load_hole(i)
				sim.place(e.ball)
				sim.t = e.t
				sim.strokes = e.strokes
				var r := _sim(sim, dir, pw)
				var s := -1.0 if r.holed else _score(dist, r.ball)
				if s < best_s:
					best_s = s
					best = [dir, pw]
		var r2 := _sim(e, best[0], best[1])
		escaped = escaped or r2.esc
		if e.holed:
			return {"strokes": e.strokes, "escaped": escaped}
	return {"strokes": -1, "escaped": escaped, "at": e.ball}

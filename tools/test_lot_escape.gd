extends SceneTree
## Headless: every level is solvable by following engine.hint(), in exactly `par` moves.
func _init() -> void:
	var E = load("res://scripts/games/lot_escape/lot_escape_engine.gd")
	var bad := 0
	for n in E.level_count():
		var e = E.new()
		e.load_level(n + 1)
		var steps := 0
		while not e.is_solved() and steps < 80:
			var h: Array = e.hint()
			if h.is_empty():
				break
			e.slide(h[0], h[1])
			steps += 1
		if not e.is_solved() or steps != e.par:
			bad += 1
			print("BAD level %d: steps %d par %d solved %s" % [n + 1, steps, e.par, e.is_solved()])
	print("levels ", E.level_count(), " bad ", bad)
	quit(1 if bad > 0 else 0)

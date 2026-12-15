extends SceneTree

## Headless test for scripts/games/lot_escape/lot_escape_engine.gd
##   godot --headless --path . --script res://tools/test_lot_escape.gd
## Every level: sane layout. Every 12th level (all with `-- full`): the solver's route (hint() step by step) clears it in exactly `par` moves,
## the player's car starts in the exit lane, and no car sits on an obstacle or off the lot.

const LotEngine = preload("res://scripts/games/lot_escape/lot_escape_engine.gd")

var fails := 0

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		if fails < 20:
			print("FAIL: ", what)

func _initialize() -> void:
	var e := LotEngine.new()
	var sides := [0, 0, 0, 0]
	for lv in range(1, LotEngine.level_count() + 1):
		e.load_level(lv)
		sides[e.exit_side] += 1
		ok(e._in_exit_lane(e.cars[0]), "level %d: car 0 not in the exit lane" % lv)
		for i in e.cars.size():
			for p in e.cells_of(e.cars[i]):
				ok(e.open_cell(p), "level %d: car %d on a blocked cell %s" % [lv, i, p])
		if lv % 12 != 1 and not "full" in OS.get_cmdline_user_args():
			continue
		var guard := 0
		while not e.is_solved() and guard < 80:
			guard += 1
			if e.lane_clear():
				e.drive_out(true)
				break
			var h := e.hint()
			if h.is_empty():
				break
			ok(e.slide(int(h[0]), int(h[1])), "level %d: hint move refused" % lv)
		ok(e.is_solved(), "level %d: not solved by the hints" % lv)
		ok(e.moves == e.par, "level %d: solved in %d, par %d" % [lv, e.moves, e.par])
	print("sides ", sides)
	print("lot_escape: %s" % ("OK" if fails == 0 else "%d FAILS" % fails))
	quit(1 if fails > 0 else 0)

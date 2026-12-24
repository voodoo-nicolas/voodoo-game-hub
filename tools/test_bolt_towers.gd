extends SceneTree

## Bolt Towers, rules only (no window, works in any project that holds the engine and the levels):
##   godot --headless --path . --script res://tools/test_bolt_towers.gd -- [k/n]
## k/n = only every n-th level from k on (k from 0), so parts can run side by side: 0/2 and 1/2. Checks for each level: the nuts add
## up, no bolt starts finished, the game's own solver clears it, replaying that answer wins with every "?"
## seen, undo leads back to the start, and a save in the middle comes back the same.

const E = preload("res://scripts/games/bolt_towers/bolt_towers_engine.gd")
var bad := 0

func _init() -> void:
	var k := 0
	var n := 1
	for a in OS.get_cmdline_user_args():
		if "/" in a:
			k = int(a.get_slice("/", 0))
			n = int(a.get_slice("/", 1))
	var t0 := Time.get_ticks_msec()
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://games/bolt_towers/levels.json")).levels
	if k == 0:
		_check(all.size() == E.LEVEL_COUNT, "%d levels, expected %d" % [all.size(), E.LEVEL_COUNT])
		_rules()
	var slowest := 0
	var count := 0
	for i in range(k, all.size(), n):
		var t := Time.get_ticks_msec()
		_level(all[i], "level %d" % (i + 1))
		if Time.get_ticks_msec() - t > slowest:
			slowest = Time.get_ticks_msec() - t
			print("  level %d: %d ms" % [i + 1, slowest])
		count += 1
	var pool := all.slice(350) if all.size() > 350 else all
	for i in range(k + 1, 25, n):
		_level(E.endless_dict(i, pool), "endless %d" % i)
	print("bolt_towers part %d/%d: %d levels, %d errors, slowest %d ms, %d ms in all" % [k, n, count, bad, slowest, Time.get_ticks_msec() - t0])
	quit(1 if bad > 0 else 0)

func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		if bad <= 20:
			print("FAIL ", what)

func _level(d: Dictionary, name: String) -> void:
	var e := E.new()
	_check(e.load_dict(d), name + ": does not load")
	var count := {}
	for i in e.plate:
		_check(e.bolts[i].length() <= e.cap, name + ": bolt too full")
		_check(not (e.bolts[i].length() == e.cap and E._one_colour(e.bolts[i])), name + ": a bolt starts finished")
		if e.bolts[i] != "":
			_check(e.hidden[i].right(1) == "0", name + ": a top group is hidden")
		for c in e.bolts[i]:
			count[c] = int(count.get(c, 0)) + 1
	for c in count:
		_check(int(count[c]) % e.cap == 0, name + ": colour %s has %d groups" % [c, count[c]])
	var start := [e.bolts.duplicate(), e.hidden.duplicate()]
	e.solver_start([], [], 20000, E.RUN if name.begins_with("endless") else E.RUN_BAKED)
	var r := 0
	while r == 0:
		r = e.solver_step(200)
	_check(r == 1, name + ": the solver finds no answer")
	if r != 1:
		return
	var way: Array = e.solution.duplicate()
	var done := 0
	for i in way.size():
		var got := e.move(way[i][0], way[i][1])
		if got.is_empty():
			_check(false, name + ": move %d of the answer is not allowed" % i)
			return
		done += 1 if got.done else 0
		if i == way.size() / 2:
			var f := E.new()
			var ok := f.from_save(JSON.parse_string(JSON.stringify(e.to_save())))
			_check(ok and f.bolts == e.bolts and f.hidden == e.hidden and f.gone == e.gone and f.moves == e.moves, name + ": save changes the game")
	_check(e.won(), name + ": the answer does not clear it")
	var groups := 0
	for c in count:
		groups += int(count[c])
	_check(done * e.cap == groups, name + ": %d bolts finished" % done)
	_check(e.star_moves(3) < e.star_moves(2) and e.star_moves(3) >= int(d.par), name + ": star limits")
	while e.undo():
		pass
	_check(e.bolts == start[0] and e.hidden == start[1] and e.moves == 0, name + ": undo does not lead back")

func _rules() -> void:
	var e := E.new()
	e.load_dict({"cap": 3, "par": 1, "bolts": ["aBb", "a", "cb", ""]})
	_check(e.top_run(0) == 1, "a hidden group of the same colour is not picked up before it shows")
	_check(e.can_move(0, 1) == 0, "b does not go on a")
	_check(e.can_move(0, 2) == 1, "b goes on b while there is room")
	var r := e.move(0, 4)
	_check(r.n == 1 and r.revealed == 1 and e.hidden[0] == "00", "the next group shows its colour")
	_check(e.can_move(0, 4) == 0, "a small bolt holds one group")
	_check(e.can_move(5, 4) == 0 and e.can_move(0, 0) == 0, "nothing from an empty bolt, nor onto itself")
	e.move(0, 2)
	_check(e.bolts[2] == "cbb" and e.top_run(2) == 2, "two groups of b lie together")
	_check(e.move(2, 5).n == 1, "only one group fits a small bolt")

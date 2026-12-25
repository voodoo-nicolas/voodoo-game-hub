extends SceneTree
## Digit Danger: every level is well formed, has one answer that hints alone reach with no guess, saves and
## loads, and the three-heart rules hold. Reads and writes nothing in user://.
## godot --headless --path . --script res://tools/test_digit_danger.gd [-- <step>]   (hint() itself on every <step>th level, default 25)

const E = preload("res://scripts/games/digit_danger/digit_danger_engine.gd")
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var step := int(args[0]) if not args.is_empty() else 25
	var e := E.new()
	var seen := {}
	check(E.level_count() == 500, "500 levels (COUNT in gen_digit_danger_levels.py)")
	for lv in range(1, E.level_count() + 1):
		e.load_level(lv)
		var n := e.n
		check(n >= 5 and n <= 9 and e.digits.size() == n * n and e.groups.size() == n * 3, "%d shape" % lv)
		check(e.digits.all(func(d): return d >= 1 and d <= 9), "%d digits 1-9" % lv)
		check(not seen.has(e.digits), "%d is a repeat" % lv)
		seen[e.digits.duplicate()] = true
		for g in e.groups.size():
			check(e.groups[g].size() >= 3 and e.sums[g] > 0, "%d group %d" % [lv, g])
		for a in n:   # each colour is one connected area
			var cells: Array = e.groups[n * 2 + a]
			var got := [cells[0]]
			for c in got:
				for q in [c - n, c + n, c - 1 if c % n > 0 else -1, c + 1 if c % n < n - 1 else -1]:
					if q in cells and not q in got:
						got.append(q)
			check(got.size() == cells.size(), "%d area %d in pieces" % [lv, a])
		if (lv - 1) % step == 0:   # hint() looks at every line for the easiest one: slow, so a sample
			while not e.is_won():
				var h := e.hint()
				if h.is_empty() or e.mark(h.cell, h.keep) != "ok":
					check(false, "%d hint %s" % [lv, h])
					break
		else:   # every level: line after line, each digit forced by that one line and right
			var idle := 0
			var g := 0
			while not e.is_won() and idle < e.groups.size():
				var h := e._deduce(g)
				if h.is_empty():
					idle += 1
					g = (g + 1) % e.groups.size()
				elif e.mark(h.cell, h.keep) == "ok":
					idle = 0
				else:
					break
		check(e.is_won() and e.hearts == 3 and e.stars() == 3, "%d solved clean, no guess" % lv)
	# hearts, stars, save
	e.load_level(12)
	var wrong := func(k): return e.mark(k, e.answer[k] == 0)
	check(wrong.call(0) == "wrong" and e.hearts == 2 and e.marks[0] == e.answer[0], "a mistake costs a heart, digit settled right")
	check(wrong.call(0) == "", "a settled digit can't be used again")
	var f := E.new()
	check(f.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))) and f.marks == e.marks and f.hearts == 2 and f.level == 12, "save round trip")
	check(not f.from_dict({"level": 12, "marks": [1]}) and f.hearts == 3, "bad save starts fresh")
	wrong.call(1)
	wrong.call(2)
	check(e.is_lost() and not e.is_won() and e.mark(3, true) == "", "third mistake ends it")
	e.load_level(3)
	for i in e.marks.size():   # erasing every wrong digit is a win without circling the rest
		if e.answer[i] == 0:
			e.mark(i, false)
	check(e.is_won() and e.stars() == 3 and e.settle_rest().size() == e.answer.count(1), "win by erasing alone")
	e.helped = true
	check(e.stars() == 0, "a hint = no stars")
	print("digit_danger: ", "OK" if fails == 0 else "%d FAILS" % fails)
	quit(1 if fails else 0)

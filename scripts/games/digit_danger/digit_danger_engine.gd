extends RefCounted

## Digit Danger rules, no nodes. A square grid of digits: circle the ones to keep, erase the rest, so that
## the kept digits of every row, column and colour area add up to its sum. Three hearts: a wrong choice
## costs one (and settles that digit the right way). Levels: digit_danger_levels.gd (generated; each has
## one answer and can be worked out without guessing).

const Levels = preload("res://scripts/games/digit_danger/digit_danger_levels.gd")
const HEARTS := 3
const DANGER_EVERY := 10
enum { OPEN = -1, ERASED = 0, KEPT = 1 }

var level := 0
var n := 0
var digits: Array[int] = []
var answer: Array[int] = []
var area: Array[int] = []      # colour area of each cell, 0..n-1
var marks: Array[int] = []     # OPEN / ERASED / KEPT
var groups: Array = []         # n rows, n columns, n areas: arrays of cell numbers
var sums: Array[int] = []      # the target of each group
var hearts := HEARTS
var helped := false            # a hint was used: the level opens the next one but earns no stars

static func level_count() -> int:
	return Levels.LEVELS.size()

static func is_danger(lv: int) -> bool:
	return lv % DANGER_EVERY == 0

func load_level(lv: int) -> void:
	level = clampi(lv, 1, level_count())
	var p: PackedStringArray = str(Levels.LEVELS[level - 1]).split(";")
	n = int(p[0])
	digits.clear()
	answer.clear()
	area.clear()
	marks.clear()
	for i in n * n:
		digits.append(int(p[1][i]))
		answer.append(int(p[2][i]))
		area.append(p[3].unicode_at(i) - 97)
		marks.append(OPEN)
	groups.clear()
	sums.clear()
	for k in n * 3:
		groups.append([])
		sums.append(0)
	for i in n * n:
		for g in groups_of(i):
			groups[g].append(i)
			sums[g] += digits[i] * answer[i]
	hearts = HEARTS
	helped = false

## The row, the column and the colour area of a cell, as numbers into `groups`.
func groups_of(i: int) -> Array:
	return [i / n, n + i % n, n * 2 + area[i]]

## "ok", "wrong" (a heart is gone, the digit is settled the right way) or "" (nothing to do).
func mark(i: int, keep: bool) -> String:
	if i < 0 or i >= marks.size() or marks[i] != OPEN or is_lost() or is_won():
		return ""
	marks[i] = answer[i]
	if (answer[i] == KEPT) == keep:
		return "ok"
	hearts -= 1
	return "wrong"

func is_lost() -> bool:
	return hearts <= 0

## Won once every sum is right: all the wrong digits are gone, or all the right ones are circled.
func is_won() -> bool:
	if is_lost() or marks.is_empty():
		return false
	var open_keep := false
	var open_erase := false
	for i in marks.size():
		if marks[i] == OPEN:
			if answer[i] == KEPT:
				open_keep = true
			else:
				open_erase = true
	return not (open_keep and open_erase)

## Settles what is left after a win; returns those cells (for the closing sweep).
func settle_rest() -> Array:
	var out := []
	for i in marks.size():
		if marks[i] == OPEN:
			marks[i] = answer[i]
			out.append(i)
	return out

func group_done(g: int) -> bool:
	for i in groups[g]:
		if marks[i] == OPEN:
			return false
	return true

## Sum of the digits circled so far.
func kept_sum(g: int) -> int:
	var t := 0
	for i in groups[g]:
		if marks[i] == KEPT:
			t += digits[i]
	return t

func stars() -> int:
	return 0 if helped or not is_won() else hearts

## The easiest thing to work out now: {"cell", "keep", "group"} -- `group` is the line that proves it.
## {} when nothing is open.
func hint() -> Dictionary:
	var best := {}
	var best_cost := INF
	for g in groups.size():
		var f := _deduce(g)
		if not f.is_empty() and float(f.cost) < best_cost:
			best_cost = f.cost
			best = f
	return best

## Every way to reach what the line still needs: a digit in all of them stays, one in none goes.
func _deduce(g: int) -> Dictionary:
	var cells := []
	for i in groups[g]:
		if marks[i] == OPEN:
			cells.append(i)
	var k := cells.size()
	if k == 0:
		return {}
	var need: int = sums[g] - kept_sum(g)
	var totals := PackedInt32Array()
	totals.resize(1 << k)
	var in_all := (1 << k) - 1
	var in_any := 0
	var ways := 1 if need == 0 else 0
	if need == 0:
		in_all = 0
	for b in k:
		var bit := 1 << b
		for m in bit:
			var t: int = totals[m] + digits[cells[b]]
			totals[bit | m] = t
			if t == need:
				ways += 1
				in_all &= bit | m
				in_any |= bit | m
	for b in k:
		var all := in_all >> b & 1 == 1
		if all or in_any >> b & 1 == 0:
			return {"cell": cells[b], "keep": all, "group": g, "cost": k * (0.5 if ways == 1 else log(1.0 + ways) / log(2.0))}
	return {}

# ---------- save ----------

func to_dict() -> Dictionary:
	return {"level": level, "marks": marks, "hearts": hearts, "helped": helped}

## False when the save doesn't fit (another level text since): the level then starts fresh.
func from_dict(d: Dictionary) -> bool:
	load_level(int(d.get("level", 1)))
	var m = d.get("marks", [])
	if not m is Array or m.size() != marks.size():
		return false
	for i in m.size():
		var v := int(m[i])
		if v != OPEN and v != answer[i]:
			load_level(level)
			return false
		marks[i] = v
	hearts = clampi(int(d.get("hearts", HEARTS)), 1, HEARTS)
	helped = bool(d.get("helped", false))
	return true

extends RefCounted

## Paint by Numbers: each cell of a pixel picture carries the number of its
## colour. Pick a colour, paint its cells; the picture appears as you go.
## Pure logic. Pictures: paint_numbers_pictures.gd (own art).

const Pics = preload("res://scripts/games/paint_numbers/paint_numbers_pictures.gd")

var index := 0
var w := 0
var h := 0
var colors: Array = []          # Color per number (number = position + 1)
var target := PackedInt32Array() # number per cell, 1..n
var filled := PackedInt32Array() # 0 = empty, else the number painted
var mistakes := 0

func load_picture(i: int) -> void:
	index = clampi(i, 0, Pics.PICTURES.size() - 1)
	var pic: Dictionary = Pics.PICTURES[index]
	var rows: Array = pic.rows
	h = rows.size()
	w = 0
	for r in rows:
		w = maxi(w, str(r).length())
	# Numbers in order of first appearance, the background first.
	var keys: Array = ["."]
	for r in rows:
		for ch in str(r):
			if not keys.has(ch) and pic.pal.has(ch):
				keys.append(ch)
	colors = keys.map(func(k): return Color(str(pic.pal[k])))
	target = PackedInt32Array()
	target.resize(w * h)
	filled = PackedInt32Array()
	filled.resize(w * h)
	for y in h:
		var row: String = rows[y]
		for x in w:
			var ch := row[x] if x < row.length() else "."
			var n := keys.find(ch)
			target[y * w + x] = (n if n >= 0 else 0) + 1
	mistakes = 0

func name() -> String:
	return str(Pics.PICTURES[index].name)

func number_at(x: int, y: int) -> int:
	return target[y * w + x]

## Paints a cell; returns "ok", "wrong", or "" (already right / out of range).
func paint(x: int, y: int, n: int) -> String:
	if x < 0 or y < 0 or x >= w or y >= h:
		return ""
	var i := y * w + x
	if filled[i] == target[i]:
		return ""
	if filled[i] == n:
		return ""
	filled[i] = n
	if n == target[i]:
		return "ok"
	mistakes += 1
	return "wrong"

## Fills every cell connected (4-way) to (x, y) that shares its target number
## with colour n. Only a correct colour spreads; returns the "ok" cell count.
func flood(x: int, y: int, n: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return 0
	var t: int = target[y * w + x]
	if t != n:
		return 0
	var k := 0
	var stack: Array = [y * w + x]
	var seen := PackedByteArray()
	seen.resize(w * h)
	seen[y * w + x] = 1
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if filled[i] != t:
			filled[i] = t
			k += 1
		var cx := i % w
		var cy := i / w
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = cx + d[0]
			var ny: int = cy + d[1]
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var j := ny * w + nx
			if seen[j] == 0 and target[j] == t:
				seen[j] = 1
				stack.append(j)
	return k

func left_of(n: int) -> int:
	var k := 0
	for i in target.size():
		if target[i] == n and filled[i] != n:
			k += 1
	return k

func fill_all(n: int) -> void:
	for i in target.size():
		if target[i] == n:
			filled[i] = n

func done() -> bool:
	for i in target.size():
		if filled[i] != target[i]:
			return false
	return true

func progress() -> float:
	var k := 0
	for i in target.size():
		if filled[i] == target[i]:
			k += 1
	return float(k) / maxf(1.0, target.size())

## 3 stars with no mistakes, 2 with up to 3, else 1.
func stars() -> int:
	return 3 if mistakes == 0 else (2 if mistakes <= 3 else 1)

func to_dict() -> Dictionary:
	return {"index": index, "filled": Array(filled), "mistakes": mistakes}

func from_dict(d: Dictionary) -> void:
	load_picture(int(d.index))
	var f: Array = d.get("filled", [])
	if f.size() == filled.size():
		filled = PackedInt32Array(f)
	mistakes = int(d.get("mistakes", 0))

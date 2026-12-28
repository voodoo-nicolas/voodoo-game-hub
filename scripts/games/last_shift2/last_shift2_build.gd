extends RefCounted

## Last Shift 3D: turns a room map (last_shift2_rooms.gd: '#' wall, 'A' wall with the logo, 'H' hedge, '.' floor)
## into floors, walls, ceiling, lamps and the boxes the camera bumps into. 1 tile = 1 metre, x east, z south.
## Doors stand in the '.' gaps of the outer wall: those cells are walls here, with a hole for the door.

const Mesh3 = preload("res://scripts/games/last_shift2/last_shift2_mesh.gd")
const Themes = preload("res://scripts/games/last_shift2/last_shift2_themes.gd")
const LsText = preload("res://scripts/games/last_shift2/last_shift2_text.gd")

const DOOR_HIGH := 2.12
const LAMP_STEP := Vector2i(8, 6)       # ceiling lamps, from cell (4, 3): the 2D game's grid
const HEDGE_HIGH := 1.7

var b: Mesh3
var rows: Array = []
var gaps := {}                  # Vector2i -> true: door cells in the outer wall
var lamps: Array[Vector3] = []
var signs: Array = []           # [text key, Vector3, yaw]
var high := 3.0
var lot := false
var theme := ""
var _t := {}

func wall_at(x: int, y: int) -> bool:
	if y < 0 or y >= rows.size() or x < 0 or x >= str(rows[y]).length():
		return true
	return str(rows[y])[x] in ["#", "A", "H"] or gaps.has(Vector2i(x, y))

func char_at(x: int, y: int) -> String:
	if y < 0 or y >= rows.size() or x < 0 or x >= str(rows[y]).length():
		return ""
	return str(rows[y])[x]

func size() -> Vector2i:
	return Vector2i(str(rows[0]).length(), rows.size())

func build(p_rows: Array, p_theme: String, mesh: Mesh3) -> void:
	rows = p_rows
	theme = p_theme
	b = mesh
	lot = theme == "lot"
	_t = Themes.theme_of(theme)
	high = _t.high
	gaps.clear()
	lamps.clear()
	signs.clear()
	var s := size()
	for y in s.y:
		for x in s.x:
			if (x == 0 or y == 0 or x == s.x - 1 or y == s.y - 1) and char_at(x, y) == ".":
				gaps[Vector2i(x, y)] = true
	_floor(s)
	_walls(s)
	if lot:
		_hedges(s)
		_facade(s)
	else:
		_ceiling(s)
	_solids(s)

func _corner_shade(x: int, y: int) -> float:
	var n := 0
	for d in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
		if wall_at(x + d.x, y + d.y):
			n += 1
	return [1.0, 0.72, 0.6, 0.5, 0.5][n]

func _floor(s: Vector2i) -> void:
	b.dull()
	b.wet = 1.0 if lot else (0.35 if theme in ["plant", "lobby"] else 0.12)
	b.use(_t.floor, _t.floor_c)
	for y in s.y:
		for x in s.x:
			if wall_at(x, y):
				continue
			b.quad(Vector3(x, 0, y + 1), Vector3(x + 1, 0, y + 1), Vector3(x + 1, 0, y), Vector3(x, 0, y))
			b.shade_last([_corner_shade(x, y + 1), _corner_shade(x + 1, y + 1), _corner_shade(x + 1, y), _corner_shade(x, y)])
	b.wet = 0.0

func _ceiling(s: Vector2i) -> void:
	b.use(_t.ceil, _t.ceil_c)
	for y in s.y:
		for x in s.x:
			if wall_at(x, y):
				continue
			b.quad(Vector3(x, high, y), Vector3(x + 1, high, y), Vector3(x + 1, high, y + 1), Vector3(x, high, y + 1))
			b.shade_last([_corner_shade(x, y), _corner_shade(x + 1, y), _corner_shade(x + 1, y + 1), _corner_shade(x, y + 1)])
	var lc: Color = _t.light
	for cy in range(3, s.y - 1, LAMP_STEP.y):
		for cx in range(4, s.x - 1, LAMP_STEP.x):
			if wall_at(cx, cy):
				continue
			var at := Vector3(cx + 0.5, high, cy + 0.5)
			lamps.append(at)
			if theme == "plant":
				# strip lights hanging on two wires
				b.dull()
				b.use("metal", Color("8b9097"))
				b.box(at + Vector3(0, -0.62, 0), Vector3(1.5, 0.07, 0.26), 0.02)
				b.tube([at + Vector3(-0.5, -0.6, 0), at + Vector3(-0.5, 0, 0)], 0.008, -1.0, 4)
				b.tube([at + Vector3(0.5, -0.6, 0), at + Vector3(0.5, 0, 0)], 0.008, -1.0, 4)
				b.lit("lamp", lc)
				b.box(at + Vector3(0, -0.67, 0), Vector3(1.38, 0.035, 0.18))
			else:
				b.dull()
				b.use("metal", Color("c9ccd0"))
				b.box(at + Vector3(0, -0.02, 0), Vector3(1.3, 0.04, 0.7))
				b.lit("lamp", lc)
				b.box(at + Vector3(0, -0.035, 0), Vector3(1.2, 0.03, 0.6))
			b.dull()
	if theme == "plant":
		_pipes(s)
	else:
		# air grilles between the lamps
		b.use("metal", Color("9ea3aa"))
		for cy in range(6, s.y - 2, 6):
			for cx in range(8, s.x - 2, 8):
				if not wall_at(cx, cy):
					for i in 5:
						b.box(Vector3(cx + 0.5, high - 0.012, cy + 0.2 + i * 0.13), Vector3(0.7, 0.02, 0.05))

func _pipes(s: Vector2i) -> void:
	var defs := [[1.35, 0.11, Color("9a3b2c"), 0.42], [1.75, 0.07, Color("8d939c"), 0.36], [2.05, 0.16, Color("5f7f8c"), 0.5]]
	for p in defs:
		b.use("metal", p[2])
		var y: float = high - p[3]
		b.tube([Vector3(1.0, y, p[0]), Vector3(s.x - 1.0, y, p[0])], p[1], -1.0, 9)
		b.use("metal", Color("4a4e55"))
		for x in range(3, s.x - 1, 5):
			b.box(Vector3(x, y + 0.02, p[0]), Vector3(0.06, p[1] * 2.5, p[1] * 2.5), 0.01)
			b.box(Vector3(x, (y + high) * 0.5 + 0.05, p[0]), Vector3(0.03, high - y, 0.03))
	# a duct down the middle, and steel beams
	b.use("metal", Color("8f959d"))
	var z := s.y * 0.5
	b.box(Vector3(s.x * 0.5, high - 0.42, z + 1.6), Vector3(s.x - 2.0, 0.55, 0.75), 0.03)
	b.use("metal", Color("565c65"))
	for x in range(6, s.x - 1, 6):
		b.box(Vector3(x, high - 0.13, s.y * 0.5), Vector3(0.16, 0.26, s.y - 2.0))

## The outside walls of every room as runs along the open floor.
func _walls(s: Vector2i) -> void:
	for y in s.y:
		_run(s.x, func(i): return not wall_at(i, y) and wall_at(i, y - 1) and char_at(i, y - 1) != "H",
			func(i0, i1): _wall(Vector2(i0, y), Vector2(i1, y), func(u): return Vector2i(i0 + int(u), y - 1)))
		_run(s.x, func(i): return not wall_at(i, y) and wall_at(i, y + 1) and char_at(i, y + 1) != "H",
			func(i0, i1): _wall(Vector2(i1, y + 1), Vector2(i0, y + 1), func(u): return Vector2i(i1 - 1 - int(u), y + 1)))
	for x in s.x:
		_run(s.y, func(i): return not wall_at(x, i) and wall_at(x - 1, i) and char_at(x - 1, i) != "H",
			func(i0, i1): _wall(Vector2(x, i1), Vector2(x, i0), func(u): return Vector2i(x - 1, i1 - 1 - int(u))))
		_run(s.y, func(i): return not wall_at(x, i) and wall_at(x + 1, i) and char_at(x + 1, i) != "H",
			func(i0, i1): _wall(Vector2(x + 1, i0), Vector2(x + 1, i1), func(u): return Vector2i(x + 1, i0 + int(u))))

func _run(n: int, test: Callable, done: Callable) -> void:
	var from := -1
	for i in n + 1:
		var on: bool = i < n and test.call(i)
		if on and from < 0:
			from = i
		elif not on and from >= 0:
			done.call(from, i)
			from = -1

## One straight wall a -> b; cell.call(u) = the wall cell behind metre u.
func _wall(a: Vector2, c: Vector2, cell: Callable) -> void:
	var ln := a.distance_to(c)
	var holes: Array = []
	for u in int(round(ln)):
		var q: Vector2i = cell.call(u + 0.5)
		if gaps.has(q):
			holes.append([u + 0.04, u + 0.96])
		if char_at(q.x, q.y) == "A":
			var m := a + (c - a) / ln * (u + 0.5)
			var out := Vector2(-(c - a).y, (c - a).x) / ln
			signs.append(["company", Vector3(m.x + out.x * 0.05, minf(high - 0.75, 2.75), m.y + out.y * 0.05), atan2(out.x, out.y)])
	var foot := 1.0
	var lowh: Array = []
	var toph: Array = []
	for h in holes:
		lowh.append([h[0], h[1], 0.0, foot])
		toph.append([h[0], h[1], 0.0, DOOR_HIGH - foot])
	b.dull()
	b.use(_t.wall, _t.foot_c if not lot else _t.wall_c)
	b.wall(a, c, 0.0, foot, lowh, 0.45, 0.55)
	b.use(_t.wall, _t.wall_c)
	b.wall(a, c, foot, high, toph, 0.45, 1.0)
	# skirting, and the coloured line where the band ends
	var d := (c - a) / ln
	var out := Vector3(-d.y, 0, d.x)
	var cuts: Array = [0.0]
	for h in holes:
		cuts.append(h[0] - 0.09)
		cuts.append(h[1] + 0.09)
	cuts.append(ln)
	for i in range(0, cuts.size(), 2):
		var u0: float = cuts[i]
		var u1: float = cuts[i + 1]
		if u1 - u0 < 0.05:
			continue
		var p0 := Vector3(a.x + d.x * u0, 0, a.y + d.y * u0)
		var p1 := Vector3(a.x + d.x * u1, 0, a.y + d.y * u1)
		b.use("plastic", Color("2c2f36"))
		b.sweep(p0, p1, out, [Vector2(0.025, 0.0), Vector2(0.025, 0.10), Vector2(0.0, 0.115)], false)
		if not lot:
			b.use("plastic", _t.trim)
			b.sweep(p0 + Vector3(0, foot - 0.03, 0), p1 + Vector3(0, foot - 0.03, 0), out, [Vector2(0.0, 0.0), Vector2(0.014, 0.005), Vector2(0.014, 0.055), Vector2(0.0, 0.06)], false)
	# behind the door it is dark
	b.use("plastic", Color(0.05, 0.05, 0.06))
	for h in holes:
		var q0 := Vector3(a.x + d.x * h[0], 0, a.y + d.y * h[0]) - out * 0.45
		var q1 := Vector3(a.x + d.x * h[1], 0, a.y + d.y * h[1]) - out * 0.45
		b.quad(q0, q1, q1 + Vector3(0, DOOR_HIGH, 0), q0 + Vector3(0, DOOR_HIGH, 0), [], 0.2, 0.2)

func _hedges(s: Vector2i) -> void:
	b.use("hedge", Color(0.82, 0.85, 0.72))
	for y in s.y:
		var from := -1
		for x in s.x + 1:
			var on := char_at(x, y) == "H" and x < s.x
			if on and from < 0:
				from = x
			elif not on and from >= 0:
				b.box(Vector3((from + x) * 0.5, HEDGE_HIGH * 0.5, y + 0.5), Vector3(x - from, HEDGE_HIGH, 0.9), 0.16, Basis.IDENTITY, [], 0.45)
				from = -1

## The office building in the lots: rows of windows (some lit), a ledge, a roof edge.
func _facade(s: Vector2i) -> void:
	for y in s.y:
		_run(s.x, func(i): return not wall_at(i, y) and char_at(i, y - 1) in ["#", "A"], func(i0, i1): _windows(Vector2(i0, y), Vector2(i1, y)))
		_run(s.x, func(i): return not wall_at(i, y) and char_at(i, y + 1) in ["#", "A"], func(i0, i1): _windows(Vector2(i1, y + 1), Vector2(i0, y + 1)))
	for x in s.x:
		_run(s.y, func(i): return not wall_at(x, i) and char_at(x - 1, i) in ["#", "A"], func(i0, i1): _windows(Vector2(x, i1), Vector2(x, i0)))
		_run(s.y, func(i): return not wall_at(x, i) and char_at(x + 1, i) in ["#", "A"], func(i0, i1): _windows(Vector2(x + 1, i0), Vector2(x + 1, i1)))

func _windows(a: Vector2, c: Vector2) -> void:
	var ln := a.distance_to(c)
	if ln < 4.0:
		return
	var d := (c - a) / ln
	var out := Vector3(-d.y, 0, d.x)
	var along := Vector3(d.x, 0, d.y)
	var o := Vector3(a.x, 0, a.y)
	b.use("concrete", Color("b9b2a6"))
	b.sweep(o + Vector3(0, 3.35, 0), o + along * ln + Vector3(0, 3.35, 0), out, [Vector2(0, 0), Vector2(0.14, 0.03), Vector2(0.14, 0.16), Vector2(0, 0.2)])
	b.sweep(o + Vector3(0, high - 0.1, 0), o + along * ln + Vector3(0, high - 0.1, 0), out, [Vector2(0, 0), Vector2(0.2, 0.05), Vector2(0.2, 0.3), Vector2(-0.3, 0.35)])
	var n := int(ln / 2.0)
	for f in 2:
		for i in n:
			var m := o + along * (ln * (i + 0.5) / n) + Vector3(0, 3.95 + f * 2.05, 0)
			var hw := 0.72
			var r := absf(fmod(sin(float(i * 7 + f * 13) + a.x * 3.1 + a.y) * 43758.5, 1.0))
			b.dull()
			b.use("metal", Color("3a3d44"))
			b.box(m + Vector3(0, 0.62, 0) + out * 0.02, Vector3(absf(along.x) * 1.56 + absf(out.x) * 0.08, 1.36, absf(along.z) * 1.56 + absf(out.z) * 0.08), 0.02)
			var q := m + out * 0.066
			if r > 0.72:
				b.lit("e", Color(0.85, 0.62, 0.34) * 0.5)
			else:
				b.dull()
				b.use("plastic", Color(0.16, 0.19, 0.25))
			b.quad(q - along * hw, q + along * hw, q + along * hw + Vector3(0, 1.24, 0), q - along * hw + Vector3(0, 1.24, 0))
			b.dull()
			b.use("metal", Color("3a3d44"))
			b.box(q + Vector3(0, 0.62, 0), Vector3(absf(along.x) * 0.05 + absf(out.x) * 0.03, 1.24, absf(along.z) * 0.05 + absf(out.z) * 0.03))

func _solids(s: Vector2i) -> void:
	for y in s.y:
		var from := -1
		for x in s.x + 1:
			var ch := char_at(x, y)
			var on := x < s.x and wall_at(x, y) and ch != "H"
			if on and from < 0:
				from = x
			elif not on and from >= 0:
				b.solid(Vector3((from + x) * 0.5, high * 0.5, y + 0.5), Vector3(x - from, high, 1.0))
				from = -1
	b.solid(Vector3(s.x * 0.5, -0.25, s.y * 0.5), Vector3(s.x + 4, 0.5, s.y + 4))
	if not lot:
		b.solid(Vector3(s.x * 0.5, high + 0.25, s.y * 0.5), Vector3(s.x + 4, 0.5, s.y + 4))

extends RefCounted

## Road Rage: Rome in stone (2026-12-27, owner: "too many round buildings that look like coliseums, make 1 per level,
## bigger; add statues, other buildings, arches" and "the aqueduct level... I didn't even see the aqueduct").
## Pieces: arcade() = rows of arches, the bones of every aqueduct; aqueduct() = the one a road runs along the top of
## (road_rage_tracks.gd LIFTS); landmark() = a free one that strides across the land and over the road; colosseum(),
## temple(), statues, house blocks, a stone pine, a fountain, an obelisk, a triumphal arch. `w` is the world.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const STONE := Color("e4d3ac")
const PALE := Color("f6eedc")
const DARK := Color("6b5940")

static func _dim(w) -> float:
	return 0.45 if w._voodoo() else 0.0

# ---------- arches ----------

## One bay between two piers that stand at `p0` and `p1` (their middles, at the height of the deck): an arch whose crown
## lies `cap` metres under the deck, `wide` across (the axis `side`), its feet at `foot`. `pier` = half a pier's thickness.
static func _bay(w, st: SurfaceTool, p0: Vector3, p1: Vector3, side: Vector3, wide: float, foot: float, cap: float, pier: float, col: Color, seg: int) -> void:
	var run := Vector3(p1.x - p0.x, 0, p1.z - p0.z)
	var span := run.length()
	var go := run / maxf(span, 0.01)
	var r := span / 2.0 - pier
	var top := minf(p0.y, p1.y)
	var crown := top - cap
	var rise := minf(r, crown - foot)
	var spring := crown - rise
	var hw := side * wide / 2.0
	var pt := func(x: float, y: float) -> Vector3: return Vector3(p0.x, 0, p0.z) + go * (span / 2.0 + x) + Vector3(0, y, 0)
	var deck := func(x: float) -> float: return lerpf(p0.y, p1.y, 0.5 + x / span)
	for k in seg:
		var a0 := PI - PI * k / seg
		var a1 := PI - PI * (k + 1) / seg
		var x0 := cos(a0) * r
		var x1 := cos(a1) * r
		var y0 := spring + sin(a0) * rise
		var y1 := spring + sin(a1) * rise
		for s: float in [-1.0, 1.0]:         # the two faces, a paler ring of stones along the arch
			var o: Vector3 = hw * s
			w.quad(st, pt.call(x0, y0) + o, pt.call(x1, y1) + o, pt.call(x1, deck.call(x1)) + o, pt.call(x0, deck.call(x0)) + o, col, side * s)
			var o2: Vector3 = o + side * s * 0.12
			var n0 := Vector2(cos(a0), sin(a0)) * 0.7
			var n1 := Vector2(cos(a1), sin(a1)) * 0.7
			w.quad(st, pt.call(x0, y0) + o2, pt.call(x1, y1) + o2, pt.call(x1 + n1.x, y1 + n1.y) + o2, pt.call(x0 + n0.x, y0 + n0.y) + o2, col.lightened(0.22 if k % 2 == 0 else 0.1), side * s)
		w.quad(st, pt.call(x0, y0) - hw, pt.call(x1, y1) - hw, pt.call(x1, y1) + hw, pt.call(x0, y0) + hw, col.darkened(0.34), Vector3.DOWN)

## Piers and arches along a line of points (deck height in y). `span` = metres between piers at most; a pier only stands
## where `free` says so (the arch then grows wider). Tall ones get a second, lower row of arches.
static func arcade(w, line: PackedVector3Array, wide: float, foot: float, free: Callable, col: Color, tier: float = 15.0, rise: float = 0.0) -> void:
	var st: SurfaceTool = w.new_st()
	var seg := 10 if w.quality == 2 else 7
	var piers: Array = []
	for k in line.size():
		if k == 0 or k == line.size() - 1 or free.call(line[k]):
			piers.append(k)
	for m in piers.size():
		var k: int = piers[m]
		var p := line[k]
		if rise > 0.0:            # it stands on something that climbs: `rise` metres under the line
			foot = p.y - rise
		var h := p.y - foot
		var a := line[maxi(k - 1, 0)]
		var b := line[mini(k + 1, line.size() - 1)]
		var go := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := Vector3(-go.z, 0, go.x)
		var bs := Basis(go, Vector3.UP, side)
		if h > 0.6:
			w.box(st, Transform3D(bs, Vector3(p.x, foot + h / 2.0, p.z)), Vector3(2.7, h, wide), col)
			w.box(st, Transform3D(bs, Vector3(p.x, foot + 0.6, p.z)), Vector3(3.5, 1.2, wide + 0.8), col.darkened(0.1))
			for s: float in [-1.0, 1.0]:       # a flat column up its face
				w.box(st, Transform3D(bs, Vector3(p.x, foot + h / 2.0, p.z) + side * s * (wide / 2.0 + 0.15)), Vector3(1.1, h, 0.5), col.lightened(0.1))
		if m == piers.size() - 1:
			break
		var q := line[piers[m + 1]]
		var low := minf(p.y, q.y)
		var gap := Vector2(q.x - p.x, q.z - p.z).length()
		var g2 := Vector3(q.x - p.x, 0, q.z - p.z).normalized()
		var s2 := Vector3(-g2.z, 0, g2.x)
		if low - foot < 3.4:            # too low for an arch: a plain wall
			var c := (p + q) / 2.0
			for s: float in [-1.0, 1.0]:
				var o: Vector3 = s2 * s * wide / 2.0
				w.quad(st, Vector3(p.x, foot, p.z) + o, Vector3(q.x, foot, q.z) + o, q + o, p + o, col, s2 * s)
			continue
		if low - foot > tier + 6.0 and gap < 20.0:       # two rows
			var y := foot + (low - foot) * 0.56
			_bay(w, st, Vector3(p.x, y, p.z), Vector3(q.x, y, q.z), s2, wide, foot, 1.5, 1.35, col.darkened(0.05), seg)
			w.box(st, Transform3D(Basis(g2, Vector3.UP, s2), Vector3((p.x + q.x) / 2.0, y, (p.z + q.z) / 2.0)), Vector3(gap, 0.7, wide + 0.9), col.lightened(0.12))
			_bay(w, st, p, q, s2, wide, y, 1.2, 1.35, col, seg)
		else:
			_bay(w, st, p, q, s2, wide, foot, 1.3, 1.35, col, seg)
	_mesh(w, st, w._lit)

## The stretch of road that runs along the top of an aqueduct: arches under it, parapets with little lamps, a channel
## of running water along both sides.
static func aqueduct(w) -> void:
	var tr: Dictionary = w.track
	var dim := _dim(w)
	var col := STONE.darkened(dim)
	for l in tr.lifts:
		var a := int(l.a)
		var b := int(l.b)
		var line := PackedVector3Array()
		var i := a
		while i <= b:
			line.append(tr.pos[i] - Vector3(0, 0.12, 0))
			i += 7
		var half: float = tr.half
		var wide := (half + Tracks.WALL_ON) * 2.0 + 4.6
		arcade(w, line, wide, float(w.pal.floor) - 0.5, func(_p: Vector3) -> bool: return true, col, 12.0)
		# where it is at its height the road runs through its upper row: arches on both sides, water overhead
		var up0 := int(lerpf(a, b, 0.24))
		var up1 := int(lerpf(a, b, 0.8))
		for s: float in [-1.0, 1.0]:
			var top := PackedVector3Array()
			for q in range(up0, up1, 6):
				top.append(Tracks.at(tr, q, s * (half + Tracks.WALL_ON + 1.5)) + Vector3(0, 8.6, 0))
			arcade(w, top, 1.7, 0.0, func(_p: Vector3) -> bool: return true, col.lightened(0.06), 99.0, 8.6)
		var st: SurfaceTool = w.new_st()
		var gl: SurfaceTool = w.new_st()
		for q in range(up0, up1 - 6, 6):       # the channel along the top of both rows, a beam across now and then
			for s: float in [-1.0, 1.0]:
				var c0: Vector3 = Tracks.at(tr, q, s * (half + Tracks.WALL_ON + 1.5)) + Vector3(0, 8.9, 0)
				var c1: Vector3 = Tracks.at(tr, q + 6, s * (half + Tracks.WALL_ON + 1.5)) + Vector3(0, 8.9, 0)
				var xf := Transform3D(Basis.looking_at(c1 - c0, Vector3.UP), (c0 + c1) / 2.0)
				w.box(st, xf, Vector3(2.5, 0.6, c0.distance_to(c1) + 0.1), PALE.darkened(dim))
				w.box(st, xf * w.at(0, 0.75, 0), Vector3(1.9, 0.9, c0.distance_to(c1) + 0.1), col.lightened(0.12))
			if (q - up0) % 36 == 18:
				var m: Vector3 = Tracks.at(tr, q, 0.0) + Vector3(0, 9.0, 0)
				var d: Vector2 = tr.dir[q]
				var wide2 := (half + Tracks.WALL_ON + 1.5) * 2.0
				var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), m)
				w.box(st, xf, Vector3(wide2, 1.0, 1.6), PALE.darkened(dim))
				w.box(st, xf * w.at(0, -0.9, 0), Vector3(wide2, 0.9, 1.1), col)
				for s: float in [-1.0, 1.0]:       # a red banner on each side of it
					w.box(st, xf * w.at(s * wide2 * 0.24, -2.1, 0.62), Vector3(1.9, 2.6, 0.08), Color("a5282a").darkened(dim))
					w.box(st, xf * w.at(s * wide2 * 0.24, -1.9, 0.68), Vector3(0.9, 0.9, 0.06), Color("e8b84a").darkened(dim))
		for j in range(a, b):
			for s: float in [-1.0, 1.0]:
				var e := func(q: int, d: float, y: float) -> Vector3: return Tracks.at(tr, q, s * d) + Vector3(0, y, 0)
				var l0 := maxf(float(tr.lims[j]), half + Tracks.WALL_ON)
				var l1 := maxf(float(tr.lims[j + 1]), half + Tracks.WALL_ON)
				l0 = minf(l0, half + Tracks.WALL_ON)
				l1 = minf(l1, half + Tracks.WALL_ON)
				w.quad(st, e.call(j, half + 1.2, 0.02), e.call(j, l0, 0.02), e.call(j + 1, l1, 0.02), e.call(j + 1, half + 1.2, 0.02), col.lightened(0.08 * (j % 2)), Vector3.UP)
				var n := Vector3(tr.right[j].x, 0, tr.right[j].y) * s
				# the parapet, then the channel, then the outer lip
				w.quad(st, e.call(j, l0, 0.0), e.call(j + 1, l1, 0.0), e.call(j + 1, l1, 1.05), e.call(j, l0, 1.05), col.lightened(0.05 + 0.06 * ((j / 2) % 2)), -n)
				w.quad(st, e.call(j, l0, 1.05), e.call(j + 1, l1, 1.05), e.call(j + 1, l1 + 0.5, 1.05), e.call(j, l0 + 0.5, 1.05), PALE.darkened(dim), Vector3.UP)
				w.quad(gl, e.call(j, l0 + 0.5, 0.7), e.call(j + 1, l1 + 0.5, 0.7), e.call(j + 1, l1 + 1.7, 0.7), e.call(j, l0 + 1.7, 0.7), (Color("2f9fd0") if j % 3 else Color("7fd4f0")) * 0.6 if dim == 0.0 else Color("39ff14") * 0.35, Vector3.UP)
				w.quad(st, e.call(j, l0 + 1.7, 0.95), e.call(j + 1, l1 + 1.7, 0.95), e.call(j + 1, l1 + 2.3, 0.95), e.call(j, l0 + 2.3, 0.95), PALE.darkened(dim), Vector3.UP)
				w.quad(st, e.call(j, l0 + 2.3, -0.4), e.call(j + 1, l1 + 2.3, -0.4), e.call(j + 1, l1 + 2.3, 0.95), e.call(j, l0 + 2.3, 0.95), col.lightened(0.12), n)
				if j % 14 == 0 and j > a + 8:       # a post with a bowl of fire
					var p: Vector3 = e.call(j, l0 + 0.25, 1.05)
					w.box(st, w.at(p.x, p.y + 0.6, p.z), Vector3(0.6, 1.2, 0.6), PALE.darkened(dim))
					w.cyl(st, w.at(p.x, p.y + 1.2, p.z), 0.25, 0.55, 0.4, Color("8a5a2a").darkened(dim), 8)
					w.ball(gl, Transform3D(Basis.from_scale(Vector3(0.8, 1.4, 0.8)), p + Vector3(0, 1.85, 0)), 0.36, Color("ff9a2e") * 0.7 if dim == 0.0 else Color("39ff14") * 0.7, 6, 4)
		_mesh(w, st, w._lit)
		_mesh(w, gl, w._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A free-standing aqueduct, straight through the land and over the road at sample `i`.
static func landmark(w, i: int, high: float = 27.0) -> void:
	var tr: Dictionary = w.track
	var c: Vector3 = tr.pos[posmod(i, int(tr.n))]
	var r: Vector2 = tr.right[posmod(i, int(tr.n))]
	var line := PackedVector3Array()
	var y := c.y + high
	for k in range(-34, 35):
		line.append(Vector3(c.x + r.x * k * 13.0, y, c.z + r.y * k * 13.0))
	var need: float = float(tr.half) + 4.5
	var col := STONE.darkened(_dim(w) + 0.04)
	arcade(w, line, 4.6, float(w.pal.floor) - 0.5, func(p: Vector3) -> bool: return w._clear_line(tr.pos, float(tr.step), Vector2(p.x, p.z), need) and w._clear_of_cuts(Vector2(p.x, p.z), 6.5), col)
	# the channel along its top
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var bs := Basis(Vector3(r.x, 0, r.y), Vector3.UP, Vector3(-r.y, 0, r.x))
	var far := 34.0 * 26.0
	w.box(st, Transform3D(bs, Vector3(c.x, y + 0.25, c.z)), Vector3(far, 0.5, 5.6), PALE.darkened(_dim(w)))
	for s: float in [-1.0, 1.0]:
		w.box(st, Transform3D(bs, Vector3(c.x, y + 1.3, c.z) + bs.z * s * 2.2), Vector3(far, 1.7, 0.7), col.lightened(0.1))
	w.box(gl, Transform3D(bs, Vector3(c.x, y + 1.5, c.z)), Vector3(far, 0.2, 3.6), Color("2f9fd0") * 0.6)
	_mesh(w, st, w._lit)
	_mesh(w, gl, w._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---------- the great arena: one per track ----------

## Four storeys of arches with half columns, the outer wall broken down on one side, seats and a sand floor inside.
static func colosseum(w, st: SurfaceTool, dim: float) -> void:
	var rx := 48.0
	var rz := 40.0
	var n := 40
	var storey := 9.0
	var pt := func(a: float, k: float, y: float) -> Vector3: return Vector3(cos(a) * rx * k, y, sin(a) * rz * k)
	for s in n:
		var a0 := TAU * s / n
		var a1 := TAU * (s + 1) / n
		var am := (a0 + a1) / 2.0
		var broken := s > 24 and s < 37                       # here only the inner ring still stands
		var floors: int = 4 if not broken else 2
		if s in [24, 25, 36]:
			floors = 3
		var k: float = 1.0 if not broken else 0.86
		var out: Vector3 = Vector3(cos(am) / rx, 0, sin(am) / rz).normalized()
		var bs := Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out)
		for f in floors:
			var y := f * storey
			var col := STONE.darkened(dim + 0.035 * ((s * 7 + f * 3) % 4))
			var p0: Vector3 = pt.call(a0, k, y)
			var p1: Vector3 = pt.call(a1, k, y)
			var wide := p0.distance_to(p1)
			var up := Vector3(0, storey, 0)
			w.quad(st, p0, p1, p1 + up, p0 + up, col, out)
			w.quad(st, pt.call(a0, k * 0.93, y), pt.call(a1, k * 0.93, y), pt.call(a1, k * 0.93, y) + up, pt.call(a0, k * 0.93, y) + up, col.darkened(0.2), -out)
			w.quad(st, p0 + up, p1 + up, pt.call(a1, k * 0.93, y) + up, pt.call(a0, k * 0.93, y) + up, PALE.darkened(dim), Vector3.UP)
			# the arch: a dark opening with a round head and a pale ring; the top floor has small windows
			var c: Vector3 = (p0 + p1) / 2.0 + out * 0.12
			if f < 3:
				var hw := wide * 0.3
				var hole := DARK.darkened(dim + 0.15)
				w.box(st, Transform3D(bs, c + Vector3(0, 2.7, 0)), Vector3(hw * 2.0, 5.0, 0.2), hole)
				for q in 6:
					var b0 := PI * q / 6.0
					var b1 := PI * (q + 1) / 6.0
					var m := c + Vector3(0, 5.2, 0)
					var u0: Vector3 = bs.x * cos(b0) + Vector3.UP * sin(b0)
					var u1: Vector3 = bs.x * cos(b1) + Vector3.UP * sin(b1)
					w.quad(st, m + out * 0.1, m + u0 * hw + out * 0.1, m + u1 * hw + out * 0.1, m + out * 0.1, hole, out)
					w.quad(st, m + u0 * hw + out * 0.2, m + u1 * hw + out * 0.2, m + u1 * (hw + 0.6) + out * 0.2, m + u0 * (hw + 0.6) + out * 0.2, PALE.darkened(dim + 0.05 * (q % 2)), out)
			else:
				w.box(st, Transform3D(bs, c + Vector3(0, 4.4, 0)), Vector3(1.4, 1.8, 0.2), DARK.darkened(dim))
			w.cyl(st, Transform3D(Basis.IDENTITY, p0 + out * 0.2), 0.62, 0.52, storey - 0.9, PALE.darkened(dim), 6)
			w.box(st, Transform3D(bs, c + Vector3(0, storey - 0.5, 0)), Vector3(wide + 0.6, 0.9, 1.5), PALE.darkened(dim + 0.03))
		if broken and s % 2 == 0:            # fallen blocks where the wall came down
			w.box(st, Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), s * 1.3), pt.call(am, 1.04, 1.0)), Vector3(3.4, 2.2, 2.6), STONE.darkened(dim + 0.1))
		# the seats, step by step down to the sand
		for q in 5:
			var ko: float = k * 0.93 - q * 0.115
			var y0 := 17.0 - q * 3.3
			w.quad(st, pt.call(a0, ko, y0), pt.call(a1, ko, y0), pt.call(a1, ko - 0.115, y0), pt.call(a0, ko - 0.115, y0), STONE.darkened(dim + 0.12 + 0.05 * (s % 2)), Vector3.UP)
			w.quad(st, pt.call(a0, ko - 0.115, y0), pt.call(a1, ko - 0.115, y0), pt.call(a1, ko - 0.115, y0 - 3.3), pt.call(a0, ko - 0.115, y0 - 3.3), STONE.darkened(dim + 0.3), -out)
		w.quad(st, Vector3(0, 0.8, 0), pt.call(a0, 0.4, 0.8), pt.call(a1, 0.4, 0.8), Vector3(0, 0.8, 0), Color("e8c98a").darkened(dim), Vector3.UP)

## The best open place for something `r` metres round: near the road, clear of every stretch, seen from as much of the
## lap as can be. Vector3.INF when there is none.
static func open_spot(w, r: float, from: float = 0.0, to: float = 1.0) -> Vector3:
	var tr: Dictionary = w.track
	var n: int = tr.n
	var best := Vector3.INF
	var score := -INF
	var step := maxi(4, n / 90)
	for i in range(int(from * n), int(to * n), step):
		for s: float in [-1.0, 1.0]:
			for more in [6.0, 24.0, 48.0]:
				var p: Vector3 = Tracks.at(tr, i, s * (float(tr.limit) + r + more))
				if not w._clear_of_road(Vector2(p.x, p.z), float(tr.limit) + r + 1.0):
					continue
				var seen := 0.0
				for j in range(0, n, step * 2):
					var to_it := Vector2(p.x - tr.pos[j].x, p.z - tr.pos[j].z)
					var d := to_it.length()
					if to_it.normalized().dot(tr.dir[j]) > 0.72 and d < 420.0:     # it lies ahead of whoever drives there
						seen += clampf(1.4 - d / 420.0, 0.0, 1.0)
				if seen - more * 0.01 > score:
					score = seen - more * 0.01
					best = Vector3(p.x, w.pal.floor, p.z)
	return best

# ---------- smaller things ----------

## A Roman in a toga on a plinth. pose: 0 = speaking, an arm up; 1 = a spear; 2 = a wreath held high.
static func toga(w, st: SurfaceTool, y: float, pose: int, dim: float, k: float = 1.0) -> void:
	var m := PALE.lightened(0.15).darkened(dim)
	var T := func(b: Basis, p: Vector3) -> Transform3D: return Transform3D(b * Basis.from_scale(Vector3.ONE * k), Vector3(0, y, 0) + p * k)
	w.cyl(st, T.call(Basis.IDENTITY, Vector3.ZERO), 0.62, 0.42, 1.9, m, 10)                       # the long robe
	for q in 6:                                                                                    # its folds
		var a := TAU * q / 6.0 + 0.3
		w.rod(st, Vector3(0, y, 0) + Vector3(cos(a) * 0.62, 0.05, sin(a) * 0.62) * k, Vector3(0, y, 0) + Vector3(cos(a + 0.35) * 0.42, 1.95, sin(a + 0.35) * 0.4) * k, 0.07 * k, m.darkened(0.12), 5)
	w.ball(st, T.call(Basis.from_scale(Vector3(1.0, 1.15, 0.72)), Vector3(0, 2.35, 0)), 0.55, m, 9, 6)      # the chest
	w.rod(st, Vector3(0, y, 0) + Vector3(-0.5, 2.75, 0.1) * k, Vector3(0, y, 0) + Vector3(0.45, 1.75, 0.36) * k, 0.14 * k, m.darkened(0.08), 6)  # the sash
	w.cyl(st, T.call(Basis.IDENTITY, Vector3(0, 2.8, 0)), 0.15, 0.14, 0.3, m, 7)
	w.ball(st, T.call(Basis.from_scale(Vector3(0.88, 1.1, 1.0)), Vector3(0, 3.28, 0.02)), 0.3, m, 9, 6)
	w.ring(st, T.call(Basis(Vector3.RIGHT, -0.2), Vector3(0, 3.42, 0)), 0.28, 0.06, m.darkened(0.15), 10, 4)       # a laurel wreath
	var hand := Vector3(0.95, 3.35, 0.3)
	var elbow := Vector3(0.78, 2.6, 0.15)
	if pose == 1:
		hand = Vector3(0.95, 2.6, 0.35)
		elbow = Vector3(0.8, 2.15, 0.0)
		w.rod(st, Vector3(0, y, 0) + Vector3(1.0, 0.0, 0.38) * k, Vector3(0, y, 0) + Vector3(0.95, 4.4, 0.35) * k, 0.05 * k, m.darkened(0.1), 5)
		w.cyl(st, T.call(Basis.IDENTITY, Vector3(0.95, 4.4, 0.35)), 0.13, 0.0, 0.5, m.darkened(0.1), 4)
		w.cyl(st, T.call(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.75, 1.5, 0.35)), 0.72, 0.6, 0.12, m.darkened(0.05), 14)      # a round shield
		w.ball(st, T.call(Basis.IDENTITY, Vector3(-0.75, 1.5, 0.46)), 0.17, m, 7, 4)
	elif pose == 2:
		hand = Vector3(0.55, 3.95, 0.25)
		elbow = Vector3(0.75, 3.2, 0.1)
		w.ring(st, T.call(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.55, 4.3, 0.25)), 0.3, 0.07, m.darkened(0.06), 12, 5)
	var at := func(v: Vector3) -> Vector3: return Vector3(0, y, 0) + v * k
	w.rod(st, at.call(Vector3(0.45, 2.65, 0)), at.call(elbow), 0.15 * k, m, 7, 0.12 * k)
	w.rod(st, at.call(elbow), at.call(hand), 0.12 * k, m, 7, 0.08 * k)
	w.ball(st, T.call(Basis.IDENTITY, hand), 0.12, m, 6, 4)
	w.rod(st, at.call(Vector3(-0.45, 2.65, 0)), at.call(Vector3(-0.68, 2.0, 0.2)), 0.15 * k, m, 7, 0.12 * k)
	w.rod(st, at.call(Vector3(-0.68, 2.0, 0.2)), at.call(Vector3(-0.2, 1.8, 0.5)), 0.12 * k, m, 7, 0.08 * k)

static func plinth(w, st: SurfaceTool, wide: float, h: float, deep: float, dim: float) -> void:
	var c := STONE.lightened(0.1).darkened(dim)
	w.box(st, w.at(0, 0.2, 0), Vector3(wide + 0.8, 0.8, deep + 0.8), c.darkened(0.1))
	w.box(st, w.at(0, h / 2.0, 0), Vector3(wide, h, deep), c)
	w.box(st, w.at(0, h - 0.15, 0), Vector3(wide + 0.5, 0.35, deep + 0.5), c.lightened(0.15))
	w.box(st, w.at(0, h * 0.52, deep / 2.0 + 0.04), Vector3(wide * 0.7, h * 0.4, 0.08), Color("b58a3a").darkened(dim))

## A rider in bronze, the horse on three legs.
static func horseman(w, st: SurfaceTool, dim: float) -> void:
	plinth(w, st, 2.6, 3.0, 5.0, dim)
	var m := Color("6f8f78").darkened(dim)          # bronze gone green
	var hi := Color("b59a4a").darkened(dim)
	var B := func(p: Vector3, r: float, s: Vector3, tilt: Basis = Basis.IDENTITY, c: Color = m) -> void: w.ball(st, Transform3D(tilt * Basis.from_scale(s), Vector3(0, 3.0, 0) + p), r, c, 9, 6)
	var R := func(a: Vector3, b: Vector3, r0: float, r1: float, c: Color = m) -> void: w.rod(st, Vector3(0, 3.0, 0) + a, Vector3(0, 3.0, 0) + b, r0, c, 7, r1)
	B.call(Vector3(0, 2.35, 0), 0.78, Vector3(0.82, 0.92, 1.75))                                   # the barrel
	B.call(Vector3(0, 2.5, -1.05), 0.74, Vector3(0.86, 1.0, 0.95))
	B.call(Vector3(0, 2.55, 1.0), 0.66, Vector3(0.85, 1.1, 0.9))
	R.call(Vector3(0, 2.7, 1.2), Vector3(0, 4.0, 1.95), 0.5, 0.3)                                  # neck, head, ears, mane
	R.call(Vector3(0, 4.1, 1.85), Vector3(0, 3.55, 2.75), 0.32, 0.17)
	for s in [-0.14, 0.14]:
		w.cyl(st, w.at(s, 3.0 + 4.28, 1.82), 0.08, 0.0, 0.32, m, 4)
	for k in 6:
		B.call(Vector3(0, 3.0 + k * 0.22, 1.12 + k * 0.12), 0.2, Vector3(0.5, 1.0, 1.0), Basis.IDENTITY, hi.darkened(0.2))
	R.call(Vector3(0.36, 2.0, 1.1), Vector3(0.4, 1.85, 1.95), 0.24, 0.17)                         # the raised foreleg
	R.call(Vector3(0.4, 1.85, 1.95), Vector3(0.4, 1.1, 1.8), 0.16, 0.12)
	for leg in [[-0.36, 1.05], [0.38, -1.15], [-0.38, -1.35]]:
		R.call(Vector3(leg[0], 2.0, leg[1]), Vector3(leg[0], 0.95, leg[1] + 0.12), 0.27, 0.15)
		R.call(Vector3(leg[0], 0.95, leg[1] + 0.12), Vector3(leg[0], 0.0, leg[1]), 0.14, 0.13)
		w.cyl(st, w.at(leg[0], 3.0, leg[1] + 0.05), 0.2, 0.16, 0.2, m.darkened(0.2), 7)
	R.call(Vector3(0, 2.8, -1.65), Vector3(0, 1.5, -2.25), 0.2, 0.07)                              # the tail
	# the rider
	B.call(Vector3(0, 3.95, -0.1), 0.42, Vector3(0.95, 1.35, 0.75), Basis.IDENTITY, hi)
	B.call(Vector3(0, 4.85, -0.05), 0.25, Vector3(0.9, 1.1, 1.0), Basis.IDENTITY, hi)
	for s: float in [-1.0, 1.0]:
		R.call(Vector3(s * 0.25, 3.45, 0.0), Vector3(s * 0.78, 2.75, 0.45), 0.2, 0.15, hi)
		R.call(Vector3(s * 0.78, 2.75, 0.45), Vector3(s * 0.8, 1.9, 0.2), 0.14, 0.11, hi)
	R.call(Vector3(0.38, 4.3, -0.05), Vector3(0.95, 4.55, 0.55), 0.14, 0.11, hi)
	R.call(Vector3(0.95, 4.55, 0.55), Vector3(1.05, 5.0, 1.15), 0.11, 0.08, hi)
	R.call(Vector3(-0.38, 4.3, -0.05), Vector3(-0.4, 3.6, 0.65), 0.14, 0.1, hi)
	w.quad(st, Vector3(-0.42, 7.35, -0.3), Vector3(0.42, 7.35, -0.3), Vector3(0.7, 5.6, -1.7), Vector3(-0.7, 5.6, -1.7), Color("8f3a2e").darkened(dim))     # the cloak

## A column with rings of carving and a statue on top.
static func victory_column(w, st: SurfaceTool, dim: float) -> void:
	plinth(w, st, 3.4, 3.2, 3.4, dim)
	w.cyl(st, w.at(0, 3.2, 0), 1.25, 1.05, 15.5, PALE.darkened(dim), 14)
	for k in 9:
		w.ring(st, Transform3D(Basis(Vector3.RIGHT, 0.09), Vector3(0, 4.4 + k * 1.65, 0)), 1.2 - k * 0.02, 0.13, STONE.darkened(dim + 0.12), 14, 4)
	w.box(st, w.at(0, 18.9, 0), Vector3(3.0, 0.7, 3.0), PALE.darkened(dim))
	toga(w, st, 19.2, 0, dim, 1.25)

## A temple: steps, columns all round, a pediment with a carved field, a tiled roof.
static func temple(w, st: SurfaceTool, dim: float) -> void:
	var wx := 13.0
	var dz := 20.0
	for k in 4:
		w.box(st, w.at(0, 0.25 + k * 0.5, 0), Vector3(wx + 5.0 - k * 1.1, 0.5, dz + 5.0 - k * 1.1), STONE.darkened(dim + 0.04 * (k % 2)))
	w.box(st, w.at(0, 6.0, -1.5), Vector3(wx - 4.0, 8.0, dz - 7.0), Color("e8c9a0").darkened(dim))
	w.box(st, w.at(0, 4.6, 5.07), Vector3(3.0, 5.2, 0.1), Color("5a3a24").darkened(dim))
	var cols: Array = []
	for k in 6:
		for z: float in [-1.0, 1.0]:
			cols.append(Vector2(lerpf(-wx, wx, k / 5.0) / 2.0, z * dz / 2.0))
	for k in range(1, 7):
		for x in [-1.0, 1.0]:
			cols.append(Vector2(x * wx / 2.0, lerpf(-dz, dz, k / 7.0) / 2.0))
	for c in cols:
		w.cyl(st, w.at(c.x, 2.0, c.y), 0.62, 0.5, 7.2, PALE.darkened(dim), 8)
		w.box(st, w.at(c.x, 9.3, c.y), Vector3(1.45, 0.45, 1.45), PALE.darkened(dim))
	w.box(st, w.at(0, 10.2, 0), Vector3(wx + 1.8, 1.4, dz + 1.8), STONE.lightened(0.12).darkened(dim))
	for z: float in [-1.0, 1.0]:
		var zz: float = z * (dz / 2.0 + 0.7)
		w.quad(st, Vector3(-wx / 2.0 - 1.2, 10.9, zz), Vector3(wx / 2.0 + 1.2, 10.9, zz), Vector3(0, 14.4, zz), Vector3(0, 14.4, zz), Color("b8543a").darkened(dim), Vector3(0, 0, z))
		for k in 5:         # figures in the pediment
			w.ball(st, Transform3D(Basis.from_scale(Vector3(0.6, 1.0, 0.4)), Vector3((k - 2) * 2.1, 11.6 + 0.65 * (2 - absi(k - 2)) * 0.6, zz)), 0.85 - 0.14 * absi(k - 2), PALE.darkened(dim), 6, 4)
	for s: float in [-1.0, 1.0]:
		var a := atan2(3.9, wx / 2.0 + 1.3)
		var ln := sqrt(3.9 * 3.9 + (wx / 2.0 + 1.6) * (wx / 2.0 + 1.6))
		w.box(st, Transform3D(Basis(Vector3.BACK, -s * a), Vector3(s * (wx / 4.0 + 0.55), 12.95, 0)), Vector3(ln, 0.35, dz + 2.8), Color("c0683c").darkened(dim))
		for k in 9:
			w.box(st, Transform3D(Basis(Vector3.BACK, -s * a), Vector3(s * (wx / 4.0 + 0.55), 13.2, lerpf(-dz, dz, k / 8.0) / 2.0)), Vector3(ln, 0.25, 0.35), Color("a5542e").darkened(dim))

## A street house of three or four floors: arches of shops below, windows, balconies, a tiled roof.
static func insula(w, st: SurfaceTool, look: int, dim: float) -> void:
	var wall: Color = [Color("e0a878"), Color("d98a68"), Color("ecd2a0")][look % 3].darkened(dim)
	var floors := 3 + look % 2
	var h := 3.6 + floors * 2.9
	w.box(st, w.at(0, h / 2.0, 0), Vector3(12.0, h, 9.0), wall)
	w.box(st, w.at(0, 3.5, 0), Vector3(12.5, 0.35, 9.5), PALE.darkened(dim))
	for f in 4:
		var b := Basis(Vector3.UP, f * PI / 2.0)
		var wide := 12.0 if f % 2 == 0 else 9.0
		var deep := 4.5 if f % 2 == 0 else 6.0
		var n := 4 if f % 2 == 0 else 3
		for k in n:
			var x := (k + 0.5) * wide / n - wide / 2.0
			w.box(st, Transform3D(b, b * Vector3(x, 1.4, deep + 0.03)), Vector3(1.9, 2.6, 0.1), Color("5a3f2c").darkened(dim))
			w.cyl(st, Transform3D(b * Basis(Vector3.RIGHT, PI / 2.0), b * Vector3(x, 2.7, deep - 0.02)), 0.95, 0.95, 0.1, Color("5a3f2c").darkened(dim), 12)
			if f == 0:
				w.box(st, Transform3D(b * Basis(Vector3.RIGHT, 0.4), b * Vector3(x, 3.0, deep + 0.6)), Vector3(2.2, 0.08, 1.4), [Color("b5322a"), Color("e8c04a"), Color("4a7a4a")][(k + look) % 3].darkened(dim))
			for fl in floors:
				var y := 5.0 + fl * 2.9
				w.box(st, Transform3D(b, b * Vector3(x, y, deep + 0.03)), Vector3(1.15, 1.6, 0.1), Color("4a3a34").darkened(dim))
				w.box(st, Transform3D(b, b * Vector3(x, y - 0.9, deep + 0.14)), Vector3(1.5, 0.16, 0.3), PALE.darkened(dim))
				for s in [-0.78, 0.78]:
					w.box(st, Transform3D(b, b * Vector3(x + s, y, deep + 0.06)), Vector3(0.4, 1.6, 0.08), Color("4f7a5a").darkened(dim))
	for s: float in [-1.0, 1.0]:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, s * 0.36), Vector3(0, h + 0.75, s * 2.4)), Vector3(13.2, 0.3, 5.6), Color("c0683c").darkened(dim))
		for k in 10:
			w.box(st, Transform3D(Basis(Vector3.RIGHT, s * 0.36), Vector3(-5.9 + k * 1.31, h + 0.95, s * 2.4)), Vector3(0.3, 0.2, 5.6), Color("a5542e").darkened(dim))
		w.box(st, w.at(s * 5.9, h + 0.7, 0), Vector3(0.3, 1.5, 4.6), wall.darkened(0.06))

## A stone pine: a bare trunk under a flat umbrella.
static func pine(w, st: SurfaceTool, dim: float) -> void:
	var bark := Color("7a5236").darkened(dim)
	w.rod(st, Vector3.ZERO, Vector3(0.4, 5.6, 0.1), 0.34, bark, 7, 0.24)
	for a in [0.4, 2.3, 4.4]:
		w.rod(st, Vector3(0.38, 5.2, 0.1), Vector3(0.4 + cos(a) * 1.9, 7.3, sin(a) * 1.9), 0.17, bark, 5, 0.09)
	var leaf := Color("3d7a3c").darkened(dim)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.36, 1.0)), Vector3(0.4, 8.0, 0.1)), 3.4, leaf, 10, 5)
	for k in 5:
		var a := TAU * k / 5.0
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.45, 1.0)), Vector3(0.4 + cos(a) * 2.2, 7.8 + 0.25 * (k % 2), 0.1 + sin(a) * 2.2)), 1.7, leaf.lightened(0.06 * (k % 3)), 7, 4)

## A fountain: a round basin, a stem with two bowls, jets of water.
static func fountain(w, st: SurfaceTool, gl: SurfaceTool, dim: float) -> void:
	var c := PALE.darkened(dim)
	w.cyl(st, w.at(0, 0, 0), 4.3, 4.3, 1.1, c.darkened(0.1), 18)
	w.ring(st, w.at(0, 1.1, 0), 4.2, 0.28, c, 20, 5)
	w.cyl(st, w.at(0, 1.0, 0), 0.75, 0.45, 3.0, c, 10)
	w.cyl(st, w.at(0, 3.1, 0), 0.5, 1.9, 0.6, c, 14)
	w.cyl(st, w.at(0, 3.7, 0), 0.32, 0.25, 1.7, c, 8)
	w.cyl(st, w.at(0, 5.2, 0), 0.3, 1.0, 0.45, c, 12)
	var blue := Color("8fdcf5") * 0.58 if dim == 0.0 else Color("39ff14") * 0.4
	w.cyl(gl, w.at(0, 1.05, 0), 4.0, 4.0, 0.1, blue.darkened(0.25), 18)
	w.cyl(gl, w.at(0, 3.62, 0), 1.75, 1.75, 0.06, blue, 14)
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		for q in 4:
			var u0 := q / 4.0
			var u1 := (q + 1) / 4.0
			w.rod(gl, d * lerpf(1.6, 3.0, u0) + Vector3(0, 3.7 + 0.5 * sin(u0 * 2.4) - 2.5 * u0 * u0, 0), d * lerpf(1.6, 3.0, u1) + Vector3(0, 3.7 + 0.5 * sin(u1 * 2.4) - 2.5 * u1 * u1, 0), 0.07, blue, 4)
	w.cyl(gl, w.at(0, 5.6, 0), 0.12, 0.05, 1.5, blue, 5)

## A triumphal arch the road runs through: a wide middle and two small ones for people, columns, a field with letters
## in bronze, four horses on the roof. x runs across the road.
static func triumph(w, st: SurfaceTool, hw: float, dim: float) -> void:
	var c := STONE.lightened(0.1).darkened(dim)
	var pale := PALE.lightened(0.08).darkened(dim)
	var pier := 7.4
	var deep := 5.0
	var h := 11.5
	for s: float in [-1.0, 1.0]:
		var x0: float = s * hw
		for part in [[0.9, 1.8], [6.4, 2.0]]:           # the two halves of a pier, a door between them
			w.box(st, w.at(x0 + s * float(part[0]), h / 2.0, 0), Vector3(part[1], h, deep), c)
		w.box(st, w.at(x0 + s * 3.6, 8.6, 0), Vector3(3.8, h - 5.8, deep), c)
		w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x0 + s * 3.6, 5.6, -deep / 2.0 + 0.03)), 1.75, 1.75, deep - 0.06, DARK.darkened(dim), 12)
		for z: float in [-1.0, 1.0]:
			w.box(st, w.at(x0 + s * 3.6, 8.7, z * (deep / 2.0 + 0.05)), Vector3(3.0, 1.9, 0.15), pale.darkened(0.12))      # a relief
			for k in 5:
				w.ball(st, w.at(x0 + s * 3.6 + (k - 2) * 0.55, 8.6 + 0.2 * (k % 2), z * (deep / 2.0 + 0.12)), 0.32, pale, 6, 4)
			for x in [0.3, 1.75, 5.7, 7.2]:
				w.cyl(st, w.at(x0 + s * x, 1.2, z * (deep / 2.0 + 0.55)), 0.42, 0.36, 9.4, pale, 9)
				w.box(st, w.at(x0 + s * x, 0.6, z * (deep / 2.0 + 0.55)), Vector3(1.1, 1.2, 1.1), pale.darkened(0.08))
				w.box(st, w.at(x0 + s * x, 10.8, z * (deep / 2.0 + 0.55)), Vector3(1.05, 0.5, 1.05), pale)
	# the great arch: its shoulders filled in, stone by stone
	var seg := 14
	for k in seg:
		var a0 := PI - PI * k / seg
		var a1 := PI - PI * (k + 1) / seg
		var u := Vector2(cos(a0) * hw, 6.6 + sin(a0) * 4.6)
		var v := Vector2(cos(a1) * hw, 6.6 + sin(a1) * 4.6)
		for z: float in [-1.0, 1.0]:
			var zz: float = z * deep / 2.0
			w.quad(st, Vector3(u.x, u.y, zz), Vector3(v.x, v.y, zz), Vector3(v.x, h, zz), Vector3(u.x, h, zz), c, Vector3(0, 0, z))
			w.quad(st, Vector3(u.x, u.y, zz * 1.05), Vector3(v.x, v.y, zz * 1.05), Vector3(v.x * 1.06, v.y + 0.75, zz * 1.05), Vector3(u.x * 1.06, u.y + 0.75, zz * 1.05), pale.darkened(0.09 * (k % 2)), Vector3(0, 0, z))
		w.quad(st, Vector3(u.x, u.y, -deep / 2.0), Vector3(v.x, v.y, -deep / 2.0), Vector3(v.x, v.y, deep / 2.0), Vector3(u.x, u.y, deep / 2.0), c.darkened(0.3), Vector3.DOWN)
	var full := (hw + pier) * 2.0
	w.box(st, w.at(0, h + 0.4, 0), Vector3(full + 1.6, 0.9, deep + 2.2), pale)
	w.box(st, w.at(0, h + 2.9, 0), Vector3(full, 4.2, deep), c)
	w.box(st, w.at(0, h + 5.2, 0), Vector3(full + 1.0, 0.6, deep + 1.0), pale)
	for z: float in [-1.0, 1.0]:
		w.box(st, w.at(0, h + 2.9, z * (deep / 2.0 + 0.05)), Vector3(hw * 1.7, 3.0, 0.15), pale.darkened(0.05))

const W_HORSES := 4
## Four horses and a chariot, for the roof of the arch.
static func quadriga(w, st: SurfaceTool, y: float, dim: float) -> void:
	var m := Color("c9a03a").darkened(dim)
	for k in W_HORSES:
		var x := (k - 1.5) * 1.7
		w.ball(st, Transform3D(Basis.from_scale(Vector3(0.7, 0.85, 1.5)), Vector3(x, y + 1.9, 1.0)), 0.75, m, 7, 5)
		w.rod(st, Vector3(x, y + 2.2, 1.8), Vector3(x, y + 3.5, 2.5), 0.42, m, 6, 0.24)
		w.rod(st, Vector3(x, y + 3.55, 2.4), Vector3(x, y + 3.05, 3.2), 0.27, m, 6, 0.15)
		for s in [-0.28, 0.28]:
			w.rod(st, Vector3(x + s, y + 1.6, 0.1), Vector3(x + s, y, 0.0), 0.2, m, 5, 0.13)
			w.rod(st, Vector3(x + s, y + 1.7, 1.9), Vector3(x + s, y + 1.2 + s, 2.9), 0.19, m, 5, 0.12)
	w.box(st, w.at(0, y + 1.3, -1.8), Vector3(3.0, 1.8, 1.8), m.darkened(0.1))
	for s: float in [-1.0, 1.0]:
		w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(s * 1.7 + 0.1, y + 0.95, -1.8)), 0.95, 0.95, 0.2, m, 12)
	toga(w, st, y + 2.0, 2, dim, 1.0)

# ---------- the whole theme ----------

static func scenery(w, rng: RandomNumberGenerator, dim: float) -> void:
	var tr: Dictionary = w.track
	var hw: float = float(tr.limit) + 1.0
	var key := "%.2f" % dim
	var keep := func(name: String, make: Callable) -> ArrayMesh:
		return w.Fx.keep("rome|%s|%s" % [name, key], func() -> ArrayMesh:
			var st: SurfaceTool = w.new_st()
			make.call(st)
			return st.commit())
	# the arena, once, where most of the lap looks at it
	var from: float = float(w._span[0]) / int(tr.n)
	var to: float = (float(w._span[1]) / int(tr.n)) if int(w._span[1]) >= 0 else 1.0
	var spot := open_spot(w, 52.0, from, to)
	if spot != Vector3.INF:
		var near: Vector3 = tr.pos[0]
		for p in tr.pos:
			if Vector2(p.x - spot.x, p.z - spot.z).length_squared() < Vector2(near.x - spot.x, near.z - spot.z).length_squared():
				near = p
		var yaw := atan2(near.z - spot.z, near.x - spot.x)       # its whole side towards the road
		w._place(keep.call("arena", func(st): colosseum(w, st, dim)), null, [Transform3D(Basis(Vector3.UP, -yaw + 1.0), spot)], null, null)
		var see := 0          # (for the picture tool: from where it is seen best)
		var most := -INF
		for j in int(tr.n):
			var to_it := Vector2(spot.x - tr.pos[j].x, spot.z - tr.pos[j].z)
			var v := to_it.normalized().dot(tr.dir[j]) - absf(to_it.length() - 130.0) / 400.0
			if v > most and not Tracks.built_over(tr, j, 6):
				most = v
				see = j
		w.set_meta("arena", see)
	# statues by the road: four kinds, so no two alike stand side by side
	for k in 3:
		w._scatter(keep.call("toga%d" % k, func(st):
			plinth(w, st, 1.7, 2.0, 1.7, dim)
			toga(w, st, 2.0, k, dim, 1.15)), null, 23 + k * 5, 0.7, 2.6, 4.4, 1.0, 1.25, "bank", rng)
	w._scatter(keep.call("horse", func(st): horseman(w, st, dim)), null, 61, 0.8, 4.5, 8.0, 1.0, 1.25, "bank", rng)
	w._scatter(keep.call("victory", func(st): victory_column(w, st, dim)), null, 97, 0.9, 9.0, 20.0, 1.0, 1.2, "bank", rng)
	w._scatter(keep.call("temple", func(st): temple(w, st, dim)), null, 53, 0.75, 18.0, 44.0, 0.95, 1.25, "bank", rng)
	for k in 3:
		w._scatter(keep.call("insula%d" % k, func(st): insula(w, st, k, dim)), null, 19 + k * 4, 0.6, 14.0, 52.0, 0.9, 1.25, "bank", rng)
	var gl: SurfaceTool = w.new_st()
	var fo: SurfaceTool = w.new_st()
	fountain(w, fo, gl, dim)
	w._scatter(fo, gl, 71, 0.8, 7.0, 14.0, 1.0, 1.2, "bank", rng)
	w._scatter(keep.call("pine", func(st): pine(w, st, dim)), null, 5, 0.55, 3.5, 50.0, 0.85, 1.4, "bank", rng)
	var column: SurfaceTool = w.new_st()
	w.box(column, w.at(0, 0.3, 0), Vector3(1.6, 0.6, 1.6), STONE.darkened(dim))
	w.cyl(column, w.at(0, 0.6, 0), 0.55, 0.48, 6.4, PALE.darkened(dim), 10)
	w.box(column, w.at(0, 7.2, 0), Vector3(1.5, 0.5, 1.5), STONE.darkened(dim))
	w._scatter(column, null, 9, 0.5, 2.2, 5.0, 0.9, 1.2, "bank", rng)
	var stump: SurfaceTool = w.new_st()       # a broken one, a drum beside it
	w.box(stump, w.at(0, 0.3, 0), Vector3(1.6, 0.6, 1.6), STONE.darkened(dim))
	w.cyl(stump, w.at(0, 0.6, 0), 0.55, 0.52, 2.6, PALE.darkened(dim), 10)
	w.cyl(stump, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(1.8, 0.5, -0.8)), 0.52, 0.5, 2.2, PALE.darkened(dim + 0.06), 10)
	w._scatter(stump, null, 14, 0.5, 2.6, 16.0, 0.9, 1.3, "bank", rng)
	var cypress: SurfaceTool = w.new_st()
	w.cyl(cypress, w.at(0, 0, 0), 0.2, 0.2, 1.0, Color("5a4030").darkened(dim), 5)
	w.ball(cypress, Transform3D(Basis.from_scale(Vector3(1.0, 4.2, 1.0)), Vector3(0, 4.6, 0)), 0.95, Color("2a6440").darkened(dim), 7, 6)
	w._scatter(cypress, null, 2, 0.45, 3.0, 55.0, 0.8, 1.6, "bank", rng)
	# two triumphal arches over the road
	var arch: SurfaceTool = w.new_st()
	triumph(w, arch, hw, dim)
	quadriga(w, arch, 17.0, dim)
	w._gates(arch, null, w.Themes._gate_samples(w, 2, 0.42))
	# the aqueduct: on every Roman track a row of arches strides over the road; on Aqueduct Run the road climbs onto one too
	if tr.stages.is_empty():
		var i := int(int(tr.n) * (0.06 if not tr.lifts.is_empty() else 0.4))
		var tries := 0
		while tries < 60 and (Tracks.built_over(tr, i, 16) or absf(float(tr.curv[i])) > 1.0 / 150.0 or _near_check(tr, i)):
			i = (i + 7) % int(tr.n)
			tries += 1
		landmark(w, i, 21.0 if tr.lifts.is_empty() else 25.0)
		w.set_meta("landmark", i)
	aqueduct(w)

static func _near_check(tr: Dictionary, i: int) -> bool:
	for c in tr.checks:
		if absi(int(c) - i) < 14:
			return true
	for c in tr.cuts:
		if absi(int(c.i0) - i) < 16 or absi(int(c.i1) - i) < 16:
			return true
	return i < 14 or i > int(tr.n) - 20

## A mesh of its own; on phones and weak PCs it is not drawn from the other side of the track.
static func _mesh(w, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = w._mesh(st, mat)
	if w.quality < 2 and mi.mesh != null:
		mi.visibility_range_end = mi.mesh.get_aabb().size.length() * 0.5 + 380.0
	return mi

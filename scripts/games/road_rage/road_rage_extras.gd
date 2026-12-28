extends Node3D

## Road Rage: what lies on, beside and between the karts besides the road itself (2026-12-26):
##  - hidden shortcuts: a dirt track behind bushes, crates or snow that burst when somebody drives through
##  - Coin Rush coins and the Knockout checkpoint gate
##  - the slipstream: faint lines of air between a kart and the one it follows
## One per track, a child of the world's track root, so it goes when the track goes. It only shows things: the
## engine decides everything.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const COVER_BACK := 7.0      # seconds until a burst cover has grown back

var w                        # the world (road_rage_world.gd)
var gaps := {}               # sample * 2 + (1 = right side): no barrier here
var covers: Array = []       # {node, pos, t (seconds until it is back), burst}
var coin_mm: Array = []      # [MultiMesh, first index] per group of coins
var star_mm: MultiMesh = null    # the big coins
var halo_mm: MultiMesh = null
var stars := {}                  # coin -> its number in those two
var coin_mat: ShaderMaterial
var coins_shown := {}
var gate: Node3D = null
var gate_for := -1
var streaks: Array = []      # per camera: {node, mm, on (0..1), of}

const STREAKS := 14
const COINS_A_GROUP := 60

func prepare(world) -> void:
	w = world
	var tr: Dictionary = w.track
	var edge: float = float(tr.limit) if tr.edge == "grass" else float(tr.half)
	for c in tr.cuts:
		for j in int(c.n):
			var i: int = c.m[j]
			if i < 0:
				continue
			for off in range(-3, 4):
				var at_i := posmod(i + off, int(tr.n))
				for s in [signf(c.md[int(c.a)] if j < int(c.n) / 2 else c.md[int(c.b)])]:      # only on the side it leaves on
					var a := Tracks.at(tr, at_i, s * edge)
					var b := Tracks.at(tr, at_i + 1, s * edge)
					var mid := Vector2(a.x + b.x, a.z + b.z) / 2.0
					if mid.distance_to(Vector2(c.pos[j].x, c.pos[j].z)) < float(c.half) + (1.5 if tr.edge == "grass" else 0.9):
						gaps[at_i * 2 + (1 if s > 0.0 else 0)] = true

## Is this point of the road's wall line inside the width of a shortcut's mouth? (owner 2026-12-28: "where they meet
## the track, there's a gap there that needs to be filled in": the wall used to be left out by whole 2 m pieces of the
## road, so beside the ramp it ended up to 3 m early and one looked through the corner into the dark under the street.)
func in_mouth(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	var reach: float = float(w.track.limit) + 12.0
	for c in w.track.cuts:
		var lim: float = (float(c.half) - 0.1) * (float(c.half) - 0.1)
		for j in int(c.n) - 1:
			if int(c.m[j]) < 0 or absf(c.md[j]) > reach:
				continue
			var a := Vector2(c.pos[j].x, c.pos[j].z)
			var b := Vector2(c.pos[j + 1].x, c.pos[j + 1].z)
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_squared_to(q) < lim:
				return true
	return false

func build() -> void:
	for c in w.track.cuts:
		_cut_road(c)
		w.Tunnels.over_cut(w, c)
		_cover(c, true)
		_cover(c, false)
	if not w.engine.coins.is_empty():
		_coins()
	if w.engine.rule != "ko":        # (a Knockout has its own red gates)
		_checks()

# ---------- checkpoints (owner 2026-12-26: "the tracks should show where the checkpoints are") ----------

const CHECK := Color("2fd8ff")

## Every checkpoint: a slim blue arch with its number, and a line across the road.
func _checks() -> void:
	var tr: Dictionary = w.track
	var hw: float = (float(tr.limit) + 0.9) if tr.edge != "fall" else float(tr.half) + 0.3
	var col := CHECK if not w._voodoo() else Color("b48cff")
	for c in tr.checks.size():
		var i := int(tr.checks[c])
		var d: Vector2 = tr.dir[i]
		var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), tr.pos[i])
		var st: SurfaceTool = w.new_st()
		var gl: SurfaceTool = w.new_st()
		for sx in [-1.0, 1.0]:
			w.box(st, w.at(sx * hw, 2.6, 0), Vector3(0.55, 6.6, 0.55), Color("1b2433"))
			w.box(gl, w.at(sx * (hw - 0.32), 2.9, 0), Vector3(0.12, 5.6, 0.3), col)
			for k in 2:      # wings: they lean outwards, so the arch reads as a gate and not as scenery
				w.box(st, Transform3D(Basis(Vector3.BACK, -sx * 0.5), Vector3(sx * (hw + 0.7 + k * 0.5), 5.3 + k * 0.5, 0)), Vector3(0.22, 1.7 - k * 0.5, 0.3), col.darkened(0.25))
		w.box(st, w.at(0, 6.3, 0), Vector3(hw * 2.0 + 0.6, 1.25, 0.4), Color("1b2433"))
		for y in [5.62, 6.98]:
			w.box(gl, w.at(0, y, 0), Vector3(hw * 2.0 + 0.6, 0.12, 0.46), col)
		for k in 6:      # arrows on both halves of the board, pointing to the number
			var s := -1.0 if k < 3 else 1.0
			var x := s * (hw * 0.42 + (k % 3) * 1.1)
			for v in [-1.0, 1.0]:
				w.box(gl, Transform3D(Basis(Vector3.BACK, v * s * 0.75), Vector3(x, 6.3 + v * 0.17, 0.23)), Vector3(0.52, 0.14, 0.05), col)
		w._mesh(st, w._lit, self).transform = xf
		var shine: MeshInstance3D = w._mesh(gl, w._glow, self)
		shine.transform = xf
		shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w._word(str(c + 1), xf * Transform3D(Basis.IDENTITY, Vector3(0, 6.32, 0.25)), 1.7)
		# the line on the road, dashes in two rows
		var ln: SurfaceTool = w.new_st()
		var half: float = tr.half
		for k in 12:
			var a := lerpf(-half + 0.4, half - 0.4, (k + 0.1) / 12.0)
			var b := lerpf(-half + 0.4, half - 0.4, (k + 0.6) / 12.0)
			for r in 2:
				var u := 0.0 if r == 0 else 0.35
				var sh := (b - a) * 0.9 * r
				w.quad(ln, Tracks.at(tr, i + u, a + sh) + Vector3(0, 0.07, 0), Tracks.at(tr, i + u, b + sh) + Vector3(0, 0.07, 0), Tracks.at(tr, i + u + 0.24, b + sh) + Vector3(0, 0.07, 0), Tracks.at(tr, i + u + 0.24, a + sh) + Vector3(0, 0.07, 0), Color("e9f7ff"), Vector3.UP)
		w._mesh(ln, w._lit, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---------- shortcuts ----------

func _dirt(i: int) -> Color:
	var p: Dictionary = w._pal_at(i)
	match _theme_at(i):
		"snow": return Color("c9d9ea").darkened(0.45 if w._voodoo() else 0.0)
		"lava": return Color("4a3a36")
		"sky": return Color.from_hsv(fposmod(i * 0.013, 1.0), 0.42, 1.0).darkened(0.4 if w._voodoo() else 0.0)     # a bridge of rainbow
		"city": return Color("3c4164")
		"newyork": return Color("7c7f88")
	return (p.shoulder as Color).lerp(w.pal.mud if w.track.theme != "viral" else Color("6a6258"), 0.55)

## The theme of the stretch sample i lies in.
func _theme_at(i: int) -> String:
	return w.theme_at(i)

func _cut_road(c: Dictionary) -> void:
	var tr: Dictionary = w.track
	var grass: bool = tr.edge == "grass"
	var street: bool = tr.edge == "wall"       # a concrete ramp between the houses, down into the sewers
	var sky: bool = tr.theme == "sky"
	var gnd: SurfaceTool = w.new_st()
	var lit: SurfaceTool = w.new_st()
	var glow: SurfaceTool = w.new_st()
	var half: float = c.half
	var floor_y: float = w.pal.floor
	# Its ground starts exactly at the line where the road's own ground ends, and at that height (owner 2026-12-27: "where
	# they meet the actual track, sometimes there the texture is missing": it used to start, full width and square, where
	# its MIDDLE had left the road, so the corner between the two was a hole). Near a mouth it is laid in short rows, each
	# cut off at that line; "o" = how far each end of a row is past it, "lo".."hi" = the part of the row that is drawn.
	var rows: Array = []
	for j in range(0, int(c.n)):
		var parts := 4 if _near_mouth(c, j) and j < int(c.n) - 1 else 1
		for z in parts:
			rows.append(_row(c, j + z / float(parts), j, z == 0))
	for r in rows.size() - 1:
		var A: Dictionary = rows[r]
		var B: Dictionary = rows[r + 1]
		var j: int = A.j
		var i := posmod(int(c.i0) + int(round(float(j) / (int(c.n) - 1) * int(c.span))), int(tr.n))
		var dirt := _dirt(i).darkened(0.05 * (j % 2))
		var over: bool = float(A.o[0]) + float(A.o[1]) > 0.0       # its middle is past the line
		var P := func(row: Dictionary, d: float, up: float) -> Vector3: return _on_row(c, row, d) + Vector3(0, up, 0)
		if not over and grass and absf(c.md[j]) > float(tr.half) + 1.4:
			# on the shoulder of the road: two worn wheel tracks that lead into the bushes, nothing more
			for s in [-0.95, 0.95]:
				w.quad(gnd, P.call(A, s - 0.28, 0.05), P.call(A, s + 0.28, 0.05), P.call(B, s + 0.28, 0.05), P.call(B, s - 0.28, 0.05), dirt.darkened(0.12), Vector3.UP)
		if A.lo >= A.hi and B.lo >= B.hi:
			continue
		var a_lo: float = A.lo if A.lo < A.hi else (half if B.hi >= half else -half)      # an empty row: the corner that comes out first
		var a_hi: float = A.hi if A.lo < A.hi else a_lo
		var b_lo: float = B.lo if B.lo < B.hi else (half if A.hi >= half else -half)
		var b_hi: float = B.hi if B.lo < B.hi else b_lo
		for band in [[-half, -1.4, 0.0], [-1.4, 1.4, 0.08], [1.4, half, 0.0]]:
			var x0 := clampf(band[0], a_lo, a_hi)
			var x1 := clampf(band[1], a_lo, a_hi)
			var z0 := clampf(band[0], b_lo, b_hi)
			var z1 := clampf(band[1], b_lo, b_hi)
			if x1 - x0 > 0.001 or z1 - z0 > 0.001:
				w.quad(gnd, P.call(A, x0, 0.06), P.call(A, x1, 0.06), P.call(B, z1, 0.06), P.call(B, z0, 0.06), dirt.lightened(band[2]), Vector3.UP)
		for s in [-1.0, 1.0]:
			if float(A.o[0 if s < 0.0 else 1]) < 0.0 or float(B.o[0 if s < 0.0 else 1]) < 0.0:
				continue       # this side is still on the road: no fence there
			var e0: Vector3 = P.call(A, s * half, 0.06)
			var e1: Vector3 = P.call(B, s * half, 0.06)
			if grass:
				# the land comes up to it on both sides
				var o0: Vector3 = P.call(A, s * (half + 11.0), 0.0)
				var o1: Vector3 = P.call(B, s * (half + 11.0), 0.0)
				o0.y = floor_y
				o1.y = floor_y
				w.quad(gnd, e0, o0, o1, e1, w._pal_at(i).ground)
				# a low fence of logs
				var r0: Vector3 = P.call(A, s * (half + 0.35), 0.0)
				var r1: Vector3 = P.call(B, s * (half + 0.35), 0.0)
				var wood := (Color("8a6238") if _theme_at(i) != "snow" else Color("7a6a5c")).darkened(0.45 if w._voodoo() else 0.0)
				if j % 3 == 0 and A.whole:
					w.cyl(lit, w.at(r0.x, r0.y - 0.3, r0.z), 0.16, 0.14, 1.25, wood, 6)
				w.quad(lit, r0 + Vector3(0, 0.55, 0), r1 + Vector3(0, 0.55, 0), r1 + Vector3(0, 0.8, 0), r0 + Vector3(0, 0.8, 0), wood.lightened(0.12))
			elif street:
				if j >= int(c.c0) and j < int(c.c1):
					continue
				var grey := dirt.lightened(0.12)
				var up := Vector3(0, 0.75, 0)
				w.quad(lit, e0, e1, e1 + up, e0 + up, grey)
				w.quad(glow if w.is_night() else lit, e0 + up, e1 + up, e1 + up * 1.25, e0 + up * 1.25, Color("ffb02e") * 0.7 if w.is_night() else (Color("ffd23f") if (j / 2) % 2 == 0 else Color("2a2a30")))
				var low := minf(e0.y, e1.y) - floor_y
				var skirt := Vector3(0, low if low < 3.0 else 0.9, 0)
				w.quad(lit, e0, e1, e1 - skirt, e0 - skirt, grey.darkened(0.35))
			elif sky:
				w.quad(lit, e0, e1, e1 - Vector3(0, 0.8, 0), e0 - Vector3(0, 0.8, 0), dirt.lightened(0.4))
				w.quad(glow, P.call(A, s * (half - 0.3), 0.09), e0 + Vector3(0, 0.03, 0), e1 + Vector3(0, 0.03, 0), P.call(B, s * (half - 0.3), 0.09), Color(0.6, 0.6, 0.6) if not w._voodoo() else Color("39ff14"), Vector3.UP)
			else:
				# a bridge of rock in the air: a rough side, embers along the rim so you see where it ends
				w.quad(lit, e0, e1, e1 - Vector3(0, 1.1 + 0.5 * ((j * 7) % 3), 0), e0 - Vector3(0, 1.1 + 0.5 * (((j - 1) * 7) % 3), 0), Color("2a1f1d"))
				if j % 2 == 0:
					w.quad(glow, P.call(A, s * (half - 0.3), 0.09), e0 + Vector3(0, 0.03, 0), e1 + Vector3(0, 0.03, 0), P.call(B, s * (half - 0.3), 0.09), Color("ff7a1a") if not w._voodoo() else Color("39ff14"), Vector3.UP)
		if not over or not A.whole:
			continue
		if sky and j % 7 == 3:       # it lies on little clouds
			for s in [-1.0, 1.0]:
				w.ball(lit, Transform3D(Basis.from_scale(Vector3(1.0, 0.55, 1.0)), (P.call(A, s * 2.4, 0.0) as Vector3) - Vector3(0, 2.1, 0)), 2.6 + 0.6 * ((j / 7) % 2), Color("f7fbff").darkened(0.45 if w._voodoo() else 0.0), 7, 4)
		elif street:
			if w.is_night() and j % 2 == 0 and (j < int(c.c0) or j >= int(c.c1)):      # a dashed line of light down its middle
				w.quad(glow, P.call(A, -0.13, 0.09), P.call(A, 0.13, 0.09), P.call(B, 0.13, 0.09), P.call(B, -0.13, 0.09), w._neon() * 0.55, Vector3.UP)
			var p: Vector3 = P.call(A, 0.0, 0.0)
			if j % 8 == 4 and p.y - floor_y > 3.0 and w._clear_line(tr.pos, float(tr.step), Vector2(p.x, p.z), float(tr.half) + 2.0):
				w.cyl(lit, w.at(p.x, floor_y, p.z), 0.8, 0.8, p.y - floor_y - 0.8, dirt.darkened(0.25), 8)
		elif not grass and j % 9 == 4:
			var p: Vector3 = P.call(A, 0.0, 0.0)
			w.cyl(lit, w.at(p.x, floor_y, p.z), 2.6, 1.6, p.y - floor_y - 1.0, Color("2a1c1a"), 6)
	# its boost pad
	for k in 3:
		var j := int(c.pad) - 1 + k
		var tip := Tracks.at_cut(c, j + 0.9, 0.0) + Vector3(0, 0.1, 0)
		var mid := Tracks.at_cut(c, j + 0.35, 0.0) + Vector3(0, 0.1, 0)
		for s in [-1.0, 1.0]:
			var a := Tracks.at_cut(c, j, s * 1.9) + Vector3(0, 0.1, 0)
			var b := Tracks.at_cut(c, j + 0.55, s * 1.9) + Vector3(0, 0.1, 0)
			w.quad(glow, a, mid, tip, b, w._neon(), Vector3.UP)
	w._mesh(gnd, w._ground if grass else w._lit, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._mesh(lit, w._lit, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._mesh(glow, w._glow, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Does the road's own ground reach in under the shortcut at sample j (or nearly)?
func _near_mouth(c: Dictionary, j: int) -> bool:
	var line: float = float(w.track.limit) if w.track.edge == "grass" else float(w.track.half)
	return int(c.m[j]) >= 0 and absf(c.md[j]) < line + float(c.half) + 3.0

## One row across a shortcut at q (samples): how far its two ends are past the road's edge, and what of it is drawn.
func _row(c: Dictionary, q: float, j: int, whole: bool) -> Dictionary:
	var half: float = c.half
	var row := {"q": q, "j": j, "whole": whole, "near": _near_mouth(c, j), "o": [99.0, 99.0], "lo": -half, "hi": half}
	if not row.near:
		return row
	for side in 2:
		row.o[side] = _past(c, j, Tracks.at_cut(c, q, half * (side * 2 - 1)))[0]
	var o0: float = row.o[0]
	var o1: float = row.o[1]
	if o0 < 0.0 and o1 < 0.0:
		row.hi = -half
	elif o0 < 0.0:
		row.lo = lerpf(-half, half, o0 / (o0 - o1))
	elif o1 < 0.0:
		row.hi = lerpf(-half, half, o0 / (o0 - o1))
	return row

## [metres past the edge of the road's own ground, height of the road there] for a point near a mouth.
func _past(c: Dictionary, j: int, p: Vector3) -> Array:
	var tr: Dictionary = w.track
	var n: int = tr.n
	var best := int(c.m[j])
	var best_d := INF
	for i in range(int(c.m[j]) - 5, int(c.m[j]) + 6):
		var at: Vector3 = tr.pos[posmod(i, n)]
		var d := Vector2(at.x - p.x, at.z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	var m: Vector3 = tr.pos[posmod(best, n)]
	var u := clampf(Vector2(p.x - m.x, p.z - m.z).dot(tr.dir[posmod(best, n)]) / float(tr.step), -1.0, 1.0)
	var fi := best + u
	var mid := Tracks.at(tr, fi, 0.0)
	var one := Tracks.at(tr, fi, 1.0)
	var off := Vector2(p.x - mid.x, p.z - mid.z).dot(Vector2(one.x - mid.x, one.z - mid.z))
	var s := signf(c.md[int(c.a)] if j < int(c.n) / 2 else c.md[int(c.b)])     # the side it leaves on (s0 is where it heads for)
	var i0 := int(floor(fi))
	var line: float = lerpf(tr.lims[posmod(i0, n)], tr.lims[posmod(i0 + 1, n)], fi - i0) if tr.edge == "grass" else float(tr.half)
	return [off * s - line + 0.1, mid.y]       # (a hand's breadth under each other, so no slit is left)

## A point of a row. At the edge of the road it lies at the road's height, three metres on at its own.
func _on_row(c: Dictionary, row: Dictionary, d: float) -> Vector3:
	var p := Tracks.at_cut(c, row.q, d)
	if row.near:
		var past := _past(c, row.j, p)
		p.y = lerpf(past[1], p.y, clampf(float(past[0]) / 3.0, 0.0, 1.0))
	return p

## What hides a mouth of a shortcut: a clump the size of the gap, right behind the line of the barrier.
func _cover(c: Dictionary, first: bool) -> void:
	var tr: Dictionary = w.track
	var line: float = float(tr.limit) + 1.0 if tr.edge == "grass" else float(tr.half) + 2.6
	var j := int(c.a) if first else int(c.b)
	var step := 1 if first else -1
	while absf(c.md[j]) < line and int(c.m[j]) >= 0:
		j += step
	var i := posmod(int(c.i0) if first else int(c.i1), int(tr.n))
	var theme := _theme_at(i)
	var dim := 0.45 if w._voodoo() else 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + i
	var st: SurfaceTool = w.new_st()
	var bits := Color("58b04a")
	for k in 9:
		var x := -3.9 + 7.8 * (k % 5) / 4.0 + (0.8 if k > 4 else 0.0)
		var z := (0.0 if k < 5 else 1.7) + rng.randf_range(-0.3, 0.3)
		var h := rng.randf_range(1.7, 2.6)
		var yaw := rng.randf() * TAU
		match theme:
			"snow":
				bits = Color("f4f8ff")
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1.25, 0.95, 1.0)), Vector3(x, 0.5, z)), h * 0.62, Color("eef5fd").darkened(dim + 0.04 * (k % 2)), 9, 5)
			"lava":
				bits = Color("ff7a1a")
				w.cyl(st, Transform3D(Basis(Vector3.UP, yaw), Vector3(x, -0.2, z)), h * 0.55, h * 0.12, h * 0.95, Color("3a2622").darkened(0.08 * (k % 3)), 5)
			"sky":
				bits = Color("ffffff")
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1.3, 0.9, 1.0)), Vector3(x, 0.8 + 0.3 * (k % 2), z)), h * 0.6, Color("ffffff").darkened(dim + 0.03 * (k % 3)), 8, 5)
			"viral", "city", "newyork":
				bits = Color("c98a4a")
				w.rbox(st, Transform3D(Basis(Vector3.UP, yaw * 0.1), Vector3(x, h * 0.4, z)), Vector3(1.6, h * 0.8, 1.5), [Color("c98a4a"), Color("b0763a"), Color("d9a05a")][k % 3].darkened(dim), 0.08)
			"desert", "egypt", "rome", "tropical":
				bits = Color("c9a05a")
				w.ball(st, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.1, 0.9, 1.1)), Vector3(x, h * 0.4, z)), h * 0.5, [Color("a8925a"), Color("8f8a4a"), Color("bfa060")][k % 3].darkened(dim), 6, 4)
				for q in 4:
					w.rod(st, Vector3(x, h * 0.4, z), Vector3(x, h * 0.4, z) + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1), rng.randf_range(-1, 1)).normalized() * h * 0.72, 0.05, Color("7a6236").darkened(dim), 4, 0.02)
			_:
				var leaf := Color("4aa544") if theme != "japan" else Color("ff9fc0")
				if theme == "france":
					leaf = Color("6fae3a")
				bits = leaf
				if not w.plant(st, "Bush_1", h * 1.1, dim, leaf.darkened(0.08 * (k % 3)), x, z, yaw):
					w.ball(st, w.at(x, h * 0.45, z), h * 0.6, leaf.darkened(dim + 0.08 * (k % 3)), 7, 4)
	var node := Node3D.new()
	var d: Vector2 = c.dir[j]
	node.transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y) * (1.0 if first else -1.0), Vector3.UP), c.pos[j])
	add_child(node)
	var mi: MeshInstance3D = w._mesh(st, w._lit, node)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if w.quality == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p := CPUParticles3D.new()
	p.amount = [14, 22, 46][w.quality]
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 1.1
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.0, 0.8, 0.8)
	p.position.y = 1.0
	p.direction = Vector3(0, 0.8, 0)
	p.spread = 75.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 10.0
	p.gravity = Vector3(0, -12, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.05, 0.24) if theme not in ["snow", "lava"] else Vector3.ONE * 0.22
	p.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = bits.darkened(dim * 0.6)
	m.roughness = 1.0
	p.material_override = m
	node.add_child(p)
	covers.append({"node": mi, "bits": p, "pos": c.pos[j], "t": 0.0})

func _covers(dt: float) -> void:
	for cv in covers:
		if float(cv.t) > 0.0:
			cv.t = float(cv.t) - dt
			# it grows back at the end
			var u := clampf(1.0 - float(cv.t) / 0.6, 0.0, 1.0)
			cv.node.visible = u > 0.0
			cv.node.scale = Vector3.ONE * maxf(0.05, u)
			if float(cv.t) > 0.6:
				cv.node.visible = false
		for k in w.engine.karts:
			if k.out or k.gone or absf(k.y - cv.pos.y) > 4.0:
				continue
			if Vector2(cv.pos.x, cv.pos.z).distance_squared_to(k.pos) < 3.8 * 3.8:
				if float(cv.t) < 0.6 and cv.node.visible:
					cv.bits.restart()
					w.engine.events.append(["rustle", k.id, 0])
				cv.t = COVER_BACK

# ---------- Coin Rush ----------

func _coins() -> void:
	var st: SurfaceTool = w.new_st()
	var turn := Basis(Vector3.RIGHT, PI / 2.0)
	w.cyl(st, Transform3D(turn, Vector3(0, 0, -0.09)), 0.62, 0.62, 0.18, Color.WHITE, 16)
	w.cyl(st, Transform3D(turn, Vector3(0, 0, -0.12)), 0.42, 0.42, 0.24, Color(0.82, 0.82, 0.82), 14)
	var back := Basis(Vector3.RIGHT, -PI / 2.0)
	w.cyl(st, Transform3D(back, Vector3(0, 0, 0.09)), 0.62, 0.62, 0.1, Color.WHITE, 16)
	w.cyl(st, Transform3D(back, Vector3(0, 0, 0.12)), 0.42, 0.42, 0.1, Color(0.82, 0.82, 0.82), 14)
	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
varying vec3 tint;
void vertex() {
	float a = TIME * 3.2 + float(INSTANCE_ID) * 0.35;
	mat3 r = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
	VERTEX = r * VERTEX;
	NORMAL = r * NORMAL;
	tint = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.3;
	SPECULAR = 0.7;
	EMISSION = tint * 0.45;
}
"""
	coin_mat = ShaderMaterial.new()
	coin_mat.shader = sh
	var all: Array = w.engine.coins
	for c0 in range(0, all.size(), COINS_A_GROUP):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = mini(COINS_A_GROUP, all.size() - c0)
		for i in mm.instance_count:
			var c: Dictionary = all[c0 + i]
			var big: bool = int(c.v) > 1
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.001 if big else 1.0)), (c.pos as Vector3) + Vector3(0, 0.95, 0)))
			mm.set_instance_color(i, Color("ffc926"))       # (the big ones were red until 2026-12-27: they looked like something to avoid)
			if big:
				stars[c0 + i] = stars.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = coin_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		coin_mm.append(mm)

	_star_coins(all)

## The ones worth five: twice as big, deep gold with a silver star and beads round the rim, in a halo of light.
func _star_coins(all: Array) -> void:
	if stars.is_empty():
		return
	var st: SurfaceTool = w.new_st()
	var gold := Color("ffb400")
	var pale := Color("ffe88a")
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, s * PI / 2.0)
		w.cyl(st, Transform3D(turn, Vector3(0, 0, -s * 0.13)), 1.0, 1.0, 0.26, gold, 26)
		w.cyl(st, Transform3D(turn, Vector3(0, 0, s * 0.13)), 0.76, 0.74, 0.02, Color("d98a00"), 24)
		var z := s * 0.17
		for k in 10:           # a star of ten facets
			var a0 := PI / 2.0 + TAU * k / 10.0
			var a1 := PI / 2.0 + TAU * (k + 1) / 10.0
			var r0 := 0.68 if k % 2 == 0 else 0.3
			var r1 := 0.3 if k % 2 == 0 else 0.68
			var p0 := Vector3(cos(a0) * r0, sin(a0) * r0, z)
			var p1 := Vector3(cos(a1) * r1, sin(a1) * r1, z)
			var tip := Vector3(0, 0, z + s * 0.12)
			w.quad(st, p0, p1, tip, tip, Color("ffffff") if k % 2 == 0 else Color("d6dde8"), Vector3(0, 0, s))
		for k in 16:
			var a := TAU * k / 16.0
			w.ball(st, w.at(cos(a) * 0.88, sin(a) * 0.88, s * 0.14), 0.06, pale, 5, 3)
	star_mm = MultiMesh.new()
	star_mm.transform_format = MultiMesh.TRANSFORM_3D
	star_mm.use_colors = true
	star_mm.mesh = st.commit()
	star_mm.instance_count = stars.size()
	var halo := MultiMesh.new()          # the light round it: a disc that always looks at the camera
	halo.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 4.6
	halo.mesh = q
	halo.instance_count = stars.size()
	for ci in stars:
		var p: Vector3 = (all[ci].pos as Vector3) + Vector3(0, 1.45, 0)
		star_mm.set_instance_transform(stars[ci], Transform3D(Basis.from_scale(Vector3.ONE * 1.25), p))
		star_mm.set_instance_color(stars[ci], Color.WHITE)
		halo.set_instance_transform(stars[ci], Transform3D(Basis.IDENTITY, p))
	halo_mm = halo
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = 0.55 + 0.45 * sin(a * 9.0 + TIME * 1.6) * sin(a * 5.0 - TIME * 1.1);
	float g = pow(clamp(1.0 - r, 0.0, 1.0), 2.0) * (0.45 + 0.75 * rays) * (0.85 + 0.15 * sin(TIME * 5.0));
	ALBEDO = vec3(1.0, 0.74, 0.22) * g;
}
"""
	var hm := ShaderMaterial.new()
	hm.shader = sh
	for pair in [[star_mm, coin_mat], [halo, hm]]:
		var node := MultiMeshInstance3D.new()
		node.multimesh = pair[0]
		node.material_override = pair[1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

## Coin `ci` has been taken: gone, with a wink of light.
func take_coin(ci: int, quiet: bool = false) -> void:
	var g := ci / COINS_A_GROUP
	if g < coin_mm.size():
		coin_mm[g].set_instance_transform(ci % COINS_A_GROUP, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
		if stars.has(ci) and star_mm != null:
			for mm in [star_mm, halo_mm]:
				mm.set_instance_transform(stars[ci], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
		if quiet:
			return
		var c: Dictionary = w.engine.coins[ci]
		w.blast(Vector2(c.pos.x, c.pos.z), float(c.pos.y) + 0.6, 0.55 if int(c.v) == 1 else 1.5, Color(1.0, 0.85, 0.3, 0.45) if int(c.v) == 1 else Color(1.0, 0.92, 0.55, 0.85))

# ---------- Knockout ----------

func _gate(dt: float) -> void:
	var e = w.engine
	if e.rule != "ko":
		return
	if gate == null:
		gate = Node3D.new()
		var hw: float = float(w.track.half) + 0.7
		var st: SurfaceTool = w.new_st()
		var gl: SurfaceTool = w.new_st()
		for sx in [-1.0, 1.0]:
			w.cyl(st, w.at(sx * hw, -0.5, 0), 0.5, 0.42, 6.6, Color("2a2a33"), 8)
			for k in 4:
				w.cyl(gl, w.at(sx * hw, 0.8 + k * 1.4, 0), 0.56, 0.56, 0.35, Color("ff2f2f"), 8)
		w.box(st, w.at(0, 6.6, 0), Vector3(hw * 2.0 + 1.4, 1.5, 0.5), Color("1a1a22"))
		w.box(gl, w.at(0, 5.75, 0), Vector3(hw * 2.0 + 0.6, 0.16, 0.55), Color("ff2f2f"))
		# a cross in the middle: who is last here is out
		for a in [PI / 4.0, -PI / 4.0]:
			w.box(gl, Transform3D(Basis(Vector3.BACK, a), Vector3(0, 6.6, 0.28)), Vector3(1.35, 0.26, 0.06), Color("ff2f2f"))
		w._mesh(st, w._lit, gate)
		w._mesh(gl, w._glow, gate).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gate)
	if gate_for != int(e.ko_next):
		gate_for = int(e.ko_next)
		var i := int(round(e.ko_at(gate_for)))
		var last: bool = i >= int(e.laps) * int(w.track.n) - 2
		var si := posmod(i, int(w.track.n))
		var d: Vector2 = w.track.dir[si]
		gate.transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), w.track.pos[si])
		gate.visible = not last and gate_for < e.karts.size() - 1     # the last one is the finish line itself

# ---------- the slipstream (owner 2026-12-26: "small faint lines between the player and the car in front") ----------

func _slip(dt: float) -> void:
	while streaks.size() < w.cams.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var qm := BoxMesh.new()
		qm.size = Vector3(0.04, 0.04, 1.0)
		mm.mesh = qm
		mm.instance_count = STREAKS
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 800, 8000))
		node.visible = false
		add_child(node)
		streaks.append({"node": node, "mm": mm, "on": 0.0, "of": -1})
	for ci in w.cams.size():
		var s: Dictionary = streaks[ci]
		var k = w.engine.kart(int(w.cams[ci].kart))
		if k.drafting and k.draft_of >= 0:
			s.of = k.draft_of
		s.on = move_toward(float(s.on), 1.0 if k.drafting else 0.0, dt * (3.0 if k.drafting else 2.2))
		s.node.visible = float(s.on) > 0.01 and int(s.of) >= 0
		if not s.node.visible:
			continue
		var o = w.engine.kart(int(s.of))
		var a := Vector3(o.pos.x, o.y, o.pos.y)          # from the kart in front...
		var b := Vector3(k.pos.x, k.y, k.pos.y)          # ...back to this one
		var run := b - a
		var far := run.length()
		if far < 1.0 or far > 30.0:
			s.node.visible = false
			continue
		var dir := run / far
		var side := dir.cross(Vector3.UP).normalized()
		var basis_ := Basis(side, Vector3.UP, -dir).orthonormalized()
		# the nearer the pull is to paying out, the quicker and clearer they stream
		var charge := clampf(k.draft_t / 1.4, 0.0, 1.0)
		for i in STREAKS:
			var seed_ := float(i) * 0.618034
			var u := fposmod(seed_ * 3.7 + w.clock * (1.5 + 1.1 * charge) * (0.8 + 0.4 * fposmod(seed_, 1.0)), 1.0)
			var ang := TAU * fposmod(seed_, 1.0)
			# round the tail of the one, drawing in to the nose of the other
			var wide := lerpf(1.0, 1.75, u)      # they part around the kart behind, or its own body would hide them
			var len := lerpf(1.4, 3.2, fposmod(seed_ * 5.3, 1.0)) * (0.8 + 0.5 * charge)
			var p := a + dir * lerpf(1.4, far + 0.6, u) + side * cos(ang) * wide + Vector3(0, 0.95 + sin(ang) * lerpf(0.6, 0.85, u), 0)
			s.mm.set_instance_transform(i, Transform3D(basis_.scaled_local(Vector3(1, 1, len)), p))
			s.mm.set_instance_color(i, Color(0.85, 0.95, 1.0, sin(u * PI) * (0.42 + 0.33 * charge) * float(s.on)))

func update(dt: float) -> void:
	if w.engine == null:
		return
	_covers(dt)
	_gate(dt)
	_slip(dt)

extends RefCounted

## Road Rage: the six tracks as DATA, and the builder that turns a track's control points into an
## evenly spaced centre line (one sample every STEP metres) the race engine and the 3D world share.
##
## A track: "pts" = closed loop of [x, z, height]; "width" of the road; "edge" = what waits past the
## road ("grass": a slow shoulder then a barrier, "wall": a barrier right at the edge, "fall": nothing,
## you drop and are put back); "grip" (1 = tarmac, lower = ice); "boosts" = boost pads as
## [lap fraction, sideways offset in road widths]; "boxes" = item box rows as lap fractions;
## "mud" = slow patches as [lap fraction, sideways offset in road widths, radius].
## Names are shown through tr() by the game (tools/i18n/es.json).

const STEP := 2.0
const SCALE := 1.5       # the control points below are drawn small; the road is this much bigger
const SHOULDER := 7.0   # the slow strip between the road and the barrier ("grass" edges)

const TRACKS := [
	{"id": "speedway", "name": "Sunset Speedway", "theme": "meadow", "width": 15.0, "edge": "grass", "grip": 1.0, "laps": 3,
		"pts": [[0, 0, 0], [60, 0, 0], [110, 10, 0], [130, 45, 1], [110, 85, 2], [70, 95, 2], [40, 84, 1], [10, 95, 1], [-40, 90, 0], [-65, 55, 0], [-50, 15, 0]],
		"boosts": [[0.08, 0.0], [0.47, -0.2], [0.78, 0.2]],
		"boxes": [0.16, 0.42, 0.68, 0.9],
		"mud": []},
	{"id": "canyon", "name": "Cactus Canyon", "theme": "desert", "width": 16.0, "edge": "grass", "grip": 0.95, "laps": 3,
		"pts": [[0, 0, 0], [70, -10, 0], [130, 20, 2], [150, 70, 5], [110, 110, 7], [60, 90, 5], [30, 130, 3], [-30, 140, 1], [-80, 110, 0], [-78, 62, 2], [-102, 26, 3], [-62, -16, 1]],
		"boosts": [[0.05, 0.0], [0.36, 0.25], [0.6, -0.25], [0.86, 0.0]],
		"boxes": [0.13, 0.3, 0.52, 0.74, 0.93],
		"mud": [[0.22, 0.25, 4.0], [0.44, -0.2, 4.5], [0.66, 0.2, 4.0], [0.8, -0.25, 4.0]]},
	{"id": "frost", "name": "Frostbite Pass", "theme": "snow", "width": 15.0, "edge": "grass", "grip": 0.55, "laps": 3,
		"pts": [[0, 0, 0], [50, 0, 0], [90, -30, 3], [140, -20, 6], [160, 30, 9], [120, 60, 7], [130, 110, 4], [80, 130, 2], [40, 100, 4], [0, 122, 6], [-48, 98, 4], [-62, 48, 2], [-42, 6, 0]],
		"boosts": [[0.1, 0.0], [0.5, 0.0], [0.82, 0.2]],
		"boxes": [0.2, 0.4, 0.62, 0.88],
		"mud": [[0.3, -0.2, 3.5], [0.7, 0.25, 3.5]]},
	{"id": "overpass", "name": "Neon Overpass", "theme": "city", "width": 14.0, "edge": "wall", "grip": 1.0, "laps": 3,
		"pts": [[-80, -38, 0], [-40, -30, 0], [0, 0, 0], [40, 30, 0], [80, 38, 0], [112, 0, 0], [80, -38, 0], [40, -30, 4], [0, 0, 8], [-40, 30, 4], [-80, 38, 0], [-112, 0, 0]],
		"boosts": [[0.03, 0.0], [0.3, 0.0], [0.55, 0.0], [0.8, 0.0]],
		"boxes": [0.1, 0.36, 0.6, 0.86],
		"mud": []},
	{"id": "magma", "name": "Magma Keep", "theme": "lava", "width": 13.0, "edge": "fall", "grip": 1.0, "laps": 3,
		"pts": [[0, 0, 4], [50, -15, 4], [90, 10, 6], [80, 55, 9], [40, 50, 11], [18, 85, 9], [52, 112, 6], [20, 140, 4], [-30, 120, 6], [-30, 75, 9], [-70, 60, 7], [-80, 15, 5], [-40, -10, 4]],
		"boosts": [[0.06, 0.0], [0.5, 0.0], [0.9, 0.0]],
		"boxes": [0.14, 0.34, 0.58, 0.8],
		"mud": []},
	{"id": "stratos", "name": "Stratos Loop", "theme": "sky", "width": 17.0, "edge": "fall", "grip": 0.9, "laps": 3,
		"pts": [[0, 0, 20], [80, 0, 20], [140, 30, 26], [150, 90, 34], [100, 130, 30], [40, 110, 22], [0, 140, 16], [-60, 130, 12], [-100, 80, 16], [-90, 20, 22], [-50, -10, 20]],
		"boosts": [[0.04, 0.0], [0.2, 0.25], [0.38, -0.25], [0.55, 0.0], [0.72, 0.25], [0.9, -0.25]],
		"boxes": [0.12, 0.3, 0.48, 0.66, 0.84],
		"mud": []},
]

const CUPS := [
	{"id": "rookie", "name": "Rookie Cup", "tracks": [0, 1, 2]},
	{"id": "rage", "name": "Rage Cup", "tracks": [3, 4, 5]},
]

static func count() -> int:
	return TRACKS.size()

static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

## The track as samples: {n, pos (Vector3 per sample), dir / right (Vector2 in x-z), curv (signed,
## + = bends right), length, plus the track's own fields, with boosts / boxes / mud placed on samples}.
static func build(index: int) -> Dictionary:
	var def: Dictionary = TRACKS[index]
	var pts: Array = def.pts
	var m := pts.size()
	var dense: Array[Vector3] = []
	for i in m:
		var p: Array = []
		for k in [-1, 0, 1, 2]:
			var q: Array = pts[(i + k + m) % m]
			p.append(Vector3(q[0] * SCALE, q[2], q[1] * SCALE))
		for j in 32:
			dense.append(_cr(p[0], p[1], p[2], p[3], j / 32.0))
	# lengths in the x-z plane (heights are gentle), then even steps
	var total := 0.0
	var acc: Array[float] = [0.0]
	for i in dense.size():
		var a := dense[i]
		var b := dense[(i + 1) % dense.size()]
		total += Vector2(b.x - a.x, b.z - a.z).length()
		acc.append(total)
	var n := int(round(total / STEP))
	var step := total / n
	var pos := PackedVector3Array()
	var j := 0
	for i in n:
		var want := i * step
		while acc[j + 1] < want:
			j += 1
		var u := (want - acc[j]) / maxf(acc[j + 1] - acc[j], 0.0001)
		pos.append(dense[j].lerp(dense[(j + 1) % dense.size()], u))
	var dir := PackedVector2Array()
	var right := PackedVector2Array()
	var curv := PackedFloat32Array()
	for i in n:
		var a := pos[(i - 1 + n) % n]
		var b := pos[(i + 1) % n]
		var d := Vector2(b.x - a.x, b.z - a.z).normalized()
		dir.append(d)
		right.append(Vector2(-d.y, d.x))
	for i in n:
		curv.append(dir[(i - 1 + n) % n].angle_to(dir[(i + 1) % n]) / (2.0 * step))
	var t := {"n": n, "pos": pos, "dir": dir, "right": right, "curv": curv, "step": step, "length": total, "index": index}
	for key in ["id", "name", "theme", "width", "edge", "grip", "laps"]:
		t[key] = def[key]
	var half: float = float(def.width) / 2.0
	t["half"] = half
	t["limit"] = half + (SHOULDER if def.edge == "grass" else 0.3)
	var boosts: Array = []
	for b in def.boosts:
		boosts.append({"i": int(float(b[0]) * n) % n, "d": float(b[1]) * float(def.width)})
	t["boosts"] = boosts
	var boxes: Array = []
	for f in def.boxes:
		var bi := int(float(f) * n) % n
		for lane in [-0.3, -0.1, 0.1, 0.3]:
			boxes.append({"i": bi, "d": lane * float(def.width)})
	t["boxes"] = boxes
	var mud: Array = []
	for z in def.mud:
		mud.append({"i": int(float(z[0]) * n) % n, "d": float(z[1]) * float(def.width), "r": float(z[2])})
	t["mud"] = mud
	return t

## A point on the track: sample i (may be fractional), d metres to the right of the centre line.
static func at(t: Dictionary, fi: float, d: float) -> Vector3:
	var n: int = t.n
	var i0 := int(floor(fi))
	var u := fi - i0
	var a: Vector3 = t.pos[posmod(i0, n)]
	var b: Vector3 = t.pos[posmod(i0 + 1, n)]
	var r: Vector2 = t.right[posmod(i0, n)].lerp(t.right[posmod(i0 + 1, n)], u)
	var p := a.lerp(b, u)
	return Vector3(p.x + r.x * d, p.y, p.z + r.y * d)

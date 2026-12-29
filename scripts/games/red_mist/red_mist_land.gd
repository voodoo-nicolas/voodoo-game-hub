extends RefCounted

## Red Mist: the lie of the land in each place. Pure maths, no Nodes: the rules (red_mist_engine.gd) and the 3D view
## (red_mist_world.gd) both read height(x, d) from here, so what you see is what stops a bullet.
##
## x is the picture's x (0..2400), d the range in metres. A column of the grid is one line of sight from the hide, so
## whether a spot can be seen is a question of one column only: after the hills are laid, everything on the way to a
## post, a path or the road is cut down until it is in plain view (_clear_views).
## Metres right of the middle at range d: (x - 1200) * d / F.

const F := 3333.333
const MID := 1200.0
const EYE := 15.0            # the hide, metres above the valley floor
const X0 := -700.0
const DX := 25.0
const NX := 153              # columns: -700 .. 3100
const D0 := 36.0
const D1 := 1700.0
const NR := 168              # rows, closer together near the hide

## Still water: [x, d, half width in picture units, half depth in metres]. The ground dips under it.
const LAKES := {
	"alpine": [[2010.0, 322.0, 250.0, 30.0]],
	"desert": [[455.0, 566.0, 120.0, 22.0]],
	"jungle": [[770.0, 548.0, 230.0, 36.0]],
}
## How deep a building of each kind goes back from its front, in metres (its foundations are level).
const DEEP := {"cabin": 7.0, "hut": 5.0, "tent": 5.0, "tower": 4.0, "sandbags": 1.5, "truck": 2.6, "jeep": 2.2, "mast": 2.0, "tank": 15.0, "pipes": 2.0,
	"flare": 3.0, "containers": 6.0, "crane": 14.0, "ship": 18.0, "lighthouse": 7.0, "station": 8.0, "watertower": 5.0, "railcar": 3.0, "trestle": 5.0,
	"ruin": 5.0, "stilt": 7.0, "temple": 60.0, "block": 20.0, "billboard": 1.0, "watertank": 4.0, "chapel": 14.0, "barn": 12.0, "pylon": 3.0, "fort": 26.0,
	"pumpjack": 9.0, "wreck": 10.0, "warehouse": 30.0, "mine": 6.0, "bunker": 8.0, "wall": 1.0, "light": 1.0, "gate": 3.0, "falls": 10.0, "statue": 6.0, "scaffold": 8.0, "bridge": 6.0}

var loc := ""
var h := PackedFloat32Array()        # metres above the valley floor, NX * NR
var worn := PackedFloat32Array()     # 0..1: trodden or driven bare
var paved := PackedFloat32Array()    # 0..1: the road
var waters: Array = []               # [x, d, rx, rd, level]
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
static var _kept := {}

static func of(place: String, lay: Dictionary) -> RefCounted:
	if not _kept.has(place):
		var l = (load("res://scripts/games/red_mist/red_mist_land.gd") as GDScript).new()
		l._make(place, lay)
		_kept[place] = l
	return _kept[place]

static func row_d(j: float) -> float:
	return D0 * pow(D1 / D0, j / float(NR - 1))

static func d_row(d: float) -> float:
	return log(maxf(d, 1.0) / D0) / log(D1 / D0) * float(NR - 1)

static func metres(x: float, d: float) -> float:
	return (x - MID) * d / F

var sea := -999.0                    # the level of the open water (harbour)

func height(x: float, d: float) -> float:
	return maxf(_read(h, x, d), sea)

func bare(x: float, d: float) -> float:
	return _read(worn, x, d)

func _read(a: PackedFloat32Array, x: float, d: float) -> float:
	var fi := clampf((x - X0) / DX, 0.0, NX - 1.001)
	var fj := clampf(d_row(d), 0.0, NR - 1.001)
	var i := int(fi)
	var j := int(fj)
	fi -= i
	fj -= j
	var k := j * NX + i
	return lerpf(lerpf(a[k], a[k + 1], fi), lerpf(a[k + NX], a[k + NX + 1], fi), fj)

## The first ground on the line of sight through the picture's point (x, y), between the ranges a and b (0 = none: sky).
func seen_at(x: float, y: float, a: float = D0, b: float = D1) -> float:
	var slope := (470.0 - y) / F            # metres up per metre out
	var last := a
	var j := maxi(int(d_row(a)), 0)
	while j < NR:
		var d := minf(row_d(j), b)
		if d > a and height(x, d) >= EYE + slope * d:
			var lo := last
			for q in 7:
				var m := (lo + d) * 0.5
				if height(x, m) >= EYE + slope * m:
					d = m
				else:
					lo = m
			return d
		last = d
		if d >= b:
			break
		j += 1
	return 0.0

func normal(x: float, d: float) -> Vector3:
	var e := 2.0
	var dx := e * F / d
	var gx := (height(x + dx, d) - height(x - dx, d)) / (2.0 * e)
	# straight away from the camera the picture's x of a fixed metre moves: follow the metre, not the column
	var m := metres(x, d)
	var gd := (height(MID + m * F / (d + e), d + e) - height(MID + m * F / (d - e), d - e)) / (2.0 * e)
	return Vector3(-gx, 1.0, gd).normalized()

# ---------- making it ----------

func _ss(a: float, b: float, v: float) -> float:
	return smoothstep(a, b, v)

func _make(place: String, lay: Dictionary) -> void:
	loc = place
	sea = -1.4 if place == "harbour" else -999.0
	_n1.seed = 11 + place.length() * 7
	_n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n1.frequency = 0.0075
	_n1.fractal_octaves = 3
	_n2.seed = 97 + place.length()
	_n2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n2.frequency = 0.0042
	_n2.fractal_octaves = 2
	h.resize(NX * NR)
	worn.resize(NX * NR)
	paved.resize(NX * NR)
	for j in NR:
		var d := row_d(j)
		for i in NX:
			h[j * NX + i] = _raw(X0 + i * DX, d)
	for q in LAKES.get(place, []):
		_dig(q)
	for p in lay.paths:                      # the tracks people walk
		if p.size() < 4:
			for k in 13:
				var x := lerpf(float(p[0]), float(p[1]), k / 12.0)
				_level_line(x, float(p[2]), lerpf(float(p[0]), float(p[1]), minf(k + 1, 12) / 12.0), float(p[2]), 1.2, 4.0, 0.75, 0.0)
	_road(lay.road)
	for s in lay.structures:
		if float(s.get("base", 0.0)) > 0.0:
			continue
		var t := str(s.t)
		if t == "ship":                      # afloat
			continue
		_level(float(s.x), float(s.d), float(s.get("w", 4.0)), float(DEEP.get(t, 4.0)), 10.0 if t in ["trestle", "temple", "fort", "warehouse"] else 6.0, 0.0 if t in ["trestle", "falls", "ship"] else 0.7)
	for p in lay.posts:
		if float(p[2]) <= 0.0:
			var y := INF                     # behind sandbags or by a door: on the same level as those
			for s in lay.structures:
				if absf(float(s.d) - float(p[1])) < 8.0 and absf(float(s.x) - float(p[0])) * float(p[1]) / F < float(s.get("w", 4.0)) * 0.5 + 4.0 and float(s.get("base", 0.0)) <= 0.0:
					y = height(float(s.x), float(s.d))
			_level(float(p[0]), float(p[1]) - 1.0, 2.4, 2.4, 4.0, 0.5, y)
	for r in lay.drums:
		if r.size() < 3:
			_level(float(r[0]), float(r[1]) - 0.6, 1.4, 1.4, 3.0, 0.4)
	_clear_views(lay)

func _raw(x: float, d: float) -> float:
	var u := (x - MID) / MID
	var m := metres(x, d)
	var n := _n1.get_noise_2d(m, d)                # -1..1, hills some hundred metres apart
	var n2 := _n2.get_noise_2d(m + 300.0, d)
	var y := 0.0
	match loc:
		"alpine":
			var side := _ss(0.30, 1.0, absf(u + 0.10 * sin(d * 0.006)))
			y = 30.0 * _ss(330.0, 1000.0, d) + 85.0 * _ss(900.0, 1700.0, d)
			y += side * (9.0 * _ss(160.0, 420.0, d) + 40.0 * _ss(380.0, 1000.0, d) + 70.0 * _ss(850.0, 1600.0, d))
			y += n * (0.6 + 7.0 * _ss(220.0, 800.0, d)) + n2 * 12.0 * _ss(600.0, 1200.0, d)
			y += 6.0 * _ss(125.0, 45.0, d)
		"desert":
			var crest := 1.0 - absf(_n1.get_noise_2d(m * 0.7, d * 1.5))
			y = 17.0 * _ss(400.0, 1100.0, d) + 22.0 * _ss(1050.0, 1700.0, d) + u * u * 7.0 * _ss(150.0, 700.0, d)
			y += (crest * crest - 0.55) * (1.0 + 11.0 * _ss(420.0, 1100.0, d))
			y += 5.0 * _ss(125.0, 45.0, d)
		"harbour":
			y = 0.0 if d < 600.0 else -7.0
			var isle := Vector2(m - metres(420.0, 1300.0), (d - 1312.0) * 1.0).length()
			y = maxf(y, 5.5 - isle * 0.22 + n * 1.5) if d > 900.0 else y
			var cape := _ss(0.72, 1.05, u) * _ss(960.0, 1250.0, d)
			y = maxf(y, -7.0 + cape * (52.0 + 30.0 * n))
			var cape2 := _ss(-0.95, -1.35, u) * _ss(780.0, 1050.0, d)
			y = maxf(y, -7.0 + cape2 * (44.0 + 26.0 * n2))
		"canyon":
			var wall := maxf(_ss(-0.50, -0.90, u + n2 * 0.10), _ss(0.50, 0.90, u + n2 * 0.10)) * _ss(215.0, 500.0, d)
			var up := wall * (40.0 + 34.0 * _ss(500.0, 900.0, d)) + n * 3.0 * _ss(200.0, 500.0, d)
			var shelf := (22.5 + 5.0 * _ss(655.0, 800.0, d)) * _ss(592.0, 622.0, d) * maxf(_ss(800.0, 752.0, x), _ss(1600.0, 1648.0, x))
			var back := 30.0 * _ss(705.0, 780.0, d + n * 26.0) + 40.0 * _ss(850.0, 1000.0, d + n2 * 60.0) + 50.0 * _ss(1150.0, 1400.0, d)
			var rim := _n2.get_noise_2d(m * 0.55 + 900.0, d * 0.35)      # the far wall is broken into tables and gaps
			back = back * (1.0 + 0.55 * _steps(rim * 2.0, 0.5) * _ss(820.0, 1050.0, d))
			y = maxf(maxf(_steps(up, 9.0), shelf), _steps(back, 12.0)) + n * 0.7
			y += 5.0 * _ss(125.0, 45.0, d)
		"jungle":
			var side := _ss(0.35, 1.05, absf(u))
			y = 9.0 * _ss(430.0, 720.0, d) + 26.0 * _ss(800.0, 1100.0, d) + 70.0 * _ss(1050.0, 1700.0, d)
			y += side * (5.0 * _ss(170.0, 380.0, d) + 26.0 * _ss(400.0, 900.0, d) + 40.0 * _ss(900.0, 1500.0, d))
			y += n * (0.7 + 4.5 * _ss(260.0, 800.0, d)) + n2 * 9.0 * _ss(700.0, 1200.0, d)
			y += 6.0 * _ss(125.0, 45.0, d)
		"city":
			y = 0.0
	return y

## Table land: flat shelves with steep steps between them.
func _steps(v: float, each: float) -> float:
	var q := v / each
	return (floorf(q) + _ss(0.52, 1.0, q - floorf(q))) * each

func _cols(m0: float, m1: float, d: float) -> Vector2i:
	return Vector2i(clampi(floori((MID + m0 * F / d - X0) / DX), 0, NX - 1), clampi(ceili((MID + m1 * F / d - X0) / DX), 0, NX - 1))

## Levels a rectangle (a building's foundations) to the height at its front, blending out over `soft` metres.
func _level(x: float, d: float, w: float, deep: float, soft: float, wear: float, y: float = INF) -> void:
	if y == INF:
		y = height(x, d)
	var m := metres(x, d)
	for j in range(maxi(floori(d_row(d - soft - 1.0)), 0), mini(ceili(d_row(d + deep + soft + 1.0)), NR - 1) + 1):
		var dd := row_d(j)
		var c := _cols(m - w * 0.5 - soft, m + w * 0.5 + soft, dd)
		for i in range(c.x, c.y + 1):
			var mm := metres(X0 + i * DX, dd)
			var out := Vector2(maxf(absf(mm - m) - w * 0.5, 0.0), maxf(maxf(d - 0.8 - dd, dd - d - deep), 0.0)).length()
			var k := 1.0 - _ss(0.0, soft, out)
			# always flat under the feet: the grid is coarser than a post
			if out < maxf(DX * dd / F, dd * 0.023) * 0.75:
				k = 1.0
			var q := j * NX + i
			h[q] = lerpf(h[q], y, k)
			worn[q] = maxf(worn[q], wear * k)

func _level_line(xa: float, da: float, xb: float, db: float, half: float, soft: float, wear: float, road: float, ya: float = INF, yb: float = INF) -> void:
	if ya == INF:
		ya = height(xa, da)
		yb = height(xb, db)
	var a := Vector2(metres(xa, da), da)
	var b := Vector2(metres(xb, db), db)
	var far := half + soft
	for j in range(maxi(floori(d_row(minf(da, db) - far)), 0), mini(ceili(d_row(maxf(da, db) + far)), NR - 1) + 1):
		var dd := row_d(j)
		var c := _cols(minf(a.x, b.x) - far, maxf(a.x, b.x) + far, dd)
		for i in range(c.x, c.y + 1):
			var p := Vector2(metres(X0 + i * DX, dd), dd)
			var t := clampf((p - a).dot(b - a) / maxf(a.distance_squared_to(b), 0.01), 0.0, 1.0)
			var out := maxf(p.distance_to(a.lerp(b, t)) - half, 0.0)
			var k := 1.0 - _ss(0.0, soft, out)
			var q := j * NX + i
			h[q] = lerpf(h[q], lerpf(ya, yb, t), k)
			var kk := 1.0 - _ss(0.0, 1.6, out)
			worn[q] = maxf(worn[q], wear * kk)
			paved[q] = maxf(paved[q], road * kk)

func _road(pts: Array) -> void:
	var xs: Array[Vector2] = []
	for i in range(1, pts.size()):
		var a := Vector2(pts[i - 1][0], pts[i - 1][1])
		var b := Vector2(pts[i][0], pts[i][1])
		var n := maxi(int(absf(b.x - a.x) / 60.0), int(absf(b.y - a.y) / 14.0)) + 1
		for k in n:
			xs.append(a.lerp(b, float(k) / n))
	xs.append(Vector2(pts[-1][0], pts[-1][1]))
	var ys := PackedFloat32Array()
	for p in xs:
		ys.append(height(p.x, p.y))
	for r in 4:                              # a road does not follow every bump
		var was := ys.duplicate()
		for i in range(1, ys.size() - 1):
			ys[i] = (was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25
	for i in range(1, xs.size()):
		_level_line(xs[i - 1].x, xs[i - 1].y, xs[i].x, xs[i].y, 3.2, 7.0, 0.95, 1.0, ys[i - 1], ys[i])

func _dig(q: Array) -> void:
	var x: float = q[0]
	var d: float = q[1]
	var level := INF
	for k in 24:                             # the water stands at the lowest point of its shore
		var a := TAU * k / 24.0
		level = minf(level, height(x + cos(a) * float(q[2]) * 1.05, d + sin(a) * float(q[3]) * 1.05))
	level = maxf(level, height(x, d - float(q[3])) - 1.2)
	waters.append([x, d, q[2], q[3], level])
	for j in NR:
		var dd := row_d(j)
		for i in NX:
			var xx := X0 + i * DX
			var ang := atan2((dd - d) / float(q[3]), (xx - x) / float(q[2]))
			var r := Vector2((xx - x) / float(q[2]), (dd - d) / float(q[3])).length() * (1.0 + 0.09 * sin(ang * 3.0 + 1.0) + 0.05 * sin(ang * 7.0))
			if r < 1.9:
				var k := j * NX + i
				var bank := lerpf(level + 0.25, h[k], _ss(1.0, 1.9, r))
				h[k] = bank if r > 1.0 else level + 0.25 - 1.7 * _ss(1.0, 0.72, r)

## Whoever stands or walks somewhere must be seen from the hide: what is in the way is cut down to the line of sight.
func _clear_views(lay: Dictionary) -> void:
	var spots: Array = []
	for p in lay.posts:
		if float(p[2]) < 1.0:
			spots.append([float(p[0]), float(p[1]), 1.6, minf(float(p[3]) * 1.6, 0.6)])
	for p in lay.paths:
		if p.size() < 4:
			var n := int((float(p[1]) - float(p[0])) / 12.0) + 2
			for k in n:
				spots.append([lerpf(float(p[0]) - 12.0, float(p[1]) + 12.0, k / float(n - 1)), float(p[2]), 1.4, 0.0])
	for i in range(1, lay.road.size()):
		var a: Array = lay.road[i - 1]
		var b: Array = lay.road[i]
		for k in 16:
			spots.append([lerpf(a[0], b[0], k / 15.0), lerpf(a[1], b[1], k / 15.0), 3.6, 0.3])
	for s in lay.structures:
		if float(s.get("base", 0.0)) <= 0.0 and str(s.t) != "ship":
			for k in 3:
				spots.append([float(s.x) + (k - 1) * float(s.get("w", 4.0)) * 0.45 * F / float(s.d), float(s.d), 2.0, 0.7])
	for r in lay.drums:
		if r.size() < 3:
			spots.append([float(r[0]), float(r[1]), 1.0, 0.1])
	spots.sort_custom(func(p, q): return p[1] > q[1])
	for s in spots:
		var d: float = s[1]
		var top := height(s[0], d) + float(s[3])
		var slope := (top - EYE) / d
		var j1 := mini(floori(d_row(d - 1.5)), NR - 1)
		for j in range(0, j1 + 1):
			var dd := row_d(j)
			var line := EYE + slope * dd - 0.12
			var m: float = metres(s[0], dd)
			var wide: float = maxf(float(s[2]) * dd / d, DX * dd / F * 1.01)
			var c := _cols(m - wide - 14.0, m + wide + 14.0, dd)
			for i in range(c.x, c.y + 1):
				var out := maxf(absf(metres(X0 + i * DX, dd) - m) - wide, 0.0)
				var q := j * NX + i
				h[q] = minf(h[q], line + out * 0.4)

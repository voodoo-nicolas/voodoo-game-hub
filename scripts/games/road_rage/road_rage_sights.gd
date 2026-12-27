extends RefCounted

## Road Rage: one great sight per country (2026-12-27, owner: "keep working on the graphics in the scenery"): something
## tall you steer towards and remember the track by. Placed once per stretch where most of the lap looks at it
## (road_rage_rome.gd open_spot); Rome's own is the arena. Each function builds round the origin, its front to +z.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const Rome = preload("res://scripts/games/road_rage/road_rage_rome.gd")
const Peaks = preload("res://scripts/games/road_rage/road_rage_peaks.gd")

## theme -> [builder, metres round, scale]
const ALL := {"meadow": ["wheel", 21.0], "desert": ["palace", 26.0], "snow": ["ice_castle", 24.0], "city": ["neon_wheel", 24.0], "lava": ["volcano", 60.0], "sky": ["cloud_castle", 24.0], "tropical": ["lighthouse", 15.0],
	"japan": ["castle", 20.0], "mountain": ["fort", 26.0], "newyork": ["lady", 14.0], "egypt": ["sphinx", 26.0], "france": ["iron", 15.0]}
## A second one, where a country has two.
const ALSO := {"france": ["chateau", 26.0]}

static func build(w, theme: String) -> void:
	if ALL.has(theme):
		_put(w, theme, ALL[theme])
	if ALSO.has(theme):
		_put(w, theme, ALSO[theme])

static func _put(w, theme: String, what: Array) -> void:
	var tr: Dictionary = w.track
	var n := int(tr.n)
	var a := int(w._span[0])
	var b := int(w._span[1]) if int(w._span[1]) >= 0 else n - 1
	var r: float = what[1]
	var spot := Rome.open_spot(w, r, float(a) / n, float(b) / n)
	if spot == Vector3.INF:
		return
	if theme == "sky":
		spot.y = tr.pos[a].y + 2.0
	var near: Vector3 = tr.pos[a]
	for i in range(a, b, 4):
		var p: Vector3 = tr.pos[i]
		if Vector2(p.x - spot.x, p.z - spot.z).length_squared() < Vector2(near.x - spot.x, near.z - spot.z).length_squared():
			near = p
	var look := Vector3(near.x - spot.x, 0, near.z - spot.z)
	var dim := 0.45 if w._voodoo() else 0.0
	var pair: Array = w.Fx.keep("sight|%s|%.2f" % [what[0], dim], func() -> Array:
		var st: SurfaceTool = w.new_st()
		var gl: SurfaceTool = w.new_st()
		_make(w, what[0], st, gl, dim)
		return [st.commit(), gl.commit()])
	w.whole = true
	w._place(pair[0], pair[1], [Transform3D(Basis.looking_at(-look, Vector3.UP), spot)])
	w.whole = false
	w.reserved.append([Vector2(spot.x, spot.z), r])
	var see := a
	var most := -INF
	for j in range(a, b):
		var to_it := Vector2(spot.x - tr.pos[j].x, spot.z - tr.pos[j].z)
		var v := to_it.normalized().dot(tr.dir[j]) - absf(to_it.length() - 110.0) / 300.0
		if v > most and not Tracks.built_over(tr, j, 6):
			most = v
			see = j
	w.set_meta("arena", see)

static func _make(w, what: String, st: SurfaceTool, gl: SurfaceTool, dim: float) -> void:
	match what:
		"wheel":
			_wheel(w, st, null, dim)
		"neon_wheel":
			_wheel(w, st, gl, dim)
		"palace":
			_palace(w, st, gl, dim)
		"ice_castle":
			_spires(w, st, gl, dim, Color("a8d8f5"), Color("dff3ff"), Color("5fb4ea"), true)
		"cloud_castle":
			for k in 9:
				var a := TAU * k / 9.0
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.5, 1.0)), Vector3(cos(a) * 13.0, -4.0 + (k % 3), sin(a) * 13.0)), 8.0, Color("ffffff").darkened(dim + 0.02 * (k % 3)), 10, 6)
			_spires(w, st, gl, dim, Color("fff6fb"), Color("ff9ccb"), Color("8fb4ff"), false)
			for k in 6:            # a rainbow over it
				var c := Color.from_hsv(k / 7.0, 0.55, 1.0).darkened(dim)
				for q in 26:
					var a0 := PI * q / 26.0
					var a1 := PI * (q + 1) / 26.0
					var r0 := 34.0 + k * 1.3
					w.quad(st, Vector3(cos(a0) * r0, sin(a0) * r0 - 4.0, -12), Vector3(cos(a1) * r0, sin(a1) * r0 - 4.0, -12), Vector3(cos(a1) * (r0 + 1.3), sin(a1) * (r0 + 1.3) - 4.0, -12), Vector3(cos(a0) * (r0 + 1.3), sin(a0) * (r0 + 1.3) - 4.0, -12), c, Vector3(0, 0, 1))
		"volcano":
			_volcano(w, st, gl, dim)
		"lighthouse":
			_lighthouse(w, st, gl, dim)
		"castle":
			_castle(w, st, dim)
		"fort":
			_fort(w, st, dim)
		"lady":
			_lady(w, st, gl, dim)
		"sphinx":
			_sphinx(w, st, dim)
		"iron":
			_iron(w, st, dim)
		"chateau":
			_chateau(w, st, dim)

## A big wheel with cabins; at night (gl) its spokes are lights.
static func _wheel(w, st: SurfaceTool, gl, dim: float) -> void:
	var r := 19.0
	var c := Vector3(0, r + 4.5, 0)
	var steel := Color("eef2f8").darkened(dim) if gl == null else Color("2c3154")
	var cols := [Color("ff4a5a"), Color("ffd23f"), Color("3aa0ff"), Color("3ed68a"), Color("ff7ad0"), Color("ff9a3a")]
	for z: float in [-1.7, 1.7]:
		for s: float in [-1.0, 1.0]:
			w.rod(st, Vector3(s * 10.0, 0, z * 2.6), c + Vector3(0, 0, z), 0.55, steel, 7, 0.4)
		w.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), c + Vector3(0, 0, z)), r, 0.28, steel, 40, 6)
		w.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), c + Vector3(0, 0, z)), r * 0.62, 0.16, steel, 32, 5)
		for k in 16:
			var a := TAU * k / 16.0
			var d := Vector3(cos(a), sin(a), 0)
			w.rod(st if gl == null else gl, c + Vector3(0, 0, z), c + d * r + Vector3(0, 0, z), 0.09, steel if gl == null else (cols[k % 6] as Color) * 0.55, 4)
	w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), c + Vector3(0, 0, -2.4)), 1.4, 1.4, 4.8, Color("e23b2e").darkened(dim), 14)
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var p := c + Vector3(cos(a), sin(a), 0) * r
		var col: Color = (cols[k % 6] as Color).darkened(dim)
		w.rod(st, p - Vector3(0, 0, 1.7), p + Vector3(0, 0, 1.7), 0.12, steel, 5)
		w.cyl(st, w.at(p.x, p.y - 2.5, 0), 1.0, 1.35, 1.1, col, 10)
		w.cyl(st, w.at(p.x, p.y - 0.75, 0), 1.45, 0.2, 0.75, col.lightened(0.1), 10)
		for q in 4:
			var b := TAU * q / 4.0 + 0.4
			w.rod(st, Vector3(p.x + cos(b) * 1.15, p.y - 1.5, sin(b) * 1.15), Vector3(p.x + cos(b) * 1.15, p.y - 0.7, sin(b) * 1.15), 0.06, steel, 4)
	if gl != null:
		for k in 64:
			var a := TAU * k / 64.0
			w.ball(gl, w.at(cos(a) * (r + 0.5), c.y + sin(a) * (r + 0.5), 1.7), 0.24, (cols[k % 6] as Color) * 0.7 if dim < 0.3 else Color("39ff14") * 0.7, 5, 3)
	w.box(st, w.at(0, 0.5, 0), Vector3(24, 1.0, 11), Color("c9b08a").darkened(dim))
	for k in 5:                # the ticket booths
		w.box(st, w.at(-8.0 + k * 4.0, 2.2, 5.0), Vector3(2.4, 2.6, 2.2), Color("fbf6ea").darkened(dim))
		w.cyl(st, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(-8.0 + k * 4.0, 3.5, 5.0)), 2.2, 0.0, 1.6, (cols[k] as Color).darkened(dim), 4)

static func _dome(w, st: SurfaceTool, x: float, y: float, z: float, r: float, col: Color, tip: Color) -> void:
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.12, 1.0)), Vector3(x, y + r * 0.45, z)), r, col, 14, 9)
	w.cyl(st, w.at(x, y + r * 1.42, z), r * 0.32, 0.0, r * 0.75, col, 10)
	w.rod(st, Vector3(x, y + r * 2.0, z), Vector3(x, y + r * 2.6, z), r * 0.05, tip, 5)
	w.ball(st, w.at(x, y + r * 2.6, z), r * 0.12, tip, 7, 5)

static func _palace(w, st: SurfaceTool, gl: SurfaceTool, dim: float) -> void:
	var wall := Color("f3dfb4").darkened(dim)
	var teal := Color("1f9a98").darkened(dim)
	var gold := Color("ffc93a").darkened(dim)
	w.box(st, w.at(0, 5.5, -4), Vector3(26, 11, 16), wall)
	w.box(st, w.at(0, 11.2, -4), Vector3(27, 0.7, 17), wall.lightened(0.3))
	w.box(st, w.at(0, 14.0, -5), Vector3(13, 5, 11), wall.darkened(0.05))
	w.cyl(st, w.at(0, 16.4, -5), 5.6, 5.4, 2.2, wall.lightened(0.2), 16)
	_dome(w, st, 0, 18.0, -5, 5.6, teal, gold)
	for x: float in [-9.6, 9.6]:
		w.cyl(st, w.at(x, 11.0, -3), 2.9, 2.8, 1.6, wall.lightened(0.2), 12)
		_dome(w, st, x, 12.4, -3, 2.9, teal.lightened(0.1), gold)
	for x: float in [-17.5, 17.5]:           # the towers of the callers
		w.cyl(st, w.at(x, 0, 2), 1.9, 1.35, 21.0, wall.lightened(0.08), 12)
		for y: float in [7.0, 14.0, 20.4]:
			w.cyl(st, w.at(x, y, 2), 2.3, 2.3, 0.6, teal, 12)
		w.cyl(st, w.at(x, 21.0, 2), 1.0, 0.95, 2.8, wall, 10)
		_dome(w, st, x, 23.8, 2, 1.4, teal, gold)
	for k in 7:             # pointed arches along the front
		var x := (k - 3) * 3.6
		var big := k == 3
		var h := 7.6 if big else 4.6
		var hw := 1.7 if big else 1.15
		w.box(st, w.at(x, h * 0.36, 4.05), Vector3(hw * 2.0 + 0.7, h * 0.72 + 0.4, 0.16), wall.lightened(0.35))
		w.cyl(st, Transform3D(Basis(Vector3.BACK, 0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, h * 0.72, 3.95)), hw + 0.35, hw + 0.35, 0.2, wall.lightened(0.35), 14)
		var hole := Color("3a2a3a").darkened(dim) if not w.is_night() else Color("ffb85a") * 0.6
		var to: SurfaceTool = st if not w.is_night() else gl
		w.box(to, w.at(x, h * 0.36, 4.16), Vector3(hw * 2.0, h * 0.72, 0.1), hole)
		w.cyl(to, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, h * 0.72, 4.1)), hw, hw, 0.12, hole, 14)
		w.box(st, w.at(x, 9.3, 4.06), Vector3(2.6, 1.1, 0.12), teal if k % 2 == 0 else gold)
	for s: float in [-1.0, 1.0]:
		w.box(st, w.at(s * 6.0, 0.35, 11), Vector3(7.0, 0.7, 5.0), wall.lightened(0.3))
		w.box(st, w.at(s * 6.0, 0.72, 11), Vector3(6.2, 0.1, 4.2), Color("3fc0e0").darkened(dim))

## A castle of slim towers: of ice, or in the clouds.
static func _spires(w, st: SurfaceTool, gl: SurfaceTool, dim: float, wall: Color, light: Color, roof: Color, ice: bool) -> void:
	wall = wall.darkened(dim)
	light = light.darkened(dim)
	roof = roof.darkened(dim)
	w.box(st, w.at(0, 5.0, 0), Vector3(18, 10, 12), wall)
	w.box(st, w.at(0, 10.3, 0), Vector3(19, 0.8, 13), light)
	for k in 9:
		w.box(st, w.at(-8.8 + k * 2.2, 11.2, 6.2), Vector3(1.1, 1.2, 0.7), light)
	for t in [[-9.0, 6.0, 2.4, 15.0], [9.0, 6.0, 2.4, 15.0], [-9.0, -6.0, 2.6, 20.0], [9.0, -6.0, 2.6, 20.0], [0.0, -2.0, 4.2, 25.0], [-4.6, -4.0, 1.7, 29.0], [4.6, -4.0, 1.7, 27.0], [0.0, 5.0, 1.5, 18.0]]:
		var seg := 6 if ice else 14
		w.cyl(st, w.at(t[0], 0, t[1]), t[2], float(t[2]) * 0.88, t[3], wall.lightened(0.05), seg)
		w.cyl(st, w.at(t[0], float(t[3]) - 0.6, t[1]), float(t[2]) * 1.18, float(t[2]) * 1.18, 0.9, light, seg)
		w.cyl(st, w.at(t[0], float(t[3]) + 0.3, t[1]), float(t[2]) * 1.22, 0.0, float(t[2]) * 3.4, roof, seg)
		for q in 3:
			var glow := (Color("7ad0ff") if ice else Color("ffd98a")) * 0.55
			w.box(gl if w.is_night() or ice else st, w.at(t[0], float(t[3]) * (0.42 + 0.2 * q), float(t[1]) + float(t[2]) * 0.93), Vector3(0.6, 1.5, 0.3), glow if w.is_night() or ice else Color("6a86c8").darkened(dim))
	w.box(st, w.at(0, 2.8, 6.1), Vector3(4.6, 5.6, 0.5), light)
	w.box(st, w.at(0, 2.4, 6.3), Vector3(3.2, 4.8, 0.3), Color("3a5a86").darkened(dim))
	w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 4.8, 6.16)), 1.6, 1.6, 0.3, Color("3a5a86").darkened(dim), 14)
	if ice:             # crystals grow round it
		for k in 14:
			var a := TAU * k / 14.0
			var tilt := Basis(Vector3(-sin(a), 0, cos(a)), -0.35 - 0.15 * (k % 3))
			w.cyl(st, Transform3D(tilt, Vector3(cos(a) * 14.0, -0.5, sin(a) * 11.0)), 1.1, 0.0, 5.0 + 3.0 * (k % 3), light if k % 2 == 0 else Color("8fd0f5").darkened(dim), 6)

static func _volcano(w, st: SurfaceTool, gl: SurfaceTool, dim: float) -> void:
	var n := 26
	var prof := [[58.0, -2.0], [40.0, 9.0], [27.0, 24.0], [18.0, 42.0], [12.5, 58.0], [10.5, 62.0], [8.5, 57.0], [0.0, 55.0]]
	var rock := FastNoiseLite.new()
	rock.seed = 8
	rock.frequency = 0.05
	var pt := func(i: int, k: int) -> Vector3:
		var a := TAU * posmod(k, n) / n
		var r: float = prof[i][0]
		var bump := 1.0 + (0.3 * rock.get_noise_2d(posmod(k, n) * 31.0, i * 9.0) if i < 6 else 0.0)
		return Vector3(cos(a) * r * bump, float(prof[i][1]) + (3.5 * rock.get_noise_2d(k * 53.0, 7.0) if i in [4, 5] else 0.0), sin(a) * r * bump)
	for i in prof.size() - 1:
		for k in n:
			var ps := [pt.call(i, k), pt.call(i, k + 1), pt.call(i + 1, k + 1), pt.call(i + 1, k)]
			var nn: Vector3 = (ps[2] - ps[0]).cross(ps[1] - ps[3]).normalized()
			if nn.y < 0.0:
				nn = -nn
			if i >= 6:
				w.quad(gl, ps[0], ps[1], ps[2], ps[3], Color("ff8a1c") * 0.7 if dim < 0.3 else Color("39ff14") * 0.5, Vector3.UP)
			else:
				w.quad(st, ps[0], ps[1], ps[2], ps[3], Color("4a322e").lerp(Color("2a1d1c"), 0.5 + 0.9 * rock.get_noise_2d(k * 37.0, i * 41.0)).darkened(dim * 0.5), nn)
	for f in 7:           # rivers of fire run down its side
		var k := f * 4 - 11
		for i in range(0, 5):
			var p0: Vector3 = (pt.call(i, k) as Vector3).lerp(pt.call(i, k + 1), 0.5 + 0.3 * sin(i * 2.0 + f))
			var p1: Vector3 = (pt.call(i + 1, k) as Vector3).lerp(pt.call(i + 1, k + 1), 0.5 + 0.3 * sin((i + 1) * 2.0 + f))
			var out := Vector3(p0.x, 0, p0.z).normalized()
			var side := out.cross(Vector3.UP) * (2.0 - 0.25 * i)
			var o := out * 0.7 + Vector3(0, 0.7, 0)
			w.quad(gl, p0 - side + o, p0 + side + o, p1 + side * 0.8 + o, p1 - side * 0.8 + o, Color("ff6a14") * (0.62 if i % 2 == 0 else 0.78) if dim < 0.3 else Color("39ff14") * 0.5, out)
	for k in 9:           # its smoke, lit from below
		var y := 64.0 + k * 6.5
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.75, 1.0)), Vector3(sin(k * 1.9) * 4.0 + k * 1.8, y, cos(k * 2.3) * 4.0)), 7.0 + k * 1.5, Color("7a3a2a").lerp(Color("2c2226"), k / 5.0 if k < 5 else 1.0).darkened(dim * 0.6), 9, 6)

static func _lighthouse(w, st: SurfaceTool, gl: SurfaceTool, dim: float) -> void:
	for k in 9:
		var a := TAU * k / 9.0
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.6, 1.0)), Vector3(cos(a) * 8.0, 0.4, sin(a) * 8.0)), 4.4 + (k % 3), Color("a89a86").lerp(Color("8a8078"), 0.5 * (k % 2)).darkened(dim), 7, 4)
	w.cyl(st, w.at(0, 0, 0), 10.0, 7.5, 3.6, Color("7fb45a").darkened(dim), 12)
	for k in 6:
		w.cyl(st, w.at(0, 3.4 + k * 4.0, 0), 4.0 - k * 0.32, 3.7 - k * 0.32, 4.02, (Color("f8f6f0") if k % 2 == 0 else Color("e0382e")).darkened(dim), 18)
	w.cyl(st, w.at(0, 27.4, 0), 3.4, 3.4, 0.5, Color("3a3f4a").darkened(dim), 18)
	w.ring(st, w.at(0, 28.8, 0), 3.2, 0.09, Color("3a3f4a").darkened(dim), 20, 4)
	for k in 10:
		var a := TAU * k / 10.0
		w.rod(st, Vector3(cos(a) * 3.2, 27.8, sin(a) * 3.2), Vector3(cos(a) * 3.2, 28.8, sin(a) * 3.2), 0.07, Color("3a3f4a").darkened(dim), 4)
	w.cyl(gl, w.at(0, 27.9, 0), 1.7, 1.7, 3.0, Color("fff0a8") * 0.62, 12)
	w.cyl(st, w.at(0, 30.9, 0), 2.6, 0.2, 2.2, Color("e0382e").darkened(dim), 14)
	w.ball(st, w.at(0, 33.2, 0), 0.4, Color("ffd23f").darkened(dim), 6, 4)
	for k in 5:
		w.box(st, w.at(0, 6.5 + k * 4.0, 3.8 - k * 0.3), Vector3(0.9, 1.5, 0.3), Color("3a4a5a").darkened(dim))
	w.box(st, w.at(0, 4.7, 4.0), Vector3(1.6, 2.6, 0.4), Color("7a4a2a").darkened(dim))
	w.box(st, w.at(6.0, 5.0, 1.0), Vector3(5.0, 3.0, 4.4), Color("f8f6f0").darkened(dim))
	for s: float in [-1.0, 1.0]:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, s * 0.6), Vector3(6.0, 7.2, 1.0 + s * 1.2)), Vector3(5.6, 0.25, 3.2), Color("e0382e").darkened(dim))
		w.box(st, w.at(6.0 + s * 1.3, 5.2, 3.24), Vector3(0.9, 1.1, 0.1), Color("3a7ab5").darkened(dim))

## A white castle with curved roofs, one floor smaller than the other.
static func _castle(w, st: SurfaceTool, dim: float) -> void:
	var stone := Color("8c8a88").darkened(dim)
	for k in 5:
		w.box(st, w.at(0, 0.8 + k * 1.5, 0), Vector3(27.0 - k * 1.5, 1.55, 23.0 - k * 1.5), stone.darkened(0.06 * (k % 2)))
	var y := 8.0
	for f in 5:
		var sx := 18.0 - f * 3.0
		var sz := 14.0 - f * 2.3
		var h := 4.2 - f * 0.25
		w.box(st, w.at(0, y + h / 2.0, 0), Vector3(sx, h, sz), Color("f7f5ef").darkened(dim))
		w.box(st, w.at(0, y + h * 0.2, 0), Vector3(sx + 0.15, h * 0.32, sz + 0.15), Color("33363f").darkened(dim))
		for q in 5 - f / 2:
			var x := (q - (4 - f / 2) / 2.0) * sx / (5.6 - f / 2)
			for s: float in [-1.0, 1.0]:
				w.box(st, w.at(x, y + h * 0.64, s * (sz / 2.0 + 0.04)), Vector3(0.9, 1.1, 0.1), Color("33363f").darkened(dim))
		_curved(w, st, y + h, sx, sz, 2.6, 2.0 if f < 4 else 3.6, f == 4, Color("41566a").darkened(dim), Color("c9a03a").darkened(dim))
		if f < 4:           # a gable over the front
			for s: float in [-1.0, 1.0]:
				w.box(st, Transform3D(Basis(Vector3.BACK, -s * 0.7), Vector3(s * 1.3, y + h + 1.7, sz / 2.0 + 1.0)), Vector3(3.6, 0.3, 2.2), Color("41566a").darkened(dim))
			w.quad(st, Vector3(-2.3, y + h + 0.6, sz / 2.0 + 1.6), Vector3(2.3, y + h + 0.6, sz / 2.0 + 1.6), Vector3(0, y + h + 2.6, sz / 2.0 + 1.6), Vector3(0, y + h + 2.6, sz / 2.0 + 1.6), Color("f7f5ef").darkened(dim), Vector3(0, 0, 1))
		y += h + (1.5 if f < 4 else 0.0)
	for s: float in [-1.0, 1.0]:        # golden fish on the ridge
		w.ball(st, Transform3D(Basis(Vector3.BACK, s * 0.8) * Basis.from_scale(Vector3(0.6, 1.8, 0.5)), Vector3(s * 2.4, y + 4.3, 0)), 0.6, Color("ffc93a").darkened(dim), 7, 5)

## A roof whose corners turn up.
static func _curved(w, st: SurfaceTool, y: float, sx: float, sz: float, over: float, h: float, top: bool, col: Color, edge: Color) -> void:
	var k0 := 0.72 if not top else 0.0
	var rings := [[1.0, 0.0], [0.62, 0.3], [0.3, 0.62], [0.0, 1.0]]
	for i in 3:
		for f in 4:
			var ps: Array = []
			for c in [[i, 0], [i, 1], [i + 1, 1], [i + 1, 0]]:
				var u: float = rings[c[0]][0]
				var hx := lerpf(sx / 2.0 * (k0 if not top else 0.25), sx / 2.0 + over, u)
				var hz := lerpf(sz / 2.0 * k0, sz / 2.0 + over, u)
				var corner: Vector2 = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)][posmod(f + c[1], 4)]
				ps.append(Vector3(corner.x * hx, y + h * float(rings[c[0]][1]) + (0.9 * u * u if i == 0 and c[0] == 0 else 0.0), corner.y * hz))
			var mid0: Vector3 = (ps[0] + ps[1]) / 2.0 - Vector3(0, 0.9 if i == 0 else 0.0, 0)      # (the middle of the eaves hangs lower)
			var n: Vector3 = (ps[2] - ps[0]).cross(ps[1] - ps[3]).normalized()
			if n.y < 0.0:
				n = -n
			w.quad(st, ps[0], mid0, (ps[2] + ps[3]) / 2.0, ps[3], col.lightened(0.05 * i), n)
			w.quad(st, mid0, ps[1], ps[2], (ps[2] + ps[3]) / 2.0, col.lightened(0.05 * i), n)
			if i == 0:
				w.rod(st, ps[0], mid0, 0.16, edge, 4)
				w.rod(st, mid0, ps[1], 0.16, edge, 4)

## A castle on a crag.
static func _fort(w, st: SurfaceTool, dim: float) -> void:
	var rock: ArrayMesh = Peaks.mesh(w, "alp", 9, 25.0, 17.0, dim, 13)
	st.append_from(rock, 0, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	var wall := Color("c9c0b0").darkened(dim)
	var roof := Color("a5402e").darkened(dim)
	w.cyl(st, w.at(0, 4.0, 0), 12.0, 10.0, 8.0, Color("8a8a90").darkened(dim), 9)
	for t in [[-7.0, 4.0, 2.3, 21.0], [7.0, 4.0, 2.3, 19.0], [6.0, -6.0, 2.6, 25.0], [-6.0, -6.0, 2.4, 22.0], [0.0, -1.0, 3.6, 30.0]]:
		w.cyl(st, w.at(t[0], 8.0, t[1]), t[2], t[2], float(t[3]) - 8.0, wall, 12)
		for q in 8:
			var a := TAU * q / 8.0
			w.box(st, Transform3D(Basis(Vector3.UP, -a), Vector3(float(t[0]) + cos(a) * float(t[2]) * 1.05, float(t[3]) + 0.4, float(t[1]) + sin(a) * float(t[2]) * 1.05)), Vector3(0.6, 1.2, 1.0), wall.lightened(0.1))
		w.cyl(st, w.at(t[0], float(t[3]) + 0.2, t[1]), float(t[2]) * 0.98, 0.0, float(t[2]) * 2.3, roof, 12)
		w.box(st, w.at(t[0], float(t[3]) - 3.0, float(t[1]) + float(t[2])), Vector3(0.6, 1.6, 0.2), Color("3a3a48").darkened(dim))
	for q in [[0.0, 4.4, 13.0, 1.6], [7.0, -1.0, 1.6, 9.0], [-7.0, -1.0, 1.6, 9.0]]:
		w.box(st, w.at(q[0], 11.5, q[1]), Vector3(q[2], 7.5, q[3]), wall.darkened(0.06))
	w.box(st, w.at(0, 10.0, 5.3), Vector3(3.0, 4.6, 0.3), Color("4a3424").darkened(dim))
	w.rod(st, Vector3(0, 38, -1), Vector3(0, 41.5, -1), 0.1, wall, 4)
	w.box(st, w.at(1.6, 40.6, -1), Vector3(3.0, 1.6, 0.1), Color("e23b2e").darkened(dim))

## The lady with the torch, in green copper on her star-shaped foot.
static func _lady(w, st: SurfaceTool, gl: SurfaceTool, dim: float) -> void:
	var stone := Color("b9ab94").darkened(dim)
	for k in 2:
		w.cyl(st, Transform3D(Basis(Vector3.UP, k * PI / 4.0), Vector3.ZERO), 13.0, 12.0, 3.4, stone.darkened(0.08 * k), 4)
	w.cyl(st, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 3.4, 0)), 8.4, 6.0, 12.0, stone, 4)
	w.cyl(st, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 15.4, 0)), 6.8, 6.8, 1.0, stone.lightened(0.15), 4)
	for k in 5:
		w.box(st, w.at((k - 2) * 1.6, 11.6, 4.55), Vector3(0.8, 4.4, 0.4), stone.darkened(0.3))
	var m := Color("7cc0a4").darkened(dim)
	var y := 16.4
	w.cyl(st, w.at(0, y, 0), 3.2, 2.2, 9.5, m, 14)
	for k in 11:                 # the folds of her robe
		var a := TAU * k / 11.0
		w.rod(st, Vector3(cos(a) * 3.2, y, sin(a) * 3.2), Vector3(cos(a + 0.3) * 2.1, y + 9.6, sin(a + 0.3) * 2.0), 0.34, m.darkened(0.12 * (k % 2)), 5, 0.2)
	w.rod(st, Vector3(-2.0, y + 13.0, 0.8), Vector3(2.3, y + 6.0, 1.9), 0.75, m.darkened(0.08), 7, 0.95)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.35, 0.8)), Vector3(0, y + 11.0, 0)), 2.5, m, 12, 8)
	w.cyl(st, w.at(0, y + 13.6, 0), 0.8, 0.7, 1.4, m, 9)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(0.9, 1.1, 1.0)), Vector3(0, y + 16.0, 0.1)), 1.45, m, 12, 8)
	w.ball(st, Transform3D(Basis.IDENTITY, Vector3(0, y + 15.9, 1.5)), 0.25, m, 5, 4)
	w.ring(st, Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, y + 16.9, 0)), 1.35, 0.25, m.lightened(0.08), 14, 5)
	for k in 7:
		var a := PI * (k + 0.5) / 7.0
		var d := Vector3(cos(a), sin(a) * 0.85 + 0.15, 0.1)
		w.rod(st, Vector3(0, y + 16.8, 0) + d * 1.3, Vector3(0, y + 16.8, 0) + d * 3.2, 0.2, m.lightened(0.1), 4, 0.02)
	w.rod(st, Vector3(-2.0, y + 12.6, 0), Vector3(-3.4, y + 16.0, 0.4), 0.9, m, 8, 0.7)            # the arm with the torch
	w.rod(st, Vector3(-3.4, y + 16.0, 0.4), Vector3(-3.6, y + 20.6, 0.7), 0.7, m, 8, 0.45)
	w.cyl(st, w.at(-3.6, y + 20.4, 0.7), 0.35, 1.1, 1.8, m.lightened(0.05), 9)
	w.cyl(st, w.at(-3.6, y + 22.2, 0.7), 1.3, 1.3, 0.35, m, 10)
	w.ball(gl, Transform3D(Basis.from_scale(Vector3(0.8, 1.5, 0.8)), Vector3(-3.6, y + 23.7, 0.7)), 1.1, Color("ffc23a") * 0.72, 8, 6)
	w.rod(st, Vector3(2.0, y + 12.4, 0), Vector3(2.9, y + 9.4, 1.5), 0.85, m, 8, 0.65)
	w.box(st, Transform3D(Basis(Vector3.BACK, -0.25), Vector3(2.5, y + 10.4, 2.3)), Vector3(1.9, 3.0, 0.5), m.lightened(0.1))

static func _sphinx(w, st: SurfaceTool, dim: float) -> void:
	var c := Color("e3c07c").darkened(dim)
	w.box(st, w.at(0, 0.8, -2), Vector3(16, 1.6, 34), c.darkened(0.12))
	w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 0.85, 2.2)), Vector3(0, 6.0, -7)), 5.2, c, 14, 9)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.05, 1.0, 1.0)), Vector3(0, 5.2, -14)), 5.0, c, 12, 8)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.3, 0.9)), Vector3(0, 8.2, 2.5)), 4.4, c, 12, 8)
	for s: float in [-1.0, 1.0]:
		w.rod(st, Vector3(s * 3.4, 3.2, 1.0), Vector3(s * 3.6, 2.8, 13.0), 1.75, c.lightened(0.04), 9, 1.55)
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.8, 1.25)), Vector3(s * 3.6, 2.7, 13.4)), 1.9, c.lightened(0.04), 9, 6)
		for k in 3:
			w.box(st, w.at(s * 3.6 + (k - 1) * 0.9, 2.4, 15.5), Vector3(0.12, 1.4, 0.5), c.darkened(0.3))
		w.ball(st, Transform3D(Basis.from_scale(Vector3(0.7, 1.0, 1.4)), Vector3(s * 4.6, 4.0, -13)), 3.2, c.darkened(0.04), 9, 6)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(0.92, 1.12, 0.95)), Vector3(0, 15.4, 4.2)), 3.1, c.lightened(0.06), 14, 9)
	for k in 9:              # the striped cloth round the face
		var col := (Color("2f62b0") if k % 2 == 0 else Color("f0c040")).darkened(dim)
		var y := 18.4 - k * 0.95
		var wide := 6.3 + 0.42 * k
		w.box(st, w.at(0, y, 2.4 - 0.05 * k), Vector3(wide, 0.97, 4.2), col)
	w.box(st, w.at(0, 18.0, 4.7), Vector3(5.2, 0.9, 1.6), Color("f0c040").darkened(dim))
	w.rod(st, Vector3(0, 18.0, 5.6), Vector3(0, 20.2, 6.0), 0.4, Color("f0c040").darkened(dim), 6, 0.25)
	for s: float in [-1.0, 1.0]:
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.4, 0.7, 0.4)), Vector3(s * 1.15, 16.0, 6.95)), 0.55, Color("fbf6ea").darkened(dim), 8, 5)
		w.ball(st, w.at(s * 1.15, 16.0, 7.1), 0.26, Color("1a1420"), 6, 4)
		w.box(st, w.at(s * 1.2, 16.75, 6.85), Vector3(1.8, 0.2, 0.4), Color("2a2430").darkened(dim))
	w.box(st, w.at(0, 15.1, 7.1), Vector3(0.8, 1.5, 0.6), c)
	w.box(st, w.at(0, 13.7, 6.95), Vector3(1.9, 0.35, 0.4), c.darkened(0.35))
	w.cyl(st, w.at(0, 9.6, 6.6), 0.55, 0.75, 3.0, Color("2f62b0").darkened(dim), 8)

## The iron tower: four curved legs of lattice, three decks.
static func _iron(w, st: SurfaceTool, dim: float) -> void:
	var c := Color("7a6250").darkened(dim)
	var prof := [[13.0, 0.0], [10.2, 6.0], [7.9, 12.0], [6.2, 18.0], [4.6, 26.0], [3.3, 35.0], [2.2, 46.0], [1.3, 58.0], [0.8, 68.0]]
	for i in prof.size() - 1:
		var r0: float = prof[i][0]
		var r1: float = prof[i + 1][0]
		var y0: float = prof[i][1]
		var y1: float = prof[i + 1][1]
		var t0 := 0.42 - 0.035 * i
		for q in 4:
			var a := Vector2(1, 1).rotated(q * PI / 2.0)
			var b := Vector2(1, 1).rotated((q + 1) * PI / 2.0)
			# each corner is itself four posts wide at the foot, one post higher up
			var wide := 0.34 if i < 3 else 0.0
			for e in (2 if i < 3 else 1):
				var f0 := a.lerp(b, wide * e)
				var g0 := b.lerp(a, wide * e)
				w.rod(st, Vector3(f0.x * r0, y0, f0.y * r0), Vector3(f0.x * r1, y1, f0.y * r1), t0, c, 5)
				if e == 1:
					w.rod(st, Vector3(g0.x * r0, y0, g0.y * r0), Vector3(g0.x * r1, y1, g0.y * r1), t0, c, 5)
			var spans: Array = [[a, a.lerp(b, wide)], [b.lerp(a, wide), b]] if i < 3 else [[a, b]]
			for s in spans:        # crossed bars between the posts
				var u: Vector2 = s[0]
				var v: Vector2 = s[1]
				w.rod(st, Vector3(u.x * r0, y0, u.y * r0), Vector3(v.x * r1, y1, v.y * r1), t0 * 0.5, c.lightened(0.08), 4)
				w.rod(st, Vector3(v.x * r0, y0, v.y * r0), Vector3(u.x * r1, y1, u.y * r1), t0 * 0.5, c.lightened(0.08), 4)
	for d in [[7.4, 18.0, 1.5], [4.2, 35.0, 1.2], [1.6, 62.0, 1.0]]:
		w.box(st, w.at(0, d[1], 0), Vector3(float(d[0]) * 2.0, d[2], float(d[0]) * 2.0), c.darkened(0.1))
		w.box(st, w.at(0, float(d[1]) + float(d[2]) * 0.6, 0), Vector3(float(d[0]) * 2.1, 0.3, float(d[0]) * 2.1), c.lightened(0.12))
	for q in 4:                  # the big arches between the legs
		var b := Basis(Vector3.UP, q * PI / 2.0)
		for k in 10:
			var a0 := PI * k / 10.0
			var a1 := PI * (k + 1) / 10.0
			var z := 10.0
			w.rod(st, b * Vector3(cos(a0) * 6.6, 7.4 + sin(a0) * 6.4, z - 0.28 * sin(a0) * 8.0), b * Vector3(cos(a1) * 6.6, 7.4 + sin(a1) * 6.4, z - 0.28 * sin(a1) * 8.0), 0.32, c.lightened(0.1), 5)
		w.box(st, Transform3D(b * Basis(Vector3.UP, PI / 4.0), b * (Basis(Vector3.UP, PI / 4.0) * Vector3(0, 0.7, 15.5))), Vector3(6.0, 1.4, 6.0), Color("cbbfa8").darkened(dim))
	w.rod(st, Vector3(0, 68, 0), Vector3(0, 74, 0), 0.25, c, 5, 0.05)

static func _chateau(w, st: SurfaceTool, dim: float) -> void:
	var wall := Color("f6ecd6").darkened(dim)
	var slate := Color("4a5a78").darkened(dim)
	w.box(st, w.at(0, 6.0, 0), Vector3(30, 12, 10), wall)
	w.box(st, w.at(0, 7.0, 1.0), Vector3(9, 14, 11), wall.lightened(0.08))
	for y: float in [0.6, 6.2, 12.0]:
		w.box(st, w.at(0, y, 0), Vector3(30.6, 0.5, 10.6), wall.darkened(0.14))
	w.cyl(st, Transform3D(Basis(Vector3.UP, PI / 4.0) , Vector3(0, 14.0, 1.0)), 7.8, 3.4, 6.0, slate, 4)
	for s: float in [-1.0, 1.0]:       # long steep roofs with little windows in them
		for z: float in [-1.0, 1.0]:
			w.box(st, Transform3D(Basis(Vector3.RIGHT, z * 0.95), Vector3(s * 9.7, 14.3, z * 2.9)), Vector3(10.6, 0.4, 6.0), slate)
		for k in 3:
			var x := s * (6.4 + k * 3.2)
			w.box(st, w.at(x, 13.8, 4.6), Vector3(1.4, 2.0, 1.4), wall.lightened(0.1))
			w.cyl(st, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(x, 14.8, 4.6)), 1.2, 0.0, 1.3, slate, 4)
		w.cyl(st, w.at(s * 15.5, 0, 2.5), 3.4, 3.4, 15.0, wall.lightened(0.05), 14)
		w.cyl(st, w.at(s * 15.5, 15.0, 2.5), 3.9, 0.0, 8.5, slate, 14)
		w.rod(st, Vector3(s * 15.5, 23.0, 2.5), Vector3(s * 15.5, 26.0, 2.5), 0.12, Color("ffc93a").darkened(dim), 4)
	for fl in 2:
		for k in 9:
			var x := (k - 4) * 3.1
			var z := 6.55 if absf(x) < 4.4 else 5.05
			w.box(st, w.at(x, 3.4 + fl * 5.7, z), Vector3(1.5, 3.2, 0.12), Color("fffaf0").darkened(dim))
			w.box(st, w.at(x, 3.4 + fl * 5.7, z + 0.06), Vector3(1.1, 2.8, 0.1), Color("5a86b0").darkened(dim))
	w.box(st, w.at(0, 2.4, 6.7), Vector3(2.6, 4.6, 0.3), Color("3a5a8a").darkened(dim))
	for s: float in [-1.0, 1.0]:       # a garden in front, clipped into shapes
		w.box(st, w.at(s * 8.0, 0.4, 13), Vector3(11, 0.8, 8), Color("4f9a3f").darkened(dim))
		w.box(st, w.at(s * 8.0, 0.75, 13), Vector3(9, 0.3, 6), Color("d86a9a").darkened(dim))
		for k in 3:
			w.cyl(st, w.at(s * (4.0 + k * 4.0), 0, 17.6), 1.2, 0.0, 4.4, Color("3a7a38").darkened(dim), 9)

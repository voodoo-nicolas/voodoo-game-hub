extends RefCounted

## Road Rage's trophies (ten, and three more since 2026-12-28) as 3D shapes (until 2026-12-27 inside tools/bake_road_rage.gd, which paints the menu pictures
## from them and still does): each region's cup has its own shape and its own sign. The podium shows them for real.

static var _kept := {}

## [the metal's mesh, the foot's mesh] of the cup `id`.
static func meshes(id: String) -> Array:
	if not _kept.has(id):
		var me: Object = load("res://scripts/games/road_rage/road_rage_trophies.gd").new()
		_kept[id] = me._make(id)
	return _kept[id]

func _make(id: String) -> Array:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_smooth_group(0)
	_trophy(id)
	_st.index()
	_st.generate_normals()
	var mesh := _st.commit()
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_smooth_group(-1)
	_lathe([[0.0, -1.26], [0.74, -1.26], [0.74, -1.2], [0.64, -1.14], [0.64, -0.86], [0.7, -0.82], [0.7, -0.77], [0.0, -0.77]], 8, 0, 0.0, Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3.ZERO))
	_st.generate_normals()
	return [mesh, _st.commit()]

var _st: SurfaceTool

## A turned shape: `prof` = [radius, height] from the bottom up; `lobes` > 0 gives it flutes.
func _lathe(prof: Array, seg: int = 48, lobes: int = 0, deep: float = 0.06, x := Transform3D.IDENTITY) -> void:
	for i in prof.size() - 1:
		for k in seg:
			var q: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * c[1] / seg
				var r: float = prof[c[0]][0]
				if lobes > 0:
					r *= 1.0 + deep * cos(a * lobes)
				q.append(x * Vector3(sin(a) * r, prof[c[0]][1], cos(a) * r))
			for t in [[0, 1, 2], [0, 2, 3]]:
				for z in t:
					_st.add_vertex(q[z])

## A bent tube along points.
func _tube(pts: Array, r: float, seg: int = 10) -> void:
	for i in pts.size() - 1:
		for k in seg:
			var q: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var p: Vector3 = pts[c[0]]
				var d: Vector3 = (pts[mini(c[0] + 1, pts.size() - 1)] - pts[maxi(c[0] - 1, 0)]).normalized()
				var n := d.cross(Vector3(0, 0, 1)).normalized()
				var b := d.cross(n)
				var a: float = TAU * c[1] / seg
				q.append(p + (n * cos(a) + b * sin(a)) * r)
			for t in [[0, 1, 2], [0, 2, 3]]:
				for z in t:
					_st.add_vertex(q[z])

## A flat shape pushed out `deep` thick, facing the camera.
func _plate(pts: PackedVector2Array, z: float, deep: float) -> void:
	var tri := Geometry2D.triangulate_polygon(pts)
	for side in [-1.0, 1.0]:
		for i in range(0, tri.size(), 3):
			var o := [0, 1, 2] if side < 0.0 else [0, 2, 1]
			for k in o:
				var p := pts[tri[i + k]]
				_st.add_vertex(Vector3(p.x, p.y, z + side * deep / 2.0))
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var q := [Vector3(a.x, a.y, z - deep / 2.0), Vector3(b.x, b.y, z - deep / 2.0), Vector3(b.x, b.y, z + deep / 2.0), Vector3(a.x, a.y, z + deep / 2.0)]
		for k in [0, 1, 2, 0, 2, 3]:
			_st.add_vertex(q[k])

func _box(c: Vector3, s: Vector3) -> void:
	_plate(PackedVector2Array([Vector2(c.x - s.x / 2, c.y - s.y / 2), Vector2(c.x + s.x / 2, c.y - s.y / 2), Vector2(c.x + s.x / 2, c.y + s.y / 2), Vector2(c.x - s.x / 2, c.y + s.y / 2)]), c.z, s.z)

func _ball(c: Vector3, r: float) -> void:
	var prof: Array = []
	for i in 13:
		var a := -PI / 2.0 + PI * i / 12.0
		prof.append([cos(a) * r, sin(a) * r])
	_lathe(prof, 24, 0, 0.0, Transform3D(Basis.IDENTITY, c))

func _star(n: int, r0: float, r1: float, c: Vector2, turn: float = 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n * 2:
		var a := PI / 2.0 + turn + PI * i / n
		p.append(c + Vector2(cos(a), sin(a)) * (r0 if i % 2 == 0 else r1))
	return p

func _handles(y0: float, y1: float, out_: float, r: float, x0: float, x1: float) -> void:
	for s in [-1.0, 1.0]:
		var pts: Array = []
		for i in 17:
			var u := i / 16.0
			var bulge := sin(u * PI)
			pts.append(Vector3(s * (lerpf(x0, x1, u) + out_ * bulge), lerpf(y0, y1, u) + 0.1 * bulge * bulge, 0))
		_tube(pts, r)

const BOWL := [[0.1, 0.0], [0.16, 0.05], [0.42, 0.22], [0.66, 0.5], [0.76, 0.86], [0.8, 1.2], [0.86, 1.24], [0.86, 1.3], [0.78, 1.3], [0.7, 0.9], [0.0, 0.6]]
const FOOT := [[0.52, -0.78], [0.52, -0.72], [0.4, -0.66], [0.16, -0.5], [0.1, -0.28], [0.17, -0.2], [0.17, -0.14], [0.1, -0.06], [0.1, 0.02]]

## The metal of one cup: each region's trophy has its own shape and its own sign.
func _trophy(id: String) -> void:
	var up := Transform3D.IDENTITY
	match id:
		"rookie":      # countryside: a plain two-handled cup with a windmill
			_lathe(FOOT)
			_lathe(BOWL)
			_handles(1.08, 0.36, 0.42, 0.055, 0.78, 0.6)
			for k in 4:
				var a := PI / 4.0 + k * PI / 2.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				_plate(PackedVector2Array([Vector2(0, 0.82) + d * 0.06, Vector2(0, 0.82) + d * 0.1 + n * 0.12, Vector2(0, 0.82) + d * 0.36 + n * 0.12, Vector2(0, 0.82) + d * 0.36]), -0.84, 0.05)
			_ball(Vector3(0, 0.82, -0.86), 0.07)
		"rage":        # beach: a cup of waves with a palm over it
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.3, 0.1], [0.62, 0.36], [0.74, 0.62], [0.8, 0.78], [0.8, 0.84], [0.7, 0.84], [0.0, 0.7]], 48, 8, 0.05)
			_tube([Vector3(0.05, 0.7, 0), Vector3(-0.05, 1.0, 0), Vector3(-0.02, 1.25, 0), Vector3(0.08, 1.5, 0)], 0.06)
			for a in [0.15, 0.75, 1.5, 2.35, 3.0]:
				var tip := Vector3(0.08 + cos(a) * 0.62, 1.5 + sin(a) * 0.3 - 0.12, 0)
				_tube([Vector3(0.08, 1.5, 0), Vector3(0.08 + cos(a) * 0.32, 1.56 + sin(a) * 0.26, 0), tip], 0.055, 8)
		"voyager":     # desert: a pyramid in a lamp's bowl
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.4, 0.06], [0.78, 0.26], [0.9, 0.44], [0.9, 0.5], [0.6, 0.5], [0.0, 0.42]])
			_lathe([[0.72, 0.5], [0.0, 1.34]], 4, 0, 0.0, Transform3D(Basis(Vector3.UP, 0.35), Vector3.ZERO))
			_ball(Vector3(0, 1.42, 0), 0.1)
			_handles(0.46, 0.18, 0.34, 0.05, 0.84, 0.66)
		"heritage":    # sakura: a slim vase with a blossom
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.34, 0.1], [0.5, 0.36], [0.44, 0.7], [0.26, 0.94], [0.3, 1.1], [0.42, 1.22], [0.36, 1.22], [0.0, 1.0]], 48, 5, 0.05)
			for k in 5:
				var a := PI / 2.0 + TAU * k / 5.0
				var c := Vector2(0, 0.5) + Vector2(cos(a), sin(a)) * 0.2
				var pet := PackedVector2Array()
				for i in 12:
					pet.append(c + Vector2(cos(a) * cos(TAU * i / 12.0) * 0.17 - sin(a) * sin(TAU * i / 12.0) * 0.12, sin(a) * cos(TAU * i / 12.0) * 0.17 + cos(a) * sin(TAU * i / 12.0) * 0.12))
				_plate(pet, -0.56, 0.05)
			_ball(Vector3(0, 0.5, -0.59), 0.07)
			_handles(1.1, 0.5, 0.3, 0.04, 0.36, 0.46)
		"longhaul":    # Rome: a laurel wreath round a column
			_lathe([[0.52, -0.78], [0.52, -0.7], [0.36, -0.64], [0.3, -0.58]])
			_lathe([[0.26, -0.6], [0.23, 0.7]], 48, 12, 0.07)
			_lathe([[0.24, 0.68], [0.36, 0.76], [0.36, 0.84], [0.0, 0.84]])
			_ball(Vector3(0, 1.06, 0), 0.24)
			for s in [-1.0, 1.0]:
				for i in 9:
					var a: float = -1.25 + i * 0.32
					var c := Vector2(s * cos(a) * 0.74, 0.35 + sin(a) * 0.78)
					var d := Vector2(-s * sin(a), cos(a)).rotated(-s * 0.5)
					var n := Vector2(-d.y, d.x)
					_plate(PackedVector2Array([c - d * 0.16, c + n * 0.075, c + d * 0.17, c - n * 0.075]), 0.0, 0.05)
		"mirror":      # snow: a mountain peak on a chalice, a snowflake before it
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.3, 0.08], [0.66, 0.34], [0.74, 0.5], [0.74, 0.56], [0.0, 0.5]])
			_plate(PackedVector2Array([Vector2(-0.72, 0.54), Vector2(-0.4, 1.0), Vector2(-0.26, 0.9), Vector2(0.04, 1.44), Vector2(0.3, 0.98), Vector2(0.42, 1.1), Vector2(0.72, 0.54)]), 0.0, 0.34)
			for k in 3:
				var a := PI * k / 3.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				_plate(PackedVector2Array([Vector2(0, 0.26) - d * 0.2 - n * 0.025, Vector2(0, 0.26) + d * 0.2 - n * 0.025, Vector2(0, 0.26) + d * 0.2 + n * 0.025, Vector2(0, 0.26) - d * 0.2 + n * 0.025]), -0.66, 0.05)
		"night":       # city: towers
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.34, 0.06], [0.7, 0.2], [0.74, 0.3], [0.0, 0.3]], 6)
			for b in [[-0.42, 0.62, 0.26], [-0.14, 0.96, 0.26], [0.16, 1.26, 0.28], [0.45, 0.74, 0.24]]:
				_box(Vector3(b[0], 0.28 + b[1] / 2.0, 0), Vector3(b[2], b[1], 0.3))
				for w_ in int(b[1] / 0.16):
					_box(Vector3(b[0], 0.38 + w_ * 0.16, -0.17), Vector3(b[2] * 0.62, 0.05, 0.04))
			_tube([Vector3(0.16, 1.5, 0), Vector3(0.16, 1.78, 0)], 0.022)
		"fire":        # lava: a flame rising out of the bowl
			_lathe(FOOT, 48, 6, 0.08)
			_lathe([[0.1, 0.0], [0.34, 0.1], [0.68, 0.36], [0.8, 0.62], [0.72, 0.62], [0.0, 0.46]], 48, 6, 0.08)
			_plate(PackedVector2Array([Vector2(-0.34, 0.5), Vector2(-0.5, 0.8), Vector2(-0.36, 1.06), Vector2(-0.3, 0.92), Vector2(-0.16, 1.24), Vector2(0.04, 1.62), Vector2(0.12, 1.24), Vector2(0.24, 1.08), Vector2(0.32, 1.26), Vector2(0.48, 0.86), Vector2(0.36, 0.5)]), 0.0, 0.24)
		"champion":    # sky: a winged star
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.2, 0.2], [0.1, 0.42], [0.0, 0.46]])
			_plate(_star(5, 0.52, 0.22, Vector2(0, 0.92)), 0.0, 0.2)
			for s in [-1.0, 1.0]:
				for i in 4:
					var y := 1.16 - i * 0.2
					_plate(PackedVector2Array([Vector2(s * 0.2, y - 0.16), Vector2(s * (1.02 - i * 0.17), y + 0.16 - i * 0.03), Vector2(s * (0.94 - i * 0.17), y - 0.02 - i * 0.03), Vector2(s * 0.24, y - 0.28)]), 0.05, 0.07)
		"crown":       # the Grand Prix: the tall lidded cup with every handle there is, a globe on top
			_lathe([[0.7, -0.86], [0.7, -0.76], [0.5, -0.68], [0.2, -0.5], [0.12, -0.28], [0.2, -0.2], [0.2, -0.12], [0.12, -0.04], [0.12, 0.02]])
			_lathe(BOWL, 48, 16, 0.03)
			_lathe([[0.88, 1.26], [0.86, 1.34], [0.6, 1.5], [0.24, 1.6], [0.1, 1.64], [0.1, 1.7]])
			_ball(Vector3(0, 1.88, 0), 0.2)
			_handles(1.16, 0.3, 0.52, 0.06, 0.8, 0.56)
			_plate(_star(5, 0.3, 0.13, Vector2(0, 0.8)), -0.86, 0.07)
			for s in [-1.0, 1.0]:
				_ball(Vector3(s * 1.2, 0.9, 0), 0.08)
		"alpine":      # mountains: three peaks over a bowl, an eagle's wings spread above them
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.32, 0.08], [0.7, 0.3], [0.8, 0.46], [0.8, 0.52], [0.0, 0.46]], 48, 10, 0.04)
			_plate(PackedVector2Array([Vector2(-0.78, 0.5), Vector2(-0.5, 0.98), Vector2(-0.34, 0.8), Vector2(0.0, 1.42), Vector2(0.3, 0.86), Vector2(0.5, 1.08), Vector2(0.78, 0.5)]), 0.0, 0.3)
			for s in [-1.0, 1.0]:
				for i in 3:
					var y := 1.62 + i * 0.07
					_plate(PackedVector2Array([Vector2(s * 0.06, y - 0.1), Vector2(s * (0.92 - i * 0.2), y + 0.24 - i * 0.05), Vector2(s * (0.86 - i * 0.2), y + 0.08 - i * 0.05), Vector2(s * 0.1, y - 0.2)]), 0.0, 0.07)
			_ball(Vector3(0, 1.6, 0), 0.11)
		"marathon":    # the marathons: a wheel on a column, a laurel round it
			_lathe([[0.56, -0.78], [0.56, -0.7], [0.36, -0.64], [0.18, -0.5], [0.12, -0.1], [0.2, 0.0], [0.2, 0.06], [0.0, 0.06]])
			var rim: Array = []
			for i in 33:
				var a := TAU * i / 32.0
				rim.append(Vector3(cos(a) * 0.62, 0.84 + sin(a) * 0.62, 0))
			_tube(rim, 0.1, 12)
			for k in 6:
				var a := PI * k / 6.0
				_tube([Vector3(cos(a) * 0.6, 0.84 + sin(a) * 0.6, 0), Vector3(-cos(a) * 0.6, 0.84 - sin(a) * 0.6, 0)], 0.03, 8)
			_ball(Vector3(0, 0.84, 0), 0.15)
			for s in [-1.0, 1.0]:
				for i in 8:
					var a: float = -1.2 + i * 0.3
					var c := Vector2(s * cos(a) * 0.98, 0.84 + sin(a) * 0.98)
					var d := Vector2(-s * sin(a), cos(a)).rotated(-s * 0.5)
					var n := Vector2(-d.y, d.x)
					_plate(PackedVector2Array([c - d * 0.15, c + n * 0.07, c + d * 0.16, c - n * 0.07]), 0.0, 0.05)
		"legend":      # the Legends Cup: a tall fluted urn, a crown of points on its rim, a great star standing over it
			_lathe([[0.74, -0.86], [0.74, -0.76], [0.52, -0.68], [0.22, -0.52], [0.13, -0.3], [0.22, -0.22], [0.22, -0.14], [0.13, -0.06], [0.13, 0.02]], 48, 8, 0.05)
			_lathe([[0.13, 0.0], [0.3, 0.08], [0.62, 0.34], [0.78, 0.7], [0.82, 1.0], [0.9, 1.06], [0.9, 1.12], [0.8, 1.12], [0.7, 0.8], [0.0, 0.56]], 48, 20, 0.035)
			for k in 10:
				var a := TAU * k / 10.0
				_tube([Vector3(cos(a) * 0.85, 1.1, sin(a) * 0.85), Vector3(cos(a) * 0.9, 1.36, sin(a) * 0.9)], 0.05, 6)
				_ball(Vector3(cos(a) * 0.9, 1.4, sin(a) * 0.9), 0.07)
			_tube([Vector3(0, 0.6, 0), Vector3(0, 1.5, 0)], 0.07)
			_plate(_star(5, 0.56, 0.24, Vector2(0, 1.92)), 0.0, 0.16)
			_handles(1.02, 0.2, 0.5, 0.06, 0.82, 0.5)

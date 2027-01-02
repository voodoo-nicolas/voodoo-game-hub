extends RefCounted

## Throttle: everything that stands on the land (throttle_land.gd): trees, rocks and plants from the model library
## scattered where they would grow, the race's own things (start arch, flags on every jump, straw bales and tape on the
## bends, arrow boards, spectators), arches of rock, wood or ice over the trail, and one landmark per country.
## `w` = the world (shape helpers, _place), `l` = the land.

const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const Fx = preload("res://scripts/games/throttle/throttle_fx.gd")
const Plants = preload("res://scripts/games/throttle/throttle_plants.gd")
const Light = preload("res://scripts/games/throttle/throttle_light.gd")

var w
var l
var tr: Dictionary
var dim := 0.0
var rng := RandomNumberGenerator.new()
var many := 1.0            # how much of it a device gets

func build(world) -> void:
	w = world
	l = w.land
	tr = w.track
	dim = 0.42 if w._voodoo() else (0.12 if tr.theme in ["arena", "volcano"] else 0.0)
	rng.seed = 70 + int(tr.index)
	many = [0.6, 0.85, 1.35][w.quality]
	match str(tr.theme):
		"forest": _forest()
		"desert": _desert()
		"jungle": _jungle()
		"snow": _snow()
		"volcano": _volcano()
		"arena": _arena()
		"wild": _wild()
	if tr.theme not in ["wild", "arena"]:
		_stones(2, 0.42, 420, -1.8, 5.0, 0.4, 1.7, 2.4, 0.6)
	_shore()
	_start()
	if tr.way:
		_gate(int(tr.fin), "FINISH", false)
	_jumps()
	_boulders()
	_slopes()
	_bends()
	_bumpers()
	if tr.tight:
		_ribbons()
	else:
		_tape()
	_checks()
	if tr.theme != "arena":
		_fans()

# ---------- where things may stand ----------

## `count` places between `near` and `far_` metres from the edge of the trail, in the order of the lap.
func _spots(count: int, near: float, far_: float, lo: float, hi: float, steep: float = 0.6, opts: Dictionary = {}) -> Array:
	var got: Array = []
	var n: int = tr.n
	var limit: float = tr.limit
	var tries := 0
	count = int(count * many * (clampf(n / 1500.0, 1.0, 1.7) if opts.get("long", true) else 1.0))
	while got.size() < count and tries < count * 6:
		tries += 1
		var i := rng.randi() % n
		var u := rng.randf()
		var off := float(tr.lim[i]) + lerpf(near, far_, u * u if opts.get("close", true) else u)
		var s := -1.0 if rng.randf() < 0.5 else 1.0
		var c: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i]
		var x: float = c.x + rt.x * s * off + rng.randf_range(-3, 3)
		var z: float = c.z + rt.y * s * off + rng.randf_range(-3, 3)
		if not l.inside(x, z) or l.away(x, z) < limit + near - 0.6:
			continue
		var y: float = l.height(x, z)
		if y < l.sea + 0.4 or l.slope(x, z) > steep or l._read(l.damp, x, z) > 0.25:
			continue
		var k := rng.randf_range(lo, hi)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, k * rng.randf_range(0.88, 1.14), k))
		got.append([i, Transform3D(b, Vector3(x, y - float(opts.get("sink", 0.15)) * k, z))])
	got.sort_custom(func(a, b): return a[0] < b[0])
	return got.map(func(q): return q[1])

## Plants of our own making (throttle_plants.gd): `make` gives the mesh for a seed and a fullness; `kinds` different ones.
func _grow(make: Callable, kinds: int, count: int, near: float, far_: float, lo: float, hi: float, steep: float = 0.7, opts: Dictionary = {}) -> void:
	for k in kinds:
		var full: ArrayMesh = make.call(11 + k * 7, 1.0)
		var light = [make.call(11 + k * 7, 0.45), make.call(11 + k * 7, 0.1)] if opts.get("far", true) else null
		w._place(full, null, _spots(count / kinds, near, far_, lo, hi, steep, opts), w._leaf_mat, light, 10, bool(opts.get("shade", false)))

## Grass along the edge of the trail, thick where the camera is.
func _meadow(count: int, h: float, col: Color, blooms: Array = [], far_: float = 11.0) -> void:
	var kinds := 3
	for k in kinds:
		var mesh := Plants.grass(31 + k, h, 1.0, [9, 15, 20][w.quality], col.lightened(0.05 * (k - 1)), blooms[k % blooms.size()] if k < blooms.size() else null)
		w._place(mesh, null, _spots(count / kinds, -1.8 if tr.tight else -2.6, far_, 0.75, 1.5, 0.95, {"sink": 0.02}), w._leaf_mat)

## Boulders, `kinds` different shapes, `h` metres big.
func _stones(kinds: int, h: float, count: int, near: float, far_: float, lo: float, hi: float, steep: float = 1.4, flat_: float = 0.8) -> void:
	for k in kinds:
		var sd := 5 + k * 13 + int(h * 3.0)
		var a: Color = (w.pal.rock1 as Color).darkened(dim)
		var b: Color = (w.pal.rock2 as Color).darkened(dim)
		w._place(Plants.rock(sd, h, a, b, flat_), null, _spots(count / kinds, near, far_, lo, hi, steep, {"sink": h * 0.22}), w._stone_mat, Plants.rock(sd, h, a, b, flat_, 1), 10)

func _put(names: Array, h: float, count: int, near: float, far_: float, lo: float, hi: float, steep: float = 0.6, leaf = null, opts: Dictionary = {}) -> void:
	for name in names:
		var st: SurfaceTool = w.new_st()
		if w.plant(st, name, h, dim, (leaf as Color).lightened(0.0) if leaf != null else null):
			w._place(st, null, _spots(count / names.size(), near, far_, lo, hi, steep, opts))

## Along both banks of every stream: stones half in the water, pebbles above them, reeds where anything grows. They
## break the straight line the water draws against the coarse ground.
func _shore() -> void:
	var hot: bool = tr.theme == "volcano"
	var a: Color = (w.pal.rock1 as Color).lightened(0.0 if hot else 0.22).darkened(dim)
	var b: Color = (w.pal.rock2 as Color).lightened(0.0 if hot else 0.1).darkened(dim)
	var big: Array = []
	var small: Array = []
	var reeds: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 510 + int(tr.index)
	for st in l.streams:
		for arm in st.arms:
			var pts: Array = arm[0]
			for k in range(1, pts.size() - 1):
				var p: Vector3 = pts[k]
				var f := Vector2(pts[k + 1].x - pts[k - 1].x, pts[k + 1].z - pts[k - 1].z).normalized()
				var sd := Vector2(-f.y, f.x)
				var half: float = arm[1][k]
				for s in [-1.0, 1.0]:
					for q in (5 if w.quality > 0 else 3):
						var along := r.randf_range(-2.0, 2.0)
						var out_ := half + r.randf_range(-1.4, 1.5)
						var x: float = p.x + f.x * along + sd.x * s * out_
						var z: float = p.z + f.y * along + sd.y * s * out_
						if not l.inside(x, z, 8.0) or l.away(x, z) < float(tr.limit) + 1.6:
							continue
						var y: float = l.height(x, z)
						if y > p.y + 1.3 or y < p.y - 1.2:
							continue
						var roll := r.randf()
						var turn := Basis(Vector3.UP, r.randf() * TAU)
						if roll < 0.4:
							var k1 := r.randf_range(0.6, 1.9)
							big.append(Transform3D(turn.scaled(Vector3(k1, k1 * r.randf_range(0.6, 0.95), k1)), Vector3(x, maxf(y, p.y - 0.35) - 0.08 * k1, z)))
						elif roll < 0.72:
							var k2 := r.randf_range(0.5, 1.6)
							small.append(Transform3D(turn.scaled(Vector3(k2, k2 * 0.7, k2)), Vector3(x, maxf(y, p.y - 0.25) - 0.05, z)))
						elif not hot and y > p.y - 0.3 and y < p.y + 0.7:
							var k3 := r.randf_range(0.8, 1.5)
							reeds.append(Transform3D(turn.scaled(Vector3(k3, k3, k3)), Vector3(x, maxf(y, p.y - 0.15) - 0.03, z)))
	if not hot:
		_in_stream(big, r)
	for kind in 2:
		var some := big.filter(func(t): return (int(absf(t.origin.x) * 7.0) + kind) % 2 == 0)
		if not some.is_empty():
			w._place(Plants.rock(61 + kind * 9, 1.5, a, b, 0.7), null, some, w._stone_mat, Plants.rock(61 + kind * 9, 1.5, a, b, 0.7, 1), 10)
	if not small.is_empty():
		w._place(Plants.rock(83, 0.42, a.lightened(0.1), b, 0.6, 1), null, small, w._stone_mat)
	if not reeds.is_empty():
		var leaf: Color = {"snow": Color("a89a6a"), "wild": Color("a88f42"), "desert": Color("8f9a4a"), "jungle": Color("3f9a3a")}.get(str(tr.theme), Color("5f8f3a"))
		w._place(Plants.grass(47, 1.15, 0.55, [7, 10, 14][w.quality], leaf.darkened(dim)), null, reeds, w._leaf_mat)

## Rocks standing in the current, the water breaking white round them; at every waterfall a ledge of big ones at both
## ends and in the fall itself, and spray hanging over the foot of it.
func _in_stream(big: Array, r: RandomNumberGenerator) -> void:
	for st in l.streams:
		for arm in st.arms:
			if arm.size() < 3:
				continue
			var pts: Array = arm[0]
			for k in range(2, pts.size() - 2):
				var p: Vector3 = pts[k]
				var f := Vector2(pts[k + 1].x - pts[k - 1].x, pts[k + 1].z - pts[k - 1].z).normalized()
				var sd := Vector2(-f.y, f.x)
				var half: float = arm[1][k]
				var at_fall: bool = k in arm[2]
				var spots: Array = []
				if at_fall:
					var low: float = minf(p.y, pts[k + 1].y)
					for u in [-1.0, -0.72, -0.4, -0.05, 0.3, 0.62, 1.0]:
						var edge: bool = absf(u) > 0.9
						spots.append([float(u) + r.randf_range(-0.07, 0.07), r.randf_range(0.6, 2.4), low + (1.6 if edge else r.randf_range(0.4, 2.2)), r.randf_range(3.0, 4.0) if edge else r.randf_range(1.5, 2.6)])
					var foot: Vector3 = p - Vector3(f.x, 0, f.y) * 1.5 if p.y < pts[k + 1].y else pts[k + 1] + Vector3(f.x, 0, f.y) * 1.5
					_spray(foot, sd, half, low)
				elif r.randf() < (0.55 if w.quality > 0 else 0.3):
					spots.append([r.randf_range(-0.72, 0.72), r.randf_range(-2.0, 2.0), p.y, 0.0])
				for s in spots:
					var x: float = p.x + f.x * float(s[1]) + sd.x * float(s[0]) * half
					var z: float = p.z + f.y * float(s[1]) + sd.y * float(s[0]) * half
					if not l.inside(x, z, 8.0) or l.away(x, z) < float(tr.limit) + 4.0:
						continue
					var k1: float = float(s[3]) if float(s[3]) > 0.0 else r.randf_range(1.0, 2.5)
					var y: float = float(s[2]) - 0.3 - 0.1 * k1      # half in the water, as the ones at the bank
					big.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k1, k1 * r.randf_range(0.75, 1.0), k1)), Vector3(x, y, z)))

func _spray(at: Vector3, across: Vector2, half: float, low: float) -> void:
	if w.quality < 2 or w.get("_puff_mesh") == null:
		return
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 2.2
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(half * 0.8, 0.3, 1.2)
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, -0.5, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.scale_amount_min = 1.6
	p.scale_amount_max = 3.6
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	var c := Color(1, 1, 1, 0.3).darkened(dim)
	fade.colors = PackedColorArray([Color(c, 0.0), c, Color(c, 0.0)])
	p.color_ramp = fade
	p.mesh = w._puff_mesh
	p.material_override = w._puff_mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.basis = Basis(Vector3(across.x, 0, across.y), Vector3.UP, Vector3(-across.y, 0, across.x))
	p.position = Vector3(at.x, low + 0.4, at.z)
	p.visibility_range_end = 170.0
	w._root.add_child(p)

# ---------- the countries ----------

func _firs(leaf: Color, trunk: Color, h: float, wide: float, snow: float = 0.0) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.fir(sd, h, wide, leaf, trunk, full, snow)

func _trees(leaf: Color, trunk: Color, h: float, slim: bool = false) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.tree(sd, h, leaf, trunk, full, slim)

func _shrubs(leaf: Color, h: float) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.bush(sd, h, leaf, full)

func _ferns(leaf: Color, h: float) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.fern(sd, h, leaf, full)

func _forest() -> void:
	var bark := Color("6a4a32")
	_grow(_firs(Color("2f7440"), bark, 11.0, 2.7), 2, 640, 2.1, 95.0, 0.7, 1.5, 0.8, {"shade": true})
	_grow(_firs(Color("235c3a"), bark, 15.0, 3.1), 2, 260, 4.0, 110.0, 0.8, 1.4, 0.85)
	_grow(_trees(Color("86b53c"), Color("d9d4c8"), 8.5, true), 1, 110, 1.6, 55.0, 0.8, 1.3, 0.5)
	_grow(_trees(Color("5f9a36"), bark, 8.5), 1, 110, 2.4, 60.0, 0.8, 1.4, 0.5)
	_grow(_shrubs(Color("4f9a3a"), 1.3), 2, 260, 0.4, 24.0, 0.6, 1.4, 0.8)
	_grow(_ferns(Color("5aa63e"), 0.8), 2, 520, 0.1, 20.0, 0.6, 1.4, 0.8)
	# what grows under the big trees: young firs, flowers in drifts, toadstools at the edge of the trail
	_grow(_firs(Color("3f8a4a"), bark, 3.2, 1.2), 2, 360, 0.9, 34.0, 0.6, 1.4, 0.8)
	for k in 3:
		var bloom: Color = [Color("f4f0e0"), Color("ffd23f"), Color("b48ae0")][k]
		w._place(Plants.grass(91 + k, 0.5, 1.5, [14, 22, 30][w.quality], Color("5f9a3a").darkened(dim), bloom.darkened(dim)), null, _spots(170, -1.0, 16.0, 0.8, 1.5, 0.9, {"sink": 0.02}), w._leaf_mat)
	var cap: SurfaceTool = w.new_st()
	for q in [[0.0, 0.0, 1.0], [0.3, 0.12, 0.7], [-0.2, 0.26, 0.55], [0.1, -0.3, 0.8]]:
		var big: float = q[2]
		w.cyl(cap, w.at(q[0], -0.05, q[1]), 0.05 * big, 0.04 * big, 0.32 * big, Color("f0ead8").darkened(dim), 6)
		w.ball(cap, Transform3D(Basis.from_scale(Vector3(1, 0.55, 1)), Vector3(q[0], 0.27 * big, q[1])), 0.17 * big, Color("d2362a").darkened(dim), 9, 5)
	w._place(cap, null, _spots(150, -1.2, 9.0, 0.55, 1.1, 0.8, {"sink": 0.0}))
	_meadow(3600, 0.42, Color("6fa03a"), [Color("f4f0e0"), Color("ffd23f"), Color("b48ae0")])
	_stones(3, 1.8, 190, 0.5, 50.0, 0.3, 2.4)
	_put(["TreeStump", "WoodLog"], 0.9, 70, 0.8, 30.0, 0.8, 1.3, 0.5)
	_logpiles()
	if tr.index != Tracks.SCHOOL:
		_arches("wood")
	_cabin(0.38, Color("7a4e2c"), Color("8a3a2a"), false)

## Late autumn high in the north: golden larches between dark firs, red bushes, grey granite. No people, hardly a sign.
func _wild() -> void:
	var bark := Color("5f4a3a")
	_grow(_firs(Color("28563a"), bark, 13.0, 2.5), 2, 620, 2.0, 95.0, 0.7, 1.5, 0.95, {"shade": true})
	_grow(_firs(Color("d79a2c"), bark, 11.0, 2.4), 2, 420, 1.8, 90.0, 0.7, 1.4, 0.9, {"shade": true})
	_grow(_trees(Color("e0b23a"), Color("e2ddd2"), 8.0, true), 1, 150, 1.2, 50.0, 0.8, 1.3, 0.7)
	_grow(_shrubs(Color("a8402a"), 1.1), 1, 220, 0.2, 26.0, 0.5, 1.4, 1.0)
	_grow(_shrubs(Color("b98a30"), 1.2), 1, 160, 0.2, 26.0, 0.5, 1.3, 1.0)
	_grow(_ferns(Color("b8823a"), 0.75), 2, 520, 0.0, 18.0, 0.6, 1.4, 0.9)
	# under the big trees: young firs and larches, heather in purple and rust drifts, brown caps at the trail's edge
	_grow(_firs(Color("2f6a44"), bark, 3.0, 1.1), 2, 300, 0.8, 34.0, 0.6, 1.4, 0.9)
	_grow(_firs(Color("e0a836"), bark, 2.8, 1.1), 2, 220, 0.8, 34.0, 0.6, 1.4, 0.9)
	for k in 3:
		var bloom: Color = [Color("a868c8"), Color("c8503a"), Color("8a4ab0")][k]
		w._place(Plants.grass(71 + k, 0.45, 1.6, [14, 22, 30][w.quality], Color("8a7a3c").darkened(dim), bloom.darkened(dim)), null, _spots(200, -1.0, 20.0, 0.8, 1.6, 0.9, {"sink": 0.02}), w._leaf_mat)
	var cap: SurfaceTool = w.new_st()
	for q in [[0.0, 0.0, 1.0], [0.28, 0.1, 0.7], [-0.2, 0.24, 0.55]]:
		var big: float = q[2]
		w.cyl(cap, w.at(q[0], -0.05, q[1]), 0.06 * big, 0.05 * big, 0.3 * big, Color("e8dcc0").darkened(dim), 6)
		w.ball(cap, Transform3D(Basis.from_scale(Vector3(1, 0.5, 1)), Vector3(q[0], 0.26 * big, q[1])), 0.2 * big, Color("8a4a26").darkened(dim), 9, 5)
	w._place(cap, null, _spots(140, -1.2, 9.0, 0.55, 1.1, 0.8, {"sink": 0.0}))
	_meadow(4200, 0.5, Color("b0984a"), [Color("e8d9a0")])
	_stones(3, 2.4, 460, 0.3, 60.0, 0.25, 2.6, 2.4)
	_stones(2, 6.5, 80, 4.0, 80.0, 0.6, 1.7, 2.4, 1.1)
	_stones(2, 0.5, 700, -1.6, 5.0, 0.4, 1.6, 2.4, 0.6)
	_put(["TreeStump", "WoodLog"], 0.9, 180, 0.5, 26.0, 0.8, 1.5, 0.7)
	_put(["CommonTree_Dead_2"], 6.5, 90, 1.4, 60.0, 0.7, 1.4, 0.8)
	_arches("wood")
	_cabin(0.52, Color("6a4830"), Color("4a4f45"), false)

func _desert() -> void:
	_put(["Cactus_1", "Cactus_3"], 4.2, 190, 0.9, 80.0, 0.6, 1.4, 0.6, Color("5f9a45"))
	_stones(3, 2.6, 380, 0.4, 85.0, 0.25, 2.6, 1.8)
	_stones(3, 1.3, 460, -0.6, 20.0, 0.4, 2.2, 2.4, 0.75)
	_stones(2, 6.0, 90, 5.0, 60.0, 0.7, 1.9, 2.4, 1.0)
	_grow(_shrubs(Color("a8964a"), 0.9), 2, 420, 0.0, 34.0, 0.5, 1.4, 1.0)
	_grow(_ferns(Color("b9a24e"), 0.7), 1, 200, 0.0, 16.0, 0.6, 1.3, 1.0)
	for k in 2:           # yucca: stiff grey-green blades in a ball
		w._place(Plants.grass(71 + k, 1.25, 0.95, [10, 14, 18][w.quality], Color("7d9a62").darkened(dim)), null, _spots(110, 0.5, 45.0, 0.7, 1.5, 0.8, {"sink": 0.05}), w._leaf_mat)
	_meadow(1500, 0.45, Color("d0ac58"), [], 20.0)
	_put(["CommonTree_Dead_2"], 5.0, 40, 2.0, 50.0, 0.7, 1.2, 0.5)
	if tr.id != "dunes":
		_arches("rock")
	if tr.id == "oldmine":
		_mine()
	_pillars()

func _jungle() -> void:
	var palms := func(sd: int, full: float) -> ArrayMesh: return Plants.palm(sd, 10.0, Color("4fa83c"), Color("8a6c4a"), full)
	_grow(palms, 3, 380, 1.0, 70.0, 0.7, 1.35, 0.85, {"shade": true})
	_grow(_trees(Color("3a8a38"), Color("5a4634"), 13.0), 2, 380, 2.6, 75.0, 0.8, 1.5, 0.85)
	# the giants that stand over the rest, lianas hanging from them; big-leaved plants on the floor
	var giants := func(sd: int, full: float) -> ArrayMesh: return Plants.giant(sd, 24.0, Color("2f7a34"), Color("6a5540"), full)
	_grow(giants, 3, 170, 3.2, 55.0, 0.75, 1.3, 0.85, {"shade": true})
	var broads := func(sd: int, full: float) -> ArrayMesh: return Plants.broad(sd, 2.3, Color("3f9a3c"), full)
	_grow(broads, 2, 420, 0.3, 24.0, 0.6, 1.4, 0.95)
	_grow(_ferns(Color("52b040"), 1.2), 2, 760, -0.3, 26.0, 0.6, 1.5, 0.95)
	_grow(_shrubs(Color("2f8f3c"), 1.7), 2, 320, 0.4, 40.0, 0.7, 1.5, 0.95)
	_meadow(2800, 0.5, Color("5fae3a"), [Color("ff6a8a"), Color("ffd23f")])
	_stones(3, 2.4, 170, 0.5, 60.0, 0.35, 2.2, 1.6)
	_arches("wood")
	_temple()

func _snow() -> void:
	var bark := Color("5a463a")
	_grow(_firs(Color("2c6450"), bark, 11.0, 2.8, 0.85), 2, 560, 2.5, 95.0, 0.7, 1.5, 0.85, {"shade": true})
	_grow(_firs(Color("26584a"), bark, 13.0, 2.7, 0.35), 2, 260, 2.8, 90.0, 0.7, 1.3, 0.85)
	_put(["BirchTree_Dead_Snow_1"], 6.0, 60, 2.0, 50.0, 0.7, 1.2, 0.5)
	_stones(3, 2.4, 260, 0.4, 80.0, 0.3, 2.6, 1.8)
	_put(["Bush_Snow_1", "WoodLog_Snow"], 1.1, 150, 0.4, 30.0, 0.6, 1.2, 0.7, Color("4a7a60"))
	_meadow(700, 0.38, Color("b8a878"), [], 8.0)
	_arches("ice")
	# drifts beside the trail, blue ice standing out of the snow, a snowman here and there
	var drift: SurfaceTool = w.new_st()
	var white: Color = (w.pal.g2 as Color).darkened(dim)
	for q in [[0.0, 0.0, 2.2, 0.85], [1.8, 0.6, 1.5, 0.6], [-1.6, 0.9, 1.3, 0.5]]:
		w.ball(drift, Transform3D(Basis.from_scale(Vector3(1.0, float(q[3]) / float(q[2]), 0.75)), Vector3(q[0], 0, q[1])), q[2], white, 12, 6)
	w._place(drift, null, _spots(340, 0.6, 18.0, 0.7, 1.8, 0.9, {"sink": 0.0}))
	var ice: SurfaceTool = w.new_st()
	var r3 := RandomNumberGenerator.new()
	r3.seed = 21
	for k in 6:
		var an := k * 1.05 + r3.randf()
		var out := 0.0 if k == 0 else r3.randf_range(0.6, 1.3)
		w.cyl(ice, Transform3D(Basis.from_euler(Vector3(r3.randf_range(-0.35, 0.35), an, r3.randf_range(-0.35, 0.35))), Vector3(cos(an) * out, -0.4, sin(an) * out)), r3.randf_range(0.3, 0.5), 0.04, r3.randf_range(1.2, 3.4) * (1.3 if k == 0 else 1.0), Color("9fd4f2").lerp(Color("e8f6ff"), r3.randf()).darkened(dim), 5)
	w._place(ice, null, _spots(150, 1.5, 45.0, 0.8, 2.3, 0.9))
	var man: SurfaceTool = w.new_st()
	var coal := Color("1d1f27")
	for q in [[0.5, 0.55], [1.25, 0.4], [1.82, 0.27]]:
		w.ball(man, w.at(0, q[0], 0), q[1], Color("f2f6fb").darkened(dim), 12, 8)
	w.cyl(man, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.82, 0.24)), 0.055, 0.0, 0.3, Color("ff8a1e").darkened(dim), 6)
	w.cyl(man, w.at(0, 2.02, 0), 0.3, 0.3, 0.04, coal, 10)
	w.cyl(man, w.at(0, 2.05, 0), 0.19, 0.19, 0.3, coal, 10)
	for s in [-1.0, 1.0]:
		w.rod(man, Vector3(s * 0.33, 1.3, 0), Vector3(s * 0.95, 1.7, 0.05), 0.025, Color("5a463a"), 4)
		w.ball(man, w.at(s * 0.1, 1.9, 0.235), 0.035, coal, 6, 4)
	for k in 3:
		w.ball(man, w.at(0, 1.05 + k * 0.2, 0.37 - absf(k - 1) * 0.03), 0.04, coal, 6, 4)
	w._place(man, null, _spots(20, 2.0, 7.0, 0.9, 1.15, 0.5, {"sink": 0.0, "close": false}))
	_cabin(0.3, Color("6a4428"), Color("f2f6fb"), true)
	_cabin(0.72, Color("7a5030"), Color("f2f6fb"), true)

func _volcano() -> void:
	_stones(3, 2.6, 460, 0.4, 90.0, 0.25, 2.9, 2.0)
	_put(["CommonTree_Dead_2"], 6.0, 130, 1.8, 70.0, 0.6, 1.3, 0.6)
	_spires()
	_arches("rock")
	_cone()

# ---------- the race's own things ----------

func _frame(i: int, d: float = 0.0, lift: float = 0.0) -> Transform3D:
	var si := posmod(i, int(tr.n))
	var td: Vector2 = tr.dir[si]
	return Transform3D(Basis.looking_at(Vector3(td.x, 0, td.y), Vector3.UP), Tracks.at(tr, si, d) + Vector3(0, lift, 0))

## The start: a blown-up arch over the line, a chequered strip on the ground, tents and vans in the paddock.
func _start() -> void:
	_gate(0, "MUDDY THROTTLE", true, 0.9)      # (smaller letters: the longer name must fit the arch)
	_paddock()

func _gate(i0: int, text: String, lamps: bool, high := 1.5) -> void:
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var hw: float = float(tr.lim[i0]) + 0.4
	var hi := 7.6
	var c1 := Color("ff5a1a") if not w._voodoo() else Color("5a1a8a")
	var c2 := Color("1d1f27")
	var pts: Array = []
	for k in 21:                                # a rounded gate: up, over, down
		var u := k / 20.0
		var a := PI * u
		pts.append(Vector3(-cos(a) * hw * minf(1.0, 0.55 + 0.6 * sin(a)) if absf(cos(a)) < 0.999 else -cos(a) * hw, hi * pow(sin(a), 0.42), 0))
	pts[0] = Vector3(-hw, -1.0, 0)
	pts[20] = Vector3(hw, -1.0, 0)
	for k in 20:
		w.rod(st, pts[k], pts[k + 1], 0.95, c1 if k % 4 < 2 else c2, 12)
		w.ball(st, Transform3D(Basis.IDENTITY, pts[k + 1]), 0.95, c1 if k % 4 < 2 else c2, 10, 7)
	w.rbox(st, w.at(0, hi - 1.9, 0), Vector3(hw * 1.25, 1.9, 0.5), c2, 0.2)
	w.box(gl, w.at(0, hi - 0.92, 0), Vector3(hw * 1.2, 0.09, 0.54), w._neon() * 0.62)
	w.box(gl, w.at(0, hi - 2.88, 0), Vector3(hw * 1.2, 0.09, 0.54), w._neon() * 0.62)
	var xf := _frame(i0)
	w._mesh(st, w._lit).transform = xf
	w._mesh(gl, w._glow).transform = xf
	w.word(w.tr(text), xf * w.at(0, hi - 1.9, 0.3), high, Color.WHITE)
	# the lamps of the gate
	for k in 3 if lamps else 0:
		var m: StandardMaterial3D = w._glow.duplicate()
		m.vertex_color_use_as_albedo = false
		m.albedo_color = Color(0.16, 0.05, 0.05)
		var b: SurfaceTool = w.new_st()
		w.ball(b, Transform3D.IDENTITY, 0.33, Color.WHITE, 12, 8)
		var mi: MeshInstance3D = w._mesh(b, m)
		mi.transform = xf * w.at((k - 1) * 1.1, hi - 3.5, 0.2)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.start_lamps.append(m)
	var ch: SurfaceTool = w.new_st()
	var cols := 14
	var cw: float = float(tr.hw[i0]) * 2.0 / cols
	for a in cols:
		for b in 2:
			var d0: float = -float(tr.hw[i0]) + a * cw
			var z := b * 0.7
			var q := []
			for p in [[d0, z], [d0 + cw, z], [d0 + cw, z + 0.7], [d0, z + 0.7]]:
				q.append(Tracks.at(tr, i0 + float(p[1]) / float(tr.step), float(p[0])) + Vector3(0, 0.035, 0))
			w.quad(ch, q[0], q[1], q[2], q[3], Color("f4f4f4") if (a + b) % 2 == 0 else Color("16171c"), Vector3.UP)
	w._mesh(ch, w._lit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Tents and vans round the start.
func _paddock() -> void:
	if tr.theme == "arena":
		return
	var spots: Array = []
	for i in range(-34, 40, 11):
		for s in [-1.0, 1.0]:
			var c: Vector3 = tr.pos[posmod(i, int(tr.n))]
			var rt: Vector2 = tr.right[posmod(i, int(tr.n))]
			var off: float = float(tr.lim[posmod(i, int(tr.n))]) + 8.5 + rng.randf() * 3.0
			var x: float = c.x + rt.x * s * off
			var z: float = c.z + rt.y * s * off
			if l.inside(x, z) and l.away(x, z) > float(tr.limit) + 6.0 and l.slope(x, z) < 0.35 and l.height(x, z) > l.sea + 0.5:
				var to := Vector3(c.x - x, 0, c.z - z).normalized()
				spots.append(Transform3D(Basis.looking_at(-to, Vector3.UP), Vector3(x, l.height(x, z) - 0.25, z)))
	var cols2 := [Color("e5322a"), Color("1f7bff"), Color("ffcc14"), Color("f2f4f7")]
	for v in 4:
		var t: SurfaceTool = w.new_st()
		var far: SurfaceTool = w.new_st()
		if v % 2 == 0:
			_tent(t, cols2[v])
			_tent(far, cols2[v], true)
		else:
			_van(t, cols2[v])
			_van(far, cols2[v], true)
		var mine: Array = []
		for k in spots.size():
			if k % 4 == v:
				mine.append(spots[k])
		w._place(t, null, mine, null, Fx.sunny(far.commit()))

func _tent(st: SurfaceTool, col: Color, plain: bool = false) -> void:
	var c := col.darkened(dim)
	for sx in [-2.4, 2.4]:
		for sz in [-1.7, 1.7]:
			w.rod(st, Vector3(sx, 0, sz), Vector3(sx, 2.6, sz), 0.05, Color("c9ced6").darkened(dim), 4 if plain else 6)
	for q in [[Vector3(-2.6, 2.5, 1.9), Vector3(2.6, 2.5, 1.9)], [Vector3(2.6, 2.5, 1.9), Vector3(2.6, 2.5, -1.9)], [Vector3(2.6, 2.5, -1.9), Vector3(-2.6, 2.5, -1.9)], [Vector3(-2.6, 2.5, -1.9), Vector3(-2.6, 2.5, 1.9)]]:
		w.quad(st, q[0], q[1], Vector3(0.3 * signf(q[1].x), 3.9, 0), Vector3(0.3 * signf(q[0].x), 3.9, 0), c)
		w.quad(st, q[0], q[1], q[1] - Vector3(0, 0.45, 0), q[0] - Vector3(0, 0.45, 0), Color("f4f4f4").darkened(dim))
	if plain:
		return
	w.box(st, w.at(0, 0.8, 0.4), Vector3(2.6, 0.08, 0.8), Color("8a6a42").darkened(dim))
	for sx in [-1.1, 1.1]:
		w.box(st, w.at(sx, 0.4, 0.4), Vector3(0.08, 0.8, 0.7), Color("5a4a38").darkened(dim))
	for k in 5:
		w.cyl(st, w.at(-0.9 + k * 0.45, 0.84, 0.4), 0.1, 0.08, 0.26, [Color("e5322a"), Color("1f7bff"), Color("ffcc14")][k % 3], 7)
	for k in 3:                                 # spare wheels
		w.ring(st, w.at(-1.7, 0.12 + k * 0.2, -0.8), 0.28, 0.09, Color("22242a"), 12, 5)

func _van(st: SurfaceTool, col: Color, plain: bool = false) -> void:
	var c := col.darkened(dim)
	var glass := Color("22303c").darkened(dim)
	w.rbox(st, w.at(0.5, 1.35, 0), Vector3(3.9, 1.9, 1.95), c, 0.22)
	w.rbox(st, w.at(-2.0, 1.0, 0), Vector3(1.5, 1.2, 1.9), c, 0.25)
	w.box(st, w.at(0.5, 1.2, 0.985), Vector3(3.7, 0.24, 0.03), Color("f4f4f4").darkened(dim))
	w.box(st, Transform3D(Basis(Vector3.BACK, -0.55), Vector3(-1.75, 1.75, 0)), Vector3(0.06, 0.85, 1.6), glass)
	if plain:
		return
	w.box(st, w.at(-1.1, 1.8, 0.98), Vector3(0.9, 0.6, 0.04), glass)
	for sx in [-1.75, 1.55]:
		for sz in [-0.9, 0.9]:
			w.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx, 0.42, sz)), 0.3, 0.13, Color("1b1c20"), 14, 6)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx, 0.42, sz - 0.1)), 0.2, 0.2, 0.2, Color("b9c0ca").darkened(dim), 10)
	for sz in [-0.65, 0.65]:
		w.ball(st, w.at(-2.74, 1.0, sz), 0.14, Color("fff2c0"), 8, 5)

## Feather flags at the lip of every jump, in the colour of what is coming; a board in front of streams and lava.
func _jumps() -> void:
	var sets := {}
	for f in tr.feats:
		var col: Color = {"mega": Color("ff3a2e"), "double": Color("ff3a2e"), "table": Color("ff9a1e"), "drop": Color("ff9a1e"), "ledge": Color("ff3a2e"), "cliff": Color("ff3a2e"), "gorge": Color("ff3a2e"), "river": Color("2f9aff"), "stream": Color("2f9aff"), "lava": Color("ff3a2e")}.get(f.kind, Color("ffd21e"))
		if tr.tight and f.kind in ["rocks", "log", "roll", "whoops", "garden"]:
			continue                              # out here nobody plants a flag for that
		var lip: float = {"table": 10.0, "mega": 16.0, "double": 8.0, "drop": 22.0, "stream": 1.0, "river": 1.0, "lava": 9.0, "gorge": 10.5, "cliff": 9.0, "kicker": 7.0, "ledge": 5.0}.get(f.kind, 1.0)
		var i := int(f.i) + int(lip / float(tr.step))
		for s in [-1.0, 1.0]:
			var xf := _frame(i, s * (float(tr.hw[posmod(i, int(tr.n))]) + 1.0))
			xf.basis = xf.basis * Basis(Vector3.UP, 0.0 if s > 0.0 else PI)
			if not sets.has(col):
				sets[col] = []
			sets[col].append(xf)
	for col in sets:
		var st: SurfaceTool = w.new_st()
		_feather(st, col)
		w._place(st, null, sets[col], null, null, 1)

## Stones lying loose in a boulder field, on the trail itself: they show why it shakes there. Big ones crowd its edges.
func _boulders() -> void:
	var small: Array = [[], []]
	var large: Array = []
	for f in tr.feats:
		if f.kind not in ["garden", "rocks"]:
			continue
		var field: bool = f.kind == "garden"
		for k in int(int(f.n) * (3.4 if field else 1.6) * (1.0 if w.quality > 0 else 0.6)):
			var i := int(f.i) + rng.randi_range(1, maxi(int(f.n) - 2, 2))
			var j := posmod(i, int(tr.n))
			var hw: float = float(tr.hw[j]) + 0.8
			var d := rng.randf_range(-hw, hw)
			var big := rng.randf_range(0.7, 1.5) + 0.9 * smoothstep(0.3, 1.0, absf(d) / hw) * rng.randf()      # the middle is worn clear
			var p := Tracks.at(tr, i, d)
			small[k % 2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3(big, big * 0.8, big * rng.randf_range(0.8, 1.2))), p - Vector3(0, 0.05 * big, 0)))
		if field:
			for k in int(int(f.n) * 0.7):
				var i := int(f.i) + rng.randi_range(1, maxi(int(f.n) - 2, 2))
				var j := posmod(i, int(tr.n))
				var big := rng.randf_range(0.7, 1.7)
				var d := (float(tr.lim[j]) + 0.55 * big + rng.randf_range(0.0, 2.4)) * (1.0 if k % 2 == 0 else -1.0)
				var c: Vector3 = tr.pos[j]
				var rt: Vector2 = tr.right[j]
				var x := c.x + rt.x * d
				var z := c.z + rt.y * d
				if l.away(x, z) < float(tr.limit) + 0.4 * big:      # it would lie on another stretch
					continue
				large.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * big), Vector3(x, maxf(l.height(x, z), Tracks.ground(tr, i, signf(d) * float(tr.lim[j])) - 0.5) + 0.1 * big, z)))
	var a: Color = (w.pal.rock1 as Color).darkened(dim)
	var b: Color = (w.pal.rock2 as Color).darkened(dim)
	for k in 2:
		w._place(Plants.rock(61 + k * 9, 0.42, a, b, 0.7, 1), null, small[k], w._stone_mat, Plants.rock(61 + k * 9, 0.42, a, b, 0.7, 0), 12)
	w._place(Plants.rock(83, 1.0, a, b, 0.85), null, large, w._stone_mat, Plants.rock(83, 1.0, a, b, 0.85, 1), 8)

## A warning sign where a long steep way down begins, another where a climb does.
func _slopes() -> void:
	var signs: Array = [[], []]
	for which in 2:
		var list: PackedFloat32Array = tr.run if which == 0 else tr.climb
		for i in range(10, int(tr.n)):
			if list[i] > 0.0 and list[i - 1] <= 0.0:
				for s in [-1.0, 1.0]:
					var at_ := i - 14
					var xf := _frame(at_, s * (float(tr.lim[posmod(at_, int(tr.n))]) + 0.5))
					signs[which].append(xf)
	for which in 2:
		var st: SurfaceTool = w.new_st()
		var red := Color("e5322a").darkened(dim * 0.5)
		var pale := Color("fff4d8").darkened(dim * 0.5)
		w.rod(st, Vector3(0, -0.6, 0), Vector3(0, 2.0, 0), 0.05, Color("6b4a2c").darkened(dim), 5)
		for q in [[1.0, 0.0, red if which == 0 else Color("1f6fd8").darkened(dim * 0.5)], [0.76, 0.012, pale]]:
			var k: float = q[0]
			var z: float = 0.06 + float(q[1])
			w.quad(st, Vector3(-0.86 * k, 2.5 - 0.72 * k, z), Vector3(0.86 * k, 2.5 - 0.72 * k, z), Vector3(0.02, 2.5 + 0.86 * k, z), Vector3(-0.02, 2.5 + 0.86 * k, z), q[2], Vector3.BACK)
		# the slope itself, black on white: falling to the right, or rising
		var up := 1.0 if which == 1 else -1.0
		w.quad(st, Vector3(-0.42, 2.0, 0.085), Vector3(0.42, 2.0, 0.085), Vector3(0.42, 2.0 + (0.52 if up > 0.0 else 0.03), 0.085), Vector3(-0.42, 2.0 + (0.52 if up < 0.0 else 0.03), 0.085), Color("17181d"), Vector3.BACK)
		w._place(st, null, signs[which], null, null, 1)

func _feather(st: SurfaceTool, col: Color) -> void:
	w.rod(st, Vector3(0, -0.5, 0), Vector3(0, 3.6, 0), 0.035, Color("dfe4ea").darkened(dim), 5, 0.018)
	var prev := [0.0, 0.7]
	for k in 9:
		var u := k / 8.0
		var y := 0.9 + 2.9 * u
		var wide := 0.75 * (1.0 - pow(maxf(u - 0.35, 0.0) / 0.65, 2.0))
		if k > 0:
			w.quad(st, Vector3(0.02, float(prev[0]), 0), Vector3(0.02 + float(prev[1]), float(prev[0]), 0), Vector3(0.02 + wide, y, 0), Vector3(0.02, y, 0), (col if k % 4 != 2 else Color("f6f6f6")).darkened(dim * 0.6), Vector3(0, 0.25, 1))
		prev = [y, wide]

## Straw bales on the outside of every hard bend, arrow boards behind them.
func _bends() -> void:
	var bales: Array = []
	var boards: Array = []
	var last := -99
	for i in range(6, int(tr.n) - 6):
		var c: float = tr.curv[i]
		if absf(c) < (1.0 / 17.0 if tr.tight else 1.0 / 46.0) or tr.open[i] == 1:
			continue
		var out := -signf(c)
		if i % 2 == 0 and not tr.tight:
			var xf := _frame(i, out * (float(tr.lim[i]) + 0.5), 0.0)
			xf.basis = xf.basis * Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
			bales.append(xf)
			if rng.randf() < 0.3:
				bales.append(Transform3D(xf.basis * Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), xf.origin + Vector3(0, 0.78, 0)))
		if i - last > (16 if tr.tight else 11):
			last = i
			var q := _frame(i, out * (float(tr.lim[i]) + 1.9))
			var td: Vector2 = tr.dir[i]
			var rt: Vector2 = tr.right[i]
			var look := Vector3(td.x - rt.x * out * 0.9, 0, td.y - rt.y * out * 0.9).normalized()
			q.basis = Basis.looking_at(look, Vector3.UP) * Basis.from_scale(Vector3(signf(c), 1, 1))
			boards.append(q)
	var st: SurfaceTool = w.new_st()
	var straw := Color("d9b04a").darkened(dim)
	if tr.theme == "arena":
		for k in 3:
			w.ring(st, w.at(0, 0.16 + k * 0.28, 0), 0.42, 0.16, [Color("23252b"), Color("e8e8ea"), Color("23252b")][k].darkened(dim), 14, 6)
	else:
		if tr.theme == "snow":
			straw = Color("e8cf8a").darkened(dim)
		w.rbox(st, w.at(0, 0.38, 0), Vector3(0.8, 0.78, 1.7), straw, 0.09)
		for sz in [-0.45, 0.45]:
			w.box(st, w.at(0, 0.38, sz), Vector3(0.83, 0.81, 0.045), Color("a8432a").darkened(dim))
	w._place(st, null, bales)
	var bd: SurfaceTool = w.new_st()
	for sx in [-0.8, 0.8]:
		w.rod(bd, Vector3(sx, -0.6, 0), Vector3(sx, 1.2, 0), 0.05, Color("6b4a2c").darkened(dim), 5)
	w.box(bd, w.at(0, 1.55, 0), Vector3(2.5, 0.95, 0.07), Color("ffc81e").darkened(dim))
	for k in 3:                                  # arrow heads, pointing to +x
		var x := -0.75 + k * 0.62
		for y in [[1.55, 0.3], [1.55, -0.3]]:
			w.quad(bd, Vector3(x + 0.38, y[0], 0.045), Vector3(x + 0.1, y[0] + y[1], 0.045), Vector3(x - 0.16, y[0] + y[1], 0.045), Vector3(x + 0.12, y[0], 0.045), Color("17181d"), Vector3.BACK)
	w._place(bd, null, boards)

## Where the rideable ground ends there is something to see and to bounce off, all the way along both sides: logs in the
## woods, rocks in the desert and on the volcano, a snow wall, painted blocks in the arena (owner 2026-12-27: "the tracks have an
## invisible wall. either make it so i keep going off the track, or add in bumpers or something"). The engine stops a bike at
## `lim` (throttle_engine.gd _edges); these lie just outside it.
func _bumpers() -> void:
	const L := 4.0
	var n: int = tr.n
	var sets: Array = [[], []]
	for s in [-1.0, 1.0]:
		for i in range(0, n, 4):
			if tr.way and i >= int(tr.end) and i < n - Tracks.RUN_UP:
				continue                              # never drawn, never ridden
			var j := (i + 4) % n
			if tr.open[i] == 1 or tr.open[j] == 1:
				continue                              # a stream or a gap runs out through here
			var bend: float = tr.curv[i]
			if not tr.tight and absf(bend) >= 1.0 / 46.0 and signf(bend) == -s:
				continue                              # the straw bales stand there
			var a := Tracks.at(tr, i, s * (float(tr.lim[i]) + 0.6))
			var b := Tracks.at(tr, j, s * (float(tr.lim[j]) + 0.6))
			var z := (b - a).normalized()
			var x := Vector3.UP.cross(z).normalized()
			var long := a.distance_to(b)
			if long < 0.5 or long > 9.0:
				continue
			sets[(i / 4 + (0 if s < 0.0 else 1)) % 2].append(Transform3D(Basis(x, z.cross(x), z * (long + 0.12) / L), (a + b) / 2.0))
	for k in 2:
		var st: SurfaceTool = w.new_st()
		match str(tr.theme):
			"snow":
				w.rbox(st, w.at(0, 0.3 + 0.05 * k, 0), Vector3(0.95, 0.72 + 0.1 * k, L), Color("eef4fb").darkened(dim), 0.26)
			"arena":
				w.rbox(st, w.at(0, 0.34, 0), Vector3(0.5, 0.68, L - 0.06), [Color("e5322a"), Color("f2f2f2")][k].darkened(dim), 0.08)
			"desert", "volcano":
				var c0: Color = (w.pal.rock1 as Color).darkened(dim)
				var c1: Color = (w.pal.rock2 as Color).darkened(dim)
				for q in 3:
					var big := [0.50, 0.40, 0.56, 0.44, 0.52, 0.46][q + k * 3] as float
					var bs := Basis(Vector3.UP, q * 1.9 + k) * Basis.from_scale(Vector3(1.0, 0.74, 1.25))
					w.ball(st, Transform3D(bs, Vector3(0.08 * (q - 1) * (1 - 2 * k), big * 0.42, (q - 1) * 1.32)), big, c0 if (q + k) % 2 == 0 else c1, 7, 4)
			_:
				var bark := Color("7a5636").darkened(dim + 0.07 * k)
				var r := 0.27 - 0.03 * k
				w.rod(st, Vector3(0, r * 0.82, -L / 2.0 + 0.05), Vector3(0, r * 0.82, L / 2.0 - 0.05), r, bark, 8)
				for sz in [-1.0, 1.0]:
					w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 * sz), Vector3(0, r * 0.82, sz * (L / 2.0 - 0.05))), r * 0.93, r * 0.93, 0.02, Color("d9b27a").darkened(dim), 8)
				w.rod(st, Vector3(0.12, r * 1.3, 0.5 - k), Vector3(0.34, r * 2.3, 0.62 - k), 0.05, bark.darkened(0.1), 4, 0.02)      # the stub of a branch
		w._place(st, null, sets[k])

## Red and white tape on stakes along the trail: on the outside of bends and beside the jumps.
func _tape() -> void:
	var n: int = tr.n
	var st: SurfaceTool = w.new_st()
	var count := 0
	var tint := [Color("e5322a").darkened(dim), Color("f6f6f6").darkened(dim)] if tr.theme != "snow" else [Color("ff7a14").darkened(dim), Color("23252c")]
	var flush := func() -> void:
		if count > 0:
			w._mesh(st, w._lit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in [-1.0, 1.0]:
		for block in range(0, n, 80):
			st = w.new_st()
			count = 0
			for i in range(block, mini(block + 80, n), 4):
				var j := (i + 4) % n
				var bend: float = tr.curv[i]
				if tr.open[i] == 1 or tr.open[j] == 1:
					continue
				if absf(bend) > 1.0 / 46.0 and signf(bend) == -s:
					continue                              # the bales stand there
				if fposmod(sin(floor(i / 40.0) * 12.99 + s * 3.0) * 43758.5, 1.0) < 0.3 and tr.lift[i] == 0.0:
					continue                              # a gap: people cross here
				var a := Tracks.at(tr, i, s * (float(tr.lim[i]) + 0.15))
				var b := Tracks.at(tr, j, s * (float(tr.lim[j]) + 0.15))
				w.rod(st, a - Vector3(0, 0.4, 0), a + Vector3(0, 1.0, 0), 0.035, Color("e8e2d0").darkened(dim), 4)
				var sag := (a + b) / 2.0 + Vector3(0, 0.76, 0)
				for part in [[a + Vector3(0, 0.88, 0), sag, 0], [sag, b + Vector3(0, 0.88, 0), 1]]:
					var from: Vector3 = part[0]
					var to: Vector3 = part[1]
					for q in 2:
						var p0 := from.lerp(to, q / 2.0)
						var p1 := from.lerp(to, (q + 1) / 2.0)
						w.quad(st, p0, p1, p1 + Vector3(0, 0.1, 0), p0 + Vector3(0, 0.1, 0), tint[q], Vector3(0, 0.4, 1))
				count += 1
			flush.call()

## Out in the wild the way is marked by a ribbon on a stake now and then, and the odd paint mark on a stone.
func _ribbons() -> void:
	var xfs: Array = []
	var i := 30
	while i < int(tr.fin):
		if tr.open[i] == 0:
			var bend: float = tr.curv[i]
			var s := -signf(bend) if absf(bend) > 0.02 else (1.0 if rng.randf() < 0.5 else -1.0)
			var xf := _frame(i, s * (float(tr.lim[i]) - 0.2))
			xf.basis = xf.basis * Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, rng.randf_range(-0.1, 0.1))
			xfs.append(xf)
		i += rng.randi_range(14, 26)
	var st: SurfaceTool = w.new_st()
	var tint := Color("ff6a14") if tr.theme != "volcano" else Color("4fe0ff")
	w.rod(st, Vector3(0, -0.4, 0), Vector3(0.03, 1.15, 0), 0.03, Color("8a6a48").darkened(dim), 5)
	w.quad(st, Vector3(0.03, 1.05, 0), Vector3(0.42, 0.98, 0.10), Vector3(0.40, 0.90, 0.12), Vector3(0.03, 0.96, 0), tint.darkened(dim * 0.5), Vector3(0, 0.3, 1))
	w.quad(st, Vector3(0.03, 1.0, 0), Vector3(0.24, 0.70, -0.06), Vector3(0.17, 0.66, -0.06), Vector3(0.0, 0.93, 0), tint.darkened(0.12 + dim * 0.5), Vector3(0, 0.3, 1))
	w._place(st, null, xfs)

## A cloth banner over the trail at each checkpoint.
func _checks() -> void:
	for k in tr.checks.size():
		var xf := _frame(int(tr.checks[k]))
		var hw: float = float(tr.lim[int(tr.checks[k])]) + 0.3
		var st: SurfaceTool = w.new_st()
		for sx in [-hw, hw]:
			w.rod(st, Vector3(sx, -1.0, 0), Vector3(sx, 7.2, 0), 0.13, Color("d9dee6").darkened(dim), 8)
			w.ball(st, w.at(sx, 7.25, 0), 0.2, Color("ffc81e").darkened(dim), 8, 5)
		var cloth := Color("1766d8") if not w._voodoo() else Color("3a1470")
		var prev := Vector3.ZERO
		for q in 13:
			var u := q / 12.0
			var p := Vector3(lerpf(-hw, hw, u), 7.0 - 0.55 * sin(PI * u), 0.14 * sin(u * 14.0))
			if q > 0:
				w.quad(st, prev, p, p - Vector3(0, 1.35, 0), prev - Vector3(0, 1.35, 0), cloth.lightened(0.06 * (q % 2)).darkened(dim * 0.5), Vector3(0, 0.3, 1))
			prev = p
		w._mesh(st, w._lit).transform = xf
		w.word("%d / %d" % [k + 1, tr.checks.size()], xf * w.at(0, 5.85, 0.3), 0.95, Color.WHITE)

func _fans() -> void:
	var groups: Array = [[], [], []]
	var n: int = tr.n
	var near_jump := PackedByteArray()
	near_jump.resize(n)
	for f in tr.feats:
		if tr.tight and rng.randf() > (0.0 if tr.theme == "wild" else 0.35):
			continue
		if f.kind in ["table", "mega", "double", "drop", "stream", "ledge", "cliff", "gorge", "river"]:
			for k in range(4, int(f.n), 7):
				near_jump[posmod(int(f.i) + k, n)] = 1
	for i in n:
		var bend: float = tr.curv[i]
		var want: bool = near_jump[i] == 1 or (absf(bend) > 1.0 / 50.0 and i % 13 == 0 and not tr.tight) or (i < 50 or i > n - 50 or (tr.way and absi(i - int(tr.fin)) < 34)) and i % 8 == 0
		if not want:
			continue
		for s in [-1.0, 1.0]:
			if rng.randf() > 0.55 * many + 0.1 or tr.open[i] == 1:
				continue
			var c: Vector3 = tr.pos[i]
			var rt: Vector2 = tr.right[i]
			var off: float = float(tr.lim[i]) + 2.7
			var x: float = c.x + rt.x * s * off
			var z: float = c.z + rt.y * s * off
			if l.away(x, z) < float(tr.limit) + 1.8 or l.slope(x, z) > 0.55 or l.height(x, z) < l.sea + 0.3 or l._read(l.damp, x, z) > 0.2:
				continue
			var to := Vector3(c.x - x, 0, c.z - z).normalized()
			groups[rng.randi() % 3].append(Transform3D(Basis.looking_at(-to, Vector3.UP), Vector3(x, l.height(x, z) - 0.1, z)))
	for g in 3:
		var pair: Array = Fx.keep("fans|%d|%.2f" % [g, dim], Fx._people.bind(w, 4 + g, 91 + g, dim, false))
		w._place(pair[0], null, groups[g], Fx._cheer(w), pair[1])

# ---------- over the trail ----------

## Natural gates: a rock bridge, a fallen giant, a bow of ice. On plain stretches, a third of the lap apart.
func _arches(kind: String) -> void:
	var n: int = tr.n
	for u in [0.18, 0.62]:
		var i := int(u * int(tr.fin))
		var tries := 0
		while tries < 160 and not _plain(i):
			i = (i + 2) % n
			tries += 1
		if tries >= 160:
			continue
		var st: SurfaceTool = w.new_st()
		var hw: float = float(tr.lim[i]) + 3.2
		var r2 := RandomNumberGenerator.new()
		r2.seed = i
		if kind == "wood":
			# a dead giant leans across from one bank to the other
			var bark := Color("5f432b").darkened(dim)
			var a := Vector3(-hw - 5.0, 1.0, 1.5)
			var b := Vector3(hw + 6.0, 11.0, -2.5)
			w.rod(st, a, a.lerp(b, 0.5), 1.35, bark, 12, 1.15)
			w.rod(st, a.lerp(b, 0.5), b, 1.15, bark.lightened(0.04), 12, 0.75)
			for k in 7:
				var p := a.lerp(b, 0.15 + k * 0.12)
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1.5, 0.45, 1.2)), p + Vector3(0, 1.0, 0)), 1.0, Color("4f8f3a").darkened(dim + 0.05 * (k % 3)), 8, 5)
			for k in 6:
				var p := a.lerp(b, 0.32 + k * 0.11)
				w.rod(st, p, p + Vector3(r2.randf_range(-0.4, 0.4), -r2.randf_range(1.2, 2.6), 0), 0.05, Color("3f7a34").darkened(dim), 4, 0.02)
			for k in 5:                              # its roots
				var an := k * 1.25
				w.rod(st, a, a + Vector3(-1.8, sin(an) * 2.6, cos(an) * 2.6), 0.42, bark, 6, 0.08)
			w.rod(st, Vector3(hw + 3.4, -3.0, -1.7), Vector3(hw + 3.4, 9.6, -1.7), 0.9, bark.darkened(0.1), 10, 0.7)
		else:
			var c1: Color = (w.pal.rock1 as Color) if kind == "rock" else Color("a8d8ee")
			var c2: Color = (w.pal.rock2 as Color) if kind == "rock" else Color("dff3fb")
			for k in 23:
				var a := PI * k / 22.0
				var p := Vector3(-cos(a) * hw * 1.08, sin(a) * 9.6 - 1.2, r2.randf_range(-0.6, 0.6))
				var big := (2.3 + 1.5 * absf(cos(a))) * r2.randf_range(0.85, 1.15)
				var bs := Basis.from_euler(Vector3(r2.randf() * 0.5, r2.randf() * TAU, r2.randf() * 0.5)) * Basis.from_scale(Vector3(1.0, 0.85, 1.25))
				w.ball(st, Transform3D(bs, p), big, (c1.lerp(c2, r2.randf())).darkened(dim), 5, 3)
			if kind == "ice":
				for k in 13:
					var x := lerpf(-hw * 0.72, hw * 0.72, k / 12.0)
					var y := sin(acos(clampf(-x / (hw * 1.08), -1, 1))) * 9.6 - 2.6
					w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(x, y, r2.randf_range(-0.7, 0.7))), 0.24, 0.0, r2.randf_range(0.9, 2.3), Color("e8f8ff").darkened(dim), 6)
		var mi: MeshInstance3D = w._mesh(st, w._lit)
		mi.transform = _frame(i)
		mi.visibility_range_end = 420.0

func _plain(i: int) -> bool:
	for k in range(-10, 12, 2):
		var j := posmod(i + k, int(tr.n))
		if tr.lift[j] != 0.0 or absf(tr.curv[j]) > 0.012:
			return false
	for c in tr.checks:
		if absi(int(c) - i) < 26:
			return false
	return i > 40 and i < int(tr.fin) - 40

# ---------- landmarks ----------

func _near(u: float, off: float, flat: float = 0.35) -> Vector3:
	for k in 60:
		var i := posmod(int(u * tr.fin) + k * 7, int(tr.n))
		for s in [1.0, -1.0]:
			var c: Vector3 = tr.pos[i]
			var rt: Vector2 = tr.right[i]
			var x: float = c.x + rt.x * s * off
			var z: float = c.z + rt.y * s * off
			if l.inside(x, z, 14.0) and l.away(x, z) > float(tr.limit) + off * 0.45 and l.slope(x, z) < flat and l.height(x, z) > l.sea + 0.6 and l._read(l.damp, x, z) < 0.05:
				return Vector3(x, l.height(x, z), z)
	return Vector3.INF

func _logpiles() -> void:
	var st: SurfaceTool = w.new_st()
	var bark := Color("7a5636").darkened(dim)
	for row in 3:
		for k in 4 - row:
			var y := 0.38 + row * 0.62
			var x := (k - (3 - row) / 2.0) * 0.74
			w.rod(st, Vector3(x, y, -2.3), Vector3(x, y, 2.3), 0.36, bark.darkened(0.06 * ((k + row) % 2)), 9)
			for sz in [-2.32, 2.32]:
				w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 * signf(sz)), Vector3(x, y, sz)), 0.33, 0.33, 0.02, Color("d9b27a").darkened(dim), 9)
	w._place(st, null, _spots(16, 2.2, 22.0, 0.9, 1.2, 0.25))

func _cabin(u: float, wall: Color, roof: Color, snowy: bool) -> void:
	var p := _near(u, 24.0)
	if p == Vector3.INF:
		return
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var c := wall.darkened(dim)
	for k in 9:                                   # round logs
		for sz in [-2.6, 2.6]:
			w.rod(st, Vector3(-3.7, 0.2 + k * 0.36, sz), Vector3(3.7, 0.2 + k * 0.36, sz), 0.2, c.darkened(0.07 * (k % 2)), 7)
		for sx in [-3.4, 3.4]:
			w.rod(st, Vector3(sx, 0.2 + k * 0.36, -2.9), Vector3(sx, 0.2 + k * 0.36, 2.9), 0.2, c.darkened(0.07 * (k % 2)), 7)
	for s in [-1.0, 1.0]:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, s * 0.68), Vector3(0, 4.45, s * 1.75)), Vector3(8.4, 0.28 if not snowy else 0.5, 4.7), roof.darkened(dim))
		for k in 5:
			w.box(st, w.at(s * 3.4, 3.4 + k * 0.42, 0), Vector3(0.2, 0.44, 4.8 - k * 1.0), c.darkened(0.1))
	w.box(st, w.at(1.9, 5.3, -1.0), Vector3(0.8, 2.6, 0.8), Color("8a8078").darkened(dim))
	w.box(st, w.at(-0.9, 1.3, 2.82), Vector3(1.2, 2.3, 0.12), Color("4a2e1a").darkened(dim))
	for sx in [-2.5, 1.2]:
		w.box(gl if w.is_night() or snowy else st, w.at(sx, 1.8, 2.84), Vector3(1.0, 0.95, 0.08), Color("ffcf70") * (0.6 if w.is_night() or snowy else 0.9))
		w.box(st, w.at(sx, 1.8, 2.86), Vector3(0.07, 1.0, 0.1), Color("f0e6d0").darkened(dim))
		w.box(st, w.at(sx, 1.27, 2.9), Vector3(1.2, 0.1, 0.2), Color("f0e6d0").darkened(dim))
	var i := _closest(p)
	var c0: Vector3 = tr.pos[i]
	var xf := Transform3D(Basis.looking_at(-Vector3(c0.x - p.x, 0, c0.z - p.z).normalized(), Vector3.UP), p - Vector3(0, 0.2, 0))
	w._mesh(st, w._lit).transform = xf
	w._mesh(gl, w._glow).transform = xf

func _closest(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in range(0, int(tr.n), 4):
		var d := Vector2(tr.pos[i].x - p.x, tr.pos[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return best

## Tall thin towers of banded rock.
## Rock turned on a lathe: `rings` = [height, radius, colour of the bed above it] from the foot up. Fluted and dented by
## its seed so that no two sides are alike; closed with a flat top.
func _lathe(rings: Array, seg: int, seed_: int, dent: float = 0.15) -> ArrayMesh:
	var r2 := RandomNumberGenerator.new()
	r2.seed = seed_
	var ph := [r2.randf() * TAU, r2.randf() * TAU, r2.randf() * TAU]
	var lean := Vector2(r2.randf_range(-0.05, 0.05), r2.randf_range(-0.05, 0.05))
	var n := rings.size()
	var pts: Array = []
	for q in rings:
		var row := PackedVector3Array()
		var y: float = q[0]
		var jit := r2.randf_range(-0.04, 0.04)
		for s in seg:
			var a := TAU * s / seg
			var k := 1.0 + jit + dent * (0.55 * sin(a * 3.0 + ph[0] + y * 0.13) + 0.3 * sin(a * 5.0 + ph[1] - y * 0.21) + 0.15 * sin(a * 9.0 + ph[2]))
			row.append(Vector3(cos(a) * float(q[1]) * k + lean.x * y, y, sin(a) * float(q[1]) * k + lean.y * y))
		pts.append(row)
	var st: SurfaceTool = w.new_st()
	for i in n - 1:
		for s in seg:
			var s1 := (s + 1) % seg
			for c in [[i, s], [i, s1], [i + 1, s1], [i, s], [i + 1, s1], [i + 1, s]]:
				var ri: int = c[0]
				var si: int = c[1]
				var around: Vector3 = pts[ri][(si + 1) % seg] - pts[ri][(si + seg - 1) % seg]
				var rise: Vector3 = pts[mini(ri + 1, n - 1)][si] - pts[maxi(ri - 1, 0)][si]
				st.set_color(rings[i][2])
				st.set_normal(rise.cross(around).normalized())
				st.add_vertex(pts[ri][si])
	var top := Vector3(lean.x, 1.0, lean.y) * float(rings[n - 1][0])
	for s in seg:
		for v in [top, pts[n - 1][(s + 1) % seg], pts[n - 1][s]]:
			st.set_color((rings[n - 1][2] as Color).lightened(0.1))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

## The desert's towers of rock: a wide foot of fallen stone, a waist the wind has eaten, a harder cap left hanging over
## it. The beds lie in the same order in every one, as they would.
func _pillars() -> void:
	var r1: Color = (w.pal.rock1 as Color).darkened(dim + 0.1)
	var r2c: Color = (w.pal.rock2 as Color).darkened(dim)
	var beds: Array = [r1, r2c, r1.lerp((w.pal.g2 as Color).darkened(dim), 0.22).darkened(0.08), r2c.darkened(0.2), r1.darkened(0.1)]
	var order := [1, 0, 3, 0, 1, 2, 0, 4, 1, 0, 3, 2, 0, 1, 4, 0, 2]
	# how many, radius of the foot, height, the waist and the cap as shares of the foot, how near the trail
	var kinds := [[7, 6.2, 25.0, 0.5, 0.66, 16.0], [6, 4.4, 33.0, 0.42, 0.56, 14.0], [6, 12.5, 16.0, 0.8, 0.86, 30.0], [6, 7.6, 20.0, 0.45, 0.76, 18.0]]
	for v in kinds.size():
		var kind: Array = kinds[v]
		var rr := RandomNumberGenerator.new()
		rr.seed = 5 + v
		var rings: Array = []
		var steps := 16
		var y := -2.5
		for k in steps + 1:
			var u := k / float(steps)
			var r := lerpf(1.0, float(kind[3]), smoothstep(0.08, 0.72, u)) + 0.4 * (1.0 - smoothstep(0.0, 0.16, u))
			if u > 0.78:
				r = lerpf(r, float(kind[4]), smoothstep(0.78, 0.84, u)) * (1.0 - 0.3 * smoothstep(0.93, 1.0, u))
			rings.append([y, float(kind[1]) * r * rr.randf_range(0.93, 1.07), beds[order[k]]])
			y += (float(kind[2]) + 2.5) / steps * rr.randf_range(0.6, 1.4)
		w._place(_lathe(rings, 13, 40 + v), null, _spots(int(kind[0]), float(kind[5]), 95.0, 0.7, 1.45, 0.8, {"close": false}), w._stone_mat, _lathe(rings, 7, 40 + v), 10)

## Basalt: six-sided columns standing packed together, broken off at every height, the tallest in the middle.
func _spires() -> void:
	for v in 3:
		var st: SurfaceTool = w.new_st()
		var r2 := RandomNumberGenerator.new()
		r2.seed = 8 + v
		var wide := [0.62, 0.8, 0.5][v] as float
		var tall := [9.0, 6.0, 13.0][v] as float
		var lean := Basis.from_euler(Vector3(r2.randf_range(-0.1, 0.1), 0, r2.randf_range(-0.1, 0.1)))
		for qx in range(-2, 3):
			for qz in range(-2, 3):
				var at := Vector2(qx + 0.5 * (qz & 1), qz * 0.866) * wide * 1.74
				var far := at.length() / (wide * 4.0)
				if far > 1.0 or r2.randf() < 0.12:
					continue
				var h := tall * (1.0 - 0.75 * far) * r2.randf_range(0.55, 1.15) + 1.5
				var col := Color("37323a").lightened(r2.randf_range(0.0, 0.1)).darkened(dim).srgb_to_linear()     # the stone material takes its colours as they are
				w.cyl(st, Transform3D(lean * Basis(Vector3.UP, PI / 6.0), lean * Vector3(at.x, -1.5, at.y)), wide, wide, h, col, 6)
		w._place(st, null, _spots(18, 3.0, 80.0, 0.6, 1.6, 1.0), w._stone_mat)
	# vents: a ring of scorched stones round a hole that glows
	var ring: SurfaceTool = w.new_st()
	var hot: SurfaceTool = w.new_st()
	var r3 := RandomNumberGenerator.new()
	r3.seed = 31
	for k in 9:
		var a := TAU * k / 9.0 + r3.randf_range(-0.2, 0.2)
		var big := r3.randf_range(0.45, 0.85)
		w.ball(ring, Transform3D(Basis.from_euler(Vector3(r3.randf(), r3.randf() * 3.0, r3.randf())).scaled(Vector3(1, 0.7, 1)), Vector3(cos(a) * 1.9, 0.1, sin(a) * 1.9)), big, Color("241f24").lightened(r3.randf_range(0.0, 0.08)).darkened(dim), 7, 5)
	var fire: Color = Color("ff6a1e") if not w._voodoo() else Color("5aff2a")
	w.cyl(hot, w.at(0, -0.2, 0), 1.9, 1.9, 0.32, fire, 12)
	w.cyl(hot, w.at(0, -0.15, 0), 1.0, 1.0, 0.3, fire.lerp(Color("fff0a0"), 0.6), 10)
	w._place(ring, hot, _spots(34, 2.5, 60.0, 0.7, 1.6, 0.5, {"sink": 0.0}))

## The mountain itself: a burning cone behind the hills, smoke over it.
func _cone() -> void:
	var out: Vector3 = Vector3(l.mid.x, 0, l.mid.y) + Vector3(0.55, 0, -0.83) * (float(l.span) + 260.0)
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var tall := 230.0
	var seg := 40
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.9
	var ring := func(k: int, u: float) -> Vector3:
		var a := TAU * k / seg
		var r := lerpf(250.0, 34.0, pow(u, 0.62)) * (1.0 + 0.16 * noise.get_noise_2d(cos(a) * 2.2 + u, sin(a) * 2.2) * (1.0 - u * 0.5))
		return Vector3(cos(a) * r, tall * u + 9.0 * noise.get_noise_2d(a * 3.0, u * 3.0) * u, sin(a) * r)
	var rock := (w.pal.rock2 as Color).lerp(w.pal.hz, 0.18)
	for row in 9:
		for k in seg:
			var a: Vector3 = ring.call(k, row / 9.0)
			var b: Vector3 = ring.call((k + 1) % seg, row / 9.0)
			var c: Vector3 = ring.call((k + 1) % seg, (row + 1) / 9.0)
			var d: Vector3 = ring.call(k, (row + 1) / 9.0)
			w.quad(st, a, b, c, d, rock.lightened(0.04 * ((k * 7 + row * 3) % 4)))
	var hot := Color("ff6a1e") if not w._voodoo() else Color("5aff2a")
	for k in [3, 11, 14, 22, 30, 37]:              # rivers of fire running down
		var wide := 6.5
		for row in range(1, 9):
			var u0 := row / 9.0
			var a: Vector3 = ring.call(k, u0)
			var b: Vector3 = ring.call(k, u0 + 1.0 / 9.0)
			var side := Vector3(-a.z, 0, a.x).normalized() * wide * (0.35 + 0.65 * u0) * 0.5
			var o := Vector3(a.x, 0, a.z).normalized() * 3.0 + Vector3(0, 1.5, 0)
			w.quad(gl, a + o - side, a + o + side, b + o + side, b + o - side, hot.lerp(Color("ffd06a"), u0 * 0.6))
	w.cyl(gl, w.at(0, tall - 12.0, 0), 33.0, 33.0, 6.0, hot.lightened(0.2), 20)
	for pair in [[st, w._lit], [gl, w._glow]]:
		var mi: MeshInstance3D = w._mesh(pair[0], pair[1])
		mi.position = out + Vector3(0, float(l.low) - 20.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _temple() -> void:
	var p := _near(0.45, 34.0, 0.5)
	if p == Vector3.INF:
		return
	var st: SurfaceTool = w.new_st()
	var stone := Color("9a9a82").darkened(dim)
	for k in 6:
		var s := 17.0 - k * 2.5
		w.box(st, w.at(0, k * 1.9 - 1.0, 0), Vector3(s, 2.0, s), stone.darkened(0.05 * (k % 2)))
		if k < 5:
			for q in 4:
				var b := Basis(Vector3.UP, q * PI / 2.0)
				w.ball(st, Transform3D(b * Basis.from_scale(Vector3(1.6, 0.4, 0.8)), b * Vector3(s * 0.28 * (1 if k % 2 == 0 else -1), k * 1.9 + 0.1, s * 0.46)), 0.9, Color("4f8f3a").darkened(dim), 7, 4)
	for k in 14:
		w.box(st, w.at(0, k * 0.72 - 0.4, 8.9 - k * 0.52), Vector3(3.0, 0.75, 0.9), stone.lightened(0.08))
	w.box(st, w.at(0, 11.4, 0), Vector3(3.6, 2.6, 3.6), stone)
	w.box(st, w.at(0, 11.2, 1.7), Vector3(1.4, 2.0, 0.4), Color("20241c"))
	w.box(st, w.at(0, 12.9, 0), Vector3(4.4, 0.6, 4.4), stone.lightened(0.05))
	var c0: Vector3 = tr.pos[_closest(p)]
	w._mesh(st, w._lit).transform = Transform3D(Basis.looking_at(-Vector3(c0.x - p.x, 0, c0.z - p.z).normalized(), Vector3.UP), p)

func _mine() -> void:
	var p := _near(0.4, 26.0, 0.5)
	if p == Vector3.INF:
		return
	var st: SurfaceTool = w.new_st()
	var wood := Color("7a5636").darkened(dim)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			w.rod(st, Vector3(sx * 3.4, -1.0, sz * 3.4), Vector3(sx * 1.2, 15.0, sz * 1.2), 0.28, wood, 6)
		for k in 4:
			var u0 := k / 4.0
			var a := lerpf(3.4, 1.2, u0)
			var b := lerpf(3.4, 1.2, u0 + 0.25)
			w.rod(st, Vector3(sx * a, u0 * 15.0, -a), Vector3(sx * b, u0 * 15.0 + 3.7, b), 0.14, wood.darkened(0.1), 5)
			w.rod(st, Vector3(-a, u0 * 15.0, sx * a), Vector3(b, u0 * 15.0 + 3.7, sx * b), 0.14, wood.darkened(0.1), 5)
	w.box(st, w.at(0, 15.2, 0), Vector3(3.4, 0.3, 3.4), wood)
	w.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 16.6, 0)), 1.5, 0.14, Color("6a5a50").darkened(dim), 20, 5)
	for k in 6:
		var a := TAU * k / 6.0
		w.rod(st, Vector3(0, 16.6, 0), Vector3(cos(a) * 1.5, 16.6 + sin(a) * 1.5, 0), 0.05, Color("6a5a50").darkened(dim), 4)
	w.box(st, w.at(6.5, 1.6, 0), Vector3(6.0, 3.6, 5.0), wood.lightened(0.05))
	for s in [-1.0, 1.0]:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, s * 0.5), Vector3(6.5, 3.9, s * 1.35)), Vector3(6.6, 0.2, 3.4), Color("8f5a3c").darkened(dim))
	w._mesh(st, w._lit).transform = Transform3D(Basis(Vector3.UP, 0.6), p)

## The night arena: stands on all sides, floodlights, big screens.
func _arena() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in tr.pos:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var pad := 21.0
	var mid := (lo + hi) / 2.0
	var half := (hi - lo) / 2.0 + Vector2(pad, pad)
	var y0: float = tr.base[0]
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var rows := 11
	var seats: Array = []
	var cr: SurfaceTool = w.new_st()
	for side in 4:
		var b := Basis(Vector3.UP, side * PI / 2.0)           # +z of the side looks into the ring
		var along := half.x if side % 2 == 0 else half.y
		var out := half.y if side % 2 == 0 else half.x
		var c := Vector3(mid.x, y0, mid.y) + b * Vector3(0, 0, -out)
		var len_ := along * 2.0 + 24.0
		w.box(st, Transform3D(b, c + b * Vector3(0, 1.1, 0.3)), Vector3(along * 2.0 + 2.0, 2.4, 0.5), Color("1c1f2b"))
		w.box(gl, Transform3D(b, c + b * Vector3(0, 2.36, 0.3)), Vector3(along * 2.0 + 2.0, 0.12, 0.54), w._neon() * 0.5)
		var ads := int(along * 2.0 / 12.0)
		for k in ads:
			w.box(st, Transform3D(b, c + b * Vector3((k - (ads - 1) / 2.0) * 12.0, 1.25, 0.58)), Vector3(10.5, 1.3, 0.05), [Color("ff5a1a"), Color("1766d8"), Color("f4f4f4"), Color("ffc81e")][k % 4].darkened(0.25))
		for r in rows:
			w.box(st, Transform3D(b, c + b * Vector3(0, 1.2 + r * 0.85, -1.2 - r * 1.35)), Vector3(len_, 1.7 + r * 1.7, 1.4), [Color("2a3048"), Color("232840")][r % 2])
			if r > 0:       # the house is full: people painted on the step behind each row (Fx.CROWD)
				var ry := 2.05 + (r - 1) * 1.7
				var cq := [[-len_ / 2.0, 0.0], [len_ / 2.0, 0.0], [len_ / 2.0, 1.0], [-len_ / 2.0, 1.0]]
				for e in [0, 1, 2, 0, 2, 3]:
					cr.set_uv(Vector2(float(cq[e][0]) + len_ / 2.0, float(cq[e][1])))
					cr.set_uv2(Vector2(r + side * 13.0, 0.0))
					cr.set_normal(b * Vector3(0, 0, 1))
					cr.add_vertex(c + b * Vector3(float(cq[e][0]), ry + 1.7 * float(cq[e][1]), -0.46 - r * 1.35))
			var shown := r % 2 == 0 if w.quality == 2 else r % 4 == 0
			if shown:
				for x in range(int(-along + 2), int(along), 7):
					if rng.randf() < 0.9:
						seats.append(Transform3D(b, c + b * Vector3(x + rng.randf_range(-0.5, 0.5), 2.05 + r * 1.7, -1.05 - r * 1.35)))
		var top := 1.2 + rows * 1.7
		w.box(st, Transform3D(b * Basis(Vector3.RIGHT, 0.12), c + b * Vector3(0, top + 7.0, -rows * 1.35 + 3.0)), Vector3(len_, 0.4, 13.0), Color("171a26"))
		for x in range(int(-along), int(along) + 1, 18):
			w.rod(st, c + b * Vector3(x, 0, -rows * 1.35 - 2.4), c + b * Vector3(x, top + 7.4, -rows * 1.35 - 2.4), 0.3, Color("39405a"), 6)
		w.box(gl, Transform3D(b, c + b * Vector3(0, top + 5.9, -rows * 1.35 + 9.4)), Vector3(len_ - 4.0, 0.14, 0.2), Color("ff5a1a") * 0.6 if not w._voodoo() else Color("39ff14") * 0.6)
		# a screen in the middle of each side
		w.box(st, Transform3D(b, c + b * Vector3(0, top + 3.6, -rows * 1.35 + 6.0)), Vector3(17.0, 6.0, 0.6), Color("0c0e15"))
		w.word("MUDDY THROTTLE", Transform3D(b, c + b * Vector3(0, top + 3.6, -rows * 1.35 + 6.4)), 1.65, Color("ffb52e"))
	w._mesh(st, w._lit)
	w._mesh(gl, w._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crowd := MeshInstance3D.new()
	crowd.mesh = cr.commit()
	crowd.material_override = Fx.crowd_material(dim)
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._root.add_child(crowd)
	for g in 3:
		var pair: Array = Fx.keep("seats|%d" % g, Fx._people.bind(w, 6, 191 + g, 0.12, false))
		var mine: Array = []
		for k in seats.size():
			if k % 3 == g:
				mine.append(seats[k])
		w._place(pair[0], null, mine, Fx._cheer(w), pair[1], 4)
	# the infield: heaps of earth, stacks of tyres, crates, big round banners
	var heap: SurfaceTool = w.new_st()
	for q in [[0, 0, 3.4, 1.5], [2.6, 1.0, 2.3, 1.0], [-2.2, 1.4, 2.6, 1.15]]:
		w.ball(heap, Transform3D(Basis.from_scale(Vector3(1, float(q[3]) / float(q[2]), 1)), Vector3(q[0], 0, q[1])), q[2], (w.pal.trail as Color).darkened(0.3), 11, 7)
	w._place(heap, null, _spots(26, 5.0, 40.0, 0.7, 1.3, 9.0, {"close": false}))
	var tyres: SurfaceTool = w.new_st()
	for q in [[0, 0, 4], [0.95, 0.1, 3], [0.45, 0.85, 2], [-0.9, 0.3, 3]]:
		for k in int(q[2]):
			w.ring(tyres, w.at(q[0], 0.16 + k * 0.28, q[1]), 0.33, 0.14, Color("26282f") if k % 2 == 0 else Color("d8dae0"), 12, 5)
	w._place(tyres, null, _spots(40, 2.0, 30.0, 0.9, 1.2, 9.0, {"close": false, "sink": 0.0}))
	for c3 in [Color("ff5a1a"), Color("1766d8"), Color("ffc81e")]:
		var cube: SurfaceTool = w.new_st()
		w.rbox(cube, w.at(0, 1.5, 0), Vector3(3.2, 3.2, 3.2), c3.darkened(dim * 0.5), 0.5)
		w.rbox(cube, w.at(0, 1.5, 0), Vector3(3.3, 0.7, 3.3), Color("f4f4f4").darkened(dim * 0.5), 0.12)
		w._place(cube, null, _spots(9, 4.0, 30.0, 0.8, 1.2, 9.0, {"close": false, "sink": 0.0}))
	# feather flags along the course, towers of lamps on the infield
	for c4 in [Color("ff5a1a"), Color("1f7bff"), Color("ffd23f")]:
		var fl: SurfaceTool = w.new_st()
		_feather(fl, c4)
		w._place(fl, null, _spots(16, 1.6, 6.0, 0.9, 1.2, 9.0, {"sink": 0.0}))
	var tw: SurfaceTool = w.new_st()
	var tg: SurfaceTool = w.new_st()
	var steel := Color("5a627c").darkened(dim)
	var legs := [Vector3(-0.45, 0, -0.45), Vector3(0.45, 0, -0.45), Vector3(0.45, 0, 0.45), Vector3(-0.45, 0, 0.45)]
	for f in 4:
		w.rod(tw, legs[f] + Vector3(0, -0.3, 0), legs[f] + Vector3(0, 11.0, 0), 0.06, steel, 5)
		for k in 8:
			w.rod(tw, legs[f] + Vector3(0, 0.4 + k * 1.3, 0), legs[(f + 1) % 4] + Vector3(0, 1.7 + k * 1.3, 0), 0.035, steel, 4)
	w.box(tw, w.at(0, 11.25, 0), Vector3(3.6, 0.3, 0.5), Color("2a3048").darkened(dim))
	for a in 4:
		for s in [-1.0, 1.0]:
			w.ball(tg, Transform3D(Basis.from_scale(Vector3(1, 1, 0.5)), Vector3(-1.2 + a * 0.8, 11.25, s * 0.3)), 0.3, Color(1.0, 0.96, 0.85), 8, 5)
	w._place(tw, tg, _spots(7, 9.0, 34.0, 1.0, 1.0, 9.0, {"close": false, "sink": 0.0}))
	var flare_mat := StandardMaterial3D.new()        # the glare of the big lamps
	flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flare_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flare_mat.albedo_texture = Light._glare("sun")
	flare_mat.albedo_color = Color(1.0, 0.95, 0.84) * (1.5 if not w._voodoo() else 0.5)
	flare_mat.disable_fog = true
	var flare_mesh := QuadMesh.new()
	flare_mesh.size = Vector2(46.0, 46.0)
	# floodlights in the corners
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(mid.x + sx * (half.x + 4.0), y0, mid.y + sz * (half.y + 4.0))
			var t: SurfaceTool = w.new_st()
			var g: SurfaceTool = w.new_st()
			w.cyl(t, w.at(0, 0, 0), 0.8, 0.5, 34.0, Color("4a5270"), 8)
			w.box(t, w.at(0, 36.0, 0), Vector3(9.0, 5.0, 0.6), Color("2a3048"))
			for a in 5:
				for q in 3:
					w.ball(g, Transform3D(Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(-3.4 + a * 1.7, 34.4 + q * 1.6, 0.4)), 0.66, Color(1.0, 0.97, 0.88), 8, 5)
			var look := Transform3D(Basis.looking_at(Vector3(sx, 0.35, sz).normalized(), Vector3.UP), p)
			w._mesh(t, w._lit).transform = look
			w._mesh(g, w._glow).transform = look
			var flare := MeshInstance3D.new()
			flare.mesh = flare_mesh
			flare.material_override = flare_mat
			flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flare.position = look * Vector3(0, 36.0, 1.2)
			w._root.add_child(flare)

extends RefCounted

## Throttle: everything that stands on the land (throttle_land.gd): trees, rocks and plants from the model library
## scattered where they would grow, the race's own things (start arch, flags on every jump, straw bales and tape on the
## bends, arrow boards, spectators), arches of rock, wood or ice over the trail, and one landmark per country.
## `w` = the world (shape helpers, _place), `l` = the land.

const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const Fx = preload("res://scripts/games/throttle/throttle_fx.gd")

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
	_start()
	_jumps()
	_bends()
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
	count = int(count * many)
	while got.size() < count and tries < count * 6:
		tries += 1
		var i := rng.randi() % n
		var u := rng.randf()
		var off := limit + lerpf(near, far_, u * u if opts.get("close", true) else u)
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

func _put(names: Array, h: float, count: int, near: float, far_: float, lo: float, hi: float, steep: float = 0.6, leaf = null, opts: Dictionary = {}) -> void:
	for name in names:
		var st: SurfaceTool = w.new_st()
		if w.plant(st, name, h, dim, (leaf as Color).lightened(0.0) if leaf != null else null):
			w._place(st, null, _spots(count / names.size(), near, far_, lo, hi, steep, opts))

# ---------- the countries ----------

func _forest() -> void:
	var stone: Color = (w.pal.rock1 as Color).lightened(0.12)
	var fir := Color("2f7a45")
	_put(["PineTree_1", "PineTree_3"], 9.0, 620, 1.5, 95.0, 0.7, 1.5, 0.75, fir)
	_put(["PineTree_3"], 13.0, 120, 6.0, 110.0, 0.9, 1.4, 0.8, fir.darkened(0.12))
	_put(["BirchTree_1", "CommonTree_2"], 7.5, 150, 2.0, 60.0, 0.8, 1.3, 0.45, Color("7fb23c"))
	_put(["Bush_1", "Plant_1"], 1.3, 260, 0.4, 26.0, 0.6, 1.3, 0.7, Color("4a9a3c"))
	_put(["Grass", "Flowers"], 0.6, 460, -1.6, 14.0, 0.7, 1.4, 0.7, Color("6fae3e"), {"sink": 0.05})
	_put(["Rock_Moss_3", "Rock_2"], 1.8, 130, 0.8, 60.0, 0.5, 2.6, 1.2, stone, {"sink": 0.5})
	_put(["TreeStump", "WoodLog"], 0.9, 50, 0.8, 30.0, 0.8, 1.3, 0.4)
	_logpiles()
	if tr.index != Tracks.SCHOOL:
		_arches("wood")
	_cabin(0.38, Color("7a4e2c"), Color("8a3a2a"), false)

func _desert() -> void:
	var stone: Color = (w.pal.rock1 as Color).lightened(0.12)
	_put(["Cactus_1", "Cactus_3"], 4.2, 170, 1.2, 80.0, 0.6, 1.4, 0.5, Color("5f9a45"))
	_put(["Rock_2", "Rock_5"], 2.6, 220, 0.8, 85.0, 0.4, 2.8, 1.4, stone, {"sink": 0.5})
	_put(["Grass"], 0.6, 260, -1.4, 30.0, 0.6, 1.3, 0.6, Color("c9a24a"), {"sink": 0.05})
	_put(["Bush_1"], 1.0, 110, 0.6, 40.0, 0.6, 1.2, 0.6, Color("a08a3c"))
	_put(["CommonTree_Dead_2"], 5.0, 26, 3.0, 50.0, 0.7, 1.2, 0.4)
	if tr.id != "dunes":
		_arches("rock")
	if tr.id == "oldmine":
		_mine()
	_pillars()

func _jungle() -> void:
	var stone: Color = (w.pal.rock1 as Color).lightened(0.12)
	_put(["PalmTree_1", "PalmTree_3"], 9.0, 260, 1.6, 70.0, 0.7, 1.4, 0.7, Color("3f9a3a"))
	_put(["Willow_2", "CommonTree_2"], 11.0, 260, 3.0, 90.0, 0.8, 1.5, 0.75, Color("2f7f38"))
	_put(["Plant_1", "Plant_3"], 1.7, 420, -0.4, 26.0, 0.6, 1.6, 0.8, Color("45a83c"))
	_put(["Bush_1"], 1.7, 200, 0.6, 40.0, 0.7, 1.5, 0.8, Color("2f8a3a"))
	_put(["Grass", "Flowers"], 0.7, 380, -1.5, 14.0, 0.8, 1.5, 0.7, Color("5fae3a"), {"sink": 0.05})
	_put(["Rock_Moss_3"], 2.4, 130, 0.8, 60.0, 0.5, 2.4, 1.3, stone, {"sink": 0.5})
	_arches("wood")
	_temple()

func _snow() -> void:
	var stone: Color = (w.pal.rock1 as Color).lightened(0.12)
	_put(["PineTree_Snow_1", "PineTree_Snow_3"], 9.0, 520, 1.6, 95.0, 0.7, 1.5, 0.75, Color("2f6a5a"))
	_put(["PineTree_1"], 8.0, 110, 2.0, 80.0, 0.7, 1.3, 0.7, Color("2f6a5a"))
	_put(["BirchTree_Dead_Snow_1"], 6.0, 60, 2.0, 50.0, 0.7, 1.2, 0.5)
	_put(["Rock_Snow_2"], 2.4, 160, 0.8, 80.0, 0.5, 2.8, 1.4, stone, {"sink": 0.5})
	_put(["Bush_Snow_1", "WoodLog_Snow"], 1.1, 120, 0.6, 30.0, 0.6, 1.2, 0.6, Color("4a7a60"))
	_arches("ice")
	_cabin(0.3, Color("6a4428"), Color("f2f6fb"), true)
	_cabin(0.72, Color("7a5030"), Color("f2f6fb"), true)

func _volcano() -> void:
	var stone: Color = (w.pal.rock1 as Color).lightened(0.12)
	_put(["Rock_2", "Rock_5"], 2.6, 260, 0.8, 90.0, 0.4, 3.0, 1.6, stone, {"sink": 0.5})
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
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var hw: float = float(tr.limit) + 0.4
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
	var xf := _frame(0)
	w._mesh(st, w._lit).transform = xf
	w._mesh(gl, w._glow).transform = xf
	w.word("THROTTLE", xf * w.at(0, hi - 1.9, 0.3), 1.5, Color.WHITE)
	# the lamps of the gate
	for k in 3:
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
	var cw: float = float(tr.width) / cols
	for a in cols:
		for b in 2:
			var d0: float = -float(tr.half) + a * cw
			var z := b * 0.7
			var q := []
			for p in [[d0, z], [d0 + cw, z], [d0 + cw, z + 0.7], [d0, z + 0.7]]:
				q.append(Tracks.at(tr, float(p[1]) / float(tr.step), float(p[0])) + Vector3(0, 0.035, 0))
			w.quad(ch, q[0], q[1], q[2], q[3], Color("f4f4f4") if (a + b) % 2 == 0 else Color("16171c"), Vector3.UP)
	w._mesh(ch, w._lit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the paddock
	if tr.theme == "arena":
		return
	var spots: Array = []
	for i in range(-34, 40, 11):
		for s in [-1.0, 1.0]:
			var c: Vector3 = tr.pos[posmod(i, int(tr.n))]
			var rt: Vector2 = tr.right[posmod(i, int(tr.n))]
			var off: float = float(tr.limit) + 8.5 + rng.randf() * 3.0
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
		w._place(t, null, mine, null, far.commit())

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
		var col: Color = {"mega": Color("ff3a2e"), "double": Color("ff3a2e"), "table": Color("ff9a1e"), "drop": Color("ff9a1e"), "stream": Color("2f9aff"), "lava": Color("ff3a2e")}.get(f.kind, Color("ffd21e"))
		var lip: float = {"table": 9.0, "mega": 13.0, "double": 8.0, "drop": 22.0, "stream": 1.0, "lava": 9.0}.get(f.kind, 1.0)
		var i := int(f.i) + int(lip / float(tr.step))
		for s in [-1.0, 1.0]:
			var xf := _frame(i, s * (float(tr.half) + 1.0))
			xf.basis = xf.basis * Basis(Vector3.UP, 0.0 if s > 0.0 else PI)
			if not sets.has(col):
				sets[col] = []
			sets[col].append(xf)
	for col in sets:
		var st: SurfaceTool = w.new_st()
		_feather(st, col)
		w._place(st, null, sets[col], null, null, 1)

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
		if absf(c) < 1.0 / 46.0 or tr.open[i] == 1:
			continue
		var out := -signf(c)
		if i % 2 == 0:
			var xf := _frame(i, out * (float(tr.limit) + 0.5), 0.0)
			xf.basis = xf.basis * Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
			bales.append(xf)
			if rng.randf() < 0.3:
				bales.append(Transform3D(xf.basis * Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), xf.origin + Vector3(0, 0.78, 0)))
		if i - last > 11:
			last = i
			var q := _frame(i, out * (float(tr.limit) + 1.9))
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

## Red and white tape on stakes along the trail: on the outside of bends and beside the jumps.
func _tape() -> void:
	var n: int = tr.n
	var st: SurfaceTool = w.new_st()
	var count := 0
	var edge: float = float(tr.limit) + 0.15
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
				var a := Tracks.at(tr, i, s * edge)
				var b := Tracks.at(tr, j, s * edge)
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

## A cloth banner over the trail at each checkpoint.
func _checks() -> void:
	for k in tr.checks.size():
		var xf := _frame(int(tr.checks[k]))
		var hw: float = float(tr.limit) + 0.3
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
		w.word("%d / 3" % (k + 1), xf * w.at(0, 5.85, 0.3), 0.95, Color.WHITE)

func _fans() -> void:
	var groups: Array = [[], [], []]
	var n: int = tr.n
	var near_jump := PackedByteArray()
	near_jump.resize(n)
	for f in tr.feats:
		if f.kind in ["table", "mega", "double", "drop", "stream"]:
			for k in range(4, int(f.n), 7):
				near_jump[posmod(int(f.i) + k, n)] = 1
	for i in n:
		var bend: float = tr.curv[i]
		var want := near_jump[i] == 1 or (absf(bend) > 1.0 / 50.0 and i % 13 == 0) or (i < 50 or i > n - 50) and i % 8 == 0
		if not want:
			continue
		for s in [-1.0, 1.0]:
			if rng.randf() > 0.55 * many + 0.1 or tr.open[i] == 1:
				continue
			var c: Vector3 = tr.pos[i]
			var rt: Vector2 = tr.right[i]
			var off: float = float(tr.limit) + 2.7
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
		var i := int(u * n)
		var tries := 0
		while tries < 160 and not _plain(i):
			i = (i + 2) % n
			tries += 1
		if tries >= 160:
			continue
		var st: SurfaceTool = w.new_st()
		var hw: float = float(tr.limit) + 3.2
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
	return i > 40 and i < int(tr.n) - 40

# ---------- landmarks ----------

func _near(u: float, off: float, flat: float = 0.35) -> Vector3:
	for k in 60:
		var i := posmod(int(u * tr.n) + k * 7, int(tr.n))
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
func _pillars() -> void:
	for v in 2:
		var st: SurfaceTool = w.new_st()
		var r2 := RandomNumberGenerator.new()
		r2.seed = 5 + v
		var y := -2.0
		var r := 4.4
		for k in 9:
			var h := r2.randf_range(1.5, 3.2)
			var nr := r * r2.randf_range(0.82, 1.06)
			w.cyl(st, Transform3D(Basis(Vector3.UP, r2.randf()), Vector3(r2.randf_range(-0.3, 0.3), y, r2.randf_range(-0.3, 0.3))), r, nr, h, (w.pal.rock1 as Color).lerp(w.pal.rock2, 0.5 + 0.5 * sin(k * 2.1)).darkened(dim), 9)
			y += h
			r = nr
		w._place(st, null, _spots(14, 12.0, 90.0, 0.7, 1.6, 0.8, {"close": false}))

func _spires() -> void:
	var st: SurfaceTool = w.new_st()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 8
	for k in 7:
		var a := k * 0.9
		var p := Vector3(cos(a) * 1.6, -1.0, sin(a) * 1.6) * (0.0 if k == 0 else 1.0)
		w.cyl(st, Transform3D(Basis.from_euler(Vector3(sin(a) * 0.13, 0, -cos(a) * 0.13)), p - Vector3(0, 1, 0)), 0.95, 0.75, r2.randf_range(3.0, 8.0) if k > 0 else 10.0, Color("3a3034").lightened(0.05 * (k % 3)).darkened(dim), 6)
	w._place(st, null, _spots(46, 3.0, 80.0, 0.5, 1.7, 1.0))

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
		w.word("THROTTLE", Transform3D(b, c + b * Vector3(0, top + 3.6, -rows * 1.35 + 6.4)), 2.6, Color("ffb52e"))
	w._mesh(st, w._lit)
	w._mesh(gl, w._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

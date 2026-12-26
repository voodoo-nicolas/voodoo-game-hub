extends RefCounted

## Road Rage: the look of the round-3 tracks (one per region) and of the Viral Lap. Colours here,
## scenery built in code from boxes, tubes and balls through the world's own helpers
## (road_rage_world.gd: box / cyl / ball into a SurfaceTool, _scatter beside the road, _gates
## across it). `w` is the world. Every theme here is original scenery: generic gates, towers and
## temples, no real building copied.
##
## The Viral Lap ("viral") is eight stretches in a row, each a tip of the hat to another game of the
## hub (SECTORS): the world blends sky, light, fog and ground from one to the next as you drive, and
## a gantry with the game's name stands where each begins.

const PALETTES := {
	# Oasis Bazaar (the old desert track): late gold light, teal sky, pale sand
	"desert": {"sky": Color("1f7f9a"), "hz": Color("ffc98a"), "ground": Color("e2bd7a"), "shoulder": Color("efd096"), "road": Color("7a6a5c"),
		"sun": Color("ffe0b0"), "sun_e": 1.45, "fog": Color("f6cf9a"), "fog_d": 0.0018, "mud": Color("c79a52"), "floor": -0.6},
	"japan": {"sky": Color("7f8fe0"), "hz": Color("ffc2d4"), "ground": Color("5f9a55"), "shoulder": Color("78b56a"), "road": Color("5c5a66"),
		"sun": Color("ffe6ee"), "sun_e": 1.25, "fog": Color("ffd0de"), "fog_d": 0.002, "mud": Color("6b4a2a"), "floor": -0.6},
	"rome": {"sky": Color("3b8fe0"), "hz": Color("ffe9bf"), "ground": Color("a8a05a"), "shoulder": Color("d8c48a"), "road": Color("8a7f72"),
		"sun": Color("fff2d6"), "sun_e": 1.45, "fog": Color("f6e3b8"), "fog_d": 0.0015, "mud": Color("9a7a4a"), "floor": -0.6},
	"tropical": {"sky": Color("1f9be8"), "hz": Color("bff2ff"), "ground": Color("ead194"), "shoulder": Color("f7e6b4"), "road": Color("8a7f74"),
		"sun": Color("fffbe6"), "sun_e": 1.5, "fog": Color("c9f3ff"), "fog_d": 0.0013, "mud": Color("b58f4a"), "floor": 0.0},
	"mountain": {"sky": Color("3f86d9"), "hz": Color("d9ecff"), "ground": Color("4f8a44"), "shoulder": Color("6f9a52"), "road": Color("60646e"),
		"sun": Color("ffffff"), "sun_e": 1.35, "fog": Color("d6e6f7"), "fog_d": 0.0014, "mud": Color("6a5a48"), "floor": -0.6},
	"france": {"sky": Color("4f9ae8"), "hz": Color("ffe6c9"), "ground": Color("7fae52"), "shoulder": Color("9cc264"), "road": Color("666872"),
		"sun": Color("fff3da"), "sun_e": 1.35, "fog": Color("f3e3d0"), "fog_d": 0.0016, "mud": Color("7a5a3a"), "floor": -0.6},
	"newyork": {"sky": Color("4a90e0"), "hz": Color("ffd9b0"), "ground": Color("4a4e5a"), "shoulder": Color("5a5e6a"), "road": Color("454852"),
		"sun": Color("fff0d8"), "sun_e": 1.3, "fog": Color("e6d2c0"), "fog_d": 0.0022, "mud": Color("222222"), "floor": -0.05},
	"egypt": {"sky": Color("2f8fe0"), "hz": Color("ffe7a8"), "ground": Color("e0bf78"), "shoulder": Color("ecd08e"), "road": Color("7c6f5e"),
		"sun": Color("fff6d8"), "sun_e": 1.6, "fog": Color("f5e0a8"), "fog_d": 0.0015, "mud": Color("c09a52"), "floor": -0.6},
	# a long lap through several countries (a track with "stages"): each stretch brings its own sky and ground
	"tour": {"sky": Color("3f86d9"), "hz": Color("d9ecff"), "ground": Color("4f8a44"), "shoulder": Color("6f9a52"), "road": Color("60646e"),
		"sun": Color("ffffff"), "sun_e": 1.35, "fog": Color("d6e6f7"), "fog_d": 0.0014, "mud": Color("6a5a48"), "floor": -0.6},
	# the Viral Lap starts in its first stretch
	"viral": {"sky": Color("0b1020"), "hz": Color("3a2a2a"), "ground": Color("2a2c33"), "shoulder": Color("3a3c44"), "road": Color("4a4c56"),
		"sun": Color("ffcf9a"), "sun_e": 0.75, "fog": Color("2a2226"), "fog_d": 0.003, "mud": Color("222222"), "floor": -0.6},
}

## The Viral Lap's stretches, in driving order. "key" picks the scenery below; "title" is the game's
## name on the gantry (a name, never translated).
const SECTORS := [
	{"key": "v_factory", "title": "LAST SHIFT", "sky": Color("0b1020"), "hz": Color("3a2a2a"), "ground": Color("2a2c33"), "shoulder": Color("3a3c44"),
		"sun": Color("ffcf9a"), "sun_e": 0.75, "fog": Color("2a2226"), "fog_d": 0.003},
	{"key": "v_ink", "title": "INK NINJA", "sky": Color("d9d2c2"), "hz": Color("f3eee2"), "ground": Color("e6e0d2"), "shoulder": Color("cfc8b8"),
		"sun": Color("fffaf0"), "sun_e": 1.1, "fog": Color("efe9dc"), "fog_d": 0.0045},
	{"key": "v_neon", "title": "BALL RUN", "sky": Color("0a0d2a"), "hz": Color("3a1a5c"), "ground": Color("15182b"), "shoulder": Color("1d2038"),
		"sun": Color("8fa0ff"), "sun_e": 0.7, "fog": Color("2a1650"), "fog_d": 0.0022},
	{"key": "v_island", "title": "BEACHED", "sky": Color("1f9be8"), "hz": Color("bff2ff"), "ground": Color("ecd79a"), "shoulder": Color("f5e6b4"),
		"sun": Color("fffbe6"), "sun_e": 1.5, "fog": Color("c9f3ff"), "fog_d": 0.0014},
	{"key": "v_chess", "title": "CHESS", "sky": Color("2a3a2f"), "hz": Color("9ab08a"), "ground": Color("3f6a4a"), "shoulder": Color("d9c9a0"),
		"sun": Color("fff3d6"), "sun_e": 1.2, "fog": Color("8aa07a"), "fog_d": 0.002},
	{"key": "v_pond", "title": "EVOLUTION", "sky": Color("06303a"), "hz": Color("1a7a7a"), "ground": Color("0f4a4a"), "shoulder": Color("1a6a5a"),
		"sun": Color("9affea"), "sun_e": 0.9, "fog": Color("0f5a5a"), "fog_d": 0.0045},
	{"key": "v_wolf", "title": "STONEWATER", "sky": Color("6f93c9"), "hz": Color("f2dcc0"), "ground": Color("a88a4a"), "shoulder": Color("c9b27a"),
		"sun": Color("ffe9c9"), "sun_e": 1.2, "fog": Color("e6d6c0"), "fog_d": 0.0026},
	{"key": "v_space", "title": "STAR RUNNER", "sky": Color("03040c"), "hz": Color("141a3a"), "ground": Color("0a0c1a"), "shoulder": Color("1a1d33"),
		"sun": Color("c9d6ff"), "sun_e": 0.85, "fog": Color("0a0c1f"), "fog_d": 0.0016},
]

## The first and last sample of stretch `s` on a track of `n` samples.
static func sector_range(s: int, n: int, count: int = SECTORS.size()) -> Array:
	return [int(float(s) * n / count), int(float(s + 1) * n / count) - 1]

static func sector_of(i: int, n: int, count: int = SECTORS.size()) -> int:
	return clampi(int(float(posmod(i, n)) * count / n), 0, count - 1)

# ---------- shared pieces ----------

## A flat pane on a wall that is turned by `b`: two triangles, for windows by the hundred.
static func _pane(w, st: SurfaceTool, b: Basis, c: Vector3, sz: Vector2, col: Color) -> void:
	var x := Vector3(sz.x / 2.0, 0, 0)
	var y := Vector3(0, sz.y / 2.0, 0)
	w.quad(st, b * (c - x + y), b * (c + x + y), b * (c + x - y), b * (c - x - y), col, b * Vector3.BACK)

## A palm: a leaning trunk in three parts and a fan of drooping leaves.
static func palm(w, st: SurfaceTool, dim: float, x: float = 0.0, z: float = 0.0, s: float = 1.0) -> void:
	# 2026-12-25: a palm from the model library when the pack has it; the code-built one below otherwise
	if w.plant(st, "PalmTree_2" if s <= 1.0 else "PalmTree_3", 7.6 * s, dim, Color("3fae52"), x, z, x * 2.0 + z):
		return
	var trunk := Color("8a6a42").darkened(dim)
	var top := Vector3(x, 0, z)
	for k in 3:
		var lean := Basis(Vector3.FORWARD, -0.12 * (k + 1))
		w.cyl(st, Transform3D(lean, top), (0.34 - 0.05 * k) * s, (0.3 - 0.05 * k) * s, 2.0 * s, trunk, 6)
		top += lean * Vector3(0, 1.95 * s, 0)
	for k in 7:
		var b := Basis(Vector3.UP, k * TAU / 7.0) * Basis(Vector3.RIGHT, 0.5)
		w.box(st, Transform3D(b, top + b * Vector3(0, 0, 1.3 * s)), Vector3(0.7, 0.08, 2.6) * s, Color("2f9a4a" if k % 2 == 0 else "3fae52").darkened(dim))
	w.ball(st, w.at(top.x, top.y - 0.2 * s, top.z), 0.3 * s, Color("6a4a2a").darkened(dim), 5, 3)

## Two posts and a beam across the road: the bones of every gate. `hw` = half the opening.
static func frame(w, st: SurfaceTool, hw: float, h: float, post: Vector3, beam_h: float, col: Color, beam_col: Color) -> void:
	for sx in [-1.0, 1.0]:
		w.box(st, w.at(sx * (hw + post.x / 2.0), h / 2.0, 0), Vector3(post.x, h, post.z), col)
	w.box(st, w.at(0, h + beam_h / 2.0, 0), Vector3((hw + post.x) * 2.0, beam_h, post.z * 1.1), beam_col)

static func _gate_samples(w, count: int, phase: float = 0.5, i0: int = 0, i1: int = -1) -> Array:
	var n: int = w.track.n
	if i1 < 0:
		i1 = n - 1
	var out: Array = []
	for k in count:
		out.append(i0 + int((k + phase) * (i1 - i0 + 1) / count))
	return out

## The sand between the road and the sea: palms, parasols with towels, surfboards, a life guard's tower.
static func _beach(w, rng: RandomNumberGenerator, dim: float) -> void:
	for big in 2:
		var tree: SurfaceTool = w.new_st()
		palm(w, tree, dim, 0.0, 0.0, 1.0 + 0.35 * big)
		w._scatter(tree, null, 5 + big * 2, 0.6, 2.6, 24.0, 0.8, 1.35, "bank", rng)
	var paints := [[Color("ff5a5a"), Color("ffffff")], [Color("2fa8e0"), Color("ffe45a")], [Color("ff9a3c"), Color("fff3d6")]]
	for v in 3:
		var sun: SurfaceTool = w.new_st()
		var tilt := Basis(Vector3.RIGHT, 0.22)
		w.cyl(sun, Transform3D(tilt, Vector3.ZERO), 0.06, 0.05, 2.7, Color("f2f2f2").darkened(dim), 5)
		for k in 8:      # the parasol, slices in two colours
			var a := TAU * k / 8.0
			var b := TAU * (k + 1) / 8.0
			var top := tilt * Vector3(0, 2.9, 0)
			var p := tilt * Vector3(cos(a) * 1.75, 2.25, sin(a) * 1.75)
			var q := tilt * Vector3(cos(b) * 1.75, 2.25, sin(b) * 1.75)
			w.quad(sun, top, p, q, top, (paints[v][k % 2] as Color).darkened(dim), tilt * Vector3(cos(a + 0.4), 1.6, sin(a + 0.4)).normalized())
			w.quad(sun, top, q, p, top, (paints[v][k % 2] as Color).darkened(dim + 0.3), Vector3.DOWN)
		w.box(sun, w.at(1.5, 0.05, 0.6), Vector3(0.95, 0.06, 2.1), (paints[v][0] as Color).lightened(0.15).darkened(dim))
		w.box(sun, w.at(1.5, 0.09, -0.2), Vector3(0.95, 0.05, 0.3), Color.WHITE.darkened(dim))
		w.box(sun, w.at(-1.5, 0.05, 0.4), Vector3(0.95, 0.06, 2.1), (paints[v][1] as Color).darkened(dim))
		w._scatter(sun, null, 13, 0.6, 5.0, 26.0, 0.9, 1.25, "bank", rng)
	var surf: SurfaceTool = w.new_st()
	for k in 4:
		w.ball(surf, Transform3D(Basis(Vector3.BACK, 0.12 * (k - 1.5)) * Basis.from_scale(Vector3(0.32, 1.25, 0.09)), Vector3((k - 1.5) * 0.85, 1.15, 0)), 1.0, [Color("ff5a5a"), Color("ffd23f"), Color("2fd0c0"), Color("7a6aff")][k].darkened(dim), 10, 6)
	w.box(surf, w.at(0, 0.9, -0.25), Vector3(3.8, 0.12, 0.12), Color("8a6a42").darkened(dim))
	w._scatter(surf, null, 23, 0.6, 3.0, 12.0, 0.9, 1.2, "bank", rng)
	var tower: SurfaceTool = w.new_st()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			w.rod(tower, Vector3(sx * 1.5, 0, sz * 1.5), Vector3(sx * 1.1, 3.0, sz * 1.1), 0.11, Color("f2f2f2").darkened(dim), 5)
	w.box(tower, w.at(0, 3.1, 0), Vector3(3.0, 0.2, 3.0), Color("e8d9b0").darkened(dim))
	w.box(tower, w.at(0, 4.1, 0), Vector3(2.2, 1.8, 2.2), Color("e23b2e").darkened(dim))
	w.box(tower, w.at(0, 4.3, 1.12), Vector3(1.4, 0.8, 0.05), Color("bfe8ff").darkened(dim))
	w.box(tower, w.at(0, 5.1, 0), Vector3(3.2, 0.2, 3.2), Color("f7f7f7").darkened(dim))
	w._scatter(tower, null, 61, 0.7, 8.0, 14.0, 1.0, 1.2, "bank", rng)

# ---------- the scenery of one theme (or one stretch of the Viral Lap) ----------

## Builds the scenery for `theme` between samples i0 and i1 (the whole lap by default).
## Returns false for a theme this file does not know (the world's own six).
static func build(w, theme: String, rng: RandomNumberGenerator, dim: float, i0: int = 0, i1: int = -1) -> bool:
	var hw: float = float(w.track.limit) + 1.4
	var voodoo: bool = w._voodoo()
	match theme:
		"viral":
			var n: int = w.track.n
			for s in SECTORS.size():
				var r: Array = sector_range(s, n)
				build(w, str(SECTORS[s].key), rng, dim, r[0], r[1])
				w._sign(int(r[0]) + 3, str(SECTORS[s].title))
		"desert":
			# a town of domes and towers at the edge of the dunes
			var house: SurfaceTool = w.new_st()
			w.box(house, w.at(0, 2.2, 0), Vector3(7, 4.4, 7), Color("f0dcae").darkened(dim))
			w.box(house, w.at(0, 4.6, 0), Vector3(7.6, 0.5, 7.6), Color("d9b87a").darkened(dim))
			w.ball(house, Transform3D(Basis.from_scale(Vector3(1, 0.85, 1)), Vector3(0, 4.8, 0)), 2.6, Color("1fa39a").darkened(dim), 10, 5)
			w.cyl(house, w.at(0, 6.9, 0), 0.12, 0.0, 1.4, Color("f5c518").darkened(dim), 5)
			w.box(house, w.at(0, 1.3, 3.52), Vector3(1.4, 2.6, 0.1), Color("3a2a4a").darkened(dim))
			for sx in [-1.0, 1.0]:
				w.box(house, w.at(sx * 2.2, 2.8, 3.52), Vector3(0.9, 1.3, 0.1), Color("2a6a8a").darkened(dim))
			w._scatter(house, null, 9, 0.75, 7.0, 34.0, 0.8, 1.5, "bank", rng, false, i0, i1)
			var tower: SurfaceTool = w.new_st()
			w.cyl(tower, w.at(0, 0, 0), 1.3, 1.0, 15.0, Color("f4e3ba").darkened(dim), 8)
			w.cyl(tower, w.at(0, 11.0, 0), 1.7, 1.7, 0.5, Color("d9b87a").darkened(dim), 8)
			w.cyl(tower, w.at(0, 15.0, 0), 1.5, 1.5, 0.4, Color("d9b87a").darkened(dim), 8)
			w.ball(tower, Transform3D(Basis.from_scale(Vector3(1, 1.3, 1)), Vector3(0, 15.6, 0)), 1.2, Color("f5c518").darkened(dim), 8, 4)
			w._scatter(tower, null, 16, 0.8, 9.0, 40.0, 0.9, 1.6, "bank", rng, false, i0, i1)
			var tree: SurfaceTool = w.new_st()
			palm(w, tree, dim)
			w._scatter(tree, null, 3, 0.55, 2.5, 40.0, 0.8, 1.4, "bank", rng, false, i0, i1)
			var cactus: SurfaceTool = w.new_st()
			if w.plant(cactus, "Cactus_1", 2.2, dim, Color("5f9a4a")):
				w.plant(cactus, "Rock_2", 0.8, dim, null, 1.3, 0.4, 2.0)
				w._scatter(cactus, null, 4, 0.5, 1.4, 22.0, 0.7, 1.6, "bank", rng, false, i0, i1)
			var tent: SurfaceTool = w.new_st()
			w.cyl(tent, w.at(0, 0, 0), 3.2, 0.0, 3.4, Color("c0392b").darkened(dim), 8)
			w.cyl(tent, w.at(0, 0, 0), 3.25, 3.25, 0.5, Color("f4e3ba").darkened(dim), 8)
			w.cyl(tent, w.at(0, 3.2, 0), 0.08, 0.08, 1.2, Color("5a4030").darkened(dim), 4)
			w._scatter(tent, null, 7, 0.4, 3.0, 14.0, 0.8, 1.3, "bank", rng, false, i0, i1)
			var dune: SurfaceTool = w.new_st()
			w.ball(dune, Transform3D(Basis.from_scale(Vector3(1.0, 0.22, 0.7)), Vector3.ZERO), 30.0, Color("e8c680").darkened(dim), 10, 4)
			w._scatter(dune, null, 12, 0.75, 55.0, 150.0, 0.7, 1.8, "floor", rng, false, i0, i1)
			var gate: SurfaceTool = w.new_st()
			frame(w, gate, hw, 8.5, Vector3(2.6, 0, 2.6), 2.2, Color("f0dcae").darkened(dim), Color("f0dcae").darkened(dim))
			for sx in [-1.0, 1.0]:
				w.ball(gate, w.at(sx * (hw + 1.3), 10.7, 0), 1.5, Color("1fa39a").darkened(dim), 8, 4)
				w.box(gate, w.at(sx * (hw - 0.9), 7.6, 0), Vector3(1.8, 1.8, 2.4), Color("e0c48a").darkened(dim))
			w.box(gate, w.at(0, 9.6, 1.45), Vector3(hw * 1.6, 0.7, 0.1), Color("2a6a8a").darkened(dim))
			w._gates(gate, null, _gate_samples(w, 3, 0.35))
		"japan":
			var sakura: SurfaceTool = w.new_st()
			w.cyl(sakura, w.at(0, 0, 0), 0.34, 0.24, 2.4, Color("4a3328").darkened(dim), 6)
			w.cyl(sakura, Transform3D(Basis(Vector3.FORWARD, -0.7), Vector3(0, 1.6, 0)), 0.16, 0.12, 1.6, Color("4a3328").darkened(dim), 5)
			w.ball(sakura, w.at(0, 3.5, 0), 1.9, Color("ffb7d0").darkened(dim), 7, 4)
			w.ball(sakura, w.at(1.4, 3.0, 0.3), 1.3, Color("ff9fc0").darkened(dim), 6, 4)
			w.ball(sakura, w.at(-1.0, 4.2, -0.4), 1.2, Color("ffd0e0").darkened(dim), 6, 4)
			var cherry: SurfaceTool = w.new_st()   # near the road: a real tree in blossom; the round one further off
			if w.plant(cherry, "CommonTree_3", 6.0, dim, Color("ffb0cc")):
				w._scatter(cherry, null, 3, 0.75, 3.0, 24.0, 0.8, 1.4, "bank", rng)
				w._scatter(sakura, null, 2, 0.55, 24.0, 58.0, 1.0, 2.0, "bank", rng)
				var petals: SurfaceTool = w.new_st()
				w.plant(petals, "Flowers", 0.6, dim, Color("78b56a"))
				w.plant(petals, "Grass", 0.6, dim, Color("78b56a"), 1.0, 0.6, 1.0)
				w._scatter(petals, null, 2, 0.5, 0.9, 9.0, 0.8, 1.5, "bank", rng)
			else:
				w._scatter(sakura, null, 2, 0.7, 3.0, 55.0, 0.9, 1.8, "bank", rng)
			var pagoda: SurfaceTool = w.new_st()
			for k in 4:
				var sz := 6.0 - k * 1.1
				w.box(pagoda, w.at(0, 1.4 + k * 3.2, 0), Vector3(sz, 2.8, sz), Color("f3ead8").darkened(dim))
				w.cyl(pagoda, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 2.8 + k * 3.2, 0)), sz * 1.05, sz * 0.5, 0.9, Color("3a3a48").darkened(dim), 4)
				w.box(pagoda, w.at(0, 1.4 + k * 3.2, sz / 2.0 + 0.03), Vector3(sz * 0.3, 1.8, 0.06), Color("b5322a").darkened(dim))
			w.cyl(pagoda, w.at(0, 13.6, 0), 0.15, 0.0, 2.6, Color("f5c518").darkened(dim), 5)
			w._scatter(pagoda, null, 22, 0.8, 12.0, 45.0, 0.8, 1.3, "bank", rng)
			var lantern: SurfaceTool = w.new_st()
			var lamp: SurfaceTool = w.new_st()
			w.cyl(lantern, w.at(0, 0, 0), 0.3, 0.2, 1.5, Color("9a9a9a").darkened(dim), 6)
			w.box(lantern, w.at(0, 1.6, 0), Vector3(0.9, 0.15, 0.9), Color("8a8a8a").darkened(dim))
			w.cyl(lantern, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 2.3, 0)), 0.8, 0.0, 0.5, Color("6a6a6a").darkened(dim), 4)
			w.box(lamp, w.at(0, 2.0, 0), Vector3(0.6, 0.6, 0.6), Color("ffd98a") if not voodoo else Color("39ff14"))
			w._scatter(lantern, lamp, 6, 0.7, 1.6, 2.4, 0.9, 1.2, "bank", rng)
			var bamboo: SurfaceTool = w.new_st()
			for k in 5:
				w.cyl(bamboo, Transform3D(Basis(Vector3.FORWARD, 0.06 * (k - 2)), Vector3(k * 0.5 - 1.0, 0, sin(k * 2.0) * 0.4)), 0.12, 0.1, 5.5 + k % 2, Color("6aa84a").darkened(dim), 5)
			w._scatter(bamboo, null, 3, 0.4, 2.0, 26.0, 0.8, 1.4, "bank", rng)
			# torii gates: red posts, two beams, the top one wider and tilted up at the ends
			var torii: SurfaceTool = w.new_st()
			var red := Color("d8342a").darkened(dim)
			for sx in [-1.0, 1.0]:
				w.cyl(torii, w.at(sx * hw, 0, 0), 0.55, 0.45, 9.5, red, 8)
				w.box(torii, Transform3D(Basis(Vector3.FORWARD, sx * 0.1), Vector3(sx * (hw + 1.2), 10.3, 0)), Vector3(3.4, 0.7, 1.3), Color("2a2a33").darkened(dim))
			w.box(torii, w.at(0, 8.0, 0), Vector3(hw * 2.0 + 1.6, 0.7, 0.8), red)
			w.box(torii, w.at(0, 9.8, 0), Vector3(hw * 2.0 + 3.6, 0.8, 1.1), red)
			w.box(torii, w.at(0, 10.3, 0), Vector3(hw * 2.0 + 1.0, 0.5, 1.3), Color("2a2a33").darkened(dim))
			w.box(torii, w.at(0, 8.9, 0), Vector3(1.0, 1.2, 0.5), red)
			w._gates(torii, null, _gate_samples(w, 5, 0.3))
		"rome":
			var column: SurfaceTool = w.new_st()
			w.box(column, w.at(0, 0.3, 0), Vector3(1.6, 0.6, 1.6), Color("ece4d2").darkened(dim))
			w.cyl(column, w.at(0, 0.6, 0), 0.55, 0.48, 6.4, Color("f6efe0").darkened(dim), 10)
			w.box(column, w.at(0, 7.2, 0), Vector3(1.5, 0.5, 1.5), Color("ece4d2").darkened(dim))
			w._scatter(column, null, 4, 0.6, 2.2, 5.0, 0.9, 1.2, "bank", rng)
			var ruin: SurfaceTool = w.new_st()   # three arches of an old aqueduct
			for k in 4:
				w.box(ruin, w.at(k * 4.6 - 6.9, 4.0, 0), Vector3(1.4, 8.0, 2.0), Color("d9c9a8").darkened(dim))
			w.box(ruin, w.at(0, 8.8, 0), Vector3(15.6, 1.6, 2.2), Color("cdbb96").darkened(dim))
			for k in 3:
				w.box(ruin, w.at(k * 4.6 - 4.6, 7.4, 0), Vector3(3.2, 1.2, 2.0), Color("d9c9a8").darkened(dim))
			w._scatter(ruin, null, 14, 0.75, 9.0, 50.0, 0.8, 1.6, "bank", rng)
			var cypress: SurfaceTool = w.new_st()
			w.cyl(cypress, w.at(0, 0, 0), 0.2, 0.2, 1.0, Color("5a4030").darkened(dim), 5)
			w.cyl(cypress, w.at(0, 0.8, 0), 0.95, 0.0, 7.5, Color("23583a").darkened(dim), 7)
			w._scatter(cypress, null, 2, 0.6, 3.0, 55.0, 0.8, 1.6, "bank", rng)
			var arena: SurfaceTool = w.new_st()   # a great round arena, far off
			w.cyl(arena, w.at(0, 0, 0), 22.0, 22.0, 13.0, Color("e2d2ae").darkened(dim), 20)
			w.cyl(arena, w.at(0, 13.0, 0), 22.6, 22.6, 1.0, Color("cdbb96").darkened(dim), 20)
			for k in 20:
				var b := Basis(Vector3.UP, (k + 0.5) * TAU / 20.0)
				for row in 2:
					w.box(arena, Transform3D(b, b * Vector3(0, 3.2 + row * 5.4, 21.8)), Vector3(3.6, 3.6, 0.4), Color("6a5a48").darkened(dim))
			w._scatter(arena, null, 60, 1.0, 55.0, 90.0, 1.0, 1.5, "floor", rng)
			var statue: SurfaceTool = w.new_st()
			w.box(statue, w.at(0, 1.0, 0), Vector3(1.6, 2.0, 1.6), Color("ece4d2").darkened(dim))
			w.cyl(statue, w.at(0, 2.0, 0), 0.5, 0.35, 2.2, Color("f6efe0").darkened(dim), 7)
			w.ball(statue, w.at(0, 4.6, 0), 0.42, Color("f6efe0").darkened(dim), 7, 4)
			w.box(statue, Transform3D(Basis(Vector3.FORWARD, 0.9), Vector3(0.7, 4.2, 0)), Vector3(0.22, 1.5, 0.22), Color("f6efe0").darkened(dim))
			w._scatter(statue, null, 11, 0.6, 2.4, 4.0, 0.9, 1.2, "bank", rng)
			# triumphal arches over the road
			var arch: SurfaceTool = w.new_st()
			frame(w, arch, hw, 9.0, Vector3(3.4, 0, 3.2), 3.6, Color("f1e8d4").darkened(dim), Color("e6dabf").darkened(dim))
			w.box(arch, w.at(0, 12.9, 0), Vector3(hw * 2.0 + 7.6, 0.6, 3.8), Color("cdbb96").darkened(dim))
			w.box(arch, w.at(0, 10.8, 1.8), Vector3(hw * 1.5, 1.6, 0.12), Color("b5322a").darkened(dim))
			for sx in [-1.0, 1.0]:
				w.cyl(arch, w.at(sx * (hw + 0.2), 0, 1.9), 0.4, 0.36, 9.0, Color("ffffff").darkened(dim), 8)
				w.box(arch, w.at(sx * (hw - 1.2), 8.2, 0), Vector3(2.4, 1.6, 3.0), Color("e6dabf").darkened(dim))
			w._gates(arch, null, _gate_samples(w, 4, 0.5))
		"tropical":
			var isle: SurfaceTool = w.new_st()
			w.ball(isle, Transform3D(Basis.from_scale(Vector3(1.0, 0.16, 1.0)), Vector3.ZERO), 7.0, Color("f2dfa6").darkened(dim), 10, 4)
			palm(w, isle, dim, 1.2, 0.5, 1.1)
			palm(w, isle, dim, -2.0, -1.4, 0.8)
			w.ball(isle, Transform3D(Basis.from_scale(Vector3(1.2, 0.7, 1.0)), Vector3(-1.0, 0.9, 2.4)), 0.9, Color("8a8a8a").darkened(dim), 6, 3)
			w._scatter(isle, null, 9, 0.6, 46.0, 120.0, 0.8, 2.2, "floor", rng)   # (since 2026-12-26 the road runs along a beach: the sea begins 34 m out)
			var hut: SurfaceTool = w.new_st()
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					w.cyl(hut, w.at(sx * 1.6, -1.0, sz * 1.6), 0.16, 0.16, 3.4, Color("6a4a2a").darkened(dim), 5)
			w.box(hut, w.at(0, 2.5, 0), Vector3(4.4, 0.2, 4.4), Color("9a7a4a").darkened(dim))
			w.box(hut, w.at(0, 3.6, 0), Vector3(3.6, 2.0, 3.6), Color("d9b87a").darkened(dim))
			w.cyl(hut, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 4.6, 0)), 3.6, 0.0, 2.6, Color("b58f4a").darkened(dim), 4)
			w._scatter(hut, null, 17, 0.6, 32.0, 42.0, 0.9, 1.3, "floor", rng)
			var rock: SurfaceTool = w.new_st()
			w.ball(rock, Transform3D(Basis.from_scale(Vector3(1.2, 1.5, 1.0)), Vector3(0, 0.6, 0)), 2.2, Color("6a7a7a").darkened(dim), 6, 4)
			w.ball(rock, Transform3D(Basis.from_scale(Vector3(1.0, 0.4, 1.0)), Vector3(0.3, 3.6, 0)), 1.6, Color("3fae52").darkened(dim), 6, 3)
			w._scatter(rock, null, 11, 0.5, 44.0, 130.0, 0.8, 3.0, "floor", rng)
			var boat: SurfaceTool = w.new_st()
			w.box(boat, w.at(0, 0.3, 0), Vector3(1.6, 0.7, 4.6), Color("f4f4f4").darkened(dim))
			w.box(boat, w.at(0, 0.75, 0), Vector3(1.7, 0.15, 4.7), Color("e23b2e").darkened(dim))
			w.cyl(boat, w.at(0, 0.6, 0.3), 0.08, 0.08, 5.0, Color("8a6a42").darkened(dim), 4)
			w.box(boat, Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.5, 3.4, 0.2)), Vector3(0.06, 3.6, 2.6), Color("fff6e0").darkened(dim))
			w._scatter(boat, null, 14, 0.6, 42.0, 90.0, 0.9, 1.5, "floor", rng)
			_beach(w, rng, dim)
			# a bamboo arch with a banner, now and then
			var arch2: SurfaceTool = w.new_st()
			frame(w, arch2, hw, 7.0, Vector3(0.6, 0, 0.6), 0.6, Color("c9a35a").darkened(dim), Color("c9a35a").darkened(dim))
			for k in 9:
				w.box(arch2, w.at((k - 4) * hw * 0.22, 6.2, 0), Vector3(hw * 0.2, 1.3, 0.08), [Color("ff5a5a"), Color("ffd23f"), Color("3ed6a0")][k % 3].darkened(dim))
			w._gates(arch2, null, _gate_samples(w, 4, 0.2))
		"mountain":
			var pine: SurfaceTool = w.new_st()
			w.cyl(pine, w.at(0, 0, 0), 0.3, 0.25, 1.6, Color("5a4030").darkened(dim), 6)
			for k in 3:
				w.cyl(pine, w.at(0, 1.2 + k * 1.5, 0), 2.0 - k * 0.5, 0.0, 2.4, Color("1f5a3a").lerp(Color("3f8a52"), 0.3 * k).darkened(dim), 7)
			var fir: SurfaceTool = w.new_st()
			if w.plant(fir, "PineTree_2", 8.0, dim, Color("2f7a48")):
				w._scatter(fir, null, 3, 0.8, 3.0, 26.0, 0.8, 1.6, "bank", rng)
				w._scatter(pine, null, 2, 0.65, 26.0, 62.0, 1.0, 2.4, "bank", rng)
			else:
				w._scatter(pine, null, 2, 0.8, 3.0, 60.0, 0.9, 2.2, "bank", rng)
			var boulder: SurfaceTool = w.new_st()
			if w.plant(boulder, "Rock_1", 1.8, dim):
				w.plant(boulder, "Rock_2", 1.1, dim, null, 1.4, 0.7, 1.0)
			else:
				w.ball(boulder, Transform3D(Basis.from_scale(Vector3(1.3, 0.9, 1.0)), Vector3(0, 0.5, 0)), 1.4, Color("8a8f96").darkened(dim), 6, 3)
				w.ball(boulder, Transform3D(Basis.from_scale(Vector3(0.9, 0.7, 1.0)), Vector3(1.2, 0.3, 0.6)), 0.9, Color("7a7f86").darkened(dim), 5, 3)
			w._scatter(boulder, null, 2, 0.5, 1.5, 36.0, 0.6, 2.4, "bank", rng)
			var peak: SurfaceTool = w.new_st()
			w.cyl(peak, w.at(0, -4, 0), 34.0, 0.0, 62.0, Color("6a7280").darkened(dim), 7)
			w.cyl(peak, w.at(0, 35.0, 0), 12.8, 0.0, 23.4, Color("f6f9ff").darkened(dim), 7)
			w.cyl(peak, w.at(16.0, -4, 9.0), 22.0, 0.0, 36.0, Color("5f6875").darkened(dim), 6)
			w._scatter(peak, null, 16, 0.85, 75.0, 170.0, 0.8, 1.7, "floor", rng)
			var cabin: SurfaceTool = w.new_st()
			w.box(cabin, w.at(0, 1.3, 0), Vector3(5.0, 2.6, 4.0), Color("8a5a36").darkened(dim))
			w.box(cabin, Transform3D(Basis(Vector3.FORWARD, 0.6), Vector3(-1.45, 3.4, 0)), Vector3(3.8, 0.3, 4.6), Color("b5322a").darkened(dim))
			w.box(cabin, Transform3D(Basis(Vector3.FORWARD, -0.6), Vector3(1.45, 3.4, 0)), Vector3(3.8, 0.3, 4.6), Color("b5322a").darkened(dim))
			w.box(cabin, w.at(1.4, 4.4, -1.0), Vector3(0.7, 1.8, 0.7), Color("6a6a6a").darkened(dim))
			w._scatter(cabin, null, 18, 0.7, 6.0, 26.0, 0.9, 1.3, "bank", rng)
			# a cable-car line crosses the road: two pylons, the rope, a cabin hanging
			var cable: SurfaceTool = w.new_st()
			for sx in [-1.0, 1.0]:
				w.cyl(cable, w.at(sx * (hw + 3.0), 0, 0), 0.5, 0.25, 15.0, Color("9aa3ad").darkened(dim), 4)
				w.box(cable, w.at(sx * (hw + 3.0), 15.0, 0), Vector3(2.4, 0.3, 0.5), Color("9aa3ad").darkened(dim))
			w.box(cable, w.at(0, 15.2, 0), Vector3(hw * 2.0 + 7.0, 0.1, 0.1), Color("2a2a33"))
			w.box(cable, w.at(hw * 0.3, 14.4, 0), Vector3(0.1, 1.5, 0.1), Color("2a2a33"))
			w.box(cable, w.at(hw * 0.3, 12.6, 0), Vector3(2.6, 2.2, 1.8), Color("e23b2e").darkened(dim))
			w.box(cable, w.at(hw * 0.3, 12.9, 0), Vector3(2.7, 0.8, 1.5), Color("bfe6ff").darkened(dim))
			w._gates(cable, null, _gate_samples(w, 3, 0.6))
		"france":
			var lavender: SurfaceTool = w.new_st()   # a field: six purple rows on green
			for k in 6:
				w.box(lavender, w.at(0, 0.35, k * 1.5 - 3.75), Vector3(11.0, 0.7, 0.8), Color("8a5fd0" if k % 2 == 0 else "9a72e0").darkened(dim))
			w._scatter(lavender, null, 3, 0.7, 7.0, 60.0, 0.9, 1.6, "bank", rng)
			var poplar: SurfaceTool = w.new_st()
			w.cyl(poplar, w.at(0, 0, 0), 0.22, 0.2, 1.6, Color("5a4030").darkened(dim), 5)
			w.ball(poplar, Transform3D(Basis.from_scale(Vector3(1.0, 3.4, 1.0)), Vector3(0, 5.0, 0)), 1.2, Color("4f9a3f").darkened(dim), 7, 5)
			w._scatter(poplar, null, 3, 0.75, 2.0, 3.2, 0.9, 1.3, "bank", rng)
			var house: SurfaceTool = w.new_st()
			w.box(house, w.at(0, 2.0, 0), Vector3(6.0, 4.0, 5.0), Color("f6ecd6").darkened(dim))
			w.box(house, Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(0, 5.0, -1.5)), Vector3(6.6, 0.3, 4.2), Color("c96a3a").darkened(dim))
			w.box(house, Transform3D(Basis(Vector3.RIGHT, -0.62), Vector3(0, 5.0, 1.5)), Vector3(6.6, 0.3, 4.2), Color("c96a3a").darkened(dim))
			for sx in [-1.0, 1.0]:
				w.box(house, w.at(sx * 1.7, 2.4, 2.53), Vector3(1.1, 1.5, 0.08), Color("3a7ab5").darkened(dim))
				w.box(house, w.at(sx * 1.7, 1.5, 2.6), Vector3(1.3, 0.3, 0.3), Color("e2507a").darkened(dim))
			w.box(house, w.at(0, 1.1, 2.53), Vector3(1.1, 2.2, 0.08), Color("3a7ab5").darkened(dim))
			w._scatter(house, null, 10, 0.7, 6.0, 34.0, 0.8, 1.3, "bank", rng)
			var mill: SurfaceTool = w.new_st()
			w.cyl(mill, w.at(0, 0, 0), 2.4, 1.6, 8.0, Color("f1e8d4").darkened(dim), 8)
			w.cyl(mill, w.at(0, 8.0, 0), 1.9, 0.0, 2.2, Color("7a4a3a").darkened(dim), 8)
			for k in 4:
				var b := Basis(Vector3.BACK, k * PI / 2.0 + 0.4)
				w.box(mill, Transform3D(b, Vector3(0, 7.2, 1.9) + b * Vector3(0, 2.8, 0)), Vector3(1.1, 5.0, 0.1), Color("fff6e0").darkened(dim))
			w._scatter(mill, null, 30, 0.8, 12.0, 40.0, 0.9, 1.3, "bank", rng)
			var iron: SurfaceTool = w.new_st()   # a tall lattice tower on the skyline
			var steel := Color("5a4a42").darkened(dim)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					w.box(iron, Transform3D(Basis(Vector3.FORWARD, sx * 0.32) * Basis(Vector3.RIGHT, -sz * 0.32), Vector3(sx * 6.5, 7.5, sz * 6.5)), Vector3(1.6, 17.0, 1.6), steel)
			w.box(iron, w.at(0, 15.0, 0), Vector3(10.0, 1.2, 10.0), steel)
			w.cyl(iron, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 15.6, 0)), 5.6, 2.4, 16.0, steel, 4)
			w.box(iron, w.at(0, 31.8, 0), Vector3(5.0, 0.9, 5.0), steel)
			w.cyl(iron, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 32.2, 0)), 2.2, 0.3, 24.0, steel, 4)
			w.cyl(iron, w.at(0, 56.0, 0), 0.2, 0.0, 6.0, steel, 4)
			w._scatter(iron, null, 90, 1.0, 60.0, 110.0, 1.0, 1.3, "floor", rng)
			var posy: SurfaceTool = w.new_st()
			if w.plant(posy, "Flowers", 0.7, dim, Color("9cc264")):
				w.plant(posy, "Wheat", 1.0, dim, null, 1.1, 0.5, 1.0)
				w._scatter(posy, null, 2, 0.5, 0.9, 10.0, 0.8, 1.5, "bank", rng)
			var bale: SurfaceTool = w.new_st()
			w.cyl(bale, Transform3D(Basis(Vector3.FORWARD, PI / 2.0), Vector3(0.7, 0.9, 0)), 0.9, 0.9, 1.4, Color("e6c85a").darkened(dim), 9)
			w._scatter(bale, null, 4, 0.4, 2.0, 22.0, 0.9, 1.3, "bank", rng)
			# bunting across the road between two striped poles
			var bunting: SurfaceTool = w.new_st()
			frame(w, bunting, hw, 7.5, Vector3(0.45, 0, 0.45), 0.12, Color("f4f4f4").darkened(dim), Color("2a2a33"))
			for k in 13:
				w.cyl(bunting, Transform3D(Basis(Vector3.RIGHT, PI), Vector3((k - 6) * hw * 0.15, 7.5, 0)), 0.7, 0.0, 1.3, [Color("2a5fd0"), Color("f4f4f4"), Color("e23b2e")][k % 3].darkened(dim), 3)
			w._gates(bunting, null, _gate_samples(w, 6, 0.4))
		"newyork":
			# two kinds of tower: separate windows that mirror the sky, a few lit, ledges, a street floor with doors
			# (before 2026-12-26: glowing stripes round a grey block, which glared by day)
			w.whole = true
			for kind in 2:
				var tower: SurfaceTool = w.new_st()
				var glass: SurfaceTool = w.new_st()
				var wall: Color = [Color("8f8a86"), Color("6f7f94")][kind].darkened(dim)
				w.box(tower, w.at(0, 9, 0), Vector3(11, 18, 11), wall)
				w.box(tower, w.at(0, 1.6, 0), Vector3(11.5, 3.2, 11.5), wall.darkened(0.35))
				for ly in [3.3, 10.6, 18.0]:
					w.box(tower, w.at(0, ly, 0), Vector3(11.8, 0.4, 11.8), wall.lightened(0.18))
				w.box(tower, w.at(0, 19.7, 0), Vector3(8, 3, 8), wall.darkened(0.1))
				w.box(tower, w.at(0, 21.3, 0), Vector3(8.6, 0.4, 8.6), wall.lightened(0.18))
				if kind == 0:
					w.cyl(tower, w.at(0, 21.4, 0), 0.4, 0.0, 7.0, Color("c9ced6").darkened(dim), 4)
				else:
					w.box(tower, w.at(-1.6, 22.2, 1.0), Vector3(2.6, 1.5, 2.2), Color("5a5e6a").darkened(dim))
					w.cyl(tower, w.at(2.0, 21.4, -1.2), 1.1, 1.1, 2.0, Color("7a5a3a").darkened(dim), 8)
				for face in 4:
					var b := Basis(Vector3.UP, face * PI / 2.0)
					w.box(tower, Transform3D(b, b * Vector3(0, 1.3, 5.8)), Vector3(2.0, 2.5, 0.12), Color("2b3240").darkened(dim))
					w.box(tower, Transform3D(b, b * Vector3(0, 2.8, 6.3)), Vector3(3.4, 0.2, 1.2), Color("b5322a").darkened(dim))
					for fl in 6:
						for k in 4:
							var lamp := (fl * 7 + k * 5 + face * 3) % 11 == 0
							var sky := Color("4f7ba6").lerp(Color("a9cdec"), fl / 7.0 + 0.12 * ((k + fl) % 2)).darkened(dim)
							_pane(w, glass if voodoo else tower, b, Vector3(k * 2.4 - 3.6, 4.7 + fl * 2.3 + (0.35 if fl >= 3 else 0.0), 5.54), Vector2(1.5 if kind == 0 else 2.0, 1.55), Color("39ff14") if voodoo else (Color("ffdf9a") if lamp else sky))
				w._scatter(tower, glass if voodoo else null, 8, 0.85, 14.0, 95.0, 1.0, 2.0, "floor", rng, true)
			# lower brick blocks: framed windows on every side, a cornice, a fire escape, a water tank on the roof
			for kind in 2:
				var brick: SurfaceTool = w.new_st()
				var red: Color = [Color("a5553a"), Color("8a6248")][kind].darkened(dim)
				w.box(brick, w.at(0, 5, 0), Vector3(9, 10, 9), red)
				w.box(brick, w.at(0, 10.1, 0), Vector3(9.7, 0.5, 9.7), red.lightened(0.25))
				w.box(brick, w.at(0, 0.6, 0), Vector3(9.3, 1.2, 9.3), red.darkened(0.35))
				for face in 4:
					var b := Basis(Vector3.UP, face * PI / 2.0)
					for fl in 3:
						for k in 3:
							var at_ := Vector3(k * 2.6 - 2.6, 2.5 + fl * 2.8, 4.53)
							_pane(w, brick, b, at_, Vector2(1.7, 2.0), Color("e6dcc8").darkened(dim))
							_pane(w, brick, b, at_ + Vector3(0, 0, 0.03), Vector2(1.3, 1.6), (Color("ffdf9a") if (fl + k * 2 + face) % 5 == 0 else Color("3d5a80")).darkened(dim))
							_pane(w, brick, b, at_ + Vector3(0, 0, 0.05), Vector2(1.3, 0.1), Color("e6dcc8").darkened(dim))
				var iron := Color("23262e").darkened(dim)
				for fl in 2:
					w.box(brick, w.at(0, 4.0 + fl * 2.8, 5.0), Vector3(7.0, 0.1, 1.0), iron)
					w.box(brick, w.at(0, 4.9 + fl * 2.8, 5.45), Vector3(7.0, 0.08, 0.08), iron)
					for k in 5:
						w.box(brick, w.at(-3.4 + k * 1.7, 4.45 + fl * 2.8, 5.45), Vector3(0.07, 0.9, 0.07), iron)
				w.box(brick, Transform3D(Basis(Vector3.BACK, 0.75), Vector3(0.6, 5.4, 5.2)), Vector3(0.6, 3.8, 0.08), iron)
				for sx in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						w.cyl(brick, w.at(2.0 + sx * 0.9, 10, sz * 0.9), 0.1, 0.1, 2.0, Color("3a2a22"), 4)
				w.cyl(brick, w.at(2.0, 12.0, 0), 1.5, 1.5, 2.4, Color("7a5a3a").darkened(dim), 8)
				w.cyl(brick, w.at(2.0, 14.4, 0), 1.6, 0.0, 1.0, Color("5a4030").darkened(dim), 8)
				w._scatter(brick, null, 13, 0.7, 12.0, 60.0, 0.9, 1.4, "floor", rng)
			w.whole = false
			var board: SurfaceTool = w.new_st()
			var ad: SurfaceTool = w.new_st()
			for sx in [-1.0, 1.0]:
				w.cyl(board, w.at(sx * 2.4, 0, 0), 0.22, 0.22, 16.0, Color("3a3d4d"), 5)
			w.box(board, w.at(0, 19.0, 0), Vector3(8.4, 6.4, 0.4), Color("2a2d3a"))
			w.box(ad, w.at(0, 19.0, 0.23), Vector3(7.8, 5.8, 0.05), Color("ffd23f") if not voodoo else Color("5a1a8a"))
			w.box(ad, w.at(0, 19.0, 0.27), Vector3(5.0, 1.2, 0.05), Color("e23b2e") if not voodoo else Color("39ff14"))
			w._scatter(board, ad, 13, 0.7, 2.5, 6.0, 1.0, 1.2, "floor", rng)
			# a bridge tower stands over the road: two stone legs, two pointed openings, cables
			var bridge: SurfaceTool = w.new_st()
			var stone := Color("b59a82").darkened(dim)
			frame(w, bridge, hw, 17.0, Vector3(3.2, 0, 3.0), 3.0, stone, stone)
			w.box(bridge, w.at(0, 8.0, 0), Vector3(1.6, 17.0, 3.0), stone)
			for sx in [-1.0, 1.0]:
				w.cyl(bridge, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(sx * hw * 0.52, 13.5, 0)), hw * 0.62, 0.0, 3.6, stone, 4)
				for k in 4:
					w.box(bridge, Transform3D(Basis(Vector3.RIGHT, 0.55 + k * 0.12), Vector3(sx * (hw + 1.6), 11.0, -8.0 - k * 2.0)), Vector3(0.14, 0.14, 22.0 + k * 4.0), Color("3a3d4d"))
			w._gates(bridge, null, _gate_samples(w, 2, 0.25), -11.0)
		"egypt":
			var pyramid: SurfaceTool = w.new_st()
			w.cyl(pyramid, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, -1, 0)), 34.0, 0.0, 42.0, Color("e6c57a").darkened(dim), 4)
			w.cyl(pyramid, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 35.0, 0)), 4.9, 0.0, 6.1, Color("fff0b0").darkened(dim), 4)
			w._scatter(pyramid, null, 22, 0.85, 60.0, 150.0, 0.7, 1.6, "floor", rng)
			var obelisk: SurfaceTool = w.new_st()
			var tip: SurfaceTool = w.new_st()
			w.box(obelisk, w.at(0, 0.5, 0), Vector3(2.2, 1.0, 2.2), Color("d9b87a").darkened(dim))
			w.cyl(obelisk, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 1.0, 0)), 1.0, 0.65, 11.0, Color("e8cf9a").darkened(dim), 4)
			w.cyl(tip, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 12.0, 0)), 0.65, 0.0, 1.3, Color("ffd23f") if not voodoo else Color("39ff14"), 4)
			w._scatter(obelisk, tip, 9, 0.7, 2.4, 6.0, 0.9, 1.3, "bank", rng)
			var tree: SurfaceTool = w.new_st()
			palm(w, tree, dim)
			w._scatter(tree, null, 3, 0.5, 2.5, 40.0, 0.8, 1.4, "bank", rng)
			var cactus2: SurfaceTool = w.new_st()
			if w.plant(cactus2, "Cactus_2", 2.4, dim, Color("5f9a4a")):
				w.plant(cactus2, "Rock_1", 0.9, dim, null, -1.2, 0.6, 1.0)
				w._scatter(cactus2, null, 4, 0.45, 1.4, 24.0, 0.7, 1.6, "bank", rng)
			var guard: SurfaceTool = w.new_st()   # a seated stone guardian with a striped headcloth
			w.box(guard, w.at(0, 1.0, 0), Vector3(3.0, 2.0, 4.6), Color("d9b87a").darkened(dim))
			w.box(guard, w.at(0, 3.2, 0.9), Vector3(2.2, 2.6, 1.8), Color("e0c48a").darkened(dim))
			w.box(guard, w.at(0, 2.3, -1.4), Vector3(2.0, 0.7, 2.0), Color("e0c48a").darkened(dim))
			w.ball(guard, w.at(0, 5.3, 0.8), 0.85, Color("e8cf9a").darkened(dim), 7, 4)
			w.box(guard, w.at(0, 5.4, 1.1), Vector3(2.2, 1.9, 0.6), Color("2a6ab5").darkened(dim))
			w.box(guard, w.at(0, 6.3, 0.9), Vector3(1.9, 0.5, 1.2), Color("f5c518").darkened(dim))
			w._scatter(guard, null, 15, 0.6, 4.0, 10.0, 0.9, 1.4, "bank", rng)
			var pillar: SurfaceTool = w.new_st()
			w.cyl(pillar, w.at(0, 0, 0), 0.8, 0.7, 7.0, Color("e8cf9a").darkened(dim), 9)
			w.cyl(pillar, w.at(0, 7.0, 0), 0.7, 1.3, 1.2, Color("3a9a6a").darkened(dim), 9)
			w.box(pillar, w.at(0, 8.5, 0), Vector3(2.4, 0.6, 2.4), Color("d9b87a").darkened(dim))
			for k in 3:
				w.cyl(pillar, w.at(0, 1.6 + k * 1.8, 0), 0.82, 0.82, 0.3, [Color("b5322a"), Color("2a6ab5"), Color("f5c518")][k].darkened(dim), 9)
			w._scatter(pillar, null, 5, 0.5, 2.2, 5.0, 0.9, 1.2, "bank", rng)
			# temple gateways: two sloping towers and a lintel with a winged sun
			var pylon: SurfaceTool = w.new_st()
			var sun: SurfaceTool = w.new_st()
			for sx in [-1.0, 1.0]:
				w.cyl(pylon, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(sx * (hw + 3.6), 0, 0)), 5.6, 4.2, 13.0, Color("e6cc94").darkened(dim), 4)
				w.box(pylon, w.at(sx * (hw + 3.6), 13.3, 0), Vector3(6.6, 0.7, 6.6), Color("d9b87a").darkened(dim))
			w.box(pylon, w.at(0, 9.4, 0), Vector3(hw * 2.0 + 1.0, 2.2, 3.0), Color("e0c48a").darkened(dim))
			w.box(pylon, w.at(0, 9.4, 1.55), Vector3(hw * 1.5, 0.5, 0.1), Color("2a6ab5").darkened(dim))
			w.ball(sun, w.at(0, 9.6, 1.6), 0.9, Color("ffb02e") if not voodoo else Color("39ff14"), 8, 4)
			w._gates(pylon, sun, _gate_samples(w, 3, 0.55))
		# ----- the Viral Lap's stretches -----
		"v_factory":   # Last Shift: the factory from outside, at night
			var shed: SurfaceTool = w.new_st()
			var lit_win: SurfaceTool = w.new_st()
			w.box(shed, w.at(0, 4, 0), Vector3(20, 8, 12), Color("4a4e58"))
			for k in 4:   # the saw-tooth roof
				w.box(shed, Transform3D(Basis(Vector3.FORWARD, 0.5), Vector3(k * 5.0 - 7.9, 8.9, 0)), Vector3(5.4, 0.3, 12.0), Color("3a3d46"))
				w.box(shed, w.at(k * 5.0 - 5.6, 9.0, 0), Vector3(0.3, 2.4, 12.0), Color("5a5e68"))
			for k in 5:
				w.box(lit_win, w.at(k * 3.6 - 7.2, 5.4, 6.03), Vector3(2.2, 1.3, 0.05), Color("ffcf6a") if k != 2 else Color("3a2f1a"))
			w.box(lit_win, w.at(0, 1.6, 6.03), Vector3(3.0, 3.2, 0.05), Color("ff8a3a"))
			w._scatter(shed, lit_win, 26, 0.9, 10.0, 28.0, 0.9, 1.3, "bank", rng, false, i0, i1)
			var stack: SurfaceTool = w.new_st()
			var beacon: SurfaceTool = w.new_st()
			w.cyl(stack, w.at(0, 0, 0), 1.8, 1.2, 26.0, Color("6a5a52"), 8)
			for k in 2:
				w.cyl(stack, w.at(0, 16.0 + k * 5.0, 0), 1.5, 1.5, 1.0, Color("d9d9de"), 8)
			w.ball(beacon, w.at(0, 26.4, 0), 0.6, Color("ff3a2a"), 6, 3)
			w._scatter(stack, beacon, 14, 0.8, 22.0, 70.0, 0.8, 1.4, "floor", rng, false, i0, i1)
			var post: SurfaceTool = w.new_st()
			var bulb: SurfaceTool = w.new_st()
			w.cyl(post, w.at(0, 0, 0), 0.14, 0.1, 6.5, Color("3a3d46"), 5)
			w.box(post, w.at(0, 6.5, -0.6), Vector3(0.14, 0.14, 1.4), Color("3a3d46"))
			w.box(bulb, w.at(0, 6.35, -1.1), Vector3(0.5, 0.16, 0.7), Color("ffb85a"))
			w._scatter(post, bulb, 6, 1.0, 1.5, 1.6, 1.0, 1.0, "bank", rng, false, i0, i1)
			var crate: SurfaceTool = w.new_st()
			w.box(crate, w.at(0, 0.8, 0), Vector3(1.6, 1.6, 1.6), Color("8a6a42"))
			w.box(crate, w.at(1.5, 0.6, 0.6), Vector3(1.2, 1.2, 1.2), Color("7a5a36"))
			w.cyl(crate, w.at(-1.6, 0, 0.4), 0.55, 0.55, 1.5, Color("b5322a"), 8)
			w._scatter(crate, null, 4, 0.5, 2.0, 9.0, 0.9, 1.3, "bank", rng, false, i0, i1)
		"v_ink":   # Ink Ninja: a brush-painted forest, black on paper, one red
			var ink := Color("15141a")
			var tree: SurfaceTool = w.new_st()
			w.cyl(tree, Transform3D(Basis(Vector3.FORWARD, 0.12), Vector3.ZERO), 0.4, 0.2, 5.5, ink, 5)
			w.cyl(tree, Transform3D(Basis(Vector3.FORWARD, -0.9), Vector3(-0.4, 3.2, 0)), 0.18, 0.08, 2.6, ink, 4)
			w.ball(tree, Transform3D(Basis.from_scale(Vector3(1.6, 0.6, 1.3)), Vector3(-0.8, 6.0, 0)), 1.6, ink.lightened(0.08), 6, 3)
			w.ball(tree, Transform3D(Basis.from_scale(Vector3(1.3, 0.5, 1.1)), Vector3(1.9, 4.6, 0.3)), 1.3, ink.lightened(0.14), 6, 3)
			w._scatter(tree, null, 2, 0.8, 3.0, 50.0, 0.9, 2.4, "bank", rng, false, i0, i1)
			var reed: SurfaceTool = w.new_st()
			for k in 6:
				w.cyl(reed, Transform3D(Basis(Vector3.FORWARD, 0.1 * (k - 2.5)), Vector3(k * 0.35 - 0.9, 0, cos(k * 1.7) * 0.4)), 0.07, 0.03, 3.0 + (k % 3) * 0.8, ink, 4)
			w._scatter(reed, null, 2, 0.5, 1.5, 22.0, 0.8, 1.5, "bank", rng, false, i0, i1)
			var crag: SurfaceTool = w.new_st()
			w.cyl(crag, w.at(0, -2, 0), 9.0, 1.5, 34.0, Color("4a4852"), 5)
			w.cyl(crag, w.at(7.0, -2, 3.0), 6.0, 1.0, 20.0, Color("6a6872"), 5)
			w._scatter(crag, null, 9, 0.8, 45.0, 120.0, 0.8, 1.8, "floor", rng, false, i0, i1)
			var lantern: SurfaceTool = w.new_st()
			var glow: SurfaceTool = w.new_st()
			w.cyl(lantern, w.at(0, 0, 0), 0.1, 0.1, 3.4, ink, 4)
			w.box(lantern, w.at(0.5, 3.4, 0), Vector3(1.2, 0.1, 0.1), ink)
			w.cyl(glow, w.at(0.95, 2.3, 0), 0.34, 0.34, 0.9, Color("e23b2e"), 7)
			w._scatter(lantern, glow, 5, 0.9, 1.5, 1.8, 1.0, 1.1, "bank", rng, false, i0, i1)
			var gate: SurfaceTool = w.new_st()
			var gred: SurfaceTool = w.new_st()
			for sx in [-1.0, 1.0]:
				w.cyl(gred, w.at(sx * hw, 0, 0), 0.5, 0.42, 9.0, Color("d8342a"), 7)
			w.box(gred, w.at(0, 7.7, 0), Vector3(hw * 2.0 + 1.4, 0.6, 0.7), Color("d8342a"))
			w.box(gate, w.at(0, 9.5, 0), Vector3(hw * 2.0 + 4.0, 0.9, 1.2), ink)
			w._gates(gate, gred, _gate_samples(w, 2, 0.6, i0, i1))
		"v_neon":   # Ball Run: a city of light, hoops of neon over the track
			var tower: SurfaceTool = w.new_st()
			var lights: SurfaceTool = w.new_st()
			w.box(tower, w.at(0, 6, 0), Vector3(9, 12, 9), Color("14172b"))
			for fl in 5:
				for face in 4:
					var b := Basis(Vector3.UP, face * PI / 2.0)
					w.box(lights, Transform3D(b, b * Vector3(0, 1.6 + fl * 2.2, 4.53)), Vector3(7.4, 0.5, 0.05), [Color("29d9ff"), Color("ff3fa4"), Color("ffd23f"), Color("7dff6b")][(fl + face) % 4])
			for e in 4:
				var b2 := Basis(Vector3.UP, e * PI / 2.0)
				w.box(lights, Transform3D(b2, b2 * Vector3(4.5, 6, 4.5)), Vector3(0.14, 12, 0.14), Color("29d9ff"))
			w._scatter(tower, lights, 3, 0.85, 15.0, 85.0, 1.0, 2.2, "floor", rng, true, i0, i1)
			var orb: SurfaceTool = w.new_st()
			w.ball(orb, w.at(0, 1.3, 0), 1.3, Color("ff3fa4"), 10, 6)
			w.ball(orb, w.at(2.4, 0.8, 1.0), 0.8, Color("29d9ff"), 8, 5)
			w._scatter(null, orb, 5, 0.6, 2.0, 12.0, 0.8, 1.6, "bank", rng, false, i0, i1)
			var hoop: SurfaceTool = w.new_st()
			for k in 20:
				var a0 := k * PI / 19.0
				var p := Vector3(cos(a0) * (hw + 0.8), sin(a0) * (hw + 0.8) * 0.8, 0)
				w.box(hoop, Transform3D(Basis(Vector3.BACK, a0 + PI / 2.0), p), Vector3((hw + 0.8) * 0.19, 0.5, 0.5), Color("29d9ff") if k % 2 == 0 else Color("ff3fa4"))
			w._gates(null, hoop, _gate_samples(w, 4, 0.5, i0, i1))
		"v_island":   # Beached: the castaway's island
			var tree: SurfaceTool = w.new_st()
			palm(w, tree, dim, 0, 0, 1.2)
			w._scatter(tree, null, 2, 0.6, 2.5, 46.0, 0.8, 1.5, "bank", rng, false, i0, i1)
			var camp: SurfaceTool = w.new_st()
			var fire: SurfaceTool = w.new_st()
			# a lean-to of sticks and leaves, a camp fire, a message in the sand
			for k in 4:
				w.box(camp, Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(k * 0.9 - 1.35, 1.2, 0)), Vector3(0.14, 3.4, 0.14), Color("6a4a2a").darkened(dim))
			w.box(camp, Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, 1.3, 0.1)), Vector3(3.6, 3.0, 0.1), Color("3f9a4a").darkened(dim))
			for k in 6:
				var b := Basis(Vector3.UP, k * TAU / 6.0)
				w.ball(camp, Transform3D(Basis.IDENTITY, b * Vector3(0.7, 0.15, 0) + Vector3(0, 0, -3.0)), 0.25, Color("7a7a7a").darkened(dim), 5, 3)
			w.cyl(fire, w.at(0, 0.1, -3.0), 0.45, 0.0, 1.3, Color("ff9a2e"), 5)
			w.cyl(fire, w.at(0.1, 0.1, -3.0), 0.25, 0.0, 0.8, Color("ffe14a"), 4)
			w._scatter(camp, fire, 12, 0.7, 3.0, 12.0, 1.0, 1.3, "bank", rng, false, i0, i1)
			var raft: SurfaceTool = w.new_st()
			for k in 5:
				w.cyl(raft, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(k * 0.6 - 1.2, 0.35, -2.0)), 0.3, 0.3, 4.0, Color("8a6a42").darkened(dim), 6)
			w.cyl(raft, w.at(0, 0.5, 0), 0.08, 0.08, 4.0, Color("6a4a2a").darkened(dim), 4)
			w.box(raft, w.at(0.9, 3.2, 0), Vector3(1.7, 2.0, 0.06), Color("f4ead0").darkened(dim))
			w._scatter(raft, null, 10, 0.6, 5.0, 26.0, 0.9, 1.3, "bank", rng, false, i0, i1)
			var crab: SurfaceTool = w.new_st()
			w.ball(crab, Transform3D(Basis.from_scale(Vector3(1.3, 0.6, 1.0)), Vector3(0, 0.5, 0)), 0.6, Color("e2502a").darkened(dim), 6, 3)
			for sx in [-1.0, 1.0]:
				w.ball(crab, w.at(sx * 0.9, 0.8, 0.5), 0.28, Color("e2502a").darkened(dim), 5, 3)
			w._scatter(crab, null, 3, 0.4, 1.5, 7.0, 0.8, 1.6, "bank", rng, false, i0, i1)
		"v_chess":   # Chess: giant pieces on the lawn, ivory on one side of the road, ebony on the other
			for side in 2:
				var c := Color("f3ead6") if side == 0 else Color("23232b")
				var pawn: SurfaceTool = w.new_st()
				w.cyl(pawn, w.at(0, 0, 0), 1.5, 1.3, 0.6, c, 12)
				w.cyl(pawn, w.at(0, 0.6, 0), 1.0, 0.45, 2.6, c, 12)
				w.cyl(pawn, w.at(0, 3.1, 0), 0.8, 0.8, 0.25, c, 12)
				w.ball(pawn, w.at(0, 4.0, 0), 0.85, c, 10, 6)
				w._scatter(pawn, null, 3, 0.75, 2.5, 20.0, 0.9, 1.6, "bank", rng, false, i0, i1)
				var rook: SurfaceTool = w.new_st()
				w.cyl(rook, w.at(0, 0, 0), 2.0, 1.8, 0.8, c, 12)
				w.cyl(rook, w.at(0, 0.8, 0), 1.4, 1.2, 5.0, c, 12)
				w.cyl(rook, w.at(0, 5.8, 0), 1.7, 1.7, 1.0, c, 12)
				for k in 6:
					var b := Basis(Vector3.UP, k * TAU / 6.0)
					w.box(rook, Transform3D(b, b * Vector3(0, 7.2, 1.35)), Vector3(0.9, 0.9, 0.7), c)
				w._scatter(rook, null, 12, 0.8, 9.0, 40.0, 1.0, 1.8, "bank", rng, false, i0, i1)
				var king: SurfaceTool = w.new_st()
				w.cyl(king, w.at(0, 0, 0), 2.2, 2.0, 0.9, c, 12)
				w.cyl(king, w.at(0, 0.9, 0), 1.5, 0.7, 7.0, c, 12)
				w.cyl(king, w.at(0, 7.9, 0), 0.9, 1.5, 1.6, c, 12)
				w.box(king, w.at(0, 10.6, 0), Vector3(0.45, 2.2, 0.45), c)
				w.box(king, w.at(0, 10.9, 0), Vector3(1.5, 0.45, 0.45), c)
				w._scatter(king, null, 20, 0.8, 14.0, 50.0, 1.0, 1.7, "bank", rng, false, i0, i1)
			var tile: SurfaceTool = w.new_st()   # squares of a board laid in the grass
			for k in 16:
				if (k / 4 + k % 4) % 2 == 0:
					w.box(tile, w.at((k % 4) * 3.0 - 4.5, 0.06, (k / 4) * 3.0 - 4.5), Vector3(3.0, 0.12, 3.0), Color("f3ead6"))
			w._scatter(tile, null, 6, 0.6, 9.0, 30.0, 1.0, 1.0, "bank", rng, false, i0, i1)
		"v_pond":   # Evolution: life in a drop of water
			var cell: SurfaceTool = w.new_st()
			w.ball(cell, w.at(0, 2.6, 0), 2.6, Color("3fe0c0"), 10, 6)
			w.ball(cell, w.at(0.7, 3.0, 0.9), 1.0, Color("0f7a8a"), 8, 5)
			for k in 8:
				var b := Basis(Vector3.UP, k * TAU / 8.0) * Basis(Vector3.RIGHT, 1.1)
				w.cyl(cell, Transform3D(b, Vector3(0, 2.6, 0) + b * Vector3(0, 2.4, 0)), 0.14, 0.02, 1.6, Color("9affea"), 4)
			w._scatter(null, cell, 3, 0.6, 3.0, 40.0, 0.6, 2.2, "air", rng, false, i0, i1)
			var germ: SurfaceTool = w.new_st()
			w.ball(germ, Transform3D(Basis.from_scale(Vector3(0.7, 0.7, 2.0)), Vector3(0, 1.2, 0)), 0.9, Color("ff7ad0"), 8, 5)
			w.cyl(germ, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.2, 1.6)), 0.08, 0.02, 2.6, Color("ffc2ea"), 4)
			w._scatter(null, germ, 3, 0.5, 2.0, 30.0, 0.6, 1.8, "air", rng, false, i0, i1)
			var weed: SurfaceTool = w.new_st()
			for k in 5:
				var lean := Basis(Vector3.FORWARD, 0.18 * (k - 2)) * Basis(Vector3.RIGHT, 0.1 * sin(k * 3.0))
				w.cyl(weed, Transform3D(lean, Vector3(k * 0.5 - 1.0, 0, 0)), 0.3, 0.05, 9.0 + (k % 2) * 3.0, Color("1f9a5a" if k % 2 == 0 else "2fb56a"), 5)
			w._scatter(weed, null, 2, 0.7, 2.0, 55.0, 0.8, 2.0, "bank", rng, false, i0, i1)
			var bubble: SurfaceTool = w.new_st()
			for k in 5:
				w.ball(bubble, w.at(sin(k * 2.4) * 1.5, 1.0 + k * 2.2, cos(k * 1.9) * 1.5), 0.3 + 0.12 * k, Color("c9fff4"), 6, 4)
			w._scatter(null, bubble, 4, 0.5, 1.5, 24.0, 0.8, 1.6, "bank", rng, false, i0, i1)
		"v_wolf":   # Stonewater: the valley as autumn turns to winter
			var pine: SurfaceTool = w.new_st()
			w.cyl(pine, w.at(0, 0, 0), 0.3, 0.25, 1.6, Color("5a4030").darkened(dim), 6)
			for k in 3:
				w.cyl(pine, w.at(0, 1.2 + k * 1.5, 0), 2.0 - k * 0.5, 0.0, 2.4, Color("2a5a3a").lerp(Color.WHITE, 0.12 + 0.22 * k).darkened(dim), 7)
			var fir2: SurfaceTool = w.new_st()
			if w.plant(fir2, "PineTree_Snow_2", 7.5, dim, Color("2a5a3a")):
				w._scatter(fir2, null, 3, 0.6, 3.0, 26.0, 0.8, 1.6, "bank", rng, false, i0, i1)
				w._scatter(pine, null, 2, 0.5, 26.0, 58.0, 1.0, 2.4, "bank", rng, false, i0, i1)
			else:
				w._scatter(pine, null, 2, 0.6, 3.0, 55.0, 0.9, 2.2, "bank", rng, false, i0, i1)
			var birch: SurfaceTool = w.new_st()
			if not w.plant(birch, "BirchTree_1", 6.5, dim, Color("e89a2a")):
				w.cyl(birch, w.at(0, 0, 0), 0.2, 0.14, 4.6, Color("efe9dc").darkened(dim), 6)
				w.ball(birch, w.at(0, 5.4, 0), 1.6, Color("e89a2a").darkened(dim), 7, 4)
				w.ball(birch, w.at(0.9, 4.6, 0.4), 1.1, Color("d9642a").darkened(dim), 6, 4)
			w._scatter(birch, null, 2, 0.55, 2.5, 40.0, 0.9, 1.7, "bank", rng, false, i0, i1)
			var stones: SurfaceTool = w.new_st()   # a ring of standing stones
			for k in 7:
				var b := Basis(Vector3.UP, k * TAU / 7.0)
				w.box(stones, Transform3D(b * Basis(Vector3.RIGHT, 0.08 * sin(k * 5.0)), b * Vector3(0, 1.8, 4.5)), Vector3(1.4, 3.6 + (k % 3) * 0.7, 0.9), Color("8a8f96").darkened(dim))
			w._scatter(stones, null, 22, 0.9, 10.0, 26.0, 1.0, 1.4, "bank", rng, false, i0, i1)
			var wolf: SurfaceTool = w.new_st()   # a grey wolf on a rock, head up
			w.ball(wolf, Transform3D(Basis.from_scale(Vector3(1.4, 0.8, 1.2)), Vector3(0, 0.7, 0)), 1.6, Color("7a7f86").darkened(dim), 6, 3)
			var fur := Color("b9bec6").darkened(dim)
			w.box(wolf, w.at(0, 2.5, 0), Vector3(0.6, 0.7, 1.7), fur)
			for sz in [-1.0, 1.0]:
				w.box(wolf, w.at(0, 1.8, sz * 0.6), Vector3(0.4, 1.0, 0.25), fur)
			w.box(wolf, Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 3.2, -0.9)), Vector3(0.45, 0.5, 0.9), fur)
			w.box(wolf, Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 3.7, -1.4)), Vector3(0.25, 0.25, 0.6), fur.darkened(0.2))
			for sx in [-1.0, 1.0]:
				w.cyl(wolf, w.at(sx * 0.16, 3.5, -0.75), 0.1, 0.0, 0.35, fur.darkened(0.2), 4)
			w.box(wolf, Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0, 2.3, 1.2)), Vector3(0.22, 0.22, 1.0), fur)
			w._scatter(wolf, null, 9, 0.7, 3.0, 12.0, 0.9, 1.3, "bank", rng, false, i0, i1)
		"v_space":   # Star Runner: planets and stars
			var planet: SurfaceTool = w.new_st()
			var ring: SurfaceTool = w.new_st()
			w.ball(planet, w.at(0, 10, 0), 6.0, Color("e08a50"), 12, 7)
			w.cyl(ring, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 10, 0)), 10.0, 10.0, 0.12, Color("ffe6b0"), 18)
			w._scatter(planet, ring, 9, 0.7, 18.0, 90.0, 0.6, 2.4, "air", rng, false, i0, i1)
			var moon: SurfaceTool = w.new_st()
			w.ball(moon, w.at(0, 6, 0), 3.2, Color("7fb6ff"), 10, 6)
			w.ball(moon, w.at(1.8, 7.4, 1.8), 0.9, Color("5a8ad9"), 6, 4)
			w._scatter(moon, null, 6, 0.6, 10.0, 70.0, 0.6, 2.0, "air", rng, false, i0, i1)
			var star: SurfaceTool = w.new_st()
			for k in 3:
				w.box(star, Transform3D(Basis(Vector3(1, 1, 0).normalized(), k * 1.05), Vector3(0, 3, 0)), Vector3(0.5, 0.5, 0.5), Color("ffffff"))
			w._scatter(null, star, 1, 0.8, 4.0, 110.0, 0.5, 1.6, "air", rng, false, i0, i1)
			var rock: SurfaceTool = w.new_st()
			w.ball(rock, Transform3D(Basis.from_scale(Vector3(1.4, 0.9, 1.1)), Vector3(0, 0.5, 0)), 1.3, Color("5a5f7a"), 5, 3)
			w._scatter(rock, null, 2, 0.5, 1.5, 30.0, 0.6, 2.6, "bank", rng, false, i0, i1)
			var beacon: SurfaceTool = w.new_st()
			var light: SurfaceTool = w.new_st()
			w.cyl(beacon, w.at(0, 0, 0), 0.5, 0.2, 5.0, Color("9aa3ad"), 6)
			w.ball(light, w.at(0, 5.3, 0), 0.5, Color("6bffb0"), 6, 4)
			w._scatter(beacon, light, 5, 1.0, 1.6, 1.8, 1.0, 1.0, "bank", rng, false, i0, i1)
		_:
			return false
	return true

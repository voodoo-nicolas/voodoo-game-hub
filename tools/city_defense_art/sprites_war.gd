extends "res://sprites.gd"
## The enemies of the harder game (owner 2026-12-30): five planes and the bosses of missions 7-12.
## Same units and rules as sprites.gd; drawn by bake.gd, packed by finish_war.gd.

const WAR := {
	"jammer": {"size": Vector2(9.0, 6.4), "pitch": 20.0, "yaw": -18.0, "mid": Vector2(0, 0.6)},
	"ironclad": {"size": Vector2(10.4, 6.4), "pitch": 24.0, "yaw": -16.0},
	"ace": {"size": Vector2(6.0, 3.8), "pitch": 26.0, "yaw": -14.0},
	"diver": {"size": Vector2(5.8, 4.2), "pitch": 24.0, "yaw": -18.0},
	"hive": {"size": Vector2(11.0, 7.0), "pitch": 16.0, "yaw": -16.0},
	"scorpion": {"size": Vector2(36.0, 20.0), "pitch": 14.0, "yaw": -12.0, "mid": Vector2(-0.5, 2.6), "px": 34.0},
	"iceclad": {"size": Vector2(38.0, 17.0), "pitch": 12.0, "yaw": -12.0, "mid": Vector2(0, 1.0), "px": 34.0},
	"firehawk": {"size": Vector2(34.0, 21.0), "pitch": 28.0, "yaw": -16.0, "mid": Vector2(0, 0.6), "px": 34.0},
	"hivequeen": {"size": Vector2(35.0, 18.0), "pitch": 14.0, "yaw": -10.0, "mid": Vector2(0, 0.4), "px": 34.0},
	"stormcrown": {"size": Vector2(35.0, 17.0), "pitch": 12.0, "yaw": 0.0, "mid": Vector2(0, 2.0), "px": 34.0},
	"leviathan": {"size": Vector2(43.0, 20.0), "pitch": 14.0, "yaw": -12.0, "mid": Vector2(-1.0, 0.4), "px": 34.0},
}

# ---------- planes ----------

func _prop(p: Vector3, r: float) -> void:                       # an engine pod, nose at p
	k.loft([[p.x - 1.5, p.y, 0.05, 0.05], [p.x - 0.8, p.y, r * 0.85, r * 0.8], [p.x - 0.1, p.y, r, r], [p.x, p.y, r * 0.8, r * 0.8]], k.hull("39414b", "545d66", 0.4, 0.3)).position.z = p.z
	k.ball(p + Vector3(0.06, 0, 0), r * 0.4, steel)

func _jammer() -> void:                                          # a fat transport with a radar dish on its back
	var g = k.hull("4f4668", "7a6f98", 0.55, 0.35)
	k.loft([[-3.3, 0.45, 0.1, 0.08], [-2.3, 0.3, 0.4, 0.34], [-1.0, 0.0, 0.76, 0.62], [1.6, 0.0, 0.78, 0.64], [2.6, -0.05, 0.6, 0.52], [3.2, -0.2, 0.2, 0.2]], g)
	k.loft([[2.2, 0.42, 0.04, 0.24], [2.5, 0.4, 0.22, 0.36], [2.9, 0.16, 0.18, 0.3], [3.1, 0.0, 0.03, 0.12]], glass)
	for s in [-1.0, 1.0]:
		k.wing(Vector3(1.1, 0.5, 0), 1.5, Vector3(0.5, 0.65, 4.1 * s), 0.8, 0.22, g)
		_prop(Vector3(1.5, 0.42, 1.7 * s), 0.3)
		k.wing(Vector3(-2.3, 0.5, 0), 0.9, Vector3(-2.7, 0.55, 1.6 * s), 0.55, 0.1, g)
		k.wing(Vector3(-2.3, 0.4, 1.45 * s), 0.9, Vector3(-2.9, 1.6, 1.5 * s), 0.5, 0.1, k.m("c62a22", {"rough": 0.4}))
	for z in [-0.3, 0.3]:
		k.rod(Vector3(-0.5, 0.6, z), Vector3(-0.4, 1.7, z * 0.4), 0.09, dark)
	var disc = k.hull("8a5ad0", "5a3a9a", 0.8, 0.3, {"rough": 0.35})
	k.ball(Vector3(-0.4, 1.95, 0), 1.75, disc, Vector3(1, 0.17, 1))
	k.cyl(Vector3(-0.4, 1.9, 0), 1.78, 1.78, 0.1, k.lamp("c08aff", 3.5), Vector3.ZERO, 36)
	k.ball(Vector3(-0.4, 2.27, 0), 0.2, k.lamp("e0c0ff", 5.0))
	for i in 4:
		k.box(Vector3(-1.2 + i * 0.75, -0.25, 0.63), Vector3(0.34, 0.2, 0.06), k.lamp("c08aff", 2.6))
	_star(Vector3(-1.8, 0.2, 0.46), 0.26, Vector3(90, 0, 0))

func _ironclad() -> void:                                        # riveted plates, four engines
	var g = k.hull("6d7680", "8e979e", 0.9, 0.55, {"metal": 0.75, "rough": 0.38, "grime": 0.7})
	var plate = k.m("9aa2aa", {"metal": 0.8, "rough": 0.3, "grime": 0.6})
	k.loft([[-3.8, 0.3, 0.22, 0.2], [-2.6, 0.12, 0.55, 0.5], [-1.0, 0.0, 0.86, 0.72], [2.0, 0.0, 0.9, 0.76], [3.2, -0.05, 0.72, 0.62], [3.8, -0.12, 0.3, 0.3]], g, 3.0)
	for i in 6:                                                  # belts of armour with rivets
		var x := -2.6 + i * 1.05
		var r := 0.62 + 0.32 * sin(PI * (i + 1) / 7.0)
		k.loft([[x, 0.02, r + 0.05, r * 0.86 + 0.05], [x + 0.2, 0.02, r + 0.05, r * 0.86 + 0.05]], plate, 3.0)
		for j in 5:
			k.ball(Vector3(x + 0.1, -0.5 + j * 0.25, r * 0.86 + 0.1), 0.05, steel)
	k.box(Vector3(2.75, 0.48, 0), Vector3(0.9, 0.36, 0.7), plate)
	k.box(Vector3(3.0, 0.56, 0.37), Vector3(0.7, 0.12, 0.05), k.lamp("ffb040", 2.6))
	k.box(Vector3(3.22, 0.56, 0), Vector3(0.05, 0.12, 0.6), k.lamp("ffb040", 2.6))
	for s in [-1.0, 1.0]:
		k.wing(Vector3(1.7, 0.0, 0), 2.3, Vector3(0.9, 0.2, 4.6 * s), 1.4, 0.42, g)
		_prop(Vector3(2.1, 0.08, 1.6 * s), 0.36)
		_prop(Vector3(1.8, 0.16, 3.1 * s), 0.34)
		k.wing(Vector3(-2.7, 0.3, 0), 1.1, Vector3(-3.0, 0.34, 1.9 * s), 0.8, 0.2, g)
	k.wing(Vector3(-2.3, 0.4, 0), 1.6, Vector3(-3.1, 1.9, 0), 0.9, 0.2, g)
	k.wing(Vector3(-2.88, 1.4, 0), 1.14, Vector3(-3.12, 1.94, 0), 0.9, 0.24, k.m("c62a22", {"rough": 0.45}))
	_turret(Vector3(0.2, -0.85, 0), 0.32)
	_turret(Vector3(-0.6, 0.85, 0), 0.32, 1.0)
	_star(Vector3(-1.6, 0.1, 0.72), 0.3, Vector3(90, 0, 0))

func _ace() -> void:                                             # a red racer, white bands
	var red = k.hull("d0281e", "9a1c16", 0.5, 0.35, {"rough": 0.25})
	var white = k.m("f0ece0", {"rough": 0.3})
	k.loft([[-2.1, 0.08, 0.06, 0.05], [-1.2, 0.04, 0.24, 0.2], [0.2, 0.0, 0.34, 0.26], [1.4, 0.0, 0.3, 0.25], [2.0, 0.0, 0.2, 0.2]], red)
	k.loft([[2.0, 0, 0.21, 0.21], [2.2, 0, 0.14, 0.14], [2.42, 0, 0.02, 0.02]], k.m("f0c030", {"rough": 0.25, "metal": 0.6}))
	k.loft([[-0.75, 0.04, 0.3, 0.24], [-0.55, 0.03, 0.32, 0.25]], white)
	k.loft([[-0.5, 0.28, 0.02, 0.06], [-0.2, 0.36, 0.16, 0.14], [0.3, 0.34, 0.16, 0.14], [0.6, 0.26, 0.02, 0.05]], glass)
	for s in [-1.0, 1.0]:
		k.wing(Vector3(0.8, -0.1, 0), 1.3, Vector3(-0.7, 0.1, 2.5 * s), 0.55, 0.13, red)
		k.wing(Vector3(-0.35, 0.05, 1.75 * s), 0.83, Vector3(-0.48, 0.07, 2.0 * s), 0.74, 0.15, white)
		k.wing(Vector3(-1.4, 0.1, 0), 0.6, Vector3(-1.95, 0.14, 1.0 * s), 0.32, 0.07, red)
		k.wing(Vector3(-0.62, 0.1, 2.44 * s), 0.6, Vector3(-0.95, 0.5, 2.56 * s), 0.3, 0.07, white)
	k.wing(Vector3(-1.2, 0.15, 0), 0.9, Vector3(-1.95, 1.0, 0), 0.35, 0.07, red)
	k.wing(Vector3(-1.68, 0.7, 0), 0.52, Vector3(-1.97, 1.03, 0), 0.35, 0.09, white)
	_star(Vector3(-1.05, 0.05, 0.22), 0.16, Vector3(90, 0, 0))

func _diver() -> void:                                           # gull wings, a shark's yellow nose
	var g = k.hull("4e5a58", "8a9488", 0.42, 0.3)
	var y = k.hull("e8a21e", "c07a10", 0.5, 0.4, {"metal": 0.1})
	k.loft([[-2.0, 0.12, 0.05, 0.05], [-1.0, 0.06, 0.26, 0.2], [0.2, 0.0, 0.4, 0.3], [1.1, -0.05, 0.42, 0.32]], g)
	k.loft([[1.1, -0.05, 0.425, 0.325], [1.6, -0.1, 0.36, 0.3], [1.9, -0.12, 0.2, 0.2]], y)
	k.ball(Vector3(1.95, -0.12, 0), 0.17, dark)
	k.box(Vector3(1.35, -0.36, 0.28), Vector3(0.6, 0.12, 0.1), k.m("f4f0e6"), Vector3(0, 0, 8))          # teeth
	k.ball(Vector3(1.3, 0.08, 0.32), 0.09, k.m("101010"))
	k.loft([[-0.8, 0.36, 0.02, 0.06], [-0.4, 0.44, 0.2, 0.16], [0.35, 0.42, 0.22, 0.17], [0.7, 0.32, 0.03, 0.08]], glass)
	for s in [-1.0, 1.0]:
		k.wing(Vector3(0.75, -0.1, 0), 1.25, Vector3(0.65, -0.55, 1.05 * s), 1.1, 0.16, g)
		k.wing(Vector3(0.65, -0.55, 1.05 * s), 1.1, Vector3(0.2, 0.25, 2.5 * s), 0.6, 0.15, g)
		k.wing(Vector3(0.36, -0.05, 1.95 * s), 0.8, Vector3(0.2, 0.26, 2.52 * s), 0.6, 0.17, y)
		k.cyl(Vector3(0.45, -1.05, 1.05 * s), 0.24, 0.24, 0.2, tire, Vector3(90, 0, 0))
		k.loft([[-0.35, -0.8, 0.02, 0.08], [0.35, -0.78, 0.26, 0.2], [0.72, -0.84, 0.04, 0.08]], g).position.z = 1.05 * s
		k.wing(Vector3(-1.4, 0.14, 0), 0.6, Vector3(-1.6, 0.16, 0.95 * s), 0.4, 0.07, g)
	k.wing(Vector3(-1.3, 0.2, 0), 0.75, Vector3(-1.75, 0.95, 0), 0.4, 0.07, k.m("c62a22", {"rough": 0.4}))
	k.loft([[-0.6, 0, 0.03, 0.03], [-0.3, 0, 0.16, 0.16], [0.35, 0, 0.17, 0.17], [0.6, 0, 0.02, 0.02]], k.m("c62a22", {"rough": 0.4})).position = Vector3(0.1, -0.6, 0)
	_star(Vector3(-0.85, 0.06, 0.24), 0.17, Vector3(90, 0, 0))

## Honeycomb cells that glow, on the side of a hull: cols x rows from p, cell r.
func _comb(p: Vector3, cols: int, rows: int, r: float, on := 0.45, bulge := 0.0, half := 1.0) -> void:
	var wax = k.m("7a4c12", {"rough": 0.6, "grime": 0.5})
	for j in rows:
		for i in cols:
			var q := p + Vector3((i + 0.5 * (j % 2)) * r * 1.8, j * r * 1.56, 0)
			var t := clampf((q.y - (p.y + (rows - 1) * r * 0.78)) / half, -1.0, 1.0)
			q.z -= bulge * (1.0 - sqrt(1.0 - t * t * 0.92))
			k.cyl(q, r, r, 0.16, wax, Vector3(90, 0, 0), 6)
			k.cyl(q + Vector3(0, 0, 0.08), r * 0.74, r * 0.74, 0.16, k.lamp("ffc02a" if k.rng.randf() < 0.7 else "ff8a1a", 2.6) if k.rng.randf() < on else k.m("3a2208", {"rough": 0.5}), Vector3(90, 0, 0), 6)

func _hive() -> void:                                            # a slow drone nest under four rotors
	var g = k.hull("5a4a2c", "7a6236", 0.6, 0.4, {"metal": 0.2, "rough": 0.6})
	k.loft([[-3.9, 0.1, 0.4, 0.4], [-3.0, 0.0, 1.0, 0.9], [-1.0, 0.0, 1.5, 1.2], [1.6, 0.0, 1.5, 1.2], [3.2, 0.0, 1.0, 0.9], [4.0, -0.05, 0.35, 0.4]], g, 2.6)
	_comb(Vector3(-2.35, -0.85, 1.16), 8, 4, 0.3, 0.6, 0.55, 1.3)
	k.loft([[2.9, 0.42, 0.04, 0.3], [3.2, 0.36, 0.26, 0.5], [3.7, 0.12, 0.2, 0.4], [3.95, 0.0, 0.03, 0.2]], k.m("2a1c08", {"rough": 0.1, "metal": 0.5, "glow": "ffb020", "glow_k": 0.5}))
	for x in [-2.9, 2.7]:
		for z in [-1.0, 1.0]:
			k.rod(Vector3(x, 0.5, z * 0.5), Vector3(x, 1.5, z * 2.0), 0.13, dark)
			k.cyl(Vector3(x, 1.3, z * 2.0), 0.24, 0.2, 0.5, g)
	k.box(Vector3(-0.2, -1.62, 0), Vector3(3.0, 0.3, 1.4), dark)          # the hatch the drones drop from
	for i in 4:
		k.box(Vector3(-1.3 + i * 0.75, -1.66, 0.6), Vector3(0.4, 0.2, 0.2), k.lamp("ff5030", 3.0))
	k.wing(Vector3(-3.2, 0.6, 0), 1.0, Vector3(-3.9, 1.9, 0), 0.5, 0.12, k.m("c62a22", {"rough": 0.4}))
	_star(Vector3(2.45, -0.1, 1.06), 0.34, Vector3(90, 0, 0))

# ---------- the bosses of missions 7-12 ----------

func _scorpion() -> void:                                        # a desert gunship: claws, a jointed tail, a glowing sting
	var g = k.hull("9a6a34", "6a4420", 1.1, 0.6, {"metal": 0.3, "rough": 0.5, "grime": 0.7})
	var shell = k.hull("b98544", "8a5a2a", 0.9, 0.5, {"metal": 0.35, "rough": 0.42, "grime": 0.6})
	k.loft([[-9.4, 0.0, 0.7, 0.8], [-7.0, 0.0, 1.7, 2.2], [0.0, 0.0, 2.2, 3.0], [6.0, 0.1, 1.9, 2.5], [9.4, -0.1, 0.9, 1.3], [10.4, -0.2, 0.2, 0.4]], g, 2.6)
	for i in 6:                                                  # plates that overlap like a shell
		var x := -7.6 + i * 2.5
		var r := 1.5 + 0.95 * sin(PI * (i + 1.0) / 7.5)
		k.loft([[x - 0.9, 0.2, r * 0.86, r * 1.2], [x + 1.1, 0.35, r + 0.12, r * 1.36], [x + 1.6, 0.3, r + 0.02, r * 1.3]], shell, 2.5)
	for s in [-1.0, 1.0]:
		for i in 4:                                              # legs with thrusters for feet
			var a := Vector3(-5.0 + i * 3.0, -0.4, 2.4 * s)
			var b := a + Vector3(-0.6, 0.7, 2.4 * s)
			var c := b + Vector3(-0.3, -3.2, 0.9 * s)
			k.rod(a, b, 0.34, g)
			k.rod(b, c, 0.26, dark)
			k.ball(b, 0.42, shell)
			k.cyl(c + Vector3(0, -0.3, 0), 0.5, 0.36, 0.5, dark)
			k.ball(c + Vector3(0, -0.35, 0), 0.34, k.lamp("ffa040", 4.0), Vector3(1, 0.5, 1))
		var e := Vector3(11.0, -1.0 - 0.4 * s, 4.0 * s)           # the claws
		k.rod(Vector3(8.0, -0.3, 1.8 * s), e, 0.62, g)
		k.ball(e, 0.95, shell)
		k.loft([[-0.4, 0.3, 0.5, 0.5], [1.4, 0.95, 0.75, 0.5], [3.4, 0.75, 0.42, 0.3], [4.9, 0.05, 0.04, 0.05]], shell).position = e
		k.loft([[-0.4, -0.3, 0.45, 0.45], [1.3, -0.95, 0.5, 0.4], [3.0, -0.85, 0.28, 0.25], [4.3, -0.25, 0.04, 0.05]], g).position = e
		k.ball(Vector3(9.4, 0.62, 0.72 * s), 0.3, k.lamp("ff4020", 6.0))
	var tail := [Vector3(-9.0, 0.4, 0), Vector3(-11.8, 1.8, 0), Vector3(-13.4, 4.2, 0), Vector3(-13.2, 7.0, 0), Vector3(-11.4, 9.2, 0), Vector3(-8.6, 10.0, 0)]
	for i in tail.size():
		var r2 := 1.45 - i * 0.14
		k.ball(tail[i], r2, shell, Vector3(1.05, 1.0, 1.05))
		if i > 0:
			k.rod(tail[i - 1], tail[i], r2 * 0.62, dark)
			k.cyl((tail[i] + tail[i - 1]) * 0.5, 0.12, 0.12, 0.05, g)
	k.rod(Vector3(-8.2, 9.8, 0), Vector3(-6.0, 7.6, 0), 0.34, dark)
	k.ball(Vector3(-7.7, 9.5, 0), 0.8, k.lamp("ff5a20", 3.2))
	k.ball(Vector3(-5.9, 7.5, 0), 0.42, k.lamp("ffc060", 7.0))
	for x in [-4.0, 1.0, 5.4]:
		_turret(Vector3(x, -2.0, 0.9), 0.62)
	for i in 8:
		k.box(Vector3(-5.6 + i * 1.5, -0.55, 2.75 - absf(i - 3.5) * 0.12), Vector3(0.7, 0.34, 0.12), k.lamp("ffd060", 2.2))
	_star(Vector3(3.4, 0.6, 2.85), 0.75, Vector3(80, 0, 0))

func _iceclad() -> void:                                         # a flying icebreaker under slabs of ice
	var g = k.hull("3d5670", "2a3e54", 1.2, 0.6)
	var red = k.hull("8c2a24", "5e1c18", 1.2, 0.6)
	var ice = k.m("cfeaf6", {"rough": 0.12, "metal": 0.1, "grime": 0.1, "glow": "6ac4f0", "glow_k": 0.16})
	var ice2 = k.m("9fd2ea", {"rough": 0.1, "metal": 0.15, "grime": 0.1, "glow": "4aa8e0", "glow_k": 0.2})
	k.loft([[-15.0, 0.5, 1.4, 1.8], [-12.5, 0.1, 2.0, 2.6], [6.0, 0.0, 2.1, 2.8], [11.0, 0.5, 1.8, 1.9], [16.0, 1.9, 0.7, 0.16]], g, 3.6)
	k.loft([[-13.5, -1.7, 0.3, 1.0], [-11.0, -1.9, 0.9, 1.8], [7.0, -1.9, 1.0, 1.9], [13.5, -0.6, 0.4, 0.4]], red, 2.4)
	k.slab(PackedVector2Array([Vector2(10.5, -1.6), Vector2(14.0, -1.4), Vector2(18.2, 3.3), Vector2(15.6, 3.0), Vector2(11.5, 1.6)]), 0.7, Vector3.ZERO, k.m("8fa4b4", {"metal": 0.85, "rough": 0.25}))
	k.box(Vector3(-4.6, 1.9, 0), Vector3(8.0, 1.6, 2.8), g)       # the bridge
	k.box(Vector3(-4.2, 3.5, 0), Vector3(5.0, 1.4, 2.2), g)
	k.box(Vector3(-3.6, 4.9, 0), Vector3(2.8, 1.0, 1.7), k.m("d8dde2"))
	k.box(Vector3(-3.6, 5.2, 0.87), Vector3(2.5, 0.36, 0.06), k.lamp("8fe8ff", 3.0))
	for i in 7:
		k.box(Vector3(-7.8 + i * 1.05, 2.5, 1.42), Vector3(0.5, 0.4, 0.06), k.lamp("8fe8ff", 2.0))
	k.cyl(Vector3(-8.4, 3.4, 0), 0.75, 0.65, 2.6, dark, Vector3(0, 0, 8))
	k.rod(Vector3(-3.4, 5.9, 0), Vector3(-3.4, 8.0, 0), 0.1, dark)
	k.ball(Vector3(-3.4, 8.0, 0), 0.16, k.lamp("ff3030", 6.0))
	for i in 26:                                                 # frozen slabs along the deck, the biggest in front
		var x := -13.8 + i * 1.08
		if x > -9.6 and x < 0.6:
			continue
		var h: float = k.rng.randf_range(1.0, 2.2) + maxf(0.0, x) * 0.12
		k.cyl(Vector3(x, 1.5 + maxf(0.0, x - 9.0) * 0.2, k.rng.randf_range(-0.6, 1.3)), k.rng.randf_range(0.6, 1.1), 0.12, h, ice if i % 2 else ice2, Vector3(k.rng.randf_range(-14, 14), k.rng.randf_range(0, 90), k.rng.randf_range(-22, 12)), 5)
	for i in 30:                                                 # icicles under the rail
		var x2 := -13.5 + i * 0.95
		k.cyl(Vector3(x2, 1.4 - 0.1 * absf(sin(i * 1.7)), 2.55 if x2 < 7 else 2.55 - (x2 - 7.0) * 0.22), 0.22, 0.01, k.rng.randf_range(0.7, 2.2), ice, Vector3(180, 0, 0), 6)
	for i in 9:                                                  # plates of ice frozen to the side
		var q := Vector3(-12.4 + i * 2.7, -0.3 + 0.7 * sin(i * 2.4), 2.35 if i < 7 else 2.0 - (i - 7) * 0.5)
		k.cyl(q, 1.15, 0.85, 0.45, ice2 if i % 2 else ice, Vector3(90, 0, i * 37.0), 5)
		k.cyl(q + Vector3(1.0, -0.5, 0), 0.6, 0.4, 0.4, ice, Vector3(90, 0, i * 61.0), 5)
	for x in [-9.0, -2.0, 5.0]:
		_turret(Vector3(x, -2.6, 0.9), 0.75)
	for x in [3.4, 7.0]:
		k.cyl(Vector3(x, 1.9, 0.6), 1.05, 0.9, 0.8, g)
		for z in [0.3, 0.9]:
			k.rod(Vector3(x, 2.4, z), Vector3(x + 2.6, 2.9, z), 0.15, dark)
	for i in 10:
		k.ball(Vector3(-11.0 + i * 1.8, -0.5, 2.6), 0.22, k.lamp("8fe8ff", 2.4), Vector3(1, 1, 0.4))
	_engine(Vector3(-14.6, 0.2, 1.4), 0.95, "6ad4ff")
	_engine(Vector3(-14.6, 0.2, -1.4), 0.95, "6ad4ff")

func _feathers(root_: Vector3, tip: Vector3, n: int, long: float, mats: Array) -> void:   # a wing of blades
	for i in n:
		var t := float(i) / (n - 1)
		var a := root_.lerp(tip, t)
		var back := Vector3(-long * (0.65 + 0.5 * sin(PI * (0.25 + 0.6 * t))), -0.5 + 0.6 * t, (tip.z - root_.z) * 0.16)
		var w := 0.62 - 0.22 * t
		var m = mats[i % mats.size()]
		k.loft([[-0.05, 0, 0.1, w], [0.5, 0, 0.13, w * 1.1], [0.85, 0, 0.09, w * 0.7], [1.0, 0, 0.01, 0.03]], m, 2.0, 12)
		var f: MeshInstance3D = k.at.get_child(k.at.get_child_count() - 1)
		var x := back.normalized()
		var y := (Vector3.UP - x * x.y).normalized()
		f.basis = Basis(x * back.length(), y, x.cross(y))
		f.position = a

func _firehawk() -> void:                                        # a burning bird of steel, wings spread
	var g = k.hull("a8321a", "5a1810", 0.9, 0.5, {"metal": 0.55, "rough": 0.32})
	var hot = k.m("ff7a1e", {"rough": 0.4, "glow": "ff5a10", "glow_k": 0.9})
	var gold = k.m("ffb030", {"rough": 0.35, "glow": "ff9a20", "glow_k": 1.2})
	var coal = k.hull("4a1a14", "2a0e0c", 0.6, 0.5, {"metal": 0.5})
	k.loft([[-8.6, 0.2, 0.3, 0.4], [-5.0, 0.1, 1.2, 1.3], [0.0, 0.0, 1.9, 1.8], [4.6, 0.3, 1.5, 1.35], [7.4, 0.9, 1.0, 0.9], [8.6, 1.1, 0.9, 0.85]], g)
	k.ball(Vector3(9.2, 1.3, 0), 1.25, g, Vector3(1.25, 0.95, 0.9))                                      # head, beak, crest
	k.loft([[9.9, 1.25, 0.7, 0.55], [11.2, 0.95, 0.42, 0.34], [12.6, 0.2, 0.05, 0.05]], gold)
	for s in [-1.0, 1.0]:
		k.ball(Vector3(9.9, 1.7, 0.85 * s), 0.28, k.lamp("fff0a0", 7.0))
		k.rod(Vector3(9.4, 2.05, 0.8 * s), Vector3(10.6, 1.85, 0.75 * s), 0.13, coal)
	for i in 4:
		k.wing(Vector3(9.0 - i * 0.8, 2.0, 0), 1.0, Vector3(6.8 - i * 1.0, 4.4 - i * 0.6, 0), 0.25, 0.16, [hot, gold][i % 2])
	for s in [-1.0, 1.0]:
		var a := Vector3(3.6, 0.7, 1.2 * s)
		var b := Vector3(4.6, 2.6, 6.6 * s)
		var c := Vector3(0.4, 4.0, 13.0 * s)
		k.wing(a, 4.4, b, 3.0, 0.8, g)
		k.wing(b, 3.0, c, 1.0, 0.55, g)
		_feathers(a + Vector3(-2.6, -0.1, 0), b + Vector3(-1.6, -0.1, 0), 8, 5.0, [coal, g, hot])
		_feathers(b + Vector3(-1.6, -0.1, 0), c + Vector3(-0.5, 0, 0), 11, 5.6, [hot, g, gold])
		k.rod(a + Vector3(0.1, 0.1, 0), b + Vector3(0.1, 0.05, 0), 0.14, k.lamp("ffb040", 3.6))
		k.rod(b + Vector3(0.1, 0.05, 0), c, 0.12, k.lamp("ffb040", 3.6))
		_engine(Vector3(-3.6, -0.6, 1.7 * s), 0.8, "ffa040")
	for i in 7:                                                  # the tail fans out
		var z := (i - 3) * 1.25
		k.wing(Vector3(-6.6, 0.2, z * 0.3), 1.5, Vector3(-13.6 + absf(z) * 0.7, 0.5 + 0.1 * absf(z), z * 1.35), 0.5, 0.16, [hot, gold, g][i % 3])
	for i in 9:
		k.ball(Vector3(-4.6 + i * 1.3, -0.5, 1.75 - absf(i - 4) * 0.08), 0.25, k.lamp("ffc040", 3.0), Vector3(1.4, 0.8, 0.5))
	_turret(Vector3(2.4, -1.7, 0.4), 0.65)
	_turret(Vector3(-1.4, -1.7, 0.4), 0.65)

func _hivequeen() -> void:                                       # a honeycomb fortress with a crown of rotors
	var g = k.hull("5c4a2a", "3c2e18", 1.1, 0.6, {"metal": 0.3, "rough": 0.5, "grime": 0.6})
	k.loft([[-14.6, 0.0, 0.7, 0.9], [-12.0, 0.0, 2.2, 2.2], [-6.0, 0.0, 3.8, 3.0], [3.0, 0.0, 4.1, 3.2], [9.5, 0.0, 2.8, 2.4], [13.0, -0.2, 1.4, 1.5], [14.6, -0.4, 0.3, 0.4]], g, 2.5, 36)
	for x in [-9.4, -3.6, 2.4, 8.0]:                             # ribs
		var r := 4.0 - absf(x + 0.4) * 0.12 - (0.35 if x > 7 else 0.0) - (0.35 if x < -9 else 0.0)
		k.loft([[x - 0.24, 0, r + 0.12, r * 0.8 + 0.1], [x + 0.24, 0, r + 0.12, r * 0.8 + 0.1]], k.m("2e2414", {"metal": 0.5, "rough": 0.4}), 2.5, 36)
	_comb(Vector3(-8.4, -2.35, 3.0), 5, 5, 0.52, 0.6, 1.5, 3.4)
	_comb(Vector3(-2.9, -2.5, 3.22), 5, 5, 0.52, 0.65, 1.5, 3.6)
	_comb(Vector3(3.0, -2.3, 3.0), 5, 5, 0.5, 0.6, 1.4, 3.4)
	k.loft([[9.6, 1.4, 0.1, 0.6], [10.6, 1.4, 0.8, 1.2], [12.4, 0.8, 0.7, 1.1], [13.6, 0.3, 0.1, 0.4]], k.m("3a0c20", {"rough": 0.1, "metal": 0.5, "glow": "ff3a8a", "glow_k": 1.0}))
	for s in [-1.0, 1.0]:
		k.rod(Vector3(13.4, 0.8, 0.5 * s), Vector3(15.6, 3.2, 1.3 * s), 0.12, dark)                          # feelers
		k.ball(Vector3(15.6, 3.2, 1.3 * s), 0.3, k.lamp("ff4a9a", 5.0))
	for i in 5:                                                  # the crown: masts and rotors
		var x2 := -10.0 + i * 4.8
		var y := 2.4 + 1.6 * sin(PI * (i + 0.8) / 5.6)
		k.rod(Vector3(x2, 1.6, 0), Vector3(x2, y + 2.2, 0), 0.26, dark)
		k.cyl(Vector3(x2, y + 1.9, 0), 0.5, 0.42, 0.6, g)
		k.cyl(Vector3(x2, y + 2.6, 0), 2.1, 2.1, 0.04, k.m("8a8468", {"rough": 0.4}))
		k.ball(Vector3(x2, y + 2.8, 0), 0.24, k.lamp("ffc02a", 5.0))
	for i in 4:
		var x3 := -6.4 + i * 3.6
		k.cyl(Vector3(x3, -4.7, 0.4), 0.7, 1.0, 1.0, dark)       # hatches
		k.cyl(Vector3(x3, -4.8, 0.4), 0.55, 0.55, 0.12, k.lamp("ffb020", 4.0))
	k.loft([[-17.0, 0.1, 0.02, 0.02], [-15.6, 0.05, 0.34, 0.34], [-14.2, 0.0, 0.7, 0.8]], k.m("201408", {"metal": 0.7, "rough": 0.25}))   # the sting
	_star(Vector3(10.4, -0.5, 2.1), 0.75, Vector3(86, 0, 0))

func _stormcrown() -> void:                                      # a crowned storm disc
	var g = k.hull("34386e", "22254a", 1.1, 0.7, {"metal": 0.55, "rough": 0.32})
	var gold = k.m("e8b83c", {"metal": 0.85, "rough": 0.25, "glow": "e8b83c", "glow_k": 0.12})
	for q in [[15.0, 0.0, 1.1], [13.6, 0.8, 1.0], [10.4, 1.7, 1.1]]:
		k.ball(Vector3(0, q[1], 0), q[0], g, Vector3(1, q[2] * 1.3 / q[0], 0.5))
	k.loft([[-14.9, 0, 0.16, 0.6], [-14.0, 0, 0.2, 2.4], [14.0, 0, 0.2, 2.4], [14.9, 0, 0.16, 0.6]], gold, 2.0)
	k.ball(Vector3(0, -0.8, 0), 9.4, k.hull("23264c", "191b38", 0.9, 0.6), Vector3(1, 0.24, 0.5))
	k.ball(Vector3(0, -3.0, 0), 2.2, k.lamp("a060ff", 3.4), Vector3(1, 0.42, 0.9))
	k.cyl(Vector3(0, -2.9, 0), 3.1, 3.4, 0.5, gold, Vector3.ZERO, 32)
	for i in 26:
		var a := TAU * i / 26.0
		k.ball(Vector3(cos(a) * 14.6, 0.25, sin(a) * 7.3), 0.24, k.lamp("c79bff" if i % 2 else "5ae0ff", 3.6))
	k.cyl(Vector3(0, 2.6, 0), 6.6, 6.2, 1.1, gold, Vector3.ZERO, 40)                                       # the crown
	for i in 9:
		var a2 := PI * i / 8.0
		var p := Vector3(cos(a2) * 6.2, 3.5, sin(a2) * 3.4)
		var h := 5.2 if i % 2 == 0 else 3.4
		k.cyl(p, 0.62, 0.05, h, gold, Vector3(sin(a2) * 7.0, 0, -cos(a2) * 13.0), 4)
		var tip := p + Vector3(cos(a2) * h * 0.23, h, sin(a2) * h * 0.12)
		k.ball(tip, 0.5 if i % 2 == 0 else 0.36, k.lamp("b06cff", 4.5))
		k.ball(p + Vector3(0, -0.4, 0.25), 0.34, k.lamp("5ae0ff" if i % 2 else "ff5ad0", 2.8), Vector3(1, 1.3, 0.6))
	k.ball(Vector3(0, 3.6, 0), 3.6, k.m("2a2060", {"rough": 0.08, "metal": 0.5, "glow": "8a5aff", "glow_k": 0.9}), Vector3(1, 0.7, 0.8))
	for s in [-1.0, 1.0]:
		_turret(Vector3(6.6 * s, -1.9, 2.2), 0.8, 1.0, 2, Vector3(s * 0.6, -1, 0.2))
		_turret(Vector3(11.0 * s, -1.1, 2.0), 0.7, 1.0, 2, Vector3(s, -0.7, 0.2))
		for d in [1.0, -1.0]:
			k.wing(Vector3(12.6 * s + 1.2, 0.3 * d, 0), 2.6, Vector3(16.0 * s + 0.6, 3.4 * d, 0), 0.8, 0.4, gold)

func _leviathan() -> void:                                       # the last boss: an armoured whale of a warship
	var g = k.hull("27484f", "4c6a62", 1.4, 0.7, {"rough": 0.36, "metal": 0.5, "grime": 0.7})
	var plate = k.hull("6f8f96", "4a666c", 0.9, 0.5, {"metal": 0.7, "rough": 0.3, "grime": 0.7})
	k.loft([[-15.0, 0.7, 0.7, 0.6], [-11.5, 0.5, 1.7, 1.6], [-5.0, 0.2, 3.3, 2.9], [3.0, 0.0, 4.3, 3.6], [10.0, -0.2, 4.0, 3.3], [15.0, -0.5, 2.7, 2.4], [17.4, -0.8, 1.2, 1.2], [18.0, -0.9, 0.2, 0.3]], g, 2.3, 40)
	for i in 8:                                                  # armour along the back
		var x := -10.0 + i * 3.1
		var r := [2.0, 2.8, 3.5, 4.0, 4.25, 4.25, 4.0, 3.3][i] as float
		k.loft([[x - 1.2, 0.35, r * 0.93, r * 0.8], [x + 1.2, 0.4, r + 0.22, r * 0.86], [x + 1.7, 0.35, r + 0.05, r * 0.82]], plate, 2.3, 32)
		k.wing(Vector3(x + 1.2, r + 0.4, 0), 2.0, Vector3(x - 0.6, r + 1.9 - absf(i - 4) * 0.12, 0), 0.5, 0.3, g)
	k.loft([[9.0, -2.4, 0.9, 2.0], [13.5, -2.7, 0.9, 2.2], [16.6, -2.3, 0.5, 1.3], [17.6, -2.0, 0.08, 0.3]], k.hull("1c343a", "16282e", 0.8, 0.5), 2.6)   # jaw
	for i in 9:
		for s in [1.0]:
			k.cyl(Vector3(10.6 + i * 0.74, -1.85, (2.35 - maxf(0.0, i - 5.0) * 0.3) * s), 0.22, 0.02, 0.8, k.m("e8e4d0"), Vector3(180 if i % 2 else 0, 0, 0), 5)
	k.box(Vector3(13.4, -2.1, 1.9), Vector3(6.0, 0.4, 0.4), k.lamp("ff5a30", 2.6))
	for i in 4:                                                  # a row of eyes
		k.ball(Vector3(14.6 - i * 1.5, 0.75 + i * 0.12, 2.3 + i * 0.24), 0.46 - i * 0.05, k.lamp("ff2a20", 6.0), Vector3(1.2, 0.8, 0.6))
		k.rod(Vector3(15.3 - i * 1.5, 1.3 + i * 0.12, 2.2 + i * 0.24), Vector3(13.9 - i * 1.5, 1.5 + i * 0.12, 2.3 + i * 0.24), 0.16, dark)
	for i in 14:
		k.ball(Vector3(-9.0 + i * 1.5, -1.2, (2.0 + 1.55 * sin(PI * (i + 1.5) / 17.0))), 0.26, k.lamp("58ffd0", 3.4), Vector3(1.5, 0.8, 0.5))
	for s in [-1.0, 1.0]:
		k.wing(Vector3(6.0, -1.6, 2.4 * s), 5.0, Vector3(0.0, -4.2, 9.0 * s), 1.6, 0.6, g)
		k.rod(Vector3(6.0, -1.6, 2.5 * s), Vector3(0.0, -4.2, 9.0 * s), 0.1, k.lamp("58ffd0", 3.2))
		k.wing(Vector3(-5.0, -0.6, 2.0 * s), 3.0, Vector3(-9.0, -1.8, 5.6 * s), 1.0, 0.4, g)
		k.wing(Vector3(-13.4, 0.9, 0.3 * s), 2.6, Vector3(-19.0, 1.8, 5.4 * s), 1.1, 0.35, g)                    # flukes
		k.wing(Vector3(-13.6, 0.9, 0), 2.6, Vector3(-18.6, 1.0 + 4.6 * s, 0.4), 1.2, 0.4, plate if s > 0 else g)
		_engine(Vector3(-12.6, -0.6, 1.5 * s), 0.85, "58ffd0")
	for x in [-6.0, 0.0, 5.6]:
		_turret(Vector3(x, -3.1 - (0.9 if x >= 0 else 0.0), 0.9), 0.8)
	for x in [-2.0, 3.6]:
		_turret(Vector3(x, 4.4, 0.6), 0.75, 1.0, 2, Vector3(1, 0.5, 0.2))
	_star(Vector3(7.4, 0.9, 3.5), 0.95, Vector3(84, 0, 0))

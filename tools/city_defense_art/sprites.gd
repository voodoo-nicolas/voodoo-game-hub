extends RefCounted
## Planes, boss ships, guns, bombs: one 3D model per picture. Units: 1 = 10 screen units, nose to +X.
## size = the picture, mid = what its middle looks at, pitch > 0 = seen from below.

const AIR := {"pitch": 20.0, "yaw": -16.0}
const SPECS := {
	"duster": {"size": Vector2(6.0, 4.0), "pitch": 18.0, "yaw": -20.0},
	"fighter": {"size": Vector2(5.8, 3.8), "pitch": 24.0, "yaw": -16.0},
	"bomber": {"size": Vector2(9.4, 6.0), "pitch": 24.0, "yaw": -16.0},
	"heli": {"size": Vector2(7.6, 4.0), "pitch": 12.0, "yaw": -18.0},
	"jet": {"size": Vector2(6.4, 3.6), "pitch": 26.0, "yaw": -14.0},
	"stealth": {"size": Vector2(9.6, 7.0), "pitch": 28.0, "yaw": -18.0, "mid": Vector2(-0.3, 0.1)},
	"kamikaze": {"size": Vector2(3.2, 2.4), "pitch": 26.0, "yaw": -20.0},
	"friend": {"size": Vector2(4.2, 2.4), "pitch": 14.0, "yaw": -18.0},
	"zeppelin": {"size": Vector2(23.0, 10.0), "pitch": 14.0, "yaw": -12.0, "px": 40.0},
	"fortress": {"size": Vector2(26.0, 15.0), "pitch": 24.0, "yaw": -14.0, "px": 36.0},
	"carrier": {"size": Vector2(28.0, 11.0), "pitch": 16.0, "yaw": -12.0, "px": 36.0},
	"dreadnought": {"size": Vector2(32.0, 12.0), "pitch": 16.0, "yaw": -12.0, "px": 34.0},
	"battleship": {"size": Vector2(33.0, 14.0), "pitch": 12.0, "yaw": -12.0, "px": 34.0},
	"mothership": {"size": Vector2(34.0, 14.0), "pitch": 14.0, "yaw": 0.0, "px": 34.0},
	"bomb": {"size": Vector2(1.2, 2.2), "pitch": 0.0},
	"cluster": {"size": Vector2(1.6, 2.8), "pitch": 0.0},
	"missile": {"size": Vector2(1.2, 3.0), "pitch": 0.0},
	"homing": {"size": Vector2(1.4, 3.2), "pitch": 0.0},
	"sam_shot": {"size": Vector2(1.2, 3.0), "pitch": 0.0},
	"cannon1": {"size": Vector2(7.0, 5.0), "mid": Vector2(0, 1.9)}, "cannon2": {"size": Vector2(7.0, 5.0), "mid": Vector2(0, 1.9)},
	"cannon3": {"size": Vector2(7.0, 5.0), "mid": Vector2(0, 1.9)}, "cannon4": {"size": Vector2(7.0, 5.0), "mid": Vector2(0, 1.9)},
	"cannon5": {"size": Vector2(7.0, 5.0), "mid": Vector2(0, 1.9)},
	"cannon_gun1": {"size": Vector2(1.8, 5.4), "mid": Vector2(0, 2.0), "pitch": 0.0}, "cannon_gun2": {"size": Vector2(1.8, 5.4), "mid": Vector2(0, 2.0), "pitch": 0.0},
	"cannon_gun3": {"size": Vector2(1.8, 5.4), "mid": Vector2(0, 2.0), "pitch": 0.0}, "cannon_gun4": {"size": Vector2(1.8, 5.4), "mid": Vector2(0, 2.0), "pitch": 0.0},
	"cannon_gun5": {"size": Vector2(1.8, 5.4), "mid": Vector2(0, 2.0), "pitch": 0.0},
	"auto1": {"size": Vector2(6.0, 4.2), "mid": Vector2(0, 1.6)}, "auto2": {"size": Vector2(6.0, 4.2), "mid": Vector2(0, 1.6)},
	"auto3": {"size": Vector2(6.0, 4.2), "mid": Vector2(0, 1.6)}, "auto4": {"size": Vector2(6.0, 4.2), "mid": Vector2(0, 1.6)},
	"auto_gun": {"size": Vector2(2.0, 4.6), "mid": Vector2(0, 1.7), "pitch": 0.0},
	"flak1": {"size": Vector2(6.0, 4.2), "mid": Vector2(0, 1.6)}, "flak3": {"size": Vector2(6.0, 4.2), "mid": Vector2(0, 1.6)},
	"flak_gun": {"size": Vector2(2.6, 4.4), "mid": Vector2(0, 1.6), "pitch": 0.0},
	"sam1": {"size": Vector2(6.4, 6.0), "mid": Vector2(0, 2.4)}, "sam3": {"size": Vector2(6.4, 6.0), "mid": Vector2(0, 2.4)},
	"sam_empty": {"size": Vector2(6.4, 6.0), "mid": Vector2(0, 2.4)}, "sam_out": {"size": Vector2(6.4, 6.0), "mid": Vector2(0, 2.4)},
	"bay1": {"size": Vector2(6.4, 4.2), "mid": Vector2(0, 1.6)}, "bay3": {"size": Vector2(6.4, 4.2), "mid": Vector2(0, 1.6)},
	"tower1": {"size": Vector2(6.4, 11.4), "mid": Vector2(0, 5.2)}, "nest1": {"size": Vector2(6.4, 4.4), "mid": Vector2(0, 1.7)},
	"nest3": {"size": Vector2(6.4, 4.4), "mid": Vector2(0, 1.7)},
	"mg_gun": {"size": Vector2(1.4, 3.8), "mid": Vector2(0, 1.4), "pitch": 0.0},
	"civil1": {"size": Vector2(6.4, 5.6), "mid": Vector2(0, 2.3)},
	"pad": {"size": Vector2(6.8, 2.4), "mid": Vector2(0, 0.2)}, "roof_pad": {"size": Vector2(7.6, 5.0), "mid": Vector2(0, 1.6)},
	"rubble": {"size": Vector2(7.0, 3.0), "mid": Vector2(0, 0.8)},
}
var k
var dark
var steel
var tire
var glass
var sand
var conc

func make(kit, w: String) -> void:
	k = kit
	dark = k.m("23262e", {"rough": 0.45, "metal": 0.6})
	steel = k.m("8b929e", {"rough": 0.32, "metal": 0.8})
	tire = k.m("15161a", {"rough": 0.9})
	glass = k.m("16283c", {"rough": 0.08, "metal": 0.6, "glow": "4f9fd0", "glow_k": 0.25})
	sand = k.m("a8935f", {"b": "6f5f3c", "rough": 0.95, "grime": 0.9})
	conc = k.m("8d8a84", {"b": "5a5854", "rough": 0.95, "grime": 0.8})
	var lvl := int(w.right(1)) if w.right(1).is_valid_int() else 1
	var f := w.trim_suffix(str(lvl)) if w.right(1).is_valid_int() else w
	if f in ["cannon", "cannon_gun", "auto", "flak", "sam", "bay", "tower", "nest", "civil"]:
		call("_" + f, lvl)
	else:
		call("_" + w)

# ---------- planes ----------

func _star(p: Vector3, r: float, n := Vector3(0, 0, 0)) -> void:   # the enemy's mark (made up): an orange arrowhead on black
	k.cyl(p, r, r, 0.03, k.m("16171c"), n)
	k.cyl(p, r * 0.78, r * 0.78, 0.045, k.m("ff9a2a", {"glow": "ff9a2a", "glow_k": 0.25}), n + Vector3(0, 90, 0), 3)

func _duster() -> void:
	var red = k.hull("b5382c", "8c2a22", 0.5, 0.4, {"metal": 0.05, "rough": 0.5})
	var cream = k.hull("e2cf9c", "c8a868", 0.35, 5.0, {"metal": 0.0, "rough": 0.7})
	k.loft([[-2.3, 0.18, 0.06, 0.04], [-1.6, 0.12, 0.2, 0.15], [-0.6, 0.02, 0.36, 0.28], [0.3, 0.0, 0.44, 0.36], [1.2, 0.0, 0.46, 0.42], [1.55, 0.0, 0.42, 0.4]], red)
	k.loft([[1.5, 0, 0.48, 0.46], [1.62, 0, 0.5, 0.48], [1.95, 0, 0.46, 0.44], [2.02, 0, 0.3, 0.3]], steel)
	for i in 7:
		var a := TAU * i / 7.0
		k.rod(Vector3(1.75, sin(a) * 0.2, cos(a) * 0.2), Vector3(1.75, sin(a) * 0.56, cos(a) * 0.56), 0.085, dark)
	k.ball(Vector3(2.1, 0, 0), 0.17, k.m("e8c040", {"rough": 0.3, "metal": 0.4}))
	for s in [-1.0, 1.0]:
		k.wing(Vector3(1.05, 0.95, 0), 1.05, Vector3(0.95, 1.02, 2.9 * s), 0.95, 0.12, cream)
		k.wing(Vector3(0.75, -0.3, 0), 0.95, Vector3(0.65, -0.18, 2.6 * s), 0.85, 0.11, cream)
		for x in [0.75, 0.15]:
			k.rod(Vector3(x, -0.25, 1.9 * s), Vector3(x + 0.2, 0.95, 1.95 * s), 0.035, dark)
		k.rod(Vector3(0.6, 0.3, 0.25 * s), Vector3(0.75, 0.95, 0.4 * s), 0.035, dark)
		k.rod(Vector3(0.9, -0.3, 0.3 * s), Vector3(1.0, -0.95, 0.55 * s), 0.05, dark)
		k.cyl(Vector3(1.0, -1.0, 0.48 * s), 0.27, 0.27, 0.16, tire, Vector3(90, 0, 0))
		k.wing(Vector3(-1.7, 0.2, 0), 0.65, Vector3(-1.85, 0.22, 1.05 * s), 0.45, 0.07, cream)
	k.wing(Vector3(-1.6, 0.2, 0), 0.75, Vector3(-2.0, 1.05, 0), 0.42, 0.07, red)
	k.ball(Vector3(-0.15, 0.5, 0), 0.2, k.m("5a4028"))          # the pilot
	k.ball(Vector3(-0.1, 0.55, 0), 0.13, glass)
	_star(Vector3(-1.0, 0.08, 0.24), 0.2, Vector3(90, 0, 0))

func _fighter() -> void:
	var g = k.hull("5e6a4c", "9aa3a4", 0.42, 0.3)
	k.loft([[-2.05, 0.12, 0.05, 0.04], [-1.4, 0.08, 0.18, 0.14], [-0.5, 0.02, 0.32, 0.24], [0.4, 0.0, 0.38, 0.28], [1.2, 0.0, 0.33, 0.27], [1.72, 0.0, 0.25, 0.24]], g)
	k.loft([[1.72, 0, 0.26, 0.25], [1.95, 0, 0.17, 0.17], [2.15, 0, 0.02, 0.02]], k.m("c62a22", {"rough": 0.35}))
	k.loft([[-0.65, 0.3, 0.02, 0.05], [-0.35, 0.36, 0.17, 0.15], [0.0, 0.38, 0.2, 0.16], [0.35, 0.33, 0.12, 0.13], [0.55, 0.3, 0.01, 0.05]], glass)
	k.loft([[-0.6, -0.32, 0.02, 0.05], [-0.2, -0.36, 0.13, 0.13], [0.3, -0.34, 0.14, 0.14], [0.36, -0.34, 0.1, 0.1]], dark)
	for s in [-1.0, 1.0]:
		k.wing(Vector3(0.75, -0.14, 0), 1.25, Vector3(0.35, 0.02, 2.3 * s), 0.55, 0.13, g)
		k.wing(Vector3(0.31, 0.0, 2.05 * s), 0.6, Vector3(0.28, 0.02, 2.36 * s), 0.5, 0.14, k.m("c62a22", {"rough": 0.4}))
		k.wing(Vector3(-1.45, 0.14, 0), 0.5, Vector3(-1.65, 0.16, 0.85 * s), 0.3, 0.06, g)
		for z in [0.8, 1.0]:
			k.rod(Vector3(0.6, -0.1, z * s), Vector3(1.0, -0.1, z * s), 0.035, dark)
	k.wing(Vector3(-1.4, 0.15, 0), 0.7, Vector3(-1.85, 0.85, 0), 0.32, 0.06, k.m("c62a22", {"rough": 0.4}))
	_star(Vector3(-0.85, 0.05, 0.21), 0.17, Vector3(90, 0, 0))

func _bomber() -> void:
	var g = k.hull("4c5560", "7d8790", 0.6, 0.35)
	k.loft([[-3.5, 0.32, 0.1, 0.08], [-2.4, 0.2, 0.32, 0.26], [-1.0, 0.03, 0.55, 0.45], [0.8, 0.0, 0.62, 0.5], [2.4, 0.0, 0.6, 0.5], [2.9, -0.02, 0.5, 0.44]], g)
	k.loft([[2.88, -0.02, 0.48, 0.43], [3.25, -0.05, 0.34, 0.32], [3.45, -0.08, 0.05, 0.05]], glass)
	k.loft([[1.5, 0.5, 0.05, 0.2], [1.75, 0.6, 0.18, 0.28], [2.2, 0.58, 0.16, 0.28], [2.55, 0.45, 0.02, 0.2]], glass)
	k.ball(Vector3(-0.2, 0.6, 0), 0.26, glass)
	k.ball(Vector3(-0.4, -0.58, 0), 0.27, glass)
	k.rod(Vector3(-0.35, -0.7, 0.05), Vector3(0.3, -0.95, 0.05), 0.045, dark)
	k.rod(Vector3(-0.1, 0.72, 0.05), Vector3(0.5, 0.9, 0.05), 0.045, dark)
	for s in [-1.0, 1.0]:
		k.wing(Vector3(1.4, 0.0, 0), 1.9, Vector3(0.45, 0.25, 4.4 * s), 0.8, 0.26, g)
		for e in [[1.5, 1.45], [2.9, 1.15]]:
			var z: float = e[0] * s
			var x: float = e[1]
			var c := Node3D.new()
			c.position = Vector3(x, 0.05 + absf(z) * 0.04, z)
			k.at.add_child(c)
			var was = k.at
			k.at = c
			k.loft([[-1.0, 0, 0.05, 0.05], [-0.4, 0, 0.24, 0.22], [0.25, 0, 0.29, 0.28], [0.42, 0, 0.27, 0.26]], k.hull("39414b", "545d66", 0.4, 0.3))
			k.loft([[0.4, 0, 0.29, 0.28], [0.5, 0, 0.27, 0.26], [0.51, 0, 0.1, 0.1]], k.m("c9762a", {"rough": 0.35, "metal": 0.5}))
			k.ball(Vector3(0.58, 0, 0), 0.1, steel)
			k.at = was
		k.wing(Vector3(-2.55, 0.32, 0), 0.95, Vector3(-2.9, 0.36, 1.7 * s), 0.55, 0.1, g)
	k.wing(Vector3(-2.2, 0.4, 0), 1.35, Vector3(-3.05, 1.75, 0), 0.6, 0.1, g)
	k.wing(Vector3(-2.72, 1.22, 0), 0.86, Vector3(-3.06, 1.77, 0), 0.6, 0.13, k.m("c62a22", {"rough": 0.45}))
	_star(Vector3(-1.6, 0.12, 0.4), 0.28, Vector3(90, 0, 0))

func _heli() -> void:
	var g = k.hull("48553f", "66705a", 0.4, 0.35, {"metal": 0.15})
	k.loft([[-0.95, 0.15, 0.22, 0.18], [-0.5, 0.05, 0.55, 0.42], [0.3, 0.0, 0.68, 0.5], [0.95, -0.05, 0.6, 0.46], [1.5, -0.18, 0.36, 0.32], [1.75, -0.26, 0.12, 0.14]], g, 2.4)
	k.loft([[0.45, 0.42, 0.02, 0.2], [0.65, 0.38, 0.26, 0.36], [1.1, 0.16, 0.34, 0.36], [1.5, -0.04, 0.2, 0.28], [1.72, -0.16, 0.02, 0.1]], glass)
	k.loft([[-3.1, 0.32, 0.09, 0.05], [-2.0, 0.25, 0.14, 0.09], [-0.8, 0.18, 0.3, 0.2]], g)
	k.loft([[-1.0, 0.65, 0.1, 0.16], [-0.6, 0.7, 0.2, 0.3], [0.3, 0.7, 0.2, 0.3], [0.5, 0.65, 0.05, 0.16]], k.hull("39443a", "39443a", 0.3, 0.3))
	k.cyl(Vector3(-0.15, 0.85, 0), 0.09, 0.07, 0.42, dark)
	k.ball(Vector3(-0.15, 1.27, 0), 0.13, dark, Vector3(1.2, 0.6, 1.2))
	k.wing(Vector3(-2.75, 0.3, 0), 0.5, Vector3(-3.25, 1.15, 0), 0.35, 0.07, k.m("c62a22", {"rough": 0.4}))
	for s in [-1.0, 1.0]:
		k.wing(Vector3(-2.3, 0.28, 0), 0.35, Vector3(-2.35, 0.28, 0.6 * s), 0.3, 0.05, g)
		k.wing(Vector3(0.3, -0.05, 0.3 * s), 0.6, Vector3(0.2, -0.15, 1.15 * s), 0.45, 0.09, g)
		k.cyl(Vector3(-0.3, -0.3, 0.95 * s), 0.17, 0.17, 0.9, dark, Vector3(0, 0, -90))
		k.cyl(Vector3(0.6, -0.3, 0.95 * s), 0.13, 0.13, 0.02, k.m("d8642a"), Vector3(0, 0, -90))
		k.rod(Vector3(-0.9, -0.98, 0.5 * s), Vector3(1.15, -0.98, 0.5 * s), 0.05, dark)
		k.rod(Vector3(-0.4, -0.45, 0.35 * s), Vector3(-0.5, -0.98, 0.5 * s), 0.04, dark)
		k.rod(Vector3(0.6, -0.5, 0.35 * s), Vector3(0.7, -0.98, 0.5 * s), 0.04, dark)
	k.rod(Vector3(1.45, -0.45, 0), Vector3(2.0, -0.6, 0), 0.06, dark)
	k.ball(Vector3(1.4, -0.45, 0), 0.16, dark)
	_star(Vector3(-0.55, 0.0, 0.44), 0.2, Vector3(90, 0, 0))

func _jet() -> void:
	var g = k.hull("565f74", "8792a6", 0.45, 0.3)
	k.loft([[-2.2, 0.0, 0.26, 0.38], [-1.0, 0.0, 0.34, 0.48], [0.2, 0.02, 0.36, 0.44], [1.2, 0.02, 0.27, 0.27], [2.1, -0.04, 0.12, 0.12], [2.75, -0.1, 0.01, 0.01]], g, 2.3)
	k.loft([[0.3, 0.3, 0.02, 0.08], [0.65, 0.32, 0.18, 0.17], [1.1, 0.26, 0.19, 0.17], [1.65, 0.08, 0.03, 0.08]], k.m("c98a2a", {"rough": 0.08, "metal": 0.7, "glow": "c98a2a", "glow_k": 0.12}))
	for s in [-1.0, 1.0]:
		k.loft([[-0.2, 0, 0.02, 0.02], [-0.1, 0, 0.24, 0.17], [0.75, 0.0, 0.24, 0.17], [0.78, 0, 0.19, 0.12]], g, 3.5).position = Vector3(0, -0.12, 0.5 * s)
		k.cyl(Vector3(0.76, -0.12, 0.5 * s), 0.15, 0.15, 0.03, tire, Vector3(0, 0, -90))
		k.wing(Vector3(0.45, -0.05, 0.3 * s), 2.1, Vector3(-1.05, -0.1, 2.2 * s), 0.55, 0.1, g)
		k.wing(Vector3(-1.5, 0.0, 0.3 * s), 0.95, Vector3(-2.15, -0.05, 1.25 * s), 0.45, 0.07, g)
		k.wing(Vector3(-0.95, 0.2, 0.32 * s), 1.05, Vector3(-1.9, 1.15, 0.6 * s), 0.45, 0.07, g)
		k.wing(Vector3(-1.62, 0.86, 0.505 * s), 0.63, Vector3(-1.92, 1.17, 0.605 * s), 0.45, 0.09, k.m("c62a22", {"rough": 0.4}))
		k.cyl(Vector3(-2.2, 0, 0.2 * s), 0.19, 0.15, 0.22, dark, Vector3(0, 0, 90))
		k.ball(Vector3(-2.38, 0, 0.2 * s), 0.13, k.lamp("ffa040", 5.0), Vector3(0.5, 1, 1))
		k.loft([[-0.5, 0, 0.06, 0.06], [0.75, 0, 0.06, 0.06], [0.95, 0, 0.01, 0.01]], k.m("e6e6ea", {"rough": 0.4})).position = Vector3(-0.6, -0.26, 1.35 * s)
	_star(Vector3(-1.1, -0.12, 1.1), 0.22, Vector3(6, 0, 0))

func _stealth() -> void:
	var g = k.hull("4a4b66", "6a6a8c", 0.7, 0.4, {"rough": 0.5, "metal": 0.25})
	k.loft([[-1.5, 0.05, 0.05, 0.3], [-0.8, 0.12, 0.32, 0.7], [0.4, 0.12, 0.42, 0.6], [1.4, 0.03, 0.22, 0.35], [2.2, -0.05, 0.02, 0.05]], g)
	k.loft([[0.75, 0.42, 0.02, 0.1], [1.0, 0.38, 0.14, 0.3], [1.35, 0.25, 0.12, 0.26], [1.6, 0.14, 0.02, 0.1]], k.m("3a2a60", {"rough": 0.1, "metal": 0.6, "glow": "9a5aff", "glow_k": 0.5}))
	for s in [-1.0, 1.0]:
		k.wing(Vector3(1.9, 0.0, 0.2 * s), 3.2, Vector3(-1.9, 0.05, 5.0 * s), 0.55, 0.16, g)
		k.loft([[-1.0, 0.18, 0.04, 0.16], [-0.4, 0.26, 0.2, 0.26], [0.35, 0.26, 0.18, 0.26], [0.5, 0.22, 0.04, 0.2]], g, 3.0).position = Vector3(0, 0, 1.05 * s)
		k.rod(Vector3(1.75, 0.02, 0.35 * s), Vector3(-1.85, 0.06, 4.95 * s), 0.035, k.lamp("a65cff", 3.5))
		k.box(Vector3(-1.15, 0.16, 1.05 * s), Vector3(0.12, 0.12, 0.4), k.lamp("a65cff", 4.0))
	k.ball(Vector3(0.9, -0.3, 0), 0.16, k.lamp("ff3a3a", 3.0))

func _kamikaze() -> void:
	var g = k.hull("3b3f4a", "555a68", 0.3, 0.3)
	k.ball(Vector3.ZERO, 0.32, g, Vector3(1.4, 0.8, 1.0))
	k.ball(Vector3(0.38, -0.05, 0), 0.15, k.lamp("ff2a3a", 6.0))
	for a in [[0.75, 0.75], [0.75, -0.75], [-0.75, 0.75], [-0.75, -0.75]]:
		k.rod(Vector3.ZERO, Vector3(a[0], 0.12, a[1]), 0.06, dark)
		k.cyl(Vector3(a[0], 0.08, a[1]), 0.09, 0.09, 0.14, g)
		k.cyl(Vector3(a[0], 0.24, a[1]), 0.38, 0.38, 0.015, k.m("70768a"))
	k.cyl(Vector3(0, -0.5, 0), 0.05, 0.2, 0.34, k.m("c62a22", {"rough": 0.4}))

func _friend() -> void:
	var g = k.hull("4f8fb8", "a8cfe4", 0.4, 0.3)
	k.loft([[-0.75, 0.05, 0.12, 0.12], [-0.4, 0, 0.27, 0.3], [0.4, 0, 0.27, 0.3], [0.85, -0.05, 0.08, 0.1]], g, 2.6)
	k.ball(Vector3(0.6, -0.12, 0), 0.17, k.m("0f2030", {"rough": 0.1, "glow": "40e0ff", "glow_k": 2.5}))
	for a in [[1.0, 0.85], [1.0, -0.85], [-1.0, 0.85], [-1.0, -0.85]]:
		k.rod(Vector3(a[0] * 0.3, 0, a[1] * 0.3), Vector3(a[0], 0.2, a[1]), 0.07, dark)
		k.cyl(Vector3(a[0], 0.12, a[1]), 0.11, 0.11, 0.2, g)
	k.rod(Vector3(0.1, -0.3, 0.1), Vector3(0.95, -0.4, 0.1), 0.055, dark)
	k.box(Vector3(0, -0.42, 0), Vector3(0.5, 0.2, 0.3), dark)

# ---------- boss ships ----------

func _zeppelin() -> void:
	var skin = k.hull("8a8f9c", "6c7280", 1.5, 0.9, {"metal": 0.45, "rough": 0.42, "grime": 0.6})
	var st: Array = []
	for i in 25:
		var t := i / 24.0
		var x := -10.4 + 20.8 * t
		var r := 3.15 * pow(sin(PI * pow(t, 0.86)), 0.62) if t > 0.0 and t < 1.0 else 0.02
		st.append([x, 0.6, r, r])
	k.loft(st, skin, 2.0, 40)
	for i in range(3, 22, 3):   # ribs
		var r2: float = st[i][2] + 0.04
		k.loft([[st[i][0] - 0.07, 0.6, r2, r2], [st[i][0] + 0.07, 0.6, r2, r2]], k.m("5a606e", {"metal": 0.6, "rough": 0.4}), 2.0, 40)
	var red = k.hull("a82a24", "7c1e1a", 0.8, 0.8)
	k.loft([[st[21][0], 0.6, st[21][2] + 0.05, st[21][2] + 0.05], [st[22][0], 0.6, st[22][2] + 0.05, st[22][2] + 0.05], [st[23][0], 0.6, st[23][2] + 0.05, st[23][2] + 0.05], [10.5, 0.6, 0.02, 0.02]], red, 2.0, 40)
	for d in [Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0.15, 1), Vector3(0, 0.15, -1)]:
		k.wing(Vector3(-6.4, 0.6, 0) + d * 1.6, 3.6, Vector3(-8.6, 0.6, 0) + d * 4.0, 2.1, 0.22, red)
	_star(Vector3(-1.4, 0.7, 3.14), 1.3, Vector3(88, 0, 0))
	# The gondola with lit windows, guns and engines.
	k.loft([[-2.6, -2.95, 0.3, 0.5], [-2.2, -2.95, 0.62, 0.75], [2.4, -2.95, 0.62, 0.75], [3.2, -2.85, 0.3, 0.45]], k.hull("4a4236", "3a342a", 0.6, 0.4), 4.0)
	for i in 9:
		k.box(Vector3(-2.0 + i * 0.5, -3.0, 0.75), Vector3(0.32, 0.36, 0.06), k.lamp("ffc65a", 2.4))
	for x in [-1.4, 0.4, 2.0]:
		k.ball(Vector3(x, -3.6, 0), 0.26, dark)
		k.rod(Vector3(x, -3.65, 0.1), Vector3(x + 0.7, -4.1, 0.2), 0.07, dark)
	for e in [Vector3(-4.6, -1.7, 2.3), Vector3(4.4, -1.6, 2.4)]:
		var was = k.at
		k.at = k.group(e)
		k.loft([[-0.9, 0, 0.1, 0.1], [-0.5, 0, 0.42, 0.42], [0.5, 0, 0.46, 0.46], [0.7, 0, 0.3, 0.3]], dark)
		k.cyl(Vector3(0.95, 0, 0), 1.0, 1.0, 0.03, k.m("5a5f6c"), Vector3(0, 0, 90))
		k.rod(Vector3(0, 0.3, 0), Vector3(0, 1.0, -0.6), 0.1, dark)
		k.at = was

func _engine(p: Vector3, r: float, col = "ffa040") -> void:
	var was = k.at
	k.at = k.group(p)
	k.loft([[-r * 3.4, 0, r * 0.55, r * 0.55], [-r * 2.2, 0, r * 0.85, r * 0.85], [r * 0.6, 0, r, r], [r * 1.1, 0, r * 0.85, r * 0.85], [r * 1.12, 0, r * 0.2, r * 0.2]], k.hull("3a4049", "4c535e", 0.5, 0.4))
	k.loft([[r * 0.95, 0, r * 0.98, r * 0.98], [r * 1.18, 0, r * 0.9, r * 0.9]], steel)
	k.ball(Vector3(-r * 3.4, 0, 0), r * 0.5, k.lamp(col, 5.0), Vector3(0.5, 1, 1))
	k.at = was

func _turret(p: Vector3, r: float, up := 1.0, guns := 2, aim := Vector3(1, -0.45, 0.1)) -> void:
	k.ball(p, r, k.hull("565c66", "444a54", 0.4, 0.3), Vector3(1.25, 0.8 , 1.1))
	for i in guns:
		var o := Vector3(0, 0, (i - (guns - 1) * 0.5) * r * 0.55)
		k.rod(p + o + Vector3(0, -0.1 * up, 0.0), p + o + aim.normalized() * r * 2.7, r * 0.15, dark)

func _fortress() -> void:
	var g = k.hull("5a6154", "7e8681", 1.0, 0.6)
	k.loft([[-11.2, 1.0, 0.25, 0.2], [-8.0, 0.6, 0.95, 0.8], [-3.0, 0.1, 1.55, 1.35], [3.0, 0.0, 1.7, 1.5], [8.0, 0.0, 1.55, 1.4], [10.0, -0.1, 1.1, 1.1]], g)
	k.loft([[9.9, -0.1, 1.1, 1.1], [10.9, -0.2, 0.8, 0.8], [11.5, -0.3, 0.1, 0.1]], glass)
	k.loft([[5.6, 1.3, 0.05, 0.4], [6.2, 1.7, 0.5, 0.8], [7.6, 1.6, 0.45, 0.8], [8.6, 1.2, 0.05, 0.4]], glass)
	for s in [-1.0, 1.0]:
		k.wing(Vector3(4.2, 0.2, 0), 5.6, Vector3(0.6, 1.0, 13.0 * s), 2.2, 0.8, g)
		for e in [[3.6, 4.4], [6.6, 3.5], [9.6, 2.6]]:
			_engine(Vector3(e[1], -0.05 + e[0] * 0.06, e[0] * s), 0.72)
			k.cyl(Vector3(e[1] + 0.95, -0.05 + e[0] * 0.06, e[0] * s), 1.55, 1.55, 0.03, k.m("6a707c"), Vector3(0, 0, 90))
		k.wing(Vector3(-8.0, 1.0, 0), 2.8, Vector3(-9.2, 1.2, 5.2 * s), 1.5, 0.3, g)
		k.wing(Vector3(-8.2, 1.2, 4.6 * s), 2.6, Vector3(-9.8, 4.4, 4.9 * s), 1.3, 0.25, k.hull("a82a24", "7c1e1a", 0.7, 0.6))
	k.wing(Vector3(-7.2, 1.2, 0), 3.8, Vector3(-9.8, 5.2, 0), 1.7, 0.3, g)
	_turret(Vector3(1.2, 1.8, 0), 0.7, 1.0, 2, Vector3(1, 0.5, 0.2))
	_turret(Vector3(5.4, -1.7, 0.2), 0.7)
	_turret(Vector3(-3.4, -1.5, 0.2), 0.7)
	for i in 8:
		k.ball(Vector3(-5.6 + i * 1.1, 0.35, 1.32), 0.2, k.lamp("ffc65a", 2.0), Vector3(1, 1, 0.4))
	_star(Vector3(-6.6, 0.5, 1.1), 0.62, Vector3(90, 0, 0))

func _carrier() -> void:
	var g = k.hull("454c62", "5c6680", 1.0, 0.7)
	k.loft([[-12.0, 0.4, 0.9, 1.2], [-10.0, 0.0, 1.6, 2.2], [4.0, 0.0, 1.7, 2.4], [9.0, 0.2, 1.4, 1.8], [12.6, 0.8, 0.2, 0.3]], g, 4.5)
	k.box(Vector3(-0.6, 1.55, 0), Vector3(23.0, 0.3, 5.0), k.m("30343f", {"rough": 0.8}))           # flight deck
	for i in 9:
		k.box(Vector3(-10.0 + i * 2.4, 1.86, 1.6), Vector3(1.2, 0.03, 0.18), k.m("e8d060", {"glow": "e8d060", "glow_k": 0.6}))
	k.box(Vector3(2.6, 1.8, -1.2), Vector3(3.2, 1.6, 1.4), g)                                       # island
	k.box(Vector3(2.9, 3.4, -1.2), Vector3(2.0, 0.9, 1.1), g)
	k.box(Vector3(2.9, 3.6, -0.63), Vector3(1.8, 0.35, 0.06), k.lamp("7fe9ff", 2.2))
	k.rod(Vector3(2.4, 4.2, -1.2), Vector3(2.4, 5.2, -1.2), 0.07, dark)
	k.ball(Vector3(2.4, 5.2, -1.2), 0.12, k.lamp("ff3030", 6.0))
	for x in [-9.6, -3.6, 5.2, 10.0]:                                                                # lift fans
		for z in [3.4, -3.4]:
			k.rod(Vector3(x, 0.4, z * 0.6), Vector3(x, 0.9, z), 0.25, dark)
			k.cyl(Vector3(x, 0.5, z), 1.35, 1.45, 0.75, k.hull("394054", "39405a", 0.5, 0.4))
			k.cyl(Vector3(x, 0.46, z), 1.15, 1.15, 0.05, k.m("0e1016", {"glow": "4fd8ff", "glow_k": 0.8}))
			k.cyl(Vector3(x, 1.26, z), 1.2, 1.2, 0.03, k.m("6a7690"))
	for i in 12:
		k.box(Vector3(-9.6 + i * 1.5, -0.3, 2.34), Vector3(0.7, 0.42, 0.1), k.lamp("4fd8ff" if i % 4 else "ffb040", 1.9))
	for x in [-7.5, -1.0, 6.0]:
		_turret(Vector3(x, -1.75, 0.8), 0.62)
	_engine(Vector3(-11.6, 0.2, 1.3), 0.7, "4fd8ff")
	_engine(Vector3(-11.6, 0.2, -1.3), 0.7, "4fd8ff")
	_star(Vector3(8.6, 0.3, 1.86), 0.7, Vector3(90, 0, 0))

func _dreadnought() -> void:
	var g = k.hull("33304c", "464266", 1.0, 0.6)
	k.loft([[-13.6, 0.6, 1.6, 1.9], [-11.0, 0.5, 2.2, 2.4], [2.0, 0.3, 2.1, 2.4], [8.5, 0.0, 1.5, 1.6], [14.6, -0.7, 0.12, 0.2]], g, 3.0)
	k.loft([[-10.0, 2.4, 0.2, 0.7], [-8.5, 2.9, 0.9, 1.1], [-2.5, 2.8, 0.9, 1.1], [0.5, 2.2, 0.15, 0.6]], k.hull("262440", "262440", 0.7, 0.5), 3.4)
	k.box(Vector3(-5.6, 3.6, 0), Vector3(3.0, 1.2, 1.3), g)
	k.box(Vector3(-5.2, 3.9, 0.68), Vector3(2.4, 0.4, 0.06), k.lamp("ff5ad0", 2.6))
	for s in [-1.0, 1.0]:
		k.wing(Vector3(-2.0, 0.3, 1.8 * s), 7.0, Vector3(-9.0, -0.8, 7.0 * s), 3.0, 0.5, g)
		k.rod(Vector3(-2.1, 0.32, 1.9 * s), Vector3(-9.0, -0.78, 7.0 * s), 0.07, k.lamp("36e8ff", 3.6))
		k.wing(Vector3(-9.0, 2.0, 1.2 * s), 3.6, Vector3(-12.6, 5.0, 2.6 * s), 1.5, 0.3, g)
		k.rod(Vector3(-9.0, 2.0, 1.2 * s), Vector3(-12.6, 5.0, 2.6 * s), 0.07, k.lamp("36e8ff", 3.6))
		_engine(Vector3(-11.8, 0.4, 2.0 * s), 0.95, "ff5ad0")
	k.rod(Vector3(-10.5, 0.45, 2.45), Vector3(2.0, 0.25, 2.45), 0.08, k.lamp("36e8ff", 3.2))
	k.rod(Vector3(2.0, 0.25, 2.45), Vector3(14.2, -0.7, 0.25), 0.08, k.lamp("36e8ff", 3.2))
	for i in 9:
		k.box(Vector3(-9.0 + i * 1.3, -0.6, 2.36), Vector3(0.7, 0.36, 0.1), k.lamp("ff5ad0" if i % 2 else "ffb040", 2.0))
	for x in [-7.0, -1.5, 4.0]:
		_turret(Vector3(x, -1.8 + maxf(0, x) * 0.1, 0.9), 0.75)
	k.cyl(Vector3(9.0, -1.35, 0), 0.5, 0.9, 0.5, dark)
	k.ball(Vector3(9.0, -1.4, 0), 0.42, k.lamp("ff5ad0", 5.0))

func _battleship() -> void:
	var g = k.hull("4a5560", "3a434c", 1.2, 0.6)
	var red = k.hull("8c2a24", "5e1c18", 1.2, 0.6)
	k.loft([[-14.0, 0.4, 1.0, 1.3], [-12.0, 0.1, 1.5, 2.0], [6.0, 0.1, 1.5, 2.2], [11.0, 0.4, 1.3, 1.4], [15.4, 1.1, 0.4, 0.12]], g, 3.6)
	k.loft([[-13.0, -1.2, 0.3, 0.8], [-11.0, -1.4, 0.9, 1.4], [6.0, -1.4, 0.9, 1.5], [12.0, -0.8, 0.3, 0.5]], red, 2.4)
	k.box(Vector3(-1.0, 1.5, 0), Vector3(25.0, 0.18, 3.6), k.m("6a5a44", {"mode": 10, "grid": Vector4(0.4, 1, 1, 1)}))
	k.box(Vector3(-2.0, 1.65, 0), Vector3(8.0, 1.3, 2.4), g)
	k.box(Vector3(-1.6, 2.95, 0), Vector3(5.0, 1.2, 1.9), g)
	k.box(Vector3(-1.0, 4.15, 0), Vector3(2.4, 1.0, 1.5), g)
	k.box(Vector3(-1.0, 4.45, 0.77), Vector3(2.1, 0.36, 0.06), k.lamp("ffc65a", 2.6))
	for i in 7:
		k.box(Vector3(-5.2 + i * 1.05, 2.05, 1.22), Vector3(0.5, 0.4, 0.06), k.lamp("ffc65a", 2.0))
	k.rod(Vector3(-1.4, 5.1, 0), Vector3(-1.4, 7.0, 0), 0.1, dark)
	k.rod(Vector3(-2.2, 6.1, 0), Vector3(-0.6, 6.1, 0), 0.06, dark)
	k.ball(Vector3(-1.4, 7.0, 0), 0.14, k.lamp("ff3030", 6.0))
	for x in [-4.6, -3.0]:
		k.cyl(Vector3(x, 4.1, 0), 0.55, 0.5, 1.7, dark, Vector3(0, 0, 8))
		k.cyl(Vector3(x - 0.2, 5.4, 0), 0.54, 0.54, 0.25, red, Vector3(0, 0, 8))
	for x in [-10.0, -7.2, 4.4, 7.6]:                                                                  # deck guns
		k.cyl(Vector3(x, 1.65, 0.2), 1.0, 0.85, 0.75, g)
		for z in [-0.25, 0.25, 0.75]:
			k.rod(Vector3(x, 2.1, z), Vector3(x + (2.3 if x > 0 else -2.3), 2.5, z), 0.12, dark)
	for x in [-9.0, -3.0, 3.0, 8.5]:                                                                   # belly guns
		_turret(Vector3(x, -2.2, 0.7), 0.7)
	for x in [-10.6, 0.4, 9.6]:                                                                        # lift rings
		for s in [2.9, -2.9]:
			k.rod(Vector3(x, 0.0, s * 0.6), Vector3(x, -0.2, s), 0.3, dark)
			k.cyl(Vector3(x, -0.6, s), 1.05, 1.2, 0.8, k.hull("39414a", "39414a", 0.5, 0.4))
			k.cyl(Vector3(x, -0.68, s), 0.85, 0.85, 0.1, k.lamp("ffb040", 3.0))
	for i in 12:
		k.ball(Vector3(-11.4 + i * 1.9, 0.45, 2.1), 0.2, k.lamp("ffc65a", 1.8), Vector3(1, 1, 0.4))
	_engine(Vector3(-13.6, 0.0, 1.3), 0.8)
	_engine(Vector3(-13.6, 0.0, -1.3), 0.8)

func _mothership() -> void:
	var g = k.hull("4a2f38", "33222c", 1.1, 0.7)
	for q in [[16.0, 0.0, 1.0], [15.0, 0.9, 0.9], [11.0, 1.9, 1.2], [8.0, 3.0, 1.0]]:                   # stacked discs
		k.ball(Vector3(0, q[1], 0), q[0], g, Vector3(1, q[2] * 1.3 / q[0], 0.55))
	k.ball(Vector3(0, 3.6, 0), 4.2, k.m("5a1a20", {"rough": 0.12, "metal": 0.5, "glow": "ff4a2a", "glow_k": 0.7}), Vector3(1, 0.62, 0.8))
	for i in 28:                                                                                       # rim lights
		var a := TAU * i / 28.0
		k.ball(Vector3(cos(a) * 15.9, 0.0, sin(a) * 8.75), 0.24, k.lamp("ff5a30" if i % 2 else "ffc040", 3.6))
	for i in 20:
		var a2 := TAU * i / 20.0
		k.box(Vector3(cos(a2) * 13.2, 0.95, sin(a2) * 7.3), Vector3(1.0, 0.35, 0.35), k.lamp("ffb060", 1.6), Vector3(0, -rad_to_deg(a2) + 90, 0))
	k.ball(Vector3(0, -1.0, 0), 9.0, k.hull("2e1c26", "2e1c26", 0.9, 0.6), Vector3(1, 0.24, 0.55))
	k.cyl(Vector3(0, -4.0, 0), 1.5, 3.4, 1.5, dark)
	k.ball(Vector3(0, -4.0, 0), 1.4, k.lamp("ff4a2a", 5.0), Vector3(1, 0.5, 1))
	for s in [-1.0, 1.0]:
		_turret(Vector3(6.4 * s, -2.1, 2.6), 0.9, 1.0, 2, Vector3(s * 0.6, -1, 0.2))
		_turret(Vector3(11.4 * s, -1.1, 2.6), 0.8, 1.0, 2, Vector3(s, -0.7, 0.2))
		for d in [1.0, -1.0]:
			k.wing(Vector3(12.0 * s + 1.4, 0.4 * d, 0), 3.0, Vector3(15.0 * s + 0.8, 4.6 * d, 0), 1.2, 0.5, g)

# ---------- what falls and flies ----------

func _finned(c, tip, r: float, h: float, fins: float) -> void:   # nose down (-Y), fins up
	var was = k.at
	k.at = k.group(Vector3.ZERO, Vector3(0, 0, -90))
	k.loft([[-h, 0, r * 0.35, r * 0.35], [-h * 0.55, 0, r * 0.8, r * 0.8], [0.0, 0, r, r], [h * 0.45, 0, r * 0.95, r * 0.95]], c)
	k.loft([[h * 0.44, 0, r * 0.97, r * 0.97], [h * 0.75, 0, r * 0.7, r * 0.7], [h, 0, 0.02, 0.02]], tip)
	for a in 4:
		var d := Vector3(0, cos(a * PI / 2 + 0.6), sin(a * PI / 2 + 0.6))
		k.wing(Vector3(-h * 0.5, 0, 0) + d * r * 0.4, h * 0.42, Vector3(-h * 0.72, 0, 0) + d * fins, h * 0.3, 0.05, c)
	k.at = was

func _bomb() -> void:
	_finned(k.hull("474c57", "474c57", 0.9, 0.9), k.m("f04030", {"rough": 0.4, "glow": "ff3020", "glow_k": 0.5}), 0.36, 0.92, 0.5)

func _cluster() -> void:
	_finned(k.hull("5b4a3a", "5b4a3a", 0.5, 0.9), k.m("f04030", {"rough": 0.4, "glow": "ff3020", "glow_k": 0.5}), 0.52, 1.2, 0.68)
	for y in [-0.2, 0.25]:
		k.cyl(Vector3(0, y, 0), 0.545, 0.545, 0.1, k.m("e8b030"))

func _missile() -> void:
	_finned(k.hull("d8dade", "d8dade", 0.8, 0.9), k.m("f04030", {"rough": 0.4, "glow": "ff3020", "glow_k": 0.5}), 0.2, 1.35, 0.5)

func _homing() -> void:
	_finned(k.hull("6a3a6a", "6a3a6a", 0.8, 0.9), k.m("ff4fd8", {"rough": 0.3, "glow": "ff4fd8", "glow_k": 1.5}), 0.26, 1.45, 0.62)

func _sam_shot() -> void:
	_finned(k.hull("e8eee8", "e8eee8", 0.8, 0.9), k.m("7be04a", {"rough": 0.4, "glow": "7be04a", "glow_k": 0.9}), 0.2, 1.35, 0.5)

# ---------- the city's guns (foot at y = 0) ----------

func _paint(l: int) -> Array:   # body, belly, trim: brass and gold as the level rises
	return [["566178", "3b4456", "8b929e"], ["4a6a86", "31475c", "a8b4c2"], ["5a6a3e", "3c482a", "d0b060"], ["7a4a34", "52301f", "e0b048"], ["3a3450", "262238", "ffcf3a"]][l - 1]

func _bags(n: int, r: float, rows := 2) -> void:   # half a ring of sandbags in front
	for j in rows:
		for i in n - j:
			var a := PI * (0.06 + 0.88 * (i + 0.5 * (j + 1)) / n)
			var p := Vector3(cos(a) * r, 0.24 + j * 0.42, sin(a) * r * 0.6)
			k.ball(p, 0.4, sand, Vector3(1.15, 0.62, 0.7), Vector3(0, 90 - rad_to_deg(a), k.rng.randf_range(-6, 6)))

func _cannon(l: int) -> void:
	var p := _paint(l)
	var g = k.hull(p[0], p[1], 0.6, 0.4)
	var trim = k.m(p[2], {"rough": 0.3, "metal": 0.8})
	k.cyl(Vector3(0, 0, 0), 2.5, 2.35, 0.42, conc)
	k.cyl(Vector3(0, 0.4, 0), 1.75, 1.6, 0.75, k.hull("2f343e", "2f343e", 0.5, 0.5))
	k.cyl(Vector3(0, 1.1, 0), 1.72, 1.72, 0.14, trim)
	k.dome(Vector3(0, 1.2, 0), 1.55, 1.45, g)
	k.cyl(Vector3(0, 1.62, 0), 1.5, 1.44, 0.1, trim)
	for s in [-1.0, 1.0]:
		k.cyl(Vector3(1.45 * s, 1.5, 0.3), 0.32, 0.32, 0.5, dark, Vector3(90, 0, 0))
		if l >= 2:
			k.box(Vector3(1.75 * s, 1.0, 0.2), Vector3(0.5, 1.0, 0.8), g)
		if l >= 4:
			k.box(Vector3(2.1 * s, 0.4, 0.2), Vector3(0.3, 1.7, 1.0), k.hull(p[0], p[1], 0.5, 0.5), Vector3(0, 0, 10 * s))
	for i in 5:
		k.ball(Vector3(-0.9 + i * 0.45, 1.42, 1.5 - absf(i - 2) * 0.13), 0.075, trim)
	if l >= 3:
		k.ball(Vector3(-0.75, 2.45, 0.5), 0.16, k.lamp("ff5040", 4.0))
	if l >= 5:
		k.cyl(Vector3(0, 2.25, 0), 0.95, 0.9, 0.12, trim)
	_bags(7, 2.75, 2)

func _cannon_gun(l: int) -> void:   # pointing up, pivot at y = 0
	var p := _paint(l)
	var g = k.hull(p[0], p[1], 0.4, 0.5)
	var trim = k.m(p[2], {"rough": 0.3, "metal": 0.85})
	var h := 2.7 + l * 0.27
	var r := 0.36 + l * 0.025
	k.cyl(Vector3(0, -0.6, 0), 0.62, 0.62, 0.9, dark)
	k.cyl(Vector3(0, 0.1, 0), 0.58, 0.46, 1.1, g)
	k.cyl(Vector3(0, 1.1, 0), r, r * 0.86, h - 1.1, g)
	k.cyl(Vector3(0, 1.15, 0), r + 0.08, r + 0.08, 0.16, trim)
	k.cyl(Vector3(0, h * 0.72, 0), r + 0.05, r + 0.05, 0.13, trim)
	k.cyl(Vector3(0, h - 0.42, 0), r + 0.12, r + 0.16, 0.44, dark)
	if l >= 3:
		for s in [-1.0, 1.0]:
			k.rod(Vector3(0.44 * s, 0.1, 0.1), Vector3(0.44 * s, 1.7, 0.1), 0.1, trim)

func _auto(l: int) -> void:
	var g = k.hull(["3e6480", "4478a0", "4f92bc", "6fc0e0"][l - 1], "2b4458", 0.5, 0.4)
	k.cyl(Vector3(0, 0, 0), 2.1, 1.95, 0.38, conc)
	k.cyl(Vector3(0, 0.38, 0), 1.2, 0.95, 0.65, dark)
	k.box(Vector3(0, 0.95, 0), Vector3(2.3, 1.35, 1.7), g)
	k.box(Vector3(0, 2.3, 0), Vector3(1.7, 0.25, 1.3), dark)
	for s in [-1.0, 1.0]:
		k.cyl(Vector3(1.32 * s, 1.0, 0.1), 0.45, 0.45, 1.15, k.hull("2f343e", "2f343e", 0.4, 0.3))
	k.box(Vector3(0, 1.35, 0.86), Vector3(1.1, 0.42, 0.08), dark)
	k.ball(Vector3(0, 1.56, 0.9), 0.17, k.lamp("49f0ff", 4.0))
	for i in l:
		k.box(Vector3(-0.6 + i * 0.4, 1.08, 0.86), Vector3(0.26, 0.12, 0.06), k.lamp("ffcf3a", 1.5))

func _auto_gun() -> void:
	for s in [-1.0, 1.0]:
		k.cyl(Vector3(0.42 * s, -0.4, 0), 0.3, 0.27, 1.3, k.hull("4a7088", "4a7088", 0.4, 0.3))
		k.cyl(Vector3(0.42 * s, 0.9, 0), 0.17, 0.15, 1.9, steel)
		k.cyl(Vector3(0.42 * s, 2.6, 0), 0.22, 0.22, 0.4, dark)
	k.box(Vector3(0, 0.2, 0), Vector3(0.7, 0.3, 0.3), dark)

func _flak(l: int) -> void:
	var g = k.hull("7a6a40" if l < 3 else "8c5a2c", "4a4028", 0.5, 0.4)
	k.cyl(Vector3(0, 0, 0), 2.1, 1.95, 0.38, conc)
	k.cyl(Vector3(0, 0.38, 0), 1.3, 1.1, 0.5, dark)
	for s in [-1.0, 1.0]:
		k.slab(PackedVector2Array([Vector2(-0.8, 0), Vector2(0.8, 0), Vector2(0.45, 1.7), Vector2(-0.45, 1.7)]), 0.25, Vector3(1.05 * s, 0.85, 0), g, Vector3(0, 90, 0))
		k.box(Vector3(1.5 * s, 0.7, 0.4), Vector3(0.6, 0.7, 0.9), k.m("4a5236", {"rough": 0.8}))
		if l >= 3:
			k.slab(PackedVector2Array([Vector2(-0.6, 0), Vector2(0.6, 0), Vector2(0.45, 1.5), Vector2(-0.45, 1.5)]), 0.12, Vector3(1.0 * s, 0.9, 0.95), g, Vector3(-12, 0, 0))
	k.cyl(Vector3(-1.05, 2.0, 0), 0.3, 0.3, 2.1, dark, Vector3(0, 0, -90))
	_bags(6, 2.5, 1)

func _flak_gun() -> void:
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.5 * s, -0.5, 0), Vector3(0.6, 1.1, 0.6), k.hull("6a5c38", "6a5c38", 0.4, 0.3))
		k.cyl(Vector3(0.5 * s, 0.6, 0), 0.16, 0.12, 2.3, steel)
		k.cyl(Vector3(0.5 * s, 2.7, 0), 0.13, 0.27, 0.45, dark)
		for y in 4:
			k.cyl(Vector3(0.5 * s, 0.75 + y * 0.22, 0), 0.22, 0.22, 0.09, dark)

func _sam_body(l: int, loaded: bool) -> void:
	var g = k.hull("48704f" if l < 3 else "566a80", "2f4a36", 0.6, 0.4)
	k.cyl(Vector3(0, 0, 0), 2.4, 2.25, 0.38, conc)
	k.cyl(Vector3(0, 0.38, 0), 1.4, 1.1, 0.6, dark)
	k.box(Vector3(0, 0.95, -0.1), Vector3(3.3, 0.6, 1.7), g)
	for s in [-1.0, 1.0]:
		k.box(Vector3(1.7 * s, 1.0, 0), Vector3(0.3, 2.0, 1.5), g)
	k.box(Vector3(0, 1.55, -0.6), Vector3(3.2, 1.6, 0.2), g)
	for i in 3:
		var x := -1.05 + i * 1.05
		k.box(Vector3(x, 1.5, -0.1), Vector3(0.75, 0.9, 0.75), k.hull("2f343e", "2f343e", 0.5, 0.3))
		if loaded:
			k.cyl(Vector3(x, 1.9, 0), 0.25, 0.25, 1.9, k.m("e8eee8", {"rough": 0.4}))
			k.cyl(Vector3(x, 2.15, 0), 0.27, 0.27, 0.14, k.m("3a4a40"))
			k.cyl(Vector3(x, 3.8, 0), 0.25, 0.02, 0.7, k.m("7be04a", {"rough": 0.35, "glow": "7be04a", "glow_k": 0.8}), Vector3.ZERO, 16)
	if l >= 3:
		k.rod(Vector3(1.95, 1.0, 0), Vector3(1.95, 3.4, 0), 0.08, dark)
		k.ball(Vector3(1.95, 3.5, 0.1), 0.45, steel, Vector3(1, 1, 0.35))
	k.ball(Vector3(0, 1.22, 0.78), 0.12, k.lamp("7be04a" if loaded else "ff7030", 4.0))

func _sam(l: int) -> void:
	_sam_body(l, true)

func _sam_empty() -> void:
	_sam_body(1, false)

func _sam_out() -> void:   # the same at level 3
	_sam_body(3, false)

func _bay(l: int) -> void:
	var g = k.hull("4a586c" if l < 3 else "5a7ea8", "343f4e", 0.7, 0.5)
	k.box(Vector3(0, 0, 0), Vector3(5.2, 0.3, 3.0), conc)
	k.box(Vector3(0, 0.3, -0.2), Vector3(4.5, 1.6, 2.4), g)
	k.box(Vector3(0, 1.9, -0.2), Vector3(4.8, 0.2, 2.7), dark)
	k.box(Vector3(0, 0.3, 1.02), Vector3(2.4, 1.2, 0.06), k.m("12151c", {"glow": "ffb040", "glow_k": 0.35}))
	for i in 4:
		k.box(Vector3(0, 0.42 + i * 0.29, 1.08), Vector3(2.4, 0.05, 0.05), k.m("596272"))
	for s in [-1.0, 1.0]:
		k.box(Vector3(1.32 * s, 0.3, 1.05), Vector3(0.18, 1.3, 0.12), k.m("e8b030"))
		k.box(Vector3(1.85 * s, 1.0, 1.02), Vector3(0.55, 0.42, 0.06), k.lamp("7fd8ff", 1.8))
		k.ball(Vector3(2.2 * s, 2.2, 0.8), 0.13, k.lamp("ffcf3a", 4.0))
	k.cyl(Vector3(0, 2.08, -0.1), 1.5, 1.5, 0.1, k.m("3a404c"))
	k.cyl(Vector3(0, 2.1, -0.1), 1.2, 1.2, 0.1, k.m("ffcf3a"))
	k.cyl(Vector3(0, 2.12, -0.1), 1.0, 1.0, 0.1, k.m("3a404c"))
	if l >= 3:
		k.rod(Vector3(-1.9, 2.0, -0.6), Vector3(-1.9, 3.5, -0.6), 0.06, dark)
		k.ball(Vector3(-1.9, 3.2, -0.5), 0.36, steel, Vector3(1, 1, 0.35))

func _nest_top(y: float, l: int) -> void:
	k.box(Vector3(0, y, 0), Vector3(4.4, 0.35, 3.0), conc)
	for z in [1.25, 0.0]:
		for i in 5 - int(z == 0.0) * 5:
			for j in 2:
				k.ball(Vector3(-1.8 + i * 0.9 + j * 0.42 * int(i < 4), y + 0.6 + j * 0.42, 1.2), 0.46, sand, Vector3(1.08, 0.6, 0.7))
	for s in [-1.0, 1.0]:
		k.box(Vector3(1.95 * s, y + 0.35, -0.2), Vector3(0.35, 1.5, 2.0), k.hull("454c58", "454c58", 0.5, 0.4))
		k.rod(Vector3(1.95 * s, y + 1.8, -0.8), Vector3(1.95 * s, y + 2.5, -0.8), 0.07, dark)
	k.box(Vector3(0, y + 2.4, -0.7), Vector3(4.4, 0.14, 1.5), k.m("4c5638" if l < 3 else "3c5a78", {"rough": 0.9}), Vector3(8, 0, 0))
	k.cyl(Vector3(0, y + 0.35, 0), 0.4, 0.28, 0.95, dark)

func _nest(l: int) -> void:
	_nest_top(0.0, l)

func _tower(l: int) -> void:
	k.box(Vector3(0, 0, 0), Vector3(4.6, 0.4, 3.0), conc)
	k.box(Vector3(0, 0.4, 0), Vector3(3.7, 7.9, 2.4), k.m("6a6e78", {"mode": 2, "ext": Vector3(3.7, 7.9, 2.4), "grid": Vector4(1.1, 1.25, 0.5, 0.52), "lit": 0.7, "b": "4b4e58", "lit_k": 1.2, "seed": 3.0}))
	for s in [-1.0, 1.0]:
		k.box(Vector3(1.8 * s, 0.4, 1.1), Vector3(0.36, 7.9, 0.4), conc)
	_nest_top(8.3, l)

func _mg_gun() -> void:
	k.box(Vector3(0, -0.5, 0), Vector3(0.5, 1.0, 0.5), k.hull("3a3f4a", "3a3f4a", 0.3, 0.3))
	k.cyl(Vector3(0, 0.5, 0), 0.2, 0.2, 1.2, dark)
	k.cyl(Vector3(0, 1.7, 0), 0.1, 0.1, 0.7, steel)
	k.cyl(Vector3(0, 2.3, 0), 0.15, 0.15, 0.25, dark)

func _civil(_l: int) -> void:
	var white = k.m("e6e4da", {"mode": 2, "ext": Vector3(4.4, 2.7, 2.4), "grid": Vector4(1.0, 2.0, 0.5, 0.4), "lit": 0.9, "b": "b8b6ac", "lit_k": 0.9})
	k.box(Vector3(0, 0, 0), Vector3(5.2, 0.3, 3.0), conc)
	k.box(Vector3(0, 0.3, 0), Vector3(4.4, 2.7, 2.4), white)
	k.box(Vector3(0, 2.95, 0), Vector3(4.7, 0.3, 2.7), k.m("2f8a5a"))
	k.box(Vector3(0, 0.3, 1.22), Vector3(1.5, 2.65, 0.1), k.m("e6e4da"))
	k.box(Vector3(0, 0.3, 1.28), Vector3(0.9, 1.1, 0.06), k.m("25303c", {"glow": "ffe0a0", "glow_k": 0.8}))
	k.cyl(Vector3(0, 3.95, 0.2), 0.95, 0.95, 0.22, k.m("1fa35a", {"glow": "2fd070", "glow_k": 0.4}), Vector3(90, 0, 0))
	var cross = k.m("ffffff", {"glow": "ffffff", "glow_k": 0.7})
	var red = k.m("1fa35a", {"glow": "2fd070", "glow_k": 0.5})   # white on green = first aid (the red cross is a protected sign)
	k.box(Vector3(0, 3.35, 0.46), Vector3(0.38, 1.2, 0.08), cross)
	k.box(Vector3(0, 3.76, 0.46), Vector3(1.2, 0.38, 0.08), cross)
	k.box(Vector3(1.9, 0.3, 1.5), Vector3(1.3, 0.75, 0.7), k.m("f0eee6", {"rough": 0.4}))
	k.box(Vector3(1.9, 0.6, 1.87), Vector3(1.3, 0.14, 0.04), red)

func _pad() -> void:
	k.cyl(Vector3(0, -0.3, 0), 2.9, 2.75, 0.4, conc, Vector3.ZERO, 8)
	k.cyl(Vector3(0, 0.1, 0), 2.45, 2.45, 0.06, k.m("5c5f66", {"rough": 0.9, "grime": 0.9}))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		k.ball(Vector3(cos(a) * 2.58, 0.12, sin(a) * 2.58), 0.12, k.lamp("ffcf3a", 2.0))
	for i in 5:
		k.box(Vector3(-1.4 + i * 0.7, 0.13, 1.6), Vector3(0.3, 0.05, 0.6), k.m("e8b030"), Vector3(0, 35, 0))

func _roof_pad() -> void:
	k.box(Vector3(0, -0.3, 0), Vector3(6.2, 0.45, 3.2), conc)
	for i in 7:
		k.ball(Vector3(-2.7 + i * 0.9, 0.42, 1.3), 0.46, sand, Vector3(1.08, 0.6, 0.7))
	for s in [-1.0, 1.0]:
		for j in 3:
			k.ball(Vector3(2.8 * s, 0.4, 0.7 - j * 0.8), 0.45, sand, Vector3(0.7, 0.6, 1.0))
	k.rod(Vector3(2.9, 0.1, -1.0), Vector3(2.9, 3.7, -1.0), 0.07, steel)

func _rubble() -> void:
	for i in 34:
		var a: float = k.rng.randf_range(-2.8, 2.8)
		var s: float = k.rng.randf_range(0.2, 0.75)
		k.box(Vector3(a, (1.0 - absf(a) / 3.0) * k.rng.randf_range(0.0, 0.7), k.rng.randf_range(-0.8, 0.9)), Vector3(s * 1.3, s * 0.7, s), k.m(["6a6660", "4a4744", "7a5a48", "35333a"][i % 4], {"rough": 0.95, "grime": 0.9}),
			Vector3(k.rng.randf_range(-40, 40), k.rng.randf_range(0, 90), k.rng.randf_range(-40, 40)))
	for i in 4:
		k.rod(Vector3(k.rng.randf_range(-2, 2), 0.2, 0.2), Vector3(k.rng.randf_range(-2.4, 2.4), 1.8, k.rng.randf_range(-0.4, 0.4)), 0.06, k.m("7a4a38", {"metal": 0.5}))

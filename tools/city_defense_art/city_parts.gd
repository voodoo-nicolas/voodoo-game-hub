extends RefCounted
## Shared pieces of the six towns: camera numbers, light per town, blocks, trees, lamps, cars, tanks.
## spots: "roofs" (flat roof tops in the front row: rooftop pads), "smoke", "burn", "mill", "beam", "red".

const WIDE := 179.2      # picture width / 10 = game units
const UP := 56.0
const DOWN := 9.6
const EYE := 8.0
const DIST := 200.0
const TREES := "D:/dev/3d/quaternius/ultimatenature/glb/"

const LOOK := [
	{"sun": Vector3(-20, 58, 0), "sun_c": Color("ffb063"), "sun_k": 2.3, "ambient": 0.75, "top": Color("5a4a86"), "horizon": Color("e8a07a"), "below": Color("4a3444"),
		"fog": Color("f0a878"), "fog_from": 60.0, "fog_to": 620.0, "back": Color("f0b080"), "emit": 0.45, "mist": 0.25, "ao": 1.0},
	{"sun": Vector3(-24, -56, 0), "sun_c": Color("ff9a62"), "sun_k": 1.5, "ambient": 0.62, "top": Color("41386e"), "horizon": Color("b86a72"), "below": Color("33263c"),
		"fog": Color("c8707a"), "fog_from": 30.0, "fog_to": 420.0, "back": Color("d08070"), "emit": 0.36, "mist": 0.3, "ao": 1.0},
	{"sun": Vector3(-46, -38, 0), "sun_c": Color("9fb8ff"), "sun_k": 0.75, "ambient": 0.55, "top": Color("243266"), "horizon": Color("4a5590"), "below": Color("181c30"),
		"fog": Color("38427c"), "fog_from": 5.0, "fog_to": 260.0, "back": Color("343c72"), "emit": 0.34, "mist": 0.3, "ao": 1.0},
	{"sun": Vector3(-50, -30, 0), "sun_c": Color("8a90ff"), "sun_k": 0.5, "ambient": 0.5, "top": Color("2a1f5c"), "horizon": Color("6a2f7c"), "below": Color("241030"),
		"fog": Color("4a1c60"), "fog_from": 0.0, "fog_to": 210.0, "back": Color("46195a"), "emit": 0.32, "mist": 0.45, "ao": 1.0},
	{"sun": Vector3(-34, 40, 0), "sun_c": Color("bcd4ff"), "sun_k": 0.95, "ambient": 0.55, "top": Color("1c3a66"), "horizon": Color("3f6a94"), "below": Color("142436"),
		"fog": Color("2f5a84"), "fog_from": 60.0, "fog_to": 900.0, "back": Color("2f5a82"), "emit": 0.45, "mist": 0.2, "ao": 1.0},
	{"sun": Vector3(-22, 60, 0), "sun_c": Color("ffb487"), "sun_k": 1.7, "ambient": 0.6, "top": Color("4a3a66"), "horizon": Color("8a5464"), "below": Color("3a2430"),
		"fog": Color("8c3428"), "fog_from": 20.0, "fog_to": 330.0, "back": Color("b4482a"), "emit": 0.38, "mist": 0.4, "ao": 1.0},
]

var spots := {"roofs": [], "smoke": [], "burn": [], "mill": [], "beam": [], "red": []}
var k
var r: RandomNumberGenerator

func rf(a: float, b: float) -> float:
	return r.randf_range(a, b)

func pick(a: Array):
	return a[r.randi_range(0, a.size() - 1)]

func plane(x0: float, x1: float, z0: float, z1: float, y: float, mat, f := Callable(), nx := 1, nz := 1) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in nx:
		for j in nz:
			var q: Array = []
			for o in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var x := lerpf(x0, x1, float(i + o[0]) / nx)
				var z := lerpf(z0, z1, float(j + o[1]) / nz)
				q.append(Vector3(x, y + (float(f.call(x, z)) if f.is_valid() else 0.0), z))
			for t in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[t])
	st.index()
	st.generate_normals()
	k.put(st.commit(), Vector3.ZERO, mat)

func tree(x: float, z: float, h: float, y := 0.0, kind := "CommonTree", tint := Color.WHITE) -> void:
	k.model(TREES + "%s_%d.glb" % [kind, r.randi_range(1, 4)], Vector3(x, y, z), h, rf(0, 360), tint)

func lamp_post(x: float, z: float, h := 4.2, c := "ffd690", two := false) -> void:
	var d = k.m("20222a", {"metal": 0.6, "rough": 0.5})
	k.cyl(Vector3(x, 0, z), 0.14, 0.08, h, d, Vector3.ZERO, 8)
	k.cyl(Vector3(x, 0, z), 0.24, 0.16, 0.5, d, Vector3.ZERO, 8)
	for s in ([-1.0, 1.0] if two else [0.0]):
		if two:
			k.rod(Vector3(x, h, z), Vector3(x + s * 0.8, h + 0.15, z), 0.05, d)
		k.ball(Vector3(x + s * 0.8, h + (0.0 if two else 0.2), z), 0.24, k.lamp(c, 5.0))
	light(Vector3(x, h - 0.2, z + 0.6), c, 7.0, 1.6)

func light(p: Vector3, c: String, reach: float, e: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color(c)
	l.omni_range = reach
	l.light_energy = e
	k.at.add_child(l)

func car(x: float, z: float, c: String, right := true) -> void:
	var was = k.at
	k.at = k.group(Vector3(x, 0, z), Vector3(0, 0 if right else 180, 0))
	var b = k.m(c, {"rough": 0.2, "metal": 0.4, "grime": 0.2})
	k.box(Vector3(0, 0.28, 0), Vector3(3.4, 0.62, 1.5), b)
	k.slab(PackedVector2Array([Vector2(-1.25, 0), Vector2(1.0, 0), Vector2(0.45, 0.62), Vector2(-0.85, 0.62)]), 1.3, Vector3(0, 0.88, 0), k.m("10151e", {"rough": 0.08, "metal": 0.6}))
	k.box(Vector3(-0.2, 1.48, 0), Vector3(1.3, 0.07, 1.25), b)
	for sx in [-1.1, 1.1]:
		for sz in [-0.72, 0.72]:
			k.cyl(Vector3(sx, 0.32, sz - 0.1), 0.33, 0.33, 0.2, k.m("101114"), Vector3(90, 0, 0), 14)
	for sz in [-0.5, 0.5]:
		k.box(Vector3(1.71, 0.55, sz), Vector3(0.06, 0.2, 0.3), k.lamp("fff0c0", 6.0))
		k.box(Vector3(-1.71, 0.55, sz), Vector3(0.06, 0.18, 0.3), k.lamp("ff2a20", 5.0))
	k.at = was

func roof(x: float, y: float, z: float) -> void:
	spots.roofs.append(Vector3(x, y, z))

func water_tank(p: Vector3, s := 1.0) -> void:
	var wood = k.m("6a4a34", {"mode": 10, "grid": Vector4(0.22, 1, 1, 1)})
	for a in 4:
		var d := Vector3(cos(a * PI / 2 + 0.78), 0, sin(a * PI / 2 + 0.78)) * 0.75 * s
		k.rod(p + d, p + d + Vector3(0, 1.2 * s, 0), 0.07 * s, k.m("2a2c34"))
	k.cyl(p + Vector3(0, 1.2 * s, 0), 0.95 * s, 0.9 * s, 1.5 * s, wood)
	k.cyl(p + Vector3(0, 2.7 * s, 0), 1.05 * s, 0.05, 0.7 * s, k.m("4a4c56", {"metal": 0.4, "rough": 0.6}))

func tower_tank(x: float, z: float, h: float) -> void:
	var leg = k.m("5a5560", {"metal": 0.4})
	for a in 4:
		var d := Vector3(cos(a * PI / 2 + 0.78), 0, sin(a * PI / 2 + 0.78))
		k.rod(Vector3(x, 0, z) + d * 4.2, Vector3(x, h - 5, z) + d * 2.8, 0.22, leg)
	for y in [5.0, 9.5]:
		k.rod(Vector3(x - 2.6, y, z + 2.6), Vector3(x + 2.6, y, z + 2.6), 0.12, leg)
		k.rod(Vector3(x - 2.7, y - 4, z + 2.7), Vector3(x + 2.5, y, z + 2.5), 0.08, leg)
		k.rod(Vector3(x + 2.7, y - 4, z + 2.7), Vector3(x - 2.5, y, z + 2.5), 0.08, leg)
	k.cyl(Vector3(x, h - 5, z), 3.6, 3.6, 5.0, k.m("9a5a48", {"mode": 10, "grid": Vector4(0.5, 1, 1, 1)}), Vector3.ZERO, 28)
	for y in [0.4, 2.3, 4.3]:
		k.cyl(Vector3(x, h - 5 + y, z), 3.66, 3.66, 0.14, leg, Vector3.ZERO, 28)
	k.cyl(Vector3(x, h, z), 4.0, 0.1, 2.4, k.m("4d5563", {"mode": 8}), Vector3.ZERO, 28)
	k.ball(Vector3(x, h + 2.5, z), 0.18, k.lamp("ff3020", 7.0))
	spots.red.append(Vector3(x, h + 2.5, z))

## A block of flats / an office: facade with windows, cornice, plinth, things on the roof.
func block(x: float, z: float, w: float, h: float, d: float, o: Dictionary = {}) -> void:
	var wall: String = o.get("wall", "4a4e66")
	var trim: String = o.get("trim", "6d718a")
	var ph := {"mode": 2, "ext": Vector3(w, h, d), "b": trim, "lit": 0.5, "seed": rf(0, 50)}
	for q in ["grid", "lit", "lit_a", "lit_b", "lit_c", "shop", "lit_k", "glass", "grime"]:
		if o.has(q):
			ph[q] = o[q]
	var t = k.m(trim, {"rough": 0.85, "grime": 0.7})
	k.box(Vector3(x, 0, z), Vector3(w, h, d), k.m(wall, ph))
	match o.get("style", "cornice"):
		"cornice":
			k.box(Vector3(x, h - 0.15, z), Vector3(w + 0.5, 0.3, d + 0.5), t)
			k.box(Vector3(x, h + 0.15, z), Vector3(w + 0.2, 0.35, d + 0.2), t)
		"slab":
			var n := maxi(1, int(h / 4.0))
			for i in range(1, n + 1):
				k.box(Vector3(x, h * i / n - 0.1, z), Vector3(w + 0.22, 0.2, d + 0.22), t)
			k.box(Vector3(x, h, z), Vector3(w + 0.1, 0.3, d + 0.1), t)
		"ribs":
			var c := int(maxf(2.0, round(w / 1.7)))
			for i in c + 1:
				k.box(Vector3(x - w / 2 + w * i / c, 0, z + d / 2 + 0.08), Vector3(0.22, h + 0.4, 0.3), t)
			k.box(Vector3(x, h, z), Vector3(w + 0.3, 0.4, d + 0.3), t)
		"setback":
			k.box(Vector3(x, h, z), Vector3(w + 0.3, 0.3, d + 0.3), t)
			var w2 := w * 0.66
			var h2 := h * 0.22
			var ph2 := ph.duplicate()
			ph2.ext = Vector3(w2, h2, d * 0.7)
			ph2.shop = 0.0
			k.box(Vector3(x, h, z), Vector3(w2, h2, d * 0.7), k.m(wall, ph2))
			k.box(Vector3(x, h + h2, z), Vector3(w2 + 0.3, 0.3, d * 0.7 + 0.3), t)
	if float(o.get("shop", 0.0)) > 0.0:
		k.box(Vector3(x, float(o.shop), z), Vector3(w + 0.35, 0.18, d + 0.35), t)
	var top := h + 0.35 + (h * 0.22 if o.get("style", "") == "setback" else 0.0)
	match o.get("roof", ""):
		"tank":
			water_tank(Vector3(x + w * 0.16, top, z), minf(1.2, w / 6.0))
		"ac":
			for i in 3:
				k.box(Vector3(x - w * 0.24 + i * w * 0.24, top, z + rf(-1, 0.6)), Vector3(rf(0.8, 1.3), rf(0.5, 1.0), 1.0), k.m("7d828e", {"mode": 7, "grid": Vector4(0.16, 1, 1, 1)}))
		"mast":
			k.rod(Vector3(x, top, z), Vector3(x, top + 4.6, z), 0.09, k.m("2a2c34"))
			k.rod(Vector3(x - 0.6, top + 2.6, z), Vector3(x + 0.6, top + 2.6, z), 0.05, k.m("2a2c34"))
			k.ball(Vector3(x, top + 4.7, z), 0.17, k.lamp("ff3020", 7.0))
			spots.red.append(Vector3(x, top + 4.7, z))
		"stair":
			k.box(Vector3(x - w * 0.24, top, z - 0.4), Vector3(1.8, 1.5, 1.8), k.m(wall))
	if o.get("mark", false):
		roof(x, h + 0.35, z + d / 2)

## Hills far away as one cut-out.
func hills(z: float, h: float, c: String, seed_: float, rough := 0.3) -> void:
	var pts := PackedVector2Array([Vector2(-520, -5)])
	for i in 261:
		var x := -520.0 + i * 4.0
		pts.append(Vector2(x, h * (0.55 + 0.3 * sin(x * 0.021 + seed_) + 0.2 * sin(x * 0.047 + seed_ * 2.3) + rough * 0.12 * sin(x * 0.17 + seed_))))
	pts.append(Vector2(520, -5))
	k.slab(pts, 1.0, Vector3(0, 0, z), k.m(c, {"rough": 1.0}))

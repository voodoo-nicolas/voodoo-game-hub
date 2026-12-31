extends "res://cities.gd"
## The towns of missions 7-12 (owner 2026-12-30: "more levels"), pictures city6..city11. Same rules as cities.gd:
## x -90..90, y up, z = 0 is the line the guns stand on, + z comes towards you. No models from outside: all built here.
## More spots than the first six towns: "flare" = a flame that always burns there (the refinery's stacks).

const LOOK_WAR := [
	{"sun": Vector3(-26, 52, 0), "sun_c": Color("ffc886"), "sun_k": 2.5, "ambient": 0.8, "top": Color("5a7ab0"), "horizon": Color("f0c890"), "below": Color("6a4c34"),
		"fog": Color("f2c078"), "fog_from": 50.0, "fog_to": 560.0, "back": Color("f0c080"), "emit": 0.4, "mist": 0.3, "ao": 1.0},
	{"sun": Vector3(-24, -50, 0), "sun_c": Color("ffd2c0"), "sun_k": 1.7, "ambient": 0.85, "top": Color("5a7cc0"), "horizon": Color("c0c8e8"), "below": Color("7a8cb0"),
		"fog": Color("a8b8e0"), "fog_from": 60.0, "fog_to": 760.0, "back": Color("a8b8e0"), "emit": 0.45, "mist": 0.3, "ao": 1.0},
	{"sun": Vector3(-30, 150, 0), "sun_c": Color("ff7a3a"), "sun_k": 1.6, "ambient": 0.5, "top": Color("2c2440"), "horizon": Color("8a3a34"), "below": Color("2a1a20"),
		"fill": Vector3(-34, -40, 0), "fill_c": Color("8a90d0"), "fill_k": 0.6,
		"fog": Color("5a2430"), "fog_from": 60.0, "fog_to": 700.0, "back": Color("5a2430"), "emit": 0.55, "mist": 0.3, "ao": 1.0},
	{"sun": Vector3(-44, 34, 0), "sun_c": Color("a8bcff"), "sun_k": 0.8, "ambient": 0.55, "top": Color("202c58"), "horizon": Color("4a5480"), "below": Color("1a1e30"),
		"fog": Color("2e3868"), "fog_from": 20.0, "fog_to": 520.0, "back": Color("2e3868"), "emit": 0.42, "mist": 0.25, "ao": 1.0},
	{"sun": Vector3(-28, -58, 0), "sun_c": Color("9fe0e0"), "sun_k": 1.0, "ambient": 0.6, "top": Color("1c4a56"), "horizon": Color("4a8a8a"), "below": Color("14282e"),
		"fog": Color("2c6066"), "fog_from": 50.0, "fog_to": 800.0, "back": Color("2c6066"), "emit": 0.45, "mist": 0.25, "ao": 1.0},
	{"sun": Vector3(-14, 118, 0), "sun_c": Color("ffc070"), "sun_k": 2.0, "ambient": 0.6, "top": Color("243c60"), "horizon": Color("d0905a"), "below": Color("222434"),
		"fill": Vector3(-40, -30, 0), "fill_c": Color("8ab0e8"), "fill_k": 0.55,
		"fog": Color("b87850"), "fog_from": 20.0, "fog_to": 430.0, "back": Color("c08050"), "emit": 0.42, "mist": 0.4, "ao": 1.0},
]

func make(kit, i: int) -> void:
	k = kit
	r = k.rng
	spots["flare"] = []
	call(["_dunes", "_frozen", "_volcano", "_airport", "_rockets", "_last"][i - 6])

## A flat lookout deck over a roof no gun could stand on. Narrow phones show only the middle of a town, and every
## quarter of the screen needs a roof for a gun (engine: place_roofs), so the middle has them close together.
func _deck(x: float, y: float, z: float, w: float, c: String) -> void:
	if absf(x) > (46.0 if w < 6.0 else 100.0):
		return
	var m = k.m(c, {"mode": 10, "grid": Vector4(0.4, 1, 1, 1), "grime": 0.6})
	k.box(Vector3(x, y, z), Vector3(w, 0.4, 5.0), m)
	for s in [-1.0, 1.0]:
		for q in [-1.9, 1.9]:
			k.rod(Vector3(x + s * w * 0.42, y - 3.4, z + q), Vector3(x + s * w * 0.42, y, z + q), 0.2, m, 6)
	if w < 6.0:
		roof(x, y + 0.4, z + 2.0)
	else:                                                        # a long deck: a gun can stand at either end
		roof(x - w * 0.27, y + 0.4, z + 2.0)
		roof(x + w * 0.27, y + 0.4, z + 2.0)

## A ladder of thin rings and a rail: makes a cylinder read as a tank or a column.
func _rings(p: Vector3, rad: float, ys: Array, mat) -> void:
	for y in ys:
		k.cyl(p + Vector3(0, y, 0), rad, rad, 0.16, mat, Vector3.ZERO, 28)

func _rock(p: Vector3, s: float, c: String) -> void:
	k.ball(p, s, k.m(c, {"mode": 9, "rough": 1.0, "grime": 0.8}), Vector3(rf(1.0, 1.5), rf(0.6, 0.95), 1.0), Vector3(rf(-20, 20), rf(0, 180), rf(-15, 15)))

## Mountains: cones with their own noise, snow (or anything) from a height up.
func _peak(x: float, z: float, h: float, wide: float, rock, cap, from := 0.55) -> void:
	var seg := 22
	var hh := func(a: float, t: float) -> float:
		return 1.0 + 0.2 * sin(a * 3.0 + x) + 0.17 * absf(sin(a * 5.5 + z * 0.3 + t * 2.0)) - 0.08 + 0.12 * sin(t * 13.0 + a * 5.0 + x) * t
	for part in 2:
		var t0 := 0.0 if part == 0 else from
		var t1 := from + 0.03 if part == 0 else 1.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 7:
			for i in seg:
				var q: Array = []
				for o in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var a: float = TAU * ((i + o[0]) % seg) / seg
					var t: float = lerpf(t0, t1, float(j + o[1]) / 7.0)
					var rad: float = wide * pow(1.0 - t, 1.12 + 0.12 * sin(a * 4.0 + x)) * float(hh.call(a, t)) + (0.35 if part == 1 else 0.0)
					var jag: float = 0.0 if part == 0 or t > from + 0.06 else (0.05 if (i + o[0]) % 2 == 0 else -0.05)
					q.append(Vector3(x + cos(a) * rad, (t + jag) * h, z + sin(a) * rad * 0.7))
				for v in [0, 2, 1, 0, 3, 2]:
					st.add_vertex(q[v])
		st.generate_normals()
		k.put(st.commit(), Vector3.ZERO, rock if part == 0 else cap)

func _pine(x: float, z: float, h: float, y := 0.0, snow := true) -> void:
	k.cyl(Vector3(x, y, z), 0.2, 0.16, h * 0.25, k.m("4a3426"), Vector3.ZERO, 8)
	var g = k.m(pick(["2a4a40", "24433c", "305246"]), {"rough": 1.0})
	var s = k.m("eaf2fa", {"rough": 0.8, "grime": 0.1})
	for i in 4:
		var w := h * (0.27 - i * 0.055)
		var yy := y + h * (0.14 + i * 0.2)
		k.cyl(Vector3(x, yy, z), w, w * 0.18, h * 0.3, g, Vector3(0, i * 25, 0), 9)
		if snow:
			k.cyl(Vector3(x, yy + h * 0.075, z), w * 0.78, w * 0.12, h * 0.24, s, Vector3(0, i * 25 + 12, 0), 7)

func _palm(x: float, z: float, h: float) -> void:
	var bark = k.m("6a4e34", {"rough": 1.0})
	var lean := rf(-0.9, 0.9)
	var last := Vector3(x, 0, z)
	for i in 5:
		var t := (i + 1) / 5.0
		var p := Vector3(x + lean * t * t * 1.6, h * t, z)
		k.rod(last, p, 0.24 - 0.02 * i, bark, 8)
		last = p
	var g = k.m("3a6a34", {"rough": 0.9})
	for i in 9:
		var a := TAU * i / 9.0 + rf(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a) * 0.8)
		var m := last + d * 1.7 + Vector3(0, 0.55, 0)
		k.wing(last, 0.5, m, 0.7, 0.05, g)
		k.wing(m, 0.7, last + d * 3.1 + Vector3(0, -0.75, 0), 0.12, 0.05, g)
	k.ball(last + Vector3(0.1, -0.25, 0.2), 0.26, k.m("5a3a20"))

# ---------- 6: Dune Refinery ----------

func _sand(x: float, z: float) -> float:
	if z > -13.0:
		return 0.0
	var t := clampf((-13.0 - z) / 70.0, 0.0, 1.0)
	var d := absf(sin(x * 0.022 + z * 0.018 + 0.6 * sin(z * 0.03)))
	return t * (11.0 * pow(1.0 - d, 1.6) + 5.0 * sin(x * 0.014 + 2.0) + 4.0) + maxf(0.0, -z - 120.0) * 0.03

func _dunes() -> void:
	plane(-260, 260, -420, 118, -0.02, k.m("d9a860", {"mode": 6, "b": "b07c3e", "rough": 1.0, "grime": 0.0}), _sand, 110, 120)
	hills(-440, 34, "b0785a", 2.1, 1.6)
	hills(-400, 20, "c08a60", 5.2, 1.0)
	var steel = k.m("b8bcc0", {"metal": 0.7, "rough": 0.35, "grime": 0.6})
	var rust = k.m("a05a34", {"metal": 0.3, "rough": 0.7, "grime": 0.9})
	var ink = k.m("33302e", {"metal": 0.5, "rough": 0.5})
	var warm = k.lamp("ffc870", 4.0)
	# Behind: the cracking towers, their platforms and lamps, pipes from one to the next.
	var tops: Array = []
	for q in [[-70, 24, 2.3], [-61, 17, 1.8], [-38, 28, 2.6], [-30, 20, 1.7], [-6, 23, 2.2], [3, 31, 2.7], [12, 19, 1.8], [36, 26, 2.4], [45, 18, 1.8], [66, 29, 2.6], [76, 20, 1.9]]:
		var p := Vector3(q[0], 0, -26 + rf(-3, 3))
		var h: float = q[1]
		var rad: float = q[2]
		k.cyl(p, rad, rad, h, steel if int(h) % 2 else rust, Vector3.ZERO, 28)
		k.dome(p + Vector3(0, h, 0), rad, rad * 0.7, steel)
		for j in int(h / 5.0):
			var y := 4.0 + j * 5.0
			k.cyl(p + Vector3(0, y, 0), rad + 0.9, rad + 0.9, 0.18, ink, Vector3.ZERO, 24)
			for a in 7:
				var d := Vector3(cos(a * 0.9), 0, sin(a * 0.9))
				k.rod(p + d * (rad + 0.8) + Vector3(0, y, 0), p + d * (rad + 0.8) + Vector3(0, y + 1.0, 0), 0.05, ink, 5)
				if a % 2 == 0:
					k.ball(p + d * (rad + 0.85) + Vector3(0, y + 1.1, 0), 0.16, warm)
		k.rod(p + Vector3(rad + 0.3, 0, 1), p + Vector3(rad + 0.3, h, 1), 0.16, ink)
		tops.append(p + Vector3(0, h * 0.7, rad))
	for i in tops.size() - 1:
		var a: Vector3 = tops[i]
		var b: Vector3 = tops[i + 1]
		if absf(a.x - b.x) < 14.0:
			var y2 := minf(a.y, b.y)
			for o in [0.0, 0.7]:
				k.rod(Vector3(a.x, y2 - o, a.z), Vector3(b.x, y2 - o, b.z), 0.2, steel if o == 0.0 else rust)
	for q in [[-50, 33], [22, 36], [57, 31]]:                     # the flare stacks
		k.cyl(Vector3(q[0], 0, -30), 0.75, 0.5, q[1], rust, Vector3.ZERO, 14)
		for a in 3:
			var d2 := Vector3(cos(a * 2.1 + 0.4), 0, sin(a * 2.1 + 0.4)) * 5.0
			k.rod(Vector3(q[0], q[1] * 0.8, -30), Vector3(q[0], 0, -30) + d2, 0.07, ink, 5)
		for y in [0.3, 0.55, 0.8]:
			k.cyl(Vector3(q[0], q[1] * y, -30), 0.85, 0.85, 0.7, k.m("e8e0d0"), Vector3.ZERO, 14)
		k.cyl(Vector3(q[0], q[1], -30), 0.8, 0.95, 0.8, ink)
		k.ball(Vector3(q[0], q[1] + 0.8, -30), 0.5, k.lamp("ffa040", 7.0))
		spots.flare.append(Vector3(q[0], q[1] + 0.6, -30))
		light(Vector3(q[0], q[1] + 2, -27), "ff9040", 14.0, 2.0)
	for i in 5:                                                  # round tanks in the second row
		var bx := -84.0 + i * 41.0
		k.ball(Vector3(bx, 6.2, -20), 4.4, k.m("e6e2d8", {"rough": 0.4, "metal": 0.2, "grime": 0.6}))
		for a in 8:
			var d3 := Vector3(cos(a * PI / 4), 0, sin(a * PI / 4)) * 4.0
			k.rod(Vector3(bx, 0, -20) + d3, Vector3(bx, 5.6, -20) + d3, 0.18, ink, 6)
		k.cyl(Vector3(bx, 6.1, -20), 4.5, 4.5, 0.25, rust, Vector3.ZERO, 30)
	# The front row: storage tanks with flat lids, sun-baked block houses, a pump jack or two.
	var x := -92.0
	var n := 0
	while x < 92.0:
		if n % 3 == 1:
			var rad2 := rf(4.4, 5.2)
			var h2 := rf(9.5, 12.0)
			var c := Vector3(x + rad2, 0, -8.5)
			k.cyl(c, rad2, rad2, h2, k.m(pick(["e0d6c0", "d0c4ac", "c8b090"]), {"mode": 7, "b": "9a5a34", "grid": Vector4(0.9, 1, 1, 1), "metal": 0.25, "rough": 0.55, "grime": 0.7}), Vector3.ZERO, 40)
			_rings(c, rad2 + 0.1, [0.1, h2 * 0.35, h2 * 0.68, h2 - 0.1], rust)
			k.cyl(c + Vector3(0, h2, 0), rad2 + 0.15, rad2 * 0.9, 0.35, steel, Vector3.ZERO, 40)
			for a in 15:                                         # stairs that wind up the side
				var an := 0.35 + a * 0.16
				k.box(c + Vector3(cos(an) * (rad2 + 0.4), h2 * a / 15.0, sin(an) * (rad2 + 0.4)), Vector3(0.9, 0.12, 0.7), ink, Vector3(0, -rad_to_deg(an), 0))
			roof(c.x, h2 + 0.35, -8.5 + rad2 * 0.8)
			x += rad2 * 2.0 + rf(0.6, 1.4)
		else:
			var w := rf(7.0, 9.6)
			var h3 := rf(7.6, 8.8) if n % 3 == 0 else rf(10.5, 13.5)
			var wall: String = pick(["d8b488", "c89a68", "e0c49a", "b98458"])
			k.box(Vector3(x + w / 2, 0, -8.5), Vector3(w, h3, 8), k.m(wall, {"mode": 2, "ext": Vector3(w, h3, 8), "grid": Vector4(2.1, 2.7, 0.3, 0.42), "lit": 0.5, "b": "8a5a3a", "lit_k": 1.4, "seed": rf(0, 60), "grime": 0.8}))
			var tr = k.m(wall, {"grime": 0.8})
			for e in [[0.0, 4.1, w + 0.3, 0.5], [0.0, -4.1, w + 0.3, 0.5]]:
				k.box(Vector3(x + w / 2, h3, -8.5 + e[1]), Vector3(e[2], 0.7, e[3]), tr)
			for s in [-1.0, 1.0]:
				k.box(Vector3(x + w / 2 + s * w / 2, h3, -8.5), Vector3(0.5, 0.7, 8.2), tr)
			for i in int(w / 1.3):                               # beam ends under the roof
				k.cyl(Vector3(x + 0.8 + i * 1.3, h3 - 0.8, -4.5), 0.14, 0.14, 0.6, k.m("5a3a24"), Vector3(90, 0, 0), 8)
			k.box(Vector3(x + w / 2, 2.7, -3.7), Vector3(w * 0.7, 0.1, 1.9), k.m(pick(["b8442c", "2f6a6a", "d09a34"])), Vector3(16, 0, 0))
			if n % 3 == 2:
				roof(x + w / 2, h3 + 0.6, -4.5)
			else:
				if absf(x + w * 0.3) < 46.0:
					roof(x + w * 0.3, h3 + 0.6, -4.5)
				else:
					water_tank(Vector3(x + w * 0.3, h3 + 0.4, -9), 0.8)
				k.dome(Vector3(x + w * 0.72, h3, -8.5), 1.9, 1.7, k.m("e8dcc4", {"grime": 0.6}))
			light(Vector3(x + w / 2, 1.8, -3.0), "ffc070", 6.0, 1.3)
			x += w + rf(0.3, 1.2)
		n += 1
	# Pipes on trestles in front, then the sand track.
	for i in 23:
		k.box(Vector3(-99 + i * 9.0, 0, 9.5), Vector3(0.4, 1.4, 2.6), ink)
	for q in [[8.8, 1.75, 0.42, "c8c4b8"], [9.8, 1.7, 0.36, "b06a34"], [10.6, 1.65, 0.28, "8a9aa0"]]:
		k.rod(Vector3(-110, q[1], q[0]), Vector3(110, q[1], q[0]), q[2], k.m(q[3], {"metal": 0.5, "rough": 0.45, "grime": 0.8}), 14)
	plane(-260, 260, 22, 44, 0.03, k.m("b8884c", {"mode": 6, "rough": 1.0, "grime": 0.0}))
	for z in [27.0, 37.0]:
		plane(-260, 260, z, z + 2.6, 0.05, k.m("94683a", {"mode": 6, "rough": 1.0, "grime": 0.0}))
	for i in 9:
		_palm(-84 + i * 21.0 + rf(-3, 3), 14.5, rf(5.5, 7.5))
	for i in 12:
		_rock(Vector3(rf(-95, 95), 0.1, rf(52, 80)), rf(0.6, 1.6), "b88a5a")
	for q in [[-40, 17], [52, 18]]:
		car(q[0], q[1], "c8b48a", q[0] < 0)
	for q in [[-58, -14.0], [87, -14.0]]:                        # pump jacks
		_pumpjack(q[0], 50.0)

func _pumpjack(x: float, z: float) -> void:
	var g = k.m("c2452c", {"rough": 0.5, "metal": 0.3})
	var ink = k.m("2a2a2e", {"metal": 0.5})
	k.box(Vector3(x, 0, z), Vector3(7.0, 0.4, 2.0), ink)
	for s in [-0.8, 0.8]:
		k.rod(Vector3(x - 1.2, 0.3, z + s), Vector3(x, 4.4, z), 0.16, g)
		k.rod(Vector3(x + 1.2, 0.3, z + s), Vector3(x, 4.4, z), 0.16, g)
	k.rod(Vector3(x - 3.6, 3.7, z), Vector3(x + 3.4, 5.1, z), 0.32, g)
	k.ball(Vector3(x + 3.6, 4.9, z), 0.8, g, Vector3(0.7, 1.4, 0.6))
	k.rod(Vector3(x + 3.9, 4.6, z), Vector3(x + 3.9, 0.3, z), 0.06, ink)
	k.cyl(Vector3(x - 3.2, 1.4, z - 0.4), 1.1, 1.1, 0.8, ink, Vector3(90, 0, 0))

# ---------- 7: Frozen Pass ----------

func _snow(x: float, z: float) -> float:
	if z > -13.0:
		return 0.0
	var t := clampf((-13.0 - z) / 80.0, 0.0, 1.0)
	return t * (6.0 + 5.0 * sin(x * 0.03 + 0.7) + 2.5 * sin(x * 0.07 + z * 0.04)) + maxf(0.0, -z - 90.0) * 0.05

func _frozen() -> void:
	var snow = k.m("dfe9f6", {"mode": 6, "rough": 0.85, "grime": 0.0})
	plane(-300, 300, -460, 118, -0.02, snow, _snow, 100, 110)
	var rock = k.m("5c6a88", {"mode": 9, "rough": 1.0, "grime": 0.9})
	var rock2 = k.m("6e7c9a", {"mode": 9, "rough": 1.0, "grime": 0.8})
	var cap = k.m("f2f7ff", {"rough": 0.7, "grime": 0.05})
	for q in [[-250, -420, 120, 130], [-150, -400, 92, 105], [-60, -430, 138, 135], [40, -410, 96, 110], [130, -430, 126, 130], [230, -400, 100, 120]]:
		_peak(q[0], q[1], q[2], q[3], rock2, cap, 0.42)
	for q in [[-130, -190, 38, 46], [-72, -205, 50, 54], [92, -200, 46, 52], [150, -185, 34, 44]]:
		_peak(q[0], q[1], q[2], q[3], rock, cap, 0.5)
	for i in 120:
		var tx := rf(-140, 140)
		var tz := rf(-130, -22)
		_pine(tx, tz, rf(5.0, 9.0), _snow(tx, tz) - 0.3)
	# The radar station on the ridge, and the cable car over the valley.
	var con = k.m("a8b0c0", {"mode": 9, "grime": 0.6})
	var ink = k.m("2a3040", {"metal": 0.5})
	for q in [[-46, -52, 5.2], [31, -58, 6.0]]:
		var y := _snow(q[0], q[1])
		k.cyl(Vector3(q[0], y - 1, q[1]), 5.4, 5.0, 8, con, Vector3.ZERO, 8)
		k.box(Vector3(q[0], y + 4.2, q[1] + 4.9), Vector3(6.0, 1.0, 0.3), k.lamp("ffd890", 1.8))
		k.ball(Vector3(q[0], y + 9.6, q[1]), q[2], k.m("eef2f8", {"mode": 3, "b": "c8d2e2", "grid": Vector4(1.6, 1.4, 0, 0), "rough": 0.5, "grime": 0.2}))
		k.ball(Vector3(q[0], y + 9.8 + q[2], q[1]), 0.3, k.lamp("ff3020", 7.0))
		spots.red.append(Vector3(q[0], y + 9.8 + q[2], q[1]))
	var a := Vector3(-96, 24, -34)
	var b := Vector3(96, 33, -46)
	for p in [Vector3(-52, 0, 0), Vector3(2, 0, 0), Vector3(58, 0, 0)]:
		var t2: float = (p.x + 96.0) / 192.0
		var c := a.lerp(b, t2)
		for s in [-1.6, 1.6]:
			k.rod(Vector3(c.x + s, _snow(c.x, c.z) - 1, c.z), Vector3(c.x + s * 0.3, c.y, c.z), 0.26, ink)
		for j in 5:
			k.rod(Vector3(c.x - 1.4 + j * 0.2, 4 + j * 4.0, c.z), Vector3(c.x + 1.4 - j * 0.2, 6 + j * 4.0, c.z), 0.1, ink, 5)
		k.box(Vector3(c.x, c.y, c.z), Vector3(1.0, 0.5, 4.0), ink)
	k.rod(a, b, 0.1, ink, 6)
	k.rod(a + Vector3(0, 0, 3), b + Vector3(0, 0, 3), 0.1, ink, 6)
	for t3 in [0.17, 0.38, 0.6, 0.83]:
		var p2 := a.lerp(b, t3) + Vector3(0, 0, 3)
		k.rod(p2, p2 - Vector3(0, 1.6, 0), 0.08, ink, 6)
		k.box(p2 - Vector3(0, 4.3, 0), Vector3(3.6, 2.7, 2.4), k.m("c8382c", {"rough": 0.4}))
		k.box(p2 - Vector3(0, 3.2, -1.24), Vector3(3.2, 1.2, 0.06), k.lamp("ffe0a0", 2.0))
	# The front row: chalets under deep snow, bunkers with flat tops.
	var x := -92.0
	var n := 0
	while x < 92.0:
		if n % 2 == 0:
			var w := rf(8.4, 10.6)
			var h := rf(4.6, 6.0)
			var wood = k.m(pick(["7a4c30", "8a5a38", "64402c"]), {"mode": 10, "grid": Vector4(0.4, 1, 1, 1)})
			k.box(Vector3(x + w / 2, 0, -8.5), Vector3(w, 2.2, 7.4), k.m("9aa2b0", {"mode": 9}))
			k.box(Vector3(x + w / 2, 2.2, -8.5), Vector3(w, h - 2.2, 7.4), wood)
			k.gable(Vector3(x + w / 2, h, -8.5), w - 0.4, 7.4, 4.2, k.m("5a4438", {"mode": 8}), wood, false)
			for s in [-1.0, 1.0]:                                # a thick white blanket over the roof
				var g: Node3D = k.group(Vector3(x + w / 2 + s * w * 0.27, h + 2.35, -8.5), Vector3(0, 0, -s * rad_to_deg(atan2(4.2, w / 2))))
				var was = k.at
				k.at = g
				k.box(Vector3(0, 0, 0), Vector3(Vector2(w / 2, 4.2).length() + 0.9, 0.6, 8.6), cap)
				k.at = was
			for i in 3:
				for j in 2:
					if j == 1 and i != 1:
						continue
					k.box(Vector3(x + w * (0.24 + i * 0.26), 2.8 + j * 2.8, -4.74), Vector3(1.25, 1.4, 0.1), k.lamp("ffc870", 2.2))
			k.box(Vector3(x + w / 2, 2.3, -4.2), Vector3(w * 0.9, 0.16, 1.4), wood)
			for i in int(w / 0.7):
				k.box(Vector3(x + 0.7 + i * 0.68, 2.4, -3.6), Vector3(0.1, 0.9, 0.1), wood)
			k.box(Vector3(x + w * 0.76, h + 1.4, -9.5), Vector3(1.0, 3.6, 1.0), k.m("8a8e9a", {"mode": 9}))
			k.box(Vector3(x + w * 0.76, h + 5.0, -9.5), Vector3(1.3, 0.35, 1.3), cap)
			spots.smoke.append(Vector3(x + w * 0.76, h + 5.6, -9.5))
			_deck(x + w * 0.42, h + 4.5, -7.5, 4.6, "6a4630")
			light(Vector3(x + w / 2, 2.6, -2.6), "ffc070", 7.0, 1.6)
			x += w + rf(0.8, 1.8)
		else:
			var w2 := rf(7.4, 9.0)
			var h2 := rf(10.0, 14.5)
			k.box(Vector3(x + w2 / 2, 0, -9), Vector3(w2, h2, 8), k.m(pick(["8894aa", "7c88a0"]), {"mode": 2, "ext": Vector3(w2, h2, 8), "grid": Vector4(1.7, 2.4, 0.46, 0.34), "lit": 0.55, "b": "c4ccdc", "lit_k": 1.5, "seed": rf(0, 60)}))
			k.box(Vector3(x + w2 / 2, h2, -9), Vector3(w2 + 0.6, 0.5, 8.6), con)
			k.box(Vector3(x + w2 / 2, h2 + 0.4, -10.5), Vector3(w2 + 0.3, 0.5, 5.2), cap)
			for i in 9:
				k.cyl(Vector3(x + 0.4 + i * (w2 - 0.8) / 8.0, h2 + 0.05, -4.8), 0.13, 0.01, rf(0.5, 1.5), k.m("d8f0ff", {"rough": 0.1}), Vector3(180, 0, 0), 6)
			roof(x + w2 / 2, h2 + 0.5, -5.0)
			x += w2 + rf(0.8, 1.8)
		n += 1
	# Trodden snow, a ploughed road, banks, firs, lamps.
	plane(-300, 300, 20, 42, 0.05, k.m("9aa6bc", {"mode": 6, "rough": 0.6, "grime": 0.4}))
	for z in [18.5, 43.5]:
		for i in 60:
			k.ball(Vector3(-118 + i * 4.0 + rf(-1, 1), -0.1, z + rf(-0.5, 0.5)), rf(1.6, 2.6), cap, Vector3(1.6, 0.5, 0.8))
	for i in 15:
		lamp_post(-84 + i * 12.0, 9.0, 4.8, "ffd890", false)
	for i in 10:
		_pine(-90 + i * 20.0 + rf(-2, 2), 13.0, rf(5.0, 7.0))
	for i in 14:
		_pine(rf(-100, 100), rf(58, 84), rf(5.0, 8.0))
	for q in [[-26, "c8382c"], [47, "d8a030"]]:
		car(q[0], 28.0, q[1], q[0] < 0)

# ---------- 8: Volcano Island ----------

## Lava from high to low on a mountain's side: bright and narrow at first, wider, darker and broken as it cools.
func _stream(shape: Callable, a0: float, from: float, to: float, wide: float, cool: Array, drift := 0.0) -> void:
	var last := Vector3.ZERO
	var n := int(130 * (from - to)) + 8
	for i in n + 1:
		var u := float(i) / n
		var t := lerpf(from, to, u)
		var a: float = a0 + drift * u + 0.035 * sin(t * 17.0 + a0 * 5.0) + 0.018 * sin(t * 41.0 + a0 * 9.0)
		var p: Vector3 = shape.call(a, t) + Vector3(0, 0.25, 0.5)
		if i > 0:
			var w: float = wide * (0.5 + 0.7 * u) * (0.8 + 0.3 * sin(i * 0.9 + a0 * 7.0)) * (1.0 - 0.75 * smoothstep(0.85, 1.0, u))
			k.rod(last, p, w, cool[clampi(int(u * 4.2 + rf(-0.35, 0.35)), 0, 4)], 7)
			k.ball(p, w, cool[clampi(int(u * 4.2 + rf(-0.35, 0.35)), 0, 4)], Vector3(1, 1, 0.8))
		last = p

func _volcano() -> void:
	plane(-420, 420, -900, -60, -1.2, k.m("1c1830", {"rough": 0.2, "metal": 0.35}))
	var ash = k.m("3a2c34", {"mode": 9, "rough": 1.0, "grime": 0.9})
	var dark_ = k.m("2a2028", {"mode": 9, "rough": 1.0, "grime": 0.9})
	# The volcano: a cone cut off at the top, ribs of old lava, a glowing rim, streams that cool on their way down.
	var cx := 26.0
	var cz := -170.0
	var H := 76.0
	var shape := func(a: float, t: float) -> Vector3:
		var rib := 0.075 * sin(a * 9.0 + 1.5 * sin(t * 5.0)) + 0.04 * sin(a * 23.0 + t * 7.0) + 0.02 * sin(a * 41.0 - t * 19.0)
		var rad := lerpf(124.0, 15.0, pow(t, 0.62)) * (1.0 + rib * (1.0 - 0.5 * t))
		return Vector3(cx + cos(a) * rad, t * H + ((2.6 * sin(a * 3.0) + 1.8 * sin(a * 8.0)) * smoothstep(0.85, 1.0, t)), cz + sin(a) * rad * 0.55)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for j in 40:
		for i in 220:
			var q: Array = []
			for o in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				q.append(shape.call(TAU * ((i + o[0]) % 220) / 220.0, float(j + o[1]) / 40.0))
			for v in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[v])
	st.generate_normals()
	k.put(st.commit(), Vector3.ZERO, ash)
	k.ball(Vector3(cx, H - 2.5, cz), 14.0, k.lamp("ffa030", 4.0), Vector3(1, 0.2, 0.5))
	light(Vector3(cx, H + 6, cz + 14), "ff7a30", 80.0, 7.0)
	var cool := [k.lamp("ffc050", 4.0), k.lamp("ff8a20", 3.4), k.lamp("ff5a14", 2.6), k.lamp("e03a10", 1.8), k.lamp("a02410", 1.1)]
	for s in [[1.38, 0.10, 1.25], [1.72, 0.34, 0.85], [1.12, 0.42, 0.75], [2.05, 0.5, 0.6], [1.55, 0.55, 0.5], [0.86, 0.6, 0.5], [2.4, 0.66, 0.4]]:   # angle, how far down, width
		_stream(shape, s[0], 0.99, s[1], s[2], cool)
		if s[1] < 0.5:                                           # arms that leave the stream
			_stream(shape, s[0] + 0.03, 0.62, float(s[1]) + 0.12, s[2] * 0.55, cool, 0.16)
			_stream(shape, s[0] - 0.02, 0.45, float(s[1]) + 0.04, s[2] * 0.5, cool, -0.14)
	for i in 70:                                                 # glowing cracks in the rock
		var ca := rf(0.5, 2.7)
		var ct := rf(0.12, 0.9)
		var cp: Vector3 = shape.call(ca, ct)
		var cq: Vector3 = shape.call(ca + rf(-0.02, 0.02), ct - rf(0.01, 0.03))
		k.rod(cp + Vector3(0, 0.1, 0.3), cq + Vector3(0, 0.1, 0.3), rf(0.08, 0.2), cool[r.randi_range(2, 4)], 5)
	spots.smoke.append(Vector3(cx, H + 1, cz))
	spots.smoke.append(Vector3(cx - 6, H + 1, cz))
	spots.smoke.append(Vector3(cx + 7, H + 1, cz))
	# Jungle-dark ridges in front of it.
	for q in [[-150, -96, 26, 50], [-92, -84, 20, 40], [-40, -92, 24, 46], [88, -88, 22, 44], [140, -96, 28, 52]]:
		_peak(q[0], q[1], q[2], q[3], dark_, k.m("30363a", {"mode": 9, "rough": 1.0}), 0.5)
	for i in 60:
		var tx := rf(-110, 110)
		var tz := rf(-40, -20)
		k.ball(Vector3(tx, rf(1.0, 3.0), tz), rf(2.0, 4.0), k.m(pick(["26402e", "1f3628", "2e4a34"]), {"rough": 1.0, "mode": 5, "b": "182a20"}), Vector3(1.3, 0.9, 1))
	plane(-300, 300, -78, 12, 0.0, k.m("463840", {"mode": 6, "rough": 0.95, "grime": 0.3}))
	# The front row: stone keeps with flat tops, stilt houses under thatch.
	var x := -92.0
	var n := 0
	while x < 92.0:
		if n % 2 == 0:
			var w := rf(7.0, 9.0)
			var h := rf(10.5, 15.0)
			var stone = k.m(pick(["6a5a60", "74626a", "5e5058"]), {"mode": 9, "grime": 0.9})
			k.cyl(Vector3(x + w / 2, 0, -8.5), w * 0.76, w * 0.66, h, stone, Vector3(0, 0, 0), 4)
			k.box(Vector3(x + w / 2, h, -8.5), Vector3(w * 1.02, 0.7, w * 1.02), k.m("8a787c", {"mode": 9}))
			for i in 5:
				if i % 2 == 0:
					k.box(Vector3(x + w / 2 - w * 0.42 + i * w * 0.21, h + 0.7, -8.5 + w * 0.46), Vector3(w * 0.15, 0.8, 0.5), stone)
			for j in 2:
				for i in 2:
					k.box(Vector3(x + w * (0.36 + i * 0.28), h * (0.3 + j * 0.32), -8.5 + w * 0.515 - j * 0.12), Vector3(0.8, 1.7, 0.2), k.lamp("ffb050", 2.4))
			k.box(Vector3(x + w / 2, 0, -8.5 + w * 0.53), Vector3(1.8, 2.8, 0.2), k.m("2a1a16", {"mode": 10, "grid": Vector4(0.3, 1, 1, 1)}))
			for s in [-1.0, 1.0]:
				k.rod(Vector3(x + w / 2 + s * 1.7, 0, -3.4), Vector3(x + w / 2 + s * 1.7, 2.6, -3.4), 0.12, k.m("3a2a20"), 6)
				k.ball(Vector3(x + w / 2 + s * 1.7, 2.8, -3.4), 0.34, k.lamp("ff9a30", 6.0), Vector3(0.8, 1.3, 0.8))
			light(Vector3(x + w / 2, 2.6, -2.8), "ff9a40", 8.0, 2.2)
			roof(x + w / 2, h + 0.7, -8.5 + w * 0.4)
			x += w + rf(0.8, 1.6)
		else:
			var w2 := rf(7.6, 9.4)
			var wood = k.m(pick(["7a5236", "6a4630", "86603e"]), {"mode": 10, "grid": Vector4(0.36, 1, 1, 1)})
			for i in 4:
				for z in [-11.0, -5.6]:
					k.rod(Vector3(x + 0.6 + i * (w2 - 1.2) / 3.0, 0, z), Vector3(x + 0.6 + i * (w2 - 1.2) / 3.0, 2.4, z), 0.18, wood, 7)
			k.box(Vector3(x + w2 / 2, 2.3, -8), Vector3(w2 + 0.6, 0.3, 8), wood)
			k.box(Vector3(x + w2 / 2, 2.6, -8.6), Vector3(w2 - 0.8, 3.4, 5.6), wood)
			k.gable(Vector3(x + w2 / 2, 5.8, -8.5), w2, 7.4, 4.0, k.m("a88a50", {"mode": 10, "grid": Vector4(0.16, 1, 1, 1), "rough": 1.0}), wood)
			for i in 3:
				k.box(Vector3(x + w2 * (0.27 + i * 0.23), 3.3, -5.74), Vector3(1.0, 1.5, 0.1), k.lamp("ffc060", 2.2))
			light(Vector3(x + w2 / 2, 3.4, -4.0), "ffb060", 6.0, 1.4)
			_deck(x + w2 / 2, 10.0, -7.5, 4.8, "5a3c28")
			x += w2 + rf(0.8, 1.6)
		n += 1
	# Black sand, palms, a jetty; then the sea (drawn live).
	plane(-300, 300, -4.6, 14, 0.03, k.m("4a3e44", {"mode": 6, "rough": 0.9, "grime": 0.2}))
	for i in 11:
		_palm(-88 + i * 17.5 + rf(-2, 2), 8.5, rf(6.0, 8.5))
	for i in 26:
		_rock(Vector3(-100 + i * 8.0 + rf(-2, 2), -0.3, 13.0 + rf(-0.8, 0.8)), rf(0.7, 1.7), "3a3038")
	for i in 8:
		var bx := -80 + i * 23.0
		k.rod(Vector3(bx, 0, 10.5), Vector3(bx, 3.0, 10.5), 0.1, k.m("2a1c16"), 6)
		k.ball(Vector3(bx, 3.2, 10.5), 0.3, k.lamp("ff9a30", 6.0), Vector3(0.8, 1.3, 0.8))
		light(Vector3(bx, 3.2, 11.0), "ff9040", 7.0, 1.6)
	plane(-300, 300, 14, 118, -1.5, k.m("1c1226", {"rough": 0.12, "metal": 0.4}))

# ---------- 9: Night Airport ----------

func _jetliner(x: float, z: float, s: float, stripe: String, right: bool) -> void:
	var was = k.at
	k.at = k.group(Vector3(x, 0, z), Vector3(0, 0 if right else 180, 0), s)
	var w = k.m("e8ecf2", {"rough": 0.25, "metal": 0.2, "grime": 0.3})
	var t = k.m(stripe, {"rough": 0.3})
	k.loft([[-13.0, 3.6, 0.12, 0.12], [-10.0, 3.1, 0.9, 0.9], [-7.0, 2.8, 1.35, 1.35], [8.0, 2.8, 1.4, 1.4], [10.6, 2.6, 1.05, 1.05], [12.0, 2.3, 0.3, 0.3]], w)
	k.box(Vector3(0, 2.35, 0), Vector3(17, 0.22, 2.84), t)
	for i in 20:
		for q in [-1.41, 1.41]:
			k.box(Vector3(-7.4 + i * 0.8, 3.0, q), Vector3(0.36, 0.4, 0.05), k.lamp("ffe2a0", 2.6))
	k.box(Vector3(10.6, 3.1, 0), Vector3(0.9, 0.4, 1.6), k.m("101824", {"rough": 0.1, "metal": 0.6}))
	k.wing(Vector3(-9.0, 3.6, 0), 3.0, Vector3(-12.2, 8.4, 0), 1.6, 0.3, t)
	for q in [-1.0, 1.0]:
		k.wing(Vector3(2.6, 2.2, 1.0 * q), 4.4, Vector3(-4.2, 2.9, 10.5 * q), 1.3, 0.35, w)
		k.wing(Vector3(-10.0, 3.6, 0.3 * q), 2.0, Vector3(-12.4, 3.9, 4.0 * q), 0.9, 0.2, w)
		k.loft([[-1.4, 0, 0.36, 0.36], [0.6, 0, 0.66, 0.66], [1.1, 0, 0.6, 0.6]], w).position = Vector3(1.4, 1.5, 4.2 * q)
		k.rod(Vector3(-1.2, 0.4, 1.5 * q), Vector3(-1.2, 2.0, 1.5 * q), 0.14, k.m("20242c"))
		k.cyl(Vector3(-1.2, 0.45, 1.5 * q - 0.25), 0.45, 0.45, 0.5, k.m("101114"), Vector3(90, 0, 0), 14)
	k.rod(Vector3(8.6, 0.4, 0), Vector3(8.6, 1.8, 0), 0.12, k.m("20242c"))
	k.cyl(Vector3(8.6, 0.35, -0.2), 0.35, 0.35, 0.4, k.m("101114"), Vector3(90, 0, 0), 14)
	k.ball(Vector3(-4.2, 3.1, 10.5), 0.2, k.lamp("40ff70", 6.0))
	k.at = was

func _airport() -> void:
	plane(-420, 420, -900, 118, -0.06, k.m("262c40", {"mode": 6, "rough": 0.7}))
	hills(-560, 26, "2c3660", 1.2, 1.0)
	for i in 90:                                                 # the city far behind the runways
		var h := rf(6, 26)
		k.box(Vector3(rf(-250, 250), 0, rf(-420, -360)), Vector3(rf(6, 12), h, 6), k.m("2c3458", {"mode": 2, "ext": Vector3(10, h, 6), "grid": Vector4(1.7, 2.0, 0.5, 0.5), "lit": 0.45, "lit_k": 1.4, "seed": rf(0, 90)}))
	for j in 3:                                                  # runway lights in rows, running away from us
		for i in 44:
			var z := -60.0 - j * 70.0
			k.ball(Vector3(-190 + i * 9.0, 0.5, z), 0.34 + j * 0.16, k.lamp(["fff2c0", "5a9aff", "fff2c0"][j], 5.0))
	for i in 26:
		for s in [-1.0, 1.0]:
			k.ball(Vector3(-40.0 + s * (4.5 + i * 0.2), 0.5, -300.0 + i * 9.0), 0.5, k.lamp("40ff80" if i > 22 else "fff2c0", 5.0))
	_jetliner(-68.0, -10, 0.86, "2f6fc0", true)                  # they stand in gaps of the front row
	_jetliner(66.0, -10, 0.86, "c03a34", false)
	for q in [-68.0, 66.0]:
		light(Vector3(q, 7.0, -1.0), "fff0d8", 18.0, 3.0)
	var steel = k.m("8a94a8", {"metal": 0.5, "rough": 0.4})
	var con = k.m("7c859a", {"mode": 9, "grime": 0.6})
	# The control tower.
	k.cyl(Vector3(-24, 0, -20), 3.0, 2.0, 24, k.m("aab2c4", {"mode": 9, "grime": 0.6}), Vector3.ZERO, 20)
	k.cyl(Vector3(-24, 23, -20), 2.2, 5.4, 2.6, steel, Vector3.ZERO, 24)
	k.cyl(Vector3(-24, 25.6, -20), 4.8, 5.6, 2.9, k.lamp("7fe0ff", 1.7), Vector3.ZERO, 12)
	for a in 12:
		var d := Vector3(cos(a * TAU / 12), 0, sin(a * TAU / 12))
		k.rod(Vector3(-24, 25.6, -20) + d * 4.86, Vector3(-24, 28.5, -20) + d * 5.66, 0.12, steel, 6)
	k.cyl(Vector3(-24, 28.5, -20), 6.0, 5.4, 0.7, steel, Vector3.ZERO, 24)
	k.rod(Vector3(-24, 29, -20), Vector3(-24, 34.5, -20), 0.12, steel)
	k.ball(Vector3(-24, 34.6, -20), 0.3, k.lamp("ff3020", 7.0))
	spots.red.append(Vector3(-24, 34.6, -20))
	spots.beam.append(Vector3(-24, 30.4, -20))
	# A radar on a mast.
	k.cyl(Vector3(49, 0, -22), 1.2, 0.8, 17, steel, Vector3.ZERO, 12)
	k.slab(PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(4.2, 2.6), Vector2(-4.2, 2.6)]), 0.5, Vector3(49, 17.6, -22), k.m("c8483a", {"mode": 7, "b": "a03a30", "grid": Vector4(0.6, 1, 1, 1)}), Vector3(0, 24, 0))
	k.ball(Vector3(49, 21.0, -22), 0.26, k.lamp("ff3020", 7.0))
	spots.red.append(Vector3(49, 21.0, -22))
	# The front row: the terminal's glass halls, hangars, blocks with flat roofs.
	var x := -92.0
	var n := 0
	while x < 92.0:
		for q in [-68.0, 66.0]:                                  # the jets' stands
			if x > q - 21.0 and x < q + 12.0:
				x = q + 12.4
		match n % 3:
			0:                                                   # a hangar with an arched roof and open doors
				var w := rf(13.0, 15.0)
				var pts := PackedVector2Array([Vector2(-w / 2, 0)])
				for i in 13:
					var a2 := PI - PI * i / 12.0
					pts.append(Vector2(cos(a2) * w / 2, 4.2 + sin(a2) * 4.0))
				pts.append(Vector2(w / 2, 0))
				k.slab(pts, 9, Vector3(x + w / 2, 0, -9), k.m(pick(["6a7690", "5c6a84"]), {"mode": 7, "b": "454e66", "grid": Vector4(0.7, 1, 1, 1), "metal": 0.4, "rough": 0.5, "grime": 0.5}))
				k.box(Vector3(x + w / 2, 0, -4.46), Vector3(w * 0.72, 5.2, 0.1), k.m("1a2030", {"glow": "ffd8a0", "glow_k": 0.95}))
				for s in [-1.0, 1.0]:
					k.box(Vector3(x + w / 2 + s * w * 0.24, 0, -4.3), Vector3(w * 0.2, 5.2, 0.16), k.m("8a94aa", {"mode": 7, "b": "5a6278", "grid": Vector4(0.5, 1, 1, 1)}))
				k.box(Vector3(x + w / 2, 6.0, -4.42), Vector3(4.4, 0.8, 0.1), k.lamp("5ac8ff", 2.6))
				light(Vector3(x + w / 2, 3, -1.8), "ffd090", 9.0, 2.0)
				_deck(x + w / 2, 8.9, -7.5, 8.4, "5c6880")
				x += w + rf(0.4, 1.2)
			1:                                                   # a glass hall
				var w2 := rf(12.0, 15.0)
				var h := rf(8.4, 10.0)
				k.box(Vector3(x + w2 / 2, 0, -9), Vector3(w2, h, 9), k.m("5a6684", {"mode": 2, "ext": Vector3(w2, h, 9), "grid": Vector4(1.5, 2.7, 0.88, 0.8), "lit": 0.86, "lit_a": "ffe6b0", "lit_b": "d8f0ff", "lit_c": "ffd890", "b": "aab4c8", "lit_k": 1.25, "seed": rf(0, 60)}))
				k.box(Vector3(x + w2 / 2, h, -8.4), Vector3(w2 + 1.4, 0.6, 11.4), k.m("d0d8e4", {"metal": 0.3, "rough": 0.4}))
				k.box(Vector3(x + w2 / 2, h + 0.12, -2.68), Vector3(w2 + 1.4, 0.2, 0.1), k.lamp("5ac8ff", 3.0))
				for i in 4:
					k.rod(Vector3(x + 1 + i * (w2 - 2) / 3.0, 0, -3.4), Vector3(x + 1 + i * (w2 - 2) / 3.0, h, -3.4), 0.2, steel, 8)
				light(Vector3(x + w2 / 2, 3, -2.0), "ffe0b0", 8.0, 1.8)
				roof(x + w2 * 0.3, h + 0.6, -2.9)
				roof(x + w2 * 0.75, h + 0.6, -2.9)
				x += w2 + rf(0.4, 1.2)
			2:                                                   # offices with a flat top
				var w3 := rf(7.6, 9.2)
				var h3 := rf(11.0, 15.5)
				block(x + w3 / 2, -8.5, w3, h3, 8, {"wall": pick(["4c5674", "5a6280", "465272"]), "trim": "8a94b0", "grid": Vector4(1.3, 1.6, 0.62, 0.5), "lit": 0.5, "lit_b": "cfeaff", "lit_k": 1.3, "style": "slab", "mark": true})
				x += w3 + rf(0.4, 1.2)
		n += 1
	# The apron: markings, lamps, service cars, a barrier of light.
	plane(-420, 420, -4.6, 10, 0.0, k.m("4a5066", {"mode": 6, "rough": 0.6}))
	for z in [11.0, 30.0, 58.0]:
		k.box(Vector3(0, 0.0, z), Vector3(260, 0.06, 0.4), k.m("e8c040", {"glow": "e8c040", "glow_k": 0.5}))
	for i in 34:
		k.box(Vector3(-132 + i * 8.0, 0.0, 44), Vector3(4.4, 0.05, 0.7), k.m("e8ecf2", {"glow": "e8ecf2", "glow_k": 0.4}))
		k.ball(Vector3(-132 + i * 8.0, 0.3, 14.0), 0.26, k.lamp("5a9aff", 6.0))
		k.ball(Vector3(-128 + i * 8.0, 0.3, 74.0), 0.3, k.lamp("fff2c0", 6.0))
	for i in 9:                                                  # floodlight masts
		var mx := -88 + i * 22.0
		k.rod(Vector3(mx, 0, 7.5), Vector3(mx, 7.0, 7.5), 0.12, steel)
		k.box(Vector3(mx, 6.8, 7.7), Vector3(1.8, 0.7, 0.3), k.lamp("fff6e0", 5.0))
		light(Vector3(mx, 6.2, 9.0), "fff0d0", 12.0, 2.4)
	for c in [[-48, "d8b030"], [15, "d0d4da"], [57, "d8b030"], [-76, "b8402e"]]:
		car(c[0], 20.0, c[1], c[0] < 0)

# ---------- 10: Rocket Coast ----------

func _rocket(x: float, z: float, h: float, stripe: String) -> void:
	var w = k.m("eef0f0", {"rough": 0.35, "grime": 0.3})
	var t = k.m(stripe, {"rough": 0.4})
	var ink = k.m("22262e", {"metal": 0.5})
	var rad := h * 0.062
	k.cyl(Vector3(x, 2.2, z), rad, rad, h * 0.52, w, Vector3.ZERO, 28)
	k.cyl(Vector3(x, 2.2 + h * 0.52, z), rad, rad * 0.8, h * 0.04, ink, Vector3.ZERO, 28)
	k.cyl(Vector3(x, 2.2 + h * 0.56, z), rad * 0.8, rad * 0.8, h * 0.24, w, Vector3.ZERO, 28)
	k.dome(Vector3(x, 2.2 + h * 0.8, z), rad * 0.8, h * 0.13, t)
	for y in [0.06, 0.3, 0.62]:
		k.cyl(Vector3(x, 2.2 + h * y, z), rad * (1.02 if y < 0.5 else 0.82), rad * (1.02 if y < 0.5 else 0.82), h * 0.035, t, Vector3.ZERO, 28)
	for s in [-1.0, 1.0]:                                        # side boosters
		k.cyl(Vector3(x + s * rad * 1.6, 2.0, z), rad * 0.55, rad * 0.55, h * 0.34, w, Vector3.ZERO, 18)
		k.dome(Vector3(x + s * rad * 1.6, 2.0 + h * 0.34, z), rad * 0.55, h * 0.07, t)
		k.cyl(Vector3(x + s * rad * 1.6, 1.2, z), rad * 0.5, rad * 0.35, 0.9, ink, Vector3.ZERO, 14)
	k.cyl(Vector3(x, 1.0, z), rad * 0.85, rad * 0.5, 1.3, ink)

func _gantry(x: float, z: float, h: float) -> void:
	var c = k.m("c8542e", {"metal": 0.3, "rough": 0.5, "grime": 0.6})
	for sx in [-1.7, 1.7]:
		for sz in [-1.7, 1.7]:
			k.rod(Vector3(x + sx, 0, z + sz), Vector3(x + sx, h, z + sz), 0.24, c, 8)
	var n := int(h / 3.4)
	for i in n + 1:
		var y := h * i / n
		k.box(Vector3(x, y, z), Vector3(4.0, 0.2, 4.0), c)
		if i < n:
			var y2 := h * (i + 1) / n
			k.rod(Vector3(x - 1.7, y, z + 1.7), Vector3(x + 1.7, y2, z + 1.7), 0.12, c, 6)
			k.rod(Vector3(x + 1.7, y, z + 1.7), Vector3(x - 1.7, y2, z + 1.7), 0.12, c, 6)
		k.ball(Vector3(x + 1.9, y + 0.5, z + 1.9), 0.2, k.lamp("ffe2a0", 5.0))
	k.rod(Vector3(x, h, z), Vector3(x, h + 4.5, z), 0.1, c)
	k.ball(Vector3(x, h + 4.6, z), 0.3, k.lamp("ff3020", 7.0))
	spots.red.append(Vector3(x, h + 4.6, z))

func _rockets() -> void:
	plane(-420, 420, -900, -50, -1.2, k.m("0f3a44", {"rough": 0.22, "metal": 0.35}))
	hills(-640, 16, "1f4a54", 3.3, 1.2)
	plane(-300, 300, -110, 12, 0.0, k.m("3c5048", {"mode": 5, "b": "2c4038", "rough": 1.0}))
	# Three pads: rocket, tower with swing arms, floodlights, lightning masts.
	for q in [[-56, -38, 34, "d0402e"], [12, -44, 42, "2f78c8"], [72, -38, 31, "e0a030"]]:
		var x0: float = q[0]
		var z0: float = q[1]
		var h: float = q[2]
		k.box(Vector3(x0 + 2, 0, z0), Vector3(17, 1.4, 11), k.m("8a948e", {"mode": 9, "grime": 0.7}))
		_rocket(x0, z0, h, q[3])
		_gantry(x0 + 7.0, z0, h * 0.94)
		for y in [0.36, 0.62, 0.84]:
			k.box(Vector3(x0 + 3.6, h * y, z0), Vector3(5.6 - y, 0.5, 0.9), k.m("d8dcd8", {"metal": 0.4}))
		for s in [-1.0, 1.0]:
			k.rod(Vector3(x0 + s * 11.0 + 2, 0, z0 - 4), Vector3(x0 + s * 11.0 + 2, h * 1.12, z0 - 4), 0.16, k.m("c0c8cc", {"metal": 0.6}), 6)
			k.box(Vector3(x0 + s * 7.0 + 1, 1.4, z0 + 6), Vector3(1.8, 1.2, 0.4), k.lamp("f0fbff", 5.0), Vector3(-24, 0, 0))
			light(Vector3(x0 + s * 5.0, 5.0, z0 + 8), "e8f8ff", 22.0, 3.0)
			light(Vector3(x0 + s * 3.0, h * 0.6, z0 + 9), "e8f8ff", 18.0, 2.0)
	# The assembly hall with its tall doors, far left; tracking dishes right.
	k.box(Vector3(-24, 0, -34), Vector3(19, 27, 14), k.m("9aa6a8", {"mode": 7, "b": "6a7678", "grid": Vector4(1.4, 1, 1, 1), "metal": 0.3, "rough": 0.6}))
	k.box(Vector3(-24, 27, -34), Vector3(20, 0.8, 15), k.m("5a686c"))
	for s in [-1.0, 1.0]:
		k.box(Vector3(-24 + s * 4.6, 0, -26.9), Vector3(5.6, 22, 0.2), k.m("2a383e", {"glow": "ffe0a0", "glow_k": 0.5}))
		for i in 5:
			k.box(Vector3(-24 + s * 4.6, 3 + i * 4.2, -26.75), Vector3(5.4, 0.3, 0.1), k.m("c8d0d0"))
	k.box(Vector3(-24, 23.4, -26.8), Vector3(8, 1.8, 0.2), k.lamp("5ae8e0", 2.2))
	for q in [[40, -26, 4.4], [92, -30, 5.0], [-86, -28, 4.6]]:
		k.cyl(Vector3(q[0], 0, q[1]), 1.9, 1.3, 8, k.m("a8b4b4", {"mode": 9}))
		var g: Node3D = k.group(Vector3(q[0], 11.0, q[1]), Vector3(52, 24 if q[0] < 60 else -20, 0))
		var was = k.at
		k.at = g
		for i in 6:
			k.cyl(Vector3(0, -0.4 + i * 0.32, 0), q[2] * (0.35 + 0.65 * i / 6.0), q[2] * (0.35 + 0.65 * (i + 1) / 6.0), 0.34, k.m("e4eae8", {"grime": 0.2}), Vector3.ZERO, 32)
		k.rod(Vector3(0, 0, 0), Vector3(0, 4.4, 0), 0.12, k.m("5a686c"))
		k.ball(Vector3(0, 4.5, 0), 0.4, k.lamp("ff5030", 5.0))
		k.at = was
	# The front row: launch control, fuel tanks, bunkers.
	var x := -92.0
	var n := 0
	while x < 92.0:
		match n % 3:
			0, 2:
				var w := rf(7.6, 9.6)
				var h2 := rf(10.6, 14.6) if n % 3 == 0 else rf(7.2, 8.6)
				block(x + w / 2, -8.5, w, h2, 8, {"wall": pick(["6a8084", "5a7074", "7a8c8c"]), "trim": "b8c8c8", "grid": Vector4(1.6, 1.9, 0.72, 0.46), "lit": 0.6, "lit_a": "ffe0a0", "lit_b": "b0fff0", "lit_c": "ffd080", "lit_k": 1.3, "style": pick(["slab", "ribs"]), "roof": "" if n % 3 == 0 else "ac", "mark": true})
				k.box(Vector3(x + w / 2, h2 - 0.6, -4.3), Vector3(w * 0.8, 0.14, 0.12), k.lamp("5ae8e0", 3.4))
				light(Vector3(x + w / 2, 1.8, -3.0), "ffdca0", 6.0, 1.4)
				x += w + rf(0.5, 1.4)
			1:
				for i in 2:
					var rad := 2.9
					var c := Vector3(x + rad + i * 6.2, 0, -8.5)
					k.cyl(c + Vector3(0, 1.0, 0), rad, rad, 8.6, k.m("e4e8e6", {"rough": 0.4, "grime": 0.6}), Vector3.ZERO, 32)
					k.dome(c + Vector3(0, 9.6, 0), rad, 1.3, k.m("d8dcda"))
					_rings(c, rad + 0.08, [1.0, 3.4, 8.8], k.m("3a8a90" if i else "d0502e"))
					for a in 6:
						var d := Vector3(cos(a * TAU / 6), 0, sin(a * TAU / 6)) * rad * 0.9
						k.rod(c + d, c + d + Vector3(0, 1.2, 0), 0.2, k.m("3a4448"), 6)
				_deck(x + 6.0, 11.2, -8.0, 7.0, "5a686c")
				k.rod(Vector3(x + 1, 0.8, -4.6), Vector3(x + 11.2, 0.8, -4.6), 0.3, k.m("c8ccc8", {"metal": 0.5}))
				x += 12.4 + rf(0.5, 1.4)
		n += 1
	# The sea wall; then the sea (drawn live).
	plane(-130, 130, -4.6, 12, 0.03, k.m("76827e", {"mode": 6, "rough": 0.7}))
	for i in 24:
		k.box(Vector3(-92 + i * 8.0, 0.04, 8.4), Vector3(4.0, 0.04, 0.6), k.m("e0a030", {"grime": 0.7}))
	k.box(Vector3(0, -3.2, 12.4), Vector3(260, 3.4, 0.9), k.m("6c7876", {"mode": 9}))
	for i in 40:
		_rock(Vector3(-112 + i * 5.8 + rf(-1, 1), -1.2, 14.0), rf(0.9, 1.6), "4a5858")
	for i in 13:
		lamp_post(-84 + i * 14.0, 8.6, 5.4, "d8fff4", true)
	for c in [[-35, "e8e8e4"], [27, "d0502e"], [66, "e8e8e4"]]:
		car(c[0], 2.5, c[1], c[0] < 0)
	plane(-300, 300, 13, 118, -1.6, k.m("0c2c34", {"rough": 0.12, "metal": 0.4}))

# ---------- 11: The Last City ----------

const DAWN := ["ffc84a", "4ad8ff", "ffe6a0"]

func _spike(x: float, z: float, w: float, h: float, c: String, o: Dictionary = {}) -> void:   # a tower that narrows in steps
	var y := 0.0
	var ww := w
	var steps: Array = o.get("steps", [0.52, 0.3, 0.18])
	for i in steps.size():
		var hh: float = h * float(steps[i])
		k.box(Vector3(x, y, z), Vector3(ww, hh, ww * 0.9), k.m(o.get("wall", "4a5876"), {"mode": 2, "ext": Vector3(ww, hh, ww * 0.9), "grid": Vector4(0.95, 1.25, 0.58, 0.6), "lit": o.get("lit", 0.42), "lit_a": "ffd47a", "lit_b": "bfeaff", "lit_c": "ffe9b8",
			"b": "8a94ac", "lit_k": o.get("lit_k", 1.3), "seed": rf(0, 90), "glass": "24324e"}))
		for s in [-1.0, 1.0]:
			k.box(Vector3(x + s * ww / 2, y, z + ww * 0.45), Vector3(0.3, hh, 0.3), k.m("c8b48a", {"metal": 0.6, "rough": 0.35}))
		y += hh
		k.box(Vector3(x, y - 0.2, z), Vector3(ww + 0.4, 0.4, ww * 0.9 + 0.4), k.m("c8b48a", {"metal": 0.6, "rough": 0.35}))
		k.box(Vector3(x, y + 0.02, z + ww * 0.45 + 0.24), Vector3(ww + 0.3, 0.16, 0.12), k.lamp(c, 3.4))
		ww *= 0.72
	k.spire(Vector3(x, y, z), ww * 0.6, h * 0.16, k.m("c8b48a", {"metal": 0.7, "rough": 0.3}))
	if o.get("lamp", true):
		k.ball(Vector3(x, y + h * 0.16, z), 0.3, k.lamp("ff3020", 7.0))
		spots.red.append(Vector3(x, y + h * 0.16, z))

func _last() -> void:
	plane(-300, 300, -500, 0, -0.05, k.m("3a3a4a", {"mode": 6}))
	for i in 40:                                                 # the whole city behind, tall and many
		var bh := rf(30, 74)
		_spike(-190.0 + i * 9.8 + rf(-2, 2), rf(-190, -130), rf(8, 14), bh, pick(DAWN), {"lit": 0.3, "lit_k": 0.8, "lamp": i % 4 == 0, "wall": pick(["4a4e6c", "56506a", "3e4a68"])})
	for i in 17:
		if absf(-96.0 + i * 12.0) < 17.0:
			continue
		_spike(-96.0 + i * 12.0 + rf(-1.6, 1.6), -46, rf(7.5, 10.5), rf(24, 42), pick(DAWN), {"wall": pick(["43527a", "50587a", "3a4a70"]), "lamp": i % 3 == 0})
	# The citadel in the middle: a shield ring round a needle of light.
	var gold = k.m("d8b870", {"metal": 0.8, "rough": 0.28})
	var wall_ = k.m("8a94ac", {"mode": 9, "grime": 0.5})
	k.cyl(Vector3(0, 0, -40), 15, 13, 9, wall_, Vector3.ZERO, 12)
	k.cyl(Vector3(0, 9, -40), 13.6, 13.6, 0.6, gold, Vector3.ZERO, 12)
	k.cyl(Vector3(0, 9.4, -40), 9, 6.4, 14, k.m("5a6a90", {"mode": 3, "b": "4a5878", "grid": Vector4(1.4, 2.0, 0, 0), "metal": 0.45, "rough": 0.3}), Vector3.ZERO, 12)
	for y in [11.0, 14.6, 18.2]:
		k.cyl(Vector3(0, y, -40), 8.9 - (y - 9.4) * 0.186, 8.9 - (y - 9.4) * 0.186, 0.5, k.lamp("ffd890", 2.6), Vector3.ZERO, 12)
	k.cyl(Vector3(0, 23.4, -40), 6.9, 6.9, 0.7, gold, Vector3.ZERO, 12)
	k.cyl(Vector3(0, 24, -40), 2.6, 0.7, 22, k.m("aeb8cc", {"metal": 0.6, "rough": 0.25}), Vector3.ZERO, 10)
	k.cyl(Vector3(0, 24, -37.5), 0.35, 0.2, 21, k.lamp("4ad8ff", 5.0), Vector3(-4, 0, 0), 8)
	k.ball(Vector3(0, 47.2, -40), 1.7, k.lamp("8aeaff", 6.0))
	spots.beam.append(Vector3(0, 47.2, -40))
	for a in 30:                                                 # the ring hangs in the air
		var t0 := TAU * a / 30.0
		var t1 := TAU * (a + 1) / 30.0
		k.rod(Vector3(cos(t0) * 12.5, 34 + sin(t0) * 1.6, -40 + sin(t0) * 8), Vector3(cos(t1) * 12.5, 34 + sin(t1) * 1.6, -40 + sin(t1) * 8), 0.42, gold if a % 3 else k.lamp("4ad8ff", 4.5), 8)
	for s in [-1.0, 1.0]:
		for i in 2:
			k.cyl(Vector3(s * (10.5 + i * 5.0), 0, -30), 2.4, 2.0, 15 - i * 3, wall_, Vector3.ZERO, 10)
			k.cyl(Vector3(s * (10.5 + i * 5.0), 15 - i * 3, -30), 2.7, 2.7, 0.9, gold, Vector3.ZERO, 10)
			k.ball(Vector3(s * (10.5 + i * 5.0), 16.6 - i * 3, -30), 0.7, k.lamp("ffd890", 4.0))
	# The front row: thick-walled houses of the last quarter, sandbagged, banners out.
	var x := -92.0
	var n := 0
	while x < 92.0:
		var w := rf(7.4, 10.0)
		var tall := n % 2 == 0
		var bare := tall or absf(x + w / 2) < 46.0            # room for a gun
		var h := rf(12.0, 17.5) if tall else rf(8.6, 10.6)
		block(x + w / 2, -8.5, w, h, 8, {"wall": pick(["6a7490", "7a7484", "5c6a8a", "86807e"]), "trim": "c0b08c", "grid": Vector4(1.4, 1.75, 0.5, 0.58), "lit": 0.46, "lit_a": "ffd070", "lit_b": "ffe8b0", "lit_c": "a8e8ff", "lit_k": 1.4, "shop": 2.7,
			"style": ["cornice", "setback", "ribs", "slab"][n % 4] if not tall else ["cornice", "slab", "ribs"][n % 3], "roof": "" if bare else ["tank", "ac", "mast"][n % 3], "mark": bare})
		if tall:
			for s in [-1.0, 1.0]:                                # long banners: a gold sun on blue
				k.box(Vector3(x + w / 2 + s * w * 0.33, h * 0.34, -4.3), Vector3(1.25, h * 0.5, 0.08), k.m("2a4a9a", {"rough": 0.9}))
				k.cyl(Vector3(x + w / 2 + s * w * 0.33, h * 0.64, -4.24), 0.42, 0.42, 0.06, k.m("ffcf3a", {"glow": "ffcf3a", "glow_k": 0.7}), Vector3(90, 0, 0), 16)
		light(Vector3(x + w / 2, 1.8, -3.0), "ffd090", 6.5, 1.5)
		x += w + rf(0.2, 0.9)
		n += 1
	# The boulevard with a barricade.
	plane(-130, 130, -4.6, 14, 0.03, k.m("9a94a0", {"mode": 9, "rough": 0.6}))
	plane(-300, 300, 14, 118, -0.08, k.m("4a4a58", {"mode": 6, "rough": 0.5}))
	for i in 34:
		k.box(Vector3(-132 + i * 8.0, -0.06, 46), Vector3(4.0, 0.05, 0.5), k.m("e8e0c8", {"glow": "e8e0c8", "glow_k": 0.3}))
	var bag = k.m("a8935f", {"b": "6f5f3c", "rough": 0.95, "grime": 0.9})
	for i in 70:
		for j in 2:
			k.ball(Vector3(-105 + i * 3.0 + j * 1.5, 0.35 + j * 0.6, 12.2), 0.95, bag, Vector3(1.5, 0.5, 0.8), Vector3(0, rf(-8, 8), rf(-5, 5)))
	for i in 14:
		lamp_post(-84.5 + i * 13.0, 7.5, 5.2, "ffd890", true)
	for q in [[-62, 26], [-18, 30], [33, 25], [74, 31]]:
		for i in 3:
			for a4 in [Vector3(1, 1, 0.3), Vector3(-1, 1, 0.3), Vector3(0, 1, -1)]:
				k.rod(Vector3(q[0] + i * 2.8, 0.9, q[1]) - a4 * 0.95, Vector3(q[0] + i * 2.8, 0.9, q[1]) + a4 * 0.95, 0.14, k.m("4a4a54", {"metal": 0.5}))
	for c in [[-40, "3a4a6a"], [8, "8a8f98"], [54, "3a4a6a"]]:
		car(c[0], 20.0, c[1], c[0] < 0)

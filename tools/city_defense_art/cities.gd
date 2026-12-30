extends "res://city_parts.gd"
## The six towns of City Defense RELOADED, one per mission. x -90..90, y up, z = 0 is the line the guns
## stand on, + z comes towards you. Shared pieces: city_parts.gd.

func make(kit, i: int) -> void:
	k = kit
	r = k.rng
	call(["_farm", "_town", "_river", "_neon", "_harbour", "_capital"][i])

# ---------- 0: Harvest Fields ----------

func _land(x: float, z: float) -> float:
	if z > -14.0:
		return 0.0
	var t := clampf((-14.0 - z) / 90.0, 0.0, 1.0)
	return t * (5.0 + 4.0 * sin(x * 0.045 + 1.0) + 2.4 * sin(x * 0.021 + z * 0.03)) + maxf(0.0, -z - 100.0) * 0.022

func _farm() -> void:
	plane(-190, 190, -330, 115, -0.02, k.m("6f7a35", {"mode": 5, "b": "8c8a3e", "rough": 1.0}), _land, 70, 90)
	# Fields like a quilt on the slopes.
	var cols := [["d8a83c", "9a6f26"], ["7d9a3a", "4d6a28"], ["b98a3a", "7a5524"], ["8fae48", "5a7a30"], ["6a4a30", "4a3222"], ["e0bc58", "a8822e"]]
	for j in 7:
		var z1 := -16.0 - j * 22.0
		var x := -170.0 + rf(0, 14)
		while x < 170.0:
			var w := rf(16, 34)
			var c: Array = pick(cols)
			plane(x, x + w - 1.6, z1 - 20.0, z1, 0.06, k.m(c[0], {"mode": 4, "b": c[1], "grid": Vector4(1.0 + j * 0.25, 1, 1.0 if r.randf() < 0.65 else 0.35, 0.0 if r.randf() < 0.5 else 0.8), "rough": 1.0}), _land, 10, 8)
			x += w
	hills(-420, 30, "8a5a6a", 1.4)
	hills(-520, 46, "a87078", 3.7)
	for i in 46:                                               # hedges and trees between the fields
		var tx := rf(-120, 120)
		var tz := -36.0 - 22.0 * r.randi_range(0, 5) + rf(-1, 1)
		tree(tx, tz, rf(3.5, 6.5), _land(tx, tz), pick(["CommonTree", "CommonTree_Autumn", "BirchTree"]))
	# The farmstead in the middle: barn, silos, house, windmill.
	_barn(-11.5, -13)
	for s in [[-1.6, 13.5], [2.4, 12.2]]:
		var sm = k.m("a9adb5", {"mode": 7, "b": "8a6a50", "grid": Vector4(0.42, 1, 1, 1), "metal": 0.55, "rough": 0.4})
		k.cyl(Vector3(s[0], 0, -12), 1.75, 1.75, s[1], sm, Vector3.ZERO, 32)
		k.dome(Vector3(s[0], s[1], -12), 1.8, 1.25, k.m("c4c8d0", {"metal": 0.6, "rough": 0.35}))
		for y in 5:
			k.cyl(Vector3(s[0], 1.6 + y * 2.3, -12), 1.8, 1.8, 0.14, k.m("7d8189", {"metal": 0.6}))
	_farmhouse(14.5, -12, "d9cdb4", "8a3a2e")
	_windmill(26.5, -16)
	_farmhouse(-38, -14, "b9c4c0", "4d5a68")
	_barn(48, -18, "8a5a34")
	_farmhouse(66, -13, "d4b48a", "5a3a34")
	_farmhouse(-68, -17, "cfc7b8", "7a3e34")
	_church(-52, -34)
	_windmill(-83, -20)
	for x in [-24, -29, 7.5, 21, 36, 41, -46, 58, 78]:         # big trees round the yards
		tree(x, rf(-15, -9), rf(6, 9.5), 0, pick(["CommonTree", "CommonTree", "CommonTree_Autumn"]))
	for i in 12:                                               # hay bales
		k.cyl(Vector3(rf(-85, 85), 0.8, rf(-7, -4)), 0.8, 0.8, 1.3, k.m("d9b257", {"b": "a07a34", "rough": 1.0, "grime": 0.9}), Vector3(90, rf(-30, 30), 0), 20)
	var post = k.m("c8b79a", {"rough": 0.95, "grime": 0.9})
	for i in 76:
		k.box(Vector3(-90 + i * 2.4, 0, -2.6), Vector3(0.2, 1.25, 0.2), post)
	for y in [0.45, 0.95]:
		k.box(Vector3(0, y, -2.6), Vector3(180, 0.14, 0.08), post)
	# In front: verge, dirt road, wheat.
	plane(-120, 120, -2.5, 16, 0.02, k.m("66752f", {"mode": 5, "b": "7f8238", "rough": 1.0}))
	plane(-120, 120, 16, 44, 0.03, k.m("9a7650", {"mode": 6, "rough": 1.0, "grime": 0.0}))
	for z in [24.0, 35.0]:
		plane(-120, 120, z, z + 3.0, 0.05, k.m("7a5a3c", {"mode": 6, "rough": 1.0, "grime": 0.0}))
	plane(-120, 120, 44, 118, 0.02, k.m("c89a3a", {"mode": 4, "b": "86601f", "grid": Vector4(1.4, 1, 1, 0.0), "rough": 1.0}))
	_tractor(33, 26)

func _barn(x: float, z: float, c := "a8392c") -> void:
	var red = k.m(c, {"mode": 10, "grid": Vector4(0.42, 1, 1, 1), "rough": 0.9})
	var white = k.m("eadfca")
	k.box(Vector3(x, 0, z), Vector3(13, 6, 9), red)
	var g := PackedVector2Array([Vector2(-4.5, 0), Vector2(4.5, 0), Vector2(3.1, 2.7), Vector2(0, 4.1), Vector2(-3.1, 2.7)])
	k.slab(g, 13, Vector3(x, 6, z), red, Vector3(0, 90, 0))
	var top = k.m("5b5f6a", {"mode": 7, "b": "7a4a34", "grid": Vector4(0.5, 1, 1, 1), "metal": 0.4, "rough": 0.5})
	for s in [1.0, -1.0]:
		k.box(Vector3(x, 7.28, z + 3.85 * s), Vector3(13.6, 0.18, 3.3), top, Vector3(62 * s, 0, 0))
		k.box(Vector3(x, 9.35, z + 1.55 * s), Vector3(13.6, 0.18, 3.7), top, Vector3(24 * s, 0, 0))
	k.box(Vector3(x, 0, z + 4.52), Vector3(4.4, 4.2, 0.1), white)
	for s in [-1.0, 1.0]:
		k.box(Vector3(x + s * 1.05, 0.12, z + 4.6), Vector3(1.95, 3.95, 0.08), red)
		k.rod(Vector3(x + s * 0.15, 0.3, z + 4.7), Vector3(x + s * 1.95, 3.9, z + 4.7), 0.08, white)
		k.rod(Vector3(x + s * 1.95, 0.3, z + 4.7), Vector3(x + s * 0.15, 3.9, z + 4.7), 0.08, white)
		k.box(Vector3(x + s * 4.4, 2.2, z + 4.53), Vector3(1.5, 1.7, 0.1), white)
		k.box(Vector3(x + s * 4.4, 2.35, z + 4.58), Vector3(1.2, 1.4, 0.08), k.lamp("ffcf80", 1.5))

func _farmhouse(x: float, z: float, wall: String, tiles: String) -> void:
	var w = k.m(wall, {"mode": 2, "ext": Vector3(9, 5.4, 6), "grid": Vector4(1.9, 2.4, 0.42, 0.5), "lit": 0.75, "b": "f4ecd8", "lit_k": 1.5, "seed": rf(0, 9)})
	k.box(Vector3(x, 0, z), Vector3(9, 5.4, 6), w)
	k.gable(Vector3(x, 5.4, z), 9, 6, 3.2, k.m(tiles, {"mode": 8}), k.m(wall))
	k.box(Vector3(x + 2.7, 6.6, z - 0.6), Vector3(0.9, 3.4, 0.9), k.m("8a4a3a", {"mode": 1, "b": "c8b8a0"}))
	spots.smoke.append(Vector3(x + 2.7, 10.0, z))
	k.box(Vector3(x, 2.5, z + 3.9), Vector3(6.4, 0.16, 1.9), k.m(tiles, {"mode": 8}), Vector3(12, 0, 0))
	for i in 4:
		k.box(Vector3(x - 2.9 + i * 1.95, 0, z + 4.6), Vector3(0.16, 2.4, 0.16), k.m("f0e8d8"))
	light(Vector3(x, 1.8, z + 4.4), "ffc070", 5.0, 1.5)

func _windmill(x: float, z: float) -> void:
	k.cyl(Vector3(x, 0, z), 3.2, 2.0, 11.0, k.m("e2d8c4", {"mode": 9, "grime": 0.9}), Vector3.ZERO, 12)
	k.cyl(Vector3(x, 11, z), 2.2, 2.2, 0.5, k.m("6a4a34"))
	k.dome(Vector3(x, 11.5, z), 2.15, 2.0, k.m("7a3e30", {"mode": 8}))
	k.cyl(Vector3(x, 12.1, z + 1.6), 0.32, 0.28, 1.6, k.m("4a3426"), Vector3(90, 0, 0))
	for y in [3.0, 6.6]:
		k.box(Vector3(x, y, z + 2.9 - y * 0.11), Vector3(0.9, 1.3, 0.3), k.lamp("ffcf80", 1.4))
	spots.mill.append(Vector3(x, 12.1, z + 3.2))

func _church(x: float, z: float) -> void:
	var y := _land(x, z)
	var st = k.m("d8d0c4", {"mode": 9})
	k.box(Vector3(x, y - 1, z), Vector3(5, 6.4, 9), st)
	k.gable(Vector3(x, y + 5.4, z), 5, 9, 3.2, k.m("55586a", {"mode": 8}), st, false)
	k.box(Vector3(x - 3.6, y - 1, z + 2), Vector3(3, 11, 3), st)
	k.spire(Vector3(x - 3.6, y + 10, z + 2), 2.3, 7.0, k.m("4a4e60", {"mode": 8}))
	k.box(Vector3(x - 3.6, y + 7.4, z + 3.52), Vector3(1.0, 1.7, 0.1), k.lamp("ffd890", 1.8))

func _tractor(x: float, z: float) -> void:
	var g = k.m("c8462c", {"rough": 0.4})
	k.box(Vector3(x + 0.9, 0.9, z), Vector3(2.4, 1.0, 1.2), g)
	k.box(Vector3(x - 0.9, 0.9, z), Vector3(1.5, 0.8, 1.5), g)
	k.box(Vector3(x - 0.9, 1.7, z), Vector3(1.4, 1.5, 1.4), k.m("1a2430", {"rough": 0.1, "metal": 0.5}))
	k.box(Vector3(x - 0.9, 3.2, z), Vector3(1.7, 0.14, 1.7), g)
	for s in [-0.9, 0.9]:
		k.cyl(Vector3(x - 1.0, 1.0, z + s - 0.2), 1.0, 1.0, 0.4, k.m("17181c"), Vector3(90, 0, 0))
		k.cyl(Vector3(x - 1.0, 1.0, z + s - 0.22), 0.5, 0.5, 0.46, k.m("e8c040"), Vector3(90, 0, 0))
		k.cyl(Vector3(x + 1.7, 0.6, z + s * 0.8 - 0.15), 0.6, 0.6, 0.3, k.m("17181c"), Vector3(90, 0, 0))

# ---------- 1: Old Town ----------

func _town() -> void:
	plane(-190, 190, -330, -2, -0.03, k.m("4a5a34", {"mode": 5, "b": "5d6238", "rough": 1.0}))
	hills(-300, 34, "7a4a68", 0.8, 0.8)
	hills(-190, 20, "5a3c52", 4.1, 0.8)
	for i in 34:                                                # roofs and trees up the slope behind
		var x := rf(-115, 115)
		var z := rf(-90, -34)
		var y := (-z - 26.0) * 0.085
		if r.randf() < 0.6:
			var wc: String = pick(["c8a888", "a88a78", "b8a098", "8a7a80"])
			var h := rf(4.5, 7)
			k.box(Vector3(x, y - 2, z), Vector3(7, h + 2, 6), k.m(wc, {"mode": 2, "ext": Vector3(7, h + 2, 6), "grid": Vector4(1.6, 2.2, 0.4, 0.45), "lit": 0.55, "b": "e8d8c0", "seed": rf(0, 9)}))
			k.gable(Vector3(x, y + h, z), 7, 6, 3.0, k.m(pick(["8a3e30", "6a3a34", "54485a"]), {"mode": 8}), k.m(wc))
		else:
			tree(x, z, rf(5, 8), y, pick(["CommonTree", "CommonTree_Autumn", "PineTree"]))
	# The church and the water tower above the roofs.
	var stone = k.m("c9b8a4", {"mode": 9, "grime": 0.9})
	var gold = k.m("e8c860", {"metal": 0.8, "rough": 0.3})
	k.box(Vector3(-15.5, 0, -20), Vector3(5.2, 17, 5.2), stone)
	k.box(Vector3(-15.5, 17, -20), Vector3(5.8, 0.5, 5.8), stone)
	k.spire(Vector3(-15.5, 17.5, -20), 3.7, 11, k.m("4a5a68", {"mode": 8}))
	k.rod(Vector3(-15.5, 28, -20), Vector3(-15.5, 30.4, -20), 0.1, gold)
	k.rod(Vector3(-16.2, 29.6, -20), Vector3(-14.8, 29.6, -20), 0.1, gold)
	for s in [-1.1, 1.1]:
		k.box(Vector3(-15.5 + s, 13.0, -17.38), Vector3(1.0, 2.9, 0.1), k.lamp("ffcf80", 1.7))
	k.cyl(Vector3(-15.5, 11.0, -17.5), 1.45, 1.45, 0.25, k.m("f4ead0", {"glow": "ffe6b0", "glow_k": 1.4}), Vector3(90, 0, 0), 32)
	k.rod(Vector3(-15.5, 11.0, -17.2), Vector3(-15.5, 12.1, -17.2), 0.09, k.m("201a1a"))
	k.rod(Vector3(-15.5, 11.0, -17.2), Vector3(-14.8, 10.7, -17.2), 0.09, k.m("201a1a"))
	tower_tank(31, -19, 19)
	tower_tank(-64, -22, 17)
	# The street, house by house.
	var walls := ["a8553e", "8a4a3c", "b9886a", "7d6a62", "a07048", "6a5a68", "93674f", "5f6a70"]
	var x := -92.0
	var n := 0
	while x < 92.0:
		_shop(x, rf(6.6, 9.2), n, walls[n % walls.size()])
		x += last_w + (0.0 if r.randf() < 0.7 else 1.4)
		n += 1
	# Pavement, cobbles, tram rails, parked cars.
	plane(-130, 130, -4.2, 9, 0.05, k.m("a08a78", {"mode": 9, "rough": 0.9}))
	k.box(Vector3(0, -0.2, 9.2), Vector3(260, 0.3, 0.5), k.m("c4b2a0"))
	plane(-130, 130, 9.4, 78, -0.12, k.m("5c505a", {"mode": 1, "b": "2f2832", "rough": 0.55}))
	for z in [38.0, 44.0]:
		k.box(Vector3(0, -0.12, z), Vector3(260, 0.05, 0.35), k.m("b8b4c0", {"metal": 0.9, "rough": 0.25}))
	k.box(Vector3(0, -0.2, 78.2), Vector3(260, 0.3, 0.6), k.m("c4b2a0"))
	plane(-130, 130, 78.5, 118, 0.05, k.m("8a7668", {"mode": 9, "rough": 0.9}))
	for i in 15:
		lamp_post(-84 + i * 12.0, 6.5, 4.6, "ffd28a", true)
	for i in 8:
		tree(-78 + i * 24.0, 7, rf(4.6, 5.8), 0, "CommonTree_Autumn")
	for c in [[-31, "7a2f2a"], [-7.5, "2f5a5a"], [19, "c0a060"], [44, "3a4a72"], [-62, "4a5a3a"], [68, "8a4a2a"]]:
		car(c[0], 14.0, c[1], c[0] < 0)

var last_w := 0.0

func _shop(x: float, w: float, n: int, wall: String) -> void:
	last_w = w
	var h := 3.2 + r.randi_range(2, 3) * 2.6
	var z := -7.6
	var ph := {"mode": 2, "ext": Vector3(w, h, 7), "grid": Vector4(1.75, 2.6, 0.46, 0.6), "lit": 0.42, "b": "e6d6bc", "shop": 3.0, "seed": rf(0, 60), "lit_k": 1.5}
	k.box(Vector3(x + w / 2, 0, z), Vector3(w, h, 7), k.m(wall, ph))
	var t = k.m("d8c6a8", {"rough": 0.9, "grime": 0.8})
	k.box(Vector3(x + w / 2, 3.0, z), Vector3(w + 0.1, 0.24, 7.4), t)
	match n % 4:
		0:
			k.box(Vector3(x + w / 2, h, z), Vector3(w + 0.1, 0.5, 7.7), t)
			k.box(Vector3(x + w / 2, h + 0.5, z + 3.1), Vector3(w * 0.5, 0.9, 0.5), t)
		1:
			k.gable(Vector3(x + w / 2, h, z), w - 0.4, 7, 2.7, k.m(pick(["7a3830", "5a4450"]), {"mode": 8}), k.m(wall))
			k.box(Vector3(x + w * 0.75, h + 0.8, z), Vector3(0.9, 3.0, 0.9), k.m("8a4a3a", {"mode": 1, "b": "c8b8a0"}))
			spots.smoke.append(Vector3(x + w * 0.75, h + 3.8, z))
		2:
			k.box(Vector3(x + w / 2, h, z), Vector3(w + 0.1, 0.35, 7.5), t)
			for i in 7:
				k.box(Vector3(x + w * (i + 0.5) / 7, h + 0.35, z + 3.4), Vector3(w / 9.5, 0.6, 0.4), k.m(wall))
			water_tank(Vector3(x + w * 0.65, h + 0.3, z), 0.8)
		3:
			k.gable(Vector3(x + w / 2, h, z), w, 7, 3.2, k.m(pick(["7a3830", "4d5563"]), {"mode": 8}), k.m(wall, {"grime": 0.8}), false)
			k.cyl(Vector3(x + w / 2, h + 1.0, z + 3.3), 0.6, 0.6, 0.3, k.lamp("ffd890", 1.4), Vector3(90, 0, 0))
	# Striped awning and a hanging sign.
	var a: Array = pick([["b8342c", "f0e4cc"], ["2f6a52", "f0e4cc"], ["2f4f86", "f0e4cc"], ["c88a2c", "5a3424"]])
	var sn := int(w / 0.62)
	for i in sn:
		k.box(Vector3(x + 0.35 + (w - 0.7) * (i + 0.5) / sn, 2.45, z + 4.25), Vector3((w - 0.7) / sn, 0.09, 1.7), k.m(a[i % 2]), Vector3(24, 0, 0))
	if n % 2:
		k.box(Vector3(x + w - 0.3, 3.5, z + 4.1), Vector3(0.12, 1.2, 1.0), k.m("2a2426", {"glow": "ffb860", "glow_k": 0.4}))
	light(Vector3(x + w / 2, 1.6, z + 5.4), "ffc27a", 6.0, 1.1)

# ---------- 2: Riverside City ----------

func _river() -> void:
	plane(-260, 260, -400, -2, -0.05, k.m("20243a", {"mode": 6}))
	for i in 34:                                                # the far skyline, half in the haze
		block(-170.0 + i * 10.4 + rf(-2, 2), rf(-150, -110), rf(7, 12), rf(18, 44), 8, {"wall": "3c4468", "trim": "4a5278", "grid": Vector4(1.2, 1.5, 0.55, 0.5), "lit": 0.3, "roof": pick(["", "", "mast"]), "lit_k": 0.8})
	_bridge(-62, -70)
	for i in 21:                                                # second row
		block(-104.0 + i * 10.2 + rf(-1.4, 1.4), -34, rf(7, 10), rf(15, 27), 9, {"wall": pick(["4a5070", "5a4a5c", "3f4a62", "585064"]), "trim": "6c7492", "grid": Vector4(1.1, 1.35, 0.52, 0.56), "lit": 0.36, "lit_k": 1.1,
			"style": pick(["slab", "ribs", "cornice", "setback"]), "roof": pick(["mast", "ac", "tank", ""])})
	var walls := ["6a4a48", "5d6680", "7a6a62", "48566e", "74584e", "565a72"]
	var x := -92.0
	var n := 0
	while x < 92.0:                                             # the front row along the quay
		var w := rf(7.0, 9.6)
		var tall := n % 3 != 1
		var h := rf(12.2, 18.5) if tall else rf(8.0, 11.2)
		block(x + w / 2, -8.5, w, h, 8, {"wall": walls[n % 6], "trim": pick(["9a96a4", "8a8ea6", "b0a090"]), "grid": Vector4(1.25, 1.55, 0.5, 0.58), "lit": 0.42, "lit_k": 1.3, "shop": 2.6,
			"style": ["cornice", "slab", "ribs", "cornice"][n % 4], "roof": "" if tall else ["stair", "tank", "ac", "tank"][n % 4], "mark": tall})
		if n % 5 == 2:                                          # a few neon signs (owner: lots of lights, few neon)
			var c: String = ["ff4fb8", "29e6ff"][int(n / 5) % 2]
			for y in [2.2, 3.6]:
				k.box(Vector3(x + w / 2, h - y, -4.3), Vector3(w * 0.6, 0.12, 0.12), k.lamp(c, 4.0))
			for i in 6:
				k.box(Vector3(x + w * (0.26 + i * 0.096), h - 3.2, -4.3), Vector3(0.32, 0.75, 0.1), k.lamp(c, 3.0))
		light(Vector3(x + w / 2, 1.8, -3.0), "ffc888", 6.0, 1.3)
		x += w + rf(0.1, 0.9)
		n += 1
	# The promenade: paving, rail, lamps, trees; then the river (drawn live).
	plane(-130, 130, -4.6, 12, 0.03, k.m("6a6470", {"mode": 9, "rough": 0.6}))
	k.box(Vector3(0, -3.0, 12.4), Vector3(260, 3.1, 0.8), k.m("77727e", {"mode": 9}))
	var rail = k.m("2a2e3e", {"metal": 0.6, "rough": 0.4})
	for i in 90:
		k.box(Vector3(-110 + i * 2.5, 0.1, 12.0), Vector3(0.12, 1.1, 0.12), rail)
	for y in [0.6, 1.15]:
		k.box(Vector3(0, y, 12.0), Vector3(240, 0.1, 0.1), rail)
	for i in 17:
		lamp_post(-88 + i * 11.0, 9.5, 4.4, "ffe0a0")
	for i in 11:
		tree(-82.5 + i * 16.5, 6, rf(4.4, 5.6), 0, "CommonTree", Color(0.75, 0.85, 0.8))
	for c in [[-24, "8a2f34"], [9, "c8c0b0"], [38, "2f5a7a"], [-57, "d0a030"], [71, "4a4a5a"]]:
		car(c[0], 1.5, c[1], c[0] < 0)
	plane(-260, 260, 12.8, 118, -1.4, k.m("0c1630", {"rough": 0.12, "metal": 0.4}))

func _bridge(x: float, z: float) -> void:
	var s = k.m("8a5a50", {"metal": 0.3, "rough": 0.6})
	for px in [-18.0, 18.0]:
		for dz in [-3.0, 3.0]:
			k.box(Vector3(x + px, 0, z + dz), Vector3(1.8, 31, 1.8), s)
		for y in [12.0, 20.0, 29.0]:
			k.box(Vector3(x + px, y, z), Vector3(1.8, 1.4, 7), s)
		k.ball(Vector3(x + px, 31.8, z + 3), 0.35, k.lamp("ff3020", 7.0))
		spots.red.append(Vector3(x + px, 31.8, z + 3))
	k.box(Vector3(x, 9.0, z), Vector3(130, 1.2, 7), s)
	var last := Vector3.ZERO
	for i in 53:
		var cx := -52.0 + i * 2.0
		var y2 := 10.8 + (pow(cx / 18.0, 2.0) * 19.6 if absf(cx) <= 18.0 else maxf(0.0, 19.6 - (absf(cx) - 18.0) * 0.6))
		var p := Vector3(x + cx, y2, z + 3.2)
		if i > 0:
			k.rod(last, p, 0.22, s, 6)
		if i % 2 == 0:
			k.rod(p, Vector3(x + cx, 10, z + 3.2), 0.07, s, 5)
			k.ball(p, 0.2, k.lamp("ffd890", 3.5))
		last = p

# ---------- 3: Neon Metropolis ----------

const NEON := ["29e6ff", "ff4fd8", "ffb02e", "7a6bff"]

func _tower(x: float, z: float, w: float, h: float, d: float, c: String, o: Dictionary = {}) -> void:
	var p := {"wall": pick(["23264a", "2a2348", "1c2a48", "30244a"]), "trim": "3a3f6c", "grid": Vector4(0.95, 1.2, 0.62, 0.55), "lit": 0.5,
		"lit_a": "ffcf6a", "lit_b": pick(["6fe8ff", "ff8fd8"]), "lit_c": "ffe9b0", "style": pick(["ribs", "slab", "slab"]), "lit_k": 1.5, "glass": "141a3a"}
	p.merge(o, true)
	block(x, z, w, h, d, p)
	var zf := z + d / 2 + 0.12
	for s in ([-1.0, 1.0] if r.randf() < 0.55 else [pick([-1.0, 1.0])]):
		k.box(Vector3(x + s * (w / 2 + 0.06), 1.0, zf), Vector3(0.16, h - 1.0, 0.16), k.lamp(c, 4.0))
	k.box(Vector3(x, h + 0.35, zf), Vector3(w + 0.3, 0.2, 0.2), k.lamp(c, 4.0))

func _neon() -> void:
	plane(-260, 260, -400, 0, -0.05, k.m("181430", {"mode": 6}))
	for i in 34:
		_tower(-175.0 + i * 10.8 + rf(-2, 2), rf(-150, -105), rf(7, 13), rf(28, 66), 9, pick(NEON), {"lit": 0.26, "lit_k": 0.7})
	for i in 19:
		_tower(-100.0 + i * 11.2 + rf(-1.6, 1.6), -40, rf(7, 10), rf(19, 40), 9, pick(NEON), {"roof": pick(["mast", "mast", ""]), "style": pick(["setback", "ribs", "slab"])})
	# One landmark: a needle with rings.
	k.cyl(Vector3(17, 0, -30), 3.2, 1.0, 44, k.m("2c2f5a", {"mode": 3, "grid": Vector4(1, 1.6, 0, 0), "metal": 0.5, "rough": 0.3}), Vector3.ZERO, 20)
	for y in [15.0, 25.0, 33.0, 39.0]:
		k.cyl(Vector3(17, y, -30), 3.6 - y * 0.045, 3.6 - y * 0.045, 0.5, k.lamp("29e6ff", 3.5), Vector3.ZERO, 28)
	k.cyl(Vector3(17, 33.6, -30), 3.6, 4.4, 1.6, k.m("2c2f5a", {"mode": 2, "ext": Vector3(8, 1.6, 8), "lit": 1.0, "lit_a": "ff8fd8"}), Vector3.ZERO, 28)
	k.rod(Vector3(17, 44, -30), Vector3(17, 51, -30), 0.12, k.lamp("ff4fd8", 4.0))
	var x := -92.0
	var n := 0
	while x < 92.0:
		var w := rf(7.0, 9.4)
		var tall := n % 3 != 1
		var h := rf(12.5, 20.0) if tall else rf(8.5, 11.0)
		_tower(x + w / 2, -8.5, w, h, 8, NEON[n % 4], {"mark": tall, "shop": 2.8, "lit": 0.42, "roof": "" if tall else "ac"})
		if n % 2 == 0:                                          # upright sign boards
			var c: String = NEON[(n / 2 + 1) % 4]
			var sx := x + w - 0.5
			k.box(Vector3(sx, h * 0.38, -3.6), Vector3(1.5, h * 0.45, 0.3), k.m("0c0c1c"))
			for e in [-0.72, 0.72]:
				k.box(Vector3(sx + e, h * 0.38, -3.42), Vector3(0.1, h * 0.45, 0.1), k.lamp(c, 4.0))
			for i in int(h * 0.45 / 1.3):
				_glyph(Vector3(sx, h * 0.38 + 0.25 + i * 1.3, -3.4), 0.85, c)
		else:                                                    # a picture screen
			k.box(Vector3(x + w / 2, h * 0.5, -4.35), Vector3(w * 0.62, h * 0.28, 0.2), k.m("101028", {"glow": NEON[(n + 2) % 4], "glow_k": 0.9}))
			for i in 5:
				k.box(Vector3(x + w * (0.26 + i * 0.12), h * 0.5 + 0.2, -4.22), Vector3(w * 0.08, h * rf(0.05, 0.22), 0.06), k.lamp(pick(NEON), 2.2))
		light(Vector3(x + w / 2, 1.8, -2.4), NEON[n % 4], 7.0, 2.4)
		x += w + rf(0.1, 0.8)
		n += 1
	# Wet road, a rail of light, cars.
	plane(-130, 130, -4.6, 8, 0.03, k.m("343050", {"mode": 9, "rough": 0.35}))
	k.box(Vector3(0, 0.0, 8.2), Vector3(260, 0.25, 0.4), k.lamp("29e6ff", 2.6))
	plane(-260, 260, 8.5, 118, -0.1, k.m("14122a", {"mode": 6, "rough": 0.3}))
	for z in [36.0, 64.0]:
		for i in 26:
			k.box(Vector3(-100 + i * 8.0, -0.06, z), Vector3(3.6, 0.04, 0.5), k.lamp("ff4fd8" if z < 50 else "ffb02e", 1.6))
	for i in 15:
		lamp_post(-84 + i * 12.0, 6.5, 5.0, pick(["7fe9ff", "ff9ae6"]), true)
	for c in [[-44, 22, "2f3a72"], [-13, 22, "7a2f6a"], [21, 22, "c8a03a"], [56, 22, "2f6a7a"], [-70, 48, "5a2f7a"], [-2, 48, "3a3f5a"], [40, 48, "8a3040"], [78, 48, "2f5a5a"]]:
		car(c[0], c[1], c[2], c[1] > 30)

func _glyph(p: Vector3, s: float, c: String) -> void:            # a made-up sign letter
	var l = k.lamp(c, 3.2)
	for q in [[0, 0.0, 1, 0], [0, 0.5, 1, 0], [0, 1.0, 1, 0], [-0.5, 0, 0, 1], [0.5, 0, 0, 1]]:
		if r.randf() < 0.68:
			if q[2] == 1:
				k.box(p + Vector3(0, q[1] * s, 0), Vector3(s, 0.13, 0.08), l)
			else:
				k.box(p + Vector3(q[0] * s, 0, 0), Vector3(0.13, s, 0.08), l)

# ---------- 4: Harbour Docks ----------

func _harbour() -> void:
	plane(-420, 420, -900, -15, -1.2, k.m("0f2a48", {"rough": 0.22, "metal": 0.35}))
	hills(-640, 18, "1c3a58", 2.2, 1.2)
	for i in 70:                                                # lights on the far shore and the moon's path
		k.box(Vector3(rf(-230, 230), rf(1, 5), -630), Vector3(1.0, 0.7, 0.2), k.lamp("ffd080", 3.0))
	for i in 150:
		var z := -20.0 - 560.0 * pow(r.randf(), 1.6)
		var far := (200.0 - z) / 200.0
		k.box(Vector3(48.0 * far + rf(-1, 1) * (3.0 + 5.0 * far), -1.15, z), Vector3(rf(1.0, 4.0) * far, 0.05, 0.4 - z * 0.004), k.lamp("e8f0ff", rf(0.6, 1.5)))
	_lighthouse(-73, -44)
	_ship(4, -62)
	# Sheds, stacks and a control tower along the quay.
	for s in [[-52, 15, "7a4a3c"], [27, 15, "4a5a6a"], [80, 14, "6a5a44"]]:
		var w: float = s[1]
		k.box(Vector3(s[0], 0, -10), Vector3(w, 7, 9), k.m(s[2], {"mode": 7, "b": "3a2c28", "grid": Vector4(0.6, 1, 1, 1), "rough": 0.7, "grime": 0.7}))
		k.gable(Vector3(s[0], 7, -10), w, 9, 2.6, k.m("4c5664", {"mode": 7, "b": "6a4a3a", "grid": Vector4(0.7, 1, 1, 1), "metal": 0.4, "rough": 0.5}), k.m(s[2]))
		k.box(Vector3(s[0], 0, -5.45), Vector3(5, 5, 0.1), k.m("1c2028", {"glow": "ffc070", "glow_k": 0.7}))
		for i in 4:
			k.box(Vector3(s[0] - w * 0.36 + i * w * 0.24, 5.5, -5.45), Vector3(1.6, 0.7, 0.1), k.lamp("ffd890", 1.6))
		light(Vector3(s[0], 3, -2.5), "ffc070", 9.0, 2.0)
	k.box(Vector3(27, 8.2, -9), Vector3(6.2, 2.6, 5), k.m("5c6876", {"mode": 7, "b": "6a4a3a", "grid": Vector4(0.7, 1, 1, 1), "metal": 0.3, "rough": 0.6}))   # a flat top on this shed: the rooftop pad of nearly square windows
	k.box(Vector3(27, 10.8, -9), Vector3(6.8, 0.3, 5.6), k.m("8a96a4"))
	roof(27, 11.1, -6.6)
	var cols := ["b0392e", "2e6fb0", "d1a23a", "3b8a4a", "8a5ab0", "c8c4bc", "d0682c"]
	for q in [[-86, 3], [-79, 5], [-39.5, 5], [-33, 5], [-26.5, 3], [-7, 5], [-0.5, 5], [6, 2], [13, 5], [40, 4], [46.5, 5], [53, 5], [65, 3]]:
		for j in int(q[1]):
			for d in 2:
				k.box(Vector3(q[0] + rf(-0.15, 0.15), j * 2.6, -7.5 - d * 3.0), Vector3(6.1, 2.52, 2.6), k.m(pick(cols), {"mode": 7, "b": "4a342c", "grid": Vector4(0.42, 1, 1, 1), "rough": 0.6, "grime": 0.55}))
			k.box(Vector3(q[0] - 1.4, j * 2.6 + 1.2, -6.17), Vector3(1.9, 0.6, 0.03), k.m("e8e4dc"))
		if int(q[1]) >= 5:
			roof(q[0], int(q[1]) * 2.6, -6.2)
	k.box(Vector3(-15.5, 0, -11), Vector3(4, 14, 4), k.m("c8c4ba", {"mode": 9}))
	k.box(Vector3(-15.5, 14, -11), Vector3(7, 3, 6), k.m("3a4a5c", {"mode": 2, "ext": Vector3(7, 3, 6), "grid": Vector4(1.2, 2.5, 0.85, 0.6), "lit": 1.0, "lit_a": "9fe8ff", "lit_b": "ffe0a0", "b": "8a96a4"}))
	k.box(Vector3(-15.5, 17, -11), Vector3(7.6, 0.4, 6.6), k.m("8a96a4"))
	roof(-15.5, 17.4, -8)
	for q in [[-62, 21], [20, 23], [62, 20]]:
		_crane(q[0], q[1])
	# The quay's edge with bollards, then the basin (drawn live).
	plane(-130, 130, -16, 12, 0.02, k.m("5c6068", {"mode": 6, "rough": 0.7}))
	for i in 24:
		k.box(Vector3(-92 + i * 8.0, 0.04, 8.2), Vector3(4.0, 0.04, 0.6), k.m("d1a23a", {"grime": 0.9}))
	k.box(Vector3(0, -3.2, 12.4), Vector3(260, 3.3, 0.9), k.m("6a6a6c", {"mode": 9}))
	for i in 20:
		k.cyl(Vector3(-92 + i * 9.7, 0.1, 11.6), 0.42, 0.34, 0.9, k.m("23262e", {"metal": 0.5}))
		k.ball(Vector3(-92 + i * 9.7, 1.0, 11.6), 0.5, k.m("23262e", {"metal": 0.5}), Vector3(1, 0.5, 1))
	for i in 12:
		lamp_post(-83 + i * 15.0, 9.4, 6.0, "ffd9a0", true)
	plane(-260, 260, 12.8, 118, -1.6, k.m("0a1e36", {"rough": 0.12, "metal": 0.4}))

func _crane(x: float, h: float) -> void:
	var c = k.m(["d08a2c", "3a7a9c"][int(absf(x) / 2.0) % 2], {"rough": 0.5, "metal": 0.3, "grime": 0.6})
	var ink = k.m("20242c")
	var z := -20.0
	for sx in [-3.2, 3.2]:
		for sz in [-3.0, 3.0]:
			k.box(Vector3(x + sx, 0, z + sz), Vector3(0.8, h, 0.8), c)
		k.rod(Vector3(x + sx, 4, z + 3), Vector3(x + sx, h * 0.62, z - 3), 0.2, c)
	for y in [h * 0.35, h * 0.68]:
		k.box(Vector3(x, y, z + 3), Vector3(6.4, 0.7, 0.7), c)
	k.rod(Vector3(x - 3.2, h * 0.38, z + 3), Vector3(x + 3.2, h * 0.68, z + 3), 0.18, c)
	k.box(Vector3(x, h, z), Vector3(8.4, 0.7, 7.4), c)
	k.box(Vector3(x - 2, h + 0.7, z + 1.4), Vector3(25, 1.1, 1.2), c)                 # the boom
	for i in 16:
		k.rod(Vector3(x - 14 + i * 1.5, h + 0.8, z + 2.1), Vector3(x - 13.25 + i * 1.5, h + 1.7, z + 2.1), 0.07, ink)
	k.box(Vector3(x + 1.2, h + 0.7, z + 1.2), Vector3(1.0, 6.0, 1.0), c)
	k.rod(Vector3(x + 1.2, h + 6.6, z + 1.2), Vector3(x - 13.5, h + 1.8, z + 1.2), 0.12, c)
	k.rod(Vector3(x + 1.2, h + 6.6, z + 1.2), Vector3(x + 9.8, h + 1.8, z + 1.2), 0.12, c)
	k.box(Vector3(x - 5.4, h - 1.6, z + 2.4), Vector3(2.0, 1.7, 1.8), k.m("24303c", {"glow": "bfe8ff", "glow_k": 0.8}))
	for s in [-0.8, 0.8]:
		k.rod(Vector3(x - 9 + s, h + 0.7, z + 2), Vector3(x - 9 + s, h - 4, z + 2), 0.06, ink)
	k.box(Vector3(x - 9, h - 6.4, z + 2), Vector3(5.4, 2.4, 2.4), k.m("b0392e", {"mode": 7, "b": "4a342c", "grid": Vector4(0.42, 1, 1, 1)}))
	k.ball(Vector3(x + 1.2, h + 6.9, z + 1.2), 0.26, k.lamp("ff3020", 7.0))
	spots.red.append(Vector3(x + 1.2, h + 6.9, z + 1.2))

func _lighthouse(x: float, z: float) -> void:
	for i in 9:
		k.ball(Vector3(x + rf(-8, 8), -1.5, z + rf(-3, 3)), rf(2.4, 4.4), k.m("3a4250", {"mode": 9, "rough": 1.0}), Vector3(1.3, 0.7, 1))
	for i in 5:
		k.cyl(Vector3(x, 1.0 + i * 4.4, z), 3.0 - i * 0.24, 2.76 - i * 0.24, 4.4, k.m("e4e0d4" if i % 2 == 0 else "b8362e", {"rough": 0.7}), Vector3.ZERO, 28)
	k.cyl(Vector3(x, 23.0, z), 2.7, 2.7, 0.5, k.m("2a3038"), Vector3.ZERO, 28)
	k.cyl(Vector3(x, 23.5, z), 1.4, 1.4, 2.4, k.lamp("ffedb0", 5.0), Vector3.ZERO, 20)
	k.dome(Vector3(x, 25.9, z), 1.8, 1.6, k.m("b8362e"))
	spots.beam.append(Vector3(x, 24.7, z))

func _ship(x: float, z: float) -> void:
	var hull := PackedVector2Array([Vector2(-37, 7), Vector2(-35, -1.5), Vector2(33, -1.5), Vector2(40, 8.6), Vector2(33, 7)])
	k.slab(hull, 9, Vector3(x, 0, z), k.m("23354c", {"rough": 0.6, "grime": 0.7}))
	k.box(Vector3(x - 1, -1.5, z), Vector3(68, 1.7, 9.2), k.m("8a2e28"))
	var cols := ["b0392e", "2e6fb0", "d1a23a", "3b8a4a", "c8c4bc", "d0682c"]
	for i in 9:
		for j in r.randi_range(2, 4):
			k.box(Vector3(x - 20 + i * 5.9, 7 + j * 2.4, z + 2), Vector3(5.6, 2.3, 5), k.m(pick(cols), {"mode": 7, "b": "4a342c", "grid": Vector4(0.42, 1, 1, 1)}))
	k.box(Vector3(x - 30, 7, z), Vector3(7, 13, 8), k.m("d4d2ca", {"mode": 2, "ext": Vector3(7, 13, 8), "grid": Vector4(1.1, 2.0, 0.5, 0.4), "lit": 0.8, "b": "a0a0a0"}))
	k.box(Vector3(x - 30, 17.4, z + 4.1), Vector3(7.6, 1.2, 0.3), k.lamp("cfeeff", 2.0))
	k.cyl(Vector3(x - 31, 20, z), 1.3, 1.2, 4, k.m("b0392e"))
	spots.smoke.append(Vector3(x - 31, 24, z))

# ---------- 5: Capital Siege ----------

func _columns(x: float, y: float, z: float, w: float, h: float, n: int, mat) -> void:
	for i in n:
		var cx := x - w / 2 + w * (i + 0.5) / n
		k.cyl(Vector3(cx, y + 0.3, z), 0.42, 0.35, h - 0.7, mat, Vector3.ZERO, 14)
		k.box(Vector3(cx, y, z), Vector3(1.05, 0.3, 1.05), mat)
		k.box(Vector3(cx, y + h - 0.42, z), Vector3(1.05, 0.42, 1.05), mat)

func _hall(x: float, z: float, w: float, h: float, d: float) -> void:
	var pale = k.m("ecdcc0", {"rough": 0.85, "grime": 0.7})
	k.box(Vector3(x, 0, z), Vector3(w, h, d), k.m("d8c4a4", {"mode": 2, "ext": Vector3(w, h, d), "seed": rf(0, 40), "grid": Vector4(1.9, 3.4, 0.38, 0.5), "lit": 0.4, "b": "f0e2c8",
		"lit_a": "ffc060", "lit_b": "ffd890", "lit_k": 1.6, "grime": 0.6}))
	k.box(Vector3(x, h, z), Vector3(w + 0.8, 0.6, d + 0.8), pale)
	k.box(Vector3(x, h + 0.6, z), Vector3(w + 0.2, 0.7, d + 0.2), pale)

func _capital() -> void:
	plane(-260, 260, -400, 0, -0.05, k.m("4a3a34", {"mode": 6}))
	for i in 34:                                                 # the city behind, some of it broken open
		var bx := -170.0 + i * 10.4 + rf(-2, 2)
		var bh := rf(14, 36)
		block(bx, rf(-130, -95), rf(7, 12), bh, 8, {"wall": "5a3a38", "trim": "6a4640", "grid": Vector4(1.3, 1.6, 0.5, 0.5), "lit": 0.25, "lit_a": "ff9a4a", "lit_c": "ff6a2a"})
		if i % 3 == 0:
			_ruin(bx, bh, rf(-112, -100))
	var stone = k.m("e2d0b2", {"mode": 9, "grime": 0.8})
	var pale = k.m("ecdcc0", {"rough": 0.85, "grime": 0.7})
	# The capitol: wings, portico, drum, dome, lantern.
	_hall(-11.2, -12, 9.5, 11.0, 10)
	_hall(11.2, -12, 9.5, 11.0, 10)
	_hall(0, -14, 14, 12.4, 13)
	roof(-11.2, 12.3, -7)
	roof(11.2, 12.3, -7)
	for i in 7:
		k.box(Vector3(0, i * 0.3, -3.6 - i * 0.42), Vector3(16 - i * 0.5, 0.3, 5), stone)
	_columns(0, 2.1, -5.3, 11.5, 7.6, 7, pale)
	k.box(Vector3(0, 9.7, -6.2), Vector3(12.6, 0.8, 3.4), pale)
	k.slab(PackedVector2Array([Vector2(-6.6, 0), Vector2(6.6, 0), Vector2(0, 2.8)]), 3.4, Vector3(0, 10.5, -6.2), pale)
	k.slab(PackedVector2Array([Vector2(-4.9, 0), Vector2(4.9, 0), Vector2(0, 2.05)]), 0.1, Vector3(0, 10.8, -4.5), stone)
	k.cyl(Vector3(0, 13.4, -14), 6.2, 6.2, 1.2, pale, Vector3.ZERO, 40)
	k.cyl(Vector3(0, 14.6, -14), 4.4, 4.4, 5.0, k.m("cbb594", {"glow": "ffb050", "glow_k": 0.25}), Vector3.ZERO, 40)
	for i in 22:
		var a := TAU * i / 22.0
		k.cyl(Vector3(cos(a) * 5.4, 14.6, -14 + sin(a) * 5.4), 0.34, 0.3, 4.6, pale, Vector3.ZERO, 12)
	k.cyl(Vector3(0, 19.2, -14), 6.0, 5.8, 0.9, pale, Vector3.ZERO, 40)
	k.dome(Vector3(0, 20.1, -14), 5.4, 6.6, k.m("dcccae", {"rough": 0.6, "grime": 0.6}), 40)
	for i in 16:
		var a2 := TAU * i / 16.0
		var last := Vector3.ZERO
		for j in 9:
			var t := PI * 0.5 * j / 9.0
			var p2 := Vector3(cos(a2) * 5.45 * cos(t), 20.1 + 6.68 * sin(t), -14 + sin(a2) * 5.45 * cos(t))
			if j > 0:
				k.rod(last, p2, 0.11, pale, 6)
			last = p2
	k.cyl(Vector3(0, 26.4, -14), 1.5, 1.3, 2.4, k.m("dcccae", {"glow": "ffc060", "glow_k": 1.6}), Vector3.ZERO, 16)
	k.dome(Vector3(0, 28.8, -14), 1.4, 1.5, pale, 20)
	k.rod(Vector3(0, 30, -14), Vector3(0, 33.4, -14), 0.13, k.m("e8c860", {"metal": 0.8, "rough": 0.3}))
	for q in [-4.5, 0.0, 4.5]:
		light(Vector3(q, 3.5, -3.2), "ffb060", 9.0, 2.2)
	light(Vector3(0, 17, -6), "ffa050", 14.0, 2.6)
	# Ministries and museums left and right.
	var x := 21.5
	var n := 0
	while x < 96.0:
		var w := rf(9, 12.5)
		var h: float = [13.0, 9.5, 15.5, 11.6][n % 4]
		for s in [-1.0, 1.0]:
			var cx: float = s * (x + w / 2 - 4.0)
			_hall(cx, -11, w, h, 9)
			if n % 2 == 0:
				_columns(cx, 0.4, -5.8, w - 1.0, h - 1.6, 6, pale)
				k.box(Vector3(cx, h - 1.2, -6.0), Vector3(w, 1.0, 1.6), pale)
			else:
				for i in 3:
					k.box(Vector3(cx - w * 0.3 + i * w * 0.3, h * 0.25, -6.42), Vector3(1.2, h * 0.52, 0.08), k.m("9a2a24" if i != 1 else "d0a040", {"rough": 0.9}))
			roof(cx, h + 1.3, -7)
			spots.burn.append(Vector3(cx + 1.5, h * 0.6, -6.3))
		x += w + rf(0.8, 2.0)
		n += 1
	# The obelisk and the plaza.
	k.box(Vector3(-32, 0, -30), Vector3(6, 2, 6), stone)
	k.cyl(Vector3(-32, 2, -30), 2.0, 1.3, 29, stone, Vector3(0, 45, 0), 4)
	k.spire(Vector3(-32, 31, -30), 1.3, 2.4, pale)
	k.ball(Vector3(-32, 33.6, -30), 0.2, k.lamp("ff3020", 7.0))
	spots.red.append(Vector3(-32, 33.6, -30))
	plane(-130, 130, -4.6, 60, 0.03, k.m("b09a84", {"mode": 9, "rough": 0.6, "grime": 0.7}))
	plane(-130, 130, 60, 118, 0.0, k.m("5a4a44", {"mode": 6, "rough": 0.6}))
	for i in 14:
		lamp_post(-84.5 + i * 13.0, 5.5, 5.0, "ffc070", true)
	for q in [[-19, 26], [24, 30], [-52, 34], [63, 26], [2, 44]]:       # craters and broken stone
		k.cyl(Vector3(q[0], -0.02, q[1]), 3.4, 3.0, 0.08, k.m("2c211e"), Vector3.ZERO, 14)
		for i in 9:
			var a3 := rf(0, TAU)
			var s2 := rf(0.3, 0.9)
			k.box(Vector3(q[0] + cos(a3) * 3.4, 0, q[1] + sin(a3) * 3.4), Vector3(s2, s2 * 0.7, s2), k.m("8a7866", {"rough": 1.0}), Vector3(rf(-20, 20), rf(0, 90), rf(-20, 20)))
	for q in [[-37, 18], [40, 20]]:                                      # tank traps
		for i in 3:
			for a4 in [Vector3(1, 1, 0.3), Vector3(-1, 1, 0.3), Vector3(0, 1, -1)]:
				k.rod(Vector3(q[0] + i * 2.8, 0.9, q[1]) - a4 * 0.95, Vector3(q[0] + i * 2.8, 0.9, q[1]) + a4 * 0.95, 0.14, k.m("4a3a34", {"metal": 0.5}))

func _ruin(x: float, h: float, z: float) -> void:
	for i in 7:
		k.box(Vector3(x + rf(-4, 4), h - rf(0, 1), z + 4), Vector3(rf(1, 2.4), rf(1, 4.0), 1.5), k.m("4a2e2c", {"rough": 1.0}), Vector3(0, 0, rf(-18, 18)))
	k.box(Vector3(x + rf(-2, 2), h * 0.55, z + 4.3), Vector3(rf(2, 3.4), rf(2, 4), 0.3), k.m("1a0c0c", {"glow": "ff5a20", "glow_k": 1.6}))
	spots.burn.append(Vector3(x, h * 0.6, z + 4))
	spots.smoke.append(Vector3(x, h, z))

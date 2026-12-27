extends RefCounted

## Road Rage's spectators (2026-12-27, third round; owner: "keep working on the graphics for the spectators").
## Real figures now: faces that shout and laugh, bent arms that wave, children and grown-ups, hair of eight kinds,
## clothes of the country the road runs through (togas in Rome, kimonos and straw hats in Japan, robes in the desert,
## bobble hats and scarves in the snow ...), flags, foam fingers, balloons, horns, phones and boards with the logo.
## Every vertex carries two numbers for the shader: UV.x = how much it swings with the arm (left -, right +),
## UV.y = whose it is (each person hops, waves and leans at a moment of their own).

const SHIRTS := [Color("e23b2e"), Color("ffd23f"), Color("3aa0ff"), Color("3ed6a0"), Color("f4f4f4"), Color("a35bd6"), Color("ff8a2a"), Color("ff7ab0"), Color("2b3a67")]
const SKINS := [Color("f3cba6"), Color("cf9263"), Color("91603f"), Color("e6b68c"), Color("603e2b")]
const HAIRS := [Color("2a1c14"), Color("5a3a20"), Color("d9b25a"), Color("9a3a20"), Color("8a8a90"), Color("15151c")]

const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float party = 1.0;
void vertex() {
	float r = fract(sin(UV.y * 91.7 + dot(MODEL_MATRIX[3].xz, vec2(0.37, 1.73))) * 43758.5);
	float t = TIME * (4.6 + 3.0 * r) + r * 40.0;
	float busy = step(0.4, fract(r * 7.7 + floor(TIME * 0.35 + r * 9.0) * 0.37));
	VERTEX.y += 0.17 * party * max(0.0, sin(t)) * busy;
	VERTEX.x += sin(TIME * 1.7 + r * 30.0) * 0.045 * VERTEX.y * 0.4;
	float a = abs(UV.x);
	VERTEX.x += sin(t * 1.35 + UV.x * 1.5) * 0.2 * a * (0.4 + 0.6 * busy);
	VERTEX.y += cos(t * 1.35) * 0.06 * a;
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.92;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
"""
static func cheer(w) -> Material:
	if w.crowd_mat == null:
		w.crowd_mat = ShaderMaterial.new()
		w.crowd_mat.shader = w.Fx._shader(SHADER)
	return w.crowd_mat

## Clothes: how people dress where the road runs. Everywhere some wear everyday things.
static func _dress(theme: String, rng: RandomNumberGenerator) -> String:
	var own: String = {"rome": "toga", "japan": "kimono", "desert": "robe", "egypt": "robe", "snow": "winter", "mountain": "hike", "tropical": "beach", "lava": "fire", "city": "neon"}.get(theme, "")
	return own if own != "" and rng.randf() < 0.62 else ("" if theme != "snow" else "winter")

## One person facing +z, their feet at `p`: about 1.55 m, children two thirds of it.
static func person(w, st: SurfaceTool, far: SurfaceTool, p: Vector3, rng: RandomNumberGenerator, dim: float, seated: bool = false, theme: String = "") -> void:
	var child := rng.randf() < 0.24
	var k := rng.randf_range(0.66, 0.76) if child else rng.randf_range(0.95, 1.12)
	var wide := rng.randf_range(0.88, 1.2)
	var id := rng.randf()
	var T := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis.from_scale(Vector3.ONE * k), p)
	var c := func(x: Color) -> Color: return x.darkened(dim)
	var skin: Color = c.call(SKINS[rng.randi() % SKINS.size()])
	var hair: Color = c.call(HAIRS[rng.randi() % HAIRS.size()])
	var shirt: Color = c.call(SHIRTS[rng.randi() % SHIRTS.size()])
	var second: Color = c.call(SHIRTS[rng.randi() % SHIRTS.size()])
	var pants: Color = c.call([Color("2b3350"), Color("4a4d58"), Color("8a7a58"), Color("1f2430"), Color("3f5f8f")][rng.randi() % 5])
	var dress := _dress(theme, rng)
	var long: bool = dress in ["toga", "kimono", "robe"]
	match dress:
		"toga":
			shirt = c.call([Color("f6f1e4"), Color("efe6d0"), Color("f3e9e2")][rng.randi() % 3])
			second = c.call([Color("a5282a"), Color("6a2a7a"), Color("c99a2e")][rng.randi() % 3])
		"kimono":
			shirt = c.call([Color("2f4f9a"), Color("c0394a"), Color("f0a0b8"), Color("3a7a6a"), Color("6a4a9a")][rng.randi() % 5])
			second = c.call([Color("f4d35a"), Color("f7f2e8"), Color("e0483a")][rng.randi() % 3])
		"robe":
			shirt = c.call([Color("f4ecd8"), Color("7aa6c8"), Color("d9b88a"), Color("b5654a")][rng.randi() % 4])
			second = c.call([Color("c0392b"), Color("1fa39a"), Color("e8b03a")][rng.randi() % 3])
		"neon":
			shirt = c.call(Color("23253c"))
			second = [Color("ff3fa4"), Color("29d9ff"), Color("b8ff3f")][rng.randi() % 3]
	var hip := 0.04 if seated else 0.66
	var chest := hip + 0.36
	var head := Vector3(0, hip + 0.86, 0.02)
	st.set_uv(Vector2(0, id))
	if far != null:
		far.set_uv(Vector2(0, id))
		w.box(far, T * w.at(0, hip * 0.5 + 0.02, 0.12 if seated else 0.0), Vector3(0.42 * wide, maxf(hip, 0.2), 0.42 if seated else 0.24), shirt if long else pants)
		w.box(far, T * w.at(0, hip + 0.3, 0), Vector3(0.52 * wide, 0.6, 0.32), shirt)
		w.box(far, T * w.at(0, hip + 0.82, 0.02), Vector3(0.34, 0.36, 0.34), skin)
		w.box(far, T * w.at(0, hip + 1.03, -0.03), Vector3(0.4, 0.16, 0.4), hair)
	# legs
	var shorts := not long and dress != "winter" and rng.randf() < 0.4
	for sx: float in [-0.13, 0.13]:
		if seated:
			w.rod(st, T * Vector3(sx, hip + 0.06, 0.0), T * Vector3(sx * 1.2, hip + 0.1, 0.42), 0.105 * k, pants, 6, 0.09 * k)
			w.rod(st, T * Vector3(sx * 1.2, hip + 0.1, 0.42), T * Vector3(sx * 1.2, hip - 0.32, 0.5), 0.085 * k, skin if shorts else pants, 5, 0.07 * k)
		elif not long:
			w.rod(st, T * Vector3(sx, 0.7, 0.0), T * Vector3(sx * 1.15, 0.36, 0.03), 0.115 * k * wide, pants, 6, 0.095 * k)
			w.rod(st, T * Vector3(sx * 1.15, 0.38, 0.03), T * Vector3(sx * 1.25, 0.06, 0.0), 0.08 * k, skin if shorts else pants, 6, 0.065 * k)
		if not seated:
			w.ball(st, T * Transform3D(Basis.from_scale(Vector3(0.8, 0.55, 1.35)), Vector3(sx * 1.25, 0.06, 0.07)), 0.115, c.call(Color("f1f1f4")) if not long else c.call(Color("8a5a34")), 6, 3)
	# the body: hips, waist, chest and shoulders
	if long:
		w.cyl(st, T * w.at(0, 0.08 if not seated else hip - 0.02, 0.0), 0.33 * wide, 0.22 * wide, hip + 0.22 if not seated else 0.28, shirt, 9)
	w.cyl(st, T * w.at(0, hip - 0.04, 0), 0.2 * wide, 0.235 * wide, 0.42, shirt, 8)
	w.ball(st, T * Transform3D(Basis.from_scale(Vector3(1.12 * wide, 0.92, 0.84)), Vector3(0, chest + 0.06, 0)), 0.25, shirt, 9, 6)
	match dress:
		"toga":
			w.rod(st, T * Vector3(-0.24, chest + 0.24, 0.08), T * Vector3(0.24, hip - 0.02, 0.2), 0.075 * k, second, 5)
		"kimono":
			w.cyl(st, T * w.at(0, hip + 0.06, 0), 0.25 * wide, 0.25 * wide, 0.17, second, 9)
			w.rod(st, T * Vector3(-0.13, chest + 0.24, 0.16), T * Vector3(0.05, hip + 0.2, 0.23), 0.03 * k, second, 4)
			w.rod(st, T * Vector3(0.13, chest + 0.24, 0.16), T * Vector3(-0.02, hip + 0.2, 0.22), 0.03 * k, second, 4)
		"robe":
			w.cyl(st, T * w.at(0, hip + 0.04, 0), 0.24 * wide, 0.24 * wide, 0.08, second, 9)
		"winter":        # a padded jacket and a scarf
			for q in 2:
				w.ring(st, T * w.at(0, hip + 0.1 + q * 0.19, 0), 0.225 * wide, 0.055, shirt.darkened(0.12), 9, 4)
			w.ring(st, T * w.at(0, hip + 0.62, 0), 0.13, 0.065, second, 8, 5)
			w.rod(st, T * Vector3(0.09, hip + 0.6, 0.13), T * Vector3(0.12, hip + 0.26, 0.27), 0.05 * k, second, 5)
		_:
			match rng.randi() % 4:
				0:       # a stripe round the chest
					w.cyl(st, T * w.at(0, chest - 0.04, 0), 0.272 * wide, 0.278 * wide, 0.12, second, 9)
				1:       # an open jacket
					for s: float in [-1.0, 1.0]:
						w.ball(st, T * Transform3D(Basis.from_scale(Vector3(0.62 * wide, 1.35, 0.95)), Vector3(s * 0.15 * wide, chest - 0.06, -0.01)), 0.245, second, 7, 5)
				2:       # a badge on it
					w.cyl(st, T * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, chest + 0.03, 0.19)), 0.1, 0.09, 0.05, second, 8)
	w.cyl(st, T * w.at(0, hip + 0.56, 0), 0.075, 0.07, 0.16, skin, 6)
	# the head, a face that shouts or laughs
	w.ball(st, T * Transform3D(Basis.from_scale(Vector3(0.94, 1.08, 0.97)), head), 0.205, skin, 10, 7)
	w.ball(st, T * Transform3D(Basis.IDENTITY, head + Vector3(0, -0.02, 0.2)), 0.035, skin.darkened(0.08), 5, 3)
	for s: float in [-1.0, 1.0]:
		w.ball(st, T * Transform3D(Basis.IDENTITY, head + Vector3(s * 0.2, 0.0, 0.0)), 0.045, skin.darkened(0.06), 5, 3)
		w.ball(st, T * Transform3D(Basis.from_scale(Vector3(0.9, 1.25, 0.5)), head + Vector3(s * 0.075, 0.045, 0.175)), 0.036, c.call(Color.WHITE), 6, 4)
		w.ball(st, T * Transform3D(Basis.from_scale(Vector3(0.9, 1.2, 0.5)), head + Vector3(s * 0.073, 0.045, 0.192)), 0.02, Color("1a1420"), 5, 3)
		w.box(st, T * Transform3D(Basis(Vector3.BACK, s * -0.18), head + Vector3(s * 0.078, 0.112, 0.178)), Vector3(0.075, 0.018, 0.02), hair.darkened(0.2))
	var loud := rng.randf() < 0.55
	w.ball(st, T * Transform3D(Basis.from_scale(Vector3(1.35 if not loud else 1.0, 0.75 if not loud else 1.2, 0.4)), head + Vector3(0, -0.088, 0.172)), 0.045, c.call(Color("6a1a22")), 7, 4)
	w.box(st, T * Transform3D(Basis.IDENTITY, head + Vector3(0, -0.066 if not loud else -0.052, 0.19)), Vector3(0.08, 0.018, 0.012), c.call(Color.WHITE))
	_hair(w, st, T, head, rng, dress, hair, shirt, second, c, child)
	# arms: from the shoulder over a bent elbow to the hand
	var pose := rng.randf()
	for s: float in [-1.0, 1.0]:
		var sh := Vector3(s * 0.255 * wide, chest + 0.17, 0.0)
		var up: bool = pose < 0.34 or (pose < 0.78 and s > 0.0)
		var el := sh + (Vector3(s * 0.16, 0.13, 0.08) if up else Vector3(s * 0.09, -0.24, 0.02))
		var ha := el + (Vector3(s * rng.randf_range(-0.05, 0.1), 0.27, 0.04) if up else Vector3(-s * 0.12, -0.08, 0.2))
		if pose > 0.9:          # clapping: both hands before the chest
			el = sh + Vector3(s * 0.12, -0.18, 0.12)
			ha = Vector3(s * 0.045, chest + 0.12, 0.36)
		var sleeve := shirt if dress != "neon" else second
		var bare := not (dress in ["winter", "kimono", "robe"]) and rng.randf() < 0.75
		st.set_uv(Vector2(0, id))
		var mid_uv := Vector2(s * 0.4 if up else 0.0, id)
		w.rod(st, T * sh, T * el, 0.078 * k, sleeve, 6, 0.064 * k)
		st.set_uv(mid_uv)
		w.rod(st, T * el, T * ha, 0.058 * k, skin if bare else sleeve, 6, 0.046 * k)
		st.set_uv(Vector2(s * (1.0 if up else 0.1), id))
		w.ball(st, T * Transform3D(Basis.IDENTITY, ha), 0.066, skin if dress != "winter" else second, 6, 4)
		if up and far != null:
			far.set_uv(Vector2(s * 0.6, id))
			var way := (ha - sh).normalized()
			w.box(far, T * Transform3D(Basis(Quaternion(Vector3.UP, way)), (sh + ha) / 2.0), Vector3(0.13, 0.5, 0.13), skin if bare else sleeve)
			far.set_uv(Vector2(0, id))
		if up and s > 0.0:
			_prop(w, st, far, T, ha, rng, second, c)
		st.set_uv(Vector2(0, id))

static func _hair(w, st: SurfaceTool, T: Transform3D, h: Vector3, rng: RandomNumberGenerator, dress: String, hair: Color, shirt: Color, second: Color, c: Callable, child: bool) -> void:
	var cap := func(col: Color, size: float = 0.222) -> void:
		w.ball(st, T * Transform3D(Basis(Vector3.RIGHT, -0.28) * Basis.from_scale(Vector3(0.97, 1.0, 1.0)), h + Vector3(0, 0.055, -0.035)), size, col, 9, 6)
	match dress:
		"toga":
			cap.call(hair)
			w.ring(st, T * Transform3D(Basis(Vector3.RIGHT, -0.2), h + Vector3(0, 0.11, 0)), 0.2, 0.026, c.call(Color("4f8a3a")), 10, 4)
			return
		"kimono":
			if rng.randf() < 0.5:      # a pointed straw hat
				w.cyl(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.1, 0)), 0.38, 0.0, 0.22, c.call(Color("dcbf7a")), 12)
				cap.call(hair, 0.21)
			else:                      # a bun with a pin
				cap.call(hair)
				w.ball(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.27, -0.07)), 0.1, hair, 7, 5)
				w.rod(st, T * (h + Vector3(-0.17, 0.32, -0.07)), T * (h + Vector3(0.17, 0.25, -0.07)), 0.014, second, 4)
			return
		"robe":                        # a headscarf with a band
			cap.call(c.call(Color("f7f2e4")), 0.236)
			w.box(st, T * Transform3D(Basis(Vector3.RIGHT, 0.12), h + Vector3(0, -0.13, -0.17)), Vector3(0.4, 0.4, 0.1), c.call(Color("f0e8d4")))
			w.ring(st, T * Transform3D(Basis(Vector3.RIGHT, -0.15), h + Vector3(0, 0.12, -0.01)), 0.208, 0.026, second, 10, 4)
			return
		"winter":                      # a bobble hat
			cap.call(second, 0.235)
			w.ring(st, T * Transform3D(Basis(Vector3.RIGHT, -0.22), h + Vector3(0, 0.07, 0.0)), 0.2, 0.045, c.call(Color("f7f9ff")), 10, 5)
			w.ball(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.31, -0.08)), 0.075, c.call(Color("f7f9ff")), 7, 5)
			return
		"hike":
			cap.call(hair, 0.214)
			w.cyl(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.12, 0)), 0.31, 0.29, 0.03, c.call(Color("4f6a3a")), 11)
			w.cyl(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.14, 0)), 0.2, 0.13, 0.19, c.call(Color("5a7a44")), 9)
			w.rod(st, T * (h + Vector3(0.17, 0.18, 0.05)), T * (h + Vector3(0.24, 0.44, -0.04)), 0.022, c.call(Color("e23b2e")), 4, 0.004)
			return
		"neon":                        # spikes and glasses
			cap.call(hair)
			for q in 4:
				w.cyl(st, T * Transform3D(Basis(Vector3.RIGHT, 0.5 - q * 0.42), h + Vector3(0, 0.17 - 0.03 * absf(q - 1.0), 0.1 - q * 0.09)), 0.07, 0.0, 0.2, second, 5)
			w.box(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.045, 0.19)), Vector3(0.3, 0.075, 0.05), second)
			return
		"beach":
			if rng.randf() < 0.55:
				w.box(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.045, 0.19)), Vector3(0.28, 0.075, 0.04), Color("15151c"))
			w.ring(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, -0.28, 0.03)), 0.16, 0.055, c.call([Color("ff7ab0"), Color("ffd23f"), Color("ffffff")][rng.randi() % 3]), 9, 4)      # flowers
	match rng.randi() % (8 if not child else 6):
		0:       # a cap with a peak
			cap.call(shirt.darkened(0.1), 0.23)
			w.box(st, T * Transform3D(Basis(Vector3.RIGHT, 0.12), h + Vector3(0, 0.1, 0.25)), Vector3(0.27, 0.03, 0.19), second)
			w.ball(st, T * Transform3D(Basis.IDENTITY, h + Vector3(0, 0.27, -0.09)), 0.028, second, 4, 3)
		1:       # a ponytail
			cap.call(hair)
			w.ball(st, T * Transform3D(Basis(Vector3.RIGHT, 0.5) * Basis.from_scale(Vector3(0.7, 1.7, 0.7)), h + Vector3(0, -0.05, -0.27)), 0.1, hair, 6, 5)
		2:       # long, over the shoulders
			cap.call(hair, 0.228)
			w.ball(st, T * Transform3D(Basis.from_scale(Vector3(1.1, 1.35, 0.55)), h + Vector3(0, -0.13, -0.13)), 0.2, hair, 8, 5)
		3:       # curls
			for q in 9:
				var a := TAU * q / 8.0
				var o := Vector3(cos(a) * 0.15, 0.11 + 0.05 * (q % 2), sin(a) * 0.15 - 0.05) if q < 8 else Vector3(0, 0.22, -0.03)
				w.ball(st, T * Transform3D(Basis.IDENTITY, h + o), 0.1, hair, 6, 4)
		4:       # short, with a fringe
			cap.call(hair)
			w.box(st, T * Transform3D(Basis(Vector3.RIGHT, -0.25), h + Vector3(0.03, 0.15, 0.16)), Vector3(0.26, 0.07, 0.1), hair)
		5:       # two bunches
			cap.call(hair)
			for s: float in [-1.0, 1.0]:
				w.ball(st, T * Transform3D(Basis.IDENTITY, h + Vector3(s * 0.23, 0.05, -0.06)), 0.095, hair, 6, 4)
				w.ring(st, T * Transform3D(Basis(Vector3.BACK, PI / 2.0), h + Vector3(s * 0.17, 0.05, -0.06)), 0.045, 0.02, second, 6, 3)
		6:       # bald, with a beard
			w.ball(st, T * Transform3D(Basis.from_scale(Vector3(0.95, 0.75, 0.7)), h + Vector3(0, -0.12, 0.075)), 0.17, hair, 8, 5)
			w.ball(st, T * Transform3D(Basis.from_scale(Vector3(1.1, 0.7, 0.5)), h + Vector3(0, -0.085, 0.19)), 0.04, c.call(Color("6a1a22")), 6, 3)
		_:       # a sun hat
			cap.call(hair, 0.214)
			w.cyl(st, T * Transform3D(Basis(Vector3.RIGHT, -0.1), h + Vector3(0, 0.12, 0)), 0.36, 0.34, 0.025, c.call(Color("f0dfb0")), 12)
			w.cyl(st, T * Transform3D(Basis(Vector3.RIGHT, -0.1), h + Vector3(0, 0.14, 0)), 0.21, 0.16, 0.17, c.call(Color("e6cf94")), 9)
			w.cyl(st, T * Transform3D(Basis(Vector3.RIGHT, -0.1), h + Vector3(0, 0.14, 0)), 0.215, 0.205, 0.05, second, 9)

## What a raised hand holds.
static func _prop(w, st: SurfaceTool, far: SurfaceTool, T: Transform3D, ha: Vector3, rng: RandomNumberGenerator, second: Color, c: Callable) -> void:
	match rng.randi() % 9:
		0, 1:       # a chequered flag
			w.rod(st, T * (ha - Vector3(0, 0.1, 0)), T * (ha + Vector3(0, 0.75, 0)), 0.016, c.call(Color("e9ecf2")), 4)
			for x in 4:
				for y in 3:
					w.box(st, T * Transform3D(Basis.IDENTITY, ha + Vector3(0.075 + x * 0.13, 0.42 + y * 0.115, 0.02 * sin(x * 1.7))), Vector3(0.13, 0.115, 0.015), c.call(Color.WHITE if (x + y) % 2 == 0 else Color("15151c")))
			if far != null:
				w.box(far, T * Transform3D(Basis.IDENTITY, ha + Vector3(0.27, 0.54, 0)), Vector3(0.52, 0.34, 0.03), c.call(Color("b9b9c0")))
		2, 3:       # a flag in two colours
			w.rod(st, T * (ha - Vector3(0, 0.1, 0)), T * (ha + Vector3(0, 0.75, 0)), 0.016, c.call(Color("e9ecf2")), 4)
			w.box(st, T * Transform3D(Basis.IDENTITY, ha + Vector3(0.28, 0.63, 0)), Vector3(0.54, 0.17, 0.02), second)
			w.box(st, T * Transform3D(Basis.IDENTITY, ha + Vector3(0.28, 0.46, 0)), Vector3(0.54, 0.17, 0.02), c.call(Color("7a3ff0")))
			if far != null:
				w.box(far, T * Transform3D(Basis.IDENTITY, ha + Vector3(0.27, 0.54, 0)), Vector3(0.52, 0.34, 0.03), second)
		4:          # a big foam finger
			var f: Color = c.call(Color("2f7af0"))
			w.box(st, T * Transform3D(Basis.IDENTITY, ha + Vector3(0, 0.17, 0)), Vector3(0.27, 0.27, 0.11), f)
			w.rod(st, T * (ha + Vector3(-0.05, 0.28, 0)), T * (ha + Vector3(-0.05, 0.58, 0)), 0.06, f, 6, 0.045)
			w.rod(st, T * (ha + Vector3(0.12, 0.12, 0)), T * (ha + Vector3(0.23, 0.26, 0)), 0.05, f, 5)
			w.box(st, T * Transform3D(Basis.IDENTITY, ha + Vector3(0, 0.17, 0.06)), Vector3(0.16, 0.05, 0.02), c.call(Color.WHITE))
		5:          # a balloon
			w.rod(st, T * ha, T * (ha + Vector3(0.05, 0.75, 0)), 0.008, c.call(Color.WHITE), 3)
			w.ball(st, T * Transform3D(Basis.from_scale(Vector3(1.0, 1.2, 1.0)), ha + Vector3(0.05, 1.0, 0)), 0.23, second.lightened(0.1), 9, 6)
			if far != null:
				w.box(far, T * Transform3D(Basis.IDENTITY, ha + Vector3(0.05, 1.0, 0)), Vector3(0.36, 0.42, 0.36), second)
		6:          # a horn
			w.cyl(st, T * Transform3D(Basis(Vector3.RIGHT, 0.9), ha), 0.02, 0.1, 0.42, c.call(Color("ffd23f")), 8)
		7:          # a phone, filming
			w.box(st, T * Transform3D(Basis.IDENTITY, ha + Vector3(0, 0.1, 0.03)), Vector3(0.12, 0.22, 0.025), Color("15151c"))
			w.box(st, T * Transform3D(Basis.IDENTITY, ha + Vector3(0.03, 0.17, 0.045)), Vector3(0.03, 0.03, 0.01), Color.WHITE)

## `count` people side by side: [the mesh, its simple version for further off]. Standing groups have a second row.
static func row(w, count: int, seed_: int, dim: float, seated: bool, theme: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st: SurfaceTool = w.new_st()
	var far: SurfaceTool = w.new_st()
	for q in count:
		var side := rng.randf_range(-0.12, 0.12)
		person(w, st, far, Vector3((q - (count - 1) / 2.0) * (1.03 if seated else 0.86) + side, 0, 0.0 if seated else side * 2.0), rng, dim, seated, theme)
	if not seated:
		for q in count - 1:        # behind them, on a log
			var x := (q - (count - 2) / 2.0) * 0.9
			person(w, st, far, Vector3(x, 0.34, -0.85 + rng.randf_range(-0.1, 0.1)), rng, dim, false, theme)
		st.set_uv(Vector2(0, 0))
		far.set_uv(Vector2(0, 0))
		for t in [st, far]:
			w.box(t, w.at(0, 0.17, -0.85), Vector3(count * 0.92, 0.34, 0.6), Color("8a6a46").darkened(dim))
	return [st.commit(), far.commit()]

## Little groups behind the barrier, all round the lap: more of them where there is something to see (the bends).
static func fans(w, dim: float) -> void:
	var tr: Dictionary = w.track
	const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
	var n: int = tr.n
	var rng := RandomNumberGenerator.new()
	rng.seed = 91 + int(tr.index)
	var groups := {}
	var last := -99
	for i in range(14, n - 12):
		var bend: float = absf(tr.curv[i])
		if i - last < (8 if bend > 1.0 / 70.0 else 19) or rng.randf() > 0.45 or Tracks.built_over(tr, i, Tracks.TAPER):
			continue
		var s := -signf(tr.curv[i]) if bend > 1.0 / 70.0 else (1.0 if rng.randf() < 0.5 else -1.0)
		var p: Vector3 = Tracks.at(tr, i, s * (float(tr.limit) + 2.4))
		if not w._clear_of_road(Vector2(p.x, p.z), float(tr.limit) + 1.6) or w.extras.gaps.has(i * 2 + (1 if s > 0.0 else 0)):
			continue
		last = i
		var to_road: Vector3 = Tracks.at(tr, i - 3, 0.0) - p       # (they look at whoever comes)
		to_road.y = 0.0
		p.y -= 0.12
		w.reserved.append([Vector2(p.x, p.z), 3.2])
		var key := "%s|%d" % [w.theme_at(i), rng.randi() % 3]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(Basis.looking_at(-to_road, Vector3.UP), p))
	for key: String in groups:
		var g := int(key.get_slice("|", 1))
		var pair: Array = w.Fx.keep("fans|%s|%.2f" % [key, dim], row.bind(w, 4 + g, 91 + g, dim, false, key.get_slice("|", 0)))
		w._place(pair[0], null, groups[key], cheer(w), pair[1])
		w.set_meta("fans", groups[key][0])

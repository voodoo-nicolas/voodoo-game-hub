extends RefCounted

## Moon Lander RELOADED: the ground, the mountains behind it and the sky, all made in code from the
## rules engine's line of heights (moon_lander_reloaded.gd `terrain`), painted by moon_lander_paint.gd. 1 = ten of the engine's units;
## x runs to the right, y up, the flight happens at z = 0. From z = -2.7 to 2.7 the ground is EXACTLY the
## engine's line; in front it falls away (nothing ever stands before the lander), behind it runs on
## into the haze. The whole ground is painted once per map, with its shadows, into one picture.

const Models = preload("res://scripts/games/moon_lander/moon_lander_models.gd")
const Paint = preload("res://scripts/games/moon_lander/moon_lander_paint.gd")

const U := 0.1
const EXTRA := 34                  # columns past each end of the map
const ROWS := [96.0, 80.0, 66.0, 54.0, 45.0, 38.0, 32.0, 27.0, 24.6, 22.4, 20.3, 18.3, 16.5, 14.8, 13.2, 11.7, 10.3, 9.0, 7.8, 6.7, 5.7, 4.8, 4.0, 3.3, 2.7, 0.0, -2.7, -4.4, -6.6, -9.4, -12.8, -17.0, -22.0, -28.0, -35.0,
	-43.0, -52.0, -62.0, -73.0, -85.0, -98.0, -112.0, -128.0, -146.0, -166.0, -188.0]
const BACK := 16.0                 # how far behind a pad the ground stays flat (the base stands there)

## One look per world. c1 / c2 = flat ground in two tones, c3 / c4 = rock in two tones, sun = its light, e = how strong,
## at = where it stands [degrees from the front to the left, degrees up], amb = the light from the sky, bounce = from the ground,
## haze = the colour distance fades to, lo / hi = the sky at the horizon and overhead, ae = the sky's light on things that are built.
const LOOK := [
	{"c1": "b3aca2", "c2": "827d79", "c3": "98918a", "c4": "55525a", "top": "a8a29a", "side": "6a666c", "rim": "fff6e8", "sun": "fff0da", "e": 2.5, "at": [66, 27], "amb": "3a4a86", "bounce": "2c2824", "ae": 0.7,
		"haze": "1d2850", "lo": "1a2450", "hi": "02030a", "neb": "38419c", "stars": 1.0, "body": 0, "detail": "craters", "size": 13.0, "grain": 0.75, "glow": 0, "gcol": "8fb4ff", "rocks": "rock", "air": "", "gloss": 0.0},
	{"c1": "d2905f", "c2": "a65c39", "c3": "e6b283", "c4": "7c3823", "top": "cf8a5c", "side": "8a4a30", "rim": "ffd9b0", "sun": "ffe4c2", "e": 2.0, "at": [60, 32], "amb": "6a5a86", "bounce": "5a2a18", "ae": 0.6,
		"haze": "c98a68", "lo": "ecb48a", "hi": "251c38", "neb": "a0482c", "stars": 0.35, "body": 1, "detail": "rock", "size": 11.0, "grain": 0.8, "glow": 0, "gcol": "ffb070", "rocks": "rock", "air": "dust", "gloss": 0.0},
	{"c1": "f2f7fb", "c2": "c3dcee", "c3": "74c3e4", "c4": "1f6fa8", "top": "dfeaf2", "side": "5b9fc6", "rim": "ffffff", "sun": "ffe4c8", "e": 1.55, "at": [62, 28], "amb": "5c8ed0", "bounce": "2a5a80", "ae": 0.65,
		"haze": "7fb4d4", "lo": "b6dcea", "hi": "050c24", "neb": "20b89a", "stars": 0.9, "body": 2, "detail": "cracks", "size": 17.0, "grain": 0.35, "glow": 0, "gcol": "38b8ff", "rocks": "shard", "air": "snow", "gloss": 0.3},
	{"c1": "57504e", "c2": "332d30", "c3": "6a5a55", "c4": "231c20", "top": "4e4644", "side": "2c2528", "rim": "ffb080", "sun": "ffc09a", "e": 2.0, "at": [58, 32], "amb": "4a4260", "bounce": "6a1c08", "ae": 0.6,
		"haze": "64301f", "lo": "e06a2a", "hi": "0e0608", "neb": "8a2410", "stars": 0.15, "body": 3, "detail": "cracks", "size": 12.0, "grain": 0.6, "glow": 1, "gcol": "ff4e0c", "rocks": "column", "fire": "ff9636", "air": "ash", "gloss": 0.08},
	{"c1": "ecc384", "c2": "d6a05e", "c3": "eccb98", "c4": "a4633a", "top": "e2b878", "side": "b07a48", "rim": "fff2cf", "sun": "fff0cc", "e": 1.85, "at": [68, 28], "amb": "6a6ea6", "bounce": "7a4a24", "ae": 0.6,
		"haze": "e8c79a", "lo": "f8dca8", "hi": "2f6ba6", "neb": "f0d0a0", "stars": 0.0, "body": 4, "detail": "ripples", "size": 9.0, "grain": 0.45, "glow": 0, "gcol": "ffe0a0", "rocks": "rock", "air": "dust", "gloss": 0.0},
	{"c1": "6a5e9c", "c2": "413f7c", "c3": "5a4690", "c4": "261d50", "top": "6456a0", "side": "3a2c70", "rim": "f3dcff", "sun": "ffdcf0", "e": 2.0, "at": [60, 32], "amb": "4a48ac", "bounce": "4a1a60", "ae": 0.7,
		"haze": "7446aa", "lo": "c86ad8", "hi": "070318", "neb": "ff4ad0", "stars": 0.9, "body": 5, "detail": "rock", "size": 12.0, "grain": 0.6, "glow": 2, "gcol": "ff52dc", "rocks": "crystal", "air": "motes", "gloss": 0.22},
	{"c1": "5f6e38", "c2": "75655a", "c3": "78646a", "c4": "33283e", "top": "76803e", "side": "4a4440", "rim": "eaf5a0", "sun": "fbf6dc", "e": 1.8, "at": [60, 34], "amb": "4c4a78", "bounce": "3a5a14", "ae": 0.6,
		"haze": "7c8a58", "lo": "c4c878", "hi": "150f2c", "neb": "30d07a", "stars": 0.4, "body": 1, "detail": "craters", "size": 13.0, "grain": 0.6, "glow": 3, "gcol": "8cff22", "rocks": "rock", "air": "motes", "gloss": 0.05},
	{"c1": "76828e", "c2": "525e6c", "c3": "68727e", "c4": "262c38", "top": "707c88", "side": "424c5a", "rim": "d6e8ff", "sun": "dce8ff", "e": 1.6, "at": [56, 40], "amb": "5a6e98", "bounce": "2a3440", "ae": 1.0,
		"haze": "5e6e82", "lo": "a4b2b8", "hi": "0c101a", "neb": "3a4a7a", "stars": 0.0, "body": 2, "detail": "rock", "size": 12.0, "grain": 0.7, "glow": 0, "gcol": "9ac8ff", "rocks": "column", "air": "rain", "gloss": 0.35},
]

static var _tex := {}

## Soft clouds of grey, seamless: used by every shader here.
static func fbm() -> Texture2D:
	if not _tex.has("fbm"):
		var n := FastNoiseLite.new()
		n.seed = 11
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.016
		n.fractal_octaves = 5
		var img := n.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_tex.fbm = ImageTexture.create_from_image(img)
	return _tex.fbm

## The surface close up: red + green = which way it leans, blue = its height.
static func detail(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var s := 256
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.022
	n.fractal_octaves = 4
	if kind == "cracks":
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 2
	elif kind == "rock":
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var img := n.get_seamless_image(s, s)
	img.convert(Image.FORMAT_L8)
	var d := img.get_data()
	if kind == "craters":
		var r := RandomNumberGenerator.new()
		r.seed = 21
		var h := PackedFloat32Array()
		h.resize(s * s)
		for i in s * s:
			h[i] = d[i] * 0.34 + 80.0
		for k in 95:
			var rad: float = 4.0 + 26.0 * pow(r.randf(), 3.2)
			var cx := r.randi() % s
			var cy := r.randi() % s
			var m := int(rad * 1.45)
			for y in range(-m, m + 1):
				for x in range(-m, m + 1):
					var q := sqrt(float(x * x + y * y)) / rad
					if q < 1.45:
						var v := (-1.0 + 1.55 * q * q) if q < 0.95 else 0.4 * (1.45 - q) / 0.5
						h[((cy + y + s) % s) * s + (cx + x + s) % s] += v * (7.0 + rad * 2.1)
		for i in s * s:
			d[i] = clampi(int(h[i]), 0, 255)
	elif kind == "ripples":
		for y in s:
			for x in s:
				var w := float(d[y * s + x]) / 255.0
				var v := 0.5 + 0.5 * sin(TAU * (float(y) / s * 9.0 + w * 0.8))
				d[y * s + x] = clampi(int(60 + 120 * pow(v, 1.6) + 50 * w), 0, 255)
	img = Image.create_from_data(s, s, false, Image.FORMAT_L8, d)
	var nm: Image = img.duplicate()
	nm.convert(Image.FORMAT_RGBA8)
	nm.bump_map_to_normal_map(5.0)
	nm.convert(Image.FORMAT_RGB8)
	var nd := nm.get_data()
	for i in s * s:
		nd[i * 3 + 2] = d[i]
	img = Image.create_from_data(s, s, false, Image.FORMAT_RGB8, nd)
	img.generate_mipmaps()
	_tex[kind] = ImageTexture.create_from_image(img)
	return _tex[kind]

static func prop_mat(look: Dictionary, tint_gloss := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Paint.shader("prop")
	m.set_shader_parameter("fbm", fbm())
	m.set_shader_parameter("to_sun", Paint.to_sun(look))
	m.set_shader_parameter("gloss", tint_gloss)
	for k in [["amb", "amb"], ["haze", "haze"]]:
		m.set_shader_parameter(k[0], Color(look[k[1]]).srgb_to_linear())
	m.set_shader_parameter("gl", Color(look.get("fire", look.gcol)).srgb_to_linear())
	m.set_shader_parameter("sun_col", Color(look.sun).srgb_to_linear() * float(look.e))
	return m

# ---------- the ground ----------

var xs := PackedFloat32Array()     # columns
var hs: Array = []                 # one PackedFloat32Array of heights per row of ROWS
var low_y := 0.0
var high_y := 0.0
var lake := -999.0                 # the height of the lava / acid
var lake_mat: ShaderMaterial

func height(x: float, z: float) -> float:
	var i := clampi(xs.bsearch(x) - 1, 0, xs.size() - 2)
	var r := 0
	while r < ROWS.size() - 2 and ROWS[r + 1] > z:
		r += 1
	var kx := clampf((x - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0)
	var kz := clampf((float(ROWS[r]) - z) / (float(ROWS[r]) - float(ROWS[r + 1])), 0.0, 1.0)
	return lerpf(lerpf(hs[r][i], hs[r][i + 1], kx), lerpf(hs[r + 1][i], hs[r + 1][i + 1], kx), kz)

static func _slide_min(a: PackedFloat32Array, w: int) -> PackedFloat32Array:
	var n := a.size()
	var out := a.duplicate()
	# doubling: the smallest of a window in log steps
	var have := 0
	while have < w:
		var s := mini(maxi(1, have), w - have)
		var src := out.duplicate()
		for i in n:
			out[i] = minf(src[i], minf(src[maxi(0, i - s)], src[mini(n - 1, i + s)]))
		have += s
	return out

static func _blur(a: PackedFloat32Array, w: int) -> PackedFloat32Array:
	if w <= 0:
		return a.duplicate()
	var n := a.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var sum := 0.0
	for i in range(-w, w + 1):
		sum += a[clampi(i, 0, n - 1)]
	for i in n:
		out[i] = sum / (2 * w + 1)
		sum += a[mini(n - 1, i + w + 1)] - a[maxi(0, i - w)]
	return out

func make(e, look: Dictionary) -> MeshInstance3D:
	var nz := FastNoiseLite.new()
	nz.seed = 300 + e.level
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.02
	nz.fractal_octaves = 3
	var n: int = e.terrain.size()
	var left: Array = []
	var x := 0.0
	var gap := 1.2
	for i in EXTRA:
		gap *= 1.075
		x += gap
		left.append(x)
	var width: float = e.size.x * U
	xs = PackedFloat32Array()
	var p := PackedFloat32Array()
	var h0: float = (e.size.y - e.terrain[0].y) * U
	var h1: float = (e.size.y - e.terrain[n - 1].y) * U
	for i in EXTRA:
		var d: float = left[EXTRA - 1 - i]
		xs.append(-d)
		p.append(h0 + (nz.get_noise_1d(-d * 1.6) - nz.get_noise_1d(0.0)) * 26.0 * smoothstep(0.0, 20.0, d) + 9.0 * smoothstep(4.0, 60.0, d))
	for i in n:
		xs.append(e.terrain[i].x * U)
		p.append((e.size.y - e.terrain[i].y) * U)
	for i in EXTRA:
		var d: float = left[i]
		xs.append(width + d)
		p.append(h1 + (nz.get_noise_1d(500.0 + d * 1.6) - nz.get_noise_1d(500.0)) * 26.0 * smoothstep(0.0, 20.0, d) + 9.0 * smoothstep(4.0, 60.0, d))
	var cols := xs.size()
	low_y = 999.0
	high_y = -999.0
	for v in p:
		low_y = minf(low_y, v)
		high_y = maxf(high_y, v)
	# where a base stands the ground stays level further back
	var flat := PackedFloat32Array()
	flat.resize(cols)
	for pd in e.pads:
		if pd.get("air", false):
			continue
		for i in cols:
			var dx := maxf(float(pd.x0) * U - xs[i], xs[i] - float(pd.x1) * U)
			flat[i] = maxf(flat[i], 1.0 - smoothstep(4.0, 9.0, dx))
	var wide := _blur(_blur(p, 14), 14)
	var gentle := _blur(p, 3)
	hs = []
	var jag: float = e.world().jag
	var pits: Array = []                # real craters in front and behind: [x, z, radius, depth]
	var pr := RandomNumberGenerator.new()
	pr.seed = 900 + e.level
	if look.detail == "craters":
		for i in 150:
			var front := i % 5 != 0
			var rad := 1.8 + 8.0 * pow(pr.randf(), 2.6)
			pits.append([pr.randf_range(-70.0, width + 70.0), pr.randf_range(7.0 + rad, 62.0) if front else -pr.randf_range(26.0 + rad, 60.0), rad, rad * pr.randf_range(0.26, 0.42)])
	for r in ROWS.size():
		var z: float = ROWS[r]
		var row := PackedFloat32Array()
		row.resize(cols)
		if z > 2.7:                       # in front: down to the lowest ground close by, and lower still
			var w := int((3.0 + z * 0.42) / 1.2)
			var env := _blur(_slide_min(p, w + 4), 4)
			for i in cols:
				var bumpy := nz.get_noise_2d(xs[i] * 2.2, z * 2.2) * minf(z * 0.16, 4.5)
				# steep faces stand on buttresses with gullies between them
				var out_ := (1.0 - absf(nz.get_noise_2d(xs[i] * 6.0, 40.0 + z * 0.8)) * 2.6) * 6.5
				var kb := smoothstep(2.0, 24.0, z - clampf(out_, -5.0, 6.5) * smoothstep(2.7, 6.0, z))
				row[i] = lerpf(p[i], env[i] - z * 0.2 + minf(0.0, bumpy) + bumpy * 0.35, kb) - (1.0 - kb) * absf(nz.get_noise_2d(xs[i] * 9.0, z * 9.0)) * minf(z - 2.7, 3.0) * 0.5
		elif z >= -2.7:
			row = p.duplicate()
		else:
			for i in cols:
				var ze: float = minf(-2.7, z + BACK * flat[i])
				var k := smoothstep(2.7, 34.0, -ze)
				var amp := lerpf(3.0, 34.0, smoothstep(20.0, 125.0, -z))
				var sharp := 1.0 - absf(nz.get_noise_2d(xs[i] * 0.75, z * 0.9 + 77.0)) * 2.0
				var round_ := clampf(0.5 + nz.get_noise_2d(xs[i] * 0.55, z * 0.8 + 77.0) * 1.1, 0.0, 1.0)
				var ridge := lerpf(round_ * 0.8, sharp * sharp * sharp, clampf(jag, 0.0, 1.0))
				var hill: float = wide[i] - 7.0 + ridge * amp + nz.get_noise_2d(xs[i] * 3.0, z * 3.0) * 3.5
				hill -= pow(maxf(0.0, -z - 120.0) / 68.0, 2.0) * 46.0
				var dip := -5.0 * smoothstep(2.7, 12.0, -ze) * (1.0 - smoothstep(20.0, 50.0, -ze))
				var near: float = lerpf(p[i], gentle[i], smoothstep(2.7, 9.0, -ze)) + nz.get_noise_2d(xs[i] * 7.0, z * 7.0) * minf(1.6, (-ze - 2.7) * 0.3)
				row[i] = lerpf(near, hill, k) + dip
		for c in pits:
			if absf(c[1] - z) < c[2] * 1.5:
				for i in range(maxi(0, xs.bsearch(c[0] - c[2] * 1.5)), mini(cols, xs.bsearch(c[0] + c[2] * 1.5))):
					var q := Vector2(xs[i] - c[0], z - c[1]).length() / float(c[2])
					if q < 1.5:
						row[i] += float(c[3]) * ((-1.0 + 1.4 * q * q) if q < 1.0 else 0.4 * pow((1.5 - q) / 0.5, 2.0))
		hs.append(row)
	lake = (e.size.y - e.lake_y) * U if e.lake_y > 0.0 else -999.0
	var mi := _mesh(cols, e, look)
	if lake > -900.0:
		mi.add_child(_lake(cols, e, look))
	return mi

## The surface of the lava or acid: the ground's own grid, flat, only where the ground lies under it.
func _lake(cols: int, e, look: Dictionary) -> MeshInstance3D:
	var rows := ROWS.size()
	var verts := PackedVector3Array()
	var deep := PackedVector2Array()
	verts.resize(rows * cols)
	deep.resize(rows * cols)
	for r in rows:
		for i in cols:
			verts[r * cols + i] = Vector3(xs[i], lake, ROWS[r])
			deep[r * cols + i] = Vector2(lake - hs[r][i], 0.0)
	var idx := PackedInt32Array()
	for r in rows - 1:
		for i in cols - 1:
			var a := r * cols + i
			var b := a + cols
			if maxf(maxf(deep[a].x, deep[a + 1].x), maxf(deep[b].x, deep[b + 1].x)) > 0.0:
				idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lake_mat = ShaderMaterial.new()
	lake_mat.shader = Paint.shader("lake")
	lake_mat.set_shader_parameter("cells", detail("cracks"))
	lake_mat.set_shader_parameter("fbm", fbm())
	lake_mat.set_shader_parameter("haze_", Color(look.haze))
	lake_mat.set_shader_parameter("sky_", Color(look.lo))
	lake_mat.set_shader_parameter("acid", e.liquid() == "acid")
	mi.material_override = lake_mat
	if idx.is_empty():
		return mi
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV2] = deep
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m
	return mi

## Would a stone of this size stand here, not hang on a wall or lie under the lava?
func _stands(x: float, z: float, s: float) -> bool:
	var w := maxf(0.8, s)
	var y := height(x, z)
	return y > lake - 0.2 and absf(height(x + w, z) - height(x - w, z)) < w * 1.9 and absf(height(x, z + w) - height(x, z - w)) < w * 2.2

## The mesh, and the picture painted on it (moon_lander_paint.gd BAKE, drawn once by the graphics chip).
func _mesh(cols: int, e, look: Dictionary) -> MeshInstance3D:
	var rows := ROWS.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var data := PackedFloat32Array()
	verts.resize(rows * cols)
	norms.resize(rows * cols)
	uvs.resize(rows * cols)
	uv2.resize(rows * cols)
	data.resize(rows * cols)
	# across the picture = the way along the surface too: a cliff that is one column wide and thirty units high
	# was a smear (until 2026-12-31 every column had the same share)
	var across := PackedFloat32Array()
	across.resize(cols)
	var sum := 0.0
	var steep: Array = [ROWS.find(20.3), ROWS.find(11.7), ROWS.find(6.7), ROWS.find(2.7), ROWS.find(-9.4)]
	for i in cols:
		if i > 0:
			var up_ := 0.0
			var most := 0.0
			for r in steep:
				var u: float = absf(hs[r][i] - hs[r][i - 1])
				up_ += u * 0.4 / steep.size()
				most = maxf(most, u)
			up_ += most * 0.6
			var in_map := i > EXTRA and i < cols - EXTRA
			sum += minf(3.2, sqrt(1.0 + pow(0.75 * up_ / (xs[i] - xs[i - 1]), 2.0))) * (1.0 if in_map else 0.55)
		across[i] = sum
	for i in cols:
		across[i] = across[i] / sum
	var where_x := PackedFloat32Array()      # and back: a place across the picture -> the column
	where_x.resize(ACROSS)
	var ci := 1
	for j in ACROSS:
		var s := (j + 0.5) / ACROSS
		while ci < cols - 1 and across[ci] < s:
			ci += 1
		where_x[j] = (ci - 1 + clampf((s - across[ci - 1]) / (across[ci] - across[ci - 1]), 0.0, 1.0) + 0.5) / cols
	for r in rows:
		var row: PackedFloat32Array = hs[r]
		var up: PackedFloat32Array = hs[maxi(0, r - 1)]
		var dn: PackedFloat32Array = hs[mini(rows - 1, r + 1)]
		var dz: float = float(ROWS[maxi(0, r - 1)]) - float(ROWS[mini(rows - 1, r + 1)])
		var z: float = ROWS[r]
		for i in cols:
			var i0 := maxi(0, i - 1)
			var i1 := mini(cols - 1, i + 1)
			var k := r * cols + i
			var v := Vector3(xs[i], row[i], z)
			verts[k] = v
			norms[k] = Vector3(-(row[i1] - row[i0]) / (xs[i1] - xs[i0]), 1.0, -(up[i] - dn[i]) / dz).normalized()
			uvs[k] = Vector2(across[i], (r + 0.5) / rows)
			uv2[k] = Vector2(norms[k].y, absf(norms[k].x))
			data[k] = v.y
	# down the picture = the way along the surface: steep walls get their share of dots, what is far away less
	var line := PackedFloat32Array()
	line.resize(DOTS * cols * 3)
	var share := PackedFloat32Array()
	for r in rows:
		share.append(1.0 if float(ROWS[r]) < 24.0 and float(ROWS[r]) > -11.0 else (0.45 if float(ROWS[r]) > 0.0 else (0.45 if float(ROWS[r]) > -45.0 else 0.2)))
	# (neighbours share their measure: where each column had its own, the picture was sheared over every ridge and smeared)
	var ways: Array = [PackedFloat32Array()]
	ways[0].resize(cols)
	for r in range(1, rows):
		var step := PackedFloat32Array()
		step.resize(cols)
		var dz: float = float(ROWS[r - 1]) - float(ROWS[r])
		for i in cols:
			step[i] = maxf(0.3, Vector2(dz, hs[r][i] - hs[r - 1][i]).length()) * minf(share[r], share[r - 1])
		step = _blur(_blur(step, 7), 5)
		for i in cols:
			step[i] += ways[r - 1][i]
		ways.append(step)
	var way := PackedFloat32Array()
	way.resize(rows)
	for i in cols:
		for r in rows:
			way[r] = ways[r][i]
		var total := way[rows - 1]
		for r in rows:
			uvs[r * cols + i].y = (way[r] / total * (DOTS - 1) + 0.5) / DOTS
		var r1 := 1
		for j in DOTS:
			var s := total * j / (DOTS - 1)
			while r1 < rows - 1 and way[r1] < s:
				r1 += 1
			var f := clampf((s - way[r1 - 1]) / (way[r1] - way[r1 - 1]), 0.0, 1.0)
			var q := (j * cols + i) * 3
			line[q] = xs[i]
			line[q + 1] = lerpf(hs[r1 - 1][i], hs[r1][i], f)
			line[q + 2] = lerpf(ROWS[r1 - 1], ROWS[r1], f)
	var idx := PackedInt32Array()
	idx.resize((rows - 1) * (cols - 1) * 6)
	var j := 0
	for r in rows - 1:
		for i in cols - 1:
			var a := r * cols + i
			var b := a + cols
			idx[j] = a
			idx[j + 1] = b
			idx[j + 2] = a + 1
			idx[j + 3] = a + 1
			idx[j + 4] = b
			idx[j + 5] = b + 1
			j += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# paint it
	var pos := ImageTexture.create_from_image(Image.create_from_data(cols, DOTS, false, Image.FORMAT_RGBF, line.to_byte_array()))
	var where := PackedFloat32Array()
	where.resize(580)
	for i in 580:                      # z -> which row, every half unit
		var z := i * 0.5 - 190.0 + 0.25
		var r := 0
		while r < rows - 2 and float(ROWS[r + 1]) > z:
			r += 1
		where[i] = (r + clampf((float(ROWS[r]) - z) / (float(ROWS[r]) - float(ROWS[r + 1])), 0.0, 1.0) + 0.5) / rows
	paint = ShaderMaterial.new()
	paint.shader = Paint.shader("bake")
	Paint.colours(paint, look, e.world_index())
	paint.set_shader_parameter("pos", pos)
	paint.set_shader_parameter("high", ImageTexture.create_from_image(Image.create_from_data(cols, rows, false, Image.FORMAT_RF, data.to_byte_array())))
	paint.set_shader_parameter("row_of", ImageTexture.create_from_image(Image.create_from_data(580, 1, false, Image.FORMAT_RF, where.to_byte_array())))
	paint.set_shader_parameter("col_at", ImageTexture.create_from_image(Image.create_from_data(ACROSS, 1, false, Image.FORMAT_RF, where_x.to_byte_array())))
	paint.set_shader_parameter("lake", lake if lake > -900.0 else -500.0)
	paint.set_shader_parameter("grid", Vector2(cols, rows))
	paint.set_shader_parameter("extra", float(EXTRA))
	paint.set_shader_parameter("dot_", Vector2.ONE / Vector2(BAKE_SIZE[fine]))
	paint.set_shader_parameter("wide", e.size.x * U)
	paint.set_shader_parameter("low_y", low_y)
	paint.set_shader_parameter("high_y", high_y)
	port = SubViewport.new()
	port.disable_3d = true
	port.transparent_bg = true
	port.size = BAKE_SIZE[fine]
	port.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	_tile = ColorRect.new()
	_tile.size = Vector2(port.size) / Vector2(TILES)
	_tile.material = paint
	port.add_child(_tile)
	mi.add_child(port)
	_todo = []
	for y in TILES.y:
		for x in TILES.x:
			_todo.append(Vector2i(x, y))
	# what the flight starts over comes first
	var first: float = ((e.pos.x / e.CELL + EXTRA) / cols * TILES.x) - 0.5
	_todo.sort_custom(func(a, b): return absf(a.x - first) * 2.0 + absf(a.y - 1.2) < absf(b.x - first) * 2.0 + absf(b.y - 1.2))
	var g := ShaderMaterial.new()
	g.shader = Paint.shader("ground")
	g.set_shader_parameter("pic", port.get_texture())
	g.set_shader_parameter("det", detail(look.detail))
	g.set_shader_parameter("fbm", fbm())
	g.set_shader_parameter("c_glow_", Color(look.gcol))
	g.set_shader_parameter("size", look.size)
	g.set_shader_parameter("grain", look.grain)
	g.set_shader_parameter("glow", look.glow)
	g.set_shader_parameter("plain_", Color(look.c2).lerp(Color(look.haze), 0.5).darkened(0.3))
	mi.material_override = g
	return mi

## The picture is painted tile by tile, one a frame: a small graphics chip that works on one drawing for more than two
## seconds is reset by Windows, and the game dies with it (seen 2026-12-30 on an Intel UHD 600).
const TILES := Vector2i(6, 3)
var _todo: Array = []
var _tile: ColorRect
var _begun := false

func paint_next() -> bool:
	if _todo.is_empty() or not is_instance_valid(port):
		return false
	var t: Vector2i = _todo.pop_front()
	_tile.position = Vector2(t) * _tile.size
	paint.set_shader_parameter("part", Vector4(float(t.x) / TILES.x, float(t.y) / TILES.y, 1.0 / TILES.x, 1.0 / TILES.y))
	port.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER if _begun else SubViewport.CLEAR_MODE_ONCE
	_begun = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

const BAKE_SIZE := [Vector2i(1920, 768), Vector2i(2880, 1200), Vector2i(4080, 2040)]      # (each divides by TILES: else thin black seams)
const ACROSS := 1024
const DOTS := 128                  # places looked up down the picture
static var fine := 2               # how finely the ground is painted (set before the map is made)
var port: SubViewport
var paint: ShaderMaterial

## Where pads and the buildings behind them stand (the ground is darker round them).
func stand(list: Array) -> void:
	while list.size() < 4:
		list.append(Vector4(0, 0, -999, 0))
	paint.set_shader_parameter("pads", list)
	paint.set_shader_parameter("pad_n", 4)

## Boulders, shards or stone columns strewn over the land, never on the flight line; then this world's landmarks.
func scatter(e, look: Dictionary, parent: Node3D, many: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 77 + e.level
	var mats: Array = []
	var stone := prop_mat(look, float(look.gloss))
	mats.append(stone)
	for kind in 3:
		var list: Array = []
		for i in int(many / 3.0):
			var front := r.randf() < 0.55
			var z := r.randf_range(5.5, 60.0) if front else -r.randf_range(4.0, 80.0)
			var x := r.randf_range(-60.0, e.size.x * U + 60.0)
			var s := r.randf_range(0.35, 1.0) * lerpf(0.9, 4.2, pow(r.randf(), 3.0)) * lerpf(0.6, 1.5, clampf(absf(z) / 40.0, 0.0, 1.0))
			if front:
				s = minf(s, z * 0.16)
			elif _busy(e, x, z, 9.0):
				continue
			if look.rocks in ["shard", "crystal"]:
				s *= 1.6
			var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.7, 1.2), s))
			if not _stands(x, z, s):
				continue
			list.append(Transform3D(b, Vector3(x, height(x, z) - s * 0.12, z)))
		_many(parent, Models.stone(look, kind), list, stone)
	# landmarks: a few big things behind the line, small ones in front
	for kind in 2:
		var list: Array = []
		for i in 9:
			var front := i > 6
			var z := r.randf_range(20.0, 46.0) if front else -r.randf_range(11.0, 46.0)
			var x := lerpf(-20.0, e.size.x * U + 20.0, (i % 7 + kind * 0.5 + r.randf_range(0.1, 0.6)) / 7.5)
			if not front and _busy(e, x, z, 13.0):
				continue
			var s := r.randf_range(0.75, 1.25) * (0.55 if front else lerpf(1.0, 1.7, clampf(-z / 46.0, 0.0, 1.0)))
			# on a slope it would hang in the air: the lowest ground under it counts
			var y := minf(height(x, z), minf(height(x - 2.0 * s, z), height(x + 2.0 * s, z)))
			if height(x, z) - y > 2.2 * s or y < lake - 1.5:
				continue
			list.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.7, 0.7)).scaled(Vector3.ONE * s), Vector3(x, y - 0.2, z)))
		_many(parent, Models.landmark(e.world_index(), kind), list, stone)
	return mats

func _busy(e, x: float, z: float, room: float) -> bool:
	for p in e.pads:
		if z > -24.0 and x > p.x0 * U - room and x < p.x1 * U + room:
			return true
	return false

func _many(parent: Node3D, mesh: Mesh, list: Array, mat: Material) -> void:
	if list.is_empty() or mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## The far mountains: one wide picture per world (tools/bake_moon_lander_far.gd), another part of it for every mission.
const FAR_W := 640.0
const FAR_H := 128.0
func ranges(e, look: Dictionary, parent: Node3D) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(FAR_W, FAR_H * 2.0) * FAR_SIZE
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = Paint.shader("range")
	m.set_shader_parameter("pic", load("res://games/moon_lander/art/far_%d.webp" % e.world_index()))
	m.set_shader_parameter("foot", Color(look.haze))
	m.set_shader_parameter("air", [0.42, 0.0, 0.15, 0.0, 0.0, 0.0, 0.0, 0.0][e.world_index()])
	mi.material_override = m
	mi.position = Vector3(e.size.x * U * 0.5 + (e.level * 37 % 60 - 30), low_y + FAR_LIFT, FAR_Z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return m
const FAR_LIFT := -34.0            # where the foot of the picture stands above the lowest ground
const FAR_Z := -420.0
const FAR_SIZE := 1.25

# ---------- the sky ----------
# Drawn ONCE into a picture (moon_lander_world.gd puts it far behind everything): the shader is too dear for every frame.

const FAR := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D pic : filter_linear;
uniform bool coded = false;
uniform float flash = 0.0;
void fragment() {
	vec3 c = texture(pic, UV).rgb;
	if (coded && !OUTPUT_IS_SRGB) { c = pow(c, vec3(2.2)); }
	ALBEDO = c + vec3(0.42, 0.5, 0.75) * flash * (0.25 + c * 3.0);
}
"""

const SKY := """
shader_type canvas_item;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 c_lo : source_color;
uniform vec3 c_hi : source_color;
uniform vec3 c_neb : source_color;
uniform vec3 c_sun : source_color;
uniform float stars = 1.0;
uniform float aspect = 0.56;       // width / height
uniform int body = 0;
uniform bool skull = false;
uniform sampler2D skull_tex;
uniform vec2 at = vec2(0.42, 0.56);
uniform float grow = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 star(vec2 p, float cell, float much) {
	vec2 g = floor(p * cell);
	vec2 f = fract(p * cell) - 0.5;
	float h = hash(g);
	vec2 o = (vec2(hash(g + 3.1), hash(g + 7.7)) - 0.5) * 0.7;
	float s = step(1.0 - much, h);
	float d = length(f - o);
	float tw = 0.7 + 0.3 * sin(TIME * (0.6 + 2.0 * hash(g + 1.3)) + h * 50.0);
	vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.86, 0.7), hash(g + 9.2));
	return tint * s * tw * (smoothstep(0.10, 0.0, d) + 0.30 * smoothstep(0.35, 0.0, d) * step(0.988, h));
}
// a lit ball: rgb + cover
vec4 ball(vec2 p, vec2 c, float r, int kind, vec3 tint) {
	vec2 q = (p - c) / r;
	float d = length(q);
	vec3 L = normalize(vec3(-0.62, 0.38, 0.55));
	if (d >= 1.0) {
		float halo = exp(-(d - 1.0) * 7.0) * (0.5 + 0.5 * dot(normalize(q), L.xy));
		return vec4(tint * halo * 0.45, 0.0);
	}
	vec3 n = vec3(q, sqrt(1.0 - d * d));
	vec2 uv = vec2(atan(n.x, n.z) * 0.32 + TIME * 0.0016, asin(n.y) * 0.36);
	float a = texture(fbm, uv * 1.3).r;
	float b = texture(fbm, uv * 2.9 + 0.4).r;
	vec3 col;
	if (kind == 0) {                       // the Earth
		float big = texture(fbm, uv * 0.42 + vec2(0.13, 0.31)).r;
		float land = smoothstep(0.53, 0.57, big * 0.78 + a * 0.22);
		vec3 sea = mix(vec3(0.01, 0.05, 0.20), vec3(0.02, 0.22, 0.46), smoothstep(0.35, 0.53, big));
		col = mix(sea, mix(vec3(0.07, 0.20, 0.05), vec3(0.42, 0.33, 0.17), smoothstep(0.42, 0.62, b)), land);
		float wisp = texture(fbm, uv * vec2(0.55, 1.3) + vec2(a * 0.10, 0.7 + b * 0.05)).r;
		col = mix(col, vec3(0.93, 0.96, 1.0), smoothstep(0.50, 0.80, wisp * 0.8 + b * 0.2) * 0.9);
		col = mix(col, vec3(0.95), smoothstep(0.86, 0.95, abs(n.y) + b * 0.1));
	} else if (kind == 5) {                // a giant in bands
		float bands = texture(fbm, vec2(uv.x * 0.25, uv.y * 2.6 + a * 0.10)).r;
		col = mix(tint * 0.35, mix(tint, vec3(1.0, 0.9, 0.95), 0.45), bands);
		float storm = length((uv - vec2(0.02, -0.09)) * vec2(1.0, 2.6));
		col = mix(col, mix(tint * 0.55, vec3(1.0, 0.72, 0.62), 0.5 + 0.5 * sin(storm * 150.0 + a * 5.0)), smoothstep(0.085, 0.055, storm) * 0.8);
	} else {                               // a dead moon: dark seas, bowls with bright lips
		float seas = smoothstep(0.42, 0.58, texture(fbm, uv * 0.7 + 0.13).r);
		col = tint * mix(1.05, 0.58, seas) * (0.72 + 0.55 * b);
		vec2 lean = vec2(0.0);
		float s = 7.0;
		for (int k = 0; k < 3; k++) {
			vec2 g = uv * s;
			vec2 i = floor(g);
			for (int y = -1; y <= 1; y++) { for (int x = -1; x <= 1; x++) {
				vec2 o = i + vec2(float(x), float(y));
				float h = hash(o + float(k) * 7.0);
				if (h < 0.45) { continue; }
				vec2 v = g - o - vec2(hash(o + 2.7), hash(o + 5.1));
				float rr = 0.14 + 0.30 * fract(h * 17.0);
				float q = length(v) / rr;
				float bowl = q < 1.0 ? -q : 0.9 * exp(-(q - 1.0) * 6.0);
				lean += normalize(v + 0.0001) * bowl * smoothstep(1.9, 1.0, q);
				col *= 1.0 + 0.22 * exp(-abs(q - 1.0) * 5.0);
			} }
			s *= 2.4;
		}
		n = normalize(n + vec3(lean * 0.42, 0.0));
	}
	float l = clamp(dot(n, L) * 1.25 + 0.08, 0.0, 1.0);
	float rim = pow(1.0 - n.z, 3.0) * clamp(dot(n, L) + 0.45, 0.0, 1.0);
	return vec4(col * (l * 1.15 + 0.015) + tint * rim * 0.75, smoothstep(1.0, 0.985, d));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * vec2(aspect, -1.0);        // -1..1 from the bottom to the top of the picture
	float up = clamp(p.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = mix(c_lo, c_hi, pow(smoothstep(0.02, 0.95, up), 0.62));
	vec2 sp = p;
	if (stars > 0.0) {
		vec3 st = star(sp, 26.0, 0.10) + star(sp + 5.0, 46.0, 0.14) * 0.7 + star(sp + 9.0, 90.0, 0.12) * 0.45;
		col += st * stars * smoothstep(0.1, 0.7, up);
	}
	float n1 = texture(fbm, sp * 0.16 + 0.2).r;
	float n2 = texture(fbm, sp * 0.42 + n1 * 0.25).r;
	float river = smoothstep(0.34, 0.0, abs(p.y - 0.35 - p.x * 0.55 + (n1 - 0.5) * 1.3));
	col += c_neb * pow(n2, 2.0) * (0.12 + 0.65 * river) * (stars > 0.0 ? 0.75 : 0.25);
	vec2 c = at * vec2(aspect, 1.0);
	float r = 0.21 * grow;
	if (skull) {
		vec2 q = (p - c) / (r * 1.25);
		col += vec3(0.25, 0.9, 0.35) * exp(-length(q) * 2.2) * 0.5;
		if (abs(q.x) < 1.0 && abs(q.y) < 1.0) {
			vec4 t = textureLod(skull_tex, vec2(q.x, -q.y) * 0.5 + 0.5, 0.0);
			col = mix(col, t.rgb * vec3(0.8, 1.0, 0.78), t.a);
		}
	} else if (body == 0) {
		vec4 b = ball(p, c, r, 0, vec3(0.35, 0.62, 1.0));
		col = mix(col, b.rgb, b.a) + b.rgb * (1.0 - b.a);
	} else if (body == 1) {
		vec4 b = ball(p, c, r * 0.62, 1, mix(c_lo, vec3(0.8, 0.75, 0.72), 0.55));
		col = mix(col, b.rgb, b.a) + b.rgb * (1.0 - b.a) * 0.4;
		vec4 b2 = ball(p, c + vec2(-0.55 * aspect, 0.16) , r * 0.26, 1, vec3(0.75, 0.7, 0.68));
		col = mix(col, b2.rgb, b2.a);
	} else if (body == 2) {
		vec2 q = (p - c) / r;
		vec2 t = vec2(q.x * 0.94 + q.y * 0.34, (q.y * 0.94 - q.x * 0.34) * 3.6);
		float d = length(t);
		float ring = smoothstep(1.35, 1.42, d) * smoothstep(2.35, 2.2, d) * (0.35 + 0.65 * texture(fbm, vec2(d * 0.9, 0.3)).r) * (1.0 - 0.8 * smoothstep(0.04, 0.0, abs(d - 1.85)));
		vec3 rc = mix(c_neb, vec3(0.95, 0.92, 0.85), 0.65);
		vec4 b = ball(p, c, r, 5, mix(c_neb, vec3(0.9, 0.85, 0.75), 0.6));
		float front = step(t.y, 0.0);
		col = mix(col, rc, ring * 0.7 * (1.0 - front));
		col = mix(col, b.rgb, b.a) + b.rgb * (1.0 - b.a) * 0.6;
		col = mix(col, rc, ring * 0.8 * front);
	} else if (body == 3) {
		vec2 q = (p - c) / (r * 0.95);
		float d = length(q);
		float ang = atan(q.y, q.x) / 6.28318;
		float rays = textureLod(fbm, vec2(ang * 3.0, 0.2 + d * 0.05), 0.0).r * 0.6 + textureLod(fbm, vec2(ang * 9.0, 0.6 + d * 0.09), 0.0).r * 0.4;
		col += vec3(1.0, 0.36, 0.08) * exp(-max(d - 1.0, 0.0) * (1.2 + 3.4 * rays)) * 0.85;
		float grit = texture(fbm, q * 1.1 / (1.35 - 0.5 * d)).r * 0.6 + texture(fbm, q * 2.9).r * 0.4;
		float limb = sqrt(max(0.0, 1.0 - d * d));
		vec3 disc = mix(vec3(1.0, 0.24, 0.03), vec3(1.7, 1.12, 0.45), clamp(limb * 0.75 + (grit - 0.45) * 1.5, 0.0, 1.0));
		disc *= 1.0 - 0.75 * smoothstep(0.30, 0.22, texture(fbm, q * 0.55 + 0.7).r);
		col = mix(col, disc, smoothstep(1.0, 0.975, d));
	} else if (body == 4) {
		float d1 = length(p - c) / (r * 0.42);
		float d2 = length(p - c - vec2(-0.32, -0.12)) / (r * 0.24);
		col += vec3(1.0, 0.85, 0.55) * (exp(-d1 * 0.8) * 0.75 + exp(-d2 * 1.0) * 0.55);
		col = mix(col, vec3(2.0, 1.8, 1.35), smoothstep(1.0, 0.8, d1));
		col = mix(col, vec3(1.9, 1.3, 0.8), smoothstep(1.0, 0.8, d2));
	} else {
		vec4 b = ball(p, c * vec2(0.55, 1.0), r * 1.5, 5, mix(c_neb, vec3(0.75, 0.55, 1.0), 0.5));
		col = mix(col, b.rgb, b.a) + b.rgb * (1.0 - b.a) * 0.6;
	}
	if (stars <= 0.0 && body == 2) {       // the storm: low rolling cloud, lit from inside when it flashes
		float cl = texture(fbm, vec2(p.x * 0.35 + TIME * 0.006, p.y * 0.9) + n1 * 0.2).r;
		float cover = smoothstep(0.30, 0.62, cl + up * 0.18);
		col = mix(col, mix(c_lo * 0.35, c_lo * 0.95, cl), cover * 0.86);
	}
	COLOR.a = 1.0;
	COLOR.rgb = col + c_lo * exp(-max(p.y + 0.55, 0.0) * 5.0) * 0.25;
}
"""

static func sky_mat(look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if not _tex.has("sky"):
		var s := Shader.new()
		s.code = SKY
		_tex.sky = s
	m.shader = _tex.sky
	m.set_shader_parameter("fbm", fbm())
	for k in [["c_lo", "lo"], ["c_hi", "hi"], ["c_neb", "neb"], ["c_sun", "sun"]]:
		m.set_shader_parameter(k[0], Color(look[k[1]]))
	m.set_shader_parameter("stars", look.stars)
	m.set_shader_parameter("body", look.body)
	return m

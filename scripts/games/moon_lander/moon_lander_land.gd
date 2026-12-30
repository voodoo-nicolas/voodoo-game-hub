extends RefCounted

## Moon Lander RELOADED: the ground, the mountains behind it and the sky, all made in code from the
## rules engine's line of heights (moon_lander_reloaded.gd `terrain`). 1 = ten of the engine's units;
## x runs to the right, y up, the flight happens at z = 0. From z = -2.7 to 2.7 the ground is EXACTLY the
## engine's line; in front it falls away (nothing ever stands before the lander), behind it runs on
## into the haze. Shadows and dark hollows are worked out once and kept in the corner colours.

const Models = preload("res://scripts/games/moon_lander/moon_lander_models.gd")

const U := 0.1
const EXTRA := 34                  # columns past each end of the map
const ROWS := [96.0, 80.0, 66.0, 54.0, 45.0, 38.0, 32.0, 27.0, 22.5, 18.5, 15.0, 12.0, 9.4, 7.2, 5.2, 3.8, 2.7, 0.0, -2.7, -4.4, -6.6, -9.4, -12.8, -17.0, -22.0, -28.0, -35.0,
	-43.0, -52.0, -62.0, -73.0, -85.0, -98.0, -112.0, -128.0, -146.0, -166.0, -188.0]
const BACK := 16.0                 # how far behind a pad the ground stays flat (the base stands there)

## One look per world. top / side = flat and steep ground, sun = its light, e = how strong, amb = the light from
## everywhere, haze = the colour distance fades to, lo / hi = the sky at the horizon and overhead.
const LOOK := [
	{"top": "8d8a93", "side": "56525d", "rim": "f4f0ff", "sun": "fff3df", "e": 1.65, "amb": "46508a", "ae": 0.5, "haze": "2a3566", "lo": "1a2450", "hi": "03040c", "neb": "38419c",
		"stars": 1.0, "body": 0, "detail": "craters", "scale": 30.0, "bump": 2.2, "glow": 0, "gcol": "000000", "rocks": "rock", "air": "", "ridge": "2b3156"},
	{"top": "b86f4c", "side": "78402e", "rim": "ffc79d", "sun": "ffe0bd", "e": 1.65, "amb": "8a4a3a", "ae": 0.6, "haze": "b8653f", "lo": "d98a58", "hi": "3a1a1c", "neb": "a03a20",
		"stars": 0.25, "body": 1, "detail": "rock", "scale": 30.0, "bump": 1.0, "glow": 0, "gcol": "000000", "rocks": "rock", "air": "dust", "ridge": "9c5236"},
	{"top": "b9cedd", "side": "5b8fb4", "rim": "ffffff", "sun": "eaf6ff", "e": 1.4, "amb": "3f78a8", "ae": 0.65, "haze": "4f9ac8", "lo": "5fb4dc", "hi": "04101f", "neb": "1fa0b8",
		"stars": 0.8, "body": 2, "detail": "cracks", "scale": 34.0, "bump": 0.8, "glow": 4, "gcol": "38b8ff", "rocks": "shard", "air": "snow", "ridge": "3f7ea8"},
	{"top": "5d4a47", "side": "33262a", "rim": "ff9a50", "sun": "ffb27a", "e": 1.7, "amb": "7a2a18", "ae": 0.6, "haze": "7a2410", "lo": "d2481a", "hi": "120406", "neb": "aa2a10",
		"stars": 0.2, "body": 3, "detail": "cracks", "scale": 30.0, "bump": 1.4, "glow": 1, "gcol": "ff5a12", "rocks": "rock", "air": "ash", "ridge": "4a1a14"},
	{"top": "cfa56c", "side": "9a6a3c", "rim": "fff2cf", "sun": "fff0cf", "e": 1.7, "amb": "a8764a", "ae": 0.6, "haze": "e6b06a", "lo": "f2c684", "hi": "4a6a94", "neb": "e0a050",
		"stars": 0.0, "body": 4, "detail": "ripples", "scale": 22.0, "bump": 0.9, "glow": 0, "gcol": "000000", "rocks": "rock", "air": "dust", "ridge": "cf9a5a"},
	{"top": "866ac0", "side": "4a2c8a", "rim": "f3dcff", "sun": "ffd6f4", "e": 1.55, "amb": "4a3aa0", "ae": 0.7, "haze": "7a48c8", "lo": "b45ae0", "hi": "0a0420", "neb": "ff4ad0",
		"stars": 0.8, "body": 5, "detail": "rock", "scale": 28.0, "bump": 1.1, "glow": 2, "gcol": "ff62e8", "rocks": "shard", "air": "motes", "ridge": "5a35a4"},
	{"top": "7f8656", "side": "46502c", "rim": "dcf59a", "sun": "fbffe4", "e": 1.55, "amb": "3f5e4a", "ae": 0.6, "haze": "5c8a30", "lo": "8ab83a", "hi": "061208", "neb": "2aff8a",
		"stars": 0.3, "body": 1, "detail": "craters", "scale": 32.0, "bump": 2.0, "glow": 3, "gcol": "9aff2a", "rocks": "rock", "air": "motes", "ridge": "3e6424"},
	{"top": "8b95a8", "side": "4c5468", "rim": "d6e8ff", "sun": "d6e4ff", "e": 1.9, "amb": "5a6e9c", "ae": 1.0, "haze": "3c4a6c", "lo": "56688e", "hi": "070a14", "neb": "3a4a7a",
		"stars": 0.0, "body": 2, "detail": "rock", "scale": 26.0, "bump": 1.3, "glow": 0, "gcol": "000000", "rocks": "rock", "air": "rain", "ridge": "38435f"},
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

const GROUND := """
shader_type spatial;
uniform sampler2D det : repeat_enable, filter_linear_mipmap;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 c_top : source_color;
uniform vec3 c_side : source_color;
uniform vec3 c_rim : source_color;
uniform vec3 c_haze : source_color;
uniform vec3 c_glow : source_color;
uniform float size = 26.0;
uniform float bump = 1.0;
uniform int glow = 0;
uniform float edge = 1.0;
uniform vec4 under = vec4(0.0, -999.0, 0.0, 0.0);      // the lander's shadow: x, feet height, how dark, engine light
uniform vec3 burn : source_color = vec3(1.0, 0.6, 0.3);
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(wn);
	float flatness = smoothstep(0.45, 0.85, n.y);
	vec3 a = texture(det, wp.xz / size).rgb;
	vec2 wall = abs(n.x) > 0.8 ? wp.zy : wp.xy;          // cliffs that face sideways get their own direction
	vec3 b = texture(det, wall / (size * 0.62) + 0.37).rgb;
#ifdef RICH
	vec3 fine = texture(det, (abs(n.y) > 0.6 ? wp.xz : wall) / (size * 0.23) + 0.11).rgb;
#else
	vec3 fine = vec3(0.5);
#endif
	float far = smoothstep(-5.0, -150.0, wp.z);
	float big = texture(fbm, wp.xz / 150.0 + wp.y / 210.0).r;
	vec2 lean = mix(b.rg, a.rg, flatness) * 2.0 - 1.0;
	vec2 lf = (fine.rg * 2.0 - 1.0) * 0.55 * (1.0 - far);
	lean += lf;
	vec3 push = mix(vec3(lean.x, lean.y, 0.0), vec3(lean.x, 0.0, lean.y), flatness);
	n = normalize(n + push * bump * (1.0 - far * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float h = mix(b.b, a.b, flatness);
	vec3 col = mix(c_side, c_top, clamp(flatness + (h - 0.5) * 0.55, 0.0, 1.0));
	col *= 0.62 + 0.5 * h + 0.45 * (big - 0.25);
	col *= 0.86 + 0.28 * fine.b;
	// layers of stone on the steep sides
#ifdef RICH
	float band = texture(fbm, vec2(wp.x / 190.0, wp.y / 9.0)).r;
#else
	float band = 0.5;
#endif
	col *= mix(0.78 + 0.44 * band, 1.0, flatness);
	// the line you fly over: a touch brighter along its lip
	float lip = COLOR.b * smoothstep(0.55, 0.9, n.y) * edge;
	col = mix(col, c_rim, lip * 0.30);
	float shade = mix(0.34, 1.0, COLOR.r) * mix(0.45, 1.0, COLOR.g);
	vec3 light = vec3(0.0);
	float low = COLOR.a;
	if (glow == 1) {            // lava: in the cracks everywhere, whole pools down in the hollows
		float cr = (1.0 - smoothstep(0.02, 0.13, h)) * smoothstep(0.42, 0.62, big + low * 0.12);
		float pool = smoothstep(0.80, 1.02, low + (big - 0.5) * 0.9) * flatness * (1.0 - COLOR.b);
		float hot = max(cr * (0.25 + 0.6 * low), pool * (0.35 + 0.55 * texture(fbm, wp.xz / 24.0 + TIME * 0.012).r));
		light = c_glow * hot * 1.9 + vec3(1.0, 0.7, 0.2) * pow(hot, 4.0) * 1.2;
		col *= 1.0 - 0.7 * hot;
	} else if (glow == 2) {     // crystal: thin veins that pulse
		float v = 1.0 - smoothstep(0.0, 0.05, abs(big - 0.45 + (h - 0.5) * 0.12));
		light = c_glow * v * (0.55 + 0.45 * sin(TIME * 0.9 + wp.x * 0.12)) * 1.3;
	} else if (glow == 3) {     // toxic: shining pools
		float pool = smoothstep(0.55, 0.8, low + (big - 0.5) * 0.8) * flatness;
		light = c_glow * pool * (0.45 + 0.35 * texture(fbm, wp.xz / 18.0 + TIME * vec2(0.01, 0.014)).r);
		col = mix(col, c_glow * 0.25, pool);
	} else if (glow == 4) {     // ice: blue from deep inside the steep parts
		float v = 1.0 - smoothstep(0.02, 0.16, h);
		light = c_glow * (v * 0.28 + 0.10 * (1.0 - flatness)) * (0.4 + 0.6 * COLOR.g);
	}
	vec2 fo = vec2(wp.x - under.x, (wp.z + 0.4) * 1.3);
	float drop = under.y - wp.y;
	float blob = smoothstep(2.6 + drop * 0.05, 0.6, length(fo)) * smoothstep(-1.5, 0.2, drop) * smoothstep(60.0, 0.0, drop);
	shade *= 1.0 - under.z * blob;
	light += burn * col * under.w * 5.0 / (6.0 + dot(vec3(fo, drop * 0.8), vec3(fo, drop * 0.8)));
	ALBEDO = col * shade * (1.0 - far * 0.88);
	EMISSION = light * (1.0 - far * 0.7) + c_haze * far * 0.62;
	ROUGHNESS = glow == 4 ? 0.42 : (glow == 2 ? 0.5 : 0.95);
	SPECULAR = glow == 4 || glow == 2 ? 0.5 : 0.12;
}
"""

static var rich := true            # false = the light version for weak chips (set before the first map)

static func ground_mat(look: Dictionary, edge := 1.0) -> ShaderMaterial:
	var key := "ground%s" % rich
	if not _tex.has(key):
		_tex[key] = Shader.new()
		_tex[key].code = GROUND.replace("shader_type spatial;", "shader_type spatial;\n#define RICH") if rich else GROUND
	var m := ShaderMaterial.new()
	m.shader = _tex[key]
	m.set_shader_parameter("det", detail(look.detail))
	m.set_shader_parameter("fbm", fbm())
	for k in [["c_top", "top"], ["c_side", "side"], ["c_rim", "rim"], ["c_haze", "haze"], ["c_glow", "gcol"]]:
		m.set_shader_parameter(k[0], Color(look[k[1]]))
	m.set_shader_parameter("size", look.scale)
	m.set_shader_parameter("bump", look.bump)
	m.set_shader_parameter("glow", look.glow)
	m.set_shader_parameter("edge", edge)
	return m

# ---------- the ground ----------

var xs := PackedFloat32Array()     # columns
var hs: Array = []                 # one PackedFloat32Array of heights per row of ROWS
var low_y := 0.0
var high_y := 0.0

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
			var k := smoothstep(2.0, 24.0, z)
			for i in cols:
				var bumpy := nz.get_noise_2d(xs[i] * 2.2, z * 2.2) * minf(z * 0.16, 4.5)
				row[i] = lerpf(p[i], env[i] - z * 0.2 + minf(0.0, bumpy) + bumpy * 0.35, k) - (1.0 - k) * absf(nz.get_noise_2d(xs[i] * 9.0, z * 9.0)) * minf(z - 2.7, 3.0) * 0.5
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
	return _mesh(cols, look)

func _mesh(cols: int, look: Dictionary) -> MeshInstance3D:
	var rows := ROWS.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cs := PackedColorArray()
	verts.resize(rows * cols)
	norms.resize(rows * cols)
	cs.resize(rows * cols)
	for r in rows:
		var row: PackedFloat32Array = hs[r]
		var up: PackedFloat32Array = hs[maxi(0, r - 1)]
		var dn: PackedFloat32Array = hs[mini(rows - 1, r + 1)]
		var dz: float = float(ROWS[maxi(0, r - 1)]) - float(ROWS[mini(rows - 1, r + 1)])
		var z: float = ROWS[r]
		var soft := _blur(row, 5)
		var shadow := row[0]
		var line := 1.0 if absf(z) <= 2.8 else 0.0
		for i in cols:
			var i0 := maxi(0, i - 1)
			var i1 := mini(cols - 1, i + 1)
			var k := r * cols + i
			var h := row[i]
			if i > 0:
				shadow = maxf(h, shadow - (xs[i] - xs[i - 1]) * 0.62)     # the sun stands on the left, 32 degrees up
			verts[k] = Vector3(xs[i], h, z)
			norms[k] = Vector3(-(row[i1] - row[i0]) / (xs[i1] - xs[i0]), 1.0, -(up[i] - dn[i]) / dz).normalized()
			cs[k] = Color(1.0 - smoothstep(0.2, 2.6, shadow - h), clampf(1.0 - (soft[i] - h) * 0.16, 0.0, 1.0), line,
				clampf(1.0 - (h - low_y + absf(minf(0.0, -z)) * 0.0) / maxf(14.0, (high_y - low_y) * 0.55), 0.0, 1.0))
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
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = ground_mat(look)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Boulders (or ice and crystal shards) strewn over the land, never on the flight line.
func scatter(e, look: Dictionary, parent: Node3D, many: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77 + e.level
	var sharp: bool = look.rocks == "shard"
	var mat: Material = ground_mat(look, 0.0)
	if sharp:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.albedo_color = Color(look.top).lerp(Color(look.gcol), 0.35)
		sm.roughness = 0.15
		sm.metallic_specular = 0.9
		sm.emission_enabled = true
		sm.emission = Color(look.gcol) * 0.5
		sm.emission_energy_multiplier = 0.5
		sm.rim_enabled = true
		mat = sm
	for kind in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Models.shard(kind + 3) if sharp else Models.rock(kind * 7 + 2, 0.0)
		var list: Array = []
		for i in int(many / 3.0):
			var front := r.randf() < 0.55
			var z := r.randf_range(5.5, 60.0) if front else -r.randf_range(4.0, 80.0)
			var x := r.randf_range(-60.0, e.size.x * U + 60.0)
			var s := r.randf_range(0.35, 1.0) * lerpf(0.9, 4.2, pow(r.randf(), 3.0)) * lerpf(0.6, 1.5, clampf(absf(z) / 40.0, 0.0, 1.0))
			if front:
				s = minf(s, z * 0.16)
			else:
				var busy := false
				for p in e.pads:
					if z > -24.0 and x > p.x0 * U - 9.0 and x < p.x1 * U + 9.0:
						busy = true
				if busy:
					continue
			if sharp:
				s *= 2.2
			var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.7, 1.2), s))
			list.append(Transform3D(b, Vector3(x, height(x, z) - s * 0.12, z)))
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

## Two far ranges, flat pictures in the haze.
func _far_height(nz: FastNoiseLite, x: float, k: int, jag: float) -> float:
	var a := nz.get_noise_2d(x * 1.2, k * 300.0)
	return low_y + 4.0 + k * 10.0 + lerpf(0.5 + a, 1.0 - absf(a) * 2.2, jag) * (26.0 + 14.0 * k)

func ranges(e, look: Dictionary, parent: Node3D) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = 40 + e.level
	nz.frequency = 0.012
	nz.fractal_octaves = 5
	var jag := clampf(float(e.world().jag), 0.0, 1.0)
	for k in 2:
		var z := -250.0 - k * 90.0
		var b := Models.Build.new()
		var c := Color(look.ridge).lerp(Color(look.haze), 0.35 + 0.3 * k).lerp(Color(look.lo), 0.25 + 0.25 * k)
		var prev: Array = []
		var steps := 240
		var lit := c.lerp(Color(look.hi), 0.30)
		for i in steps + 1:
			var x := lerpf(-330.0, 540.0, float(i) / steps)
			var h := _far_height(nz, x, k, jag)
			# sides that face the sun (left) are brighter: the slope a little further down, sheared, reads as spurs
			var s1 := clampf((_far_height(nz, x + 5.0, k, jag) - _far_height(nz, x - 5.0, k, jag)) / 22.0, -1.0, 1.0)
			var s2 := clampf((_far_height(nz, x + 13.0, k, jag) - _far_height(nz, x - 3.0, k, jag)) / 30.0, -1.0, 1.0)
			var top := lit.lightened(0.10 * maxf(0.0, s1)).darkened(0.34 * maxf(0.0, -s1))
			var mid := c.lerp(lit, 0.45).lightened(0.05 * maxf(0.0, s2)).darkened(0.26 * maxf(0.0, -s2))
			var col := [[Vector3(x, h, z), top], [Vector3(x, h - 9.0, z), mid], [Vector3(x, h - 27.0, z), c.lerp(Color(look.haze), 0.12)], [Vector3(x, -90, z), c]]
			if i > 0:
				b.st.set_normal(Vector3.BACK)
				for r in 3:
					for q in [prev[r], col[r], col[r + 1], prev[r], col[r + 1], prev[r + 1]]:
						b.st.set_color(q[1])
						b.st.add_vertex(q[0])
				b.any = true
			prev = col
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.into(parent, m, false)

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
	if (coded) { c = pow(c, vec3(2.2)); }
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
	} else {
		col = tint * (0.45 + 0.75 * a) * (0.75 + 0.4 * b);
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
		vec2 q = (p - c) / (r * 1.25);
		float d = length(q);
		float boil = texture(fbm, q * 0.4 + TIME * 0.006).r;
		col += vec3(1.0, 0.32, 0.06) * exp(-max(d - 1.0, 0.0) * 2.4) * 0.8;
		col = mix(col, mix(vec3(1.0, 0.28, 0.04), vec3(1.6, 1.15, 0.5), boil * 1.2 * (1.0 - d * 0.4)), smoothstep(1.0, 0.97, d));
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

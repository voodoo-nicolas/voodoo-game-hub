extends RefCounted

## Ball Run's looks (2026-12-30): the nine districts' colours, the shaders and the shapes
## built in code. ball_run_world.gd uses them; nothing here knows the rules.
##
## Every shader is unshaded with its own light (the owner's Intel UHD 600 pays dearly for real
## lights), and all of them share AIR: the same sky colours tint the sky, the haze between the
## towers, the reflections on glass and wet road. So one mood change recolours the whole city.

## One mood per district (engine.ZONES order). top = sky overhead, haze = horizon and fog,
## low = glow of the city far below, key = light on things, cloud = lit clouds, fog = haze per
## metre, rain / stars / aurora / moon / sea (a sea of clouds below instead of streets) 0..1.
const MOODS := [
	{"top": "070c26", "haze": "1b4a75", "low": "34206c", "key": "a8d8ff", "cloud": "4a3a90", "fog": 0.0088, "rain": 1.0, "stars": 0.2, "aurora": 0.0, "moon": 1.0, "sea": 0.0},
	{"top": "12062c", "haze": "482a72", "low": "6a2260", "key": "ffc0f4", "cloud": "8040a4", "fog": 0.0088, "rain": 0.4, "stars": 0.3, "aurora": 0.0, "moon": 0.0, "sea": 0.0},
	{"top": "0c0d1e", "haze": "40465e", "low": "5e4030", "key": "ffdcae", "cloud": "705048", "fog": 0.0100, "rain": 1.0, "stars": 0.0, "aurora": 0.0, "moon": 0.0, "sea": 0.0},
	{"top": "120808", "haze": "56292a", "low": "7a3212", "key": "ffc8a0", "cloud": "743424", "fog": 0.0110, "rain": 0.0, "stars": 0.0, "aurora": 0.0, "moon": 0.0, "sea": 0.0},
	{"top": "141c58", "haze": "985a62", "low": "5a4682", "key": "ffe2cc", "cloud": "e8a890", "fog": 0.0075, "rain": 0.0, "stars": 0.7, "aurora": 0.0, "moon": 1.0, "sea": 1.0},
	{"top": "06120f", "haze": "225242", "low": "2a5a26", "key": "ccffdc", "cloud": "2c5648", "fog": 0.0110, "rain": 1.0, "stars": 0.0, "aurora": 0.0, "moon": 0.0, "sea": 0.0},
	{"top": "030720", "haze": "184298", "low": "104a9c", "key": "bcd4ff", "cloud": "2444a0", "fog": 0.0085, "rain": 0.0, "stars": 0.8, "aurora": 0.0, "moon": 0.0, "sea": 0.0},
	{"top": "05141c", "haze": "1b626a", "low": "124e5c", "key": "c4fff6", "cloud": "306474", "fog": 0.0092, "rain": 0.6, "stars": 0.1, "aurora": 0.0, "moon": 0.0, "sea": 0.0},
	{"top": "040a20", "haze": "2e407c", "low": "38286e", "key": "ccdcff", "cloud": "26405c", "fog": 0.0075, "rain": 0.0, "stars": 1.0, "aurora": 1.0, "moon": 1.0, "sea": 0.6},
]
const SKULL_MOODS := [
	{"top": "07040c", "haze": "38204c", "low": "1e4c28", "key": "d8ffd0", "cloud": "40205c", "fog": 0.0115, "rain": 0.5, "stars": 0.0, "aurora": 0.0, "moon": 1.0, "sea": 0.0},
	{"top": "040a06", "haze": "1e3e26", "low": "42205c", "key": "e4d0ff", "cloud": "284c30", "fog": 0.0115, "rain": 0.5, "stars": 0.0, "aurora": 0.0, "moon": 1.0, "sea": 0.0},
	{"top": "0c0406", "haze": "482218", "low": "3c1a50", "key": "ffd0b0", "cloud": "5c241c", "fog": 0.0115, "rain": 0.5, "stars": 0.0, "aurora": 0.0, "moon": 1.0, "sea": 0.0},
]
const MOOD_COLORS := ["top", "haze", "low", "key", "cloud"]
const MOOD_NUMBERS := ["fog", "rain", "stars", "aurora", "moon", "sea"]

## Kinds of road surface (UV2.x of the road mesh).
const TOP := 0.0        # the ball's road
const BODY := 1.0       # its sides, underside, kerbs, cables
const TUNNEL := 2.0     # panels of a tunnel through a building
const STREET := 3.0
const PILLAR := 4.0
const TILES := 5.0      # subway wall
const BRICKS := 6.0     # sewer wall
const ADVERT := 7.0     # lit picture on a subway wall (UV 0..1 across and up)

static func mood(zone: int, skull: bool) -> Dictionary:
	var src: Dictionary = SKULL_MOODS[zone % 3] if skull else MOODS[zone % MOODS.size()]
	var m := {}
	for k in MOOD_COLORS:
		var c := Color(str(src[k])).srgb_to_linear()
		m[k] = Vector3(c.r, c.g, c.b)
	for k in MOOD_NUMBERS:
		m[k] = float(src[k])
	return m

static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var m := {}
	for k in MOOD_COLORS:
		m[k] = (a[k] as Vector3).lerp(b[k], t)
	for k in MOOD_NUMBERS:
		m[k] = lerpf(a[k], b[k], t)
	return m

static func is_weak() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

## Older Adreno drivers (Adreno 618 / Galaxy A52) die ~10 s into play with glow, ~2 s with MSAA.
static func is_old_adreno() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Adreno" in gpu and gpu.to_int() < 700

static var _noise: ImageTexture
## One small seamless noise picture feeds every shader (red = big shapes, green = fine grain).
static func noise() -> ImageTexture:
	if _noise == null:
		var a := FastNoiseLite.new()
		a.seed = 5
		a.frequency = 0.03
		a.fractal_octaves = 3
		var b := FastNoiseLite.new()
		b.seed = 9
		b.frequency = 0.09
		b.fractal_octaves = 2
		var ia := a.get_seamless_image(128, 128)
		var ib := b.get_seamless_image(128, 128)
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		for y in 128:
			for x in 128:
				img.set_pixel(x, y, Color(ia.get_pixel(x, y).r, ib.get_pixel(x, y).r, 0.0))
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise

static var _dot: GradientTexture2D
## A soft round dot, made in code.
static func dot() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.width = 64
		_dot.height = 64
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)])
		_dot.gradient = g
	return _dot

## The web renderer shows a shader's numbers as they are (the others turn light into screen colours
## themselves), so there every shader does that as its last step; light that is added on top needs less.
static func shader(code: String) -> Shader:
	var sh := Shader.new()
	var text := code.replace("#air", AIR)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		var end := text.rfind("}")   # fragment() is the last function of every shader here
		text = text.left(end) + "	ALBEDO = pow(max(ALBEDO, vec3(0.0)), vec3(%s));\n}\n" % ("0.75" if "blend_add" in code else "0.4545")
	sh.code = text
	return sh

# ---------- shaders ----------

const AIR := """
uniform vec3 top = vec3(0.003, 0.004, 0.02);
uniform vec3 haze = vec3(0.013, 0.09, 0.23);
uniform vec3 low = vec3(0.06, 0.02, 0.26);
uniform vec3 key = vec3(0.4, 0.7, 1.0);
uniform float fog = 0.009;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
vec3 air(vec3 d) {
	vec3 c = mix(haze, top, smoothstep(0.0, 0.62, d.y));
	return mix(c, low, smoothstep(0.02, -0.5, d.y));
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hash1(float p) { return fract(sin(p * 91.345) * 47453.5453); }
"""

## The dome round the camera: haze, clouds, stars, moon, aurora, a far skyline, the lit streets below.
const SKY := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
#air
uniform vec3 cloud = vec3(0.07, 0.04, 0.28);
uniform float stars = 0.0;
uniform float aurora = 0.0;
uniform float moon = 0.0;
uniform float sea = 0.0;
uniform vec2 drift = vec2(0.0);
varying vec3 dir;
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	vec3 c = air(d);
	float up = abs(d.y);
	vec2 p = d.xz / (up + 0.12);
	if (d.y > 0.0) {
		vec3 n = texture(noise, p * 0.07 + vec2(TIME * 0.003, 0.0)).rgb;
		float g = texture(noise, p * 0.19 - vec2(TIME * 0.004, 0.0)).g;
		float cl = smoothstep(0.44, 0.80, n.r * 0.72 + g * 0.28);
		float fade = smoothstep(0.02, 0.22, d.y);
		if (stars > 0.01) {
			vec2 q = p * 26.0;
			vec2 id = floor(q);
			vec2 l = fract(q) - 0.5 - (vec2(hash(id), hash(id + 7.0)) - 0.5) * 0.6;
			float s = step(0.80, hash(id + 3.0)) * smoothstep(0.012, 0.0, dot(l, l));
			c += vec3(0.7, 0.8, 1.0) * s * stars * fade * (0.5 + 0.5 * sin(TIME * 1.5 + hash(id) * 40.0));
		}
		if (moon > 0.01) {
			vec3 m = normalize(vec3(-0.42, 0.40, -0.82));
			float a = dot(d, m);
			float disc = smoothstep(0.9945, 0.9955, a);
			vec3 face = mix(haze * 2.0 + 0.10, vec3(0.80, 0.84, 0.95), 0.55) * (0.55 + 0.75 * texture(noise, d.xy * 2.2).r);
			c = mix(c, face, disc * moon);
			c += (haze + 0.03) * pow(max(a, 0.0), 40.0) * 0.9 * moon;
		}
		c = mix(c, cloud * (0.35 + 1.1 * n.r), cl * fade * 0.8);
		if (aurora > 0.01) {
			float w = texture(noise, vec2(p.x * 0.05 + TIME * 0.004, 0.3)).r;
			float y = d.y - 0.20 - w * 0.55;
			float ray = 0.55 + 0.45 * texture(noise, vec2(p.x * 0.55, 0.1 + TIME * 0.01)).g;
			float band = smoothstep(-0.02, 0.03, y) * exp(-max(y, 0.0) * 5.0);
			c += mix(vec3(0.02, 0.62, 0.34), vec3(0.42, 0.08, 0.70), smoothstep(0.0, 0.30, y)) * band * ray * aurora * 0.85;
		}
	} else {
		float f = smoothstep(0.05, 0.42, up);
		vec2 g = p * 1.05 + drift;
		float n = texture(noise, g * 0.06).r;
		if (sea > 0.01) {
			float cl = smoothstep(0.25, 0.80, n * 0.7 + texture(noise, g * 0.17 + TIME * 0.002).g * 0.3);
			c = mix(c, mix(low * 0.55, cloud * 1.05, cl), smoothstep(0.02, 0.22, up) * sea);
		}
		// Streets of light far below, and the dark blocks between them.
		vec2 s = abs(fract(g * 0.8) - 0.5);
		vec2 s2 = abs(fract(g * 2.4 + 0.2) - 0.5);
		float big = smoothstep(0.030, 0.0, min(s.x, s.y));
		float small = smoothstep(0.05, 0.0, min(s2.x, s2.y)) * 0.25;
		vec2 dq = fract(g * 14.0) - 0.5; float dots = step(0.80, hash(floor(g * 14.0))) * smoothstep(0.14, 0.0, dot(dq, dq));
		vec3 lamp = mix(vec3(1.0, 0.52, 0.16), key, step(0.5, hash(floor(g * 0.8))));
		c += (lamp * (big + small) * 0.24 + lamp * dots * 0.45) * f * (0.35 + n) * (1.0 - sea);
	}
	// The far skyline: two rows of towers standing in the haze.
	float el = d.y / max(length(d.xz), 0.001);
	if (el > -0.12 && el < 0.42) {
		float an = atan(d.z, d.x) / 6.2831853;
		for (int i = 0; i < 2; i++) {
			float fi = float(i);
			float a = an * (74.0 + 38.0 * (1.0 - fi)) + 200.0;
			float id = floor(a);
			float fx = fract(a);
			float r = hash1(id + fi * 57.0);
			float h = 0.05 + (0.13 + 0.10 * (1.0 - fi)) * r * r * 1.4;
			h += 0.03 * step(abs(fx - 0.5), 0.22) * step(0.5, hash1(id + 9.0));
			h += 0.05 * step(abs(fx - 0.5), 0.025) * step(0.72, hash1(id + 21.0));
			float in_ = step(el, h) * step(0.06, fx);
			vec3 body = mix(haze, top, 0.30 + 0.32 * fi) * 0.85;
			vec2 cell = floor(vec2(fx * 7.0, el * 230.0));
			float lit = step(0.80, hash(cell + id * 3.1)) * step(0.25, fract(el * 230.0));
			vec3 wc = mix(vec3(1.0, 0.55, 0.22), key, step(0.6, hash1(id)));
			body += wc * lit * 0.13 * (0.5 + fi);
			c = mix(c, body, in_ * smoothstep(-0.12, 0.03, el));
		}
	}
	ALBEDO = c;
}
"""

const TOWER := """
shader_type spatial;
render_mode unshaded;
#air
varying vec3 lp;
varying vec3 ln;
varying vec3 sc;
varying vec4 cd;
void vertex() {
	sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * sc;
	ln = NORMAL;
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	float dist = length(rel);
	vec3 d = rel / dist;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 col;
	float down = sc.y * 0.5 - lp.y;           // metres below the roof
	if (abs(ln.y) > 0.5) {
		col = air(vec3(0.0, 0.3, 0.0)) * 0.30;
		vec2 e = sc.xz * 0.5 - abs(lp.xz);
		col += COLOR.rgb * exp(-min(e.x, e.y) * 1.6) * 0.30;
	} else {
		bool sidex = abs(ln.x) > 0.5;
		float wide = sidex ? sc.z : sc.x;
		float fx = (sidex ? lp.z : lp.x) + wide * 0.5;
		float st = cd.a;
		vec2 cs = st < 0.4 ? vec2(1.3, 2.0) : (st < 0.7 ? vec2(3.6, 2.3) : vec2(1.0, 3.4));
		vec2 m0 = st < 0.4 ? vec2(0.20, 0.24) : (st < 0.7 ? vec2(0.03, 0.30) : vec2(0.26, 0.07));
		vec2 g = vec2(fx, down) / cs;
		vec2 fw = fwidth(g) + 0.001;
		vec2 cell = floor(g);
		vec2 q = fract(g);
		float far = smoothstep(0.30, 0.95, max(fw.x, fw.y));
		vec2 e = smoothstep(m0 - fw, m0 + fw, q) * smoothstep(m0 - fw, m0 + fw, 1.0 - q);
		float hh = hash(cell + cd.x * 37.0);
		float part = hash(floor(cell / vec2(5.0, 6.0)) + cd.x * 11.0);        // whole patches awake or asleep
		float floor_ = step(0.94, hash(vec2(cell.y, cd.x * 91.0)));           // a floor working late
		float chance = mix(0.05, 0.42, part * part) + cd.y * 0.10 + floor_ * 0.5;
		float lit = step(1.0 - chance, hh);
		vec3 warm = mix(vec3(1.0, 0.50, 0.17), vec3(1.0, 0.74, 0.42), hash(cell.yx + 5.0));
		vec3 room = mix(warm, key, step(0.72, hash(cell + 17.0)));
		room = mix(room, COLOR.rgb, step(0.95, hash(cell + 31.0)));
		room *= 0.22 + 0.62 * hash(cell * 1.7 + 3.0);
		float grain = texture(noise, vec2(fx, down) * 0.045 + cd.xy).r;
		vec3 wall = (air(vec3(n.x, 0.12, n.z)) * 0.34 + key * 0.012 * (0.5 + 0.5 * n.x)) * (0.55 + 0.9 * grain);
		wall *= 1.0 - 0.45 * smoothstep(0.35, 0.0, abs(fract(down / 21.0) - 0.5) * 21.0);   // ledges
		wall *= 0.75 + 0.25 * smoothstep(0.0, 0.8, min(fx, wide - fx));
		vec3 glass = air(reflect(d, n)) * (0.20 + 0.9 * pow(1.0 - abs(dot(d, n)), 3.0));
		vec3 near = mix(wall, mix(glass, room * (1.15 - 0.65 * q.y), lit), e.x * e.y);
		vec3 blur = mix(wall, glass, 0.35) + vec3(0.62, 0.42, 0.24) * chance * 0.26;
		col = mix(near, blur, far);
		// Neon: a line round the roof, tubes up the corners on some, and the light they throw on the wall.
		float tube = smoothstep(0.55 + dist * 0.002, 0.40, abs(down - 0.7));
		float corner = min(fx, wide - fx);
		float rib = smoothstep(0.32 + dist * 0.002, 0.14, corner) * step(0.5, cd.z);
		vec3 neon = COLOR.rgb;
		col += neon * (tube * 1.25 + exp(-down * 0.30) * 0.17 + rib * 0.95 + exp(-corner * 0.9) * 0.12 * step(0.5, cd.z));
	}
	// Haze: thicker far off and far below.
	float f = 1.0 - exp(-dist * fog - max(-rel.y - 6.0, 0.0) * 0.011);
	ALBEDO = mix(col, air(d), f);
}
"""

## Big signs: columns of invented glyphs (no real words) or a moving picture board.
const SIGN := """
shader_type spatial;
render_mode unshaded, cull_disabled;
#air
varying vec4 cd;
void vertex() { cd = INSTANCE_CUSTOM; }
void fragment() {
	vec3 c;
	float flick = 0.88 + 0.12 * step(0.5, fract(TIME * (0.5 + cd.y) + cd.x));
	if (cd.z < 0.5) {
		vec2 uv = UV * vec2(1.0, 5.0);
		vec2 g = floor(uv);
		vec2 inner = (fract(uv) - vec2(0.18, 0.12)) / vec2(0.64, 0.76);
		float on = 0.0;
		if (inner.x > 0.0 && inner.x < 1.0 && inner.y > 0.0 && inner.y < 1.0) {
			vec2 b = floor(inner * vec2(3.0, 4.0));
			vec2 bq = fract(inner * vec2(3.0, 4.0));
			float pick = hash(g + b * 7.0 + cd.x * 91.0);
			float hor = step(0.55, pick) * smoothstep(0.24, 0.36, bq.y) * smoothstep(0.76, 0.64, bq.y);
			float ver = step(pick, 0.4) * smoothstep(0.24, 0.36, bq.x) * smoothstep(0.76, 0.64, bq.x);
			on = max(hor, ver);
		}
		vec2 ed = min(UV, 1.0 - UV) * vec2(1.0, 5.0);
		float frame = smoothstep(0.07, 0.04, abs(min(ed.x, ed.y) - 0.06));
		c = COLOR.rgb * (0.10 + 0.10 * (1.0 - UV.y) + frame * 0.95) + mix(COLOR.rgb, vec3(1.0), 0.45) * on * 1.25;
	} else {
		// A picture board: rings, waves or bars that move, behind faint screen lines.
		vec2 p = UV - 0.5;
		float t = TIME * (0.25 + 0.3 * cd.y) + cd.x * 20.0;
		float kind = floor(cd.x * 3.0);
		vec3 b = COLOR.gbr;
		float v;
		if (kind < 1.0) {
			v = 0.5 + 0.5 * sin(length(p * vec2(1.0, 1.5)) * 26.0 - t * 5.0);
		} else if (kind < 2.0) {
			v = smoothstep(0.06, 0.0, abs(p.y - 0.22 * sin(p.x * 9.0 + t * 3.0))) + 0.6 * smoothstep(0.05, 0.0, abs(p.y + 0.1 - 0.16 * sin(p.x * 14.0 - t * 4.0)));
		} else {
			v = step(UV.y, 0.0) + step(1.0 - UV.y, 0.15 + 0.7 * abs(sin(floor(UV.x * 9.0) * 1.7 + t * 2.0))) * step(0.15, fract(UV.x * 9.0));
		}
		c = mix(b * 0.10, mix(COLOR.rgb, vec3(1.0), 0.15), clamp(v, 0.0, 1.0)) * 0.85;
		c *= 0.82 + 0.18 * sin(UV.y * 240.0);
		vec2 ed = min(UV, 1.0 - UV);
		c += COLOR.rgb * smoothstep(0.03, 0.01, min(ed.x, ed.y));
	}
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	float dist = length(rel);
	ALBEDO = mix(c * flick, air(rel / dist), 1.0 - exp(-dist * fog * 0.75));
}
"""

const ROAD := """
shader_type spatial;
render_mode unshaded, cull_disabled;
#air
uniform vec3 neon[4];                        // 0-2 the edge colours, 3 = ramp yellow
uniform vec3 ball_pos = vec3(0.0);
uniform vec3 ball_col = vec3(0.3, 0.9, 1.0);
uniform float ball_glow = 1.0;
uniform int surf = 0;                        // what the road is made of outside the city (ball_run_places.gd)
uniform vec3 body_col = vec3(0.2);
varying vec3 bv;
float seam(float v, float every, float w) {
	float s = abs(fract(v / every + 0.5) - 0.5) * every;
	return smoothstep(w + fwidth(v), w * 0.4, s);
}
// 1 planks, 2 packed snow, 3 sandstone, 4 mossy stone, 5 sunken stone, 6 basalt, 7 star glass
vec3 made_of(float x, float y, float grain, vec3 light) {
	vec2 g = texture(noise, vec2(x * 0.125, y * 0.125)).rg;
	vec3 c;
	float cut;
	if (surf == 1) {
		float row = floor(y * 2.0);
		cut = max(seam(y, 0.5, 0.018), smoothstep(0.03, 0.0, abs(x - (hash1(mod(row, 96.0)) - 0.5) * 2.4)) * 0.8);
		c = mix(vec3(0.20, 0.115, 0.058), vec3(0.34, 0.215, 0.12), hash1(mod(row, 96.0) + 3.0)) * (0.70 + 0.55 * texture(noise, vec2(x * 0.0625, y * 1.0)).g);
	} else if (surf == 2) {
		cut = max(smoothstep(0.02, 0.0, abs(g.r - 0.5)) * 0.45, seam(y, 3.0, 0.02) * 0.5);
		c = mix(vec3(0.085, 0.20, 0.33), vec3(0.17, 0.32, 0.46), g.g) * (0.80 + 0.35 * grain);
		c = mix(c, vec3(0.52, 0.62, 0.74), smoothstep(1.7, 2.35, abs(x) + g.r * 0.8));
	} else if (surf == 7) {
		cut = max(seam(x, 0.6, 0.012), seam(y, 0.75, 0.012));
		vec2 q = vec2(x * 6.0, mod(y, 24.0) * 6.0);
		c = vec3(0.012, 0.010, 0.030) + vec3(0.5, 0.45, 0.9) * step(0.965, hash(floor(q))) * smoothstep(0.42, 0.10, length(fract(q) - 0.5)) * 0.8;
		return c * (1.0 - cut) + vec3(0.05, 0.03, 0.12) * cut;
	} else {
		float row = floor(y / 1.5);
		cut = max(seam(y, 1.5, 0.03), smoothstep(0.045, 0.01, abs(abs(x) - 0.45 - 0.5 * mod(row, 2.0))));
		float v = hash(vec2(mod(row, 32.0), floor(x * 0.9 + mod(row, 2.0) * 0.5)));
		if (surf == 3) c = mix(vec3(0.27, 0.115, 0.058), vec3(0.40, 0.20, 0.105), v);
		else if (surf == 4) c = mix(mix(vec3(0.105, 0.108, 0.085), vec3(0.17, 0.17, 0.13), v), vec3(0.055, 0.135, 0.030), smoothstep(0.50, 0.66, g.r));
		else if (surf == 5) c = mix(mix(vec3(0.06, 0.13, 0.145), vec3(0.11, 0.20, 0.21), v), vec3(0.22, 0.10, 0.12), smoothstep(0.58, 0.70, g.r) * 0.6);
		else c = mix(vec3(0.030, 0.026, 0.030), vec3(0.070, 0.060, 0.064), v);
		c *= 0.62 + 0.75 * grain;
		if (surf == 6) return c * light * (1.0 - cut) + vec3(1.0, 0.15, 0.01) * cut * (0.10 + 0.22 * g.g);
	}
	return c * light * (1.0 - 0.7 * cut);
}
void vertex() { bv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - ball_pos; }
void fragment() {
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	float dist = length(rel);
	vec3 d = rel / dist;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float ndv = abs(dot(NORMAL, normalize(-VERTEX)));
	float kind = floor(UV2.x + 0.5);
	float x = UV.x;
	float y = UV.y;
	vec3 col = vec3(0.0);
	float b2 = dot(bv, bv);
	float lit_by_ball = (exp(-b2 * 0.75) * 0.65 + exp(-b2 * 0.16) * 0.10) * ball_glow;
	vec3 mir = air(reflect(d, n));
	float fres = pow(1.0 - ndv, 4.0);
	if (kind < 0.5) {
		// Dark wet asphalt plates between two rows of neon.
		vec2 t1 = texture(noise, vec2(x * 0.0625, y * 0.0625)).rg;
		float grain = texture(noise, vec2(x * 0.5, y * 0.25)).g;
		float wet = smoothstep(0.30, 0.76, t1.r);
		col = (haze * 0.10 + vec3(0.008, 0.009, 0.013)) * (0.65 + 0.7 * grain);
		float line = max(seam(y, 6.0, 0.035), seam(abs(x) - 1.32, 100.0, 0.02));
		col *= 1.0 - 0.75 * line;
		if (surf > 0) {
			col = made_of(x, y, grain, haze * 0.40 + key * 0.55);
			mir *= surf == 7 ? 1.0 : (surf == 2 ? 0.55 : 0.30);
		}
		float il = floor(mod(UV2.y, 4.0) + 0.5);
		float ir = floor(UV2.y * 0.25 + 0.01);
		// The edge colours change every 12 m: their light dips there, so no hard line crosses the road.
		float dip = smoothstep(0.0, 2.2, 6.0 - abs(mod(y, 12.0) - 6.0));
		vec3 nl = neon[int(il)] * (il > 2.5 ? 1.0 : dip);
		vec3 nr = neon[int(ir)] * (ir > 2.5 ? 1.0 : dip);
		float l = 1.8 + x;
		float r = 1.8 - x;
		float shine = 0.75 + 0.45 * wet;
		col += nl * (exp(-l * 1.9) * 0.17 + exp(-l * 6.5) * 0.42) * shine;
		col += nr * (exp(-r * 1.9) * 0.17 + exp(-r * 6.5) * 0.42) * shine;
		col += mir * (0.05 + fres * (0.45 + 0.35 * wet));
		// Arrows that light up in turn, the way to go.
		float ay = mod(y + abs(x) * 0.9, 12.0);
		float arrow = smoothstep(0.17, 0.10, abs(ay - 6.0)) * smoothstep(0.62, 0.55, abs(x));
		float wave = pow(fract(floor((y + abs(x) * 0.9) / 12.0) * 0.25 - TIME * 0.9), 4.0);
		col += mix(nl, nr, 0.5) * arrow * (0.10 + 0.55 * wave);
		col += ball_col * lit_by_ball * (0.50 + 0.25 * wet);
		col *= 1.0 - 0.7 * exp(-max(b2 - 0.115, 0.0) * 16.0);
	} else if (kind < 1.5) {
		vec3 tint = neon[int(mod(UV2.y, 4.0))];
		float rib = seam(y, 2.0, 0.10);
		col = air(vec3(n.x, n.y * 0.5, n.z)) * 0.20 * (1.0 - 0.6 * rib) + haze * 0.05;
		if (surf > 0) {
			col = body_col * (haze * 0.40 + key * (0.18 + 0.40 * max(n.y, 0.0))) * (1.0 - 0.5 * rib);
			mir *= 0.4;
		}
		col += tint * exp(-abs(abs(x) - 1.8) * 5.0) * 0.12;
		col += mir * fres * 0.35;
	} else if (kind < 2.5) {
		// Tunnel through a building: dark metal panels, light from the strips.
		vec3 tint = neon[int(mod(UV2.y, 4.0))];
		float grain = texture(noise, vec2(x * 0.25, y * 0.125)).g;
		float pan = max(seam(y, 4.0, 0.05), seam(x, 1.6, 0.03));
		col = (haze * 0.16 + vec3(0.012, 0.013, 0.018)) * (0.6 + 0.8 * grain) * (1.0 - 0.8 * pan);
		col += tint * exp(-abs(x - 0.95) * 2.2) * 0.20;
		col += vec3(1.0, 0.86, 0.66) * smoothstep(3.0, 6.6, x) * (0.05 + 0.06 * smoothstep(0.5, 0.0, abs(fract(y / 4.0) - 0.5)));
		col += mir * fres * 0.25 + ball_col * exp(-b2 * 0.16) * 0.22 * ball_glow;
	} else if (kind < 3.5) {
		// The street: wet asphalt, paving, pools of lamp light.
		float ax = abs(x);
		vec2 t1 = texture(noise, vec2(x * 0.0625, y * 0.0625)).rg;
		float puddle = smoothstep(0.42, 0.72, t1.r);
		float walk = step(6.05, ax);
		float slab = max(seam(y, 2.0, 0.03), seam(x, 2.0, 0.03)) * walk;
		col = (haze * 0.16 + vec3(0.010, 0.011, 0.014)) * (0.6 + 0.8 * t1.g) * (1.0 + 0.7 * walk) * (1.0 - 0.6 * slab);
		float ly = mod(y, 12.0) - 6.0;
		vec2 lampd = vec2(ax - 4.9, ly);
		float pool = exp(-dot(lampd, lampd) * 0.16);
		col += vec3(1.0, 0.60, 0.26) * pool * (0.10 + 0.07 * puddle);
		float il = floor(mod(UV2.y, 4.0) + 0.5);
		col += neon[int(il)] * exp(-abs(ax - 6.0) * 1.4) * 0.09 * smoothstep(0.0, 2.2, 6.0 - abs(mod(y, 12.0) - 6.0));
		col += mir * (0.05 + (0.25 + 0.75 * puddle) * fres) + haze * puddle * 0.04;
		col += ball_col * exp(-b2 * 0.12) * 0.14 * ball_glow;
	} else if (kind < 4.5) {
		float pan = seam(y, 5.0, 0.08);
		col = air(vec3(n.x, 0.1, n.z)) * 0.32 * (1.0 - 0.6 * pan);
		if (surf > 0) {
			float gr = texture(noise, vec2(x * 0.5, mod(y, 32.0) * 0.125)).g;
			col = body_col * (haze * 0.42 + key * (0.12 + 0.5 * max(dot(n, vec3(-0.38, 0.4, -0.82)), 0.0))) * (0.6 + 0.7 * gr) * (1.0 - 0.5 * pan);
		}
		col += (surf > 0 ? 0.0 : 1.0) * vec3(1.0, 0.10, 0.06) * smoothstep(0.30, 0.18, abs(mod(y, 20.0) - 6.0)) * 0.5 * (0.5 + 0.5 * sin(TIME * 3.0));
	} else if (kind < 5.5) {
		// Subway: glazed tiles, a coloured band, dirt running down.
		float grime = texture(noise, vec2(y * 0.125, x * 0.06)).r;
		float row = floor(x / 0.30);
		float til = max(seam(x, 0.30, 0.018), seam(y + 0.3 * mod(row, 2.0), 0.60, 0.018));
		til *= smoothstep(26.0, 8.0, dist);
		float up = smoothstep(0.2, 6.6, x);
		col = mix(vec3(0.10, 0.11, 0.12), vec3(0.17, 0.17, 0.16), hash(vec2(row, floor((y + 0.3 * mod(row, 2.0)) / 0.6)))) * (0.14 + 0.16 * up);
		col *= (1.0 - 0.55 * til) * (0.55 + 0.65 * grime);
		col += vec3(1.0, 0.94, 0.84) * pow(up, 3.0) * (0.03 + 0.07 * smoothstep(1.3, 0.0, abs(mod(y + 1.25, 3.0) - 1.5))) + mir * fres * 0.3;
		col += ball_col * exp(-b2 * 0.14) * 0.22 * ball_glow;
	} else if (kind > 6.5) {
		// An advert: a moving picture in a lit frame (no words).
		vec3 tint = neon[int(mod(UV2.y, 4.0))];
		vec2 p = UV - 0.5;
		float w1 = 0.5 + 0.5 * sin(length(p * vec2(1.6, 1.0)) * 24.0 - TIME * 4.0);
		float w2 = smoothstep(0.09, 0.0, abs(p.y - 0.2 * sin(p.x * 8.0 + TIME * 2.0)));
		col = tint * (0.07 + 0.30 * w1 * w1) + tint.gbr * w2 * 0.55 + vec3(0.25) * w2 * w2;
		vec2 ed = min(UV, 1.0 - UV) * vec2(3.0, 1.6);
		col += tint * smoothstep(0.09, 0.05, min(ed.x, ed.y));
	} else {
		// Sewer: old bricks, slime and a green glow from the water.
		float row = floor(x / 0.42);
		float by = y + 0.5 * mod(row, 2.0);
		float brick = max(seam(x, 0.42, 0.03), seam(by, 1.0, 0.03)) * smoothstep(30.0, 9.0, dist);
		float slime = texture(noise, vec2(y * 0.125, x * 0.035 + 0.2)).r;
		col = mix(vec3(0.050, 0.045, 0.035), vec3(0.085, 0.070, 0.050), hash(vec2(row, floor(by)))) * (1.0 - 0.6 * brick);
		col = mix(col, vec3(0.02, 0.085, 0.025), smoothstep(0.48, 0.66, slime) * 0.85);
		col += vec3(0.06, 0.42, 0.08) * exp(-max(x, 0.0) * 1.1) * 0.55;
		col += vec3(0.10, 0.34, 0.10) * smoothstep(4.0, 6.6, x) * 0.30;
		col += ball_col * exp(-b2 * 0.14) * 0.20 * ball_glow;
	}
	float f = 1.0 - exp(-dist * fog * 0.8 - max(-rel.y - 9.0, 0.0) * 0.011);
	ALBEDO = mix(col, air(d), f);
}
"""

## Neon tubes: COLOR = the light; UV.x > 0.5 = a pulse runs along it (UV.y = metres).
const NEON := """
shader_type spatial;
render_mode unshaded, cull_disabled;
#air
uniform float boost = 1.25;
void fragment() {
	float p = step(0.5, UV.x) * pow(fract(UV.y / 24.0 - TIME * 0.9), 10.0);
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	float dist = length(rel);
	vec3 c = COLOR.rgb * boost * (0.92 + 0.8 * p) + p * 0.35;
	ALBEDO = mix(c, air(rel / dist), 1.0 - exp(-dist * fog * 0.55));
}
"""

## Soft light standing in the air beside a tube (COLOR.a fades it out).
const AURA := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float power = 1.0;
void fragment() {
	ALBEDO = COLOR.rgb * power;
	ALPHA = COLOR.a * COLOR.a * exp(length(VERTEX) * -0.012);
}
"""

## Things on the road, cars, roofs: COLOR = colour, COLOR.a = how much it shines by itself
## (0.3 = a slow red blink).
const PROP := """
shader_type spatial;
render_mode unshaded;
#air
void fragment() {
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	float dist = length(rel);
	vec3 v = normalize(-VERTEX);
	vec3 l = normalize(vec3(-0.35, 0.75, 0.55));
	vec3 n = normalize(NORMAL);
	float ndv = max(dot(n, v), 0.0);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz;
	vec3 c = COLOR.rgb * (haze * 0.9 + key * (0.10 + 0.55 * max(dot(n, l), 0.0)));
	c += air(r) * (0.10 + 0.8 * pow(1.0 - ndv, 3.0));
	c += key * pow(max(dot(reflect(-l, n), v), 0.0), 26.0) * 0.45;
	float a = COLOR.a;
	float blink = abs(a - 0.3) < 0.02 ? 0.25 + 1.2 * step(0.55, fract(TIME * 0.6)) : 1.0;
	vec3 em = (COLOR.rgb * (0.80 + 0.55 * ndv) + vec3(0.22) * pow(ndv, 4.0)) * 1.15;
	c = mix(c, em, abs(a - 0.3) < 0.02 ? 1.0 : a) * blink;
	ALBEDO = mix(c, air(rel / dist), 1.0 - exp(-dist * fog * 0.6 - max(-rel.y - 6.0, 0.0) * 0.006));
}
"""

## A light curtain: gate fields and the glow round laser beams.
const FIELD := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col = vec3(1.0);
uniform float strength = 0.35;
void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	float edge = exp(-min(e.x * 9.0, e.y * 7.0));
	float lines = 0.55 + 0.45 * sin(UV.y * 70.0 + TIME * 5.0);
	float sweep = pow(fract(UV.y - TIME * 0.35), 8.0);
	ALBEDO = col * (0.35 * lines + edge * 0.9 + sweep * 0.5);
	ALPHA = strength;
}
"""

## A glassy shell: bright at the rim, clear in the middle.
const BUBBLE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 col = vec3(0.3, 0.7, 1.0);
uniform float power = 1.0;
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(-VERTEX)), 0.0, 1.0);
	float hex = 0.8 + 0.2 * sin(UV.y * 60.0 + TIME * 4.0) * sin(UV.x * 90.0);
	ALBEDO = col * (pow(1.0 - ndv, 2.5) * 1.6 * hex + 0.05) * power;
}
"""

const TAIL := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float a = 1.0 - UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float n = texture(noise, vec2(UV.x * 0.9 - TIME * 1.9, UV.y * 0.55)).g;
	float n2 = texture(noise, vec2(UV.x * 0.5 - TIME * 1.1, UV.y * 0.3 + 0.4)).r;
	float body = smoothstep(1.0, 0.15, across + UV.x * 0.25);
	float bolt = smoothstep(0.07, 0.0, abs(n - 0.5)) * 0.9;
	float streak = 0.30 + 0.9 * smoothstep(0.40, 0.72, n2);
	ALBEDO = mix(COLOR.rgb, vec3(1.0), 0.45 * bolt * a);
	ALPHA = clamp(body * a * a * (streak * 0.62 + bolt * 0.7) + exp(-across * 5.0) * a * a * a * 0.5, 0.0, 1.0);
}
"""

const BALL := """
shader_type spatial;
render_mode unshaded;
#air
uniform vec3 col_a = vec3(0.1, 0.6, 1.0);
uniform vec3 col_b = vec3(0.6, 1.0, 1.0);
uniform float time = 0.0;
uniform float rainbow = 0.0;
uniform int pattern = 0;   // 0 neon, 1 soccer, 2 smiley, 3 eyeball, 4 disco, 5 eight ball
varying vec3 lp;
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 2.0, 1.0) / 3.0) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
float ring(vec2 q, vec2 c, float r, float w) { return 1.0 - smoothstep(w * 0.6, w, abs(length(q - c) - r)); }
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 vn = normalize(NORMAL);
	vec3 v = normalize(-VERTEX);
	float ndv = clamp(dot(vn, v), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.5);
	vec3 n = normalize(lp);
	vec3 l = normalize(vec3(-0.45, 0.70, 0.55));
	float dif = 0.42 + 0.68 * max(dot(vn, l), 0.0);
	float spec = pow(max(dot(reflect(-l, vn), v), 0.0), 42.0);
	vec3 mir = air((INV_VIEW_MATRIX * vec4(reflect(-v, vn), 0.0)).xyz);
	vec3 gloss = vec3(1.0) * spec * 0.9 + mir * (0.25 + fres * 1.2);
	if (pattern == 1) {
		// Soccer ball: dark patches at the 12 corners of an icosahedron, seams between the rest.
		float g = 1.618034;
		vec3 c12[12] = vec3[](vec3(0.0, 1.0, g), vec3(0.0, 1.0, -g), vec3(0.0, -1.0, g), vec3(0.0, -1.0, -g),
			vec3(1.0, g, 0.0), vec3(1.0, -g, 0.0), vec3(-1.0, g, 0.0), vec3(-1.0, -g, 0.0),
			vec3(g, 0.0, 1.0), vec3(g, 0.0, -1.0), vec3(-g, 0.0, 1.0), vec3(-g, 0.0, -1.0));
		float d1 = -1.0;
		float d2 = -1.0;
		for (int i = 0; i < 12; i++) {
			float d = dot(n, normalize(c12[i]));
			if (d > d1) { d2 = d1; d1 = d; } else if (d > d2) { d2 = d; }
		}
		float pt = smoothstep(0.925, 0.935, d1);
		float seam = 1.0 - smoothstep(0.004, 0.014, d1 - d2);
		vec3 c = mix(vec3(0.86), vec3(0.03), pt);
		c = mix(c, vec3(0.20), seam * (1.0 - pt));
		ALBEDO = c * dif + gloss * 0.7 + col_b * fres * 0.35;
	} else if (pattern == 2) {
		// Smiley on both sides (it rolls, so a face keeps coming round).
		vec2 q = n.xy;
		float eye = smoothstep(0.10, 0.085, length((q - vec2(-0.28, 0.25)) * vec2(1.25, 0.85))) + smoothstep(0.10, 0.085, length((q - vec2(0.28, 0.25)) * vec2(1.25, 0.85)));
		float mouth = ring(q, vec2(0.0, 0.08), 0.42, 0.06) * step(q.y, -0.05);
		float ink = clamp(eye + mouth, 0.0, 1.0) * step(0.3, abs(n.z));
		ALBEDO = mix(vec3(1.0, 0.66, 0.04), vec3(0.10, 0.03, 0.0), ink) * dif + gloss * 0.6 + vec3(1.0, 0.45, 0.05) * fres * 0.5;
	} else if (pattern == 3) {
		// Eyeball: white with red veins, an iris in the glow colour and a black pupil.
		float f = abs(n.z);
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(sin(n.x * 18.0 + sin(n.y * 13.0) * 2.0)));
		vec3 c = mix(vec3(0.90, 0.86, 0.82), vec3(0.62, 0.03, 0.03), vein * 0.5 * (1.0 - f));
		float a = atan(n.y, n.x);
		c = mix(c, col_b * (0.45 + 0.40 * sin(a * 26.0 + sin(a * 7.0) * 2.0)), smoothstep(0.850, 0.862, f));
		c = mix(c, vec3(0.01), smoothstep(0.012, 0.0, abs(f - 0.858)) * 0.7);
		c = mix(c, vec3(0.0), smoothstep(0.945, 0.955, f));
		ALBEDO = c * dif + gloss * 0.9 + col_b * fres * 0.3;
	} else if (pattern == 4) {
		// Disco ball: mirror tiles that flash in turn.
		vec2 t = vec2(atan(n.z, n.x) * 6.0, asin(n.y) * 6.0);
		vec2 cell = floor(t);
		vec2 inr = fract(t);
		float gap = step(0.07, inr.x) * step(0.07, inr.y);
		float h = hash(cell);
		float flash = pow(max(0.0, sin(time * 3.0 + h * 40.0)), 12.0);
		ALBEDO = (vec3(0.16, 0.17, 0.21) * dif + mir * (0.7 + h * 1.6) + h * 0.16 + hue(h + time * 0.1) * flash * 1.5) * gap + col_b * fres * 0.6 + spec;
	} else if (pattern == 5) {
		// Eight ball: black, a white disc with an 8 on both sides.
		vec2 q = n.xy;
		float disc = smoothstep(0.815, 0.825, abs(n.z));
		float eight = max(ring(q, vec2(0.0, 0.1), 0.085, 0.03), ring(q, vec2(0.0, -0.1), 0.1, 0.03));
		vec3 c = mix(vec3(0.012), vec3(0.88), disc);
		c = mix(c, vec3(0.012), eight * disc);
		ALBEDO = c * dif + gloss + col_b * fres * 0.5;
	} else {
		// A glass ball full of lightning: dark inside, bolts that crawl, a hot rim.
		vec2 u = vec2(UV.x * 2.0, UV.y);
		float w = texture(noise, u * 0.5 + vec2(time * 0.05, time * 0.03)).r;
		float n1 = texture(noise, u * 0.55 + w * 0.35 + vec2(0.0, time * 0.10)).r;
		float n2 = texture(noise, u * 0.45 - w * 0.30 + vec2(time * 0.07, 0.35)).g;
		float b1 = smoothstep(0.026, 0.0, abs(n1 - 0.5));
		float b2 = smoothstep(0.020, 0.0, abs(n2 - 0.5));
		float cloud = smoothstep(0.35, 0.75, n1);
		float band = smoothstep(0.47, 0.5, abs(fract(UV.x * 3.0) - 0.5));
		vec3 a = mix(col_a, hue(UV.y + time * 0.2), rainbow);
		vec3 b = mix(col_b, hue(UV.x + time * 0.3), rainbow);
		vec3 c = mix(a, b, 0.25) * (0.10 + 0.22 * cloud) * (0.5 + 0.6 * ndv);
		c += b * (b1 * 1.1 + b2 * 0.7 + band * 0.55) + vec3(1.0) * (b1 * b1 * 0.55);
		ALBEDO = c + b * (fres * 1.9 + smoothstep(0.65, 0.0, ndv) * 0.35 + 0.05) + gloss * 0.6;
	}
}
"""

# ---------- shapes ----------

## A road mesh in the making: quads into plain arrays (much quicker than SurfaceTool).
class Geo:
	extends RefCounted
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var ix := PackedInt32Array()

	func _faces() -> void:
		var k := v.size() - 4
		ix.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))

	## a-b across, b-c along. `tag` = Vector2(kind of surface, colour index).
	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, n0: Vector3, n1: Vector3, uv0: Vector2, uv1: Vector2, tag: Vector2) -> void:
		v.append_array(PackedVector3Array([a, b, cc, d]))
		n.append_array(PackedVector3Array([n0, n0, n1, n1]))
		u.append_array(PackedVector2Array([uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]))
		u2.append_array(PackedVector2Array([tag, tag, tag, tag]))
		_faces()

	func light(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color, uv0 := Vector2.ZERO, uv1 := Vector2.ZERO) -> void:
		v.append_array(PackedVector3Array([a, b, cc, d]))
		c.append_array(PackedColorArray([col, col, col, col]))
		u.append_array(PackedVector2Array([uv0, uv0, uv1, uv1]))
		_faces()

	## Light that fades out from the edge a-d to the edge b-c.
	func aura(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color, k: float) -> void:
		var on := Color(col.r, col.g, col.b, k)
		var off := Color(col.r, col.g, col.b, 0.0)
		v.append_array(PackedVector3Array([a, b, cc, d]))
		c.append_array(PackedColorArray([on, off, off, on]))
		_faces()

	func commit() -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty():
			return m
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		if not n.is_empty():
			arr[Mesh.ARRAY_NORMAL] = n
		if not c.is_empty():
			arr[Mesh.ARRAY_COLOR] = c
		if not u.is_empty():
			arr[Mesh.ARRAY_TEX_UV] = u
		if not u2.is_empty():
			arr[Mesh.ARRAY_TEX_UV2] = u2
		arr[Mesh.ARRAY_INDEX] = ix
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

## Several simple shapes joined into one mesh with a colour and a shine each (PROP shader):
## one draw call for a whole saw or barrier.
class Kit:
	extends RefCounted
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	func add(mesh: Mesh, at: Transform3D, col: Color, shine: float = 0.0) -> Kit:
		var a := mesh.surface_get_arrays(0)
		var base := v.size()
		var cc := Color(col.r, col.g, col.b, shine)
		var nb := at.basis.inverse().transposed()
		for p in a[Mesh.ARRAY_VERTEX]:
			v.append(at * (p as Vector3))
			c.append(cc)
		for q in a[Mesh.ARRAY_NORMAL]:
			n.append((nb * (q as Vector3)).normalized())
		var flip := at.basis.determinant() < 0.0
		var src: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, src.size(), 3):
			ix.append(base + src[i])
			ix.append(base + src[i + (2 if flip else 1)])
			ix.append(base + src[i + (1 if flip else 2)])
		return self

	func box(size: Vector3, pos: Vector3, col: Color, shine: float = 0.0, rot := Vector3.ZERO) -> Kit:
		var m := BoxMesh.new()
		m.size = size
		return add(m, Transform3D(Basis.from_euler(rot), pos), col, shine)

	func rod(r0: float, r1: float, h: float, pos: Vector3, col: Color, shine: float = 0.0, rot := Vector3.ZERO, sides: int = 16) -> Kit:
		var m := CylinderMesh.new()
		m.bottom_radius = r0
		m.top_radius = r1
		m.height = h
		m.radial_segments = sides
		m.rings = 0
		return add(m, Transform3D(Basis.from_euler(rot), pos), col, shine)

	func ball(r: float, pos: Vector3, col: Color, shine: float = 0.0, seg: int = 16) -> Kit:
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = seg
		m.rings = seg / 2
		return add(m, Transform3D(Basis.IDENTITY, pos), col, shine)

	func hoop(inner: float, outer: float, pos: Vector3, col: Color, shine: float = 0.0, rot := Vector3.ZERO, seg: int = 28) -> Kit:
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = seg
		m.ring_segments = 8
		return add(m, Transform3D(Basis.from_euler(rot), pos), col, shine)

	## A flat face (corners clockwise seen from the front), flat-lit.
	func face(pts: Array, col: Color, shine: float = 0.0) -> Kit:
		var base := v.size()
		var nn: Vector3 = ((pts[0] as Vector3) - (pts[2] as Vector3)).cross((pts[0] as Vector3) - (pts[1] as Vector3)).normalized()
		for p in pts:
			v.append(p)
			n.append(nn)
			c.append(Color(col.r, col.g, col.b, shine))
		for i in range(1, pts.size() - 1):
			ix.append_array(PackedInt32Array([base, base + i, base + i + 1]))
		return self

	func commit() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

const METAL := Color(0.10, 0.11, 0.15)
const STEEL := Color(0.50, 0.55, 0.64)

## A cut stone: six-sided, flat facets.
static func gem_mesh() -> ArrayMesh:
	var k := Kit.new()
	var col := Color(0.10, 0.85, 1.0)
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var p := Vector3(cos(a) * 0.20, 0.05, sin(a) * 0.20)
		var q := Vector3(cos(b) * 0.20, 0.05, sin(b) * 0.20)
		var p2 := Vector3(cos(a) * 0.11, 0.18, sin(a) * 0.11)
		var q2 := Vector3(cos(b) * 0.11, 0.18, sin(b) * 0.11)
		var bright := 0.62 + 0.38 * float(i % 2)
		k.face([p, p2, q2, q], col * bright, 0.78)
		k.face([p2, Vector3(0, 0.18, 0), q2], col.lerp(Color.WHITE, 0.6), 0.9)
		k.face([q, Vector3(0, -0.26, 0), p], col * (1.35 - bright), 0.72)
	return k.commit()

## A barrier across part of the road: dark body, amber warning stripes, lit edges.
static func block_mesh(w: float) -> ArrayMesh:
	var k := Kit.new()
	var amber := Color(1.0, 0.42, 0.03)
	k.box(Vector3(w, 0.62, 0.42), Vector3(0, 0.36, 0), METAL)
	k.box(Vector3(w + 0.06, 0.09, 0.54), Vector3(0, 0.045, 0), METAL * 1.6)
	k.box(Vector3(w + 0.02, 0.07, 0.48), Vector3(0, 0.71, 0), amber, 1.0)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.07, 0.75, 0.50), Vector3(sx * (w * 0.5 - 0.02), 0.375, 0), amber, 1.0)
	# Slanted stripes on the front, cut off at the posts.
	var z := 0.216
	var x0 := -w * 0.5 + 0.06
	var x1 := w * 0.5 - 0.06
	var x := x0 - 0.26
	while x < x1:
		var a := clampf(x, x0, x1)
		var b := clampf(x + 0.15, x0, x1)
		var at := clampf(x + 0.26, x0, x1)
		var bt := clampf(x + 0.41, x0, x1)
		if b - a > 0.01 or bt - at > 0.01:
			k.face([Vector3(a, 0.17, z), Vector3(at, 0.60, z), Vector3(bt, 0.60, z), Vector3(b, 0.17, z)], amber, 0.75)
		x += 0.32
	return k.commit()

## A round toothed blade facing the player (drawn round its own centre).
static func saw_mesh(red: Color) -> ArrayMesh:
	var k := Kit.new()
	var teeth := 14
	for i in teeth:
		var a := TAU * i / teeth
		var b := TAU * (i + 1) / teeth
		var root0 := Vector2(cos(a), sin(a)) * 0.48
		var root1 := Vector2(cos(b), sin(b)) * 0.48
		var tip := Vector2(cos(a + 0.08), sin(a + 0.08)) * 0.64
		for s in [1.0, -1.0]:
			var z: float = 0.035 * s
			var hub := Vector3(0, 0, z * 1.5)
			var r0 := Vector3(root0.x, root0.y, z)
			var r1 := Vector3(root1.x, root1.y, z)
			var t := Vector3(tip.x, tip.y, 0)
			var steel := STEEL * (0.26 + 0.12 * float(i % 2))
			if s > 0.0:
				k.face([hub, r1, r0], steel, 0.10)
				k.face([r0, r1, t], red.lerp(Color(1.0, 0.35, 0.10), 0.30), 0.95)
			else:
				k.face([hub, r0, r1], steel, 0.10)
				k.face([r0, t, r1], red, 0.95)
	k.hoop(0.40, 0.46, Vector3.ZERO, red, 1.0, Vector3(PI / 2.0, 0, 0))
	k.hoop(0.15, 0.20, Vector3(0, 0, 0.04), red, 1.0, Vector3(PI / 2.0, 0, 0), 16)
	k.rod(0.11, 0.09, 0.16, Vector3.ZERO, STEEL, 0.0, Vector3(PI / 2.0, 0, 0), 12)
	for i in 3:
		var a := TAU * i / 3.0
		k.rod(0.055, 0.055, 0.09, Vector3(cos(a), sin(a), 0) * 0.30, Color(0.02, 0.02, 0.03), 0.0, Vector3(PI / 2.0, 0, 0), 10)
	return k.commit()

static func saw_slot_mesh(reach: float, red: Color) -> ArrayMesh:
	var k := Kit.new()
	k.box(Vector3(reach, 0.02, 0.20), Vector3(0, 0, 0), METAL * 1.8)
	k.box(Vector3(reach - 0.1, 0.022, 0.06), Vector3(0, 0.004, 0), Color(0.004, 0.004, 0.006))
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.12, 0.26, 0.26), Vector3(sx * reach * 0.5, 0.13, 0), METAL * 1.5)
		k.box(Vector3(0.125, 0.05, 0.265), Vector3(sx * reach * 0.5, 0.24, 0), red, 1.0)
	return k.commit()

static func laser_post_mesh(hw: float, col: Color) -> ArrayMesh:
	var k := Kit.new()
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hw + 0.10)
		k.box(Vector3(0.34, 0.12, 0.42), Vector3(x, 0.06, 0), METAL * 1.4)
		k.box(Vector3(0.20, 0.95, 0.22), Vector3(x, 0.55, 0), METAL)
		k.box(Vector3(0.26, 0.14, 0.28), Vector3(x, 1.06, 0), METAL * 1.6)
		k.box(Vector3(0.27, 0.05, 0.29), Vector3(x, 1.10, 0), col, 1.0)
		k.box(Vector3(0.05, 0.86, 0.23), Vector3(x + sx * 0.05, 0.55, 0), col, 1.0)
		for i in 3:   # the eyes the beams come out of
			k.rod(0.075, 0.055, 0.10, Vector3(x - sx * 0.12, 0.16 + i * 0.2, 0), STEEL, 0.0, Vector3(0, 0, sx * PI / 2.0), 10)
	return k.commit()

static func beams_mesh(hw: float, col: Color) -> ArrayMesh:
	var k := Kit.new()
	for i in 3:
		k.box(Vector3(hw * 2.0, 0.035, 0.035), Vector3(0, 0.16 + i * 0.2, 0), col.lerp(Color.WHITE, 0.35), 1.0)
	return k.commit()

## A round plate in the road: `arrows` for the boost, bars for the speed trap.
static func pad_mesh(col: Color, arrows: bool) -> ArrayMesh:
	var k := Kit.new()
	k.rod(0.70, 0.64, 0.05, Vector3(0, 0.02, 0), METAL * 1.3, 0.0, Vector3.ZERO, 24)
	k.hoop(0.52, 0.62, Vector3(0, 0.05, 0), col, 1.0)
	k.rod(0.50, 0.50, 0.012, Vector3(0, 0.05, 0), col * 0.16, 0.85, Vector3.ZERO, 24)
	var y := 0.062
	if arrows:
		for i in 3:
			var z := 0.26 - i * 0.25
			var cc := col.lerp(Color.WHITE, 0.25 + 0.25 * i)
			k.face([Vector3(-0.26, y, z + 0.10), Vector3(0, y, z - 0.14), Vector3(0, y, z - 0.03), Vector3(-0.26, y, z + 0.20)], cc, 1.0)
			k.face([Vector3(0, y, z - 0.14), Vector3(0.26, y, z + 0.10), Vector3(0.26, y, z + 0.20), Vector3(0, y, z - 0.03)], cc, 1.0)
	else:
		for i in 3:
			k.box(Vector3(0.62 - absf(i - 1.0) * 0.2, 0.012, 0.09), Vector3(0, y, (i - 1.0) * 0.22), col, 1.0)
	return k.commit()

## The things inside the power-up bubbles: a shield, a horseshoe magnet, a plain core.
static func pickup_mesh(kind: String, col: Color) -> ArrayMesh:
	var k := Kit.new()
	match kind:
		"shield":
			for s in [1.0, -1.0]:
				var p := [Vector3(-0.17, 0.17, 0), Vector3(0, 0.23, 0), Vector3(0.17, 0.17, 0), Vector3(0.16, -0.03, 0), Vector3(0, -0.24, 0), Vector3(-0.16, -0.03, 0)]
				var mid := Vector3(0, 0.02, 0.09 * s)
				for i in 6:
					var a: Vector3 = p[i]
					var b: Vector3 = p[(i + 1) % 6]
					var cc := col.lerp(Color.WHITE, 0.55 if i in [0, 5, 4] else 0.10)
					k.face([mid, a, b] if s > 0.0 else [mid, b, a], cc, 0.88)
		"magnet":
			# A horseshoe: half a ring of short pieces, two legs, pale tips.
			var red := Color(0.95, 0.05, 0.04)
			for i in 9:
				var a := PI * (i + 0.5) / 9.0
				k.box(Vector3(0.11, 0.075, 0.12), Vector3(cos(a) * 0.15, 0.04 + sin(a) * 0.15, 0), red, 0.6, Vector3(0, 0, a))
			for sx in [-1.0, 1.0]:
				k.box(Vector3(0.11, 0.16, 0.12), Vector3(sx * 0.15, -0.04, 0), red, 0.6)
				k.box(Vector3(0.115, 0.10, 0.125), Vector3(sx * 0.15, -0.16, 0), Color(0.95, 0.96, 1.0), 0.9)
		_:
			k.ball(0.20, Vector3.ZERO, col, 0.9)
			k.hoop(0.27, 0.31, Vector3.ZERO, col.lerp(Color.WHITE, 0.4), 1.0, Vector3(0.5, 0, 0.3))
	return k.commit()

## The arch at a checkpoint; `gold` = the bigger one where a level starts.
static func arch_mesh(hw: float, gold: bool) -> ArrayMesh:
	var k := Kit.new()
	var green := Color(0.10, 1.0, 0.30)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.44, 0.20, 0.60), Vector3(sx * (hw + 0.26), 0.10, 0), METAL * 1.4)
		k.box(Vector3(0.24, 2.9, 0.28), Vector3(sx * (hw + 0.26), 1.45, 0), METAL)
		k.box(Vector3(0.07, 2.7, 0.30), Vector3(sx * (hw + 0.17), 1.45, 0), green, 1.0)
	k.box(Vector3(hw * 2.0 + 0.8, 0.56, 0.16), Vector3(0, 2.75, 0), Color(0.008, 0.035, 0.018), 0.5)
	k.box(Vector3(hw * 2.0 + 0.8, 0.06, 0.20), Vector3(0, 3.04, 0), green, 1.0)
	k.box(Vector3(hw * 2.0 + 0.8, 0.06, 0.20), Vector3(0, 2.46, 0), green, 1.0)
	for i in 12:
		for j in 2:
			var cw := hw * 2.0 / 12.0
			k.box(Vector3(cw, 0.012, 0.2), Vector3(-hw + cw * (i + 0.5), 0.012, 0.1 - j * 0.2), Color(0.9, 1.0, 0.92) if (i + j) % 2 == 0 else Color(0.02, 0.30, 0.08), 0.8)
	if gold:
		var g := Color(1.0, 0.58, 0.06)
		for sx in [-1.0, 1.0]:
			k.box(Vector3(0.34, 4.8, 0.40), Vector3(sx * (hw + 0.72), 2.4, 0), METAL * 1.2)
			k.box(Vector3(0.10, 4.6, 0.42), Vector3(sx * (hw + 0.60), 2.4, 0), g, 1.0)
			k.box(Vector3(0.10, 0.9, 0.12), Vector3(sx * (hw + 0.72), 5.2, 0), g, 1.0)
		k.box(Vector3(hw * 2.0 + 1.5, 1.30, 0.14), Vector3(0, 3.95, 0), Color(0.05, 0.026, 0.006), 0.5)
		k.box(Vector3(hw * 2.0 + 1.8, 0.12, 0.24), Vector3(0, 4.66, 0), g, 1.0)
		k.box(Vector3(hw * 2.0 + 1.8, 0.08, 0.24), Vector3(0, 3.26, 0), g, 1.0)
	return k.commit()

static func gate_mesh(hw: float, col: Color) -> ArrayMesh:
	var k := Kit.new()
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.42, 0.16, 0.60), Vector3(sx * (hw + 0.2), 0.08, 0), METAL * 1.4)
		k.box(Vector3(0.28, 2.5, 0.40), Vector3(sx * (hw + 0.2), 1.25, 0), METAL)
		k.box(Vector3(0.09, 2.4, 0.42), Vector3(sx * (hw + 0.09), 1.2, 0), col, 1.0)
	k.box(Vector3(hw * 2.0 + 0.7, 0.30, 0.40), Vector3(0, 2.52, 0), METAL)
	k.box(Vector3(hw * 2.0 + 0.2, 0.09, 0.42), Vector3(0, 2.38, 0), col, 1.0)
	k.box(Vector3(hw * 2.0 + 0.7, 0.05, 0.42), Vector3(0, 2.68, 0), col, 1.0)
	return k.commit()

## A flying car with its lights and the streak they leave (nose towards -z).
static func car_mesh() -> ArrayMesh:
	var k := Kit.new()
	k.box(Vector3(1.0, 0.26, 2.3), Vector3.ZERO, METAL * 1.6)
	k.box(Vector3(0.72, 0.24, 1.1), Vector3(0, 0.22, 0.1), Color(0.02, 0.03, 0.05))
	k.box(Vector3(1.24, 0.06, 0.9), Vector3(0, -0.05, 0.5), METAL * 1.2)
	k.box(Vector3(0.9, 0.10, 0.06), Vector3(0, 0.02, -1.16), Color(0.75, 0.92, 1.0), 1.0)
	k.box(Vector3(0.95, 0.10, 0.06), Vector3(0, 0.04, 1.16), Color(1.0, 0.05, 0.05), 1.0)
	k.box(Vector3(1.02, 0.03, 2.0), Vector3(0, -0.13, 0), Color(0.05, 0.55, 0.95), 1.0)
	for sx in [-1.0, 1.0]:
		k.face([Vector3(sx * 0.42 - 0.06, 0.04, 1.2), Vector3(sx * 0.42 + 0.06, 0.04, 1.2), Vector3(sx * 0.42, 0.04, 5.0)], Color(0.75, 0.02, 0.03), 1.0)
		k.face([Vector3(sx * 0.42 + 0.06, 0.03, 1.2), Vector3(sx * 0.42 - 0.06, 0.03, 1.2), Vector3(sx * 0.42, 0.03, 5.0)], Color(0.75, 0.02, 0.03), 1.0)
	return k.commit()

## What stands on a tower's roof: 1 x 1 m footprint (scaled to the tower), heights in metres.
static func roof_mesh() -> ArrayMesh:
	var k := Kit.new()
	var wall := Color(0.07, 0.08, 0.11)
	k.box(Vector3(0.72, 6.0, 0.72), Vector3(0, 3.0, 0), wall)
	k.box(Vector3(0.735, 0.28, 0.735), Vector3(0, 5.5, 0), Color(0.75, 0.80, 0.90), 0.8)
	k.box(Vector3(0.44, 4.5, 0.44), Vector3(-0.06, 8.2, 0.04), wall * 1.2)
	k.box(Vector3(0.10, 1.6, 0.14), Vector3(0.42, 0.8, 0.30), wall * 1.6)
	k.box(Vector3(0.14, 1.2, 0.10), Vector3(-0.42, 0.6, -0.28), wall * 1.6)
	k.box(Vector3(0.030, 13.0, 0.030), Vector3(-0.06, 16.9, 0.04), wall * 2.0)
	k.box(Vector3(0.012, 7.0, 0.012), Vector3(0.12, 13.5, -0.10), wall * 2.0)
	k.box(Vector3(0.05, 0.7, 0.05), Vector3(-0.06, 23.4, 0.04), Color(1.0, 0.06, 0.04), 0.3)
	return k.commit()
const ROOF_H := 24.0

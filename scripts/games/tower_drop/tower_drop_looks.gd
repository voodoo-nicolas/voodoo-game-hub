extends RefCounted

## Ball Drop's looks (2026-12-29, owner: "work on the graphics"): the eight worlds' colours and every shader.
## Everything is drawn with small unshaded shaders that carry their own light (no lamps, no shadow maps):
## that keeps the view fast on weak chips and the same on the PC, phone and web renderers.
## One shader is compiled per world and part (`#define STYLE n`), so only the world on screen costs anything.
## Colours typed inside a shader are light values (darker than the same number as a screen colour).

## sky top / sky low = the backdrop's two colours; `fog` = what far rings fade into; a / b = the two rim colours;
## slab = the platforms' own colour; glow = how strongly the rims shine; mote = what drifts in the air.
const WORLDS := [
	{"name": "Neon City", "a": "27e8ff", "b": "ff3fd8", "slab": "1b3350", "fog": "1a1040", "key": "9fc4ff", "low": "4a2a90", "glow": 1.0, "dim": 0.50, "mote": "5fd8ff", "drift": 0.35, "size": 0.035, "music": "lively",
		"hint": "Drag left or right to turn the pillar"},
	{"name": "Lava Forge", "a": "ff8a2a", "b": "ffc04a", "slab": "4a3a38", "fog": "3a0d06", "key": "ffd9b0", "low": "d83a12", "glow": 0.75, "dim": 0.55, "mote": "ff9a3a", "drift": 1.1, "size": 0.04, "music": "lively",
		"hint": "Cracked slabs break after one bounce"},
	{"name": "Ice Cavern", "a": "bff4ff", "b": "7fb8ff", "slab": "7fb6dc", "fog": "0e3a6a", "key": "ffffff", "low": "4a90d8", "glow": 0.5, "dim": 0.55, "mote": "ffffff", "drift": -0.55, "size": 0.04, "music": "calm",
		"hint": "Slippery: the pillar glides on after you let go"},
	{"name": "Jungle Temple", "a": "ffd86a", "b": "8fe05a", "slab": "8a8a62", "fog": "0c2c1c", "key": "fff2c0", "low": "2e7a4a", "glow": 0.45, "dim": 0.60, "mote": "d8ff8a", "drift": 0.15, "size": 0.045, "music": "calm",
		"hint": "Shutters slide open and shut"},
	{"name": "Deep Sea", "a": "5affe0", "b": "ff9ac0", "slab": "4a8a94", "fog": "04283e", "key": "b8fff4", "low": "146a8a", "glow": 0.6, "dim": 0.70, "mote": "c8fbff", "drift": 0.8, "size": 0.06, "music": "calm",
		"hint": "Down here the ball floats"},
	{"name": "Storm Peaks", "a": "8ab4ff", "b": "e8f0ff", "slab": "566078", "fog": "1c2438", "key": "dfe8ff", "low": "44527a", "glow": 0.7, "dim": 0.65, "mote": "b8ccf0", "drift": -5.0, "size": 0.02, "music": "lively",
		"hint": "Electric slabs: safe only while the current is off"},
	{"name": "Deep Space", "a": "b08aff", "b": "5ad0ff", "slab": "3a3470", "fog": "120a30", "key": "e0d4ff", "low": "6a3ac0", "glow": 0.9, "dim": 0.85, "mote": "e8dcff", "drift": 0.1, "size": 0.03, "music": "calm",
		"hint": "Portals shoot the ball through three rings"},
	{"name": "Clockwork", "a": "ffd27a", "b": "ff9a5a", "slab": "9a6a34", "fog": "10201c", "key": "ffe9c4", "low": "8a4a1c", "glow": 0.5, "dim": 0.60, "mote": "ffdc9a", "drift": 0.2, "size": 0.03, "music": "lively",
		"hint": "Some rings turn a notch on every tick"},
]

static var _noise: ImageTexture
static var _cache := {}

## One seamless grey noise picture, made once in code (four octaves).
static func noise() -> ImageTexture:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.seed = 7
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		f.frequency = 0.022
		f.fractal_octaves = 4
		var im: Image = f.get_seamless_image(128, 128, false, false, 0.25, true)
		im.generate_mipmaps()
		_noise = ImageTexture.create_from_image(im)
	return _noise

static var _soft: GradientTexture2D

## A round soft glow (the level map, trail pictures, the red light of The Abyss).
static func soft_tex() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.38))
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 64
		_soft.height = 64
	return _soft

## A material of one of the shaders below. `style` = world number, for the parts that have one shader per world.
static func mat(part: String, style: int = 0) -> ShaderMaterial:
	var key := "%s%d" % [part, style]
	if not _cache.has(key):
		var sh := Shader.new()
		var code: String = {"slab": SLAB, "pillar": PILLAR, "sky": SKY3D, "sky2d": SKY2D, "ball": BALL3D, "ball2d": BALL2D, "sprite": SPRITE, "motes": MOTES, "gem": GEM, "laser": LASER, "splat": SPLAT}[part]
		sh.code = code.replace("//COMMON", COMMON).replace("//SKY", SKY).replace("//BALL", BALL).replace("STYLE", str(style))
		_cache[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _cache[key]
	if part in ["slab", "pillar", "sky", "sky2d", "ball", "ball2d"]:
		m.set_shader_parameter("nz", noise())
	return m

## The world's colours on a material.
static func paint(m: ShaderMaterial, w: int, skull: bool) -> void:
	var d: Dictionary = WORLDS[w]
	m.set_shader_parameter("dim", float(d.dim))
	for k in ["slab", "fog", "key", "low"]:
		m.set_shader_parameter(k + "_col", Color(str(d[k])))
	m.set_shader_parameter("rim_glow", float(d.glow))
	m.set_shader_parameter("skull", 1.0 if skull else 0.0)

const COMMON := """
uniform sampler2D nz : repeat_enable, filter_linear_mipmap;
uniform float skull = 0.0;
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float N(vec2 p) { return textureLod(nz, p, 0.0).r; }
// Skull Mode: the same scene in poison purple and green.
vec3 graded(vec3 c) {
	float l = dot(c, vec3(0.35, 0.5, 0.15));
	vec3 g = mix(vec3(0.05, 0.0, 0.12), vec3(0.32, 0.06, 0.75), smoothstep(0.0, 0.35, l));
	g = mix(g, vec3(0.12, 1.0, 0.32), smoothstep(0.35, 0.9, l));
	return mix(c, g * (0.35 + l * 1.3), skull * 0.85);
}
"""

## The backdrop. p.x = 0 in the middle, in screen heights; p.y = 0 top .. 1 bottom; dp = metres gone down.
const SKY := """
uniform float depth_m = 0.0;
uniform float flash = 0.0;
uniform float dim = 1.0;      // the backdrop stays behind the slabs
#if STYLE == 7
float gear(vec2 q, float r, float teeth, float a) {
	float l = length(q);
	float an = atan(q.y, q.x) + a;
	float edge = r + r * 0.09 * smoothstep(-0.35, 0.35, sin(an * teeth));
	float g = smoothstep(edge, edge - 0.006, l);
	float spokes = smoothstep(0.30, 0.42, abs(sin(an * 2.5)));
	g *= 1.0 - smoothstep(r * 0.30, r * 0.31, l) * smoothstep(r * 0.78, r * 0.77, l) * spokes;
	return g * smoothstep(r * 0.10, r * 0.11, l);
}
#endif
vec3 sky(vec2 p, float dp, float t) {
	vec3 c = vec3(0.0);
#if STYLE == 0
	// A shaft between skyscrapers: three rows of towers sliding past at their own speed.
	c = mix(vec3(0.012, 0.014, 0.070), vec3(0.10, 0.02, 0.20), smoothstep(0.0, 1.0, p.y));
	c += vec3(0.20, 0.03, 0.22) * exp(-abs(p.x) * 5.0) * (0.35 + 0.65 * p.y);
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float k = 5.0 - f * 1.5;                      // towers per screen height, far to near
		float x = p.x * k + f * 3.7 + 20.0;
		float id = floor(x);
		float r = h1(id + f * 31.0);
		float inb = step(0.30 + 0.12 * f, r) * step(0.05, fract(x)) * step(fract(x), 0.62 + 0.36 * h1(id * 3.0 + f));
		if (inb > 0.5) {
			vec2 g = vec2(fract(x) * (9.0 - f), (p.y + dp * (0.012 + 0.014 * f)) * (34.0 - f * 9.0));
			vec2 cell = floor(g);
			float lit = step(0.72 - 0.10 * f, h2(cell + id * 7.0)) * step(0.22, fract(g.x)) * step(0.30, fract(g.y));
			lit *= 0.75 + 0.25 * sin(t * 0.7 + h2(cell) * 40.0);
			float hue = h1(id * 5.0 + f + floor(cell.y * 0.09));
			vec3 wc = hue < 0.45 ? vec3(0.03, 0.55, 0.85) : (hue < 0.8 ? vec3(0.75, 0.08, 0.60) : vec3(0.95, 0.50, 0.12));
			float haze = 0.55 - f * 0.20;
			vec3 body = mix(vec3(0.010, 0.012, 0.035), c, haze);
			float sign_ = step(0.93, h1(floor(cell.y / 7.0) + id * 13.0)) * step(fract(x), 0.22);
			c = body + wc * lit * (0.22 + 0.22 * f) + wc * sign_ * 0.55;
			c += wc * 0.30 * smoothstep(0.045, 0.0, abs(fract(x) - 0.05)) * step(0.55, r);
		}
	}
#elif STYLE == 1
	float n = N(vec2(p.x * 0.55, p.y * 0.45 + dp * 0.010));
	float n2 = N(vec2(p.x * 1.6 + 0.3, p.y * 1.3 + dp * 0.030));
	float rock = n * 0.65 + n2 * 0.35;
	c = mix(vec3(0.018, 0.006, 0.006), vec3(0.16, 0.045, 0.025), smoothstep(0.25, 0.85, rock));
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(n2 - 0.5 + (n - 0.5) * 0.4));
	c += vec3(1.0, 0.20, 0.02) * vein * (0.30 + 0.25 * sin(t * 1.3 + p.y * 9.0)) * smoothstep(0.45, 0.65, n);
	for (int i = 0; i < 2; i++) {      // lava falls
		float side = i == 0 ? -1.0 : 1.0;
		float cx = side * (0.31 + 0.02 * sin(p.y * 6.0 + dp * 0.1 + side));
		float wd = 0.030 + 0.022 * N(vec2(0.2 + side, p.y * 0.4 + dp * 0.01));
		float d = abs(p.x - cx);
		float flow = N(vec2((p.x - cx) * 3.0, p.y * 0.6 - t * 0.35 + dp * 0.02));
		vec3 hot = mix(vec3(0.85, 0.10, 0.01), vec3(1.0, 0.72, 0.16), smoothstep(0.35, 0.75, flow));
		c = mix(c, hot, smoothstep(wd, wd * 0.6, d));
		c += vec3(0.60, 0.10, 0.015) * exp(-d * 13.0);
	}
	c += vec3(0.42, 0.07, 0.01) * smoothstep(0.35, 1.1, p.y);
#elif STYLE == 2
	// Tall ice columns, each a flat facet with its own light, and a cold glow from below.
	float n = N(vec2(p.x * 0.35, p.y * 0.12 + dp * 0.006));
	c = mix(vec3(0.05, 0.22, 0.42), vec3(0.010, 0.05, 0.15), p.y);
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float x = p.x * (4.5 - f) + f * 5.3 + (n - 0.5) * 0.7;
		float id = floor(x);
		float fx = fract(x);
		float len = h1(id + f * 17.0);
		float y = fract(p.y * (0.55 - 0.08 * f) + dp * (0.010 + 0.012 * f) + len);
		float tip = smoothstep(0.0, 0.5, y) * smoothstep(1.0, 0.62, y);
		float in_ = smoothstep(tip * 0.55, tip * 0.55 - 0.03, abs(fx - 0.5));
		float face = fx < 0.42 ? 0.55 : (fx < 0.70 ? 1.0 : 0.35);
		vec3 ice = mix(vec3(0.05, 0.20, 0.42), vec3(0.42, 0.78, 1.0), face * (0.35 + 0.45 * len));
		c = mix(c, ice * (0.30 + 0.16 * f), in_ * (0.55 + 0.15 * f));
		c += vec3(0.5, 0.9, 1.0) * in_ * smoothstep(0.03, 0.0, abs(fx - 0.42)) * 0.35;
	}
	float au = N(vec2(p.x * 0.25 + t * 0.012, 0.3));
	c += vec3(0.05, 0.55, 0.40) * exp(-abs(p.y - 0.05 - au * 0.35) * 9.0) * 0.55;
#elif STYLE == 3
	float n = N(vec2(p.x * 0.6, p.y * 0.5 + dp * 0.012));
	c = mix(vec3(0.20, 0.34, 0.10), vec3(0.008, 0.05, 0.035), smoothstep(-0.1, 0.9, p.y));
	float ray = N(vec2((p.x + p.y * 0.35) * 0.55 + t * 0.004, 0.71));
	c += vec3(0.55, 0.55, 0.16) * smoothstep(0.50, 0.85, ray) * smoothstep(0.95, 0.0, p.y) * 0.65;
	for (int i = 0; i < 3; i++) {      // leaves crowding in from both sides, darker the nearer
		float f = float(i);
		float y = p.y * (1.1 + 0.25 * f) + dp * (0.014 + 0.016 * f);
		float reach = 0.46 - 0.085 * f - 0.17 * N(vec2(0.13 + f * 0.31 + step(0.0, p.x) * 0.5, y * 0.35));
		reach += 0.035 * sin(y * 24.0 + f * 2.0 + sign(p.x)) * sin(y * 9.0);
		float leaf = N(vec2(p.x * 1.9 + f, y * 1.9));
		float in_ = smoothstep(reach + 0.03, reach + 0.10, abs(p.x) + (leaf - 0.5) * 0.16);
		vec3 g = mix(vec3(0.05, 0.17, 0.05), vec3(0.008, 0.035, 0.02), f * 0.45) * (0.45 + leaf * 1.3);
		c = mix(c, g, in_);
	}
	float vx = p.x * 7.0 + 3.0 + 0.10 * sin(p.y * 5.0 + dp * 0.12);
	float vine = smoothstep(0.045, 0.02, abs(fract(vx) - 0.5)) * step(0.62, h1(floor(vx)));
	c = mix(c, vec3(0.03, 0.10, 0.03), vine * 0.8);
#elif STYLE == 4
	c = mix(vec3(0.03, 0.36, 0.44), vec3(0.002, 0.03, 0.085), smoothstep(-0.05, 1.0, p.y));
	float ray = N(vec2((p.x + p.y * 0.18) * 0.45 + t * 0.008, 0.37)) + N(vec2((p.x - p.y * 0.10) * 0.8 - t * 0.010, 0.12));
	c += vec3(0.22, 0.55, 0.55) * smoothstep(0.95, 1.45, ray) * smoothstep(0.85, -0.1, p.y) * 0.8;
	for (int i = 0; i < 2; i++) {      // reef walls
		float f = float(i);
		float y = p.y * (1.0 + 0.4 * f) + dp * (0.012 + 0.016 * f);
		float r = 0.43 - 0.09 * f - 0.20 * N(vec2(0.2 + f * 0.4 + step(0.0, p.x) * 0.45, y * 0.30)) + 0.05 * N(vec2(p.x * 2.5, y * 2.6));
		float in_ = smoothstep(r, r + 0.03, abs(p.x));
		float spot = N(vec2(p.x * 3.0 + f, y * 3.0));
		vec3 reef = mix(vec3(0.015, 0.10, 0.14), vec3(0.004, 0.035, 0.06), f);
		reef += mix(vec3(0.45, 0.07, 0.18), vec3(0.04, 0.36, 0.30), step(0.5, N(vec2(p.x + f * 0.3, y * 0.5)))) * smoothstep(0.60, 0.78, spot) * (0.55 - 0.3 * f);
		c = mix(c, reef, in_);
	}
	for (int i = 0; i < 2; i++) {      // fish crossing far off
		float f = float(i);
		vec2 q = vec2(p.x * 9.0 + t * (0.35 + 0.2 * f) * (f > 0.5 ? -1.0 : 1.0), p.y * 13.0 + dp * 0.10 + f * 4.0);
		vec2 id = floor(q);
		vec2 l = (fract(q) - 0.5) * vec2(f > 0.5 ? -1.0 : 1.0, 1.0);
		float body = smoothstep(0.02, 0.0, length(l * vec2(0.55, 1.5)) - 0.11) + smoothstep(0.03, 0.0, max(abs(l.y) - (-l.x - 0.17) * 1.1, abs(l.x + 0.24) - 0.07));
		c = mix(c, vec3(0.08, 0.40, 0.45), clamp(body, 0.0, 1.0) * step(0.80, h2(id)) * smoothstep(0.42, 0.25, abs(p.x)) * 0.7);
	}
#elif STYLE == 5
	float n = N(vec2(p.x * 0.35 + t * 0.012, p.y * 0.30 + dp * 0.007));
	float n2 = N(vec2(p.x * 0.9 - t * 0.020, p.y * 0.75 + dp * 0.018));
	float cl = n * 0.62 + n2 * 0.38;
	c = mix(vec3(0.022, 0.032, 0.075), vec3(0.24, 0.29, 0.42), smoothstep(0.32, 0.78, cl));
	c = mix(c, vec3(0.05, 0.06, 0.11), smoothstep(0.35, 1.0, p.y) * 0.65);
	float ridge = 0.40 - 0.16 * N(vec2(0.3 + step(0.0, p.x) * 0.4, p.y * 0.35 + dp * 0.010)) + 0.05 * N(vec2(0.1, p.y * 2.0 + dp * 0.06));
	float crag = smoothstep(ridge, ridge + 0.02, abs(p.x));
	c = mix(c, mix(vec3(0.03, 0.035, 0.06), vec3(0.16, 0.18, 0.25), N(vec2(p.x * 2.4, p.y * 1.1 + dp * 0.035)) * 0.8), crag * 0.9);
	c += vec3(0.35, 0.45, 0.85) * flash * (0.25 + cl);
	float bx = 0.24 * sign(sin(floor(t * 0.31) * 7.0)) + (N(vec2(0.4, p.y * 0.9 + floor(t * 0.31) * 0.37)) - 0.5) * 0.30;
	c += vec3(0.8, 0.9, 1.0) * flash * (smoothstep(0.012, 0.0, abs(p.x - bx)) * 1.4 + 0.25 * exp(-abs(p.x - bx) * 24.0));
#elif STYLE == 6
	float n = N(vec2(p.x * 0.30 + 0.1, p.y * 0.26 + dp * 0.0035));
	float n2 = N(vec2(p.x * 0.75 + 0.4, p.y * 0.70 + dp * 0.006));
	c = vec3(0.006, 0.004, 0.022);
	c += vec3(0.26, 0.05, 0.42) * smoothstep(0.42, 0.85, n * 0.6 + n2 * 0.4) * 1.3;
	c += vec3(0.02, 0.20, 0.42) * smoothstep(0.50, 0.85, n2 * 0.7 + (1.0 - n) * 0.3) * 0.9;
	for (int i = 0; i < 2; i++) {
		float f = float(i);
		vec2 q = vec2(p.x, p.y + dp * (0.003 + 0.004 * f)) * (26.0 - 11.0 * f);
		vec2 id = floor(q);
		vec2 l = fract(q) - 0.5 - (vec2(h2(id), h2(id + 9.0)) - 0.5) * 0.7;
		float s = step(0.66, h2(id + 3.0));
		float tw = 0.65 + 0.35 * sin(t * (1.0 + 2.0 * h2(id)) + h2(id) * 30.0);
		c += vec3(0.85, 0.88, 1.0) * s * tw * (0.0016 / (dot(l, l) + 0.0016)) * (0.65 + 0.5 * f);
	}
	vec2 q = p - vec2(0.27, 0.26 - fract(dp * 0.0022) * 0.5);     // a ringed planet
	float d = length(q);
	float lit = clamp(dot(normalize(vec3(q, sqrt(max(0.0, 0.0144 - d * d)))), normalize(vec3(-0.6, -0.5, 0.6))), 0.0, 1.0);
	vec3 pl = mix(vec3(0.75, 0.30, 0.20), vec3(0.95, 0.62, 0.35), N(vec2(0.1, q.y * 3.5 + q.x * 0.5))) * (0.05 + lit);
	c = mix(c, pl, smoothstep(0.121, 0.118, d));
	vec2 e = vec2(q.x * 0.94 + q.y * 0.34, (q.y * 0.94 - q.x * 0.34) * 3.6);
	float rl = length(e);
	float rg = smoothstep(0.155, 0.162, rl) * smoothstep(0.235, 0.225, rl) * (0.55 + 0.45 * sin(rl * 260.0));
	c = mix(c, vec3(0.75, 0.55, 0.65), rg * 0.6 * (1.0 - step(d, 0.119) * step(e.y, 0.0)));
#else
	c = mix(vec3(0.020, 0.055, 0.055), vec3(0.006, 0.016, 0.018), p.y);
	c += vec3(0.30, 0.15, 0.04) * exp(-length((p - vec2(0.0, 0.42)) * vec2(1.7, 1.0)) * 3.2);
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float y = p.y + dp * (0.010 + 0.012 * f);
		float row = floor(y / 0.52);
		float side = mod(row + f, 2.0) < 0.5 ? -1.0 : 1.0;
		vec2 q = vec2(p.x - side * (0.24 + 0.09 * h1(row + f * 9.0)), fract(y / 0.52) * 0.52 - 0.26);
		float r = 0.15 + 0.07 * h1(row * 3.0 + f);
		float a = side * t * (0.25 + 0.2 * h1(row + f * 5.0)) * 0.8;
		float g = gear(q, r, 18.0 - 3.0 * f, a);
		float g2 = gear(q - vec2(0.004, 0.006), r, 18.0 - 3.0 * f, a);
		vec3 brass = mix(vec3(0.045, 0.105, 0.095), vec3(0.010, 0.026, 0.026), f * 0.45);
		c = mix(c, brass * (0.8 + 0.5 * N(q * 1.5)), g);
		c += vec3(0.50, 0.30, 0.10) * clamp(g - g2, 0.0, 1.0) * (0.7 - 0.15 * f);
	}
#endif
	return graded(c * dim);
}
"""

const SKY3D := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
//COMMON
//SKY
uniform float rush = 0.0;
void fragment() {
	vec2 p = vec2((SCREEN_UV.x - 0.5) * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, SCREEN_UV.y);
	vec3 c = sky(p, depth_m, TIME);
	// Falling fast: streaks of light rush up past the pillar.
	if (rush > 0.01) {
		float x = p.x * 46.0;
		float s = step(0.86, h1(floor(x))) * smoothstep(0.5, 0.1, abs(fract(x) - 0.5));
		float y = fract(p.y * 0.7 + TIME * (2.2 + h1(floor(x) + 5.0)) + h1(floor(x) * 3.0));
		c += vec3(0.6, 0.8, 1.0) * s * smoothstep(0.0, 0.25, y) * smoothstep(0.5, 0.25, y) * rush * 0.5;
	}
	c *= 1.0 - 0.35 * dot(p - vec2(0.0, 0.5), p - vec2(0.0, 0.5)) * 1.6;
	ALBEDO = c;
}
"""

const SKY2D := """shader_type canvas_item;
//COMMON
//SKY
uniform float aspect = 0.5;
void fragment() {
	vec3 c = sky(vec2((UV.x - 0.5) * aspect, UV.y), depth_m, TIME);
	COLOR = vec4(pow(max(c, vec3(0.0)), vec3(0.4545)), 1.0);
}
"""

## Platforms: one mesh per ring. UV = (slab number + 0..1 across it, 0 at the pillar .. 1 at the rim); UV2 = (kind, part);
## COLOR.rgb = the ring's rim colour, a = a number of its own per slab. On a side UV.y runs down it, on a cut end
## the fraction of UV.x runs up it. Parts: 0 top, 1 bevel, 2 side, 3 cut end, 4 spike, 5 collar.
const SLAB := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
//COMMON
uniform vec4 slab_col : source_color;
uniform vec4 fog_col : source_color;
uniform vec4 key_col : source_color;
uniform vec4 low_col : source_color;
uniform float rim_glow = 1.0;
uniform vec3 ball_pos = vec3(0.0);
uniform vec4 ball_col : source_color = vec4(1.0);
uniform vec4 hit = vec4(0.0, 0.0, 0.0, 9.0);
uniform float cam_y = 0.0;
uniform float zap = 0.0;
uniform float door = 0.0;
uniform float burst = 0.0;
varying vec3 wp;
varying vec3 wn;
varying flat float kind;
varying flat float part;
void vertex() {
	kind = UV2.x;
	part = UV2.y;
	float seg = floor(UV.x + 0.0001);
	float mid = (seg + 0.5) * 0.5235988;
	vec3 dir = vec3(sin(mid), 0.0, cos(mid));
	if (kind > 6.5 && kind < 7.5 && part < 3.5) {      // a shutter slides back into the pillar
		float r = length(VERTEX.xz);
		VERTEX.xz *= mix(r, 1.02 + (r - 1.0) * 0.07, door) / max(r, 0.01);
	}
	if (burst > 0.0 && part > 4.5) VERTEX.xz *= 0.85;  // the collar slips into the pillar
	else if (burst > 0.0) {                            // the ring flies apart, slab by slab
		float own = COLOR.a;
		vec3 c = dir * 1.85 + vec3(0.0, 0.16, 0.0);
		vec3 v = VERTEX - c;
		float a = burst * (3.0 + 5.0 * own);
		vec3 ax = normalize(vec3(cos(mid), own - 0.5, -sin(mid)));
		v = v * cos(a) + cross(ax, v) * sin(a) + ax * dot(ax, v) * (1.0 - cos(a));
		// Pieces between the camera and the ball are gone at once: they must not hide it.
		float front = smoothstep(0.1, 0.8, (MODEL_MATRIX * vec4(dir, 0.0)).z);
		v *= 1.0 - smoothstep(0.0, mix(0.95, 0.30, front), burst);
		VERTEX = c + v + dir * burst * (2.2 + 2.4 * own) + vec3(0.0, burst * (3.2 + 2.0 * own) - burst * burst * 6.0, 0.0);
		NORMAL = NORMAL * cos(a) + cross(ax, NORMAL) * sin(a) + ax * dot(ax, NORMAL) * (1.0 - cos(a));
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 n = normalize(wn);
	vec2 uv = vec2(fract(UV.x), UV.y);
	float own = COLOR.a;
	// Skull Mode: rims purple, traps poison green; slabs that do something keep their own colours.
	bool own_col = kind > 0.5;
	vec3 rim = mix(COLOR.rgb, vec3(0.42, 0.22, 1.0), skull);
	float arc = min(uv.x, 1.0 - uv.x) * (1.0 + 1.7 * uv.y) * 0.5236;    // metres to the slab's own seam
	float edge = (1.0 - uv.y) * 1.7;                                      // metres to the rim
	bool top = part < 0.5;
	vec2 g = vec2(UV.x * 0.5236 * 1.9, UV.y * 1.7);                       // flat metres on the top
	vec3 alb = slab_col.rgb;
	vec3 emi = vec3(0.0);
	float shine = 0.35;
	float spec = 40.0;
#if STYLE == 0
	// Smoked glass over a lit circuit board.
	vec2 q = g * 4.0;
	vec2 ce = floor(q);
	vec2 fr = abs(fract(q) - 0.5);
	float r = h2(ce + own * 9.0);
	float line = r < 0.5 ? fr.x : fr.y;
	float tr = smoothstep(0.07, 0.03, line) * step(0.35, fract(r * 7.0));
	float dot_ = smoothstep(0.16, 0.10, length(fr)) * step(0.80, h2(ce + 4.0));
	float run = smoothstep(0.90, 1.0, sin((r < 0.5 ? q.y : q.x) * 1.4 - TIME * 3.0 + r * 40.0));
	alb *= 0.55 + 0.5 * uv.y;
	if (top) emi += rim * (tr * (0.10 + 0.75 * run) + dot_ * 0.45) * 0.55;
	emi += rim * 0.10 * smoothstep(0.55, 0.0, edge);
	shine = 0.9; spec = 90.0;
#elif STYLE == 1
	float a = N(g * 0.23 + own);
	float b = N(g * 0.75 + own * 3.0);
	alb *= 0.45 + a * 0.8 + (b - 0.5) * 0.7;
	float cr = smoothstep(0.055, 0.0, abs(a - 0.5 + (b - 0.5) * 0.35));
	emi += mix(vec3(0.9, 0.10, 0.01), vec3(1.0, 0.55, 0.10), cr) * cr * (0.55 + 0.35 * sin(TIME * 1.6 + own * 20.0));
	shine = 0.15; spec = 14.0;
#elif STYLE == 2
	float a = N(g * 0.30 + own);
	float cr = smoothstep(0.030, 0.0, abs(N(g * 0.55 + own * 2.0) - 0.5));
	alb = mix(alb * 0.55, alb * 1.25, a) + vec3(0.35) * cr;
	alb = mix(alb, vec3(0.80, 0.90, 1.0), smoothstep(0.42, 0.10, edge + (a - 0.5) * 0.45) * (top ? 0.85 : 0.0));   // snow on the rim
	emi += vec3(0.02, 0.10, 0.18) * (1.0 - a);
	shine = 1.0; spec = 60.0;
#elif STYLE == 3
	vec2 q = vec2(UV.x * 3.0, uv.y * 3.0 + 0.08);
	q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
	vec2 f = abs(fract(q) - 0.5);
	float joint = smoothstep(0.44, 0.49, max(f.x, f.y));
	float a = N(g * 0.4 + h2(floor(q)));
	float b = N(g * 1.1);
	alb *= 0.55 + 0.35 * h2(floor(q) + own) + (b - 0.5) * 0.7;
	alb = mix(alb, alb * 0.25, joint);
	float moss = smoothstep(0.50, 0.68, N(g * 0.35 + own * 5.0) + joint * 0.12 + 0.12 * uv.y);
	alb = mix(alb, vec3(0.075, 0.20, 0.035) * (0.6 + b), moss * (part < 1.5 ? 1.0 : 0.7));
	shine = 0.08; spec = 12.0;
#elif STYLE == 4
	// A scallop shell: ribs fanning out, bands of growth.
	float rib = 0.5 + 0.5 * cos(uv.x * 6.28318 * 4.0);
	float band = 0.5 + 0.5 * sin(uv.y * 26.0 + rib * 1.2 + N(g * 0.3) * 6.0);
	alb = mix(alb, mix(vec3(0.62, 0.22, 0.28), vec3(0.70, 0.55, 0.42), band), 0.45 + 0.25 * own);
	alb *= 0.55 + 0.55 * rib;
	float ca = N(g * 0.35 + vec2(TIME * 0.03, 0.0)) + N(g * 0.35 - vec2(0.02 * TIME, TIME * 0.025) + 0.4);
	if (part < 1.5) emi += vec3(0.12, 0.42, 0.40) * smoothstep(0.10, 0.0, abs(ca - 1.0)) * 0.7;    // light through the waves
	shine = 0.6; spec = 30.0;
#elif STYLE == 5
	// Riveted steel plate with a grid tread, wet.
	vec2 q = g * 6.0;
	float tread = smoothstep(0.10, 0.05, abs(fract(q.x + q.y) - 0.5)) * step(0.5, fract((q.x - q.y) * 0.5)) + smoothstep(0.10, 0.05, abs(fract(q.x - q.y) - 0.5)) * step(0.5, fract((q.x + q.y) * 0.5));
	float a = N(g * 0.5 + own);
	alb *= 0.6 + 0.5 * a + tread * 0.45 * (top ? 1.0 : 0.0);
	alb = mix(alb, vec3(0.20, 0.08, 0.04), smoothstep(0.62, 0.80, N(g * 0.6 + own * 4.0)) * 0.55);
	shine = 0.9; spec = 34.0;
#elif STYLE == 6
	// Cut crystal: flat facets, light inside.
	vec2 q = g * 1.7 + own * 3.0;
	vec2 ce = floor(q);
	vec2 fr = fract(q);
	float d1 = step(fr.x, fr.y);
	float fa = h2(ce + d1 * 17.0);
	alb *= 0.45 + 1.1 * fa;
	n = normalize(n + vec3(fa - 0.5, 0.0, h2(ce + 5.0 + d1) - 0.5) * 0.55);
	emi += mix(rim, vec3(0.75, 0.70, 1.0), fa) * smoothstep(0.06, 0.0, min(abs(fr.x - fr.y), min(fr.x, fr.y))) * 0.20;
	emi += rim * 0.10 * (0.5 + 0.5 * sin(TIME * 0.8 + fa * 20.0));
	shine = 1.0; spec = 50.0;
#else
	// Brushed brass plate, screws in the corners, a toothed inlay.
	float a = N(vec2(UV.y * 3.5, UV.x * 0.08 + own));
	alb *= 0.60 + 0.55 * a;
	float ring_ = smoothstep(0.03, 0.0, abs(uv.y - 0.50 - 0.045 * sign(sin(uv.x * 6.28318 * 6.0))));
	alb = mix(alb, alb * 0.30, ring_ * (top ? 0.9 : 0.0));
	vec2 sc = vec2(arc - 0.13, abs(uv.y - 0.82) * 1.7);
	float sd = length(sc);
	alb = mix(alb, vec3(0.50, 0.33, 0.14) * (0.6 + 0.6 * step(0.012, abs(sc.x - sc.y))), smoothstep(0.065, 0.055, sd) * (top ? 1.0 : 0.0));
	shine = 0.9; spec = 26.0;
#endif
	float seam = smoothstep(0.030, 0.012, arc);
	if (part < 2.5) alb *= 1.0 - 0.6 * seam;

	// Slabs that do something, the same in every world.
	if (part < 3.5) {
		if (kind > 0.5 && kind < 2.5 && part < 5.0) {                       // trap: red hot, hazard stripes at the rim
			float st = step(0.5, fract(UV.x * 5.0 + uv.y * 1.2));
			alb = mix(vec3(0.10, 0.012, 0.010), vec3(0.20, 0.03, 0.015), N(g * 0.8 + own));
			emi = vec3(1.0, 0.09, 0.02) * (0.16 + 0.10 * sin(TIME * 3.0 + own * 9.0)) * (0.4 + uv.y);
			if (part > 0.5 && part < 2.5) emi = mix(vec3(0.03, 0.004, 0.0), vec3(1.0, 0.17, 0.02), st) * 0.9;
			rim = vec3(1.0, 0.12, 0.02);
			alb = mix(alb, alb.grb * vec3(0.4, 1.0, 1.5), skull);
			emi = mix(emi, emi.grb * vec3(0.8, 1.0, 1.0) + vec3(0.0, 0.0, 0.05), skull);
			rim = mix(rim, vec3(0.05, 1.0, 0.16), skull);
		} else if (kind > 2.5 && kind < 3.5) {                                // the goal: gold with a sweep of light
			float a = N(vec2(uv.y * 3.0, UV.x * 0.10));
			alb = vec3(0.95, 0.55, 0.09) * (0.55 + 0.6 * a);
			float ray = 0.5 + 0.5 * cos(UV.x * 6.28318);
			alb = mix(alb, vec3(1.0, 0.80, 0.30), ray * 0.4);
			emi = vec3(1.0, 0.62, 0.12) * (0.10 + 0.55 * pow(max(0.0, sin(UV.x * 1.0472 - TIME * 1.8)), 18.0));
			rim = vec3(1.0, 0.70, 0.18);
			shine = 1.0; spec = 24.0;
		} else if (kind > 3.5 && kind < 4.5) {                                // cracked: it breaks after one bounce
			vec2 q = g * 0.62 + own * 7.0;
			float c1 = abs(N(q) - 0.5);
			float c2 = abs(N(q * 1.9 + 0.3) - 0.5);
			float crk = max(smoothstep(0.030, 0.008, c1), smoothstep(0.030, 0.006, c2) * 0.8);
			alb = mix(alb * 0.8 + vec3(0.20, 0.17, 0.13), vec3(0.004), crk);
			emi *= 0.3;
			rim = mix(rim, vec3(0.9, 0.85, 0.75), 0.7) * (0.35 + 0.65 * step(0.35, N(vec2(UV.x * 0.7, own))));
		} else if (kind > 4.5 && kind < 5.5) {                                // spring: rings running outwards
			vec2 q = vec2((uv.x - 0.5) * 0.97, (uv.y - 0.5) * 1.7);
			float d = length(q);
			float w = smoothstep(0.35, 0.75, sin(d * 26.0 - TIME * 7.0));
			alb = mix(alb * 0.4, vec3(0.04, 0.30, 0.08), 0.8);
			emi = vec3(0.12, 1.0, 0.25) * w * smoothstep(0.48, 0.30, d) * 0.9;
			rim = vec3(0.12, 1.0, 0.25);
		} else if (kind > 5.5 && kind < 6.5) {                                // electric
			alb = vec3(0.055, 0.065, 0.11);
			float bolt = 0.0;
			for (int i = 0; i < 3; i++) {
				float f = float(i);
				float yy = 0.22 + 0.28 * f + (N(vec2(uv.x * 0.45 + f * 0.3, floor(TIME * 14.0) * 0.137 + own)) - 0.5) * 0.55;
				bolt += smoothstep(0.045, 0.0, abs(uv.y - yy));
			}
			float coil = smoothstep(0.35, 0.5, abs(fract(uv.y * 5.0) - 0.5));
			alb = mix(alb, vec3(0.42, 0.20, 0.06), coil * 0.7);
			emi = vec3(0.55, 0.75, 1.0) * (bolt * smoothstep(0.7, 1.0, zap) * 1.6 + zap * 0.22 * (0.5 + 0.5 * sin(TIME * 40.0)));
			rim = mix(vec3(0.10, 0.13, 0.22), vec3(0.75, 0.88, 1.0) * 1.3, zap);
		} else if (kind > 6.5 && kind < 7.5) {                                // shutter
			float l = step(0.5, fract(uv.y * 6.0));
			alb = mix(vec3(0.30, 0.32, 0.36), vec3(0.13, 0.14, 0.17), l) * (0.8 + 0.4 * N(g));
			emi = vec3(0.10, 0.9, 1.0) * smoothstep(0.05, 0.0, abs(uv.x - 0.5)) * 0.5;
			rim = vec3(0.10, 0.9, 1.0);
		} else if (kind > 7.5) {                                              // portal
			vec2 q = vec2((uv.x - 0.5) * 0.97, (uv.y - 0.5) * 1.7);
			float d = length(q);
			float sw = 0.5 + 0.5 * sin(atan(q.y, q.x) * 3.0 + d * 24.0 - TIME * 6.0);
			alb = vec3(0.01, 0.005, 0.03);
			emi = mix(vec3(0.10, 0.25, 1.0), vec3(0.80, 0.25, 1.0), sw) * smoothstep(0.50, 0.10, d) * (0.35 + 0.9 * sw);
			rim = vec3(0.55, 0.35, 1.0);
		}
	}
	vec3 L = normalize(vec3(-0.45, 0.80, 0.55));
	vec3 light = mix(low_col.rgb, key_col.rgb, n.y * 0.5 + 0.5) * 0.42 + key_col.rgb * max(dot(n, L), 0.0) * 0.85;
	if (part > 3.5 && part < 4.5) {                                           // spikes: dark foot, hot tip
		alb = mix(vec3(0.09, 0.02, 0.02), vec3(0.85, 0.12, 0.04), uv.y);
		if (kind > 5.5) alb = vec3(0.4);
		emi = vec3(1.0, 0.20, 0.03) * pow(uv.y, 2.0) * 1.5;
		alb = mix(alb, alb.grb, skull);
		emi = mix(emi, emi.grb, skull);
		shine = 0.8; spec = 20.0;
	} else if (part > 4.5) {                                                  // the collar round the pillar
		alb = slab_col.rgb * 0.6;
		emi = rim * smoothstep(0.30, 0.0, abs(UV.y - 0.5)) * rim_glow * 0.75;
	}
	// Darker towards the pillar and on the cut ends; the ball's own light and shadow.
	if (top) light *= 0.45 + 0.55 * smoothstep(0.0, 0.45, uv.y);
	vec3 bd = ball_pos - wp;
	float dist = length(bd);
	light += ball_col.rgb * (1.5 / (1.0 + dist * dist * 1.8)) * clamp(dot(n, bd / max(dist, 0.01)) * 0.7 + 0.3, 0.0, 1.0);
	float dx = length(bd.xz);
	float hgt = bd.y;
	if (part < 3.5 && hgt > 0.0 && hgt < 3.5) light *= 1.0 - 0.75 * smoothstep(0.30 + hgt * 0.06, 0.10, dx) * (1.0 - hgt / 3.5);
	vec3 col = alb * light;
	vec3 H = normalize(L + V);
	float fres = pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 3.0);
	col += key_col.rgb * (pow(max(dot(n, H), 0.0), spec) * shine * 0.8 + fres * shine * 0.30);
	col += emi;
	// The rim: a tube of light along the top edge and down the cut ends.
	float r_ = 0.0;
	if (part > 0.5 && part < 1.5) r_ = 1.0;
	else if (top) r_ = 0.75 * exp(-edge * 9.0) + 0.20 * exp(-edge * 2.6);
	else if (part < 2.5) r_ = 0.14 + 0.55 * smoothstep(0.16, 0.02, uv.y);
	else if (part < 3.5) r_ = 0.10 + 1.0 * smoothstep(0.80, 0.96, uv.x);
	if (part < 3.5) {
		float k = kind > 0.5 ? max(rim_glow, 0.8) : rim_glow;
		col += rim * r_ * k * 1.25;
		if (part > 0.5 && part < 1.5) col += vec3(0.35) * k;
	}
	float wave = exp(-pow((length(wp - hit.xyz) - hit.w * 6.5) * 4.0, 2.0)) * max(0.0, 1.0 - hit.w * 2.2);
	col += ball_col.rgb * wave * 0.8;
	// Far rings sink into the haze; rings the camera has left behind fade too.
	float far_ = clamp((cam_y - wp.y - 2.5) / 20.0, 0.0, 1.0);
	col = mix(col, fog_col.rgb * 0.75, 1.0 - pow(1.0 - far_, 1.7));
	ALBEDO = own_col ? col : graded(col);
}
"""

## The pillar. UV.x = 0..1 round it, UV.y becomes metres down.
const PILLAR := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
//COMMON
uniform vec4 slab_col : source_color;
uniform vec4 fog_col : source_color;
uniform vec4 key_col : source_color;
uniform vec4 low_col : source_color;
uniform vec4 rim_a : source_color;
uniform vec4 rim_b : source_color;
uniform float rim_glow = 1.0;
uniform vec3 ball_pos = vec3(0.0);
uniform vec4 ball_col : source_color = vec4(1.0);
uniform float cam_y = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	UV.y = -wp.y;                            // the cylinder travels with the camera, its picture stays put
}
void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 n = normalize(wn);
	vec2 g = vec2(UV.x * 6.0, UV.y);        // whole repeats round the pillar
	vec3 alb = slab_col.rgb;
	vec3 emi = vec3(0.0);
	float shine = 0.4;
	// The screw thread that carries the rings.
	float th = abs(fract(UV.x + UV.y * 0.0365 * 3.0 + 0.5) - 0.5) * 6.28;
	float thread = smoothstep(0.11, 0.08, th);
	vec3 rim = mix(rim_a.rgb, rim_b.rgb, 0.5 + 0.5 * sin(UV.y * 0.6));
#if STYLE == 0
	vec2 q = g * vec2(3.0, 2.2);
	vec2 ce = floor(q);
	vec2 fr = abs(fract(q) - 0.5);
	float r = h2(vec2(mod(ce.x, 18.0), ce.y));
	float line = r < 0.55 ? fr.x : fr.y;
	float tr = smoothstep(0.08, 0.04, line) * step(0.25, fract(r * 9.0));
	float node = smoothstep(0.20, 0.13, length(fr)) * step(0.72, fract(r * 23.0));
	float run = smoothstep(0.80, 1.0, sin((r < 0.55 ? q.y : q.x) * 1.1 + TIME * 2.6 + r * 30.0));
	alb *= 0.35 + 0.25 * step(0.06, max(fract(g.x), 0.0)) + 0.2 * step(0.5, fract(r * 5.0));
	emi += rim * (tr * (0.10 + 0.9 * run) + node * 0.6) * 0.7;
	shine = 0.8;
#elif STYLE == 1
	float a = N(g * vec2(1.0 / 3.0, 0.22));
	float b = N(g * vec2(1.0, 0.7));
	alb *= 0.35 + a * 0.7 + (b - 0.5) * 0.6;
	float cr = smoothstep(0.05, 0.0, abs(a - 0.5 + (b - 0.5) * 0.25));
	emi += mix(vec3(0.8, 0.08, 0.01), vec3(1.0, 0.55, 0.12), cr) * cr * (0.7 + 0.3 * sin(TIME * 1.4 + UV.y));
	shine = 0.12;
#elif STYLE == 2
	float fx = fract(g.x * 2.0);
	float id = floor(g.x * 2.0);
	float a = N(vec2(id * 0.083, UV.y * 0.10));
	alb *= (fx < 0.45 ? 1.15 : 0.62) * (0.45 + 0.8 * a);
	emi += vec3(0.45, 0.85, 1.0) * smoothstep(0.05, 0.0, abs(fx - 0.45)) * 0.35;
	emi += vec3(0.02, 0.16, 0.30) * N(g * vec2(1.0 / 3.0, 0.3));
	shine = 1.0;
#elif STYLE == 3
	vec2 q = vec2(g.x * 2.0, UV.y * 1.25);
	q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
	vec2 f = abs(fract(q) - 0.5);
	float joint = smoothstep(0.45, 0.49, max(f.x, f.y));
	float b = N(g * vec2(1.0, 0.9));
	alb *= 0.40 + 0.3 * h2(vec2(mod(floor(q.x), 12.0), floor(q.y))) + (b - 0.5) * 0.6;
	vec2 gl = fract(q) - 0.5;                 // carved signs, some of them lit
	float hs = h2(vec2(mod(floor(q.x), 12.0), floor(q.y)) + 3.0);
	float sg = hs < 0.33 ? abs(length(gl) - 0.24) : (hs < 0.66 ? abs(max(abs(gl.x), abs(gl.y)) - 0.22) : abs(abs(gl.x) - 0.5 * (gl.y + 0.28)));
	sg = smoothstep(0.045, 0.02, sg) * step(max(f.x, f.y), 0.34);
	alb = mix(alb, alb * 0.3, max(joint, sg * 0.8));
	emi += vec3(1.0, 0.62, 0.12) * sg * step(0.72, fract(hs * 17.0)) * (0.55 + 0.35 * sin(TIME * 1.5 + hs * 30.0));
	alb = mix(alb, vec3(0.06, 0.17, 0.03) * (0.6 + b), smoothstep(0.55, 0.70, N(g * vec2(1.0 / 3.0, 0.25)) + joint * 0.1));
	shine = 0.06;
#elif STYLE == 4
	float a = N(g * vec2(1.0 / 3.0, 0.25));
	float b = N(g * vec2(1.0, 0.8));
	alb = mix(vec3(0.035, 0.16, 0.20), vec3(0.42, 0.12, 0.18), smoothstep(0.45, 0.62, a)) * (0.5 + b);
	vec2 q = g * vec2(3.0, 2.6);
	vec2 id = vec2(mod(floor(q.x), 18.0), floor(q.y));
	float d = length(fract(q) - 0.5 - (h2(id) - 0.5) * 0.4);
	float ba = step(0.62, h2(id + 7.0));
	alb = mix(alb, vec3(0.55, 0.50, 0.42) * smoothstep(0.02, 0.24, d), ba * smoothstep(0.26, 0.23, d));
	float ca = N(g * 0.3 + vec2(0.0, TIME * 0.03)) + N(g * 0.3 - vec2(0.0, TIME * 0.025) + 0.4);
	emi += vec3(0.08, 0.36, 0.34) * smoothstep(0.10, 0.0, abs(ca - 1.0)) * 0.7;
	shine = 0.35;
#elif STYLE == 5
	float ri = fract(UV.y * 0.42);
	float a = N(g * vec2(1.0 / 3.0, 0.12));
	alb *= 0.40 + 0.5 * a;
	float coil = 0.5 + 0.5 * cos(UV.y * 32.0);
	float inc = step(ri, 0.45);
	alb = mix(alb, vec3(0.50, 0.22, 0.07) * (0.25 + coil), inc);
	vec2 rv = vec2(fract(g.x * 2.0) - 0.5, (ri - 0.72) * 2.4);
	alb = mix(alb, vec3(0.35, 0.38, 0.46), smoothstep(0.11, 0.08, length(rv)));
	float arcs = smoothstep(0.03, 0.0, abs(fract(g.x / 6.0 * 2.0) - 0.5 - (N(vec2(UV.y * 0.6, floor(TIME * 12.0) * 0.137)) - 0.5) * 0.35));
	emi += vec3(0.45, 0.65, 1.0) * arcs * inc * step(0.55, h1(floor(TIME * 5.0) + floor(UV.y * 0.42))) * 1.3;
	shine = 0.8;
#elif STYLE == 6
	vec2 q = vec2(g.x * 1.5, UV.y * 0.7);
	q.y += step(1.0, mod(floor(q.x), 2.0)) * 0.5;
	vec2 fr = fract(q);
	float d1 = step(fr.x, fr.y);
	float fa = h2(vec2(mod(floor(q.x), 9.0), floor(q.y)) + d1 * 11.0);
	alb *= 0.25 + 0.9 * fa;
	emi += mix(rim_a.rgb, rim_b.rgb, fa) * (0.10 + 0.16 * sin(TIME * 0.9 + fa * 25.0) * fa);
	emi += vec3(0.6, 0.55, 1.0) * smoothstep(0.04, 0.0, min(abs(fr.x - fr.y), min(fr.x, fr.y))) * 0.35;
	vec2 sq = g * vec2(4.0, 3.0);
	vec2 sid = vec2(mod(floor(sq.x), 24.0), floor(sq.y));
	emi += vec3(1.0) * smoothstep(0.09, 0.0, length(fract(sq) - 0.5)) * step(0.88, h2(sid)) * (0.5 + 0.5 * sin(TIME * 2.0 + h2(sid) * 30.0));
	shine = 1.0;
#else
	float a = N(vec2(UV.y * 0.9, UV.x * 1.0));
	alb *= 0.40 + 0.55 * a;
	vec2 q = vec2(g.x, UV.y * 0.955);                 // clock faces and cog wheels let into the brass
	vec2 id = vec2(mod(floor(q.x), 6.0), floor(q.y));
	vec2 l = (fract(q) - 0.5);
	float r = length(l);
	float an = atan(l.y, l.x);
	float ty = h2(id);
	if (ty < 0.35) {
		float face = smoothstep(0.36, 0.35, r);
		vec3 fc = vec3(0.70, 0.58, 0.38) * (0.9 - 0.5 * r);
		fc = mix(fc, vec3(0.05, 0.03, 0.02), smoothstep(0.27, 0.28, r) * smoothstep(0.33, 0.32, r) * step(0.80, abs(cos(an * 6.0))));
		float ha = floor(TIME / 1.6) * 0.5236 + ty * 9.0;
		vec2 hd = vec2(sin(ha), -cos(ha));
		float hand = smoothstep(0.022, 0.012, abs(dot(l, vec2(hd.y, -hd.x)))) * step(0.0, dot(l, hd)) * step(r, 0.25);
		fc = mix(fc, vec3(0.35, 0.02, 0.01), hand);
		alb = mix(alb, fc, face);
		alb = mix(alb, vec3(0.80, 0.50, 0.18), smoothstep(0.34, 0.35, r) * smoothstep(0.41, 0.40, r));
	} else if (ty < 0.70) {
		float e = 0.33 + 0.045 * smoothstep(-0.3, 0.3, sin((an + TIME * (ty < 0.5 ? 0.6 : -0.6)) * 12.0));
		float gr = smoothstep(e, e - 0.02, r) * smoothstep(0.08, 0.10, r);
		alb = mix(alb * 0.45, vec3(0.62, 0.34, 0.11) * (0.6 + 0.7 * a), gr);
	}
	shine = 0.7;
#endif
	vec3 L = normalize(vec3(-0.45, 0.80, 0.55));
	vec3 light = mix(low_col.rgb, key_col.rgb, n.y * 0.5 + 0.5) * 0.35 + key_col.rgb * max(dot(n, normalize(vec3(-0.6, 0.35, 0.7))), 0.0) * 0.75;
	vec3 bd = ball_pos - wp;
	float dist = length(bd);
	light += ball_col.rgb * (1.3 / (1.0 + dist * dist * 1.6)) * clamp(dot(n, bd / max(dist, 0.01)), 0.0, 1.0);
	// Each ring shades the pillar just under it.
	float under_ = fract(UV.y / 2.4);
	light *= 0.45 + 0.55 * smoothstep(0.10, 0.45, under_);
	alb = mix(alb, slab_col.rgb * 0.9, thread * 0.5);
	vec3 col = alb * light + emi;
	col += rim * thread * smoothstep(0.075, 0.03, th) * rim_glow * 0.9;
	float fres = pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 3.0);
	col += key_col.rgb * pow(max(dot(n, normalize(L + V)), 0.0), 30.0) * shine * 0.5 + low_col.rgb * fres * (0.35 + shine * 0.6);
	float far_ = clamp((cam_y - wp.y - 2.5) / 20.0, 0.0, 1.0);
	col = mix(col, fog_col.rgb * 0.75, 1.0 - pow(1.0 - far_, 1.7));
	ALBEDO = graded(col);
}
"""

## The balls' patterns, shared by the 3D ball and the flat one (the Shop's pictures). n = a point on the ball (length 1).
const BALL := """
uniform vec4 col_a : source_color = vec4(1.0);
uniform vec4 col_b : source_color = vec4(1.0, 0.36, 0.24, 1.0);
uniform int pat = 0;
uniform float fire = 0.0;
// rgb = colour, a = how much it shines by itself
vec4 pattern(vec3 n, float t) {
	vec3 a = col_a.rgb, b = col_b.rgb;
	float lon = atan(n.x, n.z);
	if (pat == 0) return vec4(mix(a, b, smoothstep(0.17, 0.14, abs(n.y))), 0.0);
	if (pat == 1) {                                   // basketball seams
		float s = min(min(abs(n.x), abs(n.y)), abs(length(n.yz - vec2(0.0, 0.0)) - 0.72));
		return vec4(mix(b, a * (0.82 + 0.3 * N(vec2(lon, n.y) * 2.0)), smoothstep(0.025, 0.05, s)), 0.0);
	}
	if (pat == 2) {                                   // waves
		float w = sin(n.y * 9.0 + sin(lon * 3.0) * 1.1 + t * 0.8);
		return vec4(mix(a, b, smoothstep(0.35, 0.60, w)), 0.0);
	}
	if (pat == 3) {                                   // citrus slices
		float s = abs(fract(lon / 6.28318 * 8.0) - 0.5) * 2.0 * length(n.xz);
		return vec4(mix(b, a, smoothstep(0.05, 0.16, s) * smoothstep(0.99, 0.94, abs(n.y))), 0.0);
	}
	if (pat == 4) {                                   // dots
		vec2 q = vec2(lon / 6.28318 * 8.0, (n.y * 0.5 + 0.5) * 5.0);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		return vec4(mix(b, a, smoothstep(0.24, 0.30, length((fract(q) - 0.5) * vec2(length(n.xz) * 1.1 + 0.1, 1.0)))), 0.0);
	}
	if (pat == 5) {                                   // lava cracks
		float v = N(n.xy * 0.45 + 0.2) * 0.6 + N(n.zy * 0.7 + 0.5) * 0.4;
		float c = smoothstep(0.050, 0.0, abs(v - 0.5));
		return vec4(mix(a, mix(b, vec3(1.0, 0.8, 0.3), c), c), c);
	}
	if (pat == 6) {                                   // galaxy
		float v = N(n.xy * 0.4 + t * 0.01) * 0.5 + N(n.zy * 0.5) * 0.5;
		vec2 q = vec2(lon * 2.5, n.y * 5.0);
		float s = smoothstep(0.16, 0.0, length(fract(q) - 0.5)) * step(0.68, h2(floor(q)));
		return vec4(mix(a, vec3(0.55, 0.12, 0.55), smoothstep(0.45, 0.70, v)) + b * s, 0.35 + s);
	}
	if (pat == 7) return vec4(mix(a, b, 0.5 + 0.5 * sin(n.y * 30.0)) , 0.12);     // turned gold
	if (pat == 8) {                                   // beach ball
		float s = floor(fract(lon / 6.28318 + 0.5) * 6.0);
		vec3 c = mod(s, 2.0) < 0.5 ? vec3(0.95) : (s < 2.0 ? a : (s < 4.0 ? b : vec3(1.0, 0.65, 0.04)));
		return vec4(mix(c, vec3(0.95), smoothstep(0.93, 0.95, abs(n.y))), 0.0);
	}
	if (pat == 9) {                                   // eyeball
		float d = acos(clamp(dot(n, normalize(vec3(0.15, 0.25, 1.0))), -1.0, 1.0));
		vec3 c = mix(b, a, smoothstep(0.62, 0.66, d));
		c = mix(c, b * 0.45, smoothstep(0.03, 0.0, abs(d - 0.62)));
		c = mix(vec3(0.004), c, smoothstep(0.28, 0.31, d));
		c = mix(c, vec3(0.7, 0.05, 0.04), smoothstep(0.03, 0.0, abs(N(n.xy * 0.6) - 0.5)) * smoothstep(0.9, 1.6, d) * 0.7);
		return vec4(c, 0.0);
	}
	if (pat == 10) {                                  // chequered
		float s = step(0.5, fract(lon / 6.28318 * 4.0)) + step(0.5, fract((n.y * 0.5 + 0.5) * 2.5));
		return vec4(mod(s, 2.0) < 0.5 ? a : b, 0.0);
	}
	if (pat == 11) {                                  // gas planet
		float v = N(vec2(lon / 6.28318, n.y * 0.6)) ;
		return vec4(mix(a, b, smoothstep(0.25, 0.75, 0.5 + 0.5 * sin(n.y * 11.0 + v * 4.0))) * (0.85 + 0.3 * v), 0.0);
	}
	if (pat == 12) {                                  // mirror ball
		vec2 q = vec2(lon / 6.28318 * 14.0, asin(clamp(n.y, -1.0, 1.0)) / 3.14159 * 8.0);
		vec2 f = abs(fract(q) - 0.5);
		float g = h2(floor(q));
		float tw = pow(max(0.0, sin(g * 40.0 + t * 3.0)), 6.0);
		vec3 c = mix(a * (0.35 + 0.65 * g), b, step(0.72, fract(g * 13.0)));
		return vec4(mix(c + tw * 0.8, vec3(0.02), smoothstep(0.42, 0.47, max(f.x, f.y))), tw * 0.8);
	}
	if (pat == 13) {                                  // watermelon
		float s = sin(lon * 7.0 + (N(vec2(lon / 6.28318 * 2.0, n.y * 0.7)) - 0.5) * 5.0);
		return vec4(mix(a, b, smoothstep(0.0, 0.35, s)) * (0.85 + 0.25 * N(n.xy)), 0.0);
	}
	if (pat == 14) {                                  // plasma
		float v = N(n.xy * 0.35 + vec2(t * 0.05, 0.0)) + N(n.zy * 0.35 - vec2(0.0, t * 0.04));
		float c = smoothstep(0.14, 0.0, abs(v - 1.0));
		return vec4(mix(a, b, c) + vec3(0.6) * pow(c, 4.0), 0.4 + 0.6 * c);
	}
	// 15: a skull (Skull Mode)
	vec2 q = n.xy * vec2(1.0, 1.0);
	float eye = min(length((q - vec2(-0.32, 0.12)) * vec2(1.0, 0.85)), length((q - vec2(0.32, 0.12)) * vec2(1.0, 0.85)));
	float nose = length((q - vec2(0.0, -0.18)) * vec2(1.5, 0.9));
	float teeth = step(abs(q.y + 0.50), 0.11) * step(abs(q.x), 0.36) * step(0.72, fract(q.x * 5.0 + 0.5));
	float dark = max(max(smoothstep(0.23, 0.20, eye), smoothstep(0.11, 0.09, nose)), teeth) * step(0.0, n.z);
	return vec4(mix(a, vec3(0.01, 0.0, 0.03), dark) + b * smoothstep(0.10, 0.0, eye) * step(0.0, n.z), 0.25);
}
vec3 lit_ball(vec3 n, vec3 view_n, vec3 key, vec3 low, float t) {
	vec4 p = pattern(n, t);
	vec3 L = normalize(vec3(-0.45, 0.70, 0.60));
	float d = max(dot(view_n, L), 0.0);
	vec3 light = mix(low, key, view_n.y * 0.5 + 0.5) * 0.55 + key * d * 0.75;
	vec3 c = p.rgb * mix(light, vec3(1.15), p.a);
	c += vec3(1.0) * pow(max(dot(view_n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 60.0) * 0.9;
	float f = pow(1.0 - max(view_n.z, 0.0), 2.5);
	c += (mix(key, low, 0.4) * 0.35 + p.rgb * 0.45) * f;
	vec3 hot = mix(vec3(1.0, 0.22, 0.02), vec3(1.0, 0.85, 0.35), clamp(N(view_n.xy * 0.5 + vec2(0.0, t * 0.9)) * 1.3 + view_n.z * 0.3 - 0.3, 0.0, 1.0));
	return mix(c, hot * 1.5, fire * 0.85);
}
"""

const BALL3D := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
//COMMON
//BALL
uniform vec4 key_col : source_color = vec4(1.0);
uniform vec4 low_col : source_color = vec4(0.3, 0.4, 0.7, 1.0);
varying vec3 on;
void vertex() { on = normalize(VERTEX); }
void fragment() {
	ALBEDO = lit_ball(normalize(on), normalize(NORMAL), key_col.rgb, low_col.rgb, TIME);
}
"""

const BALL2D := """shader_type canvas_item;
//COMMON
//BALL
uniform float roll = 0.0;
uniform float spin = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.08;
	float r2 = dot(p, p);
	vec3 v = vec3(p.x, -p.y, sqrt(max(0.0, 1.0 - r2)));
	vec3 n = vec3(v.x, v.y * cos(roll) - v.z * sin(roll), v.y * sin(roll) + v.z * cos(roll));
	n = vec3(n.x * cos(spin) - n.z * sin(spin), n.y, n.x * sin(spin) + n.z * cos(spin));
	vec3 c = lit_ball(n, v, vec3(1.0), vec3(0.12, 0.16, 0.35), TIME);
	COLOR = vec4(pow(max(c, vec3(0.0)), vec3(0.4545)), smoothstep(1.0, 0.95, sqrt(r2)));
}
"""

## Flat shapes that always face the camera, one MultiMesh: trail, crystals' glow, hearts, shields.
## INSTANCE_CUSTOM: x = shape (0 soft disc, 1 star, 2 bubble, 3 heart, 4 shield, 5 flame, 6 spark), y = turn, z = own number.
const SPRITE := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
varying flat vec4 cu;
varying vec4 tint;
void vertex() {
	cu = INSTANCE_CUSTOM;
	tint = COLOR;
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float a = cu.y;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = c.xyz + vec3(q * s, 0.0);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	float r = length(p);
	float m = 0.0;
	if (cu.x < 0.5) m = pow(max(0.0, 1.0 - r), 2.0);
	else if (cu.x < 1.5) {
		float a = atan(p.x, p.y);
		float e = 0.42 + 0.30 * pow(abs(cos(a * 2.5)), 3.0);
		m = smoothstep(e, e - 0.10, r) + 0.35 * pow(max(0.0, 1.0 - r), 2.0);
	} else if (cu.x < 2.5) m = smoothstep(0.16, 0.0, abs(r - 0.70)) * 0.8 + 0.6 * smoothstep(0.20, 0.08, length(p - vec2(-0.30, 0.32)));
	else if (cu.x < 3.5) {
		vec2 q = vec2(abs(p.x), p.y + 0.12) * 1.35;
		float d = q.y + q.x > 1.0 ? length(q - vec2(0.25, 0.75)) - 0.3536 : min(length(q - vec2(0.0, 1.0)), length(q - 0.5 * max(q.x + q.y, 0.0))) * sign(q.x - q.y);
		m = smoothstep(0.03, -0.03, d) + 0.25 * pow(max(0.0, 1.0 - r), 2.0);
	} else if (cu.x < 4.5) {
		float w = 0.62 * (p.y > 0.0 ? 1.0 : sqrt(max(0.0, 1.0 - p.y * p.y / 0.52)));
		float d = max(abs(p.x) - w, p.y - 0.60);
		m = smoothstep(0.03, -0.03, d) * (0.45 + 0.55 * smoothstep(-0.16, -0.10, d)) + 0.25 * pow(max(0.0, 1.0 - r), 2.0);
	} else if (cu.x < 5.5) m = pow(max(0.0, 1.0 - r), 1.4) * (0.75 + 0.25 * sin(TIME * 30.0 + cu.z * 40.0));
	else m = max(0.0, 1.0 - abs(p.x) * 7.0 - abs(p.y)) + max(0.0, 1.0 - abs(p.y) * 7.0 - abs(p.x)) + 0.3 * pow(max(0.0, 1.0 - r), 3.0);
	ALBEDO = tint.rgb * 1.4;
	ALPHA = clamp(m, 0.0, 1.0) * tint.a;
}
"""

## What drifts in the air (embers, snow, bubbles, rain...): placed by the shader from its own number.
const MOTES := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float cam_y = 0.0;
uniform float drift = 0.4;
uniform float size = 0.04;
varying float fade;
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() {
	float i = float(INSTANCE_ID);
	float a = h1(i + 0.3) * 6.28318;
	float r = 1.6 + 4.4 * sqrt(h1(i + 7.7));
	float sp = drift * (0.6 + 0.8 * h1(i + 3.1));
	float y = fract(h1(i + 1.9) + (TIME * sp - cam_y) / 16.0) * 16.0 - 11.0 + cam_y;
	vec3 c = vec3(sin(a) * r, y, cos(a) * r * 0.8);
	c.x += sin(TIME * (0.4 + h1(i)) + i) * 0.35;
	float s = size * (0.5 + 1.0 * h1(i + 5.5));
	vec2 st = abs(drift) > 3.0 ? vec2(0.35, 14.0) : vec2(1.0);
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	fade = (0.45 + 0.55 * sin(TIME * (1.0 + 2.0 * h1(i + 8.0)) + i * 2.0)) * smoothstep(1.5, 4.0, -v.z);
	if (abs(drift) > 3.0) fade = 0.35;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = v.xyz + vec3(VERTEX.xy * s * st, 0.0);
}
void fragment() {
	float r = length((UV - 0.5) * 2.0);
	ALBEDO = tint.rgb;
	ALPHA = pow(max(0.0, 1.0 - r), 1.5) * max(fade, 0.0);
}
"""

const GEM := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.3, 1.0, 0.95, 1.0);
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 n = normalize(wn);
	float d = 0.5 + 0.5 * dot(n, normalize(vec3(-0.5, 0.6, 0.6)));
	float s = pow(max(0.0, dot(n, normalize(vec3(-0.2, 0.55, 0.8)))), 12.0);
	ALBEDO = tint.rgb * (0.30 + 1.1 * d * d) + vec3(1.0) * s * 1.2;
}
"""

## The Abyss: the laser grid that comes down behind the ball.
const LASER := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
varying vec2 q;
void vertex() { q = VERTEX.xz; }
void fragment() {
	float r = length(q);
	vec2 g = abs(fract(q * 1.6) - 0.5);
	float l = smoothstep(0.42, 0.50, max(g.x, g.y));
	float rim = smoothstep(0.16, 0.0, abs(r - 3.15));
	float sweep = pow(0.5 + 0.5 * sin(atan(q.x, q.y) + TIME * 5.0), 14.0);
	float a = (l * 0.75 + 0.10 + sweep * 0.30) * smoothstep(3.2, 3.1, r) + rim * 1.3;
	ALBEDO = mix(vec3(1.0, 0.06, 0.03), vec3(1.0, 0.65, 0.5), clamp(l * 0.5 + rim * 0.6, 0.0, 1.0));
	ALPHA = clamp(a, 0.0, 1.0) * (0.85 + 0.15 * sin(TIME * 34.0));
}
"""

## The mark a bounce leaves on a slab.
const SPLAT := """shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float own = 0.0;
uniform float age = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = atan(p.y, p.x);
	float e = 0.50 + 0.13 * sin(a * 5.0 + own * 9.0) + 0.09 * sin(a * 9.0 + own * 23.0);
	float m = smoothstep(e, e - 0.07, length(p) / smoothstep(0.0, 0.08, age + 0.02));
	for (int i = 0; i < 4; i++) {
		float f = float(i) * 1.7 + own * 6.0;
		m = max(m, smoothstep(0.10, 0.06, length(p - vec2(cos(f), sin(f)) * 0.80)));
	}
	ALBEDO = tint.rgb * 0.85;
	ALPHA = m * 0.75 * (1.0 - smoothstep(1.5, 4.0, age));
}
"""

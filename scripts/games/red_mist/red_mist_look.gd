extends RefCounted

## Red Mist: how each place looks. Tables (light per hour and weather, ground, far mountains, what grows where) and the
## shaders red_mist_world.gd paints them with. Nothing here knows the rules.

## dir = where the light comes from (x right, y up, z towards the hide). Dawn and dusk stand low behind the valley, so the
## fill light from the hide's side is what shows the faces; by day the sun stands high beside the hide.
const HOUR := {
	"dawn": {"dir": Vector3(0.62, 0.36, -0.42), "sun": Color("ffc890"), "sun_e": 1.6, "fill": Color("b4c0e4"), "fill_e": 0.58, "amb": Color("8f94c0"), "amb_e": 0.62, "fog": Color("e4b8a4"), "far": Color(1.0, 0.86, 0.84), "exposure": 1.0, "scatter": 0.12},
	"day": {"dir": Vector3(-0.58, 0.72, 0.38), "sun": Color("fff2dc"), "sun_e": 1.75, "fill": Color("bcd2ee"), "fill_e": 0.14, "amb": Color("a4bee6"), "amb_e": 0.50, "fog": Color("b9d0ea"), "far": Color(1.0, 1.0, 1.0), "exposure": 1.0, "scatter": 0.0},
	"dusk": {"dir": Vector3(0.70, 0.27, -0.46), "sun": Color("ff9a56"), "sun_e": 1.7, "fill": Color("b4b8d8"), "fill_e": 0.62, "amb": Color("8088b0"), "amb_e": 0.62, "fog": Color("cf9480"), "far": Color(0.80, 0.64, 0.66), "exposure": 1.0, "scatter": 0.18},
	"night": {"dir": Vector3(-0.50, 0.62, 0.10), "sun": Color("9db8f0"), "sun_e": 0.75, "fill": Color("7088c0"), "fill_e": 0.18, "amb": Color("40588c"), "amb_e": 0.75, "fog": Color("1b2a40"), "far": Color(0.16, 0.21, 0.34), "exposure": 1.15, "scatter": 0.0},
}
## What the weather does to it: sun = how much of it gets through, fog_d = density per metre.
const WEATHER := {
	"clear": {"sun": 1.0, "amb": 1.0, "fog_d": 0.00022, "clouds": 0.55, "veil": 0.0, "disc": 1.0},
	"snow": {"sun": 0.62, "amb": 1.08, "fog_d": 0.00060, "clouds": 0.9, "veil": 0.5, "disc": 0.3},
	"dust": {"sun": 0.70, "amb": 1.10, "fog_d": 0.00075, "clouds": 0.25, "veil": 0.55, "disc": 0.6},
	"rain": {"sun": 0.30, "amb": 1.15, "fog_d": 0.00055, "clouds": 1.0, "veil": 0.2, "disc": 0.0},
	"storm": {"sun": 0.20, "amb": 1.05, "fog_d": 0.00060, "clouds": 1.0, "veil": 0.1, "disc": 0.0},
	"fog": {"sun": 0.35, "amb": 1.25, "fog_d": 0.00100, "clouds": 0.4, "veil": 0.8, "disc": 0.15},
}

static func light(_loc: String, tod: String, wx: String, skin: String, pal: Dictionary) -> Dictionary:
	var h: Dictionary = HOUR[tod]
	var w: Dictionary = WEATHER[wx]
	var pic: Vector2 = pal.get("sun_pos", Vector2(1200, 200))
	var fog: Color = (h.fog as Color).lerp(pal.haze, 0.5)
	if wx in ["rain", "storm"]:
		fog = fog.lerp(Color("6c7682") if tod != "night" else Color("0e1520"), 0.7)
	elif wx in ["fog", "dust"]:
		fog = pal.haze
	elif wx == "snow" and tod != "night":
		fog = fog.lerp(Color("aab4c8"), 0.55)
	var out := {"sun": h.sun, "sun_e": float(h.sun_e) * float(w.sun), "fill": h.fill, "fill_e": h.fill_e, "amb": (h.amb as Color).lerp(fog, 0.25 if wx != "clear" else 0.0), "amb_e": float(h.amb_e) * float(w.amb),
		"dir": (h.dir as Vector3).normalized(), "fog": fog, "fog_d": w.fog_d, "exposure": h.exposure, "scatter": float(h.scatter) * float(w.disc), "clouds": w.clouds, "sun_at": pic, "sun_r": float(pal.get("sun_r", 26.0)) * float(w.disc),
		"stars": 1.0 if tod == "night" and wx in ["clear", "dust"] else 0.0, "glitter": float(w.disc), "veil": w.veil, "far_lit": h.far if wx in ["clear", "snow", "dust"] else (h.far as Color) * Color(0.72, 0.76, 0.82)}
	out["sun_dir3"] = Vector3((pic.x - 1200.0) / 3333.0, (470.0 - pic.y) / 3333.0, -1.0).normalized()
	# what smoke and dust in the air are lit with
	out["air"] = ((h.sun as Color) * out.sun_e * 0.5 + (h.fill as Color) * out.fill_e * 0.7 + (out.amb as Color) * out.amb_e * 0.6)
	out.air.a = 1.0
	if skin == "voodoo":
		out.merge({"sun_e": 0.0, "fill_e": 0.0, "amb": Color("5a2a80"), "amb_e": 0.8, "fog": Color("1c0a2a"), "fog_d": 0.00045, "clouds": 0.35, "stars": 0.8, "far_lit": Color.WHITE, "air": Color.WHITE, "exposure": 1.0, "scatter": 0.0, "sun_r": 30.0, "glitter": 1.0}, true)
	return out

# ---------- the ground ----------

## kind: 1 sand, 2 grass, 3 snow, 4 a concrete quay, 5 streets, 0 bare earth. cover = what lies on walls and rocks (alpha = how much).
const GROUND := {
	"alpine": {"kind": 3, "light": 0.70, "g1": Color("e9eff9"), "g2": Color("cbd9ec"), "rock1": Color("8b8a90"), "rock2": Color("4e4f58"), "dirt": Color("8d8478"), "snow": Color("f6f9ff"), "snow_from": 60.0, "cover": Color(0.95, 0.97, 1.0, 0.96), "moss": 0.95, "army": Color("5f6a50"), "wood": Color("2a3d3c"), "wooded": 0.0},
	"desert": {"light": 0.90, "kind": 1, "g1": Color("dcb176"), "g2": Color("c9965a"), "rock1": Color("c08658"), "rock2": Color("83533a"), "dirt": Color("b08a5c"), "bands": 0.6, "cover": Color(0.84, 0.66, 0.42, 0.55), "moss": 0.55, "army": Color("a08a5e")},
	"harbour": {"kind": 4, "g1": Color("b9bab8"), "g2": Color("a4a6a6"), "rock1": Color("8a8580"), "rock2": Color("57524e"), "dirt": Color("5a5148"), "cover": Color(0.35, 0.36, 0.33, 0.12), "moss": 0.3, "army": Color("4a5668"), "wood": Color("38483c"), "wooded": 0.6},
	"canyon": {"light": 0.95, "kind": 0, "g1": Color("b8794f"), "g2": Color("9c5c3a"), "rock1": Color("c4714a"), "rock2": Color("7c3d28"), "dirt": Color("a87a56"), "bands": 1.0, "cover": Color(0.68, 0.42, 0.28, 0.45), "moss": 0.4, "army": Color("66704a")},
	"jungle": {"kind": 2, "g1": Color("5e7d3a"), "g2": Color("47662e"), "rock1": Color("7d8074"), "rock2": Color("454a42"), "dirt": Color("6b5438"), "cover": Color(0.27, 0.38, 0.17, 0.75), "moss": 0.85, "army": Color("4c5c3a"), "wood": Color("2f4a2a"), "wooded": 0.0},
	"city": {"kind": 5, "g1": Color("8b8c8e"), "g2": Color("77787c"), "rock1": Color("88888a"), "rock2": Color("5a5a5e"), "dirt": Color("4a463f"), "cover": Color(0.3, 0.3, 0.3, 0.10), "moss": 0.1, "army": Color("3c4450")},
}

## What stands beyond the land. d = how far, lo .. hi = picture units above the horizon, wide = how many peaks, air = haze.
const FAR := {
	"alpine": [
		{"d": 4600.0, "lo": 210.0, "hi": 440.0, "wide": 1.5, "col": Color("7f88a4"), "air": 0.42, "snow": 0.30, "fade": 0.55},
		{"d": 3300.0, "lo": 150.0, "hi": 330.0, "wide": 2.2, "col": Color("66708a"), "air": 0.24, "snow": 0.42, "fade": 0.45, "wood": Color("37504c"), "wood_to": 0.34},
	],
	"desert": [
		{"d": 4600.0, "lo": 34.0, "hi": 150.0, "wide": 1.6, "col": Color("a8765a"), "air": 0.58, "table": true, "bands": 1.0, "fade": 0.6},
		{"d": 2900.0, "lo": 40.0, "hi": 74.0, "wide": 2.4, "sharp": false, "col": Color("cc9a64"), "air": 0.34, "fade": 0.5},
	],
	"harbour": [
		{"d": 5000.0, "lo": 6.0, "hi": 120.0, "wide": 1.4, "sides": 0.9, "col": Color("5f6c7c"), "air": 0.60, "fade": 0.5},
	],
	"canyon": [
		{"d": 4600.0, "lo": 70.0, "hi": 250.0, "wide": 1.8, "col": Color("a8583a"), "air": 0.46, "table": true, "bands": 1.4, "fade": 0.5},
		{"d": 3000.0, "lo": 90.0, "hi": 170.0, "wide": 3.0, "col": Color("9a4c30"), "air": 0.26, "table": true, "bands": 1.4, "fade": 0.4},
	],
	"jungle": [
		{"d": 4600.0, "lo": 120.0, "hi": 330.0, "wide": 1.7, "sharp": false, "col": Color("4f6c62"), "air": 0.50, "fade": 0.7, "wood": Color("3f5e4c"), "wood_to": 1.4},
		{"d": 3000.0, "lo": 110.0, "hi": 210.0, "wide": 2.6, "sharp": false, "col": Color("3e5a44"), "air": 0.30, "fade": 0.6, "wood": Color("33523a"), "wood_to": 1.4},
	],
	"city": [
		{"d": 5000.0, "lo": 20.0, "hi": 90.0, "wide": 1.8, "sharp": false, "col": Color("4c5668"), "air": 0.62, "fade": 0.6},
	],
}

## What grows and lies about. n = how many, h = height from .. to, d = ranges, far > 1 = more of them near, sides = only
## beyond this share of the picture's half width, patch / thin = in groves, a, b = a rock's colours.
const SCATTER := {
	"alpine": [
		{"what": "fir", "n": 1250, "h": [7.0, 17.0], "d": [170.0, 1650.0], "far": 0.75, "patch": 0.010, "thin": 0.02, "sides": 0.55, "mid": 0.30, "leaf": Color("2c4a3a"), "bark": Color("5a4638"), "snow": 0.75, "wide": 0.25, "kinds": 3, "near": 460.0},
		{"what": "fir", "n": 380, "h": [2.0, 6.0], "d": [70.0, 800.0], "leaf": Color("35543e"), "bark": Color("5a4638"), "snow": 0.6, "wide": 0.27, "patch": 0.02, "thin": -0.15, "seed": 1},
		{"what": "bush", "n": 320, "h": [0.5, 1.5], "d": [55.0, 620.0], "leaf": Color("46603e"), "wide": 0.6, "patch": 0.03, "thin": -0.15, "seed": 2},
		{"what": "rock", "n": 170, "h": [0.5, 3.4], "d": [70.0, 1300.0], "a": Color("92929a"), "b": Color("5c5d66"), "wide": 0.7, "kinds": 3, "steep": 0.5},
		{"what": "grass", "n": 520, "h": [0.25, 0.55], "d": [50.0, 330.0], "leaf": Color("a08e62"), "patch": 0.05, "thin": 0.05},
	],
	"desert": [
		{"what": "cactus", "n": 100, "h": [2.0, 5.5], "d": [100.0, 900.0], "leaf": Color("7d8f5c"), "wide": 0.25, "kinds": 3},
		{"what": "bush", "n": 520, "h": [0.4, 1.4], "d": [60.0, 900.0], "leaf": Color("8a8448"), "wide": 0.6, "patch": 0.03, "thin": -0.2},
		{"what": "tree", "n": 90, "h": [2.5, 5.0], "d": [110.0, 900.0], "leaf": Color("7c8250"), "bark": Color("7a6046"), "wide": 0.5, "thin": -0.2, "patch": 0.02, "seed": 3},
		{"what": "palm", "n": 56, "h": [6.0, 10.0], "d": [530.0, 625.0], "leaf": Color("567a3a"), "bark": Color("8a6c4c"), "wide": 0.3, "sides": 0.50, "thin": -1.0, "kinds": 3, "near": 700.0},
		{"what": "slab", "n": 60, "h": [1.0, 7.0], "d": [140.0, 1500.0], "a": Color("c48a5c"), "b": Color("8c5a3c"), "wide": 0.9, "kinds": 3, "steep": 0.5},
		{"what": "rock", "n": 150, "h": [0.3, 1.6], "d": [60.0, 900.0], "a": Color("c89464"), "b": Color("966444"), "wide": 0.7},
		{"what": "grass", "n": 560, "h": [0.3, 0.7], "d": [50.0, 420.0], "leaf": Color("b89c58"), "patch": 0.04, "thin": 0.0},
	],
	"harbour": [
		{"what": "tree", "n": 420, "h": [6.0, 12.0], "d": [900.0, 1600.0], "leaf": Color("40583c"), "bark": Color("5a4a3c"), "sides": 0.6, "wide": 0.4, "thin": -0.3},
		{"what": "tree", "n": 110, "h": [4.0, 8.0], "d": [100.0, 560.0], "leaf": Color("476040"), "bark": Color("5a4a3c"), "sides": 0.45, "mid": 0.12, "wide": 0.4, "thin": -0.3, "seed": 1},
		{"what": "bush", "n": 240, "h": [0.5, 1.5], "d": [60.0, 560.0], "leaf": Color("52683e"), "wide": 0.6, "patch": 0.03, "thin": -0.1},
		{"what": "rock", "n": 60, "h": [1.0, 4.0], "d": [900.0, 1500.0], "a": Color("8c8680"), "b": Color("5c5650"), "wide": 0.8, "steep": 0.4},
		{"what": "grass", "n": 260, "h": [0.15, 0.4], "d": [50.0, 330.0], "leaf": Color("77804c"), "patch": 0.06, "thin": 0.1},
	],
	"canyon": [
		{"what": "slab", "n": 120, "h": [1.5, 9.0], "d": [120.0, 1500.0], "a": Color("c8744c"), "b": Color("80422c"), "wide": 0.9, "kinds": 3, "steep": 0.4},
		{"what": "rock", "n": 200, "h": [0.3, 2.0], "d": [55.0, 900.0], "a": Color("c07850"), "b": Color("88492f"), "wide": 0.7},
		{"what": "bush", "n": 560, "h": [0.4, 1.7], "d": [60.0, 1100.0], "leaf": Color("7d8248"), "wide": 0.6, "patch": 0.03, "thin": -0.1},
		{"what": "tree", "n": 140, "h": [2.5, 5.0], "d": [120.0, 1000.0], "leaf": Color("747a48"), "bark": Color("6e5440"), "wide": 0.5, "thin": -0.2},
		{"what": "cactus", "n": 60, "h": [2.0, 5.0], "d": [110.0, 800.0], "leaf": Color("80915e"), "wide": 0.25},
		{"what": "grass", "n": 600, "h": [0.3, 0.8], "d": [50.0, 480.0], "leaf": Color("b08c50"), "patch": 0.04, "thin": 0.0},
	],
	"jungle": [
		{"what": "giant", "n": 90, "h": [18.0, 32.0], "d": [230.0, 1500.0], "leaf": Color("3a6030"), "bark": Color("6a5c48"), "sides": 0.55, "mid": 0.18, "wide": 0.42, "kinds": 3, "thin": -0.4, "near": 420.0},
		{"what": "tree", "n": 800, "h": [8.0, 16.0], "d": [200.0, 1650.0], "far": 0.7, "leaf": Color("416a34"), "bark": Color("64543e"), "sides": 0.4, "mid": 0.32, "wide": 0.45, "kinds": 3, "thin": -0.25, "patch": 0.012},
		{"what": "palm", "n": 200, "h": [6.0, 12.0], "d": [110.0, 1200.0], "leaf": Color("4f7e38"), "bark": Color("7c6a50"), "wide": 0.34, "kinds": 3, "thin": -0.2},
		{"what": "broad", "n": 460, "h": [0.8, 2.6], "d": [55.0, 700.0], "leaf": Color("4a7c36"), "wide": 0.55, "thin": -0.2, "patch": 0.03},
		{"what": "fern", "n": 420, "h": [0.4, 1.3], "d": [48.0, 600.0], "leaf": Color("558440"), "wide": 0.7, "thin": -0.2, "patch": 0.03},
		{"what": "bush", "n": 380, "h": [0.7, 2.2], "d": [70.0, 1000.0], "leaf": Color("45703a"), "wide": 0.6, "thin": -0.2},
		{"what": "rock", "n": 90, "h": [0.5, 3.0], "d": [70.0, 900.0], "a": Color("868a7c"), "b": Color("555a50"), "wide": 0.7},
		{"what": "grass", "n": 700, "h": [0.3, 0.8], "d": [45.0, 460.0], "leaf": Color("6c9040"), "patch": 0.04, "thin": -0.2},
	],
	"city": [
		{"what": "tree", "n": 260, "h": [5.0, 9.0], "d": [225.0, 900.0], "leaf": Color("4c6a3c"), "bark": Color("5e5044"), "slim": true, "wide": 0.32, "thin": -0.4, "kinds": 3},
		{"what": "bush", "n": 280, "h": [0.6, 1.4], "d": [60.0, 600.0], "leaf": Color("48663a"), "wide": 0.6, "thin": 0.1},
		{"what": "grass", "n": 220, "h": [0.15, 0.4], "d": [60.0, 330.0], "leaf": Color("6c7c48"), "patch": 0.05, "thin": 0.15},
	],
}

## Things left standing about (red_mist_build.gd thing()): half = half their width, turn = how far they may be turned.
const DRESS := {
	"alpine": [
		{"what": "logs", "n": 9, "d": [95.0, 700.0], "half": 2.4, "tall": 1.4, "turn": 0.5},
		{"what": "fence", "n": 16, "d": [110.0, 620.0], "half": 5.0, "tall": 1.2, "turn": 0.4},
		{"what": "crates", "n": 8, "d": [150.0, 800.0], "half": 1.4, "tall": 1.7, "turn": 0.8},
	],
	"desert": [
		{"what": "drums", "n": 10, "d": [90.0, 700.0], "half": 1.0, "tall": 1.0, "turn": 3.0},
		{"what": "crates", "n": 10, "d": [110.0, 800.0], "half": 1.4, "tall": 1.7, "turn": 0.8},
		{"what": "tyres", "n": 6, "d": [70.0, 400.0], "half": 0.8, "tall": 0.8, "turn": 1.0},
		{"what": "bones", "n": 4, "d": [60.0, 220.0], "half": 1.5, "tall": 0.9, "turn": 1.0},
	],
	"harbour": [
		{"what": "box20", "n": 12, "d": [70.0, 235.0], "half": 3.3, "tall": 2.7, "turn": 0.25},
		{"what": "crates", "n": 26, "d": [60.0, 560.0], "half": 1.4, "tall": 1.7, "turn": 0.8},
		{"what": "reel", "n": 14, "d": [60.0, 520.0], "half": 1.2, "tall": 2.0, "turn": 1.2},
		{"what": "drums", "n": 16, "d": [60.0, 560.0], "half": 1.0, "tall": 1.0, "turn": 3.0},
		{"what": "fork", "n": 5, "d": [80.0, 500.0], "half": 1.8, "tall": 2.3, "turn": 3.0},
		{"what": "pipes", "n": 6, "d": [70.0, 400.0], "half": 3.2, "tall": 1.3, "turn": 0.3},
	],
	"canyon": [
		{"what": "crates", "n": 12, "d": [90.0, 600.0], "half": 1.4, "tall": 1.7, "turn": 0.8},
		{"what": "fence", "n": 14, "d": [80.0, 420.0], "half": 5.0, "tall": 1.2, "turn": 0.4},
		{"what": "drums", "n": 6, "d": [120.0, 600.0], "half": 1.0, "tall": 1.0, "turn": 3.0},
		{"what": "cart", "n": 6, "d": [80.0, 560.0], "half": 1.6, "tall": 1.5, "turn": 0.8},
	],
	"jungle": [
		{"what": "crates", "n": 12, "d": [110.0, 700.0], "half": 1.4, "tall": 1.7, "turn": 0.8},
		{"what": "column", "n": 16, "d": [90.0, 700.0], "half": 1.9, "tall": 2.4, "turn": 1.2},
		{"what": "drums", "n": 5, "d": [150.0, 600.0], "half": 1.0, "tall": 1.0, "turn": 3.0},
	],
	"city": [
		{"what": "skip", "n": 8, "d": [255.0, 700.0], "half": 1.6, "tall": 1.6, "turn": 0.4},
		{"what": "crates", "n": 8, "d": [255.0, 800.0], "half": 1.4, "tall": 1.7, "turn": 0.8},
		{"what": "carx", "n": 26, "d": [252.0, 900.0], "half": 2.4, "tall": 1.6, "turn": 0.12},
	],
}

# ---------- shaders ----------

## The sky, in the picture's own measures: the same gradient, sun and hour as the flat scenery had.
const SKY := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 c0 : source_color;
uniform vec3 c1 : source_color;
uniform vec3 c2 : source_color;
uniform vec3 c3 : source_color;
uniform vec3 haze : source_color;
uniform vec3 cloud_col : source_color;
uniform float cloud_k = 0.7;
uniform float veil = 0.0;        // fog, dust or snow before the sky, thickest low down
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_col : source_color;
uniform vec2 sun_at = vec2(1700.0, 330.0);
uniform float sun_r = 26.0;
uniform float stars = 0.0;
uniform float moon = 0.0;
uniform float clock = 0.0;
uniform float wind = 0.0;
uniform float flash = 0.0;
uniform float rays = 0.0;        // light breaking past the clouds round a low sun
uniform float aurora = 0.0;
uniform vec2 bolt = vec2(0.0);   // where lightning strikes (0 = not now), and which
varying vec3 dir;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 n = normalize(dir);
	vec2 p = vec2(1200.0 + atan(n.x, -n.z) * 3333.0, asin(clamp(n.y, -1.0, 1.0)) * 3333.0);   // right, up over the horizon
	float t = clamp(p.y / 470.0, 0.0, 1.0);
	vec3 c = mix(c3, c2, smoothstep(0.0, 0.26, t));
	c = mix(c, c1, smoothstep(0.20, 0.62, t));
	c = mix(c, c0, smoothstep(0.55, 1.0, t));
	c = mix(c, c0 * 0.8, smoothstep(470.0, 2600.0, p.y));
	c = mix(haze, c, smoothstep(-6.0, 60.0, p.y) * 0.75 + 0.25 * smoothstep(20.0, 200.0, p.y));
	vec2 to = p - vec2(sun_at.x, 470.0 - sun_at.y);
	float r = length(to);
	float lit = 0.0;
	if (sun_r > 0.5) {
		c += sun_col * (0.30 * exp(-r / 420.0) + 0.55 * exp(-r / 90.0)) * (1.0 - 0.65 * moon);
		float disc = smoothstep(sun_r + 1.5, sun_r - 1.5, r);
		vec3 face = sun_col * mix(2.2, 1.15 * (0.72 + 0.5 * texture(noise_tex, to / sun_r * 0.16 + 0.3).g), moon);
		c = mix(c, face, disc);
		lit = exp(-r / 520.0);
		if (rays > 0.0) {
			float an = atan(to.y, to.x);
			float k = texture(noise_tex, vec2(an * 0.55 + 0.2, clock * 0.0035)).g * 0.6 + texture(noise_tex, vec2(an * 1.3, 0.5 - clock * 0.005)).r * 0.4;
			c += sun_col * rays * smoothstep(0.40, 0.68, k) * exp(-r / 620.0) * smoothstep(sun_r, sun_r * 5.0, r);
		}
	}
	if (stars > 0.0) {
		vec2 g = p / 9.0;
		vec2 id = floor(g);
		float on = step(0.982, h2(id));
		float s = smoothstep(0.24, 0.0, length(fract(g) - 0.5 - (vec2(h2(id + 3.0), h2(id + 7.0)) - 0.5) * 0.5));
		c += vec3(0.85, 0.92, 1.0) * on * s * stars * (0.35 + 0.65 * h2(id + 1.0)) * (0.8 + 0.2 * sin(clock * 3.0 + h2(id) * 40.0)) * smoothstep(20.0, 160.0, p.y);
		float milk = exp(-pow((p.y - 420.0 - (p.x - 1200.0) * 0.22) / 130.0, 2.0));      // the Milky Way
		c += vec3(0.30, 0.34, 0.50) * milk * smoothstep(0.35, 0.7, texture(noise_tex, p * 0.0011).g) * 0.35 * stars;
		float turn = floor(clock / 6.0);                       // now and then one falls
		float f = fract(clock / 6.0) * 9.0;
		if (f < 1.0) {
			vec2 a = vec2(300.0 + 1800.0 * h2(vec2(turn, 3.0)), 300.0 + 170.0 * h2(vec2(turn, 9.0)));
			vec2 way = normalize(vec2(h2(vec2(turn, 5.0)) - 0.5, -0.35));
			vec2 b = p - a - way * f * 260.0;
			float back = -dot(b, way);
			c += vec3(0.9, 0.95, 1.0) * smoothstep(2.2, 0.0, abs(dot(b, vec2(-way.y, way.x)))) * smoothstep(110.0, 0.0, back) * step(0.0, back) * sin(f * 3.14);
		}
	}
	float drift = clock * (0.0004 + wind * 0.00007);
	vec2 q = vec2(p.x / 3400.0 + drift, 0.485 - 0.43 * pow(clamp(p.y / 620.0, 0.0, 1.0), 0.72));
	float k = texture(clouds, q).r;
	float k2 = texture(clouds, vec2(q.x * 1.7 + 0.37 + drift * 0.6, q.y)).r;
	float heap = clamp(max(k, k2 * 0.75) * 1.25, 0.0, 1.0);
	float cover = heap * cloud_k;
	if (cloud_k > 0.95) cover = max(cover, 0.35 + 0.5 * texture(noise_tex, vec2(p.x * 0.0004 + drift, p.y * 0.0011)).g);     // a closed sky
	vec3 cc = mix(cloud_col * 0.62, cloud_col, smoothstep(0.2, 0.9, heap));
	cc = mix(cc, sun_col * 1.25, lit * 0.6 * smoothstep(0.1, 0.5, heap) * step(0.5, sun_r));
	c = mix(c, cc, cover * smoothstep(-2.0, 50.0, p.y) * 0.92);
	c = mix(c, haze, veil * (1.0 - 0.45 * smoothstep(120.0, 700.0, p.y)));
	if (aurora > 0.0) {
		float w = p.x * 0.0009;
		float hem = 190.0 + 90.0 * sin(w * 2.1 + clock * 0.05) + 40.0 * sin(w * 5.3 - clock * 0.08);
		float up = (p.y - hem) / 260.0;
		float curtain = texture(noise_tex, vec2(p.x * 0.0021 + clock * 0.004, 0.3 + clock * 0.0015)).g;
		float k = smoothstep(-0.05, 0.06, up) * exp(-max(up, 0.0) * 2.6) * smoothstep(0.36, 0.66, curtain);
		c += mix(vec3(0.10, 0.75, 0.42), vec3(0.42, 0.18, 0.70), clamp(up * 1.3, 0.0, 1.0)) * k * aurora;
	}
	c += vec3(0.55, 0.62, 0.8) * flash * (0.35 + 0.9 * cover);
	if (flash > 0.25 && bolt.x > 0.0) {
		float x = bolt.x + 60.0 * (texture(noise_tex, vec2(bolt.y, p.y * 0.0016)).r - 0.5) * 2.0 + 16.0 * (texture(noise_tex, vec2(bolt.y + 0.3, p.y * 0.011)).g - 0.5) * 2.0;
		float x2 = x + (330.0 - p.y) * 0.45 * step(p.y, 330.0) + 14.0 * (texture(noise_tex, vec2(bolt.y + 0.6, p.y * 0.013)).g - 0.5);
		float a = abs(p.x - x);
		float b = abs(p.x - x2) + 99.0 * step(p.y, 130.0);
		float low = smoothstep(-4.0, 8.0, p.y) * smoothstep(520.0, 380.0, p.y);
		c += (vec3(2.4, 2.5, 3.0) * smoothstep(2.6, 0.6, a) + vec3(0.40, 0.46, 0.85) * exp(-a / 26.0) + vec3(1.4, 1.5, 2.0) * smoothstep(1.7, 0.3, b)) * low * smoothstep(0.25, 0.6, flash);
	}
	ALBEDO = c;
}
"""

const LAND := """
shader_type spatial;
#ifdef LIGHT
render_mode unshaded, shadows_disabled;      // weak chips: the light is worked out per corner
#else
render_mode diffuse_lambert, specular_schlick_ggx;
#endif
#ifdef LIGHT
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D stones : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_big;
varying vec4 v_side;
varying float v_gully;
varying vec3 v_lit;
varying vec3 v_sun;
uniform vec3 sun_c = vec3(1.0);
uniform vec3 sun_d = vec3(0.0, 1.0, 0.0);
uniform vec3 fill_c = vec3(0.0);
uniform vec3 fill_d = vec3(0.0, 1.0, 0.0);
uniform vec3 amb_c = vec3(0.3);
uniform vec3 pool_c = vec3(0.5);
#else
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;    // red_mist_shade.gd: where the sun gets to
uniform float mask_on = 0.0;
uniform float squash = 0.0;       // from the hide the ground is seen almost edge on, more so the farther: its grain is drawn long (0 = to fit), or it reads as planks
uniform float cloudy = 0.0;       // how dark the shadows of the clouds are
uniform float blow = 0.0;         // snow or sand running over the ground
uniform vec4 dyn_p[6];            // lamps of a moment: explosions, fires, shots (xyz, reach)
uniform vec3 dyn_c[6];
uniform vec3 beam_p = vec3(0.0);  // a searchlight
uniform vec3 beam_d = vec3(0.0, -1.0, 0.0);
uniform vec3 beam_c = vec3(0.0);
uniform vec3 flash_c = vec3(0.0); // lightning
#ifndef LIGHT
varying vec3 v_dyn;
varying float v_cloud;
#endif
varying vec2 v_m;
#ifndef KIND
#define KIND 0
#endif
const int kind = KIND;      // built for one kind of ground: a weak chip does not choose at every pixel
uniform int dyn_n = 0;
uniform vec3 g1 : source_color;
uniform vec3 g2 : source_color;
uniform vec3 rock1 : source_color;
uniform vec3 rock2 : source_color;
uniform vec3 dirt : source_color;
uniform vec3 snow : source_color;
uniform float snow_from = 9999.0;
uniform float bands = 0.0;
uniform vec3 wood : source_color;
uniform float wooded = 0.0;
uniform float wet = 0.0;
uniform float neon = 0.0;
uniform vec3 edge : source_color;
uniform vec3 edge2 : source_color;
varying vec3 at;
varying vec3 up;
void vertex() {
	at = VERTEX;
	up = NORMAL;
	v_m = UV;
	vec3 dyn = flash_c * (0.35 + 0.65 * max(NORMAL.y, 0.0));
	for (int i = 0; i < dyn_n; i++) {
		vec3 to = dyn_p[i].xyz - at;
		float a = max(1.0 - dot(to, to) / (dyn_p[i].w * dyn_p[i].w + 0.001), 0.0);
		dyn += dyn_c[i] * a * a * (0.35 + 0.65 * max(dot(NORMAL, normalize(to + vec3(0.0, 0.01, 0.0))), 0.0));
	}
	vec2 drift = at.xz * 0.00115 + vec2(TIME * 0.0065, TIME * 0.002);
	float cloud = 1.0 - cloudy * smoothstep(0.46, 0.60, textureLod(detail, drift, 3.0).g * 0.7 + textureLod(detail, drift * 2.7, 3.0).b * 0.3);
#ifdef LIGHT
	vec2 p = at.xz;
	float y = at.y;
	v_sun = sun_c * max(dot(NORMAL, sun_d), 0.0) * cloud;
	v_lit = fill_c * max(dot(NORMAL, fill_d), 0.0) + amb_c + dyn;
	v_big = textureLod(detail, vec2(p.x, 60.0 * log(max(-p.y, 9.0)) + y) * 0.0083, 2.0).rgb;
	v_side = vec4(textureLod(stones, vec2((p.x + p.y) * 0.06, y * 0.09), 4.0).r, textureLod(detail, vec2((p.x - p.y) * 0.021, y * 0.05), 3.0).rgb);
	v_gully = smoothstep(0.36, 0.64, textureLod(stones, vec2((p.x + p.y) * 0.031 + v_big.g * 0.3, y * 0.0045 + (p.x - p.y) * 0.004), 3.0).r * 0.6 + v_side.z * 0.4);
#else
	v_dyn = dyn;
	v_cloud = cloud;
#endif
}
void fragment() {
	vec2 p = at.xz;
	vec2 q = vec2(p.x, squash > 0.0 ? p.y * squash : 20.0 * log(max(-p.y, 9.0)) + at.y);
	float y = at.y;
	float slope = 1.0 - normalize(up).y;
	vec2 wide = vec2(length(dFdx(p)), length(dFdy(p)));
	float px = max(wide.x, wide.y);
	float near = 1.0 - smoothstep(0.05, 0.5, px);
	vec3 d = texture(detail, q * 0.19).rgb;
	vec3 mid = texture(detail, q * 0.052).rgb;
#ifdef LIGHT
	vec3 big = v_big;
#else
	vec3 big = texture(detail, vec2(p.x, 60.0 * log(max(-p.y, 9.0)) + y) * 0.0083).rgb;
#endif
	vec3 s = texture(stones, q * 0.31).rgb;
	float worn = COLOR.r;
	float rough = 0.95;
	vec3 col = mix(g1, g2, smoothstep(0.32, 0.68, mid.g * 0.6 + big.g * 0.4));
	if (kind == 3) {
		col *= 0.95 + 0.10 * d.b;
		col *= 1.0 + 0.07 * (1.0 - smoothstep(0.15, 0.9, px)) * sin(q.x * 0.9 + q.y * 0.8 + 6.0 * mid.g + 1.6 * sin(q.y * 0.6));
		col = mix(col, col * vec3(0.74, 0.86, 1.0), 0.6 * smoothstep(0.38, 0.62, big.r * 0.5 + mid.r * 0.5));
		col = mix(col, dirt * (0.7 + 0.5 * s.r), 0.35 * smoothstep(0.60, 0.80, mid.b * 0.6 + big.b * 0.4) * (1.0 - smoothstep(30.0, 60.0, y)));      // blown bare
	} else if (kind == 1) {
		col *= 0.88 + 0.24 * d.b;
		col *= 1.0 + near * 0.10 * sin(q.x * 1.3 + q.y * 6.0 + 6.0 * mid.g + 2.5 * sin(q.x * 0.9));
		col *= 1.0 + 0.075 * (1.0 - smoothstep(0.12, 0.7, px)) * sin(q.x * 0.52 + q.y * 0.83 + 7.0 * big.g + 1.5 * sin(q.y * 0.4));
	} else if (kind == 2) {
#ifdef LIGHT
		vec3 e = d;
#else
		vec3 e = texture(detail, q * 0.61).rgb;
#endif
		col *= 0.70 + 0.62 * mix(d.g, e.g, 0.5);
		col = mix(col, col * vec3(1.25, 1.12, 0.66), 0.55 * smoothstep(0.52, 0.72, mid.r));
		col = mix(col, dirt * (0.6 + 0.6 * s.g), 0.42 * smoothstep(0.56, 0.72, mid.b * 0.55 + big.r * 0.45));
	} else if (kind == 4 || kind == 5) {
		// slabs of concrete, each a little different, with dark joints; oil and tyre marks
		// streets: asphalt all over, paved where people walk and along the road; a car park before it, bays marked
		vec2 slab = p / (kind == 4 ? 6.0 : 3.0);
		vec2 f = abs(fract(slab) - 0.5);
		vec2 w = fwidth(slab) + 0.006;
		float joint = max(smoothstep(0.5 - w.x * 1.5, 0.5, f.x), smoothstep(0.5 - w.y * 1.5, 0.5, f.y)) * (1.0 - smoothstep(0.2, 0.8, max(w.x, w.y)));
		float r = fract(sin(dot(floor(slab), vec2(12.99, 78.23))) * 43758.5);
		vec3 t = texture(tex, vec3(q * (kind == 4 ? 0.25 : 0.5), kind == 4 ? 0.0 : 2.0)).rgb;
		t = mix(t, vec3(dot(t, vec3(0.33))), 0.6);
		col = mix(t, vec3(0.45), 0.35) * col * (0.88 + 0.20 * r) * 1.5;
		col *= 1.0 - 0.32 * joint;
		col *= 1.0 - 0.22 * smoothstep(0.50, 0.75, mid.g * 0.5 + big.b * 0.5);
		if (kind == 4) {        // black arcs of tyres, a yellow lane for the forklifts
			float arc = abs(length(p - vec2(floor(p.x / 60.0) * 60.0 + 20.0, -130.0)) - 24.0);
			col *= 1.0 - 0.30 * smoothstep(0.5, 0.15, abs(arc - 1.0)) * mid.r * 1.6;
			float lane = min(abs(p.y + 215.0), abs(p.y + 225.0));
			lane = min(lane, min(abs(p.x + 36.0), abs(p.x + 26.0)) + 99.0 * step(p.y, -215.0));
			float lw = max(wide.x, wide.y) + 0.02;
			col = mix(col, vec3(0.62, 0.44, 0.08), (1.0 - smoothstep(0.10, 0.10 + lw, lane)) * (0.35 + 0.6 * s.r));
		}
		rough = 0.85;
		if (kind == 5) {        // lots of asphalt between the blocks
			vec3 tar = texture(tex, vec3(q * 0.25, 1.0)).rgb * vec3(1.05, 1.07, 1.14);
			tar *= (0.85 + 0.3 * mid.g) * (1.0 - 0.22 * smoothstep(0.5, 0.7, big.r));
			float z = -p.y;
			float walk = max(smoothstep(0.30, 0.34, worn), step(abs(z - 253.0), 7.0));
			walk = max(walk, step(abs(z - 221.0), 6.0));
			float bay = 1.0 - smoothstep(0.05, 0.05 + wide.x + 0.02, abs(fract(p.x / 2.8 + 0.5) - 0.5) * 2.8);
			bay *= step(abs(fract((z - 77.0) / 22.0) - 0.5) * 22.0, 2.6) * step(z, 210.0) * step(77.0, z);
			tar = mix(tar, vec3(0.55), bay * (0.45 + 0.5 * s.r));
			col = mix(tar, col, walk);
		}
	} else {
		col *= 0.66 + 0.62 * s.r;
		col = mix(col, col * vec3(1.12, 0.96, 0.86), smoothstep(0.4, 0.7, big.r));
	}
	if (kind < 4) {
		float bare = clamp(worn * 1.2 + (mid.g - 0.55) * 0.9 - (1.0 - s.b) * 0.3, 0.0, 1.0) * step(0.02, worn);
		vec3 path = dirt * (0.72 + 0.55 * s.r);
		if (kind == 3) path = mix(path, g2 * 0.82, 0.55);           // trodden snow
		col = mix(col, path, smoothstep(0.25, 0.75, bare) * 0.9);
	}
	float off = smoothstep(0.05, 0.5, px);
#ifdef LIGHT
	vec3 side = vec3(v_side.x * 0.6 + s.r * 0.4);
	vec3 side2 = v_side.yzw;
	float gully = v_gully;
#else
	vec3 side = texture(stones, vec2((p.x + p.y) * 0.06, y * 0.09)).rgb;
	vec3 side2 = texture(detail, vec2((p.x - p.y) * 0.021, y * 0.05)).rgb;
	float gully = smoothstep(0.36, 0.64, texture(stones, vec2((p.x + p.y) * 0.031 + big.g * 0.3, y * 0.0045 + (p.x - p.y) * 0.004)).r * 0.6 + texture(detail, vec2((p.x - p.y) * 0.013, y * 0.003)).g * 0.4);
#endif
	float table = step(0.9, bands);
	float steep = smoothstep(0.17 + 0.08 * table, 0.31 + 0.10 * table, slope + (side2.g - 0.5) * 0.16 + (gully - 0.5) * 0.14 * off);
	vec3 rock = mix(rock2, rock1, clamp(0.5 + (side.r - 0.5) * 1.4 + (side2.g - 0.5) * 1.2, 0.0, 1.0));
	rock *= mix(1.0, 0.56 + 0.72 * gully, 0.3 + 0.7 * off);
	if (bands > 0.0) {
		float lay = y * 0.62 + side2.g * 1.4 + big.g * 2.0;
		rock *= 1.0 + bands * 0.20 * sin(lay * 2.3 + 1.0) * sin(lay * 0.9);
		rock = mix(rock, mix(g2, rock1, 0.35) * 1.15, bands * 0.5 * smoothstep(0.62, 0.85, sin(lay * 0.61 + 0.7)));
		rock *= 1.0 - bands * 0.34 * smoothstep(0.7, 0.9, sin(lay * 0.61 - 0.5));
	}
	if (kind == 2) rock = mix(rock, wood * 1.5, 0.5 * smoothstep(0.42, 0.62, side2.r));       // creepers down the rock
	if (kind != 5) col = mix(col, rock, steep);
	if (kind != 3 && wooded > 0.0) col = mix(col, wood * (0.7 + 0.6 * d.g), wooded * smoothstep(1.0, 5.0, y) * smoothstep(0.35, 0.5, mid.g * 0.5 + big.r * 0.5));
	if (kind == 3) col = mix(col, snow * (0.94 + 0.1 * d.b), smoothstep(-6.0, 12.0, y - snow_from + (big.g - 0.5) * 40.0) * (1.0 - smoothstep(0.24, 0.40, slope + (gully - 0.5) * 0.12)));
	float sh = COLOR.b;
	if (sh > 0.01 && kind != 4) {
#ifdef LIGHT
		vec3 pb = s.gbr;
#else
		vec3 pb = texture(stones, q * 0.36).rgb;
#endif
		vec3 shingle = mix(rock2, mix(rock1, vec3(0.6), 0.4), smoothstep(0.3, 0.6, pb.r)) * (0.75 + 0.7 * s.g);
		float on = smoothstep(0.42, 0.72, sh + (pb.b - 0.5) * 0.34);
		col = mix(col, shingle, on * (kind == 3 ? 0.35 : 0.8));
		col *= 1.0 - 0.36 * smoothstep(0.80, 0.96, sh) * (kind == 3 ? 0.3 : 1.0);
	}
	// rain: darker, and standing water in the hollows
	float flat_ = 1.0 - smoothstep(0.01, 0.06, slope);
	float pool = wet * flat_ * smoothstep(0.55, 0.66, mid.g * 0.6 + big.b * 0.25 + (1.0 - s.b) * 0.15);
	if (kind == 3) pool = 0.0;
	col *= 1.0 - 0.34 * wet * (kind == 3 ? 0.3 : 1.0);
	col *= 1.0 - 0.45 * pool;
	rough = mix(rough, 0.45, wet * 0.6);
	rough = mix(rough, 0.06, pool);
	col *= COLOR.g;
	if (blow > 0.0) {          // it runs over the ground in long threads
		float run = texture(detail, vec2(p.x * 0.011 - TIME * 0.16, p.y * 0.034)).g * 0.6 + texture(detail, vec2(p.x * 0.033 - TIME * 0.37, p.y * 0.09 + 0.3)).r * 0.4;
		col = mix(col, (kind == 3 ? snow : g1) * 1.12, blow * smoothstep(0.50, 0.66, run));
	}
	if (wet > 0.6 && kind != 3) {          // drops striking it, everywhere at once
		vec2 cell = floor(q * 1.7);
		float when = fract(sin(dot(cell + floor(TIME * 9.0 + fract(cell.x * 0.37)), vec2(12.99, 78.23))) * 43758.5);
		vec2 in_ = fract(q * 1.7) - 0.5;
		col += vec3(0.10, 0.12, 0.15) * step(0.93, when) * smoothstep(0.30, 0.12, length(in_ * vec2(1.0, 1.6))) * (1.0 - smoothstep(0.15, 0.5, px));
	}
	float open = 1.0;
	if (mask_on > 0.5) {
		open = texture(mask, v_m).r;
		open *= open;
	}
#ifdef LIGHT
	vec3 lamp = vec3(0.0);
#else
	vec3 lamp = v_dyn;
#endif
	if (beam_c.r > 0.0) {
		vec3 b = at - beam_p;
		float bl = length(b);
		float on = smoothstep(0.9976, 0.9991, dot(b / bl, beam_d));
		lamp += beam_c * on * (0.45 + 0.55 * smoothstep(0.9991, 0.9998, dot(b / bl, beam_d)));
	}
	vec3 glow = vec3(0.0);
	if (neon > 0.5) {
		float line = y * 0.5;
		float lw = fwidth(line) + 0.02;
		float c1_ = 1.0 - smoothstep(0.0, lw * 1.4, abs(fract(line + 0.5) - 0.5));
		vec2 g = p / 20.0;
		vec2 gw = fwidth(g) + 0.004;
		vec2 gl = 1.0 - smoothstep(vec2(0.0), gw * 1.4, abs(fract(g + 0.5) - 0.5));
		float grid = max(gl.x * (1.0 - smoothstep(0.1, 0.5, gw.x)), gl.y * (1.0 - smoothstep(0.1, 0.5, gw.y)));
		float hilly = smoothstep(0.015, 0.06, length(up.xz));        // level ground is one height: no contour there, a brighter grid instead
		lamp *= 0.0;
		glow = edge2 * c1_ * 0.45 * hilly * (1.0 - smoothstep(0.25, 0.8, lw)) + mix(edge2 * 0.32, edge * 0.14, hilly) * grid + edge * COLOR.a * 0.10;
		col = vec3(0.012, 0.006, 0.022);
	}
#ifdef LIGHT
	ALBEDO = mix(col * (v_lit + v_sun * open + lamp), pool_c + lamp * 0.35, pool * 0.45) + glow;
#else
	ALBEDO = col * mix(1.0, v_cloud, 0.8);
	EMISSION = glow + col * lamp;
	ROUGHNESS = rough;
	SPECULAR = mix(0.12, 0.6, max(pool, wet * 0.4));
#endif
}
"""

const ROAD := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_lambert, specular_schlick_ggx, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dirt : source_color;
uniform vec3 pale : source_color;
uniform int kind = 0;            // 0 a track, 1 the quay road, 2 a street, 3 snow, 4 jungle mud
uniform float wet = 0.0;
uniform float half_w = 3.4;
uniform float neon = 0.0;
uniform vec3 edge : source_color;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform float mask_on = 0.0;
uniform vec3 shade_k = vec3(0.5);        // what is left of the light in the shade
uniform float squash = 0.0;
varying vec3 at;
varying vec2 v_m;
void vertex() { at = VERTEX; v_m = UV2; }
void fragment() {
	vec2 p = vec2(at.x, squash > 0.0 ? at.z * squash : 20.0 * log(max(-at.z, 9.0)) + at.y);
	vec3 d = texture(detail, p * 0.19).rgb;
	vec3 s = texture(stones, p * 0.31).rgb;
	float x = UV.x;
	float a = abs(x);
	float rough = 0.95;
	vec3 col;
	float alpha = smoothstep(half_w, half_w - 0.9, a + (d.g - 0.5) * 1.6);
	float rut = max(1.0 - smoothstep(0.16, 0.42, abs(a - 0.95)), 0.0) * (0.75 + 0.5 * d.r);
	float lx = fwidth(x) + 0.02;
	if (kind == 1 || kind == 2) {
		col = texture(tex, vec3(p * 0.25, 1.0)).rgb * vec3(0.40, 0.41, 0.44) * (0.8 + 0.4 * d.g);
		col *= 1.0 - 0.14 * rut;
		float paint = (1.0 - smoothstep(0.07, 0.07 + lx, a)) * step(0.45, fract(UV.y / 7.0));
		paint = max(paint, (1.0 - smoothstep(0.06, 0.06 + lx, abs(a - (half_w - 0.9)))) * (kind == 1 ? 1.0 : 0.6));
		col = mix(col, kind == 1 ? vec3(0.66, 0.50, 0.12) : vec3(0.62), paint * 0.75 * (0.55 + 0.6 * s.r));
		alpha = smoothstep(half_w, half_w - 0.12, a);
		rough = 0.8;
		if (kind == 1) {         // crane rails let into the quay
			float rail = 1.0 - smoothstep(0.05, 0.05 + lx, abs(a - 2.9));
			col = mix(col, vec3(0.10, 0.09, 0.085), rail);
		}
	} else {
		col = dirt * (0.62 + 0.62 * s.r);
		col = mix(col, pale * (0.75 + 0.3 * d.b), kind == 3 ? 0.62 : 0.25);
		col *= 1.0 - 0.36 * rut;
		col = mix(col, pale * 0.95, 0.35 * (1.0 - smoothstep(0.2, 0.55, a)) * d.b);
		if (kind == 4) { rough = mix(0.9, 0.3, rut); col *= 0.85; }
	}
	float pool = wet * smoothstep(0.50, 0.62, d.r * 0.35 + rut * 0.45 + s.b * 0.2) * (kind == 3 ? 0.0 : 1.0);
	col *= 1.0 - 0.35 * wet - 0.25 * pool;
	rough = mix(mix(rough, 0.35, wet * 0.7), 0.05, pool);
	if (neon > 0.5) {
		float l = 1.0 - smoothstep(0.08, 0.08 + lx, abs(a - (half_w - 0.4)));
		l = max(l, (1.0 - smoothstep(0.06, 0.06 + lx, a)) * step(0.5, fract(UV.y / 6.0)));
		EMISSION = edge * l * 0.8;
		col = vec3(0.02, 0.01, 0.035);
	}
	if (mask_on > 0.5) {
		float open = texture(mask, v_m).r;
		col *= mix(shade_k, vec3(1.0), open * open);
	}
	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = rough;
	SPECULAR = mix(0.15, 0.6, max(pool, wet * 0.5));
}
"""

const WATER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 sky_col : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 sun_col : source_color;
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform float glitter = 1.0;
uniform float rough = 0.4;
uniform float swell = 0.0;
uniform float ice = 0.0;
uniform float neon = 0.0;
uniform vec3 edge : source_color;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float t = TIME;
	vec2 a = texture(detail, p * 0.021 + vec2(t * 0.010, t * 0.006)).rg - 0.5;
	vec2 b = texture(detail, p * 0.083 - vec2(t * 0.017, -t * 0.012)).gb - 0.5;
	vec2 c = texture(detail, p * vec2(0.31, 0.23) + vec2(-t * 0.03, t * 0.022)).br - 0.5;
	float far = length(CAMERA_POSITION_WORLD - at);
	float calm = 1.0 / (1.0 + far * 0.0012);
	vec2 w = (a * 0.55 + b * 0.75 + c * 0.55 * smoothstep(900.0, 200.0, far)) * rough * (1.0 - ice);
	vec3 n = normalize(vec3(w.x * 0.8, 1.0, w.y * 1.4));
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0);
	fres = mix(fres, 0.35, ice);
	vec3 r = reflect(-view, n);
	vec3 mirror = mix(sky_low, sky_col, smoothstep(0.0, 0.16, r.y));
	float lines = (a.x + b.y + c.x) * 1.4;
	vec3 body = mix(deep, shallow, clamp(0.35 + lines * 0.9, 0.0, 1.0));
	vec3 col = mix(body, mirror, clamp(fres, 0.0, 1.0) * 0.72);
	col *= 1.0 + lines * 0.5 * rough * (1.0 - ice);
	// the sun's path
	float g = max(dot(r, normalize(sun_dir)), 0.0);
	col += sun_col * glitter * (pow(g, 260.0) * 2.4 + pow(g, 34.0) * 0.16) * (1.0 - ice * 0.7);
	float foam = smoothstep(0.30, 0.42, a.x + b.x * 0.9 + c.y * 0.5) * swell * rough;
	col = mix(col, vec3(0.85) * (sky_col + 0.12), foam * 0.7);
	if (ice > 0.5) {
		float crack = 1.0 - smoothstep(0.0, 0.016, abs(texture(detail, p * 0.037).g - 0.5));
		col = mix(col, shallow * 1.05, crack * 0.6);
		float lies = smoothstep(0.48, 0.62, texture(detail, p * 0.019).r * 0.6 + b.x * 0.4 + 0.2);
		col = mix(col, shallow * (0.5 + sky_col * 0.55), lies * 0.75);
	}
	if (neon > 0.5) col = vec3(0.01, 0.004, 0.02) + edge * smoothstep(0.24, 0.36, a.x + b.y) * 0.5 + sun_col * pow(g, 60.0);
	ALBEDO = col;
}
"""

const FALLS := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 tone : source_color;
uniform float light = 1.0;
void fragment() {
	float a = texture(detail, vec2(UV.x * 1.3, UV.y * 0.42 - TIME * 0.36)).g;
	float b = texture(detail, vec2(UV.x * 3.1 + 0.3, UV.y * 0.30 - TIME * 0.55)).r;
	float c = texture(detail, vec2(UV.x * 0.9, UV.y * 0.10 - TIME * 0.10)).b;
	float k = a * 0.5 + b * 0.5;
	float rim = smoothstep(0.0, 0.13, min(UV.x, 1.0 - UV.x) + (c - 0.5) * 0.18);
	ALBEDO = tone * light * mix(0.55, 1.12, smoothstep(0.32, 0.66, k));
	ALPHA = rim * clamp(0.60 + 0.9 * (k - 0.35) + 0.35 * UV.y, 0.0, 1.0);
}
"""

const HILL := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;
uniform vec3 lit : source_color;
uniform vec3 shade : source_color;
uniform vec3 haze : source_color;
uniform vec3 snow : source_color;
uniform vec3 snow_shade : source_color;
uniform float snow_from = 9.0;
uniform float tall = 100.0;
uniform float bands = 0.0;
uniform float fade = 0.6;
uniform vec3 light = vec3(0.7, 0.5, 0.4);
uniform vec3 wood : source_color;
uniform float wood_to = 0.0;
uniform float neon = 0.0;
uniform vec3 edge : source_color;
varying vec3 at;
varying vec3 up;
void vertex() { at = VERTEX; up = NORMAL; }
void fragment() {
	vec3 n = normalize(up);
	float y = (at.y + 10.0) / tall;
	vec2 p = vec2(at.x + at.z * 0.35, at.y * 1.2 - at.z * 0.2) / (tall * 3.2);
	float f = texture(relief, p).g;
	float g = texture(relief, p * 3.1 + 0.4).r;
	float fx = texture(relief, p + vec2(0.012, 0.004)).g;
	float side = smoothstep(-0.05, 0.75, dot(n, light) + (fx - f) * 1.6 + (g - 0.5) * 0.18);
	vec3 col = mix(shade, lit, side) * (0.90 + 0.20 * g);
	col *= 1.0 + bands * 0.13 * sin(y * 26.0 + f * 4.0) + bands * 0.07 * sin(y * 61.0 + g * 3.0);
	float steep = 1.0 - n.y;
	if (wood_to > 0.0) {
		float grow = 1.0 - smoothstep(-0.08, 0.05, y - wood_to * (0.7 + 0.6 * f) + (g - 0.5) * 0.12);
		col = mix(col, wood * (0.62 + 0.55 * side) * (0.78 + 0.44 * g), grow);
	}
	if (snow_from < 5.0) {
		float s = smoothstep(-0.10, 0.08, y - snow_from + (f - 0.5) * 0.35 + (g - 0.5) * 0.15) * (1.0 - 0.75 * smoothstep(0.42, 0.62, steep + (g - 0.5) * 0.2));
		col = mix(col, mix(snow_shade, snow, side), s);
	}
	col = mix(haze, col, mix(1.0 - fade, 1.0, smoothstep(0.0, 0.7, y)));
	if (neon > 0.5) {
		float l = y * 9.0;
		float c = 1.0 - smoothstep(0.0, fwidth(l) * 1.4, abs(fract(l) - 0.5));
		col = mix(vec3(0.020, 0.008, 0.034), edge, c * 0.30);
	}
	ALBEDO = col;
}
"""

const STONE := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D stones : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec4 cover : source_color;
uniform float much = 0.5;
uniform float wet = 0.0;
varying vec3 at;
varying vec3 up;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 q = abs(up.x) > abs(up.z) ? at.zy : at.xy;
	vec2 flat_ = mix(q, at.xz, step(0.6, up.y));
	vec3 a = texture(detail, flat_ * vec2(0.16, 0.42)).rgb;
	vec3 b = texture(detail, flat_ * 0.17 + 0.3).rgb;
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(b.g - 0.5));
	float grain = texture(stones, flat_ * 1.7).b;
	vec3 col = COLOR.rgb * (0.72 + 0.55 * a.g + 0.3 * (grain - 0.5)) * (1.0 - 0.38 * crack);
	float top = smoothstep(0.35, 0.75, up.y + (b.r - 0.5) * 0.7) * much;
	ALBEDO = mix(col, cover.rgb * (0.8 + 0.4 * b.r), top) * (1.0 - 0.3 * wet);
	ROUGHNESS = mix(1.0, 0.35, wet);
	SPECULAR = 0.1 + 0.4 * wet;
}
"""

const SPOT := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform float boxy = 0.0;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float r = mix(length(q), max(q.x, q.y) * 0.75 + length(q) * 0.25, boxy);
	ALBEDO = vec3(0.0);
	ALPHA = mix(0.42 * pow(clamp(1.0 - r, 0.0, 1.0), 1.3), 0.5 * smoothstep(1.0, 0.62, r), boxy);
}
"""

const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = clamp(1.0 - r, 0.0, 1.0);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (0.55 * k * k * k + 1.8 * smoothstep(0.16, 0.0, r));
}
"""

const GLOW1 := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tone : source_color;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = clamp(1.0 - r, 0.0, 1.0);
	ALBEDO = tone * (0.6 * k * k * k + 1.8 * smoothstep(0.16, 0.0, r));
}
"""

const POOL := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float power = 0.35;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = clamp(1.0 - r, 0.0, 1.0);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * k * k * power;
}
"""

## Smoke, fire, dust, blood and sparks. INSTANCE_CUSTOM = (random, glows, hard edge, age 0..1).
const BITS := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 air : source_color;
varying flat vec4 k;
void vertex() {
	k = INSTANCE_CUSTOM;
	float s = length(MODEL_MATRIX[0].xyz);
	float a = (k.x - 0.5) * (6.28 + k.w * 1.6);
	vec3 rx = INV_VIEW_MATRIX[0].xyz * cos(a) + INV_VIEW_MATRIX[1].xyz * sin(a);
	vec3 ry = INV_VIEW_MATRIX[1].xyz * cos(a) - INV_VIEW_MATRIX[0].xyz * sin(a);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(rx * s, 0.0), vec4(ry * s, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * s, 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, UV * 0.33 + vec2(k.x * 7.0, k.x * 3.0 - k.w * 0.10)).g;
	float n2 = texture(noise_tex, UV * 0.9 + vec2(k.x * 3.0, k.w * 0.2)).r;
	float soft = smoothstep(1.0, 0.15, r + (n - 0.5) * 1.1 + (n2 - 0.5) * 0.28) * smoothstep(1.0, 0.72, r);      // never as far as the corners
	float a = mix(soft, smoothstep(1.0, 0.8, r), k.z);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 lit = c * mix(air * 1.5, vec3(1.0), k.y) * (0.72 + 0.6 * n);
	ALBEDO = lit * mix(1.0, 2.2 - 1.2 * k.w, k.y);
	ALPHA = COLOR.a * a;
	if (k.y > 0.5 && k.z < 0.5 && COLOR.b < 0.3) {           // fire: white hot inside, red and torn at the edge, soot at last
		float heat = (1.45 - 1.30 * k.w * k.w) * (0.40 + 0.75 * n + 0.35 * n2) * (1.15 - 0.55 * r);
		vec3 f = mix(vec3(0.05, 0.03, 0.025), vec3(0.75, 0.07, 0.01), smoothstep(0.18, 0.40, heat));
		f = mix(f, vec3(1.0, 0.33, 0.04), smoothstep(0.36, 0.62, heat));
		f = mix(f, vec3(1.0, 0.80, 0.34), smoothstep(0.60, 0.92, heat));
		ALBEDO = f * (1.0 + 2.2 * smoothstep(0.35, 1.0, heat));
		ALPHA = clamp(COLOR.a * a * 1.25, 0.0, 1.0);
	}
}
"""

const WAKE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float f = 1.0 - abs(dot(NORMAL, VIEW));
	float ring = 0.6 + 0.4 * sin(UV.y * 70.0 - TIME * 60.0);
	ALBEDO = vec3(0.75, 0.88, 1.0) * f * f * ring * (1.0 - UV.y) * 0.13;
}
"""

## The shadow of whoever stands there, his own shape thrown flat on the ground (below High, which has real ones).
## The stencil keeps an arm before a chest from darkening the same spot twice.
const SHADOW := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
stencil_mode read, compare_not_equal, write, 7;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 foot = vec3(0.0);
uniform vec3 nrm = vec3(0.0, 1.0, 0.0);
uniform float power = 0.5;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(dot(w - foot, nrm), 0.0);
	w -= to_sun * (dot(w - foot, nrm) > 0.0 ? h / max(dot(to_sun, nrm), 0.16) : 0.0);
	w += nrm * (0.05 - foot.z * 0.00022);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.004, 0.006, 0.012);
	ALPHA = power;
}
"""

## Dust thrown outward along the ground by a blast.
## The black tube round the scope's glass, right before the eye and drawn first: whatever lies behind it costs nothing.
const TUBE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec2 hole = vec2(1.0);
void vertex() { POSITION = vec4(VERTEX.xy * mix(hole * 1.03, vec2(4.0), UV.x), 1.0, 1.0); }
void fragment() { ALBEDO = vec3(0.0); }
"""

const RING := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
uniform vec3 tone : source_color;
uniform float age = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = smoothstep(0.62, 0.90, r) * smoothstep(1.0, 0.92, r);
	ALBEDO = tone * (1.0 + 1.5 * (1.0 - age));
	ALPHA = k * (1.0 - age) * 0.75;
}
"""

const SCORCH := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float spoke = texture(noise_tex, vec2(atan(q.y, q.x) * 0.9, r * 0.15)).g;
	ALBEDO = vec3(0.012, 0.010, 0.008);
	ALPHA = 0.85 * smoothstep(1.0, 0.25, r + (spoke - 0.5) * 0.9);
}
"""

const TRACER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform vec3 tone : source_color;
varying float along;
void vertex() { along = VERTEX.z + 0.5; }
void fragment() { ALBEDO = tone * 3.0 * pow(1.0 - along, 1.6); }
"""

## A bank of mist, drifting. Its lower edge is lost in the ground, its upper edge is torn.
const MIST := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tone : source_color;
uniform float much = 0.3;
uniform float wide = 400.0;
uniform float pace = 1.0;
uniform float seed = 0.0;
uniform float way = 1.0;
void fragment() {
	vec2 p = vec2(UV.x * wide / 210.0 - TIME * pace * way * 0.004 + seed, UV.y * 0.22 + seed);
	float n = texture(noise_tex, p).g * 0.62 + texture(noise_tex, p * vec2(2.3, 2.0) - vec2(TIME * 0.004 * way, 0.0)).b * 0.38;
	float up = 1.0 - UV.y;
	float body = smoothstep(0.0, 0.30, up) * smoothstep(1.0, 0.35, up);
	ALBEDO = tone;
	ALPHA = much * body * smoothstep(0.34, 0.62, n);
}
"""

const CONE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
uniform float power = 0.2;
void fragment() {
	float side = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * power * smoothstep(0.0, 0.8, side) * pow(1.0 - UV.y, 1.3);
}
"""

const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform vec3 tone : source_color;
uniform float power = 0.3;
void fragment() {
	float f = abs(dot(NORMAL, VIEW));
	ALBEDO = tone * power * f * f * (0.12 + 0.88 * pow(1.0 - UV.y * 1.0, 1.4));
}
"""

const BIRD := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 tone : source_color;
uniform vec3 air : source_color;
void vertex() {
	float beat = sin(TIME * 9.0 * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x * 40.0) * smoothstep(-0.5, 0.4, sin(TIME * 0.8 + INSTANCE_CUSTOM.x * 30.0));
	VERTEX.y += abs(VERTEX.x) * (0.18 + 0.55 * beat) - 0.1 * beat;
}
void fragment() { ALBEDO = mix(tone, air, 0.18); }
"""

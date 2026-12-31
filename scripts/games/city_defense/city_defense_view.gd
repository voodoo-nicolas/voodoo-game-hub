extends Control

## What City Defense RELOADED looks like (owner 2026-12-30, "make the graphics better"): the town, sky,
## planes, guns, bombs, fire and smoke, drawn from pictures rendered out of our own 3D models
## (tools/city_defense_art, games/city_defense/art). Rules and taps stay in the engine and the screen.
## Layers, back to front: sky (a shader painted once per town: every frame it cost 10 ms on the owner's PC) > back (clouds, searchlights, town) > water (shader) > lights (added
## light: windows, lamps) > mid (fires, guns, planes) > glow (added light: bursts, flames) > top (bars, text).
## Round 2 (v24): the scene fills the whole screen behind the bars (`bleed`), clouds have their own shader layer,
## bursts light the town (`_lit`), smoke trails are ribbons (`_ribbons`), a boss breaks in two, lightning in mission 4.

const Data = preload("res://scripts/games/city_defense/city_defense_art_data.gd")
const War = preload("res://scripts/games/city_defense/city_defense_art_war.gd")   # the harder game: five planes, six bosses, towns 7-12
const HomeKit = preload("res://scripts/games/city_defense/home_kit.gd")
const RlEngine = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")
const ART := "res://games/city_defense/art/"
const WIDE := 1792.0     # the town picture in game units; its ground line sits UP under its top edge
const UP := 560.0
const TALL := 656.0
const COIN := Color("ffcf3a")

## Sky colours (top to horizon), stars 0-1, the sun or moon (place 0-1 across, height over the ground, radius), clouds.
const SKY := [
	{"c": ["2d2a5c", "7a4a78", "dd7d5c", "ffd08a"], "stars": 0.25, "orb": [0.70, 128.0, 40.0, "fff0c4", 1.0], "cloud": "ffe0b4", "belly": "8a4a66", "cloud_a": 0.96, "deck": 0.75, "deck_c": "ffb27c", "rays": 0.38},
	{"c": ["1b1a42", "4b2f66", "a3506e", "f0986a"], "stars": 0.6, "orb": [0.24, 96.0, 34.0, "ffc890", 0.9], "cloud": "ffb08c", "belly": "4a2a5c", "cloud_a": 0.92, "deck": 0.8, "deck_c": "ff8f78", "rays": 0.4},
	{"c": ["040818", "0b1638", "1b2a60", "3a4688"], "stars": 1.0, "orb": [0.2, -1.0, 27.0, "f4f0dc", 0.55], "cloud": "8c9ad8", "belly": "16204a", "cloud_a": 0.72, "deck": 0.35, "deck_c": "4a5ca8", "milky": 0.8},
	{"c": ["05030f", "120a30", "2f1250", "6a2470"], "stars": 0.5, "orb": [0.8, -1.0, 0.0, "ffffff", 0.0], "cloud": "b45cd8", "belly": "1e0c3c", "cloud_a": 0.78, "deck": 0.8, "deck_c": "8a2fa8"},
	{"c": ["040a18", "0a1f3e", "1c4468", "3f769c"], "stars": 0.9, "orb": [0.78, -1.0, 33.0, "f6f3e2", 0.7], "cloud": "b8d4ec", "belly": "17324e", "cloud_a": 0.75, "deck": 0.4, "deck_c": "5a8cb4", "milky": 1.0},
	{"c": ["150812", "441422", "9a2f24", "ee7a3c"], "stars": 0.15, "orb": [0.30, 150.0, 58.0, "ffb27a", 0.8], "cloud": "e0683c", "belly": "2a0e18", "cloud_a": 0.95, "deck": 1.0, "deck_c": "ff7a3c", "rays": 0.35},
	# Missions 7-12 (owner 2026-12-30: "more levels"): desert, snow, volcano, airport, launch coast, the last city.
	{"c": ["3a6aa8", "7aa4c8", "ecca98", "ffdf9a"], "stars": 0.0, "orb": [0.74, 170.0, 36.0, "fff4d0", 1.0], "cloud": "fff0d8", "belly": "b8927a", "cloud_a": 0.8, "deck": 0.35, "deck_c": "ffe0b0", "rays": 0.4},
	{"c": ["38589a", "7894cc", "c4c2e2", "f4cfca"], "stars": 0.1, "orb": [0.2, 250.0, 30.0, "fff0e6", 0.8], "cloud": "ffffff", "belly": "8498c4", "cloud_a": 0.9, "deck": 0.5, "deck_c": "ffe4e0", "rays": 0.25},
	{"c": ["0c0614", "2c0e20", "6a1c20", "c8481e"], "stars": 0.35, "orb": [0.62, -1.0, 0.0, "ffffff", 0.0], "cloud": "b04a30", "belly": "1c0c16", "cloud_a": 0.95, "deck": 1.0, "deck_c": "d8502a"},
	{"c": ["050818", "101a44", "26357a", "5a64b0"], "stars": 0.9, "orb": [0.82, -1.0, 26.0, "f2f0e0", 0.5], "cloud": "8a9ae0", "belly": "18204c", "cloud_a": 0.7, "deck": 0.4, "deck_c": "5a68b8", "milky": 0.5},
	{"c": ["061218", "0e3038", "1f5a60", "5a9a90"], "stars": 0.2, "orb": [0.3, -1.0, 0.0, "ffffff", 0.0], "cloud": "9fd0c8", "belly": "12282e", "cloud_a": 0.95, "deck": 1.0, "deck_c": "6aa8a0"},
	{"c": ["16264a", "3a4a80", "c07a5a", "ffcf7a"], "stars": 0.4, "orb": [0.5, 190.0, 54.0, "fff0c0", 1.0], "cloud": "ffc890", "belly": "4a3c5c", "cloud_a": 0.92, "deck": 0.7, "deck_c": "ffb070", "rays": 0.5},
]
## What the air does over each mission (index), and which skies have a moon, searchlights, lightning, chimneys.
const WEATHER := {3: "rain", 5: "embers", 7: "snow", 8: "embers", 10: "rain"}
const MOON := [2, 4, 9]
const BEAMS := [2, 3, 5, 9, 11]
const STORM := [3, 10]
const CHIMNEYS := [0, 1, 7]
## Water or a wet road in front: how far under the ground line it starts, how strong, its colour, how lively.
const WATER := {2: [21.0, 1.0, "0a1430", 1.0], 3: [6.0, 0.34, "0a0618", 0.35], 4: [23.0, 1.0, "08192e", 1.3],
	8: [24.0, 1.0, "1a0c18", 1.0], 10: [24.0, 1.0, "08222a", 1.5]}
## Daylight on the planes and guns of each mission.
const TINT := [Color(1.0, 0.94, 0.86), Color(0.98, 0.87, 0.86), Color(0.80, 0.86, 1.0), Color(0.88, 0.84, 1.0), Color(0.84, 0.92, 1.0), Color(1.0, 0.86, 0.80),
	Color(1.0, 0.95, 0.86), Color(0.96, 0.97, 1.0), Color(1.0, 0.84, 0.80), Color(0.84, 0.88, 1.0), Color(0.86, 0.97, 0.96), Color(1.0, 0.92, 0.84)]
const LIGHTS := [0.55, 0.55, 0.62, 0.62, 0.62, 0.55, 0.45, 0.45, 0.7, 0.62, 0.6, 0.55]
## How each plane was photographed (yaw, seen from below, in degrees), its propellers [x, y, z, radius] and jets.
const POSE := {"duster": [-20.0, 18.0], "fighter": [-16.0, 24.0], "bomber": [-16.0, 24.0], "heli": [-18.0, 12.0], "jet": [-14.0, 26.0], "stealth": [-18.0, 28.0],
	"jammer": [-18.0, 20.0], "ironclad": [-16.0, 24.0], "ace": [-14.0, 26.0], "diver": [-18.0, 24.0], "hive": [-16.0, 16.0]}
const PROPS := {"duster": [[2.15, 0, 0, 1.25]], "fighter": [[2.0, 0, 0, 1.15]], "bomber": [[2.05, 0.1, 1.5, 0.95], [1.75, 0.17, 2.9, 0.95], [2.05, 0.1, -1.5, 0.95], [1.75, 0.17, -2.9, 0.95]],
	"jammer": [[1.6, 0.42, 1.7, 0.95], [1.6, 0.42, -1.7, 0.95]], "ace": [[2.3, 0, 0, 1.05]], "diver": [[2.05, -0.12, 0, 1.15]],
	"ironclad": [[2.2, 0.08, 1.6, 0.95], [1.9, 0.16, 3.1, 0.9], [2.2, 0.08, -1.6, 0.95], [1.9, 0.16, -3.1, 0.9]]}
## Rotors that lie flat (the hive): [x, y, z, radius].
const ROTORS := {"hive": [[-2.9, 1.75, 2.0, 1.5], [2.7, 1.75, 2.0, 1.5], [-2.9, 1.75, -2.0, 1.5], [2.7, 1.75, -2.0, 1.5]]}
## Where a boss's engines burn, and in what light, where it is not the usual orange.
const BOSS_FIRE := {"iceclad": Color(0.4, 0.8, 1.0), "leviathan": Color(0.35, 1.0, 0.8), "stormcrown": Color(0.7, 0.5, 1.0)}

const FLY := 1.28      # planes are drawn a little larger than their hit width, guns than they were modelled
const GUN := 1.2

var rl                       # the RELOADED screen
var engine
var sky: TextureRect
var sky_paint: ColorRect      # paints the sky into sky_port
var sky_port: SubViewport
var stars: Array = []        # the few that twinkle: Vector3(x, y, size)
var cloud_layer: Control
var back: Control
var water: ColorRect
var lights: Control
var mid: Control
var glow: Control
var top: Control
var t_sprites: Texture2D
var t_war: Texture2D
var t_fx: Texture2D
var t_clouds: Texture2D
var t_town: Texture2D
var t_lights: Texture2D
var t_boss: Texture2D
var loaded := -1             # the mission whose town is loaded
var k := 1.0                 # picture units -> game units
var origin := Vector2.ZERO   # the picture's top left
var roofs: Array = []        # Vector2(x, roof y): the engine puts its rooftop pads on some
var spots := {}
var anim := 0.0
var shake := Vector2.ZERO
var bleed := Rect2(0, 0, 720, 1280)   # the whole screen seen from here: the scene runs on behind the bars
var trails: Array = []       # ribbons of smoke or light {"of" (what flies), "pts": [Vector3(x, y, age)], "life", "a", "b", "c", "hot"}
var shards: Array = []       # dark pieces of what blew up {"p", "v", "t", "life", "r", "w", "s"}
var roofs_lit: Array = []    # the roofs that burn, worked out once a frame
var flash := 0.0             # the whole sky lights up for a moment (a boss blows up)
var bolt: Array = []         # the lightning's way down, in mission 4
var bolt_t := 9.0            # < 0 = seconds until the next one, else its age
var calm := false            # Options > Reduce motion: no shaking, fewer sparks
var puffs: Array = []        # smoke {"p", "v", "t", "life", "a", "b" (sizes), "c", "r", "w", "n"}
var sparks: Array = []       # {"p", "v", "t", "life", "c", "g"}
var bursts: Array = []       # bursts that only show {"p", "t", "dur", "r", "c"} (t < 0 = waits)
var wrecks: Array = []       # planes going down {"n", "p", "v", "t", "life", "a", "w", "flip", "boss"}
var aims := {}               # pad -> the gun's angle on screen
var was_reload := {}         # pad -> reload last frame (a jump = it fired)
var ruined := {}             # pad -> seconds of rubble left
var fire_t := 0.0
var rng := RandomNumberGenerator.new()

const SKY_SHADER := "shader_type canvas_item;
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform vec3 c3 : source_color;
uniform vec2 size = vec2(720.0, 1000.0); uniform float ground = 900.0; uniform float stars = 0.5;
uniform vec2 orb; uniform float orb_r = 30.0; uniform vec3 orb_c : source_color; uniform float halo = 1.0; uniform float moon = 0.0;
uniform float deck = 0.5; uniform vec3 deck_c : source_color; uniform float rays = 0.0; uniform float milky = 0.0; uniform float seed = 0.0;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * n(p); p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 11.7; a *= 0.5; } return v; }
void fragment() {
	vec2 p = UV * size;
	float t = clamp(p.y / ground, 0.0, 1.0);
	vec3 c = mix(c0, c1, smoothstep(0.0, 0.38, t));
	c = mix(c, c2, smoothstep(0.3, 0.74, t));
	c = mix(c, c3, smoothstep(0.62, 1.0, t));
	vec2 w = p / 520.0 + seed;
	float veil = 0.0;
	if (milky > 0.0) {
		float along = (p.x - size.x * 0.5) * 0.45 + (p.y - ground * 0.3);
		float band = exp(-pow(along / (170.0 + 90.0 * fbm(w * 2.0)), 2.0));
		float dust = fbm(w * 5.0 + fbm(w * 3.0) * 1.5);
		veil = band * smoothstep(0.2, 0.75, dust) * milky;
		c += (c3 * 0.55 + vec3(0.05, 0.04, 0.09)) * veil * (1.0 - t);
	}
	for (int k = 0; k < 2; k++) {
		float g = k == 0 ? 23.0 : 11.0;
		vec2 cell = floor(p / g) + float(k) * 91.0;
		float a = h(cell);
		vec2 sp = (floor(p / g) + 0.15 + 0.7 * vec2(h(cell + 7.0), h(cell + 13.0))) * g;
		float big = (k == 0 ? 0.7 : 0.45) + (k == 0 ? 1.1 : 0.5) * h(cell + 3.0);
		float star = step(k == 0 ? 0.55 : 0.75 - 0.5 * veil, a) * smoothstep(big, 0.2, distance(p, sp)) * (0.35 + 0.65 * h(cell + 29.0)) * (k == 0 ? 1.0 : 0.6);
		c += star * stars * mix(vec3(1.0, 0.9, 0.8), vec3(0.8, 0.9, 1.0), h(cell + 41.0)) * (1.0 - smoothstep(0.25, 0.8, t));
	}
	float d = distance(p, orb);
	float near = halo > 0.0 ? exp(-d / (orb_r * 9.0)) : 0.0;
	vec2 q = vec2(p.x / 460.0 + p.y / 900.0, p.y / (62.0 + 70.0 * (1.0 - t))) + seed * 3.0;
	float streaks = fbm(q + 0.9 * fbm(w * 1.7));
	float mass = smoothstep(0.42, 0.78, streaks) * smoothstep(0.02, 0.2, t) * (1.0 - smoothstep(0.86, 1.0, t));
	float under = fbm(q + vec2(0.0, 0.22) + 0.9 * fbm(w * 1.7));
	float lit = clamp(0.35 + (streaks - under) * 3.0 + near * 0.9 + 0.35 * t, 0.0, 1.0);
	c = mix(c, mix(c * 0.72, deck_c, lit), mass * deck * 0.62);
	if (halo > 0.0) {
		float ang = atan(p.y - orb.y, p.x - orb.x);
		float ray = smoothstep(0.35, 0.8, n(vec2(ang * 7.0 + seed * 9.0, 1.0)) * 0.6 + n(vec2(ang * 17.0, 5.0)) * 0.4);
		c += orb_c * ray * rays * 0.42 * exp(-d / (orb_r * 11.0));
		c += orb_c * halo * (0.55 * exp(-d / (orb_r * 1.7)) + 0.24 * exp(-d / (orb_r * 6.0))) * (1.0 - 0.45 * mass * deck);
		float face = smoothstep(orb_r + 0.8, orb_r - 0.8, d);
		vec2 m = (p - orb) / orb_r;
		float sea = smoothstep(0.35, 0.05, distance(m, vec2(-0.3, -0.25))) + smoothstep(0.28, 0.05, distance(m, vec2(0.25, 0.1))) + smoothstep(0.2, 0.04, distance(m, vec2(-0.15, 0.45)));
		vec3 f = orb_c * (1.0 - moon * (0.13 * sea + 0.16 * dot(m, m) + 0.1 * (fbm(m * 5.0) - 0.5)));
		c = mix(c, mix(max(c * 1.08, orb_c), f, moon), face);
	}
	COLOR = vec4(c + (h(p) - 0.5) / 160.0, 1.0);
}"
## Clouds: how much light a spot gets (grey in the picture) turned into the lit and the shaded colour of the hour;
## thin edges let the sun or moon through. The colour of a cloud = its light from a flash (rgb) and how solid (a).
const CLOUD_SHADER := "shader_type canvas_item;
uniform vec3 lit : source_color; uniform vec3 belly : source_color; uniform vec2 orb; uniform float reach = 300.0; uniform float rim = 0.6;
varying vec4 tone; varying vec2 at;
void vertex() { tone = COLOR; at = VERTEX; }
void fragment() {
	vec4 q = texture(TEXTURE, UV);
	float l = smoothstep(0.18, 0.86, q.r);
	float near = exp(-distance(at, orb) / reach);
	vec3 c = mix(belly, lit, l * (0.72 + 0.5 * near));
	c += lit * rim * near * smoothstep(0.02, 0.35, q.a) * (1.0 - smoothstep(0.35, 0.95, q.a));
	COLOR = vec4(c + tone.rgb * (0.35 + 0.65 * l), q.a * tone.a);
}"
## The town upside down in the water, broken up by ripples; far water lighter, near water darker.
const WATER_SHADER := "shader_type canvas_item;
uniform sampler2D town : filter_linear, repeat_disable; uniform sampler2D lamps : filter_linear, repeat_disable;
uniform vec4 pic; uniform vec2 size; uniform float line; uniform vec3 deep : source_color; uniform vec3 air : source_color;
uniform float power = 1.0; uniform float wave = 1.0; uniform float lamp_k = 0.6;
void fragment() {
	vec2 p = UV * size;
	float d = p.y / size.y;
	float rip = sin(p.y * (0.9 - 0.5 * d) + TIME * 2.1) * 0.6 + sin(p.x * 0.045 + p.y * 0.35 - TIME * 1.4) * 0.8 + sin(p.x * 0.021 - TIME * 0.7 + p.y * 0.9) * 0.6;
	vec2 q = vec2(p.x + rip * wave * (1.5 + 7.0 * d), line - 4.0 - p.y * 3.4 + rip * wave * 3.0 * d);
	vec2 uv = (q - pic.xy) / pic.zw;
	vec4 a = texture(town, uv);
	vec3 l = texture(lamps, uv).rgb * lamp_k * 1.5;
	vec3 c = mix(air * (0.75 - 0.35 * d), a.rgb * 0.62, a.a) + l;
	c = mix(c, deep, 0.28 + 0.42 * d);
	float glint = smoothstep(1.35, 1.9, rip + 0.35 * sin(p.x * 0.13 + TIME * 2.0));
	c += (air * 0.5 + l) * glint * 0.35 * wave;
	COLOR = vec4(c, power * smoothstep(0.0, 0.05, d) * (power > 0.99 ? 1.0 : 1.0 - 0.7 * d));
}"

func _init(screen) -> void:
	rl = screen
	engine = screen.engine

func _ready() -> void:
	# set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # the screen places it (_fit_view)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t_sprites = _pic("sprites")
	t_war = _pic("war")
	t_fx = _pic("fx")
	t_clouds = _pic("clouds")
	sky_port = SubViewport.new()
	sky_port.disable_3d = true
	sky_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sky_port)
	sky_paint = _shaded(SKY_SHADER, sky_port)
	sky = TextureRect.new()
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.texture = sky_port.get_texture()
	add_child(sky)
	cloud_layer = _layer(_draw_clouds)
	var cm := ShaderMaterial.new()
	cm.shader = Shader.new()
	cm.shader.code = CLOUD_SHADER
	cloud_layer.material = cm
	back = _layer(_draw_back)
	water = _shaded(WATER_SHADER)
	lights = _layer(_draw_lights, true)
	mid = _layer(_draw_mid)
	glow = _layer(_draw_glow, true)
	top = _layer(_draw_top)

func _pic(n: String) -> Texture2D:
	return load(ART + n + ".webp") as Texture2D

func _shaded(code: String, into: Node = self) -> ColorRect:
	var c := ColorRect.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	c.material = m
	into.add_child(c)
	return c

func _layer(f: Callable, added := false) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if added:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		c.material = m
	c.draw.connect(f)
	add_child(c)
	return c

# ---------- the town ----------

## Where the picture lies in a window of this size: [scale, top left, roofs, spots]. No pictures needed (tests).
static func lay_out(m: int, s: Vector2, ground: float) -> Array:
	var kk := maxf(clampf(ground / 620.0, 1.0, 1.3), (s.x + 24.0) / WIDE)   # 24: the scene is a little wider than the battlefield, and shakes
	var o := Vector2(s.x * 0.5 - WIDE * kk * 0.5, ground - UP * kk)
	var sp := {}
	var all: Dictionary = Data.SPOTS[m] if m < Data.SPOTS.size() else War.SPOTS[m - Data.SPOTS.size()]
	for n in all:
		sp[n] = []
		for q in all[n]:
			sp[n].append(Vector2(s.x * 0.5 + float(q[0]) * kk, ground - float(q[1]) * kk))
	return [kk, o, sp["roofs"], sp]

## The share of a town's picture that is empty air at its top.
static func air(m: int) -> float:
	return float(Data.TOPS[m] if m < Data.TOPS.size() else War.TOPS[m - Data.TOPS.size()])

static func boss_cut(kind: String) -> Array:
	return Data.BOSS[kind] if Data.BOSS.has(kind) else War.BOSS[kind]

func set_town(m: int, s: Vector2, ground: float) -> void:
	var up := -bleed.position.y      # how far the scene runs on above, beside and below the battlefield
	var side := -bleed.position.x
	var l := lay_out(m, s, ground)
	k = l[0]
	origin = l[1]
	roofs = l[2]
	spots = l[3]
	if loaded != m:
		loaded = m
		t_town = _pic("city%d" % m)
		t_lights = _pic("city%d_light" % m)
		t_boss = _pic("boss_" + str(RlEngine.MISSIONS[m].boss))
	var st := get_node_or_null("/root/Settings")
	calm = st != null and bool(st.get("reduce_motion"))
	var d: Dictionary = SKY[m]
	sky.position = bleed.position
	sky.size = Vector2(bleed.size.x, up + ground + 8.0)
	var dots: float = clampf(get_viewport().get_screen_transform().get_scale().x, 1.0, 2.0) if is_inside_tree() else 1.0
	sky_port.size = Vector2i((sky.size * dots).ceil())
	sky_paint.size = Vector2(sky_port.size)
	sky_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	stars.clear()
	var sr := RandomNumberGenerator.new()
	sr.seed = 40 + m
	for i in int(14.0 * float(d.stars)):
		stars.append(Vector3(sr.randf() * s.x, sr.randf() * ground * 0.45 - up * 0.5, sr.randf_range(7.0, 13.0)))
	var sm: ShaderMaterial = sky_paint.material
	for i in 4:
		sm.set_shader_parameter("c%d" % i, Color(d.c[i]))
	var orb: Array = d.orb
	sm.set_shader_parameter("size", sky.size)
	sm.set_shader_parameter("ground", ground + up)
	sm.set_shader_parameter("stars", d.stars)
	var orb_at := Vector2(s.x * float(orb[0]), ground - float(orb[1]) * k if float(orb[1]) > 0.0 else ground * 0.2 + 12.0)
	sm.set_shader_parameter("orb", orb_at + Vector2(side, up))
	sm.set_shader_parameter("deck", d.deck)
	sm.set_shader_parameter("deck_c", Color(d.deck_c))
	sm.set_shader_parameter("rays", d.get("rays", 0.0))
	sm.set_shader_parameter("milky", d.get("milky", 0.0))
	sm.set_shader_parameter("seed", float(m) * 3.7)
	var cm: ShaderMaterial = cloud_layer.material
	cm.set_shader_parameter("lit", Color(d.cloud))
	cm.set_shader_parameter("belly", Color(d.belly))
	cm.set_shader_parameter("orb", orb_at)
	cm.set_shader_parameter("reach", 300.0 * k)
	cm.set_shader_parameter("rim", 0.7 * float(orb[4]))
	sm.set_shader_parameter("orb_r", maxf(1.0, float(orb[2])))
	sm.set_shader_parameter("orb_c", Color(orb[3]))
	sm.set_shader_parameter("halo", orb[4])
	sm.set_shader_parameter("moon", 1.0 if m in MOON else 0.0)
	water.visible = WATER.has(m)
	if water.visible:
		var w: Array = WATER[m]
		var y := ground + float(w[0]) * k
		water.position = Vector2(-side, y)
		water.size = Vector2(bleed.size.x, maxf(4.0, bleed.end.y - y))
		var wm: ShaderMaterial = water.material
		wm.set_shader_parameter("town", t_town)
		wm.set_shader_parameter("lamps", t_lights)
		wm.set_shader_parameter("pic", Vector4(origin.x + side, origin.y, WIDE * k, TALL * k))
		wm.set_shader_parameter("size", water.size)
		wm.set_shader_parameter("line", ground + 8.0)
		wm.set_shader_parameter("power", w[1])
		wm.set_shader_parameter("deep", Color(w[2]))
		wm.set_shader_parameter("wave", w[3])
		wm.set_shader_parameter("air", Color(d.c[3]))
	redraw()

## A mission starts: nothing left over from the last one.
func clear() -> void:
	puffs.clear()
	sparks.clear()
	bursts.clear()
	wrecks.clear()
	aims.clear()
	was_reload.clear()
	ruined.clear()
	trails.clear()
	shards.clear()
	flash = 0.0
	bolt.clear()
	bolt_t = -rng.randf_range(4.0, 8.0)

func redraw() -> void:
	for c in [cloud_layer, back, lights, mid, glow, top]:
		c.queue_redraw()

# ---------- what happens (particles) ----------

func puff(p: Vector2, v: Vector2, life: float, a: float, b: float, c: Color) -> void:
	if puffs.size() < (50 if calm else 130):
		puffs.append({"p": p, "v": v, "t": 0.0, "life": life, "a": a, "b": b, "c": c, "r": rng.randf() * TAU, "w": rng.randf_range(-0.5, 0.5), "n": "smoke%d" % rng.randi_range(0, 3)})

func spray(p: Vector2, n: int, speed: float, c: Color, up := 0.0, life := 0.7) -> void:
	for i in (n / 3 if calm else n):
		if sparks.size() > 150:
			return
		var v := Vector2.from_angle(rng.randf() * TAU) * speed * rng.randf_range(0.3, 1.0) - Vector2(0, up)
		sparks.append({"p": p, "v": v, "t": 0.0, "life": life * rng.randf_range(0.5, 1.0), "c": c, "g": 220.0})

func burst(p: Vector2, r: float, c: Color, dur := 0.7, wait := 0.0) -> void:
	bursts.append({"p": p, "t": -wait, "dur": dur, "r": r, "c": c})

## Dark pieces that tumble out of a burst.
func debris(p: Vector2, n: int, speed: float, big: float, up := 40.0) -> void:
	for i in (n / 3 if calm else n):
		if shards.size() > 60:
			return
		shards.append({"p": p, "v": Vector2.from_angle(rng.randf() * TAU) * speed * rng.randf_range(0.4, 1.0) - Vector2(0, up), "t": 0.0,
			"life": rng.randf_range(0.7, 1.4), "r": rng.randf() * TAU, "w": rng.randf_range(-9.0, 9.0), "s": big * rng.randf_range(0.5, 1.2)})

## One engine event; `before` = the planes as they flew before this step.
func event(e: Array, before: Array) -> void:
	match e[0]:
		"boom":
			spray(e[1], 12 if e[2] else 5, 210.0 if e[2] else 130.0, Color(1.0, 0.8, 0.45))
			if e[2]:
				debris(e[1], 4, 150.0, 5.0)
		"clink":                                             # a light shell off steel plate
			spray(e[1], 6, 150.0, Color(0.85, 0.92, 1.0), 30.0, 0.35)
		"plane_down":
			for p in before:
				if p.hp <= 0 and p.p == e[2]:
					_wreck(p)
					break
		"hit":
			var at: Vector2 = e[1]
			spray(at, 14, 190.0, Color(1.0, 0.62, 0.25), 130.0, 0.9)
			debris(at, 5, 170.0, 5.0, 150.0)
			for i in 4:
				puff(at + Vector2(rng.randf_range(-16, 16), -6), Vector2(rng.randf_range(-26, 26), rng.randf_range(-70, -30)), 1.7, 26, 74, Color(0.24, 0.2, 0.19, 0.75))
		"lost_building":
			ruined[e[1]] = 7.0
			var s: Dictionary = engine.slots[e[1]]
			var q := Vector2(float(s.x), engine.base_y(s) - 16.0)
			for i in 4:
				burst(q + Vector2(rng.randf_range(-22, 22), rng.randf_range(-20, 10)), 44.0, Color(1.0, 0.55, 0.2), 0.7, i * 0.12)
			spray(q, 26, 260.0, Color(1.0, 0.7, 0.35), 120.0, 1.1)
			debris(q, 10, 220.0, 7.0, 160.0)
			for i in 6:
				puff(q, Vector2(rng.randf_range(-50, 50), rng.randf_range(-90, -20)), 2.4, 34, 100, Color(0.2, 0.18, 0.18, 0.8))

func _wreck(p: Dictionary) -> void:
	var boss: bool = p.boss
	var sp: float = float((RlEngine.BOSSES[p.kind] if boss else RlEngine.PLANES[p.kind]).speed) * engine.speed_k()
	wrecks.append({"n": p.kind, "p": p.p, "v": Vector2(float(p.dir) * sp * 0.8, 10.0), "t": 0.0, "life": 2.6 if boss else 1.25, "a": 0.0,
		"w": float(p.dir) * (0.12 if boss else rng.randf_range(0.7, 1.8)), "flip": int(p.dir) < 0, "boss": boss, "smoke": 0.0})
	if boss:
		for i in 16:
			burst(p.p + Vector2(rng.randf_range(-0.45, 0.45) * float(p.w), rng.randf_range(-26, 26) + i * 3.0), rng.randf_range(40, 86), Color(1.0, 0.6, 0.25), 0.8, i * 0.12)
		spray(p.p, 60, 380.0, Color(1.0, 0.8, 0.5), 60.0, 1.6)
		debris(p.p, 34, 320.0, 8.0, 60.0)
		bursts.append({"p": p.p, "t": 0.0, "dur": 0.9, "r": 300.0, "c": Color(1.0, 0.75, 0.45), "wave": true})
		flash = 0.0 if calm else 1.0

func step(dt: float) -> void:
	if loaded < 0:
		return   # the first frame, before the window has a size
	anim += dt
	fire_t += dt
	roofs_lit = _burning_roofs()
	var live: Array = []
	for q in puffs:
		q.t += dt
		q.p += q.v * dt
		q.v *= 1.0 - 0.7 * dt
		q.r += q.w * dt
		if q.t < q.life:
			live.append(q)
	puffs = live
	live = []
	for q in sparks:
		q.t += dt
		q.v.y += q.g * dt
		q.v *= 1.0 - 1.1 * dt
		q.p += q.v * dt
		if q.t < q.life and q.p.y < engine.ground + 6.0:
			live.append(q)
	sparks = live
	live = []
	for q in bursts:
		q.t += dt
		if q.t < q.dur:
			live.append(q)
	bursts = live
	live = []
	for q in wrecks:
		q.t += dt
		q.v.y += (60.0 if q.boss else 190.0) * dt
		q.p += q.v * dt
		q.a += q.w * dt
		q.smoke -= dt
		if q.smoke <= 0.0:
			q.smoke = 0.07 if q.boss else 0.13
			var j := Vector2(rng.randf_range(-60, 60), rng.randf_range(-14, 14)) if q.boss else Vector2.ZERO
			puff(q.p + j, Vector2(0, -16), 1.3, 14.0 if not q.boss else 40.0, 40.0 if not q.boss else 100.0, Color(0.16, 0.14, 0.15, 0.7))
		if q.t < q.life and q.p.y < engine.ground - 8.0:
			live.append(q)
		else:
			burst(Vector2(q.p.x, minf(q.p.y, engine.ground - 10.0)), 110.0 if q.boss else 24.0, Color(1.0, 0.6, 0.25), 0.6)
	wrecks = live
	live = []
	for q in shards:
		q.t += dt
		q.v.y += 260.0 * dt
		q.p += q.v * dt
		q.r += q.w * dt
		if q.t < q.life and q.p.y < engine.ground + 4.0:
			live.append(q)
	shards = live
	flash = maxf(0.0, flash - dt * 1.8)
	_step_trails(dt)
	if engine.mission in STORM and not calm:
		bolt_t += dt
		if bolt_t >= 0.0 and bolt.is_empty():
			_new_bolt()
		elif bolt_t > 0.55:
			bolt.clear()
			bolt_t = -rng.randf_range(7.0, 14.0)
	for i in ruined.keys():
		ruined[i] -= dt
		if ruined[i] <= 0.0:
			ruined.erase(i)
	for b in engine.blasts:             # smoke hangs where a burst was
		if not b.has("seen"):
			b["seen"] = true
			var big: bool = float(b.r) > 30.0
			for i in 2 if big else 1:
				puff(b.p + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * float(b.r), Vector2(rng.randf_range(-8, 8), -12), 1.5, float(b.r) * 0.7, float(b.r) * 1.7, Color(0.3, 0.29, 0.32, 0.34))
	if fire_t > 0.22:                    # smoke from fires, burning roofs, chimneys, a hurt boss
		fire_t = 0.0
		for f in engine.fires:
			puff(Vector2(f.x + rng.randf_range(-8, 8), engine.ground - 18.0 - float(f.size) * 2.0), Vector2(rng.randf_range(4, 16), rng.randf_range(-46, -30)), 2.0, 14.0 + float(f.size), 50.0 + float(f.size) * 3.0, Color(0.17, 0.15, 0.16, 0.55))
		for p in roofs_lit:
			if rng.randf() < 0.5:
				puff(p + Vector2(0, -14), Vector2(rng.randf_range(6, 20), rng.randf_range(-40, -26)), 3.0, 16, 80, Color(0.15, 0.13, 0.15, 0.5))
		if engine.mission == 8:            # the volcano smokes, and throws sparks now and then
			for c8 in spots.smoke:
				if rng.randf() < 0.5:
					puff(c8 + Vector2(rng.randf_range(-14, 14), 0) * k, Vector2(rng.randf_range(4, 22), rng.randf_range(-44, -26)), 3.4, 26.0 * k, 110.0 * k, Color(0.16, 0.1, 0.12, 0.5))
			if rng.randf() < 0.12 and not spots.smoke.is_empty():
				spray(spots.smoke[0], 12, 130.0 * k, Color(1.0, 0.6, 0.2), 120.0, 1.6)
		if engine.mission in CHIMNEYS and rng.randf() < 0.5 and not spots.smoke.is_empty():
			var c: Vector2 = spots.smoke[rng.randi_range(0, spots.smoke.size() - 1)]
			if c.x > 0.0 and c.x < size.x:
				puff(c, Vector2(9, -18), 3.0, 7, 30, Color(0.9, 0.86, 0.86, 0.3))
		if engine.boss_ref != null:
			var b2: Dictionary = engine.boss_ref
			var hurt := 1.0 - float(b2.hp) / float(b2.max)
			if hurt > 0.35 and rng.randf() < hurt:
				puff(b2.p + Vector2(rng.randf_range(-0.3, 0.3) * float(b2.w), rng.randf_range(-16, 8)), Vector2(-float(b2.dir) * 26.0, -26), 1.8, 18, 70, Color(0.16, 0.14, 0.15, 0.6))
	_aim_guns(dt)

## Every missile, shell and falling plane draws a ribbon behind it; the ribbon outlives it for a moment.
func _step_trails(dt: float) -> void:
	for m in engine.projs:
		if m.kind in ["missile", "rocket", "homing"]:
			_follow(m, m.p - m.v.normalized() * 14.0, 1.1, 5.0, 20.0, Color(0.95, 0.72, 0.92, 0.5) if m.kind == "homing" else Color(0.92, 0.90, 0.92, 0.5), false)
	for m in engine.sams:
		_follow(m, m.p - m.v.normalized() * 14.0, 1.2, 5.0, 20.0, Color(0.92, 1.0, 0.9, 0.5), false)
	for m in engine.shells:
		_follow(m, m.p, 0.32, 9.0, 1.0, Color(rl.burst, 0.55), true)
	for q in wrecks:
		if not q.boss:
			_follow(q, q.p, 1.5, 12.0, 34.0, Color(0.14, 0.12, 0.13, 0.75), false)
	var live: Array = []
	for r in trails:
		for i in r.pts.size():
			r.pts[i].z += dt
		while not r.pts.is_empty() and r.pts[0].z > r.life:
			r.pts.remove_at(0)
		if not r.pts.is_empty():
			live.append(r)
	trails = live

func _follow(m: Dictionary, p: Vector2, life: float, a: float, b: float, c: Color, hot: bool) -> void:
	var r = m.get("trail")
	if r == null:
		r = {"pts": [], "life": life, "a": a, "b": b, "c": c, "hot": hot}
		m["trail"] = r
		trails.append(r)
	elif r.pts.is_empty():
		return
	if r.pts.size() < 2 or Vector2(r.pts[-2].x, r.pts[-2].y).distance_squared_to(p) > 100.0:
		r.pts.append(Vector3(p.x, p.y, 0.0))
	else:
		r.pts[-1] = Vector3(p.x, p.y, 0.0)     # the newest point rides along

## Lightning: a crooked way from the clouds down behind the towers.
func _new_bolt() -> void:
	bolt_t = 0.0
	var p := Vector2(size.x * rng.randf_range(0.1, 0.9), bleed.position.y)
	var way := PackedVector2Array([p])
	while p.y < engine.ground * 0.72:
		p += Vector2(rng.randf_range(-34.0, 34.0), rng.randf_range(20.0, 46.0))
		way.append(p)
	bolt = [way]
	for i in 2:                                  # two arms
		var j := rng.randi_range(2, maxi(3, way.size() - 6))
		var q := way[mini(j, way.size() - 1)]
		var arm := PackedVector2Array([q])
		var lean := rng.randf_range(18.0, 34.0) * (1.0 if i == 0 else -1.0)
		for n in rng.randi_range(3, 6):
			q += Vector2(lean + rng.randf_range(-16.0, 16.0), rng.randf_range(12.0, 32.0))
			arm.append(q)
		bolt.append(arm)

func _bolt_light() -> float:
	return 0.0 if bolt.is_empty() else clampf(1.0 - bolt_t / 0.55, 0.0, 1.0)

## The guns turn smoothly, and flash when they fire (the engine only keeps where they aim).
func _aim_guns(dt: float) -> void:
	for i in engine.slots.size():
		var s: Dictionary = engine.slots[i]
		if s.kind == "":
			aims.erase(i)
			was_reload.erase(i)
			continue
		var a: Vector2 = s.aim
		if a.y > -0.2:
			a = Vector2(signf(a.x) * 0.98, -0.2)
		var now: float = float(s.get("mg", 0.0)) if s.kind == "tower" else float(s.reload)
		var shot: bool = now > float(was_reload.get(i, now)) + 0.02
		was_reload[i] = now
		var want := Vector2(0, -1).angle_to(a)
		aims[i] = want if shot else lerp_angle(float(aims.get(i, 0.0)), want, minf(1.0, dt * 14.0))
		if shot and s.kind in ["cannon", "auto", "flak", "tower"]:
			var at := _muzzle(s, i)
			bursts.append({"p": at, "t": 0.0, "dur": 0.13, "r": {"cannon": 20.0, "auto": 13.0, "flak": 13.0, "tower": 8.0}[s.kind], "c": Color(1.0, 0.82, 0.45), "flash": true})
			if s.kind == "cannon":
				spray(at, 5, 120.0, Color(1.0, 0.8, 0.4), 0.0, 0.3)
				puff(at, a * 26.0, 0.9, 10, 32, Color(0.8, 0.8, 0.82, 0.4))

const PIVOT := {"cannon": 19.0, "auto": 17.0, "flak": 20.0, "tower": 13.0}
const LONG := {"cannon": 30.0, "auto": 30.0, "flak": 31.0, "tower": 25.0}

func _pivot(s: Dictionary) -> Vector2:
	return Vector2(float(s.x), engine.base_y(s) - float(PIVOT[s.kind]) * GUN - (83.0 if s.kind == "tower" and not s.get("fort", false) else 0.0))

func _muzzle(s: Dictionary, i: int) -> Vector2:
	return _pivot(s) + Vector2(0, -1).rotated(float(aims.get(i, 0.0))) * GUN * (float(LONG[s.kind]) + (int(s.lvl) * 2.7 if s.kind == "cannon" else 0.0))

## Roofs that burn as the town is hurt: one more for every bit of health gone.
func _burning_roofs() -> Array:
	var all: Array = spots.get("burn", []) + spots.get("roofs", []) + (spots.get("smoke", []) if engine.mission in CHIMNEYS else [])
	var seen: Array = []
	for p in all:
		if p.x > 20.0 and p.x < size.x - 20.0:
			seen.append(p)
	var hurt: float = 1.0 - float(engine.integrity) / RlEngine.CITY_MAX
	var n := mini(int(hurt * 7.0), seen.size())
	var out: Array = []
	for i in n:
		out.append(seen[(i * 5 + 2) % seen.size()] if seen.size() % 5 != 0 else seen[(i * 3 + 1) % seen.size()])
	return out

# ---------- drawing helpers ----------

func _base(c: CanvasItem) -> void:
	c.draw_set_transform(shake)

func _spr(c: CanvasItem, n: String, p: Vector2, ang := 0.0, sc := 1.0, flip := false, col := Color.WHITE) -> void:
	var war: bool = War.CUTS.has(n)
	var q: Array = War.CUTS[n] if war else Data.CUTS[n]
	var f: float = sc / Data.SMALL
	c.draw_set_transform_matrix(Transform2D(ang, Vector2(-f if flip else f, f), 0.0, p + shake))
	c.draw_texture_rect_region(t_war if war else t_sprites, Rect2(-q[4], -q[5], q[2], q[3]), Rect2(q[0], q[1], q[2], q[3]), col)

func _fx(c: CanvasItem, n: String, p: Vector2, s: Vector2, col: Color, ang := 0.0) -> void:
	var q: Array = Data.FX[n]
	c.draw_set_transform(p + shake, ang)
	c.draw_texture_rect_region(t_fx, Rect2(-s * 0.5, s), Rect2(q[0], q[1], q[2], q[3]), col)

func _light(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	_fx(c, "glow", p, Vector2(r, r) * 2.0, col)

## The town's picture or its lights, only the part on the screen, without the empty air on top.
func _town(c: CanvasItem, t: Texture2D, col: Color) -> void:
	var ts := t.get_size()
	var full := Rect2(origin, Vector2(WIDE, TALL) * k)
	var y := maxf(bleed.position.y - 8.0, full.position.y + full.size.y * air(loaded))
	var r := Rect2(bleed.position.x - 8.0, y, bleed.size.x + 16.0, bleed.end.y + 12.0 - y).intersection(full)
	c.draw_texture_rect_region(t, r, Rect2((r.position - origin) / full.size * ts, r.size / full.size * ts), col)

## Light on the town round a burst: the town's own picture again, added, bright in the middle and gone at the rim.
func _lit(p: Vector2, r: float, col: Color) -> void:
	var full := Rect2(origin, Vector2(WIDE, TALL) * k)
	if p.y + r < full.position.y + full.size.y * air(loaded) or col.a < 0.02:
		return
	var pts := PackedVector2Array([p])
	var cols := PackedColorArray([Color(col.r * col.a, col.g * col.a, col.b * col.a)])
	var idx := PackedInt32Array()
	for ring in 2:                       # two rings: the light falls off softly
		for i in 14:
			pts.append(p + Vector2.from_angle(TAU * i / 14.0) * r * (0.45 if ring == 0 else 1.0))
			cols.append(Color(cols[0] * 0.32, 1.0) if ring == 0 else Color(0, 0, 0))
	for i in 14:
		var j := (i + 1) % 14
		idx.append_array([0, 1 + i, 1 + j, 1 + i, 15 + i, 15 + j, 1 + i, 15 + j, 1 + j])
	var uv := PackedVector2Array()
	for q in pts:
		uv.append((q - origin) / full.size)
	RenderingServer.canvas_item_add_triangle_array(lights.get_canvas_item(), idx, pts, cols, uv, PackedInt32Array(), PackedFloat32Array(), t_town.get_rid())

## All ribbons of a layer in one go: soft across, thinner and paler with age (or: thinner, for light).
func _ribbons(c: CanvasItem, hot: bool) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var g: Array = Data.FX["glow"]
	var ts := t_fx.get_size()
	var u0 := (float(g[0]) + 1.0) / ts.x
	var u1 := (float(g[0]) + float(g[2]) - 1.0) / ts.x
	var v := (float(g[1]) + float(g[3]) * 0.5) / ts.y
	for r in trails:
		if r.hot != hot or r.pts.size() < 2:
			continue
		var n: int = r.pts.size()
		for i in n:
			var q: Vector3 = r.pts[i]
			var a: Vector3 = r.pts[maxi(i - 1, 0)]
			var b: Vector3 = r.pts[mini(i + 1, n - 1)]
			var side := Vector2(a.y - b.y, b.x - a.x).normalized()
			var t: float = clampf(q.z / r.life, 0.0, 1.0)
			var w: float = lerpf(r.a, r.b, sqrt(t))
			if not hot:                      # it curls a little as it ages
				w *= 1.0 + 0.22 * sin(q.x * 0.11 + q.y * 0.13)
			var at := Vector2(q.x, q.y - (0.0 if hot else 10.0 * t))
			var j := pts.size()
			pts.append(at - side * w)
			pts.append(at + side * w)
			uv.append(Vector2(u0, v))
			uv.append(Vector2(u1, v))
			var col := Color(r.c, r.c.a * (1.0 - t) * (1.0 if i > 0 else 0.0))
			cols.append(col)
			cols.append(col)
			if i > 0:
				idx.append_array([j - 2, j - 1, j, j - 1, j + 1, j])
	if idx.is_empty():
		return
	_base(c)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, pts, cols, uv, PackedInt32Array(), PackedFloat32Array(), t_fx.get_rid())

## A spot on a plane's 3D model (1 = 10 units) as an offset on the screen.
static func on_plane(kind: String, v: Vector3, dir: float) -> Vector2:
	var yaw := deg_to_rad(POSE[kind][0])
	var pit := deg_to_rad(POSE[kind][1])
	var x := v.x * cos(yaw) + v.z * sin(yaw)
	var z := -v.x * sin(yaw) + v.z * cos(yaw)
	return Vector2(x * dir, -(v.y * cos(pit) + z * sin(pit))) * 10.0

# ---------- back: clouds, searchlights, the town ----------

func _draw_back() -> void:
	if t_town == null or loaded < 0:
		return
	var g: float = engine.ground
	var d: Dictionary = SKY[loaded]
	var tint := Color(Color(d.cloud), 1.0)
	for i in stars.size():
		var q3: Vector3 = stars[i]
		_fx(back, "spark", Vector2(q3.x, q3.y), Vector2(q3.z, q3.z), Color(1, 1, 1, 0.35 + 0.35 * sin(anim * (1.1 + 0.2 * i) + i * 2.0)))
	if not bolt.is_empty():
		var bl := _bolt_light()
		_base(back)
		for i in bolt.size():
			back.draw_polyline(bolt[i], Color(0.72, 0.55, 1.0, 0.35 * bl), 11.0 if i == 0 else 6.0)
			back.draw_polyline(bolt[i], Color(0.96, 0.92, 1.0, bl), 3.0 if i == 0 else 1.6)
	if engine.mission in BEAMS:
		for i in 3:
			var ang := sin(anim * (0.33 + i * 0.13) + i * 2.1) * 0.55
			var foot := Vector2(size.x * (0.16 + 0.34 * i), g - 60.0 * k)
			var far := g * 0.95
			_fx(back, "beam", foot + Vector2(0, -far * 0.5).rotated(ang), Vector2(far * 0.24, far), Color(0.8, 0.88, 1.0, 0.24), ang)
	_base(back)
	_town(back, t_town, Color.WHITE)
	var foot_y := origin.y + TALL * k - 1.0               # the ground runs on behind the buttons
	if foot_y < bleed.end.y and not water.visible:
		var ts := t_town.get_size()
		back.draw_texture_rect_region(t_town, Rect2(bleed.position.x - 8.0, foot_y - 1.0, bleed.size.x + 16.0, bleed.end.y - foot_y + 12.0),
			Rect2((bleed.position.x - 8.0 - origin.x) / (WIDE * k) * ts.x, ts.y - 3.0, (bleed.size.x + 16.0) / (WIDE * k) * ts.x, 1.0))
	if engine.mission == 0:
		for i in spots.mill.size():
			_draw_sails(spots.mill[i], anim * 0.7 + i)

## Clouds drift by; a flash or lightning shows in them.
func _draw_clouds() -> void:
	if t_town == null or loaded < 0:
		return
	var g: float = engine.ground
	var d: Dictionary = SKY[loaded]
	var fl := flash * 0.55
	var tint := Color(fl, fl * 0.7, fl * 0.4) + Color(0.42, 0.36, 0.6) * _bolt_light()
	_base(cloud_layer)
	for i in rl.clouds.size():
		var c: Vector3 = rl.clouds[i]
		var w := (240.0 + c.z * 300.0) * minf(1.25, k)
		var x := fmod(c.x * (size.x + w * 2.0) + anim * (5.0 + c.z * 9.0), size.x + w * 2.0) - w
		var y := g * (0.06 + 0.50 * c.y)
		var q: Array = Data.CLOUD["cloud%d" % (i % 6)]
		cloud_layer.draw_texture_rect_region(t_clouds, Rect2(x - w * 0.5, y - w * 0.2, w, w * 0.4), Rect2(q[0], q[1], q[2], q[3]), Color(tint, float(d.cloud_a) * (0.6 + 0.4 * c.z)))

func _draw_sails(p: Vector2, a: float) -> void:
	for i in 4:
		back.draw_set_transform(p + shake, a + i * PI * 0.5, Vector2.ONE * k)
		var q: Array = Data.FX["sail"]
		back.draw_texture_rect_region(t_fx, Rect2(-4.8, 0, 20, 80), Rect2(q[0], q[1], q[2], q[3]))
	back.draw_set_transform(p + shake, 0.0, Vector2.ONE * k)
	back.draw_rect(Rect2(-4, -4, 8, 8), Color("33231a"))

## Windows, lamps and signs: a little restless, and they go out as the town is hit.
func _draw_lights() -> void:
	if t_lights == null or loaded < 0:
		return
	var h: float = float(engine.integrity) / RlEngine.CITY_MAX
	var a: float = float(LIGHTS[loaded]) * (0.35 + 0.65 * h) * (0.96 + 0.04 * sin(anim * 1.7))
	if h < 0.5 and not calm:
		a *= 1.0 - 0.4 * float(sin(anim * 9.0) * sin(anim * 3.1) > 0.55)
	_base(lights)
	_town(lights, t_lights, Color(a, a, a))
	for b in engine.blasts:                                   # bursts and fires light the houses
		var left: float = 1.0 - clampf(b.t / b.dur, 0.0, 1.0)
		if float(b.r) > 20.0:
			_lit(b.p, 130.0 + float(b.r) * 4.5, Color(_blast_col(b), 1.5 * left))
	for b in bursts:
		if b.t >= 0.0 and b.r > 30.0:
			_lit(b.p, 130.0 + b.r * 3.0, Color(b.c, 1.1 * (1.0 - b.t / b.dur)))
	for i in mini(5, engine.fires.size()):
		var f: Dictionary = engine.fires[i]
		_lit(Vector2(f.x, engine.ground - 20.0), 90.0 + float(f.size) * 9.0, Color(1.0, 0.45, 0.15, 0.75 + 0.12 * sin(anim * 13.0 + i * 2.0)))
	if flash > 0.01:
		_lit(Vector2(size.x * 0.5, 0), size.x + engine.ground, Color(1.0, 0.7, 0.4, 1.6 * flash))
	if not bolt.is_empty():
		_lit(Vector2(bolt[0][0].x, 0), size.x + engine.ground, Color(0.8, 0.7, 1.0, 1.7 * _bolt_light()))
	for i in spots.red.size():
		if fmod(anim * 0.8 + i * 0.37, 1.0) < 0.45:
			_light(lights, spots.red[i], 13.0 * k, Color(1.0, 0.25, 0.2, 0.9))
	for p in spots.beam:                                       # the lighthouse turns
		var t := anim * 0.8
		var len_ := 620.0 * k * absf(cos(t))
		var a2 := PI * 0.5 if cos(t) > 0.0 else -PI * 0.5
		_fx(lights, "beam", p + Vector2(signf(cos(t)) * len_ * 0.5, 0), Vector2(120.0 * k, len_), Color(1.0, 0.95, 0.75, 0.5), a2)
		_light(lights, p, (30.0 + 60.0 * maxf(0.0, sin(t))) * k, Color(1.0, 0.95, 0.8, 0.8))

# ---------- mid: fires, guns, planes ----------

func _draw_mid() -> void:
	if loaded < 0:
		return
	var g: float = engine.ground
	var tint: Color = TINT[loaded]
	for i in roofs_lit.size():
		var p: Vector2 = roofs_lit[i]
		_flame(p + Vector2(0, 3), 30.0 + 8.0 * sin(i * 2.7), i)
	for f in engine.fires:
		var sz := float(f.size)
		var n := clampi(int(sz / 3.0) + 1, 1, 5)
		for i in n:
			var edge := absf(i - (n - 1) * 0.5)
			_flame(Vector2(f.x + (i - (n - 1) * 0.5) * 13.0, g + 3.0), (24.0 + sz * 3.4) * (1.0 - 0.18 * edge), i + int(f.x))
	for i in spots.get("flare", []).size():                 # the refinery burns off its gas
		_flame(spots.flare[i] + Vector2(0, 4), (44.0 + 6.0 * sin(anim * 3.0 + i * 2.0)) * k, i * 3 + 1)
	for i in ruined:
		var r: Dictionary = engine.slots[i]
		if r.kind == "":
			_spr(mid, "rubble", Vector2(float(r.x), engine.base_y(r)), 0.0, 0.9, false, Color(tint, clampf(ruined[i], 0.0, 1.0)))
	_draw_slots(tint)
	_ribbons(mid, false)
	for q in puffs:
		var t: float = q.t / q.life
		var s: float = lerpf(q.a, q.b, 1.0 - (1.0 - t) * (1.0 - t))
		_fx(mid, q.n, q.p, Vector2(s, s), Color(q.c, q.c.a * minf(1.0, t * 8.0) * (1.0 - t)), q.r)
	for q in wrecks:
		var c := Color(0.45, 0.4, 0.4, clampf((q.life - q.t) * 3.0, 0.0, 1.0))
		if q.boss:
			_boss_halves(q, c)
		else:
			_spr(mid, q.n, q.p, q.a, FLY, q.flip, c)
	for p in engine.planes:
		_draw_plane(p, tint)
	for p in engine.projs:
		_draw_proj(p)
	for m in engine.sams:
		_spr(mid, "sam_shot", m.p, m.v.angle() - PI * 0.5, 0.95)
	for d in engine.drones:
		_draw_drone(d)
	for b in engine.blasts:
		_fireball(mid, b.p, float(b.r), clampf(b.t / b.dur, 0.0, 1.0), _blast_col(b), 1.0, not b.kind in ["player", "flak"])
	for b in bursts:
		if b.t >= 0.0 and not b.has("flash") and not b.has("wave"):
			_fireball(mid, b.p, b.r, b.t / b.dur, b.c, 1.0, true)
	for q in shards:
		mid.draw_set_transform(q.p + shake, q.r)
		var sa: float = minf(1.0, (q.life - q.t) * 3.0)
		var hot := Color(0.10, 0.09, 0.11, sa).lerp(Color(1.0, 0.45, 0.12, sa), clampf(0.9 - q.t * 1.6, 0.0, 1.0))
		var dark := Color(0.10, 0.09, 0.11, sa)
		mid.draw_primitive(PackedVector2Array([Vector2(-q.s, -q.s * 0.2), Vector2(q.s * 0.2, -q.s * 0.55), Vector2(q.s, q.s * 0.1), Vector2(-q.s * 0.3, q.s * 0.5)]),
			PackedColorArray([hot, dark, dark, hot]), PackedVector2Array())
	match WEATHER.get(engine.mission, ""):
		"rain": _draw_rain()
		"snow": _draw_snow()

func _flame(p: Vector2, h: float, seed_: int) -> void:
	_fx(mid, "flame%d" % ((int(anim * 15.0) + seed_ * 5) % 16), p + Vector2(0, -h * 0.5), Vector2(h * 0.64, h), Color.WHITE)

func _blast_col(b: Dictionary) -> Color:
	match b.kind:
		"player": return rl.burst
		"flak": return Color(1.0, 0.85, 0.45)
		"chain": return Color(1.0, 0.75, 0.3)
	return Color(1.0, 0.5, 0.18)

## `fire` = the coloured fireball that turns to smoke; else the grey one in the colour `col` (your own bursts).
func _fireball(c: CanvasItem, p: Vector2, r: float, t: float, col: Color, a: float, fire := false) -> void:
	_fx(c, ("fire%d" if fire else "boom%d") % clampi(int(t * 25.0), 0, 24), p, Vector2(r, r) * 2.6, Color(1, 1, 1, a) if fire else Color(col, a), sin(p.x * 0.7) * 0.7)

func _draw_rain() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return   # first frame, before the layout
	_base(mid)
	var pts := PackedVector2Array()
	for d in rl.rain:
		var y := fmod(d.y * size.y + anim * 620.0, size.y)
		var x := fmod(d.x * size.x - anim * 105.0 + size.x * 4000.0, size.x)
		pts.append(Vector2(x, y))
		pts.append(Vector2(x - 4, y + 20))
	mid.draw_multiline(pts, Color(0.7, 0.8, 1.0, 0.28), 1.0)

## Snow: the rain's places, slow and swaying, near flakes larger and faster.
func _draw_snow() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	for i in rl.rain.size():
		var d: Vector2 = rl.rain[i]
		var near := 0.5 + 0.5 * float(i % 5) / 4.0
		var y := fmod(d.y * size.y + anim * 78.0 * near, size.y)
		var x := fmod(d.x * size.x + sin(anim * 0.8 + i) * 16.0 + anim * 14.0 * near + 40.0, size.x)
		_fx(mid, "disc", Vector2(x, y), Vector2.ONE * (2.5 + 4.5 * near), Color(1, 1, 1, 0.45 + 0.4 * near))

func _draw_slots(tint: Color) -> void:
	var font := ThemeDB.fallback_font
	var cheap: int = engine.cheapest()
	var pulse := 0.5 + 0.5 * sin(anim * 5.0)
	for i in engine.slots.size():
		var s: Dictionary = engine.slots[i]
		var fort: bool = s.get("fort", false)
		var at := Vector2(float(s.x), engine.base_y(s))
		var lvl: int = maxi(1, int(s.lvl))
		_fx(mid, "glow", at + Vector2(0, 5), Vector2(128, 32), Color(0, 0, 0, 0.85))   # its shadow
		match s.kind:
			"":
				if not fort and not ruined.has(i):
					_spr(mid, "pad", at, 0.0, 0.95, false, tint)
				elif fort:
					_spr(mid, "roof_pad", at, 0.0, 0.95, false, tint)
				var can: bool = engine.can_play() and engine.coins >= (cheap if not fort else engine.build_cost("cannon"))
				_draw_plus(at + Vector2(0, -26), can, pulse, fort)
			"cannon":
				_spr(mid, "cannon_gun%d" % lvl, _pivot(s) - Vector2(0, -1).rotated(aims.get(i, 0.0)) * _kick(s, i), aims.get(i, 0.0), GUN, false, tint)
				_spr(mid, "cannon%d" % lvl, at, 0.0, GUN, false, tint)
			"auto":
				_spr(mid, "auto_gun", _pivot(s), aims.get(i, 0.0), 0.95 * GUN, false, tint)
				_spr(mid, "auto%d" % mini(lvl, 4), at, 0.0, GUN, false, tint)
			"flak":
				_spr(mid, "flak1" if lvl < 3 else "flak3", at, 0.0, GUN, false, tint)
				_spr(mid, "flak_gun", _pivot(s), aims.get(i, 0.0), GUN, false, tint)
			"sam":
				var full: bool = float(s.reload) <= 0.0
				_spr(mid, ("sam1" if full else "sam_empty") if lvl < 3 else ("sam3" if full else "sam_out"), at, 0.0, GUN, false, tint)
			"drone":
				_spr(mid, "bay1" if lvl < 3 else "bay3", at, 0.0, GUN, false, tint)
				if not engine._has_drone(i) and float(s.reload) <= 0.0:
					_spr(mid, "friend", at + Vector2(0, -25 * GUN), 0.0, 0.9, false, tint)
			"tower":
				_spr(mid, "mg_gun", _pivot(s), aims.get(i, 0.0), GUN, false, tint)
				_spr(mid, ("nest1" if lvl < 3 else "nest3") if fort else "tower1", at, 0.0, GUN, false, tint)
			"civil":
				_spr(mid, "civil1", at, 0.0, GUN, false, tint)
		if fort:
			if s.kind != "" and s.kind != "tower":
				_spr(mid, "roof_pad", at, 0.0, 0.95, false, tint)
			_draw_flag(at + Vector2(27.6, -32))
		_base(mid)
		if i == rl.panel_slot and rl.panel.visible:
			var box := Rect2(at.x - 38, at.y - 66, 76, 76)
			for q in [[0, 0], [1, 0], [0, 1], [1, 1]]:          # four corners round the chosen pad
				var c := box.position + box.size * Vector2(q[0], q[1])
				var sx: float = 1.0 - 2.0 * q[0]
				var sy: float = 1.0 - 2.0 * q[1]
				mid.draw_line(c, c + Vector2(16 * sx, 0), COIN, 3.0)
				mid.draw_line(c, c + Vector2(0, 16 * sy), COIN, 3.0)
		if s.kind == "":
			continue
		var bar := -1.0        # what is being reloaded: a thin bar under the gun
		match s.kind:
			"cannon": bar = 1.0 - float(s.reload) / engine.cannon_reload(lvl)
			"drone":
				if not engine._has_drone(i):
					bar = 1.0 - float(s.reload) / engine.drone_refill(lvl)
		var mx: int = engine.max_hp(s)
		var y := at.y + 9.0
		mid.draw_rect(Rect2(at.x - 25, y - 2, 50, 9), Color(0.02, 0.03, 0.06, 0.72))
		for j in lvl:
			mid.draw_rect(Rect2(at.x - 23 + j * 9.4, y, 8, 5), COIN)
		if bar >= 0.0:
			mid.draw_rect(Rect2(at.x - 25, y + 8, 50, 5), Color(0.02, 0.03, 0.06, 0.72))
			mid.draw_rect(Rect2(at.x - 24, y + 9, 48 * clampf(bar, 0.0, 1.0), 3), HomeKit.LIME if bar >= 1.0 else Color(1, 0.6, 0.2))
		if int(s.hp) < mx:
			var w := 50.0 / mx
			mid.draw_rect(Rect2(at.x - 25, y + 14, 50, 6), Color(0.02, 0.03, 0.06, 0.72))
			for j in mx:
				mid.draw_rect(Rect2(at.x - 24 + j * w, y + 15, w - 2, 4), HomeKit.LIME if j < int(s.hp) else Color(1, 0.3, 0.3, 0.75))
		if s.kind in RlEngine.AUTOMATIC and engine.jammed(at.x):       # silenced by a jammer
			mid.draw_string_outline(font, at + Vector2(-30, -50), "⚡", HORIZONTAL_ALIGNMENT_CENTER, 60, 28, 6, Color(0.1, 0.02, 0.2, 0.8))
			mid.draw_string(font, at + Vector2(-30, -50), "⚡", HORIZONTAL_ALIGNMENT_CENTER, 60, 28, Color(0.88, 0.7, 1.0, 0.5 + 0.5 * pulse))
		var up: int = engine.upgrade_cost(i)
		if up > 0 and engine.coins >= up and engine.can_play():
			mid.draw_string_outline(font, at + Vector2(27, -42 - 3.0 * pulse), "⬆", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.6))
			mid.draw_string(font, at + Vector2(27, -42 - 3.0 * pulse), "⬆", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(COIN, 0.6 + 0.4 * pulse))

## The barrel jumps back just after a shot.
func _kick(s: Dictionary, _i: int) -> float:
	return 24.0 * maxf(0.0, float(s.reload) / engine.cannon_reload(s.lvl) - 0.75)

func _draw_plus(p: Vector2, can: bool, pulse: float, fort: bool) -> void:
	var c := Color(COIN, 0.75 + 0.25 * pulse) if can else Color(1, 1, 1, 0.45)
	p.y -= 3.0 * pulse if can else 0.0
	_fx(mid, "disc", p, Vector2(34, 34), Color(0.03, 0.05, 0.12, 0.72))
	_fx(mid, "ring", p, Vector2(44, 44), c)
	_base(mid)
	if fort:
		mid.draw_string(ThemeDB.fallback_font, p + Vector2(-18, 7), "🏰", HORIZONTAL_ALIGNMENT_CENTER, 36, 18, Color(1, 1, 1, c.a))
	else:
		mid.draw_rect(Rect2(p - Vector2(8, 2), Vector2(16, 4)), c)
		mid.draw_rect(Rect2(p - Vector2(2, 8), Vector2(4, 16)), c)

func _draw_flag(p: Vector2) -> void:
	_base(mid)
	for i in 6:   # a cloth of six strips that waves
		var y := sin(anim * 5.0 + p.x - i * 0.7) * 0.35 * i
		mid.draw_rect(Rect2(p.x + i * 3.0, p.y + y, 3.2, 11), COIN.darkened(0.14 + 0.12 * sin(anim * 5.0 + p.x - i * 0.7)))

func _draw_plane(p: Dictionary, tint: Color) -> void:
	var c: Vector2 = p.p
	var d := float(p.dir)
	var col := Color(2.4, 2.4, 2.4) if float(p.flash) > 0.0 else tint
	if p.boss:
		var lean := sin(anim * 0.6) * 0.012 + (cos(float(p.wob) * 1.1) * 0.10 * d if RlEngine.BOSSES[p.kind].get("weave", false) else 0.0)
		_boss_pic(c + Vector2(0, sin(anim * 0.9) * 4.0), lean, d < 0.0, col)
		return
	var tilt := sin(anim * 1.8 + float(p.id)) * 0.04
	if p.kind == "ace":          # it leans into its weave
		tilt = cos(float(p.wob) * 4.2) * 0.45 * d
	elif p.get("dive") != null:   # it points where it dives
		var way: Vector2 = (p.dive as Vector2) - c
		tilt = way.angle() if d > 0.0 else wrapf(way.angle() - PI, -PI, PI)
	_spr(mid, p.kind, c, tilt, FLY, d < 0.0, col)
	for q in PROPS.get(p.kind, []):
		var o := on_plane(p.kind, Vector3(q[0], q[1], q[2]), d) * FLY
		_fx(mid, "rotor", c + o, Vector2(float(q[3]) * 25.0, 8.0), Color(0.9, 0.92, 0.95, 0.75), PI * 0.5 + tilt - 0.12 * d)
	for q in ROTORS.get(p.kind, []):
		var o2 := on_plane(p.kind, Vector3(q[0], q[1], q[2]), d) * FLY
		_fx(mid, "rotor", c + o2, Vector2(float(q[3]) * 26.0 * (0.86 + 0.14 * sin(anim * 47.0 + float(q[0]))), 9.0), Color(0.9, 0.88, 0.8, 0.9), tilt)
	if p.kind == "heli":
		var h := on_plane("heli", Vector3(-0.15, 1.32, 0), d) * FLY
		var beat := 0.86 + 0.14 * sin(anim * 47.0)
		_fx(mid, "rotor", c + h, Vector2(87.0 * beat, 12.0), Color(0.85, 0.88, 0.92, 0.9), tilt)
		_fx(mid, "rotor", c + on_plane("heli", Vector3(-3.1, 0.75, 0.1), d) * FLY, Vector2(20, 20 * beat), Color(0.85, 0.88, 0.92, 0.6))

func _boss_pic(p: Vector2, ang: float, flip: bool, col: Color) -> void:
	var q: Array = boss_cut(str(RlEngine.MISSIONS[loaded].boss))
	var f: float = 1.0 / Data.BIG
	mid.draw_set_transform_matrix(Transform2D(ang, Vector2(-f if flip else f, f), 0.0, p + shake))
	mid.draw_texture_rect_region(t_boss, Rect2(-q[4], -q[5], q[2], q[3]), Rect2(q[0], q[1], q[2], q[3]), col)

## A beaten boss breaks in two along a jagged line; the halves drift apart, burning at the break.
func _boss_halves(w: Dictionary, col: Color) -> void:
	var q: Array = boss_cut(str(RlEngine.MISSIONS[loaded].boss))
	var f: float = 1.0 / Data.BIG
	var ts := t_boss.get_size()
	var cut: float = q[4] + q[2] * 0.03
	var zig := PackedVector2Array()
	for i in 7:
		zig.append(Vector2(cut + (13.0 if i % 2 == 0 else -13.0) + 7.0 * sin(i * 2.6), q[3] * i / 6.0))
	var open: float = smoothstep(0.35, 2.4, w.t)
	for half in 2:
		var far := 0.0 if half == 0 else float(q[2])
		var pts := PackedVector2Array([Vector2(far, 0)])
		pts.append_array(zig)
		pts.append(Vector2(far, q[3]))
		var uv := PackedVector2Array()
		for i in pts.size():
			uv.append(pts[i] / ts)
			pts[i] -= Vector2(q[4], q[5])
		var out := (-1.0 if half == 0 else 1.0) * (-1.0 if w.flip else 1.0)
		var at: Vector2 = w.p + Vector2(out * 46.0, 26.0 if half == 0 else 8.0) * open + shake
		mid.draw_set_transform_matrix(Transform2D(w.a + out * 0.42 * open, Vector2(-f if w.flip else f, f), 0.0, at))
		mid.draw_colored_polygon(pts, col, uv, t_boss)
		var way := Transform2D(w.a + out * 0.42 * open, Vector2(-f if w.flip else f, f), 0.0, at - shake)
		for i in 3:                                          # it burns along the break
			var on: Vector2 = way * (zig[2 + i] - Vector2(q[4], q[5]))
			_flame(on + Vector2(0, 14), (52.0 - 13.0 * absf(i - 1.0)) * col.a, i * 3 + half * 7)

func _draw_proj(p: Dictionary) -> void:
	match p.kind:
		"bomb", "bomblet", "cluster":
			_spr(mid, "cluster" if p.kind == "cluster" else "bomb", p.p, p.v.angle() - PI * 0.5, 0.75 if p.kind == "bomblet" else 1.05)
		"drone":
			_spr(mid, "kamikaze", p.p, sin(anim * 6.0 + float(p.wob)) * 0.12, 1.0, p.v.x < 0.0)
		"rocket":
			_spr(mid, "missile", p.p, p.v.angle() - PI * 0.5, 0.75)
		_:
			_spr(mid, "homing" if p.kind == "homing" else "missile", p.p, p.v.angle() - PI * 0.5, 1.0)

func _draw_drone(d: Dictionary) -> void:
	var p: Vector2 = d.p
	_spr(mid, "friend", p, sin(anim * 3.0 + p.x * 0.01) * 0.06, 1.1)
	for x in [-11.5, 10.0]:
		_fx(mid, "rotor", p + Vector2(x, -8.5 + (2.4 if x > 0 else 0.0)), Vector2(20.0, 5.0), Color(0.9, 0.96, 1.0, 0.8))
	var s: Dictionary = engine.slots[int(d.slot)]
	var f: float = clampf(float(d.ammo) / engine.drone_ammo(int(s.lvl) if s.kind == "drone" else 1), 0.0, 1.0)
	_base(mid)
	mid.draw_rect(Rect2(p + Vector2(-13, 11), Vector2(26, 4)), Color(0.02, 0.03, 0.06, 0.72))
	mid.draw_rect(Rect2(p + Vector2(-12, 12), Vector2(24 * f, 2)), COIN)

# ---------- glow: everything that shines ----------

func _draw_glow() -> void:
	if loaded < 0:
		return
	var g: float = engine.ground
	var heat: float = clampf(1.0 - float(engine.integrity) / RlEngine.CITY_MAX, 0.0, 1.0) * 0.4 + minf(0.35, float(engine.burning()) * 0.03)
	if heat > 0.02:
		_fx(glow, "glow", Vector2(size.x * 0.5, g + 10.0), Vector2(size.x * 1.7, 420.0), Color(1.0, 0.32, 0.08, minf(0.5, heat) * (0.9 + 0.1 * sin(anim * 5.0))))
	for f in engine.fires:
		_light(glow, Vector2(f.x, g - 14.0), 44.0 + float(f.size) * 5.0, Color(1.0, 0.45, 0.12, 0.45 + 0.08 * sin(anim * 17.0 + f.x)))
	for p in roofs_lit:
		_light(glow, p + Vector2(0, -10), 44.0, Color(1.0, 0.42, 0.12, 0.4))
	_ribbons(glow, true)
	_draw_jams(g)
	for p in spots.get("flare", []):
		_light(glow, p + Vector2(0, -18.0 * k), (70.0 + 8.0 * sin(anim * 13.0 + p.x)) * k, Color(1.0, 0.5, 0.15, 0.5))
	for p in engine.planes:
		_plane_lights(p)
	for p in engine.projs:       # red = this one hurts you
		var v: Vector2 = p.v.normalized()
		match p.kind:
			"bomb", "bomblet", "cluster":
				_light(glow, p.p + v * 6.0, 16.0 if p.kind != "cluster" else 24.0, Color(1.0, 0.2, 0.1, 0.55))
			"drone":
				_light(glow, p.p, 17.0, Color(1.0, 0.15, 0.25, 0.4 + 0.35 * sin(anim * 14.0 + float(p.wob))))
			_:
				var c := Color("ff5ad8") if p.kind == "homing" else Color(1.0, 0.55, 0.2)
				_fx(glow, "streak", p.p - v * 34.0, Vector2(48, 11), Color(c, 0.9), p.v.angle())
				_light(glow, p.p - v * 13.0, 13.0, c)
	for m in engine.sams:
		_fx(glow, "streak", m.p - m.v.normalized() * 34.0, Vector2(48, 11), Color(0.75, 1.0, 0.5, 0.9), m.v.angle())
		_light(glow, m.p - m.v.normalized() * 13.0, 13.0, Color(0.8, 1.0, 0.5))
	for s in engine.shells:
		_fx(glow, "streak", s.p - s.v.normalized() * 24.0, Vector2(58, 12), Color(rl.burst, 0.95), s.v.angle())
		_light(glow, s.p, 13.0, rl.burst.lerp(Color.WHITE, 0.4))
	for t in engine.tracers:
		var d: Vector2 = t.b - t.a
		_fx(glow, "streak", (t.a + t.b) * 0.5, Vector2(d.length(), 7), Color(1.0, 0.85, 0.45, 0.9), d.angle())
	for f in engine.flare_fx:
		var a: float = clampf(f.t, 0.0, 1.0)
		_light(glow, f.p, 34.0, Color(1.0, 0.45, 0.2, 0.7 * a))
		_fx(glow, "spark", f.p, Vector2(52, 52) * (0.8 + 0.2 * sin(anim * 30.0 + f.p.x)), Color(1.0, 0.95, 0.75, a))
	for b in engine.blasts:
		_shine(b.p, float(b.r), clampf(b.t / b.dur, 0.0, 1.0), _blast_col(b))
		if b.kind == "player" or b.kind == "flak":      # the ring is the true reach of the burst
			var r: float = engine.blast_radius(b)
			_fx(glow, "ring", b.p, Vector2(r, r) * 2.0 / 0.84, Color(_blast_col(b), 0.7 * (1.0 - b.t / b.dur)))
	for b in bursts:
		if b.t < 0.0:
			continue
		if b.has("wave"):                                     # the ring of air a big blast pushes out
			var t: float = b.t / b.dur
			var r2: float = b.r * (1.0 - pow(1.0 - t, 2.4))
			_fx(glow, "ring", b.p, Vector2(r2, r2) * 2.4, Color(b.c, 0.8 * (1.0 - t)))
			_light(glow, b.p, 420.0 * (1.0 - 0.4 * t), Color(b.c, 0.8 * (1.0 - t) * (1.0 - t)))
		elif b.has("flash"):
			_fx(glow, "spark", b.p, Vector2(b.r, b.r) * 3.4, b.c)
			_light(glow, b.p, b.r * 1.5, b.c)
		else:
			_shine(b.p, b.r, b.t / b.dur, b.c)
	for q in sparks:
		var a3: float = 1.0 - q.t / q.life
		_fx(glow, "streak", q.p, Vector2(6.0 + q.v.length() * 0.07, 3.4), Color(q.c, a3), q.v.angle())
	if WEATHER.get(engine.mission, "") == "embers":       # embers over the burning capital, and by the volcano
		for i in rl.rain.size() / 2:
			var e: Vector2 = rl.rain[i]
			var x := fmod(e.x * size.x + anim * (14.0 + 22.0 * e.y) + 14.0 * sin(anim + i), size.x)
			var y := g - fmod(e.y * g + anim * (22.0 + 30.0 * e.x), g)
			_light(glow, Vector2(x, y), 2.6 + 2.0 * e.x, Color(1.0, 0.5, 0.15, 0.5 + 0.5 * sin(anim * 3.0 + i)))
	for i in engine.slots.size():
		var s: Dictionary = engine.slots[i]
		if s.kind == "civil" and engine.quiet_t >= RlEngine.CIVIL_QUIET and engine.integrity < RlEngine.CITY_MAX:
			_light(glow, Vector2(float(s.x), g - 26.0), 46.0, Color(0.25, 1.0, 0.4, 0.16 + 0.12 * sin(anim * 4.0)))

## The silent strip under a jammer: automatic guns inside it don't fire. Violet light with lines running down.
func _draw_jams(g: float) -> void:
	_base(glow)
	for j in engine.jams:
		var x0: float = maxf(0.0, j.x - j.y)
		var x1: float = minf(size.x, j.x + j.y)
		if x1 <= x0:
			continue
		var a := 0.13 + 0.03 * sin(anim * 9.0)
		glow.draw_rect(Rect2(x0, bleed.position.y, x1 - x0, g - bleed.position.y), Color(0.5, 0.2, 0.9, a))
		for i in 6:
			var y := fmod(anim * 150.0 + i * g / 6.0, g)
			glow.draw_rect(Rect2(x0, y, x1 - x0, 2.0), Color(0.6, 0.35, 1.0, 0.16))
		for x in [x0, x1 - 2.0]:
			glow.draw_rect(Rect2(x, bleed.position.y, 2.0, g - bleed.position.y), Color(0.6, 0.35, 1.0, 0.32))

## The hot middle of a burst.
func _shine(p: Vector2, r: float, t: float, c: Color) -> void:
	var a := (1.0 - t) * (1.0 - t)
	_light(glow, p, r * 1.9, Color(c, 0.7 * a))
	if t < 0.6:
		_fireball(glow, p, r * 0.72, t, c.lerp(Color.WHITE, 0.55), 0.7 * (1.0 - t))

func _plane_lights(p: Dictionary) -> void:
	var c: Vector2 = p.p
	var d := float(p.dir)
	if p.boss:
		var w := float(p.w)
		_light(glow, c - Vector2(d * w * 0.48, 0), 26.0 + 3.0 * sin(anim * 23.0), Color(BOSS_FIRE.get(p.kind, Color(1.0, 0.6, 0.3)), 0.6))
		_boss_shine(p, c, d, w)
		var hurt := 1.0 - float(p.hp) / float(p.max)
		for i in int(hurt * 5.0):
			var at := c + Vector2(sin(i * 2.3 + 0.6) * w * 0.32, cos(i * 1.7) * 14.0)
			_light(glow, at, 24.0 + 4.0 * sin(anim * 15.0 + i), Color(1.0, 0.4, 0.1, 0.65))
		return
	match p.kind:
		"jet":
			var tail := on_plane("jet", Vector3(-2.4, 0, 0), d) * FLY
			_fx(glow, "streak", c + tail - Vector2(d * 17.0, 0), Vector2(40.0 + 5.0 * sin(anim * 40.0), 10), Color(1.0, 0.62, 0.25, 0.95), 0.0 if d > 0.0 else PI)
			_light(glow, c + tail, 12.0, Color(1.0, 0.7, 0.35))
		"jammer":                                             # rings of silence run out from its dish
			var dish := c + on_plane("jammer", Vector3(-0.4, 1.9, 0), d) * FLY
			for i in 3:
				var t := fmod(anim * 0.9 + i / 3.0, 1.0)
				_fx(glow, "ring", dish, Vector2(150.0, 60.0) * t, Color(0.75, 0.45, 1.0, 0.9 * (1.0 - t)))
			_light(glow, dish, 34.0, Color(0.7, 0.4, 1.0, 0.5))
		"diver":
			if p.get("dive") != null:
				var way: Vector2 = (p.dive as Vector2) - c
				_fx(glow, "streak", c + way * 0.5, Vector2(way.length(), 5.0), Color(1.0, 0.25, 0.15, 0.35 + 0.25 * sin(anim * 16.0)), way.angle())
				_light(glow, c, 26.0, Color(1.0, 0.3, 0.15, 0.7))
		"hive":
			_light(glow, c, 58.0, Color(1.0, 0.65, 0.15, 0.22 + 0.08 * sin(anim * 4.0)))
		"stealth":
			_light(glow, c, 46.0, Color(0.55, 0.3, 1.0, 0.22 + 0.08 * sin(anim * 3.0)))
	if fmod(anim + float(p.id) * 0.37, 1.0) < 0.4:       # the blinking lamp
		_light(glow, c + Vector2(-d * float(p.w) * 0.3, -5), 9.0, Color(1.0, 0.25, 0.2))

## What burns and crackles on the bosses of missions 7-12.
func _boss_shine(p: Dictionary, c: Vector2, d: float, w: float) -> void:
	match p.kind:
		"scorpion":                                          # the sting
			_light(glow, c + Vector2(-d * 58.0, -78.0), 26.0 + 5.0 * sin(anim * 9.0), Color(1.0, 0.45, 0.15, 0.8))
		"firehawk":                                          # flames blow back off its tail and wing
			for i in 6:
				var f := fmod(anim * 1.6 + i * 0.37, 1.0)
				var from := Vector2(-d * w * (0.34 if i < 3 else 0.02), [-4.0, 6.0, 14.0, -62.0, -44.0, -26.0][i])
				_light(glow, c + from + Vector2(-d * 90.0 * f, 14.0 * sin(anim * 7.0 + i * 2.0) * f), 30.0 * (1.0 - 0.7 * f), Color(1.0, 0.5 - 0.3 * f, 0.1, 0.75 * (1.0 - f)))
		"hivequeen":
			_light(glow, c, 120.0, Color(1.0, 0.6, 0.12, 0.2 + 0.08 * sin(anim * 3.0)))
		"stormcrown":
			_light(glow, c + Vector2(0, 38), 60.0, Color(0.7, 0.4, 1.0, 0.45 + 0.2 * sin(anim * 5.0)))
	if RlEngine.BOSSES[p.kind].get("jam", false) and not engine.jams.is_empty():   # lightning runs along it while it jams
		_base(glow)
		for row in 2:
			var line := PackedVector2Array()
			for i in 12:
				var j := sin(float(i) * 12.9 + floorf(anim * 16.0) * 7.7 + row * 40.0)
				line.append(c + Vector2(w * (-0.48 + 0.96 * i / 11.0), (34.0 if row == 0 else -20.0) + 15.0 * j))
			glow.draw_polyline(line, Color(0.6, 0.35, 1.0, 0.35), 9.0)
			glow.draw_polyline(line, Color(0.95, 0.85, 1.0, 0.95), 2.2)

# ---------- top: health, boss, words ----------

func _draw_top() -> void:
	var font := ThemeDB.fallback_font
	_shades()
	_base(top)
	for f in engine.floats:
		var col: Color = COIN if f.good else Color("ff5a4a")
		var a: float = clampf(f.t, 0.0, 1.0)
		top.draw_string_outline(font, f.p - Vector2(14, 0), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 7, Color(0, 0, 0, 0.75 * a))
		top.draw_string(font, f.p - Vector2(14, 0), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(col, a))
	top.draw_set_transform(Vector2.ZERO)
	var s := size
	var health := float(engine.integrity) / RlEngine.CITY_MAX
	_bar(Rect2(10, 10, minf(220.0, s.x * 0.4), 14), health, Color("ff4a3a").lerp(HomeKit.LIME, health))
	_words(font, Vector2(12, 43), tr("City %d%%") % engine.integrity, 18, Color(1, 1, 1, 0.92))
	if engine.burning() > 0:
		_words(font, Vector2(12, 65), "🔥 " + tr("Fires are costing you coins!"), 16, Color("ffa066"))
	if engine.boss_ref != null:
		var b: Dictionary = engine.boss_ref
		var w := s.x * 0.6
		var at := Vector2((s.x - w) * 0.5, maxf(s.y * 0.06 + 40.0, 98.0))   # under the fire warning, also in a low window
		var words := at - Vector2(0, 7)
		if s.x > s.y and bleed.position.y < -70.0:      # a wide window: up between the coins and the mission's name; lower down it lay across the boss
			w = s.x * 0.48
			at = Vector2(s.x * 0.26, -70.0)
			words = at + Vector2(0, 36)
		_bar(Rect2(at, Vector2(w, 12)), float(b.hp) / float(b.max), HomeKit.PINK)
		_words(font, words, tr(rl.BOSS_NAMES[b.kind]), 18, HomeKit.PINK)
	if rl.banner != "":
		var lines: PackedStringArray = rl.banner.split("\n")
		var tall := 46.0 * lines.size()
		var q: Array = Data.FX["glow"]                      # a soft shade: words read over neon too
		top.draw_texture_rect_region(t_fx, Rect2(s.x * 0.5 - 330, s.y * 0.3 - 82.0, 660, 140 + tall), Rect2(q[0], q[1], q[2], q[3]), Color(0.01, 0.01, 0.04, 0.8))
		for i in lines.size():
			HomeKit.glow_text(top, Vector2(s.x * 0.5, s.y * 0.3 + i * 46), lines[i], 38 if i == 0 else 26, HomeKit.GOLD)

## Darker behind the top line and the buttons, so words read over any sky and water.
func _shades() -> void:
	top.draw_set_transform(Vector2.ZERO)
	var l := bleed.position.x
	var r := bleed.end.x
	var dark := Color(0.01, 0.01, 0.04, 0.72)
	var none := Color(0.01, 0.01, 0.04, 0.0)
	var a := bleed.position.y
	var b := 84.0
	top.draw_polygon(PackedVector2Array([Vector2(l, a), Vector2(r, a), Vector2(r, b), Vector2(l, b)]), PackedColorArray([dark, dark, none, none]))
	a = size.y - 34.0
	if bleed.end.y <= size.y + 1.0:       # no room under the battlefield (also for one frame while the window changes)
		return
	b = size.y + (bleed.end.y - size.y) * 0.45
	var deep := Color(0.01, 0.01, 0.04, 0.82)
	top.draw_polygon(PackedVector2Array([Vector2(l, a), Vector2(r, a), Vector2(r, b), Vector2(r, bleed.end.y), Vector2(l, bleed.end.y), Vector2(l, b)]),
		PackedColorArray([none, none, dark, deep, deep, dark]))

func _bar(r: Rect2, part: float, c: Color) -> void:
	_pill(r.grow(3.0), Color(0.02, 0.03, 0.07, 0.78), Color(1, 1, 1, 0.22))
	var w := r.size.x * clampf(part, 0.0, 1.0)
	if w < 2.0:
		return
	var f := Rect2(r.position, Vector2(maxf(w, r.size.y), r.size.y))
	_pill(f, c.darkened(0.12), Color(c.lightened(0.35), 0.9))
	_pill(Rect2(f.position + Vector2(3, 2), Vector2(f.size.x - 6, r.size.y * 0.34)), Color(1, 1, 1, 0.38), Color(0, 0, 0, 0))

var pill: StyleBoxFlat

func _pill(r: Rect2, fill: Color, edge: Color) -> void:
	if pill == null:
		pill = StyleBoxFlat.new()
		pill.set_corner_radius_all(12)
	pill.bg_color = fill
	pill.border_color = edge
	pill.set_border_width_all(1 if edge.a > 0.0 else 0)
	top.draw_style_box(pill, r)

func _words(font: Font, p: Vector2, t: String, sz: int, c: Color) -> void:
	top.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0, 0, 0, 0.65))
	top.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

extends Node3D

## Moon Lander RELOADED in 3D (owner 2026-12-29: "make moon lander better, improve its graphics"). It only
## LOOKS at the rules engine (moon_lander_reloaded.gd): `setup` builds a map, `tick` moves everything to
## where the engine says it is, `on_event` answers what just happened. Nothing here changes the flight.
## The scale and the ground: moon_lander_land.gd. Quality 0 = weakest (web), 1 = phones and small PC chips, 2 = the rest.

const Land = preload("res://scripts/games/moon_lander/moon_lander_land.gd")
const Models = preload("res://scripts/games/moon_lander/moon_lander_models.gd")
const Fx = preload("res://scripts/games/moon_lander/moon_lander_fx.gd")
const U := 0.1
const SUN := 0.62                    # the sun on built things (the ground is painted with its own)

var e
var quality := 2
var skull := false
var skull_tex: Texture2D
var look: Dictionary = {}
var land: RefCounted
var fx: Node3D
var cam: Camera3D
var lander: Node3D
var picture := Vector2(704, 1280)     # the size it is shown at
var menu := ""                        # "" = the flight, "home" / "hangar" = behind the menus

var _env: Environment
var _sun: DirectionalLight3D
var _glow_up: DirectionalLight3D
var _sky: MeshInstance3D
var _sky_mat: ShaderMaterial          # paints the picture
var _sky_port: SubViewport
var _sky_rect: ColorRect
var _far: ShaderMaterial              # shows it
var _ground: ShaderMaterial
var _lit: Array = []                  # materials that lightning brightens
var _map: Node3D                      # everything that belongs to this map
var _pads: Array = []
var _zones: Array = []                # [node of the person or crate, was waiting]
var _items: Array = []
var _gates: Array = []
var _vents: Array = []
var _whirls: Array = []
var _wells: Array = []
var _meteor: Node3D
var _mark: MeshInstance3D
var _bolt: MeshInstance3D
var _bolt_n := -1
var _air: MeshInstance3D
var _beam: MeshInstance3D
var _flames: Array = []
var _flame_k := 0.0
var _burn: OmniLight3D
var _shine: MeshInstance3D            # the engine lights the air round it
var _spot: SpotLight3D
var _bubble: MeshInstance3D
var _hover: MeshInstance3D
var _crate: Node3D
var _walkers: Array = []              # [node, from, to, age, life]
var _shake := 0.0
var _at := Vector2.ZERO               # where the camera looks (units)
var _deep := 0.0                      # height above the ground, smoothed (camera)
var _wide := 60.0                     # how much it shows across
var _t := 0.0
var _flash := 0.0
var _dust_t := 0.0
var _lean := 0.0
var _foil := Color("d9a441")
var _ship := "pioneer"

static func best_quality() -> int:
	if OS.has_feature("web") or RenderingServer.get_rendering_device() == null:
		return 0
	var chip := RenderingServer.get_video_adapter_name().to_lower()
	if OS.has_feature("mobile") or chip.contains("intel") or chip.contains("llvmpipe"):
		return 1
	return 2

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 1.6
	if quality >= 2:          # (glow is nearly half the frame on an Intel UHD 600)
		_env.glow_enabled = true
		_env.glow_intensity = 0.55
		_env.glow_strength = 1.0
		_env.glow_bloom = 0.03
		_env.glow_hdr_threshold = 1.05
		_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = quality >= 2
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 340.0
	_sun.shadow_blur = 1.4
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 1.2
	add_child(_sun)
	_glow_up = DirectionalLight3D.new()       # lava and acid light the lander and the pads from below
	_glow_up.shadow_enabled = false
	_glow_up.light_energy = 0.42
	_glow_up.basis = Basis.looking_at(Vector3(0.15, 1.0, -0.45))
	_glow_up.visible = false
	add_child(_glow_up)
	cam = Camera3D.new()
	cam.fov = 32.0
	cam.near = 1.0
	cam.far = 1500.0
	add_child(cam)
	cam.current = true
	_sky = MeshInstance3D.new()
	_sky.mesh = QuadMesh.new()
	_sky.position = Vector3(0, 0, -1200)
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(_sky)
	_sky_port = SubViewport.new()
	_sky_port.disable_3d = true
	_sky_port.use_hdr_2d = quality >= 1
	_sky_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_sky_port)
	_sky_rect = ColorRect.new()
	_sky_port.add_child(_sky_rect)
	_far = ShaderMaterial.new()
	_far.shader = Shader.new()
	_far.shader.code = Land.FAR
	_far.set_shader_parameter("pic", _sky_port.get_texture())
	_far.set_shader_parameter("coded", quality == 0)
	_sky.material_override = _far
	fx = Fx.new()
	add_child(fx)
	_burn = OmniLight3D.new()
	_burn.omni_range = 17.0
	_burn.light_color = Color(1.0, 0.72, 0.4)
	_burn.light_energy = 0.0
	add_child(_burn)
	_bubble = _fx_quad(_shader(BUBBLE), Vector2(6.4, 6.4))
	add_child(_bubble)
	_hover = _fx_quad(_shader(JET), Vector2(5.0, 4.6))
	(_hover.material_override as ShaderMaterial).set_shader_parameter("fbm", Land.fbm())
	(_hover.material_override as ShaderMaterial).set_shader_parameter("col", Color(0.35, 0.8, 1.0))
	(_hover.material_override as ShaderMaterial).set_shader_parameter("flip", 1.0)
	add_child(_hover)
	_shine = _halo(self, Vector3.ZERO, 1.0, Color(1.0, 0.6, 0.25, 0.5))
	_shine.visible = false
	_bubble.visible = false
	_hover.visible = false

func W(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x * U, (e.size.y - p.y) * U, z)

static var _shaders := {}
func _shader(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	return m

func _fx_quad(m: Material, s: Vector2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = s
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## A soft round shine round a lamp: the light setting has no bloom, and every world needs its lamps to glow.
func _halo(parent: Node3D, at: Vector3, wide: float, col: Color) -> MeshInstance3D:
	var h := _fx_quad(Fx.soft_mat(true), Vector2(wide, wide))
	h.material_override.albedo_texture = Fx.aura()
	h.material_override.albedo_color = col
	h.material_override.vertex_color_use_as_albedo = false
	h.position = at
	parent.add_child(h)
	return h

const FLAME := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 hot : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 cool : source_color = vec3(1.0, 0.42, 0.08);
uniform float power = 1.0;
void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float y = UV.y;                                  // 0 at the nozzle, 1 at the tip
	float w = mix(0.52, 0.10, pow(y, 0.8)) * (1.0 + 0.08 * sin(TIME * 47.0 + y * 9.0));
	float body = smoothstep(w, w * 0.25, abs(x));
	float core = smoothstep(w * 0.45, 0.0, abs(x)) * smoothstep(0.8, 0.1, y);
	float knots = 0.72 + 0.28 * cos(y * 26.0 - TIME * 30.0) * smoothstep(0.75, 0.1, y);
	float fade = smoothstep(1.0, 0.35, y);
	ALBEDO = (cool * body * 1.5 + hot * core * 2.2) * knots * fade * power;
	ALPHA = clamp(body * fade * power, 0.0, 1.0);
}
"""
const JET := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 col : source_color = vec3(0.5, 0.8, 1.0);
uniform float power = 1.0;
uniform float flip = 0.0;
uniform float off = 0.0;
void fragment() {
	float y = mix(1.0 - UV.y, UV.y, flip);           // 0 where it comes out
	float x = (UV.x - 0.5) * 2.0;
	float w = mix(0.38, 0.95, sqrt(y));
	float a = texture(fbm, vec2(UV.x * 0.45 + off, y * 0.7 - TIME * 0.75 * (1.0 - flip * 0.4))).r;
	float b = texture(fbm, vec2(UV.x * 0.9 - off, y * 1.3 - TIME * 1.15)).r;
	float body = smoothstep(w, w * 0.2, abs(x));
	float m = body * smoothstep(0.25, 0.75, a * 0.65 + b * 0.55) * smoothstep(1.0, 0.55, y) + body * body * 0.35 * smoothstep(0.35, 0.0, y);
	ALBEDO = col * m * 1.5 * power;
	ALPHA = clamp(m * power, 0.0, 1.0);
}
"""
const WHIRL := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 col : source_color;
void fragment() {
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0 + sin(y * 5.0 + TIME * 2.4) * 0.16 * y;
	float w = mix(0.16, 0.8, pow(y, 0.75));
	float r = x / w;
	float d = asin(clamp(r, -1.0, 1.0));
	float a = texture(fbm, vec2(d * 0.22 + TIME * 0.85, y * 0.55 - TIME * 0.12 + d * 0.06)).r;
	float edge = smoothstep(1.0, 0.55, abs(r));
	float m = edge * smoothstep(0.30, 0.68, a) * smoothstep(1.0, 0.7, y) * smoothstep(0.0, 0.04, y);
	ALBEDO = col * (0.55 + 0.7 * a - 0.2 * r);
	ALPHA = m * 0.72;
}
"""
const WELL := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 col : source_color;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q);
	float a = atan(q.y, q.x) / 6.28318;
	float swirl = texture(fbm, vec2(a * 2.0 + 0.55 / (d + 0.12) + TIME * 0.16, d * 1.4 - TIME * 0.05)).r;
	float hole = smoothstep(0.115, 0.095, d);
	float ring = smoothstep(0.10, 0.135, d) * smoothstep(0.24, 0.14, d);
	float arms = smoothstep(0.42, 0.8, swirl) * smoothstep(1.0, 0.15, d) * smoothstep(0.1, 0.2, d);
	float pull = pow(max(0.0, 0.5 + 0.5 * cos((d * 7.0 + TIME * 1.1) * 6.28318 / 2.0)), 12.0) * smoothstep(1.0, 0.6, d) * smoothstep(0.2, 0.4, d) * 0.22;
	ALBEDO = mix(col * (arms * 0.9 + ring * 2.6 + pull), vec3(0.0), hole);
	ALPHA = clamp(max(hole, arms * 0.62 + ring + pull), 0.0, 1.0);
}
"""
const BUBBLE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 col : source_color = vec3(0.3, 0.8, 1.0);
uniform float power = 1.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q);
	float rim = smoothstep(0.62, 0.95, d) * smoothstep(1.0, 0.96, d);
	vec2 h = q * 5.5;
	h.x += step(1.0, mod(floor(h.y), 2.0)) * 0.5;
	vec2 f = abs(fract(h) - 0.5);
	float cell = smoothstep(0.40, 0.5, max(f.x, f.y)) * smoothstep(1.0, 0.3, d) * 0.22;
	float sweep = pow(max(0.0, 1.0 - abs(q.y - sin(TIME * 2.2)) * 3.0), 3.0) * smoothstep(1.0, 0.8, d) * 0.22;
	float v = (rim * 1.1 + cell + sweep + 0.05 * smoothstep(1.0, 0.99, d)) * power;
	ALBEDO = col * v * 1.6;
	ALPHA = clamp(v, 0.0, 1.0);
}
"""
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 col : source_color = vec3(0.4, 1.0, 0.5);
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float y = 1.0 - UV.y;
	float run = pow(0.5 + 0.5 * sin(y * 16.0 + TIME * 3.2), 6.0) * 0.4;
	float v = (0.22 + run) * pow(1.0 - y, 1.7) * (0.45 + 0.55 * smoothstep(0.75, 1.0, x)) * smoothstep(1.0, 0.985, x);
	ALBEDO = col * v * 1.5;
	ALPHA = clamp(v, 0.0, 1.0);
}
"""
## Weather in the air: a cloud of quads that wander round the camera, moved by the graphics chip alone.
const AIR := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform vec3 drift = vec3(0.0, -6.0, 0.0);
uniform vec3 middle = vec3(0.0);
uniform vec3 box = vec3(120.0, 160.0, 60.0);
uniform vec2 shape = vec2(0.3, 0.3);
uniform float wobble = 1.0;
uniform float much = 0.6;
varying float a;
void vertex() {
	vec3 home = vec3(COLOR.r, COLOR.g, COLOR.b) * box;
	vec3 p = home + drift * TIME * (0.7 + 0.6 * COLOR.r) + vec3(sin(TIME * 0.9 + COLOR.g * 40.0), 0.0, 0.0) * wobble;
	p = mod(p - middle, box) - box * 0.5 + middle;
	vec2 c = UV - 0.5;
	vec2 dir = normalize(drift.xy + vec2(0.001, 0.0));
	vec2 off = shape.y > shape.x * 3.0 ? dir * c.y * shape.y + vec2(dir.y, -dir.x) * c.x * shape.x : c * shape;
	VERTEX = p + vec3(off * (0.6 + 0.8 * COLOR.b), 0.0);
	a = COLOR.g;
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = col;
	ALPHA = smoothstep(1.0, 0.1, d) * much * (0.4 + 0.6 * a);
}
"""

# ---------- building a map ----------

func setup(engine, foil: Color, cabin: Color) -> void:
	e = engine
	look = Land.LOOK[e.world_index()]
	if _map:
		_map.queue_free()
	_map = Node3D.new()
	add_child(_map)
	fx.clear()
	_walkers = []
	_flash = 0.0
	_sun.light_color = Color(look.sun)
	_sun.light_energy = SUN * float(look.e)
	Models.sky(Color(look.lo), Color(look.hi).lerp(Color(look.lo), 0.2), Land.fbm())
	_env.ambient_light_color = Color(look.amb)
	_env.ambient_light_energy = float(look.ae) * 1.7
	_env.background_color = Color(look.lo)
	_sky_mat = Land.sky_mat(look)
	_sky_mat.set_shader_parameter("skull", skull)
	if skull:
		_sky_mat.set_shader_parameter("skull_tex", skull_tex)
	_sky_rect.material = _sky_mat
	_sun.basis = Basis.looking_at(-Land.Paint.to_sun(look))
	land = Land.new()
	Land.fine = quality
	var ground: MeshInstance3D = land.make(e, look)
	_ground = ground.material_override
	_map.add_child(ground)
	_lit = land.scatter(e, look, _map, [90, 170, 320][quality])
	_lit.append(land.ranges(e, look, _map))
	_lit.append(_ground)
	_glow_up.visible = land.lake_mat != null
	if land.lake_mat:
		_lit.append(land.lake_mat)
		_glow_up.light_color = Color(look.gcol)
	_make_pads()
	_make_things()
	_make_air()
	set_lander(e.ship, foil, cabin)
	resize(picture)
	_place_camera(1.0, true)

func _make_pads() -> void:
	_pads = []
	var stands: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 5 + e.level
	for p in e.pads:
		var goal: bool = e.goal_pad == _pads.size() and e.mission in ["precision", "fuel", "cargo", "rescue"]
		var col := Color(0.35, 1.0, 0.5) if goal or not e.mission in ["precision", "fuel", "cargo", "rescue"] else Color(0.55, 0.7, 1.0)
		var w: float = (p.x1 - p.x0) * U
		var n: Node3D = Models.pad(w, p.get("air", false), col)
		n.position = W(Vector2((p.x0 + p.x1) / 2.0, p.y))
		_map.add_child(n)
		_pads.append(n)
		for s in [-1.0, 1.0]:
			_halo(n, Vector3(s * (w / 2.0 - 0.12), 0.4, 2.9), 2.6, Color(col, 0.55))
		if not p.get("air", false):
			var b: Node3D = Models.base(r, Color(1.6, 1.25, 0.7))
			b.position = Vector3(n.position.x + r.randf_range(-3.0, 3.0), n.position.y - 0.1, -9.5)
			b.rotation.y = r.randf_range(-0.25, 0.25)
			_map.add_child(b)
			_halo(b, Vector3(0.6, 1.2, 2.7), 9.0, Color(1.0, 0.72, 0.35, 0.22))
			stands.append(Vector4(p.x0 * U, p.x1 * U, n.position.y, b.position.x))
			if w > 8.0:
				var rv: Node3D = Models.rover_simple()
				rv.position = Vector3(n.position.x + (w / 2.0 + 1.5) * (1 if r.randf() < 0.5 else -1), n.position.y, -6.2)
				rv.rotation.y = r.randf_range(-0.8, 0.8)
				rv.position.y = land.height(rv.position.x, -6.2)
				_map.add_child(rv)
	land.stand(stands)
	_beam = _fx_quad(_shader(BEAM), Vector2(1, 22))
	_map.add_child(_beam)

func _make_things() -> void:
	_zones = []
	for z in e.zones:
		var c := Vector2((z.x0 + z.x1) / 2.0, z.y)
		var s: Node3D = Models.spot((z.x1 - z.x0) * U)
		s.position = W(c)
		_map.add_child(s)
		var who: Node3D = Models.crate() if e.mission == "cargo" else Models.astronaut()
		who.position = W(c, 1.6)
		if e.mission != "cargo":
			who.scale = Vector3.ONE * 1.35
		_map.add_child(who)
		_zones.append([who, true])
	_items = []
	for it in e.items:
		var n := Node3D.new()
		n.position = W(it.pos)
		n.add_child(Models.item(it.kind, Color(look.gcol) if int(look.glow) in [2, 4] else Color("4fd8ff")))
		n.get_child(0).scale = Vector3.ONE * 1.5
		var h := _fx_quad(Fx.soft_mat(true), Vector2(6, 6))
		var hc: Color = {"crystal": Color(0.35, 0.8, 1.0, 0.4), "fuel": Color(1.0, 0.45, 0.2, 0.35), "battery": Color(0.3, 0.6, 1.0, 0.4), "repair": Color(0.3, 1.0, 0.4, 0.35)}[it.kind]
		h.material_override.albedo_color = hc
		h.material_override.vertex_color_use_as_albedo = false
		h.position.z = -0.8
		n.add_child(h)
		_map.add_child(n)
		_items.append(n)
	_gates = []
	for g in e.gates:
		var n: MeshInstance3D = Models.gate(e.GATE_R * U)
		n.position = W(g.pos)
		var d := Vector3(g.dir.x, -g.dir.y, 0.0).normalized()
		n.quaternion = Quaternion(Vector3.UP, (d * 0.55 + Vector3(0, 0, 0.84)).normalized())
		_map.add_child(n)
		_gates.append(n)
	_vents = []
	for v in e.vents:
		var tall: float = e.VENT_TALL * U * (1.0 if v.kind == "ice" else (0.8 if v.kind == "lava" else 0.6))
		var m := _shader(JET)
		m.set_shader_parameter("fbm", Land.fbm())
		m.set_shader_parameter("col", {"ice": Color(0.65, 0.9, 1.0), "lava": Color(1.0, 0.36, 0.08), "gas": Color(0.55, 1.0, 0.2)}[v.kind])
		m.set_shader_parameter("off", randf())
		var n := _fx_quad(m, Vector2(8.4, tall))
		n.position = W(Vector2(v.x, v.y)) + Vector3(0, tall / 2.0 - 0.6, 0.6)
		_map.add_child(n)
		var mouth := MeshInstance3D.new()
		var b := Models.Build.new()
		b.turn(Vector3.ZERO, [[2.3, -0.6], [1.5, 0.55], [1.0, 0.6], [0.7, 0.1]], 11, Color(look.side).lightened(0.1), true)
		b.into(mouth, Models.mat("rock"))
		var g := Models.Build.new()
		g.turn(Vector3(0, 0.32, 0), [[0.95, 0.0], [0.0, 0.03]], 10, {"ice": Color(0.6, 0.9, 1.0), "lava": Color(1.0, 0.4, 0.1), "gas": Color(0.5, 1.0, 0.2)}[v.kind], true)
		g.into(mouth, Models.mat("light"), false)
		mouth.position = W(Vector2(v.x, v.y))
		mouth.visible = not e.wet(v.x)       # out of the lake it comes without a mouth
		_map.add_child(mouth)
		_vents.append(n)
	_whirls = []
	for w in e.whirls:
		var m := _shader(WHIRL)
		m.set_shader_parameter("fbm", Land.fbm())
		m.set_shader_parameter("col", Color(look.top).lightened(0.15))
		var n := _fx_quad(m, Vector2(13, 24))
		_map.add_child(n)
		_whirls.append(n)
	_wells = []
	for w in e.wells:
		var m := _shader(WELL)
		m.set_shader_parameter("fbm", Land.fbm())
		m.set_shader_parameter("col", Color(look.gcol) if int(look.glow) else Color("8a7aff"))
		var n := _fx_quad(m, Vector2(1, 1) * e.WELL_R * U * 1.7)
		n.position = W(w.pos, -1.0)
		_map.add_child(n)
		_wells.append(n)
	_meteor = Node3D.new()
	var rock := MeshInstance3D.new()
	rock.mesh = Models.rock(9)
	rock.scale = Vector3.ONE * 4.6
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("3a2a24")
	rm.emission_enabled = true
	rm.emission = Color(1.0, 0.35, 0.08)
	rm.emission_energy_multiplier = 0.7
	rock.material_override = rm
	_meteor.add_child(rock)
	_meteor.visible = false
	_map.add_child(_meteor)
	_mark = Models.gate(4.2)
	_mark.visible = false
	_map.add_child(_mark)
	_bolt = MeshInstance3D.new()
	_bolt.mesh = ImmediateMesh.new()
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(2.2, 2.4, 3.0)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt.material_override = bm
	_map.add_child(_bolt)

func _make_air() -> void:
	_air = null
	var kind: String = look.air
	if kind == "" or (quality == 0 and kind != "rain"):
		return
	var n: int = {"dust": 60, "snow": 150, "ash": 90, "motes": 70, "rain": 240}[kind] / (2 if quality < 2 else 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var c := Color(randf(), randf(), randf())
		for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(c)
			st.set_uv(q)
			st.add_vertex(Vector3.ZERO)
	_air = MeshInstance3D.new()
	_air.mesh = st.commit()
	_air.custom_aabb = AABB(Vector3(-400, -200, -200), Vector3(1100, 800, 400))
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _shader(AIR)
	var set_: Array = {
		"dust": [Color(look.top).lightened(0.2), Vector3(14, 0.6, 0), Vector2(5.0, 0.5), 3.0, 0.10],
		"snow": [Color.WHITE, Vector3(-2.5, -5, 0), Vector2(0.36, 0.36), 2.0, 0.85],
		"ash": [Color(1.0, 0.55, 0.25), Vector3(1.5, 3.0, 0), Vector2(0.28, 0.28), 2.5, 0.9],
		"motes": [Color(look.gcol).lightened(0.2), Vector3(0.7, 1.2, 0), Vector2(0.4, 0.4), 3.0, 0.7],
		"rain": [Color(0.7, 0.8, 1.0), Vector3(-12, -85, 0), Vector2(0.09, 4.2), 0.0, 0.42]}[kind]
	m.set_shader_parameter("col", set_[0])
	m.set_shader_parameter("drift", set_[1])
	m.set_shader_parameter("shape", set_[2])
	m.set_shader_parameter("wobble", set_[3])
	m.set_shader_parameter("much", set_[4])
	_air.material_override = m
	_map.add_child(_air)

func set_lander(ship: String, foil: Color, cabin: Color) -> void:
	_ship = ship
	_foil = foil
	if lander:
		lander.queue_free()
	lander = Models.lander(ship, foil, cabin, skull_tex if skull else null)
	add_child(lander)
	_flames = []
	for at in lander.get_meta("nozzles"):
		for turn in 2:
			var f := _fx_quad(_shader(FLAME), Vector2(1.7, 1.0))
			f.position = at
			f.rotation.y = turn * PI / 2.0
			f.set_meta("at", at)
			if skull:
				(f.material_override as ShaderMaterial).set_shader_parameter("cool", Color(0.15, 1.0, 0.25))
			lander.add_child(f)
			_flames.append(f)
	_crate = Models.crate()
	_crate.scale = Vector3.ONE * 0.8
	_crate.position = Vector3(0, -1.75, 1.0)
	_crate.visible = false
	lander.add_child(_crate)

## How finely the 3D part is drawn on this device (of the picture's own size), and its edges.
static func set_port(port: SubViewport, q: int) -> void:
	port.msaa_3d = Viewport.MSAA_2X if q >= 2 else Viewport.MSAA_DISABLED
	port.scaling_3d_scale = [0.7, 0.75, 1.0][q]
	port.positional_shadow_atlas_size = 0

func resize(s: Vector2) -> void:
	picture = s
	if cam == null:
		return
	var a := s.x / maxf(1.0, s.y)
	var h := 2.0 * 1200.0 * tan(deg_to_rad(16.0))
	(_sky.mesh as QuadMesh).size = Vector2(h * a, h) * 1.01
	var px := s * minf(1.0, 1280.0 / maxf(s.x, s.y))
	_sky_port.size = Vector2i(maxi(8, int(px.x)), maxi(8, int(px.y)))
	_sky_rect.size = Vector2(_sky_port.size)
	_sky_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _sky_mat:
		_sky_mat.set_shader_parameter("aspect", a)
		_sky_mat.set_shader_parameter("grow", 1.0 if a < 1.0 else 1.25)
		_sky_mat.set_shader_parameter("at", Vector2(0.40, 0.62) if a < 1.0 else Vector2(0.52, 0.56))

# ---------- every frame ----------

## Behind the menus it moves by itself (the game under the menus is paused); in a flight the flight node calls tick.
var awake := true

func _process(dt: float) -> void:
	if land:
		land.paint_next()
	if menu != "" and awake:
		tick(minf(dt, 0.05), false)

func tick(dt: float, thrust: bool) -> void:
	if e == null or lander == null:
		return
	_t += dt
	_dust_t += dt
	var flying: bool = e.state in ["flying", "landed"]
	if menu != "":
		_tick_menu(dt)
	else:
		lander.visible = flying
		lander.position = W(e.pos)
		_lean = lerpf(_lean, clampf(e.vel.x * 0.0035, -0.4, 0.4), clampf(dt * 3.0, 0.0, 1.0))
		lander.rotation = Vector3(0.0, 0.32 + _lean, -e.angle)
		_flame(dt, thrust and e.state == "flying", e.active.boost > 0.0)
		_place_camera(dt, false)
	_tick_map(dt)
	fx.tick(dt, _floor_at, e.gravity() * U * 2.2)
	_flash = maxf(0.0, _flash - dt * 3.0)
	_far.set_shader_parameter("flash", _flash)
	for m in _lit:
		m.set_shader_parameter("flash", _flash)
	_ground.set_shader_parameter("under", Vector4(lander.position.x + (lander.position.y - _floor_at(lander.position.x)) * 0.12, lander.position.y - 1.0, 0.62 if lander.visible else 0.0, _flame_k))
	if land.lake_mat:
		land.lake_mat.set_shader_parameter("under", _ground.get_shader_parameter("under"))
		_tick_lake(dt)
	_ground.set_shader_parameter("burn_", _burn.light_color)
	_sun.light_energy = SUN * float(look.e) + _flash * 2.0
	if _air:
		(_air.material_override as ShaderMaterial).set_shader_parameter("middle", Vector3(cam.position.x, cam.position.y - 8.0, 14.0))
		var wide := maxf(_wide * 1.4, _wide * 1.4 * picture.x / picture.y)
		(_air.material_override as ShaderMaterial).set_shader_parameter("box", Vector3(wide, _wide * 1.5 * maxf(1.0, picture.y / picture.x), 60.0))

## Sparks and bubbles over the lava / acid, somewhere in the picture.
func _tick_lake(dt: float) -> void:
	if quality == 0 or randf() > dt * 7.0:
		return
	var at := Vector3(cam.position.x + randf_range(-0.6, 0.6) * _wide, land.lake + 0.2, randf_range(-30.0, 34.0))
	if land.height(at.x, at.z) > land.lake - 0.6:
		return
	if e.liquid() == "lava":
		for i in 4:
			fx.puff(true, at, Vector3(randf_range(-2.5, 2.5), randf_range(4, 10), randf_range(-1, 1)), randf_range(0.8, 1.6), 0.45, 0.1, Color(1.0, 0.55, 0.15, 0.95), 0.3, 7.0)
		fx.puff(true, at, Vector3(0, 0.6, 0), 0.7, 0.8, 3.4, Color(1.0, 0.5, 0.1, 0.5), 1.0)
	else:
		fx.puff(true, at, Vector3(0, 0.5, 0), 0.8, 0.5, 2.0, Color(0.6, 1.0, 0.3, 0.45), 1.0)
		fx.puff(false, at + Vector3(0, 0.6, 0), Vector3(randf_range(0.5, 1.5), 1.6, 0), 2.6, 1.4, 6.0, Color(0.55, 0.85, 0.3, 0.13), 0.4)

func _floor_at(x: float) -> float:
	return (e.size.y - e.ground_at(x / U)) * U

func _flame(dt: float, on: bool, boost: bool) -> void:
	_flame_k = move_toward(_flame_k, (1.7 if boost else 1.0) if on or boost else 0.0, dt * 9.0)
	var long := _flame_k * randf_range(2.6, 3.4)
	for f in _flames:
		f.visible = _flame_k > 0.02
		f.scale = Vector3(1.0 + 0.35 * (_flame_k - 1.0), maxf(0.01, long), 1.0)
		f.position = f.get_meta("at") + Vector3(0, -long / 2.0 - 0.2, 0)
		var m: ShaderMaterial = f.material_override
		m.set_shader_parameter("power", minf(1.0, _flame_k * 1.2))
		if not skull:
			m.set_shader_parameter("cool", Color(0.25, 0.55, 1.0) if boost else Color(1.0, 0.42, 0.08))
	_burn.light_energy = _flame_k * randf_range(3.2, 4.4) if quality >= 2 else 0.0   # else the ground shader does it
	_burn.light_color = Color(0.4, 1.0, 0.45) if skull else (Color(0.5, 0.7, 1.0) if boost else Color(1.0, 0.72, 0.4))
	_burn.position = lander.position + lander.basis * Vector3(0, -3.0, 0.8)
	_shine.visible = _flame_k > 0.05 and lander.visible
	_shine.position = lander.position + lander.basis * Vector3(0, -2.4, 0.9)
	_shine.scale = Vector3.ONE * _flame_k * randf_range(11.0, 12.4)
	(_shine.material_override as StandardMaterial3D).albedo_color = Color(_burn.light_color, 0.38)
	if _flame_k < 0.3 or _dust_t < 0.05:
		return
	_dust_t = 0.0
	var down := lander.basis * Vector3(0, -1, 0)
	fx.puff(false, lander.position + down * (2.0 + long) + Vector3(0, 0, -0.5), down * 7.0 + Vector3(randf_range(-1, 1), 0, 0), 0.9, 0.6, 2.4, Color(Color(look.haze).lightened(0.35), 0.09))
	var gy := _floor_at(lander.position.x)
	var h := lander.position.y - 1.8 - gy
	if h < 11.0:                        # the engine blows dust along the ground
		var k := 1.0 - h / 11.0
		for s in [-1.0, 1.0]:
			fx.puff(false, Vector3(lander.position.x + s * randf_range(0.5, 2.0), gy + 0.5, randf_range(0.5, 3.0)),
				Vector3(s * randf_range(7, 16) * (0.4 + k), randf_range(0.5, 3.0), randf_range(-1, 3)), randf_range(0.6, 1.3), 0.9, 4.5, Color(Color(look.top).lightened(0.1), 0.34 * k), 2.0)

func _tick_map(dt: float) -> void:
	for i in _pads.size():
		var p: Dictionary = e.pads[i]
		if p.get("air", false):
			_pads[i].position = W(Vector2((p.x0 + p.x1) / 2.0, p.y))
			_pads[i].position.y += 0.0
	var g: Dictionary = e.goal() if menu == "" and e.state == "flying" and e.docked.is_empty() else {}
	_beam.visible = not g.is_empty() and g.kind in ["pad", "person", "crate"]
	if _beam.visible:
		var wd := 8.0
		if g.kind == "pad":
			for p in e.pads:
				if absf((p.x0 + p.x1) / 2.0 - g.pos.x) < 2.0:
					wd = (p.x1 - p.x0) * U
		_beam.scale = Vector3(wd, 1, 1)
		_beam.position = W(g.pos, 0.4) + Vector3(0, 11.0, 0)
		(_beam.material_override as ShaderMaterial).set_shader_parameter("col", Color(0.35, 1.0, 0.5) if g.kind == "pad" else Color(1.0, 0.65, 0.2))
	for i in _zones.size():
		_tick_zone(i, dt)
	for i in _items.size():
		var n: Node3D = _items[i]
		n.visible = not e.items[i].taken
		n.position.y = W(e.items[i].pos).y + sin(_t * 1.8 + i * 1.7) * 0.5
		n.get_child(0).rotation.y = _t * 1.4 + i
	for i in _gates.size():
		var m: StandardMaterial3D = _gates[i].material_override
		var next: bool = i == e.gate_i
		m.albedo_color = Color(0.3, 1.0, 0.5, 0.10) if e.gates[i].done else (Color(1.8, 1.25, 0.3, 0.95) if next else Color(0.45, 0.75, 1.3, 0.45 if i == e.gate_i + 1 else 0.2))
		_gates[i].scale = Vector3.ONE * (1.0 + (0.045 * sin(_t * 6.0) if next else 0.0))
	for i in _vents.size():
		var v: Dictionary = e.vents[i]
		var k: float = e.vent_power(v)
		var n: MeshInstance3D = _vents[i]
		n.visible = k > 0.01
		(n.material_override as ShaderMaterial).set_shader_parameter("power", 1.0 if k >= 1.0 else k * 0.9)
		if k >= 1.0 and randf() < dt * 14.0:
			var at := W(Vector2(v.x, v.y), 1.0)
			if v.kind == "lava":
				fx.puff(true, at, Vector3(randf_range(-3, 3), randf_range(14, 26), 1), 1.3, 0.9, 0.3, Color(1.0, 0.45, 0.1, 0.9), 0.2, 16.0)
			else:
				fx.puff(false, at + Vector3(0, 3, 0), Vector3(randf_range(-2, 2), randf_range(12, 20), 0), 1.2, 1.2, 5.0, Color(0.9, 0.97, 1.0, 0.25) if v.kind == "ice" else Color(0.5, 0.9, 0.2, 0.25), 0.8)
	for i in _whirls.size():
		var x: float = e.whirl_x(e.whirls[i])
		_whirls[i].position = Vector3(x * U, _floor_at(x * U) + 11.6, 0.5)
		if randf() < dt * 9.0:
			fx.puff(false, _whirls[i].position + Vector3(randf_range(-2, 2), -11, 1), Vector3(randf_range(-7, 7), randf_range(1, 4), 0), 0.9, 0.8, 3.0, Color(Color(look.top), 0.35))
	for i in _wells.size():
		_wells[i].position = W(e.wells[i].pos, -1.0)
	_tick_sky(dt)
	var left: Array = []
	for w in _walkers:
		w[3] += dt
		if w[3] >= w[4]:
			w[0].queue_free()
			continue
		w[0].position = (w[1] as Vector3).lerp(w[2], w[3] / w[4])
		_walk(w[0], _t * 9.0)
		left.append(w)
	_walkers = left
	var sh: float = e.active.shield if menu == "" else 0.0
	_bubble.visible = sh > 0.0 and lander.visible
	_bubble.position = lander.position + Vector3(0, 0, 1.6)
	(_bubble.material_override as ShaderMaterial).set_shader_parameter("power", 1.0 if sh > 1.2 else 0.45 + 0.55 * absf(sin(_t * 9.0)))
	_hover.visible = menu == "" and e.active.hover > 0.0 and lander.visible
	_hover.position = lander.position + Vector3(0, -3.6, 0.8)
	_crate.visible = menu == "" and e.cargo > 0

func _tick_zone(i: int, dt: float) -> void:
	var z: Dictionary = e.zones[i]
	var who: Node3D = _zones[i][0]
	var there: bool = int(z.wait) > 0 or int(z.crate) > 0
	if there and not _zones[i][1]:
		who.position = W(Vector2((z.x0 + z.x1) / 2.0, z.y), 1.6)
	_zones[i][1] = there
	who.visible = there
	if not there or e.mission == "cargo":
		return
	if not e.docked.is_empty() and e.docked == z and e.aboard < e.SEATS:      # run to the lander
		var to := Vector3(lander.position.x, who.position.y, 1.6)
		var d := to.x - who.position.x
		who.position.x = move_toward(who.position.x, to.x, dt * 5.0)
		who.rotation.y = lerp_angle(who.rotation.y, PI / 2.0 * signf(d) if absf(d) > 0.2 else PI, minf(1.0, dt * 9.0))
		_walk(who, _t * 11.0)
	else:                                                                      # waving, with little jumps
		who.rotation.y = 0.0
		for q in [["ArmL", -2.5 + 0.5 * sin(_t * 7.0 + i)], ["ArmR", 2.5 - 0.5 * sin(_t * 7.0 + i)]]:
			who.get_node(q[0]).rotation = Vector3(0, 0, q[1])
		who.position.y = W(Vector2(0, z.y)).y + absf(sin(_t * 3.0 + i * 2.0)) * 0.35
		for q in ["LegL", "LegR"]:
			who.get_node(q).rotation = Vector3.ZERO

func _walk(who: Node3D, k: float) -> void:
	for q in [["ArmL", 0.7], ["ArmR", -0.7], ["LegL", -0.8], ["LegR", 0.8]]:
		who.get_node(q[0]).rotation = Vector3(sin(k) * q[1], 0, 0)

## Meteors and lightning: a mark on the ground first, then the thing itself.
func _tick_sky(_dt: float) -> void:
	var m: Dictionary = e.meteor() if menu == "" and e.state == "flying" else {}
	_meteor.visible = not m.is_empty() and m.k > 0.0
	_mark.visible = not m.is_empty()
	if _mark.visible:
		_mark.position = W(m.to, 1.0) + Vector3(0, 0.4, 0)
		_mark.scale = Vector3.ONE * (1.0 + 0.12 * sin(_t * 14.0))
		(_mark.material_override as StandardMaterial3D).albedo_color = Color(1.8, 0.35, 0.2, 0.55 + 0.4 * sin(_t * 14.0))
	if _meteor.visible:
		_meteor.position = W(m.from.lerp(m.to, minf(1.0, m.k)))
		_meteor.rotation = Vector3(_t * 3.0, _t * 2.0, 0)
		fx.puff(true, _meteor.position + Vector3(0, 0, 0.6), Vector3(randf_range(-2, 2), randf_range(-1, 3), 0), 0.5, 4.2, 1.2, Color(1.0, 0.5, 0.15, 0.6))
		fx.puff(false, _meteor.position, Vector3(randf_range(-1, 1), 1, -1), 1.5, 2.2, 5.0, Color(0.16, 0.13, 0.13, 0.35))
		if m.k > 0.97 and m.n != _hit:
			_hit = m.n
			fx.boom(W(m.to), Color(look.side))
			fx.ring(W(m.to), Color(Color(look.top), 0.6), 14, 12.0)
			_shake = maxf(_shake, 0.8)
			if boom_heard.is_valid():
				boom_heard.call("meteor", absf(m.to.x - e.pos.x))
	var b: Dictionary = e.bolt() if menu == "" and e.state == "flying" else {}
	var im: ImmediateMesh = _bolt.mesh
	if b.is_empty():
		if im.get_surface_count():
			im.clear_surfaces()
		return
	var x: float = b.x * U
	var gy := _floor_at(x)
	if b.k < 1.0:
		_mark.visible = true
		_mark.position = Vector3(x, gy + 0.4, 1.0)
		_mark.scale = Vector3.ONE * (1.4 - 0.7 * b.k)
		(_mark.material_override as StandardMaterial3D).albedo_color = Color(0.9, 1.2, 2.2, 0.35 + 0.6 * b.k)
		if randf() < 0.3:
			fx.puff(true, Vector3(x + randf_range(-2.5, 2.5), gy + randf_range(0, 6), 1.0), Vector3(0, 9, 0), 0.4, 0.5, 0.1, Color(0.6, 0.75, 1.0, 0.9))
		return
	if b.n != _bolt_n:
		_bolt_n = b.n
		_flash = 1.0
		_shake = maxf(_shake, 0.7)
		fx.sparks(Vector3(x, gy + 0.5, 0), Color(0.7, 0.85, 1.0), 22, 18.0)
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_zap(im, Vector3(x + randf_range(-14, 14), gy + 170.0, 0.5), Vector3(x, gy, 0.5), 0.75, 2)
		im.surface_end()
		if boom_heard.is_valid():
			boom_heard.call("bolt", absf(b.x - e.pos.x))

var _hit := -1
var boom_heard := Callable()       # the game: a meteor or a bolt came down (kind, how far away)

func _zap(im: ImmediateMesh, a: Vector3, b: Vector3, w: float, forks: int) -> void:
	var n := 14
	var p := a
	for i in n:
		var q := a.lerp(b, float(i + 1) / n)
		if i < n - 1:
			q += Vector3(randf_range(-1, 1), 0, 0) * a.distance_to(b) * 0.045
		for v in [p + Vector3(-w, 0, 0), p + Vector3(w, 0, 0), q + Vector3(w, 0, 0), p + Vector3(-w, 0, 0), q + Vector3(w, 0, 0), q + Vector3(-w, 0, 0)]:
			im.surface_add_vertex(v * Vector3(1, 1, 1))
		if forks > 0 and i in [4, 8]:
			_zap(im, q, q + Vector3(randf_range(-26, 26), -randf_range(18, 40), 0), w * 0.45, 0)
		p = q

# ---------- the camera ----------

func _place_camera(dt: float, now: bool) -> void:
	var a := picture.x / maxf(1.0, picture.y)
	var alt: float = clampf(e.altitude() * U, 0.0, 90.0)
	# close to the ground it comes nearer, high up and fast it draws back
	var want: float = lerpf(28.0, 50.0, smoothstep(6.0, 60.0, alt)) + e.vel.length() * U * 0.5
	if a > 1.0:
		want *= lerpf(1.0, 1.35, clampf(a - 1.0, 0.0, 1.0))
	if e.mission == "race":
		want = maxf(want, 62.0 if a < 1.0 else 88.0)
	var to: Vector2 = Vector2(e.pos.x, e.size.y - e.pos.y) * U
	to += Vector2(e.vel.x, -e.vel.y) * U * Vector2(0.55, 0.7)
	var g: Dictionary = e.goal() if e.state == "flying" else {}
	if not g.is_empty():
		var d: Vector2 = Vector2(g.pos.x - e.pos.x, e.pos.y - g.pos.y) * U
		to += Vector2(clampf(d.x * 0.18, -10.0, 10.0), clampf(d.y * 0.18, -9.0, 9.0))
	# the thumbs cover the bottom of a tall screen: look a little lower than the lander
	to.y -= (0.10 if a < 1.0 else 0.03) * want / a
	if e.mission != "race" and e.docked.is_empty():
		# The ground under it stays in the picture as long as it can (owner 2026-12-30: "flying blind"): first the
		# lander moves up to a quarter from the top, then the camera draws back. Higher than that: the HUD's scope.
		var low := 0.72 if a < 1.0 else 0.86           # how far down the ground may lie (thumbs, words)
		_deep = lerpf(_deep, alt, 1.0 if now else clampf(dt * 2.0, 0.0, 1.0))
		want = clampf(_deep / (low - 0.25) * a, want, want * 1.3)
		var top := maxf(0.25, low - _deep / (want / a))
		to.y = minf(to.y, (e.size.y - e.pos.y) * U - (0.5 - top) * want / a)
	var k := 1.0 if now else clampf(dt * 3.2, 0.0, 1.0)
	_wide = lerpf(_wide, want, 1.0 if now else clampf(dt * 1.6, 0.0, 1.0))
	_at = _at.lerp(to, k)
	var half := _wide / 2.0
	var x := clampf(_at.x, half * 0.8, e.size.x * U - half * 0.8)
	var high := _wide / a
	var dist := high / 2.0 / tan(deg_to_rad(16.0))
	_shake = maxf(0.0, _shake - dt * 1.8)
	var s := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 1.3
	var pitch := deg_to_rad(7.0)
	cam.position = Vector3(x + s.x, _at.y + s.y + sin(pitch) * dist, cos(pitch) * dist)
	cam.rotation = Vector3(-pitch, 0, 0)

## Behind the menus: the lander over the first pad, the camera close and slowly going round.
func _tick_menu(dt: float) -> void:
	var p: Dictionary = e.pads[1 if e.pads.size() > 1 else 0]
	var base := W(Vector2((p.x0 + p.x1) / 2.0, p.y))
	lander.visible = true
	var a := picture.x / maxf(1.0, picture.y)
	var up := 1.8
	var turn := 0.35
	if menu == "home":
		up = 1.8 + 3.4 + 1.5 * sin(_t * 0.7)
		turn = 0.35 + 0.25 * sin(_t * 0.4)
	else:
		turn = _t * 0.5
	lander.position = base + Vector3(sin(_t * 0.5) * 0.5 if menu == "home" else 0.0, up, 0)
	lander.rotation = Vector3(0, turn, sin(_t * 0.5 + 1.0) * 0.04 if menu == "home" else 0.0)
	_flame(dt, menu == "home", false)
	if menu == "home":
		_flame_k = minf(_flame_k, 0.55)
	var high := (30.0 if a < 1.0 else 17.0) if menu == "home" else (17.0 if a < 1.0 else 10.0)
	_wide = high * a
	var dist := high / 2.0 / tan(deg_to_rad(16.0))
	var yaw := sin(_t * 0.13) * 0.16
	var pitch := 0.05 if menu == "home" else 0.12
	# tall: the lander above the middle, the words below; wide: the lander on the right
	var aim := lander.position * Vector3(1, 0, 1) + Vector3(0, base.y + (3.2 if menu == "home" else 1.8), 0)
	var off: Vector2 = menu_at * Vector2(high * a, high) * 0.5
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	cam.basis = b
	cam.position = aim + b * Vector3(-off.x, -off.y, dist)

var menu_at := Vector2(0.0, 0.12)      # where on the picture the lander hangs behind a menu (-1..1)

# ---------- what happened ----------

func on_event(ev: Array) -> void:
	var at := lander.position
	match str(ev[0]):
		"bump":
			fx.sparks(W(ev[2]), Color(1.0, 0.8, 0.4), 12, 11.0)
			fx.ring(W(ev[2]), Color(Color(look.top), 0.4), 8, 7.0)
			_shake = maxf(_shake, clampf(float(ev[1]) / 90.0, 0.25, 0.9))
		"hurt":
			if not str(ev[2]) in e.STEADY:
				_shake = maxf(_shake, 0.6)
				fx.sparks(at, Color(1.0, 0.6, 0.25), 14, 13.0)
		"splash", "burn":
			var hot: bool = ev[1] == "lava"
			var q := W(ev[2], 1.6)
			var c := Color(1.0, 0.5, 0.12, 0.95) if hot else Color(0.6, 1.0, 0.25, 0.9)
			for i in (16 if ev[0] == "splash" else 6):
				fx.puff(true, q + Vector3(randf_range(-2.0, 2.0), 0, 0), Vector3(randf_range(-7, 7), randf_range(5, 14), randf_range(-1, 3)), randf_range(0.5, 1.1), 0.9, 0.2, c, 0.4, 16.0)
			for i in 3:
				fx.puff(false, q + Vector3(randf_range(-1.5, 1.5), 1.0, 0), Vector3(randf_range(-1, 1), randf_range(4, 8), 0), 1.4, 1.2, 5.0, Color(0.12, 0.10, 0.10, 0.45) if hot else Color(0.6, 0.85, 0.35, 0.3), 1.0)
			_shake = maxf(_shake, 0.45 if ev[0] == "splash" else 0.25)
		"blocked":
			fx.puff(true, at + Vector3(0, 0, 2), Vector3.ZERO, 0.35, 6.0, 10.0, Color(0.35, 0.8, 1.0, 0.7))
		"use":
			if ev[1] == "boost":
				fx.puff(true, at + Vector3(0, -2, 1), Vector3.ZERO, 0.4, 3.0, 11.0, Color(0.4, 0.65, 1.0, 0.8))
				_shake = maxf(_shake, 0.35)
			else:
				fx.puff(true, at + Vector3(0, 0, 1), Vector3.ZERO, 0.4, 8.0, 3.0, Color(0.35, 0.8, 1.0, 0.6))
		"dock", "land":
			fx.ring(at + Vector3(0, -1.7, 0), Color(Color(look.top).lightened(0.15), 0.5), 16, 11.0)
			_shake = maxf(_shake, 0.12 if ev.size() > 1 and ev[1] else 0.55)
		"item", "gate":
			var c: Color = {"fuel": Color(1.0, 0.55, 0.2), "repair": Color(0.4, 1.0, 0.5), "gate": Color(1.0, 0.85, 0.35)}.get(ev[1] if ev[0] == "item" else "gate", Color(0.4, 0.85, 1.0))
			var q: Vector3 = W(ev[2] if ev[0] == "item" else ev[1])
			fx.sparks(q, c, 18, 12.0)
			fx.puff(true, q + Vector3(0, 0, 1), Vector3.ZERO, 0.45, 3.0, 9.0, Color(c, 0.7))
		"deliver":
			for i in int(ev[1]):
				if e.mission == "cargo":
					break
				var a := Models.astronaut()
				a.scale = Vector3.ONE * 1.35
				var from := at + Vector3(1.0 + i * 1.3, -1.75, 1.8)
				var to := from + Vector3(4.5, 0, -8.5)
				a.rotation.y = PI * 0.85
				_map.add_child(a)
				_walkers.append([a, from, to, -0.3 * i, 3.2])
		"crash":
			fx.boom(at, _foil)
			fx.ring(at + Vector3(0, -1.5, 0), Color(Color(look.top), 0.6), 14, 13.0)
			_shake = 1.1

## The part of the engine's world the picture shows.
func view_rect() -> Rect2:
	var s := Vector2(_wide, _wide * picture.y / maxf(1.0, picture.x)) / U
	return Rect2(Vector2(cam.position.x / U, e.size.y - _at.y / U) - s / 2.0, s)

## A point of the engine's world on the picture (0..size of the picture).
func on_screen(p: Vector2, lift := 0.0) -> Vector2:
	var v := cam.get_viewport().get_visible_rect().size
	return cam.unproject_position(W(p) + Vector3(0, lift, 0)) * picture / v

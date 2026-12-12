extends Node3D

## Ball Run's 3D view (owner 2026-12-02): a rain-soaked neon megacity at night.
## Reads ball_run_engine.gd every frame; builds the road in chunks (one surface
## mesh + one glowing-edge mesh per chunk), the ball (or the rolling skull in
## Skull Mode), its speed tail, the hazards, and the city: instanced towers with
## lit rooms, signs with invented glyphs (no real words), flying traffic.
## Draw calls stay low: towers, signs and traffic are one MultiMesh each, the tail
## is one ImmediateMesh; glow comes from the Environment (bloom on bright colours).

const CH := 24                       # samples per road chunk
const TOWERS := 700
const SIGNS := 260
const CARS := 40
const SCHEMES := [
	[Color(0.1, 1.0, 0.95), Color(1.0, 0.2, 0.85)],    # teal / magenta
	[Color(1.0, 0.2, 0.85), Color(1.0, 0.55, 0.1)],    # magenta / orange
	[Color(1.0, 0.55, 0.1), Color(0.1, 1.0, 0.95)],    # orange / teal
]
const SKULL_SCHEMES := [
	[Color(0.25, 1.0, 0.4), Color(0.65, 0.2, 1.0)],
	[Color(0.65, 0.2, 1.0), Color(1.0, 0.35, 0.05)],
	[Color(1.0, 0.35, 0.05), Color(0.25, 1.0, 0.4)],
]
## Gap marks: where the road stops, where it carries on.
const GAP_COL := Color(1.0, 0.85, 0.2)
const LAND_COL := Color(0.3, 1.0, 0.45)
## One colour per hazard (owner 2026-12-12: "vary the obstacle colour so we know what we
## are looking at"; everything was red): blocks amber, saws red, lasers violet, speed traps lime.
const SAW_COL := Color(1.0, 0.12, 0.1)
const LASER_COL := Color(0.72, 0.3, 1.0)
const SLOW_COL := Color(0.7, 1.0, 0.1)
const GATE_COLORS := [Color(1.0, 0.2, 0.85), Color(0.15, 0.95, 1.0), Color(1.0, 0.85, 0.15)]

const ROAD_SHADER := """
shader_type spatial;
uniform vec3 grid_col = vec3(0.3, 0.1, 0.6);
void fragment() {
	vec2 g = abs(fract(vec2(UV.x * 6.0, UV.y * 0.5)) - 0.5);
	float line = smoothstep(0.46, 0.5, max(g.x, g.y));
	float wet = 0.5 + 0.5 * sin(UV.y * 0.7 + UV.x * 9.0);
	ALBEDO = vec3(0.012, 0.014, 0.028);
	METALLIC = 0.6;
	ROUGHNESS = 0.12 + 0.18 * wet;
	SPECULAR = 0.9;
	EMISSION = grid_col * line * 0.35;
}
"""
const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float boost = 1.5;
void fragment() {
	ALBEDO = COLOR.rgb * boost;
}
"""
const BALL_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 col_a = vec3(0.1, 0.6, 1.0);
uniform vec3 col_b = vec3(0.6, 1.0, 1.0);
uniform float time = 0.0;
uniform float rainbow = 0.0;
uniform int pattern = 0;   // 0 neon, 1 soccer, 2 smiley, 3 eyeball, 4 disco, 5 eight ball
varying vec3 lp;
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 2.0, 1.0) / 3.0) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ring(vec2 q, vec2 c, float r, float w) { return 1.0 - smoothstep(w * 0.6, w, abs(length(q - c) - r)); }
void vertex() { lp = VERTEX; }
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 n = normalize(lp);
	if (pattern == 1) {
		// Soccer ball: dark patches at the 12 corners of an icosahedron, seams between the rest.
		float g = 1.618034;
		vec3 v[12] = vec3[](vec3(0.0, 1.0, g), vec3(0.0, 1.0, -g), vec3(0.0, -1.0, g), vec3(0.0, -1.0, -g),
			vec3(1.0, g, 0.0), vec3(1.0, -g, 0.0), vec3(-1.0, g, 0.0), vec3(-1.0, -g, 0.0),
			vec3(g, 0.0, 1.0), vec3(g, 0.0, -1.0), vec3(-g, 0.0, 1.0), vec3(-g, 0.0, -1.0));
		float d1 = -1.0;
		float d2 = -1.0;
		for (int i = 0; i < 12; i++) {
			float d = dot(n, normalize(v[i]));
			if (d > d1) { d2 = d1; d1 = d; } else if (d > d2) { d2 = d; }
		}
		float pt = step(0.93, d1);
		float seam = 1.0 - smoothstep(0.004, 0.012, d1 - d2);
		vec3 c = mix(vec3(0.95), vec3(0.04), pt);
		c = mix(c, vec3(0.25), seam * (1.0 - pt));
		ALBEDO = c * 0.9 + col_b * fres * 0.9;
	} else if (pattern == 2) {
		// Smiley on both sides (it rolls, so a face keeps coming round).
		vec2 q = n.xy;
		float eye = (1.0 - step(0.09, length(q - vec2(-0.28, 0.25)))) + (1.0 - step(0.09, length(q - vec2(0.28, 0.25))));
		float mouth = ring(q, vec2(0.0, 0.08), 0.42, 0.06) * step(q.y, -0.05);
		float ink = clamp(eye + mouth, 0.0, 1.0) * step(0.3, abs(n.z));
		ALBEDO = mix(vec3(1.0, 0.82, 0.1), vec3(0.15, 0.06, 0.0), ink) + vec3(1.0, 0.6, 0.1) * fres * 0.8;
	} else if (pattern == 3) {
		// Eyeball: white with red veins, an iris in the glow colour and a black pupil.
		float f = abs(n.z);
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(sin(n.x * 18.0 + sin(n.y * 13.0) * 2.0)));
		vec3 c = mix(vec3(0.97, 0.95, 0.92), vec3(0.8, 0.05, 0.05), vein * 0.5 * (1.0 - f));
		c = mix(c, col_b * (0.6 + 0.4 * sin(atan(n.y, n.x) * 20.0)), step(0.86, f));
		c = mix(c, vec3(0.0), step(0.95, f));
		ALBEDO = c + col_b * fres * 0.6;
	} else if (pattern == 4) {
		// Disco ball: mirror tiles that flash in turn.
		vec2 t = vec2(atan(n.z, n.x) * 6.0, n.y * 9.0);
		vec2 cell = floor(t);
		vec2 inr = fract(t);
		float gap = step(0.08, inr.x) * step(0.08, inr.y);
		float h = hash(cell);
		float flash = pow(max(0.0, sin(time * 3.0 + h * 40.0)), 12.0);
		ALBEDO = (vec3(0.35, 0.37, 0.42) + h * 0.3 + hue(h + time * 0.1) * flash * 2.0) * gap + col_b * fres;
	} else if (pattern == 5) {
		// Eight ball: black, a white disc with an 8 on both sides.
		vec2 q = n.xy;
		float disc = step(0.82, abs(n.z));
		float eight = max(ring(q, vec2(0.0, 0.1), 0.085, 0.03), ring(q, vec2(0.0, -0.1), 0.1, 0.03));
		vec3 c = mix(vec3(0.02), vec3(0.97), disc);
		c = mix(c, vec3(0.02), eight * disc);
		ALBEDO = c + col_b * fres * 0.9;
	} else {
		// Bands round the ball (they show it rolling) and flickering cracks of light.
		float band = smoothstep(0.42, 0.5, abs(fract(UV.x * 3.0) - 0.5));
		float crack = 1.0 - smoothstep(0.0, 0.09, abs(sin(UV.x * 22.0 + sin(UV.y * 17.0 + time * 4.0) * 2.2)));
		vec3 a = mix(col_a, hue(UV.y + time * 0.2) , rainbow);
		vec3 b = mix(col_b, hue(UV.x + time * 0.3), rainbow);
		vec3 c = a * 0.55 + b * (band * 1.4 + crack * 1.6) + b * fres * 1.8;
		ALBEDO = c;
	}
}
"""
const TOWER_SHADER := """
shader_type spatial;
varying vec3 lp;
varying vec3 ln;
varying vec3 sc;
varying vec4 cd;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * sc;
	ln = NORMAL;
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 f = abs(ln.x) > 0.5 ? lp.zy : lp.xy;
	vec2 cell = floor(f / vec2(1.2, 1.8));
	vec2 inr = fract(f / vec2(1.2, 1.8));
	float win = step(0.16, inr.x) * step(inr.x, 0.84) * step(0.22, inr.y) * step(inr.y, 0.8);
	float hh = hash(cell + cd.x * 37.0);
	float side = abs(ln.y) < 0.5 ? 1.0 : 0.0;
	float lit = step(0.74 - cd.y * 0.12, hh) * win * side;
	// Rooms: mostly warm, some in the tower's own neon tint, a few flickering.
	vec3 room = mix(vec3(1.0, 0.72, 0.42), COLOR.rgb, step(0.86, hh));
	room *= 0.25 + 0.5 * hash(cell * 1.7 + 3.0);
	float crown = step(sc.y * 0.5 - 1.2, lp.y) * side;
	float rib = (1.0 - step(0.25, abs(abs(f.x) - (abs(ln.x) > 0.5 ? sc.z : sc.x) * 0.5))) * step(0.5, cd.z) * side;
	ALBEDO = vec3(0.015, 0.02, 0.035);
	ROUGHNESS = 0.35;
	METALLIC = 0.5;
	EMISSION = room * lit * 0.9 + COLOR.rgb * (crown * 1.4 + rib * 1.0);
}
"""
const SIGN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec4 cd;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743); }
void vertex() { cd = INSTANCE_CUSTOM; }
void fragment() {
	// A column of invented glyphs: each glyph is a 3 x 4 grid of strokes picked at random.
	vec2 uv = UV * vec2(1.0, 5.0);
	vec2 g = floor(uv);
	vec2 q = fract(uv);
	vec2 inner = (q - vec2(0.15, 0.1)) / vec2(0.7, 0.8);
	float on = 0.0;
	if (inner.x > 0.0 && inner.x < 1.0 && inner.y > 0.0 && inner.y < 1.0) {
		vec2 b = floor(inner * vec2(3.0, 4.0));
		vec2 bq = fract(inner * vec2(3.0, 4.0));
		float pick = hash(g + b * 7.0 + cd.x * 91.0);
		float hor = step(0.55, pick) * step(0.35, bq.y) * step(bq.y, 0.65);
		float ver = step(pick, 0.4) * step(0.35, bq.x) * step(bq.x, 0.65);
		on = max(hor, ver);
	}
	float frame = 1.0 - step(0.04, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * 5.0));
	float flick = 0.85 + 0.15 * step(0.5, fract(TIME * (0.5 + cd.y) + cd.x));
	ALBEDO = COLOR.rgb * (0.08 + on * 2.4 + frame * 1.6) * flick;
}
"""

var engine
var voodoo := false
var env: Environment
var cam: Camera3D
var ball_root: Node3D       # follows the road frame
var ball: MeshInstance3D    # rolls
var ball_mat: ShaderMaterial
var halo: MeshInstance3D    # gate colour ring
var shield_bubble: MeshInstance3D
var skull: Node3D
var fire: CPUParticles3D
var fx: CPUParticles3D       # the Shop effect (fire tail, sparkles...)
var fx_id := ""
var skull_ball := false     # the Shop's Skull ball (shows the skull in Classic too)
var tail_keep := 16
var tail_width := 1.0
var ball_light: OmniLight3D
var tail: MeshInstance3D
var tail_mesh: ImmediateMesh
var tail_pts: Array = []
var tail_col := Color(0.5, 1.0, 1.0)
var road_mat: ShaderMaterial
var glow_mat: ShaderMaterial
var chunks := {}            # chunk index -> Node3D
var obj_nodes := {}         # object id -> Node3D
var towers: MultiMeshInstance3D
var signs: MultiMeshInstance3D
var cars: MultiMeshInstance3D
var tower_i := 0
## Each tower's ground spot (x, z) and half size: towers that later road would run
## through are taken away (owner 2026-12-04: "the part through the buildings is weird").
var tower_spots := PackedVector3Array()
## Each tower's bottom and top height (y), for cutting a tunnel at road height.
var tower_ys := PackedVector2Array()
## Global road samples that run inside a building (a tunnel is drawn there).
var tunnel := {}
const TUNNEL_H := 6.6                 # tunnel roof above the road (the fast camera fits under)
var sign_i := 0
var car_lanes: Array = []   # {"o": Vector3, "d": Vector3, "v": float, "ph": float}
var rng := RandomNumberGenerator.new()
var clock := 0.0
var cam_ready := false
var mats := {}

func setup(e) -> void:
	engine = e
	rng.seed = 4242
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.7
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(2, 1.0)
	env.set_glow_level(4, 0.8)
	env.fog_enabled = true
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-50, 30, 0)
	moon.light_energy = 0.25
	moon.light_color = Color(0.55, 0.6, 1.0)
	add_child(moon)
	cam = Camera3D.new()
	cam.fov = 70
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	road_mat = ShaderMaterial.new()
	road_mat.shader = _shader(ROAD_SHADER)
	glow_mat = ShaderMaterial.new()
	glow_mat.shader = _shader(GLOW_SHADER)
	_build_ball()
	_build_city()
	set_skin(false)

static func _shader(code: String) -> Shader:
	var sh := Shader.new()
	sh.code = code
	return sh

func _glow(c: Color, k: float = 1.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * k, c.g * k, c.b * k, c.a)
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _solid(c: Color, metal: float = 0.6, rough: float = 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

# ---------- ball / skull ----------

func _build_ball() -> void:
	ball_root = Node3D.new()
	add_child(ball_root)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = engine.BR
	sm.height = engine.BR * 2.0
	ball.mesh = sm
	ball_mat = ShaderMaterial.new()
	ball_mat.shader = _shader(BALL_SHADER)
	ball.material_override = ball_mat
	ball_root.add_child(ball)
	halo = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = engine.BR * 1.25
	tm.outer_radius = engine.BR * 1.4
	halo.mesh = tm
	halo.rotation_degrees = Vector3(0, 0, 90)
	halo.visible = false
	ball_root.add_child(halo)
	shield_bubble = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = engine.BR * 1.7
	bs.height = engine.BR * 3.4
	shield_bubble.mesh = bs
	shield_bubble.material_override = _glow(Color(0.3, 0.7, 1.0, 0.18), 1.0)
	shield_bubble.visible = false
	ball_root.add_child(shield_bubble)
	ball_light = OmniLight3D.new()
	ball_light.omni_range = 7.0
	ball_light.light_energy = 2.2
	ball_root.add_child(ball_light)
	# Skull Mode: a rolling skull (cranium, cheekbones, jaw, dark sockets with green fire in them).
	skull = Node3D.new()
	skull.visible = false
	ball.add_child(skull)
	var bone := _solid(Color(0.88, 0.85, 0.76), 0.0, 0.55)
	var dark := _solid(Color(0.02, 0.0, 0.03), 0.0, 1.0)
	var r: float = engine.BR
	_part(skull, _sphere(r), bone, Vector3(0, r * 0.08, 0))
	var jaw := _part(skull, _box(Vector3(r * 1.1, r * 0.45, r * 0.9)), bone, Vector3(0, -r * 0.62, -r * 0.15))
	jaw.rotation_degrees.x = 12
	for sx in [-1.0, 1.0]:
		_part(skull, _sphere(r * 0.3), dark, Vector3(sx * r * 0.36, r * 0.05, -r * 0.8))
		_part(skull, _sphere(r * 0.12), _glow(Color(0.3, 1.0, 0.35)), Vector3(sx * r * 0.36, r * 0.05, -r * 0.93))
	_part(skull, _box(Vector3(r * 0.16, r * 0.22, r * 0.2)), dark, Vector3(0, -r * 0.28, -r * 0.9))
	for i in 5:
		_part(skull, _box(Vector3(r * 0.13, r * 0.16, r * 0.1)), _solid(Color(0.95, 0.93, 0.85), 0.0, 0.4), Vector3((i - 2) * r * 0.17, -r * 0.5, -r * 0.88))
	fire = CPUParticles3D.new()
	fire.amount = 40
	fire.lifetime = 0.5
	fire.local_coords = false
	fire.emitting = false
	var fm := QuadMesh.new()
	fm.size = Vector2(0.18, 0.18)
	fire.mesh = fm
	var fmat := _glow(Color(1.0, 0.45, 0.08, 0.8), 2.0)
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.vertex_color_use_as_albedo = true
	fire.mesh.material = fmat
	fire.direction = Vector3(0, 1, 0)
	fire.spread = 35.0
	fire.initial_velocity_min = 0.6
	fire.initial_velocity_max = 1.8
	fire.gravity = Vector3(0, 2.5, 0)
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.9, 0.3, 1.0))
	grad.set_color(1, Color(0.9, 0.05, 0.0, 0.0))
	fire.color_ramp = grad
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = engine.BR * 0.8
	ball_root.add_child(fire)
	fx = CPUParticles3D.new()
	fx.local_coords = false
	fx.emitting = false
	var dot := QuadMesh.new()
	dot.size = Vector2(0.14, 0.14)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.vertex_color_use_as_albedo = true
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var gt := GradientTexture2D.new()   # a soft round dot, made in code
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 1))
	gg.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gg
	dmat.albedo_texture = gt
	dot.material = dmat
	fx.mesh = dot
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.emission_sphere_radius = engine.BR * 0.8
	ball_root.add_child(fx)
	tail_mesh = ImmediateMesh.new()
	tail = MeshInstance3D.new()
	tail.mesh = tail_mesh
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.vertex_color_use_as_albedo = true
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tail.material_override = tmat
	tail.extra_cull_margin = 16384.0
	add_child(tail)

static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m

static func _box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	return m

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

## Shop ball: core and glow colours; rainbow for the Prism ball; `pattern` for the
## special balls (BALL_SHADER; "skull" shows the rolling skull in Classic too).
func set_ball(a: Color, b: Color, rainbow: bool, pattern: String = "") -> void:
	ball_mat.set_shader_parameter("col_a", Vector3(a.r, a.g, a.b))
	ball_mat.set_shader_parameter("col_b", Vector3(b.r, b.g, b.b))
	ball_mat.set_shader_parameter("rainbow", 1.0 if rainbow else 0.0)
	ball_mat.set_shader_parameter("pattern", maxi(0, PATTERNS.find(pattern)))
	skull_ball = pattern == "skull"
	tail_col = b
	ball_light.light_color = b
	if env:
		set_skin(voodoo)

const PATTERNS := ["", "soccer", "smiley", "eye", "disco", "eight"]

## Shop effect on the ball: "" none, fire, rainbow, stars, frost, plasma, comet.
func set_fx(id: String) -> void:
	fx_id = id
	tail_keep = 44 if id == "comet" else 16
	tail_width = 1.8 if id == "comet" else 1.0
	fx.emitting = id != "" and id != "comet"
	var ramp := Gradient.new()
	fx.color_initial_ramp = null
	fx.gravity = Vector3.ZERO
	fx.direction = Vector3(0, 1, 0)
	fx.spread = 180.0
	fx.amount = 60
	fx.lifetime = 0.7
	fx.initial_velocity_min = 0.2
	fx.initial_velocity_max = 1.0
	fx.scale_amount_min = 0.5
	fx.scale_amount_max = 1.2
	match id:
		"fire":
			fx.amount = 80
			fx.lifetime = 0.55
			fx.spread = 30.0
			fx.gravity = Vector3(0, 3.0, 0)
			fx.scale_amount_min = 1.0
			fx.scale_amount_max = 2.2
			ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			ramp.colors = PackedColorArray([Color(1.0, 0.95, 0.4, 1.0), Color(1.0, 0.4, 0.05, 0.9), Color(0.6, 0.0, 0.0, 0.0)])
		"rainbow":
			fx.amount = 70
			fx.lifetime = 0.9
			fx.gravity = Vector3(0, -2.0, 0)
			fx.initial_velocity_max = 1.6
			var hues := Gradient.new()
			hues.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
			hues.colors = PackedColorArray([Color(1, 0.2, 0.2), Color(1, 0.8, 0.1), Color(0.3, 1, 0.3), Color(0.2, 0.9, 1), Color(0.4, 0.3, 1), Color(1, 0.3, 0.9)])
			fx.color_initial_ramp = hues
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([Color(1.6, 1.6, 1.6, 1.0), Color(1, 1, 1, 0.0)])
		"stars":
			fx.amount = 50
			fx.lifetime = 1.0
			fx.gravity = Vector3(0, -1.0, 0)
			fx.scale_amount_min = 0.4
			fx.scale_amount_max = 1.0
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([Color(1.8, 1.5, 0.6, 1.0), Color(1.0, 0.6, 0.1, 0.0)])
		"frost":
			fx.amount = 60
			fx.lifetime = 1.2
			fx.gravity = Vector3(0, -0.8, 0)
			fx.initial_velocity_max = 0.5
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([Color(1.4, 1.6, 1.8, 0.9), Color(0.4, 0.7, 1.0, 0.0)])
		"plasma":
			fx.amount = 90
			fx.lifetime = 0.3
			fx.initial_velocity_min = 2.0
			fx.initial_velocity_max = 4.0
			fx.scale_amount_min = 0.3
			fx.scale_amount_max = 0.7
			ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			ramp.colors = PackedColorArray([Color(1.6, 1.4, 2.0, 1.0), Color(0.9, 0.2, 1.4, 0.8), Color(0.1, 0.6, 1.0, 0.0)])
	fx.color_ramp = ramp
	if fx.emitting:
		fx.restart()

func set_skin(on: bool) -> void:
	voodoo = on
	var sk := on or skull_ball
	skull.visible = sk
	ball.material_override = ball_mat if not sk else _solid(Color(0, 0, 0, 0), 0.0, 1.0)
	if sk:
		ball.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.emitting = on
	env.background_color = Color(0.02, 0.025, 0.06) if not on else Color(0.025, 0.01, 0.035)
	env.fog_light_color = Color(0.04, 0.07, 0.13) if not on else Color(0.07, 0.03, 0.09)
	env.fog_density = 0.008 if not on else 0.013
	env.ambient_light_color = Color(0.25, 0.35, 0.6) if not on else Color(0.35, 0.2, 0.45)
	road_mat.set_shader_parameter("grid_col", Vector3(0.35, 0.1, 0.7) if not on else Vector3(0.1, 0.6, 0.2))
	# Edge colours change with the skin: rebuild the road.
	for c in chunks.values():
		c.queue_free()
	chunks.clear()
	_recolour_city()

# ---------- city ----------

func _build_city() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _box(Vector3.ONE)
	mm.instance_count = TOWERS
	mm.visible_instance_count = 0
	var tmat := ShaderMaterial.new()
	tmat.shader = _shader(TOWER_SHADER)
	mm.mesh.material = tmat
	towers = MultiMeshInstance3D.new()
	towers.multimesh = mm
	towers.extra_cull_margin = 16384.0
	add_child(towers)
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.use_colors = true
	sm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var smat := ShaderMaterial.new()
	smat.shader = _shader(SIGN_SHADER)
	q.material = smat
	sm.mesh = q
	sm.instance_count = SIGNS
	sm.visible_instance_count = 0
	signs = MultiMeshInstance3D.new()
	signs.multimesh = sm
	signs.extra_cull_margin = 16384.0
	add_child(signs)
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.use_colors = true
	var car := _box(Vector3(0.9, 0.35, 2.2))
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.vertex_color_use_as_albedo = true
	car.material = cmat
	cm.mesh = car
	cm.instance_count = CARS
	cars = MultiMeshInstance3D.new()
	cars.multimesh = cm
	cars.extra_cull_margin = 16384.0
	add_child(cars)
	for i in CARS:
		car_lanes.append({"o": Vector3.ZERO, "d": Vector3.FORWARD, "v": 10.0, "ph": 0.0, "set": false})

func _tint() -> Color:
	var pal: Array = SKULL_SCHEMES if voodoo else SCHEMES
	return (pal[rng.randi() % 3] as Array)[rng.randi() % 2]

func _recolour_city() -> void:
	var mm := towers.multimesh
	for i in mm.visible_instance_count:
		mm.set_instance_color(i, _tint())
	var sm := signs.multimesh
	for i in sm.visible_instance_count:
		sm.set_instance_color(i, _tint())

## Towers either side of a stretch of road (centre p, heading f), kept clear of the road.
func _add_towers(p: Vector3, f: Vector3) -> void:
	var flat := Vector3(f.x, 0, f.z)
	if flat.length() < 0.2:
		return
	flat = flat.normalized()
	var side := flat.cross(Vector3.UP)
	var mm := towers.multimesh
	for n in 9:
		var sgn := 1.0 if n % 2 == 0 else -1.0
		var w := rng.randf_range(9.0, 24.0)
		var dpt := rng.randf_range(9.0, 24.0)
		var lat := rng.randf_range(16.0 + w * 0.5, 150.0)
		var c := p + side * sgn * lat + flat * rng.randf_range(-14.0, 14.0)
		if _near_road(c, w * 0.75 + 6.0):
			continue
		var top := p.y + rng.randf_range(-35.0, 80.0)
		var height := rng.randf_range(160.0, 320.0)
		c.y = top - height * 0.5
		var b := Basis(Vector3.UP, atan2(flat.x, flat.z) + rng.randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3(w, height, dpt))
		mm.set_instance_transform(tower_i, Transform3D(b, c))
		if tower_spots.size() != TOWERS:
			tower_spots.resize(TOWERS)
		tower_spots[tower_i] = Vector3(c.x, c.z, maxf(w, dpt) * 0.75)
		if tower_ys.size() != TOWERS:
			tower_ys.resize(TOWERS)
		tower_ys[tower_i] = Vector2(top - height, top)
		mm.set_instance_color(tower_i, _tint())
		mm.set_instance_custom_data(tower_i, Color(rng.randf(), rng.randf(), 1.0 if rng.randf() < 0.4 else 0.0, 0))
		if rng.randf() < 0.45:
			_add_sign(c, w, top, b, -sgn * side)
		tower_i = (tower_i + 1) % TOWERS
		mm.visible_instance_count = maxi(mm.visible_instance_count, tower_i if tower_i > 0 else TOWERS)

## Towers that this chunk's road runs through (the road was built after them).
## Was: hidden outright. Now (owner 2026-12-09: "cut a hole, don't pass through a
## wall") the tower is cut at road height into a part above and a part below, and
## the chunk draws a lit tunnel through the gap.
func _clear_towers(c: int) -> void:
	if tower_spots.size() != TOWERS or tower_ys.size() != TOWERS:
		return
	var mm := towers.multimesh
	var hits := {}   # tower -> Vector2(lowest, highest road y through it)
	var gi := c * CH
	while gi <= c * CH + CH:
		var i: int = gi - engine.s0
		if i >= 0 and i < engine.pts.size():
			var p: Vector3 = engine.pts[i]
			for t in TOWERS:
				var sp: Vector3 = tower_spots[t]
				if sp.z <= 0.0 or Vector2(p.x - sp.x, p.z - sp.y).length() >= sp.z + 6.0:
					continue
				var yr: Vector2 = tower_ys[t]
				if p.y > yr.y + 1.0 or p.y < yr.x - 2.0:
					continue   # the road passes over or under it
				var was: Vector2 = hits.get(t, Vector2(p.y, p.y))
				hits[t] = Vector2(minf(was.x, p.y), maxf(was.y, p.y))
		gi += 2
	if hits.is_empty():
		return
	var holes: Array = []
	for t in hits:
		var sp: Vector3 = tower_spots[t]
		holes.append(sp)
		_split_tower(t, hits[t].x - 1.2, hits[t].y + TUNNEL_H + 0.4)
	for g in range(c * CH, c * CH + CH):
		var i: int = g - engine.s0
		if i < 0 or i >= engine.pts.size():
			continue
		var p: Vector3 = engine.pts[i]
		for hp in holes:
			if Vector2(p.x - hp.x, p.z - hp.y).length() < hp.z + 2.0:
				tunnel[g] = true
				break
	mm.visible_instance_count = maxi(mm.visible_instance_count, mini(TOWERS, tower_i if tower_i > 0 else TOWERS))

## Cuts tower t into the part below `lo` and the part above `hi` (thin parts are dropped).
func _split_tower(t: int, lo: float, hi: float) -> void:
	var mm := towers.multimesh
	var xf := mm.get_instance_transform(t)
	var yr: Vector2 = tower_ys[t]
	var sp: Vector3 = tower_spots[t]
	var col := mm.get_instance_color(t)
	var cd := mm.get_instance_custom_data(t)
	tower_spots[t] = Vector3.ZERO
	mm.set_instance_transform(t, Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), Vector3(sp.x, -9999.0, sp.y)))
	if yr.y - hi > 3.0:
		_tower_part(t, xf, hi, yr.y, col, cd, sp)
	if lo - yr.x > 3.0:
		var k := tower_i
		if k == t:
			k = (k + 1) % TOWERS
		tower_i = (k + 1) % TOWERS
		_tower_part(k, xf, yr.x, lo, col, cd, sp)

func _tower_part(k: int, xf: Transform3D, bot: float, top: float, col: Color, cd: Color, sp: Vector3) -> void:
	var mm := towers.multimesh
	var b := xf.basis
	b.y = Vector3(0, top - bot, 0)
	mm.set_instance_transform(k, Transform3D(b, Vector3(xf.origin.x, (top + bot) * 0.5, xf.origin.z)))
	mm.set_instance_color(k, col)
	mm.set_instance_custom_data(k, cd)
	tower_spots[k] = sp
	tower_ys[k] = Vector2(bot, top)

func _near_road(c: Vector3, r: float) -> bool:
	var i := 0
	while i < engine.pts.size():
		var p: Vector3 = engine.pts[i]
		if Vector2(p.x - c.x, p.z - c.z).length() < r:
			return true
		i += 3
	return false

## A tall glyph sign on the tower face that looks at the road.
func _add_sign(c: Vector3, w: float, top: float, tb: Basis, toward: Vector3) -> void:
	var sm := signs.multimesh
	var face := toward.normalized()
	var half := (tb.x.length() * absf(tb.x.normalized().dot(face)) + tb.z.length() * absf(tb.z.normalized().dot(face))) * 0.5
	var sw := rng.randf_range(2.2, 3.5)
	var sh := sw * rng.randf_range(4.0, 6.0)
	var pos := c + face * (half + 0.6)
	pos.y = top - rng.randf_range(6.0, 30.0)
	pos += face.cross(Vector3.UP) * rng.randf_range(-w * 0.3, w * 0.3)
	var basis := Basis.looking_at(-face, Vector3.UP) * Basis.from_scale(Vector3(sw, sh, 1.0))
	sm.set_instance_transform(sign_i, Transform3D(basis, pos))
	sm.set_instance_color(sign_i, _tint())
	sm.set_instance_custom_data(sign_i, Color(rng.randf(), rng.randf(), 0, 0))
	sign_i = (sign_i + 1) % SIGNS
	sm.visible_instance_count = maxi(sm.visible_instance_count, sign_i if sign_i > 0 else SIGNS)

func _update_cars(ball_pos: Vector3, fwd: Vector3) -> void:
	var cm := cars.multimesh
	for i in CARS:
		var L: Dictionary = car_lanes[i]
		if not L.set or (L.o as Vector3).distance_to(ball_pos) > 220.0:
			var flat := Vector3(fwd.x, 0, fwd.z).normalized() if Vector3(fwd.x, 0, fwd.z).length() > 0.2 else Vector3.FORWARD
			var side := flat.cross(Vector3.UP)
			L.o = ball_pos + flat * rng.randf_range(20.0, 160.0) + side * rng.randf_range(-120.0, 120.0) + Vector3.UP * rng.randf_range(-25.0, 45.0)
			var ang := rng.randf() * TAU
			L.d = Vector3(cos(ang), 0, sin(ang))
			L.v = rng.randf_range(12.0, 30.0)
			L.ph = rng.randf() * 300.0
			L.set = true
		var along := fmod(float(L.ph) + clock * float(L.v), 300.0) - 150.0
		var p: Vector3 = L.o + (L.d as Vector3) * along
		cm.set_instance_transform(i, Transform3D(Basis.looking_at(L.d, Vector3.UP), p))
		cm.set_instance_color(i, Color(2.2, 0.25, 0.3) if i % 3 else Color(0.6, 1.8, 2.2))

# ---------- road ----------

func _scheme(t: int) -> Array:
	return (SKULL_SCHEMES if voodoo else SCHEMES)[t % 3]

func _sync_chunks() -> void:
	var first: int = engine.s0
	var last: int = engine.s0 + engine.pts.size() - 1
	var c0 := int(floor(float(first) / CH))
	var c1 := int(floor(float(last) / CH))
	for c in chunks.keys():
		if (c + 1) * CH < first:
			chunks[c].queue_free()
			chunks.erase(c)
			for g in range(c * CH, c * CH + CH):
				tunnel.erase(g)
	for c in range(c0, c1 + 1):
		if chunks.has(c):
			continue
		if c * CH < first or c * CH + CH > last:
			continue
		chunks[c] = _build_chunk(c)

func _build_chunk(c: int) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	_clear_towers(c)
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_glow := false
	var hw: float = engine.HW
	for gi in range(c * CH, c * CH + CH):
		var i: int = gi - engine.s0
		if engine.kinds[i] == engine.GAP:
			# A gap: glowing landing dots carry the road's edges across, so the far side
			# reads as a runway to aim for (owner 2026-12-04: "no runway??").
			if gi % 2 == 0:
				var gp: Vector3 = engine.pts[i]
				var gu: Vector3 = engine.ups[i]
				var gr: Vector3 = (engine.fwds[i] as Vector3).cross(gu)
				var gf: Vector3 = engine.fwds[i]
				for side in [-1.0, 1.0]:
					var gc: Vector3 = gp + gr * side * hw
					_gquad(glow, gc - gr * 0.12 - gf * 0.2, gc + gr * 0.12 - gf * 0.2, gc + gr * 0.12 + gf * 0.2, gc - gr * 0.12 + gf * 0.2, Color(1.0, 0.85, 0.2) * 0.7)
				any_glow = true
			# Owner 2026-12-12: "where there is no track... make a small light on the sides,
			# something to mark the boundaries": a lit rail runs along each edge of the hole.
			var hp1: Vector3 = engine.pts[i + 1]
			var hu1: Vector3 = engine.ups[i + 1]
			var hr1: Vector3 = (engine.fwds[i + 1] as Vector3).cross(hu1)
			var hp0: Vector3 = engine.pts[i]
			var hu0: Vector3 = engine.ups[i]
			var hr0: Vector3 = (engine.fwds[i] as Vector3).cross(hu0)
			for side in [-1.0, 1.0]:
				var q0: Vector3 = hp0 + hr0 * side * hw
				var q1: Vector3 = hp1 + hr1 * side * hw
				_gquad(glow, q0 - hr0 * 0.07, q0 + hr0 * 0.07, q1 + hr1 * 0.07, q1 - hr1 * 0.07, GAP_COL * 1.3)
				_gquad(glow, q0, q1, q1 + hu1 * 0.1, q0 + hu0 * 0.1, GAP_COL * 0.9)
			any_glow = true
			if _tube_at(i) > 0:
				_tube_piece(node, road, glow, gi, i, hp0, hp1, hu0, hu1, hr0, hr1)
			elif _ground_at(i) > -1.0e8:
				_street_piece(road, glow, gi, i, hp0, hp1, hr0, hr1, true)
			continue
		var p0: Vector3 = engine.pts[i]
		var p1: Vector3 = engine.pts[i + 1]
		var u0: Vector3 = engine.ups[i]
		var u1: Vector3 = engine.ups[i + 1]
		var r0: Vector3 = (engine.fwds[i] as Vector3).cross(u0)
		var r1: Vector3 = (engine.fwds[i + 1] as Vector3).cross(u1)
		# Small UV numbers: the mobile renderer's half floats lose the fraction past ~512.
		var v0 := float(gi % 64)
		var v1 := v0 + 1.0
		# Top, underside and the two sides of the slab.
		_quad(road, p0 - r0 * hw, p0 + r0 * hw, p1 + r1 * hw, p1 - r1 * hw, u0, Vector2(0, v0), Vector2(1, v1))
		var d0 := -u0 * 0.35
		var d1 := -u1 * 0.35
		_quad(road, p1 - r1 * hw + d1, p1 + r1 * hw + d1, p0 + r0 * hw + d0, p0 - r0 * hw + d0, -u0, Vector2(0.25, 0.25), Vector2(0.25, 0.25))
		_quad(road, p0 + r0 * hw, p0 + r0 * hw + d0, p1 + r1 * hw + d1, p1 + r1 * hw, r0, Vector2(0.25, 0.25), Vector2(0.25, 0.25))
		_quad(road, p1 - r1 * hw, p1 - r1 * hw + d1, p0 - r0 * hw + d0, p0 - r0 * hw, -r0, Vector2(0.25, 0.25), Vector2(0.25, 0.25))
		# Owner 2026-12-12: "just before a gap make a line, so you can see where it starts and
		# ends": a bright bar across the road with a tall beacon each side -- yellow where the
		# road stops (two thinner bars lead up to it), green where it carries on.
		var f0: Vector3 = engine.fwds[i]
		var kn: int = engine.kinds.size()
		if engine.kinds[i + 1] == engine.GAP:
			_gquad(glow, p1 - r1 * hw - f0 * 0.55 + u1 * 0.05, p1 + r1 * hw - f0 * 0.55 + u1 * 0.05, p1 + r1 * hw + u1 * 0.05, p1 - r1 * hw + u1 * 0.05, GAP_COL * 2.2)
			_gquad(glow, p1 - r1 * hw, p1 + r1 * hw, p1 + r1 * hw - u1 * 0.35, p1 - r1 * hw - u1 * 0.35, GAP_COL * 1.6)
			for side in [-1.0, 1.0]:
				_beacon(glow, p1 + r1 * side * (hw + 0.2), u1, r1, f0, GAP_COL * 2.2)
		else:
			for ahead in [2, 3]:
				if i + ahead < kn and engine.kinds[i + ahead] == engine.GAP and engine.kinds[i + ahead - 1] != engine.GAP:
					_gquad(glow, p1 - r1 * hw * 0.8 - f0 * 0.18 + u1 * 0.05, p1 + r1 * hw * 0.8 - f0 * 0.18 + u1 * 0.05, p1 + r1 * hw * 0.8 + u1 * 0.05, p1 - r1 * hw * 0.8 + u1 * 0.05, GAP_COL * 1.1)
		if i > 0 and engine.kinds[i - 1] == engine.GAP:
			_gquad(glow, p0 - r0 * hw + u0 * 0.05, p0 + r0 * hw + u0 * 0.05, p0 + r0 * hw + f0 * 0.55 + u0 * 0.05, p0 - r0 * hw + f0 * 0.55 + u0 * 0.05, LAND_COL * 2.0)
			_gquad(glow, p0 - r0 * hw, p0 + r0 * hw, p0 + r0 * hw - u0 * 0.35, p0 - r0 * hw - u0 * 0.35, LAND_COL * 1.6)
			for side in [-1.0, 1.0]:
				_beacon(glow, p0 + r0 * side * (hw + 0.2), u0, r0, f0, LAND_COL * 2.0)
		# Neon edges: a lip on each side, and dashed lane marks.
		var sch := _scheme(engine.tints[i])
		var lift0 := u0 * 0.04
		var lift1 := u1 * 0.04
		for side in [-1.0, 1.0]:
			var col: Color = sch[0] if side < 0.0 else sch[1]
			if engine.kinds[i] == engine.RAMP:
				col = Color(1.0, 0.85, 0.2)
			var a0: Vector3 = p0 + r0 * side * (hw - 0.04) + lift0
			var b0: Vector3 = p0 + r0 * side * (hw + 0.14) + lift0
			var a1: Vector3 = p1 + r1 * side * (hw - 0.04) + lift1
			var b1: Vector3 = p1 + r1 * side * (hw + 0.14) + lift1
			# _gquad(glow, a0, b0, b1, a1, col)
			# _gquad(glow, b0, b0 - u0 * 0.3, b1 - u1 * 0.3, b1, col * 0.6)
			# Lit edges you can't miss on the flying road (owner 2026-12-09): a bright lip,
			# a bright side and a low glowing rail standing on the edge.
			_gquad(glow, a0, b0, b1, a1, col * 1.6)
			_gquad(glow, b0, b0 - u0 * 0.35, b1 - u1 * 0.35, b1, col * 1.2)
			var e0: Vector3 = p0 + r0 * side * (hw + 0.05)
			var e1: Vector3 = p1 + r1 * side * (hw + 0.05)
			_gquad(glow, e0 + u0 * 0.22, e1 + u1 * 0.22, e1 + u1 * 0.30, e0 + u0 * 0.30, col * 1.8)
			_gquad(glow, e0, e1, e1 + u1 * 0.22, e0 + u0 * 0.22, col * 0.25)
			if gi % 3 == 0:
				_gquad(glow, e0 - (engine.fwds[i] as Vector3) * 0.05, e0 + (engine.fwds[i] as Vector3) * 0.05,
					e0 + (engine.fwds[i] as Vector3) * 0.05 + u0 * 0.3, e0 - (engine.fwds[i] as Vector3) * 0.05 + u0 * 0.3, col * 1.4)
			if gi % 4 < 2:
				var lx: float = side * hw / 3.0
				_gquad(glow, p0 + r0 * (lx - 0.03) + lift0 * 0.5, p0 + r0 * (lx + 0.03) + lift0 * 0.5,
					p1 + r1 * (lx + 0.03) + lift1 * 0.5, p1 + r1 * (lx - 0.03) + lift1 * 0.5, col * 0.35)
		any_glow = true
		# Street level / Underground (owner 2026-12-12): the road lies on a street, or runs
		# through a subway or sewer tunnel.
		if _tube_at(i) > 0:
			_tube_piece(node, road, glow, gi, i, p0, p1, u0, u1, r0, r1)
		elif _ground_at(i) > -1.0e8:
			_street_piece(road, glow, gi, i, p0, p1, r0, r1, false)
		elif tunnel.has(gi):
			_tunnel_piece(road, glow, gi, p0, p1, u0, u1, r0, r1, sch[0])
		# Every 12 m a support pillar drops into the haze (not under loops or twists).
		# elif gi % 12 == 0 and absf(u0.y) > 0.95:
		# (That let the upside-down top of a loop drop a pillar straight through the loop, and a
		# helix's upper turn through its lower one: owner 2026-12-12, "a wall goes through the loop".)
		elif gi % 12 == 0 and u0.y > 0.95 and (i >= engine.bare.size() or engine.bare[i] == 0) and _ground_at(i) < -1.0e8:
			_pillar(road, p0 - u0 * 0.35)
	road.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = road.commit()
	mi.material_override = road_mat
	node.add_child(mi)
	if any_glow:
		var gm := MeshInstance3D.new()
		gm.mesh = glow.commit()
		gm.material_override = glow_mat
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(gm)
	var mid: int = c * CH + CH / 2 - engine.s0
	_add_towers(engine.pts[mid], engine.fwds[mid])
	return node

## One metre of tunnel through a building: walls, roof, lit strips, a frame at each mouth.
func _tunnel_piece(road: SurfaceTool, glow: SurfaceTool, gi: int, p0: Vector3, p1: Vector3, u0: Vector3, u1: Vector3, r0: Vector3, r1: Vector3, col: Color) -> void:
	var w: float = engine.HW + 0.7
	var th := TUNNEL_H
	var z := Vector2(0.25, 0.25)
	for side in [-1.0, 1.0]:
		var a0: Vector3 = p0 + r0 * side * w - u0 * 0.4
		var a1: Vector3 = p1 + r1 * side * w - u1 * 0.4
		_quad(road, a0, a1, a1 + u1 * (th + 0.4), a0 + u0 * (th + 0.4), Vector3.ZERO, z, z)
		# A lit strip along the wall at ball height, and one where wall meets roof.
		var s0v: Vector3 = p0 + r0 * side * (w - 0.02)
		var s1v: Vector3 = p1 + r1 * side * (w - 0.02)
		_gquad(glow, s0v + u0 * 0.9, s1v + u1 * 0.9, s1v + u1 * 1.0, s0v + u0 * 1.0, col * 1.2)
		_gquad(glow, s0v + u0 * (th - 0.15), s1v + u1 * (th - 0.15), s1v + u1 * th, s0v + u0 * th, col * 0.8)
	_quad(road, p0 - r0 * w + u0 * th, p1 - r1 * w + u1 * th, p1 + r1 * w + u1 * th, p0 + r0 * w + u0 * th, Vector3.ZERO, z, z)
	if gi % 4 == 0:
		_gquad(glow, p0 - r0 * 0.8 + u0 * (th - 0.02), p0 + r0 * 0.8 + u0 * (th - 0.02), p1 + r1 * 0.8 + u1 * (th - 0.02), p1 - r1 * 0.8 + u1 * (th - 0.02), Color(1.0, 0.95, 0.8) * 1.4)
	# Mouth frames, so the hole in the building is easy to see from far off.
	for end in [[gi - 1, p0, u0, r0], [gi + 1, p1, u1, r1]]:
		if tunnel.has(end[0]):
			continue
		var p: Vector3 = end[1]
		var u: Vector3 = end[2]
		var r: Vector3 = end[3]
		var fc := Color(1.0, 0.85, 0.3) * 1.8
		for side in [-1.0, 1.0]:
			var e: Vector3 = p + r * side * w
			_gquad(glow, e - r * side * 0.25, e, e + u * th, e - r * side * 0.25 + u * th, fc)
		_gquad(glow, p - r * w + u * (th - 0.25), p + r * w + u * (th - 0.25), p + r * w + u * th, p - r * w + u * th, fc)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, _n: Vector3, uv0: Vector2, uv1: Vector2) -> void:
	st.set_uv(Vector2(uv0.x, uv0.y))
	st.add_vertex(a)
	st.set_uv(Vector2(uv1.x, uv0.y))
	st.add_vertex(b)
	st.set_uv(Vector2(uv1.x, uv1.y))
	st.add_vertex(c)
	st.set_uv(Vector2(uv0.x, uv0.y))
	st.add_vertex(a)
	st.set_uv(Vector2(uv1.x, uv1.y))
	st.add_vertex(c)
	st.set_uv(Vector2(uv0.x, uv1.y))
	st.add_vertex(d)

func _gquad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)

func _tube_at(i: int) -> int:
	return int(engine.tubes[i]) if i >= 0 and i < engine.tubes.size() else 0

func _ground_at(i: int) -> float:
	return float(engine.gys[i]) if i >= 0 and i < engine.gys.size() else -1.0e9

const STREET_W := 13.0                    # half width of the street under the road
const LAMP_COL := Color(1.0, 0.82, 0.5)
const SUBWAY_COL := Color(1.0, 0.7, 0.15)
const SEWER_COL := Color(0.35, 1.0, 0.35)

## One metre of street under the road: asphalt, lit kerbs, lane dashes, a zebra crossing
## now and then, street lamps. `pit` = a gap in the road: the street is dug open there.
func _street_piece(road: SurfaceTool, glow: SurfaceTool, gi: int, i: int, p0: Vector3, p1: Vector3, r0: Vector3, r1: Vector3, pit: bool) -> void:
	var hw: float = engine.HW
	var y: float = _ground_at(i) - 0.42
	var a0 := Vector3(r0.x, 0.0, r0.z).normalized()
	var a1 := Vector3(r1.x, 0.0, r1.z).normalized()
	var c0 := Vector3(p0.x, y, p0.z)
	var c1 := Vector3(p1.x, y, p1.z)
	var z := Vector2(0.25, 0.25)
	if pit:
		# The trench: asphalt each side of the hole, a lit warning edge round it.
		for side in [-1.0, 1.0]:
			_quad(road, c0 + a0 * side * (hw + 0.6), c0 + a0 * side * STREET_W, c1 + a1 * side * STREET_W, c1 + a1 * side * (hw + 0.6), Vector3.UP, z, z)
			_quad(road, c0 + a0 * side * STREET_W, c0 + a0 * side * (hw + 0.6), c1 + a1 * side * (hw + 0.6), c1 + a1 * side * STREET_W, Vector3.UP, z, z)
		return
	_quad(road, c0 - a0 * STREET_W, c0 + a0 * STREET_W, c1 + a1 * STREET_W, c1 - a1 * STREET_W, Vector3.UP, z, z)
	var lift := Vector3(0, 0.03, 0)
	var sch := _scheme(engine.tints[i])
	for side in [-1.0, 1.0]:
		# Kerb: a lit line and a low step up to the pavement.
		var k0: Vector3 = c0 + a0 * side * (hw + 4.2)
		var k1: Vector3 = c1 + a1 * side * (hw + 4.2)
		var kc: Color = sch[0] if side < 0.0 else sch[1]
		_gquad(glow, k0 + lift, k0 + a0 * side * 0.14 + lift, k1 + a1 * side * 0.14 + lift, k1 + lift, kc * 0.9)
		_gquad(glow, k0 + a0 * side * 0.14, k1 + a1 * side * 0.14, k1 + a1 * side * 0.14 + Vector3(0, 0.22, 0), k0 + a0 * side * 0.14 + Vector3(0, 0.22, 0), kc * 0.3)
		# Lane dashes on the street beside the ball's road.
		if gi % 6 < 3:
			var d0: Vector3 = c0 + a0 * side * (hw + 2.1) + lift
			var d1: Vector3 = c1 + a1 * side * (hw + 2.1) + lift
			_gquad(glow, d0 - a0 * 0.06, d0 + a0 * 0.06, d1 + a1 * 0.06, d1 - a1 * 0.06, Color(0.5, 0.5, 0.55))
		# A zebra crossing every 48 m.
		if gi % 48 < 3:
			for b in 4:
				var o: float = hw + 0.5 + b * 0.9
				_gquad(glow, c0 + a0 * side * o + lift, c0 + a0 * side * (o + 0.5) + lift, c1 + a1 * side * (o + 0.5) + lift, c1 + a1 * side * o + lift, Color(0.55, 0.55, 0.6))
		# Street lamps on the pavement, every 12 m, leaning their light over the street.
		if gi % 12 == 6:
			var base: Vector3 = c0 + a0 * side * (hw + 4.9)
			var top: Vector3 = base + Vector3(0, 4.2, 0)
			var fw := Vector3(-a0.z, 0.0, a0.x)
			_gquad(glow, base - fw * 0.06, base + fw * 0.06, top + fw * 0.06, top - fw * 0.06, LAMP_COL * 0.35)
			_gquad(glow, base - a0 * 0.06, base + a0 * 0.06, top + a0 * 0.06, top - a0 * 0.06, LAMP_COL * 0.35)
			var arm: Vector3 = top - a0 * side * 1.4
			_gquad(glow, top - fw * 0.05, top + fw * 0.05, arm + fw * 0.05, arm - fw * 0.05, LAMP_COL * 0.5)
			_gquad(glow, arm - fw * 0.3 - Vector3(0, 0.08, 0), arm + fw * 0.3 - Vector3(0, 0.08, 0), arm + fw * 0.3 - a0 * side * 0.5 - Vector3(0, 0.08, 0), arm - fw * 0.3 - a0 * side * 0.5 - Vector3(0, 0.08, 0), LAMP_COL * 2.2)

## One metre of subway or sewer tunnel round the road (seen from inside and from the street).
func _tube_piece(node: Node3D, road: SurfaceTool, glow: SurfaceTool, gi: int, i: int, p0: Vector3, p1: Vector3, u0: Vector3, u1: Vector3, r0: Vector3, r1: Vector3) -> void:
	var kind := _tube_at(i)
	var sewer: bool = kind == engine.TUBE_SEWER
	var col: Color = SEWER_COL if sewer else SUBWAY_COL
	var hw: float = engine.HW
	var w: float = hw + (1.5 if sewer else 1.1)
	var th := TUNNEL_H
	var ch := 1.6 if sewer else 0.0      # sewer: slanted corners, so it reads as a pipe
	var z := Vector2(0.25, 0.25)
	var is_gap: bool = engine.kinds[i] == engine.GAP
	for side in [-1.0, 1.0]:
		var a0: Vector3 = p0 + r0 * side * w - u0 * 0.4
		var a1: Vector3 = p1 + r1 * side * w - u1 * 0.4
		var b0: Vector3 = p0 + r0 * side * w + u0 * (th - ch)
		var b1: Vector3 = p1 + r1 * side * w + u1 * (th - ch)
		var t0: Vector3 = p0 + r0 * side * (w - ch) + u0 * th
		var t1: Vector3 = p1 + r1 * side * (w - ch) + u1 * th
		_quad2(road, a0, a1, b1, b0)
		if sewer:
			_quad2(road, b0, b1, t1, t0)
		# The floor between the road and the wall: a platform edge (subway) or water (sewer).
		var e0: Vector3 = p0 + r0 * side * (hw + 0.14) - u0 * 0.3
		var e1: Vector3 = p1 + r1 * side * (hw + 0.14) - u1 * 0.3
		if sewer:
			var wave: float = 0.09 + 0.04 * sin(float(gi) * 0.9)
			_gquad(glow, e0, a0 + u0 * 0.1, a1 + u1 * 0.1, e1, col * wave)
		else:
			_quad2(road, e0, a0 + u0 * 0.1, a1 + u1 * 0.1, e1)
			if not is_gap:
				_gquad(glow, e0 + u0 * 0.02, e0 + r0 * side * 0.12 + u0 * 0.02, e1 + r1 * side * 0.12 + u1 * 0.02, e1 + u1 * 0.02, Color(1.0, 0.9, 0.2) * 0.8)
		# Lit bands along the wall.
		var s0v: Vector3 = p0 + r0 * side * (w - 0.02)
		var s1v: Vector3 = p1 + r1 * side * (w - 0.02)
		if sewer:
			_gquad(glow, s0v + u0 * 0.5, s1v + u1 * 0.5, s1v + u1 * 0.58, s0v + u0 * 0.58, col * 0.9)
			# A rib round the pipe every 4 m.
			if gi % 4 == 0:
				_gquad(glow, s0v - u0 * 0.3, s0v + (p1 - p0) * 0.12 - u0 * 0.3, s0v + (p1 - p0) * 0.12 + u0 * (th - ch), s0v + u0 * (th - ch), col * 0.45)
				var tr0: Vector3 = p0 + r0 * side * (w - ch - 0.02) + u0 * (th - 0.02)
				_gquad(glow, s0v + u0 * (th - ch), s0v + (p1 - p0) * 0.12 + u0 * (th - ch), tr0 + (p1 - p0) * 0.12, tr0, col * 0.45)
		else:
			_gquad(glow, s0v + u0 * 1.3, s1v + u1 * 1.3, s1v + u1 * 1.55, s0v + u0 * 1.55, col * 1.1)
			_gquad(glow, s0v + u0 * 2.6, s1v + u1 * 2.6, s1v + u1 * 2.66, s0v + u0 * 2.66, Color(0.8, 0.85, 1.0) * 0.5)
			# Wall panels (adverts) every 8 m, a pillar light between them.
			if gi % 8 < 3:
				_gquad(glow, s0v + u0 * 3.0, s1v + u1 * 3.0, s1v + u1 * 4.6, s0v + u0 * 4.6, (GATE_COLORS[(gi / 8) % 3] as Color) * 0.3)
			elif gi % 8 == 5:
				_gquad(glow, s0v + u0 * 0.2, s0v + (p1 - p0) * 0.15 + u0 * 0.2, s0v + (p1 - p0) * 0.15 + u0 * (th - 0.3), s0v + u0 * (th - 0.3), Color(0.8, 0.85, 1.0) * 0.6)
	var wr: float = w - ch
	_quad2(road, p0 - r0 * wr + u0 * th, p1 - r1 * wr + u1 * th, p1 + r1 * wr + u1 * th, p0 + r0 * wr + u0 * th)
	# Roof lights.
	if gi % 3 == 0:
		var lc: Color = col * 1.2 if sewer else Color(1.0, 0.97, 0.9) * 1.5
		_gquad(glow, p0 - r0 * 0.7 + u0 * (th - 0.03), p0 + r0 * 0.7 + u0 * (th - 0.03), p0 + r0 * 0.7 + (p1 - p0) * 0.5 + u0 * (th - 0.03), p0 - r0 * 0.7 + (p1 - p0) * 0.5 + u0 * (th - 0.03), lc)
	# Mouths: a lit frame, and a sign over the way in.
	for end in [[i - 1, p0, u0, r0, true], [i + 1, p1, u1, r1, false]]:
		if _tube_at(end[0]) > 0 or end[0] < 0 or end[0] >= engine.tubes.size():
			continue
		var p: Vector3 = end[1]
		var u: Vector3 = end[2]
		var r: Vector3 = end[3]
		var fc: Color = col * 2.0
		for side in [-1.0, 1.0]:
			var e: Vector3 = p + r * side * w
			_gquad(glow, e - r * side * 0.3 - u * 0.4, e - u * 0.4, e + u * (th - ch), e - r * side * 0.3 + u * (th - ch), fc)
			if sewer:
				var tp: Vector3 = p + r * side * (w - ch) + u * th
				_gquad(glow, e + u * (th - ch), e - r * side * 0.3 + u * (th - ch), tp - u * 0.3, tp, fc)
		_gquad(glow, p - r * wr + u * (th - 0.3), p + r * wr + u * (th - 0.3), p + r * wr + u * th, p - r * wr + u * th, fc)
		if end[4]:
			var lb := Label3D.new()
			lb.text = tr("SEWER") if sewer else tr("SUBWAY")
			lb.font_size = 96
			lb.pixel_size = 0.012
			lb.modulate = col
			lb.outline_size = 14
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			node.add_child(lb)
			lb.global_position = p + u * (th + 0.9)

## A wall seen from both sides.
func _quad2(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var z := Vector2(0.25, 0.25)
	_quad(st, a, b, c, d, Vector3.ZERO, z, z)
	_quad(st, b, a, d, c, Vector3.ZERO, z, z)

## A tall glowing post (two crossed blades) at the edge of a gap.
func _beacon(st: SurfaceTool, base: Vector3, u: Vector3, r: Vector3, f: Vector3, col: Color) -> void:
	var h := 1.5
	_gquad(st, base - r * 0.07, base + r * 0.07, base + r * 0.07 + u * h, base - r * 0.07 + u * h, col)
	_gquad(st, base - f * 0.07, base + f * 0.07, base + f * 0.07 + u * h, base - f * 0.07 + u * h, col)
	# A cap that reads from far off.
	_gquad(st, base - r * 0.2 + u * h, base + r * 0.2 + u * h, base + r * 0.2 + u * (h + 0.16), base - r * 0.2 + u * (h + 0.16), col)

func _pillar(st: SurfaceTool, top: Vector3) -> void:
	var w := 0.5
	var bot := top + Vector3.DOWN * 200.0
	var o := [Vector3(-w, 0, -w), Vector3(w, 0, -w), Vector3(w, 0, w), Vector3(-w, 0, w)]
	for k in 4:
		var a: Vector3 = o[k]
		var b: Vector3 = o[(k + 1) % 4]
		_quad(st, top + a, top + b, bot + b, bot + a, Vector3.ZERO, Vector2(0.25, 0.25), Vector2(0.25, 0.25))

# ---------- objects ----------

func _sync_objects() -> void:
	var seen := {}
	for o in engine.objects:
		var id: int = o.id
		if o.hit and o.k != "gate":
			continue
		if float(o.s) > engine.s + 120.0:
			break
		seen[id] = true
		var n: Node3D = obj_nodes.get(id)
		if n == null:
			n = _make_obj(o)
			obj_nodes[id] = n
		_place_obj(n, o)
	for id in obj_nodes.keys():
		if not seen.has(id):
			obj_nodes[id].queue_free()
			obj_nodes.erase(id)

func _mat(key: String, make: Callable) -> Material:
	if not mats.has(key):
		mats[key] = make.call()
	return mats[key]

func _make_obj(o: Dictionary) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var hw: float = engine.HW
	match str(o.k):
		"gem":
			var m := SphereMesh.new()
			m.radius = 0.2
			m.height = 0.5
			m.radial_segments = 4
			m.rings = 2
			var mi := _part(n, m, _mat("gem", _glow.bind(Color(0.3, 1.0, 1.0), 2.0)), Vector3.ZERO)
			mi.name = "spin"
		"block":
			var w: float = float(o.w) * hw * 2.0
			_part(n, _box(Vector3(w, 0.75, 0.5)), _mat("block", _solid.bind(Color(0.05, 0.05, 0.09), 0.8, 0.2)), Vector3(0, 0.375, 0))
			_part(n, _box(Vector3(w + 0.04, 0.08, 0.54)), _mat("block_top", _glow.bind(Color(1.0, 0.5, 0.1))), Vector3(0, 0.75, 0))
			_part(n, _box(Vector3(w + 0.04, 0.05, 0.54)), _mat("block_mid", _glow.bind(Color(1.0, 0.2, 0.6))), Vector3(0, 0.3, 0))
			# Clear outline (owner 2026-12-09: obstacle edges should be obvious): glowing
			# corner posts, a lit front frame and a warning strip on the road before it.
			var edge := _mat("block_edge", _glow.bind(Color(1.0, 0.75, 0.2), 2.4))
			for ex in [-1.0, 1.0]:
				for ez in [-1.0, 1.0]:
					_part(n, _box(Vector3(0.06, 0.8, 0.06)), edge, Vector3(ex * (w * 0.5 + 0.02), 0.4, ez * 0.27))
			_part(n, _box(Vector3(w + 0.1, 0.05, 0.04)), edge, Vector3(0, 0.03, 0.28))
			_part(n, _box(Vector3(w + 0.3, 0.015, 0.9)), _mat("block_warn", _glow.bind(Color(1.0, 0.3, 0.1, 0.45), 1.2)), Vector3(0, 0.01, 0.9))
		"saw":
			var blade := Node3D.new()
			blade.name = "spin"
			n.add_child(blade)
			var disc := CylinderMesh.new()
			disc.top_radius = 0.5
			disc.bottom_radius = 0.5
			disc.height = 0.06
			disc.radial_segments = 20
			var steel := _mat("steel", _solid.bind(Color(0.75, 0.78, 0.85), 1.0, 0.15))
			# _part(blade, disc, steel, Vector3.ZERO).rotation_degrees = Vector3(0, 0, 90)
			# for k in 10: tooth at Vector3(0, cos(a) * 0.55, sin(a) * 0.55), tooth.rotation.x = -a + 0.5
			# [2026-12-12] The blade faced sideways: from behind it was a thin line with a red
			# ball on it (owner: "do you just avoid the ball?"). It faces the player now -- a round
			# toothed blade with a red-hot face -- and the rail it runs on is grey, not red.
			_part(blade, disc, steel, Vector3.ZERO).rotation_degrees = Vector3(90, 0, 0)
			for k in 12:
				var a := TAU * k / 12.0
				var tooth := _part(blade, _box(Vector3(0.14, 0.2, 0.05)), steel, Vector3(cos(a) * 0.56, sin(a) * 0.56, 0))
				tooth.rotation.z = a - PI / 2.0 + 0.5
			var face := CylinderMesh.new()
			face.top_radius = 0.4
			face.bottom_radius = 0.4
			face.height = 0.08
			face.radial_segments = 20
			_part(blade, face, _mat("saw_face", _glow.bind(SAW_COL, 1.5)), Vector3.ZERO).rotation_degrees = Vector3(90, 0, 0)
			for k in 3:
				var sa := TAU * k / 3.0
				var spoke := _part(blade, _box(Vector3(0.7, 0.07, 0.1)), steel, Vector3.ZERO)
				spoke.rotation.z = sa
			_part(blade, _sphere(0.1), steel, Vector3.ZERO)
			# The slot it slides in.
			# var slot := _part(n, _box(Vector3(hw * 1.6, 0.02, 0.12)), ...
			# The slot shows the blade's real reach (2026-12-12: saws keep to one side now).
			# var slot := _part(n, _box(Vector3(float(o.amp) * 2.0 * hw + 1.0, 0.02, 0.12)), _mat("slot", _glow.bind(Color(1.0, 0.1, 0.1), 1.2)), Vector3.ZERO)
			var reach: float = float(o.amp) * 2.0 * hw + 1.0
			var slot := _part(n, _box(Vector3(reach, 0.02, 0.14)), _mat("slot_grey", _glow.bind(Color(0.32, 0.36, 0.45), 1.0)), Vector3.ZERO)
			slot.name = "slot"
			for sx in [-1.0, 1.0]:
				_part(slot, _box(Vector3(0.08, 0.3, 0.16)), _mat("slot_stop", _glow.bind(SAW_COL, 1.6)), Vector3(sx * reach * 0.5, 0.15, 0))
			# A red danger glow round the blade so its reach reads at speed.
			var ring := TorusMesh.new()
			ring.inner_radius = 0.62
			ring.outer_radius = 0.7
			var halo_r := _part(blade, ring, _mat("saw_ring", _glow.bind(SAW_COL, 2.4)), Vector3.ZERO)
			halo_r.rotation_degrees = Vector3(90, 0, 0)
		"laser":
			var post := _mat("post", _solid.bind(Color(0.08, 0.08, 0.12), 0.8, 0.3))
			for sx in [-1.0, 1.0]:
				_part(n, _box(Vector3(0.18, 1.0, 0.18)), post, Vector3(sx * (hw + 0.05), 0.5, 0))
			var beams := Node3D.new()
			beams.name = "beams"
			n.add_child(beams)
			# A red line on the road marks where the beams cross (owner 2026-12-09).
			# _part(n, _box(Vector3(hw * 2.0, 0.015, 0.3)), _mat("laser_floor", _glow.bind(Color(1.0, 0.1, 0.1, 0.6), 1.4)), Vector3(0, 0.01, 0))
			# for k in 3: ... _mat("beam", _glow.bind(Color(1.0, 0.08, 0.1), 2.6)) ...
			# [2026-12-12] Violet, not red (owner: "there's also a red wall?"): the beams, the
			# line on the road and a lit cap on each post.
			_part(n, _box(Vector3(hw * 2.0, 0.015, 0.3)), _mat("laser_floor_v", _glow.bind(Color(LASER_COL.r, LASER_COL.g, LASER_COL.b, 0.6), 1.4)), Vector3(0, 0.01, 0))
			for sx in [-1.0, 1.0]:
				_part(n, _box(Vector3(0.24, 0.12, 0.24)), _mat("laser_cap", _glow.bind(LASER_COL, 2.2)), Vector3(sx * (hw + 0.05), 1.06, 0))
			for k in 3:
				_part(beams, _box(Vector3(hw * 2.0, 0.045, 0.045)), _mat("beam_v", _glow.bind(LASER_COL, 2.6)), Vector3(0, 0.16 + k * 0.2, 0))
		"boost", "slow":
			var boost: bool = o.k == "boost"
			var ring := TorusMesh.new()
			ring.inner_radius = 0.45
			ring.outer_radius = 0.62
			# var col := Color(0.15, 1.0, 0.95) if boost else Color(1.0, 0.15, 0.2)
			var col := Color(0.15, 1.0, 0.95) if boost else SLOW_COL   # speed trap: lime, not red
			_part(n, ring, _mat(str(o.k) + "_ring", _glow.bind(col, 2.0)), Vector3(0, 0.03, 0))
			var pad := CylinderMesh.new()
			pad.top_radius = 0.45
			pad.bottom_radius = 0.45
			pad.height = 0.02
			_part(n, pad, _mat(str(o.k) + "_pad", _glow.bind(Color(col.r, col.g, col.b, 0.35), 1.0)), Vector3(0, 0.02, 0))
			if boost:
				for k in 2:
					var chev := _part(n, PrismMesh.new(), _mat("chev", _glow.bind(Color(1, 1, 1), 1.6)), Vector3(0, 0.05, -0.1 + k * 0.25))
					chev.scale = Vector3(0.4, 0.02, 0.18)
					chev.rotation_degrees = Vector3(-90, 0, 0)
		"shield", "magnet", "orb":
			var col2: Color = Color(0.35, 0.7, 1.0) if o.k == "shield" else (Color(1.0, 0.8, 0.2) if o.k == "magnet" else GATE_COLORS[int(o.col)])
			var core := _part(n, _sphere(0.26), _mat("core_" + str(o.k) + str(o.col), _glow.bind(col2, 2.0)), Vector3.ZERO)
			core.name = "spin"
			_part(n, _sphere(0.42), _mat("shell_" + str(o.k) + str(o.col), _glow.bind(Color(col2.r, col2.g, col2.b, 0.25), 1.0)), Vector3.ZERO)
			if o.k == "orb":
				_shape_mark(n, int(o.col), col2, 0.18, Vector3(0, 0.6, 0))
		"cp":
			# Checkpoint arch (owner 2026-12-12): green posts, a lit bar with the distance,
			# a chequered line across the road.
			var cpm := _mat("cp", _glow.bind(Color(0.3, 1.0, 0.5), 2.2))
			for sx in [-1.0, 1.0]:
				_part(n, _box(Vector3(0.2, 2.8, 0.2)), cpm, Vector3(sx * (hw + 0.15), 1.4, 0))
			_part(n, _box(Vector3(hw * 2.0 + 0.5, 0.5, 0.12)), _mat("cp_bar", _solid.bind(Color(0.02, 0.08, 0.04), 0.5, 0.4)), Vector3(0, 2.75, 0))
			_part(n, _box(Vector3(hw * 2.0 + 0.5, 0.06, 0.14)), cpm, Vector3(0, 3.02, 0))
			_part(n, _box(Vector3(hw * 2.0 + 0.5, 0.06, 0.14)), cpm, Vector3(0, 2.48, 0))
			for k in 12:
				var cw := hw * 2.0 / 12.0
				_part(n, _box(Vector3(cw, 0.015, 0.3)), _mat("cp_w" if k % 2 == 0 else "cp_g", _glow.bind(Color(1, 1, 1, 0.9) if k % 2 == 0 else Color(0.2, 1.0, 0.4, 0.9), 1.4)),
					Vector3(-hw + cw * (k + 0.5), 0.01, 0))
			var lb := Label3D.new()
			# lb.text = tr("CHECKPOINT") + "  %d m" % int(float(o.n) * engine.CP_LEN)
			var cp_at: float = float(o.n) * engine.CP_LEN
			lb.text = tr("CHECKPOINT") + "  %d m" % int(cp_at)
			# Owner 2026-12-12: "checkpoints that mark a new level": the arch where a level
			# starts is gold, taller, and names the level.
			if is_zero_approx(fmod(cp_at, engine.ZONE_LEN)):
				var gold := _mat("cp_level", _glow.bind(Color(1.0, 0.8, 0.2), 2.4))
				for sx in [-1.0, 1.0]:
					_part(n, _box(Vector3(0.3, 4.6, 0.3)), gold, Vector3(sx * (hw + 0.5), 2.3, 0))
				_part(n, _box(Vector3(hw * 2.0 + 1.3, 0.12, 0.2)), gold, Vector3(0, 4.6, 0))
				_part(n, _box(Vector3(hw * 2.0 + 1.3, 0.12, 0.2)), gold, Vector3(0, 3.3, 0))
				var ll := Label3D.new()
				ll.text = tr("LEVEL %d") % engine.level_at(cp_at) + "\n" + tr(str(engine.ZONES[engine.zone_at(cp_at)].name))
				ll.font_size = 80
				ll.pixel_size = 0.005
				ll.modulate = Color(1.0, 0.9, 0.5)
				ll.outline_size = 12
				ll.position = Vector3(0, 3.95, 0.1)
				n.add_child(ll)
			lb.font_size = 72
			lb.pixel_size = 0.004
			lb.modulate = Color(0.75, 1.0, 0.8)
			lb.outline_size = 10
			lb.position = Vector3(0, 2.75, 0.08)
			n.add_child(lb)
		"gate":
			var gc: Color = GATE_COLORS[int(o.col)]
			var frame := _mat("gate_" + str(o.col), _glow.bind(gc, 2.0))
			for sx in [-1.0, 1.0]:
				_part(n, _box(Vector3(0.22, 2.4, 0.3)), frame, Vector3(sx * (hw + 0.1), 1.2, 0))
			_part(n, _box(Vector3(hw * 2.0 + 0.44, 0.22, 0.3)), frame, Vector3(0, 2.4, 0))
			_part(n, _box(Vector3(hw * 2.0, 2.3, 0.02)), _mat("gate_f" + str(o.col), _glow.bind(Color(gc.r, gc.g, gc.b, 0.16), 1.0)), Vector3(0, 1.15, 0))
			_shape_mark(n, int(o.col), gc, 0.4, Vector3(0, 1.6, 0))
	return n

## Each gate colour also has a shape (circle, triangle, square), so colour is never the only cue.
func _shape_mark(n: Node3D, col: int, c: Color, r: float, pos: Vector3) -> void:
	var m := _mat("mark" + str(col), _glow.bind(c, 2.4))
	match col:
		0:
			var t := TorusMesh.new()
			t.inner_radius = r * 0.8
			t.outer_radius = r
			_part(n, t, m, pos).rotation_degrees = Vector3(90, 0, 0)
		1:
			var p := PrismMesh.new()
			p.size = Vector3(r * 2.0, r * 1.8, 0.06)
			_part(n, p, m, pos)
		_:
			_part(n, _box(Vector3(r * 1.7, r * 1.7, 0.06)), m, pos)

func _place_obj(n: Node3D, o: Dictionary) -> void:
	var x: float = float(o.x)
	var hh: float = float(o.h)
	if o.k == "saw":
		x = engine.saw_x(o)
	var t: Transform3D = engine.xform(float(o.s))
	var base := t.origin + t.basis.y * hh
	n.global_transform = Transform3D(t.basis, base + t.basis.x * (x * engine.HW))
	var sp := n.get_node_or_null("spin")
	if sp:
		if o.k == "saw":
			sp.position = Vector3(0, 0.5, 0)
			# sp.rotation.x = -clock * 14.0
			sp.position = Vector3(0, 0.62, 0)
			sp.rotation.z = -clock * 14.0
		else:
			sp.rotation.y = clock * 2.5
			sp.position.y = 0.08 * sin(clock * 4.0 + float(o.s))
	if o.k == "saw":
		var slot := n.get_node_or_null("slot")
		if slot:
			slot.global_position = base + t.basis.x * (float(o.x) * engine.HW) + t.basis.y * 0.01
	if o.k == "laser":
		var on: bool = engine.laser_on(o)
		var beams := n.get_node("beams") as Node3D
		beams.visible = on or fmod(clock * 8.0, 1.0) < 0.15
	if o.k == "gate" and o.hit:
		n.visible = fmod(clock * 10.0, 1.0) < 0.5

# ---------- per frame ----------

func tick(dt: float) -> void:
	clock += dt
	_sync_chunks()
	_sync_objects()
	var t: Transform3D = engine.xform(engine.s)
	var r: float = engine.BR
	var pos: Vector3 = t.origin + t.basis.x * (engine.x * engine.HW) + t.basis.y * (engine.h + r)
	ball_root.global_transform = Transform3D(t.basis, pos)
	ball.basis = Basis(Vector3.RIGHT, -engine.spin)
	ball_mat.set_shader_parameter("time", clock)
	halo.visible = engine.color >= 0
	if halo.visible:
		halo.material_override = _mat("halo" + str(engine.color), _glow.bind(GATE_COLORS[engine.color], 2.0))
		halo.rotation = Vector3(0, clock * 2.0, PI / 2.0)
	shield_bubble.visible = engine.shield_t > 0.0 or engine.boost_t > 0.0
	ball_light.light_energy = 0.7 + (1.0 if engine.boost_t > 0.0 else 0.0)
	# Speed tail: positions of the last ~0.45 s.
	tail_pts.push_front(pos)
	var keep := tail_keep
	while tail_pts.size() > keep:
		tail_pts.pop_back()
	_draw_tail()
	# Camera: behind and above the ball in the road's own frame (so twists and loops turn the world).
	# var back: Transform3D = engine.xform(engine.s - 6.5)
	# var eye: Vector3 = back.origin + back.basis.y * 2.5 + back.basis.x * (engine.x * engine.HW * 0.5)
	# Faster = higher and a little further back, so more road ahead shows (owner 2026-12-09).
	var fast := clampf((engine.speed - engine.START_SPEED) / (engine.MAX_SPEED - engine.START_SPEED), 0.0, 1.0)
	var back: Transform3D = engine.xform(engine.s - 6.5 - fast * 2.5)
	var eye: Vector3 = back.origin + back.basis.y * (2.5 + fast * 3.0) + back.basis.x * (engine.x * engine.HW * 0.5)
	var look: Vector3 = engine.point(engine.s + 7.0, engine.x * 0.4, 0.4)
	var want := Transform3D(Basis.IDENTITY, eye).looking_at(look, back.basis.y)
	if not cam_ready:
		cam.global_transform = want
		cam_ready = true
	else:
		cam.global_transform = cam.global_transform.interpolate_with(want, minf(1.0, dt * 7.0))
	cam.fov = lerpf(cam.fov, 70.0 + (14.0 if engine.boost_t > 0.0 else 0.0) + engine.speed * 0.25, minf(1.0, dt * 3.0))
	_update_cars(pos, -t.basis.z)

func snap_camera() -> void:
	cam_ready = false
	tail_pts.clear()

## A new road (new run or checkpoint restart): drop every piece of the old one, or the
## chunks and objects it left ahead would stand where the new road goes.
func reset_road() -> void:
	for c in chunks.values():
		c.queue_free()
	chunks.clear()
	tunnel.clear()
	for id in obj_nodes.keys():
		obj_nodes[id].queue_free()
	obj_nodes.clear()
	snap_camera()

func _draw_tail() -> void:
	tail_mesh.clear_surfaces()
	if tail_pts.size() < 3:
		return
	tail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var cpos := cam.global_position
	var n := tail_pts.size()
	var col: Color = tail_col if not voodoo else Color(1.0, 0.45, 0.1)
	if fx_id == "comet" and not voodoo:
		col = Color.from_hsv(fmod(clock * 0.15, 1.0), 0.6, 1.0)
	for i in n:
		var p: Vector3 = tail_pts[i]
		var nxt: Vector3 = tail_pts[mini(i + 1, n - 1)]
		var prv: Vector3 = tail_pts[maxi(i - 1, 0)]
		var dir := (prv - nxt)
		if dir.length() < 0.001:
			dir = Vector3.FORWARD
		var side := dir.cross(cpos - p).normalized()
		var k := 1.0 - float(i) / float(n - 1)
		var w: float = engine.BR * (0.55 * k + 0.03) * tail_width
		var c := Color(col.r * 1.2, col.g * 1.2, col.b * 1.2, k * k * k * 0.5)
		tail_mesh.surface_set_color(c)
		tail_mesh.surface_add_vertex(p + side * w)
		tail_mesh.surface_set_color(c)
		tail_mesh.surface_add_vertex(p - side * w)
	tail_mesh.surface_end()

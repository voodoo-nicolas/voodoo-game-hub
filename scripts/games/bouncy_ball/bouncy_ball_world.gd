extends Node3D

## Ball Climb Reloaded: the wall you climb, its ledges, coins, the flag, the ball and the
## camera (owner's picture, 2026-12-02: a stone tower in a starry purple sky, glowing
## crystal spikes, green slime pads, wooden planks, a golden flag at the top).
## Reads a bouncy_ball_climb.gd engine each frame; builds meshes once per level.
## Skull mode: a black tower under a red moon, bone ledges, blood spikes, a skull ball.
## 2026-12-29 (owner: "expand this game"): 20 places (bouncy_ball_places.gd) on any wall line
## (bouncy_ball_path.gd). Who draws what: bouncy_ball_build.gd wall + ledges, bouncy_ball_decor.gd things on the
## wall, bouncy_ball_scenery.gd land + sky + weather, bouncy_ball_mats.gd pictures + shaders. This file puts them
## together, moves them, and owns the ball, the trail and the camera.

const Climb = preload("res://scripts/games/bouncy_ball/bouncy_ball_climb.gd")
const Places = preload("res://scripts/games/bouncy_ball/bouncy_ball_places.gd")
const Geo = preload("res://scripts/games/bouncy_ball/bouncy_ball_geo.gd")
const Mats = preload("res://scripts/games/bouncy_ball/bouncy_ball_mats.gd")
const Build = preload("res://scripts/games/bouncy_ball/bouncy_ball_build.gd")
const Decor = preload("res://scripts/games/bouncy_ball/bouncy_ball_decor.gd")
const Scenery = preload("res://scripts/games/bouncy_ball/bouncy_ball_scenery.gd")
const SEE := 26.0                    # ledges further up or down than this are not drawn
const CHUNK := 14.0                  # things on the wall are drawn in pieces this high
## Ball looks drawn by BALL_SHADER (pattern ids; bouncy_ball_game.gd BALLS "pat").
const PATTERNS := ["band", "beach", "stripes", "dots", "galaxy", "lava", "metal", "checker", "soccer", "eye", "eight", "planet", "rainbow", "disco", "basket", "melon"]
const BALL_SHADER := """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec3 col_a : source_color = vec3(1.0, 0.23, 0.23);
uniform vec3 col_b : source_color = vec3(1.0);
uniform int pattern = 0;
uniform float time = 0.0;
varying vec3 lp;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453); }
vec3 hue(float h) { return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
void vertex() { lp = normalize(VERTEX); }
void fragment() {
	vec3 p = normalize(lp);
	float ang = atan(p.z, p.x);
	vec3 c = col_a;
	float rough = 0.32;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	if (pattern == 0) {
		c = mix(col_a, col_b, step(abs(p.y), 0.13));
	} else if (pattern == 1) {
		float seg = floor((ang + PI) / (TAU / 6.0));
		c = mod(seg, 2.0) < 0.5 ? col_a : col_b;
		if (abs(p.y) > 0.9) { c = vec3(1.0); }
	} else if (pattern == 2) {
		c = mix(col_a, col_b, step(0.0, sin(p.y * 15.0)));
	} else if (pattern == 3) {
		vec3 f = fract(p * 3.0) - 0.5;
		c = mix(col_a, col_b, step(length(f), 0.27));
	} else if (pattern == 4) {
		float sw = sin(ang * 3.0 + p.y * 6.0 + time * 0.4);
		c = mix(col_a, col_b * 0.8, smoothstep(0.3, 1.0, sw) * 0.55);
		float st = step(0.975, hash(floor(p * 34.0)));
		emit = col_b * st * 2.5 + col_a * 0.15;
		rough = 0.25;
	} else if (pattern == 5) {
		float n = sin(p.x * 9.0 + sin(p.y * 7.0)) * sin(p.y * 8.0 + sin(p.z * 6.0)) * sin(p.z * 10.0 + time * 0.6);
		float crack = smoothstep(0.14, 0.0, abs(n));
		c = mix(col_a, col_b, crack);
		emit = col_b * crack * (1.6 + 0.5 * sin(time * 3.0));
		rough = 0.85;
	} else if (pattern == 6) {
		metal = 1.0;
		rough = 0.16;
	} else if (pattern == 7) {
		float u = floor((ang + PI) / (TAU / 8.0));
		float v = floor((p.y + 1.0) * 3.0);
		c = mod(u + v, 2.0) < 0.5 ? col_a : col_b;
	} else if (pattern == 8) {
		float g = 0.5257;
		float h = 0.8507;
		vec3 d[12] = vec3[](vec3(0.0, g, h), vec3(0.0, g, -h), vec3(0.0, -g, h), vec3(0.0, -g, -h), vec3(g, h, 0.0), vec3(-g, h, 0.0),
			vec3(g, -h, 0.0), vec3(-g, -h, 0.0), vec3(h, 0.0, g), vec3(h, 0.0, -g), vec3(-h, 0.0, g), vec3(-h, 0.0, -g));
		float m = 0.0;
		for (int i = 0; i < 12; i++) { m = max(m, dot(p, d[i])); }
		c = mix(col_a, col_b, step(0.935, m));
	} else if (pattern == 9) {
		c = vec3(0.96, 0.94, 0.9);
		if (p.z > 0.76) { c = col_b; }
		if (p.z > 0.92) { c = vec3(0.02); }
		c = mix(c, vec3(0.85, 0.1, 0.1), step(p.z, 0.2) * step(0.985, abs(sin(ang * 9.0 + p.y * 4.0))) * 0.6);
		rough = 0.12;
	} else if (pattern == 10) {
		if (p.z > 0.8) { c = vec3(0.97); }
		rough = 0.08;
	} else if (pattern == 11) {
		float b = sin(p.y * 10.0 + sin(ang * 2.0 + p.y * 4.0) * 0.8);
		c = mix(col_a, col_b, b * 0.5 + 0.5);
		rough = 0.6;
	} else if (pattern == 12) {
		c = hue(fract(ang / TAU + p.y * 0.3 + time * 0.15));
		emit = c * 0.25;
	} else if (pattern == 13) {
		float u2 = (ang + PI) / (TAU / 14.0);
		float v2 = (p.y + 1.0) * 7.0;
		float k = hash(vec3(floor(u2), floor(v2), 1.0));
		c = col_a * (0.75 + 0.5 * k);
		metal = 0.6;
		rough = 0.1;
		emit = hue(fract(k + time * 0.2)) * step(0.88, fract(k * 7.0 + time * 0.7)) * 1.6;
		if (min(fract(u2), fract(v2)) < 0.08) { c *= 0.3; emit *= 0.0; }
	} else if (pattern == 14) {
		float seam = min(min(abs(p.x), abs(p.y)), abs(abs(p.z) - 0.72));
		c = mix(col_b, col_a, smoothstep(0.02, 0.045, seam));
		rough = 0.7;
	} else if (pattern == 15) {
		float w = sin(ang * 10.0 + sin(p.y * 6.0) * 0.8);
		c = mix(col_a, col_b, smoothstep(-0.2, 0.3, w));
	}
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit + col_b * fr * 0.3;
}
"""

var engine
var level_root: Node3D
var ledge_nodes: Array = []
var coin_nodes: Array = []
var ball: Node3D
var ball_body: MeshInstance3D
var ball_band: MeshInstance3D
var skull_eyes: Node3D
var cam: Camera3D
var env: Environment
var scenery: Node3D
var cam_s := 0.0
var cam_y := 0.0
var cam_n := Vector2.RIGHT
var voodoo := false
var squash := 0.0
var ball_a := Color("ff3b3b")
var ball_b := Color("ffffff")
var mats := {}
var saw_nodes: Array = []            # [holder, spinner, saw dict]
var band_nodes: Array = []           # one per turning floor: the wall and what hangs on it
var gear_nodes: Array = []           # [node, speed]
var drop_nodes: Array = []           # [node, warning spot, drop dict]
var beacon: Node3D                   # the lighthouse lamp
var wind_fx: CPUParticles3D
var belts: Array = []                # belt materials [mat, direction]
var light: DirectionalLight3D
var ball_mat: ShaderMaterial
var ball_pat := 0
var planet_ring: MeshInstance3D
var shadow_blob: MeshInstance3D      # a soft dark spot on the ledge under the ball (shows where you'll land)
## Trails (Shop, owner 2026-12-12): a ribbon behind the ball and/or particles.
var trail_id := ""
var trail_col := Color.WHITE
var trail_mi: MeshInstance3D
var trail_mesh: ImmediateMesh
var trail_pts: Array = []
var trail_keep := 0
var trail_fx: CPUParticles3D
static var _tex_cache := {}
var cloud_nodes: Array = []          # [pivot, ledge]
var build_ms := 0

## The place of a level (name, colours); the level list and the pop-up read it.
static func theme_of(lv: int) -> Dictionary:
	return Places.of(lv)

func setup(e) -> void:
	engine = e
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0   # the sky has its own haze; density was 0.004: far things washed out (2026-12-29)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	scenery = Scenery.new()
	add_child(scenery)
	scenery.setup(env)
	# var light := DirectionalLight3D.new()
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 35, 0)
	light.light_energy = 1.1
	# Ledges cast shadows on the wall and on each other (depth, 2026-12-12).
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 28.0
	light.shadow_blur = 1.5
	add_child(light)
	cam = Camera3D.new()
	cam.fov = 62
	cam.current = true
	add_child(cam)
	ball = Node3D.new()
	add_child(ball)
	ball_body = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = Climb.BALL_R
	sm.height = Climb.BALL_R * 2.0
	ball_body.mesh = sm
	ball.add_child(ball_body)
	ball_band = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = Climb.BALL_R * 0.93
	tm.outer_radius = Climb.BALL_R * 1.04
	ball_band.mesh = tm
	ball_body.add_child(ball_band)
	skull_eyes = Node3D.new()
	ball_body.add_child(skull_eyes)
	var eye_m := _mat(Color("0a0006"), 0.9, Color("ff2030") * 0.6)
	for k in 2:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = Climb.BALL_R * 0.26
		em.height = Climb.BALL_R * 0.52
		eye.mesh = em
		eye.material_override = eye_m
		eye.position = Vector3((k - 0.5) * Climb.BALL_R * 0.75, Climb.BALL_R * 0.15, Climb.BALL_R * 0.78)
		skull_eyes.add_child(eye)
	var nose := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.06, 0.08, 0.06)
	nose.mesh = nm
	nose.material_override = eye_m
	nose.position = Vector3(0, -Climb.BALL_R * 0.2, Climb.BALL_R * 0.9)
	skull_eyes.add_child(nose)
	ball_mat = ShaderMaterial.new()
	var bsh := Shader.new()
	bsh.code = BALL_SHADER
	ball_mat.shader = bsh
	planet_ring = MeshInstance3D.new()
	var pr := TorusMesh.new()
	pr.inner_radius = Climb.BALL_R * 1.25
	pr.outer_radius = Climb.BALL_R * 1.6
	pr.rings = 24
	planet_ring.mesh = pr
	planet_ring.scale = Vector3(1.0, 0.12, 1.0)
	planet_ring.rotation_degrees = Vector3(20, 0, 14)
	planet_ring.visible = false
	ball.add_child(planet_ring)
	shadow_blob = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	shadow_blob.mesh = pm
	var sbm := StandardMaterial3D.new()
	sbm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sbm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sbm.albedo_texture = _soft_dot()
	sbm.albedo_color = Color(0, 0, 0, 0.55)
	shadow_blob.material_override = sbm
	shadow_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow_blob)
	_build_trail()
	_build_wind()
	if _quality >= 0:
		_set_quality(_quality)
	set_voodoo(false)

func _mat(c: Color, rough := 0.8, emit := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
	return m

func set_voodoo(on: bool) -> void:
	voodoo = on
	mats["skull_edge"] = _mat(Color("f0e8d0"), 0.7)
	skull_eyes.visible = on
	ball_band.visible = not on
	_apply_ball_mats()
	if trail_fx:
		set_trail(trail_id, trail_col)
	if engine and engine.path != null:
		rebuild()

## Materials of this level: only the kinds of ledge it has.
func _level_mats(place: Dictionary, m: Dictionary) -> void:
	var tint: Color = m.tint
	var kinds := {}
	for l in engine.ledges:
		kinds[int(l.kind)] = true
	Mats.keep_only([place.wall, place.ledge, place.ground, "tile", "plank", "tread", "ice", "belt"])
	mats.clear()
	mats["skull"] = voodoo
	mats["wall"] = Mats.surface(place.wall, Color(place.wall_tint) * tint, {"glow_col": Color(place.get("glow", place.win)) if not voodoo else Color("ff2a18"),
		"metal": {"brass": 0.55, "station": 0.35, "gold": 0.45}.get(place.wall, 0.0)})
	var lt := Color(place.ledge_tint) if not voodoo else Color("e8dcc4")
	mats["ledge"] = Mats.surface(place.ledge, lt)
	mats["ring"] = Mats.surface(place.ledge, lt.lerp(Color(place.band), 0.35) if not voodoo else Color("a89c88"))
	mats["prop"] = Mats.prop(Color.WHITE)
	mats["decor"] = Mats.prop(tint, 1.9 if m.moon > 0.0 or m.stars > 0.4 else 1.5)
	mats["spike"] = Color("6fe0ff") if not voodoo else Color("ff1828")
	if place.wall in ["ice", "crystal", "station"] and not voodoo:   # blue spikes would hide there
		mats["spike"] = Color("ff5aa0")
	mats["slime"] = Color("49ff6a") if not voodoo else Color("9aff2a")
	if kinds.has(Climb.CRUMBLE):
		mats["crumble"] = Mats.surface("plank", Color("d89a62") if not voodoo else Color("c0a488"))
	if kinds.has(Climb.MOVING):
		mats["moving"] = Mats.surface("tread", Color(1.7, 1.35, 0.3) if not voodoo else Color("9a88a0"))
	if kinds.has(Climb.LIFT):
		mats["lift"] = Mats.surface("tread", Color("ff8a6a") if not voodoo else Color("8a3a34"))
	if kinds.has(Climb.ICE):
		mats["ice"] = Mats.surface("ice", Color("dff8ff") if not voodoo else Color("9ab0c0"))
	belts.clear()
	if kinds.has(Climb.BELT):
		mats["belt_l"] = Mats.surface("belt")
		mats["belt_r"] = Mats.surface("belt")
		belts = [[mats["belt_l"], -1.0], [mats["belt_r"], 1.0]]
	mats["goal"] = Mats.surface("tile", Color("ffd860"))
	mats["coin"] = Mats.prop(Color.WHITE, 0.7, 0.3)

func set_ball_colors(a: Color, b: Color, pattern: String = "band") -> void:
	ball_a = a
	ball_b = b
	ball_pat = maxi(0, PATTERNS.find(pattern))
	_apply_ball_mats()

## The Shop's trail: "" none, or ribbon / sparkle / fire / rainbow / smoke / stars / bubbles / comet.
func set_trail(id: String, col: Color) -> void:
	trail_id = id
	trail_col = col
	trail_pts.clear()
	trail_keep = {"ribbon": 14, "rainbow": 18, "comet": 30, "fire": 8}.get(id, 0)
	var f := trail_fx
	f.emitting = id in ["sparkle", "fire", "smoke", "stars", "bubbles", "comet"] and not voodoo
	f.gravity = Vector3.ZERO
	f.direction = Vector3(0, 1, 0)
	f.spread = 180.0
	f.amount = 40
	f.lifetime = 0.7
	f.initial_velocity_min = 0.1
	f.initial_velocity_max = 0.6
	f.scale_amount_min = 0.6
	f.scale_amount_max = 1.2
	f.color_initial_ramp = null
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	match id:
		"sparkle":
			f.amount = 50
			f.scale_amount_min = 0.3
			f.scale_amount_max = 0.8
			ramp.colors = PackedColorArray([Color(2.0, 2.0, 2.0, 1.0), Color(col.r, col.g, col.b, 0.0)])
		"fire":
			f.amount = 60
			f.lifetime = 0.5
			f.gravity = Vector3(0, 2.5, 0)
			f.scale_amount_min = 1.0
			f.scale_amount_max = 2.0
			ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			ramp.colors = PackedColorArray([Color(1.0, 0.95, 0.4, 1.0), Color(1.0, 0.4, 0.05, 0.9), Color(0.5, 0.0, 0.0, 0.0)])
		"smoke":
			f.amount = 30
			f.lifetime = 1.2
			f.gravity = Vector3(0, 0.8, 0)
			f.scale_amount_min = 1.5
			f.scale_amount_max = 3.0
			ramp.colors = PackedColorArray([Color(0.85, 0.85, 0.9, 0.55), Color(0.5, 0.5, 0.55, 0.0)])
		"stars":
			f.amount = 36
			f.lifetime = 1.0
			f.gravity = Vector3(0, -1.0, 0)
			ramp.colors = PackedColorArray([Color(1.8, 1.5, 0.6, 1.0), Color(1.0, 0.6, 0.1, 0.0)])
		"bubbles":
			f.amount = 24
			f.lifetime = 1.4
			f.gravity = Vector3(0, 1.2, 0)
			f.scale_amount_min = 0.8
			f.scale_amount_max = 1.8
			ramp.colors = PackedColorArray([Color(0.7, 0.95, 1.0, 0.7), Color(0.7, 0.95, 1.0, 0.0)])
		"comet":
			f.amount = 40
			f.lifetime = 0.4
			f.initial_velocity_min = 0.5
			f.initial_velocity_max = 1.5
			f.scale_amount_min = 0.3
			f.scale_amount_max = 0.7
			ramp.colors = PackedColorArray([Color(col.r * 1.6, col.g * 1.6, col.b * 1.6, 1.0), Color(col.r, col.g, col.b, 0.0)])
		_:
			ramp.colors = PackedColorArray([Color(col, 1.0), Color(col, 0.0)])
	f.color_ramp = ramp
	if f.emitting:
		f.restart()

func _build_trail() -> void:
	trail_mesh = ImmediateMesh.new()
	trail_mi = MeshInstance3D.new()
	trail_mi.mesh = trail_mesh
	trail_mi.top_level = true
	trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail_mi.material_override = tm
	add_child(trail_mi)
	trail_fx = CPUParticles3D.new()
	trail_fx.local_coords = false
	trail_fx.emitting = false
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.vertex_color_use_as_albedo = true
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.albedo_texture = _soft_dot()
	q.material = qm
	trail_fx.mesh = q
	ball.add_child(trail_fx)

## The ribbon: the ball's last positions as a strip facing the camera, fading out.
func _draw_trail(bp: Vector3) -> void:
	trail_mesh.clear_surfaces()
	if trail_keep <= 0 or voodoo:
		return
	if not trail_pts.is_empty() and (trail_pts[0] as Vector3).distance_to(bp) > 2.5:
		trail_pts.clear()   # a respawn jump: start the ribbon again
	if trail_pts.is_empty() or (trail_pts[0] as Vector3).distance_to(bp) > 0.04:
		trail_pts.push_front(bp)
	while trail_pts.size() > trail_keep:
		trail_pts.pop_back()
	var n := trail_pts.size()
	if n < 3:
		return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var cpos := cam.global_position
	for i in n:
		var p: Vector3 = trail_pts[i]
		var nxt: Vector3 = trail_pts[mini(i + 1, n - 1)]
		var prv: Vector3 = trail_pts[maxi(i - 1, 0)]
		var dir := prv - nxt
		if dir.length() < 0.001:
			dir = Vector3.UP
		var side := dir.cross(cpos - p).normalized()
		var k := 1.0 - float(i) / float(n - 1)
		var w := Climb.BALL_R * (0.8 * k + 0.05) * (1.4 if trail_id == "comet" else 1.0)
		var c := trail_col
		if trail_id == "rainbow":
			c = Color.from_hsv(fmod(float(i) / float(n) + engine.clock * 0.3, 1.0), 0.8, 1.0)
		elif trail_id == "fire":
			c = Color(1.0, 0.6, 0.15).lerp(Color(1.0, 0.15, 0.05), 1.0 - k)
		c.a = k * k * 0.8
		trail_mesh.surface_set_color(c)
		trail_mesh.surface_add_vertex(p + side * w)
		trail_mesh.surface_set_color(c)
		trail_mesh.surface_add_vertex(p - side * w)
	trail_mesh.surface_end()

## A soft round spot (shadow blob, particle dots).
static func _soft_dot() -> Texture2D:
	if _tex_cache.has("dot"):
		return _tex_cache["dot"]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_tex_cache["dot"] = t
	return t

func _apply_ball_mats() -> void:
	if voodoo:
		ball_body.material_override = _mat(Color("efe6d0"), 0.6, Color("ffffff") * 0.08)
	else:
		# ball_body.material_override = _mat(ball_a, 0.35, ball_a * 0.12)
		# ball_band.material_override = _mat(ball_b, 0.4)
		# Patterned, shiny balls with a rim glow (owner 2026-12-12: "make the balls look better").
		ball_mat.set_shader_parameter("col_a", ball_a)
		ball_mat.set_shader_parameter("col_b", ball_b)
		ball_mat.set_shader_parameter("pattern", ball_pat)
		ball_body.material_override = ball_mat
		planet_ring.material_override = _mat(ball_b.lightened(0.2), 0.5, ball_b * 0.2)
	ball_band.visible = false
	planet_ring.visible = not voodoo and PATTERNS[ball_pat] == "planet"

## The wall, what hangs on it, and this level's ledges, coins and flag.
func rebuild() -> void:
	var t0 := Time.get_ticks_msec()
	if level_root:
		level_root.queue_free()
	level_root = Node3D.new()
	add_child(level_root)
	for a in [ledge_nodes, coin_nodes, saw_nodes, cloud_nodes, band_nodes, gear_nodes, drop_nodes]:
		a.clear()
	beacon = null
	_grown = false
	var place: Dictionary = engine.place
	var path = engine.path
	var night: bool = Places.night(engine.level)
	var m: Dictionary = Scenery.mood(place, night, voodoo)
	env.ambient_light_color = m.ambient
	light.light_color = m.sun
	light.light_energy = m.sun_k
	scenery.show_place(place, night, voodoo, path.closed)
	_level_mats(place, m)
	var top: float = engine.goal_y + 4.6
	_wall(place, path, top)
	ledge_nodes.resize(engine.ledges.size())   # built when the ball comes near (_grow)
	_same.clear()
	for sw in engine.saws:
		_saw(sw)
	for d in engine.drops:
		_drop(d, str(place.drop[0]))
	build_ms = Time.get_ticks_msec() - t0
	_sync(0.0, true)

func _add(mesh: Mesh, to: Node3D, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi

## The wall in one piece, or one piece per turning floor; then its trims, its top and the things on it.
func _wall(place: Dictionary, path, top: float) -> void:
	var tm: float = Mats.metres(place.wall)
	var deep := -30.0 if place.ground in ["none", "clouds"] else -1.5
	if place.shape == "well":
		top = engine.goal_y + 7.0
	var parts: Array = []            # [y0, y1, node]
	if engine.bands.is_empty():
		parts.append([deep, top, level_root])
	else:
		parts.append([deep, -0.3, level_root])
		for b in engine.bands:
			var n := Node3D.new()
			level_root.add_child(n)
			band_nodes.append([n, b])
			parts.append([float(b.y0) - 0.3, minf(float(b.y1), top), n])
	var trim_col := Color(place.band)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 * engine.level + 5
	var trim := Geo.mesh([[Build.moulding(path, [[-0.70, 0.17], [-0.60, 0.15], [-0.56, 0.07], [-0.56, -0.07], [-0.62, -0.13], [-0.70, -0.16]], trim_col), mats["decor"]]])
	for q in parts:
		if q[1] - q[0] < 0.1:
			continue
		var w: Array = Build.wall(path, q[0], q[1], tm)
		_add(Geo.mesh([[w[0], mats["wall"]]]), q[2])
		if not place.wall in ["canyon", "bark", "crystal", "ice"]:   # nature has no mouldings
			var y: float = ceilf(maxf(q[0], 0.0) / 4.8) * 4.8 + 2.4
			while y < q[1] - 0.5:
				_add(trim, q[2], false).position.y = y
				y += 4.8
		_things(place, path, maxf(q[0], 0.2), q[1] - 0.6, q[2], rng)
	var last: Node3D = parts[-1][2]
	_crown(place, path, top, last)

## The top of the wall: a cornice, battlements where it is a castle, and a roof of its own for some places.
func _crown(place: Dictionary, path, y: float, to: Node3D) -> void:
	var g = Geo.new()
	var band := Color(place.band)
	Build.moulding(path, [[-0.75, y + 0.30], [-0.38, y + 0.30], [-0.34, y + 0.12], [-0.46, y - 0.10], [-0.62, y - 0.38], [-0.70, y - 0.45]], band.lightened(0.12), g)
	if place.shape == "well":
		Build.moulding(path, [[-3.4, y + 0.32], [-0.75, y + 0.30]], Color("6aa850") if not voodoo else Color("3a2024"), g)
	else:
		Build.lid(path, y + 0.28, band.darkened(0.25), g)
	if place.wall in ["castle", "moss", "basalt", "temple", "candy", "gold", "marble"]:
		var n := int((path.length + path.ext_len * 2.0) / 1.25)
		for k in n:
			var s: float = -path.ext_len + (k + 0.5) * (path.length + path.ext_len * 2.0) / n
			var f: Transform3D = path.frame(s)
			g.box(path.at(s, -0.72, y + 0.62), Vector3(0.42, 0.72, 0.68), band.lightened(0.08), f.basis)
			g.box(path.at(s, -0.72, y + 1.02), Vector3(0.52, 0.12, 0.80), band.lightened(0.25), f.basis)
	var c := Vector3(0, y, 0)
	match str(place.name):
		"Twilight Keep", "Clockwork Tower", "Candy Castle", "Emerald Spire":
			var roof: Color = {"Twilight Keep": Color("4a50b8"), "Clockwork Tower": Color("a85a30"), "Candy Castle": Color("ff5aa8"), "Emerald Spire": Color("3a8a5a")}[place.name]
			if voodoo:
				roof = Color("2a1418")
			g.tube(c + Vector3(0, 0.3, 0), c + Vector3(0, 2.4, 0), 2.1, 2.1, band.lightened(0.05), 20, false)
			g.tube(c + Vector3(0, 2.4, 0), c + Vector3(0, 6.6, 0), 2.6, 0.05, roof, 20, true, true, roof.lightened(0.25))
			g.ball(c + Vector3(0, 6.7, 0), Vector3.ONE * 0.26, Color("ffd860"), 8, 6)
			for k in 6:
				var a := TAU * k / 6.0
				g.box(c + Vector3(cos(a) * 2.1, 1.35, sin(a) * 2.1), Vector3(0.1, 1.1, 0.5), Geo.glow(Color(place.win), 0.8), Basis(Vector3.UP, -a))
		"Storm Lighthouse":
			g.tube(c + Vector3(0, 0.3, 0), c + Vector3(0, 0.7, 0), 2.2, 2.2, Color("e8eef4"), 18, false)
			g.ball(c + Vector3(0, 1.7, 0), Vector3(0.7, 0.9, 0.7), Geo.glow(Color("fff0a8"), 1.0), 12, 8)
			for k in 8:
				var a := TAU * k / 8.0
				g.tube(c + Vector3(cos(a) * 1.7, 0.7, sin(a) * 1.7), c + Vector3(cos(a) * 1.7, 2.9, sin(a) * 1.7), 0.07, 0.07, Color("3c4654"), 5, false)
			g.tube(c + Vector3(0, 2.9, 0), c + Vector3(0, 4.3, 0), 2.1, 0.1, Color("d83a3a"), 18)
			beacon = Node3D.new()
			beacon.position = c + Vector3(0, 1.7, 0)
			to.add_child(beacon)
			for sg in [0.0, PI]:
				var b := _add(_beam_mesh(0.35, 3.2, 26.0), beacon, false)
				b.material_override = _beam_mat(Color("fff0b0"), 0.30)
				b.rotation = Vector3(0, sg, PI / 2.0)
		"Tree of Ages":
			for k in 16:
				var a := TAU * k / 16.0 * 2.4
				var r := 1.0 + 3.2 * float(k % 4) / 3.0
				g.ball(c + Vector3(cos(a) * r, 1.6 + 1.5 * float(k % 3), sin(a) * r), Vector3(2.3, 1.7, 2.3), Color("5aa840") if not voodoo else Color("40242a"), 9, 6, 0.14, k, Color("2f6a34") if not voodoo else Color("1c1014"))
		"Star Station", "Glass Heights", "Building Site":
			for q in [[1.2, 5.5], [-1.1, 3.6]]:
				g.tube(c + Vector3(q[0], 0.3, 0.4), c + Vector3(q[0], q[1], 0.4), 0.07, 0.04, Color("c8d0dc"), 6)
				g.ball(c + Vector3(q[0], q[1], 0.4), Vector3.ONE * 0.13, Geo.glow(Color("ff3a3a"), 1.0), 7, 5)
	_add(Geo.mesh([[g, mats["decor"]]]), to)

## Things on the wall between y0 and y1, wherever no ledge is in the way. Each kind is one mesh drawn many times.
func _things(place: Dictionary, path, y0: float, y1: float, to: Node3D, rng: RandomNumberGenerator) -> void:
	if y1 - y0 < 1.5:
		return
	var busy: Array = []             # [s, half, low, high] of every ledge near this piece
	for l in engine.ledges:
		if l.y > y0 - 4.0 and l.y < y1 + 4.0:
			var hf: float = l.w * 0.5 + (l.amp * 1.4 if l.kind == Climb.MOVING else 0.0)
			var up: float = l.amp if l.kind == Climb.LIFT else 0.0
			busy.append([l.base_s, hf, l.y - 0.85 - up, l.y + (0.75 if l.kind != Climb.LIFT else 1.0) + up, l.w >= path.length])
	var spots := {}                  # kind-variant-chunk -> transforms
	var want := int((y1 - y0) * path.length / 6.5)
	for i in want:
		var kind: String = place.decor[rng.randi() % place.decor.size()]
		var hw: float = Decor.SIZE[kind][0]
		var hh: float = Decor.SIZE[kind][1]
		for tries in 5:
			var s := rng.randf_range(0.0, path.length) if path.closed else rng.randf_range(hw - path.ext_len * 0.7, path.length - hw + path.ext_len * 0.7)
			var y := rng.randf_range(y0 + hh, maxf(y0 + hh, y1 - hh))
			if hw > 0.3 and not path.uniform(s - hw, s + hw) and s > hw and s < path.length - hw:
				continue
			var ok := true
			for b in busy:
				if y + hh > b[2] and y - hh < b[3] and (b[4] or absf(path.diff(s, b[0])) < hw + b[1] + 0.05):
					ok = false
					break
			if not ok:
				continue
			busy.append([s, hw, y - hh, y + hh, false])
			var t: Transform3D = path.frame(s, y).translated_local(Vector3(Build.WALL, 0, 0))
			if kind == "gear":
				var gn := _add(_thing(kind, place, i % 2), to)
				gn.transform = t
				gear_nodes.append([gn, t.basis, (0.9 if i % 2 else -0.9) * (0.7 + 0.5 * rng.randf())])
			else:
				var key := "%s-%d-%d" % [kind, i % 2, int(y / CHUNK)]
				if not spots.has(key):
					spots[key] = [kind, i % 2, []]
				spots[key][2].append(t)
			break
	for k in spots:
		var q: Array = spots[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _thing(q[0], place, q[1])
		mm.instance_count = q[2].size()
		for i in q[2].size():
			mm.set_instance_transform(i, q[2][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		to.add_child(mi)

var _thing_cache := {}
func _thing(kind: String, place: Dictionary, v: int) -> Mesh:
	if _thing_cache.get("place", "") != place.name:
		_thing_cache = {"place": place.name}
	var k := "%s %d" % [kind, v]
	if not _thing_cache.has(k):
		_thing_cache[k] = Geo.mesh([[Decor.build(kind, place, v), null]])
	var m: ArrayMesh = _thing_cache[k]
	m.surface_set_material(0, mats["decor"])
	return m

## Ledges near the ball at once, the others a few at a time, before the ball gets there.
func _grow(near: float, budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while true:
		var pick := -1
		var best := INF
		for i in ledge_nodes.size():
			if ledge_nodes[i] == null:
				var d: float = engine.ledges[i].y - engine.y
				d = d if d >= 0.0 else -d * 1.6   # up first
				if d < best:
					best = d
					pick = i
		if pick < 0:
			_grown = true
			return
		if best > near and Time.get_ticks_usec() - t0 > budget_us:
			return
		_ledge(engine.ledges[pick], pick, engine.place, engine.path)

var _same := {}
var _grown := false
func _ledge(l: Dictionary, i: int, place: Dictionary, path) -> void:
	var n := Node3D.new()
	level_root.add_child(n)
	# Walkways, and spikes of one width on an even wall, are the same mesh again and again.
	var ring: bool = l.w >= path.length
	var key := ""
	if ring or (l.kind == Climb.SPIKE and path.uniform(l.base_s - l.w * 0.5, l.base_s + l.w * 0.5)):
		key = "%d %.2f %.2f %d" % [l.kind, l.w, path.normal(l.base_s).angle_to(path.normal(path.wrap(l.base_s + 0.5))), 0 if ring else i % 2]
	if key == "" or not _same.has(key):
		var made := Geo.mesh(Build.ledge(path, l, place, mats, engine.level * 1000 + i))
		if key == "":
			_add(made, n)
		else:
			_same[key] = made
	if key != "":
		_add(_same[key], n)
	n.transform = path.frame(l.s, l.y)
	ledge_nodes[i] = n
	if l.kind == Climb.CLOUD:
		cloud_nodes.append([n, l])
	if l.kind == Climb.GOAL:
		var half: float = l.w * 0.5
		var cloth := _add(Build.flag_cloth(voodoo), n, false)
		cloth.material_override = _flag_mat()
		cloth.position = Vector3(-0.35, 2.62, half * 0.45)
		var beam := _add(_beam_mesh(1.0, 1.5, 16.0), n, false)
		beam.material_override = _beam_mat(Color("ffe08a") if not voodoo else Color("ff3020"), 0.22)
	if l.coin:
		var holder := Node3D.new()
		level_root.add_child(holder)
		_add(_coin_mesh(), holder)
		coin_nodes.append([holder, l])

var _coin: Mesh
## A thick coin with a raised rim and a star.
func _coin_mesh() -> Mesh:
	if _coin == null:
		var g = Geo.new()
		var gold := Geo.glow(Color("ffc82a"), 0.35)
		g.tube(Vector3(-0.035, 0, 0), Vector3(0.035, 0, 0), 0.24, 0.24, gold, 18)
		g.ring(Vector3.ZERO, Vector3.RIGHT, 0.24, 0.045, Geo.glow(Color("ffe272"), 0.35), 18, 6)
		for sg in [-1.0, 1.0]:
			for k in 5:
				var a := TAU * k / 5.0
				var o := Vector3(0.05 * sg, 0, 0)
				var tip := o + Vector3(0, cos(a), sin(a)) * 0.16
				for d in [-1.0, 1.0]:
					var b := o + Vector3(0, cos(a + d * TAU / 10.0), sin(a + d * TAU / 10.0)) * 0.065
					g.tri(o + Vector3(0.012 * sg, 0, 0), tip, b, Geo.glow(Color("fff0a8"), 0.4), Vector3(sg, 0, 0))
		_coin = Geo.mesh([[g, null]])
	_coin.surface_set_material(0, mats["coin"])
	return _coin

## A saw blade standing on its ledge, facing out from the wall.
func _saw(sw: Dictionary) -> void:
	var holder := Node3D.new()
	level_root.add_child(holder)
	var g = Geo.new()
	var steel := Color("e4e8f0") if not voodoo else Color("c02030")
	var r: float = Climb.SAW_R
	g.tube(Vector3(-0.04, 0, 0), Vector3(0.04, 0, 0), r * 0.86, r * 0.86, steel, 20)
	for k in 14:
		var a := TAU * k / 14.0
		var b := a + TAU / 14.0
		var p0 := Vector3(0, cos(a), sin(a)) * r * 0.84
		var p1 := Vector3(0, cos(b), sin(b)) * r * 0.84
		var tip := Vector3(0, cos(b), sin(b)) * (r + 0.09)
		for x in [-0.035, 0.035]:
			g.tri(p0 + Vector3(x, 0, 0), p1 + Vector3(x, 0, 0), tip, Geo.glow(Color("ff5a4a"), 0.5), Vector3(signf(x), 0, 0))
	for sg in [-1.0, 1.0]:
		g.tube(Vector3(0.04 * sg, 0, 0), Vector3(0.08 * sg, 0, 0), 0.13, 0.10, Color("c83a2a"), 10)
		for k in 4:
			var a := TAU * k / 4.0
			g.tube(Vector3(0.041 * sg, cos(a) * 0.24, sin(a) * 0.24), Vector3(0.045 * sg, cos(a) * 0.24, sin(a) * 0.24), 0.045, 0.045, Color("5a606c"), 7)
	var spinner := _add(Geo.mesh([[g, Mats.prop(Color.WHITE, 1.2, 0.3)]]), holder)
	saw_nodes.append([holder, spinner, sw])

## Something that falls, and the dark spot where it will land.
func _drop(d: Dictionary, kind: String) -> void:
	var n := _add(Geo.mesh([[Build.faller(kind), mats["prop"]]]), level_root)
	var spot := _add(shadow_blob.mesh, level_root, false)
	var m: StandardMaterial3D = shadow_blob.material_override.duplicate()
	m.albedo_color = Color(0.5, 0.0, 0.0, 0.7)
	spot.material_override = m
	drop_nodes.append([n, spot, d])

## A shaft of light (the flag, the lighthouse): a cone that fades out along its length.
func _beam_mesh(r0: float, r1: float, len_: float) -> Mesh:
	var g = Geo.new()
	g.tube(Vector3.ZERO, Vector3(0, len_, 0), r0, r1, Color.WHITE, 16, false)
	return Geo.mesh([[g, null]])

func _beam_mat(c: Color, k: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Mats.shader("""
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color;
uniform float k;
uniform float len;
varying float h;
void vertex() { h = VERTEX.y / len; }
void fragment() {
	float f = abs(dot(NORMAL, VIEW));
	ALBEDO = col * k * pow(1.0 - clamp(h, 0.0, 1.0), 1.5) * f * f;
}
""")
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("k", k)
	m.set_shader_parameter("len", 16.0 if k < 0.25 else 26.0)
	return m

func _flag_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Mats.shader("""
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float far = clamp(-VERTEX.z / 1.36, 0.0, 1.0);
	VERTEX.x += sin(VERTEX.z * 4.5 + TIME * 5.0 + VERTEX.y) * 0.16 * far;
	VERTEX.y += sin(VERTEX.z * 3.0 + TIME * 4.0) * 0.05 * far;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.25;
	ROUGHNESS = 0.8;
}
""")
	return m

## White streaks in a gust.
func _build_wind() -> void:
	wind_fx = CPUParticles3D.new()
	wind_fx.local_coords = false
	wind_fx.emitting = false
	wind_fx.amount = 46
	wind_fx.lifetime = 0.8
	wind_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind_fx.emission_box_extents = Vector3(5, 7, 5)
	wind_fx.spread = 3.0
	wind_fx.gravity = Vector3.ZERO
	wind_fx.initial_velocity_min = 13.0
	wind_fx.initial_velocity_max = 20.0
	wind_fx.particle_flag_align_y = true
	wind_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := BoxMesh.new()
	q.size = Vector3(0.025, 1.3, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.45)
	q.material = m
	wind_fx.mesh = q
	add_child(wind_fx)

## The soft shadow on the ledge right under the ball: smaller and fainter the higher it is.
func _place_shadow() -> void:
	var best := -INF
	for l in engine.ledges:
		if l.gone or not engine.solid(l):
			continue
		var top: float = l.y
		if top <= engine.y - Climb.BALL_R + 0.02 and top > best and absf(engine.wrap_d(engine.s, l.s)) <= float(l.w) * 0.5:
			best = top
	shadow_blob.visible = best > -INF and engine.y - best < 8.0
	if not shadow_blob.visible:
		return
	var hgt: float = engine.y - Climb.BALL_R - best
	var k := clampf(1.0 - hgt / 8.0, 0.2, 1.0)
	shadow_blob.position = engine.path.at(engine.s, 0.0, best + 0.02)
	shadow_blob.scale = Vector3.ONE * Climb.BALL_R * 2.4 * (0.6 + 0.4 * k)
	(shadow_blob.material_override as StandardMaterial3D).albedo_color = Color(0, 0, 0, 0.6 * k)

## How much the picture costs: 0 = everything, 1 = no edge smoothing, 85 % sharpness, 2 = 70 %, 3 = 60 % and no
## shadows. Starts lower on chips known to be small, steps down while play is slow, and keeps what it found.
static var _quality := -1
var auto_quality := true               # the picture tools switch it off
var _slow_t := 0.0
var _slow_n := 0

func _set_quality(q: int) -> void:
	_quality = clampi(q, 0, 3)
	var vp := get_viewport() as SubViewport
	if vp:
		if _quality > 0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.scaling_3d_scale = [1.0, 0.85, 0.7, 0.6][_quality]
	light.shadow_enabled = _quality < 3
	light.shadow_blur = 1.5 if _quality == 0 else 0.8

func _watch_speed(dt: float) -> void:
	if not auto_quality:
		return
	if _quality < 0:
		var gpu := RenderingServer.get_video_adapter_name()
		_set_quality(2 if "UHD Graphics" in gpu else (1 if ("Adreno" in gpu and gpu.to_int() < 700) or "Mali-G5" in gpu else 0))
	if dt <= 0.0 or engine.clock < 1.0 or _quality >= 3:   # the first second still builds things
		_slow_t = 0.0
		_slow_n = 0
		return
	_slow_t += dt
	_slow_n += 1
	if _slow_t > 1.2 and _slow_n >= 6:
		if _slow_t / _slow_n > 0.030:   # under 33 pictures a second
			_set_quality(_quality + 1)
		_slow_t = 0.0
		_slow_n = 0

func bump() -> void:
	squash = 0.18

func _process(delta: float) -> void:
	if engine and level_root:
		_sync(delta, false)

func _sync(delta: float, snap: bool) -> void:
	var path = engine.path
	squash = maxf(0.0, squash - delta)
	_watch_speed(delta)
	if not _grown:
		_grow(13.0, 0 if snap else 3000)
	for i in ledge_nodes.size():
		var l: Dictionary = engine.ledges[i]
		var n: Node3D = ledge_nodes[i]
		if n == null:
			continue
		n.visible = not l.gone and absf(float(l.y) - engine.y) < SEE
		if not n.visible:
			continue
		var shake := Vector3.ZERO
		if l.t >= 0.0:
			shake = Vector3(sin(engine.clock * 60.0) * 0.04, -float(l.t) * 0.3, 0)
		if l.band >= 0 or l.amp > 0.0 or l.t >= 0.0 or l.kind == Climb.CRUMBLE:
			n.transform = path.frame(l.s, l.y).translated_local(shake)
	for bn in band_nodes:   # a floor turns: the same turn its ledges make
		bn[0].transform = path.frame(bn[1].off) * path.frame(0.0).affine_inverse()
	for gn in gear_nodes:
		var gr: MeshInstance3D = gn[0]
		gr.visible = absf(gr.position.y - engine.y) < 16.0
		if gr.visible:
			gr.basis = (gn[1] as Basis) * Basis(Vector3.RIGHT, engine.clock * gn[2])
	for sn in saw_nodes:
		var sw: Dictionary = sn[2]
		var holder: Node3D = sn[0]
		holder.transform = path.frame(sw.s, sw.y)
		holder.visible = absf(float(sw.y) - engine.y) < SEE
		(sn[1] as Node3D).rotation.x = engine.clock * 9.0
	for dn in drop_nodes:
		var d: Dictionary = dn[2]
		var t := fposmod(engine.clock + float(d.ph), float(d.period))
		var body: Node3D = dn[0]
		var spot: Node3D = dn[1]
		body.visible = d.on and absf(float(d.y) - engine.y) < SEE
		spot.visible = body.visible
		if not body.visible:
			continue
		var warn := t < Climb.DROP_WARN
		body.position = path.at(d.s, sin(engine.clock * 55.0) * 0.05 if warn else 0.0, d.y)
		body.rotation = Vector3.ZERO if warn or engine.place.drop[0] == "icicle" else Vector3(t * 3.0, t, t * 2.0)
		var ly: float = engine.ledges[d.li].y
		spot.position = path.at(d.s, 0.0, ly + 0.018)
		spot.scale = Vector3.ONE * lerpf(1.3, 0.75, clampf((float(d.y) - ly) / 6.0, 0.0, 1.0))
	# Clouds: solid, then blink, then gone for a moment.
	for cl in cloud_nodes:
		var l: Dictionary = cl[1]
		var ph := fposmod(engine.clock + float(l.ph), Climb.CLOUD_CYCLE)
		var p: Node3D = cl[0]
		if ph >= Climb.CLOUD_SOLID:
			p.visible = false
		elif ph > Climb.CLOUD_SOLID - 0.6:
			p.visible = p.visible and fmod(engine.clock, 0.2) < 0.12
	for cn in coin_nodes:
		var holder: Node3D = cn[0]
		var l: Dictionary = cn[1]
		holder.visible = not l.got and absf(float(l.y) - engine.y) < SEE
		if holder.visible:
			holder.position = path.at(l.s, 0.0, float(l.y) + 0.7 + sin(engine.clock * 2.0 + float(l.base_s)) * 0.05)
			holder.rotation.y = engine.clock * 3.0
	for b in belts:
		b[0].set_shader_parameter("scroll", fposmod(-engine.clock * Climb.BELT_V * b[1] / 1.6, 1.0))
	var bp: Vector3 = path.at(engine.s, 0.0, engine.y)
	ball.position = bp
	# Face outward; roll around the tangent.
	var out: Vector2 = path.normal(engine.s)
	ball.rotation = Vector3(0, -out.angle() + PI / 2.0, 0)
	ball_body.rotation = Vector3(0, 0, 0) if voodoo else Vector3(0, 0, engine.rolled / Climb.BALL_R)  # was -rolled: rolled backwards (owner 2026-12-04)
	if voodoo:
		ball_body.rotation.y = clampf(-engine.vs * 0.15, -0.7, 0.7)
	var q := squash / 0.18
	ball_body.scale = Vector3(1.0 + q * 0.25, 1.0 - q * 0.3, 1.0 + q * 0.25)
	ball.visible = engine.hurt_t <= 0.0 or fmod(engine.clock, 0.16) < 0.1
	ball_mat.set_shader_parameter("time", engine.clock)
	# Camera: in front of the wall, going along (and round corners softly) with the ball, a little above it.
	if snap:
		cam_s = engine.s
		cam_y = engine.y
	else:
		cam_s = path.wrap(cam_s + engine.wrap_d(engine.s, cam_s) * minf(1.0, delta * 4.0))
		cam_y = lerpf(cam_y, engine.y, minf(1.0, delta * 4.0))
	var want: Vector2 = path.soft_normal(cam_s)
	cam_n = want if snap else cam_n.slerp(want, minf(1.0, delta * 6.0)).normalized()
	var at: Vector2 = path.pos(cam_s)
	var eye: Vector2 = at + cam_n * path.cam_d
	var look: Vector2 = at - cam_n * 2.5
	cam.look_at_from_position(Vector3(eye.x, cam_y + 5.0 * path.cam_d / 12.5, eye.y), Vector3(look.x, cam_y + 0.9, look.y), Vector3.UP)
	# The sun stays over the player's shoulder: every side of a tower gets light and shadows.
	var sun := cam_n.rotated(0.75)
	light.look_at_from_position(Vector3.ZERO, -Vector3(sun.x, 1.05, sun.y), Vector3.UP)
	scenery.follow(bp, engine.clock)
	if beacon:
		beacon.rotation.y = engine.clock * 0.9
	var blow: bool = absf(engine.gust) > 0.3
	if wind_fx.emitting != blow:
		wind_fx.emitting = blow
	if blow:
		wind_fx.direction = Vector3(-out.y, 0, out.x) * signf(engine.gust)
		wind_fx.position = bp + Vector3(out.x, 0, out.y) * 2.5 - wind_fx.direction * 5.0
	_draw_trail(bp)
	_place_shadow()

# Kept lines from the round-tower version (2026-12-02 to 2026-12-28):
# const THICK := 0.38
# var cm := CylinderMesh.new() ... (a plain cylinder; now a brick wall with its own UVs)
# mi.material_override = mats[int(l.kind)] if l.kind != Climb.NORMAL or l.w < Climb.CIRC else mats["band"]

extends Node3D

## Ball Climb Reloaded: the castle tower, its ledges, coins, the flag, the ball and the
## camera (owner's picture, 2026-12-02: a stone tower in a starry purple sky, glowing
## crystal spikes, green slime pads, wooden planks, a golden flag at the top).
## Reads a bouncy_ball_climb.gd engine each frame; builds meshes once per level.
## Skull mode: a black tower under a red moon, bone ledges, blood spikes, a skull ball.

const Climb = preload("res://scripts/games/bouncy_ball/bouncy_ball_climb.gd")
const R_TOWER := 3.0
const R_IN := 2.95
const R_OUT := 4.5
# const THICK := 0.38
## Ledges are chunky stone now (owner 2026-12-12: "not just a flat plane with no depth"):
## thicker, with a raised lip on the outer edge, a chamfer under it and corbels into the wall.
const THICK := 0.55
const LIP_H := 0.07
const LIP_W := 0.16
const CHAMFER := 0.22
## Face shading baked into vertex colours, so the depth reads under any light.
const SHADE_TOP := 0.95
const SHADE_LIP := 1.0
const SHADE_SIDE := 0.68
const SHADE_CHAMFER := 0.5
const SHADE_UNDER := 0.36
const SHADE_END := 0.6
const SHADE_CORBEL := 0.45
const TILE := 1.1                    # metres per repeat of the ledge tile picture
const BRICK_W := 1.6                 # metres per repeat of the wall brick picture (2 bricks)
const BRICK_H := 1.4                 # (4 courses)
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
var sky_mat: ProceduralSkyMaterial
var cam_a := 0.0
var cam_y := 0.0
var voodoo := false
var squash := 0.0
var ball_a := Color("ff3b3b")
var ball_b := Color("ffffff")
var mats := {}
var saw_nodes: Array = []            # [holder, spinner, saw dict]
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

## One look per world of 10 levels (Classic skin; Skull keeps its black tower).
const THEMES := [
	{"name": "Twilight Keep", "sky": ["120a35", "6a3fb0"], "tower": "5c5e9e", "band": "3a3c78", "ledge": "6f86d8", "edge": "9fb8ff", "win": "38e0ff"},
	{"name": "Emerald Spire", "sky": ["06261a", "2f9a6a"], "tower": "4f7a5a", "band": "2f4f38", "ledge": "7fd08a", "edge": "c8ffb0", "win": "b0ff6a"},
	{"name": "Ember Fort", "sky": ["2a0806", "c0441a"], "tower": "7a4a3a", "band": "4a2a20", "ledge": "e08a4a", "edge": "ffd0a0", "win": "ffb020"},
	{"name": "Frost Tower", "sky": ["0a1a3a", "7ac8ff"], "tower": "a8c0dc", "band": "6a88b0", "ledge": "dff4ff", "edge": "ffffff", "win": "6af0ff"},
	{"name": "Desert Minaret", "sky": ["3a1a06", "f0a040"], "tower": "c8a06a", "band": "8a6a3a", "ledge": "f0d090", "edge": "fff0c0", "win": "ff7a20"},
	{"name": "Storm Peak", "sky": ["101418", "5a6a7a"], "tower": "5a6068", "band": "33383e", "ledge": "9aa8b8", "edge": "e0e8f0", "win": "f0f060"},
	{"name": "Candy Castle", "sky": ["3a0a30", "ff8ac8"], "tower": "e08ab8", "band": "a8508a", "ledge": "ffc0e0", "edge": "ffffff", "win": "8af0ff"},
	{"name": "Clockwork Tower", "sky": ["14100a", "8a6a2a"], "tower": "6a5a40", "band": "3a3020", "ledge": "c8a050", "edge": "ffe08a", "win": "ffcc40"},
	{"name": "Crystal Cave", "sky": ["080a2a", "3a4ac8"], "tower": "3a3a7a", "band": "22224a", "ledge": "8a9aff", "edge": "d0d8ff", "win": "ff6aff"},
	{"name": "Golden Summit", "sky": ["2a1406", "ffcc66"], "tower": "b89050", "band": "7a5a2a", "ledge": "ffe08a", "edge": "fff8d8", "win": "ffffff"},
]

static func theme_of(lv: int) -> Dictionary:
	return THEMES[Climb.world_of(lv) % THEMES.size()]

func setup(e) -> void:
	engine = e
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.7
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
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
	_add_scenery()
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
	sky_mat.sky_top_color = Color("120a35") if not on else Color("050003")
	sky_mat.sky_horizon_color = Color("6a3fb0") if not on else Color("4a0812")
	sky_mat.ground_horizon_color = Color("5a3a9a") if not on else Color("2a0408")
	sky_mat.ground_bottom_color = Color("1a1040") if not on else Color("050003")
	env.fog_light_color = Color("4a3080") if not on else Color("200208")
	env.ambient_light_color = Color("b8a8ff") if not on else Color("ff6a6a")
	mats["tower"] = _mat(Color("5c5e9e") if not on else Color("1c1820"), 0.9)
	mats["band"] = _mat(Color("3a3c78") if not on else Color("0c0a10"), 0.9)
	mats["window"] = _mat(Color("1a1440"), 0.6, Color("38e0ff") * 0.5) if not on else _mat(Color("100004"), 0.6, Color("ff3020") * 1.2)
	mats["wood"] = _mat(Color("6a4a8a"), 0.8) if not on else _mat(Color("3a3530"), 0.9)
	mats[Climb.NORMAL] = _mat(Color("6f86d8") if not on else Color("d8cfb8"), 0.8)
	mats["edge"] = _mat(Color("9fb8ff") if not on else Color("f0e8d0"), 0.7)
	mats[Climb.SPIKE] = _mat(Color("8fe8ff"), 0.2, Color("5fd8ff") * 1.6) if not on else _mat(Color("8a0010"), 0.3, Color("ff1020") * 1.8)
	mats[Climb.CRUMBLE] = _mat(Color("9a6a40"), 0.9) if not on else _mat(Color("4a3a2a"), 0.95)
	mats[Climb.MOVING] = _mat(Color("ffcc33"), 0.5, Color("ff9a00") * 0.3) if not on else _mat(Color("6a5a70"), 0.5)
	mats[Climb.BOUNCE] = _mat(Color("49ff6a"), 0.3, Color("2aff50") * 1.4) if not on else _mat(Color("9aff2a"), 0.3, Color("6aff00") * 1.4)
	mats[Climb.GOAL] = _mat(Color("ffd23d"), 0.35, Color("ffb43c") * 0.6)
	mats["coin"] = _mat(Color("ffd23d"), 0.3, Color("ffb000") * 0.9)
	mats["flag"] = _mat(Color("ff3b6b"), 0.6, Color("ff3b6b") * 0.4) if not on else _mat(Color("101010"), 0.6)
	mats["star"] = _mat(Color.WHITE, 1.0, Color("ffffff") * 3.0) if not on else _mat(Color.WHITE, 1.0, Color("ff8080") * 2.0)
	mats["cloud"] = _mat(Color("8a7ad8"), 1.0, Color("5a4aa8") * 0.3) if not on else _mat(Color("2a0a10"), 1.0)
	mats["moon"] = _mat(Color("ff3020"), 1.0, Color("ff2010") * 2.5)
	skull_eyes.visible = on
	ball_band.visible = not on
	mats[Climb.ICE] = _mat(Color("c8f4ff"), 0.05, Color("8ae8ff") * 0.35) if not on else _mat(Color("9ab0c0"), 0.05)
	mats[Climb.CLOUD] = _mat(Color("ffffff"), 1.0, Color("ffffff") * 0.25) if not on else _mat(Color("6a5060"), 1.0)
	mats["saw"] = _mat(Color("d8dce4"), 0.2, Color("ffffff") * 0.1) if not on else _mat(Color("b01020"), 0.3, Color("ff1020") * 0.8)
	_stone_mats()
	_apply_ball_mats()
	if trail_fx:
		set_trail(trail_id, trail_col)
	if engine:
		rebuild()
	else:
		_apply_scenery()

## The world's colours over the Classic look (Skull keeps its own).
func _apply_theme() -> void:
	if voodoo:
		return
	var t: Dictionary = theme_of(int(engine.level))
	var top := Color(t.sky[0])
	var hor := Color(t.sky[1])
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor.darkened(0.15)
	sky_mat.ground_bottom_color = top
	env.fog_light_color = hor.darkened(0.3)
	env.ambient_light_color = hor.lightened(0.5)
	mats["tower"] = _mat(Color(t.tower), 0.9)
	mats["band"] = _mat(Color(t.band), 0.9)
	mats["window"] = _mat(Color(t.band).darkened(0.5), 0.6, Color(t.win) * 0.6)
	mats[Climb.NORMAL] = _mat(Color(t.ledge), 0.8)
	mats["edge"] = _mat(Color(t.edge), 0.7)
	mats["cloud"] = _mat(hor, 1.0, hor * 0.3)
	_stone_mats()

## Ledge and wall materials: baked face shading (vertex colours) and stone pictures.
func _stone_mats() -> void:
	var tiled := [Climb.NORMAL, Climb.GOAL, Climb.CRUMBLE, Climb.MOVING]
	for k in [Climb.NORMAL, Climb.SPIKE, Climb.CRUMBLE, Climb.MOVING, Climb.BOUNCE, Climb.GOAL, Climb.ICE, Climb.CLOUD]:
		_stone_mat(mats[k], k in tiled)
	_stone_mat(mats["band"], true)
	# The ground ring all round the tower: the wall's band colour, flagstones.
	mats["ring"] = (mats["band"] as StandardMaterial3D).duplicate()
	var tw: StandardMaterial3D = mats["tower"]
	tw.albedo_texture = _stone_tex("brick")
	tw.vertex_color_use_as_albedo = false

func _stone_mat(m: StandardMaterial3D, tiled: bool) -> void:
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tiled:
		m.albedo_texture = _stone_tex("tile")

func _apply_scenery() -> void:
	if $Scenery:
		for c in $Scenery.get_children():
			var m: String = c.get_meta("mat", "")
			if m != "" and c is MeshInstance3D:
				c.material_override = mats[m]
			if c.has_meta("skull_only"):
				c.visible = voodoo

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

## Grey pictures the materials tint: wall bricks (2 x 4 courses) and ledge flagstones (2 x 2).
static func _stone_tex(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var brick := kind == "brick"
	var w := 128 if brick else 64
	var h := 128 if brick else 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 if brick else 31
	var cw := 64 if brick else 32
	var ch := 32
	var shade := {}
	for y in h:
		var row := y / ch
		var off := (cw / 2) * (row % 2) if brick else 0
		for x in w:
			var cx := ((x + off) % w) / cw
			var key := row * 16 + cx
			if not shade.has(key):
				shade[key] = rng.randf_range(0.78, 0.98)
			var lx := (x + off) % cw
			var ly := y % ch
			var v: float = shade[key] + rng.randf_range(-0.035, 0.035)
			var mortar := 3 if brick else 2
			if lx < mortar or ly < mortar:
				v = 0.5 + rng.randf_range(-0.03, 0.03)
			elif ly < mortar + 2 or lx < mortar + 2:
				v += 0.07   # lit top / left edge of each stone
			elif ly > ch - 3 or lx > cw - 3:
				v -= 0.09   # shaded bottom / right edge
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache[kind] = t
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

## Stars, purple clouds and floating islands far away (one draw call each kind is plenty).
func _add_scenery() -> void:
	var sc := Node3D.new()
	sc.name = "Scenery"
	add_child(sc)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var star := SphereMesh.new()
	star.radius = 0.12
	star.height = 0.24
	star.radial_segments = 6
	star.rings = 3
	mm.mesh = star
	mm.instance_count = 260
	for i in mm.instance_count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(45.0, 70.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 2.0)), Vector3(cos(a) * r, rng.randf_range(-10.0, 120.0), sin(a) * r)))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	stars.set_meta("mat", "star")
	sc.add_child(stars)
	for i in 14:
		var cl := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = rng.randf_range(3.0, 6.0)
		cm.height = cm.radius
		cl.mesh = cm
		var a2 := rng.randf() * TAU
		cl.position = Vector3(cos(a2) * 32.0, rng.randf_range(-6.0, 60.0), sin(a2) * 32.0)
		cl.scale = Vector3(2.2, 0.6, 1.2)
		cl.set_meta("mat", "cloud")
		sc.add_child(cl)
	for i in 5:
		var isl := MeshInstance3D.new()
		var im := CylinderMesh.new()
		im.top_radius = rng.randf_range(1.5, 3.0)
		im.bottom_radius = 0.2
		im.height = im.top_radius * 1.6
		im.radial_segments = 7
		isl.mesh = im
		var a3 := rng.randf() * TAU
		isl.position = Vector3(cos(a3) * 24.0, rng.randf_range(-2.0, 40.0), sin(a3) * 24.0)
		isl.set_meta("mat", "band")
		sc.add_child(isl)
	var moon := MeshInstance3D.new()
	var mo := SphereMesh.new()
	mo.radius = 5.0
	mo.height = 10.0
	moon.mesh = mo
	moon.position = Vector3(-30, 40, -40)
	moon.set_meta("mat", "moon")
	moon.set_meta("skull_only", true)
	sc.add_child(moon)

## The tower and this level's ledges, coins and flag.
func rebuild() -> void:
	if level_root:
		level_root.queue_free()
	level_root = Node3D.new()
	add_child(level_root)
	ledge_nodes.clear()
	coin_nodes.clear()
	saw_nodes.clear()
	cloud_nodes.clear()
	_apply_theme()
	_apply_scenery()
	var top: float = engine.goal_y + 6.0
	var tower := MeshInstance3D.new()
	# var cm := CylinderMesh.new() ... (a plain cylinder; now a brick wall with its own UVs)
	tower.mesh = _tower_mesh(-30.0, top)
	tower.material_override = mats["tower"]
	level_root.add_child(tower)
	# Stone bands, glowing windows, battlements at the top.
	var band := CylinderMesh.new()
	band.top_radius = R_TOWER + 0.08
	band.bottom_radius = R_TOWER + 0.08
	band.height = 0.22
	band.radial_segments = 24
	var y := -2.0
	while y < top:
		var b := MeshInstance3D.new()
		b.mesh = band
		b.material_override = mats["band"]
		b.position.y = y
		level_root.add_child(b)
		y += 2.4
	var rng := RandomNumberGenerator.new()
	rng.seed = engine.level
	var win := BoxMesh.new()
	win.size = Vector3(0.5, 0.9, 0.2)
	var frame := BoxMesh.new()
	frame.size = Vector3(0.72, 1.12, 0.14)
	var sill := BoxMesh.new()
	sill.size = Vector3(0.86, 0.1, 0.3)
	var wy := 1.2
	while wy < top:
		var a := rng.randf() * TAU
		var w := MeshInstance3D.new()
		w.mesh = win
		w.material_override = mats["window"]
		w.position = Vector3(cos(a) * R_TOWER, wy, sin(a) * R_TOWER)
		w.rotation.y = -a + PI / 2.0
		level_root.add_child(w)
		# A stone frame and a sill round each window (2026-12-12).
		for part in [[frame, 0.0, -0.02], [sill, -0.6, 0.08]]:
			var fm := MeshInstance3D.new()
			fm.mesh = part[0]
			fm.material_override = mats["band"]
			fm.position = Vector3(cos(a) * (R_TOWER + float(part[2])), wy + float(part[1]), sin(a) * (R_TOWER + float(part[2])))
			fm.rotation.y = -a + PI / 2.0
			level_root.add_child(fm)
		wy += 1.1
	var merlon := BoxMesh.new()
	merlon.size = Vector3(0.8, 0.8, 0.6)
	for k in 12:
		var a4 := TAU * k / 12.0
		var m := MeshInstance3D.new()
		m.mesh = merlon
		m.material_override = mats["tower"]
		m.position = Vector3(cos(a4) * (R_TOWER - 0.2), top + 0.4, sin(a4) * (R_TOWER - 0.2))
		m.rotation.y = -a4
		level_root.add_child(m)
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.22
	coin_mesh.bottom_radius = 0.22
	coin_mesh.height = 0.06
	coin_mesh.radial_segments = 14
	for l in engine.ledges:
		var piv := Node3D.new()
		level_root.add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = _slab(float(l.w) / Climb.R_PATH, int(l.kind))
		# mi.material_override = mats[int(l.kind)] if l.kind != Climb.NORMAL or l.w < Climb.CIRC else mats["band"]
		mi.material_override = mats[int(l.kind)] if l.kind != Climb.NORMAL or l.w < Climb.CIRC else mats["ring"]
		piv.add_child(mi)
		mi.position.y = float(l.y)
		if l.kind == Climb.SPIKE:
			_spikes(piv, float(l.w) / Climb.R_PATH, float(l.y))
		elif l.kind == Climb.GOAL:
			_flag(piv, float(l.y))
		piv.rotation.y = -float(l.s) / Climb.R_PATH
		ledge_nodes.append(piv)
		if l.kind == Climb.CLOUD:
			cloud_nodes.append([piv, l])
		if l.coin:
			var c := MeshInstance3D.new()
			c.mesh = coin_mesh
			c.material_override = mats["coin"]
			c.rotation.x = PI / 2.0
			var holder := Node3D.new()
			holder.add_child(c)
			piv.add_child(holder)
			holder.position = Vector3(Climb.R_PATH, float(l.y) + 0.7, 0)
			coin_nodes.append([holder, l])
	for sw in engine.saws:
		_saw(sw)
	_sync(0.0, true)

## A saw blade standing on its ledge, facing out from the tower.
func _saw(sw: Dictionary) -> void:
	var holder := Node3D.new()
	level_root.add_child(holder)
	var spinner := Node3D.new()
	holder.add_child(spinner)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = Climb.SAW_R
	dm.bottom_radius = Climb.SAW_R
	dm.height = 0.08
	dm.radial_segments = 16
	disc.mesh = dm
	disc.material_override = mats["saw"]
	disc.rotation.z = PI / 2.0
	spinner.add_child(disc)
	var tooth := BoxMesh.new()
	tooth.size = Vector3(0.06, 0.16, 0.16)
	for k in 10:
		var a := TAU * k / 10.0
		var t := MeshInstance3D.new()
		t.mesh = tooth
		t.material_override = mats[Climb.SPIKE]
		t.position = Vector3(0, cos(a), sin(a)) * (Climb.SAW_R + 0.04)
		t.rotation.x = a + PI / 4.0
		spinner.add_child(t)
	saw_nodes.append([holder, spinner, sw])

## A curved stone ledge from angle -half..half: flat top (top at y=0) from R_IN to the lip,
## a raised lip on the outer edge, the outer face, a chamfer, the underside, end caps and
## corbels under it into the wall. Faces carry their shade in the vertex colour; UVs in metres.
## (Was a plain slab: top, outer face, underside, two ends, THICK 0.38.)
func _slab(arc: float, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(2, int(ceil(arc / 0.15)))
	var half := arc / 2.0
	var th := THICK if kind != Climb.CRUMBLE else THICK * 0.6
	var ring := arc >= TAU - 0.01
	var lip := 0.0 if kind in [Climb.CLOUD, Climb.BOUNCE] else LIP_H
	var r_lip := R_OUT - LIP_W
	var r_ch := R_OUT - CHAMFER
	# Profile (r, y) going round the cut: top, lip, outer face, chamfer, underside.
	var prof := [Vector2(R_IN, 0.0), Vector2(r_lip, 0.0), Vector2(r_lip, lip), Vector2(R_OUT, lip),
		Vector2(R_OUT, -th + CHAMFER * 0.6), Vector2(r_ch, -th), Vector2(R_IN, -th)]
	var shades := [SHADE_TOP, SHADE_LIP, SHADE_LIP, SHADE_SIDE, SHADE_CHAMFER, SHADE_UNDER]
	for i in n:
		var a0 := -half + arc * i / n
		var a1 := -half + arc * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		for k in prof.size() - 1:
			var pa: Vector2 = prof[k]
			var pb: Vector2 = prof[k + 1]
			if pa.is_equal_approx(pb):
				continue
			var e := Vector2(pb.x - pa.x, pb.y - pa.y).normalized()
			var nrm2 := Vector2(e.y, -e.x)   # outward in the (r, y) plane
			var amid := (a0 + a1) * 0.5
			var nrm := Vector3(cos(amid) * nrm2.x, nrm2.y, sin(amid) * nrm2.x)
			var c := Color(shades[k], shades[k], shades[k])
			var u0: float = a0 * Climb.R_PATH / TILE
			var u1: float = a1 * Climb.R_PATH / TILE
			var va := (pa.x + absf(pa.y)) / TILE
			var vb := (pb.x + absf(pb.y)) / TILE
			_q(st, d0 * pa.x + Vector3.UP * pa.y, d1 * pa.x + Vector3.UP * pa.y, d1 * pb.x + Vector3.UP * pb.y, d0 * pb.x + Vector3.UP * pb.y,
				nrm, c, Vector2(u0, va), Vector2(u1, va), Vector2(u1, vb), Vector2(u0, vb))
	if not ring:
		# End caps: the profile as a fan.
		for e2 in [-half, half]:
			var d := Vector3(cos(e2), 0, sin(e2))
			var tan := Vector3(-sin(e2), 0, cos(e2)) * (1.0 if e2 > 0.0 else -1.0)
			var c2 := Color(SHADE_END, SHADE_END, SHADE_END)
			var mid := Vector2(R_IN + 0.5, -th * 0.5)
			for k in prof.size():
				var pa2: Vector2 = prof[k]
				var pb2: Vector2 = prof[(k + 1) % prof.size()]
				_tri(st, d * mid.x + Vector3.UP * mid.y, d * pa2.x + Vector3.UP * pa2.y, d * pb2.x + Vector3.UP * pb2.y, tan, c2)
		# Corbels: stone brackets under the ledge, into the wall.
		var spots := [0.0] if arc * Climb.R_PATH < 1.7 else [-half * 0.55, half * 0.55]
		if kind != Climb.CLOUD:
			for ac in spots:
				_corbel(st, float(ac), th)
	st.index()
	return st.commit()

## A wedge from the wall out under the ledge.
func _corbel(st: SurfaceTool, ac: float, th: float) -> void:
	var d := Vector3(cos(ac), 0, sin(ac))
	var t := Vector3(-sin(ac), 0, cos(ac)) * 0.16
	var y0 := -th
	var reach := 0.95
	var drop := 0.85
	var c := Color(SHADE_CORBEL, SHADE_CORBEL, SHADE_CORBEL)
	var tl := d * R_IN + t + Vector3.UP * y0
	var tr := d * R_IN - t + Vector3.UP * y0
	var ol := d * (R_IN + reach) + t + Vector3.UP * y0
	var orr := d * (R_IN + reach) - t + Vector3.UP * y0
	var bl := d * R_IN + t + Vector3.UP * (y0 - drop)
	var br := d * R_IN - t + Vector3.UP * (y0 - drop)
	var slope := (d * drop + Vector3.UP * -reach).normalized() * -1.0
	_q(st, ol, orr, br, bl, -slope, c, Vector2(0, 0), Vector2(0.3, 0), Vector2(0.3, 0.8), Vector2(0, 0.8))
	_tri(st, tl, ol, bl, t.normalized(), c * 1.1)
	_tri(st, tr, br, orr, -t.normalized(), c * 1.1)

## The tower wall: an open cylinder with brick UVs (whole bricks round the ring) and a lid.
func _tower_mesh(y0: float, y1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 40
	var reps := roundf(TAU * R_TOWER / BRICK_W)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var u0 := reps * float(i) / seg
		var u1 := reps * float(i + 1) / seg
		var nrm := (d0 + d1).normalized()
		_q(st, d0 * R_TOWER + Vector3.UP * y1, d0 * R_TOWER + Vector3.UP * y0, d1 * R_TOWER + Vector3.UP * y0, d1 * R_TOWER + Vector3.UP * y1,
			nrm, Color.WHITE, Vector2(u0, -y1 / BRICK_H), Vector2(u0, -y0 / BRICK_H), Vector2(u1, -y0 / BRICK_H), Vector2(u1, -y1 / BRICK_H))
		_tri(st, Vector3.UP * y1, d0 * R_TOWER + Vector3.UP * y1, d1 * R_TOWER + Vector3.UP * y1, Vector3.UP, Color(0.6, 0.6, 0.6))
	return st.commit()

func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3, col: Color, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	for v in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]:
		st.set_normal(nrm)
		st.set_color(col)
		st.set_uv(v[1])
		st.add_vertex(v[0])

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, nrm: Vector3, col: Color) -> void:
	for v in [a, b, c]:
		st.set_normal(nrm)
		st.set_color(col)
		st.set_uv(Vector2(v.x + v.z, v.y) / TILE)
		st.add_vertex(v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func _spikes(piv: Node3D, arc: float, ly: float) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.6
	cone.radial_segments = 6
	var n := 4
	for i in n:
		for r in [3.4, 4.05]:
			var a := -arc / 2.0 + arc * (i + 0.5) / n
			var sp := MeshInstance3D.new()
			sp.mesh = cone
			sp.material_override = mats[Climb.SPIKE]
			sp.position = Vector3(cos(a) * r, ly + 0.3, sin(a) * r)
			piv.add_child(sp)

func _flag(piv: Node3D, ly: float) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.05
	pm.bottom_radius = 0.05
	pm.height = 2.2
	pole.mesh = pm
	pole.material_override = mats["edge"]
	pole.position = Vector3(4.1, ly + 1.1, 0)
	piv.add_child(pole)
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.05, 0.6, 0.9)
	fl.mesh = fm
	fl.material_override = mats["flag"]
	fl.position = Vector3(4.1, ly + 1.85, 0.47)
	piv.add_child(fl)

## The soft shadow on the ledge right under the ball: smaller and fainter the higher it is.
func _place_shadow(a: float) -> void:
	var best := -INF
	for l in engine.ledges:
		if l.gone or not engine.solid(l):
			continue
		var top: float = l.y
		if top <= engine.y - Climb.BALL_R + 0.02 and top > best and absf(Climb.wrap_d(engine.s, l.s)) <= float(l.w) * 0.5:
			best = top
	shadow_blob.visible = best > -INF and engine.y - best < 8.0
	if not shadow_blob.visible:
		return
	var hgt: float = engine.y - Climb.BALL_R - best
	var k := clampf(1.0 - hgt / 8.0, 0.2, 1.0)
	shadow_blob.position = Vector3(cos(a) * Climb.R_PATH, best + 0.015, sin(a) * Climb.R_PATH)
	shadow_blob.scale = Vector3.ONE * Climb.BALL_R * 2.4 * (0.6 + 0.4 * k)
	(shadow_blob.material_override as StandardMaterial3D).albedo_color = Color(0, 0, 0, 0.6 * k)

func bump() -> void:
	squash = 0.18

func _process(delta: float) -> void:
	if engine and level_root:
		_sync(delta, false)

func _sync(delta: float, snap: bool) -> void:
	squash = maxf(0.0, squash - delta)
	for i in ledge_nodes.size():
		var l: Dictionary = engine.ledges[i]
		var piv: Node3D = ledge_nodes[i]
		piv.rotation.y = -float(l.s) / Climb.R_PATH
		piv.visible = not l.gone and absf(float(l.y) - engine.y) < 26.0
		if l.t >= 0.0 and not l.gone:
			piv.position = Vector3(sin(engine.clock * 60.0) * 0.04, -float(l.t) * 0.3, 0)
		else:
			piv.position = Vector3.ZERO
	for sn in saw_nodes:
		var sw: Dictionary = sn[2]
		var sa: float = float(sw.s) / Climb.R_PATH
		var holder: Node3D = sn[0]
		holder.position = Vector3(cos(sa) * Climb.R_PATH, float(sw.y), sin(sa) * Climb.R_PATH)
		holder.rotation.y = -sa
		holder.visible = absf(float(sw.y) - engine.y) < 26.0
		(sn[1] as Node3D).rotation.x = engine.clock * 9.0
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
		holder.visible = not cn[1].got
		holder.rotation.y = engine.clock * 3.0
	var a: float = engine.s / Climb.R_PATH
	var bp := Vector3(cos(a) * Climb.R_PATH, engine.y, sin(a) * Climb.R_PATH)
	ball.position = bp
	# Face outward; roll around the tangent.
	ball.rotation = Vector3(0, -a + PI / 2.0, 0)
	ball_body.rotation = Vector3(0, 0, 0) if voodoo else Vector3(0, 0, engine.rolled / Climb.BALL_R)  # was -rolled: rolled backwards (owner 2026-12-04)
	if voodoo:
		ball_body.rotation.y = clampf(-engine.vs * 0.15, -0.7, 0.7)
	var q := squash / 0.18
	ball_body.scale = Vector3(1.0 + q * 0.25, 1.0 - q * 0.3, 1.0 + q * 0.25)
	ball.visible = engine.hurt_t <= 0.0 or fmod(engine.clock, 0.16) < 0.1
	ball_mat.set_shader_parameter("time", engine.clock)
	_draw_trail(bp)
	_place_shadow(a)
	# Camera: outside the tower, swinging round with the ball, a little above it.
	if snap:
		cam_a = a
		cam_y = engine.y
	else:
		cam_a += Climb.wrap_d(engine.s, cam_a * Climb.R_PATH) / Climb.R_PATH * minf(1.0, delta * 4.0)
		cam_y = lerpf(cam_y, engine.y, minf(1.0, delta * 4.0))
	var cr := Climb.R_PATH + 12.5
	cam.position = Vector3(cos(cam_a) * cr, cam_y + 5.0, sin(cam_a) * cr)
	cam.look_at(Vector3(cos(cam_a) * 1.2, cam_y + 0.9, sin(cam_a) * 1.2), Vector3.UP)

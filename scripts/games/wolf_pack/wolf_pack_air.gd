extends Node3D

## Stonewater's air (owner 2026-12-13: "add particle effects, haze, mist, fog... make smelling prey be
## like following a colored plume of air... following your leader like following footprints").
## A child of the 3D world (wolf_pack_world.gd). Everything here is in the world, not on the screen:
## - mist: soft cards lying in the low and wet ground round the camera (more at dawn, at night, in a marsh)
## - motes: pollen, falling leaves, fireflies or embers drifting round the camera, by the mission's sky
## - the scent plume: a ribbon of coloured air streaming along the engine's scent path toward what the
##   nose found (prey, a rival, the den), wisps curling off it, a slow cloud over the animal itself, and
##   small rising puffs where an animal has just walked (Sense)
## - paw prints: the alpha's tracks along the path to where she called you, a circle of prints at that
##   place, and the pack's real tracks in snow
## Each is one MultiMesh (one draw call); the plume and prints are moved on the CPU every frame.

const Warm = preload("res://scripts/games/wolf_pack/warm_start.gd")
const PLUME_N := 44          # wisps curling off the scent ribbon
const PUFF_N := 8            # the cloud at the end of the plume
const TRAIL_N := 70          # puffs behind animals (Sense)
const PRINT_N := 64          # the alpha's prints to follow
const RING_N := 12           # the circle of prints where she wants you
const TRACK_N := 240         # real tracks in snow
const MIST_N := 34
const MIST_CELL := 12.0      # metres: one mist card per cell at most
const MIST_RAD := 5          # cells round the camera
const STRIDE := 52.0         # world px between two prints (0.8 m)
const TRACK_LIFE := 12.0     # seconds a track in snow stays

## Round soft blobs that always face the camera: the plume, the puffs, the mist.
const WISP_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float near_a = 0.6;
uniform float near_b = 2.2;
uniform float far_a = 60.0;
uniform float far_b = 80.0;
uniform float ragged = 0.5;
uniform float drift = 0.0;
uniform float sat = 1.0;       // the picture's colour strength right now: scent keeps its colour when Sense drains it
varying float fade;
varying float seed;
void vertex() {
	seed = INSTANCE_CUSTOM.x;
	vec4 origin = MODEL_MATRIX[3];
	origin.x += sin(TIME * 0.11 + seed * 37.0) * drift;
	origin.z += cos(TIME * 0.09 + seed * 53.0) * drift;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], origin);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(sx, 0.0, 0.0, 0.0), vec4(0.0, sy, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	float d = -MODELVIEW_MATRIX[3].z;
	fade = smoothstep(near_a, near_b, d) * (1.0 - smoothstep(far_a, far_b, d));
}
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float a = smoothstep(1.0, 0.15, r);
	float n = texture(noise_tex, UV * 0.55 + vec2(seed * 7.3, seed * 3.1) + TIME * vec2(0.013, 0.007)).r;
	a *= mix(1.0, smoothstep(0.25, 0.75, n) * 1.5, ragged);
	float l = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = max(vec3(l) + (COLOR.rgb - vec3(l)) / max(sat, 0.2), vec3(0.0));
	ALPHA = clamp(a * COLOR.a * fade, 0.0, 1.0);
}
"""

## The scent ribbon: a band of air that follows the path, its streaks sliding toward the prey.
## UV.x = metres along the path, UV.y across; the vertex colour's alpha is where it thins out.
const RIBBON_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color;
uniform float lit = 1.0;
uniform float sat = 1.0;
void vertex() {
	VERTEX.y += sin(UV.x * 0.9 - TIME * 1.3) * 0.1 + sin(UV.x * 0.37 + TIME * 0.7) * 0.08;
}
void fragment() {
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float n1 = texture(noise_tex, vec2(UV.x * 0.05 - TIME * 0.11, UV.y * 0.3 + TIME * 0.013)).r;
	float n2 = texture(noise_tex, vec2(UV.x * 0.13 - TIME * 0.21, UV.y * 0.7 + 0.4)).r;
	float a = smoothstep(0.0, 0.55, across) * smoothstep(0.36, 0.66, n1 * 0.6 + n2 * 0.4 + across * 0.16);
	vec3 c = mix(tint, vec3(1.0), 0.35 * smoothstep(0.55, 0.8, n2) * across);
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = max(vec3(l) + (c - vec3(l)) / max(sat, 0.2), vec3(0.0));
	ALPHA = clamp(a * COLOR.a * lit, 0.0, 1.0);
}
"""

## Paw prints lying on the ground. INSTANCE_CUSTOM.x = metres along the trail (the walking glow) or,
## for real tracks, the time the print was made (life > 0: it fades away).
const PRINT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
uniform float life = 0.0;
uniform float wave = 0.0;
varying float a;
void vertex() {
	a = COLOR.a;
	if (life > 0.0) {
		a *= clamp(1.0 - (now - INSTANCE_CUSTOM.x) / life, 0.0, 1.0);
	}
	if (wave > 0.0) {
		a *= 0.5 + 0.5 * smoothstep(0.2, 1.0, sin(INSTANCE_CUSTOM.x * 0.6 - TIME * 4.5));
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = texture(tex, UV).a * a;
}
"""

var world                      # wolf_pack_world.gd
var game                       # wolf_pack_game.gd
var look := {}                 # the mission's sky (wolf_pack_world.SKIES entry + what the map adds)
var _plume: MultiMesh
var _trail: MultiMesh
var _prints: MultiMesh
var _tracks: MultiMesh
var _mist: MultiMesh
var _prints_mat: ShaderMaterial
var _tracks_mat: ShaderMaterial
var _plume_mat: ShaderMaterial
var _trail_mat: ShaderMaterial
var _ribbon: ArrayMesh
var _ribbon_mi: MeshInstance3D
var _ribbon_mat: ShaderMaterial
var _sat_set := -1.0
var _track_i := 0
var _mist_cell := Vector2i(-9999, -9999)
var _motes: Array = []         # CPUParticles3D that ride with the camera
var _paw: ImageTexture
var _soft: GradientTexture2D
var _cum := PackedFloat32Array()
var _sense := 0.0              # 0..1, eased: how strongly the nose is on
## The season (2026-12-22, the open world: autumn turning to winter): leaves coming down in the warm woods, a light
## flurry of snow in the cold lands, the wolf's breath showing in the cold. Switched by where the wolf stands.
var _leaves: CPUParticles3D
var _flurry: CPUParticles3D
var _breath: CPUParticles3D
var _season_t := 0.0
var _leaf_tex: ImageTexture
var _track_hi := 0             # tracks in use (the MultiMesh draws only these)
var _track_last := -1000.0     # engine time of the newest track

func setup(w) -> void:
	world = w
	game = w.game

## A wolf's paw print, toes to the top of the picture: one pad, four toes.
func paw_texture() -> ImageTexture:
	if _paw != null:
		return _paw
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var blobs := [[Vector2(32, 43), Vector2(15, 12)], [Vector2(13, 25), Vector2(6.5, 8.5)], [Vector2(25, 13), Vector2(6.5, 9.0)],
		[Vector2(39, 13), Vector2(6.5, 9.0)], [Vector2(51, 25), Vector2(6.5, 8.5)]]
	for y in n:
		for x in n:
			var a := 0.0
			for b in blobs:
				var d: Vector2 = (Vector2(x + 0.5, y + 0.5) - (b[0] as Vector2)) / (b[1] as Vector2)
				a = maxf(a, clampf((1.0 - d.length()) * 3.5, 0.0, 1.0))
			# The pad is a soft triangle: its top is notched between the middle toes.
			var notch := (Vector2(x + 0.5, y + 0.5) - Vector2(32, 30)) / Vector2(7, 6)
			if notch.length() < 1.0:
				a *= clampf(notch.length() * 1.6 - 0.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	_paw = ImageTexture.create_from_image(img)
	return _paw

func soft_texture() -> GradientTexture2D:
	if _soft != null:
		return _soft
	_soft = GradientTexture2D.new()
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	_soft.width = 32
	_soft.height = 32
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	_soft.gradient = gr
	return _soft

func _multi(n: int, mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 800, 8000))   # never culled: instances move every frame
	add_child(mi)
	return mm

func _wisp_mat(near_a: float, near_b: float, far_a: float, far_b: float, ragged: float, drift: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	Warm.code(sh, WISP_SHADER)
	m.shader = sh
	m.set_shader_parameter("noise_tex", world._noise_tex)
	m.set_shader_parameter("near_a", near_a)
	m.set_shader_parameter("near_b", near_b)
	m.set_shader_parameter("far_a", far_a)
	m.set_shader_parameter("far_b", far_b)
	m.set_shader_parameter("ragged", ragged)
	m.set_shader_parameter("drift", drift)
	return m

func _print_mat(life: float, wave: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	Warm.code(sh, PRINT_SHADER)
	m.shader = sh
	m.set_shader_parameter("tex", paw_texture())
	m.set_shader_parameter("life", life)
	m.set_shader_parameter("wave", wave)
	return m

## Builds everything for a new map. `sky` = the world's mood for this mission.
func rebuild(sky: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	_motes.clear()
	look = sky
	_track_i = 0
	_mist_cell = Vector2i(-9999, -9999)
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var flat := PlaneMesh.new()
	flat.size = Vector2(1, 1)
	_plume_mat = _wisp_mat(0.5, 2.0, 70.0, 95.0, 0.2, 0.0)
	_plume = _multi(PLUME_N + PUFF_N, quad, _plume_mat)
	_trail_mat = _wisp_mat(0.5, 2.0, 50.0, 70.0, 0.3, 0.0)
	_trail = _multi(TRAIL_N, quad, _trail_mat)
	_ribbon = ArrayMesh.new()
	_ribbon_mat = ShaderMaterial.new()
	var rsh := Shader.new()
	Warm.code(rsh, RIBBON_SHADER)
	_ribbon_mat.shader = rsh
	_ribbon_mat.set_shader_parameter("noise_tex", world._noise_tex)
	_ribbon_mi = MeshInstance3D.new()
	_ribbon_mi.mesh = _ribbon
	_ribbon_mi.material_override = _ribbon_mat
	_ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon_mi.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 800, 8000))
	add_child(_ribbon_mi)
	_sat_set = -1.0
	_prints_mat = _print_mat(0.0, 1.0)
	_prints = _multi(PRINT_N + RING_N, flat, _prints_mat)
	_tracks_mat = _print_mat(TRACK_LIFE, 0.0)
	_tracks = _multi(TRACK_N, flat, _tracks_mat)
	for i in TRACK_N:
		_tracks.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
		_tracks.set_instance_custom_data(i, Color(-1000.0, 0, 0, 0))
	# _tracks.visible_instance_count = TRACK_N
	_tracks.visible_instance_count = 0   # 2026-12-22: only the tracks in use are drawn (it drew all 240, always)
	_track_hi = 0
	_track_last = -1000.0
	if float(look.get("mist", 0.0)) > 0.02:
		_mist = _multi(MIST_N, quad, _wisp_mat(3.0, 9.0, MIST_CELL * (MIST_RAD - 1.6), MIST_CELL * (MIST_RAD - 0.3), 0.85, 1.6))
	else:
		_mist = null
	_leaves = null
	_flurry = null
	_breath = null
	var season: bool = world.get("_season") == true
	for kind in look.get("motes", []):
		if season and str(kind) == "leaves":
			continue
		_add_motes(str(kind))
	if season:
		_leaves = _add_motes("leaves")
		_flurry = _add_motes("flurry")
		_leaves.emitting = false
		_flurry.emitting = false
		_leaves.visible = false
		_flurry.visible = false
		_breath = _make_breath()
		_breath.visible = false
		_season_t = 0.0

# ---------- motes ----------

## A small leaf, point up (the falling leaves' picture).
func leaf_texture() -> ImageTexture:
	if _leaf_tex != null:
		return _leaf_tex
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var q := (Vector2(x + 0.5, y + 0.5) / float(n) - Vector2(0.5, 0.5)) * 2.0
			# two arcs meeting in a point at the top and the bottom
			var wdt: float = 0.62 * (1.0 - q.y * q.y)
			var a: float = clampf((wdt - absf(q.x)) * 9.0, 0.0, 1.0) if absf(q.y) < 0.98 else 0.0
			var rib: float = 1.0 - 0.25 * clampf(1.0 - absf(q.x) * 9.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(rib, rib, rib, a))
	img.generate_mipmaps()
	_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex

## The wolf's breath in the cold: a small puff from the muzzle every breath.
func _make_breath() -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.local_coords = false
	cp.amount = 5
	cp.lifetime = 1.7
	cp.explosiveness = 0.82
	cp.spread = 14.0
	cp.initial_velocity_min = 0.35
	cp.initial_velocity_max = 0.7
	cp.gravity = Vector3(0, 0.22, 0)
	cp.damping_min = 0.4
	cp.damping_max = 0.6
	cp.scale_amount_min = 0.7
	cp.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.7))
	cp.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.12, Color(1, 1, 1, 0.3))
	cp.color_ramp = ramp
	var qm := QuadMesh.new()
	qm.size = Vector2(0.34, 0.34)
	var pm := StandardMaterial3D.new()
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = soft_texture()
	qm.material = pm
	cp.mesh = qm
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cp.emitting = false
	add_child(cp)
	return cp

func _add_motes(kind: String) -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.local_coords = false
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(16, 3.0, 16)
	cp.spread = 180.0
	cp.gravity = Vector3.ZERO
	var size := 0.06
	var col := Color(1, 1, 1, 0.8)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	match kind:
		"pollen":
			cp.amount = 46
			cp.lifetime = 7.0
			cp.direction = Vector3(1, 0.1, 0.3)
			cp.spread = 50.0
			cp.initial_velocity_min = 0.15
			cp.initial_velocity_max = 0.5
			col = Color(1.0, 0.97, 0.82, 0.75)
			size = 0.05
		"leaves":
			# cp.amount = 16
			cp.amount = 30
			cp.lifetime = 8.0
			# cp.emission_box_extents = Vector3(16, 1.0, 16)
			cp.emission_box_extents = Vector3(17, 2.2, 17)
			cp.direction = Vector3(1, 0, 0.4)
			cp.spread = 35.0
			cp.initial_velocity_min = 0.5
			cp.initial_velocity_max = 1.3
			cp.gravity = Vector3(0, -0.45, 0)
			# col = Color("c9a44c")
			# size = 0.13
			# 2026-12-22 (the season): every leaf its own colour, gold to russet, a leaf's shape, turning as it falls.
			col = Color(1, 1, 1, 1)
			size = 0.17
			var lr := Gradient.new()
			lr.set_color(0, Color("e2b33a"))
			lr.set_color(1, Color("7a3220"))
			lr.add_point(0.35, Color("e08a2a"))
			lr.add_point(0.7, Color("c2452a"))
			cp.color_initial_ramp = lr
			cp.angle_min = -180.0
			cp.angle_max = 180.0
			cp.angular_velocity_min = -160.0
			cp.angular_velocity_max = 160.0
			cp.set_meta("up", 5.0)
			cp.set_meta("tex", leaf_texture())
		"flurry":
			# a few flakes on still air (the cold lands on a clear day; the game draws real snowfall itself)
			cp.amount = 60
			cp.lifetime = 6.0
			cp.emission_box_extents = Vector3(15, 2.5, 15)
			cp.direction = Vector3(0.5, -1, 0.15)
			cp.spread = 25.0
			cp.initial_velocity_min = 0.5
			cp.initial_velocity_max = 1.1
			col = Color(1, 1, 1, 0.85)
			size = 0.06
			cp.set_meta("up", 4.0)
		"fireflies":
			cp.amount = 34
			cp.lifetime = 5.0
			cp.emission_box_extents = Vector3(15, 1.2, 15)
			cp.initial_velocity_min = 0.1
			cp.initial_velocity_max = 0.45
			col = Color("e4ff7a")
			size = 0.11
			# A firefly blinks: on, off, on.
			ramp = Gradient.new()
			ramp.set_color(0, Color(1, 1, 1, 0))
			ramp.set_color(1, Color(1, 1, 1, 0))
			ramp.add_point(0.15, Color(1, 1, 1, 1))
			ramp.add_point(0.4, Color(1, 1, 1, 0.1))
			ramp.add_point(0.6, Color(1, 1, 1, 1))
			ramp.add_point(0.85, Color(1, 1, 1, 0.15))
			cp.set_meta("up", 0.9)
		"embers":
			cp.amount = 30
			cp.lifetime = 5.0
			cp.direction = Vector3(0.4, 1, 0.1)
			cp.spread = 30.0
			cp.initial_velocity_min = 0.3
			cp.initial_velocity_max = 0.9
			cp.gravity = Vector3(0, 0.18, 0)
			col = Color("ff9a4a")
			size = 0.07
		"snow":
			cp.amount = 70
			cp.lifetime = 5.0
			cp.emission_box_extents = Vector3(14, 0.5, 14)
			cp.direction = Vector3(0.5, -1, 0.1)
			cp.spread = 12.0
			cp.initial_velocity_min = 1.2
			cp.initial_velocity_max = 2.0
			col = Color(1, 1, 1, 0.9)
			size = 0.07
			cp.set_meta("up", 5.5)
	cp.color = col
	cp.color_ramp = ramp
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var pm := StandardMaterial3D.new()
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = cp.get_meta("tex") if cp.has_meta("tex") else soft_texture()
	if kind == "leaves" or kind == "flurry":
		pm.billboard_keep_scale = true   # a particle not yet let go has no size: without this it showed as a black leaf at the cloud's middle
	pm.disable_fog = true
	qm.material = pm
	cp.mesh = qm
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cp)
	_motes.append(cp)
	return cp

# ---------- per frame ----------

func tick(delta: float) -> void:
	if _plume == null or game.engine.terrain == null:
		return
	var e = game.engine
	_sense = lerpf(_sense, 1.0 if e.sense_t > 0.0 else 0.0, minf(1.0, delta * 4.0))
	# Motes ride a little ahead of the camera, at the ground's height.
	var cam: Camera3D = world.cam
	var ahead: Vector3 = cam.global_position - cam.global_transform.basis.z * 9.0
	var gy: float = world.ground_y(Vector2(ahead.x, ahead.z) / world.S)
	for cp in _motes:
		(cp as Node3D).global_position = Vector3(ahead.x, gy + float(cp.get_meta("up", 1.6)), ahead.z)
	_tick_mist(cam)
	var sat: float = world._sat
	if absf(sat - _sat_set) > 0.002:
		_sat_set = sat
		for m in [_plume_mat, _trail_mat, _ribbon_mat]:
			m.set_shader_parameter("sat", sat)
	_tick_scent(e)
	_tick_trails(e)
	# _tracks_mat.set_shader_parameter("now", float(e.time))
	if _track_hi > 0:
		_tracks_mat.set_shader_parameter("now", float(e.time))
		if float(e.time) - _track_last > TRACK_LIFE + 0.5 or float(e.time) < _track_last:
			_track_hi = 0   # every track has faded: start the list again, draw none
			_track_i = 0
			_tracks.visible_instance_count = 0
	_tick_season(e, delta)

## Starts or stops one of the season's particle clouds. A stopped one is hidden once its last particle has gone
## (a cloud that never ran drew one black particle at its own middle).
func _season_on(cp: CPUParticles3D, on: bool) -> void:
	if on:
		cp.set_meta("off", 0.0)
		cp.visible = true
		if not cp.emitting:
			cp.emitting = true
	else:
		if cp.emitting:
			cp.emitting = false
		var off: float = float(cp.get_meta("off", 99.0)) + 0.5
		cp.set_meta("off", off)
		if off > cp.lifetime + 0.5:
			cp.visible = false

## Leaves fall where the wolf is in a warm wood, a flurry drifts in the cold, breath shows in the cold.
func _tick_season(e, delta: float) -> void:
	if _leaves == null or not world.has_method("warm_at"):
		return
	_season_t -= delta
	if _season_t <= 0.0:
		_season_t = 0.5
		var hp: Vector2 = e.hero.p
		var wet: bool = str(e.weather) != "" or (e.wild != null and str(e.wild.wx) in ["rain", "storm"])
		var cold: float = maxf(float(world.cold_at(hp)), float(e.terrain.snow_at(hp)))
		_season_on(_leaves, not wet and float(world.warm_at(hp)) > 0.4 and float(e.terrain.forest_at(hp)) > 0.15)
		_season_on(_flurry, not wet and cold > 0.6)
		_season_on(_breath, cold > 0.35)
	if _breath.emitting:
		var k: float = 0.38 + 0.62 * float(game.E.STAGES[e.stage].scale)
		var f: Vector2 = e.hero.face
		_breath.global_position = world.to3((e.hero.p as Vector2) + f * 68.0 * k, 0.8 * k)
		_breath.direction = Vector3(f.x, 0.25, f.y)

func sense_amount() -> float:
	return _sense

## Puffs where something hit or landed (look pass 2026-12-22; the world's burst() comes here). A small ring of
## one-shot emitters, used in turn. CPU particles like everything else in this file, so the web build has them too.
## kind: "hit" (fur and dust thrown along dir), "heavy" (the same, bigger), "land" (dust low and outward from under
## the paws), "dodge" (a light swirl). On snow the dust is snow.
const BURST_N := 5
var _bursts: Array = []
var _burst_i := 0
func burst(kind: String, p: Vector2, dir: Vector2 = Vector2.ZERO) -> void:
	if world == null or game == null or game.engine.terrain == null:
		return
	if _bursts.is_empty():
		for i in BURST_N:
			var cp := CPUParticles3D.new()
			cp.local_coords = false
			cp.one_shot = true
			cp.emitting = false
			cp.explosiveness = 0.95
			cp.lifetime = 0.7
			cp.damping_min = 2.0
			cp.damping_max = 3.5
			var grow := Curve.new()
			grow.add_point(Vector2(0, 0.45))
			grow.add_point(Vector2(1, 1.9))
			cp.scale_amount_curve = grow
			var ramp := Gradient.new()
			ramp.set_color(0, Color(1, 1, 1, 0.0))
			ramp.set_color(1, Color(1, 1, 1, 0.0))
			ramp.add_point(0.1, Color(1, 1, 1, 0.85))
			ramp.add_point(0.5, Color(1, 1, 1, 0.4))
			cp.color_ramp = ramp
			var qm := QuadMesh.new()
			qm.size = Vector2(0.4, 0.4)
			var pm := StandardMaterial3D.new()
			pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pm.vertex_color_use_as_albedo = true
			pm.albedo_texture = soft_texture()
			qm.material = pm
			cp.mesh = qm
			cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(cp)
			_bursts.append(cp)
	var cp2: CPUParticles3D = _bursts[_burst_i]
	_burst_i = (_burst_i + 1) % BURST_N
	var t = game.engine.terrain
	var snow: bool = float(t.snow_at(p)) > 0.5 or bool(t.snowy)
	var wet: bool = not bool(t.frozen) and float(t.water_at(p)) > 0.06
	var dust := Color(0.93, 0.95, 0.98) if snow else (Color(0.78, 0.86, 0.92) if wet else Color(0.62, 0.54, 0.42))
	if world.has_method("is_dark") and world.is_dark():
		dust = dust * Color(0.45, 0.5, 0.62)
	var d3 := Vector3(dir.x, 0.0, dir.y)
	if d3.length() > 0.001:
		d3 = d3.normalized()
	var big: float = 1.0
	match kind:
		"heavy":
			big = 1.6
			cp2.amount = 22
		"land":
			cp2.amount = 12
		"dodge":
			big = 0.8
			cp2.amount = 7
		_:
			cp2.amount = 12
	var low: bool = kind == "land" or kind == "dodge"
	cp2.global_position = world.to3(p, 0.12 if low else 0.75)
	cp2.direction = Vector3(0, 1, 0) if (low or d3 == Vector3.ZERO) else (d3 + Vector3(0, 0.45, 0)).normalized()
	cp2.spread = 80.0 if low else 32.0
	cp2.flatness = 0.85 if low else 0.0
	cp2.initial_velocity_min = (1.2 if low else 2.2) * big
	cp2.initial_velocity_max = (2.6 if low else 4.6) * big
	cp2.gravity = Vector3(0, 0.5 if low else -2.2, 0)
	cp2.scale_amount_min = 0.6 * big
	cp2.scale_amount_max = 1.3 * big
	cp2.lifetime = 0.55 if kind == "dodge" else (0.9 if kind == "heavy" else 0.7)
	# A hit throws pale fur with the dust; the rest is the ground's own colour.
	cp2.color = dust.lerp(Color(0.8, 0.78, 0.72), 0.45) if not low else dust
	cp2.restart()
	cp2.emitting = true

## Mist cards: re-laid only when the camera crosses into another cell.
func _tick_mist(cam: Camera3D) -> void:
	if _mist == null:
		return
	var cp := cam.global_position
	var cell := Vector2i(int(floor(cp.x / MIST_CELL)), int(floor(cp.z / MIST_CELL)))
	if cell == _mist_cell:
		return
	_mist_cell = cell
	var t = game.engine.terrain
	var amount: float = float(look.get("mist", 0.0))
	var col: Color = look.get("mist_color", Color(0.9, 0.93, 0.96))
	var picks: Array = []
	for dy in range(-MIST_RAD, MIST_RAD + 1):
		for dx in range(-MIST_RAD, MIST_RAD + 1):
			var c := cell + Vector2i(dx, dy)
			var h := _hash(c.x, c.y)
			var at: Vector2 = Vector2((c.x + 0.2 + 0.6 * _hash(c.y, c.x + 7)) * MIST_CELL, (c.y + 0.2 + 0.6 * _hash(c.x + 3, c.y)) * MIST_CELL) / world.S
			if at.x < 0.0 or at.y < 0.0 or at.x > game.engine.W or at.y > game.engine.H:
				continue
			# Mist gathers in low ground and over water.
			var wet: float = clampf(1.25 - 1.7 * t.height_at(at), 0.12, 1.0)
			if t.water_at(at) > 0.02:
				wet = 1.0
			if h < amount * wet:
				picks.append([h / maxf(0.01, amount * wet), at, c])
	picks.sort_custom(func(a, b): return a[0] < b[0])
	var n := mini(MIST_N, picks.size())
	for i in n:
		var at: Vector2 = picks[i][1]
		var c: Vector2i = picks[i][2]
		var k := _hash(c.x + 11, c.y + 5)
		var wide := MIST_CELL * (1.3 + 0.7 * k)
		var tall := 2.6 + 1.6 * _hash(c.x, c.y + 19)
		var y: float = maxf(world.ground_y(at), world.water_y(at)) + tall * 0.42
		_mist.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(wide, tall, 1.0)), Vector3(at.x * world.S, y, at.y * world.S)))
		_mist.set_instance_color(i, Color(col, (0.16 + 0.14 * k) * clampf(0.45 + amount * 0.75, 0.0, 1.2)))
		_mist.set_instance_custom_data(i, Color(k, 0, 0, 0))
	_mist.visible_instance_count = n

static func _hash(x: int, y: int) -> float:
	var h: int = (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10007) / 10007.0

## Point and direction `d` px along a polyline (cumulative lengths in _cum).
func _along(pts: PackedVector2Array, d: float) -> Array:
	var i := 0
	while i < pts.size() - 2 and _cum[i + 1] < d:
		i += 1
	var seg: float = _cum[i + 1] - _cum[i]
	var dir: Vector2 = (pts[i + 1] - pts[i]) / maxf(seg, 0.001)
	return [pts[i] + dir * clampf(d - _cum[i], 0.0, seg), dir]

## The same, with the path's corners rounded (the route runs from cell to cell).
func _smooth(pts: PackedVector2Array, d: float, total: float) -> Array:
	var a: Array = _along(pts, clampf(d - 80.0, 0.0, total))
	var b: Array = _along(pts, clampf(d, 0.0, total))
	var c: Array = _along(pts, clampf(d + 80.0, 0.0, total))
	var dir: Vector2 = (c[0] as Vector2) - (a[0] as Vector2)
	return [((a[0] as Vector2) + (b[0] as Vector2) * 2.0 + (c[0] as Vector2)) / 4.0, dir.normalized() if dir.length() > 1.0 else (b[1] as Vector2)]

## A print lying on the ground at p, toes toward dir.
func _print_xf(p: Vector2, dir: Vector2, size_m: float) -> Transform3D:
	var o: Vector3 = world.to3(p)
	var e := 20.0
	var nrm := Vector3(world.ground_y(p - Vector2(e, 0)) - world.ground_y(p + Vector2(e, 0)), 2.0 * e * world.S,
		world.ground_y(p - Vector2(0, e)) - world.ground_y(p + Vector2(0, e))).normalized()
	var fwd := Vector3(dir.x, 0.0, dir.y)
	fwd = (fwd - nrm * fwd.dot(nrm)).normalized()
	var z := -fwd
	var x := nrm.cross(z).normalized()
	return Transform3D(Basis(x, nrm, z).scaled(Vector3(size_m, 1.0, size_m)), o + nrm * 0.07)

func _tick_scent(e) -> void:
	var pts: PackedVector2Array = e.scent.pts
	var lit: float = e.scent_lit() if e.has_method("scent_lit") else 0.0
	if pts.size() < 2 or lit <= 0.0:
		_plume.visible_instance_count = 0
		_prints.visible_instance_count = 0
		_ribbon_mi.visible = false
		return
	_cum.resize(pts.size())
	_cum[0] = 0.0
	for i in range(1, pts.size()):
		_cum[i] = _cum[i - 1] + pts[i - 1].distance_to(pts[i])
	var total: float = _cum[pts.size() - 1]
	var reach: float = e.scent_reach() if e.has_method("scent_reach") else 1500.0
	if str(e.scent.kind) == "goal":
		_plume.visible_instance_count = 0
		_ribbon_mi.visible = false
		if bool(e.scent.get("tracks", false)):
			_lay_tracks(e, pts, reach, lit)
		else:
			_lay_prints(e, pts, total, reach, lit)
	else:
		_prints.visible_instance_count = 0
		_blow_plume(e, pts, total, reach, lit)

## The alpha's tracks: prints anchored at the goal (they stay put as the hero walks up the trail),
## and a circle of prints round the place she called.
func _lay_prints(e, pts: PackedVector2Array, total: float, reach: float, lit: float) -> void:
	var snowy: bool = e.terrain.snowy
	var dark: bool = bool(look.get("dark", false))
	var col: Color = Color("27364f") if snowy else (Color("d9e6ff") if dark else Color("fff1cf"))
	var hold: bool = str(e.current_order().get("k", "")) == "hold"
	var n := 0
	var k0 := maxi(1, int(ceil((total - reach) / STRIDE)))
	var k1 := int(floor((total - 70.0) / STRIDE))
	var k := k0
	while k <= k1 and n < PRINT_N:
		var d := total - k * STRIDE
		var pd: Array = _smooth(pts, d, total)
		var dir: Vector2 = pd[1]
		var side := 1.0 if k % 2 == 0 else -1.0
		var p: Vector2 = (pd[0] as Vector2) + dir.orthogonal() * side * 9.0
		_prints.set_instance_transform(n, _print_xf(p, dir, 0.36))
		var a: float = clampf((reach - d) / (reach * 0.35), 0.0, 1.0) * lit * (0.8 if snowy else 0.9)
		_prints.set_instance_color(n, Color(col, a))
		_prints.set_instance_custom_data(n, Color(d * world.S, 0, 0, 0))
		n += 1
		k += 1
	# The gathering circle, toes inward.
	var mk = e.order_marker()
	if mk != null and total < reach + 400.0:
		var r: float = clampf(float(e.current_order().get("r", 200.0)) * 0.55, 90.0, 150.0)
		var rc: Color = Color("ffd98a") if hold else col
		for i in RING_N:
			var ang: float = TAU * float(i) / RING_N + float(e.time) * 0.15
			var off := Vector2.RIGHT.rotated(ang) * r
			_prints.set_instance_transform(n, _print_xf((mk as Vector2) + off, -off.normalized(), 0.42))
			_prints.set_instance_color(n, Color(rc, lit * (0.85 if snowy else 0.95)))
			_prints.set_instance_custom_data(n, Color(float(i) * 1.7, 0, 0, 0))
			n += 1
	_prints.visible_instance_count = n

## The alpha's real tracks: one print where each of her strides fell, from the hero's end of the trail to
## where she is now. Nothing lies where she has not been. The circle of prints shows once she is at the place.
func _lay_tracks(e, pts: PackedVector2Array, reach: float, lit: float) -> void:
	var snowy: bool = e.terrain.snowy
	var dark: bool = bool(look.get("dark", false))
	var col: Color = Color("27364f") if snowy else (Color("d9e6ff") if dark else Color("fff1cf"))
	var n := 0
	var last := pts.size() - 1
	var hp: Vector2 = e.hero.p
	for i in pts.size():
		if n >= PRINT_N:
			break
		var p: Vector2 = pts[i]
		var d: float = p.distance_to(hp)
		if d > reach:
			continue
		var dir: Vector2 = (pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]).normalized()
		var side := 1.0 if (int(absf(p.x) * 0.37 + absf(p.y) * 0.61) & 1) == 0 else -1.0
		_prints.set_instance_transform(n, _print_xf(p + dir.orthogonal() * side * 9.0, dir, 0.36))
		var a: float = clampf((reach - d) / (reach * 0.35), 0.0, 1.0) * lit * (0.8 if snowy else 0.9)
		_prints.set_instance_color(n, Color(col, a))
		_prints.set_instance_custom_data(n, Color(d * world.S, 0, 0, 0))
		n += 1
	var mk = e.order_marker()
	var al: Dictionary = e.alpha()
	if mk != null and not al.is_empty() and (al.p as Vector2).distance_to(mk) < 260.0 and (mk as Vector2).distance_to(hp) < reach:
		var hold: bool = str(e.current_order().get("k", "")) == "hold"
		var r: float = clampf(float(e.current_order().get("r", 200.0)) * 0.55, 90.0, 150.0)
		var rc: Color = Color("ffd98a") if hold else col
		for i in RING_N:
			var ang: float = TAU * float(i) / RING_N + float(e.time) * 0.15
			var off := Vector2.RIGHT.rotated(ang) * r
			_prints.set_instance_transform(n, _print_xf((mk as Vector2) + off, -off.normalized(), 0.42))
			_prints.set_instance_color(n, Color(rc, lit * (0.85 if snowy else 0.95)))
			_prints.set_instance_custom_data(n, Color(float(i) * 1.7, 0, 0, 0))
			n += 1
	_prints.visible_instance_count = n

## The plume: a ribbon of coloured air along the path, streaming toward the prey, thinning with
## distance; wisps curl up off it.
func _blow_plume(e, pts: PackedVector2Array, total: float, reach: float, lit: float) -> void:
	var col: Color = game.SCENT_COL.get(str(e.scent.kind), game.SCENT_COL.goal)
	var span := minf(reach, total)
	if span < 120.0:
		_plume.visible_instance_count = 0
		_ribbon_mi.visible = false
		return
	var t: float = e.time
	var strong := 0.7 + 0.3 * _sense
	# The ribbon: one flat band and one upright band through the same line, so it shows from any side.
	var step := 48.0
	var segs := int(ceil(span / step))
	var flat_v := PackedVector3Array()
	var up_v := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for i in segs + 1:
		var d := minf(float(i) * step, span)
		var pd: Array = _smooth(pts, d, total)
		var side: Vector2 = (pd[1] as Vector2).orthogonal()
		var a: float = smoothstep(50.0, 260.0, d) * clampf((reach - d) / (reach * 0.4), 0.0, 1.0)
		if total > reach:
			a *= smoothstep(0.0, 120.0, span - d)
		var c3: Vector3 = world.to3(pd[0], 0.62)
		var s3 := Vector3(side.x, 0.0, side.y) * 0.55
		flat_v.append(c3 - s3)
		flat_v.append(c3 + s3)
		up_v.append(c3 + Vector3(0, -0.3, 0))
		up_v.append(c3 + Vector3(0, 0.42, 0))
		uvs.append(Vector2(d * world.S, 0.0))
		uvs.append(Vector2(d * world.S, 1.0))
		cols.append(Color(1, 1, 1, a))
		cols.append(Color(1, 1, 1, a))
	_ribbon.clear_surfaces()
	for verts in [flat_v, up_v]:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_COLOR] = cols
		_ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
	_ribbon_mat.set_shader_parameter("tint", col)
	_ribbon_mat.set_shader_parameter("lit", lit * strong * 0.85)
	_ribbon_mi.visible = true
	var gap := span / PLUME_N
	for i in PLUME_N:
		var s := float(i) * 0.6180339
		s -= floor(s)
		var d := fposmod(float(i) * gap + t * 140.0, span)
		var pd: Array = _smooth(pts, d, total)
		var dir: Vector2 = pd[1]
		var sway := sin(t * 0.9 + s * 40.0) * (8.0 + 22.0 * s)
		var p: Vector2 = (pd[0] as Vector2) + dir.orthogonal() * sway
		var up := 0.7 + 0.5 * s + 0.2 * sin(t * 1.3 + s * 23.0)
		var size := 0.3 + 0.45 * s
		# Thin beside the wolf (it must not hide it), thin where it runs out.
		var a: float = smoothstep(60.0, 260.0, d) * clampf((reach - d) / (reach * 0.4), 0.0, 1.0)
		a *= smoothstep(0.0, 90.0, span - d) if total > reach else 1.0
		_plume.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(size * 1.3, size, 1.0)), world.to3(p, up)))
		_plume.set_instance_color(i, Color(col.lerp(Color.WHITE, 0.12 * s), a * lit * strong * 0.3))
		_plume.set_instance_custom_data(i, Color(s, 0, 0, 0))
	var n := PLUME_N
	# Where the smell comes from: a slow cloud turning over the animal (only when the plume reaches it).
	if total <= reach + 1.0:
		var to: Vector2 = e.scent.to
		for j in PUFF_N:
			var ang := TAU * float(j) / PUFF_N + t * 0.7
			var pulse := 0.5 + 0.5 * sin(t * 3.0 + j)
			_plume.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3(1.2, 1.2, 1.0) * (0.9 + 0.3 * pulse)),
				world.to3(to + Vector2.RIGHT.rotated(ang) * 46.0, 1.5 + 0.5 * sin(t * 1.1 + j * 1.3))))
			_plume.set_instance_color(n, Color(col.lerp(Color.WHITE, 0.2), lit * strong * 0.42))
			_plume.set_instance_custom_data(n, Color(float(j) * 0.37, 0, 0, 0))
			n += 1
	_plume.visible_instance_count = n

## Fresh scent behind every animal that walked: small puffs that rise and fade (bright only while Sense is on).
func _tick_trails(e) -> void:
	var n := 0
	if _sense > 0.02:
		var hp: Vector2 = e.hero.p
		for tq in e.trails:
			if n >= TRAIL_N:
				break
			if (tq[1] as Vector2).distance_to(hp) > 2600.0:
				continue
			var age: float = tq[2]
			var al: float = clampf(1.0 - age / 6.0, 0.0, 1.0) * _sense
			var size := 0.3 + age * 0.09
			_trail.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3(size, size, 1.0)), world.to3(tq[1], 0.35 + age * 0.16)))
			_trail.set_instance_color(n, Color(1.0, 0.86, 0.45, al * 0.5))
			_trail.set_instance_custom_data(n, Color(float(n) * 0.137, 0, 0, 0))
			n += 1
	_trail.visible_instance_count = n

## A real track pressed into snow (the game calls this as the wolves run).
func add_track(p: Vector2, dir: Vector2, size_m: float) -> void:
	if _tracks == null or dir.length() < 0.01:
		return
	_tracks.set_instance_transform(_track_i, _print_xf(p, dir.normalized(), size_m))
	_tracks.set_instance_color(_track_i, Color(0.2, 0.28, 0.42, 0.6))
	_tracks.set_instance_custom_data(_track_i, Color(float(game.engine.time), 0, 0, 0))
	_track_hi = maxi(_track_hi, _track_i + 1)
	_track_last = float(game.engine.time)
	_tracks.visible_instance_count = _track_hi
	_track_i = (_track_i + 1) % TRACK_N

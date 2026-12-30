extends Node3D

## Amazonia's effects (graphics round 2, 2026-12-29; were soft white dots and hoops): splashes with a torn
## crown of water, hits as a short star with flying sparks, chips of rock, clods and grass, rolling dust.
## aa_world.gd owns one of these; nothing here is read by the engine. No screen passes, few big see-through
## shapes (the owner's PC pays for those), everything frees itself.

## A sheet of water thrown up in a ring. UV.x = round it, UV.y = up. `age` 0..1.
const CROWN := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float age = 0.0;
uniform float high = 1.0;
uniform float wide = 0.5;
uniform float flare = 0.9;   // below 0 = draws together towards the top
uniform float seed = 0.0;
uniform vec4 light : source_color = vec4(1.0);
uniform vec4 body : source_color = vec4(0.4, 0.75, 0.75, 1.0);
#noise
void vertex() {
	float finger = textureLod(noise_tex, vec2(UV.x * 1.0 + seed, seed), 0.0).r;
	float rise = sin(3.14159 * pow(age, 0.55));
	float a = UV.x * 6.28318;
	float r = wide * (0.35 + 0.8 * sqrt(age)) * (1.0 + flare * UV.y * UV.y * (0.5 + age * (0.5 + finger)));
	VERTEX = vec3(cos(a) * r, UV.y * high * rise * (0.35 + 1.3 * finger), sin(a) * r);
}
void fragment() {
	float n = tx(vec2(UV.x * 2.0 + seed, UV.y * 0.45 - age * 0.5));
	float drops = tx(vec2(UV.x * 5.0 + seed, UV.y * 1.3 - age * 1.1));
	float torn = mix(0.2, 0.68, UV.y * 0.6 + age * 0.5);
	float a = smoothstep(torn, torn + 0.12, n * 0.6 + drops * 0.4);
	ALBEDO = mix(body.rgb, light.rgb, smoothstep(0.38, 0.6, drops) * 0.75 + 0.25 * UV.y * UV.y);
	ALPHA = a * (1.0 - smoothstep(0.6, 1.0, age)) * 0.92;
}
"""
## Foam running out over the water where something fell in.
const FOAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float age = 0.0;
uniform float seed = 0.0;
uniform vec4 light : source_color = vec4(1.0);
#noise
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float n = tx(UV * 1.4 + seed);
	float run = pow(age, 0.6);
	float w = 0.03 + 0.05 * age;
	float a = 0.0;
	for (int k = 0; k < 3; k++) {
		float at = run * (0.95 - 0.27 * float(k));
		a = max(a, (1.0 - smoothstep(0.0, w, abs(r - at + (n - 0.5) * 0.09))) * (0.9 - 0.25 * float(k)));
	}
	a *= smoothstep(0.38, 0.55, n + 0.12 * (1.0 - age));
	float froth = (1.0 - smoothstep(run * 0.35, run * 0.6 + 0.05, r)) * smoothstep(0.42 + age * 0.2, 0.55 + age * 0.2, n);
	ALBEDO = light.rgb;
	ALPHA = max(a, froth) * (1.0 - age) * (1.0 - smoothstep(0.85, 1.0, r));
}
"""
## A hit: a small white-hot heart, uneven rays and one thin ring, all in a card that faces you.
const STAR := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, blend_add, fog_disabled;
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float ring = 0.5;
uniform vec4 tone : source_color = vec4(1.0, 0.85, 0.5, 1.0);
#noise
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / 6.28318;
	float ray = tx(vec2(a * 3.0 + seed, seed)) * 0.6 + tx(vec2(a * 9.0 + seed, seed + 0.4)) * 0.4;
	float reach = smoothstep(0.42, 0.72, ray) * (0.35 + 0.9 * sqrt(age));
	float spokes = smoothstep(reach, reach * 0.25, r) * step(0.01, reach) * smoothstep(age * 0.7 - 0.1, age * 0.7 + 0.12, r);
	float heart = exp(-r * r * 110.0) * (1.0 - age);
	float at = 0.2 + 0.7 * pow(age, 0.45);
	float hoop = exp(-pow((r - at) / (0.012 + 0.03 * (1.0 - age)), 2.0)) * ring;
	float fade = (1.0 - age) * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = mix(tone.rgb, vec3(1.0), clamp(heart * 1.5 + spokes * 0.35, 0.0, 1.0)) * 1.3;
	ALPHA = clamp(heart * 1.2 + spokes * 0.85 + hoop * 0.45, 0.0, 1.0) * fade;
}
"""

const AaLand = preload("res://scripts/games/ancient_assassins/aa_land.gd")

var land: AaLand
var skull := false
var soft_tex: Texture2D
var dust_tex: Texture2D
var leaf_tex: Texture2D
var _crown: ArrayMesh
var _drop: SphereMesh
var _chip: PrismMesh
var _streak: BoxMesh
var foam_light := Color.WHITE  # what this mood does to white water
var foam_body := Color("5aa8a0")
var dust_light := Color.WHITE

func setup(p_land) -> void:
	land = p_land
	soft_tex = _make_soft_tex()
	dust_tex = _make_dust_tex()
	leaf_tex = _make_leaf_tex()
	_drop = SphereMesh.new()
	_drop.radius = 0.5
	_drop.height = 1.3
	_drop.radial_segments = 6
	_drop.rings = 3
	_chip = PrismMesh.new()
	_chip.size = Vector3(1.0, 0.7, 0.8)
	_chip.left_to_right = 0.3
	_streak = BoxMesh.new()
	_streak.size = Vector3(0.05, 1.0, 0.05)
	var g := AaLand.Geo.new()
	var segs := 26
	var rows := 5
	for i in rows:
		for k in segs:
			for e in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(k + e[0]) / segs
				var v := float(i + e[1]) / rows
				g.corner(Vector3(cos(u * TAU), v, sin(u * TAU)), Vector3.UP, Color.WHITE, Vector2(u, v))
	_crown = g.mesh()

## Draws one of everything, too small to see, so the first splash of a fight does not stop to build its shaders.
func warm(cam: Camera3D) -> void:
	var at := cam.global_position - cam.global_transform.basis.z * 3.0
	for made in [_card(CROWN, _crown, {}), _card(FOAM, _plane(1.0), {}), _card(STAR, _quad(1.0), {})]:
		made.position = at
		made.scale = Vector3.ONE * 0.002
		_free_in(made, 0.3)
	for m in [_mat(null, 0), _mat(dust_tex, 1), _mat(null, 2), _mat(soft_tex, 1)]:
		var mi := MeshInstance3D.new()
		mi.mesh = _drop
		mi.material_override = m
		add_child(mi)
		mi.position = at
		mi.scale = Vector3.ONE * 0.002
		_free_in(mi, 0.3)

# ---------- pictures ----------

## A soft round spot.
func _make_soft_tex() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)

## A billow of dust: lumpy, lit from above, thin at the rim.
func _make_dust_tex() -> Texture2D:
	var n := 72
	var thick := PackedFloat32Array()
	thick.resize(n * n)
	for y in n:
		for x in n:
			var p := Vector2(x, y) / (n - 1.0) * 2.0 - Vector2.ONE
			var lump: float = land.noise.get_noise_2d(p.x * 1.6 + 3.0, p.y * 1.6) * 0.6 + land.noise.get_noise_2d(p.x * 4.0, p.y * 4.0 + 8.0) * 0.3
			thick[y * n + x] = clampf(1.05 - p.length() * 1.25 + lump * 0.75, 0.0, 1.0)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var t := thick[y * n + x]
			var above := thick[maxi(y - 4, 0) * n + x]
			var lit := clampf(0.8 + (t - above) * 1.6, 0.55, 1.0)
			var rim := clampf((1.0 - Vector2(x, y).distance_to(Vector2.ONE * (n - 1) * 0.5) / (n * 0.5)) * 4.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(lit, lit, lit, smoothstep(0.05, 0.75, t) * rim))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## One leaf (or petal), for what drifts on the air.
func _make_leaf_tex() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for y in 32:
		for x in 32:
			var u := (y - 1.0) / 30.0
			var half := sin(clampf(u, 0.0, 1.0) * PI) * 9.0 * (1.15 - 0.5 * u)
			var d := absf(x - 15.5 - sin(u * 3.0) * 1.5)
			if d < half:
				var t := 0.72 if d < 1.0 else (1.0 if x > 15 else 0.86)
				img.set_pixel(x, y, Color(t, t, t, clampf(half - d, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------- building blocks ----------

## kind 0 = solid and unlit (sparks, drops), 1 = a picture that faces you, 2 = solid and lit (chips).
func _mat(tex: Texture2D, kind: int, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if kind == 2:
		m.roughness = 0.95
		return m
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if kind == 1:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true   # or every particle is a 1 m blob
		m.albedo_texture = tex
	return m

## Particles that go on (pollen, leaves, petals) or, through `throw`, happen once.
func particles(n: int, life: float, col: Color, smin: float, smax: float, tex: Texture2D = null) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = n
	ps.lifetime = life
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = _mat(tex if tex else soft_tex, 1)
	ps.mesh = q
	ps.color = col
	ps.scale_amount_min = smin
	ps.scale_amount_max = smax
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	ps.color_ramp = fade
	ps.local_coords = false
	return ps

## One burst. what: "dust" "drops" "sparks" "chips" "blades". vel / size = [least, most].
func _throw(what: String, p: Vector3, n: int, life: float, col: Color, vel: Array, spread: float, grav: float, size: Array, col2 = null) -> CPUParticles3D:
	var ps := particles(n, life, col, size[0], size[1])
	ps.one_shot = true
	ps.explosiveness = 0.95
	ps.direction = Vector3.UP
	ps.spread = spread
	ps.initial_velocity_min = vel[0]
	ps.initial_velocity_max = vel[1]
	ps.gravity = Vector3(0, grav, 0)
	ps.lifetime_randomness = 0.35
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	ps.color_ramp = fade
	if col2 != null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color((col2 as Color).r / maxf(col.r, 0.05), (col2 as Color).g / maxf(col.g, 0.05), (col2 as Color).b / maxf(col.b, 0.05)))
		ps.color_initial_ramp = g
	var shrink := Curve.new()
	match what:
		"dust":
			ps.mesh.material = _mat(dust_tex, 1)
			ps.angle_min = -180.0
			ps.angle_max = 180.0
			ps.angular_velocity_min = -35.0
			ps.angular_velocity_max = 35.0
			ps.damping_min = 1.5
			ps.damping_max = 3.5
			fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
			fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
			shrink.add_point(Vector2(0, 0.45))
			shrink.add_point(Vector2(1, 1.0))
		"drops", "sparks", "blades":
			var m: PrimitiveMesh = (_drop if what == "drops" else _streak).duplicate()
			m.material = _mat(null, 0, what == "sparks") if what != "blades" else _mat(null, 2)
			ps.mesh = m
			ps.particle_flag_align_y = true      # they point the way they fly
			shrink.add_point(Vector2(0, 1.0))
			shrink.add_point(Vector2(1, 0.25))
		"chips":
			var m: PrimitiveMesh = _chip.duplicate()
			m.material = _mat(null, 2)
			ps.mesh = m
			ps.particle_flag_align_y = true
			fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
			shrink.add_point(Vector2(0, 1.0))
			shrink.add_point(Vector2(0.75, 1.0))
			shrink.add_point(Vector2(1, 0.0))
	ps.scale_amount_curve = shrink
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.position = p
	add_child(ps)
	ps.emitting = true
	_free_in(ps, life + 0.4)
	return ps

func _free_in(n: Node, t: float) -> void:
	var tw := n.create_tween()
	tw.tween_interval(t)
	tw.tween_callback(n.queue_free)

func _quad(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	return q

func _plane(size: float) -> PlaneMesh:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * size
	return q

func _card(code: String, m: Mesh, params: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = land.mat(code, params)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## A card whose shader runs from age 0 to 1 and then goes.
func _play(mi: MeshInstance3D, p: Vector3, life: float, wait: float = 0.0) -> void:
	mi.position = p
	var tw := mi.create_tween()
	if wait > 0.0:
		mi.visible = false
		tw.tween_interval(wait)
		tw.tween_callback(mi.show)
	var m: ShaderMaterial = mi.material_override
	tw.tween_method(func(t: float) -> void: m.set_shader_parameter("age", t), 0.0, 1.0, life)
	tw.tween_callback(mi.queue_free)

func star(p: Vector3, tone: Color, size: float, life: float, ring: float = 0.5) -> void:
	_play(_card(STAR, _quad(size), {"tone": tone, "ring": ring, "seed": randf()}), p, life)

func _water(p: Vector3) -> void:
	var foot := Vector3(p.x, 0.0, p.z)
	var box := AABB(Vector3(-2, -0.5, -2), Vector3(4, 5, 4))
	for k in 2:      # a wide low crown, then the jet that springs up in its middle
		var mi := _card(CROWN, _crown, {"high": [0.75, 1.35][k], "wide": [0.6, 0.2][k], "flare": [1.1, -0.55][k], "seed": randf(), "light": foam_light, "body": foam_body})
		mi.custom_aabb = box
		_play(mi, foot, [0.75, 0.95][k], k * 0.1)
	var foam := _card(FOAM, _plane(5.5), {"seed": randf(), "light": foam_light})
	_play(foam, foot + Vector3(0, 0.05, 0), 2.2)
	_throw("drops", foot, 34, 0.95, foam_light, [3.0, 7.0], 24.0, -11.0, [0.025, 0.075])
	_throw("drops", foot, 16, 0.7, foam_light, [2.0, 4.0], 55.0, -9.8, [0.02, 0.05])
	_throw("dust", foot + Vector3(0, 0.35, 0), 7, 1.1, Color(foam_light, 0.35), [0.5, 1.6], 50.0, -0.4, [0.8, 1.5])

## What a throw does where it ends: water, ground, stone, hit (body), hit_head, ko.
func burst(p: Vector3, kind: String) -> void:
	var cyan := Color("29e6ff")
	var pink := Color("ff2bd6")
	var dust := Color("cdb48c") * dust_light if not skull else Color("4a3a90")
	match kind:
		"water":
			_water(p)
		"ground":
			_throw("dust", p + Vector3(0, 0.1, 0), 9, 1.3, Color(dust, 0.6), [0.7, 2.0], 70.0, -0.1, [0.5, 1.0])
			_throw("chips", p, 16, 0.8, Color("6a4a2e") if not skull else Color("3a2a78"), [1.8, 4.2], 42.0, -9.8, [0.03, 0.075], Color("9a7448") if not skull else cyan)
			_throw("blades", p, 12, 0.8, Color("6c9a34") if not skull else cyan, [1.5, 3.6], 50.0, -7.0, [0.06, 0.11])
		"stone":
			star(p, Color("ffd08a") if not skull else cyan, 0.9, 0.16, 0.0)
			_throw("sparks", p, 16, 0.4, Color("ffc46a") if not skull else cyan, [3.5, 8.0], 180.0, -7.0, [0.07, 0.17])
			_throw("chips", p, 16, 0.9, Color("a89a84") * dust_light if not skull else Color("5a3a98"), [1.5, 4.0], 110.0, -9.8, [0.035, 0.09], Color("6e6658"))
			_throw("dust", p, 8, 1.3, Color(Color("c4b8a2") * dust_light if not skull else Color("4a3a90"), 0.6), [0.5, 1.5], 120.0, 0.1, [0.5, 1.05])
		"hit_head":
			star(p, Color("ffb92e") if not skull else pink, 2.9, 0.34, 0.8)
			_throw("sparks", p, 34, 0.55, Color("ffc23c") if not skull else pink, [3.5, 8.5], 180.0, -5.0, [0.09, 0.22], Color("fff2c8"))
			_throw("dust", p, 5, 0.8, Color(dust, 0.35), [0.4, 1.2], 180.0, 0.2, [0.4, 0.7])
		"ko":
			_throw("dust", p, 16, 1.7, Color(dust, 0.55), [0.9, 2.6], 86.0, -0.1, [0.5, 1.1])
			_throw("blades", p, 14, 0.9, Color("6c9a34") if not skull else cyan, [1.2, 3.0], 60.0, -6.0, [0.06, 0.11])
		_:  # a body hit
			star(p, Color("fff0d0") if not skull else cyan, 2.1, 0.26, 0.55)
			_throw("sparks", p, 20, 0.45, Color("ffe2a8") if not skull else cyan, [2.5, 6.5], 180.0, -5.0, [0.07, 0.17])
			_throw("dust", p, 5, 0.7, Color(dust, 0.35), [0.4, 1.2], 180.0, 0.2, [0.35, 0.65])

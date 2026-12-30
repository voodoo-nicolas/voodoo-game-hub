extends Node3D

## Tank Clash's effects (graphics pass 2026-12-30; were a black ball in a see-through dome): bursts whose fire
## cools into lit smoke, muzzle blast, sparks, thrown earth and stones, dust that rolls out, craters with a raised
## lip, burning and smoking tanks, shells with a trail that hangs in the air. tank_clash_world.gd owns one of these;
## nothing here is read by the engine. Everything frees itself.

const Land = preload("res://scripts/games/tank_clash/tc_land.gd")

## A ball of smoke or fire on a card. The card is eaten away by noise as it ages; its light comes from a made-up
## round normal; `heat` is how much of it burns at the start, `cool` how fast that goes.
const PUFF := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 sun_col : source_color = vec4(1.0);
uniform vec4 sky_col : source_color = vec4(0.6, 0.7, 0.8, 1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec4 fire_a : source_color = vec4(1.0, 0.93, 0.62, 1.0);
uniform vec4 fire_b : source_color = vec4(1.0, 0.42, 0.06, 1.0);
uniform vec4 fire_c : source_color = vec4(0.42, 0.05, 0.01, 1.0);
uniform float heat = 0.0;
uniform float cool = 2.0;
uniform float wear = 1.0;      // how far the noise has eaten it by the end
uniform float thick = 1.0;
#noise
varying float age;
varying float seed;
varying vec3 sun_v;
varying vec2 turn;
varying float foot;      // 0 where the card dips into the ground, so it has no straight edge there
void vertex() {
	age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	seed = fract(float(INSTANCE_ID) * 0.618 + INSTANCE_CUSTOM.x * 0.37);
	float s = length(MODEL_MATRIX[0].xyz);
	float a = INSTANCE_CUSTOM.x + (seed - 0.5) * age * 1.4;
	turn = vec2(cos(a), sin(a));
	mat4 w = mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	vec2 q = vec2(VERTEX.x * turn.x - VERTEX.y * turn.y, VERTEX.x * turn.y + VERTEX.y * turn.x);
	VERTEX = vec3(q, 0.0);
	foot = ((w * vec4(q, 0.0, 1.0)).y - INSTANCE_CUSTOM.z) / (0.35 + s * 0.45);
	MODELVIEW_MATRIX = VIEW_MATRIX * w;
	sun_v = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	vec3 n = texture(noise_tex, UV * 0.42 + seed * vec2(3.7, 1.9) + vec2(0.0, age * 0.05)).rgb;
	float f = tx(UV * 1.15 - seed * vec2(1.3, 2.9) + vec2(age * 0.08, 0.0));
	float body = (1.0 - r) * 1.5 + (n.r - 0.5) * 1.5 + (f - 0.5) * 0.9;
	float cut = 0.18 + age * age * wear;
	float a = smoothstep(cut, cut + 0.3, body) * smoothstep(1.0, 0.86, r);
	vec2 slope = q * 0.85 + (n.gb - 0.5) * 1.6;
	slope = vec2(slope.x * turn.x + slope.y * turn.y, -slope.x * turn.y + slope.y * turn.x) * vec2(1.0, -1.0);
	vec3 nv = normalize(vec3(slope, 0.75));
	float lit = clamp(dot(nv, sun_v) * 0.65 + 0.4, 0.0, 1.0);
	vec3 col = COLOR.rgb * (sun_col.rgb * lit * 1.05 + sky_col.rgb * 0.5) * (0.72 + 0.5 * f);
	float h = clamp(heat * (1.0 - age * cool) + (body - 0.75) * 0.5 + (f - 0.5) * 1.25, 0.0, 1.0) * step(0.001, heat) * smoothstep(1.0 / max(cool, 0.01) + 0.12, 1.0 / max(cool, 0.01) - 0.15, age);
	vec3 fire = mix(fire_c.rgb, fire_b.rgb * 1.5, smoothstep(0.12, 0.45, h));
	fire = mix(fire, fire_a.rgb * 1.9, smoothstep(0.6, 1.0, h));
	col = mix(col, fire, smoothstep(0.02, 0.2, h));
	ALBEDO = col;
	ALPHA = a * COLOR.a * thick * smoothstep(-0.1, 1.0, foot);
}
"""
## A flash: a white heart, uneven rays, one thin ring, on a card that faces you. `ring` 0 = none.
const STAR := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float ring = 0.5;
uniform vec4 tone : source_color = vec4(1.0, 0.72, 0.35, 1.0);
#noise
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / 6.28318;
	float ray = tx(vec2(a * 3.0 + seed, seed)) * 0.6 + tx(vec2(a * 9.0 + seed, seed + 0.4)) * 0.4;
	float reach = smoothstep(0.4, 0.72, ray) * (0.45 + 0.8 * sqrt(age));
	float spokes = smoothstep(reach, reach * 0.2, r) * step(0.01, reach);
	float heart = exp(-r * r * 14.0);
	float at = 0.25 + 0.7 * pow(age, 0.45);
	float hoop = exp(-pow((r - at) / (0.012 + 0.03 * (1.0 - age)), 2.0)) * ring;
	float fade = pow(1.0 - age, 1.6) * (1.0 - smoothstep(0.8, 1.0, r));
	ALBEDO = mix(tone.rgb, vec3(1.0), clamp(heart * 1.2, 0.0, 1.0)) * 1.6;
	ALPHA = clamp(heart * 1.1 + spokes * 0.8 + hoop * 0.4, 0.0, 1.0) * fade;
}
"""
## The tongue of fire out of the barrel: crossed cards. UV.y 0 = the muzzle.
const TONGUE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;
uniform float age = 0.0;
uniform float seed = 0.0;
uniform vec4 tone : source_color = vec4(1.0, 0.5, 0.12, 1.0);
#noise
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float y = UV.y;
	float n = tx(vec2(UV.x * 0.8 + seed, y * 0.7 - age * 0.9)) - 0.5;
	float wide = (0.22 + 0.75 * sqrt(y)) * (1.0 - y * 0.75);
	float b = smoothstep(wide, wide * 0.15, x + n * 0.9) * smoothstep(1.0, 0.35, y + n * 0.8);
	ALBEDO = mix(tone.rgb, vec3(1.0, 0.95, 0.75), smoothstep(0.35, 0.9, b)) * 1.8;
	ALPHA = b * (1.0 - age);
}
"""
## The mark a shell leaves: a black pit, a raised lip of fresh earth, soot thrown out in rays.
const CRATER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, depth_draw_never;
uniform vec4 earth : source_color;
uniform float seed = 0.0;
uniform float hot = 1.0;
uniform vec4 ember : source_color = vec4(1.0, 0.3, 0.04, 1.0);
#noise
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / 6.28318;
	float n = tx(q * 0.42 + seed);
	vec3 f = texture(noise_tex, q * 1.1 + seed).rgb;
	float ray = tx(vec2(a * 2.0 + seed, r * 0.12 + seed)) * 0.6 + tx(vec2(a * 6.0, r * 0.2 + seed)) * 0.4;
	float e = r + (n - 0.5) * 0.18;
	float pit = smoothstep(0.42, 0.24, e);
	float lip = smoothstep(0.3, 0.4, e) * smoothstep(0.62, 0.46, e);
	float soot = smoothstep(0.36 + ray * 0.95, 0.12 + ray * 0.6, r);
	vec3 col = earth.rgb * (0.4 + 0.5 * f.r);
	col = mix(col, earth.rgb * vec3(1.15, 1.05, 0.95) * (0.55 + 0.9 * f.r), lip);
	col = mix(col, vec3(0.022, 0.018, 0.015) * (0.6 + f.r), pit * 0.93);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((f.g - 0.5), 0.0, (f.b - 0.5), 0.0)).xyz * 1.5);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	ALPHA = clamp(max(max(pit, lip * 0.95), soot * 0.75), 0.0, 1.0) * smoothstep(1.0, 0.8, r);
	EMISSION = ember.rgb * hot * smoothstep(0.35, 0.1, e) * smoothstep(0.54, 0.68, f.r) * 0.9;
}
"""
## Trails: UV.x across, corner alpha along.
const TRAIL := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#noise
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float n = tx(vec2(UV.x * 0.35, UV.y * 0.09));
	float core = COLOR.a;
	ALBEDO = COLOR.rgb;
	ALPHA = clamp(smoothstep(1.0, 0.1, x + (n - 0.5) * 1.3) * core, 0.0, 1.0);
}
"""

var land
var few := false
var skull := false
var _soft: ImageTexture
var _chip: ArrayMesh
var _quad: QuadMesh
var _tongue: ArrayMesh
var craters: Array = []
var _cards: Array = []       # [node, age, life, shader value]
var _temp: Array = []        # [node, seconds left]
var _lights: Array = []      # [light, age, life, energy]

func setup(p_land) -> void:
	land = p_land
	few = land.few
	_quad = QuadMesh.new()
	_quad.size = Vector2(2, 2)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - Vector2(x - 15.5, y - 15.5).length() / 15.5, 0.0, 1.0), 1.8)))
	_soft = ImageTexture.create_from_image(img)
	var g = Land.Geo.new()
	for k in 2:
		var u := Vector3(1, 0, 0) if k == 0 else Vector3(0, 1, 0)
		for e in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			g.corner(u * float(e[0]) + Vector3(0, 0, float(e[1])), Vector3.UP, Color.WHITE, Vector2(e[0] * 0.5 + 0.5, e[1]))
	_tongue = g.mesh()
	_chip = land.boulder(2)

## A new valley: old marks go.
func clear() -> void:
	for c in craters:
		if is_instance_valid(c):
			c.queue_free()
	craters.clear()
	for list in [_cards, _temp, _lights]:      # and the smoke of the last fight
		for e in list:
			if is_instance_valid(e[0]):
				e[0].queue_free()
		list.clear()

func _process(delta: float) -> void:
	for c in _cards:
		c[1] += delta
		if is_instance_valid(c[0]):
			c[3].set_shader_parameter("age", clampf(c[1] / c[2], 0.0, 1.0))
			if c[1] >= c[2]:
				c[0].queue_free()
	_cards = _cards.filter(func(c): return c[1] < c[2])
	for t in _temp:
		t[1] -= delta
		if t[1] <= 0.0 and is_instance_valid(t[0]):
			t[0].queue_free()
	_temp = _temp.filter(func(t): return t[1] > 0.0)
	for l in _lights:
		l[1] += delta
		var k: float = clampf(l[1] / l[2], 0.0, 1.0)
		if is_instance_valid(l[0]):
			l[0].light_energy = l[3] * (1.0 - k) * (1.0 - k)
			if k >= 1.0:
				l[0].queue_free()
	_lights = _lights.filter(func(l): return l[1] < l[2])
	for c in craters:
		var hot: float = c.get_meta("hot")
		if hot > 0.0:
			hot = maxf(0.0, hot - delta * 0.14)
			c.set_meta("hot", hot)
			(c.material_override as ShaderMaterial).set_shader_parameter("hot", hot)

# ---------- building blocks ----------

func _puff_mat(o: Dictionary) -> ShaderMaterial:
	var key := "puff%s_%s_%s_%s" % [o.get("heat", 0.0), o.get("cool", 2.0), o.get("wear", 1.0), o.get("thick", 1.0)]
	if not land.mats.has(key):
		var p := {"sun_dir": land.to_sun(), "sun_col": (land.mood.sun as Color) * float(land.mood.smoke_light), "sky_col": land.mood.tree_sky,
			"heat": o.get("heat", 0.0), "cool": o.get("cool", 2.0), "wear": o.get("wear", 1.0), "thick": o.get("thick", 1.0)}
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			p["fire_a"] = Color(1.0, 0.74, 0.24)      # the web renderer clips bright colours to white
		if skull:
			p.merge({"fire_a": Color(0.85, 1.0, 0.95), "fire_b": Color(0.1, 0.95, 0.6), "fire_c": Color(0.3, 0.02, 0.5)}, true)
		land.mats[key] = land.mat(PUFF, p)
		if o.get("first", false):
			(land.mats[key] as Material).render_priority = 1   # the fire in front of its own smoke
	return land.mats[key]

## Smoke, fire, dust: "n", "life", "vel" [min, max], "spread", "dir", "size" [min, max], "grow" (end / start),
## "col" [at first, at last], "heat", "cool", "wear", "thick", "damp", "grav", "ball" (radius it starts in), "box",
## "flat" (0..1: sprayed level), "even" (0 = all at once .. 1 = steadily), "stay" (goes on until stopped).
func puff(at: Vector3, o: Dictionary, parent: Node3D = self) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = not o.get("stay", false)
	p.amount = maxi(2, int(float(o.get("n", 10)) * (0.6 if few else 1.0)))
	p.lifetime = float(o.get("life", 1.0))
	p.lifetime_randomness = 0.35
	p.explosiveness = 1.0 - float(o.get("even", 0.0))
	p.local_coords = false
	p.direction = o.get("dir", Vector3.UP)
	p.spread = float(o.get("spread", 45.0))
	p.flatness = float(o.get("flat", 0.0))
	var v: Array = o.get("vel", [1.0, 3.0])
	p.initial_velocity_min = v[0]
	p.initial_velocity_max = v[1]
	p.damping_min = float(o.get("damp", 0.0)) * 0.7
	p.damping_max = float(o.get("damp", 0.0))
	p.gravity = o.get("grav", Vector3.ZERO)
	if o.has("ball"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = o.ball
	elif o.has("box"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = o.box
	var s: Array = o.get("size", [0.5, 1.0])
	p.scale_amount_min = s[0]
	p.scale_amount_max = s[1]
	var grow := float(o.get("grow", 2.0))
	var cv := Curve.new()
	cv.max_value = maxf(1.0, grow)
	cv.add_point(Vector2(0, 0.35), 0.0, 4.0)
	cv.add_point(Vector2(0.25, lerpf(1.0, grow, 0.35)))
	cv.add_point(Vector2(1, grow))
	p.scale_amount_curve = cv
	p.angle_min = 0.0
	p.angle_max = 360.0
	var cols: Array = o.get("col", [Color.GRAY, Color.GRAY])
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.06 if o.get("stay", false) else 0.01, 0.6, 1.0])
	var c0: Color = cols[0]
	var c1: Color = cols[1]
	gr.colors = PackedColorArray([Color(c0, 0.0), c0, c0.lerp(c1, 0.6), Color(c1, 0.0)])
	p.color_ramp = gr
	# The height of the ground travels in the particle's picture number, which the shader does not need.
	var floor_y: float = land.ground(at.x, at.z) if parent == self else -999.0
	p.anim_offset_min = floor_y
	p.anim_offset_max = floor_y
	p.mesh = _quad
	p.material_override = _puff_mat(o)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	if o.get("stay", false):
		p.emitting = false
		p.visible = false       # a new one runs a first round even when stopped: hidden until switched on
	parent.add_child(p)
	if o.get("stay", false):
		p.emitting = false
	else:
		p.emitting = true
		_temp.append([p, p.lifetime * 1.4 + 0.3])
	return p

## Sparks: bright streaks that fall. `up` = the way they fly.
func sparks(at: Vector3, n: int, speed: Array, spread: float, up: Vector3 = Vector3.UP, life := 1.0, size := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = maxi(3, int(n * (0.6 if few else 1.0)))
	p.lifetime = life
	p.lifetime_randomness = 0.6
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = up
	p.spread = spread
	p.initial_velocity_min = speed[0]
	p.initial_velocity_max = speed[1]
	p.gravity = Vector3(0, -13, 0)
	p.damping_min = 0.5
	p.damping_max = 2.5
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.5 * size
	p.scale_amount_max = 1.2 * size
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1))
	cv.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = cv
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gr.colors = PackedColorArray([Color(1, 0.95, 0.75), Color(1.0, 0.55, 0.12), Color(0.7, 0.1, 0.0, 0.0)]) if not skull else PackedColorArray([Color(0.9, 1, 1), Color(0.2, 1.0, 0.7), Color(0.6, 0.1, 1.0, 0.0)])
	p.color_ramp = gr
	if not land.mats.has("spark"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _soft
		m.albedo_color = Color(1.6, 1.6, 1.6)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		land.mats["spark"] = m
	if not land.mats.has("spark_mesh"):
		var g = Land.Geo.new()          # a streak seen from any side: two crossed cards
		for u in [Vector3(0.05, 0, 0), Vector3(0, 0, 0.05)]:
			for e in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
				g.corner(u * float(e[0]) + Vector3(0, 0.38 * float(e[1]), 0), Vector3.UP, Color.WHITE, Vector2(e[0] * 0.5 + 0.5, e[1] * 0.5 + 0.5))
		land.mats["spark_mesh"] = g.mesh()
	p.mesh = land.mats["spark_mesh"]
	p.material_override = land.mats["spark"]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	add_child(p)
	p.emitting = true
	_temp.append([p, life * 1.4 + 0.2])

## Lumps of something thrown up: earth, stone, bits of armour.
func lumps(at: Vector3, n: int, col: Color, speed: Array, spread: float, size: Array, life := 1.9) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = maxi(3, int(n * (0.6 if few else 1.0)))
	p.lifetime = life
	p.lifetime_randomness = 0.3
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed[0]
	p.initial_velocity_max = speed[1]
	p.gravity = Vector3(0, -15, 0)
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -500.0
	p.angular_velocity_max = 500.0
	p.scale_amount_min = size[0]
	p.scale_amount_max = size[1]
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1))
	cv.add_point(Vector2(0.85, 0.9))
	cv.add_point(Vector2(1, 0))
	p.scale_amount_curve = cv
	var key := "lump" + col.to_html()
	if not land.mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 1.0
		land.mats[key] = m
	p.mesh = _chip
	p.material_override = land.mats[key]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	add_child(p)
	p.emitting = true
	_temp.append([p, life * 1.3 + 0.2])

func flash(at: Vector3, size: float, life: float, tone: Color, ring := 0.5) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	var m: ShaderMaterial = land.mat(STAR, {"seed": randf(), "ring": ring, "tone": tone})
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.scale = Vector3.ONE * size
	add_child(mi)
	_cards.append([mi, 0.0, life, m])

func light(at: Vector3, reach: float, energy: float, life: float, col: Color) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = reach
	l.light_energy = energy
	l.position = at
	add_child(l)
	_lights.append([l, 0.0, life, energy])

func _hot() -> Color:
	return Color(1.0, 0.62, 0.26) if not skull else Color(0.2, 1.0, 0.65)

# ---------- what happens ----------

## The gun fires from `mp` towards `way`; `foot` = the ground under the tank.
func muzzle(mp: Vector3, way: Vector3, foot: Vector3, wind: Vector3) -> void:
	var tone := _hot()
	flash(mp + way * 0.35, 1.7, 0.13, tone, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _tongue
	var m: ShaderMaterial = land.mat(TONGUE, {"seed": randf(), "tone": tone.darkened(0.12)})
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.look_at_from_position(mp, mp + way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT, true)
	mi.scale = Vector3(0.75, 0.75, 2.9)
	_cards.append([mi, 0.0, 0.16, m])
	var side := way.cross(Vector3.UP).normalized()
	for s in [-1.0, 1.0]:          # out of the slots of the muzzle brake
		puff(mp + side * s * 0.2, {"n": 6, "life": 0.9, "dir": (side * s - way * 0.25).normalized(), "spread": 16.0, "vel": [4.0, 9.0], "damp": 9.0,
			"size": [0.25, 0.5], "grow": 2.6, "heat": 0.7, "cool": 9.0, "col": [Color(0.72, 0.69, 0.65, 0.7), Color(0.75, 0.73, 0.7, 0.4)], "grav": wind * 0.6 + Vector3(0, 0.5, 0)})
	puff(mp, {"n": 12, "life": 1.9, "dir": way, "spread": 13.0, "vel": [3.0, 14.0], "damp": 9.0, "size": [0.35, 0.8], "grow": 2.7, "heat": 0.9, "cool": 11.0,
		"col": [Color(0.7, 0.68, 0.64, 0.75), Color(0.78, 0.76, 0.73, 0.4)], "grav": wind * 0.7 + Vector3(0, 0.5, 0)})
	sparks(mp, 12, [9.0, 24.0], 14.0, way, 0.5, 0.7)
	var dust: Color = (land.mood.dirt as Color).lightened(0.3)
	puff(foot + Vector3(0, 0.25, 0), {"n": 18, "life": 1.7, "dir": Vector3.UP, "spread": 88.0, "flat": 0.6, "vel": [1.5, 4.5], "damp": 3.0, "box": Vector3(1.6, 0.05, 1.9),
		"size": [0.35, 0.75], "grow": 2.6, "col": [Color(dust, 0.5), Color(dust, 0.25)], "grav": wind * 0.6})
	light(mp + way * 0.6, 13.0, 6.0, 0.16, tone)

## A shell bursts. `what`: "earth", "rock" or "steel" (it hit a tank); `size` 1 = an ordinary shell.
func burst(p: Vector3, size: float, what: String, wind: Vector3) -> void:
	var tone := _hot()
	var dirt: Color = land.mood.dirt
	flash(p + Vector3(0, 0.7 * size, 0), 4.2 * size, 0.24, tone, 0.45)
	light(p + Vector3(0, 1.4, 0), 19.0 * size, 9.0, 0.5, tone)
	# Fire that rolls up and turns to smoke.
	puff(p + Vector3(0, 0.6 * size, 0), {"n": 16 * size, "life": 1.5, "spread": 75.0, "vel": [1.5, 6.5 * size], "damp": 5.5, "ball": 0.55 * size, "size": [0.7 * size, 1.35 * size],
		"grow": 1.75, "heat": 1.25, "cool": 1.6, "wear": 1.15, "first": true, "col": [Color(0.17, 0.15, 0.135, 0.95), Color(0.3, 0.28, 0.26, 0.6)], "grav": Vector3(0, 2.6, 0) + wind * 0.5})
	# The column that stays in the air.
	puff(p + Vector3(0, 0.9 * size, 0), {"n": 15 * size, "life": 4.4, "spread": 14.0, "vel": [1.8, 4.6 * size], "damp": 1.0, "even": 0.35, "ball": 0.5 * size, "size": [0.75 * size, 1.3 * size],
		"grow": 2.5, "heat": 1.0, "cool": 5.0, "wear": 1.0, "col": [Color(0.13, 0.12, 0.11, 0.85), Color(0.44, 0.42, 0.4, 0.4)], "grav": Vector3(0, 0.45, 0) + wind * 0.9})
	if what == "earth":
		var wet := dirt.darkened(0.35)
		# Earth goes up in a sheaf, falls back, and dust rolls out along the ground.
		puff(p, {"n": 22 * size, "life": 1.25, "spread": 24.0, "vel": [6.0 * size, 15.0 * size], "damp": 4.0, "size": [0.3, 0.75 * size], "grow": 1.9, "wear": 1.25,
			"col": [Color(wet, 0.95), Color(dirt, 0.7)], "grav": Vector3(0, -13, 0)})
		lumps(p + Vector3(0, 0.2, 0), int(26 * size), wet, [5.0, 14.0 * size], 42.0, [0.04, 0.13 * size])
	elif what == "rock":
		lumps(p, int(30 * size), (land.mood.rock as Color).darkened(0.1), [4.0, 12.0 * size], 75.0, [0.05, 0.17 * size])
		sparks(p, 16, [5.0, 14.0], 85.0, Vector3.UP, 0.7)
	else:
		lumps(p, 14, Color(0.09, 0.09, 0.1), [5.0, 13.0], 70.0, [0.05, 0.16])
		sparks(p, 60, [7.0, 21.0], 85.0, Vector3.UP, 1.2, 1.15)
	sparks(p + Vector3(0, 0.3, 0), int(26 * size), [8.0, 19.0 * size], 62.0)
	var dust := dirt.lightened(0.28)
	puff(p + Vector3(0, 0.25, 0), {"n": 18 * size, "life": 2.3, "spread": 89.0, "flat": 0.93, "vel": [5.0, 11.0 * size], "damp": 6.5, "size": [0.5 * size, 1.0 * size], "grow": 2.4,
		"col": [Color(dust, 0.62), Color(dust, 0.25)], "grav": Vector3(0, 0.25, 0) + wind * 0.6})

## The pit, laid over the ground, with a thread of smoke for a while.
func crater(p: Vector3, size: float, wind: Vector3) -> void:
	var g = Land.Geo.new()
	var rad := 3.0 * size
	var rings := [0.0, 0.16, 0.3, 0.42, 0.55, 0.75, 1.0]
	var segs := 18
	var pts: Array = []
	for i in rings.size():
		var row := PackedVector3Array()
		var u: float = rings[i]
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var x := cos(a) * u * rad
			var z := sin(a) * u * rad
			var lip: float = exp(-pow((u - 0.43) / 0.11, 2.0)) * 0.2 * size * (0.75 + 0.5 * land.noise.get_noise_2d(x * 1.4 + p.x, z * 1.4 + p.z))
			row.append(Vector3(x, land.ground(p.x + x, p.z + z) - p.y + 0.05 + lip, z))
		pts.append(row)
	for i in rings.size() - 1:
		for j in segs:
			for tri in [[[i, j], [i, j + 1], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i + 1, j]]]:
				var a: Vector3 = pts[tri[0][0]][tri[0][1]]
				var b: Vector3 = pts[tri[1][0]][tri[1][1]]
				var c: Vector3 = pts[tri[2][0]][tri[2][1]]
				var nm := (c - a).cross(b - a)
				if nm.length_squared() < 1e-10:
					continue
				var order := [a, b, c] if nm.y > 0.0 else [a, c, b]
				for q in order:
					var up := Vector3(-q.x, 0, -q.z).normalized() * (0.8 if Vector2(q.x, q.z).length() < 0.4 * rad else -0.5) * (0.0 if Vector2(q.x, q.z).length() > 0.7 * rad else 1.0) + Vector3.UP
					g.corner(q, up.normalized(), Color.WHITE, Vector2(q.x, q.z) / rad * 0.5 + Vector2(0.5, 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = g.mesh()
	mi.material_override = land.mat(CRATER, {"earth": land.mood.dirt, "seed": randf(), "ember": Color(1.0, 0.3, 0.04) if not skull else Color(0.1, 1.0, 0.6)})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("hot", 1.0)
	mi.position = p
	add_child(mi)
	craters.append(mi)
	if craters.size() > 18:
		(craters.pop_front() as Node).queue_free()
	puff(p + Vector3(0, 0.15, 0), {"n": 11, "life": 4.5, "even": 0.95, "spread": 10.0, "vel": [0.5, 1.1], "ball": 0.4 * size, "size": [0.2, 0.42], "grow": 3.0,
		"col": [Color(0.3, 0.28, 0.27, 0.45), Color(0.5, 0.48, 0.46, 0.2)], "grav": Vector3(0, 0.25, 0) + wind * 0.8})

## [smoke, fire] of a hurt tank, off until told.
func damage(parent: Node3D, at: Vector3) -> Array:
	var s := puff(at, {"stay": true, "n": 16, "life": 3.0, "even": 1.0, "spread": 12.0, "vel": [1.1, 2.1], "ball": 0.18, "size": [0.24, 0.42], "grow": 3.4,
		"col": [Color(0.1, 0.09, 0.085, 0.8), Color(0.33, 0.31, 0.3, 0.35)], "grav": Vector3(0, 0.35, 0)}, parent)
	var f := puff(at - Vector3(0, 0.12, 0), {"stay": true, "n": 16, "life": 0.95, "even": 1.0, "spread": 14.0, "vel": [0.9, 2.0], "box": Vector3(0.32, 0.02, 0.32), "size": [0.2, 0.42], "grow": 1.0,
		"heat": 0.6, "cool": 0.95, "wear": 1.3, "col": [Color(0.12, 0.1, 0.09, 0.9), Color(0.12, 0.1, 0.09, 0.5)], "grav": Vector3(0, 1.4, 0)}, parent)
	return [s, f]

## The big fire of a wreck and its black column.
func blaze(parent: Node3D, at: Vector3) -> Array:
	var s := puff(at + Vector3(0, 0.7, 0), {"stay": true, "n": 18, "life": 4.2, "even": 1.0, "spread": 9.0, "vel": [1.6, 2.8], "ball": 0.4, "size": [0.45, 0.8], "grow": 3.2,
		"col": [Color(0.06, 0.055, 0.05, 0.85), Color(0.27, 0.25, 0.24, 0.35)], "grav": Vector3(0, 0.4, 0)}, parent)
	var f := puff(at, {"stay": true, "n": 20, "life": 1.1, "even": 1.0, "spread": 12.0, "vel": [1.2, 2.9], "box": Vector3(0.75, 0.05, 0.75), "size": [0.38, 0.75], "grow": 0.9,
		"heat": 0.6, "cool": 0.95, "wear": 1.3, "col": [Color(0.1, 0.085, 0.08, 0.9), Color(0.1, 0.085, 0.08, 0.5)], "grav": Vector3(0, 1.8, 0)}, parent)
	return [s, f]

## Draws each kind once, tiny, in front of the camera, so the first shot does not wait for its shaders.
func warm(at: Vector3) -> void:
	puff(at, {"n": 2, "life": 0.3, "vel": [0.0, 0.0], "size": [0.004, 0.005], "heat": 1.0, "col": [Color(0.5, 0.5, 0.5, 0.02), Color(0.5, 0.5, 0.5, 0.02)]})
	sparks(at, 3, [0.0, 0.01], 10.0, Vector3.UP, 0.3, 0.004)
	lumps(at, 3, land.mood.dirt, [0.0, 0.01], 10.0, [0.001, 0.002], 0.3)
	flash(at, 0.004, 0.3, _hot())
	light(at, 0.5, 0.05, 0.3, _hot())
	var mi := MeshInstance3D.new()
	mi.mesh = _tongue
	var m: ShaderMaterial = land.mat(TONGUE)
	mi.material_override = m
	mi.position = at
	mi.scale = Vector3.ONE * 0.004
	add_child(mi)
	_cards.append([mi, 0.0, 0.3, m])
	var pit := MeshInstance3D.new()
	pit.mesh = _quad
	var pm: ShaderMaterial = land.mat(CRATER, {"earth": land.mood.dirt})
	pit.material_override = pm
	pit.position = at
	pit.scale = Vector3.ONE * 0.004
	add_child(pit)
	_temp.append([pit, 0.3])

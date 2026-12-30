extends Node3D

## Beached 2: the campfire in 3D. A stone pit (Kenney Survival Kit, CC0), flames and smoke as particles,
## and a real flickering light that reaches the sand, the palms and the castaway at night.
## The world feeds it the engine's fire state every frame (`state`, `level`, `night`, `wind`).

const LIGHT_COLOR := Color("ffb35a")
const PIT := "res://games/beached2/models/ksurv/campfire-pit.glb"
const FLICKER := 0.08

var level := 1.0          # 0..1 fuel
var state := "lit"        # lit / embers / dead
var night := 0.0          # 0 day .. 1 night
var wind := 0.0
var _t := 0.0
var _noise := FastNoiseLite.new()
var _light: OmniLight3D
var _flames: CPUParticles3D
var _sparks: CPUParticles3D
var _smoke: CPUParticles3D
var _embers: MeshInstance3D

func _ready() -> void:
	_noise.seed = randi()
	if ResourceLoader.exists(PIT):
		var pit: Node3D = load(PIT).instantiate()
		var World = load("res://scripts/games/beached2/beached2_world.gd")
		add_child(World._fit(pit, -1.3))
	_embers = MeshInstance3D.new()
	var em := CylinderMesh.new()
	em.top_radius = 0.34
	em.bottom_radius = 0.34
	em.height = 0.04
	_embers.mesh = em
	_embers.position.y = 0.12
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color(0.15, 0.05, 0.02)
	emat.emission_enabled = true
	emat.emission = Color(1.0, 0.35, 0.08)
	_embers.material_override = emat
	add_child(_embers)
	# tongues of flame, wide at the foot and torn at the tip (2026-12-30: they were round blobs of light)
	_flames = _particles(22, 0.75, Vector2(0.42, 0.78), true)
	((_flames.mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = _tongue()
	_flames.direction = Vector3.UP
	_flames.spread = 9.0
	_flames.initial_velocity_min = 0.55
	_flames.initial_velocity_max = 1.25
	_flames.gravity = Vector3(0, 0.8, 0)
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flames.emission_sphere_radius = 0.2
	var fr := Gradient.new()
	fr.set_color(0, Color(1.0, 0.72, 0.26, 0.0))
	fr.set_color(1, Color(0.75, 0.08, 0.01, 0.0))
	fr.add_point(0.12, Color(1.0, 0.70, 0.26, 0.75))
	fr.add_point(0.50, Color(1.0, 0.36, 0.06, 0.60))
	_flames.color_ramp = fr
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1.0))
	sc.add_point(Vector2(1, 0.25))
	_flames.scale_amount_curve = sc
	_flames.position.y = 0.42
	_sparks = _particles(8, 1.4, Vector2(0.04, 0.04), true)
	_sparks.direction = Vector3.UP
	_sparks.spread = 25.0
	_sparks.initial_velocity_min = 1.2
	_sparks.initial_velocity_max = 2.6
	_sparks.gravity = Vector3(0, 0.4, 0)
	_sparks.color = Color(1.0, 0.8, 0.4)
	_sparks.position.y = 0.4
	_smoke = _particles(14, 3.2, Vector2(0.5, 0.5), false)
	(_smoke.mesh as QuadMesh).material = puff_material()
	_smoke.direction = Vector3.UP
	_smoke.spread = 10.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.0
	_smoke.gravity = Vector3(0, 0.25, 0)
	var sr := Gradient.new()
	sr.set_color(0, Color(0.5, 0.5, 0.5, 0.0))
	sr.set_color(1, Color(0.7, 0.7, 0.7, 0.0))
	sr.add_point(0.2, Color(0.55, 0.55, 0.55, 0.28))
	_smoke.color_ramp = sr
	var gc := Curve.new()
	gc.add_point(Vector2(0, 0.5))
	gc.add_point(Vector2(1, 1.6))
	_smoke.scale_amount_curve = gc
	_smoke.position.y = 0.9
	_light = OmniLight3D.new()
	_light.light_color = LIGHT_COLOR
	_light.omni_range = 10.0
	_light.omni_attenuation = 1.3
	_light.position.y = 0.9
	_light.shadow_enabled = false
	add_child(_light)

## Smoke and dust: a soft round puff facing the camera, as big as its particle says. A new particle spends its first
## frame full size and solid black (the engine fills its colour in a frame later): a black ball blinked over the
## fire. Black particles are folded away here.
const PUFF_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz) * step(0.01, COLOR.r + COLOR.g + COLOR.b);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.1, 1.0, d));
}
"""
static var _puff: ShaderMaterial
static func puff_material() -> ShaderMaterial:
	if _puff == null:
		_puff = ShaderMaterial.new()
		_puff.shader = Shader.new()
		_puff.shader.code = PUFF_SHADER
	return _puff

static var _tongue_tex: ImageTexture
## A flame painted once: bright and round at the foot, narrowing to a torn, bent tip.
static func _tongue() -> ImageTexture:
	if _tongue_tex == null:
		var w := 32
		var h := 64
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			var t := 1.0 - (y + 0.5) / h      # 0 foot .. 1 tip
			var half := 0.92 * pow(sin(PI * pow(t, 0.55)), 0.9) * (1.0 - 0.35 * t)
			var bend := 0.16 * sin(t * 5.5) * t
			for x in w:
				var d := absf((x + 0.5) / w * 2.0 - 1.0 - bend) / maxf(half, 0.001)
				var v := clampf(1.0 - d, 0.0, 1.0)
				v = v * v * (3.0 - 2.0 * v) * smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.75, 1.0, t))
				img.set_pixel(x, y, Color(1.0, 1.0, 0.75 + 0.25 * v, v))
		_tongue_tex = ImageTexture.create_from_image(img)
	return _tongue_tex

func _particles(amount: int, life: float, size: Vector2, additive: bool) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = amount
	c.lifetime = life
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var g := GradientTexture2D.new()      # a soft round dot
	g.width = 32
	g.height = 32
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr
	m.albedo_texture = g
	q.material = m
	c.mesh = q
	add_child(c)
	return c

func _process(dt: float) -> void:
	_t += dt
	var lit := state == "lit"
	_flames.emitting = lit
	_sparks.emitting = lit
	_smoke.emitting = state != "dead"
	_flames.scale = Vector3.ONE * lerpf(0.55, 1.15, level)
	_flames.gravity = Vector3(wind * 1.2, 0.8, 0)
	_smoke.gravity = Vector3(wind * 1.6, 0.25, 0)
	_embers.visible = state != "dead"
	(_embers.material_override as StandardMaterial3D).emission_energy_multiplier = 2.2 if lit else 0.9
	_light.light_energy = glow_energy() * 3.2
	_light.omni_range = glow_radius()
	_light.position.x = _noise.get_noise_1d(_t * 12.0) * 0.08

## How bright the fire's light is right now (0..1.2).
func glow_energy() -> float:
	var flick := 1.0 + _noise.get_noise_1d(_t * 10.0) * FLICKER * 1.6
	var base := 0.0
	if state == "lit":
		base = lerpf(0.25, 1.0, night) * lerpf(0.45, 1.0, level)
	elif state == "embers":
		base = lerpf(0.05, 0.3, night)
	return clampf(base * flick, 0.0, 1.2)

## How far it reaches, in metres.
func glow_radius() -> float:
	return lerpf(6.0, 11.0, level) * (1.0 + _noise.get_noise_1d(_t * 7.0 + 30.0) * FLICKER)

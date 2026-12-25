extends Node3D

## Deadly Divas: what makes a place feel alive (owner 2026-12-25: "more detail, grass, bushes, small
## critters, clouds, dust, lighting effects"). Built for one place by sniper_shot_world.gd under its stage.
## It decides nothing, and nothing here stands between the cover and the hider's line: grass, bushes and
## animals keep off that strip, so what the shooter sees is still what the rules say.
## Depth d: metres behind a side's line (the cover stands at d = -1, the back of the shore near d = 10).

const GAP := 26.0
const GRASS_SHADER := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 base : source_color; uniform vec4 tip : source_color; uniform float wind = 1.0;
varying float up;
void vertex() {
	up = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = up * up * wind;
	VERTEX.x += sin(TIME * 1.7 + w.x * 0.9 + w.z * 0.6) * 0.07 * k;
	VERTEX.z += cos(TIME * 1.3 + w.x * 0.5 - w.z * 0.8) * 0.05 * k;
}
void fragment() {
	ALBEDO = mix(base.rgb, tip.rgb, up) * COLOR.rgb;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}"

var world
var id := ""
var night := false
var skull := false
var few := false                 # a weak graphics chip: fewer of everything
var deep := -0.6                 # where the water lies
var rng := RandomNumberGenerator.new()
var t := 0.0
var scare := 0.0                 # a shot was fired: birds bolt, crabs and hares run
var clouds: MultiMeshInstance3D
var birds: Array = []
var flutter: Array = []
var crabs: Array = []
var hares: Array = []
var weed := {}
var fish := {}
var blink: Array = []            # [MeshInstance3D, phase]: warning lights
var flicker: Array = []          # [OmniLight3D, energy]: lanterns
var beams: Array = []            # [Node3D, phase]: searchlights

static func z_of(side: int, d: float) -> float:
	return d if side == 0 else -GAP - d

func on_shore(x: float, d: float) -> bool:
	if id == "rooftop":
		return absf(x) < 9.0 and d > -2.9 and d < 9.4
	return pow(absf(x) / 10.5, 3.64) + pow(absf(d - 3.4) / 7.0, 3.64) < 0.78

## False on the strip where she hides and where her cover stands, and on the firing step.
static func off_strip(x: float, d: float) -> bool:
	return not (absf(x) < 7.7 and d > -1.75 and d < 1.0) and not (absf(x) < 1.25 and d >= 1.0 and d < 1.9)

func build(p_world, p_id: String, l: Dictionary, p_deep: float) -> void:
	world = p_world
	id = p_id
	deep = p_deep
	few = world.weak
	skull = world.skin == "voodoo"
	night = float(l.stars) > 0.5
	rng.seed = 77 + id.hash() % 1000
	var sun_dir: Vector3 = Basis.from_euler(Vector3(deg_to_rad(l.dir[0]), deg_to_rad(l.dir[1]), 0)) * Vector3(0, 0, 1)
	_sun_glow(sun_dir, Color(str(l.sun)))
	call("_place_" + id, l)
	if skull:
		_fireflies(Color("9dff8a"), 10)

# ---------- the four places ----------

func _place_cove(l: Dictionary) -> void:
	_clouds(Color("ffd9b8"), 9, 26.0, 70.0, 0.55)
	_grass(Color("6f7a34"), Color("d9c56a"), 520, 0.34, [[-3.4, 6.6, 0.4, 9.4]])
	_pebbles([Color("f1e2c4"), Color("e9b9a6"), Color("b8a488"), Color("fff6e6")], 90)
	for s in 2:
		for b in [[-9.0, 2.2, 1.0, "Bush_1"], [8.9, 3.2, 1.2, "Bush_2"], [3.4, 8.9, 1.3, "Bush_1"], [-6.6, 4.6, 0.9, "Bush_2"], [6.4, 6.0, 0.8, "Flowers"], [-8.2, 6.6, 0.7, "Flowers"], [-4.4, 8.6, 0.6, "Plant_1"]]:
			world._model(b[3], Vector3(b[0], 0, z_of(s, b[1])), b[2], b[0] * 41.0)
		world._model("WoodLog", Vector3(6.8, 0.02, z_of(s, -2.5)), 0.32, 70.0 + s * 40.0)
		_lantern(Vector3(-0.2, 2.15, z_of(s, 6.82)), Color("ffb060"), 2.2)
		for i in (2 if few else 3):
			crabs.append(_crab(s))
	_birds(Color("f4f4f0"), Color("9aa2aa"), 3 if few else 6, 1.0, 16.0, 34.0)
	_butterflies([Color("ffd23a"), Color("6fc4ff"), Color("ff8ac0")], 3)
	_motes(Color("fff0c8"), 46, 0.05, Vector3(0.25, 0.05, 0.1), Vector3.ZERO, 7.0, 0.5)
	fish = _fish()

func _place_canyon(l: Dictionary) -> void:
	_clouds(Color("ffffff"), 7, 60.0, 110.0, 0.6)
	_grass(Color("8a6a34"), Color("e0c078"), 360, 0.30, [])
	_pebbles([Color("b0603a"), Color("8e4a2c"), Color("d08a5c"), Color("6e4a3a")], 120)
	for s in 2:
		for b in [[-8.8, 4.4, 0.8, "Bush_2"], [8.6, 5.6, 0.9, "Bush_1"], [2.6, 5.2, 0.6, "Bush_2"], [-3.4, 6.4, 0.7, "Bush_1"], [6.6, 8.2, 0.7, "Bush_2"]]:
			world._model(b[3], Vector3(b[0], 0, z_of(s, b[1])), b[2], b[0] * 41.0, Color("d8b070"))
		world._model("WoodLog", Vector3(-6.4, 0.02, z_of(s, 3.0)), 0.3, 20.0, Color("c8a880"))
		hares.append(_hare(s, Color("c9a074")))
	_birds(Color("3a2c26"), Color("1c1614"), 2 if few else 4, 1.9, 40.0, 70.0)
	_butterflies([Color("ff9a2a"), Color("fff0a0")], 2)
	# dust on the wind
	_motes(Color("e9c79a"), 70, 0.07, Vector3(1.6, 0.1, 0.3), Vector3.ZERO, 6.0, 0.45)
	weed = _weed()

func _place_glacier(l: Dictionary) -> void:
	_clouds(Color("ffffff"), 10, 40.0, 95.0, 0.5)
	_grass(Color("8fa8b4"), Color("eef6fb"), 170, 0.22, [])
	_pebbles([Color("ffffff"), Color("dfeaf4"), Color("9fb6cc")], 80)
	var snow: Material = world.mat(Color("fbfdff"))
	for s in 2:
		for b in [[-8.9, 3.6, 0.9, "Bush_Snow_1"], [8.7, 5.4, 1.1, "Bush_Snow_1"], [2.6, 6.2, 0.8, "Bush_Snow_1"], [-6.8, 7.6, 1.0, "Bush_Snow_1"]]:
			world._model(b[3], Vector3(b[0], 0, z_of(s, b[1])), b[2], b[0] * 41.0)
		world._model("WoodLog_Snow", Vector3(6.2, 0.02, z_of(s, 3.2)), 0.34, 110.0)
		world._model("TreeStump_Snow", Vector3(-3.6, 0, z_of(s, 5.0)), 0.5, 30.0)
		for i in 9:      # drifts of snow
			var x := rng.randf_range(-9.0, 9.0)
			var d := rng.randf_range(2.2, 9.0)
			if on_shore(x, d) and off_strip(x, d):
				var r := rng.randf_range(0.5, 1.3)
				_blob(snow, Vector3(x, -0.02, z_of(s, d)), Vector3(r, r * 0.2, r * 0.8))
		hares.append(_hare(s, Color("f6f8fb")))
	_birds(Color("ffffff"), Color("c8d4e0"), 2 if few else 5, 0.9, 20.0, 40.0)
	# snow coming down
	_motes(Color("ffffff"), 150 if not few else 70, 0.06, Vector3(0.5, -1.3, 0.2), Vector3(0, -0.2, 0), 7.0, 0.9)
	fish = _fish()

func _place_rooftop(l: Dictionary) -> void:
	_clouds(Color("6a4a9a"), 8, 70.0, 130.0, 0.35)
	var metal: Material = world.mat(Color("8a8aa0"), "ground", 0.6)
	var dark: Material = world.mat(Color("2a2838"))
	for s in 2:
		var z := z_of(s, 0.0)
		var b := 1.0 if s == 0 else -1.0
		# air units with a fan grille, pipes along the parapet, a mast with a warning light, a dish
		for u in [[-8.0, 4.2], [7.4, 8.4], [-2.4, 8.6]]:
			world._mesh(self, world._box(Vector3(1.5, 0.9, 1.1)), metal, Vector3(u[0], 0.45, z + b * u[1]))
			var fan := CylinderMesh.new()
			fan.top_radius = 0.38
			fan.bottom_radius = 0.38
			fan.height = 0.05
			fan.radial_segments = 14
			world._mesh(self, fan, dark, Vector3(u[0], 0.92, z + b * u[1]))
		for k in 2:
			var pipe := CylinderMesh.new()
			pipe.top_radius = 0.07
			pipe.bottom_radius = 0.07
			pipe.height = 12.0
			pipe.radial_segments = 8
			world._mesh(self, pipe, world.mat(Color("a0563c") if k == 0 else Color("5a6a80")), Vector3(-8.85 + k * 0.2, 0.2 + k * 0.16, z + b * 4.0), Vector3(90, 0, 0))
		world._mesh(self, world._box(Vector3(0.08, 5.6, 0.08)), dark, Vector3(8.4, 2.8, z + b * 2.4))
		for k in 3:
			world._mesh(self, world._box(Vector3(0.9 - k * 0.22, 0.04, 0.04)), dark, Vector3(8.4, 3.4 + k * 0.7, z + b * 2.4))
		var red := StandardMaterial3D.new()
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		red.albedo_color = Color("ff3a2a")
		var lamp := SphereMesh.new()
		lamp.radius = 0.09
		lamp.height = 0.18
		blink.append([world._mesh(self, lamp, red, Vector3(8.4, 5.66, z + b * 2.4), Vector3.ZERO, Vector3.ONE, false), s * 1.3])
		var dish := SphereMesh.new()
		dish.radius = 0.55
		dish.height = 0.5
		dish.is_hemisphere = true
		world._mesh(self, dish, metal, Vector3(-7.9, 1.35, z + b * 8.6), Vector3(-120 * b, 0, 0), Vector3.ONE, false)
		world._mesh(self, world._box(Vector3(0.08, 1.2, 0.08)), dark, Vector3(-7.9, 0.6, z + b * 8.6))
		_steam(Vector3(7.4, 0.95, z + b * 8.4))
		if not few:      # the neon sign lights its roof
			var neon := OmniLight3D.new()
			neon.light_color = Color("ff4fa0") if s == 1 else Color("4fe0ff")
			neon.omni_range = 11.0
			neon.light_energy = 1.6
			neon.shadow_enabled = false
			add_child(neon)
			neon.position = Vector3(0.2, 3.6, z + b * 8.2)
			flicker.append([neon, 1.6, 0.06])
	# searchlights over the city
	for k in (2 if few else 4):
		var beam := Node3D.new()
		add_child(beam)
		var a := 0.6 + k * 1.5
		beam.position = Vector3(cos(a) * 95.0, -28.0, sin(a) * 95.0 - GAP / 2.0)
		var cone := CylinderMesh.new()
		cone.top_radius = 7.0
		cone.bottom_radius = 0.4
		cone.height = 190.0
		cone.radial_segments = 10
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.7, 0.75, 1.0, 0.045)
		m.disable_fog = true
		world._mesh(beam, cone, m, Vector3(0, 95.0, 0), Vector3.ZERO, Vector3.ONE, false)
		beams.append([beam, k * 1.7])
	_birds(Color("8a8a98"), Color("5a5a68"), 2 if few else 5, 0.8, 14.0, 26.0)
	if not skull:
		_fireflies(Color("ffd9f0"), 6)      # moths round the signs
	_motes(Color("ff9ad0"), 40, 0.05, Vector3(0.2, 0.25, 0.1), Vector3.ZERO, 8.0, 0.35)

# ---------- pieces ----------

func _blob(m: Material, at: Vector3, scl: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 12
	s.rings = 6
	return world._mesh(self, s, m, at, Vector3.ZERO, scl, false)

func _flat_mat(c: Color, add: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.albedo_texture = world._soft()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

## A soft glow round the sun (or the moon).
func _sun_glow(dir: Vector3, c: Color) -> void:
	if dir.y < 0.05:
		return
	for k in 2:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * (60.0 if k == 0 else 190.0)
		var m := _flat_mat(Color(c, (0.5 if k == 0 else 0.16) * (0.6 if night else 1.0)), true)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.disable_fog = true
		world._mesh(self, q, m, Vector3(0, 0, -GAP / 2.0) + dir * 270.0, Vector3.ZERO, Vector3.ONE, false)

func _clouds(col: Color, n: int, lo: float, hi: float, alpha: float) -> void:
	if few:
		n = n / 2 + 1
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := _flat_mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_fog = true
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	var per := 6
	mm.instance_count = n * per
	if skull:
		col = col.lerp(Color("1c4a34"), 0.7)
	for c in n:
		var a := TAU * (c + rng.randf() * 0.7) / n
		var dist := rng.randf_range(120.0, 235.0)
		var centre := Vector3(cos(a) * dist, rng.randf_range(lo, hi), sin(a) * dist)
		var big := rng.randf_range(20.0, 38.0)
		for k in per:
			var off := Vector3(rng.randf_range(-1, 1) * big * 0.9, rng.randf_range(-0.1, 0.2) * big, rng.randf_range(-1, 1) * big * 0.3)
			var sz := big * rng.randf_range(0.6, 1.0)
			mm.set_instance_transform(c * per + k, Transform3D(Basis().scaled(Vector3(sz * 1.7, sz * 0.62, 1.0)), centre + off))
			mm.set_instance_color(c * per + k, Color(col.lightened(rng.randf() * 0.15), alpha * rng.randf_range(0.45, 1.0)))
	clouds = MultiMeshInstance3D.new()
	clouds.multimesh = mm
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.position = Vector3(0, 0, -GAP / 2.0)
	add_child(clouds)

static func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * i / 6.0 + (i % 2) * 0.4
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var hh := 0.3 * (0.65 + 0.35 * ((i * 7) % 5) / 4.0)
		var p := [out * 0.03, out * 0.07 + Vector3(0, hh * 0.55, 0), out * 0.16 + Vector3(0, hh, 0)]
		var w := [0.024, 0.016, 0.0]
		for k in 2:
			for q in [[k, -1.0], [k, 1.0], [k + 1, -1.0], [k, 1.0], [k + 1, 1.0], [k + 1, -1.0]]:
				st.set_uv(Vector2(0.5, q[0] / 2.0))
				st.set_normal(Vector3.UP)
				st.add_vertex((p[q[0]] as Vector3) + side * (w[q[0]] as float) * (q[1] as float))
	return st.commit()

## Tufts all over both shores, in clumps, off the strip. keep_out: [x0, d0, x1, d1] (huts and the like).
func _grass(base: Color, tip: Color, n: int, h: float, keep_out: Array) -> void:
	if few:
		n = n * 2 / 5
	if skull:
		base = base.lerp(Color("123a2a"), 0.6)
		tip = tip.lerp(Color("4fd08a"), 0.5)
	var mesh := _tuft()
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = GRASS_SHADER
	sm.set_shader_parameter("base", base)
	sm.set_shader_parameter("tip", tip)
	mesh.surface_set_material(0, sm)
	for s in 2:
		var pts := []
		for i in n * 14:
			if pts.size() >= n:
				break
			var x := rng.randf_range(-10.3, 10.3)
			var d := rng.randf_range(-3.3, 10.2)
			if not on_shore(x, d) or not off_strip(x, d):
				continue
			if sin(x * 1.7 + s * 2.0) * cos(d * 1.3 + x * 0.4) + rng.randf() * 0.9 < 0.3:
				continue
			var ok := true
			for r in keep_out:
				ok = ok and not (x > r[0] and x < r[2] and d > r[1] and d < r[3])
			if ok:
				pts.append(Vector3(x, 0, z_of(s, d)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = pts.size()
		for i in pts.size():
			var k := rng.randf_range(0.65, 1.3)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, k * h / 0.3, k)), pts[i]))
			mm.set_instance_color(i, Color.from_hsv(0.0, 0.0, rng.randf_range(0.78, 1.08)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## Stones, shells, lumps of ice: small things on the ground.
func _pebbles(cols: Array, n: int) -> void:
	if few:
		n = n / 2
	var sp := SphereMesh.new()
	sp.radius = 0.5
	sp.height = 1.0
	sp.radial_segments = 6
	sp.rings = 3
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	sp.material = m
	for s in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = sp
		mm.instance_count = n
		for i in n:
			var x := 0.0
			var d := 0.0
			for tries in 20:
				x = rng.randf_range(-10.0, 10.0)
				d = rng.randf_range(-3.2, 10.0)
				if on_shore(x, d) and not (absf(x) < 7.4 and absf(d) < 0.4):
					break
			var r := rng.randf_range(0.05, 0.17)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * rng.randf_range(0.4, 0.7), r * 0.8)), Vector3(x, 0.01, z_of(s, d))))
			var c: Color = cols[rng.randi() % cols.size()]
			mm.set_instance_color(i, c.darkened(0.5) if skull else c)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## Things drifting in the air: pollen, dust, snow.
func _motes(col: Color, n: int, size: float, vel: Vector3, grav: Vector3, life: float, alpha: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(8, n / 2 if few else n)
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13.0, 3.6, 19.0)
	p.direction = vel.normalized() if vel.length() > 0.01 else Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = vel.length() * 0.5
	p.initial_velocity_max = vel.length()
	p.gravity = grav
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := _flat_mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	p.mesh = q
	if skull:
		col = col.lerp(Color("7dffb0"), 0.6)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	g.colors = PackedColorArray([Color(col, 0.0), Color(col, alpha), Color(col, alpha), Color(col, 0.0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = Vector3(0, 3.4, -GAP / 2.0)

func _steam(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 8 if few else 14
	p.lifetime = 2.6
	p.preprocess = 2.6
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.12, 0.15, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := _flat_mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.85, 0.8, 0.95, 0.32), Color(0.85, 0.8, 0.95, 0.0)])
	p.color_ramp = g
	add_child(p)
	p.position = at

## A lamp that flickers a little (and its small flame).
func _lantern(at: Vector3, c: Color, energy: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c.lightened(0.4)
	var s := SphereMesh.new()
	s.radius = 0.07
	s.height = 0.18
	world._mesh(self, s, m, at, Vector3.ZERO, Vector3.ONE, false)
	world._mesh(self, world._box(Vector3(0.02, 0.3, 0.02)), world.mat(Color("2a1a10")), at + Vector3(0, 0.22, 0), Vector3.ZERO, Vector3.ONE, false)
	if few:
		return
	var o := OmniLight3D.new()
	o.light_color = c
	o.omni_range = 5.5
	o.light_energy = energy
	o.shadow_enabled = false
	add_child(o)
	o.position = at
	flicker.append([o, energy, 0.18])

# ---------- animals ----------

func _birds(body: Color, wing: Color, n: int, size: float, lo: float, hi: float) -> void:
	if skull:      # bats
		body = Color("0c0c10")
		wing = Color("16161c")
		size *= 0.8
	var bm: Material = world.mat(body)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = wing
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.roughness = 1.0
	for i in n:
		var b := Node3D.new()
		add_child(b)
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 8
		s.rings = 4
		world._mesh(b, s, bm, Vector3.ZERO, Vector3.ZERO, Vector3(0.11, 0.09, 0.36) * size, false)
		var wings := []
		for sx in [-1.0, 1.0]:
			var piv := Node3D.new()
			b.add_child(piv)
			piv.position = Vector3(sx * 0.03 * size, 0.02 * size, 0)
			var tri := PrismMesh.new()
			tri.size = Vector3(0.2, 0.5, 0.012) * size
			tri.left_to_right = 0.2 if sx > 0.0 else 0.8
			world._mesh(piv, tri, wm, Vector3(sx * 0.25 * size, 0, 0), Vector3(90, 0, sx * -90), Vector3.ONE, false)
			wings.append(piv)
		birds.append({"node": b, "wl": wings[0], "wr": wings[1], "c": Vector3(rng.randf_range(-9, 9), 0, -GAP / 2.0 + rng.randf_range(-12, 12)),
			"r": rng.randf_range(lo, hi), "h": rng.randf_range(7.0, 13.0) * (1.6 if size > 1.5 else 1.0), "a": rng.randf() * TAU,
			"sp": rng.randf_range(4.5, 6.5) * (1.0 if rng.randf() < 0.5 else -1.0), "ph": rng.randf() * TAU, "glide": 0.0 if skull else rng.randf_range(0.3, 0.7), "up": 0.0})

func _wing_pair(parent: Node3D, c: Color, w: float, h: float) -> Array:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var out := []
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		parent.add_child(piv)
		var q := QuadMesh.new()
		q.size = Vector2(w, h)
		world._mesh(piv, q, m, Vector3(sx * w / 2.0, 0, 0), Vector3(-90, 0, 0), Vector3.ONE, false)
		out.append(piv)
	return out

func _butterflies(cols: Array, per_side: int) -> void:
	if skull:
		return
	for s in 2:
		for i in per_side:
			var n := Node3D.new()
			add_child(n)
			var w := _wing_pair(n, cols[(i + s) % cols.size()], 0.055, 0.075)
			var x := rng.randf_range(4.5, 9.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			flutter.append({"node": n, "wl": w[0], "wr": w[1], "home": Vector3(x, 0.5, z_of(s, rng.randf_range(2.5, 8.0))), "ph": rng.randf() * TAU, "glow": false})

## Small lights that wander: fireflies in Skull mode, moths round the signs on the roof.
func _fireflies(c: Color, per_side: int) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	var s := SphereMesh.new()
	s.radius = 0.028
	s.height = 0.056
	s.radial_segments = 6
	s.rings = 3
	for side in 2:
		for i in (per_side / 2 if few else per_side):
			var n := world._mesh(self, s, m, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false) as Node3D
			var x := rng.randf_range(-9.0, 9.0)
			var d := rng.randf_range(2.2, 9.0)
			flutter.append({"node": n, "wl": null, "wr": null, "home": Vector3(x, rng.randf_range(0.5, 2.6), z_of(side, d)), "ph": rng.randf() * TAU, "glow": true})

func _crab(side: int) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var red: Material = world.mat(Color("d8502c") if not skull else Color("3a8a5a"))
	_put_ball(n, red, Vector3.ZERO, Vector3(0.11, 0.05, 0.08))
	for sx in [-1.0, 1.0]:
		_put_ball(n, red, Vector3(sx * 0.105, 0.01, -0.075), Vector3(0.04, 0.03, 0.045))
		_put_ball(n, world.mat(Color("15110e")), Vector3(sx * 0.035, 0.06, -0.06), Vector3(0.012, 0.016, 0.012))
		for k in 3:
			world._mesh(n, world._box(Vector3(0.1, 0.012, 0.016)), red, Vector3(sx * 0.13, -0.015, (k - 1) * 0.045), Vector3(0, 0, sx * -28.0), Vector3.ONE, false)
	var x := rng.randf_range(-7.0, 7.0)
	n.rotation.y = 0.0 if side == 0 else PI
	return {"node": n, "side": side, "x": x, "to": x, "wait": rng.randf_range(0.5, 3.0), "d": rng.randf_range(-2.75, -2.1)}

func _put_ball(parent: Node3D, m: Material, at: Vector3, scl: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 10
	s.rings = 5
	return world._mesh(parent, s, m, at, Vector3.ZERO, scl, false)

## A hare at the back of the shore: sits, looks, hops on.
func _hare(side: int, c: Color) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var m: Material = world.mat(c if not skull else c.darkened(0.6))
	_put_ball(n, m, Vector3(0, 0.12, 0), Vector3(0.09, 0.1, 0.16))
	_put_ball(n, m, Vector3(0, 0.22, -0.13), Vector3(0.06, 0.06, 0.07))
	_put_ball(n, m, Vector3(0, 0.13, 0.16), Vector3(0.04, 0.04, 0.04))
	for sx in [-1.0, 1.0]:
		_put_ball(n, m, Vector3(sx * 0.03, 0.33, -0.11), Vector3(0.016, 0.075, 0.028))
		_put_ball(n, world.mat(Color("15110e")), Vector3(sx * 0.045, 0.235, -0.17), Vector3(0.011, 0.011, 0.011))
	var at := _hare_spot(side)
	n.position = at
	return {"node": n, "side": side, "at": at, "to": at, "u": 1.0, "from": at, "wait": rng.randf_range(1.0, 4.0)}

func _hare_spot(side: int) -> Vector3:
	for tries in 30:
		var x := rng.randf_range(-8.6, 8.6)
		var d := rng.randf_range(2.8, 8.6)
		if on_shore(x, d):
			return Vector3(x, 0, z_of(side, d))
	return Vector3(6.0, 0, z_of(side, 5.0))

## The canyon's tumbleweed: three hoops, rolling along the back of one shore, then the other.
func _weed() -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var m: Material = world.mat(Color("a8875a"))
	for k in 3:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.21
		tor.outer_radius = 0.25
		tor.rings = 12
		tor.ring_segments = 5
		world._mesh(n, tor, m, Vector3.ZERO, Vector3(k * 60.0, k * 47.0, 90.0 if k == 1 else 0.0), Vector3.ONE, false)
	return {"node": n, "x": -12.0, "side": 0, "d": 4.5, "wait": 3.0, "roll": 0.0}

func _fish() -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var m: Material = world.mat(Color("c8d4dc"), "", 1.0, 0.3)
	_put_ball(n, m, Vector3.ZERO, Vector3(0.05, 0.09, 0.2))
	world._mesh(n, world._box(Vector3(0.01, 0.12, 0.08)), m, Vector3(0, 0, 0.22), Vector3.ZERO, Vector3.ONE, false)
	n.visible = false
	return {"node": n, "wait": rng.randf_range(3.0, 7.0), "u": 1.0, "from": Vector3.ZERO, "dir": Vector3.RIGHT}

# ---------- every frame ----------

func _process(dt: float) -> void:
	if world == null or not is_visible_in_tree():
		return
	t += dt
	scare = maxf(0.0, scare - dt * 0.4)
	if clouds != null:
		clouds.rotation.y = t * 0.0035
	for b in birds:
		var hurry: float = 1.0 + scare * 1.6
		b.a += b.sp * hurry * dt / b.r
		b.up = lerpf(b.up, scare * 5.0, minf(1.0, dt * 2.0))
		var n: Node3D = b.node
		var bob := sin(b.a * 3.0 + b.ph) * 1.2 + (sin(t * 6.0 + b.ph) * 0.7 if skull else 0.0)
		var p: Vector3 = b.c + Vector3(cos(b.a) * b.r, b.h + bob + b.up, sin(b.a) * b.r)
		var ahead := Vector3(-sin(b.a), 0, cos(b.a)) * signf(b.sp)
		n.position = p
		n.rotation.y = atan2(-ahead.x, -ahead.z)
		n.rotation.z = -0.35 * signf(b.sp)
		var beat: float = maxf(0.0, sin(t * 0.5 + b.ph) - b.glide + scare)
		var amp := 0.15 + 0.75 * minf(1.0, beat * 2.0)
		var f := sin(t * (16.0 if skull else 9.0) + b.ph) * amp
		b.wl.rotation.z = -f
		b.wr.rotation.z = f
	for f in flutter:
		var n: Node3D = f.node
		var ph: float = f.ph
		n.position = f.home + Vector3(sin(t * 0.7 + ph) * 0.9, sin(t * 1.9 + ph) * 0.22, cos(t * 0.53 + ph * 2.0) * 0.7)
		if f.glow:
			n.scale = Vector3.ONE * (0.6 + 0.6 * maxf(0.0, sin(t * 2.2 + ph * 3.0)))
		else:
			n.rotation.y = t * 0.9 + ph
			var a := sin(t * 26.0 + ph) * 1.0 + 0.35
			f.wl.rotation.z = a
			f.wr.rotation.z = -a
	for c in crabs:
		var n: Node3D = c.node
		var going := false
		if c.wait > 0.0 and scare < 0.5:
			c.wait -= dt
		else:
			var step: float = (1.9 if scare > 0.3 else 0.55) * dt
			if absf(c.to - c.x) <= step:
				c.x = c.to
				c.to = rng.randf_range(-7.4, 7.4)
				c.wait = rng.randf_range(1.0, 4.5)
			else:
				c.x += signf(c.to - c.x) * step
				going = true
		n.position = Vector3(c.x, 0.05 + (absf(sin(t * 15.0 + c.d * 9.0)) * 0.012 if going else 0.0), z_of(c.side, c.d))
	for h in hares:
		var n: Node3D = h.node
		if h.u >= 1.0:
			h.wait -= dt * (1.0 + scare * 8.0)
			if h.wait <= 0.0:
				if (h.to as Vector3).distance_to(h.at) < 0.1:
					h.to = _hare_spot(h.side)
				h.from = h.at
				var leg: Vector3 = h.to - h.at
				h.at = h.at + leg.limit_length(0.62)
				h.u = 0.0
				n.rotation.y = atan2(-leg.x, -leg.z)
		else:
			h.u = minf(1.0, h.u + dt / (0.26 if scare > 0.3 else 0.36))
			n.position = (h.from as Vector3).lerp(h.at, h.u) + Vector3(0, sin(h.u * PI) * 0.2, 0)
			n.rotation.x = cos(h.u * PI) * 0.35
			if h.u >= 1.0:
				n.rotation.x = 0.0
				h.wait = 0.02 if (h.to as Vector3).distance_to(h.at) > 0.1 else rng.randf_range(1.5, 5.0)
	if not weed.is_empty():
		var n: Node3D = weed.node
		if weed.wait > 0.0:
			weed.wait -= dt
			n.visible = false
		else:
			n.visible = true
			var v := 1.7 + sin(t * 0.9) * 0.6
			weed.x += v * dt
			weed.roll -= v * dt / 0.25
			n.position = Vector3(weed.x, 0.25 + absf(sin(t * 3.1)) * 0.16, z_of(weed.side, weed.d + sin(weed.x * 0.4) * 0.6))
			n.rotation = Vector3(0, 0, weed.roll)
			if weed.x > 12.0:
				weed.x = -12.0
				weed.side = 1 - int(weed.side)
				weed.d = rng.randf_range(3.2, 6.5)
				weed.wait = rng.randf_range(4.0, 10.0)
	if not fish.is_empty():
		var n: Node3D = fish.node
		if fish.u >= 1.0:
			fish.wait -= dt
			if fish.wait <= 0.0:
				fish.wait = rng.randf_range(5.0, 12.0)
				fish.u = 0.0
				fish.from = Vector3(rng.randf_range(-11.0, 11.0), deep, rng.randf_range(-GAP + 6.5, -6.5))
				fish.dir = Vector3(1.0 if rng.randf() < 0.5 else -1.0, 0, rng.randf_range(-0.4, 0.4)).normalized()
				n.visible = true
				world.puff(fish.from + Vector3(0, 0.05, 0), Color.WHITE, 5, 0.22, 0.9, 0.45)
		else:
			fish.u = minf(1.0, fish.u + dt / 0.8)
			var p: Vector3 = fish.from + fish.dir * 1.3 * fish.u + Vector3(0, sin(fish.u * PI) * 0.75 - 0.1, 0)
			n.position = p
			n.rotation = Vector3(0, atan2(-fish.dir.x, -fish.dir.z), 0)
			n.rotate_object_local(Vector3.RIGHT, cos(fish.u * PI) * 1.0)
			if fish.u >= 1.0:
				n.visible = false
				world.puff(p + Vector3(0, 0.1, 0), Color.WHITE, 6, 0.24, 1.0, 0.5)
	for b in blink:
		(b[0] as Node3D).visible = fmod(t + b[1], 1.6) < 0.5
	for f in flicker:
		(f[0] as OmniLight3D).light_energy = f[1] * (1.0 + sin(t * 11.0 + f[1]) * f[2] + sin(t * 27.0) * f[2] * 0.5)
	for b in beams:
		(b[0] as Node3D).rotation = Vector3(sin(t * 0.21 + b[1]) * 0.45, 0, cos(t * 0.17 + b[1] * 2.0) * 0.5)

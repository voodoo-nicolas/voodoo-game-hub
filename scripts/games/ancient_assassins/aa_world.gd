extends Node3D

## Ancient Assassins' 3D arena (lives in the game's SubViewport): a lagoon in
## the ruins of an old harbour, two rock islands, columns / a rock in the way,
## sandstone cliffs and far mountains, the two assassins (aa_character.gd).
##
## Look: each map style has its own time of day (MOODS: noon lagoon, golden hour, dusk cliffs;
## Skull mode = night). Since the graphics pass of 2026-12-29 the land itself (rainforest wall,
## table mountains with waterfalls, lost temple, crags, plants, grass, sky, water) comes from
## aa_land.gd; this file lights it, places it and runs what moves: macaws, pollen and leaves, a
## canoe, the war banner. Effects: soft dust, splash columns with ripple rings, sparks, flashes,
## shock rings, glowing camera-facing trails, victory petals. Camera: an intro flyover (rival ->
## your shoulder), a breathing shoulder cam, kill cam, winner view.
## Reads the engine; never changes it. All shaders are short, no screen-space passes
## (Android, Mobile renderer).

const AaCharacter = preload("res://scripts/games/ancient_assassins/aa_character.gd")
const AaLand = preload("res://scripts/games/ancient_assassins/aa_land.gd")
const KENNEY := "res://games/ancient_assassins/models/kenney/"
## Jungle pass (2026-12-13): models from the owner's 3D library (D:/dev/3d, all CC0):
## palms, jungle plants and a lily pad (Quaternius Ultimate Nature), canoe + paddle,
## stone idol head, obelisk, lilies, flowers (Kenney Nature Kit), bone piles for Skull
## mode (Quaternius Pirate Kit). They are scenery only: the engine never sees them.
const NATURE := "res://games/ancient_assassins/models/nature/"
const PALMS := ["PalmTree_1", "PalmTree_2", "PalmTree_3", "PalmTree_4"]
const MAX_STUCK := 14
const MAX_FOAM := 8
const INTRO_LEN := 2.8

## Time of day per map style. sun: [elevation, azimuth] degrees (azimuth 0 =
## behind the near island, looking down the lagoon).
## leaf / moss / mud = the land's colours; shore_light + shore_sky = the light on the forest wall (aa_land.gd
## lights it itself); mist = how thick the banks of mist are.
const MOODS := [
	{"name": "noon", "top": Color("2f78c8"), "horizon": Color("c4e4ee"), "ground": Color("3a6a6a"),
		"sun": [52.0, 48.0], "sun_col": Color("fff1d6"), "sun_e": 1.45, "fill_e": 0.7, "amb": 0.75,
		"fog": Color("c2dedd"), "fog_d": 0.0026, "deep": Color("0a5458"), "shallow": Color("3fae97"),
		"rock": Color("8a8270"), "grass": Color("4d7430"), "leaf": Color("3c7a2c"), "moss": Color("4a7428"), "mud": Color("7a6242"),
		"shore_light": 1.35, "shore_sky": Color("9cc4d0"), "mist": 0.3, "cloud": 0.5, "exposure": 1.0, "sat": 1.08},
	{"name": "golden", "top": Color("4a6fa8"), "horizon": Color("ffd6a0"), "ground": Color("4a4a42"),
		"sun": [18.0, 118.0], "sun_col": Color("ffe8ca"), "sky_sun": Color("ffd096"), "sun_e": 1.5, "fill_e": 0.6, "amb": 0.7,
		"fog": Color("f2cfa2"), "fog_d": 0.0031, "deep": Color("1c4648"), "shallow": Color("5aa088"),
		"rock": Color("927f66"), "grass": Color("5a7e2a"), "leaf": Color("4a7428"), "moss": Color("5a7228"), "mud": Color("7e603e"),
		"shore_light": 1.4, "shore_sky": Color("a89a88"), "mist": 0.38, "cloud": 0.5, "exposure": 1.0, "sat": 1.02},
	{"name": "dusk", "top": Color("3c3a72"), "horizon": Color("ffab8a"), "ground": Color("3a3048"),
		"sun": [8.0, 158.0], "sun_col": Color("ffdcc4"), "sky_sun": Color("ffb68e"), "sun_e": 1.15, "fill_e": 0.75, "amb": 0.75,
		"fog": Color("d2a6a0"), "fog_d": 0.0038, "deep": Color("22384e"), "shallow": Color("5a8a92"),
		"rock": Color("86756a"), "grass": Color("4c6e34"), "leaf": Color("3e6238"), "moss": Color("4a6230"), "mud": Color("6a5444"),
		"shore_light": 0.95, "shore_sky": Color("8f92a8"), "mist": 0.42, "cloud": 0.5, "exposure": 1.0, "sat": 1.0},
]
const NIGHT := {"name": "night", "top": Color("0a0820"), "horizon": Color("3c2a78"), "ground": Color("05020a"),
	"sun": [28.0, 25.0], "sun_col": Color("bcb0ff"), "sun_e": 0.7, "fill_e": 0.6, "amb": 0.6,
	"fog": Color("2c1c58"), "fog_d": 0.004, "deep": Color("0a0a2a"), "shallow": Color("4a2ab8"),
	"rock": Color("5a4c78"), "grass": Color("1c4a4a"), "leaf": Color("1c4a58"), "moss": Color("1c4a4a"), "mud": Color("2a1f48"),
	"shore_light": 0.5, "shore_sky": Color("3c3a7a"), "mist": 0.6, "cloud": 0.4, "exposure": 1.0, "sat": 1.15}

const TRAIL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float core = smoothstep(0.55, 1.0, across);
	ALBEDO = mix(COLOR.rgb, vec3(1.0), core) * 1.4;
	ALPHA = COLOR.a * (pow(across, 1.4) * 0.75 + core * 0.4);
}
"""

var engine
var chars: Array = []          # two AaCharacter
var char_defs: Array = []
var skull := false
var mood: Dictionary = MOODS[0]
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var sky_mat: ShaderMaterial
var water_mat: ShaderMaterial
var land: AaLand               # makes everything that grows or stands still
var scenery_key := ""          # the mood the shore was built for
var level: Node3D              # rebuilt each fight
var scenery: Node3D            # cliffs, mountains, boat, gulls
var cam: Camera3D
var aim_wide := 0.0   # 0 shoulder cam .. 1 pulled back while you aim
var win_side := 0.0   # winner view: shift the look so she stands clear of the side panel (+1 / -1)
var chase_p := Vector3.ZERO     # the throw's head (then where it landed)
var chase_dir := Vector3.ZERO   # its flat heading
var proj: Node3D
var proj_w := -1
var trail: MeshInstance3D
var trail_mesh := ImmediateMesh.new()
var ribbon: MeshInstance3D
var ribbon_mesh := ImmediateMesh.new()
var flag: Node3D
var stuck_nodes: Array = []
var gulls: Array = []          # [node, centre, radius, height, speed, phase, wings]
var boat: Node3D
var pollen: CPUParticles3D
var leaves: CPUParticles3D
var petals: CPUParticles3D
var cam_pos := Vector3(0, 3, -4)
var cam_look := Vector3(0, 1.5, 10)
var soft_tex: Texture2D
var _time := 0.0
var view3d_shake := 0.0        # 0..1, set by the game when this phone's assassin is hit
var intro_t := -1.0            # >= 0 while the intro flyover runs (0..INTRO_LEN)
var intro_view := 0

## Intel's small graphics chips (the owner's PC): a fifth of the frame went into the glow alone.
static func is_weak() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

## How finely the 3D picture is drawn in a view of `px` pixels (the HUD stays sharp): weak chips
## get half a million dots, stretched to fit; everyone else a cap only screens past 1440p reach.
static func fine(px: Vector2) -> float:
	var most := 500000.0 if is_weak() else 3700000.0
	return clampf(sqrt(most / maxf(px.x * px.y, 1.0)), 0.45, 1.0)

func setup(p_engine, defs: Array, p_skull: bool) -> void:
	engine = p_engine
	skull = p_skull
	soft_tex = _make_soft_tex()
	land = AaLand.new()
	_make_env()
	scenery = Node3D.new()
	add_child(scenery)
	_make_scenery()
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 52.0
	cam.near = 0.1
	cam.far = 600.0
	add_child(cam)
	cam.make_current()
	trail = _imm(trail_mesh, true)
	ribbon = _imm(ribbon_mesh, false)
	_make_ambient()
	rebuild(defs)

## A soft round spot (64 px), for every particle.
func _make_soft_tex() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)

func _imm(m: ImmediateMesh, glow_trail: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	if glow_trail:
		var sm := ShaderMaterial.new()
		sm.shader = _shader(TRAIL_SHADER)
		mi.material_override = sm
	else:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

static var _shaders: Dictionary = {}
func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]

# ---------- environment ----------

func _make_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = land.mat(AaLand.SKY)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.35
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700) and not is_weak()
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 0.95
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # was 4: half the shadow passes
	sun.directional_shadow_split_1 = 0.28   # yours up to 12 m, the rival's crag beyond
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.light_color = Color("dfe8ff")
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY   # the sky shader's LIGHT0 is the sun
	add_child(fill)
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	water.mesh = pm
	water_mat = land.mat(AaLand.WATER)
	# Wave normal map, made here and now (NoiseTexture2D builds on a thread; the web build has none).
	var fn := FastNoiseLite.new()
	fn.seed = 7
	fn.frequency = 0.035
	fn.fractal_octaves = 3
	var img := fn.get_seamless_image(128, 128, false, false, 0.1, true)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(5.0)
	img.generate_mipmaps()
	water_mat.set_shader_parameter("wave_a", ImageTexture.create_from_image(img))
	water.material_override = water_mat
	water.position = Vector3(0, 0, 25)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

## Lighting, sky, water and colour grade for this fight's mood.
func _apply_mood() -> void:
	mood = NIGHT if skull else MOODS[clampi(int(engine.style), 0, MOODS.size() - 1)]
	var m := mood
	if m != land.mood or skull != land.skull:
		land.set_mood(m, skull)
		water_mat.set_shader_parameter("treeline", land.treeline())
	sky_mat.set_shader_parameter("top_color", m.top)
	sky_mat.set_shader_parameter("horizon_color", m.horizon)
	sky_mat.set_shader_parameter("ground_color", m.ground)
	sky_mat.set_shader_parameter("sun_color", m.get("sky_sun", m.sun_col))
	sky_mat.set_shader_parameter("cloud_cover", m.cloud)
	sky_mat.set_shader_parameter("stars", 1.0 if skull else 0.0)
	# Sun direction: elevation / azimuth, measured round the lagoon's axis.
	var el := deg_to_rad(m.sun[0])
	var az := deg_to_rad(m.sun[1])
	var to_sun := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	sun.look_at_from_position(Vector3.ZERO, -to_sun, Vector3.UP if absf(to_sun.y) < 0.99 else Vector3.FORWARD)
	sun.light_color = m.sun_col
	sun.light_energy = m.sun_e
	var to_fill := Vector3(-to_sun.x, 0.5, -to_sun.z).normalized()
	fill.look_at_from_position(Vector3.ZERO, -to_fill, Vector3.UP)
	fill.light_energy = m.fill_e
	fill.light_color = (m.horizon as Color).lerp(Color.WHITE, 0.5)
	env.ambient_light_energy = m.amb
	env.fog_light_color = m.fog
	env.fog_density = m.fog_d
	env.tonemap_exposure = m.exposure
	env.adjustment_saturation = m.sat
	water_mat.set_shader_parameter("deep", m.deep)
	water_mat.set_shader_parameter("shallow", m.shallow)
	water_mat.set_shader_parameter("sky_top", (m.top as Color).lerp(m.horizon, 0.25))
	water_mat.set_shader_parameter("sky_low", m.horizon)
	water_mat.set_shader_parameter("trees", (m.leaf as Color).darkened(0.45).lerp(m.fog, 0.16))
	water_mat.set_shader_parameter("rock", (m.rock as Color).darkened(0.25))
	water_mat.set_shader_parameter("sun_col", m.get("sky_sun", m.sun_col))
	water_mat.set_shader_parameter("sun_dir", to_sun)
	water_mat.set_shader_parameter("glow", 0.45 if skull else 0.0)
	# Where the water meets something: [x, z, radius, 1] and how high it stands (the first three are mirrored).
	var foam: Array = []
	var high: Array = []
	for isl in engine.islands:
		foam.append(Vector4(isl.x, isl.z, isl.r * 1.24, 1.0))
		high.append(float(isl.top))
	for b in engine.blocks:
		foam.append(Vector4(b.x, b.z, b.r * (1.25 if b.kind == "column" else 1.12), 1.0))
		high.append(float(b.top))
	for it in _islets():
		foam.append(Vector4(it.x, it.z, it.r * 1.15, 1.0))
		high.append(0.5)
	while foam.size() < MAX_FOAM:
		foam.append(Vector4(0, 0, 0, 0))
		high.append(0.0)
	water_mat.set_shader_parameter("foam_c", PackedVector4Array(foam.slice(0, MAX_FOAM)))
	water_mat.set_shader_parameter("foam_h", PackedFloat32Array(high.slice(0, MAX_FOAM)))

func set_skull(on: bool) -> void:
	skull = on
	for i in chars.size():
		chars[i].set_skull(on, char_defs[i])
	_make_scenery()
	rebuild_level()

## Everything beyond the two crags. Built once per mood (it does not depend on the map).
func _make_scenery() -> void:
	if engine:
		_apply_mood()
	if scenery_key == str(mood.name):
		return
	scenery_key = str(mood.name)
	for c in scenery.get_children():
		c.queue_free()
	gulls = []
	boat = null
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	land.build_shore(scenery)
	# Palms lean out over the water between the trees.
	for k in 22:
		var a := TAU * (k + r.randf() * 0.7) / 22.0
		var p: Vector3 = land.spot(a, r.randf_range(0.6, 2.4))
		var palm := _nature(scenery, PALMS[k % PALMS.size()], p, r.randf_range(1.9, 2.8), r.randf() * TAU, false)
		if palm:
			palm.rotation.x = -cos(a) * 0.12
			palm.rotation.z = sin(a) * 0.12
	boat = _make_boat()
	boat.position = Vector3(20, 0, 50)
	scenery.add_child(boat)
	# Behind the near island (seen in the intro and when you win): palm islets, one with a beached canoe.
	for k in 3:
		var ic := Vector3([-9.0, 7.5, -1.5][k], 0, [-17.0, -22.0, -34.0][k])
		_islet(scenery, ic, [3.4, 2.8, 4.2][k], r, k == 0)
	for k in 6:
		var g := _make_gull(k)
		scenery.add_child(g[0])
		var pair := k / 2       # macaws fly in pairs
		gulls.append([g[0], Vector3([-6.0, 9.0, 2.0][pair], 0, [24.0, 32.0, 12.0][pair]), [13.0, 17.0, 21.0][pair] + (k % 2) * 1.6,
			[8.5, 11.0, 13.5][pair] + (k % 2) * 0.7, [0.3, -0.26, 0.22][pair], [0.4, 2.6, 4.4][pair] + (k % 2) * 0.13, g[1]])

## A low rock islet with palms and undergrowth (scenery; nothing lands on it).
func _islet(parent: Node3D, c: Vector3, rad: float, r: RandomNumberGenerator, with_canoe: bool = false) -> void:
	var rock := land.node(land.crag(rad, 0.5, -1.2, 0.35, r.randi() % 900, 30, 7), parent, false)
	rock.position = c
	rock.material_override = land.rock_mat(0.04, 1.0, 1.0, 0.42)
	var off := r.randf() * 60.0
	land.node(land.cap(rad, off), parent, true).position = c + Vector3(0, 0.5, 0)
	var top := c + Vector3(0, 0.5, 0)
	for k in 2 + r.randi() % 2:
		var a := r.randf() * TAU
		var palm := _nature(parent, PALMS[r.randi() % PALMS.size()], top + Vector3(cos(a), 0, sin(a)) * rad * r.randf_range(0.1, 0.45), r.randf_range(1.5, 2.3), r.randf() * TAU)
		if palm:
			palm.rotation.z = r.randf_range(-0.12, 0.12)   # palms lean
	var g := AaLand.Geo.new()
	for k in 9:
		var a := r.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rad * r.randf_range(0.3, 0.9)
		var gr: Array = land.greens(r)
		if k % 3 == 0:
			land.broad(g, p, r.randf_range(0.9, 1.4), r, gr[0], gr[1])
		else:
			land.fern(g, p, r.randf_range(0.6, 1.0), r, gr[0], gr[1])
	land.node(g.mesh(land.plant_mat()), parent, false).position = top
	_boulders(parent, c, rad * 1.12, 5, 0.35, 0.9, -0.05, r)
	if skull:
		_nature(parent, "Environment_Skulls", top + Vector3(rad * 0.3, -0.1, -rad * 0.3), 0.35, r.randf() * TAU, false, true)
	if with_canoe:
		var cn := _nature(parent, "canoe", c + Vector3(rad * 0.95, 0.12, rad * 0.5), 4.2, 0.9)
		if cn:
			cn.rotation.z = 0.14   # pulled half up the rock
		_nature(parent, "canoe_paddle", c + Vector3(rad * 0.55, 0.52, rad * 0.15), 4.2, 2.1)

## Broken rocks round a centre, written into one mesh.
func _boulders(parent: Node3D, c: Vector3, ring: float, n: int, smin: float, smax: float, y: float, r: RandomNumberGenerator, moss: float = 0.9, tint: float = 0.08) -> void:
	var g := AaLand.Geo.new()
	for k in n:
		var a := TAU * (k + r.randf() * 0.7) / n
		var s := r.randf_range(smin, smax)
		var b := Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf() * TAU, r.randf_range(-0.3, 0.3))).scaled(Vector3(s, s * 0.72, s))
		var t := Transform3D(b, Vector3(cos(a), 0, sin(a)) * ring * r.randf_range(0.94, 1.1) + Vector3(0, y, 0))
		var src := land.boulder(r.randi() % 6).surface_get_arrays(0)
		var pts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var nms: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
		g.v.append_array(t * pts)
		g.n.append_array(Transform3D(b.orthonormalized(), Vector3.ZERO) * nms)
	var mi := land.node(g.mesh(), parent, true)
	mi.position = c
	mi.material_override = land.rock_mat(tint, moss)

func _make_boat() -> Node3D:
	var b := Node3D.new()
	# The library's canoe with a paddle across it (was a stretched prism, kept below as the fallback).
	if not skull and ResourceLoader.exists(NATURE + "canoe.glb"):
		_nature(b, "canoe", Vector3.ZERO, 5.0, 0.0, false)
		_nature(b, "canoe_paddle", Vector3(0, 0.45, 0.4), 5.0, 1.3, false)
		b.rotation.y = 1.2
		return b
	var hull := MeshInstance3D.new()
	var hm := PrismMesh.new()
	hm.size = Vector3(1.6, 1.0, 6.0)
	hull.mesh = hm
	hull.rotation.z = PI
	hull.position.y = 0.4
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("5a3a22") if not skull else Color("1a0e28")
	hull.material_override = wood
	b.add_child(hull)
	hull.scale = Vector3(0.55, 0.45, 1.0)   # a dugout canoe (Amazonia): low, no mast or sail
	b.rotation.y = 1.2
	return b

## A macaw (was a gull): a body, a long tail and two wings that flap. Returns [node, [left wing, right wing]].
func _make_gull(k: int) -> Array:
	var g := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # wings seen from below keep their colour
	# Scarlet pairs, and one blue-and-gold pair; neon in Skull mode.
	var red := k / 2 != 1
	var cols: Array = [Color("d8261c"), Color("f2b01e"), Color("1c5ac8")] if red else [Color("f0a81a"), Color("2a86d8"), Color("15489a")]
	if skull:
		cols = [Color("29e6ff"), Color("7a5aff"), Color("ff2bd6")]
	var lin: Array = []
	for c in cols:
		lin.append(AaLand._lin((c as Color).lerp(mood.horizon, 0.12)))
	var body := AaLand.Geo.new()
	var up := Vector3.UP
	for a in 6:     # a spindle along -Z, then the tail feathers behind
		var d0 := Vector3(cos(TAU * a / 6.0), sin(TAU * a / 6.0), 0) * 0.11
		var d1 := Vector3(cos(TAU * (a + 1) / 6.0), sin(TAU * (a + 1) / 6.0), 0) * 0.11
		body.tri(Vector3(0, 0.02, -0.42), d0, d1, lin[0], lin[0], lin[0], up)
		body.tri(Vector3(0, 0, 0.4), d1, d0, lin[0], lin[0], lin[0], up)
	for s in [-1.0, 0.0, 1.0]:
		body.tri(Vector3(s * 0.02 - 0.03, 0, 0.3), Vector3(s * 0.02 + 0.03, 0, 0.3), Vector3(s * 0.09, -0.02, 1.15 - absf(s) * 0.2), lin[0], lin[0], lin[2], up)
	var bm := MeshInstance3D.new()
	bm.mesh = body.mesh(mat)
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bm)
	var wings: Array = []
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		g.add_child(pivot)
		var w := AaLand.Geo.new()
		var in_f := Vector3(s * 0.06, 0, -0.18)
		var in_b := Vector3(s * 0.06, 0, 0.2)
		var mid_f := Vector3(s * 0.5, 0.05, -0.26)
		var mid_b := Vector3(s * 0.5, 0.05, 0.22)
		var tip := Vector3(s * 1.05, 0.0, 0.12)
		w.tri(in_f, mid_f, in_b, lin[0], lin[0], lin[1], up)
		w.tri(in_b, mid_f, mid_b, lin[1], lin[0], lin[2], up)
		w.tri(mid_f, tip, mid_b, lin[0], lin[2], lin[2], up)
		var wing := MeshInstance3D.new()
		wing.mesh = w.mesh(mat)
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(wing)
		pivot.set_meta("side", s)
		wings.append(pivot)
	return [g, wings]

## Pollen near the camera, leaves over the islands, petals for the winner.
func _make_ambient() -> void:
	pollen = _particles(45, 6.0, Color(1, 0.98, 0.85, 0.5), 0.02, 0.04)
	pollen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pollen.emission_box_extents = Vector3(7, 2.5, 5)
	pollen.gravity = Vector3(0, 0.02, 0)
	pollen.initial_velocity_min = 0.05
	pollen.initial_velocity_max = 0.25
	pollen.spread = 180.0
	pollen.emitting = true
	add_child(pollen)
	leaves = _particles(22, 7.0, Color("8fb04a"), 0.04, 0.07)
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(14, 2, 18)
	leaves.gravity = Vector3(0, -0.35, 0)
	leaves.angular_velocity_min = -180.0
	leaves.angular_velocity_max = 180.0
	var cg := Gradient.new()
	cg.set_color(0, Color("9cbf4a"))
	cg.set_color(1, Color("e0a040"))
	leaves.color_initial_ramp = cg
	leaves.emitting = true
	add_child(leaves)
	petals = _particles(60, 3.0, Color("ffd36a"), 0.06, 0.1)
	petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	petals.emission_sphere_radius = 2.2
	petals.gravity = Vector3(0, -0.8, 0)
	petals.angular_velocity_min = -300.0
	petals.angular_velocity_max = 300.0
	var pg := Gradient.new()
	pg.set_color(0, Color("ffd36a"))
	pg.set_color(1, Color("ff6a8a"))
	petals.color_initial_ramp = pg
	petals.emitting = false
	add_child(petals)

func _particles(n: int, life: float, col: Color, smin: float, smax: float) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = n
	ps.lifetime = life
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true   # or every particle is a 1 m blob
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_tex
	q.material = m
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

## A 3D-library model (NATURE). shadows off for far or tiny things; keep_mat keeps
## its own colours in Skull mode (bones).
func _nature(parent: Node3D, name: String, pos: Vector3, s: float, rot: float, shadows: bool = true, keep_mat: bool = false) -> Node3D:
	var n := _model(NATURE + name + ".glb", parent, pos, s, rot, keep_mat)
	if n and not shadows:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _kenney(parent: Node3D, name: String, pos: Vector3, s: float, rot: float) -> Node3D:
	return _model(KENNEY + name + ".glb", parent, pos, s, rot, false)

func _model(path: String, parent: Node3D, pos: Vector3, s: float, rot: float, keep_mat: bool) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.scale = Vector3.ONE * s
	n.rotation.y = rot
	parent.add_child(n)
	if not keep_mat:
		land.dress(n)
	return n

# ---------- the level ----------

func rebuild(defs: Array) -> void:
	char_defs = defs
	for c in chars:
		c.queue_free()
	chars = []
	for i in 2:
		var a = AaCharacter.new()
		add_child(a)
		a.build(defs[i], skull)
		chars.append(a)
	_make_scenery()
	rebuild_level()

func rebuild_level() -> void:
	if level:
		level.queue_free()
	_apply_mood()
	level = Node3D.new()
	add_child(level)
	stuck_nodes = []
	var r := RandomNumberGenerator.new()
	r.seed = engine.seed_ + 5
	for k in engine.islands.size():
		_crag(k, r)
	for b in engine.blocks:
		if b.kind == "column":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("ece0c6") if not skull else Color("140a22")
			m.roughness = 0.75
			if skull:
				m.emission_enabled = true
				m.emission = Color("29e6ff") * 0.5
			var col := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = b.r * 0.85
			cc.bottom_radius = b.r
			cc.height = b.top + 2.0
			cc.radial_segments = 16
			col.mesh = cc
			col.position = Vector3(b.x, (b.top - 2.0) / 2.0, b.z)
			col.material_override = m
			level.add_child(col)
			# Fluting: thin darker ribs round the shaft.
			for f in 8:
				var a := TAU * f / 8.0
				var rib := MeshInstance3D.new()
				var bm2 := BoxMesh.new()
				bm2.size = Vector3(0.05, b.top, 0.05)
				rib.mesh = bm2
				rib.position = Vector3(b.x + cos(a) * b.r * 0.93, b.top / 2.0, b.z + sin(a) * b.r * 0.93)
				var rm := m.duplicate()
				rm.albedo_color = m.albedo_color.darkened(0.12)
				rib.material_override = rm
				level.add_child(rib)
			for cap_k in 2:
				var cap := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(b.r * (2.7 - cap_k * 0.4), 0.18, b.r * (2.7 - cap_k * 0.4))
				cap.mesh = bm
				cap.position = Vector3(b.x, b.top + 0.09 - cap_k * 0.18, b.z)
				cap.material_override = m
				level.add_child(cap)
			var foot := MeshInstance3D.new()
			foot.mesh = land.boulder(2)
			foot.scale = Vector3(1.4, 0.9, 1.4)
			foot.position = Vector3(b.x, 0.1, b.z)
			foot.material_override = land.rock_mat(0.1, 1.0)
			level.add_child(foot)
		else:
			# As wide as the engine says at the water, drawn in towards the top (it hits as a full cylinder):
			# the rival must stay in sight past it, the reason the columns went (owner 2026-12-09).
			var tip: float = b.top * 0.9
			var at := Vector3(b.x, 0, b.z)
			var rk := land.node(land.crag(b.r, tip, -1.4, 0.08, int(engine.seed_) % 900 + 3, 36, 12, 1.2, 0.72), level, true)
			rk.position = at
			rk.material_override = land.rock_mat(-0.02, 1.0, 1.0, tip - 0.2)
			var off := r.randf() * 60.0
			land.node(land.cap(b.r * 0.28, off), level, true).position = at + Vector3(0, tip, 0)
			var g := AaLand.Geo.new()
			for k in 4:
				var a := r.randf() * TAU
				var gr: Array = land.greens(r)
				land.fern(g, at + Vector3(cos(a), 0, sin(a)) * b.r * 0.2 + Vector3(0, tip, 0), r.randf_range(0.2, 0.32), r, gr[0], gr[1])
			land.node(g.mesh(land.plant_mat()), level, false)
			_boulders(level, at, b.r * 1.15, 6, 0.3, 0.8, -0.05, r)
	# Behind the rival: two palm islets flank the line (a backdrop to throw at; an
	# overshoot flies between them), and lily pads drift by the shores.
	for it in _islets():
		_islet(level, Vector3(it.x, 0, it.z), it.r, r)
	if not skull:
		for k in 16:
			var isl: Dictionary = engine.islands[k % 2]
			var a := r.randf() * TAU
			var d: float = isl.r * r.randf_range(1.55, 2.6)
			var lp := Vector3(isl.x + cos(a) * d, 0.03, isl.z + sin(a) * d)
			if k % 4 == 1:
				_nature(level, "lily_small", lp, r.randf_range(2.6, 3.6), r.randf() * TAU, false)
			elif k % 4 == 3:
				_nature(level, "lily_large", lp, r.randf_range(2.2, 3.2), r.randf() * TAU, false)
			else:
				_nature(level, "Lilypad", lp, r.randf_range(0.5, 0.9), r.randf() * TAU, false)
	else:
		var far: Dictionary = engine.islands[1]
		_nature(level, "Environment_LargeBones", Vector3(far.x - 5.5, -0.3, far.z + 4.0), 0.6, 0.6, false, true)
	_banner()
	for i in 2:
		chars[i].position = engine.feet(i)
		_face(i, engine.forward(i))

## The two scenery islets behind the rival's island: [{"x", "z", "r"}], from the map itself.
func _islets() -> Array:
	if engine == null or engine.islands.size() < 2:
		return []
	var far: Dictionary = engine.islands[1]
	var fw: Vector3 = engine.forward(0)
	var side := fw.cross(Vector3.UP).normalized()
	var out: Array = []
	for s in [-1.0, 1.0]:
		var p: Vector3 = Vector3(far.x, 0, far.z) + fw * (10.5 + 3.0 * s) + side * s * 7.5   # clear of her outline
		out.append({"x": p.x, "z": p.z, "r": 2.4 + 0.4 * s})
	return out

## One of the two crags with all that grows on it. k 0 = yours, 1 = the rival's.
func _crag(k: int, r: RandomNumberGenerator) -> void:
	var isl: Dictionary = engine.islands[k]
	var c := Vector3(isl.x, 0, isl.z)
	var top: float = isl.top
	var rad: float = isl.r
	var ct := c + Vector3(0, top, 0)
	var off := r.randf() * 60.0
	var rock := land.node(land.crag(rad, top, -1.6, 0.3, int(engine.seed_) % 900 + k * 50, 56, 14), level, true)
	rock.position = c
	rock.material_override = land.rock_mat(0.0, 0.85, 1.0, top - 0.32)
	land.node(land.cap(rad, off), level, false).position = ct
	var tufts := land.node(land.grass(rad, off, 620 if k == 0 else 260, r), level, false)
	tufts.position = ct
	_boulders(level, c, rad * 1.22, 8, 0.45, 1.15, -0.1, r)
	_boulders(level, ct, rad * 0.8, 7, 0.06, 0.17, 0.0, r, 0.2, -0.1)
	var fw: Vector3 = engine.forward(k)
	var side := fw.cross(Vector3.UP)
	var way := atan2(fw.z, fw.x)
	var g := AaLand.Geo.new()
	var hot := AaLand._lin(Color("e23a2e") if not skull else Color("ff2bd6"))
	var pink := AaLand._lin(Color("f06aa8") if not skull else Color("29e6ff"))
	if k == 0:   # the near island: decor to her left, away from the camera
		_nature(level, "statue_obelisk", ct + fw * 0.9 - side * 2.5, 2.0, atan2(fw.x, fw.z) + 0.3)
		# Behind her left shoulder: out of the aiming view, a backdrop when she wins.
		var palm := _nature(level, PALMS[r.randi() % PALMS.size()], ct - fw * 1.9 - side * 2.3, 1.1, r.randf() * TAU)
		if palm:
			palm.rotation.z = 0.1
		var gr: Array = land.greens(r)
		land.heliconia(g, ct + fw * 1.75 - side * 2.25, 1.05, r, gr[0], gr[1])
		gr = land.greens(r)
		land.broad(g, ct - fw * 0.5 - side * 2.75, 1.25, r, gr[0], gr[1])
		gr = land.greens(r)
		land.broad(g, ct - fw * 1.3 - side * 2.5, 0.9, r, gr[0], gr[1], 6)
		# The front rim: low ferns and flowers in the foot of the aiming view, never in the way.
		for j in 11:
			var u := (j - 5.0) / 5.0
			var at: Vector3 = ct + (fw * cos(u * 1.15) + side * sin(u * 1.15)) * rad * r.randf_range(0.86, 0.95)
			gr = land.greens(r)
			match j % 4:
				1:
					land.hibiscus(g, at, r.randf_range(0.42, 0.55), r, gr[0], gr[1], [hot, pink, hot][(j >> 2) % 3])
				3:
					land.broad(g, at, r.randf_range(0.4, 0.55), r, gr[0], gr[1], 6)
				_:
					land.fern(g, at, r.randf_range(0.38, 0.6), r, gr[0], gr[1])
	else:
		# The rival's island: a stone idol and palms behind her (fw here points back at you).
		_nature(level, "statue_head", ct - fw * 2.2 + side * 1.5, 1.7, atan2(fw.x, fw.z) + PI + 0.25)
		var p1 := _nature(level, PALMS[r.randi() % PALMS.size()], ct - fw * 2.4 - side * 1.3, 1.35, r.randf() * TAU)
		if p1:
			p1.rotation.z = -0.12
		_nature(level, PALMS[r.randi() % PALMS.size()], ct - fw * 1.6 - side * 2.3, 1.0, r.randf() * TAU)
		for j in 9:
			var a := PI * (0.02 + 0.96 * j / 8.0)   # the back half of the rim
			var at: Vector3 = ct - fw * (rad * 0.86 * sin(a)) + side * (rad * 0.86 * cos(a))
			var gr: Array = land.greens(r)
			match j % 4:
				0:
					land.fern(g, at, r.randf_range(0.55, 0.8), r, gr[0], gr[1])
				1:
					land.heliconia(g, at, r.randf_range(0.8, 1.05), r, gr[0], gr[1])
				2:
					land.broad(g, at, r.randf_range(0.8, 1.15), r, gr[0], gr[1])
				_:
					land.hibiscus(g, at, r.randf_range(0.5, 0.65), r, gr[0], gr[1], [hot, pink][(j >> 2) % 2])
		for j in 5:     # low ones along the edge you see
			var a := way + (j - 2.0) * 0.5 + r.randf_range(-0.1, 0.1)
			var gr: Array = land.greens(r)
			land.fern(g, ct + Vector3(cos(a), 0, sin(a)) * rad * 0.93, r.randf_range(0.25, 0.38), r, gr[0], gr[1])
	_vines(g, c, rad, top, 34, r)
	land.node(g.mesh(land.plant_mat()), level, true)

## Creepers hanging from the turf round a crag.
func _vines(g: AaLand.Geo, c: Vector3, rad: float, top: float, n: int, r: RandomNumberGenerator) -> void:
	for j in n:
		var a := TAU * (j + r.randf() * 0.8) / n
		var out := Vector3(cos(a), 0, sin(a))
		var gr: Array = land.greens(r)
		land.vine(g, c + out * rad * 1.02 + Vector3(0, top - 0.04, 0), out, clampf(r.randf_range(0.35, 1.5), 0.3, top * 0.8), r, gr[0], gr[1])

## The war banner on the near island: a carved pole, a cross-bar with feathers, cloth that stirs
## (was a red card on a black pole; the wind is gone from the rules, so it only breathes).
func _banner() -> void:
	flag = Node3D.new()
	level.add_child(flag)
	var fw: Vector3 = engine.forward(0)
	flag.position = engine.feet(0) + fw * 2.45 - fw.cross(Vector3.UP) * 2.35
	flag.rotation.y = atan2(-fw.x, -fw.z) + 0.25
	var wood := land.mat(AaLand.PLANT, {"tint": Color("6a4528") if not skull else Color("2a1c40"), "rings": 1.0, "own": 2.0, "glow": 0.2 if skull else 0.0})
	for q in [[2.55, 0.035, Vector3(0, 1.27, 0), 0.0], [0.86, 0.022, Vector3(0, 2.3, 0.04), PI / 2.0]]:
		var pole := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = float(q[1]) * 0.8
		pc.bottom_radius = q[1]
		pc.height = q[0]
		pc.radial_segments = 8
		pole.mesh = pc
		pole.position = q[2]
		pole.rotation.z = q[3]
		pole.material_override = wood
		flag.add_child(pole)
	var cloth := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(0.66, 1.25)
	pm.subdivide_depth = 10
	pm.subdivide_width = 3
	cloth.mesh = pm
	cloth.position = Vector3(0, 1.67, 0.14)   # clear of the pole when it stirs
	cloth.material_override = land.mat(AaLand.BANNER, {"cloth": Color("a8241c") if not skull else Color("2a1050"),
		"mark": Color("e8b850") if not skull else Color("ff2bd6"), "glow": 1.2 if skull else 0.0})
	flag.add_child(cloth)
	var g := AaLand.Geo.new()
	var tips: Array = [Color("d8261c"), Color("1c5ac8"), Color("f2b01e"), Color("1c8a5a"), Color("d8261c")]
	for j in 5:
		var tip := AaLand._lin(tips[j] if not skull else Color("29e6ff"))
		land.leaf(g, Vector3((j - 2) * 0.035, 2.5, 0), PI / 2.0 - (j - 2) * 1.2, 0.42 - absf(j - 2) * 0.05, 0.035, 1.35, 0.35, AaLand._lin(Color("f2e6d0")), tip, 4, 0.7, 0.1, 0.0)
	for s in [-1.0, 1.0]:
		for j in 2:
			land.leaf(g, Vector3(s * (0.4 - j * 0.06), 2.28, 0.05), s * 0.4, 0.34, 0.03, -1.2, 0.4, AaLand._lin(Color("f2e6d0")), AaLand._lin(tips[j] if not skull else Color("ff2bd6")), 4, 0.7, 0.1, 0.1)
	land.node(g.mesh(land.plant_mat()), flag, false)

func _face(i: int, dir: Vector3) -> void:
	chars[i].rotation.y = atan2(dir.x, dir.z)

# ---------- weapons ----------

## A weapon model pointing along -Z (look_at friendly), centred on its grip.
func weapon_mesh(w: int) -> Node3D:
	var n := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("8a5a2a")
	wood.roughness = 0.7
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("e2c78a") if w == 0 else Color("d6dde6")
	metal.metallic = 0.9
	metal.roughness = 0.25
	metal.emission_enabled = true
	metal.emission = Color("29e6ff") * 0.8 if skull else Color(1, 0.9, 0.7) * 0.08
	match w:
		0:
			var shaft := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.016
			c.bottom_radius = 0.018
			c.height = 1.5
			c.radial_segments = 6
			shaft.mesh = c
			shaft.rotation.x = PI / 2.0
			shaft.material_override = wood
			n.add_child(shaft)
			var tip := MeshInstance3D.new()
			var t := CylinderMesh.new()
			t.top_radius = 0.0
			t.bottom_radius = 0.038
			t.height = 0.24
			t.radial_segments = 4
			tip.mesh = t
			tip.rotation.x = -PI / 2.0
			tip.position = Vector3(0, 0, -0.86)
			tip.material_override = metal
			n.add_child(tip)
			for k in 2:
				var band := MeshInstance3D.new()
				var b := CylinderMesh.new()
				b.top_radius = 0.023
				b.bottom_radius = 0.023
				b.height = 0.1 if k == 0 else 0.05
				band.mesh = b
				band.rotation.x = PI / 2.0
				band.position = Vector3(0, 0, 0.1 if k == 0 else 0.62)
				var red := StandardMaterial3D.new()
				red.albedo_color = Color("c0302a") if k == 0 else Color("e8b84a")
				red.metallic = 0.0 if k == 0 else 0.8
				band.material_override = red
				n.add_child(band)
		1:
			var handle := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.02
			c.bottom_radius = 0.024
			c.height = 0.5
			handle.mesh = c
			handle.material_override = wood
			n.add_child(handle)
			for s in [-1.0, 1.0]:
				var head := MeshInstance3D.new()
				var p := PrismMesh.new()
				p.size = Vector3(0.2, 0.17, 0.025)
				head.mesh = p
				head.rotation.z = -PI / 2.0 * s
				head.position = Vector3(0.09 * s, 0.18, 0)
				head.material_override = metal
				head.scale = Vector3.ONE * (1.0 if s > 0 else 0.6)
				n.add_child(head)
		_:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.1
			tm.outer_radius = 0.145
			tm.rings = 24
			tm.ring_segments = 6
			ring.mesh = tm
			ring.material_override = metal
			n.add_child(ring)
			var inner := MeshInstance3D.new()
			var im := TorusMesh.new()
			im.inner_radius = 0.085
			im.outer_radius = 0.1
			im.rings = 24
			im.ring_segments = 4
			inner.mesh = im
			var gold := StandardMaterial3D.new()
			gold.albedo_color = Color("e8b84a")
			gold.metallic = 0.9
			gold.roughness = 0.3
			inner.material_override = gold
			n.add_child(inner)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

func show_projectile(w: int) -> void:
	chase_dir = Vector3.ZERO
	hide_projectile()
	proj = weapon_mesh(w)
	proj_w = w
	proj.scale = Vector3.ONE * 2.0   # reads better far away
	add_child(proj)
	# A small bright spark rides the weapon's head (keeps it findable against any sky).
	var spark := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2.ONE * 0.22
	spark.mesh = sq
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.billboard_keep_scale = true
	sm.albedo_texture = soft_tex
	sm.albedo_color = Color(1, 0.95, 0.8) if not skull else Color("29e6ff")
	spark.material_override = sm
	spark.position = Vector3(0, 0, -0.45) if w == 0 else Vector3.ZERO
	proj.add_child(spark)
	if not engine.shot.is_empty():
		_flash(engine.shot.p, Color(1, 0.95, 0.8), 0.5, 0.12)

func hide_projectile() -> void:
	if proj:
		proj.queue_free()
	proj = null
	trail_mesh.clear_surfaces()

## A weapon left where it landed (not on people), with a little quiver.
func leave_stuck(p: Vector3, v: Vector3, w: int, surface: String) -> void:
	if surface == "water":
		return
	var n := weapon_mesh(w)
	add_child(n)
	var dir := v.normalized()
	n.position = p + dir * (0.35 if w == 0 else 0.05)
	if dir.length() > 0.1:
		n.look_at(n.position + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
	var base_rot := n.rotation
	var tw := n.create_tween()
	for k in 4:
		var amp := 0.06 * (1.0 - k / 4.0)
		tw.tween_property(n, "rotation:x", base_rot.x + amp, 0.05)
		tw.tween_property(n, "rotation:x", base_rot.x - amp, 0.05)
	tw.tween_property(n, "rotation:x", base_rot.x, 0.05)
	stuck_nodes.append(n)
	if stuck_nodes.size() > MAX_STUCK:
		stuck_nodes.pop_front().queue_free()

# ---------- effects ----------

## One-shot soft particles. vel = [min, max], dir/spread, gravity, size range.
func _puff(p: Vector3, n: int, life: float, col: Color, vel: Array, dir: Vector3, spread: float, grav: float, size: Array, additive: bool = false, grow: bool = false) -> void:
	var ps := _particles(n, life, col, size[0], size[1])
	ps.one_shot = true
	ps.explosiveness = 0.92
	ps.direction = dir
	ps.spread = spread
	ps.initial_velocity_min = vel[0]
	ps.initial_velocity_max = vel[1]
	ps.gravity = Vector3(0, grav, 0)
	ps.damping_min = 1.0
	ps.damping_max = 3.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	ps.color_ramp = fade
	if grow:
		var c := Curve.new()
		c.add_point(Vector2(0, 0.5))
		c.add_point(Vector2(1, 1.6))
		ps.scale_amount_curve = c
	if additive:
		(ps.mesh.material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ps.position = p
	add_child(ps)
	ps.emitting = true
	var tw := ps.create_tween()
	tw.tween_interval(life + 0.4)
	tw.tween_callback(ps.queue_free)

## A bright, quickly fading flash (additive billboard).
func _flash(p: Vector3, col: Color, size: float, life: float) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * size
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = soft_tex
	m.albedo_color = col
	m.no_depth_test = true
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = p
	add_child(q)
	var tw := q.create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "scale", Vector3.ONE * 2.2, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(q.queue_free)

## An expanding ring: flat on the water (ripple) or facing the camera (shock).
func _ring(p: Vector3, col: Color, to_size: float, life: float, flat: bool) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 3
	r.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	if not flat:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	r.material_override = m
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.position = p
	r.scale = Vector3(0.1, 0.02 if flat else 0.1, 0.1)
	add_child(r)
	if not flat and cam:
		r.look_at(cam.global_position, Vector3.UP)
		r.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector3(to_size, 0.02 if flat else to_size * 0.15, to_size), life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(r.queue_free)

func burst(p: Vector3, kind: String) -> void:
	var neon := Color("29e6ff")
	match kind:
		"water":
			_puff(p, 34, 1.1, Color(0.9, 0.97, 1.0, 0.9), [3.5, 7.5], Vector3.UP, 14.0, -9.8, [0.12, 0.3])
			_puff(p + Vector3(0, 0.1, 0), 14, 1.4, Color(1, 1, 1, 0.6), [0.6, 1.4], Vector3.UP, 70.0, -0.5, [0.4, 0.8], false, true)
			for k in 3:
				_delay(k * 0.18, _ring.bind(p + Vector3(0, 0.03, 0), Color(1, 1, 1, 0.8 - k * 0.2), 2.0 + k * 1.2, 1.4, true))
		"ground":
			_puff(p, 12, 1.4, Color("c8a878") if not skull else neon, [0.6, 1.8], Vector3.UP, 75.0, -0.3, [0.35, 0.7], false, true)
			_puff(p, 14, 0.7, Color("6a5038"), [1.5, 3.5], Vector3.UP, 45.0, -9.8, [0.04, 0.08])
		"stone":
			_puff(p, 18, 0.45, Color(1, 0.85, 0.5) if not skull else neon, [3.0, 7.0], Vector3.UP, 180.0, -6.0, [0.03, 0.06], true)
			_puff(p, 10, 0.9, Color("bcb0a0"), [1.0, 3.0], Vector3.UP, 90.0, -9.8, [0.05, 0.1])
			_puff(p, 8, 1.2, Color(0.85, 0.8, 0.7, 0.6), [0.4, 1.0], Vector3.UP, 180.0, 0.2, [0.3, 0.6], false, true)
			_flash(p, Color(1, 0.9, 0.6), 0.8, 0.15)
		"hit_head":
			_flash(p, Color(1, 0.85, 0.35) if not skull else Color("ff2bd6"), 1.6, 0.22)
			_ring(p, Color(1, 0.85, 0.4, 0.9) if not skull else Color("ff2bd6"), 2.4, 0.35, false)
			_puff(p, 40, 0.6, Color("ffd04a") if not skull else Color("ff2bd6"), [3.0, 7.0], Vector3.UP, 180.0, -4.0, [0.04, 0.09], true)
		"ko":
			_puff(p, 18, 1.8, Color("c8a878") if not skull else neon, [0.5, 1.5], Vector3.UP, 85.0, -0.2, [0.5, 1.0], false, true)
		_:  # a body hit
			_flash(p, Color(1, 0.97, 0.9) if not skull else neon, 1.1, 0.16)
			_ring(p, Color(1, 1, 1, 0.75) if not skull else neon, 1.6, 0.3, false)
			_puff(p, 24, 0.5, Color(1, 0.95, 0.8) if not skull else neon, [2.0, 5.0], Vector3.UP, 180.0, -4.0, [0.03, 0.07], true)

func _delay(t: float, f: Callable) -> void:
	var tw := create_tween()
	tw.tween_interval(t)
	tw.tween_callback(f)

## Gold petals round the winner (on) or stop them (off).
func celebrate(i: int, on: bool) -> void:
	if petals == null:
		return
	if on:
		petals.position = engine.feet(i) + Vector3(0, 3.0, 0)
		petals.emitting = true
	else:
		petals.emitting = false

# ---------- per frame ----------

## st: "view" (seat the camera follows), "aiming" (seat aiming or -1),
## "show_ribbon", "eagle" (bool), "kill" (victim or -1), "winner", "zoom" 0..1.
## "chase" (bool): the camera follows the throw in flight, then holds where it landed.
func tick(delta: float, st: Dictionary) -> void:
	_time += delta
	var view: int = st.get("view", 0)
	var aiming: int = st.get("aiming", -1)
	var wv: float = engine.wind / engine.WIND_MAX
	for i in 2:
		var dir: Vector3 = engine.forward(i)
		if aiming == i or (not engine.shot.is_empty() and engine.shot.owner == i):
			dir = engine.direction(i, engine.yaw_of(i), 0.0)
		var target_rot := atan2(dir.x, dir.z)
		chars[i].rotation.y = lerp_angle(chars[i].rotation.y, target_rot, minf(1.0, delta * 8.0))
		chars[i].set_wind(wv)
		# Knockback (2026-12-01): she slides to where the hit shoved her (engine _shove).
		chars[i].position = chars[i].position.lerp(engine.feet(i), minf(1.0, delta * 7.0))
	# Wind everywhere: sky clouds, water, grass, leaves, pollen.
	sky_mat.set_shader_parameter("wind", Vector2(0.012 + wv * 0.03, 0.006))
	if leaves:
		leaves.gravity = engine.forward(engine.turn) * engine.wind * 0.9 + Vector3(0, -0.35, 0)   # the wind blows along the line
		leaves.position = Vector3(engine.feet(view).x, engine.feet(view).y + 2.0, engine.feet(view).z + 8.0)
	if pollen:
		pollen.gravity = engine.forward(engine.turn) * engine.wind * 0.25 + Vector3(0, 0.02, 0)
		pollen.position = cam.global_position + (cam.global_transform.basis.z * -11.0)
	# Gulls circle and flap; the boat bobs.
	for g in gulls:
		var node: Node3D = g[0]
		var a: float = g[5] + _time * g[4]
		var c: Vector3 = g[1]
		node.position = c + Vector3(cos(a) * g[2], g[3] + sin(_time * 0.7 + g[5]) * 0.6, sin(a) * g[2])
		node.rotation.y = -a + (PI if g[4] > 0 else 0.0)
		var flap := sin(_time * 7.0 + g[5]) * 0.55
		for wing in g[6]:
			wing.rotation.z = flap * float(wing.get_meta("side"))
	if boat:
		boat.position.y = sin(_time * 0.8) * 0.15
		boat.rotation.z = sin(_time * 0.6) * 0.04
		boat.position.x = 20.0 + sin(_time * 0.02) * 6.0
	# The throw in flight.
	if not engine.shot.is_empty():
		chase_p = engine.shot.p
		var hv := Vector3(engine.shot.v.x, 0, engine.shot.v.z)
		if hv.length() > 0.5:
			chase_dir = hv.normalized()
	if proj and not engine.shot.is_empty():
		var s: Dictionary = engine.shot
		proj.position = s.p
		var v: Vector3 = s.v
		match proj_w:
			0:
				proj.look_at(proj.position + v, Vector3.UP)
			1:
				proj.look_at(proj.position + Vector3(v.x, 0, v.z), Vector3.UP)
				proj.rotate_object_local(Vector3.RIGHT, -s.age * 16.0)
			_:
				proj.rotation = Vector3(0.1, s.age * 25.0, 0.0)
		_draw_trail(s.trail, s.p)
	_draw_ribbon(st)
	_camera(delta, st, view)

## The glowing trail behind the throw: a ribbon facing the camera, widest and
## brightest at the head.
func _draw_trail(pts: Array, head: Vector3) -> void:
	trail_mesh.clear_surfaces()
	var all: Array = pts.duplicate()
	all.append(head)
	if all.size() < 2:
		return
	var eye: Vector3 = cam.global_position
	var base_col := Color(1.0, 0.92, 0.75) if not skull else Color(0.16, 0.9, 1.0)
	if proj_w == 2 and not skull:
		base_col = Color(1.0, 0.8, 0.35)
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := all.size()
	for k in n:
		var p: Vector3 = all[k]
		var nxt: Vector3 = all[mini(k + 1, n - 1)]
		var prv: Vector3 = all[maxi(k - 1, 0)]
		var along := (nxt - prv).normalized()
		var side := along.cross((eye - p).normalized()).normalized()
		var a := float(k) / (n - 1)
		var w := 0.025 + a * a * 0.09
		var c := Color(base_col, a * 0.95)
		trail_mesh.surface_set_color(c)
		trail_mesh.surface_set_uv(Vector2(0, a))
		trail_mesh.surface_add_vertex(p + side * w)
		trail_mesh.surface_set_color(c)
		trail_mesh.surface_set_uv(Vector2(1, a))
		trail_mesh.surface_add_vertex(p - side * w)
	trail_mesh.surface_end()

## The aim ribbon: striped, the first stretch of the arc without the wind;
## gold dots all the way with the wind when 🦅 Eagle Eye is on.
## Plus the ghost: the previous throw's whole flight, see-through, while she aims again.
func _draw_ribbon(st: Dictionary) -> void:
	ribbon_mesh.clear_surfaces()
	var i: int = st.get("aiming", -1)
	var gi: int = st.get("ghost", -1)
	var ghost: PackedVector3Array = PackedVector3Array()
	if gi >= 0 and gi < engine.last.size() and not (engine.last[gi] as Dictionary).is_empty():
		ghost = engine.last[gi].pts
	var aim_on: bool = i >= 0 and st.get("show_ribbon", false)
	if ghost.size() < 2 and not aim_on:
		return
	ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if ghost.size() >= 2:
		var gside: Vector3 = engine.forward(gi).cross(Vector3.UP).normalized()
		var gcol := Color(1, 1, 1, 0.28) if not skull else Color(0.16, 0.9, 1.0, 0.28)
		for k in ghost.size() - 1:
			_quad(ghost[k] - gside * 0.045, ghost[k] + gside * 0.045, ghost[k + 1] + gside * 0.045, ghost[k + 1] - gside * 0.045, gcol)
	if not aim_on:
		ribbon_mesh.surface_end()
		return
	var w: int = engine.fighters[i].weapon
	var wpn: Dictionary = engine.WEAPONS[w]
	var v: Vector3 = engine.direction(i, engine.yaw_of(i), engine.angle_of(i)) * float(wpn.speed)
	var p0: Vector3 = engine.hand(i)
	var pts: Array = []
	for k in 26:
		var t := 0.06 + k * 0.03
		pts.append(p0 + v * t + Vector3(0, -0.5 * float(wpn.g) * t * t, 0))
	var side: Vector3 = engine.forward(i).cross(Vector3.UP).normalized()
	var pulse := 0.75 + 0.25 * sin(_time * 6.0)
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var fade := 1.0 - float(k) / pts.size()
		var col := (Color(1, 1, 1, fade * pulse) if k % 2 == 0 else Color(0.43, 0.85, 1.0, fade * pulse)) if not skull else (Color(0.16, 0.9, 1.0, fade) if k % 2 == 0 else Color(1.0, 0.17, 0.84, fade))
		var wdt := 0.06 - k * 0.0015
		_quad(a - side * wdt, a + side * wdt, b + side * wdt, b - side * wdt, col)
	if st.get("eagle", false):
		var path: PackedVector3Array = engine.path(i, w)
		for k in range(0, path.size(), 2):
			var c: Vector3 = path[k]
			_quad(c - side * 0.07 + Vector3(0, 0.07, 0), c + side * 0.07 + Vector3(0, 0.07, 0), c + side * 0.07 - Vector3(0, 0.07, 0), c - side * 0.07 - Vector3(0, 0.07, 0), Color("ffc24a"))
	ribbon_mesh.surface_end()

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for p in [a, b, c, a, c, d]:
		ribbon_mesh.surface_set_color(col)
		ribbon_mesh.surface_add_vertex(p)

func _shoulder(view: int, aim_yaw: bool, wide: float = 0.0) -> Array:
	var f: Vector3 = engine.feet(view)
	var fw: Vector3 = engine.direction(view, engine.yaw_of(view) * 0.85, 0.0) if aim_yaw else engine.forward(view)
	var right := fw.cross(Vector3.UP).normalized()
	var pos := f + Vector3(0, 2.4, 0) + right * 1.0 - fw * 3.7
	var look := f + Vector3(0, 1.0, 0) + fw * 20.0 + right * 0.3
	# Aiming (owner, 2026-11-26): pulled back and lower so ~80% of her body shows.
	var wpos := f + Vector3(0, 1.7, 0) + right * 1.25 - fw * 5.0
	var wlook := f + Vector3(0, 0.8, 0) + fw * 9.0 + right * 0.3
	return [pos.lerp(wpos, wide), look.lerp(wlook, wide)]

func _camera(delta: float, st: Dictionary, view: int) -> void:
	var kill: int = st.get("kill", -1)
	var winner: int = st.get("winner", -1)
	var zoom: float = st.get("zoom", 0.0)
	aim_wide = move_toward(aim_wide, 1.0 if st.get("my_aim", false) else 0.0, delta * 2.5)
	var sh := _shoulder(view, st.get("aiming", -1) == view, aim_wide)
	var want_pos: Vector3 = sh[0]
	var want_look: Vector3 = sh[1]
	var k := minf(1.0, delta * 5.0)
	if intro_t >= 0.0:
		# Intro flyover: from in front of the rival, up over the water, down to your shoulder.
		intro_t += delta
		var u := clampf(intro_t / INTRO_LEN, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var rv: Vector3 = engine.feet(1 - intro_view)
		var rfw: Vector3 = engine.forward(1 - intro_view)
		var a_pos := rv + rfw * 3.6 + Vector3(0, 1.5, 0) + rfw.cross(Vector3.UP) * 0.9
		var a_look := rv + Vector3(0, 1.3, 0)
		var mid: Vector3 = (a_pos + (sh[0] as Vector3)) / 2.0 + Vector3(0, 7.0, 0)
		want_pos = a_pos.lerp(mid, e).lerp(mid.lerp(sh[0], e), e)
		want_look = a_look.lerp(sh[1], smoothstep(0.25, 1.0, u))
		k = 1.0
		if u >= 1.0:
			intro_t = -1.0
	elif kill >= 0 and zoom > 0.0:
		var vf: Vector3 = engine.feet(kill)
		var toward: Vector3 = engine.forward(kill)
		var side := toward.cross(Vector3.UP).normalized()
		var kp := vf + Vector3(0, 1.5, 0) + side * 2.6 + toward * 1.6
		var kl := vf + Vector3(0, 1.1, 0)
		if not engine.shot.is_empty():
			kl = kl.lerp(engine.shot.p, 0.35)
		want_pos = want_pos.lerp(kp, zoom)
		want_look = want_look.lerp(kl, zoom)
		k = minf(1.0, delta * 3.0)
	elif st.get("chase", false) and chase_dir != Vector3.ZERO:
		# Chase cam (2026-11-25): behind and above the throw, looking where it's going;
		# once it lands the camera holds there, so you see whether it hit.
		var side := chase_dir.cross(Vector3.UP).normalized()
		want_pos = chase_p - chase_dir * 4.2 + Vector3(0, 1.6, 0) + side * 0.8
		want_look = chase_p + chase_dir * 6.0 + Vector3(0, -0.4, 0)
		k = minf(1.0, delta * 6.0)
	elif winner >= 0:
		var wf: Vector3 = engine.feet(winner)
		var wfw: Vector3 = engine.forward(winner)
		# A slow arc round the winner.
		var orbit := sin(_time * 0.25) * 0.5
		var dirw := wfw.rotated(Vector3.UP, orbit)
		want_pos = wf + Vector3(0, 1.45, 0) + dirw * 3.4 + dirw.cross(Vector3.UP) * 0.8
		want_look = wf + Vector3(0, 1.05, 0)
		# The results sit at the side (owner, 2026-11-26): keep the dance clear of them.
		if win_side != 0.0:
			want_look += dirw.cross(Vector3.UP).normalized() * 0.9 * win_side
		k = minf(1.0, delta * 2.0)
	else:
		# Breathing: the shoulder cam drifts a hand's width, so the view never feels frozen.
		want_pos += Vector3(sin(_time * 0.45) * 0.06, sin(_time * 0.6) * 0.04, 0)
	cam_pos = cam_pos.lerp(want_pos, k)
	cam_look = cam_look.lerp(want_look, k)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * view3d_shake * 0.07
	cam.position = cam_pos + jolt
	if cam_pos.distance_to(cam_look) > 0.01:
		cam.look_at(cam_look + jolt, Vector3.UP)
	cam.fov = lerpf(52.0, 44.0, zoom) if kill >= 0 else lerpf(52.0, 58.0, aim_wide)

## Jumps the camera straight to where it's going (new fight, new view).
func snap_camera(view: int) -> void:
	var sh := _shoulder(view, false)
	cam_pos = sh[0]
	cam_look = sh[1]
	cam.position = cam_pos
	cam.look_at(cam_look, Vector3.UP)

## The intro flyover for a new fight (the game shows the VS card meanwhile).
func start_intro(view: int) -> void:
	intro_view = view
	intro_t = 0.0

func skip_intro() -> void:
	if intro_t >= 0.0:
		intro_t = INTRO_LEN

## Screen point of a world point (for the HUD's floating numbers); null when behind.
func screen_of(p: Vector3):
	if cam.is_position_behind(p):
		return null
	return cam.unproject_position(p)

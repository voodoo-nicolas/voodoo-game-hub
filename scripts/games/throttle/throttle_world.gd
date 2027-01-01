extends "res://scripts/games/throttle/throttle_shapes.gd"

## Throttle: the 3D world. It only SHOWS a race: throttle_engine.gd decides everything. This file holds the light, the sky,
## the cameras and the bikes in motion (BikeView); the country is built by throttle_land.gd, what stands on it by
## throttle_scenery.gd, the bikes' shapes by throttle_bikes.gd, shaders and weather by throttle_fx.gd.
## `quality` picks how much of it a device gets (THR_QUALITY=0..2 in the environment overrides it for review shots).

const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const Eng = preload("res://scripts/games/throttle/throttle_engine.gd")
const Bikes = preload("res://scripts/games/throttle/throttle_bikes.gd")
const Land = preload("res://scripts/games/throttle/throttle_land.gd")
const Scenery = preload("res://scripts/games/throttle/throttle_scenery.gd")
const Fx = preload("res://scripts/games/throttle/throttle_fx.gd")
const Plants = preload("res://scripts/games/throttle/throttle_plants.gd")
const Light = preload("res://scripts/games/throttle/throttle_light.gd")
const Ghosts = preload("res://scripts/games/throttle/throttle_ghosts.gd")

## g1, g2 = what grows or lies on the flat; rock on the steep; trail = the course's own earth. kind: 1 sand, 2 grass, 3 snow, 0 bare.
const THEMES := {
	"forest": {"sky": Color("3d86d8"), "hz": Color("f2dcb4"), "sun": Color("ffe9c4"), "sun_e": 1.32, "high": 30.0, "fog": Color("e6dcc0"), "fog_d": 0.0016,
		"g1": Color("3f7f2c"), "g2": Color("6f9c38"), "rock1": Color("968d80"), "rock2": Color("625b52"), "dirt": Color("7d5835"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 2, "glow": 0.0, "trail": Color("b07e4e"), "mud": Color("4b301b"), "sand": Color("cfa765"), "water": Color("1f6f86")},
	"desert": {"sky": Color("2f8fd6"), "hz": Color("f9d9a2"), "sun": Color("ffedcc"), "sun_e": 1.45, "high": 33.0, "fog": Color("f3cf9c"), "fog_d": 0.0015,
		"g1": Color("d8a460"), "g2": Color("edca8e"), "rock1": Color("c8643a"), "rock2": Color("8f3f28"), "dirt": Color("b96f3c"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 1.0, "kind": 1, "glow": 0.0, "trail": Color("cc8450"), "mud": Color("6a3a20"), "sand": Color("ecc07a"), "water": Color("2a8f8c")},
	"jungle": {"sky": Color("5a9cc4"), "hz": Color("dcebd0"), "sun": Color("fff3d0"), "sun_e": 1.2, "high": 42.0, "fog": Color("cfe2c4"), "fog_d": 0.0031,
		"g1": Color("215f27"), "g2": Color("43882e"), "rock1": Color("77806a"), "rock2": Color("474f42"), "dirt": Color("5f3f24"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 2, "glow": 0.0, "trail": Color("8f6038"), "mud": Color("3a2413"), "sand": Color("b98a52"), "water": Color("3b7560")},
	"snow": {"sky": Color("3f82cc"), "hz": Color("e6eef8"), "sun": Color("fff0dc"), "sun_e": 1.2, "high": 27.0, "fog": Color("dce7f4"), "fog_d": 0.0022,
		"g1": Color("e4edf6"), "g2": Color("f8fbff"), "rock1": Color("7f899a"), "rock2": Color("4d5666"), "dirt": Color("a9b4c2"), "snow": Color("e6eef7"), "snow_from": -999.0,
		"bands": 0.0, "kind": 3, "glow": 0.0, "trail": Color("cdd8e4"), "mud": Color("5a4a3c"), "sand": Color("cfd8e2"), "water": Color("1c5f8c")},
	"volcano": {"sky": Color("1c0c10"), "hz": Color("8a3014"), "sun": Color("ffb88a"), "sun_e": 1.05, "high": 34.0, "fog": Color("5a2414"), "fog_d": 0.0026,
		"g1": Color("2b272b"), "g2": Color("453c3f"), "rock1": Color("5c4c4a"), "rock2": Color("2b2326"), "dirt": Color("5d4a44"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.35, "kind": 0, "glow": 1.0, "trail": Color("9a8074"), "mud": Color("2a2020"), "sand": Color("7a6a60"), "water": Color("ff5a1a")},
	"wild": {"sky": Color("2f6fb4"), "hz": Color("f6d9ae"), "sun": Color("ffdfae"), "sun_e": 1.42, "high": 24.0, "fog": Color("d9cdb8"), "fog_d": 0.0021,
		"g1": Color("6b6a2a"), "g2": Color("a8853a"), "rock1": Color("8e8f94"), "rock2": Color("53555c"), "dirt": Color("6d4c30"), "snow": Color("f2f6ff"), "snow_from": 9999.0,
		"bands": 0.12, "kind": 2, "glow": 0.0, "trail": Color("93693f"), "mud": Color("3c2718"), "sand": Color("b99a62"), "water": Color("245a68")},
	"arena": {"sky": Color("060918"), "hz": Color("1c2550"), "sun": Color("f0f3ff"), "sun_e": 1.15, "high": 58.0, "fog": Color("1a2348"), "fog_d": 0.0012,
		"g1": Color("7a5c40"), "g2": Color("90704c"), "rock1": Color("8a6a4a"), "rock2": Color("5a4030"), "dirt": Color("7a5a3c"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 0, "glow": 0.0, "trail": Color("bd8550"), "mud": Color("40281a"), "sand": Color("d8ac6c"), "water": Color("1f6f86")},
}
const GHOST := 100          # ids from here on belong to ghosts
const GHOST_COLORS := {"best": Color("4fe0ff"), "last": Color("c9d6e6"), "world": Color("ffd23f")}
const SKIDS := 420
const CHUNK := 40
const CHUNK_HEAVY := 10
const THIN_FROM := 90

var engine
var track: Dictionary = {}
var pal: Dictionary = {}
var skin := "classic"
var looks := {}             # bike id -> {"bike", "col", "rider", "shine", "trail"}; the game fills it
var land
var light                   # throttle_light.gd: glare, shafts, lanterns, storm
var bikes: Array = []       # BikeView
var ghosts: Array = []
var ghost_looks: Array = []
var cams: Array = []        # [{cam, bike, yaw, fov, orbit, y}]
var clock := 0.0
var quality := 2
var whole := false
var crowd_mat: ShaderMaterial = null
var start_lamps: Array = []
var _preview: BikeView = null
var _root: Node3D
var _lit: StandardMaterial3D
var _car: StandardMaterial3D
var _cloth: StandardMaterial3D
var _shine: StandardMaterial3D
var _glow: StandardMaterial3D
var _puff_mat: StandardMaterial3D
var _puff_mesh: QuadMesh
var _clod_mesh: ArrayMesh
var _leaf_mat: ShaderMaterial
var _stone_mat: ShaderMaterial
var _flame_mesh: ArrayMesh
var _blob: ImageTexture
var _env: Environment
var _sun: DirectionalLight3D
var _air: CPUParticles3D = null
var _atlas_before := -1
var _skids: MultiMesh
var _skid_i := 0
static var _sky_cache := {}

func _ready() -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	if OS.has_feature("web") or str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "gl_compatibility":
		quality = 0
	elif OS.has_feature("mobile") or ("Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)):
		quality = 1
	if OS.get_environment("THR_QUALITY") != "":
		quality = clampi(int(OS.get_environment("THR_QUALITY")), 0, 2)
	_lit = StandardMaterial3D.new()
	_lit.vertex_color_use_as_albedo = true
	_lit.vertex_color_is_srgb = true
	_lit.roughness = 0.9
	_lit.metallic_specular = 0.0
	_lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_car = _lit.duplicate()
	_car.roughness = 0.36
	_car.metallic_specular = 0.55
	if quality > 0:
		_car.rim_enabled = true
		_car.rim = 0.3
		_car.rim_tint = 0.4
	_cloth = _car.duplicate()
	_cloth.roughness = 0.72
	_cloth.metallic_specular = 0.22
	_shine = _car.duplicate()
	_shine.roughness = 0.16
	_shine.metallic_specular = 1.0
	_shine.rim_enabled = true
	_shine.rim = 0.4
	_shine.rim_tint = 0.6
	_glow = StandardMaterial3D.new()
	_glow.vertex_color_use_as_albedo = true
	_glow.vertex_color_is_srgb = true
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	if quality > 0:
		_glow.albedo_color = Color(1.7, 1.7, 1.7)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = ProceduralSkyMaterial.new()
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.2
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if quality > 0:
		_env.glow_enabled = true
		_env.glow_intensity = 0.7
		_env.glow_strength = 1.0
		_env.glow_bloom = 0.0
		_env.glow_hdr_threshold = 1.05
		_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		if quality == 1:
			for lv in 7:
				_env.set_glow_level(lv, 1.0 if lv in [2, 4] else 0.0)
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = 1.14
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-40, 35, 0)
	_sun.shadow_enabled = quality > 0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 120.0 if quality == 2 else 44.0
	_sun.shadow_bias = 0.06
	_sun.shadow_normal_bias = 1.2
	_sun.shadow_opacity = 0.66
	_sun.shadow_blur = 1.2
	add_child(_sun)
	if quality == 1:
		_atlas_before = int(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size"))
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	var fst := new_st()
	cyl(fst, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), 0.1, 0.0, 0.75, Color("ff8a1a"), 8)
	cyl(fst, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, -0.02)), 0.055, 0.0, 0.5, Color("fff3b0"), 8)
	_flame_mesh = fst.commit()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) * clampf(1.6 - r, 0.0, 1.0)))
	_blob = ImageTexture.create_from_image(img)
	_puff_mat = StandardMaterial3D.new()
	_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cloud := FastNoiseLite.new()
	cloud.seed = 12
	cloud.frequency = 0.045
	cloud.fractal_octaves = 3
	var smoke := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var q := Vector2(x - 31.5, y - 31.5) / 31.5
			var v := cloud.get_noise_2d(x, y) * 0.5 + 0.5
			var soft := clampf(1.0 - q.length() * (1.0 + 0.5 * v), 0.0, 1.0)
			var lit := clampf(0.86 - 0.16 * q.y + 0.25 * (v - 0.5), 0.0, 1.0)      # lighter on top
			smoke.set_pixel(x, y, Color(lit, lit, lit, soft * soft * (3.0 - 2.0 * soft) * (0.45 + 0.75 * v)))
	smoke.generate_mipmaps()
	_puff_mat.albedo_texture = ImageTexture.create_from_image(smoke)
	_puff_mat.vertex_color_use_as_albedo = true
	_puff_mat.vertex_color_is_srgb = true
	_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_puff_mat.billboard_keep_scale = true
	_puff_mesh = QuadMesh.new()
	_puff_mesh.size = Vector2(1.0, 1.0)
	# a lump of earth: a few flat faces, no two alike
	var lump := new_st()
	var lr := RandomNumberGenerator.new()
	lr.seed = 4
	var ico: Array = [Vector3(0, 1, 0), Vector3(0.9, 0.3, 0), Vector3(0.2, 0.3, 0.9), Vector3(-0.8, 0.35, 0.4), Vector3(-0.6, 0.2, -0.8), Vector3(0.4, 0.4, -0.8), Vector3(0.1, -0.7, 0.1)]
	for k in ico.size():
		ico[k] = (ico[k] as Vector3) * lr.randf_range(0.7, 1.25) * 0.062
	for k in 5:
		var a: Vector3 = ico[1 + k]
		var b: Vector3 = ico[1 + (k + 1) % 5]
		for tri in [[ico[0], a, b], [ico[6], b, a]]:
			var nrm := ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0]).normalized()
			for q in tri:
				lump.set_normal(nrm if nrm.dot(q) > 0.0 else -nrm)
				lump.set_color(Color.WHITE)
				lump.add_vertex(q)
	_clod_mesh = lump.commit()

func _exit_tree() -> void:
	if _atlas_before > 0:
		RenderingServer.directional_shadow_atlas_set_size(_atlas_before, bool(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/16_bits")))
		_atlas_before = -1

func is_night() -> bool:
	return track.has("theme") and (track.theme in ["arena", "volcano"] or _voodoo())

## Headlights on: night, dusk, a storm.
func is_dark() -> bool:
	return is_night() or (track.has("theme") and Light.is_dark(track))

func _voodoo() -> bool:
	return skin == "voodoo"

func _neon() -> Color:
	return Color("39ff14") if _voodoo() else Color("ffd23f")

func set_skin(name_: String) -> void:
	if skin == name_:
		return
	skin = name_
	if engine != null and not track.is_empty():
		load_race(engine)

func _mesh(st: SurfaceTool, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Fx.sunny(st.commit())
	mi.material_override = mat
	(parent if parent != null else _root).add_child(mi)
	return mi

## A word standing in the world (`high` metres tall), facing the riders who come up the trail.
func word(text: String, xf: Transform3D, high: float, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 180
	lbl.pixel_size = high / 180.0
	lbl.outline_size = 0
	lbl.modulate = col
	lbl.shaded = false
	lbl.double_sided = false
	var f := load("res://games/throttle/fonts/title.ttf") if ResourceLoader.exists("res://games/throttle/fonts/title.ttf") else null
	if f != null:
		lbl.font = f
	lbl.transform = xf
	_root.add_child(lbl)

## Skull mode: the same country at a witching hour.
func _palette(theme: String) -> Dictionary:
	var p: Dictionary = (THEMES[theme] as Dictionary).duplicate()
	if theme == "snow":
		p.snow = Color("e2ebf5")
	if not _voodoo() and track.has("id"):
		Light.paint(p, track)
	if _voodoo():
		p.sky = Color("07040f")
		p.hz = Color("35124a") if theme != "volcano" else Color("123a12")
		p.sun = Color("b9a0ff")
		p.sun_e = 1.3
		p.fog = Color("1e0c2c")
		for key in ["g1", "g2", "rock1", "rock2", "dirt", "trail", "sand", "snow"]:
			var c: Color = (p[key] as Color).darkened(0.42).lerp(Color("4a2a78"), 0.3)
			var least := 0.34 if key in ["trail", "dirt", "sand"] else 0.23      # earth-coloured country went black: the trail must show
			var bright: float = maxf(c.r, maxf(c.g, c.b)) * 0.6 + (c.r + c.g + c.b) * 0.4 / 3.0
			if bright < least:
				c = Color(c.r * least / bright, c.g * least / bright, c.b * least / bright)
			p[key] = c
		p.water = Color("1a5a3a")
		if float(p.glow) > 0.0:
			p.glow = 0.5
	return p

func _apply_sky(p: Dictionary) -> void:
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	sky.sky_top_color = p.sky
	sky.sky_horizon_color = p.hz
	sky.ground_horizon_color = p.hz
	sky.ground_bottom_color = (p.hz as Color).darkened(0.3)
	var night := is_night()
	_env.ambient_light_color = (p.sky as Color).lerp(p.hz, 0.5).lerp(Color.WHITE, 0.5)
	_env.ambient_light_energy = 0.95 if _voodoo() else float(Light.MOODS[Light.mood_of(track)].get("amb", 0.7 if night else 0.56))
	_env.background_energy_multiplier = 1.0
	_env.fog_light_color = p.fog
	_env.fog_density = p.fog_d
	_sun.light_color = p.sun
	_sun.rotation_degrees = Vector3(-float(p.high), 35.0 + 40.0 * (int(track.index) % 3), 0)
	_sun.light_energy = float(p.sun_e)
	_env.glow_enabled = quality == 2 or (quality == 1 and (night or Light.mood_of(track) in ["aurora", "fire", "show"]))
	_env.glow_hdr_threshold = 1.05


# ---------- building a race ----------

func load_race(p_engine) -> void:
	for part in race_steps(p_engine):
		part.call()

## The same in pieces (warm_start.gd builds a race behind the menu, a piece a frame).
func race_steps(p_engine) -> Array:
	return [_race_base.bind(p_engine), _race_land, _race_scenery, _race_rest]

func race_root() -> Node3D:
	return _root

func _race_base(p_engine) -> void:
	engine = p_engine
	track = engine.track
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	add_child(_root)
	bikes.clear()
	ghosts.clear()
	start_lamps.clear()
	for c in cams:
		if is_instance_valid(c.cam):
			c.cam.queue_free()
	cams.clear()
	pal = _palette(str(track.theme))
	_apply_sky(pal)
	_sky_cover()

func _race_land() -> void:
	land = Land.new()
	land.build(self)
	if track.theme != "arena":
		var base := (pal.g1 as Color).lerp(pal.rock2, 0.55).lerp(pal.hz, 0.22)
		if track.theme == "snow" and not _voodoo():
			base = Color("8296b4")
		elif track.theme == "forest" and not _voodoo():
			base = Color("66788c")       # grey-blue rock under the snow, not the beige of the haze
		Fx.ridges(self, land.mid, float(land.span) + 205.0, base)

func _race_scenery() -> void:
	_leaf_mat = Plants.material(0.42 if _voodoo() else 0.0)
	_stone_mat = Fx.stone_material(self)
	var sc := Scenery.new()
	sc.build(self)

func _race_rest() -> void:
	light = Light.new()
	light.setup(self)
	_air = Fx.air(self)
	_skids = MultiMesh.new()
	_skids.transform_format = MultiMesh.TRANSFORM_3D
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.14, 1.0)
	_skids.mesh = strip
	_skids.instance_count = SKIDS
	_skids.visible_instance_count = 0
	_skid_i = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _skids
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color((pal.trail as Color).darkened(0.6), 0.5)
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(node)
	for b in engine.bikes:
		var v := BikeView.new()
		v.setup(self, b.id)
		_root.add_child(v)
		bikes.append(v)
	update(0.0)

func lay_skid(p: Vector3, heading: float, slope: float, length: float) -> void:
	if _skids == null:
		return
	var b := Basis(Vector3.UP, -heading - PI / 2.0) * Basis(Vector3.RIGHT, slope)
	_skids.set_instance_transform(_skid_i % SKIDS, Transform3D(b.scaled_local(Vector3(1, 1, maxf(length, 0.3))), p))
	_skid_i += 1
	_skids.visible_instance_count = mini(_skid_i, SKIDS)

## What the wheels throw up from surface `kind`.
func dust_of(kind: int) -> Color:
	match kind:
		Tracks.GRAVEL: return Color("a9a49c")
		Tracks.MUD: return (pal.mud as Color).lightened(0.12)
		Tracks.SAND: return (pal.sand as Color).lightened(0.1)
		Tracks.WATER: return Color("e8f6ff")
		Tracks.GRASS: return (pal.dirt as Color).lerp(pal.g2, 0.35)
		Tracks.SNOW, Tracks.ICE: return (pal.snow as Color).lightened(0.4)
		Tracks.ROCK: return (pal.rock1 as Color).lightened(0.2)
	return (pal.trail as Color).lightened(0.28)

## Clouds by day, stars by night: a picture wrapped round the sky (added to its colours). Painted
## once per kind and kept.
func _sky_cover() -> void:
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	var night: bool = (pal.sky as Color).get_luminance() < 0.2
	var key := "night" if night else "day"
	if not night and not _sky_cache.has(key) and Fx.art("clouds") != null:
		_sky_cache[key] = Fx.art("clouds")   # painted heaps (tools/road_rage_art.py); the noise below is the spare
	if not _sky_cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var img: Image
		if night:
			img = Image.create(2048, 1024, false, Image.FORMAT_RGB8)
			img.fill(Color.BLACK)
			for i in 1100:
				var up := rng.randf()                      # how high: more stars overhead than at the rim
				var y := int((1.0 - up) * 500.0)
				var x := rng.randi_range(0, 2047)
				var b := rng.randf_range(0.35, 1.0)
				img.set_pixel(x, y, Color(b, b, b * rng.randf_range(0.8, 1.0)))
				if b > 0.85:
					img.set_pixel((x + 1) % 2048, y, Color(b, b, b) * 0.6)
					img.set_pixel(x, mini(y + 1, 1023), Color(b, b, b) * 0.6)
		else:
			# soft heaps of cloud, thicker towards the horizon: noise read on the sky's own sphere, so no seam
			var noise := FastNoiseLite.new()
			noise.seed = 7
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			noise.fractal_octaves = 4
			noise.frequency = 1.0
			img = Image.create(256, 128, false, Image.FORMAT_RGB8)
			img.fill(Color.BLACK)
			for y in 64:
				var el := (0.5 - (y + 0.5) / 128.0) * PI    # 90 degrees at the top row, 0 at the horizon
				var band := clampf(el / 0.14, 0.0, 1.0) * clampf((1.45 - el) / 0.5, 0.0, 1.0)
				for x in 256:
					var az := TAU * x / 256.0
					var d := Vector3(cos(el) * cos(az), sin(el) * 2.6, cos(el) * sin(az))
					var v := noise.get_noise_3dv(d * 1.7) * 0.5 + 0.5
					var c := smoothstep(0.5, 0.74, v) * band
					img.set_pixel(x, y, Color(c, c, c))
		_sky_cache[key] = ImageTexture.create_from_image(img)
	sky.sky_cover = _sky_cache[key]
	sky.sky_cover_modulate = Color(0.9, 0.9, 1.0) if night else (pal.hz as Color).lerp(Color.WHITE, 0.6) * 0.62

# ---------- many of one thing ----------

## One mesh (a lit part and / or a glowing part) at many places. The places come in the order of the lap, so they are cut
## into groups of neighbours: a group out of sight is not drawn at all. A heavy mesh gets simpler versions for further off
## (Fx.thin), and small things end where they are only a few dots tall.
func _place(mesh_lit, mesh_glow, xfs: Array, mat: Material = null, plain = null, group: int = 1, shade: bool = false) -> void:
	if xfs.is_empty():
		return
	for pair in [[mesh_lit, _lit], [mesh_glow, _glow]]:
		if pair[0] == null:
			continue
		var mesh: ArrayMesh = pair[0] if pair[0] is ArrayMesh else Fx.sunny((pair[0] as SurfaceTool).commit())
		if mesh.get_surface_count() == 0:
			continue
		var tris := mesh.surface_get_array_len(0) / 3
		var size := mesh.get_aabb().size
		var tall := maxf(size.y, maxf(size.x, size.z) * 0.6)
		# the mesh, a simpler one for the middle distance, a rough one for the far side of the track
		var big := maxf(size.x, maxf(size.y, size.z))
		var tiers: Array = [mesh]
		if plain != null and pair[1] == _lit:    # its own simple version (people, shops: thinning makes lumps of them)
			if plain is Array:                   # one for the middle distance, one for the far side
				tiers.append_array(plain)
			else:
				tiers.append(plain)
		elif tris > THIN_FROM and plain == null and not whole:
			for cell in [minf(big / 9.0, 0.75), minf(big / 4.6, 2.2)]:
				var simple := Fx.thin(mesh, cell)
				if simple != null and simple.surface_get_array_len(0) < (tiers[-1] as ArrayMesh).surface_get_array_len(0) * 0.7:
					tiers.append(simple)
		var chunk := CHUNK_HEAVY if tiers.size() > 1 else CHUNK
		if plain != null:
			chunk = group        # few of them, far apart: each picks its own version by its own distance
		var near_end: float = [22.0, 26.0, 85.0][quality]
		var mid_end: float = [55.0, 70.0, 220.0][quality]
		var gone: float = clampf(tall * [45.0, 55.0, 90.0][quality], 45.0, 2000.0) if tall < 9.0 and tiers.size() > 1 else 0.0
		if gone == 0.0 and tiers.size() == 1 and tall < 14.0 and quality < 2:    # light things end too, further off
			gone = clampf(tall * 40.0, 110.0, 420.0)
		# a group ends after `chunk` things, or where it gets too long: on the tours ten trees may stand over 130 m,
		# and the whole group is drawn at its nearest detail
		var span := 55.0 if tiers.size() > 1 else 150.0
		var starts: Array = [0]
		for i in range(1, xfs.size()):
			if i - int(starts[-1]) >= chunk or (group == 1 and xfs[i].origin.distance_to(xfs[starts[-1]].origin) > span):
				starts.append(i)
		starts.append(xfs.size())
		for c1 in starts.size() - 1:
			var c0: int = starts[c1]
			var count: int = int(starts[c1 + 1]) - c0
			var from := 0.0
			for tier in tiers.size():
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = tiers[tier]
				mm.instance_count = count
				for i in count:
					mm.set_instance_transform(i, xfs[c0 + i])
				# distances are measured to the middle of the group
				var to := 0.0
				if tier < tiers.size() - 1:
					to = (near_end if tier == 0 else mid_end) + minf(mm.get_aabb().size.length() * 0.3, [12.0, 14.0, 30.0][quality])
				elif gone > 0.0:
					to = maxf(gone, near_end + 60.0)
				if gone > 0.0 and from >= maxf(gone, near_end + 60.0):
					break
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.material_override = pair[1] if mat == null else mat
				mmi.visibility_range_begin = from
				mmi.visibility_range_end = to
				from = to
				# scenery throws shadows only where there is power to spare
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pair[1] == _lit and tier == 0 and (quality == 2 or shade) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_root.add_child(mmi)

## A gate across the road at each of `samples`: the mesh's x runs across the road, its origin sits
## on the centre line (`sink` lowers it: a tower whose feet stand below a raised road).

# ---------- ghosts and looks ----------

func add_ghosts(runs: Array) -> void:
	for g in ghosts:
		if is_instance_valid(g.view):
			g.view.queue_free()
	ghosts.clear()
	ghost_looks.clear()
	for i in runs.size():
		ghost_looks.append({"bike": "ridge", "rider": "racer", "col": GHOST_COLORS[runs[i].kind]})
		var b = Eng.Bike.new()
		b.id = GHOST + i
		var v := BikeView.new()
		v.ghost = true
		v.setup(self, b.id)
		_root.add_child(v)
		ghosts.append({"b": b, "view": v, "raw": runs[i].raw, "kind": runs[i].kind, "t0": 0.0})

func _show_ghosts(dt: float) -> void:
	for g in ghosts:
		var going := Ghosts.pose(g.b, g.raw, engine.t - float(g.t0), track)
		g.view.sync(g.b, dt)
		var near := 99.0
		if not cams.is_empty():
			near = engine.bike(int(cams[0].bike)).pos.distance_to(g.b.pos)
		g.view.visible = going and engine.t > -0.5
		g.view.ghost_mat.set_shader_parameter("strength", clampf(near / 9.0, 0.2, 1.0))

func look_of(id: int) -> Dictionary:
	if looks.has(id):
		return looks[id]
	if id >= GHOST:
		return ghost_looks[id - GHOST] if id - GHOST < ghost_looks.size() else {"bike": "ridge", "rider": "racer", "col": Color.WHITE}
	return {"bike": "ridge", "rider": "racer" if id % 2 == 0 else "comet", "col": Bikes.paint(id)}

func set_look(id: int, bike: String, col: Color, more: Dictionary = {}) -> void:
	looks[id] = {"bike": bike, "col": col, "rider": "racer"}
	looks[id].merge(more, true)
	if id < bikes.size() and is_instance_valid(bikes[id]):
		bikes[id].build()

## The Garage: this world shows one bike on a stand of dirt instead of a race. Call turn(dt) each frame.
func preview(bike: String, col: Color, more: Dictionary = {}) -> void:
	looks[0] = {"bike": bike, "col": col, "rider": "racer"}
	looks[0].merge(more, true)
	if _preview != null:
		_preview.build()
		return
	engine = null
	pal = _palette("arena")
	_root = Node3D.new()
	add_child(_root)
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	var top := Color("151a26") if not _voodoo() else Color("0c0716")
	var hz := Color("4a3020") if not _voodoo() else Color("2c1240")
	sky.sky_top_color = top
	sky.sky_horizon_color = hz
	sky.ground_horizon_color = hz
	sky.ground_bottom_color = top
	_env.fog_enabled = false
	_env.ambient_light_color = Color.WHITE
	_env.ambient_light_energy = 0.5
	_sun.light_color = Color("fff0dc")
	_sun.light_energy = 1.15
	_sun.rotation_degrees = Vector3(-44, 150, 0)
	_sun.directional_shadow_max_distance = 20.0
	# a mound of packed earth with a rut round it, old tyres and a wooden wall behind
	var st := new_st()
	var earth := Color("8a5f3a") if not _voodoo() else Color("43305e")
	cyl(st, at(0, -0.5, 0), 2.7, 2.05, 0.5, earth.darkened(0.12), 40)
	cyl(st, at(0, -3.0, 0), 5.0, 2.7, 2.5, earth.darkened(0.35), 40)
	ring(st, at(0, 0.0, 0), 1.72, 0.045, earth.darkened(0.3), 48, 5)
	var r2 := RandomNumberGenerator.new()
	r2.seed = 4
	for k in 60:
		var a := r2.randf() * TAU
		var d := r2.randf_range(1.3, 2.0)
		ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.6, 1)), Vector3(cos(a) * d, 0.0, sin(a) * d)), r2.randf_range(0.02, 0.055), earth.darkened(r2.randf_range(-0.1, 0.25)), 5, 3)
	for k in 13:
		var b := Basis(Vector3.UP, PI + (k - 6) * 0.2)
		box(st, Transform3D(b, b * Vector3(0, 1.6, -7.6)), Vector3(1.48, 7.5, 0.2), Color("5a4030").darkened(0.1 + 0.08 * (k % 3)) if not _voodoo() else Color("241636").darkened(0.08 * (k % 3)))
	for k in 4:
		ring(st, at(-3.3, -0.3 + k * 0.24, 1.8), 0.36, 0.13, Color("1f2126"), 18, 7)
	_mesh(st, _lit)
	for side in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side * 4.0, 2.6, -1.8)
		lamp.omni_range = 11.0
		lamp.light_energy = 1.5
		lamp.light_color = (Color("ffa04a") if side < 0.0 else Color("8ac4ff")) if not _voodoo() else (Color("39ff14") if side < 0.0 else Color("b48cff"))
		add_child(lamp)
	_preview = BikeView.new()
	_preview.setup(self, 0)
	_root.add_child(_preview)
	_preview.rotation.y = 0.7
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.75, -5.4), Vector3(0, 0.88, 0), Vector3.UP)
	cam.make_current()

func turn(dt: float) -> void:
	clock += dt
	if _preview != null:
		_preview.turn(dt)

# ---------- cameras ----------

func add_camera(bike_id: int, parent: Node = null) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 68.0
	cam.far = 1400.0
	(parent if parent != null else self).add_child(cam)
	cams.append({"cam": cam, "bike": bike_id, "yaw": engine.bike(bike_id).a, "fov": 68.0, "orbit": 0.0, "shake": 0.0, "at": Vector3.ZERO, "ease": 1.0})
	_place_camera(cams[-1], 1.0, true)
	return cam

func snap_cameras() -> void:
	for c in cams:
		_place_camera(c, 1.0, true)

func shake(bike_id: int, by: float) -> void:
	for c in cams:
		if int(c.bike) == bike_id:
			c.shake = minf(1.0, float(c.shake) + by)

func _place_camera(c: Dictionary, dt: float, snap: bool = false) -> void:
	var who := int(c.bike)
	if engine.bike(who).out and not engine.results().is_empty():
		who = int(engine.results()[0])
	var b = engine.bike(who)
	var cam: Camera3D = c.cam
	var p := Vector3(b.pos.x, b.y, b.pos.y)
	if b.finished or engine.t < -3.0:
		c.orbit = float(c.orbit) + dt * 0.5
		var ang: float = b.a + PI + sin(float(c.orbit)) * 1.2 if engine.t < 0.0 else b.a + float(c.orbit)
		var want := p + Vector3(cos(ang) * 6.0, 2.3, sin(ang) * 6.0)
		want.y = maxf(want.y, _floor_at(want) + 1.0)
		cam.position = want if snap else cam.position.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
		c.at = p + Vector3(0, 0.9, 0)          # or the view behind the bike begins by looking at wherever this was left
		c.yaw = b.a
		c.ease = 0.0
		cam.look_at(c.at)
		return
	c.ease = minf(1.0, float(c.ease) + dt / 1.1) if not snap else 1.0      # swings in behind the bike, does not jump there
	var quick_k := float(c.ease) * float(c.ease)
	# it follows where the bike goes, not every wobble of where it points
	var heading: float = b.vel.angle() if b.f > 6.0 else b.a
	heading = lerp_angle(b.a, heading, 0.6)
	c.yaw = lerp_angle(float(c.yaw), heading, clampf(dt * 5.0, 0.0, 1.0)) if not snap else heading
	var fwd := Vector3(cos(float(c.yaw)), 0, sin(float(c.yaw)))
	var ds: float = (track.dir[b.idx] as Vector2).dot(Vector2(fwd.x, fwd.z)) / float(track.step)
	# the slope ahead tilts the view: down a face you look down it
	var ahead := Tracks.ground(track, b.s + ds * 13.0, clampf(b.d, -float(track.hw[b.idx]), float(track.hw[b.idx])))
	var behind := Tracks.ground(track, b.s - ds * 5.0, clampf(b.d, -float(track.hw[b.idx]), float(track.hw[b.idx])))
	var tilt := clampf((ahead - behind) / 18.0, -0.4, 0.4)
	var up := 2.55 - tilt * 3.0 + (0.5 if b.air else 0.0)
	var want := p - fwd * (5.3 + 0.7 * clampf(b.f / b.top, 0.0, 1.2)) + Vector3(0, maxf(up - 0.15, 1.7), 0)
	want.y = maxf(want.y, _floor_at(want) + 1.15)
	var look := p + fwd * 6.0 + Vector3(0, 0.75 + tilt * 6.5, 0)
	if snap:
		cam.position = want
		c.at = look
	else:
		# most of the bike's own way first, or the camera falls metres behind at speed
		cam.position += Vector3(b.vel.x, 0, b.vel.y) * dt * 0.85
		c.at += Vector3(b.vel.x, 0, b.vel.y) * dt * 0.85
		var flat := cam.position.lerp(want, clampf(dt * lerpf(2.6, 10.0, quick_k), 0.0, 1.0))
		flat.y = lerpf(cam.position.y, want.y, clampf(dt * (4.5 if b.air else 7.0) * lerpf(0.4, 1.0, quick_k), 0.0, 1.0))
		cam.position = flat
		c.at = (c.at as Vector3).lerp(look, clampf(dt * lerpf(3.0, 11.0, quick_k), 0.0, 1.0))
	c.shake = move_toward(float(c.shake), 0.0, dt * 2.4)
	var trouble: float = maxf(float(c.shake), maxf(b.wobble * 0.62, b.rattle * 0.46) if b.crash_t <= 0.0 else 0.0)      # losing it downhill, rocks
	var k := trouble * trouble * 0.22
	cam.look_at(c.at + Vector3(sin(clock * 47.0), sin(clock * 61.0), cos(clock * 53.0)) * k * 3.0)
	cam.rotation.z += -0.05 * b.in_steer * clampf(b.f / b.top, 0.0, 1.0)
	c.fov = lerpf(float(c.fov), 62.0 + 9.0 * clampf(b.f / b.top, 0.0, 1.1) + (11.0 if b.boosting or b.kick_t > 0.3 else 0.0), clampf(dt * 4.0, 0.0, 1.0))
	cam.fov = c.fov

## A rival who rides between the camera and the bike it follows fades away: nobody may cover your own bike. Only one who
## really is in the way (within arm's reach of the line from the lens to your bike) or about to fill the lens, and over a
## moment, not at once: any rival within 4.6 m used to turn into a see-through ghost and back, which flickered through
## every start and every overtake (owner 2026-12-28: "flashing of the players when the game started").
func _clear_view(dt: float) -> void:
	var cam: Camera3D = cams[0].cam
	var mine = engine.bike(int(cams[0].bike))
	var eye := cam.position
	var line := Vector3(mine.pos.x, mine.y + 0.9, mine.pos.y) - eye
	var far := maxf(line.length(), 0.1)
	line /= far
	for v in bikes:
		if v.id == int(cams[0].bike):
			v.fade(v.pulse if quality > 0 else 0.0)
			continue
		var to: Vector3 = v.position + Vector3(0, 0.9, 0) - eye
		var along := to.dot(line)
		var off := (to - line * along).length()
		var k := 0.0
		if along > -1.0 and along < far - 1.2:
			k = clampf((1.15 - off) / 0.5, 0.0, 1.0)                                 # in the way
		k = maxf(k, clampf((2.2 - to.length()) / 0.7, 0.0, 1.0))      # at the lens
		v.hide_k = move_toward(v.hide_k, k, dt * 5.0)
		if quality == 0:      # the web's renderer cannot fade
			v.visible = v.visible and v.hide_k < 0.6
		else:
			v.fade(maxf(v.hide_k * 1.14, v.pulse))

func _floor_at(p: Vector3) -> float:
	return land.height(p.x, p.z) if land != null else -999.0

# ---------- every frame ----------

func update(dt: float) -> void:
	if engine == null or track.is_empty():
		return
	clock += dt
	for v in bikes:
		v.sync(engine.bike(v.id), dt)
	if not ghosts.is_empty():
		_show_ghosts(dt)
	for c in cams:
		_place_camera(c, dt)
	if cams.size() == 1:
		_clear_view(dt)
	elif quality > 0:
		for v in bikes:
			v.fade(v.pulse)
	light.update(dt)
	if _air != null and is_instance_valid(_air) and not cams.is_empty():
		var cam: Camera3D = cams[0].cam
		_air.position = cam.position - cam.basis.z * (18.0 if not _air.has_meta("high") else 12.0) + Vector3(0, float(_air.get_meta("high", 1.5)), 0)
	for i in start_lamps.size():
		var c := Color(0.16, 0.05, 0.05)
		if engine.t >= 0.0 and engine.t < 6.0:
			c = Color(0.25, 1.5, 0.4)
		elif engine.t < 0.0 and engine.t >= -3.0 + i:
			c = Color(1.7, 0.22, 0.16)
		start_lamps[i].albedo_color = c

# ---------- one bike with its rider ----------

class BikeView extends Node3D:
	const MID := 0.92               # the height it turns over at
	const STEM := Vector3(0, 0.92066, 0.39037)      # the steering axis, leaning back
	var id := 0
	var ghost := false
	var ghost_mat: ShaderMaterial = null
	var world
	var turnp: Node3D               # flips and leans turn round this point
	var sink: Node3D                # sinks on the springs: frame, bars, rider
	var bars: Node3D
	var low: Node3D
	var arm: Node3D
	var wheels: Array = []
	var rider: Node3D
	var parts := {}                 # torso, head, armL0, armL1, armR0 ... -> MeshInstance3D
	var flames: Array = []
	var trail: CPUParticles3D = null
	var trail_kind := "none"
	var shadow: MeshInstance3D
	var stand_in := false            # its pieces throw the shadow of a rougher copy
	var beam: MeshInstance3D = null
	var dust: CPUParticles3D
	var clods: CPUParticles3D
	var spray: CPUParticles3D
	var clod_mat: StandardMaterial3D
	var spin := 0.0
	var lean := 0.0
	var bank := 0.0
	var steer := 0.0
	var stand := 0.0                # 0 sitting, 1 up on the pegs
	var shift := 0.0                # the rider's weight: - back, + forward
	var foot := 0.0                 # a foot out in a bend: - left, + right
	var sag := 0.0
	var skid_from := Vector2.ZERO
	var skidding := false
	var crash_dir := 1.0
	var glare: MeshInstance3D = null  # the light the burning nitro throws

	func setup(p_world, p_id: int) -> void:
		world = p_world
		id = p_id
		turnp = Node3D.new()
		turnp.position.y = MID
		add_child(turnp)
		build()
		dust = _puffs(26 if world.quality == 2 else 14, 1.05, 0.55, 2.7, 1.1)
		spray = _puffs(18 if world.quality == 2 else 10, 0.5, 0.35, 1.2, -9.0)
		spray.direction = Vector3(0, 1.0, 0.25)
		spray.spread = 55.0
		spray.initial_velocity_min = 3.0
		spray.initial_velocity_max = 7.0
		clods = CPUParticles3D.new()
		clods.amount = 30 if world.quality == 2 else 16      # a roost: many small lumps in an arc, not a few big ones
		clods.lifetime = 0.7
		clods.emitting = false
		clods.local_coords = false
		clods.direction = Vector3(0, 0.9, 1)
		clods.spread = 13.0
		clods.initial_velocity_min = 5.0
		clods.initial_velocity_max = 10.5
		clods.gravity = Vector3(0, -17, 0)
		clods.scale_amount_min = 0.3
		clods.scale_amount_max = 1.05
		clods.angle_min = -180.0
		clods.angle_max = 180.0
		clods.angular_velocity_min = -500.0
		clods.angular_velocity_max = 500.0
		clods.mesh = world._clod_mesh
		clod_mat = StandardMaterial3D.new()
		clod_mat.roughness = 1.0
		clod_mat.emission_enabled = true           # seen from behind they are in their own shade: grey specks without it
		clod_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER      # one that flies at the camera fades
		clod_mat.distance_fade_min_distance = 1.6
		clod_mat.distance_fade_max_distance = 3.2
		clods.material_override = clod_mat
		clods.position = Vector3(0, 0.12, 0.85)
		add_child(clods)
		if world.engine != null and not ghost:
			glare = world.light._quad(Vector2(1.7, 1.7), world.light._add_mat("pool", Color(1.0, 0.5, 0.16)), self)
			(glare.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			glare.position = Vector3(0, 0.75, 1.0)
			glare.visible = false
		if world.engine != null and world.is_dark():
			beam = MeshInstance3D.new()
			var bm := PlaneMesh.new()
			bm.size = Vector2(3.6, 8.0)
			beam.mesh = bm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_texture = world._blob
			m.albedo_color = Color(1.0, 0.9, 0.66, 0.2)
			beam.material_override = m
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.position = Vector3(0, 0.13, -4.4)
			add_child(beam)
		shadow = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.5, 3.0)
		shadow.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_texture = world._blob
		sm.albedo_color = Color(0, 0, 0, 0.8 if world.quality == 0 else 0.66)
		shadow.material_override = sm
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.top_level = true
		add_child(shadow)
		if ghost:
			shadow.visible = false

	func _puffs(amount: int, life: float, size0: float, size1: float, rise: float) -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.amount = amount
		p.lifetime = life
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3(0, 0.45, 1)
		p.spread = 26.0
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 3.6
		p.gravity = Vector3(0, rise, 0)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.14, 0.05, 0.25)
		p.scale_amount_min = size0
		p.scale_amount_max = size0 * 1.6
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1.0))
		p.scale_amount_curve = grow
		p.scale_amount_min = size1 * 0.6
		p.scale_amount_max = size1
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.6))
		fade.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = fade
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -40.0
		p.angular_velocity_max = 40.0
		p.mesh = world._puff_mesh
		p.material_override = world._puff_mat
		p.position = Vector3(0, 0.2, 0.85)
		add_child(p)
		return p

	func _piece(mesh: Mesh, parent: Node, mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		if ghost:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif stand_in and mesh is ArrayMesh and mesh.get_surface_count() > 0 and world.quality > 0:
			var rough := Fx.thin(mesh, 0.085)          # a blurred shadow needs no detail
			if rough != null:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var sh := MeshInstance3D.new()
				sh.mesh = rough
				sh.material_override = world._car
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				mi.add_child(sh)
		parent.add_child(mi)
		return mi

	## Bike and rider (again when the look changes).
	func build() -> void:
		if sink != null:
			for n in [sink, low, arm]:
				n.queue_free()
		wheels.clear()
		flames.clear()
		parts.clear()
		var look: Dictionary = world.look_of(id)
		# the finer models only where they are seen close: in the Shop and the Garage, everywhere on a strong device
		var fine: bool = world.quality == 2 or world.engine == null
		stand_in = not fine
		var skull: bool = world._voodoo()
		var key := "%s|%s|%s|%s" % [look.bike, (look.col as Color).to_html(), skull, fine]
		var b: Dictionary = Fx.keep("bike|" + key, Bikes.build.bind(str(look.bike), look.col, skull, fine))
		var r: Dictionary = Fx.keep("rider|%s|%s|%s" % [look.rider, (look.col as Color).to_html(), fine], Bikes.rider.bind(str(look.rider), look.col, fine))
		var paint: Material = world._shine if bool(look.get("shine", false)) or look.bike == "gold" else world._car
		var cloth: Material = world._cloth
		if ghost:
			ghost_mat = Fx.ghost_material(look.col)
			paint = ghost_mat
			cloth = ghost_mat
		sink = Node3D.new()
		turnp.add_child(sink)
		var base := Node3D.new()
		base.position.y = -MID
		sink.add_child(base)
		_piece(b.body, base, paint)
		if not ghost and (b.glow as ArrayMesh).get_surface_count() > 0:
			_piece(b.glow, base, world._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bars = Node3D.new()
		bars.position = Bikes.HEAD
		base.add_child(bars)
		_piece(b.bars, bars, paint)
		low = Node3D.new()
		low.position = Bikes.FRONT - Vector3(0, MID, 0)
		turnp.add_child(low)
		_piece(b.low, low, paint)
		arm = Node3D.new()
		arm.position = Bikes.REAR - Vector3(0, MID, 0)
		turnp.add_child(arm)
		_piece(b.arm, arm, paint)
		for host in [low, arm]:
			wheels.append(_piece(b.wheel, host, world._car if not ghost else ghost_mat))
		for f in b.flames:
			var fl := _piece(world._flame_mesh, base, world._glow)
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fl.position = f
			fl.visible = false
			flames.append(fl)
		rider = Node3D.new()
		base.add_child(rider)
		parts.torso = _piece(r.torso, rider, cloth)
		parts.head = _piece(r.head, rider, world._car if not ghost else cloth)
		for s in ["L", "R"]:
			for q in ["arm0", "arm1", "leg0", "leg1", "foot"]:
				parts[q + s] = _piece(r[q], rider, cloth)
		_trail(str(look.get("trail", "none")))
		pose(0.0, 0.0, 0.0, 0.0, -1, 0.0, 1.0)

	func _trail(kind: String) -> void:
		if kind == trail_kind and trail != null:
			return
		trail_kind = kind
		if trail != null:
			trail.queue_free()
			trail = null
		if kind != "none" and not ghost:
			trail = Fx.trail(world, kind)
			trail.scale = Vector3.ONE
			trail.emission_box_extents = Vector3(0.12, 0.2, 0.1)
			trail.position = Vector3(0, 0.6, 1.0)
			add_child(trail)

	## Puts the rider's body and limbs where they belong. `trick` 0..5 with `u` = how far into it (0..1..0).
	func pose(up: float, fore: float, side: float, out_foot: float, trick: int, u: float, dir: float) -> void:
		var hip: Vector3 = Bikes.HIP + Vector3(side * 0.16, up * 0.24, -fore * 0.17 - up * 0.03)
		var fwd_tilt := 0.42 + 0.2 * up + 0.16 * fore                 # how far the chest leans over the tank
		var grip := [Bikes.GRIP * Vector3(-1, 1, 1), Bikes.GRIP]
		var peg := [Bikes.PEG * Vector3(-1, 1, 1), Bikes.PEG]
		# the hands go where the bars go
		var turn_b := Basis(STEM, -steer * 0.42)
		for k in 2:
			grip[k] = Bikes.HEAD + turn_b * (grip[k] - Bikes.HEAD)
		if out_foot != 0.0:                                             # a boot out in front, ready for the ground
			var k := 1 if out_foot > 0.0 else 0
			var s := signf(out_foot)
			peg[k] = (peg[k] as Vector3).lerp(Vector3(s * 0.52, 0.36, -0.46), absf(out_foot))
		var legs := 0.0              # how far the front of the legs (knees, toes) is turned: + face down, - lying on the back
		var knees := 0.4             # how far the knees point outwards
		var point := -1.0            # toes pointed in a trick: the ankle's angle (0 = square to the shin, 1.3 = in line with the leg)
		match trick:
			0:      # no hands: both arms thrown wide
				hip += Vector3(0, 0.12, 0.05) * u
				fwd_tilt -= 0.55 * u
				grip[0] = (grip[0] as Vector3).lerp(hip + Vector3(-0.72, 0.72, -0.05), u)
				grip[1] = (grip[1] as Vector3).lerp(hip + Vector3(0.72, 0.72, -0.05), u)
			1:      # heels meet in front of the bars
				hip += Vector3(0, 0.18, 0.02) * u
				fwd_tilt -= 0.12 * u
				legs = -0.75 * u
				point = 0.45
				knees = lerpf(0.4, 2.6, u)            # the legs go round the outside of the arms
				peg[0] = (peg[0] as Vector3).lerp(Vector3(-0.07, 1.36, -0.60), u)
				peg[1] = (peg[1] as Vector3).lerp(Vector3(0.07, 1.36, -0.60), u)
			2:      # off the seat, flat out behind the bike
				hip = hip.lerp(Vector3(0, 1.72, 0.42), u)
				fwd_tilt = lerpf(fwd_tilt, 1.38, u)
				legs = 1.5 * u
				point = 1.15             # flying: the toes trail behind, they do not hang down
				peg[0] = (peg[0] as Vector3).lerp(Vector3(-0.2, 1.95, 1.28), u)
				peg[1] = (peg[1] as Vector3).lerp(Vector3(0.2, 1.88, 1.28), u)
			3:
				hip += Vector3(-dir * 0.12, 0.08, 0.0) * u
			6:      # one leg swung right over to the other side
				hip += Vector3(-0.16, 0.2, 0.04) * u
				peg[1] = (peg[1] as Vector3).lerp(Vector3(-0.86, 1.12, -0.18), u)
				point = 0.7
			7:      # both feet off, legs straight out to the sides
				hip += Vector3(0, 0.16, 0.05) * u
				peg[0] = (peg[0] as Vector3).lerp(Vector3(-1.0, 1.22, 0.1), u)
				peg[1] = (peg[1] as Vector3).lerp(Vector3(1.0, 1.22, 0.1), u)
				point = 0.9
			8:      # standing on the hands over the bars
				hip = hip.lerp(Vector3(0, 2.12, -0.2), u)
				fwd_tilt = lerpf(fwd_tilt, 2.75, u)
				legs = 2.9 * u
				point = 1.2
				peg[0] = (peg[0] as Vector3).lerp(Vector3(-0.16, 2.96, 0.12), u)
				peg[1] = (peg[1] as Vector3).lerp(Vector3(0.16, 2.9, 0.3), u)
			9:      # the bike goes round under the rider: feet up out of its way
				hip += Vector3(0, 0.34, 0.1) * u
				peg[0] = (peg[0] as Vector3).lerp(Vector3(-0.3, 1.3, 0.34), u)
				peg[1] = (peg[1] as Vector3).lerp(Vector3(0.3, 1.3, 0.34), u)
				point = 0.5
			10, 11, 12:
				hip += Vector3(0, 0.02, 0.02) * u
				fwd_tilt += 0.1 * u
			4, 5:   # tucked in for the flip
				hip += Vector3(0, 0.02, 0.02) * u
				fwd_tilt += 0.12 * u * (1.0 if trick == 5 else -0.6)
		var chest := Basis(Vector3.RIGHT, -fwd_tilt) * Basis(Vector3.BACK, -side * 0.16)
		var sh: Vector3 = hip + chest * Vector3(0, 0.46, 0)
		# too far from the bars? then the body follows the hands
		if trick != 0:
			var mid: Vector3 = (grip[0] + grip[1]) / 2.0
			var far := sh.distance_to(mid) - 0.5
			if far > 0.0:
				var pull := (mid - sh).normalized() * far
				hip += pull * 0.7
				sh += pull * 0.7
		parts.torso.transform = Transform3D(chest, hip)
		var neck := hip + chest * Vector3(0, 0.665, -0.03)
		parts.head.transform = Transform3D(Basis(Vector3.UP, -steer * 0.35) * Basis(Vector3.RIGHT, -0.1 - 0.12 * fore + (-0.12 * u if trick == 2 else 0.0)), neck)
		var front := Basis(Vector3.RIGHT, -legs)
		for k in 2:
			var s := -1.0 if k == 0 else 1.0
			var n := "L" if k == 0 else "R"
			var a: Vector3 = hip + chest * Vector3(s * 0.205, 0.455, 0)
			var j := Bikes.joint(a, grip[k], Bikes.ARM[0], Bikes.ARM[1], Vector3(s * 1.0, 0.35, 0.4))
			parts["arm0" + n].transform = Bikes.along(a, j[0], Vector3(0, 0, -1))
			parts["arm1" + n].transform = Bikes.along(j[0], j[1], Vector3(0, 0, -1))
			var h: Vector3 = hip + Vector3(s * 0.1, 0.0, -0.02)
			var q := Bikes.joint(h, (peg[k] as Vector3) + Vector3(0, 0.05, 0.03), Bikes.LEG[0], Bikes.LEG[1], front * Vector3(s * knees, 0.55, -1.0))
			parts["leg0" + n].transform = Bikes.along(h, q[0], front * Vector3(0, 0.4, -1))
			var shin := Bikes.along(q[0], q[1], front * Vector3(0, 0.2, -1))
			parts["leg1" + n].transform = shin
			# the ankle: on the bike the sole lies level on the peg whatever the shin does; in a trick the toes point
			var level := front * Vector3(0, -0.08, -1)
			var bend := clampf(atan2(level.dot(shin.basis.y), -level.dot(shin.basis.z)), -0.7, 1.1)
			if point >= 0.0:
				bend = lerpf(bend, point, u)
			parts["foot" + n].transform = shin * Transform3D(Basis(Vector3.RIGHT, bend), Vector3(0, Bikes.ANKLE, 0))

	var _faded := 0.0
	var hide_k := 0.0               # how far it is faded for standing in the camera's way
	var pulse := 0.0                # how far it is faded because it has just been put back
	## 0 solid .. 1 as good as gone.
	func fade(k: float) -> void:
		if absf(k - _faded) < 0.02 and (k > 0.0 or _faded == 0.0):
			return
		_faded = k
		for c in find_children("*", "MeshInstance3D", true, false):
			(c as GeometryInstance3D).transparency = minf(k * 0.88, 1.0)

	func turn(dt: float) -> void:
		if trail != null:
			trail.emitting = true
		rotation.y = 0.85 + 0.6 * sin(world.clock * 0.55)      # turns from side to side, never its back
		steer = 0.35 * sin(world.clock * 0.9)
		bars.basis = Basis(STEM, -steer * 0.42)
		low.basis = bars.basis
		pose(0.0, 0.1 * sin(world.clock * 1.3), 0.0, 0.0, -1, 0.0, 1.0)

	func sync(b, dt: float) -> void:
		visible = not b.gone and not b.out
		if not visible:
			return
		var tr: Dictionary = world.track
		position = Vector3(b.pos.x, b.y, b.pos.y)
		var quick := clampf(b.f / b.top, 0.0, 1.1)
		var ease_ := func(rate: float) -> float: return 1.0 - exp(-rate * dt) if dt > 0.0 else 1.0
		# the slope across the bike: up on a bank it leans with the ground
		var td: Vector2 = tr.dir[b.idx]
		var side := Vector2(-sin(b.a), cos(b.a))
		var across := 0.0
		if not b.air:
			var ds := td.dot(side) * 0.4 / float(tr.step)
			var dd: float = (tr.right[b.idx] as Vector2).dot(side) * 0.4
			across = atan((Tracks.ground(tr, b.s + ds, b.d + dd) - Tracks.ground(tr, b.s - ds, b.d - dd)) / 0.8)
		bank = lerpf(bank, across, ease_.call(9.0))
		steer = lerpf(steer, b.in_steer * (1.0 if not b.air else 0.5), ease_.call(10.0))
		var slide: float = b.slide * b.slide_dir
		lean = lerpf(lean, b.in_steer * quick * (0.62 if not b.air else 0.28) + slide * 0.22, ease_.call(8.0))
		stand = lerpf(stand, 1.0 if b.air or b.squat > 0.05 or tr.lift[b.idx] != 0.0 else (0.25 if b.boosting else 0.0), ease_.call(7.0))
		shift = lerpf(shift, b.in_lean * 0.9 + (0.35 if b.in_brake else 0.0) - 0.5 * b.wheelie, ease_.call(9.0))
		foot = lerpf(foot, clampf(b.in_steer * 1.2 + slide, -1.0, 1.0) if not b.air and quick > 0.3 and (absf(b.in_steer) > 0.75 or b.slide > 0.4) else 0.0, ease_.call(9.0))
		rotation = Vector3(0, -b.a - PI / 2.0, 0)
		# too fast down a slope the bars slap from side to side; over rocks everything jumps about
		var slap: float = b.wobble * b.wobble
		var jolt: float = b.rattle if not b.air else 0.0
		var c1: float = world.clock
		steer += (sin(c1 * 39.0) * slap * 1.1 + sin(c1 * 27.0 + id) * jolt * 0.35) * clampf(dt * 60.0, 0.0, 1.0)
		var shaken := sin(c1 * 33.0 + id) * slap * 0.17 + sin(c1 * 24.0 + id * 2.0) * jolt * 0.075
		var nod := sin(c1 * 29.0 + id * 1.3) * jolt * 0.07
		if jolt > 0.3 or slap > 0.2:
			stand = lerpf(stand, 1.0, ease_.call(8.0))
		var rot := Basis(Vector3.BACK, bank - lean + shaken) * Basis(Vector3.RIGHT, b.pitch + nod)
		var off := Vector3.ZERO
		var u := 0.0
		if b.trick >= 0:
			u = sin(PI * clampf(b.trick_t / float(Eng.TRICKS[b.trick][1]), 0.0, 1.0))
			u = smoothstep(0.0, 0.75, u)
			match b.trick:
				3:      # the whip: the tail swings out, the bike lies down, and back
					rot = Basis(Vector3.UP, b.turned() * b.trick_dir) * Basis(Vector3.BACK, 0.95 * u * b.trick_dir) * rot
				4, 12:
					rot = rot * Basis(Vector3.RIGHT, b.turned())
				5:
					rot = rot * Basis(Vector3.RIGHT, -b.turned())
				10:     # over sideways, like a barrel
					rot = Basis(Vector3.RIGHT, b.pitch) * Basis(Vector3.BACK, -b.turned() * b.trick_dir)
				11:     # once round, lying down in the middle of it
					rot = Basis(Vector3.UP, b.turned() * b.trick_dir) * Basis(Vector3.BACK, 0.75 * u * b.trick_dir) * rot
		elif b.slide > 0.0:
			rot = Basis(Vector3.UP, -0.55 * slide) * rot
		var lift := MID
		# down: the bike slides on its side, the rider rolls on ahead
		rider.position = Vector3(sin(c1 * 41.0 + id) * jolt * 0.035, absf(sin(c1 * 26.0 + id)) * jolt * 0.085, 0)
		rider.rotation = Vector3.ZERO
		var under := Transform3D.IDENTITY          # the tailwhip: the frame goes round the steering head, rider and bars stay
		if b.trick == 9:
			var q := Basis(Vector3.UP, -b.turned() * b.trick_dir)
			under = Transform3D(q, Bikes.HEAD - q * Bikes.HEAD)
			rot = rot * q.inverse()
			off = -(rot * (under.origin - Vector3(0, MID, 0)) + rot * q * Vector3(0, MID, 0))
			rider.transform = under
		if b.crash_t > 0.0:
			var c: float = Eng.CRASH_T - b.crash_t
			var fall := smoothstep(0.0, 0.35, c)
			rot = Basis(Vector3.UP, crash_dir * minf(c, 0.9) * 3.4) * Basis(Vector3.BACK, crash_dir * fall * 1.42)
			lift = lerpf(MID, 0.34, fall) + maxf(0.0, sin(minf(c, 0.6) / 0.6 * PI)) * 0.7
			if b.crash_kind == "lava":
				lift -= c * 1.4
			elif b.crash_kind == "gorge":
				lift -= minf(c, 1.0) * 1.2
			var roll := minf(c, 1.0)
			var inv := rot.inverse()
			rider.basis = inv * Basis(Vector3.RIGHT, -roll * 8.6)
			var where := Vector3(-crash_dir * 1.1 * roll, 0.55 + 1.5 * maxf(0.0, sin(roll * PI)) - lift + 0.1, -3.6 * roll * clampf(0.4 + b.f * 0.03, 0.4, 1.2))
			rider.position = inv * where + Vector3(0, MID, 0) * 1.0 - rider.basis * Vector3(0, 1.15, 0.1)
			sag = 0.0
		else:
			crash_dir = 1.0 if b.d > 0.0 else -1.0
			sag = lerpf(sag, b.squat if not b.air else -0.07, ease_.call(18.0))
		turnp.basis = rot.orthonormalized()
		turnp.position = Vector3(0, lift, 0) + off
		if not b.air and b.crash_t <= 0.0:       # on the ground the wheels stay on it, whatever the lean
			turnp.position = rot * Vector3(0, MID, 0)
		sink.position.y = -sag * 0.75 + absf(sin(c1 * 31.0 + id)) * jolt * 0.045
		bars.basis = under.basis * Basis(STEM, -(steer + slide * -0.9) * 0.42)
		low.transform = Transform3D(bars.basis, under * (Bikes.FRONT) - Vector3(0, MID, 0))
		pose(stand, shift, clampf(-lean * 0.7, -1.0, 1.0), foot, b.trick, u, b.trick_dir)
		spin += b.f * dt / Bikes.R
		wheels[0].rotation.x = -spin
		wheels[1].rotation.x = -spin * (1.0 if not b.in_gas or b.f > 6.0 else 1.6)
		for fl in flames:
			fl.visible = b.boosting or b.kick_t > 0.3
			fl.scale = Vector3(1, 1, 0.8 + 0.5 * sin(world.clock * 40.0 + id))
		if glare != null:
			glare.visible = b.boosting or b.kick_t > 0.3
			glare.scale = Vector3.ONE * (1.0 + 0.22 * sin(world.clock * 34.0 + id))
		if ghost:
			dust.emitting = false
			clods.emitting = false
			spray.emitting = false
			for fl in flames:
				fl.visible = false
			return
		# the shadow lies on the ground under it, smaller the higher it flies
		var g := Tracks.ground(tr, b.s, b.d)
		var high: float = maxf(b.y - g, 0.0)
		shadow.global_transform = Transform3D(Basis(Vector3.UP, -b.a - PI / 2.0) * Basis(Vector3.RIGHT, atan(b.grade) if not b.air else 0.0) * Basis.from_scale(Vector3.ONE * clampf(1.0 - high * 0.07, 0.4, 1.0)), Vector3(b.pos.x, (g if b.air else maxf(g, b.y)) + 0.07, b.pos.y))
		if beam != null:
			beam.visible = not b.air and b.crash_t <= 0.0
			beam.rotation.x = b.pitch
		var down: bool = not b.air and b.crash_t <= 0.0
		var moving: bool = absf(b.f) > 4.0 and not b.finished
		var wetp: bool = b.surf == Tracks.WATER
		var col: Color = world.dust_of(b.surf)
		dust.emitting = down and moving and not wetp and b.surf != Tracks.MUD and (b.f > 9.0 or b.in_gas)
		dust.color = Color(col, 0.9 if b.slide > 0.3 or b.rough or b.surf in [Tracks.SAND, Tracks.SNOW, Tracks.ASH] else (0.72 if b.in_gas else 0.5))
		if world.engine.t < 0.6 and world.engine.t > -3.0 and b.in_gas and b.f < 6.0:
			dust.emitting = true
		clods.emitting = down and moving and not wetp and b.surf != Tracks.ICE and (b.in_gas or b.slide > 0.3)
		if clods.emitting:
			clod_mat.albedo_color = col.darkened(0.3)
			clod_mat.emission = col.darkened(0.62)
		spray.emitting = b.wet_t > 0.3 and moving and down
		spray.color = Color("e4f4ff")
		if trail != null:
			trail.emitting = moving and b.f > 9.0 and b.crash_t <= 0.0
		# the print of a sliding back wheel
		var lay: bool = down and moving and (b.slide > 0.3 or (b.in_brake and b.f > 10.0)) and not wetp
		if lay:
			if not skidding or skid_from.distance_to(b.pos) > 6.0:
				skid_from = b.pos
			var gone_by: float = skid_from.distance_to(b.pos)
			if gone_by > 0.8:
				var heading: float = (b.pos - skid_from).angle()
				var q: Vector2 = (skid_from + b.pos) / 2.0 - Vector2(cos(b.a), sin(b.a)) * 0.7
				world.lay_skid(Vector3(q.x, b.y + 0.04, q.y), heading, atan(b.grade), gone_by + 0.1)
				skid_from = b.pos
		skidding = lay
		# back on the trail after a crash: it comes and goes softly for a moment (nothing can hit it yet). Only then: a race
		# taken up again made all six flash for four seconds (owner 2026-12-28: "a little flashing of the players").
		var back: float = b.back_t if b.crash_t <= 0.0 else 0.0
		pulse = (0.5 - 0.5 * cos(world.clock * 22.0)) * 0.62 * clampf(back * 1.6, 0.0, 1.0)
		turnp.visible = not (world.quality == 0 and back > 0.0 and fmod(world.clock * 5.0, 1.0) < 0.3)      # the web's renderer cannot fade

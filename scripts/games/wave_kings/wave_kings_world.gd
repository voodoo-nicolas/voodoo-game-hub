extends "res://scripts/games/wave_kings/wave_kings_shapes.gd"

## Wave Kings: the 3D world. It only SHOWS a race: wave_kings_engine.gd decides everything. This file holds the light, the sky,
## the cameras and the boats in motion (BoatView); the water by wave_kings_sea.gd, the country by wave_kings_land.gd,
## what stands on it by wave_kings_scenery.gd, the boats' shapes by wave_kings_boats.gd, shaders and weather by wave_kings_fx.gd.
## `quality` picks how much of it a device gets (WK_QUALITY=0..2 in the environment overrides it for review shots).

const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const Eng = preload("res://scripts/games/wave_kings/wave_kings_engine.gd")
const Boats = preload("res://scripts/games/wave_kings/wave_kings_boats.gd")
const Sea = preload("res://scripts/games/wave_kings/wave_kings_sea.gd")
const Land = preload("res://scripts/games/wave_kings/wave_kings_land.gd")
const Scenery = preload("res://scripts/games/wave_kings/wave_kings_scenery.gd")
const Fx = preload("res://scripts/games/wave_kings/wave_kings_fx.gd")
const Plants = preload("res://scripts/games/wave_kings/wave_kings_plants.gd")
const Light = preload("res://scripts/games/wave_kings/wave_kings_light.gd")
const Ghosts = preload("res://scripts/games/wave_kings/wave_kings_ghosts.gd")

## g1, g2 = what grows or lies on the flat; rock on the steep; beach = the shore. kind: 1 sand, 2 grass, 3 snow, 0 bare.
## The water: shallow -> mid -> deep by how far down the bed (`bed`) lies; one sees `clear` metres down.
const THEMES := {
	"lake": {"sky": Color("3d86d8"), "hz": Color("e6ecee"), "sun": Color("ffedcf"), "sun_e": 1.32, "high": 34.0, "fog": Color("d8e2e6"), "fog_d": 0.0013,
		"g1": Color("3f7f2c"), "g2": Color("6f9c38"), "rock1": Color("968d80"), "rock2": Color("625b52"), "dirt": Color("7d5835"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 2, "beach": Color("c2ab80"), "deep": Color("0b3a55"), "mid": Color("1d6f7e"), "shallow": Color("4fa99a"), "bed": Color("a89468"), "clear": 5.0},
	"lagoon": {"sky": Color("2f8fe0"), "hz": Color("d8f0f4"), "sun": Color("fff3d8"), "sun_e": 1.5, "high": 48.0, "fog": Color("cfeaf0"), "fog_d": 0.0011,
		"g1": Color("3f9a34"), "g2": Color("7fb83e"), "rock1": Color("b0a48c"), "rock2": Color("7a705e"), "dirt": Color("b89868"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 2, "beach": Color("f6e3b4"), "deep": Color("0560a0"), "mid": Color("0ba3b8"), "shallow": Color("4fe0cc"), "bed": Color("f0e0b0"), "clear": 6.5},
	"canal": {"sky": Color("4a90d4"), "hz": Color("f6e2bc"), "sun": Color("ffe6b8"), "sun_e": 1.42, "high": 36.0, "fog": Color("ead9b8"), "fog_d": 0.0017,
		"g1": Color("7d8f4a"), "g2": Color("98a45a"), "rock1": Color("c9b48e"), "rock2": Color("94805e"), "dirt": Color("c8ab82"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 0, "beach": Color("c8b088"), "deep": Color("0d4a4a"), "mid": Color("1f7a6c"), "shallow": Color("4a9c80"), "bed": Color("6a7a58"), "clear": 3.0},
	"canyon": {"sky": Color("2f8fd6"), "hz": Color("f9d9a2"), "sun": Color("ffedcc"), "sun_e": 1.45, "high": 52.0, "fog": Color("f3cf9c"), "fog_d": 0.0014,
		"g1": Color("d08a52"), "g2": Color("e2b478"), "rock1": Color("c8643a"), "rock2": Color("8f3f28"), "dirt": Color("b96f3c"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 1.0, "kind": 1, "beach": Color("dca06a"), "deep": Color("11584e"), "mid": Color("2a8c74"), "shallow": Color("66b890"), "bed": Color("c08a5a"), "clear": 3.4},
	"bayou": {"sky": Color("6fa0b4"), "hz": Color("ecdcb0"), "sun": Color("ffe2a8"), "sun_e": 1.28, "high": 24.0, "fog": Color("d8cfa6"), "fog_d": 0.0042,
		"g1": Color("4a6a24"), "g2": Color("74863a"), "rock1": Color("77806a"), "rock2": Color("474f42"), "dirt": Color("4f3a24"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 2, "beach": Color("6a5636"), "deep": Color("1d2a16"), "mid": Color("3a4a22"), "shallow": Color("62682e"), "bed": Color("54482a"), "clear": 1.8},
	"fjord": {"sky": Color("3f7cc0"), "hz": Color("dfe9f4"), "sun": Color("fff0dc"), "sun_e": 1.25, "high": 26.0, "fog": Color("d2e0ee"), "fog_d": 0.0018,
		"g1": Color("dfe9f3"), "g2": Color("f4f8fd"), "rock1": Color("717c8e"), "rock2": Color("434c5c"), "dirt": Color("8b97a6"), "snow": Color("e8f0f9"), "snow_from": 3.0,
		"bands": 0.0, "kind": 3, "beach": Color("8f99a6"), "deep": Color("06263f"), "mid": Color("12587a"), "shallow": Color("55a8bc"), "bed": Color("8aa0aa"), "clear": 5.0},
	"ocean": {"sky": Color("3a7cc0"), "hz": Color("dbe8ec"), "sun": Color("fff0d4"), "sun_e": 1.35, "high": 38.0, "fog": Color("c4d8e0"), "fog_d": 0.0017,
		"g1": Color("5a8a3a"), "g2": Color("86a04c"), "rock1": Color("8d8a86"), "rock2": Color("4f4e52"), "dirt": Color("8a7a62"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.15, "kind": 2, "beach": Color("9a9078"), "deep": Color("062b4e"), "mid": Color("0f5a7c"), "shallow": Color("2f98a0"), "bed": Color("7a8a78"), "clear": 5.5},
	"neon": {"sky": Color("060918"), "hz": Color("2a2456"), "sun": Color("c4d0ff"), "sun_e": 0.85, "high": 52.0, "fog": Color("1c1c44"), "fog_d": 0.0019,
		"g1": Color("3a3f4c"), "g2": Color("4a4f5c"), "rock1": Color("5a6070"), "rock2": Color("3a3f4c"), "dirt": Color("4c5160"), "snow": Color("f4f8ff"), "snow_from": 9999.0,
		"bands": 0.0, "kind": 0, "beach": Color("3a3f4c"), "deep": Color("04081c"), "mid": Color("0a1436"), "shallow": Color("16306a"), "bed": Color("101830"), "clear": 3.0},
}
const GHOST := 100          # ids from here on belong to ghosts
const GHOST_COLORS := {"best": Color("4fe0ff"), "last": Color("c9d6e6"), "world": Color("ffd23f")}
const CHUNK := 40
const CHUNK_HEAVY := 10
const THIN_FROM := 90

var engine
var track: Dictionary = {}
var pal: Dictionary = {}
var skin := "classic"
var looks := {}             # boat id -> {"boat", "col", "rider", "shine", "trail"}; the game fills it
var land
var sea                     # wave_kings_sea.gd: the water, wakes, waterfalls
var light                   # wave_kings_light.gd: glare, shafts, lanterns, storm
var boats: Array = []       # BoatView
var ghosts: Array = []
var ghost_looks: Array = []
var cams: Array = []        # [{cam, boat, yaw, fov, orbit, y}]
var clock := 0.0
var quality := 2
var whole := false
var crowd_mat: ShaderMaterial = null
var start_lamps: Array = []
var can_nodes: Array = []   # the nitro that floats on the course, as in track.nitro
var _preview: BoatView = null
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
static var _sky_cache := {}

func _ready() -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	if OS.has_feature("web") or str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "gl_compatibility":
		quality = 0
	elif OS.has_feature("mobile") or ("Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)):
		quality = 1
	if OS.get_environment("WK_QUALITY") != "":
		quality = clampi(int(OS.get_environment("WK_QUALITY")), 0, 2)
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
	return track.has("theme") and (track.theme == "neon" or _voodoo())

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

## A word standing in the world (`high` metres tall), facing those who come up the course.
func word(text: String, xf: Transform3D, high: float, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 180
	lbl.pixel_size = high / 180.0
	lbl.outline_size = 0
	lbl.modulate = col
	lbl.shaded = false
	lbl.double_sided = false
	var f := load("res://games/wave_kings/fonts/title.ttf") if ResourceLoader.exists("res://games/wave_kings/fonts/title.ttf") else null
	if f != null:
		lbl.font = f
	lbl.transform = xf
	_root.add_child(lbl)

## Skull mode: the same country at a witching hour.
func _palette(theme: String) -> Dictionary:
	var p: Dictionary = (THEMES[theme] as Dictionary).duplicate()
	if not _voodoo() and track.has("id"):
		Light.paint(p, track)
	if _voodoo():
		p.sky = Color("07040f")
		p.hz = Color("35124a") 
		p.sun = Color("b9a0ff")
		p.sun_e = 1.3
		p.fog = Color("1e0c2c")
		for key in ["g1", "g2", "rock1", "rock2", "dirt", "beach", "snow", "bed"]:
			var c: Color = (p[key] as Color).darkened(0.42).lerp(Color("4a2a78"), 0.3)
			var least := 0.30 if key in ["dirt", "beach"] else 0.21      # earth-coloured country went black: the shore must show
			var bright: float = maxf(c.r, maxf(c.g, c.b)) * 0.6 + (c.r + c.g + c.b) * 0.4 / 3.0
			if bright < least:
				c = Color(c.r * least / bright, c.g * least / bright, c.b * least / bright)
			p[key] = c
		p.deep = Color("07101c")
		p.mid = Color("12283a")
		p.shallow = Color("1f5a4a")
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
	_env.glow_enabled = quality == 2 or (quality == 1 and (night or Light.mood_of(track) in ["aurora"]))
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
	boats.clear()
	ghosts.clear()
	start_lamps.clear()
	can_nodes.clear()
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
	sea = Sea.new()
	sea.build(self)
	if land.lay.open:
		land.boom(sea.boom_material())

func _race_scenery() -> void:
	_leaf_mat = Plants.material(0.42 if _voodoo() else 0.0)
	_stone_mat = Fx.stone_material(self)
	if track.theme in ["lake", "fjord", "canyon", "bayou"]:
		var base := (pal.g1 as Color).lerp(pal.rock2, 0.55).lerp(pal.hz, 0.22)
		if track.theme == "fjord" and not _voodoo():
			base = Color("8296b4")
		elif track.theme == "lake" and not _voodoo():
			base = Color("66788c")       # grey-blue rock under the snow, not the beige of the haze
		Fx.ridges(self, land.mid, float(land.span) + 205.0, base)
	var sc := Scenery.new()
	sc.build(self)

func _race_rest() -> void:
	light = Light.new()
	light.setup(self)
	_air = Fx.air(self)
	for b in engine.boats:
		var v := BoatView.new()
		v.setup(self, b.id)
		_root.add_child(v)
		boats.append(v)
	update(0.0)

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
		ghost_looks.append({"boat": "marlin", "rider": "racer", "col": GHOST_COLORS[runs[i].kind]})
		var b = Eng.Boat.new()
		b.id = GHOST + i
		var v := BoatView.new()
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
			near = engine.boat(int(cams[0].boat)).pos.distance_to(g.b.pos)
		g.view.visible = going and engine.t > -0.5
		g.view.ghost_mat.set_shader_parameter("strength", clampf(near / 9.0, 0.2, 1.0))

func look_of(id: int) -> Dictionary:
	if looks.has(id):
		return looks[id]
	if id >= GHOST:
		return ghost_looks[id - GHOST] if id - GHOST < ghost_looks.size() else {"boat": "marlin", "rider": "racer", "col": Color.WHITE}
	return {"boat": {"speed": "marlin", "hydro": "skate", "jet": "wasp"}[str(engine.boat(id).type) if engine != null and id < engine.boats.size() else "speed"], "rider": "racer" if id % 2 == 0 else "comet", "col": Boats.paint(id)}

func set_look(id: int, boat: String, col: Color, more: Dictionary = {}) -> void:
	looks[id] = {"boat": boat, "col": col, "rider": "racer"}
	looks[id].merge(more, true)
	if id < boats.size() and is_instance_valid(boats[id]):
		boats[id].build()

const BERTH := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform vec3 low : source_color;
uniform vec3 high : source_color;
void fragment() {
	vec2 p = UV * 26.0;
	vec3 a = texture(ripple, p * 0.09 + TIME * 0.012).rgb;
	vec3 b = texture(ripple, p.yx * 0.21 - TIME * 0.02).rgb;
	vec2 l = (a.rg - 0.5) * 0.5 + (b.rg - 0.5) * 0.3;
	ALBEDO = mix(low, high, clamp(0.35 + l.x * 1.3 + l.y, 0.0, 1.0) * 0.6);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(l.x, 1.0, l.y)), 0.0)).xyz);
}
"""

## The Garage: this world shows one boat in its berth instead of a race. Call turn(dt) each frame.
func preview(boat: String, col: Color, more: Dictionary = {}) -> void:
	looks[0] = {"boat": boat, "col": col, "rider": "racer"}
	looks[0].merge(more, true)
	if _preview != null:
		_preview.build()
		return
	engine = null
	pal = _palette("neon")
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
	# a boathouse: dark water, a jetty round three sides, planks behind
	var st := new_st()
	var wood := Color("6e4c32") if not _voodoo() else Color("3a2656")
	for k in 15:
		var b := Basis(Vector3.UP, PI + (k - 7) * 0.2)
		box(st, Transform3D(b, b * Vector3(0, 2.2, -10.0)), Vector3(1.98, 8.0, 0.2), wood.darkened(0.30 + 0.07 * (k % 3)))
		box(st, Transform3D(b, b * Vector3(0, 0.10, -7.4)), Vector3(1.50, 0.12, 2.6), wood.darkened(0.06 * (k % 2)))
		if k % 3 == 0:
			cyl(st, Transform3D(Basis.IDENTITY, b * Vector3(0, -1.2, -6.2)), 0.13, 0.12, 1.9, wood.darkened(0.35), 9)
			ring(st, Transform3D(Basis.IDENTITY, b * Vector3(0, 0.45, -6.2)), 0.14, 0.03, Color("e6dcc0"), 12, 5)
	_mesh(st, _lit)
	var pool := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(26, 26)
	pool.mesh = disc
	var pm := ShaderMaterial.new()
	pm.shader = Fx._shader(BERTH)
	pm.set_shader_parameter("ripple", Fx.art("water"))
	pm.set_shader_parameter("low", Color("0a2a3a") if not _voodoo() else Color("0c1030"))
	pm.set_shader_parameter("high", Color("2f7c8c") if not _voodoo() else Color("2a6a3a"))
	pool.material_override = pm
	_root.add_child(pool)
	for side in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side * 5.5, 3.4, -3.0)
		lamp.omni_range = 16.0
		lamp.light_energy = 1.5
		lamp.light_color = (Color("ffa04a") if side < 0.0 else Color("8ac4ff")) if not _voodoo() else (Color("39ff14") if side < 0.0 else Color("b48cff"))
		add_child(lamp)
	_preview = BoatView.new()
	_preview.setup(self, 0)
	_root.add_child(_preview)
	_preview.rotation.y = 0.7
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.0, -10.2), Vector3(0, 0.55, 0), Vector3.UP)
	cam.make_current()

func turn(dt: float) -> void:
	clock += dt
	if _preview != null:
		_preview.turn(dt)

# ---------- cameras ----------

func add_camera(boat_id: int, parent: Node = null) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 68.0
	cam.far = 1600.0
	if sea != null:
		sea.add_fan(cam)
	(parent if parent != null else self).add_child(cam)
	cams.append({"cam": cam, "boat": boat_id, "yaw": engine.boat(boat_id).a, "fov": 68.0, "orbit": 0.0, "shake": 0.0, "at": Vector3.ZERO, "ease": 1.0})
	_place_camera(cams[-1], 1.0, true)
	return cam

func snap_cameras() -> void:
	for c in cams:
		_place_camera(c, 1.0, true)

func shake(boat_id: int, by: float) -> void:
	for c in cams:
		if int(c.boat) == boat_id:
			c.shake = minf(1.0, float(c.shake) + by)

func _place_camera(c: Dictionary, dt: float, snap: bool = false) -> void:
	var who := int(c.boat)
	if engine.boat(who).out and not engine.results().is_empty():
		who = int(engine.results()[0])
	var b = engine.boat(who)
	var cam: Camera3D = c.cam
	var p := Vector3(b.pos.x, b.y, b.pos.y)
	if b.finished or engine.t < -3.0:
		c.orbit = float(c.orbit) + dt * 0.5
		var ang: float = b.a + PI + sin(float(c.orbit)) * 1.2 if engine.t < 0.0 else b.a + float(c.orbit)
		var want := p + Vector3(cos(ang) * 9.5, 3.0, sin(ang) * 9.5)
		want.y = maxf(want.y, _floor_at(want) + 1.0)
		cam.position = want if snap else cam.position.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
		c.at = p + Vector3(0, 0.9, 0)          # or the view behind the boat begins by looking at wherever this was left
		c.yaw = b.a
		c.ease = 0.0
		cam.look_at(c.at)
		return
	c.ease = minf(1.0, float(c.ease) + dt / 1.1) if not snap else 1.0      # swings in behind the boat, does not jump there
	var quick_k := float(c.ease) * float(c.ease)
	# it follows where the boat goes, not every wobble of where it points
	var heading: float = b.vel.angle() if b.f > 6.0 else b.a
	heading = lerp_angle(b.a, heading, 0.6)
	c.yaw = lerp_angle(float(c.yaw), heading, clampf(dt * 5.0, 0.0, 1.0)) if not snap else heading
	var fwd := Vector3(cos(float(c.yaw)), 0, sin(float(c.yaw)))
	var ds: float = (track.dir[b.idx] as Vector2).dot(Vector2(fwd.x, fwd.z)) / float(track.step)
	# over the edge of a fall one looks down it, below a ramp up it
	var ahead: float = Tracks.val(track, b.s + ds * 16.0, 0)
	var behind: float = Tracks.val(track, b.s - ds * 4.0, 0)
	var tilt := clampf((ahead - behind) / 20.0, -0.35, 0.35)
	var calm: float = lerpf(b.sea_y, Tracks.val(track, b.s, 0), 0.55)      # it rides out half of the swell, or one gets seasick
	p.y = p.y + (calm - b.sea_y)
	var up := 3.05 - tilt * 3.0 + (0.5 if b.air else 0.0)
	var want := p - fwd * (7.7 + 1.0 * clampf(b.f / b.top, 0.0, 1.2)) + Vector3(0, up, 0)
	want.y = maxf(want.y, _floor_at(want) + 1.3)
	var look := p + fwd * 8.0 + Vector3(0, 0.7 + tilt * 6.5, 0)
	if snap:
		cam.position = want
		c.at = look
	else:
		# most of the boat's own way first, or the camera falls metres behind at speed
		cam.position += Vector3(b.vel.x, 0, b.vel.y) * dt * 0.85
		c.at += Vector3(b.vel.x, 0, b.vel.y) * dt * 0.85
		var flat := cam.position.lerp(want, clampf(dt * lerpf(2.6, 10.0, quick_k), 0.0, 1.0))
		flat.y = lerpf(cam.position.y, want.y, clampf(dt * (4.5 if b.air else 7.0) * lerpf(0.4, 1.0, quick_k), 0.0, 1.0))
		cam.position = flat
		c.at = (c.at as Vector3).lerp(look, clampf(dt * lerpf(3.0, 11.0, quick_k), 0.0, 1.0))
	c.shake = move_toward(float(c.shake), 0.0, dt * 2.4)
	var trouble: float = maxf(float(c.shake), maxf(b.wobble * 0.5, b.rattle * 0.3) if b.crash_t <= 0.0 else 0.0)      # losing it downhill, rocks
	var k := trouble * trouble * 0.22
	cam.look_at(c.at + Vector3(sin(clock * 47.0), sin(clock * 61.0), cos(clock * 53.0)) * k * 3.0)
	cam.rotation.z += -0.05 * b.in_steer * clampf(b.f / b.top, 0.0, 1.0)
	c.fov = lerpf(float(c.fov), 62.0 + 9.0 * clampf(b.f / b.top, 0.0, 1.1) + (11.0 if b.boosting or b.kick_t > 0.3 else 0.0), clampf(dt * 4.0, 0.0, 1.0))
	var room := cam.get_viewport().get_visible_rect().size
	cam.fov = float(c.fov) + (15.0 if room.y > room.x * 1.2 else 0.0)      # a tall window: see more to the sides

## A rival who drives between the camera and the boat it follows fades away: nobody may cover your own boat. Only one who
## really is in the way (within arm's reach of the line from the lens to your boat) or about to fill the lens, and over a
## moment, not at once: any rival within 4.6 m used to turn into a see-through ghost and back, which flickered through
## every start and every overtake (owner 2026-12-28: "flashing of the players when the game started").
func _clear_view(dt: float) -> void:
	var cam: Camera3D = cams[0].cam
	var mine = engine.boat(int(cams[0].boat))
	var eye := cam.position
	var line := Vector3(mine.pos.x, mine.y + 0.9, mine.pos.y) - eye
	var far := maxf(line.length(), 0.1)
	line /= far
	for v in boats:
		if v.id == int(cams[0].boat):
			v.fade(v.pulse if quality > 0 else 0.0)
			continue
		var to: Vector3 = v.position + Vector3(0, 0.9, 0) - eye
		var along := to.dot(line)
		var off := (to - line * along).length()
		var k := 0.0
		if along > -1.0 and along < far - 2.6:
			k = clampf((1.9 - off) / 0.7, 0.0, 1.0)                                 # in the way
		k = maxf(k, clampf((3.4 - to.length()) / 0.9, 0.0, 1.0))      # at the lens
		v.hide_k = move_toward(v.hide_k, k, dt * 5.0)
		if quality == 0:      # the web's renderer cannot fade
			v.visible = v.visible and v.hide_k < 0.6
		else:
			v.fade(maxf(v.hide_k * 1.14, v.pulse))

func _floor_at(p: Vector3) -> float:
	if land == null:
		return -999.0
	return maxf(land.height(p.x, p.z), land._read(land.lv, p.x, p.z) + land._read(land.sw, p.x, p.z) * 0.8)

## Boat `id` came down or hit something, `hard` m/s.
func splash(id: int, hard: float) -> void:
	if id < boats.size() and is_instance_valid(boats[id]):
		boats[id].splash(hard)

# ---------- every frame ----------

func update(dt: float) -> void:
	if engine == null or track.is_empty():
		return
	clock += dt
	for v in boats:
		v.sync(engine.boat(v.id), dt)
	if not ghosts.is_empty():
		_show_ghosts(dt)
	for c in cams:
		_place_camera(c, dt)
	if cams.size() == 1:
		_clear_view(dt)
	elif quality > 0:
		for v in boats:
			v.fade(v.pulse)
	sea.update(engine.t)
	light.update(dt)
	if _air != null and is_instance_valid(_air) and not cams.is_empty():
		var cam: Camera3D = cams[0].cam
		_air.position = cam.position - cam.basis.z * (18.0 if not _air.has_meta("high") else 12.0) + Vector3(0, float(_air.get_meta("high", 1.5)), 0)
	for i in can_nodes.size():
		can_nodes[i].visible = engine.t - engine.cans[i] > Eng.CAN_BACK
	for i in start_lamps.size():
		var c := Color(0.16, 0.05, 0.05)
		if engine.t >= 0.0 and engine.t < 6.0:
			c = Color(0.25, 1.5, 0.4)
		elif engine.t < 0.0 and engine.t >= -3.0 + i:
			c = Color(1.7, 0.22, 0.16)
		start_lamps[i].albedo_color = c

# ---------- one boat with its pilot ----------

## The water a hull throws aside: two sheets from the chines, and behind a hydroplane a tail that stands in the air.
const SPRAY := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform float power = 0.0;        // the sheets, 0..1.3
uniform float turn = 0.0;         // -1..1: the outside of a bend throws more
uniform float tail = 0.0;         // the rooster tail
uniform float run = 0.0;          // metres gone: the pattern stays with the water
uniform float wide = 1.0;
uniform float stern = 2.7;
uniform vec3 tint : source_color = vec3(0.94, 0.98, 1.0);
varying float much;
void vertex() {
	float u = UV.x;
	float v = UV.y;
	float s = VERTEX.x;               // -1, 1 = a sheet; 0 = the tail (VERTEX.z = across it)
	if (abs(s) > 0.5) {
		float p = power * clamp(1.0 + s * turn * 0.9, 0.15, 1.9);
		float open = smoothstep(0.0, 0.35, u) * (1.0 - 0.75 * smoothstep(0.5, 1.0, u));
		VERTEX = vec3(s * (wide * (0.55 + 0.45 * smoothstep(0.0, 0.3, u)) + v * (0.5 + 1.9 * u) * (0.4 + 0.8 * p)), -0.12 + v * (1.25 - 0.62 * v) * p * open * 1.15, mix(-1.5, stern + 1.6, u));
		much = min(p * 1.25, 1.0) * (1.0 - v) * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.7, 1.0, u));
	} else {
		float arc = 4.0 * u * (1.0 - u) * (1.0 - 0.25 * u);
		VERTEX = vec3(VERTEX.z * (0.22 + 1.25 * u) * (0.5 + 0.5 * tail), -0.1 + arc * 2.9 * tail - abs(VERTEX.z) * 0.45 * u, stern + u * 8.5 * tail);
		much = min(tail * 1.4, 1.0) * (1.0 - u) * (1.0 - 0.7 * abs(v * 2.0 - 1.0));
	}
}
void fragment() {
	vec2 q = vec2(UV.x * 1.3 - run * 0.09, UV.y * 0.55);
	float a = texture(ripple, q).b * 0.55 + texture(ripple, q * 2.3 + 0.3).b * 0.55;
	float k = smoothstep(1.0 - much, 1.35 - much, a + 0.28);
	ALBEDO = tint;
	ALPHA = clamp(k * (0.25 + much), 0.0, 0.9);
}
"""

static var _spray_mesh: ArrayMesh
static func spray_mesh() -> ArrayMesh:
	if _spray_mesh != null:
		return _spray_mesh
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for part in [-1.0, 1.0, 0.0]:
		var rows := 12
		var cols := 5
		var base := v.size()
		for i in rows + 1:
			for k in cols + 1:
				var c := float(k) / cols
				v.append(Vector3(part, 0, c * 2.0 - 1.0))
				uv.append(Vector2(float(i) / rows, c))
		for i in rows:
			for k in cols:
				var j := base + i * (cols + 1) + k
				idx.append_array([j, j + cols + 1, j + cols + 2, j, j + cols + 2, j + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_spray_mesh = ArrayMesh.new()
	_spray_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_spray_mesh.custom_aabb = AABB(Vector3(-5, -1, -3), Vector3(10, 5, 16))
	return _spray_mesh

class BoatView extends Node3D:
	const MID := 0.45               # the height it turns over at
	var id := 0
	var ghost := false
	var ghost_mat: ShaderMaterial = null
	var world
	var turnp: Node3D               # flips and leans turn round this point
	var body: Node3D
	var drive: Node3D = null        # outboards, the jet's nozzle: they turn with the wheel
	var pilot: Node3D
	var parts := {}                 # torso, head, arm0L, arm1L, arm0R, arm1R -> MeshInstance3D
	var shape: Dictionary = {}
	var flames: Array = []
	var trail: CPUParticles3D = null
	var trail_kind := "none"
	var shadow: MeshInstance3D
	var stand_in := false            # its pieces throw the shadow of a rougher copy
	var sheets: MeshInstance3D = null
	var sheet_mat: ShaderMaterial = null
	var mist: CPUParticles3D
	var burst: CPUParticles3D
	var lean := 0.0
	var steer := 0.0
	var shift := 0.0                # the pilot's weight: - back, + forward
	var sag := 0.0
	var run := 0.0
	var power := 0.0
	var tail := 0.0
	var crash_dir := 1.0
	var glare: MeshInstance3D = null  # the light the burning nitro throws
	var wake_i := -1

	func setup(p_world, p_id: int) -> void:
		world = p_world
		id = p_id
		turnp = Node3D.new()
		turnp.position.y = MID
		add_child(turnp)
		build()
		mist = _puffs(20 if world.quality == 2 else 11, 0.75, 1.5, 0.9)
		mist.direction = Vector3(0, 0.5, 1)
		mist.position = Vector3(0, 0.15, float(shape.tail) + 0.3)
		burst = _puffs(26 if world.quality == 2 else 14, 0.85, 1.9, -7.0)      # comes down hard: water all round
		burst.one_shot = true
		burst.explosiveness = 0.9
		burst.direction = Vector3(0, 1, 0)
		burst.spread = 62.0
		burst.initial_velocity_min = 3.5
		burst.initial_velocity_max = 7.5
		burst.emission_box_extents = Vector3(1.0, 0.1, 2.0)
		burst.position = Vector3(0, 0.1, 0)
		var wet := Color(0.93, 0.97, 1.0) if not world.is_night() else Color(0.5, 0.58, 0.74)
		mist.color = Color(wet, 0.55)
		burst.color = Color(wet, 0.95)
		if world.engine != null and not ghost:
			sheets = MeshInstance3D.new()
			sheets.mesh = load(world.get_script().resource_path).spray_mesh()
			sheet_mat = ShaderMaterial.new()
			sheet_mat.shader = Fx._shader(SPRAY)
			sheet_mat.set_shader_parameter("ripple", Fx.art("water"))
			sheet_mat.set_shader_parameter("wide", float(shape.wide))
			sheet_mat.set_shader_parameter("stern", float(shape.tail))
			sheet_mat.set_shader_parameter("tint", wet)
			sheets.material_override = sheet_mat
			sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sheets.sorting_offset = 4.0
			add_child(sheets)
			glare = world.light._quad(Vector2(2.4, 2.4), world.light._add_mat("pool", Color(1.0, 0.5, 0.16)), self)
			(glare.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			glare.position = Vector3(0, 0.75, float(shape.tail) + 0.4)
			glare.visible = false
			world.sea.add_wake(id)
			wake_i = world.sea.wakes.size() - 1
		shadow = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.0, 7.0)
		shadow.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_texture = world._blob
		sm.albedo_color = Color(0, 0.02, 0.05, 0.62)
		sm.render_priority = 1
		shadow.material_override = sm
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.top_level = true
		shadow.visible = false
		add_child(shadow)

	func _puffs(amount: int, life: float, size1: float, rise: float) -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.amount = amount
		p.lifetime = life
		p.emitting = false
		p.local_coords = false
		p.spread = 26.0
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 3.6
		p.gravity = Vector3(0, rise, 0)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.5, 0.05, 0.25)
		p.scale_amount_min = size1 * 0.6
		p.scale_amount_max = size1
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1.0))
		p.scale_amount_curve = grow
		var fade_ := Gradient.new()
		fade_.set_color(0, Color(1, 1, 1, 0.6))
		fade_.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = fade_
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -40.0
		p.angular_velocity_max = 40.0
		p.mesh = world._puff_mesh
		p.material_override = world._puff_mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		return p

	func _piece(mesh: Mesh, parent: Node, mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		if ghost:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif stand_in and mesh is ArrayMesh and mesh.get_surface_count() > 0 and world.quality > 0:
			var rough := Fx.thin(mesh, 0.16)          # a blurred shadow needs no detail
			if rough != null:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var sh := MeshInstance3D.new()
				sh.mesh = rough
				sh.material_override = world._car
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				mi.add_child(sh)
		parent.add_child(mi)
		return mi

	## Boat and pilot (again when the look changes).
	func build() -> void:
		if body != null:
			body.queue_free()
		flames.clear()
		parts.clear()
		drive = null
		var look: Dictionary = world.look_of(id)
		# the finer models only where they are seen close: in the Shop and the Garage, everywhere on a strong device
		var fine: bool = world.quality == 2 or world.engine == null
		stand_in = not fine
		var skull: bool = world._voodoo()
		shape = Fx.keep("boat|%s|%s|%s|%s" % [look.boat, (look.col as Color).to_html(), skull, fine], Boats.build.bind(str(look.boat), look.col, skull, fine))
		var r: Dictionary = Fx.keep("rider|%s|%s|%s" % [look.rider, (look.col as Color).to_html(), fine], Boats.rider.bind(str(look.rider), look.col, fine))
		var paint: Material = world._shine if bool(look.get("shine", false)) or look.boat == "gold" else world._car
		var cloth: Material = world._cloth
		if ghost:
			ghost_mat = Fx.ghost_material(look.col)
			paint = ghost_mat
			cloth = ghost_mat
		body = Node3D.new()
		body.position.y = -MID
		turnp.add_child(body)
		_piece(shape.hull, body, paint)
		if not ghost and (shape.glow as ArrayMesh).get_surface_count() > 0:
			_piece(shape.glow, body, world._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if shape.drive != null:
			drive = Node3D.new()
			drive.position = shape.drive_at
			body.add_child(drive)
			_piece(shape.drive, drive, paint)
		for f in shape.flames:
			var fl := _piece(world._flame_mesh, body, world._glow)
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fl.position = f
			fl.visible = false
			flames.append(fl)
		pilot = Node3D.new()
		body.add_child(pilot)
		parts.torso = _piece(r.torso, pilot, cloth)
		parts.head = _piece(r.head, pilot, world._car if not ghost else cloth)
		for s in ["L", "R"]:
			for q in ["arm0", "arm1"]:
				parts[q + s] = _piece(r[q], pilot, cloth)
		_trail(str(look.get("trail", "none")))
		pose(0.0, 0.0, 0.0)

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
			trail.emission_box_extents = Vector3(0.5, 0.2, 0.2)
			trail.position = Vector3(0, 0.6, float(shape.tail) + 0.6)
			add_child(trail)

	## Hands on the wheel, the body leaning into the bend and against what the boat does. `cheer` 0..1 = both arms up.
	func pose(fore: float, side: float, cheer: float) -> void:
		var hip: Vector3 = shape.hip
		var chest := Basis(Vector3.BACK, -side * 0.30) * Basis(Vector3.RIGHT, 0.10 - fore * 0.30)
		var wheel: Vector3 = shape.wheel
		parts.torso.transform = Transform3D(chest, hip)
		parts.head.transform = Transform3D(Basis(Vector3.UP, -steer * 0.45) * Basis(Vector3.BACK, side * 0.22) * Basis(Vector3.RIGHT, -0.02 - 0.12 * fore), hip + chest * Vector3(0, 0.665, -0.03))
		for k in 2:
			var s := -1.0 if k == 0 else 1.0
			var n := "L" if k == 0 else "R"
			var a: Vector3 = hip + chest * Vector3(s * 0.205, 0.455, 0)
			var grip := wheel + Basis(Vector3.RIGHT, 1.12) * Vector3(cos(steer * 0.9) * s * 0.16, 0, sin(steer * 0.9) * s * 0.16)
			grip = grip.lerp(a + Vector3(s * 0.22, 0.56, -0.06), cheer)
			var j := Boats.joint(a, grip, Boats.ARM[0], Boats.ARM[1], Vector3(s * 0.8, -0.55 + cheer, 0.3))
			parts["arm0" + n].transform = Boats.along(a, j[0], Vector3(0, 0, -1))
			parts["arm1" + n].transform = Boats.along(j[0], j[1], Vector3(0, 0, -1))

	var _faded := 0.0
	var hide_k := 0.0               # how far it is faded for standing in the camera's way
	var pulse := 0.0                # how far it is faded because it has just been put back
	## 0 solid .. 1 as good as gone.
	func fade(k: float) -> void:
		if absf(k - _faded) < 0.02 and (k > 0.0 or _faded == 0.0):
			return
		_faded = k
		for c in turnp.find_children("*", "MeshInstance3D", true, false):
			(c as GeometryInstance3D).transparency = minf(k * 0.88, 1.0)

	func turn(dt: float) -> void:
		if trail != null:
			trail.emitting = true
		var c: float = world.clock
		rotation.y = 0.75 + 0.7 * sin(c * 0.45) + 0.0 * dt      # turns from side to side, never its back
		position.y = 0.05 * sin(c * 1.4)
		turnp.basis = Basis(Vector3.BACK, 0.03 * sin(c * 1.1)) * Basis(Vector3.RIGHT, 0.02 * sin(c * 1.4 + 0.8))
		steer = 0.35 * sin(c * 0.9)
		if drive != null:
			drive.rotation.y = steer * 0.4
		pose(0.05 * sin(c * 1.3), 0.15 * steer, 0.0)

	func sync(b, dt: float) -> void:
		visible = not b.gone and not b.out
		if wake_i >= 0:
			world.sea.wakes[wake_i].node.visible = visible
		if not visible:
			return
		position = Vector3(b.pos.x, b.y, b.pos.y)
		rotation = Vector3(0, -b.a - PI / 2.0, 0)
		var quick := clampf(b.f / b.top, 0.0, 1.15)
		var plane := smoothstep(0.12, 0.5, quick)
		var ease_ := func(rate: float) -> float: return 1.0 - exp(-rate * dt) if dt > 0.0 else 1.0
		steer = lerpf(steer, b.in_steer * (1.0 if not b.air else 0.5), ease_.call(9.0))
		var slide: float = b.slide * b.slide_dir
		var tip: float = {"speed": 0.40, "hydro": 0.09, "jet": 0.30}.get(b.type, 0.3)      # a V leans into the bend, a hydroplane stays flat
		lean = lerpf(lean, (b.in_steer * quick + slide * 0.5) * tip * (1.0 if not b.air else 0.4), ease_.call(6.0))
		shift = lerpf(shift, b.in_lean * 0.9 + (0.45 if b.in_brake else 0.0) - (0.35 if b.boosting else 0.0), ease_.call(8.0))
		var c1: float = world.clock
		var jolt: float = b.rattle if not b.air else 0.0
		var skip: float = b.wobble * b.wobble                      # the wind is under it: it dances on its last inches
		var shaken := sin(c1 * 26.0 + id) * jolt * 0.035 + sin(c1 * 17.0 + id * 2.0) * skip * 0.06
		var nod := sin(c1 * 23.0 + id * 1.3) * jolt * 0.03 + sin(c1 * 13.0) * skip * 0.05
		var rot := Basis(Vector3.BACK, b.roll - lean + shaken) * Basis(Vector3.RIGHT, b.pitch + nod)
		if b.trick >= 0:
			var u := sin(PI * clampf(b.trick_t / float(Eng.TRICKS[b.trick][1]), 0.0, 1.0))
			u = smoothstep(0.0, 0.75, u)
			match b.trick:
				Eng.ROLL, Eng.DOUBLE:
					rot = Basis(Vector3.RIGHT, b.pitch) * Basis(Vector3.BACK, -b.turned() * b.trick_dir)
				Eng.BACKFLIP:
					rot = rot * Basis(Vector3.RIGHT, b.turned())
				Eng.FRONTFLIP:
					rot = rot * Basis(Vector3.RIGHT, -b.turned())
				Eng.SPIN:
					rot = Basis(Vector3.UP, -b.turned() * b.trick_dir) * Basis(Vector3.BACK, -0.25 * u * b.trick_dir) * rot
				Eng.WING:
					rot = Basis(Vector3.BACK, -sin(TAU * clampf(b.trick_t / float(Eng.TRICKS[b.trick][1]), 0.0, 1.0)) * 0.75 * b.trick_dir) * rot
				Eng.CORK:
					rot = Basis(Vector3.UP, -b.turned() * b.trick_dir) * Basis(Vector3.BACK, -b.turned() * b.trick_dir) * rot
		elif b.slide > 0.0:
			rot = Basis(Vector3.UP, -0.22 * slide) * rot
		var lift: float = 0.20 * plane - b.squat * 0.6
		if b.crash_t > 0.0:
			var c: float = Eng.CRASH_T - b.crash_t
			var u := clampf(c / 1.15, 0.0, 1.0)
			var hop := maxf(0.0, sin(minf(u * 1.05, 1.0) * PI))
			if b.crash_kind == "blow":            # over backwards, all the way round
				rot = Basis(Vector3.BACK, crash_dir * 0.5 * u) * Basis(Vector3.RIGHT, b.pitch + TAU * smoothstep(0.0, 1.0, u))
				lift = hop * 3.6
			elif b.crash_kind == "nose":
				rot = Basis(Vector3.RIGHT, -PI * 0.55 * sin(u * PI)) * Basis(Vector3.BACK, crash_dir * TAU * smoothstep(0.35, 1.0, u))
				lift = -0.3 + hop * 0.9
			else:                                 # over on its side, round once
				rot = Basis(Vector3.UP, crash_dir * u * 2.6) * Basis(Vector3.BACK, crash_dir * TAU * smoothstep(0.0, 1.0, u))
				lift = hop * 1.3
			lift -= 0.5 * smoothstep(0.7, 1.0, u) * (1.0 - smoothstep(1.4, 1.75, c))      # and settles, half under
		else:
			crash_dir = 1.0 if b.d > 0.0 else -1.0
		turnp.basis = rot.orthonormalized()
		turnp.position = Vector3(0, MID + lift, 0)
		if drive != null:
			drive.rotation.y = steer * 0.45 + slide * 0.35
		pose(shift, clampf(lean * 1.6 + 0.25 * steer, -1.0, 1.0), clampf(b.air_t * 1.5 - 1.2, 0.0, 1.0) if b.air and b.trick == Eng.WING else (0.85 if b.finished and fmod(c1 + id, 3.0) < 1.6 else 0.0))
		for fl in flames:
			fl.visible = b.boosting or b.kick_t > 0.3
			fl.scale = Vector3(1.5, 1.5, 1.5 + 0.8 * sin(world.clock * 40.0 + id))
		if glare != null:
			glare.visible = b.boosting or b.kick_t > 0.3
			glare.scale = Vector3.ONE * (1.0 + 0.22 * sin(world.clock * 34.0 + id))
		if ghost:
			mist.emitting = false
			for fl in flames:
				fl.visible = false
			return
		# ---- the water it moves
		var wet: bool = not b.air and b.crash_t <= 0.0 and b.ramp < 0
		var mine: bool = not world.cams.is_empty() and int(world.cams[0].boat) == id
		power = lerpf(power, (smoothstep(0.1, 0.75, quick) * (0.62 + 0.25 * minf(b.chop, 0.8)) + 0.45 * b.slide + (0.5 if b.wet_t > 0.0 else 0.0)) if wet else 0.0, ease_.call(9.0 if wet else 14.0))
		var want: float = {"speed": 0.42, "hydro": 1.0, "jet": 0.6}.get(b.type, 0.5) * smoothstep(0.45, 1.0, quick) + (0.25 if b.boosting else 0.0)
		tail = lerpf(tail, want * (0.42 if mine else 1.0) if wet else 0.0, ease_.call(5.0))
		run += b.f * dt
		sheets.visible = power > 0.03 or tail > 0.03
		sheet_mat.set_shader_parameter("power", power)
		sheet_mat.set_shader_parameter("tail", tail)
		sheet_mat.set_shader_parameter("turn", clampf(-steer * quick * 0.7 - slide, -1.0, 1.0))
		sheet_mat.set_shader_parameter("run", fmod(run, 1000.0))
		sheets.rotation = Vector3(atan(b.grade), 0, atan(b.side))
		mist.emitting = wet and b.f > 5.0 and not mine
		var fw: Vector2 = b.fwd()
		world.sea.wake(wake_i, b.pos - fw * (float(shape.tail) - 0.5), smoothstep(1.0, 9.0, absf(b.f)) if wet else 0.0, world.clock)
		# the shadow lies on the water under it while it flies
		shadow.visible = b.air and b.crash_t <= 0.0
		if shadow.visible:
			var high: float = maxf(b.y - b.sea_y, 0.0)
			shadow.global_transform = Transform3D(Basis(Vector3.UP, -b.a - PI / 2.0) * Basis.from_scale(Vector3.ONE * clampf(1.0 - high * 0.05, 0.5, 1.0)), Vector3(b.pos.x, b.sea_y + 0.18, b.pos.y))
		if trail != null:
			trail.emitting = b.f > 9.0 and not b.finished and b.crash_t <= 0.0
		# back on the course after a crash: it comes and goes softly for a moment (nothing can hit it yet)
		var back: float = b.back_t if b.crash_t <= 0.0 else 0.0
		pulse = (0.5 - 0.5 * cos(world.clock * 22.0)) * 0.62 * clampf(back * 1.6, 0.0, 1.0)
		turnp.visible = not (world.quality == 0 and back > 0.0 and fmod(world.clock * 5.0, 1.0) < 0.3)      # the web's renderer cannot fade

	## It came down, or hit something: water goes up all round.
	func splash(hard: float) -> void:
		burst.initial_velocity_max = clampf(3.0 + hard * 0.45, 4.0, 10.0)
		burst.restart()
		burst.emitting = true

extends Node3D

## Road Rage: the 3D world. Everything is built in code from the track's centre line
## (road_rage_tracks.gd): the road ribbon, kerbs, shoulders, barriers, banks, a start arch, boost
## pads, item boxes, scenery for six themes (as MultiMeshes), the karts and whatever is flying or
## lying on the road. It only SHOWS the race: road_rage_engine.gd decides everything.
## Shapes are vertex-coloured boxes, tubes and balls merged into a few meshes; trees, rocks and
## plants come from the model library (games/road_rage/models/, baked into the same meshes by
## model(); a missing file falls back to the old code-built shape).
##
## Look pass 2026-12-25 (owner: "make all the graphics better"): vertex colours are read as sRGB
## (they were read as linear, which is what made every colour pastel), the sun casts shadows,
## shining parts bloom, the ground and the road have a grain, clouds or stars in the sky, hills on
## the horizon, rounded shapes (rbox) for vehicles. `quality` picks how much of it a device gets.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const Eng = preload("res://scripts/games/road_rage/road_rage_engine.gd")
const Cars = preload("res://scripts/games/road_rage/road_rage_cars.gd")       # paints and vehicles (looks only)
const Themes = preload("res://scripts/games/road_rage/road_rage_themes.gd")   # round-3 tracks + the Viral Lap
const Fx = preload("res://scripts/games/road_rage/road_rage_fx.gd")           # shaders, horizon, trackside, air, fading

const Ghosts = preload("res://scripts/games/road_rage/road_rage_ghosts.gd")   # Time Trial: old runs that drive again
const Tunnels = preload("res://scripts/games/road_rage/road_rage_tunnels.gd")   # everything you drive through
const Peaks = preload("res://scripts/games/road_rage/road_rage_peaks.gd")       # mountains
const Sights = preload("res://scripts/games/road_rage/road_rage_sights.gd")     # one great sight per country
const Farm = preload("res://scripts/games/road_rage/road_rage_farm.gd")         # barns, mills, cows...
const Neon = preload("res://scripts/games/road_rage/road_rage_neon.gd")
const Plants = preload("res://scripts/games/road_rage/road_rage_plants.gd")      # firs (Throttle's)
const Ads = preload("res://scripts/games/road_rage/road_rage_ads.gd")           # billboards
const Extras = preload("res://scripts/games/road_rage/road_rage_extras.gd")   # shortcuts, coins, checkpoints, slipstream, ghosts, trails

const KART_COLORS := [Color("e5392f"), Color("f5c518"), Color("3ed6a0"), Color("3aa0ff"), Color("a35bd6"), Color("9aa3ad")]
const TURBO_COLORS := [Color("4fc3ff"), Color("ff9a2e"), Color("c86bff")]
const THEMES := {
	"meadow": {"sky": Color("3f8fe8"), "hz": Color("ffd9a0"), "ground": Color("4f9b3a"), "shoulder": Color("63b548"), "road": Color("5a5d66"),
		"sun": Color("fff1d0"), "sun_e": 1.3, "fog": Color("ffe2b8"), "fog_d": 0.0016, "mud": Color("6b4a2a"), "floor": -0.6},
	"desert": {"sky": Color("3a9ad9"), "hz": Color("f7e3b0"), "ground": Color("d9b36a"), "shoulder": Color("e6c583"), "road": Color("6a5f58"),
		"sun": Color("fff4dc"), "sun_e": 1.5, "fog": Color("f3dfae"), "fog_d": 0.0018, "mud": Color("b58f4a"), "floor": -0.6},
	"snow": {"sky": Color("6fa8dc"), "hz": Color("e8f1fb"), "ground": Color("e9f0f7"), "shoulder": Color("f7fbff"), "road": Color("7d8794"),
		"sun": Color("f2f6ff"), "sun_e": 1.2, "fog": Color("e3edf8"), "fog_d": 0.003, "mud": Color("b9d6ef"), "floor": -0.6},
	"city": {"sky": Color("0a0d2a"), "hz": Color("3a1a5c"), "ground": Color("15182b"), "shoulder": Color("1d2038"), "road": Color("3a3d4d"),
		"sun": Color("8fa0ff"), "sun_e": 0.7, "fog": Color("2a1650"), "fog_d": 0.002, "mud": Color("222222"), "floor": -0.05},
	"lava": {"sky": Color("1a0806"), "hz": Color("7a2a10"), "ground": Color("ff5a1a"), "shoulder": Color("2a1c1a"), "road": Color("3a3030"),
		"sun": Color("ffb080"), "sun_e": 0.9, "fog": Color("5a1a08"), "fog_d": 0.004, "mud": Color("222222"), "floor": 0.0},
	"sky": {"sky": Color("2f6fe0"), "hz": Color("bfe6ff"), "ground": Color("ffffff"), "shoulder": Color("dfefff"), "road": Color("8fb8e8"),
		"sun": Color("ffffff"), "sun_e": 1.4, "fog": Color("cfeaff"), "fog_d": 0.0014, "mud": Color("222222"), "floor": 0.0},
}

var engine
var track: Dictionary = {}
var pal: Dictionary = {}
var skin := "classic"
var color_shift := 0      # (before the Garage: the player's colour as a shift along KART_COLORS; unused now)
## How each kart looks: kart id -> {"car": vehicle id, "col": Color}. The game fills it before
## load_race(); a kart it does not name wears the plain kart in its own colour.
var looks := {}
var _preview: KartView = null   # the Garage's turntable (preview())
## Skid marks: SKIDS dark strips on the road, one MultiMesh; the oldest is laid again when all are down.
const SKIDS := 520
var _skids: MultiMesh
var _skid_i := 0
var _puff_mat: StandardMaterial3D    # dust and tyre smoke: soft see-through squares that face the camera
var _puff_mesh: QuadMesh
var _clod_mesh: BoxMesh
var clock := 0.0
var karts: Array = []       # KartView
var obj_nodes := {}         # engine object id -> Node3D
var box_nodes: Array = []
var cams: Array = []        # [{cam, kart, yaw, fov}]
var _root: Node3D           # everything of the current track (freed on the next load)
var _lit: StandardMaterial3D
var crowd_mat: ShaderMaterial = null    # the spectators (Fx._cheer)
var _glow: StandardMaterial3D
var _pad_mat: StandardMaterial3D
var _box_mat: StandardMaterial3D
var _floor_mat: Material          # a ground shader, or a drifting picture (lava, clouds, sea)
var _wheel_mesh: ArrayMesh
## 2 = a PC with a real graphics card, 1 = phones and weak built-in chips, 0 = the web build.
## RR_QUALITY in the environment overrides it (review shots).
var quality := 2
var _shine: StandardMaterial3D
var _car: StandardMaterial3D        # vehicles: the same vertex colours, with a shine
var _ground: Material                # shoulders, banks: vertex colour x a grain
var _grain: ImageTexture
var _blob: ImageTexture             # a soft round spot (shadows under karts, dust)
var _box_mesh: ArrayMesh            # the item box
var _flame_mesh: ArrayMesh
const LONG_LAP := 1125       # samples: from here on a lap is built in pieces, on a bigger floor (900 before the longer laps)
const MODELS := "res://games/road_rage/models/"
static var _model_cache := {}       # model name -> [[PackedVector3Array, PackedVector3Array, Color, bool leaf]...]
static var _sky_cache := {}         # "day" / "night" -> ImageTexture
var _env: Environment
var _sun: DirectionalLight3D
var _obj_meshes := {}
var start_lamps: Array = []   # the three lamps on the start arch (materials)
var _air: CPUParticles3D = null
var _atlas_before := -1       # the sun-shadow picture's size before this game made it smaller
var _sectors: Array = []    # the Viral Lap: one palette per stretch (empty on every other track)
var extras: Node3D = null    # Extras, one per track
var portals: Array = []      # the mouths of the tunnels: {xf (its middle, +z looks at whoever comes), wall, i, into}
var reserved: Array = []     # places kept free of scenery: [Vector2, metres]
var _span := [0, -1]         # the stretch whose scenery is being built (a long lap goes through several countries)
var _now: Dictionary = {}   # the sky / light / fog showing now (eased towards the stretch the camera is in)

func _ready() -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	if OS.has_feature("web") or str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "gl_compatibility":
		quality = 0
	elif OS.has_feature("mobile") or ("Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)):
		quality = 1
	if OS.get_environment("RR_QUALITY") != "":
		quality = clampi(int(OS.get_environment("RR_QUALITY")), 0, 2)
	_lit = StandardMaterial3D.new()
	_lit.vertex_color_use_as_albedo = true
	_lit.vertex_color_is_srgb = true     # the colours in this game are written as seen (they were read as linear: pastel)
	_lit.roughness = 0.9
	_lit.metallic_specular = 0.0     # no sky sheen: it washed every colour out to pastel
	_lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_car = _lit.duplicate()
	_car.roughness = 0.38            # paint: a highlight from the sun only (the sky is not mirrored)
	_car.metallic_specular = 0.55
	if quality > 0:
		_car.rim_enabled = true
		_car.rim = 0.35
		_car.rim_tint = 0.4
	_grain = _make_grain()
	_ground = _lit.duplicate()
	_ground.roughness = 1.0
	_ground.albedo_texture = _grain
	_ground.uv1_triplanar = true
	_ground.uv1_world_triplanar = true
	_ground.uv1_scale = Vector3.ONE * 0.085
	_ground.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_shine = _car.duplicate()        # the earned colors: polished, a brighter edge
	_shine.roughness = 0.16
	_shine.metallic_specular = 1.0
	_shine.rim_enabled = true
	_shine.rim = 0.35
	_shine.rim_tint = 0.6
	_glow = StandardMaterial3D.new()
	_glow.vertex_color_use_as_albedo = true
	_glow.vertex_color_is_srgb = true
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	if quality > 0:
		_glow.albedo_color = Color(1.7, 1.7, 1.7)   # brighter than white: these parts bloom
	_pad_mat = _glow.duplicate()
	# item boxes: solid (owner 2026-12-26: the see-through ones looked hollow, a side seemed to be missing)
	_box_mat = StandardMaterial3D.new()
	# _box_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# _box_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box_mat.vertex_color_use_as_albedo = true
	_box_mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # rbox() winds its faces both ways: without this the crate was hollow from two of its six sides
	_box_mat.roughness = 0.3
	_box_mat.metallic_specular = 0.7
	_box_mat.emission_enabled = true
	_box_mat.emission_energy_multiplier = 0.35
	_box_mat.albedo_color = Color(1, 0.8, 0.2)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = ProceduralSkyMaterial.new()
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.25
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # filmic turned the flat cartoon colours pastel
	if quality > 0:
		_env.glow_enabled = true
		_env.glow_intensity = 0.7
		_env.glow_strength = 1.0
		_env.glow_bloom = 0.0
		_env.glow_hdr_threshold = 1.05
		_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		# only the brightest parts bloom, in fewer steps: a third of the cost on a weak chip
		if quality == 1:
			for lv in 7:
				_env.set_glow_level(lv, 1.0 if lv in [2, 4] else 0.0)
	# a little more depth and colour over the whole picture
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.07
	_env.adjustment_saturation = 1.16
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-52, 35, 0)
	# the sun's shadows: far and in two steps on a strong PC, short and plain on a phone, none on the web
	_sun.shadow_enabled = quality > 0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 110.0 if quality == 2 else 48.0
	_sun.shadow_bias = 0.06
	_sun.shadow_normal_bias = 1.2
	_sun.shadow_opacity = 0.62
	_sun.shadow_blur = 1.2
	add_child(_sun)
	if quality == 1:   # half the size: the shadows of six karts do not need more
		_atlas_before = int(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size"))
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	_wheel_mesh = _make_wheel()
	_box_mesh = _make_box_mesh()
	var fst := new_st()
	cyl(fst, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), 0.2, 0.0, 1.0, Color("ff8a1a"), 8)
	cyl(fst, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, -0.02)), 0.11, 0.0, 0.7, Color("fff3b0"), 8)
	_flame_mesh = fst.commit()
	# a soft round puff, painted once
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) * clampf(1.6 - r, 0.0, 1.0)))
	_blob = ImageTexture.create_from_image(img)
	_puff_mat = StandardMaterial3D.new()
	_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puff_mat.albedo_texture = _blob
	_puff_mat.vertex_color_use_as_albedo = true
	_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_puff_mat.billboard_keep_scale = true
	_puff_mesh = QuadMesh.new()
	_puff_mesh.size = Vector2(1.0, 1.0)
	_clod_mesh = BoxMesh.new()
	_clod_mesh.size = Vector3.ONE * 0.1

func _exit_tree() -> void:
	if _atlas_before > 0:
		RenderingServer.directional_shadow_atlas_set_size(_atlas_before, bool(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/16_bits")))
		_atlas_before = -1

## Is it dark on this track (the lines, boards and headlamps change)?
func is_night() -> bool:
	if not track.has("theme"):      # the Garage: no track
		return false
	return track.theme in ["city", "lava"] or _voodoo() or float(pal.sun_e) < 1.0

## The grain of grass, sand, snow and tarmac: a grey picture near white that tiles, laid over the
## ground's own colour (bigger blotches plus a fine speckle).
func _make_grain() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var cells: Array = []
	for i in 64:
		cells.append(rng.randf())
	for y in n:
		for x in n:
			# two layers of tiling value noise (8 and 4 cells across), then a speckle
			var v := 0.0
			for layer in [[8, 0.6], [4, 0.4]]:
				var c: int = layer[0]
				var fx := float(x) * c / n
				var fy := float(y) * c / n
				var x0 := int(fx) % c
				var y0 := int(fy) % c
				var tx := fx - int(fx)
				var ty := fy - int(fy)
				tx = tx * tx * (3.0 - 2.0 * tx)
				ty = ty * ty * (3.0 - 2.0 * ty)
				var a: float = cells[(y0 * c + x0) % 64]
				var b: float = cells[(y0 * c + (x0 + 1) % c) % 64]
				var d: float = cells[(((y0 + 1) % c) * c + x0) % 64]
				var e: float = cells[(((y0 + 1) % c) * c + (x0 + 1) % c) % 64]
				v += lerpf(lerpf(a, b, tx), lerpf(d, e, tx), ty) * float(layer[1])
			var g := 0.8 + 0.2 * v - 0.07 * rng.randf()
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------- shape helpers (vertex-coloured, into a SurfaceTool) ----------

static func new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, nrm: Vector3 = Vector3.ZERO) -> void:
	if nrm == Vector3.ZERO:
		nrm = (b - a).cross(d - a).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(nrm)
		st.add_vertex(v)

static func box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)]]
	var tall := size.y > 1.6   # walls and towers grow darker towards the ground
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1] * h
		var v: Vector3 = f[2] * h
		var c: Vector3 = n * h
		var shade := col if n.y > 0.5 else (col.darkened(0.28) if n.y < -0.5 else col.darkened(0.1 + 0.08 * absf(n.x)))
		var low := shade.darkened(0.16) if tall and absf(n.y) < 0.5 else shade
		var wn := (xf.basis * n).normalized()
		for p in [c - u - v, c + u - v, c + u + v, c - u - v, c + u + v, c - u + v]:
			st.set_color(low if p.y < 0.0 else shade)
			st.set_normal(wn)
			st.add_vertex(xf * p)

## A box with rounded edges (radius `r`): each face is a 3 x 3 grid whose outer rows bend round the
## edge, with smooth normals, so the light rolls over it. Vehicles are made of these.
static func rbox(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, r: float = 0.08) -> void:
	var h := size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.96)
	var inner := h - Vector3(r, r, r)
	for axis in 3:
		var ua := (axis + 1) % 3
		var va := (axis + 2) % 3
		var us := [-h[ua], -inner[ua], inner[ua], h[ua]]
		var vs := [-h[va], -inner[va], inner[va], h[va]]
		for sgn in [-1.0, 1.0]:
			var pts: Array = []
			var nrm: Array = []
			var cols: Array = []
			for iv in 4:
				for iu in 4:
					var p := Vector3.ZERO
					p[axis] = sgn * h[axis]
					p[ua] = us[iu]
					p[va] = vs[iv]
					var c := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
					var n := (p - c).normalized()
					pts.append(xf * (c + n * r))
					nrm.append((xf.basis * n).normalized())
					# the old box's painted light, bent round the corners: top bright, sides a little darker, underside dark
					cols.append(col.darkened(0.28 * maxf(-n.y, 0.0) + (0.1 + 0.08 * absf(n.x)) * (1.0 - absf(n.y))))
			for iv in 3:
				for iu in 3:
					var i0 := iv * 4 + iu
					for k in [i0, i0 + 1, i0 + 5, i0, i0 + 5, i0 + 4]:
						st.set_color(cols[k])
						st.set_normal(nrm[k])
						st.add_vertex(pts[k])

## A tube / cone standing on y = 0 (r1 at the bottom, r2 at the top), with a lid when r2 > 0.
static func cyl(st: SurfaceTool, xf: Transform3D, r1: float, r2: float, h: float, col: Color, seg: int = 8) -> void:
	var foot := col.darkened(0.14) if h > 1.2 else col   # tall things stand in their own shade
	var slope := (r1 - r2) / maxf(h, 0.001)              # a cone's sides lean: so do its normals
	for s in seg:
		var a0 := TAU * s / seg
		var a1 := TAU * (s + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var pts := [d0 * r1, d1 * r1, d1 * r2 + Vector3(0, h, 0), d0 * r1, d1 * r2 + Vector3(0, h, 0), d0 * r2 + Vector3(0, h, 0)]
		var nrm := [d0, d1, d1, d0, d1, d0]
		var low := [true, true, false, true, false, false]
		for i in 6:
			st.set_color(foot if low[i] else col)
			st.set_normal((xf.basis * ((nrm[i] as Vector3) + Vector3(0, slope, 0))).normalized())
			st.add_vertex(xf * pts[i])
		if r2 > 0.0:
			for p in [Vector3(0, h, 0), d0 * r2 + Vector3(0, h, 0), d1 * r2 + Vector3(0, h, 0)]:
				st.set_color(col.lightened(0.08))
				st.set_normal((xf.basis * Vector3.UP).normalized())
				st.add_vertex(xf * p)

static func ball(st: SurfaceTool, xf: Transform3D, r: float, col: Color, seg: int = 8, rings: int = 5) -> void:
	# a little rounder than asked, and shaded from a bright crown to a darker underside
	seg += 2
	rings += 1
	for i in rings:
		var p0 := PI * i / rings
		var p1 := PI * (i + 1) / rings
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var q := [Vector3(sin(p0) * cos(a0), cos(p0), sin(p0) * sin(a0)), Vector3(sin(p0) * cos(a1), cos(p0), sin(p0) * sin(a1)),
				Vector3(sin(p1) * cos(a1), cos(p1), sin(p1) * sin(a1)), Vector3(sin(p1) * cos(a0), cos(p1), sin(p1) * sin(a0))]
			for k in [0, 1, 2, 0, 2, 3]:
				var up: float = (q[k] as Vector3).y
				st.set_color(col.lightened(0.07 * up) if up > 0.0 else col.darkened(-0.2 * up))
				st.set_normal((xf.basis * q[k]).normalized())
				st.add_vertex(xf * (q[k] * r))

## A ring (a tyre, a steering wheel, a hoop) lying flat round the y axis: `r` to the middle of the
## tube, `t` the tube's own radius.
static func ring(st: SurfaceTool, xf: Transform3D, r: float, t: float, col: Color, seg: int = 14, sides: int = 6) -> void:
	for s in seg:
		for k in sides:
			var q: Array = []
			var nn: Array = []
			for c in [[s, k], [s + 1, k], [s + 1, k + 1], [s, k + 1]]:
				var a: float = TAU * float(c[0]) / seg
				var b: float = TAU * float(c[1]) / sides
				var n := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				q.append(Vector3(cos(a) * r, 0, sin(a) * r) + n * t)
				nn.append(n)
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal((xf.basis * nn[i]).normalized())
				st.add_vertex(xf * q[i])

## A tube from point a to point b (an arm, a pipe, a strut).
static func rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, seg: int = 6, r2: float = -1.0) -> void:
	var d := b - a
	var up := d.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	cyl(st, Transform3D(Basis(side, up, side.cross(up)), a), r, r if r2 < 0.0 else r2, d.length(), col, seg)

## A model from the library (games/road_rage/models/<name>.glb), added to `st` like any other
## shape: its triangles take their material's colour as vertex colours, so it is lit, dimmed and
## instanced exactly like the code-built scenery. `leaf`: another colour for its leaves (blossom,
## autumn). Returns false when the file is not there (the caller then builds its old shape).
static func model(st: SurfaceTool, name: String, xf: Transform3D, dim: float = 0.0, leaf = null) -> bool:
	if not _model_cache.has(name):
		_model_cache[name] = _read_model(name)
	var parts: Array = _model_cache[name]
	if parts.is_empty():
		return false
	var box: AABB = _model_cache[name + "#box"]
	for part in parts:
		var col: Color = part[2]
		var kind: int = part[3]   # 0 = wood, rock, snow...; 1 = leaves; 2 = the darker leaves; 3 = the lighter ones
		if kind > 0:
			# the pack's greens are dull: every leaf takes the theme's colour (or the model's own, brightened)
			var want: Color = leaf if leaf != null else Color("4aa544")
			col = want if kind == 1 else (want.darkened(0.22) if kind == 2 else want.lightened(0.18))
		col = col.darkened(dim)
		var vs: PackedVector3Array = part[0]
		var ns: PackedVector3Array = part[1]
		for i in vs.size():
			# crowns are lit from above: the foot of the model a little darker
			var up := clampf((vs[i].y - box.position.y) / maxf(box.size.y, 0.01), 0.0, 1.0)
			st.set_color(col.darkened(0.2 * (1.0 - up)))
			st.set_normal((xf.basis * ns[i]).normalized())
			st.add_vertex(xf * vs[i])
	return true

## The same, stood on the ground at (x, z) and scaled so it is `h` metres tall.
static func plant(st: SurfaceTool, name: String, h: float, dim: float = 0.0, leaf = null, x: float = 0.0, z: float = 0.0, yaw: float = 0.0) -> bool:
	if not _model_cache.has(name):
		_model_cache[name] = _read_model(name)
	if (_model_cache[name] as Array).is_empty():
		return false
	var box: AABB = _model_cache[name + "#box"]
	var k := h / maxf(box.size.y, 0.01)
	var mid := box.position + box.size / 2.0
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(k, k, k))
	return model(st, name, Transform3D(b, Vector3(x, 0, z) - b * Vector3(mid.x, box.position.y, mid.z)), dim, leaf)

## The models' own materials are never drawn, but thrown away while their shader is still being compiled the game stands
## still until it is done (5 s on a first start, 2026-12-31).
static var _model_mats: Array = []
static func _read_model(name: String) -> Array:
	var path := MODELS + name + ".glb"
	if not ResourceLoader.exists(path):
		return []
	var scene := load(path) as PackedScene
	if scene == null:
		return []
	var root := scene.instantiate()
	var parts: Array = []
	var box := AABB()
	var first := true
	var todo: Array = [[root, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var it: Array = todo.pop_back()
		var node: Node = it[0]
		var xf: Transform3D = it[1]
		if node is Node3D:
			xf = xf * (node as Node3D).transform
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mesh: Mesh = (node as MeshInstance3D).mesh
			for si in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(si)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms = arr[Mesh.ARRAY_NORMAL]
				var idx = arr[Mesh.ARRAY_INDEX]
				var mat := mesh.surface_get_material(si)
				_model_mats.append(mat)
				var col := Color(0.6, 0.6, 0.6)
				if mat is BaseMaterial3D:
					col = (mat as BaseMaterial3D).albedo_color
				var mname := (str(mat.resource_name) if mat != null else "").to_lower()
				var kind := 0
				if mname in ["green", "orange"]:
					kind = 1
				elif mname == "darkgreen":
					kind = 2
				elif mname == "lightorange":
					kind = 3
				elif mname == "snow":
					col = Color("f4f8ff")
				elif mname in ["wood", "coconuts"]:
					col = Color("7a5230") if mname == "wood" else Color("5a3a22")
				elif mname == "rock":
					col = Color("8a8f96")
				elif mname == "yellow":
					col = Color("f0c83a")
				elif mname == "cyan":
					col = Color("e85a8a")    # the flowers' other colour: pink reads better than the pack's dark teal
				elif mname == "white":
					col = Color("efe9dc")
				var vs := PackedVector3Array()
				var ns := PackedVector3Array()
				var count: int = idx.size() if idx != null and idx.size() > 0 else verts.size()
				for i in count:
					var vi: int = idx[i] if idx != null and idx.size() > 0 else i
					var v: Vector3 = xf * verts[vi]
					vs.append(v)
					ns.append((xf.basis * (norms[vi] if norms != null and norms.size() > vi else Vector3.UP)).normalized())
					if first:
						box = AABB(v, Vector3.ZERO)
						first = false
					else:
						box = box.expand(v)
				parts.append([vs, ns, Color(col.r, col.g, col.b), kind])
		for ch in node.get_children():
			todo.append([ch, xf])
	root.free()
	_model_cache[name + "#box"] = box
	return parts

static func at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))

func _mesh(st: SurfaceTool, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	(parent if parent != null else _root).add_child(mi)
	return mi

# ---------- palette ----------

func set_skin(name_: String) -> void:
	if skin == name_:
		return
	skin = name_
	if engine != null and not track.is_empty():
		load_race(engine)

func _voodoo() -> bool:
	return skin == "voodoo"

func _palette(theme: String) -> Dictionary:
	var p: Dictionary = (Themes.PALETTES[theme] if Themes.PALETTES.has(theme) else THEMES[theme]).duplicate()
	return _skinned(p, theme)

## Skull mode's version of a palette (also of each stretch of the Viral Lap).
func _skinned(p: Dictionary, theme: String) -> Dictionary:
	if _voodoo():
		# the same place at a witching hour: black-violet sky, sickly green light
		p.sky = Color("07040f")
		p.hz = Color("2a0f3a")
		p.sun = Color("b48cff")
		p.sun_e = 0.75
		p.fog = Color("1a0a26")
		if theme != "lava":
			p.ground = (p.ground as Color).darkened(0.6).lerp(Color("2a0f3a"), 0.35)
		p.shoulder = (p.shoulder as Color).darkened(0.55).lerp(Color("2a0f3a"), 0.3)
		p.road = (p.road as Color).darkened(0.35)
	return p

func _neon() -> Color:
	return Color("39ff14") if _voodoo() else Color("ffd23f")

# ---------- building a track ----------

func load_race(p_engine) -> void:
	for part in race_steps(p_engine):
		part.call()

## The same in pieces (warm_start.gd builds a race behind the menu, a piece a frame).
func race_steps(p_engine) -> Array:
	return [_race_base.bind(p_engine), _race_road, _race_sights, _race_scenery, _race_rest]

func race_root() -> Node3D:
	return _root

func _race_base(p_engine) -> void:
	engine = p_engine
	track = engine.track
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	add_child(_root)
	karts.clear()
	obj_nodes.clear()
	box_nodes.clear()
	for c in cams:
		if is_instance_valid(c.cam):
			c.cam.queue_free()
	cams.clear()
	pal = _palette(str(track.theme))
	_mood = {}
	if not _voodoo():
		_mood = MOODS.get(str(Tracks.TRACKS[int(track.index)].get("mood", "")), {})
		for key in _mood:
			if key != "high":
				pal[key] = _mood[key]
	_sectors.clear()
	if track.theme == "viral":
		for sc in Themes.SECTORS:
			var sp: Dictionary = (pal as Dictionary).duplicate()
			for key in ["sky", "hz", "ground", "shoulder", "sun", "sun_e", "fog", "fog_d"]:
				sp[key] = sc[key]
			_sectors.append(_skinned(sp, "viral"))
	for key in track.stages:     # a long track through several countries
		_sectors.append(_palette(str(key)))
	if not track.stages.is_empty():
		for key in ["sky", "hz", "ground", "shoulder", "sun", "sun_e", "fog", "fog_d"]:
			pal[key] = _sectors[0][key]
	portals.clear()
	reserved.clear()
	extras = Extras.new()
	extras.name = "Extras"
	extras.prepare(self)
	_root.add_child(extras)
	ghosts.clear()
	_now = (pal as Dictionary).duplicate()
	_apply_sky(_now)
	_sky_cover()

func _race_road() -> void:
	var gm := Fx.ground_material(self, Color.WHITE)
	if gm != null:
		_ground = gm
	_build_road()
	_build_floor()

func _race_sights() -> void:
	Tunnels.build(self)
	_build_sights()
	Ads.build(self)

func _race_scenery() -> void:
	_build_scenery()
	Fx.furniture(self)

func _race_rest() -> void:
	_build_backdrop()
	extras.build()
	_air = Fx.air(self)
	for b in engine.boxes:
		var mi := _item_box(_box_mat)
		mi.position = (b.pos as Vector3) + Vector3(0, 1.3, 0)
		_root.add_child(mi)
		box_nodes.append(mi)
	_skids = MultiMesh.new()
	_skids.transform_format = MultiMesh.TRANSFORM_3D
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.3, 1.0)
	_skids.mesh = strip
	_skids.instance_count = SKIDS
	_skids.visible_instance_count = 0
	_skid_i = 0
	var skid_node := MultiMeshInstance3D.new()
	skid_node.multimesh = _skids
	var skid_mat := StandardMaterial3D.new()
	skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skid_mat.albedo_color = Color(0.03, 0.03, 0.04, 0.5) if track.theme != "snow" else Color(0.75, 0.82, 0.9, 0.7)
	skid_node.material_override = skid_mat
	_root.add_child(skid_node)
	for k in engine.karts:
		var kv := KartView.new()
		kv.setup(self, k.id)
		_root.add_child(kv)
		karts.append(kv)
	update(0.0)

## One strip of rubber on the road under a sliding rear wheel.
func lay_skid(p: Vector3, heading: float, length: float) -> void:
	if _skids == null:
		return
	var b := Basis(Vector3.UP, -heading - PI / 2.0).scaled(Vector3(1, 1, maxf(length, 0.3)))
	_skids.set_instance_transform(_skid_i % SKIDS, Transform3D(b, p))
	_skid_i += 1
	_skids.visible_instance_count = mini(_skid_i, SKIDS)

## The colour of what a wheel throws up beside the road at sample i.
func ground_dust(i: int) -> Color:
	var c: Color = _pal_at(i).shoulder
	return c.lerp(Color("c9b08a"), 0.35) if track.theme not in ["snow", "city", "lava", "newyork"] else c.lightened(0.15)

## The hour of the day a track is driven at (2026-12-28, owner: "keep improving the graphics"): its "mood" in
## road_rage_tracks.gd replaces the theme's sky, sun and haze, and sets how high the sun stands. Never dark: sun_e
## stays over 1, or the track would count as a night track (headlamps, lit lines). Skull mode keeps its own hour.
const MOODS := {
	"gold": {"sky": Color("3f74c9"), "hz": Color("ffd2a0"), "sun": Color("ffd9a3"), "sun_e": 1.5, "fog": Color("f7cda4"), "fog_d": 0.0017, "high": 23.0},
	"dusk": {"sky": Color("5a70bd"), "hz": Color("ffc6d6"), "sun": Color("ffdbe2"), "sun_e": 1.2, "fog": Color("dccbe8"), "fog_d": 0.0032, "high": 19.0},
	"sunset": {"sky": Color("6551ad"), "hz": Color("ff9c5c"), "sun": Color("ffb574"), "sun_e": 1.4, "fog": Color("f2a676"), "fog_d": 0.002, "high": 15.0},
	"storm": {"sky": Color("46566f"), "hz": Color("a9b5c6"), "sun": Color("e9eeff"), "sun_e": 1.08, "fog": Color("98a6ba"), "fog_d": 0.003, "high": 40.0},
	"dawn": {"sky": Color("2f9ae6"), "hz": Color("ffe3b4"), "sun": Color("fff0c6"), "sun_e": 1.5, "fog": Color("ffe6c4"), "fog_d": 0.0015, "high": 25.0},
}
var _mood := {}

## Sky, light and fog from a palette (the Viral Lap changes them as you drive).
func _apply_sky(p: Dictionary) -> void:
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	sky.sky_top_color = p.sky
	sky.sky_horizon_color = p.hz
	sky.ground_horizon_color = p.hz
	sky.ground_bottom_color = (p.hz as Color).darkened(0.3)
	# (before the look pass, with colours read as linear: ambient 0.4 / 0.45, sun x 0.72)
	var night: bool = track.theme in ["city", "lava"] or _voodoo() or float(p.sun_e) < 1.0
	_env.ambient_light_color = (p.sky as Color).lerp(p.hz, 0.5).lerp(Color.WHITE, 0.55)
	_env.ambient_light_energy = 0.62 if night else 0.55
	_env.fog_light_color = p.fog
	_env.fog_density = p.fog_d
	_sun.light_color = p.sun
	# a lower sun by day: longer shadows, sides that catch the light (it stood at 52 degrees everywhere)
	var high: float = {"meadow": 31.0, "desert": 33.0, "japan": 36.0, "france": 38.0, "newyork": 40.0}.get(str(track.theme), 46.0)
	high = float(_mood.get("high", high))
	_sun.rotation_degrees.x = -high
	_sun.light_energy = float(p.sun_e) * (1.0 if night else 0.92) * pow(sin(deg_to_rad(52.0)) / sin(deg_to_rad(high)), 0.6)
	# by day nothing in the scene shines brighter than white, so a weak chip can skip the bloom
	_env.glow_enabled = quality == 2 or (quality == 1 and (night or not _sectors.is_empty()))
	if not _sectors.is_empty():   # the Viral Lap: its stars fade out over the stretches by day
		sky.sky_cover_modulate = Color.WHITE * clampf(1.0 - (p.sky as Color).get_luminance() * 5.0, 0.0, 1.0)
	if _floor_mat is ShaderMaterial:
		(_floor_mat as ShaderMaterial).set_shader_parameter("tint", p.ground)
	elif _floor_mat != null and _floor_mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		_floor_mat.albedo_color = p.ground

## The theme of the stretch sample i lies in.
func theme_at(i: int) -> String:
	if track.stages.is_empty():
		return str(track.theme)
	return str(track.stages[Themes.sector_of(i, int(track.n), track.stages.size())])

## The ground colours at sample i: the track's own, or on the Viral Lap those of the stretch it is
## in, blended over a few samples where two stretches meet.
func _pal_at(i: int) -> Dictionary:
	if _sectors.is_empty():
		return pal
	var n: int = track.n
	var f := float(posmod(i, n)) * _sectors.size() / n
	var s0 := int(f) % _sectors.size()
	var u := clampf((f - int(f) - 0.9) / 0.1, 0.0, 1.0)
	if u <= 0.0:
		return _sectors[s0]
	var a: Dictionary = _sectors[s0]
	var b: Dictionary = _sectors[(s0 + 1) % _sectors.size()]
	return {"ground": (a.ground as Color).lerp(b.ground, u), "shoulder": (a.shoulder as Color).lerp(b.shoulder, u)}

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
			img = Image.create(1024, 512, false, Image.FORMAT_RGB8)
			img.fill(Color.BLACK)
			for i in 700:
				var up := rng.randf()                      # how high: more stars overhead than at the rim
				var y := int((1.0 - up) * 250.0)
				var x := rng.randi_range(0, 1023)
				var b := rng.randf_range(0.35, 1.0)
				img.set_pixel(x, y, Color(b, b, b * rng.randf_range(0.8, 1.0)))
				if b > 0.85:
					img.set_pixel((x + 1) % 1024, y, Color(b, b, b) * 0.6)
					img.set_pixel(x, mini(y + 1, 511), Color(b, b, b) * 0.6)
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

## Hills (or a skyline, or crags) all round, far off, in the haze: the land no longer ends in a ruler line.
func _build_backdrop() -> void:
	var theme := str(track.theme)
	if theme in ["sky", "tropical"]:
		return
	var st := new_st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 501 + int(track.index)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in track.pos:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var mid := (lo + hi) / 2.0
	var rad := (hi - lo).length() / 2.0 + 330.0
	var base: Color = (pal.ground as Color).lerp(pal.hz, 0.35)
	if theme in ["city", "newyork", "viral"]:
		base = Color("1a1d33") if theme != "newyork" else Color("6a7080")
	elif theme == "lava":
		base = Color("1c100e")
	elif theme in ["snow", "mountain"]:
		base = Color("8fa3bd") if theme == "snow" else Color("5f7a66")
	if _voodoo():
		base = base.darkened(0.6).lerp(Color("2a0f3a"), 0.3)
	if theme not in ["city", "newyork", "viral"]:
		Fx.ridges(self, mid, rad, base)   # (before: 40 round hills or cones, one flat colour each)
		return
	var n := 40
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / n
		var c := Vector3(mid.x + cos(a) * rad * rng.randf_range(0.95, 1.25), float(pal.floor) - 3.0, mid.y + sin(a) * rad * rng.randf_range(0.95, 1.25))
		var col := base.darkened(rng.randf_range(0.0, 0.14))
		if theme in ["city", "newyork", "viral"]:
			var w := rng.randf_range(30.0, 60.0)
			var h := rng.randf_range(50.0, 150.0)
			box(st, Transform3D(Basis(Vector3.UP, -a), c + Vector3(0, h / 2.0, 0)), Vector3(w, h, w), col)
		elif theme in ["lava", "mountain", "snow"]:
			var h := rng.randf_range(90.0, 190.0)
			cyl(st, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c), h * rng.randf_range(0.7, 1.0), 0.0, h, col, 6)
			if theme != "lava":
				cyl(st, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c + Vector3(0, h * 0.62, 0)), h * 0.3, 0.0, h * 0.385, Color("f4f8ff").darkened(0.5 if _voodoo() else 0.0), 6)
		else:
			var h := rng.randf_range(35.0, 80.0)
			ball(st, Transform3D(Basis.from_scale(Vector3(rng.randf_range(1.8, 3.2), 1.0, rng.randf_range(1.8, 3.2))), c), h, col, 9, 4)
	var mi := _mesh(st, _lit)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if theme != "newyork":     # lights in the far windows
		var win := new_st()
		for i in 420:
			var a := rng.randf() * TAU
			var q := Vector3(mid.x + cos(a) * rad * 0.93, rng.randf_range(4.0, 70.0), mid.y + sin(a) * rad * 0.93)
			box(win, Transform3D(Basis(Vector3.UP, -a), q), Vector3(0.4, rng.randf_range(1.0, 2.2), rng.randf_range(1.0, 3.0)), ([Color("ffd86b"), Color("6be3ff"), Color("ff6bd0")][i % 3] as Color).darkened(rng.randf_range(0.2, 0.6)))
		_mesh(win, _glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## An item box: a rounded crystal cube with a "?" on every side. `mat` colours it (the real ones
## run through the rainbow; a Decoy Crate stays a touch too red).
func _item_box(mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core := MeshInstance3D.new()   # its white frame and "?" marks
	core.mesh = _box_mesh.get_meta("marks")
	core.material_override = _glow
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(core)
	return mi

func _make_box_mesh() -> ArrayMesh:
	var st := new_st()
	rbox(st, Transform3D.IDENTITY, Vector3.ONE * 1.5, Color(1, 1, 1, 1), 0.12)
	var mesh := st.commit()
	# a "?" from small blocks on each of the four upright sides (and a dot under it)
	var q := new_st()
	var strokes := [[-0.22, 0.38, 0.2, 0.14], [0.0, 0.5, 0.3, 0.14], [0.22, 0.36, 0.14, 0.3], [0.1, 0.14, 0.2, 0.14], [0.0, 0.0, 0.14, 0.24], [0.0, -0.4, 0.16, 0.16]]
	for face in 4:
		var b := Basis(Vector3.UP, face * PI / 2.0)
		for sq in strokes:
			box(q, Transform3D(b, b * Vector3(float(sq[0]), float(sq[1]) - 0.05, 0.79)), Vector3(float(sq[2]), float(sq[3]), 0.03), Color(0.6, 0.6, 0.6))   # x1.7 in the glow material: white, no flare
	# a frame along all twelve edges, so the box reads as a box from any side and in any light
	for axis in 3:
		for su in [-1.0, 1.0]:
			for sv in [-1.0, 1.0]:
				var mid := Vector3.ZERO
				mid[(axis + 1) % 3] = su * 0.72
				mid[(axis + 2) % 3] = sv * 0.72
				var long := Vector3.ONE * 0.2
				long[axis] = 1.64
				box(q, Transform3D(Basis.IDENTITY, mid), long, Color(0.56, 0.56, 0.6))
	mesh.set_meta("marks", q.commit())
	return mesh

func _edge(i: int, d: float, lift: float = 0.0) -> Vector3:
	var p := Tracks.at(track, i, d)
	p.y += lift
	return p

func _build_road() -> void:
	var n: int = track.n
	var half: float = track.half
	var limit: float = track.limit
	var edge: String = track.edge
	var floor_y: float = pal.floor
	var light: Array = []      # what the lamps of the tunnels do to the road (white = the sun does it)
	for i in n:
		light.append(Tunnels.road_light(self, i))
	var road := new_st()
	var lit := new_st()
	var glow := new_st()
	var gnd := new_st()    # shoulders and banks: their colour x the grain
	var pieces: Array = []    # a long lap is cut into pieces, so what is out of sight is not drawn
	var piece := n if n < LONG_LAP else 160
	for i in n:
		if i > 0 and i % piece == 0 and n - i > piece / 3:
			pieces.append([road, lit, glow, gnd])
			road = new_st()
			lit = new_st()
			glow = new_st()
			gnd = new_st()
		var v0 := float(i) * float(track.step) / 8.0
		var v1 := float(i + 1) * float(track.step) / 8.0
		var corners := [_edge(i, -half, 0.03), _edge(i, half, 0.03), _edge(i + 1, half, 0.03), _edge(i + 1, -half, 0.03)]
		var uvs := [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]
		for k in [0, 1, 2, 0, 2, 3]:
			road.set_color(light[i if k < 2 else (i + 1) % n])
			road.set_uv(uvs[k])
			road.set_normal(Vector3.UP)
			road.add_vertex(corners[k])
		var stripe := (i / 2) % 2 == 0
		var gp: Dictionary = _pal_at(i)
		var tun := Tracks.tunnel_at(track, i)
		if tun >= 0 and i < int(track.tunnels[tun].b):     # a tunnel brings its own walls (road_rage_tunnels.gd)
			if edge != "grass":        # the deck it stands on
				quad(lit, _edge(i, -half - 2.0, -0.05), _edge(i, half + 2.0, -0.05), _edge(i + 1, half + 2.0, -0.05), _edge(i + 1, -half - 2.0, -0.05), Color("15151c"), Vector3.UP)
			continue
		var lim0: float = track.lims[i]        # (the shoulder narrows towards a tunnel or a bridge)
		var lim1: float = track.lims[(i + 1) % n]
		var lifted := Tracks._on_lift(track, i)
		for s in [-1.0, 1.0]:
			var e0 := _edge(i, s * half)
			var e1 := _edge(i + 1, s * half)
			var gap: bool = extras.gaps.has(i * 2 + (1 if s > 0.0 else 0))    # a shortcut leaves here: no barrier
			if edge == "grass":
				var kerb := Color("e23b2e") if stripe else Color("f4f4f4")
				if _voodoo():
					kerb = Color("39ff14") if stripe else Color("140a1c")
				quad(lit, _edge(i, s * half, 0.05), _edge(i, s * (half + 1.2), 0.05), _edge(i + 1, s * (half + 1.2), 0.05), _edge(i + 1, s * half, 0.05), kerb, Vector3.UP)
				# the shoulder: a worn strip beside the kerb, then its own colour
				var worn: Color = (gp.shoulder as Color).lerp(pal.road, 0.35)
				quad(gnd, _edge(i, s * (half + 1.2)), _edge(i, s * minf(half + 2.6, lim0)), _edge(i + 1, s * minf(half + 2.6, lim1)), _edge(i + 1, s * (half + 1.2)), worn, Vector3.UP)
				if lifted:                 # a bridge: its parapets and what stands under it are in road_rage_rome.gd
					continue
				quad(gnd, _edge(i, s * minf(half + 2.6, lim0)), _edge(i, s * lim0), _edge(i + 1, s * lim1), _edge(i + 1, s * minf(half + 2.6, lim1)), gp.shoulder, Vector3.UP)
				# the barrier (red and white blocks with a pale cap, a dark foot), then the bank down to the land
				# (before the look pass: one flat strip, tyre-black and white by turns)
				var b0 := _edge(i, s * lim0)
				var b1 := _edge(i + 1, s * lim1)
				var c0 := _edge(i, s * (lim0 + 0.55))
				var c1 := _edge(i + 1, s * (lim1 + 0.55))
				var block := (Color("d8342a") if stripe else Color("f1f1f1")) if not _voodoo() else (Color("5a1a8a") if stripe else Color("15101c"))
				var inward := Vector3(-track.right[i].x * s, 0, -track.right[i].y * s)
				var up1 := Vector3(0, 1.0, 0)
				var up0 := Vector3(0, 0.22, 0)
				if not gap:
					quad(lit, b0, b1, b1 + up0, b0 + up0, Color("23232b"), inward)
					quad(lit, b0 + up0, b1 + up0, b1 + up1, b0 + up1, block, inward)
					quad(lit, b0 + up1, b1 + up1, c1 + up1, c0 + up1, block.lightened(0.25), Vector3.UP)
					quad(lit, c0, c1, c1 + up1, c0 + up1, block.darkened(0.3), -inward)
				var o0 := _edge(i, s * (limit + 34.0))
				var o1 := _edge(i + 1, s * (limit + 34.0))
				o0.y = floor_y
				o1.y = floor_y
				quad(gnd, b0 if gap else c0, o0, o1, b1 if gap else c1, gp.ground)      # (no barrier: the land starts right at the shoulder)
			elif edge == "wall":
				var w0 := _edge(i, s * (half + 0.3))
				var w1 := _edge(i + 1, s * (half + 0.3))
				var inward := Vector3(-track.right[i].x * s, 0, -track.right[i].y * s)
				var day: bool = track.theme == "newyork"   # concrete and a yellow rail, not neon
				if not gap:
					quad(lit, w0, w1, w1 + Vector3(0, 1.1, 0), w0 + Vector3(0, 1.1, 0), Color("9a9da6") if day else Color("2a2d44"), inward)
				var neon := (Color("ff3fa4") if s < 0.0 else Color("29d9ff")) if not _voodoo() else Color("39ff14")
				if day and not _voodoo():
					neon = Color("ffd23f")
				if not gap:
					quad(glow, w0 + Vector3(0, 1.1, 0), w1 + Vector3(0, 1.1, 0), w1 + Vector3(0, 1.35, 0), w0 + Vector3(0, 1.35, 0), neon)
				else:
					# a shortcut leaves here: the wall goes on right up to both sides of its ramp (in pieces of 25 cm)
					for k in 8:
						if extras.in_mouth(Tracks.at(track, i + (k + 0.5) / 8.0, s * (half + 0.3))):
							continue
						var p0 := Tracks.at(track, i + k / 8.0, s * (half + 0.3))
						var p1 := Tracks.at(track, i + (k + 1) / 8.0, s * (half + 0.3))
						quad(lit, p0, p1, p1 + Vector3(0, 1.1, 0), p0 + Vector3(0, 1.1, 0), Color("9a9da6") if day else Color("2a2d44"), inward)
						quad(glow, p0 + Vector3(0, 1.1, 0), p1 + Vector3(0, 1.1, 0), p1 + Vector3(0, 1.35, 0), p0 + Vector3(0, 1.35, 0), neon)
				if e0.y > 0.4 or e1.y > 0.4:   # the bridge: a skirt under the deck, a pillar now and then
					quad(lit, w0, w1, w1 - Vector3(0, 1.0, 0), w0 - Vector3(0, 1.0, 0), Color("23263a"))
					if i % 8 == 0 and e0.y > 2.5 and (day or absf(e0.y - 8.0) > 1.0) and _clear_of_cuts(Vector2(e0.x, e0.z), 6.5):
						cyl(lit, at(e0.x, floor_y, e0.z), 0.7, 0.7, e0.y - floor_y - 0.9, Color("30344e"), 6)
			else:
				var lip := Color("ff7a1a") if track.theme == "lava" else Color("ffffff")
				if _voodoo():
					lip = Color("39ff14")
				if not gap:
					quad(glow, _edge(i, s * (half - 0.45), 0.06), _edge(i, s * half, 0.06), _edge(i + 1, s * half, 0.06), _edge(i + 1, s * (half - 0.45), 0.06), lip)
				quad(lit, e0, e1, e1 - Vector3(0, 1.4, 0), e0 - Vector3(0, 1.4, 0), (pal.road as Color).darkened(0.5))
				if i % 10 == 0 and s > 0.0:    # what holds the road up
					var c := _edge(i, 0.0)
					if track.theme == "lava":
						cyl(lit, at(c.x, floor_y, c.z), 3.4, 2.2, c.y - floor_y - 1.3, Color("2a1c1a"), 6)
					elif track.theme == "tropical":   # a boardwalk on posts over the water
						for sx in [-1.0, 1.0]:
							var pp := _edge(i, sx * (half - 1.0))
							cyl(lit, at(pp.x, floor_y - 1.0, pp.z), 0.45, 0.45, pp.y - floor_y - 0.3, Color("7a5a36"), 6)
					else:
						ball(lit, Transform3D(Basis.from_scale(Vector3(1.0, 0.45, 1.0)), c - Vector3(0, 5.2, 0)), 7.5, Color("f4f9ff"), 8, 4)
	# start line: chequers across the road, and an arch
	# (2026-12-26: four rows, a chequered board over the road on both sides, the word for it: owner "show the finish line")
	var cells := 14
	for row in range(-1, 3):
		for c in cells:
			var d0 := lerpf(-half, half, float(c) / cells)
			var d1 := lerpf(-half, half, float(c + 1) / cells)
			var col := Color.WHITE if posmod(c + row, 2) == 0 else Color("15151a")
			quad(lit, _edge(row, d0, 0.06), _edge(row, d1, 0.06), _edge(row + 1, d1, 0.06), _edge(row + 1, d0, 0.06), col, Vector3.UP)
	var post_d := half + (1.6 if edge != "fall" else -0.4)
	var pl := _edge(0, -post_d)
	var pr := _edge(0, post_d)
	for p in [pl, pr]:
		cyl(lit, at(p.x, p.y, p.z), 0.35, 0.35, 7.7, Color("d9d9de"), 6)
	var mid := (pl + pr) / 2.0 + Vector3(0, 7.8, 0)      # (6.6 until 2026-12-27: where the road climbs, the chase camera went through the lamps)
	var across := Basis.looking_at(Vector3(track.dir[0].x, 0, track.dir[0].y), Vector3.UP)
	box(lit, Transform3D(across, mid), Vector3(post_d * 2.0 + 0.8, 1.3, 0.5), Color("e23b2e") if not _voodoo() else Color("5a1a8a"))
	box(glow, Transform3D(across, mid + Vector3(0, -0.75, 0)), Vector3(post_d * 2.0 + 0.8, 0.16, 0.56), _neon())
	_chequers(lit, across, mid + Vector3(0, 1.5, 0), post_d * 2.0 + 0.8, 1.7, 20 if half < 8.0 else 24, 2)
	for k in [-1.0, 1.0]:    # a flag on each post
		var fp := mid + across * Vector3(k * (post_d + 0.2), 1.6, 0)
		cyl(lit, at(fp.x, fp.y, fp.z), 0.09, 0.07, 3.6, Color("e9ecf2"), 6)
		_chequers(lit, across, fp + across * Vector3(-k * 1.35, 2.7, 0), 2.6, 1.7, 6, 4)
	_word(tr("FINISH"), Transform3D(across, mid + across * Vector3(0, 0.02, 0.27)), 1.5)
	# boost pads: chevrons pointing down the road
	var pads := new_st()
	for b in track.boosts:
		for j in 3:
			var i0 := int(b.i) + j
			var c0 := _edge(i0, float(b.d), 0.07)
			var tip := _edge(i0 + 1, float(b.d), 0.07)
			var l0 := _edge(i0, float(b.d) - 2.4, 0.07)
			var r0 := _edge(i0, float(b.d) + 2.4, 0.07)
			var lm := l0.lerp(_edge(i0 + 1, float(b.d) - 2.4, 0.07), 0.45)
			var rm := r0.lerp(_edge(i0 + 1, float(b.d) + 2.4, 0.07), 0.45)
			for v in [l0, c0.lerp(tip, 0.55), lm, l0, c0, c0.lerp(tip, 0.55), r0, rm, c0.lerp(tip, 0.55), r0, c0.lerp(tip, 0.55), c0]:
				pads.set_color(Color.WHITE)
				pads.set_normal(Vector3.UP)
				pads.add_vertex(v)
	for z in track.mud:
		var c := _edge(int(z.i), float(z.d), 0.05)
		cyl(lit, Transform3D(Basis.IDENTITY, c - Vector3(0, 0.02, 0)), float(z.r), float(z.r) * 0.9, 0.03, pal.mud, 12)
	var road_mat: Material = Fx.road_material(self)   # 2026-12-26: a shader; the painted picture below is for planks
	if road_mat == null:
		# the road's own look: grainy tarmac, darker where the wheels run, white edge lines and a dashed
		# middle (before the look pass: a 64 x 64 picture of flat tarmac)
		var tw := 128
		var th := 256
		var img := Image.create(tw, th, false, Image.FORMAT_RGB8)
		var base: Color = pal.road
		var rr := RandomNumberGenerator.new()
		rr.seed = 31
		for y in th:
			for x in tw:
				var u := float(x) / (tw - 1)
				var c := base.darkened(0.1 * rr.randf())
				if rr.randf() < 0.03:
					c = base.lightened(0.16)      # a pale stone in the tar
				if track.theme == "tropical":   # planks
					c = base.darkened(0.1 * float((y / 32 * 5 + x / 32) % 3) / 2.0 + (0.3 if y % 32 < 2 else 0.0) + 0.05 * rr.randf())
				else:
					# two worn lanes
					var lane := maxf(0.0, 1.0 - absf(absf(u - 0.5) - 0.2) / 0.11)
					c = c.darkened(0.12 * lane)
					var line: bool = u < 0.035 or u > 0.965 or (absf(u - 0.5) < 0.012 and y < th * 15 / 32)
					if line and u > 0.012 and u < 0.988:
						c = (Color("f2f2f2") if track.edge != "fall" else base.lightened(0.5)).darkened(0.08 * rr.randf())
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		var pic_mat := StandardMaterial3D.new()
		pic_mat.albedo_texture = ImageTexture.create_from_image(img)
		pic_mat.roughness = 0.85
		pic_mat.metallic_specular = 0.25    # a low sun glints off the tar
		pic_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		pic_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		road_mat = pic_mat
	pieces.append([road, lit, glow, gnd])
	for pc in pieces:
		_mesh(pc[0], road_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var walls := _mesh(pc[1], _lit)
		if quality < 2:   # drawing the whole lap's barriers into the shadow again is not worth it on a weak chip
			walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if edge != "grass":
			_mesh(pc[2], _glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			_mesh(pc[3], _ground).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if edge == "grass":      # (only the start arch shines on these)
		_mesh(glow, _glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not track.boosts.is_empty():
		_mesh(pads, _pad_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A chequered board in the air, `b` = which way it faces, seen from both sides.
func _chequers(st: SurfaceTool, b: Basis, mid: Vector3, wide: float, high: float, cols: int, rows: int) -> void:
	var cw := wide / cols
	var ch := high / rows
	for r in rows:
		for c in cols:
			box(st, Transform3D(b, mid + b * Vector3((c + 0.5) * cw - wide / 2.0, (r + 0.5) * ch - high / 2.0, 0)), Vector3(cw, ch, 0.14), Color.WHITE if (r + c) % 2 == 0 else Color("15151a"))

## A word on a board over the road, read by whoever drives towards it. `high` = metres.
func _word(text: String, xf: Transform3D, high: float, col: Color = Color.WHITE) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 120
	lbl.pixel_size = high / 120.0
	lbl.outline_size = 0
	lbl.modulate = col
	lbl.shaded = false
	lbl.double_sided = false
	lbl.transform = xf
	_root.add_child(lbl)

## The land (or what lies under a road in the air): one big plane; lava and the cloud sea drift.
func _build_floor() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400) if int(track.n) < LONG_LAP else Vector2(5200, 5200)
	mi.mesh = pm
	var ground_look := Fx.ground_material(self, pal.ground) if track.theme not in ["lava", "sky", "tropical"] else null
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = pal.ground
	_floor_mat.roughness = 1.0
	_floor_mat.albedo_texture = _grain          # the same grain as the banks, so the two meet unseen
	_floor_mat.uv1_triplanar = true
	_floor_mat.uv1_world_triplanar = true
	_floor_mat.uv1_scale = Vector3.ONE * 0.085
	_floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if track.theme in ["lava", "sky", "tropical"]:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		var hot: bool = track.theme == "lava"
		var sea: bool = track.theme == "tropical"
		for y in 64:
			for x in 64:
				var u := TAU * x / 64.0
				var v := TAU * y / 64.0
				var w := 0.5 + 0.25 * sin(u * 2.0 + sin(v * 3.0) * 1.5) + 0.25 * sin(v * 2.0 + sin(u) * 2.0)
				var c := Color("7a1206").lerp(Color("ffb02e"), w) if hot else Color("b9d9f7").lerp(Color.WHITE, w)
				if sea:
					c = Color("0f8fb5").lerp(Color("5fe0e6"), w * w)
				if _voodoo():
					c = Color("12061c").lerp(Color("39ff14") if hot else Color("5a2a8a"), w * (0.9 if hot else 0.6))
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		_floor_mat.albedo_color = Color.WHITE if quality == 0 or not hot else Color(1.5, 1.5, 1.5)   # lava glows
		_floor_mat.albedo_texture = ImageTexture.create_from_image(img)
		_floor_mat.uv1_triplanar = false
		_floor_mat.uv1_scale = Vector3(40, 40, 1) if int(track.n) < LONG_LAP else Vector3(86, 86, 1)
		_floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ground_look != null:
		_floor_mat = ground_look
	mi.material_override = _floor_mat
	mi.position.y = float(pal.floor) - (0.0 if track.edge != "fall" else 0.0)
	_root.add_child(mi)

# ---------- scenery ----------

## Is p at least `need` metres from the middle of every stretch of road (and of every shortcut)? The samples lie
## `step` metres apart, so from one that is D metres away the next (D - need) metres of road cannot be too close:
## they are skipped (a lap of 4 km looks at a few dozen samples instead of all).
func _clear_of_road(p: Vector2, need: float) -> bool:
	if not _clear_line(track.pos, float(track.step), p, need):
		return false
	for c in track.cuts:
		if not _clear_line(c.pos, float(c.step), p, clampf(need - float(track.limit), 0.5, 14.0 if track.edge == "wall" else 7.0) + float(c.half)):
			return false
		if int(c.c1) > int(c.c0) and not _clear_line(c.roof, float(c.step) * 3.0, p, float(c.half) + 12.0):
			return false       # the hill over its roof
	for q in reserved:
		if p.distance_squared_to(q[0]) < float(q[1]) * float(q[1]):
			return false
	for q in track.tunnels:
		if not _clear_line(q.line, float(track.step) * 3.0, p, float(track.limit) + (32.0 if track.edge == "grass" else 12.0)):
			return false       # ...and the ones over the tunnels
	return true

## Is p at least `need` metres from the middle of every shortcut?
func _clear_of_cuts(p: Vector2, need: float) -> bool:
	for c in track.cuts:
		if not _clear_line(c.pos, float(c.step), p, need):
			return false
	return true

static func _clear_line(line: PackedVector3Array, step: float, p: Vector2, need: float) -> bool:
	var i := 0
	while i < line.size():
		var d := Vector2(line[i].x, line[i].z).distance_to(p)
		if d < need:
			return false
		i += maxi(1, int((d - need) / (step * 1.05)))
	return true

func _scatter(mesh_lit, mesh_glow, every: int, chance: float, near: float, far: float, scale_lo: float, scale_hi: float, mode: String, rng: RandomNumberGenerator, stretch: bool = false, i0: int = 0, i1: int = -1) -> void:
	var xfs: Array = []
	var limit: float = track.limit
	if i1 < 0:      # the stretch being built (before 2026-12-27 a stretch of a tour strewed its things along the whole lap)
		i0 = int(_span[0])
		i1 = int(_span[1]) if int(_span[1]) >= 0 else int(track.n) - 1
	for i in range(i0, i1 + 1, every):
		if Tracks.tunnel_at(track, i) >= 0:
			continue
		var lifted := Tracks._on_lift(track, i)
		for s in [-1.0, 1.0]:
			if rng.randf() > chance:
				continue
			var off := limit + rng.randf_range(near, far)
			var p := Tracks.at(track, i, s * off)
			if not _clear_of_road(Vector2(p.x, p.z), limit + near - 0.5):
				continue
			var y: float = pal.floor
			if mode == "bank":
				y = lerpf(p.y, float(pal.floor), clampf((off - limit) / 34.0, 0.0, 1.0)) - 0.1 if not lifted else float(pal.floor)
			elif mode == "air":
				y = p.y + rng.randf_range(-14.0, 10.0)
			var sc := rng.randf_range(scale_lo, scale_hi)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * (rng.randf_range(0.6, 2.6) if stretch else 1.0), sc))
			xfs.append(Transform3D(b, Vector3(p.x, y, p.z)))
	_place(mesh_lit, mesh_glow, xfs, scatter_mat)

## One mesh (a lit part and / or a glowing part) at many places. The places come in the order of the
## lap, so they are cut into groups of neighbours: a group out of sight is not drawn at all.
## (Before the look pass: one MultiMesh for all of them, always drawn whole.)
## 2026-12-26: a heavy mesh (over THIN_FROM triangles) is cut into smaller groups and has a simpler
## version for further off (Fx.thin), and small things end where they are only a few dots tall.
const CHUNK := 40
const CHUNK_HEAVY := 10
const THIN_FROM := 90
## A mesh is a SurfaceTool or a finished ArrayMesh. `whole` = no simpler versions (flat window panes vanish in them).
var whole := false
var scatter_mat: Material = null      # what _scatter's things wear instead of the world's own material (mountains: road_rage_peaks.gd)
func _place(mesh_lit, mesh_glow, xfs: Array, mat: Material = null, plain: ArrayMesh = null, group: int = 1) -> void:
	if xfs.is_empty():
		return
	for pair in [[mesh_lit, _lit], [mesh_glow, _glow]]:
		if pair[0] == null:
			continue
		var mesh: ArrayMesh = pair[0] if pair[0] is ArrayMesh else (pair[0] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		var tris := mesh.surface_get_array_len(0) / 3
		var size := mesh.get_aabb().size
		var tall := maxf(size.y, maxf(size.x, size.z) * 0.6)
		# the mesh, a simpler one for the middle distance, a rough one for the far side of the track
		var big := maxf(size.x, maxf(size.y, size.z))
		var tiers: Array = [mesh]
		if plain != null and pair[1] == _lit:    # its own simple version (people, shops: thinning makes lumps of them)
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
			gone = clampf(tall * (40.0 if tris < 400 else 26.0), 110.0, 420.0)
		elif gone == 0.0 and tiers.size() > 1 and tall < 16.0 and quality < 2:      # houses, barns, trees: gone in the haze
			gone = tall * 30.0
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
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality == 2 and pair[1] == _lit and tier == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_root.add_child(mmi)

## A gate across the road at each of `samples`: the mesh's x runs across the road, its origin sits
## on the centre line (`sink` lowers it: a tower whose feet stand below a raised road).
func _gates(mesh_lit: SurfaceTool, mesh_glow: SurfaceTool, samples: Array, sink: float = 0.0) -> void:
	var xfs: Array = []
	for i in samples:
		var si := posmod(int(i), int(track.n))
		while Tracks.built_over(track, si, 9):      # not in a tunnel, not on a bridge
			si = posmod(si + 5, int(track.n))
		if si < 6 or si > int(track.n) - 6:
			continue   # the start arch stands there
		var d: Vector2 = track.dir[si]
		var p: Vector3 = track.pos[si]
		xfs.append(Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), p + Vector3(0, sink, 0)))
	_place(mesh_lit, mesh_glow, xfs)

## A gantry over the road with a name on it, read as you drive under (the Viral Lap's stretches).
func _sign(i: int, text: String) -> void:
	var si := posmod(i, int(track.n))
	var d: Vector2 = track.dir[si]
	var p: Vector3 = track.pos[si]
	var hw: float = float(track.limit) + 1.0
	var st := new_st()
	for sx in [-1.0, 1.0]:
		cyl(st, at(sx * hw, 0, 0), 0.35, 0.35, 9.6, Color("c9ced6"), 6)
	box(st, at(0, 8.2, 0), Vector3(hw * 2.0, 2.8, 0.4), Color("15151a"))
	var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), p)
	var mi := _mesh(st, _lit)
	mi.transform = xf
	var edge := new_st()
	box(edge, at(0, 9.7, 0), Vector3(hw * 2.0, 0.2, 0.46), _neon())
	box(edge, at(0, 6.7, 0), Vector3(hw * 2.0, 0.2, 0.46), _neon())
	_mesh(edge, _glow).transform = xf
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 220
	lbl.pixel_size = 0.013
	lbl.outline_size = 0
	lbl.modulate = Color.WHITE
	lbl.shaded = false
	lbl.double_sided = false
	# the text faces the karts coming up the road (+z of a looking_at basis looks back down it)
	lbl.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 8.2, 0.23))
	_root.add_child(lbl)

## One great sight per country first, so that everything else keeps clear of it (road_rage_sights.gd).
func _build_sights() -> void:
	if not track.stages.is_empty():
		for st_i in track.stages.size():
			_span = Themes.sector_range(st_i, int(track.n), track.stages.size())
			Sights.build(self, str(track.stages[st_i]))
		_span = [0, -1]
	else:
		Sights.build(self, str(track.theme))

func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + int(track.index)
	var dim := 0.45 if _voodoo() else 0.0
	if not track.stages.is_empty():
		for st_i in track.stages.size():
			var r: Array = Themes.sector_range(st_i, int(track.n), track.stages.size())
			_span = r
			if not Themes.build(self, str(track.stages[st_i]), rng, dim, r[0], r[1]):
				_own_scenery(str(track.stages[st_i]), rng, dim, r[0], r[1])
		_span = [0, -1]
		return
	if Themes.build(self, str(track.theme), rng, dim):
		return
	_own_scenery(str(track.theme), rng, dim)

## The first six themes (the rest are in road_rage_themes.gd), between samples i0 and i1.
func _own_scenery(theme: String, rng: RandomNumberGenerator, dim: float, i0: int = 0, i1: int = -1) -> void:
	match theme:
		"meadow":
			# near the road: trees, bushes, rocks and flowers from the model library; further off the
			# old ball-on-a-stick tree (few corners, and at that distance it reads the same)
			var tree := new_st()
			cyl(tree, at(0, 0, 0), 0.35, 0.25, 2.2, Color("7a5230").darkened(dim), 6)
			ball(tree, at(0, 3.4, 0), 1.9, Color("2f8f3a").darkened(dim), 7, 4)
			ball(tree, at(0.7, 4.3, 0.3), 1.2, Color("3fa648").darkened(dim), 6, 4)
			ball(tree, at(-0.8, 3.9, -0.5), 1.3, Color("378f3f").darkened(dim), 6, 4)
			var oak := new_st()
			var birch := new_st()
			if plant(oak, "CommonTree_3", 6.2, dim, Color("3f9f3f")) and plant(birch, "BirchTree_1", 6.8, dim, Color("58b04a")):
				_scatter(oak, null, 3, 0.7, 3.0, 26.0, 0.8, 1.5, "bank", rng, false, i0, i1)
				_scatter(birch, null, 5, 0.6, 3.0, 22.0, 0.8, 1.3, "bank", rng, false, i0, i1)
				_scatter(tree, null, 2, 0.6, 26.0, 62.0, 1.0, 2.2, "bank", rng, false, i0, i1)
			else:
				_scatter(tree, null, 2, 0.75, 3.0, 60.0, 0.9, 2.0, "bank", rng, false, i0, i1)
			var bush := new_st()
			if not plant(bush, "Bush_1", 1.5, dim, Color("58b04a")):
				ball(bush, Transform3D(Basis.from_scale(Vector3(1.3, 0.8, 1.3)), Vector3(0, 0.5, 0)), 1.0, Color("58b04a").darkened(dim), 6, 3)
			_scatter(bush, null, 2, 0.5, 1.5, 30.0, 0.7, 1.6, "bank", rng, false, i0, i1)
			var rock := new_st()
			if plant(rock, "Rock_Moss_1", 1.3, dim, Color("58b04a")):
				_scatter(rock, null, 5, 0.45, 1.2, 20.0, 0.6, 1.8, "bank", rng, false, i0, i1)
			var flowers := new_st()
			if plant(flowers, "Flowers", 0.7, dim, Color("58b04a")):
				plant(flowers, "Flowers", 0.6, dim, Color("58b04a"), 1.2, 0.8, 2.0)
				plant(flowers, "Grass", 0.6, dim, Color("6cc250"), -1.0, 0.5, 1.0)
				_scatter(flowers, null, 2, 0.55, 0.9, 9.0, 0.8, 1.5, "bank", rng, false, i0, i1)
			Farm.scenery(self, rng, dim, i0, i1)      # (until 2026-12-27: a striped box as a little grandstand)
		"snow":
			var pine := new_st()
			cyl(pine, at(0, 0, 0), 0.3, 0.25, 1.4, Color("6a4a30").darkened(dim), 6)
			for k in 3:
				cyl(pine, at(0, 1.1 + k * 1.3, 0), 1.9 - k * 0.45, 0.0, 2.0, Color("2a6a4a").lerp(Color.WHITE, 0.15 + 0.2 * k).darkened(dim), 7)
			var fir := new_st()
			var own_firs: bool = Plants.firs(self, rng, dim, Color("2f6e58"), 0.75, i0, i1)      # (2026-12-28: Throttle's firs)
			if plant(fir, "PineTree_Snow_2", 7.5, dim, Color("2f7a55")):
				if not own_firs:
					_scatter(fir, null, 3, 0.75, 3.0, 26.0, 0.8, 1.5, "bank", rng, false, i0, i1)
					_scatter(pine, null, 2, 0.6, 26.0, 62.0, 1.0, 2.2, "bank", rng, false, i0, i1)
				var srock := new_st()
				plant(srock, "Rock_Snow_1", 1.6, dim)
				_scatter(srock, null, 4, 0.5, 1.5, 24.0, 0.6, 2.0, "bank", rng, false, i0, i1)
				var sbush := new_st()
				plant(sbush, "Bush_Snow_1", 1.3, dim, Color("2f7a55"))
				_scatter(sbush, null, 3, 0.45, 1.5, 18.0, 0.7, 1.5, "bank", rng, false, i0, i1)
			elif not own_firs:
				_scatter(pine, null, 2, 0.75, 3.0, 60.0, 0.9, 2.0, "bank", rng, false, i0, i1)
			var snowman := new_st()
			ball(snowman, at(0, 0.8, 0), 0.9, Color("f4f8ff").darkened(dim), 7, 4)
			ball(snowman, at(0, 2.0, 0), 0.65, Color("f4f8ff").darkened(dim), 7, 4)
			ball(snowman, at(0, 2.9, 0), 0.45, Color("f4f8ff").darkened(dim), 7, 4)
			cyl(snowman, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 2.9, 0.4)), 0.1, 0.0, 0.5, Color("ff8a2a"), 5)
			_scatter(snowman, null, 6, 0.4, 2.0, 6.0, 0.9, 1.3, "bank", rng, false, i0, i1)
			# shards of ice near the road, whole mountains behind (until 2026-12-27: cones)
			Peaks.strew(self, "ice", 7.0, 9.0, 11, 0.6, 16.0, 60.0, 0.7, 1.5, dim, rng, 2, 11)
			Peaks.strew(self, "polar", 58.0, 62.0, 19, 0.8, 34.0, 150.0, 0.75, 1.5, dim, rng, 3)
		"city":
			# blocks of buildings on a street grid, windows and shop fronts worked out per pixel (road_rage_neon.gd).
			# (until 2026-12-28: one dark 10 m box with four glowing bars, strewn at random and stretched)
			Neon.scenery(self, rng, i0, i1)
			var lamp := new_st()
			var bulb := new_st()
			cyl(lamp, at(0, 0, 0), 0.15, 0.12, 6.0, Color("3a3d55"), 5)
			ball(bulb, at(0, 6.2, 0), 0.5, Color("fff2b0") if not _voodoo() else Color("39ff14"), 6, 3)
			_scatter(lamp, bulb, 7, 1.0, 1.6, 1.7, 1.0, 1.0, "bank", rng, false, i0, i1)
		"lava":
			for k in 3:      # stands of basalt columns, and crags of ash behind (until 2026-12-27: cones)
				var stand := Peaks.basalt(self, k, dim)
				_scatter(stand[0], stand[1], 10 + k, 0.55, 8.0, 60.0, 0.6, 1.5, "floor", rng, false, i0, i1)
			Peaks.strew(self, "ash", 34.0, 46.0, 15, 0.7, 14.0, 110.0, 0.7, 1.5, dim, rng, 3)
			var gem := new_st()
			cyl(gem, at(0, 0, 0), 0.0001, 1.0, 1.6, Color("ff9a2e") if not _voodoo() else Color("39ff14"), 4)
			cyl(gem, at(0, 1.6, 0), 1.0, 0.0, 2.2, Color("ffd23f") if not _voodoo() else Color("b8ff6b"), 4)
			_scatter(null, gem, 4, 0.5, 5.0, 40.0, 0.8, 2.4, "floor", rng, false, i0, i1)
		"sky":
			var cloud := new_st()
			ball(cloud, at(0, 0, 0), 3.0, Color("ffffff").darkened(dim), 7, 4)
			ball(cloud, at(3.2, -0.4, 0.6), 2.2, Color("f2f8ff").darkened(dim), 7, 4)
			ball(cloud, at(-3.0, -0.5, -0.4), 2.4, Color("f2f8ff").darkened(dim), 7, 4)
			_scatter(cloud, null, 2, 0.6, 8.0, 110.0, 0.8, 3.0, "air", rng, false, i0, i1)
			var isle := new_st()
			ball(isle, Transform3D(Basis.from_scale(Vector3(1.0, 0.3, 1.0)), Vector3.ZERO), 6.0, Color("5fc45a").darkened(dim), 8, 4)
			cyl(isle, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.4, 0)), 5.6, 0.0, 8.0, Color("8a6a4a").darkened(dim), 7)
			if not plant(isle, "CommonTree_3", 6.5, dim, Color("3f9f3f"), 1.5, 0.0):
				cyl(isle, at(1.5, 1.0, 0), 0.3, 0.25, 2.0, Color("7a5230").darkened(dim), 5)
				ball(isle, at(1.5, 4.0, 0), 1.6, Color("2f8f3a").darkened(dim), 6, 4)
			_scatter(isle, null, 8, 0.7, 14.0, 80.0, 0.8, 1.8, "air", rng, false, i0, i1)
			var balloon := new_st()
			ball(balloon, Transform3D(Basis.from_scale(Vector3(1.0, 1.2, 1.0)), Vector3(0, 5, 0)), 3.0, Color("ff5a5a").darkened(dim), 8, 5)
			cyl(balloon, at(0, 0.6, 0), 0.7, 0.8, 1.0, Color("8a6a4a").darkened(dim), 5)
			_scatter(balloon, null, 12, 0.7, 10.0, 60.0, 0.8, 1.4, "air", rng, false, i0, i1)

# ---------- looks ----------

## Time Trial: karts of light that drive an old run again (road_rage_ghosts.gd). Their ids start at GHOST.
const GHOST := 100
const GHOST_COLORS := {"mine": Color("6be3ff"), "world": Color("ffd23f"), "dev": Color("ff6bd0")}
var ghosts: Array = []           # {"k" (an engine Kart), "view" (KartView), "raw", "kind"}
var ghost_looks: Array = []

func add_ghosts(runs: Array) -> void:
	for g in ghosts:
		if is_instance_valid(g.view):
			g.view.queue_free()
	ghosts.clear()
	ghost_looks.clear()
	for i in runs.size():
		ghost_looks.append({"car": "kart", "col": GHOST_COLORS[runs[i].kind]})
		var k = Eng.Kart.new()
		k.id = GHOST + i
		k.top = 33.0
		var kv := KartView.new()
		kv.ghost = true
		kv.setup(self, k.id)
		_root.add_child(kv)
		ghosts.append({"k": k, "view": kv, "raw": runs[i].raw, "kind": runs[i].kind})

func _ghosts(dt: float) -> void:
	for g in ghosts:
		var going := Ghosts.pose(g.k, g.raw, engine.t, track)
		g.view.sync(g.k, dt)
		# a ghost right on top of you would hide the road: it thins out as you come near
		var near := 99.0
		if not cams.is_empty():
			near = engine.kart(int(cams[0].kart)).pos.distance_to(g.k.pos)
		g.view.visible = going and engine.t > -0.5
		g.view.ghost_mat.set_shader_parameter("strength", clampf(near / 9.0, 0.25, 1.0))

func look_of(id: int) -> Dictionary:
	if looks.has(id):
		return looks[id]
	if id >= GHOST:
		return ghost_looks[id - GHOST] if id - GHOST < ghost_looks.size() else {"car": "kart", "col": Color.WHITE}
	return {"car": "kart", "col": Cars.paint(id)}

## A kart changes its look mid-race (online: another phone's choice arrives).
func set_look(id: int, car: String, col: Color, more: Dictionary = {}) -> void:
	looks[id] = {"car": car, "col": col}
	looks[id].merge(more)
	if id < karts.size() and is_instance_valid(karts[id]):
		karts[id].build()

## The Garage: this world shows one vehicle on a turntable instead of a race. Call turn(dt) each frame.
func preview(car: String, col: Color, more: Dictionary = {}) -> void:
	looks[0] = {"car": car, "col": col}
	looks[0].merge(more)
	if _preview != null:
		_preview.build()
		return
	engine = null
	_root = Node3D.new()
	add_child(_root)
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	sky.sky_top_color = Color("0a0d1f")
	sky.sky_horizon_color = Color("2a1a3a")
	sky.ground_horizon_color = Color("2a1a3a")
	sky.ground_bottom_color = Color("0a0d1f")
	_env.fog_enabled = false
	_env.ambient_light_color = Color.WHITE
	_env.ambient_light_energy = 0.42
	_sun.light_color = Color.WHITE
	_sun.light_energy = 1.0
	# the showroom: a round stage with a lit rim and rings on its floor, a curved wall of panels
	# behind it, two coloured lamps (before the look pass: a bare dark disc)
	_env.glow_hdr_threshold = 1.0
	_sun.rotation_degrees = Vector3(-48, 150, 0)
	_sun.directional_shadow_max_distance = 30.0
	var st := new_st()
	cyl(st, at(0, -0.3, 0), 3.3, 3.3, 0.3, Color("20243a"), 36)
	for k in 3:
		cyl(st, at(0, -0.3, 0), 3.05 - k * 0.95, 3.05 - k * 0.95, 0.302 + k * 0.002, Color("2a2f4a") if k % 2 == 0 else Color("1a1d30"), 36)
	cyl(st, at(0, -3.0, 0), 4.6, 3.6, 2.7, Color("11131f"), 36)
	for k in 9:   # the wall
		var b := Basis(Vector3.UP, PI + (k - 4) * 0.36)
		box(st, Transform3D(b, b * Vector3(0, 2.2, -8.5)), Vector3(2.9, 9.0, 0.3), Color("191c2e") if k % 2 == 0 else Color("14172a"))
	_mesh(st, _lit)
	var rim := new_st()
	# ring(rim, at(0, -0.02, 0), 3.32, 0.06, _neon(), 40, 5)   (glared yellow over half the screen once the stage filled it)
	ring(rim, at(0, -0.02, 0), 3.32, 0.03, Color("16879f") if not _voodoo() else Color("2a8a12"), 48, 5)
	ring(rim, at(0, 0.004, 0), 2.45, 0.014, Color("12566a") if not _voodoo() else Color("1c5a10"), 48, 4)
	for k in 9:
		var b := Basis(Vector3.UP, PI + (k - 4) * 0.36)
		box(rim, Transform3D(b, b * Vector3(1.48, 2.2, -8.4)), Vector3(0.07, 9.0, 0.07), Color("9c2a20") if not _voodoo() else Color("5a1a8a"))
	_mesh(rim, _glow)
	for side in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side * 5.0, 3.0, -1.5)
		lamp.omni_range = 12.0
		lamp.light_energy = 1.6
		lamp.light_color = (Color("ff7a4a") if side < 0.0 else Color("5aa8ff")) if not _voodoo() else (Color("39ff14") if side < 0.0 else Color("b48cff"))
		add_child(lamp)
	_preview = KartView.new()
	_preview.setup(self, 0)
	_root.add_child(_preview)
	var cam := Camera3D.new()
	cam.fov = 36.0
	add_child(cam)
	# cam.look_at_from_position(Vector3(0, 2.6, -8.6), Vector3(0, 1.0, 0), Vector3.UP)   (kart too small)
	cam.look_at_from_position(Vector3(0, 2.3, -6.9), Vector3(0, 0.85, 0), Vector3.UP)
	cam.make_current()

func turn(dt: float) -> void:
	clock += dt
	if _preview != null:
		_preview.turn(dt)

# ---------- cameras ----------

## A chase camera on a kart. `parent`: the SubViewport that shows it (null = this world's own).
func add_camera(kart_id: int, parent: Node = null) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 68.0
	cam.far = 900.0 if int(track.n) < LONG_LAP else 1500.0
	(parent if parent != null else self).add_child(cam)
	var k = engine.kart(kart_id)
	cams.append({"cam": cam, "kart": kart_id, "yaw": k.a, "fov": 68.0, "orbit": 0.0})
	_place_camera(cams[-1], 1.0, true)
	return cam

## Straight behind the karts (a race taken up again: no flight across the map).
func snap_cameras() -> void:
	for c in cams:
		_place_camera(c, 1.0, true)

func _place_camera(c: Dictionary, dt: float, snap: bool = false) -> void:
	var who := int(c.kart)
	if engine.kart(who).out and not engine.results().is_empty():    # Knockout: out, so watch the leader
		who = int(engine.results()[0])
	var k = engine.kart(who)
	var kv: Node3D = karts[who]
	var cam: Camera3D = c.cam
	var kp := Vector3(k.pos.x, k.y, k.pos.y)
	if k.finished or engine.t < -3.0:
		# a slow circle round the kart: before the lights, and after the flag
		c.orbit = float(c.orbit) + dt * 0.5
		var ang: float = k.a + PI + sin(float(c.orbit)) * 1.2 if engine.t < 0.0 else k.a + float(c.orbit)
		var want := kp + Vector3(cos(ang) * 7.5, 3.0, sin(ang) * 7.5)
		cam.position = want if snap else cam.position.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
		cam.look_at(kp + Vector3(0, 0.9, 0))
		return
	c.yaw = lerp_angle(float(c.yaw), k.a - 0.18 * k.drift, clampf(dt * 5.5, 0.0, 1.0)) if not snap else k.a
	var fwd := Vector3(cos(float(c.yaw)), 0, sin(float(c.yaw)))
	var want := kp - fwd * 7.2 + Vector3(0, 3.3, 0)
	if k.fall_t > 0.0:
		want = cam.position
	cam.position = want if snap else cam.position.lerp(want, clampf(dt * 9.0, 0.0, 1.0))
	cam.look_at(Vector3(kv.position.x, maxf(kv.position.y, k.y - 6.0), kv.position.z) + fwd * 5.0 + Vector3(0, 1.0, 0))
	var fast: float = 1.0 if (k.boost_t > 0.0 or k.rage_t > 0.0) else 0.0
	c.fov = lerpf(float(c.fov), 66.0 + 8.0 * clampf(k.f / k.top, 0.0, 1.0) + 12.0 * fast, clampf(dt * 4.0, 0.0, 1.0))
	cam.fov = c.fov

# ---------- every frame ----------

func update(dt: float) -> void:
	if engine == null or track.is_empty():
		return
	clock += dt
	for kv in karts:
		kv.sync(engine.kart(kv.id), dt)
	if not ghosts.is_empty():
		_ghosts(dt)
	for i in box_nodes.size():
		var mi: MeshInstance3D = box_nodes[i]
		mi.visible = float(engine.boxes[i].t) <= 0.0
		# mi.rotation = Vector3(clock * 1.3, clock * 1.9, 0)   (it tumbled; now it turns and bobs, so the "?" reads)
		mi.rotation = Vector3(0.18 * sin(clock * 2.0 + i), clock * 1.7 + i, 0.18 * cos(clock * 1.6 + i))
		mi.position.y = float((engine.boxes[i].pos as Vector3).y) + 1.3 + 0.16 * sin(clock * 2.6 + i * 0.7)
	# _box_mat.albedo_color = Color.from_hsv(fmod(clock * 0.25, 1.0), 0.65, 1.0, 0.78)
	_box_mat.albedo_color = Color.from_hsv(fmod(clock * 0.12, 1.0), 0.78, 0.95)
	_box_mat.emission = _box_mat.albedo_color
	_pad_mat.albedo_color = _neon().lerp(Color("ff5a1a") if not _voodoo() else Color("b48cff"), 0.5 + 0.5 * sin(clock * 9.0))
	if _floor_mat is StandardMaterial3D and _floor_mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		_floor_mat.uv1_offset = Vector3(clock * 0.02, clock * 0.013, 0)
	if not _sectors.is_empty() and not cams.is_empty():
		# the Viral Lap: the sky follows the stretch the first camera's kart is in
		var want: Dictionary = _sectors[Themes.sector_of(int(engine.kart(int(cams[0].kart)).idx) + 4, int(track.n), _sectors.size())]
		var u := clampf(dt * 2.2, 0.0, 1.0)
		for key in ["sky", "hz", "fog", "sun", "ground"]:
			_now[key] = (_now[key] as Color).lerp(want[key], u)
		for key in ["sun_e", "fog_d"]:
			_now[key] = lerpf(float(_now[key]), float(want[key]), u)
		_apply_sky(_now)
	var seen := {}
	for o in engine.objs:
		seen[o.id] = true
		var node: Node3D = obj_nodes.get(o.id)
		if node == null:
			node = _make_obj(int(o.kind))
			_root.add_child(node)
			obj_nodes[o.id] = node
		var p: Vector2 = o.pos
		match int(o.kind):
			Eng.SEEKER:
				var np := Vector3(p.x, float(o.y) + 1.0, p.y)
				if np.distance_squared_to(node.position) > 0.0004 and float(o.t) > 0.03:
					node.look_at_from_position(np, np + (np - node.position), Vector3.UP)
				else:
					node.position = np
			Eng.BOUNCER:
				node.position = Vector3(p.x, float(o.y) + 0.8 + absf(sin(float(o.t) * 9.0)) * 0.5, p.y)
				node.rotation.y = clock * 12.0
			Eng.SKYFALL:
				node.position = Vector3(p.x, float(o.y) + 0.15, p.y)
				var u := clampf(float(o.t) / 2.4, 0.0, 1.0)
				node.get_child(0).scale = Vector3.ONE * (1.0 + 0.15 * sin(clock * 14.0))
				node.get_child(1).position.y = lerpf(46.0, 0.5, u * u)
			Eng.DECOY:
				node.position = Vector3(p.x, float(o.y) + 1.3, p.y)
				node.rotation = Vector3(clock * 1.3, clock * 1.9, 0)
			_:
				node.position = Vector3(p.x, float(o.y) + 0.06, p.y)
		# what is about to run out shrinks away over its last moments (it used to blink out)
		var left := (90.0 if int(o.kind) in [Eng.OIL, Eng.DECOY] else 7.0) - float(o.t)
		if int(o.kind) != Eng.SKYFALL:
			var span := 3.0 if int(o.kind) in [Eng.OIL, Eng.DECOY] else 0.7
			node.scale = Vector3.ONE * clampf(left / span, 0.05, 1.0)
	for id in obj_nodes.keys():
		if not seen.has(id):
			obj_nodes[id].queue_free()
			obj_nodes.erase(id)
	if extras != null:
		extras.update(dt)
	for c in cams:
		_place_camera(c, dt)
	if _air != null and is_instance_valid(_air) and not cams.is_empty():
		var cam: Camera3D = cams[0].cam
		_air.position = cam.position - cam.basis.z * 20.0 + Vector3(0, 1.5, 0)
	for i in start_lamps.size():
		# red one by one with 3, 2, 1; all green from GO until the field has gone
		var c := Color(0.16, 0.05, 0.05)
		if engine.t >= 0.0 and engine.t < 6.0:
			c = Color(0.25, 1.5, 0.4)
		elif engine.t < 0.0 and engine.t >= -3.0 + i:
			c = Color(1.7, 0.22, 0.16)
		start_lamps[i].albedo_color = c

func _make_obj(kind: int) -> Node3D:
	var node := Node3D.new()
	match kind:
		Eng.SEEKER:
			# a red rocket: white nose, a band, four swept fins, a nozzle and a two-colour flame
			var st := new_st()
			var nose := Basis(Vector3.RIGHT, -PI / 2.0)   # +Y -> -Z (forward)
			cyl(st, Transform3D(nose, Vector3(0, 0, 0.7)), 0.34, 0.34, 1.1, Color("e23b2e"), 12)
			cyl(st, Transform3D(nose, Vector3(0, 0, -0.4)), 0.34, 0.2, 0.4, Color("f4f4f4"), 12)
			ball(st, Transform3D(Basis.from_scale(Vector3(1, 1, 1.5)), Vector3(0, 0, -0.8)), 0.2, Color("f4f4f4"), 10, 5)
			cyl(st, Transform3D(nose, Vector3(0, 0, 0.05)), 0.355, 0.355, 0.16, Color("ffd23f"), 12)
			cyl(st, Transform3D(nose, Vector3(0, 0, 0.9)), 0.2, 0.28, 0.2, Color("2b2b33"), 10)
			for k in 4:
				var b := Basis(Vector3.BACK, k * PI / 2.0 + PI / 4.0)
				box(st, Transform3D(b * Basis(Vector3.RIGHT, 0.35), b * Vector3(0, 0.5, 0.5)), Vector3(0.06, 0.55, 0.5), Color("f4f4f4"))
			_mesh(st, _car, node)
			var fl := new_st()
			cyl(fl, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.9)), 0.26, 0.0, 1.6, Color("ff8a1a"), 8)
			cyl(fl, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.88)), 0.14, 0.0, 1.0, Color("fff3b0"), 8)
			_mesh(fl, _glow, node).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Eng.BOUNCER:
			# a spiked ball: orange shell, a dark belt with studs, a spike up and down
			var st := new_st()
			ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.62, 1)), Vector3.ZERO), 0.95, Color("ff7a1a"), 12, 6)
			cyl(st, at(0, -0.13, 0), 1.0, 1.0, 0.26, Color("1d1d24"), 14)
			for k in 8:
				var b := Basis(Vector3.UP, k * TAU / 8.0)
				cyl(st, Transform3D(b * Basis(Vector3.FORWARD, PI / 2.0), b * Vector3(0.95, 0, 0)), 0.13, 0.0, 0.4, Color("c9ced6"), 6)
			ball(st, at(0, 0.5, 0), 0.22, Color("ffd23f"), 8, 4)
			_mesh(st, _car, node)
		Eng.OIL:
			# a slick: a black pool with a lobe, and a pale sheen on it
			var st := new_st()
			cyl(st, at(0, 0, 0), 1.7, 1.5, 0.03, Color("0c0c12"), 16)
			cyl(st, at(0.9, 0.0, 0.6), 1.0, 0.85, 0.03, Color("0c0c12"), 12)
			cyl(st, at(-0.8, 0.0, -0.7), 0.7, 0.6, 0.03, Color("0c0c12"), 10)
			cyl(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.45)), Vector3(-0.3, 0.012, -0.3)), 0.8, 0.7, 0.03, Color("3a3a5a"), 12)
			cyl(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.4)), Vector3(0.7, 0.012, 0.5)), 0.4, 0.3, 0.03, Color("5a4a7a"), 10)
			var oil := _mesh(st, _car, node)
			oil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Eng.DECOY:
			var m := StandardMaterial3D.new()   # a touch too red, and it never changes colour: look twice
			m.vertex_color_use_as_albedo = true
			m.albedo_color = Color(0.9, 0.12, 0.2)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 0.35
			node.add_child(_item_box(m))
		Eng.SKYFALL:
			# the target ring on the road, and the bomb coming down: dark shell, red nose, tail fins
			var ring_node := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = Eng.SKY_R - 0.45
			tm.outer_radius = Eng.SKY_R
			tm.rings = 32
			tm.ring_segments = 4
			ring_node.mesh = tm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color("ff2a2a") if quality == 0 else Color(1.8, 0.3, 0.3)
			ring_node.material_override = m
			ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(ring_node)
			var st := new_st()
			ball(st, Transform3D(Basis.from_scale(Vector3(1, 1.5, 1)), Vector3.ZERO), 1.2, Color("2a2d44"), 12, 7)
			ball(st, Transform3D(Basis.from_scale(Vector3(1, 1.0, 1)), Vector3(0, -1.2, 0)), 0.75, Color("e23b2e"), 10, 5)
			cyl(st, at(0, 1.5, 0), 0.5, 0.9, 1.0, Color("3a3d55"), 10)
			for k in 4:
				var b := Basis(Vector3.UP, k * PI / 2.0)
				box(st, Transform3D(b, b * Vector3(0.9, 2.0, 0)), Vector3(1.0, 1.1, 0.08), Color("e23b2e"))
			cyl(st, at(0, 0.2, 0), 1.23, 1.23, 0.3, Color("ffd23f"), 14)
			_mesh(st, _car, node)
	return node

## A flash where something went off.
func blast(p: Vector2, y: float, radius: float = Eng.SKY_R, col: Color = Color("ffb02e")) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	mi.material_override = m
	mi.position = Vector3(p.x, y + 0.5, p.y)
	mi.scale = Vector3.ONE * 0.5
	_root.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(mi.queue_free)

## A wheel of radius 1 (scaled per vehicle), its axle along x, the outside towards +x: a tyre with
## rounded shoulders and a few tread blocks, a pale rim, five spokes and a cap, so its turning
## shows. (Before the look pass: a black tube with a cross on it.)
func _make_wheel() -> ArrayMesh:
	var st := new_st()
	var tyre := Color("1b1b22")
	var rim := Color("d5dae2")
	# the profile, turned round the axle: [x, radius, colour]
	var prof := [[-0.2, 0.0, tyre], [-0.2, 0.7, tyre], [-0.17, 0.92, tyre], [-0.1, 1.0, tyre], [0.1, 1.0, tyre], [0.17, 0.92, tyre],
		[0.2, 0.72, tyre], [0.19, 0.66, rim], [0.12, 0.6, rim], [0.1, 0.56, Color("8a8f99")], [0.1, 0.0, Color("8a8f99")]]
	var seg := 18
	for i in prof.size() - 1:
		var p0: Array = prof[i]
		var p1: Array = prof[i + 1]
		var slope := Vector2(float(p0[1]) - float(p1[1]), float(p1[0]) - float(p0[0])).normalized()   # the outward normal: (along x, along the radius)
		for sg in seg:
			var a0 := TAU * sg / seg
			var a1 := TAU * (sg + 1) / seg
			var q: Array = []
			var nn: Array = []
			var cc: Array = []
			for c in [[p0, a0], [p0, a1], [p1, a1], [p1, a0]]:
				var pp: Array = c[0]
				var a: float = c[1]
				q.append(Vector3(float(pp[0]), cos(a) * float(pp[1]), sin(a) * float(pp[1])))
				nn.append(Vector3(slope.x, cos(a) * slope.y, sin(a) * slope.y))
				cc.append(pp[2])
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(cc[k])
				st.set_normal(nn[k])
				st.add_vertex(q[k])
	for k in 5:   # spokes, and the tread: blocks across the tyre
		var b := Basis(Vector3.RIGHT, k * TAU / 5.0)
		box(st, Transform3D(b, b * Vector3(0.13, 0.3, 0)), Vector3(0.08, 0.56, 0.17), rim)
	for k in 12:
		var b := Basis(Vector3.RIGHT, k * TAU / 12.0)
		box(st, Transform3D(b, b * Vector3(0, 0.995, 0)), Vector3(0.3, 0.05, 0.12), Color("2a2a33"))
	ball(st, Transform3D(Basis.from_scale(Vector3(0.5, 1, 1)), Vector3(0.14, 0, 0)), 0.17, Color("e23b2e"), 8, 4)
	return st.commit()

## One kart: a merged body, four wheels, flames, drift sparks, a shield bubble, a soft shadow.
class KartView extends Node3D:
	var id := 0
	var ghost_mat: ShaderMaterial = null
	var trail: CPUParticles3D = null    # what it leaves behind (road_rage_unlocks.gd TRAILS)
	var trail_kind := "none"
	var ghost := false        # Time Trial: see-through, no dust, no sound
	var world
	var tilt: Node3D
	var wheels: Array = []
	var flames: Array = []
	var sparks: Array = []
	var bubble: MeshInstance3D
	var aura: MeshInstance3D
	var beam: MeshInstance3D = null
	var brake_glow: MeshInstance3D = null
	var bubble_in := 0.0      # the bubble blows up when it comes, 0..1
	var rage_in := 0.0        # the same for RAGE; both sink back when they wear off
	var scrape := 0.0         # seconds of sparks left after rubbing a barrier
	var shadow: MeshInstance3D
	var spark_mat: StandardMaterial3D
	var spin := 0.0
	var body: Node3D = null
	var hover := false
	var dust: CPUParticles3D
	var smoke: CPUParticles3D
	var dirt: CPUParticles3D
	var dirt_mat: StandardMaterial3D
	var skid_from := Vector2.ZERO   # where the last skid strip ended
	var skidding := false
	var shadow_size := Vector2(2.2, 3.0)

	func setup(p_world, p_id: int) -> void:
		world = p_world
		id = p_id
		tilt = Node3D.new()
		add_child(tilt)
		build()
		spark_mat = StandardMaterial3D.new()
		spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for sx in [-1.0, 1.0]:
			var p := CPUParticles3D.new()
			p.amount = 14
			p.lifetime = 0.3
			p.emitting = false
			p.local_coords = false
			p.direction = Vector3(0, 1, 0.6)
			p.spread = 35.0
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 6.0
			p.gravity = Vector3(0, -14, 0)
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE * 0.12
			p.mesh = bm
			p.material_override = spark_mat
			p.position = Vector3(sx * 0.9, 0.1, 1.0)
			tilt.add_child(p)
			sparks.append(p)
		# what the rear wheels throw up: dust beside the road, tyre smoke in a slide, clods in the mud
		dust = _puffs(18, 0.8, 0.8, 2.4, 1.6)
		smoke = _puffs(16, 0.65, 0.6, 1.8, 0.9)
		dirt = CPUParticles3D.new()
		dirt.amount = 14
		dirt.lifetime = 0.5
		dirt.emitting = false
		dirt.local_coords = false
		dirt.direction = Vector3(0, 1, 0.9)
		dirt.spread = 28.0
		dirt.initial_velocity_min = 4.0
		dirt.initial_velocity_max = 8.0
		dirt.gravity = Vector3(0, -18, 0)
		dirt.mesh = world._clod_mesh
		dirt_mat = StandardMaterial3D.new()
		dirt_mat.roughness = 1.0
		dirt.material_override = dirt_mat
		dirt.position = Vector3(0, 0.15, 1.2)
		tilt.add_child(dirt)
		bubble = _sphere(1.9, Fx.bubble_material(false))
		aura = _sphere(2.1, Fx.bubble_material(true))
		if world.is_night() and world.track.theme != "viral":     # headlamps: a warm pool on the road in front
			beam = _pool(Vector2(4.4, 8.5), Color(1.0, 0.88, 0.6, 0.26), -4.6)
		brake_glow = _pool(Vector2(2.6, 2.4), Color(1.0, 0.12, 0.08, 0.7), 2.1)
		shadow = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = shadow_size * 1.35
		shadow.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# sm.albedo_color = Color(0, 0, 0, 0.35)   (a hard-edged dark rectangle)
		# a soft dark spot: all of the shadow on the web, the dark under the floor where the sun casts real ones
		sm.albedo_texture = world._blob
		sm.albedo_color = Color(0, 0, 0, 0.75 if world.quality == 0 else 0.5)
		shadow.material_override = sm
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.position.y = 0.09
		add_child(shadow)

	## Light lying on the road: a soft spot `z` metres behind (+) or in front (-) of the kart.
	func _pool(size: Vector2, col: Color, z: float) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = size
		mi.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = world._blob
		m.albedo_color = col
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, 0.11, z)
		add_child(mi)
		return mi

	## A cloud of soft puffs behind the rear axle that grow and fade (dust, smoke).
	func _puffs(amount: int, life: float, size0: float, size1: float, rise: float) -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.amount = amount
		p.lifetime = life
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3(0, 0.5, 1)
		p.spread = 30.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, rise, 0)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.8, 0.05, 0.2)
		p.scale_amount_min = size0
		p.scale_amount_max = size0 * 1.5
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.5))
		grow.add_point(Vector2(1, size1 / size0))
		p.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.75))
		fade.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = fade
		p.mesh = world._puff_mesh
		p.material_override = world._puff_mat
		p.position = Vector3(0, 0.25, 1.1)
		tilt.add_child(p)
		return p

	## The vehicle itself (again when its look changes): body, shining parts, wheels, flames.
	func build() -> void:
		if body != null:
			body.queue_free()
		body = Node3D.new()
		tilt.add_child(body)
		wheels.clear()
		flames.clear()
		var look: Dictionary = world.look_of(id)
		var st: SurfaceTool = world.new_st()
		var gl: SurfaceTool = world.new_st()
		var spec: Dictionary = Cars.build(world, st, gl, str(look.car), look.col, world._voodoo(), str(look.get("racer", "racer")))
		hover = bool(spec.hover)
		shadow_size = spec.shadow
		var paint: Material = world._shine if bool(look.get("shine", false)) else world._car
		if ghost:
			if ghost_mat == null:
				ghost_mat = Fx.ghost_material(look.col)
			paint = ghost_mat
		var hull: MeshInstance3D = world._mesh(st, paint, body)
		if ghost:
			hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gl = world.new_st()
		_trail(str(look.get("trail", "none")))
		world._mesh(gl, world._glow, body).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for w in spec.wheels:
			var pivot := Node3D.new()
			pivot.position = Vector3(w.x, w.y, w.z)
			body.add_child(pivot)
			var mi := MeshInstance3D.new()
			mi.mesh = world._wheel_mesh
			mi.material_override = world._car if not ghost else ghost_mat
			if ghost:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var r: float = w.y
			mi.scale = Vector3((1.0 if w.x > 0.0 else -1.0) * maxf(1.0, r / 0.42), r, r)
			pivot.add_child(mi)
			wheels.append(pivot)
		for f in spec.flames:
			# a flame in two colours: orange round a pale core (it was one yellow cone)
			var fl := MeshInstance3D.new()
			fl.mesh = world._flame_mesh
			fl.material_override = world._glow
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(fl)
			fl.position = f
			fl.visible = false
			flames.append(fl)
		if shadow != null:
			(shadow.mesh as PlaneMesh).size = shadow_size * 1.35

	## The trail this kart wears: particles that stay where they were shed.
	func _trail(kind: String) -> void:
		if kind == trail_kind and trail != null:
			return
		trail_kind = kind
		if trail != null:
			trail.queue_free()
			trail = null
		if kind != "none" and not ghost:
			trail = Fx.trail(world, kind)
			trail.position = Vector3(0, 0.55, 1.5)
			tilt.add_child(trail)

	## The Garage's turntable: no race, the vehicle just turns.
	func turn(dt: float) -> void:
		if trail != null:
			trail.emitting = true
		rotation.y += dt * 0.9
		spin += dt * 4.0
		for wn in wheels:
			wn.get_child(0).rotation.x = -spin
		tilt.position.y = (0.45 + 0.12 * sin(world.clock * 2.4)) if hover else 0.0

	func _sphere(r: float, m: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 28      # (12 x 6: its outline showed corners)
		sm.rings = 14
		mi.mesh = sm
		mi.material_override = m
		mi.position.y = 0.8
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tilt.add_child(mi)
		return mi

	func sync(k, dt: float) -> void:
		visible = not k.gone and not k.out   # online: its phone stopped sending; Knockout: out
		var tr: Dictionary = world.track
		var n: int = tr.n
		position = Vector3(k.pos.x, k.y, k.pos.y)
		var a: Vector3 = tr.pos[posmod(k.idx - 1, n)]
		var b: Vector3 = tr.pos[posmod(k.idx + 1, n)]
		var slope := (b.y - a.y) / (2.0 * float(tr.step))
		var facing: float = Vector2(cos(k.a), sin(k.a)).dot(tr.dir[k.idx])
		if k.br >= 0:      # on a shortcut
			var cut: Dictionary = tr.cuts[k.br]
			slope = (cut.pos[mini(k.bi + 1, int(cut.n) - 1)].y - cut.pos[maxi(k.bi - 1, 0)].y) / (2.0 * float(cut.step))
			facing = Vector2(cos(k.a), sin(k.a)).dot(cut.dir[k.bi])
		rotation = Vector3(atan(slope) * facing, -k.a - PI / 2.0, 0)
		var lift := 0.0
		var t_rot := Vector3.ZERO
		if k.hop_t > 0.0:
			lift = sin((0.22 - k.hop_t) / 0.22 * PI) * 0.45
		if k.drift != 0:
			t_rot.y = -0.42 * k.drift
			t_rot.z = -0.08 * k.drift
		else:
			t_rot.z = -0.06 * k.in_steer * clampf(k.f / k.top, 0.0, 1.0)
		if k.spin_t > 0.0:
			t_rot.y = (1.0 - k.spin_t) * TAU * 2.0
		if k.flip_t > 0.0:
			var u: float = 1.0 - k.flip_t / 1.3
			t_rot.x = u * TAU
			lift = sin(u * PI) * 2.6
		if k.fall_t > 0.0:
			var u: float = 1.3 - k.fall_t
			lift = -u * u * 14.0
			t_rot.x = u * 3.0
		if hover and k.fall_t <= 0.0:
			lift += 0.45 + 0.12 * sin(world.clock * 2.4 + id)
		tilt.position.y = lift
		tilt.rotation = t_rot
		# RAGE grows the kart; over its last second and a half it shrinks back (it snapped)
		rage_in = move_toward(rage_in, clampf(k.rage_t / 1.5, 0.0, 1.0), dt * 5.0)
		tilt.scale = Vector3.ONE * (1.0 + 0.2 * rage_in)
		shadow.visible = k.fall_t <= 0.0
		spin += k.f * dt / 0.4
		for i in wheels.size():
			wheels[i].get_child(0).rotation.x = -spin
			if i < 2:
				wheels[i].rotation.y = -0.4 * k.in_steer
		var fast: bool = k.boost_t > 0.0 or k.rage_t > 0.0
		for fl in flames:
			fl.visible = fast
			var flick: float = 0.8 + 0.5 * sin(world.clock * 40.0 + id)
			# the flame burns down over the last half second of a boost (it used to stop dead)
			var burn := clampf(maxf(k.boost_t, k.rage_t) / 0.5, 0.12, 1.0)
			fl.scale = Vector3(1.0 + 0.15 * sin(world.clock * 53.0 + id), 1.0 + 0.15 * cos(world.clock * 47.0), flick * (1.5 if k.rage_t > 0.0 else 1.0)) * Vector3(sqrt(burn), sqrt(burn), burn)
		var lv: int = k.turbo_level()
		for p in sparks:
			p.emitting = (k.drift != 0 and k.hop_t <= 0.0) or scrape > 0.0
		scrape = maxf(0.0, scrape - dt)
		spark_mat.albedo_color = TURBO_COLORS[lv - 1] if lv > 0 else Color("fff3c0")
		# dust, smoke, clods, rubber
		if ghost:
			shadow.visible = false
			brake_glow.visible = false
			if beam != null:
				beam.visible = false
			for p in sparks:
				p.emitting = false
			for fl in flames:
				fl.visible = false
			bubble.visible = false
			aura.visible = false
			return
		var moving: bool = absf(k.f) > 5.0 and k.fall_t <= 0.0 and k.flip_t <= 0.0 and not k.gone and not k.finished
		var grounded: bool = k.hop_t <= 0.0 and not hover
		var off: bool = k.br >= 0 or (tr.edge == "grass" and absf(k.d) > float(tr.half) + 0.6)
		var sliding: bool = k.drift != 0 or k.spin_t > 0.0 or (k.in_brake and k.f > 12.0) or (world.engine.t < 0.6 and k.in_gas and k.f < 6.0 and world.engine.t > -3.0)
		dust.emitting = moving and grounded and off
		if dust.emitting:
			dust.color = world.ground_dust(k.idx)
		if trail != null:
			trail.emitting = moving and k.f > 9.0
		smoke.emitting = grounded and sliding and not off and (moving or world.engine.t < 0.6)
		smoke.color = Color(0.92, 0.92, 0.95) if tr.theme != "snow" else Color(1, 1, 1)
		dirt.emitting = moving and grounded and (k.mud or off)
		if dirt.emitting:
			dirt_mat.albedo_color = (world.pal.mud as Color) if k.mud else world.ground_dust(k.idx).darkened(0.5)
		var lay: bool = moving and grounded and sliding and not off and k.rage_t <= 0.0
		if lay:
			if not skidding or skid_from.distance_to(k.pos) > 6.0:
				skid_from = k.pos
			var gone_by: float = skid_from.distance_to(k.pos)
			if gone_by > 0.9:
				var mid: Vector2 = (skid_from + k.pos) / 2.0
				var back := Vector2(cos(k.a), sin(k.a)) * -0.9
				var side := Vector2(-sin(k.a), cos(k.a)) * 0.85
				var heading: float = (k.pos - skid_from).angle()
				for sx in [-1.0, 1.0]:
					var q: Vector2 = mid + back + side * sx
					world.lay_skid(Vector3(q.x, k.y + 0.05, q.y), heading, gone_by + 0.1)
				skid_from = k.pos
		skidding = lay
		if beam != null:
			beam.visible = k.fall_t <= 0.0 and k.flip_t <= 0.0
		brake_glow.visible = k.in_brake and k.f > 2.0 and k.fall_t <= 0.0
		# both glows fade before they end, beating quicker and quicker: you see it coming
		bubble.visible = k.shield_t > 0.0
		bubble_in = move_toward(bubble_in, 1.0, dt * 4.0) if bubble.visible else 0.0
		if bubble.visible:
			var m: ShaderMaterial = bubble.material_override
			m.set_shader_parameter("life", Fx.fading(k.shield_t, 3.0) * bubble_in)
			m.set_shader_parameter("t", world.clock)
			bubble.scale = Vector3.ONE * (0.55 + 0.45 * bubble_in + 0.12 * sin(bubble_in * PI))
		aura.visible = k.rage_t > 0.0
		if aura.visible:
			var m: ShaderMaterial = aura.material_override
			m.set_shader_parameter("life", Fx.fading(k.rage_t, 1.8))
			m.set_shader_parameter("t", world.clock)
			aura.scale = Vector3.ONE * (1.0 + 0.05 * sin(world.clock * 22.0))
		# safe after a hit: the kart blinks, and stays solid for longer and longer as that wears off
		tilt.visible = not (k.safe_t > 0.0 and k.spin_t <= 0.0 and k.flip_t <= 0.0 and fmod(world.clock * 7.0, 1.0) < 0.5 * clampf(k.safe_t / 0.9, 0.15, 1.0))

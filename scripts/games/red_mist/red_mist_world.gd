extends Node3D

## Red Mist in 3D: the valley under the reticle. It shows what red_mist_engine.gd holds and decides nothing.
## The rules live in a flat picture (x 0..2400, range d in metres); this world is laid out so that a camera standing at the
## hide sees every point exactly where the picture has it:
##     right = (x - 1200) * d / F,   up = metres above the valley floor,   z = -d,   eye = (0, 15, 0)
## aim() turns that camera into any cut-out of the picture (a shifted frustum), so sights, marks and tags drawn in 2D on
## top stay true to the pixel. chase() flies behind a bullet instead.
## quality: 0 low (weak chips), 1 middle (phones: more plants, finer picture, glow), 2 high (real shadows, full ground shader).

const E = preload("res://scripts/games/red_mist/red_mist_engine.gd")
const Land = preload("res://scripts/games/red_mist/red_mist_land.gd")
const M = preload("res://scripts/games/red_mist/red_mist_mesh.gd")
const Build = preload("res://scripts/games/red_mist/red_mist_build.gd")
const Plants = preload("res://scripts/games/red_mist/red_mist_plants.gd")
const Soldier = preload("res://scripts/games/red_mist/red_mist_soldier.gd")
const Look = preload("res://scripts/games/red_mist/red_mist_look.gd")
const Shade = preload("res://scripts/games/red_mist/red_mist_shade.gd")
const Fx = preload("res://scripts/games/red_mist/red_mist_fx.gd")
const F := 3333.333
const EYE := Vector3(0, 15, 0)

var engine
var pal := {}
var skin := "classic"
var quality := 1
var cam: Camera3D
var stage: Node3D                  # everything of one place
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var sky_mat: ShaderMaterial
var warm := 0.0                      # how brightly the night scope shows a body
var wall_mat: ShaderMaterial
var plant_mats: Array = []
var people := {}                   # target id -> Soldier
var bodies: Array = []             # those who fell stay where they fell
var things := {}                   # prop id -> Node3D
var _plane: Node3D = null           # the noises you can see (red_mist_engine.gd NOISE)
var _train: Node3D = null
var pumps: Array = []
var flags: Array = []
var fires: Array = []              # [where, size, kind, clock]
var beams: Array = []
var blinkers: Array = []
var glow_mm: MultiMesh
var glows: Array = []              # [where, colour, size, kind]
var bits: Array = []               # {p, v, r, grow, c, t, life, g, soft, hot}
var bits_mm: MultiMesh
var flash_light: OmniLight3D
var bullet: Node3D
var chasing := false
var clock := 0.0
var _dark := 0.0
var _built := ""
var _shadow_far := 0.0
var _near := 0.0
var _rng := RandomNumberGenerator.new()
var shade_vp: Shade                # the shadows of this place, drawn while it loads
var _casts: Array = []             # [mesh, where, leaves]: what throws one
var _masked: Array = []            # the materials that want the finished picture
var fx: Fx                         # light and air that move
var land_mat: ShaderMaterial
var road_mat: ShaderMaterial
var shade_k := Color.WHITE         # what is left of the light in the shade

static func is_weak() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

static func best_quality() -> int:
	if is_weak() or OS.has_feature("web"):
		return 0
	return 1 if OS.has_feature("mobile") or OS.has_feature("pc_low") else 2

func _init() -> void:
	cam = Camera3D.new()
	cam.position = EYE
	add_child(cam)
	shade_vp = Shade.new()
	add_child(shade_vp)

## A point of the picture at range d, in this world.
static func at(x: float, y: float, d: float) -> Vector3:
	return Vector3((x - 1200.0) * d / F, EYE.y - (y - 470.0) * d / F, -d)

func ground(x: float, d: float, up: float = 0.0) -> Vector3:
	return Vector3((x - 1200.0) * d / F, engine.land.height(x, d) + up, -d)

## How finely the 3D picture is drawn in a view of `px` pixels: weak chips get a third of a million dots, stretched to fit.
func fine(px: Vector2) -> float:
	var most: float = [330000.0, 950000.0, 2600000.0][quality]
	return clampf(sqrt(most / maxf(px.x * px.y, 1.0)), 0.4, 1.0)

func neon() -> bool:
	return skin == "voodoo"

# ---------- a place ----------

## True = made anew (false: the place from before still stands).
func build(e, p_pal: Dictionary, p_skin: String, p_quality: int) -> bool:
	engine = e
	pal = p_pal
	skin = p_skin
	quality = p_quality
	var spots := ""                             # the drums and the lookout stand elsewhere in every contract
	for pr in e.props:
		if pr.kind != "truck":
			spots += "%d,%d " % [int(pr.x), int(pr.d)]
	var key := "%s|%s|%s|%s|%d|%s" % [e.loc, e.tod, e.wx, skin, quality, spots]
	_clear_people()
	if key == _built:
		return false
	_built = key
	_squashed = -1.0
	if stage != null:
		remove_child(stage)
		stage.queue_free()
	stage = Node3D.new()
	add_child(stage)
	for a in [pumps, flags, fires, beams, blinkers, glows, bits, plant_mats, _casts, _masked]:
		a.clear()
	_rng.seed = hash(e.loc)
	wall_mat = null
	_note_views()
	_dark = 1.0 if pal.get("lit", false) or neon() else 0.0
	_make_light()
	_make_sky()
	_make_land()
	_make_water()
	_make_far()
	_make_structures()
	_make_road()
	_make_dressing()
	_make_plants()
	_make_glows()
	_make_bits()
	fx = Fx.new()
	stage.add_child(fx)
	fx.set_up(self)
	if quality < 2 and not neon():
		shade_vp.start(engine.land, _casts, sun.basis.z, not OS.has_feature("web"))
	return true

## While a place loads: true once its shadows are there too.
func ready_step() -> bool:
	if not shade_vp.busy():
		return true
	if not shade_vp.step():
		return false
	for m in _masked:
		m.set_shader_parameter("mask", shade_vp.picture)
		m.set_shader_parameter("mask_on", 1.0)
	return true

func _cast(mesh: Resource, where: Transform3D, leaves: bool = false) -> void:
	if quality < 2 and not neon():
		_casts.append([mesh, where, leaves])

func _mesh(mesh: Mesh, mat: Material, where: Transform3D = Transform3D.IDENTITY, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = where
	if not shadow or quality < 2:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mi)
	return mi

func _shader(code: String, params: Dictionary = {}, defines: Array = []) -> ShaderMaterial:
	var head := ""
	for d in defines:
		head += "#define %s\n" % d
	if head != "":
		var cut := code.find(";") + 1
		code = code.substr(0, cut) + "\n" + head + code.substr(cut)
	var m := ShaderMaterial.new()
	m.shader = M.shader(code)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _make_light() -> void:
	var l: Dictionary = Look.light(engine.loc, engine.tod, engine.wx, skin, pal)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = l.fog
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = l.amb
	env.ambient_light_energy = float(l.amb_e) * lerpf(1.0, Look.GROUND[engine.loc].get("light", 1.0), 0.8)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = l.get("exposure", 1.0)
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.fog_light_color = l.fog
	env.fog_light_energy = 1.0
	env.fog_density = l.fog_d
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = l.get("scatter", 0.0)
	if quality > 0:
		env.glow_enabled = true
		env.glow_intensity = 0.7 if not neon() else 1.0
		env.glow_bloom = 0.02 if not neon() else 0.10
		env.glow_hdr_threshold = 0.95
	if quality > 1 and not neon():
		env.ssao_enabled = true
		env.ssao_radius = 1.6
		env.ssao_intensity = 1.6
	cam.environment = env
	sun = DirectionalLight3D.new()
	sun.light_color = l.sun
	var lum: float = Look.GROUND[engine.loc].get("light", 1.0)      # snow and sand throw back so much more
	sun.light_energy = l.sun_e * lum
	sun.look_at_from_position(Vector3.ZERO, -(l.dir as Vector3), Vector3.UP)
	sun.shadow_enabled = quality > 1 and not neon()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_bias = 0.08
	sun.directional_shadow_pancake_size = 0.0       # it threw wedges of false shade from the long strips of land
	sun.shadow_normal_bias = 1.6
	sun.shadow_opacity = 0.92
	sun.light_specular = 0.6
	stage.add_child(sun)
	fill = DirectionalLight3D.new()      # the sky behind the hide: what faces the shooter is never black
	fill.light_color = l.fill
	fill.light_energy = l.fill_e * lum
	fill.set_meta("e", fill.light_energy)
	fill.light_specular = 0.0
	fill.look_at_from_position(Vector3.ZERO, Vector3(-signf((l.dir as Vector3).x) * 0.45, -0.55, -1.0), Vector3.UP)
	stage.add_child(fill)
	flash_light = OmniLight3D.new()
	flash_light.omni_range = 40.0
	flash_light.light_energy = 0.0
	stage.add_child(flash_light)

func _make_sky() -> void:
	var l: Dictionary = Look.light(engine.loc, engine.tod, engine.wx, skin, pal)
	var s: Array = pal.sky
	sky_mat = _shader(Look.SKY, {"c0": s[0], "c1": s[1], "c2": s[2], "c3": s[3], "haze": l.fog, "cloud_col": pal.cloud, "cloud_k": l.clouds, "veil": l.veil,
		"clouds": M.art("clouds"), "noise_tex": M.art("ground"), "sun_col": pal.sun, "sun_at": l.sun_at, "sun_r": l.sun_r, "stars": l.stars, "moon": 1.0 if pal.get("night", false) and not neon() else 0.0,
		"rays": 0.0 if neon() else {"dawn": 0.55, "dusk": 0.60, "day": 0.12}.get(engine.tod, 0.0) * float(l.glitter), "aurora": 0.55 if engine.loc == "alpine" and engine.tod == "night" and not neon() else 0.0})
	if engine.tod in ["dawn", "dusk"] and not neon():      # pal.sun was mixed for flat paint: too green for real light
		sky_mat.set_shader_parameter("sun_col", (pal.sun as Color).lerp(Color("ffab62"), 0.65))
	elif engine.tod == "night" and not neon():
		sky_mat.set_shader_parameter("sun_r", float(l.sun_r) * 1.5)
	var dome := SphereMesh.new()
	dome.radius = 5600.0
	dome.height = 11200.0
	dome.radial_segments = 48
	dome.rings = 24
	var mi := _mesh(dome, sky_mat, Transform3D(Basis.IDENTITY, EYE), false)
	mi.name = "Sky"
	mi.extra_cull_margin = 9000.0

func _make_land() -> void:
	var land = engine.land
	var nx: int = Land.NX
	var nr: int = Land.NR
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	uv.resize(nx * nr)
	v.resize(nx * nr)
	n.resize(nx * nr)
	c.resize(nx * nr)
	var hs: PackedFloat32Array = land.h
	for j in nr:
		var d: float = Land.row_d(j)
		var k := d / F
		for i in nx:
			v[j * nx + i] = Vector3((Land.X0 + i * Land.DX - 1200.0) * k, hs[j * nx + i], -d)
			uv[j * nx + i] = Vector2(float(i) / (nx - 1), float(j) / (nr - 1))
	for j in nr:
		var j0 := maxi(j - 1, 0)
		var j1 := mini(j + 1, nr - 1)
		for i in nx:
			var q := j * nx + i
			var a := v[j * nx + mini(i + 1, nx - 1)] - v[j * nx + maxi(i - 1, 0)]
			var b := v[j1 * nx + i] - v[j0 * nx + i]
			n[q] = a.cross(b).normalized()
	var wet: Array = land.waters
	for j in nr:
		var d: float = Land.row_d(j)
		for i in nx:
			var q := j * nx + i
			# hollows are darker: how much higher the ground is round about
			var step := 3
			var around := (hs[j * nx + mini(i + step, nx - 1)] + hs[j * nx + maxi(i - step, 0)] + hs[mini(j + step, nr - 1) * nx + i] + hs[maxi(j - step, 0) * nx + i]) * 0.25
			var ao := clampf(1.0 - (around - hs[q]) * 0.05, 0.55, 1.1)
			var shore := 0.0
			for w in wet:
				var r := Vector2((Land.X0 + i * Land.DX - float(w[0])) / float(w[2]), (d - float(w[1])) / float(w[3])).length()
				shore = maxf(shore, 1.0 - smoothstep(0.95, 1.5, r))
			c[q] = Color(land.worn[q], ao * 0.9, shore, land.paved[q])
	var idx := PackedInt32Array()
	for j in nr - 1:
		for i in nx - 1:
			var q := j * nx + i
			idx.append_array([q, q + nx, q + 1, q + 1, q + nx, q + nx + 1])
	for j in nr:                             # far out to the sides, for the bullet cam
		v[j * nx] += Vector3(-900, 0, 0)
		v[j * nx + nx - 1] += Vector3(900, 0, 0)
	for i in nx:                             # and right up to the hide
		v.append(Vector3((Land.X0 + i * Land.DX - 1200.0) * 9.0 / F * 3.0, minf(hs[i], 9.0), -9.0))
		n.append(Vector3.UP)
		c.append(c[i])
		uv.append(uv[i])
	for i in nx - 1:
		idx.append_array([nr * nx + i, i, nr * nx + i + 1, nr * nx + i + 1, i, i + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var g: Dictionary = Look.GROUND[engine.loc]
	var m := _shader(Look.LAND, {"detail": M.art("ground"), "stones": M.art("trail"), "tex": M.walls(256 if quality == 0 else 512), "g1": g.g1, "g2": g.g2, "rock1": g.rock1, "rock2": g.rock2,
		"dirt": g.dirt, "snow": g.get("snow", Color.WHITE), "snow_from": g.get("snow_from", 9999.0), "bands": g.get("bands", 0.0), "wood": g.get("wood", Color.BLACK), "wooded": g.get("wooded", 0.0),
		"wet": _wetness(), "neon": 1.0 if neon() else 0.0, "edge": pal.get("edge", Color.CYAN), "edge2": pal.get("edge2", Color.MAGENTA)}, ["KIND %d" % int(g.kind)] + (["LIGHT"] if quality < 2 else []))
	if quality < 2:                         # the same lights as everybody else's, in numbers
		var flat_ := func(c: Color, e: float) -> Vector3:
			var q := c.srgb_to_linear()
			return Vector3(q.r, q.g, q.b) * e
		m.set_shader_parameter("sun_c", flat_.call(sun.light_color, sun.light_energy))
		m.set_shader_parameter("sun_d", sun.basis.z)
		m.set_shader_parameter("fill_c", flat_.call(fill.light_color, fill.light_energy))
		m.set_shader_parameter("fill_d", fill.basis.z)
		m.set_shader_parameter("amb_c", flat_.call(env.ambient_light_color, env.ambient_light_energy))
		m.set_shader_parameter("pool_c", flat_.call((pal.sky[2] as Color).lerp(env.fog_light_color, 0.5), 1.0))
	var up_sun := maxf(sun.basis.z.y, 0.0) * sun.light_energy
	var a := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy + fill.light_color.srgb_to_linear() * fill.light_energy * maxf(fill.basis.z.y, 0.0)
	var b := a + sun.light_color.srgb_to_linear() * up_sun
	shade_k = Color(a.r / maxf(b.r, 0.001), a.g / maxf(b.g, 0.001), a.b / maxf(b.b, 0.001))
	m.set_shader_parameter("cloudy", 0.0 if neon() or engine.wx != "clear" else {"day": 0.62, "dawn": 0.45, "dusk": 0.40, "night": 0.45}[engine.tod])
	m.set_shader_parameter("blow", 0.0 if neon() else {"snow": 0.55, "dust": 0.60}.get(engine.wx, 0.22 if engine.loc in ["alpine", "desert"] and absf(engine.wind_base) > 1.2 else 0.0))
	land_mat = m
	_masked.append(m)
	_mesh(mesh, m, Transform3D.IDENTITY, quality > 1)

func _wetness() -> float:
	return {"rain": 0.85, "storm": 1.0, "fog": 0.35}.get(engine.wx, 0.0)

func _make_water() -> void:
	var l: Dictionary = Look.light(engine.loc, engine.tod, engine.wx, skin, pal)
	var ice: bool = engine.loc == "alpine"
	var par := {"detail": M.art("ground"), "sky_col": (pal.sky[2] as Color).lerp(l.fog, 0.4), "sky_low": pal.sky[3], "sun_col": pal.sun, "sun_dir": l.sun_dir3, "glitter": l.glitter, "neon": 1.0 if neon() else 0.0, "edge": pal.get("edge", Color.CYAN)}
	if engine.land.sea > -900.0:
		var p := par.duplicate()
		var sc: Array = pal.get("sea", [Color("8aa6c0"), Color("3c5a78"), Color("20324a")])
		p.merge({"deep": (sc[2] as Color).darkened(0.25), "shallow": sc[1], "rough": 1.0 if engine.wx in ["storm", "rain"] else 0.55, "swell": 1.0})
		var q := PlaneMesh.new()
		q.size = Vector2(9000, 5400)
		_mesh(q, _shader(Look.WATER, p, ["LIGHT"] if quality < 2 else []), Transform3D(Basis.IDENTITY, Vector3(0, engine.land.sea, -603.0 - 2700.0)), false)
		var wall := M.new()                     # the quay's edge
		wall.xf = M.at(0, 0, -600.0)
		wall.box(Vector3(0, -6.0, 1.0), Vector3(900.0, 6.12, 2.2), M.CONCRETE, Color("a8a69e"))
		for k in 60:
			var x := (k - 30) * 9.0
			wall.cyl(Vector3(x, 0.1, 1.2), 0.28, 0.34, 0.75, M.IRON, Color("6a6a6a"), 1.0, 8)
			wall.box(Vector3(x + 4.5, -2.2, -0.2), Vector3(0.7, 1.9, 0.4), M.CLOTH, Color("26262a"))
		_mesh(wall.mesh(), _walls())
	for w in engine.land.waters:
		var p := par.duplicate()
		var jung: bool = engine.loc == "jungle"
		p.merge({"deep": Color("9cc4d8") if ice else (Color("1e3b36") if jung else Color("1c5a5c")), "shallow": Color("e2f1f8") if ice else (Color("4d7a62") if jung else Color("4fa08e")), "rough": 0.0 if ice else 0.22, "ice": 1.0 if ice else 0.0, "swell": 0.0})
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 40
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.add_vertex(at(w[0], 470.0, w[1]) * Vector3(1, 0, 1) + Vector3(0, w[4], 0))
		for k in n:
			var a := TAU * k / n
			var d: float = float(w[1]) + sin(a) * float(w[3]) * 1.18
			var x: float = float(w[0]) + cos(a) * float(w[2]) * 1.18
			st.set_normal(Vector3.UP)
			st.set_color(Color(1, 1, 1, 1))
			st.add_vertex(Vector3((x - 1200.0) * d / F, w[4], -d))
		for k in n:
			st.add_index(0)
			st.add_index(1 + (k + 1) % n)
			st.add_index(1 + k)
		_mesh(st.commit(), _shader(Look.WATER, p, ["LIGHT"] if quality < 2 else []), Transform3D.IDENTITY, false)
	if engine.loc == "jungle":                  # the falls
		for s in E.LAYOUT.jungle.structures:
			if s.t == "falls":
				var o := ground(float(s.x), float(s.d))
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var ww := float(s.w) * 0.30
				var rows := [[float(s.h) + 0.5, -9.0], [float(s.h) - 0.6, -5.0], [float(s.h) * 0.55, -2.6], [0.4, -0.6], [-0.6, 5.0]]
				for r in rows.size():
					for x in [-0.5, 0.5]:
						st.set_normal(Vector3(0, 0.3, 1).normalized())
						st.set_uv(Vector2(x + 0.5, r / 4.0))
						st.add_vertex(o + Vector3(x * ww * (1.0 + 0.12 * r), rows[r][0], rows[r][1]))
				for r in rows.size() - 1:
					for q in [0, 1, 2, 1, 3, 2]:
						st.add_index(r * 2 + q)
				_mesh(st.commit(), _shader(Look.FALLS, {"detail": M.art("ground"), "tone": Color("dfeeee") if not neon() else pal.edge, "light": 0.30 if pal.get("night", false) else 0.72}), Transform3D.IDENTITY, false)
				fires.append([o + Vector3(0, 0.6, 4.0), 2.6, "spray", 0.0])

## What stands beyond the land: mountains, table hills, the far shore, a skyline.
func _make_far() -> void:
	var l: Dictionary = Look.light(engine.loc, engine.tod, engine.wx, skin, pal)
	var noise := FastNoiseLite.new()
	noise.seed = 40 + str(engine.loc).length() * 5
	noise.frequency = 1.0
	noise.fractal_octaves = 5
	for q in Look.FAR[engine.loc]:
		var dist: float = q.d
		var table: bool = q.get("table", false)
		noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED if q.get("sharp", true) and not table else FastNoiseLite.FRACTAL_FBM
		var nx := 300
		var nz := 16
		var deep := dist * 0.42
		var step := 7600.0 / nx                       # picture units between two columns
		var lo: float = float(q.lo) * dist / F
		var hi: float = float(q.hi) * dist / F
		var per: float = float(q.wide) / (1200.0 * dist / F)
		var v := PackedVector3Array()
		for j in nz:
			var t := float(j) / (nz - 1)
			var d := dist + deep * t
			var env := smoothstep(0.0, 0.62, t)       # it climbs away from us, the crest far back
			for i in nx:
				var m := (-2600.0 + i * step - 1200.0) * dist / F * (1.0 + 0.42 * t)
				var k := clampf(noise.get_noise_2d(m * per + dist, d * per * 1.1) * 0.62 + 0.5, 0.0, 1.0)
				if table:
					var big := noise.get_noise_2d(m * per * 0.8 + dist, 7.0 + d * per * 0.25)
					k = smoothstep(-0.10, 0.02, big) * 0.55 + smoothstep(0.16, 0.24, big) * 0.45 + 0.10 * (k - 0.5)
				else:
					k = pow(k, 1.5)
				var u := absf(m * F / dist / 1200.0)
				var h := lerpf(lo * 0.8, hi, k) * (1.0 + float(q.get("sides", 0.0)) * smoothstep(0.2, 1.2, u)) * (1.0 + 0.42 * t)
				v.append(Vector3(m, EYE.y - 34.0 + (h + 34.0) * env, -d))
		var n := PackedVector3Array()
		n.resize(v.size())
		for j in nz:
			for i in nx:
				var x := v[j * nx + mini(i + 1, nx - 1)] - v[j * nx + maxi(i - 1, 0)]
				var z := v[mini(j + 1, nz - 1) * nx + i] - v[maxi(j - 1, 0) * nx + i]
				n[j * nx + i] = x.cross(z).normalized()
		var idx := PackedInt32Array()
		for j in nz - 1:
			for i in nx - 1:
				var z := j * nx + i
				idx.append_array([z, z + nx, z + 1, z + 1, z + nx, z + nx + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var base: Color = q.col
		var air := lerpf(float(q.air), 1.0, float(l.veil) * 0.85)
		var hz: Color = l.fog
		var lit: Color = base * (l.far_lit as Color)
		var side := signf((l.dir as Vector3).x)
		var m := _shader(Look.HILL, {"relief": M.art("ground"), "lit": lit.lightened(0.06).lerp(hz, air), "shade": lit.darkened(0.50).lerp(hz.lerp(pal.sky[1], 0.35), air), "haze": hz, "snow": (Color("f8f6ff") * (l.far_lit as Color)).lerp(hz, air * 0.7),
			"snow_shade": (Color("8098c8") * (l.far_lit as Color)).lerp(hz.lerp(pal.sky[1], 0.4), air * 0.8), "snow_from": q.get("snow", 9.0), "tall": maxf(hi, 10.0), "bands": q.get("bands", 0.0), "light": Vector3(side * 0.80, 0.50, 0.42).normalized(), "fade": q.get("fade", 0.7),
			"wood": (Color(q.get("wood", Color.BLACK)) * (l.far_lit as Color)).lerp(hz, air), "wood_to": q.get("wood_to", 0.0), "neon": 1.0 if neon() else 0.0, "edge": pal.get("edge2", Color.MAGENTA)})
		_mesh(mesh, m, Transform3D.IDENTITY, false)
	if engine.loc == "city":
		_skyline()
	if engine.loc == "harbour" and _dark > 0.0:      # lights along the far shore
		for k in 60:
			var x := _rng.randf_range(1700.0, 3200.0) if k % 3 else _rng.randf_range(-600.0, 300.0)
			glows.append([at(x, 470.0 - _rng.randf_range(2.0, 26.0), 2300.0), Color("ffce8a") if k % 4 else Color("cfe4ff"), 7.0, "bulb"])

func _skyline() -> void:
	var m := M.new()
	m.rng.seed = 5
	for k in 130:
		var d := lerpf(1250.0, 3000.0, pow(m.rng.randf(), 0.8))
		var x := m.rng.randf_range(-900.0, 3300.0)
		var w := m.rng.randf_range(24.0, 56.0)
		var h := m.rng.randf_range(26.0, 80.0) + 130.0 * pow(m.rng.randf(), 5.0) * smoothstep(1400.0, 2400.0, d)
		var layer: int = [M.PANEL, M.CONCRETE, M.BRICK, M.PLASTER][m.rng.randi() % 4]
		m.xf = M.at((x - 1200.0) * d / F, 0, -d, m.rng.randf_range(-0.3, 0.3))
		var col: Color = [Color("c8ccd4"), Color("b8b4b0"), Color("d0bcae"), Color("9aa4b0")][m.rng.randi() % 4]
		var kind: float = 5.0 + 8.0 * layer
		Build._windows(m, Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), h, int(w / 4.0), int(h / 4.0), col, kind)
		Build._windows(m, Vector3(w * 0.5, 0, 0), Vector3(w * 0.5, 0, -w * 0.7), h, int(w / 5.0), int(h / 4.0), col.darkened(0.1), kind)
		Build._windows(m, Vector3(-w * 0.5, 0, -w * 0.7), Vector3(-w * 0.5, 0, 0), h, int(w / 5.0), int(h / 4.0), col.darkened(0.1), kind)
		m.quad(Vector3(-w * 0.5, h, 0), Vector3(w * 0.5, h, 0), Vector3(w * 0.5, h, -w * 0.7), Vector3(-w * 0.5, h, -w * 0.7), M.CONCRETE, col)
		if h > 90.0:
			m.box(Vector3(0, h, -w * 0.35), Vector3(w * 0.5, 9.0, w * 0.4), layer, col)
			m.rod(Vector3(0, h + 9.0, -w * 0.35), Vector3(0, h + 30.0, -w * 0.35), 0.6, M.METAL, Build.STEEL, 1.0, 4)
			glows.append([m.xf * Vector3(0, h + 30.0, -w * 0.35), Color("ff3020"), 3.0, "blink"])
	_mesh(m.mesh(), _walls(), Transform3D.IDENTITY, false)

func _walls() -> ShaderMaterial:
	if wall_mat == null or wall_mat.get_meta("key", "") != _built:
		var g: Dictionary = Look.GROUND[engine.loc]
		var cover: Color = g.get("cover", Color(1, 1, 1, 0))
		wall_mat = _shader(M.WALL, {"tex": M.walls(256 if quality == 0 else 512), "detail": M.art("ground"), "cover": cover, "stain": g.dirt, "wet": _wetness(), "dark": _dark, "neon": 1.0 if neon() else 0.0})
		wall_mat.set_meta("key", _built)
	return wall_mat

func _make_structures() -> void:
	var list: Array = E.LAYOUT[engine.loc].structures.duplicate()
	for s in list:
		var o := Vector3((float(s.x) - 1200.0) * float(s.d) / F, engine.stand_y(s) + float(s.get("base", 0.0)), -float(s.d))
		var side := atan2(o.x, -o.z)
		var m := M.new()
		if str(s.t) == "pumpjack":
			_make_pump(o, side)
			continue
		Build.make(m, s, engine.loc, side)
		if m.v.is_empty():
			continue
		_cast(_mesh(m.mesh(), _walls(), Transform3D(Basis.IDENTITY, o)).mesh, Transform3D(Basis.IDENTITY, o))
		for q in m.lamps:
			var p: Vector3 = o + (q[0] as Vector3)
			match str(q[3]):
				"smoke", "fire":
					fires.append([p, q[2], q[3], _rng.randf()])
					if q[3] == "fire":
						glows.append([p + Vector3(0, float(q[2]) * 0.5, 0), q[1], float(q[2]) * 3.0, "fire"])
				"beam":
					glows.append([p, q[1], 3.0, "beam"])
				_:
					glows.append([p, q[1], q[2], q[3]])
		if neon():
			_wire(m, o, pal.edge if int(s.d) % 3 else pal.edge2)
		elif quality < 2 and float(s.get("base", 0.0)) <= 0.0 and not str(s.t) in ["ship", "trestle", "falls", "pipes", "crane"]:
			var deep: float = Land.DEEP.get(str(s.t), 4.0)
			shade(stage, o + Vector3(0, 0.08 + float(s.d) * 0.0003, -deep * 0.5 + 0.4), Vector2(float(s.get("w", 4.0)) + 2.6, deep + 3.4))

## Skull mode: every edge of a building as a line of light.
func _wire(m, o: Vector3, col: Color) -> void:
	var mi := wires(m, col)
	mi.position = o
	stage.add_child(mi)

## The glowing edges (Skull mode) of what was built with `m`; pieces smaller than `least` get none.
func wires(m, col: Color, least: float = 0.9) -> MeshInstance3D:
	var v := PackedVector3Array()
	var ix: PackedInt32Array = m.idx
	var k := 0
	while k + 5 < ix.size():
		# two triangles of one flat piece: a, c, b, a, d, c
		if ix[k] == ix[k + 3] and ix[k + 1] == ix[k + 5]:
			var a: Vector3 = m.v[ix[k]]
			var b: Vector3 = m.v[ix[k + 2]]
			var c: Vector3 = m.v[ix[k + 1]]
			var d: Vector3 = m.v[ix[k + 4]]
			if a.distance_squared_to(b) + a.distance_squared_to(d) > least:
				v.append_array([a, b, b, c, c, d, d, a])
			k += 6
		else:
			k += 3
	if v.is_empty():
		return MeshInstance3D.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col * 1.3
	mat.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Soft dark ground under something, where there are no real shadows.
## The shadow of something that moves (or of what the rules put there): its own shape, laid on the ground. null = not here.
func throw_shadow(who: Node, meshes: Array) -> ShaderMaterial:
	if quality > 1 or neon() or sun.light_energy < 0.25:
		return null
	var s := sun.basis.z
	s.y = maxf(s.y, 0.24)
	var mat := _shader(Look.SHADOW, {"to_sun": s.normalized(), "power": 0.0})
	who.set_meta("shadow", mat)
	who.set_meta("shadow_k", clampf(1.0 - shade_k.g, 0.0, 0.8) * 0.92)
	for m in meshes:
		(m as GeometryInstance3D).material_overlay = mat
	return mat

func lay_shadow(who: Node, foot: Vector3, x: float, d: float, up: float) -> void:
	var mat: ShaderMaterial = who.get_meta("shadow")
	mat.set_shader_parameter("foot", foot)
	mat.set_shader_parameter("nrm", engine.land.normal(x, d) if up <= 0.0 else Vector3.UP)
	mat.set_shader_parameter("power", float(who.get_meta("shadow_k")) * (shade_vp.lit(x, d) if up <= 0.0 else 1.0))

func shade(under: Node3D, p: Vector3, size: Vector2) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _shader(Look.SPOT, {"boxy": 1.0 if size.x > 3.0 else 0.0})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = p
	under.add_child(mi)
	return mi

func _make_pump(o: Vector3, side: float) -> void:
	var turn := Basis(Vector3.UP, -0.35 if side < 0.0 else 0.35)
	var parts: Array = []
	for k in 3:
		var m := M.new()
		Build.pump(m, k)
		parts.append(_mesh(m.mesh(), _walls(), Transform3D(turn, o + turn * [Vector3(0, 0, -1.6), Vector3(0, 4.6, -1.6), Vector3(2.4, 2.0, -1.6)][k])))
		_cast(parts[k].mesh, parts[k].transform)
		if neon():
			_wire(m, parts[k].position, pal.edge2)
	pumps.append([parts[1], parts[2], turn, _rng.randf() * TAU])

## The road as a ribbon of its own, so that it can carry ruts and lines.
func _make_road() -> void:
	var pts: Array = E.LAYOUT[engine.loc].road
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 3.4 if engine.loc != "city" else 5.0
	var along := 0.0
	var prev := Vector3.INF
	var rows := 0
	var spots: Array = []
	for i in range(1, pts.size()):
		var a := Vector2(pts[i - 1][0], pts[i - 1][1])
		var b := Vector2(pts[i][0], pts[i][1])
		if i == 1:
			a -= (b - a).normalized() * 560.0 * Vector2(1.0, 0.0) if absf(b.y - a.y) < 1.0 else Vector2.ZERO
		if i == pts.size() - 1 and absf(b.y - a.y) < 1.0:
			b.x += 560.0
		var n := maxi(int(absf(b.x - a.x) / 26.0), int(absf(b.y - a.y) / 3.0)) + 1
		for k in n:
			spots.append(a.lerp(b, float(k) / n))
		if i == pts.size() - 1:
			spots.append(b)
	for r in 3:                                 # round the corners off
		var was := spots.duplicate()
		for i in range(1, spots.size() - 1):
			spots[i] = ((was[i - 1] as Vector2) + (was[i] as Vector2) * 2.0 + (was[i + 1] as Vector2)) * 0.25
	for i in spots.size():
		var p: Vector2 = spots[i]
		var q: Vector2 = spots[mini(i + 1, spots.size() - 1)]
		var o: Vector2 = spots[maxi(i - 1, 0)]
		var here := Vector3((p.x - 1200.0) * p.y / F, 0, -p.y)
		var dir := Vector3((q.x - 1200.0) * q.y / F, 0, -q.y) - Vector3((o.x - 1200.0) * o.y / F, 0, -o.y)
		var side := dir.normalized().cross(Vector3.UP)
		if prev != Vector3.INF:
			along += prev.distance_to(here)
		prev = here
		for e in 5:
			var u := (e - 2) * 0.5
			var w := here + side * u * half
			var d := -w.z
			var y: float = engine.land.height(1200.0 + w.x * F / d, d)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u * half, along))
			st.set_uv2(Vector2((1200.0 + w.x * F / d - Land.X0) / ((Land.NX - 1) * Land.DX), Land.d_row(d) / (Land.NR - 1)))
			st.set_color(Color(1, 1, 1, 1.0 if absf(u) < 0.9 else 0.0))
			st.add_vertex(Vector3(w.x, y + 0.05 + d * 0.00012, w.z))
		if rows > 0:
			for e in 4:
				var z := (rows - 1) * 5 + e
				for t in [z, z + 5, z + 1, z + 1, z + 5, z + 6]:
					st.add_index(t)
		rows += 1
	st.generate_normals()
	var g: Dictionary = Look.GROUND[engine.loc]
	var kind: int = {"harbour": 1, "city": 2, "alpine": 3, "jungle": 4}.get(engine.loc, 0)
	road_mat = _shader(Look.ROAD, {"shade_k": Vector3(shade_k.r, shade_k.g, shade_k.b), "detail": M.art("ground"), "stones": M.art("trail"), "tex": M.walls(256 if quality == 0 else 512), "dirt": g.dirt, "pale": g.g2, "kind": kind, "wet": _wetness(), "half_w": half, "neon": 1.0 if neon() else 0.0, "edge": pal.get("edge", Color.CYAN)})
	_masked.append(road_mat)
	_mesh(st.commit(), road_mat, Transform3D.IDENTITY, false)
	if engine.loc == "city":                    # lamps along the kerb
		for i in range(0, spots.size(), 6):
			var p: Vector2 = spots[i]
			var d := p.y + 7.0
			var x := 1200.0 + (p.x - 1200.0) * p.y / d
			if not _free(x, d, 2.0, 7.0):
				continue
			var m := M.new()
			m.rod(Vector3(0, 0, 0), Vector3(0, 7.0, 0), 0.09, M.METAL, Build.DARK, 1.0, 6)
			m.rod(Vector3(0, 7.0, 0), Vector3(0, 7.3, 1.8), 0.06, M.METAL, Build.DARK, 1.0, 4)
			m.box(Vector3(0, 7.2, 1.9), Vector3(0.35, 0.12, 0.8), M.PLAIN, Color("ffe2b0"), 2.0, 0.0, -1, null, "")
			var o := ground(x, d)
			_cast(_mesh(m.mesh(), _walls(), Transform3D(Basis.IDENTITY, o)).mesh, Transform3D(Basis.IDENTITY, o))
			glows.append([o + Vector3(0, 7.1, 1.9), Color("ffd9a0"), 0.4, "spot"])

# ---------- things left standing about ----------

## Cars, crates, reels, fences: nothing of it can be hit, and none of it is red (red things blow up).
func _make_dressing() -> void:
	var m := M.new()
	m.rng.seed = hash(engine.loc)
	var r := m.rng
	if engine.loc == "city":                    # the car park across the street
		for k in 6:
			var d := 88.0 + 22.0 * k
			for i in range(-26, 27):
				var mx := i * 2.8 + 1.4
				var x := 1200.0 + mx * F / d
				if r.randf() > 0.42 or x < -500.0 or x > 2900.0 or not _free(x, d - 2.2, 1.2, 1.5):
					continue
				m.xf = M.at(mx, engine.land.height(x, d), -d, PI * 0.5 * (1.0 if r.randf() < 0.5 else -1.0))
				Build.car(m, [Color("b8bcc2"), Color("2c3440"), Color("e6e6e2"), Color("3f5f86"), Color("6b7a5c"), Color("8c8478"), Color("20242a"), Color("c09a4a")][r.randi() % 8], r.randf() < 0.25)
				_feet.append([mx, d - 3.0, 1.6, 6.0])
	for q in Look.DRESS.get(engine.loc, []):
		var left: int = int(q.n)
		for tries in int(q.n) * 8:
			if left <= 0:
				break
			var d := r.randf_range(q.d[0], q.d[1])
			var x := r.randf_range(-450.0, 2850.0)
			if not _free(x, d, q.half, q.tall) or engine.land.bare(x, d) > 0.5 or _in_water(x, d, 1.2) or (engine.land.sea > -900.0 and d > 590.0) or engine.land.normal(x, d).y < 0.93:
				continue
			left -= 1
			var mx := (x - 1200.0) * d / F
			m.xf = M.at(mx, engine.land.height(x, d) - 0.04, -d, r.randf_range(-q.turn, q.turn))
			Build.thing(m, str(q.what))
			_feet.append([mx, d - float(q.half), float(q.half) + 0.4, float(q.half) * 2.0])
	if engine.loc == "canyon":                  # a length of track under every wagon
		for s in E.LAYOUT.canyon.structures:
			if s.t == "railcar":
				var d := float(s.d)
				m.xf = M.at((float(s.x) - 1200.0) * d / F, engine.stand_y(s), -d)
				for k in 34:
					m.box(Vector3((k - 16.5) * 0.7, -0.05, -1.4), Vector3(0.24, 0.14, 2.5), M.DECK, Color("6a5444"))
				for z in [-0.7, -2.1]:
					m.box(Vector3(0, 0.08, z), Vector3(24.0, 0.13, 0.08), M.METAL, Color("7a6a60"), 1.0)
	if not m.v.is_empty():
		_cast(_mesh(m.mesh(), _walls()).mesh, Transform3D.IDENTITY)
		if neon():
			_wire(m, Vector3.ZERO, pal.edge2)

# ---------- what grows and lies about ----------

var _views: Array = []             # [picture rect, range]: what must stay in plain view
var _feet: Array = []              # [metres right, range, half width, depth]: where buildings stand

func _note_views() -> void:
	_views.clear()
	_feet.clear()
	var lay: Dictionary = E.LAYOUT[engine.loc]
	for p in lay.posts:
		_view(float(p[0]), float(p[1]), float(p[2]), 2.6, 2.3)
	for p in lay.paths:
		var n := int((float(p[1]) - float(p[0])) / 70.0) + 1
		for k in n + 1:
			_view(lerpf(p[0], p[1], float(k) / n), float(p[2]), float(p[3]) if p.size() > 3 else 0.0, 80.0 * float(p[2]) / F, 2.2)
	for i in range(1, lay.road.size()):
		var a: Array = lay.road[i - 1]
		var b: Array = lay.road[i]
		var n := maxi(int(absf(float(b[0]) - float(a[0])) / 90.0), int(absf(float(b[1]) - float(a[1])) / 14.0)) + 1
		for k in n + 1:
			var d := lerpf(a[1], b[1], float(k) / n)
			_view(lerpf(a[0], b[0], float(k) / n), d, 0.0, maxf(100.0 * d / F, 7.0), 3.0)
	for s in lay.structures:
		var d := float(s.d)
		var w := float(s.get("w", 4.0))
		_feet.append([(float(s.x) - 1200.0) * d / F, d, w * 0.5 + 1.5, float(Land.DEEP.get(str(s.t), 4.0)) + 2.0])
		if float(s.get("base", 0.0)) <= 0.0 and not str(s.t) in ["pipes", "trestle", "ship", "pylon", "falls"]:
			_view(float(s.x), d, 0.0, w * 0.85, minf(float(s.h), 12.0))
	for pr in engine.props:
		if pr.kind != "truck":
			_view(float(pr.x), float(pr.d), float(pr.h), 3.0, 1.8)

func _view(x: float, d: float, up: float, w: float, h: float) -> void:
	var u := F / d
	var y: float = engine.y_of({"x": x, "d": d, "h": up}, x)
	_views.append([Rect2(x - w * 0.5 * u, y - h * u, w * u, h * u), d])

## May something this wide (half, metres) and tall stand here? Not in a building, not before anything that must be seen.
func _free(x: float, d: float, half: float, tall: float) -> bool:
	var m := (x - 1200.0) * d / F
	for f in _feet:
		if absf(m - f[0]) < f[2] + half and d > f[1] - 2.0 - half and d < f[1] + f[3] + half:
			return false
	var u := F / d
	var y: float = engine.foot_y(x, d)
	var me := Rect2(x - half * u, y - tall * u, half * 2.0 * u, tall * u)
	for v in _views:
		if v[1] > d - 2.0 and me.intersects(v[0]):
			return false
	return true

func _make_plants() -> void:
	if neon():
		_make_neon_plants()
		return
	var night: float = 0.0
	var mat := Plants.material(night)
	plant_mats.append(mat)
	var g: Dictionary = Look.GROUND[engine.loc]
	var stone := _shader(Look.STONE, {"stones": M.art("trail"), "detail": M.art("ground"), "cover": g.get("cover", g.g1), "much": g.get("moss", 0.4), "wet": _wetness()})
	var thick: float = [0.45, 0.8, 1.0][quality]
	if engine.wx in ["fog"]:
		thick *= 0.9
	for q in Look.SCATTER[engine.loc]:
		var near: Array = []
		var far: Array = []
		var want := int(float(q.n) * thick)
		var tries := want * 5
		_rng.seed = hash("%s%s%d" % [engine.loc, q.what, q.get("seed", 0)])
		var h0: float = q.h[0]
		var h1: float = q.h[1]
		var lo: float = q.get("d", [60.0, 1500.0])[0]
		var hi: float = q.get("d", [60.0, 1500.0])[1]
		var clump := FastNoiseLite.new()
		clump.seed = hash(q.what) % 1000
		clump.frequency = q.get("patch", 0.02)
		while tries > 0 and near.size() + far.size() < want:
			tries -= 1
			var d := lo * pow(hi / lo, pow(_rng.randf(), q.get("far", 1.0)))
			var x := _rng.randf_range(-640.0, 3040.0)
			var mx := (x - 1200.0) * d / F
			if clump.get_noise_2d(mx, d) < float(q.get("thin", -0.1)):
				continue
			var u := absf(x - 1200.0) / 1200.0
			if q.has("sides") and _rng.randf() > smoothstep(float(q.sides) - 0.3, float(q.sides) + 0.15, u) + float(q.get("mid", 0.0)):
				continue
			if engine.land.bare(x, d) > 0.22:
				continue
			var tall := _rng.randf_range(h0, h1)
			var gy: float = engine.land.height(x, d)
			if engine.land.sea > -900.0 and gy < engine.land.sea + 1.0:
				continue
			if _in_water(x, d, 1.12) or engine.land.normal(x, d).y < float(q.get("steep", 0.72)):
				continue
			if tall > 0.7 and not _free(x, d, tall * float(q.get("wide", 0.45)), tall):
				continue
			if tall <= 0.7 and not _free(x, d, 0.5, tall):
				continue
			var k := tall / h1
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(k * _rng.randf_range(0.88, 1.14), k, k * _rng.randf_range(0.88, 1.14)))
			var t := Transform3D(b, Vector3(mx, gy - 0.05 * tall, -d))
			if d < float(q.get("near", 420.0)):
				near.append(t)
			else:
				far.append(t)
		var kinds: int = q.get("kinds", 2)
		for lod in 2:
			var all: Array = near if lod == 0 else far
			for k in kinds:
				var part: Array = []
				for i in range(k, all.size(), kinds):
					part.append(all[i])
				if part.is_empty():
					continue
				var full: float = (1.0 if quality > 0 else 0.6) if lod == 0 else (0.45 if quality > 0 else 0.3)
				var mesh := _plant(str(q.what), 11 + k * 7, h1, q, full)
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = part.size()
				for i in part.size():
					mm.set_instance_transform(i, part[i])
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.material_override = stone if q.what in ["rock", "slab"] else mat
				if quality < 2 or h1 < 1.0:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				stage.add_child(mi)
				if h1 >= 1.0:
					_cast(mm, Transform3D.IDENTITY, not q.what in ["rock", "slab"])

func _in_water(x: float, d: float, k: float) -> bool:
	for w in engine.land.waters:
		if Vector2((x - float(w[0])) / float(w[2]), (d - float(w[1])) / float(w[3])).length() < k:
			return true
	return false

func _plant(what: String, seed_: int, h: float, q: Dictionary, full: float) -> ArrayMesh:
	var leaf: Color = q.get("leaf", Color("3d5a34"))
	var bark: Color = q.get("bark", Color("6b5240"))
	match what:
		"fir": return Plants.fir(seed_, h, h * 0.24, leaf, bark, full, q.get("snow", 0.0))
		"tree": return Plants.tree(seed_, h, leaf, bark, full, q.get("slim", false))
		"bush": return Plants.bush(seed_, h, leaf, full)
		"palm": return Plants.palm(seed_, h, leaf, bark, full)
		"giant": return Plants.giant(seed_, h, leaf, bark, full)
		"broad": return Plants.broad(seed_, h, leaf, full)
		"fern": return Plants.fern(seed_, h, leaf, full)
		"grass": return Plants.grass(seed_, h, 1.0, int(26 * full), leaf, q.get("bloom", null))
		"cactus": return _cactus(seed_, h, leaf)
		"slab": return Plants.rock(seed_, h * 1.5, q.a, q.b, 0.55, 2 if full > 0.5 else 1)
	return Plants.rock(seed_, h * 1.3, q.a, q.b, 0.85, 2 if full > 0.5 else 1)

func _cactus(seed_: int, h: float, col: Color) -> ArrayMesh:
	var m := Plants._new(seed_)
	m.bark(Vector3(0, -0.3, 0), Vector3(0, h, 0), h * 0.075, h * 0.05, col, 8)
	for s in [-1.0, 1.0]:
		var y := h * m.rng.randf_range(0.35, 0.55)
		m.bark(Vector3(0, y, 0), Vector3(s * h * 0.2, y + h * 0.05, 0), h * 0.045, h * 0.045, col, 6)
		m.bark(Vector3(s * h * 0.2, y + h * 0.02, 0), Vector3(s * h * 0.21, y + h * m.rng.randf_range(0.2, 0.36), 0), h * 0.045, h * 0.032, col, 6)
	return m.done()

func _make_neon_plants() -> void:
	var st := PackedVector3Array()
	_rng.seed = 7
	for k in 420:
		var d := 110.0 * pow(13.0, _rng.randf())
		var x := _rng.randf_range(-600.0, 3000.0)
		var h := _rng.randf_range(4.0, 11.0)
		if engine.land.bare(x, d) > 0.2 or not _free(x, d, h * 0.4, h) or _in_water(x, d, 1.1) or (engine.loc == "city" or engine.loc == "harbour"):
			continue
		var o := ground(x, d)
		var top := o + Vector3(0, h, 0)
		var w := h * 0.24
		st.append_array([o + Vector3(-w, h * 0.14, 0), top, top, o + Vector3(w, h * 0.14, 0), o + Vector3(w, h * 0.14, 0), o + Vector3(-w, h * 0.14, 0), o, o + Vector3(0, h * 0.14, 0)])
	if st.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = st
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = pal.edge3
	_mesh(mesh, mat, Transform3D.IDENTITY, false)

func _spots(all: Array, r: float) -> void:
	if all.is_empty():
		return
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2(2, 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = all.size()
	for i in all.size():
		var t: Transform3D = all[i]
		var d := -t.origin.z
		var nrm: Vector3 = engine.land.normal(1200.0 + t.origin.x * F / d, d)
		var k := t.basis.get_scale().y * r
		var side := nrm.cross(Vector3.FORWARD).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(side * k, nrm, side.cross(nrm) * k), t.origin + nrm * (0.1 + 0.04 * float(t.basis.get_scale().y) + d * 0.0002)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _shader(Look.SPOT)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mi)

# ---------- lights at night ----------

func _make_glows() -> void:
	var list: Array = []
	for q in glows:
		var on: bool = _dark > 0.0 or q[3] in ["fire", "blink"]
		if on:
			list.append(q)
	glows = list
	if glows.is_empty():
		glow_mm = null
		return
	glow_mm = MultiMesh.new()
	glow_mm.transform_format = MultiMesh.TRANSFORM_3D
	glow_mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	glow_mm.mesh = quad
	glow_mm.instance_count = glows.size()
	for i in glows.size():
		var q: Array = glows[i]
		var r: float = {"bulb": 5.0, "spot": 5.5, "blink": 6.0, "fire": 1.6, "beam": 6.0, "neon": 2.6}.get(q[3], 4.0) * float(q[2])
		glow_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * r), q[0]))
		glow_mm.set_instance_color(i, Color(q[1] as Color, 1.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = glow_mm
	mi.material_override = _shader(Look.GLOW)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mi)
	if _dark == 0.0 or neon():
		return
	# pools of light on the ground, and a few real lamps where the chip can take them
	var pools: Array = []
	var real := 0
	for q in glows:
		if not q[3] in ["bulb", "spot", "neon", "fire"]:
			continue
		var p: Vector3 = q[0]
		var d := -p.z
		if d > 1100.0 or d < 40.0:
			continue
		var x := 1200.0 + p.x * F / d
		var gy: float = engine.land.height(x, d)
		var up := p.y - gy
		if up > 26.0:
			continue
		pools.append([Vector3(p.x, gy, p.z + 0.6), minf(3.5 + up * 0.9, 16.0) * (1.6 if q[3] == "spot" else 1.0), q[1]])
		if quality > 1 and real < 14 and d < 520.0 and q[3] != "neon":
			real += 1
			var o := OmniLight3D.new()
			o.position = p + Vector3(0, 0, 0.8)
			o.light_color = q[1]
			o.light_energy = 2.4 if q[3] == "spot" else 1.5
			o.omni_range = clampf(up * 2.0 + 5.0, 7.0, 26.0)
			o.omni_attenuation = 1.2
			o.light_specular = 0.2
			stage.add_child(o)
	if pools.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for q in pools:
		var o: Vector3 = q[0]
		var r: float = q[1]
		for a in 5:
			for b in 5:
				var uv := Vector2(a / 4.0, b / 4.0)
				var w := o + Vector3((uv.x - 0.5) * 2.0 * r, 0, (uv.y - 0.5) * 2.0 * r)
				var d := maxf(-w.z, 30.0)
				w.y = engine.land.height(1200.0 + w.x * F / d, d) + 0.10 + d * 0.0003
				st.set_uv(uv)
				st.set_color(q[2])
				st.add_vertex(w)
		for a in 4:
			for b in 4:
				var z := base + a * 5 + b
				for t in [z, z + 5, z + 1, z + 1, z + 5, z + 6]:
					st.add_index(t)
		base += 25
	_mesh(st.commit(), _shader(Look.POOL, {"power": 0.34 if quality > 1 else 0.55}), Transform3D.IDENTITY, false)

# ---------- flying bits: smoke, fire, dust, blood, sparks ----------

const BITS := 420
func _make_bits() -> void:
	bits_mm = MultiMesh.new()
	bits_mm.transform_format = MultiMesh.TRANSFORM_3D
	bits_mm.use_colors = true
	bits_mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	bits_mm.mesh = quad
	bits_mm.instance_count = BITS
	bits_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = bits_mm
	mi.custom_aabb = AABB(Vector3(-2500, -50, -3000), Vector3(5000, 600, 3100))
	var l: Dictionary = Look.light(engine.loc, engine.tod, engine.wx, skin, pal)
	mi.material_override = _shader(Look.BITS, {"air": l.air, "noise_tex": M.art("ground")})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mi)

func bit(p: Vector3, v: Vector3, r: float, grow: float, c: Color, life: float, g: float = 0.0, hot: float = 0.0, hard: float = 0.0, floor_: float = -999.0) -> void:
	if bits.size() >= BITS:
		return
	bits.append({"p": p, "v": v, "r": r, "grow": grow, "c": c, "t": 0.0, "life": life, "g": g, "hot": hot, "hard": hard, "s": randf(), "y": floor_})

## Through the scope: only what the glass shows is drawn (hole = its half width and height, 1 = the whole picture; ZERO = no scope).
var _tube: MeshInstance3D = null
func tube(hole: Vector2) -> void:
	if _tube == null:
		if hole == Vector2.ZERO:
			return
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 64:
			var a := Vector3(cos(TAU * k / 64.0), sin(TAU * k / 64.0), 0)
			var b := Vector3(cos(TAU * (k + 1) / 64.0), sin(TAU * (k + 1) / 64.0), 0)
			for q in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:
				st.set_uv(Vector2(q[1], 0))
				st.add_vertex(q[0])
		_tube = MeshInstance3D.new()
		_tube.mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = M.shader(Look.TUBE)
		mat.render_priority = -128
		_tube.material_override = mat
		_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tube.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
		add_child(_tube)
	_tube.visible = hole != Vector2.ZERO
	if _tube.visible:
		(_tube.material_override as ShaderMaterial).set_shader_parameter("hole", hole)

## Lightning strikes at x = where.x of the picture; where.y says which of its shapes.
func bolt(where: Vector2) -> void:
	if sky_mat != null:
		sky_mat.set_shader_parameter("bolt", where)

## How bright things in the air are here, as the screen shows it.
func fx_air() -> Color:
	var l: Dictionary = Look.light(engine.loc, engine.tod, engine.wx, skin, pal)
	var c: Color = l.air
	return Color(clampf(c.r * 1.1, 0.12, 1.0), clampf(c.g * 1.1, 0.12, 1.0), clampf(c.b * 1.1, 0.12, 1.0))

func _step_bits(dt: float) -> void:
	var w := float(engine.wind) * 0.8 if engine != null else 0.0
	var i := 0
	while i < bits.size():
		var b: Dictionary = bits[i]
		b.t += dt
		if b.t >= b.life:
			bits[i] = bits[-1]
			bits.pop_back()
			continue
		if b.g != 0.0:
			b.v.y -= b.g * dt
		else:
			b.v = (b.v as Vector3).lerp(Vector3(w, maxf(b.v.y, 0.0) * 0.7, 0), minf(1.0, dt * 1.6))
		b.p += b.v * dt
		if b.p.y < b.y:
			b.p.y = b.y
			b.v = Vector3.ZERO
		i += 1
	bits.sort_custom(func(a, b): return a.p.z < b.p.z)
	for k in bits.size():
		var b: Dictionary = bits[k]
		var f: float = b.t / b.life
		bits_mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * (float(b.r) + float(b.grow) * sqrt(f))), b.p))
		var c: Color = b.c
		c.a *= (1.0 - f) * minf(1.0, f * 12.0 + 0.35)
		bits_mm.set_instance_color(k, c)
		bits_mm.set_instance_custom_data(k, Color(b.s, b.hot, b.hard, f))
	bits_mm.visible_instance_count = bits.size()

func effect(kind: String, p: Vector3) -> void:
	var gy: float = p.y - 3.0
	if p.z < -30.0:
		gy = engine.land.height(1200.0 + p.x * F / -p.z, -p.z)
	match kind:
		"mist":
			var c := Color("74090f") if not neon() else Color("ff2bd6")
			for k in 16:
				bit(p + _ball(0.10), _ball(1.4) + Vector3(0, 0.4, -1.8), 0.07, randf_range(0.22, 0.55), Color(c, 0.40), randf_range(0.5, 1.1))
			for k in 26:
				bit(p, _ball(2.6) + Vector3(0, 1.2, -2.6), 0.012 + randf() * 0.014, 0.0, Color(c.darkened(0.25), 1.0), 1.4, 9.8, 0.0, 1.0, gy + 0.03)
		"dust":
			for k in 14:
				bit(p + _ball(0.2), _ball(1.0) + Vector3(0, 0.8, 0.4), 0.14, randf_range(0.5, 1.1), Color(Color("c8b48e") if not neon() else Color("29e6ff"), 0.55), randf_range(0.7, 1.5))
		"puff":
			var g: Dictionary = Look.GROUND[engine.loc]
			var c: Color = (g.get("cover", g.g2) as Color)
			c = Color(c.r, c.g, c.b, 0.7)
			for k in 12:
				bit(p + _ball(0.1), Vector3(randf_range(-0.7, 0.7), randf_range(1.2, 4.2), randf_range(-0.2, 0.9)), 0.12, randf_range(0.35, 0.9), c if not neon() else Color(pal.edge, 0.6), randf_range(0.5, 1.2))
			for k in 12:
				bit(p, Vector3(randf_range(-2, 2), randf_range(2.0, 6.0), randf_range(-0.5, 2.0)), 0.03, 0.0, Color((g.dirt as Color).darkened(0.2), 1.0), 1.1, 9.8, 0.0, 1.0, gy)
		"splash":
			for k in 26:
				bit(p, Vector3(randf_range(-0.9, 0.9), randf_range(3.0, 7.0), randf_range(-0.6, 0.9)), 0.04, 0.0, Color(0.9, 0.95, 1.0, 0.9), 1.3, 9.8, 0.0, 1.0, gy)
			for k in 8:
				bit(p, Vector3(randf_range(-0.4, 0.4), randf_range(1.0, 3.2), 0.2), 0.16, 0.7, Color(0.88, 0.94, 0.98, 0.5), 0.8)
		"spark":
			for k in 22:
				bit(p, _ball(6.0) + Vector3(0, 1.5, 2.0), 0.025, 0.0, Color("ffd68a"), randf_range(0.25, 0.7), 9.8, 1.0, 1.0, gy)
			for k in 5:
				bit(p, _ball(0.8), 0.15, 0.6, Color(0.55, 0.55, 0.55, 0.5), 0.9)
			_light(p, Color("ffd080"), 5.0, 14.0)
		"wood", "stone":
			var c := Color("a8845c") if kind == "wood" else Color("b0aca2")
			for k in 10:
				bit(p, _ball(2.4) + Vector3(0, 1.0, 2.0), 0.03 + randf() * 0.03, 0.0, Color(c, 1.0), 1.0, 9.8, 0.0, 1.0, gy)
			for k in 7:
				bit(p, _ball(0.7) + Vector3(0, 0.3, 0.8), 0.1, 0.55, Color(c.lightened(0.15), 0.6), 0.9)
		"boom":
			for k in 26:
				bit(p + _ball(0.7), _ball(7.0) + Vector3(0, 4.0, 0), 0.7, randf_range(1.6, 3.4), Color(1.0, randf_range(0.42, 0.72), 0.16, 0.95), randf_range(0.35, 0.8), 0.0, 1.0)
			for k in 26:                        # the smoke stands behind the fire and above it
				bit(p + _ball(1.4) + Vector3(0, 0.8, -2.2), _ball(2.6) + Vector3(0, randf_range(3.0, 8.5), -0.5), 0.9, randf_range(2.4, 5.4), Color(0.075, 0.07, 0.066, 0.66), randf_range(1.8, 4.2))
			for k in 18:
				var a := randf() * TAU
				bit(Vector3(p.x, gy + 0.3, p.z), Vector3(cos(a), 0.12, sin(a)) * randf_range(7.0, 15.0), 0.4, 2.4, Color(0.55, 0.5, 0.42, 0.5), randf_range(0.8, 1.7))
			for k in 40:
				bit(p, _ball(11.0) + Vector3(0, 7.0, 0), 0.05 + randf() * 0.09, 0.0, Color(0.06, 0.05, 0.045, 1.0) if k % 3 else Color(1.0, 0.7, 0.3, 1.0), randf_range(1.2, 2.8), 9.8, 0.0 if k % 3 else 1.0, 1.0, gy)
			bit(p + Vector3(0, 0.6, 0.6), Vector3.ZERO, 3.2, 5.0, Color(1.0, 0.93, 0.75, 0.95), 0.16, 0.0, 1.0)
			for k in 16:                        # burning scraps, still falling when the rest is over
				bit(p, _ball(9.0) + Vector3(0, randf_range(8.0, 15.0), 0), 0.05 + randf() * 0.05, 0.0, Color(1.0, 0.62, 0.35, 1.0), randf_range(2.0, 3.6), 7.5, 1.0, 1.0, gy)
			fires.append([p + Vector3(0, 0.6, 0), 1.7, "black", 0.0, 7.0])
			_light(p + Vector3(0, 2, 2), Color("ffb060"), 16.0, 60.0)
			fx.boom(p)
		"flash":
			for k in 3:
				bit(p, Vector3(0, 0, 1.5), 0.16 + k * 0.10, 0.16, Color(1.0, 0.82, 0.45, 1.0), 0.09, 0.0, 1.0)
			_light(p, Color("ffce80"), 3.0, 9.0)

func _ball(r: float) -> Vector3:
	return Vector3(randfn(0, 0.5), randfn(0, 0.5), randfn(0, 0.5)) * r

func _light(p: Vector3, c: Color, e: float, range_: float) -> void:
	flash_light.position = p
	flash_light.light_color = c
	flash_light.light_energy = e
	flash_light.omni_range = range_
	fx.lamp(p, c, e * 0.55, range_, 0.22)

# ---------- people, barrels, trucks ----------

func _clear_people() -> void:
	for id in people:
		people[id].queue_free()
	for b in bodies:
		b.queue_free()
	for id in things:
		things[id].queue_free()
	for n in [_plane, _train]:
		if is_instance_valid(n):
			n.queue_free()
	_plane = null
	_train = null
	people.clear()
	bodies.clear()
	things.clear()
	bits.clear()

## Where someone up on a building really stands: behind its front wall, not before it (the picture cannot tell).
func _stand(tg: Dictionary, foot: Vector2) -> Vector3:
	var d := float(tg.d)
	if float(tg.h) > 0.0:
		if not tg.has("d3"):
			tg["d3"] = d
			for s in E.LAYOUT[engine.loc].structures:
				if absf(float(s.d) - d) < 4.0 and absf(float(s.x) - foot.x) < float(s.get("w", 4.0)) * 0.6 * F / d and str(s.t) in ["block", "containers", "railcar", "warehouse", "chapel", "bunker", "tank", "scaffold", "fort", "stilt", "ship", "trestle"]:
					tg["d3"] = float(s.d) + {"tank": 6.0, "stilt": 1.9, "chapel": 1.1, "trestle": 0.8, "bunker": 1.6}.get(str(s.t), 0.75)
		d = tg.d3
	return at(foot.x, foot.y, d)

func sync(dt: float) -> void:
	if engine == null or stage == null:
		return
	var seen := {}
	for tg in engine.targets:
		var id := int(tg.id)
		seen[id] = true
		if not people.has(id):
			if tg.state == "gone":
				continue
			var s := Soldier.new()
			stage.add_child(s)
			s.set_up(tg, self, id)
			people[id] = s
		var who = people[id]
		if tg.state == "gone" and not who.fallen:
			who.visible = false
			continue
		who.visible = true
		who.follow(tg, _stand(tg, engine.target_pos(tg)), dt)
		var gl := float(tg.get("glint", 0.0))
		if gl > 0.0 and dt > 0.0:               # the sun in a marksman's lens: seen from the hide with the naked eye
			var far := float(tg.d)
			var tw := 0.55 + 0.45 * sin(clock * 23.0)
			bit(who.position + Vector3(0.1, 1.55, 0.5), Vector3.ZERO, far * (0.0016 + 0.0042 * gl) * tw, 0.0, Color(1.0, 0.98, 0.88, 1.0), 0.05, 0.0, 1.0)
	for id in people.keys():
		if not seen.has(id):
			if people[id].fallen and bodies.size() < 10:
				bodies.append(people[id])
			else:
				people[id].queue_free()
			people.erase(id)
	for pr in engine.props:
		_sync_thing(pr, dt)
	_sync_noise(dt)

## The plane that goes over and the train on the canyon bridge, where the rules say they are.
func _sync_noise(dt: float) -> void:
	for kind in ["plane", "train"]:
		if not engine.noises().has(kind):
			continue
		var node: Node3D = _plane if kind == "plane" else _train
		var left: float = engine.noise_state(kind)[0]
		if left <= 0.0:
			if is_instance_valid(node):
				node.visible = false
			continue
		if not is_instance_valid(node):
			node = _make_plane() if kind == "plane" else _make_train()
			if kind == "plane":
				_plane = node
			else:
				_train = node
		node.visible = true
		var k := 1.0 - left / float(E.NOISE[kind].lasts)
		if kind == "plane":
			node.position = at(lerpf(-700.0, 3100.0, k), 390.0 - 50.0 * sin(k * PI), 620.0)
			if dt > 0.0 and fposmod(clock, 0.9) < dt:          # its beacon
				bit(node.position + Vector3(0, -1.2, 1.0), Vector3.ZERO, 1.4, 0.0, Color("ff4030"), 0.12, 0.0, 1.0)
		else:
			var s: Dictionary = E.LAYOUT[engine.loc].structures.filter(func(q): return q.t == "trestle")[0]
			var d := float(s.d)
			node.position = Vector3((float(s.x) - 1200.0) * d / F + lerpf(-105.0, 105.0, k), engine.stand_y(s) + float(s.h), -d)
			if dt > 0.0 and randf() < dt * 12.0:
				bit(node.position + Vector3(17.0, 5.0, 0), Vector3(-4.0, 2.5, 0), 1.0, 4.0, Color(0.7, 0.68, 0.66, 0.45), 2.2)

func _make_plane() -> Node3D:
	var m := M.new()
	var grey := Color("5a6068")
	m.box(Vector3(0, -0.9, 0), Vector3(17.0, 1.8, 1.8), M.METAL, grey, 1.0)
	m.box(Vector3(9.3, -0.6, 0), Vector3(1.8, 1.1, 1.2), M.METAL, grey.darkened(0.3), 1.0)
	m.box(Vector3(1.0, -0.2, 0), Vector3(3.6, 0.25, 22.0), M.METAL, grey.lightened(0.1), 1.0)
	m.box(Vector3(-7.6, 0.6, 0), Vector3(2.0, 3.2, 0.25), M.METAL, grey, 1.0)
	m.box(Vector3(-7.8, 0.1, 0), Vector3(1.8, 0.2, 7.0), M.METAL, grey.lightened(0.1), 1.0)
	for z in [-5.0, 5.0]:
		m.box(Vector3(2.0, -0.9, z), Vector3(2.6, 0.8, 0.8), M.METAL, grey.darkened(0.2), 1.0)
	var n := Node3D.new()
	stage.add_child(n)
	var mi := _mesh(m.mesh(), _walls(), Transform3D.IDENTITY, false)
	stage.remove_child(mi)
	n.add_child(mi)
	n.scale = Vector3.ONE * 1.3
	return n

func _make_train() -> Node3D:
	var m := M.new()
	var cols := [Color("7a3428"), Color("4a5a48"), Color("6a5a44"), Color("4a4e58")]
	m.box(Vector3(14.0, 0.6, 0), Vector3(8.0, 3.0, 2.8), M.METAL, Color("2c2e32"), 1.0)
	m.box(Vector3(11.5, 3.6, 0), Vector3(3.0, 1.2, 2.6), M.METAL, Color("23252a"), 1.0)
	m.box(Vector3(16.5, 3.6, 0), Vector3(0.9, 1.6, 0.9), M.IRON, Color("1c1d20"), 1.0)
	for i in 4:
		var x := 4.0 - i * 9.6
		m.box(Vector3(x, 0.8, 0), Vector3(8.8, 2.8, 2.8), M.CORRU, cols[i])
		m.box(Vector3(x, 3.6, 0), Vector3(9.0, 0.25, 3.0), M.METAL, Build.DARK, 1.0)
	for i in 22:
		m.box(Vector3(17.0 - i * 2.2, 0.0, 1.0), Vector3(1.0, 0.8, 0.4), M.IRON, Color("161719"), 1.0)
	var n := Node3D.new()
	stage.add_child(n)
	var mi := _mesh(m.mesh(), _walls(), Transform3D.IDENTITY, false)
	stage.remove_child(mi)
	n.add_child(mi)
	return n

func _sync_thing(pr: Dictionary, dt: float) -> void:
	var id := int(pr.id)
	if not things.has(id):
		things[id] = _make_thing(pr)
	var n: Node3D = things[id]
	match str(pr.kind):
		"truck":
			var p: Vector2 = engine.truck_pos(pr)
			n.visible = pr.state in ["drive", "burning", "stopped"]
			var a: Array = engine.road_at(float(pr.s) - 2.0)
			var b: Array = engine.road_at(float(pr.s) + 2.0)
			var pa := Vector3((float(a[0]) - 1200.0) * float(a[1]) / F, 0, -float(a[1]))
			var pb := Vector3((float(b[0]) - 1200.0) * float(b[1]) / F, 0, -float(b[1]))
			var run := (pb - pa) * float(pr.dir)
			var face := float(pr.face)
			# kept almost side on: the rules hit it as the picture shows it
			var yaw := clampf(atan2(-run.z * face, absf(run.x) + 0.001), -0.30, 0.30) * face
			var t := Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(face, 1, 1)), at(p.x, p.y, float(pr.d)) + Vector3(0, 0, 0.6))
			if pr.state == "drive":
				t.origin.y += 0.025 * sin(clock * 17.0)
				if randf() < dt * 14.0 and engine.wx != "rain":
					bit(t * Vector3(-3.2, 0.3, -1.2), Vector3(-face * 1.2, 0.6, 0), 0.3, 1.8, Color((Look.GROUND[engine.loc].g2 as Color).lightened(0.1), 0.30), 1.8)
			n.transform = t
			if n.has_meta("shadow"):
				lay_shadow(n, t.origin - Vector3(0, 0, 0.6), p.x, float(pr.d), 0.0)
			if pr.state == "burning" and not n.has_meta("burnt"):
				n.set_meta("burnt", true)
				fires.append([t * Vector3(-1.2, 1.5, -1.2), 1.5, "fire", 0.0])
				fires.append([t * Vector3(-1.2, 2.6, -1.2), 2.4, "black", 0.0])
				(n.get_child(0) as MeshInstance3D).material_override = _charred()
		"bonus":
			if not pr.alive and n.visible and not n.has_meta("hit"):
				n.set_meta("hit", true)
				n.rotation.z = 0.5
			if pr.alive and fposmod(clock + float(pr.id), 3.0) < dt:
				bit(n.position + Vector3(1.0, 0.75, 0.4), Vector3.ZERO, 0.5, 0.5, Color(1, 1, 0.92, 1), 0.3, 0.0, 1.0)
		"site":
			pass                              # the building is already there: this is only its tag
		"siren":
			if not pr.alive and not n.has_meta("hit"):
				n.set_meta("hit", true)
				n.rotation.z = 0.35
			if pr.alive and float(engine.noise_state("siren")[0]) > 0.0 and fposmod(clock, 0.5) < dt:
				bit(n.position + Vector3(0, 4.75, 0.3), Vector3.ZERO, 0.9, 0.2, Color("ff3a20"), 0.22, 0.0, 1.0)
		"dish":
			if not pr.alive and not n.has_meta("hit"):
				n.set_meta("hit", true)
				n.rotation = Vector3(1.2, 0.4, 0.5)
		"gen":
			if pr.alive:
				n.position.y = float(n.get_meta("y")) + (0.012 * sin(clock * 60.0) if engine.gen_on(pr) else 0.0)
				if engine.gen_on(pr) and randf() < dt * 5.0:
					bit(n.position + Vector3(0.5, 1.4, -0.4), Vector3(0.3, 1.0, 0), 0.08, 0.5, Color(0.25, 0.25, 0.27, 0.5), 1.3)
			elif not n.has_meta("hit"):
				n.set_meta("hit", true)
				(n as MeshInstance3D).material_override = _charred()
				fires.append([n.position + Vector3(0, 1.0, -0.4), 0.7, "black", 0.0])
		"search":
			var g: Node3D = n.get_node("Glow")
			if pr.alive:
				g.scale = Vector3.ONE * (0.55 + 3.4 * fx.on_hide)
			elif not n.has_meta("hit"):
				n.set_meta("hit", true)
				g.visible = false
				(n.get_node("Head") as MeshInstance3D).material_override = _charred()
				(n.get_node("Head") as Node3D).rotate_x(0.7)
				fires.append([n.position + Vector3(0, float(pr.h), 0), 0.25, "fire", 0.0, 4.0])
		_:
			if not pr.alive and n.visible:
				n.visible = false
				var m := M.new()                # scorched ground and what is left of it
				for k in 6:
					m.box(Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.6, 0.6)), Vector3(randf_range(0.2, 0.5), 0.12, 0.25), M.IRON, Color("2a2320"), 0.0, randf() * 3.0)
				var mi := _mesh(m.mesh(), _charred(), Transform3D(Basis.IDENTITY, n.position))
				things["left%d" % id] = mi
				fires.append([n.position + Vector3(0, 0.2, 0), 0.6, "fire", 0.0, 9.0])

## The same stuff with no snow or dust on it: what is carried.
func bare_walls() -> ShaderMaterial:
	return _shader(M.WALL, {"tex": M.walls(256 if quality == 0 else 512), "detail": M.art("ground"), "cover": Color(0, 0, 0, 0), "stain": Color.BLACK, "wet": 0.0, "dark": 0.0, "neon": 1.0 if neon() else 0.0})

func wet_at(x: float, d: float) -> bool:
	return d > 0.0 and (_in_water(x, d, 1.0) or (engine.land.sea > -900.0 and engine.land.height(x, d) < engine.land.sea))

func _charred() -> ShaderMaterial:
	return _shader(M.WALL, {"tex": M.walls(256 if quality == 0 else 512), "detail": M.art("ground"), "cover": Color(0.02, 0.018, 0.016, 0.85), "stain": Color.BLACK, "wet": 0.0, "dark": 0.0, "neon": 1.0 if neon() else 0.0, "burnt": 1.0})

func _make_thing(pr: Dictionary) -> Node3D:
	var m := M.new()
	m.rng.seed = int(pr.id)
	var kind := str(pr.kind)
	if kind == "truck":
		var o := Node3D.new()
		stage.add_child(o)
		var col: Color = Look.GROUND[engine.loc].get("army", Color("5d6b48"))
		Build._truck(m, E.TRUCK_L, 2.8, col, false, true)
		if quality < 2 and not neon():
			shade(o, Vector3(0, 0.12, -1.2), Vector2(E.TRUCK_L + 1.6, 5.0))
		m.box(Vector3(-0.4, 0.45, -0.02), Vector3(1.5, 0.8, 0.35), M.PAINTWOOD, Color("d8321e"))        # the fuel tank, red: the rules' weak spot
		m.box(Vector3(-0.4, 1.25, 0.0), Vector3(0.25, 0.1, 0.2), M.METAL, Build.STEEL, 1.0)
		for k in 3:
			m.box(Vector3(-0.85 + k * 0.45, 0.46, 0.0), Vector3(0.18, 0.78, 0.33), M.PAINTWOOD, Color("f0e8d8"))      # striped, as the briefing says
		m.blob(Vector3(2.34, 1.98, 0.0), Vector3(0.26, 0.32, 0.26), M.CLOTH, Color("c09070"), 0.0, 8, 6)    # the driver
		var mi := _mesh(m.mesh(), _walls())
		stage.remove_child(mi)
		o.add_child(mi)
		throw_shadow(o, [mi])
		if neon():
			_wire(m, Vector3.ZERO, pal.edge3)
			var w := stage.get_child(stage.get_child_count() - 1)
			stage.remove_child(w)
			o.add_child(w)
		elif _dark > 0.0:
			var g := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(3.4, 3.4)
			g.mesh = q
			g.material_override = _shader(Look.GLOW1, {"tone": Color("ffe8b0")})
			g.position = Vector3(3.4, 1.1, 0.4)
			o.add_child(g)
		return o
	if kind == "site":
		var none := Node3D.new()
		stage.add_child(none)
		return none
	var p := Vector2(float(pr.x), engine.y_of(pr, float(pr.x)))
	var where := at(p.x, p.y, float(pr.d))
	match kind:
		"dish":
			m.rod(Vector3(0, 0, 0), Vector3(0, 0.6, 0), 0.07, M.METAL, Build.STEEL, 1.0, 6)
			var rings := 5
			for r in rings:                     # a shallow bowl facing us, a little to the side
				for k in 14:
					var a0 := TAU * k / 14.0
					var a1 := TAU * (k + 1) / 14.0
					var r0 := 0.75 * r / rings
					var r1 := 0.75 * (r + 1) / rings
					m.quad(Vector3(cos(a0) * r0, 0.6 + sin(a0) * r0, r0 * r0 * 0.6), Vector3(cos(a0) * r1, 0.6 + sin(a0) * r1, r1 * r1 * 0.6), Vector3(cos(a1) * r1, 0.6 + sin(a1) * r1, r1 * r1 * 0.6), Vector3(cos(a1) * r0, 0.6 + sin(a1) * r0, r0 * r0 * 0.6), M.PAINTWOOD, Color("eceae2"), 0.0, Vector2(1, 1))
			m.rod(Vector3(0.3, 0.2, 0.25), Vector3(0, 0.6, 0.8), 0.025, M.METAL, Build.DARK, 1.0, 4)
			m.box(Vector3(0, 0.52, 0.8), Vector3(0.14, 0.16, 0.14), M.PAINTWOOD, Color("d8321e"))
			where.z += 0.8
		"car":                                  # a can of fuel on the back: the weak spot
			m.box(Vector3(0, 0.5, 0.0), Vector3(0.55, 0.7, 0.3), M.PAINTWOOD, Color("d8321e"))
			m.box(Vector3(0, 0.62, 0.02), Vector3(0.57, 0.1, 0.31), M.PAINTWOOD, Color("f0e8d8"))
			m.box(Vector3(0.14, 1.2, 0.0), Vector3(0.14, 0.12, 0.16), M.METAL, Build.DARK, 1.0)
		"siren":
			m.rod(Vector3(0, 0, 0), Vector3(0, 4.4, 0), 0.09, M.METAL, Build.STEEL, 1.0, 8)
			for side in [-1.0, 1.0]:
				m.rod(Vector3(0.1 * side, 4.1, 0), Vector3(0.62 * side, 4.1, 0), 0.12, M.PAINTWOOD, Color("d8a83a"), 0.0, 10, 0.34)
			m.box(Vector3(0, 4.4, 0), Vector3(0.28, 0.3, 0.28), M.PLAIN, Color("ff3a20"), 1.5)
		"gen":
			m.box(Vector3(0, 0, -0.45), Vector3(1.5, 0.14, 0.95), M.METAL, Build.DARK, 1.0)
			m.box(Vector3(0, 0.14, -0.45), Vector3(1.4, 0.86, 0.85), M.CORRU, Color("d8a83a"))
			m.box(Vector3(-0.35, 0.35, 0.0), Vector3(0.45, 0.4, 0.05), M.PLAIN, Color("16181a"))
			m.box(Vector3(0.4, 0.62, 0.0), Vector3(0.14, 0.1, 0.05), M.PLAIN, Color("40ff50"), 3.0)
			m.cyl(Vector3(0.5, 1.0, -0.5), 0.05, 0.05, 0.35, M.IRON, Build.DARK, 1.0, 6)
			m.rod(Vector3(-0.75, 0.2, -0.3), Vector3(-2.4, 0.02, 0.4), 0.03, M.PLAIN, Build.DARK, 0.0, 4)
		"search":                               # a lamp on a mast; its head turns (red_mist_fx.gd)
			var tall := float(pr.h)
			where = Vector3(where.x, where.y - tall, where.z)
			for s in [-1.0, 1.0]:
				m.rod(Vector3(0.55 * s, 0, 0.3), Vector3(0.12 * s, tall - 0.5, 0), 0.05, M.METAL, Build.STEEL, 1.0, 6)
			m.rod(Vector3(0, 0, -0.6), Vector3(0, tall - 0.5, 0), 0.05, M.METAL, Build.STEEL, 1.0, 6)
			for k in 4:
				var y := 0.7 + k * (tall - 1.4) / 4.0
				var wide := lerpf(0.52, 0.16, y / tall)
				m.rod(Vector3(-wide, y, 0.2), Vector3(wide, y + 0.5, 0.2), 0.025, M.METAL, Build.DARK, 1.0, 4)
			m.box(Vector3(0, tall - 0.55, 0), Vector3(0.5, 0.1, 0.5), M.METAL, Build.DARK, 1.0)
			m.box(Vector3(0.9, 0, -0.2), Vector3(0.7, 0.6, 0.5), M.CORRU, Color("5d6b48"))
		"bonus":
			var uni: Color = Look.GROUND[engine.loc].get("army", Color("5d6b48"))
			m.blob(Vector3(0, 0.0, -0.5), Vector3(3.0, 0.8, 1.6), M.RUBBLE, Look.GROUND[engine.loc].rock1, 0.0, 9, 6)
			m.blob(Vector3(-0.15, 0.46, -0.1), Vector3(1.4, 0.34, 0.5), M.CLOTH, uni, 0.0, 9, 5)
			m.blob(Vector3(0.58, 0.64, -0.1), Vector3(0.28, 0.28, 0.28), M.CLOTH, Color("c09070"), 0.0, 8, 6)
			m.blob(Vector3(0.56, 0.74, -0.1), Vector3(0.34, 0.18, 0.34), M.CLOTH, uni.darkened(0.3), 0.0, 8, 5)
			m.rod(Vector3(0.7, 0.62, 0.05), Vector3(1.3, 0.68, 0.2), 0.05, M.METAL, Build.DARK, 1.0, 6)
		_:
			if pr.get("gas", false):            # a cage of gas bottles
				for k in 3:
					m.cyl(Vector3((k - 1) * 0.32, 0, 0), 0.15, 0.15, 0.95, M.METAL, Color("d8762a"), 1.0, 10)
					m.cyl(Vector3((k - 1) * 0.32, 0.95, 0), 0.15, 0.05, 0.12, M.METAL, Color("d8762a"), 1.0, 10)
			else:
				for q in [[0.0, 0.0], [-0.62, -0.25], [0.55, -0.35]]:
					m.cyl(Vector3(q[0], 0, q[1]), 0.29, 0.29, 0.88, M.METAL, Color("c8301e"), 0.0, 14, true, Color("8a2418"))
					for y in [0.28, 0.58]:
						m.cyl(Vector3(q[0], y, q[1]), 0.305, 0.305, 0.05, M.METAL, Color("a82818"), 0.0, 14, false)
					m.cyl(Vector3(q[0], 0.36, q[1]), 0.297, 0.297, 0.18, M.PAINTWOOD, Color("f0c030"), 0.0, 14, false)
	var mi := _mesh(m.mesh(), _walls(), Transform3D(Basis.IDENTITY, where))
	mi.set_meta("y", where.y)
	if kind == "search":
		var h := M.new()
		h.rod(Vector3(0, 0, 0.30), Vector3(0, 0, -0.25), 0.34, M.METAL, Color("4a5148"), 1.0, 16, 0.42)
		h.rod(Vector3(0, 0, -0.25), Vector3(0, 0, -0.28), 0.38, M.PLAIN, Color("fff6e0") if pr.alive else Color("20242a"), 2.0 if pr.alive else 0.0, 16)
		for s in [-1.0, 1.0]:
			h.box(Vector3(0.45 * s, -0.5, 0), Vector3(0.06, 0.6, 0.1), M.METAL, Build.DARK, 1.0)
		var head := MeshInstance3D.new()
		head.name = "Head"
		head.mesh = h.mesh()
		head.material_override = _walls()
		head.position = Vector3(0, float(pr.h), 0)
		mi.add_child(head)
		var g := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(9, 9)
		g.name = "Glow"
		g.mesh = q
		g.material_override = _shader(Look.GLOW1, {"tone": Color("e6eeff")})
		g.position = Vector3(0, float(pr.h), 0.7)
		mi.add_child(g)
	if kind != "dish" and throw_shadow(mi, [mi]) != null:
		lay_shadow(mi, where, float(pr.x), float(pr.d), float(pr.h) if kind != "search" else 0.0)
	if neon():
		_wire(m, where, pal.edge3 if kind != "drum" else Color("ff6a2a"))
		var w := stage.get_child(stage.get_child_count() - 1)
		stage.remove_child(w)
		w.position = Vector3.ZERO
		mi.add_child(w)
	return mi

# ---------- every frame ----------

func tick(dt: float, flash: float) -> void:
	if engine == null or stage == null:
		return
	clock += dt
	var wind := float(engine.wind)
	sky_mat.set_shader_parameter("clock", clock)
	sky_mat.set_shader_parameter("wind", wind)
	sky_mat.set_shader_parameter("flash", flash)
	for m in plant_mats:
		m.set_shader_parameter("wind", 0.5 + absf(wind) * 0.38)
	for q in pumps:
		var a: float = clock * 1.1 + float(q[3])
		(q[0] as Node3D).basis = (q[2] as Basis) * Basis(Vector3.BACK, sin(a) * 0.24)
		(q[1] as Node3D).basis = (q[2] as Basis) * Basis(Vector3.BACK, -a)
	if fx != null:
		fx.tick(dt, flash)
	flash_light.light_energy = move_toward(flash_light.light_energy, 0.0, dt * (flash_light.light_energy * 9.0 + 2.0))
	if flash > 0.01:
		fill.light_energy = lerpf(float(fill.get_meta("e", fill.light_energy)), 2.2, flash)
	for f in fires.duplicate():
		if f.size() > 4:
			f[4] -= dt
			if f[4] <= 0.0:
				fires.erase(f)
				continue
		f[3] -= dt
		if f[3] > 0.0:
			continue
		var p: Vector3 = f[0]
		var s: float = f[1]
		match str(f[2]):
			"smoke":
				f[3] = 0.32
				bit(p, Vector3(wind * 0.3, 1.1 + s * 0.5, 0), 0.22 * s + 0.1, 1.5 * s + 0.5, Color(0.72, 0.72, 0.74, 0.30), 4.2)
			"black":
				f[3] = 0.16
				bit(p + _ball(0.3 * s), Vector3(wind * 0.4, 2.2, 0), 0.4 * s, 2.0 * s, Color(0.07, 0.065, 0.06, 0.62), 3.4)
			"fire":
				f[3] = 0.055
				bit(p + _ball(0.22 * s), Vector3(wind * 0.35, 2.4 * sqrt(s), 0), 0.42 * s, -0.24 * s, Color(1.0, randf_range(0.42, 0.72), 0.14, 0.9), 0.55, 0.0, 1.0)
				if randf() < 0.18:              # a spark goes up with the smoke
					bit(p + _ball(0.3 * s), Vector3(wind * 0.5 + randf_range(-0.6, 0.6), randf_range(2.5, 4.5), 0), 0.03 + 0.02 * s, 0.0, Color(1.0, 0.65, 0.32, 1.0), randf_range(0.8, 1.9), -0.4, 1.0, 1.0)
			"spray":
				f[3] = 0.12
				bit(p + Vector3(randf_range(-4, 4), 0, 0), Vector3(randf_range(-1, 1), 1.6, 1.0), 0.7, 2.6, Color(0.85, 0.92, 0.95, 0.22), 2.2)
	if glow_mm != null:
		for i in glows.size():
			var q: Array = glows[i]
			var k := 1.0
			match str(q[3]):
				"blink":
					k = 1.0 if fposmod(clock * 0.7 + i * 0.37, 1.0) < 0.35 else 0.05
				"fire":
					k = 0.75 + 0.25 * sin(clock * 13.0 + i) * sin(clock * 7.3)
				"beam":
					k = 0.35 + 1.6 * pow(maxf(cos(clock * 0.8), 0.0), 14.0)
				"neon":                         # a sign with a bad contact
					k = 0.25 if i % 3 == 0 and fposmod(clock + i * 1.7, 5.0) < 0.9 and fposmod(sin(floor(clock * 14.0) + i) * 43.7, 1.0) < 0.5 else 1.0
				_:
					continue
			glow_mm.set_instance_color(i, Color((q[1] as Color) * k, 1.0))
	_step_bits(dt)

## The camera at the hide, cut to what the picture shows: `mid` = the picture's point in the middle, `sc` = pixels per
## picture unit, `px` = the view's size in pixels.
func aim(mid: Vector2, sc: float, px: Vector2) -> void:
	chasing = false
	if engine == null or stage == null:
		return
	var h := px.y / sc
	var half := px * 0.5 / sc
	# nothing nearer than the ground at the lower edge can be in the picture, but the tops of what stands there can
	var near := 26.0
	var far_seen := 1500.0
	if h < 700.0 and quality > 1:           # only the shadows need to know (it costs 2 ms on a slow PC)
		var low := 9999.0
		var high := 100.0
		for k in 3:
			var x := mid.x + (k - 1) * half.x
			var g: float = engine.land.seen_at(x, mid.y + half.y, 40.0, 1600.0)
			low = minf(low, g if g > 0.0 else 1600.0)
			var g2: float = engine.land.seen_at(x, mid.y - half.y, 40.0, 1600.0)
			high = maxf(high, g2 if g2 > 0.0 else 1600.0)
		near = low * 0.9
		for s in E.LAYOUT[engine.loc].structures:
			var d := float(s.d)
			if d < near:
				var w := (float(s.get("w", 4.0)) * (3.0 if s.t == "crane" else 1.0) + 4.0) * F / d * 0.5
				if absf(float(s.x) - mid.x) < w + half.x:
					near = d
		near = clampf(near * 0.8, 26.0, 1000.0)
		far_seen = high
	var qn := pow(1.25, floorf(log(near) / log(1.25)))
	var qf := pow(1.25, ceilf(log(far_seen + 30.0) / log(1.25)))
	_squash(0.0)
	cam.transform = Transform3D(Basis.IDENTITY, EYE)
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.near = qn
	cam.far = 9000.0
	cam.size = h * qn / F
	cam.frustum_offset = Vector2((mid.x - 1200.0) * qn / F, (470.0 - mid.y) * qn / F)
	if qf != _shadow_far:
		_shadow_far = qf
		sun.directional_shadow_max_distance = minf(qf, 1100.0)

## Behind a bullet: k 0..1 along its way from the hide to `to`; `after` = seconds since it struck.
func chase(k: float, to: Vector3, after: float) -> void:
	chasing = true
	_squash(0.6)
	var from := EYE + Vector3(0.0, -0.4, -1.0)
	var way := to - from
	var ln := way.length()
	var dir := way / ln
	var side := dir.cross(Vector3.UP).normalized()
	var arc := sin(k * PI) * ln * 0.012
	var p := from + way * k + Vector3(0, arc, 0)
	if bullet == null or not is_instance_valid(bullet):
		bullet = _make_bullet()
	bullet.visible = after <= 0.0
	bullet.transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.BACK, clock * 50.0), p)
	var back := lerpf(1.5, 2.4, smoothstep(0.0, 0.25, k))
	var eye := p - dir * back + side * lerpf(0.25, 0.7, k) + Vector3(0, 0.34, 0)
	var look := p + dir * 9.0
	if k > 0.82 or after > 0.0:                 # it peels off and watches
		var q := smoothstep(0.82, 1.0, k)
		var stand := to - dir * 7.5 + side * (2.6 + after * 0.7) + Vector3(0, 0.9 + after * 0.15, 0)
		eye = eye.lerp(stand, q)
		look = look.lerp(to + Vector3(0, -0.25 * minf(after, 1.0), 0), q)
	if eye.z < -40.0:
		var d := -eye.z
		eye.y = maxf(eye.y, engine.land.height(1200.0 + eye.x * F / d, d) + 0.7)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = lerpf(46.0, 34.0, k)
	cam.near = 0.12
	cam.far = 9000.0
	cam.look_at_from_position(eye, look, Vector3.UP)
	if _shadow_far != 120.0:
		_shadow_far = 120.0
		sun.directional_shadow_max_distance = 120.0

var _squashed := -1.0
func _squash(k: float) -> void:
	if k == _squashed or land_mat == null:
		return
	_squashed = k
	for m in [land_mat, road_mat]:
		m.set_shader_parameter("squash", k)

func chase_over() -> void:
	chasing = false
	if bullet != null and is_instance_valid(bullet):
		bullet.visible = false

func _make_bullet() -> Node3D:
	var m := M.new()
	m.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	m.cyl(Vector3(0, -0.10, 0), 0.028, 0.034, 0.02, M.METAL, Color("c8863c"), 1.0, 14)
	m.cyl(Vector3(0, -0.08, 0), 0.034, 0.034, 0.09, M.METAL, Color("d89a48"), 1.0, 14, false)
	m.cyl(Vector3(0, 0.01, 0), 0.034, 0.024, 0.06, M.METAL, Color("d89a48"), 1.0, 14, false)
	m.cyl(Vector3(0, 0.07, 0), 0.024, 0.004, 0.06, M.METAL, Color("e8b060"), 1.0, 14, false)
	var o := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = m.mesh()
	mi.material_override = _shader(M.WALL, {"tex": M.walls(256 if quality == 0 else 512), "detail": M.art("ground"), "cover": Color(1, 1, 1, 0)})
	o.add_child(mi)
	var trail := MeshInstance3D.new()           # the air it leaves disturbed
	var t := CylinderMesh.new()
	t.top_radius = 0.03
	t.bottom_radius = 0.26
	t.height = 3.0
	t.cap_top = false
	t.cap_bottom = false
	trail.mesh = t
	trail.rotation.x = -PI * 0.5
	trail.position.z = 1.55
	trail.material_override = _shader(Look.WAKE)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.add_child(trail)
	add_child(o)
	return o

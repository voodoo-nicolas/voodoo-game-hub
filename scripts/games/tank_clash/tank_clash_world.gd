extends Node3D

## Tank Clash 3D arena (2026-11-30, graphics pass 2026-12-30): the camera (behind your tank while you aim,
## chasing the shell, then holding where it lands), light, the two tanks and their paint, the shell, the aim guide,
## the drone. What it all looks like is in three files next to this one, all made in code, no model files:
## tc_land.gd (valley, scenery, sky), tc_tank.gd (the tank), tc_fx.gd (fire, smoke, craters).
## Pictures to compare: python tools/look_tc.py <name>.

const Land = preload("res://scripts/games/tank_clash/tc_land.gd")
const Tank = preload("res://scripts/games/tank_clash/tc_tank.gd")
const Fx = preload("res://scripts/games/tank_clash/tc_fx.gd")

## A place per map style, and "voodoo" = the neon night. `sun_at` = [height, direction] in degrees (0 = straight
## ahead of tank 0, + = to its left). `trees`: 0 oak, 1 poplar, 2 pine. `peaks` / `hills`: how high, in metres.
const MOODS := [
	{   # 0 open valley: farmland on a summer morning
		"top": Color("2f74c8"), "horizon": Color("bcdcee"), "ground": Color("6b8a4a"), "fog": Color("bcd6e2"), "fog_d": 0.0016,
		"sun": Color("fff0d2"), "sun_at": [40.0, 62.0], "sun_e": 1.55, "ambient": 0.62, "cloud": 0.62, "stars": 0.0,
		"grass": Color("5b7a38"), "grass_b": Color("76893f"), "dry": Color("a89c58"), "dirt": Color("8a6a44"), "rock": Color("8f8a7c"), "moss": Color("6f8a3c"), "mossy": 0.9,
		"crop_a": Color("d2b04c"), "crop_b": Color("4d7a30"), "fields": 1.0, "flowers": [Color("e0301e"), Color("f4f0e4"), Color("5a78e0")], "grass_tall": 1.0, "stones": 150,
		"trees": [0, 0, 0, 1], "yard_tree": 1, "leaf": [Color("587c34"), Color("6a8a3a"), Color("4a6e36")], "pine": Color("3f6638"), "woods": 0.22, "tree_light": 1.0, "tree_sky": Color("a8c8e0"),
		"hills": 24.0, "peaks": 62.0, "snow": 2.0, "peak_lit": Color("8ea898"), "peak_shade": Color("6888a0"),
		"wall": Color("e6dcc6"), "roof": Color("b0492e"), "wood": Color("7d6248"), "mill": true, "litter": "bales", "windows": 0.0, "plume": Color("6a6a70"), "mist": 0.0, "smoke_light": 1.0,
		"motes": Color(1.0, 0.98, 0.85, 0.5)},
	{   # 1 rocks in the valley: a dry golden steppe, the sun low ahead
		"top": Color("4a78b4"), "horizon": Color("f4d2a0"), "ground": Color("8a7a4a"), "fog": Color("ecd0a6"), "fog_d": 0.0022,
		"sun": Color("ffcf8a"), "sun_at": [21.0, 48.0], "sun_e": 1.75, "ambient": 0.6, "cloud": 0.4, "stars": 0.0,
		"grass": Color("a8924a"), "grass_b": Color("8d8a44"), "dry": Color("d2b266"), "dirt": Color("ab7a4a"), "rock": Color("b98458"), "moss": Color("a8924a"), "mossy": 0.25,
		"crop_a": Color("d8b45a"), "crop_b": Color("9a8a40"), "fields": 0.0, "flowers": [Color("f0a828"), Color("d86a3a")], "grass_tall": 1.15, "stones": 320,
		"trees": [0, 1], "yard_tree": 1, "leaf": [Color("8a8a3c"), Color("9a8638"), Color("76803a")], "pine": Color("5c6e38"), "woods": 0.02, "tree_light": 1.12, "tree_sky": Color("c8c0c0"),
		"hills": 17.0, "peaks": 74.0, "snow": 2.0, "peak_lit": Color("d8946a"), "peak_shade": Color("8a6480"),
		"wall": Color("dcbc8e"), "roof": Color("a8643c"), "wood": Color("80603e"), "mill": false, "litter": "bales", "windows": 0.0, "plume": Color("7c6458"), "mist": 0.0, "smoke_light": 1.05,
		"motes": Color(1.0, 0.86, 0.55, 0.6)},
	{   # 2 a ridge to fire over: pine highlands, the last light
		"top": Color("35528c"), "horizon": Color("f5c39c"), "ground": Color("5a6a3a"), "fog": Color("c9b8c4"), "fog_d": 0.0021,
		"sun": Color("ffc48c"), "sun_at": [20.0, -56.0], "sun_e": 1.85, "ambient": 0.95, "cloud": 0.66, "stars": 0.0,
		"grass": Color("567a3c"), "grass_b": Color("728244"), "dry": Color("9c8a48"), "dirt": Color("6c5644"), "rock": Color("7d7a7c"), "moss": Color("5f7434"), "mossy": 1.0,
		"crop_a": Color("a88a44"), "crop_b": Color("5a6e34"), "fields": 0.0, "flowers": [Color("a45ad0"), Color("e8d8f0")], "grass_tall": 0.95, "stones": 260,
		"trees": [2, 2, 2, 0], "yard_tree": 2, "leaf": [Color("c07a2c"), Color("a8642a"), Color("8a7a30")], "pine": Color("40603c"), "woods": 0.5, "tree_light": 1.05, "tree_sky": Color("a8a4c4"),
		"hills": 30.0, "peaks": 118.0, "snow": 0.52, "peak_lit": Color("b08a82"), "peak_shade": Color("4c5480"),
		"wall": Color("8a6a4c"), "roof": Color("5a5254"), "wood": Color("6a4e38"), "mill": false, "litter": "logs", "windows": 2.6, "plume": Color("5c4a50"), "mist": 0.42, "smoke_light": 1.0,
		"motes": Color(1.0, 0.7, 0.35, 0.65)},
]
const NIGHT := {
	"top": Color("05020f"), "horizon": Color("44186a"), "ground": Color("120a1c"), "fog": Color("2c1048"), "fog_d": 0.0032,
	"sun": Color("b79aff"), "sun_at": [27.0, -30.0], "sun_e": 0.85, "ambient": 0.95, "cloud": 0.42, "stars": 1.0,
	"grass": Color("1e1238"), "grass_b": Color("2a1650"), "dry": Color("341a52"), "dirt": Color("2c1440"), "rock": Color("4a3864"), "moss": Color("241448"), "mossy": 0.6,
	"crop_a": Color("2a1650"), "crop_b": Color("1e1238"), "fields": 0.0, "flowers": [Color("ff2bd6"), Color("29d8ff")], "grass_tall": 1.0, "stones": 220,
	"trees": [2, 0, 2], "yard_tree": 1, "leaf": [Color("3a1a6a"), Color("2a1c70"), Color("4a1a5e")], "pine": Color("2a1858"), "woods": 0.3, "tree_light": 1.0, "tree_sky": Color("5a3a9a"),
	"hills": 26.0, "peaks": 104.0, "snow": 0.62, "peak_lit": Color("6a3aa8"), "peak_shade": Color("180c34"),
	"wall": Color("3a2a58"), "roof": Color("1c1030"), "wood": Color("2a1c40"), "mill": true, "litter": "logs", "windows": 3.2, "plume": Color("2c1450"), "mist": 0.4, "smoke_light": 0.55,
	"motes": Color(0.3, 1.0, 0.75, 0.9)}
const TANK_COLORS := [Color("4a6a3a"), Color("8a4a3a")]
const TANK_TRIM := [Color("3d8bff"), Color("e8333f")]
## Tank paints (Shop, 2026-11-30): body, trim. 0 and 1 are the old player / enemy colours
## (free); the rest are bought in the Shop. Indexes are saved: only ever add at the end.
const PAINTS := [
	{"id": "olive", "name": "Olive Drab", "body": Color("4a6a3a"), "trim": Color("3d8bff"), "cost": 0},
	{"id": "rust", "name": "Rust Red", "body": Color("8a4a3a"), "trim": Color("e8333f"), "cost": 0},
	{"id": "sand", "name": "Desert Sand", "body": Color("b8a070"), "trim": Color("ff8a2a"), "cost": 40},
	{"id": "arctic", "name": "Arctic White", "body": Color("d8e0e6"), "trim": Color("3ab0ff"), "cost": 40},
	{"id": "navy", "name": "Navy Blue", "body": Color("2a3e66"), "trim": Color("ffd23a"), "cost": 60},
	{"id": "black", "name": "Midnight", "body": Color("22232a"), "trim": Color("ff3a5a"), "cost": 80},
	{"id": "forest", "name": "Forest Camo", "body": Color("2f4a2a"), "trim": Color("b6e05a"), "cost": 80},
	{"id": "pink", "name": "Bubblegum", "body": Color("e07aa8"), "trim": Color("ffffff"), "cost": 100},
	{"id": "gold", "name": "Gold Plate", "body": Color("c89a2a"), "trim": Color("2a1a0a"), "cost": 200},
	{"id": "chrome", "name": "Chrome", "body": Color("a8b0b8"), "trim": Color("8a3aff"), "cost": 300},
]

static func paint(i: int) -> Dictionary:
	return PAINTS[clampi(i, 0, PAINTS.size() - 1)]

## Graffiti (Shop, owner 2026-12-01): a tag sprayed on both sides of the hull. 0 = none.
## Indexes are saved: only ever add at the end.
const GRAFFITI := [
	{"id": "none", "name": "No graffiti", "text": "", "color": Color.WHITE, "cost": 0},
	{"id": "boom", "name": "BOOM", "text": "BOOM", "color": Color("ffd23a"), "cost": 40},
	{"id": "ace", "name": "ACE", "text": "ACE", "color": Color("ffffff"), "cost": 40},
	{"id": "kaboom", "name": "KABOOM!", "text": "KABOOM!", "color": Color("ff5a3a"), "cost": 60},
	{"id": "nofear", "name": "NO FEAR", "text": "NO FEAR", "color": Color("3ae0ff"), "cost": 80},
	{"id": "lucky", "name": "LUCKY 13", "text": "LUCKY 13", "color": Color("7aff5a"), "cost": 80},
	{"id": "hotshot", "name": "HOT SHOT", "text": "HOT SHOT", "color": Color("ff8a2a"), "cost": 100},
	{"id": "bertha", "name": "BIG BERTHA", "text": "BIG BERTHA", "color": Color("ff7ad8"), "cost": 120},
	{"id": "rampage", "name": "RAMPAGE", "text": "RAMPAGE", "color": Color("ff2a4a"), "cost": 150},
]
## Flags (Shop, owner 2026-12-01): on a pole at the back. Made-up designs, no real
## countries. "kind": "h" stripes across, "v" stripes up, "check" chequered. 0 = none.
const FLAGS := [
	{"id": "none", "name": "No flag", "kind": "", "cols": [], "cost": 0},
	{"id": "sunrise", "name": "Sunrise", "kind": "h", "cols": [Color("ffd23a"), Color("ff8a2a"), Color("e8333f")], "cost": 40},
	{"id": "ocean", "name": "Ocean", "kind": "h", "cols": [Color("9ad8ff"), Color("3d8bff"), Color("1a3a8a")], "cost": 40},
	{"id": "jungle", "name": "Jungle", "kind": "v", "cols": [Color("1d5a2a"), Color("7aca4a"), Color("1d5a2a")], "cost": 60},
	{"id": "ice", "name": "Ice", "kind": "v", "cols": [Color("ffffff"), Color("6ae0ff"), Color("ffffff")], "cost": 60},
	{"id": "royal", "name": "Royal", "kind": "v", "cols": [Color("5a2a9a"), Color("ffc24a"), Color("5a2a9a")], "cost": 80},
	{"id": "fire", "name": "Fire", "kind": "h", "cols": [Color("ffe04a"), Color("ff6a1a"), Color("b0101a")], "cost": 80},
	{"id": "checker", "name": "Chequered", "kind": "check", "cols": [Color("111111"), Color("ffffff")], "cost": 100},
	{"id": "pirate", "name": "Pirate Black", "kind": "h", "cols": [Color("111111"), Color("f0f0f0"), Color("111111")], "cost": 150},
]

static func graffiti(i: int) -> Dictionary:
	return GRAFFITI[clampi(i, 0, GRAFFITI.size() - 1)]

static func flag(i: int) -> Dictionary:
	return FLAGS[clampi(i, 0, FLAGS.size() - 1)]

var engine
var voodoo := false
var mood: Dictionary = MOODS[0]
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var land: Land
var fx: Fx
var level: Node3D              # the valley
var tanks3d: Node3D            # the two tanks
var tank_nodes: Array = []     # per tank: Tank.build()'s parts + "flare", "smoke", "fire", "exhaust", "gone"
var shell_node: Node3D
var trail_mesh := ImmediateMesh.new()
var trail: MeshInstance3D
var trail_pts: Array = []      # the last shell's way; its smoke hangs on after it burst
var trail_t := 9.0             # seconds since it burst
var guide_mesh := ImmediateMesh.new()
var ring_mesh := ImmediateMesh.new()     # the landing ring: also seen over a rise in the ground
var guide: MeshInstance3D
var motes: CPUParticles3D
var cam: Camera3D
var cam_pos := Vector3(0, 4, -6)
var cam_look := Vector3(0, 1, 10)
var chase_p := Vector3.ZERO
var chase_dir := Vector3.ZERO
var shake := 0.0
var recoil := [0.0, 0.0]
var weak := is_weak()
var _time := 0.0
var _built := ""               # what the valley was last built from: a new paint does not need a new valley
var drone_node: Node3D
var drone_from := Vector3.ZERO
var drone_to := Vector3.ZERO
var drone_t := -1.0            # 0..DRONE_TIME while a drone flies, else -1
const DRONE_TIME := 1.5

## Intel's small graphics chips (the owner's PC). HUB_FULL_3D=1 shows the full picture there.
static func is_weak() -> bool:
	if OS.get_environment("HUB_FULL_3D") == "1":
		return false
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

## Older Adreno drivers (Adreno 618 / Galaxy A52, 2020) lose the Vulkan device over glow and MSAA.
static func old_adreno() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Adreno" in gpu and gpu.to_int() < 700

## How finely the 3D picture is drawn in a view of `px` pixels (the HUD stays sharp): weak chips get half a
## million dots, stretched to fit; everyone else a cap only screens past 1440p reach.
static func fine(px: Vector2) -> float:
	var most := 500000.0 if is_weak() else 3700000.0
	return clampf(sqrt(most / maxf(px.x * px.y, 1.0)), 0.45, 1.0)

func setup(p_engine, p_voodoo: bool) -> void:
	engine = p_engine
	voodoo = p_voodoo
	land = Land.new()
	land.few = weak or old_adreno()
	_make_env()
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 700.0
	add_child(cam)
	cam.make_current()
	fx = Fx.new()
	add_child(fx)
	fx.setup(land)
	trail = _imm(trail_mesh)
	guide = _imm(guide_mesh)
	var over := _imm(ring_mesh)
	over.material_override = over.material_override.duplicate()
	(over.material_override as BaseMaterial3D).no_depth_test = true
	motes = _make_motes()
	add_child(motes)
	rebuild()

func _imm(m: ImmediateMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.disable_fog = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _make_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = land.mat(Land.SKY)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	env.glow_enabled = not old_adreno() and not weak
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.25   # only real lights glow, not the bright grass
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	# More contrast and colour (owner 2026-12-09: "more contrast was needed").
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.06
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = not land.few   # weak chips: tc_land.gd draws the tanks' shadows into the ground
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0   # trees far off have their shade in the ground's colour
	sun.shadow_blur = 1.4
	sun.shadow_normal_bias = 1.2
	add_child(sun)

func set_voodoo(on: bool) -> void:
	voodoo = on
	rebuild()

## Dust, seeds or sparks drifting in front of the camera.
func _make_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18 if weak else 34
	p.lifetime = 7.0
	p.preprocess = 6.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 3.5, 9)
	p.direction = Vector3(1, 0.1, 0.2)
	p.spread = 60.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.7
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.045, 0.045)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = fx._soft
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Builds the valley and the tanks for the engine's map (new fight / skin change); with the same map and
## look as before only the tanks (a new paint from the Shop).
func rebuild() -> void:
	var key := str([engine.seed_, engine.style, engine.hills, engine.blocks, voodoo])
	if key != _built:
		_built = key
		mood = NIGHT if voodoo else MOODS[clampi(int(engine.style), 0, MOODS.size() - 1)]
		land.set_mood(mood, voodoo)
		fx.skull = voodoo
		fx.clear()
		trail_pts = []
		for e in [["top_color", "top"], ["horizon_color", "horizon"], ["ground_color", "ground"], ["sun_color", "sun"], ["cloud_cover", "cloud"], ["stars", "stars"]]:
			sky_mat.set_shader_parameter(e[0], mood[e[1]])
		env.fog_light_color = mood.fog
		env.fog_density = mood.fog_d
		env.fog_sun_scatter = 0.12
		env.ambient_light_energy = mood.ambient
		sun.light_color = mood.sun
		sun.light_energy = mood.sun_e
		sun.look_at_from_position(Vector3.ZERO, -land.to_sun(), Vector3.UP)
		(motes.mesh as QuadMesh).material.albedo_color = mood.motes
		if level:
			level.queue_free()
		level = Node3D.new()
		add_child(level)
		land.build(level, engine)
		var fresh := trail.material_override as Material
		trail.material_override = land.mat(Fx.TRAIL) if fresh != null else fresh
	_build_tanks()
	_build_shell()
	_build_drone()

func _build_tanks() -> void:
	if tanks3d:
		tanks3d.queue_free()
	tanks3d = Node3D.new()
	add_child(tanks3d)
	tank_nodes.clear()
	for i in 2:
		var pt := paint(int(engine.tanks[i].get("paint", i))).duplicate()
		if voodoo:
			pt.body = Color("1c1236")
			pt.trim = Color("39ff88") if i == 0 else Color("ff2bd6")
		var t: Dictionary = Tank.build(land, engine, pt, 1.7 + i * 5.1)
		var root: Node3D = t.root
		tanks3d.add_child(root)
		root.position = engine.base(i)
		var fw: Vector3 = engine.forward(i)
		root.rotation.y = atan2(fw.x, fw.z)
		var hl: Vector3 = engine.HULL
		var gf := graffiti(int(engine.tanks[i].get("graffiti", 0)))
		if str(gf.text) != "":
			for sx in [-1.0, 1.0]:
				var l := Label3D.new()   # sprayed on the hull side, read from outside
				l.text = TranslationServer.translate(str(gf.text))
				l.font_size = 64
				l.pixel_size = minf(0.0034, 1.45 / maxf(1.0, 46.0 * l.text.length()))
				l.outline_size = 14
				l.modulate = gf.color if not voodoo else Color("39ff88")
				l.outline_modulate = Color(0, 0, 0, 0.85)
				l.position = Vector3(sx * 1.375, engine.TRACK_H + 0.4, -0.5)
				l.rotation.y = sx * PI / 2.0
				l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(l)
		var fg := flag(int(engine.tanks[i].get("flag", 0)))
		if str(fg.kind) != "":
			var pole: Array = Tank.flag(land, fg, clampf(0.6 + engine.wind.length(), 0.6, 1.6))
			(pole[0] as Node3D).position = Vector3(-hl.x / 2.0 + 0.1, engine.TRACK_H + 0.5, -hl.z / 2.0 + 0.2)
			root.add_child(pole[0])
			t["flag"] = pole[1]
		var flare := MeshInstance3D.new()   # a flare up: a burning star bobbing over the tank
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		flare.mesh = q
		flare.material_override = land.mat(Fx.STAR, {"age": 0.12, "seed": 0.3 * i, "ring": 0.0, "tone": Color("ff7ad8")})
		flare.position = Vector3(0, 3.4, 0)
		flare.scale = Vector3.ONE * 1.1
		flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flare.visible = false
		root.add_child(flare)
		t["flare"] = flare
		# A hurt tank smokes (more as it weakens), a badly hurt one burns too.
		var hot: Array = fx.damage(root, Vector3(-0.35, engine.TRACK_H + hl.y + 0.2, -0.95))
		t["smoke"] = hot[0]
		t["fire"] = hot[1]
		var big: Array = fx.blaze(root, Vector3(0.0, engine.TRACK_H + hl.y + 0.15, -0.3))
		t["blaze"] = big[1]
		t["column"] = big[0]
		var ex: CPUParticles3D = fx.puff(Vector3(0.62, 0.98, -1.95), {"stay": true, "n": 7, "life": 1.3, "even": 1.0, "dir": Vector3(0, 0.6, -1), "spread": 12.0, "vel": [0.5, 1.1],
			"size": [0.06, 0.11], "grow": 3.6, "col": [Color(0.42, 0.42, 0.44, 0.38), Color(0.6, 0.6, 0.62, 0.2)], "grav": Vector3(0, 0.3, 0)}, root)
		_set_on(ex, true)
		t["exhaust"] = ex
		t["gone"] = -1.0
		t["burnt"] = -1.0
		tank_nodes.append(t)
	recoil = [0.0, 0.0]

## The shells in the air: an ordinary one, the fat heavy one, the finned dart, the cluster canister.
func _build_shell() -> void:
	if shell_node:
		shell_node.queue_free()
	shell_node = Node3D.new()
	shell_node.visible = false
	add_child(shell_node)
	var m := Tank.material(land, {"id": "chrome", "body": Color("b89048"), "trim": Color("ffb040") if not voodoo else Color("39ff88")}, 0.0)
	m.set_shader_parameter("mud_y", -9.0)
	m.set_shader_parameter("glow", 2.4)
	for w in 4:
		var g = Land.Geo.new()
		var r: float = [0.11, 0.16, 0.055, 0.17][w]
		var ln: float = [0.62, 0.78, 1.15, 0.7][w]
		Tank._turned(g, Vector3.ZERO, Vector3(0, 0, 1), [[-ln * 0.5 - 0.03, 0.0, Tank.TRIM, 1.0], [-ln * 0.5, r * 0.8, Tank.TRIM, 1.0], [-ln * 0.42, r, Tank.STEEL, 1.2, 1.0], [-ln * 0.3, r, Tank.PAINT, 1.0], [ln * 0.12, r, Tank.PAINT, 1.0],
			[ln * 0.16, r * 0.97, Tank.STEEL, 1.4, 1.0], [ln * 0.36, r * 0.68, Tank.STEEL, 1.5], [ln * 0.5, 0.0, Tank.STEEL, 1.5, 1.0]], 14)
		if w >= 2:
			for k in 4:
				var a := TAU * k / 4.0 + PI / 4.0
				var d := Vector3(cos(a), sin(a), 0)
				g.quad(d * r - Vector3(0, 0, ln * 0.5), d * r - Vector3(0, 0, ln * 0.18), d * (r + 0.1) - Vector3(0, 0, ln * 0.4), d * (r + 0.13) - Vector3(0, 0, ln * 0.52), Vector3(-d.y, d.x, 0), Color(1, 1, 1, 1), Vector2(Tank.STEEL, 0.5))
				g.quad(d * r - Vector3(0, 0, ln * 0.5), d * r - Vector3(0, 0, ln * 0.18), d * (r + 0.1) - Vector3(0, 0, ln * 0.4), d * (r + 0.13) - Vector3(0, 0, ln * 0.52), Vector3(d.y, -d.x, 0), Color(1, 1, 1, 1), Vector2(Tank.STEEL, 0.5))
		var mi := MeshInstance3D.new()
		mi.mesh = g.mesh()
		mi.material_override = m
		shell_node.add_child(mi)
	var glow := MeshInstance3D.new()          # the tracer at its tail
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	glow.mesh = q
	glow.material_override = land.mat(Fx.STAR, {"age": 0.2, "ring": 0.0, "tone": Color("ffa040") if not voodoo else Color("39ff88")})
	glow.position = Vector3(0, 0, -0.42)
	glow.scale = Vector3.ONE * 0.42
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell_node.add_child(glow)

# ---------- per frame ----------

## st: "view" (whose tank the camera sits behind), "aiming" (tank aiming or -1),
## "chase" (follow the shell), "winner", "guide" (draw the aim guide).
func tick(delta: float, st: Dictionary) -> void:
	_time += delta
	sky_mat.set_shader_parameter("wind", Vector2(0.01, 0.004) + engine.wind * 0.01)
	land.tick(delta)
	for i in tank_nodes.size():
		_tick_tank(i, delta)
	if not engine.shot.is_empty():
		var s: Dictionary = engine.shot
		shell_node.visible = true
		shell_node.position = s.p
		var v: Vector3 = s.v
		if v.length() > 0.1 and absf(v.normalized().y) < 0.999:
			shell_node.look_at_from_position(s.p, s.p + v, Vector3.UP, true)
			shell_node.rotate_object_local(Vector3(0, 0, 1), _time * 9.0)
		for w in 4:
			(shell_node.get_child(w) as Node3D).visible = w == int(s.w)
		chase_p = s.p
		var hv := Vector3(v.x, 0, v.z)
		if hv.length() > 0.5:
			chase_dir = hv.normalized()
		trail_pts = (s.trail as Array).duplicate()
		trail_pts.append(s.p)
		trail_t = 0.0
	else:
		shell_node.visible = false
		trail_t += delta
	_draw_trail()
	_draw_guide(st)
	_tick_drone(delta)
	shake = maxf(0.0, shake - delta * 2.0)
	_camera(delta, st)
	motes.position = cam.position - cam.basis.z * 8.0

func _tick_tank(i: int, delta: float) -> void:
	var t: Dictionary = tank_nodes[i]
	var root: Node3D = t.root
	var turret: Node3D = t.turret
	var gun: Node3D = t.gun
	var data: Dictionary = engine.tanks[i]
	(t.flare as Node3D).visible = int(data.get("flare_up", 0)) == 1
	(t.flare as Node3D).position.y = 3.4 + sin(_time * 3.0 + i) * 0.25
	var hpk: float = float(data.hp) / float(data.get("max", engine.MAX_HP))
	var dead: bool = data.hp <= 0
	_set_on(t.smoke, hpk < 0.65 and not dead)
	_set_on(t.fire, hpk < 0.3 and not dead)
	_set_on(t.blaze, dead)
	_set_on(t.column, dead)
	_set_on(t.exhaust, not dead)
	var burnt := 1.0 if dead else clampf((0.92 - hpk) * 0.75, 0.0, 0.62)
	if absf(burnt - float(t.burnt)) > 0.001:
		t.burnt = burnt
		for m in t.mats:
			(m as ShaderMaterial).set_shader_parameter("burnt", burnt)
	recoil[i] = maxf(0.0, recoil[i] - delta * 2.5)
	var rk: float = recoil[i] * recoil[i]
	gun.position.z = 0.3 - rk * 0.42            # the barrel kicks back
	root.rotation.x = -rk * 0.07                # the hull rocks on its tracks
	if not dead:
		root.position.y = engine.base(i).y + sin(_time * 47.0 + i) * 0.0016   # the engine runs
		if float(t.gone) >= 0.0:                # whole again (online: the host's copy says so)
			t.gone = -1.0
			for m in t.mats:
				(m as ShaderMaterial).set_shader_parameter("ember", 0.0)
			turret.position = Vector3(0, engine.TURRET_Y - 0.2, 0)
			turret.rotation = Vector3.ZERO
		turret.rotation.y = lerp_angle(turret.rotation.y, -deg_to_rad(engine.yaw_of(i)), minf(1.0, delta * 10.0))
		gun.rotation.x = lerp_angle(gun.rotation.x, -deg_to_rad(engine.angle_of(i)), minf(1.0, delta * 10.0))
		return
	# Destroyed: the turret is thrown off, turns over once in the air and lands leaning on the hull.
	if float(t.gone) < 0.0:
		t.gone = 0.0
		fx.burst(engine.base(i) + Vector3(0, 1.1, 0), 1.35, "steel", _wind3())
		shake = maxf(shake, 1.2)
	t.gone = float(t.gone) + delta
	for m in t.mats:
		(m as ShaderMaterial).set_shader_parameter("ember", clampf(1.15 - float(t.gone) * 0.16, 0.25, 1.0))
	var u := clampf(float(t.gone) / 1.05, 0.0, 1.0)
	var y0: float = engine.TURRET_Y - 0.2
	turret.position = Vector3(0.95 * u, y0 + 4.0 * 2.3 * u * (1.0 - u) - 0.12 * u, -0.55 * u)
	turret.rotation.z = -(TAU + 0.62) * u
	turret.rotation.x = 0.22 * u
	gun.rotation.x = lerp_angle(gun.rotation.x, 0.16, minf(1.0, delta * 3.0))

func _set_on(p: CPUParticles3D, on: bool) -> void:
	if p.emitting != on:
		p.emitting = on
		if on:
			p.visible = true

func _wind3() -> Vector3:
	var w: Vector3 = engine.wind_vec()
	return Vector3(w.x, 0, w.z)

## The shell's smoke: thin and bright at its tail, wide and faint behind; it hangs on for a while after the burst.
func _draw_trail() -> void:
	trail_mesh.clear_surfaces()
	var n := trail_pts.size()
	var left := 1.0 - trail_t / 2.6
	if n < 2 or left <= 0.0:
		return
	var eye := cam.global_position
	var smoke: Color = Color(0.86, 0.85, 0.84) if not voodoo else Color(0.25, 0.9, 0.7)
	var hot := Color(1.0, 0.72, 0.32) if not voodoo else Color(0.6, 1.0, 0.85)
	var drift := _wind3() * 0.35 * trail_t
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in n:
		var back := float(n - 1 - k) * 0.5            # metres behind the shell
		var p: Vector3 = trail_pts[k] + drift
		var along := ((trail_pts[mini(k + 1, n - 1)] as Vector3) - (trail_pts[maxi(k - 1, 0)] as Vector3)).normalized()
		var side := along.cross((eye - p).normalized()).normalized() * (0.07 + minf(back, 40.0) * 0.012 + trail_t * 0.16)
		var a := (1.0 - 0.75 * minf(1.0, back / 60.0)) * 0.62 * left * minf(1.0, float(k) / 5.0)
		var c := smoke.lerp(hot, clampf(1.0 - back / 2.6, 0.0, 1.0) * maxf(0.0, 1.0 - trail_t * 6.0))
		for s in [0.0, 1.0]:
			trail_mesh.surface_set_color(Color(c, a))
			trail_mesh.surface_set_uv(Vector2(s, k * 0.5))
			trail_mesh.surface_add_vertex(p + side * (1.0 - 2.0 * s))
	trail_mesh.surface_end()

## While aiming: the first stretch of the shell's arc (no wind), striped; plus
## the previous shot's whole flight, see-through, to correct from.
func _draw_guide(st: Dictionary) -> void:
	guide_mesh.clear_surfaces()
	ring_mesh.clear_surfaces()
	var i: int = st.get("aiming", -1)
	if i < 0:
		return
	var eye := cam.global_position
	guide_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var ghost: Dictionary = engine.last[i]
	if not ghost.is_empty():
		var g: PackedVector3Array = ghost.pts
		for k in g.size() - 1:
			_seg(g[k], g[k + 1], eye, 0.05, Color(1, 1, 1, 0.3))
	if st.get("guide", true):
		var w: int = engine.tanks[i].weapon
		var wpn: Dictionary = engine.WEAPONS[w]
		var v: Vector3 = engine.direction(i, engine.yaw_of(i), engine.angle_of(i)) * float(wpn.speed)
		var p0: Vector3 = engine.muzzle(i)
		var prev := p0
		var g: float = float(wpn.g)
		# Owner 2026-12-10: "no idea how far it's going to go" -- the dashed arc now runs all the
		# way down to the ground with a landing ring (still no wind: that part is up to you).
		var land := p0
		var n_seg := 0
		var t := 0.0
		while n_seg < 160:
			t += 0.06
			n_seg += 1
			var p := p0 + v * t + Vector3(0, -0.5 * g * t * t, 0)
			var hit: bool = p.y <= engine.ground_h(p.x, p.z) + 0.1 and t > 0.2
			var fade := clampf(1.0 - float(n_seg) / 200.0, 0.35, 1.0)
			var col := Color(1, 1, 1, fade) if n_seg % 2 == 0 else Color(1.0, 0.8, 0.3, fade)
			if voodoo:
				col = Color(0.2, 1.0, 0.6, fade) if n_seg % 2 == 0 else Color(1.0, 0.17, 0.84, fade)
			_seg(prev, p, eye, 0.055, col)
			prev = p
			land = p
			if hit or absf(p.x) > 140.0 or p.z > 200.0:
				break
		var rr := 2.2 * float(wpn.splash) + 0.6
		var ring_col := Color(1.0, 0.85, 0.3, 0.9) if not voodoo else Color(0.2, 1.0, 0.6, 0.9)
		ring_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var before := _on_ground(land.x + rr, land.z)      # one closed ring that lies on the ground
		for k in 28:
			var a1 := TAU * (k + 1) / 28.0
			var q := _on_ground(land.x + cos(a1) * rr, land.z + sin(a1) * rr)
			_seg(before, q, eye, 0.045, ring_col, ring_mesh)
			before = q
		ring_mesh.surface_end()
	guide_mesh.surface_end()

## A point just above the ground that is drawn, which between its grid points is not quite the engine's.
func _on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, maxf(engine.ground_h(x, z), land.low(x, z)) + 0.2, z)

func _seg(a: Vector3, b: Vector3, eye: Vector3, w: float, col: Color, mesh: ImmediateMesh = guide_mesh) -> void:
	w = maxf(w, a.distance_to(eye) * w * 0.04)   # about the same thickness on screen near and far (owner 2026-12-10: the preview was not visible)
	var side := (b - a).cross((eye - a).normalized()).normalized() * w
	for p in [a - side, a + side, b + side, a - side, b + side, b - side]:
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(p)

## Tank i fires: recoil, a tongue of fire, gun smoke, sparks, dust kicked up round the tank.
func fire_fx(i: int) -> void:
	recoil[i] = 1.0
	fx.muzzle(engine.muzzle(i), engine.direction(i, engine.yaw_of(i), engine.angle_of(i)), engine.base(i), _wind3())
	shake = maxf(shake, 0.35)

## A shell bursts at p. `big`: it hit a tank. `size`: 1 = as big as the shell just fired makes it.
func burst(p: Vector3, big: bool, size := 1.0) -> void:
	var w: Dictionary = engine.last[clampi(int(engine.turn), 0, 1)]
	size *= 0.72 + 0.33 * float(engine.WEAPONS[int(w.get("w", 0))].splash)
	var what := "earth"
	for i in 2:
		var b: Vector3 = engine.base(i)
		if p.y > b.y + 0.3 and Vector2(p.x - b.x, p.z - b.z).length() < 2.0:
			what = "steel"
	for b in engine.blocks:
		if Vector2(p.x - b.x, p.z - b.z).length() < float(b.r) + 0.3 and p.y > engine.ground_h(p.x, p.z) + 0.25:
			what = "rock"
	fx.burst(p, size * (1.12 if big else 1.0), what, _wind3())
	if what == "earth" and absf(p.y - engine.ground_h(p.x, p.z)) < 1.0:
		fx.crater(Vector3(p.x, engine.ground_h(p.x, p.z), p.z), size, _wind3())
	shake = 1.2 if big else maxf(shake, 0.6 * size)

## Draws every kind of effect once, as specks beside tank 0, when the match opens: the first real
## explosion then finds its sprites made and its shaders compiled (owner on the phone 2026-12-13:
## "a little lag when the shell hits and the explosion begins").
func prewarm_fx() -> void:
	fx.warm(engine.base(0) + Vector3(0, 1.0, 0) + engine.forward(0) * 3.0)

# ---------- the UAV ----------

## A small quad-rotor drone: body, four arms, blurred rotor discs, a lit eye.
func _build_drone() -> void:
	if drone_node:
		drone_node.queue_free()
	drone_node = Node3D.new()
	drone_node.visible = false
	add_child(drone_node)
	var m := Tank.material(land, {"id": "black", "body": Color("3a4048"), "trim": Color("ff3a3a")}, 2.0)
	m.set_shader_parameter("mud_y", -9.0)
	m.set_shader_parameter("glow", 2.0)
	var body := MeshInstance3D.new()
	body.mesh = Tank.part("drone", engine)[0]
	body.material_override = m
	drone_node.add_child(body)
	for k in 4:
		var a := PI / 4.0 + k * PI / 2.0
		var rotor := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.3
		cm.bottom_radius = 0.3
		cm.height = 0.006
		cm.radial_segments = 20
		rotor.mesh = cm
		var rm := StandardMaterial3D.new()
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(0.75, 0.8, 0.85, 0.35)
		rotor.material_override = rm
		rotor.position = Vector3(cos(a), 0, sin(a)) * 0.6 + Vector3(0, 0.12, 0)
		rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drone_node.add_child(rotor)
	drone_node.scale = Vector3.ONE * 1.25

## Starts the drone's flight from tank a over tank b (DRONE_TIME seconds).
func fly_drone(a: int, b: int) -> void:
	drone_from = engine.base(a) + Vector3(0, 3.0, 0)
	drone_to = engine.base(b) + Vector3(0, 3.2, 0)
	drone_t = 0.0
	drone_node.visible = true

func _tick_drone(delta: float) -> void:
	if drone_t < 0.0:
		return
	drone_t += delta
	var k := clampf(drone_t / DRONE_TIME, 0.0, 1.0)
	drone_node.position = drone_from.lerp(drone_to, k) + Vector3(0, sin(k * PI) * 6.0, 0)
	var d := drone_to - drone_from
	drone_node.rotation = Vector3(0.25, atan2(d.x, d.z), sin(_time * 9.0) * 0.06)
	if drone_t >= DRONE_TIME:
		drone_t = -1.0
		drone_node.visible = false

## Where the drone is now (the camera watches it).
func drone_pos() -> Vector3:
	return drone_node.position

# ---------- camera ----------

func _behind(i: int, aiming: bool) -> Array:
	var b: Vector3 = engine.base(i)
	var fw: Vector3 = engine.direction(i, engine.yaw_of(i) * 0.9, 0.0) if aiming else engine.forward(i)
	var right := fw.cross(Vector3.UP).normalized()
	var pos := b + Vector3(0, 3.6, 0) - fw * 7.5 + right * 1.2
	var look := b + Vector3(0, 1.0, 0) + fw * 45.0   # was 22 m: the enemy is ~100 m off now
	return [pos, look]

func _camera(delta: float, st: Dictionary) -> void:
	var view: int = st.get("view", 0)
	var aiming: bool = st.get("aiming", -1) == view
	var want: Array = _behind(view, aiming)
	var k := minf(1.0, delta * 5.0)
	var winner: int = st.get("winner", -1)
	if st.get("chase", false) and chase_dir != Vector3.ZERO:
		var side := chase_dir.cross(Vector3.UP).normalized()
		want = [chase_p - chase_dir * 6.0 + Vector3(0, 2.6, 0) + side * 1.0, chase_p + chase_dir * 8.0 + Vector3(0, -0.8, 0)]
		k = minf(1.0, delta * 6.0)
	elif winner >= 0:
		var wb: Vector3 = engine.base(winner)
		var a := _time * 0.3
		want = [wb + Vector3(cos(a) * 9.0, 4.0, sin(a) * 9.0), wb + Vector3(0, 1.2, 0)]
		k = minf(1.0, delta * 2.0)
	cam_pos = cam_pos.lerp(want[0], k)
	cam_look = cam_look.lerp(want[1], k)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.15
	cam.position = cam_pos + jolt
	if cam_pos.distance_to(cam_look) > 0.01:
		cam.look_at(cam_look + jolt, Vector3.UP)

func snap_camera(view: int) -> void:
	var w := _behind(view, false)
	cam_pos = w[0]
	cam_look = w[1]
	cam.position = cam_pos
	cam.look_at(cam_look, Vector3.UP)

func screen_of(p: Vector3):
	if cam.is_position_behind(p):
		return null
	return cam.unproject_position(p)

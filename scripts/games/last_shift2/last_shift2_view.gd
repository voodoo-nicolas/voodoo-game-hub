extends Node3D

## Last Shift 3D: what you see. The game itself (last_shift2_world.gd: rooms, enemies, quests, saves) still runs flat
## and unseen, 32 pixels to the metre, exactly as in Last Shift 2D; this node draws it in 3D: map x = x, map y = z.
##   load_room()      builds the room (last_shift2_build.gd, last_shift2_furniture.gd)
##   _process()       puts everybody where the game has them, turns lamps up and down, moves the camera
##   on_...           the world calls these when something happens (hits, shots, deaths, blood, glass, cold clouds)

const Mesh3 = preload("res://scripts/games/last_shift2/last_shift2_mesh.gd")
const Mats = preload("res://scripts/games/last_shift2/last_shift2_mats.gd")
const Build = preload("res://scripts/games/last_shift2/last_shift2_build.gd")
const Furniture = preload("res://scripts/games/last_shift2/last_shift2_furniture.gd")
const Person = preload("res://scripts/games/last_shift2/last_shift2_person.gd")
const Cam = preload("res://scripts/games/last_shift2/last_shift2_camera.gd")
const Bits = preload("res://scripts/games/last_shift2/last_shift2_bits.gd")
const LsEngine = preload("res://scripts/games/last_shift2/last_shift2_engine.gd")
const LsText = preload("res://scripts/games/last_shift2/last_shift2_text.gd")
const Walker = preload("res://scripts/games/last_shift2/last_shift2_walker.gd")
const Guard = preload("res://scripts/games/last_shift2/last_shift2_guard.gd")
const Shooter = preload("res://scripts/games/last_shift2/last_shift2_shooter.gd")
const Npc = preload("res://scripts/games/last_shift2/last_shift2_npc.gd")
const Birds = preload("res://scripts/games/last_shift2/last_shift2_birds.gd")

const PX := 1.0 / 32.0
const RED := Color(0.42, 0.012, 0.016)
## How each thing sits in the hand (hand_r / hand_l of the base skeleton).
const GRIP := {
	"wrench": [Vector3(0, 0.085, 0.03), Vector3(PI * 0.5, 0, 0)], "knife": [Vector3(0, 0.085, 0.03), Vector3(PI * 0.5, 0, 0)],
	"baton": [Vector3(0, 0.085, 0.03), Vector3(PI * 0.5, 0, 0)], "arm": [Vector3(0, 0.085, 0.10), Vector3(PI, 0, 0)],
	"pistol": [Vector3(0, 0.10, 0.035), Vector3(-PI * 0.5, 0, PI)], "coolant": [Vector3(0, 0.09, -0.08), Vector3(PI * 0.5, 0, 0)],
	"mop": [Vector3(0, 0.085, 0.03), Vector3(PI * 0.5, 0, 0)], "phone": [Vector3(0, 0.09, 0.03), Vector3(0, 0, 0)], "shield": [Vector3(0, 0.05, 0.10), Vector3(PI * 0.5, 0, 0)],
}
## Clothes of a dead person's colour (state.turned, corpse "shirt") -> who that was.
const DRESS := {"c9ccd3": "office", "9a4a5a": "office2", "4f8f5a": "coworker", "5a5e66": "tech", "4a6a9a": "cleaner", "8a7a5a": "visitor"}
const CROWD := ["office", "worker", "office3", "visitor", "office2", "coworker", "tech"]

var world                       # last_shift2_world.gd
var level := 1
var mats: Mats
var camera: Cam
var bits: Bits
var env: Environment
var shell: Build
var furniture: Furniture
var room: Node3D = null
var nash_p: Person
var nash_at := Vector3.ZERO
var mouse_look := false         # the mouse is caught and turns the camera
var _who := {}                  # instance id of the simulation node -> record
var _still: Array = []          # Persons that only lie or stand there
var _fallen: Array = []         # the dead of this visit
var _goods := {}                # prop id -> Node3D (things to pick up, so they go when taken)
var _dyn_t := 0.0
var _slots: Array = []          # the few real lights that wander to the nearest lamps
var _cands: Array = []          # [Vector3, Color or null (= the room's), energy, range, is_ceiling]
var _torch: SpotLight3D
var _near: OmniLight3D           # what the torch gives back: whoever stands beside him can be seen
var _bang: OmniLight3D
var _sun: DirectionalLight3D
var _dome: MeshInstance3D
var _dome_mat: ShaderMaterial
var _mark: MeshInstance3D
var _mark_mat: ShaderMaterial
var _was_cool := 0.0
var _was_inv := 0.0
var _swing_n := 0
var _nash_yaw := 0.0
var _hold := ""
var _clouds: Array = []         # [Vector3, radius, life left, next puff]
var _steam_t := 0.0
var _flock: Array = []          # [sim birds node, Array of MeshInstance3D]
var _lines: Array = []          # shot traces [node, time left]
var _slow := 0.0
var _scale0 := 1.0
var _fingers := {}              # touch index -> last position (looking)
var _frame := 0
static var _arrays: Array = []
static var _arrays_px := 0

static func forward_plus() -> bool:
	return RenderingServer.has_method("get_current_rendering_method") and str(RenderingServer.call("get_current_rendering_method")) == "forward_plus"

static func is_weak(gpu: String) -> bool:
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

static func auto_level() -> int:
	var gpu := RenderingServer.get_video_adapter_name()
	if OS.has_environment("LS3_LEVEL"):
		return clampi(int(OS.get_environment("LS3_LEVEL")), 0, 3)
	if is_weak(gpu) or "llvmpipe" in gpu or "SwiftShader" in gpu:
		return 0
	if forward_plus():
		if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return 3 if ("RTX" in gpu or "RX 6" in gpu or "RX 7" in gpu or "RX 9" in gpu or "Arc" in gpu) else 2
		return 1
	if "Adreno" in gpu:
		return 1 if gpu.get_slice("Adreno", 1).to_int() >= 640 else 0
	return 1 if not "Mali" in gpu or "G7" in gpu or "G6" in gpu else 0

## The 3D window's own settings (called by the world once it is in its SubViewport).
static var _warming := -1

## The Landing calls this: the surface pictures are unpacked on a thread while the player reads the menu.
static func warm() -> void:
	if DisplayServer.get_name() != "headless" and _warming < 0 and _arrays.is_empty():
		_warming = WorkerThreadPool.add_task(Mats.load_arrays.bind(Mats.size_for(auto_level())))
		for f in ["anims.res", "mixamo.res", "nash.glb", "nash.webp"]:      # and Nash himself
			if ResourceLoader.exists("res://games/last_shift2/people/" + f):
				ResourceLoader.load_threaded_request("res://games/last_shift2/people/" + f)

## The game is left: give the zombies' memory back.
static func forget() -> void:
	Person.forget()

static func warm_end() -> void:
	if _warming >= 0:
		WorkerThreadPool.wait_for_task_completion(_warming)
		_warming = -1

static func setup_view(v: Viewport, lv: int) -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	v.msaa_3d = Viewport.MSAA_DISABLED              # loses the Vulkan device on older Adreno drivers
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	v.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][lv]
	v.mesh_lod_threshold = [3.0, 1.6, 1.0, 0.7][lv]
	v.scaling_3d_scale = [0.55 if is_weak(gpu) else 0.70, 0.85, 1.0, 1.0][lv]
	if lv == 1 and not "Adreno" in gpu and not is_weak(gpu):
		v.msaa_3d = Viewport.MSAA_2X
	elif lv >= 2 and not "Adreno" in gpu:
		v.msaa_3d = Viewport.MSAA_4X
	v.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][lv]

func set_up(p_world, lv: int) -> void:
	world = p_world
	level = lv
	process_mode = Node.PROCESS_MODE_ALWAYS
	mats = Mats.new()
	var px: int = Mats.size_for(lv)
	if DisplayServer.get_name() != "headless":
		warm_end()
		if _arrays_px != px or _arrays.is_empty():
			_arrays = Mats.load_arrays(px)
			_arrays_px = px
	mats.setup(lv, _arrays)
	camera = Cam.new()
	camera.view = self
	add_child(camera)
	bits = Bits.new()
	add_child(bits)
	bits.build(mats)
	_build_air()
	nash_p = _person("nash")
	nash_p.run_pace = 5.0
	nash_p.walk_pace = 1.75
	_mark = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.30, 0.30)
	_mark.mesh = q
	_mark_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MARK
	_mark_mat.shader = sh
	_mark.material_override = _mark_mat
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.visible = false
	add_child(_mark)

## The ring over what Nash can use: it fills while he searches.
const MARK := "shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float fill = -1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = fract(atan(p.x, -p.y) / 6.28318);
	float ring = smoothstep(0.10, 0.05, abs(r - 0.78));
	float dot_ = smoothstep(0.26, 0.20, r);
	float on = fill < 0.0 ? 1.0 : mix(0.25, 1.0, step(a, fill));
	float edge = smoothstep(0.20, 0.10, abs(r - 0.78)) * 0.55 + smoothstep(0.36, 0.22, r) * 0.55;
	ALBEDO = mix(vec3(0.0), vec3(1.0, 0.72, 0.18), clamp(ring * on + dot_, 0.0, 1.0));
	ALPHA = clamp(max(ring * on + dot_, edge), 0.0, 1.0) * 0.95;
}
"

func _build_air() -> void:
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.013)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.12
	env.glow_enabled = level > 0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.7
	env.glow_bloom = 0.02
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	if forward_plus():
		env.ssao_enabled = level >= 2
		env.ssao_radius = 0.9
		env.ssao_intensity = 2.2
		env.ssil_enabled = level >= 3
		env.ssr_enabled = level >= 2
		env.ssr_max_steps = 48
		env.volumetric_fog_enabled = level >= 2
		env.volumetric_fog_density = 0.018
		env.volumetric_fog_length = 40.0
		env.volumetric_fog_ambient_inject = 0.05
	for i in [4, 7, 10, 12][level]:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.omni_attenuation = 1.15
		l.shadow_enabled = level >= 2 and i < [0, 0, 2, 4][level]
		l.shadow_bias = 0.06
		l.shadow_blur = 1.6
		l.light_size = 0.12 if level >= 3 else 0.0
		l.light_volumetric_fog_energy = 0.6
		l.visible = false
		add_child(l)
		_slots.append({"l": l, "c": -1, "k": 0.0})
	_torch = SpotLight3D.new()
	_torch.light_color = Color(1.0, 0.95, 0.84)
	_torch.spot_range = 17.0
	_torch.spot_angle = 27.0
	_torch.spot_angle_attenuation = 0.65
	_torch.spot_attenuation = 0.5       # with more, whoever is close turns white
	_torch.light_energy = 0.0
	_torch.shadow_enabled = level >= 1
	_torch.shadow_bias = 0.05
	_torch.light_volumetric_fog_energy = 1.4
	add_child(_torch)
	_near = OmniLight3D.new()
	_near.light_color = Color(1.0, 0.80, 0.70)
	_near.omni_range = 5.5
	_near.omni_attenuation = 0.8
	_near.light_specular = 0.2
	_near.light_volumetric_fog_energy = 0.0
	_near.visible = false
	add_child(_near)
	_bang = OmniLight3D.new()
	_bang.light_color = Color(1.0, 0.80, 0.45)
	_bang.omni_range = 9.0
	_bang.light_energy = 0.0
	_bang.visible = false
	add_child(_bang)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = [22.0, 32.0, 46.0, 60.0][level]
	_sun.visible = false
	add_child(_sun)
	_dome = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 100.0
	s.height = 200.0
	s.radial_segments = 24
	s.rings = 12
	_dome.mesh = s
	_dome_mat = mats.make(Mats.DOME)
	_dome_mat.set_shader_parameter("noise_tex", mats.noise)
	_dome.material_override = _dome_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.visible = false
	add_child(_dome)

func _person(id: String) -> Person:
	var p := Person.new()
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(p)
	p.set_up(id, level, mats)
	return p

# ---------------------------------------------------------------- the room

func load_room(id: String, data: Dictionary, theme: String) -> void:
	for k in _who.keys():
		_drop_record(k)
	for p in _still + _fallen:
		if is_instance_valid(p):
			p.queue_free()
	_still.clear()
	_fallen.clear()
	_goods.clear()
	_clouds.clear()
	_flock.clear()
	for l in _lines:
		l[0].queue_free()
	_lines.clear()
	bits.clear()
	if room != null:
		room.queue_free()
	room = Node3D.new()
	add_child(room)
	var b := Mesh3.new()
	shell = Build.new()
	shell.build(data.rows, theme, b)
	furniture = Furniture.new()
	furniture.b = b
	furniture.root = room
	furniture.world = world
	furniture.mats = mats
	furniture.shell = shell
	for s in shell.signs:
		b.xf = Transform3D(Basis(Vector3.UP, s[2]), s[1])
		furniture.m("panels", Furniture.PURPLE)
		b.box(Vector3.ZERO, Vector3(1.7, 0.5, 0.06), 0.012)
		furniture.say(tr(LsText.SIGNS[s[0]]), Vector3(0, 0, 0.036), 0.27, Color.WHITE, Basis.IDENTITY, 1.5)
		b.xf = Transform3D.IDENTITY
	for p in world.props.values():
		add_prop(p)
	b.finish(room, mats.by_kind)
	_cands.clear()
	for at in shell.lamps:
		_cands.append([at + Vector3(0, -0.85 if theme == "plant" else -0.30, 0), null, 1.0, 9.5, true])
	for l in furniture.lights:
		if l[2] > 0.0:
			_cands.append([l[0], l[1], l[2], l[3], false])
	for s in _slots:
		s.c = -1
		s.k = 0.0
		s.l.visible = false
	for e in furniture.people:
		_lay_down(e[0], e[1])
	_room_blood()
	bits.fix_blood()
	_sync_all(true)
	_update_dyn()
	nash_at = _at(world.nash)
	camera.snap(world.nash.aim)
	_nash_yaw = atan2(world.nash.aim.x, world.nash.aim.y)
	nash_p.global_position = nash_at
	nash_p.rotation.y = _nash_yaw
	nash_p._last = Vector3.INF
	update_look()

## Called for every prop of the room, and for things dropped later.
func add_prop(p) -> void:
	var late: bool = furniture.b == null
	var id: String = p.data.id
	var n0 := room.get_child_count()
	if late:
		furniture.b = Mesh3.new()
	furniture.place(p.data)
	if p.kind in Furniture.PICKUPS:
		_goods[id] = room.get_child(room.get_child_count() - 1) if room.get_child_count() > n0 else null
	elif p.data.get("solid", true):
		var r: Rect2i = p.data.rect
		if not p.kind in ["door", "elevator", "npc_dwayne"]:
			furniture.b.xf = Transform3D.IDENTITY
			var c := Vector2(r.position) + Vector2(r.size) * 0.5
			furniture.b.shade(Vector3(c.x, 0.0, c.y), r.size.x * 0.86, r.size.y * 0.80, 0.62)
	if late:
		furniture.b.finish(room, mats.by_kind)
		furniture.b = null

func remove_prop(id: String) -> void:
	if _goods.has(id):
		if is_instance_valid(_goods[id]):
			_goods[id].queue_free()
		_goods.erase(id)

func _lay_down(d: Dictionary, yaw: float) -> void:
	var r: Rect2i = d.rect
	var c := Vector2(r.position) + Vector2(r.size) * 0.5
	var who: String
	if d.kind == "npc_dwayne":
		who = "dwayne"
	elif d.get("look", "") == "guard":
		who = "guard"
	elif d.kind == "body":
		who = "coworker"
	elif d.has("shirt"):
		who = dress_of(str(d.shirt), d.id)
	else:
		who = "office" if d.get("look", "") == "office" else CROWD[absi(hash(d.id)) % CROWD.size()]
	if d.get("look", "") == "zombie" and not d.has("shirt"):
		var z := zombie_of("walker", d.id)
		if z != "":
			who = z
	var p := _person(who)
	if who.begins_with("z_"):
		p.vary(hash(d.id))
	p.position = Vector3(c.x, 0, c.y)
	_still.append(p)
	if d.kind == "npc_dwayne":
		p.idle_clip = "Idle_Talking_Loop"
		p.play(p.idle_clip, 0.0)
		p.set_meta("dwayne", true)
		return
	var zombie: bool = d.get("look", "") == "zombie"
	p.rotation.y = yaw
	if zombie:
		p.infect(1.0, 0.8)
		p.eyes.set_shader_parameter("sick", 0.25)     # the light has gone out of them
	else:
		p.bleed(0.85 if d.get("gore", false) else 0.55)
	p.rest_at(["Death01", "M_Die", "M_FallFlat"][absi(hash(d.id)) % 3])
	var pool := float(d.get("pool", 18)) * PX * 2.6
	bits.blood(Vector3(c.x, 0, c.y), Vector3.UP, yaw, pool, pool, 3 + absi(hash(d.id)) % 2, 0.35)

## The infected nobody knew: Mixamo zombies, when this build has them ("" = the game's own people).
## Those who turned in front of Nash, Dwayne, Gary, the cook and the party hats keep their own bodies.
const STRANGERS := ["yaku", "romero", "cop", "yaku", "romero"]
static func zombie_of(kind: String, id: String) -> String:
	var z := ""
	match kind:
		"screamer":
			z = "girl"
		"crawler":
			z = "parasite"
		"walker":
			z = STRANGERS[absi(hash(id)) % STRANGERS.size()]
	return "z_" + z if z != "" and Person.has_zombie(z) else ""

static func dress_of(shirt: String, id: String) -> String:
	shirt = shirt.trim_prefix("#").to_lower().left(6)
	if DRESS.has(shirt):
		return DRESS[shirt]
	return CROWD[absi(hash(id)) % CROWD.size()]

func _room_blood() -> void:
	for p in world.props.values():
		if p.kind != "blood":
			continue
		var r: Rect2i = p.data.rect
		var g := RandomNumberGenerator.new()
		g.seed = hash(p.data.id)
		var c := Vector2(r.position) + Vector2(r.size) * 0.5
		match str(p.data.get("shape", "splat")):
			"smear":
				bits.blood(Vector3(c.x, 0, c.y), Vector3.UP, 0.0 if r.size.x >= r.size.y else PI * 0.5, maxf(r.size.x, r.size.y), 0.75, 7, 0.6)
			"pool":
				bits.blood(Vector3(c.x, 0, c.y), Vector3.UP, g.randf() * TAU, r.size.x * 1.25, r.size.y * 1.25, 3 + g.randi() % 2, 0.4)
			_:
				for i in maxi(1, r.size.x):
					bits.blood(Vector3(r.position.x + g.randf() * r.size.x, 0, r.position.y + g.randf() * r.size.y), Vector3.UP, g.randf() * TAU, g.randf_range(0.7, 1.3), g.randf_range(0.7, 1.3), g.randi() % 3, 0.45)

# ---------------------------------------------------------------- light

## The room's light as the world has it: world.look = {"amb", "light", "energy", "alarm"} times the flicker.
func update_look() -> void:
	var lk: Dictionary = world.look
	var m: float = world._flicker_mult
	var out: bool = world._dusk or world._dawn or shell.lot
	var alarm: float = lk.alarm
	_dome.visible = out
	_sun.visible = out
	if out:
		var dusk: bool = world._dusk or not world.state.alarm
		var dir := Vector3(-0.75, 0.30, 0.55) if dusk else Vector3(0.80, 0.24, 0.50)
		_sun.look_at_from_position(Vector3.ZERO, -dir)
		_sun.light_color = Color(1.0, 0.66, 0.40) if dusk else Color(1.0, 0.80, 0.62)
		_sun.light_energy = 1.25 if dusk else 1.5
		_dome_mat.set_shader_parameter("sun_dir", dir)
		_dome_mat.set_shader_parameter("top", Color(0.115, 0.125, 0.30) if dusk else Color(0.30, 0.42, 0.62))
		_dome_mat.set_shader_parameter("low", Color(0.95, 0.46, 0.25) if dusk else Color(0.98, 0.72, 0.52))
		env.ambient_light_color = Color(0.50, 0.46, 0.66) if dusk else Color(0.62, 0.64, 0.74)
		env.ambient_light_energy = 0.62 if dusk else 0.80
		env.fog_light_color = Color(0.62, 0.38, 0.32) if dusk else Color(0.80, 0.70, 0.66)
		env.fog_density = 0.007
		env.background_color = env.fog_light_color
	else:
		var dark: bool = world.state.alarm
		env.ambient_light_color = (lk.amb as Color).lerp(Color(0.40, 0.20, 0.20).lerp(Color(0.24, 0.27, 0.34), 1.0 - alarm), 0.5) if dark else lk.amb      # walking in it needs more than looking down on it
		env.ambient_light_energy = (0.66 if dark else 0.82) * lerpf(0.55, 1.0, m)
		env.fog_light_color = Color(0.10, 0.10, 0.12).lerp(Color(0.16, 0.045, 0.04), alarm)
		env.fog_density = 0.022 if dark else 0.012
		env.background_color = Color(0.01, 0.01, 0.013)
	bits.air(env.ambient_light_color * (0.9 if out or not world.state.alarm else 0.55))
	var lit: float = lk.energy * m
	mats.by_kind.lamp.set_shader_parameter("lit", 1.0 * m if not world.state.alarm else (0.34 * m))
	mats.by_kind.lamp.set_shader_parameter("shine", Color.WHITE if alarm <= 0.0 else lk.light)
	for s in _slots:
		if s.c < 0:
			continue
		var c: Array = _cands[s.c]
		s.l.light_color = c[1] if c[1] != null else lk.light
		s.l.light_energy = s.k * float(c[2]) * (lit * (2.6 if not world.state.alarm else 1.5) if c[4] else 1.0) * (1.0 if c[4] else lerpf(0.6, 1.0, m))
		s.l.omni_range = c[3] + (shell.high - 3.0 if c[4] else 0.0)
	var torch: bool = world.state.alarm and not out and not world.nash.in_locker
	_torch.light_energy = move_toward(_torch.light_energy, 3.0 if torch else 0.0, 0.3)
	_torch.visible = _torch.light_energy > 0.01
	_near.visible = _torch.visible
	_near.light_energy = _torch.light_energy * 0.34

func _wander_lights(dt: float) -> void:
	if _cands.is_empty():
		return
	var f := camera.cam.global_position.lerp(nash_at, 0.6) + camera.ahead() * 2.0
	var order: Array = []
	for i in _cands.size():
		order.append([(_cands[i][0] as Vector3).distance_squared_to(f) / (1.6 if _cands[i][4] else 1.0), i])
	order.sort()
	var want := {}
	for i in mini(order.size(), _slots.size()):
		want[order[i][1]] = true
	for s in _slots:
		if s.c >= 0:
			if want.has(s.c):
				want.erase(s.c)
				s.k = move_toward(s.k, 1.0, dt * 2.6)
			else:
				s.k = move_toward(s.k, 0.0, dt * 3.4)
				if s.k <= 0.0:
					s.c = -1
					s.l.visible = false
	for s in _slots:
		if s.c < 0 and not want.is_empty():
			s.c = want.keys()[0]
			want.erase(s.c)
			s.k = 0.0 if _frame > 3 else 1.0
			s.l.position = _cands[s.c][0]
			s.l.visible = true

# ---------------------------------------------------------------- people

func _at(n: Node2D) -> Vector3:
	return Vector3(n.position.x * PX, 0, n.position.y * PX)

func _record(n: Node2D) -> Dictionary:
	var id := "office"
	var r := {"n": n, "a": n.position, "b": n.position, "yaw": 0.0, "st": -1, "say": null, "bang": null, "down": false, "cool": 0.0}
	if n is Walker:
		match n.kind:
			"brute":
				id = "cook"
			"gary":
				id = "gary"
			"runner":
				id = "dwayne"
			"screamer":
				id = "office3" if absi(hash(n.id)) % 2 else "office2"
			_:
				id = dress_of(n._shirt.to_html(false), n.id)
	elif n is Guard:
		id = "guard"
	elif n is Shooter:
		id = "shooter"
	elif n is Npc:
		id = n.look
	if n is Walker and not n._hat and n._shirt.a <= 0.0:
		var z := zombie_of(n.kind, n.id)
		if z != "":
			id = z
	var p := _person(id)
	r.p = p
	if id.begins_with("z_"):
		p.vary(hash(n.id))
	if n is Walker:
		p.infect(1.0, 0.45 + 0.4 * float(absi(hash(n.id)) % 10) / 10.0)
		p.idle_clip = "M_Sway" if absi(hash(n.id)) % 2 else "Zombie_Idle_Loop"
		p.walk_clip = "M_Shamble" if absi(hash(n.id)) % 3 else "Zombie_Walk_Fwd_Loop"
		p.walk_pace = 1.15
		p.run_clip = "M_HurtRun"
		p.run_pace = 3.7
		p.run_from = 2.7
		if n.kind == "brute":
			p.scale = Vector3.ONE * 1.22
			p.idle_clip = "M_BruteIdle"
			p.wear("hat_chef", mats)
		elif n.is_crawler:
			p.idle_clip = "M_Crawl"
			p.walk_clip = "M_Crawl"
			p.run_clip = "M_Crawl"
			p.walk_pace = 0.9
			p.run_pace = 2.2
		elif n.is_runner:
			p.run_clip = "M_Run"
			p.run_pace = 4.6
		if n._hat:
			p.wear("hat_party", mats)
	elif n is Guard:
		_give(p, "hand_r", "baton")
		_give(p, "hand_l", "shield")
	elif n is Shooter:
		_give(p, "hand_r", "pistol")
		p.idle_clip = "Pistol_Idle_Loop"
	elif n is Npc:
		if n.pose == "mop":
			_give(p, "hand_r", "mop")
		elif n.pose == "phone":
			_give(p, "hand_r", "phone")
	p.global_position = _at(n)
	_who[n.get_instance_id()] = r
	return r

func _drop_record(k: int) -> void:
	var r: Dictionary = _who[k]
	for q in ["say", "bang"]:
		if r[q] != null and is_instance_valid(r[q]):
			r[q].queue_free()
	if r.p != null and is_instance_valid(r.p) and not r.p in _fallen:
		r.p.queue_free()
	_who.erase(k)

func _give(p: Person, hand: String, what: String) -> void:
	if what == "" or not GRIP.has(what):
		p.drop(hand)
		return
	var b := Mesh3.new()
	b.cell = 0.0
	Furniture.held(b, what)
	var n := Node3D.new()
	b.finish(n, mats.by_kind)
	var g: Array = GRIP[what]
	n.transform = Transform3D(Basis.from_euler(g[1]), g[0])
	p.hold(hand, n)

func _physics_process(_dt: float) -> void:
	if world == null or get_tree().paused:
		return
	for r in _who.values():
		if is_instance_valid(r.n):
			r.a = r.b
			r.b = r.n.position
	_na = _nb
	_nb = world.nash.position
	if _na.distance_to(_nb) > 40.0:
		_na = _nb

var _na := Vector2.ZERO
var _nb := Vector2.ZERO

## Everybody the game has in the room gets a figure; those it took away lose theirs.
func _sync_all(jump := false) -> void:
	var live := {}
	for n in world.enemies + world._people + [world._scene_npc]:
		if n != null and is_instance_valid(n) and not n.is_queued_for_deletion():
			live[n.get_instance_id()] = n
	for n in world._room_nodes:
		if is_instance_valid(n) and (n is Guard or n is Shooter) and not n.is_queued_for_deletion():
			live[n.get_instance_id()] = n
	for k in _who.keys():
		if not live.has(k):
			_drop_record(k)
	for k in live:
		if not _who.has(k):
			_record(live[k])
	for n in world._room_nodes:
		if is_instance_valid(n) and n is Birds:
			var known := false
			for f in _flock:
				known = known or f[0] == n
			if not known:
				_add_birds(n)
	if jump:
		_na = world.nash.position
		_nb = _na

func _process(dt: float) -> void:
	if world == null or room == null or shell == null:
		return
	_mouse()
	if get_tree().paused:
		return
	_frame += 1
	_watch_speed(dt)
	var u := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	_sync_all()
	_nash(dt, u)
	for r in _who.values():
		_actor(r, dt, u)
	for p in _still:
		if p.has_meta("dwayne"):
			var d: Vector3 = nash_at - p.position
			p.rotation.y = lerp_angle(p.rotation.y, atan2(d.x, d.z) if d.length() < 5.0 else 0.0, dt * 3.0)
			p.look(nash_at + Vector3(0, 1.6, 0) if d.length() < 5.0 else Vector3.INF)
	var j := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if j.length() > 0.18 and playing():
		camera.turn(-j.x * dt * 3.0, -j.y * dt * 2.0)
	var aim := playing() and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and mouse_look or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.5)
	camera.aiming = move_toward(camera.aiming, 1.0 if aim else 0.0, dt * 6.0)
	camera.shake = world._shake
	camera.tick(dt)
	_make_way()
	bits.tick(dt)
	_wander_lights(dt)
	update_look()
	mats.by_kind.led.set_shader_parameter("clock", world._clock)
	if _dome.visible:
		_dome.position = camera.cam.global_position
		_dome_mat.set_shader_parameter("clock", world._clock)
	_dyn_t -= dt
	if _dyn_t <= 0.0:
		_dyn_t = 0.08
		_update_dyn()
	_marker()
	_effects(dt)

func _update_dyn() -> void:
	for d in furniture.dyn:
		(d[1] as Callable).call()
	if world.nash.armor_kind == "vest" and not nash_p.wears("hivis"):
		nash_p.take_off("riot")
		nash_p.wear("hivis", mats)
	elif world.nash.armor_kind == "riot" and not nash_p.wears("riot"):
		nash_p.take_off("hivis")
		nash_p.wear("riot", mats)
	elif world.nash.armor_kind == "":
		nash_p.take_off("hivis")
		nash_p.take_off("riot")
	for h in [["party", "hat_party"], ["chef", "hat_chef"]]:
		if world.nash.inv.hat_worn == h[0] and not nash_p.wears("riot"):
			nash_p.wear(h[1], mats)
		else:
			nash_p.take_off(h[1])

func _nash(dt: float, u: float) -> void:
	var n = world.nash
	var p := _na.lerp(_nb, u)
	nash_at = Vector3(p.x * PX, 0, p.y * PX)
	nash_p.visible = not n.in_locker and not camera.close
	nash_p.global_position = nash_at
	var w: String = n.inv.equipped
	if w != _hold:
		_hold = w
		_give(nash_p, "hand_r", w)
		nash_p.idle_clip = "Pistol_Idle_Loop" if w == "pistol" else "Idle_Loop"
	var speed: float = n.velocity.length() * PX
	var to: Vector2 = n.aim
	if camera.aiming > 0.5 and speed < 0.3:
		to = camera.ahead2()
	_nash_yaw = lerp_angle(_nash_yaw, atan2(to.x, to.y), 1.0 - exp(-14.0 * dt))
	nash_p.rotation.y = _nash_yaw
	# what he does with his hands
	if n._cooldown > _was_cool + 0.01:
		_swing_n += 1
		match w:
			"pistol":
				nash_p.act("Pistol_Shoot", 0.32, 0.04)
			"fist":
				nash_p.act("Punch_Cross" if _swing_n % 2 else "Punch_Jab", 0.36, 0.05, 0.12, 0.85)
			"coolant":
				nash_p.act("OverhandThrow", 0.55, 0.06, 0.25, 0.9)
			"knife":
				nash_p.act("Punch_Cross", 0.30, 0.04, 0.12, 0.85)
			_:
				nash_p.act("Sword_Attack", 0.46, 0.05, 0.15, 0.85)
		_was_cool = n._cooldown
	_was_cool = minf(_was_cool, n._cooldown)
	if n._invuln > _was_inv + 0.3 and n.hp < n.MAX_HP:
		nash_p.act("Hit_Chest", 0.38, 0.05)
	_was_inv = n._invuln
	if n.hp <= 0 and not nash_p.frozen:
		nash_p.act("Death01", 1.6, 0.1)
		nash_p.frozen = true
	elif n.hp > 0 and nash_p.frozen:
		nash_p.frozen = false
	if world._search_prop != null and nash_p.acting <= 0.0:
		var low: bool = is_instance_valid(world._search_prop) and world._search_prop.kind in ["corpse", "body", "boxes", "desk", "crate", "pallet"]
		nash_p.play("Fixing_Kneeling" if low else "Interact", 0.2)
	else:
		nash_p.walk_at(speed)
	# the torch: on his shoulder, pointing where the camera looks
	var d := camera.ahead()
	_torch.look_at_from_position(nash_at + Vector3(0, 1.45, 0) + d * 0.35 + d.cross(Vector3.UP).normalized() * 0.16, nash_at + Vector3(0, 1.45, 0) + d * 6.0 + Vector3(0, -0.3, 0))
	_near.position = nash_at + Vector3(0, 2.3, 0) - Vector3(d.x, 0, d.z) * 0.9
	var near := Vector3.INF
	var bd := 5.0
	for e in _who.values():
		if e.n is Walker and not e.down:
			var q: float = e.p.global_position.distance_to(nash_at)
			if q < bd:
				bd = q
				near = e.p.head()
	nash_p.look(near if near != Vector3.INF else nash_at + Vector3(0, 1.55, 0) + camera.ahead() * 4.0)

func _actor(r: Dictionary, dt: float, u: float) -> void:
	var n: Node2D = r.n
	var p: Person = r.p
	if r.down:
		return
	var at2: Vector2 = (r.a as Vector2).lerp(r.b, u)
	p.global_position = Vector3(at2.x * PX, 0, at2.y * PX)
	var v: Vector2 = (r.b - r.a) / maxf(0.001, get_physics_process_delta_time())
	r.v = (r.get("v", Vector2.ZERO) as Vector2).lerp(v, 1.0 - exp(-10.0 * dt))
	var speed: float = (r.v as Vector2).length() * PX
	var face: Vector2 = n._facing
	if speed > 0.25:
		face = r.v
	if n is Walker:
		_infected(r, n, p, speed, face, dt)
	elif n is Guard:
		_guard(r, n, p, speed, face)
	elif n is Shooter:
		if n.state == Shooter.S.AIM and n._aim != null and is_instance_valid(n._aim):
			face = n._aim.position - n.position
		if n.state == Shooter.S.DOWN or n.state == Shooter.S.DEAD:
			_fall(r, n.state == Shooter.S.DEAD)
		else:
			p.walk_at(speed)
	elif n is Npc:
		_survivor(r, n, p, speed, face)
	if not r.down:
		p.rotation.y = lerp_angle(p.rotation.y, atan2(face.x, face.y), 1.0 - exp(-9.0 * dt))
		var d: float = p.global_position.distance_to(nash_at)
		p.look(nash_at + Vector3(0, 1.5, 0) if d < 7.0 and not (n is Walker and n.is_crawler) else Vector3.INF)

func _infected(r: Dictionary, n: Node2D, p: Person, speed: float, face: Vector2, dt: float) -> void:
	var S: Dictionary = Walker.S
	var st: int = n.state
	var fresh: bool = st != r.st
	r.st = st
	p.eyes.set_shader_parameter("glare", 1.0 if st == S.WINDUP or n._spot > 0.0 else 0.0)
	r.frost = move_toward(float(r.get("frost", 0.0)), 1.0 if n._slow_t > 0.0 else 0.0, dt * 2.5)
	p.shine("frost", r.frost)
	r.hit = move_toward(float(r.get("hit", 0.0)), 0.0, dt * 5.0)
	p.shine("hit", r.hit)
	match st:
		S.WINDUP:
			if fresh:
				var secs: float = maxf(0.3, n._timer)
				if n.kind == "brute":
					p.act("M_Smash", secs * 1.5, 0.12, 0.05, 0.62)
				elif not n.is_crawler:
					p.act("Zombie_Scratch", secs * 1.45, 0.12)
		S.STAGGER:
			if fresh and not n.is_crawler:
				p.act("Hit_Head" if randf() < 0.5 else "Hit_Chest", 0.45, 0.05)
		S.SHRIEK:
			p.play("Zombie_Idle_Loop", 0.15)
			p.ap.speed_scale = 3.0
		S.DORMANT:
			p.play("M_Lie" if not n.is_runner else "Sitting_Idle_Loop", 0.2)
			p.eyes.set_shader_parameter("sick", 0.3)
			return
		S.FEED:
			p.play("Fixing_Kneeling", 0.2)
			return
		S.DIG:
			if p.acting <= 0.0:
				p.act("Zombie_Scratch", 0.8, 0.1)
		_:
			p.eyes.set_shader_parameter("sick", 1.0)
			p.walk_at(speed)
	# "!" when it has just seen somebody
	_bang_over(r, p, n._spot > 0.0, Color(0.3, 0.95, 1.0))

func _guard(r: Dictionary, n: Node2D, p: Person, speed: float, _face: Vector2) -> void:
	var S: Dictionary = Guard.S
	var fresh: bool = n.state != r.st
	r.st = n.state
	if n.state == S.DOWN or n.state == S.DEAD:
		_fall(r, n.state == S.DEAD)
		return
	if fresh and n.state == S.WINDUP:
		p.act("Sword_Attack", maxf(0.35, n._timer) * 1.35, 0.1, 0.0, 0.8)
	elif fresh and n.state == S.STAGGER:
		p.act("Hit_Chest", 0.4, 0.05)
	p.walk_at(speed)
	_bang_over(r, p, n.state == S.WARN, Color(1.0, 0.8, 0.2))

func _survivor(r: Dictionary, n: Node2D, p: Person, speed: float, _face: Vector2) -> void:
	if n.down:
		_fall(r, true)
		return
	match n.pose:
		"cower":
			p.play("M_Defeated" if absi(hash(n.id)) % 2 else "Crouch_Idle_Loop", 0.3)
			if p.clip == p.real("M_Defeated") and p.ap.current_animation_position > p.ap.current_animation_length * 0.9:
				p.ap.speed_scale = 0.0
		"sit":
			p.play("Sitting_Idle_Loop", 0.3)
		"panic":
			p.idle_clip = "M_Argue"
			p.run_clip = "M_HurtRun"
			p.run_pace = 3.7
			p.walk_at(speed)
		"phone":
			p.idle_clip = "Idle_TalkingPhone_Loop"
			p.walk_at(speed)
		_:
			p.idle_clip = "Idle_Talking_Loop" if n._bark_t > 0.0 else "Idle_Loop"
			p.walk_at(speed if not n.scripted else maxf(speed, 1.0))
	# what they say
	var on: bool = n._bark_t > 0.0 and n.bark != "" and not n.down
	if on:
		if r.say == null:
			r.say = _words(26, Color.WHITE)
			r.say.offset.y = 70.0 * (absi(hash(n.id)) % 3)      # two who shout side by side do not cover each other
		r.say.text = tr(n.bark)
		r.say.position = p.head() + Vector3(0, 0.34, 0)
		r.say.modulate.a = clampf(n._bark_t * 3.0, 0.0, 1.0)
		r.say.outline_modulate.a = r.say.modulate.a
	elif r.say != null:
		r.say.queue_free()
		r.say = null

func _words(size: int, c: Color) -> Label3D:
	var l := Label3D.new()
	l.font_size = size * 2
	l.pixel_size = 0.0009
	l.fixed_size = true
	l.outline_size = 14
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 3
	l.outline_render_priority = 2
	l.width = 640.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(l)
	return l

func _bang_over(r: Dictionary, p: Person, on: bool, c: Color) -> void:
	if on:
		if r.bang == null:
			r.bang = _words(46, c)
			r.bang.text = "!"
		r.bang.position = p.head() + Vector3(0, 0.30, 0)
	elif r.bang != null:
		r.bang.queue_free()
		r.bang = null

## Somebody goes down for good (the figure stays where it falls).
func _fall(r: Dictionary, dead: bool) -> void:
	if r.down:
		return
	r.down = true
	for k in ["say", "bang"]:
		if r[k] != null:
			r[k].queue_free()
			r[k] = null
	var p: Person = r.p
	if _frame < 3:
		p.rest_at("Death01")
	else:
		p.act(["Death01", "M_Die", "M_FallFlat"][randi() % 3], 1.3, 0.12)
		p.frozen = true
	p.look(Vector3.INF)
	if dead:
		p.bleed(0.8)
		bits.blood(p.global_position, Vector3.UP, randf() * TAU, 1.7, 1.7, 3 + randi() % 2, 0.15)

## The camera's way: whoever stands in it is only a shadow.
func _make_way() -> void:
	var c := camera.cam.global_position
	for r in _who.values():
		var d: float = Vector2(r.p.global_position.x - c.x, r.p.global_position.z - c.z).length()
		r.p.ghost(d < (0.75 if r.p.ghosted else 0.60) and not camera.in_shot())

# ---------------------------------------------------------------- what the world tells

func _drops(at: Vector3, n: int, push: Vector3, speed: float) -> void:
	for i in n:
		var v := (push + Vector3(randf_range(-1, 1), randf_range(-0.2, 1.1), randf_range(-1, 1)) * 0.55) * speed * randf_range(0.35, 1.0)
		var s := randf_range(0.012, 0.038)
		bits.bit(at + Vector3(randf_range(-0.08, 0.08), randf_range(-0.1, 0.1), randf_range(-0.08, 0.08)), {"v": v, "g": 9.0, "life": randf_range(0.4, 0.9), "s": s, "s2": s * 0.7, "c": RED, "floor": true})

## The flat game's particle calls (last_shift2_fx.gd burst / flash / spray) end here.
func burst(pos: Vector2, color: Color, count: int, speed: float, life: float, size: float) -> void:
	var at := Vector3(pos.x * PX, 1.15, pos.y * PX)
	if color.r > color.g * 2.5:
		_drops(at, count, Vector3(0, 0.25, 0), speed * PX * 0.8)
	elif color.a <= 0.6:
		if world.nash.velocity.length() > 100.0 and randf() < 0.5:
			at.y = 0.05
			bits.bit(at, {"soft": true, "v": Vector3(0, 0.12, 0), "life": 0.7, "s": 0.12, "s2": 0.42, "c": Color(0.8, 0.8, 0.8, 0.10)})
	elif color.b > 0.95 and count > 20:
		for i in 16:             # cold burst
			var a := randf() * TAU
			bits.bit(at + Vector3(0, -0.5, 0), {"soft": true, "v": Vector3(cos(a), 0.35, sin(a)) * randf_range(0.8, 3.2), "drag": 2.2, "life": randf_range(0.7, 1.4), "s": 0.4, "s2": 1.5, "c": Color(0.88, 0.94, 1.0, 0.42), "glow": 0.25})
	else:
		for i in count:          # sparks, chips of glass
			var v := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1)) * speed * PX * 0.75
			bits.bit(at, {"v": v, "g": 7.0, "life": life * randf_range(0.6, 1.5), "s": 0.022 * size / 2.5, "s2": 0.008, "c": Color(color.r, color.g, color.b), "glow": 1.0 if color.g > 0.8 and color.b < 0.7 else 0.35, "floor": true})

func spray(pos: Vector2, dir: Vector2, count: int) -> void:
	var at := Vector3(pos.x * PX, 1.25, pos.y * PX)
	var d := Vector3(dir.x, 0.15, dir.y).normalized()
	_drops(at, count, d, 4.2)
	# and on the wall behind, if there is one
	var q := PhysicsRayQueryParameters3D.create(at, at + d * 2.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.5:
		var s := randf_range(0.5, 1.1)
		bits.blood(hit.position, hit.normal, randf() * TAU, s, s, randi() % 3, 0.1)

func splat(pos: Vector2, r: float, dir: Vector2) -> void:
	var at := Vector3(pos.x * PX, 0, pos.y * PX)
	if shell.wall_at(int(floorf(at.x)), int(floorf(at.z))):
		return
	var s := clampf(r * 0.17, 0.16, 1.5)
	if dir != Vector2.ZERO:
		bits.blood(at + Vector3(dir.x, 0, dir.y) * s * 0.5, Vector3.UP, atan2(-dir.y, dir.x), s * 1.7, s * 1.1, 5 + randi() % 2, 0.05)
	else:
		bits.blood(at, Vector3.UP, randf() * TAU, s, s, randi() % 3, 0.05)

func on_hit(n: Node2D) -> void:
	var r = _who.get(n.get_instance_id())
	if r != null:
		r.hit = 1.0

## An infected (or a guard, a person) dies: the figure plays its fall and stays on the floor.
func on_dead(n: Node2D) -> void:
	if not _who.has(n.get_instance_id()):
		return
	var r: Dictionary = _who[n.get_instance_id()]
	var p: Person = r.p
	var crawler: bool = n is Walker and n.is_crawler
	if not r.down:
		_fall(r, true)
	p.shine("hit", 0.0)
	p.shine("frost", 0.0)
	if n is Walker:
		p.eyes.set_shader_parameter("sick", 0.25)
		p.eyes.set_shader_parameter("glare", 0.0)
		if crawler:
			p.rest_at("M_Crawl", 0.3)
	_fallen.append(p)
	_who.erase(n.get_instance_id())
	while _fallen.size() > 9:
		var old = _fallen.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func on_got_up(pos: Vector2) -> void:
	var at := Vector3(pos.x * PX, 0, pos.y * PX)
	for p in _fallen.duplicate() + _who.values().filter(func(r): return r.down).map(func(r): return r.p):
		if is_instance_valid(p) and p.global_position.distance_to(at) < 0.8:
			_fallen.erase(p)
			for k in _who.keys():
				if _who[k].p == p:
					_who[k].p = null
					_who.erase(k)
			p.queue_free()

func trace(a: Vector2, b: Vector2) -> void:
	var from := Vector3(a.x * PX, 1.36, a.y * PX)
	var to := Vector3(b.x * PX, 1.25, b.y * PX)
	var d := to - from
	if d.length() < 0.6:
		return
	from += d.normalized() * 0.55
	_bang.position = from + Vector3(0, 0.1, 0)
	_bang.light_energy = 5.0
	_bang.visible = true
	for i in 3:
		bits.bit(from, {"v": d.normalized() * randf_range(0.3, 1.5), "life": 0.07, "s": 0.16 + 0.10 * i, "s2": 0.05, "c": Color(1.0, 0.82, 0.45), "glow": 1.0})
	bits.bit(from, {"soft": true, "v": Vector3(0, 0.35, 0) + d.normalized() * 0.4, "life": 0.9, "s": 0.10, "s2": 0.5, "c": Color(0.8, 0.8, 0.8, 0.22)})
	var mi := MeshInstance3D.new()
	var c := BoxMesh.new()
	c.size = Vector3(0.012, 0.012, (to - from).length())
	mi.mesh = c
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.8, 0.4, 0.8)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.look_at_from_position((from + to) * 0.5, to)
	_lines.append([mi, 0.06])

func toss(from: Vector2, to: Vector2, secs: float) -> void:
	var b := Mesh3.new()
	b.cell = 0.0
	Furniture.held(b, "coolant")
	var n := Node3D.new()
	b.finish(n, mats.by_kind)
	add_child(n)
	var a := Vector3(from.x * PX, 1.5, from.y * PX)
	var z := Vector3(to.x * PX, 0.2, to.y * PX)
	var tw := create_tween()
	tw.tween_method(func(k: float):
		n.position = a.lerp(z, k) + Vector3(0, sin(k * PI) * 0.7, 0)
		n.rotation = Vector3(k * 13.0, k * 5.0, 0), 0.0, 1.0, secs)
	tw.tween_callback(n.queue_free)

func cloud(at: Vector2, radius: float, life: float) -> void:
	_clouds.append([Vector3(at.x * PX, 0.4, at.y * PX), radius * PX, life, 0.0])

func shooter_fired(n: Node2D, to: Vector2) -> void:
	var r = _who.get(n.get_instance_id())
	if r != null:
		r.p.act("Pistol_Shoot", 0.3, 0.04)
	trace(n.position, to)

func _effects(dt: float) -> void:
	_bang.light_energy = move_toward(_bang.light_energy, 0.0, dt * 60.0)
	_bang.visible = _bang.light_energy > 0.0
	for l in _lines.duplicate():
		l[1] -= dt
		if l[1] <= 0.0:
			l[0].queue_free()
			_lines.erase(l)
	for c in _clouds.duplicate():
		c[2] -= dt
		c[3] -= dt
		if c[2] <= 0.0:
			_clouds.erase(c)
		elif c[3] <= 0.0:
			c[3] = 0.09
			var a := randf() * TAU
			var r: float = sqrt(randf()) * c[1]
			bits.bit(c[0] + Vector3(cos(a) * r, randf_range(-0.2, 0.7), sin(a) * r), {"soft": true, "v": Vector3(cos(a + 1.5), 0.1, sin(a + 1.5)) * 0.25, "life": 1.7, "s": 0.8, "s2": 1.7,
				"c": Color(0.86, 0.93, 1.0, 0.30 * clampf(c[2], 0.0, 1.0)), "glow": 0.2})
	_steam_t -= dt
	if _steam_t <= 0.0 and not furniture.steam.is_empty():
		_steam_t = 0.16
		var at: Vector3 = furniture.steam[randi() % furniture.steam.size()]
		if at.distance_to(nash_at) < 13.0:
			bits.bit(at, {"soft": true, "v": Vector3(randf_range(-0.15, 0.15), randf_range(0.25, 0.6), randf_range(0.0, 0.3)), "life": 2.2, "s": 0.22, "s2": 1.1, "c": Color(0.92, 0.94, 0.98, 0.16)})
	for f in _flock.duplicate():
		if not is_instance_valid(f[0]):
			for m in f[1]:
				m.queue_free()
			_flock.erase(f)
			continue
		var bs: Array = f[0]._birds
		for i in mini(bs.size(), f[1].size()):
			var q: Dictionary = bs[i]
			var m: Node3D = f[1][i]
			m.position = Vector3(q.p.x * PX, q.get("h", 0.0) + (0.05 if q.hop.length() > 0.5 and not f[0].flying else 0.0), q.p.y * PX)
			var way: Vector2 = q.v if f[0].flying else (q.hop if q.hop.length() > 1.0 else Vector2(q.flip, 0.35))
			m.rotation.y = lerp_angle(m.rotation.y, atan2(way.x, way.y), dt * 8.0)
			m.rotation.x = 0.55 if q.peck > 0.0 else 0.0
			var wing := sin(world._clock * 24.0 + i) * 0.9 if f[0].flying else -1.25
			(m.get_child(1) as Node3D).rotation.z = wing
			(m.get_child(2) as Node3D).rotation.z = -wing

func _add_birds(n) -> void:
	var out: Array = []
	var c := Color("23232a") if n.crows else Color("8d939c")
	for q in n._birds:
		var o := Node3D.new()
		room.add_child(o)
		for k in 3:
			var b := Mesh3.new()
			b.cell = 0.0
			b.use("plastic", c if k == 0 else c.darkened(0.25))
			if k == 0:
				b.lathe(Vector3(0, 0.10, -0.12), [Vector2(0.0001, 0.0), Vector2(0.035, 0.05), Vector2(0.055, 0.13), Vector2(0.03, 0.21), Vector2(0.0001, 0.23)], 8, Basis(Vector3.RIGHT, PI * 0.5))
				b.box(Vector3(0, 0.17, 0.10), Vector3(0.05, 0.05, 0.055), 0.018)
				b.box(Vector3(0, 0.10, -0.15), Vector3(0.05, 0.01, 0.10))
				b.use("plastic", Color("d9a35a"))
				b.box(Vector3(0, 0.165, 0.145), Vector3(0.012, 0.012, 0.04))
				b.box(Vector3(0.015, 0.03, 0), Vector3(0.008, 0.07, 0.008))
				b.box(Vector3(-0.015, 0.03, 0), Vector3(0.008, 0.07, 0.008))
			else:
				var s := 1.0 if k == 1 else -1.0
				b.box(Vector3(s * 0.10, 0.0, -0.01), Vector3(0.19, 0.012, 0.10), 0.004)
			var part := Node3D.new()
			b.finish(part, mats.by_kind)
			if k > 0:
				part.position = Vector3(0.03 if k == 1 else -0.03, 0.12, 0)
			o.add_child(part)
		out.append(o)
	_flock.append([n, out])

# ---------------------------------------------------------------- the marker, looking around, speed

func _marker() -> void:
	var t = world.hint_prop
	var s = world._search_prop
	if s != null and is_instance_valid(s):
		t = s
	if t == null or not is_instance_valid(t) or world.nash.in_locker or not playing(true):
		_mark.visible = false
		return
	var c: Vector2 = t.rect_px().get_center() * PX
	var fy: float = furniture.facing(t.data.rect, t.kind) if not t.data.has("pos") else 0.0
	var tall: float = {"corpse": 0.55, "body": 0.55, "desk": 1.15, "boxes": 1.0, "cake": 1.35, "npc_dwayne": 2.15, "chiller": 1.4, "workbench": 1.25}.get(t.kind, 1.55)
	_mark.position = Vector3(c.x, tall + 0.02 * sin(world._clock * 4.0), c.y)
	if not t.kind in ["corpse", "body", "cake", "chiller", "npc_dwayne"]:
		var deep: float = (t.data.rect as Rect2i).size.y if absf(cos(fy)) > 0.5 else (t.data.rect as Rect2i).size.x
		_mark.position += Vector3(sin(fy), 0, cos(fy)) * (deep * 0.5 - 0.15)
	_mark.visible = true
	_mark_mat.set_shader_parameter("fill", t.search_progress)

## Is the player steering right now (no pause, no panel, no scene)?
func playing(searching := false) -> bool:
	return not (get_tree().paused or world.kit_up or world._modal_open or world._bag_open or world._map_open or world._end_ready or world.state.ended
		or world._controls.wheel_open or world._scene_active) or (searching and world._search_prop != null)

func _mouse() -> void:
	var touch: bool = world._controls._touch_seen or DisplayServer.is_touchscreen_available()
	var want: bool = not touch and playing() and DisplayServer.window_is_focused() and DisplayServer.get_name() != "headless" and not OS.has_environment("LS3_TEST")
	if want and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not want and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_look = want
	if not want and _lmb:
		_lmb = false
		Input.action_release("l3_action_b")

var _lmb := false

func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _lmb:
		Input.action_release("l3_action_b")

func _input(e: InputEvent) -> void:
	if world == null:
		return
	if mouse_look:
		if e is InputEventMouseMotion:
			var k := 0.0026 * lerpf(1.0, 0.55, camera.aiming)
			camera.turn(-e.relative.x * k, -e.relative.y * k)
		elif e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_LEFT:
				_lmb = e.pressed
				if e.pressed:
					Input.action_press("l3_action_b")
				else:
					Input.action_release("l3_action_b")
				get_viewport().set_input_as_handled()
			elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and world.nash.inv.weapons.size() > 1:
				world._equip(world.nash.inv.cycle_weapon())
		return
	# a finger on the right half that is on no button turns the camera
	if e is InputEventScreenTouch:
		if e.pressed and playing() and e.position.x > get_viewport().get_visible_rect().size.x * 0.42 and not _on_button(e.position):
			_fingers[e.index] = e.position
		elif not e.pressed:
			_fingers.erase(e.index)
	elif e is InputEventScreenDrag and _fingers.has(e.index):
		var u := get_viewport().get_visible_rect().size.y
		var d: Vector2 = e.position - _fingers[e.index]
		_fingers[e.index] = e.position
		camera.turn(-d.x / u * 3.4, -d.y / u * 2.2)

func _on_button(at: Vector2) -> bool:
	for n in world._controls.tap_regions:
		if Rect2(world._controls.tap_regions[n]).has_point(at):
			return true
	var pad = world._controls._pad
	if pad != null and is_instance_valid(pad) and pad.has_method("_hit"):
		return not (pad._hit(at) as Dictionary).is_empty()
	var v := get_viewport().get_visible_rect().size
	return at.x > v.x - 330.0 and at.y > v.y - 300.0

## If it stays slow for a few seconds, the 3D picture gets coarser (the words and buttons stay sharp).
func _watch_speed(dt: float) -> void:
	if _frame < 90 or DisplayServer.get_name() == "headless" or OS.has_environment("LS3_TEST"):
		return
	_slow = lerpf(_slow, 1.0 if dt > 0.036 else 0.0, 0.02)
	if _slow > 0.7:
		_slow = 0.0
		var v := get_viewport()
		if v.scaling_3d_scale > 0.46:
			v.scaling_3d_scale = maxf(0.45, v.scaling_3d_scale * 0.86)

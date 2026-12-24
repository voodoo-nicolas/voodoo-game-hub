extends Node3D

## Air Hockey in real 3D: the air table in a neon arcade, lit by a lamp over the table.
## Lives in a SubViewport of air_hockey_game.gd, which owns the engine, the HUD and the
## kit; this node only shows the engine's state (`show_state`) and plays the effects.
##
## Owner 2026-12-12: "the paddle colour matches the table cover", "not a view from above...
## more 1st person, more 3d", "make something for the background", "make the board bigger".
## Owner 2026-12-13: "make the board bigger, and if we can do it from more of a 1st person
## point of view that would be better" -> a real camera standing at your end of the table,
## the near rails just off the screen sides.
##
## Engine table units (W x H = 100 x 190) map to metres at S: x across, y away from the far
## goal; the table's centre is the world origin, its surface y = 0, you stand at +z.
## Views: "player" (first person behind your mallet), "top" (two players, or picked in
## Options), "attract" (menus: a slow wide shot of the arcade while a demo puck glides).
## Cheap on phones: one spot light with shadows, a few small omni lights, every effect a
## shader or CPUParticles3D, no textures but one 128 px puck sticker.

const AhEngine = preload("res://scripts/games/air_hockey/air_hockey_engine.gd")

const S := 0.01                      # metres per engine unit
const HW := AhEngine.W * S / 2.0     # table half width / half length (m)
const HL := AhEngine.H * S / 2.0
const RW := 0.06                     # rail width / height (m)
const RH := 0.05
const MALLET_H := 0.03
const PUCK_H := 0.016
const FLOOR_Y := -0.78
const HFOV := 56.0                   # first person: horizontal field of view (degrees)
const LAMP_Y := 2.15                 # the lamp over the table (above every camera but the top view)
const TRAIL_N := 26

const RED := Color("ff3048")
const BLUE := Color("2f7dff")
const ORANGE := Color("ffae2b")
const NEON := [Color("ff2bd6"), Color("29e6ff"), Color("ffae2b"), Color("7dff3a"), Color("9b4dff")]

var voodoo := false
var view := "attract"
var hud_px := 120.0                  # screen px kept free at the top for the HUD (game sets it)
var demo := true                     # menus: the puck glides by itself

var cam: Camera3D
var env: Environment
var lamp: SpotLight3D
var surface_mat: ShaderMaterial
var carpet_mat: ShaderMaterial
var wall_mat: ShaderMaterial
var rail_mat: StandardMaterial3D
var led_mat: StandardMaterial3D
var body_mat: StandardMaterial3D
var ceiling: Node3D                  # lamp fixture + string lights: hidden in the top view (they'd block it)
var _player_tf := Transform3D(Basis(), Vector3(0, 1.2, 1.0))
var fill_lights: Array = []
var mallets: Array = []              # Node3D per player (pivot at the base)
var mallet_mats: Array = []
var glows: Array = []                # coloured pads under each mallet
var puck: Node3D
var puck_body_mat: StandardMaterial3D
var puck_top_mat: StandardMaterial3D
var puck_light: OmniLight3D
var sticker_vp: SubViewport
var sticker: Control
var trail_mesh: ImmediateMesh
var trail_mat: StandardMaterial3D
var trail: Array = []                # recent puck positions (world), newest last
var trail_hue := 0.0
var sparks: CPUParticles3D
var puffs: CPUParticles3D
var goal_burst: CPUParticles3D
var confetti: CPUParticles3D
var goal_light: OmniLight3D

var _t := 0.0
var _rest: Transform3D               # camera pose of the current view
var _rest_fov := 60.0
var _move_t := 1.0                   # 0..1 while the camera glides to a new view
var _from: Transform3D
var _from_fov := 60.0
var _shake := 0.0
var _aside := 0.0                    # camera slide (m) that moves the table left on a wide Landing
var _flash := 0.0
var _flash_col := Color.WHITE
var _flash_goal := 0.0               # engine y of the goal that flashed
var _hit := Vector3(0, 0, -10)       # surface ripple: x, y (engine units), age (s)
var _spawn := 1.0                    # puck drop-in after a face-off (0..1)
var _squash := [0.0, 0.0]
var _last_puck := Vector2.ZERO
var _demo_p := Vector2(50, 95)
var _demo_v := Vector2(70, 110)
var _laid := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # menus animate while the kit pauses the tree

# ---------- first drawing, one shader at a time ----------

## The first drawing of each shader compiles it: up to seconds each on a slow PC, and all at once they
## froze the hub's intro video on a black screen (owner 2026-12-21). So the pieces start hidden and
## show up group by group, one shader per step.
var _warm: Array = []                # groups of hidden nodes still to show
var _warm_probe: MeshInstance3D      # a speck with the puck trail's material (the trail starts empty)

var my_color := RED              # your mallet: a subscriber can pick another colour
var built := false                   # until then the view is empty; set_view / set_skin only keep the choice
var _todo: Array = [_build_env, _build_room, _build_table, _build_pieces, _build_fx]
var _groups := {}                    # shader key -> its nodes, while they wait

## Builds the next part of the arcade (hidden), or shows the next group of pieces; false when all is in.
func warm_step() -> bool:
	if not _todo.is_empty():
		(_todo.pop_front() as Callable).call()
		if _todo.is_empty():
			built = true
			set_skin(voodoo)
			set_view(view, true)
			_warm_probe = _box(Vector3.ONE * 0.001, Vector3(0, -0.1, 0), trail_mat)
		for n in find_children("*", "GeometryInstance3D", true, false):
			if n.visible:
				var key := _shader_key(n)
				if not _groups.has(key):
					_groups[key] = []
					_warm.append(_groups[key])
				_groups[key].append(n)
				n.visible = false
		return true
	if _warm.is_empty():
		if _warm_probe != null:
			_warm_probe.queue_free()
			_warm_probe = null
		return false
	for n in _warm.pop_front():
		n.visible = true
	return true

## Two pieces with the same key share one compiled shader.
static func _shader_key(n: GeometryInstance3D) -> String:
	var m: Material = n.material_override
	if m == null and "mesh" in n and n.mesh is PrimitiveMesh:
		m = n.mesh.material
	if m is ShaderMaterial:
		return str(m.shader.get_instance_id())
	if m is StandardMaterial3D:
		return "%d %d %d %d %d %s %s" % [m.transparency, m.shading_mode, m.blend_mode, m.cull_mode, m.billboard_mode, m.emission_enabled, m.clearcoat_enabled]
	return n.get_class()

# ---------- public ----------

## Table point in engine units -> world (on the surface, or h metres above it).
static func w3(p: Vector2, h: float = 0.0) -> Vector3:
	return Vector3((p.x - AhEngine.W / 2.0) * S, h, (p.y - AhEngine.H / 2.0) * S)

## Screen point (viewport px) -> engine units, where the touch ray meets the mallets' grip height.
func screen_to_table(p: Vector2) -> Vector2:
	if cam == null:
		return Vector2(AhEngine.W / 2.0, AhEngine.H)
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var gh := MALLET_H
	if absf(d.y) < 0.0001:
		return Vector2(AhEngine.W / 2.0, AhEngine.H)
	var k := (gh - o.y) / d.y
	if k < 0.0:
		k = 50.0  # above the horizon: far away
	var w := o + d * k
	return Vector2(w.x / S + AhEngine.W / 2.0, w.z / S + AhEngine.H / 2.0)

## "player" / "top" / "attract"; glide there unless instant.
func set_view(v: String, instant: bool = false) -> void:
	view = v
	demo = v == "attract"
	if not built:
		return
	ceiling.visible = v != "top"
	_fit()
	if instant:
		_move_t = 1.0
		cam.global_transform = _rest
		cam.fov = _rest_fov
	else:
		_from = cam.global_transform
		_from_fov = cam.fov
		_move_t = 0.0
	trail.clear()

func set_skin(on: bool) -> void:
	voodoo = on
	if not built:
		return
	var surf_far := Color("0d0a1c") if on else Color("cdd6e2")
	var surf_near := Color("191230") if on else Color("e9eef5")
	surface_mat.set_shader_parameter("far_col", surf_far)
	surface_mat.set_shader_parameter("near_col", surf_near)
	surface_mat.set_shader_parameter("line_col", Color("9b4dff") if on else Color("3f4f73"))
	surface_mat.set_shader_parameter("mid_col", Color("ff2bd6") if on else Color("8a5cff"))
	surface_mat.set_shader_parameter("hole_col", Color("b48cff", 0.35) if on else Color("7a8aa3", 0.55))
	surface_mat.set_shader_parameter("glow", 1.6 if on else 0.0)
	surface_mat.set_shader_parameter("rough", 0.45 if on else 0.42)
	rail_mat.albedo_color = Color("0b0912") if on else Color("1c2236")
	rail_mat.metallic = 0.4 if on else 0.55
	var edge := Color("ff2bd6") if on else Color("9b4dff")
	led_mat.albedo_color = edge
	led_mat.emission = edge
	body_mat.albedo_color = Color("07060c") if on else Color("10131d")
	carpet_mat.set_shader_parameter("tint", 1.25 if on else 1.0)
	wall_mat.set_shader_parameter("top_col", Color("040208") if on else Color("08061a"))
	wall_mat.set_shader_parameter("bot_col", Color("1a0a26") if on else Color("231446"))
	env.ambient_light_color = Color("5a3a8c") if on else Color("7f86b8")
	env.ambient_light_energy = 0.35 if on else 0.4
	lamp.light_color = Color("d6c2ff") if on else Color("fff3e0")
	lamp.light_energy = 3.2 if on else 2.3
	for p in 2:
		var m: StandardMaterial3D = mallet_mats[p]
		var c: Color = my_color if p == 0 else BLUE
		m.albedo_color = c
		m.emission = c   # emission stays enabled (off = 0): switching it would compile another shader
		m.emission_energy_multiplier = 0.35 if on else 0.0
		(glows[p].material_override as ShaderMaterial).set_shader_parameter("col", Color(c, 0.55 if on else 0.22))
	puck_body_mat.albedo_color = Color("1a1420") if on else Color("0b0c10")
	puck_light.light_color = ORANGE
	puck_light.light_energy = 0.9 if on else 0.35
	_draw_sticker()
	trail.clear()

## Positions every piece from the engine (call each frame while playing).
func show_state(e, delta: float) -> void:
	_place(e.mallets[0], e.mallets[1], e.puck, e.puck_v, e.mallet_v, delta)

## Effects for the engine's events.
func on_hit(at: Vector2, speed: float, who: int) -> void:
	_hit = Vector3(at.x, at.y, 0.0)
	sparks.global_position = w3(at, PUCK_H)
	sparks.amount = 14 if speed > 160.0 else 8
	sparks.color = ORANGE.lerp(Color.WHITE, 0.4) if not voodoo else Color.from_hsv(trail_hue, 0.8, 1.0)
	sparks.restart()
	if who >= 0 and who < 2:
		_squash[who] = 1.0
	if speed > 200.0:
		_shake = maxf(_shake, 0.25)

func on_wall(at: Vector2) -> void:
	puffs.global_position = w3(at, PUCK_H)
	puffs.restart()

## p = 1 bottom player scored (in the far goal), 2 = top player (in the near goal).
func on_goal(p: int) -> void:
	var gy := 0.0 if p == 1 else AhEngine.H
	var col := RED if p == 1 else BLUE
	_flash = 1.0
	_flash_col = col
	_flash_goal = gy
	goal_light.global_position = w3(Vector2(AhEngine.W / 2.0, gy), 0.15)
	goal_light.light_color = col
	goal_burst.global_position = w3(Vector2(AhEngine.W / 2.0, gy), 0.02)
	goal_burst.color = col.lightened(0.3)
	goal_burst.restart()
	_shake = 0.6
	trail.clear()
	_spawn = 0.0

## The match ended: confetti over the table in the winner's colour.
func celebrate(col: Color) -> void:
	confetti.global_position = Vector3(0, 0.9, 0)
	confetti.color = col
	confetti.restart()

# ---------- frame ----------

func _process(delta: float) -> void:
	if not built:
		return
	_t += delta
	var s := get_viewport().get_visible_rect().size
	if s != _laid and s.x > 10.0:
		_laid = s
		_fit_player(s)
		_fit()
		if _move_t >= 1.0:
			cam.global_transform = _rest
			cam.fov = _rest_fov
	# camera: glide between views, slow drift in the menus, a short shake on goals
	if view == "attract":
		_fit()
	if _move_t < 1.0:
		_move_t = minf(1.0, _move_t + delta / 0.75)
		var k := 1.0 - pow(1.0 - _move_t, 3.0)
		cam.global_transform = _from.interpolate_with(_rest, k)
		cam.fov = lerpf(_from_fov, _rest_fov, k)
	elif view == "attract":
		cam.global_transform = _rest
		cam.fov = _rest_fov
	_shake = maxf(0.0, _shake - delta * 1.8)
	var sk := _shake * _shake * 0.012
	# the menu on a wide window has its buttons on the right: the table moves left of them
	var aside := 0.62 if view == "attract" and s.x > s.y * 1.2 else 0.0
	_aside = lerpf(_aside, aside, minf(1.0, delta * 5.0))
	cam.h_offset = _aside + sin(_t * 47.0) * sk
	cam.v_offset = cos(_t * 39.0) * sk
	if demo:
		_demo_step(delta)
	# surface effects
	_flash = maxf(0.0, _flash - delta * 0.9)
	_hit.z += delta
	surface_mat.set_shader_parameter("flash", Vector4(_flash_col.r, _flash_col.g, _flash_col.b, _flash))
	surface_mat.set_shader_parameter("flash_y", _flash_goal)
	surface_mat.set_shader_parameter("hit", _hit)
	goal_light.light_energy = _flash * 3.0
	goal_light.visible = _flash > 0.01
	if voodoo:
		trail_hue = fposmod(trail_hue + delta * 0.6, 1.0)
		puck_light.light_color = Color.from_hsv(trail_hue, 0.7, 1.0)

## The menus' demo rally: the puck glides and bounces, the mallets follow it lazily.
func _demo_step(delta: float) -> void:
	_demo_p += _demo_v * delta
	if _demo_p.x < 8.0 or _demo_p.x > AhEngine.W - 8.0:
		_demo_v.x = -_demo_v.x
		_demo_p.x = clampf(_demo_p.x, 8.0, AhEngine.W - 8.0)
	if _demo_p.y < 26.0 or _demo_p.y > AhEngine.H - 26.0:
		_demo_v.y = -_demo_v.y
		_demo_p.y = clampf(_demo_p.y, 26.0, AhEngine.H - 26.0)
		var who := 1 if _demo_p.y < AhEngine.H / 2.0 else 0
		_squash[who] = 1.0
	var m0 := Vector2(lerpf(50.0, _demo_p.x, 0.7), AhEngine.H - 18.0)
	var m1 := Vector2(lerpf(50.0, _demo_p.x, 0.7), 18.0)
	_place(m0, m1, _demo_p, _demo_v, [Vector2.ZERO, Vector2.ZERO], delta)

func _place(m0: Vector2, m1: Vector2, pk: Vector2, pv: Vector2, mv: Array, delta: float) -> void:
	var ms := [m0, m1]
	for p in 2:
		var n: Node3D = mallets[p]
		n.position = w3(ms[p])
		# lean into the motion; squash on a hit
		var v: Vector2 = mv[p]
		var lean := Vector3(v.y, 0, -v.x) * 0.0004
		n.rotation = Vector3(clampf(lean.x, -0.14, 0.14), 0, clampf(lean.z, -0.14, 0.14))
		_squash[p] = maxf(0.0, _squash[p] - delta * 6.0)
		var q: float = sin(_squash[p] * PI) * 0.18
		n.scale = Vector3(1.0 + q, 1.0 - q, 1.0 + q)
		glows[p].position = w3(ms[p], 0.001)
	_spawn = minf(1.0, _spawn + delta * 2.5)
	var sp := 1.0 - pow(1.0 - _spawn, 3.0)
	puck.position = w3(pk, (1.0 - sp) * 0.25)
	puck.scale = Vector3.ONE * maxf(0.05, sp)
	puck.rotation.y += pv.length() * delta * 0.03
	puck_light.position = w3(pk, 0.06)
	if pk.distance_to(_last_puck) > 30.0:
		trail.clear()  # face-off jump
	_last_puck = pk
	trail.append(w3(pk, PUCK_H * 0.6))
	if trail.size() > TRAIL_N:
		trail.pop_front()
	_draw_trail(pv.length())

## The puck's tail: an orange streak when it's fast (Classic), a rainbow (Skull mode).
func _draw_trail(speed: float) -> void:
	trail_mesh.clear_surfaces()
	var n := trail.size()
	var a := 1.0 if voodoo else clampf((speed - 80.0) / 140.0, 0.0, 1.0)
	if n < 3 or a <= 0.0:
		return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var r := AhEngine.PUCK_R * S
	for i in n:
		var p: Vector3 = trail[i]
		var nx: Vector3 = trail[mini(i + 1, n - 1)]
		var pv: Vector3 = trail[maxi(i - 1, 0)]
		var dir := (nx - pv)
		dir.y = 0.0
		if dir.length() < 0.0001:
			dir = Vector3(0, 0, 1)
		var side := Vector3(-dir.z, 0, dir.x).normalized()
		var u := float(i) / (n - 1)
		var w := r * (0.15 + 0.85 * u) * (1.1 if voodoo else 0.9)
		var c := Color.from_hsv(fposmod(trail_hue + u * 0.8, 1.0), 0.9, 1.0) if voodoo else ORANGE
		c.a = u * u * a * (0.9 if voodoo else 0.55)
		trail_mesh.surface_set_color(c)
		trail_mesh.surface_add_vertex(p + side * w)
		trail_mesh.surface_set_color(c)
		trail_mesh.surface_add_vertex(p - side * w)
	trail_mesh.surface_end()

# ---------- camera ----------

## Camera pose for the current view and screen.
func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	if s.x < 10.0 or s.y < 10.0:
		return
	match view:
		"top":
			_fit_top(s)
		"player":
			_rest = _player_tf
			_rest_fov = HFOV
			cam.keep_aspect = Camera3D.KEEP_WIDTH
		_:
			var a := sin(_t * 0.11) * 0.55
			var r := 2.05
			var pos := Vector3(sin(a) * r, 1.15, cos(a) * r + 0.2)
			_rest = Transform3D(Basis(), pos).looking_at(Vector3(0, -0.3, -0.25), Vector3.UP)
			_rest_fov = 58.0 if s.y > s.x else 48.0
			cam.keep_aspect = Camera3D.KEEP_WIDTH if s.y > s.x else Camera3D.KEEP_HEIGHT

## Two players: straight down, the whole table (rails too) under the HUD, near player at the bottom.
func _fit_top(s: Vector2) -> void:
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var fov := 30.0
	var f := (s.y / 2.0) / tan(deg_to_rad(fov) / 2.0)    # px per (m / distance)
	var area := s.y - hud_px - 16.0
	var need_w := (HW + RW + 0.03) * 2.0
	var need_l := (HL + RW + 0.03) * 2.0
	var dist := maxf(f * need_w / (s.x - 12.0), f * need_l / area)
	var ppm := f / dist
	var shift := (hud_px - 8.0) / 2.0 / ppm   # push the table down, clear of the HUD
	_rest = Transform3D(Basis(), Vector3(0, dist, -shift)).looking_at(Vector3(0, 0, -shift), Vector3(0, 0, -1))
	_rest_fov = fov

## First person: your mallet's row spans the screen width (rails just off the sides), the near
## rail sits at the bottom edge and the far goal just under the HUD. Solved numerically: for
## each pitch the camera slides along its up axis until the near rail lands; the pitch whose
## far rail lands nearest its mark wins. A few hundred projections, only on resize.
func _fit_player(s: Vector2) -> void:
	var f := (s.x / 2.0) / tan(deg_to_rad(HFOV) / 2.0)
	var zm := HL - AhEngine.MALLET_R * S            # your mallet's home row
	var dm := HW * f / (s.x / 2.0)                    # depth that fits that row to the width
	var near_pt := Vector3(0, RH, HL + RW)
	var far_pt := Vector3(0, RH, -HL - RW)
	var near_y := s.y * 1.03
	var far_y := hud_px + (s.y - hud_px) * 0.1
	var best := INF
	var best_t := Transform3D()
	var th := 0.25
	while th < 1.35:
		var fw := Vector3(0, -sin(th), -cos(th))
		var up := Vector3(0, cos(th), -sin(th))
		var lo := -3.0
		var hi := 3.0
		var pos := Vector3.ZERO
		for i in 30:
			var v := (lo + hi) / 2.0
			pos = Vector3(0, 0, zm) - fw * dm - up * v
			var y := _proj_y(near_pt, pos, fw, up, f, s)
			if y > near_y:
				lo = v   # near rail too low on screen: the mallet row goes lower too
			else:
				hi = v
		var err := absf(_proj_y(far_pt, pos, fw, up, f, s) - far_y)
		if pos.y > 0.12 and pos.z > HL - 0.06 and err < best:   # leaning over your end rail at most
			best = err
			best_t = Transform3D(Basis(Vector3(1, 0, 0), up, -fw), pos)
		th += 0.01
	if best < INF:
		_player_tf = best_t

static func _proj_y(p: Vector3, pos: Vector3, fw: Vector3, up: Vector3, f: float, s: Vector2) -> float:
	var d := p - pos
	var depth := maxf(d.dot(fw), 0.001)
	return s.y / 2.0 - f * d.dot(up) / depth

# ---------- building ----------

func _build_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("04030a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Glow loses the Vulkan device on older Adreno drivers (Galaxy A52, Ancient Assassins aa_world.gd 2026-12-13)
	var gpu := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu and gpu.to_int() < 700) and not weak_gpu()
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = not weak_gpu()
	env.fog_light_color = Color("140a26")
	env.fog_density = 0.05
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 30.0
	cam.current = true
	add_child(cam)
	# the lamp over the table: the one light with shadows
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0, LAMP_Y, 0)
	lamp.rotation_degrees = Vector3(-90, 0, 0)
	lamp.spot_range = 3.6
	lamp.spot_angle = 40.0
	lamp.spot_angle_attenuation = 0.6
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.5
	add_child(lamp)
	# coloured fills from the arcade cabinets (no shadows)
	for side in [-1.0, 1.0]:
		var o := OmniLight3D.new()
		o.position = Vector3(side * 1.9, 0.6, -1.6)
		o.light_color = NEON[0] if side < 0 else NEON[1]
		o.omni_range = 3.0
		o.light_energy = 1.1
		add_child(o)
		fill_lights.append(o)

## The small graphics chips built into cheap Intel PCs: the full look is far too heavy for them.
static func weak_gpu() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

func _mat(col: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.emission_enabled = true   # black: the same shader as _glow_mat, one less to compile
	m.emission = Color.BLACK
	return m

func _glow_mat(col: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _box(size: Vector3, at: Vector3, m: Material, parent: Node3D = self) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	b.mesh = bm
	b.position = at
	b.material_override = m
	parent.add_child(b)
	return b

## Arcade room: blacklight carpet, dark walls, arcade cabinets, string lights, dust in the lamp.
func _build_room() -> void:
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 14)
	floor_.mesh = pm
	floor_.position = Vector3(0, FLOOR_Y, 0)
	carpet_mat = ShaderMaterial.new()
	carpet_mat.shader = _shader(CARPET)
	floor_.material_override = carpet_mat
	add_child(floor_)
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = _shader(WALL)
	for w in [[Vector3(0, 1.2, -3.6), 0.0, 12.0], [Vector3(-3.6, 1.2, 0), PI / 2.0, 10.0], [Vector3(3.6, 1.2, 0), -PI / 2.0, 10.0]]:
		var wall := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(w[2], 4.2)
		wall.mesh = q
		wall.position = w[0]
		wall.rotation.y = w[1]
		wall.material_override = wall_mat
		add_child(wall)
	# arcade cabinets along the back wall and down the sides
	var screen_sh := _shader(SCREEN)
	var k := 0
	for x in [-3.0, -2.2, 2.2, 3.0]:
		_cabinet(Vector3(x, FLOOR_Y, -3.15), 0.0, NEON[k % NEON.size()], screen_sh, k)
		k += 1
	for z in [-2.2, -1.2, -0.2]:
		_cabinet(Vector3(-3.15, FLOOR_Y, z), PI / 2.0, NEON[k % NEON.size()], screen_sh, k)
		k += 1
		_cabinet(Vector3(3.15, FLOOR_Y, z), -PI / 2.0, NEON[k % NEON.size()], screen_sh, k)
		k += 1
	ceiling = Node3D.new()
	add_child(ceiling)
	# string lights: three sagging garlands, one MultiMesh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bulb := SphereMesh.new()
	bulb.radius = 0.035
	bulb.height = 0.07
	bulb.radial_segments = 8
	bulb.rings = 4
	mm.mesh = bulb
	var per := 22
	mm.instance_count = per * 3
	var i := 0
	for zz in [-2.6, -1.3, 0.0]:
		for j in per:
			var u := float(j) / (per - 1)
			var x := lerpf(-3.5, 3.5, u)
			var y := 2.7 - 0.35 * (1.0 - pow(2.0 * u - 1.0, 2.0))
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(x, y, zz)))
			mm.set_instance_color(i, NEON[(i * 3) % NEON.size()])
			i += 1
	var lights := MultiMeshInstance3D.new()
	lights.multimesh = mm
	var lm := ShaderMaterial.new()
	lm.shader = _shader(BULB)
	lights.material_override = lm
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ceiling.add_child(lights)
	# the lamp: housing, glowing underside, a faint light cone with dust drifting in it
	_box(Vector3(0.7, 0.08, 1.6), Vector3(0, LAMP_Y + 0.07, 0), _mat(Color("15121f"), 0.5, 0.6), ceiling)
	_box(Vector3(0.62, 0.01, 1.5), Vector3(0, LAMP_Y + 0.025, 0), _glow_mat(Color("fff1d6"), 2.4), ceiling)
	for x in [-0.25, 0.25]:
		_box(Vector3(0.01, 1.0, 0.01), Vector3(x, LAMP_Y + 0.6, 0), _mat(Color("222222")), ceiling)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.95
	cm.height = LAMP_Y
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 24
	cone.mesh = cm
	cone.position = Vector3(0, LAMP_Y / 2.0, 0)
	cone.scale = Vector3(1.0, 1.0, 1.55)
	var cmat := ShaderMaterial.new()
	cmat.shader = _shader(CONE)
	cone.material_override = cmat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ceiling.add_child(cone)
	var dust := CPUParticles3D.new()
	dust.amount = 36
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.6, 0.6, 1.1)
	dust.position = Vector3(0, 0.75, 0)
	dust.gravity = Vector3(0, -0.006, 0)
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.01
	dust.initial_velocity_max = 0.04
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.2
	dust.mesh = _spark_mesh(0.008)
	dust.color = Color(1, 0.95, 0.85, 0.35)
	dust.color_ramp = _fade_ramp()
	add_child(dust)

## One arcade cabinet standing on the floor at `at`, facing +z rotated by `rot`.
func _cabinet(at: Vector3, rot: float, col: Color, screen_sh: Shader, k: int) -> void:
	var c := Node3D.new()
	c.position = at
	c.rotation.y = rot
	add_child(c)
	_box(Vector3(0.62, 1.75, 0.62), Vector3(0, 0.875, 0), _mat(Color("1b1233"), 0.7), c)
	_box(Vector3(0.66, 0.2, 0.66), Vector3(0, 1.82, 0.02), _glow_mat(col, 1.6), c)       # marquee
	_box(Vector3(0.7, 0.06, 0.3), Vector3(0, 0.98, 0.38), _mat(Color("2b2050"), 0.5), c)  # control panel
	for j in 3:
		_box(Vector3(0.05, 0.03, 0.05), Vector3(-0.15 + 0.15 * j, 1.02, 0.4), _glow_mat(NEON[(k + j + 1) % NEON.size()], 2.0), c)
	var scr := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.42)
	scr.mesh = q
	scr.position = Vector3(0, 1.36, 0.312)
	scr.rotation.x = -0.12
	var sm := ShaderMaterial.new()
	sm.shader = screen_sh
	sm.set_shader_parameter("col", col)
	sm.set_shader_parameter("seed", float(k) * 1.37)
	scr.material_override = sm
	c.add_child(scr)

## The air table: surface (markings in a shader), rails with LED strips, goal mouths, body, legs.
func _build_table() -> void:
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2.0, HL * 2.0)
	top.mesh = pm
	surface_mat = ShaderMaterial.new()
	surface_mat.shader = _shader(SURFACE)
	top.material_override = surface_mat
	add_child(top)
	rail_mat = _mat(Color("1c2236"), 0.28, 0.55)
	led_mat = _glow_mat(Color("9b4dff"), 2.6)
	body_mat = _mat(Color("10131d"), 0.55, 0.3)
	var gw := AhEngine.GOAL_W * S / 2.0
	var seg := HW + RW - gw
	# side rails
	for sx in [-1.0, 1.0]:
		_box(Vector3(RW, RH, HL * 2.0 + RW * 2.0), Vector3(sx * (HW + RW / 2.0), RH / 2.0, 0), rail_mat)
		_box(Vector3(0.008, 0.006, HL * 2.0), Vector3(sx * (HW + 0.004), RH + 0.003, 0), led_mat)
	# end rails, split by the goal mouths
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var cx: float = sx * (gw + seg / 2.0)
			_box(Vector3(seg, RH, RW), Vector3(cx, RH / 2.0, sz * (HL + RW / 2.0)), rail_mat)
			_box(Vector3(seg - RW, 0.006, 0.008), Vector3(sx * (gw + (seg - RW) / 2.0), RH + 0.003, sz * (HL + 0.004)), led_mat)
		# goal pocket (dark) and the goal line in the defender's colour
		_box(Vector3(gw * 2.0, 0.06, RW), Vector3(0, -0.035, sz * (HL + RW / 2.0)), _mat(Color("020308"), 0.9))
		var gc := RED if sz > 0.0 else BLUE
		_box(Vector3(gw * 2.0, 0.004, 0.01), Vector3(0, 0.002, sz * (HL - 0.004)), _glow_mat(gc, 3.0))
	# body under the surface, legs, a glowing skirt strip and the puck-return slot
	_box(Vector3(HW * 2.0 + RW * 2.0 + 0.02, 0.22, HL * 2.0 + RW * 2.0 + 0.02), Vector3(0, -0.111, 0), body_mat)
	for sz in [-1.0, 1.0]:
		_box(Vector3(HW * 2.0 + RW * 2.0 + 0.03, 0.012, 0.012), Vector3(0, -0.15, sz * (HL + RW + 0.012)), led_mat)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.012, 0.012, HL * 2.0 + RW * 2.0 + 0.03), Vector3(sx * (HW + RW + 0.012), -0.15, 0), led_mat)
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.09, -FLOOR_Y - 0.22, 0.09), Vector3(sx * (HW - 0.02), (FLOOR_Y - 0.22) / 2.0, sz * (HL - 0.05)), body_mat)
	_box(Vector3(gw * 1.6, 0.05, 0.02), Vector3(0, -0.09, HL + RW + 0.002), _mat(Color("020308"), 0.9))

func _build_pieces() -> void:
	var glow_sh := _shader(RADIAL)
	for p in 2:
		var root := Node3D.new()
		add_child(root)
		var m := _mat(RED if p == 0 else BLUE, 0.22, 0.05)
		m.clearcoat_enabled = true
		m.clearcoat = 0.6
		mallet_mats.append(m)
		var r := AhEngine.MALLET_R * S
		_cyl(root, r, r, MALLET_H, MALLET_H / 2.0, m)
		_cyl(root, r * 0.97, r * 0.97, 0.004, MALLET_H + 0.002, _mat(Color(1, 1, 1, 1), 0.2, 0.6))   # chrome rim
		_cyl(root, r * 0.72, r * 0.72, 0.004, MALLET_H + 0.004, m)
		_cyl(root, r * 0.36, r * 0.42, 0.07, MALLET_H + 0.035, m)                                    # grip
		var cap := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = r * 0.4
		sp.height = r * 0.8
		sp.radial_segments = 16
		sp.rings = 8
		cap.mesh = sp
		cap.position = Vector3(0, MALLET_H + 0.07, 0)
		cap.material_override = m
		root.add_child(cap)
		mallets.append(root)
		var g := MeshInstance3D.new()
		var gp := PlaneMesh.new()
		gp.size = Vector2(r * 4.4, r * 4.4)
		g.mesh = gp
		var gm := ShaderMaterial.new()
		gm.shader = glow_sh
		g.material_override = gm
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		glows.append(g)
	puck = Node3D.new()
	add_child(puck)
	var pr := AhEngine.PUCK_R * S
	puck_body_mat = _mat(Color("0b0c10"), 0.3, 0.1)
	_cyl(puck, pr, pr, PUCK_H, PUCK_H / 2.0, puck_body_mat)
	# the sticker on top: an orange ring (Classic) or a skull (Skull mode), drawn once into 128 px
	sticker_vp = SubViewport.new()
	sticker_vp.size = Vector2i(128, 128)
	sticker_vp.transparent_bg = true
	sticker_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sticker_vp)
	sticker = Control.new()
	sticker.size = Vector2(128, 128)
	sticker.draw.connect(_on_sticker_draw)
	sticker_vp.add_child(sticker)
	var top := MeshInstance3D.new()
	var tp := PlaneMesh.new()
	tp.size = Vector2(pr * 2.0, pr * 2.0)
	top.mesh = tp
	top.position = Vector3(0, PUCK_H + 0.0008, 0)
	puck_top_mat = StandardMaterial3D.new()
	puck_top_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	puck_top_mat.albedo_texture = sticker_vp.get_texture()
	puck_top_mat.emission_enabled = true
	puck_top_mat.emission_texture = sticker_vp.get_texture()
	puck_top_mat.roughness = 0.3
	top.material_override = puck_top_mat
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puck.add_child(top)
	puck_light = OmniLight3D.new()
	puck_light.omni_range = 0.35
	add_child(puck_light)

func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, y: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 28
	c.rings = 1
	mi.mesh = c
	mi.position = Vector3(0, y, 0)
	mi.material_override = m
	parent.add_child(mi)
	return mi

func _draw_sticker() -> void:
	if sticker == null:
		return
	puck_top_mat.emission_energy_multiplier = 0.9 if voodoo else 0.25
	sticker.queue_redraw()
	sticker_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _on_sticker_draw() -> void:
	var c := Vector2(64, 64)
	var vd = load("res://scripts/common/voodoo.gd") if voodoo and ResourceLoader.exists("res://scripts/common/voodoo.gd") else null
	if vd != null:
		sticker.draw_circle(c, 62, vd.INK)
		vd.draw_skull(sticker, c, 108, vd.BONE, vd.INK, Color(0, 0, 0, 0))
		sticker.draw_arc(c, 60, 0, TAU, 48, Color("ff2bd6"), 5.0)
	else:
		sticker.draw_arc(c, 40, 0, TAU, 48, ORANGE, 16.0)
		sticker.draw_circle(c + Vector2(-20, -22), 7, Color(1, 1, 1, 0.5))

func _build_fx() -> void:
	trail_mesh = ImmediateMesh.new()
	var tm := MeshInstance3D.new()
	tm.mesh = trail_mesh
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.vertex_color_use_as_albedo = true
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tmat.no_depth_test = false
	tm.material_override = tmat
	trail_mat = tmat
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tm)
	sparks = _burst(12, 0.35, 0.5, 1.4, 0.012, Vector3(0, -2.0, 0))
	puffs = _burst(6, 0.3, 0.2, 0.5, 0.01, Vector3.ZERO)
	puffs.color = Color(1, 1, 1, 0.6)
	goal_burst = _burst(48, 0.9, 0.6, 2.4, 0.02, Vector3(0, -1.5, 0))
	goal_burst.direction = Vector3(0, 1, 0)
	goal_burst.spread = 70.0
	confetti = _burst(90, 2.6, 0.4, 1.6, 0.03, Vector3(0, -0.6, 0))
	confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	confetti.emission_box_extents = Vector3(HW, 0.1, HL * 0.8)
	confetti.angular_velocity_min = -360.0
	confetti.angular_velocity_max = 360.0
	confetti.hue_variation_min = -0.15
	confetti.hue_variation_max = 0.15
	goal_light = OmniLight3D.new()
	goal_light.omni_range = 1.2
	goal_light.visible = false
	add_child(goal_light)

func _burst(n: int, life: float, v0: float, v1: float, size: float, grav: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = grav
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.mesh = _spark_mesh(size)
	p.color_ramp = _fade_ramp()
	p.local_coords = false
	add_child(p)
	return p

func _spark_mesh(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	return q

func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	return g

static var _shaders := {}

static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	return _shaders[code]

# ---------- shaders ----------

## The air table: printed markings, air holes, a goal flash that sweeps up the table, a ripple
## where the puck was hit. Works in engine units (tp) from the vertex position.
const SURFACE := "shader_type spatial;
uniform vec3 far_col : source_color = vec3(0.87, 0.9, 0.94);
uniform vec3 near_col : source_color = vec3(0.96, 0.97, 0.99);
uniform vec3 line_col : source_color = vec3(0.37, 0.43, 0.56);
uniform vec3 mid_col : source_color = vec3(0.54, 0.36, 1.0);
uniform vec4 hole_col : source_color = vec4(0.48, 0.54, 0.64, 0.55);
uniform float glow = 0.0;
uniform float rough = 0.18;
uniform vec4 flash = vec4(0.0);
uniform float flash_y = 0.0;
uniform vec3 hit = vec3(0.0, 0.0, 9.0);
varying vec2 tp;
void vertex() { tp = VERTEX.xz / 0.01 + vec2(50.0, 95.0); }
float band(float d, float w) { float aa = fwidth(d) + 0.001; return 1.0 - smoothstep(w * 0.5 - aa, w * 0.5 + aa, abs(d)); }
float disc(float d, float r) { float aa = fwidth(d) + 0.001; return 1.0 - smoothstep(r - aa, r + aa, d); }
void fragment() {
	vec3 col = mix(far_col, near_col, tp.y / 190.0);
	float lines = 0.0;
	float mid = 0.0;
	mid = max(mid, band(tp.y - 95.0, 1.4));
	lines = max(lines, band(length(tp - vec2(50.0, 95.0)) - 18.0, 1.1));
	mid = max(mid, disc(length(tp - vec2(50.0, 95.0)), 2.8));
	for (int i = 0; i < 4; i++) {
		vec2 c = vec2(i % 2 == 0 ? 22.0 : 78.0, i < 2 ? 47.5 : 142.5);
		float d = length(tp - c);
		mid = max(mid, disc(d, 2.0));
		lines = max(lines, band(d - 8.5, 0.7) * 0.5);
	}
	lines = max(lines, band(length(tp - vec2(50.0, 0.0)) - 22.3, 1.0));
	lines = max(lines, band(length(tp - vec2(50.0, 190.0)) - 22.3, 1.0));
	vec2 g = vec2(100.0 / 16.0, 190.0 / 30.0);
	vec2 cell = abs(fract(tp / g) - 0.5) * g;
	float hole = disc(length(cell), 0.38) * hole_col.a;
	col = mix(col, hole_col.rgb, hole);
	col = mix(col, line_col, lines);
	col = mix(col, mid_col, mid);
	// goal flash: a band of light running up the table from the goal, plus a tint
	float fd = abs(tp.y - flash_y);
	float sweep = band(fd - (1.0 - flash.a) * 220.0, 26.0) * flash.a;
	vec3 em = flash.rgb * (sweep * 1.6 + flash.a * 0.25);
	// hit ripple
	float rr = length(tp - hit.xy) - hit.z * 90.0;
	em += vec3(1.0, 0.85, 0.6) * band(rr, 2.5) * max(0.0, 1.0 - hit.z * 2.5) * 0.8;
	em += (line_col * lines + mid_col * mid) * glow;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	EMISSION = em;
}"

## Blacklight carpet: dark with neon confetti that glows a little.
const CARPET := "shader_type spatial;
uniform float tint = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 56.0;
	vec2 id = floor(p);
	vec2 f = fract(p) - 0.5;
	float r = h(id);
	float a = r * 6.283;
	vec2 q = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * (f - (vec2(h(id + 3.1), h(id + 7.7)) - 0.5) * 0.5);
	float shape = r < 0.33 ? step(abs(q.x), 0.18) * step(abs(q.y), 0.05)
		: (r < 0.66 ? step(length(q), 0.09) : step(abs(q.y - 0.08 * sin(q.x * 20.0)), 0.03) * step(abs(q.x), 0.22));
	float pick = h(id + 1.3);
	vec3 c = pick < 0.2 ? vec3(1.0, 0.17, 0.84) : (pick < 0.4 ? vec3(0.16, 0.9, 1.0) : (pick < 0.6 ? vec3(0.49, 1.0, 0.23) : (pick < 0.8 ? vec3(1.0, 0.68, 0.17) : vec3(0.61, 0.3, 1.0))));
	ALBEDO = vec3(0.025, 0.018, 0.05);
	ROUGHNESS = 0.95;
	EMISSION = c * shape * 0.45 * tint;
}"

## The walls: a dark vertical gradient with faint panel seams.
const WALL := "shader_type spatial;
render_mode unshaded;
uniform vec3 top_col : source_color = vec3(0.03, 0.02, 0.1);
uniform vec3 bot_col : source_color = vec3(0.14, 0.08, 0.27);
void fragment() {
	vec3 c = mix(top_col, bot_col, UV.y);
	float seam = step(0.985, fract(UV.x * 9.0));
	ALBEDO = c + seam * 0.02;
}"

## Arcade cabinet screens: a scrolling attract mode of colour bars and scanlines.
const SCREEN := "shader_type spatial;
render_mode unshaded;
uniform vec4 col : source_color = vec4(1.0);
uniform float seed = 0.0;
void fragment() {
	float t = TIME * 0.7 + seed;
	float bars = step(0.5, fract(UV.y * 6.0 + t)) * 0.35;
	float blob = smoothstep(0.25, 0.0, length(UV - vec2(0.5 + 0.3 * sin(t * 1.3), 0.5 + 0.25 * cos(t * 0.9))));
	float scan = 0.75 + 0.25 * sin(UV.y * 160.0);
	vec3 c = col.rgb * (0.25 + bars) + vec3(1.0) * blob * 0.6;
	ALBEDO = c * scan * 1.6;
}"

const BULB := "shader_type spatial;
render_mode unshaded;
void fragment() { ALBEDO = COLOR.rgb * 2.2; }"

## The lamp's light cone: faint, brighter at the top and towards its middle.
const CONE := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = vec3(1.0, 0.95, 0.85) * edge * (0.03 + 0.05 * UV.y);
}"

## A soft round glow lying on the table (under each mallet).
const RADIAL := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.2, 0.3, 0.3);
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = col.rgb * pow(max(0.0, 1.0 - d), 2.0) * col.a;
}"

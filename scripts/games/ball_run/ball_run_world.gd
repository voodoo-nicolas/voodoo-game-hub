extends Node3D

## Ball Run's 3D view (owner 2026-12-02): a rain-soaked neon megacity at night.
## Reads ball_run_engine.gd every frame; builds the road in chunks (one surface
## mesh + one glowing-edge mesh per chunk), the ball (or the rolling skull in
## Skull Mode), its speed tail, the hazards, and the city: instanced towers with
## lit rooms, signs with invented glyphs (no real words), flying traffic.
## Draw calls stay low: towers, roofs, signs and traffic are one MultiMesh each, the tail
## is one ImmediateMesh; glow comes from the Environment (bloom on bright colours).
## 2026-12-30: colours per district, shaders and shapes live in ball_run_look.gd; no real
## lights and no lit materials any more (every shader carries its own light).
## 2026-12-30: levels with a "place" (engine.ZONES) leave the city: ball_run_places.gd draws the beach, the
## mountains... The arch into such a level (and out of it) is a portal: the world changes as the ball goes through.

const Look = preload("res://scripts/games/ball_run/ball_run_look.gd")
const Places = preload("res://scripts/games/ball_run/ball_run_places.gd")
const CH := 24                       # samples per road chunk
const LOOP_M := 48                   # every pattern on the road repeats in this many metres
const TOWERS := 700
const SIGNS := 260
const CARS := 72
const LANES := 9                     # lines of flying traffic
const SCHEMES := [
	[Color(0.1, 1.0, 0.95), Color(1.0, 0.2, 0.85)],    # teal / magenta
	[Color(1.0, 0.2, 0.85), Color(1.0, 0.55, 0.1)],    # magenta / orange
	[Color(1.0, 0.55, 0.1), Color(0.1, 1.0, 0.95)],    # orange / teal
]
const SKULL_SCHEMES := [
	[Color(0.25, 1.0, 0.4), Color(0.65, 0.2, 1.0)],
	[Color(0.65, 0.2, 1.0), Color(1.0, 0.35, 0.05)],
	[Color(1.0, 0.35, 0.05), Color(0.25, 1.0, 0.4)],
]
## Gap marks: where the road stops, where it carries on.
const GAP_COL := Color(1.0, 0.85, 0.2)
const LAND_COL := Color(0.3, 1.0, 0.45)
## One colour per hazard (owner 2026-12-12: "vary the obstacle colour so we know what we
## are looking at"; everything was red): blocks amber, saws red, lasers violet, speed traps lime.
const SAW_COL := Color(1.0, 0.12, 0.1)
const LASER_COL := Color(0.72, 0.3, 1.0)
const SLOW_COL := Color(0.7, 1.0, 0.1)
const GATE_COLORS := [Color(1.0, 0.2, 0.85), Color(0.15, 0.95, 1.0), Color(1.0, 0.85, 0.15)]

var engine
var voodoo := false
var env: Environment
var cam: Camera3D
var ball_root: Node3D       # follows the road frame
var ball: MeshInstance3D    # rolls
var ball_mat: ShaderMaterial
var ball_halo: MeshInstance3D   # soft light round the ball
var ball_halo_mat: StandardMaterial3D
var halo: MeshInstance3D    # gate colour ring
var shield_bubble: MeshInstance3D
var shield_mat: ShaderMaterial
var skull: Node3D
var fire: CPUParticles3D
var fx: CPUParticles3D       # the Shop effect (fire tail, sparkles...)
var fx_id := ""
var skull_ball := false     # the Shop's Skull ball (shows the skull in Classic too)
var tail_keep := 0.38       # seconds of road the tail covers
var tail_width := 1.0
var tail: MeshInstance3D
var tail_mesh: ImmediateMesh
var tail_pts: Array = []    # [position, clock]
var tail_col := Color(0.5, 1.0, 1.0)
var road_mat: ShaderMaterial
var glow_mat: ShaderMaterial
var prop_mat: ShaderMaterial
var aura_mat: ShaderMaterial
var sky_mat: ShaderMaterial
var sky: MeshInstance3D
var tinted: Array = []      # every material that uses the shared sky colours (Look.AIR)
var mood := {}              # the colours now (blended between two districts)
var mood_from := {}
var mood_to := {}
var mood_t := 1.0
var mood_zone := -1
var mood_skull := false
var places: Node3D          # the scenery outside the city
var place := ""             # where the ball is ("" = the city)
var fresh := false          # the road is being laid under a ball that is there already (new run)
var flash: MeshInstance3D   # the light of a portal
var flash_mat: StandardMaterial3D
var flash_t := 0.0
var mood_now := true        # the next change comes at once (new run)
var rain := 0.0             # how hard it rains on the ball right now, 0..1 (the game draws it)
var weak := false           # slow Intel graphics: no glow, fewer pixels
var sparks: Array = []
var spark_i := 0
var wave: MeshInstance3D
var wave_mat: StandardMaterial3D
var wave_t := 1.0
var wave_size := 1.0
var wave_col := Color.WHITE
var wave_up := false
var chunks := {}            # chunk index -> Node3D
var obj_nodes := {}         # object id -> Node3D
var towers: MultiMeshInstance3D
var roofs: MultiMeshInstance3D
var signs: MultiMeshInstance3D
var cars: MultiMeshInstance3D
var tower_i := 0
## Each tower's ground spot (x, z) and half size: towers that later road would run
## through are taken away (owner 2026-12-04: "the part through the buildings is weird").
var tower_spots := PackedVector3Array()
## Each tower's bottom and top height (y), for cutting a tunnel at road height.
var tower_ys := PackedVector2Array()
## Global road samples that run inside a building (a tunnel is drawn there).
var tunnel := {}
const TUNNEL_H := 6.6                 # tunnel roof above the road (the fast camera fits under)
var sign_i := 0
var car_lanes: Array = []   # {"o": Vector3, "d": Vector3, "v": float, "ph": float}
var rng := RandomNumberGenerator.new()
var clock := 0.0
var cam_ready := false
var cam_back := 6.5         # metres from the ball back to the camera
var mats := {}
var meshes := {}
var shaders := {}

func setup(e) -> void:
	engine = e
	rng.seed = 4242
	weak = Look.is_weak()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	# Weak Intel chips too, for speed: the soft light round the neon is drawn (AURA, _halo).
	env.glow_enabled = not Look.is_old_adreno() and not weak
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(2, 1.0)
	env.set_glow_level(4, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 70
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	sky_mat = _air_mat(Look.SKY)
	road_mat = _air_mat(Look.ROAD)
	glow_mat = _air_mat(Look.NEON)
	prop_mat = _air_mat(Look.PROP)
	aura_mat = ShaderMaterial.new()
	aura_mat.shader = Look.shader(Look.AURA)
	sky = MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 600.0
	dome.height = 1200.0
	dome.radial_segments = 32
	dome.rings = 16
	sky.mesh = dome
	sky.material_override = sky_mat
	sky.extra_cull_margin = 16384.0
	add_child(sky)
	_build_ball()
	_build_city()
	places = Places.new()
	add_child(places)
	places.setup(engine, _dot_mat(true))
	flash = MeshInstance3D.new()
	flash.mesh = _quad_mesh(Vector2(3.0, 3.0))
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.no_depth_test = true
	flash_mat.render_priority = 100
	flash.material_override = flash_mat
	flash_mat.albedo_color = Color(1, 1, 1, 0.0)
	flash.position = Vector3(0, 0, -0.4)
	flash.visible = false
	cam.add_child(flash)
	set_skin(false)

## How finely the 3D picture is drawn in a view of `px` pixels (the texts over it stay sharp).
func fit_view(vp: SubViewport, px: Vector2) -> void:
	var most := 480000.0 if weak else 2600000.0
	vp.scaling_3d_scale = clampf(sqrt(most / maxf(px.x * px.y, 1.0)), 0.45, 1.0)
	vp.msaa_3d = Viewport.MSAA_DISABLED if Look.is_old_adreno() else Viewport.MSAA_2X

## A material whose shader uses the shared sky colours (Look.AIR).
func _air_mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Look.shader(code)
	m.set_shader_parameter("noise", Look.noise())
	tinted.append(m)
	return m

## The colours of level kind `z`: a district of the city, or the place it is.
func _mood_of(z: int) -> Dictionary:
	var pl := str(engine.ZONES[z].get("place", ""))
	if pl != "":
		return places.mood(pl)
	var district := 0
	for i in z:
		if not (engine.ZONES[i] as Dictionary).has("place"):
			district += 1
	return Look.mood(district, voodoo)

## The world the ball is in now: the city, or one of the places. `through` = it came through a portal.
func _set_place(p: String, through: bool) -> void:
	var was := place
	place = p
	places.enter(p, float(engine.zone_y.get(engine.level(), (engine.pts[0] as Vector3).y)))
	var city := p == ""
	for n in [towers, roofs, signs, cars]:
		n.visible = city
	if was == "" or city:
		# An empty city to fill again (or to leave behind).
		tower_i = 0
		sign_i = 0
		tower_spots.fill(Vector3.ZERO)
		towers.multimesh.visible_instance_count = 0
		roofs.multimesh.visible_instance_count = 0
		signs.multimesh.visible_instance_count = 0
	sky.material_override = sky_mat if city else places.sky_mat
	road_mat.set_shader_parameter("surf", 0 if city else int(Places.PLACES[p].road))
	aura_mat.set_shader_parameter("power", 1.0 if city else float(Places.PLACES[p].aura))
	if not city:
		road_mat.set_shader_parameter("body_col", Places.lin3(Places.PLACES[p].body))
	# The road ahead is laid already: put this world's scenery along it.
	for c in chunks:
		var street: Node = chunks[c].get_node_or_null("street")
		if street:
			street.visible = city
		var mid: int = c * CH + CH / 2 - engine.s0
		if mid < 0 or mid >= engine.pts.size():
			continue
		if city:
			_add_towers(engine.pts[mid], engine.fwds[mid])
		else:
			places.fill(mid, true)
	if through:
		flash_t = 1.0
		var c := Color(portal_colour(p, was))
		flash_mat.albedo_color = c.lerp(Color.WHITE, 0.35)

## A portal shines in the colour of the place it leads to (out of a place: in the city's teal).
static func portal_colour(to: String, _from: String) -> String:
	return str(Places.PLACES[to].portal) if to != "" else "2cf0ff"

func _apply_mood() -> void:
	places.apply(mood)
	for m in tinted:
		for k in ["top", "haze", "low", "key", "fog"]:
			m.set_shader_parameter(k, mood[k])
	for k in ["cloud", "stars", "aurora", "moon", "sea"]:
		sky_mat.set_shader_parameter(k, mood[k])

## The district's colours come in over a couple of seconds; `now` = at once (a new run).
func _tick_mood(dt: float) -> void:
	var z := int(engine.zone)
	if z != mood_zone or mood_skull != voodoo:
		places.skull = z % 3 + 1 if voodoo else 0
		var pl := str(engine.ZONES[z].get("place", ""))
		var moved := pl != place or (pl != "" and (mood_now or z != mood_zone or mood_skull != voodoo))
		if moved:
			_set_place(pl, not mood_now and pl != place)
		places.prepare(str(engine.ZONES[(z + 1) % engine.ZONES.size()].get("place", "")))
		mood_from = mood if not mood.is_empty() else _mood_of(z)
		mood_to = _mood_of(z)
		mood_t = 1.0 if mood_now or mood.is_empty() or moved else 0.0
		mood_zone = z
		mood_skull = voodoo
		mood = Look.blend(mood_from, mood_to, mood_t)
		_apply_mood()
	elif mood_t < 1.0:
		mood_t = 1.0 if mood_now else minf(1.0, mood_t + dt / 2.5)
		mood = Look.blend(mood_from, mood_to, smoothstep(0.0, 1.0, mood_t))
		_apply_mood()
	fresh = mood_now
	mood_now = false
	if flash_t > 0.0:
		flash_t = maxf(0.0, flash_t - dt * 1.7)
		flash_mat.albedo_color.a = flash_t * flash_t * 0.55
	flash.visible = flash_t > 0.0 or places.warm_draw != null   # (drawn unseen at the start: its shader is ready then)
	var i: int = int(engine.s) - engine.s0
	var under := _tube_at(i) > 0 or tunnel.has(int(engine.s))
	rain = move_toward(rain, 0.0 if under else float(mood.get("rain", 0.0)), dt * 2.5)

func _glow(c: Color, k: float = 1.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * k, c.g * k, c.b * k, c.a)
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Colours are written down as they look; meshes and shaders want them linear.
static func _lin(c: Color, k: float = 1.0) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r * k, l.g * k, l.b * k, c.a)

static func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _dot_mat(tint_by_vertex: bool, col := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = tint_by_vertex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = Look.dot()
	m.albedo_color = col
	return m

## A soft ball of light round something that shines (what glow does on stronger phones).
func _halo(parent: Node3D, c: Color, size: float, pos := Vector3.ZERO) -> MeshInstance3D:
	var q: QuadMesh = _mat_mesh("halo_quad", func() -> Mesh:
		var m := QuadMesh.new()
		m.size = Vector2.ONE
		return m)
	var key := "halo_" + c.to_html()
	var mi := _part(parent, q, _mat(key, _dot_mat.bind(false, Color(c.r, c.g, c.b, 0.55))), pos)
	mi.scale = Vector3.ONE * size
	return mi

func _mat_mesh(key: String, make: Callable) -> Mesh:
	if not meshes.has(key):
		meshes[key] = make.call()
	return meshes[key]

# ---------- ball / skull ----------

func _build_ball() -> void:
	ball_root = Node3D.new()
	add_child(ball_root)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = engine.BR
	sm.height = engine.BR * 2.0
	sm.radial_segments = 40
	sm.rings = 20
	ball.mesh = sm
	ball_mat = _air_mat(Look.BALL)
	ball.material_override = ball_mat
	ball_root.add_child(ball)
	ball_halo = MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2.ONE * engine.BR * 6.4
	ball_halo.mesh = hq
	ball_halo_mat = _dot_mat(false)
	ball_halo.material_override = ball_halo_mat
	ball_root.add_child(ball_halo)
	halo = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = engine.BR * 1.28
	tm.outer_radius = engine.BR * 1.42
	tm.rings = 32
	tm.ring_segments = 8
	halo.mesh = tm
	halo.rotation_degrees = Vector3(0, 0, 90)
	halo.visible = false
	ball_root.add_child(halo)
	shield_bubble = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = engine.BR * 1.7
	bs.height = engine.BR * 3.4
	bs.radial_segments = 32
	bs.rings = 16
	shield_bubble.mesh = bs
	shield_mat = ShaderMaterial.new()
	shield_mat.shader = _mat_shader("bubble", Look.BUBBLE)
	shield_bubble.material_override = shield_mat
	shield_bubble.visible = false
	ball_root.add_child(shield_bubble)
	# Skull Mode: a rolling skull (cranium, cheekbones, jaw, dark sockets with green fire in them).
	skull = Node3D.new()
	skull.visible = false
	ball.add_child(skull)
	var bone := Color(0.72, 0.58, 0.36)
	var dark := Color(0.006, 0.0, 0.01)
	var r: float = engine.BR
	var k := Look.Kit.new()
	k.ball(r, Vector3(0, r * 0.08, 0), bone, 0.34, 24)
	k.ball(r * 0.34, Vector3(r * 0.52, -r * 0.30, -r * 0.62), bone, 0.34)
	k.ball(r * 0.34, Vector3(-r * 0.52, -r * 0.30, -r * 0.62), bone, 0.34)
	k.box(Vector3(r * 1.1, r * 0.45, r * 0.9), Vector3(0, -r * 0.62, -r * 0.15), bone, 0.34, Vector3(deg_to_rad(12), 0, 0))
	for sx in [-1.0, 1.0]:
		k.ball(r * 0.3, Vector3(sx * r * 0.36, r * 0.05, -r * 0.8), dark)
		k.ball(r * 0.12, Vector3(sx * r * 0.36, r * 0.05, -r * 1.02), Color(0.08, 1.0, 0.12), 1.0, 10)
	k.box(Vector3(r * 0.16, r * 0.22, r * 0.2), Vector3(0, -r * 0.28, -r * 0.9), dark)
	for i in 5:
		k.box(Vector3(r * 0.13, r * 0.16, r * 0.1), Vector3((i - 2) * r * 0.17, -r * 0.5, -r * 0.88), Color(0.85, 0.80, 0.66), 0.1)
	_part(skull, k.commit(), prop_mat, Vector3.ZERO)
	fire = CPUParticles3D.new()
	fire.amount = 40
	fire.lifetime = 0.5
	fire.local_coords = false
	fire.emitting = false
	var fm := QuadMesh.new()
	fm.size = Vector2(0.34, 0.34)
	fm.material = _dot_mat(true)
	fire.mesh = fm
	fire.direction = Vector3(0, 1, 0)
	fire.spread = 35.0
	fire.initial_velocity_min = 0.6
	fire.initial_velocity_max = 1.8
	fire.gravity = Vector3(0, 2.5, 0)
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.2, 1.0))
	grad.set_color(1, Color(0.9, 0.05, 0.0, 0.0))
	fire.color_ramp = grad
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = engine.BR * 0.8
	ball_root.add_child(fire)
	fx = CPUParticles3D.new()
	fx.local_coords = false
	fx.emitting = false
	var dot := QuadMesh.new()
	dot.size = Vector2(0.2, 0.2)
	dot.material = fm.material
	fx.mesh = dot
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.emission_sphere_radius = engine.BR * 0.8
	ball_root.add_child(fx)
	tail_mesh = ImmediateMesh.new()
	tail = MeshInstance3D.new()
	tail.mesh = tail_mesh
	var tmat := ShaderMaterial.new()
	tmat.shader = Look.shader(Look.TAIL)
	tmat.set_shader_parameter("noise", Look.noise())
	tail.material_override = tmat
	tail.extra_cull_margin = 16384.0
	add_child(tail)
	# Sparks for whatever just happened (burst()), and one ring that runs outwards.
	for i in 3:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 1.0
		p.local_coords = false
		p.mesh = dot
		p.gravity = Vector3(0, -7.0, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5
		add_child(p)
		sparks.append(p)
	wave = MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.92
	wm.outer_radius = 1.0
	wm.rings = 32
	wm.ring_segments = 4
	wave.mesh = wm
	wave_mat = _glow(Color(1, 1, 1, 0.5), 1.0)
	wave.material_override = wave_mat
	wave.visible = false
	add_child(wave)

func _mat_shader(key: String, code: String) -> Shader:
	if not shaders.has(key):
		shaders[key] = Look.shader(code)
	return shaders[key]

## Sparks (and a ring) at the ball for one of the engine's events.
func burst(e: String) -> void:
	var c := Color(0.5, 0.9, 1.0)
	var n := 0
	var ring := 0.0
	var up := false
	match e:
		"gem":
			c = Color(0.3, 1.0, 1.0)
			n = 10
		"smash":
			c = Color(1.0, 0.65, 0.15)
			n = 34
			ring = 2.6
		"hurt":
			c = Color(1.0, 0.35, 0.12)
			n = 28
		"land":
			c = Color(0.6, 0.8, 1.0)
			n = 12
			ring = 1.5
		"boost":
			c = Color(0.15, 1.0, 0.95)
			n = 16
			ring = 1.8
		"slow":
			c = SLOW_COL
			n = 14
		"shield":
			c = Color(0.35, 0.7, 1.0)
			n = 18
			ring = 1.6
		"magnet":
			c = Color(1.0, 0.8, 0.2)
			n = 18
			ring = 1.6
		"orb", "gate":
			c = GATE_COLORS[clampi(engine.color, 0, 2)]
			n = 20
			ring = 2.4 if e == "gate" else 1.6
			up = e == "gate"
	if n == 0:
		return
	var t: Transform3D = ball_root.global_transform
	var p: CPUParticles3D = sparks[spark_i]
	spark_i = (spark_i + 1) % sparks.size()
	p.global_position = t.origin
	p.amount = n
	p.lifetime = 0.55
	p.direction = (-t.basis.z + t.basis.y * 0.35).normalized()
	p.spread = 38.0
	p.initial_velocity_min = engine.speed * 0.75 - 1.0
	p.initial_velocity_max = engine.speed * 1.05 + 4.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([c.lerp(Color.WHITE, 0.6), c, Color(c.r, c.g, c.b, 0.0)])
	p.color_ramp = g
	p.restart()
	if ring > 0.0:
		wave_t = 0.0
		wave_size = ring
		wave_col = _lin(c)
		wave_up = up

func _tick_wave(dt: float) -> void:
	if wave_t >= 1.0:
		wave.visible = false
		return
	wave_t = minf(1.0, wave_t + dt * 2.6)
	var t: Transform3D = ball_root.global_transform
	var b := t.basis if not wave_up else t.basis * Basis(Vector3.RIGHT, PI / 2.0)
	var k := 1.0 - (1.0 - wave_t) * (1.0 - wave_t)
	wave.global_transform = Transform3D(b.scaled_local(Vector3.ONE * (0.3 + wave_size * k)), t.origin - (t.basis.y * engine.BR * 0.8 if not wave_up else Vector3.ZERO))
	wave_mat.albedo_color = Color(wave_col.r, wave_col.g, wave_col.b, (1.0 - wave_t) * 0.8)
	wave.visible = true

static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m

static func _box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	return m

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

## Shop ball: core and glow colours; rainbow for the Prism ball; `pattern` for the
## special balls (BALL_SHADER; "skull" shows the rolling skull in Classic too).
func set_ball(a: Color, b: Color, rainbow: bool, pattern: String = "") -> void:
	ball_mat.set_shader_parameter("col_a", _v(_lin(a)))
	ball_mat.set_shader_parameter("col_b", _v(_lin(b)))
	ball_mat.set_shader_parameter("rainbow", 1.0 if rainbow else 0.0)
	ball_mat.set_shader_parameter("pattern", maxi(0, PATTERNS.find(pattern)))
	skull_ball = pattern == "skull"
	tail_col = _lin(b)
	if env:
		set_skin(voodoo)

const PATTERNS := ["", "soccer", "smiley", "eye", "disco", "eight"]

## Shop effect on the ball: "" none, fire, rainbow, stars, frost, plasma, comet.
func set_fx(id: String) -> void:
	fx_id = id
	tail_keep = 1.0 if id == "comet" else 0.38
	tail_width = 1.7 if id == "comet" else 1.0
	fx.emitting = id != "" and id != "comet"
	var ramp := Gradient.new()
	fx.color_initial_ramp = null
	fx.gravity = Vector3.ZERO
	fx.direction = Vector3(0, 1, 0)
	fx.spread = 180.0
	fx.amount = 60
	fx.lifetime = 0.7
	fx.initial_velocity_min = 0.2
	fx.initial_velocity_max = 1.0
	fx.scale_amount_min = 0.5
	fx.scale_amount_max = 1.2
	match id:
		"fire":
			fx.amount = 80
			fx.lifetime = 0.55
			fx.spread = 30.0
			fx.gravity = Vector3(0, 3.0, 0)
			fx.scale_amount_min = 1.0
			fx.scale_amount_max = 2.2
			ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
			ramp.colors = PackedColorArray([Color(1.0, 0.95, 0.4, 1.0), Color(1.0, 0.4, 0.05, 0.9), Color(0.6, 0.0, 0.0, 0.0)])
		"rainbow":
			fx.amount = 70
			fx.lifetime = 0.9
			fx.gravity = Vector3(0, -2.0, 0)
			fx.initial_velocity_max = 1.6
			var hues := Gradient.new()
			hues.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
			hues.colors = PackedColorArray([Color(1, 0.2, 0.2), Color(1, 0.8, 0.1), Color(0.3, 1, 0.3), Color(0.2, 0.9, 1), Color(0.4, 0.3, 1), Color(1, 0.3, 0.9)])
			fx.color_initial_ramp = hues
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([Color(1.6, 1.6, 1.6, 1.0), Color(1, 1, 1, 0.0)])
		"stars":
			fx.amount = 50
			fx.lifetime = 1.0
			fx.gravity = Vector3(0, -1.0, 0)
			fx.scale_amount_min = 0.4
			fx.scale_amount_max = 1.0
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([Color(1.8, 1.5, 0.6, 1.0), Color(1.0, 0.6, 0.1, 0.0)])
		"frost":
			fx.amount = 60
			fx.lifetime = 1.2
			fx.gravity = Vector3(0, -0.8, 0)
			fx.initial_velocity_max = 0.5
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([Color(1.4, 1.6, 1.8, 0.9), Color(0.4, 0.7, 1.0, 0.0)])
		"plasma":
			fx.amount = 90
			fx.lifetime = 0.3
			fx.initial_velocity_min = 2.0
			fx.initial_velocity_max = 4.0
			fx.scale_amount_min = 0.3
			fx.scale_amount_max = 0.7
			ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			ramp.colors = PackedColorArray([Color(1.6, 1.4, 2.0, 1.0), Color(0.9, 0.2, 1.4, 0.8), Color(0.1, 0.6, 1.0, 0.0)])
	fx.color_ramp = ramp
	if fx.emitting:
		fx.restart()

func set_skin(on: bool) -> void:
	voodoo = on
	var sk := on or skull_ball
	skull.visible = sk
	ball.material_override = ball_mat
	ball.mesh.radius = engine.BR if not sk else 0.001   # the skull hangs on the ball: only the glass goes
	ball.mesh.height = ball.mesh.radius * 2.0
	fire.emitting = on
	var light := _lin(Color(1.0, 0.55, 0.15)) if on else tail_col
	road_mat.set_shader_parameter("ball_col", _v(light))
	ball_halo_mat.albedo_color = Color(light.r, light.g, light.b, 0.32)
	var neon := PackedVector3Array()
	for i in 3:
		neon.append(_v(_neon(i)))
	neon.append(_v(_lin(GAP_COL)))
	road_mat.set_shader_parameter("neon", neon)
	# Edge colours change with the skin: rebuild the road.
	for c in chunks.values():
		c.queue_free()
	chunks.clear()
	_recolour_city()

# ---------- city ----------

func _build_city() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _box(Vector3.ONE)
	mm.instance_count = TOWERS
	mm.visible_instance_count = 0
	mm.mesh.material = _air_mat(Look.TOWER)
	towers = MultiMeshInstance3D.new()
	towers.multimesh = mm
	towers.extra_cull_margin = 16384.0
	add_child(towers)
	# What stands on the roofs: setbacks, masts, a red light. Same index as the tower under it.
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	rm.mesh = Look.roof_mesh()
	rm.mesh.surface_set_material(0, prop_mat)
	rm.instance_count = TOWERS
	rm.visible_instance_count = 0
	roofs = MultiMeshInstance3D.new()
	roofs.multimesh = rm
	roofs.extra_cull_margin = 16384.0
	add_child(roofs)
	for i in TOWERS:
		_hide_roof(i)
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.use_colors = true
	sm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = _air_mat(Look.SIGN)
	sm.mesh = q
	sm.instance_count = SIGNS
	sm.visible_instance_count = 0
	signs = MultiMeshInstance3D.new()
	signs.multimesh = sm
	signs.extra_cull_margin = 16384.0
	add_child(signs)
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.mesh = Look.car_mesh()
	cm.mesh.surface_set_material(0, prop_mat)
	cm.instance_count = CARS
	cars = MultiMeshInstance3D.new()
	cars.multimesh = cm
	cars.extra_cull_margin = 16384.0
	add_child(cars)
	for i in LANES:
		car_lanes.append({"o": Vector3.ZERO, "d": Vector3.FORWARD, "v": 10.0, "ph": 0.0, "set": false})

func _hide_roof(t: int) -> void:
	roofs.multimesh.set_instance_transform(t, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -9999.0, 0)))

func _neon(i: int) -> Color:
	return _lin((SKULL_SCHEMES if voodoo else SCHEMES)[i % 3][0])

func _tint() -> Color:
	return _neon(rng.randi() % 3)

func _recolour_city() -> void:
	var mm := towers.multimesh
	for i in mm.visible_instance_count:
		mm.set_instance_color(i, _tint())
	var sm := signs.multimesh
	for i in sm.visible_instance_count:
		sm.set_instance_color(i, _tint())

## Towers either side of a stretch of road (centre p, heading f), kept clear of the road.
func _add_towers(p: Vector3, f: Vector3) -> void:
	var flat := Vector3(f.x, 0, f.z)
	if flat.length() < 0.2:
		return
	flat = flat.normalized()
	var side := flat.cross(Vector3.UP)
	var mm := towers.multimesh
	for n in 9:
		var sgn := 1.0 if n % 2 == 0 else -1.0
		var w := rng.randf_range(9.0, 24.0)
		var dpt := rng.randf_range(9.0, 24.0)
		var lat := rng.randf_range(16.0 + w * 0.5, 150.0)
		var c := p + side * sgn * lat + flat * rng.randf_range(-14.0, 14.0)
		if _near_road(c, maxf(w, dpt) * 0.75 + 6.0):
			continue
		var top := p.y + rng.randf_range(-35.0, 80.0)
		var height := rng.randf_range(160.0, 320.0)
		c.y = top - height * 0.5
		var b := Basis(Vector3.UP, atan2(flat.x, flat.z) + rng.randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3(w, height, dpt))
		mm.set_instance_transform(tower_i, Transform3D(b, c))
		if tower_spots.size() != TOWERS:
			tower_spots.resize(TOWERS)
		tower_spots[tower_i] = Vector3(c.x, c.z, maxf(w, dpt) * 0.75)
		if tower_ys.size() != TOWERS:
			tower_ys.resize(TOWERS)
		tower_ys[tower_i] = Vector2(top - height, top)
		mm.set_instance_color(tower_i, _tint())
		# x, y = its own dice, z = neon up the corners, w = kind of front (windows, bands, fins).
		mm.set_instance_custom_data(tower_i, Color(rng.randf(), rng.randf(), 1.0 if rng.randf() < 0.3 else 0.0, rng.randf()))
		if rng.randf() < 0.65:
			var rb := b.orthonormalized() * Basis(Vector3.UP, PI * float(rng.randi() % 2))
			roofs.multimesh.set_instance_transform(tower_i, Transform3D(rb * Basis.from_scale(Vector3(w, rng.randf_range(0.6, 1.25), dpt)), Vector3(c.x, top, c.z)))
		else:
			_hide_roof(tower_i)
		if rng.randf() < 0.45:
			_add_sign(c, w, top, b, -sgn * side)
		tower_i = (tower_i + 1) % TOWERS
		mm.visible_instance_count = maxi(mm.visible_instance_count, tower_i if tower_i > 0 else TOWERS)
		roofs.multimesh.visible_instance_count = mm.visible_instance_count

## Towers that this chunk's road runs through (the road was built after them).
## Was: hidden outright. Now (owner 2026-12-09: "cut a hole, don't pass through a
## wall") the tower is cut at road height into a part above and a part below, and
## the chunk draws a lit tunnel through the gap.
func _clear_towers(c: int) -> void:
	if place != "":
		places.clear(c * CH - engine.s0, c * CH + CH - engine.s0)
		return
	if tower_spots.size() != TOWERS or tower_ys.size() != TOWERS:
		return
	var mm := towers.multimesh
	var hits := {}   # tower -> Vector2(lowest, highest road y through it)
	var near: Array = []   # only the towers this stretch of road can reach at all
	var ci := clampi(c * CH + CH / 2 - engine.s0, 0, engine.pts.size() - 1)
	var cp: Vector3 = engine.pts[ci]
	for t in TOWERS:
		var ts: Vector3 = tower_spots[t]
		if ts.z > 0.0 and absf(cp.x - ts.x) < ts.z + 32.0 and absf(cp.z - ts.y) < ts.z + 32.0:
			near.append(t)
	var gi := c * CH
	while gi <= c * CH + CH:
		var i: int = gi - engine.s0
		if i >= 0 and i < engine.pts.size():
			var p: Vector3 = engine.pts[i]
			for t in near:
				var sp: Vector3 = tower_spots[t]
				if sp.z <= 0.0 or Vector2(p.x - sp.x, p.z - sp.y).length() >= sp.z + 6.0:
					continue
				var yr: Vector2 = tower_ys[t]
				if p.y > yr.y + 1.0 and p.y < yr.y + Look.ROOF_H * 1.25 + 2.0:
					_hide_roof(t)
				if p.y > yr.y + 1.0 or p.y < yr.x - 2.0:
					continue   # the road passes over or under it
				var was: Vector2 = hits.get(t, Vector2(p.y, p.y))
				hits[t] = Vector2(minf(was.x, p.y), maxf(was.y, p.y))
		gi += 2
	if hits.is_empty():
		return
	var holes: Array = []
	if engine.place_at(float(c * CH)) != "":
		# Past the portal out of the city: no tunnel there (another world), the tower just goes.
		for t in hits:
			var was_at: Vector3 = tower_spots[t]
			tower_spots[t] = Vector3.ZERO
			mm.set_instance_transform(t, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(was_at.x, -9999.0, was_at.y)))
			_hide_roof(t)
		return
	for t in hits:
		var sp: Vector3 = tower_spots[t]
		holes.append(sp)
		_split_tower(t, hits[t].x - 1.2, hits[t].y + TUNNEL_H + 0.4)
	for g in range(c * CH, c * CH + CH):
		var i: int = g - engine.s0
		if i < 0 or i >= engine.pts.size():
			continue
		var p: Vector3 = engine.pts[i]
		for hp in holes:
			if Vector2(p.x - hp.x, p.z - hp.y).length() < hp.z + 2.0:
				tunnel[g] = true
				break
	mm.visible_instance_count = maxi(mm.visible_instance_count, mini(TOWERS, tower_i if tower_i > 0 else TOWERS))
	roofs.multimesh.visible_instance_count = mm.visible_instance_count

## Cuts tower t into the part below `lo` and the part above `hi` (thin parts are dropped).
func _split_tower(t: int, lo: float, hi: float) -> void:
	var mm := towers.multimesh
	var xf := mm.get_instance_transform(t)
	var yr: Vector2 = tower_ys[t]
	var sp: Vector3 = tower_spots[t]
	var col := mm.get_instance_color(t)
	var cd := mm.get_instance_custom_data(t)
	tower_spots[t] = Vector3.ZERO
	mm.set_instance_transform(t, Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), Vector3(sp.x, -9999.0, sp.y)))
	if yr.y - hi > 3.0:
		_tower_part(t, xf, hi, yr.y, col, cd, sp)
	else:
		_hide_roof(t)
	if lo - yr.x > 3.0:
		var k := tower_i
		if k == t:
			k = (k + 1) % TOWERS
		tower_i = (k + 1) % TOWERS
		_tower_part(k, xf, yr.x, lo, col, cd, sp)
		_hide_roof(k)

func _tower_part(k: int, xf: Transform3D, bot: float, top: float, col: Color, cd: Color, sp: Vector3) -> void:
	var mm := towers.multimesh
	var b := xf.basis
	b.y = Vector3(0, top - bot, 0)
	mm.set_instance_transform(k, Transform3D(b, Vector3(xf.origin.x, (top + bot) * 0.5, xf.origin.z)))
	mm.set_instance_color(k, col)
	mm.set_instance_custom_data(k, cd)
	tower_spots[k] = sp
	tower_ys[k] = Vector2(bot, top)

func _near_road(c: Vector3, r: float) -> bool:
	var i := 0
	while i < engine.pts.size():
		var p: Vector3 = engine.pts[i]
		if Vector2(p.x - c.x, p.z - c.z).length() < r:
			return true
		i += 3
	return false

## A tall glyph sign on the tower face that looks at the road.
func _add_sign(c: Vector3, w: float, top: float, tb: Basis, toward: Vector3) -> void:
	var sm := signs.multimesh
	var face := toward.normalized()
	var half := (tb.x.length() * absf(tb.x.normalized().dot(face)) + tb.z.length() * absf(tb.z.normalized().dot(face))) * 0.5
	var board := rng.randf() < 0.4   # a moving picture board, else a column of glyphs
	var sw := rng.randf_range(6.0, 10.0) if board else rng.randf_range(2.2, 3.5)
	var sh := sw * (rng.randf_range(0.6, 1.5) if board else rng.randf_range(4.0, 6.0))
	var pos := c + face * (half + 0.6)
	pos.y = top - sh * 0.5 - rng.randf_range(2.0, 24.0)
	pos += face.cross(Vector3.UP) * rng.randf_range(-w * 0.3, w * 0.3)
	var basis := Basis.looking_at(-face, Vector3.UP) * Basis.from_scale(Vector3(sw, sh, 1.0))
	sm.set_instance_transform(sign_i, Transform3D(basis, pos))
	sm.set_instance_color(sign_i, _tint())
	sm.set_instance_custom_data(sign_i, Color(rng.randf(), rng.randf(), 1.0 if board else 0.0, 0))
	sign_i = (sign_i + 1) % SIGNS
	sm.visible_instance_count = maxi(sm.visible_instance_count, sign_i if sign_i > 0 else SIGNS)

func _update_cars(ball_pos: Vector3, fwd: Vector3) -> void:
	# Lines of traffic: CARS / LANES cars in each, all at one speed, some along the road, some across it.
	var cm := cars.multimesh
	var per := CARS / LANES
	for i in LANES:
		var L: Dictionary = car_lanes[i]
		if not L.set or (L.o as Vector3).distance_to(ball_pos) > 230.0:
			var flat := Vector3(fwd.x, 0, fwd.z).normalized() if Vector3(fwd.x, 0, fwd.z).length() > 0.2 else Vector3.FORWARD
			var side := flat.cross(Vector3.UP)
			var lat := (1.0 if i % 2 else -1.0) * rng.randf_range(12.0, 70.0)
			L.o = ball_pos + flat * rng.randf_range(60.0, 170.0) + side * lat + Vector3.UP * (rng.randf_range(9.0, 34.0) if i % 3 else rng.randf_range(-26.0, -9.0))
			L.d = (flat if i % 2 else side).rotated(Vector3.UP, rng.randf_range(-0.25, 0.25)) * (1.0 if rng.randf() < 0.5 else -1.0)
			L.v = rng.randf_range(12.0, 26.0)
			L.ph = rng.randf() * 300.0
			L.set = true
		var b := Basis.looking_at(L.d, Vector3.UP)
		for j in per:
			var along := fmod(float(L.ph) + clock * float(L.v) + j * 340.0 / per + 9.0 * sin(j * 2.3 + i), 340.0) - 170.0
			cm.set_instance_transform(i * per + j, Transform3D(b, L.o + (L.d as Vector3) * along + Vector3(0, 0.7 * sin(j * 1.7), 0)))

# ---------- road ----------

func _sync_chunks() -> void:
	var first: int = engine.s0
	var last: int = engine.s0 + engine.pts.size() - 1
	var c0 := int(floor(float(first) / CH))
	var c1 := int(floor(float(last) / CH))
	for c in chunks.keys():
		if (c + 1) * CH < first:
			chunks[c].queue_free()
			chunks.erase(c)
			for g in range(c * CH, c * CH + CH):
				tunnel.erase(g)
	for c in range(c0, c1 + 1):
		if chunks.has(c):
			continue
		if c * CH < first or c * CH + CH > last:
			continue
		chunks[c] = _build_chunk(c)

func _build_chunk(c: int) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	_clear_towers(c)
	var road := Look.Geo.new()
	var glow := Look.Geo.new()
	var aura := Look.Geo.new()
	# Seen from another world the street under a road ahead is not there yet: it goes into meshes of its own.
	var street: Node3D = node
	var s_road := road
	var s_glow := glow
	var s_aura := aura
	if place != "":
		street = Node3D.new()
		street.name = "street"
		street.visible = false
		node.add_child(street)
		s_road = Look.Geo.new()
		s_glow = Look.Geo.new()
		s_aura = Look.Geo.new()
	var no_feet: bool = engine.place_at(float(c * CH + CH / 2)) == "space"   # nothing to stand on
	var hw: float = engine.HW
	var gap_c := _lin(GAP_COL)
	var land_c := _lin(LAND_COL)
	for gi in range(c * CH, c * CH + CH):
		var i: int = gi - engine.s0
		if engine.kinds[i] == engine.GAP:
			# A gap: glowing landing dots carry the road's edges across, so the far side
			# reads as a runway to aim for (owner 2026-12-04: "no runway??").
			if gi % 2 == 0:
				var gp: Vector3 = engine.pts[i]
				var gu: Vector3 = engine.ups[i]
				var gr: Vector3 = (engine.fwds[i] as Vector3).cross(gu)
				var gf: Vector3 = engine.fwds[i]
				for side in [-1.0, 1.0]:
					var gc: Vector3 = gp + gr * side * hw
					_gquad(glow, gc - gr * 0.12 - gf * 0.2, gc + gr * 0.12 - gf * 0.2, gc + gr * 0.12 + gf * 0.2, gc - gr * 0.12 + gf * 0.2, gap_c * 0.7)
			# Owner 2026-12-12: "where there is no track... make a small light on the sides,
			# something to mark the boundaries": a lit rail runs along each edge of the hole.
			var hp1: Vector3 = engine.pts[i + 1]
			var hu1: Vector3 = engine.ups[i + 1]
			var hr1: Vector3 = (engine.fwds[i + 1] as Vector3).cross(hu1)
			var hp0: Vector3 = engine.pts[i]
			var hu0: Vector3 = engine.ups[i]
			var hr0: Vector3 = (engine.fwds[i] as Vector3).cross(hu0)
			for side in [-1.0, 1.0]:
				var q0: Vector3 = hp0 + hr0 * side * hw
				var q1: Vector3 = hp1 + hr1 * side * hw
				_gquad(glow, q0 - hr0 * 0.07, q0 + hr0 * 0.07, q1 + hr1 * 0.07, q1 - hr1 * 0.07, gap_c)
				_gquad(glow, q0, q1, q1 + hu1 * 0.1, q0 + hu0 * 0.1, gap_c * 0.8)
				aura.aura(q0, q0 + hu0 * 0.7, q1 + hu1 * 0.7, q1, gap_c, 0.45)
			if _tube_at(i) > 0:
				_tube_piece(street, s_road, s_glow, gi, i, hp0, hp1, hu0, hu1, hr0, hr1)
			elif _ground_at(i) > -1.0e8:
				_street_piece(s_road, s_glow, s_aura, gi, i, hp0, hp1, hr0, hr1, true)
			continue
		var p0: Vector3 = engine.pts[i]
		var p1: Vector3 = engine.pts[i + 1]
		var u0: Vector3 = engine.ups[i]
		var u1: Vector3 = engine.ups[i + 1]
		var r0: Vector3 = (engine.fwds[i] as Vector3).cross(u0)
		var r1: Vector3 = (engine.fwds[i + 1] as Vector3).cross(u1)
		# Small UV numbers: the mobile renderer's half floats lose the fraction past ~512.
		# (48 m: every pattern on the road repeats in it.)
		var v0 := float(gi % LOOP_M)
		var v1 := v0 + 1.0
		# The edges change colour every 12 m, never the same on both sides (as in the owner's picture).
		var seg := gi / 12
		var nl: int = (int(engine.tints[maxi(0, seg * 12 - engine.s0)]) + seg) % 3
		var nr: int = (nl + 1 + seg % 2) % 3
		var ramp: bool = engine.kinds[i] == engine.RAMP
		if ramp:
			nl = 3
			nr = 3
		# Top, underside and the two sides of the slab.
		road.quad(p0 - r0 * hw, p0 + r0 * hw, p1 + r1 * hw, p1 - r1 * hw, u0, u1, Vector2(-hw, v0), Vector2(hw, v1), Vector2(Look.TOP, nl + nr * 4))
		var d0 := -u0 * 0.35
		var d1 := -u1 * 0.35
		var body := Vector2(Look.BODY, nl)
		road.quad(p0 - r0 * hw + d0, p0 + r0 * hw + d0, p1 + r1 * hw + d1, p1 - r1 * hw + d1, -u0, -u1, Vector2(-hw, v0), Vector2(hw, v1), body)
		# Owner 2026-12-12: "just before a gap make a line, so you can see where it starts and
		# ends": a bright bar across the road with a tall beacon each side -- yellow where the
		# road stops (two thinner bars lead up to it), green where it carries on.
		var f0: Vector3 = engine.fwds[i]
		var kn: int = engine.kinds.size()
		if engine.kinds[i + 1] == engine.GAP:
			_gquad(glow, p1 - r1 * hw - f0 * 0.55 + u1 * 0.05, p1 + r1 * hw - f0 * 0.55 + u1 * 0.05, p1 + r1 * hw + u1 * 0.05, p1 - r1 * hw + u1 * 0.05, gap_c * 1.2)
			_gquad(glow, p1 - r1 * hw, p1 + r1 * hw, p1 + r1 * hw - u1 * 0.35, p1 - r1 * hw - u1 * 0.35, gap_c)
			aura.aura(p1 - r1 * hw + u1 * 0.05, p1 - r1 * hw + u1 * 0.9, p1 + r1 * hw + u1 * 0.9, p1 + r1 * hw + u1 * 0.05, gap_c, 0.55)
			for side in [-1.0, 1.0]:
				_beacon(glow, p1 + r1 * side * (hw + 0.2), u1, r1, f0, gap_c * 1.2)
		else:
			for ahead in [2, 3]:
				if i + ahead < kn and engine.kinds[i + ahead] == engine.GAP and engine.kinds[i + ahead - 1] != engine.GAP:
					_gquad(glow, p1 - r1 * hw * 0.8 - f0 * 0.18 + u1 * 0.05, p1 + r1 * hw * 0.8 - f0 * 0.18 + u1 * 0.05, p1 + r1 * hw * 0.8 + u1 * 0.05, p1 - r1 * hw * 0.8 + u1 * 0.05, gap_c * 0.9)
		if i > 0 and engine.kinds[i - 1] == engine.GAP:
			_gquad(glow, p0 - r0 * hw + u0 * 0.05, p0 + r0 * hw + u0 * 0.05, p0 + r0 * hw + f0 * 0.55 + u0 * 0.05, p0 - r0 * hw + f0 * 0.55 + u0 * 0.05, land_c * 1.1)
			_gquad(glow, p0 - r0 * hw, p0 + r0 * hw, p0 + r0 * hw - u0 * 0.35, p0 - r0 * hw - u0 * 0.35, land_c)
			aura.aura(p0 - r0 * hw + u0 * 0.05, p0 - r0 * hw + u0 * 0.9, p0 + r0 * hw + u0 * 0.9, p0 + r0 * hw + u0 * 0.05, land_c, 0.5)
			for side in [-1.0, 1.0]:
				_beacon(glow, p0 + r0 * side * (hw + 0.2), u0, r0, f0, land_c * 1.1)
		# Neon edges: a dark kerb each side with a tube of light on it, and dashed lane marks.
		var open_air: bool = _tube_at(i) == 0
		var short := 0.62 if gi % 12 == 11 else 1.0   # a small break where the colour changes
		var uv0 := Vector2(1.0, v0)
		var uv1 := Vector2(1.0, v1)
		for side in [-1.0, 1.0]:
			var col: Color = gap_c if ramp else _neon(nl if side < 0.0 else nr)
			var o0: Vector3 = r0 * side
			var o1: Vector3 = r1 * side
			var k0: Vector3 = p0 + o0 * hw
			var k1: Vector3 = p1 + o1 * hw
			var tag := Vector2(Look.BODY, nl if side < 0.0 else nr)
			var ux := Vector2(hw, v0)
			var uy := Vector2(hw + 0.24, v1)
			road.quad(k0, k0 + u0 * 0.13, k1 + u1 * 0.13, k1, -o0, -o1, ux, uy, tag)
			road.quad(k0 + u0 * 0.13, k0 + o0 * 0.24 + u0 * 0.13, k1 + o1 * 0.24 + u1 * 0.13, k1 + u1 * 0.13, u0, u1, ux, uy, tag)
			road.quad(k0 + o0 * 0.24 + u0 * 0.13, k0 + o0 * 0.10 + d0, k1 + o1 * 0.10 + d1, k1 + o1 * 0.24 + u1 * 0.13, o0, o1, ux, uy, tag)
			# _gquad(glow, a0, b0, b1, a1, col)
			# _gquad(glow, b0, b0 - u0 * 0.3, b1 - u1 * 0.3, b1, col * 0.6)
			# Lit edges you can't miss on the flying road (owner 2026-12-09): a bright lip,
			# a bright side and a low glowing rail standing on the edge.
			var e1: Vector3 = k0.lerp(k1, short)
			var v1s := Vector2(1.0, v0 + short)
			glow.light(k0 + o0 * 0.03 + u0 * 0.17, k0 + o0 * 0.17 + u0 * 0.17, e1 + o1 * 0.17 + u1 * 0.17, e1 + o1 * 0.03 + u1 * 0.17, col, uv0, v1s)
			glow.light(k0 + o0 * 0.03 + u0 * 0.06, k0 + o0 * 0.03 + u0 * 0.17, e1 + o1 * 0.03 + u1 * 0.17, e1 + o1 * 0.03 + u1 * 0.06, col * 0.85, uv0, v1s)
			glow.light(k0 + o0 * 0.215 - u0 * 0.04, k0 + o0 * 0.17 - u0 * 0.16, e1 + o1 * 0.17 - u1 * 0.16, e1 + o1 * 0.215 - u1 * 0.04, col * 0.9, uv0, v1s)
			glow.light(k0 + o0 * 0.20 + u0 * 0.34, k0 + o0 * 0.20 + u0 * 0.39, k1 + o1 * 0.20 + u1 * 0.39, k1 + o1 * 0.20 + u1 * 0.34, col * 0.8)
			if gi % 3 == 0:
				_gquad(glow, k0 + o0 * 0.20 - f0 * 0.03 + u0 * 0.13, k0 + o0 * 0.20 + f0 * 0.03 + u0 * 0.13, k0 + o0 * 0.20 + f0 * 0.03 + u0 * 0.36, k0 + o0 * 0.20 - f0 * 0.03 + u0 * 0.36, col * 0.55)
			aura.aura(k0 + o0 * 0.10 + u0 * 0.17, k0 + o0 * 0.22 + u0 * 0.85, k1 + o1 * 0.22 + u1 * 0.85, k1 + o1 * 0.10 + u1 * 0.17, col, 0.52)
			if open_air:
				aura.aura(k0 + o0 * 0.2 - u0 * 0.1, k0 + o0 * 1.1 - u0 * 0.25, k1 + o1 * 1.1 - u1 * 0.25, k1 + o1 * 0.2 - u1 * 0.1, col, 0.42)
			if gi % 4 < 2:
				var lx: float = side * hw / 3.0
				_gquad(glow, p0 + r0 * (lx - 0.025) + u0 * 0.02, p0 + r0 * (lx + 0.025) + u0 * 0.02,
					p1 + r1 * (lx + 0.025) + u1 * 0.02, p1 + r1 * (lx - 0.025) + u1 * 0.02, Color(0.30, 0.34, 0.42))
			# A cable slung under the edge, from bracket to bracket.
			if open_air and _ground_at(i) < -1.0e8:
				var g0: float = 0.45 + 0.65 * absf(sin(PI * float(gi) / 12.0))
				var g1: float = 0.45 + 0.65 * absf(sin(PI * float(gi + 1) / 12.0))
				var w0: Vector3 = p0 + o0 * (hw * 0.86) - u0 * g0
				var w1: Vector3 = p1 + o1 * (hw * 0.86) - u1 * g1
				road.quad(w0, w0 - u0 * 0.07, w1 - u1 * 0.07, w1, o0, o1, Vector2(9.0, v0), Vector2(9.0, v1), body)
		# Street level / Underground (owner 2026-12-12): the road lies on a street, or runs
		# through a subway or sewer tunnel.
		if _tube_at(i) > 0:
			_tube_piece(street, s_road, s_glow, gi, i, p0, p1, u0, u1, r0, r1)
		elif _ground_at(i) > -1.0e8:
			_street_piece(s_road, s_glow, s_aura, gi, i, p0, p1, r0, r1, false)
		elif tunnel.has(gi):
			_tunnel_piece(road, glow, gi, p0, p1, u0, u1, r0, r1, nl)
		# Every 12 m a support pillar drops into the haze (not under loops or twists).
		# elif gi % 12 == 0 and absf(u0.y) > 0.95:
		# (That let the upside-down top of a loop drop a pillar straight through the loop, and a
		# helix's upper turn through its lower one: owner 2026-12-12, "a wall goes through the loop".)
		elif gi % 12 == 0 and u0.y > 0.95 and (i >= engine.bare.size() or engine.bare[i] == 0) and _ground_at(i) < -1.0e8 and not no_feet:
			_pillar(road, p0 - u0 * 0.35, r0)
	_add_meshes(node, road, glow, aura)
	if street != node:
		_add_meshes(street, s_road, s_glow, s_aura)
	var mid: int = c * CH + CH / 2 - engine.s0
	if place == "":
		_add_towers(engine.pts[mid], engine.fwds[mid])
	else:
		places.fill(mid, fresh)
	return node

func _add_meshes(node: Node3D, road: Look.Geo, glow: Look.Geo, aura: Look.Geo) -> void:
	for pair in [[road, road_mat], [glow, glow_mat], [aura, aura_mat]]:
		if (pair[0].v as PackedVector3Array).is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0].commit()
		mi.material_override = pair[1]
		node.add_child(mi)

## One metre of tunnel through a building: walls, roof, lit strips, a frame at each mouth.
func _tunnel_piece(road: Look.Geo, glow: Look.Geo, gi: int, p0: Vector3, p1: Vector3, u0: Vector3, u1: Vector3, r0: Vector3, r1: Vector3, neon: int) -> void:
	var w: float = engine.HW + 0.9
	var th := TUNNEL_H
	var ch := 1.3                        # slanted corners, as in the owner's picture
	var v0 := float(gi % LOOP_M)
	var col := _neon(neon) if neon < 3 else _lin(GAP_COL)
	var tag := Vector2(Look.TUNNEL, neon)
	for side in [-1.0, 1.0]:
		var o0: Vector3 = r0 * side
		var o1: Vector3 = r1 * side
		road.quad(p0 + o0 * w - u0 * 0.4, p0 + o0 * w + u0 * (th - ch), p1 + o1 * w + u1 * (th - ch), p1 + o1 * w - u1 * 0.4, -o0, -o1, Vector2(-0.4, v0), Vector2(th - ch, v0 + 1.0), tag)
		road.quad(p0 + o0 * w + u0 * (th - ch), p0 + o0 * (w - ch) + u0 * th, p1 + o1 * (w - ch) + u1 * th, p1 + o1 * w + u1 * (th - ch), -o0, -o1, Vector2(th - ch, v0), Vector2(th, v0 + 1.0), tag)
		# A lit strip along the wall at ball height, and one where wall meets roof.
		var s0v: Vector3 = p0 + o0 * (w - 0.03)
		var s1v: Vector3 = p1 + o1 * (w - 0.03)
		_gquad(glow, s0v + u0 * 0.9, s1v + u1 * 0.9, s1v + u1 * 1.0, s0v + u0 * 1.0, col)
		_gquad(glow, s0v + u0 * (th - ch - 0.1), s1v + u1 * (th - ch - 0.1), s1v + u1 * (th - ch), s0v + u0 * (th - ch), col * 0.6)
		# A dark rib every 4 m with a light on it.
		if gi % 4 == 0:
			var f: Vector3 = (p1 - p0) * 0.35
			road.quad(p0 + o0 * w - u0 * 0.4, p0 + o0 * (w - 0.28) - u0 * 0.4, p0 + o0 * (w - 0.28) + u0 * (th - ch), p0 + o0 * w + u0 * (th - ch), f, f, Vector2(3.0, 1.0), Vector2(3.0, 1.0), Vector2(Look.BODY, 0))
			road.quad(p0 + o0 * (w - 0.28) - u0 * 0.4, p0 + f + o0 * (w - 0.28) - u0 * 0.4, p0 + f + o0 * (w - 0.28) + u0 * (th - ch), p0 + o0 * (w - 0.28) + u0 * (th - ch), -o0, -o0, Vector2(3.0, 1.0), Vector2(3.0, 1.0), Vector2(Look.BODY, 0))
			road.quad(p0 + o0 * w + u0 * (th - ch), p0 + o0 * (w - 0.28) + u0 * (th - ch), p0 + o0 * (w - ch - 0.1) + u0 * (th - 0.25), p0 + o0 * (w - ch) + u0 * th, f, f, Vector2(3.0, 1.0), Vector2(3.0, 1.0), Vector2(Look.BODY, 0))
			var lp: Vector3 = p0 + o0 * (w - 0.285) + f * 0.5
			_gquad(glow, lp + u0 * 1.5 - f * 0.18, lp + u0 * 1.5 + f * 0.18, lp + u0 * 3.6 + f * 0.18, lp + u0 * 3.6 - f * 0.18, col * 0.8)
	var wr: float = w - ch
	road.quad(p0 - r0 * wr + u0 * th, p0 + r0 * wr + u0 * th, p1 + r1 * wr + u1 * th, p1 - r1 * wr + u1 * th, -u0, -u1, Vector2(th, v0), Vector2(th, v0 + 1.0), tag)
	if gi % 4 == 2:
		_gquad(glow, p0 - r0 * 0.8 + u0 * (th - 0.03), p0 + r0 * 0.8 + u0 * (th - 0.03), p1 + r1 * 0.8 + u1 * (th - 0.03), p1 - r1 * 0.8 + u1 * (th - 0.03), Color(1.0, 0.84, 0.62))
	# Mouth frames, so the hole in the building is easy to see from far off.
	for end in [[gi - 1, p0, u0, r0], [gi + 1, p1, u1, r1]]:
		if tunnel.has(end[0]):
			continue
		_mouth(glow, end[1], end[2], end[3], w, th, ch, _lin(Color(1.0, 0.78, 0.25)))

## A lit frame round the mouth of a tunnel with slanted corners.
func _mouth(glow: Look.Geo, p: Vector3, u: Vector3, r: Vector3, w: float, th: float, ch: float, fc: Color) -> void:
	for side in [-1.0, 1.0]:
		var o: Vector3 = r * side
		var e: Vector3 = p + o * w
		_gquad(glow, e - o * 0.2 - u * 0.4, e - u * 0.4, e + u * (th - ch), e - o * 0.2 + u * (th - ch), fc)
		if ch > 0.0:
			_gquad(glow, e - o * 0.2 + u * (th - ch), e + u * (th - ch), e - o * ch + u * th, e - o * (ch + 0.08) + u * (th - 0.2), fc)
	var wr := w - ch
	_gquad(glow, p - r * wr + u * (th - 0.2), p + r * wr + u * (th - 0.2), p + r * wr + u * th, p - r * wr + u * th, fc)

func _gquad(st: Look.Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.light(a, b, c, d, col)

func _tube_at(i: int) -> int:
	return int(engine.tubes[i]) if i >= 0 and i < engine.tubes.size() else 0

func _ground_at(i: int) -> float:
	return float(engine.gys[i]) if i >= 0 and i < engine.gys.size() else -1.0e9

const STREET_W := 13.0                    # half width of the street under the road
const GROUND_W := 34.0                    # and of the ground beyond its pavements
const LAMP_COL := Color(1.0, 0.82, 0.5)
const SUBWAY_COL := Color(1.0, 0.7, 0.15)
const SEWER_COL := Color(0.35, 1.0, 0.35)

## One metre of street under the road: asphalt, lit kerbs, lane dashes, a zebra crossing
## now and then, street lamps. `pit` = a gap in the road: the street is dug open there.
func _street_piece(road: Look.Geo, glow: Look.Geo, aura: Look.Geo, gi: int, i: int, p0: Vector3, p1: Vector3, r0: Vector3, r1: Vector3, pit: bool) -> void:
	var hw: float = engine.HW
	var y: float = _ground_at(i) - 0.42
	var a0 := Vector3(r0.x, 0.0, r0.z).normalized()
	var a1 := Vector3(r1.x, 0.0, r1.z).normalized()
	var c0 := Vector3(p0.x, y, p0.z)
	var c1 := Vector3(p1.x, y, p1.z)
	var v0 := float(gi % LOOP_M)
	var seg := gi / 12
	var nl: int = (int(engine.tints[maxi(0, seg * 12 - engine.s0)]) + seg) % 3
	var nr: int = (nl + 1 + seg % 2) % 3
	var inner: float = hw + 0.6 if pit else 0.0
	for side in [-1.0, 1.0]:
		var n: int = nl if side < 0.0 else nr
		var tag := Vector2(Look.STREET, n)
		road.quad(c0 + a0 * side * inner, c0 + a0 * side * STREET_W, c1 + a1 * side * STREET_W, c1 + a1 * side * inner, Vector3.UP, Vector3.UP, Vector2(side * inner, v0), Vector2(side * STREET_W, v0 + 1.0), tag)
		# The ground goes on past the pavement, falling away a little (on the inside of a bend
		# two stretches cross each other: they must not lie at the same height).
		var far0: Vector3 = c0 + a0 * side * GROUND_W - Vector3(0, 1.8, 0)
		var far1: Vector3 = c1 + a1 * side * GROUND_W - Vector3(0, 1.8, 0)
		road.quad(c0 + a0 * side * STREET_W, far0, far1, c1 + a1 * side * STREET_W, Vector3.UP, Vector3.UP, Vector2(side * STREET_W, v0), Vector2(side * GROUND_W, v0 + 1.0), tag)
		if pit:
			# The trench: asphalt each side of the hole, its walls going down into the dark.
			var t0: Vector3 = c0 + a0 * side * inner
			var t1: Vector3 = c1 + a1 * side * inner
			road.quad(t0, t0 - Vector3(0, 4, 0), t1 - Vector3(0, 4, 0), t1, -a0 * side, -a1 * side, Vector2(3.0, v0), Vector2(3.0, v0 + 1.0), Vector2(Look.BRICKS, 0))
	if pit:
		return
	var lift := Vector3(0, 0.03, 0)
	var lamp := _lin(LAMP_COL)
	for side in [-1.0, 1.0]:
		# Kerb: a lit line and a low step up to the pavement.
		var k0: Vector3 = c0 + a0 * side * (hw + 4.2)
		var k1: Vector3 = c1 + a1 * side * (hw + 4.2)
		var kc: Color = _neon(nl if side < 0.0 else nr)
		_gquad(glow, k0 + Vector3(0, 0.10, 0), k0 + Vector3(0, 0.16, 0), k1 + Vector3(0, 0.16, 0), k1 + Vector3(0, 0.10, 0), kc * 0.6)
		road.quad(k0, k0 + Vector3(0, 0.22, 0), k1 + Vector3(0, 0.22, 0), k1, -a0 * side, -a1 * side, Vector2(3.0, v0), Vector2(3.0, v0 + 1.0), Vector2(Look.BODY, 0))
		road.quad(k0 + Vector3(0, 0.22, 0), k0 + a0 * side * 0.3 + lift, k1 + a1 * side * 0.3 + lift, k1 + Vector3(0, 0.22, 0), Vector3.UP, Vector3.UP, Vector2(6.3, v0), Vector2(6.6, v0 + 1.0), Vector2(Look.STREET, 0))
		# Lane dashes on the street beside the ball's road.
		if gi % 6 < 3:
			var d0: Vector3 = c0 + a0 * side * (hw + 2.1) + lift
			var d1: Vector3 = c1 + a1 * side * (hw + 2.1) + lift
			_gquad(glow, d0 - a0 * 0.06, d0 + a0 * 0.06, d1 + a1 * 0.06, d1 - a1 * 0.06, Color(0.17, 0.17, 0.19))
		# A zebra crossing every 48 m.
		if gi % 48 < 3:
			for b in 4:
				var o: float = hw + 0.5 + b * 0.9
				_gquad(glow, c0 + a0 * side * o + lift, c0 + a0 * side * (o + 0.5) + lift, c1 + a1 * side * (o + 0.5) + lift, c1 + a1 * side * o + lift, Color(0.22, 0.22, 0.25))
		# Street lamps on the pavement, every 12 m, leaning their light over the street.
		if gi % 12 == 6:
			var base: Vector3 = c0 + a0 * side * (hw + 4.9)
			var top: Vector3 = base + Vector3(0, 4.2, 0)
			var fw := Vector3(-a0.z, 0.0, a0.x)
			var dark := Vector2(Look.BODY, 0)
			var z := Vector2(3.0, 1.0)
			road.quad(base - fw * 0.07, base + fw * 0.07, top + fw * 0.05, top - fw * 0.05, a0, a0, z, z, dark)
			road.quad(base - a0 * 0.07, base + a0 * 0.07, top + a0 * 0.05, top - a0 * 0.05, fw, fw, z, z, dark)
			var arm: Vector3 = top - a0 * side * 1.4 + Vector3(0, 0.25, 0)
			road.quad(top - Vector3(0, 0.05, 0), top + Vector3(0, 0.05, 0), arm + Vector3(0, 0.05, 0), arm - Vector3(0, 0.05, 0), fw, fw, z, z, dark)
			var head: Vector3 = arm - Vector3(0, 0.08, 0)
			var over: Vector3 = -a0 * side * 0.6
			_gquad(glow, head - fw * 0.22, head + fw * 0.22, head + fw * 0.22 + over, head - fw * 0.22 + over, lamp * 1.15)
			_gquad(glow, head - fw * 0.22, head + fw * 0.22, head + fw * 0.22 - Vector3(0, 0.08, 0), head - fw * 0.22 - Vector3(0, 0.08, 0), lamp * 1.15)
			# The cone of light in the wet air (two sheets).
			var foot: Vector3 = head + over * 0.5 - Vector3(0, 4.2, 0)
			for ax in [fw, a0]:
				var hc: Vector3 = head + over * 0.5
				aura.v.append_array(PackedVector3Array([hc - ax * 0.2, foot - ax * 1.7, foot + ax * 1.7, hc + ax * 0.2]))
				var on := Color(lamp.r, lamp.g, lamp.b, 0.38)
				var off := Color(lamp.r, lamp.g, lamp.b, 0.0)
				aura.c.append_array(PackedColorArray([on, off, off, on]))
				aura._faces()

## One metre of subway or sewer tunnel round the road (seen from inside and from the street).
func _tube_piece(node: Node3D, road: Look.Geo, glow: Look.Geo, gi: int, i: int, p0: Vector3, p1: Vector3, u0: Vector3, u1: Vector3, r0: Vector3, r1: Vector3) -> void:
	var kind := _tube_at(i)
	var sewer: bool = kind == engine.TUBE_SEWER
	var col: Color = _lin(SEWER_COL if sewer else SUBWAY_COL)
	var hw: float = engine.HW
	var w: float = hw + (1.5 if sewer else 1.1)
	var th := TUNNEL_H
	var ch := 1.6 if sewer else 0.7      # sewer: slanted corners, so it reads as a pipe
	var v0 := float(gi % LOOP_M)
	var v1 := v0 + 1.0
	var tag := Vector2(Look.BRICKS if sewer else Look.TILES, 0)
	var is_gap: bool = engine.kinds[i] == engine.GAP
	for side in [-1.0, 1.0]:
		var o0: Vector3 = r0 * side
		var o1: Vector3 = r1 * side
		var a0: Vector3 = p0 + o0 * w - u0 * 0.4
		var a1: Vector3 = p1 + o1 * w - u1 * 0.4
		var b0: Vector3 = p0 + o0 * w + u0 * (th - ch)
		var b1: Vector3 = p1 + o1 * w + u1 * (th - ch)
		road.quad(a0, b0, b1, a1, -o0, -o1, Vector2(-0.4, v0), Vector2(th - ch, v1), tag)
		road.quad(b0, p0 + o0 * (w - ch) + u0 * th, p1 + o1 * (w - ch) + u1 * th, b1, (-o0 - u0) * 0.707, (-o1 - u1) * 0.707, Vector2(th - ch, v0), Vector2(th, v1), tag)
		# The floor between the road and the wall: a platform edge (subway) or water (sewer).
		var e0: Vector3 = p0 + o0 * (hw + 0.14) - u0 * 0.3
		var e1: Vector3 = p1 + o1 * (hw + 0.14) - u1 * 0.3
		if sewer:
			var wave_: float = 0.16 + 0.07 * sin(float(gi) * 0.9)
			_gquad(glow, e0, a0 + u0 * 0.1, a1 + u1 * 0.1, e1, col * wave_)
		else:
			road.quad(e0, a0 + u0 * 0.1, a1 + u1 * 0.1, e1, u0, u1, Vector2(6.3, v0), Vector2(7.2, v1), Vector2(Look.STREET, 0))
			if not is_gap:
				_gquad(glow, e0 + o0 * 0.14 + u0 * 0.03, e0 + o0 * 0.26 + u0 * 0.03, e1 + o1 * 0.26 + u1 * 0.03, e1 + o1 * 0.14 + u1 * 0.03, _lin(Color(1.0, 0.85, 0.2)) * 0.6)
		# Lit bands along the wall.
		var s0v: Vector3 = p0 + o0 * (w - 0.03)
		var s1v: Vector3 = p1 + o1 * (w - 0.03)
		if sewer:
			_gquad(glow, s0v + u0 * 0.5, s1v + u1 * 0.5, s1v + u1 * 0.56, s0v + u0 * 0.56, col * 0.5)
			# A rib round the pipe every 4 m.
			if gi % 4 == 0:
				var f: Vector3 = (p1 - p0) * 0.3
				var z := Vector2(3.0, 1.0)
				var dark := Vector2(Look.BODY, 0)
				var q0: Vector3 = p0 + o0 * (w - 0.22)
				var q1: Vector3 = p0 + o0 * (w - ch - 0.10) + u0 * (th - 0.2)
				road.quad(a0, q0 - u0 * 0.4, q0 + u0 * (th - ch), b0, f, f, z, z, dark)
				road.quad(b0, q0 + u0 * (th - ch), q1, p0 + o0 * (w - ch) + u0 * th, f, f, z, z, dark)
				road.quad(q0 - u0 * 0.4, q0 + f - u0 * 0.4, q0 + f + u0 * (th - ch), q0 + u0 * (th - ch), -o0, -o0, z, z, dark)
				_gquad(glow, q0 - o0 * 0.01 + f * 0.3 + u0 * 1.2, q0 - o0 * 0.01 + f * 0.7 + u0 * 1.2, q0 - o0 * 0.01 + f * 0.7 + u0 * 2.4, q0 - o0 * 0.01 + f * 0.3 + u0 * 2.4, col * 0.55)
		else:
			_gquad(glow, s0v + u0 * 1.3, s1v + u1 * 1.3, s1v + u1 * 1.5, s0v + u0 * 1.5, col * 0.8)
			_gquad(glow, s0v + u0 * 2.6, s1v + u1 * 2.6, s1v + u1 * 2.64, s0v + u0 * 2.64, Color(0.25, 0.28, 0.36))
			# Wall panels (adverts) every 8 m, a pillar light between them.
			if gi % 8 < 3:
				var ax0 := float(gi % 8) / 3.0
				road.quad(s0v + u0 * 3.0, s1v + u1 * 3.0, s1v + u1 * 4.6, s0v + u0 * 4.6, -o0, -o0, Vector2(ax0, 0.0), Vector2(ax0 + 1.0 / 3.0, 1.0), Vector2(Look.ADVERT, (gi / 8) % 3))
			elif gi % 8 == 5:
				_gquad(glow, s0v + u0 * 0.2, s0v + (p1 - p0) * 0.12 + u0 * 0.2, s0v + (p1 - p0) * 0.12 + u0 * (th - ch), s0v + u0 * (th - ch), Color(0.55, 0.62, 0.80))
	var wr: float = w - ch
	road.quad(p0 - r0 * wr + u0 * th, p0 + r0 * wr + u0 * th, p1 + r1 * wr + u1 * th, p1 - r1 * wr + u1 * th, -u0, -u1, Vector2(th, v0), Vector2(th + 0.4, v1), tag)
	# Roof lights.
	if gi % 3 == 0:
		var lc: Color = col * 0.8 if sewer else Color(1.0, 0.90, 0.74)
		_gquad(glow, p0 - r0 * 0.7 + u0 * (th - 0.03), p0 + r0 * 0.7 + u0 * (th - 0.03), p0 + r0 * 0.7 + (p1 - p0) * 0.5 + u0 * (th - 0.03), p0 - r0 * 0.7 + (p1 - p0) * 0.5 + u0 * (th - 0.03), lc)
	# Mouths: a lit frame, and a sign over the way in.
	for end in [[i - 1, p0, u0, r0, true], [i + 1, p1, u1, r1, false]]:
		if _tube_at(end[0]) > 0 or end[0] < 0 or end[0] >= engine.tubes.size():
			continue
		var p: Vector3 = end[1]
		var u: Vector3 = end[2]
		_mouth(glow, p, u, end[3], w, th, ch, col)
		if end[4]:
			var lb := Label3D.new()
			lb.text = tr("SEWER") if sewer else tr("SUBWAY")
			lb.font_size = 96
			lb.pixel_size = 0.012
			lb.modulate = SEWER_COL if sewer else SUBWAY_COL
			lb.outline_size = 14
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			node.add_child(lb)
			lb.global_position = p + u * (th + 0.9)

## A tall glowing post (two crossed blades) at the edge of a gap.
func _beacon(st: Look.Geo, base: Vector3, u: Vector3, r: Vector3, f: Vector3, col: Color) -> void:
	var h := 1.5
	_gquad(st, base - r * 0.07, base + r * 0.07, base + r * 0.07 + u * h, base - r * 0.07 + u * h, col)
	_gquad(st, base - f * 0.07, base + f * 0.07, base + f * 0.07 + u * h, base - f * 0.07 + u * h, col)
	# A cap that reads from far off.
	_gquad(st, base - r * 0.2 + u * h, base + r * 0.2 + u * h, base + r * 0.2 + u * (h + 0.16), base - r * 0.2 + u * (h + 0.16), col)

func _pillar(st: Look.Geo, top: Vector3, right: Vector3) -> void:
	var a := Vector3(right.x, 0, right.z).normalized()
	var f := a.cross(Vector3.UP)
	var rings := [[0.0, 1.65, 0.55], [0.5, 1.55, 0.55], [2.4, 0.62, 0.55], [200.0, 0.62, 0.55]]   # depth, half width, half length
	for k in 3:
		var y0: float = rings[k][0]
		var y1: float = rings[k + 1][0]
		for s in 4:
			var n: Vector3 = [a, f, -a, -f][s]
			var t: Vector3 = [f, -a, -f, a][s]
			var on_a: bool = s % 2 == 0
			var d0: float = rings[k][1] if on_a else rings[k][2]
			var d1: float = rings[k + 1][1] if on_a else rings[k + 1][2]
			var w0: float = rings[k][2] if on_a else rings[k][1]
			var w1: float = rings[k + 1][2] if on_a else rings[k + 1][1]
			var q0: Vector3 = top + n * d0 - Vector3(0, y0, 0)
			var q1: Vector3 = top + n * d1 - Vector3(0, y1, 0)
			st.quad(q0 - t * w0, q0 + t * w0, q1 + t * w1, q1 - t * w1, n, n, Vector2(-1.0, y0), Vector2(1.0, y1), Vector2(Look.PILLAR, 0))

# ---------- objects ----------

func _sync_objects() -> void:
	var seen := {}
	for o in engine.objects:
		var id: int = o.id
		if o.hit and o.k != "gate":
			continue
		if float(o.s) > engine.s + 120.0:
			break
		seen[id] = true
		var n: Node3D = obj_nodes.get(id)
		if n == null:
			n = _make_obj(o)
			obj_nodes[id] = n
		_place_obj(n, o)
	for id in obj_nodes.keys():
		if not seen.has(id):
			obj_nodes[id].queue_free()
			obj_nodes.erase(id)

func _mat(key: String, make: Callable) -> Material:
	if not mats.has(key):
		mats[key] = make.call()
	return mats[key]

func _make_obj(o: Dictionary) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var hw: float = engine.HW
	match str(o.k):
		"gem":
			var mi := _part(n, _mat_mesh("gem", Look.gem_mesh), prop_mat, Vector3.ZERO)
			mi.name = "spin"
			_halo(n, _lin(Color(0.3, 1.0, 1.0)), 1.05)
		"block":
			var w: float = float(o.w) * hw * 2.0
			# Clear outline (owner 2026-12-09: obstacle edges should be obvious): glowing
			# corner posts, a lit front frame and a warning strip on the road before it.
			_part(n, Look.block_mesh(w), prop_mat, Vector3.ZERO)
			_part(n, _box(Vector3(w + 0.3, 0.015, 0.9)), _mat("block_warn", _glow.bind(_lin(Color(1.0, 0.45, 0.1, 0.38)), 1.0)), Vector3(0, 0.01, 0.9))
		"saw":
			var blade := Node3D.new()
			blade.name = "spin"
			n.add_child(blade)
			# _part(blade, disc, steel, Vector3.ZERO).rotation_degrees = Vector3(0, 0, 90)
			# for k in 10: tooth at Vector3(0, cos(a) * 0.55, sin(a) * 0.55), tooth.rotation.x = -a + 0.5
			# [2026-12-12] The blade faced sideways: from behind it was a thin line with a red
			# ball on it (owner: "do you just avoid the ball?"). It faces the player now -- a round
			# toothed blade with a red-hot face -- and the rail it runs on is grey, not red.
			_part(blade, _mat_mesh("saw", Look.saw_mesh.bind(_lin(SAW_COL))), prop_mat, Vector3.ZERO)
			# The slot it slides in.
			# var slot := _part(n, _box(Vector3(hw * 1.6, 0.02, 0.12)), ...
			# The slot shows the blade's real reach (2026-12-12: saws keep to one side now).
			# var slot := _part(n, _box(Vector3(float(o.amp) * 2.0 * hw + 1.0, 0.02, 0.12)), _mat("slot", _glow.bind(Color(1.0, 0.1, 0.1), 1.2)), Vector3.ZERO)
			var reach: float = float(o.amp) * 2.0 * hw + 1.0
			var slot := _part(n, Look.saw_slot_mesh(reach, _lin(SAW_COL)), prop_mat, Vector3.ZERO)
			slot.name = "slot"
			# A red danger glow round the blade so its reach reads at speed.
			_halo(blade, _lin(SAW_COL), 2.3)
		"laser":
			_part(n, _mat_mesh("laser_post", Look.laser_post_mesh.bind(hw, _lin(LASER_COL))), prop_mat, Vector3.ZERO)
			var beams := Node3D.new()
			beams.name = "beams"
			n.add_child(beams)
			# A red line on the road marks where the beams cross (owner 2026-12-09).
			# _part(n, _box(Vector3(hw * 2.0, 0.015, 0.3)), _mat("laser_floor", _glow.bind(Color(1.0, 0.1, 0.1, 0.6), 1.4)), Vector3(0, 0.01, 0))
			# for k in 3: ... _mat("beam", _glow.bind(Color(1.0, 0.08, 0.1), 2.6)) ...
			# [2026-12-12] Violet, not red (owner: "there's also a red wall?"): the beams, the
			# line on the road and a lit cap on each post.
			_part(n, _box(Vector3(hw * 2.0, 0.015, 0.3)), _mat("laser_floor_v", _glow.bind(_lin(Color(LASER_COL.r, LASER_COL.g, LASER_COL.b, 0.6)), 1.2)), Vector3(0, 0.01, 0))
			_part(beams, _mat_mesh("beams", Look.beams_mesh.bind(hw, _lin(LASER_COL))), prop_mat, Vector3.ZERO)
			_part(beams, _mat_mesh("beam_sheet", _quad_mesh.bind(Vector2(hw * 2.0, 0.78))), _mat("beam_field", _field_mat.bind(LASER_COL, 0.55)), Vector3(0, 0.38, -0.02))
		"boost", "slow":
			var boost: bool = o.k == "boost"
			# var col := Color(0.15, 1.0, 0.95) if boost else Color(1.0, 0.15, 0.2)
			var col := Color(0.15, 1.0, 0.95) if boost else SLOW_COL   # speed trap: lime, not red
			_part(n, _mat_mesh("pad_" + str(o.k), Look.pad_mesh.bind(_lin(col), boost)), prop_mat, Vector3.ZERO)
			_halo(n, _lin(col), 2.0, Vector3(0, 0.15, 0))
		"shield", "magnet", "orb":
			var col2: Color = Color(0.35, 0.7, 1.0) if o.k == "shield" else (Color(1.0, 0.8, 0.2) if o.k == "magnet" else GATE_COLORS[int(o.col)])
			var key := str(o.k) + str(o.col)
			var core := _part(n, _mat_mesh("core_" + key, Look.pickup_mesh.bind(str(o.k), _lin(col2))), prop_mat, Vector3.ZERO)
			core.name = "spin"
			_part(n, _mat_mesh("shell", _sphere.bind(0.44)), _mat("shell_" + key, _bubble_mat.bind(col2)), Vector3.ZERO)
			_halo(n, _lin(col2), 1.7)
			if o.k == "orb":
				_shape_mark(n, int(o.col), _lin(col2), 0.18, Vector3(0, 0.66, 0))
		"cp":
			# Checkpoint arch (owner 2026-12-12): green posts, a lit bar with the distance,
			# a chequered line across the road.
			var lb := Label3D.new()
			# lb.text = tr("CHECKPOINT") + "  %d m" % int(float(o.n) * engine.CP_LEN)
			var cp_at: float = float(o.n) * engine.CP_LEN
			lb.text = tr("CHECKPOINT") + "  %d m" % int(cp_at)
			# Owner 2026-12-12: "checkpoints that mark a new level": the arch where a level
			# starts is gold, taller, and names the level.
			var gold := is_zero_approx(fmod(cp_at, engine.ZONE_LEN))
			_part(n, _mat_mesh("arch" + str(gold), Look.arch_mesh.bind(hw, gold)), prop_mat, Vector3.ZERO)
			if gold:
				var ll := Label3D.new()
				ll.text = tr("LEVEL %d") % engine.level_at(cp_at) + "\n" + tr(str(engine.ZONES[engine.zone_at(cp_at)].name))
				ll.font_size = 80
				ll.pixel_size = 0.005
				ll.modulate = Color(1.0, 0.9, 0.5)
				ll.outline_size = 12
				ll.position = Vector3(0, 3.95, 0.1)
				n.add_child(ll)
				# Into another world: the arch is a portal, filled with the colour of what lies behind.
				var to := str(engine.place_at(cp_at))
				var from := str(engine.place_at(cp_at - 1.0))
				if to != from:
					var pc := Color(portal_colour(to, from))
					_part(n, _mat_mesh("portal", _quad_mesh.bind(Vector2(hw * 2.0, 2.46))), _mat("portal_" + to, _field_mat.bind(pc, 1.0)), Vector3(0, 1.23, -0.02))
					_halo(n, _lin(pc), 9.0, Vector3(0, 1.6, -0.1))
			lb.font_size = 72
			lb.pixel_size = 0.004
			lb.modulate = Color(0.75, 1.0, 0.8)
			lb.outline_size = 10
			lb.position = Vector3(0, 2.75, 0.1)
			n.add_child(lb)
		"gate":
			var gc: Color = GATE_COLORS[int(o.col)]
			_part(n, _mat_mesh("gate" + str(o.col), Look.gate_mesh.bind(hw, _lin(gc))), prop_mat, Vector3.ZERO)
			_part(n, _mat_mesh("gate_quad", _quad_mesh.bind(Vector2(hw * 2.0, 2.34))), _mat("gate_f" + str(o.col), _field_mat.bind(gc, 0.5)), Vector3(0, 1.17, 0))
			_shape_mark(n, int(o.col), _lin(gc), 0.4, Vector3(0, 1.6, 0))
	return n

func _quad_mesh(sz: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = sz
	return q

func _field_mat(c: Color, strength: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _mat_shader("field", Look.FIELD)
	m.set_shader_parameter("col", _v(_lin(c)))
	m.set_shader_parameter("strength", strength)
	return m

func _bubble_mat(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _mat_shader("bubble", Look.BUBBLE)
	m.set_shader_parameter("col", _v(_lin(c)))
	return m

## Each gate colour also has a shape (circle, triangle, square), so colour is never the only cue.
func _shape_mark(n: Node3D, col: int, c: Color, r: float, pos: Vector3) -> void:
	var m := _mat("mark" + str(col), _glow.bind(c, 2.4))
	match col:
		0:
			var t := TorusMesh.new()
			t.inner_radius = r * 0.8
			t.outer_radius = r
			_part(n, t, m, pos).rotation_degrees = Vector3(90, 0, 0)
		1:
			var p := PrismMesh.new()
			p.size = Vector3(r * 2.0, r * 1.8, 0.06)
			_part(n, p, m, pos)
		_:
			_part(n, _box(Vector3(r * 1.7, r * 1.7, 0.06)), m, pos)

func _place_obj(n: Node3D, o: Dictionary) -> void:
	var x: float = float(o.x)
	var hh: float = float(o.h)
	if o.k == "saw":
		x = engine.saw_x(o)
	var t: Transform3D = engine.xform(float(o.s))
	var base := t.origin + t.basis.y * hh
	n.global_transform = Transform3D(t.basis, base + t.basis.x * (x * engine.HW))
	var sp := n.get_node_or_null("spin")
	if sp:
		if o.k == "saw":
			sp.position = Vector3(0, 0.5, 0)
			# sp.rotation.x = -clock * 14.0
			sp.position = Vector3(0, 0.62, 0)
			sp.rotation.z = -clock * 14.0
		else:
			sp.rotation.y = clock * 2.5
			sp.position.y = 0.08 * sin(clock * 4.0 + float(o.s))
	if o.k == "saw":
		var slot := n.get_node_or_null("slot")
		if slot:
			slot.global_position = base + t.basis.x * (float(o.x) * engine.HW) + t.basis.y * 0.01
	if o.k == "laser":
		var on: bool = engine.laser_on(o)
		var beams := n.get_node("beams") as Node3D
		beams.visible = on or fmod(clock * 8.0, 1.0) < 0.15
	if o.k == "cp" or o.k == "gate":
		# Gone just before the camera flies through the bar over the road (it filled the screen).
		n.visible = float(o.s) - engine.s > 2.2 - cam_back
	if o.k == "gate" and o.hit and n.visible:
		n.visible = fmod(clock * 10.0, 1.0) < 0.5

# ---------- per frame ----------

func tick(dt: float) -> void:
	clock += dt
	_tick_mood(dt)
	_sync_chunks()
	_sync_objects()
	var t: Transform3D = engine.xform(engine.s)
	var r: float = engine.BR
	var pos: Vector3 = t.origin + t.basis.x * (engine.x * engine.HW) + t.basis.y * (engine.h + r)
	ball_root.global_transform = Transform3D(t.basis, pos)
	ball.basis = Basis(Vector3.RIGHT, -engine.spin)
	ball_mat.set_shader_parameter("time", clock)
	halo.visible = engine.color >= 0
	if halo.visible:
		halo.material_override = _mat("halo" + str(engine.color), _glow.bind(GATE_COLORS[engine.color], 1.0))
		halo.rotation = Vector3(0, clock * 2.0, PI / 2.0)
	shield_bubble.visible = engine.shield_t > 0.0 or engine.boost_t > 0.0
	if shield_bubble.visible:
		var sc := Color(0.3, 0.7, 1.0) if engine.shield_t > 0.0 else Color(0.15, 1.0, 0.95)
		# The last second and a half it flickers, so the end does not come as a surprise.
		var left: float = maxf(engine.shield_t, engine.boost_t)
		shield_mat.set_shader_parameter("col", _v(_lin(sc)))
		shield_mat.set_shader_parameter("power", 1.0 if left > 1.5 else 0.45 + 0.55 * absf(sin(clock * 12.0)))
	road_mat.set_shader_parameter("ball_pos", pos)
	road_mat.set_shader_parameter("ball_glow", 1.7 if engine.boost_t > 0.0 else 1.0)
	_tick_wave(dt)
	# Speed tail: where the ball was in the last `tail_keep` seconds.
	tail_pts.push_front([pos, clock])
	while tail_pts.size() > 3 and clock - float(tail_pts[-1][1]) > tail_keep:
		tail_pts.pop_back()
	# Camera: behind and above the ball in the road's own frame (so twists and loops turn the world).
	# var back: Transform3D = engine.xform(engine.s - 6.5)
	# var eye: Vector3 = back.origin + back.basis.y * 2.5 + back.basis.x * (engine.x * engine.HW * 0.5)
	# Faster = higher and a little further back, so more road ahead shows (owner 2026-12-09).
	var fast := clampf((engine.speed - engine.START_SPEED) / (engine.MAX_SPEED - engine.START_SPEED), 0.0, 1.0)
	cam_back = 6.5 + fast * 2.5
	var back: Transform3D = engine.xform(engine.s - cam_back)
	var eye: Vector3 = back.origin + back.basis.y * (2.5 + fast * 3.0) + back.basis.x * (engine.x * engine.HW * 0.5)
	var look: Vector3 = engine.point(engine.s + 7.0, engine.x * 0.4, 0.4)
	var want := Transform3D(Basis.IDENTITY, eye).looking_at(look, back.basis.y)
	if not cam_ready:
		cam.global_transform = want
		cam_ready = true
	else:
		cam.global_transform = cam.global_transform.interpolate_with(want, minf(1.0, dt * 7.0))
	cam.fov = lerpf(cam.fov, 70.0 + (14.0 if engine.boost_t > 0.0 else 0.0) + engine.speed * 0.25, minf(1.0, dt * 3.0))
	sky.global_position = cam.global_position
	sky_mat.set_shader_parameter("drift", Vector2(cam.global_position.x, cam.global_position.z) * 1.05 / 160.0)
	_draw_tail()
	if place == "":
		_update_cars(pos, -t.basis.z)
	places.tick(dt, cam.global_transform, pos, -t.basis.z)

func snap_camera() -> void:
	cam_ready = false
	tail_pts.clear()

## A new road (new run or checkpoint restart): drop every piece of the old one, or the
## chunks and objects it left ahead would stand where the new road goes.
func reset_road() -> void:
	for c in chunks.values():
		c.queue_free()
	chunks.clear()
	tunnel.clear()
	for id in obj_nodes.keys():
		obj_nodes[id].queue_free()
	obj_nodes.clear()
	mood_now = true
	mood_zone = -1              # the world is laid out again round the new road
	flash_t = 0.0
	snap_camera()

func _draw_tail() -> void:
	tail_mesh.clear_surfaces()
	if tail_pts.size() < 3:
		return
	tail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var cpos := cam.global_position
	var n := tail_pts.size()
	var col: Color = tail_col if not voodoo else _lin(Color(1.0, 0.45, 0.1))
	if fx_id == "comet" and not voodoo:
		col = _lin(Color.from_hsv(fmod(clock * 0.15, 1.0), 0.6, 1.0))
	for i in n:
		var p: Vector3 = tail_pts[i][0]
		var nxt: Vector3 = tail_pts[mini(i + 1, n - 1)][0]
		var prv: Vector3 = tail_pts[maxi(i - 1, 0)][0]
		var dir := (prv - nxt)
		if dir.length() < 0.001:
			dir = Vector3.FORWARD
		var side := dir.cross(cpos - p).normalized()
		var k := 1.0 - float(i) / float(n - 1)
		var w: float = engine.BR * (0.35 + 0.65 * k) * tail_width
		for e in [1.0, -1.0]:
			tail_mesh.surface_set_color(Color(col.r, col.g, col.b, 1.0))
			tail_mesh.surface_set_uv(Vector2(1.0 - k, 0.5 + 0.5 * e))
			tail_mesh.surface_add_vertex(p + side * w * e)
	tail_mesh.surface_end()

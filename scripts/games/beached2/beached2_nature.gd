extends Node3D

## Beached 2: weather you can see and hear, and the island's animals (owner 2026-12-16: "add in weather of all
## types"; "add in any wildlife that could be missing. parrot (and birdcage for awesome little buddy?) lizards,
## fish, etc etc."). Everything is built from simple shapes in code (no model or sound files: nothing to
## licence), lives under the world's root and is driven by `tick()` from World.tick.
##   weather: lightning + thunder (storm), blowing sand and leaves (wind, storm), heat shimmer (heatwave),
##            a cold blue tint and her breath (cold snap), splashes on the sand (rain), a rainbow after rain
##   animals: seagulls over the shore, a wild parrot that hops between palm crowns (it moves into the birdcage
##            once one is built: the pet parrot), lizards on the warm sand, fish that leap in the shallows,
##            butterflies by day, fireflies by night, starfish on the wet sand
## The crabs (beached2_crabs.gd) and the dolphin (World) are older and stay where they are.

const D = preload("res://scripts/games/beached2/beached2_data.gd")
const Wildlife = preload("res://scripts/games/beached2/beached2_wildlife.gd")
const U := 60.0

var world                     # beached2_world.gd
var wildlife                  # beached2_wildlife.gd
var weather := "clear"
var _was := ""                # last frame's weather (a rainbow when the rain stops)
var _t := 0.0
var _day := 1.0               # 1 = full day, 0 = night (from World)
var _rainbow_until := -1.0
var _rainbow: MeshInstance3D
var _bolt: MeshInstance3D
var _bolt_until := 0.0
var _next_bolt := 4.0
var _flash := 0.0             # 0..1 brightness of a lightning flash, fades fast
var _thunder_at := -1.0
var _dust: CPUParticles3D
var _leaves: CPUParticles3D
var _splash: CPUParticles3D
var _breath: CPUParticles3D
var _next_breath := 0.0
var _overlay: ColorRect       # cold / heat tint + heat shimmer (screen space)
var _overlay_mat: ShaderMaterial
var _wind_player: AudioStreamPlayer
var _wind_extra = 0.0         # the player's game-sound volume (Settings.group_db); null = sounds off
var _gulls: Array = []        # [Node3D, wing L, wing R, phase, radius, centre]
var _parrot: Node3D           # the wild one
var _parrot_wings: Array = []
var _parrot_from := Vector3.ZERO
var _parrot_to := Vector3.ZERO
var _parrot_fly := 0.0        # 0..1 along the hop, -1 = perched
var _parrot_next := 3.0
var _pet: Node3D              # the one in the birdcage
var _post_gull: Array = []    # the Seagull Express gull on its post (GP10, 2026-12-16): _make_gull's array
var _lizards: Array = []      # [Node3D, target Vector2, pause until, body]
var _leaper: Node3D
var _leap_from := Vector3.ZERO
var _leap_t := -1.0
var _next_leap := 5.0
var _butterflies: Array = []  # [Node3D, wing L, wing R, home Vector3, phase]
var _fireflies: CPUParticles3D
var _next_gull_call := 6.0
var _next_parrot_call := 9.0
static var _snd := {}         # made once: "thunder", "wind", "gull", "squawk", "chirp" -> AudioStreamWAV

func setup(w) -> void:
	world = w
	_build_weather()
	_build_animals()
	wildlife = Wildlife.new()      # fish, birds and the rest (2027-01-01)
	add_child(wildlife)
	wildlife.setup(w, self)

# ================================================================ weather

func _build_weather() -> void:
	# the rainbow: a big arc far over the sea, drawn by a shader (bands of colour, soft edges)
	_rainbow = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 118.0
	tm.outer_radius = 130.0
	tm.rings = 48
	tm.ring_segments = 4
	_rainbow.mesh = tm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
uniform float alpha = 0.0;
varying float r;
void vertex() { r = length(VERTEX.xz); }
void fragment() {
	float k = clamp((r - 118.0) / 12.0, 0.0, 1.0);
	vec3 c = clamp(abs(fract(k * 0.85 + vec3(0.0, 0.66, 0.33)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	float edge = smoothstep(0.0, 0.18, k) * smoothstep(1.0, 0.82, k);
	ALBEDO = c;
	ALPHA = alpha * edge * 0.55;
}"""
	sm.shader = sh
	_rainbow.material_override = sm
	_rainbow.rotation_degrees = Vector3(90, 0, 0)      # stood up, facing the camera's side of the island
	_rainbow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rainbow.visible = false
	world.root.add_child(_rainbow)
	# lightning bolt: a jagged line strip, unshaded white
	_bolt = MeshInstance3D.new()
	_bolt.mesh = ImmediateMesh.new()
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.92, 0.95, 1.0)
	bm.disable_fog = true
	_bolt.material_override = bm
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	world.root.add_child(_bolt)
	# blowing sand (wind, storm): pale streaks low over the beach, round the camera's view
	_dust = _particles(160, 1.4, Vector3(9, 0.4, 7), Color(0.93, 0.85, 0.68, 0.45), Vector3(0.18, 0.02, 0.02))
	_dust.direction = Vector3(1, 0.05, 0.2)
	_dust.initial_velocity_min = 6.0
	_dust.initial_velocity_max = 10.0
	_leaves = _particles(24, 3.0, Vector3(9, 1.5, 7), Color(0.38, 0.62, 0.25), Vector3(0.12, 0.01, 0.08))
	_leaves.direction = Vector3(1, 0.3, 0.1)
	_leaves.initial_velocity_min = 4.0
	_leaves.initial_velocity_max = 7.0
	_leaves.angular_velocity_min = -360.0
	_leaves.angular_velocity_max = 360.0
	_leaves.gravity = Vector3(0, -0.6, 0)
	# rain hitting the sand: little white blips
	_splash = _particles(120, 0.25, Vector3(8, 0.02, 6), Color(0.9, 0.95, 1.0, 0.7), Vector3(0.05, 0.05, 0.05))
	_splash.direction = Vector3.UP
	_splash.initial_velocity_min = 0.4
	_splash.initial_velocity_max = 0.9
	_splash.gravity = Vector3(0, -6, 0)
	# her breath on a cold morning
	_breath = _particles(10, 1.4, Vector3(0.03, 0.03, 0.03), Color(1, 1, 1, 0.35), Vector3(0.09, 0.09, 0.09))
	_breath.one_shot = true
	_breath.direction = Vector3(0, 0.3, 1)
	_breath.initial_velocity_min = 0.25
	_breath.initial_velocity_max = 0.45
	_breath.gravity = Vector3(0, 0.15, 0)
	_breath.scale_amount_min = 1.0
	_breath.scale_amount_max = 2.6
	# tint + shimmer over the picture (a CanvasLayer under the HUD)
	var cl := CanvasLayer.new()
	cl.layer = -1
	add_child(cl)
	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_mat = ShaderMaterial.new()
	var os := Shader.new()
	os.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec4 tint = vec4(0.0);
uniform float shimmer = 0.0;
uniform float flash = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	float low = smoothstep(0.35, 1.0, uv.y);      // the hot sand wobbles, the sky does not
	uv.x += sin(uv.y * 90.0 + TIME * 4.0) * 0.0016 * shimmer * low;
	vec3 c = texture(screen, uv).rgb;
	c = mix(c, tint.rgb, tint.a);
	c += vec3(0.85, 0.9, 1.0) * flash;
	COLOR = vec4(c, 1.0);
}"""
	_overlay_mat.shader = os
	_overlay.material = _overlay_mat
	_overlay.visible = false
	cl.add_child(_overlay)
	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = _sound("wind")
	_wind_player.volume_db = -60.0
	_wind_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_wind_player)
	var settings = get_node_or_null("/root/Settings")
	if get_node_or_null("/root/Sfx") == null:
		_wind_extra = null
	elif settings and settings.has_method("group_db"):
		_wind_extra = settings.group_db("game")

func _particles(n: int, life: float, box: Vector3, col: Color, size: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	var m := BoxMesh.new()
	m.size = size
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	if col.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.root.add_child(p)
	return p

## The weather now (World.set_sky) and how much day there is (0 night .. 1 day).
func set_weather(w: String, day: float) -> void:
	weather = w
	_day = day

func _weather_tick(dt: float) -> void:
	var cam: Camera3D = world.cam
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	var near := cam.position + flat * 9.0
	near.y = 0.3
	var wet_was := _was in ["rain", "storm", "drizzle"]
	if _was != "" and wet_was and not (weather in ["rain", "storm", "drizzle", "fog"]):
		_rainbow_until = _t + 240.0      # four minutes of rainbow once the rain stops (day only)
	_was = weather
	# lightning
	if weather == "storm":
		_next_bolt -= dt
		if _next_bolt <= 0.0:
			_strike(cam.position + flat.rotated(Vector3.UP, randf_range(-0.9, 0.9)) * randf_range(60.0, 120.0))
			_next_bolt = randf_range(5.0, 13.0)
	_bolt.visible = _t < _bolt_until
	_flash = maxf(_flash - dt * 4.5, 0.0)
	if _thunder_at > 0.0 and _t >= _thunder_at:
		_thunder_at = -1.0
		_play("thunder", -4.0, randf_range(0.8, 1.1))
	# wind: sand, leaves, the sound
	var windy := weather in ["wind", "storm"]
	_dust.emitting = windy
	_leaves.emitting = windy or weather == "rain"
	_dust.position = near
	_leaves.position = near + Vector3(0, 1.0, 0)
	var want_db := -12.0 if weather == "storm" else (-16.0 if weather == "wind" else (-26.0 if weather in ["rain", "drizzle"] else -60.0))
	if _wind_extra == null:
		want_db = -60.0
	else:
		want_db = minf(want_db + float(_wind_extra), -12.0) if want_db > -59.0 else want_db
	if want_db > -59.0 and not _wind_player.playing:
		_wind_player.play()
	_wind_player.volume_db = move_toward(_wind_player.volume_db, want_db, dt * 12.0)
	if _wind_player.volume_db <= -59.0 and _wind_player.playing:
		_wind_player.stop()
	# rain on the sand
	_splash.emitting = weather in ["rain", "storm", "drizzle"]
	_splash.amount = 120 if weather != "drizzle" else 40
	_splash.position = near
	# rainbow opposite the sun, only in daylight
	var bow := 0.0
	if _t < _rainbow_until and _day > 0.5:
		bow = clampf((_rainbow_until - _t) / 30.0, 0.0, 1.0) * clampf((_t - (_rainbow_until - 240.0)) / 8.0, 0.0, 1.0)
	_rainbow.visible = bow > 0.01
	if _rainbow.visible:
		# centre well below the horizon: only the top of the bow shows, low over the sea (about 6-12 degrees up)
		_rainbow.position = cam.position + flat * 230.0 + Vector3(0, -95.0, 0)
		_rainbow.look_at(cam.position + Vector3(0, -95.0, 0), Vector3.UP)
		_rainbow.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		(_rainbow.material_override as ShaderMaterial).set_shader_parameter("alpha", bow)
	# cold breath
	if weather == "cold_snap" and world.castaway:
		_next_breath -= dt
		if _next_breath <= 0.0:
			_next_breath = randf_range(2.5, 4.0)
			var c = world.castaway
			var head: Vector3 = c.spot3() + Vector3(0, 1.45, 0) + Vector3(sin(c._yaw), 0, cos(c._yaw)) * 0.15
			_breath.position = head
			_breath.direction = Vector3(sin(c._yaw), 0.3, cos(c._yaw))
			_breath.restart()
	# screen tint / shimmer / flash
	var tint := Color(0, 0, 0, 0)
	var shimmer := 0.0
	if weather == "heatwave" and _day > 0.4:
		tint = Color(1.0, 0.72, 0.4, 0.07)
		shimmer = 1.0
	elif weather == "cold_snap":
		tint = Color(0.55, 0.72, 1.0, 0.1)
	_overlay.visible = tint.a > 0.0 or shimmer > 0.0 or _flash > 0.0
	_overlay_mat.set_shader_parameter("tint", tint)
	_overlay_mat.set_shader_parameter("shimmer", shimmer)
	_overlay_mat.set_shader_parameter("flash", _flash * 0.35)

## A bolt far out at sea, a flash, and thunder a little later (sound is slower than light).
func _strike(at: Vector3) -> void:
	var im: ImmediateMesh = _bolt.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var p := Vector3(at.x, 55.0, at.z)
	var branch_from := Vector3.INF
	for i in 14:
		var q := p + Vector3(randf_range(-4.0, 4.0), -4.0, randf_range(-2.0, 2.0))
		for w in 3:      # three side-by-side lines: a bolt thick enough to see far away
			var o := Vector3(w * 0.25, 0, 0)
			im.surface_add_vertex(p + o)
			im.surface_add_vertex(q + o)
		if i == 5:
			branch_from = q
		p = q
	if branch_from != Vector3.INF:
		var b := branch_from
		for i in 4:
			var q := b + Vector3(randf_range(1.0, 4.0), -3.5, randf_range(-1.0, 1.0))
			im.surface_add_vertex(b)
			im.surface_add_vertex(q)
			b = q
	im.surface_end()
	_bolt_until = _t + 0.18
	_flash = 1.0
	_thunder_at = _t + clampf(at.distance_to(world.cam.position) / 60.0, 0.6, 2.5)

# ================================================================ animals

func _build_animals() -> void:
	for i in 3:
		_gulls.append(_make_gull(i))
	_parrot = _make_parrot()
	_parrot.position = _palm_top("E")
	world.root.add_child(_parrot)
	_pet = _make_parrot()
	_pet.scale = Vector3.ONE * 0.9
	_pet.visible = false
	world.root.add_child(_pet)
	_post_gull = _make_gull(9)
	_post_gull[0].visible = false
	for i in 4:
		var lz := _make_lizard(i)
		var spot := Vector2(randf_range(-700, 800), randf_range(-150, 420))
		for k in 20:
			if world.walkable(spot):
				break
			spot = Vector2(randf_range(-700, 800), randf_range(-150, 420))
		lz.position = world.to3(spot)
		world.root.add_child(lz)
		_lizards.append([lz, spot, randf_range(1.0, 6.0)])
	_leaper = _make_fish()
	_leaper.visible = false
	world.root.add_child(_leaper)
	for i in 5:
		var bf := _make_butterfly(i)
		_butterflies.append(bf)
	_fireflies = CPUParticles3D.new()
	_fireflies.amount = 40
	_fireflies.lifetime = 5.0
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(24, 1.2, 2.5)
	_fireflies.direction = Vector3.UP
	_fireflies.spread = 180.0
	_fireflies.initial_velocity_min = 0.05
	_fireflies.initial_velocity_max = 0.25
	_fireflies.gravity = Vector3.ZERO
	var fm := SphereMesh.new()
	fm.radius = 0.035
	fm.height = 0.07
	fm.radial_segments = 6
	fm.rings = 3
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(0.85, 1.0, 0.45)
	fmat.emission_enabled = true
	fmat.emission = Color(0.8, 1.0, 0.4)
	fmat.emission_energy_multiplier = 3.0
	fm.material = fmat
	_fireflies.mesh = fm
	_fireflies.position = Vector3(0, 1.0, -12.5)      # along the jungle edge behind the beach
	_fireflies.emitting = false
	_fireflies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.root.add_child(_fireflies)
	# starfish on the wet sand near the waterline
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 7:
		var x := rng.randf_range(-24.0, 26.0)
		var z := 0.0
		for k in 40:      # walk out from the middle until just inside the waterline
			var p := Vector2(x, z) * U
			if world.n_of(p) > 0.96:
				break
			z += 0.5
		var sf := _make_starfish(rng)
		sf.position = world.to3(Vector2(x, z - 0.6) * U, 0.01)
		sf.rotation.y = rng.randf() * TAU
		world.root.add_child(sf)

static func _m(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

static func _mesh(mesh: Mesh, mat: Material, pos := Vector3.ZERO, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	return mi

static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	return s

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

static func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 6
	return c

func _make_gull(i: int) -> Array:
	var g := Node3D.new()
	var white := _m(Color(0.97, 0.97, 0.95))
	var grey := _m(Color(0.62, 0.66, 0.7))
	g.add_child(_mesh(_sphere(0.13), white, Vector3.ZERO, Vector3(1, 0.8, 2.2)))
	g.add_child(_mesh(_sphere(0.09), white, Vector3(0, 0.06, 0.26)))
	g.add_child(_mesh(_cone(0.03, 0.12), _m(Color(1.0, 0.75, 0.2)), Vector3(0, 0.05, 0.38), Vector3.ONE, Vector3(90, 0, 0)))
	var wl := Node3D.new()
	var wr := Node3D.new()
	wl.add_child(_mesh(_box(0.55, 0.02, 0.2), grey, Vector3(-0.3, 0, 0)))
	wr.add_child(_mesh(_box(0.55, 0.02, 0.2), grey, Vector3(0.3, 0, 0)))
	g.add_child(wl)
	g.add_child(wr)
	world.root.add_child(g)
	return [g, wl, wr, randf() * TAU, randf_range(9.0, 16.0), Vector3(randf_range(-12.0, 12.0), randf_range(7.0, 11.0), randf_range(4.0, 12.0)), i]

func _make_parrot() -> Node3D:
	var p := Node3D.new()
	var red := _m(Color(0.86, 0.12, 0.1), 0.6)
	p.add_child(_mesh(_sphere(0.09), red, Vector3(0, 0.12, 0), Vector3(1, 1.3, 1)))
	p.add_child(_mesh(_sphere(0.07), red, Vector3(0, 0.27, 0.02)))
	p.add_child(_mesh(_cone(0.025, 0.07), _m(Color(0.95, 0.9, 0.78)), Vector3(0, 0.26, 0.09), Vector3.ONE, Vector3(100, 0, 0)))
	p.add_child(_mesh(_sphere(0.016), _m(Color(0.05, 0.05, 0.05)), Vector3(0.045, 0.29, 0.05)))
	p.add_child(_mesh(_sphere(0.016), _m(Color(0.05, 0.05, 0.05)), Vector3(-0.045, 0.29, 0.05)))
	p.add_child(_mesh(_box(0.05, 0.22, 0.02), _m(Color(0.15, 0.35, 0.9)), Vector3(0, 0.0, -0.08), Vector3.ONE, Vector3(-25, 0, 0)))
	var wl := Node3D.new()
	var wr := Node3D.new()
	wl.position = Vector3(-0.08, 0.16, 0)
	wr.position = Vector3(0.08, 0.16, 0)
	wl.add_child(_mesh(_box(0.03, 0.17, 0.1), _m(Color(0.95, 0.8, 0.1)), Vector3(-0.01, -0.04, 0)))
	wr.add_child(_mesh(_box(0.03, 0.17, 0.1), _m(Color(0.15, 0.55, 0.25)), Vector3(0.01, -0.04, 0)))
	p.add_child(wl)
	p.add_child(wr)
	p.set_meta("wings", [wl, wr])
	return p

func _make_lizard(i: int) -> Node3D:
	var lz := Node3D.new()
	var col: Color = [Color(0.35, 0.62, 0.25), Color(0.55, 0.45, 0.28), Color(0.28, 0.5, 0.42), Color(0.6, 0.55, 0.3)][i % 4]
	var m := _m(col, 0.7)
	lz.add_child(_mesh(_sphere(0.05), m, Vector3(0, 0.04, 0), Vector3(0.8, 0.5, 2.6)))
	lz.add_child(_mesh(_sphere(0.035), m, Vector3(0, 0.05, 0.15), Vector3(0.9, 0.7, 1.3)))
	var tail := _mesh(_cone(0.025, 0.24), m, Vector3(0, 0.035, -0.22), Vector3.ONE, Vector3(-90, 0, 0))
	lz.add_child(tail)
	for side in [-1.0, 1.0]:
		for front in [-1.0, 1.0]:
			lz.add_child(_mesh(_box(0.06, 0.012, 0.015), m, Vector3(side * 0.05, 0.015, front * 0.06), Vector3.ONE, Vector3(0, side * front * 30.0, 0)))
	lz.scale = Vector3.ONE * randf_range(0.9, 1.3)
	return lz

func _make_fish() -> Node3D:
	var f := Node3D.new()
	var path := "res://games/beached2/models/ksurv/fish.glb"
	if ResourceLoader.exists(path):
		var m: Node3D = load(path).instantiate()
		m.scale = Vector3.ONE * 0.6
		f.add_child(m)
	else:
		f.add_child(_mesh(_sphere(0.1), _m(Color(0.6, 0.7, 0.8), 0.3), Vector3.ZERO, Vector3(0.5, 0.8, 2.0)))
	return f

func _make_butterfly(i: int) -> Array:
	var b := Node3D.new()
	var col: Color = [Color(1.0, 0.6, 0.1), Color(0.3, 0.55, 1.0), Color(1.0, 0.95, 0.4), Color(0.95, 0.4, 0.7), Color(1, 1, 1)][i % 5]
	var m := _m(col, 0.6)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wl := Node3D.new()
	var wr := Node3D.new()
	wl.add_child(_mesh(_box(0.07, 0.005, 0.06), m, Vector3(-0.04, 0, 0)))
	wr.add_child(_mesh(_box(0.07, 0.005, 0.06), m, Vector3(0.04, 0, 0)))
	b.add_child(wl)
	b.add_child(wr)
	b.add_child(_mesh(_box(0.012, 0.012, 0.06), _m(Color(0.1, 0.08, 0.05))))
	var home := Vector3(randf_range(-20.0, 22.0), 0.6, randf_range(-11.0, -6.0))
	b.position = home
	world.root.add_child(b)
	return [b, wl, wr, home, randf() * TAU]

func _make_starfish(rng: RandomNumberGenerator) -> Node3D:
	var s := Node3D.new()
	var col: Color = [Color(0.95, 0.45, 0.25), Color(0.9, 0.3, 0.4), Color(0.98, 0.7, 0.3)][rng.randi() % 3]
	var m := _m(col, 0.8)
	s.add_child(_mesh(_sphere(0.04), m, Vector3(0, 0.01, 0), Vector3(1, 0.35, 1)))
	for k in 5:
		var arm := Node3D.new()
		arm.rotation.y = TAU * k / 5.0
		arm.add_child(_mesh(_cone(0.03, 0.12), m, Vector3(0, 0.01, 0.06), Vector3(1, 1, 0.35), Vector3(90, 0, 0)))
		s.add_child(arm)
	s.scale = Vector3.ONE * rng.randf_range(0.9, 1.5)
	return s

## The top of a palm's crown in metres (where a parrot sits).
func _palm_top(id: String) -> Vector3:
	var p: Vector3 = world.to3(D.PALMS[id].pos)
	# var h := 6.6 if id != "F" else 3.6
	# return Vector3(p.x, p.y + h, p.z + 0.4)
	var spec: Array = world.M.PALMS[id]      # the palms lean since 2026-12-30: the crown is not over the foot
	var top: Vector3 = world.flora.palm_heart(int(str(spec[0]).trim_prefix("#palm")), float(spec[1]))
	return p + top.rotated(Vector3.UP, deg_to_rad(float(spec[2]))) + Vector3(0, 0.25, 0)

func _animals_tick(dt: float) -> void:
	var calm := not (weather in ["storm", "rain"])
	var day := _day > 0.45
	# seagulls: slow circles over the shore in daylight, hiding from storms
	for g in _gulls:
		var node: Node3D = g[0]
		node.visible = day and weather != "storm"
		if not node.visible:
			continue
		var ph: float = g[3] + _t * (0.35 if weather != "wind" else 0.6) * (1.0 if int(g[6]) % 2 == 0 else -1.0)
		var r: float = g[4]
		var c: Vector3 = g[5]
		node.position = c + Vector3(sin(ph) * r, sin(_t * 0.7 + ph) * 0.8, cos(ph) * r * 0.5)
		node.rotation.y = ph + (PI / 2.0 if int(g[6]) % 2 == 0 else -PI / 2.0)
		node.rotation.z = 0.25 * (1.0 if int(g[6]) % 2 == 0 else -1.0)
		var flap := sin(_t * 7.0 + ph) * 0.5 if fmod(_t + ph, 5.0) < 2.0 else 0.08      # flap, then glide
		g[1].rotation.z = flap
		g[2].rotation.z = -flap
	if day and weather != "storm":
		_next_gull_call -= dt
		if _next_gull_call <= 0.0:
			_next_gull_call = randf_range(10.0, 24.0)
			_play("gull", -14.0, randf_range(0.9, 1.15))
	# the wild parrot: perches on a palm crown, now and then flies to another (gone once it has a cage)
	var caged: bool = world.engine.structures.has("birdcage")
	_parrot.visible = not caged and day
	if _parrot.visible:
		if _parrot_fly < 0.0:
			_parrot_next -= dt
			var wings: Array = _parrot.get_meta("wings")
			wings[0].rotation.z = 0.0
			wings[1].rotation.z = 0.0
			_parrot.rotation.x = sin(_t * 3.0) * 0.05
			if _parrot_next <= 0.0 and calm:
				var ids := []
				for id in D.PALMS:
					if float(world.engine.palms[id].felled) <= 0.0:
						ids.append(id)
				if not ids.is_empty():
					_parrot_from = _parrot.position
					_parrot_to = _palm_top(str(ids[randi() % ids.size()]))
					if randf() < 0.35 and world.castaway:      # sometimes it lands near her instead
						_parrot_to = world.castaway.spot3() + Vector3(randf_range(-1.5, 1.5), 0.05, randf_range(0.8, 1.6))
					_parrot_fly = 0.0
		else:
			var dist := _parrot_from.distance_to(_parrot_to)
			_parrot_fly = minf(_parrot_fly + dt * 5.0 / maxf(dist, 1.0), 1.0)
			var p := _parrot_from.lerp(_parrot_to, _parrot_fly)
			p.y += sin(_parrot_fly * PI) * minf(dist * 0.25, 4.0)
			var d := _parrot_to - _parrot_from
			_parrot.rotation.y = atan2(d.x, d.z)
			_parrot.position = p
			var wings: Array = _parrot.get_meta("wings")
			wings[0].rotation.z = sin(_t * 26.0) * 0.9
			wings[1].rotation.z = -sin(_t * 26.0) * 0.9
			if _parrot_fly >= 1.0:
				_parrot_fly = -1.0
				_parrot_next = randf_range(12.0, 30.0)
		_next_parrot_call -= dt
		if _next_parrot_call <= 0.0:
			_next_parrot_call = randf_range(14.0, 35.0)
			_play("squawk", -12.0, randf_range(0.95, 1.2))
	# the pet in its cage: hops on its perch and bobs its head
	var cage = world._props.get("birdcage")
	_pet.visible = caged and cage != null
	if _pet.visible:
		var base: Vector3 = (cage as Node3D).global_position + Vector3(0, 0.55, 0)
		_pet.position = base + Vector3(0, absf(sin(_t * 2.2)) * 0.04 if fmod(_t, 6.0) < 1.5 else 0.0, 0)
		_pet.rotation.y = sin(_t * 0.5) * 1.2
		var pw: Array = _pet.get_meta("wings")
		var f := sin(_t * 20.0) * 0.6 if fmod(_t, 9.0) < 0.6 else 0.0
		pw[0].rotation.z = f
		pw[1].rotation.z = -f
		_next_parrot_call -= dt
		if _next_parrot_call <= 0.0:
			_next_parrot_call = randf_range(18.0, 40.0)
			_play("squawk", -14.0, 1.25)
	# the Seagull Express gull: sits on its post, looks about, stretches its wings now and then; off on a
	# delivery in storms
	var post = world._props.get("seagull_post")
	var pg: Node3D = _post_gull[0]
	pg.visible = post != null and weather != "storm"
	if pg.visible:
		pg.position = (post as Node3D).global_position + Vector3(0, 2.32, 0)
		pg.rotation = Vector3(0, sin(_t * 0.4) * 1.4, 0)
		var st := sin(_t * 9.0) * 0.7 if fmod(_t, 11.0) < 0.8 else 0.9      # wings folded down, a stretch
		_post_gull[1].rotation.z = st
		_post_gull[2].rotation.z = -st
	# lizards: dash, stop, bob their heads; in the warm sun only
	var sunny := day and weather in ["clear", "cloudy", "heatwave", "wind"]
	for lz in _lizards:
		var node: Node3D = lz[0]
		node.visible = sunny
		if not sunny:
			continue
		var at := Vector2(node.position.x, node.position.z) * U
		if _t < float(lz[2]):
			node.position.y = world.to3(at).y + (absf(sin(_t * 9.0)) * 0.02 if fmod(_t, 3.0) < 0.6 else 0.0)      # push-ups
			continue
		var target: Vector2 = lz[1]
		var to := target - at
		if to.length() < 6.0:
			lz[2] = _t + randf_range(2.0, 7.0)
			var nxt := at + Vector2(randf_range(-180, 180), randf_range(-120, 120))
			lz[1] = nxt if world.walkable(nxt) else at
			continue
		var step := to.normalized() * minf(to.length(), 260.0 * dt)
		var np := at + step
		node.position = world.to3(np)
		node.rotation.y = atan2(step.x, step.y)
		if world.castaway and world.castaway.position.distance_to(np) < 90.0:      # scared off by her feet
			var away: Vector2 = (np - world.castaway.position).normalized() * 200.0
			if world.walkable(np + away):
				lz[1] = np + away
	# a fish leaps in the shallows now and then
	if _leap_t < 0.0:
		_next_leap -= dt
		if _next_leap <= 0.0 and weather != "storm" and world.castaway:
			_next_leap = randf_range(6.0, 14.0)
			# out to sea (south, towards the camera's usual side) from the beach near her
			var x: float = world.castaway.position.x / U + randf_range(-9.0, 9.0)
			var z := 0.0
			for k in 60:
				if world.n_of(Vector2(x, z) * U) > 1.0:
					break
				z += 0.5
			z += randf_range(3.0, 9.0)
			var spot := Vector3(x, 0, z)
			var sp := Vector2(spot.x, spot.z) * U
			if world.n_of(sp) > 1.12:      # only out in the water
				_leap_from = Vector3(spot.x, world.water.position.y if world.water else 0.0, spot.z)
				_leap_t = 0.0
				_leaper.rotation.y = randf() * TAU
	else:
		_leap_t += dt / 0.9
		var k := _leap_t
		_leaper.visible = k < 1.0
		_leaper.position = _leap_from + Vector3(0, sin(clampf(k, 0.0, 1.0) * PI) * 0.9 - 0.1, 0) + _leaper.basis.z * (k - 0.5) * 1.4
		_leaper.rotation.x = lerpf(-0.9, 0.9, clampf(k, 0.0, 1.0))
		if k >= 1.0:
			_leap_t = -1.0
			if world.has_method("burst"):
				world.burst(Vector2(_leap_from.x, _leap_from.z) * U, "dust")
	# butterflies by day (not in wind or rain), fireflies at night
	for bf in _butterflies:
		var node: Node3D = bf[0]
		node.visible = day and weather in ["clear", "cloudy", "heatwave"]
		if not node.visible:
			continue
		var ph: float = bf[4]
		var home: Vector3 = bf[3]
		node.position = home + Vector3(sin(_t * 0.5 + ph) * 1.6, 0.3 + sin(_t * 1.7 + ph) * 0.25, cos(_t * 0.37 + ph) * 1.1)
		node.rotation.y = _t * 0.5 + ph
		var fl := sin(_t * 18.0 + ph) * 1.1
		bf[1].rotation.z = fl
		bf[2].rotation.z = -fl
	_fireflies.emitting = _day < 0.25 and not (weather in ["rain", "storm", "wind"])

# ================================================================ every frame

func tick(dt: float) -> void:
	_t += dt
	_weather_tick(dt)
	_animals_tick(dt)
	wildlife.tick(dt, _day, weather)

## In the cave (`on`) the weather and the animals are out of sight and earshot; World stops calling `tick` meanwhile.
func rest(on: bool) -> void:
	if not on:
		return
	for p in [_dust, _leaves, _splash]:
		p.emitting = false
	_bolt.visible = false
	_rainbow.visible = false
	_flash = 0.0
	_wind_player.volume_db = -60.0
	_wind_player.stop()

## How bright the lightning flash is now (World adds it to the light).
func flash() -> float:
	return _flash

# ================================================================ sounds made in code

## Through the shared Sfx autoload, so the player's sound settings apply (silent on an app without it).
func _play(id: String, db: float, pitch := 1.0) -> void:
	var sfx = get_node_or_null("/root/Sfx")
	if sfx and sfx.has_method("play_stream"):
		sfx.play_stream(_sound(id), db, pitch, "game")

static func _sound(id: String) -> AudioStreamWAV:
	if _snd.has(id):
		return _snd[id]
	var rate := 22050
	var data := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match id:
		"thunder":      # a crack, then a long low rumble (brown noise, slowly fading)
			var n := int(rate * 3.2)
			var b := 0.0
			for i in n:
				var t := float(i) / rate
				b = clampf(b + rng.randf_range(-1.0, 1.0) * 0.06, -1.0, 1.0)
				var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.6
				var rumble := b * (1.0 - exp(-t * 6.0)) * exp(-t * 0.9) * (0.75 + 0.25 * sin(t * 7.0))
				data.append(clampf(crack + rumble * 1.4, -1.0, 1.0))
		"wind":      # 4 s of soft filtered noise that gusts; loops
			var n := rate * 4
			var lp := 0.0
			for i in n:
				var t := float(i) / rate
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.04)
				var gust := 0.55 + 0.45 * sin(TAU * t / 4.0) * sin(TAU * t / 2.0 + 1.0)
				data.append(lp * 2.2 * gust)
		"gull":      # two falling squeals: kee-ow
			var n := int(rate * 0.9)
			for i in n:
				var t := float(i) / rate
				var part := fmod(t, 0.45)
				var f := lerpf(2100.0, 1300.0, part / 0.45)
				var env := sin(clampf(part / 0.45, 0.0, 1.0) * PI) * 0.35
				data.append((sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t) + rng.randf_range(-0.15, 0.15)) * env)
		"squawk":      # a harsh parrot squawk: buzzy and rising
			var n := int(rate * 0.35)
			for i in n:
				var t := float(i) / rate
				var f := lerpf(900.0, 1500.0, t / 0.35)
				var saw := fmod(f * t, 1.0) * 2.0 - 1.0
				var env := sin(clampf(t / 0.35, 0.0, 1.0) * PI) * 0.3
				data.append((saw * 0.7 + rng.randf_range(-0.3, 0.3)) * env)
		"hoot":      # an owl: hoo, hoo-hoo
			for i in int(rate * 1.5):
				var t := float(i) / rate
				var v := 0.0
				for beat in [[0.0, 0.35], [0.62, 0.22], [0.92, 0.45]]:
					var k: float = (t - beat[0]) / beat[1]
					if k > 0.0 and k < 1.0:
						v = sin(TAU * lerpf(390.0, 350.0, k) * t) * sin(k * PI) * 0.4
				data.append(v)
		"squeak":      # a rubber duck
			for i in int(rate * 0.28):
				var t := float(i) / rate
				var f := 900.0 + 700.0 * sin(t / 0.28 * PI)
				data.append((fmod(f * t, 1.0) * 2.0 - 1.0) * 0.22 * sin(t / 0.28 * PI))
		_:
			for i in rate / 10:
				data.append(0.0)
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if id == "wind":
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size()
	_snd[id] = w
	return w

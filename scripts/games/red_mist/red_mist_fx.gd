extends Node3D

## Red Mist: light and air that move. Lamps of a moment that light the ground (explosions, fires, shots), shock rings and
## scorched ground, bullets coming in, mist that drifts through the valley, cones under the lamps at night, a sweeping
## searchlight, birds. One of these per place, a child of red_mist_world.gd, which calls tick() every frame.

const Look = preload("res://scripts/games/red_mist/red_mist_look.gd")
const E = preload("res://scripts/games/red_mist/red_mist_engine.gd")
const F := 3333.333
const LAMPS := 6                     # as many as LAND in red_mist_look.gd reads

var view
var lamps: Array = []                # [where, colour, power, reach, seconds, age]
var glare := 0.0                     # how dazzled the night scope is, 0..1
var on_hide := 0.0                   # how squarely the searchlight stands on you, 0..1
var search_eye := Vector3.ZERO
var _rings: Array = []               # [node, age, life, size]
var _shots: Array = []               # [node, from, to, age, life]
var _scorched: Array = []
var _birds: MultiMesh = null
var _flock: Array = []               # [middle, radius, pace, phase, up]
var _scared := 0.0
var _cone: MeshInstance3D = null
var _warm: Array = []
var _warm_n := 0
var _quiet := false                  # nothing lit last frame: no need to tell the ground again

func set_up(v) -> void:
	view = v
	_make_mist()
	_make_cones()
	_make_birds()
	_make_beam()
	_warm_up()

## One tiny piece of everything that otherwise first shows in the middle of a fight: a shader is built when it is first
## drawn, and that stops the picture (four frames a second at the first explosion on a small PC).
func _warm_up() -> void:
	var at := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.02), Vector3(0, 14.0, -30.0))
	var q := QuadMesh.new()
	for mat in [view._shader(Look.RING, {"tone": Color.BLACK}), view._shader(Look.SCORCH, {"noise_tex": view.M.art("ground")}), view._charred()]:
		_warm.append(_put(q, mat, at))
	_warm.append(_put(BoxMesh.new(), view._shader(Look.TRACER, {"tone": Color.BLACK}), at))
	view.bit(at.origin, Vector3.ZERO, 0.01, 0.0, Color(0.5, 0.5, 0.5, 0.05), 0.5)

func lamp(p: Vector3, c: Color, power: float, reach: float, life: float) -> void:
	lamps.append([p, c, power, reach, life, 0.0])
	if lamps.size() > 12:
		lamps.pop_front()

func _put(mesh: Mesh, mat: Material, where := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = where
	add_child(mi)
	return mi

## A sheet lying on the ground at p, turned with the slope.
func _sheet(p: Vector3, size: float, mat: Material, over: float) -> MeshInstance3D:
	var d := maxf(-p.z, 30.0)
	var x := 1200.0 + p.x * F / d
	var up: Vector3 = view.engine.land.normal(x, d)
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2(size, size)
	var side := up.cross(Vector3.BACK).normalized()
	var b := Basis(side, up, side.cross(up)) if side.length() > 0.5 else Basis.IDENTITY
	return _put(q, mat, Transform3D(b, Vector3(p.x, view.engine.land.height(x, d) + over + d * 0.0003, p.z)))

## Something blew up at p: the ring of dust running out from it, the burnt ground, the light.
func boom(p: Vector3) -> void:
	var night: bool = view._dark > 0.0
	lamp(p + Vector3(0, 3.0, 1.0), Color(1.0, 0.56, 0.22), 9.0 if not night else 6.0, 75.0, 1.1)
	lamp(p + Vector3(0, 1.5, 0.5), Color(1.0, 0.36, 0.08), 3.0 if not night else 2.0, 28.0, 7.0)
	glare = 1.0
	var tone: Color = Color(1.0, 0.86, 0.66) if not view.neon() else Color("ff6a2a")
	var ring := _sheet(p, 2.0, view._shader(Look.RING, {"tone": tone}), 0.25)
	_rings.append([ring, 0.0, 0.7, 24.0, ring.basis])
	if not view.neon():
		_scorched.append(_sheet(p, 9.0, view._shader(Look.SCORCH, {"noise_tex": view.M.art("ground")}), 0.07))
		if _scorched.size() > 8:
			_scorched.pop_front().queue_free()

## A bullet on its way to the hide.
func incoming(from: Vector3, hit: bool) -> void:
	var to := Vector3(randf_range(-0.5, 0.5), 14.6, -27.0) if hit else Vector3(randf_range(1.2, 5.0) * (1.0 if randf() < 0.5 else -1.0), randf_range(12.0, 17.5), -27.0)
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	var mi := _put(box, view._shader(Look.TRACER, {"tone": Color("ffd070") if not view.neon() else Color("ff2bd6")}))
	_shots.append([mi, from, to, 0.0, 0.16 + from.distance_to(to) / 2200.0])
	lamp(from + Vector3(0, 0, 0.6), Color(1.0, 0.75, 0.4), 2.2, 14.0, 0.12)
	_place_shot(_shots[-1])

func _place_shot(s: Array) -> void:
	var k := clampf(float(s[3]) / float(s[4]), 0.0, 1.0)
	var a: Vector3 = (s[1] as Vector3).lerp(s[2], k * k * 0.35 + k * 0.65)
	var way: Vector3 = ((s[2] as Vector3) - (s[1] as Vector3)).normalized()
	var ln := 26.0 * minf(k * 6.0, 1.0) + 0.5
	var thick := maxf(0.035, -a.z * 0.00042)
	(s[0] as MeshInstance3D).transform = Transform3D(Basis.looking_at(way, Vector3.UP).scaled_local(Vector3(thick, thick, ln)), a - way * ln * 0.5)

## Your own shot: it lights what lies before the hide, and every bird is up.
func shot(loud: float) -> void:
	lamp(Vector3(0.6, 13.0, -16.0), Color(1.0, 0.72, 0.38), 5.0 * loud, 130.0, 0.13)
	_scared = maxf(_scared, loud)

func scare() -> void:
	_scared = 1.0

# ---------- what is there from the start ----------

func _make_mist() -> void:
	var e = view.engine
	if view.neon():
		return
	var much: float = {"fog": 0.42, "rain": 0.20, "storm": 0.22, "dust": 0.34, "snow": 0.24}.get(e.wx, 0.0)
	if e.wx == "clear":
		much = {"dawn": 0.30, "dusk": 0.14, "night": 0.16, "day": 0.0}[e.tod]
	if much <= 0.0:
		return
	var c: Color = view.env.fog_light_color
	var rows := [270.0, 520.0, 900.0] if view.quality > 0 else [330.0, 760.0]
	for i in rows.size():
		var d: float = rows[i]
		var low := 9999.0
		for k in 5:
			low = minf(low, e.land.height(300.0 + k * 450.0, d))
		var tall := 16.0 + d * 0.030
		var q := QuadMesh.new()
		q.size = Vector2(3600.0 * d / F, tall)
		_put(q, view._shader(Look.MIST, {"noise_tex": view.M.art("ground"), "tone": c.lightened(0.10), "much": much, "wide": 3600.0 * d / F, "pace": 0.6 + absf(e.wind_base) * 0.5, "seed": i * 0.37, "way": signf(e.wind_base)}),
			Transform3D(Basis.IDENTITY, Vector3(0, low + tall * 0.34, -d)))

## The light under a floodlight, seen in the air. We only ever look from the hide, so a flat fan facing it will do.
func _make_cones() -> void:
	if view._dark <= 0.0 or view.neon():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for q in view.glows:
		if q[3] != "spot":
			continue
		var p: Vector3 = q[0]
		var d := -p.z
		if d < 60.0 or d > 1000.0:
			continue
		var gy: float = view.engine.land.height(1200.0 + p.x * F / d, d)
		var up := p.y - gy
		if up < 3.0 or up > 24.0:
			continue
		var r0 := 0.18
		var r1 := up * 0.62
		for a in 9:
			for b in 2:
				var u := a / 8.0
				st.set_uv(Vector2(u, float(b)))
				st.set_color(q[1])
				st.add_vertex(Vector3(p.x + (u - 0.5) * 2.0 * lerpf(r0, r1, b), lerpf(p.y, gy, b), p.z + 0.4))
		for a in 8:
			var z := n + a * 2
			for t in [z, z + 1, z + 2, z + 2, z + 1, z + 3]:
				st.add_index(t)
		n += 18
	if n > 0:
		_put(st.commit(), view._shader(Look.CONE, {"power": {"rain": 0.30, "storm": 0.30, "fog": 0.40, "snow": 0.28, "dust": 0.34}.get(view.engine.wx, 0.15)}))

func _make_birds() -> void:
	var e = view.engine
	if view.neon() or e.tod == "night" or e.wx in ["storm", "snow"]:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0.18), Vector3(0, 0, -0.22), Vector3(-0.5, 0, 0.0), Vector3(-1.0, 0, -0.12), Vector3(0.5, 0, 0.0), Vector3(1.0, 0, -0.12)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3, 0, 4, 1, 4, 5, 1])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_birds = MultiMesh.new()
	_birds.transform_format = MultiMesh.TRANSFORM_3D
	_birds.use_custom_data = true
	_birds.mesh = mesh
	var r := RandomNumberGenerator.new()
	r.seed = hash(e.loc)
	var gulls: bool = e.loc == "harbour"
	var high: float = {"desert": 60.0, "canyon": 70.0, "alpine": 46.0}.get(e.loc, 34.0)
	for f in 3:
		var d := r.randf_range(240.0, 620.0)
		var mid := Vector3((r.randf_range(350.0, 2050.0) - 1200.0) * d / F, high * r.randf_range(0.7, 1.2), -d)
		for k in 6:
			_flock.append([mid, r.randf_range(9.0, 30.0), r.randf_range(0.22, 0.42), r.randf() * TAU, r.randf_range(-4.0, 4.0)])
	_birds.instance_count = _flock.size()
	for i in _flock.size():
		_birds.set_instance_custom_data(i, Color(r.randf(), r.randf_range(0.7, 1.2), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _birds
	mi.custom_aabb = AABB(Vector3(-1500, -50, -2500), Vector3(3000, 600, 2500))
	mi.material_override = view._shader(Look.BIRD, {"tone": Color("e8ecf0") if gulls else Color("22201f"), "air": view.env.fog_light_color})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _make_beam() -> void:
	for pr in view.engine.props:
		if pr.kind != "search" or not pr.alive:
			continue
		var c := CylinderMesh.new()
		c.top_radius = 0.35
		c.bottom_radius = 5.2
		c.height = 150.0
		c.radial_segments = 24
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		_cone = _put(c, view._shader(Look.BEAM, {"tone": Color("dce8ff") if not view.neon() else Color("29e6ff")}))
		return

# ---------- every frame ----------

func tick(dt: float, flash: float) -> void:
	var clock: float = view.clock
	if not _warm.is_empty():
		_warm_n += 1
		if _warm_n > 5:
			for mi in _warm:
				mi.queue_free()
			_warm.clear()
	glare = maxf(move_toward(glare, 0.0, dt * 0.9), flash * 0.8)
	for q in lamps.duplicate():
		q[5] += dt
		if q[5] >= q[4]:
			lamps.erase(q)
	_step_search(clock)
	_light_ground(clock, flash)
	for q in _rings.duplicate():
		q[1] += dt
		var k := clampf(float(q[1]) / float(q[2]), 0.0, 1.0)
		if k >= 1.0:
			q[0].queue_free()
			_rings.erase(q)
			continue
		q[0].basis = (q[4] as Basis) * Basis.from_scale(Vector3.ONE * lerpf(0.5, float(q[3]) * 0.5, 1.0 - pow(1.0 - k, 3.0)))
		q[0].material_override.set_shader_parameter("age", k)
	for s in _shots.duplicate():
		s[3] += dt
		if s[3] >= s[4]:
			s[0].queue_free()
			_shots.erase(s)
		else:
			_place_shot(s)
	if _birds != null:
		_scared = move_toward(_scared, 0.0, dt * 0.05)
		for i in _flock.size():
			var b: Array = _flock[i]
			b[3] += dt * float(b[2]) * (1.0 + 2.2 * _scared)
			var wide := float(b[1]) * (1.0 + 2.6 * smoothstep(0.0, 1.0, _scared))
			var a: float = b[3]
			var p: Vector3 = (b[0] as Vector3) + Vector3(cos(a) * wide, float(b[4]) + 2.0 * sin(a * 1.7) + 14.0 * _scared, sin(a) * wide)
			var ahead := Vector3(-sin(a), 0.1 * cos(a * 1.7), cos(a))
			_birds.set_instance_transform(i, Transform3D(Basis.looking_at(ahead, Vector3(-cos(a) * 0.35, 1, -sin(a) * 0.35)).scaled_local(Vector3.ONE * 1.1), p))

## The strongest lamps of this moment, told to the ground.
func _light_ground(clock: float, flash: float) -> void:
	if view.land_mat == null:
		return
	var all: Array = []
	for q in lamps:
		var k := 1.0 - float(q[5]) / float(q[4])
		all.append([q[0], q[1], float(q[2]) * k * k * (1.0 if float(q[4]) < 2.0 else 0.75 + 0.25 * sin(clock * 21.0) * sin(clock * 13.0)), q[3]])
	var dark: bool = view._dark > 0.0
	for f in view.fires:
		if f[2] == "fire":
			var s: float = f[1]
			all.append([f[0] + Vector3(0, 0.8 * s, 0.4), Color(1.0, 0.45, 0.13), (1.3 if dark else 0.7) * (0.8 + 0.2 * sin(clock * 17.0 + s * 9.0) * sin(clock * 11.0)), 9.0 + 9.0 * s])
	if all.is_empty() and flash <= 0.0:
		if _quiet:
			return
		_quiet = true
	else:
		_quiet = false
	if all.size() > LAMPS:
		all.sort_custom(func(a, b): return float(a[2]) * float(a[3]) > float(b[2]) * float(b[3]))
	var ps := PackedVector4Array()
	var cs := PackedVector3Array()
	for i in LAMPS:
		if i < all.size():
			var p: Vector3 = all[i][0]
			var c: Color = (all[i][1] as Color).srgb_to_linear() * float(all[i][2])
			ps.append(Vector4(p.x, p.y, p.z, all[i][3]))
			cs.append(Vector3(c.r, c.g, c.b))
		else:
			ps.append(Vector4(0, -999, 0, 0.1))
			cs.append(Vector3.ZERO)
	view.land_mat.set_shader_parameter("dyn_n", mini(all.size(), LAMPS))
	view.land_mat.set_shader_parameter("dyn_p", ps)
	view.land_mat.set_shader_parameter("dyn_c", cs)
	view.land_mat.set_shader_parameter("flash_c", Vector3(0.55, 0.65, 0.95) * flash * (1.6 if not dark else 0.8))

func _step_search(_clock: float) -> void:
	on_hide = 0.0
	if _cone == null:
		return
	var pr := {}
	for q in view.engine.props:
		if q.kind == "search":
			pr = q
	if pr.is_empty() or not pr.alive:
		_cone.queue_free()
		_cone = null
		view.land_mat.set_shader_parameter("beam_c", Vector3.ZERO)
		return
	var y: float = view.engine.y_of(pr, float(pr.x))
	var from: Vector3 = view.at(float(pr.x), y, float(pr.d))
	var s: Dictionary = view.engine.search_at(pr)
	var d := float(s.d)
	var down := Vector3((float(s.x) - 1200.0) * d / F, view.engine.land.height(float(s.x), d), -d)
	var to := down.lerp(view.EYE, float(s.hide))
	var dir := (to - from).normalized()
	on_hide = smoothstep(0.75, 1.0, float(s.hide))
	search_eye = from
	glare = maxf(glare, on_hide * 0.75)
	var ln := from.distance_to(to)
	var b := Basis(Quaternion(Vector3.DOWN, dir))
	_cone.transform = Transform3D(b.scaled_local(Vector3(ln / 150.0, ln / 150.0, ln / 150.0)), from + dir * ln * 0.5)
	_cone.material_override.set_shader_parameter("power", 0.34 * (1.0 - 0.85 * float(s.hide)))
	view.land_mat.set_shader_parameter("beam_p", from)
	view.land_mat.set_shader_parameter("beam_d", dir)
	view.land_mat.set_shader_parameter("beam_c", Vector3(0.95, 1.05, 1.25) * 0.9 * (1.0 - float(s.hide)))
	var head: Node3D = view.things.get(int(pr.id))
	if head != null and head.has_node("Head"):
		head.get_node("Head").global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), from)

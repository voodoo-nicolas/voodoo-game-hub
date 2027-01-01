extends Node

## Beached (id beached2): more animals (owner 2027-01-01: "Add in a variety of animals like birds and fish"). The first
## ones live in beached2_nature.gd (gulls, parrot, lizards, butterflies, starfish, a leaping fish), the grabbable crabs
## in beached2_crabs.gd and the dolphin in the World. Here:
##   in the shallows   seven kinds of reef fish in schools, a puffer pair, a stingray, a sea turtle that comes ashore
##   out at sea        a shark that circles, a whale that blows; at night glowing jellyfish
##   on the beach      sandpipers that run from every wave, hermit crabs (one in a tin can), flamingos
##   in the trees      a toucan, hummingbirds, at night an owl
## Cheap on purpose: a whole school is one draw call (MultiMesh, the fish baked by tools/bake_beached2_fish.gd), every
## other animal is one vertex-coloured mesh built here plus its moving parts, all with one shared material.
## Nothing here is saved and nothing gives items; tapping an animal tells a fact about it (`at_screen`, beached2_eggs.gd ANIMALS).

const D = preload("res://scripts/games/beached2/beached2_data.gd")
const U := 60.0
const REEF := "res://games/beached2/models/reef/"
## Schools: mesh, how many, length in metres, where along the beach (x), how far it swims each way, metres out, seconds
## for a lap there and back.
const SCHOOLS := [
	{"m": "clownfish", "n": 8, "size": 0.20, "x": 3.0, "w": 5.0, "out": 2.3, "lap": 46.0},
	{"m": "bluetang", "n": 12, "size": 0.27, "x": -3.0, "w": 11.0, "out": 3.1, "lap": 64.0},
	{"m": "yellowtang", "n": 12, "size": 0.25, "x": 11.0, "w": 9.0, "out": 2.7, "lap": 52.0},
	{"m": "moorishidol", "n": 5, "size": 0.32, "x": -13.0, "w": 6.0, "out": 2.9, "lap": 58.0},
	{"m": "parrotfish", "n": 4, "size": 0.42, "x": 6.0, "w": 13.0, "out": 3.8, "lap": 76.0},
	{"m": "butterflyfish", "n": 6, "size": 0.24, "x": 16.0, "w": 5.0, "out": 2.2, "lap": 40.0},
	{"m": "puffer", "n": 2, "size": 0.34, "x": -8.0, "w": 4.0, "out": 2.5, "lap": 70.0},
]
const FISH_SHADER := """
shader_type spatial;
// drawn after the water (render_priority) and a little see-through, or the sea's own colour swallows them
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_draw_always, shadows_disabled;
void vertex() {
	float tail = 0.5 - VERTEX.z;      // 0 at the nose, 1 at the tail
	VERTEX.x += sin(TIME * (7.0 + INSTANCE_CUSTOM.y * 3.0) + INSTANCE_CUSTOM.x * 6.28 - tail * 3.0) * 0.10 * tail * tail;
}
void fragment() {
	ALBEDO = COLOR.rgb * 1.5;
	EMISSION = COLOR.rgb * 0.3;
	ALPHA = 0.94;
	ROUGHNESS = 0.6;
}
"""

var world                     # beached2_world.gd
var nature                    # beached2_nature.gd (its sounds)
var _t := 0.0
var _mat: StandardMaterial3D
var _wet: StandardMaterial3D
var _schools: Array = []      # {"mm": MultiMesh, "node", "def", "off": PackedVector3Array, "ph": PackedFloat32Array, "push": Vector3}
var _shore := PackedFloat32Array()      # z of the waterline for x = -28 .. 28, every half metre
var _pipers: Array = []       # {"n", "legs", "x", "to", "wait", "k", "pos"}
var _flamingos: Array = []    # {"n", "neck", "ph"}
var _hermits: Array = []      # {"n", "legs", "p", "to", "wait", "hide"}
var _hummers: Array = []      # {"n", "wl", "wr", "at", "to", "wait"}
var _pelicans: Array = []     # {"n", "wl", "wr", "ph"}
var _toucan: Dictionary = {}
var _owl: Dictionary = {}
var _turtle: Dictionary = {}
var _ray_fish: Dictionary = {}
var _shark: Node3D
var _whale: Dictionary = {}
var _jelly: MultiMeshInstance3D
var _next_hoot := 8.0
var gary: Node3D              # a rock with eyes (beached2_eggs.gd)
var gary_blink := 0.0
var _gary_lids: Node3D
var duck: Node3D              # the rubber duck, drifting past every few minutes
var _duck_x := -40.0

func setup(w, n) -> void:
	world = w
	nature = n
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.8
	_wet = _mat.duplicate()      # for what swims under the surface: see FISH_SHADER
	_wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wet.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_wet.albedo_color = Color(1, 1, 1, 0.85)
	_wet.render_priority = 3
	for i in 113:
		_shore.append(_find_shore(-28.0 + i * 0.5))
	_build_fish()
	_build_sea()
	_build_beach()
	_build_trees()
	_build_odd()

# ================================================================ places

func _find_shore(x: float) -> float:
	var lo := 0.0
	var hi := 20.0
	for i in 16:
		var mid := (lo + hi) / 2.0
		if world.n_of(Vector2(x, mid) * U) < 1.0:
			lo = mid
		else:
			hi = mid
	return lo

## The waterline's z at `x` (metres) on the camp's side of the island.
func shore_z(x: float) -> float:
	var f := clampf((x + 28.0) * 2.0, 0.0, _shore.size() - 1.001)
	var i := int(f)
	return lerpf(_shore[i], _shore[i + 1], f - i)

func _ground(x: float, z: float) -> float:
	return world.ground_h(Vector2(x, z) * U)

func _sea_y() -> float:
	return world.water.position.y if world.water else 0.0

func _her() -> Vector3:
	return world.castaway.spot3() if world.castaway else Vector3(0, 0, -99)

# ================================================================ shapes

## Merges primitive shapes into one mesh, each with its own colour: [mesh, colour, position, scale, rotation in degrees].
static func blend(parts: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:
		var a: Array = (p[0] as PrimitiveMesh).get_mesh_arrays()
		var rot: Vector3 = p[4] if p.size() > 4 else Vector3.ZERO
		var b := Basis.from_euler(rot * PI / 180.0) * Basis.from_scale(p[3] if p.size() > 3 else Vector3.ONE)
		var xf := Transform3D(b, p[2] if p.size() > 2 else Vector3.ZERO)
		var nb := b.inverse().transposed()
		var base := v.size()
		var col: Color = (p[1] as Color).srgb_to_linear()
		for q in a[Mesh.ARRAY_VERTEX]:
			v.append(xf * q)
			c.append(col)
		for q in a[Mesh.ARRAY_NORMAL]:
			nn.append((nb * q).normalized())
		for q in a[Mesh.ARRAY_INDEX]:
			idx.append(base + q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _ball(r := 1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 7
	return s

static func _cone(r: float, h: float, top := 0.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 7
	c.rings = 1
	return c

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

func _part(parent: Node3D, parts: Array, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = blend(parts)
	mi.material_override = _mat
	mi.position = at
	parent.add_child(mi)
	return mi

func _animal() -> Node3D:
	var n := Node3D.new()
	n.set_meta("wild", true)
	world.root.add_child(n)
	return n

const WHITE := Color(0.96, 0.96, 0.94)
const DARK := Color(0.07, 0.06, 0.07)

# ================================================================ fish

func _build_fish() -> void:
	var sh := Shader.new()
	sh.code = FISH_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for d in SCHOOLS:
		var path: String = REEF + str(d.m) + ".res"
		if not ResourceLoader.exists(path):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = load(path)
		mm.instance_count = int(d.n)
		var off := PackedVector3Array()
		var ph := PackedFloat32Array()
		for i in int(d.n):
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
			off.append(Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.07, 0.07), rng.randf_range(-0.6, 0.6)) * (0.55 + 0.05 * int(d.n)))
			ph.append(rng.randf() * TAU)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-32, -4, -2), Vector3(64, 6, 26))
		node.set_meta("wild", true)
		world.root.add_child(node)
		_schools.append({"mm": mm, "node": node, "def": d, "off": off, "ph": ph, "push": Vector3.ZERO, "at": Vector3.ZERO})

func _fish_tick(dt: float, day: bool) -> void:
	var her := _her()
	var sea := _sea_y()
	for s in _schools:
		var d: Dictionary = s.def
		var a := _t * TAU / float(d.lap) + float(d.x)
		var x := float(d.x) + sin(a) * float(d.w)
		var dir := signf(cos(a))
		var at := Vector3(x, 0.0, shore_z(x) + float(d.out) + 0.5 * sin(a * 2.3))
		# she wades in: they are off
		var gap := Vector2(at.x - her.x, at.z - her.z)
		var flee := Vector3(signf(gap.x + 0.01) * 1.8, 0, 1.6) if gap.length() < 2.6 else Vector3.ZERO
		s.push = (s.push as Vector3).lerp(flee, minf(1.0, dt * 2.5))
		at += s.push
		s.at = Vector3(at.x, sea - 0.2, at.z)
		var mm: MultiMesh = s.mm
		var size := float(d.size)
		mm.visible_instance_count = int(d.n) if world.quality < 2 else maxi(2, int(d.n) / 2)
		for i in int(d.n):
			var ph: float = s.ph[i]
			var o: Vector3 = s.off[i]
			var fx := at.x + o.x * (1.0 + 0.2 * sin(_t * 0.7 + ph)) * 1.4
			var fz := at.z + o.z + 0.15 * sin(_t * 0.9 + ph)
			var bed := _ground(fx, fz)
			var y := maxf(sea - 0.17 - size * 0.35 + o.y + 0.03 * sin(_t * 1.3 + ph), bed + size * 0.4)
			# the nose goes where the fish goes: along the beach, a little in and out, round at the ends
			var turn := atan2(cos(a), 0.35 * cos(_t * 0.9 + ph) + 0.12 * dir)
			var b := Basis(Vector3.UP, turn).scaled(Vector3.ONE * size * (0.88 + 0.24 * fposmod(ph, 1.0)))
			mm.set_instance_transform(i, Transform3D(b, Vector3(fx, y, fz)))
		s.node.visible = day or str(d.m) != "butterflyfish"      # that one sleeps at night

# ================================================================ the sea

func _build_sea() -> void:
	# the turtle: shell, belly, head, four flippers that row
	var shell := Color(0.36, 0.42, 0.20)
	var skin := Color(0.50, 0.58, 0.34)
	var t := _animal()
	_part(t, [[_ball(), shell, Vector3(0, 0.06, 0), Vector3(0.24, 0.13, 0.30)], [_ball(), Color(0.72, 0.66, 0.42), Vector3(0, 0.02, 0), Vector3(0.22, 0.07, 0.28)],
		[_ball(), shell.darkened(0.35), Vector3(0, 0.155, 0.02), Vector3(0.10, 0.04, 0.12)], [_ball(), shell.darkened(0.25), Vector3(0.12, 0.11, -0.10), Vector3(0.07, 0.05, 0.08)],
		[_ball(), shell.darkened(0.25), Vector3(-0.12, 0.11, -0.10), Vector3(0.07, 0.05, 0.08)], [_ball(), shell.darkened(0.25), Vector3(0.12, 0.12, 0.12), Vector3(0.07, 0.05, 0.08)],
		[_ball(), shell.darkened(0.25), Vector3(-0.12, 0.12, 0.12), Vector3(0.07, 0.05, 0.08)],
		[_ball(), skin, Vector3(0, 0.07, 0.36), Vector3(0.075, 0.07, 0.10)], [_ball(), DARK, Vector3(0.055, 0.095, 0.40), Vector3.ONE * 0.016], [_ball(), DARK, Vector3(-0.055, 0.095, 0.40), Vector3.ONE * 0.016]])
	var fl := []
	for f in [[1.0, 0.16, 0.24, 1.0], [-1.0, 0.16, 0.24, 1.0], [1.0, 0.14, -0.20, 0.6], [-1.0, 0.14, -0.20, 0.6]]:
		var mi := _part(t, [[_ball(), skin, Vector3(f[0] * 0.15 * f[3], 0, -0.04), Vector3(0.17 * f[3], 0.018, 0.065), Vector3(0, f[0] * 25.0, 0)]], Vector3(f[0] * f[1], 0.03, f[2]))
		fl.append([mi, f[0], f[3]])
	_turtle = {"n": t, "fl": fl, "x": -14.0, "ashore": false}
	# the stingray: a flat body, two wings that ripple, a whip of a tail
	var rc := Color(0.45, 0.40, 0.34)
	var r := _animal()
	_part(r, [[_ball(), rc, Vector3.ZERO, Vector3(0.13, 0.05, 0.24)], [_cone(0.018, 0.55), rc.darkened(0.2), Vector3(0, 0.01, -0.47), Vector3.ONE, Vector3(-90, 0, 0)],
		[_ball(), DARK, Vector3(0.05, 0.05, 0.12), Vector3.ONE * 0.016], [_ball(), DARK, Vector3(-0.05, 0.05, 0.12), Vector3.ONE * 0.016]])
	var w := []
	for sd in [1.0, -1.0]:
		w.append(_part(r, [[_ball(), rc.lightened(0.06), Vector3(sd * 0.16, 0, 0), Vector3(0.20, 0.018, 0.19), Vector3(0, sd * 12.0, 0)],
			[_ball(), Color(0.80, 0.78, 0.6), Vector3(sd * 0.15, 0.017, 0.03), Vector3(0.03, 0.006, 0.03)], [_ball(), Color(0.80, 0.78, 0.6), Vector3(sd * 0.21, 0.014, -0.05), Vector3(0.022, 0.006, 0.022)]], Vector3(sd * 0.06, 0, 0)))
	_ray_fish = {"n": r, "w": w}
	for who in [t, r]:
		for mi in who.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = _wet
	# the shark: Quaternius', circling well out; only its fin shows
	_shark = _animal()
	if ResourceLoader.exists(REEF + "shark.res"):
		var sm := MeshInstance3D.new()
		sm.mesh = load(REEF + "shark.res")
		var both := _mat.duplicate()      # the fins are single sheets: seen from both sides
		both.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.material_override = both
		sm.scale = Vector3.ONE * 2.6
		_shark.add_child(sm)
	# the whale: a back, a spout and a tail, far out, now and then
	var wn := _animal()
	var blue := Color(0.20, 0.27, 0.36)
	_part(wn, [[_ball(), blue, Vector3.ZERO, Vector3(1.5, 1.2, 5.5)], [_ball(), blue.lightened(0.25), Vector3(0, -0.5, 1.0), Vector3(1.3, 0.9, 4.2)], [_cone(0.35, 0.7), blue, Vector3(0, 1.3, -1.8), Vector3(0.4, 1, 1.2)]])
	var tail := Node3D.new()
	wn.add_child(tail)
	tail.position = Vector3(0, -0.2, -5.2)
	_part(tail, [[_ball(), blue, Vector3(0, 0, -0.7), Vector3(0.35, 0.3, 1.2)], [_ball(), blue, Vector3(0.9, 0, -1.9), Vector3(1.1, 0.10, 0.45), Vector3(0, 25, 0)], [_ball(), blue, Vector3(-0.9, 0, -1.9), Vector3(1.1, 0.10, 0.45), Vector3(0, -25, 0)]])
	var spout := CPUParticles3D.new()
	spout.amount = 40
	spout.lifetime = 1.6
	spout.emitting = false
	spout.direction = Vector3.UP
	spout.spread = 9.0
	spout.initial_velocity_min = 5.0
	spout.initial_velocity_max = 7.5
	spout.gravity = Vector3(0, -6.0, 0)
	spout.scale_amount_min = 0.5
	spout.scale_amount_max = 1.4
	spout.mesh = _ball(0.16)
	var sp := StandardMaterial3D.new()
	sp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp.albedo_color = Color(0.95, 0.98, 1.0, 0.6)
	(spout.mesh as SphereMesh).material = sp
	spout.position = Vector3(0, 1.2, 3.0)
	wn.add_child(spout)
	wn.visible = false
	_whale = {"n": wn, "tail": tail, "spout": spout, "next": 22.0, "k": -1.0, "blown": false}
	# jellyfish: glowing bells, at night only
	var jm := MultiMesh.new()
	jm.transform_format = MultiMesh.TRANSFORM_3D
	jm.mesh = blend([[_ball(), Color(0.75, 0.55, 1.0), Vector3(0, 0.05, 0), Vector3(0.15, 0.10, 0.15)], [_ball(), Color(1.0, 0.85, 1.0), Vector3(0, 0.07, 0), Vector3(0.07, 0.05, 0.07)],
		[_cone(0.02, 0.26), Color(0.6, 0.5, 1.0), Vector3(0.06, -0.11, 0), Vector3.ONE, Vector3(180, 0, 0)], [_cone(0.02, 0.30), Color(0.6, 0.5, 1.0), Vector3(-0.05, -0.13, 0.04), Vector3.ONE, Vector3(180, 0, 0)],
		[_cone(0.02, 0.24), Color(0.6, 0.5, 1.0), Vector3(0, -0.10, -0.06), Vector3.ONE, Vector3(180, 0, 0)]])
	jm.instance_count = 9
	_jelly = MultiMeshInstance3D.new()
	_jelly.multimesh = jm
	var jmat := StandardMaterial3D.new()
	jmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jmat.vertex_color_use_as_albedo = true
	_jelly.material_override = jmat
	_jelly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jelly.custom_aabb = AABB(Vector3(-32, -4, -2), Vector3(64, 6, 30))
	world.root.add_child(_jelly)

func _sea_tick(dt: float, day: bool, rough: bool) -> void:
	var sea := _sea_y()
	# turtle: a slow swim along the beach, then up the sand for a rest, then home. 150 s round
	var k := fmod(_t, 150.0) / 150.0
	var out := 5.0
	if k > 0.45 and k <= 0.58:
		out = lerpf(5.0, -1.5, (k - 0.45) / 0.13)
	elif k > 0.58 and k <= 0.80:
		out = -1.5
	elif k > 0.80 and k <= 0.93:
		out = lerpf(-1.5, 5.0, (k - 0.80) / 0.13)
	var tx: float = -15.5 + 4.0 * sin(minf(k, 0.45) / 0.45 * PI)
	var tz := shore_z(tx) + out
	var n: Node3D = _turtle.n
	var gy := _ground(tx, tz)
	var was := n.position
	n.position = Vector3(tx, maxf(sea - 0.12 + 0.03 * sin(_t), gy + 0.03), tz)
	_turtle.ashore = gy > sea - 0.1
	var go := n.position - was
	if Vector2(go.x, go.z).length() > dt * 0.02:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(go.x, go.z), minf(1.0, dt * 2.0))
	var still := k > 0.58 and k <= 0.80
	for f in _turtle.fl:
		var row := sin(_t * (1.6 if not _turtle.ashore else 3.0) + (0.0 if f[2] > 0.8 else 1.4) + (PI if _turtle.ashore and f[1] > 0.0 else 0.0))
		f[0].rotation = Vector3(0, (0.0 if still else row * 0.5) * f[1], (0.0 if still else row * 0.35) * f[1] - (0.15 * f[1]))
	# stingray: near the bottom, off the shells' side
	var ra := _t * TAU / 70.0
	var rx := 12.0 + sin(ra) * 8.0
	var rz := shore_z(rx) + 2.6 + 0.8 * sin(ra * 3.0)
	var rn: Node3D = _ray_fish.n
	rn.position = Vector3(rx, maxf(_ground(rx, rz) + 0.07, sea - 0.55), rz)
	rn.rotation.y = lerp_angle(rn.rotation.y, PI / 2.0 if cos(ra) > 0.0 else -PI / 2.0, minf(1.0, dt * 1.5))
	_ray_fish.w[0].rotation.z = 0.35 * sin(_t * 3.0)
	_ray_fish.w[1].rotation.z = -0.35 * sin(_t * 3.0)
	# shark: a wide circle far out, the fin cutting the surface
	var sa := _t * TAU / 95.0
	var sx := sin(sa) * 24.0
	var sz := 22.0 + cos(sa) * 5.0
	_shark.position = Vector3(sx, sea - 0.40 + 0.08 * sin(_t * 0.8), sz)
	_shark.rotation.y = atan2(cos(sa) * 24.0, -sin(sa) * 5.0) + 0.08 * sin(_t * 3.2)
	_shark.visible = not rough
	# whale
	var wn: Node3D = _whale.n
	if float(_whale.k) < 0.0:
		_whale.next = float(_whale.next) - dt
		if float(_whale.next) <= 0.0 and not rough:
			_whale.k = 0.0
			_whale.blown = false
			wn.visible = true
			wn.position = Vector3(randf_range(-35.0, 25.0), -4.0, randf_range(58.0, 74.0))
			wn.rotation.y = PI / 2.0
	else:
		_whale.k = float(_whale.k) + dt / 13.0
		var wk := float(_whale.k)
		wn.position.x += dt * 1.3
		wn.position.y = sea - 3.2 + 3.3 * sin(clampf(wk / 0.75, 0.0, 1.0) * PI)
		wn.rotation.x = lerpf(-0.10, 0.30, clampf(wk / 0.8, 0.0, 1.0))
		_whale.tail.rotation.x = -1.5 * smoothstep(0.55, 0.85, wk)
		if wk > 0.30 and not _whale.blown:
			_whale.blown = true
			_whale.spout.emitting = true
		elif wk > 0.42:
			_whale.spout.emitting = false
		if wk >= 1.0:
			_whale.k = -1.0
			_whale.next = randf_range(50.0, 110.0)
			wn.visible = false
	# jellyfish
	_jelly.visible = not day and not rough
	if _jelly.visible:
		for i in _jelly.multimesh.instance_count:
			var jx := -20.0 + i * 4.9 + 1.6 * sin(_t * 0.07 + i * 2.0)
			var jz := shore_z(jx) + 2.4 + 1.9 * fposmod(i * 0.618, 1.0)
			var pulse := sin(_t * 1.9 + i * 1.7)
			var b := Basis.from_scale(Vector3(1.0 + 0.16 * pulse, 1.0 - 0.18 * pulse, 1.0 + 0.16 * pulse) * (0.8 + 0.5 * fposmod(i * 0.37, 1.0)))
			_jelly.multimesh.set_instance_transform(i, Transform3D(b, Vector3(jx, sea - 0.16 + 0.05 * pulse, jz)))

# ================================================================ the beach

func _build_beach() -> void:
	for i in 5:
		var n := _animal()
		var back := Color(0.58, 0.47, 0.36)
		_part(n, [[_ball(), back, Vector3(0, 0.15, 0), Vector3(0.05, 0.05, 0.09)], [_ball(), WHITE, Vector3(0, 0.135, 0.01), Vector3(0.046, 0.045, 0.08)],
			[_ball(), back, Vector3(0, 0.21, 0.07), Vector3.ONE * 0.034], [_cone(0.008, 0.09), DARK, Vector3(0, 0.205, 0.14), Vector3.ONE, Vector3(90, 0, 0)],
			[_ball(), DARK, Vector3(0.026, 0.222, 0.085), Vector3.ONE * 0.007], [_ball(), DARK, Vector3(-0.026, 0.222, 0.085), Vector3.ONE * 0.007],
			[_cone(0.03, 0.08), back.darkened(0.3), Vector3(0, 0.16, -0.11), Vector3(1, 1, 0.5), Vector3(-90, 0, 0)]])
		var legs := []
		for sd in [1.0, -1.0]:
			legs.append(_part(n, [[_box(0.007, 0.12, 0.007), Color(0.22, 0.2, 0.18), Vector3(0, -0.06, 0)], [_box(0.02, 0.004, 0.03), Color(0.22, 0.2, 0.18), Vector3(0, -0.118, 0.01)]], Vector3(sd * 0.02, 0.12, 0)))
		n.scale = Vector3.ONE * 1.25
		_pipers.append({"n": n, "legs": legs, "x": 2.0 + i * 0.8, "to": 4.0 + i * 0.8, "wait": 0.0, "k": randf()})
	# flamingos in the quiet shallows at the west end
	for i in 3:
		var a: float = [2.52, 2.62, 2.74][i]
		var p := Vector2.ZERO
		for k in 160:
			p = Vector2(cos(a) * k * 0.25, -7.0 + sin(a) * k * 0.25)
			if world.n_of(p * U) > 1.035:
				break
		var n := _animal()
		var pink: Color = [Color(1.0, 0.55, 0.62), Color(1.0, 0.64, 0.66), Color(0.98, 0.48, 0.55)][i]
		_part(n, [[_ball(), pink, Vector3(0, 0.86, -0.02), Vector3(0.13, 0.13, 0.21)], [_cone(0.09, 0.2), pink.darkened(0.12), Vector3(0, 0.84, -0.24), Vector3(1, 1, 0.6), Vector3(-105, 0, 0)],
			[_box(0.022, 0.78, 0.022), Color(0.95, 0.5, 0.5), Vector3(0.03, 0.39, 0)], [_box(0.02, 0.34, 0.02), Color(0.95, 0.5, 0.5), Vector3(-0.03, 0.62, 0.07), Vector3.ONE, Vector3(40, 0, 0)],
			[_box(0.02, 0.26, 0.02), Color(0.95, 0.5, 0.5), Vector3(-0.03, 0.50, 0.06), Vector3.ONE, Vector3(-60, 0, 0)]])
		var neck := Node3D.new()
		n.add_child(neck)
		neck.position = Vector3(0, 0.92, 0.15)
		_part(neck, [[_cone(0.045, 0.28, 0.034), pink, Vector3(0, 0.11, 0.07), Vector3.ONE, Vector3(32, 0, 0)], [_cone(0.034, 0.28, 0.03), pink, Vector3(0, 0.34, 0.09), Vector3.ONE, Vector3(-18, 0, 0)],
			[_ball(), pink, Vector3(0, 0.50, 0.07), Vector3(0.05, 0.055, 0.065)], [_cone(0.03, 0.13), WHITE, Vector3(0, 0.475, 0.15), Vector3.ONE, Vector3(115, 0, 0)],
			[_ball(), DARK, Vector3(0, 0.44, 0.19), Vector3(0.018, 0.022, 0.028)], [_ball(), DARK, Vector3(0.046, 0.515, 0.09), Vector3.ONE * 0.010], [_ball(), DARK, Vector3(-0.046, 0.515, 0.09), Vector3.ONE * 0.010]])
		n.position = Vector3(p.x, world.ground_h(p * U) + 0.02, p.y)
		n.rotation.y = [0.6, 2.2, -0.4][i]
		n.scale = Vector3.ONE * [1.0, 0.9, 1.08][i]
		_flamingos.append({"n": n, "neck": neck, "ph": i * 5.3})
	# hermit crabs: a shell on the move; the third one could not find a shell
	for i in 3:
		var n := _animal()
		if i == 2:
			_part(n, [[_cone(0.085, 0.19, 0.085), Color(0.75, 0.77, 0.80), Vector3(0, 0.10, -0.02), Vector3.ONE, Vector3(-72, 0, 0)], [_cone(0.087, 0.08, 0.087), Color(0.85, 0.25, 0.2), Vector3(0, 0.10, -0.02), Vector3.ONE, Vector3(-72, 0, 0)]])
		else:
			var sc: Color = [Color(0.93, 0.80, 0.62), Color(0.82, 0.62, 0.66)][i]
			_part(n, [[_ball(), sc, Vector3(0, 0.10, -0.02), Vector3(0.10, 0.10, 0.11)], [_ball(), sc.darkened(0.15), Vector3(0.05, 0.16, -0.06), Vector3(0.065, 0.065, 0.065)],
				[_ball(), sc, Vector3(0.085, 0.20, -0.08), Vector3(0.04, 0.04, 0.04)], [_cone(0.022, 0.06), sc.darkened(0.2), Vector3(0.115, 0.235, -0.09), Vector3.ONE, Vector3(0, 0, -40)]])
		var orange := Color(0.90, 0.42, 0.20)
		var legs := _part(n, [[_ball(), orange, Vector3(0, 0.05, 0.10), Vector3(0.05, 0.035, 0.05)], [_ball(), orange, Vector3(0.07, 0.035, 0.14), Vector3(0.035, 0.025, 0.045)], [_ball(), orange, Vector3(-0.06, 0.03, 0.13), Vector3(0.025, 0.02, 0.035)],
			[_box(0.10, 0.012, 0.012), orange, Vector3(0.08, 0.03, 0.06), Vector3.ONE, Vector3(0, 20, -20)], [_box(0.10, 0.012, 0.012), orange, Vector3(-0.08, 0.03, 0.06), Vector3.ONE, Vector3(0, -20, 20)],
			[_box(0.006, 0.05, 0.006), orange, Vector3(0.018, 0.09, 0.13)], [_box(0.006, 0.05, 0.006), orange, Vector3(-0.018, 0.09, 0.13)],
			[_ball(), DARK, Vector3(0.018, 0.12, 0.13), Vector3.ONE * 0.010], [_ball(), DARK, Vector3(-0.018, 0.12, 0.13), Vector3.ONE * 0.010]])
		var at := Vector2([-350.0, 560.0, 60.0][i], [380.0, 330.0, 420.0][i])
		n.scale = Vector3.ONE * 1.3
		n.position = world.to3(at)
		_hermits.append({"n": n, "legs": legs, "to": at, "wait": i * 2.0, "hide": 0.0})

func _beach_tick(dt: float, day: bool, rough: bool) -> void:
	var her := _her()
	# sandpipers: after the wave when it draws back, away from it when it comes
	var wave := sin(_t * 0.95)
	for i in _pipers.size():
		var b: Dictionary = _pipers[i]
		var n: Node3D = b.n
		n.visible = day and not rough
		if not n.visible:
			continue
		var gap := Vector2(float(b.x) - her.x, n.position.z - her.z)
		var fast := 1.1
		if gap.length() < 2.4:      # her: run
			b.to = clampf(float(b.x) + signf(gap.x + 0.01) * 5.0, -19.0, 21.0)
			b.wait = 0.0
			fast = 3.2
		b.wait = float(b.wait) - dt
		var walking := false
		if float(b.wait) <= 0.0:
			var dx := float(b.to) - float(b.x)
			if absf(dx) < 0.05:
				b.wait = randf_range(0.4, 2.0)
				b.to = clampf(float(b.x) + randf_range(-2.5, 2.5), -19.0, 21.0)
				if randf() < 0.5 and i > 0:      # the flock stays together
					b.to = clampf(float(_pipers[0].x) + randf_range(-1.6, 1.6), -19.0, 21.0)
			else:
				b.x = float(b.x) + signf(dx) * minf(absf(dx), fast * dt)
				walking = true
		var z := shore_z(float(b.x)) - 0.55 - 0.5 * (wave * 0.5 + 0.5) - 0.18 * sin(i * 2.4)
		var was := n.position
		n.position = Vector3(float(b.x), _ground(float(b.x), z), z)
		var go := n.position - was
		var moving := walking or absf(go.z) > dt * 0.12
		if moving and Vector2(go.x, go.z).length() > dt * 0.05:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(go.x, go.z), minf(1.0, dt * 9.0))
		var st := sin(_t * (16.0 + fast * 2.0) + i) * 0.7 if moving else 0.0
		b.legs[0].rotation.x = st
		b.legs[1].rotation.x = -st
		n.rotation.x = 0.0 if moving else maxf(0.0, sin(_t * 5.0 + i * 2.0)) * 0.5      # pecking
	# flamingos: one leg, and now and then the head goes down
	for f in _flamingos:
		(f.n as Node3D).visible = not rough
		var dip := smoothstep(0.55, 0.75, sin(_t * 0.33 + float(f.ph)))
		(f.neck as Node3D).rotation.x = dip * 2.35 + 0.05 * sin(_t * 0.9 + float(f.ph))
	# hermit crabs: walk, stop, and into the shell when she comes close
	for h in _hermits:
		var n: Node3D = h.n
		n.visible = not rough
		var at := Vector2(n.position.x, n.position.z)
		if at.distance_to(Vector2(her.x, her.z)) < 1.3:
			h.hide = 2.5
		h.hide = maxf(0.0, float(h.hide) - dt)
		h.legs.visible = float(h.hide) <= 0.0
		if float(h.hide) > 0.0:
			n.position.y = world.to3(at * U).y - 0.03
			continue
		h.wait = float(h.wait) - dt
		if float(h.wait) > 0.0:
			continue
		var to: Vector2 = h.to - at * U
		if to.length() < 4.0:
			h.wait = randf_range(1.0, 5.0)
			var nx: Vector2 = at * U + Vector2(randf_range(-150, 150), randf_range(-60, 60))
			if world.walkable(nx) and world.n_of(nx) > 0.7 and world.n_of(nx) < 0.97:
				h.to = nx
			continue
		var np := at * U + to.normalized() * minf(to.length(), 14.0 * dt)
		if not world.walkable(np):
			h.to = at * U
			continue
		n.position = world.to3(np) + Vector3(0, 0.006 * absf(sin(_t * 14.0)), 0)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.y), minf(1.0, dt * 4.0))

# ================================================================ the trees and the air

func _build_trees() -> void:
	# the toucan
	var n := _animal()
	_part(n, [[_ball(), DARK, Vector3(0, 0.14, 0), Vector3(0.085, 0.12, 0.10)], [_ball(), WHITE, Vector3(0, 0.20, 0.06), Vector3(0.062, 0.07, 0.05)], [_ball(), DARK, Vector3(0, 0.27, 0.02), Vector3(0.062, 0.06, 0.065)],
		[_ball(), Color(1.0, 0.62, 0.1), Vector3(0, 0.265, 0.16), Vector3(0.032, 0.045, 0.13)], [_ball(), DARK, Vector3(0, 0.25, 0.275), Vector3(0.018, 0.022, 0.022)], [_ball(), Color(0.3, 0.6, 1.0), Vector3(0.048, 0.285, 0.05), Vector3.ONE * 0.021],
		[_ball(), Color(0.3, 0.6, 1.0), Vector3(-0.048, 0.285, 0.05), Vector3.ONE * 0.021], [_ball(), DARK, Vector3(0.062, 0.288, 0.056), Vector3.ONE * 0.010], [_ball(), DARK, Vector3(-0.062, 0.288, 0.056), Vector3.ONE * 0.010],
		[_box(0.06, 0.20, 0.02), DARK, Vector3(0, 0.0, -0.10), Vector3.ONE, Vector3(-28, 0, 0)], [_ball(), Color(0.9, 0.15, 0.1), Vector3(0, 0.07, -0.05), Vector3(0.05, 0.04, 0.05)]])
	var w := []
	for sd in [-1.0, 1.0]:
		w.append(_part(n, [[_ball(), DARK.lightened(0.08), Vector3(sd * 0.02, -0.06, -0.01), Vector3(0.022, 0.10, 0.065)]], Vector3(sd * 0.08, 0.20, 0)))
	_toucan = {"n": n, "w": w, "from": Vector3.ZERO, "to": Vector3.ZERO, "k": -1.0, "next": 9.0, "palm": ""}
	# the owl, at night; its head turns further than it should
	var o := _animal()
	var brown := Color(0.48, 0.36, 0.24)
	_part(o, [[_ball(), brown, Vector3(0, 0.15, 0), Vector3(0.11, 0.15, 0.10)], [_ball(), Color(0.80, 0.70, 0.54), Vector3(0, 0.14, 0.035), Vector3(0.08, 0.12, 0.075)]])
	var head := Node3D.new()
	o.add_child(head)
	head.position = Vector3(0, 0.30, 0)
	_part(head, [[_ball(), brown, Vector3.ZERO, Vector3(0.10, 0.085, 0.09)], [_ball(), Color(0.88, 0.8, 0.66), Vector3(0.042, 0.0, 0.055), Vector3(0.046, 0.046, 0.03)], [_ball(), Color(0.88, 0.8, 0.66), Vector3(-0.042, 0.0, 0.055), Vector3(0.046, 0.046, 0.03)],
		[_cone(0.025, 0.06), brown, Vector3(0.06, 0.09, 0), Vector3.ONE, Vector3(0, 0, -15)], [_cone(0.025, 0.06), brown, Vector3(-0.06, 0.09, 0), Vector3.ONE, Vector3(0, 0, 15)], [_cone(0.014, 0.035), Color(0.9, 0.7, 0.2), Vector3(0, -0.02, 0.095), Vector3.ONE, Vector3(150, 0, 0)]])
	var eyes := MeshInstance3D.new()
	eyes.mesh = blend([[_ball(), Color(1.0, 0.85, 0.2), Vector3(0.042, 0.005, 0.078), Vector3.ONE * 0.022], [_ball(), Color(1.0, 0.85, 0.2), Vector3(-0.042, 0.005, 0.078), Vector3.ONE * 0.022],
		[_ball(), DARK, Vector3(0.042, 0.005, 0.095), Vector3.ONE * 0.010], [_ball(), DARK, Vector3(-0.042, 0.005, 0.095), Vector3.ONE * 0.010]])
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.vertex_color_use_as_albedo = true
	eyes.material_override = em
	head.add_child(eyes)
	_owl = {"n": o, "head": head, "eyes": eyes}
	# hummingbirds at the flowers
	for i in 2:
		var hn := _animal()
		var g: Color = [Color(0.10, 0.62, 0.42), Color(0.25, 0.40, 0.85)][i]
		_part(hn, [[_ball(), g, Vector3.ZERO, Vector3(0.022, 0.024, 0.045)], [_ball(), Color(0.9, 0.2, 0.35), Vector3(0, 0.012, 0.032), Vector3(0.018, 0.015, 0.018)], [_ball(), g, Vector3(0, 0.028, 0.042), Vector3.ONE * 0.020],
			[_cone(0.005, 0.07), DARK, Vector3(0, 0.026, 0.09), Vector3.ONE, Vector3(90, 0, 0)], [_box(0.022, 0.05, 0.006), g.darkened(0.3), Vector3(0, -0.02, -0.055), Vector3.ONE, Vector3(-50, 0, 0)]])
		var wl := _part(hn, [[_ball(), Color(0.75, 0.8, 0.85), Vector3(-0.045, 0, 0), Vector3(0.045, 0.002, 0.014)]], Vector3(-0.015, 0.015, 0.01))
		var wr := _part(hn, [[_ball(), Color(0.75, 0.8, 0.85), Vector3(0.045, 0, 0), Vector3(0.045, 0.002, 0.014)]], Vector3(0.015, 0.015, 0.01))
		hn.scale = Vector3.ONE * 1.7
		var at := Vector3(-6.0 + i * 11.0, 1.1, -7.5)
		_hummers.append({"n": hn, "wl": wl, "wr": wr, "at": at, "to": at, "wait": 1.0})
	# pelicans: two in a line, low over the sea
	for i in 2:
		var p := _animal()
		var grey := Color(0.55, 0.50, 0.46)
		_part(p, [[_ball(), grey, Vector3.ZERO, Vector3(0.16, 0.15, 0.36)], [_ball(), Color(0.95, 0.92, 0.80), Vector3(0, 0.16, 0.34), Vector3(0.075, 0.12, 0.09)], [_ball(), Color(0.95, 0.92, 0.80), Vector3(0, 0.24, 0.42), Vector3(0.07, 0.07, 0.085)],
			[_cone(0.045, 0.40), Color(0.92, 0.62, 0.25), Vector3(0, 0.19, 0.66), Vector3(1, 1, 0.5), Vector3(98, 0, 0)], [_ball(), Color(0.90, 0.55, 0.30), Vector3(0, 0.13, 0.58), Vector3(0.035, 0.06, 0.15)], [_cone(0.10, 0.18), grey.darkened(0.2), Vector3(0, 0.01, -0.40), Vector3(1, 1, 0.3), Vector3(-90, 0, 0)]])
		var ws := []
		for sd in [-1.0, 1.0]:
			ws.append(_part(p, [[_ball(), grey.lightened(0.05), Vector3(sd * 0.36, 0, 0), Vector3(0.38, 0.022, 0.15)], [_ball(), DARK.lightened(0.15), Vector3(sd * 0.78, 0, -0.05), Vector3(0.26, 0.018, 0.10), Vector3(0, sd * 14.0, 0)]], Vector3(sd * 0.10, 0.06, 0.04)))
		_pelicans.append({"n": p, "wl": ws[0], "wr": ws[1], "ph": -0.14 * i})

## The palms still standing, `not_this` left out.
func _palms(not_this := "") -> Array:
	var out := []
	for id in D.PALMS:
		if float(world.engine.palms[id].felled) <= 0.0 and str(id) != not_this:
			out.append(str(id))
	return out

## Where the toucan and the owl sit: on top of things she can see from the sand (in a palm's crown nobody finds them),
## Gary first of all. [[id, place]]
func _perches(not_this := "") -> Array:
	var out := [["gary", gary.position + Vector3(0, 0.29, 0)]]
	for t in world._targets():
		if str(t.id) in ["debris:barrel", "structure:crafting_stump", "structure:wood_chest"] and t.node and t.node.visible:
			var b: AABB = world._box(t.node)
			out.append([str(t.id), Vector3(b.get_center().x, b.end.y - 0.02, b.get_center().z)])
	return out.filter(func(p): return p[0] != not_this)

func _air_tick(dt: float, day: bool, rough: bool) -> void:
	# toucan: sits, looks about, changes palm
	var n: Node3D = _toucan.n
	n.visible = day and not rough
	if str(_toucan.palm) == "":
		_toucan.palm = "gary"
		n.position = _perches()[0][1]
	if n.visible:
		if float(_toucan.k) < 0.0:
			_toucan.next = float(_toucan.next) - dt
			n.rotation.y = lerp_angle(n.rotation.y, 1.3 * sin(_t * 0.37), minf(1.0, dt * 2.0))
			n.rotation.z = 0.12 * sin(_t * 1.1)
			for i in 2:
				_toucan.w[i].rotation.z = 0.0
			var her := _her()
			if Vector2(her.x - n.position.x, her.z - n.position.z).length() < 1.2:      # too close: it moves
				_toucan.next = minf(float(_toucan.next), 0.3)
			if float(_toucan.next) <= 0.0:
				var to := _perches(str(_toucan.palm))
				for id in _palms():      # with nothing else to sit on, or one time in four, up into a palm
					if to.is_empty() or randf() < 0.05:
						to = [["palm", nature._palm_top(id) + Vector3(0.25, 0.1, 0.2)]]
						break
				if not to.is_empty():
					var pick: Array = to[randi() % to.size()]
					_toucan.palm = pick[0]
					_toucan.from = n.position
					_toucan.to = pick[1]
					_toucan.k = 0.0
				_toucan.next = randf_range(16.0, 40.0)
		else:
			var span: Vector3 = _toucan.to - _toucan.from
			_toucan.k = minf(1.0, float(_toucan.k) + dt * 4.5 / maxf(1.0, span.length()))
			var k := float(_toucan.k)
			n.position = (_toucan.from as Vector3).lerp(_toucan.to, k) + Vector3(0, sin(k * PI) * minf(2.5, 0.4 + span.length() * 0.15), 0)
			n.rotation = Vector3(0.35, atan2(span.x, span.z), 0)
			var fl := sin(_t * 17.0)
			_toucan.w[0].rotation.z = -1.2 - fl * 0.8
			_toucan.w[1].rotation.z = 1.2 + fl * 0.8
			if k >= 1.0:
				_toucan.k = -1.0
				n.rotation.x = 0.0
	# owl
	var o: Node3D = _owl.n
	o.visible = not day and not rough
	if o.visible:
		o.position = _perches()[-1][1]
		var look := sin(_t * 0.23) * 2.3      # most of the way round
		_owl.head.rotation.y = lerp_angle(_owl.head.rotation.y, snappedf(look, 0.9), minf(1.0, dt * 5.0))
		_owl.eyes.scale.y = 0.08 if fmod(_t, 5.3) < 0.14 else 1.0
		_next_hoot -= dt
		if _next_hoot <= 0.0:
			_next_hoot = randf_range(18.0, 45.0)
			nature._play("hoot", -15.0, randf_range(0.92, 1.05))
	# hummingbirds: hang in the air, then are somewhere else
	var fine: bool = day and nature.weather in ["clear", "cloudy", "heatwave", "overcast"]
	for h in _hummers:
		var hn: Node3D = h.n
		hn.visible = fine
		if not fine:
			continue
		h.wait = float(h.wait) - dt
		if float(h.wait) <= 0.0:
			h.wait = randf_range(1.2, 3.6)
			h.to = Vector3(clampf(h.at.x + randf_range(-3.5, 3.5), -16.0, 18.0), randf_range(0.7, 1.7), randf_range(-9.5, -6.0))
		var to: Vector3 = h.to
		h.at = (h.at as Vector3).lerp(to, minf(1.0, dt * 5.0))
		hn.position = h.at + Vector3(0, 0.03 * sin(_t * 3.1), 0)
		var way: Vector3 = to - h.at
		if Vector2(way.x, way.z).length() > 0.2:
			hn.rotation.y = lerp_angle(hn.rotation.y, atan2(way.x, way.z), minf(1.0, dt * 8.0))
		var fl := sin(_t * 70.0) * 0.9
		h.wl.rotation.z = fl
		h.wr.rotation.z = -fl
	# pelicans: one long lap over the bay, a few beats and then a glide just over the water
	for p in _pelicans:
		var pn: Node3D = p.n
		pn.visible = day and not rough
		var a := _t * TAU / 80.0 + float(p.ph)
		pn.position = Vector3(sin(a) * 27.0, 1.7 + 1.1 * sin(a * 3.0), 17.5 + cos(a) * 6.5)
		pn.rotation = Vector3(0, atan2(cos(a) * 27.0, -sin(a) * 6.5), 0.18 * sin(a))
		var beat := sin(_t * 4.6 + float(p.ph) * 9.0) * 0.45 if fmod(_t + float(p.ph) * 6.0, 7.0) < 2.6 else 0.10
		p.wl.rotation.z = -beat
		p.wr.rotation.z = beat

# ================================================================ odd things

const GARY_AT := Vector2(400, 262)

func _build_odd() -> void:
	gary = _animal()
	var stone := Color(0.56, 0.55, 0.53)
	_part(gary, [[_ball(), stone, Vector3(0, 0.13, 0), Vector3(0.24, 0.17, 0.20)], [_ball(), stone.darkened(0.08), Vector3(0.11, 0.09, -0.03), Vector3(0.15, 0.11, 0.16)],
		[_ball(), WHITE, Vector3(0.065, 0.19, 0.165), Vector3(0.036, 0.040, 0.02)], [_ball(), WHITE, Vector3(-0.065, 0.19, 0.165), Vector3(0.036, 0.040, 0.02)],
		[_ball(), DARK, Vector3(0.060, 0.185, 0.182), Vector3.ONE * 0.014], [_ball(), DARK, Vector3(-0.060, 0.185, 0.182), Vector3.ONE * 0.014],
		[_box(0.07, 0.008, 0.01), DARK, Vector3(0, 0.105, 0.192)]])
	_gary_lids = Node3D.new()
	gary.add_child(_gary_lids)
	_part(_gary_lids, [[_ball(), stone.darkened(0.12), Vector3(0.065, 0.19, 0.172), Vector3(0.040, 0.044, 0.026)], [_ball(), stone.darkened(0.12), Vector3(-0.065, 0.19, 0.172), Vector3(0.040, 0.044, 0.026)]])
	_gary_lids.visible = false
	gary.position = world.to3(GARY_AT, -0.02)
	gary.rotation.y = 0.35
	duck = _animal()
	var yellow := Color(1.0, 0.82, 0.12)
	_part(duck, [[_ball(), yellow, Vector3(0, 0.10, 0), Vector3(0.15, 0.11, 0.20)], [_ball(), yellow, Vector3(0, 0.26, 0.10), Vector3(0.10, 0.10, 0.10)], [_cone(0.05, 0.10), yellow, Vector3(0, 0.17, -0.20), Vector3(1, 1, 0.6), Vector3(-50, 0, 0)],
		[_ball(), Color(1.0, 0.45, 0.1), Vector3(0, 0.245, 0.21), Vector3(0.045, 0.018, 0.045)], [_ball(), DARK, Vector3(0.045, 0.29, 0.175), Vector3.ONE * 0.014], [_ball(), DARK, Vector3(-0.045, 0.29, 0.175), Vector3.ONE * 0.014]])

func _odd_tick(dt: float, rough: bool) -> void:
	gary_blink = maxf(0.0, gary_blink - dt)
	_gary_lids.visible = gary_blink > 0.0
	_duck_x += dt * 0.28      # 56 m in about three minutes, then a break of the same length
	if _duck_x > 90.0:
		_duck_x = -34.0
	duck.visible = absf(_duck_x) < 29.0 and not rough
	if duck.visible:
		duck.position = Vector3(_duck_x, _sea_y() - 0.03 + 0.05 * sin(_t * 1.7), shore_z(clampf(_duck_x, -27.0, 27.0)) + 4.2 + 0.7 * sin(_t * 0.21))
		duck.rotation = Vector3(0.10 * sin(_t * 1.3), 1.2 + 0.9 * sin(_t * 0.17), 0.14 * sin(_t * 1.7 + 1.0))

# ================================================================ every frame

func tick(dt: float, day_light: float, weather: String) -> void:
	_t += dt
	var day := day_light > 0.45
	var rough := weather == "storm"
	_fish_tick(dt, day)
	_sea_tick(dt, day, rough)
	_beach_tick(dt, day, rough)
	_air_tick(dt, day, rough or weather == "rain")
	_odd_tick(dt, rough)

## What animal is under a screen point ("" = none): an id of ANIMALS (beached2_eggs.gd), or "!gary" / "!duck" / "!buoy". Also the ones of Nature and the World.
func at_screen(sp: Vector2) -> String:
	var cam: Camera3D = world.cam
	var best := ""
	var bd := 1.0
	for c in _candidates():
		var node: Node3D = c[1]
		if node != null and not node.is_visible_in_tree():
			continue
		var at: Vector3 = c[2] if c.size() > 2 and c[2] is Vector3 else node.global_position
		if cam.is_position_behind(at):
			continue
		var metre := cam.unproject_position(at).distance_to(cam.unproject_position(at + cam.global_basis.x))
		var reach := maxf(26.0, float(c[3] if c.size() > 3 else 0.35) * metre)
		var d := sp.distance_to(cam.unproject_position(at)) / reach
		if d < bd:
			bd = d
			best = str(c[0])
	return best

## [[id, node, place (null = the node's own), radius in metres]]
func _candidates() -> Array:
	var out: Array = [["!gary", gary, gary.position + Vector3(0, 0.15, 0), 0.3], ["!duck", duck, null, 0.4]]
	if world._washed.has("buoy"):
		out.append(["!buoy", world._washed.buoy, null, 1.0])
	for s in _schools:
		out.append([{"clownfish": "clownfish", "puffer": "puffer"}.get(str(s.def.m), "reef"), s.node, s.at, 0.8 if str(s.def.m) != "puffer" else 0.45])
	out.append(["turtle", _turtle.n, null, 0.5])
	out.append(["stingray", _ray_fish.n, null, 0.45])
	out.append(["shark", _shark, null, 1.3])
	out.append(["whale", _whale.n, null, 5.0])
	out.append(["toucan", _toucan.n, null, 0.35])
	out.append(["owl", _owl.n, null, 0.4])
	for p in _pipers:
		out.append(["sandpiper", p.n, null, 0.25])
	for f in _flamingos:
		out.append(["flamingo", f.n, (f.n as Node3D).position + Vector3(0, 0.8, 0), 0.6])
	for h in _hermits:
		out.append(["hermit", h.n, null, 0.25])
	for h in _hummers:
		out.append(["hummingbird", h.n, null, 0.3])
	for p in _pelicans:
		out.append(["pelican", p.n, null, 0.7])
	if _jelly.visible:
		for i in _jelly.multimesh.instance_count:
			out.append(["jellyfish", _jelly, _jelly.multimesh.get_instance_transform(i).origin, 0.3])
	for g in nature._gulls:
		out.append(["gull", g[0], null, 0.6])
	out.append(["parrot", nature._parrot, null, 0.35])
	for lz in nature._lizards:
		out.append(["lizard", lz[0], null, 0.25])
	for bf in nature._butterflies:
		out.append(["butterfly", bf[0], null, 0.2])
	out.append(["dolphin", world._dolphin, null, 1.2])
	return out

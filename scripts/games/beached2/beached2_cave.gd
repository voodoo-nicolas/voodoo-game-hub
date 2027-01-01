extends Node3D

## Beached (id beached2): the picture of the three rooms in the big rock (rules and places: beached2_cave_data.gd).
## Each room is a shell of rock that leaves out whatever stands between the camera and the room (WALL_CUT): from behind
## the near wall the camera looks straight in, like into a doll's house. Round it lies the rock it was cut from (_solid),
## so no view shows an empty background (tools/shot_beached2_quests.py edges measures it). Only the room she is in is shown, and a room is built
## the first time she walks into it. World (beached2_world.gd) asks this node for what can be tapped.

const Cave = preload("res://scripts/games/beached2/beached2_cave_data.gd")
const Fire = preload("res://scripts/games/beached2/beached2_fire.gd")
const U := 60.0
const ICONS := "res://games/beached2/art/icons/%s.webp"
const SOLID_R := 22.0        # the rock round a room (m): she is up to 6.6 m from its middle, the camera up to 10 m from her

const ROCK_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 base : source_color = vec3(0.42, 0.34, 0.27);
uniform vec3 dark : source_color = vec3(0.16, 0.12, 0.10);
uniform vec3 moss : source_color = vec3(0.16, 0.30, 0.14);
uniform float moss_amount = 0.0;
uniform float wet = 0.0;
uniform vec3 shine : source_color = vec3(0.1, 0.6, 0.7);
uniform float caustic = 0.0;
//WALL_PARAMS
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float tri(vec3 p, vec3 w) {
	return texture(noise_tex, p.zy).r * w.x + texture(noise_tex, p.xz).r * w.y + texture(noise_tex, p.xy).r * w.z;
}
void fragment() {
	//WALL_CUT
	vec3 w = abs(wn);
	w /= w.x + w.y + w.z;
	float n = tri(wp * 0.16, w);
	float f = tri(wp * 0.85 + 0.3, w);
	vec3 c = mix(dark, base, smoothstep(0.30, 0.68, n * 0.6 + f * 0.4));
	c *= 0.80 + 0.45 * f;
	c *= 0.93 + 0.07 * sin(wp.y * 11.0 + n * 14.0);
	float m = smoothstep(0.50, 0.62, tri(wp * 0.33 + 0.7, w) + wn.y * 0.10) * moss_amount;
	c = mix(c, moss * (0.6 + 0.8 * f), m);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.45, wet * smoothstep(0.35, 0.6, n));
	SPECULAR = 0.35;
	if (caustic > 0.0) {
		float a = tri(wp * 0.30 + vec3(TIME * 0.021, TIME * 0.013, TIME * 0.017), w);
		float b = tri(wp * 0.27 - vec3(TIME * 0.016, TIME * 0.019, TIME * 0.012) + 0.4, w);
		float net = pow(1.0 - clamp(abs(a - b) * 4.0, 0.0, 1.0), 6.0) * smoothstep(0.35, 0.65, n);
		EMISSION = shine * net * caustic;
	}
}
"""

## The walls: the rock, without the part whose outside the camera sees. Judged by the room's smooth outline, not by each
## bumpy triangle: that left loose shards hanging in front of the doors.
const WALL_PARAMS := """
uniform vec3 room_at;
uniform vec3 room_r;
"""
const WALL_CUT := """
	vec3 q = wp - room_at;
	vec3 out_way = vec3(2.0 * q.x / (room_r.x * room_r.x), 2.4 * pow(clamp(q.y / room_r.y, 0.0, 1.0), 1.4) / room_r.y, 2.0 * q.z / (room_r.z * room_r.z));
	if (dot(normalize(out_way), normalize(CAMERA_POSITION_WORLD - wp)) > -0.12) { discard; }      // and the strip seen edge-on
"""

## The solid rock round a room: the same stone, dim and without the room's lights on it.
const SOLID_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 base : source_color = vec3(0.2);
uniform vec3 dark : source_color = vec3(0.1);
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float tri(vec3 p, vec3 w) {
	return texture(noise_tex, p.zy).r * w.x + texture(noise_tex, p.xz).r * w.y + texture(noise_tex, p.xy).r * w.z;
}
void fragment() {
	vec3 w = abs(wn);
	w /= w.x + w.y + w.z;
	float n = tri(wp * 0.07, w);
	float f = tri(wp * 0.36 + 0.3, w);
	vec3 c = mix(dark, base, smoothstep(0.30, 0.68, n * 0.6 + f * 0.4)) * (0.8 + 0.45 * f);
	ALBEDO = c * (0.93 + 0.07 * sin(wp.y * 5.0 + n * 14.0));
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.02, 0.22, 0.27);
uniform vec3 glint : source_color = vec3(0.45, 0.85, 0.85);
uniform float glow = 0.15;
uniform float alpha = 0.82;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise_tex, wp.xz * 0.19 + vec2(TIME * 0.016, TIME * 0.011)).r;
	float b = texture(noise_tex, wp.xz * 0.23 - vec2(TIME * 0.012, TIME * 0.017) + 0.5).r;
	float net = pow(1.0 - clamp(abs(a - b) * 6.0, 0.0, 1.0), 4.0);
	ALBEDO = mix(deep, glint, net * 0.45);
	EMISSION = mix(deep, glint, 0.25 + net * 0.75) * glow;
	ROUGHNESS = 0.2;
	ALPHA = alpha;
}
"""

const HOLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;      // from behind, through the cut wall, she shows through the ring of stones
uniform vec3 col : source_color = vec3(0.1);
uniform vec3 edge : source_color = vec3(0.02);
uniform float flood = 0.0;      // how high the sea stands in it (0..1)
uniform vec3 sea : source_color = vec3(0.03, 0.30, 0.36);
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.45)) * vec2(2.0, 1.7);
	float r = length(p);
	vec3 c = mix(col, edge, smoothstep(0.15, 0.95, r));
	float line = 1.0 - flood + 0.012 * sin(UV.x * 21.0 + TIME * 2.0);
	c = mix(c, sea * (0.8 + 0.5 * smoothstep(0.06, 0.0, abs(UV.y - line))), step(line, UV.y) * step(0.01, flood) * 0.92);
	ALBEDO = c;
}
"""

const CAP_SHADER := """
shader_type spatial;
render_mode unshaded;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	float spots = smoothstep(0.55, 0.75, sin(local.x * 17.0) * sin(local.z * 19.0 + 1.0));
	float breathe = 0.85 + 0.15 * sin(TIME * 1.3 + COLOR.r * 20.0);
	ALBEDO = COLOR.rgb * (0.55 + 0.75 * rim + 0.5 * spots) * breathe;
}
"""

const FLAME_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform sampler2D tongue : filter_linear_mipmap;
uniform float seed = 0.0;
void vertex() {
	// stands upright and always faces the camera
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = normalize(vec3(INV_VIEW_MATRIX[3].x - at.x, 0.0, INV_VIEW_MATRIX[3].z - at.z));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	float lick = (0.10 * sin(TIME * 9.0 + seed + VERTEX.y * 7.0) + 0.05 * sin(TIME * 23.0 + seed)) * max(VERTEX.y, 0.0);
	float tall = 1.0 + 0.14 * sin(TIME * 13.0 + seed * 3.0);
	vec3 world_at = at + side * (VERTEX.x + lick) + vec3(0.0, VERTEX.y * tall, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_at, 1.0);
}
void fragment() {
	float a = texture(tongue, UV).a;
	ALBEDO = mix(vec3(1.0, 0.32, 0.05), vec3(1.0, 0.86, 0.45), a) * a * 1.5;
}
"""

var world                    # beached2_world.gd
var room := ""
var day := 1.0               # daylight outside, 0..1
var _rooms := {}             # room -> Node3D
var _nodes := {}             # room -> {target id -> Node3D}
var _lights := {}            # room -> [[light, energy, flicker]]
var _t := 0.0
var _out_mat: ShaderMaterial      # the daylight in the way out
var _tide_mat: ShaderMaterial     # the dark door, with the sea standing in it
var _channel: Node3D
var _pools := {}             # pool id -> [node of what lies in it, water material]
var _bridge: Node3D
var _bed: Node3D
var _nest_eggs: Node3D
var _nest_fence: Node3D
var _hatch: Array = []
var _sun_shaft: MeshInstance3D
var _sun_spot: OmniLight3D
var _shelf_items: Node3D
var _letters: Node3D
var _mural_view: SubViewport
var _mural: Mural
var _blob: MeshInstance3D
var _lamp: OmniLight3D       # the torch she carries
var _way: Node3D             # the frame and the torches at the mouth, outside
var _way_shown := false

# ================================================================ showing a room

func show_room(id: String) -> void:
	room = id
	if id != "" and not _rooms.has(id):
		_build(id)
	for r in _rooms:
		_rooms[r].visible = r == id
	sync()

## Everything she can use in the room she is in: [{"id", "node", "pos"}].
func targets() -> Array:
	var out: Array = []
	for id in _nodes.get(room, {}):
		var at: Vector2 = D_pos(str(id))
		if str(id) == "door:glow" and room == "hall" and not bool(world.engine.flags.get("cave_short", false)):
			continue
		out.append({"id": id, "node": _nodes[room][id], "pos": at})
	if room == "glow" and _bed and _bed.visible:
		out.append({"id": "structure:moss_bed", "node": _bed, "pos": world.D.CAMP.moss_bed.pos})
	return out

func D_pos(id: String) -> Vector2:
	if id.begins_with("door:"):
		return Cave.door_pos(room, id.substr(5))
	return Cave.thing_pos(id.substr(6))

## The air in the room: World puts it in the environment after the sky has had its turn.
func apply_air(env: Environment) -> void:
	var c: Color = {"hall": Color(0.60, 0.52, 0.46), "tide": Color(0.20, 0.34, 0.40).lerp(Color(0.48, 0.62, 0.62), day), "glow": Color(0.16, 0.34, 0.42)}[room]
	env.ambient_light_color = c
	env.ambient_light_energy = {"hall": 0.62, "tide": 0.75, "glow": 0.85}[room]
	env.fog_light_color = Color(0.02, 0.02, 0.03)
	env.fog_density = 0.0

# ================================================================ in step with the engine

func sync() -> void:
	var e = world.engine
	Cave.bridged = e.structures.has("cave_bridge")
	if e.structures.has("cave_way") and not _way_shown:
		_way_shown = true
		_build_way()
	elif not e.structures.has("cave_way") and _way_shown:
		_way_shown = false
		_way.queue_free()
	match room:
		"hall":
			_sync_shelves(e.exhibits())
			_letters.visible = not e.flags.get("notes", []).is_empty()
			for i in _letters.get_child_count():
				_letters.get_child(i).visible = i < e.flags.get("notes", []).size()
			var deeds: Array = []
			for p in Cave.PAINTINGS:
				deeds.append(e.deed(p))
			if deeds != _mural.deeds:
				_mural.deeds = deeds
				_mural.queue_redraw()
				_mural_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			_nodes.hall["door:glow"].visible = bool(e.flags.get("cave_short", false))
		"tide":
			_bridge.visible = Cave.bridged
			for id in _pools:
				_pools[id].visible = e.pool_full(id)
			var ns: String = e.nest_state()
			_nest_fence.visible = ns != ""
			_nest_eggs.visible = ns in ["", "waiting"]
			for h in _hatch:
				h.visible = ns == "hatched"
		"glow":
			_bed.visible = e.structures.has("moss_bed")

func tick(dt: float) -> void:
	_t += dt
	if room == "":
		return
	var e = world.engine
	for l in _lights.get(room, []):
		if float(l[2]) > 0.0:
			l[0].light_energy = float(l[1]) * (1.0 + float(l[2]) * (sin(_t * 11.0 + l[0].position.x) * 0.5 + sin(_t * 17.3) * 0.3 + sin(_t * 5.1) * 0.4))
	var she: Vector3 = world.castaway.spot3()
	_blob.visible = not world.castaway.lying()
	_blob.position = Vector3(she.x, world.ground_h(Vector2(she.x, she.z) * U) + 0.02, she.z)
	_lamp.visible = room != "hall"
	_lamp.light_energy = 0.9 if room == "tide" else 0.45
	_lamp.position = she + Vector3(0.35, 1.7, 0.5)
	match room:
		"hall":
			_out_mat.set_shader_parameter("col", Color(0.07, 0.10, 0.22).lerp(Color(1.0, 0.96, 0.82), day))
			_out_mat.set_shader_parameter("edge", Color(0.02, 0.03, 0.07).lerp(Color(0.55, 0.42, 0.28), day))
			_lights.hall[2][0].light_energy = 1.7 * day + 0.15
			_tide_mat.set_shader_parameter("flood", clampf((e.tide_level() - Cave.TIDE_OPEN) * 1.5 + 0.1, 0.0, 0.92) if not e.tide_open() else 0.0)
		"tide":
			_channel.position.y = -0.30 + 0.55 * e.tide_level()
			_sun_shaft.visible = day > 0.03
			(_sun_shaft.material_override as ShaderMaterial).set_shader_parameter("amount", 0.42 * day)
			_sun_spot.light_energy = 0.35 + 2.4 * day
			_sun_spot.light_color = Color(0.55, 0.65, 1.0).lerp(Color(1.0, 0.95, 0.82), day)
			for i in _hatch.size():      # one after the other from the nest to the water, and the next one
				var f := fmod(_t * 0.035 + i / float(_hatch.size()), 1.0)
				var a: Vector3 = _m3("tide", Cave.THINGS.nest.pos)
				var b := _m3("tide", Vector2(Cave.CHANNEL.y - 0.5, 1.4 + 0.35 * i))
				var p := a.lerp(b, f)
				p.z += sin(f * 14.0 + i) * 0.10
				p.y = world.ground_h(Vector2(p.x, p.z) * U) + 0.03
				_hatch[i].position = p
				_hatch[i].rotation = Vector3(0, atan2(b.x - a.x, b.z - a.z) + 0.25 * sin(_t * 7.0 + i), 0)

# ================================================================ building

## A spot of a room in the world, on its floor.
func _m3(id: String, m: Vector2, up := 0.0) -> Vector3:
	return world.to3(Cave.at(id, m), up)

func _add(id: String, n: Node3D, m: Vector2, up := 0.0, turn := 0.0) -> Node3D:
	n.position = _m3(id, m, up)
	n.rotation.y = deg_to_rad(turn)
	_rooms[id].add_child(n)
	return n

func _sm(code: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	if "noise_tex" in code:
		m.set_shader_parameter("noise_tex", world.land.noise_tex())
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _rock_mat(id: String) -> ShaderMaterial:
	match id:
		"tide":
			return _sm(ROCK_SHADER, {"base": Color(0.36, 0.42, 0.40), "dark": Color(0.10, 0.15, 0.16), "moss": Color(0.10, 0.28, 0.16), "moss_amount": 0.65, "wet": 1.0,
				"shine": Color(0.35, 0.80, 0.80), "caustic": 0.10})
		"glow":
			return _sm(ROCK_SHADER, {"base": Color(0.27, 0.28, 0.38), "dark": Color(0.08, 0.08, 0.14), "moss": Color(0.06, 0.34, 0.26), "moss_amount": 0.9, "wet": 0.8,
				"shine": Color(0.10, 0.75, 0.80), "caustic": 0.16})
	return _sm(ROCK_SHADER, {"base": Color(0.74, 0.62, 0.48), "dark": Color(0.46, 0.35, 0.26), "moss_amount": 0.0, "wet": 0.2})

func _floor_mat(id: String) -> ShaderMaterial:
	match id:
		"tide":
			return _sm(ROCK_SHADER, {"base": Color(0.62, 0.55, 0.42), "dark": Color(0.34, 0.30, 0.24), "wet": 1.0, "shine": Color(0.4, 0.85, 0.8), "caustic": 0.05})
		"glow":
			return _sm(ROCK_SHADER, {"base": Color(0.22, 0.25, 0.30), "dark": Color(0.08, 0.10, 0.14), "moss": Color(0.05, 0.36, 0.27), "moss_amount": 1.0, "wet": 0.6})
	return _sm(ROCK_SHADER, {"base": Color(0.66, 0.52, 0.36), "dark": Color(0.40, 0.29, 0.20), "wet": 0.0})

## How far the wall bends out at angle `a` (a share of the radius).
static func _bay(id: String, a: float) -> float:
	var s := float(Cave.ROOMS[id].c.x) * 0.001
	return 0.035 * sin(3.0 * a + s) + 0.03 * sin(5.0 * a + s * 2.0) + 0.05

static func _wall(id: String, a: float, v: float) -> Vector3:
	var r: Vector2 = Cave.ROOMS[id].r * (1.0 + _bay(id, a)) * sqrt(maxf(0.0, 1.0 - pow(v, 2.4)))
	return Vector3(cos(a) * r.x, v * float(Cave.ROOMS[id].high), sin(a) * r.y)

func _mesh_of(vs: PackedVector3Array, ns: PackedVector3Array, uvs := PackedVector2Array()) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	if not uvs.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _mi(m: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _shell(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + id.length() * 7 + id.unicode_at(0)
	var segs := 44
	var rows := 10
	var pts: Array = []
	for j in rows + 1:
		var row: Array = []
		for i in segs:
			var a := TAU * i / segs
			var p := _wall(id, a, float(j) / rows)
			if j > 0 and j < rows:
				var smooth_bit := id == "hall" and a > PI * 1.16 and a < PI * 1.72      # the painted wall
				p *= 1.0 + rng.randf_range(0.0, 0.03 if smooth_bit else 0.11)
				p.y += rng.randf_range(-0.10, 0.10) * (0.3 if smooth_bit else 1.0)
			elif j == 0:
				p.y = -0.9 if id == "tide" else -0.12
			row.append(p)
		pts.append(row)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var nm := (b - a).cross(c - a).normalized()
		var away := (a + b + c) / 3.0 - Vector3(0, 1.2, 0)
		if nm.dot(away) < 0.0:      # clockwise seen from inside
			var t := b
			b = c
			c = t
		else:
			nm = -nm
		for p: Vector3 in [a, b, c]:
			vs.append(p)
			ns.append((nm * 0.75 - (p - Vector3(0, 1.5, 0)).normalized() * 0.25).normalized())
	for j in rows:
		for i in segs:
			var k := (i + 1) % segs
			tri.call(pts[j][i], pts[j][k], pts[j + 1][k])
			if j < rows - 1:
				tri.call(pts[j][i], pts[j + 1][k], pts[j + 1][i])
	var wall := _mi(_mesh_of(vs, ns), _rock_mat(id))
	wall.position = Vector3(Cave.ROOMS[id].c.x / U, 0, Cave.ROOMS[id].c.y / U)
	var cut: ShaderMaterial = wall.material_override
	cut.shader.code = ROCK_SHADER.replace("cull_back", "cull_disabled").replace("//WALL_PARAMS", WALL_PARAMS).replace("//WALL_CUT", WALL_CUT)
	cut.set_shader_parameter("room_at", wall.position)
	cut.set_shader_parameter("room_r", Vector3(Cave.ROOMS[id].r.x, Cave.ROOMS[id].high, Cave.ROOMS[id].r.y) * Vector3(1.05, 1.0, 1.05))
	_rooms[id].add_child(wall)
	_solid(id)
	# the floor, up to the foot of the wall
	var rings := 24
	var fv := PackedVector3Array()
	var fn := PackedVector3Array()
	var grid: Array = []
	for j in rings + 1:
		var row: Array = []
		for i in segs * 2:
			var w := _wall(id, TAU * i / (segs * 2.0), 0.0) * (float(j) / rings)
			w.y = Cave.floor_h(Cave.at(id, Vector2(w.x, w.z)))
			row.append(w)
		grid.append(row)
	var up := func(p: Vector3) -> Vector3:
		var q := Cave.at(id, Vector2(p.x, p.z))
		return Vector3(Cave.floor_h(q - Vector2(9, 0)) - Cave.floor_h(q + Vector2(9, 0)), 0.3, Cave.floor_h(q - Vector2(0, 9)) - Cave.floor_h(q + Vector2(0, 9))).normalized()
	for j in rings:
		for i in segs * 2:
			var k := (i + 1) % (segs * 2)
			for p: Vector3 in [grid[j][i], grid[j + 1][i], grid[j + 1][k], grid[j][i], grid[j + 1][k], grid[j][k]]:
				fv.append(p)
				fn.append(up.call(p))
	var fl := _mi(_mesh_of(fv, fn), _floor_mat(id))
	(fl.material_override as ShaderMaterial).shader.code = ROCK_SHADER.replace("cull_back", "cull_disabled")
	fl.position = wall.position
	_rooms[id].add_child(fl)

## The rock the room was cut out of: a ball round everywhere the camera can stand, so there is always stone behind the
## edge of the room and under it, never nothing.
func _solid(id: String) -> void:
	var ball := SphereMesh.new()
	ball.radius = SOLID_R
	ball.height = SOLID_R * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	var cols: Array = {"hall": [Color(0.30, 0.22, 0.15), Color(0.15, 0.10, 0.07)], "tide": [Color(0.13, 0.19, 0.18), Color(0.05, 0.08, 0.09)],
		"glow": [Color(0.09, 0.11, 0.19), Color(0.03, 0.04, 0.08)]}[id]
	var n := _mi(ball, _sm(SOLID_SHADER, {"base": cols[0], "dark": cols[1]}))
	n.position = Vector3(Cave.ROOMS[id].c.x / U, 0, Cave.ROOMS[id].c.y / U)
	_rooms[id].add_child(n)

## Broken stone from the ceiling and along the back wall, in the room's own rock.
func _teeth(id: String, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + id.length()
	var mat := _rock_mat(id)
	for i in n:
		var a := rng.randf_range(PI * 1.05, PI * 1.95)
		var v := rng.randf_range(0.72, 0.9)
		var p := _wall(id, a, v)
		var c: Node3D = world.land.crag(rng.randi() % 9, rng.randf_range(0.25, 0.6), rng.randf_range(0.5, 1.3))
		_skin(c, mat)
		c.rotation = Vector3(PI, rng.randf() * TAU, 0)
		c.position = Vector3(Cave.ROOMS[id].c.x / U, 0.15, Cave.ROOMS[id].c.y / U) + p
		_rooms[id].add_child(c)

static func _skin(n: Node, m: Material) -> void:
	if n is GeometryInstance3D:
		n.material_override = m
	for c in n.get_children():
		_skin(c, m)

func _stone(id: String, seed: int, m: Vector2, wide: float, tall: float) -> Node3D:
	var s: Node3D = world.land.rock(seed, wide, tall)
	_skin(s, _rock_mat(id))
	return _add(id, s, m, -0.05, seed * 47.0)

func _light(id: String, m: Vector2, up: float, col: Color, energy: float, reach: float, flicker := 0.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = false
	_add(id, l, m, up)
	if not _lights.has(id):
		_lights[id] = []
	_lights[id].append([l, energy, flicker])
	return l

func _flame(size: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.55, size)
	q.center_offset = Vector3(0, size * 0.45, 0)
	var f := _mi(q, _sm(FLAME_SHADER, {"tongue": Fire._tongue(), "seed": randf() * 9.0}))
	f.extra_cull_margin = 1.0
	return f

func _wood(c := Color("7a5a3a")) -> StandardMaterial3D:
	return world._mat(c, 0.9)

func _box(size: Vector3, at: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var n := _mi(b, mat)
	n.position = at
	parent.add_child(n)
	return n

## A burning stick, `tall` metres.
func _torch(tall: float) -> Node3D:
	var n := Node3D.new()
	world._cyl(n, _wood(Color("5f4329")), 0.035, tall, Vector3(0, tall / 2.0, 0), 0.0)
	world._cyl(n, _wood(Color("2c211a")), 0.065, 0.16, Vector3(0, tall, 0), 0.0)
	for k in 2:
		var f := _flame(0.5 - 0.14 * k)
		f.position = Vector3(0.02 * k, tall + 0.02, 0.01)
		n.add_child(f)
	return n

## An opening in the rock that leads somewhere: a ring of boulders round a dark (or bright) hole. It faces the middle of
## the room, turned a little towards the camera's usual side.
func _door(id: String, to: String, mat: ShaderMaterial, wide := 1.5, tall := 2.3) -> Node3D:
	var n := Node3D.new()
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var rim: Array = [Vector2(-0.5, 0.0), Vector2(-0.52, 0.35), Vector2(-0.46, 0.68), Vector2(-0.28, 0.92), Vector2(0.0, 1.0), Vector2(0.28, 0.92), Vector2(0.46, 0.68), Vector2(0.52, 0.35), Vector2(0.5, 0.0)]
	for i in rim.size():
		for p: Vector2 in [Vector2(0, 0.4), rim[i], rim[(i + 1) % rim.size()]]:
			vs.append(Vector3(p.x * wide, p.y * tall, 0))
			ns.append(Vector3.BACK)
			uv.append(Vector2(p.x + 0.5, 1.0 - p.y))
	var hole := _mi(_mesh_of(vs, ns, uv), mat)
	n.add_child(hole)
	var rock := _rock_mat(id)
	for i in rim.size():
		var s: Node3D = world.land.rock(20 + i, 0.62 + 0.14 * sin(i * 2.3), 0.58, 0.6)
		_skin(s, rock)
		s.position = Vector3(rim[i].x * wide * 1.18, rim[i].y * tall * 1.02 - 0.22, 0.06)
		s.rotation.y = i * 1.1
		n.add_child(s)
	var at: Vector2 = Cave.DOORS[id][to][0]
	var face := (-at.normalized() + Vector2(0, 0.95)).normalized()
	_add(id, n, at, 0.0, rad_to_deg(atan2(face.x, face.y)))
	_keep(id, "door:" + to, n)
	return n

func _keep(id: String, key: String, n: Node3D) -> void:
	if not _nodes.has(id):
		_nodes[id] = {}
	_nodes[id][key] = n

func _build(id: String) -> void:
	_rooms[id] = Node3D.new()
	add_child(_rooms[id])
	if _blob == null:
		var q := PlaneMesh.new()
		q.size = Vector2(1.0, 1.0)
		var bm := _sm("""
shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment() { ALBEDO = vec3(0.0); ALPHA = 0.5 * smoothstep(0.5, 0.08, length(UV - 0.5)); }
""")
		_blob = _mi(q, bm)
		add_child(_blob)
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.78, 0.5)
		_lamp.omni_range = 4.5
		add_child(_lamp)
	_shell(id)
	match id:
		"hall":
			_build_hall()
		"tide":
			_build_tide()
		"glow":
			_build_glow()

# ---------------------------------------------------------------- the Hall

func _build_hall() -> void:
	_teeth("hall", 16)
	for t in [[Vector2(-4.75, -3.15), 0], [Vector2(3.15, -4.15), 1]]:
		_add("hall", _torch(1.75), t[0])
		_light("hall", t[0] + Vector2(0, 0.45), 2.15, Color(1.0, 0.74, 0.46), 2.1, 7.5, 0.10)
	_light("hall", Cave.DOORS.hall.out[0] + Vector2(-0.9, 0.6), 1.6, Color(1.0, 0.95, 0.82), 1.6, 6.0)
	_out_mat = _sm(HOLE_SHADER)
	_door("hall", "out", _out_mat, 1.8, 2.5)
	_tide_mat = _sm(HOLE_SHADER, {"col": Color(0.05, 0.20, 0.24), "edge": Color(0.01, 0.04, 0.05)})
	_door("hall", "tide", _tide_mat)
	var gap := _door("hall", "glow", _sm(HOLE_SHADER, {"col": Color(0.10, 0.55, 0.50), "edge": Color(0.01, 0.07, 0.07)}), 1.1, 1.8)
	_vines(gap, 1.1, 1.8)
	# the paintings: one picture, drawn once, on a curved strip in front of the wall
	_mural_view = SubViewport.new()
	_mural_view.size = Vector2i(1536, 440)
	_mural_view.transparent_bg = true
	_mural_view.disable_3d = true
	_mural_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_mural_view)
	_mural = Mural.new()
	_mural.size = Vector2(1536, 440)
	_mural_view.add_child(_mural)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var cols := 22
	var at := func(i: int, top: bool) -> Vector3:
		var f := float(i) / cols
		var v := 0.66 if top else 0.17
		var a := lerpf(PI * 1.22, PI * 1.66, f)
		var w := _wall("hall", a, v)
		return Vector3(w.x * 0.955, w.y, w.z * 0.955)
	for i in cols:
		var q := [at.call(i, true), at.call(i + 1, true), at.call(i + 1, false), at.call(i, false)]
		var t := [Vector2(float(i) / cols, 0), Vector2(float(i + 1) / cols, 0), Vector2(float(i + 1) / cols, 1), Vector2(float(i) / cols, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			vs.append(q[k])
			ns.append(-Vector3(q[k].x, 0.0, q[k].z).normalized())
			uv.append(t[k])
	var m := StandardMaterial3D.new()
	m.albedo_texture = _mural_view.get_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.35
	var strip := _mi(_mesh_of(vs, ns, uv), m)
	strip.position = Vector3(Cave.ROOMS.hall.c.x / U, 0, Cave.ROOMS.hall.c.y / U)
	_rooms.hall.add_child(strip)
	_keep("hall", "thing:paintings", strip)
	# the shelves
	var sh := Node3D.new()
	var wood := _wood(Color("80603e"))
	for x in [-1.25, 1.25]:
		_box(Vector3(0.10, 2.25, 0.34), Vector3(x, 1.12, 0), _wood(Color("5f4329")), sh)
	for k in 4:
		_box(Vector3(2.66, 0.06, 0.40), Vector3(0, 0.34 + 0.56 * k, 0), wood, sh)
	_shelf_items = Node3D.new()
	sh.add_child(_shelf_items)
	_add("hall", sh, Cave.THINGS.shelves.pos, 0.0, -34.0)
	_keep("hall", "thing:shelves", sh)
	# the letter stone: a flat rock with the Tenant's notes on it
	var st := Node3D.new()
	var slab: Node3D = world.land.rock(6, 1.25, 0.62, 0.9)
	_skin(slab, _rock_mat("hall"))
	st.add_child(slab)
	_letters = Node3D.new()
	var paper: StandardMaterial3D = world._mat(Color("efe3c4"))
	for i in Cave.NOTES.size():
		var c := _box(Vector3(0.24, 0.012, 0.32), Vector3(-0.30 + 0.28 * (i % 3), 0.625 + 0.008 * i, -0.14 + 0.24 * (i / 3)), paper, _letters)
		c.rotation.y = 0.5 * sin(i * 2.1)
	st.add_child(_letters)
	_add("hall", st, Cave.THINGS.letters.pos)
	_keep("hall", "thing:letters", st)
	# a few things somebody left about
	_stone("hall", 3, Vector2(-3.6, 3.0), 0.9, 0.6)
	_stone("hall", 8, Vector2(6.0, -1.6), 1.0, 1.2)
	_stone("hall", 11, Vector2(-5.9, -0.5), 0.8, 0.9)
	for s in [["ksurv/barrel", 2.6, 0.0, 3.4, 20.0, 0.9], ["ksurv/bucket", 2.0, 0.0, 3.1, 0.0, 0.36], ["ksurv/resource-planks", -2.6, 0.0, 3.5, 30.0, -1.3]]:
		var p: Node3D = world._part([s[0], 0, 0, 0, 0, s[5]])
		_add("hall", p, Vector2(s[1], s[3]), 0.0, s[4])

func _vines(door: Node3D, wide: float, tall: float) -> void:
	var g: StandardMaterial3D = world._mat(Color("1f6b45"))
	g.emission_enabled = true
	g.emission = Color(0.03, 0.22, 0.14)
	for i in 7:
		var x := lerpf(-0.5, 0.5, i / 6.0) * wide
		var h := tall * (0.35 + 0.35 * absf(sin(i * 1.9)))
		_box(Vector3(0.05, h, 0.02), Vector3(x, tall * 0.98 - h / 2.0, 0.10 + 0.05 * (i % 2)), g, door)

func _sync_shelves(ids: Array) -> void:
	if _shelf_items.get_child_count() == ids.size() * 2:
		return
	for c in _shelf_items.get_children():
		c.queue_free()
		_shelf_items.remove_child(c)
	var card: StandardMaterial3D = world._mat(Color("f0e6cc"))
	for i in ids.size():
		var at := Vector3(-0.90 + 0.60 * (i % 4), 0.37 + 0.56 * (3 - i / 4), 0.04)
		var q := QuadMesh.new()
		q.size = Vector2(0.40, 0.40)
		var m := StandardMaterial3D.new()
		var path := ICONS % str(ids[i])
		if ResourceLoader.exists(path):
			m.albedo_texture = load(path)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		var n := _mi(q, m)
		n.position = at + Vector3(0, 0.21, 0)
		_shelf_items.add_child(n)
		_box(Vector3(0.22, 0.07, 0.01), at + Vector3(0, -0.045, 0.18), card, _shelf_items)

# ---------------------------------------------------------------- the Tide Room

func _build_tide() -> void:
	_teeth("tide", 18)
	_door("tide", "hall", _sm(HOLE_SHADER, {"col": Color(0.62, 0.36, 0.16), "edge": Color(0.08, 0.04, 0.02)}))
	_door("tide", "glow", _sm(HOLE_SHADER, {"col": Color(0.12, 0.70, 0.66), "edge": Color(0.01, 0.10, 0.11)}))
	_light("tide", Vector2(-6.0, 0.2), 1.3, Color(0.3, 0.95, 0.9), 0.8, 4.0)
	_light("tide", Vector2(5.9, 1.0), 1.5, Color(1.0, 0.7, 0.4), 0.9, 4.0, 0.06)
	# a hole in the ceiling: daylight falls on the sand
	_sun_spot = _light("tide", Vector2(1.7, 0.2), 2.5, Color(1.0, 0.95, 0.82), 2.4, 8.0)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.45
	cone.bottom_radius = 1.5
	cone.height = 4.0
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 20
	var cm := _sm("""
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform float amount = 0.2;
void fragment() {
	float soft = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	ALBEDO = vec3(1.0, 0.94, 0.76) * amount * soft * (1.0 - 0.75 * UV.y);
}
""")
	_sun_shaft = _mi(cone, cm)
	_add("tide", _sun_shaft, Vector2(1.7, 0.0), 2.0)
	_sun_shaft.rotation.z = 0.10
	# the channel
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var n := 10
	var x0: float = Cave.CHANNEL.x - 0.4
	var x1: float = Cave.CHANNEL.y + 0.4
	for i in n:
		var a := lerpf(x0, x1, float(i) / n)
		var b := lerpf(x0, x1, float(i + 1) / n)
		var za := 5.55 * sqrt(1.0 - pow(a / 7.7, 2.0))
		var zb := 5.55 * sqrt(1.0 - pow(b / 7.7, 2.0))
		for p: Vector3 in [Vector3(a, 0, -za), Vector3(b, 0, -zb), Vector3(b, 0, zb), Vector3(a, 0, -za), Vector3(b, 0, zb), Vector3(a, 0, za)]:
			vs.append(p)
			ns.append(Vector3.UP)
	_channel = _mi(_mesh_of(vs, ns), _sm(WATER_SHADER, {"glow": 0.22}))
	_channel.position = Vector3(Cave.ROOMS.tide.c.x / U, -0.2, 0)
	_rooms.tide.add_child(_channel)
	# the pools
	for id in Cave.POOLS:
		var p := Node3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.72
		disc.bottom_radius = 0.72
		disc.height = 0.02
		disc.radial_segments = 20
		var w := _mi(disc, _sm(WATER_SHADER, {"glow": 0.30, "alpha": 0.9}))
		w.position.y = 0.10
		p.add_child(w)
		var rock := _rock_mat("tide")
		for k in 9:
			var s: Node3D = world.land.rock(30 + k + id.unicode_at(5), 0.42 + 0.10 * sin(k * 1.7), 0.26, 0.36)
			_skin(s, rock)
			s.position = Vector3(cos(TAU * k / 9.0) * 0.80, -0.03, sin(TAU * k / 9.0) * 0.80)
			s.rotation.y = k * 0.9
			p.add_child(s)
		var full := Node3D.new()      # what the tide left: shells, a starfish, a bit of weed
		for s in [["#shell", -0.25, 0.10, 0.12, 30, 0.16], ["#shell", 0.28, 0.10, -0.10, 200, 0.13], ["#kelp", 0.05, 0.05, -0.30, 60, -0.5]]:
			full.add_child(world._part(s))
		full.add_child(_starfish(Vector3(0.10, 0.13, 0.28)))
		p.add_child(full)
		_pools[id] = full
		_add("tide", p, Cave.THINGS[id].pos)
		_keep("tide", "thing:" + id, p)
	# the nest
	var nest := Node3D.new()
	var mound := SphereMesh.new()
	mound.radius = 0.62
	mound.height = 0.44
	mound.radial_segments = 20
	mound.rings = 8
	nest.add_child(_mi(mound, _floor_mat("tide")))
	_nest_eggs = Node3D.new()
	var egg := SphereMesh.new()
	egg.radius = 0.055
	egg.height = 0.11
	egg.radial_segments = 10
	egg.rings = 6
	var em: StandardMaterial3D = world._mat(Color("f4ecd8"), 0.6)
	for i in 9:
		var e := _mi(egg, em)
		var r := 0.0 if i == 0 else (0.11 if i < 6 else 0.18)
		e.position = Vector3(cos(i * 1.256) * r, 0.25 - r * 0.25, sin(i * 1.256) * r)
		_nest_eggs.add_child(e)
	nest.add_child(_nest_eggs)
	_nest_fence = Node3D.new()
	var wood := _wood()
	for i in 10:
		world._cyl(_nest_fence, wood, 0.03, 0.62, Vector3(cos(TAU * i / 10.0) * 0.82, 0.26, sin(TAU * i / 10.0) * 0.82), 6.0 * sin(i * 2.0))
	var tm := TorusMesh.new()
	tm.inner_radius = 0.81
	tm.outer_radius = 0.85
	tm.rings = 20
	tm.ring_segments = 5
	var hoop := _mi(tm, _wood(Color("c9b27a")))
	hoop.position.y = 0.44
	_nest_fence.add_child(hoop)
	nest.add_child(_nest_fence)
	_add("tide", nest, Cave.THINGS.nest.pos)
	_keep("tide", "thing:nest", nest)
	for i in 6:
		var h := _hatchling()
		h.visible = false
		_rooms.tide.add_child(h)
		_hatch.append(h)
	# the bridge: two trunks and boards across them
	_bridge = Node3D.new()
	var long: float = Cave.CHANNEL.y - Cave.CHANNEL.x + 1.0
	for z in [-0.42, 0.42]:
		world._cyl(_bridge, _wood(Color("6a4e33")), 0.11, long, Vector3(0, -0.02, z), 90.0)
	for i in 13:
		var b := _box(Vector3(0.22, 0.05, 1.25), Vector3(lerpf(-long / 2.0 + 0.15, long / 2.0 - 0.15, i / 12.0), 0.11, 0.0), _wood(Color("8a6a45").darkened(0.12 * (i % 3))), _bridge)
		b.rotation.y = 0.05 * sin(i * 2.7)
	_bridge.position = Vector3((Cave.ROOMS.tide.c.x / U) + (Cave.CHANNEL.x + Cave.CHANNEL.y) / 2.0, 0.03, Cave.BRIDGE_Z)
	_rooms.tide.add_child(_bridge)
	# weed on the back wall, shells in the sand
	for i in 7:
		var k: Node3D = world._part(["#kelp", 0, 0, 0, i * 50.0, -0.8])
		_add("tide", k, Vector2(-5.6 + 0.3 * i, -3.0 - 0.15 * i) if i < 3 else Vector2(-0.9 + 1.5 * (i - 3), -4.7), 0.0)
	for i in 8:
		var s: Node3D = world._part(["#shell", 0, 0, 0, i * 77.0, 0.11 + 0.02 * (i % 3)])
		_add("tide", s, Vector2(-0.8 + 0.75 * i, 2.9 * sin(i * 1.9)), 0.0)
	_stone("tide", 4, Vector2(2.6, -4.4), 1.3, 1.1)
	_stone("tide", 9, Vector2(5.6, -2.0), 1.0, 0.9)
	_stone("tide", 12, Vector2(-5.6, 2.3), 1.1, 0.8)
	_stone("tide", 13, Vector2(1.9, 4.2), 0.8, 0.4)

func _starfish(at: Vector3) -> Node3D:
	var n := Node3D.new()
	var m: StandardMaterial3D = world._mat(Color("e0703a"))
	for i in 5:
		var s := SphereMesh.new()
		s.radius = 0.035
		s.height = 0.05
		s.radial_segments = 8
		s.rings = 4
		var a := _mi(s, m)
		a.scale = Vector3(1, 1, 2.3)
		a.rotation.y = TAU * i / 5.0
		a.position = Vector3(sin(TAU * i / 5.0), 0, cos(TAU * i / 5.0)) * 0.055
		n.add_child(a)
	n.position = at
	return n

func _hatchling() -> Node3D:
	var n := Node3D.new()
	var shell: StandardMaterial3D = world._mat(Color("3d4a35"))
	var skin: StandardMaterial3D = world._mat(Color("2b3138"))
	for p in [[Vector3(0, 0.035, 0), Vector3(0.9, 0.55, 1.15), shell], [Vector3(0, 0.035, 0.10), Vector3(0.38, 0.35, 0.42), skin], [Vector3(0.09, 0.015, 0.05), Vector3(0.95, 0.12, 0.32), skin],
			[Vector3(-0.09, 0.015, 0.05), Vector3(0.95, 0.12, 0.32), skin], [Vector3(0.06, 0.015, -0.07), Vector3(0.45, 0.12, 0.25), skin], [Vector3(-0.06, 0.015, -0.07), Vector3(0.45, 0.12, 0.25), skin]]:
		var s := SphereMesh.new()
		s.radius = 0.075
		s.height = 0.15
		s.radial_segments = 10
		s.rings = 5
		var b := _mi(s, p[2])
		b.position = p[0]
		b.scale = p[1]
		n.add_child(b)
	n.scale = Vector3.ONE * 1.5
	return n

# ---------------------------------------------------------------- the Glow Room

func _build_glow() -> void:
	_teeth("glow", 14)
	_door("glow", "tide", _sm(HOLE_SHADER, {"col": Color(0.10, 0.30, 0.36), "edge": Color(0.01, 0.05, 0.07)}))
	var gap := _door("glow", "hall", _sm(HOLE_SHADER, {"col": Color(0.75, 0.42, 0.18), "edge": Color(0.10, 0.05, 0.02)}), 1.1, 1.8)
	_vines(gap, 1.1, 1.8)
	_light("glow", Vector2(-3.4, -2.6), 1.2, Color(0.25, 0.95, 0.85), 1.9, 6.0)
	_light("glow", Vector2(3.9, -1.6), 1.2, Color(0.55, 0.50, 1.0), 1.5, 5.5)
	_light("glow", Cave.THINGS.bath.pos + Vector2(0, 0.3), 0.7, Color(0.15, 0.85, 1.0), 1.7, 4.5)
	_light("glow", Cave.THINGS.desk.pos + Vector2(0.3, 0.2), 1.3, Color(1.0, 0.70, 0.36), 1.1, 3.0, 0.12)
	_mushrooms()
	# the pool
	var pool := Node3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.25
	disc.bottom_radius = 1.25
	disc.height = 0.02
	disc.radial_segments = 28
	var w := _mi(disc, _sm(WATER_SHADER, {"deep": Color(0.0, 0.35, 0.48), "glint": Color(0.45, 1.0, 0.95), "glow": 1.0, "alpha": 0.95}))
	w.position.y = 0.16
	pool.add_child(w)
	var rock := _rock_mat("glow")
	for k in 14:
		var s: Node3D = world.land.rock(50 + k, 0.55 + 0.12 * sin(k * 1.7), 0.36, 0.45)
		_skin(s, rock)
		s.position = Vector3(cos(TAU * k / 14.0) * 1.35, -0.04, sin(TAU * k / 14.0) * 1.35)
		s.rotation.y = k * 0.9
		pool.add_child(s)
	_add("glow", pool, Cave.THINGS.bath.pos)
	_keep("glow", "thing:bath", pool)
	# the Tenant's desk
	var desk := Node3D.new()
	var wood := _wood(Color("80603e"))
	_box(Vector3(1.35, 0.06, 0.70), Vector3(0, 0.74, 0), wood, desk)
	var dark_wood := _wood(Color("5f4329"))
	for x in [-0.58, 0.58]:
		for z in [-0.27, 0.27]:
			_box(Vector3(0.09, 0.72, 0.09), Vector3(x, 0.36, z), dark_wood, desk)
		_box(Vector3(0.05, 0.07, 0.50), Vector3(x, 0.16, 0), dark_wood, desk)
	_box(Vector3(1.20, 0.16, 0.50), Vector3(0, 0.64, 0), dark_wood, desk)
	_box(Vector3(0.50, 0.11, 0.03), Vector3(0, 0.64, 0.26), wood, desk)
	_box(Vector3(0.09, 0.03, 0.04), Vector3(0, 0.64, 0.29), _wood(Color("d9b98a")), desk)
	var paper: StandardMaterial3D = world._mat(Color("efe3c4"))
	for i in 5:
		var c := _box(Vector3(0.20, 0.008, 0.28), Vector3(-0.28 + 0.13 * i, 0.778 + 0.005 * i, 0.05 * sin(i * 2.0)), paper, desk)
		c.rotation.y = 0.5 * sin(i * 1.7)
	desk.add_child(world._part(["#candle", 0.50, 0.77, -0.12, 0, 0.26]))
	desk.add_child(world._part(["kpir/bottle", -0.52, 0.77, -0.15, 0, 0.24]))
	desk.add_child(world._part(["knat/stump_round", 0.1, 0.0, 0.72, 0, 0.42]))
	var fl := _flame(0.16)
	fl.position = Vector3(0.50, 1.02, -0.12)
	desk.add_child(fl)
	_add("glow", desk, Cave.THINGS.desk.pos, 0.0, 40.0)
	_keep("glow", "thing:desk", desk)
	# the bed of moss
	_bed = Node3D.new()
	_bed.add_child(world._part(["#bed", 0, 0, 0, 0, -2.3]))
	var moss := _sm("""
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * (texture(noise_tex, wp.xz * 0.9).r - 0.5) * 0.10;
}
void fragment() {
	float n = texture(noise_tex, wp.xz * 1.6).r;
	ALBEDO = mix(vec3(0.02, 0.16, 0.10), vec3(0.08, 0.42, 0.26), n);
	EMISSION = vec3(0.05, 0.75, 0.50) * smoothstep(0.45, 0.8, n) * (0.55 + 0.15 * sin(TIME * 1.1));
	ROUGHNESS = 1.0;
}
""")
	var pad := SphereMesh.new()
	pad.radius = 0.5
	pad.height = 1.0
	pad.radial_segments = 36
	pad.rings = 16
	var cushion := _mi(pad, moss)
	cushion.scale = Vector3(2.15, 0.42, 1.05)
	cushion.position.y = 0.12
	_bed.add_child(cushion)
	_rooms.glow.add_child(_bed)
	_bed.position = world.to3(world.D.CAMP.moss_bed.pos)
	_stone("glow", 5, Vector2(4.6, 2.2), 1.1, 0.7)
	_stone("glow", 14, Vector2(-5.1, -0.9), 1.0, 0.9)
	# spores in the air
	var sp := CPUParticles3D.new()
	sp.amount = 46
	sp.lifetime = 7.0
	sp.preprocess = 7.0
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(5.0, 1.2, 3.6)
	sp.gravity = Vector3(0, 0.02, 0)
	sp.initial_velocity_min = 0.03
	sp.initial_velocity_max = 0.14
	sp.spread = 180.0
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	q.material = _sm("""
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() { ALBEDO = vec3(0.35, 1.0, 0.8) * smoothstep(0.5, 0.0, length(UV - 0.5)); }
""")
	sp.mesh = q
	_add("glow", sp, Vector2.ZERO, 1.5)

func _mushrooms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var spots: Array = []      # [place, height]
	for c in [Vector2(-4.3, -2.7), Vector2(-3.0, -3.7), Vector2(-5.2, 0.4), Vector2(2.1, -4.0), Vector2(4.9, -1.5), Vector2(5.2, 1.6), Vector2(-4.8, 2.6), Vector2(3.6, 3.2)]:
		var near: float = 0.55 if c.y > 2.0 else 1.0      # low ones on the side the camera looks in from
		spots.append([c, rng.randf_range(0.7, 1.15) * near])
		for k in 5:
			spots.append([c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.28, 0.62), rng.randf_range(0.16, 0.5) * near])
	var stem := CylinderMesh.new()
	stem.top_radius = 0.07
	stem.bottom_radius = 0.11
	stem.height = 1.0
	stem.radial_segments = 8
	stem.rings = 1
	var cap := SphereMesh.new()
	cap.radius = 0.42
	cap.height = 0.42
	cap.is_hemisphere = true
	cap.radial_segments = 18
	cap.rings = 7
	var ms := MultiMesh.new()
	ms.transform_format = MultiMesh.TRANSFORM_3D
	ms.mesh = stem
	ms.instance_count = spots.size()
	var mc := MultiMesh.new()
	mc.transform_format = MultiMesh.TRANSFORM_3D
	mc.use_colors = true
	mc.mesh = cap
	mc.instance_count = spots.size()
	for i in spots.size():
		var h: float = spots[i][1]
		var wide := 0.35 + h * 0.75
		var at := _m3("glow", spots[i][0], -0.04)
		var tip := Basis(Vector3(1, 0, 0), rng.randf_range(-0.16, 0.16)) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.16, 0.16))
		ms.set_instance_transform(i, Transform3D(tip * Basis.from_scale(Vector3(wide, h, wide)), at + tip * Vector3(0, h / 2.0, 0)))
		mc.set_instance_transform(i, Transform3D(tip * Basis.from_scale(Vector3(wide, wide * 0.85, wide)), at + tip * Vector3(0, h * 0.93, 0)))
		mc.set_instance_color(i, [Color(0.10, 0.85, 0.72), Color(0.18, 0.62, 1.0), Color(0.55, 0.42, 1.0), Color(0.25, 0.95, 0.45)][(i / 6) % 4])
	var sm: StandardMaterial3D = world._mat(Color("b9cfc9"))
	sm.emission_enabled = true
	sm.emission = Color(0.05, 0.16, 0.16)
	for p in [[ms, sm], [mc, _sm(CAP_SHADER)]]:
		var n := MultiMeshInstance3D.new()
		n.multimesh = p[0]
		n.material_override = p[1]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rooms.glow.add_child(n)

# ---------------------------------------------------------------- outside, at the mouth

func _build_way() -> void:
	_way = Node3D.new()
	var at: Vector2 = world.D.CAVE.pos
	var out: Vector2 = (world.D.CAVE.stand - at).normalized()
	_way.position = world.to3(at + out * 34.0)
	_way.rotation.y = atan2(out.x, out.y)
	var wood := _wood(Color("7d5d3c"))
	for x in [-0.95, 0.95]:
		var p := _box(Vector3(0.16, 2.35, 0.14), Vector3(x, 1.1, 0), wood, _way)
		p.rotation.z = -0.03 * signf(x)
		var t := _torch(1.5)
		t.position = Vector3(x * 1.42, 0, 0.30)
		_way.add_child(t)
	_box(Vector3(2.45, 0.18, 0.18), Vector3(0, 2.28, 0), wood, _way).rotation.z = 0.03
	for k in 3:
		_box(Vector3(1.5, 0.05, 0.26), Vector3(0.05 * sin(k * 2.0), 0.03, 0.35 + 0.34 * k), _wood(Color("8f6f49")), _way).rotation.y = 0.05 * sin(k * 3.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.30)
	l.omni_range = 5.5
	l.light_energy = 0.0
	l.position = Vector3(0, 1.9, 0.9)
	_way.add_child(l)
	world._lamps.append(l)
	world.root.add_child(_way)

# ================================================================ the painted wall

## Cave art of everything she has done, drawn once per visit: twelve little scenes in two rows (Cave.PAINTINGS).
class Mural extends Control:
	const RED := Color("9c2a12")
	const COAL := Color("1b1210")
	const CHALK := Color("fff4d8")
	const GOLD := Color("e9b13c")
	var deeds: Array = []
	var _r := RandomNumberGenerator.new()
	var _o := Vector2.ZERO

	func _draw() -> void:
		_r.seed = 5
		for i in deeds.size():
			if int(deeds[i]) <= 0:
				continue
			_o = Vector2(128 + 256 * (i % 6), 110 + 212 * (i / 6)) + Vector2(_r.randf_range(-10, 10), _r.randf_range(-8, 8))
			call("_p%d" % i, int(deeds[i]))

	## A brush stroke: wobbly, thicker in the middle, a little see-through at its edges.
	func line(pts: Array, w := 7.0, c := COAL) -> void:
		for k in pts.size() - 1:
			var a: Vector2 = pts[k] + _o
			var b: Vector2 = pts[k + 1] + _o
			var n := maxi(2, int(a.distance_to(b) / 5.0))
			for s in n + 1:
				var p := a.lerp(b, float(s) / n) + Vector2(_r.randf_range(-1.3, 1.3), _r.randf_range(-1.3, 1.3))
				draw_circle(p, w * _r.randf_range(0.62, 0.84), Color(c, 0.90))

	func dot(p: Vector2, r: float, c := COAL) -> void:
		draw_circle(p + _o, r, Color(c, 0.9))

	func ring(p: Vector2, rx: float, ry: float, w := 6.0, c := COAL, a0 := 0.0, a1 := TAU) -> void:
		var pts: Array = []
		for k in 19:
			var a := lerpf(a0, a1, k / 18.0)
			pts.append(p + Vector2(cos(a) * rx, sin(a) * ry))
		line(pts, w, c)

	## Her: a stick figure with yellow hair. `l` / `r` = where her hands are, from her shoulders.
	func her(p: Vector2, s := 1.0, l := Vector2(-22, 22), r := Vector2(22, 22), c := RED) -> void:
		line([p + Vector2(0, -62) * s, p + Vector2(0, -24) * s], 9.0 * s, c)
		line([p + Vector2(0, -24) * s, p + Vector2(-13, 6) * s], 7.0 * s, c)
		line([p + Vector2(0, -24) * s, p + Vector2(13, 6) * s], 7.0 * s, c)
		line([p + Vector2(0, -54) * s, p + Vector2(0, -54) * s + l * s], 6.0 * s, c)
		line([p + Vector2(0, -54) * s, p + Vector2(0, -54) * s + r * s], 6.0 * s, c)
		dot(p + Vector2(0, -75) * s, 12.0 * s, c)
		for k in 5:
			line([p + Vector2(-9 + k * 4.5, -86) * s, p + Vector2(-17 + k * 8.5, -58) * s], 4.5 * s, GOLD)

	func palm(p: Vector2, lean := 12.0) -> void:
		line([p, p + Vector2(lean * 0.4, -50), p + Vector2(lean, -100)], 9.0)
		for a in [-2.9, -2.3, -1.3, -0.5, 0.1]:
			var d := Vector2(cos(a), sin(a) * 0.7)
			line([p + Vector2(lean, -100), p + Vector2(lean, -100) + d * 28.0, p + Vector2(lean, -96) + d * 50.0 + Vector2(0, 12)], 5.0, Color("4d5a24"))

	func _p0(_n: int) -> void:
		for k in 2:
			var w: Array = []
			for i in 15:
				w.append(Vector2(-95 + i * 13, 52 + 16 * k + 6 * sin(i * 1.5 + k)))
			line(w, 5.0, CHALK)
		line([Vector2(-88, 10), Vector2(-58, 36), Vector2(-20, 34), Vector2(-6, 4)], 8.0)
		line([Vector2(-50, 30), Vector2(-40, -40)], 6.0)
		line([Vector2(-40, -40), Vector2(-12, -12), Vector2(-44, -6)], 5.0, CHALK)
		her(Vector2(50, 36), 0.95, Vector2(-26, -22), Vector2(26, -22))

	func _p1(_n: int) -> void:
		her(Vector2(-44, 52), 1.05, Vector2(-24, -26), Vector2(30, -16))
		for f in [[0.0, 58.0, GOLD], [-14.0, 40.0, RED], [14.0, 42.0, RED]]:
			line([Vector2(46 + f[0], 46), Vector2(40 + f[0], 46 - f[1] * 0.5), Vector2(48 + f[0], 46 - f[1])], 11.0, f[2])
		line([Vector2(16, 52), Vector2(78, 42)], 8.0)
		line([Vector2(16, 42), Vector2(78, 54)], 8.0)
		for k in 9:
			dot(Vector2(20 + _r.randf() * 60, -72 + _r.randf() * 46), 3.0, GOLD)

	func _p2(n: int) -> void:
		palm(Vector2(46, 60), 22)
		her(Vector2(-26, 60), 1.0, Vector2(-14, 24), Vector2(34, -18))
		line([Vector2(4, -12), Vector2(24, -34)], 6.0)
		line([Vector2(18, -44), Vector2(32, -24)], 10.0, CHALK)
		for k in mini(n, 6):
			line([Vector2(-96 + k * 11, 66), Vector2(-96 + k * 11, 48)], 7.0)

	func _p3(_n: int) -> void:
		ring(Vector2(18, -8), 68, 36, 8.0)
		line([Vector2(84, -8), Vector2(110, -36), Vector2(106, 20), Vector2(84, -8)], 8.0)
		dot(Vector2(-22, -16), 6.0)
		line([Vector2(-48, 4), Vector2(-30, 10)], 5.0)
		for k in 4:
			ring(Vector2(10 + k * 17, -8), 7, 15, 4.0, RED, -PI / 2.0, PI / 2.0)
		her(Vector2(-88, 64), 0.62, Vector2(-10, 20), Vector2(24, -14))
		line([Vector2(-74, 22), Vector2(-54, 4)], 3.0, CHALK)

	func _p4(_n: int) -> void:
		line([Vector2(-92, 62), Vector2(-88, -50)], 9.0)
		line([Vector2(92, 62), Vector2(88, -50)], 9.0)
		ring(Vector2(0, -28), 88, 52, 7.0, CHALK, 0.1, PI - 0.1)
		line([Vector2(-44, 4), Vector2(0, 14), Vector2(44, 4)], 10.0, RED)
		dot(Vector2(-58, -6), 12.0, RED)
		line([Vector2(-66, -16), Vector2(-76, 6)], 5.0, GOLD)
		for k in 3:
			var z := Vector2(-28 + k * 26, -44 - k * 14)
			var s := 7.0 + k * 3.0
			line([z, z + Vector2(s * 1.5, 0), z + Vector2(0, s * 1.5), z + Vector2(s * 1.5, s * 1.5)], 4.0, CHALK)

	func _p5(_n: int) -> void:
		line([Vector2(-84, 56), Vector2(0, -62), Vector2(84, 56)], 9.0)
		line([Vector2(-90, 58), Vector2(90, 58)], 7.0)
		for k in 5:
			line([Vector2(-66 + k * 14, 34 - k * 21), Vector2(-82 + k * 15, 44 - k * 21)], 5.0, Color("4d5a24"))
			line([Vector2(66 - k * 14, 34 - k * 21), Vector2(82 - k * 15, 44 - k * 21)], 5.0, Color("4d5a24"))
		her(Vector2(0, 52), 0.85, Vector2(-20, 14), Vector2(20, 14))

	func _p6(_n: int) -> void:
		for k in 3:
			ring(Vector2(-46 + k * 42, -54), 30 + 5 * (k % 2), 21, 8.0)
		line([Vector2(14, -36), Vector2(-2, -4), Vector2(18, -6), Vector2(2, 32)], 7.0, GOLD)
		for k in 9:
			line([Vector2(-84 + k * 21, -26 + 10 * (k % 2)), Vector2(-96 + k * 21, 6 + 10 * (k % 2))], 3.5, CHALK)
		her(Vector2(52, 62), 0.95, Vector2(-20, -24), Vector2(20, -24))

	func _p7(_n: int) -> void:
		for k in 2:
			line([Vector2(-94, 20 + k * 40), Vector2(94, 16 + k * 40)], 7.0)
		for k in 5:
			var x := -76.0 + k * 38.0
			line([Vector2(x, 16), Vector2(x, -16)], 5.0, Color("4d5a24"))
			line([Vector2(x - 12, -22), Vector2(x, -12), Vector2(x + 12, -24)], 5.0, Color("4d5a24"))
			ring(Vector2(x, 38), 13, 10, 6.0, GOLD)
			dot(Vector2(x - 4, 35), 2.0)
			dot(Vector2(x + 4, 35), 2.0)
			ring(Vector2(x, 38), 5, 4, 2.5, COAL, 0.2, PI - 0.2)
		ring(Vector2(66, -66), 15, 15, 7.0, GOLD)

	func _p8(_n: int) -> void:
		for p in [Vector2(-66, -56), Vector2(-24, -70), Vector2(20, -52)]:
			line([p + Vector2(-17, -7), p, p + Vector2(17, -7)], 6.0)
		ring(Vector2(52, 2), 34, 21, 7.0, Color("4d5a24"), PI, TAU)
		line([Vector2(14, 4), Vector2(96, 4)], 7.0, Color("4d5a24"))
		dot(Vector2(98, -4), 8.0, Color("4d5a24"))
		for x in [26, 78]:
			line([Vector2(x, 6), Vector2(x - 6, 17)], 6.0, Color("4d5a24"))
		ring(Vector2(-52, 42), 24, 14, 7.0, RED)
		for s in [-1, 1]:
			for k in 3:
				line([Vector2(-52 + s * 22, 42 + k * 5), Vector2(-52 + s * 36, 50 + k * 8)], 4.0, RED)
			line([Vector2(-52 + s * 20, 32), Vector2(-52 + s * 36, 14), Vector2(-52 + s * 24, 10)], 6.0, RED)
			dot(Vector2(-52 + s * 7, 24), 3.5)

	func _p9(_n: int) -> void:
		line([Vector2(-62, 52), Vector2(-54, -2), Vector2(-18, -38), Vector2(30, -32), Vector2(58, 4), Vector2(64, 52), Vector2(-62, 52)], 9.0)
		for x in [-16, 20]:
			dot(Vector2(x, 2), 10.0, CHALK)
			dot(Vector2(x + 2, 3), 4.5)
		line([Vector2(-12, 28), Vector2(18, 28)], 5.0)
		for k in 7:
			var a := -PI + k * PI / 6.0
			line([Vector2(cos(a) * 82, 4 + sin(a) * 68), Vector2(cos(a) * 100, 4 + sin(a) * 84)], 5.0, GOLD)

	func _p10(n: int) -> void:
		for k in mini(n, 60):
			var g := k / 5
			var at := Vector2(-98 + (g % 4) * 52, -66 + (g / 4) * 46)
			if k % 5 == 4:
				line([at + Vector2(-5, 27), at + Vector2(36, 3)], 5.0, CHALK)
			else:
				line([at + Vector2((k % 5) * 10, 0), at + Vector2((k % 5) * 10 + 2, 30)], 5.0, CHALK)

	func _p11(_n: int) -> void:
		her(Vector2(-58, 62), 1.1, Vector2(-16, 26), Vector2(44, -14))
		line([Vector2(-10, -12), Vector2(6, -22)], 5.0, GOLD)
		line([Vector2(12, -62), Vector2(98, -62), Vector2(98, 40), Vector2(12, 40), Vector2(12, -62)], 7.0)
		her(Vector2(36, 32), 0.55, Vector2(-9, 24), Vector2(36, -12))
		line([Vector2(60, -24), Vector2(90, -24), Vector2(90, 14), Vector2(60, 14), Vector2(60, -24)], 4.0)
		her(Vector2(70, 11), 0.20, Vector2(-9, 24), Vector2(36, -12))

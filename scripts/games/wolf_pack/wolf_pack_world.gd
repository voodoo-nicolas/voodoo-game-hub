extends Node3D

## Stonewater in 3D (owner 2026-12-12: "they shouldn't be 2D top down").
## The engine still runs the hunt on its flat map (world px); this node shows it:
## terrain mesh from the map's heights, the forest from the same scenery chunks
## the 2D view used, animated wolves / elk / deer / bison (Quaternius CC0 models
## in games/wolf_pack/models, see media/CREDITS.json) and two cameras:
## 0 "Behind" = just above and behind the hero, 1 "High" = a 50° view, north up.
## The 2D overlays (marks, scent trail, mud, HUD) are projected through screen_xy().

const MODELS := "res://games/wolf_pack/models/"
const S := 1.0 / 64.0          # metres per world px
const HS := 16.0               # metres from the lowest ground to the highest
const STEP := 96.0             # terrain mesh grid, world px
const VIS_END := 62.0          # scenery further than this is not drawn (fog hides the edge)

const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 sun_color : source_color;
void sky() {
	vec3 d = EYEDIR;
	vec3 col = mix(horizon_color, top_color, pow(clamp(d.y, 0.0, 1.0), 0.5));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += sun_color * (pow(s, 6.0) * 0.25 + pow(s, 90.0) * 0.8);
	COLOR = col;
}
"""

var game                       # wolf_pack_game.gd (for the map, scenery chunks and settings)
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var land: Node3D
var _scenes := {}
var _norm := {}                # model name -> scale that makes it 1 m long (animals) / tall (scenery)
var wolves: Array = []         # Node3D per pack wolf, then the hero, then rivals
var beasts := {}               # herd id -> Node3D
var cam_yaw := 0.0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO

func setup(g) -> void:
	game = g
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sky_mat.shader = sh
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_sky_affect = 0.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.18
	env.adjustment_saturation = 1.15
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	sun.rotation_degrees = Vector3(-50, -135, 0)   # from the top-left, like the 2D look
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 260.0
	add_child(cam)
	cam.current = true

# ---------- building a map ----------

func rebuild() -> void:
	if is_instance_valid(land):
		land.queue_free()
	for w in wolves:
		w.queue_free()
	wolves.clear()
	for b in beasts.values():
		b.queue_free()
	beasts.clear()
	land = Node3D.new()
	add_child(land)
	var t = game.engine.terrain
	var night: bool = bool(game.engine.mapd.get("night", false)) or game.engine.mission.has("waves")
	_mood(t.snowy, night)
	_build_ground(t)
	_build_scenery()
	# The den: a ring of big mossy boulders. Howl Point: a tall rock with two at its foot.
	var den: Vector2 = game.engine.den
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		_prop("Rock_Moss_1" if not t.snowy else "Rock_Snow_1", den + Vector2.RIGHT.rotated(a) * 230.0, 1.6 + 0.4 * (i % 2), a)
	var lm: Vector2 = game.engine.landmark
	var spire := _prop("Rock_2" if not t.snowy else "Rock_Snow_2", lm, 7.5, 0.3)
	if spire:
		spire.scale.x *= 0.55
		spire.scale.z *= 0.55
	_prop("Rock_1", lm + Vector2(-110, 70), 1.8, 1.0)
	_prop("Rock_3", lm + Vector2(100, 60), 1.4, 2.0)
	var h: Dictionary = game.engine.hero
	cam_yaw = atan2(h.face.x, h.face.y)
	snap()

func _mood(snowy: bool, night: bool) -> void:
	var top := Color("4f86c6")
	var hor := Color("d9e6ee")
	var fog := Color("c9d8e0")
	var sun_c := Color("fff0d8")
	var energy := 1.0
	if snowy:
		top = Color("7d97b4"); hor = Color("e8eef4"); fog = Color("dfe7ee")
	if night:
		top = Color("070b1c"); hor = Color("1d2a48"); fog = Color("141d33"); sun_c = Color("9fb4ff"); energy = 0.35
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("sun_color", sun_c)
	env.fog_light_color = fog
	# Depth fog: clear near the pack, hazy only where the forest stops being drawn.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 30.0
	env.fog_depth_end = VIS_END + 4.0
	env.fog_density = 1.0
	sun.light_color = sun_c
	sun.light_energy = energy
	env.ambient_light_energy = 0.55 if not night else 0.35

func ground_y(p: Vector2) -> float:
	return game.engine.terrain.height_at(p) * HS

func to3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x * S, ground_y(p) + up, p.y * S)

## The ground: one mesh, coloured per corner by the map's own colours (grass, forest floor,
## trail, rock on the cliffs, snow); water is a second, see-through sheet just above the beds.
func _build_ground(t) -> void:
	var nx := int(ceil(t.world.x / STEP)) + 1
	var ny := int(ceil(t.world.y / STEP)) + 1
	var hs := PackedFloat32Array()
	var cols := PackedColorArray()
	var wet := PackedFloat32Array()
	hs.resize(nx * ny)
	cols.resize(nx * ny)
	wet.resize(nx * ny)
	for y in ny:
		for x in nx:
			var p := Vector2(minf(x * STEP, t.world.x - 1.0), minf(y * STEP, t.world.y - 1.0))
			var i := y * nx + x
			hs[i] = t.height_at(p) * HS
			var w: float = t.water_at(p)
			wet[i] = w
			var c: Color = t.map_color(p)
			if w > 0.15:
				c = Color(0.42, 0.36, 0.26) if not t.frozen else c   # the river bed under the water sheet
			cols[i] = c
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in ny:
		for x in nx:
			var i := y * nx + x
			st.set_color(cols[i])
			st.set_uv(Vector2(x, y) * 0.25)
			st.add_vertex(Vector3(x * STEP * S, hs[i], y * STEP * S))
	for y in ny - 1:
		for x in nx - 1:
			var a := y * nx + x
			st.add_index(a); st.add_index(a + 1); st.add_index(a + nx)
			st.add_index(a + 1); st.add_index(a + nx + 1); st.add_index(a + nx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mi.material_override = m
	land.add_child(mi)
	# Water sheet: quads where any corner is wet, at the bed height plus a little.
	if t.frozen:
		return
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for y in ny - 1:
		for x in nx - 1:
			var ids := [y * nx + x, y * nx + x + 1, (y + 1) * nx + x + 1, (y + 1) * nx + x]
			var mx := 0.0
			for k in ids:
				mx = maxf(mx, wet[k])
			if mx < 0.12:
				continue
			any = true
			var lvl := INF
			for k in ids:
				if wet[k] > 0.12:
					lvl = minf(lvl, hs[k])
			lvl += 0.35
			var q := [Vector3(x, 0, y), Vector3(x + 1, 0, y), Vector3(x + 1, 0, y + 1), Vector3(x, 0, y + 1)]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for j in tri:
					st_add_water(ws, q[j] * STEP * S + Vector3(0, lvl, 0), wet[ids[j]])
	if any:
		var wm := MeshInstance3D.new()
		wm.mesh = ws.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.08
		mat.metallic_specular = 0.9
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		wm.material_override = mat
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.add_child(wm)

func st_add_water(st: SurfaceTool, v: Vector3, w: float) -> void:
	st.set_normal(Vector3.UP)
	st.set_color(Color(0.14, 0.34, 0.48, clampf(w * 1.6, 0.0, 0.85)))
	st.add_vertex(v)

## Which model stands for a 2D scenery picture, and how tall it is (m) at scale 1.
func _scenery_model(kind: String, v: int, snowy: bool) -> Array:
	match kind:
		"pine":
			return ["PineTree_Snow_%d" % (1 + v % 2) if snowy else "PineTree_%d" % (1 + v % 3), 8.5]
		"leafy":
			if snowy:
				return ["CommonTree_Snow_1", 7.0]
			return ["CommonTree_%d" % (1 + v % 2), 7.0]
		"rock":
			if snowy:
				return ["Rock_Snow_%d" % (1 + v % 2), 1.6]
			return [["Rock_1", "Rock_2", "Rock_Moss_1"][v % 3], 1.6]
		"bush":
			return ["Bush_Snow_1" if snowy else "Bush_1", 1.1]
	return ["Rock_3", 1.2]

## The whole map's scenery from the game's own chunk recipe (same seed = same forest),
## one MultiMesh per model per chunk so far chunks drop out by distance.
func _build_scenery() -> void:
	var e = game.engine
	var snowy: bool = e.terrain.snowy
	var cx := int(ceil(e.W / game.E.CHUNK))
	var cy := int(ceil(e.H / game.E.CHUNK))
	for y in cy:
		for x in cx:
			var by_model := {}
			for it in game._make_chunk(Vector2i(x, y)):
				if it.size() < 7:
					continue
				var pick := _scenery_model(str(it[5]), int(it[6]), snowy)
				var name: String = pick[0]
				if not by_model.has(name):
					by_model[name] = []
				var p: Vector2 = it[1]
				var hgt: float = float(pick[1]) * float(it[2])
				var r := hash(p) % 628
				by_model[name].append([to3(p, -0.15), hgt, float(r) / 100.0])
			for name in by_model.keys():
				_multi(name, by_model[name])

func _multi(name: String, items: Array) -> void:
	var src := _scene(name)
	if src == null:
		return
	var k: float = _norm.get(name + ":h", 1.0)
	for mi in _meshes(src):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi[0]
		mm.instance_count = items.size()
		for i in items.size():
			var sc: float = items[i][1] * k
			var b := Basis(Vector3.UP, items[i][2]).scaled(Vector3(sc, sc, sc))
			mm.set_instance_transform(i, Transform3D(b, items[i][0]) * (mi[1] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = VIS_END
		mmi.visibility_range_end_margin = 6.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED   # fading made the whole forest see-through
		land.add_child(mmi)

## One model standing on the ground at p, hgt metres tall.
func _prop(name: String, p: Vector2, hgt: float, yaw: float) -> Node3D:
	var src := _scene(name)
	if src == null:
		return null
	var n: Node3D = src.duplicate()
	var k: float = _norm.get(name + ":h", 1.0) * hgt
	n.scale = n.scale * k   # keeps the model's own axis turn
	n.rotate_y(yaw)
	n.position = to3(p, -0.2)
	land.add_child(n)
	return n

## [mesh, transform relative to the model root] for every mesh in a model.
func _meshes(root: Node3D) -> Array:
	var out: Array = []
	# Start from the root's own transform: the FBX-converted models carry their axis turn there.
	var stack: Array = [[root, root.transform]]
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append([(root as MeshInstance3D).mesh, root.transform])
	while stack.size() > 0:
		var n = stack.pop_back()
		var node: Node = n[0]
		for ch in node.get_children():
			if ch is Node3D:
				var tr: Transform3D = (n[1] as Transform3D) * (ch as Node3D).transform
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
					out.append([(ch as MeshInstance3D).mesh, tr])
				stack.append([ch, tr])
	return out

## A loaded model (kept, not in the tree: a template), with its size worked out once.
func _scene(name: String) -> Node3D:
	if _scenes.has(name):
		return _scenes[name]
	var path := MODELS + name + ".glb"
	var n: Node3D = null
	if ResourceLoader.exists(path):
		n = (load(path) as PackedScene).instantiate()
		var box := AABB()
		var first := true
		for mi in _meshes(n):
			var bb: AABB = (mi[1] as Transform3D) * (mi[0] as Mesh).get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		_norm[name + ":h"] = 1.0 / maxf(box.size.y, 0.01)
		_norm[name + ":l"] = 1.0 / maxf(maxf(box.size.x, box.size.z), 0.01)
	_scenes[name] = n
	return n

# ---------- animals ----------

## A live copy of an animated animal, scaled to len metres nose to tail.
func _beast(name: String, length: float) -> Node3D:
	var holder := Node3D.new()
	var src := _scene(name)
	if src != null:
		var n: Node3D = src.duplicate()
		var k: float = _norm.get(name + ":l", 1.0) * length
		n.scale = n.scale * k   # keeps the model's own axis turn
		holder.add_child(n)
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		if ap:
			for an in ap.get_animation_list():
				if an.begins_with("Gallop") or an.begins_with("Walk") or an.begins_with("Idle") or an == "Eating":
					ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
			holder.set_meta("ap", ap)
	add_child(holder)
	return holder

func _animate(b: Node3D, p: Vector2, v: Vector2, face: Vector2, dead: bool, delta: float) -> void:
	b.position = to3(p)
	var d := v if v.length() > 8.0 else face
	if d.length() > 0.01:
		var want := atan2(d.x, d.y)
		b.rotation.y = lerp_angle(b.rotation.y, want, minf(1.0, delta * 10.0))
	if not b.has_meta("ap"):
		return
	var ap: AnimationPlayer = b.get_meta("ap")
	var sp := v.length()
	var an := "Idle_2" if ap.has_animation("Idle_2") else "Idle_Headlow"
	if dead:
		an = "Death"
	elif sp > 230.0:
		an = "Gallop"
	elif sp > 20.0:
		an = "Walk"
	if ap.has_animation(an) and ap.current_animation != an:
		ap.play(an, 0.2)
	if an == "Walk":
		ap.speed_scale = clampf(sp / 140.0, 0.5, 1.6)
	elif an == "Gallop":
		ap.speed_scale = clampf(sp / 380.0, 0.7, 1.4)
	else:
		ap.speed_scale = 1.0

func _sync_animals(delta: float) -> void:
	var e = game.engine
	# Wolves: the pack, the hero, then rivals; the list grows when raiders come.
	var want: Array = []
	for w in e.pack:
		want.append([w, 1.6, "Wolf", false])
	var sc: float = float(game.E.STAGES[e.stage].scale)
	want.append([e.hero, 1.9 * sc, "Wolf", true])
	for r in e.rivals:
		want.append([r, 2.3 if r.boss else 1.6, "Wolf", false])
	while wolves.size() < want.size():
		wolves.append(_beast("Wolf", 1.0))
	for i in wolves.size():
		var b: Node3D = wolves[i]
		if i >= want.size():
			b.visible = false
			continue
		var d: Dictionary = want[i][0]
		var alive: bool = bool(d.get("alive", true))
		b.visible = alive or i < e.pack.size() + 1
		var k: float = want[i][1]
		b.scale = Vector3(k, k, k)
		var face: Vector2 = d.get("face", Vector2.RIGHT) if d.has("face") else (d.v as Vector2)
		_animate(b, d.p, d.v if float(d.get("down_t", 0.0)) <= 0.0 else Vector2.ZERO, face, false, delta)
	# Herd: elk (bulls Stag, the weak Deer), deer, bison.
	var seen := {}
	for a in e.herd:
		var id: int = a.id
		seen[id] = true
		if not beasts.has(id):
			var m := "Stag"
			var ln := 2.6
			if str(a.sp) == "deer":
				m = "Deer"
				ln = 1.9
			elif str(a.sp) == "bison":
				m = "Bull"
				ln = 3.0
			elif a.weak:
				m = "Deer"
				ln = 2.2
			beasts[id] = _beast(m, ln)
		var b: Node3D = beasts[id]
		b.visible = a.alive
		if a.alive:
			_animate(b, a.p, a.v, Vector2.RIGHT.rotated(float(a.get("wander", 0.0))), false, delta)
	for id in beasts.keys():
		if not seen.has(id):
			beasts[id].queue_free()
			beasts.erase(id)

# ---------- camera ----------

## Per-frame: animals follow the engine, the camera follows the hero.
func tick(delta: float, view: int, zoom: float) -> void:
	if game.engine.terrain == null or not is_instance_valid(land):
		return
	_sync_animals(delta)
	_camera(delta, view, zoom)

func _camera(delta: float, view: int, zoom: float) -> void:
	var h: Dictionary = game.engine.hero
	var hp := to3(h.p, 0.9)
	var d: Vector2 = h.v if h.v.length() > 40.0 else h.face
	var want_pos: Vector3
	var want_look: Vector3
	if view == 0:
		if d.length() > 0.01:
			cam_yaw = lerp_angle(cam_yaw, atan2(d.x, d.y), minf(1.0, delta * 2.2))
		var fwd := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
		var dist := 7.5 / zoom
		want_pos = hp - fwd * dist + Vector3(0, 3.4 / zoom + 1.0, 0)
		# Never inside a slope: clear the highest ground between the wolf and the camera.
		var top := -INF
		for i in 6:
			var q := hp.lerp(want_pos, float(i) / 5.0)
			top = maxf(top, ground_y(Vector2(q.x, q.z) / S))
		want_pos.y = maxf(want_pos.y, top + 2.0)
		want_look = hp + fwd * 4.0 + Vector3(0, 0.6, 0)
	else:
		var dist := 16.0 / zoom
		var ang := deg_to_rad(62.0)   # steep enough that trees near the camera hide less
		want_pos = hp + Vector3(0, sin(ang), cos(ang)) * dist
		want_look = hp
	var k := minf(1.0, delta * 5.0)
	cam_pos = cam_pos.lerp(want_pos, k)
	cam_look = cam_look.lerp(want_look, k)
	cam.position = cam_pos
	if cam_pos.distance_to(cam_look) > 0.01:
		cam.look_at(cam_look, Vector3.UP)

func snap() -> void:
	_camera(1.0, game.view_i, float(game.ZOOMS[game.zoom_i]))
	for i in 3:
		_camera(1.0, game.view_i, float(game.ZOOMS[game.zoom_i]))

## Ground-plane forward of the camera in world px axes (for camera-relative steering).
func forward2() -> Vector2:
	return Vector2(sin(cam_yaw), cos(cam_yaw))

## Where a map point (on the ground, lifted by up metres) is on screen; far off screen if behind.
func screen_xy(p: Vector2, up: float = 0.0) -> Vector2:
	var q := to3(p, up)
	if cam.is_position_behind(q):
		return Vector2(-99999, -99999)
	return cam.unproject_position(q)

## The model templates live outside the tree: free them with the world (else they leak at exit).
func _exit_tree() -> void:
	for n in _scenes.values():
		if n != null and is_instance_valid(n):
			n.free()
	_scenes.clear()

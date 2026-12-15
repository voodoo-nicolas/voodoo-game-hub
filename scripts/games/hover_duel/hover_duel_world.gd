extends Node3D

## Thrust in 3D (owner 2026-12-12: not 2D top-down; one high angled arena camera).
## The engine still flies the duel on its flat map (world units, ground height = height_at * HS,
## craft altitude = zabs); this node shows it: the terrain mesh from the engine's height grid,
## a sheet of water / ice / lava at sea level, the ground marks (trees, pines, rocks, cacti,
## ice blocks) as models by map chunk, and the two ships (Quaternius CC0 models in
## games/hover_duel/models, see media/CREDITS.json) with a team-colour glow, engine flame
## and shield bubble. The 2D overlays (shots, missiles, mines, pickups, fx, HUD) are
## projected through screen_xy().

const MODELS := "res://games/hover_duel/models/"
const S := 1.0 / 40.0          # metres per world unit
const CHUNK := 1120.0          # ground marks are grouped by this many units (LOD per chunk)
const PITCH := 52.0            # camera angle down from the horizon

## Ship model per craft type, and the turn (degrees) that points its nose along +x
## (every Quaternius ship has its nose on +Z: measured 2026-12-12, narrow front third).
const SHIPS := {
	"skimmer": ["Striker", 90.0], "gnat": ["Spaceship", 90.0], "hornet": ["Spaceship2", 90.0], "comet": ["Spaceship3", 90.0],
	"stingray": ["Spitfire", 90.0], "barge": ["Dispatcher", 90.0], "viper": ["Insurgent", 90.0], "bulwark": ["Imperial", 90.0],
	"aegis": ["Challenger", 90.0], "wraith": ["Zenith", 90.0], "warden": ["Executioner", 90.0], "phantom": ["Omen", 90.0],
}
## Ship length (m) by build.
const HEAVY := ["barge", "bulwark", "aegis", "warden"]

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

var game
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var land: Node3D
var _scenes := {}
var _norm := {}
var crafts: Array = []          # per craft: {root, body, ring, flame, shield, type}
var prop_slot := {}             # prop index -> [MultiMesh array, instance index]
var _crushed_seen := {}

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
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.15
	env.adjustment_saturation = 1.15
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)   # same guard as Tank Clash
	env.glow_hdr_threshold = 1.6   # only flames, lava and rings glow
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.rotation_degrees = Vector3(-55, -135, 0)   # from the top-left, like the 2D look
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.far = 500.0
	add_child(cam)
	cam.current = true

# ---------- building a battle ----------

func rebuild() -> void:
	if is_instance_valid(land):
		land.queue_free()
	for c in crafts:
		c.root.queue_free()
	crafts.clear()
	prop_slot.clear()
	_crushed_seen.clear()
	land = Node3D.new()
	add_child(land)
	var e = game.engine
	_mood(str(e.theme_id))
	_build_ground(e)
	_build_liquid(e)
	_build_props()
	for i in e.crafts.size():
		crafts.append(_make_craft(i))

func _mood(theme: String) -> void:
	var top := Color("4a86cc")
	var hor := Color("d4e6f0")
	var sun_c := Color("fff0d8")
	var energy := 0.85
	match theme:
		"desert":
			top = Color("5a8acb"); hor = Color("f0dcb4"); sun_c = Color("ffe6b8")
		"glacier":
			top = Color("7c9cc0"); hor = Color("eef4f8")
		"volcano":
			top = Color("1a0c0a"); hor = Color("6a2a14"); sun_c = Color("ffb080"); energy = 0.7
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("sun_color", sun_c)
	sun.light_color = sun_c
	sun.light_energy = energy
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 260.0
	env.fog_light_color = hor

func ground_y(p: Vector2) -> float:
	return game.engine.height_at(p) * game.E.HS * S

func to3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x * S, ground_y(p) + up, p.y * S)

func _ground_color(h: float, pal: Array, th: Dictionary) -> Color:
	var sea: float = th.sea
	var rock: float = th.rock
	if h < sea:
		return Color(pal[2]).darkened(0.35)          # under the liquid
	if h < sea + 0.03:
		return pal[2]                                 # shore
	if h >= rock:
		return pal[5]
	var t := clampf((h - sea - 0.03) / maxf(rock - sea - 0.03, 0.01), 0.0, 1.0)
	var c: Color = Color(pal[3]).lerp(pal[4], t)
	return c.lerp(pal[5], smoothstep(0.8, 1.0, t) * 0.6)

func _build_ground(e) -> void:
	var gw: int = game.E.GW
	var gh: int = game.E.GH
	var cell: float = game.E.CELL
	var hs: float = game.E.HS
	var pal: Array = game.PALETTE.get(str(e.theme_id), game.PALETTE.valley)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in gh:
		for x in gw:
			var h: float = e.hgt[y * gw + x]
			var c := _ground_color(h, pal, e.theme)
			# A little grain so big fields are not flat colour.
			c = c * (0.94 + 0.12 * fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0))
			st.set_color(c)
			st.add_vertex(Vector3((x + 0.5) * cell * S, h * hs * S, (y + 0.5) * cell * S))
	for y in gh - 1:
		for x in gw - 1:
			var a := y * gw + x
			st.add_index(a); st.add_index(a + 1); st.add_index(a + gw)
			st.add_index(a + 1); st.add_index(a + gw + 1); st.add_index(a + gw)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mi.material_override = m
	land.add_child(mi)

## One sheet over the whole map at sea level: water (see-through), ice (pale, opaque) or lava (glowing).
func _build_liquid(e) -> void:
	var pal: Array = game.PALETTE.get(str(e.theme_id), game.PALETTE.valley)
	var pm := PlaneMesh.new()
	pm.size = Vector2(game.E.W, game.E.H) * S
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(game.E.W * S / 2.0, float(e.theme.sea) * game.E.HS * S, game.E.H * S / 2.0)
	var m := StandardMaterial3D.new()
	if str(e.theme.liquid) == "lava":
		m.albedo_color = pal[1]
		m.emission_enabled = true
		m.emission = Color(pal[1])
		m.emission_energy_multiplier = 1.6
	elif bool(e.theme.ice):
		m.albedo_color = Color(0.78, 0.88, 0.95)
		m.roughness = 0.15
	else:
		m.albedo_color = Color(Color(pal[1]), 0.78)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic_specular = 0.9
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(mi)

## Which model a ground mark is, and its height in world units for radius r.
func _prop_model(kind: int, i: int, theme: String) -> Array:
	match kind:
		0:
			return ["CommonTree_%d" % (1 + i % 2), 6.5]
		1:
			return ["PineTree_Snow_1" if theme == "glacier" else "PineTree_%d" % (1 + i % 2), 7.0]
		2:
			return ["Rock_Snow_1" if theme == "glacier" else "Rock_%d" % (1 + i % 2), 1.8]
		3:
			return ["Cactus_%d" % (1 + i % 2), 4.5]
	return ["", 1.6]   # 4: ice block (a box)

func _build_props() -> void:
	var e = game.engine
	var theme := str(e.theme_id)
	var groups := {}   # "chunk|model" -> [[prop index, transform]]
	for pi in game.props.size():
		var pr: Array = game.props[pi]
		var p: Vector2 = pr[0]
		var r: float = pr[1]
		var pick := _prop_model(int(pr[2]), pi, theme)
		var ck := Vector2i(int(p.x / CHUNK), int(p.y / CHUNK))
		var key := "%d,%d|%s" % [ck.x, ck.y, pick[0]]
		if not groups.has(key):
			groups[key] = []
		var hgt: float = r * float(pick[1]) * S
		var yaw := float(hash(p) % 628) / 100.0
		groups[key].append([pi, to3(p, -0.05), hgt, yaw, pr[3]])
	for key in groups.keys():
		var name: String = key.split("|")[1]
		_multi(name, groups[key])

func _ice_mesh() -> Mesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.9, 1.0, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	bm.material = m
	return bm

func _multi(name: String, items: Array) -> void:
	var parts: Array = []
	var k := 1.0
	if name == "":
		parts = [[_ice_mesh(), Transform3D(Basis(), Vector3(0, 0.5, 0))]]
	else:
		var src := _scene(name)
		if src == null:
			return
		parts = _meshes(src)
		k = _norm.get(name, 1.0)
	var mms: Array = []
	for part in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = items.size()
		for i in items.size():
			var sc: float = items[i][2] * k
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, items[i][3]).scaled(Vector3(sc, sc, sc)), items[i][1]) * (part[1] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		land.add_child(mmi)
		mms.append(mm)
	for i in items.size():
		prop_slot[items[i][0]] = [mms, i]

## A crushed mark sinks out of sight (the 2D layer draws its scar and stump).
func _hide_prop(pi: int) -> void:
	if not prop_slot.has(pi):
		return
	var slot: Array = prop_slot[pi]
	for mm in slot[0]:
		var t: Transform3D = (mm as MultiMesh).get_instance_transform(slot[1])
		(mm as MultiMesh).set_instance_transform(slot[1], Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), t.origin))

func _meshes(root: Node3D) -> Array:
	var out: Array = []
	var stack: Array = [[root, root.transform]]
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append([(root as MeshInstance3D).mesh, root.transform])
	while stack.size() > 0:
		var n = stack.pop_back()
		for ch in (n[0] as Node).get_children():
			if ch is Node3D:
				var tr: Transform3D = (n[1] as Transform3D) * (ch as Node3D).transform
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
					out.append([(ch as MeshInstance3D).mesh, tr])
				stack.append([ch, tr])
	return out

## A model template (not in the tree). _norm[name] = 1 / its height; _norm[name + ":l"] = 1 / its length.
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
		_norm[name] = 1.0 / maxf(box.size.y, 0.01)
		_norm[name + ":l"] = 1.0 / maxf(maxf(box.size.x, box.size.z), 0.01)
		_norm[name + ":c"] = box.get_center()
	_scenes[name] = n
	return n

# ---------- ships ----------

func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.emission_enabled = true
	m.emission = Color(col.r, col.g, col.b)
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _make_craft(i: int) -> Dictionary:
	var cr: Dictionary = game.engine.crafts[i]
	var type := str(cr.type)
	var col: Color = game._player_colors()[i]
	var root := Node3D.new()
	add_child(root)
	var body := Node3D.new()      # turns with the ship (yaw), banks on turns
	root.add_child(body)
	var pick: Array = SHIPS.get(type, SHIPS.skimmer)
	var length := 3.2 if type in HEAVY else 2.6
	var src := _scene(str(pick[0]))
	if src != null:
		var n: Node3D = src.duplicate()
		var k: float = _norm.get(str(pick[0]) + ":l", 1.0) * length
		n.scale = n.scale * k
		var ctr: Vector3 = _norm.get(str(pick[0]) + ":c", Vector3.ZERO)
		n.position = -ctr * k
		var holder := Node3D.new()
		holder.rotation_degrees.y = float(pick[1])
		holder.add_child(n)
		body.add_child(holder)
	# Team colour: a glowing ring under the hull (red / blue tells the two ships apart from far away).
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = length * 0.55
	tm.outer_radius = length * 0.68
	ring.mesh = tm
	ring.material_override = _glow(Color(col, 0.75), 2.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	# Engine flame: a glowing cone out of the tail (+x is the nose).
	var flame := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.28
	cm.height = 1.0
	flame.mesh = cm
	flame.material_override = _glow(Color(1.0, 0.55, 0.15, 0.85), 3.0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.rotation_degrees = Vector3(0, 0, 90)   # the cone's tip points to -x, out of the tail
	body.add_child(flame)
	var shield := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = length * 0.75
	sm.height = length * 1.5
	shield.mesh = sm
	shield.material_override = _glow(Color(0.4, 0.85, 1.0, 0.25), 1.2)
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shield)
	return {"root": root, "body": body, "ring": ring, "flame": flame, "shield": shield, "type": type, "len": length, "bank": 0.0, "last_a": float(cr.a)}

func _sync_crafts(delta: float) -> void:
	var e = game.engine
	for i in crafts.size():
		var c: Dictionary = crafts[i]
		var cr: Dictionary = e.crafts[i]
		if str(cr.type) != c.type:
			c.root.queue_free()
			crafts[i] = _make_craft(i)
			c = crafts[i]
		c.root.visible = bool(cr.alive)
		if not cr.alive:
			continue
		var bob := sin(float(e.time) * 5.0 + i) * 0.08
		var alt: float = maxf(float(cr.get("zabs", 0.0)) * S, ground_y(cr.p)) + 0.55 + bob
		c.root.position = Vector3(cr.p.x * S, alt, cr.p.y * S)
		# 2D angle a: nose along +x, turning toward +y; in 3D +y is +z, so the yaw is -a.
		var a: float = cr.a
		var turn := wrapf(a - float(c.last_a), -PI, PI) / maxf(delta, 0.001)
		c.last_a = a
		c.bank = lerpf(float(c.bank), clampf(turn * 0.12, -0.6, 0.6), minf(1.0, delta * 6.0))
		c.body.rotation = Vector3(float(c.bank), -a, 0.0)
		c.body.rotation_order = EULER_ORDER_YXZ
		c.ring.position = Vector3(0, ground_y(cr.p) + 0.08 - alt, 0)   # the ring lies on the ground under the ship
		var th: float = float(cr.get("thrust", 0.0))
		c.flame.visible = th > 0.02
		var fl: float = (0.5 + 1.6 * th) * (0.85 + 0.15 * sin(float(e.time) * 47.0))
		c.flame.scale = Vector3(1.0, fl, 1.0)
		c.flame.position = Vector3(-float(c.len) * 0.5 - fl * 0.5, 0.0, 0.0)
		c.shield.visible = float(cr.shield) > 0.0
		var hit: bool = float(cr.hit_t) > 0.0
		c.root.scale = Vector3.ONE * (1.08 if hit else 1.0)

# ---------- per frame ----------

func tick(delta: float) -> void:
	if not is_instance_valid(land):
		return
	for pi in game.props.size():
		if game.props[pi][5] and not _crushed_seen.has(pi):
			_crushed_seen[pi] = true
			_hide_prop(pi)
	_sync_crafts(delta)
	_camera()

## The arena camera: centred where the 2D camera looks, as far back as its zoom shows.
func _camera() -> void:
	if game.zoom <= 0.0:
		return
	var vis_w: float = game.size.x / game.zoom * S         # metres the 2D view showed across
	var vis_h: float = game.size.y / game.zoom * S
	var half_v := deg_to_rad(cam.fov) * 0.5
	var aspect: float = game.size.x / maxf(game.size.y, 1.0)
	var need := maxf(vis_h * 0.5, vis_w * 0.5 / aspect)
	var dist := need / tan(half_v) * 0.9
	var look := to3(game.cam)
	look.y = maxf(look.y, float(game.engine.theme.sea) * game.E.HS * S)
	var ang := deg_to_rad(PITCH)
	cam.position = look + Vector3(0, sin(ang), cos(ang)) * dist
	cam.look_at(look, Vector3.UP)

## Where a map point (on the ground, lifted by up metres) is on screen; far off screen if behind.
func screen_xy(p: Vector2, up: float = 0.0) -> Vector2:
	var q := to3(p, up)
	q.y = maxf(q.y, float(game.engine.theme.sea) * game.E.HS * S + up)
	if cam.is_position_behind(q):
		return Vector2(-99999, -99999)
	return cam.unproject_position(q)

## The model templates live outside the tree: free them with the world (else they leak at exit).
func _exit_tree() -> void:
	for n in _scenes.values():
		if n != null and is_instance_valid(n):
			n.free()
	_scenes.clear()

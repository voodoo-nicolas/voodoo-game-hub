extends Node3D

## Sky Hop RELOADED: the 3D scene. A ruined stone tower rising out of the clouds,
## floating grass islands and ruins all around, a sunny sky (the look of the game's
## tile picture); grass-topped stone platforms, red bounce mushrooms, wooden
## trapdoors, pop-up spikes, gold rings, glowing power-up orbs and the little
## adventurer. Reads a sky_hop_tower.gd engine every frame; build() once per level.
## Draw calls kept low for phones: platform bodies, grass tops, rings and clouds
## are MultiMeshes (one draw call each); only trapdoors, spikes, mushrooms,
## power-ups and the hopper are separate nodes.

const Tower = preload("res://scripts/games/sky_hop/sky_hop_tower.gd")
const R_PLAT := 4.0          # platform centre, from the axis
const DEPTH := 2.3           # platform depth (radial)
const THICK := 0.55
const BODY_COL := {"cloud": Color("f4f8ff"), "ice": Color("a8d8f0"), "plain": Color("8d8478"), "move": Color("6f8fb5"), "spring": Color("8d8478"), "crumble": Color("c9a46a"),
	"trap": Color("6e5a46"), "spikes": Color("5e5a60"), "goal": Color("e8c25a")}
const TOP_COL := {"ice": Color("e8fbff"), "plain": Color("4fae2e"), "move": Color("7fd8ff"), "spring": Color("4fae2e"), "crumble": Color("d9bb80"),
	"spikes": Color("4d4a52"), "goal": Color("ffe07a")}
const POWER_COL := {"rocket": Color("ff5a3c"), "shield": Color("4fb4ff"), "feather": Color("f4f4ff"), "magnet": Color("c04dff"), "heart": Color("ff4f8a")}

var engine
var voodoo := false
var scarf = null   # a subscriber's scarf colour (null = the usual one)
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var cam: Camera3D
var cam_y := 0.0
var cam_a := 0.0
var level_root: Node3D
var scenery: Node3D
var bodies: MultiMeshInstance3D
var tops: MultiMeshInstance3D
var rings: MultiMeshInstance3D
var top_index := {}          # platform index -> instance in tops
var extras := {}             # platform index -> Node3D (trapdoor halves, spikes, mushroom)
var power_nodes := {}        # item index -> Node3D
var coin_index := {}         # item index -> instance in rings
var hopper: Node3D
var hop_body: Node3D
var legs: Array = []
var squash := 0.0
var mats := {}
var theme: Dictionary = {}    # the level's world (Tower.THEMES), {} = before the first build
var saws: Array = []          # one Node3D per engine.foes entry

func setup(e) -> void:
	engine = e
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_density = 0.0025
	env.fog_aerial_perspective = 0.0
	# Glow loses the Vulkan device on older Adreno drivers (Ball Drop, 2026-12-06): off there.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 58
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	level_root = Node3D.new()
	add_child(level_root)
	scenery = Node3D.new()
	add_child(scenery)
	_make_mats()
	_build_hopper()

# ---------- materials ----------

func _make_mats() -> void:
	mats.clear()
	var stone_tex := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = 0.035
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	stone_tex.noise = n
	stone_tex.seamless = true
	stone_tex.width = 256
	stone_tex.height = 256
	var ramp := Gradient.new()
	var th: Dictionary = theme if not theme.is_empty() else Tower.THEMES[0]
	ramp.set_color(0, Color(th.stone[0]) if not voodoo else Color("1c1030"))
	ramp.set_color(1, Color(th.stone[1]) if not voodoo else Color("5a3a8a"))
	stone_tex.color_ramp = ramp
	var tower := StandardMaterial3D.new()
	tower.albedo_texture = stone_tex
	tower.uv1_triplanar = true
	tower.uv1_scale = Vector3(0.35, 0.35, 0.35)
	tower.roughness = 0.95
	mats["tower"] = tower
	mats["band"] = _mat(Color(th.band) if not voodoo else Color("39ff88"), 0.9, Color.BLACK if not voodoo else Color("39ff88") * 0.6)
	var vc := StandardMaterial3D.new()     # MultiMesh per-instance colours
	vc.vertex_color_use_as_albedo = true
	vc.roughness = 0.85
	if voodoo:
		vc.emission_enabled = true
		vc.emission = Color("2a0d40")
	mats["vc"] = vc
	var tex_body := vc.duplicate()
	tex_body.albedo_texture = stone_tex
	tex_body.uv1_triplanar = true
	tex_body.uv1_scale = Vector3(0.6, 0.6, 0.6)
	mats["body"] = tex_body
	mats["gold"] = _mat(Color("ffcf3a"), 0.25, Color("ffb21e") * 0.5)
	mats["gold"].metallic = 0.8
	mats["wood"] = _mat(Color("8a5a32"), 0.8)
	mats["metal"] = _mat(Color("c8ccd4"), 0.3)
	mats["metal"].metallic = 0.9
	mats["mush"] = _mat(Color("e8302f"), 0.5, Color("e8302f") * (0.4 if voodoo else 0.08))
	mats["stem"] = _mat(Color("f3ead8"), 0.7)
	mats["saw"] = _mat(Color("d8dce4"), 0.25, Color("ff5a3c") * (0.6 if voodoo else 0.15))
	mats["saw"].metallic = 0.9
	mats["ice"] = _mat(Color("c8f0ff"), 0.05, Color("8ad8ff") * 0.2)
	var cl := _mat(Color(1, 1, 1), 1.0, Color(0.4, 0.4, 0.45))
	cl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["puff"] = cl
	mats["portal"] = _mat(Color("4ff7e0"), 0.2, Color("4ff7e0") * 2.5)
	mats["cloud"] = _mat(Color(1, 1, 1) if not voodoo else Color("3a2a5a"), 1.0, Color(0.35, 0.35, 0.4) if not voodoo else Color("1a0f2e"))
	mats["rock"] = _mat(Color(th.rock) if not voodoo else Color("24163a"), 1.0)
	mats["grass"] = _mat(Color(th.top) if not voodoo else Color("39ff88").darkened(0.5), 0.9)
	mats["leaf"] = _mat(Color(th.leaf) if not voodoo else Color("8a5cff").darkened(0.3), 0.9)
	for k in POWER_COL:
		mats["p_" + k] = _mat(POWER_COL[k], 0.3, POWER_COL[k] * 1.6)
	# Hopper (adventurer from the tile picture: brown hair, blue scarf, tan tunic).
	mats["skin"] = _mat(Color("f0c29a"), 0.7)
	mats["hair"] = _mat(Color("5a3220"), 0.8)
	mats["tunic"] = _mat(Color("c98a4a") if not voodoo else Color("6b2bd6"), 0.8)
	mats["scarf"] = _mat(Color("2f8fe0") if not voodoo else Color("39ff88"), 0.6, Color.BLACK if not voodoo else Color("39ff88") * 0.8)
	if scarf != null:
		mats["scarf"].albedo_color = scarf
	mats["boot"] = _mat(Color("4a2e1c"), 0.8)
	mats["eye"] = _mat(Color("1a1a24"), 0.3)
	# Sky: sunny day (Classic), violet night (Voodoo).
	if voodoo:
		sky_mat.sky_top_color = Color("0c0420")
		sky_mat.sky_horizon_color = Color("4a1a6a")
		sky_mat.ground_horizon_color = Color("2a0d40")
		sky_mat.ground_bottom_color = Color("05020c")
		sun.light_color = Color("c9a8ff")
		sun.light_energy = 0.7
		env.fog_light_color = Color("2a0d40")
	else:
		sky_mat.sky_top_color = Color(th.sky[0])
		sky_mat.sky_horizon_color = Color(th.sky[1])
		sky_mat.ground_horizon_color = Color(th.sky[1]).lerp(Color.WHITE, 0.5)
		sky_mat.ground_bottom_color = Color(th.fog)
		sun.light_color = Color(th.sun)
		sun.light_energy = 1.2
		env.fog_light_color = Color(th.fog)

static func _mat(c: Color, rough: float, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
	return m

func set_scarf(c: Variant) -> void:
	scarf = c
	if mats.has("scarf"):
		mats["scarf"].albedo_color = c if c != null else (Color("39ff88") if voodoo else Color("2f8fe0"))

func set_voodoo(on: bool) -> void:
	if voodoo == on and not mats.is_empty():
		return
	voodoo = on
	_make_mats()
	for c in hopper.get_children():
		c.queue_free()
	hopper.queue_free()
	_build_hopper()
	if engine and not engine.platforms.is_empty():
		build()

# ---------- geometry helpers ----------

func _angle(x: float) -> float:
	return x / Tower.R_PATH

func _pos(x: float, y: float, r: float) -> Vector3:
	var a := _angle(x)
	return Vector3(cos(a) * r, y, sin(a) * r)

## Basis: local X points out from the tower, Z along the way round, Y up.
func _basis(x: float) -> Basis:
	return Basis(Vector3.UP, -_angle(x))

func _mi(mesh: Mesh, mat: Material, parent: Node3D, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m

func _box(sx: float, sy: float, sz: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(sx, sy, sz)
	return b

func _sphere(r: float, h: float = -1.0, seg := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 if h < 0.0 else h
	s.radial_segments = seg
	s.rings = seg / 2
	return s

func _cyl(top: float, bottom: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c

# ---------- level ----------

func build() -> void:
	for c in level_root.get_children():
		c.queue_free()
	for c in scenery.get_children():
		c.queue_free()
	extras.clear()
	power_nodes.clear()
	coin_index.clear()
	top_index.clear()
	saws.clear()
	var th: Dictionary = Tower.theme_of(engine.level)
	if th != theme:
		theme = th
		_make_mats()
	var h: float = engine.height
	# The tower: a stone column with carved bands and a crumbling crown.
	var t := _mi(_cyl(Tower.R_TOWER, Tower.R_TOWER * 1.08, h + 14.0, 40), mats["tower"], level_root, Vector3(0, (h + 14.0) / 2.0 - 10.0, 0))
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var band := _cyl(Tower.R_TOWER + 0.18, Tower.R_TOWER + 0.18, 0.35, 40)
	var y := 6.0
	while y < h:
		_mi(band, mats["band"], level_root, Vector3(0, y, 0))
		y += 8.0
	for i in 10:   # battlements round the top
		var a := TAU * i / 10.0
		_mi(_box(0.9, 1.2, 0.9), mats["tower"], level_root, Vector3(cos(a) * (Tower.R_TOWER - 0.3), h + 4.6, sin(a) * (Tower.R_TOWER - 0.3)))
	# Platform bodies + tops: two MultiMeshes with per-instance colours.
	var plats: Array = engine.platforms
	bodies = _multimesh(_box(1, 1, 1), mats["body"], plats.size())
	var n_top := 0
	for p in plats:
		if TOP_COL.has(p.kind):
			n_top += 1
	tops = _multimesh(_box(1, 1, 1), mats["vc"], n_top)
	var ti := 0
	for i in plats.size():
		var p: Dictionary = plats[i]
		bodies.multimesh.set_instance_color(i, BODY_COL[p.kind] if not voodoo else BODY_COL[p.kind].darkened(0.55))
		if TOP_COL.has(p.kind):
			top_index[i] = ti
			tops.multimesh.set_instance_color(ti, TOP_COL[p.kind] if not voodoo else (Color("39ff88") if p.kind == "plain" or p.kind == "spring" else TOP_COL[p.kind]).darkened(0.2))
			ti += 1
		_place_platform(i)
		match p.kind:
			"trap":
				extras[i] = _build_trap(p)
			"spikes":
				extras[i] = _build_spikes(p)
			"spring":
				extras[i] = _build_mushroom(p)
			"goal":
				extras[i] = _build_goal(p)
			"cloud":
				extras[i] = _build_cloud(p)
	# Saw blades.
	for f in engine.foes:
		saws.append(_build_saw())
	# Rings (MultiMesh) and power-up orbs.
	var items: Array = engine.items
	var n_coin := 0
	for it in items:
		if it.kind == "coin":
			n_coin += 1
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.34
	tm.rings = 16
	tm.ring_segments = 8
	rings = _multimesh(tm, mats["gold"], n_coin, false)
	var ci := 0
	for i in items.size():
		var it: Dictionary = items[i]
		if it.kind == "coin":
			coin_index[i] = ci
			ci += 1
		else:
			power_nodes[i] = _build_power(it.kind)
	_build_scenery(h)
	cam_y = engine.py + 2.0
	cam_a = _angle(engine.px)
	update(0.0)

func _multimesh(mesh: Mesh, mat: Material, count: int, colors := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	level_root.add_child(mmi)
	return mmi

func _place_platform(i: int) -> void:
	var p: Dictionary = engine.platforms[i]
	var w: float = p.w
	var drop := 0.0
	var shake := 0.0
	if p.kind == "crumble" and p.t >= 0.0:
		shake = sin(p.t * 80.0) * 0.06
		drop = p.t * p.t * 6.0
	var hide: bool = p.gone or (p.kind == "cloud" and engine.cloud_amount(p) <= 0.0)
	var depth := DEPTH * (1.5 if p.kind == "goal" else 1.0)
	var b := _basis(p.x + shake)
	var c := _pos(p.x + shake, p.y - THICK / 2.0 - drop, R_PLAT + (0.6 if p.kind == "goal" else 0.0))
	var s := Vector3(depth, THICK, w) if not hide else Vector3.ZERO
	if p.kind == "trap":
		s = Vector3(depth, THICK * 0.4, w) if not hide else Vector3.ZERO   # the frame; the doors are extras
		c.y = p.y - THICK * 0.2
	elif p.kind == "cloud":
		s = Vector3(depth * 0.7, THICK * 0.35, w * 0.9) if not hide else Vector3.ZERO
	bodies.multimesh.set_instance_transform(i, Transform3D(b * Basis.from_scale(s), c))
	if top_index.has(i):
		var ts := Vector3(depth + 0.08, 0.14, w + 0.08) if not hide else Vector3.ZERO
		var tc := c + Vector3(0, THICK / 2.0 + 0.02, 0)
		tops.multimesh.set_instance_transform(top_index[i], Transform3D(b * Basis.from_scale(ts), tc))
	if extras.has(i):
		var ex: Node3D = extras[i]
		ex.visible = not hide
		ex.transform = Transform3D(b, _pos(p.x + shake, p.y - drop, R_PLAT + (0.6 if p.kind == "goal" else 0.0)))

func _build_trap(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	level_root.add_child(root)
	var w: float = p.w
	# Two wooden doors hinged at the ends (along the way round), each opening downwards.
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "L" if side < 0 else "R"
		hinge.position = Vector3(0, -0.06, side * w / 2.0)
		root.add_child(hinge)
		var door := _mi(_box(DEPTH * 0.86, 0.12, w / 2.0 - 0.04), mats["wood"], hinge, Vector3(0, 0, -side * (w / 4.0)))
		for k in 3:   # planks
			_mi(_box(0.06, 0.13, w / 2.0 - 0.1), mats["boot"], door, Vector3(-DEPTH * 0.3 + k * DEPTH * 0.3, 0.005, 0))
	# Warning stripes on the frame ends.
	for side in [-1.0, 1.0]:
		_mi(_box(DEPTH + 0.05, 0.16, 0.14), mats["gold"], root, Vector3(0, -0.02, side * (w / 2.0 + 0.02)))
	return root

## Cloud platform: puffs over a pale body; fades out and back (engine.cloud_amount).
func _build_cloud(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	level_root.add_child(root)
	var m: StandardMaterial3D = mats["puff"].duplicate()
	root.set_meta("mat", m)
	var w: float = p.w
	for k in 4:
		var puff := _mi(_sphere(0.62, 0.8, 10), m, root, Vector3(0.1 * (k % 2), 0.05, -w / 2.0 + 0.35 + k * (w - 0.7) / 3.0))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

## A spinning saw blade: a steel disc with teeth, facing out from the tower.
func _build_saw() -> Node3D:
	var root := Node3D.new()
	level_root.add_child(root)
	var disc := Node3D.new()
	disc.name = "D"
	root.add_child(disc)
	var d := _mi(_cyl(0.62, 0.62, 0.12, 20), mats["saw"], disc)
	d.rotation_degrees = Vector3(0, 0, 90)
	var tooth := _cyl(0.0, 0.12, 0.28, 4)
	for k in 8:
		var a := TAU * k / 8.0
		var t := _mi(tooth, mats["saw"], disc, Vector3(0, cos(a) * 0.72, sin(a) * 0.72))
		t.rotation = Vector3(a, 0, 0)
	_mi(_cyl(0.16, 0.16, 0.2, 10), mats["mush"], disc).rotation_degrees = Vector3(0, 0, 90)
	return root

func _build_spikes(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	level_root.add_child(root)
	var bed := Node3D.new()
	bed.name = "Bed"
	root.add_child(bed)
	var cone := _cyl(0.0, 0.17, 0.6, 8)
	var w: float = p.w
	for r in 2:
		for k in 5:
			_mi(cone, mats["metal"], bed, Vector3(-0.45 + r * 0.9, 0.3, -w / 2.0 + 0.3 + k * (w - 0.6) / 4.0))
	return root

func _build_mushroom(_p: Dictionary) -> Node3D:
	var root := Node3D.new()
	level_root.add_child(root)
	var m := Node3D.new()
	m.name = "M"
	root.add_child(m)
	_mi(_cyl(0.28, 0.36, 0.45, 12), mats["stem"], m, Vector3(0.1, 0.22, 0))
	var cap := _mi(_sphere(0.95, 0.95, 20), mats["mush"], m, Vector3(0.1, 0.45, 0))
	cap.mesh.is_hemisphere = true
	cap.scale = Vector3(1, 0.8, 1)
	for d in [Vector3(0.35, 0.62, 0.3), Vector3(-0.2, 0.68, -0.35), Vector3(0.0, 0.8, 0.0), Vector3(0.45, 0.55, -0.4)]:
		_mi(_sphere(0.13, -1.0, 8), mats["stem"], m, d + Vector3(0.1, 0, 0))
	return root

func _build_goal(_p: Dictionary) -> Node3D:
	var root := Node3D.new()
	level_root.add_child(root)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.15
	ring.outer_radius = 1.4
	var portal := _mi(ring, mats["portal"], root, Vector3(0.4, 1.6, 0))
	portal.rotation_degrees = Vector3(0, 0, 90)
	portal.name = "Portal"
	_mi(_cyl(0.06, 0.06, 2.6, 6), mats["wood"], root, Vector3(1.2, 1.3, 1.6))
	var flag := _mi(_box(0.04, 0.6, 0.9), mats["mush"], root, Vector3(1.2, 2.3, 1.15))
	flag.name = "Flag"
	return root

func _build_power(kind: String) -> Node3D:
	var root := Node3D.new()
	level_root.add_child(root)
	var orb := _mi(_sphere(0.42, -1.0, 16), mats["p_" + kind], root)
	orb.transparency = 0.35
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core: Node3D
	match kind:
		"rocket":
			core = _mi(_cyl(0.0, 0.14, 0.5, 8), mats["metal"], root)
		"shield":
			core = _mi(_cyl(0.22, 0.22, 0.06, 12), mats["metal"], root)
			core.rotation_degrees = Vector3(90, 0, 0)
		"feather":
			core = _mi(_box(0.08, 0.5, 0.2), mats["stem"], root)
			core.rotation_degrees = Vector3(0, 0, 25)
		"magnet":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.12
			tm.outer_radius = 0.2
			core = _mi(tm, mats["mush"], root)
			core.rotation_degrees = Vector3(90, 0, 0)
		_:
			core = _mi(_sphere(0.2, -1.0, 10), mats["mush"], root)
	return root

## Floating grass islands with ruins and trees, clouds and a few balloons all
## the way up (the tile picture's world). Seeded by the level.
func _build_scenery(h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = engine.level * 31 + 7
	var y := -6.0
	while y < h + 20.0:
		var a := rng.randf() * TAU
		var r := rng.randf_range(18.0, 38.0)
		_island(Vector3(cos(a) * r, y + rng.randf_range(-2, 2), sin(a) * r), rng.randf_range(2.0, 4.5), rng)
		y += rng.randf_range(5.0, 9.0)
	# Clouds: one MultiMesh of soft white blobs, a sea of them below and puffs all around.
	var puffs: Array = []
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(8.0, 60.0)
		puffs.append(Transform3D(Basis().scaled(Vector3(rng.randf_range(3.0, 6.0), rng.randf_range(1.2, 2.2), rng.randf_range(3.0, 6.0))),
			Vector3(cos(a) * r, rng.randf_range(-12.0, -6.0), sin(a) * r)))
	var cy := 6.0
	while cy < h + 20.0:
		for k in 3:
			var a := rng.randf() * TAU
			var r := rng.randf_range(14.0, 45.0)
			puffs.append(Transform3D(Basis().scaled(Vector3(rng.randf_range(1.8, 3.6), rng.randf_range(0.8, 1.4), rng.randf_range(1.8, 3.6))),
				Vector3(cos(a) * r, cy + rng.randf_range(-3, 3), sin(a) * r)))
		cy += 7.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _sphere(1.0, -1.0, 12)
	mm.instance_count = puffs.size()
	for i in puffs.size():
		mm.set_instance_transform(i, puffs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mats["cloud"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scenery.add_child(mmi)
	# Hot-air balloons.
	for i in 3 + int(engine.level / 3.0):
		var a := rng.randf() * TAU
		var r := rng.randf_range(22.0, 40.0)
		var b := Node3D.new()
		b.position = Vector3(cos(a) * r, rng.randf_range(4.0, h), sin(a) * r)
		scenery.add_child(b)
		var col: Color = [Color("ff7a3c"), Color("ffcf3a"), Color("ff4f8a"), Color("4fb4ff")][i % 4]
		var env_m := _mi(_sphere(1.6, 3.6, 16), _mat(col, 0.6), b)
		env_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mi(_box(0.6, 0.5, 0.6), mats["wood"], b, Vector3(0, -2.4, 0))

func _island(at: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = at
	scenery.add_child(root)
	var rock := _mi(_cyl(size, size * 0.15, size * 1.6, 12), mats["rock"], root, Vector3(0, -size * 0.8, 0))
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi(_cyl(size * 1.05, size * 1.05, 0.3, 12), mats["grass"], root, Vector3(0, 0.1, 0))
	match rng.randi() % 3:
		0:   # ruined arch: two pillars and a lintel
			for s in [-1.0, 1.0]:
				_mi(_cyl(0.35, 0.4, 3.0, 8), mats["tower"], root, Vector3(s * size * 0.45, 1.6, 0))
			_mi(_box(size * 1.2, 0.5, 0.8), mats["tower"], root, Vector3(0, 3.3, 0))
		1:   # tree
			_mi(_cyl(0.2, 0.3, 1.8, 6), mats["wood"], root, Vector3(0, 1.0, 0))
			_mi(_sphere(1.3, 2.2, 10), mats["leaf"], root, Vector3(0, 2.6, 0))
		_:   # broken pillar
			_mi(_cyl(0.5, 0.55, rng.randf_range(1.5, 4.0), 8), mats["tower"], root, Vector3(0, 1.2, 0))

# ---------- hopper ----------

func _build_hopper() -> void:
	hopper = Node3D.new()
	add_child(hopper)
	hop_body = Node3D.new()
	hopper.add_child(hop_body)
	# Built facing +Z (the way round), up +Y, feet at 0.
	_mi(_cyl(0.24, 0.3, 0.55, 12), mats["tunic"], hop_body, Vector3(0, 0.62, 0))
	_mi(_cyl(0.27, 0.27, 0.12, 12), mats["scarf"], hop_body, Vector3(0, 0.92, 0))
	var tail := _mi(_box(0.1, 0.08, 0.4), mats["scarf"], hop_body, Vector3(0.0, 0.9, -0.32))
	tail.name = "Scarf"
	_mi(_sphere(0.27, -1.0, 14), mats["skin"], hop_body, Vector3(0, 1.18, 0))
	var hair := _mi(_sphere(0.3, 0.42, 14), mats["hair"], hop_body, Vector3(0, 1.3, -0.04))
	hair.mesh.is_hemisphere = true
	for s in [-1.0, 1.0]:
		_mi(_sphere(0.045, -1.0, 6), mats["eye"], hop_body, Vector3(s * 0.1, 1.2, 0.24))
	_mi(_box(0.34, 0.36, 0.18), mats["boot"], hop_body, Vector3(0, 0.66, -0.3))   # backpack
	legs.clear()
	for s in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(s * 0.12, 0.38, 0)
		hop_body.add_child(hip)
		_mi(_cyl(0.07, 0.07, 0.3, 6), mats["skin"], hip, Vector3(0, -0.15, 0))
		_mi(_box(0.14, 0.12, 0.24), mats["boot"], hip, Vector3(0, -0.32, 0.04))
		legs.append(hip)
	hopper.scale = Vector3.ONE * 1.25

func bounce() -> void:
	squash = 0.35

func flash_mushroom(i: int) -> void:
	if extras.has(i):
		var m: Node3D = extras[i].get_node_or_null("M")
		if m:
			m.scale = Vector3(1.3, 0.6, 1.3)

## Called every frame (dt 0 = place everything without easing).
func update(dt: float) -> void:
	if engine == null or engine.platforms.is_empty():
		return
	var e = engine
	# Platforms that move or crumble, trapdoors, spikes, mushrooms.
	for i in e.platforms.size():
		var p: Dictionary = e.platforms[i]
		if p.kind == "move" or p.kind == "cloud" or (p.kind == "crumble" and p.t >= 0.0) or dt == 0.0:
			_place_platform(i)
		if extras.has(i):
			var ex: Node3D = extras[i]
			match p.kind:
				"trap":
					var a: float = e.trap_amount(p) * deg_to_rad(95.0)
					ex.get_node("L").rotation.x = -a
					ex.get_node("R").rotation.x = a
				"spikes":
					ex.get_node("Bed").position.y = lerpf(-0.6, 0.0, e.spike_amount(p))
				"spring":
					var m: Node3D = ex.get_node("M")
					m.scale = m.scale.lerp(Vector3.ONE, minf(1.0, dt * 10.0))
				"goal":
					ex.get_node("Portal").rotation.x += dt * 1.5
				"cloud":
					var amt: float = e.cloud_amount(p)
					(ex.get_meta("mat") as StandardMaterial3D).albedo_color.a = amt
					ex.visible = amt > 0.0
	for i in mini(saws.size(), e.foes.size()):
		var f: Dictionary = e.foes[i]
		var sn: Node3D = saws[i]
		sn.transform = Transform3D(_basis(f.x), _pos(f.x, f.y, Tower.R_PATH + 0.1))
		sn.get_node("D").rotation.x = e.time * 9.0 * signf(f.dx)
	# Rings spin; taken ones vanish.
	var spin: float = e.time * 3.0
	for i in coin_index:
		var it: Dictionary = e.items[i]
		var b := Basis.from_scale(Vector3.ZERO)
		if not it.taken:
			b = _basis(it.x) * Basis(Vector3.UP, spin) * Basis(Vector3.BACK, PI / 2.0)
		rings.multimesh.set_instance_transform(coin_index[i], Transform3D(b, _pos(it.x, it.y, R_PLAT)))
	for i in power_nodes:
		var it: Dictionary = e.items[i]
		var n: Node3D = power_nodes[i]
		n.visible = not it.taken
		n.position = _pos(it.x, it.y + sin(e.time * 2.5 + i) * 0.15, R_PLAT)
		n.rotation.y = e.time * 2.0
	# Hopper: on the path, facing the way it moves, squash on landing, legs kick.
	squash = maxf(0.0, squash - dt * 3.0)
	var hb := _basis(e.px)
	if e.face < 0.0:
		hb = hb * Basis(Vector3.UP, PI)
	hopper.transform = Transform3D(hb.scaled(Vector3.ONE * 1.25), _pos(e.px, e.py, Tower.R_PATH))
	hop_body.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash * 0.45, 1.0 + squash * 0.5)
	var kick := clampf(e.vy / Tower.JUMP, -1.0, 1.0)
	legs[0].rotation.x = kick * 0.7
	legs[1].rotation.x = -kick * 0.7
	hopper.visible = e.hurt <= 0.0 or fmod(e.hurt, 0.2) < 0.12
	if e.rocket > 0.0:
		hop_body.rotation.z = sin(e.time * 30.0) * 0.08
	else:
		hop_body.rotation.z = 0.0
	# Camera: behind and a little above, swinging round the tower with the hopper.
	var target_a := _angle(e.px)
	if dt == 0.0:
		cam_a = target_a
		cam_y = e.py + 2.0
	else:
		cam_a += wrapf(target_a - cam_a, -PI, PI) * minf(1.0, dt * 5.0)
		cam_y = lerpf(cam_y, e.py + 2.0, minf(1.0, dt * 3.0))
	var dir := Vector3(cos(cam_a), 0, sin(cam_a))
	cam.position = dir * 18.5 + Vector3(0, cam_y + 4.5, 0)
	cam.look_at(dir * Tower.R_PATH + Vector3(0, cam_y + 0.5, 0), Vector3.UP)
	sun.position = cam.position

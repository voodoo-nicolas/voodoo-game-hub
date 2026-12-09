extends Node3D

## Ball Climb Reloaded: the castle tower, its ledges, coins, the flag, the ball and the
## camera (owner's picture, 2026-12-02: a stone tower in a starry purple sky, glowing
## crystal spikes, green slime pads, wooden planks, a golden flag at the top).
## Reads a bouncy_ball_climb.gd engine each frame; builds meshes once per level.
## Skull mode: a black tower under a red moon, bone ledges, blood spikes, a skull ball.

const Climb = preload("res://scripts/games/bouncy_ball/bouncy_ball_climb.gd")
const R_TOWER := 3.0
const R_IN := 2.95
const R_OUT := 4.5
const THICK := 0.38

var engine
var level_root: Node3D
var ledge_nodes: Array = []
var coin_nodes: Array = []
var ball: Node3D
var ball_body: MeshInstance3D
var ball_band: MeshInstance3D
var skull_eyes: Node3D
var cam: Camera3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var cam_a := 0.0
var cam_y := 0.0
var voodoo := false
var squash := 0.0
var ball_a := Color("ff3b3b")
var ball_b := Color("ffffff")
var mats := {}
var saw_nodes: Array = []            # [holder, spinner, saw dict]
var cloud_nodes: Array = []          # [pivot, ledge]

## One look per world of 10 levels (Classic skin; Skull keeps its black tower).
const THEMES := [
	{"name": "Twilight Keep", "sky": ["120a35", "6a3fb0"], "tower": "5c5e9e", "band": "3a3c78", "ledge": "6f86d8", "edge": "9fb8ff", "win": "38e0ff"},
	{"name": "Emerald Spire", "sky": ["06261a", "2f9a6a"], "tower": "4f7a5a", "band": "2f4f38", "ledge": "7fd08a", "edge": "c8ffb0", "win": "b0ff6a"},
	{"name": "Ember Fort", "sky": ["2a0806", "c0441a"], "tower": "7a4a3a", "band": "4a2a20", "ledge": "e08a4a", "edge": "ffd0a0", "win": "ffb020"},
	{"name": "Frost Tower", "sky": ["0a1a3a", "7ac8ff"], "tower": "a8c0dc", "band": "6a88b0", "ledge": "dff4ff", "edge": "ffffff", "win": "6af0ff"},
	{"name": "Desert Minaret", "sky": ["3a1a06", "f0a040"], "tower": "c8a06a", "band": "8a6a3a", "ledge": "f0d090", "edge": "fff0c0", "win": "ff7a20"},
	{"name": "Storm Peak", "sky": ["101418", "5a6a7a"], "tower": "5a6068", "band": "33383e", "ledge": "9aa8b8", "edge": "e0e8f0", "win": "f0f060"},
	{"name": "Candy Castle", "sky": ["3a0a30", "ff8ac8"], "tower": "e08ab8", "band": "a8508a", "ledge": "ffc0e0", "edge": "ffffff", "win": "8af0ff"},
	{"name": "Clockwork Tower", "sky": ["14100a", "8a6a2a"], "tower": "6a5a40", "band": "3a3020", "ledge": "c8a050", "edge": "ffe08a", "win": "ffcc40"},
	{"name": "Crystal Cave", "sky": ["080a2a", "3a4ac8"], "tower": "3a3a7a", "band": "22224a", "ledge": "8a9aff", "edge": "d0d8ff", "win": "ff6aff"},
	{"name": "Golden Summit", "sky": ["2a1406", "ffcc66"], "tower": "b89050", "band": "7a5a2a", "ledge": "ffe08a", "edge": "fff8d8", "win": "ffffff"},
]

static func theme_of(lv: int) -> Dictionary:
	return THEMES[Climb.world_of(lv) % THEMES.size()]

func setup(e) -> void:
	engine = e
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.7
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 35, 0)
	light.light_energy = 1.1
	add_child(light)
	cam = Camera3D.new()
	cam.fov = 62
	cam.current = true
	add_child(cam)
	ball = Node3D.new()
	add_child(ball)
	ball_body = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = Climb.BALL_R
	sm.height = Climb.BALL_R * 2.0
	ball_body.mesh = sm
	ball.add_child(ball_body)
	ball_band = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = Climb.BALL_R * 0.93
	tm.outer_radius = Climb.BALL_R * 1.04
	ball_band.mesh = tm
	ball_body.add_child(ball_band)
	skull_eyes = Node3D.new()
	ball_body.add_child(skull_eyes)
	var eye_m := _mat(Color("0a0006"), 0.9, Color("ff2030") * 0.6)
	for k in 2:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = Climb.BALL_R * 0.26
		em.height = Climb.BALL_R * 0.52
		eye.mesh = em
		eye.material_override = eye_m
		eye.position = Vector3((k - 0.5) * Climb.BALL_R * 0.75, Climb.BALL_R * 0.15, Climb.BALL_R * 0.78)
		skull_eyes.add_child(eye)
	var nose := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.06, 0.08, 0.06)
	nose.mesh = nm
	nose.material_override = eye_m
	nose.position = Vector3(0, -Climb.BALL_R * 0.2, Climb.BALL_R * 0.9)
	skull_eyes.add_child(nose)
	_add_scenery()
	set_voodoo(false)

func _mat(c: Color, rough := 0.8, emit := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
	return m

func set_voodoo(on: bool) -> void:
	voodoo = on
	sky_mat.sky_top_color = Color("120a35") if not on else Color("050003")
	sky_mat.sky_horizon_color = Color("6a3fb0") if not on else Color("4a0812")
	sky_mat.ground_horizon_color = Color("5a3a9a") if not on else Color("2a0408")
	sky_mat.ground_bottom_color = Color("1a1040") if not on else Color("050003")
	env.fog_light_color = Color("4a3080") if not on else Color("200208")
	env.ambient_light_color = Color("b8a8ff") if not on else Color("ff6a6a")
	mats["tower"] = _mat(Color("5c5e9e") if not on else Color("1c1820"), 0.9)
	mats["band"] = _mat(Color("3a3c78") if not on else Color("0c0a10"), 0.9)
	mats["window"] = _mat(Color("1a1440"), 0.6, Color("38e0ff") * 0.5) if not on else _mat(Color("100004"), 0.6, Color("ff3020") * 1.2)
	mats["wood"] = _mat(Color("6a4a8a"), 0.8) if not on else _mat(Color("3a3530"), 0.9)
	mats[Climb.NORMAL] = _mat(Color("6f86d8") if not on else Color("d8cfb8"), 0.8)
	mats["edge"] = _mat(Color("9fb8ff") if not on else Color("f0e8d0"), 0.7)
	mats[Climb.SPIKE] = _mat(Color("8fe8ff"), 0.2, Color("5fd8ff") * 1.6) if not on else _mat(Color("8a0010"), 0.3, Color("ff1020") * 1.8)
	mats[Climb.CRUMBLE] = _mat(Color("9a6a40"), 0.9) if not on else _mat(Color("4a3a2a"), 0.95)
	mats[Climb.MOVING] = _mat(Color("ffcc33"), 0.5, Color("ff9a00") * 0.3) if not on else _mat(Color("6a5a70"), 0.5)
	mats[Climb.BOUNCE] = _mat(Color("49ff6a"), 0.3, Color("2aff50") * 1.4) if not on else _mat(Color("9aff2a"), 0.3, Color("6aff00") * 1.4)
	mats[Climb.GOAL] = _mat(Color("ffd23d"), 0.35, Color("ffb43c") * 0.6)
	mats["coin"] = _mat(Color("ffd23d"), 0.3, Color("ffb000") * 0.9)
	mats["flag"] = _mat(Color("ff3b6b"), 0.6, Color("ff3b6b") * 0.4) if not on else _mat(Color("101010"), 0.6)
	mats["star"] = _mat(Color.WHITE, 1.0, Color("ffffff") * 3.0) if not on else _mat(Color.WHITE, 1.0, Color("ff8080") * 2.0)
	mats["cloud"] = _mat(Color("8a7ad8"), 1.0, Color("5a4aa8") * 0.3) if not on else _mat(Color("2a0a10"), 1.0)
	mats["moon"] = _mat(Color("ff3020"), 1.0, Color("ff2010") * 2.5)
	skull_eyes.visible = on
	ball_band.visible = not on
	mats[Climb.ICE] = _mat(Color("c8f4ff"), 0.05, Color("8ae8ff") * 0.35) if not on else _mat(Color("9ab0c0"), 0.05)
	mats[Climb.CLOUD] = _mat(Color("ffffff"), 1.0, Color("ffffff") * 0.25) if not on else _mat(Color("6a5060"), 1.0)
	mats["saw"] = _mat(Color("d8dce4"), 0.2, Color("ffffff") * 0.1) if not on else _mat(Color("b01020"), 0.3, Color("ff1020") * 0.8)
	_apply_ball_mats()
	if engine:
		rebuild()
	else:
		_apply_scenery()

## The world's colours over the Classic look (Skull keeps its own).
func _apply_theme() -> void:
	if voodoo:
		return
	var t: Dictionary = theme_of(int(engine.level))
	var top := Color(t.sky[0])
	var hor := Color(t.sky[1])
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor.darkened(0.15)
	sky_mat.ground_bottom_color = top
	env.fog_light_color = hor.darkened(0.3)
	env.ambient_light_color = hor.lightened(0.5)
	mats["tower"] = _mat(Color(t.tower), 0.9)
	mats["band"] = _mat(Color(t.band), 0.9)
	mats["window"] = _mat(Color(t.band).darkened(0.5), 0.6, Color(t.win) * 0.6)
	mats[Climb.NORMAL] = _mat(Color(t.ledge), 0.8)
	mats["edge"] = _mat(Color(t.edge), 0.7)
	mats["cloud"] = _mat(hor, 1.0, hor * 0.3)

func _apply_scenery() -> void:
	if $Scenery:
		for c in $Scenery.get_children():
			var m: String = c.get_meta("mat", "")
			if m != "" and c is MeshInstance3D:
				c.material_override = mats[m]
			if c.has_meta("skull_only"):
				c.visible = voodoo

func set_ball_colors(a: Color, b: Color) -> void:
	ball_a = a
	ball_b = b
	_apply_ball_mats()

func _apply_ball_mats() -> void:
	if voodoo:
		ball_body.material_override = _mat(Color("efe6d0"), 0.6, Color("ffffff") * 0.08)
	else:
		ball_body.material_override = _mat(ball_a, 0.35, ball_a * 0.12)
		ball_band.material_override = _mat(ball_b, 0.4)

## Stars, purple clouds and floating islands far away (one draw call each kind is plenty).
func _add_scenery() -> void:
	var sc := Node3D.new()
	sc.name = "Scenery"
	add_child(sc)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var star := SphereMesh.new()
	star.radius = 0.12
	star.height = 0.24
	star.radial_segments = 6
	star.rings = 3
	mm.mesh = star
	mm.instance_count = 260
	for i in mm.instance_count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(45.0, 70.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 2.0)), Vector3(cos(a) * r, rng.randf_range(-10.0, 120.0), sin(a) * r)))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	stars.set_meta("mat", "star")
	sc.add_child(stars)
	for i in 14:
		var cl := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = rng.randf_range(3.0, 6.0)
		cm.height = cm.radius
		cl.mesh = cm
		var a2 := rng.randf() * TAU
		cl.position = Vector3(cos(a2) * 32.0, rng.randf_range(-6.0, 60.0), sin(a2) * 32.0)
		cl.scale = Vector3(2.2, 0.6, 1.2)
		cl.set_meta("mat", "cloud")
		sc.add_child(cl)
	for i in 5:
		var isl := MeshInstance3D.new()
		var im := CylinderMesh.new()
		im.top_radius = rng.randf_range(1.5, 3.0)
		im.bottom_radius = 0.2
		im.height = im.top_radius * 1.6
		im.radial_segments = 7
		isl.mesh = im
		var a3 := rng.randf() * TAU
		isl.position = Vector3(cos(a3) * 24.0, rng.randf_range(-2.0, 40.0), sin(a3) * 24.0)
		isl.set_meta("mat", "band")
		sc.add_child(isl)
	var moon := MeshInstance3D.new()
	var mo := SphereMesh.new()
	mo.radius = 5.0
	mo.height = 10.0
	moon.mesh = mo
	moon.position = Vector3(-30, 40, -40)
	moon.set_meta("mat", "moon")
	moon.set_meta("skull_only", true)
	sc.add_child(moon)

## The tower and this level's ledges, coins and flag.
func rebuild() -> void:
	if level_root:
		level_root.queue_free()
	level_root = Node3D.new()
	add_child(level_root)
	ledge_nodes.clear()
	coin_nodes.clear()
	saw_nodes.clear()
	cloud_nodes.clear()
	_apply_theme()
	_apply_scenery()
	var top: float = engine.goal_y + 6.0
	var tower := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R_TOWER
	cm.bottom_radius = R_TOWER
	cm.height = top + 30.0
	cm.radial_segments = 24
	tower.mesh = cm
	tower.material_override = mats["tower"]
	tower.position.y = (top + 30.0) / 2.0 - 30.0
	level_root.add_child(tower)
	# Stone bands, glowing windows, battlements at the top.
	var band := CylinderMesh.new()
	band.top_radius = R_TOWER + 0.08
	band.bottom_radius = R_TOWER + 0.08
	band.height = 0.22
	band.radial_segments = 24
	var y := -2.0
	while y < top:
		var b := MeshInstance3D.new()
		b.mesh = band
		b.material_override = mats["band"]
		b.position.y = y
		level_root.add_child(b)
		y += 2.4
	var rng := RandomNumberGenerator.new()
	rng.seed = engine.level
	var win := BoxMesh.new()
	win.size = Vector3(0.5, 0.9, 0.2)
	var wy := 1.2
	while wy < top:
		var a := rng.randf() * TAU
		var w := MeshInstance3D.new()
		w.mesh = win
		w.material_override = mats["window"]
		w.position = Vector3(cos(a) * R_TOWER, wy, sin(a) * R_TOWER)
		w.rotation.y = -a + PI / 2.0
		level_root.add_child(w)
		wy += 1.1
	var merlon := BoxMesh.new()
	merlon.size = Vector3(0.8, 0.8, 0.6)
	for k in 12:
		var a4 := TAU * k / 12.0
		var m := MeshInstance3D.new()
		m.mesh = merlon
		m.material_override = mats["tower"]
		m.position = Vector3(cos(a4) * (R_TOWER - 0.2), top + 0.4, sin(a4) * (R_TOWER - 0.2))
		m.rotation.y = -a4
		level_root.add_child(m)
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.22
	coin_mesh.bottom_radius = 0.22
	coin_mesh.height = 0.06
	coin_mesh.radial_segments = 14
	for l in engine.ledges:
		var piv := Node3D.new()
		level_root.add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = _slab(float(l.w) / Climb.R_PATH, int(l.kind))
		mi.material_override = mats[int(l.kind)] if l.kind != Climb.NORMAL or l.w < Climb.CIRC else mats["band"]
		piv.add_child(mi)
		mi.position.y = float(l.y)
		if l.kind == Climb.SPIKE:
			_spikes(piv, float(l.w) / Climb.R_PATH, float(l.y))
		elif l.kind == Climb.GOAL:
			_flag(piv, float(l.y))
		piv.rotation.y = -float(l.s) / Climb.R_PATH
		ledge_nodes.append(piv)
		if l.kind == Climb.CLOUD:
			cloud_nodes.append([piv, l])
		if l.coin:
			var c := MeshInstance3D.new()
			c.mesh = coin_mesh
			c.material_override = mats["coin"]
			c.rotation.x = PI / 2.0
			var holder := Node3D.new()
			holder.add_child(c)
			piv.add_child(holder)
			holder.position = Vector3(Climb.R_PATH, float(l.y) + 0.7, 0)
			coin_nodes.append([holder, l])
	for sw in engine.saws:
		_saw(sw)
	_sync(0.0, true)

## A saw blade standing on its ledge, facing out from the tower.
func _saw(sw: Dictionary) -> void:
	var holder := Node3D.new()
	level_root.add_child(holder)
	var spinner := Node3D.new()
	holder.add_child(spinner)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = Climb.SAW_R
	dm.bottom_radius = Climb.SAW_R
	dm.height = 0.08
	dm.radial_segments = 16
	disc.mesh = dm
	disc.material_override = mats["saw"]
	disc.rotation.z = PI / 2.0
	spinner.add_child(disc)
	var tooth := BoxMesh.new()
	tooth.size = Vector3(0.06, 0.16, 0.16)
	for k in 10:
		var a := TAU * k / 10.0
		var t := MeshInstance3D.new()
		t.mesh = tooth
		t.material_override = mats[Climb.SPIKE]
		t.position = Vector3(0, cos(a), sin(a)) * (Climb.SAW_R + 0.04)
		t.rotation.x = a + PI / 4.0
		spinner.add_child(t)
	saw_nodes.append([holder, spinner, sw])

## A curved slab from angle -half..half, from R_IN to R_OUT, top at y=0.
func _slab(arc: float, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(2, int(ceil(arc / 0.15)))
	var half := arc / 2.0
	var th := THICK if kind != Climb.CRUMBLE else THICK * 0.6
	for i in n:
		var a0 := -half + arc * i / n
		var a1 := -half + arc * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var up := Vector3(0, 0, 0)
		var dn := Vector3(0, -th, 0)
		_quad(st, d0 * R_IN + up, d1 * R_IN + up, d1 * R_OUT + up, d0 * R_OUT + up)
		_quad(st, d0 * R_OUT + up, d1 * R_OUT + up, d1 * R_OUT + dn, d0 * R_OUT + dn)
		_quad(st, d0 * R_OUT + dn, d1 * R_OUT + dn, d1 * R_IN + dn, d0 * R_IN + dn)
	if arc < TAU - 0.01:
		for e in [-half, half]:
			var d := Vector3(cos(e), 0, sin(e))
			var dn2 := Vector3(0, -th, 0)
			if e < 0:
				_quad(st, d * R_IN, d * R_OUT, d * R_OUT + dn2, d * R_IN + dn2)
			else:
				_quad(st, d * R_OUT, d * R_IN, d * R_IN + dn2, d * R_OUT + dn2)
	st.generate_normals()
	return st.commit()

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func _spikes(piv: Node3D, arc: float, ly: float) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.6
	cone.radial_segments = 6
	var n := 4
	for i in n:
		for r in [3.4, 4.05]:
			var a := -arc / 2.0 + arc * (i + 0.5) / n
			var sp := MeshInstance3D.new()
			sp.mesh = cone
			sp.material_override = mats[Climb.SPIKE]
			sp.position = Vector3(cos(a) * r, ly + 0.3, sin(a) * r)
			piv.add_child(sp)

func _flag(piv: Node3D, ly: float) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.05
	pm.bottom_radius = 0.05
	pm.height = 2.2
	pole.mesh = pm
	pole.material_override = mats["edge"]
	pole.position = Vector3(4.1, ly + 1.1, 0)
	piv.add_child(pole)
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.05, 0.6, 0.9)
	fl.mesh = fm
	fl.material_override = mats["flag"]
	fl.position = Vector3(4.1, ly + 1.85, 0.47)
	piv.add_child(fl)

func bump() -> void:
	squash = 0.18

func _process(delta: float) -> void:
	if engine and level_root:
		_sync(delta, false)

func _sync(delta: float, snap: bool) -> void:
	squash = maxf(0.0, squash - delta)
	for i in ledge_nodes.size():
		var l: Dictionary = engine.ledges[i]
		var piv: Node3D = ledge_nodes[i]
		piv.rotation.y = -float(l.s) / Climb.R_PATH
		piv.visible = not l.gone and absf(float(l.y) - engine.y) < 26.0
		if l.t >= 0.0 and not l.gone:
			piv.position = Vector3(sin(engine.clock * 60.0) * 0.04, -float(l.t) * 0.3, 0)
		else:
			piv.position = Vector3.ZERO
	for sn in saw_nodes:
		var sw: Dictionary = sn[2]
		var sa: float = float(sw.s) / Climb.R_PATH
		var holder: Node3D = sn[0]
		holder.position = Vector3(cos(sa) * Climb.R_PATH, float(sw.y), sin(sa) * Climb.R_PATH)
		holder.rotation.y = -sa
		holder.visible = absf(float(sw.y) - engine.y) < 26.0
		(sn[1] as Node3D).rotation.x = engine.clock * 9.0
	# Clouds: solid, then blink, then gone for a moment.
	for cl in cloud_nodes:
		var l: Dictionary = cl[1]
		var ph := fposmod(engine.clock + float(l.ph), Climb.CLOUD_CYCLE)
		var p: Node3D = cl[0]
		if ph >= Climb.CLOUD_SOLID:
			p.visible = false
		elif ph > Climb.CLOUD_SOLID - 0.6:
			p.visible = p.visible and fmod(engine.clock, 0.2) < 0.12
	for cn in coin_nodes:
		var holder: Node3D = cn[0]
		holder.visible = not cn[1].got
		holder.rotation.y = engine.clock * 3.0
	var a: float = engine.s / Climb.R_PATH
	var bp := Vector3(cos(a) * Climb.R_PATH, engine.y, sin(a) * Climb.R_PATH)
	ball.position = bp
	# Face outward; roll around the tangent.
	ball.rotation = Vector3(0, -a + PI / 2.0, 0)
	ball_body.rotation = Vector3(0, 0, 0) if voodoo else Vector3(0, 0, engine.rolled / Climb.BALL_R)  # was -rolled: rolled backwards (owner 2026-12-04)
	if voodoo:
		ball_body.rotation.y = clampf(-engine.vs * 0.15, -0.7, 0.7)
	var q := squash / 0.18
	ball_body.scale = Vector3(1.0 + q * 0.25, 1.0 - q * 0.3, 1.0 + q * 0.25)
	ball.visible = engine.hurt_t <= 0.0 or fmod(engine.clock, 0.16) < 0.1
	# Camera: outside the tower, swinging round with the ball, a little above it.
	if snap:
		cam_a = a
		cam_y = engine.y
	else:
		cam_a += Climb.wrap_d(engine.s, cam_a * Climb.R_PATH) / Climb.R_PATH * minf(1.0, delta * 4.0)
		cam_y = lerpf(cam_y, engine.y, minf(1.0, delta * 4.0))
	var cr := Climb.R_PATH + 12.5
	cam.position = Vector3(cos(cam_a) * cr, cam_y + 5.0, sin(cam_a) * cr)
	cam.look_at(Vector3(cos(cam_a) * 1.2, cam_y + 0.9, sin(cam_a) * 1.2), Vector3.UP)

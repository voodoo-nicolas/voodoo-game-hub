extends Node3D

## Mini Golf 3D world: one hole at a time, floating over a sea of clouds.
## Every hole is built in code from a small piece kit (floor_rect, ramp, bumper,
## windmill, spinner, slider, loop, booster, sand, pond); all art is generated
## here too (toon shading + ink outlines). Lives in a SubViewport of
## mini_golf_3d_game.gd, which owns the HUD, the Landing kit and saving.
## Hub physics is Godot Physics: the game runs it at 240 ticks while playing
## (set and restored by the game), which keeps the ball on the loop's curve.

signal changed            # strokes / power / rest state moved
signal holed(strokes: int)
signal message(text: String)
signal bump(kind: String, strength: float)   # the ball knocked into something (sounds live in the game script)


const BALL_R := 0.08
const MAX_POWER := 11.0         # m/s at full pull
const AIM_PX_PER_RAD := 260.0  # one-finger drag: sideways turns the camera (and the aim)
const PITCH_PX_PER_RAD := 400.0 # up/down tilts it
const PITCH_MIN := 0.12
const PITCH_MAX := 1.25
const CAM_DIST := 2.65
const FADE := 0.8               # see-through amount for scenery between camera and ball
const STOP_SPEED := 0.1
const CUP_R := 0.14
const W := 3.0                  # standard fairway width
const TH := 0.3                 # floor thickness
const WH := 0.28                # wall height
const WT := 0.18                # wall thickness
const AIM_DOTS := 9
const BOOST_ACCEL := 45.0       # m/s2: how hard a boost pad pushes
const RIDE_V0 := 7.4            # m/s into a loop after a firm putt (a soft one: 5.8)
## The backdrop of each course, by day and by moonlight (Voodoo skin): the sky from the top down to
## the horizon, the sea far below the islands, the haze. Owner 2026-12-23: "too much white, we need a
## different colour on the ground / sky": the white cloud floor is now a turquoise sea, the pale
## pink sky a clear blue one; the white cloud puffs stay as accents.
const THEMES := [
	{"top": "#2a7fe0", "horizon": "#8fd8f0", "sea": "#149fb4", "sea2": "#3cc6cf", "fog": "#a8e2f0",
		"n_top": "#120a2e", "n_horizon": "#5a2a7a", "n_sea": "#1a1444", "n_sea2": "#33287a", "n_fog": "#3a2060"},
	# Pirate Cove: a sunset over a deep blue sea, peach clouds
	{"top": "#3d3a9a", "horizon": "#ff8f4f", "sea": "#1f5f8f", "sea2": "#3f8fb8", "fog": "#f2a274",
		"n_top": "#060a20", "n_horizon": "#1f3a5a", "n_sea": "#0a1c33", "n_sea2": "#17365a", "n_fog": "#16304a",
		"cloud": "#ffd9c2", "clouds": 12, "grass": ["#4fc48a", "#43b27c"], "rock": "#c9a36b"},
]
const CANDY := [Color("#ff6fa8"), Color("#ffb347"), Color("#9b7bff"), Color("#4fc3f7"), Color("#ff7a5c"), Color("#c06cff")]
const COVE := [Color("#c8553d"), Color("#e0a53a"), Color("#2f8f9d"), Color("#a9713f"), Color("#d9763a"), Color("#3f6fb5")]   # course 2's walls

var hole_i := 0
var course_i := 0               # which course (mini_golf_3d_engine.gd COURSES); picks the holes and the backdrop
var sea_mesh: MeshInstance3D    # the sea under the islands (rebuilt with each hole)
var tee := Vector3.ZERO
var tee_yaw := PI
var cup := Vector3.ZERO
var min_y := 0.0
var bx0 := 1e9   # bounds of the course floors (decorations go outside them)
var bx1 := -1e9
var bz0 := 1e9
var bz1 := -1e9
var course: Node3D
var movers: Array = []
var sands: Array = []           # [[Rect2 on x/z, floor y]]
var ponds: Array = []
var boosts: Array = []          # [[Rect2, y, dir, speed]]
var loops: Array = []           # loop-de-loops: {pad: Rect2, x, z, y, r, shift, half, out_min, out_max}
var ride := {}                  # the ball is being carried round a loop (see _ride), or by a cannon / tunnel (_ride_spot)
var tides: Array = []           # [[Rect2, y, dir, accel]]: currents that push the ball sideways
var spots: Array = []           # cannons and tunnels (see cannon(), tunnel())
var water_mats: Array = []
var wall_col := Color.WHITE
var occluders: Array = []       # course meshes that fade when they hide the ball
var occ_boxes: Array = []       # their world boxes, worked out once per hole (null = moving piece, measured live)
var floors: Array = []          # [[Rect2 on x/z, y]] of the flat floors (daisies, the tee sign, the cup posts)
var bare := false               # the putt simulator sets it: no scenery, sea or sky pieces (much faster to step)
var way_pts: Array = []         # points a sensible putt passes on the way to the cup (tools/sim_mini_golf_3d.gd plays them)
var _deco := false              # scenery being built: no shadows (it floats far outside the fairway)
var _no_occ := false            # sky pieces being built: never between the camera and the ball
var sky_root: Node3D            # sun, moon and stars: moved to each hole, switched by the skin
var sky_sun: Node3D
var sky_moon: Node3D
var sky_rays: Node3D
var sky_stars: Array = []       # two MultiMeshInstance3D that twinkle out of step
var night := false

var ball: RigidBody3D
var cam: Camera3D
var aim_yaw := PI
var strokes := 0
var still_time := 0.0
var last_rest := Vector3.ZERO
var ball_mat: StandardMaterial3D   # its colour: ⚙ Options (subscribers)
var before_putt := {}           # for the ↩ Mulligan help
var dragging := false
var drag_last := Vector2.ZERO
var cam_pitch := 0.51
var power := 0.5                # chosen on the HUD slider; HIT putts
var faded: Array = []           # meshes made see-through this frame
var sunk := false
var time := 0.0
var aim_arrow: Node3D          # the aim guide: dots marching out from the ball + an arrowhead
var aim_dots: Array = []
var aim_head: MeshInstance3D
var aim_mat: StandardMaterial3D
var trail: CPUParticles3D       # a short white streak behind a rolling ball
var beacon: MeshInstance3D      # a soft light pillar over the cup (rebuilt with each hole)
var beacon_mat: StandardMaterial3D
var mats := {}
var sink_tw: Tween
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial

func _ready() -> void:
	_build_world()
	_build_ball()
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	cam.current = true

# =====================================================================
# Art: toon materials with an ink outline pass
# =====================================================================
func _outline() -> StandardMaterial3D:
	if mats.has("_outline"):
		return mats["_outline"]
	var o := StandardMaterial3D.new()
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.albedo_color = Color("#2a1e3a")
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = 0.025
	mats["_outline"] = o
	return o

func _toon(col: Color, outline := true, tex: Texture2D = null) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [col.to_html(), outline, tex]
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.6
	m.rim_enabled = true
	m.rim = 0.35
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	if outline:
		m.next_pass = _outline()
	mats[key] = m
	return m

func _stripe_tex(a: Color, b: Color, bands: int) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var c := a if int(x * bands / 64.0) % 2 == 0 else b
			if (x * 37 + y * 91) % 23 == 0:
				c = c.lightened(0.15)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _grass() -> StandardMaterial3D:
	if not mats.has("grass"):
		#mats["grass"] = _toon(Color.WHITE, true, _stripe_tex(Color("#5fd35f"), Color("#4cbf55"), 4))
		var gc: Array = (THEMES[course_i % THEMES.size()] as Dictionary).get("grass", ["#5fd35f", "#4cbf55"])   # each course its own turf
		mats["grass"] = _toon(Color.WHITE, true, _stripe_tex(Color(gc[0]), Color(gc[1]), 4))
	return mats["grass"]

func _mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	(parent if parent else course).add_child(mi)
	if _deco or _no_occ:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mat != mats.get("grass") and not (mesh is PlaneMesh) and not _no_occ:
		occluders.append(mi)
	return mi

## A flat colour that ignores the light (and the fog when `fogless`): sky pieces, lit windows.
func _flat(col: Color, fogless := false) -> StandardMaterial3D:
	var key := "flat|%s|%s" % [col.to_html(), fogless]
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.disable_fog = fogless
		if col.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[key] = m
	return mats[key]

## Candy stripes, one material per colour pair (a new texture per call made every pole its own material).
func _stripes(a: Color, b: Color, bands: int, outline := true) -> StandardMaterial3D:
	var key := "stripes|%s|%s|%d|%s" % [a.to_html(), b.to_html(), bands, outline]
	if not mats.has(key):
		mats[key] = _toon(Color.WHITE, outline, _stripe_tex(a, b, bands))
	return mats[key]

## A thin rod from a to b (strings, canes), in `parent`'s space.
func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var s := _mesh(_cyl(r, r, d.length(), 5), mat, (a + b) * 0.5, parent)
	var n := d.normalized()
	if absf(n.dot(Vector3.UP)) < 0.999:
		s.quaternion = Quaternion(Vector3.UP, n)

## A fat five-point star (foil balloons, wands, the loop's prize).
func _star_mesh() -> ArrayMesh:
	if mats.has("_star"):
		return mats["_star"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for k in 10:
		var a := k * TAU / 10.0 + PI / 2.0
		var r := 1.0 if k % 2 == 0 else 0.46
		pts.append(Vector3(cos(a) * r, sin(a) * r, 0))
	for k in 10:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % 10]
		for sz in [1.0, -1.0]:
			var tip := Vector3(0, 0, 0.3 * sz)
			var n := (b - a).cross(tip - a).normalized()
			if n.dot((a + b) * 0.5 + tip) < 0.0:
				n = -n
			st.set_normal(n)
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(tip)
	mats["_star"] = st.commit()
	return mats["_star"]

func _star_mat(col: Color) -> StandardMaterial3D:
	var key := "star|" + col.to_html()
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.35
		mats[key] = m
	return mats[key]

## A soft four-point sparkle, drawn here (the night sky's stars).
func _spark_tex() -> ImageTexture:
	if mats.has("_spark"):
		return mats["_spark"]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var dx := absf(x - 15.5) / 15.5
			var dy := absf(y - 15.5) / 15.5
			var a := clampf((1.0 - dx) * (1.0 - dy) - dx * dy * 6.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	mats["_spark"] = ImageTexture.create_from_image(img)
	return mats["_spark"]

func _box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _cyl(r_top: float, r_bot: float, h: float, segs := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	return c

func _sphere(r: float, hemi := false) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r if hemi else r * 2
	s.is_hemisphere = hemi
	s.radial_segments = 20
	s.rings = 10
	return s

func _build_world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.008
	env.adjustment_enabled = true   # a touch more candy: saturation + contrast
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.05
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	# one shadow map instead of four (the default drew every piece four times: 9 -> 13 fps on a UHD 600)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	_build_sky()
	set_skin("classic")

## Sky pieces that stay for the whole game: a sun with a face (Classic), a moon and
## twinkling stars (Voodoo). Unlit and fog-free, far behind the hole.
func _build_sky() -> void:
	_no_occ = true
	sky_root = Node3D.new()
	add_child(sky_root)
	sky_sun = Node3D.new()
	sky_root.add_child(sky_sun)
	_mesh(_sphere(4.0), _flat(Color("#fff2a0"), true), Vector3.ZERO, sky_sun)
	sky_rays = Node3D.new()
	sky_sun.add_child(sky_rays)
	for k in 12:
		var a := k * TAU / 12.0
		var pm := PrismMesh.new()
		pm.size = Vector3(1.5, 2.4 if k % 2 == 0 else 1.5, 0.2)
		var ray := _mesh(pm, _flat(Color("#ffd95a"), true), Vector3(cos(a), sin(a), 0) * 5.6, sky_rays)
		ray.rotation.z = a - PI / 2.0
	for sx in [-1.0, 1.0]:  # a sleepy cartoon face, on the side that looks at the course (-z after look_at)
		_mesh(_sphere(0.42), _flat(Color("#5a3a1e"), true), Vector3(sx * 1.3, 0.6, -3.7), sky_sun)
		_mesh(_sphere(0.7), _flat(Color("#ffb38a"), true), Vector3(sx * 2.2, -0.6, -3.1), sky_sun)
	var smile := _mesh(_cyl(0.9, 0.9, 0.3, 16), _flat(Color("#5a3a1e"), true), Vector3(0, -0.9, -3.75), sky_sun)
	smile.rotation.x = PI / 2.0
	smile.scale = Vector3(1, 1, 0.45)
	sky_moon = Node3D.new()
	sky_root.add_child(sky_moon)
	_mesh(_sphere(3.2), _flat(Color("#f4f0ff"), true), Vector3.ZERO, sky_moon)
	for c in [Vector3(-1.1, 0.9, -2.8), Vector3(0.9, -0.4, -3.0), Vector3(0.2, 1.6, -2.7), Vector3(-0.6, -1.5, -2.7)]:
		var cr := _mesh(_sphere(0.55 + absf(c.x) * 0.2), _flat(Color("#cfc6ee"), true), c, sky_moon)
		cr.scale = Vector3(1, 1, 0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for grp in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		mm.mesh = q
		mm.instance_count = 70
		for k in 70:
			var az := rng.randf() * TAU
			var el := rng.randf_range(0.12, 1.35)
			var pos := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el)) * 80.0
			mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.7, 2.2)), pos))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = _spark_tex()
		m.disable_fog = true
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_root.add_child(mi)
		sky_stars.append(mi)
	_no_occ = false

func _place_sky(center: Vector3) -> void:
	sky_root.position = center
	var at := Vector3(-10, 11, -58)   # low over the far end, beside the rainbow: in view from the tee
	sky_sun.position = at
	sky_moon.position = at
	sky_sun.look_at(center + Vector3(0, 2, 0), Vector3.UP)
	sky_moon.look_at(center + Vector3(0, 2, 0), Vector3.UP)

## Classic: a sunny pastel sky. Voodoo: the same course by moonlight.
func set_skin(skin: String) -> void:
	night = skin == "voodoo"
	if sky_sun:
		sky_sun.visible = not night
		sky_moon.visible = night
		for st in sky_stars:
			(st as Node3D).visible = night
	#sky_mat.sky_top_color = Color("#120a2e") if night else Color("#6fb6ff")
	#sky_mat.sky_horizon_color = Color("#5a2a7a") if night else Color("#ffd9f0")
	#sky_mat.ground_bottom_color = Color("#2a1840") if night else Color("#ffffff")
	#env.fog_light_color = Color("#3a2060") if night else Color("#ffe6f5")
	var th: Dictionary = THEMES[course_i % THEMES.size()]
	var pre := "n_" if night else ""
	sky_mat.sky_top_color = Color(th[pre + "top"])
	sky_mat.sky_horizon_color = Color(th[pre + "horizon"])
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color(th[pre + "sea"])   # below the far edge of the sea: the same colour, no seam
	env.ambient_light_energy = 0.55 if night else 0.9
	env.fog_light_color = Color(th[pre + "fog"])
	if is_instance_valid(sea_mesh):
		sea_mesh.material_override = _sea_mat()
	sun.light_color = Color("#a9b8ff") if night else Color("#fff4dc")
	sun.light_energy = 0.6 if night else 1.0

## The sea far below: two shades in slow rolling bands (drawn here, tiled, drifting), unlit so the
## islands' shadows never land on it. One material per course and time of day.
func _sea_mat() -> StandardMaterial3D:
	var th: Dictionary = THEMES[course_i % THEMES.size()]
	var pre := "n_" if night else ""
	var key := "sea|%d|%s" % [course_i % THEMES.size(), night]
	if mats.has(key):
		return mats[key]
	var a := Color(th[pre + "sea"])
	var b := Color(th[pre + "sea2"])
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v := 0.5 + 0.5 * sin(y / 64.0 * TAU * 3.0 + sin(x / 64.0 * TAU) * 1.3)
			img.set_pixel(x, y, a.lerp(b, smoothstep(0.6, 0.95, v)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(26, 26, 1)
	mats[key] = m
	return m

func _cloud_sea(center: Vector3) -> void:
	_deco = true
	var pm := PlaneMesh.new()
	#pm.size = Vector2(160, 160)
	#_mesh(pm, _toon(Color("#ffffff"), false), Vector3(center.x, min_y - 4.0, center.z))
	pm.size = Vector2(240, 240)
	sea_mesh = _mesh(pm, _sea_mat(), Vector3(center.x, min_y - 4.0, center.z))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234 + hole_i
	#var cm := _toon(Color("#fdf7ff"), true)
	var th: Dictionary = THEMES[course_i % THEMES.size()]
	var cm := _toon(Color(th.get("cloud", "#fdf7ff")), true)
	# keep clear of the course and the camera behind the tee: from inside a cloud the
	# view was a white blur with its ink shell (2026-12-13)
	var keep := Rect2(bx0 - 3.5, bz0 - 3.5, bx1 - bx0 + 7.0, bz1 - bz0 + 9.0)
	#for i in 26:
	for i in int(th.get("clouds", 26)):
		var p := Vector3.ZERO
		for _try in 12:
			var ang := rng.randf() * TAU
			var dist := rng.randf_range(9, 30)
			p = center + Vector3(cos(ang) * dist, rng.randf_range(-3.5, 2.5) + min_y, sin(ang) * dist)
			if not keep.has_point(Vector2(p.x, p.z)) or p.y < min_y - 2.0:
				break
		for k in rng.randi_range(3, 5):
			_mesh(_sphere(rng.randf_range(0.6, 1.4)), cm, p + Vector3(k * 0.9 - 1.5, rng.randf_range(-0.2, 0.4), rng.randf_range(-0.4, 0.4)))
	_deco = false

# =====================================================================
# Piece kit
# =====================================================================
func _static(c: Vector3, s: Vector3, rx: float, mat: Material, friction: float, bounce: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = c
	body.rotation.x = rx
	var pm := PhysicsMaterial.new()
	pm.friction = friction
	pm.bounce = bounce
	body.physics_material_override = pm
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	col.shape = sh
	body.add_child(col)
	_mesh(_box_mesh(s), mat, Vector3.ZERO, body)
	body.set_meta("snd", "" if mat == mats.get("grass") else "wall")
	course.add_child(body)
	return body

## Walls wear candy stripes in the hole's colour (they were one flat colour).
func _wall_mat() -> StandardMaterial3D:
	return _stripes(wall_col, wall_col.lightened(0.38), 8)

func _wall(c: Vector3, s: Vector3) -> void:
	_static(c, s, 0.0, _wall_mat(), 0.2, 0.3)

## Flat floor between x0..x1, z0..z1 at top height y. `walls` lists the
## closed sides: n (-z), s (+z), e (+x), w (-x).
func floor_rect(x0: float, x1: float, z0: float, z1: float, y: float, walls: String) -> void:
	var xa := minf(x0, x1)
	var xb := maxf(x0, x1)
	var za := minf(z0, z1)
	var zb := maxf(z0, z1)
	var w := xb - xa
	var l := zb - za
	var c := Vector3((xa + xb) * 0.5, y, (za + zb) * 0.5)
	_static(c - Vector3(0, TH * 0.5, 0), Vector3(w, TH, l), 0.0, _grass(), 0.25, 0.0)
	#_mesh(_cyl(0.0, 1.0, 1.0, 8), _toon(Color("#a8744a")), c - Vector3(0, TH + 0.6, 0)).scale = Vector3(w * 0.55, 1.2, l * 0.55)
	_mesh(_cyl(0.0, 1.0, 1.0, 8), _toon(Color((THEMES[course_i % THEMES.size()] as Dictionary).get("rock", "#a8744a"))), c - Vector3(0, TH + 0.6, 0)).scale = Vector3(w * 0.55, 1.2, l * 0.55)
	bx0 = minf(bx0, xa)
	bx1 = maxf(bx1, xb)
	bz0 = minf(bz0, za)
	bz1 = maxf(bz1, zb)
	var hy := y + WH * 0.5
	if "n" in walls: _wall(Vector3(c.x, hy, za - WT * 0.5), Vector3(w + WT * 2, WH, WT))
	if "s" in walls: _wall(Vector3(c.x, hy, zb + WT * 0.5), Vector3(w + WT * 2, WH, WT))
	if "e" in walls: _wall(Vector3(xb + WT * 0.5, hy, c.z), Vector3(WT, WH, l))
	if "w" in walls: _wall(Vector3(xa - WT * 0.5, hy, c.z), Vector3(WT, WH, l))
	# a gold knob on every walled corner (looks only: nothing to hit)
	for cx in [[xa - WT * 0.5, "w"], [xb + WT * 0.5, "e"]]:
		for cz in [[za - WT * 0.5, "n"], [zb + WT * 0.5, "s"]]:
			if cx[1] in walls and cz[1] in walls:
				_mesh(_sphere(0.12), _toon(Color("#ffcf3f")), Vector3(cx[0], y + WH + 0.06, cz[0]))
	floors.append([Rect2(xa, za, w, l), y])
	min_y = minf(min_y, y)

## Ramp running north (-z) from z0 (height y0) to z1 (height y1), walled on e/w.
func ramp(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var run := absf(z1 - z0)
	var rise := y1 - y0
	var a := atan2(rise, run)
	var L := sqrt(run * run + rise * rise)
	var w := absf(x1 - x0)
	var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var n := Vector3(0, cos(a), sin(a))
	_static(mid - n * TH * 0.5, Vector3(w, TH, L + 0.04), a, _grass(), 0.25, 0.0)
	for sx in [-1, 1]:
		_static(mid + n * WH * 0.5 + Vector3(sx * (w + WT) * 0.5, 0, 0), Vector3(WT, WH, L), a, _wall_mat(), 0.2, 0.3)
	min_y = minf(min_y, minf(y0, y1))

## Mushroom bumper: springy stalk, spotted cap.
func bumper(x: float, z: float, y: float, r := 0.28) -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(x, y, z)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.95
	pm.friction = 0.1
	body.physics_material_override = pm
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = 0.5
	col.shape = sh
	col.position.y = 0.25
	body.add_child(col)
	_mesh(_cyl(r * 0.8, r, 0.45), _toon(Color("#fff3d6")), Vector3(0, 0.22, 0), body)
	var cap := _mesh(_sphere(r * 1.8, true), _toon(Color("#ff4f6d")), Vector3(0, 0.42, 0), body)
	cap.scale = Vector3(1, 0.8, 1)
	body.set_meta("snd", "bumper")
	body.set_meta("cap", cap)
	for k in 5:
		var ang := k * TAU / 5.0
		_mesh(_sphere(r * 0.28), _toon(Color.WHITE, false), Vector3(cos(ang) * r * 1.1, 0.42 + r * 0.95, sin(ang) * r * 1.1), body)
	course.add_child(body)

## Windmill across the lane at z: thread the tunnel in its base while the
## sails sweep down in front of it.
func windmill(cx: float, z: float, y: float) -> void:
	var tun := 0.34
	var depth := 1.2
	var h := 1.3
	var wood := _toon(Color("#f6e2b3"))
	var bw := W * 0.5 - tun
	for sx in [-1, 1]:
		_static(Vector3(cx + sx * (tun + bw * 0.5), y + h * 0.5, z), Vector3(bw, h, depth), 0.0, wood, 0.2, 0.5)
	_static(Vector3(cx, y + 0.32 + (h - 0.32) * 0.5, z), Vector3(tun * 2, h - 0.32, depth), 0.0, wood, 0.2, 0.5)
	_mesh(_cyl(0.75, 1.05, 2.0, 8), _toon(Color("#ffffff")), Vector3(cx, y + h + 1.0, z))
	_mesh(_cyl(0.0, 0.95, 1.1, 8), _toon(Color("#ff6f61")), Vector3(cx, y + h + 2.55, z))
	_mesh(_box_mesh(Vector3(0.3, 0.45, 0.05)), _toon(Color("#6fb6ff")), Vector3(cx, y + h + 1.2, z + 0.92))
	var hub := AnimatableBody3D.new()
	hub.position = Vector3(cx, y + 2.05, z + depth * 0.5 + 0.2)
	hub.sync_to_physics = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.5
	hub.physics_material_override = pm
	_mesh(_sphere(0.16), _toon(Color("#ffcf3f")), Vector3.ZERO, hub)
	for k in 4:
		var ang := k * PI * 0.5
		var s := Vector3(0.34, 1.9, 0.06)
		var off := Vector3(0, 1.05, 0).rotated(Vector3.BACK, ang)
		var sail := _mesh(_box_mesh(s), _toon(CANDY[k]), off, hub)
		sail.rotation.z = ang
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(s.x, s.y, 0.3)
		col.shape = sh
		col.position = off
		col.rotation.z = ang
		hub.add_child(col)
	hub.set_meta("snd", "mover")
	course.add_child(hub)
	# a door and a round window on the tower (looks only)
	_mesh(_box_mesh(Vector3(0.36, 0.5, 0.04)), _toon(Color("#a8744a")), Vector3(cx + 0.55, y + 0.25, z + depth * 0.5 + 0.02))
	_mesh(_sphere(0.04), _toon(Color("#ffcf3f"), false), Vector3(cx + 0.66, y + 0.25, z + depth * 0.5 + 0.05))
	movers.append({"body": hub, "kind": "spin_z", "speed": 1.1})

## Candy-striped bar spinning flat over the fairway.
func spinner(x: float, z: float, y: float, length: float, speed: float) -> void:
	var b := AnimatableBody3D.new()
	b.position = Vector3(x, y, z)
	b.sync_to_physics = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.8
	b.physics_material_override = pm
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(length, 0.25, 0.18)
	col.shape = sh
	col.position.y = 0.13
	b.add_child(col)
	var seg := length / 6.0
	for k in 6:
		#_mesh(_box_mesh(Vector3(seg, 0.25, 0.18)), _toon(Color("#ff5d8f") if k % 2 == 0 else Color.WHITE), Vector3(-length * 0.5 + seg * (k + 0.5), 0.13, 0), b)
		var bar_a := Color("#ff5d8f") if course_i == 0 else Color("#8a5a3a")   # candy stripes; in the cove a ship's spar
		var bar_b := Color.WHITE if course_i == 0 else Color("#e8c27a")
		_mesh(_box_mesh(Vector3(seg, 0.25, 0.18)), _toon(bar_a if k % 2 == 0 else bar_b), Vector3(-length * 0.5 + seg * (k + 0.5), 0.13, 0), b)
	b.set_meta("snd", "mover")
	course.add_child(b)
	_mesh(_cyl(0.12, 0.12, 0.4), _toon(Color("#ffcf3f")), Vector3(x, y + 0.2, z))
	movers.append({"body": b, "kind": "spin_y", "speed": speed})

## Googly-eyed block sliding left/right across the lane.
func slider(x: float, z: float, y: float, width: float, travel: float, speed: float, phase: float, col_c: Color) -> void:
	var b := AnimatableBody3D.new()
	b.position = Vector3(x, y + 0.2, z)
	b.sync_to_physics = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.6
	b.physics_material_override = pm
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, 0.4, 0.4)
	col.shape = sh
	b.add_child(col)
	_mesh(_box_mesh(sh.size), _toon(col_c), Vector3.ZERO, b)
	for sx in [-1, 1]:
		_mesh(_sphere(0.09), _toon(Color.WHITE, false), Vector3(sx * 0.16, 0.06, 0.2), b)
		_mesh(_sphere(0.045), _toon(Color.BLACK, false), Vector3(sx * 0.16, 0.06, 0.27), b)
	b.set_meta("snd", "mover")
	course.add_child(b)
	movers.append({"body": b, "kind": "slide_x", "base": b.position, "travel": travel, "speed": speed, "phase": phase})

## Sand bunker: slows the ball right down (no collision, just drag).
func sand(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var r := Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))
	sands.append([r, y])
	if not mats.has("sand"):
		mats["sand"] = _toon(Color.WHITE, false, _stripe_tex(Color("#ffe3a3"), Color("#f7d48a"), 9))
	_mesh(_box_mesh(Vector3(r.size.x, 0.012, r.size.y)), mats["sand"], Vector3(r.get_center().x, y + 0.006, r.get_center().y))

## Pond: roll in and it is a splash (+1, back to the last rest spot).
func pond(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var r := Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))
	ponds.append([r, y])
	var m: StandardMaterial3D = _toon(Color.WHITE, false, _stripe_tex(Color("#3fb7ff"), Color("#7fd3ff"), 6)).duplicate()
	water_mats.append(m)
	_mesh(_box_mesh(Vector3(r.size.x, 0.014, r.size.y)), m, Vector3(r.get_center().x, y + 0.007, r.get_center().y))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0 * 100 + z0 * 7)
	for k in int(r.get_area() * 0.8) + 1:
		var pad := _mesh(_cyl(0.13, 0.13, 0.01, 10), _toon(Color("#4caf50"), false), Vector3(rng.randf_range(r.position.x + 0.15, r.end.x - 0.15), y + 0.018, rng.randf_range(r.position.y + 0.15, r.end.y - 0.15)))
		pad.scale = Vector3(1, 1, 0.8)

## Boost pad: glowing chevrons that fling the ball forward.
func booster(x0: float, x1: float, z0: float, z1: float, y: float, yaw: float, speed: float) -> void:
	var r := Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))
	boosts.append([r, y, Vector3(sin(yaw), 0, cos(yaw)), speed])
	_boost_art(r, y, yaw)

## The look of a boost pad: a violet strip with glowing chevrons.
func _boost_art(r: Rect2, y: float, yaw: float, base_col := Color("#7b3fe4"), glow_col := Color("#7fffd4")) -> void:
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var cx := r.get_center()
	#_mesh(_box_mesh(Vector3(r.size.x, 0.012, r.size.y)), _toon(Color("#7b3fe4"), false), Vector3(cx.x, y + 0.006, cx.y))
	_mesh(_box_mesh(Vector3(r.size.x, 0.012, r.size.y)), _toon(base_col, false), Vector3(cx.x, y + 0.006, cx.y))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	#glow.albedo_color = Color("#7fffd4")
	glow.albedo_color = glow_col
	#var n := maxi(1, int(r.size.y / 0.45))
	#for k in n:
	#	var pz := lerpf(r.end.y, r.position.y, (k + 0.5) / n)
	#	for sx in [-1, 1]:
	#		var bar := _mesh(_box_mesh(Vector3(r.size.x * 0.4, 0.014, 0.08)), glow, Vector3(cx.x + sx * r.size.x * 0.17, y + 0.012, pz))
	#		bar.rotation.y = sx * 0.6
	#		movers.append({"body": bar, "kind": "pulse", "phase": k * 0.7})
	# Owner 2026-12-23: "is there a reversed speed thing right before the loop?" The chevrons were
	# drawn as a V with its point towards the tee, so a forward pad read as "go back". They now sit
	# in a holder turned the way the pad pushes (its +z), point first, and light up in that order.
	var along := absf(dir.z) >= absf(dir.x)
	var plen := r.size.y if along else r.size.x
	var pwid := r.size.x if along else r.size.y
	var holder := Node3D.new()
	holder.position = Vector3(cx.x, y + 0.012, cx.y)
	holder.rotation.y = roundf(yaw / (PI / 2.0)) * (PI / 2.0)
	course.add_child(holder)
	var n := maxi(1, int(plen / 0.45))
	for k in n:
		var pz := lerpf(-plen / 2.0, plen / 2.0, (k + 0.5) / n)
		for sx in [-1, 1]:
			var bar := _mesh(_box_mesh(Vector3(pwid * 0.4, 0.014, 0.08)), glow, Vector3(sx * pwid * 0.17, 0, pz), holder)
			bar.rotation.y = sx * 0.6   # in the holder (forward = +z) this is a V with its point ahead
			movers.append({"body": bar, "kind": "pulse", "phase": k * 0.7})

## Vertical loop-de-loop: enters heading north at (x, z) on floor height y and
## exits north again, `shift` m east (a slight corkscrew so the track clears
## its own entry). One smooth mesh: flat boxes leave seams the ball bounces
## off on a concave curve. A boost pad at its mouth launches the ball along the
## helix (sideways speed matched to the corkscrew) so it rides round.
## 2026-12-23 (owner: "it does a weird thing with the ball"): the pad used to set the ball's speed
## in one tick, sideways part included, and leave the rest to the physics: an off-centre ball
## clipped a rail or the end of a lane wall, and it left the loop fast and slanted, bouncing from
## wall to wall down the next lane. Now the pad picks the ball up and carries it round the track
## (_ride): it speeds up along the pad, keeps the side of the track it came in on, slows over
## the top as a real ball does, and rolls out straight. A firmer putt still comes out faster
## (out_min..out_max m/s), a slanted one still comes out slanted (a little).
func loop(x: float, z: float, y: float, r: float, shift: float, out_min := 4.0, out_max := 5.4, tw := 0.9) -> void:
	var steps := 72
	var rail_h := 0.24
	var cy := y + r
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for k in steps + 1:
		var th := float(k) / steps * TAU
		var n := Vector3(0, cos(th), sin(th))          # points to the loop centre
		var c := Vector3(x + shift * th / TAU, cy - r * cos(th), z - r * sin(th))
		var lft := c - Vector3(tw * 0.5, 0, 0)
		var rgt := c + Vector3(tw * 0.5, 0, 0)
		pts.append([lft, rgt, lft + n * rail_h, rgt + n * rail_h, n])
	for k in steps:
		var A: Array = pts[k]
		var B: Array = pts[k + 1]
		var col := Color("#ffcf3f") if (k / 3) % 2 == 0 else Color("#ff8fc8")
		_quad(st, A[0], A[1], B[1], B[0], A[4], col)
		_quad(st, A[0], B[0], B[2], A[2], Vector3.RIGHT, wall_col)
		_quad(st, A[1], A[3], B[3], B[1], Vector3.LEFT, wall_col)
	var mesh := st.commit()
	#booster(x - 0.5, x + 0.5, z + 1.0, z, y, atan2(shift / (TAU * r), -1.0), 7.8)
	var pad := Rect2(x - 0.5, z, 1.0, 1.0)
	_boost_art(pad, y, PI)
	loops.append({"pad": pad, "x": x, "z": z, "y": y, "r": r, "shift": shift, "half": tw * 0.5, "out_min": out_min, "out_max": out_max})
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := StaticBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.15
	pm.bounce = 0.0
	body.physics_material_override = pm
	var col_shape := CollisionShape3D.new()
	var tri := mesh.create_trimesh_shape()
	tri.backface_collision = true
	col_shape.shape = tri
	body.add_child(col_shape)
	_mesh(mesh, m, Vector3.ZERO, body)
	body.set_meta("snd", "")
	course.add_child(body)
	#var star := _mesh(_sphere(0.18), _toon(Color("#fff27a")), Vector3(x + shift * 0.5, y + r * 2 + 0.6, z))
	var star := _mesh(_star_mesh(), _star_mat(Color("#ffe14f")), Vector3(x + shift * 0.5, y + r * 2 + 0.6, z))
	star.scale = Vector3.ONE * 0.3
	movers.append({"body": star, "kind": "bob", "base": star.position})
	movers.append({"body": star, "kind": "spin_y", "speed": 1.6})

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_normal(n)
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)

func lolly_tree(x: float, z: float, y: float, c: Color) -> void:
	_mesh(_cyl(0.05, 0.06, 1.6), _toon(Color("#fff3d6")), Vector3(x, y + 0.8, z))
	_mesh(_sphere(0.55), _toon(c), Vector3(x, y + 1.9, z))

func flower(x: float, z: float, y: float, c: Color) -> void:
	_mesh(_cyl(0.02, 0.02, 0.3, 6), _toon(Color("#3fa34d"), false), Vector3(x, y + 0.15, z))
	for k in 5:
		var a := k * TAU / 5.0
		_mesh(_sphere(0.06), _toon(c, false), Vector3(x + cos(a) * 0.08, y + 0.32, z + sin(a) * 0.08))
	_mesh(_sphere(0.05), _toon(Color("#ffd93f"), false), Vector3(x, y + 0.33, z))

func set_cup(x: float, z: float, y: float) -> void:
	cup = Vector3(x, y, z)
	_mesh(_cyl(CUP_R, CUP_R, 0.004), _toon(Color("#141018"), false), cup + Vector3(0, 0.003, 0))
	_mesh(_cyl(CUP_R + 0.04, CUP_R + 0.04, 0.002), _toon(Color.WHITE, false), cup + Vector3(0, 0.001, 0))
	_mesh(_cyl(0.015, 0.015, 1.1), _toon(Color.WHITE, false), cup + Vector3(0, 0.55, 0))
	_mesh(_sphere(0.035), _toon(Color("#ffcf3f"), false), cup + Vector3(0, 1.12, 0))
	var pm := PrismMesh.new()
	pm.size = Vector3(0.36, 0.24, 0.02)
	var flag := _mesh(pm, _toon(Color("#ff4f6d")), cup + Vector3(0.12, 0.98, 0))
	flag.rotation.z = -PI * 0.5
	movers.append({"body": flag, "kind": "wave", "base_rot": flag.rotation})
	# a soft light pillar over the cup, so it can be found from the tee (hidden near the cup)
	beacon_mat = StandardMaterial3D.new()
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beacon_mat.albedo_color = Color(1.0, 0.85, 0.4, 0.22)
	beacon = MeshInstance3D.new()
	beacon.mesh = _cyl(0.07, CUP_R, 5.0, 12)
	beacon.mesh.cap_top = false
	beacon.mesh.cap_bottom = false
	beacon.material_override = beacon_mat
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.position = cup + Vector3(0, 2.5, 0)
	course.add_child(beacon)

## A point a sensible putt passes on the way to the cup, in order (a corner, a bridge end). Only
## the putt simulator reads them (tools/sim_mini_golf_3d.gd): it plays every hole to prove it can be finished.
func way(x: float, z: float, y: float) -> void:
	way_pts.append(Vector3(x, y, z))

func set_tee(x: float, z: float, y: float, yaw: float) -> void:
	tee = Vector3(x, y, z)
	tee_yaw = yaw
	_mesh(_cyl(0.3, 0.3, 0.01), _toon(Color("#ffffff"), false), tee + Vector3(0, 0.006, 0))
	for sx in [-1.0, 1.0]:  # tee markers, just behind the ball
		_mesh(_sphere(0.03, true), _toon(Color("#ff4f6d") if sx < 0 else Color("#4fc3f7"), false), tee + Vector3(sx * 0.4, 0.0, 0.0))

# =====================================================================
# The holes (names and pars in mini_golf_3d_engine.gd COURSES)
# =====================================================================
## A lane that runs into a loop and the lane that leaves it stop their shared-side walls 0.6 m
## short of the loop: the track corkscrews across that wall line, and the wall end poked up
## through it (the ball clipped it; 2026-12-23).
func _loop_walls(x: float, z: float, shift: float, z_from: float, z_to: float) -> void:
	var sd := signf(shift)
	var hy := WH * 0.5
	var a := x + sd * (0.5 + WT * 0.5)                  # the entry lane's wall on the corkscrew side
	if z_from > z + 0.6:
		_wall(Vector3(a, hy, (z_from + z + 0.6) * 0.5), Vector3(WT, WH, z_from - z - 0.6))
	var b := x + shift - sd * (0.5 + WT * 0.5)          # the exit lane's wall on the side it came from
	if z_to < z - 0.6:
		_wall(Vector3(b, hy, (z - 0.6 + z_to) * 0.5), Vector3(WT, WH, z - 0.6 - z_to))

func _build_hole(i: int) -> void:
	match course_i:
		1: _course_cove(i)
		_: _course_candy(i)

## Course 1, Candy Clouds: 18 holes.
func _course_candy(i: int) -> void:
	match i:
		0: # Up the Hill: a ramp onto a raised green, mushroom guard
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -6, 0, "swe")
			ramp(-1.5, 1.5, -6, -10, 0, 1)
			floor_rect(-1.5, 1.5, -10, -14, 1, "nwe")
			bumper(-0.9, -12.6, 1)
			set_cup(0.6, -13.0, 1)
			lolly_tree(-2.6, -3, 0, Color("#ff9ad5"))
			lolly_tree(2.7, -12, 1, Color("#9b7bff"))
			flower(2.2, -1, 0, Color("#ff6fa8"))
		1: # Windmill Lane: time the sails, thread the tunnel
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -16, 0, "nswe")
			windmill(0, -8, 0)
			bumper(-0.8, -12.5, 0)
			bumper(0.8, -12.5, 0)
			set_cup(0, -14.6, 0)
			for k in 4:
				flower(-2.2, -2 - k * 3.5, 0, CANDY[k])
				flower(2.2, -3.5 - k * 3.5, 0, CANDY[k + 1])
		2: # Dogleg Dash: up the lane, turn right through a mushroom slalom
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -7, 0, "swe")
			floor_rect(-1.5, 1.5, -7, -10, 0, "nw")
			floor_rect(1.5, 13.5, -7, -10, 0, "nse")
			way(0, -8.5, 0)
			bumper(4.8, -9.1, 0)
			bumper(7.6, -7.9, 0)
			bumper(10.4, -9.1, 0)
			set_cup(12.4, -8.5, 0)
			lolly_tree(-2.7, -9, 0, Color("#ffb347"))
			lolly_tree(7, -11.6, 0, Color("#4fc3f7"))
			lolly_tree(3, -5.5, 0, Color("#ff6fa8"))
		3: # Double Decker: over the hump, down the far side, past the spinner
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -5, 0, "swe")
			ramp(-1.5, 1.5, -5, -9, 0, 1.2)
			floor_rect(-1.5, 1.5, -9, -11, 1.2, "we")
			ramp(-1.5, 1.5, -11, -14, 1.2, 0)
			floor_rect(-1.5, 1.5, -14, -21, 0, "nwe")
			spinner(0, -17.5, 0, 2.2, 1.3)
			set_cup(0, -20, 0)
			lolly_tree(2.8, -10, 0, Color("#c06cff"))
			lolly_tree(-2.8, -18, 0, Color("#ffb347"))
		4: # Slide Gates: two googly-eyed blocks guard the lane
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -18, 0, "nswe")
			slider(0, -6, 0, 1.0, 1.0, 1.3, 0.0, Color("#4fc3f7"))
			slider(0, -11, 0, 1.0, 1.0, 1.6, PI, Color("#ffb347"))
			bumper(0, -14, 0, 0.24)
			set_cup(0.7, -16.6, 0)
			for k in 5:
				flower(-2.2, -1 - k * 4, 0, CANDY[k])
				flower(2.2, -3 - k * 4, 0, CANDY[(k + 2) % 6])
		5: # Cloud Volcano: two climbs to a crater ringed by mushrooms
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -5, 0, "swe")
			ramp(-1.5, 1.5, -5, -9, 0, 0.8)
			floor_rect(-1.5, 1.5, -9, -12, 0.8, "we")
			ramp(-1.5, 1.5, -12, -15, 0.8, 1.5)
			floor_rect(-1.5, 1.5, -15, -21, 1.5, "nwe")
			for k in 7:
				var a := PI * 0.5 + 0.55 + k * (TAU - 1.1) / 6.0
				bumper(cos(a) * 0.95, -18.5 + sin(a) * 0.95, 1.5, 0.2)
			set_cup(0, -18.5, 1.5)
			way(0, -10.5, 0.8)
			lolly_tree(-2.8, -7, 0, Color("#ff7a5c"))
			lolly_tree(2.8, -19, 1.5, Color("#ff9ad5"))
		6: # Loop the Loop: down the chute, round the loop, out the side
			set_tee(-0.3, -2.0, 0, PI)
			#floor_rect(-0.8, 0.2, 0.5, -9, 0, "swe")
			#loop(-0.3, -9, 0, 0.55, 1.2)
			#floor_rect(0.4, 1.4, -9, -16, 0, "nwe")
			floor_rect(-0.8, 0.2, 0.5, -9, 0, "sw")
			loop(-0.3, -9, 0, 0.55, 1.2)
			floor_rect(0.4, 1.4, -9, -16, 0, "ne")
			_loop_walls(-0.3, -9, 1.2, 0.5, -16)
			sand(0.4, 1.4, -12.5, -13.5, 0)
			#set_cup(0.9, -15.2, 0)
			# a touch off the line the loop rolls the ball out on (the loop works now: a straight firm
			# putt from the tee would drop in every time)
			set_cup(1.1, -15.2, 0)
			lolly_tree(-1.8, -4, 0, Color("#4fc3f7"))
			lolly_tree(2.4, -14, 0, Color("#ff6fa8"))
			for k in 4: flower(-1.4, -1 - k * 2, 0, CANDY[k + 2])
		7: # Sandy Shores: cross the pond on the plank bridge, dodge the bunkers
			set_tee(0, -2.0, 0, PI)
			floor_rect(-2, 2, 0.5, -17, 0, "nswe")
			pond(-2, -0.45, -6, -8.5, 0)
			pond(0.45, 2, -6, -8.5, 0)
			_mesh(_box_mesh(Vector3(0.9, 0.02, 2.5)), _toon(Color("#c98a4e")), Vector3(0, 0.01, -7.25))
			sand(-2, -0.5, -11.5, -14, 0)
			sand(0.6, 2, -10.5, -12.5, 0)
			sand(-0.9, 0.9, -16, -17, 0)
			bumper(0.9, -14.8, 0, 0.22)
			set_cup(0, -15.2, 0)
			lolly_tree(-3, -7, 0, Color("#ffb347"))
			lolly_tree(3, -13, 0, Color("#9b7bff"))
		8: # Grand Finale: loop, climb, then an island green in a lily pond
			set_tee(-0.3, -2.0, 0, PI)
			#floor_rect(-0.8, 0.2, 0.5, -8, 0, "swe")
			#loop(-0.3, -8, 0, 0.55, 1.2)
			#floor_rect(0.4, 1.4, -8, -10, 0, "we")
			floor_rect(-0.8, 0.2, 0.5, -8, 0, "sw")
			loop(-0.3, -8, 0, 0.55, 1.2, 5.0, 5.6)   # out fast enough for the climb that follows, not so fast it flies the island
			floor_rect(0.4, 1.4, -8, -10, 0, "e")
			_loop_walls(-0.3, -8, 1.2, 0.5, -10)
			way(0.9, -14, 0.7)
			way(0.9, -16.3, 0.7)    # over the plank
			way(1.66, -17.7, 0.7)   # round the end of the spinning bar (its pivot is on the straight line)
			ramp(0.4, 1.4, -10, -13, 0, 0.7)
			floor_rect(-1.1, 2.9, -13, -21, 0.7, "nwe")
			pond(-1.1, 0.6, -15, -16, 0.7)
			pond(1.2, 2.9, -15, -16, 0.7)
			_mesh(_box_mesh(Vector3(0.6, 0.02, 1.0)), _toon(Color("#c98a4e")), Vector3(0.9, 0.71, -15.5))
			pond(-1.1, -0.1, -16, -19.5, 0.7)
			pond(1.9, 2.9, -16, -19.5, 0.7)
			sand(-0.1, 1.9, -19.5, -20.5, 0.7)
			#spinner(0.9, -17.5, 0.7, 1.3, -1.1)
			# 2026-12-23: a shorter bar. With the loop working the island is reached for real, and the
			# putt simulator could not get past a 1.3 m bar on a 2 m island in 12 putts (27 cm clear
			# either side, a pond beyond); 1.0 m leaves 42 cm.
			spinner(0.9, -17.5, 0.7, 1.0, -1.1)
			set_cup(0.9, -18.6, 0.7)
			lolly_tree(-1.6, -5, 0, Color("#c06cff"))
			lolly_tree(3.6, -18, 0.7, Color("#ffb347"))
		# ---- the back nine (2026-12-23, owner: "make 9 more holes")
		9: # Pinball Alley: a wide lane packed with mushroom bumpers
			set_tee(0, -2.0, 0, PI)
			floor_rect(-2.25, 2.25, 0.5, -16, 0, "nswe")
			for bx in [-1.3, 0.0, 1.3]:
				bumper(bx, -5.5, 0)
				bumper(bx, -10.5, 0)
			for bx in [-1.95, -0.65, 0.65, 1.95]:
				bumper(bx, -8.0, 0, 0.24)
			bumper(-0.7, -12.8, 0, 0.22)
			bumper(0.7, -12.8, 0, 0.22)
			set_cup(0, -14.4, 0)
			way(0.65, -5.5, 0)
			way(0.0, -8.0, 0)
			way(0.65, -10.5, 0)
			lolly_tree(-3.4, -4, 0, Color("#4fc3f7"))
			lolly_tree(3.4, -11, 0, Color("#ff6fa8"))
		10: # Zigzag: up, across, and up again; a spinner guards the last lane
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -6, 0, "swe")
			floor_rect(-1.5, 1.5, -6, -9, 0, "nw")
			floor_rect(1.5, 6, -6, -9, 0, "ns")
			floor_rect(6, 9, -6, -9, 0, "se")
			floor_rect(6, 9, -9, -17, 0, "nwe")
			sand(3, 4.5, -6, -7.3, 0)
			sand(6, 7.2, -6, -7.2, 0)
			spinner(7.5, -12.5, 0, 2.2, -1.4)
			set_cup(7.5, -15.6, 0)
			way(0, -7.6, 0)
			way(7.5, -7.6, 0)
			lolly_tree(-2.7, -8, 0, Color("#9b7bff"))
			lolly_tree(4, -10.4, 0, Color("#ffb347"))
			lolly_tree(10.2, -8, 0, Color("#ff7a5c"))
		11: # Leap of Faith: a boost pad, a ramp, and nothing under the ball for a while
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.0, 1.0, 0.5, -5.5, 0, "swe")
			booster(-0.6, 0.6, -3.6, -4.8, 0, PI, 7.6)
			ramp(-1.0, 1.0, -5.5, -7.5, 0, 0.6)
			floor_rect(-2, 2, -10, -18, 0, "nwe")
			sand(-2, 2, -12.2, -14.2, 0)
			bumper(-1.1, -16.4, 0, 0.24)
			set_cup(0.5, -16.6, 0)
			lolly_tree(-2.2, -4, 0, Color("#ff6fa8"))
			lolly_tree(3.2, -13, 0, Color("#4fc3f7"))
			for k in 3: flower(1.6, -1 - k * 1.5, 0, CANDY[k])
		12: # Twin Mills: two windmills in a row, turning together
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -22, 0, "nswe")
			windmill(0, -7, 0)
			windmill(0, -14, 0)
			bumper(-0.9, -18.4, 0, 0.24)
			bumper(0.9, -18.4, 0, 0.24)
			set_cup(0, -20.4, 0)
			for k in 5:
				flower(-2.2, -2 - k * 4.2, 0, CANDY[(k + 3) % 6])
				flower(2.2, -4 - k * 4.2, 0, CANDY[k])
		13: # Tightrope: a narrow plank with no walls between two islands
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -5, 0, "swe")
			# the plank is off to the right of the tee and 0.6 m wide: line the ball up at its mouth
			# first, then send it straight across (in line with the tee and 0.84 wide, no putt ever fell)
			floor_rect(0.35, 0.95, -5, -12, 0, "")
			_wall(Vector3((-1.5 - WT + 0.35) * 0.5, WH * 0.5, -5 - WT * 0.5), Vector3(0.35 + 1.5 + WT, WH, WT))   # a putt hit too hard stays on the island
			_wall(Vector3((0.95 + 1.5 + WT) * 0.5, WH * 0.5, -5 - WT * 0.5), Vector3(1.5 + WT - 0.95, WH, WT))
			floor_rect(-2, 2, -12, -17.5, 0, "nwe")
			bumper(-0.4, -14.4, 0, 0.24)
			sand(0.2, 2, -16.4, -17.5, 0)
			set_cup(-1.0, -15.6, 0)
			way(0.65, -4.3, 0)
			way(0.65, -12.7, 0)
			lolly_tree(-2.7, -3, 0, Color("#ffb347"))
			lolly_tree(3.1, -15, 0, Color("#c06cff"))
		14: # Spin Cycle: three bars turning against each other
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -19, 0, "nswe")
			spinner(0, -6, 0, 2.4, 1.4)
			spinner(0, -10.5, 0, 2.4, -1.8)
			spinner(0, -15, 0, 2.0, 2.2)
			sand(-1.5, -0.7, -7.5, -9, 0)
			sand(0.7, 1.5, -12, -13.5, 0)
			set_cup(-0.7, -17.6, 0)
			for k in 4:
				flower(-2.2, -3 - k * 4.5, 0, CANDY[k + 1])
				flower(2.2, -5 - k * 4.5, 0, CANDY[(k + 4) % 6])
		15: # Cascade: down two slopes, a pond waiting on each landing
			set_tee(0, -2.0, 2.0, PI)
			floor_rect(-1.5, 1.5, 0.5, -4, 2.0, "swe")
			ramp(-1.5, 1.5, -4, -7, 2.0, 1.1)
			floor_rect(-1.5, 1.5, -7, -10.5, 1.1, "we")
			pond(-1.5, -0.3, -8, -9.6, 1.1)
			ramp(-1.5, 1.5, -10.5, -13.5, 1.1, 0.3)
			floor_rect(-1.5, 1.5, -13.5, -20, 0.3, "nwe")
			pond(0.2, 1.5, -14.6, -16.2, 0.3)
			sand(-1.5, 1.5, -19, -20, 0.3)
			bumper(0.8, -18.2, 0.3, 0.22)
			set_cup(-0.6, -18.0, 0.3)
			lolly_tree(2.8, -3, 2.0, Color("#ff9ad5"))
			lolly_tree(-2.8, -16, 0.3, Color("#4fc3f7"))
		16: # Double Trouble: two loops, one after the other
			set_tee(-0.3, -2.0, 0, PI)
			floor_rect(-0.8, 0.2, 0.5, -7, 0, "sw")
			loop(-0.3, -7, 0, 0.55, 1.2, 4.6, 5.6)
			floor_rect(0.4, 1.4, -7, -13, 0, "")
			_loop_walls(-0.3, -7, 1.2, 0.5, -13)
			_wall(Vector3(1.4 + WT * 0.5, WH * 0.5, -9.7), Vector3(WT, WH, 5.4))   # its east side, short of loop two
			loop(0.9, -13, 0, 0.55, 1.2)
			floor_rect(1.6, 2.6, -13, -20, 0, "ne")
			_wall(Vector3(1.6 - WT * 0.5, WH * 0.5, -16.8), Vector3(WT, WH, 6.4))
			sand(1.6, 2.6, -15.6, -16.4, 0)
			bumper(1.9, -17.5, 0, 0.18)   # clips a ball on the line the second loop rolls it out on: aim a touch right
			set_cup(2.25, -18.9, 0)
			way(0.9, -11.5, 0)
			lolly_tree(-1.8, -4, 0, Color("#ffb347"))
			lolly_tree(3.6, -15, 0, Color("#9b7bff"))
			for k in 4: flower(-1.4, -1 - k * 1.6, 0, CANDY[k])
		17: # Grand Finale: through the windmill, round the loop, up the ramp, past the guard to an island green
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -9, 0, "swe")
			windmill(0, -5.5, 0)
			for sx in [-1.0, 1.0]:  # the wide lane closes down to the chute
				_wall(Vector3(sx * (1.0 + WT * 0.5), WH * 0.5, -9 - WT * 0.5), Vector3(1.0 + WT, WH, WT))
			floor_rect(-0.5, 0.5, -9, -12, 0, "w")
			loop(0, -12, 0, 0.55, 1.2, 5.2, 6.4)
			floor_rect(0.7, 1.7, -12, -14, 0, "e")
			_loop_walls(0, -12, 1.2, -9, -14)
			ramp(0.7, 1.7, -14, -17, 0, 0.8)
			floor_rect(-0.8, 3.2, -17, -24.5, 0.8, "nwe")
			slider(1.2, -19.2, 0.8, 1.0, 1.3, 1.5, 0.0, Color("#ff7a5c"))
			pond(-0.8, 0.3, -20.4, -22.6, 0.8)
			pond(2.1, 3.2, -20.4, -22.6, 0.8)
			sand(0.3, 2.1, -23.5, -24.5, 0.8)
			bumper(0.3, -23.0, 0.8, 0.2)
			bumper(2.1, -23.0, 0.8, 0.2)
			set_cup(1.2, -22.4, 0.8)
			way(0, -9.5, 0)
			way(1.2, -17.8, 0.8)
			lolly_tree(-2.7, -3, 0, Color("#c06cff"))
			lolly_tree(4.2, -21, 0.8, Color("#ffb347"))
			lolly_tree(-1.9, -19, 0.8, Color("#ff6fa8"))

## Course 2, Pirate Cove: 18 holes (2026-12-23, owner: "make course 2"). New here: cannons that
## fire the ball to the next island, smuggler's tunnels, tides, barrels, crabs.
func _course_cove(i: int) -> void:
	var crab := Color("#e8503a")
	match i:
		0: # Gangplank: across a plank with no rails
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -5, 0, "swe")
			_gap_wall(-1.5, 1.5, -5, 0, -0.5, 0.5, -1.0)
			floor_rect(-0.5, 0.5, -5, -9, 0, "")
			floor_rect(-1.5, 1.5, -9, -14, 0, "nwe")
			_gap_wall(-1.5, 1.5, -9, 0, -0.5, 0.5)
			barrel(0.0, -11.2, 0)
			set_cup(-0.7, -12.6, 0)
			way(0, -9.7, 0)
			palm(-2.5, -3, 0)
			palm(2.6, -12, 0, 2.2, 0.6, 2.0)
		1: # Barrel Run: a slalom through the cargo
			set_tee(0, -2.0, 0, PI)
			floor_rect(-2, 2, 0.5, -16, 0, "nswe")
			# one straight line from the tee threads all three rows and banks off the east wall to the flag
			for bx in [-1.2, 0.0, 1.2]:
				barrel(bx, -5.0, 0)
			for bx in [-0.6, 0.6]:
				barrel(bx, -7.5, 0)
			for bx in [-1.4, -0.2, 1.0]:
				barrel(bx, -10.0, 0)
			barrel(0.4, -12.6, 0, 0.22)
			set_cup(1.35, -14.3, 0)
			way(0.6, -5.0, 0)
			way(1.6, -10.0, 0)
			palm(-3.1, -4, 0)
			palm(3.1, -11, 0, 1.7, 0.4, 1.0)
		2: # Crab Walk: three crabs scuttle across the lane
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -18, 0, "nswe")
			slider(0, -5.5, 0, 0.8, 0.9, 1.3, 0.0, crab)
			slider(0, -9.5, 0, 0.8, 0.9, 1.6, PI * 0.5, Color("#f0763a"))
			slider(0, -13.5, 0, 0.8, 0.9, 1.9, PI, crab)
			sand(-1.5, -0.5, -15, -16.5, 0)
			set_cup(0.6, -16.4, 0)
			palm(-2.6, -8, 0)
			palm(2.6, -15, 0, 1.6, 0.4, 2.5)
		3: # Cannon Shot: load the gun, land on the far island
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -6.6, 0, "nswe")
			cannon(0, -5.0, 0, Vector3(0, 0, -13.4))
			floor_rect(-2, 2, -12, -19, 0, "nswe")
			sand(0.2, 2, -15.5, -17, 0)
			barrel(-0.3, -15.8, 0, 0.22)
			set_cup(-0.9, -17.4, 0)
			way(0, -4.6, 0)
			palm(-2.6, -3, 0)
			palm(3.0, -14, 0, 2.1, 0.5, 2.2)
		4: # Rip Tide: two currents, a pond waiting downstream of each
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -17, 0, "nswe")
			tide(-1.5, 1.5, -5, -6.8, 0, PI * 0.5)
			pond(0.8, 1.5, -6.8, -8.8, 0)
			tide(-1.5, 1.5, -10, -11.8, 0, -PI * 0.5)
			pond(-1.5, -0.8, -11.8, -13.8, 0)
			# (the two currents are equal and opposite: one firm putt drifts right, then is pulled back)
			set_cup(0.3, -15.6, 0)
			palm(-2.6, -4, 0)
			palm(2.6, -12, 0, 1.8, 0.5, 2.8)
		5: # Smuggler's Tunnel: down the hole, out by the green
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -8.2, 0, "nswe")
			barrel(-0.45, -4.6, 0)
			barrel(0.9, -6.2, 0, 0.22)
			tunnel(-0.8, -6.9, 0, 5.0, -11.0, 0, PI)
			floor_rect(3, 7, -10, -16, 0, "nswe")
			sand(3, 4.6, -13, -14.5, 0)
			set_cup(5.9, -14.6, 0)
			way(0.35, -5.3, 0)
			way(-0.8, -6.9, 0)
			palm(-2.6, -5, 0)
			palm(8.1, -12, 0, 2.0, 0.5, 3.0)
		6: # Ship's Wheel: one big bar sweeps the whole deck
			set_tee(0, -2.0, 0, PI)
			floor_rect(-2.25, 2.25, 0.5, -16, 0, "nswe")
			spinner(0, -8, 0, 4.1, 1.0)
			barrel(-1.5, -12.2, 0)
			barrel(1.5, -12.2, 0)
			set_cup(0, -14.2, 0)
			way(1.2, -5.4, 0)
			way(1.2, -11.0, 0)
			palm(-3.3, -4, 0)
			palm(3.4, -12, 0, 1.9, 0.5, 2.0)
		7: # Lighthouse Hill: two climbs, a current on the landing between them
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -5, 0, "swe")
			ramp(-1.5, 1.5, -5, -9, 0, 0.8)
			floor_rect(-1.5, 1.5, -9, -12, 0.8, "we")
			tide(-1.5, 1.5, -9.6, -11.4, 0.8, PI * 0.5)
			ramp(-1.5, 1.5, -12, -15, 0.8, 1.5)
			floor_rect(-2, 2, -15, -21, 1.5, "nwe")
			_gap_wall(-2, 2, -15, 1.5, -1.5, 1.5)
			barrel(0.1, -18.0, 1.5, 0.22)
			barrel(1.7, -18.3, 1.5, 0.22)
			barrel(0.9, -20.1, 1.5, 0.22)
			set_cup(0.9, -19.0, 1.5)
			way(0, -10.5, 0.8)
			way(-0.6, -16.4, 1.5)
			palm(-2.6, -7, 0)
			palm(-3.0, -19, 1.5, 2.2, 0.6, 0.5)
		8: # Broadside: two guns, three islands
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -6.6, 0, "nswe")
			cannon(0, -5.0, 0, Vector3(4.0, 0, -11.6))
			floor_rect(2.5, 5.5, -10.5, -16.6, 0, "nswe")
			cannon(4.0, -15.0, 0, Vector3(0.3, 0, -21.6))
			floor_rect(-2, 2, -20, -27, 0, "nswe")
			sand(0.6, 2, -22.6, -24.2, 0)
			barrel(-0.1, -24.0, 0, 0.22)
			set_cup(-0.8, -25.4, 0)
			way(0, -4.6, 0)
			way(4.0, -13.4, 0)
			way(4.0, -14.6, 0)
			palm(-2.6, -3, 0)
			palm(6.6, -13, 0, 2.0, 0.5, 3.1)
			palm(-3.1, -24, 0, 1.7, 0.4, 0.3)
		9: # Dead Man's Drop: down two slopes, a current across the landing
			set_tee(0, -2.0, 2.4, PI)
			floor_rect(-1.5, 1.5, 0.5, -4, 2.4, "swe")
			ramp(-1.5, 1.5, -4, -8, 2.4, 1.0)
			floor_rect(-1.5, 1.5, -8, -11, 1.0, "we")
			tide(-1.5, 1.5, -8.5, -10.5, 1.0, -PI * 0.5)
			ramp(-1.5, 1.5, -11, -14, 1.0, 0)
			floor_rect(-2, 2, -14, -21, 0, "nwe")
			_gap_wall(-2, 2, -14, 0, -1.5, 1.5)
			pond(0.4, 2, -15.5, -17.5, 0)
			barrel(-1.2, -17.2, 0)
			sand(-2, -0.4, -19.6, -21, 0)
			set_cup(0.9, -19.4, 0)
			palm(2.7, -3, 2.4)
			palm(-3.1, -17, 0, 2.0, 0.5, 0.4)
		10: # Loop the Plank: round the loop, then a plank with no rails
			set_tee(-0.3, -2.0, 0, PI)
			floor_rect(-0.8, 0.2, 0.5, -9, 0, "sw")
			loop(-0.3, -9, 0, 0.55, 1.2, 3.2, 4.4)
			floor_rect(0.4, 1.4, -9, -11.5, 0, "e")
			_loop_walls(-0.3, -9, 1.2, 0.5, -11.5)
			floor_rect(0.5, 1.3, -11.5, -15, 0, "")
			floor_rect(-1, 3, -15, -20.5, 0, "nwe")
			_gap_wall(-1, 3, -15, 0, 0.5, 1.3)
			barrel(0.9, -17.4, 0, 0.22)
			set_cup(2.0, -18.8, 0)
			way(0.9, -15.8, 0)
			palm(-1.9, -4, 0)
			palm(4.1, -17, 0, 2.0, 0.5, 2.6)
		11: # Treasure Island: round the corner, onto the beach, in through the gap in the barrels
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -7, 0, "swe")
			floor_rect(-1.5, 1.5, -7, -10, 0, "nw")
			floor_rect(1.5, 9, -7, -10, 0, "ns")
			floor_rect(9, 14, -4.5, -12.5, 0, "nse")
			_wall(Vector3(9 - WT * 0.5, WH * 0.5, -5.75), Vector3(WT, WH, 2.5))
			_wall(Vector3(9 - WT * 0.5, WH * 0.5, -11.25), Vector3(WT, WH, 2.5))
			sand(9, 10.4, -10, -12.5, 0)
			pond(12.6, 14, -10.9, -12.5, 0)
			for k in 7:
				var a := PI * 0.5 + 0.55 + k * (TAU - 1.1) / 6.0   # a ring open to the south
				barrel(12.0 + cos(a) * 0.95, -9.0 + sin(a) * 0.95, 0, 0.2)
			set_cup(12.0, -9.0, 0)
			way(0, -8.5, 0)
			way(9.8, -7.7, 0)
			way(12.0, -6.6, 0)
			palm(-2.7, -9, 0)
			palm(15.1, -6, 0, 2.3, 0.6, 3.0)
			palm(6, -11.6, 0, 1.7, 0.4, 1.2)
		12: # Crab Alley: a narrow lane, crabs and a turning bar
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.2, 1.2, 0.5, -20, 0, "nswe")
			slider(0, -5, 0, 0.7, 0.7, 1.4, 0.0, crab)
			#spinner(0, -9.5, 0, 1.5, 1.2)
			spinner(0, -9.5, 0, 1.2, 1.0)   # the test player needed 8 against the longer, quicker bar
			slider(0, -13.5, 0, 0.7, 0.7, 1.6, PI, Color("#f0763a"))
			#sand(-1.2, 1.2, -15.5, -16.5, 0)   # three movers are enough: with the sand the test player took 7-8
			set_cup(0.4, -18.6, 0)
			palm(-2.3, -6, 0)
			palm(2.3, -15, 0, 1.8, 0.4, 2.4)
		13: # Whirlpool: two holes in the deck; only one comes out by the flag
			set_tee(0, -2.0, 0, PI)
			floor_rect(-2, 2, 0.5, -9, 0, "nswe")
			pond(-0.6, 0.6, -4.6, -6.4, 0)
			slider(-1.2, -6.4, 0, 0.6, 0.45, 2.0, 0.0, crab)
			tunnel(-1.2, -7.8, 0, -1.0, -15.4, 0, PI, 1.3)
			tunnel(1.3, -7.8, 0, 1.3, -13.0, 0, PI, 1.0)
			floor_rect(-2, 2, -12, -19, 0, "nswe")
			sand(0.4, 2, -13.6, -16, 0)
			barrel(0.0, -16.6, 0, 0.22)
			set_cup(-0.7, -17.5, 0)
			way(-1.3, -4.4, 0)
			way(-1.2, -7.8, 0)
			palm(-3.1, -4, 0)
			palm(3.1, -15, 0, 2.0, 0.5, 2.9)
		14: # Powder Keg: a boost, a ramp, a jump onto a deck full of barrels
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.0, 1.0, 0.5, -5.5, 0, "swe")
			booster(-0.6, 0.6, -3.6, -4.8, 0, PI, 7.6)
			ramp(-1.0, 1.0, -5.5, -7.5, 0, 0.6)
			floor_rect(-2, 2, -10, -18, 0, "nwe")
			sand(-2, 2, -11.8, -13.0, 0)
			barrel(-1.1, -14.6, 0)
			barrel(1.1, -14.6, 0)
			barrel(0.35, -15.3, 0, 0.22)
			set_cup(-0.7, -16.6, 0)
			palm(-2.2, -4, 0)
			palm(3.2, -13, 0, 2.0, 0.5, 2.5)
		15: # Crosscurrents: round two corners, then two tides pulling opposite ways
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -6, 0, "swe")
			floor_rect(-1.5, 1.5, -6, -9, 0, "ne")
			floor_rect(-6, -1.5, -6, -9, 0, "ns")
			floor_rect(-9, -6, -6, -9, 0, "sw")
			floor_rect(-9, -6, -9, -19.5, 0, "nwe")
			tide(-9, -6, -10.0, -11.4, 0, PI * 0.5)
			pond(-6.5, -6, -11.6, -12.8, 0)
			tide(-9, -6, -12.2, -13.6, 0, -PI * 0.5)
			pond(-9, -8.5, -13.8, -15.0, 0)
			barrel(-7.0, -16.4, 0, 0.22)
			set_cup(-7.6, -18.2, 0)
			way(0, -7.6, 0)
			way(-8.6, -7.6, 0)
			palm(2.7, -8, 0)
			palm(-4, -10.4, 0, 1.8, 0.5, 1.0)
			palm(-10.2, -8, 0, 2.1, 0.5, 0.2)
		16: # The Old Mill: past the sails, then down the tunnel to the top deck
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -11.2, 0, "nswe")
			windmill(0, -6, 0)
			barrel(0.75, -8.8, 0, 0.22)
			barrel(-0.75, -8.8, 0, 0.22)
			tunnel(0.0, -9.7, 0, 0.0, -15.0, 1.0, PI, 1.4)
			floor_rect(-2, 2, -14, -20.5, 1.0, "nswe")
			spinner(0, -17.2, 1.0, 2.0, 1.4)
			set_cup(-0.9, -19.0, 1.0)
			way(0, -7.8, 0)
			way(0.0, -9.7, 0)
			palm(-2.6, -9, 0)
			palm(3.1, -17, 1.0, 2.0, 0.5, 2.7)
		17: # Captain's Finale: the gun, a current, the climb, then an island green between two ponds
			set_tee(0, -2.0, 0, PI)
			floor_rect(-1.5, 1.5, 0.5, -7.6, 0, "nswe")
			cannon(0, -6.0, 0, Vector3(0, 0.8, -13.2))
			floor_rect(-2, 2, -12, -17, 0.8, "swe")
			_gap_wall(-2, 2, -17, 0.8, -1.0, 1.0, -1.0)
			tide(-2, 2, -14.2, -15.6, 0.8, PI * 0.5)
			ramp(-1.0, 1.0, -17, -20, 0.8, 1.5)
			floor_rect(-2, 2, -20, -26.5, 1.5, "nwe")
			_gap_wall(-2, 2, -20, 1.5, -1.0, 1.0)
			pond(-2, -0.7, -21.6, -23.6, 1.5)
			pond(0.7, 2, -21.6, -23.6, 1.5)
			barrel(-0.8, -25.0, 1.5, 0.2)
			barrel(0.8, -25.0, 1.5, 0.2)
			sand(-0.6, 0.6, -25.6, -26.5, 1.5)
			set_cup(0, -24.9, 1.5)
			way(0, -5.6, 0)
			way(0, -16.5, 0.8)
			way(0, -20.8, 1.5)
			palm(-2.6, -3, 0)
			palm(3.1, -14, 0.8, 2.0, 0.5, 2.8)
			palm(-3.1, -24, 1.5, 2.3, 0.6, 0.4)

## Scenery around the course (owner 2026-12-09: sprites, decorations, balloons;
## 2026-12-12: more detail: floating grass islands, proper balloons with
## strings that bob together, hot-air balloons, birds, bunting, a rainbow).
## Placed outside the floors' bounding box so nothing ever touches the ball's path.
## 2026-12-21 (owner: "more detail for sprites, decorations, balloons"): balloon bunches tied to
## a gift or drifting free (plain, polka-dot and foil-star balloons on real strings), kites,
## pinwheels, candy canes, cupcakes, toadstool houses, butterflies, an airship, a numbered tee
## sign, balloon posts by the cup, daisies in the grass; scenery casts no shadows.
func _decorate(i: int) -> void:
	if bx0 > bx1:
		return
	_deco = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 + i
	var cloud := _toon(Color("#fdf7ff"), false)
	var n := 0
	var tries := 0
	while n < 28 and tries < 260:
		tries += 1
		var p := Vector3(rng.randf_range(bx0 - 6.5, bx1 + 6.5), 0, rng.randf_range(bz0 - 6.0, bz1 + 5.0))
		if p.x > bx0 - 1.6 and p.x < bx1 + 1.6 and p.z > bz0 - 1.6 and p.z < bz1 + 1.6:
			continue
		n += 1
		var c: Color = CANDY[rng.randi() % CANDY.size()]
		var kind := rng.randi() % 14
		match kind:
			0:  # balloon bunch tied to a gift on a little island
				_balloon_bunch(p, rng, true)
			1:  # a bunch that got away, drifting above
				_balloon_bunch(Vector3(p.x, rng.randf_range(1.8, 3.2), p.z), rng, false)
			2:  # lollipop tree on a cloud puff
				_mesh(_sphere(0.9, true), cloud, p + Vector3(0, -0.3, 0)).scale = Vector3(1, 0.5, 1)
				lolly_tree(p.x, p.z, 0, c)
			3:  # mushroom on a little floating island
				_island(p, 0.75)
				_mesh(_cyl(0.12, 0.16, 0.5, 10), _toon(Color("#fff3d6")), p + Vector3(0, 0.25, 0))
				_mesh(_sphere(0.5, true), _toon(Color("#ff4f6d")), p + Vector3(0, 0.5, 0))
				for d in 4:
					var a := d * TAU / 4.0 + 0.4
					_mesh(_sphere(0.07), _toon(Color.WHITE, false), p + Vector3(cos(a) * 0.3, 0.68, sin(a) * 0.3))
			4:  # gift boxes on an island
				_island(p, 0.85)
				_gift(p + Vector3(-0.1, 0, 0.05), c, 0.6)
				_gift(p + Vector3(0.38, 0, -0.3), CANDY[rng.randi() % CANDY.size()], 0.34)
			5:  # ice-cream cone stuck in an island
				_island(p, 0.7)
				_ice_cream(p, c, CANDY[rng.randi() % CANDY.size()])
			6:  # bunting: two candy poles with a string of pennants
				_bunting(p, rng.randf() * PI, rng)
			7:  # hot-air balloon drifting further out
				var far := Vector3(p.x, rng.randf_range(2.5, 5.0), p.z)
				far += Vector3(p.x - (bx0 + bx1) / 2.0, 0, p.z - (bz0 + bz1) / 2.0).normalized() * 4.0
				_hot_air(far, c, rng.randf() * TAU)
			8:  # flower patch on an island, butterflies over it
				_island(p, 0.9)
				for f in 5:
					flower(p.x + rng.randf_range(-0.5, 0.5), p.z + rng.randf_range(-0.5, 0.5), 0, CANDY[rng.randi() % CANDY.size()])
				for b in 2:
					_butterfly(p + Vector3(0, 0.55 + b * 0.25, 0), CANDY[rng.randi() % CANDY.size()], rng.randf() * TAU, 0.9 + b * 0.5)
			9:  # two pinwheels turning in the breeze
				_island(p, 0.6)
				_pinwheel(p + Vector3(-0.2, 0, 0), 1.2, rng)
				_pinwheel(p + Vector3(0.25, 0, 0.15), 0.8, rng)
			10:  # candy canes
				_island(p, 0.6)
				_candy_cane(p + Vector3(-0.15, 0, 0), 1.3, rng.randf() * TAU)
				_candy_cane(p + Vector3(0.25, 0, 0.1), 0.9, rng.randf() * TAU)
			11:  # a cupcake as big as a bush
				_island(p, 0.7)
				_cupcake(p, c)
			12:  # a kite pegged to an island
				_kite(p, c, rng)
			_:  # toadstool house, its window lit
				_toadstool_house(p, Color("#ff4f6d") if rng.randi() % 2 == 0 else c)
	# A flock of birds circling high over the hole, and an airship far out.
	var mid := Vector3((bx0 + bx1) / 2.0, 0, (bz0 + bz1) / 2.0)
	_no_occ = true
	for b in 3:
		_bird(mid + Vector3(0, 5.0 + b * 0.4, 0), 6.0 + b * 1.3, 0.35 + b * 0.05, b * 0.9)
	_blimp(mid, rng)
	_no_occ = false
	_rainbow(Vector3(mid.x + rng.randf_range(-4, 4), min_y - 4.0, bz0 - 16.0))
	_tee_sign(i)
	_cup_posts()
	_daisies(rng)
	_deco = false

func _floor_at(v: Vector3) -> Variant:
	for f in floors:
		if (f[0] as Rect2).has_point(Vector2(v.x, v.z)) and absf(float(f[1]) - v.y) < 0.1:
			return f[0]
	return null

func _on_floor(v: Vector3, margin: float) -> bool:
	for f in floors:
		if (f[0] as Rect2).grow(margin).has_point(Vector2(v.x, v.z)):
			return true
	return false

## One balloon in group `g` at q: 0-2 plain, 3 polka dots, 4 a gold foil star.
func _balloon_at(g: Node3D, q: Vector3, col: Color, style: int) -> void:
	if style == 4:
		var st := _mesh(_star_mesh(), _star_mat(Color("#ffd93f")), q, g)
		st.scale = Vector3.ONE * 0.42
		st.rotation.y = q.x * 3.0
		return
	var bal := _mesh(_sphere(0.34), _toon(col), q, g)
	bal.scale = Vector3(1, 1.2, 1)
	var shine := _mesh(_sphere(0.08), _toon(Color(1, 1, 1), false), q + Vector3(-0.13, 0.17, 0.2), g)
	shine.scale = Vector3(1, 1.5, 1)
	_mesh(_cyl(0.0, 0.06, 0.08, 8), _toon(col.darkened(0.2), false), q + Vector3(0, -0.43, 0), g)
	if style == 3:
		for k in 6:
			var a := k * TAU / 6.0
			_mesh(_sphere(0.05), _toon(Color.WHITE, false), q + Vector3(cos(a) * 0.3, 0.17 if k % 2 == 0 else -0.15, sin(a) * 0.3), g)

## A bunch of balloons whose strings meet in one knot: tied to a gift on a little island, or
## drifting free with a name tag. The whole bunch sways from the knot (strings and all).
## (Before: loose balloons, each bobbing on a string that ended in mid-air.)
func _balloon_bunch(p: Vector3, rng: RandomNumberGenerator, tied: bool) -> void:
	var knot := p
	if tied:
		_island(p, 0.6)
		_gift(p, CANDY[rng.randi() % CANDY.size()], 0.3)
		knot = p + Vector3(0, 0.3, 0)
	var g := Node3D.new()
	g.position = knot
	course.add_child(g)
	var count := rng.randi_range(3, 5)
	var white := _toon(Color.WHITE, false)
	for b in count:
		var a := b * TAU / count + rng.randf() * 0.6
		var q := Vector3(cos(a) * rng.randf_range(0.25, 0.6), rng.randf_range(1.5, 2.3) - (0.0 if tied else 0.6), sin(a) * rng.randf_range(0.25, 0.6))
		_balloon_at(g, q, CANDY[rng.randi() % CANDY.size()], rng.randi() % 5)
		_rod(g, Vector3.ZERO, q - q.normalized() * 0.46, 0.007, white)
	if not tied:
		_mesh(_box_mesh(Vector3(0.12, 0.16, 0.02)), _toon(Color("#fff3d6")), Vector3(0, -0.1, 0), g)
		movers.append({"body": g, "kind": "bob", "base": knot, "phase": rng.randf() * TAU})
	movers.append({"body": g, "kind": "sway", "phase": rng.randf() * TAU, "amp": 0.07 if tied else 0.12, "speed": rng.randf_range(0.8, 1.3)})

func _pinwheel(p: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	_mesh(_cyl(0.025, 0.03, h, 6), _toon(Color("#fff3d6")), p + Vector3(0, h / 2.0, 0))
	var hub := Node3D.new()
	hub.position = p + Vector3(0, h, 0.06)
	hub.rotation.y = rng.randf_range(-0.6, 0.6)
	course.add_child(hub)
	var first := rng.randi() % CANDY.size()
	for k in 4:
		var a := k * PI / 2.0
		var pm := PrismMesh.new()
		pm.size = Vector3(0.3, 0.34, 0.02)
		pm.left_to_right = 0.0
		var blade := _mesh(pm, _toon(CANDY[(first + k) % CANDY.size()], false), Vector3(0, 0.17, 0).rotated(Vector3.BACK, a), hub)
		blade.rotation.z = a
	_mesh(_sphere(0.05), _toon(Color("#ffd93f"), false), Vector3(0, 0, 0.02), hub)
	movers.append({"body": hub, "kind": "spin_z", "speed": rng.randf_range(2.5, 4.5)})

func _candy_cane(p: Vector3, h: float, yaw: float) -> void:
	var m := _stripes(Color("#ff4f6d"), Color.WHITE, 10)
	_mesh(_cyl(0.07, 0.07, h, 10), m, p + Vector3(0, h / 2.0, 0))
	var dir := Vector3(cos(yaw), 0, sin(yaw))
	var top := p + Vector3(0, h, 0)
	var prev := top
	for k in range(1, 6):
		var a := k * PI / 5.0
		var q := top + dir * (0.22 * (1.0 - cos(a))) + Vector3(0, sin(a) * 0.22, 0)
		_rod(course, prev, q, 0.07, m)
		prev = q

func _cupcake(p: Vector3, col: Color) -> void:
	_mesh(_cyl(0.34, 0.24, 0.34, 14), _stripes(col, col.lightened(0.45), 12), p + Vector3(0, 0.17, 0))
	for k in 3:
		var fr := _mesh(_sphere(0.36 - k * 0.1), _toon(Color("#fff3f8")), p + Vector3(0, 0.4 + k * 0.17, 0))
		fr.scale = Vector3(1, 0.6, 1)
	_mesh(_sphere(0.075), _toon(Color("#e8143c")), p + Vector3(0, 0.88, 0))
	for k in 7:
		var a := k * TAU / 7.0
		var sp := _mesh(_box_mesh(Vector3(0.07, 0.02, 0.02)), _toon(CANDY[k % CANDY.size()], false), p + Vector3(cos(a) * 0.27, 0.5 + (k % 2) * 0.13, sin(a) * 0.27))
		sp.rotation.y = a * 2.0

## A diamond kite on a long string pegged to an island; kite and string sway together.
func _kite(p: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	_island(p, 0.5)
	_mesh(_cyl(0.03, 0.03, 0.3, 6), _toon(Color("#a8744a")), p + Vector3(0, 0.15, 0))
	var g := Node3D.new()
	g.position = p + Vector3(0, 0.3, 0)
	course.add_child(g)
	var top := Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(3.0, 4.2), rng.randf_range(-1.2, 1.2))
	var white := _toon(Color.WHITE, false)
	_rod(g, Vector3.ZERO, top, 0.006, white)
	var k := Node3D.new()
	k.position = top
	k.rotation = Vector3(-0.5, rng.randf() * TAU, 0)
	k.scale = Vector3(1, 1.3, 1)
	g.add_child(k)
	_mesh(_box_mesh(Vector3(0.55, 0.55, 0.02)), _toon(col), Vector3.ZERO, k).rotation.z = PI / 4.0
	_mesh(_box_mesh(Vector3(0.025, 0.78, 0.03)), white, Vector3(0, 0, 0.012), k)
	_mesh(_box_mesh(Vector3(0.78, 0.025, 0.03)), white, Vector3(0, 0, 0.012), k)
	var prev := Vector3(0, -0.39, 0)
	for t in 5:
		var q := prev + Vector3(sin(t * 1.3) * 0.12, -0.2, 0)
		_rod(k, prev, q, 0.006, white)
		var pm := PrismMesh.new()
		pm.size = Vector3(0.14, 0.1, 0.02)
		_mesh(pm, _toon(CANDY[(t + rng.randi()) % CANDY.size()], false), q, k)
		prev = q
	movers.append({"body": g, "kind": "sway", "phase": rng.randf() * TAU, "amp": 0.05, "speed": 0.7})

func _toadstool_house(p: Vector3, col: Color) -> void:
	_island(p, 0.95)
	_mesh(_cyl(0.36, 0.42, 0.6, 14), _toon(Color("#fff3d6")), p + Vector3(0, 0.3, 0))
	var cap := _mesh(_sphere(0.78, true), _toon(col), p + Vector3(0, 0.55, 0))
	cap.scale = Vector3(1, 0.85, 1)
	for d in 5:
		var a := d * TAU / 5.0 + 0.3
		_mesh(_sphere(0.1), _toon(Color.WHITE, false), p + Vector3(cos(a) * 0.46, 1.06, sin(a) * 0.46))
	_mesh(_box_mesh(Vector3(0.2, 0.34, 0.05)), _toon(Color("#a8744a")), p + Vector3(0, 0.17, 0.4))
	_mesh(_sphere(0.022), _toon(Color("#ffcf3f"), false), p + Vector3(0.06, 0.17, 0.43))
	var win := _mesh(_sphere(0.1), _flat(Color("#ffe14f")), p + Vector3(0.27, 0.38, 0.28))
	win.scale = Vector3(1, 1, 0.4)
	win.rotation.y = 0.75
	_mesh(_cyl(0.06, 0.07, 0.3, 8), _toon(Color("#fff3d6")), p + Vector3(-0.3, 1.15, -0.1))
	for k in 2:
		var puff := _mesh(_sphere(0.09 + k * 0.04), _toon(Color("#fdf7ff"), false), p + Vector3(-0.3 + k * 0.06, 1.45 + k * 0.24, -0.1))
		movers.append({"body": puff, "kind": "bob", "base": puff.position, "phase": k * 1.4, "amp": 0.05, "speed": 1.2})

## A butterfly (body + two flapping wings) circling a flower patch.
func _butterfly(center: Vector3, col: Color, phase: float, speed: float) -> void:
	var pivot := Node3D.new()
	pivot.position = center
	course.add_child(pivot)
	var g := Node3D.new()
	g.position = Vector3(0.45, 0, 0)
	pivot.add_child(g)
	_mesh(_sphere(0.025), _toon(Color("#2a1e3a"), false), Vector3.ZERO, g).scale = Vector3(1, 1, 2.6)
	var wings: Array = []
	for sd in [-1.0, 1.0]:
		wings.append(_mesh(_box_mesh(Vector3(0.12, 0.008, 0.14)), _toon(col, false), Vector3(sd * 0.07, 0.01, 0), g))
	movers.append({"body": pivot, "kind": "orbit", "speed": speed, "wings": wings, "phase": phase})

## An airship cruising a wide circle round the hole.
func _blimp(mid: Vector3, rng: RandomNumberGenerator) -> void:
	var pivot := Node3D.new()
	pivot.position = mid + Vector3(0, 8.5, 0)
	course.add_child(pivot)
	var g := Node3D.new()
	g.position = Vector3(24, 0, 0)   # nose along -z: the way the circle turns
	pivot.add_child(g)
	var col: Color = CANDY[rng.randi() % CANDY.size()]
	_mesh(_sphere(1.0), _stripes(col, Color("#fff6e0"), 4), Vector3.ZERO, g).scale = Vector3(1, 1, 2.6)
	_mesh(_box_mesh(Vector3(0.08, 1.3, 0.8)), _toon(col.darkened(0.15)), Vector3(0, 0, 2.2), g)
	_mesh(_box_mesh(Vector3(1.9, 0.08, 0.8)), _toon(col.darkened(0.15)), Vector3(0, 0, 2.2), g)
	_mesh(_box_mesh(Vector3(0.5, 0.36, 1.1)), _toon(Color("#b07a44")), Vector3(0, -1.05, 0), g)
	for k in 3:
		for sd in [-1.0, 1.0]:
			_mesh(_box_mesh(Vector3(0.02, 0.14, 0.2)), _flat(Color("#ffe14f")), Vector3(sd * 0.25, -1.0, -0.33 + k * 0.33), g)
	movers.append({"body": pivot, "kind": "orbit", "speed": 0.05, "wings": [], "phase": rng.randf() * TAU})

## A wooden sign with the hole's number beside the tee.
func _tee_sign(i: int) -> void:
	var r = _floor_at(tee)
	if r == null:
		return
	var side := -1.0
	var p := Vector3((r as Rect2).position.x - 0.75, tee.y, tee.z - 0.7)
	if _on_floor(p, 0.4):
		side = 1.0
		p.x = (r as Rect2).end.x + 0.75
		if _on_floor(p, 0.4):
			return
	_island(p, 0.4)
	_mesh(_cyl(0.035, 0.035, 0.7, 6), _toon(Color("#a8744a")), p + Vector3(0, 0.35, 0))
	var board := Node3D.new()
	board.position = p + Vector3(0, 0.86, 0)
	board.rotation.y = -side * 0.45   # turned towards the tee
	course.add_child(board)
	_mesh(_box_mesh(Vector3(0.52, 0.44, 0.05)), _toon(Color("#fff3d6")), Vector3.ZERO, board)
	var l := Label3D.new()
	l.text = str(i + 1)
	l.font_size = 96
	l.pixel_size = 0.0036
	l.modulate = Color("#ff4f6d")
	l.outline_modulate = Color("#2a1e3a")
	l.outline_size = 14
	l.position = Vector3(0, 0, 0.03)
	board.add_child(l)

## Two striped posts flying balloons either side of the green, level with the cup.
func _cup_posts() -> void:
	var r = _floor_at(cup)
	if r == null:
		return
	var rc: Rect2 = r
	var spots := [Vector3(rc.position.x - 0.62, cup.y, cup.z), Vector3(rc.end.x + 0.62, cup.y, cup.z)]
	if _on_floor(spots[0], 0.38) or _on_floor(spots[1], 0.38):
		spots = [Vector3(cup.x, cup.y, rc.position.y - 0.62), Vector3(cup.x, cup.y, rc.end.y + 0.62)]
	var white := _toon(Color.WHITE, false)
	for s: Vector3 in spots:
		if _on_floor(s, 0.38):
			continue
		_island(s, 0.36)
		_mesh(_cyl(0.045, 0.045, 1.5, 8), _stripes(wall_col, Color.WHITE, 6), s + Vector3(0, 0.75, 0))
		var g := Node3D.new()
		g.position = s + Vector3(0, 1.5, 0)
		course.add_child(g)
		for b in 3:
			var a := b * TAU / 3.0 + s.x
			var q := Vector3(cos(a) * 0.28, 0.55 + (b % 2) * 0.25, sin(a) * 0.28)
			_balloon_at(g, q, CANDY[(hole_i + b * 2) % CANDY.size()], 0)
			_rod(g, Vector3.ZERO, q - q.normalized() * 0.44, 0.007, white)
		movers.append({"body": g, "kind": "sway", "phase": s.x, "amp": 0.08, "speed": 1.1})

## Daisies dotted over the grass: one MultiMesh (flat discs, nothing to hit; sand, ponds and
## boost pads lie over them).
func _daisies(rng: RandomNumberGenerator) -> void:
	var spots: Array = []
	for f in floors:
		var r: Rect2 = f[0]
		for k in clampi(int(r.get_area() * 0.6), 3, 26):
			var v := Vector2(rng.randf_range(r.position.x + 0.15, r.end.x - 0.15), rng.randf_range(r.position.y + 0.15, r.end.y - 0.15))
			if v.distance_to(Vector2(cup.x, cup.z)) < 0.5 or v.distance_to(Vector2(tee.x, tee.z)) < 0.5:
				continue
			spots.append(Vector3(v.x, float(f[1]) + 0.004, v.y))
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _cyl(0.035, 0.035, 0.004, 6)
	mm.instance_count = spots.size()
	var cols := [Color.WHITE, Color("#ffe9f4"), Color("#fff7b0")]
	for k in spots.size():
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), spots[k]))
		mm.set_instance_color(k, cols[rng.randi() % cols.size()])
	if not mats.has("daisy"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mats["daisy"] = m
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mats["daisy"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	course.add_child(mi)

## Balloons let go from the cup when the ball drops (twice as many for a hole in one).
func _release_balloons(at: Vector3, count: int) -> void:
	_no_occ = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var white := _toon(Color.WHITE, false)
	for k in count:
		var g := Node3D.new()
		g.position = at + Vector3(rng.randf_range(-0.7, 0.7), 0.25, rng.randf_range(-0.7, 0.7))
		g.scale = Vector3.ONE * 0.3   # party size: the camera sits close to the cup
		course.add_child(g)
		_balloon_at(g, Vector3.ZERO, CANDY[rng.randi() % CANDY.size()], 4 if k % 5 == 4 else 0)
		_rod(g, Vector3(0, -0.46, 0), Vector3(0, -1.3, 0), 0.008, white)
		movers.append({"body": g, "kind": "rise", "speed": rng.randf_range(0.9, 1.7), "phase": rng.randf() * TAU, "top": at.y + 14.0})
	_no_occ = false

## A floating grass island: a green top on a rocky cone (ground props stood
## in mid-air before).
func _island(p: Vector3, r: float) -> void:
	_mesh(_cyl(r, r * 0.92, 0.16, 16), _toon(Color("#5fd35f")), p + Vector3(0, -0.08, 0))
	_mesh(_cyl(r * 0.9, 0.05, r * 1.3, 12), _toon(Color("#a0785a")), p + Vector3(0, -0.16 - r * 0.65, 0))
	_mesh(_sphere(r * 0.25), _toon(Color("#8a8f99")), p + Vector3(r * 0.4, -0.3, r * 0.3))

func _gift(p: Vector3, col: Color, s: float) -> void:
	var h := s * 0.85
	_mesh(_box_mesh(Vector3(s, h, s)), _toon(col), p + Vector3(0, h / 2.0, 0))
	_mesh(_box_mesh(Vector3(s * 1.04, h * 1.01, s * 0.2)), _toon(Color("#ffffff"), false), p + Vector3(0, h / 2.0, 0))
	_mesh(_box_mesh(Vector3(s * 0.2, h * 1.02, s * 1.04)), _toon(Color("#ffffff"), false), p + Vector3(0, h / 2.0, 0))
	for k in 2:
		var bow := _mesh(_sphere(s * 0.14), _toon(Color("#ffffff")), p + Vector3((k - 0.5) * s * 0.3, h + s * 0.08, 0))
		bow.scale = Vector3(1.3, 0.8, 0.8)

func _ice_cream(p: Vector3, a: Color, b: Color) -> void:
	_mesh(_cyl(0.26, 0.02, 0.8, 12), _toon(Color("#e0a35a")), p + Vector3(0, 0.4, 0))
	_mesh(_sphere(0.27), _toon(a), p + Vector3(0, 0.88, 0))
	_mesh(_sphere(0.22), _toon(b), p + Vector3(0.02, 1.18, 0))
	_mesh(_sphere(0.07), _toon(Color("#e8143c")), p + Vector3(0.0, 1.43, 0))
	for k in 6:
		var ang := k * TAU / 6.0
		_mesh(_box_mesh(Vector3(0.05, 0.02, 0.02)), _toon(CANDY[k % CANDY.size()], false), p + Vector3(cos(ang) * 0.2, 1.05 + (k % 2) * 0.1, sin(ang) * 0.2))

## Two striped poles 3 m apart with a sagging line of triangle pennants.
func _bunting(p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var dir := Vector3(cos(yaw), 0, sin(yaw)) * 1.5
	var a := p - dir
	var b := p + dir
	for e in [a, b]:
		_island(e, 0.45)
		_mesh(_cyl(0.04, 0.04, 1.6, 8), _stripes(Color("#ff4f6d"), Color("#ffffff"), 6), e + Vector3(0, 0.8, 0))
		_mesh(_sphere(0.07), _toon(Color("#ffd93f")), e + Vector3(0, 1.63, 0))
	var count := 8
	for k in count:
		var t := (k + 0.5) / count
		var q := a.lerp(b, t) + Vector3(0, 1.5 - sin(t * PI) * 0.35, 0)
		var pm := PrismMesh.new()
		pm.size = Vector3(0.24, 0.3, 0.02)
		var flag := _mesh(pm, _toon(CANDY[(k + rng.randi()) % CANDY.size()], false), q - Vector3(0, 0.15, 0))
		flag.rotation = Vector3(0, -yaw, PI)
	for k in count:
		var t0 := float(k) / count
		var t1 := float(k + 1) / count
		var q0 := a.lerp(b, t0) + Vector3(0, 1.5 - sin(t0 * PI) * 0.35, 0)
		var q1 := a.lerp(b, t1) + Vector3(0, 1.5 - sin(t1 * PI) * 0.35, 0)
		var seg := _mesh(_cyl(0.01, 0.01, q0.distance_to(q1), 4), _toon(Color.WHITE, false), (q0 + q1) / 2.0)
		seg.look_at_from_position(seg.position, q1, Vector3.UP if absf((q1 - q0).normalized().y) < 0.99 else Vector3.RIGHT)
		seg.rotate_object_local(Vector3.RIGHT, PI / 2.0)

## Hot-air balloon: striped envelope, ropes, a wicker basket; slow bob.
func _hot_air(at: Vector3, col: Color, phase: float) -> void:
	var g := Node3D.new()
	g.position = at
	course.add_child(g)
	_no_occ = true
	var env_m := _mesh(_sphere(1.1), _stripes(col, Color("#fff6e0"), 4), Vector3(0, 0.6, 0), g)
	env_m.scale = Vector3(1, 1.15, 1)
	_mesh(_cyl(0.45, 0.25, 0.4, 16), _toon(col.darkened(0.15)), Vector3(0, -0.55, 0), g)
	for k in 4:
		var ang := k * TAU / 4.0 + PI / 4.0
		var rope := _mesh(_cyl(0.012, 0.012, 0.75, 4), _toon(Color("#5a3a1e"), false), Vector3(cos(ang) * 0.28, -1.05, sin(ang) * 0.28), g)
		rope.rotation = Vector3(sin(ang) * 0.12, 0, -cos(ang) * 0.12)
	_mesh(_box_mesh(Vector3(0.5, 0.36, 0.5)), _toon(Color("#b07a44")), Vector3(0, -1.55, 0), g)
	_mesh(_box_mesh(Vector3(0.54, 0.06, 0.54)), _toon(Color("#7a5230")), Vector3(0, -1.38, 0), g)
	_no_occ = false
	movers.append({"body": g, "kind": "bob", "base": at, "phase": phase, "amp": 0.3, "speed": 0.8})

## A little bird (body + two wings) flying round a circle.
func _bird(center: Vector3, radius: float, speed: float, phase: float) -> void:
	var pivot := Node3D.new()
	pivot.position = center
	course.add_child(pivot)
	var g := Node3D.new()
	g.position = Vector3(radius, 0, 0)
	g.rotation.y = PI   # beak (+z) faces the way the circle turns (-z here)
	pivot.add_child(g)
	var body := _mesh(_sphere(0.12), _toon(Color("#3a3355")), Vector3.ZERO, g)
	body.scale = Vector3(0.8, 0.8, 1.6)
	_mesh(_sphere(0.05), _toon(Color("#ffb347"), false), Vector3(0, 0, 0.2), g)
	var wings: Array = []
	for sd in [-1.0, 1.0]:
		var w := _mesh(_box_mesh(Vector3(0.36, 0.02, 0.14)), _toon(Color("#4a4370")), Vector3(sd * 0.2, 0.02, 0), g)
		wings.append(w)
	pivot.rotation.y = phase
	movers.append({"body": pivot, "kind": "orbit", "speed": speed, "wings": wings, "phase": phase})

## A rainbow standing in the cloud sea behind the hole (its lower half is
## hidden under the clouds).
func _rainbow(at: Vector3) -> void:
	var cols := [Color("#ff5a5a"), Color("#ffa64d"), Color("#ffe14d"), Color("#6ad66a"), Color("#4fc3f7"), Color("#9b7bff")]
	for k in cols.size():
		var t := TorusMesh.new()
		var r_out := 14.0 - k * 0.5
		t.outer_radius = r_out
		t.inner_radius = r_out - 0.5
		t.rings = 48
		t.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(cols[k], 0.75)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at
		mi.rotation.x = PI / 2.0
		course.add_child(mi)

# =====================================================================
# Course 2 pieces (2026-12-23, owner: "make course 2"): Pirate Cove
# =====================================================================
## A wall along the line z with a gap from g0 to g1 (where a narrower lane, plank or ramp joins a
## wider floor). `side`: +1 on a floor's south edge, -1 on its north edge.
func _gap_wall(x0: float, x1: float, z: float, y: float, g0: float, g1: float, side := 1.0) -> void:
	var hy := y + WH * 0.5
	var zc := z + side * WT * 0.5
	if g0 > x0 + 0.01:
		_wall(Vector3((x0 - WT + g0) * 0.5, hy, zc), Vector3(g0 - x0 + WT, WH, WT))
	if x1 > g1 + 0.01:
		_wall(Vector3((g1 + x1 + WT) * 0.5, hy, zc), Vector3(x1 + WT - g1, WH, WT))

## Barrel: stands in the way like a mushroom bumper, a little less springy.
func barrel(x: float, z: float, y: float, r := 0.26) -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(x, y, z)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.7
	pm.friction = 0.1
	body.physics_material_override = pm
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = 0.5
	col.shape = sh
	col.position.y = 0.25
	body.add_child(col)
	_mesh(_cyl(r * 0.9, r * 0.9, 0.5, 12), _toon(Color("#b5793f")), Vector3(0, 0.25, 0), body)
	_mesh(_cyl(r, r, 0.2, 12), _toon(Color("#c98a4e")), Vector3(0, 0.25, 0), body)   # the belly
	for by in [0.09, 0.41]:
		_mesh(_cyl(r * 0.95, r * 0.95, 0.05, 12), _toon(Color("#4a4a55"), false), Vector3(0, by, 0), body)
	_mesh(_cyl(r * 0.78, r * 0.78, 0.02, 12), _toon(Color("#e0a865"), false), Vector3(0, 0.505, 0), body)
	body.set_meta("snd", "wall")
	course.add_child(body)

## Tide: a current across the fairway that pushes the ball sideways for as long as it is on it
## (a boost pad sets a speed; this keeps pushing). Do not stop on one.
func tide(x0: float, x1: float, z0: float, z1: float, y: float, yaw: float, accel := 1.0) -> void:
	var r := Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))
	tides.append([r, y, Vector3(sin(yaw), 0, cos(yaw)), accel])
	_boost_art(r, y, yaw, Color("#1f6fb5"), Color("#bfeaff"))

## Cannon at the north end of a lane: roll the ball onto the pad at its back (heading north) and
## it is loaded and fired in an arc to `to` (a point on another floor), where it lands rolling on
## the way it flew. A firmer putt in = a faster roll out (out_min..out_max m/s).
func cannon(x: float, z: float, y: float, to: Vector3, out_min := 1.2, out_max := 2.4) -> void:
	var pad := Rect2(x - 0.45, z, 0.9, 0.8)
	_boost_art(pad, y, PI, Color("#3a3340"), Color("#ffb347"))
	var breech := Vector3(x, y + 0.3, z - 0.15)
	var flat := Vector3(to.x - x, 0, to.z - (z - 0.9))
	var dir := flat.normalized()
	var up := 0.75   # the barrel's tilt (radians above the ground)
	var axis := (dir * cos(up) + Vector3.UP * sin(up)).normalized()
	var muzzle := breech + axis * 1.15
	spots.append({"kind": "cannon", "pad": pad, "y": y, "breech": breech, "muzzle": muzzle, "to": to,
		"arc": 1.1 + flat.length() * 0.1, "out_min": out_min, "out_max": out_max})
	# the carriage: solid, so a ball that misses the pad does not roll through the gun
	var wood := _toon(Color("#8a5a3a"))
	_static(Vector3(x, y + 0.14, z - 0.5), Vector3(0.8, 0.28, 0.8), 0.0, wood, 0.2, 0.3)
	for sx in [-1.0, 1.0]:
		for sz in [-0.22, -0.78]:
			var wheel := _mesh(_cyl(0.17, 0.17, 0.08, 12), _toon(Color("#5a3a22")), Vector3(x + sx * 0.44, y + 0.17, z + sz))
			wheel.rotation.z = PI * 0.5
	var iron := _toon(Color("#3a3d4a"))
	var g := Node3D.new()
	g.position = breech
	course.add_child(g)
	g.quaternion = Quaternion(Vector3.UP, axis)
	_mesh(_cyl(0.2, 0.27, 1.15, 14), iron, Vector3(0, 0.55, 0), g)
	_mesh(_cyl(0.25, 0.25, 0.1, 14), _toon(Color("#e0a53a")), Vector3(0, 1.1, 0), g)   # a brass ring at the mouth
	_mesh(_sphere(0.27), iron, Vector3(0, -0.02, 0), g)
	# where it lands: a painted ring on the far floor
	_mesh(_cyl(0.34, 0.34, 0.004, 20), _toon(Color("#ffb347"), false), to + Vector3(0, 0.002, 0))
	_mesh(_cyl(0.24, 0.24, 0.006, 20), _grass(), to + Vector3(0, 0.003, 0))

## Smuggler's tunnel: a hole in the floor at (ax, az). A ball that rolls over it (not too fast)
## drops in and pops out of the other end at (bx, bz), rolling the way `out_yaw` points.
func tunnel(ax: float, az: float, ay: float, bx: float, bz: float, by: float, out_yaw: float, out_speed := 1.6) -> void:
	var a := Vector3(ax, ay, az)
	var b := Vector3(bx, by, bz)
	spots.append({"kind": "tunnel", "a": a, "b": b, "yaw": out_yaw, "out": out_speed})
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#7fffd4")
	for e in [[a, true], [b, false]]:
		var p: Vector3 = e[0]
		_mesh(_cyl(0.3, 0.3, 0.004, 20), _toon(Color("#8a5a3a"), false), p + Vector3(0, 0.002, 0))
		_mesh(_cyl(0.21, 0.21, 0.006, 20), _toon(Color("#0c1424"), false), p + Vector3(0, 0.003, 0))
		if e[1]:
			# the way in: a ring of light that blinks
			var ring := _mesh(_cyl(0.25, 0.25, 0.005, 20), glow, p + Vector3(0, 0.0025, 0))
			movers.append({"body": ring, "kind": "pulse", "phase": 0.0})
		else:
			# the way out: an arrow on the floor, pointing where the ball will roll
			var holder := Node3D.new()
			holder.position = p + Vector3(0, 0.012, 0)
			holder.rotation.y = out_yaw
			course.add_child(holder)
			for sx in [-1, 1]:
				var bar := _mesh(_box_mesh(Vector3(0.22, 0.014, 0.06)), glow, Vector3(sx * 0.07, 0, 0.46), holder)
				bar.rotation.y = sx * 0.6

## The ball rolled onto a cannon's pad or over a tunnel's mouth.
func _spot_start(sp: Dictionary) -> void:
	var v := ball.linear_velocity
	ride = {"sp": sp, "t": 0.0, "u": clampf(Vector2(v.x, v.z).length() / 6.0, 0.0, 1.0), "from": ball.global_position}
	still_time = 0.0
	ball.freeze = true
	changed.emit()

func _spot_release(at: Vector3, dir: Vector3, out: float) -> void:
	ride = {}
	ball.visible = true
	ball.global_position = at
	ball.freeze = false
	ball.linear_velocity = dir * out
	ball.angular_velocity = Vector3.UP.cross(dir) * out / BALL_R
	still_time = 0.0

## Carries the ball through a cannon shot (into the breech, a beat inside, then the arc) or a
## tunnel (down the hole, along under the floor, out of the far end).
func _ride_spot(delta: float) -> void:
	var sp: Dictionary = ride.sp
	ride.t = float(ride.t) + delta
	var t: float = ride.t
	var p0: Vector3 = ride.from
	if sp.kind == "cannon":
		var breech: Vector3 = sp.breech
		var muzzle: Vector3 = sp.muzzle
		var land: Vector3 = (sp.to as Vector3) + Vector3(0, BALL_R + 0.004, 0)
		var flat := Vector3(land.x - muzzle.x, 0, land.z - muzzle.z)
		var fly := clampf(flat.length() / 7.0, 0.7, 1.6)
		if t < 0.3:
			ball.global_position = p0.lerp(breech, t / 0.3)
		elif t < 0.7:
			ball.visible = false
			ball.global_position = breech.lerp(muzzle, (t - 0.3) / 0.4)
		else:
			if not ball.visible:
				ball.visible = true
				_confetti(muzzle, [Color("#ffffff"), Color("#d8d8e0"), Color("#ffb347"), Color("#8a8f99")])
				bump.emit("bumper", 1.0)
			var u := (t - 0.7) / fly
			if u >= 1.0:
				_spot_release(land, flat.normalized(), lerpf(float(sp.out_min), float(sp.out_max), float(ride.u)))
				return
			ball.global_position = muzzle.lerp(land, u) + Vector3(0, 4.0 * float(sp.arc) * u * (1.0 - u), 0)
		return
	var a: Vector3 = (sp.a as Vector3) + Vector3(0, BALL_R, 0)
	var b: Vector3 = (sp.b as Vector3) + Vector3(0, BALL_R + 0.004, 0)
	var under := clampf(a.distance_to(b) / 9.0, 0.5, 1.3)
	if t < 0.2:
		ball.global_position = p0.lerp(a - Vector3(0, 0.1, 0), t / 0.2)
	elif t < 0.2 + under:
		ball.visible = false
		ball.global_position = a.lerp(b, (t - 0.2) / under) - Vector3(0, 0.3, 0)
	else:
		var yaw: float = sp.yaw
		bump.emit("wall", 0.4)
		_spot_release(b, Vector3(sin(yaw), 0, cos(yaw)), float(sp.out))

# ---- Pirate Cove scenery
func _islet(p: Vector3, r: float) -> void:
	_mesh(_cyl(r, r * 0.92, 0.16, 16), _toon(Color("#f1d592")), p + Vector3(0, -0.08, 0))
	_mesh(_cyl(r * 0.9, 0.05, r * 1.3, 12), _toon(Color("#b58a5e")), p + Vector3(0, -0.16 - r * 0.65, 0))
	_mesh(_sphere(r * 0.22), _toon(Color("#8a8f99")), p + Vector3(-r * 0.45, -0.02, r * 0.35))

func palm(x: float, z: float, y: float, h := 1.9, lean := 0.5, yaw := 0.0) -> void:
	var g := Node3D.new()
	g.position = Vector3(x, y, z)
	g.rotation.y = yaw
	course.add_child(g)
	var trunk := _toon(Color("#b07a45"))
	var prev := Vector3.ZERO
	for k in 4:
		var u := (k + 1) / 4.0
		var nxt := Vector3(lean * u * u, h * u, 0)
		_rod(g, prev, nxt, 0.075 - k * 0.008, trunk)
		prev = nxt
	var leaf := _toon(Color("#2fa85a"))
	for k in 7:
		var a := k * TAU / 7.0
		var f := _mesh(_sphere(0.5), leaf, prev + Vector3(cos(a) * 0.42, -0.06, sin(a) * 0.42), g)
		f.scale = Vector3(1.0, 0.1, 0.3)
		f.rotation = Vector3(0, -a, -0.45)
	for k in 2:
		_mesh(_sphere(0.075), _toon(Color("#6b4a2a")), prev + Vector3(0.08 - k * 0.16, -0.1, 0.06), g)

func _chest(p: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = yaw
	course.add_child(g)
	_mesh(_box_mesh(Vector3(0.56, 0.3, 0.36)), _toon(Color("#8a5a3a")), Vector3(0, 0.15, 0), g)
	var lid := _mesh(_cyl(0.18, 0.18, 0.56, 10), _toon(Color("#6e4428")), Vector3(0, 0.3, 0), g)
	lid.rotation.z = PI * 0.5
	for sx in [-0.2, 0.2]:
		_mesh(_box_mesh(Vector3(0.06, 0.5, 0.38)), _toon(Color("#e0a53a"), false), Vector3(sx, 0.24, 0), g)
	_mesh(_box_mesh(Vector3(0.1, 0.1, 0.04)), _toon(Color("#ffcf3f"), false), Vector3(0, 0.27, 0.19), g)
	for k in 4:
		_mesh(_cyl(0.06, 0.06, 0.02, 8), _toon(Color("#ffcf3f"), false), Vector3(0.36 + k * 0.05, 0.01 + k * 0.012, 0.2 - k * 0.07), g)

func _torch(p: Vector3, h: float, phase: float) -> void:
	_mesh(_cyl(0.03, 0.04, h, 6), _toon(Color("#8a5a3a")), p + Vector3(0, h * 0.5, 0))
	_mesh(_cyl(0.09, 0.05, 0.14, 8), _toon(Color("#5a3a22")), p + Vector3(0, h + 0.05, 0))
	var fl := _mesh(_sphere(0.1), _flat(Color("#ffb23f"), true), p + Vector3(0, h + 0.2, 0))
	fl.scale = Vector3(0.8, 1.4, 0.8)
	movers.append({"body": fl, "kind": "bob", "base": fl.position, "amp": 0.03, "speed": 9.0, "phase": phase})
	_mesh(_sphere(0.05), _flat(Color("#fff2a8"), true), p + Vector3(0, h + 0.17, 0))

func _crab(p: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = yaw
	course.add_child(g)
	var red := _toon(Color("#e8503a"))
	var body := _mesh(_sphere(0.14), red, Vector3(0, 0.09, 0), g)
	body.scale = Vector3(1.4, 0.6, 1.0)
	for sx in [-1.0, 1.0]:
		_mesh(_sphere(0.07), red, Vector3(sx * 0.22, 0.14, 0.1), g)
		_mesh(_sphere(0.035), _toon(Color.WHITE, false), Vector3(sx * 0.07, 0.2, 0.08), g)
		_mesh(_sphere(0.018), _toon(Color.BLACK, false), Vector3(sx * 0.07, 0.2, 0.11), g)
	movers.append({"body": g, "kind": "bob", "base": g.position, "amp": 0.015, "speed": 5.0, "phase": yaw})

func _sea_rock(p: Vector3, r: float, top: float, sea_y: float) -> void:
	var h := top - sea_y + 0.6
	_mesh(_cyl(r * 0.45, r, h, 7), _toon(Color("#7d8590")), Vector3(p.x, sea_y - 0.6 + h * 0.5, p.z))
	_mesh(_sphere(r * 0.5, true), _toon(Color("#3fa85a")), Vector3(p.x, top - 0.02, p.z)).scale = Vector3(1, 0.4, 1)

func _boat(p: Vector3, yaw: float, s: float, sail: Color, phase: float) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = yaw
	g.scale = Vector3.ONE * s
	course.add_child(g)
	var hull := _mesh(_cyl(0.5, 0.3, 0.36, 6), _toon(Color("#8a5a3a")), Vector3(0, 0.12, 0), g)
	hull.scale = Vector3(0.8, 1, 2.2)
	_mesh(_cyl(0.035, 0.035, 1.6, 6), _toon(Color("#5a3a22")), Vector3(0, 1.0, 0), g)
	var pm := PrismMesh.new()
	pm.size = Vector3(1.0, 1.25, 0.03)
	pm.left_to_right = 0.0
	var sl := _mesh(pm, _toon(sail), Vector3(0, 1.05, 0.52), g)
	sl.rotation.y = -PI * 0.5
	movers.append({"body": g, "kind": "bob", "base": g.position, "amp": 0.07, "speed": 1.2, "phase": phase})

func _ship(p: Vector3, yaw: float, phase: float) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = yaw
	g.scale = Vector3.ONE * 1.7
	course.add_child(g)
	var wood := _toon(Color("#7a4a2c"))
	_mesh(_box_mesh(Vector3(1.2, 0.7, 3.6)), wood, Vector3(0, 0.3, 0), g)
	var bow := PrismMesh.new()
	bow.size = Vector3(1.2, 1.2, 0.7)
	var bw := _mesh(bow, wood, Vector3(0, 0.3, -2.4), g)
	bw.rotation.x = -PI * 0.5
	_mesh(_box_mesh(Vector3(1.24, 0.12, 3.64)), _toon(Color("#e0a53a")), Vector3(0, 0.66, 0), g)
	_mesh(_box_mesh(Vector3(1.2, 0.6, 1.0)), wood, Vector3(0, 0.95, 1.3), g)   # the stern cabin
	var cream := _toon(Color("#fff0d0"))
	for mz in [-0.9, 0.5]:
		_mesh(_cyl(0.05, 0.06, 3.2, 6), _toon(Color("#5a3a22")), Vector3(0, 2.2, mz), g)
		_mesh(_box_mesh(Vector3(1.7, 1.0, 0.04)), cream, Vector3(0, 2.0, mz - 0.1), g)
		_mesh(_box_mesh(Vector3(1.3, 0.7, 0.04)), cream, Vector3(0, 3.05, mz - 0.1), g)
	var fm := PrismMesh.new()
	fm.size = Vector3(0.3, 0.5, 0.02)
	var flag := _mesh(fm, _toon(Color("#e8503a")), Vector3(0, 3.95, 0.75), g)
	flag.rotation = Vector3(0, PI * 0.5, -PI * 0.5)
	movers.append({"body": g, "kind": "bob", "base": g.position, "amp": 0.09, "speed": 0.8, "phase": phase})

func _lighthouse(p: Vector3) -> void:
	_mesh(_sphere(2.0, true), _toon(Color("#7d8590")), p).scale = Vector3(1, 0.5, 1)
	_mesh(_cyl(0.5, 0.8, 4.2, 12), _stripes(Color("#e8503a"), Color("#fff6e8"), 5), p + Vector3(0, 2.9, 0))
	_mesh(_cyl(0.72, 0.72, 0.14, 12), _toon(Color("#3a3d4a")), p + Vector3(0, 5.05, 0))
	_mesh(_cyl(0.4, 0.4, 0.55, 10), _flat(Color("#ffe27a"), true), p + Vector3(0, 5.4, 0))
	_mesh(_cyl(0.0, 0.6, 0.6, 10), _toon(Color("#e8503a")), p + Vector3(0, 5.95, 0))

func _shark(center: Vector3, radius: float, speed: float, phase: float) -> void:
	var pivot := Node3D.new()
	pivot.position = center
	course.add_child(pivot)
	var pm := PrismMesh.new()
	pm.size = Vector3(0.7, 0.7, 0.08)
	pm.left_to_right = 0.2
	var fin := _mesh(pm, _toon(Color("#56607a")), Vector3(radius, 0.3, 0), pivot)
	fin.rotation.y = PI * 0.5
	pivot.rotation.y = phase
	movers.append({"body": pivot, "kind": "orbit", "speed": speed, "wings": [], "phase": phase})

## Scenery of the cove: sand islets with palms, chests, barrels, torches and crabs close by; sea
## stacks; and down on the water sailing boats, a tall ship, a lighthouse and circling fins.
func _decorate_cove(i: int) -> void:
	if bx0 > bx1:
		return
	_deco = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + i
	var sea_y := min_y - 4.0
	var n := 0
	var tries := 0
	while n < 22 and tries < 240:
		tries += 1
		var p := Vector3(rng.randf_range(bx0 - 6.5, bx1 + 6.5), 0, rng.randf_range(bz0 - 6.0, bz1 + 5.0))
		if p.x > bx0 - 1.7 and p.x < bx1 + 1.7 and p.z > bz0 - 1.7 and p.z < bz1 + 1.7:
			continue
		n += 1
		p.y = rng.randf_range(-0.5, 0.3) + min_y * 0.5
		match rng.randi() % 9:
			0, 1:  # palms on a sand islet
				_islet(p, 0.8)
				palm(p.x, p.z, p.y, rng.randf_range(1.6, 2.4), rng.randf_range(0.3, 0.7), rng.randf() * TAU)
				if rng.randi() % 2 == 0:
					palm(p.x + 0.3, p.z - 0.25, p.y, rng.randf_range(1.1, 1.5), 0.35, rng.randf() * TAU)
			2:  # a treasure chest
				_islet(p, 0.7)
				_chest(p, rng.randf() * TAU)
			3:  # barrels and a crate
				_islet(p, 0.8)
				for k in 2:
					_mesh(_cyl(0.2, 0.2, 0.44, 10), _toon(Color("#b5793f")), p + Vector3(-0.2 + k * 0.42, 0.22, 0.05 * k))
					_mesh(_cyl(0.21, 0.21, 0.05, 10), _toon(Color("#4a4a55"), false), p + Vector3(-0.2 + k * 0.42, 0.3, 0.05 * k))
				_mesh(_box_mesh(Vector3(0.36, 0.36, 0.36)), _toon(Color("#c9955a")), p + Vector3(0.05, 0.18, -0.38)).rotation.y = 0.4
			4:  # a sea stack, grass on top
				_sea_rock(p, rng.randf_range(0.7, 1.2), p.y + rng.randf_range(-1.2, 0.6), sea_y)
			5:  # two torches
				_islet(p, 0.6)
				_torch(p + Vector3(-0.2, 0, 0), 1.1, rng.randf() * TAU)
				_torch(p + Vector3(0.25, 0, 0.12), 0.8, rng.randf() * TAU)
			6:  # a line of pennants
				_bunting(p, rng.randf() * PI, rng)
			7:  # a crab on the sand, a palm over it
				_islet(p, 0.75)
				_crab(p + Vector3(0.2, 0, 0.15), rng.randf() * TAU)
				palm(p.x - 0.25, p.z, p.y, 1.5, 0.5, rng.randf() * TAU)
			_:  # rocks and flowers
				_islet(p, 0.7)
				_mesh(_sphere(0.28), _toon(Color("#8a8f99")), p + Vector3(0.1, 0.1, 0)).scale = Vector3(1.2, 0.8, 1)
				for f in 3:
					flower(p.x + rng.randf_range(-0.45, 0.45), p.z + rng.randf_range(-0.45, 0.45), p.y, COVE[rng.randi() % COVE.size()])
	var mid := Vector3((bx0 + bx1) / 2.0, 0, (bz0 + bz1) / 2.0)
	var span := maxf(bx1 - bx0, bz1 - bz0) * 0.5
	for b in 4:
		var ang := rng.randf() * TAU
		var dist := span + rng.randf_range(4.0, 11.0)
		_boat(Vector3(mid.x + cos(ang) * dist, sea_y + 0.05, mid.z + sin(ang) * dist), rng.randf() * TAU, rng.randf_range(1.3, 2.0),
			[Color("#fff0d0"), Color("#e8503a"), Color("#ffb347"), Color("#fff0d0")][b], rng.randf() * TAU)
	var sa := rng.randf_range(-0.5, 0.5) - PI * 0.5   # the tall ship: out beyond the far end of the hole
	_ship(Vector3(mid.x + cos(sa) * (span + 15.0), sea_y + 0.1, mid.z + sin(sa) * (span + 15.0)), rng.randf() * TAU, rng.randf() * TAU)
	var la := sa + (1.1 if rng.randi() % 2 == 0 else -1.1)
	_lighthouse(Vector3(mid.x + cos(la) * (span + 13.0), sea_y, mid.z + sin(la) * (span + 13.0)))
	_no_occ = true
	for s in 2:
		_shark(Vector3(mid.x + (s * 2 - 1) * (span + 5.0), sea_y, mid.z + rng.randf_range(-4, 4)), rng.randf_range(1.5, 2.6), 0.5 + s * 0.2, rng.randf() * TAU)
	for b in 3:
		_bird(mid + Vector3(0, 4.5 + b * 0.5, 0), 5.5 + b * 1.4, 0.3 + b * 0.05, b * 1.3)
	_no_occ = false
	_tee_sign(i)
	_cup_posts()
	_daisies(rng)
	_deco = false

func load_hole(i: int, course_id := 0) -> void:
	hole_i = i
	if course_id != course_i:
		course_i = course_id
		mats.erase("grass")   # each course has its own turf
		set_skin("voodoo" if night else "classic")
	if course:
		course.queue_free()
	course = Node3D.new()
	add_child(course)
	movers.clear()
	occluders.clear()
	occ_boxes.clear()
	floors.clear()
	way_pts.clear()
	faded.clear()
	sands.clear()
	ponds.clear()
	boosts.clear()
	loops.clear()
	tides.clear()
	spots.clear()
	ride = {}
	ball.visible = true
	water_mats.clear()
	min_y = 0.0
	bx0 = 1e9
	bx1 = -1e9
	bz0 = 1e9
	bz1 = -1e9
	#wall_col = CANDY[i % CANDY.size()]
	wall_col = (COVE if course_i == 1 else CANDY)[i % CANDY.size()]
	_build_hole(i)
	if not bare:
		#_decorate(i)
		if course_i == 1:
			_decorate_cove(i)
		else:
			_decorate(i)
		_cloud_sea(Vector3(tee.x, 0, tee.z - 8))
		_place_sky(Vector3(tee.x, 0, tee.z - 8))
	sunk = false
	strokes = 0
	before_putt = {}
	aim_yaw = tee_yaw
	_reset_ball(tee)
	_snap_camera()
	changed.emit()

## Resume: put the ball back where it lay.
func place(p: Vector3, s: int, yaw: float) -> void:
	strokes = s
	aim_yaw = yaw
	_reset_ball(p)
	_snap_camera()
	changed.emit()

func _snap_camera() -> void:
	cam.global_position = _cam_target()

func _cam_target() -> Vector3:
	var fwd := Vector3(sin(aim_yaw), 0, cos(aim_yaw))
	return ball.global_position - fwd * CAM_DIST * cos(cam_pitch) + Vector3(0, CAM_DIST * sin(cam_pitch) + 0.15, 0)

## Anything between the camera and the ball (clouds, trees, the windmill...)
## turns see-through, so the ball is never hidden.
func _fade_occluders() -> void:
	for mi in faded:
		if is_instance_valid(mi):
			mi.transparency = 0.0
			mi.visible = true
	faded.clear()
	var a := cam.global_position
	var b := ball.global_position
	# Still pieces keep the box worked out once per hole (measuring ~700 meshes every frame cost
	# more than drawing them); only pieces that move are measured live.
	if occ_boxes.size() != occluders.size():
		occ_boxes.clear()
		for mi in occluders:
			var par: Node = (mi as Node).get_parent()
			var still: bool = par == course or par is StaticBody3D
			occ_boxes.append((mi.global_transform * mi.get_aabb()).grow(0.05) if still else null)
	for k in occluders.size():
		var mi = occluders[k]
		if not is_instance_valid(mi) or not mi.is_visible_in_tree():
			continue
		var box: AABB = occ_boxes[k] if occ_boxes[k] != null else (mi.global_transform * mi.get_aabb()).grow(0.05)
		if box.has_point(a) or box.intersects_segment(a, b) != null:
			if box.has_point(b) and box.size.y < 0.5:
				continue  # low pieces the ball sits beside (walls, decals)
			mi.transparency = FADE
			# camera inside it: hide it (a faded mesh keeps its ink outline shell, which
			# from inside covers the whole view)
			if box.has_point(a):
				mi.visible = false
			faded.append(mi)

# =====================================================================
# Ball
# =====================================================================
func _build_ball() -> void:
	ball = RigidBody3D.new()
	ball.mass = 0.046
	ball.linear_damp = 0.32
	ball.angular_damp = 0.4
	ball.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.25
	pm.bounce = 0.4
	pm.rough = true
	ball.physics_material_override = pm
	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = BALL_R
	col.shape = sh
	ball.add_child(col)
	ball.contact_monitor = true   # only to hear what it knocks into (_on_ball_hit)
	ball.max_contacts_reported = 4
	ball.body_entered.connect(_on_ball_hit)
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere(BALL_R)
	# a thin ink outline of its own (the course's 0.025 one read as a black ring on a ball this small)
	var bm: StandardMaterial3D = _toon(Color("#fffaf0"), false).duplicate()
	ball_mat = bm
	var bo: StandardMaterial3D = _outline().duplicate()
	bo.grow_amount = 0.008
	bm.next_pass = bo
	mi.material_override = bm
	ball.add_child(mi)
	add_child(ball)
	# Aim guide (was one flat yellow bar): dots that march out from the ball and an
	# arrowhead; its length and colour (green -> yellow -> red) follow the power.
	aim_arrow = Node3D.new()
	add_child(aim_arrow)
	aim_mat = StandardMaterial3D.new()
	aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aim_mat.albedo_color = Color(1, 0.9, 0.2, 0.95)
	var dot := _cyl(0.028, 0.028, 0.006, 12)
	for i in AIM_DOTS:
		var d := MeshInstance3D.new()
		d.mesh = dot
		d.material_override = aim_mat
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aim_arrow.add_child(d)
		aim_dots.append(d)
	var head := PrismMesh.new()
	head.size = Vector3(0.17, 0.15, 0.008)
	aim_head = MeshInstance3D.new()
	aim_head.mesh = head
	aim_head.material_override = aim_mat
	aim_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_head.rotation.x = PI / 2.0   # lies flat, tip pointing along the aim
	aim_arrow.add_child(aim_head)
	# trail: small white puffs left behind while the ball rolls fast
	trail = CPUParticles3D.new()
	trail.amount = 70
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.emitting = false
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.05
	var tm := SphereMesh.new()
	tm.radius = BALL_R * 0.45
	tm.height = BALL_R * 0.9
	tm.radial_segments = 8
	tm.rings = 4
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.vertex_color_use_as_albedo = true
	tm.material = tmat
	trail.mesh = tm
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0.1))
	trail.scale_amount_curve = sc
	var tg := Gradient.new()
	tg.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 0.9, 0.97, 0.0)])
	trail.color_ramp = tg
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)

func _reset_ball(p: Vector3) -> void:
	if sink_tw and sink_tw.is_valid():
		sink_tw.kill()
	ride = {}
	ball.visible = true
	ball.freeze = true
	ball.global_position = p + Vector3(0, BALL_R + 0.01, 0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	last_rest = p
	ball.freeze = false
	still_time = 1.0

## The ball knocked into a wall, a bumper or a moving piece: the bumper's cap squashes, and the
## game script plays the knock (grass and the loop track stay silent).
func _on_ball_hit(body: Node) -> void:
	var kind := str(body.get_meta("snd", "wall"))
	var v := ball.linear_velocity.length()
	if kind == "" or v < 0.5 or sunk:
		return
	if kind == "bumper" and body.has_meta("cap"):
		var cap: MeshInstance3D = body.get_meta("cap")
		var tw := cap.create_tween()
		tw.tween_property(cap, "scale", Vector3(1.3, 0.5, 1.3), 0.06)
		tw.tween_property(cap, "scale", Vector3(1, 0.8, 1), 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	bump.emit(kind, clampf(v / 6.0, 0.15, 1.0))

func at_rest() -> bool:
	return still_time > 0.25 and not sunk and ride.is_empty()

## The loop's pad picked the ball up: remember how fast and how slanted it came, and on which
## side of the track.
func _ride_start(lp: Dictionary) -> void:
	var v := ball.linear_velocity
	var lim: float = float(lp.half) - BALL_R - 0.09
	var u := clampf(Vector2(v.x, v.z).length() / 8.0, 0.0, 1.0)
	ride = {
		"lp": lp, "th": -1.0,
		"off": clampf(ball.global_position.x - float(lp.x), -lim, lim),
		"lean": clampf(atan2(v.x, -v.z), -0.1, 0.1) if v.z < -0.3 else 0.0,
		"v": clampf(-v.z, 1.5, RIDE_V0), "v0": lerpf(5.8, RIDE_V0, u),
		"out": lerpf(float(lp.out_min), float(lp.out_max), u),
		"pos": ball.global_position,   # the ride keeps its own place: a frozen body's is not ours to read back
	}
	still_time = 0.0
	ball.freeze = true
	changed.emit()

## Carries the ball: first along the pad to the loop's mouth (speeding up, easing onto its line),
## then round the corkscrew, then lets it go rolling north. Speed over the loop follows the height
## (v2 = v02 - 2 g h) and eases down to the roll-out speed on the way back down.
func _ride(delta: float) -> void:
	if ride.has("sp"):
		_ride_spot(delta)
		return
	var lp: Dictionary = ride.lp
	var r: float = lp.r
	var off: float = ride.off
	var p: Vector3 = ride.pos
	if float(ride.th) < 0.0:
		ride.v = move_toward(float(ride.v), float(ride.v0), BOOST_ACCEL * delta)
		p.z -= float(ride.v) * delta
		p.x = lerpf(p.x, float(lp.x) + off, minf(1.0, 10.0 * delta))
		p.y = float(lp.y) + BALL_R
		if p.z <= float(lp.z):
			ride.th = 0.0   # (the loop itself runs at v0: a ball that touched only the pad's last inch still makes it round)
		ride.pos = p
		ball.global_position = p
		return
	var th: float = ride.th
	var v0: float = ride.v0
	var v := sqrt(maxf(v0 * v0 - 2.0 * 9.8 * r * (1.0 - cos(th)), 4.0))
	v = lerpf(v, v * float(ride.out) / v0, smoothstep(PI, TAU, th))
	th += v / (r - BALL_R) * delta
	if th >= TAU:
		var out: float = ride.out
		var lean: float = ride.lean
		ride = {}
		ball.global_position = Vector3(float(lp.x) + float(lp.shift) + off, float(lp.y) + BALL_R + 0.004, float(lp.z) - 0.03)
		ball.freeze = false
		var dir := Vector3(sin(lean), 0, -cos(lean))
		ball.linear_velocity = dir * out
		ball.angular_velocity = Vector3.UP.cross(dir) * out / BALL_R
		still_time = 0.0
		return
	ride.th = th
	var n := Vector3(0, cos(th), sin(th))
	ball.global_position = Vector3(float(lp.x) + float(lp.shift) * th / TAU + off, float(lp.y) + r - r * cos(th), float(lp.z) - r * sin(th)) + n * BALL_R

func _physics_process(delta: float) -> void:
	time += delta
	for m in movers:
		var b: Node3D = m.body
		match m.kind:
			"spin_z": b.rotation.z += m.speed * delta
			"spin_y": b.rotation.y += m.speed * delta
			"slide_x": b.position = m.base + Vector3(sin(time * m.speed + m.phase) * m.travel, 0, 0)
			"wave": b.rotation = m.base_rot + Vector3(0, sin(time * 3.0) * 0.25, 0)
			"bob": b.position = m.base + Vector3(0, sin(time * m.get("speed", 2.0) + m.get("phase", 0.0)) * m.get("amp", 0.15), 0)
			"orbit":
				b.rotation.y = m.phase + time * m.speed
				for w in m.wings:
					(w as Node3D).rotation.z = sin(time * 9.0 + m.phase) * 0.5 * (1.0 if (w as Node3D).position.x > 0 else -1.0)
			"pulse": b.visible = fmod(time * 4.0 - m.phase, 3.0) < 1.6
			"sway":
				var sp: float = m.get("speed", 1.0)
				b.rotation.x = sin(time * sp + m.phase) * m.amp
				b.rotation.z = cos(time * sp * 0.83 + m.phase) * m.amp
			"rise":
				b.position += Vector3(sin(time * 2.0 + m.phase) * 0.25, m.speed, 0) * delta
				if b.position.y > m.top:
					b.visible = false
	sky_rays.rotation.z += delta * 0.12
	for wm in water_mats:
		(wm as StandardMaterial3D).uv1_offset = Vector3(time * 0.05, 0, time * 0.03)
	if is_instance_valid(sea_mesh) and sea_mesh.material_override:
		(sea_mesh.material_override as StandardMaterial3D).uv1_offset = Vector3(time * 0.012, time * 0.02, 0)
	if sunk:
		return
	if not ride.is_empty():
		_ride(delta)
		return
	var was_rest := at_rest()
	var v := ball.linear_velocity.length()
	if v < STOP_SPEED:
		still_time += delta
		if still_time > 0.25 and v > 0.0:
			ball.linear_velocity = Vector3.ZERO
			ball.angular_velocity = Vector3.ZERO
			last_rest = ball.global_position - Vector3(0, BALL_R + 0.01, 0)
	else:
		still_time = 0.0
	if was_rest != at_rest():
		changed.emit()
	var bp := ball.global_position
	var bxz := Vector2(bp.x, bp.z)
	var in_sand := false
	for sd in sands:
		if (sd[0] as Rect2).has_point(bxz) and absf(bp.y - BALL_R - sd[1]) < 0.06:
			in_sand = true
	ball.linear_damp = 3.2 if in_sand else 0.32
	for bo in boosts:
		if (bo[0] as Rect2).has_point(bxz) and absf(bp.y - BALL_R - bo[1]) < 0.06:
			var dir: Vector3 = bo[2]
			#if ball.linear_velocity.dot(dir) < bo[3]:
			#	ball.linear_velocity = dir * bo[3]
			#	ball.angular_velocity = Vector3.UP.cross(dir) * bo[3] / BALL_R
			# a firm push instead of a jump to full speed in one tick (2026-12-23); sideways drift fades
			var lv := ball.linear_velocity
			var fwd_v := lv.dot(dir)
			if fwd_v < bo[3]:
				var side := lv - dir * fwd_v
				side.y = 0.0
				lv += dir * minf(bo[3] - fwd_v, BOOST_ACCEL * delta) - side * minf(1.0, 8.0 * delta)
				ball.linear_velocity = lv
				ball.angular_velocity = Vector3.UP.cross(dir) * lv.dot(dir) / BALL_R
	for lp in loops:
		if (lp.pad as Rect2).has_point(bxz) and absf(bp.y - BALL_R - lp.y) < 0.06 and ball.linear_velocity.z < 0.5:
			_ride_start(lp)
			return
	for td in tides:
		if (td[0] as Rect2).has_point(bxz) and absf(bp.y - BALL_R - td[1]) < 0.06:
			if v > STOP_SPEED:   # a rolling ball is carried along; one that has stopped (against a wall) stays put
				ball.linear_velocity += (td[2] as Vector3) * float(td[3]) * delta
	for sp in spots:
		if sp.kind == "cannon":
			if (sp.pad as Rect2).has_point(bxz) and absf(bp.y - BALL_R - sp.y) < 0.06 and ball.linear_velocity.z < 0.5:
				_spot_start(sp)
				return
		elif Vector2(bp.x - sp.a.x, bp.z - sp.a.z).length() < 0.2 and absf(bp.y - BALL_R - sp.a.y) < 0.08 and v < 5.0:
			_spot_start(sp)
			return
	for pd in ponds:
		if (pd[0] as Rect2).has_point(bxz) and absf(bp.y - BALL_R - pd[1]) < 0.08:
			_splash(bp, "Splash! Into the pond. +1")
			return
	var d: Vector3 = bp - cup
	if Vector2(d.x, d.z).length() < CUP_R and absf(d.y - BALL_R) < 0.12 and v < 1.6:
		_sink()
		return
	if bp.y < min_y - 1.5:
		#_splash(Vector3.INF, "Splash into the clouds! +1")
		_splash(Vector3.INF, "Splash into the sea! +1")

func _splash(at: Vector3, txt: String) -> void:
	if at != Vector3.INF:
		_confetti(at, [Color("#ffffff"), Color("#bfe9ff"), Color("#7fd3ff"), Color("#3fb7ff"), Color("#ffffff")])
	strokes += 1
	_reset_ball(last_rest)
	message.emit(txt)
	changed.emit()

func _sink() -> void:
	sunk = true
	ball.freeze = true
	sink_tw = create_tween()
	sink_tw.tween_property(ball, "global_position", cup - Vector3(0, 0.1, 0), 0.25)
	_confetti(cup, [])
	_release_balloons(cup, 14 if strokes == 1 else 7)
	holed.emit(strokes)
	changed.emit()

func _confetti(at: Vector3, cols: Array) -> void:
	var p := CPUParticles3D.new()
	p.position = at + Vector3(0, 0.2, 0)
	p.one_shot = true
	p.amount = 90
	p.lifetime = 1.8
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 50
	p.initial_velocity_min = 3
	p.initial_velocity_max = 5.5
	p.gravity = Vector3(0, -6, 0)
	p.angular_velocity_min = -400
	p.angular_velocity_max = 400
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.04)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray(cols if cols.size() == 5 else [CANDY[0], CANDY[1], CANDY[2], CANDY[3], CANDY[4]])
	p.color_initial_ramp = g
	course.add_child(p)
	p.emitting = true

func _process(delta: float) -> void:
	var fwd := Vector3(sin(aim_yaw), 0, cos(aim_yaw))
	cam.global_position = cam.global_position.lerp(_cam_target(), clampf(delta * (12.0 if dragging else 4.0), 0, 1))
	cam.look_at(ball.global_position + fwd * 1.5 * cos(cam_pitch) + Vector3(0, 0.1, 0), Vector3.UP)
	_fade_occluders()
	var show := at_rest()
	aim_arrow.visible = show
	if show:
		var l := 0.4 + power * 1.6
		aim_arrow.global_position = ball.global_position + Vector3(0, -BALL_R + 0.02, 0)
		aim_arrow.rotation = Vector3(0, aim_yaw, 0)
		var c := Color("#3ee07a").lerp(Color("#ffd23f"), power * 2.0) if power < 0.5 else Color("#ffd23f").lerp(Color("#ff4f6d"), (power - 0.5) * 2.0)
		aim_mat.albedo_color = Color(c, 0.95)
		var march := fmod(Time.get_ticks_msec() / 900.0, 1.0)  # dots creep outward
		for i in AIM_DOTS:
			var u := (i + march) / AIM_DOTS
			var d: MeshInstance3D = aim_dots[i]
			d.position = Vector3(0, 0, BALL_R + 0.06 + u * l)
			var k := 1.0 - u * 0.45
			d.scale = Vector3(k, 1, k)
		aim_head.position = Vector3(0, 0.002, BALL_R + 0.12 + l)
	var speed := ball.linear_velocity.length()
	trail.global_position = ball.global_position
	trail.emitting = (speed > 1.2 or not ride.is_empty()) and not sunk
	if is_instance_valid(beacon):
		var dist := Vector2(ball.global_position.x - cup.x, ball.global_position.z - cup.z).length()
		beacon.visible = dist > 1.2 and not sunk
		beacon_mat.albedo_color.a = 0.16 + 0.08 * sin(Time.get_ticks_msec() / 400.0)
	if night:
		for k in sky_stars.size():
			((sky_stars[k] as MultiMeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.6 + 0.4 * sin(time * 1.7 + k * PI)

## One finger drags the camera round the ball: sideways turns it (the aim
## follows), up/down tilts it. Power is set on the HUD slider and the HIT
## button putts (hit()). Phones send taps twice: mouse events only.
func handle_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
		drag_last = e.position
	elif e is InputEventMouseMotion and dragging:
		var dv: Vector2 = e.position - drag_last
		drag_last = e.position
		aim_yaw -= dv.x / AIM_PX_PER_RAD
		cam_pitch = clampf(cam_pitch + dv.y / PITCH_PX_PER_RAD, PITCH_MIN, PITCH_MAX)
		changed.emit()

func cancel_drag() -> void:
	dragging = false

func turn(amount: float) -> void:
	aim_yaw -= amount
	changed.emit()

func set_power(p: float) -> void:
	power = clampf(p, 0.05, 1.0)

## The HIT button: putt along the arrow at the chosen power.
func hit() -> bool:
	if not at_rest():
		return false
	dragging = false
	putt(aim_yaw, power)
	return true

func putt(yaw: float, p: float) -> void:
	before_putt = {"pos": last_rest, "strokes": strokes}
	aim_yaw = yaw
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	ball.linear_velocity = fwd * p * MAX_POWER
	ball.angular_velocity = Vector3.UP.cross(fwd) * p * MAX_POWER / BALL_R  # start rolling, not skidding
	still_time = 0.0
	strokes += 1
	changed.emit()

## ↩ help: the last putt never happened.
func mulligan() -> bool:
	if before_putt.is_empty() or not at_rest():
		return false
	strokes = int(before_putt.strokes)
	_reset_ball(before_putt.pos)
	before_putt = {}
	changed.emit()
	return true

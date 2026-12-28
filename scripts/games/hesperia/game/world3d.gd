extends Node3D
## Hesperia in 3D (owner 2026-12-12: "Hesperia in 3D", with the Quaternius kits in D:/dev/3d).
## The game still runs on its flat tile map (area.gd, world px); this node SHOWS it as a real 3D place:
## - land: a mesh from the generated heights (ground.gd / terrain_gen), textured by the same ground painter
##   the 2D view uses (rendered into a SubViewport), so grass, sand, sea and the tile-art flowers are unchanged;
## - houses: plaster walls and a pantile gable roof on every drawn house footprint, with the door art;
## - kit models (games/hesperia/models, media/CREDITS.json): trees, palms, rocks, boat, dock posts, chests,
##   barrels, crates, vases and furniture, placed from the map's letters and "props" list;
## - people, the hero and enemies: the owner's sprites, standing upright in the world. art.gd records what
##   each of them drew this frame (Art.captured) and this node shows it on Sprite3D quads.
## The camera looks north at 45 degrees, so the controls are the same as in 2D. 1 tile = 1 metre.
## Dungeons (owner 2026-12-12: "do the dungeons in 3D with the dungeon kit"): Quaternius Modular Dungeon
## walls, floors, arches, columns, torches and fires (models/dungeon/*.obj); plates, push blocks, gates,
## the boss door and the portal are small 3D pieces kept in step with area.gd every frame; bosses report
## their own drawing through Art.note_tex / note_rect.

const Art = preload("res://scripts/games/hesperia/game/art.gd")
const WorldState = preload("res://scripts/games/hesperia/world_state.gd")
const GROUND := preload("res://scripts/games/hesperia/game/ground.gd")
const People := preload("res://scripts/games/hesperia/game/people3d.gd")
const Creatures := preload("res://scripts/games/hesperia/game/creatures3d.gd")
const Guide := preload("res://scripts/games/hesperia/game/guide.gd")
const MODELS := "res://games/hesperia/models/"
const SHADERS := "res://games/hesperia/shaders/"   # graphics pass 2026-12-28: flame, water, roof, plaster, planks, grass
const T := 16.0
const S := 1.0 / 16.0          # metres per world px
const RES := 2                 # land mesh vertices per tile
const WALL_H := 2.5
const HOUSE_H := 3.3            # outdoor houses (rooms and caves keep WALL_H)
const PITCH := deg_to_rad(45.0)
const CAM_DIST := 15.5
const SPRITE_TALL := 1.0 / 0.7071   # upright sprites are seen from 45 degrees above: stretched so they look as drawn

var area
var player
var outdoor := true
var dungeon := false
var _gates: Array = []         # [Node3D, flag] bars shown until the flag is set
var _locks: Array = []         # Node3D bars over the boss room's door while the boss lives
var _plates: Array = []        # [MeshInstance3D, flag]
var _blocks: Array = []        # Node3D per push block, same order as area.blocks
var _flames: Array = []        # MeshInstance3D flames that flicker
var _pools: Array = []         # soft pools of light on floors and walls (torches, hearth, windows): [node, size, flickers]
var _pool_mesh: QuadMesh
var _pool_mats := {}
var _flame_mesh: QuadMesh
var _flame_mat: ShaderMaterial
var _shade := Vector3.ZERO     # x..y = heights a wall's vertex colour runs over, z = how dark its foot is (0 = off)
var _portal: MeshInstance3D
var _lamp: OmniLight3D
var cam: Camera3D
var env: Environment
var gw := 0
var gh := 0
var heights := PackedFloat32Array()
var _models := {}              # name -> {"parts": [[Mesh, Transform3D]], "box": AABB}
var _queue := {}               # name -> Array[Transform3D]
var _sprites: Array = []
var _shadows: Array = []
var _chests := {}              # chest index -> Node3D
var _balls: Array = []         # pooled small spheres: drops and bolts
var _ball_mats := {}
var _sparks: MultiMeshInstance3D
var _shadow_mesh: QuadMesh
var _shadow_mat: StandardMaterial3D
var _focus := Vector3.ZERO
var _t := 0.0
var _hero                      # people3d.gd person for the player; null = the hero stays a sprite
var _npcs: Array = []          # [npc def, person, Label3D talk mark]
var _mark_t := 0.0             # the "!" over people with something for you is worked out twice a second
var _marks := {}
var _cold: Array = []          # cold braziers: [flag, Vector3, lit yet]
var _bats := {}                # enemy instance id -> [enemy, Node3D model] for every monster shown as a model
var _picks := {"heart": [], "obol": []}   # pooled heart / coin models for drops
var _boss3d                    # creatures3d.gd model of the area's boss (crab or Hydra)
var _boss_id := 0              # instance id of the 2D boss node it follows
var _was := {"sword": 0.0, "invuln": 0.0, "item": 0.0, "dead": false}

static func available() -> bool:
	return ResourceLoader.exists(MODELS + "CommonTree_1.glb")

static func supports(def: Dictionary) -> bool:
	return ["outdoor", "interior", "dungeon"].has(String(def.get("kind", "outdoor")))

# ================================================================ build

func setup(a, p) -> void:
	area = a
	player = p
	outdoor = String(area.def.get("kind", "outdoor")) == "outdoor"
	dungeon = String(area.def.get("kind", "outdoor")) == "dungeon"
	_light()
	_build_heights()
	if outdoor:
		_build_land()
		_build_houses()
		_build_nature()
		_build_boards()
	elif dungeon:
		_build_dungeon()
	else:
		_build_room()
	_build_props()
	_flush()
	_build_people()
	_shadow_mesh = QuadMesh.new()
	_shadow_mesh.size = Vector2(1, 1)
	_shadow_mesh.orientation = PlaneMesh.FACE_Y
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0, 0, 0, 0.32)
	_shadow_mat.albedo_texture = _blob()
	_sparks = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.vertex_color_use_as_albedo = true
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.billboard_keep_scale = true
	q.material = qm
	mm.mesh = q
	mm.instance_count = 160
	mm.visible_instance_count = 0
	_sparks.multimesh = mm
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)
	cam = Camera3D.new()
	cam.fov = 35.0
	cam.near = 0.5
	cam.far = 90.0
	add_child(cam)
	cam.make_current()
	snap()

func _light() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# graphics pass 2026-12-28: a film curve (bright plaster and sand keep their detail), bloom on fire, lamps
	# and sunlit white, haze with distance, and soft contact shade where the PC renderer offers it
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.5
	env.tonemap_exposure = 0.98
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 0.7
		env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sun_scatter = 0.0
	env.fog_sky_affect = 0.0
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	sun.shadow_bias = 0.06
	sun.shadow_blur = 1.4
	if outdoor:
		env.background_color = Color(0.10, 0.30, 0.46) if not area.marsh else Color(0.16, 0.22, 0.2)
		sun.shadow_opacity = 0.6
		# env.ambient_light_color = Color(0.74, 0.80, 0.92)
		# env.ambient_light_energy = 0.9
		env.ambient_light_color = Color(0.66, 0.76, 0.95) if not area.marsh else Color(0.66, 0.78, 0.74)
		env.ambient_light_energy = 0.74
		sun.light_color = Color(1.0, 0.93, 0.78)
		# sun.light_energy = 0.9 if not area.marsh else 0.8
		sun.light_energy = 1.0 if not area.marsh else 0.85
		sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
		env.fog_light_color = Color(0.72, 0.86, 0.96) if not area.marsh else Color(0.62, 0.72, 0.62)
		env.fog_density = 0.4 if not area.marsh else 0.5
		env.fog_depth_begin = 17.0 if not area.marsh else 13.0
		env.fog_depth_end = 46.0 if not area.marsh else 36.0
	elif dungeon:
		var dark: bool = bool(area.def.get("dark", false))
		env.background_color = Color(0.02, 0.02, 0.03)
		# env.ambient_light_color = Color(0.62, 0.68, 0.85)
		# env.ambient_light_energy = 0.3 if dark else 1.0
		env.ambient_light_color = Color(0.50, 0.58, 0.86)
		env.ambient_light_energy = 0.28 if dark else 0.8
		sun.light_color = Color(0.80, 0.86, 1.0)
		sun.light_energy = 0.15 if dark else 0.55
		sun.rotation_degrees = Vector3(-58.0, -24.0, 0.0)
		sun.shadow_opacity = 0.75
		_lamp = OmniLight3D.new()            # the hero's own light
		_lamp.light_color = Color(1.0, 0.78, 0.5)
		# _lamp.light_energy = 3.0 if dark else 1.2
		# _lamp.omni_range = 6.0 if dark else 7.0
		_lamp.light_energy = 3.0 if dark else 1.7
		_lamp.omni_range = 6.0 if dark else 8.0
		add_child(_lamp)
		env.fog_light_color = Color(0.03, 0.04, 0.08)
		env.fog_density = 0.8
		env.fog_depth_begin = 19.0
		env.fog_depth_end = 34.0
	else:
		env.background_color = Color(0.05, 0.04, 0.05)
		env.ambient_light_color = Color(1.0, 0.86, 0.68)
		env.ambient_light_energy = 0.55
		sun.light_color = Color(1.0, 0.9, 0.75)
		sun.light_energy = 0.6
		sun.rotation_degrees = Vector3(-62.0, -20.0, 0.0)
		sun.shadow_opacity = 0.55
		env.fog_enabled = false
	we.environment = env
	add_child(we)
	add_child(sun)

func _tile(x: int, y: int) -> String:
	return area.rows[clampi(y, 0, area.h - 1)][clampi(x, 0, area.w - 1)]

## Share of the (up to four) tiles touching a point, in tile units, that are one of `chars`.
func _mask(fx: float, fy: float, chars: String) -> float:
	var n := 0.0
	for o in [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25)]:
		if chars.contains(_tile(int(floor(fx + o.x)), int(floor(fy + o.y)))):
			n += 0.25
	return n

func _build_heights() -> void:
	gw = area.w * RES + 1
	gh = area.h * RES + 1
	heights.resize(gw * gh)
	heights.fill(0.0)
	if not outdoor:
		return
	var land := PackedFloat32Array()
	if area.ground != null and "land_h" in area.ground:
		land = area.ground.land_h
	var ok: bool = land.size() == area.w * area.h
	for vy in gh:
		for vx in gw:
			var fx := float(vx) / RES
			var fy := float(vy) / RES
			var y := 0.0
			if ok:
				y = (_bil(land, area.w, area.h, fx - 0.5, fy - 0.5) - 0.16) * 1.5
			else:
				y = -0.24 * _mask(fx, fy, "~m") + 0.1 * _mask(fx, fy, ".THD")
			y += _mask(fx, fy, "#") * 1.0
			heights[vy * gw + vx] = y

static func _bil(a: PackedFloat32Array, w: int, h: int, fx: float, fy: float) -> float:
	fx = clampf(fx, 0.0, w - 1.001)
	fy = clampf(fy, 0.0, h - 1.001)
	var ix := int(fx)
	var iy := int(fy)
	var tx := fx - ix
	var ty := fy - iy
	return lerpf(lerpf(a[iy * w + ix], a[iy * w + ix + 1], tx), lerpf(a[(iy + 1) * w + ix], a[(iy + 1) * w + ix + 1], tx), ty)

## Height of the land under a world-px point.
func ground_y(p: Vector2) -> float:
	if not outdoor:
		return 0.0
	return _bil(heights, gw, gh, p.x / T * RES, p.y / T * RES)

func to3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x * S, ground_y(p) + up, p.y * S)

func _build_land() -> void:
	# the 2D ground painter, drawn once per frame into a texture and laid over the land
	var vp := SubViewport.new()
	vp.size = Vector2i(area.w * int(T) * 2, area.h * int(T) * 2)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var g: Node2D = GROUND.new()
	g.scale = Vector2(2, 2)
	vp.add_child(g)
	g.setup(area.rows, area.w, area.h, area.marsh, String(area.map_id).hash() % 100000)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vy in gh:
		for vx in gw:
			st.set_uv(Vector2(float(vx) / (gw - 1), float(vy) / (gh - 1)))
			st.add_vertex(Vector3(float(vx) / RES, heights[vy * gw + vx], float(vy) / RES))
	for vy in gh - 1:
		for vx in gw - 1:
			var i := vy * gw + vx
			st.add_index(i); st.add_index(i + 1); st.add_index(i + gw)
			st.add_index(i + 1); st.add_index(i + gw + 1); st.add_index(i + gw)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	# beyond the map: open water (or dark marsh) as far as the camera sees
	var far := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(area.w + 120.0, area.h + 120.0)
	far.mesh = pm
	# var fm := StandardMaterial3D.new()
	# fm.albedo_color = Color(0.08, 0.27, 0.42) if not area.marsh else Color(0.14, 0.2, 0.17)
	# fm.roughness = 1.0
	# far.material_override = fm
	# far.position = Vector3(area.w * 0.5, -0.45, area.h * 0.5)
	# graphics pass 2026-12-28: moving water in the colour of the map's own deep sea, at its level, so the
	# edge of the map no longer shows as a straight line across the sea
	var fm := ShaderMaterial.new()
	fm.shader = load(SHADERS + "water.gdshader")
	if area.marsh:
		fm.set_shader_parameter("deep", Color(0.17, 0.33, 0.33))
		fm.set_shader_parameter("pale", Color(0.24, 0.42, 0.40))
		fm.set_shader_parameter("lines", 0.5)
	else:
		fm.set_shader_parameter("deep", Color(0.055, 0.28, 0.60))
		fm.set_shader_parameter("lines", 0.0)
		fm.set_shader_parameter("patches", 0.04)
	far.material_override = fm
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.position = Vector3(area.w * 0.5, -0.3, area.h * 0.5)
	add_child(far)
	_build_tufts()

## Tufts of grass standing on the open meadows: three blades each, all in one draw call, swaying (grass.gdshader).
func _build_tufts() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 5:
		var a := TAU * b / 5.0 + 0.4
		var foot := Vector3(cos(a), 0.0, sin(a)) * 0.045
		var side := Vector3(-sin(a), 0.0, cos(a)) * 0.02
		var tip := foot * 2.8 + Vector3(0.0, 0.15 + 0.03 * (b % 3), 0.0)
		st.set_uv(Vector2(0, 0)); st.add_vertex(foot - side)
		st.set_uv(Vector2(1, 0)); st.add_vertex(foot + side)
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(tip)
	var blade := st.commit()
	var gm := ShaderMaterial.new()
	gm.shader = load(SHADERS + "grass.gdshader")
	var list: Array = []
	for y in area.h:
		for x in area.w:
			if area.rows[y][x] != "." or _near(x, y, ",~mM#=HD", 1):
				continue
			for k in 5:
				if _h(x, y, 40 + k) < 0.25:
					continue
				var p := Vector2((x + _h(x, y, 50 + k)) * T, (y + _h(x, y, 60 + k)) * T)
				var sc := 0.8 + _h(x, y, 70 + k) * 0.9
				list.append([Transform3D(Basis(Vector3.UP, _h(x, y, 80 + k) * TAU).scaled(Vector3(sc, sc * (0.8 + _h(x, y, 90 + k) * 0.6), sc)), to3(p)), _h(x, y, 100 + k)])
	if list.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	mm.instance_count = list.size()
	var c0 := Color(0.30, 0.56, 0.24) if not area.marsh else Color(0.30, 0.36, 0.18)
	var c1 := Color(0.50, 0.72, 0.30) if not area.marsh else Color(0.46, 0.48, 0.24)
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, c0.lerp(c1, float(list[i][1])).srgb_to_linear())
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = gm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# ---------------------------------------------------------------- mesh helpers

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	# Godot's front faces wind clockwise: order the corners so the face looks along -n
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tv := b; b = c; c = tv
		var tu := ub; ub = uc; uc = tu
	st.set_color(_vc(a.y)); st.set_normal(n); st.set_uv(ua); st.add_vertex(a)
	st.set_color(_vc(b.y)); st.set_normal(n); st.set_uv(ub); st.add_vertex(b)
	st.set_color(_vc(c.y)); st.set_normal(n); st.set_uv(uc); st.add_vertex(c)

## Vertex colour of a wall point: white, or darker towards the wall's foot while `_shade` is set (the plaster
## shader and `_mat(..., true)` multiply by it), so buildings sit on the ground.
func _vc(y: float) -> Color:
	if _shade.z <= 0.0 or _shade.y <= _shade.x:
		return Color.WHITE
	var k := lerpf(1.0 - _shade.z, 1.0, clampf((y - _shade.x) / (_shade.y - _shade.x), 0.0, 1.0))
	return Color(k, k, k)

func _plaster(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "plaster.gdshader")
	m.set_shader_parameter("base", col)
	return m

func _shader_mat(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + file)
	return m

## A soft pool of light: on the floor (flat) or on a wall facing south (upright). Additive, no real light:
## the phone renderer lights a mesh with 8 lamps at most, and a cave has more torches than that.
func _pool(pos: Vector3, size: float, col: Color, upright := false, flickers := true) -> void:
	if _pool_mesh == null:
		_pool_mesh = QuadMesh.new()
		_pool_mesh.size = Vector2(1, 1)
		_pool_mesh.orientation = PlaneMesh.FACE_Y
	var key := col.to_html()
	if not _pool_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = col
		m.albedo_texture = _blob()
		m.disable_fog = true
		_pool_mats[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _pool_mesh
	mi.material_override = _pool_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	if upright:
		mi.rotation.x = PI * 0.5
	mi.scale = Vector3(size, 1.0, size)
	add_child(mi)
	_pools.append([mi, size, flickers])

## Quad a-b-c-d (around its edge), uv rect mapped a=(0,0) b=(1,0) c=(1,1) d=(0,1).
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv := Rect2(0, 0, 1, 1)) -> void:
	var u0 := uv.position
	var u1 := uv.end
	_tri(st, a, b, c, n, u0, Vector2(u1.x, u0.y), u1)
	_tri(st, a, c, d, n, u0, u1, Vector2(u0.x, u1.y))

## Box between two corners; side faces take `tile` metres of texture per repeat.
func _box(st: SurfaceTool, lo: Vector3, hi: Vector3, tile: float = 1.0) -> void:
	var sx := (hi.x - lo.x) / tile
	var sy := (hi.y - lo.y) / tile
	var sz := (hi.z - lo.z) / tile
	_quad(st, Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3(0, 0, 1), Rect2(0, 0, sx, sy))
	_quad(st, Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(0, 0, -1), Rect2(0, 0, sx, sy))
	_quad(st, Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(1, 0, 0), Rect2(0, 0, sz, sy))
	_quad(st, Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, lo.y, lo.z), Vector3(-1, 0, 0), Rect2(0, 0, sz, sy))
	_quad(st, Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(0, 1, 0), Rect2(0, 0, sx, sz))

func _mat(col: Color, tex: Texture2D = null, glow: float = 0.0, shaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.vertex_color_use_as_albedo = shaded      # walls built while `_shade` is set are darker at the foot
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _commit(st: SurfaceTool, mat: Material, shadows := true) -> void:
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------------------------------------------------------- houses

func _house_rects() -> Array:
	var out: Array = []
	var seen := {}
	for y in area.h:
		for x in area.w:
			if seen.has(Vector2i(x, y)) or not "HD".contains(area.rows[y][x]):
				continue
			var x1: int = x
			while x1 + 1 < area.w and "HD".contains(area.rows[y][x1 + 1]):
				x1 += 1
			var y1: int = y
			var go := true
			while go and y1 + 1 < area.h:
				for xx in range(x, x1 + 1):
					if not "HD".contains(area.rows[y1 + 1][xx]):
						go = false
				if go:
					y1 += 1
			for yy in range(y, y1 + 1):
				for xx in range(x, x1 + 1):
					seen[Vector2i(xx, yy)] = true
			out.append(Rect2i(x, y, x1 - x + 1, y1 - y + 1))
	return out

func _build_houses() -> void:
	# graphics pass 2026-12-28 (owner: "make the graphics better"): whitewashed island houses. Mottled plaster
	# that darkens at its foot, a stone footing, clay pantiles with eave boards and ridge caps, a blue plank
	# door with a step and a lamp, dark windows with blue shutters and a flower box. The old plain build
	# (pixel roof picture, door picture, yellow window quads) is in git history: pack v17.
	var plaster := _new_st()
	var roof := _new_st()
	var wood := _new_st()
	var glow := _new_st()
	var blue := _new_st()
	var dark := _new_st()
	var rock := _new_st()
	var stone := _new_st()
	var clay := _new_st()
	var pane := _new_st()
	var leaf := _new_st()
	var bloom := _new_st()
	var brass := _new_st()
	for r: Rect2i in _house_rects():
		if r.size == Vector2i(1, 1) and _tile(r.position.x - 1, r.position.y) == "#" and _tile(r.position.x + 1, r.position.y) == "#":
			var mx := float(r.position.x) + 0.5
			var mz := float(r.end.y) - 0.05
			var my := ground_y(Vector2(r.get_center()) * T) - 0.1
			_box(dark, Vector3(mx - 0.5, my, mz - 0.7), Vector3(mx + 0.5, my + 1.7, mz))
			_box(rock, Vector3(mx - 0.78, my, mz - 0.5), Vector3(mx - 0.48, my + 1.95, mz + 0.14))
			_box(rock, Vector3(mx + 0.48, my, mz - 0.5), Vector3(mx + 0.78, my + 1.95, mz + 0.14))
			_box(rock, Vector3(mx - 0.9, my + 1.7, mz - 0.5), Vector3(mx + 0.9, my + 2.12, mz + 0.2))
			_put("Environment_Rock_2", Vector3(mx - 1.2, my, mz + 0.1), 0.6, Vector3(1.1, 0, 0))
			_put("Environment_Rock_4", Vector3(mx + 1.25, my, mz + 0.05), 2.3, Vector3(1.2, 0, 0))
			continue
		var x0 := float(r.position.x) + 0.1
		var x1 := float(r.end.x) - 0.1
		var z0 := float(r.position.y) + 0.35       # the back wall stands in from the footprint: room to walk behind
		var z1 := float(r.end.y) - 0.1
		var y0 := ground_y(Vector2(r.get_center()) * T) - 0.1
		# var top := y0 + WALL_H
		var top := y0 + HOUSE_H     # 2026-12-27 (owner: people looked huge beside the houses): taller houses, doors a head above the hero
		var hs := HOUSE_H / 2.5      # door and window heights were written for 2.5 m walls
		_shade = Vector3(y0, top, 0.3)
		_box(plaster, Vector3(x0, y0, z0), Vector3(x1, top, z1))
		_shade = Vector3.ZERO
		_box(stone, Vector3(x0 - 0.05, y0, z0 - 0.05), Vector3(x1 + 0.05, y0 + 0.36, z1 + 0.05))     # stone footing
		# gable roof, ridge east-west
		var ov := 0.32
		var zc := (z0 + z1) * 0.5
		var ridge := top + maxf(0.9, (z1 - z0) * 0.34)
		var eave := top - 0.12
		var sl := Vector2(z1 + ov - zc, ridge - eave).length()
		var ru := (x1 - x0 + 2.0 * ov) / 4.0
		var ns := Vector3(0, z1 + ov - zc, ridge - eave).normalized()
		_quad(roof, Vector3(x0 - ov, ridge, zc), Vector3(x1 + ov, ridge, zc), Vector3(x1 + ov, eave, z1 + ov), Vector3(x0 - ov, eave, z1 + ov), ns, Rect2(0, 0, ru, sl / 4.0))
		_quad(roof, Vector3(x1 + ov, ridge, zc), Vector3(x0 - ov, ridge, zc), Vector3(x0 - ov, eave, z0 - ov), Vector3(x1 + ov, eave, z0 - ov), Vector3(ns.x, ns.y, -ns.z), Rect2(0, 0, ru, sl / 4.0))
		for gx in [x0, x1]:                                                  # plaster gable ends
			var n := Vector3(-1 if gx == x0 else 1, 0, 0)
			_tri(plaster, Vector3(gx, top, z0), Vector3(gx, top, z1), Vector3(gx, ridge - 0.06, zc), n, Vector2.ZERO, Vector2(1, 0), Vector2(0.5, 1))
		_box(clay, Vector3(x0 - ov - 0.02, ridge - 0.05, zc - 0.11), Vector3(x1 + ov + 0.02, ridge + 0.09, zc + 0.11))   # ridge caps
		_box(wood, Vector3(x0 - ov, eave - 0.13, z1 + ov - 0.08), Vector3(x1 + ov, eave + 0.0, z1 + ov + 0.02))     # eave boards: the roof has an edge
		_box(wood, Vector3(x0 - ov, eave - 0.13, z0 - ov - 0.02), Vector3(x1 + ov, eave + 0.0, z0 - ov + 0.08))
		for bx in range(int(ceil(x0)), int(floor(x1)) + 1):                                              # rafter ends under the front eave
			_box(wood, Vector3(bx - 0.05, eave - 0.2, z1 - 0.02), Vector3(bx + 0.05, eave - 0.08, z1 + ov - 0.06))
		_box(plaster, Vector3(x0 + 0.9, top, zc - 0.65), Vector3(x0 + 1.25, ridge + 0.3, zc - 0.3))        # chimney
		_box(stone, Vector3(x0 + 0.84, ridge + 0.3, zc - 0.71), Vector3(x0 + 1.31, ridge + 0.4, zc - 0.24))
		_box(dark, Vector3(x0 + 0.95, ridge + 0.4, zc - 0.6), Vector3(x0 + 1.2, ridge + 0.41, zc - 0.35))
		# south front: a plank door on the D tiles, shuttered windows on the wall tiles
		var fz := z1 + 0.012
		var by := r.end.y - 1
		for tx in range(r.position.x, r.end.x):
			var c: String = area.rows[by][tx]
			var cx := float(tx) + 0.5
			if c == "D":
				var d0 := y0 + 0.1 * hs
				var d1 := y0 + 1.55 * hs
				_box(wood, Vector3(cx - 0.42, d0, z1 - 0.02), Vector3(cx + 0.42, d1, z1 + 0.03))          # the door leaf
				for o in [-0.21, 0.0, 0.21]:
					_box(dark, Vector3(cx + o - 0.012, d0 + 0.03, z1 + 0.03), Vector3(cx + o + 0.012, d1 - 0.03, z1 + 0.036))
				for hy in [d0 + 0.3, d1 - 0.3]:
					_box(dark, Vector3(cx - 0.4, hy - 0.04, z1 + 0.03), Vector3(cx + 0.4, hy + 0.04, z1 + 0.045))   # iron straps
				_box(brass, Vector3(cx + 0.27, (d0 + d1) * 0.5 - 0.05, z1 + 0.03), Vector3(cx + 0.34, (d0 + d1) * 0.5 + 0.05, z1 + 0.09))
				_box(blue, Vector3(cx - 0.54, d0, z1), Vector3(cx - 0.42, y0 + 2.05 * hs, z1 + 0.07))        # blue frame
				_box(blue, Vector3(cx + 0.42, d0, z1), Vector3(cx + 0.54, y0 + 2.05 * hs, z1 + 0.07))
				_box(blue, Vector3(cx - 0.54, d1, z1), Vector3(cx + 0.54, y0 + 1.65 * hs, z1 + 0.07))
				_box(blue, Vector3(cx - 0.54, y0 + 1.97 * hs, z1), Vector3(cx + 0.54, y0 + 2.05 * hs, z1 + 0.07))
				_quad(pane, Vector3(cx - 0.42, y0 + 1.97 * hs, fz), Vector3(cx + 0.42, y0 + 1.97 * hs, fz), Vector3(cx + 0.42, y0 + 1.65 * hs, fz), Vector3(cx - 0.42, y0 + 1.65 * hs, fz), Vector3(0, 0, 1))
				_box(stone, Vector3(cx - 0.66, y0, z1), Vector3(cx + 0.66, y0 + 0.2, z1 + 0.42))             # door step
				var lx := cx + 0.78 if cx + 0.95 < x1 else cx - 0.78                                         # a lamp beside the door
				_box(dark, Vector3(lx - 0.03, y0 + 1.72 * hs, z1), Vector3(lx + 0.03, y0 + 1.76 * hs, z1 + 0.2))
				_box(dark, Vector3(lx - 0.08, y0 + 1.68 * hs, z1 + 0.1), Vector3(lx + 0.08, y0 + 1.71 * hs, z1 + 0.26))
				_box(glow, Vector3(lx - 0.06, y0 + 1.5 * hs, z1 + 0.12), Vector3(lx + 0.06, y0 + 1.68 * hs, z1 + 0.24))
				_box(dark, Vector3(lx - 0.07, y0 + 1.47 * hs, z1 + 0.11), Vector3(lx + 0.07, y0 + 1.5 * hs, z1 + 0.25))
			elif (tx + by) % 3 == 1:
				var w0 := y0 + 1.05 * hs
				var w1 := y0 + 1.75 * hs
				_quad(pane, Vector3(cx - 0.22, w1, fz), Vector3(cx + 0.22, w1, fz), Vector3(cx + 0.22, w0, fz), Vector3(cx - 0.22, w0, fz), Vector3(0, 0, 1))
				_box(blue, Vector3(cx - 0.02, w0, z1), Vector3(cx + 0.02, w1, z1 + 0.03))                    # glazing bars
				_box(blue, Vector3(cx - 0.22, (w0 + w1) * 0.5 - 0.02, z1), Vector3(cx + 0.22, (w0 + w1) * 0.5 + 0.02, z1 + 0.03))
				_box(blue, Vector3(cx - 0.25, w1, z1), Vector3(cx + 0.25, w1 + 0.05, z1 + 0.05))
				_box(stone, Vector3(cx - 0.3, w0 - 0.07, z1), Vector3(cx + 0.3, w0, z1 + 0.1))                 # sill
				_box(blue, Vector3(cx - 0.48, w0 - 0.02, z1), Vector3(cx - 0.25, w1 + 0.02, z1 + 0.05))      # open shutters
				_box(blue, Vector3(cx + 0.25, w0 - 0.02, z1), Vector3(cx + 0.48, w1 + 0.02, z1 + 0.05))
				for sx in [-0.365, 0.365]:
					_box(dark, Vector3(cx + sx - 0.09, (w0 + w1) * 0.5 - 0.012, z1 + 0.05), Vector3(cx + sx + 0.09, (w0 + w1) * 0.5 + 0.012, z1 + 0.056))
				# flower box under the window
				_box(wood, Vector3(cx - 0.32, w0 - 0.27, z1), Vector3(cx + 0.32, w0 - 0.09, z1 + 0.2))
				_box(leaf, Vector3(cx - 0.3, w0 - 0.09, z1 + 0.01), Vector3(cx + 0.3, w0 + 0.02, z1 + 0.19))
				for f in 4:
					var fx := cx - 0.23 + 0.155 * f
					var fy := w0 + 0.02 + 0.04 * _h(tx, by, 20 + f)
					_box(bloom if (tx + f) % 2 == 0 else glow, Vector3(fx - 0.05, fy - 0.02, z1 + 0.06), Vector3(fx + 0.05, fy + 0.07, z1 + 0.16))
	_commit(dark, _mat(Color(0.05, 0.05, 0.07)), false)
	_commit(rock, _mat(Color(0.47, 0.44, 0.40)))
	# _commit(plaster, _mat(Color(0.90, 0.85, 0.72)))
	_commit(plaster, _plaster(Color(0.95, 0.92, 0.84)))
	# var rm := _mat(Color.WHITE, area._roof())
	# rm.texture_repeat = true
	# _commit(roof, rm)
	_commit(roof, _shader_mat("roof.gdshader"))
	_commit(clay, _mat(Color(0.74, 0.38, 0.24)))
	_commit(stone, _mat(Color(0.66, 0.62, 0.56)))
	_commit(wood, _mat(Color(0.40, 0.27, 0.16)))
	# var dm := _mat(Color.WHITE, Art.tex("tile_door"))
	# _commit(door, dm, false)
	_commit(pane, _mat(Color(0.13, 0.17, 0.25)), false)
	_commit(glow, _mat(Color(1.0, 0.78, 0.36), null, 1.6), false)
	_commit(blue, _mat(Color(0.20, 0.42, 0.68)))
	_commit(leaf, _mat(Color(0.25, 0.50, 0.22)), false)
	_commit(bloom, _mat(Color(0.90, 0.25, 0.32)), false)
	_commit(brass, _mat(Color(0.80, 0.62, 0.25)), false)

# ---------------------------------------------------------------- trees, rocks, boards

static func _h(x: int, y: int, k: int = 0) -> float:
	return float(absi((x * 73856093) ^ (y * 19349663) ^ (k * 83492791)) % 1000) / 1000.0

func _near(x: int, y: int, chars: String, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var nx := x + dx
			var ny := y + dy
			if nx >= 0 and ny >= 0 and nx < area.w and ny < area.h and chars.contains(area.rows[ny][nx]):
				return true
	return false

func _build_nature() -> void:
	for y in area.h:
		for x in area.w:
			var c: String = area.rows[y][x]
			var p := Vector2((x + 0.5 + (_h(x, y) - 0.5) * 0.4) * T, (y + 0.6 + (_h(x, y, 1) - 0.5) * 0.3) * T)
			if c == "T":
				if not area.marsh and _near(x, y, ",", 2):
					_put("Environment_PalmTree_%d" % (1 + int(_h(x, y, 2) * 3.0) % 3), to3(p), _h(x, y, 3) * TAU, Vector3(0, 2.9 + _h(x, y, 4) * 0.8, 0))
				else:
					_put("CommonTree_%d" % (1 + int(_h(x, y, 2) * 2.0) % 2), to3(p), _h(x, y, 3) * TAU, Vector3(0, 2.5 + _h(x, y, 4) * 0.8, 0))
				if _h(x, y, 5) < 0.35:
					_put("Bush_1", to3(p + Vector2(8.0, 5.0)), _h(x, y, 6) * TAU, Vector3(0, 0.6, 0))
			elif c == "#":
				# boulders along the foot and the rim of the cliffs; the plateau itself is the painted land
				if _near(x, y, ".,MT=", 1) and _h(x, y, 7) < 0.8:
					var sz := 1.1 + _h(x, y, 8) * 1.0
					_put("Environment_Rock_%d" % (1 + int(_h(x, y, 9) * 5.0) % 5), to3(p, -0.2), _h(x, y, 3) * TAU, Vector3(sz, 0, 0))
				elif _h(x, y, 10) < 0.06 and not _near(x, y, ".,MT=~", 2):
					_put("Environment_Cliff%d" % (1 if _h(x, y, 11) < 0.5 else 3), to3(p, -0.3), _h(x, y, 3) * TAU, Vector3(3.2, 0, 0))

func _build_boards() -> void:
	var deck := _new_st()
	var any := false
	for y in area.h:
		for x in area.w:
			if area.rows[y][x] != "=":
				continue
			any = true
			var top := maxf(ground_y(Vector2((x + 0.5) * T, (y + 0.5) * T)), -0.05) + 0.2
			var u := Rect2((x % 4) / 4.0, (y % 4) / 4.0, 0.25, 0.25)
			_quad(deck, Vector3(x, top, y), Vector3(x + 1, top, y), Vector3(x + 1, top, y + 1), Vector3(x, top, y + 1), Vector3.UP, u)
			if _tile(x, y + 1) != "=":
				_quad(deck, Vector3(x, top, y + 1), Vector3(x + 1, top, y + 1), Vector3(x + 1, top - 0.22, y + 1), Vector3(x, top - 0.22, y + 1), Vector3(0, 0, 1), Rect2(u.position, Vector2(0.25, 0.06)))
				if "~m".contains(_tile(x, y + 1)) and x % 2 == 0:
					_put("Environment_Dock_Pole", Vector3(x + 0.5, top + 0.35, y + 0.95), 0.0, Vector3(0, 1.6, 0))
			if _tile(x - 1, y) != "=":
				_quad(deck, Vector3(x, top, y), Vector3(x, top, y + 1), Vector3(x, top - 0.22, y + 1), Vector3(x, top - 0.22, y), Vector3(-1, 0, 0), Rect2(u.position, Vector2(0.25, 0.06)))
			if _tile(x + 1, y) != "=":
				_quad(deck, Vector3(x + 1, top, y + 1), Vector3(x + 1, top, y), Vector3(x + 1, top - 0.22, y), Vector3(x + 1, top - 0.22, y + 1), Vector3(1, 0, 0), Rect2(u.position, Vector2(0.25, 0.06)))
	if any:
		# _commit(deck, _mat(Color.WHITE, area._planks()))
		_commit(deck, _shader_mat("planks.gdshader"))

# ---------------------------------------------------------------- rooms (inn, shop)

func _room_floor(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < area.w and y < area.h and not "#H".contains(area.rows[y][x])

func _build_room() -> void:
	# graphics pass 2026-12-28: the wall nearest the camera is built low (it used to hide a third of the
	# floor), walls get a timber top and a skirting, daylight windows in the far wall, a fire in the hearth
	var floor_st := _new_st()
	var wall := _new_st()
	var dark := _new_st()
	var cap := _new_st()
	var sky := _new_st()
	var frame := _new_st()
	var taken := {}                                  # tiles in front of the far wall that furniture stands on
	for pr in area.def.get("props", []):
		if ["shelf", "hearth", "bed", "counter"].has(String(pr["k"])):
			for xx in range(int(pr["x"]), int(pr["x"]) + int(pr.get("w", 1))):
				for yy in range(int(pr["y"]), int(pr["y"]) + int(pr.get("h", 1))):
					taken[Vector2i(xx, yy)] = true
	for y in area.h:
		for x in area.w:
			var c: String = area.rows[y][x]
			if "#H".contains(c):
				# _box(wall, Vector3(x, 0, y), Vector3(x + 1, 1.7, y + 1))
				var low: bool = _room_floor(x, y - 1) or _room_floor(x, y - 2)
				var wh := 0.55 if low else 1.9
				_shade = Vector3(0.0, wh, 0.32)
				_box(wall, Vector3(x, 0, y), Vector3(x + 1, wh, y + 1))
				_shade = Vector3.ZERO
				if not low:
					_box(cap, Vector3(x - 0.03, wh, y - 0.03), Vector3(x + 1.03, wh + 0.1, y + 1.03))
				if not low and _room_floor(x, y + 1):
					_box(cap, Vector3(x, 0.0, y + 1.0), Vector3(x + 1, 0.16, y + 1.04))                  # skirting
					if x % 3 == 1 and not taken.has(Vector2i(x, y + 1)):
						var wz: float = y + 1.0
						_box(frame, Vector3(x + 0.12, 0.84, wz), Vector3(x + 0.88, 1.6, wz + 0.04))
						_quad(sky, Vector3(x + 0.18, 1.54, wz + 0.045), Vector3(x + 0.82, 1.54, wz + 0.045), Vector3(x + 0.82, 0.9, wz + 0.045), Vector3(x + 0.18, 0.9, wz + 0.045), Vector3(0, 0, 1))
						_box(frame, Vector3(x + 0.48, 0.9, wz + 0.04), Vector3(x + 0.52, 1.54, wz + 0.06))
						_box(frame, Vector3(x + 0.18, 1.2, wz + 0.04), Vector3(x + 0.82, 1.24, wz + 0.06))
						_box(frame, Vector3(x + 0.08, 0.78, wz), Vector3(x + 0.92, 0.84, wz + 0.1))
						_pool(Vector3(x + 0.5, 0.02, wz + 1.25), 2.3, Color(1.0, 0.95, 0.8, 0.14), false, false)   # daylight on the floor
			else:
				_quad(floor_st, Vector3(x, 0, y), Vector3(x + 1, 0, y), Vector3(x + 1, 0, y + 1), Vector3(x, 0, y + 1), Vector3.UP)
				if c == "D":
					_quad(dark, Vector3(x + 0.1, 0.01, y + 0.1), Vector3(x + 0.9, 0.01, y + 0.1), Vector3(x + 0.9, 0.01, y + 0.9), Vector3(x + 0.1, 0.01, y + 0.9), Vector3.UP)
	_commit(floor_st, _mat(Color(1.0, 0.84, 0.66), Art.tex("tile_floor")))
	# (2026-12-12: the dungeon wall picture made the inn a dark brick box; homes and shops get warm plaster)
	# var wt := Art.tex("tile_dwall")
	# _commit(wall, _mat(Color(0.86, 0.79, 0.66)))
	_commit(wall, _plaster(Color(0.90, 0.83, 0.70)))
	_commit(cap, _mat(Color(0.40, 0.31, 0.23)))
	_commit(frame, _mat(Color(0.33, 0.22, 0.14)))
	_commit(sky, _mat(Color(0.78, 0.90, 1.0), null, 1.5), false)
	_commit(dark, _mat(Color(0.35, 0.24, 0.15)))
	for pr in area.def.get("props", []):
		if String(pr["k"]) == "hearth":
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.62, 0.3)
			l.light_energy = 2.2
			l.omni_range = 7.0
			l.position = Vector3(float(pr["x"]) + float(pr.get("w", 1)) * 0.5, 1.0, float(pr["y"]) + 1.0)
			add_child(l)

# ---------------------------------------------------------------- dungeons (Modular Dungeon kit)

func _walk(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < area.w and y < area.h and area.rows[y][x] != "#"

## A wall tile is built low when floor lies just north of it: at full height it would hide that floor (and
## whoever stands on it) from the camera, which looks north.
func _low(x: int, y: int) -> bool:
	return _walk(x, y - 1) or _walk(x, y - 2)

func _wall_run(a: float, n: int, fixed: float, yaw: float) -> void:
	# kit wall pieces are 2 m wide: pairs of tiles get one piece, an odd tile gets a half-width piece
	var k := 0
	while k < n:
		var wide: bool = n - k >= 2
		var mid := a + k + (1.0 if wide else 0.5)
		var pos := Vector3(mid, 1.0, fixed) if yaw == 0.0 else Vector3(fixed, 1.0, mid)
		_put_xf("dungeon/Wall_Modular", Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(1.0 if wide else 0.5, 1.0, 1.0)), pos))
		k += 2 if wide else 1

func _flame(pos: Vector3, size: float) -> void:
	# graphics pass 2026-12-28: a flame drawn by flame.gdshader on a quad that faces the camera (was an orange ball)
	if _flame_mesh == null:
		_flame_mesh = QuadMesh.new()
		_flame_mesh.size = Vector2(2.6, 2.0)
		_flame_mesh.center_offset = Vector3(0.0, 0.6, 0.0)
		_flame_mat = _shader_mat("flame.gdshader")
	var mi := MeshInstance3D.new()
	# var sm := SphereMesh.new()
	# sm.radius = 0.5
	# sm.height = 1.0
	# sm.radial_segments = 8
	# sm.rings = 4
	# mi.mesh = sm
	# var m := _mat(Color(1.0, 0.62, 0.18), null, 2.2)
	# m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# mi.material_override = m
	mi.mesh = _flame_mesh
	mi.material_override = _flame_mat
	mi.position = pos
	mi.scale = Vector3(size * 0.7, size, size * 0.7)
	mi.set_meta("size", size)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_flames.append(mi)

func _build_dungeon() -> void:
	var has_wall: bool = not (_model("dungeon/Wall_Modular")["parts"] as Array).is_empty()
	var has_floor: bool = not (_model("dungeon/Floor_Modular")["parts"] as Array).is_empty()
	var stone := _new_st()
	var low := _new_st()
	var cap := _new_st()
	var water := _new_st()
	var deck := _new_st()
	var plain := _new_st()
	for y in area.h:
		for x in area.w:
			var c: String = area.rows[y][x]
			if c == "#":
				if _low(x, y):
					_shade = Vector3(0.0, 0.55, 0.4)
					_box(low, Vector3(x, 0, y), Vector3(x + 1, 0.55, y + 1))
					_shade = Vector3.ZERO
					_box(cap, Vector3(x - 0.03, 0.55, y - 0.03), Vector3(x + 1.03, 0.63, y + 1.03))     # a paler coping stone
				else:
					_box(stone, Vector3(x, 0, y), Vector3(x + 1, 2.0, y + 1))
			elif c == "m" or c == "~":
				_quad(water, Vector3(x, -0.16, y), Vector3(x + 1, -0.16, y), Vector3(x + 1, -0.16, y + 1), Vector3(x, -0.16, y + 1), Vector3.UP)
			elif c == "=":
				_quad(water, Vector3(x, -0.16, y), Vector3(x + 1, -0.16, y), Vector3(x + 1, -0.16, y + 1), Vector3(x, -0.16, y + 1), Vector3.UP)
				_quad(deck, Vector3(x, 0.0, y), Vector3(x + 1, 0.0, y), Vector3(x + 1, 0.0, y + 1), Vector3(x, 0.0, y + 1), Vector3.UP, Rect2((x % 4) / 4.0, (y % 4) / 4.0, 0.25, 0.25))
			elif not has_floor:
				_quad(plain, Vector3(x, 0, y), Vector3(x + 1, 0, y), Vector3(x + 1, 0, y + 1), Vector3(x, 0, y + 1), Vector3.UP)
	# floor: one 2 m kit slab per 2 x 2 tiles of plain floor, half-size slabs next to water and boards
	if has_floor:
		for cy in range(0, area.h, 2):
			for cx in range(0, area.w, 2):
				var whole := true
				var any := false
				for t in [Vector2i(cx, cy), Vector2i(cx + 1, cy), Vector2i(cx, cy + 1), Vector2i(cx + 1, cy + 1)]:
					var tc := _tile(t.x, t.y) if (t.x < area.w and t.y < area.h) else "#"
					if "FD".contains(tc):
						any = true
					elif tc != "#":
						whole = false
				if not any:
					continue
				if whole:
					_put_xf("dungeon/Floor_Modular", Transform3D(Basis(), Vector3(cx + 1.0, -0.125, cy + 1.0)))
				else:
					for t in [Vector2i(cx, cy), Vector2i(cx + 1, cy), Vector2i(cx, cy + 1), Vector2i(cx + 1, cy + 1)]:
						if t.x < area.w and t.y < area.h and "FD".contains(_tile(t.x, t.y)):
							_put_xf("dungeon/Floor_Modular", Transform3D(Basis().scaled(Vector3.ONE * 0.5), Vector3(t.x + 0.5, -0.0625, t.y + 0.5)))
	# kit walls on every tall face the camera can see: south faces, then east and west faces
	if has_wall:
		for y in area.h:
			var x := 0
			while x < area.w:
				var n := 0
				while x + n < area.w and area.rows[y][x + n] == "#" and not _low(x + n, y) and _walk(x + n, y + 1):
					n += 1
				if n > 0:
					_wall_run(float(x), n, y + 1.0 - 0.08, 0.0)
					for i in n:
						var tx := x + i
						if tx % 4 == 2:
							_put_xf("dungeon/Torch", Transform3D(Basis().scaled(Vector3.ONE * 0.8), Vector3(tx + 0.5, 1.15, y + 1.0 + 0.22)))
							# _flame(Vector3(tx + 0.5, 1.82, y + 1.0 + 0.2), 0.22)
							_flame(Vector3(tx + 0.5, 1.82, y + 1.0 + 0.2), 0.3)
							_pool(Vector3(tx + 0.5, 1.75, y + 1.0 + 0.16), 2.6, Color(1.0, 0.55, 0.2, 0.3), true)      # the wall behind the torch
							_pool(Vector3(tx + 0.5, 0.03, y + 1.0 + 1.3), 3.4, Color(1.0, 0.58, 0.25, 0.14))           # and the floor under it
						elif tx % 8 == 4:
							_put_xf("dungeon/Banner_wall", Transform3D(Basis().scaled(Vector3.ONE * 0.5), Vector3(tx + 0.5, 1.9, y + 1.0 + 0.28)))
				x += maxi(n, 1)
		for x in area.w:
			for side in [1, -1]:
				var y := 0
				while y < area.h:
					var n := 0
					while y + n < area.h and area.rows[y + n][x] == "#" and not _low(x, y + n) and _walk(x + side, y + n):
						n += 1
					if n > 0:
						_wall_run(float(y), n, (x + 1.0 - 0.08) if side == 1 else (x + 0.08), PI * 0.5)
					y += maxi(n, 1)
	# an arch over each door in the far (north) wall
	for d in area.def.get("doors", []):
		if int(d["y"]) == 0:
			_put_xf("dungeon/Arch", Transform3D(Basis().scaled(Vector3.ONE * 0.5), Vector3(float(d["x"]) + 0.5, 0.0, 0.76)))
	_commit(stone, _mat(Color(0.17, 0.15, 0.15)))
	# _commit(low, _mat(Color(0.36, 0.29, 0.22)))
	_commit(low, _mat(Color(0.12, 0.12, 0.155), null, 0.0, true))       # was brown: the same cool stone as the cave, darker at its foot
	_commit(cap, _mat(Color(0.17, 0.17, 0.215)))
	# var wm := _mat(Color(0.05, 0.2, 0.24), null, 0.25)
	var wm := _shader_mat("water.gdshader")
	wm.set_shader_parameter("deep", Color(0.03, 0.17, 0.24))
	wm.set_shader_parameter("pale", Color(0.10, 0.42, 0.46))
	wm.set_shader_parameter("glow", 0.2)
	wm.set_shader_parameter("lines", 0.22)
	wm.set_shader_parameter("patches", 0.2)
	wm.set_shader_parameter("size", 2.2)
	_commit(water, wm, false)
	# _commit(deck, _mat(Color.WHITE, area._planks()), false)
	_commit(deck, _shader_mat("planks.gdshader"), false)
	_commit(plain, _mat(Color(0.3, 0.3, 0.33)))
	# pieces that change while you play
	for g in area.def.get("gates", []):
		_gates.append([_spawn("dungeon/Arch_bars", Vector3(float(g["x"]) + 0.5, 0.0, float(g["y"]) + 0.5), 0.0, Vector3(1.0, 0, 0)), String(g["flag"])])
	for d in area.def.get("doors", []):
		if d.get("lock_in_boss", false):
			_locks.append(_spawn("dungeon/Arch_bars", Vector3(float(d["x"]) + 0.5, 0.0, float(d["y"]) + 0.5), 0.0, Vector3(1.0, 0, 0)))
	for pl in area.def.get("plates", []):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.8, 0.1, 0.8)
		mi.mesh = bm
		mi.position = Vector3(float(pl["x"]) + 0.5, 0.05, float(pl["y"]) + 0.5)
		add_child(mi)
		_plates.append([mi, String(pl["flag"])])
	_portal = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.34
	tm.outer_radius = 0.5
	tm.rings = 20
	tm.ring_segments = 8
	_portal.mesh = tm
	_portal.material_override = _mat(Color(0.5, 0.85, 1.0), null, 2.5)
	_portal.visible = false
	add_child(_portal)

# ---------------------------------------------------------------- props from the map

func _build_props() -> void:
	var misc := _new_st()
	var stone := _new_st()
	var rug := _new_st()
	var soot := _new_st()
	for pr in area.def.get("props", []):
		var k := String(pr["k"])
		var pw := float(pr.get("w", 1))
		var ph := float(pr.get("h", 1))
		var x := float(pr["x"])
		var y := float(pr["y"])
		var c2 := Vector2((x + pw * 0.5) * T, (y + ph * 0.5) * T)
		var c := to3(c2)
		match k:
			"barrel":
				_put("Barrel", c, x * 1.7, Vector3(0, 0.95, 0))
			"crate":
				_put("Crate_Wooden", c, 0.3 + x, Vector3(0.8, 0, 0))
			"amphora":
				_put("Vase_2", c, x, Vector3(0, 0.6, 0))
			"pots":
				_put("Vase_4", c + Vector3(-0.22, 0, 0.1), x, Vector3(0, 0.6, 0))
				_put("Vase_2", c + Vector3(0.2, 0, -0.12), y, Vector3(0, 0.5, 0))
				_put("Vase_4", c + Vector3(0.12, 0, 0.28), x + y, Vector3(0, 0.42, 0))
			"boat":
				_put("Ship_Small", c + Vector3(0, 0.05, 0), 0.0, Vector3(pw + 0.4, 0, 0))
			"nets":
				_put("Prop_Bucket_Fishes", c + Vector3(-0.4, 0, 0), 0.6, Vector3(0, 0.5, 0))
				_put("Prop_Anchor", c + Vector3(0.45, 0.02, 0.1), 0.4, Vector3(0.75, 0, 0))
			"table", "counter":
				_put("Table_Large", c, 0.0, Vector3(pw * 0.95, 0, 0))
			"bench":
				_put("Bench", c, 0.0, Vector3(pw * 0.95, 0, 0))
			"bed":
				_put("Bed_Twin1", c, 0.0, Vector3(0, 0, ph * 0.95))
			"shelf":
				_put("Bookcase_2", c + Vector3(-pw * 0.25, 0, -0.2), 0.0, Vector3(0, 1.6, 0))
				_put("Bookcase_2", c + Vector3(pw * 0.25, 0, -0.2), 0.0, Vector3(0, 1.6, 0))
			"hearth":
				_box(stone, Vector3(x + 0.1, c.y, y + 0.05), Vector3(x + pw - 0.1, c.y + 1.3, y + 0.55))
				_put("Cauldron", c + Vector3(0, 0, 0.35), 0.0, Vector3(0.7, 0, 0))
				# graphics pass 2026-12-28: a mantel, a dark firebox and a fire under the pot
				_box(stone, Vector3(x + 0.02, c.y + 1.3, y + 0.02), Vector3(x + pw - 0.02, c.y + 1.42, y + 0.63))
				_box(soot, Vector3(c.x - 0.55, c.y, y + 0.55), Vector3(c.x + 0.55, c.y + 0.85, y + 0.56))
				_flame(Vector3(c.x, c.y + 0.22, y + 0.72), 0.5)
				_pool(Vector3(c.x, 0.03, y + 1.7), 4.2, Color(1.0, 0.55, 0.22, 0.26))
			"well":
				for i in 10:
					var a0 := TAU * i / 10.0
					var a1 := TAU * (i + 1) / 10.0
					var p0 := c + Vector3(cos(a0), 0, sin(a0)) * 0.46
					var p1 := c + Vector3(cos(a1), 0, sin(a1)) * 0.46
					var n := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
					_quad(stone, p0 + Vector3(0, 0.6, 0), p1 + Vector3(0, 0.6, 0), p1, p0, n)
				_box(misc, c + Vector3(-0.5, 0, -0.05), c + Vector3(-0.42, 1.5, 0.05))
				_box(misc, c + Vector3(0.42, 0, -0.05), c + Vector3(0.5, 1.5, 0.05))
				_box(misc, c + Vector3(-0.6, 1.5, -0.3), c + Vector3(0.6, 1.62, 0.3))
			"fence":
				for i in int(pw * 2.0) + 1:
					_box(misc, Vector3(x + i * 0.5 - 0.05, c.y, y + 0.45), Vector3(x + i * 0.5 + 0.05, c.y + 0.75, y + 0.55))
				_box(misc, Vector3(x, c.y + 0.5, y + 0.47), Vector3(x + pw, c.y + 0.58, y + 0.53))
			"brazier":
				_put("dungeon/Woodfire", c, x, Vector3(0.75, 0, 0))
				# _flame(c + Vector3(0, 0.55, 0), 0.4)
				_flame(c + Vector3(0, 0.4, 0), 0.42)
				_pool(c + Vector3(0, 0.04, 0), 4.0, Color(1.0, 0.56, 0.22, 0.2))
				if dungeon:
					var bl := OmniLight3D.new()
					bl.light_color = Color(1.0, 0.6, 0.28)
					bl.light_energy = 2.0
					bl.omni_range = 6.0
					bl.position = c + Vector3(0, 1.0, 0)
					add_child(bl)
			"cold_brazier":
				_put("dungeon/Woodfire", c, x, Vector3(0.75, 0, 0))
				_cold.append([String(pr.get("flag", "")), c, false])
			"pillar":
				_put("dungeon/Column", c, 0.0, Vector3(0.9, 0, 0))
			"rubble":
				_put("dungeon/Brick", c + Vector3(-0.2, 0, 0.1), 0.5 + x, Vector3(0.45, 0, 0))
				_put("dungeon/Brick", c + Vector3(0.22, 0, -0.15), 2.1 + y, Vector3(0.4, 0, 0))
				_put("dungeon/Brick", c + Vector3(0.1, 0.1, 0.2), 1.2 + x + y, Vector3(0.35, 0, 0))
				if int(x + y) % 2 == 0:
					_put("dungeon/Skull", c + Vector3(-0.1, 0, -0.25), x * 0.9, Vector3(0.3, 0, 0))
			"rug":
				_quad(rug, Vector3(x + 0.1, 0.012, y + 0.1), Vector3(x + pw - 0.1, 0.012, y + 0.1), Vector3(x + pw - 0.1, 0.012, y + ph - 0.1), Vector3(x + 0.1, 0.012, y + ph - 0.1), Vector3.UP)
	for s in area.def.get("signs", []):
		var sp := to3(Vector2((float(s["x"]) + 0.5) * T, (float(s["y"]) + 0.6) * T))
		_box(misc, sp + Vector3(-0.05, 0, -0.05), sp + Vector3(0.05, 0.95, 0.05))
		_box(misc, sp + Vector3(-0.38, 0.55, 0.05), sp + Vector3(0.38, 1.05, 0.11))
	_commit(misc, _mat(Color(0.55, 0.38, 0.22)))
	_commit(stone, _mat(Color(0.62, 0.6, 0.58)))
	_commit(rug, _mat(Color(0.62, 0.2, 0.18)), false)
	_commit(soot, _mat(Color(0.06, 0.05, 0.05)), false)

# ---------------------------------------------------------------- kit models

func _model(name: String) -> Dictionary:
	if _models.has(name):
		return _models[name]
	var d := {"parts": [], "box": AABB()}
	_models[name] = d
	var path := MODELS + name + ".glb"
	if not ResourceLoader.exists(path):
		path = MODELS + name + ".gltf"
	if not ResourceLoader.exists(path):
		path = MODELS + name + ".obj"
	if not ResourceLoader.exists(path):
		return d
	var ps = load(path)
	if ps is Mesh:
		# the dungeon kit (.obj): flat colours written by Blender as linear values, which Godot reads as sRGB
		# (near black): converted back, so the stone has the colour the kit's own pictures show
		var mesh: Mesh = (ps as Mesh).duplicate()
		for si in mesh.get_surface_count():
			var sm = mesh.surface_get_material(si)
			if sm is StandardMaterial3D:
				var m2: StandardMaterial3D = (sm as StandardMaterial3D).duplicate()
				var col := m2.albedo_color
				m2.albedo_color = Color(pow(col.r, 0.4545), pow(col.g, 0.4545), pow(col.b, 0.4545))
				m2.roughness = 1.0
				m2.metallic_specular = 0.0
				mesh.surface_set_material(si, m2)
		d["parts"] = [[mesh, Transform3D.IDENTITY]]
		d["box"] = mesh.get_aabb()
		return d
	if not (ps is PackedScene):
		return d
	var root: Node = ps.instantiate()
	_collect(root, Transform3D.IDENTITY, d["parts"])
	var first := true
	for part in d["parts"]:
		var b: AABB = (part[1] as Transform3D) * (part[0] as Mesh).get_aabb()
		d["box"] = b if first else (d["box"] as AABB).merge(b)
		first = false
	root.free()
	return d

func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append([(n as MeshInstance3D).mesh, t])
	for c in n.get_children():
		_collect(c, t, out)

## Transform that stands a model on `pos`, turned by `yaw`, scaled so its box matches the given sizes
## (fit.x = width, fit.y = height, fit.z = depth in metres; 0 = don't care; the smallest scale wins).
func _fit(name: String, pos: Vector3, yaw: float, fit: Vector3) -> Transform3D:
	var box: AABB = _model(name)["box"]
	var s := INF
	if fit.x > 0.0 and box.size.x > 0.001:
		s = minf(s, fit.x / box.size.x)
	if fit.y > 0.0 and box.size.y > 0.001:
		s = minf(s, fit.y / box.size.y)
	if fit.z > 0.0 and box.size.z > 0.001:
		s = minf(s, fit.z / box.size.z)
	if s == INF:
		s = 1.0
	var pivot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos) * Transform3D(Basis(), -pivot)

func _put(name: String, pos: Vector3, yaw: float, fit: Vector3) -> void:
	if (_model(name)["parts"] as Array).is_empty():
		return
	if not _queue.has(name):
		_queue[name] = []
	(_queue[name] as Array).append(_fit(name, pos, yaw, fit))

## A model with a ready transform (kit pieces that are laid on a grid, already the right size).
func _put_xf(name: String, xf: Transform3D) -> void:
	if (_model(name)["parts"] as Array).is_empty():
		return
	if not _queue.has(name):
		_queue[name] = []
	(_queue[name] as Array).append(xf)

## One MultiMesh per model part: a whole forest is a handful of draw calls.
func _flush() -> void:
	for name in _queue.keys():
		var list: Array = _queue[name]
		for part in _model(name)["parts"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, (list[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			add_child(mmi)
	_queue.clear()

## A single model as its own node (things that appear and vanish: chests).
func _spawn(name: String, pos: Vector3, yaw: float, fit: Vector3) -> Node3D:
	var holder := Node3D.new()
	var xf := _fit(name, pos, yaw, fit)
	for part in _model(name)["parts"]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = xf * (part[1] as Transform3D)
		holder.add_child(mi)
	# 2026-12-28: this purple lamp was meant for the bats only (_monster has it); here it hung one on every
	# chest, gate, push block, heart and coin, and the phone renderer lights a mesh with 8 lamps at most
	# var glow := OmniLight3D.new()                  # a dark bat in a dark cave: a faint light so it can be seen coming
	# glow.light_color = Color(0.75, 0.6, 1.0)
	# glow.light_energy = 0.9
	# glow.omni_range = 1.6
	# glow.position = Vector3(0.0, 0.5, 0.5)
	# holder.add_child(glow)
	add_child(holder)
	return holder

static var _blob_tex: Texture2D = null
static func _blob() -> Texture2D:
	if _blob_tex == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d * d, 0.0, 1.0)))
		_blob_tex = ImageTexture.create_from_image(img)
	return _blob_tex

# ================================================================ every frame

func tick(dt: float) -> void:
	_t += dt
	_sync_people(dt)
	_sync_boss(dt)
	_sync_sprites()
	_sync_things()
	if dungeon:
		_sync_dungeon(dt)
	for fl in _flames:
		var fs: float = float(fl.get_meta("size")) * (0.85 + 0.2 * sin(_t * 11.0 + fl.position.x * 3.0) + 0.08 * sin(_t * 23.0 + fl.position.z))
		fl.scale = Vector3(fs * 0.7, fs, fs * 0.7)
	for pl in _pools:
		if pl[2]:
			var ps: float = float(pl[1]) * (0.94 + 0.05 * sin(_t * 9.0 + pl[0].position.x * 2.0) + 0.03 * sin(_t * 17.0 + pl[0].position.z))
			pl[0].scale = Vector3(ps, 1.0, ps)
	_camera(dt)

## Gates, the boss door, plates, push blocks and the portal follow area.gd.
func _sync_dungeon(dt: float) -> void:
	for g in _gates:
		g[0].visible = not WorldState.has_flag(g[1])
	var boss: bool = area.boss_alive()
	for l in _locks:
		l.visible = boss
	for pl in _plates:
		var on: bool = WorldState.has_flag(pl[1])
		var mi: MeshInstance3D = pl[0]
		mi.position.y = 0.0 if on else 0.05
		mi.material_override = _ball_mat(Color(1.0, 0.85, 0.4)) if on else _plate_off()
	while _blocks.size() < area.blocks.size():
		var b := _spawn("dungeon/Pedestal", Vector3.ZERO, 0.0, Vector3(0.9, 0, 0))
		var t0: Vector2i = area.blocks[_blocks.size()]
		b.position = Vector3(t0.x + 0.5, 0.0, t0.y + 0.5)
		_blocks.append(b)
	for i in _blocks.size():
		var node: Node3D = _blocks[i]
		node.visible = i < area.blocks.size()
		if node.visible:
			var bt: Vector2i = area.blocks[i]
			node.position = node.position.lerp(Vector3(bt.x + 0.5, 0.0, bt.y + 0.5), clampf(dt * 14.0, 0.0, 1.0))
	_portal.visible = not area.portal.is_empty()
	if _portal.visible:
		var pt: Vector2i = area.portal["tile"]
		_portal.position = Vector3(pt.x + 0.5, 0.75 + 0.06 * sin(_t * 3.0), pt.y + 0.5)
		_portal.rotation = Vector3(PI * 0.5, _t * 2.5, 0.0)
	if _lamp != null:
		_lamp.position = to3(player.position, 1.3)

var _plate_mat: StandardMaterial3D
func _plate_off() -> StandardMaterial3D:
	if _plate_mat == null:
		_plate_mat = _mat(Color(0.6, 0.53, 0.3))
	return _plate_mat

func _sprite(i: int) -> Sprite3D:
	while _sprites.size() <= i:
		var sp := Sprite3D.new()
		sp.pixel_size = S
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.region_enabled = true
		sp.scale = Vector3(1.0, SPRITE_TALL, 1.0)
		add_child(sp)
		_sprites.append(sp)
		var sh := MeshInstance3D.new()
		sh.mesh = _shadow_mesh
		sh.material_override = _shadow_mat
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sh)
		_shadows.append(sh)
	return _sprites[i]

## Everything the 2D actors drew through art.gd this frame, shown as upright sprites standing in the world.
func _sync_sprites() -> void:
	var frame := Engine.get_process_frames()
	var nodes: Array = [area, player]
	for c in area.get_children():
		if c is Node2D and Art.captured.has(c.get_instance_id()):
			nodes.append(c)
	var n := 0
	for node in nodes:
		if node == null or not is_instance_valid(node) or not node.visible:
			continue
		if (node == player and _hero != null) or _bats.has(node.get_instance_id()) or (_boss3d != null and node.get_instance_id() == _boss_id):
			continue                               # shown as a 3D model (_sync_people)
		var e = Art.captured.get(node.get_instance_id())
		if e == null or frame - int(e["f"]) > 2:
			continue
		var origin: Vector2 = node.position if node != area else Vector2.ZERO
		var k := 0
		for it in e["items"]:
			var src: Rect2 = it[1]
			var dst: Rect2 = it[2]
			# where it stands; anything drawn above that line is lifted off the floor instead of pushed north
			var raised: bool = it[5] != INF
			var gy: float = float(it[5]) if raised else dst.end.y
			var feet := origin + Vector2(dst.get_center().x, gy)
			var sp := _sprite(n)
			sp.texture = it[0]
			sp.region_rect = src
			sp.flip_h = it[3]
			sp.modulate = it[4]
			sp.offset = Vector2(0, src.size.y * 0.5)
			sp.scale = Vector3(dst.size.x / maxf(1.0, src.size.x), dst.size.y / maxf(1.0, src.size.y) * SPRITE_TALL, 1.0)
			sp.position = to3(feet, 0.02 + maxf(0.0, gy - dst.end.y) * S * SPRITE_TALL) + Vector3(0, 0, 0.004 * k)
			sp.visible = true
			var sh: MeshInstance3D = _shadows[n]
			sh.position = to3(feet, 0.03) + Vector3(0, 0, -0.05)
			sh.scale = Vector3(dst.size.x * S * 0.7, 1.0, dst.size.x * S * 0.36)
			sh.visible = not raised
			n += 1
			k += 1
	for i in range(n, _sprites.size()):
		_sprites[i].visible = false
		_shadows[i].visible = false

# ---------------------------------------------------------------- people and monsters as 3D models

func _build_people() -> void:
	area.npc3d = false
	if not People.available():
		return
	_hero = People.new()
	add_child(_hero)
	if not _hero.setup(People.hero_look(WorldState.male, WorldState.hair)):
		_hero.queue_free()
		_hero = null
		return
	_hero.arm()
	_hero.face_now(_yaw_of(Vector2(player.facing)))
	_was = {"sword": player.sword_t, "invuln": player.invuln, "item": player.item_t, "dead": player.dead}
	for n in area.def.get("npcs", []):
		var who = People.new()
		add_child(who)
		if not who.setup(People.npc_look(String(n["id"]))):
			who.queue_free()
			continue
		var c := Vector2((float(n["x"]) + 0.5) * T, (float(n["y"]) + 0.5) * T + 5.0)
		who.position = to3(c)
		who.player.seek(fmod(float(int(n["x"]) * 3 + int(n["y"])) * 0.37, 2.0), true)
		var mark := Label3D.new()
		mark.text = "..."
		mark.font_size = 56
		mark.pixel_size = 0.006
		mark.outline_size = 14
		mark.modulate = Color(1.0, 0.96, 0.85)
		mark.outline_modulate = Color(0.08, 0.06, 0.08)
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = true
		add_child(mark)
		_npcs.append([n, who, mark])
	area.npc3d = true                              # area.gd stops noting the villagers' sprites

## Model yaw for a world-px direction (models face +Z = south on screen).
func _yaw_of(d: Vector2) -> float:
	return atan2(d.x, d.y)

func _sync_people(dt: float) -> void:
	_mark_t -= dt
	if _mark_t <= 0.0:
		_mark_t = 0.5
		for e in _npcs:
			_marks[String(e[0]["id"])] = Guide.npc_mark(String(e[0]["id"]), WorldState)
	if _hero != null:
		var p = player
		var blink: bool = p.invuln > 0.0 and int(p.invuln * 20.0) % 2 == 0 and not p.dead
		_hero.visible = p.visible and not blink
		_hero.position = to3(p.position + Vector2(0, 3))
		if _hero.sword != null:
			_hero.sword.visible = p.has_sword()
		if _hero.shield != null:
			_hero.shield.visible = p.has_shield()
		var dir := Vector2(p.facing)
		if p.moving and p.sword_t <= 0.0 and not p.shielding and p.vel.length() > 8.0:
			dir = p.vel
		if p.dead and not _was["dead"]:
			_hero.once("death", 1.3, true)
		elif not p.dead and _was["dead"]:
			_hero.release()
		elif p.sword_t > float(_was["sword"]):
			_hero.once("attack" if randf() < 0.6 else "attack2", 1.7)
		elif p.invuln > float(_was["invuln"]) and p.invuln > 0.5:
			_hero.once("hit", 1.2)
		elif p.item_t > float(_was["item"]):
			_hero.once("spell", 1.4)
		_was = {"sword": p.sword_t, "invuln": p.invuln, "item": p.item_t, "dead": p.dead}
		if p.moving:
			if p.shielding:
				_hero.loop("walk", 0.9)
			else:
				_hero.loop("jog", clampf(p.vel.length() / 62.0, 0.55, 1.15))
		else:
			_hero.loop("shield" if p.shielding else "idle")
		if p.spin_t > 0.0:                       # the spinning strike: one full turn
			_hero.face_now(_yaw_of(Vector2(p.facing)) + (1.0 - p.spin_t / p.SPIN_TIME) * TAU)
		else:
			_hero.tick(dt, _yaw_of(dir))
	for e in _npcs:
		var n: Dictionary = e[0]
		var who = e[1]
		var shown: bool = area._npc_visible(n)
		who.visible = shown
		var c := Vector2((float(n["x"]) + 0.5) * T, (float(n["y"]) + 0.5) * T)
		var near: bool = shown and c.distance_to(player.position) < 26.0
		var look: Dictionary = People.npc_look(String(n["id"]))
		who.loop("talk" if near else String(look.get("idle", "idle")))
		who.tick(dt, _yaw_of(player.position - c) if shown and c.distance_to(player.position) < 56.0 else 0.0, 5.0)
		var mark: Label3D = e[2]
		var bang: bool = shown and not near and bool(_marks.get(String(n["id"]), false))
		mark.visible = near or bang
		if mark.visible:
			var want_text := "!" if bang else "..."
			if mark.text != want_text:
				mark.text = want_text
				mark.modulate = Color(1.0, 0.84, 0.3) if bang else Color(1.0, 0.96, 0.85)
			mark.position = who.position + Vector3(0.0, who.top + (0.3 + 0.1 * absf(sin(_t * 3.0)) if bang else 0.15 + 0.04 * sin(_t * 5.0)), 0.0)
	# monsters that have a kit model (MONSTERS); the rest stay sprites
	for c in area.get_children():
		if c is Node2D and c.get("style") != null and MONSTERS.has(String(c.get("id"))) and not _bats.has(c.get_instance_id()):
			var mon := _monster(String(c.get("id")))
			if mon == null:
				continue
			_bats[c.get_instance_id()] = [c, mon]
	for id in _bats.keys():
		var en = _bats[id][0]
		var model: Node3D = _bats[id][1]
		if not is_instance_valid(en) or en.is_queued_for_deletion():
			model.queue_free()
			_bats.erase(id)
			continue
		var m: Dictionary = MONSTERS[String(en.id)]
		var up: float = float(m.get("up", 0.0))
		if up > 0.0:
			up += 0.12 * sin(_t * 4.0 + float(id % 7))
		elif String(en.style["move"]) == "hop" and String(en.state) == "hop":
			up = 0.35 * maxf(0.0, sin(clampf(float(en.t), 0.0, 1.0) * PI))      # frogs leave the ground
		model.visible = en.visible and not (en.flash > 0.0 and int(_t * 30.0) % 2 == 0)
		var last: Vector3 = model.get_meta("last", model.position)
		model.position = to3(en.position + Vector2(0, float(en.style["size"]) * 0.35 if up <= 0.0 else 0.0), up)
		var step := Vector2(model.position.x - last.x, model.position.z - last.z)
		model.set_meta("last", model.position)
		if model.has_meta("made"):
			# the crab keeps its shell towards where it faces and walks sideways
			model.rotation.y = lerp_angle(model.rotation.y, _yaw_of(Vector2(en.facing)), clampf(dt * 8.0, 0.0, 1.0))
			model.get_meta("made").animate(dt, step.length() > 0.002)
		elif step.length() > 0.004 and en.kb.length() <= 1.0:
			model.rotation.y = lerp_angle(model.rotation.y, _yaw_of(step), clampf(dt * 8.0, 0.0, 1.0))
		var ap: AnimationPlayer = model.get_meta("ap") if model.has_meta("ap") else null   # (a null default still logs an error)
		if ap != null and model.has_meta("move"):
			var want: String = model.get_meta("move") if step.length() > 0.002 or not model.has_meta("idle") else model.get_meta("idle")
			if ap.current_animation != want:
				ap.play(want, 0.15)

## The area's boss as a model built in code (creatures3d.gd): the crab follows boss_crab.gd, the Hydra's
## five necks follow boss_hydra.gd head by head.
func _sync_boss(dt: float) -> void:
	var boss = area.boss_node
	if boss == null or not is_instance_valid(boss) or boss.is_queued_for_deletion():
		if _boss3d != null:
			_boss3d.queue_free()
			_boss3d = null
		return
	var bid := String(area.boss_def.get("id", ""))
	if _boss3d == null:
		if bid != "b00" and bid != "b01":
			return
		_boss3d = Creatures.new()
		add_child(_boss3d)
		_boss_id = boss.get_instance_id()
		if bid == "b00":
			_boss3d.make_crab(1.75, true)
			_boss3d.rotation.y = _yaw_of(Vector2(boss.facing))
		else:
			_boss3d.make_hydra(boss.head_x.size(), absf(float(boss.head_x[-1]) - float(boss.head_x[0])) * S + 1.4)
	if bid == "b00":
		var moving: bool = boss.state == "charge" or boss.state == "idle"
		_boss3d.visible = not (boss.flash > 0.0 and int(_t * 30.0) % 2 == 0)
		_boss3d.position = to3(boss.position + Vector2(0, 4))
		_boss3d.rotation.y = lerp_angle(_boss3d.rotation.y, _yaw_of(Vector2(boss.facing)), clampf(dt * 10.0, 0.0, 1.0))
		_boss3d.animate(dt, moving, boss.state == "wind" or boss.state == "charge", boss.state == "stun")
		_boss3d.set_hp(float(boss.hp) / float(maxi(1, boss.max_hp)))
	else:
		var mid := Vector2(float(boss.head_x[boss.head_x.size() / 2]), boss.base_y)
		_boss3d.position = to3(mid + Vector2(0, -6))
		_boss3d.hydra_tick(dt)
		var regrow_full: float = boss.HydraEngine.REGROW_P2 if boss.eng.phase() == 2 else boss.HydraEngine.REGROW_P1
		for i in boss.head_x.size():
			var root := Vector3((float(boss.head_x[i]) - mid.x) * S * 0.8, 0.45, 0.35)
			var target := Vector3((float(boss.head_x[i]) - mid.x) * S, 0.0, (48.0 + 6.0) * S)
			_boss3d.hydra_pose(i, dt, root, target, String(boss.eng.heads[i]), String(boss.atk[i]["state"]),
				clampf(1.0 - float(boss.eng.regrow[i]) / maxf(0.01, regrow_full), 0.0, 1.0) if String(boss.eng.heads[i]) == "stump" else 0.0, float(boss.flash[i]) > 0.0)
		_boss3d.set_hp(float(boss.eng.hp) / float(maxi(1, boss.eng.max_hp)))

## Enemy id -> the kit model that plays it. size = longest side in tiles, up = how high it flies,
## move / idle = animation names (the end of the name is enough), tint = colour over the model's own.
const MONSTERS := {
	"e01": {"file": "chars/Pigeon.gltf", "size": 0.95, "up": 0.95, "move": "Fast_Flying", "idle": "Flying_Idle"},   # Giant Gull: the kit's pigeon, repainted white (tools/hesperia_models.py)
	"e02": {"make": "crab", "size": 0.62},                                                                                             # Rock Crab (creatures3d.gd)
	"e03": {"file": "chars/Frog.fbx", "size": 0.8, "move": "Frog_Jump", "idle": "Frog_Idle"},                                                # Marsh Frog
	"e04": {"file": "chars/Snake.fbx", "size": 1.0, "move": "Snake_Walk", "idle": "Snake_Idle", "tint": Color(0.7, 0.95, 1.1)},              # Water Snake
	"e07": {"file": "chars/Spider.fbx", "size": 1.05, "move": "Spider_Walk", "idle": "Spider_Idle", "tint": Color(1.9, 1.5, 1.5), "glow": true},                                        # Giant Spider
	"e08": {"file": "chars/Bat.fbx", "size": 0.8, "up": 0.85, "move": "Bat_Flying", "glow": true},                                           # Cave Bat
	"e15": {"file": "chars/Snake.fbx", "size": 0.55, "move": "Snake_Walk", "idle": "Snake_Idle", "tint": Color(0.45, 0.12, 0.16), "flat": 0.45},   # Marsh Leech: a small dark snake kept low
}
static var _tints := {}

func _monster(id: String) -> Node3D:
	var m: Dictionary = MONSTERS[id]
	if m.has("make"):
		var made = Creatures.new()
		made.make_crab(float(m["size"]), false)
		var hold := Node3D.new()
		hold.add_child(made)
		hold.set_meta("made", made)
		add_child(hold)
		return hold
	var path := MODELS + String(m["file"])
	if not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	if not (ps is PackedScene):
		return null
	var holder := Node3D.new()
	var body: Node3D = ps.instantiate()
	holder.add_child(body)
	var parts: Array = []
	_collect(body, Transform3D.IDENTITY, parts)
	var box := AABB()
	for i in parts.size():
		var b: AABB = (parts[i][1] as Transform3D) * (parts[i][0] as Mesh).get_aabb()
		box = b if i == 0 else box.merge(b)
	var k: float = float(m["size"]) / maxf(0.001, maxf(box.size.x, box.size.z))
	body.scale = Vector3(k, k * float(m.get("flat", 1.0)), k)
	var flies: bool = float(m.get("up", 0.0)) > 0.0
	body.position = Vector3(-box.get_center().x * k, (-box.get_center().y if flies else -box.position.y) * k * float(m.get("flat", 1.0)), -box.get_center().z * k)
	if m.has("tint"):
		_tint_all(body, m["tint"])
	var ap: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	if ap != null:
		for key in ["move", "idle"]:
			for a in ap.get_animation_list():
				if m.has(key) and String(a).ends_with(String(m[key])):
					ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
					holder.set_meta(key, String(a))
		holder.set_meta("ap", ap)
		if holder.has_meta("move"):
			ap.play(holder.get_meta("move"))
			ap.seek(randf(), true)
	if m.get("glow", false):
		var glow := OmniLight3D.new()                  # a dark bat in a dark cave: a faint light so it can be seen coming
		glow.light_color = Color(0.75, 0.6, 1.0)
		glow.light_energy = 0.9
		glow.omni_range = 1.6
		glow.position = Vector3(0.0, 0.5, 0.5)
		holder.add_child(glow)
	add_child(holder)
	return holder

func _tint_all(n: Node, col: Color) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var src = mi.mesh.surface_get_material(si)
			if src is BaseMaterial3D:
				var key := "%d %s" % [src.get_instance_id(), col.to_html()]
				if not _tints.has(key):
					var m2: BaseMaterial3D = src.duplicate()
					m2.albedo_color = Color(m2.albedo_color.r * col.r, m2.albedo_color.g * col.g, m2.albedo_color.b * col.b)
					_tints[key] = m2
				mi.set_surface_override_material(si, _tints[key])
	for c in n.get_children():
		_tint_all(c, col)

func _ball(i: int) -> MeshInstance3D:
	while _balls.size() <= i:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 10
		sm.rings = 5
		mi.mesh = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_balls.append(mi)
	return _balls[i]

func _ball_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _ball_mats.has(key):
		_ball_mats[key] = _mat(col, null, 0.9)
	return _ball_mats[key]

const PICKUP := {"heart": "pickups/heart", "obol": "pickups/coin-gold"}   # Kenney Platformer Kit
var _pick_n := {}
## Chests, sparkling finds, dropped hearts / coins, enemy bolts and hit sparks.
func _sync_things() -> void:
	var n := 0
	for cb in _cold:                              # a cold brazier takes flame the moment its flag is set
		if not cb[2] and WorldState.has_flag(cb[0]):
			cb[2] = true
			_flame(cb[1] + Vector3(0, 0.42, 0), 0.5)
			_pool(cb[1] + Vector3(0, 0.04, 0), 4.0, Color(0.4, 0.75, 1.0, 0.28))
			var cl := OmniLight3D.new()
			cl.light_color = Color(0.5, 0.8, 1.0)
			cl.light_energy = 2.2
			cl.omni_range = 5.0
			cl.position = cb[1] + Vector3(0, 1.0, 0)
			add_child(cl)
	var chests: Array = area.def.get("chests", [])
	for i in chests.size():
		var c: Dictionary = chests[i]
		var shown: bool = area._chest_visible(c)
		var opened: bool = WorldState.has_flag(c.get("flag", ""))
		var cp := Vector2((float(c["x"]) + 0.5) * T, (float(c["y"]) + 0.6) * T)
		if String(c.get("look", "")) == "sparkle":
			if shown and not opened:
				var b := _ball(n)
				n += 1
				b.material_override = _ball_mat(Color(1.0, 0.92, 0.55))
				b.scale = Vector3.ONE * (0.2 + 0.05 * sin(_t * 5.0 + i))
				b.position = to3(cp, 0.35 + 0.08 * sin(_t * 3.0 + i))
				b.visible = true
			continue
		if not _chests.has(i):
			_chests[i] = _spawn("Prop_Chest_Closed", to3(cp), 0.0, Vector3(0.85, 0, 0))
		var node: Node3D = _chests[i]
		node.visible = shown
		node.scale = Vector3(1.0, 0.55 if opened else 1.0, 1.0)      # an opened chest sits lower: its lid is off
	_pick_n = {}
	for d in area.drops:
		if float(d["ttl"]) < 3.0 and int(float(d["ttl"]) * 8.0) % 2 == 0:
			continue
		var kind := String(d["kind"])
		var dp: Vector3 = to3(d["pos"], 0.3 + 0.07 * sin(_t * 4.0 + float(d["pos"].x)))
		if _picks.has(kind) and ResourceLoader.exists(MODELS + PICKUP[kind] + ".glb"):
			var pool: Array = _picks[kind]
			var used: int = int(_pick_n.get(kind, 0))
			if pool.size() <= used:
				pool.append(_spawn(PICKUP[kind], Vector3.ZERO, 0.0, Vector3(0.42, 0, 0)))
			var pk: Node3D = pool[used]
			_pick_n[kind] = used + 1
			pk.position = dp - Vector3(0, 0.2, 0)
			pk.rotation.y = _t * 3.0
			pk.visible = true
			continue
		var b := _ball(n)
		n += 1
		b.material_override = _ball_mat(Color(0.9, 0.2, 0.3) if kind == "heart" else (Color(0.95, 0.8, 0.3) if kind == "obol" else Color(0.3, 0.75, 0.95)))
		b.scale = Vector3(0.26, 0.26, 0.26 if kind != "obol" else 0.08)
		b.rotation.y = _t * 3.0 if kind == "obol" else 0.0
		b.position = dp
		b.visible = true
	for kind in _picks:
		for i in range(int(_pick_n.get(kind, 0)), (_picks[kind] as Array).size()):
			_picks[kind][i].visible = false
	for bl in area.bolts:
		var b := _ball(n)
		n += 1
		b.material_override = _ball_mat(Color(1.0, 0.55, 0.15))
		b.scale = Vector3.ONE * 0.26
		b.rotation.y = 0.0
		b.position = to3(bl["pos"], 0.7)
		b.visible = true
	for i in range(n, _balls.size()):
		_balls[i].visible = false
	var mm := _sparks.multimesh
	var k := 0
	for pt in area.parts:
		if k >= mm.instance_count:
			break
		var life := clampf(float(pt["t"]) / maxf(0.01, float(pt["m"])), 0.0, 1.0)
		var sc := float(pt["s"]) * 0.5 * (0.4 + 0.6 * life)
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * sc), to3(pt["p"], 0.55)))
		var col: Color = pt["c"]
		mm.set_instance_color(k, Color(col.r, col.g, col.b, 1.0))
		k += 1
	mm.visible_instance_count = k

func _camera(dt: float) -> void:
	var want := to3(player.position, 0.8)
	if not outdoor:                               # rooms: do not look far past the south wall into the dark
		want.z = minf(want.z, float(area.h) - 3.5)
	_focus = _focus.lerp(want, clampf(dt * 7.0, 0.0, 1.0))
	var shake := Vector3.ZERO
	if area.shake_t > 0.0:
		shake = Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), 0.0)
	cam.position = _focus + Vector3(0.0, sin(PITCH), cos(PITCH)) * CAM_DIST + shake
	cam.rotation = Vector3(-PITCH, 0.0, 0.0)

func snap() -> void:
	if player != null and cam != null:
		_focus = to3(player.position, 0.8)
		if not outdoor:
			_focus.z = minf(_focus.z, float(area.h) - 3.5)
		_camera(0.0)

## Where a world-px point is on screen, in the game's 384x216 units (for the light and the closing iris).
func screen_uv(p: Vector2, up: float = 0.8) -> Vector2:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var px := cam.unproject_position(to3(p, up))
	var real: Vector2 = Vector2(get_viewport().size)
	return Vector2(px.x / maxf(1.0, real.x), px.y / maxf(1.0, real.y)) if vs.x > 0.0 else Vector2(0.5, 0.5)

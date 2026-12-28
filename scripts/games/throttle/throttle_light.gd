extends RefCounted

## Throttle: everything that is light and nothing else. Each course has a MOOD (time of day and weather): the colour and
## height of the sun, the sky, the haze. On top of that, as far as the device can carry it:
##  - the sun's glare with rays, and the flecks it leaves in the lens when nothing stands in front of it;
##  - shafts of light between the trees, shadows of clouds that wander over the land (in the land's shader);
##  - lanterns along the trail and a real headlight when it gets dark, northern lights, a storm with lightning;
##  - the glow of a burning nitro tank, a ring of light where a trick lands, sparks off the rocks.
## `w` = the world (throttle_world.gd). Nothing here changes how the race goes.

const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const Fx = preload("res://scripts/games/throttle/throttle_fx.gd")

## What a mood changes in the country's own palette (throttle_world.gd THEMES). amb = light from everywhere;
## dark = headlights and lanterns are on; shafts, clouds = how much of them (0..1).
const MOODS := {
	"day": {"clouds": 0.30, "shafts": 0.7},
	"fire": {"sky": Color("3a0d0c"), "hz": Color("ff6a26"), "sun": Color("ffb27a"), "sun_e": 1.35, "high": 24.0, "fog": Color("8a3216"), "fog_k": 0.8, "amb": 0.95, "dark": true},
	"show": {"sun_e": 0.62, "amb": 0.5},
	"dawn": {"sky": Color("5c86c8"), "hz": Color("ffcfa6"), "sun": Color("ffce96"), "sun_e": 1.75, "high": 18.0, "fog": Color("f4d2b6"), "fog_k": 1.8, "amb": 0.62, "clouds": 0.2, "shafts": 1.0},
	"golden": {"sky": Color("3570bc"), "hz": Color("ffd596"), "sun": Color("ffc274"), "sun_e": 1.85, "high": 19.0, "fog": Color("f3cd98"), "fog_k": 1.15, "amb": 0.58, "clouds": 0.28, "shafts": 1.0},
	"dusk": {"sky": Color("2c3272"), "hz": Color("ff9262"), "sun": Color("ff9a5c"), "sun_e": 1.7, "high": 16.0, "fog": Color("b2727a"), "fog_k": 1.2, "amb": 0.62, "clouds": 0.2, "shafts": 0.8, "dark": true},
	"storm": {"sky": Color("38434f"), "hz": Color("97a7a8"), "sun": Color("cfdce6"), "sun_e": 0.85, "high": 46.0, "fog": Color("8a9a98"), "fog_k": 1.25, "amb": 0.66, "clouds": 0.42, "shafts": 0.0, "dark": true, "storm": true},
	"aurora": {"sky": Color("081634"), "hz": Color("245070"), "sun": Color("b4d0ff"), "sun_e": 1.05, "high": 36.0, "fog": Color("22405c"), "fog_k": 0.9, "amb": 0.78, "clouds": 0.0, "shafts": 0.0, "dark": true, "aurora": true},
}
const MOOD_OF := {"creekside": "dawn", "timberline": "golden", "redrock": "golden", "oldmine": "dusk", "monsoon": "storm", "fernfalls": "dawn", "whiteout": "aurora", "frostpeak": "dawn",
	"elkpass": "golden", "wolfcreek": "dawn", "brokenridge": "dusk",
	"sawmill": "golden", "scorpion": "dusk", "sidewinder": "dawn", "vinedrop": "storm", "polar": "aurora", "icefall": "golden"}

var w
var mood: Dictionary = {}
var mats: Array = []
var _to_sun := Vector3.UP
var _halo: MeshInstance3D = null
var _flecks: Array = []          # [node, how far along the line through the middle of the picture, size, strength]
var _clear := 0.0                # 0..1: how much of the sun is seen
var _look_t := 0.0
var _seen := false
var _lamp: SpotLight3D = null
var _flash := 0.0
var _bolt: MeshInstance3D = null
var _next := 6.0
var _rings: Array = []           # [node, age]
var _sparks: CPUParticles3D = null
var _sun_e := 1.0
var _amb := 0.6
var rng := RandomNumberGenerator.new()

static func mood_of(track: Dictionary) -> String:
	return "show" if track.get("theme", "") == "arena" else "fire" if track.get("theme", "") == "volcano" else str(MOOD_OF.get(str(track.get("id", "")), "day"))

static func paint(p: Dictionary, track: Dictionary) -> void:
	var m: Dictionary = MOODS[mood_of(track)]
	for k in ["sky", "hz", "sun", "sun_e", "high", "fog"]:
		if m.has(k):
			# the country keeps a little of its own colour
			p[k] = (p[k] as Color).lerp(m[k], 0.82) if m[k] is Color else m[k]
	p.fog_d = float(p.fog_d) * float(m.get("fog_k", 1.0))

static func is_dark(track: Dictionary) -> bool:
	return bool((MOODS[mood_of(track)] as Dictionary).get("dark", false))

# ---------- making it ----------

static func _glare(kind: String) -> Texture2D:
	return Fx.keep("light|" + kind, func() -> Texture2D:
		var n := 128 if kind != "ring" else 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var q := Vector2(x + 0.5, y + 0.5) / n * 2.0 - Vector2.ONE
				var r := q.length()
				var v := 0.0
				if kind == "sun":            # a hot middle, a wide veil, rays of uneven length
					var a := q.angle()
					var ray := pow(0.5 + 0.5 * cos(a * 7.0 + 0.6), 5.0) * 0.7 + pow(0.5 + 0.5 * cos(a * 11.0 + 2.0), 8.0) * 0.5
					v = exp(-r * 9.0) * 1.1 + 0.32 * pow(maxf(0.0, 1.0 - r), 2.4) + 0.20 * ray * pow(maxf(0.0, 1.0 - r * (1.25 - 0.3 * ray)), 2.0)
				elif kind == "ring":         # one fleck in the lens: a disc with a bright rim
					v = (0.35 + 0.65 * smoothstep(0.55, 0.9, r)) * (1.0 - smoothstep(0.9, 1.0, r))
				elif kind == "burst":        # a ring of light that runs outward
					v = pow(maxf(0.0, 1.0 - absf(r - 0.8) / 0.2), 2.0) + 0.25 * maxf(0.0, 1.0 - r) 
				elif kind == "shaft":        # soft at both sides, fading downwards
					v = pow(maxf(0.0, 1.0 - absf(q.x)), 1.6) * smoothstep(-1.0, -0.55, q.y) * (1.0 - smoothstep(0.1, 1.0, q.y))
				else:                        # "pool": round and soft
					v = pow(maxf(0.0, 1.0 - r), 2.0)
				v = clampf(v, 0.0, 1.0)
				img.set_pixel(x, y, Color(v, v, v, 1.0))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img))

func _add_mat(kind: String, col: Color, both: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _glare(kind)
	m.albedo_color = col
	m.disable_fog = true
	m.disable_receive_shadows = true
	if both:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _quad(size: Vector2, m: Material, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func setup(world) -> void:
	w = world
	var tr: Dictionary = w.track
	rng.seed = 900 + int(tr.index)
	mood = MOODS[mood_of(tr)]
	_sun_e = w._sun.light_energy
	_amb = w._env.ambient_light_energy
	_to_sun = w._sun.basis.z.normalized()
	var skull: bool = w._voodoo()
	var cloudy: float = 0.0 if tr.theme in ["arena", "volcano"] or skull else float(mood.get("clouds", 0.0))
	for m in [w.land.land_mat, w.land.trail_mat, w.land.middle_mat]:
		m.set_shader_parameter("clouds", cloudy)
	var sun_col: Color = (w.pal.sun as Color)
	if tr.theme not in ["arena", "volcano"] and not skull and not mood.get("storm", false) and not mood.get("aurora", false) and w.quality > 0:
		_halo = _quad(Vector2(620, 620), _add_mat("sun", Color(sun_col.r, sun_col.g * 0.94, sun_col.b * 0.82, 0.0)), w._root)
		for f in [[0.55, 0.16, 0.10, Color("ffd9a0")], [1.35, 0.09, 0.14, Color("a0ffd0")], [1.75, 0.24, 0.07, Color("ffb0d0")], [0.25, 0.05, 0.16, Color("b0d0ff")]]:
			var mat := _add_mat("ring", f[3])
			mat.no_depth_test = true
			_flecks.append([_quad(Vector2.ONE * float(f[1]), mat, w._root), f[0], f[2]])
			_flecks[-1][0].visible = false
	if float(mood.get("shafts", 0.0)) > 0.0 and tr.theme in ["forest", "jungle", "wild", "snow"] and not skull:
		_shafts(float(mood.shafts), sun_col)
	if tr.theme == "arena" and not skull:
		_show()
	elif mood.get("dark", false) or skull:
		_lanterns(skull)
	if w.is_dark() and w.quality > 0:
		_lamp = SpotLight3D.new()                    # one real light: the headlight of whoever this picture follows
		_lamp.light_color = Color("ffedc8") if not skull else Color("c8ff9a")
		_lamp.light_energy = 5.0
		_lamp.spot_range = 34.0
		_lamp.spot_angle = 27.0
		_lamp.spot_attenuation = 0.9
		_lamp.light_specular = 0.4
		_lamp.shadow_enabled = false
		w._root.add_child(_lamp)
	if mood.get("aurora", false) and not skull:
		_aurora()
	for k in 3:
		var ring := _quad(Vector2.ONE, _add_mat("burst", Color(1.0, 0.8, 0.3), true), w._root)
		ring.rotation.x = -PI / 2.0
		ring.visible = false
		_rings.append([ring, 9.0])
	_sparks = CPUParticles3D.new()
	_sparks.amount = 14
	_sparks.lifetime = 0.45
	_sparks.one_shot = true
	_sparks.explosiveness = 0.9
	_sparks.emitting = false
	_sparks.local_coords = false
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 3.0
	_sparks.initial_velocity_max = 8.0
	_sparks.gravity = Vector3(0, -14, 0)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.035, 0.035, 0.16)
	_sparks.mesh = bit
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(2.2, 1.35, 0.45)
	_sparks.material_override = hot
	_sparks.particle_flag_align_y = false
	w._root.add_child(_sparks)

## Light that falls through the trees beside the trail, all of it leaning the way the sun stands.
func _shafts(much: float, col: Color) -> void:
	var tr: Dictionary = w.track
	var mesh := QuadMesh.new()
	mesh.size = Vector2(3.4, 17.0)
	mesh.center_offset = Vector3(0, 6.0, 0)
	var spots: Array = []
	var gap: int = [34, 24, 15][w.quality]
	for i in range(30, int(tr.fin) - 10, gap):
		if tr.open[i] == 1:
			continue
		var j := i + rng.randi_range(-6, 6)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var d := side * (float(tr.lim[j]) + rng.randf_range(0.5, 7.0))
		var p := Tracks.at(tr, j, signf(d) * float(tr.lim[j]))
		var c: Vector3 = tr.pos[j]
		var rt: Vector2 = tr.right[j]
		var x := c.x + rt.x * d
		var z := c.z + rt.y * d
		p = Vector3(x, w.land.height(x, z), z)
		var up := (_to_sun + Vector3(0, 0.55, 0)).normalized()
		var td: Vector2 = tr.dir[j]
		var face := Vector3(-td.x, 0, -td.y)               # the flat of it towards the riders who come
		var right := up.cross(face).normalized()
		var k := rng.randf_range(0.7, 1.35)
		spots.append(Transform3D(Basis(right * k, up * k, right.cross(up).normalized() * k), p))
	if spots.is_empty():
		return
	var m := _add_mat("shaft", Color(col.r, col.g, col.b * 0.85) * (0.30 * much), true)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # never a wall of light in front of the lens
	m.distance_fade_min_distance = 4.0
	m.distance_fade_max_distance = 13.0
	_many(mesh, m, spots, 100.0)

func _many(mesh: Mesh, m: Material, spots: Array, end: float) -> void:
	for from in range(0, spots.size(), 6):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = mini(6, spots.size() - from)
		for k in mm.instance_count:
			mm.set_instance_transform(k, spots[from + k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = end
		w._root.add_child(mi)

## Lanterns on poles along the trail, each with its glow and a pool of light on the ground.
func _lanterns(skull: bool) -> void:
	var tr: Dictionary = w.track
	var col := Color("ffb454") if not skull else Color("7dff4a")
	if tr.theme == "volcano" and not skull:
		col = Color("ff7a2a")
	var pole: SurfaceTool = w.new_st()
	w.rod(pole, Vector3(0, -0.6, 0), Vector3(0, 2.3, 0), 0.045, Color("4a3524"), 5)
	w.rod(pole, Vector3(0, 2.25, 0), Vector3(0, 2.25, -0.5), 0.03, Color("4a3524"), 5)
	w.cyl(pole, w.at(0, 2.16, -0.5), 0.15, 0.03, 0.14, Color("23252b"), 8)
	var glass: SurfaceTool = w.new_st()
	w.cyl(glass, w.at(0, 1.9, -0.5), 0.09, 0.12, 0.26, col.lightened(0.45), 8)
	var poles: Array = []
	var glows: Array = []
	var pools: Array = []
	var side := 1.0
	for i in range(16, int(tr.n) - 8, 26 if w.quality > 0 else 40):
		if (tr.way and i > int(tr.fin) + 50) or tr.open[i] == 1:
			continue
		side = -side
		var d: float = side * (float(tr.lim[i]) + 0.4)
		var p := Tracks.at(tr, i, d)
		var rt: Vector2 = tr.right[i]
		var into := Vector3(-rt.x * side, 0, -rt.y * side)
		var xf := Transform3D(Basis.looking_at(into, Vector3.UP), p)
		poles.append(xf)
		glows.append(Transform3D(Basis.IDENTITY, xf * Vector3(0, 2.0, -0.5)))
		# the pool lies on the trail, tilted as the trail is
		var a := Tracks.at(tr, i - 2, d - side * 1.8)
		var b := Tracks.at(tr, i + 2, d - side * 1.8)
		var along := (b - a).normalized()
		var across := (Tracks.at(tr, i, d - side * 3.0) - Tracks.at(tr, i, d - side * 0.4)).normalized()
		var up := along.cross(across).normalized()
		if up.y < 0.0:
			up = -up
		pools.append(Transform3D(Basis(along, up, along.cross(up).normalized()), (a + b) / 2.0 + up * 0.10))
	w._place(pole, glass, poles, null, null, 1)
	var g := _add_mat("pool", Color(col.r, col.g, col.b) * 0.85)
	g.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var gm := QuadMesh.new()
	gm.size = Vector2(1.9, 1.9)
	_many(gm, g, glows, 150.0)
	var lm := PlaneMesh.new()
	lm.size = Vector2(9.0, 7.0)
	_many(lm, _add_mat("pool", Color(col.r, col.g * 0.9, col.b * 0.8) * 0.42, true), pools, 90.0)

## The arena is lit like a show: pools of coloured light down the whole course, a beam standing over each.
func _show() -> void:
	var tr: Dictionary = w.track
	var tints := [Color("fff0d0"), Color("3f8cff"), Color("ff3f9c")]
	var pools: Array = [[], [], []]
	var beams: Array = [[], [], []]
	var k := 0
	for i in range(10, int(tr.n) - 8, 22 if w.quality > 0 else 36):
		var a := Tracks.at(tr, i - 3, 0.0)
		var b := Tracks.at(tr, i + 3, 0.0)
		var along := (b - a).normalized()
		var rt: Vector2 = tr.right[i]
		var across := Vector3(rt.x, 0, rt.y)
		var up := across.cross(along).normalized()
		if up.y < 0.0:
			up = -up
		pools[k % 3].append(Transform3D(Basis(along, up, along.cross(up).normalized()), (a + b) / 2.0 + up * 0.24))
		var td: Vector2 = tr.dir[i]
		beams[k % 3].append(Transform3D(Basis(across, Vector3.UP, Vector3(-td.x, 0, -td.y)), (a + b) / 2.0))
		k += 1
	var lm := PlaneMesh.new()
	lm.size = Vector2(11.0, 11.0)
	var bm := QuadMesh.new()
	bm.size = Vector2(9.0, 26.0)
	bm.center_offset = Vector3(0, 9.0, 0)
	for q in 3:
		var c: Color = tints[q]
		_many(lm, _add_mat("pool", c * (0.8 if q == 0 else 1.25), true), pools[q], 140.0)
		var m := _add_mat("shaft", c * 0.42, true)
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 5.0
		m.distance_fade_max_distance = 16.0
		_many(bm, m, beams[q], 160.0)
	# searchlights on the roofs of the stands
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in tr.pos:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var mid := (lo + hi) / 2.0
	var half := (hi - lo) / 2.0 + Vector2(38.0, 38.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn in 2:                       # two faces crossed: seen from any side
		var side := Vector3(3.5, 0, 0) if turn == 0 else Vector3(0, 0, 3.5)
		for e in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			st.set_uv(Vector2(0.5 + 0.5 * e[0], 0.3 + 0.7 * e[1]))
			st.add_vertex(side * float(e[0]) * (1.0 + 2.2 * e[1]) + Vector3(0, 140.0 * e[1], 0))
	var beam := st.commit()
	var nth := 0
	for sx in [-1.0, 0.0, 1.0] if w.quality > 0 else []:
		for sz in [-1.0, 0.0, 1.0]:
			if sx == 0.0 and sz == 0.0:
				continue
			var sm := ShaderMaterial.new()
			sm.shader = Fx._shader(SWEEP)
			sm.set_shader_parameter("tint", Color(tints[nth % 3], 0.13))
			sm.set_shader_parameter("phase", nth * 1.9)
			sm.set_shader_parameter("glare", _glare("shaft"))
			var mi := MeshInstance3D.new()
			mi.mesh = beam
			mi.material_override = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 150.0
			mi.position = Vector3(mid.x + sx * half.x, float(tr.base[0]) + 27.0, mid.y + sz * half.y)
			w._root.add_child(mi)
			nth += 1

## A searchlight on the roof of the arena: a beam that swings slowly over the sky, each to its own beat.
const SWEEP := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color;
uniform float phase = 0.0;
uniform sampler2D glare : filter_linear_mipmap, repeat_disable;
void vertex() {
	float a = 0.5 * sin(TIME * 0.31 + phase);
	float b = 0.4 * sin(TIME * 0.23 + phase * 1.7 + 1.0);
	vec3 v = VERTEX;
	v = vec3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), v.z);
	VERTEX = vec3(v.x, v.y * cos(b) - v.z * sin(b), v.y * sin(b) + v.z * cos(b));
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = texture(glare, UV).r * tint.a;
}
"""

const AURORA := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
void fragment() {
	float fold = texture(detail, vec2(UV.x * 0.9 + TIME * 0.006, 0.2 + TIME * 0.002)).g;
	float comb = texture(detail, vec2(UV.x * 5.0 + fold * 0.6 - TIME * 0.011, 0.7)).r;
	float foot = 0.10 + 0.32 * fold;
	float h = (1.0 - UV.y - foot) / (1.0 - foot);
	float v = smoothstep(0.0, 0.05, h) * pow(max(0.0, 1.0 - h), 2.2) * (0.35 + 0.9 * comb) * smoothstep(0.30, 0.62, fold + 0.12);
	v *= smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = mix(vec3(0.15, 1.0, 0.55), vec3(0.62, 0.25, 0.95), smoothstep(0.15, 0.75, h)) * v * 0.85;
}
"""

func _aurora() -> void:
	var m := ShaderMaterial.new()
	m.shader = Fx._shader(AURORA)
	m.set_shader_parameter("detail", Fx.art("ground"))
	var mid: Vector2 = w.land.mid
	var far: float = float(w.land.span) + 520.0
	for k in 3:
		var a0 := TAU * k / 3.0 + 0.4
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for q in 25:
			var u := q / 24.0
			var a := a0 + u * 1.75
			var r := far * (1.0 + 0.06 * sin(u * 9.0 + k))
			for h in [1.0, 0.0]:
				v.append(Vector3(mid.x + cos(a) * r, float(w.land.high) + 90.0 + 430.0 * (1.0 - float(h)), mid.y + sin(a) * r))
				uv.append(Vector2(u, h))
			if q > 0:
				var j := q * 2
				idx.append_array([j - 2, j - 1, j, j, j - 1, j + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w._root.add_child(mi)

# ---------- what the race sets off ----------

## A trick has landed: a ring of light runs out over the ground.
func ring(p: Vector3, col: Color, big: float = 1.0) -> void:
	_rings.sort_custom(func(a, b): return a[1] > b[1])
	var r: Array = _rings[0]
	r[1] = 0.0
	r[0].position = p + Vector3(0, 0.14, 0)
	r[0].set_meta("big", big)
	(r[0].material_override as StandardMaterial3D).albedo_color = col
	r[0].visible = true

func sparks(p: Vector3, along: Vector3) -> void:
	_sparks.position = p + Vector3(0, 0.15, 0)
	_sparks.direction = (along.normalized() * 0.8 + Vector3.UP * 0.7).normalized()
	_sparks.restart()
	_sparks.emitting = true

## True once, in the moment lightning strikes: the game lets it thunder.
var struck := false

func _strike(cam: Camera3D) -> void:
	_flash = 1.0
	struck = true
	if _bolt != null:
		_bolt.queue_free()
	var st: SurfaceTool = w.new_st()
	var a := -cam.basis.z
	var base := Vector3(a.x, 0, a.z).normalized().rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * rng.randf_range(330.0, 520.0)
	var p := cam.position + base + Vector3(0, 210, 0)
	var side := base.cross(Vector3.UP).normalized()
	var paths: Array = [[p, 9, 1.8]]
	while not paths.is_empty():
		var go: Array = paths.pop_back()
		var q: Vector3 = go[0]
		for k in int(go[1]):
			var next := q + side * rng.randf_range(-20.0, 20.0) + Vector3(0, -rng.randf_range(20.0, 34.0), 0)
			var wide := side * float(go[2])
			w.quad(st, q - wide, q + wide, next + wide, next - wide, Color(0.86, 0.92, 1.0), base.normalized())
			if float(go[2]) > 1.0 and rng.randf() < 0.28:
				paths.append([next, 3, 0.7])
			q = next
	_bolt = MeshInstance3D.new()
	_bolt.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(2.4, 2.5, 3.0)
	_bolt.material_override = m
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._root.add_child(_bolt)

## Is there land between the lens and the sun?
func _free(p: Vector3) -> bool:
	for k in [6.0, 14.0, 26.0, 44.0, 70.0, 110.0, 170.0, 240.0]:
		var q: Vector3 = p + _to_sun * float(k)
		if w.land.inside(q.x, q.z) and w.land.height(q.x, q.z) > q.y - 0.5:
			return false
	return true

func update(dt: float) -> void:
	if w.cams.is_empty():
		return
	var cam: Camera3D = w.cams[0].cam
	if not is_instance_valid(cam) or not cam.is_inside_tree():
		return
	var here := cam.global_position
	if _halo != null:
		var front := -cam.global_basis.z.dot(_to_sun)
		_look_t -= dt
		if _look_t <= 0.0:
			_look_t = 0.12
			_seen = front > 0.35 and _free(here)
		_clear = move_toward(_clear, 1.0 if _seen else 0.0, dt * 5.0) if dt > 0.0 else (1.0 if _seen else 0.0)
		_halo.visible = front > 0.2
		_halo.global_transform = Transform3D(Basis.looking_at(_to_sun, Vector3.UP), here + _to_sun * 1100.0)
		(_halo.material_override as StandardMaterial3D).albedo_color.a = 1.0
		# the flecks lie on the line from the sun through the middle of the picture
		var show_ := _clear * smoothstep(0.72, 0.95, front) if w.cams.size() == 1 else 0.0
		for f in _flecks:
			f[0].visible = show_ > 0.02
			if show_ > 0.02:
				var on := _to_sun * cam.global_basis            # the sun in the camera's own axes
				var at := Vector2(on.x, on.y) / maxf(-on.z, 0.1) * (1.0 - float(f[1]))
				f[0].global_transform = cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(at.x, at.y, -1.0))
				var base: Color = f[0].get_meta("col") if f[0].has_meta("col") else (f[0].material_override as StandardMaterial3D).albedo_color
				f[0].set_meta("col", base)
				(f[0].material_override as StandardMaterial3D).albedo_color = Color(base.r, base.g, base.b, 1.0) * (float(f[2]) * show_)
	if _lamp != null:
		var who := int(w.cams[0].bike)
		var b = w.engine.bike(who)
		_lamp.visible = b.crash_t <= 0.0 and not b.out
		var fw := Vector3(cos(b.a) * cos(b.pitch), sin(b.pitch) - 0.12, sin(b.a) * cos(b.pitch)).normalized()
		_lamp.look_at_from_position(Vector3(b.pos.x, b.y + 1.35, b.pos.y) - fw * 0.4, Vector3(b.pos.x, b.y + 1.35, b.pos.y) + fw * 5.0)
	for r in _rings:
		if r[1] < 0.6:
			r[1] += dt
			var u := clampf(float(r[1]) / 0.6, 0.0, 1.0)
			r[0].scale = Vector3.ONE * (1.0 + 7.0 * (1.0 - (1.0 - u) * (1.0 - u))) * float(r[0].get_meta("big", 1.0))
			r[0].transparency = u
			r[0].visible = u < 1.0
	if mood.get("storm", false):
		_next -= dt
		if _next <= 0.0 and dt > 0.0:
			_next = rng.randf_range(6.0, 14.0)
			_strike(cam)
		if _flash > 0.0:
			_flash = maxf(0.0, _flash - dt * 2.2)
			var k := _flash * _flash * (0.55 + 0.45 * signf(sin(_flash * 41.0)))
			w._env.ambient_light_energy = _amb * (1.0 + 1.3 * k)
			w._sun.light_energy = _sun_e * (1.0 + 1.5 * k)
			w._env.background_energy_multiplier = 1.0 + 0.9 * k
			if _bolt != null:
				_bolt.visible = k > 0.22
			if _flash <= 0.0:
				w._env.background_energy_multiplier = 1.0

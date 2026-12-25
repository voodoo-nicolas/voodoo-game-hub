extends Node3D

## Bolt Towers: the 3D view. A round turntable full of bolts, nuts in groups of five, and two small bolts
## in front. The bolts never turn; nuts spin as they screw off one bolt and onto another; a sideways drag
## turns the table, an up / down drag tilts the view. Lives in a SubViewport.
##
## Cheap on purpose (a full table is over 800 nuts): every kind of piece is ONE MultiMesh with a small
## unshaded shader that does its own light, and the picture is only redrawn while something moves.
## What is on screen is a copy of the game (shown_*), changed when a nut lands, so the player can go on
## tapping while nuts are still in the air: the rules (bolt_towers_engine.gd) are always ahead of the view.

signal tapped(bolt: int)
signal landed(done: bool)

const E = preload("res://scripts/games/bolt_towers/bolt_towers_engine.gd")
const G := E.GROUP
const NH := 0.6          # height of a nut (0.3 until 2026-12-25: the owner wanted the bolts twice as high)
const NR := 0.56         # corner radius of a nut
const HOLE := 0.29       # radius of the hole through a nut
const ROD_R := 0.24      # radius of a bolt's rod (fills most of the hole)
const TIP := 0.42        # bare rod above a full bolt
const TRAY_Y := -0.3     # the small bolts stand on the bench, lower than the table
const LOOSE_MAX := 900
const MARKS := "res://games/bolt_towers/marks.png"
const WOOD := "res://games/bolt_towers/wood.png"
const BENCH := "res://games/bolt_towers/bench.png"

const COLORS := [Color("e5322d"), Color("2f6bff"), Color("ffc81f"), Color("1e9a3a"), Color("8f3fd8"),
	Color("ff7a1a"), Color("25c9e8"), Color("ff74b8"), Color("7a4420"), Color("a9e32e"),
	Color("f6f5ef"), Color("26347f"), Color("f2b98c"), Color("0c6e68")]
const HIDDEN := Color("767c88")
const HIDDEN_NEON := Color("2a2440")
const MARK_Q := 14
const MARK_SKULL := 15

const NUT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D marks : filter_linear_mipmap;
uniform float neon = 0.0;
uniform int finish = 0;   // 0 paint, 1 brushed metal, 2 candy
varying flat vec4 cust;
varying vec3 wn;
varying vec3 wp;
void vertex() {
	cust = INSTANCE_CUSTOM;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// custom: x mark (0 none, else mark + 1), y ink (0 dark, 1 white), z faded 0..1, w glow
	if (cust.z > 0.0 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) < cust.z) discard;
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec3 h = normalize(vec3(-0.42, 0.72, 0.55) + v);
	float d = max(dot(n, vec3(-0.42, 0.72, 0.55)), 0.0);
	float fill = max(dot(n, vec3(0.75, 0.25, 0.6)), 0.0);
	float s = pow(max(dot(n, h), 0.0), finish == 2 ? 60.0 : 22.0);
	float low = UV.x >= 0.0 ? smoothstep(-0.1, 0.55, UV.y) : 1.0;   // each nut's foot sits in shade
	vec3 c = base * (0.26 + 0.86 * d + 0.24 * fill) * mix(0.62, 1.0, low);
	if (finish == 1) {
		float brush = 0.5 + 0.5 * sin(wp.y * 260.0);
		c = mix(c, vec3(dot(c, vec3(0.33))), 0.18) * (0.86 + 0.22 * brush) + (base * 0.6 + 0.25) * s * 0.9;
	} else if (finish == 2) {
		// candy: light seems to come through it, brighter towards the foot of each nut, with a wet shine
		vec3 lit = mix(base, vec3(1.0), 0.06);
		float through = UV.x >= 0.0 ? 1.0 - smoothstep(0.0, 0.8, UV.y) : 0.0;
		c = lit * (0.42 + 0.55 * d + 0.55 * through) + base * pow(1.0 - max(dot(n, v), 0.0), 2.0) * 0.7
			+ vec3(0.55) * smoothstep(0.78, 0.9, dot(n, h)) * (UV.x >= 0.0 ? 0.25 : 1.0);
	} else {
		c += vec3(s * 0.22);
	}
	if (neon > 0.5) {
		float edge = UV.x >= 0.0 ? max(smoothstep(0.36, 0.5, abs(UV.x - 0.5)), smoothstep(0.3, 0.5, abs(UV.y - 0.5))) : 1.0;
		c = base * (0.13 + 0.12 * d) + base * edge * 1.15;
	}
	if (UV.x < -1.5) c *= 0.4 + 0.25 * smoothstep(-0.2, 0.0, UV.y);   // inside the hole: dark, a little light at its mouth
	if (cust.x > 0.5 && UV.x >= 0.0) {
		vec2 q = vec2((UV.x - 0.5) * 1.87, 0.5 - UV.y) * 1.08 + 0.5;
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
			float i = floor(cust.x - 0.5);
			float a = textureLod(marks, (vec2(mod(i, 4.0), floor(i / 4.0)) + q) / 4.0, 1.0).a;
			c = mix(c, mix(base * 0.16, vec3(0.92), cust.y), a * (neon > 0.5 ? 0.95 : 0.8));
		}
	}
	ALBEDO = c + (base + 0.12) * cust.w;
}
"""

const ROD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform float neon = 0.0;
varying flat vec4 cust;
varying vec3 wn;
varying vec3 wp;
varying float turn;
void vertex() {
	cust = INSTANCE_CUSTOM;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	turn = atan(VERTEX.z, VERTEX.x) / 6.28318;
}
void fragment() {
	if (cust.z > 0.0 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) < cust.z) discard;
	vec3 n = normalize(wn);
	float side = 1.0 - smoothstep(0.5, 0.8, n.y);
	float t = fract(wp.y / 0.085);
	float thread = mix(1.0, 0.34 + 0.9 * smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(0.6, 1.0, t)), side);
	float d = 0.35 + 0.75 * max(dot(n, vec3(-0.42, 0.72, 0.55)), 0.0) + 0.3 * max(dot(n, vec3(0.75, 0.25, 0.6)), 0.0);
	vec3 steel = mix(vec3(0.62, 0.68, 0.78), vec3(0.75, 0.70, 0.58), neon);
	ALBEDO = steel * d * thread * mix(1.0, 0.75, neon) + vec3(0.1, 0.8, 0.3) * cust.w;
}
"""

const TOP_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float neon = 0.0;
uniform float radius = 3.0;
varying vec3 lp;
varying vec3 wn;
void vertex() { lp = VERTEX; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float r = length(lp.xz) / radius;
	vec3 w = texture(tex, wn.y > 0.5 ? lp.xz * 0.16 : vec2(atan(lp.z, lp.x) * 1.3, lp.y * 0.6)).rgb;
	w *= wn.y > 0.5 ? 1.0 - 0.22 * smoothstep(0.55, 1.0, r) : 0.5 + 0.35 * max(dot(wn, vec3(-0.5, 0.1, 0.85)), 0.0);
	w *= wn.y > 0.5 ? 1.0 - 0.45 * smoothstep(0.012, 0.0, abs(r - 0.955)) : 1.0;
	vec3 dark = vec3(dot(w, vec3(0.33))) * vec3(0.10, 0.07, 0.2) + vec3(0.5, 0.05, 0.9) * smoothstep(0.02, 0.0, abs(r - 0.955)) * step(0.5, wn.y);
	ALBEDO = mix(w, dark, neon);
}
"""

## The bench fades out before its edge; the backdrop behind the 3D picture shows through.
const BENCH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float neon = 0.0;
uniform float radius = 3.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float r = length(lp.xz);
	vec3 w = texture(tex, lp.xz * vec2(0.11, 0.17)).rgb;
	w *= 1.0 - 0.62 * smoothstep(radius + 1.5, radius - 0.1, r);
	ALBEDO = mix(w, vec3(dot(w, vec3(0.33))) * vec3(0.14, 0.08, 0.3), neon);
	ALPHA = 1.0 - smoothstep(radius + 1.6, radius + 6.5, length(lp.xz * vec2(0.8, 1.0)));
}
"""

var engine: E
var vp: SubViewport               # set by the owner; paused while nothing moves
var skin := "classic"
var show_marks := false           # colour-blind shapes: only when the player turns them on
var finish := 0
var auto_spin := 0.0              # rad/s (the Landing's slow turn)
var interactive := true
## Where the table may stand, as a share of the picture (the HUD's rows are left free).
var area := Rect2(0.03, 0.12, 0.94, 0.74)
var spin := 0.0
var tilt := 0.6

var shown_b: Array[String] = []
var shown_h: Array[String] = []
var shown_gone: Array[bool] = []
var spots: Array[Vector3] = []    # foot of each bolt (table not turned)
var table_r := 3.0
var selected := -1

var cam: Camera3D
var pivot: Node3D
var top_mesh: MeshInstance3D
var bench: MeshInstance3D
var nuts: MultiMeshInstance3D     # resting nuts of the table (turn with it)
var loose: MultiMeshInstance3D    # everything that moves + the small bolts' nuts (world space)
var rods: MultiMeshInstance3D
var feet: MultiMeshInstance3D
var teeth: MultiMeshInstance3D
var tray_rods: MultiMeshInstance3D
var tray_feet: MultiMeshInstance3D
var nut_mat: ShaderMaterial
var base_mat: ShaderMaterial      # feet and gear teeth: always plain paint
var rod_mat: ShaderMaterial
var top_mat: ShaderMaterial
var bench_mat: ShaderMaterial

var _lifts: Dictionary = {}       # bolt -> {n, y, goal}: groups raised off their place
var _flights: Array = []
var _finales: Array = []          # finished bolts on their way out: {bolt, t, color}
var _sparks: Array = []           # {p, v, r, t, color}
var _hint: Array = []             # [from, to] or []
var _hint_t := 0.0
var _static_dirty := true
var _rods_dirty := true
var _wake := 4
var _down := false
var _dragged := false
var _press := Vector2.ZERO
var _spin_v := 0.0
var _spin_goal := INF             # a hint turns the table to this angle
var _view := Vector2(720, 1280)
var _n := 0                       # next free loose instance

func _init() -> void:
	nut_mat = _material(NUT_SHADER)
	base_mat = _material(NUT_SHADER)
	rod_mat = _material(ROD_SHADER)
	top_mat = _material(TOP_SHADER)
	bench_mat = _material(BENCH_SHADER)
	if ResourceLoader.exists(MARKS):
		nut_mat.set_shader_parameter("marks", load(MARKS))
	if ResourceLoader.exists(WOOD):
		top_mat.set_shader_parameter("tex", load(WOOD))
	if ResourceLoader.exists(BENCH):
		bench_mat.set_shader_parameter("tex", load(BENCH))
	cam = Camera3D.new()
	cam.fov = 24.0
	cam.near = 1.0
	cam.far = 120.0
	add_child(cam)
	bench = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(34, 34)
	bench.mesh = pm
	bench.material_override = bench_mat
	bench.position.y = TRAY_Y - 0.12
	add_child(bench)
	pivot = Node3D.new()
	add_child(pivot)
	top_mesh = MeshInstance3D.new()
	top_mesh.material_override = top_mat
	pivot.add_child(top_mesh)
	var nut := _nut_mesh()
	var rod := CylinderMesh.new()
	rod.top_radius = ROD_R
	rod.bottom_radius = ROD_R
	rod.height = 1.0
	rod.radial_segments = 14
	rod.rings = 1
	rod.cap_bottom = false
	var foot := CylinderMesh.new()
	foot.top_radius = 0.6
	foot.bottom_radius = 0.66
	foot.height = 0.13
	foot.radial_segments = 24
	foot.rings = 1
	foot.cap_bottom = false
	var tooth := BoxMesh.new()
	tooth.size = Vector3(0.2, 0.2, 0.24)
	nuts = _batch(nut, nut_mat, pivot)
	rods = _batch(rod, rod_mat, pivot)
	feet = _batch(foot, base_mat, pivot)
	teeth = _batch(tooth, base_mat, pivot)
	tray_rods = _batch(rod, rod_mat, self)
	tray_feet = _batch(foot, base_mat, self)
	loose = _batch(nut, nut_mat, self)
	loose.multimesh.instance_count = LOOSE_MAX
	loose.multimesh.visible_instance_count = 0

func _material(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m

func _batch(mesh: Mesh, mat: Material, parent: Node) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 22, 24))
	parent.add_child(mi)
	return mi

## A hexagon nut with a chamfered top (flat sides whose upper edge dips at the corners) and a hole
## through it: the top is a ring, the hole has its own wall. 78 triangles. No underside: never seen.
static func _nut_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := NR * 0.866
	var y0 := 0.008
	var y1 := NH - 0.008
	var yc := y1 - 0.075     # where the chamfer meets a corner
	for i in 6:
		var a0 := deg_to_rad(60.0 * i)
		var a1 := deg_to_rad(60.0 * (i + 1))
		var am := deg_to_rad(60.0 * i + 30.0)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var dm := Vector3(cos(am), 0, sin(am))
		var b0 := d0 * NR + Vector3.UP * y0
		var b1 := d1 * NR + Vector3.UP * y0
		var k0 := d0 * NR + Vector3.UP * yc
		var k1 := d1 * NR + Vector3.UP * yc
		var tm := dm * a + Vector3.UP * y1
		var c0 := d0 * a + Vector3.UP * y1
		var c1 := d1 * a + Vector3.UP * y1
		var ky := (yc - y0) / (y1 - y0)
		for tri in [[b0, b1, k1, Vector2(1, 0), Vector2(0, 0), Vector2(0, ky)], [b0, k1, k0, Vector2(1, 0), Vector2(0, ky), Vector2(1, ky)],
				[k0, k1, tm, Vector2(1, ky), Vector2(0, ky), Vector2(0.5, 1)]]:
			_tri(st, tri[0], tri[1], tri[2], dm, [tri[3], tri[4], tri[5]])
		var none := [Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, -1)]
		_tri(st, k0, tm, c0, (d0 * 0.75 + Vector3.UP * 0.66).normalized(), none)
		_tri(st, k1, c1, tm, (d1 * 0.75 + Vector3.UP * 0.66).normalized(), none)
		# the top is a ring round the hole; the hole's wall faces the middle (UV.x = -2 tells the shader)
		var h0 := d0 * HOLE + Vector3.UP * y1
		var hm := dm * HOLE + Vector3.UP * y1
		var h1 := d1 * HOLE + Vector3.UP * y1
		_tri(st, h0, c0, tm, Vector3.UP, none)
		_tri(st, h0, tm, hm, Vector3.UP, none)
		_tri(st, hm, tm, c1, Vector3.UP, none)
		_tri(st, hm, c1, h1, Vector3.UP, none)
		var down := Vector3.UP * (y0 - y1)
		for wall in [[h0, hm, d0, dm], [hm, h1, dm, d1]]:
			var mid: Vector3 = -(wall[2] + wall[3]).normalized()
			_tri(st, wall[0], wall[1], wall[1] + down, mid, [Vector2(-2, 0), Vector2(-2, 0), Vector2(-2, -1)])
			_tri(st, wall[0], wall[1] + down, wall[0] + down, mid, [Vector2(-2, 0), Vector2(-2, -1), Vector2(-2, -1)])
	return st.commit()

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, uv: Array) -> void:
	var p := [a, b, c]
	var t: Array = uv
	if (b - a).cross(c - a).dot(n) > 0.0:   # Godot's front face is clockwise
		p = [a, c, b]
		t = [uv[0], uv[2], uv[1]]
	for i in 3:
		st.set_normal(n)
		st.set_uv(t[i])
		st.add_vertex(p[i])

# ---------- a level ----------

## Shows the engine's position at once, nothing in the air.
func show_level(e: E, fresh: bool = true) -> void:
	engine = e
	_flights.clear()
	_finales.clear()
	_lifts.clear()
	_sparks.clear()
	_hint = []
	selected = -1
	shown_b.assign(e.bolts)
	shown_h.assign(e.hidden)
	shown_gone.assign(e.gone)
	_spin_goal = INF
	if fresh:
		spin = 0.0
		_spin_v = 0.0
		tilt = 0.6
		_place_bolts()
	_static_dirty = true
	_rods_dirty = true
	refit()

## Rings of bolts, the outer one fullest, so there are gaps to look through.
func _place_bolts() -> void:
	var rings: Array = _rings(engine.plate)
	spots.clear()
	var r := 0.0
	var last := 0.0
	for k in rings.size():
		var n: int = rings[k]
		if n == 1:
			r = 0.0
		else:
			var need := 1.27 / (2.0 * sin(PI / n))
			r = maxf(need, last + 1.3 if k > 0 else 0.0)
		for i in n:
			var a := TAU * (i + 0.5 * (k % 2)) / n + PI / 2.0
			spots.append(Vector3(cos(a) * r, 0, sin(a) * r))
		last = r
	table_r = maxf(last + 0.95, 1.9)
	for s in [-1.0, 1.0]:
		spots.append(Vector3(s * maxf(0.95, table_r * 0.42), TRAY_Y, table_r + 0.95))
	var cm := CylinderMesh.new()
	cm.top_radius = table_r
	cm.bottom_radius = table_r
	cm.height = 0.26
	cm.radial_segments = 72
	cm.rings = 1
	top_mesh.mesh = cm
	top_mesh.position.y = -0.13
	top_mat.set_shader_parameter("radius", table_r)
	bench_mat.set_shader_parameter("radius", table_r)
	var count := int(table_r * TAU / 0.42)
	var tm := teeth.multimesh
	tm.instance_count = count
	for i in count:
		var a := TAU * i / count
		var b := Basis(Vector3.UP, -a)
		tm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * (table_r + 0.06), -0.17, sin(a) * (table_r + 0.06))))

static func _rings(n: int) -> Array:
	if n <= 3:
		return [n]
	if n <= 8:
		return [n]
	if n <= 11:
		return [2, n - 2] if n < 10 else [3, n - 3]
	if n <= 17:
		return [4, n - 4] if n < 15 else [5, n - 5]
	if n <= 21:
		return [1, 6, n - 7]
	return [2, 8, n - 10]

func height() -> float:
	return engine.cap * G * NH + TIP

func top_of(i: int) -> float:
	return height() if i < engine.plate else G * NH + TIP

func world_spot(i: int) -> Vector3:
	var p := spots[i]
	return p.rotated(Vector3.UP, spin) if i < engine.plate else p

func set_skin(s: String) -> void:
	skin = s
	for m in [nut_mat, base_mat, rod_mat, top_mat, bench_mat]:
		m.set_shader_parameter("neon", 1.0 if s == "voodoo" else 0.0)
	_static_dirty = true
	_rods_dirty = true
	wake()

func set_finish(f: int) -> void:
	finish = f
	nut_mat.set_shader_parameter("finish", f)
	wake()

func set_marks(on: bool) -> void:
	show_marks = on
	_static_dirty = true
	wake()

func wake() -> void:
	_wake = 4

func busy() -> bool:
	return not _flights.is_empty() or not _finales.is_empty()

# ---------- camera ----------

func set_view_size(s: Vector2) -> void:
	_view = Vector2(maxf(s.x, 8.0), maxf(s.y, 8.0))
	refit()

## Moves the camera so the table, full bolts included, fills `area` whichever way the window is shaped.
func refit() -> void:
	if engine == null or spots.is_empty():
		return
	wake()
	var pts: Array[Vector3] = []
	var h := height() + 0.25
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector3(cos(a) * (table_r + 0.15), -0.3, sin(a) * (table_r + 0.15)))
		pts.append(Vector3(cos(a) * (table_r - 0.4), h, sin(a) * (table_r - 0.4)))
	for i in [engine.plate, engine.plate + 1]:
		pts.append(spots[i] + Vector3(-0.66, -0.12, 0.6))
		pts.append(spots[i] + Vector3(0.66, -0.12, 0.6))
	var b := Basis(Vector3.RIGHT, -tilt)
	var f := 0.5 * _view.y / tan(deg_to_rad(cam.fov * 0.5))
	var want := Rect2(area.position * _view, area.size * _view)
	var dist := 30.0
	var at := Vector3(0, h * 0.45, 0)
	for step in 14:
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		for p in pts:
			var v: Vector3 = b.inverse() * (p - at)
			var q := Vector2(v.x, -v.y) * f / maxf(dist - v.z, 1.0) + _view * 0.5
			lo = lo.min(q)
			hi = hi.max(q)
		var grow := maxf((hi.x - lo.x) / want.size.x, (hi.y - lo.y) / want.size.y)
		var off := (lo + hi) * 0.5 - want.get_center()
		at += b * Vector3(off.x, -off.y, 0) * dist / f
		dist = clampf(dist * lerpf(1.0, grow, 0.9), 6.0, 110.0)
	cam.transform = Transform3D(b, at + b * Vector3(0, 0, dist))

# ---------- input ----------

## Mouse events only (a phone sends every touch as a mouse event too).
func handle_input(ev: InputEvent) -> void:
	if not interactive or engine == null:
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = true
				_dragged = false
				_press = ev.position
				_spin_v = 0.0
				_spin_goal = INF
			elif _down:
				_down = false
				if not _dragged:
					var i := pick(ev.position)
					if i >= 0:
						tapped.emit(i)
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			turn(0.14 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -0.14)
	elif ev is InputEventMouseMotion and _down:
		if not _dragged and ev.position.distance_to(_press) < 16.0:
			return
		_dragged = true
		var k := 3.4 / maxf(320.0, minf(_view.x, _view.y))
		turn(ev.relative.x * k)
		_spin_v = clampf(ev.relative.x * k * 40.0, -7.0, 7.0)
		if absf(ev.relative.y) > 0.0:
			tilt = clampf(tilt + ev.relative.y * 0.0022, 0.3, 1.0)
			refit()

func turn(a: float) -> void:
	spin = wrapf(spin + a, -PI, PI)
	wake()

## The bolt under a point of the picture: the first one the line of sight meets, nuts before bare rod;
## a near miss counts for the closest bolt.
func pick(at: Vector2) -> int:
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	for wide in [0.0, 0.22]:
		var best := -1
		var best_t := 1e9
		for i in spots.size():
			if shown_gone[i] or engine.gone[i]:
				continue
			var p := world_spot(i)
			var full := shown_b[i].length() * G * NH
			var t := minf(_ray(o, d, p, 0.6 + wide, full + 0.1), _ray(o, d, p, 0.32 + wide, top_of(i) + wide))
			if t < best_t:
				best_t = t
				best = i
		if best >= 0:
			return best
	return -1

static func _ray(o: Vector3, d: Vector3, p: Vector3, r: float, h: float) -> float:
	var ox := o.x - p.x
	var oz := o.z - p.z
	var a := d.x * d.x + d.z * d.z
	var b := ox * d.x + oz * d.z
	var disc := b * b - a * (ox * ox + oz * oz - r * r)
	if a < 1e-9 or disc < 0.0:
		return 1e9
	var q := sqrt(disc)
	var t0 := (-b - q) / a
	var t1 := (-b + q) / a
	var y := o.y + d.y * t0 - p.y
	if y >= -0.15 and y <= h:
		return t0
	var tt := (p.y + h - o.y) / d.y if absf(d.y) > 1e-6 else -1.0   # in through the top
	return tt if tt >= t0 and tt <= t1 else 1e9

# ---------- moves ----------

func select(i: int) -> void:
	deselect()
	_hint = []
	selected = i
	if i < 0:
		return
	_land_into(i)
	_lifts[i] = {"n": engine.top_run(i), "y": 0.0, "goal": 0.42}
	_static_dirty = true
	_rods_dirty = true
	wake()

func deselect() -> void:
	if selected >= 0 and _lifts.has(selected):
		_lifts[selected].goal = 0.0
	if selected >= 0:
		_rods_dirty = true
	selected = -1
	wake()

func show_hint(a: int, b: int) -> void:
	deselect()
	_hint = [a, b]
	_hint_t = 0.0
	var way := Vector2.ZERO          # bring both bolts to the front, the one to tap first if they face each other
	for i in [a, a, b]:
		if i < engine.plate:
			way += Vector2(spots[i].x, spots[i].z).normalized()
	_spin_goal = -atan2(way.x, way.y) if way.length() > 0.1 else INF
	_spin_v = 0.0
	_rods_dirty = true
	wake()

func clear_hint() -> void:
	if not _hint.is_empty():
		_hint = []
		_rods_dirty = true
		wake()

## Plays a move the engine has already made (r = its answer).
func play_move(a: int, b: int, r: Dictionary) -> void:
	clear_hint()
	_land_into(a)
	var n: int = r.n
	var had := shown_b[a].length()
	var c := shown_b[a].right(1)
	var y0 := 0.0
	if _lifts.has(a):
		y0 = _lifts[a].y
		_lifts.erase(a)
	selected = -1
	var base := shown_b[b].length()
	for f in _flights:
		if f.to == b:
			base += f.n
	if _lifts.has(b):
		_lifts.erase(b)
	shown_b[a] = engine.bolts[a]
	shown_h[a] = engine.hidden[a]
	var run: int = engine.top_run(a)
	if r.revealed > 0:
		_lifts[a] = {"n": r.revealed, "y": 0.34, "goal": 0.0}
	elif run > 0 and y0 > 0.0 and shown_b[a].right(1) == c:
		_lifts[a] = {"n": run, "y": y0, "goal": 0.0}
	_flights.append({"from": a, "to": b, "n": n, "c": c, "had": had, "base": base, "y0": y0, "t": 0.0,
		"done": r.done, "gap": minf(0.034, 0.42 / (n * G))})
	_static_dirty = true
	_rods_dirty = true
	wake()

## Undo: the position as it was, the returned nuts hop back onto their bolt.
func play_undo() -> void:
	var was := shown_b.duplicate()
	show_level(engine, false)
	for i in shown_b.size():
		if shown_b[i].length() > was[i].length() and not shown_gone[i]:
			_lifts[i] = {"n": engine.top_run(i), "y": 0.5, "goal": 0.0}
	wake()

## Nuts still on their way to bolt i arrive now (the player is already using it).
func _land_into(i: int) -> void:
	for k in range(_flights.size() - 1, -1, -1):
		if _flights[k].to == i:
			var f: Dictionary = _flights[k]
			_flights.remove_at(k)
			_land(f)

func _land(f: Dictionary) -> void:
	shown_b[f.to] += str(f.c).repeat(f.n)
	shown_h[f.to] += "0".repeat(f.n)
	if f.done:
		_finales.append({"bolt": f.to, "t": 0.0, "color": f.c})
	_static_dirty = true
	_rods_dirty = true
	landed.emit(f.done)

# ---------- every frame ----------

func _process(dt: float) -> void:
	if engine == null:
		return
	dt = minf(dt, 0.05)
	if auto_spin != 0.0:
		turn(auto_spin * dt)
	elif _spin_goal != INF:
		var left := wrapf(_spin_goal - spin, -PI, PI)
		turn(left * minf(1.0, dt * 6.0))
		if absf(left) < 0.01:
			_spin_goal = INF
	elif not _down and absf(_spin_v) > 0.02:
		turn(_spin_v * dt)
		_spin_v *= exp(-3.2 * dt)
	var alive := not _flights.is_empty() or not _finales.is_empty() or not _lifts.is_empty() or not _sparks.is_empty() or not _hint.is_empty()
	if alive:
		_wake = maxi(_wake, 3)
	if vp:
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if _wake > 0 else SubViewport.UPDATE_DISABLED
	if _wake <= 0:
		return
	_wake -= 1
	_advance(dt)
	pivot.rotation.y = spin
	if _static_dirty:
		_draw_static()
	if _rods_dirty or not _finales.is_empty() or not _hint.is_empty():
		_draw_rods()
	_draw_loose()

func _advance(dt: float) -> void:
	_hint_t += dt
	for i in _lifts.keys():
		var l: Dictionary = _lifts[i]
		l.y = move_toward(l.y, l.goal, dt * (4.2 if l.goal > 0.0 else 2.6))
		if l.goal == 0.0 and l.y <= 0.0:
			_lifts.erase(i)
			_static_dirty = true
	for k in range(_flights.size() - 1, -1, -1):
		var f: Dictionary = _flights[k]
		f.t += dt
		if f.t >= _flight_time(f):
			_flights.remove_at(k)
			_land(f)
	for k in range(_finales.size() - 1, -1, -1):
		var fin: Dictionary = _finales[k]
		var was: float = fin.t
		fin.t += dt
		if was < 0.34 and fin.t >= 0.34:
			_burst(fin)
		if fin.t >= 1.15:
			shown_b[fin.bolt] = ""
			shown_h[fin.bolt] = ""
			shown_gone[fin.bolt] = true
			_finales.remove_at(k)
			_static_dirty = true
			_rods_dirty = true
	for k in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[k]
		s.t += dt
		s.v.y -= 13.0 * dt
		s.p += s.v * dt
		if s.t > 0.95:
			_sparks.remove_at(k)

func _burst(fin: Dictionary) -> void:
	var foot := world_spot(fin.bolt)
	var h: float = engine.cap * G * NH
	for i in 34:
		var a := randf() * TAU
		_sparks.append({"p": foot + Vector3(cos(a) * 0.5, randf() * h, sin(a) * 0.5),
			"v": Vector3(cos(a) * randf_range(1.0, 3.6), randf_range(1.5, 5.5), sin(a) * randf_range(1.0, 3.6)),
			"r": randf() * 6.0, "t": randf() * 0.25, "color": fin.color})

# A nut's trip: up its rod, across, down the other rod. Nut k = 0 is the top one and goes first.
func _legs(f: Dictionary, k: int) -> Array:
	var ya: float = (f.had * G - 1 - k) * NH + f.y0
	var yb: float = (f.base * G + k) * NH
	var ta := top_of(f.from) + 0.12
	var tb := top_of(f.to) + 0.12
	return [ya, ta, tb, yb, clampf(0.05 + (ta - ya) * 0.05, 0.07, 0.24), 0.17, clampf(0.08 + (tb - yb) * 0.05, 0.1, 0.34)]

func _flight_time(f: Dictionary) -> float:
	var last := 0.0
	for k in [0, f.n * G - 1]:
		var l := _legs(f, k)
		last = maxf(last, k * f.gap + l[4] + l[5] + l[6])
	return last

func _color(c: String, is_hidden: bool) -> Color:
	if is_hidden:
		return HIDDEN_NEON if skin == "voodoo" else HIDDEN
	return COLORS[c.unicode_at(0) - 97]

## Custom data of nut j (0..4) of a group: hidden nuts all carry "?", a group's middle nut its colour's mark.
func _custom(c: String, is_hidden: bool, j: int, faded: float = 0.0, glow: float = 0.0) -> Color:
	if is_hidden:
		return Color((MARK_SKULL if skin == "voodoo" else MARK_Q) + 1, 1.0, faded, glow)
	if not show_marks or j != G / 2:
		return Color(0, 0, faded, glow)
	var i := c.unicode_at(0) - 97
	return Color(i + 1, 0.0 if COLORS[i].get_luminance() > 0.42 and skin != "voodoo" else 1.0, faded, glow)

func _in_finale(i: int) -> bool:
	for f in _finales:
		if f.bolt == i:
			return true
	return false

func _draw_static() -> void:
	_static_dirty = false
	var mm := nuts.multimesh
	var need := engine.plate * engine.cap * G
	if mm.instance_count != need:
		mm.instance_count = need
	var n := 0
	for i in engine.plate:
		if shown_gone[i] or _in_finale(i):
			continue
		var up: int = _lifts[i].n if _lifts.has(i) else 0
		var s := shown_b[i]
		for g in maxi(0, s.length() - up):
			var hid := shown_h[i][g] == "1"
			var col := _color(s[g], hid)
			for j in G:
				mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, spots[i] + Vector3(0, (g * G + j) * NH, 0)))
				mm.set_instance_color(n, col)
				mm.set_instance_custom_data(n, _custom(s[g], hid, j))
				n += 1
	mm.visible_instance_count = n

func _draw_rods() -> void:
	_rods_dirty = false
	for part in [[rods, feet, 0, engine.plate], [tray_rods, tray_feet, engine.plate, engine.plate + E.TRAYS]]:
		var rm: MultiMesh = part[0].multimesh
		var fm: MultiMesh = part[1].multimesh
		var count: int = part[3] - part[2]
		if rm.instance_count != count:
			rm.instance_count = count
			fm.instance_count = count
		for k in count:
			var i: int = part[2] + k
			var faded := 1.0 if shown_gone[i] else 0.0
			for f in _finales:
				if f.bolt == i:
					faded = clampf((f.t - 0.55) / 0.55, 0.0, 1.0)
			var lit := 0.0
			var foot := Color("1c222c") if skin != "voodoo" else Color("3b2a66")
			if selected >= 0 and i != selected and engine.can_move(selected, i) > 0:
				foot = Color("2bd46a")   # nuts in hand may go here
				lit = 0.12
			elif not _hint.is_empty() and i == _hint[1]:
				var pulse := 0.5 + 0.5 * sin(_hint_t * 7.0)
				foot = Color("2bd46a").lerp(Color.WHITE, pulse * 0.5)
				lit = 0.15 + 0.35 * pulse
			var h := top_of(i)
			rm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3(1, h, 1)), spots[i] + Vector3(0, h * 0.5, 0)))
			rm.set_instance_color(k, Color.WHITE)
			rm.set_instance_custom_data(k, Color(0, 0, faded, lit))
			fm.set_instance_transform(k, Transform3D(Basis.IDENTITY, spots[i] + Vector3(0, -0.06, 0)))
			fm.set_instance_color(k, foot)
			fm.set_instance_custom_data(k, Color(0, 0, faded, 0))
	var tm := teeth.multimesh
	for i in tm.instance_count:
		tm.set_instance_color(i, Color("8c96a8") if skin != "voodoo" else Color("5a2fa8"))
		tm.set_instance_custom_data(i, Color(0, 0, 0, 0))

func _put(p: Vector3, turned: float, col: Color, cust: Color, k: float = 1.0) -> void:
	if _n >= LOOSE_MAX:
		return
	var mm := loose.multimesh
	mm.set_instance_transform(_n, Transform3D(Basis(Vector3.UP, turned).scaled(Vector3(k, k, k)), p))
	mm.set_instance_color(_n, col)
	mm.set_instance_custom_data(_n, cust)
	_n += 1

func _draw_loose() -> void:
	_n = 0
	for i in range(engine.plate, shown_b.size()):     # the small bolts
		if shown_b[i] != "" and not _lifts.has(i):
			for j in G:
				_put(spots[i] + Vector3(0, j * NH, 0), 0.0, _color(shown_b[i], false), _custom(shown_b[i], false, j))
	for i in _lifts:                                   # raised or settling groups
		var l: Dictionary = _lifts[i]
		var s := shown_b[i]
		var foot := world_spot(i)
		var from := maxi(0, s.length() - int(l.n))
		var base_turn := spin if i < engine.plate else 0.0
		for g in range(from, s.length()):
			for j in G:
				_put(foot + Vector3(0, (g * G + j) * NH + l.y, 0), base_turn + l.y * TAU / 0.9, _color(s[g], false),
					_custom(s[g], false, j, 0.0, l.y * 0.35))
	if not _hint.is_empty() and not _lifts.has(_hint[0]):   # the hint's nuts bob on their bolt
		var i: int = _hint[0]
		var pulse := 0.5 - 0.5 * cos(_hint_t * 7.0)
		var s := shown_b[i]
		var run: int = engine.top_run(i)
		for j in run * G:
			var g := s.length() - 1 - j / G
			if g >= 0:
				_put(world_spot(i) + Vector3(0, (s.length() * G - 1 - j) * NH + 0.012, 0), spin if i < engine.plate else 0.0,
					_color(s[g], false).lerp(Color.WHITE, 0.25 + 0.3 * pulse), _custom(s[g], false, G - 1 - j % G, 0.0, 0.25 * pulse), 1.03)
	for f in _flights:
		var a := world_spot(f.from)
		var b := world_spot(f.to)
		var ra := spin if f.from < engine.plate else 0.0
		var rb := spin if f.to < engine.plate else 0.0
		var col := _color(f.c, false)
		for k in f.n * G:
			var l := _legs(f, k)
			var t: float = f.t - k * f.gap
			var p: Vector3
			var turned: float
			if t <= l[4]:
				var u := clampf(t / l[4], 0.0, 1.0)
				var y := lerpf(l[0], l[1], u * u * (2.0 - u))
				p = a + Vector3(0, y, 0)
				turned = ra + (y - l[0] + f.y0) * TAU / 0.9
			elif t <= l[4] + l[5]:
				var u: float = (t - l[4]) / l[5]
				p = (a + Vector3(0, l[1], 0)).lerp(b + Vector3(0, l[2], 0), u * u * (3.0 - 2.0 * u)) + Vector3(0, sin(u * PI) * 0.55, 0)
				turned = u * PI
			else:
				var u := clampf((t - l[4] - l[5]) / l[6], 0.0, 1.0)
				var y := lerpf(l[2], l[3], 1.0 - (1.0 - u) * (1.0 - u) * (1.0 + u * 0.5))
				p = b + Vector3(0, y, 0)
				turned = rb + (y - l[3]) * TAU / 0.9
			_put(p, turned, col, _custom(f.c, false, G - 1 - k % G if t < l[4] else k % G))
	for fin in _finales:                                # a finished bolt: a wave of light, then it spins away
		var foot := world_spot(fin.bolt)
		var total := engine.cap * G
		var col := _color(fin.color, false)
		for k in total:
			var wave := clampf(1.0 - absf(fin.t * 3.2 * total - k) / 7.0, 0.0, 1.0)
			var u := clampf((fin.t - 0.3 - 0.25 * (1.0 - float(k) / total)) / 0.5, 0.0, 1.0)
			if u >= 1.0:
				continue
			_put(foot + Vector3(0, k * NH + u * u * 2.4, 0), spin + u * u * 9.0, col, _custom(fin.color, false, k % G, u, wave * 0.9 + u * 0.35), 1.0 + 0.05 * wave)
	for s in _sparks:
		if s.t >= 0.0:
			_put(s.p, s.r + s.t * 14.0, _color(s.color, false), Color(0, 0, 0, 0.3), 0.3 * (1.0 - s.t / 0.95))
	loose.multimesh.visible_instance_count = _n

# ---------- sounds want to know how long a move takes ----------

func last_flight_time() -> float:
	return _flight_time(_flights[-1]) if not _flights.is_empty() else 0.0

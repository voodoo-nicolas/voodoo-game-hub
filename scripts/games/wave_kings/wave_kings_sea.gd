extends RefCounted

## Wave Kings: the water one sees. The engine says how high it stands (Tracks.wave); the shaders here say the same.
##  - maps: one picture over the whole course, a dot every few metres: how high the water lies, how high the swell runs,
##    how deep it is (for the colour and the foam at the shore), how white it is; a second one says where a river flows.
##  - the sheet: one fan of triangles per camera, fine at the lens and coarse at the horizon, moved along with it. The
##    corners are lifted by the waves in the vertex shader, so the sea costs the same on a pond and on an ocean.
##  - wakes: a strip of foam behind every boat, laid on the same waves. The strip knows its points from a handful of numbers.
##  - things that float (buoys, the boom, cans, floes) use float_material(): they ride the same waves in the shader.

const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const Fx = preload("res://scripts/games/wave_kings/wave_kings_fx.gd")
const WAKE_N := 26                 # points in a wake
const WAKE_EVERY := 0.1            # seconds between them

## How high the water stands at a place: shared by everything that lies or floats on it.
const WAVE_CODE := """
uniform sampler2D map_a : filter_linear, repeat_disable;       // level, swell, depth, white
uniform vec4 rect;                                              // where the map lies: x0, z0, 1 / width, 1 / height
uniform float sea_t = 0.0;
vec2 on_map(vec2 p) { return (p - rect.xy) * rect.zw; }
// height over the level (x) and its slope along x and z (y, z); far = how far away: small waves end there
vec3 waves(vec2 p, float amp, float far) {
	float chop = amp / (1.0 + 2.2 * amp);
	vec3 o = vec3(0.0);
#WAVES#
	return o;
}
"""

const SHEET := """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, diffuse_lambert;
""" + WAVE_CODE + """
uniform sampler2D map_b : filter_linear, repeat_disable;       // where the river flows, m/s (x, z)
uniform sampler2D ripple : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep : source_color;
uniform vec3 mid : source_color;
uniform vec3 shallow : source_color;
uniform vec3 bed : source_color;
uniform vec3 sky_col : source_color;
uniform vec3 hz_col : source_color;
uniform vec3 foam_col : source_color = vec3(0.93, 0.97, 1.0);
uniform float clear_to = 5.0;      // metres down one can see
uniform float rough_ = 1.0;        // how strongly the ripples show
uniform float river = 0.0;
uniform float glow = 0.0;          // night: lights lie in the water
uniform float city = 0.0;          // the harbour at night: windows and neon signs draw long streaks on it
varying vec3 at;
varying vec3 nrm;
varying float crest;
varying float swell;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 m = textureLod(map_a, on_map(p.xz), 0.0);
	float far = length(VERTEX.xz);
	vec3 w = waves(p.xz, m.g, far);
	p.y = m.r + w.x;
	crest = w.x / (0.25 + m.g);
	swell = m.g;
	at = p;
	nrm = normalize(vec3(-w.y, 1.0, -w.z));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = nrm;
}
vec3 look(vec2 q) { return texture(ripple, q).rgb; }
void fragment() {
	vec4 m = texture(map_a, on_map(at.xz));
	float depth = mix(m.b, max(m.b, 2.5), smoothstep(0.55, 0.9, m.a));      // no sandy bed shows through white water
	float dist = length(VERTEX);
	vec2 p = at.xz;
	vec3 r1;
	vec3 lace;
	if (river > 0.5) {              // the ripples travel with the current: two copies take turns, so they never stretch out
		vec2 f = texture(map_b, on_map(p)).rg;
		float a = fract(TIME * 0.4);
		float b = fract(TIME * 0.4 + 0.5);
		vec3 s1 = look((p - f * a * 2.5) * 0.11);
		vec3 s2 = look((p - f * b * 2.5) * 0.11 + 0.37);
		r1 = mix(s1, s2, abs(a * 2.0 - 1.0));
		lace = r1;
	} else {
		r1 = look(p * 0.085 + vec2(TIME * 0.021, TIME * 0.013));
		lace = look(p * 0.17 + vec2(TIME * 0.012, -TIME * 0.008));
	}
	vec3 r2 = look(p.yx * 0.31 - vec2(TIME * 0.05, TIME * 0.03));
	vec2 lean = (r1.rg - 0.5) * 0.62 + (r2.rg - 0.5) * 0.42;
	lean *= rough_ * (0.55 + 0.9 * min(swell, 0.6) + 0.5 * m.a) / (1.0 + dist * 0.03);
	vec3 n = normalize(nrm + vec3(lean.x, 0.0, lean.y));
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float facing = clamp(dot(n, view), 0.0, 1.0);
	float fres = 0.03 + 0.97 * pow(1.0 - facing, 5.0);
	fres = min(fres, 0.72);
	// what lies below: the bed in the shallows, then green, then the dark
	float see = clamp(depth + (r1.r - 0.5) * 0.5, 0.0, 30.0);
	vec3 col = mix(shallow, mid, smoothstep(0.5, clear_to * 0.55, see));
	col = mix(col, deep, smoothstep(clear_to * 0.4, clear_to * 1.6, see));
	col = mix(bed, col, smoothstep(0.05, 1.0, see));
	// light comes through the top of a wave
	col = mix(col, shallow, clamp((crest - 0.35) * 0.5, 0.0, 0.45) * smoothstep(0.1, 0.5, swell));
	vec3 ref = reflect(-view, n);
	vec3 sky = mix(hz_col, sky_col, smoothstep(0.02, 0.5, ref.y));
	col = mix(col, sky, fres);
	// foam: rapids, the shore, the tops of big waves
	float shore = 1.0 - smoothstep(0.0, 0.55 + 0.25 * sin(TIME * 1.1 + p.x * 0.21 + p.y * 0.17), depth);
	float patch_ = smoothstep(0.25, 0.75, look(p * 0.021 + 0.13).b * 0.6 + look(p.yx * 0.047).b * 0.4);      // white water lies in patches, dark tongues between them
	float white = min(m.a * 0.62, 0.55) * mix(0.42, 1.15, patch_) + shore * 0.62;
	white += smoothstep(0.75, 1.35, crest) * smoothstep(0.28, 0.75, swell) * 0.8;
	float net = lace.b * 0.65 + r2.b * 0.35;
	float foam = smoothstep(1.0 - white, 1.25 - white * 0.75, net + 0.18) * step(0.02, white);
	foam *= 1.0 - 0.35 * smoothstep(60.0, 260.0, dist);
	ALBEDO = mix(col, foam_col, clamp(foam, 0.0, 0.94));
	EMISSION = sky * glow * fres * 0.6;
	if (city > 0.0) {
		vec2 far_ = p - CAMERA_POSITION_WORLD.xz;
		float turn = (atan(far_.y, far_.x) / 6.2831853 + 0.5) * 84.0 + (lean.x + lean.y) * 3.2;
		float lamp = floor(turn);
		vec4 dice = fract(sin(vec4(lamp, lamp + 17.0, lamp + 41.0, lamp + 73.0)) * 43758.5453);
		float streak = smoothstep(0.0, 0.5, fract(turn)) * smoothstep(1.0, 0.5, fract(turn)) * step(0.36, dice.x);
		vec3 hue = dice.y < 0.55 ? vec3(1.0, 0.72, 0.34) : (dice.y < 0.72 ? vec3(0.1, 0.85, 1.0) : (dice.y < 0.88 ? vec3(1.0, 0.2, 0.8) : vec3(0.6, 0.75, 1.0)));
		float reach_ = smoothstep(4.0, 16.0 + 26.0 * dice.z, length(far_)) * (1.0 - 0.5 * smoothstep(120.0, 320.0, length(far_)));
		float broken = smoothstep(0.26, 0.56, r1.b * 0.55 + r2.b * 0.45);      // the ripples cut them into flakes
		EMISSION += hue * streak * reach_ * broken * city * (1.0 - foam);
	}
	ROUGHNESS = mix(0.16 + 0.30 * smoothstep(8.0, 120.0, dist), 0.8, foam);
	SPECULAR = 0.5 * (1.0 - foam) * (1.0 - 0.6 * smoothstep(20.0, 160.0, dist));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
"""

const WAKE := """
shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never;
""" + WAVE_CODE + """
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform vec4 pts[26];              // x, z, how hard it ran there (0 = nothing), when
uniform float now = 0.0;
uniform vec3 tint : source_color = vec3(0.95, 0.98, 1.0);
varying float force;
varying float age;
varying vec2 at;
void vertex() {
	int i = int(UV.y + 0.5);
	vec4 a = pts[i];
	vec4 b = pts[max(i - 1, 0)];
	vec4 c = pts[min(i + 1, 25)];
	vec2 d = b.xy - c.xy;
	d = length(d) > 0.01 ? normalize(d) : vec2(1.0, 0.0);
	age = max(now - a.w, 0.0);
	float wide = 0.7 + min(age * 2.6, 5.2);
	vec2 p = a.xy + vec2(-d.y, d.x) * UV.x * wide;
	vec4 m = textureLod(map_a, on_map(p), 0.0);
	vec3 w = waves(p, m.g, 0.0);
	force = a.z * step(-0.4, m.b);
	at = p;
	vec3 q = vec3(p.x, m.r + w.x + 0.05, p.y);
	vec3 eye = CAMERA_POSITION_WORLD - q;
	q += normalize(eye) * min(0.05 + length(eye) * 0.012, 1.2);       // a little towards the lens: never under the sheet
	VERTEX = (inverse(MODEL_MATRIX) * vec4(q, 1.0)).xyz;
}
void fragment() {
	float x = abs(UV.x);
	vec3 l = texture(ripple, at * 0.42).rgb;
	vec3 l2 = texture(ripple, at * 0.09 + 0.4).rgb;
	float net = l.b * 0.6 + l2.b * 0.4;
	float old = clamp(age / 2.5, 0.0, 1.0);
	float ridge = smoothstep(0.52, 0.8, x) * (1.0 - smoothstep(0.86, 1.0, x));      // the two waves running out to the sides
	float boil = (1.0 - smoothstep(0.10, 0.62, x)) * (1.0 - old * 0.75);            // the churned middle
	float white = max(ridge * 0.85, boil) * (1.0 - old) * force;
	float foam = smoothstep(0.92 - white, 1.2 - white * 0.6, net + 0.12);
	ALBEDO = tint;
	ALPHA = clamp(foam * (0.30 + white * 0.75), 0.0, 0.85);
}
"""

const FLOATING := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
""" + WAVE_CODE + """
uniform float ride = 1.0;          // how closely it follows (a floe is heavy: less)
uniform float gloss = 0.35;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 m = textureLod(map_a, on_map(o.xz), 0.0);
	vec3 w = waves(o.xz, m.g, 0.0) * ride;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - o;
	// it leans with the slope of the wave
	v.y += v.x * w.y + v.z * w.z;
	v.x -= v.y * w.y * 0.8;
	v.z -= v.y * w.z * 0.8;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o + v + vec3(0.0, w.x, 0.0), 1.0)).xyz;
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	EMISSION = ALBEDO * COLOR.a * 0.0;
	ROUGHNESS = 1.0 - gloss;
	SPECULAR = gloss;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""

## A long tube laid along the edge of the course: every corner floats by itself.
const BOOM := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
""" + WAVE_CODE + """
void vertex() {
	vec4 m = textureLod(map_a, on_map(UV2), 0.0);
	VERTEX.y += waves(UV2, m.g, 0.0).x;
}
void fragment() {
	float band = step(0.5, fract(UV.x / 7.0));
	ALBEDO = mix(vec3(0.72, 0.03, 0.02), vec3(0.86, 0.86, 0.83), band) * COLOR.rgb;
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""

const CASCADE := """
shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.9, 0.96, 1.0);
uniform vec3 under : source_color = vec3(0.3, 0.6, 0.62);
void fragment() {
	float a = texture(ripple, vec2(UV.x * 0.32, UV.y * 0.05 - TIME * 0.62)).b;
	float b = texture(ripple, vec2(UV.x * 0.13 + 0.3, UV.y * 0.03 - TIME * 0.41)).b;
	float ropes = smoothstep(0.18, 0.75, a * 0.6 + b * 0.5 + 0.25 * COLOR.r);
	ALBEDO = mix(under, tint, ropes);
	ALPHA = clamp(0.55 + 0.6 * ropes, 0.0, 1.0) * COLOR.a;
}
"""

var w                              # the world
var tr: Dictionary
var mat: ShaderMaterial
var all: Array = []                # every material that needs the clock
var fans: Array = []               # [mesh, camera]
var wakes: Array = []              # one per boat: {"mat", "pts", "next"}
var map_a: ImageTexture
var map_b: ImageTexture
var rect := Vector4()
var _float := {}

## The four waves written out as shader code from Tracks.WAVES: the numbers live in one place.
static func wave_code(code: String) -> String:
	var t := ""
	for k in 4:
		var q := Tracks.WAVE_K[k]
		var ends: float = [2000.0, 700.0, 190.0, 95.0][k]
		var a := "%s%s" % [String.num(q.w, 5), " * amp" if k < 2 else " * chop"]
		t += "\t{ float g = %s * (1.0 - smoothstep(%.1f, %.1f, far)); float h = dot(p, vec2(%s, %s)) - sea_t * %s + %s; float c = cos(h) * g; o += vec3(sin(h) * g, c * %s, c * %s); }\n" % [
			a, ends * 0.4, ends, String.num(q.x, 6), String.num(q.y, 6), String.num(q.z, 6), String.num(float(Tracks.WAVES[k][3]), 4), String.num(q.x, 6), String.num(q.y, 6)]
	return code.replace("#WAVES#", t)

func build(world) -> void:
	w = world
	tr = w.track
	all.clear()
	fans.clear()
	wakes.clear()
	_float.clear()
	_maps()
	var p: Dictionary = w.pal
	mat = _with(SHEET)
	mat.set_shader_parameter("map_b", map_b)
	mat.set_shader_parameter("ripple", Fx.art("water"))
	for key in ["deep", "mid", "shallow", "bed"]:
		mat.set_shader_parameter(key, p[key])
	mat.set_shader_parameter("sky_col", (p.sky as Color).lerp(p.hz, 0.22))
	mat.set_shader_parameter("hz_col", p.hz)
	mat.set_shader_parameter("clear_to", float(p.clear))
	mat.set_shader_parameter("river", 1.0 if tr.way else 0.0)
	mat.set_shader_parameter("glow", 0.5 if w.is_night() else 0.0)
	mat.set_shader_parameter("city", 1.5 if w.is_night() and w.track.theme == "neon" else 0.0)
	if w.is_night():
		mat.set_shader_parameter("foam_col", Color(0.55, 0.62, 0.78))
	_cascades()

func _with(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Fx._shader(wave_code(code))
	m.set_shader_parameter("map_a", map_a)
	m.set_shader_parameter("rect", rect)
	all.append(m)
	return Fx.Warm.watch(m)

## For buoys, cans, floes: give them a mesh with vertex colours, its middle where it floats, and never `top_level` tricks.
func float_material(ride: float = 1.0, gloss: float = 0.35) -> ShaderMaterial:
	var key := "%.2f|%.2f" % [ride, gloss]
	if not _float.has(key):
		var m := _with(FLOATING)
		m.set_shader_parameter("ride", ride)
		m.set_shader_parameter("gloss", gloss)
		_float[key] = m
	return _float[key]

func boom_material() -> ShaderMaterial:
	return _with(BOOM)

func _maps() -> void:
	var l = w.land
	var nx: int = l.nx
	var nz: int = l.nz
	var a := PackedFloat32Array()
	a.resize(nx * nz * 4)
	var b := PackedFloat32Array()
	b.resize(nx * nz * 4)
	for j in nx * nz:
		a[j * 4] = l.lv[j]
		a[j * 4 + 1] = l.sw[j]
		a[j * 4 + 2] = clampf(l.lv[j] - l.hs[j], -4.0, 30.0)
		a[j * 4 + 3] = l.wh[j]
		b[j * 4] = l.fl[j].x
		b[j * 4 + 1] = l.fl[j].y
	var ia := Image.create_from_data(nx, nz, false, Image.FORMAT_RGBAF, a.to_byte_array())
	ia.convert(Image.FORMAT_RGBAH)          # every phone can read this one smoothly, not every one the full floats
	map_a = ImageTexture.create_from_image(ia)
	var ib := Image.create_from_data(nx, nz, false, Image.FORMAT_RGBAF, b.to_byte_array())
	ib.convert(Image.FORMAT_RGBAH)
	map_b = ImageTexture.create_from_image(ib)
	var c: float = l.cell
	rect = Vector4(l.x0 - c * 0.5, l.z0 - c * 0.5, 1.0 / (nx * c), 1.0 / (nz * c))

static var _fan_mesh := {}

## The sheet of one camera: rows from its feet to the horizon, each further one longer than the last.
static func _fan(fine: int) -> ArrayMesh:
	if _fan_mesh.has(fine):
		return _fan_mesh[fine]
	var rows: int = [64, 84, 116][fine]
	var cols: int = [40, 56, 80][fine]
	var grow := pow(1500.0 / 1.2, 1.0 / rows)
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var r := 1.2
	for k in rows + 1:
		for c in cols + 1:
			var a := (float(c) / cols * 2.0 - 1.0) * 1.12      # a good 60 degrees to each side
			v.append(Vector3(sin(a) * r, 0.0, -cos(a) * r))
		r *= grow
	for k in rows:
		for c in cols:
			var j := k * (cols + 1) + c
			idx.append_array([j, j + cols + 1, j + cols + 2, j, j + cols + 2, j + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-1500, -200, -1500), Vector3(3000, 400, 3000))
	_fan_mesh[fine] = m
	return m

## Each camera sees only its own sheet (layers 11 and up).
func add_fan(cam: Camera3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _fan(w.quality)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 400.0
	var layer := 11 + fans.size()
	mi.layers = 1 << (layer - 1)
	for k in range(11, 15):
		cam.set_cull_mask_value(k, k == layer)
	w._root.add_child(mi)
	fans.append([mi, cam])

## A sheet that stays where it is, for pictures taken without a race camera.
func still(cam: Camera3D) -> void:
	add_fan(cam)
	_follow()

func _follow() -> void:
	for f in fans:
		if is_instance_valid(f[1]) and f[1].is_inside_tree():
			var cam: Camera3D = f[1]
			var fw := -cam.global_basis.z
			var flat := Vector2(fw.x, fw.z)
			f[0].transform = Transform3D(Basis(Vector3.UP, atan2(-flat.x, -flat.y) if flat.length() > 0.05 else 0.0), Vector3(cam.global_position.x, 0.0, cam.global_position.z) - Vector3(flat.x, 0, flat.y).normalized() * 1.0)

# ---------- wakes ----------

static var _strip: ArrayMesh

func add_wake(_id: int) -> void:
	if _strip == null:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i in WAKE_N:
			for x in [-1.0, -0.6, 0.0, 0.6, 1.0]:
				v.append(Vector3(x, 0, i))
				uv.append(Vector2(x, i))
		for i in WAKE_N - 1:
			for k in 4:
				var j := i * 5 + k
				idx.append_array([j, j + 5, j + 6, j, j + 6, j + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		_strip = ArrayMesh.new()
		_strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := _with(WAKE)
	m.set_shader_parameter("ripple", Fx.art("water"))
	m.set_shader_parameter("tint", Color(0.5, 0.58, 0.75) if w.is_night() else Color(0.95, 0.98, 1.0))
	var mi := MeshInstance3D.new()
	mi.mesh = _strip
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4000, -300, -4000), Vector3(8000, 600, 8000))
	mi.sorting_offset = -20.0
	w._root.add_child(mi)
	var pts := PackedVector4Array()
	pts.resize(WAKE_N)
	wakes.append({"mat": m, "pts": pts, "next": 0.0, "node": mi})

## Boat `k` now: its stern, how hard it churns the water (0 while it flies).
func wake(k: int, stern: Vector2, force: float, clock: float) -> void:
	var q: Dictionary = wakes[k]
	var pts: PackedVector4Array = q.pts
	if pts[0].w == 0.0 and pts[1].w == 0.0 or Vector2(pts[1].x, pts[1].y).distance_to(stern) > 30.0:      # the first time, or put somewhere else
		for i in WAKE_N:
			pts[i] = Vector4(stern.x, stern.y, 0.0, clock - 9.0)
	if clock >= float(q.next):
		q.next = clock + WAKE_EVERY
		for i in range(WAKE_N - 1, 0, -1):
			pts[i] = pts[i - 1]
	pts[0] = Vector4(stern.x, stern.y, force, clock)
	q.pts = pts
	q.mat.set_shader_parameter("pts", pts)
	q.mat.set_shader_parameter("now", clock)

# ---------- waterfalls ----------

func _cascades() -> void:
	if tr.falls.is_empty():
		return
	var m := ShaderMaterial.new()
	m.shader = Fx._shader(CASCADE)
	m.set_shader_parameter("ripple", Fx.art("water"))
	m.set_shader_parameter("under", (w.pal.mid as Color).lerp(w.pal.shallow, 0.5))
	if w.is_night():
		m.set_shader_parameter("tint", Color(0.55, 0.62, 0.8))
	for f in tr.falls:
		var i: int = f.i
		var h: float = f.h
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		var cc := PackedColorArray()
		var idx := PackedInt32Array()
		var half: float = float(tr.lim[i]) + 1.5
		var c: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i]
		var fw: Vector2 = tr.dir[i]
		var rows := [[-3.0, 0.10, 0.0, 0.0], [-0.6, 0.12, 0.35, 0.8], [0.4, -0.12 * h, 0.8, 1.0], [1.3, -0.45 * h, 1.0, 1.0], [2.0, -0.95 * h, 1.0, 1.0], [3.4, -h + 0.12, 1.0, 0.9], [7.5, -h + 0.1, 0.8, 0.0]]
		var y0: float = tr.level[posmod(i - 1, int(tr.n))]
		var run := 0.0
		for k in rows.size():
			if k > 0:
				run += Vector2(rows[k][0] - rows[k - 1][0], rows[k][1] - rows[k - 1][1]).length()
			for u in 9:
				var d := lerpf(-half, half, u / 8.0)
				var s: float = rows[k][0] + 0.7 * sin(u * 1.7 + i)
				v.append(Vector3(c.x + rt.x * d + fw.x * s, y0 + rows[k][1], c.z + rt.y * d + fw.y * s))
				nn.append(Vector3.UP)
				uv.append(Vector2(d, run))
				cc.append(Color(rows[k][2], 0, 0, rows[k][3]))
		for k in rows.size() - 1:
			for u in 8:
				var j: int = k * 9 + int(u)
				idx.append_array([j, j + 9, j + 10, j, j + 10, j + 1])
		w.land._add(v, nn, cc, uv, PackedVector2Array(), idx, m)
		# the mist that hangs over the foot of it
		for side in ([-0.5, 0.5] if w.quality > 0 else [0.0]):
			var p := CPUParticles3D.new()
			p.amount = 14 if w.quality == 2 else 8
			p.lifetime = 1.6
			p.preprocess = 1.6
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(half * 0.45, 0.3, 1.2)
			p.direction = Vector3(0, 1, -0.3)
			p.spread = 25.0
			p.gravity = Vector3(0, -0.8, 0)
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 2.6
			p.scale_amount_min = 2.0
			p.scale_amount_max = 4.6
			var fade := Gradient.new()
			fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
			fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
			p.color_ramp = fade
			p.mesh = w._puff_mesh
			p.material_override = w._puff_mat
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.transform = Transform3D(Basis(Vector3.UP, atan2(-fw.x, -fw.y)), Vector3(c.x + rt.x * half * float(side) + fw.x * 3.5, y0 - h + 0.3, c.z + rt.y * half * float(side) + fw.y * 3.5))
			w._root.add_child(p)

# ---------- every frame ----------

func update(t: float) -> void:
	for m in all:
		m.set_shader_parameter("sea_t", t)
	_follow()

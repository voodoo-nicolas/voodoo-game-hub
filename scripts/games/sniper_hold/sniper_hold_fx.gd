extends Node3D

## The Hunt: what flies. The bullet of the shot film (a real one: copper jacket, grooves of the rifling, lead tip) with the
## air it pushes aside and the thin vapour behind it, the flash where it lands, its way through the body, and the dust, clods
## or splinters of a miss. Everything is made once while a region loads and drawn once behind the loading screen (warm()), so
## that no shader is built in the middle of a hunt (2026-12-30: the first hit used to stop the picture for over two seconds).

const Look = preload("res://scripts/games/sniper_hold/sniper_hold_look.gd")

const BULLET := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec3 sky : source_color = vec3(0.6, 0.75, 0.9);
uniform vec3 land : source_color = vec3(0.25, 0.25, 0.12);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float spin = 0.0;
varying vec2 u;                      // x = round it, y = along it (0 tail .. 1 tip)
void vertex() { u = UV; }
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;        // no mirror in this game: the sky and the land by hand
	float up = r.y;
	vec3 seen = mix(land, sky, smoothstep(-0.10, 0.16, up));
	seen = mix(seen, sky * 1.25, smoothstep(0.35, 1.0, up));
	seen *= 1.0 - 0.55 * exp(-up * up * 60.0);                             // the dark line of the horizon makes metal of it
	float round_ = fract(u.x * 6.0 + u.y * 2.6 + spin);
	float body = smoothstep(0.10, 0.13, u.y) * smoothstep(0.60, 0.56, u.y);
	float groove = smoothstep(0.16, 0.10, abs(round_ - 0.5)) * body;
	float ring = smoothstep(0.014, 0.006, abs(u.y - 0.33));
	float lead = smoothstep(0.945, 0.955, u.y);
	vec3 metal = mix(vec3(0.94, 0.47, 0.22), vec3(0.42, 0.44, 0.48), lead);
	metal *= 1.0 - 0.50 * groove - 0.62 * ring;
	float glint = pow(max(dot(r, sun_dir), 0.0), 26.0);
	float turned = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	seen *= 1.0 - 0.72 * smoothstep(0.35, 0.95, turned);                   // dark along its outline: round, and clear of what is behind it
	ALBEDO = metal * (seen * 1.30 + 0.07) + sun_col * glint * 0.80 * (1.0 - 0.6 * ring);
}
"""

## The cone of pressed air at the tip. Seen best at its rim, broken into thin waves that run back.
const SHOCK := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float power = 1.0;
varying vec2 u;
void vertex() { u = UV; }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float wave = 0.55 + 0.45 * sin(u.y * 46.0 - TIME * 60.0 + sin(u.x * 12.566) * 1.2);
	ALBEDO = vec3(0.72, 0.86, 1.0);
	ALPHA = clamp(rim * wave * pow(1.0 - u.y, 1.6) * 0.42 * power, 0.0, 1.0);
}
"""

const VAPOUR := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 tone : source_color = vec3(0.92, 0.95, 1.0);
uniform float power = 1.0;
void fragment() {
	float back = UV.y;                                                     // 0 at the bullet
	float lump = texture(grain, vec2(UV.x * 0.10 + 0.3, back * 0.9 - TIME * 1.3)).r;
	float x = abs(UV.x * 2.0 - 1.0 + (lump - 0.5) * 0.9 * back);
	float wide = mix(0.10, 0.85, sqrt(back));
	ALBEDO = tone;
	ALPHA = smoothstep(wide, wide * 0.15, x) * (0.35 + 0.9 * lump) * pow(1.0 - back, 1.5) * smoothstep(0.0, 0.03, back) * 0.62 * power;
}
"""

## Where it lands: a white star, a ring that runs out, sparks of dust. One card that faces you.
const FLASH := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform float t = 1.0;               // 0 = now .. 1 = gone
uniform vec3 tone : source_color = vec3(1.0, 0.86, 0.58);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float run = 1.0 - pow(1.0 - t, 3.0);
	float ring = smoothstep(0.11, 0.0, abs(r - run * 0.88)) * (1.0 - t);
	float star = exp(-r * r * mix(26.0, 90.0, t)) * 2.2 + smoothstep(0.55 * (0.45 + 0.55 * abs(sin(a * 3.5 + 0.7))), 0.0, r) * 0.55;
	float bits = step(0.86, fract(sin(floor(a * 9.0) * 91.7) * 4375.5)) * smoothstep(0.10, 0.0, abs(r - run * (0.45 + 0.45 * fract(floor(a * 9.0) * 0.618))));
	ALBEDO = mix(tone, vec3(1.0), 0.45);
	ALPHA = clamp((star * pow(1.0 - t, 2.5) + ring * 0.8 + bits * (1.0 - t)) * smoothstep(1.0, 0.92, r), 0.0, 1.0);
}
"""

## Its way through the body: a hot thread that thins out at both ends, with a soft light round it.
const TRACE := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.74, 0.36);
uniform float to = 1.0;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float ends = smoothstep(0.0, 0.30, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float on = smoothstep(to + 0.004, to - 0.004, UV.y);
	float head = exp(-pow((UV.y - to) * 16.0, 2.0)) * step(to, 0.985);
	float core = smoothstep(0.20, 0.04, x);
	float halo = pow(1.0 - x, 3.0);
	ALBEDO = mix(col, vec3(1.0, 0.96, 0.86), core * 0.8 + head * 0.5);
	ALPHA = clamp((core * 0.95 + halo * 0.34) * on * ends + halo * head * 0.9, 0.0, 1.0);
}
"""

## A miss: dust that swells and drifts, clods that fall back. One draw call; the shader does the flying.
const DUST := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 tone : source_color = vec3(0.5, 0.4, 0.3);
uniform vec3 blow = vec3(0.0);
uniform float t = 9.0;               // seconds since it struck
uniform float wet = 0.0;
varying float a;
varying float clod;
varying vec2 pick;
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	clod = step(0.62, r.w);
	float an = r.x * 6.2832;
	float out_ = mix(0.35, 1.5, r.y) * mix(0.55, 1.0, clod);
	vec3 v = vec3(cos(an) * out_, mix(1.0, 3.4, r.z) * mix(1.0, 1.25, max(clod, wet)), sin(an) * out_);
	float slow = (1.0 - exp(-t * 2.6)) / 2.6;
	vec3 dust = v * slow + blow * t * t * 0.35 + vec3(0.0, -0.12 * t, 0.0);
	vec3 fall = v * t * 1.05 + vec3(0.0, -4.9 * t * t, 0.0);
	vec3 p = mix(dust, fall, max(clod, wet));
	float big = mix(mix(0.10, 0.75 + 0.45 * r.z, sqrt(clamp(t, 0.0, 1.0))), 0.030 + 0.045 * r.z, clod);
	big = mix(big, big * 0.45, wet);
	a = mix((1.0 - smoothstep(0.15, 1.25, t)) * 0.50, step(0.0, p.y + 0.05) * step(t, 1.2), clod);
	pick = r.xy * 7.0;
	vec4 c = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	c.xy += VERTEX.xy * big;
	POSITION = PROJECTION_MATRIX * c;
	VERTEX = c.xyz;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float lump = texture(grain, UV * 0.22 + pick).r;
	float soft = smoothstep(1.0, 0.10, r + (lump - 0.5) * 0.9) * smoothstep(1.0, 0.55, r);
	float hard = smoothstep(0.95, 0.80, r + (lump - 0.5) * 0.8) * step(r, 1.0);
	ALBEDO = tone * mix(1.30 + 0.60 * lump - 0.35 * q.y, 0.42 + 0.30 * lump, clod * (1.0 - wet));
	ALPHA = clamp(mix(soft, hard, clod) * a, 0.0, 1.0);
}
"""

const DUSTS := 3                     # misses that may hang in the air at once
const DUST_T := 1.3

var slug := MeshInstance3D.new()
var shock := MeshInstance3D.new()
var vapour := MeshInstance3D.new()
var flash := MeshInstance3D.new()
var trace := MeshInstance3D.new()
var dusts: Array = []                # [node, seconds or -1]
var _next := 0
var _flash_t := 1.0
var _spin := 0.0

func _add(n: GeometryInstance3D, mesh: Mesh, code: String, params: Dictionary, prio: int) -> void:
	if n is MeshInstance3D:
		n.mesh = mesh
	n.material_override = Look.mat(code, params)
	n.material_override.render_priority = prio
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 50.0
	n.visible = false
	add_child(n)

func setup(look: Dictionary, wind: Vector2) -> void:
	var land := Color(look.g[0]).lerp(Color(look.g[1]), 0.5).darkened(0.25)
	_add(slug, bullet(), BULLET, {"sky": Color(look.sky[1]).lerp(Color(look.sky[2]), 0.4), "land": land, "sun_col": Color(look.sun[0]), "sun_dir": Look.sun_dir(look)}, 0)
	_add(shock, _cone(), SHOCK, {"power": 1.0 if not look.neon else 1.6}, 12)
	_add(vapour, QuadMesh.new(), VAPOUR, {"grain": Look.art("grain"), "tone": Color.WHITE.lerp(Color(look.sun[0]), 0.3) if not look.neon else Color("7af0e0")}, 11)
	_add(flash, QuadMesh.new(), FLASH, {"tone": Color("ffdc94") if not look.neon else Color("ff7ae0")}, 30)
	_add(trace, QuadMesh.new(), TRACE, {}, 20)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in DUSTS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = 22
		for k in 22:
			mm.set_instance_transform(k, Transform3D.IDENTITY)
			mm.set_instance_custom_data(k, Color(r.randf(), r.randf(), r.randf(), (k + 0.5) / 22.0))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
		_add(n, null, DUST, {"grain": Look.art("grain"), "blow": Vector3(wind.x, 0, wind.y)}, 15)
		dusts.append([n, -1.0])

## A point, a shoulder, a boat tail: turned round +y, 3.2 long, 1 wide.
static func bullet() -> ArrayMesh:
	var rows: Array = [[-1.45, 0.0], [-1.45, 0.36], [-1.42, 0.40], [-1.02, 0.50], [-0.40, 0.50], [0.20, 0.50], [0.50, 0.478], [0.80, 0.425], [1.08, 0.345], [1.32, 0.245], [1.50, 0.150], [1.62, 0.082], [1.68, 0.045], [1.70, 0.0]]
	for r in rows:
		r[1] *= 0.70
	return _turned(rows, 28)

static func _cone() -> ArrayMesh:
	var rows: Array = []
	for i in 9:
		var u := i / 8.0
		rows.append([1.75 - 5.5 * u, 0.03 + 1.7 * pow(u, 0.85)])
	return _turned(rows, 28, true)

## A lathe: rows of [height, radius] round +y. UV.y runs from the first row to the last (by height).
static func _turned(rows: Array, seg: int, open: bool = false) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var y0: float = rows[0][0]
	var y1: float = rows[-1][0]
	for j in rows.size():
		var a: Array = rows[maxi(j - 1, 0)]
		var b: Array = rows[mini(j + 1, rows.size() - 1)]
		var lean := Vector2(b[0] - a[0], a[1] - b[1]).normalized()        # out, along
		if open:
			lean = -lean if lean.x < 0.0 else lean
		for i in seg + 1:
			var an := TAU * i / seg
			v.append(Vector3(cos(an) * rows[j][1], rows[j][0], sin(an) * rows[j][1]))
			n.append(Vector3(cos(an) * lean.x, lean.y, sin(an) * lean.x).normalized())
			uv.append(Vector2(float(i) / seg, (rows[j][0] - y0) / (y1 - y0)))
	for j in rows.size() - 1:
		for i in seg:
			var k := j * (seg + 1) + i
			idx.append_array([k, k + seg + 1, k + 1, k + 1, k + seg + 1, k + seg + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

# ------------------------------------------------ the bullet

## The bullet at p, on its way along d. `air` 0..1 = how much of the wave and the vapour shows, `long` = metres of vapour.
func fly(p: Vector3, d: Vector3, size: float, dt: float, cam: Vector3, air: float = 1.0, long: float = 3.0) -> void:
	_spin = fmod(_spin + dt * 5.0, 1.0)
	slug.visible = true
	slug.transform = Transform3D(Basis(Quaternion(Vector3.UP, d)).scaled(Vector3.ONE * size), p)
	slug.material_override.set_shader_parameter("spin", _spin)
	shock.visible = air > 0.01
	vapour.visible = air > 0.01
	if air > 0.01:
		shock.transform = slug.transform
		strip(vapour, p - d * size * 1.3, p - d * long, size * 1.5, cam)
		vapour.material_override.set_shader_parameter("power", air)

func hide_bullet() -> void:
	slug.visible = false
	shock.visible = false
	vapour.visible = false

## A strip from a to b that always shows its broad side.
static func strip(n: Node3D, a: Vector3, b: Vector3, half: float, cam: Vector3) -> void:
	var d := b - a
	var side := d.cross(cam - a).normalized() * half
	n.transform = Transform3D(Basis(side * 2.0, -d, side.cross(d).normalized()), (a + b) * 0.5)

func strike(p: Vector3, size: float, cam: Vector3) -> void:
	_flash_t = 0.0
	flash.visible = true
	var z := (cam - p).normalized()
	var x := Vector3.UP.cross(z).normalized()
	flash.transform = Transform3D(Basis(x * size, z.cross(x) * size, z), p + z * 0.02)

# ------------------------------------------------ a miss

func puff(p: Vector3, col: Color, wet: bool) -> void:
	var u: Array = dusts[_next]
	_next = (_next + 1) % DUSTS
	u[1] = 0.0
	var n: Node3D = u[0]
	n.position = p
	n.rotation.y = randf() * TAU
	n.visible = true
	n.material_override.set_shader_parameter("tone", col)
	n.material_override.set_shader_parameter("wet", 1.0 if wet else 0.0)
	n.material_override.set_shader_parameter("t", 0.0)

func step(dt: float) -> void:
	if flash.visible:
		_flash_t += dt / 0.38
		flash.material_override.set_shader_parameter("t", minf(_flash_t, 1.0))
		flash.visible = _flash_t < 1.0
	for u in dusts:
		if u[1] >= 0.0:
			u[1] += dt
			u[0].material_override.set_shader_parameter("t", u[1])
			if u[1] > DUST_T:
				u[1] = -1.0
				u[0].visible = false

func clear() -> void:
	hide_bullet()
	flash.visible = false
	trace.visible = false
	for u in dusts:
		u[1] = -1.0
		u[0].visible = false

## Shows one of its things in front of the camera (while the loading screen hides it). How many there are: WARM.
const WARM := 6
func warm(i: int, p: Vector3, cam: Vector3) -> void:
	clear()
	match i:
		0, 1, 2:
			fly(p, Vector3.RIGHT, 0.1, 0.0, cam, 1.0, 1.0)
			slug.visible = i == 0
			shock.visible = i == 1
			vapour.visible = i == 2
		3:
			strike(p, 0.5, cam)
			flash.material_override.set_shader_parameter("t", 0.3)
		4:
			trace.visible = true
			strip(trace, p - Vector3(0.5, 0, 0), p + Vector3(0.5, 0, 0), 0.05, cam)
		5:
			puff(p, Color.WHITE, false)
			dusts[_next - 1][0].material_override.set_shader_parameter("t", 0.2)

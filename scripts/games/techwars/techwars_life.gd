extends RefCounted

## Rust Pilot: what lives and lies about in a place. Stones, scrap and tufts of grass that are only ever drawn round the
## camera (one draw call each, moved by the graphics chip: thousands of places, a few hundred pieces), fires with their
## light on the ground, columns of smoke on the horizon and birds over the roofs (one draw call for all of those).
## None of it has weight and none of it is in the rules.

const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")

## A piece: INSTANCE_CUSTOM = (x, z, how big, which). It stays where it is in the world; the square of pieces follows the eye.
const LITTER := """
uniform sampler2D plan : filter_linear_mipmap, repeat_disable;
uniform float use_shade = 1.0;
uniform float wide = 44.0;
uniform float ditch = 9999.0;          // the canal: nothing floats over it
uniform float leaf = 0.0;              // 1 = grass
uniform vec3 mix_a : source_color;
uniform vec3 mix_b : source_color;
uniform vec3 mix_c : source_color;
uniform vec3 eye;
varying vec3 at;
varying vec3 wn;
varying vec3 tone;
varying float sun_in;
void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	vec2 half_ = vec2(wide * 0.5);
	vec2 p = mod(s.xy * wide - eye.xz, vec2(wide)) - half_;
	float far_ = length(p) / half_.x;
	vec2 w = p + eye.xz;
	vec3 pl = textureLod(plan, w / 384.0 + 0.5, 0.0).rgb;
	float k = smoothstep(1.0, 0.72, far_) * step(6.6, abs(w.y - ditch));
	k *= mix(1.0, step(mix(0.55, 0.80, leaf), s.w), step(0.5, pl.g));            // the street is swept, mostly
	float a = s.w * 251.0;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float slab = step(0.62, fract(s.w * 17.0)) * (1.0 - leaf);                    // flat pieces among the round ones
	v *= mix(vec3(1.0), vec3(1.5, 0.26, 1.1), slab);
	n = normalize(n * mix(vec3(1.0), vec3(0.6, 3.0, 0.9), slab));
	v.xz = r * v.xz;
	n.xz = r * n.xz;
	v *= k * (0.35 + s.z * s.z * 1.3);
	float gust = sin(TIME * 1.9 + w.x * 0.35 + w.y * 0.2) + 0.5 * sin(TIME * 4.3 + w.x);
	v.x += gust * v.y * v.y * 0.10 * leaf;
	at = vec3(w.x, 0.0, w.y) + v;
	VERTEX = at;
	wn = mix(n, vec3(0.0, 1.0, 0.0), leaf * 0.8);
	float q = fract(s.w * 7.0);
	tone = mix(mix(mix_a, mix_b, smoothstep(0.0, 0.7, q)), mix_c, step(0.80, q)) * (0.95 + 0.6 * fract(s.w * 31.0));
	tone *= mix(1.0, 0.45 + 0.75 * clamp(VERTEX.y * 1.6, 0.0, 1.0), leaf);
	sun_in = mix(1.0, pl.r, use_shade);
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 col = tone;
	float rough = 0.95;
	float metal = 0.0;
	float shade = sun_in;
	float occ = 0.85 + 0.45 * sun_in;
	vec3 glow = vec3(0.0);
"""

## Flames, smoke far away, light on the ground, birds. INSTANCE_CUSTOM = (kind, seed, wide, high); its place is the instance's.
const LIFE := """
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
HEAD
uniform vec3 smoke : source_color = vec3(0.1);
varying flat vec4 k;
varying float dist;
varying vec3 dir;
void vertex() {
	k = INSTANCE_CUSTOM;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - o;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001));
	vec3 v;
	if (k.x < 1.5) {                                   // stands up and turns to you
		v = o + side * VERTEX.x * k.z + vec3(0.0, (VERTEX.y + 1.0) * k.w, 0.0);
		v += normalize(vec3(to.x, 0.0, to.z) + vec3(0.0001)) * 0.5 * step(k.x, 0.5);
	} else if (k.x < 2.5) {                            // lies on the ground
		v = o + vec3(VERTEX.x, 0.0, VERTEX.y) * k.z;
	} else {                                           // a bird: goes round and round, beats now and then
		float t = TIME * (0.16 + 0.10 * k.y) + k.y * 40.0;
		float r = k.z * (0.6 + 0.4 * sin(t * 0.37 + k.y * 9.0));
		vec3 c = o + vec3(cos(t) * r, k.w * sin(t * 0.8 + k.y * 20.0), sin(t) * r);
		vec3 on = vec3(-sin(t), 0.0, cos(t));
		vec3 out_ = vec3(cos(t), 0.0, sin(t));
		float beat = sin(TIME * (7.0 + 3.0 * k.y) + k.y * 50.0) * smoothstep(-0.2, 0.4, sin(TIME * 0.6 + k.y * 30.0)) * 0.7 + 0.25;
		v = c + out_ * VERTEX.x * 0.9 + on * VERTEX.y * 0.34 * (1.3 - abs(VERTEX.x)) + vec3(0.0, abs(VERTEX.x) * beat * 0.8, 0.0);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v, 1.0)).xyz;
	dist = length(CAMERA_POSITION_WORLD - v);
	dir = normalize(v - CAMERA_POSITION_WORLD);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float up = 1.0 - UV.y;
	float f = haze(dist);
	vec3 col = vec3(0.0);
	float al = 0.0;
	if (k.x < 0.5) {                                   // a flame
		float t = TIME * 0.55 + k.y * 9.0;
		float no = texture(noise_tex, vec2(UV.x * 0.35 + k.y, up * 0.22 - t * 0.55)).r;
		float no2 = texture(noise_tex, vec2(UV.x * 0.9 + k.y * 3.0, up * 0.5 - t * 1.1)).g;
		float x = p.x + (no - 0.5) * 1.1 * up;
		float body = (1.0 - abs(x) * (1.15 + up * 1.4)) * 1.15 - up * 0.95 + (no2 - 0.45) * 0.9 * (0.3 + up);
		float hot = clamp(body * 1.5, 0.0, 1.0) * smoothstep(0.0, 0.06, up) * smoothstep(1.0, 0.8, abs(p.x));
		vec3 c = mix(vec3(0.55, 0.06, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.08, 0.42, hot));
		c = mix(c, vec3(1.0, 0.88, 0.55), smoothstep(0.45, 0.95, hot));
		col = c * smoothstep(0.02, 0.25, hot) * 1.7 * (1.0 - f * 0.7);
		al = smoothstep(0.05, 0.5, hot) * 0.7;
	} else if (k.x < 1.5) {                            // a column of smoke, leaning with the wind
		float x = p.x - up * up * 0.45 + 0.18;
		float no = texture(noise_tex, vec2(x * 0.30 + k.y, up * 0.62 - TIME * 0.012 - k.y)).r;
		float no2 = texture(noise_tex, vec2(x * 0.8 - k.y, up * 1.5 - TIME * 0.026)).g;
		float w = mix(0.10, 0.42, sqrt(up));
		float body = smoothstep(1.0, 0.2, abs(x) / w + (0.5 - no) * 1.3 + (0.5 - no2) * 0.6);
		al = body * smoothstep(1.0, 0.45, up) * smoothstep(0.0, 0.05, up) * 0.75;
		vec3 c = smoke * (0.6 + 0.9 * no2) + vec3(1.0, 0.35, 0.08) * smoothstep(0.16, 0.0, up) * 0.7;
		col = mix(c, haze_col(dir), f * 0.50) * al;
	} else if (k.x < 2.5) {                            // the light of a fire
		float g = max(1.0 - length(p), 0.0);
		float flick = 0.75 + 0.25 * sin(TIME * 9.0 + k.y * 30.0) * sin(TIME * 5.3 + k.y * 12.0);
		col = vec3(1.0, 0.34, 0.07) * g * g * 0.60 * flick * (1.0 - f);
	} else {
		al = step(abs(p.y), 1.0 - 0.55 * abs(p.x)) * (1.0 - f * 0.8);
		col = smoke * 0.35 * al;
	}
	ALBEDO = col;
	ALPHA = al;
}
"""

const DRY := [Color("b0924e"), Color("76933c"), Color("5e4632"), Color("a8b6bc"), Color("4c6480")]

## Stones and scrap, and grass (none on the ice and none in Skull mode: there it is splinters of light).
static func litter(l: Dictionary, zone: int, quality: int, real: bool, plan: Texture2D, canal: float) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + zone
	for kind in 2:
		if kind == 1 and (zone == 3 or bool(l.neon)):
			continue
		var m := Look.Maker.new()
		m.paint(Color.WHITE, 3.0)
		if kind == 0:
			m.rock(Vector3(0, 0.05, 0), Vector3(0.42, 0.30, 0.36), rng, 0.22, 4 if quality == 0 else 5, 3)
		else:
			var blades := 4 if quality == 0 else 7
			for i in blades:                               # a tuft: blades that lean outwards
				var q := TAU * (i + rng.randf_range(-0.3, 0.3)) / blades
				var d := Vector3(cos(q), 0, sin(q))
				var s := Vector3(-d.z, 0, d.x) * 0.035
				var a := d * rng.randf_range(0.02, 0.10)
				var b := a + d * rng.randf_range(0.10, 0.34) + Vector3(0, rng.randf_range(0.35, 0.72), 0)
				m.quad(a - s, a + s, b, b, Color.WHITE)
				m.quad(a + s, a - s, b, b, Color.WHITE)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = m.mesh()
		mm.instance_count = ([240, 700, 1300] if kind == 0 else [150, 440, 900])[quality]
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		var stone := Color(l.wall[1]).lerp(Color(l.dirt[1]), 0.35)
		var set_ := [Color(l.dirt[0]).lightened(0.10), stone, Color("7a3c1c")]            # earth, broken wall, rust
		if zone == 3:
			set_ = [Color("eef4f8"), Color("b8cede"), Color("6c7682")]
		if bool(l.neon):
			set_[2] = Color(l.glow).darkened(0.2)
		if kind == 1:
			set_ = [DRY[zone].darkened(0.25), DRY[zone], DRY[zone].lerp(Color("c8b878"), 0.5)]
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = Look.surface(LITTER, l, real, {"plan": plan, "use_shade": 0.0 if real and kind == 0 else 1.0, "wide": [38.0, 46.0, 60.0][quality], "leaf": float(kind),
			"ditch": canal if absf(canal) < Map.HALF else 9999.0, "mix_a": set_[0], "mix_b": set_[1], "mix_c": set_[2]})
		n.custom_aabb = AABB(Vector3(-500, -5, -500), Vector3(1000, 20, 1000))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(n)
	return out

## Where it burns: on heaps of rubble and wrecks, never where you arrive. Returns [place, how big].
static func fires(map: Map, zone: int, start: Vector3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.boxes.size() * 3 + zone
	var list := []
	var on: Array = [["wall", "hulk", "canopy"], ["hulk", "crate"], ["low", "tank", "hulk"], ["hulk", "low"], ["deck", "block"]][zone]
	for b in map.boxes:
		if b.gone or not (b.k == "rubble" or b.k in on) or b.a.y > 0.5:
			continue
		var o: Vector3 = (b.a + b.b) * 0.5
		if Vector2(o.x - start.x, o.z - start.z).length() < 14.0:
			continue
		var s: Vector3 = b.b - b.a
		var p := Vector3(o.x + rng.randf_range(-0.25, 0.25) * s.x, 0.0, b.b.z + 0.9 if rng.randf() < 0.5 else b.a.z - 0.9)
		if map.floor_at(p.x, p.z, 50.0) < 0.1 and absf(p.z - map.canal) > Map.BANK + 1.0:
			list.append([p, rng.randf_range(0.8, 1.7)])
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x = list[i]
		list[i] = list[j]
		list[j] = x
	return list.slice(0, [9, 5, 14, 3, 6][zone])

## Everything that moves by itself, in one draw call.
static func life(l: Dictionary, map: Map, zone: int, quality: int, start: Vector3) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.boxes.size() + zone * 5
	var put := []                                         # smoke first, then light, fire and birds: what is far comes first
	var many: int = [7, 4, 9, 2, 5][zone]
	for i in many:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / many
		var d := rng.randf_range(200.0, 300.0)
		var h := rng.randf_range(80.0, 140.0)
		put.append([Vector3(cos(a) * d, -2.0, sin(a) * d), Color(1.0, rng.randf(), h * 0.55, h * 0.5)])
	var burn := fires(map, zone, start)
	for f in burn:
		put.append([f[0] + Vector3(0, 0.10, 0), Color(2.0, rng.randf(), 5.5 * f[1], 0.0)])
	for f in burn:
		for j in 2:
			var k: float = f[1] * (1.0 if j == 0 else 0.6)
			put.append([f[0] + Vector3(j * rng.randf_range(-1.1, 1.1), -0.05, j * 0.4), Color(0.0, rng.randf(), 0.85 * k, 1.25 * k)])
	if zone != 2 and not bool(l.night):
		for flock in 3:
			var o := Vector3(rng.randf_range(-110, 110), rng.randf_range(34.0, 52.0), rng.randf_range(-110, 110))
			for i in [5, 8, 12][quality]:
				put.append([o + Vector3(rng.randf_range(-6, 6), rng.randf_range(-4, 4), rng.randf_range(-6, 6)), Color(3.0, rng.randf(), rng.randf_range(14.0, 30.0), rng.randf_range(1.0, 4.0))])
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.subdivide_width = 1                                 # a bird has two wings
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = put.size()
	for i in put.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, put[i][0]))
		mm.set_instance_custom_data(i, put[i][1])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var dark: Color = [Color("2c2420"), Color("222a24"), Color("140e0e"), Color("5a636e"), Color("161828")][zone]
	n.material_override = Look.plain(LIFE, l, {"smoke": dark if not bool(l.night) else dark.darkened(0.6)})
	n.material_override.render_priority = 2
	n.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 400, 1200))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

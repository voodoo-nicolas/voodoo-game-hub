extends RefCounted

## Visual effects helpers: particle bursts, a soft light texture, and the vignette shader.

## Soft round light texture (white in the middle, fading to nothing) for PointLight2D.
## Last Shift 3D: the view that shows them (last_shift2_view.gd); without one (tests) nothing is drawn.
static var view = null

static var _light_tex: GradientTexture2D = null

static func light_texture() -> Texture2D:
	if _light_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_light_tex = GradientTexture2D.new()
		_light_tex.gradient = g
		_light_tex.fill = GradientTexture2D.FILL_RADIAL
		_light_tex.fill_from = Vector2(0.5, 0.5)
		_light_tex.fill_to = Vector2(1.0, 0.5)
		_light_tex.width = 256
		_light_tex.height = 256
	return _light_tex

## A one-shot burst of little squares (sparks, dust). Frees itself when done.
static func burst(_parent: Node, pos: Vector2, color: Color, count: int = 8, speed: float = 90.0,
		life: float = 0.4, size: float = 2.5) -> void:
	if view != null:
		view.burst(pos, color, count, speed, life, size)

## Vignette (dark edges) + a red "hurt" flash, as one full-screen canvas shader.
## 3D: the colour grade is the 3D view's own (Environment), so this one no longer reads the screen.
static func vignette_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float strength = 0.42;
uniform float hurt = 0.0;
uniform float alarm = 0.0;
uniform float alarm_phase = 0.0;
uniform float aspect = 1.777;
void fragment() {
	float d = length((UV - vec2(0.5)) * vec2(1.0, 0.85));
	float edge = smoothstep(0.30, 0.80, d);
	vec3 col = mix(vec3(0.0), vec3(0.65, 0.04, 0.04), clamp(hurt, 0.0, 1.0));
	float a = clamp(edge * (strength + hurt * 0.45) + hurt * 0.10, 0.0, 0.95);
	float rim = smoothstep(0.35, 0.85, d) * (0.10 + 0.12 * (0.5 + 0.5 * sin(alarm_phase * 2.0))) * alarm;
	COLOR = vec4(mix(col, vec3(0.8, 0.08, 0.05), rim / max(rim + a, 0.001)), clamp(a + rim, 0.0, 0.95));
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

## v0.7: room-change fade as an iris that closes on the screen centre (Nash: the camera follows
## him) with a soft, slightly noisy edge. Driven by the ColorRect's color.a exactly like the old
## plain fade (0 = open, 1 = black), so every existing tween keeps working.
static func iris_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float aspect = 1.777;
void fragment() {
	float t = COLOR.a;
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float ang = atan(p.y, p.x);
	float r = length(p) + 0.012 * sin(ang * 9.0 + t * 6.0);
	float reach = (1.0 - t) * (0.5 * length(vec2(aspect, 1.0)) + 0.1);
	float a = smoothstep(reach - 0.09, reach, r);
	a = max(a, smoothstep(0.85, 1.0, t));        // fully black at the end, whatever the edge
	COLOR = vec4(0.0, 0.0, 0.0, a * step(0.001, t));
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

## v0.6 polish: slow drifting embers rising over the menu key art (screen space, cheap CPU particles).
static func embers(area: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 36
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(area.x * 0.55, 10)
	p.position = Vector2(area.x * 0.5, area.y + 10)
	p.direction = Vector2.UP
	p.spread = 25.0
	p.gravity = Vector2(8, -6)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 80.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 4.0
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.3, 0.0))
	g.add_point(0.15, Color(1.0, 0.6, 0.15, 0.9))
	g.add_point(0.7, Color(1.0, 0.35, 0.05, 0.6))
	g.set_color(g.get_point_count() - 1, Color(0.6, 0.15, 0.0, 0.0))
	p.color_ramp = g
	return p

## v0.6: a directional blood spray (thrown AWAY from the hit), heavier drops fall a little.
static func spray(_parent: Node, pos: Vector2, dir: Vector2, count: int = 18) -> void:
	if view != null:
		view.spray(pos, dir, count)

## v0.6: the bloody screen when Nash is hurt. Procedural (no image file): a ragged rounded-square
## frame of blood soaked in from the edges, fine spray speckles inside it, a few brush streaks in
## the corners. `amount` 0..1 = how far it reaches in and how opaque it is (driven by health).
static func blood_screen_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float amount = 0.0;
uniform float aspect = 1.777;
// float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// v0.7: sin-free hash. The sin one gave a lattice point different values from neighbouring cells
// (GPU rounding of large sin arguments), so the noise broke into hard blocks on screen.
float h(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.1) * 0.3 + vn(p * 4.3) * 0.15; }
// round droplets: one random drop per grid cell, kept with probability `dens`
float drops(vec2 p, float dens) {
	vec2 i = floor(p); vec2 f = fract(p);
	if (h(i) > dens) return 0.0;
	// v0.7: drops stay inside their cell (v0.6: centre 0.2..0.8, radius up to 0.42, so big drops
	// were clipped by the cell edge into squares)
	vec2 c = vec2(h(i + 3.1), h(i + 7.7)) * 0.36 + 0.32;
	float rad = 0.1 + 0.2 * h(i + 1.3);
	return 1.0 - smoothstep(rad - 0.06, rad, length(f - c));
}
void fragment() {
	vec2 uv = UV;
	vec2 q = (uv - 0.5) * 2.0;
	// rounded-square distance from the centre (0 centre, 1 edge)
	float r = pow(pow(abs(q.x), 4.0) + pow(abs(q.y), 4.0), 0.25);
	vec2 sp = uv * vec2(aspect, 1.0);
	float big = fbm(sp * 3.0);
	float reach = mix(1.05, 0.55, amount);           // how far the blood soaks in
	float rr = r + (big - 0.5) * 0.45;
	float solid = smoothstep(reach - 0.02, reach + 0.12, rr);
	// spray speckles in a band inside the solid edge
	float band = smoothstep(reach - 0.45, reach, rr) * (1.0 - solid);
	// v0.7: fixed density per cell, faded by the band. (v0.6 used the band as the density, which
	// changes inside a cell and cut drops into hard squares: blocky edges on screen.)
	float sp1 = drops(sp * 38.0, 0.55) * band;
	float sp2 = drops(sp * 95.0 + 7.0, 0.45) * band;
	// diagonal brush streaks near the corners
	vec2 d = vec2(uv.x + uv.y, (uv.x - uv.y) * 9.0);
	float streak = smoothstep(0.62, 0.8, vn(d * vec2(2.5, 1.0))) * smoothstep(reach - 0.2, reach + 0.1, r);
	float a = max(max(solid, streak * 0.85), max(sp1, sp2) * 0.9);
	float tone = fbm(sp * 9.0);
	vec3 dark = vec3(0.22, 0.0, 0.01);
	vec3 wet = vec3(0.72, 0.05, 0.07);
	vec3 col = mix(dark, wet, smoothstep(0.25, 0.8, tone));
	col = mix(col, vec3(0.85, 0.3, 0.32), (1.0 - solid) * 0.35);   // lighter, pinker spray
	COLOR = vec4(col, a * clamp(amount * 1.5, 0.0, 0.92));
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


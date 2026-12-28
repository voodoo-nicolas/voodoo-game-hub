shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Moving water for the open sea beyond a map and the pools in caves (graphics pass 2026-12-28).
// Lit like the land, so the sea beyond the map meets the map's own painted sea without a hard line.
uniform vec3 deep : source_color = vec3(0.07, 0.27, 0.56);
uniform vec3 pale : source_color = vec3(0.16, 0.45, 0.68);
uniform float lines = 1.0;      // bright wandering lines on the surface
uniform float glow = 0.0;       // caves: the water gives off a little light of its own
uniform float size = 1.0;
uniform float patches = 0.45;  // how much of the pale colour shows
varying vec3 wp;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	return vnoise(p) * 0.6 + vnoise(p * 2.07 + vec2(17.1, 9.3)) * 0.4;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz * size;
	float t = TIME;
	float n = fbm(p * 0.33 + vec2(t * 0.10, -t * 0.06));
	float m = fbm(p * 0.95 + vec2(-t * 0.16, t * 0.12) + n * 1.6);
	vec3 c = mix(deep, pale, smoothstep(0.4, 0.85, m) * patches) * (0.92 + 0.16 * n);
	float line = smoothstep(0.62, 0.64, m) * (1.0 - smoothstep(0.64, 0.67, m));
	c += vec3(0.55, 0.75, 0.8) * line * 0.22 * lines;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * glow + vec3(0.3, 0.6, 0.6) * line * glow * 0.6;
}

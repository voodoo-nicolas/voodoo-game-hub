shader_type spatial;
render_mode cull_disabled;
// Whitewashed plaster for houses and room walls (graphics pass 2026-12-28): soft uneven patches, and the
// vertex colour darkens the foot of a wall (world3d.gd _vc), so a house sits on the ground instead of floating.
uniform vec3 base : source_color = vec3(0.95, 0.92, 0.85);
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

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(wp.x + wp.z, wp.y);
	float n = vnoise(p * 1.3) * 0.6 + vnoise(p * 4.1 + 7.0) * 0.4;
	vec3 c = base * (0.93 + 0.10 * n);
	c = mix(c, c * vec3(0.85, 0.80, 0.70), smoothstep(0.62, 0.8, vnoise(p * 0.7 + 30.0)) * 0.5);   // weathered patches
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

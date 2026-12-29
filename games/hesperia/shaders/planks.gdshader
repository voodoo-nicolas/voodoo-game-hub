shader_type spatial;
render_mode cull_disabled;
// Boardwalks and piers (graphics pass 2026-12-28): boards drawn from where they lie in the world, each its own
// brown, with grain, gaps, butt joints and nails. Replaces the 16 px plank picture, which shimmered in 3D.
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
	float b = floor(wp.z * 3.0);                  // three boards to a metre, running east-west
	float v = fract(wp.z * 3.0);
	float h = hash(vec2(b, 3.0));
	vec3 c = mix(vec3(0.50, 0.36, 0.22), vec3(0.70, 0.54, 0.35), h);
	c *= 0.90 + 0.18 * vnoise(vec2(wp.x * 2.5 + h * 20.0, b * 3.1 + v * 5.0));     // grain along the board
	c *= 0.93 + 0.10 * vnoise(vec2(wp.x * 14.0, b));
	float gap = smoothstep(0.0, 0.07, v) * smoothstep(1.0, 0.93, v);
	c *= 0.38 + 0.62 * gap;
	c *= 1.0 + 0.10 * smoothstep(0.86, 0.93, v) * gap;
	float jx = fract((wp.x + h * 5.0) / 2.5);
	float joint = 1.0 - smoothstep(0.0, 0.012, min(jx, 1.0 - jx));
	c *= 1.0 - 0.45 * joint;
	vec2 nd = vec2((min(jx, 1.0 - jx) * 2.5 - 0.08) , (abs(v - 0.5) - 0.28) / 3.0);
	c = mix(c, vec3(0.16, 0.13, 0.12), 1.0 - smoothstep(0.012, 0.02, length(nd)));   // nails beside each joint
	ALBEDO = pow(c, vec3(2.2));           // the colours above are screen colours
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

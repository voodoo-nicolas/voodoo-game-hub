shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// A living flame on one camera-facing quad (graphics pass 2026-12-28): torches, braziers, the hearth.
// Replaces the orange balls. Bright enough to bloom (world3d.gd turns glow on).
uniform vec3 hot : source_color = vec3(1.0, 0.9, 0.55);
uniform vec3 cool : source_color = vec3(1.0, 0.42, 0.08);
varying float seed;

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
	seed = NODE_POSITION_WORLD.x * 3.7 + NODE_POSITION_WORLD.z * 5.3;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float y = 1.0 - UV.y;                         // 0 at the foot, 1 at the tip
	float t = TIME * 2.6 + seed;
	float n = vnoise(vec2(x * 2.2 + seed, y * 3.2 - t)) * 0.65 + vnoise(vec2(x * 5.0 - seed, y * 6.5 - t * 1.7)) * 0.35;
	float sway = (n - 0.5) * 0.55 * y;
	float w = 0.62 * pow(max(1.0 - y, 0.0), 0.75) * smoothstep(0.0, 0.16, y) + 0.02;
	float d = abs(x + sway) / w;
	float body = (1.0 - smoothstep(0.35, 1.0, d)) * smoothstep(0.02, 0.12, y);
	body *= 0.75 + 0.5 * n;
	float core = (1.0 - smoothstep(0.0, 0.55, d)) * (1.0 - smoothstep(0.1, 0.7, y));
	vec3 c = mix(cool, hot, clamp(core * 1.3, 0.0, 1.0));
	ALBEDO = c * (1.3 + 1.2 * core);
	ALPHA = clamp(body, 0.0, 1.0);
}

shader_type spatial;
render_mode cull_disabled, shadows_disabled, world_vertex_coords;
// Tufts of grass standing on the meadows (graphics pass 2026-12-28): a few blades per tuft, thousands in one
// draw call (world3d.gd _build_tufts), swaying in the sea wind. Lit like the ground they stand on.
void vertex() {
	vec3 w = VERTEX;
	float k = UV.y;
	float s = sin(TIME * 1.6 + w.x * 0.8 + w.z * 0.55) + 0.5 * sin(TIME * 3.1 + w.x * 1.9);
	VERTEX.x += s * 0.03 * k;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;     // both faces lit like the ground
	ALBEDO = COLOR.rgb * mix(0.80, 1.18, UV.y);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

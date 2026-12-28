shader_type spatial;
render_mode cull_disabled;
// Clay pantiles for the house roofs (graphics pass 2026-12-28): rounded tiles in staggered rows, each its own
// shade of terracotta, a shadow under every row. UV = quarter metres along the ridge (x) and down the slope (y).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 p = UV * 4.0;
	float row = floor(p.y / 0.38);
	float v = fract(p.y / 0.38);
	float fx = p.x / 0.30 + mod(row, 2.0) * 0.5;
	float u = fract(fx);
	float h = hash(vec2(floor(fx), row));
	vec3 c = mix(vec3(0.70, 0.31, 0.19), vec3(0.88, 0.47, 0.27), h);
	if (h > 0.9) {
		c = vec3(0.60, 0.31, 0.23);               // an older, darker tile
	} else if (h < 0.07) {
		c = vec3(0.86, 0.60, 0.40);               // a sun-bleached one
	}
	c *= 0.70 + 0.36 * sin(u * 3.14159);          // the round of the tile
	c *= 1.0 - 0.42 * (1.0 - smoothstep(0.0, 0.2, v));   // shadow under the row above
	c *= 1.0 + 0.14 * smoothstep(0.78, 1.0, v);   // the lip catches the sun
	ALBEDO = pow(c, vec3(2.2));           // the colours above are screen colours
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

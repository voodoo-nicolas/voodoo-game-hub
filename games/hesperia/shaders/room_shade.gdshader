shader_type canvas_item;
render_mode blend_mul;
// Hesperia rooms and dungeons (2026-12-12): a multiply pass over the tile floor that gives it depth.
// Soft uneven shadow where the floor meets a wall (longer under north walls), slow stains across the
// flagstones, damp dark patches in dungeons. walls: R = 1 on wall tiles (one texel per tile, game/room_shade.gd).

uniform sampler2D walls : filter_linear, repeat_disable;
uniform vec2 map_px = vec2(384.0, 224.0);
uniform float damp = 0.0;
uniform float gloom = 0.0;         // how dark the room is away from its fires
uniform vec2 lights[8];            // braziers and lit hearths, world px
uniform int light_n = 0;

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return (vnoise(p) * 0.55 + vnoise(p * 2.03 + vec2(17.1, 9.3)) * 0.3 + vnoise(p * 4.1 + vec2(3.3, 1.7)) * 0.15);
}

void fragment() {
	vec2 wp = wpos;
	vec2 warp = (vec2(vnoise(wp * 0.21), vnoise(wp * 0.21 + vec2(7.0, 3.0))) - 0.5) * 4.0;
	vec2 uv = (wp + warp) / map_px;
	float exact = texture(walls, wp / map_px).r;
	float wl = texture(walls, uv).r;
	float on_floor = 1.0 - smoothstep(0.5, 0.56, exact);
	float ao = smoothstep(0.04, 0.5, wl);
	float north = smoothstep(0.15, 0.6, texture(walls, uv - vec2(0.0, 8.0) / map_px).r);
	float shade = 1.0 - on_floor * (0.34 * ao + 0.2 * north);
	float stain = 0.93 + 0.14 * fbm(wp * 0.05);
	float wetk = damp * smoothstep(0.55, 0.74, fbm(wp * 0.03 + vec2(9.0, 4.0)));
	vec3 c = vec3(shade * mix(1.0, stain, on_floor));
	c *= mix(vec3(1.0), vec3(0.78, 0.86, 0.82), wetk * on_floor);
	// firelight: the room sinks into cool gloom, each brazier / hearth keeps a warm flickering pool
	float lit = 0.0;
	for (int i = 0; i < light_n; i++) {
		float d = length((wp - lights[i]) * vec2(1.0, 1.25));
		float fl = 0.93 + 0.07 * sin(TIME * 9.0 + float(i) * 2.1) * sin(TIME * 5.3 + float(i));
		lit = max(lit, (1.0 - smoothstep(8.0, 62.0, d)) * fl);
	}
	c *= mix(vec3(1.0 - gloom) * vec3(0.9, 0.96, 1.06), vec3(1.0, 0.96, 0.88), max(lit, light_n == 0 ? 1.0 - step(0.001, gloom) : 0.0));
	COLOR = vec4(c, 1.0);
}

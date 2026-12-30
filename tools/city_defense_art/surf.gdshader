shader_type spatial;
render_mode cull_disabled;
// One surface for everything. mode: 0 plain, 1 brick, 2 facade with windows, 3 hull with panels,
// 4 crop rows, 5 grass, 6 asphalt, 7 corrugated, 8 roof tiles, 9 stone blocks, 10 wood boards.
global uniform float cd_emit;
global uniform vec4 cd_fog : source_color;
global uniform float cd_fog_near;
global uniform float cd_fog_far;
global uniform float cd_mist;
global uniform float cd_base;
uniform int mode = 0;
uniform vec3 col_a : source_color = vec3(0.5);
uniform vec3 col_b : source_color = vec3(0.3);
uniform float metal = 0.0;
uniform float rough = 0.8;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_k = 0.0;
uniform vec4 grid = vec4(1.0, 1.2, 0.55, 0.62);   // window cell w, h, window share w, h
uniform vec3 ext = vec3(1.0);                       // size of the block
uniform float lit = 0.5;
uniform vec3 lit_a : source_color = vec3(1.0, 0.8, 0.45);
uniform vec3 lit_b : source_color = vec3(1.0, 0.93, 0.75);
uniform vec3 lit_c : source_color = vec3(1.0, 0.7, 0.35);
uniform vec3 glass : source_color = vec3(0.05, 0.07, 0.11);
uniform float lit_k = 1.6;
uniform float seed = 0.0;
uniform float shop = 0.0;       // height of the shop floor, 0 = none
uniform float grime = 0.35;
varying vec3 op;
varying vec3 on;
varying vec3 wp;

float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n2(p) * 0.5 + n2(p * 2.1 + 7.0) * 0.27 + n2(p * 4.3 + 3.0) * 0.15 + n2(p * 8.7) * 0.08; }
float band(float x, float a, float b) { float w = fwidth(x) * 0.7 + 1e-5; return smoothstep(a - w, a + w, x) - smoothstep(b - w, b + w, x); }

void vertex() { op = VERTEX; on = NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 a = abs(on);
	vec2 uv; float face = 0.0; float wide = ext.x;
	if (a.y > a.x && a.y > a.z) { uv = op.xz; face = 2.0; }
	else if (a.z >= a.x) { uv = op.xy; }
	else { uv = op.zy; face = 1.0; wide = ext.z; }
	vec3 c = col_a; float r = rough, m = metal; vec3 e = glow * glow_k;
	float dirt = fbm(uv * 1.3 + seed * 3.7);
	if (mode == 1 || (mode == 2 && shop < 0.0)) {
	}
	if (mode == 1) {
		vec2 b = uv * vec2(2.2, 5.5); b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 f = fract(b);
		float mort = 1.0 - band(f.x, 0.06, 0.94) * band(f.y, 0.12, 0.88);
		c = mix(col_a * (0.8 + 0.4 * h1(floor(b))), col_b, mort * 0.5);
	} else if (mode == 2) {
		if (face > 1.5) { c = mix(col_b, vec3(0.18), 0.4) * (0.7 + 0.5 * fbm(uv * 3.0)); r = 0.95; }
		else {
			float v = uv.y - max(shop, 0.0);
			float cols = max(1.0, floor((wide - 0.3) / grid.x));
			float cw = (wide - 0.3) / cols;
			float u = (uv.x + wide * 0.5 - 0.15) / cw;
			float rows = max(1.0, floor((ext.y - max(shop, 0.0) - 0.35) / grid.y));
			float ch = (ext.y - max(shop, 0.0) - 0.35) / rows;
			float t = v / ch;
			vec2 cell = vec2(floor(u), floor(t)); vec2 f = vec2(fract(u), fract(t));
			float x0 = 0.5 - grid.z * 0.5, x1 = 0.5 + grid.z * 0.5, y0 = 0.5 - grid.w * 0.5, y1 = 0.5 + grid.w * 0.5;
			float ok = step(0.0, u) * step(u, cols) * step(0.0, t) * step(t, rows);
			float win = band(f.x, x0, x1) * band(f.y, y0, y1) * ok;
			float frame = band(f.x, x0 - 0.05, x1 + 0.05) * band(f.y, y0 - 0.05, y1 + 0.05) * ok - win;
			float sill = band(f.x, x0 - 0.08, x1 + 0.08) * band(f.y, y0 - 0.13, y0 - 0.04) * ok;
			c = mix(col_a, col_a * 0.72, smoothstep(0.45, 0.8, dirt) * grime * 1.6);
			c *= 1.0 - 0.22 * band(f.y, 0.97, 1.0) * ok;
			c = mix(c, col_b, clamp(sill + frame * 0.9, 0.0, 1.0));
			c *= 1.0 - 0.35 * band(f.y, y1 - 0.02, y1 + 0.10) * band(f.x, x0 - 0.08, x1 + 0.08) * ok;
			vec2 w = vec2((f.x - x0) / (x1 - x0), (f.y - y0) / (y1 - y0));
			float k = h1(cell + vec2(seed * 17.0 + face * 41.0, seed * 5.0));
			float on_ = step(k, lit);
			float k2 = h1(cell + vec2(seed * 3.0, 91.0 + face * 7.0));
			vec3 lc = k2 < 0.45 ? lit_a : (k2 < 0.8 ? lit_b : lit_c);
			float room = 0.55 + 0.45 * w.y;                                        // the lamp hangs from the ceiling
			room *= 1.0 - 0.55 * step(0.72, k2) * step(w.y, 0.38) * step(0.25, fract(w.x * 2.0 + k2 * 5.0));   // furniture, people
			room *= 1.0 - 0.5 * step(k2, 0.3) * step(0.62, w.y);                   // a blind half down
			float mull = 1.0 - 0.75 * band(w.x, 0.46, 0.54);
			vec3 g = mix(glass, glass * 2.6 + 0.02, smoothstep(0.2, 1.0, w.y + 0.25 * sin(cell.x * 3.1 + w.x * 2.0)));
			c = mix(c, mix(g, lc * 0.35, on_), win);
			r = mix(r, 0.18, win); m = mix(m, 0.35, win);
			e += lc * lit_k * room * mull * on_ * win * (0.55 + 0.6 * h1(cell + seed));
			if (shop > 0.0 && uv.y < shop) {
				float s = fract((uv.x + wide * 0.5) / 2.4);
				float sw = band(s, 0.08, 0.92) * band(uv.y / shop, 0.14, 0.72);
				float on2 = step(h1(vec2(floor((uv.x + wide * 0.5) / 2.4), seed * 9.0)), 0.72);
				c = mix(col_b * 0.6, glass, sw); r = mix(0.7, 0.2, sw);
				e += lit_b * lit_k * 1.1 * sw * on2 * (0.6 + 0.4 * uv.y / shop) * (1.0 - 0.6 * step(uv.y / shop, 0.36) * step(0.4, h1(vec2(floor(uv.x * 4.0), seed))));
			}
			c *= 0.72 + 0.28 * smoothstep(0.0, 2.2, uv.y);
		}
	} else if (mode == 3) {
		float under = smoothstep(0.1, -0.35, on.y);
		c = mix(col_a, col_b, under);
		vec2 p = op.xy * vec2(1.0 / max(grid.x, 0.05), 1.0 / max(grid.y, 0.05));
		if (face > 1.5) p = op.xz * vec2(1.0 / max(grid.x, 0.05), 1.0 / max(grid.y, 0.05));
		float ln = max(1.0 - band(fract(p.x), 0.05, 0.95), 1.0 - band(fract(p.y), 0.05, 0.95));
		c *= 1.0 - 0.32 * ln;
		c *= 0.86 + 0.28 * h1(floor(p) + seed);
		c = mix(c, c * 0.55, smoothstep(0.5, 0.85, fbm(vec2(op.x * 0.9, op.y * 3.0) + seed)) * grime);
		r = rough + 0.18 * h1(floor(p) + 5.0);
	} else if (mode == 4) {
		float row = fract((uv.x * grid.z + uv.y * grid.w) / grid.x);
		c = mix(col_b, col_a, band(row, 0.18, 0.82) * (0.75 + 0.5 * n2(uv * 2.5)));
		c *= 0.8 + 0.4 * fbm(uv * 0.12);
	} else if (mode == 5) { c = mix(col_a, col_b, fbm(uv * 0.35)); c *= 0.75 + 0.5 * n2(uv * 5.0); }
	else if (mode == 6) { c = col_a * (0.75 + 0.35 * fbm(uv * 0.8) + 0.12 * n2(uv * 9.0)); r = rough - 0.35 * grime * smoothstep(0.5, 0.75, fbm(uv * vec2(0.25, 0.09) + 4.0)); }
	else if (mode == 7) { float s = sin(uv.x * 6.2832 / grid.x); c = col_a * (0.78 + 0.22 * s); c = mix(c, col_b, smoothstep(0.55, 0.8, dirt) * grime); }
	else if (mode == 8) { vec2 b = uv * vec2(3.0, 4.0); if (face > 1.5) b = op.xz * vec2(3.0, 4.0); b.x += 0.5 * mod(floor(b.y), 2.0);
		c = col_a * (0.7 + 0.5 * h1(floor(b))) * (0.65 + 0.35 * fract(b.y)); }
	else if (mode == 9) { vec2 b = uv * vec2(0.9, 1.8); b.x += 0.5 * mod(floor(b.y), 2.0); vec2 f = fract(b);
		float j = 1.0 - band(f.x, 0.03, 0.97) * band(f.y, 0.05, 0.95); c = col_a * (0.86 + 0.2 * h1(floor(b))) * (1.0 - 0.3 * j);
		c = mix(c, c * 0.65, smoothstep(0.5, 0.85, dirt) * grime); }
	else if (mode == 10) { float s = fract(uv.x / grid.x); c = col_a * (0.72 + 0.4 * h1(vec2(floor(uv.x / grid.x), seed))) * (1.0 - 0.45 * (1.0 - band(s, 0.07, 0.93)));
		c *= 0.85 + 0.3 * n2(uv * vec2(8.0, 1.0)); }
	else { c *= 1.0 - grime * 0.6 * smoothstep(0.5, 0.85, dirt); }
	float d = length(wp.xz - (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz);
	float fog = clamp((d - cd_fog_near) / (cd_fog_far - cd_fog_near), 0.0, 1.0);
	fog = max(fog, cd_mist * clamp((d - cd_fog_near * 0.8) / 90.0, 0.0, 1.0) * exp(-max(wp.y, 0.0) * 0.12));
	ALBEDO = c * (1.0 - fog); ROUGHNESS = clamp(r, 0.05, 1.0); METALLIC = m * (1.0 - fog); SPECULAR = 0.4 * (1.0 - fog);
	EMISSION = e * cd_emit * (1.0 - fog * 0.85) + cd_fog.rgb * fog * cd_base;
}

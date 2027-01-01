extends RefCounted

## Moon Lander RELOADED: how the eight worlds are painted (owner 2026-12-30: "do another run on the graphics").
## PAINT = shader code shared by the ground (painted ONCE per map into a picture, `BAKE`) and by the far mountains
## (painted at home by tools/bake_moon_lander_far.gd into games/moon_lander/art/far_*.webp), so both match.
## Colours are stored as sqrt(colour / 2): eight bits are enough that way, and light may go past white.

const PAINT := """
uniform int world = 0;
uniform vec3 to_sun = vec3(-0.66, 0.58, 0.47);
uniform vec3 sun_col = vec3(1.0);
uniform float sun_e = 1.6;
uniform vec3 amb = vec3(0.2);        // light from the sky
uniform vec3 bounce = vec3(0.1);     // light thrown back by the ground
uniform vec3 haze = vec3(0.3);
uniform vec3 c1 = vec3(0.5);         // flat ground
uniform vec3 c2 = vec3(0.4);         // flat ground, second tone
uniform vec3 c3 = vec3(0.3);         // rock
uniform vec3 c4 = vec3(0.2);         // rock, second tone
uniform vec3 gl = vec3(1.0, 0.3, 0.0);
uniform float lake = -999.0;         // height of the lava / acid (-999: not known, the far pictures: painted pools)

float h31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fk(vec3 p, float fw, int o) {                  // soft lumps; fw = how much of p one dot covers: finer than that is left out
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < o; i++) {
		s += a * mix(vn(p), 0.5, smoothstep(0.35, 0.95, fw));
		p = p.yzx * 2.03 + 17.1;
		fw *= 2.03;
		a *= 0.5;
	}
	return s / (1.0 - a * 2.0);
}
float rk(vec3 p, float fw, int o) {                            // ridges: sharp crests, wide valleys
	float s = 0.0;
	float a = 0.5;
	float w = 1.0;
	for (int i = 0; i < o; i++) {
		float n = 1.0 - abs(vn(p) * 2.0 - 1.0);
		n = mix(n * n, 0.35, smoothstep(0.30, 0.80, fw));
		fw *= 2.07;
		s += a * n * w;
		w = clamp(n * 1.6, 0.0, 1.0);
		p = p.yzx * 2.07 + 11.7;
		a *= 0.5;
	}
	return s;
}
vec3 cells(vec2 p) {                                 // nearest, second nearest, which one
	vec2 g = floor(p);
	vec2 f = fract(p);
	vec3 r = vec3(9.0, 9.0, 0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float h = h21(g + o);
			vec2 c = o + vec2(h, fract(h * 57.31)) - f;
			float d = dot(c, c);
			if (d < r.x) { r = vec3(d, r.x, fract(h * 91.7)); }
			else if (d < r.y) { r.y = d; }
		}
	}
	return vec3(sqrt(r.xy), r.z);
}
float fb(vec3 p, int o) { return fk(p, 0.0, o); }
float rg(vec3 p, int o) { return rk(p, 0.0, o); }
float craters(vec2 p, float fw) {                              // bowls with a raised lip, three sizes
	float s = 0.0;
	float a = 1.0;
	for (int i = 0; i < 3; i++) {
		a *= smoothstep(0.30, 0.10, fw);
		fw *= 2.63;
		vec3 c = cells(p);
		float rad = 0.16 + 0.30 * c.z;
		float q = c.x / rad;
		s += a * rad * (q < 1.0 ? 1.7 * q * q - 1.35 : 0.35 * exp(-(q - 1.0) * 5.0)) * step(0.3, c.z);
		p = p * 2.63 + 5.3;
		a *= 0.42;
	}
	return s;
}
float ledge(float y) { y = fract(y); return smoothstep(0.1, 0.5, y) * smoothstep(1.0, 0.72, y); }
// the shape of the surface below what the mesh can show, in units
float micro(vec3 p, float flatness, float foot) {
	float rock = flatness > 0.99 ? 0.0 : rk(p * vec3(0.16, 0.09, 0.16), foot * 0.16, 5) * 3.4 + fk(p * 0.9, foot * 0.9, 3) * 0.5;
	if (world == 0) { return flatness < 0.01 ? rock * 0.75 : mix(rock * 0.75, craters(p.xz * 0.11, foot * 0.11) * 3.0 + fk(p * 0.35, foot * 0.35, 4) * 0.9, flatness); }
	if (world == 1) {
		float y = p.y * 0.42 + fk(p * 0.05, foot * 0.05, 3) * 3.0;
		float st = (ledge(y) * 0.9 + ledge(y * 2.7) * 0.35) * smoothstep(0.9, 0.25, foot);
		return flatness < 0.01 ? rock * 0.55 + st : mix(rock * 0.55 + st, fk(p * 0.35, foot * 0.35, 5) * 1.5 + sin(p.x * 2.6 + p.z * 1.3 + fk(p * 0.2, foot * 0.2, 2) * 14.0) * 0.055, flatness);
	}
	if (world == 2) { return flatness < 0.01 ? rk(p * vec3(0.20, 0.05, 0.20), foot * 0.20, 4) * 3.6 : mix(rk(p * vec3(0.20, 0.05, 0.20), foot * 0.20, 4) * 3.6, fk(p * vec3(0.16, 0.2, 0.3), foot * 0.16, 5) * 2.2, flatness); }
	if (world == 3) {
		vec3 c = cells(p.xz * 0.42 + fk(p * 0.1, foot * 0.1, 2));
		return flatness < 0.01 ? rock : mix(rock, fk(p * 0.45, foot * 0.45, 5) * 1.7 + smoothstep(0.0, 0.25, c.y - c.x) * 0.45, flatness);
	}
	if (world == 4) {
		float w = p.z * 1.5 + p.x * 0.55 + fk(p * 0.07, foot * 0.07, 3) * 16.0;
		float st = ledge(p.y * 0.36 + fk(p * 0.05, foot * 0.05, 2) * 2.0) * smoothstep(0.9, 0.25, foot);
		return flatness < 0.01 ? rock * 0.45 + st * 0.8 : mix(rock * 0.45 + st * 0.8, pow(0.5 + 0.5 * sin(w), 1.7) * 0.30 + fk(p * 0.12, foot * 0.12, 3) * 1.4, flatness);
	}
	if (world == 5) {
		vec3 c = cells(p.xz * 0.3 + p.y * 0.12);
		return flatness < 0.01 ? rock * 0.7 + (c.y - c.x) * 1.8 : mix(rock * 0.7 + (c.y - c.x) * 1.8, fk(p * 0.4, foot * 0.4, 4) * 1.4 + (c.y - c.x) * 0.9, flatness);
	}
	if (world == 6) {
		vec3 c = cells(p.xz * 0.36);
		return flatness < 0.01 ? rock * 0.8 : mix(rock * 0.8, fk(p * 0.3, foot * 0.3, 4) * 1.7 + (1.0 - smoothstep(0.0, 0.42, c.x)) * 0.8, flatness);
	}
	return flatness < 0.01 ? rock * 1.15 : mix(rock * 1.15, fk(p * 0.4, foot * 0.4, 5) * 1.8 + rk(p * 0.2, foot * 0.2, 3) * 1.2, flatness);
}
// colour of the surface; low = 0 high up .. 1 in the deepest places; glow = what shines by itself (0..1)
vec3 paint(vec3 p, float foot, float flatness, float m, float low, out float glow) {
	glow = 0.0;
	float big = fk(p * 0.035 + 3.0, foot * 0.035, 4);
	float mid = fk(p * 0.21 + 9.0, foot * 0.21, 4);
	float fine = fk(p * 1.7, foot * 1.7, 3);
	vec3 flat_ = mix(c1, c2, smoothstep(0.32, 0.68, big * 0.6 + mid * 0.4));
	vec3 rock = mix(c3, c4, smoothstep(0.3, 0.7, mid));
	if (world == 1 || world == 4) {                 // layers of stone, light and dark
		float y = p.y * (world == 1 ? 0.21 : 0.17) + fk(p * 0.05, foot * 0.05, 3) * 1.6;
		float a = vn(vec3(floor(y * 3.0) * 7.13, 1.0, 2.0));
		float b = vn(vec3(floor(y * 3.0 + 1.0) * 7.13, 1.0, 2.0));
		rock = mix(c4, c3, mix(a, b, smoothstep(0.6, 1.0, fract(y * 3.0)))) * (0.82 + 0.36 * mid);
	} else if (world == 2) {
		rock = mix(c4, c3, clamp(mid * 0.6 + vn(vec3(p.x * 0.1, p.y * 0.7, p.z * 0.1)) * 0.5, 0.0, 1.0));
	}
	float cover = smoothstep(0.42, 0.74, flatness + (mid - 0.5) * 0.35);
	vec3 col = mix(rock, flat_, cover) * (0.80 + 0.40 * fine);
	if (world == 3) {
		float pool = step(lake, -900.0) * smoothstep(0.90, 0.97, low + (big - 0.5) * 0.55) * smoothstep(0.55, 0.8, flatness);
		vec3 c = cells(p.xz * 0.20 + mid * 0.5);
		float seam = smoothstep(0.09, 0.0, c.y - c.x) * smoothstep(0.62, 0.86, low + (big - 0.5) * 1.1) * smoothstep(0.5, 0.8, flatness);
		// what shines burns (owner 2026-12-31): on dry rock only the cracks right at the shore, and far behind
		if (lake > -900.0) { seam *= max(smoothstep(3.2, 0.4, p.y - lake) * 0.7, smoothstep(-34.0, -50.0, p.z) * 0.30); }
		glow = clamp(pool * (0.55 + 0.45 * smoothstep(0.35, 0.65, mid)) + seam, 0.0, 1.0);
		col = mix(col, vec3(0.02), glow * 0.9);
	} else if (world == 5) {
		float v = smoothstep(0.030, 0.0, abs(big - 0.5 + (mid - 0.5) * 0.16));
		glow = v * (0.35 + 0.65 * smoothstep(0.3, 0.6, fine));
	} else if (world == 6) {
		glow = step(lake, -900.0) * smoothstep(0.62, 0.80, low + (big - 0.5) * 0.9) * smoothstep(0.7, 0.92, flatness);
		vec3 c = cells(p.xz * 0.36);
		col = mix(col, c4 * 1.6, smoothstep(0.42, 0.1, c.x) * cover * 0.55 * step(0.45, c.z));
		col = mix(col, gl * 0.10, glow);
	} else if (world == 7) {
		float wet = smoothstep(0.55, 0.85, low + (big - 0.5) * 0.8) * smoothstep(0.8, 0.95, flatness);
		col = mix(col, haze * 0.75, wet * 0.8);
	}
	return col;
}
vec3 lit(vec3 col, vec3 n, float sun, float ao) {
	float l = max(dot(n, to_sun), 0.0);
	vec3 li = sun_col * sun_e * l * sun + amb * (0.55 + 0.45 * n.y) * ao + bounce * (0.5 - 0.5 * n.y) * ao;
	return col * li;
}
vec4 pack(vec3 c, float a) { return vec4(max(sqrt(clamp(c * 0.5, 0.0, 1.0)), 0.008), a); }
"""

## The ground of one map. `pos` = which place (x, y, z) every spot of the picture belongs to: across = the mesh's columns, down =
## the way along the surface, so a cliff gets as many dots as the plain; UV as on the mesh.
const BAKE := """
shader_type canvas_item;
render_mode blend_disabled;
uniform sampler2D pos : filter_linear, repeat_disable;
uniform sampler2D high : filter_linear, repeat_disable;        // heights, columns by rows of the mesh
uniform sampler2D row_of : filter_linear, repeat_disable;      // z -> v
uniform sampler2D col_at : filter_linear, repeat_disable;      // across the picture -> which column of the mesh: cliffs get more dots than plains
uniform vec2 grid = vec2(245.0, 38.0);
uniform float extra = 34.0;
uniform float wide = 211.0;
uniform float low_y = 0.0;
uniform float high_y = 60.0;
uniform vec4 pads[4];              // x from, x to, height, where its base stands
uniform int pad_n = 0;
uniform vec3 rim = vec3(1.0);
uniform vec2 dot_ = vec2(0.001);      // one dot of the picture
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);      // which tile of the picture this is
//PAINT
float col_of(float x) {
	float i;
	if (x < 0.0) { i = extra - log(1.0 - x * 0.075 / 1.29) / log(1.075); }
	else if (x > wide) { i = grid.x - 1.0 - extra + log(1.0 + (x - wide) * 0.075 / 1.29) / log(1.075); }
	else { i = extra + x / 1.2; }
	return (i + 0.5) / grid.x;
}
float height(vec2 xz) { return texture(high, vec2(col_of(xz.x), texture(row_of, vec2((xz.y + 190.0) / 290.0, 0.5)).r)).r; }
vec2 mesh(vec2 uv) { return vec2(texture(col_at, vec2(uv.x, 0.5)).r, uv.y); }
void fragment() {
	vec2 pic = part.xy + UV * part.zw;
	vec2 uv = mesh(pic);
	vec3 p = texture(pos, uv).xyz;
	vec2 s = 1.0 / vec2(textureSize(pos, 0));
	vec3 du = texture(pos, uv + vec2(s.x, 0.0)).xyz - texture(pos, uv - vec2(s.x, 0.0)).xyz;
	vec3 dv = texture(pos, uv - vec2(0.0, s.y)).xyz - texture(pos, uv + vec2(0.0, s.y)).xyz;
	vec3 n = normalize(cross(dv, du));
	if (n.y < 0.0) { n = -n; }
	float flatness = smoothstep(0.50, 0.86, n.y);
	float far = smoothstep(-8.0, -170.0, p.z);
	// how the surface leans: its height here and at the next dot to the right and below
	vec3 px = texture(pos, mesh(pic + vec2(dot_.x, 0.0))).xyz - p;
	vec3 py = texture(pos, mesh(pic + vec2(0.0, dot_.y))).xyz - p;
	float foot = max(length(px), length(py));
	float m = micro(p, flatness, foot);
	vec3 ax = cross(py, n);
	vec3 ay = cross(n, px);
	float det = dot(px, ax);
	vec3 g = sign(det) * ((micro(p + px, flatness, foot) - m) * ax + (micro(p + py, flatness, foot) - m) * ay) / max(abs(det), 0.00001);
	g *= min(1.0, 2.2 / max(length(g), 0.001));
	vec3 nn = normalize(n - g * 0.80);
	// shadow of the land: a walk towards the sun
	float sun = 1.0;
	float t = 0.6;
	vec3 o = p + n * 0.35;
	for (int i = 0; i < 18; i++) {
		vec3 q = o + to_sun * t;
		float over = q.y - height(q.xz);
		sun = min(sun, 0.5 + 0.5 * over / (0.055 * t + 0.30));
		if (sun < 0.0 || q.y > high_y + 4.0) { break; }
		t *= 1.34;
		t += 0.30;
	}
	sun = smoothstep(0.0, 1.0, clamp(sun, 0.0, 1.0));
	// hollows see less sky
	float ao = 0.0;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472 + 0.3;
		float far_ = (i & 1) == 0 ? 2.2 : 7.0;
		ao += clamp((height(p.xz + vec2(cos(a), sin(a)) * far_) - p.y) / far_, 0.0, 1.6);
	}
	ao = exp(-ao * 0.29);
	float cave = clamp(0.62 + 0.38 * smoothstep(0.1, 1.5, m), 0.0, 1.0);
	for (int i = 0; i < pad_n; i++) {                 // pads and buildings stand on it, they do not float
		vec4 d = pads[i];
		if (abs(p.y - d.z) < 3.0) {
			vec2 q = max(vec2(d.x + 0.5 - p.x, p.x - d.y - 1.4), 0.0);
			float z = max(p.z - 2.6, -p.z - 3.9);
			float k = smoothstep(1.7, 0.0, length(vec2(q.x + q.y, max(z, 0.0))));
			float b = smoothstep(1.35, 0.55, length((p.xz - vec2(d.w + 0.9, -10.2)) / vec2(5.2, 3.1)));
			sun *= 1.0 - 0.85 * max(k, b);
			ao *= 1.0 - 0.45 * max(k, b);
		}
	}
	float low = clamp(1.0 - (p.y - low_y) / max(14.0, (high_y - low_y) * 0.55), 0.0, 1.0);
	float glow;
	vec3 alb = paint(p, foot, flatness, m, low, glow);
	vec3 c = lit(alb, nn, sun, ao * cave);
	// the line you fly over: its lip catches the light
	float line = smoothstep(3.6, 2.2, abs(p.z)) * smoothstep(0.35, 0.8, n.y);
	c += rim * alb * line * (0.10 + 0.22 * sun);
	if (lake > -900.0) {                              // lava and acid light their banks from below
		float up = max(p.y - lake, 0.0);
		float near = exp(-up / 3.2) * 1.5 + exp(-up / 13.0) * 0.40;
		c += gl * (alb + 0.015) * near * (0.55 + 0.45 * max(dot(nn, vec3(0.0, -0.35, 0.94)), 0.0) + 0.35 * abs(nn.x)) * (world == 3 ? 1.15 : 0.9) * cave;
		c *= mix(1.0, 0.30, smoothstep(0.55, 0.0, up) * (world == 3 ? 1.0 : 0.6));      // scorched / wet at the edge
	}
	c *= 1.0 - 0.45 * smoothstep(14.0, 70.0, p.z);                                                 // the front frames the picture
	// mist lies in the deep places behind the flight line (not on the airless Moon)
	float mist = smoothstep(-5.0, -44.0, p.z) * smoothstep(low_y + 30.0, low_y - 6.0, p.y) * (world == 0 ? 0.10 : 0.42);
	c = mix(c, haze * 1.1, mist * (1.0 - far));
	c = mix(c, haze, far * 0.80);
	COLOR = pack(c, glow * (1.0 - far * 0.6));
}
"""

## The ground on screen: the painted picture, a little grain close up, moving light, the lander's shadow and its engine.
const GROUND := """
shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
uniform sampler2D pic : filter_linear, repeat_disable;
uniform sampler2D det : repeat_enable, filter_linear_mipmap;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 c_glow_ : source_color;
uniform vec3 plain_ : source_color = vec3(0.3);
uniform float size = 9.0;
uniform float grain = 0.5;
uniform int glow = 0;
uniform vec4 under = vec4(0.0, -999.0, 0.0, 0.0);      // the lander's shadow: x, feet height, how dark, engine light
uniform vec3 burn_ : source_color = vec3(1.0, 0.6, 0.3);
uniform float flash = 0.0;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec4 t = texture(pic, UV);
	vec3 c_glow = c_glow_;
	vec3 burn = burn_;
	vec3 plain = plain_;
	if (OUTPUT_IS_SRGB) {          // (the web renderer hands colours over as they are and shows them as they come)
		c_glow = pow(c_glow, vec3(2.2));
		burn = pow(burn, vec3(2.2));
		plain = pow(plain, vec3(2.2));
	}
	vec3 col = dot(t.rgb, vec3(1.0)) < 0.004 ? plain : t.rgb * t.rgb * 2.0;      // (not painted yet: a plain tone for a few frames)
	float near = smoothstep(-70.0, -4.0, wp.z);
	// close-up grain: laid on from above, from the front, or from the side on walls that look sideways (else it smears)
	float top = smoothstep(0.60, 0.70, UV2.x);
	vec2 face = mix(mix(wp.xy, wp.zy, smoothstep(0.60, 0.72, UV2.y)), wp.xz, top);
	vec3 d = texture(det, face / size).rgb;
	vec3 d2 = texture(det, face.yx / (size * 0.23) + 0.4).rgb;
	col *= 1.0 + near * grain * mix(1.35, 1.0, top) * ((d.r - 0.5) * -1.0 + (d.g - 0.5) * 0.7 + (d.b - 0.5) * 0.5 + (d2.r - 0.5) * -2.2 + (d2.g - 0.5) * 1.6 + (d2.b - 0.5) * 0.5);
	vec3 light = vec3(0.0);
	if (glow == 1) {
		float f = texture(fbm, wp.xz / 26.0 + vec2(TIME * 0.010, TIME * 0.016)).r;
		light = mix(c_glow * 0.55, vec3(1.25, 0.55, 0.12), smoothstep(0.34, 0.74, f)) * t.a;
	} else if (glow == 2) {
		light = c_glow * t.a * (0.75 + 0.45 * sin(TIME * 0.9 + wp.x * 0.12));
	} else if (glow == 3) {
		light = c_glow * t.a * (0.30 + 0.75 * texture(fbm, wp.xz / 18.0 + TIME * vec2(0.010, 0.014)).r);
	}
	vec2 fo = vec2(wp.x - under.x, (wp.z + 0.4) * 1.3);
	float drop = under.y - wp.y;
	float blob = smoothstep(2.6 + drop * 0.05, 0.6, length(fo)) * smoothstep(-1.5, 0.2, drop) * smoothstep(60.0, 0.0, drop);
	col *= 1.0 - under.z * blob;
	float dd = dot(vec3(fo, drop * 0.8), vec3(fo, drop * 0.8));
	col += burn * (col * 5.0 + 0.10) * under.w * 3.4 / (6.0 + dd);
	ALBEDO = col * (1.0 + flash * 1.6) + light;
	if (OUTPUT_IS_SRGB) { ALBEDO = pow(ALBEDO, vec3(1.0 / 2.2)); }
}
"""

## Lava and acid: one flat, moving surface. UV2.x = how deep the ground lies under it (below 0: dry, only the shore's edge).
const LAKE := """
shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 haze_ : source_color;
uniform vec3 sky_ : source_color;
uniform bool acid = false;
uniform vec4 under = vec4(0.0, -999.0, 0.0, 0.0);
uniform float flash = 0.0;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec3 haze = haze_;
	vec3 sky = sky_;
	if (OUTPUT_IS_SRGB) {
		haze = pow(haze, vec3(2.2));
		sky = pow(sky, vec3(2.2));
	}
	vec2 p = wp.xz * vec2(1.0, 1.5);                 // (seen from low down: a little stretched away from you)
	float slow = texture(fbm, p / 88.0 + TIME * vec2(0.0021, 0.0014)).r;
	float far = smoothstep(-8.0, -170.0, wp.z);
	float shore = smoothstep(1.7, 0.0, UV2.x);
	vec3 col;
	if (acid) {
		vec2 q = p / 30.0 + slow * 0.30;
		float a = texture(fbm, q + TIME * vec2(0.010, 0.004)).r;
		float b = texture(fbm, q * 2.7 - TIME * vec2(0.006, 0.013)).r;
		float veil = smoothstep(0.32, 0.80, a * 0.6 + b * 0.4);
		col = mix(vec3(0.012, 0.055, 0.010), vec3(0.07, 0.27, 0.015), veil);
		col += vec3(0.30, 0.95, 0.06) * pow(smoothstep(0.50, 0.78, a), 2.0) * 0.55;
		float glint = smoothstep(0.42, 0.86, texture(fbm, wp.xz * vec2(0.022, 0.085) + TIME * vec2(0.010, 0.022)).r);
		col += sky * (0.08 + 0.26 * glint);              // the sky mirrored in flat streaks
		vec3 c = texture(cells, p / 13.0 + slow * 0.4).rgb;
		float foam = smoothstep(0.42, 0.10, c.b) * smoothstep(0.25, 0.9, shore + (b - 0.5) * 0.9);
		col += vec3(0.55, 0.95, 0.25) * foam * 0.65 + vec3(0.35, 0.9, 0.08) * shore * 0.30;
	} else {
		vec2 q = p / 46.0 + vec2(slow, -slow) * 0.35 + TIME * vec2(0.0045, 0.0016);
		float c1 = texture(cells, q).b;
		float c2 = texture(cells, q * 2.6 + 0.37).b;
		float n = texture(fbm, q * 3.1).r;
		float open = smoothstep(0.56, 0.74, texture(fbm, p / 120.0 - TIME * vec2(0.0030, 0.0012)).r + (n - 0.5) * 0.25);      // where the crust has torn open
		float heat = smoothstep(0.27, 0.03, c1) + smoothstep(0.20, 0.02, c2) * 0.34 * (0.3 + slow);
		heat = max(heat, open * (0.62 + 0.55 * n));
		heat = clamp(max(heat, shore * (0.62 + 0.5 * n)), 0.0, 1.0);
		heat *= 0.88 + 0.12 * sin(TIME * 0.8 + slow * 30.0);
		vec3 crust = vec3(0.030, 0.017, 0.016) * (0.45 + 1.3 * n) + vec3(0.16, 0.012, 0.0) * smoothstep(0.30, 0.62, slow);
		vec3 fire = mix(vec3(0.42, 0.022, 0.0), vec3(1.25, 0.24, 0.012), smoothstep(0.12, 0.55, heat));
		fire = mix(fire, vec3(1.75, 0.92, 0.20), smoothstep(0.66, 1.05, heat));
		col = mix(crust, fire, smoothstep(0.06, 0.42, heat));
	}
	col *= 1.0 - 0.42 * smoothstep(14.0, 78.0, wp.z);
	float drop = max(under.y - wp.y, 0.0);                  // the lander's shadow, or its fire mirrored
	float blob = smoothstep(3.4 + drop * 0.06, 0.6, length(vec2(wp.x - under.x, (wp.z + 0.4) * 1.3))) * smoothstep(55.0, 0.0, drop);
	col *= 1.0 - 0.6 * under.z * blob;
	col += vec3(1.0, 0.6, 0.25) * under.w * blob * 0.35;
	col = mix(col, haze, far * 0.72);
	ALBEDO = col * (1.0 + flash);
	if (OUTPUT_IS_SRGB) { ALBEDO = pow(ALBEDO, vec3(1.0 / 2.2)); }
}
"""

## Boulders and landmarks: their own sun, haze with distance, corner alpha = shines by itself.
const PROP := """
shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 to_sun = vec3(-0.66, 0.58, 0.47);
uniform vec3 sun_col = vec3(1.0);
uniform vec3 amb = vec3(0.2);
uniform vec3 haze = vec3(0.3);
uniform vec3 gl = vec3(1.0);
uniform float gloss = 0.0;
uniform float grain = 0.9;
uniform float flash = 0.0;
varying vec3 wn;
varying vec3 wp;
varying float foot;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	foot = smoothstep(-0.1, 0.45, VERTEX.y);
}
void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) { n = -n; }
	float g = texture(fbm, (abs(n.y) > 0.6 ? wp.xz : wp.xy) * 0.11).r;
	vec3 col = pow(COLOR.rgb, vec3(2.2)) * 0.64 * (1.0 + (g - 0.5) * grain);
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, COLOR.a < 0.99 ? 1.0 : 0.68);      // plain stone is quieter than what shines
	float l = max(dot(n, to_sun), 0.0);
	vec3 c = col * (sun_col * l * mix(0.55, 1.0, foot) + amb * (0.85 + 0.4 * n.y) * mix(0.6, 1.0, foot));
	vec3 eye = normalize(vec3(0.0, 0.12, 1.0));
	vec3 h = normalize(to_sun + eye);
	c += mix(sun_col, col * 3.0, 0.65) * gloss * (pow(max(dot(n, h), 0.0), 40.0) + 0.12 * pow(1.0 - abs(dot(n, eye)), 3.0));
	c += gl * (1.0 - COLOR.a) * (0.55 + 0.45 * foot);
	float top = max(c.r, max(c.g, c.b));
	c *= top > 0.5 ? (0.5 + 0.4 * (1.0 - exp((0.5 - top) / 0.4))) / top : 1.0;               // bright faces keep their colour
	float far = smoothstep(-8.0, -170.0, wp.z);
	ALBEDO = mix(c * (1.0 + flash * 1.6), haze, far * 0.80);
	if (OUTPUT_IS_SRGB) { ALBEDO = pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.2)); }
}
"""

## The far mountains: the picture made at home, tinted by nothing, a breath of light when it flashes.
const RANGE := """
shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled, depth_draw_never;
uniform sampler2D pic : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 foot : source_color = vec3(0.3);
uniform float air = 0.0;               // more haze than the picture has
uniform float flash = 0.0;
void fragment() {
	vec2 u = vec2(UV.x, UV.y * 2.0);
	// below its foot only the foothills go on, back and forth and from another part of the picture, behind a bank of mist
	float k = max(u.y - 1.0, 0.0) / 0.20;
	float v = 1.0 - 0.20 * abs(mod(k + 1.0, 2.0) - 1.0);
	vec4 t = textureLod(pic, u.y < 1.0 ? u : vec2(1.0 - abs(0.63 - u.x), v), 0.0);
	float mist = max(0.94 * smoothstep(0.24, 0.02, abs(u.y - 1.0)), 0.94 * smoothstep(1.0, 1.45, u.y));
	vec3 c = mix(t.rgb, foot, max(air * (0.75 + 0.5 * min(u.y, 1.0)), mist));
	ALBEDO = c * (1.0 + flash * 1.4);
	ALPHA = u.y > 0.99 ? 1.0 : t.a;
}
"""

static var _code := {}

static func shader(which: String) -> Shader:
	if not _code.has(which):
		var s := Shader.new()
		s.code = {"bake": BAKE, "ground": GROUND, "lake": LAKE, "prop": PROP, "range": RANGE}[which].replace("//PAINT", PAINT)
		_code[which] = s
	return _code[which]

static func to_sun(look: Dictionary) -> Vector3:
	var a: Array = look.at            # [from the left (degrees), how high (degrees)]
	var up := deg_to_rad(a[1])
	var side := deg_to_rad(a[0])
	return Vector3(-sin(side) * cos(up), sin(up), cos(side) * cos(up))

## The world's colours into a painting shader.
static func colours(m: ShaderMaterial, look: Dictionary, world: int) -> void:
	m.set_shader_parameter("world", world)
	m.set_shader_parameter("to_sun", to_sun(look))
	m.set_shader_parameter("sun_e", look.e)
	for k in [["sun_col", "sun"], ["amb", "amb"], ["bounce", "bounce"], ["haze", "haze"], ["c1", "c1"], ["c2", "c2"], ["c3", "c3"], ["c4", "c4"], ["gl", "gcol"], ["rim", "rim"]]:
		m.set_shader_parameter(k[0], Color(look[k[1]]).srgb_to_linear())      # (canvas shaders do not turn colours linear by themselves)

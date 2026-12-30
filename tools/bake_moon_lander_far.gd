extends SceneTree

## Moon Lander RELOADED's far mountains, one wide see-through picture per world, made here in code (self-made, no outside art):
## a landscape of heights is walked ray by ray, with shadows, painted by the same code as the ground (moon_lander_paint.gd).
##   godot --path . --rendering-method forward_plus --audio-driver Dummy --script res://tools/bake_moon_lander_far.gd -- <out_dir> [world ...]
## Then `hub.py import` once. Drawn in narrow strips so a small graphics chip never hangs.

const Land := preload("res://scripts/games/moon_lander/moon_lander_land.gd")
const Paint := preload("res://scripts/games/moon_lander/moon_lander_paint.gd")
const W := 3072
const H := 614
const STRIPS := 48
const DOWN := 4

const FAR := """
shader_type canvas_item;
render_mode blend_disabled;
uniform vec2 from;
uniform vec2 span;
uniform float thick = 1.0;                // the air
//PAINT
float land(vec2 q) {                      // q.x along the picture, q.y away from us (0..420)
	vec3 p = vec3(q.x, 0.0, q.y);
	float deep = smoothstep(10.0, 330.0, q.y);
	float base = fb(p * 0.018 + 5.0, 4);
	float h = 0.0;
	if (world == 0) {                      // old round highlands with ring walls
		h = pow(fb(p * 0.0105 + 2.0, 4), 1.7) * 150.0 + rg(p * 0.014, 3) * 15.0 + fb(p * 0.12, 3) * 2.5;
		h += craters(q * 0.016, 0.0) * 15.0;
	} else if (world == 1) {               // table mountains on slopes of rubble
		float t = fb(p * 0.0135 + 31.0, 5) + 0.05 * (fb(p * 0.09, 3) - 0.5);
		float m = smoothstep(0.50, 0.535, t) * 0.55 + smoothstep(0.585, 0.61, t) * 0.45;
		h = base * 24.0 + smoothstep(0.38, 0.51, t) * 15.0 + m * 48.0 + fb(p * 0.1, 3) * 3.0;
	} else if (world == 2) {               // sharp white peaks
		vec3 w = p + (fb(p * 0.02, 3) - 0.5) * 26.0;
		h = rg(w * 0.0125 + 4.0, 7) * 92.0 + rg(w * 0.05, 4) * 6.0;
	} else if (world == 3) {               // a plain of ash, two great volcanoes
		h = rg(p * 0.016 + 8.0, 6) * 40.0;
		for (int i = 0; i < 4; i++) {
			vec2 c = vec2(75.0 + float(i) * 165.0, 210.0 + 70.0 * sin(float(i) * 2.4));
			float top = 78.0 + 16.0 * sin(float(i) * 1.7);
			vec2 dq = q - c;
			float a = atan(dq.y, dq.x);
			float d = length(dq) * (1.0 + 0.10 * (vn(vec3(cos(a) * 3.0, sin(a) * 3.0, float(i) * 9.0)) - 0.5));
			float cone = top * exp(-d / 38.0) * 1.45 - 6.0;
			cone = min(cone, top * 0.88 - 9.0 * smoothstep(13.0, 6.0, d));
			cone += (rg(vec3(cos(a) * 4.0, sin(a) * 4.0, d * 0.01), 3) - 0.4) * 9.0 * smoothstep(8.0, 30.0, d) * smoothstep(110.0, 50.0, d);
			h = max(h, cone);
		}
	} else if (world == 4) {               // dunes, a few lonely towers of stone
		float a = q.y * 0.052 + q.x * 0.018 + (fb(p * 0.012, 4) - 0.5) * 9.0;
		float s = fract(a);
		float dune = s < 0.72 ? smoothstep(0.0, 0.72, s) : 1.0 - smoothstep(0.72, 1.0, s);
		h = dune * (14.0 + 26.0 * base) + base * 40.0;
		float t = fb(p * 0.021 + 77.0, 4);
		h = max(h, smoothstep(0.715, 0.735, t) * (62.0 + 20.0 * vn(p * 0.02)) + fb(p * 0.2, 3) * 4.0);
	} else if (world == 5) {               // forests of crystal, each prism cut off at a slant
		vec2 g = q * 0.062 + (fb(p * 0.02, 2) - 0.5) * 1.5;
		vec3 c = cells(g);
		float grove = smoothstep(0.42, 0.68, fb(p * 0.011 + 3.0, 4));
		float tall = pow(c.z, 2.2) * 108.0 * grove;
		h = max(base * 26.0, tall * (1.0 - 0.55 * c.x) * smoothstep(0.02, 0.09, c.y - c.x));
		h += rg(p * 0.02, 4) * 14.0;
	} else if (world == 6) {               // bulging hills, lakes between them
		float b1 = 1.0 - abs(vn(p * 0.021 + 3.0) * 2.0 - 1.0);
		float b2 = 1.0 - abs(vn(p * 0.052 + 9.0) * 2.0 - 1.0);
		h = (1.0 - b1 * b1) * 58.0 * smoothstep(0.35, 0.65, fb(p * 0.012, 3) + 0.12) + (1.0 - b2 * b2) * 13.0 + base * 12.0;
		vec3 c = cells(q * 0.036);         // domes on stalks of rock
		h = max(h, step(0.80, c.z) * (sqrt(max(0.0, 1.0 - pow(c.x / 0.33, 2.0))) * 16.0 + 48.0 + 26.0 * fract(c.z * 7.0)) * step(c.x, 0.33));
	} else {                               // black cliffs, torn
		vec3 w = p + (fb(p * 0.03, 3) - 0.5) * 30.0;
		float t = rg(w * 0.0135 + 6.0, 6);
		h = t * 62.0 + smoothstep(0.42, 0.50, t) * 30.0 + rg(p * 0.06, 4) * 7.0;
	}
	return h * (0.22 + 0.78 * deep) - 4.0;
}
void fragment() {
	vec2 at = from + UV * span;                   // x in units, y from the top (0..1 of the picture)
	float up = (1.0 - at.y) * 128.0;
	vec3 o = vec3(at.x, up + 14.0, 0.0);
	vec3 d = normalize(vec3(0.0, -0.10, 1.0));
	float t = 4.0;
	float prev = t;
	bool hit = false;
	for (int i = 0; i < 260; i++) {
		vec3 q = o + d * t;
		float over = q.y - land(q.xz);
		if (over < 0.0) { hit = true; break; }
		prev = t;
		t += clamp(over * 0.24, 0.32 + t * 0.0006, 4.0);
		if (t > 415.0) { break; }
	}
	if (!hit) { COLOR = vec4(haze, 0.0); }
	else {
		for (int i = 0; i < 9; i++) {
			float m = (prev + t) * 0.5;
			vec3 q = o + d * m;
			if (q.y < land(q.xz)) { t = m; } else { prev = m; }
		}
		vec3 q = o + d * t;
		float e = 0.35 + t * 0.0012;
		float h0 = land(q.xz);
		vec3 n = normalize(vec3(land(q.xz - vec2(e, 0)) - land(q.xz + vec2(e, 0)), 2.0 * e, land(q.xz - vec2(0, e)) - land(q.xz + vec2(0, e))));
		vec3 L = vec3(to_sun.x, to_sun.y, -to_sun.z);      // here z runs away from us
		float sun = 1.0;
		float s = 1.2;
		for (int i = 0; i < 34; i++) {
			vec3 k = q + n * 0.5 + L * s;
			sun = min(sun, 0.5 + 0.5 * (k.y - land(k.xz)) / (0.05 * s + 0.2));
			s *= 1.16;
			if (sun < 0.0) { break; }
		}
		sun = smoothstep(0.0, 1.0, clamp(sun, 0.0, 1.0));
		float ao = 0.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854;
			vec2 r = vec2(cos(a), sin(a));
			ao += clamp((land(q.xz + r * 5.0) - h0) / 5.0, 0.0, 1.5) + clamp((land(q.xz + r * 16.0) - h0) / 16.0, 0.0, 1.5);
		}
		ao = exp(-ao * 0.13);
		float flatness = smoothstep(0.50, 0.86, n.y);
		vec3 sp = vec3(q.x, q.y, -q.z);
		float me = 0.5;
		float foot = 0.18 + t * 0.0006;
		float m = micro(sp, flatness, foot);
		vec3 g = (vec3(micro(sp + vec3(me, 0, 0), flatness, foot), micro(sp + vec3(0, me, 0), flatness, foot), micro(sp - vec3(0, 0, me), flatness, foot)) - m) / me;
		g -= n * dot(g, n);
		n = normalize(n - g * 0.55);
		float glow;
		float low = clamp(1.0 - h0 / 34.0, 0.0, 1.0);
		vec3 alb = paint(sp, foot, flatness, m, low * 0.86, glow);
		float l = max(dot(n, L), 0.0);
		vec3 c = alb * (sun_col * sun_e * l * sun + amb * (0.55 + 0.45 * n.y) * ao);
		if (world == 3) {                          // fire in the craters and rivers of it down the sides
			for (int i = 0; i < 4; i++) {
				vec2 v = vec2(75.0 + float(i) * 165.0, 210.0 + 70.0 * sin(float(i) * 2.4));
				vec2 dq = q.xz - v;
				float r = length(dq);
				float a = atan(dq.x, -dq.y);
				float run = smoothstep(0.075, 0.02, abs(a - 0.35 * sin(float(i) * 5.0) - (vn(vec3(r * 0.09, float(i) * 7.0, 1.0)) - 0.5) * 1.1)) * smoothstep(66.0, 16.0, r);
				run = max(run, 0.8 * smoothstep(0.05, 0.015, abs(a + 0.7 - (vn(vec3(r * 0.11, float(i) * 3.0, 5.0)) - 0.5) * 0.9)) * smoothstep(46.0, 14.0, r));
				glow = max(glow, max(run, smoothstep(14.0, 9.0, r)));
				c += gl * alb * 5.0 * exp(-r / 16.0);
			}
			c += gl * glow * 2.2 + vec3(0.9, 0.6, 0.15) * glow * glow;
		} else if (world == 5) {
			vec3 k = cells(q.xz * 0.062 + (fb(vec3(q.x, 0.0, q.z) * 0.02, 2) - 0.5) * 1.5);
			vec3 tint = fract(k.z * 13.0) < 0.5 ? vec3(0.10, 0.62, 0.95) : vec3(0.85, 0.14, 0.75);
			float cr = smoothstep(24.0, 60.0, h0);
			c = mix(c, tint * (0.25 + 1.3 * l * sun + 0.5 * pow(n.y, 2.0)) + 0.25 * tint * smoothstep(20.0, 90.0, q.y), cr * 0.85);
			c += gl * glow * 0.8 * (1.0 - cr);
		} else if (world == 6) {
			c += gl * glow * 0.7;
		}
		// air: thicker far away and down in the valleys
		float air = 1.0 - exp((-t * 0.0021 - max(0.0, 1.0 - q.y / 46.0) * t * 0.0040) * thick);
		c = mix(c, haze * (1.0 + 0.25 * smoothstep(100.0, 400.0, t)), clamp(air + 0.08, 0.0, 0.93));
		COLOR = vec4(pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0);
	}
}
"""

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(200, 200)
	var small := a.has("small")
	var k := 0.5 if small else (1.5 if a.has("fine") else 1.0)           # fine: drawn finer, then shrunk (slow)
	var sh := Shader.new()
	sh.code = FAR.replace("//PAINT", Paint.PAINT)
	for w in 8:
		if (a.size() > 2 or (a.size() == 2 and a[1].is_valid_int())) and not a.has(str(w)):
			continue
		var img := Image.create(int(W * k), int(H * k / DOWN / 2.0) * DOWN * 2, false, Image.FORMAT_RGBA8)
		var wide := img.get_width() / STRIPS
		var port := SubViewport.new()
		port.size = Vector2i(wide, img.get_height() / DOWN)
		port.disable_3d = true
		port.transparent_bg = true
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var r := ColorRect.new()
		r.size = Vector2(port.size)
		var m := ShaderMaterial.new()
		m.shader = sh
		Paint.colours(m, Land.LOOK[w], w)
		m.set_shader_parameter("thick", [0.6, 0.9, 0.55, 0.75, 0.8, 0.8, 0.9, 1.0][w])
		r.material = m
		port.add_child(r)
		root.add_child(port)
		var t0 := Time.get_ticks_msec()
		for j in STRIPS * DOWN:
			var i := j % STRIPS
			var row := j / STRIPS
			m.set_shader_parameter("from", Vector2(i * Land.FAR_W / STRIPS, float(row) / DOWN))
			m.set_shader_parameter("span", Vector2(Land.FAR_W / STRIPS, 1.0 / DOWN))
			await process_frame
			await process_frame
			OS.delay_msec(120)               # the chip has other things to draw too
			var part := port.get_texture().get_image()
			part.convert(Image.FORMAT_RGBA8)
			img.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(i * wide, row * port.size.y))
		port.queue_free()
		if not small:
			img.fix_alpha_edges()
			img.resize(W, H, Image.INTERPOLATE_LANCZOS)
		img.save_webp("%s/far_%d.webp" % [a[0], w], true, 0.86)
		print("level picture far_%d in %d ms" % [w, Time.get_ticks_msec() - t0])
	quit()

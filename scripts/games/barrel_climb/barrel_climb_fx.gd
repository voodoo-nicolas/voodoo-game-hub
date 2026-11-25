extends RefCounted

## Barrel Climb look helpers [NEW 2026-11-25]: the full-screen night backdrop shader (one draw call,
## Android-light), a soft glow texture (torch light, fireballs, doll halo drawn with cheap
## draw_texture_rect instead of stacked draw_circle), and the particle list (dust, wood chips,
## sparks, confetti, floating score numbers).

## Night sky over the scaffold: deep gradient, twinkling stars, a glowing crescent moon, two
## parallax hill ridges with a lit village, drifting mist bands and a vignette. `hurt` washes the
## edges red for a moment after a hit; `win` warms the sky after a level clear.
const BG_SHADER := """
shader_type canvas_item;
uniform float aspect = 0.5;
uniform float hurt = 0.0;
uniform float win = 0.0;
uniform float neon = 0.0;   // Voodoo skin: near-black sky with a magenta horizon

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec2 p = vec2(uv.x * aspect, uv.y);
	vec3 col = mix(vec3(0.02, 0.03, 0.10), vec3(0.10, 0.12, 0.30), smoothstep(0.0, 0.85, uv.y));
	col = mix(col, vec3(0.32, 0.16, 0.22), smoothstep(0.55, 1.0, uv.y) * 0.45);   // warm horizon
	col += vec3(0.25, 0.15, 0.05) * win * (1.0 - uv.y);
	// stars (two sizes, twinkle)
	for (int l = 0; l < 2; l++) {
		float sc = l == 0 ? 90.0 : 45.0;
		vec2 g = p * sc;
		vec2 id = floor(g);
		float h = hash(id + float(l) * 17.0);
		if (h > 0.93) {
			vec2 f = fract(g) - 0.5 - (vec2(hash(id + 3.0), hash(id + 9.0)) - 0.5) * 0.6;
			float tw = 0.5 + 0.5 * sin(t * (1.0 + h * 3.0) + h * 40.0);
			float s = smoothstep(0.09 + 0.05 * float(l), 0.0, length(f));
			col += vec3(0.85, 0.9, 1.0) * s * tw * (1.0 - smoothstep(0.35, 0.7, uv.y));
		}
	}
	// moon + halo
	vec2 mp = vec2(0.80 * aspect, 0.11);
	float md = length(p - mp);
	col += vec3(0.55, 0.7, 1.0) * 0.22 * exp(-md * 9.0);
	float disc = smoothstep(0.052, 0.048, md) * smoothstep(0.044, 0.050, length(p - mp - vec2(0.022, -0.012)));
	col = mix(col, vec3(0.88, 0.94, 1.0), disc);
	// mist bands drifting sideways
	float mist = noise(vec2(p.x * 3.0 + t * 0.03, uv.y * 9.0)) * noise(vec2(p.x * 1.5 - t * 0.02, uv.y * 4.0 + 3.0));
	col += vec3(0.35, 0.38, 0.6) * mist * 0.22 * smoothstep(0.25, 0.75, uv.y);
	// far ridge, near ridge with village lights
	float far = 0.70 + 0.05 * sin(p.x * 9.0 + 1.0) + 0.03 * sin(p.x * 23.0);
	col = mix(col, vec3(0.05, 0.07, 0.18), smoothstep(far, far + 0.004, uv.y));
	float near = 0.80 + 0.04 * sin(p.x * 6.0 + 2.5) + 0.02 * sin(p.x * 17.0 + 0.7);
	float inr = smoothstep(near, near + 0.004, uv.y);
	col = mix(col, vec3(0.025, 0.035, 0.09), inr);
	vec2 wg = vec2(p.x * 160.0, uv.y * 260.0);
	vec2 wid = floor(wg);
	float lit = step(0.94, hash(wid)) * step(near + 0.015, uv.y) * step(uv.y, near + 0.06);
	float flick = 0.6 + 0.4 * sin(t * 2.0 + hash(wid) * 30.0);
	col += vec3(1.0, 0.62, 0.2) * lit * flick * 0.55 * step(abs(fract(wg.x) - 0.5), 0.25) * step(abs(fract(wg.y) - 0.5), 0.25);
	col = mix(col, col * vec3(0.55, 0.35, 0.8) + vec3(0.12, 0.0, 0.10) * smoothstep(0.5, 1.0, uv.y), neon);
	// vignette + hurt flash
	float v = smoothstep(0.4, 1.0, length((uv - 0.5) * vec2(1.0, 1.1)) * 1.3);
	col *= 1.0 - v * 0.55;
	col = mix(col, vec3(0.7, 0.05, 0.05), v * hurt * 0.8);
	COLOR = vec4(col, 1.0);
}
"""

## A white radial falloff; tint it with the modulate colour of draw_texture_rect.
## Cached on the node that draws it (a static var outlived the scene and leaked at exit).
static func glow(c: CanvasItem) -> Texture2D:
	if not c.has_meta("bc_glow"):
		# Built pixel by pixel: white everywhere, only alpha falls off (no dark fringe).
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
				var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.8)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		c.set_meta("bc_glow", ImageTexture.create_from_image(img))
	return c.get_meta("bc_glow")

static func draw_glow(c: CanvasItem, center: Vector2, radius: float, col: Color) -> void:
	c.draw_texture_rect(glow(c), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, col)

static func backdrop() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BG_SHADER
	m.shader = sh
	r.material = m
	r.resized.connect(func(): m.set_shader_parameter("aspect", r.size.x / maxf(r.size.y, 1.0)))
	return r

# ---------- particles (game units; the game draws them) ----------
## Each: {p, v, life, max, col, kind ("dust" | "chip" | "spark" | "confetti" | "text"), size, rot, text}

static func dust(list: Array, at: Vector2, n: int = 6) -> void:
	for i in n:
		var a := randf_range(PI * 1.05, PI * 1.95)
		list.append({"p": at + Vector2(randf_range(-8, 8), 0), "v": Vector2(cos(a) * randf_range(30, 90), sin(a) * randf_range(10, 40)),
			"life": 0.5, "max": 0.5, "col": Color(0.85, 0.75, 0.6, 0.55), "kind": "dust", "size": randf_range(4, 8), "rot": 0.0, "text": ""})

static func chips(list: Array, at: Vector2, col: Color, n: int = 14) -> void:
	for i in n:
		list.append({"p": at, "v": Vector2.RIGHT.rotated(randf() * TAU) * randf_range(80, 260) + Vector2(0, -140),
			"life": randf_range(0.5, 0.9), "max": 0.9, "col": col.lerp(Color.WHITE, randf() * 0.3), "kind": "chip",
			"size": randf_range(3, 6), "rot": randf() * TAU, "text": ""})

static func sparks(list: Array, at: Vector2, col: Color, n: int = 16) -> void:
	for i in n:
		list.append({"p": at, "v": Vector2.RIGHT.rotated(randf() * TAU) * randf_range(60, 240) + Vector2(0, -120),
			"life": randf_range(0.4, 0.9), "max": 0.9, "col": col, "kind": "spark", "size": 2.0, "rot": 0.0, "text": ""})

static func confetti(list: Array, w: float, n: int = 60) -> void:
	var cols := [Color("ff6a2e"), Color("ffc83c"), Color("3e9cff"), Color("ff4f9a"), Color("7dff3a")]
	for i in n:
		list.append({"p": Vector2(randf() * w, randf_range(-60, 0)), "v": Vector2(randf_range(-40, 40), randf_range(120, 260)),
			"life": 2.2, "max": 2.2, "col": cols[i % cols.size()], "kind": "confetti", "size": randf_range(5, 9), "rot": randf() * TAU, "text": ""})

static func popup(list: Array, at: Vector2, text: String, col: Color) -> void:
	list.append({"p": at, "v": Vector2(0, -70), "life": 0.9, "max": 0.9, "col": col, "kind": "text", "size": 26.0, "rot": 0.0, "text": text})

static func step(list: Array, dt: float) -> Array:
	for s in list:
		s.p += s.v * dt
		match s.kind:
			"chip", "spark":
				s.v.y += 600.0 * dt
				s.rot += dt * 9.0
			"confetti":
				s.rot += dt * 5.0
				s.v.x = sin(s.rot) * 50.0
			"dust":
				s.v *= 1.0 - 3.0 * dt
			"text":
				s.v *= 1.0 - 2.0 * dt
		s.life -= dt
	return list.filter(func(s): return s.life > 0.0)

static func draw(c: CanvasItem, list: Array, o: Vector2, k: float) -> void:
	var font := ThemeDB.fallback_font
	for s in list:
		var p: Vector2 = o + s.p * k
		var a: float = clampf(s.life / s.max * 1.6, 0.0, 1.0)
		var col: Color = Color(s.col, s.col.a * a)
		match s.kind:
			"dust":
				var r: float = s.size * (1.6 - s.life / s.max) * k
				c.draw_texture_rect(glow(c), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)
			"spark":
				c.draw_line(p, p - s.v * 0.03 * k, col, 2.0)
			"chip", "confetti":
				var d := Vector2(s.size, s.size * 0.5).rotated(s.rot) * k
				c.draw_line(p - d, p + d, col, s.size * 0.6 * k)
			"text":
				var fs := int(s.size * k * (1.0 + 0.3 * (s.life / s.max)))
				c.draw_string_outline(font, p - Vector2(80, 0) * k, s.text, HORIZONTAL_ALIGNMENT_CENTER, 160 * k, fs, maxi(2, int(5 * k)), Color(0.1, 0.04, 0.0, a))
				c.draw_string(font, p - Vector2(80, 0) * k, s.text, HORIZONTAL_ALIGNMENT_CENTER, 160 * k, fs, col)

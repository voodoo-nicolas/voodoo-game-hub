extends Control

## Turned (3D): two pictures that are not in the world (docs/turned2/PHASE2_SCRIPT.md): what the healer sees in her microscope, and
## the name that fills in letter by letter. It lies over the 3D picture and under the HUD, so the words of the scene stay readable.

const NAME := "LILITH"
const GOLD := Color("ce9e58")
const PAPER := Color("f3ede2")

const DROPS := "shader_type canvas_item;
uniform float t = 0.0;
uniform float mix_ = 0.0;            // 0 two drops ... 1 one
uniform float a = 0.0;               // the picture as a whole
uniform vec2 px = vec2(1920.0, 1080.0);
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p) { return vec2(h1(p), h1(p + 19.19)); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
// the discs of the blood: x = how much of one is here, y = its thin middle
vec2 cells(vec2 p, float drift) {
	vec2 g = floor(p);
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = g + vec2(float(x), float(y));
		vec2 r = h2(c);
		vec2 q = c + 0.5 + (r - 0.5) * 0.55 + 0.10 * vec2(sin(t * 0.5 + r.x * 40.0), cos(t * 0.43 + r.y * 40.0)) * drift - p;
		float tilt = 0.55 + 0.45 * r.y;
		float an = r.x * 6.283;
		q = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * q;
		q.y /= tilt;
		float d = length(q);
		float in_ = smoothstep(0.43, 0.39, d);
		if (in_ > best.x) best = vec2(in_, smoothstep(0.30, 0.05, d));
	}
	return best;
}
// what she has never seen: a few small dark thorns that turn, slowly, all the same way
float thorns(vec2 p) {
	vec2 g = floor(p);
	float s = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = g + vec2(float(x), float(y));
		vec2 r = h2(c + 7.7);
		if (r.x > 0.36) continue;
		vec2 q = c + 0.5 + (h2(c) - 0.5) * 0.7 + 0.16 * vec2(sin(t * 0.31 + r.y * 30.0), cos(t * 0.27 + r.x * 60.0)) - p;
		float an = atan(q.y, q.x) + t * 0.55 + r.y * 6.0;
		float ray = 0.055 + 0.135 * pow(abs(cos(an * 2.5)), 7.0);
		s = max(s, smoothstep(ray + 0.02, ray - 0.02, length(q)));
	}
	return s;
}
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.42)) * vec2(px.x / px.y, 1.0);
	float r = length(p);
	float R = 0.375;
	vec3 col = vec3(0.012, 0.010, 0.009);
	if (r < R + 0.03) {
		vec2 q = p * (1.0 + 0.35 * r * r) + 0.0015 * vec2(sin(t * 1.3), cos(t * 1.1));
		vec3 light = vec3(0.93, 0.84, 0.62) * (1.0 - 1.4 * r * r);
		col = light;
		// two drops that come together
		float wob = 0.018 * (n2(q * 9.0 + t * 0.05) - 0.5);
		float dl = length((q - vec2(mix(-0.215, -0.06, mix_), 0.012)) * vec2(1.0, 0.92)) - mix(0.175, 0.30, mix_) + wob;
		float dr = length((q - vec2(mix(0.215, 0.06, mix_), -0.012)) * vec2(1.0, 0.92)) - mix(0.165, 0.30, mix_) - wob;
		float kk = 0.05 + 0.08 * mix_;
		float h = clamp(0.5 + 0.5 * (dr - dl) / kk, 0.0, 1.0);
		float d = mix(dr, dl, h) - kk * h * (1.0 - h);
		float in_ = smoothstep(0.004, -0.010, d);
		float hers = smoothstep(0.05, -0.05, q.x + 0.10 * (n2(q * 7.0 - t * 0.08) - 0.5) * mix_);      // hers is the darker one, left
		vec3 plasma = mix(vec3(0.90, 0.66, 0.42), vec3(0.74, 0.46, 0.34), hers);
		vec3 cell = mix(vec3(0.70, 0.20, 0.12), vec3(0.40, 0.055, 0.06), hers);
		vec2 c1 = cells(q * 25.0 + vec2(t * 0.05, 0.0) * mix_, 1.0);
		vec2 c2 = cells(q * 23.0 + 41.0 - vec2(t * 0.04, 0.02 * t), 1.0);
		vec3 b = light * plasma;
		b = mix(b, light * cell * (1.0 + 0.55 * c2.y), c2.x * 0.55);
		b = mix(b, light * cell * (1.0 + 0.70 * c1.y), c1.x * 0.85);
		float th = max(thorns(q * 10.5 + vec2(0.0, t * 0.02)), 0.0);
		b = mix(b, vec3(0.035, 0.012, 0.030), th * 0.93);
		col = mix(col, b, in_);
		col *= 1.0 - 0.45 * smoothstep(0.012, 0.0, abs(d));                                         // the edge of the drop
		col *= 1.0 - smoothstep(R * 0.80, R, r) * 0.65;
		col = mix(col, vec3(0.012, 0.010, 0.009), smoothstep(R - 0.004, R + 0.004, r));
		col += vec3(0.75, 0.52, 0.22) * 0.10 * smoothstep(0.010, 0.0, abs(r - R - 0.006));             // the rim of the brass
	}
	COLOR = vec4(col, a);
}
"

var _scope: ColorRect
var _m: ShaderMaterial
var _on := false
var _a := 0.0
var _t := 0.0
var _mix := 0.0
var _have := {}                      # slot -> how far this letter has come in (0..1)
var _card := 0.0
var _card_to := 0.0
var _left := 0.0                     # seconds until the card goes away by itself (0 = it stays)
var _all := false
var font: Font = null
var _breath: GradientTexture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope = ColorRect.new()
	_scope.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Shader.new()
	s.code = DROPS
	_m = ShaderMaterial.new()
	_m.shader = s
	_scope.material = _m
	_scope.visible = false
	add_child(_scope)
	var g := Gradient.new()                   # a dark breath behind the name, so it reads on any picture
	g.set_color(0, Color(0.02, 0.015, 0.012, 0.86))
	g.add_point(0.45, Color(0.02, 0.015, 0.012, 0.62))
	g.set_color(2, Color(0.02, 0.015, 0.012, 0.0))
	_breath = GradientTexture2D.new()
	_breath.gradient = g
	_breath.fill = GradientTexture2D.FILL_RADIAL
	_breath.fill_from = Vector2(0.5, 0.5)
	_breath.fill_to = Vector2(1.0, 0.5)
	_breath.width = 256
	_breath.height = 128

func clear() -> void:
	_on = false
	_a = 0.0
	_card = 0.0
	_card_to = 0.0
	_have = {}
	_all = false
	if _scope != null:
		_scope.visible = false
	queue_redraw()

## The view through the microscope, on or off.
func scope(on: bool, now: bool = false) -> void:
	if on and not _on:
		_t = 0.0
		_mix = 1.0 if now else 0.0
		_a = 1.0 if now else _a
	_on = on

## The name: which of its six places are filled. seconds 0 = until it is called again; none = it goes.
func letters(have: Array, seconds: float) -> void:
	if have.is_empty():
		_card_to = 0.0
		return
	var fresh := _have.is_empty()
	_all = have.size() >= NAME.length()
	for i in have:
		if not _have.has(i):
			_have[i] = 0.0
	if fresh and not _all:                    # (what she had already is there at once, the new ones come)
		for i in have.slice(0, maxi(0, have.size() - 2)):
			_have[i] = 0.6
	_card_to = 1.0
	_left = seconds

func scope_on() -> bool:
	return _on or _a > 0.0

func _process(dt: float) -> void:
	_t += dt
	_a = move_toward(_a, 1.0 if _on else 0.0, dt * 2.2)
	_scope.visible = _a > 0.0
	if _scope.visible:
		_mix = move_toward(_mix, 1.0 if _t > 1.4 else 0.0, dt * 0.36)
		_m.set_shader_parameter("t", _t)
		_m.set_shader_parameter("mix_", smoothstep(0.0, 1.0, _mix))
		_m.set_shader_parameter("a", smoothstep(0.0, 1.0, _a))
		_m.set_shader_parameter("px", size)
	if _left > 0.0:
		_left -= dt
		if _left <= 0.0:
			_card_to = 0.0
	if _card != _card_to or _card > 0.0:
		_card = move_toward(_card, _card_to, dt * 1.5)
		if _card_to > 0.0:
			var wait := true
			for i in NAME.length():
				if _have.has(i) and _have[i] < 1.0:
					_have[i] = minf(1.0, _have[i] + dt * 0.9)
					if wait and _have[i] < 0.55:
						break
					wait = false
		elif _card <= 0.0:
			_have = {}
		queue_redraw()

func _draw() -> void:
	if _card <= 0.0:
		return
	var f: Font = font if font != null else ThemeDB.fallback_font
	var a := smoothstep(0.0, 1.0, _card)
	var fs := int(clampf(minf(size.y * 0.115, size.x * 0.085), 26.0, 120.0))
	var step := fs * 0.98
	var mid := Vector2(size.x * 0.5, size.y * 0.27)
	var w := step * NAME.length()
	draw_texture_rect(_breath, Rect2(mid.x - w * 0.95, mid.y - fs * 1.55, w * 1.9, fs * 3.1), false, Color(1, 1, 1, 0.92 * a))
	for i in NAME.length():
		var x := mid.x + (i - (NAME.length() - 1) * 0.5) * step
		draw_rect(Rect2(x - step * 0.33, mid.y + fs * 0.44, step * 0.66, maxf(1.5, fs * 0.022)), Color(GOLD, 0.75 * a))
		if _have.has(i):
			var k := smoothstep(0.0, 1.0, _have[i])
			var c := NAME[i]
			var tw := f.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := Vector2(x - tw * 0.5, mid.y + fs * 0.33)
			if k < 1.0 or _all:
				for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
					draw_string(f, at + o * (1.0 + fs * 0.012), c, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.62, 0.22, 0.20 * a * k))
			draw_string(f, at, c, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(GOLD.lightened(0.35).lerp(PAPER, k), a * k))

extends Control

## The Hunt: light on the glass, drawn flat between the 3D view and the words: the glare of a low sun, the flash and the
## smoke of a shot, and the rim of the scope (`glass`, a child of the HUD so that the cross is drawn over it).
## A few textured cards, no 3D: it costs next to nothing.

const SCOPE := """
shader_type canvas_item;
uniform vec2 px = vec2(1280.0, 720.0);
uniform float r = 338.0;                 // the lens, in dots
uniform vec2 off = vec2(0.0);            // where the eye sits behind it
uniform float flash = 0.0;               // the shot, seen through the glass
void fragment() {
	vec2 p = (UV - 0.5) * px;
	float d = length(p) / r;
	float dots = 1.0 / r;
	// the soft edge of the picture, and the dark moon that wanders in when the eye is not straight behind it
	float edge = smoothstep(0.86, 1.0, d);
	float moon = smoothstep(0.86, 1.08, length(p - off) / r);
	float dark = clamp(edge * edge * 0.72 + moon * 0.80, 0.0, 1.0);
	// coated glass: a breath of violet and green along the rim, light from above
	float arc = smoothstep(0.80, 0.97, d) * smoothstep(1.0, 0.985, d);
	vec3 coat = mix(vec3(0.10, 0.34, 0.30), vec3(0.30, 0.14, 0.42), smoothstep(-0.7, 0.7, p.x / r));
	float top = pow(clamp(dot(normalize(p + 0.001), vec2(-0.55, -0.83)), 0.0, 1.0), 5.0);
	vec3 col = coat * arc * (0.10 + 0.75 * top);
	col += vec3(1.0, 0.80, 0.46) * flash * exp(-pow(length(p - vec2(0.0, r * 0.95)) / r, 2.0) * 1.7);
	float a = clamp(dark + flash * 0.55 * exp(-pow(length(p - vec2(0.0, r * 0.95)) / r, 2.0) * 1.7), 0.0, 1.0);
	col = mix(col, col * 0.75, dark);
	// the tube: black, one thin ring of worn metal that catches the light
	float out_ = smoothstep(1.0 - dots, 1.0 + dots, d);
	float ring = smoothstep(1.0, 1.0 + 2.0 * dots, d) * smoothstep(1.026, 1.018, d);
	float lit = 0.10 + 0.34 * pow(clamp(dot(normalize(p + 0.001), vec2(-0.45, -0.89)), 0.0, 1.0), 3.0) + 0.10 * pow(clamp(dot(normalize(p + 0.001), vec2(0.5, 0.86)), 0.0, 1.0), 6.0);
	vec3 tube = mix(vec3(0.006, 0.010, 0.014), vec3(0.72, 0.76, 0.80) * lit, ring);
	tube += vec3(0.030, 0.034, 0.040) * exp(-(d - 1.0) * 9.0) * step(1.0, d);
	COLOR = vec4(mix(col, tube, out_), mix(a, 1.0, out_));
}
"""

const FLASH_T := 0.10
const SMOKE_T := 1.5

var glass := ColorRect.new()
var sun_at := Vector2.ZERO           # on the screen
var sun_k := 0.0                     # how much of it gets through
var sun_col := Color.WHITE
var muzzle := Vector2.ZERO           # where the barrel ends on the screen
var power := 0.0
var through := false                 # the shot was fired through the scope
var _shot := 99.0
var _smoke: Array = []
static var _soft: Texture2D
static var _star: Texture2D
static var _cloud: Texture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Shader.new()
	s.code = SCOPE
	glass.material = ShaderMaterial.new()
	glass.material.shader = s
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.show_behind_parent = true
	glass.visible = false
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA     # alpha 0 = light added, alpha 1 = paint
	material = add

## The three pictures it draws with. Made while a region loads.
static func pictures() -> void:
	if _soft != null:
		return
	var n := FastNoiseLite.new()
	n.seed = 8
	n.frequency = 0.035
	n.fractal_octaves = 4
	var size := 96
	var a := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var b := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) / size * 2.0 - Vector2.ONE
			var d := p.length()
			var s := maxf(1.0 - d, 0.0)
			var k := s * s * (3.0 - 2.0 * s)
			a.set_pixel(x, y, Color(k, k, k, k))
			var an := p.angle()
			var ray := 0.30 + 0.70 * pow(absf(sin(an * 2.5 + 0.5)), 3.0) + 0.25 * n.get_noise_2d(an * 40.0, 7.0)
			var f := clampf(pow(maxf(1.0 - d / maxf(ray, 0.05), 0.0), 0.8) + exp(-d * d * 22.0), 0.0, 1.0)
			b.set_pixel(x, y, Color(f, f, f, f))
			var g := clampf((s + n.get_noise_2d(x, y) * 0.75) * 1.5 - 0.22, 0.0, 1.0) * smoothstep(0.0, 0.35, s)
			var lum := 0.78 + 0.22 * clampf(0.5 - p.y * 0.6 + n.get_noise_2d(x + 40, y) * 0.6, 0.0, 1.0)
			c.set_pixel(x, y, Color(lum * g, lum * g, lum * g, g))
	_soft = ImageTexture.create_from_image(a)
	_star = ImageTexture.create_from_image(b)
	_cloud = ImageTexture.create_from_image(c)

func reset() -> void:
	_shot = 99.0
	_smoke.clear()
	sun_k = 0.0
	queue_redraw()

func fire(p: float, scoped: bool) -> void:
	power = p
	through = scoped
	_shot = 0.0
	for i in 6:
		_smoke.append({"t": -0.02 * i, "v": Vector2(randf_range(-0.10, 0.03), randf_range(-0.16, -0.03)), "r": randf_range(0.6, 1.15), "a": randf() * TAU, "w": randf_range(-0.7, 0.7)})

func tick(dt: float) -> void:
	var was := _shot < FLASH_T * 2.0 or not _smoke.is_empty() or sun_k > 0.003
	_shot += dt
	for s in _smoke.duplicate():
		s.t += dt
		if s.t > SMOKE_T:
			_smoke.erase(s)
	if glass.visible:
		glass.material.set_shader_parameter("flash", maxf(1.0 - _shot / (FLASH_T * 1.6), 0.0) * 0.9 if through else 0.0)
	if was or sun_k > 0.003:
		queue_redraw()

## A card in the middle of `at`; `paint` 0 = light, 1 = something that covers.
func _put(t: Texture2D, at: Vector2, r: float, col: Color, paint: float = 0.0, turn: float = 0.0) -> void:
	draw_set_transform(at, turn)
	draw_texture_rect(t, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(col.r * col.a, col.g * col.a, col.b * col.a, col.a * paint))

func _draw() -> void:
	if _soft == null:
		return
	var h := size.y
	if sun_k > 0.003:
		var c := Color(sun_col, sun_k)
		_put(_soft, sun_at, h * 0.95, Color(c, sun_k * 0.20))
		_put(_soft, sun_at, h * 0.20, Color(c.lerp(Color.WHITE, 0.4), sun_k * 0.20))
		var way := size * 0.5 - sun_at                # ghosts of the lens on the line through the middle
		for g in [[0.55, 0.035, "ffc27a", 0.10], [1.25, 0.070, "8fe0b0", 0.055], [1.62, 0.028, "9ac0ff", 0.11], [2.05, 0.115, "ff9a6a", 0.045]]:
			_put(_soft, sun_at + way * g[0], h * g[1], Color(Color(g[2]), sun_k * g[3]))
	var big := 0.75 + 0.13 * power
	var at := muzzle if not through else Vector2(size.x * 0.5, h * 1.02)
	for s in _smoke:
		if s.t < 0.0:
			continue
		var u: float = s.t / SMOKE_T
		var r: float = h * (0.045 + 0.24 * sqrt(u)) * s.r * big * (1.7 if through else 1.0)
		var p: Vector2 = at + s.v * h * (1.0 - exp(-s.t * 2.2)) * big + Vector2(0, -h * 0.04 * s.t)
		_put(_cloud, p, r, Color(0.86, 0.87, 0.88, 0.40 * (1.0 - u) * (1.0 - u)), 1.0, s.a + s.w * s.t)
	if not through and _shot < FLASH_T:
		var k := 1.0 - _shot / FLASH_T
		_put(_soft, at, h * 0.36 * big, Color(1.0, 0.62, 0.30, 0.42 * k))
		_put(_star, at, h * 0.17 * big * (0.7 + 0.5 * (1.0 - k)), Color(1.0, 0.80, 0.48, k), 0.0, power * 1.3)
		_put(_soft, at, h * 0.060 * big, Color(1.0, 0.96, 0.86, k))
	draw_set_transform(Vector2.ZERO)

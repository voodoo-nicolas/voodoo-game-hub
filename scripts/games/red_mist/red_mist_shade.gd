extends SubViewport

## Red Mist: the shadows of a place, worked out ONCE while it loads, for every quality below High (which has real ones).
## Everything that stands in the valley is thrown flat onto the hills along the light, into one picture laid out like the
## rules' own picture: across = the picture's x (Land.X0 .. ), down = the range on Land's log scale. So the shadows are as
## fine near a man at 700 m as at 200 m, and cost the game one texture read.
## Red = lit by the sun or moon (0 in the shade of anything), green = the same for the hills alone (for what grows there).
## Both are written as the screen writes them: square them to get light.

const Land = preload("res://scripts/games/red_mist/red_mist_land.gd")
const M = preload("res://scripts/games/red_mist/red_mist_mesh.gd")
const PARTS := 2                     # done in halves: half the memory
const HIGH := 2048

const HEAD := """
shader_type spatial;
render_mode unshaded, %s, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D hills : filter_linear, repeat_disable;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float part = 0.0;
uniform float parts = 2.0;
const float F = 3333.333;
const vec2 N = vec2(%d.0, %d.0);
vec2 spot(vec2 p) {            // metres (x, z) -> the picture, 0..1
	float d = max(-p.y, 20.0);
	return vec2((p.x * F / d + 1200.0 - %f) / %f, log(d / %f) / %f);
}
float high(vec2 p) { return textureLod(hills, (clamp(spot(p), 0.0, 1.0) * (N - 1.0) + 0.5) / N, 0.0).r; }
vec3 place(vec2 uv) { return vec3((uv.x * parts - part) * 2.0 - 1.0, 1.0 - uv.y * 2.0, -1.0); }
"""
const GROUND := """
varying vec2 uv;
void vertex() {
	uv = vec2((UV.x + part) / parts, UV.y);
	VERTEX = place(uv);
}
void fragment() {
	float d = %f * exp(uv.y * %f);
	vec2 p = vec2((uv.x * %f + %f - 1200.0) * d / F, -d);
	float y0 = high(p) + 0.5;
	float lit = 1.0;
	float s = 3.0;
	for (int i = 0; i < 40; i++) {
		vec3 q = vec3(p.x, y0, p.y) + to_sun * s;
		lit = min(lit, 0.5 - (high(q.xz) - q.y) / (0.6 + s * 0.05));
		s = s * 1.12 + 1.5;
	}
	lit = smoothstep(0.0, 1.0, lit);
	ALBEDO = vec3(lit, lit, 1.0);
}
"""
const CAST := """
#ifdef LEAF
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
#endif
varying float far_off;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = max(w.y - high(w.xz), 0.0) / to_sun.y;
	for (int i = 0; i < 6; i++) {
		vec3 q = w - to_sun * t;
		t = max(t + 0.7 * (q.y - high(q.xz)) / to_sun.y, 0.0);
	}
	vec3 g = w - to_sun * t;
	far_off = t;
	VERTEX = place(spot(g.xz));
}
void fragment() {
#ifdef LEAF
	if (texture(leaves, UV).a < 0.35) discard;
#endif
	ALBEDO = vec3(mix(0.0, 0.5, smoothstep(12.0, 90.0, far_off)), 1.0, 1.0);
}
"""

var picture: ImageTexture = null
var img: Image = null
var _parts: Array = []
var _mats: Array = []
var _step := -1

func _init() -> void:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_DISABLED
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED

func busy() -> bool:
	return _step >= 0

func _code(body: String, mode: String) -> String:
	return HEAD % [mode, Land.NX, Land.NR, Land.X0, (Land.NX - 1) * Land.DX, Land.D0, log(Land.D1 / Land.D0)] + body

## `casts` = [mesh or multimesh, transform, has leaves]; to_sun points at the light.
func start(land, casts: Array, to_sun: Vector3, fine: bool) -> void:
	size = Vector2i(HIGH if fine else HIGH / 2, HIGH if fine else HIGH / 2)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_parts.clear()
	_mats.clear()
	var hs := Image.create(Land.NX, Land.NR, false, Image.FORMAT_RF)
	for j in Land.NR:
		for i in Land.NX:
			hs.set_pixel(i, j, Color(maxf(land.h[j * Land.NX + i], land.sea), 0, 0))
	hs.convert(Image.FORMAT_RH)          # every phone can blend between these
	var hills := ImageTexture.create_from_image(hs)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var cam := Camera3D.new()
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.near = 0.1
	cam.far = 5.0
	add_child(cam)
	cam.current = true
	var sun := to_sun
	sun.y = maxf(sun.y, 0.2)
	sun = sun.normalized()
	var ground := _mat(_code(GROUND % [Land.D0, log(Land.D1 / Land.D0), (Land.NX - 1) * Land.DX, Land.X0], "blend_mix"), hills, sun)
	ground.render_priority = -10
	var plain := _mat(_code(CAST, "blend_mul"), hills, sun)
	var leafy := _mat("#LEAF" + _code(CAST, "blend_mul"), hills, sun)
	leafy.set_shader_parameter("leaves", M.art("leaves"))
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_put(q, Transform3D.IDENTITY, ground)
	for c in casts:
		_put(c[0], c[1], leafy if c[2] else plain)
	img = Image.create(size.x * PARTS, size.y, false, Image.FORMAT_RG8)
	picture = null
	_step = 0
	_aim(0)

func _mat(code: String, hills: Texture2D, sun: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if code.begins_with("#LEAF"):
		code = code.substr(5)
		var cut := code.find(";") + 1
		code = code.substr(0, cut) + "\n#define LEAF\n" + code.substr(cut)
	m.shader = M.shader(code)
	m.set_shader_parameter("hills", hills)
	m.set_shader_parameter("to_sun", sun)
	m.set_shader_parameter("parts", float(PARTS))
	_mats.append(m)
	return m

func _put(what: Resource, where: Transform3D, mat: ShaderMaterial) -> void:
	var o: GeometryInstance3D
	if what is MultiMesh:
		o = MultiMeshInstance3D.new()
		o.multimesh = what
	else:
		o = MeshInstance3D.new()
		o.mesh = what
	o.transform = where
	o.material_override = mat
	o.custom_aabb = AABB(Vector3(-9000, -9000, -9000), Vector3(18000, 18000, 18000))     # the shader puts it elsewhere
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)

func _aim(k: int) -> void:
	for m in _mats:
		m.set_shader_parameter("part", float(k))
	render_target_update_mode = SubViewport.UPDATE_ONCE

## Once a frame while busy(); true when the picture is there.
func step() -> bool:
	if _step < 0:
		return true
	_step += 1
	if _step % 2 == 1:                    # drawn at the end of this frame
		return false
	var k := _step / 2 - 1
	var half := get_texture().get_image()
	if half != null and not half.is_empty():
		half.convert(Image.FORMAT_RG8)
		img.blit_rect(half, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * k, 0))
	if k + 1 < PARTS:
		_aim(k + 1)
		return false
	_step = -1
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_mats.clear()
	size = Vector2i(2, 2)                 # gives the memory back
	img.generate_mipmaps()
	picture = ImageTexture.create_from_image(img)
	return true

## How much sun falls on the ground at the picture's x and range d, 0..1.
func lit(x: float, d: float) -> float:
	if img == null or picture == null:
		return 1.0
	var w := img.get_width()
	var h := img.get_height()
	var u := (x - Land.X0) / ((Land.NX - 1) * Land.DX)
	var v := log(maxf(d, 1.0) / Land.D0) / log(Land.D1 / Land.D0)
	if u <= 0.0 or u >= 1.0 or v <= 0.0 or v >= 1.0:
		return 1.0
	var c := img.get_pixel(int(u * w), int(v * h)).r
	return c * c

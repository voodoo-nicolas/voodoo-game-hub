extends SubViewport

## The Hunt (from Red Mist's shadows): the shade of a region, worked out ONCE while it loads. Every tree, bush and rock is
## thrown along the light onto the hills, into one picture of the map seen from above; after that a shadow costs one
## texture read, on any phone. red = sun on the ground (0 in the shade of anything), green = the same for the hills alone.
## Both are written as the screen writes them: square them to get light.

const Land = preload("res://scripts/games/sniper_hold/sniper_hold_land.gd")
const Look = preload("res://scripts/games/sniper_hold/sniper_hold_look.gd")
const Plants = preload("res://scripts/games/sniper_hold/sniper_hold_plants.gd")
const SIZE := 2048                   # 0.3 m a dot

const HEAD := """
shader_type spatial;
render_mode unshaded, %s, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D hills : filter_linear, repeat_disable;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
float high(vec2 p) { return textureLod(hills, (clamp((p + 300.0) / 4.0, 0.0, 150.0) + 0.5) / 151.0, 0.0).r; }
vec3 place(vec2 p) { return vec3(p.x / 300.0, -p.y / 300.0, -1.0); }
"""
const GROUND := """
varying vec2 uv;
void vertex() {
	uv = UV;
	VERTEX = place((UV - 0.5) * 600.0);
}
void fragment() {
	vec2 p = (uv - 0.5) * 600.0;
	float y0 = high(p) + 0.4;
	float lit = 1.0;
	float s = 3.0;
	for (int i = 0; i < 34; i++) {
		vec3 q = vec3(p.x, y0, p.y) + to_sun * s;
		lit = min(lit, 0.5 - (high(q.xz) - q.y) / (0.6 + s * 0.05));
		s = s * 1.12 + 1.2;
	}
	lit = smoothstep(0.0, 1.0, lit);
	ALBEDO = vec3(lit, lit, 1.0);
}
"""
const CAST := """
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform float leafy = 0.0;
varying float far_off;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = max(w.y - high(w.xz), 0.0) / to_sun.y;
	for (int i = 0; i < 5; i++) {
		vec3 q = w - to_sun * t;
		t = max(t + 0.7 * (q.y - high(q.xz)) / to_sun.y, 0.0);
	}
	vec3 g = w - to_sun * t;
	far_off = t;
	VERTEX = place(g.xz);
}
void fragment() {
	if (leafy > 0.5 && texture(leaves, UV).a < 0.4) discard;
	ALBEDO = vec3(mix(0.05, 0.55, smoothstep(6.0, 60.0, far_off)), 1.0, 1.0);
}
"""

var picture: ImageTexture = null
var img: Image = null
var _step := -1

func _init() -> void:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_DISABLED
	gui_disable_input = true
	size = Vector2i(2, 2)
	render_target_update_mode = SubViewport.UPDATE_DISABLED

func busy() -> bool:
	return _step >= 0

## The heights of the land as a picture: the water reads its depth from it too.
static func hills_of(land: Land) -> ImageTexture:
	var hs := Image.create_from_data(Land.N, Land.N, false, Image.FORMAT_RF, land.h.to_byte_array())
	hs.convert(Image.FORMAT_RH)          # every phone can blend between these
	return ImageTexture.create_from_image(hs)

## `casts` = [mesh or multimesh, transform, has leaves]; to_sun points at the light.
func start(hills: Texture2D, casts: Array, to_sun: Vector3) -> void:
	picture = null
	img = null
	_clear()
	if DisplayServer.get_name() == "headless":
		return
	size = Vector2i(SIZE, SIZE)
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
	sun.y = maxf(sun.y, 0.26)
	sun = sun.normalized()
	var mats: Array = []
	for q in [[GROUND, "blend_mix", 0.0], [CAST, "blend_mul", 0.0], [CAST, "blend_mul", 1.0]]:
		var m := Look.mat(HEAD % q[1] + q[0], {"hills": hills, "to_sun": sun})
		if q[0] == CAST:
			m.set_shader_parameter("leafy", q[2])
			m.set_shader_parameter("leaves", load(Plants.LEAVES))
		mats.append(m)
	mats[0].render_priority = -10
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_put(quad, Transform3D.IDENTITY, mats[0])
	for c in casts:
		_put(c[0], c[1], mats[2] if c[2] else mats[1])
	_step = 0
	render_target_update_mode = SubViewport.UPDATE_ONCE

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

func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

## Once a frame while busy(); true when the picture is there.
func step() -> bool:
	if _step < 0:
		return true
	_step += 1
	if _step < 3:                         # drawn at the end of the first frame
		return false
	_step = -1
	img = get_texture().get_image()
	_clear()
	size = Vector2i(2, 2)                 # gives the memory back
	if img == null or img.is_empty():
		img = null
		return true
	img.convert(Image.FORMAT_RG8)
	img.generate_mipmaps()
	picture = ImageTexture.create_from_image(img)
	return true

## How much sun falls on the ground at (x, z), 0..1.
func lit(x: float, z: float) -> float:
	if img == null:
		return 1.0
	var c := img.get_pixel(clampi(int((x / 600.0 + 0.5) * SIZE), 0, SIZE - 1), clampi(int((z / 600.0 + 0.5) * SIZE), 0, SIZE - 1)).r
	return c * c

extends SubViewport
## Turned (3D), level Low: the glow round lamps, windows and the low sun. Godot's own costs a small chip 18 ms a picture, and looking about
## in the big picture from the lens cost 6 and gave grain instead of light. So the picture is put together very small (160 x 90) with only
## what is bright in it, softened there, and the lens (turned2_look.gd LENS) lays it over in one look.
##   var g = Glow.new(); g.of(view, lens); somewhere.add_child(g)

const BRIGHT := "shader_type canvas_item;
uniform sampler2D src : filter_linear, repeat_disable;
void fragment() {
	vec3 s = vec3(0.0);
	for (int j = 0; j < 4; j++) {
		for (int i = 0; i < 4; i++) {
			vec3 c = min(texture(src, UV + (vec2(float(i), float(j)) - 1.5) * 0.25 * TEXTURE_PIXEL_SIZE_).rgb, vec3(1.0));
			float g = max(c.r, max(c.g, c.b));
			s += c * smoothstep(0.60, 1.0, g);
		}
	}
	COLOR = vec4(s / 16.0, 1.0);
}
"
const SOFT := "shader_type canvas_item;
uniform sampler2D src : filter_linear, repeat_disable;
void fragment() {
	vec3 near = vec3(0.0);
	vec3 far = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.39996;
		float r = sqrt((float(i) + 0.5) / 12.0);
		vec2 d = vec2(cos(a), sin(a)) * r;
		near += texture(src, UV + d * TEXTURE_PIXEL_SIZE_ * 2.6).rgb;
		far += texture(src, UV + d * TEXTURE_PIXEL_SIZE_ * 9.5).rgb;
	}
	COLOR = vec4(near / 12.0 * 0.62 + far / 12.0 * 0.62, 1.0);
}
"
const W := 160

var _first: SubViewport

func of(view: SubViewport, lens: ShaderMaterial) -> void:
	_first = SubViewport.new()
	add_child(_first)
	_pass(_first, BRIGHT, view.get_texture())
	_pass(self, SOFT, _first.get_texture())
	lens.set_shader_parameter("glow_tex", get_texture())
	lens.set_shader_parameter("glow_on", 1.0)
	fit(view.size)

func fit(s: Vector2i) -> void:
	var to := Vector2i(W, maxi(16, int(round(float(W) * s.y / maxf(1.0, s.x)))))
	for v in [_first, self]:
		if v.size != to:
			v.size = to

func _pass(v: SubViewport, code: String, from: Texture2D) -> void:
	v.disable_3d = true
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.msaa_2d = Viewport.MSAA_DISABLED
	var sh := Shader.new()
	sh.code = code.replace("TEXTURE_PIXEL_SIZE_", "(1.0 / vec2(%d.0, 90.0))" % W)
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("src", from)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.material = m
	v.add_child(r)

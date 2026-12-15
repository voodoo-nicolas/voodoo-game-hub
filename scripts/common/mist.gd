extends ColorRect

## Slowly drifting violet / electric-blue / magenta mist over near-black --
## the backdrop of the hub and Options in the dark theme, matching the
## smoke in the VOODOO banner art. Pure shader (no textures), full rect,
## ignores the mouse. Add it as the first child so everything sits on top.

const SHADER := """
shader_type canvas_item;

uniform vec3 base_color = vec3(0.025, 0.008, 0.05);
uniform vec3 violet = vec3(0.55, 0.16, 0.95);
uniform vec3 blue = vec3(0.12, 0.38, 1.0);
uniform vec3 magenta = vec3(0.95, 0.22, 0.62);
uniform float strength = 0.95;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV * vec2(1.0, 2.0);  // portrait: keep the wisps round-ish
	float t = TIME * 0.035;
	// domain warping makes it curl like smoke instead of drifting clouds
	vec2 q = vec2(fbm(uv * 1.6 + vec2(0.0, t)), fbm(uv * 1.6 + vec2(5.2, -t)));
	float smoke = fbm(uv * 2.2 + 2.5 * q + vec2(t * 0.6, t * 1.3));
	float wisps = smoothstep(0.32, 0.9, smoke);
	vec3 tint = mix(violet, blue, smoothstep(0.2, 0.8, q.x));
	tint = mix(tint, magenta, smoothstep(0.55, 0.9, q.y) * 0.6);
	// a little brighter toward the top, where the banner's smoke is
	float glow = mix(0.75, 1.15, 1.0 - UV.y);
	vec3 col = base_color + tint * wisps * strength * glow;
	// vignette keeps the edges dark and the middle readable
	float vig = smoothstep(1.15, 0.35, length((UV - 0.5) * vec2(1.3, 1.0)));
	COLOR = vec4(col * mix(0.55, 1.0, vig), 1.0);
}
"""

## Rendered at 1/SHRINK of the screen and scaled up (audit 2026-12-15): full size it cost 37 ms of GPU a
## frame on a PC at 1080x1920 (15 noise layers per pixel), so Superlite, which uses it as the whole
## backdrop, was the heaviest menu. Smoke is soft: a quarter size looks the same. With Options >
## Reduce motion or Menu animations off it draws once and stands still (no cost after that).
const SHRINK := 4

var _vp: SubViewport

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color(0.025, 0.008, 0.05)   # base_color, shown until the first small frame lands
	var box := SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = SHRINK
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.transparent_bg = false
	box.add_child(_vp)
	var smoke := ColorRect.new()
	smoke.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	smoke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	smoke.material = mat
	_vp.add_child(smoke)
	if _still():
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		resized.connect(_redraw_once)   # a rotation: draw the still picture again at the new shape

func _redraw_once() -> void:
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## Reduce motion, or Menu animations off (older APKs have no menu_fx: it moves).
func _still() -> bool:
	var st = get_node_or_null("/root/Settings")
	return st != null and (bool(st.get("reduce_motion")) or st.get("menu_fx") == false)

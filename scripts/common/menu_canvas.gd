extends Control

## MenuCanvas -- one big menu backdrop, many camera positions
## (.claude/skills/menu-redesign/SKILL.md §4). APK-side, added 2026-12-07.
##
## Motion only, never look: the game hands over its own layers (Controls it
## draws itself, its own art) and names camera positions; go_to(id) moves the
## camera there in 0.35-0.5 s (ease out) and staggers the screen's UI in,
## 40 ms apart. Settings screens pass fade_only (minimal motion).
##
## Packs never preload this file: `if ResourceLoader.exists(PATH): load(PATH).new()`
## (older apps don't have it; the game then shows its layers without motion).
##
##   var c = load("res://scripts/common/menu_canvas.gd").new()
##   home.add_child(c)                          # full rect, behind the screens
##   c.add_layer(far_layer, 0.35)               # depth 0..1: how much it follows the camera
##   c.add_layer(near_layer, 1.0)
##   c.set_camera("landing", Vector2(0.5, 0.5), 1.0)
##   c.set_camera("modes", Vector2(0.75, 0.5), 1.15)
##   c.set_camera("options", Vector2(0.5, 0.5), 1.0, 1.0)   # blur 0..1
##   c.go_to("modes", screen.get_children())
##
## Any tap during a move completes it at once (the tap still goes through:
## input is never blocked). `reduced` (✨ Effects: Reduced, web, slow phones)
## jumps instead of moving.

signal arrived(id: String)

const DUR := 0.42
const STAGGER := 0.04
## How much bigger than the screen each layer is, so the camera has room to pan.
const OVERSCAN := 1.5

const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.06, 0.0);
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * amount * 9.0;
	vec4 c = vec4(0.0);
	float w = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float k = 1.0 / (1.0 + float(x * x + y * y));
			c += texture(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px) * k;
			w += k;
		}
	}
	c /= w;
	COLOR = vec4(mix(c.rgb, tint.rgb, tint.a * amount), 1.0);
}
"""

var cams: Dictionary = {}      # id -> {"pos": Vector2 (0..1 of the layer), "zoom": float, "blur": float}
var layers: Array = []         # [{"node": Control, "depth": float}]
var current := ""
var reduced := false
var cam_pos := Vector2(0.5, 0.5)
var cam_zoom := 1.0
var blur := 0.0
var _blur_rect: ColorRect
var _tween: Tween
var _ui_tweens: Array = []

func _init() -> void:
	name = "MenuCanvas"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur_rect = ColorRect.new()
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BLUR_SHADER
	mat.shader = sh
	_blur_rect.material = mat
	_blur_rect.visible = false
	add_child(_blur_rect)
	_blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_apply)
	reduced = _reduced_check()
	call_deferred("_apply")

## Adds a layer (drawn by the game). depth 1 follows the camera fully, smaller
## values move less (parallax). Layers stack in the order they are added.
func add_layer(node: Control, depth: float = 1.0) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	move_child(node, layers.size())  # under the blur
	layers.append({"node": node, "depth": clampf(depth, 0.0, 1.0)})
	_apply()

func set_camera(id: String, pos: Vector2, zoom: float = 1.0, p_blur: float = 0.0) -> void:
	cams[id] = {"pos": pos, "zoom": maxf(zoom, 1.0), "blur": clampf(p_blur, 0.0, 1.0)}

## Moves to camera `id`; `ui` (the screen's controls) fades/pops in one after
## another. `fade_only`: no camera move, only the fade (settings screens).
func go_to(id: String, ui: Array = [], fade_only: bool = false) -> void:
	finish()
	var cam: Dictionary = cams.get(id, {"pos": cam_pos, "zoom": cam_zoom, "blur": 0.0})
	current = id
	if reduced or not is_inside_tree():
		cam_pos = cam.pos
		cam_zoom = cam.zoom
		blur = cam.blur
		_apply()
		arrived.emit(id)
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var dur := 0.2 if fade_only else DUR
	if not fade_only:
		_tween.tween_property(self, "cam_pos", cam.pos, dur)
		_tween.tween_property(self, "cam_zoom", cam.zoom, dur)
	else:
		cam_pos = cam.pos
		cam_zoom = cam.zoom
	_tween.tween_property(self, "blur", cam.blur, dur)
	_tween.tween_method(_step, 0.0, 1.0, dur)
	_tween.chain().tween_callback(arrived.emit.bind(id))
	var i := 0
	for c in ui:
		if not (c is CanvasItem) or not c.visible:
			continue
		var ci: CanvasItem = c
		ci.modulate.a = 0.0
		var t := ci.create_tween()
		t.tween_interval(STAGGER * i + (0.0 if fade_only else 0.08))
		t.tween_property(ci, "modulate:a", 1.0, 0.22)
		_ui_tweens.append([t, ci])
		i += 1

## Completes a move at once (any tap during a transition).
func finish() -> void:
	if _tween and _tween.is_valid() and _tween.is_running():
		_tween.custom_step(10.0)
	for p in _ui_tweens:
		if is_instance_valid(p[1]):
			p[1].modulate.a = 1.0
		if p[0] is Tween and p[0].is_valid():
			p[0].kill()
	_ui_tweens.clear()

func is_moving() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed and is_moving():
		finish()  # never consumed: the tap still reaches its button

func _step(_t: float) -> void:
	_apply()

func _apply() -> void:
	if size.x <= 0.0:
		return
	var lsize := size * OVERSCAN
	for l in layers:
		var n: Control = l.node
		if not is_instance_valid(n):
			continue
		var d: float = l.depth
		var z := 1.0 + (cam_zoom - 1.0) * d
		var p := Vector2(0.5, 0.5).lerp(cam_pos, d)
		# keep the layer covering the screen
		var half := size / (2.0 * lsize * z)
		p.x = clampf(p.x, half.x, 1.0 - half.x)
		p.y = clampf(p.y, half.y, 1.0 - half.y)
		n.size = lsize
		n.scale = Vector2(z, z)
		n.position = size / 2.0 - p * lsize * z
	if _blur_rect:
		_blur_rect.visible = blur > 0.01
		(_blur_rect.material as ShaderMaterial).set_shader_parameter("amount", blur)
		(_blur_rect.material as ShaderMaterial).set_shader_parameter("tint", Color(0.02, 0.03, 0.06, 0.55))

func _reduced_check() -> bool:
	if OS.has_feature("web"):
		return true
	var f := FileAccess.open("user://fx.json", FileAccess.READ)
	if f == null:
		return false
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d is Dictionary and bool(d.get("reduce", false))

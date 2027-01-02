extends Node3D

## Chess 3D's board, figures, fights and camera. Knows squares and moves, not the rules: the game hands it a
## turn of the match (`play`: the move's events, chess_3d_match.gd) and hears `tapped(square)` and `settled` back.
## A move is a plan: a list of [second, Callable] plus walks, run by one clock in _process. That makes it easy to
## speed up (a tap), to drop (new game, undo) and to test without a window. No tweens, no awaits.
## Squares are Vector2i(row, column) as in the engine: x = (column - 3.5) * CELL, z = (row - 3.5) * CELL (Light's home is +z).

signal tapped(sq: Vector2i)
signal settled

const Figure = preload("res://scripts/games/chess_3d/chess_3d_figure.gd")
const SoundLib = preload("res://scripts/games/chess_3d/sound_lib.gd")
const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const Warm = preload("res://scripts/games/chess_3d/warm_start.gd")
const NONE := Vector2i(-1, -1)
## How wide a square is (owner 2027-01-01: boards 25% bigger, was 1). The figures keep their size: they get the room.
const CELL := 1.25
## The player's own view: steeper than it was (0.92), so that a tall king hides less of what stands behind him.
const HOME_PITCH := 1.14
enum Mark { NO, PICKED, DOT, RING, LAST, CHECK, HINT, STAR }   # STAR: a lesson's square to step on

## The fights are the set's data (chess_3d_sets.gd, `Figure.kit`): "fight" = attacker -> [[clip, what the other
## one does], ...], the last blow always kills; "answer" = a strong defender hits back once; "signature" = the
## rounds when one given piece takes another given piece. Sounds: the set's "sfx" names another for any of ours.

const BOARD_CODE := """
shader_type spatial;
uniform int marks[64];
uniform float beat = 0.0;
uniform vec3 light_a = vec3(0.34, 0.27, 0.18);
uniform vec3 light_b = vec3(0.45, 0.37, 0.26);
uniform vec3 dark_a = vec3(0.022, 0.026, 0.05);
uniform vec3 dark_b = vec3(0.042, 0.048, 0.085);
uniform float neon = 0.0;
uniform vec3 neon_tint = vec3(0.16, 0.9, 1.0);
varying vec3 at;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float star5(vec2 p, float r, float rf) {      // distance to a five-pointed star, below zero inside
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-0.809016994375, -0.587785252292);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = at.xz + 4.0;
	vec2 cell = clamp(floor(p), 0.0, 7.0);
	vec2 f = p - cell;
	float dark = mod(cell.x + cell.y, 2.0);
	vec2 q = p * 1.3 + cell * 7.3;
	float n = noise(q * 2.0) * 0.6 + noise(q * 5.0) * 0.4;
	float vein = smoothstep(0.06, 0.0, abs(n - 0.5)) * 0.5;
	vec3 light_c = mix(light_a, light_b, n) - vein * 0.08;
	vec3 dark_c = mix(dark_a, dark_b, n) + vein * 0.03;
	vec3 c = mix(light_c, dark_c, dark);
	vec2 e = min(f, 1.0 - f);
	float edge = min(e.x, e.y);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.035, edge));
	int m = marks[int(cell.y) * 8 + int(cell.x)];
	float d = length(f - 0.5);
	vec3 g = vec3(0.0);
	float ink = 0.0;
	float frame = smoothstep(0.10, 0.03, edge);
	if (m == 1) { g = vec3(1.0, 0.75, 0.2) * (0.30 + frame * (0.8 + 0.3 * beat)); }
	else if (m == 2) { g = vec3(0.25, 1.0, 0.45) * (smoothstep(0.17, 0.14, d) * (0.75 + 0.35 * beat) + 0.05); }
	else if (m == 3) { g = vec3(1.0, 0.22, 0.12) * (smoothstep(0.05, 0.02, abs(d - 0.42)) * (0.9 + 0.5 * beat) + 0.14); }
	else if (m == 4) { g = vec3(0.35, 0.55, 1.0) * (0.10 + frame * 0.35); }
	else if (m == 5) { g = vec3(1.0, 0.08, 0.05) * (0.35 + frame + 0.35 * beat); }
	else if (m == 6) { g = vec3(0.2, 0.95, 1.0) * (0.25 + frame * (0.8 + 0.6 * beat)); }
	else if (m == 7) {
		float sd = star5(vec2(f.x - 0.5, 0.5 - f.y), 0.36, 0.45);
		g = vec3(1.0, 0.72, 0.08) * smoothstep(0.0, -0.02, sd) * (1.05 + 0.3 * beat);
		ink = smoothstep(0.055, 0.025, abs(sd));       // a dark rim: it reads on a light square too
	}
	ALBEDO = c * (1.0 - 0.88 * clamp(max(ink, max(g.r, max(g.g, g.b))), 0.0, 1.0));   // a mark covers the stone, so it reads on light squares too
	EMISSION = g * 0.62 + neon_tint * neon * smoothstep(0.05, 0.0, edge) * 0.5;
	ROUGHNESS = 0.38 + 0.25 * n;
	SPECULAR = 0.45;
}
"""
## Flames and sparks mix, never add: the view is see-through and an added one stands on a black box before the sky.
const FLAME_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	mat4 v = VIEW_MATRIX;
	vec3 right = normalize(vec3(v[0][0], 0.0, v[2][0]));
	MODELVIEW_MATRIX = v * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(cross(right, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	vec2 u = vec2(UV.x - 0.5, 1.0 - UV.y);
	float n = noise(vec2(u.x * 5.0 + seed, u.y * 4.0 - TIME * 3.2)) * 0.6 + noise(vec2(u.x * 11.0, u.y * 9.0 - TIME * 5.0 + seed)) * 0.4;
	float w = 0.30 * (1.0 - u.y) * smoothstep(0.0, 0.18, u.y + 0.06);
	float a = smoothstep(w, w * 0.2, abs(u.x + (n - 0.5) * 0.30 * u.y)) * smoothstep(1.0, 0.45, u.y + n * 0.35);
	ALBEDO = mix(vec3(1.0, 0.25, 0.03), vec3(1.0, 0.8, 0.35), a * (1.0 - u.y)) * 1.4;
	ALPHA = a;
}
"""
const RING_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float t = 0.0;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = smoothstep(0.22, 0.0, abs(d - t * 0.85)) * (1.0 - t);
	ALBEDO = tint * 1.4;
	ALPHA = a;
}
"""

## Everything in this world is painted by a shader of our own, made through warm_start.gd (`_shader`): on a first start
## they are compiled on the side while a line and a bar show, and the picture never stands still (2027-01-01: it did,
## 15 s at the Landing and 9 s more at the first fight). A StandardMaterial3D, a Label3D or a Sprite3D would bring an
## engine shader that the first draw has to wait for: none of them here.
const SOLID_CODE := """
shader_type spatial;
uniform vec3 albedo : source_color = vec3(1.0);
uniform float metallic = 0.0;
uniform float roughness = 1.0;
uniform float glow = 0.0;      // 1: the colour as it is, unlit (the letters on the rim)
void fragment() {
	ALBEDO = albedo * (1.0 - glow);
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.5 * (1.0 - glow);
	EMISSION = albedo * glow;
}
"""
## A soft round spot that faces the camera: sparks, dust, the spell's ball.
const SOFT_CODE := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float own = 0.0;       // 1: times the particle's own colour
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	float r = clamp(distance(UV, vec2(0.5)) * 2.0, 0.0, 1.0);
	float a = r < 0.25 ? mix(1.0, 0.7, r * 4.0) : mix(0.7, 0.0, (r - 0.25) / 0.75);
	vec4 c = tint * mix(vec4(1.0), COLOR, own);
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a * a, 0.0, 1.0);
}
"""
## A flat chess sign over a figure (Options > Show): one of the twelve on the sheet, facing the camera.
const SIGN_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);      // where it is on the sheet: corner, size (0..1)
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec4 c = texture(sheet, part.xy + UV * part.zw);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
"""

var vp: SubViewport
var area := Rect2(0.02, 0.12, 0.96, 0.76)     # the part of the view the board may use, 0..1
var interactive := true
var full_fights := true
var fight_camera := true
var flipped := false                          # Dark at the bottom
var lazy := 1                                 # a standing figure moves every `lazy`-th frame (1: owner 2027-01-01, idle smoother)
var figures := {}                             # Vector2i -> Figure
var legal: Array = []                         # squares a picked figure may go to: these win a tap
var spin := 0.0                               # the Landing's slow turn, radians a second
var pace := 1.0                               # animation speed: 1 full, 2.5 fast
var plain := false                            # animation off: a move is simply made (no walk, fight, sound of battle or sparks)

var cam: Camera3D
var _stage: Node3D                            # the board and its frame, built for squares of 1 and scaled by CELL
var _board_mat: ShaderMaterial
var _plan: Array = []
var _walks: Array = []
var _fades: Array = []                        # [figure, start, end]
var _clock := 0.0
var _end := -1.0
var _rush := 1.0
var _time := 0.0
var _frame := 0
var _loose: Array = []                        # figures on their way out
var _yaw := 0.0
var _pitch := HOME_PITCH
var _zoom := 1.0
var _base := Vector3.ZERO                     # fitted: distance, h offset, v offset
var _fit_key := ""
var _focus := Vector3.ZERO
var _close := 0.0                             # 0 the whole board .. 1 at the fight
var _close_to := 0.0
var _fight_yaw := 0.0
var _span := 0.8                              # how far apart the two fighters stand
var _tall := 1.1                              # the taller of the two
var _shake := 0.0
var _sparks: Array = []
var _next_fx := {}
var _dust: Array = []
var _chunks: Array = []
var _rings: Array = []                        # [mesh, start or -1]
var _orb: Node3D
var _orb_shapes := {}                         # a set's "bolt": what its ranged pieces throw
var _orb_way: Array = []                      # [from, to, start, end]
var _down := Vector2.ZERO
var _pressed := false
var _dragging := false
var _touches := {}
var _marks := PackedInt32Array()
var _signs := {}                              # Figure -> its sign (a MeshInstance3D)
var _sign_mats := {}                          # type * army -> ShaderMaterial
var _sign_mesh: QuadMesh
var signs_on := false
var plain_windows := false                    # true: no see-through windows (pictures of a set)
var _kinds := {}                              # [square, type, army] -> variant, while figures are made anew
## The game holds the world while a first start makes its shaders (warm_start.gd): nothing moves, no tap counts, and
## no figure gets a paint of its own (Figure.quiet), which would stop the picture until that shader is done.
var held := false:
	set(v):
		held = v
		Figure.quiet = v
var _spares: Node3D = null                    # stand_ins()
var _letters: Array = []                      # the a-h and 1-8 on the board's rim

func _init() -> void:
	_marks.resize(64)
	_build_stage()

static func spot(sq: Vector2i) -> Vector3:
	return Vector3(sq.y - 3.5, 0.0, sq.x - 3.5) * CELL

static func home_angle(army: int) -> float:
	return PI if army > 0 else 0.0

static func angle_to(a: Vector3, b: Vector3) -> float:
	return atan2(b.x - a.x, b.z - a.z)

# ---------- the stage ----------

func _build_stage() -> void:
	cam = Camera3D.new()
	cam.fov = 30.0      # a long lens: the far squares stay big
	cam.near = 0.2
	cam.far = 115.0
	add_child(cam)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("93a5d8")
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.62, 0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 44.0 * CELL
	add_child(sun)

	_stage = Node3D.new()
	_stage.scale = Vector3.ONE * CELL
	add_child(_stage)
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	top.mesh = pm
	_board_mat = ShaderMaterial.new()
	_board_mat.shader = _shader("board", BOARD_CODE)
	top.material_override = _board_mat
	_stage.add_child(top)
	var wood := _solid(Color("3a2418"), 0.0, 0.5)
	var gold := _solid(Color("d9a53a"), 0.7, 0.35)
	var stone := _solid(Color("3b3a47"), 0.0, 0.9)
	_ink = _solid(Color("e6c583"), 0.0, 1.0, 1.0)
	for i in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * i)
		_block(Vector3(8.7, 0.34, 0.34), turn * Vector3(0, -0.13, 4.19), turn, wood)
		_block(Vector3(8.1, 0.05, 0.05), turn * Vector3(0, 0.0, 4.02), turn, gold)
		_block(Vector3(8.72, 0.05, 0.05), turn * Vector3(0, 0.0, 4.35), turn, gold)
		var corner := turn * Vector3(4.33, 0, 4.33)
		_block(Vector3(0.48, 0.5, 0.48), corner + Vector3(0, -0.12, 0), turn, stone)
		_brazier(corner, stone, i)
	_block(Vector3(8.9, 0.5, 8.9), Vector3(0, -0.55, 0), Basis(), stone)
	_block(Vector3(9.3, 0.6, 9.3), Vector3(0, -1.1, 0), Basis(), stone)
	for i in 8:
		for near in [1.0, -1.0]:
			_letter("abcdefgh"[i], Vector3(i - 3.5, 0.045, 4.19 * near), near)
			_letter(str(8 - i), Vector3(4.19 * near, 0.045, i - 3.5), near)

	for i in 4:
		_sparks.append(_burst(14, 0.45, _glow_quad(0.07, Color(1.0, 0.8, 0.35)), 2.6, -5.0, 70.0))
		_dust.append(_burst(12, 0.8, _puff_quad(), 1.0, 0.5, 85.0))
		var ring := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(2.4, 2.4)
		ring.mesh = q
		var rm := ShaderMaterial.new()
		rm.shader = _shader("ring", RING_CODE)
		ring.material_override = rm
		ring.visible = false
		add_child(ring)
		_rings.append([ring, -1.0])
	for army in [1, -1]:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.13, 0.11, 0.12)
		bm.material = _solid(Figure.LOOK[army].metal.lerp(Figure.LOOK[army].deep, 0.35))
		_chunks.append(_burst(18, 1.0, bm, 2.4, -7.0, 60.0))
	_orb = Node3D.new()
	_orb.visible = false
	var ball := MeshInstance3D.new()
	ball.mesh = _glow_quad(0.62, Color(0.55, 0.75, 1.0))
	_orb.add_child(ball)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.5, 0.7, 1.0)
	lamp.omni_range = 2.5
	lamp.light_energy = 2.0
	_orb.add_child(lamp)
	_orb_shapes = {"orb": ball, "lamp": lamp}
	var hard := SphereMesh.new()                       # a ball, a snowball, a bomb
	hard.radius = 0.15
	hard.height = 0.3
	hard.radial_segments = 14
	hard.rings = 8
	var star := PrismMesh.new()                         # a throwing star: two flat triangles
	star.size = Vector3(0.42, 0.40, 0.03)
	for shape in [["ball", [hard]], ["star", [star, star]]]:
		var it := Node3D.new()
		for i in shape[1].size():
			var mi := MeshInstance3D.new()
			mi.mesh = shape[1][i]
			mi.material_override = _solid(Color.WHITE, 0.3 if shape[0] == "star" else 0.0, 0.5)
			mi.rotation.z = PI * i
			it.add_child(mi)
		it.visible = false
		_orb.add_child(it)
		_orb_shapes[shape[0]] = it
	add_child(_orb)

static var _shaders := {}
func _shader(name: String, code: String) -> Shader:
	if not _shaders.has(name):
		var s := Shader.new()
		Warm.code(s, code)
		_shaders[name] = s
	Warm.need(_shaders[name])
	return _shaders[name]

## A plain lit surface. `glow` 1 = its colour unlit.
func _solid(tint: Color, metallic: float = 0.0, roughness: float = 1.0, glow: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("solid", SOLID_CODE)
	m.set_shader_parameter("albedo", tint)
	m.set_shader_parameter("metallic", metallic)
	m.set_shader_parameter("roughness", roughness)
	m.set_shader_parameter("glow", glow)
	return Warm.watch(m)

func _soft(tint: Color, own: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("soft", SOFT_CODE)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("own", 1.0 if own else 0.0)
	return Warm.watch(m)

func _block(size: Vector3, at: Vector3, turn: Basis, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.transform = Transform3D(turn, at)
	_stage.add_child(m)

var _ink: ShaderMaterial
static var _glyphs := {}
func _letter(text: String, at: Vector3, near: float) -> void:
	if not _glyphs.has(text):
		var tm := TextMesh.new()
		tm.text = text
		tm.font_size = 48
		tm.pixel_size = 0.0052
		tm.depth = 0.0
		_glyphs[text] = tm
	var l := MeshInstance3D.new()
	l.mesh = _glyphs[text]
	l.material_override = _ink
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.position = at
	l.rotation = Vector3(-PI * 0.5, 0.0 if near > 0.0 else PI, 0)
	_stage.add_child(l)
	_letters.append(l)

## The letters and numbers on the rim (Options > Show > Coordinates).
## The squares' colours: {} = the board as it was built; a look of chess_3d_styles.gd; `glow` = the Skull look's lit lines.
func set_board_look(style: Dictionary, glow: bool = false) -> void:
	if _board_mat == null:
		return
	if style.is_empty():
		for key in ["light_a", "light_b", "dark_a", "dark_b"]:
			_board_mat.set_shader_parameter(key, null)
	else:
		var l: Color = (style.light as Color).srgb_to_linear()
		var d: Color = (style.dark as Color).srgb_to_linear()
		var lift := 2.2 if glow else 1.0               # the neon board's two blues are close: the light one is lifted
		_board_mat.set_shader_parameter("light_a", Vector3(l.r, l.g, l.b) * 0.44 * lift)
		_board_mat.set_shader_parameter("light_b", Vector3(l.r, l.g, l.b) * 0.60 * lift)
		_board_mat.set_shader_parameter("dark_a", Vector3(d.r, d.g, d.b) * 0.40)
		_board_mat.set_shader_parameter("dark_b", Vector3(d.r, d.g, d.b) * 0.62)
	_board_mat.set_shader_parameter("neon", 1.0 if glow else 0.0)
	if glow and style.has("frame"):
		var fcol: Color = style.frame
		_board_mat.set_shader_parameter("neon_tint", Vector3(fcol.r, fcol.g, fcol.b))

func set_coords(on: bool) -> void:
	for l in _letters:
		l.visible = on

func _brazier(at: Vector3, stone: Material, i: int) -> void:
	var bowl := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.22
	c.bottom_radius = 0.11
	c.height = 0.24
	c.radial_segments = 10
	bowl.mesh = c
	bowl.material_override = stone
	bowl.position = at + Vector3(0, 0.25, 0)
	_stage.add_child(bowl)
	var fire := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.52, 0.7) * CELL      # its shader faces the camera and knows no scale
	fire.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _shader("flame", FLAME_CODE)
	m.set_shader_parameter("seed", i * 3.7)
	fire.material_override = m
	fire.position = at + Vector3(0, 0.68, 0)
	_stage.add_child(fire)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ff9a45")
	lamp.light_energy = 1.6
	lamp.omni_range = 4.2 * CELL
	lamp.position = at + Vector3(0, 0.9, 0)
	_stage.add_child(lamp)

func _glow_quad(size: float, tint: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _soft(tint * 1.6)
	return q

func _puff_quad() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45)
	q.material = _soft(Color(0.72, 0.66, 0.6, 0.35), true)
	return q

func _burst(count: int, life: float, mesh: Mesh, speed: float, fall: float, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = life
	p.mesh = mesh
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, fall, 0)
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var c := Curve.new()
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(0.6, 0.8))
	c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

# ---------- the position ----------

func clear_plan() -> void:
	_plan = []
	_walks = []
	_fades = []
	_end = -1.0
	_rush = 1.0
	_close_to = 0.0
	_duel = []
	_orb.visible = false
	_orb_way = []
	for f in _loose:
		_drop(f)
	_loose = []

## Another set on the board: its figures stand where the old ones stood (a move being shown is finished first).
func use_set(k: Dictionary) -> void:
	if busy():
		finish()
	clear_plan()
	var stood := {}
	_kinds = {}
	for sq in figures:
		stood[sq] = [figures[sq].type, figures[sq].side]
		_kinds[[sq, figures[sq].type, figures[sq].side]] = figures[sq].variant
		_drop(figures[sq])
	figures = {}
	Figure.use(k)
	for i in 2:
		var army: int = [1, -1][i]
		((_chunks[i] as CPUParticles3D).mesh as BoxMesh).material.set_shader_parameter("albedo", Figure.LOOK[army].metal.lerp(Figure.LOOK[army].deep, 0.35))
	for sq in stood:
		_place(sq, stood[sq][0], stood[sq][1])
	_kinds = {}
	if _sheet != null:
		_sheet.get_child(0).queue_redraw()
		_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

## The set's own sound for one of ours, if it names one.
func _sfx(id: String) -> String:
	return str(Figure.kit.get("sfx", {}).get(id, id))

func _drop(f) -> void:
	if is_instance_valid(f):
		_signs.erase(f)
		f.queue_free()

## Puts every figure on its square at once.
func show_board(board: Array) -> void:
	clear_plan()
	_kinds = {}
	for sq in figures:
		_kinds[[sq, figures[sq].type, figures[sq].side]] = figures[sq].variant
		_drop(figures[sq])
	figures = {}
	for r in 8:
		for c in 8:
			if int(board[r][c]) != 0:
				_place(Vector2i(r, c), absi(int(board[r][c])), signi(int(board[r][c])))
	_kinds = {}

## Which of its variants a piece is: the one it was before (`_kinds`, after an undo or a new set), else by its file.
func _place(sq: Vector2i, type: int, army: int) -> Figure:
	var f := Figure.new()
	add_child(f)
	f.setup(type, army, _kinds.get([sq, type, army], sq.y))
	f.position = spot(sq)
	f.facing = home_angle(army)
	f.rotation.y = f.facing
	figures[sq] = f
	_add_sign(f)
	return f

func set_signs(on: bool) -> void:
	signs_on = on
	for f in _signs:
		_signs[f].queue_free()
	_signs = {}
	for sq in figures:
		_add_sign(figures[sq])

func _add_sign(f: Figure) -> void:
	if not signs_on:
		return
	if _sign_mesh == null:
		_sign_mesh = QuadMesh.new()
		_sign_mesh.size = Vector2(96, 96) * 0.0052 * CELL
	var s := MeshInstance3D.new()
	s.mesh = _sign_mesh
	s.material_override = _sign_paint(f.type, f.side)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position = Vector3(0, f.height() + 0.25, 0)
	f.add_child(s)
	_signs[f] = s

## The paint of one sign: its part of the sheet.
func _sign_paint(type: int, army: int) -> ShaderMaterial:
	var key := type * army
	if not _sign_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = _shader("sign", SIGN_CODE)
		m.set_shader_parameter("sheet", _sign_sheet().get_texture())
		m.set_shader_parameter("part", Vector4((type - 1) / 6.0, 0.0 if army > 0 else 0.5, 1.0 / 6.0, 0.5))
		_sign_mats[key] = Warm.watch(m)
	return _sign_mats[key]

## What only a fight or an option would bring, so that a first start makes those shaders too (warm_start.gd): a figure
## in its everyday paint, one in the paint of a falling figure, a sign. Nobody sees them; `drop_stand_ins` afterwards.
func stand_ins() -> void:
	if _spares != null:
		return
	_spares = Node3D.new()
	_spares.visible = false
	add_child(_spares)
	for army in [1, -1]:
		var f := Figure.new()
		_spares.add_child(f)
		f.setup(Figure.PAWN, army)
		if army < 0:
			f.fall_paint()
	for t in 6:
		for army in [1, -1]:
			_sign_paint(t + 1, army)
	var s := MeshInstance3D.new()
	if _sign_mesh == null:
		_sign_mesh = QuadMesh.new()
		_sign_mesh.size = Vector2(96, 96) * 0.0052 * CELL
	s.mesh = _sign_mesh
	s.material_override = _sign_paint(Figure.PAWN, 1)
	_spares.add_child(s)

func drop_stand_ins() -> void:
	if _spares != null:
		_spares.queue_free()
		_spares = null

## The flat chess signs, drawn once into one picture (6 pieces x 2 armies).
var _sheet: SubViewport = null
func _sign_sheet() -> SubViewport:
	if _sheet == null:
		_sheet = SubViewport.new()
		_sheet.size = Vector2i(576, 192)
		_sheet.transparent_bg = true
		_sheet.disable_3d = true
		_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
		var c := Control.new()
		c.size = Vector2(576, 192)
		c.draw.connect(func():
			for t in 6:
				for k in 2:
					Signs.draw(c, t + 1, k == 0, Rect2(t * 96 + 8, k * 96 + 8, 80, 80), sign_look(1 if k == 0 else -1)))
		_sheet.add_child(c)
		add_child(_sheet)
	return _sheet

static func sign_look(army: int) -> Dictionary:
	return Figure.sign_look(Figure.LOOK[army].cloth, army > 0)

## The armies' colours. `army` = the player's; the other side takes the colour that stands out against it.
func paint(color: int, army: int) -> void:
	Figure.paint(color, army)
	for f in figures.values() + _loose:
		if is_instance_valid(f):
			f.repaint()
	if _sheet != null:
		_sheet.get_child(0).queue_redraw()
		_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

func busy() -> bool:
	return _end >= 0.0

# ---------- marks on the squares ----------

func set_marks(marks: Dictionary) -> void:
	_marks.fill(0)
	for sq in marks:
		_marks[sq.x * 8 + sq.y] = marks[sq]
	_board_mat.set_shader_parameter("marks", _marks)
	for sq in figures:
		figures[sq].set_glow(1.0 if marks.get(sq, 0) in [Mark.PICKED, Mark.HINT] else 0.0)

func mark_at(sq: Vector2i) -> int:
	return _marks[sq.x * 8 + sq.y]

# ---------- a move, as a plan ----------

func _at(t: float, what: Callable) -> void:
	_plan.append([t, what])

func _sound(t: float, id0: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var id := _sfx(id0)
	if plain:
		return
	_at(t, SoundLib.play.bind(self, id, db, "game", pitch * randf_range(0.94, 1.06)))

## Figure walks a -> b from second t on; returns when it gets there.
## `arc`: how high it jumps; `bow`: how far it goes round something in its way.
func _walk(t: float, f: Figure, a: Vector3, b: Vector3, arc: float = 0.0, bow: Vector3 = Vector3.ZERO) -> float:
	var d := a.distance_to(b)
	if d < 0.03:
		return t
	var run := d > 1.6 * CELL or arc > 0.0
	var secs := 0.30 + d * (0.30 if run else 0.46)
	_at(t, func(): f.play("run" if run else "walk", 1.35 if run else 1.6))
	if bow != Vector3.ZERO:
		secs *= 1.35
	_walks.append([f, a, b, t, t + secs, arc, bow])
	if arc > 0.0:
		_at(t + 0.1, func(): f.play("jump", 1.0))
	if f.cfg.heavy:
		var s := t + 0.2
		while s < t + secs:
			_sound(s, "impact/footstep_concrete", 0.0, 0.6)
			s += 0.32
	else:
		var s := t + 0.12
		while s < t + secs:
			_sound(s, "impact/footstep_concrete", -10.0, 1.0)
			s += 0.21
	return t + secs

func _settle_figure(t: float, f: Figure) -> void:
	_at(t, func():
		f.facing = home_angle(f.side)
		f.rest())

## A move as the match tells it (chess_3d_match.gd): one turn = its events. The view needs nothing else.
func play(t: Dictionary) -> void:
	var rec := {"captured_piece": 0, "captured_square": NONE, "is_castle": false, "castle_rook_from": NONE, "castle_rook_to": NONE,
		"is_en_passant": false, "promoted": false, "promotion_piece": 0, "check": NONE, "over": 0}
	for ev in t.get("events", []):
		match str(ev.type):
			"move":
				rec["from"] = ev.from
				rec["to"] = ev.to
				rec["piece"] = ev.piece
			"capture":
				rec["captured_piece"] = ev.victim
				rec["captured_square"] = ev.square
				rec["is_en_passant"] = ev.en_passant
			"castle":
				rec["is_castle"] = true
				rec["castle_rook_from"] = ev.rook_from
				rec["castle_rook_to"] = ev.rook_to
			"promote":
				rec["promoted"] = true
				rec["promotion_piece"] = ev.into
			"check":
				rec["check"] = ev.king
			"mate":
				rec["over"] = ev.winner
	if rec.has("from"):
		play_move(rec)

## `rec` = the engine's move record + "check" (square of a king now attacked, or NONE) and "over" (winner or 0).
func play_move(rec: Dictionary) -> void:
	if busy():
		finish()
	_clock = 0.0
	_rush = pace
	var from: Vector2i = rec.from
	var to: Vector2i = rec.to
	var f: Figure = figures[from]
	figures.erase(from)
	var victim: Figure = null
	if int(rec.captured_piece) != 0:
		victim = figures[rec.captured_square]
		figures.erase(rec.captured_square)
		_loose.append(victim)
	figures[to] = f
	var a := spot(from)
	var b := spot(to)
	var t := 0.05
	_at(0.0, func(): f.facing = angle_to(a, b))
	if victim != null:
		t = _fight(t, f, victim, a, b)
	else:
		t = _walk(t, f, a, b, 0.95 if f.cfg.leaps else 0.0)
	_settle_figure(t, f)
	if rec.is_castle:
		var rf: Vector2i = rec.castle_rook_from
		var rt: Vector2i = rec.castle_rook_to
		var rook: Figure = figures[rf]
		figures.erase(rf)
		figures[rt] = rook
		var t2 := t + 0.05
		_at(t2, func(): rook.facing = angle_to(spot(rf), spot(rt)))
		t2 = _walk(t2, rook, spot(rf), spot(rt), 0.0, Vector3(0, 0, signf(spot(rf).z)) * 0.98 * CELL)      # round the king, along the board's edge (he is too tall to jump over)
		_boom(t2, spot(rt), 0.4)
		_settle_figure(t2, rook)
		t = t2 + 0.1
	if rec.promoted:
		t = _promote(t + 0.1, f, to, int(rec.promotion_piece))
	if rec.get("check", NONE) != NONE:
		var k: Figure = figures.get(rec.check)
		if k != null and int(rec.get("over", 0)) == 0:
			_at(t, func(): k.play("hit2"))
			_sound(t, "impact/bell_heavy", -4.0)
			_at(t + 0.75, func(): k.rest())
			t += 0.3
	if int(rec.get("over", 0)) != 0:
		t = _surrender(t + 0.2, int(rec.over))
	_end = t + 0.08
	if plain:                      # one knock of wood, and everything is where it ends up (not inside this call: the screen finishes its turn first)
		SoundLib.play(self, "impact/wood_medium" if victim != null else "impact/wood_light", 0.0, "game")
		_finish_plain.call_deferred()

func _finish_plain() -> void:
	finish()
	_shake = 0.0
	_close = 0.0

## An end that is no move (time ran out, a player gave up): the beaten king falls all the same.
func give_up(winner: int) -> void:
	if winner == 0:
		return
	if busy():
		finish()
	_clock = 0.0
	_rush = 1.0
	_end = _surrender(0.1, winner) + 0.08

## The beaten king falls, the winners cheer.
func _surrender(t: float, winner: int) -> float:
	var king: Figure = null
	for sq in figures:
		var g: Figure = figures[sq]
		if g.type == Figure.KING and g.side == -winner:
			king = g
	if king != null:
		var p := king.position
		_look(t, p, 0.0, 0.8, king.height())
		_at(t, func(): king.play("hit2"))
		_at(t + 0.7, func(): king.play("death2"))
		_sound(t + 1.0, "creature/grunt", -4.0, 0.8)
		_sound(t + 1.7, "sword/clash", -3.0, 0.7)
	_at(t + 1.2, func():
		for sq in figures:
			if figures[sq].side == winner:
				figures[sq].play("cheer", randf_range(0.9, 1.15), 0.3))
	_at(t + 2.6, func(): _close_to = 0.0)
	return t + 3.0

func _promote(t: float, f: Figure, sq: Vector2i, into: int) -> float:
	_at(t, func():
		f.play("cheer", 1.3)
		f.set_glow(2.0))
	_ring_at(t, spot(sq), Figure.LOOK[f.side].edge)
	_sound(t, "sword/draw_rpg", -2.0)
	_at(t + 0.7, func():
		_puff(spot(sq) + Vector3(0, 0.3, 0))
		_drop(f)
		figures.erase(sq)
		var g := _place(sq, into, f.side)
		g.play("cheer", 1.2))
	_ring_at(t + 0.7, spot(sq), Figure.LOOK[f.side].edge)
	_at(t + 1.7, func(): figures[sq].rest())
	return t + 1.8

func _look(t: float, at: Vector3, yaw: float, span: float = 0.8, tall: float = 1.1) -> void:
	if not fight_camera:
		return
	_at(t, func():
		_focus = at + Vector3(0, 0.47 if tall < 1.2 else tall * 0.43, 0)
		_tall = tall
		_fight_yaw = yaw
		_span = span
		_close_to = 1.0)

func _fight(t: float, f: Figure, v: Figure, a: Vector3, b: Vector3) -> float:
	var vp3 := v.position                    # en passant: not the square the pawn ends on
	var dir := (vp3 - a)
	var gap := dir.length()
	dir = dir / gap
	var mage: bool = f.cfg.ranged
	var reach := minf(gap, 1.9) if mage else minf(CELL, f.half() + v.half())
	var p := vp3 - dir * reach
	var arc := 0.55 if f.cfg.leaps else 0.0
	_at(t, func():
		_duel = [f, v]
		f.facing = angle_to(a, vp3))
	if full_fights:
		# seen from the side that keeps the player's own view: never from behind the board
		var side_on := atan2(dir.x, dir.z) + PI * 0.5
		var mine := _yaw
		var d := wrapf(side_on - mine, -PI * 0.5, PI * 0.5)     # either flank will do: the nearer one
		_look(t + 0.1, (p + vp3) * 0.5, clampf(d, -0.8, 0.8), reach, maxf(f.height(), v.height()))
	var there := _walk(t, f, a, p, arc if gap - reach > 0.5 else 0.0)
	_at(maxf(t, there - 0.45), func():
		v.facing = angle_to(vp3, p)
		v.play(v.cfg.guard, 1.0, 0.2))
	t = there + 0.12
	if mage:
		t = _spell(t, f, v, p, vp3)
	else:
		var rounds: Array = Figure.kit.signature.get("%d>%d" % [f.type, v.type], Figure.kit.fight[f.type])
		var answer: String = Figure.kit.answer[v.type]
		if not full_fights:
			rounds = [rounds[-1]]
		for i in rounds.size():
			if i == rounds.size() - 1 and full_fights and answer != "":
				t = _blow(t, v, f, answer, "block", vp3, p)
				_at(t, func(): f.play("guard", 1.0, 0.1))
			t = _blow(t, f, v, rounds[i][0], rounds[i][1], p, vp3)
	_at(t, func():
		_close_to = 0.0
		_duel = []
		f.facing = angle_to(p, b))
	return _walk(t, f, p, b)

## One blow; returns when the next one may start.
func _blow(t: float, who: Figure, other: Figure, clip: String, effect: String, at: Vector3, target: Vector3) -> float:
	var speed := 1.15
	var land := t + who.blow(clip) / speed
	var push := (target - at).normalized()
	var spark := at.lerp(target, 0.62) + Vector3(0, clampf(minf(who.height(), other.height()) * 0.5, 0.45, 1.5), 0)
	_at(t, func(): who.play(clip, speed, 0.1))
	var heavy: bool = who.cfg.heavy
	if clip == "butt":
		_sound(t, "creature/grunt", -6.0, 1.2)
	elif not heavy:
		_sound(maxf(t, land - 0.16), "sword/swing_katana", -4.0, 0.9)
	else:
		_sound(maxf(t, land - 0.2), "sword/swing_axe", -6.0, 0.8)
	match effect:
		"block":
			_at(land, func():
				other.play(other.cfg.block, 1.2, 0.05)
				_spark(spark))
			if heavy or other.cfg.stone:
				_sound(land, "impact/metal_heavy", -2.0, 0.8)
			else:
				_sound(land, "sword/clash", -3.0)
			_push(land, other, target, target + push * 0.07)
			return land + 0.5
		"hit":
			_at(land, func():
				other.play("hit", 1.0, 0.05)
				_puff(spark - Vector3(0, 0.2, 0)))
			_sound(land, "impact/metal_medium", -3.0, 0.8)
			_flash(land, other)
			return land + 0.55
	_kill(land, other, target, push, heavy)
	return maxf(land + 0.5, t + who.length(clip) / speed * 0.72)

func _push(t: float, f: Figure, a: Vector3, b: Vector3) -> void:
	_walks.append([f, a, b, t, t + 0.12, 0.0])
	_walks.append([f, b, a, t + 0.16, t + 0.36, 0.0])

func _flash(t: float, f: Figure) -> void:
	_at(t, func(): f.set_flash(0.7))
	_at(t + 0.09, func(): f.set_flash(0.0))

func _kill(t: float, v: Figure, at: Vector3, push: Vector3, heavy: bool) -> void:
	_flash(t, v)
	_sound(t, "sword/clash_axe", 0.0, 0.8)
	if v.cfg.stone:                          # stone falls to pieces
		_at(t, func():
			v.play("hit", 0.6, 0.05)
			_chunk(v.side, at + Vector3(0, v.height() * 0.5 - 0.55, 0))
			_shake = 0.09)
		_sound(t + 0.03, "impact/mining", 0.0, 0.7)
		_boom(t + 0.12, at, 0.8)
		_fades.append([v, t + 0.05, t + 0.55])
		return
	_at(t, func():
		v.play(str((v.cfg.deaths as Array).pick_random()), 1.3, 0.05)
		_puff(at + Vector3(0, v.height() * 0.3, 0))
		_shake = 0.12 if heavy else 0.035)
	_walks.append([v, at, at + push * (0.30 if heavy else 0.16), t, t + 0.3, 0.0])
	if not v.cfg.quiet:
		_sound(t + 0.05, "creature/grunt", -5.0, 1.0)
	if heavy:
		_boom(t, at, 1.0)
	_fades.append([v, t + 0.65, t + 1.55])

func _spell(t: float, f: Figure, v: Figure, p: Vector3, target: Vector3) -> float:
	var above := p + Vector3(0, f.height() + 0.14, 0)
	var head := p + (target - p).normalized() * 0.34 + Vector3(0, f.height() * 0.72, 0)
	var into := target + Vector3(0, clampf(v.height() * 0.5, 0.45, 1.6), 0)
	_at(t, _bolt.bind(f))
	if full_fights:
		_at(t, func(): f.play("cast", 1.3))
		_at(t + 0.25, func():
			_orb.visible = true
			_orb.position = above
			_orb.scale = Vector3.ONE * 0.4)
		_orb_way.append([above, head, t + 0.25, t + 0.95, 0.4, 1.0])
		_sound(t + 0.2, "scifi/force_field", -6.0, 1.3)
		t += 0.95
	_at(t, func(): f.play("shoot", 1.0, 0.08))
	t += 0.22
	var fly := 0.16 + p.distance_to(target) * 0.12
	_at(t, func(): _orb.visible = true)
	_orb_way.append([head, into, t, t + fly, 1.0, 1.15])
	_sound(t, "scifi/laser_large", -8.0, 0.6)
	t += fly
	_at(t, func():
		_orb.visible = false
		_spark(into))
	_boom(t, target, 0.7)
	_kill(t, v, target, (target - p).normalized(), false)
	return t + 0.75

## What this figure throws ("bolt" in set.json: {"shape": "orb" | "ball" | "star", "color": "rrggbb"}; its army's light if it says nothing).
func _bolt(f: Figure) -> void:
	var b: Dictionary = f.cfg.bolt
	var shape := str(b.get("shape", "orb"))
	if not _orb_shapes.has(shape) or shape == "lamp":
		shape = "orb"
	var tint := Color(0.55, 0.75, 1.0)
	if b.has("color") and Color.html_is_valid(str(b.color)):
		tint = Color(str(b.color))
	for key in _orb_shapes:
		_orb_shapes[key].visible = key == shape or (key == "lamp" and shape == "orb")
	if shape == "orb":
		((_orb_shapes.orb as MeshInstance3D).mesh as QuadMesh).material.set_shader_parameter("tint", tint * 1.6)
		(_orb_shapes.lamp as OmniLight3D).light_color = tint
	else:
		for mi in _orb_shapes[shape].get_children():
			mi.material_override.set_shader_parameter("albedo", tint)

func _boom(t: float, at: Vector3, loud: float) -> void:
	_ring_at(t, at, Color(1.0, 0.75, 0.45))
	_at(t, func():
		_puff(at + Vector3(0, 0.1, 0))
		_shake = maxf(_shake, 0.07 * loud))
	_sound(t, "impact/plate_heavy", -4.0 + 4.0 * loud, 0.6)

func _pick_fx(pool: Array, key: String):
	var i: int = _next_fx.get(key, 0)
	_next_fx[key] = (i + 1) % pool.size()
	return pool[i]

func _spark(at: Vector3) -> void:
	if plain:
		return
	var p: CPUParticles3D = _pick_fx(_sparks, "s")
	p.position = at
	p.restart()

func _puff(at: Vector3) -> void:
	if plain:
		return
	var p: CPUParticles3D = _pick_fx(_dust, "d")
	p.position = at
	p.restart()

func _chunk(army: int, at: Vector3) -> void:
	if plain:
		return
	var p: CPUParticles3D = _chunks[0 if army > 0 else 1]
	p.position = at + Vector3(0, 0.55, 0)
	p.restart()

func _ring_at(t: float, at: Vector3, tint: Color) -> void:
	if plain:
		return
	_at(t, func():
		var r: Array = _pick_fx(_rings, "r")
		r[0].position = at + Vector3(0, 0.03, 0)
		r[0].material_override.set_shader_parameter("tint", tint)
		r[0].visible = true
		r[1] = _time)

# ---------- the clock ----------

## A tap during a fight: the rest of it runs four times as fast.
func rush() -> void:
	_rush = 4.0

## Runs what is left of the plan at once.
func finish() -> void:
	var guard := 0
	while busy() and guard < 4000:
		_run_plan(0.02)
		guard += 1

func _run_plan(dt: float) -> void:
	_clock += dt
	var due: Array = []
	var later: Array = []
	for e in _plan:
		(due if e[0] <= _clock else later).append(e)
	_plan = later
	for i in due.size():           # two steps of the same second keep the order they were planned in (the sort is not stable)
		due[i] = [due[i][0], i, due[i][1]]
	due.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	for e in due:
		e[2].call()
	var still: Array = []
	for w in _walks:
		if not is_instance_valid(w[0]):
			continue
		if _clock >= w[3]:
			var u := clampf((_clock - w[3]) / (w[4] - w[3]), 0.0, 1.0)
			var s := lerpf(u, smoothstep(0.0, 1.0, u), 0.6)
			w[0].position = w[1].lerp(w[2], s) + Vector3(0, sin(u * PI) * w[5], 0)
			if w.size() > 6 and w[6] != Vector3.ZERO:         # round something: it looks where it goes
				w[0].position += (w[6] as Vector3) * sin(s * PI)
				var way: Vector3 = (w[2] - w[1]) + (w[6] as Vector3) * PI * cos(s * PI)
				w[0].facing = atan2(way.x, way.z)
		if _clock < w[4]:
			still.append(w)
	_walks = still
	still = []
	for w in _orb_way:
		if _clock >= w[2]:
			var u := clampf((_clock - w[2]) / (w[3] - w[2]), 0.0, 1.0)
			_orb.position = w[0].lerp(w[1], u)
			_orb.scale = Vector3.ONE * lerpf(w[4], w[5], u)
			_orb.rotation = Vector3(0, 0, _clock * 14.0) if not _orb_shapes.orb.visible else Vector3.ZERO
		if _clock < w[3]:
			still.append(w)
	_orb_way = still
	still = []
	for w in _fades:
		if not is_instance_valid(w[0]):
			continue
		if _clock >= w[1]:
			w[0].set_gone(clampf((_clock - w[1]) / (w[2] - w[1]), 0.0, 1.0))
		if _clock >= w[2]:
			_loose.erase(w[0])
			_drop(w[0])
		else:
			still.append(w)
	_fades = still
	if _end >= 0.0 and _clock >= _end:
		if _plan.is_empty() and _walks.is_empty() and _fades.is_empty():
			_end = -1.0
			_rush = 1.0
			_close_to = 0.0
			settled.emit()

func _process(dt: float) -> void:
	if held:
		return
	dt = minf(dt, 0.1)
	_time += dt
	_frame += 1
	if busy():
		_run_plan(dt * _rush)
	var i := 0
	for sq in figures:
		var f: Figure = figures[sq]
		i += 1
		f.tick(dt * _rush, not f.at_rest() or (i + _frame) % lazy == 0)
	for f in _loose:
		if is_instance_valid(f):
			f.tick(dt * _rush, true)
	for r in _rings:
		if r[1] >= 0.0:
			var u: float = (_time - r[1]) / 0.55
			r[0].material_override.set_shader_parameter("t", minf(u, 1.0))
			if u >= 1.0:
				r[0].visible = false
				r[1] = -1.0
	_board_mat.set_shader_parameter("beat", 0.5 + 0.5 * sin(_time * 4.5))
	_yaw += spin * dt
	_shake = move_toward(_shake, 0.0, dt * 0.25)
	_close = lerpf(_close, _close_to, 1.0 - exp(-dt * (4.0 if _close_to > 0.0 else 3.0) * _rush))
	_aim()
	_windows()

# ---------- what stands behind a tall figure ----------

var _behind := {}                             # Figure -> [squares it hides, at most two]
var _duel: Array[Figure] = []                 # the two who fight now
var _open := {}                               # those who stand between them and the camera: their windows are open

## A king four times as tall as his pawn hides it from his own player. Where a tall figure stands before another one (or before a
## square the picked figure may go to), it gets a soft see-through window there. Who hides whom is asked ten times a second.
func _windows() -> void:
	_duel_windows()
	if plain_windows or busy() or not interactive or _close > 0.05:
		if not _behind.is_empty():
			for f in _behind:
				if is_instance_valid(f):
					f.set_holes([])
			_behind = {}
		return
	if _frame % 6 == 0:
		_who_hides()
	if _behind.is_empty():
		return
	var size := cam.get_viewport().get_visible_rect().size
	for f in _behind:
		if is_instance_valid(f):
			f.set_holes((_behind[f] as Array).map(func(sq): return _window(sq, size)))

## Onlookers who stand between the camera and a fight: one window over each of the two fighters.
func _duel_windows() -> void:
	var on := _close > 0.3 and not _duel.is_empty()
	if not on and _open.is_empty():
		return
	var now := {}
	if on:
		var eye := cam.global_position
		var size := cam.get_viewport().get_visible_rect().size
		for who in _duel:
			if not is_instance_valid(who):
				continue
			var mid := who.position + Vector3(0, who.height() * 0.5, 0)
			var at := cam.unproject_position(mid) / size
			var edge := cam.unproject_position(mid + cam.global_basis.y * (who.height() * 0.5 + 0.35)) / size
			for f in figures.values():
				if f in _duel or f.height() < 1.0:
					continue
				var pts := Geometry3D.get_closest_points_between_segments(f.position + Vector3(0, 0.25, 0), f.position + Vector3(0, f.height(), 0), eye, mid)
				if eye.distance_to(mid) - eye.distance_to(pts[1]) > 0.5 and pts[0].distance_to(pts[1]) < f.half() + who.height() * 0.5 + 0.3:
					now[f] = now.get(f, []) + [Vector4(at.x, at.y, maxf(absf(edge.y - at.y), 0.001), 0.9 * smoothstep(0.3, 0.7, _close))]
	for f in _open:
		if not now.has(f) and is_instance_valid(f):
			f.set_holes([])
	for f in now:
		f.set_holes(now[f])
	_open = now

func _window(sq: Vector2i, size: Vector2) -> Vector4:
	var g: Figure = figures.get(sq)
	var mid := spot(sq) + Vector3(0, minf(g.height(), 1.2) * 0.55 if g != null else 0.05, 0)
	var at := cam.unproject_position(mid) / size
	var edge := cam.unproject_position(mid + cam.global_basis.y * (0.50 if g != null else 0.34)) / size
	return Vector4(at.x, at.y, maxf(absf(edge.y - at.y), 0.001), 0.86)

func _who_hides() -> void:
	var now := {}
	var eye := cam.global_position
	var want: Array = legal.filter(func(sq): return not figures.has(sq))
	for sq in figures:
		if figures[sq].height() < 1.5:
			want.append(sq)
	for sq in figures:
		var f: Figure = figures[sq]
		if f.height() < 1.5 or mark_at(sq) == Mark.PICKED and legal.is_empty():
			continue
		var found: Array = []
		for other in want:
			if other == sq:
				continue
			var g: Figure = figures.get(other)
			var p := spot(other) + Vector3(0, g.height() * 0.6 if g != null else 0.05, 0)
			var pts := Geometry3D.get_closest_points_between_segments(f.position + Vector3(0, 0.25, 0), f.position + Vector3(0, f.height() * 0.95, 0), eye, p)
			var beyond := eye.distance_to(p) - eye.distance_to(pts[1])
			if beyond > 0.3 and pts[0].distance_to(pts[1]) < 0.36:
				found.append([beyond, other])
		if found.is_empty():
			continue
		found.sort_custom(func(x, y): return x[0] < y[0])          # the nearest behind it first
		now[f] = found.slice(0, 2).map(func(x): return x[1])
	for f in _behind:
		if not now.has(f) and is_instance_valid(f):
			f.set_holes([])
	_behind = now

# ---------- camera ----------

func set_view(yaw: float, pitch: float, zoom: float = 1.0) -> void:
	_yaw = yaw
	_pitch = pitch
	_zoom = zoom

func home_view() -> void:
	set_view(PI if flipped else 0.0, HOME_PITCH)

func _dir(yaw: float, pitch: float) -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

## Distance and offsets at which the whole board (figures included) fills `area`.
func _fit() -> void:
	var size := Vector2(vp.size) if vp != null else Vector2(400, 700)
	var turn := wrapf(_yaw, 0.0, PI * 0.5)
	var high := _crown()
	var key := "%s %s %.3f %.3f %.2f" % [size, area, turn, _pitch, high]
	if key == _fit_key or size.y < 8.0:
		return
	_fit_key = key
	var basis := Basis.looking_at(-_dir(_yaw, _pitch))
	var inv := basis.inverse()
	var pts: Array = []
	for x in [-4.45 * CELL, 4.45 * CELL]:
		for z in [-4.45 * CELL, 4.45 * CELL]:
			pts.append(inv * Vector3(x, -0.3, z))
			pts.append(inv * Vector3(x * 0.87, minf(high * 0.6, 2.3), z * 0.87))     # a corner tower
	for z in [-3.5 * CELL, 3.5 * CELL]:                  # a king at home
		pts.append(inv * Vector3(0.5 * CELL, high, z))
		pts.append(inv * Vector3(z, high, 0.5 * CELL))
	var tan_y := tan(deg_to_rad(cam.fov) * 0.5)
	var tan_x := tan_y * size.x / size.y
	var c := Vector2(area.get_center().x * 2.0 - 1.0, 1.0 - area.get_center().y * 2.0)
	var lo := 5.0
	var hi := 110.0
	var off := Vector2.ZERO
	for k in 18:
		var d := (lo + hi) * 0.5
		var a := Vector2(INF, INF)
		var b := Vector2(-INF, -INF)
		for p in pts:
			var q := Vector2(p.x / ((d - p.z) * tan_x), p.y / ((d - p.z) * tan_y))
			a = a.min(q)
			b = b.max(q)
		off = ((a + b) * 0.5 - c) * Vector2(d * tan_x, d * tan_y)
		if (b.x - a.x) <= area.size.x * 2.0 and (b.y - a.y) <= area.size.y * 2.0:
			hi = d
		else:
			lo = d
	_base = Vector3(hi, off.x, off.y)

## The top of the tallest figure of the set in use.
func _crown() -> float:
	var h := 1.5
	for army in Figure.kit.get("pieces", {}):
		for type in Figure.kit.pieces[army]:
			h = maxf(h, float(Figure.kit.pieces[army][type].height))
	return h

func _aim() -> void:
	_fit()
	var e := smoothstep(0.0, 1.0, _close)
	var yaw := _yaw + _fight_yaw * e
	var pitch := lerpf(_pitch, minf(_pitch, 0.50), e)
	var size := Vector2(vp.size) if vp != null else Vector2(400, 700)
	var near := maxf(maxf(6.8, (_tall + 1.1) / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * 0.85)), (_span + 1.7) / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * size.x / maxf(size.y, 1.0)))
	var dist := lerpf(_base.x / _zoom, near, e)
	var target := Vector3.ZERO.lerp(_focus, e)
	var basis := Basis.looking_at(-_dir(yaw, pitch))
	var off := Vector2(_base.y, _base.z) * (1.0 - e) / _zoom
	var jolt := Vector3(sin(_time * 71.0), cos(_time * 83.0), 0.0) * _shake
	cam.transform = Transform3D(basis, target + _dir(yaw, pitch) * dist + basis * (Vector3(off.x, off.y, 0) + jolt))

# ---------- touch and mouse ----------

func handle_input(ev: InputEvent) -> void:
	if held:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
		else:
			_touches.erase(ev.index)
		if _touches.size() > 1:
			_pressed = false
	elif ev is InputEventScreenDrag:
		if _touches.size() == 2 and _touches.has(ev.index):
			var other: Vector2 = _touches[_touches.keys()[1 if _touches.keys()[0] == ev.index else 0]]
			var was: float = other.distance_to(_touches[ev.index])
			_touches[ev.index] = ev.position
			if was > 20.0:
				zoom_by(other.distance_to(ev.position) / was)
	elif ev is InputEventMagnifyGesture:
		zoom_by(ev.factor)
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			zoom_by(1.08)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			zoom_by(1.0 / 1.08)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = ev.position
				_pressed = true
				_dragging = false
			else:
				if _pressed and not _dragging and interactive:
					var sq := pick(ev.position)
					if busy():
						rush()
					else:
						tapped.emit(sq)
				_pressed = false
	elif ev is InputEventMouseMotion and _pressed and _touches.size() < 2:
		if not _dragging and ev.position.distance_to(_down) > 14.0:
			_dragging = true
		if _dragging:
			_yaw -= ev.relative.x * 0.006
			_pitch = clampf(_pitch + ev.relative.y * 0.004, 0.45, 1.5)

func zoom_by(k: float) -> void:
	_zoom = clampf(_zoom * k, 0.8, 1.9)

## The square under a point of the view. What the player sees there counts: the figures on the line, the nearest first.
## One the picked figure may take wins; then a square it may go to; then the nearest figure. Tapping the picked figure
## again reaches the one behind it (a tall king hides his own pawn). NONE beside the board.
func pick(at: Vector2) -> Vector2i:
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	var floor_sq := NONE
	if d.y < -0.01:
		var p := o + d * (-o.y / d.y)
		var sq := Vector2i(int(floor(p.z / CELL + 4.0)), int(floor(p.x / CELL + 4.0)))
		if sq.x >= 0 and sq.x < 8 and sq.y >= 0 and sq.y < 8:
			floor_sq = sq
	for f in _behind:                          # through a window: what shows there
		if is_instance_valid(f):
			for sq in _behind[f]:
				var size := cam.get_viewport().get_visible_rect().size
				var w := _window(sq, size)
				if at.distance_to(Vector2(w.x, w.y) * size) < w.z * size.y * 0.8 and (sq in legal or figures.has(sq)):
					return sq
	var hits: Array = []
	for sq in figures:
		var f: Figure = figures[sq]
		var a := f.position + Vector3(0, 0.1, 0)
		var b := f.position + Vector3(0, f.height() * 0.88, 0)
		var pts := Geometry3D.get_closest_points_between_segments(a, b, o, o + d * 115.0)
		if pts[0].distance_to(pts[1]) < 0.27 * CELL + 0.05 * maxf(f.height() - 1.0, 0.0):
			hits.append([o.distance_to(pts[1]), sq])
	hits.sort_custom(func(x, y): return x[0] < y[0])
	if not hits.is_empty() and hits[0][1] in legal:
		return hits[0][1]
	if floor_sq in legal:
		return floor_sq
	for h in hits:
		if h[1] in legal:
			return h[1]
	if hits.is_empty():
		return floor_sq
	if hits.size() > 1 and mark_at(hits[0][1]) == Mark.PICKED:
		return hits[1][1]
	return hits[0][1]

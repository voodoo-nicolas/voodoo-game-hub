extends Node3D

## One piece on the board: a dressed skeleton (games/chess_3d/models/, tools/chess_3d_bake.gd), or a horse with
## its rider. Faces +z. Clips advance by hand (`tick`): the world gives standing figures fewer steps a second.
## One material per army; a figure gets its own copy only while it glows, flashes or dissolves.

const DIR := "res://games/chess_3d/models/"
const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6
const FILE := {PAWN: "pawn", KNIGHT: "rider", BISHOP: "bishop", ROOK: "rook", QUEEN: "queen", KING: "king"}
const SIZE := {PAWN: 0.36, KNIGHT: 0.33, BISHOP: 0.43, ROOK: 0.47, QUEEN: 0.46, KING: 0.50}
const HORSE_SIZE := 0.17
const SEAT := Vector3(0, 0.36, -0.04)     # where the rider's origin sits, board units
const IDLE := {PAWN: "idle", KNIGHT: "ride", BISHOP: "idle2", ROOK: "idle", QUEEN: "idle2", KING: "idle"}

const LOOK := {
	1: {"cloth": Color("2f6fe0"), "metal": Color("e3d8bd"), "deep": Color("6f6654"), "edge": Color("ffd98a")},
	-1: {"cloth": Color("b3202c"), "metal": Color("4a4a5c"), "deep": Color("15131d"), "edge": Color("ff5a3c")},
}
const CODE := """
shader_type spatial;
render_mode cull_back;
uniform vec3 cloth : source_color;
uniform vec3 metal : source_color;
uniform vec3 deep : source_color;
uniform vec3 edge : source_color;
uniform float glow = 0.0;
uniform float flash = 0.0;
%s
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
void fragment() {
	%s
	vec3 c = COLOR.rgb;
	float v = max(c.r, max(c.g, c.b));
	float m = COLOR.a;
	vec3 a = lin(c);
	float shiny = 0.0;
	if (m > 0.9) { a = mix(deep, metal, smoothstep(0.25, 0.85, v)); shiny = 0.35; }
	else if (m > 0.62) { EMISSION = edge * 2.2; a = edge; }
	else if (m > 0.3) { a = cloth * (0.35 + 0.95 * v); }
	ALBEDO = a;
	ROUGHNESS = 0.75 - shiny;
	METALLIC = shiny * 0.6;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION += edge * rim * (0.10 + glow * 1.6) + vec3(flash);
	%s
}
"""
const GONE_VARS := """
uniform float gone = 0.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
"""

static var _mats := {}
static var _shaders := {}
static var _scenes := {}
static var _libs := {}

var type := PAWN
var side := 1
var body: Node3D
var horse: Node3D = null
var facing := 0.0
var clip := ""
var idle_wait := 0.0
var _ap: AnimationPlayer
var _hap: AnimationPlayer = null
var _hskel: Skeleton3D = null
var _hbone := -1
var _hrest := Transform3D()
var _own: ShaderMaterial = null
var _debt := 0.0

static func shader(gone: bool) -> Shader:
	if not _shaders.has(gone):
		var s := Shader.new()
		s.code = CODE % ([GONE_VARS, "float q = noise(at * 16.0) * 0.85 + 0.12; if (q < gone) { discard; }",
			"EMISSION += edge * 3.0 * smoothstep(0.09, 0.0, q - gone) * step(0.001, gone);"] if gone else ["", "", ""])
		_shaders[gone] = s
	return _shaders[gone]

static func material(army: int, gone: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(gone)
	for k in LOOK[army]:
		m.set_shader_parameter(k, LOOK[army][k])
	return m

static func shared(army: int) -> ShaderMaterial:
	if not _mats.has(army):
		_mats[army] = material(army)
	return _mats[army]

static func _scene(name: String) -> Node3D:
	if not _scenes.has(name):
		_scenes[name] = load(DIR + name + ".scn")
	return _scenes[name].instantiate()

static func clips(name: String) -> AnimationLibrary:
	if not _libs.has(name):
		_libs[name] = load(DIR + name + ".res")
	return _libs[name]

## When the blow of a clip lands, in seconds from its start.
static func blow(name: String) -> float:
	return float({"shoot": 0.28, "summon": 1.6, "cast": 0.9}.get(name, clips("people").get_meta("hit", {}).get(name, 0.4)))

func setup(ptype: int, army: int) -> void:
	type = ptype
	side = army
	body = _scene(FILE[type])
	body.scale = Vector3.ONE * SIZE[type]
	add_child(body)
	_ap = _player(body, clips("people"))
	if type == KNIGHT:
		horse = _scene("horse")
		horse.scale = Vector3.ONE * HORSE_SIZE
		add_child(horse)
		_hap = _player(horse, clips("horse_anims"))
		_hskel = horse.get_node("Skeleton3D")
		_hbone = _hskel.find_bone("Torso2")
		_hrest = _hskel.get_bone_global_rest(_hbone)
		body.position = SEAT
	_dress(shared(side))
	rest()
	_step(randf() * 2.0)

func _player(root: Node3D, lib: AnimationLibrary) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.add_animation_library("", lib)
	root.add_child(ap)
	ap.root_node = NodePath("..")
	return ap

func meshes() -> Array:
	var out := [body.get_node("Skeleton3D/Mesh")]
	if horse != null:
		out.append(horse.get_node("Skeleton3D/Mesh"))
	return out

func _dress(m: Material) -> void:
	for mi in meshes():
		mi.material_override = m

func _mine(gone: bool = false) -> ShaderMaterial:
	if _own == null or (gone and _own.shader != shader(true)):
		_own = material(side, gone)
		_dress(_own)
	return _own

func set_glow(v: float) -> void:
	if v <= 0.0 and _own == null:
		return
	if v <= 0.0 and _own.shader == shader(false):
		_own = null
		_dress(shared(side))
		return
	_mine().set_shader_parameter("glow", v)

func set_flash(v: float) -> void:
	_mine().set_shader_parameter("flash", v)

func set_gone(v: float) -> void:
	_mine(true).set_shader_parameter("gone", v)

func height() -> float:
	return 1.12 if type == KNIGHT else SIZE[type] * (2.5 if type == BISHOP or type == KING or type == QUEEN else 2.2)

## Standing still (steps come slower, see the world's _process).
func rest() -> void:
	play(IDLE[type], 1.0, 0.25)

func at_rest() -> bool:
	return clip == IDLE[type]

## A clip of the people's list. The horse and its rider translate it into their own.
func play(name: String, speed: float = 1.0, blend: float = 0.12) -> void:
	clip = name
	if type != KNIGHT:
		_start(_ap, name, speed, blend)
		return
	var up := "ride"
	var down := "idle"
	match name:
		"walk": down = "walk"
		"run": down = "run"
		"jump": down = "jump"
		"slash", "stab", "slice": up = "ride_slash"
		"chop", "leap": up = "ride_chop"
		"butt": down = "butt"
		"hit", "hit2", "block": up = "ride_hit"; down = "hit"
		"death", "death2": up = "death2"; down = "death"
		"cheer": up = "ride_cheer"; down = "idle2"
	_start(_ap, up, speed, blend)
	_start(_hap, down, speed, blend)

func _start(ap: AnimationPlayer, name: String, speed: float, blend: float) -> void:
	if ap.current_animation == name and ap.get_animation(name).loop_mode != Animation.LOOP_NONE:
		ap.speed_scale = speed
		return
	ap.speed_scale = speed
	ap.stop(true)
	ap.play(name, blend)

func _step(dt: float) -> void:
	_ap.advance(dt)
	if _hap != null:
		_hap.advance(dt)
		var sk := horse.transform * _hskel.transform
		var move := sk * (_hskel.get_bone_global_pose(_hbone) * _hrest.affine_inverse()) * sk.affine_inverse()
		body.transform = Transform3D(move.basis.orthonormalized() * SIZE[type], move * SEAT)

## `step` false: only collect the time (a standing figure between two of its steps).
func tick(dt: float, step: bool) -> void:
	_debt += dt
	if step:
		_step(_debt)
		_debt = 0.0
	rotation.y = facing

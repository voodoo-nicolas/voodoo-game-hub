extends Node3D

## One piece on the board: a dressed skeleton, or a mount with its rider. Faces +z. Clips advance by hand
## (`tick`): the world gives standing figures fewer steps a second.
## One material per army; a figure gets its own copy only while it glows, flashes or dissolves.
## WHICH figures: the set in use (`use(kit)`, chess_3d_sets.gd): every size, clip and file below comes from its
## data. Only that set's scenes and clips are kept in memory; `use` with another set lets the old ones go.

const Sets = preload("res://scripts/games/chess_3d/chess_3d_sets.gd")
const Warm = preload("res://scripts/games/chess_3d/warm_start.gd")
const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6
## Owner 2026-12-31: "the pieces can be a little taller, in specific the king, queen, and knights": the sizes are
## in the basic set's data (games/chess_3d/sets/basic/set.json), with the horse's (taller more than longer: he must
## fit his square) and the seat, where the rider's origin sits in board units.

## The colours a player can pick (owner 2026-12-31: "pick your color"): cloth, and the colour the enemy then wears.
const COLORS := [
	["Blue", Color("2f6fe0"), 1],
	["Red", Color("b3202c"), 0],
	["Green", Color("1f9a4a"), 3],
	["Purple", Color("7a35c9"), 4],
	["Gold", Color("d99a1c"), 3],
	["Pink", Color("d94a94"), 2],
]
## White (1) has light armour, Black (-1) dark: that stays; `paint` changes the cloth and the glow.
## Filled from the set in use (`use`).
static var LOOK := {
	1: {"cloth": Color("2f6fe0"), "metal": Color("e3d8bd"), "deep": Color("6f6654"), "edge": Color("ffd98a"), "robe": Color("efe3c8")},
	-1: {"cloth": Color("b3202c"), "metal": Color("4a4a5c"), "deep": Color("15131d"), "edge": Color("ff5a3c"), "robe": Color("24222c")},
}
## The set in use, made whole (Sets.kit).
static var kit: Dictionary = {}

## Another set: its looks, and room for its figures (those of the set before are let go).
static func use(k: Dictionary) -> void:
	kit = k
	_scenes = {}
	_libs = {}
	for army in [1, -1]:
		LOOK[army] = (k.look[army] as Dictionary).duplicate()
		if _mats.has(army):
			_colour(_mats[army], army)

static func need_kit() -> void:
	if kit.is_empty():
		use(Sets.kit(Sets.BASIC))
const CODE := """
shader_type spatial;
render_mode cull_back;
uniform vec3 cloth : source_color;
uniform vec3 metal : source_color;
uniform vec3 deep : source_color;
uniform vec3 edge : source_color;
uniform vec3 robe : source_color;      // the plain cloth of both bishops and the dark queen: soft beige or black
uniform float glow = 0.0;
uniform float flash = 0.0;
%s
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float rough(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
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
	else if (m > 0.1) { a = robe * (0.35 + 0.95 * v); }
	if (UV2.x > 0.0 && !(m > 0.62 && m < 0.9)) {       // wear and tear (UV = where the corner is, UV2 = how worn, warmer or colder)
		float dirt = smoothstep(0.50, 0.80, rough(UV * 5.0) * 0.65 + rough(UV * 13.0) * 0.35) * UV2.x;
		float scratch = smoothstep(0.80, 0.90, rough(vec2(UV.x * 34.0 + UV.y * 21.0, UV.y * 5.0 - UV.x * 4.0))) * UV2.x;
		a *= vec3(1.0) + vec3(0.14, 0.0, -0.16) * UV2.y;
		if (m > 0.9) {
			a = mix(a, vec3(0.20, 0.085, 0.035) * (0.5 + v), dirt * 0.62);      // rust
			a = mix(a, a * 1.7 + 0.04, scratch * 0.55);
			shiny *= 1.0 - dirt;
		} else {
			a = mix(a, a * vec3(0.52, 0.46, 0.38), dirt * 0.7);
		}
	}
	ALBEDO = a;
	ROUGHNESS = 0.75 - shiny;
	METALLIC = shiny * 0.6;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION += edge * rim * (0.10 + glow * 1.6) + vec3(flash);
	%s
}
"""
## The falling figure's paint; the same one has windows: round see-through spots where a tall figure stands before another.
const GONE_VARS := """
uniform float gone = 0.0;
uniform vec4 hole[2];      // on the screen: middle (0..1), radius (heights), how clear
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
"""

const GONE_CUT := """float q = noise(at * 16.0) * 0.85 + 0.12; if (q < gone) { discard; }
	if (hole[0].w > 0.0) {
		vec2 shape = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
		float clear = hole[0].w * smoothstep(hole[0].z, hole[0].z * 0.72, length((SCREEN_UV - hole[0].xy) * shape));
		clear = max(clear, hole[1].w * smoothstep(hole[1].z, hole[1].z * 0.72, length((SCREEN_UV - hole[1].xy) * shape)));
		if (clear > fract(52.9829 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) { discard; }
	}"""

static func paint(color: int, army: int) -> void:
	for a in [army, -army]:
		var cloth: Color = COLORS[color][1] if a == army else COLORS[COLORS[color][2]][1]
		LOOK[a].cloth = cloth
		if a < 0:
			LOOK[a].edge = Color("ff5a3c") if cloth == COLORS[1][1] else cloth.lightened(0.35)
		if _mats.has(a):
			_colour(_mats[a], a)

static func _colour(m: ShaderMaterial, army: int) -> void:
	for k in LOOK[army]:
		m.set_shader_parameter(k, LOOK[army][k])

## The same colours for the flat chess signs.
static func sign_look(cloth: Color, light: bool) -> Dictionary:
	if light:
		return {"light": Color.WHITE, "dark": Color.WHITE.lerp(cloth, 0.22), "line": cloth.darkened(0.5)}
	return {"light": cloth.darkened(0.5), "dark": cloth.darkened(0.77), "line": cloth.lightened(0.6)}

static var _mats := {}
static var _shaders := {}
## While a first start makes the shaders (the world is `held`): no figure gets a paint of its own, which would stop
## the picture until its shader is done. Nobody sees the board then.
static var quiet := false
static var _scenes := {}
static var _libs := {}

var type := PAWN
var side := 1
var variant := 0
var cfg: Dictionary = {}                      # this piece in the set in use (Sets.kit().pieces[army][type])
var _lib: AnimationLibrary
var _found := {}                              # a fight's clip name -> the clip of this figure's list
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
var _glow := 0.0
var holed := false
var _scale := Vector3.ONE                     # size, and "tall": a king is drawn out upwards, not blown up

static func shader(gone: bool) -> Shader:
	if not _shaders.has(gone):
		var s := Shader.new()
		Warm.code(s, CODE % ([GONE_VARS, GONE_CUT,
			"EMISSION += edge * 3.0 * smoothstep(0.09, 0.0, q - gone) * step(0.001, gone);"] if gone else ["", "", ""]))
		_shaders[gone] = s
	Warm.need(_shaders[gone])
	return _shaders[gone]

static func material(army: int, gone: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(gone)
	_colour(m, army)
	return Warm.watch(m)

static func shared(army: int) -> ShaderMaterial:
	if not _mats.has(army):
		_mats[army] = material(army)
	return _mats[army]

static func _scene(path: String) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path].instantiate()

static func clips(path: String) -> AnimationLibrary:
	if not _libs.has(path):
		_libs[path] = load(path)
	return _libs[path]

## When the blow of a clip lands, in seconds from its start: the set's word, else what the bake tool measured.
func blow(name: String) -> float:
	if kit.hit.has(name):
		return float(kit.hit[name])
	return float(_lib.get_meta("hit", {}).get(_clip(name), 0.4))

## How long a clip takes.
func length(name: String) -> float:
	var c := _clip(name)
	return _lib.get_animation(c).length if c != "" else 0.6

## The clip of this figure's own list for what a fight asks: the set's name for it, or the nearest it has.
func _clip(name: String) -> String:
	if not _found.has(name):
		_found[name] = Sets.find_clip(_lib, cfg.clips, name)
	return _found[name]

## `kind`: which of the piece's variants (the pawns of an army are not all alike).
func setup(ptype: int, army: int, kind: int = 0) -> void:
	need_kit()
	type = ptype
	side = army
	cfg = kit.pieces[army][type]
	variant = posmod(kind, (cfg.scenes as Array).size())
	body = _scene(cfg.scenes[variant])
	_scale = Vector3(cfg.size, cfg.size * cfg.tall, cfg.size)
	body.scale = _scale
	add_child(body)
	_keep_head()
	_lib = clips(cfg.anims)
	_ap = _player(body, _lib)
	if not cfg.mount.is_empty():
		var m: Dictionary = cfg.mount
		horse = _scene(m.scene)
		horse.scale = m.size
		horse.position = m.at
		add_child(horse)
		_hap = _player(horse, clips(m.anims))
		_hskel = horse.find_children("*", "Skeleton3D", true, false)[0]
		_hbone = _hskel.find_bone(m.bone)
		if _hbone >= 0:
			_hrest = _hskel.get_bone_global_rest(_hbone)
		body.position = m.seat
	_dress(shared(side))
	rest()
	_step(randf() * 2.0)

## A figure drawn out upwards keeps a head of its own shape (and the crown on it). No clip has scale tracks, so this stays.
func _keep_head() -> void:
	if is_equal_approx(float(cfg.tall), 1.0) or bool(cfg.stone):
		return
	for sk: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		if sk.find_bone("hips") < 0 and sk.find_bone("Hips") < 0:      # an animal: its bones lie otherwise
			continue
		for bone in ["head", "Head"]:
			if sk.find_bone(bone) >= 0:
				sk.set_bone_pose_scale(sk.find_bone(bone), Vector3(1, 1.0 / float(cfg.tall), 1))

func _player(root: Node3D, lib: AnimationLibrary) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.add_animation_library("", lib)
	root.add_child(ap)
	ap.root_node = NodePath("..")
	return ap

func meshes() -> Array:
	var out: Array = body.find_children("*", "MeshInstance3D", true, false)
	if horse != null:
		out.append_array(horse.find_children("*", "MeshInstance3D", true, false))
	return out

func _dress(m: Material) -> void:
	for mi in meshes():
		mi.material_override = m

func _mine(gone: bool = false) -> ShaderMaterial:
	if _own == null or (gone and _own.shader != shader(true)):
		_own = material(side, gone)
		_dress(_own)
	return _own

## After `paint`: a figure with a material of its own takes the new colours too.
func repaint() -> void:
	if _own != null:
		_colour(_own, side)

## How much room it needs beside another one in a fight.
func half() -> float:
	return float(cfg.room)

## The paint of a falling figure, before anybody falls (the world's stand_ins).
func fall_paint() -> void:
	_mine(true)

func set_glow(v: float) -> void:
	if quiet or (v <= 0.0 and _own == null):
		return
	_glow = v
	if v <= 0.0 and _own.shader == shader(false):
		_own = null
		_dress(shared(side))
		return
	_mine().set_shader_parameter("glow", v)

## Windows in this figure: up to two Vector4s (see GONE_VARS); [] = none.
func set_holes(h: Array) -> void:
	if quiet or (h.is_empty() and not holed):
		return
	if h.is_empty():
		holed = false
		_own = null
		_dress(shared(side))
		if _glow > 0.0:
			set_glow(_glow)
		return
	if not holed:
		_mine(true).set_shader_parameter("glow", _glow)
	holed = true
	_mine(true).set_shader_parameter("hole", [h[0], h[1] if h.size() > 1 else Vector4.ZERO])

func set_flash(v: float) -> void:
	if not quiet:
		_mine().set_shader_parameter("flash", v)

func set_gone(v: float) -> void:
	if not quiet:
		_mine(true).set_shader_parameter("gone", v)

func height() -> float:
	return float(cfg.height)

## Standing still: slow and even (owner 2027-01-01: "smoother... and slower"), and it eases into it.
func rest() -> void:
	play(cfg.idle, cfg.calm, 0.5)
	if _hap != null:
		_hap.speed_scale = cfg.mount.calm

func at_rest() -> bool:
	return clip == cfg.idle

## A clip by the name a fight uses. A mount and its rider translate it into their own two (the set's table:
## what is not in it leaves the rider sitting and the mount standing).
func play(name: String, speed: float = 1.0, blend: float = 0.12) -> void:
	clip = name
	if horse == null:
		_start(_ap, _clip(name), speed, blend)
		return
	var pair = cfg.mount.clips.get(name)
	var up: String = str(pair[0]) if pair is Array and pair.size() == 2 else str(cfg.idle)
	var down: String = str(pair[1]) if pair is Array and pair.size() == 2 else "idle"
	_start(_ap, up, speed, blend)
	_start(_hap, down, speed, blend)

func _start(ap: AnimationPlayer, name: String, speed: float, blend: float) -> void:
	if name == "" or not ap.has_animation(name):
		return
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
		if _hbone >= 0:                # the rider sits on a bone of the mount and goes where it goes
			var sk := horse.transform * _hskel.transform
			var move := sk * (_hskel.get_bone_global_pose(_hbone) * _hrest.affine_inverse()) * sk.affine_inverse()
			body.transform = Transform3D(move.basis.orthonormalized() * Basis.from_scale(_scale), move * (cfg.mount.seat as Vector3))

## `step` false: only collect the time (a standing figure between two of its steps).
func tick(dt: float, step: bool) -> void:
	_debt += dt
	if step:
		_step(_debt)
		_debt = 0.0
	rotation.y = facing

extends Node3D

## Red Mist in 3D: one person in the valley. Bodies and clothes: games/red_mist/people (tools/red_mist_people.py, Quaternius
## CC0), movements: people/anims.res. A person faces +z. The rules say where someone is and what they do (a target dictionary
## of red_mist_engine.gd); follow() turns that into a pose. The rifle is carried by the pose, and both hands reach for it.

const M = preload("res://scripts/games/red_mist/red_mist_mesh.gd")
const DIR := "res://games/red_mist/people/"
const HAT := {"alpine": ["beanie", "helmet"], "desert": ["scarf", "scarf", "helmet"], "harbour": ["helmet", "beanie"], "canyon": ["boonie", "helmet"], "jungle": ["boonie", "helmet"], "city": ["helmet", "beanie"]}
const TONES := [Color(1.0, 0.94, 0.91), Color(0.90, 0.78, 0.70), Color(0.74, 0.58, 0.48), Color(0.95, 0.86, 0.80), Color(0.60, 0.45, 0.37)]
const HAIRS := [Color(0.075, 0.050, 0.038), Color(0.16, 0.10, 0.05), Color(0.05, 0.045, 0.045), Color(0.26, 0.19, 0.11)]

const CLOTH := "shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float warm = 0.0;        // the night scope sees the heat of a body
uniform vec3 dye : source_color = vec3(1.0);     // the greys of a uniform take the colour of the place
uniform float dyed = 0.0;
uniform float wet = 0.0;
uniform float gore = 0.0;
uniform float neon = 0.0;
uniform vec3 edge : source_color = vec3(1.0, 0.1, 0.8);
uniform vec3 fog_col : source_color = vec3(0.7);
uniform float fog_d = 0.0;       // people stand out of the haze a little more than the walls behind them
varying vec4 v_c;
void vertex() { v_c = COLOR; }
void fragment() {
	vec4 s = texture(sheet, UV);
	vec2 px = 1.0 / vec2(textureSize(sheet, 0));
	float hx = texture(sheet, UV + vec2(px.x, 0.0)).a - texture(sheet, UV - vec2(px.x, 0.0)).a;
	float hy = texture(sheet, UV + vec2(0.0, px.y)).a - texture(sheet, UV - vec2(0.0, px.y)).a;
	vec3 nn = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 n = normalize(vec3(-hx * 2.6, hy * 2.6, 1.0));
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + nn * n.z);
	float hi = max(s.r, max(s.g, s.b));
	float grey = 1.0 - smoothstep(0.10, 0.24, (hi - min(s.r, min(s.g, s.b))) / max(hi, 0.02));
	vec3 c = mix(s.rgb, dye * s.rgb * 3.4, dyed * grey);
	vec3 q = texture(noise_tex, UV * 1.7).rgb;
	c *= 0.82 + 0.36 * q.b;
	c *= mix(1.0, 0.62, wet);
	float bl = smoothstep(1.02 - gore * 0.46, 1.14 - gore * 0.46, q.r + 0.35 * texture(noise_tex, UV * 6.1).b) * clamp(gore * 8.0, 0.0, 1.0);
	c = mix(c, vec3(0.05, 0.003, 0.004), bl * 0.94);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = mix(c, vec3(0.02, 0.008, 0.03), neon);
	EMISSION = edge * neon * (0.16 + 1.5 * f) + vec3(warm * (0.55 + 0.45 * v_c.r) * (0.6 + 0.6 * q.g) * (1.0 - 0.75 * v_c.g));      // steel stays cold
	METALLIC = v_c.g * 0.9;
	ROUGHNESS = clamp(v_c.b - wet * 0.3 - bl * 0.4, 0.1, 1.0);
	SPECULAR = 0.3;
	RIM = 0.25 * (1.0 - neon);
	RIM_TINT = 0.6;
	FOG = vec4(fog_col, 1.0 - exp(-length(VERTEX) * fog_d));
}
"

const SKIN := "shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform float warm = 0.0;
uniform vec3 tone : source_color = vec3(1.0);
uniform float neon = 0.0;
uniform vec3 edge : source_color = vec3(1.0, 0.1, 0.8);
uniform vec3 fog_col : source_color = vec3(0.7);
uniform float fog_d = 0.0;       // people stand out of the haze a little more than the walls behind them
void fragment() {
	ALBEDO = mix(texture(tex, UV).rgb * tone, vec3(0.03, 0.01, 0.04), neon);
	NORMAL_MAP = texture(nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	FOG = vec4(fog_col, 1.0 - exp(-length(VERTEX) * fog_d));
	EMISSION = edge * neon * (0.4 + 1.2 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0)) + vec3(warm * 1.7);
}
"

const HAIR := "shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tone : source_color = vec3(0.1);
uniform float neon = 0.0;
uniform vec3 fog_col : source_color = vec3(0.7);
uniform float fog_d = 0.0;       // people stand out of the haze a little more than the walls behind them
void fragment() {
	float g = smoothstep(0.16, 0.42, dot(texture(tex, UV).rgb, vec3(0.33)));
	ALBEDO = tone * (0.45 + g * 1.1) * (1.0 - neon);
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	FOG = vec4(fog_col, 1.0 - exp(-length(VERTEX) * fog_d));
}
"

const EYES := "shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 edge : source_color = vec3(0.0);
void fragment() {
	ALBEDO = texture(tex, UV).rgb;
	EMISSION = edge * 1.5;
	ROUGHNESS = 0.1;
}
"

var skel: Skeleton3D
var ap: AnimationPlayer
var cloth: ShaderMaterial
var clip := ""
var fallen := false
var gun: Node3D
var glass: Node3D                  # an officer's binoculars
var arms := 1.0                    # how much the hands hold on to what they carry
var aiming := 0.0                  # 0 carried low .. 1 shouldered
var want_aim := 0.0
var slung := 0.0
var want_slung := 0.0
var spying := 0.0                  # binoculars up
var want_spy := 0.0
var tall := 1.0
var _root: Node3D
var _world
var _yaw := 0.0
var _phase := 0.0
var _flash_was := 0.0
var _crouch := 0.0
var _seen := false
var _mats: Array[ShaderMaterial] = []
var _warm := 0.0
static var _lib: AnimationLibrary
static var _guns := {}
static var _scenes := {}

static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]

func _mat(code: String, par: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = M.shader(code)
	if code != EYES:
		m.set_shader_parameter("fog_col", _world.env.fog_light_color)
		m.set_shader_parameter("fog_d", _world.env.fog_density * 0.5)
	for k in par:
		m.set_shader_parameter(k, par[k])
	_mats.append(m)
	return m

func _heat(k: float) -> void:
	if k != _warm:
		_warm = k
		for m in _mats:
			m.set_shader_parameter("warm", k)

func set_up(tg: Dictionary, world, seed_: int) -> void:
	_world = world
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 7919 + 13
	var loc: String = world.engine.loc
	var civ: bool = tg.get("civ", false)
	var officer: bool = tg.kind == "officer"
	var who := "worker" if civ else ("officer" if officer else ("scout" if r.randf() < 0.35 else "guard"))
	var hat: String = "hardhat" if civ else ("beret" if officer else HAT[loc][r.randi() % HAT[loc].size()])
	var neon: float = 1.0 if world.neon() else 0.0
	var edge: Color = world.pal.get("edge3" if civ else "edge2", Color("ff2bd6"))
	if officer:
		edge = Color("ffb02a")
	_root = _scene(DIR + who + ".glb").instantiate()
	add_child(_root)
	tall = r.randf_range(0.985, 1.02)
	_root.scale = Vector3.ONE * tall
	skel = _find(_root, "Skeleton3D")
	var noise: Texture2D = M.art("ground")
	var dye: Color = world.Look.GROUND[loc].get("army", Color("5d6b48"))
	dye = dye.lightened(r.randf_range(0.0, 0.10)) if r.randf() < 0.5 else dye.darkened(r.randf_range(0.0, 0.12))
	var wet: float = world._wetness()
	var skin := _mat(SKIN, {"tex": load(DIR + "tex/skin_m.webp"), "nrm": load(DIR + "tex/skin_m_n.webp"), "tone": TONES[r.randi() % TONES.size()], "neon": neon, "edge": edge})
	var hair := _mat(HAIR, {"tex": load(DIR + "tex/hair1.webp"), "tone": HAIRS[r.randi() % HAIRS.size()], "neon": neon})
	var eyes := _mat(EYES, {"tex": load(DIR + "tex/eye.webp"), "edge": edge if neon > 0.0 else Color.BLACK})
	cloth = _mat(CLOTH, {"sheet": load(DIR + who + ".webp"), "noise_tex": noise, "dye": dye, "dyed": 1.0 if not civ and not officer else 0.0, "wet": wet, "neon": neon, "edge": edge})
	for mi in _meshes(_root):
		_dress(mi, {"skin": skin, "hair": hair, "eyes": eyes, "cloth": cloth})
	var cap: Node3D = _scene(DIR + hat + ".glb").instantiate()
	for mi in _meshes(cap):
		mi.owner = null
		mi.get_parent().remove_child(mi)
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		var m := _mat(CLOTH, {"sheet": load(DIR + hat + ".webp"), "noise_tex": noise, "dye": dye.darkened(0.1), "dyed": 1.0 if not hat in ["beret", "hardhat"] else 0.0, "wet": wet, "neon": neon, "edge": edge})
		_dress(mi, {"cloth": m})
	cap.free()
	ap = AnimationPlayer.new()
	_root.add_child(ap)
	ap.root_node = ap.get_path_to(skel.get_parent())
	if _lib == null:
		_lib = load(DIR + "anims.res")
	ap.add_animation_library("", _lib)
	if not civ:
		if officer:
			glass = _thing("glass")
			glass.visible = false
			arms = 0.0
		else:
			gun = _thing("rifle")
	else:
		arms = 0.0
	if world.quality < 2 and not world.neon():
		world.shade(self, Vector3(0, 0.05, 0), Vector2(1.9, 1.5) * (0.62 if world.throw_shadow(self, _meshes(self)) != null else 1.0))
	var pose := Pose.new()
	pose.who = self
	skel.add_child(pose)
	_play("Idle_Loop", 0.0)
	ap.seek(r.randf() * 2.0, true)
	_phase = r.randf() * 10.0

func _dress(mi: MeshInstance3D, by: Dictionary) -> void:
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var n: String = str((mi.mesh as ArrayMesh).surface_get_name(i)) if m == null else m.resource_name
		mi.set_surface_override_material(i, by.get(n, by.cloth))
	mi.extra_cull_margin = 1.0
	if _world.quality < 2:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var s := _find(c, cls)
		if s != null:
			return s
	return null

static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out

## Things in the hand, built in code: muzzle and lenses towards +z, the grip at the origin. No real make.
func _thing(what: String) -> Node3D:
	if not _guns.has(what):
		var m := M.new()
		var iron := Color("23262a")
		var stock := Color("4a4338")
		if what == "rifle":
			m.box(Vector3(0, 0.02, 0.07), Vector3(0.045, 0.075, 0.30), M.METAL, iron, 1.0)
			m.box(Vector3(0, -0.10, -0.01), Vector3(0.034, 0.13, 0.045), M.CLOTH, stock.darkened(0.4))          # the grip
			m.box(Vector3(0, -0.15, 0.115), Vector3(0.030, 0.18, 0.060), M.METAL, iron.lightened(0.05), 1.0)    # the magazine
			m.box(Vector3(0, 0.015, 0.33), Vector3(0.050, 0.060, 0.24), M.CLOTH, stock)
			m.rod(Vector3(0, 0.05, 0.44), Vector3(0, 0.05, 0.66), 0.011, M.METAL, iron, 1.0, 6)
			m.rod(Vector3(0, 0.05, 0.62), Vector3(0, 0.05, 0.69), 0.017, M.METAL, iron, 1.0, 6)
			m.box(Vector3(0, 0.00, -0.17), Vector3(0.036, 0.055, 0.20), M.CLOTH, stock)
			m.box(Vector3(0, -0.05, -0.28), Vector3(0.042, 0.13, 0.035), M.CLOTH, stock.darkened(0.3))
			m.rod(Vector3(0, 0.125, 0.0), Vector3(0, 0.125, 0.16), 0.020, M.METAL, iron, 1.0, 8)                # a short sight
			m.box(Vector3(0, 0.09, 0.08), Vector3(0.02, 0.03, 0.05), M.METAL, iron, 1.0)
		else:
			for x in [-0.034, 0.034]:
				m.rod(Vector3(x, 0, -0.02), Vector3(x * 1.25, 0, 0.12), 0.024, M.METAL, iron, 1.0, 8, 0.034)
			m.box(Vector3(0, -0.01, 0.03), Vector3(0.05, 0.02, 0.05), M.METAL, iron, 1.0)
		_guns[what] = m.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _guns[what]
	mi.material_override = _world._walls()
	mi.extra_cull_margin = 1.0
	skel.add_child(mi)
	return mi

func _play(c: String, blend: float = 0.25, pace: float = 1.0) -> void:
	if ap.has_animation(c):
		if clip != c:
			ap.play(c, blend)
			clip = c
		ap.speed_scale = pace

## Shows what the rules say about this target. `at` = where the feet are.
func follow(tg: Dictionary, at: Vector3, dt: float) -> void:
	if fallen:
		return
	_heat(_world.warm)
	var e = _world.engine
	var face := float(tg.face)
	var civ: bool = tg.get("civ", false)
	var officer: bool = tg.kind == "officer"
	var st := str(tg.state)
	var fight: bool = e.combat and not civ
	var act := int(tg.get("act", 0)) if st == "idle" else 0
	var here := atan2(-at.x, -at.z)              # towards the hide
	var yaw := here - signf(face) * -1.05        # three quarters: the face shows
	var low := 0.0
	want_aim = 0.0
	want_slung = 0.0
	want_spy = 0.0
	var arms_to := 1.0 if gun != null else 0.0
	match st:
		"down":
			_fall(tg)
			return
		"walk", "flee", "dash":
			var v := float(tg.speed) * (1.6 if e.alarm > 50.0 and not civ and st == "walk" else 1.0)
			yaw = PI * 0.5 * signf(face)
			if int(tg.get("deep", 0)) != 0 and st == "dash":
				yaw = PI if int(tg.deep) > 0 else 0.0
			if v > 2.1:
				_play("Sprint_Loop" if v > 4.6 else "Jog_Fwd_Loop", 0.2, clampf(v / (4.0 if v <= 4.6 else 6.0), 0.55, 1.5))
			else:
				_play("Walk_Carry_Loop" if civ else ("Walk_Formal_Loop" if officer else "Walk_Loop"), 0.2, clampf(v / 1.45, 0.4, 1.8))
			if fight and gun != null and st == "walk":
				want_aim = 0.55
		"cover":
			_play("Crouch_Idle_Loop", 0.16)
			yaw = here
			low = 1.0
			if fight:
				want_aim = 0.35
		_:
			if fight:
				yaw = here
				want_aim = 1.0
				_play("Pistol_Aim_Neutral" if officer else "Idle_Loop", 0.2)
			elif officer:
				_play(["Idle_FoldArms_Loop", "Idle_TalkingPhone_Loop", "Idle_Loop"][act], 0.35)
				if act == 2:
					want_spy = 1.0
					arms_to = 1.0
					yaw = here - signf(face) * -0.75
			elif civ:
				_play(["Idle_Loop", "Idle_Talking_Loop", "Fixing_Kneeling"][act], 0.35)
			else:
				_play(["Idle_Loop", "Idle_FoldArms_Loop", "Idle_Loop"][act], 0.35)
				if act == 1:
					want_slung = 1.0
					arms_to = 0.0
	arms = move_toward(arms, arms_to, dt * 4.0)
	aiming = move_toward(aiming, want_aim, dt * 3.5)
	slung = move_toward(slung, want_slung, dt * 2.5)
	spying = move_toward(spying, want_spy, dt * 3.0)
	if glass != null:
		glass.visible = spying > 0.05
	_crouch = move_toward(_crouch, low, dt * 5.0)
	if not _seen:
		_yaw = yaw
		_seen = true
	_yaw = lerp_angle(_yaw, yaw, clampf(dt * 7.0, 0.0, 1.0))
	rotation.y = _yaw
	# whoever ducks behind sandbags or a parapet goes right down behind them
	position = at - Vector3(0, _crouch * (0.55 if float(tg.cover) > 0.0 else 0.0), 0)
	if has_meta("shadow"):
		_world.lay_shadow(self, at, float(tg.x), float(tg.d), float(tg.h))
	var fl := float(tg.get("flash", 0.0))
	if fl > _flash_was and gun != null:
		_world.effect("flash", muzzle())
	_flash_was = fl

func muzzle() -> Vector3:
	return gun.global_transform * Vector3(0, 0.05, 0.72) if gun != null else global_position + Vector3(0, 1.4, 0)

func _fall(tg: Dictionary) -> void:
	fallen = true
	_heat(0.0)
	want_aim = 0.0
	_play("Death01", 0.08, 1.35)
	var tw := create_tween()
	tw.tween_property(self, "arms", 0.0, 0.25)
	cloth.set_shader_parameter("gore", 0.0 if _world.neon() else 0.75)
	if gun != null:                              # the rifle drops where he stood
		var t := gun.global_transform
		skel.remove_child(gun)
		_world.stage.add_child(gun)
		gun.global_transform = t
		var gy := position.y + 0.05
		var k := gun.create_tween().set_parallel(true)
		k.tween_property(gun, "global_position", Vector3(t.origin.x + float(tg.face) * 0.35, gy, t.origin.z + 0.25), 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		k.tween_property(gun, "rotation", Vector3(0, randf() * TAU, PI * 0.5), 0.5)
		tree_exited.connect(gun.queue_free)
		gun = null
	if glass != null:
		glass.visible = false

## After the clip: the rifle (or the binoculars) finds its place on the body, then the hands go to it.
class Pose extends SkeletonModifier3D:
	var who

	func _process_modification() -> void:
		var s := get_skeleton()
		if s == null or who == null:
			return
		var ch := s.get_bone_global_pose(s.find_bone("spine_03")).origin
		var hd := s.get_bone_global_pose(s.find_bone("Head")).origin
		if who.gun != null:
			var a: float = smoothstep(0.0, 1.0, who.aiming)
			var low := Basis.looking_at(-Vector3(0.62, -0.42, 0.62).normalized(), Vector3.UP)
			var up := Basis.IDENTITY
			var b := Basis(low.get_rotation_quaternion().slerp(up.get_rotation_quaternion(), a))
			var p := (ch + Vector3(-0.13, -0.10, 0.24)).lerp(hd + Vector3(-0.055, -0.045, 0.24), a)
			if who.slung > 0.0:                   # across the back
				var back := Basis(Vector3.BACK, 0.7) * Basis(Vector3.RIGHT, -PI * 0.5)
				b = Basis(b.get_rotation_quaternion().slerp(back.get_rotation_quaternion(), who.slung))
				p = p.lerp(ch + Vector3(0.02, -0.12, -0.21), who.slung)
			who.gun.transform = Transform3D(b, p)
			if who.arms > 0.01:
				_arm(s, "hand_r", p + b * Vector3(0, -0.06, -0.055), who.arms)
				_arm(s, "hand_l", p + b * Vector3(0.01, -0.035, 0.27), who.arms)
		elif who.glass != null and who.spying > 0.01:
			var p := hd + Vector3(0, 0.085, 0.135)
			who.glass.transform = Transform3D(Basis.IDENTITY, p)
			var k: float = who.spying
			_arm(s, "hand_r", p + Vector3(-0.075, -0.05, -0.01), k)
			_arm(s, "hand_l", p + Vector3(0.075, -0.05, -0.01), k)

	## Two-bone arm: shoulder and elbow bend so that the hand gets to the point.
	func _arm(s: Skeleton3D, hand: String, aim: Vector3, k: float) -> void:
		var side := "_l" if hand.ends_with("_l") else "_r"
		var a := s.find_bone("upperarm" + side)
		var b := s.find_bone("lowerarm" + side)
		var c := s.find_bone(hand)
		if a < 0 or b < 0 or c < 0:
			return
		var ga := s.get_bone_global_pose(a)
		var gb := s.get_bone_global_pose(b)
		var gc := s.get_bone_global_pose(c)
		var kk := smoothstep(0.0, 1.0, k)
		var t := gc.origin.lerp(aim, kk)
		var l1 := ga.origin.distance_to(gb.origin)
		var l2 := gb.origin.distance_to(gc.origin)
		var d := t - ga.origin
		var ln := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.004)
		d = d.normalized()
		var pole := (gb.origin - (ga.origin + gc.origin) * 0.5)
		pole = pole.normalized().lerp(Vector3(0.75 if side == "_l" else -0.75, -0.75, -0.15).normalized(), kk * 0.8)
		pole = (pole - d * pole.dot(d)).normalized()
		var ca := clampf((l1 * l1 + ln * ln - l2 * l2) / (2.0 * l1 * ln), -1.0, 1.0)
		var el := ga.origin + d * (l1 * ca) + pole * (l1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
		var end := ga.origin + d * ln
		var q1 := Quaternion((gb.origin - ga.origin).normalized(), (el - ga.origin).normalized())
		ga.basis = Basis(q1) * ga.basis
		s.set_bone_global_pose(a, ga)
		gb = s.get_bone_global_pose(b)
		gc = s.get_bone_global_pose(c)
		var q2 := Quaternion((gc.origin - gb.origin).normalized(), (end - gb.origin).normalized())
		gb.basis = Basis(q2) * gb.basis
		s.set_bone_global_pose(b, gb)

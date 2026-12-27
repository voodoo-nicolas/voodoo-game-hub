extends Node3D

## Last Shift 3D: one person (from Turned 3D). Body and clothes: games/last_shift2/people/<id>.glb and .webp
## (tools/last_shift2_people.py). Movement: people/anims.res (Quaternius, CC0) and people/mixamo.res (the owner's
## Mixamo clips, names M_...; not in the repo, so every one has a CC0 stand-in in STAND_IN). A person faces +z.
##   set_up("office", level, mats)   builds the figure; infect(1.0) makes it one of them
##   play("Interact"), walk_at(speed), look(point), hold(hand, node), reach(hand, point), wear("hivis"), ghost(on)

const Mats = preload("res://scripts/games/last_shift2/last_shift2_mats.gd")
const DIR := "res://games/last_shift2/people/"
const WOMEN := ["cleaner", "office2", "office3"]
const HAIR := {"nash": Color(0.075, 0.050, 0.038), "dwayne": Color(0.05, 0.04, 0.035), "guard": Color(0.06, 0.065, 0.075), "shooter": Color(0.13, 0.09, 0.05), "coworker": Color(0.16, 0.11, 0.05),
	"tech": Color(0.035, 0.03, 0.028), "cleaner": Color(0.10, 0.065, 0.045), "office": Color(0.27, 0.15, 0.06), "office2": Color(0.03, 0.026, 0.022), "office3": Color(0.32, 0.20, 0.09),
	"worker": Color(0.12, 0.085, 0.05), "visitor": Color(0.42, 0.35, 0.22), "cook": Color(0.09, 0.07, 0.05), "gary": Color(0.40, 0.27, 0.10)}
const TONE := {"dwayne": Color(0.56, 0.42, 0.34), "tech": Color(0.68, 0.52, 0.42), "office2": Color(0.60, 0.46, 0.38), "cleaner": Color(0.84, 0.72, 0.63), "cook": Color(0.95, 0.84, 0.78), "coworker": Color(0.88, 0.77, 0.68)}
const TALL := {"nash": 1.0, "dwayne": 1.05, "guard": 1.03, "cleaner": 0.95, "office2": 0.96, "office3": 0.98, "tech": 0.98, "gary": 1.02, "cook": 1.0,
	"z_cop": 0.94, "z_romero": 1.08, "z_parasite": 1.04}
const STAND_IN := {"M_Shamble": "Zombie_Walk_Fwd_Loop", "M_Sway": "Zombie_Idle_Loop", "M_BruteIdle": "Zombie_Idle_Loop", "M_Crawl": "Crouch_Fwd_Loop", "M_HurtRun": "Jog_Fwd_Loop", "M_Run": "Jog_Fwd_Loop",
	"M_Die": "Death01", "M_FallFlat": "Death01", "M_Smash": "Sword_Attack", "M_Hit": "Hit_Chest", "M_Lie": "Death01", "M_Seizure": "Death01", "M_Breathe": "Idle_Loop", "M_Idle": "Idle_No_Loop",
	"M_Walk": "Walk_Loop", "M_Think": "Idle_FoldArms_Loop", "M_Argue": "Idle_Talking_Loop", "M_Lid": "Interact", "M_PickUp": "PickUp_Table", "M_Defeated": "Crouch_Idle_Loop", "M_Sit": "Sitting_Idle_Loop"}

signal stepped

var rot: Array[ShaderMaterial] = []      # a Mixamo zombie: everything but its eyes

var id := ""
var level := 1
var skel: Skeleton3D
var ap: AnimationPlayer
var body: MeshInstance3D
var cloth: ShaderMaterial
var skin: ShaderMaterial
var hair: ShaderMaterial
var eyes: ShaderMaterial
var clip := ""
var speed := 0.0               # metres per second it is walking at
var idle_clip := "Idle_Loop"
var walk_clip := "Walk_Loop"
var run_clip := "Jog_Fwd_Loop"
var walk_pace := 1.55          # the speed (m/s) at which the clips do not slide
var run_pace := 4.4
var run_from := 2.9
var sneaking := false
var hobble := 0.0
var held := {}                 # hand bone -> Node3D
var _root: Node3D
var _look := Vector3.INF
var _look_k := 0.0
var _look_now := Vector3.ZERO  # yaw, pitch, -
var _reach := {}               # hand bone -> {"at": Vector3 (own space), "k", "want", "rot"}
var _lag := Vector3.ZERO
var _last := Vector3.INF
var _vel := Vector3.ZERO
var _phase_was := 0.0
var _extra: Array[MeshInstance3D] = []
var _mod: Pose
var breathe := 1.0
static var _lib: AnimationLibrary
static var _lib2: AnimationLibrary

static var _kept := {}         # zombies read once stay in memory until the game is left (the next room opens faster)
static func forget() -> void:
	_kept.clear()

## The Mixamo zombie of this name is in the build (they are not in the repo: tools/last_shift2_zombies.gd).
static func has_zombie(z: String) -> bool:
	return ResourceLoader.exists(DIR + "z_" + z + ".scn")

func set_up(p_id: String, lv: int, mats: Mats) -> void:
	id = p_id
	level = lv
	name = id.capitalize().replace(" ", "")
	if id.begins_with("z_"):
		_set_up_zombie(mats)
		_set_up_clips()
		return
	_root = (load(DIR + id + ".glb") as PackedScene).instantiate()
	add_child(_root)
	skel = _find_skel(_root)
	for mi in _find_meshes(_root):
		body = mi
	var fem := id in WOMEN
	var h := "hair2" if fem else "hair1"
	skin = mats.make(Mats.SKIN, ["SSS"] if lv >= 3 else [])
	skin.set_shader_parameter("tex", load(DIR + "tex/skin_%s.webp" % ("f" if fem else "m")))
	skin.set_shader_parameter("nrm", load(DIR + "tex/skin_%s_n.webp" % ("f" if fem else "m")))
	skin.set_shader_parameter("tone", TONE.get(id, Color(1.0, 0.94, 0.91)))
	skin.set_shader_parameter("noise_tex", mats.noise)
	hair = mats.make(Mats.HAIR)
	hair.set_shader_parameter("tex", load(DIR + "tex/%s.webp" % h))
	hair.set_shader_parameter("nrm", load(DIR + "tex/%s_n.webp" % h))
	hair.set_shader_parameter("tone", HAIR.get(id, Color(0.15, 0.09, 0.055)))
	cloth = mats.make(Mats.CLOTH)
	cloth.set_shader_parameter("sheet", load(DIR + id + ".webp") if ResourceLoader.exists(DIR + id + ".webp") else null)
	cloth.set_shader_parameter("noise_tex", mats.noise)
	eyes = mats.make(Mats.EYES)
	eyes.set_shader_parameter("tex", load(DIR + "tex/eye.webp"))
	_dress(body, {"skin": skin, "hair": hair, "cloth": cloth, "eyes": eyes})
	_root.scale = Vector3.ONE * float(TALL.get(id, 1.0))
	_set_up_clips()

func _set_up_zombie(mats: Mats) -> void:
	if not _kept.has(id):
		_kept[id] = load(DIR + id + ".scn")
	_root = (_kept[id] as PackedScene).instantiate()
	add_child(_root)
	_root.scale = Vector3.ONE * float(TALL.get(id, 1.0))
	skel = _find_skel(_root)
	body = _find_meshes(_root)[0]
	eyes = mats.make(Mats.EYES)
	eyes.set_shader_parameter("tex", load(DIR + "tex/eye.webp"))
	for i in body.mesh.get_surface_count():
		var kind: String = (body.mesh as ArrayMesh).surface_get_name(i)
		if kind == "eyes":
			body.set_surface_override_material(i, eyes)
			continue
		var was: BaseMaterial3D = body.mesh.surface_get_material(i)
		var m := mats.make(Mats.ROT, ["CUT"] if kind == "cut" else [])
		m.set_shader_parameter("tex", was.albedo_texture)
		m.set_shader_parameter("nrm", was.normal_texture)
		m.set_shader_parameter("noise_tex", mats.noise)
		body.set_surface_override_material(i, m)
		rot.append(m)
	skin = rot[0]
	hair = rot[0]
	cloth = rot[0]
	body.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	body.extra_cull_margin = 0.6

## Two of the same zombie in a room are not twins: size and tint by a number of their own.
func vary(n: int) -> void:
	var a := absi(n)
	_root.scale = Vector3.ONE * float(TALL.get(id, 1.0)) * (0.95 + 0.10 * float(a % 11) / 10.0)
	var t: Color = [Color(1, 1, 1), Color(0.80, 0.86, 0.80), Color(1.0, 0.90, 0.82), Color(0.78, 0.80, 0.90)][(a / 11) % 4]
	for m in rot:
		m.set_shader_parameter("tone", t)

func _set_up_clips() -> void:
	ap = AnimationPlayer.new()
	_root.add_child(ap)
	ap.root_node = ap.get_path_to(skel.get_parent())
	if _lib == null:
		_lib = load(DIR + "anims.res")
	ap.add_animation_library("", _lib)
	if _lib2 == null and ResourceLoader.exists(DIR + "mixamo.res"):
		_lib2 = load(DIR + "mixamo.res")
	if _lib2 != null:
		ap.add_animation_library("m", _lib2)
	_mod = Pose.new()
	_mod.who = self
	skel.add_child(_mod)
	play(idle_clip, 0.0)
	ap.seek(randf() * 2.0, true)

func _dress(mi: MeshInstance3D, by: Dictionary) -> void:
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var n: String = str((mi.mesh as ArrayMesh).surface_get_name(i)) if m == null else m.resource_name
		mi.set_surface_override_material(i, by.get(n, by.cloth))
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	mi.extra_cull_margin = 0.6

## true: only the shadow is drawn (the camera stands in this person).
var ghosted := false
func ghost(on: bool) -> void:
	if on == ghosted:
		return
	ghosted = on
	for mi in _find_meshes(_root):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## A second skinned piece on the same bones (hi-vis vest, riot armour, a hat), with its own sheet.
func wear(glb: String, mats: Mats) -> void:
	if wears(glb):
		return
	var n: Node3D = (load(DIR + glb + ".glb") as PackedScene).instantiate()
	for mi in _find_meshes(n):
		mi.owner = null
		mi.get_parent().remove_child(mi)
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		var m := mats.make(Mats.CLOTH)
		m.set_shader_parameter("sheet", load(DIR + glb + ".webp"))
		m.set_shader_parameter("noise_tex", mats.noise)
		_dress(mi, {"cloth": m})
		mi.set_meta("piece", glb)
		_extra.append(mi)
	n.free()

func take_off(glb: String) -> void:
	for mi in _extra.duplicate():
		if mi.get_meta("piece", "") == glb:
			_extra.erase(mi)
			mi.queue_free()

func wears(glb: String) -> bool:
	for mi in _extra:
		if mi.get_meta("piece", "") == glb:
			return true
	return false

## The clip as this build has it (a Mixamo one, or its stand-in).
func real(c: String) -> String:
	if c.begins_with("M_"):
		return "m/" + c if _lib2 != null and _lib2.has_animation(c) else str(STAND_IN.get(c, "Idle_Loop"))
	return c

func length_of(c: String) -> float:
	var r := real(c)
	return ap.get_animation(r).length if ap.has_animation(r) else 1.0

func play(c: String, blend: float = 0.25, pace: float = 1.0) -> void:
	c = real(c)
	if ap == null or not ap.has_animation(c):
		return
	if clip == c:
		ap.speed_scale = 1.0
		return
	clip = c
	ap.speed_scale = 1.0
	ap.play(c, blend, pace)

## A clip once, from its start, lasting `secs` (from: where in it to begin, 0..1; to: where it ends).
func act(c: String, secs: float = 0.0, blend: float = 0.10, from: float = 0.0, to: float = 1.0) -> void:
	c = real(c)
	if not ap.has_animation(c):
		return
	var ln := ap.get_animation(c).length * maxf(0.05, to - from)
	if secs <= 0.0:
		secs = ln
	clip = c
	ap.speed_scale = 1.0
	ap.play(c, blend, ln / secs)
	ap.seek(from * ap.get_animation(c).length, true)
	acting = secs

## Lying (or standing) as in the last frame of a clip, for good.
func rest_at(c: String, k: float = 1.0) -> void:
	c = real(c)
	if not ap.has_animation(c):
		return
	clip = c
	ap.play(c, 0.0)
	ap.seek(ap.get_animation(c).length * k - 0.01, true)
	ap.pause()
	frozen = true
	acting = 0.0

var acting := 0.0                # seconds a single act still runs (walk_at waits)

## One of them: grey skin, lit eyes, blood on the mouth and the clothes.
func infect(k: float, gore: float = 0.6) -> void:
	if not rot.is_empty():               # it came that way
		eyes.set_shader_parameter("sick", k)
		bleed(gore * k * 0.5)
		return
	skin.set_shader_parameter("sick", k)
	skin.set_shader_parameter("gore", gore * k)
	eyes.set_shader_parameter("sick", k)
	cloth.set_shader_parameter("gore", gore * k * 0.9)
	cloth.set_shader_parameter("dirt", k)

func bleed(k: float) -> void:
	for m in rot if not rot.is_empty() else [skin, cloth]:
		m.set_shader_parameter("gore", k)

func shine(name_: String, v: float) -> void:
	for m in rot if not rot.is_empty() else [skin, cloth]:
		m.set_shader_parameter(name_, v)

func far_out(m: float) -> void:
	for mi in _find_meshes(_root):
		mi.visibility_range_end = m

var frozen := false              # lying still: nothing starts her clip again

## Walks (or stands) at this many metres per second.
func walk_at(v: float) -> void:
	speed = v
	if frozen or acting > 0.0:
		return
	if v < 0.12:
		play(idle_clip, 0.25)
		ap.speed_scale = breathe
	elif v > run_from:
		play(run_clip, 0.18)
		ap.speed_scale = clampf(v / run_pace, 0.6, 1.6)
	else:
		play(walk_clip, 0.2)
		ap.speed_scale = clampf(v / walk_pace, 0.45, 1.8)

func look(at: Vector3) -> void:
	_look = at

func hold(hand: String, thing: Node3D) -> void:
	drop(hand)
	if thing == null:
		return
	var at := BoneAttachment3D.new()
	skel.add_child(at)
	at.bone_name = hand
	at.add_child(thing)
	held[hand] = at

func drop(hand: String) -> void:
	if held.has(hand):
		held[hand].queue_free()
		held.erase(hand)

## The hand goes to a point in the person's own space (k 0..1 eased in; null lets go).
func reach(hand: String, at: Variant, time: float = 0.45) -> void:
	if at == null:
		if _reach.has(hand):
			_reach[hand].want = 0.0
		return
	var r: Dictionary = _reach.get(hand, {"k": 0.0, "at": at})
	if r.k < 0.02:
		r.at = at
	r.to = at
	r.want = 1.0
	r.rate = 1.0 / maxf(time, 0.05)
	_reach[hand] = r

func burn(k: float) -> void:
	shine("burn", k)

## A bone's place in the world.
func bone(b: String) -> Vector3:
	var i := skel.find_bone(b)
	return skel.global_transform * skel.get_bone_global_pose(i).origin if i >= 0 else global_position + Vector3(0, 1.4, 0)

## Where a point of the resting body (as in the .glb) is right now, carried by one bone.
func on_body(b: String, rest: Vector3) -> Vector3:
	var i := skel.find_bone(b)
	if i < 0:
		return global_position + rest
	return skel.global_transform * (skel.get_bone_global_pose(i) * (skel.get_bone_global_rest(i).affine_inverse() * rest))

func head() -> Vector3:
	return bone("Head") + Vector3(0, 0.08, 0)

func _process(dt: float) -> void:
	if skel == null or dt <= 0.0:
		return
	acting = maxf(0.0, acting - dt)
	var p := global_position
	if _last == Vector3.INF or p.distance_squared_to(_last) > 9.0:
		_last = p
	var v := (p - _last) / dt
	_last = p
	_vel = _vel.lerp(v, clampf(dt * 9.0, 0.0, 1.0))
	# the hem and the hair trail behind the walk
	var want := global_basis.inverse() * (-_vel) * 0.055
	want = want.limit_length(0.20)
	want.y = 0.0
	if speed > 0.1:
		want.x += sin(ap.current_animation_position / maxf(0.1, ap.current_animation_length) * TAU) * 0.020
	_lag = _lag.lerp(want, clampf(dt * 6.0, 0.0, 1.0))
	cloth.set_shader_parameter("lag", _lag)
	hair.set_shader_parameter("lag", _lag)
	for h in _reach:
		var r: Dictionary = _reach[h]
		r.k = move_toward(r.k, r.want, dt * float(r.get("rate", 2.5)))
		r.at = (r.at as Vector3).lerp(r.get("to", r.at), clampf(dt * 7.0, 0.0, 1.0))
	# turn the head
	var yaw := 0.0
	var pitch := 0.0
	var on := 0.0
	if _look != Vector3.INF:
		var d := global_basis.inverse() * (_look - (p + Vector3(0, 1.55, 0)))
		yaw = atan2(d.x, d.z)
		pitch = -atan2(d.y, Vector2(d.x, d.z).length())
		if absf(yaw) < 1.9:
			on = 1.0
		yaw = clampf(yaw, -1.05, 1.05)
		pitch = clampf(pitch, -0.45, 0.5)
	_look_k = move_toward(_look_k, on, dt * 2.6)
	_look_now = _look_now.lerp(Vector3(yaw, pitch, 0.0), clampf(dt * 5.0, 0.0, 1.0))
	# footsteps: twice in every turn of the walk
	if speed > 0.1 and ap.current_animation_length > 0.0:
		var ph := fposmod(ap.current_animation_position / ap.current_animation_length * 2.0, 1.0)
		if ph < _phase_was - 0.5:
			stepped.emit()
		_phase_was = ph

static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skel(c)
		if s:
			return s
	return null

static func _find_meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out

## Runs after the clip: head and chest turn to what the person looks at, hands go where they are sent, and a limp.
class Pose extends SkeletonModifier3D:
	var who

	func _process_modification() -> void:
		var s := get_skeleton()
		if s == null or who == null:
			return
		var k: float = who._look_k
		var ln: Vector3 = who._look_now
		if k > 0.01:
			_turn(s, "spine_03", Vector3(ln.y * 0.10, ln.x * 0.22, 0) * k)
			_turn(s, "neck_01", Vector3(ln.y * 0.35, ln.x * 0.30, 0) * k)
			_turn(s, "Head", Vector3(ln.y * 0.55, ln.x * 0.40, 0) * k)
		if who.hobble > 0.01:
			var t: float = who.ap.current_animation_position / maxf(0.1, who.ap.current_animation_length) * TAU
			_turn(s, "pelvis", Vector3(0.05, 0, sin(t) * 0.09) * who.hobble)
			_turn(s, "spine_02", Vector3(0.16, 0, -sin(t) * 0.05) * who.hobble)
			_turn(s, "Head", Vector3(0.14, 0, 0) * who.hobble)
		for h in who._reach:
			var r: Dictionary = who._reach[h]
			if r.k > 0.005:
				_arm(s, str(h), r)

	## Turns a bone round the figure's own axes (x = nod, y = left/right, z = lean).
	func _turn(s: Skeleton3D, bone: String, e: Vector3) -> void:
		var i := s.find_bone(bone)
		if i < 0:
			return
		var g := s.get_bone_global_pose(i)
		var q := Basis.from_euler(e)
		g.basis = q * g.basis
		s.set_bone_global_pose(i, g)

	## Two-bone arm: shoulder and elbow bend so that the hand gets to the point.
	func _arm(s: Skeleton3D, hand: String, r: Dictionary) -> void:
		var side := "_l" if hand.ends_with("_l") else "_r"
		var a := s.find_bone("upperarm" + side)
		var b := s.find_bone("lowerarm" + side)
		var c := s.find_bone(hand)
		if a < 0 or b < 0 or c < 0:
			return
		var ga := s.get_bone_global_pose(a)
		var gb := s.get_bone_global_pose(b)
		var gc := s.get_bone_global_pose(c)
		var sc: float = who._root.scale.x
		var aim: Vector3 = (r.at as Vector3) / sc
		var kk: float = smoothstep(0.0, 1.0, r.k)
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

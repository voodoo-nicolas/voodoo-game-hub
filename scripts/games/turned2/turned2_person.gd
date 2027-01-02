extends Node3D

## Turned (3D): one person of Vellmoor. The body and clothes come from games/turned2/people/<id>.glb and
## .webp (tools/turned2_people.py), the movement from people/anims.res. A person faces +z.
##   set_up("vendor", level)      builds the figure
##   play("Idle_Talking_Loop")    a clip; walk_at(speed) picks and paces the walk by itself
##   look(point)                  turns head and chest towards a point (Vector3.INF = ahead)
##   hold(which hand, node), reach(hand bone, target)   things in the hands; the arm finds the target

const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const DIR := "res://games/turned2/people/"
const Clothes = preload("res://scripts/games/turned2/turned2_clothes.gd")
const HERS := Color(0.30, 0.142, 0.078)        # her hair
const HANDS := 0.88                            # her hands beside the model's (owner 2027-01-02: "a little too big")
const WOMEN := ["you", "you_coat", "parasol", "maid", "widow", "healer", "grey", "flowers", "washer"]
const HAIR := {"you": Color(0.30, 0.142, 0.078), "you_coat": Color(0.30, 0.142, 0.078), "tavernkeep": Color(0.20, 0.10, 0.05), "vendor": Color(0.16, 0.10, 0.06),
	"coachman": Color(0.12, 0.10, 0.09), "shopkeeper": Color(0.30, 0.28, 0.26), "owner": Color(0.30, 0.28, 0.26), "docker": Color(0.09, 0.07, 0.06),
	"parasol": Color(0.32, 0.20, 0.09), "maid": Color(0.14, 0.09, 0.06), "widow": Color(0.18, 0.17, 0.17), "witness": Color(0.13, 0.085, 0.05), "patron1": Color(0.17, 0.12, 0.07),
	"oldman": Color(0.62, 0.61, 0.58), "hunter": Color(0.10, 0.065, 0.04),
	"healer": Color(0.33, 0.28, 0.24), "clerk": Color(0.42, 0.40, 0.37), "thin": Color(0.36, 0.31, 0.24), "grey": Color(0.60, 0.60, 0.60), "soldier": Color(0.52, 0.51, 0.49),
	"nightwatch": Color(0.24, 0.17, 0.11), "silver": Color(0.09, 0.08, 0.08),
	"boy": Color(0.36, 0.22, 0.10), "grinder": Color(0.50, 0.48, 0.45), "flowers": Color(0.40, 0.18, 0.08), "baker": Color(0.30, 0.19, 0.10), "washer": Color(0.30, 0.22, 0.13)}
const TONE := {"docker": Color(0.86, 0.80, 0.76), "vendor": Color(0.98, 0.90, 0.86), "coachman": Color(0.97, 0.88, 0.84), "tavernkeep": Color(1.0, 0.89, 0.85),
	"oldman": Color(0.97, 0.93, 0.89), "hunter": Color(0.90, 0.90, 0.90), "healer": Color(0.96, 0.88, 0.83), "clerk": Color(0.98, 0.93, 0.88), "nightwatch": Color(0.99, 0.90, 0.85), "grinder": Color(0.90, 0.82, 0.76), "flowers": Color(1.0, 0.90, 0.86), "baker": Color(1.0, 0.90, 0.86)}
const PALE := {"watcher": 0.35, "thin": 0.60, "grey": 0.66, "soldier": 0.55, "silver": 0.18}      # how little blood there is in a face
const BUILT := {"thin": 0.93, "grey": 0.94, "clerk": 0.96}                                       # narrower than the others
const TALL := {"you": 0.965, "you_coat": 0.965, "newspaper": 0.985, "witness": 0.97, "shopkeeper": 0.96, "owner": 0.96, "maid": 0.95, "widow": 0.94, "parasol": 0.98, "docker": 1.03, "coachman": 1.02,
	"oldman": 0.985, "hunter": 1.02, "healer": 0.955, "clerk": 0.965, "thin": 1.02, "grey": 0.955, "soldier": 0.99, "nightwatch": 0.98,
	"boy": 0.74, "grinder": 0.95, "flowers": 0.95, "baker": 0.99, "washer": 0.96}

signal stepped

var id := ""
var level := 1
var skel: Skeleton3D
var ap: AnimationPlayer
var body: MeshInstance3D
var cloth: ShaderMaterial
var skin: ShaderMaterial
var hair: ShaderMaterial
var clip := ""
var speed := 0.0               # metres per second it is walking at
var idle_clip := "Idle_Loop"
var walk_clip := "Walk_Loop"
var sneaking := false
var hobble := 0.0
var held := {}                 # hand bone -> Node3D
var _root: Node3D
var _hers := false                  # this is her, in whatever she wears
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
static var _mesh_cache := {}

func set_up(p_id: String, lv: int, mats: Mats) -> void:
	id = p_id
	level = lv
	name = id.capitalize().replace(" ", "")
	var of := Clothes.files(id)
	_hers = id.begins_with("you")
	_root = (load(DIR + of[0] + ".glb") as PackedScene).instantiate()
	add_child(_root)
	skel = _find_skel(_root)
	for mi in _find_meshes(_root):
		body = mi
	var fem := id in WOMEN or _hers
	var h := "hair2" if fem else "hair1"
	skin = mats.make(Mats.SKIN, ["SSS"] if lv >= 3 and preload("res://scripts/games/turned2/turned2_look.gd").forward_plus() else [])
	skin.set_shader_parameter("tex", load(DIR + "tex/skin_%s.webp" % ("f" if fem else "m")))
	skin.set_shader_parameter("nrm", load(DIR + "tex/skin_%s_n.webp" % ("f" if fem else "m")))
	skin.set_shader_parameter("tone", TONE.get(id, Color(1.0, 0.94, 0.91)))
	skin.set_shader_parameter("pale", 0.62 if _hers else float(PALE.get(id, 0.05)))
	hair = mats.make(Mats.HAIR)
	hair.set_shader_parameter("tex", load(DIR + "tex/%s.webp" % h))
	hair.set_shader_parameter("nrm", load(DIR + "tex/%s_n.webp" % h))
	hair.set_shader_parameter("puff", 0.020 if id == "you_coat" else (0.008 if of[0] == "you_green" else 0.0))      # it lies on the coat, not in it
	hair.set_shader_parameter("tone", HAIR.get(id, HERS if _hers else Color(0.15, 0.09, 0.055)))
	cloth = mats.make(Mats.CLOTH)
	_bed()
	cloth.set_shader_parameter("sheet", load(DIR + of[1] + ".webp") if ResourceLoader.exists(DIR + of[1] + ".webp") else null)
	var eye := mats.make(Mats.EYE)
	eye.set_shader_parameter("tex", load(DIR + "tex/eye.webp"))
	_lv = lv
	_dress(body, {"skin": skin, "hair": hair, "cloth": cloth, "eyes": eye})
	_root.scale = Vector3(float(BUILT.get(id, 1.0)), 1.0, float(BUILT.get(id, 1.0))) * float(TALL.get("you" if _hers else id, 1.0))
	ap = AnimationPlayer.new()
	_root.add_child(ap)
	ap.root_node = ap.get_path_to(skel.get_parent())
	if _lib == null:
		_lib = load(DIR + "anims.res")
	ap.add_animation_library("", _lib)
	_mod = Pose.new()
	_mod.who = self
	skel.add_child(_mod)
	play(idle_clip, 0.0)
	ap.seek(randf() * 2.0, true)
	_thrift = lv <= 1 and not _hers
	if _thrift:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

## On the two low levels somebody far off moves in fewer pictures a second, and somebody not to be seen not at all: seven people in a
## market cost a slow PC a fifth of its time.
var _thrift := false
var _due := 0.0
var _far := false                # too far for a shadow of their own (level 0)
func _move_on(dt: float, p: Vector3) -> void:
	_due += dt
	var cam := get_viewport().get_camera_3d()
	var d := 0.0 if cam == null else p.distance_to(cam.global_position)
	if d < 10.0 or _due > (0.045 if d < 18.0 else 0.085):
		ap.advance(_due)
		_due = 0.0
	if level == 0 and _far != (d > (12.0 if _far else 13.5)):
		_far = not _far
		if not ghosted:
			for mi in _find_meshes(_root):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

var _lv := 2                   # the picture level she or he was made for
func _dress(mi: MeshInstance3D, by: Dictionary) -> void:
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var n: String = str(mi.mesh.get("surface_%d/name" % i)) if m == null else m.resource_name
		mi.set_surface_override_material(i, by.get(n, by.cloth))
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	mi.layers = Mats.Air.LAYER
	mi.lod_bias = [0.6, 0.8, 1.0, 1.0][clampi(_lv, 0, 3)]
	mi.extra_cull_margin = 0.6

## true: only the shadow is drawn (the camera stands in this person).
var ghosted := false
func ghost(on: bool) -> void:
	if on == ghosted:
		return
	ghosted = on
	for mi in _find_meshes(_root):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## A second skinned piece on the same bones (the scarf).
func wear(glb: String, tint: Color, mats: Mats) -> void:
	var n: Node3D = (load(DIR + glb + ".glb") as PackedScene).instantiate()
	for mi in _find_meshes(n):
		mi.owner = null
		mi.get_parent().remove_child(mi)
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		var m := mats.make(Mats.CLOTH)
		var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		im.fill(Color(tint.r, tint.g, tint.b, 0.5))
		m.set_shader_parameter("sheet", ImageTexture.create_from_image(im))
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

func play(c: String, blend: float = 0.25, pace: float = 1.0) -> void:
	if ap == null or not ap.has_animation(c):
		return
	if clip == c:
		ap.speed_scale = 1.0
		return
	clip = c
	ap.play(c, blend, pace)

var frozen := false              # lying still: nothing starts her clip again
# somebody hurt, on his back against something (the wounded man)
var propped := 0.0               # 0 flat ... 1 half sitting
var gasp := 0.0                  # 1 he fights for breath, 0 he has stopped
var gasp_rate := 2.9             # how fast (radians a second; somebody who sleeps: 1.25)
var nod := Vector3.ZERO          # how his head hangs: x forward, y to his left, z aside
var nod_to := Vector3.ZERO
var real := {}                   # bone -> its pose with all that added (for bone() and on_body())
var _gasp_t := 0.0

## Walks (or stands) at this many metres per second.
func walk_at(v: float) -> void:
	speed = v
	if frozen:
		return
	if v < 0.08:
		play("Crouch_Idle_Loop" if sneaking else idle_clip, 0.22)
		ap.speed_scale = breathe
		return
	if sneaking:
		play("Crouch_Fwd_Loop", 0.2)
		ap.speed_scale = clampf(v / 1.35, 0.5, 1.5)
	elif v > 3.4:
		play("Jog_Fwd_Loop", 0.18)
		ap.speed_scale = clampf(v / 4.4, 0.7, 1.3)
	else:
		play(walk_clip, 0.2)
		ap.speed_scale = clampf(v / 1.55, 0.55, 1.6)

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
	if _hers and hand.begins_with("hand"):
		thing.scale /= HANDS                     # (her hands are smaller, what they hold is not)
	held[hand] = at

func drop(hand: String) -> void:
	if held.has(hand):
		held[hand].queue_free()
		held.erase(hand)

## The hand goes to a point in the person's own space (k 0..1 eased in; null lets go). With `palm` (the way the open
## hand looks) and `fingers` (the way they point) it is the palm that comes to lie there, turned like that.
func reach(hand: String, at: Variant, time: float = 0.45, palm := Vector3.ZERO, fingers := Vector3.ZERO) -> void:
	if at == null:
		if _reach.has(hand):
			_reach[hand].want = 0.0
		return
	var r: Dictionary = _reach.get(hand, {"k": 0.0, "at": at})
	if r.k < 0.02:
		r.at = at
	r.to = at
	if palm != Vector3.ZERO:
		var fresh: bool = r.k < 0.02 or not r.has("palm")
		r.palm_to = palm.normalized()
		r.fingers_to = (fingers - palm * fingers.dot(palm) / palm.length_squared()).normalized()
		if fresh:
			r.palm = r.palm_to
			r.fingers = r.fingers_to
	else:
		r.erase("palm")
	r.want = 1.0
	r.rate = 1.0 / maxf(time, 0.05)
	_reach[hand] = r

## Her own face and neck: [hand, bone, the point on the resting body, the way the palm looks, the way the fingers point].
const FACE_AND_NECK := {
	"brow": ["hand_r", "Head", Vector3(-0.030, 1.700, 0.100), Vector3(0.15, -0.10, -1.0), Vector3(0.80, 0.60, 0.0)],
	"eyes": ["hand_r", "Head", Vector3(-0.028, 1.650, 0.108), Vector3(0.12, 0.0, -1.0), Vector3(0.62, 0.78, 0.0)],
	"eyes2": ["hand_r", "Head", Vector3(-0.004, 1.628, 0.116), Vector3(0.05, 0.10, -1.0), Vector3(0.55, 0.83, 0.0)],
	"cheek": ["hand_r", "Head", Vector3(-0.062, 1.590, 0.070), Vector3(0.62, 0.05, -0.78), Vector3(0.22, 0.95, 0.10)],
	"mouth": ["hand_r", "Head", Vector3(0.004, 1.578, 0.106), Vector3(0.05, 0.0, -1.0), Vector3(0.84, 0.54, 0.0)],
	"neck": ["hand_r", "neck_01", Vector3(0.050, 1.486, 0.026), Vector3(-0.52, 0.05, -0.85), Vector3(0.80, 0.34, -0.48)],
	"neck_l": ["hand_l", "neck_01", Vector3(0.078, 1.492, 0.010), Vector3(-0.86, 0.0, -0.50), Vector3(-0.22, 0.72, -0.62)],
}

func touch_self(what: String, time: float = 0.45) -> void:
	var w: Array = FACE_AND_NECK[what]
	reach(w[0], global_transform.affine_inverse() * on_body(w[1], w[2]), time, w[3], w[4])

func burn(k: float) -> void:
	for m in [skin, cloth]:
		m.set_shader_parameter("burn", k)

## A bone's place in the world.
func bone(b: String) -> Vector3:
	var i := skel.find_bone(b)
	if real.has(b):
		return skel.global_transform * (real[b] as Transform3D).origin
	return skel.global_transform * skel.get_bone_global_pose(i).origin if i >= 0 else global_position + Vector3(0, 1.4, 0)

## Where a point of the resting body (as in the .glb) is right now, carried by one bone.
func on_body(b: String, rest: Vector3) -> Vector3:
	var i := skel.find_bone(b)
	if i < 0:
		return global_position + rest
	return skel.global_transform * ((real[b] if real.has(b) else skel.get_bone_global_pose(i)) * (skel.get_bone_global_rest(i).affine_inverse() * rest))

func head() -> Vector3:
	return bone("Head") + Vector3(0, 0.08, 0)

func _process(dt: float) -> void:
	if skel == null or dt <= 0.0:
		return
	var p := global_position
	if _thrift:
		if not is_visible_in_tree():
			_last = p
			return
		_move_on(dt, p)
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
	if bed.w > 0.5:
		_lag = Vector3.ZERO
	cloth.set_shader_parameter("lag", _lag)
	hair.set_shader_parameter("lag", _lag)
	for h in _reach:
		var r: Dictionary = _reach[h]
		r.k = move_toward(r.k, r.want, dt * float(r.get("rate", 2.5)))
		r.at = (r.at as Vector3).lerp(r.get("to", r.at), clampf(dt * 7.0, 0.0, 1.0))
		if r.has("palm"):
			r.palm = (r.palm as Vector3).lerp(r.palm_to, clampf(dt * 7.0, 0.0, 1.0)).normalized()
			r.fingers = (r.fingers as Vector3).lerp(r.fingers_to, clampf(dt * 7.0, 0.0, 1.0)).normalized()
	if propped > 0.0:
		_gasp_t += dt
		nod = nod.lerp(nod_to, clampf(dt * 1.6, 0.0, 1.0))
	elif nod != nod_to:                                      # somebody who stands and bows, or nods
		nod = nod.lerp(nod_to, clampf(dt * 3.0, 0.0, 1.0)) if nod.distance_to(nod_to) > 0.004 else nod_to
	# turn the head
	var yaw := 0.0
	var pitch := 0.0
	var on := 0.0
	if _look != Vector3.INF and propped <= 0.0:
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
		if who.propped > 0.01:
			var br: float = sin(who._gasp_t * who.gasp_rate) * 0.040 * who.gasp
			_turn(s, "spine_01", Vector3(0.44 + br * 0.5, 0, 0) * who.propped)
			_turn(s, "spine_02", Vector3(0.26 + br, 0, 0) * who.propped)
			_turn(s, "spine_03", Vector3(0.12 - br * 0.5, 0, 0) * who.propped)
			_turn(s, "neck_01", who.nod * 0.4)
			_turn(s, "Head", who.nod * 0.6)
		elif who.nod != Vector3.ZERO:
			_turn(s, "spine_02", who.nod * 0.45)
			_turn(s, "neck_01", who.nod * 0.30)
			_turn(s, "Head", who.nod * 0.45)
		for h in who._reach:
			var r: Dictionary = who._reach[h]
			if r.k > 0.005:
				_arm(s, str(h), r)
		if who._hers:
			for h in ["hand_l", "hand_r"]:
				var i := s.find_bone(h)
				var g := s.get_bone_global_pose(i)
				g.basis = g.basis.orthonormalized() * HANDS
				s.set_bone_global_pose(i, g)
		if who.propped > 0.01:
			for b in ["Head", "neck_01", "spine_02", "spine_03", "hand_r", "hand_l"]:
				who.real[b] = s.get_bone_global_pose(s.find_bone(b))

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
		if r.has("palm"):                                   # the wrist: behind the palm, a little off the skin
			var span := gc.origin.distance_to(s.get_bone_global_pose(s.find_bone("middle_01" + side)).origin)
			aim -= (r.fingers as Vector3) * span * 0.85 + (r.palm as Vector3) * 0.022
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
		if not r.has("palm"):
			return
		# the hand turns; the forearm takes half of the twist, as arms do
		var q3 := _to_palm(s, c, side, r)
		var axis := (end - el).normalized()
		var twist := wrapf(2.0 * atan2(Vector3(q3.x, q3.y, q3.z).dot(axis), q3.w), -PI, PI)
		gb.basis = Basis(axis, twist * 0.5 * kk) * gb.basis
		s.set_bone_global_pose(b, gb)
		q3 = _to_palm(s, c, side, r)
		gc = s.get_bone_global_pose(c)
		gc.basis = Basis(Quaternion.IDENTITY.slerp(q3, kk)) * gc.basis
		s.set_bone_global_pose(c, gc)

	## The turn from how the hand is held now to how it should be.
	func _to_palm(s: Skeleton3D, c: int, side: String, r: Dictionary) -> Quaternion:
		var o := s.get_bone_global_pose(c).origin
		var f := (s.get_bone_global_pose(s.find_bone("middle_01" + side)).origin - o).normalized()
		var t := s.get_bone_global_pose(s.find_bone("index_01" + side)).origin - s.get_bone_global_pose(s.find_bone("pinky_01" + side)).origin
		var n := (t.cross(f) if side == "_r" else f.cross(t)).normalized()
		var now := Basis(f, n, f.cross(n))
		var fd: Vector3 = r.fingers
		var nd: Vector3 = (r.palm as Vector3) - fd * fd.dot(r.palm)
		nd = nd.normalized()
		return Quaternion((Basis(fd, nd, fd.cross(nd)) * now.inverse()).orthonormalized())

var bed := Vector4.ZERO              # where this one lies (turned2_mats.gd BED); w 0 = on their feet
var _bed_way := Vector2(1, 0)

## On a bed: `at` the middle of the body on the mattress, `way` from the feet to the head. Vector3.INF = up again.
func lie_on(at: Vector3, way: Vector2 = Vector2(1, 0)) -> void:
	bed = Vector4.ZERO if at == Vector3.INF else Vector4(at.x, at.y, at.z, 1.0)
	_bed_way = way
	_bed()

## Under a blanket (true), or on top of the bed.
var covered := false
func cover(on: bool) -> void:
	if on != covered:
		covered = on
		_bed()

func _bed() -> void:
	for m in [cloth, hair]:
		if m != null:
			m.set_shader_parameter("bed", Vector4(bed.x, bed.y, bed.z, bed.w * (2.0 if covered else 1.0)))
			m.set_shader_parameter("bed_way", _bed_way)

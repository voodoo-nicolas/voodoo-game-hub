extends SceneTree

## Turned (3D): builds games/turned2/people/anims.res (one AnimationLibrary) from Quaternius' Universal
## Animation Library 1 + 2 in the owner's 3D library (CC0). Only the clips the game uses are kept; every
## track is re-pathed to "Skeleton3D:<bone>", and only the pelvis keeps its position track, so the same
## clips fit the women and the men (tools/sniper_shot_anims.gd does the same).
##   godot --headless --path . --script res://tools/turned2_anims.gd [-- <library folder>]

const LIBS := ["quaternius/universalanimationlibrary/UAL1_Standard.glb",
	"quaternius/universalanimationlibrary2/Unreal-Godot/UAL2_Standard.glb"]
const KEEP := ["Idle_Loop", "Walk_Loop", "Walk_Formal_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Crouch_Idle_Loop", "Crouch_Fwd_Loop",
	"Sitting_Enter", "Sitting_Exit", "Sitting_Idle_Loop", "Sitting_Talking_Loop", "Idle_Talking_Loop", "Idle_Torch_Loop", "Interact",
	"PickUp_Table", "Fixing_Kneeling", "Hit_Chest", "Hit_Head", "Death01", "Push_Loop",
	"LayToIdle", "Idle_FoldArms_Loop", "Idle_Lantern_Loop", "Idle_No_Loop", "Yes", "Consume", "Chest_Open", "Walk_Carry_Loop", "Idle_Rail_Loop"]
const LOOPED := ["Fixing_Kneeling"]
## Standing about: the library's idles stand like a boxer (feet far apart, knees bent, fists). calm() makes townspeople of them.
const CALM := ["Idle_Loop", "Idle_Talking_Loop", "Idle_No_Loop", "Idle_Lantern_Loop", "Idle_FoldArms_Loop"]
const FPS := 15.0

func _init() -> void:
	var root := "D:/dev/3d"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		root = args[0]
	var lib := AnimationLibrary.new()
	for rel in LIBS:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_file(root + "/" + rel, st)
		if err != OK:
			print("FAILED to read ", rel, " (", err, ")")
			continue
		var scene := doc.generate_scene(st)
		var ap: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)
		for an in ap.get_animation_list():
			if not (str(an) in KEEP):
				continue
			var a: Animation = ap.get_animation(an).duplicate(true)
			for i in range(a.get_track_count() - 1, -1, -1):
				var bone := str(a.track_get_path(i).get_concatenated_subnames())
				var tt := a.track_get_type(i)
				if bone == "" or tt == Animation.TYPE_SCALE_3D or (tt == Animation.TYPE_POSITION_3D and bone != "pelvis"):
					a.remove_track(i)
					continue
				a.track_set_path(i, NodePath("Skeleton3D:" + bone))
			if str(an) in CALM:
				calm(a, scene.find_children("*", "Skeleton3D", true, false)[0], str(an))
			a.loop_mode = Animation.LOOP_LINEAR if (str(an).ends_with("_Loop") or str(an) in LOOPED) else Animation.LOOP_NONE
			lib.add_animation(an, a)
			print("  ", an, "  ", snappedf(a.length, 0.01), " s  ", a.get_track_count(), " tracks")
		scene.free()
	for k in KEEP:
		if not lib.has_animation(k):
			print("MISSING ", k)
	var e := ResourceSaver.save(lib, "res://games/turned2/people/anims.res", ResourceSaver.FLAG_COMPRESS)
	print("saved ", lib.get_animation_list().size(), " clips, error ", e)
	quit()

## The feet come under the hips, the legs nearly straight, the arms hang down beside the body and the hands open.
func calm(a: Animation, s: Skeleton3D, an: String) -> void:
	var rot := {}
	var pel := -1
	for i in a.get_track_count():
		var bone := str(a.track_get_path(i).get_concatenated_subnames())
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			rot[s.find_bone(bone)] = i
		elif bone == "pelvis":
			pel = i
	var hip := s.find_bone("pelvis")
	var n := maxi(2, int(a.length * FPS))
	var out := {}
	for b in rot:
		out[b] = []
	var ups: Array = []
	for f in n + 1:
		var t := a.length * f / n
		for b in s.get_bone_count():
			s.set_bone_pose(b, s.get_bone_rest(b))
		for b in rot:
			s.set_bone_pose_rotation(b, a.rotation_track_interpolate(rot[b], t))
		if pel >= 0:
			s.set_bone_pose_position(hip, a.position_track_interpolate(pel, t))
		_legs(s, hip)
		for side in ["_l", "_r"]:
			if an == "Idle_FoldArms_Loop" or an == "Idle_Lantern_Loop" and _hand_up(s, side):
				continue
			_arm(s, side, 0.85 if an == "Idle_Loop" else 0.45)
		for b in rot:
			out[b].append(s.get_bone_pose_rotation(b))
		ups.append(s.get_bone_pose_position(hip))
	for b in rot:
		_keys(a, rot[b], out[b], n)
	if pel >= 0:
		_keys(a, pel, ups, n)

func _keys(a: Animation, i: int, v: Array, n: int) -> void:
	for k in range(a.track_get_key_count(i) - 1, -1, -1):
		a.track_remove_key(i, k)
	for f in v.size():
		if v[f] is Quaternion:
			a.rotation_track_insert_key(i, a.length * f / n, (v[f] as Quaternion).normalized())
		else:
			a.position_track_insert_key(i, a.length * f / n, v[f])

func _hand_up(s: Skeleton3D, side: String) -> bool:
	return _at(s, s.find_bone("hand" + side)).origin.y > _at(s, s.find_bone("pelvis")).origin.y + 0.12

## Where a bone is in the figure's space: worked out here, because outside the tree a skeleton does not keep up.
func _at(s: Skeleton3D, b: int) -> Transform3D:
	var l := s.get_bone_pose(b)
	var p := s.get_bone_parent(b)
	return l if p < 0 else _at(s, p) * l

func _put(s: Skeleton3D, b: int, g: Transform3D) -> void:
	var p := s.get_bone_parent(b)
	var l := g if p < 0 else _at(s, p).affine_inverse() * g
	s.set_bone_pose_position(b, l.origin)
	s.set_bone_pose_rotation(b, l.basis.get_rotation_quaternion())

## Turns bone b in the figure's space.
func _spin(s: Skeleton3D, b: int, q: Quaternion) -> void:
	var g := _at(s, b)
	g.basis = Basis(q) * g.basis
	_put(s, b, g)

func _legs(s: Skeleton3D, hip: int) -> void:
	var g := _at(s, hip)
	var long := 0.0
	var ankle := 0.0
	for side in ["_l", "_r"]:
		var q := [s.find_bone("thigh" + side), s.find_bone("calf" + side), s.find_bone("foot" + side)]
		long = _at(s, q[0]).origin.distance_to(_at(s, q[1]).origin) + _at(s, q[1]).origin.distance_to(_at(s, q[2]).origin)
		ankle = s.get_bone_global_rest(q[2]).origin.y
	var top := _at(s, s.find_bone("thigh_l")).origin.y
	g.origin.x *= 0.5
	g.origin.y += ankle + long * 0.987 - top               # up, until the knees are only just bent (it goes on breathing)
	_put(s, hip, g)
	for side in ["_l", "_r"]:
		var sg := 1.0 if side == "_l" else -1.0
		var ia := s.find_bone("thigh" + side)
		var ib := s.find_bone("calf" + side)
		var ic := s.find_bone("foot" + side)
		var foot := _at(s, ic).basis
		var a := _at(s, ia).origin
		var b := _at(s, ib).origin
		var c := _at(s, ic).origin
		var goal := Vector3(sg * 0.105, ankle, a.z - 0.02 + (0.05 if side == "_l" else -0.035))
		var l1 := a.distance_to(b)
		var l2 := b.distance_to(c)
		var d := goal - a
		var ln := minf(d.length(), l1 + l2 - 0.001)
		d = d.normalized()
		var pole := Vector3(sg * 0.10, 0, 1)
		pole = (pole - d * pole.dot(d)).normalized()
		var ca := clampf((l1 * l1 + ln * ln - l2 * l2) / (2.0 * l1 * ln), -1.0, 1.0)
		var knee := a + d * l1 * ca + pole * l1 * sqrt(maxf(0.0, 1.0 - ca * ca))
		_spin(s, ia, Quaternion((b - a).normalized(), (knee - a).normalized()))
		b = _at(s, ib).origin
		c = _at(s, ic).origin
		_spin(s, ib, Quaternion((c - b).normalized(), (a + d * ln - b).normalized()))
		# the foot flat on the ground, a little turned out: as it is at rest, round the upright
		var gc := _at(s, ic)
		gc.basis = Basis(Vector3.UP, sg * 0.16) * s.get_bone_global_rest(ic).basis
		_put(s, ic, gc)
		var toe := s.find_bone("ball" + side)
		if toe >= 0:
			s.set_bone_pose_rotation(toe, s.get_bone_rest(toe).basis.get_rotation_quaternion())

func _arm(s: Skeleton3D, side: String, k: float) -> void:
	var sg := 1.0 if side == "_l" else -1.0
	var ia := s.find_bone("upperarm" + side)
	var ib := s.find_bone("lowerarm" + side)
	var ic := s.find_bone("hand" + side)
	var a := _at(s, ia).origin
	var b := _at(s, ib).origin
	var now := (b - a).normalized()
	var low := clampf(-now.y * 1.4 - 0.2, 0.0, 1.0) * k          # (an arm that is up is saying something: leave it)
	_spin(s, ia, Quaternion.IDENTITY.slerp(Quaternion(now, Vector3(sg * 0.17, -1.0, -0.05).normalized()), low))
	b = _at(s, ib).origin
	var c := _at(s, ic).origin
	var fore := (c - b).normalized()
	var low2 := clampf(-fore.y * 1.4 + 0.1, 0.0, 1.0) * k
	_spin(s, ib, Quaternion.IDENTITY.slerp(Quaternion(fore, Vector3(sg * -0.02, -1.0, 0.22).normalized()), low2))
	for f in ["thumb", "index", "middle", "ring", "pinky"]:       # half open
		for j in 3:
			var i := s.find_bone("%s_0%d%s" % [f, j + 1, side])
			if i >= 0:
				s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i).slerp(s.get_bone_rest(i).basis.get_rotation_quaternion(), 0.62 * k))

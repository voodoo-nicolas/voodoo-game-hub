extends SceneTree

## Last Shift 3D: builds its two animation libraries on the bones of Quaternius' base characters.
##   godot --headless --path . --script res://tools/last_shift2_anims.gd [-- <library folder>]
## games/last_shift2/people/anims.res : clips of Universal Animation Library 1 + 2 (CC0), committed.
## games/last_shift2/people/mixamo.res : the owner's Mixamo clips (D:/dev/3d/mixamo/*.fbx) carried over to
## these bones. NOT committed: Adobe lets Mixamo clips ship inside a game, not be handed out as files
## (.gitignore, PRIVATE_FILES in tools/hub.py). last_shift2_person.gd falls back to anims.res without it.
## Every track is "Skeleton3D:<bone>"; only the pelvis keeps its position, so one clip fits everybody.

const OUT := "res://games/last_shift2/people/"
const LIBS := ["quaternius/universalanimationlibrary/UAL1_Standard.glb",
	"quaternius/universalanimationlibrary2/Unreal-Godot/UAL2_Standard.glb"]
const KEEP := ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Crouch_Idle_Loop", "Crouch_Fwd_Loop",
	"Sitting_Idle_Loop", "Sitting_Talking_Loop", "Idle_Talking_Loop", "Idle_TalkingPhone_Loop", "Interact", "PickUp_Table", "Fixing_Kneeling",
	"Hit_Chest", "Hit_Head", "Hit_Knockback", "Death01", "Push_Loop", "Punch_Cross", "Punch_Jab", "Pistol_Idle_Loop", "Pistol_Shoot", "Pistol_Reload", "Pistol_Aim_Neutral",
	"Sword_Attack", "Sword_Idle", "Zombie_Idle_Loop", "Zombie_Walk_Fwd_Loop", "Zombie_Scratch", "OverhandThrow", "Melee_Hook", "LayToIdle",
	"Idle_No_Loop", "Idle_FoldArms_Loop", "Consume", "Walk_Carry_Loop"]
const LOOPED := ["Fixing_Kneeling"]
## Mixamo file -> [our clip, loops, stays on the spot]
const MIX := {"Drunk Walk": ["M_Shamble", true, true], "Drunk Idle Variation": ["M_Sway", true, true], "Orc Idle": ["M_BruteIdle", true, true], "Crawling": ["M_Crawl", true, true],
	"Injured Run": ["M_HurtRun", true, true], "Running": ["M_Run", true, true], "Dying": ["M_Die", false, false], "Falling Flat Impact": ["M_FallFlat", false, false],
	"Standing Melee Attack Downward": ["M_Smash", false, true], "Hit Reaction": ["M_Hit", false, true], "Laying Moaning": ["M_Lie", true, false], "Tonic Seizure": ["M_Seizure", true, false],
	"Breathing Idle": ["M_Breathe", true, true], "Idle": ["M_Idle", true, true], "Walking": ["M_Walk", true, true], "Thinking": ["M_Think", true, true], "Standing Arguing": ["M_Argue", true, true],
	"Opening A Lid": ["M_Lid", false, true], "Picking Up": ["M_PickUp", false, true], "Defeated": ["M_Defeated", false, true], "Sitting Idle": ["M_Sit", true, true]}
const MAP := {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Spine1", "spine_03": "Spine2", "neck_01": "Neck", "Head": "Head",
	"clavicle_l": "LeftShoulder", "upperarm_l": "LeftArm", "lowerarm_l": "LeftForeArm", "hand_l": "LeftHand", "thigh_l": "LeftUpLeg", "calf_l": "LeftLeg", "foot_l": "LeftFoot", "ball_l": "LeftToeBase",
	"clavicle_r": "RightShoulder", "upperarm_r": "RightArm", "lowerarm_r": "RightForeArm", "hand_r": "RightHand", "thigh_r": "RightUpLeg", "calf_r": "RightLeg", "foot_r": "RightFoot", "ball_r": "RightToeBase"}
const FINGERS := {"thumb": "Thumb", "index": "Index", "middle": "Middle", "ring": "Ring", "pinky": "Pinky"}
const FPS := 24.0

func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var s := _find(c, cls)
		if s:
			return s
	return null

static func plain(bone: String) -> String:
	for pre in ["mixamorig:", "mixamorig_", "mixamorig"]:
		if bone.begins_with(pre):
			return bone.substr(pre.length())
	return bone

func _init() -> void:
	var root := "D:/dev/3d"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		root = args[0]
	var ue := _free_clips(root)
	_mixamo(root, ue)
	quit()

func _free_clips(root: String) -> Skeleton3D:
	var lib := AnimationLibrary.new()
	var skel: Skeleton3D = null
	for rel in LIBS:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(root + "/" + rel, st) != OK:
			print("FAILED to read ", rel)
			continue
		var scene := doc.generate_scene(st)
		var ap: AnimationPlayer = _find(scene, "AnimationPlayer")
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
			a.loop_mode = Animation.LOOP_LINEAR if (str(an).ends_with("_Loop") or str(an) in LOOPED) else Animation.LOOP_NONE
			lib.add_animation(an, a)
		if skel == null:
			skel = _find(scene, "Skeleton3D")
			skel.get_parent().remove_child(skel)
		scene.free()
	for k in KEEP:
		if not lib.has_animation(k):
			print("MISSING ", k)
	print("free clips: ", lib.get_animation_list().size(), "  error ", ResourceSaver.save(lib, OUT + "anims.res", ResourceSaver.FLAG_COMPRESS))
	return skel

func _mixamo(root: String, ue: Skeleton3D) -> void:
	var lib := AnimationLibrary.new()
	# the rest pose of the base characters in world space (a T pose, facing +z)
	var urest := {}
	for i in ue.get_bone_count():
		urest[i] = ue.get_bone_global_rest(i)
	var pel := ue.find_bone("pelvis")
	var uhip: float = urest[pel].origin.y
	print("base hips at ", urest[pel].origin, "  arm dir ", (urest[ue.find_bone("hand_l")].origin - urest[ue.find_bone("upperarm_l")].origin).normalized())
	for file in MIX:
		var doc := FBXDocument.new()
		var st := FBXState.new()
		var path: String = root + "/mixamo/" + file + ".fbx"
		if not FileAccess.file_exists(path) or doc.append_from_file(path, st) != OK:
			print("no ", file)
			continue
		var scene := doc.generate_scene(st)
		var ms: Skeleton3D = _find(scene, "Skeleton3D")
		var ap: AnimationPlayer = _find(scene, "AnimationPlayer")
		if ms == null or ap == null:
			print("nothing in ", file)
			scene.free()
			continue
		var by := {}
		for i in ms.get_bone_count():
			by[plain(ms.get_bone_name(i))] = i
		var best: Animation = null
		for an in ap.get_animation_list():
			var q := ap.get_animation(an)
			if best == null or q.get_track_count() * q.length > best.get_track_count() * best.length:
				best = q
		# local tracks of the source
		var rot := {}
		var hips_pos := -1
		for t in best.get_track_count():
			var b: int = ms.find_bone(str(best.track_get_path(t).get_concatenated_subnames()))
			if b < 0:
				continue
			if best.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot[b] = t
			elif best.track_get_type(t) == Animation.TYPE_POSITION_3D and b == by.get("Hips", -2):
				hips_pos = t
		var up := Basis.IDENTITY          # the source's armature may lie on its back or be in centimetres
		var node: Node = ms
		while node is Node3D and node != scene:
			up = (node as Node3D).transform.basis.orthonormalized() * up
			node = node.get_parent()
		var grest := {}
		for i in ms.get_bone_count():
			grest[i] = up * ms.get_bone_global_rest(i).basis.orthonormalized()
		var hr: Vector3 = up * ms.get_bone_global_rest(by.Hips).origin
		var k := uhip / hr.y
		var pairs := {}                    # our bone -> theirs
		for m in MAP:
			if by.has(MAP[m]):
				pairs[ue.find_bone(m)] = by[MAP[m]]
		for f in FINGERS:
			for j in 3:
				for s in [["_l", "Left"], ["_r", "Right"]]:
					var a := ue.find_bone("%s_%02d%s" % [f, j + 1, s[0]])
					var theirs := "%sHand%s%d" % [s[1], FINGERS[f], j + 1]
					if a >= 0 and by.has(theirs):
						pairs[a] = by[theirs]
		var spec: Array = MIX[file]
		var out := Animation.new()
		out.length = best.length
		out.loop_mode = Animation.LOOP_LINEAR if spec[1] else Animation.LOOP_NONE
		var tracks := {}
		for u in pairs:
			if u < 0:
				continue
			var ti := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(ti, NodePath("Skeleton3D:" + ue.get_bone_name(u)))
			tracks[u] = ti
		var tp := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(tp, NodePath("Skeleton3D:pelvis"))
		var pel_parent := ue.get_bone_parent(pel)
		var n := int(ceil(best.length * FPS)) + 1
		var p0 := Vector3.INF
		for fr in n:
			var time := minf(best.length, fr / FPS)
			var g := {}
			for i in ms.get_bone_count():
				var q: Quaternion = best.rotation_track_interpolate(rot[i], time) if rot.has(i) else ms.get_bone_rest(i).basis.get_rotation_quaternion()
				var par := ms.get_bone_parent(i)
				g[i] = (g[par] if par >= 0 else up) * Basis(q)
			var mine := {}
			for u in ue.get_bone_count():
				var par := ue.get_bone_parent(u)
				var pb: Basis = mine[par] if par >= 0 else Basis.IDENTITY
				if pairs.has(u):
					var th: int = pairs[u]
					mine[u] = (g[th] as Basis) * (grest[th] as Basis).inverse() * (urest[u] as Transform3D).basis.orthonormalized()
					out.rotation_track_insert_key(tracks[u], time, (pb.inverse() * mine[u]).orthonormalized().get_rotation_quaternion())
				else:
					mine[u] = pb * ue.get_bone_rest(u).basis.orthonormalized()
			if hips_pos >= 0:
				var hp: Vector3 = up * best.position_track_interpolate(hips_pos, time) * k
				if p0 == Vector3.INF:
					p0 = hp
				if spec[2]:
					hp = Vector3(0, hp.y, 0)
				else:
					hp -= Vector3(p0.x, 0, p0.z)
				hp.x += urest[pel].origin.x
				hp.z += urest[pel].origin.z
				var pg: Transform3D = urest[pel_parent] if pel_parent >= 0 else Transform3D.IDENTITY
				out.position_track_insert_key(tp, time, pg.affine_inverse() * hp)
		out.optimize(0.01, 0.01)
		lib.add_animation(spec[0], out)
		print("  ", spec[0], "  ", snappedf(out.length, 0.01), " s  ", pairs.size(), " bones  hips ", snappedf(hr.y, 0.01))
		scene.free()
	print("mixamo clips: ", lib.get_animation_list().size(), "  error ", ResourceSaver.save(lib, OUT + "mixamo.res", ResourceSaver.FLAG_COMPRESS))

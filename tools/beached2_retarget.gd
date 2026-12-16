extends SceneTree
## Beached 2: copies clips from Quaternius' Universal Animation Library (UAL1 + UAL2, CC0, owner's 3D library)
## onto the blonde's Mixamo skeleton (games/beached2/models/mix/woman.glb) and ADDS them to
## games/beached2/models/mix/mixamo.res as "U_<clip>" (owner 2026-12-16: "make the crouch a real crouch, not a
## kneel"; "make sure all of her actions are available with animations"). Run after tools/beached2_mixamo.gd -- bake
## (that one rewrites the library from the Mixamo files):
##   godot --headless --path . --script res://tools/beached2_retarget.gd [-- <3d library folder>]
## How: both skeletons are put in a T-pose reference (UAL's "A_TPose" clip, Mixamo's rest), and each frame every
## mapped bone gets the same turn away from that reference, in world space; the hips keep their height (scaled to
## her legs) and stay over one spot. Fingers are not copied (her hands keep their rest).

const OUT := "res://games/beached2/models/mix/mixamo.res"
const WOMAN := "res://games/beached2/models/mix/woman.glb"
const LIBS := ["quaternius/universalanimationlibrary/UAL1_Standard.glb",
	"quaternius/universalanimationlibrary2/Unreal-Godot/UAL2_Standard.glb"]
const CLIPS := ["Crouch_Idle_Loop", "Crouch_Fwd_Loop", "TreeChopping_Loop", "Walk_Carry_Loop", "Farm_Watering", "Consume",
	"Chest_Open", "OverhandThrow", "Idle_Rail_Loop", "Idle_Rail_Call", "Farm_Harvest", "Farm_PlantSeed", "Interact",
	"PickUp_Table", "Idle_Lantern_Loop", "Yes", "Fixing_Kneeling", "Idle_Torch_Loop", "Push_Loop", "Sword_Attack",
	"Idle_TalkingPhone_Loop", "Roll"]
const MAP := {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Spine1", "spine_03": "Spine2", "neck_01": "Neck",
	"Head": "Head", "clavicle_l": "LeftShoulder", "upperarm_l": "LeftArm", "lowerarm_l": "LeftForeArm", "hand_l": "LeftHand",
	"clavicle_r": "RightShoulder", "upperarm_r": "RightArm", "lowerarm_r": "RightForeArm", "hand_r": "RightHand",
	"thigh_l": "LeftUpLeg", "calf_l": "LeftLeg", "foot_l": "LeftFoot", "ball_l": "LeftToeBase",
	"thigh_r": "RightUpLeg", "calf_r": "RightLeg", "foot_r": "RightFoot", "ball_r": "RightToeBase"}
const FPS := 30.0
## Limb bones whose rest direction is lined up first (bone -> the child its direction points to), so a foot or an
## arm that rests at a different angle on the two skeletons still ends up where the clip puts it.
const AIM := {"clavicle_l": ["upperarm_l", "LeftArm"], "upperarm_l": ["lowerarm_l", "LeftForeArm"], "lowerarm_l": ["hand_l", "LeftHand"],
	"hand_l": ["middle_01_l", "LeftHandMiddle1"], "clavicle_r": ["upperarm_r", "RightArm"], "upperarm_r": ["lowerarm_r", "RightForeArm"],
	"lowerarm_r": ["hand_r", "RightHand"], "hand_r": ["middle_01_r", "RightHandMiddle1"],
	"thigh_l": ["calf_l", "LeftLeg"], "calf_l": ["foot_l", "LeftFoot"], "foot_l": ["ball_l", "LeftToeBase"],
	"thigh_r": ["calf_r", "RightLeg"], "calf_r": ["foot_r", "RightFoot"], "foot_r": ["ball_r", "RightToeBase"]}

static func plain(bone: String) -> String:
	var b := bone
	for pre in ["mixamorig:", "mixamorig_", "mixamorig"]:
		if b.begins_with(pre):
			b = b.substr(pre.length())
			break
	var i := b.rfind("_")
	if i > 0 and b.substr(i + 1).is_valid_int():
		b = b.substr(0, i)
	return b

func _skel(n: Node) -> Skeleton3D:
	return n.find_children("*", "Skeleton3D", true, false)[0] if not n.find_children("*", "Skeleton3D", true, false).is_empty() else null

## World rotation of every bone (skeleton node's world basis times the bone's global pose).
func _world_rots(sk: Skeleton3D) -> Array:
	var out := []
	var base: Basis = sk.global_transform.basis.orthonormalized()
	for i in sk.get_bone_count():
		out.append((base * sk.get_bone_global_pose(i).basis.orthonormalized()).get_rotation_quaternion())
	return out

## World rotation of every bone of `sk` in clip `a` at `time`, read from the tracks (bones without a track keep
## their rest). Pose of the player is not used: it does not update headless.
func _pose_rots(sk: Skeleton3D, a: Animation, time: float) -> Array:
	var by_bone := {}
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var path := str(a.track_get_path(t))
			by_bone[path.get_slice(":", path.get_slice_count(":") - 1)] = t
	var out := []
	out.resize(sk.get_bone_count())
	var base: Quaternion = sk.global_transform.basis.orthonormalized().get_rotation_quaternion()
	for i in sk.get_bone_count():
		var local: Quaternion = sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var nm := sk.get_bone_name(i)
		if by_bone.has(nm):
			local = a.rotation_track_interpolate(by_bone[nm], time)
		var p := sk.get_bone_parent(i)
		out[i] = (out[p] if p >= 0 else base) * local
	return out

## Height of `bone` above the skeleton's origin, in world space (metres of that model), at `time` of clip `a`.
func _hips_y(sk: Skeleton3D, a: Animation, time: float, bone: String) -> float:
	var chain := []
	var b := sk.find_bone(bone)
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var xf: Transform3D = sk.global_transform
	for bi in chain:
		var local: Transform3D = sk.get_bone_rest(bi)
		var nm := sk.get_bone_name(bi)
		for t in a.get_track_count():
			var path := str(a.track_get_path(t))
			if not path.ends_with(":" + nm):
				continue
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				local.origin = a.position_track_interpolate(t, time)
			elif a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				local.basis = Basis(a.rotation_track_interpolate(t, time)).scaled(local.basis.get_scale())
		xf = xf * local
	return (xf.origin - sk.global_transform.origin).y

## World position of every bone of `sk` in clip `a` at `time` (rest where a bone has no track).
func _pose_pos(sk: Skeleton3D, a: Animation, time: float) -> Array:
	var tr := {}
	for t in a.get_track_count():
		var path := str(a.track_get_path(t))
		var nm := path.get_slice(":", path.get_slice_count(":") - 1)
		if not tr.has(nm):
			tr[nm] = {}
		tr[nm][a.track_get_type(t)] = t
	var xs := []
	xs.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		var local: Transform3D = sk.get_bone_rest(i)
		var d: Dictionary = tr.get(sk.get_bone_name(i), {})
		if d.has(Animation.TYPE_POSITION_3D):
			local.origin = a.position_track_interpolate(d[Animation.TYPE_POSITION_3D], time)
		if d.has(Animation.TYPE_ROTATION_3D):
			local.basis = Basis(a.rotation_track_interpolate(d[Animation.TYPE_ROTATION_3D], time))
		var p := sk.get_bone_parent(i)
		xs[i] = (xs[p] if p >= 0 else sk.global_transform) * local
	var out := []
	for x in xs:
		out.append(x.origin)
	return out

func _initialize() -> void:
	var root := "D:/dev/3d"
	if OS.get_cmdline_user_args().size() > 0:
		root = OS.get_cmdline_user_args()[0]
	var lib: AnimationLibrary = load(OUT)
	var woman: Node3D = load(WOMAN).instantiate()
	get_root().add_child(woman)
	var ws := _skel(woman)
	var wid := {}
	for i in ws.get_bone_count():
		wid[plain(ws.get_bone_name(i))] = i
	ws.reset_bone_poses()
	var w_ref := _world_rots(ws)      # her rest is a T-pose
	var w_hips_y: float = ws.get_bone_global_rest(wid["Hips"]).origin.y
	# her hips' height in world metres, and the world's up seen from the hips' parent space (per world metre)
	var hp_parent := ws.get_bone_parent(wid["Hips"])
	var parent_xf: Transform3D = ws.global_transform * (ws.get_bone_global_rest(hp_parent) if hp_parent >= 0 else Transform3D())
	var w_hips_w: float = (parent_xf * ws.get_bone_rest(wid["Hips"]).origin - ws.global_transform.origin).y
	var up_local: Vector3 = parent_xf.basis.inverse() * Vector3.UP
	print("RT her hips ", snappedf(w_hips_w, 0.01), " m, up in hips space ", up_local)
	var made := 0
	for f in LIBS:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(root.path_join(f), st) != OK:
			print("RT skip ", f)
			continue
		var sc: Node3D = doc.generate_scene(st)
		get_root().add_child(sc)
		var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
		var us := _skel(sc)
		var uid := {}
		for i in us.get_bone_count():
			uid[us.get_bone_name(i)] = i
		# UAL's T-pose reference
		var tpose: Animation = ap.get_animation("A_TPose")
		var u_ref := _pose_rots(us, tpose, 0.0)
		var u_hips_y: float = _hips_y(us, tpose, 0.0, "pelvis")
		# per-bone correction: turn her reference bone so it points where UAL's reference bone points
		var u_pos := _pose_pos(us, tpose, 0.0)
		var w_ref_fix := w_ref.duplicate()
		for ub in AIM:
			var wb: int = wid.get(MAP[ub], -1)
			var wc: int = wid.get(AIM[ub][1], -1)
			if wb < 0 or wc < 0 or not uid.has(ub) or not uid.has(AIM[ub][0]):
				continue
			var ud: Vector3 = (u_pos[uid[AIM[ub][0]]] - u_pos[uid[ub]]).normalized()
			var wd: Vector3 = (ws.global_transform * ws.get_bone_global_rest(wc).origin - ws.global_transform * ws.get_bone_global_rest(wb).origin).normalized()
			if ud.length() < 0.5 or wd.length() < 0.5:
				continue
			var c := Quaternion(wd, ud)
			w_ref_fix[wb] = c * w_ref[wb]
			if wd.angle_to(ud) > 0.2:
				print("RT aim ", ub, " ", snappedf(rad_to_deg(wd.angle_to(ud)), 1), " deg")
		print("RT UAL hips ", snappedf(u_hips_y, 0.01), " m")
		var k := w_hips_y / maxf(u_hips_y, 0.0001)
		for clip in CLIPS:
			if not ap.has_animation(clip) or lib.has_animation("U_" + clip):
				continue
			var src: Animation = ap.get_animation(clip)
			var out := Animation.new()
			out.length = src.length
			var tracks := {}
			for ub in MAP:
				var wb: int = wid.get(MAP[ub], -1)
				if wb < 0 or not uid.has(ub):
					continue
				var t := out.add_track(Animation.TYPE_ROTATION_3D)
				out.track_set_path(t, "Skeleton3D:" + ws.get_bone_name(wb))
				tracks[ub] = t
			var hips_t := out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(hips_t, "Skeleton3D:" + ws.get_bone_name(wid["Hips"]))
			var n := int(ceil(src.length * FPS))
			for fi in n + 1:
				var time := minf(fi / FPS, src.length)
				var u_now := _pose_rots(us, src, time)
				# her bones in hierarchy order: world rotation wanted = (turn from reference) * her reference
				var w_world := {}
				ws.reset_bone_poses()
				for wb in ws.get_bone_count():
					var name := plain(ws.get_bone_name(wb))
					var ub := ""
					for key in MAP:
						if MAP[key] == name:
							ub = key
					var parent := ws.get_bone_parent(wb)
					var parent_world: Quaternion = w_world.get(parent, (ws.global_transform.basis.orthonormalized()).get_rotation_quaternion()) if parent >= 0 else ws.global_transform.basis.orthonormalized().get_rotation_quaternion()
					var want: Quaternion
					if ub != "" and uid.has(ub):
						var turn: Quaternion = u_now[uid[ub]] * u_ref[uid[ub]].inverse()
						want = turn * w_ref_fix[wb]
					else:
						want = parent_world * ws.get_bone_rest(wb).basis.get_rotation_quaternion()
					w_world[wb] = want
					var local: Quaternion = (parent_world.inverse() * want).normalized()
					if ub != "" and tracks.has(ub):
						out.rotation_track_insert_key(tracks[ub], time, local)
				var hy := _hips_y(us, src, time, "pelvis")
				# her hips go down (or up) by the same share of their height, along the world's up
				var rest_o: Vector3 = ws.get_bone_rest(wid["Hips"]).origin
				var drop_w := w_hips_w * (hy / maxf(u_hips_y, 0.0001) - 1.0)
				out.position_track_insert_key(hips_t, time, rest_o + up_local * drop_w)
			if clip.ends_with("_Loop") or clip in ["Farm_Watering", "Farm_Harvest", "Farm_PlantSeed", "Interact", "PickUp_Table", "Fixing_Kneeling"]:
				out.loop_mode = Animation.LOOP_LINEAR
			out.optimize(0.01, 0.01, 3)
			lib.add_animation("U_" + clip, out)
			made += 1
			print("RT ", clip, "  ", snappedf(src.length, 0.01), " s")
		sc.queue_free()
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("RT saved ", made, " clips, err ", err)
	woman.queue_free()
	quit()

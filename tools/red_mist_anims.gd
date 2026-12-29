extends SceneTree

## Red Mist: the movements of its people, on the bones of Quaternius' base characters (CC0).
##   godot --headless --path . --script res://tools/red_mist_anims.gd [-- <library folder>]
## Writes games/red_mist/people/anims.res from Universal Animation Library 1 + 2. Every track is
## "Skeleton3D:<bone>"; only the pelvis keeps its position, so one clip fits everybody.

const OUT := "res://games/red_mist/people/anims.res"
const LIBS := ["quaternius/universalanimationlibrary/UAL1_Standard.glb", "quaternius/universalanimationlibrary2/Unreal-Godot/UAL2_Standard.glb"]
const KEEP := ["Idle_Loop", "Walk_Loop", "Walk_Formal_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Idle_Talking_Loop",
	"Hit_Chest", "Hit_Head", "Hit_Knockback", "Death01", "Pistol_Aim_Neutral", "Idle_FoldArms_Loop", "Idle_Rail_Loop", "Idle_TalkingPhone_Loop", "Fixing_Kneeling", "Driving_Loop", "Walk_Carry_Loop"]
const LOOPED := ["Fixing_Kneeling"]

func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var s := _find(c, cls)
		if s:
			return s
	return null

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var root := args[0] if args.size() > 0 else "D:/dev/3d"
	var lib := AnimationLibrary.new()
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
		scene.free()
	for k in KEEP:
		if not lib.has_animation(k):
			print("MISSING ", k)
	print("clips: ", lib.get_animation_list().size(), "  error ", ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS))
	quit()

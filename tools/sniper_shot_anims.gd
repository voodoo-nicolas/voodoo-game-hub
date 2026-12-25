extends SceneTree

## Sniper Shot: builds games/sniper_shot/models/anims.res (one AnimationLibrary) from Quaternius' Universal
## Animation Library 1 + 2 in the owner's 3D library (CC0). Only the clips the snipers use are kept;
## every track is re-pathed to "Skeleton3D:<bone>", and only the pelvis keeps its position track, so the
## same clips fit the male and the female body (their own bone lengths stay).
##   godot --headless --path . --script res://tools/sniper_shot_anims.gd [-- <library folder>]

const LIBS := ["quaternius/universalanimationlibrary/UAL1_Standard.glb",
	"quaternius/universalanimationlibrary2/Unreal-Godot/UAL2_Standard.glb"]
const KEEP := ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Swim_Fwd_Loop",
	"Hit_Chest", "Hit_Head", "Death01", "Idle_FoldArms_Loop", "Idle_No_Loop", "PickUp_Table"]
## Clips that repeat although their name has no "_Loop".
const LOOPED := []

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
			a.loop_mode = Animation.LOOP_LINEAR if (str(an).ends_with("_Loop") or str(an) in LOOPED) else Animation.LOOP_NONE
			lib.add_animation(an, a)
			print("  ", an, "  ", snappedf(a.length, 0.01), " s  ", a.get_track_count(), " tracks")
		scene.free()
	DirAccess.make_dir_recursive_absolute("res://games/sniper_shot/models")
	var e := ResourceSaver.save(lib, "res://games/sniper_shot/models/anims.res", ResourceSaver.FLAG_COMPRESS)
	print("saved ", lib.get_animation_list().size(), " clips, error ", e)
	quit()

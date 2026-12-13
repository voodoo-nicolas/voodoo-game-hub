extends SceneTree

## Beached 2: builds games/beached2/anims/ual.res (one AnimationLibrary) from Quaternius' Universal
## Animation Library 1 + 2 in the owner's 3D library (CC0). Only the clips the castaway uses are kept;
## every track is re-pathed to "Skeleton3D:<bone>", and only the pelvis keeps its position track, so the
## same clips fit the male and the female body (their own bone lengths stay).
##   godot --headless --path . --script res://tools/beached2_anims.gd [-- <library folder>]

const LIBS := ["quaternius/universalanimationlibrary/UAL1_Standard.glb",
	"quaternius/universalanimationlibrary2/Unreal-Godot/UAL2_Standard.glb"]
const KEEP := ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sitting_Idle_Loop", "Sitting_Talking_Loop", "Crouch_Idle_Loop",
	"Dance_Loop", "Death01", "Fixing_Kneeling", "Interact", "PickUp_Table", "Push_Loop", "Swim_Fwd_Loop", "Swim_Idle_Loop",
	"Idle_Talking_Loop", "Idle_Torch_Loop", "Hit_Head", "Sword_Attack", "Spell_Simple_Idle_Loop",
	"Consume", "Farm_Harvest", "Farm_PlantSeed", "Farm_Watering", "Idle_FoldArms_Loop", "Idle_No_Loop", "Idle_Rail_Call",
	"Idle_Rail_Loop", "Idle_Lantern_Loop", "LayToIdle", "OverhandThrow", "TreeChopping_Loop", "Walk_Carry_Loop", "Yes",
	"Chest_Open"]
## Clips that repeat although their name has no "_Loop".
const LOOPED := ["Fixing_Kneeling", "Farm_Harvest", "Farm_PlantSeed", "Farm_Watering", "Interact", "PickUp_Table"]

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
	DirAccess.make_dir_recursive_absolute("res://games/beached2/anims")
	var e := ResourceSaver.save(lib, "res://games/beached2/anims/ual.res", ResourceSaver.FLAG_COMPRESS)
	print("saved ", lib.get_animation_list().size(), " clips, error ", e)
	quit()

extends SceneTree
## Bakes the few animations Hesperia's 3D people use out of the Quaternius Universal Animation Library 1 + 2
## (CC0; about 16 MiB together) into one small file: games/hesperia/models/chars/anims.res.
## The libraries were made on a mannequin with other bone lengths than the outfit bodies, so only the
## rotations are kept (plus the hip height, scaled to the outfit body); finger tracks are left out (too small
## to see in this game).
## Not used since 2026-12-14: the game shows cartoon people (tools/hesperia_toons.gd) and the old people
## and anims.res were taken out of the repo; this needs tools/hesperia_models.py with PEOPLE = True first.
## Run (after tools/hesperia_models.py):
##   godot --headless --path . --script res://tools/hesperia_anims.gd -- "<UAL1_Standard.glb>" "<UAL2_Standard.glb>"

const OUT := "res://games/hesperia/models/chars/anims.res"
const BODY := "res://games/hesperia/models/chars/Male_Peasant.gltf"
## name in the game -> [library (1 / 2), name in the library]
const WANT := {
	"idle": [1, "Idle_Loop"], "walk": [1, "Walk_Loop"], "jog": [1, "Jog_Fwd_Loop"], "talk": [1, "Idle_Talking_Loop"],
	"hit": [1, "Hit_Chest"], "death": [1, "Death01"], "spell": [1, "Spell_Simple_Shoot"], "sit": [1, "Sitting_Idle_Loop"],
	"sword_idle": [1, "Sword_Idle"], "attack": [2, "Sword_Regular_A"], "attack2": [2, "Sword_Regular_B"],
	"shield": [2, "Idle_Shield_Loop"], "arms": [2, "Idle_FoldArms_Loop"], "consume": [2, "Consume"],
}
const FINGERS := ["index_", "middle_", "pinky_", "ring_", "thumb_"]

func _load(p: String) -> Node:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	if d.append_from_file(p, s) != OK:
		push_error("cannot read " + p)
		return null
	return d.generate_scene(s)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: -- <UAL1_Standard.glb> <UAL2_Standard.glb>")
		quit(1)
		return
	var libs := {1: _load(args[0]), 2: _load(args[1])}
	var body := _load(ProjectSettings.globalize_path(BODY))
	if libs[1] == null or libs[2] == null or body == null:
		quit(1)
		return
	var dst: Skeleton3D = body.find_child("Skeleton3D", true, false)
	var out := AnimationLibrary.new()
	for key in WANT:
		var src_root: Node = libs[int(WANT[key][0])]
		var ap: AnimationPlayer = src_root.find_child("AnimationPlayer", true, false)
		var src: Skeleton3D = src_root.find_child("Skeleton3D", true, false)
		var name: String = WANT[key][1]
		if not ap.has_animation(name):
			push_error("no animation " + name)
			continue
		var a: Animation = ap.get_animation(name).duplicate(true)
		for i in range(a.get_track_count() - 1, -1, -1):
			var bone := String(a.track_get_path(i).get_concatenated_subnames())
			var kind := a.track_get_type(i)
			var finger := false
			for f in FINGERS:
				finger = finger or bone.begins_with(f)
			if finger or kind == Animation.TYPE_SCALE_3D or (kind == Animation.TYPE_POSITION_3D and bone != "pelvis"):
				a.remove_track(i)
			elif kind == Animation.TYPE_POSITION_3D:
				var k: float = dst.get_bone_rest(dst.find_bone("pelvis")).origin.length() / src.get_bone_rest(src.find_bone("pelvis")).origin.length()
				for j in a.track_get_key_count(i):
					a.track_set_key_value(i, j, (a.track_get_key_value(i, j) as Vector3) * k)
		a.loop_mode = Animation.LOOP_LINEAR if name.ends_with("_Loop") or key == "sword_idle" else Animation.LOOP_NONE
		out.add_animation(key, a)
		print("%s <- %s  %.2f s, %d tracks" % [key, name, a.length, a.get_track_count()])
	var err := ResourceSaver.save(out, OUT, ResourceSaver.FLAG_COMPRESS)
	print("saved ", OUT, " err=", err)
	quit()

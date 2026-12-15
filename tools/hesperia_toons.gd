extends SceneTree
## Bakes Hesperia's cartoon people (owner 2026-12-14: "change the characters to the cartoonish ones", KayKit
## Adventurers + Quaternius Ultimate Animated Character look) out of the owner's model library (D:/dev/3d, all CC0)
## into games/hesperia/models/toons/:
## - the hero: KayKit Adventurers 2.0 Ranger (male) and Rogue (female), each one .scn with its small palette
##   picture inside, plus a KayKit sword and round shield; their animations (KayKit Adventurers + KayKit
##   Character Animations 1.1, same Rig_Medium skeleton) baked into kay_anims.res;
## - villagers and gods: Quaternius Ultimate Animated Character, one .scn each without the animations every
##   file carries (hats taken off where HATLESS says), and one shared folk_anims.res (all share one skeleton).
## Run:  godot --headless --path . --script res://tools/hesperia_toons.gd -- [D:/dev/3d] [<out folder>]
## It reads no project file, so it can also run from any empty project (pass the out folder as an absolute path,
## <checkout>/games/hesperia/models/toons). .scn / .res need no import.

var OUT := "res://games/hesperia/models/toons/"
const KAY := "kaykit/adventurers/KayKit_Adventurers_2.0_FREE/"
const KAY_ANIM := "kaykit/character-animations/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/"
const UAC := "quaternius/ultimateanimatedcharacter/glTF/"
const HERO := ["Ranger", "Rogue"]
const GEAR := ["sword_1handed", "shield_round"]
## Quaternius people the game uses; HATLESS lose their hat (Greek villagers wear none).
const FOLK := ["Casual_Male", "Casual_Female", "Casual2_Male", "Casual2_Female", "Casual3_Male", "Casual3_Female",
	"Kimono_Male", "Kimono_Female", "Wizard", "Witch", "Elf", "Chef_Female", "Viking_Male", "Knight_Male", "OldClassy_Male",
	"OldClassy_Female"]
const HATLESS := ["Wizard", "Witch", "OldClassy_Male", "OldClassy_Female"]
## name in the game -> [file, name in the file, loops?]
const KAY_WANT := {
	"idle": ["General", "Idle_A", true], "arms": ["General", "Idle_B", true], "hit": ["General", "Hit_A", false],
	"death": ["General", "Death_A", false], "spell": ["General", "Throw", false], "consume": ["General", "Use_Item", false],
	"walk": ["MovementBasic", "Walking_A", true], "jog": ["MovementBasic", "Running_A", true],
	"attack": ["CombatMelee", "Melee_1H_Attack_Chop", false], "attack2": ["CombatMelee", "Melee_1H_Attack_Slice_Horizontal", false],
	"shield": ["CombatMelee", "Melee_Blocking", true], "sword_idle": ["CombatMelee", "Melee_Unarmed_Idle", true],
	"talk": ["Simulation", "Waving", false], "sit": ["Simulation", "Sit_Floor_Idle", true], "cheer": ["Simulation", "Cheering", true],
}
const FOLK_WANT := {
	"idle": ["Idle", true], "arms": ["Idle", true], "talk": ["Idle", true], "walk": ["Walk", true], "jog": ["Run", true],
	"hit": ["RecieveHit", false], "death": ["Death", false], "attack": ["SwordSlash", false], "attack2": ["Punch", false],
	"spell": ["Shoot_OneHanded", false], "consume": ["PickUp", false], "cheer": ["Victory", false], "sit": ["SitDown", false],
}

var lib := "D:/dev/3d/"

func _load(p: String) -> Node:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	if d.append_from_file(lib + p, s) != OK:
		push_error("cannot read " + lib + p)
		return null
	return d.generate_scene(s)

func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)

func _save(n: Node, name: String) -> void:
	_own(n, n)
	var ps := PackedScene.new()
	ps.pack(n)
	var err := ResourceSaver.save(ps, OUT + name + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("%s.scn err=%d" % [name, err])

func _strip_anims(n: Node) -> void:
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		ap.get_parent().remove_child(ap)
		ap.free()

## The mesh without its surfaces whose material is called `drop`.
func _without(mesh: ArrayMesh, drop: String) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var mat := mesh.surface_get_material(si)
		if mat != null and mat.resource_name == drop:
			continue
		var arr: Array = mesh.surface_get_arrays(si)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(si), arr, [], {}, mesh.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		out.surface_set_name(out.get_surface_count() - 1, mesh.surface_get_name(si))
	return out

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		lib = args[0].trim_suffix("/") + "/"
	if args.size() > 1:
		OUT = args[1].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT) if OUT.begins_with("res://") else OUT)
	for name in HERO:
		var n := _load(KAY + "Characters/gltf/" + name + ".glb")
		if n == null:
			quit(1)
			return
		_strip_anims(n)
		_save(n, name)
	for name in GEAR:
		var n := _load(KAY + "Assets/gltf/" + name + ".gltf")
		if n == null:
			quit(1)
			return
		_save(n, name)
	var out := AnimationLibrary.new()
	var files := {}
	for key in KAY_WANT:
		var f: String = KAY_WANT[key][0]
		if not files.has(f):
			var path := KAY_ANIM + "Rig_Medium_" + f + ".glb"
			files[f] = _load(path)
		var ap: AnimationPlayer = files[f].find_child("AnimationPlayer", true, false)
		_put(out, key, ap, KAY_WANT[key][1], KAY_WANT[key][2])
	print("kay_anims err=", ResourceSaver.save(out, OUT + "kay_anims.res", ResourceSaver.FLAG_COMPRESS))
	out = AnimationLibrary.new()
	var base := _load(UAC + "Casual_Male.gltf")
	var bap: AnimationPlayer = base.find_child("AnimationPlayer", true, false)
	for key in FOLK_WANT:
		_put(out, key, bap, FOLK_WANT[key][0], FOLK_WANT[key][1])
	print("folk_anims err=", ResourceSaver.save(out, OUT + "folk_anims.res", ResourceSaver.FLAG_COMPRESS))
	for name in FOLK:
		var n := _load(UAC + name + ".gltf")
		if n == null:
			quit(1)
			return
		_strip_anims(n)
		if name in HATLESS:
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				mi.mesh = _without(mi.mesh, "Hat")
		_save(n, name)
	quit()

func _put(out: AnimationLibrary, key: String, ap: AnimationPlayer, name: String, loops: bool) -> void:
	var real := ""
	for a in ap.get_animation_list():                 # the glTF names may carry an armature prefix
		if String(a) == name or String(a).ends_with("|" + name):
			real = a
	if real == "":
		push_error("no animation " + name)
		return
	var a: Animation = ap.get_animation(real).duplicate(true)
	for i in range(a.get_track_count() - 1, -1, -1):  # scale tracks do nothing on these rigs
		if a.track_get_type(i) == Animation.TYPE_SCALE_3D:
			a.remove_track(i)
	a.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	out.add_animation(key, a)
	print("%s <- %s  %.2f s, %d tracks" % [key, name, a.length, a.get_track_count()])

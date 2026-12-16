extends SceneTree
## Bakes Stonewater's people (2026-12-16, owner: "make sure to add in dangers for the wolf, like bears and humans";
## "check that there are human made locations, a cabin, a farm"): Quaternius Ultimate Animated Character (CC0, the
## owner's library D:/dev/3d), the same look as Hesperia's villagers. One .scn per person without the animations
## every file carries, and one shared people_anims.res (they all share one skeleton).
## - Cowboy_Male / Cowboy_Female: the hunters (hat and coat), Worker_Male / Worker_Female: the farmers,
##   Casual2_Male: the woodsman at the cabin.
## Run:  godot --headless --path <any empty project> --script <checkout>/tools/wolf_pack_people.gd -- D:/dev/3d <checkout>/games/wolf_pack/models/people
## .scn / .res need no import. It also prints the skeleton's bone names (the rifle hangs on the right hand).

var OUT := "res://games/wolf_pack/models/people/"
const UAC := "quaternius/ultimateanimatedcharacter/glTF/"
const FOLK := ["Cowboy_Male", "Cowboy_Female", "Worker_Male", "Worker_Female", "Casual2_Male"]
## name in the game -> [name in the file, loops?]
const WANT := {
	"idle": ["Idle", true], "walk": ["Walk", true], "run": ["Run", true], "aim": ["Shoot_OneHanded", false],
	"work": ["PickUp", false], "sit": ["SitDown", false], "carry": ["Walk_Carry", true], "cheer": ["Victory", false],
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

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		lib = args[0].trim_suffix("/") + "/"
	if args.size() > 1:
		OUT = args[1].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT) if OUT.begins_with("res://") else OUT)
	var out := AnimationLibrary.new()
	var base := _load(UAC + "Cowboy_Male.gltf")
	var bap: AnimationPlayer = base.find_child("AnimationPlayer", true, false)
	for key in WANT:
		_put(out, key, bap, WANT[key][0], WANT[key][1])
	print("people_anims err=", ResourceSaver.save(out, OUT + "people_anims.res", ResourceSaver.FLAG_COMPRESS))
	var sk: Skeleton3D = base.find_child("*", true, false) as Skeleton3D
	for s in base.find_children("*", "Skeleton3D", true, false):
		sk = s
	if sk != null:
		var names: Array = []
		for i in sk.get_bone_count():
			names.append(sk.get_bone_name(i))
		print("bones: ", names)
	for name in FOLK:
		var n := _load(UAC + name + ".gltf")
		if n == null:
			quit(1)
			return
		_strip_anims(n)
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

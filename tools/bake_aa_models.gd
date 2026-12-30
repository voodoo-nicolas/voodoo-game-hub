extends SceneTree

## Amazonia: the library models, her body and her hair without the materials they were made with
## -> games/ancient_assassins/models/bare/*.scn. The game paints everything itself, and reading a file that
## carries a material starts building its shader at once; two of those on top of each other froze the phone
## renderer for good on a first start (aa_world.gd `_load_models`). The material's name stays as the surface's name.
##   godot --headless --path . --script res://tools/bake_aa_models.gd      (again after changing a model)

const M := "res://games/ancient_assassins/models/"
const LIBRARY := ["PalmTree_1", "PalmTree_2", "PalmTree_3", "PalmTree_4", "canoe", "canoe_paddle", "lily_small", "lily_large", "Lilypad",
	"statue_head", "statue_obelisk", "Environment_LargeBones", "Environment_Skulls"]
const HERS := ["Superhero_Female_FullBody", "Hair_Buns", "Hair_BuzzedFemale", "Hair_Long", "Hair_SimpleParted"]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(M + "bare"))
	for name in LIBRARY:
		_bake(M + "nature/" + name + ".glb", name)
	for name in HERS:
		_bake(M + name + ".gltf", name)
	quit()

func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		c.scene_file_path = ""
		_own(c, root)

func _bake(path: String, name: String) -> void:
	var root: Node = (load(path) as PackedScene).instantiate()
	root.scene_file_path = ""
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var src: ArrayMesh = mi.mesh
		var m: ArrayMesh = src.duplicate(true)
		for s in m.get_surface_count():
			var old: Material = src.surface_get_material(s)
			if old:
				m.surface_set_name(s, old.resource_name)
				print("  ", name, " / ", mi.name, " / ", old.resource_name)
			m.surface_set_material(s, null)
		mi.mesh = m
		if mi.skin:
			mi.skin = mi.skin.duplicate(true)
	_own(root, root)
	var p := PackedScene.new()
	p.pack(root)
	var out := M + "bare/" + name + ".scn"
	var err := ResourceSaver.save(p, out, ResourceSaver.FLAG_COMPRESS)
	print("BAKED ", name, " err ", err, " needs ", ResourceLoader.get_dependencies(out), " ", FileAccess.get_file_as_bytes(out).size())
	root.free()

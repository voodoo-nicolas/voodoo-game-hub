extends SceneTree
## Bakes The Runner 2's 3D models out of the owner's model library (D:/dev/3d, every pack here is CC0) into
## games/runner2/models/ as .scn files that need no import:
## - rooms and props: Quaternius Modular SciFi MegaKit + Sci-Fi Essentials Kit (free parts). Their big shared
##   texture sheets are shrunk to SHEET px, base colour (+ the glow sheet) only, and saved ONCE under
##   models/tex/ ; materials once under models/mat/ ; every piece points at those.
## - people (Terrans): Quaternius Ultimate Animated Character, one .scn each + one shared folk_anims.res.
## - robot, aliens, drones: Animated Robot / Animated Alien (FBX), the MegaKit aliens, the Essentials enemies.
## - rovers, parked ships, pickups: Space Kit vehicles / items; flying ships: Ultimate Spaceships + Spaceships.
## Every root carries meta "aabb" (the model's box), so the game can fit a piece to a grid cell.
## Run:  godot --headless --path . --script res://tools/runner2_bake.gd -- [D:/dev/3d] [piece names: only those]
## Prints one line per model (size, animations).

var OUT := "res://games/runner2/models/"
var lib := "D:/dev/3d/"
const SHEET := 512
const MEGA := "quaternius/modularscifimegakit/glTF/"
const ESS := "quaternius/scifiessentialskit/glTF/"
const UAC := "quaternius/ultimateanimatedcharacter/glTF/"

const PIECES := {
	MEGA + "Platforms/": ["Platform_Metal", "Platform_DarkPlates", "Platform_Simple", "Platform_Squares", "Platform_CenterPlate",
		"Platform_X", "Platform_3Plates", "Door_Frame_Square", "Door_Metal", "Door_Simple"],
	MEGA + "Walls/": ["WallAstra_Straight", "WallAstra_Straight_Window", "WallBand_Straight", "WallWindow_Straight",
		"WallAstra_Straight_Flat", "ShortWall_MetalPlates_Straight"],
	MEGA + "Columns/": ["Column_Simple", "Column_Astra", "Column_Pipes", "Column_Round"],
	MEGA + "Props/": ["Prop_Computer", "Prop_AccessPoint", "Prop_Barrel_Large", "Prop_Crate3", "Prop_Crate4", "Prop_Chest",
		"Prop_Light_Floor", "Prop_Light_Wide", "Prop_Light_Small", "Prop_Vent_Big", "Prop_ItemHolder", "Prop_Fan_Small", "Prop_Rail_4"],
	MEGA + "Aliens/": ["Alien_Cyclop", "Alien_Scolitex", "Alien_Oculichrysalis"],
	ESS: ["Enemy_EyeDrone", "Enemy_QuadShell", "Enemy_Trilobite", "Gun_Pistol", "Gun_Rifle", "Gun_Sniper", "Gun_Revolver", "Prop_Crate", "Prop_Crate_Large",
		"Prop_Crate_Tarp", "Prop_Barrel1", "Prop_Chair", "Prop_Desk_Small", "Prop_Shelves_WideShort", "Prop_Mug", "Prop_Desk_L", "Prop_Desk_Medium", "Prop_Locker", "Prop_Shelves_WideTall",
		"Prop_HealthPack", "Prop_SatelliteDish", "Prop_Chest", "Prop_Ammo"],
	"quaternius/spacevehicles/GLTF/": ["Rover_1", "Rover_2", "Rover_Round", "Spaceship_BarbaraTheBee", "Spaceship_FernandoTheFlamingo",
		"Spaceship_FinnTheFrog", "Spaceship_RaeTheRedPanda"],
	"quaternius/spaceitems/GLTF/": ["Pickup_Crate", "Pickup_Health", "Pickup_KeyCard", "Pickup_Sphere", "Pickup_Thunder",
		"Pickup_Bullets", "Pickup_Jar"],
	# the ship's cat and the alien fish in the galley tank (Ultimate Monsters, CC0)
	"quaternius/ultimatemonsters/Blob/glTF/": ["Cat", "Fish"],
}
## Two kits both have a Prop_Chest: every Essentials model is saved as Ess_<name>.
const SHIPS := {"quaternius/ultimatespaceships/glb/": ["Challenger", "Dispatcher", "Executioner", "Imperial", "Insurgent", "Omen",
	"Spitfire", "Striker", "Zenith"], "quaternius/spaceships/glb/": ["Spaceship", "Spaceship2", "Spaceship3"]}
const FBX := {"quaternius/animatedrobot/FBX/Robot.fbx": "Robot", "quaternius/animatedalien/FBX/Alien.fbx": "Alien",
	"quaternius/animatedalien/FBX/Alien_Helmet.fbx": "Alien_Helmet"}
const FOLK := ["Soldier_Male", "Soldier_Female", "BlueSoldier_Male", "BlueSoldier_Female", "Worker_Male", "Worker_Female",
	"Suit_Male", "Suit_Female", "Doctor_Male_Young", "Doctor_Female_Young", "Casual_Male", "Casual_Female", "Casual2_Male",
	"Casual2_Female", "OldClassy_Male"]
const FOLK_WANT := {"idle": ["Idle", true], "walk": ["Walk", true], "run": ["Run", true], "shoot": ["Shoot_OneHanded", true],
	"hit": ["RecieveHit", false], "death": ["Death", false], "punch": ["Punch", false], "pickup": ["PickUp", false],
	"sit": ["SitDown", false], "cheer": ["Victory", false], "roll": ["Roll", false], "carry": ["Walk_Carry", true]}

var _tex := {}      # source key -> Texture2D saved under tex/
var _mats := {}     # key -> material saved under mat/

func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p) if p.begins_with("res://") else p

func _load(p: String) -> Node:
	var fbx := p.to_lower().ends_with(".fbx")
	var s: GLTFState = FBXState.new() if fbx else GLTFState.new()
	var d: GLTFDocument = FBXDocument.new() if fbx else GLTFDocument.new()
	if d.append_from_file(lib + p, s) != OK:
		push_error("cannot read " + lib + p)
		return null
	return d.generate_scene(s)

func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)

func _box(root: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
		if (mi as MeshInstance3D).mesh == null:
			continue
		var xf := Transform3D()
		var n: Node = mi
		while n != null and n != root:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var bb: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	return box

func _save(n: Node, name: String) -> void:
	var box := _box(n)
	n.set_meta("aabb", box)
	_own(n, n)
	var ps := PackedScene.new()
	ps.pack(n)
	var err := ResourceSaver.save(ps, OUT + name + ".scn", ResourceSaver.FLAG_COMPRESS)
	var anims := []
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		anims.append_array(Array((ap as AnimationPlayer).get_animation_list()))
	print("%s.scn err=%d size=%s at=%s anims=%s" % [name, err, box.size.snapped(Vector3.ONE * 0.01), box.position.snapped(Vector3.ONE * 0.01), anims])

## A shrunk, shared copy of a picture (lossy WebP inside, mipmaps), saved once.
func _texture(key: String, img: Image) -> Texture2D:
	if _tex.has(key):
		return _tex[key]
	if img == null or img.is_empty():
		_tex[key] = null
		return null
	if img.is_compressed():
		img.decompress()
	var big := maxi(img.get_width(), img.get_height())
	if big > SHEET:
		var k := float(SHEET) / float(big)
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var t := PortableCompressedTexture2D.new()
	t.keep_compressed_buffer = true          # else the saved file is empty
	t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.82)
	var path := OUT + "tex/" + key.validate_filename().replace(" ", "_") + ".res"
	ResourceSaver.save(t, path, ResourceSaver.FLAG_COMPRESS)
	t.take_over_path(path)
	_tex[key] = t
	return t

## material name -> {"base": uri, "emit": uri, "alpha": mode} from the .gltf text (pictures beside the model).
func _gltf_info(p: String) -> Dictionary:
	var out := {}
	if not p.ends_with(".gltf"):
		return out
	var g = JSON.parse_string(FileAccess.get_file_as_string(lib + p))
	if not (g is Dictionary):
		return out
	var imgs: Array = g.get("images", [])
	var texs: Array = g.get("textures", [])
	for m in g.get("materials", []):
		var d := {"base": "", "emit": "", "alpha": str(m.get("alphaMode", "OPAQUE"))}
		var pbr: Dictionary = m.get("pbrMetallicRoughness", {})
		for pair in [["base", pbr.get("baseColorTexture")], ["emit", m.get("emissiveTexture")]]:
			if pair[1] is Dictionary:
				var im: Dictionary = imgs[int(texs[int(pair[1].index)].get("source", 0))]
				d[pair[0]] = str(im.get("uri", ""))
		out[str(m.get("name", ""))] = d
	return out

func _file_image(dir: String, uri: String) -> Image:
	# beside the model, or in the kit's Textures folder (the MegaKit keeps its sheets there)
	for d in [dir, dir + "../Textures/", dir + "../../Textures/", dir + "Textures/"]:
		var path: String = lib + str(d) + uri.uri_decode()
		if FileAccess.file_exists(path):
			return Image.load_from_file(path)
	push_error("no picture " + uri + " for " + dir)
	return null

## Swaps every surface's material for a small shared one.
func _slim(root: Node, src: String, pack: String) -> void:
	var info := _gltf_info(src)
	var dir := src.get_base_dir() + "/"
	for mi in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for si in mesh.get_surface_count():
			var bm := mesh.surface_get_material(si) as BaseMaterial3D
			if bm == null:
				continue
			var mname := bm.resource_name
			var d: Dictionary = info.get(mname, {})
			var base_uri := str(d.get("base", ""))
			var key := pack + "_" + mname + ("_" + base_uri.get_basename() if base_uri != "" else "")
			if not _mats.has(key):
				var m := StandardMaterial3D.new()
				m.resource_name = mname
				m.albedo_color = bm.albedo_color
				m.vertex_color_use_as_albedo = bm.vertex_color_use_as_albedo
				m.roughness = 0.72
				m.metallic = 0.25 if pack != "folk" else 0.0
				m.metallic_specular = 0.4
				var img: Image = null
				var tkey := ""
				if base_uri != "":
					img = _file_image(dir, base_uri) if not _tex.has(base_uri) else null
					tkey = base_uri.get_basename()
				elif bm.albedo_texture != null:
					img = bm.albedo_texture.get_image()
					tkey = pack + "_" + src.get_file().get_basename() + "_" + mname
					print("  embedded picture ", tkey, " ", bm.albedo_texture.get_class(), " ", img.get_size() if img != null else "null")
				if tkey != "":
					m.albedo_texture = _texture(tkey, img)
				var emit_uri := str(d.get("emit", ""))
				if emit_uri != "":
					m.emission_enabled = true
					m.emission = Color.WHITE
					m.emission_energy_multiplier = 2.2
					m.emission_texture = _texture(emit_uri.get_basename(), _file_image(dir, emit_uri) if not _tex.has(emit_uri.get_basename()) else null)
				elif bm.emission_enabled and pack != "fbx":   # the FBX reader turns every colour into a glow
					m.emission_enabled = true
					m.emission = bm.emission
					m.emission_energy_multiplier = maxf(1.5, bm.emission_energy_multiplier)
				var alpha := str(d.get("alpha", "OPAQUE"))
				if alpha != "OPAQUE" or bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m.alpha_scissor_threshold = 0.4
				var path := OUT + "mat/" + key.validate_filename().replace(" ", "_") + ".res"
				ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)
				m.take_over_path(path)
				_mats[key] = m
			mesh.surface_set_material(si, _mats[key])

func _strip_anims(n: Node) -> void:
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		ap.get_parent().remove_child(ap)
		ap.free()

func _put(out: AnimationLibrary, key: String, ap: AnimationPlayer, name: String, loops: bool) -> void:
	var real := ""
	for a in ap.get_animation_list():
		if String(a) == name or String(a).ends_with("|" + name):
			real = a
	if real == "":
		push_error("no animation " + name)
		return
	var a: Animation = ap.get_animation(real).duplicate(true)
	for i in range(a.get_track_count() - 1, -1, -1):
		if a.track_get_type(i) == Animation.TYPE_SCALE_3D:
			a.remove_track(i)
	a.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	out.add_animation(key, a)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		lib = args[0].trim_suffix("/") + "/"
	for sub in ["", "tex", "mat"]:
		DirAccess.make_dir_recursive_absolute(_abs(OUT + sub))
	# names after the library path = bake only those pieces (the rest stays as it is)
	var only: Array = Array(args).slice(1)
	for dir in PIECES:
		var pack := "ess" if dir == ESS else ("mega" if dir.begins_with(MEGA) else ("pet" if dir.contains("ultimatemonsters") else "kit"))   # "pet": its Atlas is not the Space Kit's
		for name in PIECES[dir]:
			if not only.is_empty() and not only.has(name):
				continue
			var n := _load(dir + name + ".gltf")
			if n == null:
				continue
			_slim(n, dir + name + ".gltf", pack)
			_save(n, ("Ess_" + name) if dir == ESS else name)
			n.free()
	if not only.is_empty():
		quit()
		return
	for dir in SHIPS:
		for name in SHIPS[dir]:
			var n := _load(dir + name + ".glb")
			if n == null:
				continue
			_slim(n, dir + name + ".glb", "ship")
			_save(n, "Ship_" + name)
			n.free()
	for path in FBX:
		var n := _load(path)
		if n == null:
			continue
		_slim(n, path, "fbx")
		_save(n, FBX[path])
		n.free()
	var out := AnimationLibrary.new()
	var base := _load(UAC + "Soldier_Male.gltf")
	var bap: AnimationPlayer = base.find_child("AnimationPlayer", true, false)
	for key in FOLK_WANT:
		_put(out, key, bap, FOLK_WANT[key][0], FOLK_WANT[key][1])
	print("folk_anims err=", ResourceSaver.save(out, OUT + "folk_anims.res", ResourceSaver.FLAG_COMPRESS))
	for name in FOLK:
		var n := _load(UAC + name + ".gltf")
		if n == null:
			continue
		_strip_anims(n)
		_save(n, name)
		n.free()
	quit()

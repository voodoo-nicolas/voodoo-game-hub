extends SceneTree
## Bakes Chess 3D's fighters out of the owner's model library (D:/dev/3d, all CC0) into games/chess_3d/sets/basic/:
## - pawn, knight (rider), bishop, queen, king: KayKit Adventurers 2.0 (Knight, Mage, Rogue, Ranger) with weapon,
##   shield and crown, each merged into ONE skinned mesh without pictures: the palette is read into the corner
##   colours, and the colour's alpha says what a team recolours (KEEP / CLOTH / METAL), see chess_3d_figure.gd;
## - rook: a walking stone tower built here, block by block, on the same skeleton;
## - horse: Quaternius Ultimate Animated Animals;
## - people.res / horse.res: the clips. meta "hit" = clip -> second at which the blow lands (fastest hand).
## Run (from any empty project, or here):
##   godot --headless --path . --script res://tools/chess_3d_bake.gd -- D:/dev/3d <checkout>/games/chess_3d/sets/basic
## The other sets are RECIPES below (`SETS`), one per set: a third argument names it and only its figures are made:
##   ... --script res://tools/chess_3d_bake.gd -- D:/dev/3d <checkout>/games/chess_3d/sets/pirates pirates
## A new set = a new recipe here + its set.json (docs/chess_3d/ADD_A_SET.md). No game code.

const KAY := "kaykit/adventurers/KayKit_Adventurers_2.0_FREE/"
const KAY_ANIM := "kaykit/character-animations/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/Rig_Medium_"
const HORSE := "quaternius/ultimateanimatedanimals/glb/Horse.glb"

const KEEP := 0.0
const CLOTH := 0.5
const METAL := 1.0

## figure -> file, meshes left out, gear [file, bone], crown
const PEOPLE := {
	"pawn": ["Knight", ["Knight_Cape", "Knight_HelmetVisor"], [["sword_1handed", "handslot.r"], ["shield_square", "handslot.l"]], 0.0],
	"rider": ["Knight", [], [["sword_1handed", "handslot.r"], ["shield_badge", "handslot.l"]], 0.0],
	"bishop": ["Mage", [], [["staff", "handslot.r"]], 0.0],
	"queen": ["Rogue", [], [["sword_1handed", "handslot.r"]], 0.40],
	"king": ["Ranger", ["Ranger_Quiver"], [["sword_2handed_color", "handslot.r"]], 0.44],
}
## clip -> [file, name, loops]
const CLIPS := {
	"idle": ["General", "Idle_A", true], "idle2": ["General", "Idle_B", true], "guard": ["CombatMelee", "Melee_Blocking", true],
	"walk": ["MovementBasic", "Walking_A", true], "run": ["MovementBasic", "Running_A", true],
	"jump": ["MovementBasic", "Jump_Full_Short", false],
	"chop": ["CombatMelee", "Melee_1H_Attack_Chop", false], "leap": ["CombatMelee", "Melee_1H_Attack_Jump_Chop", false],
	"slash": ["CombatMelee", "Melee_1H_Attack_Slice_Diagonal", false], "slice": ["CombatMelee", "Melee_1H_Attack_Slice_Horizontal", false],
	"stab": ["CombatMelee", "Melee_1H_Attack_Stab", false],
	"chop2": ["CombatMelee", "Melee_2H_Attack_Chop", false], "slice2": ["CombatMelee", "Melee_2H_Attack_Slice", false],
	"spin2": ["CombatMelee", "Melee_2H_Attack_Spin", false], "idle_2h": ["CombatMelee", "Melee_2H_Idle", true],
	"punch": ["CombatMelee", "Melee_Unarmed_Attack_Punch_A", false], "block": ["CombatMelee", "Melee_Block_Hit", false],
	"cast": ["CombatRanged", "Ranged_Magic_Raise", false], "shoot": ["CombatRanged", "Ranged_Magic_Shoot", false],
	"summon": ["CombatRanged", "Ranged_Magic_Summon", false],
	"hit": ["General", "Hit_A", false], "hit2": ["General", "Hit_B", false],
	"death": ["General", "Death_A", false], "death2": ["General", "Death_B", false],
	"cheer": ["Simulation", "Cheering", true], "sit": ["Simulation", "Sit_Chair_Idle", true],
	"rise": ["General", "Spawn_Ground", false],
}
## rider clip -> what the upper body does while the legs sit
const RIDE := {"ride": "guard", "ride_slash": "slash", "ride_chop": "chop", "ride_hit": "hit", "ride_cheer": "cheer"}
const LEGS := ["root", "hips", "upperleg.l", "lowerleg.l", "foot.l", "toes.l", "upperleg.r", "lowerleg.r", "foot.r", "toes.r"]
const HORSE_CLIPS := {"idle": ["Idle", true], "idle2": ["Idle_2", true], "walk": ["Walk", true], "run": ["Gallop", true],
	"jump": ["Gallop_Jump", false], "butt": ["Attack_Headbutt", false], "kick": ["Attack_Kick", false],
	"hit": ["Idle_HitReact_Left", false], "death": ["Death", false]}

const QUAT := "quaternius/piratekit/glb/"
## set -> {"kay": figures on the adventurers' skeleton (the basic set's clips fit them, so the set needs none of its own):
##              file name -> [model, meshes left out, gear [file, bone], crown radius, extras]
##         "quat": figures of the Quaternius Pirate Kit, with their own skeleton: file name -> [model, size of a crown or 0, extras]
##         "quat_clips": our clip name -> [theirs, loops]; saved as <set>_anims.res with the blow times}
## extras: "kasa" (a wide straw hat), "gown", "hood" (a cowl in the army's colour), "bone" (everything bone-white, eyes glow)
const SETS := {
	"ninja": {
		"kay": {
			"pawn": ["Rogue_Hooded", ["RogueHooded_Cape"], [["dagger", "handslot.r"]], 0.0, []],
			"knight": ["Rogue_Hooded", [], [["sword_1handed", "handslot.r"], ["smokebomb", "handslot.l"]], 0.0, ["kasa"]],
			"bishop": ["Mage", ["Mage_Hat", "Mage_Cape"], [["staff", "handslot.r"]], 0.0, []],
			"queen": ["Rogue", [], [["dagger", "handslot.r"], ["dagger", "handslot.l"]], 0.38, []],
			"king": ["Barbarian", ["Barbarian_BearHat"], [["sword_2handed", "handslot.r"]], 0.46, []],
		},
	},
	"crypt": {
		"quat": {
			"pawn": ["Characters_Skeleton", 0.0, ["bone"]],
			"knight": ["Characters_Skeleton_Headless", 0.0, ["bone", "hood"]],
			"bishop": ["Characters_Skeleton", 0.0, ["bone", "hat", "staff"]],
			"queen": ["Characters_Skeleton", 0.15, ["bone", "gown"]],
			"king": ["Characters_Skeleton", 0.19, ["bone", "hood"]],
		},
		"quat_clips": {"idle": ["Idle", true], "walk": ["Walk", true], "run": ["Run", true], "jump": ["Jump", false],
			"slash": ["Sword", false], "punch": ["Punch", false], "hit": ["HitReact", false], "death": ["Death", false],
			"cheer": ["Yes", true], "block": ["Duck", false]},
	},
	"pirates": {
		"quat": {
			"pawn": ["Characters_Skeleton", 0.0, ["bone", "bandana"]],
			"bishop": ["Characters_Henry", 0.0, []],
			"knight": ["Characters_Mako", 0.0, []],
			"queen": ["Characters_Anne", 0.17, ["bandana"]],
			"king": ["Characters_Captain_Barbarossa", 0.0, []],
		},
		"made": {"rook": "keg"},
		"quat_clips": {"idle": ["Idle", true], "walk": ["Walk", true], "run": ["Run", true], "jump": ["Jump", false],
			"slash": ["Sword", false], "punch": ["Punch", false], "hit": ["HitReact", false], "death": ["Death", false],
			"cheer": ["Wave", true], "block": ["Duck", false]},
	},
}

var lib := "D:/dev/3d/"
var out := "res://games/chess_3d/sets/basic/"

## A mesh being put together.
var v := PackedVector3Array()
var n := PackedVector3Array()
var col := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var idx := PackedInt32Array()

func _clear() -> void:
	v = PackedVector3Array(); n = PackedVector3Array(); col = PackedColorArray()
	bones = PackedInt32Array(); weights = PackedFloat32Array(); idx = PackedInt32Array()

func _load(p: String) -> Node:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	if d.append_from_file(lib + p, s) != OK:
		push_error("cannot read " + lib + p)
		return null
	return d.generate_scene(s)

func _global(node: Node3D) -> Transform3D:
	var t := node.transform
	var p := node.get_parent()
	while p is Node3D:
		t = p.transform * t
		p = p.get_parent()
	return t

## What a team may recolour, by the colour itself: skin and leather stay, greys are metal, the rest is cloth.
func _mask(c: Color) -> float:
	if c.s < 0.24:
		return METAL if c.v > 0.22 else KEEP
	var h := c.h * 360.0
	if h > 8.0 and h < 52.0:
		return KEEP
	return CLOTH

func _image(mat: Material) -> Image:
	if mat is BaseMaterial3D and mat.albedo_texture != null:
		var im: Image = mat.albedo_texture.get_image()
		if im.is_compressed():
			im.decompress()
		return im
	return null

## Adds a mesh. `rigid` >= 0: the whole of it hangs on that bind; else its own bones, renumbered with `remap`.
func _add(mesh: Mesh, xf: Transform3D, rigid: int, remap: Dictionary = {}, tint: Callable = Callable(), warp: Callable = Callable()) -> void:
	for si in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(si)
		var mat := mesh.surface_get_material(si)
		var im := _image(mat)
		var base := v.size()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv = a[Mesh.ARRAY_TEX_UV]
		var bs = a[Mesh.ARRAY_BONES]
		var ws = a[Mesh.ARRAY_WEIGHTS]
		var per: int = 0 if bs == null else bs.size() / vs.size()
		for i in vs.size():
			v.append(warp.call(xf * vs[i]) if warp.is_valid() else xf * vs[i])
			n.append((xf.basis * ns[i]).normalized())
			var c := Color.WHITE
			if im != null and uv != null:
				var p := Vector2(fposmod(uv[i].x, 1.0), fposmod(uv[i].y, 1.0))
				c = im.get_pixel(mini(int(p.x * im.get_width()), im.get_width() - 1), mini(int(p.y * im.get_height()), im.get_height() - 1))
			elif mat is BaseMaterial3D:
				c = mat.albedo_color
			if tint.is_valid():
				c = tint.call(c, mat)
			else:
				c.a = _mask(c)
			col.append(c)
			for k in 4:
				if rigid >= 0 or per == 0:
					bones.append(maxi(rigid, 0))
					weights.append(1.0 if k == 0 else 0.0)
				else:
					var b: int = bs[i * per + k]
					bones.append(remap.get(b, b))
					weights.append(ws[i * per + k])
		var ids = a[Mesh.ARRAY_INDEX]
		if ids == null or ids.is_empty():
			for i in vs.size():
				idx.append(base + i)
		else:
			for i in ids:
				idx.append(base + i)

## A block with chamfered long edges between two profiles, flat faces. `sides` 4 = box, 8 = tower.
func _prism(xf: Transform3D, r0: Vector2, r1: Vector2, h: float, sides: int, c: Color, bind: int) -> void:
	var ring0: Array = []
	var ring1: Array = []
	for i in sides:
		var a := TAU * (i + 0.5) / sides
		var d := Vector2(cos(a), sin(a)) / cos(PI / sides)
		ring0.append(Vector3(d.x * r0.x, 0, d.y * r0.y))
		ring1.append(Vector3(d.x * r1.x, h, d.y * r1.y))
	for i in sides:
		var j := (i + 1) % sides
		_quad(xf, ring0[j], ring0[i], ring1[i], ring1[j], c, bind)
	for i in range(1, sides - 1):
		_tri(xf, ring1[0], ring1[i + 1], ring1[i], c.lightened(0.08), bind)
		_tri(xf, ring0[0], ring0[i], ring0[i + 1], c.darkened(0.2), bind)

func _quad(xf: Transform3D, a: Vector3, b: Vector3, c2: Vector3, d: Vector3, c: Color, bind: int) -> void:
	_tri(xf, a, b, c2, c, bind)
	_tri(xf, a, c2, d, c, bind)

func _tri(xf: Transform3D, a: Vector3, b: Vector3, c2: Vector3, c: Color, bind: int) -> void:
	a = xf * a; b = xf * b; c2 = xf * c2
	var nn := (b - a).cross(c2 - a).normalized()   # corners given counter-clockwise seen from outside
	for p in [a, c2, b]:                            # Godot's front faces are clockwise
		v.append(p); n.append(nn); col.append(c); idx.append(v.size() - 1)
		for k in 4:
			bones.append(bind)
			weights.append(1.0 if k == 0 else 0.0)

func _box(centre: Vector3, size: Vector3, c: Color, bind: int) -> void:
	var xf := Transform3D(Basis(), centre - Vector3(0, size.y * 0.5, 0))
	_prism(xf, Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z) * 0.5, size.y, 4, c, bind)

func _crown(r: float, y: float, bind: int) -> void:
	var gold := Color(1.0, 0.76, 0.2, KEEP)
	var xf := Transform3D(Basis(), Vector3(0, y, 0))
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		var am := (a0 + a1) * 0.5
		var p0 := Vector3(cos(a0), 0, sin(a0)) * r
		var p1 := Vector3(cos(a1), 0, sin(a1)) * r
		var t0 := p0 * 1.12 + Vector3(0, 0.15, 0)
		var t1 := p1 * 1.12 + Vector3(0, 0.15, 0)
		var tip := Vector3(cos(am), 0, sin(am)) * r * 1.26 + Vector3(0, 0.36, 0)
		_quad(xf, p1, p0, t0, t1, gold, bind)
		_tri(xf, t1, t0, tip, gold.lightened(0.15), bind)
		_quad(xf, p0, p1, t1, t0, gold.darkened(0.25), bind)      # the inside
		_tri(xf, t0, t1, tip, gold.darkened(0.2), bind)
		var gem := Vector3(cos(am), 0, sin(am)) * r * 1.07 + Vector3(0, 0.09, 0)
		if i % 2 == 0:
			_box(gem + xf.origin, Vector3(0.07, 0.07, 0.07), Color(0.85, 0.1, 0.2, CLOTH), bind)

## The rider's helmet crest: a fin of horsehair from the brow over the top down to the neck, in the army's colour
## (owner 2027-01-01: seen from above the knight and the pawn looked alike; the pawn's helmet stays bare).
func _crest(bind: int) -> void:
	var hair := Color(0.8, 0.15, 0.2, CLOTH)
	var mid := Vector3(0, 1.80, 0.03)            # the helmet is near enough a ball round this point
	var half := 0.20
	var xf := Transform3D()
	var inner: Array = []
	var outer: Array = []
	var steps := 9
	for i in steps + 1:
		var u := float(i) / steps
		var a := lerpf(deg_to_rad(42.0), deg_to_rad(-112.0), u)      # from straight up; + leans to the face
		var dir := Vector3(0, cos(a), sin(a))
		inner.append(mid + dir * 0.52)
		outer.append(mid + dir * (0.62 + 0.16 + 0.36 * pow(sin(PI * u), 0.6)))
	var side := Vector3(half, 0, 0)
	for i in steps:
		var shade := hair.darkened(0.10 * float(i % 2))              # bands, like bunches of hair
		for s in [1.0, -1.0]:                                         # both faces of each wall: it is seen from every side
			_quad(xf, inner[i] + side * s, inner[i + 1] + side * s, outer[i + 1] + side * s, outer[i] + side * s, shade, bind)
			_quad(xf, inner[i + 1] + side * s, inner[i] + side * s, outer[i] + side * s, outer[i + 1] + side * s, shade, bind)
		_quad(xf, outer[i] + side, outer[i + 1] + side, outer[i + 1] - side, outer[i] - side, shade.lightened(0.14), bind)
		_quad(xf, outer[i + 1] + side, outer[i] + side, outer[i] - side, outer[i + 1] - side, shade.lightened(0.14), bind)
	for i in [0, steps]:
		_quad(xf, inner[i] + side, outer[i] + side, outer[i] - side, inner[i] - side, hair.darkened(0.1), bind)
		_quad(xf, outer[i] + side, inner[i] + side, inner[i] - side, outer[i] - side, hair.darkened(0.1), bind)

## The rook: a castle tower with arms and legs. Binds by bone name; positions are the T-pose of the rig.
func _tower(b: Dictionary, at: Dictionary) -> void:
	var s := Color(0.62, 0.61, 0.6, METAL)
	var d := Color(0.46, 0.45, 0.46, METAL)
	var up := Transform3D()
	up.origin = Vector3(0, 0.36, 0)
	_prism(up, Vector2(0.60, 0.52), Vector2(0.54, 0.47), 0.16, 8, d, b["hips"])
	up.origin.y = 0.5
	_prism(up, Vector2(0.52, 0.45), Vector2(0.46, 0.40), 0.8, 8, s, b["chest"])
	for ring in [0.74, 1.02]:                            # courses of stone standing out a little
		for i in 8:
			var a := TAU * (i + (0.0 if ring < 0.9 else 0.5)) / 8.0
			var br := Basis(Vector3.UP, -a)
			var p := Transform3D(br, Vector3(cos(a) * 0.47, ring, sin(a) * 0.41))
			_prism(p, Vector2(0.05, 0.13), Vector2(0.05, 0.13), 0.12, 4, d.lerp(s, 0.35 + 0.4 * float(i % 3) / 2.0), b["chest"])
	_box(Vector3(0, 0.76, 0.43), Vector3(0.3, 0.42, 0.1), Color(0.33, 0.2, 0.12, KEEP), b["chest"])   # the gate
	_box(Vector3(0, 1.0, 0.44), Vector3(0.4, 0.09, 0.13), d, b["chest"])
	for x in [-0.09, 0.0, 0.09]:
		_box(Vector3(x, 0.76, 0.49), Vector3(0.025, 0.42, 0.02), Color(0.14, 0.13, 0.14, KEEP), b["chest"])
	up.origin.y = 1.3
	_prism(up, Vector2(0.46, 0.42), Vector2(0.66, 0.6), 0.16, 8, d, b["head"])
	up.origin.y = 1.46
	_prism(up, Vector2(0.66, 0.6), Vector2(0.66, 0.6), 0.42, 8, s, b["head"])
	for i in 8:
		var a := TAU * i / 8.0
		var p := Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.6, 1.88, sin(a) * 0.54))
		_prism(p, Vector2(0.09, 0.16), Vector2(0.09, 0.15), 0.26, 4, s.lightened(0.06), b["head"])
	_box(Vector3(0, 1.8, 0.58), Vector3(0.62, 0.1, 0.12), d, b["head"])                                # brow
	for x in [-0.2, 0.2]:
		_box(Vector3(x, 1.66, 0.6), Vector3(0.17, 0.11, 0.05), Color(1.0, 0.75, 0.25, 0.75), b["head"])  # glowing eyes
	for side in [["l", 1.0], ["r", -1.0]]:
		var k: String = side[0]
		var x: float = side[1]
		var sh: Vector3 = at["upperarm." + k]
		var el: Vector3 = at["lowerarm." + k]
		var ha: Vector3 = at["hand." + k]
		_box(sh + Vector3(0.05 * x, 0.02, 0), Vector3(0.3, 0.32, 0.34), d, b["upperarm." + k])
		_box((sh + el) * 0.5 + Vector3(0.04 * x, 0, 0), Vector3(0.22, 0.2, 0.2), s, b["upperarm." + k])
		_box((el + ha) * 0.5 + Vector3(0.0, 0, 0), Vector3(0.3, 0.3, 0.3), s.darkened(0.06), b["lowerarm." + k])
		_box(ha + Vector3(0.12 * x, 0, 0.0), Vector3(0.3, 0.36, 0.36), s, b["hand." + k])
		for f in 3:
			_box(ha + Vector3(0.28 * x, 0, -0.12 + 0.12 * f), Vector3(0.07, 0.3, 0.1), d, b["hand." + k])
		var hip: Vector3 = at["upperleg." + k]
		_box(Vector3(hip.x + 0.04 * x, 0.36, 0), Vector3(0.28, 0.2, 0.3), d, b["upperleg." + k])
		_box(Vector3(hip.x + 0.05 * x, 0.1, 0.05), Vector3(0.34, 0.2, 0.44), s, b["foot." + k])

func _finish(skel: Skeleton3D, skin: Skin, name: String, root_xf: Transform3D) -> void:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var root := Node3D.new()
	root.name = name
	var sk: Skeleton3D = skel.duplicate()
	for c in sk.get_children():
		sk.remove_child(c)
		c.free()
	sk.name = "Skeleton3D"
	sk.transform = root_xf
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	sk.owner = root
	mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, out + name + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("%s.scn err=%d  %d corners, %d triangles, bounds %s" % [name, err, v.size(), idx.size() / 3, m.get_aabb()])

## bind number -> name, and name -> bind number
func _binds(skin: Skin, skel: Skeleton3D) -> Dictionary:
	var d := {}
	for i in skin.get_bind_count():
		var nm := String(skin.get_bind_name(i))
		if nm == "":
			nm = skel.get_bone_name(skin.get_bind_bone(i))
		d[nm] = i
	return d

func _put(lib_out: AnimationLibrary, key: String, ap: AnimationPlayer, name: String, loops: bool) -> void:
	var a: Animation = null
	for nm in ap.get_animation_list():
		if String(nm) == name or String(nm).ends_with("|" + name):
			a = ap.get_animation(nm).duplicate(true)
			break
	if a == null:
		push_error("no animation " + name)
		return
	for i in range(a.get_track_count() - 1, -1, -1):
		var bone := String(a.track_get_path(i).get_concatenated_subnames())
		if a.track_get_type(i) == Animation.TYPE_SCALE_3D or bone == "":
			a.remove_track(i)
		else:
			a.track_set_path(i, NodePath("Skeleton3D:" + bone))
	a.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	lib_out.add_animation(key, a)

## The second at which the right hand moves fastest: that is when the blow lands.
## `middle`: another maker's skeleton (its axes are not ours): look only at the middle of the clip, wherever the hand is.
func _blow(skel: Skeleton3D, a: Animation, bone: String, middle: bool = false) -> float:
	var best := 0.0
	var at := a.length * 0.5
	var last := Vector3.INF
	var t := 0.0
	while t < a.length:
		var xf := Transform3D()
		var b := skel.find_bone(bone)
		while b >= 0:
			var rest := skel.get_bone_rest(b)
			var p := rest.origin
			var q := rest.basis.get_rotation_quaternion()
			var path := NodePath("Skeleton3D:" + skel.get_bone_name(b))
			var tp := a.find_track(path, Animation.TYPE_POSITION_3D)
			var tr := a.find_track(path, Animation.TYPE_ROTATION_3D)
			if tp >= 0:
				p = a.position_track_interpolate(tp, t)
			if tr >= 0:
				q = a.rotation_track_interpolate(tr, t)
			xf = Transform3D(Basis(q), p) * xf
			b = skel.get_bone_parent(b)
		if last != Vector3.INF:
			var speed := (xf.origin - last).length()
			if speed > best and ((middle and t > a.length * 0.2 and t < a.length * 0.8) or (not middle and xf.origin.z > -0.2)):
				best = speed
				at = t
		last = xf.origin
		t += 1.0 / 60.0
	return snappedf(at, 0.01)

# ---------- the other sets ----------

## A wide straw hat: a shallow cone, seen from above as a disc (the knight of a set whose pawn wears a hood).
func _kasa(bind: int, y: float, r: float) -> void:
	var straw := Color(0.80, 0.66, 0.36, KEEP)
	_prism(Transform3D(Basis(), Vector3(0, y, 0)), Vector2(r, r), Vector2(r * 0.12, r * 0.12), r * 0.42, 12, straw, bind)
	_prism(Transform3D(Basis(), Vector3(0, y - 0.02, 0)), Vector2(r * 1.02, r * 1.02), Vector2(r, r), 0.03, 12, Color(0.5, 0.1, 0.1, CLOTH), bind)

func _gown(bind: int, k: float) -> void:
	var gown := Color(0.8, 0.15, 0.2, CLOTH)
	_prism(Transform3D(Basis(), Vector3(0, 0.05 * k, 0)), Vector2(0.52, 0.5) * k, Vector2(0.36, 0.33) * k, 0.42 * k, 12, gown, bind)
	_prism(Transform3D(Basis(), Vector3(0, 0.47 * k, 0)), Vector2(0.36, 0.33) * k, Vector2(0.27, 0.24) * k, 0.3 * k, 12, gown.darkened(0.12), bind)

## One figure on the adventurers' skeleton, as the basic set's are made.
func _kay_figure(name: String, spec: Array) -> void:
	var sc := _load(KAY + "Characters/gltf/" + spec[0] + ".glb")
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	_clear()
	var skin: Skin = null
	var b := {}
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) in spec[1]:
			continue
		if skin == null:
			skin = mi.skin
			b = _binds(skin, skel)
		var remap := {}
		var mine := _binds(mi.skin, skel)
		for k in mine:
			remap[mine[k]] = b[k]
		_add(mi.mesh, Transform3D(), -1, remap)
	for g in spec[2]:
		var gear := _load(KAY + "Assets/gltf/" + g[0] + ".gltf")
		var hang := skel.get_bone_global_rest(skel.find_bone(g[1]))
		for mi: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
			_add(mi.mesh, hang * _global(mi), b[g[1]])
		gear.free()
	if spec[3] > 0.0:
		_crown(spec[3], 2.02, b["head"])
	if "kasa" in spec[4]:
		_kasa(b["head"], 1.98, 0.86)
	if "gown" in spec[4]:
		_gown(b["hips"], 1.0)
	_finish(skel, skin, name, _global(skel))
	sc.free()

## Where a mesh that hangs on a bone sits, in the skeleton's own space at rest, and the bone's name.
func _hung(mi: MeshInstance3D, skel: Skeleton3D) -> Array:
	var xf := mi.transform
	var p := mi.get_parent()
	while p != null and p != skel and not (p is BoneAttachment3D):
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	if p is BoneAttachment3D:
		var bone := String((p as BoneAttachment3D).bone_name)
		return [skel.get_bone_global_rest(skel.find_bone(bone)) * xf, bone]
	return [xf, ""]

func _bone_tint(c: Color, _mat: Material) -> Color:
	if c.v < 0.2:
		return Color(c.r, c.g, c.b, KEEP)
	return Color(c.v, c.v, c.v, METAL)            # bone: the army's "metal" (pale or dark)

## One figure of the Pirate Kit: its skinned meshes and the weapon in its hand, merged into one mesh.
func _quat_figure(name: String, spec: Array) -> Skeleton3D:
	var sc := _load(QUAT + spec[0] + ".glb")
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	_clear()
	var skin: Skin = null
	var b := {}
	var tint := _bone_tint if "bone" in spec[2] else Callable()
	var rigid: Array = []
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			rigid.append(mi)
			continue
		if skin == null:
			skin = mi.skin
			b = _binds(skin, skel)
		var remap := {}
		var mine := _binds(mi.skin, skel)
		for k in mine:
			if b.has(k):
				remap[mine[k]] = b[k]
		_add(mi.mesh, Transform3D(), -1, remap, tint)
	for mi: MeshInstance3D in rigid:
		var h: Array = _hung(mi, skel)
		if not b.has(h[1]):
			print("  %s: %s hangs on no bone of the skin (left out)" % [name, mi.name])
		elif "staff" in spec[2]:                # a staff in place of the blade (the blade's long side is its z)
			var along: Transform3D = h[0] * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.5))
			_prism(along, Vector2(0.035, 0.035), Vector2(0.03, 0.03), 1.5, 6, Color(0.36, 0.24, 0.14, KEEP), b[h[1]])
			_prism(along * Transform3D(Basis(), Vector3(0, 1.48, 0)), Vector2(0.04, 0.04), Vector2(0.1, 0.1), 0.08, 6, Color(0.5, 0.1, 0.5, CLOTH), b[h[1]])
			_prism(along * Transform3D(Basis(), Vector3(0, 1.56, 0)), Vector2(0.1, 0.1), Vector2(0.02, 0.02), 0.16, 6, Color(1.0, 0.75, 0.25, 0.75), b[h[1]])
		else:
			_add(mi.mesh, h[0], b[h[1]])
	# the crown of the head: the highest corner near the middle (the arms are out to the sides)
	var top := 0.0
	for p in v:
		if absf(p.x) < 0.3 and p.y > top:
			top = p.y
	if "bandana" in spec[2]:                # a head cloth in the army's colour: from above it says whose piece this is
		var r: float = maxf(spec[1] * 1.45, 0.21)
		var band := Color(0.75, 0.12, 0.16, CLOTH)
		_prism(Transform3D(Basis(), Vector3(0, top - 0.17, 0.0)), Vector2(r, r * 1.05), Vector2(r * 0.72, r * 0.76), 0.19, 10, band, b["Head"])
		_prism(Transform3D(Basis.from_euler(Vector3(-0.9, 0, 0)), Vector3(0, top - 0.1, -r * 0.95)), Vector2(0.05, 0.03), Vector2(0.07, 0.02), 0.2, 4, band.darkened(0.15), b["Head"])
	if "hat" in spec[2]:                    # a pointed hat in the army's colour
		var felt := Color(0.5, 0.12, 0.5, CLOTH)
		_prism(Transform3D(Basis(), Vector3(0, top - 0.12, 0)), Vector2(0.36, 0.36), Vector2(0.34, 0.34), 0.03, 10, felt.darkened(0.15), b["Head"])
		_prism(Transform3D(Basis.from_euler(Vector3(-0.12, 0, 0)), Vector3(0, top - 0.09, 0)), Vector2(0.2, 0.2), Vector2(0.03, 0.03), 0.46, 10, felt, b["Head"])
	if spec[1] > 0.0:
		_crown(spec[1], top - 0.03, b["Head"])
	if "gown" in spec[2]:
		_gown(b["Hips"], 0.72)
	if "hood" in spec[2]:                   # a cape down the back, in the army's colour
		var cloth := Color(0.5, 0.12, 0.5, CLOTH)
		_prism(Transform3D(Basis(), Vector3(0, 0.1, -0.17)), Vector2(0.36, 0.06), Vector2(0.24, 0.05), top * 0.62, 6, cloth, b["Torso"])
		_prism(Transform3D(Basis(), Vector3(0, top * 0.62 + 0.1, -0.12)), Vector2(0.3, 0.12), Vector2(0.2, 0.1), 0.08, 6, cloth.darkened(0.2), b["Torso"])
	_finish(skel, skin, name, _global(skel))
	print("  %s: top of the head %.2f, binds %d" % [name, top, b.size()])
	return skel

## A powder keg with arms and legs (the pirates' rook), on the adventurers' skeleton as the stone tower is.
## Seen from above it is a round lid in the army's colour.
func _keg(b: Dictionary, at: Dictionary) -> void:
	var wood := Color(0.52, 0.34, 0.18, KEEP)
	var dark := Color(0.36, 0.23, 0.12, KEEP)
	var iron := Color(0.5, 0.5, 0.52, METAL)
	var paint := Color(0.7, 0.14, 0.18, CLOTH)
	var up := Transform3D()
	for part in [[0.34, 0.44, 0.58, 0.44], [0.78, 0.58, 0.62, 0.5], [1.28, 0.62, 0.58, 0.5], [1.78, 0.58, 0.44, 0.34]]:
		up.origin.y = part[0]
		_prism(up, Vector2(part[1], part[1] * 0.92), Vector2(part[2], part[2] * 0.92), part[3], 12, wood if part[0] != 1.28 else wood.lightened(0.06), b["chest"])
	for ring in [0.74, 1.74]:                            # the hoops
		up.origin.y = ring
		_prism(up, Vector2(0.61, 0.56), Vector2(0.61, 0.56), 0.09, 12, iron, b["chest"])
	up.origin.y = 1.22                                   # a painted band round the middle
	_prism(up, Vector2(0.645, 0.595), Vector2(0.645, 0.595), 0.14, 12, paint, b["chest"])
	up.origin.y = 2.12                                   # the lid
	_prism(up, Vector2(0.47, 0.43), Vector2(0.4, 0.37), 0.06, 12, paint.lightened(0.1), b["chest"])
	_box(Vector3(0, 2.28, 0), Vector3(0.1, 0.2, 0.1), dark, b["chest"])                                  # the bung
	_box(Vector3(0, 1.52, 0.55), Vector3(0.56, 0.2, 0.12), Color(0.08, 0.07, 0.07, KEEP), b["chest"])   # a slot to look out of
	for x in [-0.14, 0.14]:
		_box(Vector3(x, 1.52, 0.6), Vector3(0.13, 0.1, 0.05), Color(1.0, 0.75, 0.25, 0.75), b["chest"])
	for side in [["l", 1.0], ["r", -1.0]]:
		var k: String = side[0]
		var x: float = side[1]
		var sh: Vector3 = at["upperarm." + k]
		var el: Vector3 = at["lowerarm." + k]
		var ha: Vector3 = at["hand." + k]
		_box((sh + el) * 0.5 + Vector3(0.06 * x, 0, 0), Vector3(0.3, 0.2, 0.2), dark, b["upperarm." + k])
		_box((el + ha) * 0.5, Vector3(0.28, 0.24, 0.24), wood, b["lowerarm." + k])
		_box(ha + Vector3(0.12 * x, 0, 0), Vector3(0.3, 0.34, 0.34), iron, b["hand." + k])              # fists like cannon balls
		var hip: Vector3 = at["upperleg." + k]
		_box(Vector3(hip.x + 0.04 * x, 0.34, 0), Vector3(0.24, 0.22, 0.26), dark, b["upperleg." + k])
		_box(Vector3(hip.x + 0.05 * x, 0.1, 0.05), Vector3(0.32, 0.2, 0.42), iron, b["foot." + k])

## A figure built here, block by block, on the adventurers' skeleton (it plays the basic set's clips).
func _made_figure(name: String, what: String) -> void:
	var sc := _load(KAY + "Characters/gltf/Knight.glb")
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var first: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
	var b := _binds(first.skin, skel)
	var at := {}
	for i in skel.get_bone_count():
		at[skel.get_bone_name(i)] = skel.get_bone_global_rest(i).origin
	_clear()
	call("_" + what, b, at)
	_finish(skel, first.skin, name, _global(skel))
	sc.free()

func _bake_set(id: String) -> void:
	var recipe: Dictionary = SETS[id]
	for name in recipe.get("kay", {}):
		_kay_figure(name, recipe.kay[name])
	for name in recipe.get("made", {}):
		_made_figure(name, recipe.made[name])
	var rig: Skeleton3D = null
	var first := ""
	for name in recipe.get("quat", {}):
		var sk := _quat_figure(name, recipe.quat[name])
		if rig == null or sk.get_bone_count() > rig.get_bone_count():
			rig = sk
			first = str(recipe.quat[name][0])
	if recipe.has("quat_clips"):
		var ap: AnimationPlayer = _load(QUAT + first + ".glb").find_child("AnimationPlayer", true, false)
		var lo := AnimationLibrary.new()
		for key in recipe.quat_clips:
			_put(lo, key, ap, recipe.quat_clips[key][0], recipe.quat_clips[key][1])
		var hits := {}
		for key in ["slash", "punch"]:
			hits[key] = _blow(rig, lo.get_animation(key), "LowerArm.R", true)
		lo.set_meta("hit", hits)
		print("hits ", hits)
		for key in lo.get_animation_list():
			print("  %s %.2f s, %d tracks" % [key, lo.get_animation(key).length, lo.get_animation(key).get_track_count()])
		print("%s_anims.res err=%d" % [id, ResourceSaver.save(lo, out + id + "_anims.res", ResourceSaver.FLAG_COMPRESS)])

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		lib = args[0].trim_suffix("/") + "/"
	if args.size() > 1:
		out = args[1].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	if args.size() > 2 and args[2] != "basic":
		if not SETS.has(args[2]):
			push_error("no recipe for a set called " + args[2])
		else:
			_bake_set(args[2])
		quit()
		return
	var rig: Skeleton3D = null
	for name in PEOPLE:
		var spec: Array = PEOPLE[name]
		var sc := _load(KAY + "Characters/gltf/" + spec[0] + ".glb")
		var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
		_clear()
		var skin: Skin = null
		var b := {}
		for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name) in spec[1]:
				continue
			if skin == null:
				skin = mi.skin
				b = _binds(skin, skel)
			var remap := {}
			var mine := _binds(mi.skin, skel)
			for k in mine:
				remap[mine[k]] = b[k]
			_add(mi.mesh, Transform3D(), -1, remap, _old_hair if name == "king" and String(mi.name).ends_with("_Head") else Callable(),
				_slim_hat if name == "bishop" and String(mi.name).ends_with("_Hat") else Callable())
		for g in spec[2]:
			var gear := _load(KAY + "Assets/gltf/" + g[0] + ".gltf")
			var hang := skel.get_bone_global_rest(skel.find_bone(g[1]))
			for mi: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
				_add(mi.mesh, hang * _global(mi), b[g[1]])
			gear.free()
		if name == "queen":                    # a long gown over the legs
			var gown := Color(0.8, 0.15, 0.2, CLOTH)
			var xf := Transform3D(Basis(), Vector3(0, 0.05, 0))
			_prism(xf, Vector2(0.52, 0.5), Vector2(0.38, 0.35), 0.4, 12, gown, b["hips"])
			_prism(Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector2(0.38, 0.35), Vector2(0.3, 0.27), 0.32, 12, gown.darkened(0.12), b["hips"])
			_prism(Transform3D(Basis(), Vector3(0, 0.03, 0)), Vector2(0.55, 0.53), Vector2(0.52, 0.5), 0.07, 12, Color(1.0, 0.76, 0.2, KEEP), b["hips"])
		if spec[3] > 0.0:
			_crown(spec[3], 2.02, b["head"])
		if name == "rider":
			_crest(b["head"])
		_finish(skel, skin, name, _global(skel))
		if name == "pawn":
			rig = skel
			_clear()
			var at := {}
			for i in skel.get_bone_count():
				at[skel.get_bone_name(i)] = skel.get_bone_global_rest(i).origin
			_tower(b, at)
			_finish(skel, skin, "rook", _global(skel))
	# the horse
	var h := _load(HORSE)
	var hs: Skeleton3D = h.find_children("*", "Skeleton3D", true, false)[0]
	_clear()
	var hskin: Skin = null
	for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
		if hskin == null:
			hskin = mi.skin
		_add(mi.mesh, Transform3D(), -1, {}, _horse_tint)
	_finish(hs, hskin, "horse", _global(hs))
	print("horse bones: ", range(hs.get_bone_count()).map(func(i): return hs.get_bone_name(i)).slice(0, 12))
	# clips
	var lo := AnimationLibrary.new()
	var files := {}
	for key in CLIPS:
		var f: String = CLIPS[key][0]
		if not files.has(f):
			files[f] = _load(KAY_ANIM + f + ".glb").find_child("AnimationPlayer", true, false)
		_put(lo, key, files[f], CLIPS[key][1], CLIPS[key][2])
	var sit := lo.get_animation("sit")
	for key in RIDE:
		var a: Animation = lo.get_animation(RIDE[key]).duplicate(true)
		for i in range(a.get_track_count() - 1, -1, -1):
			if String(a.track_get_path(i).get_concatenated_subnames()) in LEGS:
				a.remove_track(i)
		for i in sit.get_track_count():
			if String(sit.track_get_path(i).get_concatenated_subnames()) in LEGS:
				var tk := a.add_track(sit.track_get_type(i))
				a.track_set_path(tk, sit.track_get_path(i))
				a.track_insert_key(tk, 0.0, sit.track_get_key_value(i, 0))
		lo.add_animation(key, a)
	lo.remove_animation("sit")
	var hits := {}
	for key in ["chop", "leap", "slash", "slice", "stab", "chop2", "slice2", "spin2", "punch", "shoot", "ride_slash", "ride_chop"]:
		hits[key] = _blow(rig, lo.get_animation(key), "handslot.r")
	lo.set_meta("hit", hits)
	print("hits ", hits)
	for key in lo.get_animation_list():
		print("  %s %.2f s" % [key, lo.get_animation(key).length])
	print("people.res err=", ResourceSaver.save(lo, out + "people.res", ResourceSaver.FLAG_COMPRESS))
	var hl := AnimationLibrary.new()
	var hap: AnimationPlayer = h.find_child("AnimationPlayer", true, false)
	for key in HORSE_CLIPS:
		_put(hl, key, hap, HORSE_CLIPS[key][0], HORSE_CLIPS[key][1])
	print("horse.res err=", ResourceSaver.save(hl, out + "horse_anims.res", ResourceSaver.FLAG_COMPRESS))
	for key in hl.get_animation_list():
		print("  horse %s %.2f s" % [key, hl.get_animation(key).length])
	quit()

## The wizard's hat is a metre and a half wide as it comes (owner 2026-12-31: "less wide"): the brim is drawn in to
## just outside his head, the leaning tip stays.
func _slim_hat(p: Vector3) -> Vector3:
	var r := Vector2(p.x, p.z).length()
	if r < 0.55 or p.y > 2.32:
		return p
	var k := (0.55 + (r - 0.55) * 0.36) / r
	return Vector3(p.x * k, p.y, p.z * k)

## The king is an old man: his brown hair and beard turn white.
func _old_hair(c: Color, _mat: Material) -> Color:
	var h := c.h * 360.0
	if h > 5.0 and h < 45.0 and c.v < 0.8 and c.s > 0.4:
		var g := 0.55 + c.v * 0.5
		return Color(g, g, g * 0.97, KEEP)
	c.a = _mask(c)
	return c

## The horse's coat follows the team (METAL = light / dark), its mane is the team's cloth.
func _horse_tint(c: Color, mat: Material) -> Color:
	match String(mat.resource_name):
		"Main": return Color(0.78, 0.78, 0.78, METAL)
		"Main_Light": return Color(0.9, 0.9, 0.9, METAL)
		"Main_Dark": return Color(0.6, 0.6, 0.6, METAL)
		"Hair": return Color(0.8, 0.15, 0.15, CLOTH)
		"Muzzle": return Color(0.5, 0.48, 0.48, METAL)
	return Color(c, KEEP)

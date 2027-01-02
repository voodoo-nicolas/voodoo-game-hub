extends "res://tools/chess_3d_folk.gd"
## Bakes Chess 3D's fighters out of the owner's model library (D:/dev/3d, all CC0) and of shapes made by code, into
## games/chess_3d/sets/<id>/. Each figure is ONE skinned mesh without pictures: its colours are in the corners, and a
## colour's alpha says what an army recolours (see chess_3d_shapes.gd and chess_3d_figure.gd).
## The files: chess_3d_shapes.gd (balls, tubes, turned shapes, library parts) < chess_3d_parts.gd (crowns, horns, armour;
## the Guard, the Crypt, the Ink Clan) < chess_3d_beasts.gd (animals, the dragon) < chess_3d_folk.gd (soccer, winter
## holidays, myth, war) < this one: the RECIPES (`SETS`), one per set, and the clips.
## Run (from any project that has these five files in tools/):
##   godot --headless --path . --script res://tools/chess_3d_bake.gd -- D:/dev/3d <folder of the sets> <set id> [figure,figure...]
## A third word "clips" bakes the set's clip files too (needed once, and when CLIPS change):  ... -- D:/dev/3d <sets> basic clips
## A new set = a new recipe here + its set.json (docs/chess_3d/ADD_A_SET.md). No game code.

const KAY_ANIM := "kaykit/character-animations/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/Rig_Medium_"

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
	"punch": ["CombatMelee", "Melee_Unarmed_Attack_Punch_A", false], "kick": ["CombatMelee", "Melee_Unarmed_Attack_Kick", false], "block": ["CombatMelee", "Melee_Block_Hit", false],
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
const HOUND_CLIPS := {"idle": ["Idle", true], "idle2": ["Idle_2", true], "walk": ["Walk", true], "run": ["Gallop", true],
	"jump": ["Gallop_Jump", false], "butt": ["Attack", false], "hit": ["Idle_HitReact_Left", false], "death": ["Death", false]}


## set -> {"made": figures on the adventurers' skeleton (the basic set's clips fit them): file name -> [function `_fig_...`, its words]
##                 ("at" = where the bones are);
##         "beast": file name -> [function `_beast_...`, its words]; "clips_of": clip file -> [library animal, our clip -> [theirs, loops]]
##         "alone": file name -> function that makes skeleton and clips too;
##         "quat": figures of the Quaternius Pirate Kit, with their own skeleton: file name -> [model, extras];
##         "quat_clips": our clip name -> [theirs, loops]; saved as <set>_anims.res with the blow times}
const SETS := {
	"basic": {
		"made": {"pawn": ["guard_pawn", 0], "pawn_b": ["guard_pawn", 1], "pawn_c": ["guard_pawn", 2], "pawn_d": ["guard_pawn", 3],
			"rider": ["guard_rider"], "bishop": ["guard_bishop"], "rook": ["tower", "at"],
			"queen": ["guard_queen"], "queen_dark": ["guard_queen_dark"], "king": ["guard_king"], "king_dark": ["guard_king_dark"]},
		"beast": {"horse": ["horse", 0], "elephant": ["elephant"]},
		"clips_of": {"horse_anims": ["Horse", HORSE_CLIPS], "bull_anims": ["Bull", HORSE_CLIPS]},
		"people": "people",
	},
	"ninja": {
		"made": {"pawn": ["ink_pawn", 0], "pawn_b": ["ink_pawn", 1], "bishop": ["ninja"], "rook": ["pagoda", "at"], "queen": ["ink_queen"],
			"king": ["samurai", Color(0.95, 0.92, 0.84, KEEP), Color(0.30, 0.29, 0.33, KEEP)], "king_dark": ["samurai", Color(0.42, 0.085, 0.13, KEEP), Color(0.13, 0.11, 0.13, KEEP)]},
		"alone": {"dragon": "dragon"},
	},
	"crypt": {
		"made": {"rider": ["crypt_rider"], "rider_dark": ["crypt_rider_dark"], "bishop": ["crypt_bishop"]},
		"beast": {"horse": ["horse", 1], "bull": ["bull", 0]},
		"quat": {
			"pawn": ["Characters_Skeleton", ["lit", "worn"]],
			"pawn_b": ["Characters_Skeleton_Headless", ["lit", "worn", "ragged"]],
			"pawn_c": ["Characters_Skeleton", ["lit", "worn", "bare", "one_arm", "arrow"]],
			"pawn_d": ["Characters_Skeleton", ["lit", "worn", "pot", "ragged"]],
			"queen": ["Characters_Skeleton", ["lit", "bare", "gown", "crown_queen"]],
			"queen_dark": ["Characters_Skeleton", ["lit", "skirt", "cape", "horns_queen"]],
			"king": ["Characters_Skeleton", ["lit", "cape", "crown_king"]],
			"king_dark": ["Characters_Skeleton", ["lit", "cape", "horns_king"]],
		},
		"quat_clips": {"idle": ["Idle", true], "walk": ["Walk", true], "run": ["Run", true], "jump": ["Jump", false],
			"slash": ["Sword", false], "punch": ["Punch", false], "hit": ["HitReact", false], "death": ["Death", false],
			"cheer": ["Yes", true], "block": ["Duck", false]},
	},
	"pirates": {
		"quat": {
			"pawn": ["Characters_Skeleton", ["bone", "bandana"]],
			"bishop": ["Characters_Henry", []],
			"knight": ["Characters_Mako", []],
			"queen": ["Characters_Anne", ["bandana", "crown_queen"]],
			"king": ["Characters_Captain_Barbarossa", []],
		},
		"made": {"rook": ["keg", "at"]},
		"quat_clips": {"idle": ["Idle", true], "walk": ["Walk", true], "run": ["Run", true], "jump": ["Jump", false],
			"slash": ["Sword", false], "punch": ["Punch", false], "hit": ["HitReact", false], "death": ["Death", false],
			"cheer": ["Wave", true], "block": ["Duck", false]},
	},
	"soccer": {
		"made": {"pawn": ["player", 0], "pawn_b": ["player", 1], "pawn_c": ["player", 2], "pawn_d": ["player", 3], "bishop": ["keeper"],
			"rook": ["floodlight", "at"], "queen": ["striker"], "king": ["captain"]},
		"beast": {"horse": ["mascot"], "bull": ["bull", 1]},
	},
	"holiday": {
		"made": {"pawn": ["elf", 0, false], "pawn_b": ["elf", 1, false], "pawn_c": ["elf", 2, false], "pawn_d": ["elf", 3, false],
			"frost": ["elf", 0, true], "frost_b": ["elf", 1, true], "frost_c": ["elf", 2, true], "frost_d": ["elf", 3, true],
			"bishop": ["nutcracker"], "rook": ["toybag", "at"], "queen": ["mrs_claus"], "king": ["santa"], "queen_dark": ["ice_queen"], "king_dark": ["krampus"]},
		"beast": {"stag": ["stag", false], "stag_dark": ["stag", true]},
		"clips_of": {"stag_anims": ["Stag", HORSE_CLIPS]},
	},
	"myth": {
		"made": {"pawn": ["hoplite", 0, false], "pawn_b": ["hoplite", 1, false], "pawn_c": ["hoplite", 2, false],
			"bones": ["hoplite", 0, true], "bones_b": ["hoplite", 1, true], "bones_c": ["hoplite", 2, true],
			"bishop": ["oracle", false], "bishop_dark": ["oracle", true], "rook": ["temple", "at", false], "rook_dark": ["temple", "at", true],
			"queen": ["juno"], "queen_dark": ["medusa"], "king": ["jupiter"], "king_dark": ["pluto"]},
		"beast": {"pegasus": ["pegasus"], "cerberus": ["cerberus"]},
		"clips_of": {"hound_anims": ["Wolf", HOUND_CLIPS]},
	},
	"war": {
		"made": {"pawn": ["soldier", 0], "pawn_b": ["soldier", 1], "pawn_c": ["soldier", 2], "pawn_d": ["soldier", 3], "rider": ["trooper"],
			"bishop": ["bazooka"], "rook": ["watchtower", "at"], "queen": ["pilot"], "king": ["general"]},
		"beast": {"horse": ["horse", 2]},
	},
}

# ---------- the walking towers, and the figures of the Pirate Kit ----------

## The rook: a castle tower with arms and legs. Binds by bone name; positions are the T-pose of the rig.
func _fig_tower(b: Dictionary, at: Dictionary) -> void:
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

func _bone_tint(c: Color, _mat: Material) -> Color:
	if c.v < 0.2:
		return Color(c.r, c.g, c.b, KEEP)
	return Color(c.v, c.v, c.v, METAL)            # bone: the army's "metal" (pale or dark)

## One figure of the Pirate Kit: its skinned meshes and the weapon in its hand, merged into one mesh. Extras: "bone" (all in the army's
## pale or dark), "lit" (bones with lit eyes), "worn", "bare" (no shoulder armour), "one_arm", "arrow" (in the skull), "pot" (an old
## helmet), "ragged" (a torn cloth), "cape", "gown", "skirt", "bandana", "crown_king", "crown_queen", "horns_king", "horns_queen".
func _quat_figure(name: String, spec: Array) -> void:
	var sc := _load(QUAT + spec[0] + ".glb")
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var x: Array = spec[1]
	_clear()
	if "worn" in x:
		worn = 0.8
		shade = {"pawn": 0.0, "pawn_b": 0.9, "pawn_c": -0.8, "pawn_d": 0.5}.get(name, 0.0)
	var skin: Skin = null
	var b := {}
	var tint: Callable = _bone_paint if "lit" in x else _bone_tint if "bone" in x else Callable()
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
		var lost: Array = []                     # bones of the arm that is gone
		if "one_arm" in x:
			for k in mine:
				if String(k).ends_with(".R") and not String(k).contains("Leg") and not String(k).contains("Foot") and not String(k).contains("Shoulder"):
					lost.append(mine[k])
		var shoulders: Array = [mine.get("Shoulder.L", -1), mine.get("Shoulder.R", -1)]
		_add(mi.mesh, Transform3D(), -1, remap, tint, Callable(), func(i, bs, ws, per, c, _p):
			var top := 0
			for k in per:
				if ws[i * per + k] > ws[i * per + top]:
					top = k
			if bs[i * per + top] in lost:
				return false
			return not ("bare" in x and bs[i * per + top] in shoulders and c.s < 0.15))
	for mi: MeshInstance3D in rigid:
		var h: Array = _hung(mi, skel)
		if b.has(h[1]):
			_add(mi.mesh, h[0], b[h[1]])
		else:
			print("  %s: %s hangs on no bone of the skin (left out)" % [name, mi.name])
	# the crown of the head: the highest corner near the middle (the arms are out to the sides)
	var top := 0.0
	for p in v:
		if absf(p.x) < 0.3 and p.y > top:
			top = p.y
	if "bandana" in x:                          # a head cloth in the army's colour: from above it says whose piece this is
		var r := 0.25 if "crown_queen" in x else 0.21
		var band := Color(0.75, 0.12, 0.16, CLOTH)
		_prism(Transform3D(Basis(), Vector3(0, top - 0.17, 0.0)), Vector2(r, r * 1.05), Vector2(r * 0.72, r * 0.76), 0.19, 10, band, b["Head"])
		_prism(Transform3D(Basis.from_euler(Vector3(-0.9, 0, 0)), Vector3(0, top - 0.1, -r * 0.95)), Vector2(0.05, 0.03), Vector2(0.07, 0.02), 0.2, 4, band.darkened(0.15), b["Head"])
	if "crown_queen" in x or "crown_king" in x or "horns_king" in x or "horns_queen" in x:
		_on_small_head()
		if "bandana" in x:                       # a living head, its own height
			sp = _x(Vector3(0, top - 0.25, 0.0), Vector3.ZERO, 0.45) * Transform3D(Basis(), -HEAD)
		if "crown_queen" in x:
			_crown_queen(b["Head"], 1.0)
		if "crown_king" in x:
			_crown_king(b["Head"], 1.1)
		if "horns_king" in x:
			_horn_helm(b["Head"], 1.0)
		if "horns_queen" in x:
			_horn_diadem(b["Head"], 0.98)
		sp = Transform3D()
	if "gown" in x:
		_crypt_gown(b)
	if "skirt" in x:
		_dress(b, TEAM, 0.66, IRON, TEAM_DARK, 0.74)
	if "cape" in x:                              # a mantle open in front, and a collar
		var at := {"at": _x(Vector3(0, 0, -0.10)), "arc": [70.0, 290.0], "seg": 16, "both": true, "folds": [9, 0.07]}
		_lathe([Vector2(0.46, 0.04), Vector2(0.42, 0.30), Vector2(0.36, 0.62), Vector2(0.27, 0.88), Vector2(0.17, 0.97)], TEAM, [b["Hips"], b["Hips"], b["Abdomen"], b["Torso"], b["Torso"]], at)
		if "horns_king" in x or "horns_queen" in x:
			_lathe([Vector2(0.20, 0.90), Vector2(0.32, 1.08), Vector2(0.44, 1.28)], TEAM, b["Torso"], {"at": _x(Vector3(0, 0, -0.10)), "arc": [80.0, 280.0], "seg": 12, "both": true, "folds": [6, -0.05]})
		else:
			_fur_roll(0.21, 0.93, 0.085, b["Torso"], {"at": _x(Vector3(0, 0, -0.10)), "seg": 18})
	if "pot" in x:                               # an old kettle hat, dented and askew
		_on_small_head()
		sp = sp * _x(HEAD * (1.0 - 1.0), Vector3(0, 0, 0))
		_lathe([Vector2(0.82, 0.24), Vector2(0.60, 0.33), Vector2(0.58, 0.40), Vector2(0.48, 0.58), Vector2(0.24, 0.70), Vector2(0.0, 0.72)], _dim(IRON, 0.8), b["Head"], {"at": _x(HEAD + Vector3(0, -0.02, 0), Vector3(0.08, 0, 0.16)), "seg": 14, "both": true, "folds": [5, 0.03]})
		sp = Transform3D()
	if "ragged" in x:                            # a torn scarf and a strip of cloth in the army's colour
		_hoop(0.15, 0.955, 0.055, TEAM, b["Torso"], {"at": _x(Vector3(0, 0, -0.11)), "seg": 12})
		_tube([Vector3(0.10, 0.95, 0.03), Vector3(0.13, 0.78, 0.09), Vector3(0.10, 0.60, 0.07)], [0.05, 0.06, 0.02], TEAM, b["Torso"], {"up": Vector3.BACK, "flat": 0.25})
	elif "lit" in x and "worn" in x:             # the others: a strip round the hips, so that everyone shows his side
		_hoop(0.20, 0.60, 0.035, TEAM, b["Hips"], {"at": _x(Vector3(0, 0, -0.13)), "seg": 12, "tall": 1.3})
		_tube([Vector3(0.0, 0.60, 0.06), Vector3(0.02, 0.46, 0.09), Vector3(0.0, 0.33, 0.07)], [0.09, 0.10, 0.05], TEAM, b["Hips"], {"up": Vector3.BACK, "flat": 0.2})
	if "arrow" in x:
		_arrow(Vector3(0.10, 1.36, -0.08), Vector3(0.7, 0.55, -0.35), b["Head"])
	_finish(skel, skin, name, _global(skel))
	sc.free()

## A powder keg with arms and legs (the pirates' rook), on the adventurers' skeleton as the stone tower is.
## Seen from above it is a round lid in the army's colour.
func _fig_keg(b: Dictionary, at: Dictionary) -> void:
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

# ---------- baking ----------

## A figure on the adventurers' skeleton (it plays the basic set's clips).
func _made_figure(name: String, what: Array) -> void:
	var sc := _open(KAY + "Characters/gltf/Knight.glb")
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var first: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
	var b := _binds(first.skin, skel)
	var at := {}
	hold = {}
	for i in skel.get_bone_count():
		hold[skel.get_bone_name(i)] = skel.get_bone_global_rest(i)
		at[skel.get_bone_name(i)] = skel.get_bone_global_rest(i).origin
	_clear()
	var words: Array = [b]
	for w in what.slice(1):
		words.append(at if w is String and w == "at" else w)
	callv("_fig_" + str(what[0]), words)
	_finish(skel, first.skin, name, _global(skel))

func _people_clips() -> void:
	var skel: Skeleton3D = _open(KAY + "Characters/gltf/Knight.glb").find_children("*", "Skeleton3D", true, false)[0]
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
		hits[key] = _blow(skel, lo.get_animation(key), "handslot.r")
	hits["kick"] = _blow(skel, lo.get_animation("kick"), "foot.r")
	lo.set_meta("hit", hits)
	print("hits ", hits)
	print("people.res err=", ResourceSaver.save(lo, out + "people.res", ResourceSaver.FLAG_COMPRESS))

func _animal_clips(file: String, animal: String, table: Dictionary) -> void:
	var ap: AnimationPlayer = _load(ANIMALS + animal + ".glb").find_child("AnimationPlayer", true, false)
	var lo := AnimationLibrary.new()
	for key in table:
		_put(lo, key, ap, table[key][0], table[key][1])
	print(file, ".res err=", ResourceSaver.save(lo, out + file + ".res", ResourceSaver.FLAG_COMPRESS))

func _quat_clips(id: String, recipe: Dictionary) -> void:
	var sc := _load(QUAT + "Characters_Skeleton.glb")
	var rig: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = sc.find_child("AnimationPlayer", true, false)
	var lo := AnimationLibrary.new()
	for key in recipe.quat_clips:
		_put(lo, key, ap, recipe.quat_clips[key][0], recipe.quat_clips[key][1])
	var hits := {}
	for key in ["slash", "punch"]:
		hits[key] = _blow(rig, lo.get_animation(key), "LowerArm.R", true)
	lo.set_meta("hit", hits)
	print("%s_anims.res err=%d, hits %s" % [id, ResourceSaver.save(lo, out + id + "_anims.res", ResourceSaver.FLAG_COMPRESS), hits])

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or not SETS.has(args[2]):
		push_error("usage: -- <library> <folder of the sets> <set id> [clips] [figure,figure...]; no recipe for that set")
		quit(1)
		return
	lib = args[0].trim_suffix("/") + "/"
	var id := args[2]
	out = args[1].trim_suffix("/") + "/" + id + "/"
	DirAccess.make_dir_recursive_absolute(out)
	var only: Array = []
	for w in args.slice(3):
		if w != "clips":
			only.append_array(w.split(","))
	var r: Dictionary = SETS[id]
	for name in r.get("made", {}):
		if only.is_empty() or name in only:
			_made_figure(name, r.made[name])
	for name in r.get("beast", {}):
		if only.is_empty() or name in only:
			callv("_beast_" + str(r.beast[name][0]), [name] + r.beast[name].slice(1))
	for name in r.get("alone", {}):
		if only.is_empty() or name in only:
			call("_fig_" + str(r.alone[name]), name)
	for name in r.get("quat", {}):
		if only.is_empty() or name in only:
			_quat_figure(name, r.quat[name])
	if "clips" in args:
		if r.has("people"):
			_people_clips()
		if r.has("quat_clips"):
			_quat_clips(id, r)
		for file in r.get("clips_of", {}):
			_animal_clips(file, r.clips_of[file][0], r.clips_of[file][1])
	quit()

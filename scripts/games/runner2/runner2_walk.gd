extends Control

## The Runner 2 on foot: the captain walks a place built in 3D from a small text map (runner2_levels.gd)
## with the owner's sci-fi kits (games/runner2/models, baked by tools/runner2_bake.gd): the ship's decks,
## a space port's concourse, and the fights aboard wrecks and stations.
## The stick (or WASD / arrows) walks; near something usable its chip lights up: A, Enter or a tap uses it
## (`used(id)`). In a fight (`fight` = true): hold A to shoot the nearest enemy in sight, B rolls clear
## (no damage while rolling), green packs heal; `fight_over(won, info)` ends it.
## Fights, plan step 4 (owner 2026-12-16): the gun is in the captain's hand (runner2_arms.gd: four guns,
## X or Q changes gun), Y or G throws a grenade, standing close behind a crate or barrel is cover (shots
## from its far side mostly miss), up to two of the crew fight beside the captain, and a story level
## has a boss (ENEMIES with "boss": a health bar of its own and a heavy shot it aims first: a thin red
## line, then the shot; roll or be in cover).
## Collision is the grid itself (walls and props block a cell): no physics bodies.
## The camera follows from above and behind, looking north; the near (south) walls are left out so
## nothing hides the captain.

signal used(id: String)
signal fight_over(won: bool, info: Dictionary)

const Space = preload("res://scripts/games/runner2/runner2_space.gd")
const Levels = preload("res://scripts/games/runner2/runner2_levels.gd")
const UI = preload("res://scripts/games/runner2/runner2_ui.gd")
const Arms = preload("res://scripts/games/runner2/runner2_arms.gd")
const SoundLib = preload("res://scripts/games/runner2/sound_lib.gd")
const MODELS := "res://games/runner2/models/"
const CELL := 4.0
const TALL := 1.75               # a Terran's height
const SPEED := 5.6
const SKINS := [Color(0.93, 0.74, 0.6), Color(0.8, 0.58, 0.42), Color(0.62, 0.43, 0.3), Color(0.42, 0.28, 0.2), Color(0.96, 0.8, 0.68)]
## Skin, hair and the head mark's colour for the races shown on a Terran-shaped body (see _race_head).
const RACE_LOOKS := {
	"kestrai": {"skin": Color(0.72, 0.8, 0.9), "hair": Color(0.95, 0.96, 1.0), "mark": Color(0.3, 0.6, 0.95)},
	"mycelari": {"skin": Color(0.8, 0.72, 0.85), "hair": Color(0.6, 0.45, 0.7), "mark": Color(0.72, 0.2, 0.5)},
	"verdanti": {"skin": Color(0.42, 0.34, 0.22), "hair": Color(0.25, 0.5, 0.2), "mark": Color(0.3, 0.65, 0.25)},
	"thalassi": {"skin": Color(0.3, 0.6, 0.8), "hair": Color(0.15, 0.35, 0.55), "mark": Color(0.2, 0.85, 0.8)},
	"ssaryn": {"skin": Color(0.55, 0.62, 0.25), "hair": Color(0.7, 0.55, 0.15), "mark": Color(0.95, 0.75, 0.25)},
	"ssaryn_ash": {"skin": Color(0.42, 0.4, 0.4), "hair": Color(0.3, 0.12, 0.1), "mark": Color(0.75, 0.2, 0.12)},
	"noctari": {"skin": Color(0.13, 0.1, 0.2), "hair": Color(0.05, 0.04, 0.1), "mark": Color(0.75, 0.5, 1.0)},
}
const OWN_ANIMS := ["Robot", "Alien", "Alien_Helmet"]
const REACH := 3.4               # how near "usable" is
const CAM_OFF := Vector3(0.0, 7.4, 9.6)
const CAM_AIM := Vector3(0.0, 1.0, -3.4)   # the camera looks a little ahead of the captain
const ENEMIES := {
	"robot": {"model": "Robot", "tall": 2.0, "hp": 46, "speed": 2.6, "range": 11.0, "dmg": 7, "cool": 1.3, "col": Color(1.0, 0.45, 0.2)},
	"drone": {"model": "Ess_Enemy_EyeDrone", "tall": 1.1, "hp": 26, "speed": 3.6, "range": 9.0, "dmg": 5, "cool": 0.9, "col": Color(1.0, 0.25, 0.3), "fly": 1.5},
	# a person with a gun: "race" dresses a Terran-shaped body (RACE_LOOKS) and it uses the people's walk
	"raider": {"model": "Soldier_Male", "race": "ssaryn_ash", "tall": 1.75, "hp": 50, "speed": 3.2, "range": 10.0, "dmg": 8, "cool": 1.2, "col": Color(1.0, 0.3, 0.15)},
	"alien": {"model": "Alien", "tall": 2.0, "hp": 60, "speed": 4.4, "range": 1.7, "dmg": 11, "cool": 0.9, "col": Color(0.5, 1.0, 0.3)},
	# the bosses, one per story level ("boss" = the name on its bar, "heavy" = its aimed shot's damage)
	"warden": {"model": "Ess_Enemy_QuadShell", "tall": 3.0, "hp": 300, "speed": 2.0, "range": 12.0, "dmg": 8, "cool": 1.0, "col": Color(1.0, 0.55, 0.15), "boss": "Dock Warden", "heavy": 22},
	"engine": {"model": "Ess_Enemy_Trilobite", "tall": 3.4, "hp": 380, "speed": 1.8, "range": 12.0, "dmg": 9, "cool": 0.9, "col": Color(0.2, 0.9, 1.0), "boss": "Audit Engine", "heavy": 24},
	"chief": {"model": "Soldier_Female", "race": "ssaryn_ash", "tall": 2.2, "hp": 420, "speed": 3.0, "range": 11.0, "dmg": 10, "cool": 0.9, "col": Color(1.0, 0.25, 0.1), "boss": "Raider Chief", "heavy": 26},
	"prime": {"model": "Robot", "tall": 3.3, "hp": 520, "speed": 2.2, "range": 13.0, "dmg": 10, "cool": 0.9, "col": Color(0.8, 0.4, 1.0), "boss": "Sentinel Prime", "heavy": 28},
}
const COVER_NEAR := 4.2          # how close to a crate counts as being behind it
const COVER_HIT := 0.15          # an enemy's chance to hit the captain in cover (0.62 in the open)

var game: Control
var engine = null
var pad: Control = null
var level: Dictionary = Levels.SHIP
var fight := false
var gun := 12.0                  # the sidearm's damage per shot (the other guns scale with it)
var weapons: Array = ["pistol"]  # guns carried (runner2_arms.gd ids)
var weapon := "pistol"           # the one in hand
var grenades := 0
var allies_info: Array = []      # crew who fight beside the captain: {name, race, model} (two at most)
var hp := 100.0
var hp_max := 100.0
var paused := false              # a page is open over the walk
var sector := "cradle_reach"
var hero_model := "Soldier_Male"
var uniform := Color(0, 0, 0, 0)   # a faction's uniform: the captain's clothes take this colour (alpha 0 = none)

var _vp: SubViewport
var _root: Node3D
var _cam: Camera3D
var _map: Array = []
var _blocked := {}               # Vector2i -> true
var _hero: Node3D
var _hero_anim: AnimationPlayer
var _hero_now := ""
var _pos := Vector3.ZERO
var _yaw := 0.0
var _uses: Array = []            # {id, pos, chip}
var _near := -1
var _walkers: Array = []         # {node, anim, pos, goal, wait}
var _foes: Array = []
var _packs: Array = []           # {node, pos}
var _beams: Array = []           # {mi, t}
var _fire_cd := 0.0
var _roll := 0.0
var _roll_dir := Vector3.ZERO
var _hurt := 0.0
var _shake := 0.0                # camera shake left (a hit, a blast); none with Reduce motion on
var _pops: Array = []            # floating numbers: {pos, text, col, t}
var _step_cd := 0.0              # until the next footstep sound
var _bark: Dictionary = {}       # a local saying something as the captain walks by: {node, text, t}
var _bark_cd := 5.0
var _bark_last := -1
var _goal_id := ""               # the sign the current job needs (game.goal_use())
var _goal_cd := 0
var _calm := false               # Reduce motion (Settings): no shake
var _done := false
var _t := 0.0
var _chips: Control
var _kills := 0
var _lamps: Array = []
var _world: Node3D = null
var _walls: Array = []            # [node, z]: walls nearer the camera than the captain are hidden
var _signs := {}
var _gun_node: Node3D = null      # the model in the captain's hand
var _cover_at := {}               # Vector2i -> true: cells whose prop is cover in a fight
var _cover := false               # the captain is covered from at least one enemy that sees them
var _cover_cd := 0.0
var _allies: Array = []           # {node, anim, pos, cd, side}
var _nades: Array = []            # grenades in the air: {node, a, b, t}
var _boss = null                  # the level's boss (its _foes entry)
var _swap_cd := 0.0
var _nade_cd := 0.0
var _nade_best := 0               # most enemies one grenade downed in this fight
static var _anims: AnimationLibrary = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var settings := get_node_or_null("/root/Settings")
	_calm = settings != null and bool(settings.get("reduce_motion"))
	_vp = Space.viewport(self)
	_root = Node3D.new()
	_vp.add_child(_root)
	var we := Space.environment(sector)
	var dark: bool = level.get("dark", false)
	we.environment.ambient_light_color = Color(level.glow).lerp(Color(0.75, 0.82, 1.0), 0.65)
	we.environment.ambient_light_energy = 0.42 if dark else 0.62
	we.environment.glow_intensity = 0.9
	we.environment.glow_bloom = 0.12
	we.environment.adjustment_enabled = true
	we.environment.adjustment_contrast = 1.08
	we.environment.adjustment_saturation = 1.12
	_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 28, 0)
	sun.light_energy = 0.4 if dark else 0.7
	sun.light_color = level.get("sun", Color(1.0, 0.96, 0.9))
	sun.shadow_enabled = not Space._old_adreno()
	sun.directional_shadow_max_distance = 60.0
	_root.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.far = 400.0
	_root.add_child(_cam)
	_chips = Control.new()
	_chips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	_build()
	_backdrop()
	_cam.position = _pos + CAM_OFF
	_cam.look_at(_pos + CAM_AIM)
	var hud := _Hud.new()
	hud.view = self
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	# arriving: the picture fades up from black
	var fade := ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.45)
	tw.tween_callback(fade.queue_free)

# ================================================================ models

const POP_SECS := 0.8               # a floating number's life
const SIGN_FAR := Color("e4f4ff")
const SIGN_NEAR := Color("ffd76a")
static var _floor_mats := {}     # a kit floor material -> its copy without mipmaps

static func has_models() -> bool:
	return ResourceLoader.exists(MODELS + "folk_anims.res")

static func _inst(name: String) -> Node3D:
	var path := MODELS + name + ".scn"
	if not ResourceLoader.exists(path):
		return null
	return (load(path) as PackedScene).instantiate() as Node3D

## A kit model fitted to `size` metres (its longest ground side, or its height with `tall`), standing on
## y = 0 and centred. A missing model becomes a plain box, so a place is never empty.
static func fit(name: String, size: float, tall: bool = false, flat: bool = false) -> Node3D:
	var holder := Node3D.new()
	var n := _inst(name)
	if n == null:
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(size, 0.1 if flat else size * 0.6, size) * (1.0 if flat else 0.6)
		mi.mesh = bx
		mi.position.y = bx.size.y / 2.0 - (bx.size.y if flat else 0.0)
		mi.material_override = Space._metal(Color(0.32, 0.36, 0.42))
		holder.add_child(mi)
		return holder
	var box: AABB = n.get_meta("aabb", AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE))
	var c := box.get_center()
	if flat:
		# a floor tile: stretched to the cell, its top at y = 0
		var kx := size / maxf(box.size.x, 0.01)
		var kz := size / maxf(box.size.z, 0.01)
		n.scale = Vector3(kx, (kx + kz) * 0.5, kz)
		n.position = Vector3(-c.x * kx, -box.end.y * n.scale.y, -c.z * kz)
		# The tile's picture is one strip of a shared trim sheet: far from the camera the small copies of
		# that sheet (mipmaps) mix in the strips next to it, which drew thin red and teal lines along
		# every row of tiles. The floor reads the full-size picture only.
		for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			for si in (mesh.get_surface_count() if mesh != null else 0):
				var m := mesh.surface_get_material(si) as BaseMaterial3D
				if m == null:
					continue
				if not _floor_mats.has(m):
					var fm := m.duplicate() as BaseMaterial3D
					fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
					_floor_mats[m] = fm
				(mi as MeshInstance3D).set_surface_override_material(si, _floor_mats[m])
		holder.add_child(n)
		return holder
	var k := size / maxf(box.size.y if tall else maxf(box.size.x, box.size.z), 0.01)
	n.scale = Vector3.ONE * k
	n.position = Vector3(-c.x, -box.position.y, -c.z) * k
	holder.add_child(n)
	return holder

## A wall piece as the kit made it: 4 m long, standing on the WEST edge of a cell centred on the origin,
## its face turned east into the room. Turn the holder about Y for the other edges.
static func wall(name: String) -> Node3D:
	var holder := Node3D.new()
	var n := _inst(name)
	if n == null:
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.3, 3.0, CELL)
		mi.mesh = bx
		mi.position = Vector3(-CELL / 2.0 - 0.15, 1.5, 0)
		mi.material_override = Space._metal(Color(0.26, 0.3, 0.36))
		holder.add_child(mi)
		return holder
	holder.add_child(n)
	return holder

## A Terran: the model at human height with the shared animations. Returns [node, AnimationPlayer].
static func person(model: String, tall: float = TALL, race: String = "terran") -> Array:
	# the two races that have a body of their own in the kits
	if race == "synthari":
		model = "Robot"
	elif race == "sskarn":
		model = "Alien_Helmet"
	var holder := fit(model, tall, true)
	var ap: AnimationPlayer = null
	if model in OWN_ANIMS:
		# a robot or an alien: its own skeleton, its own idle
		ap = holder.find_child("AnimationPlayer", true, false)
		if ap != null:
			for a in ap.get_animation_list():
				if String(a).to_lower().contains("idle"):
					ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
					ap.play(a)
					break
		return [holder, ap]
	# the pack's people all come with one near-black skin: give each model a skin tone of its own
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for si in (mesh.get_surface_count() if mesh != null else 0):
			var m := mesh.surface_get_material(si) as BaseMaterial3D
			var look: Dictionary = RACE_LOOKS.get(race, {})
			if m != null and m.resource_name == "Hair" and look.has("hair"):
				var hair := m.duplicate() as BaseMaterial3D
				hair.albedo_color = look.hair
				(mi as MeshInstance3D).set_surface_override_material(si, hair)
			if m != null and m.resource_name == "Skin" and (m.albedo_color.v < 0.25 or look.has("skin")):
				var skin := m.duplicate() as BaseMaterial3D
				skin.albedo_color = look.get("skin", SKINS[absi(hash(model)) % SKINS.size()])
				skin.roughness = 0.75
				(mi as MeshInstance3D).set_surface_override_material(si, skin)
	if RACE_LOOKS.has(race):
		_race_head(holder, race)
	if holder.get_child_count() > 0 and holder.get_child(0).find_child("Skeleton3D", true, false) != null:
		if _anims == null and ResourceLoader.exists(MODELS + "folk_anims.res"):
			_anims = load(MODELS + "folk_anims.res")
		if _anims != null:
			ap = AnimationPlayer.new()
			holder.get_child(0).add_child(ap)
			ap.add_animation_library("", _anims)
			ap.playback_default_blend_time = 0.14
			ap.play("idle")
	return [holder, ap]

## A gun model in somebody's right fist (`holder` = what person() returned). `length` in metres.
## Returns the gun's node (null when the body has no fist bone or the model is missing).
static func hold_gun(holder: Node3D, model: String, length: float) -> Node3D:
	var sk: Skeleton3D = holder.find_child("Skeleton3D", true, false)
	var g := _inst(model)
	if sk == null or sk.find_bone("Fist.R") < 0 or g == null:
		return null
	var at := BoneAttachment3D.new()
	at.bone_name = "Fist.R"
	sk.add_child(at)
	var box: AABB = g.get_meta("aabb", AABB(Vector3(-0.4, -0.1, -0.05), Vector3(0.5, 0.3, 0.1)))
	# the kit's guns point along -X with the grip at the origin; a fist bone's +Y runs out along the hand.
	# The body is scaled to a person's height, so the length is divided by that scale.
	var body: Node3D = holder.get_child(0)
	var k := (length / maxf(body.scale.y, 0.01)) / maxf(box.size.x, 0.01)
	g.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)).scaled(Vector3.ONE * k), Vector3(0, 0.22, 0.05))
	at.add_child(g)
	return at

## A fish tank, built here: a dark base, see-through glass and water, and an alien fish that
## swims from end to end (a looping tween on this view, so it stops with it).
func _tank() -> Node3D:
	var root := Node3D.new()
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.4, 0.7, 1.1)
	base.mesh = bm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.14, 0.18)
	dark.metallic = 0.6
	dark.roughness = 0.4
	base.material_override = dark
	base.position.y = 0.35
	root.add_child(base)
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(2.3, 1.2, 1.0)
	glass.mesh = gm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.2, 0.75, 0.85, 0.32)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.emission_enabled = true
	wm.emission = Color(0.1, 0.5, 0.6)
	wm.emission_energy_multiplier = 0.5
	glass.material_override = wm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position.y = 1.3
	root.add_child(glass)
	if has_models():
		var fish := fit("Fish", 0.55, true)
		var fap: AnimationPlayer = fish.find_child("AnimationPlayer", true, false)
		if fap != null and fap.has_animation("Walk"):
			fap.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
			fap.play("Walk")
		fish.position = Vector3(-0.7, 0.95, 0)
		fish.rotation.y = PI * 0.5
		root.add_child(fish)
		var tw := create_tween().set_loops()
		tw.tween_property(fish, "position:x", 0.7, 3.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(fish, "rotation:y", -PI * 0.5, 0.5)
		tw.tween_property(fish, "position:x", -0.7, 3.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(fish, "rotation:y", PI * 0.5, 0.5)
	return root

## A uniform: everything a person wears takes the colour (skin, hair and eyes stay their own).
static func dress(holder: Node3D, col: Color) -> void:
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if (mi as Node).get_parent() is BoneAttachment3D:
			continue      # the gun in the hand
		for si in (mesh.get_surface_count() if mesh != null else 0):
			var m := mesh.surface_get_material(si) as BaseMaterial3D
			if m == null or m.resource_name in ["Skin", "Hair", "Eyes", "Eye", "Teeth", "Mouth"]:
				continue
			var cloth := m.duplicate() as BaseMaterial3D
			cloth.albedo_color = m.albedo_color.lerp(col, 0.6)
			(mi as MeshInstance3D).set_surface_override_material(si, cloth)

## What marks a race on a Terran-shaped body, built here and fixed to the head bone (owner 2026-12-15:
## "what can we do about the other races?"): skin and hair colour in RACE_LOOKS, and
##   kestrai  beak + feather crest      mycelari  a mushroom cap      verdanti  a crown of leaves
##   thalassi  ear fins + a head fin    ssaryn / ssaryn_ash  horns + snout      noctari  glowing eyes
## Sizes are in the model's own units (a head is about 1.1 across, its bone sits at the neck).
static func _race_head(holder: Node3D, race: String) -> void:
	var sk: Skeleton3D = holder.find_child("Skeleton3D", true, false)
	if sk == null or sk.find_bone("Head") < 0:
		return
	var at := BoneAttachment3D.new()
	at.bone_name = "Head"
	sk.add_child(at)
	var look: Dictionary = RACE_LOOKS[race]
	var col: Color = look.get("mark", Color.WHITE)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.8
	var parts := []   # [mesh, position, rotation degrees, material]
	match race:
		"kestrai":
			var beak := CylinderMesh.new()
			beak.top_radius = 0.0
			beak.bottom_radius = 0.2
			beak.height = 0.6
			var bm := mat.duplicate() as StandardMaterial3D
			bm.albedo_color = Color(1.0, 0.7, 0.2)
			parts.append([beak, Vector3(0, 0.45, 0.72), Vector3(90, 0, 0), bm])
			for i in 3:
				var f := BoxMesh.new()
				f.size = Vector3(0.1, 0.75 - 0.12 * i, 0.34)
				parts.append([f, Vector3(0, 1.3 - 0.05 * i, 0.1 - 0.32 * i), Vector3(-25 - 22 * i, 0, 0), mat])
		"mycelari":
			var cap := SphereMesh.new()
			cap.radius = 1.0
			cap.height = 0.9
			cap.is_hemisphere = true
			parts.append([cap, Vector3(0, 0.95, 0), Vector3.ZERO, mat])
			var dot := mat.duplicate() as StandardMaterial3D
			dot.albedo_color = Color(0.95, 0.92, 0.8)
			for a in 5:
				var d := SphereMesh.new()
				d.radius = 0.14
				d.height = 0.12
				var ang := a * TAU / 5.0
				parts.append([d, Vector3(cos(ang) * 0.6, 1.25, sin(ang) * 0.6), Vector3.ZERO, dot])
		"verdanti":
			for a in 6:
				var leaf := PrismMesh.new()
				leaf.size = Vector3(0.36, 0.8, 0.06)
				var ang := a * TAU / 6.0
				parts.append([leaf, Vector3(cos(ang) * 0.42, 1.3, sin(ang) * 0.42), Vector3(cos(ang) * -28.0 * 0 + 20.0 * sin(ang), rad_to_deg(-ang) + 90.0, -20.0 * cos(ang)), mat])
		"thalassi":
			for sx in [-1.0, 1.0]:
				var fin := PrismMesh.new()
				fin.size = Vector3(0.6, 0.7, 0.05)
				parts.append([fin, Vector3(sx * 0.72, 0.6, -0.05), Vector3(0, 0, -sx * 70.0), mat])
			var top := PrismMesh.new()
			top.size = Vector3(0.9, 0.55, 0.06)
			parts.append([top, Vector3(0, 1.3, -0.1), Vector3(0, 90, 0), mat])
		"ssaryn", "ssaryn_ash":
			for sx in [-1.0, 1.0]:
				var horn := CylinderMesh.new()
				horn.top_radius = 0.0
				horn.bottom_radius = 0.13
				horn.height = 0.7
				parts.append([horn, Vector3(sx * 0.35, 1.3, -0.2), Vector3(-30, 0, -sx * 18.0), mat])
			var snout := BoxMesh.new()
			snout.size = Vector3(0.5, 0.32, 0.4)
			var sm := mat.duplicate() as StandardMaterial3D
			sm.albedo_color = look.skin
			parts.append([snout, Vector3(0, 0.36, 0.62), Vector3.ZERO, sm])
		"noctari":
			var glow := Space.glow_mat(col, 3.0, false)
			for sx in [-1.0, 1.0]:
				var eye := SphereMesh.new()
				eye.radius = 0.11
				eye.height = 0.22
				parts.append([eye, Vector3(sx * 0.25, 0.6, 0.56), Vector3.ZERO, glow])
	for part in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.position = part[1]
		mi.rotation_degrees = part[2]
		mi.material_override = part[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		at.add_child(mi)

static func _play(ap: AnimationPlayer, anim: String, speed: float = 1.0) -> void:
	if ap == null or not ap.has_animation(anim):
		return
	if ap.current_animation != anim:
		ap.play(anim)
	ap.speed_scale = speed

# ================================================================ building the place

func _cell_pos(x: int, y: int) -> Vector3:
	return Vector3((x + 0.5) * CELL, 0.0, (y + 0.5) * CELL)

func _ch(x: int, y: int) -> String:
	if y < 0 or y >= _map.size() or x < 0 or x >= String(_map[y]).length():
		return "#"
	return String(_map[y])[x]

func _open(x: int, y: int) -> bool:
	return _ch(x, y) != "#"

func _lamp(at: Vector3, col: Color, rng: float = 9.0, energy: float = 2.2) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.position = at
	l.shadow_enabled = false
	_root.add_child(l)
	_lamps.append([l, energy, randf() * TAU])

func _build() -> void:
	_map = level.map
	if level.has("flood"):
		# standing water over the whole floor (Sunken Orbital): one see-through sheet
		var rows: int = _map.size()
		var cols: int = String(_map[0]).length()
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(cols * CELL, rows * CELL)
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.1, 0.45, 0.6, 0.5)
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.roughness = 0.08
		wm.metallic = 0.3
		var water := MeshInstance3D.new()
		water.mesh = sheet
		water.material_override = wm
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.position = (_cell_pos(0, 0) + _cell_pos(cols - 1, rows - 1)) * 0.5 + Vector3(0, float(level.flood), 0)
		_root.add_child(water)
	var legend: Dictionary = level.legend
	var walls: Array = level.walls
	var wi := 0
	for y in _map.size():
		for x in String(_map[y]).length():
			var ch := _ch(x, y)
			if ch == "#":
				continue
			var at := _cell_pos(x, y)
			var fl := fit(str(level.floor), CELL, false, true)
			fl.position = at
			_root.add_child(fl)
			# walls on the far and side edges (the near edge stays open for the camera)
			for edge in [[0, -1, -PI / 2.0], [-1, 0, 0.0], [1, 0, PI]]:
				if not _open(x + int(edge[0]), y + int(edge[1])):
					var w := wall(str(walls[wi % walls.size()]))
					wi += 1
					w.position = at
					w.rotation.y = float(edge[2])
					_root.add_child(w)
					_walls.append([w, at.z - (CELL * 0.5 if int(edge[1]) != 0 else 0.0)])
			if ch == "@":
				_pos = at
			elif legend.has(ch):
				_place(ch, legend[ch], at, Vector2i(x, y))
	# a soft lamp every few cells so no corner is black
	for y in range(1, _map.size(), 3):
		for x in range(2, String(_map[y]).length(), 4):
			if _open(x, y):
				_lamp(_cell_pos(x, y) + Vector3(0, 3.4, 0), Color(level.glow), 11.0, float(level.get("lamp", 1.1 if level.get("dark", false) else 1.6)))
	var p := person(hero_model)
	_hero = p[0]
	_hero_anim = p[1]
	if uniform.a > 0.0:
		dress(_hero, uniform)
	_hero.position = _pos
	_root.add_child(_hero)
	if not fight:
		_add_walkers()
	else:
		if not weapons.has(weapon):
			weapon = "pistol"
		_show_gun()
		_add_allies()

func _place(ch: String, d: Dictionary, at: Vector3, cell: Vector2i) -> void:
	if d.has("enemy"):
		if fight:
			_add_foe(str(d.enemy), at)
		return
	if d.has("need") and not _has_service(str(d.need)):
		return
	var node: Node3D
	if str(d.get("prop", "")) == "@ship":
		node = Node3D.new()
		var ship: Node3D = Space.player_ship(engine) if engine != null else Space.ship("Striker", 4.0)
		ship.scale = Vector3.ONE * (float(d.size) / 4.0)
		ship.position.y = 2.6
		ship.rotation.y = PI
		node.add_child(ship)
		for dx in [-1, 0, 1]:
			_blocked[cell + Vector2i(dx, 0)] = true
	elif not d.has("prop"):
		node = Node3D.new()   # somebody's post: nothing but the person
	elif str(d.prop) == "@bunk":
		node = _bunk(not _open(cell.x - 1, cell.y) or not _open(cell.x + 1, cell.y))
	elif str(d.prop) == "@tank":
		node = _tank()
	else:
		node = fit(str(d.prop), float(d.size), d.get("tall", false))
	node.position = at
	node.rotation.y = deg_to_rad(float(d.get("turn", 0.0)))
	_root.add_child(node)
	# a living prop (the cat): its own idle, looping
	var pap: AnimationPlayer = node.find_child("AnimationPlayer", true, false) if d.has("prop") and not str(d.prop).begins_with("@") else null
	if pap != null and pap.has_animation("Idle"):
		pap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		pap.play("Idle")
	if d.get("block", true):
		_blocked[cell] = true
		if fight and d.has("prop") and not d.has("npc"):
			_cover_at[cell] = true
	if d.has("sign") and not _signs.has(d.sign):
		# the room's name, once, over the first thing that carries it
		_signs[d.sign] = true
		var lb := Label3D.new()
		lb.text = UI.tr_s(str(d.sign)).to_upper()
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.font_size = 56
		lb.pixel_size = 0.008
		lb.outline_size = 14
		lb.modulate = Color(level.glow).lerp(Color.WHITE, 0.6)
		lb.outline_modulate = Color(0.02, 0.05, 0.1, 0.9)
		lb.position = at + Vector3(0, 3.3, 0)
		_root.add_child(lb)
	if d.has("light"):
		_lamp(at + Vector3(0, 2.6, 0.6), d.light, 8.0, 2.6)
	if d.has("pickup"):
		_packs.append({"node": node, "pos": at})
		return
	if d.has("npc") and (not fight or d.get("still", false)):
		var p := person(str(d.npc), TALL, str(d.get("race", level.get("race", "terran"))))
		var who: Node3D = p[0]
		# the keeper stands on the open side of the counter, facing the room
		var side := Vector3(0, 0, 1.9)
		if not d.has("prop"):
			side = Vector3.ZERO
		elif not _open(cell.x, cell.y + 1) or absf(float(d.get("turn", 0.0))) > 1.0:
			side = Vector3(1.9 if float(d.get("turn", 0.0)) > 0.0 else -1.9, 0, 0.6)
		who.position = at + side
		who.rotation.y = atan2(-side.x, -side.z) + PI if side != Vector3.ZERO else 0.0
		_root.add_child(who)
	if d.has("use"):
		var id := str(d.use)
		var info: Array = Levels.USES.get(id, ["•", id])
		var chip := Button.new()
		chip.text = "%s  %s" % [info[0], str(d.label) if str(d.get("label", "")) != "" else UI.tr_s(str(info[1]))]
		chip.focus_mode = Control.FOCUS_NONE
		chip.add_theme_font_size_override("font_size", 22)
		chip.custom_minimum_size = Vector2(0, 52)
		# a sign is bare words (§19f): pale with a heavy dark edge so it reads over light walls too;
		# the one in reach turns gold (_update_chips)
		UI.style(chip, UI.c("accent"))
		chip.add_theme_color_override("font_color", SIGN_FAR)
		chip.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.07, 0.95))
		chip.add_theme_constant_override("outline_size", 9)
		chip.pressed.connect(_chip_pressed.bind(_uses.size()))
		_chips.add_child(chip)
		_uses.append({"id": id, "pos": at, "chip": chip})

## A two-high bunk, made here (the kits have no bed): frame, two mattresses, pillows, a blanket each.
func _bunk(along_wall: bool) -> Node3D:
	var n := Node3D.new()
	var frame := Space._metal(Color(0.3, 0.34, 0.4))
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.86, 0.88, 0.92)
	cloth.roughness = 0.95
	var rug := StandardMaterial3D.new()
	rug.albedo_color = Color(0.22, 0.42, 0.62)
	rug.roughness = 0.95
	var parts := []
	for lv in 2:
		var y := 0.45 + lv * 1.15
		parts.append([Vector3(1.0, 0.1, 2.1), Vector3(0, y, 0), frame])
		parts.append([Vector3(0.9, 0.16, 2.0), Vector3(0, y + 0.13, 0), cloth])
		parts.append([Vector3(0.92, 0.18, 1.2), Vector3(0, y + 0.15, 0.38), rug])
		parts.append([Vector3(0.6, 0.14, 0.4), Vector3(0, y + 0.26, -0.72), cloth])
	for sx in [-0.5, 0.5]:
		for sz in [-1.05, 1.05]:
			parts.append([Vector3(0.08, 2.1, 0.08), Vector3(sx, 1.05, sz), frame])
	for part in parts:
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = part[0]
		mi.mesh = bx
		mi.position = part[1]
		mi.material_override = part[2]
		n.add_child(mi)
	if not along_wall:
		n.rotation.y = PI / 2.0
	return n

func _has_service(s: String) -> bool:
	if engine == null:
		return true
	if s == "_crew":
		return game != null and game.has_method("crew_here") and game.crew_here()
	if s == "front":
		return engine.has_service("front") and engine.flags.has("black_market")
	return engine.has_service(s)

func _add_walkers() -> void:
	if not level.get("port", false):
		return
	# a port has people in it: their murmur, low under the music
	SoundLib.loop(self, "ambient/crowd_chatter", -24.0)
	var models: Array = level.get("crowd", ["Casual_Male"])
	for i in int(level.get("folk", 4)):
		var model := str(models[i % models.size()])
		var at := _random_floor()
		var w := {"pos": at, "goal": at, "wait": randf() * 3.0, "walk": "walk", "idle": "idle"}
		if model in OWN_ANIMS:
			# a robot or an alien: its own skeleton and animation names
			var node := fit(model, 1.75, true)
			var ap: AnimationPlayer = node.find_child("AnimationPlayer", true, false)
			w.walk = ""
			w.idle = ""
			if ap != null:
				for a in ap.get_animation_list():
					var low := String(a).to_lower()
					if w.walk == "" and low.contains("walk"):
						w.walk = a
					if w.idle == "" and low.contains("idle"):
						w.idle = a
				for a in [w.walk, w.idle]:
					if a != "":
						ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
			w.node = node
			w.anim = ap
		else:
			var p := person(model, TALL, str(level.get("race", "terran")) if i % 3 != 2 else "terran")
			w.node = p[0]
			w.anim = p[1]
		(w.node as Node3D).position = at
		_root.add_child(w.node)
		_walkers.append(w)

## The world this port belongs to, huge and low in the sky beyond the far wall.
func _backdrop() -> void:
	var view := str(level.get("view", ""))
	if view == "" or not Space.PLANETS.has(view):
		return
	var wide := float(String(_map[0]).length()) * CELL
	var ball := Space.planet(view, 170.0, float(level.get("seed", 1.0)))
	ball.position = Vector3(wide * 0.5 + 60.0, -95.0, -330.0)
	_root.add_child(ball)
	_world = ball

func _random_floor() -> Vector3:
	for i in 40:
		var y := randi() % _map.size()
		var x := randi() % String(_map[y]).length()
		if _open(x, y) and not _blocked.has(Vector2i(x, y)):
			return _cell_pos(x, y)
	return _pos

# ================================================================ moving

func _free_at(p: Vector3, r: float = 0.55) -> bool:
	for o in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		var c := Vector2i(int(floor((p.x + o.x) / CELL)), int(floor((p.z + o.y) / CELL)))
		if not _open(c.x, c.y) or _blocked.has(c):
			return false
	return true

func _slide(from: Vector3, step: Vector3, r: float = 0.55) -> Vector3:
	var to := from + step
	if _free_at(to, r):
		return to
	if _free_at(from + Vector3(step.x, 0, 0), r):
		return from + Vector3(step.x, 0, 0)
	if _free_at(from + Vector3(0, 0, step.z), r):
		return from + Vector3(0, 0, step.z)
	return from

func _sight(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 1.0) + 1
	for i in range(1, n):
		var p := a.lerp(b, float(i) / float(n))
		if not _open(int(floor(p.x / CELL)), int(floor(p.z / CELL))):
			return false
	return true

func _stick() -> Vector2:
	if pad != null and is_instance_valid(pad) and pad.visible:
		var v: Vector2 = pad.get_vector("move")
		if v.length() > 0.05:
			return v
	var k := Vector2.ZERO
	if InputMap.has_action("pad_move_left"):
		k = Input.get_vector("pad_move_left", "pad_move_right", "pad_move_up", "pad_move_down")
	if k.length() < 0.05:
		k = Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	return k.limit_length(1.0)

func _fire_held() -> bool:
	if pad != null and is_instance_valid(pad) and pad.visible and pad.is_down("a"):
		return true
	if InputMap.has_action("pad_a") and Input.is_action_pressed("pad_a"):
		return true
	return Input.is_key_pressed(KEY_SPACE)

func _process(dt: float) -> void:
	if paused or _done and not fight:
		return
	_t += dt
	for l in _lamps:
		(l[0] as OmniLight3D).light_energy = float(l[1]) * (0.92 + 0.08 * sin(_t * 2.3 + float(l[2])))
	var move := _stick() if hp > 0.0 else Vector2.ZERO
	var step := Vector3(move.x, 0, move.y) * SPEED * dt
	if _roll > 0.0:
		_roll -= dt
		step = _roll_dir * SPEED * 2.3 * dt
	if step.length() > 0.0005:
		_pos = _slide(_pos, step)
		_yaw = lerp_angle(_yaw, atan2(step.x, step.z), clampf(dt * 14.0, 0.0, 1.0))
	_hero.position = _pos
	_hero.rotation.y = _yaw
	var anim := "idle"
	if hp <= 0.0:
		anim = "death"
	elif _roll > 0.0:
		anim = "roll"
	elif move.length() > 0.1:
		anim = "run"
	if fight and hp > 0.0:
		_fight_tick(dt, move.length() > 0.1)
		if _fire_held() and _roll <= 0.0 and move.length() <= 0.1:
			anim = "shoot"
	if anim != _hero_now:
		_hero_now = anim
		_play(_hero_anim, anim, 1.25 if anim == "run" else 1.0)
	for w in _walkers:
		_walker_tick(w, dt)
	_bark_tick(dt)
	if _world != null:
		_world.rotate_y(dt * 0.01)
	for w in _walls:
		(w[0] as Node3D).visible = float(w[1]) < _pos.z + 1.0
	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b.t -= dt
		(b.mi as MeshInstance3D).transparency = clampf(1.0 - float(b.t) / 0.12, 0.0, 1.0)
		if float(b.t) <= 0.0:
			(b.mi as Node).queue_free()
			_beams.remove_at(i)
	_hurt = maxf(0.0, _hurt - dt)
	# footsteps: one every stride while the captain walks (quiet, under the music)
	_step_cd -= dt
	if move.length() > 0.1 and _roll <= 0.0 and _step_cd <= 0.0:
		_step_cd = 0.31
		SoundLib.play(self, "impact/footstep_concrete", -15.0)
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i].t = float(_pops[i].t) + dt
		if float(_pops[i].t) > POP_SECS:
			_pops.remove_at(i)
	var want := _pos + CAM_OFF
	_cam.position = _cam.position.lerp(want, clampf(dt * 6.0, 0.0, 1.0))
	_cam.look_at(_cam.position - CAM_OFF + CAM_AIM)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 1.6)
		_cam.h_offset = (randf() - 0.5) * _shake * 0.5
		_cam.v_offset = (randf() - 0.5) * _shake * 0.5
		if _shake <= 0.0:
			_cam.h_offset = 0.0
			_cam.v_offset = 0.0
	_update_chips()

## Port life: now and then a local the captain walks past says a line (words over their head, no
## tap, nothing to read through). One in four is worth hearing: a price, the heat, the job board.
const BARKS := ["Mind the loaders.", "Docking fees went up again.", "You fly that thing yourself?",
	"Quiet day. I'll take it.", "Heard a ship went dark past the belt.", "Never trust a clean cargo scan.",
	"Nice ship. Is it paid off?", "Keep moving, captain."]
const BARK_SECS := 3.6

func _bark_line() -> String:
	if engine != null and randf() < 0.3:
		if engine.heat_of() > 40.0:
			return UI.tr_s("Patrols were asking about a ship like yours.")
		var tip: Array = engine.best_trade(true)
		if tip.size() == 3 and int(tip[2]) > 0:
			return UI.tr_s("Word is %s pays well for %s.") % [UI.world_name(str(tip[1])), UI.good_name(str(tip[0]))]
		return UI.tr_s("If you're hauling, the job board has work.")
	var i := randi() % BARKS.size()
	if i == _bark_last:
		i = (i + 1) % BARKS.size()
	_bark_last = i
	return UI.tr_s(BARKS[i])

func _bark_tick(dt: float) -> void:
	if not _bark.is_empty():
		_bark.t = float(_bark.t) + dt
		if float(_bark.t) > BARK_SECS or fight or not is_instance_valid(_bark.node):
			_bark = {}
		return
	if fight or _walkers.is_empty():
		return
	_bark_cd -= dt
	if _bark_cd > 0.0:
		return
	for w in _walkers:
		if (w.node as Node3D).position.distance_to(_pos) < 4.5:
			_bark = {"node": w.node, "text": _bark_line(), "t": 0.0}
			_bark_cd = 11.0 + randf() * 8.0
			return

func _walker_tick(w: Dictionary, dt: float) -> void:
	var node: Node3D = w.node
	if float(w.wait) > 0.0:
		w.wait = float(w.wait) - dt
		if str(w.idle) != "":
			_play(w.anim, str(w.idle))
		if float(w.wait) <= 0.0:
			w.goal = _random_floor()
		return
	var to: Vector3 = (w.goal as Vector3) - (w.pos as Vector3)
	if to.length() < 0.4:
		w.wait = 1.5 + randf() * 4.0
		return
	var step := to.normalized() * 1.7 * dt
	var np := _slide(w.pos, step, 0.4)
	if np.distance_to(w.pos) < step.length() * 0.3:
		w.wait = 0.6 + randf()
	w.pos = np
	node.position = np
	node.rotation.y = lerp_angle(node.rotation.y, atan2(step.x, step.z), clampf(dt * 8.0, 0.0, 1.0))
	if str(w.walk) != "":
		_play(w.anim, str(w.walk))

# ================================================================ using things

func _update_chips() -> void:
	_goal_cd -= 1
	if _goal_cd <= 0:
		_goal_cd = 30          # twice a second is plenty
		_goal_id = str(game.goal_use()) if game != null and game.has_method("goal_use") else ""
	_near = -1
	var best := REACH
	for i in _uses.size():
		var d: float = (_uses[i].pos as Vector3).distance_to(_pos)
		if d < best:
			best = d
			_near = i
	for i in _uses.size():
		var u: Dictionary = _uses[i]
		var chip: Button = u.chip
		var p: Vector3 = (u.pos as Vector3) + Vector3(0, 3.1, 0)
		if _cam.is_position_behind(p) or fight:
			chip.visible = false
			continue
		chip.visible = true
		var on := i == _near
		# the sign the current job needs: a star in front and gold from afar
		var want: bool = str(u.id) == _goal_id
		if chip.get_meta("want", false) != want:
			chip.set_meta("want", want)
			chip.text = ("★ " + chip.text) if want else chip.text.trim_prefix("★ ")
			chip.set_meta("lit", not on)
		if chip.get_meta("lit", false) != on:
			chip.set_meta("lit", on)
			chip.add_theme_color_override("font_color", SIGN_NEAR if on or want else SIGN_FAR)
		chip.scale = Vector2.ONE * (1.12 + 0.04 * sin(_t * 5.0) if on else 0.86)
		chip.pivot_offset = chip.size / 2.0
		var s := _cam.unproject_position(p)
		if (s.x < 40.0 or s.x > size.x - 40.0 or s.y < 40.0 or s.y > size.y - 20.0) and not want:
			chip.visible = false          # off the picture: no sign stuck to the screen's edge
			continue                      # (the job's own sign does stay at the edge: it shows the way)
		chip.position = (s - chip.size / 2.0).clamp(Vector2(8, 100), size - chip.size - Vector2(8, 112))   # above the pause / menu buttons
		chip.z_index = 1 if on else 0

func near_id() -> String:
	return str(_uses[_near].id) if _near >= 0 and not fight else ""

func near_name() -> String:
	var id := near_id()
	return UI.tr_s(str(Levels.USES.get(id, ["", ""])[1])) if id != "" else ""

func use_near() -> void:
	if _near >= 0 and not fight and not paused:
		used.emit(str(_uses[_near].id))

func _chip_pressed(i: int) -> void:
	if paused or fight or i >= _uses.size():
		return
	# a far chip walks nowhere: only the lit one (in reach) opens; a tap on another says how
	if i == _near:
		used.emit(str(_uses[i].id))
	else:
		_pulse(_uses[i].chip)

func _pulse(c: Control) -> void:
	var tw := c.create_tween()
	tw.tween_property(c, "modulate", Color(1.6, 1.6, 1.6, 1.0), 0.08)
	tw.tween_property(c, "modulate", Color(1, 1, 1, 0.72), 0.2)

func _unhandled_input(event: InputEvent) -> void:
	if paused or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_E:
			use_near()
		elif event.keycode == KEY_SHIFT:
			roll()
		elif event.keycode == KEY_Q:
			next_weapon()
		elif event.keycode == KEY_G:
			grenade()

# ================================================================ fights

func _add_foe(kind: String, at: Vector3) -> void:
	var k: Dictionary = ENEMIES[kind]
	var holder: Node3D
	var ap: AnimationPlayer
	var walk := ""
	var idle := ""
	if k.has("race"):
		var p := person(str(k.model), float(k.tall), str(k.race))
		holder = p[0]
		ap = p[1]
		walk = "walk"
		idle = "idle"
		hold_gun(holder, "Ess_Gun_Rifle", 0.85 * float(k.tall) / TALL)
	else:
		holder = fit(str(k.model), float(k.tall), true)
		ap = holder.find_child("AnimationPlayer", true, false)
	holder.position = at + Vector3(0, float(k.get("fly", 0.0)), 0)
	_root.add_child(holder)
	if ap != null and not k.has("race"):
		for a in ap.get_animation_list():
			var low := String(a).to_lower()
			if walk == "" and (low.contains("walk") or low.contains("run")):
				walk = a
			if idle == "" and low.contains("idle"):
				idle = a
		for a in [walk, idle]:
			if a != "":
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var eye := OmniLight3D.new()
	eye.light_color = k.col
	eye.light_energy = 0.8
	eye.omni_range = 5.0
	eye.position.y = float(k.tall) + 1.4
	holder.add_child(eye)
	var foe := {"kind": kind, "node": holder, "anim": ap, "walk": walk, "idle": idle, "pos": at, "hp": float(k.hp),
		"cd": 1.0 + randf(), "alive": true, "awake": false}
	if k.has("boss"):
		# the line it aims its heavy shot along, shown while it charges
		var aim := Space.beam(Color(1.0, 0.15, 0.1))
		_root.add_child(aim)
		foe["aim"] = aim
		foe["charge"] = 0.0
		foe["heavy_cd"] = 3.5
		eye.light_energy = 1.8
		eye.omni_range = 9.0
		_boss = foe
	_foes.append(foe)

func foes_left() -> int:
	var n := 0
	for f in _foes:
		if f.alive:
			n += 1
	return n

func _beam(a: Vector3, b: Vector3, col: Color, w: float = 0.07) -> void:
	var mi := Space.beam(col)
	_root.add_child(mi)
	Space.place_beam(mi, a, b, w, 1.0)
	_beams.append({"mi": mi, "t": 0.12})

func _fight_tick(dt: float, moving: bool) -> void:
	_fire_cd -= dt
	_swap_cd -= dt
	_nade_cd -= dt
	_cover_cd -= dt
	if _cover_cd <= 0.0:
		# "in cover" on the HUD: some enemy that shoots has a crate between it and the captain
		_cover_cd = 0.2
		_cover = false
		for f in _foes:
			if f.alive and f.awake and float(ENEMIES[f.kind].range) >= 3.0 and _covered_from(f.pos):
				_cover = true
				break
	# the captain's gun
	var w: Dictionary = Arms.WEAPONS[weapon]
	if _fire_held() and _fire_cd <= 0.0 and _roll <= 0.0:
		_fire_cd = float(w.cool)
		var seen := _targets(_pos, float(w.range))
		var muzzle := _pos + Vector3(sin(_yaw), 0, cos(_yaw)) * 0.6 + Vector3(0, 1.25, 0)
		var col: Color = w.col
		if seen.is_empty():
			var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
			_beam(muzzle, muzzle + fwd * minf(14.0, float(w.range)), Color(col, 0.6), 0.05)
		else:
			var first: Dictionary = _foes[seen[0]]
			_yaw = atan2(first.pos.x - _pos.x, first.pos.z - _pos.z)
			muzzle = _pos + Vector3(sin(_yaw), 0, cos(_yaw)) * 0.6 + Vector3(0, 1.25, 0)
			var hits: Array = []
			if w.get("pierce", false):
				# everybody close to the line through the first target
				var dir := Vector3(first.pos.x - _pos.x, 0, first.pos.z - _pos.z).normalized()
				var far := 0.0
				for i in seen:
					var rel: Vector3 = (_foes[i].pos as Vector3) - _pos
					rel.y = 0.0
					var along := rel.dot(dir)
					if along > 0.0 and (rel - dir * along).length() < 1.3:
						hits.append(i)
						far = maxf(far, along)
				_beam(muzzle, muzzle + dir * (far + 2.0), col, 0.12)
			else:
				hits = seen.slice(0, int(w.get("spread", 1)))
			for i in hits:
				var f: Dictionary = _foes[i]
				var tgt: Vector3 = (f.node as Node3D).position + Vector3(0, float(ENEMIES[f.kind].tall) * 0.55, 0)
				if not w.get("pierce", false):
					_beam(muzzle, tgt, col)
				if randf() < float(w.aim) * (0.8 if moving else 1.0):
					_hurt_foe(f, float(w.dmg) * gun / 12.0, tgt, col)
		if game != null:
			game._sfx_lib("scifi/laser_small")
	for a in _allies:
		_ally_tick(a, dt)
	for i in range(_nades.size() - 1, -1, -1):
		var g: Dictionary = _nades[i]
		g.t = float(g.t) + dt / 0.55
		var k := clampf(float(g.t), 0.0, 1.0)
		(g.node as Node3D).position = (g.a as Vector3).lerp(g.b, k) + Vector3(0, 3.2 * sin(k * PI), 0)
		if k >= 1.0:
			(g.node as Node).queue_free()
			_nades.remove_at(i)
			_blast(g.b)
	for f in _foes:
		if f.alive:
			_foe_tick(f, dt)
	for i in range(_packs.size() - 1, -1, -1):
		var pk: Dictionary = _packs[i]
		(pk.node as Node3D).rotation.y += dt * 2.0
		if (pk.pos as Vector3).distance_to(_pos) < 1.4 and hp < hp_max:
			hp = minf(hp_max, hp + 40.0)
			(pk.node as Node).queue_free()
			_packs.remove_at(i)
			if game != null:
				game._sfx("win")
	if not _done and foes_left() == 0:
		_end(true)

func _foe_tick(f: Dictionary, dt: float) -> void:
	var k: Dictionary = ENEMIES[f.kind]
	var node: Node3D = f.node
	var to: Vector3 = _pos - (f.pos as Vector3)
	var d := to.length()
	var sees := d < 15.0 and _sight(f.pos, _pos)
	if sees:
		f.awake = true
	var moving := false
	if f.awake and (d > float(k.range) * 0.8 or not sees):
		var step := to.normalized() * float(k.speed) * dt
		var np := _slide(f.pos, step, 0.5)
		moving = np.distance_to(f.pos) > step.length() * 0.2
		f.pos = np
	node.position = (f.pos as Vector3) + Vector3(0, float(k.get("fly", 0.0)) + (0.15 * sin(_t * 3.0 + float(f.hp)) if k.has("fly") else 0.0), 0)
	if f.awake:
		node.rotation.y = lerp_angle(node.rotation.y, atan2(to.x, to.z), clampf(dt * 6.0, 0.0, 1.0))
	if f.anim != null:
		var want: String = f.walk if moving and str(f.walk) != "" else f.idle
		if want != "" and (f.anim as AnimationPlayer).current_animation != want:
			(f.anim as AnimationPlayer).play(want)
	f.cd = float(f.cd) - dt
	var eye_at := node.position + Vector3(0, float(k.tall) * 0.6, 0)
	if k.has("boss"):
		# the heavy shot: a thin red line for 0.9 s (time to roll or get behind a crate), then it fires
		var aim: MeshInstance3D = f.aim
		if float(f.charge) > 0.0:
			f.charge = float(f.charge) - dt
			if not sees:
				f.charge = 0.0
				f.heavy_cd = 2.0
				aim.visible = false
			elif float(f.charge) <= 0.0:
				aim.visible = false
				f.heavy_cd = 4.5
				_beam(eye_at, _pos + Vector3(0, 1.1, 0), Color(1.0, 0.2, 0.1), 0.3)
				_jolt(0.6)
				SoundLib.play(self, "scifi/laser_large", -2.0)
				Space.explode(_root, _pos + Vector3(0, 1.0, 0), 0.9, Color(1.0, 0.3, 0.1))
				if game != null:
					game._sfx_lib("scifi/explosion_crunch")
				if _roll <= 0.0 and not _covered_from(f.pos):
					_hit_me(float(k.heavy))
			else:
				Space.place_beam(aim, eye_at, _pos + Vector3(0, 1.1, 0), 0.04 + 0.03 * sin(_t * 30.0), 0.75)
			return
		f.heavy_cd = float(f.heavy_cd) - dt
		if f.awake and sees and d <= 17.0 and float(f.heavy_cd) <= 0.0:
			f.charge = 0.9
			return
	if f.awake and sees and d <= float(k.range) and float(f.cd) <= 0.0:
		f.cd = float(k.cool) * (0.85 + randf() * 0.3)
		var melee := float(k.range) < 3.0
		if not melee:
			_beam(eye_at, _pos + Vector3(0, 1.1, 0), k.col)
			SoundLib.play(self, "scifi/laser_retro", -9.0)
		var chance := COVER_HIT if not melee and _covered_from(f.pos) else 0.62
		if _roll <= 0.0 and (melee or randf() < chance):
			_hit_me(float(k.dmg))

## A number that floats up from a hit (drawn by the HUD).
func _pop(at: Vector3, text: String, col: Color) -> void:
	if _pops.size() > 24:
		_pops.pop_front()
	_pops.append({"pos": at + Vector3(randf() - 0.5, 0.3, 0) * 0.6, "text": text, "col": col, "t": 0.0})

func _jolt(k: float) -> void:
	if not _calm:
		_shake = minf(0.9, maxf(_shake, k))

func _hit_me(dmg: float) -> void:
	hp -= dmg
	_hurt = 0.35
	_jolt(0.25 + dmg * 0.012)
	_pop(_pos + Vector3(0, 2.0, 0), "-%d" % int(round(dmg)), Color(1.0, 0.35, 0.3))
	SoundLib.play(self, "scifi/impact_metal", -4.0)
	if hp <= 0.0 and not _done:
		hp = 0.0
		_end(false)

## Living enemies within `rng` of `from` that it can see, nearest first (indices into _foes).
func _targets(from: Vector3, rng: float) -> Array:
	var found := []
	for i in _foes.size():
		var f: Dictionary = _foes[i]
		var d: float = (f.pos as Vector3).distance_to(from)
		if f.alive and d < rng and _sight(from, f.pos):
			found.append([d, i])
	found.sort_custom(func(x, y): return x[0] < y[0])
	return found.map(func(x): return x[1])

func _hurt_foe(f: Dictionary, dmg: float, at: Vector3, col: Color) -> bool:
	f.hp = float(f.hp) - dmg
	_pop(at + Vector3(0, 0.5, 0), str(int(round(dmg))), col.lerp(Color.WHITE, 0.55))
	for g in _foes:
		g.awake = true   # a shot wakes the whole deck
	Space.explode(_root, at, 0.35, col.lerp(Color.WHITE, 0.3))
	if float(f.hp) <= 0.0 and f.alive:
		_kill(f)
		return true
	return false

## Is there a crate or barrel the captain stands close behind, between `from` and the captain?
func _covered_from(from: Vector3) -> bool:
	var n := int(from.distance_to(_pos) / 0.8) + 1
	for i in range(1, n):
		var p := from.lerp(_pos, float(i) / float(n))
		var c := Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))
		if _cover_at.has(c) and _cell_pos(c.x, c.y).distance_to(_pos) < COVER_NEAR:
			return true
	return false

# ---------------------------------------------------------------- the gun in hand, grenades, crew

func _show_gun() -> void:
	if _gun_node != null and is_instance_valid(_gun_node):
		_gun_node.queue_free()
	var w: Dictionary = Arms.WEAPONS[weapon]
	_gun_node = hold_gun(_hero, str(w.model), float(w.len))

## X / Q: the next gun carried.
func next_weapon() -> void:
	if not fight or paused or weapons.size() < 2 or _swap_cd > 0.0 or hp <= 0.0:
		return
	_swap_cd = 0.25
	weapon = str(weapons[(weapons.find(weapon) + 1) % weapons.size()])
	_fire_cd = 0.3
	_show_gun()
	if game != null:
		game._sfx("tap")

## Y / G: a grenade at the nearest enemy in sight (or straight ahead).
func grenade() -> void:
	if not fight or paused or grenades <= 0 or _nade_cd > 0.0 or hp <= 0.0 or _roll > 0.0:
		return
	_nade_cd = 0.8
	grenades -= 1
	var seen := _targets(_pos, Arms.GRENADE_THROW)
	var to := _pos + Vector3(sin(_yaw), 0, cos(_yaw)) * 8.0
	if not seen.is_empty():
		to = _foes[seen[0]].pos
		_yaw = atan2(to.x - _pos.x, to.z - _pos.z)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	ball.mesh = sm
	ball.material_override = Space.glow_mat(Color(1.0, 0.6, 0.2), 2.5, false)
	_root.add_child(ball)
	_nades.append({"node": ball, "a": _pos + Vector3(0, 1.3, 0), "b": Vector3(to.x, 0.3, to.z), "t": 0.0})
	if game != null:
		game._sfx("tap")

func _blast(at: Vector3) -> void:
	Space.explode(_root, at + Vector3(0, 0.8, 0), 3.2, Color(1.0, 0.6, 0.2))
	_jolt(0.55)
	if game != null:
		game._sfx_lib("scifi/explosion_crunch")
	var down := 0
	for f in _foes:
		if f.alive and (f.pos as Vector3).distance_to(at) <= Arms.GRENADE_REACH:
			if _hurt_foe(f, Arms.GRENADE_DMG, (f.node as Node3D).position + Vector3(0, 1.0, 0), Color(1.0, 0.6, 0.2)):
				down += 1
	_nade_best = maxi(_nade_best, down)

func _add_allies() -> void:
	for i in mini(allies_info.size(), 2):
		var who: Dictionary = allies_info[i]
		var p := person(str(who.get("model", "Casual_Male")), TALL, str(who.get("race", "terran")))
		var node: Node3D = p[0]
		hold_gun(node, "Ess_Gun_Pistol", 0.34)
		var side := -1.0 if i == 0 else 1.0
		var at := _slide(_pos, Vector3(side * 1.7, 0, 1.2), 0.4)
		node.position = at
		_root.add_child(node)
		var lb := Label3D.new()
		lb.text = str(who.get("name", ""))
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.font_size = 40
		lb.pixel_size = 0.007
		lb.outline_size = 10
		lb.modulate = Color(0.6, 1.0, 0.7)
		lb.position = Vector3(0, 2.25, 0)
		node.add_child(lb)
		_allies.append({"node": node, "anim": p[1], "pos": at, "cd": 0.5 + randf(), "side": side})

## A crew member in the fight: keeps to the captain's side and shoots what they can see. The enemy
## aims at the captain only, so the crew are never hurt.
func _ally_tick(a: Dictionary, dt: float) -> void:
	var node: Node3D = a.node
	var want := _pos + Vector3(float(a.side) * 1.7, 0, 1.5)
	var to: Vector3 = want - (a.pos as Vector3)
	var moving := false
	if to.length() > 0.7:
		var step := to.normalized() * minf(SPEED * 1.05 * dt, to.length())
		var np := _slide(a.pos, step, 0.4)
		moving = np.distance_to(a.pos) > step.length() * 0.2
		a.pos = np
		node.rotation.y = lerp_angle(node.rotation.y, atan2(step.x, step.z), clampf(dt * 10.0, 0.0, 1.0))
	node.position = a.pos
	var seen := _targets(a.pos, 14.0)
	a.cd = float(a.cd) - dt
	if not seen.is_empty():
		var f: Dictionary = _foes[seen[0]]
		if not moving:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(f.pos.x - a.pos.x, f.pos.z - a.pos.z), clampf(dt * 10.0, 0.0, 1.0))
		if float(a.cd) <= 0.0:
			a.cd = 0.8 + randf() * 0.3
			var tgt: Vector3 = (f.node as Node3D).position + Vector3(0, float(ENEMIES[f.kind].tall) * 0.55, 0)
			_beam((a.pos as Vector3) + Vector3(0, 1.25, 0), tgt, Color(0.5, 1.0, 0.6), 0.05)
			if randf() < 0.7:
				_hurt_foe(f, 5.0 * gun / 12.0, tgt, Color(0.5, 1.0, 0.6))
	_play(a.anim, "run" if moving else ("shoot" if not seen.is_empty() else "idle"))

func _kill(f: Dictionary) -> void:
	f.alive = false
	_kills += 1
	if f.has("aim"):
		(f.aim as Node).queue_free()
		f.erase("aim")
	var node: Node3D = f.node
	Space.explode(_root, node.position + Vector3(0, 1.0, 0), 1.6, ENEMIES[f.kind].col)
	_jolt(0.7 if ENEMIES[f.kind].has("boss") else 0.18)
	if ENEMIES[f.kind].has("boss"):
		SoundLib.play(self, "scifi/low_frequency_explosion")
	if game != null:
		game._sfx_lib("scifi/explosion_crunch")
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector3.ONE * 0.05, 0.25)
	tw.tween_callback(node.queue_free)

## B: a roll in the direction walked (or faced). No damage lands while rolling.
func roll() -> void:
	if not fight or _roll > 0.0 or hp <= 0.0:
		return
	var m := _stick()
	_roll_dir = Vector3(m.x, 0, m.y).normalized() if m.length() > 0.1 else Vector3(sin(_yaw), 0, cos(_yaw))
	_roll = 0.42

func _end(won: bool) -> void:
	_done = true
	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_callback(_emit_end.bind(won))

func _emit_end(won: bool) -> void:
	fight_over.emit(won, {"kills": _kills, "hp": int(hp), "nades": grenades, "gun": weapon, "boss": _boss != null and not _boss.alive,
		"nade_best": _nade_best})

# ================================================================ the fight's HUD (hull-style bars, drawn)

class _Hud extends Control:
	var view

	func _process(_dt: float) -> void:
		if view.fight or view._hurt > 0.0 or not view._pops.is_empty() or not view._bark.is_empty() or _had_bark:
			queue_redraw()
		_had_bark = not view._bark.is_empty()

	var _had_bark := false

	func _draw() -> void:
		var f := get_theme_default_font()
		if not view._bark.is_empty() and not view.fight:
			# a local's line over their head: fades in and out, kept inside the picture
			var at3: Vector3 = (view._bark.node as Node3D).position + Vector3(0, 2.7, 0)
			if not view._cam.is_position_behind(at3):
				var t: float = float(view._bark.t)
				var a: float = clampf(minf(t / 0.3, (view.BARK_SECS - t) / 0.5), 0.0, 1.0)
				var text := str(view._bark.text)
				var w: float = minf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, size.x - 24.0)
				var at: Vector2 = view._cam.unproject_position(at3) - Vector2(w / 2.0, 0)
				at.x = clampf(at.x, 12.0, maxf(12.0, size.x - w - 12.0))
				at.y = clampf(at.y, 120.0, size.y - 40.0)
				draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, w, 19, 7, Color(0, 0, 0, 0.85 * a))
				draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, w, 19, Color(0.86, 0.93, 1.0, a))
		if not view.fight:
			return
		var s := size
		if view._hurt > 0.0:
			var a: float = view._hurt / 0.35 * 0.28
			draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, 26)), Color(1, 0.1, 0.1, a))
			draw_rect(Rect2(Vector2(0, s.y - 26), Vector2(s.x, 26)), Color(1, 0.1, 0.1, a))
			draw_rect(Rect2(Vector2.ZERO, Vector2(26, s.y)), Color(1, 0.1, 0.1, a))
			draw_rect(Rect2(Vector2(s.x - 26, 0), Vector2(26, s.y)), Color(1, 0.1, 0.1, a))
		# the captain's lines sit top-left (they used to cover the enemies in the middle of the picture)
		var w := minf(300.0, s.x * 0.4)
		var at := Vector2(16.0, 76.0)
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, 22)), Color(0, 0, 0, 0.55))
		var frac: float = clampf(view.hp / view.hp_max, 0.0, 1.0)
		draw_rect(Rect2(at, Vector2(w * frac, 16)), UI.c("go") if frac > 0.35 else UI.c("bad"))
		_ink(f, at + Vector2(0, 42), "%s %d   ·   %s %d" % [UI.tr_s("Health"), int(view.hp), UI.tr_s("Hostiles"), view.foes_left()], 20, UI.c("text"))
		# the gun in hand, grenades left, and whether a crate is covering the captain
		var gw: Dictionary = Arms.WEAPONS[view.weapon]
		var line := "%s %s" % [gw.icon, UI.tr_s(str(gw.name))]
		if view.grenades > 0:
			line += "   ·   💣 %d" % view.grenades
		if view._cover:
			line += "   ·   🛡 " + UI.tr_s("In cover")
		_ink(f, at + Vector2(0, 66), line, 18, UI.c("go") if view._cover else UI.c("dim"))
		# the boss: its name and bar top-centre (the bottom edge belongs to the pad)
		var boss = view._boss
		if boss != null and boss.alive and boss.awake:
			var bk: Dictionary = view.ENEMIES[boss.kind]
			var bw := minf(460.0, s.x * 0.36)
			var bat := Vector2((s.x - bw) / 2.0, 190.0 if s.x < 700.0 else 100.0)
			draw_rect(Rect2(bat - Vector2(3, 3), Vector2(bw + 6, 20)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(bat, Vector2(bw * clampf(float(boss.hp) / float(bk.hp), 0.0, 1.0), 14)), Color(bk.col))
			draw_string_outline(f, bat + Vector2(0, -10), UI.tr_s(str(bk.boss)).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, bw, 20, 6, Color(0, 0, 0, 0.85))
			draw_string(f, bat + Vector2(0, -10), UI.tr_s(str(bk.boss)).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, bw, 20, UI.c("text"))
		# numbers floating up from each hit
		for p in view._pops:
			var pos3: Vector3 = p.pos
			if view._cam.is_position_behind(pos3):
				continue
			var k: float = float(p.t) / view.POP_SECS
			var sp: Vector2 = view._cam.unproject_position(pos3) + Vector2(-20, -46.0 * k)
			var a2: float = 1.0 - k * k
			draw_string_outline(f, sp, str(p.text), HORIZONTAL_ALIGNMENT_CENTER, 40, 24, 6, Color(0, 0, 0, 0.8 * a2))
			draw_string(f, sp, str(p.text), HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color(p.col, a2))

	func _ink(f: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
		draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

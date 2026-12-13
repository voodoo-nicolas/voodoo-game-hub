extends Node3D
## One 3D person (hero or villager) for the 3D view (world3d.gd): a Quaternius outfit (peasant / ranger) over
## the matching base body, with hair, all on the outfit's skeleton, and the animations baked by
## tools/hesperia_anims.gd. Models: games/hesperia/models/chars (tools/hesperia_models.py).
## A look = {"m": male?, "outfit": "Peasant" | "Ranger", "hood": bool, "hair": model name or "", "beard": bool,
##           "hair_col": Color, "cloth": Color, "size": float, "idle": animation name}.

const DIR := "res://games/hesperia/models/chars/"
const MODELS := "res://games/hesperia/models/"
const HEIGHT := 1.2            # model metres -> world: people are drawn large, like the sprites they replace
const HAIR_COL := {"brown": Color(0.42, 0.25, 0.12), "black": Color(0.13, 0.12, 0.15), "blonde": Color(0.9, 0.74, 0.36),
	"orange": Color(0.85, 0.42, 0.14), "white": Color(0.9, 0.9, 0.88)}
## Villagers and gods of the built slice (npcs.json has their descriptions). Anyone not listed gets a plain look.
const LOOKS := {
	"kleo": {"m": false, "hair": "Hair_Long", "hair_col": Color(0.2, 0.14, 0.1), "cloth": Color(1.0, 0.95, 0.85)},
	"argos": {"m": true, "hair": "Hair_Buzzed", "beard": true, "hair_col": Color(0.92, 0.92, 0.9), "cloth": Color(0.8, 0.72, 0.6)},
	"hermes": {"m": true, "outfit": "Ranger", "hood": true, "hair": "", "cloth": Color(1.0, 0.92, 0.75), "idle": "talk"},
	"hestia": {"m": false, "hair": "Hair_Buns", "hair_col": Color(0.5, 0.2, 0.1), "cloth": Color(1.0, 0.7, 0.55), "size": 1.08},
	"poseidon": {"m": true, "hair": "Hair_Long", "beard": true, "hair_col": Color(0.75, 0.85, 0.9), "cloth": Color(0.55, 0.8, 1.0), "size": 1.2, "idle": "arms"},
	"iolaus": {"m": true, "hair": "Hair_SimpleParted", "beard": true, "hair_col": Color(0.65, 0.65, 0.65), "cloth": Color(0.85, 0.8, 0.95)},
	"baker_dora": {"m": false, "hair": "Hair_Buns", "hair_col": Color(0.4, 0.24, 0.12), "cloth": Color(1.0, 0.9, 0.7)},
	"child_melia": {"m": false, "hair": "Hair_Buns", "hair_col": Color(0.85, 0.65, 0.3), "cloth": Color(1.0, 0.8, 0.85), "size": 0.62},
	"fisher_stavros": {"m": true, "hair": "Hair_Buzzed", "beard": true, "hair_col": Color(0.14, 0.12, 0.12), "cloth": Color(0.7, 0.85, 0.95)},
	"ino": {"m": false, "hair": "Hair_Long", "hair_col": Color(0.45, 0.27, 0.13), "cloth": Color(0.8, 0.95, 0.8)},
	"old_nonna": {"m": false, "hair": "Hair_Buns", "hair_col": Color(0.9, 0.9, 0.9), "cloth": Color(0.7, 0.65, 0.75), "size": 0.9},
	"pyrros_guard": {"m": true, "outfit": "Ranger", "hair": "Hair_SimpleParted", "hair_col": Color(0.3, 0.2, 0.12), "cloth": Color(1.0, 0.8, 0.7), "idle": "arms"},
}

static var _mats := {}

var skeleton: Skeleton3D
var player: AnimationPlayer
var sword: Node3D
var shield: Node3D
var _now := ""
var _busy := 0.0               # a one-shot animation (swing, hit...) is playing for this long
var _yaw := 0.0
var _reach := 0.0              # how far out along the arms the outfit's own meshes go (model metres)

static func available() -> bool:
	return ResourceLoader.exists(DIR + "anims.res") and ResourceLoader.exists(DIR + "Male_Peasant.gltf")

static func npc_look(id: String) -> Dictionary:
	if LOOKS.has(id):
		return LOOKS[id]
	var h: int = absi(id.hash())
	return {"m": h % 2 == 0, "hair": ["Hair_Long", "Hair_Buns", "Hair_SimpleParted", "Hair_Buzzed"][h / 2 % 4],
		"hair_col": HAIR_COL.values()[h / 8 % 5], "cloth": Color.from_hsv(float(h / 40 % 100) / 100.0, 0.25, 1.0)}

static func hero_look(male: bool, hair: String) -> Dictionary:
	return {"m": male, "outfit": "Ranger", "hair": "Hair_SimpleParted" if male else "Hair_Long",
		"hair_col": HAIR_COL.get(hair, HAIR_COL["brown"]), "cloth": Color.WHITE}

func setup(look: Dictionary) -> bool:
	var sex := "Male" if look.get("m", true) else "Female"
	var ps = load(DIR + "%s_%s.gltf" % [sex, look.get("outfit", "Peasant")])
	if not (ps is PackedScene):
		return false
	var body: Node3D = ps.instantiate()
	add_child(body)
	skeleton = body.find_child("Skeleton3D", true, false)
	if skeleton == null:
		return false
	var cloth: Color = look.get("cloth", Color.WHITE)
	_reach = 0.0
	for c in skeleton.get_children():
		if c is MeshInstance3D:
			var box: AABB = (c as MeshInstance3D).mesh.get_aabb()
			_reach = maxf(_reach, maxf(absf(box.position.x), absf(box.end.x)))
			if String(c.name).contains("Hood") and not look.get("hood", false):
				c.visible = false
			_tint(c, cloth)
	var hair_col: Color = look.get("hair_col", HAIR_COL["brown"])
	_adopt(DIR + "Superhero_%s_FullBody.gltf" % sex, hair_col)
	if String(look.get("hair", "")) != "":
		_adopt(DIR + String(look["hair"]) + ".gltf", hair_col)
	if look.get("beard", false):
		_adopt(DIR + "Hair_Beard.gltf", hair_col)
	player = AnimationPlayer.new()
	body.add_child(player)
	player.add_animation_library("", load(DIR + "anims.res"))
	player.playback_default_blend_time = 0.12
	var k: float = HEIGHT * float(look.get("size", 1.0))
	scale = Vector3(k, k, k)
	loop(String(look.get("idle", "idle")))
	return true

## Meshes of another model made on the same skeleton (body with head, hair, beard) move onto this one.
func _adopt(path: String, hair_col: Color) -> void:
	var ps = load(path) if ResourceLoader.exists(path) else null
	if not (ps is PackedScene):
		return
	var other: Node = ps.instantiate()
	var sk: Node = other.find_child("Skeleton3D", true, false)
	if sk != null:
		for c in sk.get_children():
			if c is MeshInstance3D:
				sk.remove_child(c)
				c.owner = null
				skeleton.add_child(c)
				(c as MeshInstance3D).skeleton = NodePath("..")
				if String(c.name).to_lower().begins_with("superhero"):
					(c as MeshInstance3D).mesh = _head_and_hands(path, (c as MeshInstance3D).mesh, _reach)
				var hairy := String(c.name).begins_with("Hair") or String(c.name).begins_with("Eyebrow")
				_tint(c, hair_col if hairy else Color.WHITE)
	other.free()

## The base body without what the clothes cover (it is a stronger build than the outfits were cut for and
## would poke through): only head and neck are kept, and the arms from where the outfit's sleeves end
## (`reach`; some outfits bring their own forearms). The body stands arms out along x.
static var _trimmed := {}
static func _head_and_hands(path: String, mesh: Mesh, reach: float) -> Mesh:
	var key := "%s %.2f" % [path, reach]
	if _trimmed.has(key):
		return _trimmed[key]
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var c: Vector3 = (v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0
			if (c.y > 1.47 and absf(c.x) < 0.3) or absf(c.x) > maxf(0.47, reach - 0.03):
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		arr[Mesh.ARRAY_INDEX] = keep
		for ci in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arr[ci] = null
		var flags: int = (mesh as ArrayMesh).surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if mesh is ArrayMesh else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(si))
	_trimmed[key] = out
	return out

func _tint(mi: MeshInstance3D, col: Color) -> void:
	for s in mi.mesh.get_surface_count():
		var src = mi.mesh.surface_get_material(s)
		if not (src is StandardMaterial3D):
			continue
		var key := "%d %s" % [src.get_instance_id(), col.to_html()]
		if not _mats.has(key):
			var m: StandardMaterial3D = src.duplicate()
			m.albedo_color = col
			m.metallic = 0.0
			m.metallic_specular = 0.1
			m.roughness = 1.0
			m.cull_mode = BaseMaterial3D.CULL_DISABLED if String(mi.name).begins_with("Hair") else m.cull_mode
			_mats[key] = m
		mi.set_surface_override_material(s, _mats[key])

## A kit model held in a hand or strapped to an arm. `xf` places it on the bone.
func hold(model: String, bone: String, xf: Transform3D) -> Node3D:
	var path := MODELS + model + ".gltf"
	if skeleton == null or not ResourceLoader.exists(path):
		return null
	var at := BoneAttachment3D.new()
	skeleton.add_child(at)
	at.bone_name = bone
	var n: Node3D = (load(path) as PackedScene).instantiate()
	at.add_child(n)
	n.transform = xf
	return at

func loop(anim: String, speed: float = 1.0) -> void:
	if _busy > 0.0 or player == null:
		return
	if _now != anim and player.has_animation(anim):
		_now = anim
		player.play(anim)
	player.speed_scale = speed

## Plays once over whatever runs (swing, hit, cast); `hold_end` keeps the last pose (death).
func once(anim: String, speed: float = 1.0, hold_end: bool = false) -> void:
	if player == null or not player.has_animation(anim):
		return
	_now = anim
	player.speed_scale = speed
	player.play(anim, 0.05)
	player.seek(0.0, true)
	_busy = INF if hold_end else player.get_animation(anim).length / speed

func release() -> void:
	_busy = 0.0

func tick(dt: float, yaw: float, turn: float = 14.0) -> void:
	if _busy != INF:
		_busy = maxf(0.0, _busy - dt)
	_yaw = lerp_angle(_yaw, yaw, clampf(dt * turn, 0.0, 1.0))
	rotation.y = _yaw

func face_now(yaw: float) -> void:
	_yaw = yaw
	rotation.y = yaw

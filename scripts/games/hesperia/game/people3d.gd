extends Node3D
## One 3D person (hero or villager) for the 3D view (world3d.gd), in the cartoon look (owner 2026-12-14):
## - the hero is a KayKit adventurer (Ranger = male, Rogue = female) holding KayKit sword and shield in the
##   rig's hand slots, animated by kay_anims.res;
## - villagers and gods are Quaternius Ultimate Animated Character people, recoloured per person by material
##   name (Skin, Hair, Face = the eyes, Shirt / Clothes / Armor...), animated by folk_anims.res.
## Models: games/hesperia/models/toons (tools/hesperia_toons.gd). The older realistic people (models/chars,
## tools/hesperia_models.py + hesperia_anims.gd) were taken out of the repo on 2026-12-14.
## A look = {"kind": "kay" | "folk", "model": file name, "tint": {material name: Color}, "size": float,
##           "idle": animation name}.

const DIR := "res://games/hesperia/models/toons/"
# const TALL := 2.2            # until 2026-12-27: taller than a door
const TALL := 1.75             # world units from feet to the top of the head of a grown-up (size 1.0)
const HAIR_COL := {"brown": Color(0.42, 0.25, 0.12), "black": Color(0.13, 0.12, 0.15), "blonde": Color(0.9, 0.74, 0.36),
	"orange": Color(0.85, 0.42, 0.14), "white": Color(0.9, 0.9, 0.88)}
const SKIN := [Color(0.98, 0.8, 0.64), Color(0.9, 0.68, 0.5), Color(0.78, 0.56, 0.4), Color(0.62, 0.43, 0.3), Color(0.47, 0.32, 0.23)]
const EYES := Color(0.12, 0.08, 0.07)
const LINEN := Color(0.94, 0.9, 0.8)
## Villagers and gods of the built slice (npcs.json has their descriptions). Anyone not listed gets a plain look.
const LOOKS := {
	"kleo": {"model": "Casual3_Female", "tint": {"Skin": SKIN[1], "Hair": Color(0.2, 0.14, 0.1), "Shirt": LINEN, "Pants": Color(0.55, 0.42, 0.3)}},
	"argos": {"model": "Wizard", "tint": {"Skin": SKIN[2], "Hair": Color(0.92, 0.92, 0.9), "Clothes": Color(0.6, 0.47, 0.34), "Belt": Color(0.3, 0.2, 0.12)}},
	"hermes": {"model": "Elf", "idle": "talk", "tint": {"Skin": SKIN[1], "Clothes": Color(0.78, 0.62, 0.4), "Hat": Color(0.55, 0.4, 0.25), "Gold": Color(0.95, 0.78, 0.3)}},
	"hestia": {"model": "Witch", "size": 0.92, "tint": {"Skin": SKIN[1], "Hair": Color(0.82, 0.8, 0.78), "Clothes": Color(0.95, 0.55, 0.38)}},
	"poseidon": {"model": "Wizard", "size": 1.2, "idle": "arms", "tint": {"Skin": SKIN[2], "Hair": Color(0.72, 0.86, 0.92), "Clothes": Color(0.25, 0.52, 0.8), "Gold": Color(0.95, 0.8, 0.35)}},
	"iolaus": {"model": "OldClassy_Male", "tint": {"Skin": SKIN[2], "Hair": Color(0.65, 0.65, 0.65), "Shirt": Color(0.85, 0.8, 0.95), "Pants": Color(0.45, 0.38, 0.3)}},
	"baker_dora": {"model": "Chef_Female", "tint": {"Skin": SKIN[0], "Hair": Color(0.4, 0.24, 0.12)}},
	"child_melia": {"model": "Casual2_Female", "size": 0.62, "tint": {"Skin": SKIN[0], "Hair": Color(0.85, 0.65, 0.3), "Shirt": Color(1.0, 0.75, 0.8), "Pants": Color(0.55, 0.45, 0.6)}},
	"fisher_stavros": {"model": "Viking_Male", "tint": {"Skin": SKIN[3], "Hair": Color(0.14, 0.12, 0.12), "Pants": Color(0.35, 0.5, 0.65)}},
	"ino": {"model": "Kimono_Female", "tint": {"Skin": SKIN[1], "Hair": Color(0.45, 0.27, 0.13), "Clothes": Color(0.62, 0.8, 0.6), "Band": Color(0.5, 0.35, 0.2)}},
	"old_nonna": {"model": "OldClassy_Female", "size": 0.88, "tint": {"Skin": SKIN[2], "Hair": Color(0.92, 0.92, 0.9), "Shirt": Color(0.45, 0.4, 0.5), "Pants": Color(0.35, 0.3, 0.38)}},
	"pyrros_guard": {"model": "Knight_Male", "idle": "arms", "tint": {"Skin": SKIN[2], "Armor": Color(0.85, 0.62, 0.32), "Armor_Dark": Color(0.55, 0.38, 0.2)}},
}
const PLAIN := ["Casual_Male", "Casual_Female", "Casual2_Male", "Casual2_Female", "Casual3_Male", "Casual3_Female", "Kimono_Male", "Kimono_Female"]

static var _mats := {}
static var _heights := {}

var skeleton: Skeleton3D
var player: AnimationPlayer
var sword: Node3D
var shield: Node3D
var top := TALL                # world height of the head top (for marks over the person)
var _now := ""
var _busy := 0.0               # a one-shot animation (swing, hit...) is playing for this long
var _yaw := 0.0

static func available() -> bool:
	return ResourceLoader.exists(DIR + "kay_anims.res") and ResourceLoader.exists(DIR + "folk_anims.res")

static func npc_look(id: String) -> Dictionary:
	if LOOKS.has(id):
		return LOOKS[id]
	var h: int = absi(id.hash())
	return {"model": PLAIN[h % PLAIN.size()], "tint": {"Skin": SKIN[h / 8 % SKIN.size()], "Hair": HAIR_COL.values()[h / 40 % 5],
		"Shirt": Color.from_hsv(float(h / 200 % 100) / 100.0, 0.3, 0.9), "Clothes": Color.from_hsv(float(h / 200 % 100) / 100.0, 0.25, 0.95)}}

## The hair colour picked at the start is not shown yet: the KayKit hair is part of one shared colour sheet.
static func hero_look(male: bool, _hair: String) -> Dictionary:
	return {"kind": "kay", "model": "Ranger" if male else "Rogue"}

func setup(look: Dictionary) -> bool:
	var kay: bool = look.get("kind", "folk") == "kay"
	var path: String = DIR + String(look.get("model", "Casual_Male")) + ".scn"
	var ps = load(path) if ResourceLoader.exists(path) else null
	if not (ps is PackedScene):
		return false
	var body: Node3D = ps.instantiate()
	add_child(body)
	skeleton = body.find_child("Skeleton3D", true, false)
	if skeleton == null:
		return false
	var tint: Dictionary = look.get("tint", {})
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		_paint(mi, tint, kay)
	player = AnimationPlayer.new()
	body.add_child(player)
	player.add_animation_library("", load(DIR + ("kay_anims.res" if kay else "folk_anims.res")))
	player.playback_default_blend_time = 0.12
	var size := float(look.get("size", 1.0))
	var k: float = TALL * size / _height(path, body)
	scale = Vector3(k, k, k)
	top = TALL * size
	loop(String(look.get("idle", "idle")))
	return true

## Model height (feet to head top) in the model's own units, measured once per file in the rest pose.
static func _height(path: String, body: Node3D) -> float:
	if not _heights.has(path):
		var lo := INF
		var hi := -INF
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = body.global_transform.affine_inverse() * (mi as Node3D).global_transform if body.is_inside_tree() else Transform3D()
			var box: AABB = xf * (mi as MeshInstance3D).get_aabb()
			lo = minf(lo, box.position.y)
			hi = maxf(hi, box.end.y)
		_heights[path] = maxf(hi - lo, 0.01)
	return _heights[path]

## Folk: every material named in `tint` takes that colour, the eyes go dark (the kit draws them white on a
## black face). KayKit: the colour sheet stays, only the shine is taken off.
func _paint(mi: MeshInstance3D, tint: Dictionary, kay: bool) -> void:
	for s in mi.mesh.get_surface_count():
		var src = mi.mesh.surface_get_material(s)
		if not (src is StandardMaterial3D):
			continue
		var name := String(src.resource_name)
		var col: Color = (src as StandardMaterial3D).albedo_color
		if not kay:
			col = tint.get(name, EYES if name == "Face" else col)
		var key := "%d %s" % [src.get_instance_id(), col.to_html()]
		if not _mats.has(key):
			var m: StandardMaterial3D = src.duplicate()
			m.albedo_color = col
			m.metallic = 0.0
			m.metallic_specular = 0.2
			m.roughness = 0.85
			_mats[key] = m
		mi.set_surface_override_material(s, _mats[key])

## A model of this folder held in a hand or strapped to an arm. `xf` places it on the bone.
func hold(model: String, bone: String, xf: Transform3D = Transform3D()) -> Node3D:
	var path := DIR + model + ".scn"
	if skeleton == null or skeleton.find_bone(bone) < 0 or not ResourceLoader.exists(path):
		return null
	var at := BoneAttachment3D.new()
	skeleton.add_child(at)
	at.bone_name = bone
	var n: Node3D = (load(path) as PackedScene).instantiate()
	at.add_child(n)
	n.transform = xf
	return at

## The hero's sword and shield, in the KayKit rig's hand slots.
func arm() -> void:
	sword = hold("sword_1handed", "handslot.r")
	shield = hold("shield_round", "handslot.l")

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

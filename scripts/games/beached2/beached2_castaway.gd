extends Node

## Beached 2: the castaway in 3D. Quaternius (CC0) parts that share one skeleton:
##   body   Universal Base Characters (Superhero_Male / Superhero_Female _FullBody)
##   outfit Modular Character Outfits - Fantasy (Peasant / Ranger; hoods, pauldrons, bracers, kneepads and
##          boots are hidden: a castaway is barefoot and ragged)
##   hair   the base pack's hairstyles (rigged to the head bone), tinted per look
##   moves  Universal Animation Library 1 + 2 (games/beached2/anims/ual.res, tools/beached2_anims.gd)
## The game still talks to it like Beached's 2D sprite: `position` is an island spot (Vector2, 60 units = 1 m),
## `pose` / `job` say what she does, `facing` is -1 (west) or 1 (east). This node turns that into a model
## standing on the 3D ground, turned the way she walks or towards what she works on (`face_to`).

## Since 2026-12-13 (owner: "wire in the new cartoon characters") every look is a TOON: one file from the
## Quaternius Ultimate Animated Character Pack (big head, small body, its own 23-bone skeleton and 17 clips),
## recoloured by material name (Skin, Hair, Shirt, Pants; Face = the eyes). The parts above stay as the
## fallback for a look without a "toon" entry.

const CH := "res://games/beached2/models/chars/"
const TOON_DIR := "res://games/beached2/models/toon/"
## The game's clip names (Universal Animation Library) -> the cartoon pack's clips.
const TOON_OF := {"Idle_Loop": "Idle", "Walk_Loop": "Walk", "Jog_Fwd_Loop": "Run", "Crouch_Idle_Loop": "SitDown",
	"Death01": "Death", "@lie": "Death", "Idle_Rail_Loop": "SitDown", "TreeChopping_Loop": "SwordSlash",
	"Fixing_Kneeling": "PickUp", "Consume": "PickUp", "Idle_No_Loop": "Defeat", "Idle_Rail_Call": "Victory",
	"Hit_Head": "RecieveHit", "Idle_FoldArms_Loop": "Defeat", "PickUp_Table": "PickUp", "Push_Loop": "Punch",
	"Farm_PlantSeed": "PickUp", "Farm_Harvest": "PickUp", "Farm_Watering": "PickUp", "Sword_Attack": "SwordSlash",
	"Idle_Torch_Loop": "Idle", "Interact": "PickUp", "OverhandThrow": "Punch", "Dance_Loop": "Victory",
	"Swim_Fwd_Loop": "Idle", "Idle_Talking_Loop": "Idle", "Craft_Hands": "PickUp", "Tread_Water": "Idle",
	"Pick_Low": "PickUp", "Kneel_Work": "PickUp", "Squat": "SitDown"}
## Game clip names that only the Mixamo castaway has: what the realistic bodies (ual.res) play instead.
const UAL_OF := {"Pick_Low": "PickUp_Table", "Crouch_Hold": "Crouch_Idle_Loop", "Craft_Hands": "Fixing_Kneeling", "Exercise": "Idle_Loop", "Tread_Water": "Swim_Fwd_Loop",
	"Sneak": "Walk_Loop", "Squat": "Crouch_Idle_Loop", "Fish_Cast": "OverhandThrow", "Fish_Wait": "Idle_Rail_Loop",
	"Fish_Bite": "Idle_Rail_Call", "Fish_Reel": "Push_Loop", "Fish_Catch": "Yes", "Fish_Miss": "Idle_No_Loop",
	"Look_Out": "Idle_Rail_Loop", "Kneel_Work": "Fixing_Kneeling", "Haul_Walk": "Walk_Carry_Loop", "Open_Box": "Chest_Open", "Nod": "Yes",
	"Clap": "Idle_Rail_Call", "Cheer": "Dance_Loop", "Complain": "Idle_No_Loop", "Crawl": "Walk_Loop", "Jump": "Idle_Loop",
	"Freak": "Idle_No_Loop", "Hair": "Idle_Talking_Loop", "Phone": "Idle_Talking_Loop", "Cry": "Idle_FoldArms_Loop", "Scream": "Idle_No_Loop", "Pose": "Yes"}
const TOON_LOOPS := ["Idle", "Walk", "Run", "Walk_Carry", "Run_Carry"]
const TOON_HOLD := ["SitDown", "Death", "Defeat"]      # these end in a pose and stay there
## The blonde castaway (owner, 2026-12-14): the "woman Model" with ripped clothes (tools/beached2_woman.py) and
## the owner's Mixamo clips (tools/beached2_mixamo.gd). Each of the game's clip names has SEVERAL Mixamo clips:
## one is picked at random every time, so she never does the same thing twice in a row.
const MIX_MODEL := "res://games/beached2/models/mix/woman.glb"
const MIX_ANIMS := "res://games/beached2/models/mix/mixamo.res"      # not in the repo (Adobe: clips ship in the game only)
const MIX_OF := {"Idle_Loop": ["Idle", "Breathing_Idle", "Idle", "Breathing_Idle", "Thinking"], "Walk_Loop": ["Walking"],
	"Jog_Fwd_Loop": ["Running"], "Crouch_Idle_Loop": ["Sitting_Idle"],
	"Death01": ["Dying", "Falling_Flat_Impact"], "@lie": ["Sleeping_Idle"],
	"Idle_Rail_Loop": ["Fishing_Idle", "Fishing_Idle", "Fishing_Cast"], "TreeChopping_Loop": ["U_TreeChopping_Loop"],
	"Fixing_Kneeling": ["Pull_Plant", "Opening_A_Lid", "Dig_And_Plant_Seeds"], "Consume": ["U_Consume"],
	"Idle_No_Loop": ["Rejected", "Loser", "Golf_Bad_Shot"], "Idle_Rail_Call": ["Standing_Greeting", "Excited", "Victory_Idle"],
	"Hit_Head": ["Hit_Reaction", "Loser"], "Idle_FoldArms_Loop": ["Defeated", "Standing_Arguing", "Rejected"],
	"PickUp_Table": ["Picking_Up", "U_PickUp_Table", "Pick_Fruit"], "Push_Loop": ["U_Push_Loop"],
	"Farm_PlantSeed": ["U_Farm_PlantSeed", "Dig_And_Plant_Seeds"], "Farm_Harvest": ["U_Farm_Harvest", "Digging", "Pull_Plant"],
	"Farm_Watering": ["U_Farm_Watering"], "Sword_Attack": ["U_Sword_Attack", "Standing_Melee_Attack_Downward"],
	"Idle_Torch_Loop": ["Thinking", "U_Idle_Lantern_Loop"], "Interact": ["U_Interact", "Opening_A_Lid", "Thinking"],
	"OverhandThrow": ["U_OverhandThrow"],
	"Dance_Loop": ["Belly_Dance", "Twist_Dance", "Macarena_Dance", "Dancing_Twerk", "Excited", "Standing_Clap"],
	"Swim_Fwd_Loop": ["Swimming"], "Tread_Water": ["Treading_Water", "Floating"], "Idle_Talking_Loop": ["Standing_Arguing", "Standing_Greeting", "Standing_Clap"],
	"Exercise": ["Start_Plank", "Jumping"],
	# making things with her hands (owner 2026-12-15: "making a spark kit, she just kneels"): rubbing, working a lid,
	# turning it over in her hands; never the kneel-and-pull clips
	# "Craft_Hands": ["Opening_A_Lid", "Pick_Fruit", "Opening_A_Lid", "Thinking"],
	# 2026-12-22: "Thinking" (a hand on the chin) out: she stood there doing nothing while "making" a thing
	"Craft_Hands": ["Opening_A_Lid", "Pick_Fruit", "Opening_A_Lid", "U_Interact"],
	# 2026-12-22: picking up from the sand bends down (stones were "picked" overhead with the fruit clip)
	"Pick_Low": ["Picking_Up", "U_PickUp_Table", "Picking_Up"],
	"Jump": ["Jumping"],      # A jump, B crouch (owner 2026-12-15)
	# a real crouch, low on her feet (owner 2026-12-16: "make the crouch a real crouch, not a kneel"): Quaternius'
	# crouch clips moved onto her skeleton by tools/beached2_retarget.gd (U_ = from the Universal Animation Library)
	"Crouch_Hold": ["U_Crouch_Idle_Loop"], "Sneak": ["U_Crouch_Fwd_Loop"], "Squat": ["U_Crouch_Idle_Loop"],
	# fishing from start to end (owner 2026-12-16: "make sure she has the entire fishing animations"): cast, wait
	# with the rod, a bite, reel in, then a fish held up or a shrug, and cast again (`_fish_phase`)
	"Fish_Cast": ["Fishing_Cast"], "Fish_Wait": ["Fishing_Idle"], "Fish_Bite": ["U_Idle_Rail_Call"],
	"Fish_Reel": ["Pull_Plant"], "Fish_Catch": ["Victory_Idle", "Excited"], "Fish_Miss": ["Golf_Bad_Shot", "Rejected"],
	"Look_Out": ["U_Idle_Rail_Loop", "Thinking"], "Kneel_Work": ["U_Fixing_Kneeling"], "Haul_Walk": ["U_Walk_Carry_Loop"],
	"Open_Box": ["U_Chest_Open"], "Nod": ["U_Yes"],
	# Heather / Emilia's secret jobs (owner 2026-12-16)
	"Freak": ["Rejected", "Hit_Reaction", "Standing_Arguing"], "Hair": ["U_Idle_TalkingPhone_Loop"], "Phone": ["U_Idle_TalkingPhone_Loop"],
	"Cry": ["Defeated", "Laying_Moaning"], "Scream": ["Standing_Arguing"], "Pose": ["Victory_Idle", "Excited"],
	# owner 2026-12-16: crouched she moves on all fours; idle in a good mood she claps and cheers, in a bad one complains
	"Crawl": ["Crawling"], "Clap": ["Standing_Clap"], "Cheer": ["Excited", "Victory_Idle", "Excited"],
	"Complain": ["Standing_Arguing", "Rejected", "Golf_Bad_Shot", "Standing_Arguing", "Defeated"]}
## Clips made for sitting on a chair (owner 2026-12-15: she sat on thin air): never used on the beach.
## Sitting_Rubbing_Arm, Sitting_Clap, Sitting_Angry. Sitting_Idle is sitting on the ground and is fine.
const MIX_LOOPS := ["U_Crouch_Idle_Loop", "U_Crouch_Fwd_Loop", "U_Walk_Carry_Loop", "U_Idle_Rail_Loop", "U_TreeChopping_Loop",
	"U_Push_Loop", "U_Idle_Lantern_Loop", "Crawling", "Walking", "Running", "Swimming", "Treading_Water", "Floating", "Sleeping_Idle", "Sitting_Idle", "Fishing_Idle", "Idle", "Breathing_Idle"]
const MIX_HOLD := ["Dying", "Falling_Flat_Impact", "Jumping"]      # these end on the ground and stay there
const MIX_LOW := ["Laying_Moaning", "U_Crouch_Idle_Loop", "U_Crouch_Fwd_Loop", "U_Fixing_Kneeling", "U_Farm_Harvest", "U_Farm_PlantSeed", "Sitting_Idle", "Sitting_Rubbing_Arm", "Sitting_Clap", "Sitting_Angry", "Pull_Plant", "Dig_And_Plant_Seeds", "Start_Plank"]
const ANIMS := "res://games/beached2/anims/ual.res"
const MODELS := "res://games/beached2/models/"

const LOOKS := ["male1", "male2", "male3", "male4", "female1", "female3", "female4", "female5"]
## The picker: 3 men, 4 women (same ids as Beached, so the engine and old habits carry over).
## Owner 2026-12-15: "right now, make it so only the blonde is playable ... later we can add in the other player
## options". The full list, for then:
## const PICK := ["male1", "male3", "male4", "female1", "female3", "female4", "female5"]
const PICK := ["female5"]
const SPECIAL := ["nicolas"]
## Each look: body (m / f), outfit file, hairstyle, colours (multiplied onto the part), beard, height in metres.
const LOOK_DEF := {
	"male1": {"body": "m", "outfit": "Male_Peasant", "hair": "Hair_SimpleParted", "hair_col": "6a4a2c", "cloth": "ffffff", "beard": false, "toon": "Casual_Male", "skin": "e9b68c", "hair2": "6a4a2c", "h": 1.62},
	"male2": {"body": "m", "outfit": "Male_Peasant", "hair": "Hair_Buzzed", "hair_col": "2a2018", "cloth": "d8e4f0", "beard": false, "toon": "Casual2_Male", "skin": "d9a074", "hair2": "2a2018", "h": 1.60},
	"male3": {"body": "m", "outfit": "Male_Ranger", "hair": "Hair_Buzzed", "hair_col": "1c1612", "cloth": "ffffff", "beard": true, "toon": "Casual3_Male", "skin": "b87a4e", "hair2": "1c1612", "h": 1.66},
	"male4": {"body": "m", "outfit": "Male_Peasant", "hair": "Hair_Long", "hair_col": "b8b4ac", "cloth": "f0d8b8", "beard": true, "toon": "Casual2_Male", "skin": "e2b08a", "hair2": "c4c0b8", "shirt": "b9a27a", "h": 1.58},
	"female1": {"body": "f", "outfit": "Female_Peasant", "hair": "Hair_Long", "hair_col": "5a3a22", "cloth": "ffffff", "beard": false, "toon": "Casual_Female", "skin": "edbc94", "hair2": "6b4426", "h": 1.52},
	"female3": {"body": "f", "outfit": "Female_Ranger", "hair": "Hair_Buns", "hair_col": "20160f", "cloth": "ffffff", "beard": false, "toon": "Casual2_Female", "skin": "a9744a", "hair2": "20160f", "h": 1.54},
	"female4": {"body": "f", "outfit": "Female_Peasant", "hair": "Hair_BuzzedFemale", "hair_col": "181210", "cloth": "f2c8c0", "beard": false, "toon": "Casual3_Female", "skin": "7a5234", "hair2": "181210", "h": 1.50},
	"female5": {"body": "f", "outfit": "Female_Peasant", "hair": "Hair_Long", "hair_col": "f0d27a", "cloth": "cfe6f4", "beard": false, "mix": "woman", "toon": "Casual_Female", "skin": "f2c8a2", "hair2": "f0d27a", "shirt": "d9737f", "h": 1.53},
	"nicolas": {"body": "m", "outfit": "Male_Ranger", "hair": "Hair_SimpleParted", "hair_col": "4a3320", "cloth": "e8e0d0", "beard": true, "toon": "Pirate_Male", "skin": "e2b08a", "hair2": "4a3320", "h": 1.64},
}
## Outfit pieces a castaway does not wear.
const HIDE := ["Hood", "Pauldron", "Bracer", "Kneepad", "KneePad", "Feet", "Belt"]

## What she plays for a pose (the game's words) ...
const POSE_ANIM := {"idle": "Idle_Loop", "walk": "Walk_Loop", "run": "Jog_Fwd_Loop", "sit": "Crouch_Idle_Loop",
	"sleep": "@lie", "hammock": "@lie", "collapse": "Death01", "fish": "Idle_Rail_Loop", "chop": "TreeChopping_Loop",
	"work": "Fixing_Kneeling", "craft": "Fixing_Kneeling", "eat": "Consume", "drink": "Consume", "shrug": "Idle_No_Loop",
	"wave": "Idle_Rail_Call", "facepalm": "Hit_Head", "sulk": "Idle_FoldArms_Loop",
	"dance": "Dance_Loop", "exercise": "Exercise", "clap": "Clap", "cheer": "Cheer", "complain": "Complain"}      # idle fidgets of the Mixamo castaway (owner, 2026-12-14)
## ... and for a running job (action kind or pastime id), which wins over the pose.
# const JOB_ANIM := {"gather": "PickUp_Table", "haul": "Push_Loop", "shake": "Push_Loop", "shore": "PickUp_Table",
# owner 2026-12-16: "open the crate - shes pushing", "on the cloth" too, "shaking a palm... This is when she could
# push!": the crate is opened (lid), other salvage picked up, palms pushed; the opening's look-around spots
const JOB_ANIM := {"cave_look": "Look_Out", "cave_reach": "Kneel_Work", "cave_read": "Interact", "cave_bath": "Kneel_Work", "gather": "PickUp_Table", "haul": "PickUp_Table", "open_crate": "Open_Box", "shake": "Push_Loop",
	"look": "Look_Out", "dismantle": "PickUp_Table", "shore": "PickUp_Table",
	"seawater": "PickUp_Table", "empty_trap": "PickUp_Table", "plant": "Farm_PlantSeed", "harvest": "Farm_Harvest",
	"spear": "Sword_Attack", "inspect": "Idle_Torch_Loop", "tally": "Interact", "fish": "@fish",
	"search_sand": "Farm_PlantSeed", "comb": "Farm_PlantSeed", "tidy": "PickUp_Table", "learn_plants": "Farm_Harvest",
	"shake_rocks": "Farm_PlantSeed", "dig": "Farm_Harvest", "dig_clay": "Farm_Harvest", "skip_stone": "OverhandThrow",
	"practise_cast": "Fish_Cast", "splash": "Dance_Loop", "swim": "Swim_Fwd_Loop", "stretch": "Exercise", "yoga": "Exercise",
	"peek": "Look_Out", "horizon": "Look_Out", "read_sky": "Look_Out", "wave_nothing": "Idle_Rail_Call",
	"fan_fire": "Squat", "bank_embers": "Squat", "practise_roast": "Squat", "light": "Squat", "fuel": "Squat",
	"catch_crab": "PickUp_Table", "grab_crab": "PickUp_Table", "draw": "Interact", "knot_practice": "Interact",
	"fiddle_junk": "Interact", "sandcastle": "Kneel_Work", "crab_race": "Squat", "chat": "Idle_Talking_Loop",
	"coconut_friend": "Idle_Talking_Loop", "stargaze": "@lie", "sunset": "Crouch_Idle_Loop", "drum": "Kneel_Work",
	"split_kindling": "TreeChopping_Loop", "water": "Farm_Watering", "craft": "Craft_Hands",
	"build": "Kneel_Work", "cook": "Squat", "cut_bamboo": "Sword_Attack", "pick_low": "Pick_Low",      # game._job_look (2026-12-22)
	"egg_freak": "Freak", "egg_hair": "Hair", "egg_soothe": "Crouch_Idle_Loop", "egg_drink": "Consume", "egg_cry": "Cry",
	"egg_beber": "Consume", "egg_llorar": "Cry", "egg_scream": "Scream", "egg_pose": "Pose", "egg_sunbathe": "@lie",
	"egg_phone": "Phone", "egg_bailar": "Dance_Loop", "egg_gritar": "Scream"}
## Poses close to the ground: where the thought bubble sits (metres above her feet).
const LOW := ["Crouch_Idle_Loop", "Fixing_Kneeling", "Farm_PlantSeed", "Farm_Harvest", "Craft_Hands"]

## Walking (owner 2026-12-15: "she won't walk"): every move used to be fast enough for the run clip (taps 150,
## stick 190, run from 115). Now she walks at walking pace and runs only on long trips (tap far away, or the
## stick held for a while: Game._pad_process). Island units a second, 60 = 1 m.
const WALK_SPEED := 100.0      # about 1.7 m/s, the Walking clip at its own pace
const RUN_SPEED := 210.0
const RUN_FROM := 540.0        # (retired 2026-12-15: she runs only when asked, `run`)
const RUN_ABOVE := 150.0       # (retired 2026-12-15: the run clip follows `run`, not her measured speed)
const CROUCH_FROM := 0.6       # the Pull_Plant clip from here (she squats down)...
const CROUCH_AT := 1.6         # ...and holds here, hips at half height
const JUMP_SECS := 1.45        # the Jumping clip (1.9 s) played a little quicker
const JUMP_MOVING_SECS := 0.75 # on the move: from take-off (JUMP_TAKEOFF in the clip) to landing, no wind-up
const JUMP_TAKEOFF := 0.42
const JUMP_LIFT := 0.3         # metres she leaves the ground on the move (the clip's own hips do the rest)
const CRAWL_SPEED := 45.0      # crouched and moving (B, then walk): was on all fours, now a low sneak (2026-12-16)
## The fishing cycle in seconds (cast, wait, bite, reel, catch or miss): one turn is FISH_TURN long.
const FISH_STEPS := [["Fish_Cast", 1.9], ["Fish_Wait", 7.0], ["Fish_Bite", 1.2], ["Fish_Reel", 2.4], ["Fish_End", 2.6]]

var world                  # beached2_world.gd (set before _ready)
var look := "male1"
var pose := "idle"         # set by the game: idle / walk / work / chop / fish / sleep / hammock / collapse
var facing := -1.0:        # -1 west, 1 east (the game's side-on idea of facing)
	set(v):
		facing = v
		if not _moving and not _quiet:
			_want_yaw = v * deg_to_rad(68.0)
var position := Vector2.ZERO   # island spot
var target := Vector2.ZERO
var walking := false
## She walks unless told to run (owner 2026-12-15: "she was walking and now shes not again": the stick held
## at full tilt and long taps made her run). The game sets it: Shift, or a double tap on the sand.
var run := false
var crouching := false     # B: down on her heels until B again or she moves
var _jump_until := 0.0
var _jump_from := 0.0
var _jump_moving := false
var _react := ""           # a reaction to a command (cheer / complain): she does it before setting off
var _react_until := 0.0
var _fish_from := -1.0     # when this fishing trip started (her own clock), -1 = not fishing
var _fish_luck := 0        # which turn of the fishing cycle we are on (the catch / miss alternates by it)
var _fish_line: MeshInstance3D      # the line from the rod tip to the float
var _fish_float: MeshInstance3D
## The rod and the fish she holds up are placed in the world each frame from her hand (owner 2026-12-16: "she
## was fishing, but i didnt see the pole": hung on the hand bone the rod pointed straight down, thin and pale).
var _held: Node3D
## She cheers or grumbles by herself (cat = a D.LINES key): the game shows a line in her bubble.
signal mood_line(cat: String)
var mood := 60.0
var job := ""
var rig: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _extra: Array = []     # [Skeleton3D, PackedInt32Array bone map] of outfit / hair parts that follow the body
var _t := 0.0
var _fidget := ""
var _fidget_until := 0.0
var _next_fidget := 8.0
var _once := ""
var _once_until := 0.0
var _yaw := 0.3
var _want_yaw := 0.3
var _moving := false
var _quiet := false
var _last := Vector2.ZERO
var _speed := 0.0
var _anim := ""
var _hand: BoneAttachment3D
var _tool_key := ""
var _toon := false          # a cartoon castaway (TOON_OF clips)
var _mix := false           # the Mixamo castaway (MIX_OF clips)
var _mix_clip := ""         # the clip she plays now
var _native_h := 1.75      # the body file's own height, before the look's scale
static var _lib: AnimationLibrary
const Solids = preload("res://scripts/games/beached2/beached2_solids.gd")
var _stuck_d := INF     # closest she has got to `target` on this walk
var _stuck_t := 0.0     # seconds without getting closer

signal arrived

func _ready() -> void:
	rig = Node3D.new()
	add_child(rig)
	_last = position
	set_look(look)

func set_look(l: String) -> void:
	if l == "female2" or not (l in PICK):      # only the blonde for now (old saves with another look too)
		l = "female5"
	look = l if LOOK_DEF.has(l) else "male1"
	for c in rig.get_children():
		c.queue_free()
	_extra.clear()
	_skel = null
	_ap = null
	_hand = null
	_tool_key = ""
	_anim = ""
	var def: Dictionary = LOOK_DEF[look]
	_toon = false
	_mix = false
	_mix_clip = ""
	if def.has("mix") and _set_mix(def):
		return
	if def.has("toon") and _set_toon(def):
		return
	var body := _load("Superhero_Male_FullBody" if def.body == "m" else "Superhero_Female_FullBody")
	if body == null:
		_placeholder()
		return
	rig.add_child(body)
	_skel = _find_skel(body)
	if _skel == null:
		_placeholder()
		return
	# the body's own hair is swapped for the look's hairstyle
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var nm := str(mi.name).to_lower()
		if "hair" in nm and not ("brow" in nm):
			mi.visible = false
	var acc0 := [null]
	_aabb(body, Transform3D.IDENTITY, acc0)
	_native_h = acc0[0].size.y if acc0[0] != null else 1.75
	_follow(_load(str(def.outfit)), Color(str(def.cloth)), true)
	_follow(_load(str(def.hair)), Color(str(def.hair_col)), false)
	if def.beard:
		_follow(_load("Hair_Beard"), Color(str(def.hair_col)), false)
	# scale to the look's height
	var acc := [null]
	_aabb(body, Transform3D.IDENTITY, acc)
	if acc[0] != null and acc[0].size.y > 0.01:
		rig.scale = Vector3.ONE * (float(def.h) / acc[0].size.y)
	# the moves
	if _lib == null and ResourceLoader.exists(ANIMS):
		_lib = load(ANIMS)
	if _lib != null:
		_skel.name = "Skeleton3D"
		_ap = AnimationPlayer.new()
		_skel.get_parent().add_child(_ap)
		_ap.root_node = _ap.get_path_to(_skel.get_parent())
		_ap.add_animation_library("", _lib)
		_ap.animation_finished.connect(_on_anim_done)
	_hand = BoneAttachment3D.new()
	_skel.add_child(_hand)
	_hand.bone_name = "hand_r"

## A cartoon castaway: one file, recoloured, with its own clips. False when the file is not in this pack.
func _set_mix(def: Dictionary) -> bool:
	if not ResourceLoader.exists(MIX_MODEL) or not ResourceLoader.exists(MIX_ANIMS):
		return false      # a checkout without the clips: she is the cartoon blonde
	var lib = load(MIX_ANIMS)
	if not (lib is AnimationLibrary):
		return false
	var body: Node3D = load(MIX_MODEL).instantiate()
	_skel = _find_skel(body)
	if _skel == null:
		body.free()
		return false
	rig.add_child(body)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(s)
			if m is BaseMaterial3D:
				var d: BaseMaterial3D = m.duplicate()
				d.metallic = 0.0
				d.roughness = 0.9
				d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR      # the tears in her clothes
				d.alpha_scissor_threshold = 0.35
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(s, d)
	var acc := [null]
	_aabb(body, Transform3D.IDENTITY, acc)
	_native_h = acc[0].size.y if acc[0] != null and acc[0].size.y > 0.01 else 1.75
	rig.scale = Vector3.ONE * (float(def.get("h", 1.62)) / _native_h)
	for old in body.find_children("*", "AnimationPlayer", true, false):
		old.queue_free()
	_ap = AnimationPlayer.new()
	_skel.get_parent().add_child(_ap)
	_ap.root_node = _ap.get_path_to(_skel.get_parent())
	_ap.add_animation_library("", lib)
	for an in MIX_LOOPS:
		if _ap.has_animation(an):
			_ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	_ap.animation_finished.connect(_on_anim_done)
	_hand = BoneAttachment3D.new()
	_skel.add_child(_hand)
	for i in _skel.get_bone_count():
		var bn := _skel.get_bone_name(i)
		if "RightHand" in bn and not ("Thumb" in bn or "Index" in bn or "Middle" in bn or "Ring" in bn or "Pinky" in bn):
			_hand.bone_name = bn
	_mix = true
	return true

## One of the Mixamo clips for a game clip name, never the one just played when there is a choice.
func _mix_pick(want: String) -> String:
	var pool: Array = MIX_OF.get(want, MIX_OF["Idle_Loop"])
	var ok: Array = []
	for c in pool:
		if _ap.has_animation(str(c)) and (str(c) != _mix_clip or pool.size() == 1):
			ok.append(str(c))
	if ok.is_empty():
		return "Idle" if _ap.has_animation("Idle") else ""
	return ok[randi() % ok.size()]

func _mix_play(want: String, blend: float) -> void:
	var clip := _mix_pick(want)
	if clip == "":
		return
	_mix_clip = clip
	_ap.play(clip, blend)

func _set_toon(def: Dictionary) -> bool:
	var p := TOON_DIR + str(def.toon) + ".gltf"
	if not ResourceLoader.exists(p):
		return false
	var body: Node3D = load(p).instantiate()
	_skel = _find_skel(body)
	if _skel == null:
		body.free()
		return false
	rig.add_child(body)
	var tint := {"Skin": Color(str(def.skin)), "Hair": Color(str(def.hair2)), "Face": Color("2a1c16")}
	if def.has("shirt"):
		tint["Shirt"] = Color(str(def.shirt))
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(s)
			if m is BaseMaterial3D:
				var d: BaseMaterial3D = m.duplicate()
				d.metallic = 0.0
				d.roughness = 0.85
				var nm := str(m.resource_name)
				for k in tint:
					if nm.begins_with(k):
						d.albedo_color = tint[k]
				mi.set_surface_override_material(s, d)
	var acc := [null]
	_aabb(body, Transform3D.IDENTITY, acc)
	_native_h = acc[0].size.y if acc[0] != null and acc[0].size.y > 0.01 else 1.75
	rig.scale = Vector3.ONE * (float(def.h) / _native_h)
	var aps := body.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_ap = aps[0]
		for an in TOON_LOOPS:
			if _ap.has_animation(an):
				_ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
		_ap.animation_finished.connect(_on_anim_done)
	_hand = BoneAttachment3D.new()
	_skel.add_child(_hand)
	for i in _skel.get_bone_count():
		var bn := _skel.get_bone_name(i)
		if bn.begins_with("Fist") and bn.ends_with("R"):
			_hand.bone_name = bn
	_toon = true
	return true

func _load(name: String) -> Node3D:
	var p := CH + name + ".gltf"
	if not ResourceLoader.exists(p):
		return null
	return load(p).instantiate()

static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skel(c)
		if s:
			return s
	return null

static func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is Node3D:
		xf = xf * n.transform
	if n is MeshInstance3D and n.mesh and n.visible:
		var b: AABB = xf * n.mesh.get_aabb()
		acc[0] = b if acc[0] == null else acc[0].merge(b)
	for c in n.get_children():
		_aabb(c, xf, acc)

## An outfit or hair file: it keeps its own skeleton, which copies the body's bones every frame.
func _follow(part: Node3D, tint: Color, is_outfit: bool) -> void:
	if part == null:
		return
	rig.add_child(part)
	for mi in part.find_children("*", "MeshInstance3D", true, false):
		if is_outfit:
			for h in HIDE:
				if h in str(mi.name):
					mi.visible = false
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(s)
				if m is BaseMaterial3D:
					var d: BaseMaterial3D = m.duplicate()
					d.albedo_color = d.albedo_color * tint
					if is_outfit:      # clothes sit a finger's width off the skin, so the body never pokes through
						d.grow = true
						d.grow_amount = 0.012 * _native_h / 1.75
					mi.set_surface_override_material(s, d)
	var sk := _find_skel(part)
	if sk == null or _skel == null:
		return
	var map := PackedInt32Array()
	for i in sk.get_bone_count():
		map.append(_skel.find_bone(sk.get_bone_name(i)))
	_extra.append([sk, map])

func _placeholder() -> void:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.25
	c.height = 1.7
	mi.mesh = c
	mi.position.y = 0.85
	rig.add_child(mi)

## A short pose (eat, drink, wave, shrug, facepalm) for `secs` seconds.
func play_once(p: String, secs := 1.6) -> void:
	_once = p
	_once_until = _t + secs

func walk_to(p: Vector2, fast := false) -> void:
	run = fast
	if fast:
		crouching = false      # running stands her up; a plain walk keeps her crawling (owner 2026-12-16)
	target = Solids.outside(p, position)      # never into a palm or a rock (owner 2026-12-15)
	_stuck_d = INF
	_stuck_t = 0.0
	walking = position.distance_to(target) > 2.0
	if not walking:
		arrived.emit()

## A: a jump on the spot (or as she walks). False when she can't (asleep, swimming, mid-jump).
func jump() -> bool:
	if _t < _jump_until or _swimming() or pose in ["sleep", "hammock", "collapse"]:
		return false
	crouching = false
	# on the move she jumps as she goes, from take-off, a little off the ground (owner 2026-12-16: "walk and jump no")
	_jump_moving = walking or pose == "walk" or _moving
	_jump_from = _t
	_jump_until = _t + (JUMP_MOVING_SECS if _jump_moving else JUMP_SECS)
	_anim = ""      # start the clip again even if the last jump just ended
	return true

## A reaction before she does what she was told: "cheer" or "complain", `secs` long, standing where she is.
func react(kind: String, secs := 1.8) -> void:
	_react = kind
	_react_until = _t + secs
	_fidget = ""

## B: crouch down, or stand up again. False when she can't.
func toggle_crouch() -> bool:
	if _swimming() or pose in ["sleep", "hammock", "collapse"]:
		return false
	crouching = not crouching
	return true

## Turn towards an island spot (what she works on).
func face_to(p: Vector2) -> void:
	var d := p - position
	if d.length() > 4.0:
		_want_yaw = atan2(d.x, d.y)

## The way she looks, as an island direction.
func forward() -> Vector2:
	return Vector2(sin(_yaw), cos(_yaw))

## Where she stands in the 3D scene.
## For the shade on the sand (World._shade_tick): is she on dry land, and is she lying down?
func visible_on_land() -> bool:
	return rig != null and rig.visible and rig.position.y > -0.12 and not world.in_hammock()

func lying() -> bool:
	return pose in ["sleep", "collapse"]

func spot3() -> Vector3:
	return rig.position if rig else Vector3.ZERO

## Which pose word is showing now (Beached's name for it).
func current_pose() -> String:
	if _react != "" and _t < _react_until:
		return _react
	if _once != "" and _t < _once_until and not walking and pose in ["idle", "work"]:
		return _once
	if walking or pose == "walk":
		return "walk"
	if pose == "idle":
		return _fidget if _fidget != "" else "idle"
	return pose

func head_global() -> Vector2:
	return position

## Metres from her feet to just over her head, for the thought bubble.
func head_lift() -> float:
	if _anim == "@lie" or _anim == "Death01":
		return 0.7
	if _mix:
		return 1.3 if (_mix_clip in MIX_LOW or _mix_clip in MIX_HOLD) else 1.95
	if _toon:
		return 1.25 if (_anim in LOW or TOON_OF.get(_anim, "") in TOON_HOLD) else 1.9
	if _anim in LOW:
		return 1.35
	return 2.05

func _process(dt: float) -> void:
	_t += dt
	if walking:
		var to := target - position
		var step := (CRAWL_SPEED if crouching else (RUN_SPEED if run else WALK_SPEED)) * dt
		if _t < _react_until:
			step = 0.0      # she says her piece first
		if to.length() <= step:
			position = target
			walking = false
			arrived.emit()
		else:
			# round the palms, trees and rocks in the way (owner 2026-12-15: "i can walk right thru it")
			position = Solids.push_out(position + Solids.steer(position, world.via(position, target)) * step)
			var left := position.distance_to(target)
			if left < _stuck_d - 4.0:
				_stuck_d = left
				_stuck_t = 0.0
			else:
				_stuck_t += dt
				if _stuck_t > 6.0:      # wedged between two of them: give up the detour rather than walk on the spot
					position = target
					walking = false
					arrived.emit()
	var moved := position - _last
	_last = position
	_speed = lerpf(_speed, moved.length() / maxf(dt, 0.0001), 0.35)
	_moving = moved.length() > 0.5 and (walking or pose == "walk")
	if _moving:
		_want_yaw = atan2(moved.x, moved.y)
		if absf(moved.x) > 0.3:
			_quiet = true
			facing = signf(moved.x)
			_quiet = false
	if pose == "idle" and not walking:
		if _fidget == "" and _t > _next_fidget:
			var pool := ["shrug", "facepalm", "sit", "idle"] if mood >= 35.0 else ["sulk", "facepalm", "sit"]
			if _mix:      # left alone she finds something to do (owner 2026-12-16: "in good mood: do random things...
				# dance...wave, clap.. yell... excersize; in a bad mood: complain"; more so at the extremes)
				if mood >= 80.0:
					pool = ["dance", "dance", "cheer", "cheer", "clap", "wave", "exercise"]
				elif mood >= 45.0:
					pool = ["dance", "wave", "clap", "cheer", "exercise", "sit", "idle"]
				elif mood >= 20.0:
					pool = ["complain", "complain", "sulk", "shrug", "facepalm", "sit"]
				else:
					pool = ["complain", "complain", "complain", "sulk", "facepalm"]
			_fidget = pool[randi() % pool.size()]
			if _fidget == "cheer" or (_fidget in ["dance", "clap"] and randf() < 0.3):
				mood_line.emit("idle_happy" if mood < 80.0 else "idle_elated")
			elif _fidget == "complain" or (_fidget == "sulk" and randf() < 0.4):
				mood_line.emit("idle_grumpy" if mood >= 20.0 else "idle_miserable")
			_fidget_until = _t + (6.0 if _fidget in ["sit", "sulk"] else 2.2)
			if _mix:
				_fidget_until = _t + {"dance": 9.0, "exercise": 4.5, "wave": 5.0, "sit": 9.0, "sulk": 6.5, "shrug": 4.5, "facepalm": 3.0,
					"clap": 4.0, "cheer": 3.5, "complain": 5.0}.get(_fidget, 2.2)
		elif _fidget != "" and _t > _fidget_until:
			_fidget = ""
			# the further from calm, the busier she is (very happy or very unhappy: half the wait)
			var calm := 1.0 - absf(mood - 50.0) / 100.0
			_next_fidget = _t + randf_range(8.0, 16.0) * calm
	else:
		_fidget = ""
		_next_fidget = _t + randf_range(8.0, 16.0)
	_yaw = lerp_angle(_yaw, _want_yaw, clampf(dt * 9.0, 0.0, 1.0))
	_place()
	_animate()
	_place_held()
	_fishing_line()
	for e in _extra:      # outfit and hair follow the body's bones
		var sk: Skeleton3D = e[0]
		var map: PackedInt32Array = e[1]
		for i in map.size():
			if map[i] >= 0:
				sk.set_bone_pose(i, _skel.get_bone_pose(map[i]))

func _place() -> void:
	if world == null:
		return
	var at: Vector3 = world.to3(position)
	var cp := current_pose()
	if cp == "hammock":
		var rest: Array = world.hammock_rest()
		at = world.to3(rest[0], float(rest[1]))
		_want_yaw = 0.0 if _mix else PI / 2.0      # the blonde's sleeping clip lies sideways to the others' (she hung across it)
	elif cp == "sleep" and world.on_frond_bed():      # on top of the fronds, along them (she lay inside the bed until 2026-12-30)
		at.y += 0.10
		_want_yaw = 0.0 if _mix else PI / 2.0
	elif cp == "sleep" and world.on_moss_bed():
		at.y += 0.34
		_want_yaw = 0.0 if _mix else PI / 2.0
	elif _swimming():
		# out in the water (owner 2026-12-15: "make sure she can get in the water and swim/float a little"):
		# slow laps round the spot she waded out to, then a rest treading water; body at the surface
		var sea: float = world.water.position.y if world.water else 0.0
		var lap := _t * 0.22
		if _swim_tread():
			at.y = sea - 1.15
		else:
			at += Vector3(sin(lap) * 2.2, 0.0, cos(lap) * 1.2)
			at.y = sea - 0.42
			_want_yaw = atan2(cos(lap) * 2.2, -sin(lap) * 1.2)
		at.y += sin(_t * 1.7) * 0.04      # the swell
	if _jump_moving and _t < _jump_until:      # an arc off the ground for a jump on the move
		var f := clampf((_t - _jump_from) / JUMP_MOVING_SECS, 0.0, 1.0)
		at.y += JUMP_LIFT * 4.0 * f * (1.0 - f)
	rig.position = at
	rig.rotation.y = _yaw

## Swimming: the swim job, arrived at the water spot.
func _swimming() -> bool:
	return job == "swim" and not walking and pose != "idle"

## Swim laps for 14 s, then 7 s treading water, round and round.
func _swim_tread() -> bool:
	return fmod(_t, 21.0) > 14.0

func _wanted_anim() -> String:
	if _swimming():
		return "Tread_Water" if _swim_tread() else "Swim_Fwd_Loop"
	if _t < _jump_until:
		return "Jump"
	var cp := current_pose()
	if cp == "walk":
		if crouching:
			return "Sneak"
		return "Jog_Fwd_Loop" if run else "Walk_Loop"
	if crouching and cp in ["idle", "shrug", "facepalm", "sit", "sulk", "dance", "wave", "exercise"]:
		return "Crouch_Hold"
	if cp in ["sleep", "hammock", "collapse"]:
		return str(POSE_ANIM[cp])
	if _once != "" and cp == _once:
		return str(POSE_ANIM.get(cp, "Idle_Loop"))
	if job != "" and pose != "idle" and JOB_ANIM.has(job):
		if str(JOB_ANIM[job]) == "@fish":
			return _fish_phase()
		return str(JOB_ANIM[job])
	return str(POSE_ANIM.get(cp, "Idle_Loop"))

## Which step of the fishing cycle she is on (cast, wait, bite, reel, then a fish held up or a shrug).
func _fish_phase() -> String:
	if _fish_from < 0.0:
		_fish_from = _t
	var turn := 0.0
	for st in FISH_STEPS:
		turn += float(st[1])
	var into := fmod(_t - _fish_from, turn)
	_fish_luck = int((_t - _fish_from) / turn)
	for st in FISH_STEPS:
		if into < float(st[1]):
			if str(st[0]) == "Fish_End":      # two turns in three bring something up
				return "Fish_Miss" if _fish_luck % 3 == 2 else "Fish_Catch"
			return str(st[0])
		into -= float(st[1])
	return "Fish_Wait"

## The line and the float while she fishes: from the rod tip to a float bobbing 6 m out.
func _fishing_line() -> void:
	var on := _anim in ["Fish_Wait", "Fish_Bite", "Fish_Reel"] and _hand != null and world != null
	if not on:
		if _fish_line:
			_fish_line.visible = false
			_fish_float.visible = false
		return
	if _fish_line == null:
		_fish_line = MeshInstance3D.new()
		_fish_line.mesh = ImmediateMesh.new()
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(0.92, 0.92, 0.88, 0.8)
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fish_line.material_override = lm
		_fish_line.top_level = true
		add_child(_fish_line)
		_fish_float = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.radial_segments = 8
		sm.rings = 4
		_fish_float.mesh = sm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color("e2483d")
		_fish_float.material_override = fm
		_fish_float.top_level = true
		add_child(_fish_float)
	_fish_line.visible = true
	_fish_float.visible = true
	var sea: float = world.water.position.y if world.water else 0.0
	var cast_dir := Vector3(sin(_yaw), 0.0, cos(_yaw)).rotated(Vector3.UP, deg_to_rad(-20.0))
	var out: Vector3 = rig.global_position + cast_dir * 6.0
	var bob := sin(_t * 2.3) * 0.03
	if _anim == "Fish_Bite":
		bob = -0.08 + sin(_t * 18.0) * 0.05      # a bite: the float ducks and shivers
	elif _anim == "Fish_Reel":
		var f := clampf((_t - _fish_from - 10.1 - _fish_luck * _fish_turn()) / 2.4, 0.0, 1.0)
		out = out.lerp(rig.global_position + cast_dir * 1.2, f)
	out.y = sea + bob
	_fish_float.global_position = out
	var tip: Vector3 = _rod_tip()
	var im: ImmediateMesh = _fish_line.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 9:      # a slack curve down to the float
		var k := i / 8.0
		var p := tip.lerp(out, k)
		p.y -= sin(k * PI) * 0.35
		im.surface_add_vertex(p)
	im.surface_end()

## The rod points out over the water from her hand: swung back over her shoulder on the cast, shaking on a
## bite, lifted as she reels in. The fish is held up in front of her.
func _place_held() -> void:
	if _held == null or _hand == null:
		return
	var fwd := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var hand: Vector3 = _hand.global_position
	if _tool_key in ["ksurv/tool-axe", "ksurv/tool-shovel", "#spear"]:
		# turns with her hand (the swing shows), the handle across her fist
		var hb: Basis = _hand.global_transform.basis.orthonormalized()
		_held.global_transform = Transform3D(hb * Basis.from_euler(TOOL_TURN), hand)
		return
	if _tool_key == "ksurv/fish":
		_held.global_transform = Transform3D(Basis(Vector3.UP, _yaw + PI / 2.0).rotated(fwd, 0.25 * sin(_t * 9.0)), hand + Vector3.UP * 0.12 + fwd * 0.1)
		return
	var lift := 35.0      # degrees above level
	var into := _ap.current_animation_position / maxf(_ap.current_animation_length, 0.01) if _ap and _ap.is_playing() else 0.0
	match _anim:
		"Fish_Cast":
			lift = lerpf(110.0, 25.0, smoothstep(0.35, 0.65, into))      # back over the shoulder, then whipped out
		"Fish_Bite":
			lift = 30.0 + sin(_t * 22.0) * 6.0
		"Fish_Reel":
			lift = 40.0 + 30.0 * absf(sin(_t * 2.6))
		"Fish_Miss":
			lift = 15.0
	var a := deg_to_rad(lift)
	# held out a little to her right, so it reads as a rod even from straight in front (the camera is on the sea side)
	var out_dir := fwd.rotated(Vector3.UP, deg_to_rad(-35.0))
	var dir := (out_dir * cos(a) + Vector3.UP * sin(a)).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	if side.length() < 0.5:
		side = fwd.cross(Vector3.UP).normalized()
	var b := Basis(side, dir, side.cross(dir).normalized())
	_held.global_transform = Transform3D(b, hand)

## Where the rod's tip is (for the line), or her hand when she holds none.
func _rod_tip() -> Vector3:
	if _held and _tool_key == "#rod":
		return _held.global_transform * Vector3(0, 2.2 * 0.38 + 1.1, 0)
	return _hand.global_position if _hand else rig.global_position + Vector3.UP * 1.4

func _fish_turn() -> float:
	var turn := 0.0
	for st in FISH_STEPS:
		turn += float(st[1])
	return turn

func _animate() -> void:
	if _ap == null:
		return
	var want := _wanted_anim()
	if not (job == "fish" and pose == "fish"):
		_fish_from = -1.0
	if want != _anim:
		_anim = want
		if _mix:
			_mix_play(want, 0.12 if want == "Jump" else 0.25)
			if want == "Jump" and _jump_moving and _ap.is_playing():
				_ap.seek(JUMP_TAKEOFF, true)
			# (2026-12-16: the crouch is a real crouch clip now, no longer the dig clip seeked to CROUCH_FROM and held)
		elif _toon:
			var clip := str(TOON_OF.get(want, "Idle"))
			if not _ap.has_animation(clip):
				clip = "Idle"
			_ap.play(clip, 0.2)
			if want == "@lie":      # lying down = the end of the fall
				_ap.seek(_ap.get_animation(clip).length, true)
				_ap.pause()
		elif want == "@lie":      # lying down = the first frame of getting up
			if _ap.has_animation("LayToIdle"):
				_ap.play("LayToIdle", 0.3)
				_ap.seek(0.0, true)
				_ap.pause()
		elif _ap.has_animation(str(UAL_OF.get(want, want))):
			_ap.play(str(UAL_OF.get(want, want)), 0.22)
		else:
			_ap.play("Idle_Loop", 0.22)
		_hold_tool()
	if _anim == "Jump":
		if not _mix:
			_ap.speed_scale = 1.0
		elif _jump_moving:
			_ap.speed_scale = (1.3 - JUMP_TAKEOFF) / JUMP_MOVING_SECS      # take-off to landing in JUMP_MOVING_SECS
		else:
			_ap.speed_scale = 1.9 / JUMP_SECS
	elif _anim == "Crawl" or _anim == "Sneak":
		_ap.speed_scale = clampf(_speed / CRAWL_SPEED, 0.5, 1.4)
	elif _anim == "Walk_Loop":
		_ap.speed_scale = clampf(_speed / (110.0 if _toon else (WALK_SPEED if _mix else 85.0)), 0.6, 1.35)
	elif _anim == "Jog_Fwd_Loop":
		_ap.speed_scale = clampf(_speed / (RUN_SPEED if _mix else 190.0), 0.75, 1.25)
	else:
		_ap.speed_scale = 1.0

## One-shot clips used for work (a throw, a spear thrust) start again while the job runs; the collapse stays down.
func _on_anim_done(an: StringName) -> void:
	if _mix:      # a finished clip is followed by another of the same kind (variety), the collapse stays down
		if _ap and str(an) == _mix_clip and not (_mix_clip in MIX_HOLD):
			_mix_play(_anim, 0.3)
		return
	if _toon:
		if _ap and not (str(an) in TOON_HOLD) and str(an) == str(TOON_OF.get(_anim, "Idle")):
			_ap.play(str(an), 0.1)
		return
	var ual := str(UAL_OF.get(_anim, _anim))
	if str(an) == ual and not (_anim in ["Death01", "@lie", "LayToIdle"]) and _ap:
		_ap.play(ual, 0.1)

## How a tool (axe, shovel, spear) sits in her fist, against her hand bone (radians).
const TOOL_TURN := Vector3(PI / 2.0, 0.0, 0.0)

## The axe, the shovel or the fishing rod in her right hand while she uses it.
func _hold_tool() -> void:
	if _hand == null:
		return
	var key := ""
	if _anim == "TreeChopping_Loop":
		key = "ksurv/tool-axe"
	elif (_anim == "Idle_Rail_Loop" or _anim.begins_with("Fish_")) and pose == "fish" and _anim != "Fish_Catch":
		key = "#rod"
	elif _anim == "Fish_Catch":
		key = "ksurv/fish"
	elif _anim == "Sword_Attack":
		key = "#spear"
	elif _anim == "Farm_Harvest" and job in ["dig", "dig_clay"]:
		key = "ksurv/tool-shovel"
	if key == _tool_key:
		return
	_tool_key = key
	for c in _hand.get_children():
		c.queue_free()
	_held = null
	if key == "":
		return
	var holder := Node3D.new()
	_hand.add_child(holder)
	# the blonde's hand bone sits in a skeleton of another scale: on it the axe came out too small to see (owner
	# 2026-12-16: "chopping w nothing in my hand"); so on her every tool is placed in metres too (_place_held)
	if key == "#rod" or key == "ksurv/fish" or _mix:
		holder.top_level = true      # placed by _place_held, in metres
		_held = holder
	var s: float = 1.0 if holder.top_level else 1.0 / maxf(rig.scale.x, 0.001)
	if key.begins_with("#"):
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.009 if key == "#rod" else 0.004
		cm.bottom_radius = 0.024 if key == "#rod" else 0.016
		cm.height = 2.2 if key == "#rod" else 1.8
		cm.radial_segments = 6
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("5a3d1e") if key == "#rod" else Color("8a6a3a")
		mi.material_override = m
		mi.position.y = cm.height * 0.38
		holder.add_child(mi)
		if key == "#rod":      # a cord grip at her hand
			var grip := MeshInstance3D.new()
			var gm := CylinderMesh.new()
			gm.top_radius = 0.03
			gm.bottom_radius = 0.03
			gm.height = 0.22
			gm.radial_segments = 6
			grip.mesh = gm
			var g := StandardMaterial3D.new()
			g.albedo_color = Color("c9b07a")
			grip.material_override = g
			holder.add_child(grip)
		else:
			holder.scale = Vector3.ONE * s
			holder.rotation = Vector3(deg_to_rad(70.0), 0, 0)
	else:
		var path := MODELS + key + ".glb"
		if ResourceLoader.exists(path):
			var t: Node3D = load(path).instantiate()
			var acc := [null]
			_aabb(t, Transform3D.IDENTITY, acc)
			var k := 0.8 / maxf(acc[0].size.y, 0.001) if acc[0] != null else 1.0
			if key == "ksurv/fish" and acc[0] != null:      # the catch, held up: about 35 cm long, in metres
				k = 0.35 / maxf(maxf(acc[0].size.x, acc[0].size.z), 0.001) / s
			t.scale = Vector3.ONE * k * s
			t.position = Vector3.ZERO if key == "ksurv/fish" else Vector3(0, -0.2 * s, 0)
			holder.add_child(t)

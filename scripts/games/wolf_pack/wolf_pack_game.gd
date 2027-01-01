extends Control

## Stonewater (design: D:/Dev/Minigame Art/wolf/GAME_DESIGN_WOLFPACK.md).
## Landscape, a 3D world (wolf_pack_world.gd) under a calm 2D screen (notes: docs/claude/stonewater.md).
## (Was: 2D oblique with Y-sort.) Two ways to play:
##  - Campaign: twenty-five missions in six acts on premade maps (was ten). Missions earn renown; renown raises your
##    rank in the pack (Pup > Hunter > Tracker > Warden > Pack Leader > Elder), and each
##    rank brings a new body, new abilities, new orders for the command wheel and a
##    new packmate. Stars: finish, beat the par time, lose no wolf.
##  - Quick Mission: pick a terrain type and a role (Leader, Chaser, Striker, Scout) and
##    the game builds a short mission on a fresh map (same choices + seed = same map).
## The terrain comes from the shared TerrainGen (rolling hills, winding valleys, rain
## erosion); hills slow climbers. Chunks are streamed 3 x 3. The old arcade Wolf Pack is in
## git history.
##
## Landing menu style: S1 Corner Ghost (docs/MENU_STYLES.md): the pack on a ridge at dusk,
## art kept visible. Skin: Classic only for v1 (design §10).

const E = preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const Data = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const IntroFilm = preload("res://scripts/games/wolf_pack/intro_film.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/wolf_pack/menu_styles.gd")
const HomeKit = preload("res://scripts/games/wolf_pack/home_kit.gd")
const SoundLib = preload("res://scripts/games/wolf_pack/sound_lib.gd")
const SpriteLib = preload("res://scripts/games/wolf_pack/sprite_lib.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/wolf_pack/wolf_pack_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://wolf_pack_save.json"
const CAMP_PATH := "user://wolf_pack_campaign.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # APK-side: load() guarded, older apps stay local
var cloud: Node = null
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const Art = preload("res://scripts/games/wolf_pack/wolf_pack_art.gd")
## The 3D world (owner 2026-12-12: not 2D top-down any more). The 2D drawing code stays for the
## overlays (marks, trail, HUD), projected through world.screen_xy(); the painted sprites are unused.
const WpWorld = preload("res://scripts/games/wolf_pack/wolf_pack_world.gd")
const USE_3D := true
const Warm = preload("res://scripts/games/wolf_pack/warm_start.gd")
const Prep = preload("res://scripts/games/wolf_pack/wolf_pack_prep.gd")
## Every kind of StandardMaterial3D the world uses, for warm_start.gd (Warm.plain_of lists them; a kind missing here
## only means a short stop on a first start).
const PLAIN := [
	{},
	{"vertex_color_use_as_albedo": true},                      # the deer as it comes out of its file
	{"cull_mode": 2},
	{"rim_enabled": true},                                     # fur
	{"emission_enabled": true},
	{"transparency": 1},
	{"transparency": 1, "cull_mode": 2},
	{"transparency": 1, "emission_enabled": true},
	{"transparency": 1, "blend_mode": 1, "cull_mode": 2, "shading_mode": 0},
	{"transparency": 1, "blend_mode": 1, "cull_mode": 2, "shading_mode": 0, "disable_fog": true},
	{"transparency": 1, "blend_mode": 1, "shading_mode": 0, "billboard_mode": 1},
	{"transparency": 1, "shading_mode": 0, "billboard_mode": 2},
	{"transparency": 1, "shading_mode": 0, "billboard_mode": 3},
	{"transparency": 1, "shading_mode": 0, "vertex_color_use_as_albedo": true, "billboard_mode": 3},
	{"transparency": 1, "shading_mode": 0, "vertex_color_use_as_albedo": true, "billboard_mode": 3, "disable_fog": true},
	{"transparency": 1, "shading_mode": 0, "vertex_color_use_as_albedo": true, "billboard_mode": 3, "disable_fog": true, "billboard_keep_scale": true},
]
var warm                            # warm_start.gd: the loading card, and no freeze when the shaders are new
var prep = null                     # wolf_pack_prep.gd: the land, made on its own thread
var loading := false                # a world is being built: nothing runs and nothing is saved
var force_slices := false           # the comparison tool: build in steps without a screen
var world: Node3D
var view3d: SubViewport
const TERRAIN_SHADER = preload("res://scripts/games/wolf_pack/wolf_pack_terrain.gdshader")
## Scent trail colours by what the trail leads to (colour + a moving dash, never colour alone).
const SCENT_COL := {"weak": Color("ffc23a"), "prey": Color("5ff0ff"), "rival": Color("ff5a4a"),
	"goal": Color("b8d4ff"), "den": Color("7dff8a")}
## Ground palette per map type: deep, shallow, shore, low, high, rock.
const PALETTES := {
	"hills": ["123a52", "2f7a86", "8a7a52", "6fa036", "56653a", "9a958a"],
	"valleys": ["123a52", "2f7a86", "8a7a52", "5c9a40", "4a6a38", "9a958a"],
	"highlands": ["123a52", "2f7a86", "8a7a52", "7a8a50", "6a6a48", "a09a90"],
	"marsh": ["183a44", "3a6a60", "6a6a44", "5a7a3a", "46603a", "8a8a7a"],
	"badlands": ["123a52", "2f7a86", "9a8052", "b08a4a", "8a6a3a", "a08a6a"],
	"tundra": ["24445c", "5a8fa0", "b8c4cc", "e6eef5", "cfdbe6", "8f96a0"],
	"ice": ["7fb0cc", "a8d4e6", "c8dce6", "e6eef5", "cfdbe6", "8f96a0"],
}

const WORLD_SCALE := 1.0
## Scenery per chunk: [sprite id, scale, count]. Ids are full literals on purpose (sprite_lib sync).
const SCENERY := [
	["forest/pine_tree", 2.6, 9],
	["forest/oak_tree", 2.4, 5],
	["forest/dead_tree", 2.4, 2],
	["forest/boulder_lg", 2.4, 3],
	["forest/boulder_sm", 2.2, 4],
	["forest/fallen_log", 2.2, 3],
	["forest/tree_stump", 2.2, 2],
	["forest/large_bush", 2.2, 4],
	["forest/small_bush", 2.2, 4],
	["forest/fern", 2.2, 5],
	["forest/flower_red", 2.0, 5],
	["forest/flower_yellow", 2.0, 5],
	["forest/mushroom_cluster", 2.0, 2],
]
## How much of each scenery sprite a terrain type gets (1.0 = the list above).
const SCENERY_MIX := {
	"valleys": {"forest/pine_tree": 1.3, "forest/fern": 1.4},
	"highlands": {"forest/pine_tree": 0.5, "forest/oak_tree": 0.2, "forest/boulder_lg": 2.5, "forest/boulder_sm": 2.0,
		"forest/flower_red": 0.4, "forest/flower_yellow": 0.4},
	"marsh": {"forest/pine_tree": 0.3, "forest/oak_tree": 0.5, "forest/fern": 2.5, "forest/large_bush": 1.6,
		"forest/dead_tree": 2.0, "forest/fallen_log": 1.6, "forest/flower_red": 0.3, "forest/flower_yellow": 0.3},
	"badlands": {"forest/pine_tree": 0.15, "forest/oak_tree": 0.1, "forest/dead_tree": 3.0, "forest/boulder_lg": 2.0,
		"forest/boulder_sm": 2.0, "forest/fern": 0.2, "forest/flower_red": 0.2, "forest/flower_yellow": 0.2,
		"forest/large_bush": 0.5, "forest/small_bush": 0.5},
}
## The first words of a mission, in the middle of the screen for a few seconds (owner 2026-12-13: the
## title + goal + Sense hint there "could be made shorter"; the goal now stands at the right).
const START_LINES := {
	"c01": "You are a pup. Stay close to Sable.",
	"c02": "Time for your first bite.",
	"c03": "Your first winter. Follow the pack.",
	"c17": "Night falls. Stay on Sable's tracks.",
	"c04": "You are the scout now. Find the herd.",
	"c05": "The elk are gone. Find the herds.",
	"c06": "A whiteout. Trust your nose.",
	"c18": "Fog in the hollow. Find the herds.",
	"c07": "You hunt with the pack now. Flank wide.",
	"c08": "Get ahead of the herd and cut it off.",
	"c09": "Rivals in the dark. Guard the den.",
	"c10": "The lake is frozen. Use the ice.",
	"c19": "Fast prey in the reeds. Cut them off.",
	"c20": "Rivals on the burnt ridge. Drive them off.",
	"c11": "Tonight you face Sable for the pack.",
	"c12": "You're the alpha. The pack is yours to lead.",
	"c13": "Mark the borders of your land.",
	"c14": "Winter is here. Feed your pack.",
	"c21": "Bison, the great ones. Hunt as one.",
	"c22": "Mark the land, then gather the pack at Howl Point.",
	"c15": "They come for the den tonight. Hold it.",
	"c16": "Rivals want this valley. Drive them out.",
	"c23": "You are the elder. Walk the old paths.",
	"c24": "The longest night. Keep the den safe.",
	"c25": "One last winter hunt.",
}

const WHEEL := [
	["rally", "Rally"], ["hold", "Hold"], ["scout", "Scout ahead"],
	["drive", "Drive"], ["flank", "Flank"], ["strike", "Strike"], ["guard", "Guard"],
]

var info = null
var home
var engine
var setup := {}                      # how the running mission was built (saved, rebuilds it on Resume)
var camp := {"renown": 0, "done": {}, "quick": {"type": "hills", "role": "leader"}}
var started := false
var result_recorded := false
var over_t: float = 0.0

var field: Control
var hud: Control
var end_dialog: Control
var terrain: Control                 # the ground, drawn through the terrain shader
var height_tex: ImageTexture
var info_tex: ImageTexture
var terrain_key: String = ""
var map_cols := PackedColorArray()   # minimap / fog colour per fog cell
var flakes: Array = []               # snowfall: [screen pos, speed, size, layer, phase]
var prints: Array = []               # footprints in snow: [pos, age, side]
var print_t: float = 0.0
var breath_t: float = 0.0
var cam_prev := Vector2.ZERO
var wind: float = 0.0
var chunks := {}                     # Vector2i -> Array of [texture, pos, scale]
var cam := Vector2.ZERO
var zoom: float = 1.0
## View levels (owner 2026-12-12: "above and behind, 45 degrees, or even lower"): the ground is seen from
## higher or lower. tilt 1.0 = straight down; lower values squash the world's depth, so the far ground
## packs in toward the horizon the way an angled camera sees it. The painted animals lie flat on the ground.
# 2D views before the 3D world: const VIEWS := [["Top", 1.0], ["Angled", 0.72], ["Low", 0.5]]
## 3D cameras (owner 2026-12-12: both, switchable): behind the hero, or high at 50°, north up.
const VIEWS := [["Behind", 1.0], ["High", 1.0]]
const ZOOMS := [0.7, 0.85, 1.0, 1.25, 1.55]
const VIEW_PATH := "user://wolf_pack_view.json"
var view_i: int = 0
var zoom_i: int = 2
## Turning (owner 2026-12-15: "when i touch left or right, the animal turns a lot, then the camera turns to
## catch up"): in the Behind view the stick is read from the camera, so a sideways push snapped the wolf
## sideways, the camera swung after it and the push pointed further round again. Now the wolf turns toward
## the push at most this many degrees a second (0 = at once, the old way); picked in Options.
const TURNS := [["Gentle", 75.0], ["Medium", 115.0], ["Brisk", 170.0], ["Instant", 0.0]]
const TURN_STILL := 1.8   # standing, a wolf pivots this much quicker
var turn_i: int = 1
var _turn_sign: float = 0.0
## Display (owner 2026-12-16: "a way to adjust the graphics to improve game quality / not lose FPS (like lowering
## view distance)"): quality and view distance, indexes into world.QUALITY / world.VIEW_DIST; saved with the view.
var gfx_q: int = 1
var view_d: int = 1
## Gamepad (owner 2026-12-16: "make sure its ready for the joystick"; STANDARDS §19e). The shared Pad turns the
## left stick, A B X Y and RT into Move, Bite, Sprint, Sense, Howl (APK side, app 0.51+). On a computer the Pad
## is shown only while a gamepad drives (`joy_mode`; it draws nothing then) and a mouse click hands play back
## to the keys. The rest the game reads itself: Start pause, View map, LB sneak, RB zoom, right stick camera,
## B closes the map, and with the wheel open the left stick points at a call and A gives it.
var joy_mode := false
var _joy_prev := {}                  # gamepad button -> held last frame
var wheel_joy := Vector2(-1, -1)     # the wheel point the left stick picks (-1 = the mouse)
const JOY_CAM_SPEED := 2.4           # right stick: camera turn, radians a second at full push
var tilt: float = 1.0
var view_btn: Button
var zoom_btn: Button
var puffs: Array = []                # [pos, age, colour]
## Effects (2026-11-25 visual overhaul, merged onto the campaign build 2026-11-30): soft world
## particles and rings, and the air.
var fx: Array = []                   # [pos, vel, age, life, colour, size0, size1, drag]
var rings: Array = []                # [pos, age, life, colour, radius]
var motes: Array = []                # [screen pos, vel, phase, kind]
var atmo: Control
var dust_t: float = 0.0
var _shake_off := Vector2.ZERO        # this frame's screen shake, for rotated sprites
var banner := ""
var banner_t: float = 0.0
var step_t: float = 0.0
var music_style := ""
var music_t: float = 0.0
var _bed: Node = null                # distant pack howls, a quiet loop while hunting
var touch_pad: Control = null
var pc_box: VBoxContainer = null      # a computer has no stick and round buttons: four small labelled ones (owner 2026-12-13)
var bite_pose: float = 0.0            # seconds the hero keeps snapping after a bite (the 3D world reads it)
var growl_t: float = 0.0              # until the next growl while the hero holds an animal
var _growl_i: int = 0
var hud_pause: Button = null          # the old pause button (hidden: the wolf icon opens the little menu now)
var emblem_btn: Button = null
var menu_pop: HBoxContainer = null
var menu_pop_t: float = 0.0
## The open world (2026-12-13): one land, saved on its own; Sable's tasks done so far.
const WORLD_PATH := "user://wolf_pack_world.json"
var world_n: int = 0
## The clean screen (owner 2026-12-13, "more like skyrim ... not much on the HUD"): a compass top centre, bars at
## the bottom that show only when they matter, and a map (M, or tap the compass) that holds only what was found.
const CLEAN_HUD := true
const PLACE_COL := {"den": Color("ffd27a"), "howl": Color("f4f1e6"), "water": Color("6cc4ff"), "fall": Color("bfe6ff"),
	"fish": Color("9ff0e0"), "pass": Color("ffb25a"), "danger": Color("ff6a5a"),
	"cave": Color("d8e4f0"), "carcass": Color("d9826a"), "berries": Color("e0557a"),
	# The big land's places (2026-12-16, third round).
	"landmark": Color("f0e2b6"), "lookout": Color("e6d7a8"), "oldden": Color("e8b878"), "spring": Color("8fdcff"),
	"plant": Color("b6f08a"), "border": Color("f2a07a"), "hunt": Color("f0c27a"), "migration": Color("f7d38a"),
	"hcamp": Color("ff8a6a"), "encounter": Color("c9a8ff"), "secret": Color("ffe27a"), "peak": Color("ffffff"),
	"trailhead": Color("e8eef6"), "bear": Color("c98a5a"),
	# The Saltwind Shore (2026-12-28).
	"lighthouse": Color("fff0b8"), "wreck": Color("c9a37a"), "hut": Color("9fd0d8"),
	# The Far Isles (2026-12-29).
	"beacon": Color("ffc070"), "hermitage": Color("d8d2c2"), "whale": Color("f2ecd8")}
const COMPASS_RANGE := 9000.0          # 6500 until the land doubled (2026-12-16); minor places show within half of it
const COMPASS_MAX := 28                # the nearest this many places on the map show on the compass
## The map (2026-12-16, owner: "the player can place a custom marker... the map can contain LOTS of discovered
## locations"): zoom 1..MAP_ZOOM_MAX round map_center, drag to move, tap to set your mark (tap it again to clear it).
const MAP_ZOOM_MAX := 6.0
var map_zoom := 1.0
var map_center := Vector2(-1, -1)      # world px at the middle of the map view (-1 = the wolf)
var _map_dirty := true
var _map_press := Vector2(-1, -1)      # where a press on the map began (screen px)
var _map_drag := false
var map_page := 0                     # 0 the land, 1 the pack (life layer, 2026-12-22)
var _map_btns := {}                    # button id -> Rect2 on screen (drawn by _draw_map)
var map_open := false
var map_ui: Control = null
var map_tex: ImageTexture = null
var _map_tex_key := ""
var compass_btn: Button = null
var found_t: float = 0.0             # seconds the "Discovered" line still shows
var found_name := ""
var found_head := ""                 # the small line above it: "Discovered" or "Skill"
const SKILL_NAMES := {"agility": "Agility", "strength": "Strength", "speed": "Swiftness", "sneak": "Sneak", "pack": "Pack"}
# const KINDS_ALL := 6               # deer, elk, bison, wild horse, rabbit, fish (until 2026-12-16)
const KINDS_ALL := 8                 # + snow hare, grouse (2026-12-16): the "One of Each" badge
var _bar_a := {}                     # bar id -> how visible it is now
var pack_show_t: float = 0.0          # seconds the pack's places stay marked after a howl
var sneak_on := false                 # Sneak is a switch (C, or its button); Ctrl held does the same; a sprint ends it
var sneak_btn: Button = null
var told_bed := false
var sleep_btn: Button = null          # 💤 Sleep (2026-12-17): shows when the wolf may lie down
var rest_lbl: Label = null            # "Rested +30% · 6:12"
var sleep_fade: ColorRect = null      # the screen goes dark while the wolf sleeps
var sleep_txt: Label = null
var howl_pose: float = 0.0            # seconds the hero still holds its head back (the 3D world reads it)
var _answer: Node = null              # the pack answering a howl
var intro_t: float = 0.0              # the first seconds of a mission: the emblem says what it shows
var hp_t: float = 0.0                 # health changed this recently
var _hp_seen: float = -1.0
var _head_tex: Texture2D = null
var pc_keys := {}                     # pad id (a / b / x / y) -> Button
var fog_tex: ImageTexture
var fog_t: float = 0.0
var wheel_open := false
var wheel_idle: float = 0.0
var howl_down: float = -1.0           # how long Howl has been held (-1 = not held)
var prev_howl := false
var prev_sense := false
var time_scale: float = 1.0
var shake: float = 0.0
var _hit_stop: float = 0.0           # seconds the land still stands nearly still after a heavy blow
var quote_i: int = 0
var quote_t: float = 0.0
var told_leader := false
## A calm screen (owner 2026-12-13: "the screen looked too busy... remove some of the UI"): the wolf
## emblem (health ring, stamina ring) is all that always shows. The goal line comes up for a few
## seconds when it changes; hunger shows when it changes or runs low; the map, place names, the pack's
## role marks and the prey's marks come up while Sense is on (the minimap stays in missions about the land).
var minimap: Control
var goal_t: float = 0.0               # seconds the goal line still shows
var _goal_seen := ""
var _goal_lines: Array = []
const WEATHER_SAY := {"clear": "The sky clears.", "cloudy": "Clouds roll in.",
	"fog": "Fog. Prey and people cannot see far: a good time to stalk.",
	"rain": "Rain. It hides your scent trail and your steps.",
	"storm": "A storm! People go indoors. Thunder covers your steps."}
var _rain_snd: AudioStreamPlayer
# The sea's sounds (2026-12-28, owner: "sea sounds"): made by tools/wolf_pack_sounds.py into games/wolf_pack/sfx/.
const SEA_DIR := "res://games/wolf_pack/sfx/"
const SEA_FAR := -0.6        # terrain.coast_at this far inland: the surf is just heard (about 250 m)
const GULL_CRIES := ["gull_1", "gull_2", "gull_3"]
var _sea_snd: AudioStreamPlayer      # the surf, louder toward the waterline
var _marsh_snd: AudioStreamPlayer    # reeds and lapping water, in the salt marsh
var _sea_streams := {}
var _gull_cry_t := 5.0
var _gull_last := -1
var _seal_cry_t := 3.0
var hunger_t: float = 0.0             # seconds the hunger paws still show
var _hunger_seen: float = -1.0
var _chase_id: int = -1               # the fleeing animal nearest the hero: the one whose stamina shows
# Quick Mission setup card state.
var q_type: int = 0                   # index into TYPE_ORDER; TYPE_ORDER.size() = Random
var q_role: int = 0                   # index into ROLE_ORDER
var _q_rows: VBoxContainer
var _q_blurb: Label

func _ready() -> void:
	if not "--script" in OS.get_cmdline_args():   # not under a tool run (hub.py boxes counted the film on the phone size)
		IntroFilm.maybe_play(self, "wolf_pack", "res://games/wolf_pack/intro.ogv")   # owner 2026-12-16: "Wolf Cub and the Fireflies", opened from the hub only
	Orientation.lock_landscape()
	preload("res://scripts/games/wolf_pack/wolf_pack_i18n.gd").install(self)
	engine = E.new()
	_migrate_old_save()
	_camp_load()
	# Cloud progress (STANDARDS §18, 2026-12-16): the campaign file (missions won, renown) follows the account.
	# The open world's save (fog of war, herds) stays on the device: too big to mirror every few seconds.
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("wolf_pack", CAMP_PATH, _camp_score, _camp_load)
		add_child(cloud)
	quote_i = randi() % HELP.QUOTES.size()
	_build_ui()
	var m = get_node_or_null("/root/Music")
	if m and m.has_method("prepare"):
		m.prepare("calm", 0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

# ---------- campaign progress ----------

## The first slice saved a hunt without a "setup": it can't be rebuilt now, so drop it.
func _migrate_old_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var d = SaveUtil.read(SAVE_PATH)
		if not (d is Dictionary) or not d.has("setup"):
			SaveUtil.delete(SAVE_PATH)

func _exit_tree() -> void:
	if prep != null:
		prep.join(true)
		prep = null
	_dip_remove()
	IntroFilm.note_exit(get_tree(), "wolf_pack")   # 🏠 Home reloads the scene: no film then

func _camp_load() -> void:
	var d = SaveUtil.read(CAMP_PATH)
	if d is Dictionary:
		camp.renown = int(d.get("renown", 0))
		camp.done = d.get("done", {})
		var q = d.get("quick", {})
		if q is Dictionary and Data.MAP_TYPES.has(q.get("type", "")) and Data.PLAY_ROLES.has(q.get("role", "")):
			camp.quick = {"type": q.type, "role": q.role}
	var qt: String = camp.quick.type
	q_type = maxi(0, Data.TYPE_ORDER.find(qt))
	q_role = maxi(0, Data.ROLE_ORDER.find(str(camp.quick.role)))

func _view_button(txt: String, top: float, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	add_child(b)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -96
	b.offset_right = -16
	b.offset_top = top
	b.offset_bottom = top + 60.0
	b.pressed.connect(cb)
	return b

## ⚙ Options, the game's own part: where the camera sits and how close.
func _add_options(body: Control) -> void:
	body.add_child(home.section("Camera"))
	var names: Array = []
	for v in VIEWS:
		names.append(v[0])
	body.add_child(home.choice_row(names, view_i, _pick_view))
	body.add_child(home.section("Zoom"))
	var zn: Array = []
	for z in ZOOMS:
		zn.append("%d%%" % int(float(z) * 100.0))
	body.add_child(home.choice_row(zn, zoom_i, _pick_zoom))
	body.add_child(home.section("Turning"))
	var tn: Array = []
	for t in TURNS:
		tn.append(t[0])
	body.add_child(home.choice_row(tn, turn_i, _pick_turn))
	if USE_3D:
		body.add_child(home.section("Display"))
		var qn: Array = []
		for q in WpWorld.QUALITY:
			qn.append(tr(str(q[0])))
		body.add_child(home.choice_row(qn, gfx_q, _pick_quality))
		var dn: Array = []
		for d in WpWorld.VIEW_DIST:
			dn.append(tr(str(d[0])))
		body.add_child(home.section("View distance"))
		body.add_child(home.choice_row(dn, view_d, _pick_view_dist))
		var hint := _label(tr("Lower settings run smoother on older phones. Far views cost the most."), 16, Color(0.8, 0.84, 0.9))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(hint)
	body.add_child(home.section("Controls"))
	var cl := _label(tr("Move: W A S D\nBite / Jump: Space\nSprint: Shift\nSense: E\nHowl: Q (hold for orders)\nSneak: C\nMap: M or Tab\nCamera: V     Zoom: Z") if _desktop() else tr("Move with the stick. The round buttons are Bite / Jump, Sprint, Sense and Howl (hold Howl for orders). Tap the compass for the map."), 18, Color(0.9, 0.92, 0.96))
	var gp := _label(tr("Gamepad: left stick moves, right stick turns the camera. A Bite / Jump, B or RT Sprint, X Sense, Y Howl (hold for orders: point with the stick, A to call). LB Sneak, RB Zoom, View Map, Start Pause."), 18, Color(0.9, 0.92, 0.96))
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.add_child(cl)
	gp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gp.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.add_child(gp)

func _pick_view(i: int) -> void:
	view_i = clampi(i, 0, VIEWS.size() - 1)
	_view_save()

func _pick_zoom(i: int) -> void:
	zoom_i = clampi(i, 0, ZOOMS.size() - 1)
	_view_save()

func _pick_turn(i: int) -> void:
	turn_i = clampi(i, 0, TURNS.size() - 1)
	_view_save()

func _pick_quality(i: int) -> void:
	gfx_q = clampi(i, 0, WpWorld.QUALITY.size() - 1)
	_view_save()
	_apply_gfx()

func _pick_view_dist(i: int) -> void:
	view_d = clampi(i, 0, WpWorld.VIEW_DIST.size() - 1)
	_view_save()
	_apply_gfx()

## The Display settings into the 3D world; quality Low also drops the edge smoothing (MSAA).
var _msaa_was := -1
func _apply_gfx() -> void:
	if world == null:
		return
	world.set_gfx(gfx_q, view_d)
	var vp := world.get_viewport()
	if vp != null:
		if _msaa_was < 0:
			_msaa_was = vp.msaa_3d
		vp.msaa_3d = Viewport.MSAA_DISABLED if gfx_q == 0 else _msaa_was

func _view_load() -> void:
	var d = SaveUtil.read(VIEW_PATH)
	if d is Dictionary:
		view_i = clampi(int(d.get("view", 0)), 0, VIEWS.size() - 1)
		zoom_i = clampi(int(d.get("zoom", 2)), 0, ZOOMS.size() - 1)
		turn_i = clampi(int(d.get("turn", 1)), 0, TURNS.size() - 1)
		# No picture setting saved yet: the game picks for the graphics chip (Low / Near on Intel HD / UHD, where Medium
		# ran at about 100 ms a frame; 2026-12-22). Once the player changes it, the choice is saved and kept.
		var au: Dictionary = WpWorld.auto_gfx() if not d.has("gfx") else {}
		gfx_q = clampi(int(d.get("gfx", au.get("quality", 1))), 0, WpWorld.QUALITY.size() - 1)
		view_d = clampi(int(d.get("dist", au.get("view", 1))), 0, WpWorld.VIEW_DIST.size() - 1)
	else:
		var au2: Dictionary = WpWorld.auto_gfx()
		gfx_q = int(au2.get("quality", 1))
		view_d = int(au2.get("view", 1))
	tilt = float(VIEWS[view_i][1])

func _view_save() -> void:
	SaveUtil.write(VIEW_PATH, {"view": view_i, "zoom": zoom_i, "turn": turn_i, "gfx": gfx_q, "dist": view_d})

func _cycle_view() -> void:
	view_i = (view_i + 1) % VIEWS.size()
	_view_save()
	banner_text_set(tr("View: %s") % tr(str(VIEWS[view_i][0])))

func _cycle_zoom() -> void:
	zoom_i = (zoom_i + 1) % ZOOMS.size()
	_view_save()
	banner_text_set(tr("Zoom: %d%%") % int(float(ZOOMS[zoom_i]) * 100.0))

func banner_text_set(msg: String) -> void:
	_show_banner(msg, 1.4)

## The visible world area in world units: depth is squashed by the tilt, so a lower camera sees more of it.
func _view_size() -> Vector2:
	if USE_3D:
		return Vector2(7000, 7000)   # 3D: the camera sees far; overlays cull themselves off screen
	return Vector2(size.x / zoom, size.y / (zoom * tilt))

## Called by the 3D world (wolf_pack_wild3d.gd) when the wolf stayed on a fleeing butterfly's tail.
func butterfly_chased() -> void:
	_show_banner(tr("You chased a butterfly!"), 1.8)
	if info:
		info.add("Butterflies chased")

func _camp_save() -> void:
	SaveUtil.write(CAMP_PATH, camp)
	if cloud:
		cloud.saved()

## Progress for the cloud's "keep the copy with more": missions won first, then renown.
func _camp_score(d: Dictionary) -> int:
	var done = d.get("done", {})
	return (done.size() if done is Dictionary else 0) * 100000 + int(d.get("renown", 0))

## The hero's standing: the rank of the next mission to play (the story, not a renown score).
func _rank() -> int:
	var r := int(Data.MISSIONS[_next_mission()].get("rank", 0))
	# Missions added to an earlier act later on (2026-12-13) must not take a rank away again.
	for m in Data.MISSIONS:
		if camp.done.has(m.id):
			r = maxi(r, int(m.get("rank", 0)))
	return r

## Index of the first campaign mission not won yet (the last one once all are).
func _next_mission() -> int:
	for i in Data.MISSIONS.size():
		if not camp.done.has(Data.MISSIONS[i].id):
			return i
	return Data.MISSIONS.size() - 1

func _stars_of(id: String) -> int:
	var d = camp.done.get(id, null)
	return int(d.get("stars", 0)) if d is Dictionary else 0

func _stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

# ---------- UI ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.color = Color(0.05, 0.06, 0.08)
	add_child(backdrop)
	if USE_3D:
		var vc := SubViewportContainer.new()
		vc.stretch = true
		vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vc)
		vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view3d = SubViewport.new()
		view3d.own_world_3d = true
		# MSAA loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52: every 3D game died
		# ~2 s into play; off = no crash, checked on the phone 2026-12-13), so those phones go without it.
		var msaa_gpu := RenderingServer.get_video_adapter_name()
		view3d.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in msaa_gpu and msaa_gpu.to_int() < 700) else Viewport.MSAA_2X
		vc.add_child(view3d)
		world = WpWorld.new()
		view3d.add_child(world)
		world.setup(self)
	warm = Warm.new()
	add_child(warm)
	terrain = Control.new()
	terrain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	terrain.material = mat
	terrain.draw.connect(_draw_terrain)
	add_child(terrain)
	terrain.visible = not USE_3D
	field = Control.new()
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	field.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	field.draw.connect(_draw_field)
	add_child(field)
	atmo = Control.new()
	atmo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmo.draw.connect(_draw_atmo)
	add_child(atmo)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	add_child(pause_btn)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.offset_left = -80
	pause_btn.offset_right = -16
	pause_btn.offset_top = 28
	pause_btn.offset_bottom = 84
	pause_btn.modulate.a = 0.75
	pause_btn.pressed.connect(_on_pause)
	# Owner 2026-12-13: "have the player click the wolf icon on the top left, for the pause button and
	# menu/options button to pop out". The corner button stays in the tree, hidden.
	pause_btn.visible = false
	hud_pause = pause_btn
	# The 👁 view and 🔍 zoom buttons left the screen (2026-12-13, less on it): ⚙ Options has both, keys V / Z too.
	# view_btn = _view_button("👁", 100.0, _cycle_view)
	# zoom_btn = _view_button("🔍", 172.0, _cycle_zoom)
	_view_load()
	_apply_gfx()
	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.position = Vector2(14, 122)
	minimap.modulate.a = 0.0
	minimap.draw.connect(_draw_minimap_ctl)
	add_child(minimap)
	compass_btn = Button.new()   # the compass is the map's button on a phone
	compass_btn.flat = true
	compass_btn.focus_mode = Control.FOCUS_NONE
	compass_btn.set_meta("sfx", "")
	compass_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	compass_btn.size = Vector2(560, 52)
	compass_btn.visible = false
	compass_btn.pressed.connect(_toggle_map)
	add_child(compass_btn)
	map_ui = Control.new()
	map_ui.z_index = 40
	map_ui.visible = false
	map_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	map_ui.draw.connect(_draw_map)
	map_ui.gui_input.connect(_map_input)
	add_child(map_ui)
	map_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_pad()
	_add_emblem_menu()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S1 Corner Ghost; colours: dusk and pine.
		"landing": "ghost",
		"landing_style": MenuStyles,
		"title_colors": [Color("eef3f8"), Color("a8c4e0"), Color("eef3f8"), Color("c9d8e8")],
		"landing_colors": [Color("0a1020"), Color("23324a")],
		"landing_stars": 90,
		"menu_color": Color("ffd98a"),
		"help": HELP,
		"info": info,
		"accent": Color("8fb4d8"),
		"solo_heading": "Hunt",
		# (The quote and the drawn moon-and-howlers logo left the Landing 2026-12-13: the owner's picture has the
		# name and the wolf painted in, and they sat on top of it. The quote still shows on the result card.)
		# "subtitle": _quote_line(quote_i),
		# "logo": _draw_home_logo,
		"subtitle": "",
		# Owner art 2026-12-13 (Gemini/ChatGPT): the wolf on the rock under the moon, the name painted in.
		"art": "res://games/wolf_pack/art/landing_bg.jpg",
		#"art_title": [0.03, 0.25],
		# 2026-12-22 audit: the painted name sits at 0.17-0.40 of the picture's height (the picture was moved down
		# when the sky strip went on top; the old band was never updated). The Corner Ghost layout does not read the
		# band, so the first menu line sat on the painted "S": "title_scale" makes the (hidden) title's place tall
		# enough that the lines start under the painted name. _fit_landing_art keeps the name whole on a phone.
		"art_title": [0.17, 0.40],
		"title_scale": 1.52,
		"landing_art": true,
		"landing_art_alpha": 0.92,
		"hide_title": true,
		# ⚡ Quick Play = one more Quick Mission the way you chose last time.
		# (The ⚡ Quick Mission line left the Landing 2026-12-13 to make room for the open world: one PLAY and two
		# more is the rule. It is one tap further, on the Quick Mission card.)
		# "modes": [{"key": "quick", "text": "⚡ Quick Mission", "sub": "A new mission, same map type and role as last time", "action": _quick_start_last}],
		"modes": [],
		"play": [
			# Owner 2026-12-13: "loose quick mission and campaign. it should just be Start new world & Continue (if
			# applicable), and options". Continue is the kit's Resume line (it shows while a world is saved). The
			# Campaign and Quick Mission code stays; only their Landing lines are switched off.
			{"text": "🌍 Start new world", "sub": "A fresh land. Sable teaches you the first steps", "action": _ask_new_world, "card": true},
			# {"text": "🐾 Roam Stonewater", "sub": "One wild land. Sable gives you tasks at Howl Point", "action": _start_world},
			# {"text": "🐺 Campaign", "sub": "Rise through the pack, mission by mission", "action": _open_campaign, "card": true},
			# {"text": "🗺 Quick Mission", "sub": "Pick a map type and a role", "action": _open_quick, "card": true},
		],
		"save_path": WORLD_PATH,
		"resume_label": "Continue",   # owner 2026-12-13: "Say Continue" (one saved world, not a paused round)
		"resume": _start_world,
		"resume_text": _resume_text,
		"restart": _restart,
		"helps": [{"text": "🍖 Meal", "how": "Fills the pack's hunger bar.", "action": _help_meal}],
		"options": _add_options,
		"board": "none",
		# 2026-12-22 audit (STANDARDS 6, 19f): the old pause menu was eight boxed buttons. Now RESUME in the one box,
		# the rest bare words, and one RECORDS screen.
		"records": true,
		"pause": "carousel", "pause_plain": true,
	})
	add_child(home)
	warm.card({"title": tr("Waking the valley…"), "color": Color("ffd9a0"), "dark": Color("0b0f16"), "art": LANDING_ART, "top": 0.72}, warm, home)
	_prep_ahead()
	get_viewport().size_changed.connect(_fit_landing_art_later)
	_fit_landing_art_later()
	if info:
		add_child(info)
		# The floating ? tab is built a moment later, and the Landing pauses this node: a little clock that keeps
		# running takes it away there too.
		var tk := Timer.new()
		tk.wait_time = 0.15
		tk.process_mode = Node.PROCESS_MODE_ALWAYS
		tk.timeout.connect(_drop_help_tab)
		add_child(tk)
		tk.start()

## A computer with a keyboard and no touch screen. WOLF_TOUCH=1 shows the phone's controls on a PC (for pictures).
func _desktop() -> bool:
	if OS.get_environment("WOLF_TOUCH") == "1":
		return false
	return OS.has_feature("pc") and not DisplayServer.is_touchscreen_available()

func _key_style(bg: Color, rim: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.91, 0.86, 0.75, rim)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	return sb

## The computer's controls: four small buttons down the right edge, each with its action and its key.
## They can be clicked and held (Howl held = the command wheel), the keys do the same.
func _add_pc_keys() -> void:
	pc_box = VBoxContainer.new()
	pc_box.add_theme_constant_override("separation", 6)
	add_child(pc_box)
	for spec in [["a", "Bite / Jump", "Space"], ["b", "Sprint", "Shift"], ["x", "Sense", "E"], ["y", "Howl", "Q"]]:
		var b := Button.new()
		b.text = "%s  ·  %s" % [tr(spec[1]), spec[2]]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 38)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("sfx", "")
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86, 0.9))
		b.add_theme_stylebox_override("normal", _key_style(Color(0.03, 0.05, 0.08, 0.45), 0.25))
		b.add_theme_stylebox_override("hover", _key_style(Color(0.08, 0.1, 0.14, 0.6), 0.45))
		b.add_theme_stylebox_override("pressed", _key_style(Color(0.45, 0.34, 0.12, 0.8), 0.8))
		pc_box.add_child(b)
		pc_keys[spec[0]] = b
	sneak_btn = _sneak_button("%s  ·  C" % tr("Sneak"))
	sneak_btn.custom_minimum_size = Vector2(150, 38)
	pc_box.add_child(sneak_btn)
	var mb := Button.new()
	mb.text = "%s  ·  M" % tr("Map")
	mb.focus_mode = Control.FOCUS_NONE
	mb.custom_minimum_size = Vector2(150, 38)
	mb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	mb.set_meta("sfx", "")
	mb.add_theme_font_size_override("font_size", 16)
	mb.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86, 0.9))
	mb.add_theme_stylebox_override("normal", _key_style(Color(0.03, 0.05, 0.08, 0.45), 0.25))
	mb.add_theme_stylebox_override("hover", _key_style(Color(0.08, 0.1, 0.14, 0.6), 0.45))
	mb.add_theme_stylebox_override("pressed", _key_style(Color(0.45, 0.34, 0.12, 0.8), 0.8))
	mb.pressed.connect(_toggle_map)
	pc_box.add_child(mb)
	pc_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	pc_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pc_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pc_box.visible = false

func _drop_help_tab() -> void:
	if info and "tab_button" in info and is_instance_valid(info.tab_button):
		info.tab_button.queue_free()

## The wolf icon is a button: a tap brings out Pause and Options beside it for a few seconds.
func _add_emblem_menu() -> void:
	emblem_btn = Button.new()
	emblem_btn.flat = true
	emblem_btn.focus_mode = Control.FOCUS_NONE
	emblem_btn.set_meta("sfx", "")
	for st in ["normal", "hover", "pressed", "focus"]:
		emblem_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	add_child(emblem_btn)
	emblem_btn.position = Vector2(14, 26)
	emblem_btn.size = Vector2(96, 96)
	emblem_btn.pressed.connect(_toggle_menu_pop)
	emblem_btn.visible = false
	menu_pop = HBoxContainer.new()
	menu_pop.add_theme_constant_override("separation", 22)
	add_child(menu_pop)
	#menu_pop.position = Vector2(116, 50)
	menu_pop.position = Vector2(18, 128)   # under the round button: beside it, it covered the compass frame's wolf (2026-12-22)
	for spec in [["⏸  " + tr("Pause"), _pop_pause], ["⚙  " + tr("Options"), _pop_options]]:
		var b := Button.new()
		b.text = str(spec[0])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 48)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
		# 2026-12-22 audit (STANDARDS 19f, at most 3 boxes a screen): bare words with a dark outline, gold when pressed.
		#b.add_theme_stylebox_override("normal", _key_style(Color(0.04, 0.06, 0.1, 0.85), 0.5))
		#b.add_theme_stylebox_override("hover", _key_style(Color(0.1, 0.13, 0.18, 0.92), 0.8))
		#b.add_theme_stylebox_override("pressed", _key_style(Color(0.45, 0.34, 0.12, 0.95), 0.9))
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.1, 0.95))
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_hover_color", Color("ffd98a"))
		b.add_theme_color_override("font_pressed_color", Color("ffd24a"))
		b.pressed.connect(spec[1])
		menu_pop.add_child(b)
	menu_pop.visible = false

func _toggle_menu_pop() -> void:
	menu_pop.visible = not menu_pop.visible
	menu_pop_t = 5.0

func _pop_pause() -> void:
	menu_pop.visible = false
	_on_pause()

func _pop_options() -> void:
	menu_pop.visible = false
	_on_pause()
	if home.has_method("_show_options"):
		home._show_options()

## Sneak is a switch: on until tapped again, or until a sprint.
func _sneak_button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.set_meta("sfx", "")
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86, 0.9))
	b.add_theme_color_override("font_pressed_color", Color(1, 0.95, 0.8))
	b.add_theme_stylebox_override("normal", _key_style(Color(0.03, 0.05, 0.08, 0.45), 0.25))
	b.add_theme_stylebox_override("hover", _key_style(Color(0.08, 0.1, 0.14, 0.6), 0.45))
	b.add_theme_stylebox_override("pressed", _key_style(Color(0.2, 0.36, 0.24, 0.85), 0.85))
	b.toggled.connect(_set_sneak)
	return b

## Sleep (2026-12-17): a button that shows when the wolf may lie down, the Rested line, and the dark screen.
func _add_sleep_ui() -> void:
	sleep_btn = Button.new()
	sleep_btn.text = "💤 " + tr("Sleep") + ("  ·  R" if _desktop() else "")
	sleep_btn.focus_mode = Control.FOCUS_NONE
	sleep_btn.custom_minimum_size = Vector2(170, 46)
	sleep_btn.set_meta("sfx", "")
	sleep_btn.add_theme_font_size_override("font_size", 19)
	sleep_btn.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86, 0.95))
	sleep_btn.add_theme_stylebox_override("normal", _key_style(Color(0.06, 0.08, 0.16, 0.6), 0.45))
	sleep_btn.add_theme_stylebox_override("hover", _key_style(Color(0.1, 0.12, 0.22, 0.7), 0.6))
	sleep_btn.add_theme_stylebox_override("pressed", _key_style(Color(0.2, 0.24, 0.45, 0.85), 0.85))
	sleep_btn.pressed.connect(_try_sleep)
	sleep_btn.visible = false
	add_child(sleep_btn)
	sleep_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 0)
	sleep_btn.offset_top = -150
	sleep_btn.offset_bottom = -104
	sleep_btn.offset_left = -85
	sleep_btn.offset_right = 85
	rest_lbl = Label.new()
	rest_lbl.add_theme_font_size_override("font_size", 15)
	rest_lbl.add_theme_color_override("font_color", Color("cfe0ff"))
	rest_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	rest_lbl.add_theme_constant_override("outline_size", 4)
	rest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rest_lbl.visible = false
	add_child(rest_lbl)
	rest_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 0)
	rest_lbl.offset_top = -96
	rest_lbl.offset_bottom = -76
	rest_lbl.offset_left = -200
	rest_lbl.offset_right = 200
	sleep_fade = ColorRect.new()
	sleep_fade.color = Color(0.01, 0.015, 0.04, 0.0)
	sleep_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sleep_fade)
	sleep_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sleep_txt = Label.new()
	sleep_txt.add_theme_font_size_override("font_size", 24)
	sleep_txt.add_theme_color_override("font_color", Color("e8e4d8"))
	sleep_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sleep_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sleep_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sleep_txt.modulate.a = 0.0
	sleep_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sleep_fade.add_child(sleep_txt)
	sleep_txt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)

func _update_sleep_ui() -> void:
	if sleep_btn == null or engine == null:
		return
	var b = engine.bed
	var can: bool = b != null and started and not map_open and not wheel_open and b.why_not_sleep() == "" and sleep_fade.color.a < 0.05
	sleep_btn.visible = can
	var k: float = engine.rested()
	rest_lbl.visible = k > 0.0 and not map_open
	if rest_lbl.visible:
		var t: int = int(b.rested_t)
		rest_lbl.text = "%s +%d%%  ·  %d:%02d" % [tr("Rested"), int(round(k * 100.0)), t / 60, t % 60]

func _try_sleep() -> void:
	if engine == null or engine.bed == null or not started or engine.is_over():
		return
	match engine.bed.why_not_sleep():
		"danger":
			_show_banner(tr("Not now: danger is near."), 2.0)
			return
		"awake":
			_show_banner(tr("Not tired yet: sleep at night, or when worn out."), 2.2)
			return
		"moving", "busy":
			return
	var ev: Array = []
	engine.bed.sleep(ev)
	_handle(ev)

func _on_slept(r: Dictionary) -> void:
	var tier: int = int(r.tier)
	var line: String
	if tier == 0:
		line = tr("You wake stiff and cold: a den would rest you better.")
	else:
		line = tr("Rested +%d%% for %d min: energy back faster, sprints cheaper, hunger and thirst slower.") % [int(round(float(r.k) * 100.0)), int(round(float(r.secs) / 60.0))]
		if tier == 1 and engine.bed.in_home_den(engine.hero.p):
			line += "\n" + tr("Gather grass, moss, boughs, fur and down for a bed.")
	sleep_txt.text = "%s\n\n%s\n\n%s" % [tr("Morning") if bool(r.night) else tr("A short nap"), tr(str(r.name)), line]
	var tw := create_tween()
	tw.tween_property(sleep_fade, "color:a", 0.96, 0.8)
	tw.parallel().tween_property(sleep_txt, "modulate:a", 1.0, 0.8)
	tw.tween_interval(2.6)
	tw.tween_property(sleep_fade, "color:a", 0.0, 1.2)
	tw.parallel().tween_property(sleep_txt, "modulate:a", 0.0, 0.9)
	SoundLib.play(self, "rpg/cloth", -10.0)
	if info:
		info.add("Nights slept")
		info.high("Best sleep", tier)
	_map_dirty = true
	_save_game()

func _set_sneak(on: bool) -> void:
	sneak_on = on

func _add_pad() -> void:
	_add_sleep_ui()
	if _desktop():
		_add_pc_keys()
		_make_pad()
		return
	# Phones: the four round buttons are taken, so Sneak is a small switch beside them.
	sneak_btn = _sneak_button(tr("Sneak"))
	sneak_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	sneak_btn.add_theme_font_size_override("font_size", 18)
	add_child(sneak_btn)
	sneak_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sneak_btn.offset_left = -486
	sneak_btn.offset_right = -372
	sneak_btn.offset_top = -84
	sneak_btn.offset_bottom = -32
	sneak_btn.visible = false
	_make_pad()

func _make_pad() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	touch_pad = load(PAD_PATH).new()
	touch_pad.layout_override = "stick_4"
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(touch_pad)
	for part in ["pause", "info"]:
		touch_pad.set_hidden(part, true)
	touch_pad.set_state("a", {"glyph": "bolt", "sub": tr("Bite")})
	touch_pad.set_state("b", {"sub": tr("Sprint")})
	touch_pad.set_state("x", {"sub": tr("Sense")})
	touch_pad.set_state("y", {"sub": tr("Howl")})
	if "joy_map" in touch_pad:
		touch_pad.joy_map = {"fire": "b"}   # RT sprints too (older apps have no joy_map)
	touch_pad.visible = false

# ---------- cards: campaign, briefing, quick mission ----------

func _label(text: String, size_px: int = 22, color: Color = Color(0.9, 0.93, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _open_campaign() -> void:
	var parts: Array = home.card("🐺 " + tr("Campaign"))
	var card: Control = parts[0]
	var body: Control = parts[1]
	var nxt_i := _next_mission()
	var r := _rank()
	var rk: Dictionary = Data.rank(r)
	body.add_child(_label("%s: %s" % [tr("Rank"), tr(rk.name)], 34, Color("ffd98a")))
	body.add_child(_label(tr("Renown %d") % int(camp.renown), 20, Color(0.75, 0.82, 0.95)))
	var have: Array = []
	for g in rk.gain:
		have.append("• " + tr(g))
	body.add_child(_label(tr("This rank:") + "\n" + "\n".join(have), 19))
	var roster: Array = []
	for ro in Data.rank(r).roster:
		roster.append(tr(E.ROLES[ro].name) + " (" + tr(_role_label(ro)) + ")")
	body.add_child(_label(tr("Your pack:") + " " + (", ".join(roster) if roster.size() > 0 else tr("Alone")), 19))
	body.add_child(HSeparator.new())
	var act := 0
	for i in Data.MISSIONS.size():
		var m: Dictionary = Data.MISSIONS[i]
		if int(m.act) != act:
			act = int(m.act)
			body.add_child(_label(tr("Act") + " " + tr(Data.ACTS[act]), 26, Color("ffd98a")))
		var unlocked: bool = i <= nxt_i or camp.done.has(m.id)
		var txt := "%d. %s    %s\n%s" % [i + 1, tr(m.title), _stars_text(_stars_of(m.id)) if camp.done.has(m.id) else "", tr(Data.MAPS[m.map].name)]
		if not unlocked:
			txt = "🔒 %d. %s" % [i + 1, tr(m.title)]
		var b: Button = HomeKit.neon_button(txt, HomeKit.BUTTON, 22, 76)
		b.disabled = not unlocked
		b.pressed.connect(_open_briefing.bind(i))
		body.add_child(b)
	home.show_card(card)

func _role_label(ro: String) -> String:
	return {"chaser": "Chaser", "attacker": "Striker", "scout": "Scout", "guardian": "Guardian", "leader": "Leader"}.get(ro, ro)

func _objective_text(o: Dictionary, have: int = -1) -> String:
	var need: int = int(o.get("n", o.get("pct", o.get("secs", 1))))
	var h: String = "" if have < 0 else "%d/%d" % [have, need]
	match str(o.t):
		"hunt":
			var what: String = tr(Data.SPECIES[o.sp].name) if o.has("sp") else tr("prey")
			return tr("Catch %s: %s") % [what, h if h != "" else str(need)]   # "Bring down ..." until 2026-12-13
		"scout":
			return tr("Explore the land: %s%%") % (h if h != "" else str(need))
		"mark":
			return tr("Scent posts marked: %s") % (h if h != "" else str(need))
		"reach":
			return tr("Reach the Howl Point with your pack")
		"rivals":
			return tr("Drive off rival wolves: %s") % (h if h != "" else str(need))
		"defend":
			return tr("Defend the den for %s s") % (h if h != "" else str(need))
		"orders":
			return tr("Follow the alpha's orders")
		"spot":
			return tr("Find prey with Sense: %s") % (h if h != "" else str(need))
		"report":
			return tr("Report back: howl at the den")
		"duel":
			return tr("Make the alpha yield")
	return str(o.t)

func _open_briefing(i: int) -> void:
	var m: Dictionary = Data.MISSIONS[i]
	var parts: Array = home.card("%d. %s" % [i + 1, tr(m.title)])
	var card: Control = parts[0]
	var body: Control = parts[1]
	var column: Control = parts[2]
	body.add_child(_label(tr(Data.MAPS[m.map].name) + " · " + tr(Data.MAP_TYPES[Data.MAPS[m.map].type].name), 22, Color("a8c4e0")))
	if m.has("intro"):
		body.add_child(_label(tr(m.intro), 22, Color("e8dcc0")))
	body.add_child(_label(tr(m.brief), 24))
	body.add_child(HSeparator.new())
	body.add_child(_label(tr("Goals"), 26, Color("ffd98a")))
	for o in m.objectives:
		body.add_child(_label("🎯 " + _objective_text(o), 22))
	var par: int = int(m.par)
	body.add_child(HSeparator.new())
	body.add_child(_label("★ " + tr("Finish the mission"), 20))
	body.add_child(_label("★ " + tr("Finish in %d:%02d") % [par / 60, par % 60], 20))
	body.add_child(_label("★ " + tr("No wolf goes down"), 20))
	var rank_now := int(m.get("rank", 0))
	body.add_child(_label(tr("You go in as: %s") % tr(Data.rank(rank_now).name), 20, Color(0.75, 0.82, 0.95)))
	if camp.done.has(m.id):
		var best: float = float(camp.done[m.id].get("best", 0))
		body.add_child(_label(tr("Best: %s, %d:%02d") % [_stars_text(_stars_of(m.id)), int(best) / 60, int(best) % 60], 20, Color(0.7, 0.9, 0.7)))
	var go: Button = HomeKit.neon_button("▶ " + tr("Start"), HomeKit.GO, 30, 76)
	go.pressed.connect(_begin_campaign.bind(card, m.id))
	column.add_child(go)
	home.show_card(card)

func _begin_campaign(card: Control, id: String) -> void:
	home.close_card(card)
	home.play_now(_start_setup.bind({"kind": "campaign", "mission": id, "rank": int(Data.mission(id).get("rank", 0))}))

func _open_quick() -> void:
	var parts: Array = home.card("🗺 " + tr("Quick Mission"))
	var card: Control = parts[0]
	var body: Control = parts[1]
	var column: Control = parts[2]
	body.add_child(_label(tr("Pick a map type and a role. The game builds a short mission on a new map."), 22))
	body.add_child(home.section("Map type"))
	_q_rows = VBoxContainer.new()
	_q_rows.add_theme_constant_override("separation", 10)
	body.add_child(_q_rows)
	_q_blurb = _label("", 20, Color(0.75, 0.9, 0.75))
	body.add_child(_q_blurb)
	_q_refresh()
	var go: Button = HomeKit.neon_button("▶ " + tr("Start"), HomeKit.GO, 30, 76)
	go.pressed.connect(_begin_quick.bind(card))
	column.add_child(go)
	home.show_card(card)

## Rebuilds both choice rows (a toggle group per row would leave one selected in each).
func _q_refresh() -> void:
	for c in _q_rows.get_children():
		c.queue_free()
	var names1: Array = []
	var names2: Array = []
	var all_types: Array = []
	for t in Data.TYPE_ORDER:
		all_types.append(Data.MAP_TYPES[t].name)
	all_types.append("Random")
	for i in all_types.size():
		(names1 if i < 4 else names2).append(all_types[i])
	_q_rows.add_child(home.choice_row(names1, q_type if q_type < 4 else -1, _q_pick_type_a))
	_q_rows.add_child(home.choice_row(names2, q_type - 4 if q_type >= 4 else -1, _q_pick_type_b))
	_q_rows.add_child(home.section("Your role"))
	var rn: Array = []
	for ro in Data.ROLE_ORDER:
		rn.append(Data.PLAY_ROLES[ro].name)
	_q_rows.add_child(home.choice_row(rn, q_role, _q_pick_role))
	var tline := tr("Random: a different map type every time.")
	if q_type < Data.TYPE_ORDER.size():
		var ty: Dictionary = Data.MAP_TYPES[Data.TYPE_ORDER[q_type]]
		tline = "%s %s: %s" % [ty.icon, tr(ty.name), tr(ty.blurb)]
	var pr: Dictionary = Data.PLAY_ROLES[Data.ROLE_ORDER[q_role]]
	_q_blurb.text = tline + "\n" + "%s %s: %s" % [pr.icon, tr(pr.name), tr(pr.blurb)]

func _q_pick_type_a(i: int) -> void:
	q_type = i
	_q_refresh()

func _q_pick_type_b(i: int) -> void:
	q_type = i + 4
	_q_refresh()

func _q_pick_role(i: int) -> void:
	q_role = i
	_q_refresh()

func _begin_quick(card: Control) -> void:
	home.close_card(card)
	home.play_now(_start_quick.bind(q_type, q_role))

func _start_quick(type_i: int, role_i: int) -> void:
	var ty: String = Data.TYPE_ORDER[randi() % Data.TYPE_ORDER.size()] if type_i >= Data.TYPE_ORDER.size() else Data.TYPE_ORDER[type_i]
	var ro: String = Data.ROLE_ORDER[role_i]
	# The next ⚡ Quick Mission uses the same choices (a Random type stays Random).
	camp.quick = {"type": Data.TYPE_ORDER[mini(type_i, Data.TYPE_ORDER.size() - 1)], "role": ro}
	_camp_save()
	_start_setup({"kind": "quick", "type": ty, "role": ro, "seed": randi() % 100000 + 1})

## The Landing's ⚡ Quick Play: another Quick Mission with the last choices.
func _quick_start_last() -> void:
	_start_quick(q_type, q_role)

# ---------- flow ----------

## "Start new world": at once when nothing is saved; with a world saved it asks first, because the old one is lost.
func _ask_new_world() -> void:
	var d = SaveUtil.read(WORLD_PATH)
	if not (d is Dictionary and d.has("engine")):
		home.play_now(_new_world)
		return
	var parts: Array = home.card(tr("Start new world"))
	var card: Control = parts[0]
	(parts[1] as Control).add_child(_label(tr("You already have a world. Starting a new one erases it: the places you found, the pass you opened and Sable's tasks."), 24))
	var go: Button = HomeKit.neon_button(tr("Erase it and start new"), HomeKit.GO, 28, 72)
	go.pressed.connect(_new_world_from.bind(card))
	(parts[2] as Control).add_child(go)
	home.show_card(card)

func _new_world_from(card: Control) -> void:
	home.close_card(card)
	home.play_now(_new_world)

func _new_world() -> void:
	SaveUtil.delete(WORLD_PATH)
	_start_world()

## The hub demo (owner 2026-12-24: "act 1"): the home valley and Sable's first three tasks. The West
## Pass (task 4) and every land behind a pass are the full game.
const DEMO_TASKS := 3
var _demo_t := -1.0   # > 0: the last banner is still up, then the Landing with the card

func _demo_over(n: int) -> bool:
	return n >= DEMO_TASKS and HomeKit.demo("wolf_pack")

## The open world: carries on from its own save, or begins with Sable's first lesson.
# ---------- a start without a standstill (2026-12-31) ----------

## The world is built in steps under the loading card. Not in the tests and tools (no screen, or run with --script):
## there everything is there when the call comes back, as it always was.
func _stepwise() -> bool:
	return force_slices or (USE_3D and DisplayServer.get_name() != "headless" and not "--script" in OS.get_cmdline_args())

## Behind the menu: the open world's land, on a thread, with the ground round the den and round where the wolf was saved.
func _prep_ahead() -> void:
	if not _stepwise():
		return
	warm.ahead(PLAIN, world.ones_steps.bind(PLAIN), world.ones, func() -> bool: return not started and not _film_on())
	if OS.has_feature("web"):
		return                          # one thread there: it would stand still in the menu instead
	var at: Array = [_den_of(Data.MAPS.home)]
	var d = SaveUtil.read(WORLD_PATH)
	if d is Dictionary and d.has("engine"):
		at.append(_saved_spot(d.engine))
	prep = Prep.new(world, Data.MAPS.home, at, true)
	prep.start()

## The film of the opening is on the screen (it would jerk while shaders are made).
func _film_on() -> bool:
	for n in get_children():
		if n is CanvasLayer and n.layer == 99:
			return true
	return false

func _den_of(map_raw: Dictionary) -> Vector2:
	return E.stretched({"grow": map_raw.get("grow", 1.0), "den": map_raw.den}).den

func _saved_spot(e: Dictionary) -> Vector2:
	var h = e.get("hero", [])
	return Vector2(float(h[0]), float(h[1])) if h is Array and h.size() > 1 else Vector2.ZERO

signal left                         # never sent: what waits for it is over

## The card goes up, and the land is waited for (or made now: another map, another spot).
func _load_land(map_raw: Dictionary, at: Vector2, leaves: bool) -> void:
	loading = true
	if not _stepwise():
		return
	warm.work(0.0)
	view3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world.sliced = true
	for i in 2:
		await get_tree().process_frame      # the card is on the screen
		if not is_inside_tree():
			await left                      # the player left the game meanwhile: this goes no further
	if prep == null or not prep.fits(map_raw, at):
		if prep != null:
			prep.join(true)
		prep = Prep.new(world, map_raw, [at], leaves)
		prep.start()
	while not prep.ready:
		warm.work(0.5 * float(prep.part))
		await get_tree().process_frame
		if not is_inside_tree():
			await left
	world.pre = prep
	warm.work(0.5)

## Everything stands: the driver gets its shaders ready, then the card goes.
func _loaded() -> void:
	loading = false
	if not _stepwise():
		Warm.hold = false
		return
	world.tick(0.016, view_i, float(ZOOMS[zoom_i]))      # who is near gets its body, under the card
	world.sliced = false
	for v in 2:                        # the small pictures of the screen, so the first frame of play does not wait for them
		Art.mote(v)
	Art.vignette()
	Art.tex("soft", 0)
	Art.tex("shadow", 0)
	_head()
	_paw_big()
	_compass_art()
	view3d.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	warm.take(world, [view3d])

func _start_world() -> void:
	setup = {"kind": "world"}
	var d = SaveUtil.read(WORLD_PATH)
	if d is Dictionary and d.has("engine") and _demo_over(int(d.get("n", 0))):
		home.show_home()
		home.open_full("wolf_pack", home._demo_opened)
		return
	if warm.first(_start_world):
		return                          # is this a first start? A moment
	if d is Dictionary and d.has("engine"):
		world_n = clampi(int(d.get("n", 0)), 0, Data.WORLD_TASKS.size())
		await _load_land(Data.MAPS.home, _saved_spot(d.engine), true)
		_build_world(setup)
		engine.from_dict(d.engine)
		_begin(false)
		return
	world_n = 0
	await _load_land(Data.MAPS.home, _den_of(Data.MAPS.home), true)
	_build_world(setup)
	engine.set_task(Data.WORLD_TASKS[0])
	_begin()

func _build_world(s: Dictionary) -> void:
	if str(s.get("kind", "")) == "world":
		var wr: int = Data.world_rank(world_n)
		engine.start(Data.MAPS.home, Data.WORLD_MISSION, wr, Data.campaign_role(wr), Data.rank(wr).roster)
		if engine.terrain != null:
			engine.terrain.set("autumn", true)   # the map's colours follow the season
		return
	if str(s.get("kind", "")) == "campaign":
		var m: Dictionary = Data.mission(str(s.mission))
		var rk := int(s.get("rank", 0))
		engine.start(Data.map_for(m), m, rk, Data.campaign_role(rk), Data.rank(rk).roster)
	else:
		var q: Dictionary = Data.quick_setup(str(s.type), str(s.role), int(s.seed))
		engine.start(q.map, q.mission, q.rank, q.role, Data.quick_roster(str(s.role)))

func _start_setup(s: Dictionary) -> void:
	if warm.first(_start_setup.bind(s)):
		return
	SaveUtil.delete(SAVE_PATH)
	setup = s
	await _load_land(_map_of(s), _den_of(_map_of(s)), false)
	_build_world(s)
	_begin()

## The map a setup is played on, as it stands in the data.
func _map_of(s: Dictionary) -> Dictionary:
	if str(s.get("kind", "")) == "world":
		return Data.MAPS.home
	if str(s.get("kind", "")) == "campaign":
		return Data.map_for(Data.mission(str(s.mission)))
	return Data.quick_setup(str(s.type), str(s.role), int(s.seed)).map

func _restart() -> void:
	if str(setup.get("kind", "")) == "world":
		_start_world()   # the land is never wiped: back to where it was last saved
		return
	if setup.is_empty():
		_quick_start_last()
	else:
		_start_setup(setup.duplicate())

func _begin(fresh: bool = true) -> void:
	map_open = false
	found_t = 0.0
	_bar_a.clear()
	started = true
	result_recorded = false
	over_t = 0.0
	puffs.clear()
	wheel_open = false
	howl_down = -1.0
	time_scale = 1.0
	told_leader = false
	sneak_on = false
	howl_pose = 0.0
	intro_t = 9.0
	hp_t = 0.0
	_hp_seen = -1.0
	goal_t = 0.0
	_goal_seen = ""
	hunger_t = 0.0
	_hunger_seen = -1.0
	if is_instance_valid(end_dialog):
		end_dialog.queue_free()
	end_dialog = null
	cam = engine.hero.p
	zoom = float(ZOOMS[zoom_i])
	music_style = ""
	music_t = 0.0
	if is_instance_valid(_bed):
		_bed.queue_free()
	_bed = SoundLib.loop(self, "wolf/howl_pack_medium", -22.0)
	_shore_stats()
	chunks.clear()
	_build_terrain()
	if USE_3D:
		if world.sliced:
			_work_bar()
		await world.rebuild()
	prints.clear()
	flakes.clear()
	cam_prev = cam
	wind = 0.0
	_update_fog()
	if touch_pad:
		touch_pad.release_all()
	quote_i = (quote_i + 1) % HELP.QUOTES.size()
	quote_t = 7.0
	# (Until 2026-12-13 this banner was the title, the first goal and a Sense hint: three lines of it.)
	var t: String = tr(engine.mission.title)
	var mid := str(setup.get("mission", ""))
	if START_LINES.has(mid):
		t = tr(START_LINES[mid])
	if fresh:
		_show_banner(t, 4.5)
	if pc_keys.has("y"):
		(pc_keys["y"] as Button).text = "%s  ·  Q" % tr("Howl") if engine.role != "leader" else "%s  ·  Q  (%s)" % [tr("Howl"), tr("hold: orders")]
	_loaded()

## The second half of the bar: how many of the builders' steps are done (about as many as there are things to put down).
func _work_bar() -> void:
	var all: float = 420.0 + engine.places.size() + engine.finds.size() + engine.posts.size()
	while loading and is_inside_tree():
		warm.work(0.5 + 0.5 * minf(1.0, world.built / all))
		await get_tree().process_frame

## "text" - Who. The quote is translated, the author's name is kept as it is.
func _quote_line(i: int) -> String:
	var q: Array = HELP.QUOTES[i % HELP.QUOTES.size()]
	return "\"%s\" - %s" % [tr(q[0]), tr(q[1])]

func _show_banner(t: String, secs: float = 2.2) -> void:
	banner = t
	banner_t = secs

# ---------- input ----------

func _pad_down(id: String) -> bool:
	if pc_keys.has(id) and pc_box.visible and (pc_keys[id] as Button).is_pressed():
		return true
	return touch_pad != null and touch_pad.visible and touch_pad.is_down(id)

func _inputs(delta: float = 0.0) -> Dictionary:
	var mv := Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var sprint := Input.is_key_pressed(KEY_SHIFT)
	var bite := Input.is_key_pressed(KEY_SPACE)
	if touch_pad:
		var v: Vector2 = touch_pad.get_vector("move")
		if v.length() > 0.05:
			mv = v
		sprint = sprint or _pad_down("b")
		bite = bite or _pad_down("a")
	if wheel_open:
		mv = Vector2.ZERO
	if USE_3D and view_i == 0 and world != null:
		# Behind the hero: up on the stick = where the camera looks.
		var f: Vector2 = world.forward2()
		mv = f * -mv.y + Vector2(-f.y, f.x) * mv.x
		mv = _turn_limit(mv, delta)
	if sprint:
		sneak_on = false
	# return {"move": mv.limit_length(1.0), "sprint": sprint, "bite": bite, "sneak": sneak_on or Input.is_key_pressed(KEY_CTRL)}
	return {"move": mv.limit_length(1.0), "sprint": sprint, "bite": bite or review_bite, "sneak": sneak_on or Input.is_key_pressed(KEY_CTRL)}

var review_bite := false   # the picture tools hold Bite down with this (tools/shot_wolf_hud.gd)

## The push turned into a heading the wolf can reach this frame: from where it faces now toward the push,
## at most TURNS[turn_i] degrees a second (quicker standing still); the push's strength is kept.
func _turn_limit(mv: Vector2, delta: float) -> Vector2:
	var rate: float = float(TURNS[turn_i][1])
	if rate <= 0.0 or mv.length() < 0.05 or engine == null or engine.hero.is_empty():
		return mv
	var face: Vector2 = engine.hero.face
	if face.length() < 0.01:
		return mv
	if (engine.hero.v as Vector2).length() < 40.0:
		rate *= TURN_STILL
	var diff := face.angle_to(mv)
	# Pushed straight back: keep turning the way it started, or the wolf wobbles between left and right.
	if absf(diff) > deg_to_rad(160.0) and _turn_sign != 0.0:
		diff = absf(diff) * _turn_sign
	_turn_sign = signf(diff)
	var step := deg_to_rad(rate) * delta
	return face.normalized().rotated(clampf(diff, -step, step)) * mv.length()

## Gamepad buttons the Pad does not carry (see joy_mode). Read straight from every connected pad.
func _joy_extras(delta: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		wheel_joy = Vector2(-1, -1)
		return
	var held := {}
	var rs := Vector2.ZERO
	var ls := Vector2.ZERO
	for d in pads:
		for b in [JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_DOWN]:
			if Input.is_joy_button_pressed(d, b):
				held[b] = true
		var r := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if r.length() > rs.length():
			rs = r
		var l := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if l.length() > ls.length():
			ls = l
	var just := {}
	for b in held:
		if not _joy_prev.get(b, false):
			just[b] = true
	_joy_prev = held
	if just.has(JOY_BUTTON_START):
		_on_pause()
		return
	if just.has(JOY_BUTTON_BACK):
		_toggle_map()
	elif map_open and just.has(JOY_BUTTON_B):
		_toggle_map()
	if map_open:
		# On the map: the left stick moves it, RB / LB zoom, A sets or clears your mark at the middle (the cross).
		if ls.length() > 0.2:
			_map_pan(ls * delta * 900.0)
		if just.has(JOY_BUTTON_RIGHT_SHOULDER):
			_map_zoom_by(1.5, size / 2.0)
		if just.has(JOY_BUTTON_LEFT_SHOULDER):
			_map_zoom_by(1.0 / 1.5, size / 2.0)
		if just.has(JOY_BUTTON_A):
			_map_tap(size / 2.0)
		return
	if just.has(JOY_BUTTON_LEFT_SHOULDER):
		sneak_on = not sneak_on
	if just.has(JOY_BUTTON_DPAD_DOWN):
		_try_sleep()
	if just.has(JOY_BUTTON_RIGHT_SHOULDER):
		_cycle_zoom()
	if just.has(JOY_BUTTON_RIGHT_STICK):
		_cycle_view()
	# Right stick: turn the camera round the wolf (Behind view); it eases back behind her a moment later.
	if absf(rs.x) > 0.25 and USE_3D and view_i == 0 and world != null and world.has_method("orbit"):
		world.orbit(signf(rs.x) * (absf(rs.x) - 0.25) / 0.75 * JOY_CAM_SPEED * delta)
	# The command wheel: the left stick points at a call, A gives it.
	if wheel_open and ls.length() > 0.5:
		wheel_joy = _wheel_centre() + ls.normalized() * _wheel_radius() * 0.85
	elif not wheel_open:
		wheel_joy = Vector2(-1, -1)
	if wheel_open and wheel_joy.x >= 0.0 and just.has(JOY_BUTTON_A):
		var sl := _wheel_pick(wheel_joy)
		if sl >= 0:
			_command(WHEEL[sl][0])

## The wheel slice nearest a point (for the stick: _wheel_slice wants the point right on a label).
func _wheel_pick(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for it in _wheel_items():
		var d: float = p.distance_to(it[1])
		if d < bd:
			bd = d
			best = int(it[0])
	return best

## Sense and Howl are edge / hold buttons: read them once per frame.
func _buttons(delta: float) -> void:
	var sense_now := Input.is_key_pressed(KEY_E) or _pad_down("x")
	if sense_now and not prev_sense and not wheel_open:
		if engine.sense():
			SoundLib.play(self, "wolf/snarl_grumble", -10.0)
			_show_banner(tr("Sense"), 1.0)
	prev_sense = sense_now
	var howl_now := Input.is_key_pressed(KEY_Q) or _pad_down("y")
	var leads: bool = engine.role == "leader"
	if howl_now:
		howl_down = maxf(howl_down, 0.0) + delta
		if leads and howl_down > 0.3 and not wheel_open:
			wheel_open = true
			wheel_idle = 0.0
			_howl()   # the command wheel opens on a howl
	elif prev_howl:
		# A tap on Howl is a Rally (design §3); a hold opened the wheel.
		if howl_down >= 0.0 and howl_down <= 0.3 and not wheel_open:
			if leads:
				_command("rally")
			else:
				engine.howl_tap()
				if not told_leader:
					told_leader = true
					_show_banner(tr("Sable leads the hunt: follow her calls."), 2.5)
			# A real howl (owner 2026-12-13: "howl should actually make the howl sound"; howl_short is a yip).
			_howl()
		howl_down = -1.0
	prev_howl = howl_now
	if wheel_open and not howl_now:
		wheel_idle += delta
		if wheel_idle > 4.0:
			wheel_open = false

## The howl (owner 2026-12-13: "the howl should be better"): the wolf stops its head back and howls loud,
## rings of sound roll out, and a breath later the pack answers from where it stands.
func _howl() -> void:
	SoundLib.play(self, "wolf/howl_lone", 2.0)
	howl_pose = 2.4
	var ask: bool = engine.sable_near() and world_n < Data.WORLD_TASKS.size()
	engine.howl_tap()   # every howl counts as one (an alpha's tap used to be a Rally only)
	if ask:
		engine.set_task(Data.WORLD_TASKS[world_n])
		_save_game()
	# Owner 2026-12-13: "whenever you howl, you should hear the pack howl back, and see an outline of their
	# location". The marks stay up a few seconds (_draw_pack_marks).
	pack_show_t = 7.0
	_howl_rings()
	if engine.pack.size() > 0 and not is_instance_valid(_answer):
		var tw := create_tween()
		tw.tween_interval(1.1)
		tw.tween_callback(_howl_answer)

func _howl_answer() -> void:
	if not started or is_instance_valid(_answer):
		return
	_answer = SoundLib.loop(self, "wolf/howl_pack_medium", -7.0)
	for w in engine.pack:
		if float(w.down_t) <= 0.0:
			_ring(w.p, Color(0.86, 0.92, 1.0, 0.45), 260.0, 1.0)
	# A rival pack answers at night (2026-12-17, the wolf-life audit): real packs howl back to say "this land is
	# taken", and a wolf learns where they are from it. Faint, from its side, with the way it came from.
	if engine.is_night() and engine.rivals.size() > 0:
		var near_r = null
		var best := 1.0e12
		for r in engine.rivals:
			var dr: float = (r.p as Vector2).distance_to(engine.hero.p)
			if bool(r.get("alive", true)) and not r.has("lone") and dr > 1500.0 and dr < best:
				best = dr
				near_r = r
		if near_r != null and best < 60000.0:
			var dir: Vector2 = ((near_r.p as Vector2) - engine.hero.p).normalized()
			var tw2 := create_tween()
			tw2.tween_interval(3.6)
			tw2.tween_callback(_rival_answer.bind(dir, best))
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(_answer, "volume_db", -50.0, 1.6)
	tw.tween_callback(_answer.queue_free)

func _rival_answer(dir: Vector2, dist: float) -> void:
	if not started:
		return
	var db: float = lerpf(-12.0, -26.0, clampf(dist / 60000.0, 0.0, 1.0))
	SoundLib.play(self, "wolf/howl_pack_many", db, "game", 0.92)
	var says := [tr("A rival pack answers from the east. That land is theirs."), tr("A rival pack answers from the south-east. That land is theirs."),
		tr("A rival pack answers from the south. That land is theirs."), tr("A rival pack answers from the south-west. That land is theirs."),
		tr("A rival pack answers from the west. That land is theirs."), tr("A rival pack answers from the north-west. That land is theirs."),
		tr("A rival pack answers from the north. That land is theirs."), tr("A rival pack answers from the north-east. That land is theirs.")]
	_show_banner(says[int(round(fposmod(dir.angle(), TAU) / (TAU / 8.0))) % 8], 3.0)
	info.add("Rival howls heard")

## A howl you can see: three rings of sound rolling out from the hero.
func _howl_rings() -> void:
	for i in 3:
		_ring(engine.hero.p, Color(0.86, 0.92, 1.0, 0.7 - 0.18 * i), 220.0 + 150.0 * i, 0.7 + 0.3 * i)

func _command(c: String) -> void:
	if not engine.has_command(c):
		SoundLib.play(self, "ui/wrong", -8.0)
		_show_banner(tr("Unlocks at rank %s") % tr(_rank_for_command(c)), 2.0)
		return
	engine.set_command(c)
	wheel_open = false
	SoundLib.play(self, "ui/select", -6.0)
	for w in WHEEL:
		if w[0] == c:
			_show_banner(tr(w[1]), 1.4)

func _rank_for_command(c: String) -> String:
	for rk in Data.RANKS:
		if c in rk.cmds:
			return rk.name
	return Data.RANKS.back().name

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_V:
			_cycle_view()
		elif event.keycode == KEY_C and started:
			sneak_on = not sneak_on
		elif event.keycode == KEY_Z:
			_cycle_zoom()
		elif event.keycode == KEY_R and started:
			_try_sleep()
		elif event.keycode == KEY_M or event.keycode == KEY_TAB:
			_toggle_map()
	if not (event is InputEventKey) or not event.pressed or event.echo or not wheel_open:
		return
	var i: int = event.keycode - KEY_1
	if i >= 0 and i < WHEEL.size():
		_command(WHEEL[i][0])

## The wheel is chosen with a tap or click on a slice (a MouseButton only: phones send taps twice).
func _input(event: InputEvent) -> void:
	# A computer: the first gamepad touch during play shows the Pad (drawing nothing) and hands it the event.
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and _desktop() and touch_pad != null \
			and not joy_mode and started and not engine.is_over():
		var strong: bool = event is InputEventJoypadButton or absf(event.axis_value) >= 0.35
		if strong:
			joy_mode = true
			touch_pad.visible = true
			if touch_pad.has_method("_input"):
				touch_pad._input(event)
			get_viewport().set_input_as_handled()
			return
	if joy_mode and event is InputEventMouseButton and event.pressed:
		joy_mode = false
	if not wheel_open or not (event is InputEventMouseButton) or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	var s := _wheel_slice(local)
	if s >= 0:
		_command(WHEEL[s][0])
		get_viewport().set_input_as_handled()

func _wheel_centre() -> Vector2:
	return size / 2.0 + Vector2(0, -10)

func _wheel_radius() -> float:
	return clampf(minf(size.x, size.y) * 0.32, 130.0, 230.0)

# ---------- loop ----------

func _process(delta: float) -> void:
	if loading or warm.busy:
		return                          # the card is up
	if _demo_t > 0.0 and not get_tree().paused:
		_demo_t -= delta
		if _demo_t <= 0.0:
			home.demo_home("wolf_pack")
			return
	var playing: bool = started and not engine.is_over()
	if touch_pad:
		if joy_mode and touch_pad.visible and touch_pad.has_method("gamepad_active") and not touch_pad.gamepad_active():
			joy_mode = false   # a click took the PC back from the gamepad
		touch_pad.visible = playing and (joy_mode or not _desktop())
	if pc_box:
		pc_box.visible = playing and not CLEAN_HUD   # the key labels left the screen (owner 2026-12-13): Options lists them
	if sneak_btn:
		if pc_box == null:
			sneak_btn.visible = playing
		if sneak_btn.button_pressed != sneak_on:
			sneak_btn.set_pressed_no_signal(sneak_on)
	howl_pose = maxf(0.0, howl_pose - delta)
	bite_pose = maxf(0.0, bite_pose - delta)
	pack_show_t = maxf(0.0, pack_show_t - delta)
	if compass_btn:
		compass_btn.visible = playing and not map_open
		compass_btn.position = Vector2(size.x / 2.0 - compass_btn.size.x / 2.0, 4.0)
	if map_ui:
		if map_open and not playing:
			map_open = false
		map_ui.visible = map_open
		if map_open and _map_dirty:
			# Only when something changed: hundreds of signs are drawn, too dear for every frame.
			_map_dirty = false
			map_ui.queue_redraw()
	found_t = maxf(0.0, found_t - delta)
	if emblem_btn:
		emblem_btn.visible = playing
		menu_pop_t -= delta
		if menu_pop.visible and (menu_pop_t <= 0.0 or not playing):
			menu_pop.visible = false
	# GameInfo's floating "?" tab (owner 2026-12-13: "get rid of the floating ?"): the kit removes it, but here
	# it is built after the kit has looked. How to Play is in the pause menu and on the Landing.
	if info and "tab_button" in info and is_instance_valid(info.tab_button):
		info.tab_button.queue_free()
	if not started and not engine.is_over():
		return
	delta = minf(delta, 0.05)
	_joy_extras(delta)
	_buttons(delta)
	time_scale = lerpf(time_scale, 0.3 if wheel_open else 1.0, minf(1.0, delta * 10.0))
	var sd := delta * time_scale
	# A heavy blow holds the picture for a few frames (2026-12-22). The game's own clock is slowed, not
	# Engine.time_scale: that one is the whole app's (music, the hub, other games' timers).
	if _hit_stop > 0.0:
		_hit_stop -= delta
		sd *= 0.06
	if map_open:
		sd = 0.0   # the land waits while the map is open
	else:
		if engine.life != null:
			engine.life.story_n = world_n
		_handle(engine.step(sd, _inputs(sd)))
	banner_t = maxf(0.0, banner_t - delta)
	quote_t = maxf(0.0, quote_t - delta)
	shake = maxf(0.0, shake - delta * 2.5)
	for p in puffs:
		p[1] += delta
	puffs = puffs.filter(func(p): return p[1] < 0.7)
	var h: Dictionary = engine.hero
	_update_fx(delta, h)
	# Holding an animal: the wolf growls through its teeth and the animal cries out.
	if engine.hold_id != -1 and started:
		growl_t -= delta
		if growl_t <= 0.0:
			growl_t = 0.62
			_growl_i += 1
			if _growl_i % 2 == 0:
				SoundLib.play(self, "wolf/snarl_growl", -2.0)
			else:
				SoundLib.play(self, "wolf/snarl_grumble", -3.0)
			if _growl_i % 3 == 0:
				SoundLib.play(self, "creature/hurt", -9.0)
			bite_pose = 0.7
	else:
		growl_t = 0.0
	if h.v.length() > 150.0:
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.3 if h.v.length() < 400.0 else 0.2
			SoundLib.play(self, "impact/footstep_grass", -22.0)
	# Camera: look 120 px ahead, pull out to 0.8 during a chase or a fight.
	var chase := false
	for e in engine.herd:
		if e.alive and e.flee and e.p.distance_to(h.p) < 750.0:
			chase = true
	for r in engine.rivals:
		if r.alive and not r.has("lone") and r.p.distance_to(h.p) < 600.0:   # a lone wolf is no fight
			chase = true
	tilt = lerpf(tilt, float(VIEWS[view_i][1]), minf(1.0, delta * 5.0))
	zoom = lerpf(zoom, (0.8 if chase else 1.0) * float(ZOOMS[zoom_i]), minf(1.0, delta * 2.0))
	var look: Vector2 = (h.face as Vector2) * 170.0 * clampf(h.v.length() / 330.0, 0.0, 1.0)
	cam = cam.lerp(h.p + look, minf(1.0, delta * 4.0))
	var half := _view_size() / 2.0
	cam.x = clampf(cam.x, minf(half.x, engine.W / 2.0), maxf(engine.W - half.x, engine.W / 2.0))
	cam.y = clampf(cam.y, minf(half.y, engine.H / 2.0), maxf(engine.H - half.y, engine.H / 2.0))
	if USE_3D:
		world.tick(delta, view_i, float(ZOOMS[zoom_i]) * (0.85 if chase else 1.0))
	else:
		_stream_chunks()
	_update_music(delta, chase)
	_sneak_dip(delta)
	_slow_check(delta)
	_raven_hint()
	_update_sleep_ui()
	fog_t -= delta
	if fog_t <= 0.0:
		fog_t = 0.5
		_update_fog()
	_update_calm_hud(delta)
	if engine.is_over():
		over_t += delta
		if over_t > 1.4 and not result_recorded:
			_game_over()
	terrain.queue_redraw()
	atmo.queue_redraw()
	field.queue_redraw()
	hud.queue_redraw()

## 0..1: how strongly Sense is on (eased by the 3D air, so things fade in and out with the colours).
func _focus() -> float:
	if USE_3D and world != null and world.air != null:
		return world.air.sense_amount()
	return 1.0 if engine.sense_t > 0.0 else 0.0

## The goals still open, as lines. While the alpha gives orders her call is the goal.
func _goal_text() -> Array:
	var out: Array = []
	var od: Dictionary = engine.current_order()
	if od.has("text"):
		# out.append(tr(od.text))
		# 2026-12-28: a stage that asks for several of a thing shows how many are done ("... (2/3)").
		var pg: Array = engine.order_progress() if engine.has_method("order_progress") else []
		out.append(tr(od.text) + ((" (%d/%d)" % [int(pg[0]), int(pg[1])]) if pg.size() == 2 else ""))
		_den_goal(out)
		return out
	if engine.free:
		if world_n < Data.WORLD_TASKS.size():
			out.append(tr("Find Sable at Howl Point for your next task."))
		_den_goal(out)
		return out
	var objs: Array = engine.objectives()
	var mo: Array = engine.mission.objectives
	for i in objs.size():
		if not objs[i].done:
			out.append(_objective_text(mo[i], int(objs[i].have)))
	return out

## Ash's line under the mission (2026-12-16): what she asks for next, or "carry it home" while the wolf holds it.
func _den_goal(out: Array) -> void:
	var w = engine.wild
	if w == null:
		return
	if w.carrying != "":
		out.append(tr("Carry the %s home to the den.") % tr(str(w.thing(w.carrying).name)))
		return
	var tk: Dictionary = w.asked()
	if not tk.is_empty() and world_n >= 1:
		out.append(tr(str(tk.ask)))

## Missions about the land itself (scouting, marking the border) keep the map up.
func _map_mission() -> bool:
	if engine.free:
		return true
	for o in engine.mission.get("objectives", []):
		if str(o.t) in ["scout", "mark"]:
			return true
	return false

func _update_calm_hud(delta: float) -> void:
	_goal_lines = _goal_text()
	var g := "\n".join(_goal_lines)
	if g != _goal_seen:
		_goal_seen = g
		goal_t = 6.0
	goal_t = maxf(0.0, goal_t - delta)
	if _hunger_seen < 0.0 or absf(engine.hunger - _hunger_seen) >= 6.0:
		if _hunger_seen >= 0.0:
			hunger_t = 4.0
		_hunger_seen = engine.hunger
	hunger_t = maxf(0.0, hunger_t - delta)
	intro_t = maxf(0.0, intro_t - delta)
	if _hp_seen < 0.0 or absf(float(engine.hero.hp) - _hp_seen) >= 1.0:
		if _hp_seen >= 0.0:
			hp_t = 4.0
		_hp_seen = float(engine.hero.hp)
	hp_t = maxf(0.0, hp_t - delta)
	_chase_id = -1
	var best := 700.0
	for e in engine.herd:
		if e.alive and e.flee:
			var d: float = e.p.distance_to(engine.hero.p)
			if d < best:
				best = d
				_chase_id = int(e.id)
	var want_map: float = 0.9 if _map_mission() else _focus()
	if CLEAN_HUD:
		want_map = 0.0   # the corner map gave way to the compass and the M map
	if minimap:
		minimap.modulate.a = lerpf(minimap.modulate.a, want_map, minf(1.0, delta * 6.0))
		minimap.visible = minimap.modulate.a > 0.02
		if minimap.visible:
			minimap.queue_redraw()
	# The Sense button wears its own cooldown (the line of text at the bottom is gone).
	if touch_pad:
		var cd: float = engine.sense_cd
		touch_pad.set_state("x", {"fill": 1.0 if cd <= 0.0 else clampf(1.0 - cd / E.SENSE_COOLDOWN, 0.0, 0.99), "enabled": cd <= 0.0})
	if pc_keys.has("x"):
		(pc_keys["x"] as Button).modulate.a = 1.0 if engine.sense_cd <= 0.0 else 0.4

## Music (owner 2026-12-17: "attacking should queue upbeat music, and being attacked, also upbeat music. exploring...
## chill music, classical, jazz, blues"): a fight (a chase, a hold, a bear, a dog, a hunter's aim, a rival, a wound)
## plays lively music and lingers FIGHT_LINGER s after; exploring takes the next chill genre each time it comes back.
## Genres with no track in the library are skipped (blues has none yet: add some with Viral Music Drop).
const FIGHT_LINGER := 8.0
const CHILL := [["calm", "classical"], ["lively", "jazz"], ["calm", "lo-fi"], ["calm", "blues"], ["calm", "ambient"]]
var _fight_t: float = 0.0
var _chill_i: int = -1
var _hp_last: float = -1.0
var _genre_ok: int = -1           # 1 if this app's Music.play takes a genre

func _update_music(delta: float, chase: bool) -> void:
	var hp_now: float = float(engine.hero.hp)
	if _hp_last >= 0.0 and hp_now < _hp_last - 0.5:
		_fight_t = FIGHT_LINGER
	_hp_last = hp_now
	if chase or _in_danger():
		_fight_t = FIGHT_LINGER
	_fight_t = maxf(0.0, _fight_t - delta)
	music_t -= delta
	if music_t > 0.0:
		return
	music_t = 1.0
	var want := "fight" if _fight_t > 0.0 else "explore"
	if want == music_style:
		return
	music_style = want
	if want == "fight":
		_music("play", "lively", -1, 1.0)
		return
	var m = get_node_or_null("/root/Music")
	if _genre_ok == -1:
		_genre_ok = 0
		if m:
			for md in m.get_method_list():
				if str(md.name) == "play" and (md.args as Array).size() >= 5:
					_genre_ok = 1
	for tries in CHILL.size():
		_chill_i = (_chill_i + 1) % CHILL.size()
		var c: Array = CHILL[_chill_i]
		if _genre_ok == 1 and m and m.get("library") != null and m.library.get("tracks") is Array:
			var pace: String = {"calm": "slow", "lively": "moderate"}.get(str(c[0]), "")   # music_library.gd PACE_OF
			var g: String = str(c[1])
			if not (m.library.tracks as Array).any(func(t): return str(t.get("genre", "")) == g and str(t.get("pace", "")) == pace):
				continue
			m.play(str(c[0]), self, -1, 3.0, str(c[1]))
			return
		break
	_music("play", "calm", -1, 3.0)

## A slow computer (2026-12-17 frame-rate pass): after 20 s of play under ~22 frames a second, say once where the
## lighter settings are (Options -> Display: Low quality, Near view distance).
var _slow_t: float = 0.0
var _slow_n: int = 0
var _slow_told := false
var told_ravens := false

## Once a run: the first ravens close by get a line (they mean meat).
func _raven_hint() -> void:
	if told_ravens or world == null or world.get("ravens") == null:
		return
	if bool(world.ravens.seen_any):
		told_ravens = true
		_show_banner(tr("Ravens circle over meat. Wolves follow ravens, and ravens follow wolves."), 3.5)

func _slow_check(delta: float) -> void:
	if _slow_told or gfx_q == 0 or not started:
		return
	_slow_t += delta
	if delta > 0.045:
		_slow_n += 1
	if _slow_t >= 20.0:
		if float(_slow_n) / maxf(1.0, _slow_t / 0.05) > 0.6 or Engine.get_frames_per_second() < 22:
			_slow_told = true
			_show_banner(tr("Running slowly? Options → Display: Low quality and a nearer view help."), 4.0)
		_slow_t = 0.0
		_slow_n = 0

## Something is going for the wolf, or the wolf for it.
func _in_danger() -> bool:
	var e = engine
	if e.hold_id != -1:
		return true
	var hp: Vector2 = e.hero.p
	for r in e.rivals:
		if r.alive and str(r.mode) == "duel" and (r.p as Vector2).distance_to(hp) < 1500.0:
			return true
	if e.wild != null:
		for b in e.wild.bears:
			if str(b.mode) in ["warn", "charge"] and (b.p as Vector2).distance_to(hp) < 2000.0:
				return true
		for dg in e.wild.dogs:
			if str(dg.mode) == "chase":
				return true
		for pp in e.wild.people:
			if float(pp.get("aim_t", 0.0)) > 0.0:
				return true
	return false

## Crouching (owner 2026-12-17: "crouching should lower the volume a bit"): the whole mix dips SNEAK_DB while the
## wolf sneaks, through an Amplify effect this scene adds to the Master bus and takes off when it leaves.
const SNEAK_DB := -6.0
const DIP_NAME := "wolf_pack_sneak_dip"
var _dip: AudioEffectAmplify = null

func _sneak_dip(delta: float) -> void:
	if _dip == null:
		_dip_remove()
		_dip = AudioEffectAmplify.new()
		_dip.resource_name = DIP_NAME
		AudioServer.add_bus_effect(0, _dip)
	var want: float = SNEAK_DB if (engine != null and engine.sneaking and started) else 0.0
	_dip.volume_db = move_toward(_dip.volume_db, want, delta * 10.0)

func _dip_remove() -> void:
	for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		var fx = AudioServer.get_bus_effect(0, i)
		if fx is AudioEffectAmplify and fx.resource_name == DIP_NAME:
			AudioServer.remove_bus_effect(0, i)
	_dip = null

func _handle(evs: Array) -> void:
	for e in evs:
		match e[0]:
			"bite":
				_burst(e[1], 7, Color("efe6d0"), 120.0, 0.45, 10.0, 4.0)
				_ring(e[1], Color(1, 1, 1, 0.7), 46.0, 0.25)
				SoundLib.play(self, "impact/punch_medium", -8.0)
				# The snap of the jaws: a recorded wolf attack (it was a short snarl at -6 dB).
				SoundLib.play(self, "wolf/attack", -1.0)
				bite_pose = 0.6
				shake = maxf(shake, 0.3)
			"task_done":
				var td: Dictionary = Data.world_task(str(e[1]))
				world_n = maxi(world_n, Data.WORLD_TASKS.find(td) + 1)
				camp.renown = int(camp.renown) + int(td.get("reward", 0))
				_camp_save()
				var nr: int = Data.world_rank(world_n)
				var msg: String = tr("Sable: well done. Come to me at Howl Point when you are ready for more.")
				if world_n >= Data.WORLD_TASKS.size():
					msg = tr("Sable: I have no more tasks for now. The land is yours to roam.")
				if nr != engine.rank_i:
					engine.set_rank(nr)
					msg = tr("You are now a %s. The pack grows.") % tr(Data.rank(nr).name) + "\n" + msg
				_show_banner(msg, 6.0)
				SoundLib.play(self, "jingles/win_succeeded", -6.0)
				if info:
					info.add("Tasks done for Sable")
				_save_game()
				if _demo_over(world_n):
					_demo_t = 5.0
			"pass":
				_show_banner(tr("The pass is marked. The %s is yours to roam.") % tr(str(e[2])), 5.0)
				if HomeKit.demo("wolf_pack"):   # marked before Sable asked: her tasks wait behind the pass too
					world_n = maxi(world_n, DEMO_TASKS)
					_demo_t = 4.0
				if info:
					var opened := 0
					for rg in engine.regions:
						if bool(rg.open):
							opened += 1
					info.high("Lands opened", opened)
				SoundLib.play(self, "reward/powerup", -6.0)
				_howl_rings()
				_save_game()
			"gate":
				# _show_banner(tr("A ridge bars the way. Find the pass and mark it."), 3.0)
				# 2026-12-29: the Far Isles lie behind open water, not a ridge; the land brings its own words.
				if e.size() > 2 and str(e[2]) != "":
					_show_banner(tr(str(e[2])), 3.4)
				else:
					_show_banner(tr("A ridge bars the way. Find the pass and mark it."), 3.0)
			"drink":
				SoundLib.play(self, "impact/footstep_grass", -12.0)
				_ring(e[1], Color(0.7, 0.88, 1.0, 0.6), 70.0, 0.8)
			"fish":
				_burst(e[1], 10, Color("cfe9ff"), 170.0, 0.6, 9.0, 4.0)
				_show_banner(tr("A fish!"), 1.6)
				_kinds_stat()
				SoundLib.play(self, "wolf/attack", -8.0)
			"fish_miss":
				_burst(e[1], 6, Color("cfe9ff"), 120.0, 0.5, 8.0, 4.0)
				_show_banner(tr("It slipped away. Bite again."), 1.4)
			"miss":
				_show_banner(tr("It darted aside. Sneak closer, or tire it first."), 2.2)
			"skill":
				# A skill grew by use: the same quiet line as a discovery.
				found_head = tr("Skill")
				found_name = "%s  %d" % [tr(str(SKILL_NAMES[e[1]])), int(e[2])]
				found_t = 4.5
				SoundLib.play(self, "reward/powerup", -10.0)
			"night":
				_show_banner(tr("Night falls. Prey sees less in the dark."), 4.0)
			"dawn":
				_show_banner(tr("Dawn. Day %d.") % int(e[1]), 3.5)
				_save_game()
			"snack":
				_kinds_stat()
			"find":
				found_head = tr("Found")
				found_name = tr(str(e[2]))
				found_t = 4.5
				_burst(e[4], 10, Color("f3e7c6"), 140.0, 0.6, 8.0, 4.0)
				SoundLib.play(self, "reward/accomplished", -6.0)
				if info:
					info.high("Things found", engine.finds_got())
				_shore_stats()
				_save_game()
			"berries":
				_burst(e[1], 8, Color("e0557a"), 110.0, 0.5, 7.0, 4.0)
				_show_banner(tr("Berries!") if int(e[2]) > 0 else tr("Berries! The bush is bare until dawn."), 1.8)
				SoundLib.play(self, "impact/footstep_grass", -6.0)
			"scavenge":
				_show_banner(tr("An old kill. Stand still and eat."), 2.4)
				SoundLib.play(self, "wolf/snarl_grumble", -6.0)
			# The wild side (2026-12-16): bears, people, dogs, weather, the den's things.
			"bear_warn":
				_show_banner(tr("A %s stands up and huffs. Back away, or fight it with the pack.") % tr(str(e[2])), 3.0)
				SoundLib.play(self, "creature/roar", -6.0, "game", 0.7)
			"bear_wake":
				_show_banner(tr("You woke a %s!") % tr(str(e[2])), 2.2)
				SoundLib.play(self, "creature/roar", -3.0, "game", 0.65)
			"bear_charge":
				_show_banner(tr("It charges! Run, or bite with the pack round you."), 2.2)
				SoundLib.play(self, "creature/roar", -2.0, "game", 0.6)
				shake = maxf(shake, 0.4)
			"bear_swipe":
				shake = maxf(shake, 0.5)
				SoundLib.play(self, "impact/punch_heavy", -4.0)
			"bear_off":
				_show_banner(tr("The %s gives up and lumbers home.") % tr(str(e[2])), 3.0)
				SoundLib.play(self, "reward/powerup", -6.0)
				_howl_rings()
				if info:
					info.add("Bears driven off")
				_save_game()
			"aim":
				SoundLib.play(self, "impact/metal_light", -10.0, "game", 0.6)
			"shot":
				SoundLib.play(self, "impact/metal_heavy", -2.0, "game", 0.5)
				shake = maxf(shake, 0.35 if bool(e[2]) else 0.15)
				_show_banner(tr("Shot! Get out of sight: trees, the dark and fog hide you.") if bool(e[2]) else tr("A shot! It missed."), 2.4)
			"alarm_people":
				if str(e[2]) == "farm":
					_show_banner(tr("The farm is up in arms! The hunters are coming."), 3.0)
				elif str(e[2]) == "shout":
					_show_banner(tr("Someone shouts. The hunters will come."), 2.4)
			"bark":
				SoundLib.play(self, "creature/barking", -5.0)
			"dog_off":
				_show_banner(tr("The dog runs home, tail down."), 2.0)
			"weather":
				_show_banner(tr(str(WEATHER_SAY.get(str(e[1]), ""))), 3.0)
				if info:
					var kinds := 0
					for wk in WEATHER_SAY:
						if engine.wild.seen_wx.has(wk):
							kinds += 1
					info.high("Weathers seen", kinds)
			"thunder":
				SoundLib.play(self, "weather/thunder_rain", -8.0)
			"cache":
				found_head = tr("Buried")
				found_name = tr("Meat for later")
				found_t = 3.0
				SoundLib.play(self, "impact/footstep_grass", -4.0)
				if info:
					info.add("Meat buried")
				_show_banner(tr("Buried for a hungry day. Come back and dig it up: it keeps three days."), 3.5)
			"cache_dig":
				SoundLib.play(self, "impact/footstep_grass", -6.0)
				_show_banner(tr("You dig up your buried meat."), 2.2)
			"cache_gone":
				pass
			"bed_pick":
				found_head = tr("Carrying")
				found_name = tr(str(e[2]))
				found_t = 3.5
				SoundLib.play(self, "rpg/cloth", -6.0)
				if not told_bed:
					told_bed = true
					_show_banner(tr("Carry it into the den: it goes into the bed."), 3.0)
			"bed_drop":
				var need: Dictionary = engine.bed.next_need()
				var more := ""
				if not need.is_empty():
					var parts: Array = []
					for k in need:
						parts.append("%d %s" % [int(need[k]), tr(str(engine.bed.NAMES[k]))])
					more = "  ·  " + tr("Next bed: %s") % ", ".join(parts)
				found_head = tr("Into the bed")
				found_name = tr(str(engine.bed.NAMES[str(e[1])])) + more
				found_t = 4.5
				SoundLib.play(self, "impact/soft_medium", -6.0)
				_save_game()
			"bed_up":
				_show_banner(tr("Ash: a %s! Sleep on it and wake up stronger.") % tr(str(e[2])), 3.5)
				SoundLib.play(self, "reward/accomplished", -6.0)
				if info:
					info.high("Best bed", int(e[1]) + 1)
				_save_game()
			"den_fed":
				_show_banner(tr("The den's meat and pool: fed and watered."), 2.5)
			"slept":
				_on_slept(e[1])
			"pick":
				found_head = tr("Carrying")
				found_name = tr(str(e[2]))
				found_t = 3.5
				SoundLib.play(self, "impact/soft_medium", -6.0)
			"den_thing":
				found_head = tr("For the den")
				found_name = tr(str(e[2]))
				found_t = 4.5
				_show_banner(tr("Ash: thank you. The den is warmer for the pups."), 3.0)
				SoundLib.play(self, "reward/accomplished", -6.0)
				if info:
					info.high("Den things", int(engine.wild.things_home))
				_save_game()
			"cave":
				_show_banner(tr("%s: out of the cold. Rest here and mend.") % tr(str(e[1])), 3.0)
			"found":
				found_head = tr("Discovered")
				found_name = _place_name({"name": e[2], "kind": e[3]})
				found_t = 4.5
				_map_dirty = true
				SoundLib.play(self, "reward/accomplished", -8.0)
				if info and engine.free:
					info.high("Places found", engine.places_found())
					if str(e[3]) == "peak":
						info.high("Skyfang climbed", 1)
					if str(e[3]) == "lighthouse":
						_shore_stats()
				if str(setup.get("kind", "")) == "world":
					_save_game()
			# The big land's places (2026-12-16, third round).
			"view":
				_show_banner(tr("From %s you can see far: %d new places on your map.") % [tr(str(e[1])), int(e[2])], 3.6)
				_map_dirty = true
			"revealed":
				_show_banner(tr("%s opens before you: %d landmarks on your map.") % [tr(str(e[2])), int(e[1])], 3.4)
				_map_dirty = true
			"encounter":
				found_head = tr("Encounter")
				found_name = tr(str(e[1]))
				found_t = 5.5
				var say: String = tr(str(e[2]))
				if str(e[3]) != "":
					say += "\n" + tr("On your map: %s") % tr(str(e[3]))
				_show_banner(say, 7.0)
				_map_dirty = true
				if info:
					info.add("Encounters")
			"secret":
				found_head = tr("Secret")
				found_name = tr(str(e[1]))
				found_t = 5.5
				_show_banner(tr(str(e[2])), 6.5)
				SoundLib.play(self, "reward/accomplished", -4.0)
				if info:
					info.add("Secrets found")
			"spring":
				_show_banner(tr("Cold, clear spring water. You drink deep."), 2.0)
			"salt":
				_show_banner(tr("Salt! A wolf cannot drink the sea. Find a pool, a creek or a spring."), 3.0)
			"tide":
				# 2026-12-29: said only to a wolf that is on the shore.
				if sea_near(engine.hero.p) > 0.05:
					if str(e[1]) == "low":
						_show_banner(tr("Low tide: the sea has drawn back and the sand bar lies dry."), 3.4)
					else:
						_show_banner(tr("High tide: the sea is up the beach. The seals are swimming."), 3.4)
			"plant":
				_show_banner(tr("%s: bitter, but your wounds feel better.") % tr(str(e[1])), 2.6)
				SoundLib.play(self, "impact/soft_medium", -8.0)
			"splash":
				_burst(e[1], 9, Color("cfe9ff"), 150.0, 0.5, 9.0, 4.0)
				_ring(e[1], Color(0.8, 0.93, 1.0, 0.6), 60.0, 0.4)
				SoundLib.play(self, "impact/footstep_grass", -9.0)
			"spent":
				_show_banner(tr("Out of breath: walk until half your energy is back."), 2.6)
			"jump":
				SoundLib.play(self, "impact/footstep_grass", -6.0)
				puffs.append([e[1], 0.0, Color("d8d0b8")])
			"pounce":
				puffs.append([e[1], 0.0, Color("e8d8b0")])
				SoundLib.play(self, "impact/punch_heavy", -6.0)
				SoundLib.play(self, "wolf/snarl", -4.0)
				_show_banner(tr("Pounce!"), 1.0)
			"kick":
				_burst(e[1], 10, Color("b89a6a"), 160.0, 0.6, 16.0, 30.0)
				_ring(e[1], Color("ffcf7a"), 70.0, 0.3)
				SoundLib.play(self, "impact/punch_heavy", -6.0)
				SoundLib.play(self, "creature/hurt", -4.0)   # kicked or bitten
				_vibrate(60)
				shake = minf(1.0, shake + 0.5)
			"kill":
				_burst(e[1], 16, Color("b89a6a"), 200.0, 0.9, 18.0, 44.0)
				_burst(e[1], 10, Color("ffe2a0"), 90.0, 0.8, 8.0, 2.0)
				_ring(e[1], Color("ffd98a"), 150.0, 0.55)
				_ring(e[1], Color(1, 1, 1, 0.8), 80.0, 0.3)
				SoundLib.play(self, "impact/soft_heavy", -4.0)
				SoundLib.play(self, "creature/roar", -6.0)
				if info:
					info.add("Prey caught")
				_kinds_stat()
				_show_banner(tr("Down! The pack eats."))
			"fed":
				hunger_t = 4.0
				SoundLib.play(self, "reward/coin_short", -10.0)
			"alarm":
				for el in engine.herd:
					if el.alive and el.flee:
						_burst(el.p, 2, Color("b89a6a"), 70.0, 0.5, 12.0, 26.0)
				SoundLib.play(self, "creature/grunt", -10.0)   # the herd is alarmed
			"down":
				SoundLib.play(self, "creature/hurt", -4.0)
				_show_banner(tr("You are down. You wake at the den."), 3.0)
				quote_i = (quote_i + 1) % HELP.QUOTES.size()
				quote_t = 6.0
				_vibrate(150)
			"wolf_down":
				SoundLib.play(self, "creature/hurt", -8.0)
				_show_banner(tr("%s is down. Rally to get the pack out.") % e[1], 2.5)
			"ambush":
				_show_banner(tr("Ambush!"), 1.2)
			"rally_howl":
				SoundLib.play(self, "wolf/howl_pack_medium", -6.0)
				_show_banner(tr("Rallying Howl! The pack is stronger."), 2.0)
			"post":
				SoundLib.play(self, "reward/coin_short", -6.0)
				puffs.append([e[1], 0.0, Color("ffd24a")])
				_show_banner(tr("Border marked: %d / %d") % [engine.marked_count(), engine.posts.size()], 1.6)
			"rival_off":
				SoundLib.play(self, "wolf/snarl_grumble", -6.0)
				puffs.append([e[1], 0.0, Color("e8d8b0")])
				if info:
					info.add("Rival wolves driven off")
				_show_banner(tr("A rival flees!"), 1.4)
			"wave":
				SoundLib.play(self, "wolf/howl_lone", -4.0)
				_show_banner(tr("Raiders are coming for the den!"), 2.5)
			# The life layer (2026-12-22): herds, the den's store, pups, lone wolves, territory.
			"herd_back":
				_show_banner(tr("%s have wandered back into %s.") % [tr(str(Data.SPECIES[e[1]].name)), tr(engine.life.land_name(str(e[2])))], 4.0)
			"other_kill":
				if (e[1] as Vector2).distance_to(engine.hero.p) < 2600.0:
					_show_banner(tr("Another hunter made a kill near by. Ravens will show you where."), 4.0)
			"belly":
				_show_banner(tr("You carry meat for the den. Take it home."), 3.5)
			"larder":
				SoundLib.play(self, "reward/coin_short", -8.0)
				_show_banner(tr("Meat for the den's store."), 2.4)
			"litter_soon":
				_show_banner(tr("Ash has made her bed in the den. The pups will come in %d days.") % int(e[1]), 6.0)
			"litter":
				found_head = tr("Born in the den")
				found_name = ", ".join(PackedStringArray(e[1]))
				found_t = 7.0
				SoundLib.play(self, "jingles/win_succeeded", -6.0)
				_show_banner(tr("%d pups! They eat from the den's store: bring meat home.") % (e[1] as Array).size(), 7.0)
				_save_game()
			"pups_hungry":
				_show_banner(tr("The pups are hungry. Bring meat to the den."), 5.0)
			"pup_lost":
				_show_banner(tr("%s did not last the cold night. The den is quieter.") % str(e[1]), 6.0)
			"grown":
				found_head = tr("Grown")
				found_name = str(e[1])
				found_t = 5.0
				SoundLib.play(self, "reward/accomplished", -6.0)
				_show_banner(tr("%s is grown and runs with the pack.") % str(e[1]), 5.0)
				if info:
					info.high("Pups raised", engine.life.raised)
			"dispersed":
				_show_banner(tr("%s is grown and has left to find land of its own.") % str(e[1]), 5.0)
				if info:
					info.high("Pups raised", engine.life.raised)
			"lone_near":
				_show_banner(tr("A lone wolf was seen in %s.") % tr(engine.life.land_name(str(e[2]))), 4.5)
			"lone_trust":
				_show_banner(tr(["%s watches you, a little less wary.", "%s comes closer.", "%s almost trusts you."][clampi(int(e[2]) - 1, 0, 2)]) % str(e[1]), 3.5)
			"lone_howl":
				SoundLib.play(self, "wolf/howl_lone", -8.0)
				_show_banner(tr("%s answers your howl.") % str(e[2]), 3.0)
			"lone_gone":
				_show_banner(tr("%s has moved on.") % str(e[1]), 3.5)
			"joined":
				found_head = tr("Joined the pack")
				found_name = "%s  ·  %s" % [str(e[1]), tr(_role_label(str(e[2])))]
				found_t = 6.0
				SoundLib.play(self, "wolf/howl_pack_medium", -6.0)
				if info:
					info.high("Wolves joined", engine.life.joined)
				_save_game()
			"mate":
				_show_banner(tr("%s is your mate now.") % str(e[1]), 5.0)
			"remark":
				SoundLib.play(self, "reward/coin_short", -8.0)
				puffs.append([e[1], 0.0, Color("ffd24a")])
				_show_banner(tr("Border mark renewed."), 1.6)
				if info:
					info.high("Lands held", engine.life.lands_best)
			"pack_left":
				found_head = tr("Your land")
				found_name = tr(engine.life.land_name(str(e[2])))
				found_t = 6.0
				SoundLib.play(self, "jingles/win_succeeded", -6.0)
				_show_banner(tr("The %s has left. Keep the border fresh and it stays away.") % tr(str(e[1])), 6.0)
				if info:
					info.high("Lands held", engine.life.lands_best)
			"pack_back":
				_show_banner(tr("The %s is back in %s: its border went stale.") % [tr(str(e[1])), tr(engine.life.land_name(str(e[2])))], 6.0)
			"raid_warn":
				SoundLib.play(self, "wolf/howl_pack_many", -6.0)
				_show_banner(tr("The %s is howling close to home. Be at the den tonight.") % tr(str(e[1])), 7.0)
			"raid":
				SoundLib.play(self, "wolf/howl_lone", -4.0)
				_show_banner(tr("Raiders at the den! Drive them off."), 5.0)
			"raid_won":
				SoundLib.play(self, "jingles/win_succeeded", -6.0)
				_show_banner(tr("The raiders are gone. The den is safe."), 4.5)
				if info:
					info.high("Raids beaten", engine.life.raids_won)
			"raid_lost":
				_show_banner(tr("The raiders ate from the den's store and marked over your border."), 6.0)
			"elder":
				engine.set_rank(5)
				found_head = tr("Elder of Stonewater")
				found_name = tr("The land, the pack and the pups are your doing.")
				found_t = 9.0
				SoundLib.play(self, "wolf/howl_pack_many", -4.0)
				_save_game()
			"reached":
				SoundLib.play(self, "reward/powerup", -6.0)
				SoundLib.play(self, "wolf/howl_pack_medium", -5.0)   # the pack sings from the high stone
				_howl_rings()
				_show_banner(tr("The pack stands at the Howl Point."), 2.5)
			"order":
				var od: Dictionary = engine.current_order()
				if od.has("text"):
					_show_banner(tr(od.text), 4.0)
				SoundLib.play(self, "wolf/howl_short", -8.0)
			"order_done":
				SoundLib.play(self, "reward/coin_short", -8.0)
				_ring(engine.hero.p, Color("8fe0ff"), 90.0, 0.5)
			"spotted":
				SoundLib.play(self, "reward/powerup", -10.0)
				_ring(e[2], Color("ffd98a"), 120.0, 0.7)
				# Only a mission that asks for a report says so (it showed on every hunt until 2026-12-13).
				var reports := false
				for ob in engine.mission.objectives:
					if str(ob.t) == "report":
						reports = true
				if reports:
						_show_banner(tr("Prey found! Howl at the den to report it."), 2.5)
			"reported":
				SoundLib.play(self, "wolf/howl_pack_medium", -6.0)
				_show_banner(tr("Reported! The pack goes hunting."), 2.5)
			"pack_hunt":
				_ring(e[1], Color("ffd98a"), 160.0, 0.9)
			"lunge":
				SoundLib.play(self, "wolf/snarl", -8.0)
			"hit":
				# [at, direction, weight 0..1, who]: the blow is felt (a held frame, a shake, a puff the way it pushes).
				var hw: float = float(e[3])
				var who: String = str(e[4])
				if hw >= 0.5:
					_hit_stop = maxf(_hit_stop, 0.03 + 0.07 * hw)
				if who != "hero":            # the hero's own hurt already shakes ("kick")
					shake = minf(1.0, shake + 0.3 * hw)
				for i in int(4 + 6 * hw):
					var hv: Vector2 = (e[2] as Vector2).rotated(randf_range(-0.5, 0.5)) * randf_range(90.0, 240.0) * (0.6 + hw)
					fx.append([(e[1] as Vector2) + hv * 0.04, hv, 0.0, randf_range(0.25, 0.5), Color("d8c8a0"), 9.0, 2.0, 3.0])
				if USE_3D and world != null:
					if world.has_method("shake"):
						world.shake(0.25 + 0.45 * hw)
					if world.has_method("burst"):
						world.burst("heavy" if hw >= 0.8 else "hit", e[1], e[2])
				if hw >= 0.7 and who != "hero":
					_vibrate(35)
			"land":
				puffs.append([e[1], 0.0, Color("d8d0b8")])
				if USE_3D and world != null:
					if world.has_method("burst"):
						world.burst("land", e[1], Vector2.ZERO)
					if world.has_method("shake") and str(e[3]) != "hop":
						world.shake(0.2)
			"tele":
				_ring(e[1], Color(1.0, 0.35, 0.25, 0.8), 70.0, 0.45)
				SoundLib.play(self, "wolf/snarl", -12.0)
			"dodge":
				_ring(e[1], Color(0.8, 1.0, 0.85, 0.9), 110.0, 0.4)
				_show_banner(tr("Dodged!"), 1.0)
				if USE_3D and world != null and world.has_method("burst"):
					world.burst("dodge", e[1], Vector2.ZERO)
			"crit":
				_show_banner(tr("Off balance: a deep bite!"), 1.2)
			"prime":
				_show_banner(tr("The herd's leader is down: twice the meat."), 3.0)
				SoundLib.play(self, "reward/accomplished", -6.0)
			"charge_warn":
				_show_banner(tr("The herd turns on you! Let go and move, or have the pack on Guard."), 3.0)
			"charge":
				SoundLib.play(self, "creature/roar", -9.0)
			"blocked":
				_ring(e[1], Color("ffd98a"), 120.0, 0.5)
				_show_banner(tr("The pack turned the charge."), 1.8)
			"alpha_yield":
				SoundLib.play(self, "wolf/howl_lone", -4.0)
				_show_banner(tr("Sable yields. The pack is yours."), 3.5)
			"win":
				SoundLib.play(self, "reward/accomplished")
				SoundLib.play(self, "wolf/howl_lone", -7.0)
			"fail":
				SoundLib.play(self, "ui/wrong")

# ---------- result, rank ----------

func _game_over() -> void:
	result_recorded = true
	started = false
	SaveUtil.delete(SAVE_PATH)
	var res: Dictionary = engine.result()
	var win: bool = res.outcome == "win"
	var lines: Array = []
	var buttons: Array = []
	if info:
		info.add("Games played")
		info.result("win" if win else "loss")
	if win:
		SoundLib.play(self, "jingles/win_succeeded")
		if str(setup.get("kind", "")) == "campaign":
			lines = _campaign_result(res, buttons)
		else:
			if info:
				info.add("Quick missions won")
			buttons = [{"text": tr("New Quick Mission"), "action": _quick_start_last},
				{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home}]
	else:
		lines.append(tr("The den has fallen.") if engine.fail_reason == "den" else tr("Time ran out."))
		buttons = [{"text": tr("Try Again"), "action": _restart},
			{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home}]
	_show_result(win, int(res.get("stars", 0)) if win else 0, lines, buttons)
	_music("stop", "")

## The result card, the pack's way (2026-12-13): the moon and the howlers, the stars as three paw prints,
## then the quote. The owner asked for the lines "that talk about what we just did" to go (the time, the
## mission's closing words, the renown) and for no "See board" button: the card is this game's own, not the
## shared dialog, so the app adds nothing to it (no PanelContainer inside: that is how the app finds one).
func _show_result(win: bool, stars: int, lines: Array, buttons: Array) -> void:
	if is_instance_valid(end_dialog):
		end_dialog.queue_free()
	var title := tr("Mission complete!") if win else tr("Mission failed.")
	var bone := Color("e8dcc0")
	end_dialog = Control.new()
	end_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	end_dialog.draw.connect(_draw_result_dim.bind(end_dialog))
	add_child(end_dialog)
	end_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_dialog.set_meta("text", "\n".join([title] + lines))
	var center := CenterContainer.new()
	end_dialog.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := MarginContainer.new()
	card.add_theme_constant_override("margin_left", 34)
	card.add_theme_constant_override("margin_right", 34)
	card.add_theme_constant_override("margin_top", 18)
	card.add_theme_constant_override("margin_bottom", 26)
	card.draw.connect(_draw_result_card.bind(card))
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(minf(520.0, size.x - 120.0), 0)
	card.add_child(box)
	var art_h := clampf(size.y * 0.3, 120.0, 230.0)
	if ResourceLoader.exists("res://games/wolf_pack/art/howl.webp"):
		# The owner's howling wolf (2026-12-13).
		var pic := TextureRect.new()
		pic.texture = load("res://games/wolf_pack/art/howl.webp")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(0, art_h)
		pic.modulate = Color.WHITE if win else Color(0.7, 0.55, 0.55)
		box.add_child(pic)
	else:
		var art := Control.new()
		art.custom_minimum_size = Vector2(0, art_h)
		art.clip_contents = true
		art.modulate = Color.WHITE if win else Color(0.75, 0.62, 0.62)
		art.draw.connect(_draw_home_logo.bind(art))
		box.add_child(art)
	var tl := _label(title, 32, Color("ffd98a") if win else Color("ff9a86"))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tl)
	if win and USE_3D and world != null and world.air != null:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 14)
		for i in 3:
			var pw := TextureRect.new()
			pw.texture = world.air.paw_texture()
			pw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pw.custom_minimum_size = Vector2(40, 40)
			pw.modulate = Color("ffd24a") if i < stars else Color(1, 1, 1, 0.16)
			row.add_child(pw)
		box.add_child(row)
	elif win:
		var st := _label(_stars_text(stars), 28, Color("ffd24a"))
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(st)
	for line in lines:
		var ll := _label(str(line), 20, bone)
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(ll)
	var ql := _label(_quote_line(quote_i), 17, Color(0.72, 0.79, 0.9))
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ql)
	if info:
		var sl := _label(info.summary(["Prey caught", "Missions won"]), 15, Color(bone, 0.55))
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(sl)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 10)
	box.add_child(brow)
	var first := true
	for spec in buttons:
		var b := Button.new()
		b.text = str(spec.text)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 54)
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
		var bg := Color(0.5, 0.37, 0.12, 0.97) if first else Color(0.1, 0.1, 0.11, 0.95)
		b.add_theme_stylebox_override("normal", _key_style(bg, 0.55))
		b.add_theme_stylebox_override("hover", _key_style(bg.lightened(0.12), 0.8))
		b.add_theme_stylebox_override("pressed", _key_style(bg.darkened(0.15), 0.8))
		b.pressed.connect(_result_pick.bind(spec.action))
		brow.add_child(b)
		first = false

func _result_pick(action: Callable) -> void:
	if is_instance_valid(end_dialog):
		end_dialog.visible = false
	if action.is_valid():
		action.call()

func _draw_result_dim(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.01, 0.02, 0.05, 0.7))

func _draw_result_card(c: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.1, 0.97)
	sb.set_corner_radius_all(22)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.91, 0.86, 0.75, 0.45)
	sb.shadow_size = 14
	sb.shadow_color = Color(0, 0, 0, 0.5)
	c.draw_style_box(sb, Rect2(Vector2.ZERO, c.size))
	# Three claw marks in the corner.
	for j in 3:
		var o := Vector2(c.size.x - 74.0 + j * 15.0, 20.0)
		c.draw_line(o + Vector2(10, 0), o + Vector2(-8, 44), Color(0.91, 0.86, 0.75, 0.22), 3.0, true)

## Pays out renown, stores the stars, and reports a promotion. Returns the lines for the result card:
## a promotion and what it brings, and the last line of the story. (It also told the mission's closing
## words and "Renown +n" until 2026-12-13.)
func _campaign_result(res: Dictionary, buttons: Array) -> Array:
	var m: Dictionary = Data.mission(str(setup.mission))
	var first: bool = not camp.done.has(m.id)
	var gain := Data.reward_for(m, int(res.stars), first)
	var old_rank := int(m.get("rank", 0))
	camp.renown = int(camp.renown) + gain
	var prev: Dictionary = camp.done.get(m.id, {}) if camp.done.get(m.id, null) is Dictionary else {}
	var best_t: float = minf(float(prev.get("best", 1e9)), float(res.time))
	camp.done[m.id] = {"stars": maxi(int(prev.get("stars", 0)), int(res.stars)), "best": best_t}
	_camp_save()
	var new_rank := _rank()
	if info:
		info.add("Missions won")
		info.high("Missions done", camp.done.size())   # different missions won (2026-12-16: badge The Whole Tale)
		info.high("Rank", new_rank + 1)
	var out: Array = []
	if new_rank > old_rank:
		var promo: String = tr("Promoted to %s!") % tr(Data.rank(new_rank).name)
		for g in Data.rank(new_rank).gain:
			promo += "\n• " + tr(g)
		out.append(promo)
	var idx := Data.mission_index(m.id)
	if idx + 1 < Data.MISSIONS.size():
		buttons.append({"text": tr("Next Mission"), "action": _next_from_result.bind(Data.MISSIONS[idx + 1].id)})
	else:
		if info:
			info.high("Rank", Data.RANKS.size())    # the whole story told: Elder of Stonewater
		out.append(tr("The valley is yours. The howl carries on."))
	buttons.append({"text": tr("Replay"), "action": _restart})
	buttons.append({"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home})
	return out

func _next_from_result(id: String) -> void:
	_start_setup({"kind": "campaign", "mission": id, "rank": int(Data.mission(id).get("rank", 0))})

# ---------- map streaming ----------

## Keeps only the 3 x 3 chunks round the camera loaded (design §9). Scenery per chunk is
## generated from the map seed + chunk, so a chunk always looks the same when it comes back.
func _stream_chunks() -> void:
	var want: Array = []
	var ctr := E.chunk_of(cam)
	var vs := _view_size()
	var rad := clampi(int(ceil(maxf(vs.x, vs.y) / 2.0 / E.CHUNK)), 1, 3)   # wider or lower views need a bigger ring
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			var q := Vector2i(ctr.x + dx, ctr.y + dy)
			if q.x >= 0 and q.y >= 0 and float(q.x) * E.CHUNK < engine.W and float(q.y) * E.CHUNK < engine.H:
				want.append(q)
	for c in chunks.keys():
		if not c in want:
			chunks.erase(c)
	for c in want:
		if not chunks.has(c):
			chunks[c] = _make_chunk(c)

## Items: [texture, pos, scale, painted, snow cap] for a painted tree / bush / boulder.
## Placed on a jittered 72 px grid from the map seed: thick where the forest is, a lone
## tree here and there, boulders at the foot of the cliffs, bushes on the forest edges.
func _make_chunk(c: Vector2i) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(c.x, c.y, engine.seed_used))
	var out: Array = []
	var t = engine.terrain
	var snowy: bool = t.snowy
	var g := 72.0
	for gy in int(E.CHUNK / g):
		for gx in int(E.CHUNK / g):
			var p := Vector2(float(c.x) * E.CHUNK + (gx + r.randf()) * g, float(c.y) * E.CHUNK + (gy + r.randf()) * g)
			var roll := r.randf()
			if not _free_ground(p):
				continue
			var near_cliff: bool = t.slope_at(p + Vector2(0, -90)) > 0.1
			var fo: float = t.forest_at(p)
			if roll < fo * 0.5 or roll < 0.006:
				if r.randf() < (0.06 if snowy else 0.22):
					var lv := r.randi() % 3
					out.append([Art.tex("leafy", lv), p, r.randf_range(0.9, 1.25), true, false, "leafy", lv])
				else:
					var pv := r.randi() % 4
					out.append([Art.tex("pine", pv), p, r.randf_range(0.95, 1.4), true, snowy, "pine", pv])
			elif near_cliff and roll < 0.25:
				var rv := r.randi() % 3
				out.append([Art.tex("rock", rv), p, r.randf_range(0.6, 1.3), true, snowy, "rock", rv])
			elif fo > 0.08 and fo < 0.4 and roll < 0.16:
				var bv := r.randi() % 3
				out.append([Art.tex("bush", bv), p, r.randf_range(0.9, 1.3), true, snowy, "bush", bv])
	out.sort_custom(func(a, b): return a[1].y < b[1].y)
	return out

## Dry, flat, off the trail and away from the den and Howl Point: room for scenery.
func _free_ground(p: Vector2) -> bool:
	var t = engine.terrain
	if t.water_at(p) >= 0.03 and not t.frozen:
		return false
	if t.frozen and t.water_at(p) >= 0.03:
		return false
	return p.distance_to(engine.den) > 260.0 and p.distance_to(engine.landmark) > 200.0 \
		and t.trail_at(p) < 0.35 and t.slope_at(p) < 0.06

## The map's fog picture. Painted whole only for a new land or a load; after that only the cells the pack has
## just uncovered (2026-12-16: the doubled land has ~1.1 million cells, a whole repaint every half second
## took ~0.5 s and froze the game twice a second).
var _fog_img: Image
var _fog_gen := -1

func _update_fog() -> void:
	if not CORNER_MAP:
		engine.revealed_new.clear()     # nobody looks (the big map has its own marks)
		return
	var unseen := Color(0.03, 0.04, 0.06)
	var fw: int = engine.FOG_W
	if _fog_img == null or _fog_gen != engine.revealed_gen or _fog_img.get_width() != fw or _fog_img.get_height() != engine.FOG_H:
		_fog_gen = engine.revealed_gen
		_fog_img = Image.create(fw, engine.FOG_H, false, Image.FORMAT_RGBA8)
		_fog_img.fill(unseen)
		for i in engine.revealed.size():
			if engine.revealed[i] == 1:
				_fog_img.set_pixel(i % fw, i / fw, _fog_col(i))
		engine.revealed_new.clear()
		fog_tex = ImageTexture.create_from_image(_fog_img)
		return
	if engine.revealed_new.is_empty():
		return
	for i in engine.revealed_new:
		_fog_img.set_pixel(i % fw, i / fw, _fog_col(i))
	engine.revealed_new.clear()
	fog_tex.update(_fog_img)

## One seen cell's colour: the land's, or mud brown.
func _fog_col(i: int) -> Color:
	var fw: int = engine.FOG_W
	var p := Vector2(i % fw, i / fw) * 32.0
	for r in engine.mud:
		if (r as Rect2).has_point(p):
			return Color(0.35, 0.26, 0.15)
	return map_cols[i] if i < map_cols.size() else Color(0.03, 0.04, 0.06)

# ---------- drawing ----------

## Builds the ground pictures once per map (one soft blur pass, blown up 4x with cubic
## filtering so the shader sees smooth slopes, not cells) and the minimap colours.
## 2026-12-31: only for the flat 2D game and the corner map. Neither has been on the screen since 2026-12-13 (USE_3D,
## CLEAN_HUD), yet they were painted at every start: about 40 of its 90 seconds on the owner's PC.
const CORNER_MAP := not (USE_3D and CLEAN_HUD)
func _build_terrain() -> void:
	if USE_3D and not CORNER_MAP:
		return
	var t = engine.terrain
	var key := "%s:%d:%d:%d" % [str(engine.mapd.get("type", "")), engine.seed_used, engine.W, engine.H]
	if key == terrain_key and height_tex != null:
		return
	terrain_key = key
	var hm: PackedFloat32Array = t.height
	var nb := hm.duplicate()
	for y in t.gh:
		for x in t.gw:
			var sum := 0.0
			var wsum := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var xx := clampi(x + dx, 0, t.gw - 1)
					var yy := clampi(y + dy, 0, t.gh - 1)
					var w := 4.0 if dx == 0 and dy == 0 else (2.0 if dx == 0 or dy == 0 else 1.0)
					sum += hm[yy * t.gw + xx] * w
					wsum += w
			nb[y * t.gw + x] = sum / wsum
	var img := Image.create_from_data(t.gw, t.gh, false, Image.FORMAT_RF, nb.to_byte_array())
	img.resize(t.gw * 4, t.gh * 4, Image.INTERPOLATE_CUBIC)
	height_tex = ImageTexture.create_from_image(img)
	var inf: Image = t.info_image()
	inf.resize(t.gw * 4, t.gh * 4, Image.INTERPOLATE_BILINEAR)
	info_tex = ImageTexture.create_from_image(inf)
	var mat: ShaderMaterial = terrain.material
	var pal: Array = PALETTES.get(str(engine.mapd.get("type", "hills")), PALETTES.hills)
	for i in 6:
		mat.set_shader_parameter(["c_deep", "c_shallow", "c_shore", "c_low", "c_high", "c_rock"][i], Color(pal[i]))
	mat.set_shader_parameter("sea", 0.0)
	mat.set_shader_parameter("rock", 0.8)
	mat.set_shader_parameter("relief", 40.0)
	mat.set_shader_parameter("snowy", 1.0 if t.snowy else 0.0)
	mat.set_shader_parameter("frozen", 1.0 if t.frozen else 0.0)
	mat.set_shader_parameter("night", 1.0 if bool(engine.mapd.get("night", false)) else 0.0)
	mat.set_shader_parameter("height_tex", height_tex)
	mat.set_shader_parameter("info_tex", info_tex)
	map_cols.resize(engine.FOG_W * engine.FOG_H)
	for y in engine.FOG_H:
		for x in engine.FOG_W:
			map_cols[y * engine.FOG_W + x] = t.map_color((Vector2(x, y) + Vector2(0.5, 0.5)) * 32.0)

func _draw_terrain() -> void:
	if height_tex == null or not (started or engine.is_over()):
		return
	var off := Vector2.ZERO
	if shake > 0.0:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 8.0
	var mat: ShaderMaterial = terrain.material
	mat.set_shader_parameter("t", float(Time.get_ticks_msec() % 1000000) / 1000.0)
	var t = engine.terrain
	terrain.draw_texture_rect(height_tex, Rect2(_w2s(Vector2.ZERO) + off, Vector2(t.gw * E.T.CELL * zoom, t.gh * E.T.CELL * zoom * tilt)), false)

func _w2s(p: Vector2) -> Vector2:
	if USE_3D and world != null and engine.terrain != null:
		return world.screen_xy(p)
	var d := (p - cam) * zoom
	return Vector2(d.x, d.y * tilt) + size / 2.0

func _draw_field() -> void:
	var c := field
	var off := Vector2.ZERO
	if shake > 0.0:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 8.0
	_shake_off = off
	c.draw_set_transform(off)
	if engine.terrain == null:
		return
	# Ground, water and cliffs are the terrain node's shader (under this one).
	# Tree and boulder shadows first, cast to the lower right (sun top-left).
	var shadow := Art.tex("shadow", 0)
	var vr := Rect2(cam - _view_size() / 2.0 - Vector2(200, 300), _view_size() + Vector2(400, 600))
	for ch in ([] if USE_3D else chunks.values()):
		for s in ch:
			if vr.has_point(s[1]):
				var ssz: float = (s[0] as Texture2D).get_width() * float(s[2]) * zoom
				c.draw_texture_rect(shadow, Rect2(_w2s(s[1]) + Vector2(-0.3, -0.35) * ssz, Vector2(ssz * 1.1, ssz * 0.9)), false)
	# Mist rising off the waterfalls.
	for fp in engine.terrain.falls:
		if vr.has_point(fp) and not USE_3D:
			for k in 4:
				var ph: float = engine.time * 0.7 + k * 1.7
				var mp := _w2s(fp + Vector2(sin(ph) * 40.0, 60.0 + fposmod(ph * 30.0, 80.0)))
				var ms := (90.0 + k * 20.0) * zoom
				c.draw_texture_rect(shadow, Rect2(mp - Vector2(ms, ms) / 2.0, Vector2(ms, ms)), false, Color(8, 8, 8, 0.35))
	# Mud: slows everybody. Brown with a dashed edge, so it isn't colour alone.
	for r in engine.mud:
		var rr: Rect2 = r
		if USE_3D and world != null and world.get("draws_mud") == true:
			continue   # the 3D world lays the mud on the ground itself (2026-12-13)
		if USE_3D:
			# On the 3D ground: the four corners projected, brown with a dark rim.
			var q := PackedVector2Array([_w2s(rr.position), _w2s(Vector2(rr.end.x, rr.position.y)), _w2s(rr.end), _w2s(Vector2(rr.position.x, rr.end.y))])
			if q[0].x > -9999.0 and q[1].x > -9999.0 and q[2].x > -9999.0 and q[3].x > -9999.0:
				c.draw_colored_polygon(q, Color(0.3, 0.22, 0.12, 0.6))
				q.append(q[0])
				c.draw_polyline(q, Color(0.15, 0.1, 0.05), 3.0)
			continue
		var a := _w2s(rr.position)
		var sz := rr.size * zoom
		c.draw_rect(Rect2(a, sz), Color(0.3, 0.22, 0.12, 0.75))
		var dash := 22.0 * zoom
		var x := 0.0
		while x < sz.x:
			c.draw_line(a + Vector2(x, 0), a + Vector2(minf(x + dash * 0.6, sz.x), 0), Color(0.15, 0.1, 0.05), 3.0)
			c.draw_line(a + Vector2(x, sz.y), a + Vector2(minf(x + dash * 0.6, sz.x), sz.y), Color(0.15, 0.1, 0.05), 3.0)
			x += dash
	_draw_den(c)
	_draw_landmark(c)
	for po in engine.posts:
		_draw_post(c, po)
	if not USE_3D:
		# In 3D these are in the world: wolf_pack_air.gd lays paw prints and blows the scent plume.
		_draw_prints(c)
		_draw_scent_trail(c)
		_draw_order_marker(c)
	# Sense: scent trails behind every animal (age fades them).
	if not USE_3D and (engine.sense_t > 0.0 or engine.trails.size() > 0):
		for t in engine.trails:
			var q := _w2s(t[1])
			var al: float = clampf(1.0 - t[2] / 6.0, 0.0, 1.0) * (1.0 if engine.sense_t > 0.0 else 0.4)
			c.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), Color(1, 0.85, 0.4, 0.5 * al))
	# Y-sorted pass: tall scenery, animals and wolves by their feet.
	var view := Rect2(cam - _view_size() / 2.0 - Vector2(200, 300), _view_size() + Vector2(400, 600))
	var items: Array = []
	for ch in ([] if USE_3D else chunks.values()):
		for s in ch:
			if view.has_point(s[1]):
				items.append([s[1].y, 0, s])
	for e in engine.herd:
		if e.alive and view.has_point(e.p):
			items.append([e.p.y, 1, e])
	for w in engine.pack:
		if view.has_point(w.p):
			items.append([w.p.y, 2, w])
	for rv in engine.rivals:
		if rv.alive and view.has_point(rv.p):
			items.append([rv.p.y, 4, rv])
	items.append([engine.hero.p.y, 3, engine.hero])
	items.sort_custom(func(a, b): return a[0] < b[0])
	var hs := _w2s(engine.hero.p)
	for it in items:
		match it[1]:
			0:
				_draw_scenery(c, it[2], hs)
			1:
				_draw_animal(c, it[2])
			2:
				var w: Dictionary = it[2]
				_mark_world = w.p
				_draw_wolf(c, _w2s(w.p), w.v, engine.time + w.p.x * 0.01, 1.3 * zoom, w.role, false)
				if w.down_t > 0.0:
					c.draw_string(ThemeDB.fallback_font, _w2s(w.p) + Vector2(-20, -44) * zoom, "💤", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color(1, 1, 1, 0.9))
			3:
				var hr: Dictionary = it[2]
				var sc: float = E.STAGES[engine.stage].scale
				if hr.down_t <= 0.0:
					_draw_wolf(c, _w2s(hr.p), hr.v, engine.time, 1.55 * zoom * sc, engine.role, true)
				else:
					_draw_wolf(c, _w2s(hr.p), Vector2.ZERO, 0.0, 1.55 * zoom * sc, engine.role, true)
			4:
				var rv2: Dictionary = it[2]
				_mark_world = rv2.p
				_draw_wolf(c, _w2s(rv2.p), rv2.v, engine.time + rv2.p.y * 0.01, (1.55 if rv2.boss else 1.3) * zoom, "boss" if rv2.boss else "rival", false)
				if rv2.hp < rv2.max_hp or not USE_3D:   # a bar only once the fight is on
					_hp_bar(c, _w2s(rv2.p) + Vector2(-22, -50) * zoom, 44.0 * zoom, rv2.hp / rv2.max_hp)
	if engine.target_id != -1 and engine.command in ["drive", "flank", "strike"]:
		var tg: Dictionary = engine.animal(engine.target_id)
		if not tg.is_empty() and tg.alive:
			_draw_target(c, _w2s(tg.p))
	for p in puffs:
		var a2: float = 1.0 - p[1] / 0.7
		var sz2: float = (14.0 + p[1] * 50.0) * zoom
		var q2 := _w2s(p[0])
		c.draw_rect(Rect2(q2 - Vector2(sz2, sz2) / 2.0, Vector2(sz2, sz2)), Color(p[2], 0.4 * a2))
	_draw_fx(c)
	c.draw_set_transform(Vector2.ZERO)
	# A soft edge darkening, and darker while Sense is on (3D: the colours drain instead).
	if engine.sense_t > 0.0 and not USE_3D:
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.12, 0.28))
	# The raiders' night: a blue-black veil over the fight for the den.
	if engine.mission.has("waves"):
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.12, 0.22))
	if bool(engine.mapd.get("night", false)):
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.16, 0.34))

func _draw_scenery(c: CanvasItem, s: Array, hero_screen: Vector2) -> void:
	var tex: Texture2D = s[0]
	var sz: Vector2 = tex.get_size() * float(s[2]) * zoom
	var p := _w2s(s[1])
	var rect := Rect2(p - Vector2(sz.x / 2.0, sz.y * 0.7), sz)
	var a := 1.0
	# Tall things fade when the hero stands behind them (design §2).
	if tex.get_height() > 40 and rect.has_point(hero_screen) and s[1].y > engine.hero.p.y:
		a = 0.4
	var snow: bool = s.size() > 4 and s[4]
	c.draw_texture_rect(tex, rect, false, Color(1.1, 1.22, 1.4, a) if snow else Color(1, 1, 1, a))
	if snow:
		# A cap of snow on the crown (soft white blob; the shadow picture is a soft disc).
		var cap := Art.tex("soft", 0)
		var cw := sz.x * 0.7
		c.draw_texture_rect(cap, Rect2(p + Vector2(-cw / 2.0, -sz.y * 0.62), Vector2(cw, cw * 0.75)), false, Color(0.96, 0.98, 1.0, 0.8 * a))
		c.draw_texture_rect(cap, Rect2(p + Vector2(-cw * 0.3, -sz.y * 0.38), Vector2(cw * 0.6, cw * 0.4)), false, Color(0.96, 0.98, 1.0, 0.45 * a))

## The glowing scent trail from the hero to what the nose found: flowing dashes that
## run toward the prey, fading with distance (shorter reach until the Scout rank).
func _draw_scent_trail(c: CanvasItem) -> void:
	var pts: PackedVector2Array = engine.scent.pts
	if pts.size() < 2:
		return
	var lit: float = 1.0 if (engine.sense_t > 0.0 or engine.guide_scent) else clampf(engine.scent_t / 3.0, 0.0, 1.0)
	if lit <= 0.0:
		return
	var col: Color = SCENT_COL.get(str(engine.scent.kind), SCENT_COL.goal)
	var reach: float = 2400.0 if engine.has_ability("far_sense") else 1500.0
	if engine.guide_scent:
		reach = 3200.0
	var t: float = engine.time
	var dash := 30.0
	var gap := 26.0
	var period := dash + gap
	var run := 0.0
	var lw := maxf(3.0, 7.0 * zoom)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg := a.distance_to(b)
		if seg < 0.5:
			continue
		var dir := (b - a) / seg
		var at := -fposmod(t * 150.0 - run, period)   # dashes slide toward the prey
		while at < seg:
			var d0 := maxf(at, 0.0)
			var d1 := minf(at + dash, seg)
			if d1 > d0:
				var fade: float = clampf(1.0 - (run + d0) / reach, 0.0, 1.0)
				if fade > 0.0:
					var pa := _w2s(a + dir * d0)
					var pb := _w2s(a + dir * d1)
					c.draw_line(pa, pb, Color(col, 0.22 * fade * lit), lw * 2.6)
					c.draw_line(pa, pb, Color(col, 0.9 * fade * lit), lw)
			at += period
		run += seg
		if run > reach:
			break
	# The end of the trail pulses when it is in reach.
	if run <= reach + 1.0 and engine.scent.has("to"):
		var q := _w2s(engine.scent.to)
		var pulse := 0.5 + 0.5 * sin(t * 5.0)
		c.draw_arc(q, (26.0 + 10.0 * pulse) * zoom, 0.0, TAU, 20, Color(col, 0.8 * lit), 3.0)

## Footprints in the snow, fading as the snow settles back.
func _draw_prints(c: CanvasItem) -> void:
	if prints.is_empty():
		return
	var soft := Art.tex("soft", 0)
	for q in prints:
		var al: float = clampf(1.0 - float(q[1]) / 9.0, 0.0, 1.0) * 0.5
		var sp := _w2s(q[0])
		var sz := 11.0 * zoom
		c.draw_texture_rect(soft, Rect2(sp - Vector2(sz, sz * 0.7) / 2.0, Vector2(sz, sz * 0.7)), false, Color(0.35, 0.45, 0.62, al))

## Where the alpha's current order points: a ring on the ground (and its radius).
func _draw_order_marker(c: CanvasItem) -> void:
	var m = engine.order_marker()
	if m == null:
		return
	var o: Dictionary = engine.current_order()
	var q := _w2s(m)
	var pulse := 0.5 + 0.5 * sin(engine.time * 4.0)
	var r: float = float(o.get("r", 200.0)) * zoom
	var col := Color("8fe0ff") if str(o.k) != "hold" else Color("ffd98a")
	c.draw_arc(q, r, 0.0, TAU, 40, Color(col, 0.35 + 0.25 * pulse), 4.0)
	c.draw_arc(q, r * 0.55, 0.0, TAU, 28, Color(col, 0.18), 2.0)
	var h := Vector2(0, -34.0 - 6.0 * pulse) * zoom
	c.draw_colored_polygon(PackedVector2Array([q + h, q + h + Vector2(-12, -18) * zoom, q + h + Vector2(12, -18) * zoom]), Color(col, 0.9))

func _draw_den(c: CanvasItem) -> void:
	var p := _w2s(engine.den)
	var k := zoom
	if not USE_3D:                      # (2026-12-31: the picture was painted, dot by dot, and then not used)
		var tex := Art.den()
		var sz := tex.get_size() * 1.2 * k
		c.draw_texture_rect(Art.tex("shadow", 0), Rect2(p + Vector2(-sz.x * 0.45, -sz.y * 0.2), Vector2(sz.x * 1.05, sz.y * 0.75)), false)
		c.draw_texture_rect(tex, Rect2(p - Vector2(sz.x / 2.0, sz.y * 0.62), sz), false)
	_place_label(c, p + Vector2(0, 78) * k, tr("Den"), k, _label_alpha(engine.den))
	if engine.den_hp < 100.0:
		_hp_bar(c, p + Vector2(-50, -86) * k, 100.0 * k, engine.den_hp / 100.0)

func _draw_landmark(c: CanvasItem) -> void:
	var p := _w2s(engine.landmark)
	var k := zoom
	if not USE_3D:
		var tex := Art.spire()
		var sz := tex.get_size() * 1.1 * k
		c.draw_texture_rect(Art.tex("shadow", 0), Rect2(p + Vector2(-sz.x * 0.3, -sz.y * 0.15), Vector2(sz.x * 1.2, sz.y * 0.45)), false)
		c.draw_texture_rect(tex, Rect2(p - Vector2(sz.x / 2.0, sz.y * 0.88), sz), false)
	_place_label(c, p + Vector2(0, 54) * k, tr("Howl Point"), k, _label_alpha(engine.landmark))
	if engine.reached:
		c.draw_arc(p + Vector2(0, 10) * k, 130.0 * k, 0, TAU, 32, Color("ffd24a"), 3.0)

## A scent post. 3D: the world stands a stump there; a paw hangs over it (grey with a ring = not
## marked yet, gold with a tick = marked), sized by how far it is, shown near the hero or while Sense is on.
## 2D (old): a stake with a flag. Unmarked = grey flag with a ring; marked = gold flag with a tick.
func _draw_post(c: CanvasItem, po: Dictionary) -> void:
	var p := _w2s(po.p)
	var k := zoom
	if not Rect2(Vector2(-80, -120), size + Vector2(160, 240)).has_point(p):
		return
	var done: bool = po.marked
	if USE_3D and world != null:
		var a: float = maxf(_focus(), clampf(1.0 - (engine.hero.p.distance_to(po.p) - 1500.0) / 700.0, 0.0, 1.0))
		var top: Vector2 = world.screen_xy(po.p, 1.9)
		if a <= 0.02 or top.x < -9000.0:
			return
		var ppm: float = p.distance_to(world.screen_xy(po.p, 1.0))   # px per metre at the post
		var sz: float = clampf(ppm * 0.9, 14.0, 46.0)
		var bob := sin(engine.time * 2.0 + po.p.x) * sz * 0.06
		var at := top + Vector2(0, bob)
		var col := Color("ffd24a") if done else Color(0.86, 0.9, 0.96)
		c.draw_texture_rect(world.air.paw_texture(), Rect2(at - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), false, Color(col, a))
		if done:
			c.draw_polyline(PackedVector2Array([at + Vector2(0.25, 0.3) * sz, at + Vector2(0.42, 0.48) * sz, at + Vector2(0.75, 0.1) * sz]), Color(1, 1, 1, a), maxf(2.0, sz * 0.1))
		else:
			c.draw_arc(at, sz * 0.78, 0, TAU, 20, Color(col, 0.55 * a), maxf(1.5, sz * 0.06))
		return
	c.draw_circle(p, 26.0 * k, Color(1, 0.85, 0.3, 0.18 if done else 0.1))
	c.draw_line(p, p + Vector2(0, -56) * k, Color("5a4630"), 5.0 * k)
	var flag := Color("ffd24a") if done else Color("b8bcc4")
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(2, -56) * k, p + Vector2(34, -46) * k, p + Vector2(2, -34) * k]), flag)
	if done:
		c.draw_polyline(PackedVector2Array([p + Vector2(8, -46) * k, p + Vector2(14, -41) * k, p + Vector2(24, -50) * k]), Color(0.1, 0.1, 0.1), 2.5 * k)
	else:
		c.draw_arc(p + Vector2(14, -45) * k, 5.0 * k, 0, TAU, 10, Color(0.15, 0.15, 0.15), 2.0 * k)

var _mark_alpha := 1.0                # this wolf's mark, 0..1 (3D: see _draw_wolf)
var _mark_world := Vector2.ZERO       # where that wolf stands on the map
## A wolf from above: body, head, ears, tail, legs. role marks packmates with a shape.
func _draw_wolf(c: CanvasItem, p: Vector2, v: Vector2, t: float, k: float, role: String, hero: bool) -> void:
	var d: Vector2 = v.normalized() if v.length() > 8.0 else Vector2.RIGHT
	if not hero and v.length() <= 8.0:
		d = (engine.hero.face as Vector2)
		if role == "rival" or role == "boss":
			d = (engine.hero.p - p).normalized() if engine.hero.p != p else Vector2.LEFT
	var run := sin(t * 14.0) * clampf(v.length() / 200.0, 0.0, 1.0)
	# Painted wolf (wolf_pack_art.gd), turned to face where it runs, legs striding. Roles
	# without their own fur (guardian, rival, boss) wear the leader's, tinted.
	var fr := 1
	if v.length() > 20.0:
		fr = 0 if run < -0.3 else (2 if run > 0.3 else 1)
	var tint := Color.WHITE
	match role:
		"guardian": tint = Color("c8b090")
		"rival": tint = Color("e0a0a0")
		"boss": tint = Color("8a6a70")
	if not USE_3D:
		_draw_sprite_animal(c, Art.wolf(role if role in Art.WOLF_FUR else "leader", fr), p, d, k * 0.95, tint)
	# Role mark above the head: leader chevron, chaser triangle, attacker diamond, scout ring,
	# guardian square; rivals get a red cross so they are not told apart by colour alone.
	var m := p + Vector2(0, -34) * k
	var gold := Color("ffd24a")
	var r := 6.0 * k
	if USE_3D:
		if p.x < -9000.0:
			return
		var foe: bool = role == "rival" or role == "boss"
		var show: float = _focus()
		if foe:
			show = maxf(show, clampf(1.0 - (engine.hero.p.distance_to(engine.hero.p if hero else _mark_world) - 900.0) / 300.0, 0.0, 1.0))
		if show <= 0.05 or hero:
			return   # (the hero needs no mark: the camera is on it)
		gold.a = show
		_mark_alpha = show
		m = world.screen_xy(_mark_world, 1.5 if role == "boss" else 1.05) + Vector2(0, -12)
		if m.x < -9000.0:
			return
		r = 7.0
		k = 1.0
	match role:
		"leader":
			c.draw_polyline(PackedVector2Array([m + Vector2(-r, -r * 0.5), m + Vector2(0, r * 0.5), m + Vector2(r, -r * 0.5)]), gold if hero else Color(1, 1, 1, _mark_alpha), 3.0 * k)
		"chaser":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r, r), m + Vector2(r, r), m + Vector2(0, -r)]), Color(Color("e8b070"), _mark_alpha))
		"attacker":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r), m + Vector2(r, 0), m + Vector2(0, r), m + Vector2(-r, 0)]), Color(Color("e07a6a"), _mark_alpha))
		"scout":
			c.draw_arc(m, r, 0, TAU, 12, Color(Color("8ad8ff"), _mark_alpha), 3.0 * k)
		"guardian":
			c.draw_rect(Rect2(m - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), Color(Color("b0d890"), _mark_alpha))
		"rival", "boss":
			var rr: float = r * (1.4 if role == "boss" else 1.0)
			c.draw_line(m + Vector2(-rr, -rr), m + Vector2(rr, rr), Color(Color("ff5a4a"), _mark_alpha), 3.0 * k)
			c.draw_line(m + Vector2(-rr, rr), m + Vector2(rr, -rr), Color(Color("ff5a4a"), _mark_alpha), 3.0 * k)
	if hero and role != "leader":
		# The hero's own mark is gold in every role.
		c.draw_arc(m, r * 1.6, 0, TAU, 14, gold, 2.0 * k)

func _draw_animal(c: CanvasItem, e: Dictionary) -> void:
	var p := _w2s(e.p)
	var sp: String = e.sp
	var k: float = zoom * float({"deer": 1.15, "elk": 1.5, "bison": 1.85}.get(sp, 1.5))
	var d: Vector2 = (e.v as Vector2).normalized() if e.v.length() > 5.0 else Vector2.RIGHT.rotated(e.wander)
	var run := sin(engine.time * 16.0 + e.p.x) * clampf(e.v.length() / 200.0, 0.0, 1.0)
	var fr := 1
	if e.v.length() > 20.0:
		fr = 0 if run < -0.3 else (2 if run > 0.3 else 1)
	# One painted elk sprite for the herd; deer and bison are tinted lighter and darker.
	var tint: Color = {"deer": Color("e6cf9c"), "elk": Color.WHITE, "bison": Color("7a5f55")}.get(sp, Color.WHITE)
	if not USE_3D:
		_draw_sprite_animal(c, Art.elk(e.weak, fr), p, d, k * 0.78, tint)
	# Weak target marker (Sense): a diamond with an exclamation. Strong ones: a small ring.
	var above := p + Vector2(0, -38) * k
	if USE_3D and world != null:
		if p.x < -9000.0:
			return   # behind the camera (its far-away point broke the diamond: "triangulation failed")
		above = world.screen_xy(e.p, 2.1 if sp == "deer" else 2.7)   # over the 3D animal's back
	if engine.sense_t > 0.0:
		if e.weak:
			var r := 9.0 * zoom * 1.5
			c.draw_colored_polygon(PackedVector2Array([above + Vector2(0, -r), above + Vector2(r, 0), above + Vector2(0, r), above + Vector2(-r, 0)]), Color("ffd24a"))
			c.draw_line(above + Vector2(0, -r * 0.55), above + Vector2(0, r * 0.1), Color(0.1, 0.1, 0.1), 2.5 * zoom)
			c.draw_rect(Rect2(above + Vector2(-1.3, r * 0.35) * 1.0, Vector2(2.6, 2.6) * zoom), Color(0.1, 0.1, 0.1))
		else:
			c.draw_arc(above, 6.0 * zoom * 1.5, 0, TAU, 12, Color(1, 1, 1, 0.8), 2.0 * zoom)
		_stam_bar(c, p + Vector2(-22, -26) * k, 44.0 * k, e.stam / e.max_stam, e.stam <= e.max_stam * E.TIRED_AT)
	elif e.flee and (not USE_3D or int(e.id) == _chase_id or e.id == engine.hold_id):
		_stam_bar(c, p + Vector2(-22, -26) * k, 44.0 * k, e.stam / e.max_stam, e.stam <= e.max_stam * E.TIRED_AT)
	if e.id == engine.hold_id:
		c.draw_rect(Rect2(p + Vector2(-30, 28) * k, Vector2(60, 7) * k), Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(p + Vector2(-30, 28) * k, Vector2(60 * engine.hold_progress, 7) * k), Color("ff8a4a"))

## Stamina bar over an animal; a notch marks the "tired enough to bite" line (a mark, not just a colour).
func _stam_bar(c: CanvasItem, at: Vector2, w: float, f: float, tired: bool) -> void:
	c.draw_rect(Rect2(at, Vector2(w, 5)), Color(0, 0, 0, 0.55))
	c.draw_rect(Rect2(at, Vector2(w * clampf(f, 0.0, 1.0), 5)), Color("ff8a4a") if tired else Color("8fd8ff"))
	c.draw_line(at + Vector2(w * E.TIRED_AT, -2), at + Vector2(w * E.TIRED_AT, 7), Color.WHITE, 1.5)

func _hp_bar(c: CanvasItem, at: Vector2, w: float, f: float) -> void:
	c.draw_rect(Rect2(at, Vector2(w, 6)), Color(0, 0, 0, 0.6))
	c.draw_rect(Rect2(at, Vector2(w * clampf(f, 0.0, 1.0), 6)), Color("e86a5a"))

func _draw_target(c: CanvasItem, p: Vector2) -> void:
	var r := 34.0 * zoom + sin(engine.time * 6.0) * 3.0
	var col := Color("ffd24a")
	for i in 4:
		var a: float = i * PI / 2.0 + engine.time * 0.8
		c.draw_line(p + Vector2.RIGHT.rotated(a) * r, p + Vector2.RIGHT.rotated(a) * (r + 10.0), col, 3.0)

func _draw_hud() -> void:
	if not started and not engine.is_over():
		return
	var c := hud
	var font := ThemeDB.fallback_font
	var focus := _focus()
	_draw_emblem(c, Vector2(62, 74), 36.0)
	if CLEAN_HUD:
		_draw_compass(c)
		_draw_bottom_bars(c)
	# The goal list, top right (owner 2026-12-13: "to the right: Missions: Catch prey: 0/2"). It was a line in the
	# top middle that came and went. Quiet most of the time, bright when it changes and under Sense.
	var ga: float = maxf(0.62, maxf(clampf(goal_t, 0.0, 1.0), focus))
	var gy := 50.0
	var gw := 420.0
	var gx := size.x - gw - 22.0
	# An upright phone (2026-12-22): the compass fills the top, so the goals start under it, in a column that
	# fits the screen (the word "Mission:" sat on the compass's pines and the line ran under the round button).
	var narrow: bool = size.x < 700.0
	if narrow:
		gw = size.x - 110.0
		gx = size.x - gw - 12.0
		gy = 100.0
	if _goal_lines.size() > 0:
		var head := tr("Mission") + ":"
		c.draw_string_outline(font, Vector2(gx, gy), head, HORIZONTAL_ALIGNMENT_RIGHT, gw, 16, 6, Color(0.02, 0.04, 0.1, 0.8 * ga))
		c.draw_string(font, Vector2(gx, gy), head, HORIZONTAL_ALIGNMENT_RIGHT, gw, 16, Color(0.91, 0.86, 0.75, 0.8 * ga))
		gy += 26.0
		for line in _goal_lines:
			var txt := str(line)
			# Long calls (Sable's lessons) wrap inside the column instead of running off the screen.
			var fs := 20 if txt.length() < 48 else 17
			if narrow:
				fs = 17 if txt.length() < 48 else 15
			c.draw_multiline_string_outline(font, Vector2(gx, gy), txt, HORIZONTAL_ALIGNMENT_RIGHT, gw, fs, 5, 8, Color(0.02, 0.04, 0.1, 0.85 * ga))
			c.draw_multiline_string(font, Vector2(gx, gy), txt, HORIZONTAL_ALIGNMENT_RIGHT, gw, fs, 5, Color(1.0, 0.9, 0.66, ga))
			gy += font.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_RIGHT, gw, fs, 5).y + 6.0
	if engine.mission.has("waves") or engine.den_hp < 100.0:
		var dw := 260.0
		var dx := size.x / 2.0 - dw / 2.0
		var dy := 96.0 if CLEAN_HUD else 44.0
		var tr_ := StyleBoxFlat.new()
		tr_.bg_color = Color(0, 0, 0, 0.5)
		tr_.set_corner_radius_all(5)
		c.draw_style_box(tr_, Rect2(dx, dy, dw, 10))
		var fl := StyleBoxFlat.new()
		fl.bg_color = Color("e8a24a") if engine.den_hp > 35.0 else Color("ff4a3a")
		fl.set_corner_radius_all(5)
		c.draw_style_box(fl, Rect2(dx, dy, maxf(10.0, dw * clampf(engine.den_hp / 100.0, 0.0, 1.0)), 10))
		c.draw_string(font, Vector2(dx, dy + 28), tr("Den"), HORIZONTAL_ALIGNMENT_CENTER, dw, 16, Color(1, 1, 1, 0.9))
	_draw_bite_hint(c)
	_draw_tells(c)
	_draw_pack_marks(c)
	_draw_world_marks(c)
	if wheel_open:
		_draw_wheel(c)
	if found_t > 0.0:
		var fa := clampf(found_t, 0.0, 1.0) * clampf((4.5 - found_t) * 2.0, 0.0, 1.0)
		var fy := size.y * 0.42
		var small := found_head.to_upper()
		c.draw_string_outline(font, Vector2(0, fy), small, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 6, Color(0.02, 0.04, 0.1, 0.8 * fa))
		c.draw_string(font, Vector2(0, fy), small, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(0.86, 0.82, 0.7, fa))
		c.draw_line(Vector2(size.x / 2.0 - 150.0, fy + 9.0), Vector2(size.x / 2.0 + 150.0, fy + 9.0), Color(0.9, 0.86, 0.75, 0.6 * fa), 1.5)
		c.draw_string_outline(font, Vector2(0, fy + 44.0), found_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, 10, Color(0.02, 0.04, 0.1, 0.9 * fa))
		c.draw_string(font, Vector2(0, fy + 44.0), found_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Color(1, 1, 1, fa))
	if banner_t > 0.0 and banner != "":
		var a := clampf(banner_t, 0.0, 1.0)
		var by := size.y * 0.28
		var bx := maxf(60.0, size.x * 0.16)
		c.draw_multiline_string_outline(font, Vector2(bx, by), banner, HORIZONTAL_ALIGNMENT_CENTER, size.x - bx * 2.0, 26, 4, 10, Color(0.02, 0.04, 0.1, 0.9 * a))
		c.draw_multiline_string(font, Vector2(bx, by), banner, HORIZONTAL_ALIGNMENT_CENTER, size.x - bx * 2.0, 26, 4, Color(1, 1, 1, a))

## The one thing always on screen: a wolf howling at the moon. The ring round the moon is the hero's
## health, the thin ring inside it the stamina (it shows only while it is not full). Paws beside it
## are the pack's hunger, five paws = fed; they show when hunger changes or runs low.
func _draw_emblem(c: CanvasItem, at: Vector2, r: float) -> void:
	var h: Dictionary = engine.hero
	var hf: float = clampf(h.hp / h.max_hp, 0.0, 1.0)
	var sf: float = clampf(h.stam / h.max_stam, 0.0, 1.0)
	c.draw_circle(at, r + 7.0, Color(0.02, 0.04, 0.07, 0.5))
	var moon := Color("f4f1de").lerp(Color("ff9a86"), clampf(1.0 - hf * 2.0, 0.0, 1.0))
	c.draw_circle(at, r - 9.0, Color(moon, 0.92))
	# (The Landing's sitting howler was a speck at this size; a head thrown back was tried next and the owner
	# asked "a red and white circle... what is it?", 2026-12-13. Now a wolf's face, seen from the front.)
	# Round 3: the owner's painted wolf (art/howl_head.webp), and words beside the ring and the paws,
	# because he asked twice what they are. The drawn face stays for a pack without the picture.
	# Round 4 (owner 2026-12-22, with the howling wolf now on the compass): "The original wolf head, in the circle
	# to the left. Change it to a paw". The painted head and the drawn face stay below for a pack without a paw.
	var head := _head()
	var paw0: Texture2D = _paw_big()
	if paw0 != null:
		var pr := (r - 9.0) * 0.74
		c.draw_texture_rect(paw0, Rect2(at - Vector2(pr, pr * 0.94), Vector2(pr, pr) * 2.0), false, Color(0.07, 0.1, 0.16, 0.95))
	elif head != null:
		var hr := r - 6.0
		c.draw_texture_rect(head, Rect2(at - Vector2(hr, hr), Vector2(hr, hr) * 2.0), false)
	else:
		_wolf_head(c, at + Vector2(0, 1), (r - 9.0) * 0.86, Color(0.03, 0.05, 0.09), Color(moon, 0.95))
	var say: float = maxf(maxf(clampf(intro_t, 0.0, 1.0), clampf(hp_t, 0.0, 1.0)), _focus())
	if hf < 0.35:
		say = 1.0
	if menu_pop != null and menu_pop.visible:
		say = 0.0
	if say > 0.02 and not CLEAN_HUD:
		var ht := "%s %d%%" % [tr("Health"), int(round(hf * 100.0))]
		c.draw_string_outline(ThemeDB.fallback_font, at + Vector2(r + 14.0, -8.0), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0.02, 0.04, 0.1, 0.8 * say))
		c.draw_string(ThemeDB.fallback_font, at + Vector2(r + 14.0, -8.0), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1.0, 0.62, 0.55, say))
	c.draw_arc(at, r, 0.0, TAU, 40, Color(1, 1, 1, 0.13), 5.0, true)
	var hc := Color("ff6a5a") if hf > 0.3 else Color("ff6a5a").lerp(Color.WHITE, 0.4 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 110.0)))
	if hf > 0.005 and not CLEAN_HUD:
		c.draw_arc(at, r, -PI / 2.0, -PI / 2.0 + TAU * hf, 40, hc, 5.0, true)
	if sf < 0.995 and not CLEAN_HUD:
		c.draw_arc(at, r - 6.5, -PI / 2.0, -PI / 2.0 + TAU * sf, 32, Color("ffd24a") if sf > 0.2 else Color("ff9a4a"), 3.0, true)
	var hungry: float = engine.hunger
	var pa: float = maxf(clampf(hunger_t, 0.0, 1.0), 1.0 if hungry < 45.0 else 0.0)
	pa = maxf(pa, maxf(_focus(), clampf(intro_t, 0.0, 1.0)))
	if menu_pop != null and menu_pop.visible:
		pa = 0.0
	# The paws gave way to three bars (2026-12-13); the paw row is kept below, switched off.
	if not CLEAN_HUD and not (menu_pop != null and menu_pop.visible):
		_draw_needs(c, at + Vector2(r + 14.0, 2.0))
	pa = 0.0
	if pa > 0.02 and USE_3D and world != null:
		var paw: Texture2D = world.air.paw_texture()
		var full := int(ceil(hungry / 20.0))
		var low := hungry < 25.0
		for i in 5:
			var q := at + Vector2(r + 22.0 + i * 24.0, r - 16.0)
			var col := Color(1, 1, 1, 0.22 * pa)
			if i < full:
				col = Color(Color("ff6a4a") if low else Color("ffd98a"), pa * (0.6 + 0.4 * sin(Time.get_ticks_msec() / 130.0) if low else 1.0))
			c.draw_texture_rect(paw, Rect2(q - Vector2(10, 10), Vector2(20, 20)), false, col)
		var hq := at + Vector2(r + 22.0 + 5.0 * 24.0 - 4.0, r - 10.0)
		c.draw_string_outline(ThemeDB.fallback_font, hq, tr("Hunger"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, Color(0.02, 0.04, 0.1, 0.8 * pa))
		c.draw_string(ThemeDB.fallback_font, hq, tr("Hunger"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.85, 0.54, pa))
	if engine.sneaking:
		var sq := at + Vector2(-r, r + 30.0)
		c.draw_string_outline(ThemeDB.fallback_font, sq, tr("Sneaking"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0.02, 0.04, 0.1, 0.8))
		c.draw_string(ThemeDB.fallback_font, sq, tr("Sneaking"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.62, 0.92, 0.68))

## A rounded bar on a dark track, a light top half for gloss; it pulses when low.
func _bar(c: CanvasItem, x: float, y: float, bw: float, label: String, f: float, col: Color) -> void:
	c.draw_string(ThemeDB.fallback_font, Vector2(x, y + 14), label, HORIZONTAL_ALIGNMENT_LEFT, 100, 16, Color(0.92, 0.9, 0.85))
	var tr_ := StyleBoxFlat.new()
	tr_.bg_color = Color(0, 0, 0, 0.45)
	tr_.set_corner_radius_all(7)
	c.draw_style_box(tr_, Rect2(x + 104, y + 1, bw - 104, 16))
	var ff := clampf(f, 0.0, 1.0)
	if ff > 0.01:
		var fl := StyleBoxFlat.new()
		var cc := col
		if ff < 0.25:
			cc = col.lerp(Color.WHITE, 0.35 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)))
		fl.bg_color = cc
		fl.set_corner_radius_all(7)
		c.draw_style_box(fl, Rect2(x + 104, y + 1, maxf(14.0, (bw - 104) * ff), 16))
		c.draw_rect(Rect2(x + 110, y + 3, maxf(2.0, (bw - 104) * ff - 12.0), 5), Color(1, 1, 1, 0.22))

## The map as its own node, so it can fade in with Sense.
func _draw_minimap_ctl() -> void:
	if (not started and not engine.is_over()) or engine.terrain == null:
		return
	_draw_minimap(minimap, Vector2(6, 6))

func _draw_minimap(c: CanvasItem, at: Vector2) -> void:
	var w := 250.0   # 170 until 2026-12-13 (owner: "make the map bigger")
	var hgt: float = w * float(engine.H) / float(engine.W)
	c.draw_style_box(_panel(), Rect2(at - Vector2(6, 6), Vector2(w + 12, hgt + 12)))
	c.draw_rect(Rect2(at, Vector2(w, hgt)), Color(0.03, 0.04, 0.06))
	if fog_tex:
		c.draw_texture_rect(fog_tex, Rect2(at, Vector2(w, hgt)), false)
	c.draw_string(ThemeDB.fallback_font, at + Vector2(w - 16, 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.8, 0.8))
	var sc: float = w / float(engine.W)
	# The landmark is visible from the start (design §8); the den too.
	var lm: Vector2 = at + (engine.landmark as Vector2) * sc
	c.draw_colored_polygon(PackedVector2Array([lm + Vector2(0, -7), lm + Vector2(6, 5), lm + Vector2(-6, 5)]), Color.WHITE)
	var dn: Vector2 = at + (engine.den as Vector2) * sc
	c.draw_rect(Rect2(dn - Vector2(4, 4), Vector2(8, 8)), Color("ffd24a"))
	for po in engine.posts:
		var pp := at + (po.p as Vector2) * sc
		c.draw_rect(Rect2(pp - Vector2(2, 2), Vector2(4, 4)), Color("ffd24a") if po.marked else Color(0.8, 0.8, 0.85))
	for e in engine.herd:
		if e.alive and e.p.distance_to(engine.hero.p) < 800.0:
			c.draw_circle(at + e.p * sc, 2.5, Color("ff9a4a"))
	for r in engine.rivals:
		if r.alive and not r.has("lone") and (r.p.distance_to(engine.hero.p) < 1000.0 or r.mode == "raid"):
			var rp: Vector2 = at + r.p * sc
			c.draw_line(rp + Vector2(-3, -3), rp + Vector2(3, 3), Color("ff4a3a"), 2.0)
			c.draw_line(rp + Vector2(-3, 3), rp + Vector2(3, -3), Color("ff4a3a"), 2.0)
	for wl in engine.pack:
		c.draw_circle(at + wl.p * sc, 2.5, Color("8ad8ff"))
	# You: an arrowhead that turns as the wolf does.
	var hp: Vector2 = at + engine.hero.p * sc
	var hf: Vector2 = engine.hero.face
	hf = hf.normalized() if hf.length() > 0.01 else Vector2.UP
	var hs := Vector2(-hf.y, hf.x)
	var arrow := PackedVector2Array([hp + hf * 10.0, hp - hf * 7.0 + hs * 7.0, hp - hf * 3.0, hp - hf * 7.0 - hs * 7.0])
	c.draw_colored_polygon(arrow, Color("ffd24a"))
	c.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color(0.05, 0.04, 0.02, 0.9), 1.5, true)

## The owner's painted wolf head, or null in a pack without it.
func _head() -> Texture2D:
	if _head_tex == null and ResourceLoader.exists("res://games/wolf_pack/art/howl_head.webp"):
		_head_tex = load("res://games/wolf_pack/art/howl_head.webp")
	return _head_tex

## What a Bite would do right now, drawn on the animal it would go for: a ring (green = tired enough to
## hold, amber = still fresh), the words for it when in reach, and the hold filling round the ring.
func _draw_bite_hint(c: CanvasItem) -> void:
	if not USE_3D or world == null or not started or float(engine.hero.down_t) > 0.0:
		return
	var id: int = engine.bite_target(E.BITE_REACH * 2.8)
	if id == -1:
		return
	var e: Dictionary = engine.animal(id)
	if e.is_empty():
		return
	var sp: Vector2 = world.screen_xy(e.p, 0.9)
	if sp.x < -9999.0:
		return
	var near: bool = (e.p as Vector2).distance_to(engine.hero.p) <= E.BITE_REACH
	var tired: bool = float(e.stam) <= float(e.max_stam) * E.TIRED_AT
	var holding: bool = engine.hold_id == id
	var col := Color("7dffa0") if (tired or holding) else Color("ffc04a")
	var rr := 30.0
	c.draw_arc(sp, rr, 0.0, TAU, 36, Color(col, 0.9 if near else 0.4), 2.5, true)
	var prime: bool = bool(e.get("prime", false))
	if prime:
		c.draw_arc(sp, rr + 5.0, 0.0, TAU, 36, Color(1.0, 0.85, 0.35, 0.9 if near else 0.5), 2.0, true)   # the herd's leader
	var txt := ""
	if holding:
		c.draw_arc(sp, rr + 6.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(engine.hold_progress, 0.0, 1.0), 36, Color("ffffff"), 5.0, true)
		txt = tr("Keep holding Bite!")
	elif near:
		txt = tr("Hold Bite") if tired else (tr("Bite: ambush!") if (engine.sneaking and not bool(e.flee)) else tr("Too fresh: chase it until it tires"))
	if prime and not holding:
		txt = tr("Herd leader: twice the meat, but the herd will charge")
	if txt != "":
		var font := ThemeDB.fallback_font
		c.draw_string_outline(font, sp + Vector2(-160, rr + 26.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 320, 18, 6, Color(0.02, 0.04, 0.1, 0.85))
		c.draw_string(font, sp + Vector2(-160, rr + 26.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 320, 18, col)

## The warning before an attack (2026-12-22): a red arc fills over a rival wolf winding up for its lunge and
## over a herd animal pawing the ground before a charge. When it is full, the attack comes: be elsewhere.
func _draw_tells(c: CanvasItem) -> void:
	if not USE_3D or world == null or not started:
		return
	# 2026-12-23: the herd's leader carries a small gold mark from a way off (until now it only showed as a gold
	# ring inside biting reach, so the choice "the weak one or the leader" could not be made from a distance).
	var hp2: Vector2 = engine.hero.p
	for a0 in engine.herd:
		if not bool(a0.get("prime", false)) or not bool(a0.alive):
			continue
		var dl: float = (a0.p as Vector2).distance_to(hp2)
		if dl > 1500.0 or dl < 150.0:
			continue
		var lp: Vector2 = world.screen_xy(a0.p, 2.3)
		if lp.x < -9999.0:
			continue
		var la: float = clampf((1500.0 - dl) / 400.0, 0.0, 1.0) * 0.9
		var lk: float = 7.0
		var pts := PackedVector2Array([lp + Vector2(0, -lk), lp + Vector2(lk * 0.8, 0), lp + Vector2(0, lk), lp + Vector2(-lk * 0.8, 0), lp + Vector2(0, -lk)])
		c.draw_polyline(pts, Color(0.1, 0.07, 0.0, la * 0.8), 5.0, true)
		c.draw_polyline(pts, Color(1.0, 0.82, 0.3, la), 2.5, true)
	var n := 0
	for group in [engine.rivals, engine.herd]:
		for a in group:
			var tl: float = float(a.get("tele", 0.0))
			if tl <= 0.0 or not bool(a.alive):
				continue
			var sp: Vector2 = world.screen_xy(a.p, 1.5)
			if sp.x < -9999.0:
				continue
			c.draw_arc(sp, 16.0, -PI / 2.0, -PI / 2.0 + TAU * tl, 24, Color(1.0, 0.3, 0.22, 0.95), 4.0, true)
			var font := ThemeDB.fallback_font
			c.draw_string_outline(font, sp + Vector2(-20, 8), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 22, 6, Color(0.1, 0.0, 0.0, 0.9))
			c.draw_string(font, sp + Vector2(-20, 8), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 22, Color(1.0, 0.86, 0.8))
			n += 1
			if n >= 6:
				return

## A wolf's face from the front: two ears, broad cheeks, a narrow muzzle, slanted eyes.
func _wolf_head(c: CanvasItem, at: Vector2, k: float, col: Color, eye: Color) -> void:
	var pts := PackedVector2Array()
	for q in [Vector2(-0.66, -1.0), Vector2(-0.3, -0.52), Vector2(0.0, -0.6), Vector2(0.3, -0.52), Vector2(0.66, -1.0),
			Vector2(0.84, -0.18), Vector2(0.62, 0.26), Vector2(0.3, 0.52), Vector2(0.17, 0.98), Vector2(-0.17, 0.98),
			Vector2(-0.3, 0.52), Vector2(-0.62, 0.26), Vector2(-0.84, -0.18)]:
		pts.append(at + q * k)
	c.draw_colored_polygon(pts, col)
	for sx in [-1.0, 1.0]:
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(0.54 * sx, -0.24) * k, at + Vector2(0.15 * sx, 0.02) * k, at + Vector2(0.42 * sx, 0.04) * k]), eye)

## The command wheel is a paw print (owner 2026-12-13: "a paw print... with each toe being an option? if its more
## than 4 options, then something like what ive attached": a paw inside an arc, the options on spokes off the arc).
## Up to four open calls sit on the four toes; with more, all seven go round the arc (the locked ones dim).
## Each item: [WHEEL index, the point on the toe / arc, where its words are anchored, the direction outward].
func _wheel_items() -> Array:
	var ctr := _wheel_centre()
	var rad := _wheel_radius()
	var open: Array = []
	for i in WHEEL.size():
		if engine.has_command(WHEEL[i][0]):
			open.append(i)
	var out: Array = []
	if open.size() <= 4:
		var paw := rad * 1.25
		var toes := [Vector2(-0.297, -0.11), Vector2(-0.11, -0.297), Vector2(0.11, -0.297), Vector2(0.297, -0.11)]
		var first := (4 - open.size()) / 2
		for k in open.size():
			var off: Vector2 = toes[first + k]
			var dir := (off + Vector2(0, -0.12)).normalized()
			var tip: Vector2 = ctr + off * paw
			out.append([open[k], tip, tip + dir * (rad * 0.55), dir])
		return out
	var n := WHEEL.size()
	for i in n:
		var ang := deg_to_rad(lerpf(-158.0, 48.0, float(i) / float(n - 1)))
		var dir2 := Vector2.RIGHT.rotated(ang)
		out.append([i, ctr + dir2 * rad * 0.8, ctr + dir2 * (rad * 0.8 + 52.0), dir2])
	return out

## The words of an item hang off its anchor: to the right of it on the right side, to the left on the left.
func _wheel_label_rect(it: Array) -> Rect2:
	var dir: Vector2 = it[3]
	var at: Vector2 = it[2]
	var w := 170.0
	var x := at.x - w / 2.0
	if dir.x > 0.35:
		x = at.x - 6.0
	elif dir.x < -0.35:
		x = at.x - w + 6.0
	return Rect2(x, at.y - 22.0, w, 40.0)

## ---------- the clean screen: compass, bottom bars, the map ----------

func _toggle_map() -> void:
	if not started or engine.is_over():
		return
	map_open = not map_open
	wheel_open = false
	_map_dirty = true
	if map_open:
		map_center = Vector2(-1, -1)   # opens on the wolf
		map_page = 0
	SoundLib.play(self, "ui/select", -8.0)

## The map's input: drag moves it, the wheel / pinch / + - zoom, a tap sets your mark (or presses a map button).
## (Until 2026-12-16 any tap closed it: now ✕, M, Tab or the pad's B do.)
func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_map_zoom_by(1.2, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_map_zoom_by(1.0 / 1.2, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_map_press = mb.position
				_map_drag = false
			else:
				if not _map_drag and _map_press.x >= 0.0:
					_map_tap(mb.position)
				_map_press = Vector2(-1, -1)
		map_ui.accept_event()
	elif event is InputEventMouseMotion and _map_press.x >= 0.0:
		var mm := event as InputEventMouseMotion
		if _map_drag or mm.position.distance_to(_map_press) > 12.0:
			_map_drag = true
			_map_pan(-mm.relative / _map_scale())
		map_ui.accept_event()
	elif event is InputEventMagnifyGesture:
		_map_zoom_by((event as InputEventMagnifyGesture).factor, (event as InputEventMagnifyGesture).position)
		map_ui.accept_event()

## The map's frame on screen: [top-left of the land at the current zoom and centre, px per world px, the view rect].
func _map_frame() -> Array:
	var top := 64.0
	var bot := 96.0 if engine.free else 54.0
	var area := Rect2(0.0, top, size.x, size.y - top - bot)
	var asp: float = float(engine.W) / float(engine.H)
	var mh: float = area.size.y - 10.0
	var mw: float = mh * asp
	if mw > size.x - 60.0:
		mw = size.x - 60.0
		mh = mw / asp
	var sc: float = mw / float(engine.W) * map_zoom
	var c: Vector2 = map_center if map_center.x >= 0.0 else (engine.hero.p as Vector2)
	if map_zoom <= 1.001:
		c = Vector2(engine.W, engine.H) / 2.0
	# Keep the land on screen: the centre may not go so far that an edge comes in past the frame.
	var half: Vector2 = area.size / 2.0 / sc
	c.x = clampf(c.x, minf(half.x, engine.W / 2.0), maxf(engine.W - half.x, engine.W / 2.0))
	c.y = clampf(c.y, minf(half.y, engine.H / 2.0), maxf(engine.H - half.y, engine.H / 2.0))
	var org: Vector2 = area.get_center() - c * sc
	return [org, sc, area]

func _map_scale() -> float:
	return float(_map_frame()[1])

func _map_pan(d: Vector2) -> void:
	if map_zoom <= 1.001:
		return
	var f := _map_frame()
	map_center = ((f[2] as Rect2).get_center() - (f[0] as Vector2)) / float(f[1]) + d
	_map_dirty = true

func _map_zoom_by(k: float, at: Vector2) -> void:
	var f := _map_frame()
	var world_at: Vector2 = (at - (f[0] as Vector2)) / float(f[1])
	var was := map_zoom
	map_zoom = clampf(map_zoom * k, 1.0, MAP_ZOOM_MAX)
	if absf(map_zoom - was) < 0.001:
		return
	# The point under the finger stays under it.
	var area: Rect2 = f[2]
	var sc2: float = float(f[1]) / was * map_zoom
	map_center = world_at - (at - area.get_center()) / sc2
	_map_dirty = true

func _map_tap(at: Vector2) -> void:
	for id in _map_btns:
		if (_map_btns[id] as Rect2).has_point(at):
			match str(id):
				"close":
					_toggle_map()
				"in":
					_map_zoom_by(1.6, size / 2.0)
				"out":
					_map_zoom_by(1.0 / 1.6, size / 2.0)
				"me":
					map_center = Vector2(-1, -1)
					if map_zoom < 2.0:
						map_zoom = 2.5
					_map_dirty = true
				"page":
					map_page = 1 - map_page
					_map_dirty = true
					SoundLib.play(self, "ui/select", -8.0)
			return
	if map_page == 1:
		return
	var f := _map_frame()
	var area: Rect2 = f[2]
	if not area.has_point(at):
		return
	var w: Vector2 = (at - (f[0] as Vector2)) / float(f[1])
	if w.x < 0.0 or w.y < 0.0 or w.x > engine.W or w.y > engine.H:
		return
	if engine.marker.x >= 0.0 and ((f[0] as Vector2) + engine.marker * float(f[1])).distance_to(at) < 26.0:
		engine.marker = Vector2(-1, -1)
		_show_banner(tr("Your mark is cleared."), 1.6)
	else:
		engine.marker = w
		_show_banner(tr("Your mark is set. Follow it on the compass."), 2.0)
	SoundLib.play(self, "ui/select", -8.0)
	_map_dirty = true
	if str(setup.get("kind", "")) == "world":
		_save_game()

## "Pass to the <land>". A land whose English name brings its own "The" (The Snowpeaks, The Far Isles) is not
## given a second one (2026-12-29; it read "Pass to the The Snowpeaks").
func _pass_label(land: String) -> String:
	var s: String = tr(land)
	if s.left(4).to_lower() == "the " and tr("Pass to the %s") == "Pass to the %s":
		s = s.substr(4)
	return tr("Pass to the %s") % s

func _place_name(pl: Dictionary) -> String:
	if str(pl.kind) == "pass":
		# return tr("Pass to the %s") % tr(str(pl.name))
		return _pass_label(str(pl.name))
	return tr(str(pl.name))

## Which way the view looks: 0 = north, turning clockwise (east = a quarter turn).
func _heading() -> float:
	var f: Vector2 = world.forward2() if (USE_3D and world != null) else (engine.hero.face as Vector2)
	return atan2(f.x, -f.y)

## Where the next thing to do is: the running order's spot, or Sable when she has a task waiting.
func _quest_spot():
	var om = engine.order_marker()
	if om != null:
		return om
	if engine.free and engine.task_id == "" and world_n < Data.WORLD_TASKS.size():
		var al: Dictionary = engine.alpha()
		if not al.is_empty():
			return al.p
	return null

## One small sign per kind of place, drawn from a few shapes.
func _place_icon(c: CanvasItem, kind: String, at: Vector2, r: float, col: Color) -> void:
	match kind:
		"den":
			c.draw_arc(at + Vector2(0, r * 0.5), r, PI, TAU, 14, col, maxf(2.0, r * 0.28), true)
			c.draw_line(at + Vector2(-r * 1.15, r * 0.5), at + Vector2(r * 1.15, r * 0.5), col, maxf(2.0, r * 0.28))
		"howl":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.85, r * 0.8), at + Vector2(-r * 0.85, r * 0.8)]), col)
		"water":
			c.draw_circle(at + Vector2(0, r * 0.3), r * 0.62, col)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.55, r * 0.1), at + Vector2(-r * 0.55, r * 0.1)]), col)
		"fall":
			for i in 3:
				c.draw_line(at + Vector2((i - 1) * r * 0.6, -r), at + Vector2((i - 1) * r * 0.6, r * 0.5), col, maxf(2.0, r * 0.24))
			c.draw_line(at + Vector2(-r, r * 0.85), at + Vector2(r, r * 0.85), col, maxf(2.0, r * 0.24))
		"fish":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, 0), at + Vector2(-r * 0.2, -r * 0.55), at + Vector2(r * 0.5, 0), at + Vector2(-r * 0.2, r * 0.55)]), col)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(r * 0.4, 0), at + Vector2(r, -r * 0.5), at + Vector2(r, r * 0.5)]), col)
		"pass":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, r * 0.8), at + Vector2(-r * 0.55, -r * 0.8), at + Vector2(-r * 0.1, r * 0.8)]), col)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(r * 0.1, r * 0.8), at + Vector2(r * 0.55, -r * 0.8), at + Vector2(r, r * 0.8)]), col)
		"cave":
			c.draw_arc(at + Vector2(0, r * 0.7), r, PI, TAU, 12, col, maxf(2.0, r * 0.3), true)
			c.draw_circle(at + Vector2(0, r * 0.55), r * 0.42, Color(0, 0, 0, 0.7))
		"carcass":
			for i in 3:
				c.draw_line(at + Vector2(-r * 0.8, (i - 1) * r * 0.55), at + Vector2(r * 0.8, (i - 1) * r * 0.55), col, maxf(2.0, r * 0.24))
			c.draw_line(at + Vector2(0, -r), at + Vector2(0, r), col, maxf(2.0, r * 0.24))
		"berries":
			for o in [Vector2(-0.45, 0.25), Vector2(0.45, 0.25), Vector2(0, -0.45)]:
				c.draw_circle(at + o * r, r * 0.42, col)
		"danger":
			c.draw_line(at + Vector2(-r, -r) * 0.8, at + Vector2(r, r) * 0.8, col, maxf(2.5, r * 0.32))
			c.draw_line(at + Vector2(-r, r) * 0.8, at + Vector2(r, -r) * 0.8, col, maxf(2.5, r * 0.32))
		# The big land's places (2026-12-16).
		"landmark":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.35, r), at + Vector2(-r * 0.15, -r), at + Vector2(r * 0.25, -r * 0.7), at + Vector2(r * 0.4, r)]), col)
		"lookout":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, r * 0.7), at + Vector2(0, -r * 0.7), at + Vector2(r, r * 0.7)]), col)
			c.draw_rect(Rect2(at + Vector2(-r * 0.2, -r), Vector2(r * 0.4, r * 0.3)), col)
		"peak":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 1.2, r * 0.8), at + Vector2(0, -r * 1.1), at + Vector2(r * 1.2, r * 0.8)]), col)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.4, -r * 0.3), at + Vector2(0, -r * 1.1), at + Vector2(r * 0.4, -r * 0.3)]), Color(0.75, 0.85, 1.0, col.a))
		"trailhead":
			c.draw_line(at + Vector2(0, r), at + Vector2(0, -r), col, maxf(2.0, r * 0.25))
			c.draw_rect(Rect2(at + Vector2(0, -r), Vector2(r * 0.9, r * 0.6)), col)
		"oldden":
			c.draw_arc(at + Vector2(0, r * 0.5), r, PI, TAU, 10, col, maxf(2.0, r * 0.22), false)
		"spring":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.6, r * 0.2), at + Vector2(0, r * 0.8), at + Vector2(-r * 0.6, r * 0.2)]), col)
		"plant":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.55, 0), at + Vector2(0, r * 0.3), at + Vector2(-r * 0.55, 0)]), col)
			c.draw_line(at + Vector2(0, r * 0.3), at + Vector2(0, r), col, maxf(1.5, r * 0.2))
		"border":
			c.draw_line(at + Vector2(-r * 0.45, -r), at + Vector2(-r * 0.45, r), col, maxf(2.0, r * 0.25))
			c.draw_line(at + Vector2(r * 0.45, -r), at + Vector2(r * 0.45, r), col, maxf(2.0, r * 0.25))
		"hunt":
			c.draw_rect(Rect2(at + Vector2(-r * 0.4, -r * 0.1), Vector2(r * 0.8, r * 0.75)), col)
			for o in [Vector2(-0.6, -0.55), Vector2(-0.2, -0.85), Vector2(0.2, -0.85), Vector2(0.6, -0.55)]:
				c.draw_rect(Rect2(at + o * r - Vector2(r * 0.14, r * 0.14), Vector2(r * 0.28, r * 0.28)), col)
		"migration":
			for k in 2:
				var ox: float = (k - 0.5) * r * 0.9
				c.draw_colored_polygon(PackedVector2Array([at + Vector2(ox - r * 0.45, -r * 0.6), at + Vector2(ox + r * 0.45, 0), at + Vector2(ox - r * 0.45, r * 0.6)]), col)
		# The Saltwind Shore (2026-12-28): a tower with its light, a hull with a mast, a little house.
		"lighthouse":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.45, r), at + Vector2(-r * 0.25, -r * 0.45), at + Vector2(r * 0.25, -r * 0.45), at + Vector2(r * 0.45, r)]), col)
			c.draw_rect(Rect2(at + Vector2(-r * 0.35, -r), Vector2(r * 0.7, r * 0.4)), col)
			c.draw_line(at + Vector2(r * 0.5, -r * 0.8), at + Vector2(r * 1.2, -r * 1.05), col, maxf(1.5, r * 0.18))
			c.draw_line(at + Vector2(-r * 0.5, -r * 0.8), at + Vector2(-r * 1.2, -r * 1.05), col, maxf(1.5, r * 0.18))
		"wreck":
			c.draw_arc(at + Vector2(0, -r * 0.1), r, 0.15, PI - 0.15, 10, col, maxf(2.0, r * 0.3), false)
			c.draw_line(at + Vector2(-r * 0.1, r * 0.8), at + Vector2(r * 0.3, -r), col, maxf(2.0, r * 0.22))
			c.draw_line(at + Vector2(r * 0.25, -r * 0.7), at + Vector2(r * 0.85, -r * 0.3), col, maxf(1.5, r * 0.18))
		# The Far Isles (2026-12-29): a tower stump with its fire, a gable with a cross, a spine with its ribs.
		"beacon":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.7, r), at + Vector2(-r * 0.5, -r * 0.1), at + Vector2(r * 0.5, -r * 0.1), at + Vector2(r * 0.7, r)]), col)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.4, -r * 0.25), at + Vector2(0, -r * 1.2), at + Vector2(r * 0.4, -r * 0.25)]), col)
		"hermitage":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.8, r), at + Vector2(-r * 0.8, r * 0.1), at + Vector2(0, -r * 0.55), at + Vector2(r * 0.8, r * 0.1), at + Vector2(r * 0.8, r)]), col)
			c.draw_line(at + Vector2(0, -r * 0.55), at + Vector2(0, -r * 1.3), col, maxf(1.5, r * 0.2))
			c.draw_line(at + Vector2(-r * 0.3, -r), at + Vector2(r * 0.3, -r), col, maxf(1.5, r * 0.2))
		"whale":
			c.draw_line(at + Vector2(-r, -r * 0.3), at + Vector2(r, -r * 0.3), col, maxf(2.0, r * 0.28))
			for k in 4:
				var wx: float = -r * 0.7 + r * 0.42 * float(k)
				c.draw_line(at + Vector2(wx, -r * 0.3), at + Vector2(wx - r * 0.12, r * (0.9 - 0.15 * absf(float(k) - 1.5))), col, maxf(1.5, r * 0.16))
			c.draw_rect(Rect2(at + Vector2(r * 0.7, -r * 0.6), Vector2(r * 0.5, r * 0.6)), col)
		"hut":
			c.draw_rect(Rect2(at + Vector2(-r * 0.7, -r * 0.1), Vector2(r * 1.4, r * 0.9)), col)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, -r * 0.1), at + Vector2(0, -r), at + Vector2(r, -r * 0.1)]), col)
		"hcamp", "camp":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, r * 0.8), at + Vector2(0, -r), at + Vector2(r, r * 0.8)]), col)
			c.draw_line(at + Vector2(0, -r * 0.1), at + Vector2(0, r * 0.8), Color(0, 0, 0, 0.6 * col.a), maxf(1.5, r * 0.2))
		"encounter":
			var pts := PackedVector2Array()
			for k in 10:
				pts.append(at + Vector2.from_angle(-PI / 2.0 + k * PI / 5.0) * (r if k % 2 == 0 else r * 0.45))
			c.draw_colored_polygon(pts, col)
		"secret":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r * 1.1), at + Vector2(r * 0.3, -r * 0.3), at + Vector2(r * 1.1, 0), at + Vector2(r * 0.3, r * 0.3), at + Vector2(0, r * 1.1), at + Vector2(-r * 0.3, r * 0.3), at + Vector2(-r * 1.1, 0), at + Vector2(-r * 0.3, -r * 0.3)]), col)
		_:
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), col)

## The compass: a strip top centre that turns with the view. N E S W, the places within reach (dark until the wolf
## has been there, then in their own colour, bigger as they come near), and a gold mark for the next thing to do;
## that mark sticks to the strip's end when the way is behind you. Under it: the animal you are on, and its health.
func _draw_compass(c: CanvasItem) -> void:
	var font := ThemeDB.fallback_font
	var w: float = minf(560.0, size.x * 0.46)
	var cx: float = size.x / 2.0
	var y := 30.0
	var half: float = w / 2.0 - 16.0
	var span := PI * 0.5
	var head := _heading()
	var line := Color(0.92, 0.88, 0.76, 0.6)
	var hh := 14.0   # half the bar's height
	# The owner's painted frame (2026-12-22: "The ends of the compass are ugly"): a howling wolf at the left end,
	# pines at the right, and a glow behind each that shows the strength you have: blue = the howl, gold = the scent.
	# The picture is cut in three (end, middle, end); only the middle stretches.
	_compass_art()
	if _compass_frame != null:
		var s: float = clampf(size.x / 1280.0 * 0.72, 0.42, 0.72)
		hh = 25.5 * s
		# The ends reach past the strip: on a narrow screen the whole frame sits between the round button and the edge.
		var lim_l := 113.0
		var lim_r: float = size.x - 8.0
		if cx - w / 2.0 - 168.0 * s < lim_l or cx + w / 2.0 + 175.0 * s > lim_r:
			w = minf(w, lim_r - lim_l - 343.0 * s)
			cx = (lim_l + 168.0 * s + lim_r - 175.0 * s) / 2.0
			half = w / 2.0 - 16.0
		_compass_right = cx + w / 2.0 + 175.0 * s
		y = maxf(30.0, 70.0 * s + 4.0)
		var x0: float = cx - w / 2.0 - 168.0 * s   # the picture's left edge
		var xa: float = x0 + 235.0 * s            # the left end stops here
		var xb: float = cx + w / 2.0 - 62.0 * s   # the right end starts here
		var x1: float = xb + 237.0 * s
		var ty: float = y - 76.5 * s
		var th: float = 130.0 * s
		_compass_glow_step()
		if _compass_glow != null:
			var xm: float = (xa + xb) / 2.0
			var gl := Color(1, 1, 1, _glow_howl)
			var gr := Color(1, 1, 1, _glow_scent)
			if _glow_howl > 0.01:
				c.draw_texture_rect_region(_compass_glow, Rect2(x0, ty, xa - x0, th), Rect2(0, 0, 235, 130), gl)
				c.draw_texture_rect_region(_compass_glow, Rect2(xa, ty, xm - xa, th), Rect2(235, 0, 207, 130), gl)
			if _glow_scent > 0.01:
				c.draw_texture_rect_region(_compass_glow, Rect2(xm, ty, xb - xm, th), Rect2(442, 0, 208, 130), gr)
				c.draw_texture_rect_region(_compass_glow, Rect2(xb, ty, x1 - xb, th), Rect2(650, 0, 237, 130), gr)
		c.draw_texture_rect_region(_compass_frame, Rect2(x0, ty, xa - x0, th), Rect2(0, 0, 235, 130))
		c.draw_texture_rect_region(_compass_frame, Rect2(xa, ty, xb - xa, th), Rect2(235, 0, 415, 130))
		c.draw_texture_rect_region(_compass_frame, Rect2(xb, ty, x1 - xb, th), Rect2(650, 0, 237, 130))
	else:
		c.draw_rect(Rect2(cx - w / 2.0, y - 14.0, w, 28.0), Color(0.02, 0.03, 0.05, 0.34))
		c.draw_line(Vector2(cx - w / 2.0, y - 14.0), Vector2(cx + w / 2.0, y - 14.0), line, 1.5)
		c.draw_line(Vector2(cx - w / 2.0, y + 14.0), Vector2(cx + w / 2.0, y + 14.0), line, 1.5)
		for sx in [-1.0, 1.0]:
			var ex: float = cx + sx * (w / 2.0 + 7.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(ex, y - 9.0), Vector2(ex + 7.0, y), Vector2(ex, y + 9.0), Vector2(ex - 7.0, y)]), line)
	var letters := ["N", "E", "S", "W"]
	for i in 8:
		var rel: float = wrapf(i * PI / 4.0 - head, -PI, PI)
		if absf(rel) >= span:
			continue
		var x: float = cx + rel / span * half
		var a: float = clampf((1.0 - absf(rel) / span) * 5.0, 0.0, 1.0)
		if i % 2 == 0:
			var big: bool = i == 0
			c.draw_string_outline(font, Vector2(x - 20.0, y + 7.0), letters[i / 2], HORIZONTAL_ALIGNMENT_CENTER, 40, 20 if big else 17, 5, Color(0.02, 0.04, 0.1, 0.8 * a))
			c.draw_string(font, Vector2(x - 20.0, y + 7.0), letters[i / 2], HORIZONTAL_ALIGNMENT_CENTER, 40, 20 if big else 17, Color(1, 0.97, 0.88, a))
		else:
			c.draw_line(Vector2(x, y - 5.0), Vector2(x, y + 5.0), Color(1, 0.97, 0.88, 0.55 * a), 1.5)
	var hp: Vector2 = engine.hero.p
	# Only places on the map (owner 2026-12-16: "Undiscovered locations shouldn't be displayed as map markers"; until
	# then unfound places showed dark here). Majors from COMPASS_RANGE, the rest from half of it; the nearest few.
	var near_pl: Array = []
	for pl in engine.places:
		if not bool(pl.seen):
			continue
		var dist0: float = (pl.p as Vector2).distance_to(hp)
		var rng0: float = COMPASS_RANGE if str(pl.get("tier", "minor")) == "major" else COMPASS_RANGE * 0.5
		if dist0 <= rng0 and dist0 >= 60.0:
			near_pl.append([dist0, pl, rng0])
	near_pl.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(near_pl.size(), COMPASS_MAX):
		var pl: Dictionary = near_pl[k][1]
		var d: Vector2 = (pl.p as Vector2) - hp
		var dist: float = near_pl[k][0]
		var rel2: float = wrapf(atan2(d.x, -d.y) - head, -PI, PI)
		if absf(rel2) >= span:
			continue
		var near: float = clampf(1.0 - dist / float(near_pl[k][2]), 0.0, 1.0)
		var a2: float = clampf((1.0 - absf(rel2) / span) * 5.0, 0.0, 1.0)
		var px: float = cx + rel2 / span * half
		var rr: float = lerpf(5.0, 10.5, near * near)
		var col: Color = PLACE_COL.get(str(pl.kind), Color.WHITE)
		if not bool(pl.found):
			col = col.lerp(Color(0.6, 0.62, 0.66), 0.45)   # on the map, not yet visited
		_place_icon(c, str(pl.kind), Vector2(px, y), rr, Color(col, a2))
	# Your own mark: a pale blue pin, always on the compass (at the strip's end when behind you).
	if engine.marker.x >= 0.0:
		var dm: Vector2 = engine.marker - hp
		if dm.length() > 60.0:
			var rm: float = clampf(wrapf(atan2(dm.x, -dm.y) - head, -PI, PI), -span, span)
			var mx: float = cx + rm / span * half
			var blue := Color("9fd4ff")
			c.draw_colored_polygon(PackedVector2Array([Vector2(mx - 7.0, y - 6.0 - hh), Vector2(mx + 7.0, y - 6.0 - hh), Vector2(mx, y + 6.0 - hh)]), blue)
			c.draw_line(Vector2(mx, y + 6.0 - hh), Vector2(mx, y + 10.0), blue, 2.0)
	var q = _quest_spot()
	if q != null:
		var dq: Vector2 = (q as Vector2) - hp
		if dq.length() > 60.0:
			var rq: float = clampf(wrapf(atan2(dq.x, -dq.y) - head, -PI, PI), -span, span)
			var qx: float = cx + rq / span * half
			var gold := Color("ffd24a")
			c.draw_colored_polygon(PackedVector2Array([Vector2(qx - 8.0, y - 7.0 - hh), Vector2(qx + 8.0, y - 7.0 - hh), Vector2(qx, y + 5.0 - hh)]), gold)
			c.draw_polyline(PackedVector2Array([Vector2(qx - 8.0, y - 7.0 - hh), Vector2(qx + 8.0, y - 7.0 - hh), Vector2(qx, y + 5.0 - hh), Vector2(qx - 8.0, y - 7.0 - hh)]), Color(0.1, 0.07, 0.02, 0.9), 1.2, true)
	# The animal you hold or chase, or the rival at your throat: its name and health under the compass.
	var nm := ""
	var f := 0.0
	var tg: Dictionary = {}
	if engine.hold_id != -1:
		tg = engine.animal(engine.hold_id)
	elif _chase_id != -1:
		tg = engine.animal(_chase_id)
	if not tg.is_empty() and bool(tg.alive):
		var spd: Dictionary = Data.SPECIES[tg.sp]
		nm = tr(str(spd.get("name", str(tg.sp).capitalize())))
		var full: float = float(spd.get("hp_weak" if bool(tg.get("weak", false)) else "hp", 1.0))
		f = clampf(float(tg.get("hp", full)) / maxf(1.0, full), 0.0, 1.0)
	else:
		var best := 520.0
		for rv in engine.rivals:
			if rv.alive and (rv.p as Vector2).distance_to(hp) < best:
				best = (rv.p as Vector2).distance_to(hp)
				nm = tr("Rival wolf")
				f = clampf(float(rv.hp) / maxf(1.0, float(rv.max_hp)), 0.0, 1.0)
				if rv.has("lone") and engine.life != null:
					# A lone wolf: its name, and the bar is how far it trusts you.
					nm = "%s  ·  %s" % [str(rv.lone), tr("lone wolf")]
					f = clampf(float(engine.life.lone_of(rv).get("trust", 0.0)) / 100.0, 0.0, 1.0)
	if nm != "":
		var bw := 220.0
		c.draw_rect(Rect2(cx - bw / 2.0 - 1.0, y + 8.0 + hh, bw + 2.0, 8.0), Color(0, 0, 0, 0.5))
		c.draw_rect(Rect2(cx - bw * f / 2.0, y + 9.0 + hh, bw * f, 6.0), Color("ffd24a") if nm.ends_with(tr("lone wolf")) else Color("d8483a"))   # gold = a lone wolf's trust, red = health
		c.draw_string_outline(font, Vector2(cx - 150.0, y + 36.0 + hh), nm, HORIZONTAL_ALIGNMENT_CENTER, 300, 16, 6, Color(0.02, 0.04, 0.1, 0.85))
		c.draw_string(font, Vector2(cx - 150.0, y + 36.0 + hh), nm, HORIZONTAL_ALIGNMENT_CENTER, 300, 16, Color(0.96, 0.93, 0.86))

## One thin bar that empties toward its middle. `show` = should it be seen now; it fades in and out.
var _compass_frame: Texture2D = null
var _compass_glow: Texture2D = null
var _compass_tried := false
var _compass_right := 0.0   # where the frame ends: the wind arrow stands beside it
var _glow_howl := 1.0
var _glow_scent := 1.0

func _compass_art() -> void:
	if _compass_tried:
		return
	_compass_tried = true
	var pf := "res://games/wolf_pack/art/compass_frame.webp"
	var pg := "res://games/wolf_pack/art/compass_glow.webp"
	if ResourceLoader.exists(pf):
		_compass_frame = load(pf)
	if ResourceLoader.exists(pg):
		_compass_glow = load(pg)

## The glows behind the compass ends = the strength you have. Howl (blue): gone as you howl, back over the seconds
## until a howl trains the pack again. Scent (gold): runs down with the lit trail, back when the trail is out.
func _compass_glow_step() -> void:
	var dt: float = get_process_delta_time()
	var th := 1.0
	if float(engine._howl_xp_cd) > 0.0:
		th = clampf(1.0 - float(engine._howl_xp_cd) / 20.0, 0.0, 1.0)
	var ts := 1.0
	var lit: float = maxf(float(engine.scent_t), float(engine.sense_t))
	if lit > 0.0:
		ts = clampf(lit / maxf(1.0, float(engine._sense_time()) + float(engine.SCENT_SHOW)), 0.0, 1.0)
	elif not engine.has_ability("sense"):
		ts = 0.0
	_glow_howl = move_toward(_glow_howl, th, dt * 2.5)
	_glow_scent = move_toward(_glow_scent, ts, dt * 1.2)

func _hud_bar(c: CanvasItem, id: String, mid: Vector2, w: float, f: float, col: Color, label: String, show: bool) -> void:
	var a: float = lerpf(float(_bar_a.get(id, 0.0)), 1.0 if show else 0.0, 0.12)
	_bar_a[id] = a
	if a < 0.02:
		return
	f = clampf(f, 0.0, 1.0)
	if f < 0.25:
		col = col.lerp(Color.WHITE, 0.45 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)))
	c.draw_rect(Rect2(mid.x - w / 2.0 - 2.0, mid.y - 2.0, w + 4.0, 12.0), Color(0.02, 0.03, 0.05, 0.55 * a))
	c.draw_rect(Rect2(mid.x - w * f / 2.0, mid.y, w * f, 8.0), Color(col, a))
	c.draw_rect(Rect2(mid.x - w * f / 2.0, mid.y, w * f, 3.0), Color(1, 1, 1, 0.16 * a))
	for sx in [-1.0, 1.0]:
		c.draw_line(Vector2(mid.x + sx * (w / 2.0 + 3.0), mid.y - 4.0), Vector2(mid.x + sx * (w / 2.0 + 3.0), mid.y + 12.0), Color(0.92, 0.88, 0.76, 0.7 * a), 1.5)
	var font := ThemeDB.fallback_font
	c.draw_string_outline(font, Vector2(mid.x - w / 2.0, mid.y - 7.0), label, HORIZONTAL_ALIGNMENT_CENTER, w, 12, 5, Color(0.02, 0.04, 0.1, 0.75 * a))
	c.draw_string(font, Vector2(mid.x - w / 2.0, mid.y - 7.0), label, HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(0.93, 0.9, 0.82, 0.85 * a))

## Health in the middle, energy to its right, hunger and thirst to its left. Each is seen only while it matters:
## hurt, tired, hungry, thirsty, just changed, or while Sense is on.
func _draw_bottom_bars(c: CanvasItem) -> void:
	var h: Dictionary = engine.hero
	var hf: float = float(h.hp) / maxf(1.0, float(h.max_hp))
	var sf: float = float(h.stam) / maxf(1.0, float(h.max_stam))
	var all: bool = _focus() > 0.5   # Sense shows them all; otherwise a full bar is not drawn
	var y: float = size.y - 26.0
	var cx: float = size.x / 2.0
	_hud_bar(c, "hp", Vector2(cx, y), 260.0, hf, Color("d8483a"), tr("Health"), all or hf < 0.995 or hp_t > 0.0)
	_hud_bar(c, "en", Vector2(cx + 250.0, y), 170.0, sf, Color("6fcf5f") if not engine.spent else Color("d6c46a"), tr("Energy"), all or sf < 0.985 or engine.spent)
	_hud_bar(c, "hu", Vector2(cx - 250.0, y), 170.0, engine.hunger / 100.0, Color("f0a04a"), tr("Hunger"), all or engine.hunger < 50.0 or hunger_t > 0.0)
	if engine.free:
		_hud_bar(c, "th", Vector2(cx - 250.0, y - 30.0), 170.0, engine.thirst / 100.0, Color("5ab4f0"), tr("Thirst"), all or engine.thirst < 50.0 or engine.drinking)

## The map (M, Tab, or a tap on the compass): the whole land from the first day, and on it only the places the wolf
## has reached. The land waits while it is open; a tap or M closes it.
func _draw_map() -> void:
	var c := map_ui
	var font := ThemeDB.fallback_font
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.94))
	if engine.terrain == null:
		return
	if map_page == 1 and engine.life != null:
		_draw_pack_page(c, font)
		return
	# if map_tex == null or _map_tex_key != str(engine.seed_used) + str(engine.W):
	var mkey := str(engine.seed_used) + str(engine.W)
	var mine: bool = prep != null and prep.t == engine.terrain and (prep.map_img != null or not prep.over)
	if mine and _map_tex_key != mkey:
		# 2026-12-31: painted by the land's thread (it took seconds here, the first time the map was opened).
		if prep.map_img != null:
			map_tex = ImageTexture.create_from_image(prep.map_img)
			_map_tex_key = mkey
		else:
			_map_dirty = true       # a moment: the marks are there already, the land under them comes
	elif _map_tex_key != mkey:
		# Its own picture of the whole land (the old corner map's colours are sampled every 32 px, which covers
		# only a corner of a land this size). 480 px across since the land doubled and the map zooms (360 before).
		var iw := 480
		var ih: int = maxi(8, int(round(iw * float(engine.H) / float(engine.W))))
		var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
		var stp: float = float(engine.W) / float(iw)
		for yy in ih:
			for xx in iw:
				img.set_pixel(xx, yy, engine.terrain.map_color((Vector2(xx, yy) + Vector2(0.5, 0.5)) * stp))
		map_tex = ImageTexture.create_from_image(img)
		_map_tex_key = str(engine.seed_used) + str(engine.W)
	var bot := 96.0 if engine.free else 54.0
	var f := _map_frame()
	var org: Vector2 = f[0]
	var sc: float = f[1]
	var area: Rect2 = f[2]
	var land_r := Rect2(org, Vector2(engine.W, engine.H) * sc)
	if _map_tex_key == mkey:
		c.draw_texture_rect(map_tex, land_r, false, Color(0.8, 0.86, 0.9))
	c.draw_rect(land_r, Color(0.75, 0.82, 0.9, 0.1))   # a thin haze, as if seen from high up
	for rg in engine.regions:
		if not bool(rg.open):
			var rr: Rect2 = rg.rect
			c.draw_rect(Rect2(org + rr.position * sc, rr.size * sc), Color(0.04, 0.05, 0.08, 0.5))
	c.draw_rect(land_r, Color(0.92, 0.88, 0.76, 0.55), false, 2.0)
	# The great mountain's trail, once its foot or summit is known.
	var tr_known := false
	for pl in engine.places:
		if (str(pl.kind) == "trailhead" or str(pl.kind) == "peak") and bool(pl.seen):
			tr_known = true
	if tr_known and engine.terrain.peak_trail.size() > 1:
		var line := PackedVector2Array()
		for k in range(0, engine.terrain.peak_trail.size(), 3):
			line.append(org + (engine.terrain.peak_trail[k] as Vector2) * sc)
		c.draw_polyline(line, Color(0.95, 0.9, 0.78, 0.55), 1.5)
	# Migration routes (2026-12-16): a dashed line once the route is on the map; where the herd is now once you have
	# walked it (a gold dot).
	for pl in engine.places:
		if str(pl.kind) != "migration" or not bool(pl.seen) or not pl.has("route"):
			continue
		var rp: Array = pl.route
		for k in range(1, rp.size()):
			c.draw_dashed_line(org + (rp[k - 1] as Vector2) * sc, org + (rp[k] as Vector2) * sc, Color(0.97, 0.83, 0.54, 0.6), 1.5, 6.0)
		var rt: Dictionary = engine.route_of(str(pl.id))
		if bool(pl.found) and not rt.is_empty():
			var hp: Vector2 = org + (rt.home as Vector2) * sc
			if area.has_point(hp):
				c.draw_rect(Rect2(hp - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.97, 0.83, 0.54, 0.95))
	# Kept things (collectibles): a small dot where each was found.
	for fd in engine.finds:
		if bool(fd.got):
			var fp: Vector2 = org + (fd.p as Vector2) * sc
			if area.has_point(fp):
				c.draw_rect(Rect2(fp - Vector2(2, 2), Vector2(4, 4)), Color(0.95, 0.92, 0.8, 0.8))
	var n_found := 0
	var n_seen := 0
	var labels: Array = []
	for pl in engine.places:
		if bool(pl.found):
			n_found += 1
		if not bool(pl.seen):
			continue
		n_seen += 1
		var at: Vector2 = org + (pl.p as Vector2) * sc
		if not area.grow(-4.0).has_point(at):
			continue
		var tier := str(pl.get("tier", "minor"))
		var big: bool = tier == "major"
		var rr2: float = (10.0 if big else 7.0) * clampf(0.85 + map_zoom * 0.08, 0.85, 1.3)
		var col: Color = Color.WHITE if bool(pl.found) else Color(0.78, 0.8, 0.84, 0.85)
		_place_icon(c, str(pl.kind), at, rr2 + 2.0, Color(0.02, 0.03, 0.05, 0.8))
		_place_icon(c, str(pl.kind), at, rr2, col)
		if big or map_zoom >= 2.4:
			labels.append([at, _place_name(pl), big, col])
	for lb in labels:
		var fs: int = 13 if lb[2] else 11
		c.draw_string_outline(font, (lb[0] as Vector2) + Vector2(-90.0, 24.0), lb[1], HORIZONTAL_ALIGNMENT_CENTER, 180, fs, 5, Color(0.02, 0.04, 0.1, 0.85))
		c.draw_string(font, (lb[0] as Vector2) + Vector2(-90.0, 24.0), lb[1], HORIZONTAL_ALIGNMENT_CENTER, 180, fs, Color(0.95, 0.93, 0.86) if bool(lb[3] == Color.WHITE) else Color(0.8, 0.82, 0.86))
	var q = _quest_spot()
	if q != null:
		var qa: Vector2 = org + (q as Vector2) * sc
		var gold := Color("ffd24a")
		c.draw_colored_polygon(PackedVector2Array([qa + Vector2(-8, -22), qa + Vector2(8, -22), qa + Vector2(0, -8)]), gold)
	if engine.marker.x >= 0.0:
		var ma: Vector2 = org + engine.marker * sc
		var blue := Color("9fd4ff")
		c.draw_line(ma, ma + Vector2(0, -26), Color(0.02, 0.04, 0.1, 0.9), 4.0)
		c.draw_line(ma, ma + Vector2(0, -26), blue, 2.0)
		c.draw_colored_polygon(PackedVector2Array([ma + Vector2(0, -26), ma + Vector2(16, -20), ma + Vector2(0, -14)]), blue)
		c.draw_string_outline(font, ma + Vector2(-60, 18), tr("Your mark"), HORIZONTAL_ALIGNMENT_CENTER, 120, 12, 5, Color(0.02, 0.04, 0.1, 0.85))
		c.draw_string(font, ma + Vector2(-60, 18), tr("Your mark"), HORIZONTAL_ALIGNMENT_CENTER, 120, 12, blue)
	var hp: Vector2 = org + (engine.hero.p as Vector2) * sc
	var hd := _heading()
	var hf := Vector2(sin(hd), -cos(hd))
	var hs := Vector2(-hf.y, hf.x)
	var arrow := PackedVector2Array([hp + hf * 13.0, hp - hf * 9.0 + hs * 9.0, hp - hf * 4.0, hp - hf * 9.0 - hs * 9.0])
	c.draw_colored_polygon(arrow, Color("ffd24a"))
	c.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color(0.05, 0.04, 0.02, 0.9), 1.5, true)
	if joy_mode:
		var mc: Vector2 = area.get_center()
		c.draw_line(mc + Vector2(-10, 0), mc + Vector2(10, 0), Color(1, 1, 1, 0.7), 1.5)
		c.draw_line(mc + Vector2(0, -10), mc + Vector2(0, 10), Color(1, 1, 1, 0.7), 1.5)
	# Top and bottom bands cover what a zoomed map draws past its frame.
	c.draw_rect(Rect2(0, 0, size.x, area.position.y), Color(0.02, 0.03, 0.05, 1.0))
	c.draw_rect(Rect2(0, area.end.y, size.x, size.y - area.end.y), Color(0.02, 0.03, 0.05, 1.0))
	c.draw_string(font, Vector2(area.end.x - 34.0, area.position.y + 24.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.97, 0.88, 0.9))
	var title: String = tr(engine.mission.title)
	if engine.free:
		title += "  ·  " + tr("Day %d") % engine.day_n + ("  ☾" if engine.is_night() else "")
		# Skills, one row under the land: name, level, and how far the next level is.
		var cw: float = minf(170.0, (size.x - 60.0) / 5.0)
		var x0: float = (size.x - cw * 5.0) / 2.0
		var sy: float = size.y - bot + 30.0
		for si in engine.SKILLS.size():
			var sid: String = engine.SKILLS[si]
			var sx: float = x0 + cw * si
			c.draw_string(font, Vector2(sx, sy), "%s  %d" % [tr(str(SKILL_NAMES[sid])), engine.skill_level(sid)], HORIZONTAL_ALIGNMENT_CENTER, cw, 15, Color(0.95, 0.93, 0.86))
			c.draw_rect(Rect2(sx + cw * 0.2, sy + 7.0, cw * 0.6, 3.0), Color(1, 1, 1, 0.16))
			c.draw_rect(Rect2(sx + cw * 0.2, sy + 7.0, cw * 0.6 * engine.skill_part(sid), 3.0), Color("ffd24a"))
	# c.draw_string(font, Vector2(0, 42.0), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color(0.96, 0.93, 0.86))
	_draw_map_title(c, font, title, Color(0.96, 0.93, 0.86))
	c.draw_line(Vector2(0, size.y - bot + 8.0), Vector2(size.x, size.y - bot + 8.0), Color(0.92, 0.88, 0.76, 0.35), 1.0)
	_draw_map_btns(c, font)
	var foot: String = tr("Places found: %d / %d") % [n_found, engine.places.size()]
	if n_seen > n_found:
		foot += "  " + tr("(%d more on the map)") % (n_seen - n_found)
	if engine.finds.size() > 0:
		foot += "     " + tr("Things found: %d / %d") % [engine.finds_got(), engine.finds.size()]
	c.draw_string(font, Vector2(30.0, size.y - 18.0), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.87, 0.78))
	var help: String = tr("Drag to move, +/− to zoom. Tap: set your mark (tap it again to clear it).") if not joy_mode else tr("Left stick moves, RB / LB zoom, A sets your mark, B closes.")
	c.draw_string(font, Vector2(0, size.y - 40.0 if engine.free else size.y - 36.0), help, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(0.9, 0.87, 0.78, 0.8))

## The map screens' title. On a wide screen it is centred; on an upright phone only the part after the dot (the
## day) is shown, between the page word on the left and the controls on the right (2026-12-22: it ran under them).
func _draw_map_title(c: CanvasItem, font: Font, title: String, col: Color) -> void:
	if size.x >= 620.0:
		c.draw_string(font, Vector2(0, 42.0), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, col)
		return
	var short: String = title.get_slice("  ·  ", 1) if title.contains("  ·  ") else title
	var x0: float = 100.0
	var x1: float = size.x - 158.0
	c.draw_string(font, Vector2(x0, 40.0), short, HORIZONTAL_ALIGNMENT_CENTER, maxf(40.0, x1 - x0), 19, col)

## Map controls, top right, bare (STANDARDS §19f: no boxes): close, zoom, back to the wolf; top left the page word
## (The pack / The land). Until 2026-12-22 these were four framed buttons.
func _draw_map_btns(c: CanvasItem, font: Font) -> void:
	_map_btns.clear()
	var bx: float = size.x - 24.0
	var list: Array = [["close", "✕"]] if map_page == 1 else [["close", "✕"], ["in", "+"], ["out", "−"], ["me", "◎"]]
	for bd in list:
		var r := Rect2(bx - 52.0, 8.0, 48.0, 46.0)
		_map_btns[bd[0]] = r
		c.draw_string_outline(font, r.position + Vector2(0, 33), str(bd[1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, 6, Color(0.02, 0.03, 0.05, 0.9))
		c.draw_string(font, r.position + Vector2(0, 33), str(bd[1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color(0.96, 0.93, 0.86))
		bx -= 56.0
	if engine.life != null:
		var word: String = tr("The land") if map_page == 1 else tr("The pack")
		var ww: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var pr := Rect2(18.0, 8.0, ww + 44.0, 46.0)
		_map_btns["page"] = pr
		var gold := Color("ffd24a")
		c.draw_string(font, pr.position + Vector2(8, 31), "‹ " + word if map_page == 1 else word + " ›", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, gold)
		c.draw_line(pr.position + Vector2(8, 38), pr.position + Vector2(ww + 26.0, 38), Color(gold, 0.6), 1.5)

func _thin_bar(c: CanvasItem, at: Vector2, w: float, k: float, col: Color) -> void:
	c.draw_rect(Rect2(at, Vector2(w, 4.0)), Color(1, 1, 1, 0.14))
	c.draw_rect(Rect2(at, Vector2(w * clampf(k, 0.0, 1.0), 4.0)), col)

## The pack page of the map (life layer, 2026-12-22): who runs with you, the den and its pups, each land and how
## firmly it is held, the pack's year. Text and thin bars only.
func _draw_pack_page(c: CanvasItem, font: Font) -> void:
	var L = engine.life
	var cream := Color(0.96, 0.93, 0.86)
	var dim := Color(0.9, 0.87, 0.78, 0.75)
	var gold := Color("ffd24a")
	var green := Color("8fd07a")
	var red := Color("e2685a")
	# c.draw_string(font, Vector2(0, 42.0), tr("The pack") + "  ·  " + tr("Day %d") % engine.day_n + ("  ☾" if engine.is_night() else ""), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, cream)
	_draw_map_title(c, font, tr("The pack") + "  ·  " + tr("Day %d") % engine.day_n + ("  ☾" if engine.is_night() else ""), cream)
	_draw_map_btns(c, font)
	var narrow: bool = size.x < 900.0
	var cols: int = 1 if narrow else 3
	var colw: float = (size.x - 60.0) / float(cols)
	var fs: int = 15
	var lh: float = 24.0
	var top := 84.0
	# --- column 1: the wolves
	var x: float = 30.0
	var y: float = top
	c.draw_string(font, Vector2(x, y), tr("Wolves"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gold)
	y += lh + 4.0
	c.draw_string(font, Vector2(x, y), "%s  ·  %s" % [tr("You"), tr(Data.rank(engine.rank_i).name)], HORIZONTAL_ALIGNMENT_LEFT, colw - 20.0, fs, cream)
	y += lh
	for w in engine.pack:
		var rec: Dictionary = L.wolf(int(w.get("wid", -1)))
		var line: String = "%s  ·  %s" % [str(w.name), tr(_role_label(str(w.role)))]
		if not rec.is_empty():
			line += "  ·  " + tr("%d days") % L.age_of(rec)
			if int(rec.id) == int(L.mate):
				line += "  ·  " + tr("mate")
		c.draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, colw - 110.0, fs, cream if float(w.down_t) <= 0.0 else red)
		if not rec.is_empty():
			_thin_bar(c, Vector2(x + colw - 100.0, y - 6.0), 70.0, float(rec.bond) / 100.0, green)
		y += lh
	for Lw in L.lones:
		c.draw_string(font, Vector2(x, y), "%s  ·  %s" % [str(Lw.name), tr("lone wolf")], HORIZONTAL_ALIGNMENT_LEFT, colw - 110.0, fs, dim)
		_thin_bar(c, Vector2(x + colw - 100.0, y - 6.0), 70.0, float(Lw.trust) / 100.0, gold)
		y += lh
	if narrow:
		y += 10.0
	# --- column 2: the den
	var x2: float = x if narrow else 30.0 + colw
	var y2: float = y if narrow else top
	c.draw_string(font, Vector2(x2, y2), tr("The den"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gold)
	y2 += lh + 4.0
	c.draw_string(font, Vector2(x2, y2), tr("Meat store"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, cream)
	_thin_bar(c, Vector2(x2 + 120.0, y2 - 6.0), minf(160.0, colw - 160.0), L.larder / L.LARDER_MAX, red if L.larder < 1.0 else gold)
	y2 += lh
	if L.belly > 0.0:
		c.draw_string(font, Vector2(x2, y2), tr("You carry meat for the den. Take it home."), HORIZONTAL_ALIGNMENT_LEFT, colw - 20.0, fs, green)
		y2 += lh
	var ps: Array = L.pups()
	if ps.is_empty():
		var word := ""
		if L.litter_day >= 0:
			word = tr("A litter is due in %d days.") % maxi(1, L.litter_day - engine.day_n)
		elif not L.den_ready():
			word = tr("No pups yet: the den is not ready.")
		c.draw_string(font, Vector2(x2, y2), word, HORIZONTAL_ALIGNMENT_LEFT, colw - 20.0, fs, dim)
		y2 += lh
	else:
		for w in ps:
			c.draw_string(font, Vector2(x2, y2), "%s  ·  %s" % [str(w.name), tr("pup")], HORIZONTAL_ALIGNMENT_LEFT, colw - 110.0, fs, cream)
			_thin_bar(c, Vector2(x2 + colw - 100.0, y2 - 6.0), 70.0, float(L.age_of(w)) / float(L.ADULT_DAYS), green)
			y2 += lh
		if L.hungry > 0:
			c.draw_string(font, Vector2(x2, y2), tr("The pups are hungry. Bring meat to the den."), HORIZONTAL_ALIGNMENT_LEFT, colw - 20.0, fs, red)
			y2 += lh
	if L.raised > 0:
		c.draw_string(font, Vector2(x2, y2), tr("Pups raised: %d") % L.raised, HORIZONTAL_ALIGNMENT_LEFT, colw - 20.0, fs, dim)
		y2 += lh
	if narrow:
		y2 += 10.0
	# --- column 3: the lands
	var x3: float = x if narrow else 30.0 + colw * 2.0
	var y3: float = y2 if narrow else top
	c.draw_string(font, Vector2(x3, y3), tr("Territory"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gold)
	y3 += lh + 4.0
	for land in L.LANDS:
		if not L.land_open(land):
			continue
		var hl: float = L.hold(land)
		var pk: Dictionary = L.pack_in(land)
		var st: String = tr("Your land") if L.held(land) else (tr(str(pk.name)) if (not pk.is_empty() and not bool(pk.out)) else (tr("Marks stale") if hl < L.HOLD_KEEP else ""))
		c.draw_string(font, Vector2(x3, y3), tr(L.land_name(land)), HORIZONTAL_ALIGNMENT_LEFT, colw - 110.0, fs, cream)
		_thin_bar(c, Vector2(x3 + colw - 100.0, y3 - 6.0), 70.0, hl, green if L.held(land) else gold)
		y3 += lh - 4.0
		var sub: String = st
		var aw: String = L.abundance_word(land)
		if aw != "":
			sub += ("  ·  " if sub != "" else "") + tr(aw)
		c.draw_string(font, Vector2(x3 + 10.0, y3), sub, HORIZONTAL_ALIGNMENT_LEFT, colw - 30.0, 13, green if L.held(land) else dim)
		y3 += lh
	# --- the pack's year
	var by: float = maxf(maxf(y, y2), y3) + 14.0
	if not narrow:
		by = maxf(by, size.y - 150.0)
	c.draw_line(Vector2(30.0, by - 18.0), Vector2(size.x - 30.0, by - 18.0), Color(0.92, 0.88, 0.76, 0.35), 1.0)
	c.draw_string(font, Vector2(30.0, by + 6.0), tr("The pack's year"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gold)
	if not L.den_ready():
		c.draw_string(font, Vector2(30.0, by + 6.0 + lh), tr("Finish Sable's tasks first."), HORIZONTAL_ALIGNMENT_LEFT, size.x - 60.0, fs, dim)
		return
	var gi := 0
	var gcols: int = 1 if narrow else 2
	for g in L.goals():
		var gx: float = 30.0 + float(gi % gcols) * (size.x - 60.0) / float(gcols)
		var gy: float = by + 6.0 + lh * float(1 + gi / gcols)
		var done: bool = bool(g[1])
		c.draw_string(font, Vector2(gx, gy), ("✓  " if done else "·  ") + tr(str(g[0])) + ("" if done or int(g[3]) <= 1 else "  %d / %d" % [int(g[2]), int(g[3])]), HORIZONTAL_ALIGNMENT_LEFT, (size.x - 60.0) / float(gcols) - 10.0, fs, green if done else cream)
		gi += 1

## The open world's own marks: the pass of a closed region, fish rising in a pool, and what to do beside Sable.
func _draw_world_marks(c: CanvasItem) -> void:
	if not USE_3D or world == null:
		return
	var font := ThemeDB.fallback_font
	var whole := Rect2(Vector2.ZERO, size)
	for rg in engine.regions:
		if bool(rg.open) or (rg.pass as Vector2).distance_to(engine.hero.p) > 2600.0:
			continue
		var sp: Vector2 = world.screen_xy(rg.pass, 2.2)
		if sp.x > -9000.0 and whole.has_point(sp):
			var pl: float = 1.0 + 0.1 * sin(engine.time * 4.0)
			c.draw_arc(sp, 20.0 * pl, 0.0, TAU, 24, Color(1.0, 0.85, 0.45, 0.9), 3.0, true)
			# var lab := tr("Pass to the %s") % tr(str(rg.name))
			var lab := _pass_label(str(rg.name))
			c.draw_string_outline(font, sp + Vector2(-130, -30), lab, HORIZONTAL_ALIGNMENT_CENTER, 260, 17, 6, Color(0.02, 0.04, 0.1, 0.85))
			c.draw_string(font, sp + Vector2(-130, -30), lab, HORIZONTAL_ALIGNMENT_CENTER, 260, 17, Color(1.0, 0.9, 0.6))
	for fs in engine.fish:
		if float(fs.t) > 0.0 or (fs.p as Vector2).distance_to(engine.hero.p) > 1700.0:
			continue
		var fp: Vector2 = world.screen_xy(fs.p, 0.05)
		if fp.x < -9000.0 or not whole.has_point(fp):
			continue
		var ph: float = fposmod(engine.time * 0.7 + (fs.p as Vector2).x * 0.001, 1.0)
		for k in 2:
			var q: float = fposmod(ph + 0.5 * k, 1.0)
			c.draw_arc(fp, 8.0 + 30.0 * q, 0.0, TAU, 20, Color(0.85, 0.95, 1.0, 0.75 * (1.0 - q)), 2.0, true)
		if (fs.p as Vector2).distance_to(engine.hero.p) < 600.0:
			c.draw_string_outline(font, fp + Vector2(-80, -22), tr("Fish"), HORIZONTAL_ALIGNMENT_CENTER, 160, 15, 6, Color(0.02, 0.04, 0.1, 0.85))
			c.draw_string(font, fp + Vector2(-80, -22), tr("Fish"), HORIZONTAL_ALIGNMENT_CENTER, 160, 15, Color(0.82, 0.94, 1.0))
	# The big land's places (2026-12-16): under Sense the nose finds what the eyes miss, a faint ring over a hidden
	# encounter or secret near by; beside a rare plant, how to eat it.
	var fk: float = _focus()
	for pl in engine.places:
		var kd := str(pl.kind)
		if fk > 0.25 and (kd == "encounter" or kd == "secret") and not bool(pl.found) and (pl.p as Vector2).distance_to(engine.hero.p) < 2600.0:
			var sp2: Vector2 = world.screen_xy(pl.p, 0.4)
			if sp2.x > -9000.0 and whole.has_point(sp2):
				var ph2: float = fposmod(engine.time * 0.5, 1.0)
				c.draw_arc(sp2, 10.0 + 26.0 * ph2, 0.0, TAU, 20, Color(PLACE_COL[kd], fk * 0.7 * (1.0 - ph2)), 2.0, true)
		elif kd == "plant" and not bool(pl.used) and (pl.p as Vector2).distance_to(engine.hero.p) < engine.PLANT_R:
			var sp3: Vector2 = world.screen_xy(pl.p, 1.0)
			if sp3.x > -9000.0 and whole.has_point(sp3):
				var lab3: String = tr("Bite: eat the %s") % tr(str(pl.name))
				c.draw_string_outline(font, sp3 + Vector2(-130, -18), lab3, HORIZONTAL_ALIGNMENT_CENTER, 260, 16, 6, Color(0.02, 0.04, 0.1, 0.85))
				c.draw_string(font, sp3 + Vector2(-130, -18), lab3, HORIZONTAL_ALIGNMENT_CENTER, 260, 16, Color(0.8, 1.0, 0.7))
	_draw_wild_marks(c, whole)
	if engine.sable_near() and not wheel_open:
		var say: String = tr("Howl to ask Sable what to do next.") if world_n < Data.WORLD_TASKS.size() else tr("Sable has no more tasks for now. The land is yours to roam.")
		var y: float = size.y - 150.0
		c.draw_string_outline(font, Vector2(150, y), say, HORIZONTAL_ALIGNMENT_CENTER, size.x - 300, 22, 8, Color(0.02, 0.04, 0.1, 0.9))
		c.draw_string(font, Vector2(150, y), say, HORIZONTAL_ALIGNMENT_CENTER, size.x - 300, 22, Color(1.0, 0.92, 0.7))

## The wild side's marks (2026-12-16): a red line from a hunter taking aim (the warning before the shot), a ring
## over a bear that is warning or charging, a soft ring over the den thing Ash asks for (close, or under Sense),
## the wind's arrow under the compass, and the lightning's flash.
func _draw_wild_marks(c: CanvasItem, whole: Rect2) -> void:
	var w = engine.wild
	if w == null:
		return
	var font := ThemeDB.fallback_font
	for pp in w.people:
		if float(pp.aim_t) > 0.0:
			var a: Vector2 = world.screen_xy(pp.p, 1.4)
			var b: Vector2 = world.screen_xy(engine.hero.p, 0.6)
			if a.x > -9000.0 and b.x > -9000.0:
				var k: float = clampf(float(pp.aim_t) / w.HUNTER_AIM, 0.0, 1.0)
				c.draw_line(a, b, Color(1.0, 0.25, 0.2, 0.25 + 0.55 * k), 1.5 + 2.0 * k)
			if a.x > -9000.0 and whole.has_point(a):
				c.draw_string_outline(font, a + Vector2(-60, -40), "!", HORIZONTAL_ALIGNMENT_CENTER, 120, 34, 8, Color(0.02, 0.04, 0.1, 0.9))
				c.draw_string(font, a + Vector2(-60, -40), "!", HORIZONTAL_ALIGNMENT_CENTER, 120, 34, Color(1.0, 0.35, 0.25))
	for b2 in w.bears:
		if str(b2.mode) in ["warn", "charge"]:
			var bp: Vector2 = world.screen_xy(b2.p, 3.2)
			if bp.x > -9000.0 and whole.has_point(bp):
				c.draw_arc(bp, 18.0, 0.0, TAU, 20, Color(1.0, 0.35, 0.25, 0.9), 3.0, true)
				var hf: float = clampf(float(b2.hp) / float(b2.max_hp), 0.0, 1.0)
				c.draw_rect(Rect2(bp + Vector2(-40, -36), Vector2(80, 7)), Color(0, 0, 0, 0.55))
				c.draw_rect(Rect2(bp + Vector2(-40, -36), Vector2(80.0 * hf, 7)), Color("e8604a"))
	var tk: Dictionary = w.asked() if w.carrying == "" else {}
	if not tk.is_empty() and ((tk.p as Vector2).distance_to(engine.hero.p) < 1800.0 or _focus() > 0.3):
		var tp: Vector2 = world.screen_xy(tk.p, 0.6)
		if tp.x > -9000.0 and whole.has_point(tp):
			var pl: float = 1.0 + 0.12 * sin(engine.time * 3.0)
			c.draw_arc(tp, 16.0 * pl, 0.0, TAU, 20, Color(1.0, 0.86, 0.55, 0.85), 2.5, true)
			c.draw_string_outline(font, tp + Vector2(-110, -26), tr(str(tk.name)), HORIZONTAL_ALIGNMENT_CENTER, 220, 15, 6, Color(0.02, 0.04, 0.1, 0.85))
			c.draw_string(font, tp + Vector2(-110, -26), tr(str(tk.name)), HORIZONTAL_ALIGNMENT_CENTER, 220, 15, Color(1.0, 0.9, 0.66))
	# The wind: an arrow under the compass, turned the way it blows on screen.
	if CLEAN_HUD:
		#var ctr := Vector2(size.x / 2.0 + 330.0, 31.0)
		var ctr := Vector2(maxf(size.x / 2.0 + 330.0, _compass_right + 34.0), 31.0)   # clear of the compass frame's pines
		var yaw: float = world.cam_yaw
		var wd: Vector2 = w.wind
		var sd := Vector2(-wd.x * cos(yaw) + wd.y * sin(yaw), -(wd.x * sin(yaw) + wd.y * cos(yaw)))
		var ln: float = 8.0 + 10.0 * float(w.wind_k)
		var col := Color(0.86, 0.92, 1.0, 0.85)
		c.draw_line(ctr - sd * ln, ctr + sd * ln, col, 2.0, true)
		c.draw_line(ctr + sd * ln, ctr + sd * ln - sd.rotated(0.5) * 7.0, col, 2.0, true)
		c.draw_line(ctr + sd * ln, ctr + sd * ln - sd.rotated(-0.5) * 7.0, col, 2.0, true)
		c.draw_string(font, ctr + Vector2(-40, 30), tr("Wind"), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color(0.86, 0.92, 1.0, 0.7))
	if float(w.flash) > 0.0:
		c.draw_rect(whole, Color(0.92, 0.95, 1.0, 0.45 * float(w.flash)))

## Hunger, thirst and energy as three small bars beside the wolf (owner 2026-12-13: "add a hunger/thirst/
## energy bar"). Thirst only counts in the open world; elsewhere its bar is left out.
func _draw_needs(c: CanvasItem, at: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var rows: Array = [[tr("Hunger"), engine.hunger / 100.0, Color("f0a04a")]]
	if engine.free:
		rows.append([tr("Thirst"), engine.thirst / 100.0, Color("5ab4f0")])
	rows.append([tr("Energy"), float(engine.hero.stam) / float(engine.hero.max_stam), Color("7ad66a") if not engine.spent else Color("d6c46a")])
	var y: float = at.y
	for rw in rows:
		var f: float = clampf(float(rw[1]), 0.0, 1.0)
		var col: Color = rw[2]
		if f < 0.25:
			col = col.lerp(Color("ff5a4a"), 0.5 + 0.5 * sin(Time.get_ticks_msec() / 140.0))
		c.draw_string_outline(font, Vector2(at.x, y + 10.0), str(rw[0]), HORIZONTAL_ALIGNMENT_LEFT, 70, 13, 5, Color(0.02, 0.04, 0.1, 0.8))
		c.draw_string(font, Vector2(at.x, y + 10.0), str(rw[0]), HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Color(0.95, 0.93, 0.88))
		c.draw_rect(Rect2(at.x + 62.0, y + 1.0, 112.0, 9.0), Color(0, 0, 0, 0.5))
		c.draw_rect(Rect2(at.x + 63.0, y + 2.0, 110.0 * f, 7.0), col)
		y += 16.0

## After a howl: where each packmate is. On screen, a ring round the wolf with its name; off screen, an arrow
## on the edge of the screen with the name and how far.
func _draw_pack_marks(c: CanvasItem) -> void:
	if pack_show_t <= 0.0 or not USE_3D or world == null:
		return
	var a: float = clampf(pack_show_t / 1.5, 0.0, 1.0)
	var font := ThemeDB.fallback_font
	var col := Color(0.78, 0.9, 1.0, a)
	var pulse: float = 1.0 + 0.12 * sin(engine.time * 7.0)
	var inner := Rect2(Vector2(70, 130), size - Vector2(140, 230))
	for w in engine.pack:
		if float(w.down_t) > 0.0:
			continue
		var sp: Vector2 = world.screen_xy(w.p, 0.7)
		var dist := int((w.p as Vector2).distance_to(engine.hero.p) * world.S)
		var label := "%s  %d m" % [tr(str(w.name)), dist]
		if sp.x > -9000.0 and Rect2(Vector2.ZERO, size).has_point(sp):
			c.draw_arc(sp, 30.0 * pulse, 0.0, TAU, 28, col, 3.0, true)
			c.draw_string_outline(font, sp + Vector2(-80, -40), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, 6, Color(0.02, 0.04, 0.1, 0.85 * a))
			c.draw_string(font, sp + Vector2(-80, -40), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, col)
			continue
		# Off screen: the way to it, as the camera sees the ground (ahead = up).
		var l: Vector3 = world.cam.global_transform.affine_inverse() * world.to3(w.p)
		var dir := Vector2(l.x, l.z)
		if dir.length() < 0.01:
			continue
		dir = dir.normalized()
		var ctr := inner.get_center()
		var k: float = minf(inner.size.x / 2.0 / maxf(absf(dir.x), 0.001), inner.size.y / 2.0 / maxf(absf(dir.y), 0.001))
		var at := ctr + dir * k
		var side := dir.orthogonal()
		c.draw_colored_polygon(PackedVector2Array([at + dir * 16.0, at - dir * 8.0 + side * 11.0, at - dir * 8.0 - side * 11.0]), col)
		var tp := at - dir * 30.0
		c.draw_string_outline(font, tp + Vector2(-80, 5), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, 6, Color(0.02, 0.04, 0.1, 0.85 * a))
		c.draw_string(font, tp + Vector2(-80, 5), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, col)

## A sharp paw print for the wheel (the 64 px one on the ground blurs at this size). Same shape, 256 px.
var _paw_tex: ImageTexture = null
func _paw_big() -> Texture2D:
	if _paw_tex != null:
		return _paw_tex
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var k := n / 64.0
	var blobs := [[Vector2(32, 43), Vector2(15, 12)], [Vector2(13, 25), Vector2(6.5, 8.5)], [Vector2(25, 13), Vector2(6.5, 9.0)],
		[Vector2(39, 13), Vector2(6.5, 9.0)], [Vector2(51, 25), Vector2(6.5, 8.5)]]
	for y in n:
		for x in n:
			var q := Vector2(x + 0.5, y + 0.5) / k
			var a := 0.0
			for b in blobs:
				var d: Vector2 = (q - (b[0] as Vector2)) / (b[1] as Vector2)
				a = maxf(a, clampf((1.0 - d.length()) * 14.0, 0.0, 1.0))
			var notch := (q - Vector2(32, 29)) / Vector2(8, 6)
			if notch.length() < 1.0:
				a *= clampf((notch.length() - 0.8) * 6.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	_paw_tex = ImageTexture.create_from_image(img)
	return _paw_tex

func _wheel_slice(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for it in _wheel_items():
		var rc := _wheel_label_rect(it).grow(14.0)
		var d: float = minf(p.distance_to(rc.get_center()), p.distance_to(it[1]))
		if (rc.has_point(p) or p.distance_to(it[1]) < 34.0) and d < bd:
			bd = d
			best = int(it[0])
	return best

func _draw_wheel(c: CanvasItem) -> void:
	var ctr := _wheel_centre()
	var rad := _wheel_radius()
	var font := ThemeDB.fallback_font
	var bone := Color("e8dcc0")
	var gold := Color("ffd24a")
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.08, 0.55))
	var hover := _wheel_pick(wheel_joy) if wheel_joy.x >= 0.0 else _wheel_slice(get_local_mouse_position())
	var items := _wheel_items()
	var toes: bool = items.size() <= 4
	var paw: Texture2D = _paw_big()
	var ps := rad * (1.25 if toes else 0.95)
	if paw != null:
		c.draw_texture_rect(paw, Rect2(ctr - Vector2(ps, ps) / 2.0 + Vector2(3, 4), Vector2(ps, ps)), false, Color(0, 0, 0, 0.45))
		c.draw_texture_rect(paw, Rect2(ctr - Vector2(ps, ps) / 2.0, Vector2(ps, ps)), false, Color(bone, 0.95))
	if not toes:
		c.draw_arc(ctr, rad * 0.8, deg_to_rad(-170.0), deg_to_rad(60.0), 64, Color(bone, 0.9), 5.0, true)
	for it in items:
		var i: int = it[0]
		var open: bool = engine.has_command(WHEEL[i][0])
		var on: bool = WHEEL[i][0] == engine.command
		var lit: bool = open and (on or i == hover)
		var col := (gold if lit else Color(1, 0.97, 0.9)) if open else Color(bone, 0.38)
		var tip: Vector2 = it[1]
		var dir: Vector2 = it[3]
		var at: Vector2 = it[2]
		c.draw_line(tip, at - dir * 10.0, Color(col, col.a * 0.9), 4.0 if lit else 3.0, true)
		if toes:
			c.draw_circle(tip, rad * 0.085, Color(gold, 0.85) if lit else Color(0.1, 0.09, 0.09, 0.55))
		var rc := _wheel_label_rect(it)
		var al := HORIZONTAL_ALIGNMENT_CENTER
		if dir.x > 0.35:
			al = HORIZONTAL_ALIGNMENT_LEFT
		elif dir.x < -0.35:
			al = HORIZONTAL_ALIGNMENT_RIGHT
		var label := "%d  %s" % [i + 1, tr(WHEEL[i][1])]
		c.draw_string_outline(font, Vector2(rc.position.x, rc.position.y + 28.0), label, al, rc.size.x, 21, 8, Color(0.02, 0.04, 0.1, 0.9))
		c.draw_string(font, Vector2(rc.position.x, rc.position.y + 28.0), label, al, rc.size.x, 21, col)
		if on:
			c.draw_circle(tip if not toes else at - dir * 10.0, 6.0, gold)

## Landing art: a big moon over a pine forest, three wolves howling on a rock.
func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 420.0, c.size.x / 520.0)
	var o := c.size / 2.0
	var moon := Color("f4f1de")
	var mc := o + Vector2(70, -55) * k
	# Moon glow: one soft disc, not stacked rings (they showed as bands).
	c.draw_texture_rect(Art.tex("soft", 0), Rect2(mc - Vector2(150, 150) * k, Vector2(300, 300) * k), false, Color(moon, 0.35))
	c.draw_circle(mc, 58.0 * k, moon)
	c.draw_circle(mc + Vector2(-16, -12) * k, 9.0 * k, Color(moon.darkened(0.08)))
	c.draw_circle(mc + Vector2(14, 16) * k, 6.0 * k, Color(moon.darkened(0.08)))
	var far := Color("142238")
	var near := Color("070c18")
	for i in 13:
		_pine(c, o + Vector2(-190 + i * 32, 95 + (i % 3) * 6) * k, (50.0 + (i * 37 % 5) * 9.0) * k, far)
	for i in 7:
		_pine(c, o + Vector2(-200 + i * 66 + (i % 2) * 18, 128) * k, (70.0 + (i * 53 % 4) * 12.0) * k, near)
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(-40, 132) * k, o + Vector2(0, 40) * k, o + Vector2(30, 8) * k,
		o + Vector2(70, 2) * k, o + Vector2(118, 10) * k, o + Vector2(150, 60) * k, o + Vector2(190, 132) * k]), near)
	_howler(c, o + Vector2(-4, 34) * k, k * 0.85, near, false)
	_howler(c, o + Vector2(74, 8) * k, k * 1.05, near, false)
	_howler(c, o + Vector2(150, 40) * k, k * 0.8, near, true)
	# (The hard ground bar under the trees went in the 2026-11-25 overhaul: a soft fade below.)
	# Mist drifting through the trees, and a soft fade so the ground has no hard edge.
	var soft := Art.tex("soft", 0)
	var tm := float(Time.get_ticks_msec()) / 1000.0
	for i in 5:
		var mx := fposmod(i * 97.0 + tm * (6.0 + i * 2.0), 520.0) - 260.0
		c.draw_texture_rect(soft, Rect2(o + Vector2(mx - 90.0, 92.0 + i * 9.0) * k, Vector2(180, 46) * k), false, Color(0.7, 0.78, 0.92, 0.12))
	c.draw_texture_rect(soft, Rect2(o + Vector2(-300, 120) * k, Vector2(600, 110) * k), false, Color(0.02, 0.03, 0.07, 0.9))

func _pine(c: CanvasItem, base: Vector2, h: float, col: Color) -> void:
	for j in 3:
		var w := h * (0.42 - j * 0.1)
		var y0 := base.y - h * (0.15 + j * 0.27)
		c.draw_colored_polygon(PackedVector2Array([Vector2(base.x - w, y0), Vector2(base.x, y0 - h * 0.42), Vector2(base.x + w, y0)]), col)
	c.draw_rect(Rect2(base.x - h * 0.04, base.y - h * 0.18, h * 0.08, h * 0.18), col)

func _howler(c: CanvasItem, p: Vector2, k: float, col: Color, flip: bool) -> void:
	var sx := -1.0 if flip else 1.0
	var parts := [
		[Vector2(-18, -6), Vector2(-4, -40), Vector2(8, -44), Vector2(12, -28), Vector2(8, 0), Vector2(-20, 0)],
		[Vector2(-2, -40), Vector2(8, -46), Vector2(20, -70), Vector2(11, -73)],
		[Vector2(10, -72), Vector2(20, -70), Vector2(31, -88), Vector2(27, -90), Vector2(13, -81)],
		[Vector2(10, -75), Vector2(6, -87), Vector2(15, -79)],
		[Vector2(-18, -3), Vector2(-36, -1), Vector2(-40, 3), Vector2(-16, 3)],
		[Vector2(3, -24), Vector2(9, -24), Vector2(10, 0), Vector2(4, 0)],
	]
	c.draw_circle(p + Vector2(-10 * sx, -12) * k, 13.0 * k, col)
	for part in parts:
		var pts := PackedVector2Array()
		for q in part:
			pts.append(p + Vector2(q.x * sx, q.y) * k)
		c.draw_colored_polygon(pts, col)

# ---------- skins ----------

## Classic only for v1 (design §10): a Voodoo "Spirit Hunt" visual mode is a separate art pass.
## 2026-12-22: the empty _set_skin below made the kit believe the game has a Skull mode, so the Landing showed the
## "Try this on / Skull Mode" badge and Options a Look row that did nothing. Owner 2026-12-15: "NO SKULL MODE FOR
## THIS GAME". Switched off, kept:
#func _set_skin(_s: String) -> void:
#	pass

func _current_skin() -> String:
	return "classic"

# ---------- pause / save ----------

func _on_pause() -> void:
	wheel_open = false
	map_open = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## How many kinds of animal this wolf has caught in the open world (owner 2026-12-13: "one of each animal").
func _kinds_stat() -> void:
	if info and engine.free:
		info.high("Kinds of prey caught", engine.kills_by.size())
	_shore_stats()

## The Saltwind Shore's badges (2026-12-28): counted from the land itself, so a wolf that reached the lighthouse or
## picked up shells before these badges existed gets them the next time the land loads.
func _shore_stats() -> void:
	if not info or engine == null or not engine.free:
		return
	var rg: Dictionary = engine.region("shore")
	if rg.is_empty():
		return
	var got := 0
	for fd in engine.finds:
		if fd.got and (rg.rect as Rect2).has_point(fd.p):
			got += 1
	if got > 0:
		info.high("Shore things found", got)
	var moose: int = int(engine.kills_by.get("moose", 0))
	if moose > 0:
		info.high("Moose caught", moose)
	for pl in engine.places:
		if str(pl.kind) == "lighthouse" and bool(pl.found):
			info.high("Lighthouse reached", 1)
			break

func _save_game() -> void:
	if loading or not started or engine.is_over() or setup.is_empty():
		return
	SaveUtil.write(SAVE_PATH, {"setup": setup, "engine": engine.to_dict()})
	if str(setup.get("kind", "")) == "world":
		SaveUtil.write(WORLD_PATH, {"n": world_n, "engine": engine.to_dict()})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not d.has("engine") or not d.has("setup"):
		return ""
	var s: Dictionary = d.setup
	if str(s.get("kind", "")) == "world":
		return ""   # there is only the one world now: "Resume" says it all
	if str(s.get("kind", "")) == "campaign":
		var m: Dictionary = Data.mission(str(s.get("mission", "")))
		if m.is_empty():
			return ""
		return tr("Campaign") + " · " + tr(m.title)
	if not Data.MAP_TYPES.has(str(s.get("type", ""))):
		return ""
	return tr("Quick Mission") + " · " + tr(Data.MAP_TYPES[s.type].name)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not d.has("engine") or not d.has("setup"):
		_quick_start_last()
		return
	setup = d.setup
	if str(setup.get("kind", "")) == "world":
		_start_world()
		return
	if str(setup.get("kind", "")) == "campaign" and Data.mission(str(setup.get("mission", ""))).is_empty():
		SaveUtil.delete(SAVE_PATH)       # an older campaign mission that no longer exists
		_quick_start_last()
		return
	if warm.first(_load_saved_game):
		return
	await _load_land(_map_of(setup), _saved_spot(d.engine), false)
	_build_world(setup)
	engine.from_dict(d.engine)
	_begin(false)

# ---------- sound / helps ----------

func _vibrate(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(ms)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	match what:
		"play":
			m.play(style, self, index, fade)
		"stop":
			if m.has_method("stop"):
				m.stop(fade)

## 🍖 help: the pack's hunger back to full.
func _help_meal() -> bool:
	if not started or engine.is_over():
		return false
	if engine.feed():
		SoundLib.play(self, "reward/powerup")
		return true
	return false

# ---------- painted look (2026-11-25 visual overhaul) ----------

## A place name on a soft dark plate.
func _place_label(c: CanvasItem, at: Vector2, t: String, k: float, a: float = 1.0) -> void:
	if a <= 0.02 or at.x < -9000.0:
		return
	var font := ThemeDB.fallback_font
	var fs := int(clampf(22.0 * k, 14.0, 26.0))
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.06, 0.55 * a)
	sb.set_corner_radius_all(10)
	c.draw_style_box(sb, Rect2(at - Vector2(w / 2.0, fs * 0.9), Vector2(w, fs * 1.4)))
	c.draw_string(font, at + Vector2(-w / 2.0, fs * 0.25), t, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(1, 0.96, 0.86, a))

## A place's name shows while Sense is on, and when the hero stands close to it.
func _label_alpha(p: Vector2) -> float:
	if not USE_3D:
		return 1.0
	return maxf(_focus(), clampf(1.0 - (engine.hero.p.distance_to(p) - 500.0) / 300.0, 0.0, 1.0))

## The HUD's panel look: dark glass, a thin warm rim, a drop shadow.
func _panel() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.06, 0.72)
	sb.set_corner_radius_all(14)
	sb.border_color = Color(1.0, 0.88, 0.6, 0.28)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	return sb

## A painted animal sprite (drawn facing +x) turned to direction d, centred on p, with
## a soft shadow to the lower right.
func _draw_sprite_animal(c: CanvasItem, tex: Texture2D, p: Vector2, d: Vector2, sc: float, tint: Color = Color.WHITE) -> void:
	var sz := tex.get_size() * sc
	var shd := Art.tex("shadow", 0)
	c.draw_texture_rect(shd, Rect2(p + Vector2(5, 7) * sc - Vector2(sz.x, sz.x * 0.5) * 0.45, Vector2(sz.x, sz.x * 0.5) * 0.9), false)
	if tilt < 0.995:
		# Seen from an angle a body lying on the ground is squashed in depth, like the ground itself.
		var squash := Transform2D(Vector2(1.0, 0.0), Vector2(0.0, tilt), Vector2(0.0, p.y * (1.0 - tilt)))
		c.draw_set_transform_matrix(squash * Transform2D(d.angle(), Vector2(sc, sc), 0.0, p + _shake_off))
	else:
		c.draw_set_transform(p + _shake_off, d.angle(), Vector2(sc, sc))
	c.draw_texture_rect(tex, Rect2(-tex.get_size() / 2.0, tex.get_size()), false, tint)
	c.draw_set_transform(_shake_off)

func _burst(at: Vector2, n: int, col: Color, speed: float, life: float, s0: float, s1: float) -> void:
	for i in n:
		var a := randf() * TAU
		var v := Vector2.RIGHT.rotated(a) * speed * randf_range(0.4, 1.0)
		fx.append([at + v * 0.05, v, 0.0, life * randf_range(0.7, 1.1), col, s0, s1, 3.0])

func _ring(at: Vector2, col: Color, radius: float, life: float) -> void:
	rings.append([at, 0.0, life, col, radius])

func _update_fx(delta: float, h: Dictionary) -> void:
	for q in fx:
		q[2] += delta
		q[0] += q[1] * delta
		q[1] *= maxf(0.0, 1.0 - q[7] * delta)
	fx = fx.filter(func(q): return q[2] < q[3])
	for r in rings:
		r[1] += delta
	rings = rings.filter(func(r): return r[1] < r[2])
	# Sprint dust behind the hero's feet.
	dust_t -= delta
	var spd: float = (h.v as Vector2).length()
	if dust_t <= 0.0 and spd > 400.0:
		dust_t = 0.07
		var snowy_g: bool = engine.terrain != null and engine.terrain.snowy
		_burst(h.p - (h.v as Vector2).normalized() * 18.0, 2, Color("e4eef8") if snowy_g else Color("b89a6a"), 40.0, 0.55, 8.0, 22.0)
	if engine.terrain != null and engine.terrain.snowy:
		# Prints in the snow, and a puff of breath in the cold.
		print_t -= delta
		if print_t <= 0.0 and spd > 90.0:
			print_t = 0.16
			var side := 1.0 if int(engine.time * 6.0) % 2 == 0 else -1.0
			if USE_3D and world != null:
				# Real paw prints pressed into the snow, for the hero and the pack.
				var sc: float = float(E.STAGES[engine.stage].scale)
				world.air.add_track(h.p + (h.v as Vector2).orthogonal().normalized() * 9.0 * side, h.v, 0.3 * sc)
				for w in engine.pack:
					if w.down_t <= 0.0 and (w.v as Vector2).length() > 90.0:
						world.air.add_track(w.p + (w.v as Vector2).orthogonal().normalized() * 9.0 * -side, w.v, 0.28)
			else:
				prints.append([h.p + (h.v as Vector2).orthogonal().normalized() * 5.0 * side, 0.0, side])
		for q in prints:
			q[1] += delta
		prints = prints.filter(func(q): return q[1] < 9.0)
		if prints.size() > 90:
			prints = prints.slice(prints.size() - 90)
		breath_t -= delta
		if breath_t <= 0.0:
			breath_t = 0.9 if spd < 120.0 else 0.45
			_burst(h.p + (h.face as Vector2) * 26.0 + Vector2(0, -16), 1, Color(0.95, 0.98, 1.0), 26.0, 0.9, 6.0, 20.0)
	if fx.size() > 220:
		fx = fx.slice(fx.size() - 220)
	# The air: leaves and seed fluff riding a slow breeze, in screen space.
	if motes.is_empty() and size.x > 0.0 and not USE_3D:
		for i in 34:
			motes.append([Vector2(randf() * size.x, randf() * size.y), Vector2(randf_range(18, 40), randf_range(6, 18)), randf() * TAU, i % 3 == 0])
	_update_snow(delta)
	_update_rain_sound()
	_update_sea_sound(delta, h)
	for m in motes:
		m[2] += delta
		m[0] += (m[1] + Vector2(sin(m[2] * 1.3) * 14.0, cos(m[2] * 0.9) * 6.0)) * delta
		if m[0].x > size.x + 20.0 or m[0].y > size.y + 20.0:
			m[0] = Vector2(-10.0, randf() * size.y) if randf() < 0.6 else Vector2(randf() * size.x, -10.0)

## Rain on the leaves while it rains or storms in the open world (the shared library's thunder-and-rain loop).
func _update_rain_sound() -> void:
	var want: bool = engine.wild != null and str(engine.weather) in ["rain", "storm"]
	if want and _rain_snd == null:
		_rain_snd = SoundLib.loop(self, "weather/thunder_rain", -14.0 if str(engine.weather) == "rain" else -9.0)
	elif not want and _rain_snd != null:
		_rain_snd.queue_free()
		_rain_snd = null

## One of the game's own sea sounds (null where an older pack has none).
func _sea_stream(sname: String, looped: bool) -> AudioStream:
	if _sea_streams.has(sname):
		return _sea_streams[sname]
	var s: AudioStream = null
	var path: String = SEA_DIR + sname + ".ogg"
	if ResourceLoader.exists(path):
		s = load(path)
		if looped and s is AudioStreamOggVorbis:
			s = s.duplicate()
			s.loop = true
	_sea_streams[sname] = s
	return s

## A loop of the sea's that follows `want_db` (null = silent: the player goes).
func _sea_loop(player: AudioStreamPlayer, sname: String, want_db, delta: float) -> AudioStreamPlayer:
	if want_db == null:
		if player != null:
			player.volume_db = move_toward(player.volume_db, -60.0, delta * 30.0)
			if player.volume_db <= -59.0:
				player.queue_free()
				return null
		return player
	if player == null:
		var s := _sea_stream(sname, true)
		if s == null:
			return null
		player = AudioStreamPlayer.new()
		player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		player.stream = s
		player.volume_db = -60.0
		add_child(player)
		player.play(randf() * s.get_length())
	player.volume_db = move_toward(player.volume_db, float(want_db), delta * 24.0)
	return player

## Polish 2026-12-29 (the Far Isles' Drowned Road): a wolf out on sand that the sea covers at the mean tide (a sand
## bar) is told, once each tide, when the water turns and starts to come in under it.
var _tide_was := 0.0
var _tide_warned := false
var _tide_watch_t := 0.0
func _tide_watch(delta: float, h: Dictionary) -> void:
	_tide_watch_t -= delta
	if _tide_watch_t > 0.0:
		return
	_tide_watch_t = 1.0
	var t = engine.terrain
	if t == null or not ("tide_on" in t) or not bool(t.tide_on):
		return
	var now: float = t.tide
	var rising: bool = now > _tide_was + 0.0004
	if now < _tide_was - 0.0004:
		_tide_warned = false
	_tide_was = now
	if rising and not _tide_warned and now > -0.8 and now < 0.1:
		var w0: float = t.water0_at(h.p)
		if w0 > 0.05 and w0 <= 0.25 and bool(t.tidal(h.p)) and float(t.water_at(h.p)) < 0.12:
			_tide_warned = true
			_show_banner(tr("The tide has turned. This sand will be under water soon."), 3.6)

## How loud the surf is at a spot, 0..1: full at the waterline and out on the water, gone about 250 m inland
## (and anywhere north of the shore). Tests read it.
func sea_near(p: Vector2) -> float:
	var t = engine.terrain
	if t == null or not ("shore_rows" in t) or int(t.shore_rows) <= 0:
		return 0.0
	return smoothstep(SEA_FAR, -0.02, float(t.coast_at(p)))

## The Saltwind Shore's sounds: the surf by the distance to the waterline, reeds and lapping water in the salt
## marsh, gulls crying while the flock is up, and a seal's bark when one is close. All at the "game" volume.
func _update_sea_sound(delta: float, h: Dictionary) -> void:
	_tide_watch(delta, h)
	var extra = 0.0
	var settings = get_node_or_null("/root/Settings")
	if settings and settings.has_method("group_db"):
		extra = settings.group_db("game")      # null: the player turned game sounds off
	var near: float = sea_near(h.p) if engine.wild != null and extra != null else 0.0
	var salt: float = 0.0
	if near > 0.0 and not bool(engine.terrain.is_sea(h.p)):
		salt = float(engine.terrain.salt_at(h.p))
	_sea_snd = _sea_loop(_sea_snd, "surf", (lerpf(-34.0, -9.0, sqrt(near)) + float(extra)) if near > 0.01 else null, delta)
	_marsh_snd = _sea_loop(_marsh_snd, "marsh", (lerpf(-30.0, -15.0, salt) + float(extra)) if salt > 0.25 else null, delta)
	if near <= 0.01:
		return
	var sfx = get_node_or_null("/root/Sfx")
	if sfx == null or not sfx.has_method("play_stream"):
		return
	# Gulls cry while the flock wheels over the waterline (wolf_pack_wild3d.gd, by day).
	var w3 = world.wild3d if world != null and "wild3d" in world else null
	if w3 != null and "_gull_on" in w3 and float(w3._gull_on) > 0.5:
		_gull_cry_t -= delta
		if _gull_cry_t <= 0.0:
			_gull_cry_t = randf_range(6.0, 15.0)
			var take: int = (_gull_last + 1 + randi() % 2) % 3     # never the same cry twice running
			_gull_last = take
			sfx.play_stream(_sea_stream(str(GULL_CRIES[take]), false), lerpf(-24.0, -13.0, near), randf_range(0.94, 1.06), "game")
	# A seal that sees the wolf near barks.
	_seal_cry_t -= delta
	if _seal_cry_t <= 0.0:
		_seal_cry_t = randf_range(4.0, 9.0)
		for a in engine.herd:
			if str(a.sp) == "seal" and bool(a.alive) and (a.p as Vector2).distance_to(h.p) < 1400.0:
				sfx.play_stream(_sea_stream("seal_bark", false), -12.0, randf_range(0.9, 1.08), "game")
				break

## Snowfall in screen space, two layers (near flakes big and fast, far ones small and slow).
## Camera motion drags the flakes the other way, so the snow stays in the world.
func _update_snow(delta: float) -> void:
	var kind: String = str(engine.weather)
	if kind not in ["snow", "blizzard"] or size.x <= 0.0:   # rain and storms fall in the 3D world (wolf_pack_wild3d.gd)
		flakes.clear()
		return
	var want: int = 420 if kind == "blizzard" else 170
	while flakes.size() < want:
		var layer := randi() % 3
		flakes.append([Vector2(randf() * size.x, randf() * size.y), randf_range(60.0, 110.0) * (1.0 + layer * 0.55), 3.0 + layer * 2.2, layer, randf() * TAU])
	while flakes.size() > want:
		flakes.pop_back()
	var target_wind: float = (260.0 if kind == "blizzard" else 40.0) + sin(engine.time * 0.3) * 20.0
	wind = lerpf(wind, target_wind, minf(1.0, delta * 0.8))
	var cv := (cam - cam_prev) * zoom
	cam_prev = cam
	for f in flakes:
		f[4] += delta
		var par: float = 0.5 + 0.25 * float(f[3])
		f[0] += Vector2(wind * par + sin(f[4] * 1.7) * 18.0, f[1]) * delta - cv * par
		if f[0].y > size.y + 10.0:
			f[0] = Vector2(randf() * size.x, -10.0)
		elif f[0].y < -30.0:
			f[0].y = size.y + 5.0
		if f[0].x > size.x + 20.0:
			f[0].x = -10.0
		elif f[0].x < -30.0:
			f[0].x = size.x + 10.0

func _draw_fx(c: CanvasItem) -> void:
	var soft := Art.tex("soft", 0)
	for q in fx:
		var t: float = q[2] / q[3]
		var sz: float = lerpf(q[5], q[6], t) * zoom * 2.0
		var col: Color = q[4]
		col.a *= (1.0 - t) * 0.75
		var sp := _w2s(q[0])
		c.draw_texture_rect(soft, Rect2(sp - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), false, col)
	for r in rings:
		var t2: float = r[1] / r[2]
		var col2: Color = r[3]
		col2.a *= 1.0 - t2
		c.draw_arc(_w2s(r[0]), lerpf(0.3, 1.0, sqrt(t2)) * float(r[4]) * zoom, 0.0, TAU, 28, col2, 3.0 * (1.0 - t2) + 1.0)

## Over the world, under the HUD: drifting leaves and fluff, a warm light from the
## top-left, and a soft vignette.
func _draw_atmo() -> void:
	if not started and not engine.is_over():
		return
	var c := atmo
	var soft := Art.tex("soft", 0)
	var cold: bool = str(engine.weather) in ["snow", "blizzard"]
	var sky_id: String = str(world.look.get("id", "day")) if (USE_3D and world != null) else "day"
	if not cold and sky_id != "night" and sky_id != "overcast":
		# The low sun of dawn and dusk warms the picture more than noon does.
		c.draw_texture_rect(soft, Rect2(Vector2(-size.x * 0.5, -size.y * 0.6), size * 1.3), false, Color(1.0, 0.86, 0.6, 0.10 if sky_id == "day" else 0.17))
	if str(engine.weather) == "blizzard":
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.84, 0.9, 0.97, 0.3))
	for f in flakes:
		var fs: float = f[2]
		c.draw_texture_rect(soft, Rect2(f[0] - Vector2(fs, fs) / 2.0, Vector2(fs, fs)), false, Color(1, 1, 1, 0.55 + 0.12 * float(f[3])))
	for m in (motes if not cold else []):
		var tex := Art.mote(1 if m[3] else 0)
		var s2 := 12.0 if m[3] else 16.0
		c.draw_set_transform(m[0], m[2] * 2.0 if not m[3] else 0.0, Vector2.ONE)
		c.draw_texture_rect(tex, Rect2(-Vector2(s2, s2) / 2.0, Vector2(s2, s2)), false, Color(1, 1, 1, 0.75))
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(Art.vignette(), Rect2(Vector2.ZERO, size), false)

# ---------------------------------------------------------------- hub.py boxes (tools/box_steps.json)
## The open world at Alpha rank, never saved, for the §19f box count and its pictures. Only tool runs call these
## (they run on a throwaway user folder).
func review_play() -> void:
	var cs = get("cloud")
	if cs != null and cs is Node:
		(cs as Node).queue_free()
		set("cloud", null)
	home.play_now(_review_world)   # hides the Landing (it stayed over the play screen in the first pictures)

func _review_world() -> void:
	setup = {}          # an empty setup is never saved
	world_n = 9
	await _load_land(Data.MAPS.home, _den_of(Data.MAPS.home), true)
	_build_world({"kind": "world"})
	_begin()

## The card is gone and the world is being played (`until:review_ready` in tools/box_steps.json).
func review_ready() -> bool:
	return started and not loading and (warm == null or not warm.busy)

func review_close() -> void:
	if map_open:
		_toggle_map()
	wheel_open = false
	menu_pop.visible = false

func review_menu() -> void:
	review_close()
	_toggle_menu_pop()

func review_map() -> void:
	review_close()
	_toggle_map()

func review_pack() -> void:
	if not map_open:
		_toggle_map()
	map_page = 1
	_map_dirty = true

func review_wheel() -> void:
	review_close()
	wheel_open = true

# ---------- the Landing picture on a narrow screen (2026-12-22 audit, STANDARDS §3.9) ----------

const LANDING_ART := "res://games/wolf_pack/art/landing_bg.jpg"
const LANDING_NAME_X := [0.14, 0.84]   # the painted name, as fractions of the picture's width
const LANDING_FADE := "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tc.a *= smoothstep(0.0, 0.1, UV.y) * smoothstep(1.0, 0.82, UV.y);\n\tCOLOR = c * COLOR;\n}\n"

var _landing_art: TextureRect = null
var _landing_fade: ShaderMaterial = null

func _fit_landing_art_later() -> void:
	if is_inside_tree():
		_fit_landing_art.call_deferred()

func _find_art(n: Node) -> TextureRect:
	if n is TextureRect and (n as TextureRect).texture != null and (n as TextureRect).texture.resource_path == LANDING_ART:
		return n
	for ch in n.get_children():
		var r := _find_art(ch)
		if r != null:
			return r
	return null

## The kit fills the screen with the picture, cut at the sides. On an upright phone that cut goes through the
## painted name ("onewat"). There the whole name is shown instead: the picture is drawn smaller, across the top,
## its upper and lower edge fading into the menu's night sky. The picture itself is never changed or re-cut.
func _fit_landing_art() -> void:
	if home == null:
		return
	if _landing_art == null or not is_instance_valid(_landing_art):
		_landing_art = _find_art(home)
	if _landing_art == null:
		return
	var art := _landing_art
	var par := art.get_parent() as Control
	if par == null:
		return
	var tsz: Vector2 = art.texture.get_size()
	var W: float = par.size.x
	var H: float = par.size.y
	var cover: float = maxf(W / tsz.x, H / tsz.y)
	var shown: float = W / (tsz.x * cover)   # the share of the picture's width on screen
	var need: float = float(LANDING_NAME_X[1]) - float(LANDING_NAME_X[0])
	if shown >= need + 0.02:
		if art.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_COVERED:
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.material = null
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# the menu lines start under the painted name
		_landing_rows_from(par, (H - tsz.y * cover) / 2.0 + 0.40 * tsz.y * cover + 26.0)
		return
	if _landing_fade == null:
		var sh := Shader.new()
		sh.code = LANDING_FADE
		_landing_fade = ShaderMaterial.new()
		_landing_fade.shader = sh
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.material = _landing_fade
	art.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var aw: float = W / (need + 0.04)
	var ah: float = aw * tsz.y / tsz.x
	var mid: float = (float(LANDING_NAME_X[0]) + float(LANDING_NAME_X[1])) / 2.0
	# The name's top lands where the kit's own title would start (under the corner icons).
	var top: float = clampf(H * 0.145, 90.0, 130.0) - 0.17 * ah
	art.position = Vector2(W / 2.0 - mid * aw, top)
	art.size = Vector2(aw, ah)
	_landing_rows_from(par, top + 0.9 * ah)   # the menu lines start under the picture

## Moves the Landing's menu lines so that the first one starts at `want` (px from the top). The Corner Ghost layout
## puts them under its own title; with that title hidden, the title's size ("title_scale") is the one handle it has.
func _landing_rows_from(landing: Control, want: float) -> void:
	if not landing.has_method("_layout") or landing.get("entries") == null:
		return
	var tsc: float = float(home.cfg.get("title_scale", 1.0))
	var slope := 100.0
	var last_y := -1.0
	var last_t := tsc
	for _it in 5:
		var y := 1e9
		for en in landing.entries:
			if str(en.kind) in ["resume", "quick", "main"] and bool(en.shown) and en.btn != null:
				y = minf(y, (en.btn as Control).position.y)
		if y > 1e8 or absf(y - want) < 5.0:
			return
		if last_y >= 0.0 and absf(tsc - last_t) > 0.001 and absf(y - last_y) > 0.5:
			slope = (y - last_y) / (tsc - last_t)
		last_y = y
		last_t = tsc
		tsc = clampf(tsc + (want - y) / maxf(20.0, slope), 0.3, 8.0)
		home.cfg["title_scale"] = tsc
		landing._layout()


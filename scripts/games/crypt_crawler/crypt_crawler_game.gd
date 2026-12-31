extends Control

## Crypt Crawler: a first-person crawl through torch-lit crypts. Walk with the
## left stick, look with the right one (or drag on the view), blast the dead
## with the wand, find the glowing exit on every floor.
## Walls are pixel textures from the shared sprite library, drawn one column per
## ray; floor and ceiling are a shader (FLOOR_SHADER) fed the same camera.
## 2026-12-12: 📖 Story (the Warden of Hollowmere: 4 chapters, 12 floors, a boss per chapter,
## shrine checkpoints, 3 lives per chapter; STORY_TEXT) beside the old endless descent, plus
## weapons (the weapon button in the top bar swaps), keys, spike traps and new monsters.

const CcEngine = preload("res://scripts/games/crypt_crawler/crypt_crawler_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S1 Corner Ghost (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/crypt_crawler/menu_styles.gd")
const HomeKit = preload("res://scripts/games/crypt_crawler/home_kit.gd")
const SpriteLib = preload("res://scripts/games/crypt_crawler/sprite_lib.gd")
const SoundLib = preload("res://scripts/games/crypt_crawler/sound_lib.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/crypt_crawler/crypt_crawler_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://crypt_crawler_save.json"
## Story progress: chapters unlocked, story finished, the story's difficulty.
const STORY_PATH := "user://crypt_crawler_story.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded

const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const COLS := 120
const WALL_X := Color("9b4dff")
const WALL_Y := Color("3a8cff")
const SKULL := Color("ff2bd6")
const WRAITH := Color("29e6ff")
const BRUTE := Color("ff4f9a")
const EXIT := Color("7dff3a")
const BOLT := Color("ffae2b")
const PAUSE_AFTER := 1.8
const DRAG_TURN := 0.0065
const EYE := 0.5               # eye height above the floor (wall units)
const UP := 1.1                # ceiling height above the eye: walls are 1.6 high, like the 64x128 textures
const STEP_EVERY := 0.42       # seconds of walking per footstep

## Every two floors the crypt changes stone: [wall, wall variant, rare wall, floor, ceiling, fog].
const THEMES := [
	["textures/wall_brick_stone_center", "textures/wall_brick_stone_center_depth", "textures/wall_brick_stone_center_banner",
		"textures/floor_stone_pattern", "textures/floor_stone_pattern_small", 8.5],
	["textures/wall_stone", "textures/wall_stone_depth", "textures/wall_brick_small_stone",
		"textures/floor_stone", "textures/floor_stone_trimsheet", 8.0],
	["textures/wall_rock", "textures/wall_rock_structure", "textures/wall_rock",
		"textures/floor_ground_dirt", "textures/floor_ground_dirt", 7.0],
	["textures/wall_brick_sand_center", "textures/wall_brick_sand_center_depth", "textures/wall_brick_sand_center_banner",
		"textures/floor_tiles_sand_small_damaged", "textures/floor_stone_sand_random", 8.5],
]
## Sprite monsters and props: kind -> [sprite id, height, lift off the floor (-1 = hangs from the ceiling)].
## Skulls, wraiths and brutes stay drawn in code (glowing spirits).
const SPRITES := {
	"rat": ["dungeon/rat", 0.24, 0.0],
	"bat": ["gothic/demon_bat", 0.4, 0.5],
	"skeleton": ["gothic/bone_revenant", 0.95, 0.0],
	"specter": ["gothic/shadow_specter", 0.95, 0.06],
	"gargoyle": ["gothic/gargoyle_awakened", 0.85, 0.0],
	"monk": ["gothic/hooded_monk", 0.9, 0.0],
	"skull_pile": ["dungeon/skull_pile", 0.22, 0.0],
	"candelabra": ["gothic/iron_candelabra", 0.8, 0.0],
	"tomb": ["gothic/stone_tomb", 0.3, 0.0],
	"web": ["dungeon/spider_web", 0.45, -1.0],
	"chains": ["dungeon/hanging_chain", 0.9, -1.0],
	"knight": ["gothic/knight_templar", 0.95, 0.0],
	"spore": ["dungeon/glow_mushroom", 0.5, 0.0],
	"warden": ["gothic/bone_revenant", 1.5, 0.0],
	"queen": ["gothic/shadow_specter", 1.45, 0.08],
	"colossus": ["gothic/gargoyle_awakened", 1.5, 0.0],
	"abbot": ["gothic/fallen_angel", 1.5, 0.0],
	"key": ["gothic/silver_key", 0.3, 0.18],
	"shrine": ["gothic/stone_altar", 0.5, 0.0],
	"charge": ["dungeon/magic_crystal", 0.32, 0.04],
	"trap": ["dungeon/spike_trap", 0.22, 0.0],
}
## Weapon colours (the bolt, the pickup, the weapon in hand) and their HUD icons.
const WEAPON_COLORS := {"wand": Color("ffae2b"), "staff": Color("ff5a1e"), "crossbow": Color("e8e4d8"), "tome": Color("7fd8ff")}
const WEAPON_ICONS := {"wand": "🔮", "staff": "🔥", "crossbow": "🏹", "tome": "⚡"}
const BOSS_NAMES := {"warden": "The Bone Warden", "queen": "The Shadow Queen", "colossus": "The Stone Colossus", "abbot": "The Hollow Abbot"}
const CHAPTER_NAMES := ["The Ossuary", "The Drowned Catacombs", "The Root Caverns", "The Sunken Temple"]
const CHAPTER_SUBS := [
	"Floors 1-3 · the Bone Warden",
	"Floors 4-6 · the Shadow Queen",
	"Floors 7-9 · the Stone Colossus",
	"Floors 10-12 · the Hollow Abbot",
]
## The story, told on a card at the start of each chapter and at the end (original, 2026-12-12).
const STORY_INTRO := "For three hundred years the Wardens of Hollowmere kept the crypt under the old abbey shut. Last night its bell rang by itself, at midnight, from deep under the ground. By morning the graves stood open.\n\nYou are the last Warden. Take your grandmother's wand, go down, and find out who is ringing the bell."
const STORY_TEXT := [
	"The first halls are old brick and bone. The dead here are restless, not yet angry. Something big walks the lowest hall: the Bone Warden, the crypt's old guard, who now serves whoever rings the bell.",
	"Below the ossuary the catacombs are cold and wet. Shadows slip through the walls, and monks who vanished a hundred years ago still walk here, chanting. Their Shadow Queen waits at the bottom.",
	"The crypt gives way to raw rock, split by roots of something growing far below. Glowing spore caps burst when you pass. Fallen knights guard the way down, and a Stone Colossus guards the knights.",
	"At the bottom lies a temple older than the abbey, its sandstone halls lit by the bell's cold glow. The Hollow Abbot rings it: the founder of Hollowmere, who wanted to live forever and nearly did.",
]
const STORY_END := "The Abbot falls and the bell cracks in two. Up above, the graves close and the morning is quiet.\n\nThe Wardens of Hollowmere have kept their promise once more. The crypt still goes deeper, though: Endless is waiting."

const GARGOYLE_STONE := "gothic/gargoyle"   # a gargoyle before it wakes
## Classic = warm torchlight; Voodoo = cold violet light plus the old neon edges.
const TINT_CLASSIC := Color(1.0, 0.86, 0.68)
const TINT_VOODOO := Color(0.72, 0.58, 1.0)

const FLOOR_SHADER := """shader_type canvas_item;
uniform sampler2D floor_tex : filter_nearest, repeat_enable;
uniform sampler2D ceil_tex : filter_nearest, repeat_enable;
uniform vec2 view_size = vec2(720.0, 800.0);
uniform float horizon = 400.0;
uniform float proj = 560.0;
uniform float eye = 0.5;
uniform float up = 1.1;
uniform vec2 cam_pos;
uniform vec2 cam_dir = vec2(1.0, 0.0);
uniform vec2 cam_plane = vec2(0.0, 0.66);
uniform vec3 tint = vec3(1.0);
uniform float flash = 0.0;
uniform float fog = 8.0;
uniform vec2 exit_cell = vec2(-9.0);
uniform float time = 0.0;
void fragment() {
	vec2 px = UV * view_size;
	float dy = px.y - horizon;
	bool is_floor = dy > 0.0;
	float d = (is_floor ? eye : up) * proj / max(abs(dy), 0.5);
	float camx = 2.0 * px.x / view_size.x - 1.0;
	vec2 w = cam_pos + (cam_dir + cam_plane * camx) * d;
	vec3 c = is_floor ? texture(floor_tex, fract(w)).rgb : texture(ceil_tex, fract(w)).rgb * 0.7;
	float light = clamp(1.25 - d / fog, 0.04, 1.0) + flash * clamp(1.0 - d / 5.0, 0.0, 1.0);
	c *= tint * light;
	if (is_floor && floor(w) == exit_cell) {
		c = mix(c, vec3(0.45, 1.0, 0.25), 0.3 + 0.15 * sin(time * 4.0));
	}
	COLOR = vec4(c, 1.0);
}
"""

const LOOK_PATH := "user://crypt_crawler_look.json"
## Torch colours a subscriber can pick (looks only: all three are equally bright). Skull mode keeps its violet.
const TORCHES := [["Classic", TINT_CLASSIC], ["Emerald", Color(0.62, 1.0, 0.74)], ["Ice", Color(0.72, 0.9, 1.0)]]
var torch := 0                # ⚙ Options (subscribers)
var pad_room: MarginContainer
var plane_k := 1.0            # how much wider than a phone the view looks (a wide window sees more to the sides)
var info = null  # GameInfo; null on apps without it, so guard every use
var cloud: Node = null  # CloudSave: Story chapters reached follow the account
var home  # HomeKit
var engine
var started := false
var held: Dictionary = {}
var drag_turn: float = 0.0
var after: float = 0.0
var banner := ""
var flash_t: float = 0.0
var walk_t: float = 0.0
var zbuf: PackedFloat32Array = PackedFloat32Array()
var view_drag_index: int = -2
var skin := "classic"
var tint := TINT_CLASSIC
var proj: float = 500.0        # pixels for one wall unit at distance 1
var theme_i: int = -1
var wall_tex: Array = []       # this theme's three wall textures
var fog: float = 8.0
var step_t: float = 0.0
var big_map := false           # the Pad's map pill shows the map large
var floor_rect: ColorRect
var floor_mat: ShaderMaterial
var pause_btn: Button

var view: Control
var score_label: Label
var hud_label: Label
var end_dialog: Control
var weapon_btn: Button
var story_card: Control        # the story's own card over the view (play waits under it)
var story_title: Label
var story_body: Label
var story_then: Callable       # what Continue does
var toast := ""                # a short line over the view (sealed exit, new weapon...)
var toast_t: float = 0.0

func _ready() -> void:
	preload("res://scripts/games/crypt_crawler/crypt_crawler_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = CcEngine.new()
	engine.reset(1)
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		torch = clampi(int(look.get("torch", 0)), 0, TORCHES.size() - 1)
	zbuf.resize(COLS)
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("crypt_crawler", STORY_PATH, _cloud_score)
		add_child(cloud)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			held.clear()
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	pause_btn = Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	hud_label = Label.new()
	hud_label.custom_minimum_size = Vector2(170, 64)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hud_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", EXIT.lerp(Color.WHITE, 0.6))
	score_label.add_theme_color_override("font_outline_color", Color(EXIT, 0.45))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	# The weapon in hand and its charges; a tap swaps to the next one you carry.
	weapon_btn = Button.new()
	weapon_btn.custom_minimum_size = Vector2(150, 64)
	weapon_btn.add_theme_font_size_override("font_size", 22)
	weapon_btn.focus_mode = Control.FOCUS_NONE
	HomeKit.bare_button(weapon_btn, Color.WHITE)
	weapon_btn.pressed.connect(_switch_weapon)
	bar.add_child(weapon_btn)

	var vm := MarginContainer.new()
	vm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vm.add_theme_constant_override("margin_left", 8)
	vm.add_theme_constant_override("margin_right", 8)
	root.add_child(vm)
	var stage := Control.new()
	stage.clip_contents = true
	vm.add_child(stage)
	floor_rect = ColorRect.new()
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FLOOR_SHADER
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = sh
	floor_rect.material = floor_mat
	stage.add_child(floor_rect)
	floor_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = Control.new()
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixel-art walls and sprites
	view.draw.connect(_draw_view)
	view.gui_input.connect(_on_view_input)
	stage.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cm := MarginContainer.new()
	pad_room = cm
	cm.add_theme_constant_override("margin_bottom", 28)
	cm.add_theme_constant_override("margin_top", 4)
	cm.add_theme_constant_override("margin_left", 12)
	cm.add_theme_constant_override("margin_right", 12)
	root.add_child(cm)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 20)
	cm.add_child(controls)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	controls.add_child(pad)
	for spec in [["⟲", "tl"], ["▲", "fw"], ["⟳", "tr"], ["◀", "sl"], ["▼", "bk"], ["▶", "sr"]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(100, 88)
		b.add_theme_font_size_override("font_size", 40)
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("sfx", "")
		b.button_down.connect(_hold.bind(spec[1], true))
		b.button_up.connect(_hold.bind(spec[1], false))
		pad.add_child(b)
	var fire := Button.new()
	fire.text = "✴\n" + tr("Fire")
	fire.custom_minimum_size = Vector2(190, 184)
	fire.add_theme_font_size_override("font_size", 32)
	fire.focus_mode = Control.FOCUS_NONE
	fire.set_meta("sfx", "")
	HomeKit.style_button(fire, BOLT)
	fire.button_down.connect(_hold.bind("fire", true))
	fire.button_up.connect(_hold.bind("fire", false))
	controls.add_child(fire)

	if ResourceLoader.exists(PAD_PATH):
		controls.visible = false                    # the shared Pad draws the stick and the button
		resized.connect(_layout)
	_build_story_card()
	end_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _restart})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_find_over_buttons()
	_bare_dialog()
	if ResourceLoader.exists(PAD_PATH):
		_add_pad()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in DIFF_NAMES.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "diff",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S1 Corner Ghost; colours analogous torchlight amber/orange/red.
		"landing": "ghost",
		"landing_style": MenuStyles,
		"title_font": "res://games/crypt_crawler/title.ttf",
		"title_colors": [Color("ffc845"), Color("ff7a1e"), Color("d8321e")],
		"landing_colors": [Color("0c0806"), Color("241510")],
		"menu_color": Color("ff7a1e"),
		"retro": false,   # until 2026-12-24 true; both looks set their own light
		"help": HELP,
		"info": info,
		"play_look": "stone", "play_color": Color("8d86a8"),  # STANDARDS §9.8a
		"accent": WALL_X,
		"solo_heading": "Endless",
		# Owner 2026-12-12: a story with levels, checkpoints, weapons and bosses, before the endless descent.
		"play": [{"text": "📖  " + tr("Story"), "sub": "Silence the bell under the abbey", "action": _open_story, "card": true}],
		"subtitle": "Down into the crypts. Blast the dead, find the way out.",
		"logo": _draw_home_logo,
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_torch_options,
		# (until 2026-12-24: "helps": [{"text": "❤ Heal", "how": "Heals you to full health.", "action": _help_heal}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After your last fall, you get back up at the start of the floor (or its lit altar) with full health. Once a run. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	_layout()
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # beside the score, above the view
	add_child(drawer)

## Tall: the sticks sit under the view. Wide: the view fills the window and the sticks lie over its corners
## (until 2026-12-24 the room under it was kept there too, which left a letterbox slit).
func _layout() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	var wide := size.x > size.y
	pad_room.custom_minimum_size.y = 0.0 if wide else PAD_ROOM
	pad_room.add_theme_constant_override("margin_bottom", 8 if wide else 28)
	if story_card:
		var sm: MarginContainer = story_card.get_child(0)
		sm.add_theme_constant_override("margin_top", 28 if wide else 80)
		sm.add_theme_constant_override("margin_bottom", 24 if wide else 44)
		(sm.get_child(0) as BoxContainer).add_theme_constant_override("separation", 12 if wide else 28)

func _hold(key: String, on: bool) -> void:
	if on:
		held[key] = true
	else:
		held.erase(key)

## The shared Pad (scripts/common/pad/, docs/claude/pad.md). Older apps do not have it and keep the
## on-screen buttons below.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_LAYOUTS_PATH := "res://scripts/common/pad/pad_layouts.gd"
const PAD_ROOM := 285.0        # height kept free under the playfield for the Pad's stick + button
const LOOK_TURN := 1.25        # the look stick at full tilt turns this much faster than TURN
var touch_pad: Control = null
var pad_twin := false          # twin sticks (walk + look) with Fire between them, pause and map pills
var _pad_held := {"fw": false, "bk": false, "sl": false, "sr": false, "fire": false}

func _add_pad() -> void:
	touch_pad = load(PAD_PATH).new()
	# Apps whose Pad takes a game's own layout (custom_layout) get twin sticks; older ones keep
	# stick + A with turning by dragging the view.
	if "custom_layout" in touch_pad and ResourceLoader.exists(PAD_LAYOUTS_PATH):
		var Layouts = load(PAD_LAYOUTS_PATH)
		touch_pad.custom_layout = Layouts.variant("dual_stick", ["aim", "a", "b"], [
			{"type": "stick", "id": "aim", "side": "right", "off": [200, 190], "r": 130, "knob": 60},
			{"type": "button", "id": "a", "side": "center", "off": [0, 190], "r": 62},
		], "crypt_crawler")
		pad_twin = true
	else:
		touch_pad.layout_override = "stick_4"
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(touch_pad)
	if pad_twin:
		touch_pad.set_state("info", {"icon": "menu"})
		touch_pad.button_pressed.connect(_on_pad_button)
		pause_btn.visible = false          # the Pad's pause pill does it
	else:
		for part in ["b", "x", "y", "pause", "info"]:
			touch_pad.set_hidden(part, true)   # walk with the stick, fire with A, drag the view to turn
	touch_pad.set_state("a", {"glyph": "bolt", "sub": tr("Fire")})

func _on_pad_button(id: String) -> void:
	if not started:
		return
	match id:
		"pause":
			_on_pause()
		"info":
			big_map = not big_map
			view.queue_redraw()

## The stick walks (forward / back / strafe) and A fires, like the keys do; written only when it
## changes, so the keyboard still works. Turning is still a drag on the view (or Q / E).
func _pad_tick() -> void:
	if touch_pad == null:
		return
	touch_pad.visible = started and not end_dialog.visible and not story_card.visible
	if pad_twin:
		# Walking is read analog in _process; only Fire goes through `held`.
		var f: bool = touch_pad.is_down("a")
		if f != _pad_held.fire:
			_hold("fire", f)
		_pad_held.fire = f
		return
	var v: Vector2 = touch_pad.get_vector("move")
	var now := {"fw": v.y < -0.35, "bk": v.y > 0.35, "sl": v.x < -0.35, "sr": v.x > 0.35, "fire": touch_pad.is_down("a")}
	for k in now:
		if now[k] != _pad_held[k]:
			_hold(k, now[k])
	_pad_held = now

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var map := {KEY_W: "fw", KEY_UP: "fw", KEY_S: "bk", KEY_DOWN: "bk", KEY_A: "sl", KEY_D: "sr",
			KEY_LEFT: "tl", KEY_RIGHT: "tr", KEY_Q: "tl", KEY_E: "tr", KEY_SPACE: "fire"}
		if pad_twin and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			return   # the Pad already reads the arrows as its look stick
		if map.has(event.keycode):
			_hold(map[event.keycode], event.pressed)
		elif event.pressed and event.keycode in [KEY_TAB, KEY_X] and started:
			_switch_weapon()

## Dragging sideways on the 3D view turns; a tap on it fires.
func _on_view_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventScreenTouch:
		view_drag_index = event.index if event.pressed else -2
	elif event is InputEventScreenDrag:
		drag_turn += event.relative.x * DRAG_TURN
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and view_drag_index == -2:
		drag_turn += event.relative.x * DRAG_TURN

# ---------- game flow ----------

func _new_game(d: int) -> void:
	helped = false
	SaveUtil.delete(SAVE_PATH)
	engine.reset(d)
	_begin()

## Play Again / Restart: the same way down again (a story run restarts its chapter).
func _restart() -> void:
	if engine.mode == "story":
		_new_story(maxi(engine.chapter(), 0))
	else:
		_new_game(engine.diff)

## 📖 Story from `ch` (0-3), told first.
func _new_story(ch: int) -> void:
	helped = false
	SaveUtil.delete(SAVE_PATH)
	engine.reset(int(_story_progress().diff), -1, "story", ch)
	_begin()
	_tell_chapter()

# ---------- story ----------

static func _story_default() -> Dictionary:
	return {"unlocked": 1, "done": false, "diff": 1}

func _story_progress() -> Dictionary:
	var d = SaveUtil.read(STORY_PATH)
	var out := _story_default()
	if d is Dictionary:
		out.unlocked = clampi(int(d.get("unlocked", 1)), 1, CcEngine.CHAPTERS)
		out.done = bool(d.get("done", false))
		out.diff = clampi(int(d.get("diff", 1)), 0, DIFF_NAMES.size() - 1)
	return out

func _story_write(p: Dictionary) -> void:
	SaveUtil.write(STORY_PATH, p)
	if cloud:
		cloud.saved()

## [Dec-2026 audit] CloudSave: the Story copy with more chapters wins (finished beats unfinished).
## _story_progress() reads the file fresh, so a pulled copy needs no reload.
func _cloud_score(d: Dictionary) -> int:
	return int(d.get("unlocked", 1)) * 10 + (5 if bool(d.get("done", false)) else 0)

## The 📖 Story card on the Landing: the difficulty, then the chapters reached so far.
func _open_story() -> void:
	var parts: Array = home.card("📖 " + tr("Story"))
	var body: Control = parts[1]
	var p := _story_progress()
	body.add_child(HomeKit.label(tr("The Warden of Hollowmere goes down into the crypt to silence the bell. Each chapter: three floors, a shrine checkpoint on every floor, three lives and a boss at the bottom."), 18, Color(1, 1, 1, 0.75), true))
	body.add_child(home.choice_row(DIFF_NAMES, int(p.diff), _story_diff))   # §19f: words with an underline (three boxes until 2026-12-24)
	for i in CcEngine.CHAPTERS:
		var open: bool = i < int(p.unlocked)
		var b := Button.new()
		b.text = ("%d · " % (i + 1)) + tr(CHAPTER_NAMES[i]) + ("" if open else "  🔒")
		b.disabled = not open
		b.custom_minimum_size = Vector2(0, 72)
		b.add_theme_font_size_override("font_size", 24)
		HomeKit.bare_button(b, Color("ffc845"), i == int(p.unlocked) - 1)
		b.pressed.connect(_pick_chapter.bind(i, parts[0]))
		body.add_child(b)
		body.add_child(HomeKit.label(tr(CHAPTER_SUBS[i]), 16, Color(1, 1, 1, 0.6), true))
	if bool(p.done):
		body.add_child(HomeKit.label("✔ " + tr("Story complete!"), 20, EXIT, true))
	home.show_card(parts[0])

func _story_diff(i: int) -> void:
	var p := _story_progress()
	p.diff = i
	_story_write(p)

func _pick_chapter(i: int, c: Control) -> void:
	home.close_card(c)
	home.play_now(_new_story.bind(i))

func _build_story_card() -> void:
	story_card = ColorRect.new()
	(story_card as ColorRect).color = Color(0.02, 0.01, 0.0, 0.88)
	story_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	story_card.mouse_filter = Control.MOUSE_FILTER_STOP
	story_card.visible = false
	add_child(story_card)
	story_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 40)
	m.add_theme_constant_override("margin_top", 120)
	m.add_theme_constant_override("margin_bottom", 80)
	story_card.add_child(m)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 28)
	m.add_child(box)
	story_title = Label.new()
	story_title.add_theme_font_size_override("font_size", 40)
	story_title.add_theme_color_override("font_color", Color("ffc845"))
	story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ResourceLoader.exists("res://games/crypt_crawler/title.ttf"):
		story_title.add_theme_font_override("font", load("res://games/crypt_crawler/title.ttf"))
	box.add_child(story_title)
	story_body = Label.new()
	story_body.add_theme_font_size_override("font_size", 26)
	story_body.add_theme_color_override("font_color", Color(0.95, 0.9, 0.82))
	story_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_body.custom_minimum_size = Vector2(300, 0)
	# The text scrolls when it is long, so Continue is always on screen (until 2026-12-24 a wide window
	# with large text pushed the button below the edge).
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	story_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_body.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	scroll.add_child(story_body)
	var go := Button.new()
	go.name = "StoryGo"
	go.text = tr("Continue")
	go.custom_minimum_size = Vector2(320, 96)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.add_theme_font_size_override("font_size", 30)
	HomeKit.style_button(go, HomeKit.GO)
	go.pressed.connect(_close_story)
	box.add_child(go)

func _show_story(title: String, text: String, then: Callable = Callable()) -> void:
	held.clear()
	story_title.text = title
	story_body.text = text
	story_then = then
	move_child(story_card, -1)   # over the Pad and the dialogs
	story_card.visible = true

func _close_story() -> void:
	story_card.visible = false
	if story_then.is_valid():
		var f := story_then
		story_then = Callable()
		f.call()

## The card for the chapter just begun (the first one opens with the intro).
func _tell_chapter() -> void:
	var ch: int = engine.chapter()
	var title := tr("Chapter %d") % (ch + 1) + "\n" + tr(CHAPTER_NAMES[ch])
	var text := tr(STORY_TEXT[ch])
	if ch == 0:
		text = tr(STORY_INTRO) + "\n\n" + text
	_show_story(title, text)

## A chapter reached is a chapter you can start from on the 📖 Story card.
func _story_unlock(ch: int) -> void:
	var p := _story_progress()
	if ch + 1 > int(p.unlocked):
		p.unlocked = ch + 1
		_story_write(p)

func _story_victory() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var p := _story_progress()
	p.done = true
	p.unlocked = CcEngine.CHAPTERS
	_story_write(p)
	if info:
		info.add("Games played")
		info.add("Story completed")
		info.add("Chapters cleared")
		if not helped:   # a run with a Continue finishes the story, but sets no record
			info.high("Best score", engine.score)
			info.high("Best score (%s)" % DIFF_NAMES[engine.diff], engine.score)
	_show_story(tr("The bell is silent"), tr(STORY_END), _story_end_dialog)

func _story_end_dialog() -> void:
	var msg := tr("Story complete!") + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Kills: %d") % engine.kills
	if info:
		info.result("win")   # once per story run; it celebrates too
	end_dialog.get_meta("message_label").text = msg + _helped_note()
	_set_over_buttons()
	end_dialog.visible = true

func _switch_weapon() -> void:
	if not started:
		return
	var before: String = engine.weapon
	if engine.switch_weapon() != before:
		_sfx("tap")
		_flash_toast(tr(CcEngine.WEAPON_NAMES[engine.weapon]))
	_update_hud()

func _flash_toast(text: String, t: float = 1.6) -> void:
	toast = text
	toast_t = t

func _begin() -> void:
	started = true
	after = 0.0
	banner = ""
	big_map = false
	held.clear()
	tint = _tint()
	end_dialog.visible = false
	story_card.visible = false
	toast_t = 0.0
	_update_hud()
	_music("lively")

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Floor %d") % engine.level + "\n♥ %d" % engine.hp
	if engine.mode == "story":
		hud_label.text += "   ✚%d" % engine.lives
	hud_label.add_theme_color_override("font_color", HomeKit.WHITE if engine.hp > 30 else BRUTE)
	var a: int = engine.ammo()
	weapon_btn.text = WEAPON_ICONS[engine.weapon] + " " + ("∞" if a < 0 else str(a))
	# HomeKit.style_button(weapon_btn, WEAPON_COLORS[engine.weapon])   # off 2026-12-24 (§19f): the colour is on the words
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		weapon_btn.add_theme_color_override(key, WEAPON_COLORS[engine.weapon])

func _process(delta: float) -> void:
	_pad_tick()
	if not started or story_card.visible:
		return
	delta = minf(delta, 0.05)
	flash_t = maxf(0.0, flash_t - delta)
	toast_t = maxf(0.0, toast_t - delta)
	if after > 0.0:
		after -= delta
		if after <= 0.0:
			var was_dead: bool = engine.state == "dead"
			engine.next()
			banner = ""
			if engine.state == "over":
				_game_over()
				return
			if engine.state == "victory":
				_story_victory()
				return
			if was_dead and engine.state == "play":
				_flash_toast(tr("Back at the shrine. Lives left: %d") % engine.lives, 2.4)
			elif engine.state == "play" and engine.chapter_start():
				_story_unlock(engine.chapter())
				if info:
					info.add("Chapters cleared")
				_tell_chapter()
			elif engine.state == "play" and engine.boss != null:
				_flash_toast(tr(BOSS_NAMES[engine.boss.kind]) + " " + tr("waits by the exit"), 2.6)
			if info and engine.state == "play" and engine.mode == "endless" and not helped:
				info.high("Deepest floor", engine.level)
			_update_hud()
		view.queue_redraw()
		return
	var fwd := (1.0 if held.has("fw") else 0.0) - (1.0 if held.has("bk") else 0.0)
	var strafe := (1.0 if held.has("sr") else 0.0) - (1.0 if held.has("sl") else 0.0)
	var turn := ((1.0 if held.has("tr") else 0.0) - (1.0 if held.has("tl") else 0.0)) * CcEngine.TURN * delta + drag_turn
	drag_turn = 0.0
	if pad_twin and touch_pad:
		var mv: Vector2 = touch_pad.get_vector("move")
		if mv.length() > 0.15:
			fwd = -mv.y
			strafe = mv.x
		var look: float = touch_pad.get_vector("aim").x
		turn += signf(look) * pow(absf(look), 1.6) * CcEngine.TURN * LOOK_TURN * delta   # gentle near the middle for aiming
	if fwd != 0.0 or strafe != 0.0:
		walk_t += delta
		step_t += delta * clampf(Vector2(fwd, strafe).length(), 0.3, 1.0)
		if step_t >= STEP_EVERY:
			step_t = 0.0
			_snd("rpg/footstep", -14.0)
	var ev: Array = engine.step(delta, fwd, strafe, turn, held.has("fire"))
	for e in ev:
		match e:
			"fire":
				flash_t = 0.12
				_snd("scifi/laser_retro", -6.0)
			"hit_monster":
				_snd("impact/soft_medium")
			"kill":
				_snd("scifi/explosion_crunch", -8.0)
				if info:
					info.add("Monsters destroyed")
			"hurt":
				_snd("impact/punch_medium")
				_buzz()
			"health":
				_snd("reward/powerup", -4.0)
			"gem":
				_snd("reward/coin_short")
				if info:
					info.add("Soul gems")
			"wake":
				_snd("impact/mining", -2.0)
			"summon":
				_snd("scifi/force_field", -8.0)
			"exit":
				_snd("rpg/door_open")
				banner = tr("Way out! Floor %d cleared") % engine.level
				after = PAUSE_AFTER
				if info:
					info.add("Floors cleared")
					if engine.mode == "story":
						info.high("Story floor", engine.level)
			"dead":
				_snd("jingles/lose_failed", -4.0)
				banner = tr("The crypt claims you…")
				after = PAUSE_AFTER
			"block":
				_snd("impact/metal_light", -4.0)
			"burst":
				_snd("impact/soft_heavy", -2.0)
			"weapon":
				_snd("reward/powerup", -2.0)
				_flash_toast(tr("New weapon: %s") % tr(CcEngine.WEAPON_NAMES[engine.weapon]), 2.4)
			"charge":
				_snd("reward/coin_plingy", -4.0)
			"empty":
				_flash_toast(tr("Out of charges: back to the wand"))
			"key":
				_snd("reward/coin_plingy")
				_flash_toast(tr("The silver key! The exit is open."), 2.2)
			"checkpoint":
				_snd("reward/accomplished", -4.0)
				_flash_toast(tr("Shrine lit: you will come back here"), 2.2)
			"sealed":
				_snd("impact/wood_heavy", -4.0)
				_flash_toast(tr("Sealed. Find the silver key.") if engine.sealed == "key" else tr("Sealed until the guardian falls."), 2.2)
			"boss_down":
				_snd("jingles/win_victory", -4.0)
				_flash_toast(tr("The guardian falls! The exit is open."), 2.6)
				if info:
					info.add("Bosses defeated")
			"trap":
				_snd("impact/metal_heavy", -6.0)
	if not ev.is_empty():
		_update_hud()
	view.queue_redraw()

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("You fell on floor %d.") % engine.level + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Kills: %d") % engine.kills
	if engine.mode == "story":
		msg += "\n" + tr("Play Again starts chapter %d again.") % (engine.chapter() + 1)
	msg += _helped_note()
	if info and not helped:   # a run with a Continue never reaches a record: counted at its first end
		info.add("Games played")
		if engine.mode == "endless":
			info.high("Deepest floor", engine.level)
		info.high("Best score (%s)" % DIFF_NAMES[engine.diff], engine.score)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	_set_over_buttons()
	end_dialog.visible = true

# ---------- result card + Continue (the kit's help) ----------

var helped := false          # this round used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

func _over_box() -> Node:
	return end_dialog.get_meta("message_label").get_parent()

## Result card (§19f): only the first button keeps its box; the rest, and anything the app adds later, is bare text.
func _bare_dialog() -> void:
	_bare_dialog_buttons()
	_over_box().child_entered_tree.connect(_on_dialog_child)

func _on_dialog_child(_c: Node) -> void:
	_bare_dialog_buttons.call_deferred()

func _bare_dialog_buttons() -> void:
	var first := true
	for c in _over_box().get_children():
		if c is Button:
			if not first and not c.has_meta("cc_bare"):
				c.set_meta("cc_bare", true)
				HomeKit.bare_button(c, Color.WHITE)
			first = false

func _find_over_buttons() -> void:
	var box := _over_box()
	var bs: Array = box.get_children().filter(func(c): return c is Button)
	over_main = bs[0]
	over_second = bs[1]
	help_out = HomeKit.label("", 24, Color(0.85, 0.9, 1.0), true)
	help_out.custom_minimum_size = Vector2(320, 0)
	help_out.mouse_filter = Control.MOUSE_FILTER_STOP
	help_out.visible = false
	help_out.gui_input.connect(_on_help_out_input)
	box.add_child(help_out)
	box.move_child(help_out, over_main.get_index())

func _on_help_out_input(ev: InputEvent) -> void:
	home._help_offer_input(ev)

func _helped_note() -> String:
	return "\n" + tr("Record counted before the Continue.") if helped else ""

func _may_continue() -> bool:
	return not helped and engine.state == "over"

func _can_continue() -> bool:
	return _may_continue() and HomeKit.helps_left(home._game_id()) > 0

func _set_over_buttons() -> void:
	help_out.visible = false
	var n: int = HomeKit.helps_left(home._game_id())
	over_main.text = tr("Continue").to_upper() + "  ❤ %d" % n if _can_continue() else tr("Play Again")
	over_second.text = tr("Play Again") if _can_continue() else tr("❤ Continue")
	over_second.visible = _may_continue()
	over_second.modulate.a = 1.0 if _can_continue() else 0.65

func _on_over_main() -> void:
	if _can_continue():
		home.try_help(_help_continue)
	else:
		_restart()

func _on_over_second() -> void:
	if _can_continue():
		_restart()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	end_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score   # room for the lines above
	over_second.visible = false
	end_dialog.visible = true

## Back up with full health, from the floor's start or its lit altar. Once a run.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	_begin()
	_sfx("powerup")
	_save_game()
	return true

# ---------- looks ----------

func _tint() -> Color:
	if skin == "voodoo":
		return TINT_VOODOO
	return TORCHES[torch][1] if HomeKit.full_access() else TINT_CLASSIC

func _relight() -> void:
	tint = _tint()
	view.queue_redraw()

func _add_torch_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Torchlight"))
	var names: Array = []
	for i in TORCHES.size():
		names.append(TORCHES[i][0] if sub or i == 0 else "★ " + tr(TORCHES[i][0]))
	body.add_child(home.choice_row(names, torch if sub else 0, _on_torch))

func _on_torch(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_torch.bind(i))
		return
	torch = i
	SaveUtil.write(LOOK_PATH, {"torch": i})
	_relight()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game.bind(1))

func review_over() -> void:
	engine.score = 2100
	engine.state = "over"
	_game_over()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- the 3D view ----------

func _draw_view() -> void:
	var c := view
	var s := view.size
	if s.x < 10:
		return
	var horizon := s.y * 0.5 + sin(walk_t * 9.0) * 3.0
	# Wide: the walls keep a normal height and you see further to the sides (up to about 100 degrees).
	proj = minf(s.x / (2.0 * CcEngine.FOV_PLANE), maxf(s.y * 0.85, s.x / 2.4)) if s.x > s.y else s.x / (2.0 * CcEngine.FOV_PLANE)
	plane_k = s.x / (2.0 * proj * CcEngine.FOV_PLANE)
	_use_theme()
	var flash := flash_t / 0.12 * 0.35
	_feed_floor(s, horizon, flash)
	if skin == "voodoo":
		# Faint neon bands over the floor and ceiling, as the crypt looked before it had stone.
		var phase := fmod(walk_t * 2.6, 1.0)
		for i in 8:
			var d := 1.0 + i - phase
			var y := horizon + proj * EYE / d
			c.draw_line(Vector2(0, y), Vector2(s.x, y), Color(WALL_X, 0.16 / (1.0 + i * 0.4)), 1.5)
			c.draw_line(Vector2(0, horizon - proj * UP / d), Vector2(s.x, horizon - proj * UP / d), Color(WALL_Y, 0.08 / (1.0 + i * 0.4)), 1.0)
	# Walls, one ray per column.
	var dir: Vector2 = engine.dir()
	var pl: Vector2 = engine.plane() * plane_k
	var cw := s.x / COLS
	var tops := PackedVector2Array()
	var bots := PackedVector2Array()
	var prev: Dictionary = {}
	var seg_col := WALL_X
	var seg_d := 1.0
	for i in COLS:
		var camx := 2.0 * (i + 0.5) / COLS - 1.0
		var hit: Dictionary = engine.cast(engine.pos, dir + pl * camx, 40.0)
		var dist: float = hit.dist
		zbuf[i] = dist
		var top := horizon - proj * UP / dist
		var bot := horizon + proj * EYE / dist
		var col: Color = WALL_X if hit.side == 0 else WALL_Y
		var x0 := i * cw
		var tex: Texture2D = _wall_for(hit.cell)
		if tex:
			var tw := tex.get_width()
			var tx := clampi(int(hit.u * tw), 0, tw - 1)
			var shade := _light(dist, flash) * (1.0 if hit.side == 0 else 0.78)
			var m := Color(tint.r * shade, tint.g * shade, tint.b * shade)
			if skin == "voodoo":
				m = m.lerp(Color(col.r * shade, col.g * shade, col.b * shade), 0.35)
			c.draw_texture_rect_region(tex, Rect2(x0, top, cw + 0.6, bot - top), Rect2(tx, 0, 1, tex.get_height()), m)
		else:
			var fade := clampf(1.15 - dist / 11.0, 0.08, 1.0)
			c.draw_rect(Rect2(x0, top, cw + 0.6, bot - top), Color(0.02, 0.012, 0.045).lerp(col.darkened(0.62), 0.55 * fade + 0.1))
		if skin != "voodoo":
			prev = hit
			continue   # Classic: plain stone, no neon edges
		var new_face: bool = prev.is_empty() or prev.cell != hit.cell or prev.side != hit.side
		if new_face and not prev.is_empty():
			# A corner: close the run of edges, and stand a glowing post on the nearer face.
			_flush_edges(c, tops, bots, seg_col, seg_d)
			var px := x0
			var nearer: float = minf(prev.dist, dist)
			HomeKit.glow_line(c, Vector2(px, horizon - proj * UP / nearer), Vector2(px, horizon + proj * EYE / nearer), Color(col, clampf(1.15 - nearer / 11.0, 0.08, 1.0)), 1.5)
			tops = PackedVector2Array()
			bots = PackedVector2Array()
		if tops.is_empty():
			tops.append(Vector2(x0, top))
			bots.append(Vector2(x0, bot))
		tops.append(Vector2(x0 + cw, top))
		bots.append(Vector2(x0 + cw, bot))
		seg_col = col
		seg_d = dist
		prev = hit
	if skin == "voodoo":
		_flush_edges(c, tops, bots, seg_col, seg_d)
	_draw_sprites(c, s, horizon, dir, pl, cw)
	_draw_wand(c, s)
	if engine.hurt_t > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.0, 0.2, engine.hurt_t * 0.8))
	_draw_minimap(c, s)
	_draw_status(c, s)
	if banner != "":
		HomeKit.glow_text(c, Vector2(s.x / 2.0, s.y * 0.3), banner, int(clampf(s.x / 18.0, 22, 40)), EXIT if engine.state == "won" else SKULL)

## Torchlight: full near you, fading into the dark (the floor shader uses the same curve).
func _light(d: float, flash: float = 0.0) -> float:
	return clampf(1.25 - d / fog, 0.04, 1.0) + flash * clampf(1.0 - d / 5.0, 0.0, 1.0)

## Load this floor's stone (every two floors a new one).
func _use_theme() -> void:
	var t: int = engine.theme_index(THEMES.size())
	if t == theme_i:
		return
	theme_i = t
	var th: Array = THEMES[t]
	wall_tex = [SpriteLib.texture(th[0]), SpriteLib.texture(th[1]), SpriteLib.texture(th[2])]
	fog = float(th[5])
	if floor_mat:
		floor_mat.set_shader_parameter("floor_tex", SpriteLib.texture(th[3]))
		floor_mat.set_shader_parameter("ceil_tex", SpriteLib.texture(th[4]))

## Which wall picture a cell shows: mostly the plain one, some variants, a rare banner.
func _wall_for(cell: Vector2i) -> Texture2D:
	if wall_tex.is_empty():
		return null
	var h := absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ (engine.level * 83492791)) % 23
	if h == 0:
		return wall_tex[2]
	return wall_tex[1] if h < 6 else wall_tex[0]

func _feed_floor(s: Vector2, horizon: float, flash: float) -> void:
	if floor_mat == null:
		return
	floor_mat.set_shader_parameter("view_size", s)
	floor_mat.set_shader_parameter("horizon", horizon)
	floor_mat.set_shader_parameter("proj", proj)
	floor_mat.set_shader_parameter("eye", EYE)
	floor_mat.set_shader_parameter("up", UP)
	floor_mat.set_shader_parameter("cam_pos", engine.pos)
	floor_mat.set_shader_parameter("cam_dir", engine.dir())
	floor_mat.set_shader_parameter("cam_plane", engine.plane() * plane_k)
	floor_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	floor_mat.set_shader_parameter("flash", flash)
	floor_mat.set_shader_parameter("fog", fog)
	floor_mat.set_shader_parameter("exit_cell", Vector2(engine.exit_cell))
	floor_mat.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)

## The Home kit calls this with the player's look (Options): Classic = torch-lit stone,
## Voodoo = violet light with the neon edges.
func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	tint = _tint()
	if view:
		view.queue_redraw()

func _flush_edges(c: CanvasItem, tops: PackedVector2Array, bots: PackedVector2Array, col: Color, dist: float) -> void:
	if tops.size() < 2:
		return
	var a := clampf(1.15 - dist / 11.0, 0.08, 1.0)
	HomeKit.glow_polyline(c, tops, Color(col, a), 1.8)
	HomeKit.glow_polyline(c, bots, Color(col, a), 1.8)

## Monsters, items, bolts and the exit, far to near, hidden behind walls.
func _draw_sprites(c: CanvasItem, s: Vector2, horizon: float, dir: Vector2, pl: Vector2, cw: float) -> void:
	var list: Array = []
	for m in engine.monsters:
		list.append({"pos": m.pos, "kind": m.kind, "m": m})
	for it in engine.items:
		list.append({"pos": it.pos, "kind": it.kind, "w": it.get("w", ""), "lit": it.get("lit", false)})
	for b in engine.bolts:
		list.append({"pos": b.pos, "kind": "bolt"})
	for d in engine.decor:
		list.append({"pos": d.pos, "kind": d.kind})
	for tr_ in engine.traps:
		list.append({"pos": Vector2(tr_.cell) + Vector2(0.5, 0.5), "kind": "trap", "up": engine.trap_up(tr_)})
	list.append({"pos": Vector2(engine.exit_cell) + Vector2(0.5, 0.5), "kind": "exit"})
	var inv := 1.0 / (pl.x * dir.y - dir.x * pl.y)
	for e in list:
		var rel: Vector2 = e.pos - engine.pos
		e.tx = inv * (dir.y * rel.x - dir.x * rel.y)
		e.ty = inv * (-pl.y * rel.x + pl.x * rel.y)
	list.sort_custom(func(a, b): return a.ty > b.ty)
	var t := Time.get_ticks_msec() / 1000.0
	for e in list:
		var depth: float = e.ty
		if depth < 0.15:
			continue
		var sx: float = s.x / 2.0 * (1.0 + e.tx / depth)
		var sz: float = proj / depth
		var col_i := int(sx / cw)
		var visible := false
		for k in [col_i - 2, col_i, col_i + 2]:
			if k >= 0 and k < COLS and zbuf[k] > depth:
				visible = true
		if not visible:
			continue
		var fade := clampf(1.2 - depth / 12.0, 0.15, 1.0)
		if SPRITES.has(e.kind):
			_draw_sprite(c, e, sx, horizon, depth, cw, t)
			continue
		match e.kind:
			"weapon":
				_draw_weapon_pickup(c, Vector2(sx, horizon + sz * (0.26 + sin(t * 2.5) * 0.03)), sz * 0.11, str(e.w), fade)
			"skull", "wraith", "brute":
				_draw_monster(c, Vector2(sx, horizon), sz, e.m, fade)
			"health":
				var p := Vector2(sx, horizon + sz * 0.32)
				var r := sz * 0.09
				HomeKit.glow_line(c, p - Vector2(r, 0), p + Vector2(r, 0), Color(EXIT, fade), maxf(2.0, r * 0.5))
				HomeKit.glow_line(c, p - Vector2(0, r), p + Vector2(0, r), Color(EXIT, fade), maxf(2.0, r * 0.5))
			"gem":
				var p := Vector2(sx, horizon + sz * (0.22 + sin(t * 3.0 + sx) * 0.03))
				var r := sz * 0.08
				var pts := PackedVector2Array([p + Vector2(0, -r * 1.3), p + Vector2(r, 0), p + Vector2(0, r * 1.3), p + Vector2(-r, 0)])
				c.draw_colored_polygon(pts, Color(BOLT, 0.3 * fade))
				HomeKit.glow_polyline(c, pts, Color(BOLT, fade), 1.6, true)
			"bolt":
				var p := Vector2(sx, horizon)
				c.draw_circle(p, sz * 0.06, Color(1, 1, 1, fade))
				HomeKit.glow_circle(c, p, sz * 0.08, Color(BOLT, fade), 2.0, 0.4)
			"exit":
				var p := Vector2(sx, horizon + sz * 0.05)
				for k in 3:
					var rr := sz * (0.18 + 0.07 * k + 0.02 * sin(t * 4.0 + k))
					c.draw_arc(p, rr, t * (1.5 + k) , t * (1.5 + k) + TAU * 0.75, 32, Color(EXIT, fade * (1.0 - k * 0.25)), maxf(1.5, sz * 0.012), true)
				c.draw_circle(p, sz * 0.12, Color(EXIT, 0.15 * fade))

## A pixel-art monster or prop standing in the crypt, cut column by column where walls are nearer.
func _draw_sprite(c: CanvasItem, e: Dictionary, sx: float, horizon: float, depth: float, cw: float, t: float) -> void:
	var spec: Array = SPRITES[e.kind]
	var m = e.get("m")
	var id: String = spec[0]
	var height: float = spec[1]
	var lift: float = spec[2]
	var squash := 1.0
	var mod := tint * _light(depth)
	mod.a = 1.0   # light dims the colour, never the opacity
	match e.kind:
		"shrine":
			mod = mod * (1.6 if e.get("lit", false) else 0.8)
			if e.get("lit", false):
				mod = mod.lerp(Color(1.6, 1.4, 0.8), 0.3)
		"key", "charge":
			mod = mod * 1.6   # small and precious: make them catch the eye
			lift += sin(t * 3.0) * 0.03
		"trap":
			if not e.get("up", false):
				height *= 0.35   # spikes down: only the plate shows
				mod = mod.darkened(0.3)
	if m != null:
		if CcEngine.MONSTERS[e.kind].get("boss", false):
			mod = mod * 1.25 + Color(0.15, 0.1, 0.1, 0.0)   # bosses stand out in the dark
		match e.kind:
			"knight":
				mod = mod * Color(0.75, 0.6, 0.65)   # a fallen knight: dulled armour
				lift += absf(sin(m.bob * 1.4)) * 0.02 if m.awake else 0.0
			"spore":
				var pulse := 0.5 + 0.5 * sin(m.bob * 2.0)
				mod = mod * (1.4 + pulse * 0.8)
				squash = 0.92 + pulse * 0.1
			"colossus":
				if not m.awake:
					id = GARGOYLE_STONE
					mod = mod.darkened(0.15)
			"queen":
				lift += sin(m.bob) * 0.05
				mod = Color(1.9, 1.3, 2.4, 0.85)
			"warden", "abbot":
				lift += absf(sin(m.bob * 1.2)) * 0.03
			"gargoyle":
				if not m.awake:
					id = GARGOYLE_STONE
					mod = mod.darkened(0.15)
			"bat":
				lift += sin(m.bob * 1.7) * 0.06
				squash = 0.75 + 0.25 * absf(sin(m.bob * 4.0))   # wing beats
				mod = mod * 1.35
			"skeleton", "monk":
				lift += absf(sin(m.bob * 1.4)) * 0.025 if m.awake else 0.0
			"specter":
				lift += sin(m.bob) * 0.04
				mod = Color(1.6, 1.3, 2.2, 0.8)   # its own cold light: a shadow on dark stone would vanish
			"rat":
				mod = mod * 1.35
		if m.hurt > 0.0:
			mod = Color(4, 4, 4, mod.a)   # a white flash where the wand hits
	var tex: Texture2D = SpriteLib.texture(id)
	if tex == null:
		return
	var hpx: float = height * proj / depth
	var wpx: float = hpx * tex.get_width() / tex.get_height() * squash
	var bottom: float
	if lift < 0.0:
		bottom = horizon - UP * proj / depth + hpx   # hangs from the ceiling
	else:
		bottom = horizon + (EYE - lift) * proj / depth
	var x0 := sx - wpx / 2.0
	var c0 := maxi(0, int(floorf(x0 / cw)))
	var c1 := mini(COLS - 1, int(floorf((x0 + wpx) / cw)))
	var run := -1
	for col in range(c0, c1 + 2):
		var vis := col <= c1 and zbuf[col] > depth
		if vis and run < 0:
			run = col
		elif not vis and run >= 0:
			var a := maxf(x0, run * cw)
			var b := minf(x0 + wpx, col * cw)
			if b > a:
				var tw := float(tex.get_width())
				var src := Rect2((a - x0) / wpx * tw, 0, (b - a) / wpx * tw, tex.get_height())
				c.draw_texture_rect_region(tex, Rect2(a, bottom - hpx, b - a, hpx), src, mod)
			run = -1

func _draw_monster(c: CanvasItem, base: Vector2, sz: float, m: Dictionary, fade: float) -> void:
	var col: Color = SKULL if m.kind == "skull" else (WRAITH if m.kind == "wraith" else BRUTE)
	if m.hurt > 0.0:
		col = Color.WHITE
	col = Color(col, fade)
	var w := maxf(1.5, sz * 0.012)
	match m.kind:
		"skull":
			var p := base + Vector2(0, sin(m.bob) * sz * 0.05 - sz * 0.02)
			var r := sz * 0.13
			c.draw_circle(p, r, Color(col.darkened(0.7), 0.6 * fade))
			HomeKit.glow_circle(c, p, r, col, w)
			for sd in [-1, 1]:
				c.draw_circle(p + Vector2(sd * r * 0.4, -r * 0.05), r * 0.24, Color(0, 0, 0, 0.9))
				c.draw_circle(p + Vector2(sd * r * 0.4, -r * 0.05), r * 0.09, Color(1, 0.3, 0.4, fade))
			var jaw := PackedVector2Array([p + Vector2(-r * 0.55, r * 0.6), p + Vector2(-r * 0.45, r * 1.15), p + Vector2(r * 0.45, r * 1.15), p + Vector2(r * 0.55, r * 0.6)])
			HomeKit.glow_polyline(c, jaw, col, w)
			for k in 4:
				var x := -r * 0.3 + k * r * 0.2
				c.draw_line(p + Vector2(x, r * 0.75), p + Vector2(x, r * 1.1), col, w * 0.7)
		"wraith":
			var p := base + Vector2(0, sin(m.bob) * sz * 0.04 - sz * 0.05)
			var r := sz * 0.15
			var pts := PackedVector2Array()
			for k in 9:
				var a := PI + PI * k / 8.0
				pts.append(p + Vector2(cos(a) * r, sin(a) * r))
			for k in 7:
				var x := r - k * (2.0 * r / 6.0)
				pts.append(p + Vector2(x, r * 1.9 + sin(m.bob * 2.0 + k * 1.3) * r * 0.18 * (1 if k % 2 == 0 else -1)))
			c.draw_colored_polygon(pts, Color(col.darkened(0.6), 0.45 * fade))
			HomeKit.glow_polyline(c, pts, col, w, true)
			for sd in [-1, 1]:
				c.draw_circle(p + Vector2(sd * r * 0.35, r * 0.1), r * 0.13, Color(1, 1, 1, fade))
		"brute":
			var p := base + Vector2(0, sz * 0.02)
			var r := sz * 0.2
			var body := PackedVector2Array([p + Vector2(-r, -r * 0.6), p + Vector2(r, -r * 0.6), p + Vector2(r * 0.8, r * 1.7), p + Vector2(-r * 0.8, r * 1.7)])
			c.draw_colored_polygon(body, Color(col.darkened(0.7), 0.6 * fade))
			HomeKit.glow_polyline(c, body, col, w, true)
			var head := p + Vector2(0, -r * 1.0)
			HomeKit.glow_circle(c, head, r * 0.5, col, w)
			for sd in [-1, 1]:
				HomeKit.glow_polyline(c, PackedVector2Array([head + Vector2(sd * r * 0.4, -r * 0.3), head + Vector2(sd * r * 0.9, -r * 0.95), head + Vector2(sd * r * 0.55, -r * 0.15)]), col, w)
				c.draw_circle(head + Vector2(sd * r * 0.18, 0), r * 0.09, Color(1, 0.8, 0.2, fade))

func _draw_wand(c: CanvasItem, s: Vector2) -> void:
	var bob := Vector2(sin(walk_t * 5.0) * 8.0, absf(cos(walk_t * 5.0)) * 6.0)
	var kick := flash_t * 160.0
	var base := Vector2(s.x * 0.62, s.y + 10.0) + bob + Vector2(0, kick * 0.3)
	var tip := Vector2(s.x * 0.53, s.y * 0.76) + bob + Vector2(0, kick * 0.2)
	var wcol: Color = WEAPON_COLORS[engine.weapon]
	match engine.weapon:
		"staff":
			# A long staff with an ember in a claw.
			HomeKit.glow_line(c, base + Vector2(20, 0), tip + Vector2(0, -20), Color("8a5a2b"), 9.0)
			HomeKit.glow_circle(c, tip + Vector2(0, -26), 18.0, wcol, 3.0, 0.5)
		"crossbow":
			var mid := tip + Vector2(0, 30)
			HomeKit.glow_line(c, base, mid, Color("b8a888"), 10.0)
			HomeKit.glow_line(c, mid + Vector2(-70, 18), mid + Vector2(0, -6), wcol, 4.0)
			HomeKit.glow_line(c, mid + Vector2(70, 18), mid + Vector2(0, -6), wcol, 4.0)
			c.draw_line(mid + Vector2(-70, 18), mid + Vector2(70, 18), Color(1, 1, 1, 0.6), 1.5)
		"tome":
			var r := Rect2(tip + Vector2(-46, -10), Vector2(92, 66))
			c.draw_rect(r, Color("2b2350"))
			c.draw_rect(r, wcol, false, 3.0)
			HomeKit.glow_line(c, r.position + Vector2(46, 4), r.position + Vector2(46, 62), Color(wcol, 0.6), 2.0)
			HomeKit.glow_polyline(c, PackedVector2Array([tip + Vector2(6, -34), tip + Vector2(-6, -20), tip + Vector2(6, -18), tip + Vector2(-4, -2)]), wcol, 2.5)
		_:
			HomeKit.glow_line(c, base, tip, HomeKit.PURPLE, 6.0)
			HomeKit.glow_circle(c, tip, 14.0, BOLT if flash_t > 0.0 else HomeKit.PURPLE, 2.0, 0.3)
			for sd in [-1, 1]:
				c.draw_line(tip + Vector2(sd * 5, -2), tip + Vector2(sd * 5 + 3 * sd, 2), HomeKit.WHITE, 1.5)
	if flash_t > 0.0:
		var mid := Vector2(s.x / 2.0, s.y / 2.0)
		if engine.weapon == "staff":
			for k in [-1, 0, 1]:
				HomeKit.glow_line(c, tip + Vector2(0, -26), mid + Vector2(k * s.x * 0.18, 0), wcol, 3.0)
		else:
			HomeKit.glow_line(c, tip, mid, wcol, 3.0 if engine.weapon != "crossbow" else 2.0)
		c.draw_circle(mid, 10.0, Color(1, 1, 1, 0.8))
	# Crosshair.
	var m := Vector2(s.x / 2.0, s.y / 2.0)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c.draw_line(m + d * 6.0, m + d * 14.0, Color(1, 1, 1, 0.55), 2.0)

## A weapon lying in the crypt: a glowing rune ring with the weapon's shape inside.
func _draw_weapon_pickup(c: CanvasItem, p: Vector2, r: float, w: String, fade: float) -> void:
	var col := Color(WEAPON_COLORS.get(w, BOLT), fade)
	c.draw_circle(p, r * 1.3, Color(col, 0.18 * fade))
	HomeKit.glow_circle(c, p, r * 1.3, col, maxf(1.5, r * 0.1), 0.4)
	match w:
		"staff":
			HomeKit.glow_line(c, p + Vector2(-r * 0.6, r * 0.8), p + Vector2(r * 0.4, -r * 0.6), col, maxf(2.0, r * 0.14))
			c.draw_circle(p + Vector2(r * 0.45, -r * 0.7), r * 0.25, col)
		"crossbow":
			HomeKit.glow_line(c, p + Vector2(0, r * 0.8), p + Vector2(0, -r * 0.6), col, maxf(2.0, r * 0.14))
			HomeKit.glow_polyline(c, PackedVector2Array([p + Vector2(-r * 0.8, 0), p + Vector2(0, -r * 0.5), p + Vector2(r * 0.8, 0)]), col, maxf(2.0, r * 0.12))
		"tome":
			c.draw_rect(Rect2(p - Vector2(r * 0.6, r * 0.45), Vector2(r * 1.2, r * 0.9)), Color(col, 0.6 * fade))
			HomeKit.glow_polyline(c, PackedVector2Array([p + Vector2(r * 0.1, -r * 0.4), p + Vector2(-r * 0.15, 0), p + Vector2(r * 0.15, 0), p + Vector2(-r * 0.1, r * 0.4)]), Color(1, 1, 1, fade), maxf(1.5, r * 0.1))

## Boss health bar, the key you are looking for, and the short messages.
func _draw_status(c: CanvasItem, s: Vector2) -> void:
	var font := get_theme_default_font()
	if engine.boss != null and engine.boss.awake:
		var w := s.x * 0.6
		var r := Rect2(Vector2((s.x - w) / 2.0, s.y * 0.08), Vector2(w, 16))
		c.draw_rect(r.grow(3), Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(r.position, Vector2(w * clampf(float(engine.boss.hp) / engine.boss_max, 0, 1), r.size.y)), Color("d8321e"))
		c.draw_rect(r, Color("ffc845"), false, 2.0)
		var bname := tr(BOSS_NAMES.get(engine.boss.kind, ""))
		c.draw_string(font, Vector2(0, r.position.y - 8), bname, HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, Color("ffc845"))
	if engine.sealed == "key":
		# Bottom-left of the map: the key still to find.
		var tex: Texture2D = SpriteLib.texture("gothic/silver_key")
		if tex:
			var map_w := minf(s.x * 0.3, 190.0)
			if not big_map:
				c.draw_texture_rect(tex, Rect2(Vector2(14 + map_w, 14), Vector2(24, 42)), false, Color(1, 1, 1, 0.45 + 0.35 * sin(Time.get_ticks_msec() / 300.0)))
	if toast_t > 0.0 and toast != "":
		var a := clampf(toast_t / 0.4, 0.0, 1.0)
		var y := s.y * 0.66
		c.draw_rect(Rect2(Vector2(0, y - 30), Vector2(s.x, 44)), Color(0, 0, 0, 0.5 * a))
		c.draw_string(font, Vector2(0, y), toast, HORIZONTAL_ALIGNMENT_CENTER, s.x, 24, Color(1, 0.95, 0.8, a))

func _draw_minimap(c: CanvasItem, s: Vector2) -> void:
	var n: int = engine.size
	var cell := minf(s.x * 0.3, 190.0) / n
	var o := Vector2(10, 10)
	if big_map:
		cell = minf(s.x, s.y) * 0.9 / n
		o = (s - Vector2(n, n) * cell) / 2.0
	c.draw_rect(Rect2(o, Vector2(n, n) * cell), Color(0, 0, 0, 0.55))
	c.draw_rect(Rect2(o, Vector2(n, n) * cell), Color(WALL_X, 0.35), false, 1.5)
	for y in n:
		for x in n:
			if engine.seen[y * n + x] == 0:
				continue
			var r := Rect2(o + Vector2(x, y) * cell, Vector2(cell, cell))
			if engine.is_wall(x, y):
				c.draw_rect(r, Color(WALL_X, 0.55))
			elif Vector2i(x, y) == engine.exit_cell:
				c.draw_rect(r, EXIT)
			else:
				c.draw_rect(r, Color(1, 1, 1, 0.06))
	for it in engine.items:
		if it.kind in ["shrine", "key"] and engine.seen[int(it.pos.y) * n + int(it.pos.x)] == 1:
			var col: Color = Color("ffc845") if it.kind == "shrine" else Color(0.85, 0.9, 1.0)
			c.draw_rect(Rect2(o + (it.pos as Vector2) * cell - Vector2(cell, cell) * 0.35, Vector2(cell, cell) * 0.7), col)
	var p: Vector2 = o + engine.pos * cell
	c.draw_circle(p, maxf(2.5, cell * 0.45), WRAITH)
	c.draw_line(p, p + engine.dir() * cell * 2.0, WRAITH, 2.0)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var o := s / 2.0
	var k := minf(s.y / 160.0, 1.4)
	# A corridor in perspective with a skull at the end.
	var near := Vector2(150, 75) * k
	var far := Vector2(40, 20) * k
	for sd in [-1.0, 1.0]:
		HomeKit.glow_line(c, o + Vector2(sd * near.x, -near.y), o + Vector2(sd * far.x, -far.y), WALL_X, 2.0)
		HomeKit.glow_line(c, o + Vector2(sd * near.x, near.y), o + Vector2(sd * far.x, far.y), WALL_X, 2.0)
		HomeKit.glow_line(c, o + Vector2(sd * far.x, -far.y), o + Vector2(sd * far.x, far.y), WALL_Y, 2.0)
		for t in [0.35, 0.65]:
			var a := (o + Vector2(sd * near.x, -near.y)).lerp(o + Vector2(sd * far.x, -far.y), t)
			var b := (o + Vector2(sd * near.x, near.y)).lerp(o + Vector2(sd * far.x, far.y), t)
			HomeKit.glow_line(c, a, b, Color(WALL_Y, 0.7), 1.4)
	HomeKit.glow_line(c, o + Vector2(-far.x, -far.y), o + Vector2(far.x, -far.y), WALL_Y, 1.6)
	HomeKit.glow_line(c, o + Vector2(-far.x, far.y), o + Vector2(far.x, far.y), WALL_Y, 1.6)
	_draw_monster(c, o + Vector2(0, -6 * k), 150.0 * k, {"kind": "skull", "hurt": 0.0, "bob": 0.0}, 1.0)

# ---------- pause / save ----------

func _on_pause() -> void:
	held.clear()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Floor, score, health and kills; Resume starts that floor afresh.
func _save_game() -> void:
	if not started or engine.state == "over":
		return
	if engine.state == "dead":   # left while falling: the fall counts (an older save used to undo it)
		after = 0.0
		banner = ""
		engine.next()
		if engine.state == "over":
			_game_over()
			return
	var lvl: int = engine.level + (1 if engine.state == "won" else 0)
	SaveUtil.write(SAVE_PATH, {"level": lvl, "score": engine.score, "hp": engine.hp, "kills": engine.kills, "diff": engine.diff,
		"mode": engine.mode, "lives": engine.lives, "owned": engine.owned, "weapon": engine.weapon, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var pre := ("📖 " + tr("Story") + "   ·   ") if str(d.get("mode", "")) == "story" else ""
	return pre + tr("Floor %d") % int(d.get("level", 1)) + "   ·   " + tr("Score: %d") % int(d.get("score", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_new_game(1)
		return
	var story: bool = str(d.get("mode", "")) == "story"
	engine.reset(int(d.get("diff", 1)), -1, "story" if story else "endless")
	engine.level = maxi(1, int(d.get("level", 1)))
	if story:
		engine.level = mini(engine.level, CcEngine.STORY.size())
	helped = bool(d.get("helped", false))
	engine.score = int(d.get("score", 0))
	engine.kills = int(d.get("kills", 0))
	var ow = d.get("owned", null)
	if ow is Dictionary:
		engine.owned = {"wand": -1}
		for w in ow:
			if CcEngine.WEAPONS.has(w) and w != "wand":
				engine.owned[w] = int(ow[w])
		var cur := str(d.get("weapon", "wand"))
		engine.weapon = cur if engine.owned.has(cur) and int(engine.owned[cur]) != 0 else "wand"
	engine.lives = clampi(int(d.get("lives", engine.lives)), 1, CcEngine.STORY_LIVES) if story else 1
	engine.new_level()
	engine.hp = clampi(int(d.get("hp", 100)), 1, CcEngine.MAX_HP)
	_begin()
	if story and engine.chapter_start() and engine.level == 1 and engine.score == 0:
		_tell_chapter()

func _buzz() -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(40)

## Recorded sounds from the shared library (docs/claude/sfx-library.md).
func _snd(id: String, volume_db: float = 0.0) -> void:
	SoundLib.play(self, id, volume_db)

## Music from the shared Music autoload; older apps have none.
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)


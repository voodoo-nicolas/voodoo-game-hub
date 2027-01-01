extends Control

## Rust Pilot (id techwars; called TechWars until 2026-12-30, owner's choice of name): you sit inside a suit of armor as tall as a house and fight the machines of a dead world.
## Fifty missions in five places with a boss on every fifth, Survival, online battles for 2 to 4 pilots, and a Shop where
## XP buys guns, parts, modules and paint; feats (_data.gd FEATS) give what is not sold.
## Rules: techwars_engine.gd (pure logic) on techwars_map.gd (the battlefield); online: techwars_battle.gd on top of it. 3D: _world.gd (with _look shaders, _build
## houses, _robot, _fx smoke and fire), everything made in code. The visor: _hud.gd. Lists: _data.gd. What is kept:
## _progress.gd. Sounds: _sound.gd. This script owns the flow (load, fight, end), the controls, saving and the kit.
## Controls: the shared Pad (stick walks; A right gun, B left arm, X dash, Y jump and jets), dragging anywhere, also from
## a gun button, looks round. PC: WASD, mouse, both mouse buttons, Shift dash, Space jets. Gamepad: sticks, triggers,
## bumpers dash, A jump.
## Menus: carousel standard, flagship tier (techwars_carousel.gd, games/techwars/MENU_MAP.md).
## Landing layout: a picture of the game itself (tools/shot_techwars_world.gd "poster"), the buttons low on the right.
## Made 2026-12-30 (owner: "a game where you're inside a mechanical robotic armor ... post apocalyptic world"; the same day:
## a longer campaign with a boss every few levels, online play, a shop paid in XP, upgrades unlocked by feats).

const E = preload("res://scripts/games/techwars/techwars_engine.gd")
const Battle = preload("res://scripts/games/techwars/techwars_battle.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const World = preload("res://scripts/games/techwars/techwars_world.gd")
const Robot = preload("res://scripts/games/techwars/techwars_robot.gd")
const Hud = preload("res://scripts/games/techwars/techwars_hud.gd")
const Entry = preload("res://scripts/games/techwars/techwars_entry.gd")
const Result = preload("res://scripts/games/techwars/techwars_result.gd")
const Progress = preload("res://scripts/games/techwars/techwars_progress.gd")
const Carousel = preload("res://scripts/games/techwars/techwars_carousel.gd")
const Story = preload("res://scripts/games/techwars/techwars_story.gd")
const StoryCard = preload("res://scripts/games/techwars/techwars_story_card.gd")
const Songs = preload("res://scripts/games/techwars/techwars_songs.gd")
const Sound = preload("res://scripts/games/techwars/techwars_sound.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/techwars/home_kit.gd")
const SoundLib = preload("res://scripts/games/techwars/sound_lib.gd")
const HELP := preload("res://scripts/games/techwars/techwars_help.gd")
## Not preloaded: older apps may not have them.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const ACH_PATH := "res://scripts/common/achievements.gd"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_LAYOUTS_PATH := "res://scripts/common/pad/pad_layouts.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
const ONLINE_TABLE_PATH := "res://scripts/common/online_table.gd"
const SAVE_PATH := "user://techwars_save.json"
const PREFS_PATH := "user://techwars_prefs.json"

const AMBER := Color("ffb347")
const BONE := Color("eef3f2")
const RED := Color("ff4a36")
const LOOK_SPEEDS := [0.6, 1.0, 1.6]
const TIPS := [
	"Shoot the glowing eye: a head hit hurts almost twice as much.",
	"A robot that loses its right arm cannot shoot any more.",
	"Dash into small robots. Twenty tons win every argument.",
	"Too hot? Let the guns rest: the bar on the right shows the heat.",
	"Your shield comes back when nothing has hit you for a few seconds.",
	"Big robots stamp on the ground. Jump over the wave.",
	"Every objective you finish mends a third of your armor.",
	"The big ones carry a reactor on their back.",
	"A red line means a beam is coming. Dash to the side.",
	"Some parts are never sold. The Shop tells you which feat brings them.",
]
const ONLINE_MAX := 4
const NET := -2                  # mission number of an online battle

var info = null
var home
var cloud: Node = null
var progress
var songs
var glass: ShaderMaterial        # over the picture: night vision, a drone's camera
var prefs := {"look": 1, "auto": true, "pic": 0, "taught": {}, "net_zone": 0, "equal": true}
var skin := "classic"

var engine
var world
var view: SubViewport
var box: SubViewportContainer
var hud
var result
var story                        # the card a chapter is told on
var pad = null
var entry                        # choosing the way into the city
var phase := ""                  # "" menus / load / choose / fight / end
var mission := 0                 # -1 = Survival, -2 = an online battle
var zone := 0                    # of a Survival run
var load_k := 0.0
var load_tip := ""
var load_title := ""
var load_zone := 0
var _load_from = null
var _load_step := 0
var _warm := 0
var _waves: Array = []
var _end_wait := 0.0
var _slow := 0.0                 # real seconds of slow motion left
var _tap := {}
var _was := {}
var _look := -2                  # finger that looks round (-1 the mouse, -2 none)
var _mouse := false              # a real mouse has moved
var _caught := false
var _held := [false, false]      # mouse buttons
var _loops := {}                 # flame, beam, jets -> [player, seconds it goes on]
var _alarm_t := 0.0
var _said := {}
var _last_wave := -1
var _check = null                # the fight as it was when the last objective began: a lost mission goes on from there
var _drags: Node
# online
var tbl = null
var my_seat := 0
const FIELD := 6                 # raise it whenever techwars_map.gd makes another city out of the same number
var net_state := {}              # what the host put on the table: {r, z, eq, n}
var net_paint := {}              # seat -> paint id
var _alone := 0.0

func _ready() -> void:
	preload("res://scripts/games/techwars/techwars_i18n.gd").install(self)
	Orientation.lock_landscape()
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		for k in prefs:
			if d.has(k):
				prefs[k] = d[k]
	prefs.look = clampi(int(prefs.look), 0, 2)
	prefs.pic = clampi(int(prefs.pic), 0, 3)
	prefs.net_zone = clampi(int(prefs.net_zone), 0, Data.ZONES.size() - 1)
	prefs.equal = bool(prefs.equal)
	if not prefs.taught is Dictionary:
		prefs.taught = {}
	progress = Progress.new()
	songs = Songs.new(self)
	_build_ui()
	songs.start("techno")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		_catch_mouse(false)

func save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, prefs)

func save_progress() -> void:
	progress.save()
	if cloud:
		cloud.saved()

func _on_cloud_progress() -> void:
	progress.reload()
	if home:
		home.refresh()

## Night vision and the drones' cameras: a colour over the finished picture (nothing is drawn twice).
const GLASS := """
shader_type canvas_item;
uniform float nv;
uniform float cam;
uniform float jam;
uniform float lost;
float n2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float line = floor(uv.y * 240.0);
	uv.x += (n2(vec2(line, floor(TIME * 24.0))) - 0.5) * (0.05 * lost + 0.008 * jam);
	vec3 c = texture(TEXTURE, uv).rgb;
	float g = n2(floor(UV * vec2(640.0, 360.0)) + floor(fract(TIME) * 30.0) * 7.0);
	float l = dot(c, vec3(0.30, 0.56, 0.14));
	vec2 q = UV * 2.0 - 1.0;
	float rim = dot(q, q);
	vec3 green = mix(vec3(0.01, 0.05, 0.02), vec3(0.45, 1.0, 0.50), pow(clamp(l, 0.0, 1.0), 0.8)) * (1.0 + 0.25 * step(0.92, l));
	green *= (0.86 + 0.24 * g) * (1.0 - 0.32 * rim) * (0.94 + 0.06 * step(0.5, fract(UV.y * 180.0)));
	c = mix(c, green, nv);
	vec3 tape = mix(vec3(l), c, 0.45) * vec3(1.06, 1.0, 0.86) * (0.90 + 0.10 * step(0.5, fract(UV.y * 180.0))) + (g - 0.5) * 0.09;
	c = mix(c, tape * (1.0 - 0.30 * rim), cam);
	c = mix(c, vec3(g), max(jam * 0.10, lost * 0.7));
	COLOR = vec4(c, 1.0);
}
"""

# ================================================================ building

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme(AMBER)
	var bg := ColorRect.new()
	bg.color = Color("0b0d0f")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = SubViewportContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	view = SubViewport.new()
	view.own_world_3d = true
	view.handle_input_locally = false
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	box.add_child(view)
	world = World.new()
	view.add_child(world)
	world.pilot_paint = _paint_of
	box.visible = false
	glass = ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = GLASS
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(PAD_PATH):
		_add_pad()
	entry = Entry.new()
	entry.game = self
	add_child(entry)
	entry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result = Result.new()
	result.game = self
	result.visible = false
	add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	story = StoryCard.new()
	story.game = self
	resized.connect(_fit_view)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("techwars", Progress.PATH, Progress.score, _on_cloud_progress, Progress.merge)
		add_child(cloud)
	if ResourceLoader.exists(ONLINE_TABLE_PATH):
		tbl = load(ONLINE_TABLE_PATH).new("techwars", HELP.TITLE, _online_state)
		tbl.process_mode = Node.PROCESS_MODE_ALWAYS   # the kit pauses the tree under Home and the pause menu
		tbl.started.connect(_on_table_started)
		tbl.remote_state.connect(_on_remote_state)
		tbl.remote_event.connect(_on_remote_event)
	var cfg := {
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,   # STANDARDS §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"pause_top": _song_panel,
		"thread": Callable(Carousel, "thread"),
		"title_colors": [BONE, AMBER],
		"landing_colors": [Color("0b0d0f"), Color("3a2a1a")],
		"menu_color": AMBER,
		"help": HELP,
		"info": info,
		"play_look": "chevrons", "play_color": Color("ffb02e"),  # STANDARDS §9.8a
		"accent": AMBER,
		"subtitle": "Twenty tons of armor. One pilot. You.",
		"logo": _draw_home_logo,
		"modes": [{"text": "🤖  Campaign", "action": start_mission.bind(-2)}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _restart,
		"options": _options,
		"options_controls": _options_controls,
		"own_songs": true,                             # the visor names the song and techwars_songs.gd picks the next
		"daily_helps": true,
		"helps": [{"text": "🔧 Repair Kit", "how": "Gives back 60% of your armor, the whole shield, and cools the guns.", "action": _help_repair}],
		"board": "Best score",
		"board_note": "The most points from one mission or one Survival run.",
	}
	if tbl != null:
		cfg["online"] = tbl
	home = HomeKit.new(cfg)
	if tbl != null:
		add_child(tbl)
	add_child(home)
	if info:
		add_child(info)
	add_child(story)                               # over the menus too: chapters can be read again from the Campaign screen
	story.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if Engine.has_meta("techwars_open"):            # from the end of a fight straight to the Shop
		var to := str(Engine.get_meta("techwars_open"))
		Engine.remove_meta("techwars_open")
		home.call_deferred("go_screen", to)

func _add_pad() -> void:
	for id in ["pad_drone", "pad_nv"]:              # our two extra buttons: the Pad asks for an action of that name
		if not InputMap.has_action(id):
			InputMap.add_action(id)
	pad = load(PAD_PATH).new()
	if "custom_layout" in pad and ResourceLoader.exists(PAD_LAYOUTS_PATH):
		pad.custom_layout = load(PAD_LAYOUTS_PATH).variant("stick_4", ["pause", "info", "a"], [
			{"type": "pill", "id": "pause", "side": "left", "off": [92, 52], "top": true, "w": 100, "h": 60, "icon": "pause"},
			{"type": "button", "id": "a", "side": "right", "off": [170, 160], "r": 74},
			{"type": "button", "id": "b", "side": "right", "off": [330, 118], "r": 58},
			{"type": "button", "id": "y", "side": "right", "off": [118, 318], "r": 54},
			{"type": "button", "id": "x", "side": "right", "off": [290, 268], "r": 50},
			{"type": "button", "id": "drone", "side": "right", "off": [320, 392], "r": 42},
			{"type": "button", "id": "nv", "side": "right", "off": [230, 392], "r": 40}], "techwars")
	else:
		pad.default_layout = "stick_4"
		pad.allowed_layouts = ["stick_4"]
	if "joy_map" in pad:
		pad.joy_map = {"fire": "a", "lt": "b", "a": "y", "y": "drone", "b": "x", "x": "nv", "lb": "drone", "rb": "x"}
	add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if pad.has_method("set_hidden") and not ("custom_layout" in pad):
		pad.set_hidden("info", true)
	pad.visible = false
	for k in ["a", "b", "x", "y", "drone", "nv"]:
		pad.set_state(k, {"draw": _draw_key.bind(k)})
	_drags = Drags.new()
	_drags.game = self
	add_child(_drags)

## Sees every drag before the Pad does: a thumb that holds a gun button aims with the same finger.
class Drags extends Node:
	var game

	func _input(e: InputEvent) -> void:
		if e is InputEventScreenDrag and game.phase == "fight" and game.pad != null and game.pad.visible and "_pointers" in game.pad:
			if str(game.pad._pointers.get(e.index, "")) in ["a", "b", "x", "y", "drone", "nv"]:
				game.look_drag(e.relative)

## What a button does, as a picture (clear, although the Pad itself is nearly see-through).
func _draw_key(c: CanvasItem, o: Vector2, r: float, a: float, k: String) -> void:
	if a <= 0.01 or engine == null:
		return
	var w := Color(1, 1, 1, 0.9)
	var word := ""
	var m := o + Vector2(0, -r * 0.14)
	match k:
		"drone":
			word = tr("Drone")
			if engine.drone_wait > 0.0 and engine.wasp == null and engine.over_t <= 0.0:
				w.a = 0.3
			for s in [-1.0, 1.0]:                            # a body and four blades
				c.draw_line(m + Vector2(0, 0), m + Vector2(0.32 * s, -0.16) * r, w, r * 0.08)
				c.draw_line(m + Vector2(0.10 * s, -0.24) * r, m + Vector2(0.54 * s, -0.24) * r, w, r * 0.07)
			c.draw_line(m + Vector2(-0.13, 0.05) * r, m + Vector2(0.13, 0.05) * r, AMBER * Color(1, 1, 1, w.a), r * 0.24)
		"nv":
			if not engine.night and not engine.nv:
				return
			word = tr("Night")
			for s in [-1.0, 1.0]:                            # a pair of glasses
				c.draw_arc(m + Vector2(0.21 * s, 0) * r, r * 0.17, 0, TAU, 14, Color("55f09a") if engine.nv else w, r * 0.08)
		"a":
			word = tr("Fire")
			if engine.melted:
				w.a = 0.3
			for i in 3:
				c.draw_line(m + Vector2(-0.36, -0.2 + i * 0.2) * r, m + Vector2(0.10 + 0.14 * (i % 2), -0.2 + i * 0.2) * r, w, r * 0.09)
				c.draw_line(m + Vector2(0.24 + 0.10 * (i % 2), -0.2 + i * 0.2) * r, m + Vector2(0.42, -0.2 + i * 0.2) * r, AMBER * Color(1, 1, 1, w.a), r * 0.06)
		"b":
			word = tr({"missiles": "Missiles", "flamer": "Flames", "beam": "Beam", "mortar": "Mortar", "swarm": "Missiles", "doomsday": "Mortar"}.get(engine.arms[1].id, "Missiles"))
			if engine.melted or engine.wait[1] > 0.0:
				w.a = 0.3
			c.draw_line(m + Vector2(-0.30, 0.22) * r, m + Vector2(0.16, -0.14) * r, w, r * 0.20)
			c.draw_line(m + Vector2(0.16, -0.14) * r, m + Vector2(0.34, -0.28) * r, RED * Color(1, 1, 1, w.a), r * 0.13)
		"x":
			word = tr("Dash")
			if engine.energy < E.DASH_COST * 0.6:
				w.a = 0.3
			for i in 2:
				var x := (i - 0.5) * r * 0.36
				c.draw_polyline(PackedVector2Array([m + Vector2(x - r * 0.14, -r * 0.24), m + Vector2(x + r * 0.12, 0), m + Vector2(x - r * 0.14, r * 0.24)]), w, r * 0.10)
		"y":
			word = tr("Jets")
			for i in 2:
				var y := (i - 0.5) * r * 0.32
				c.draw_polyline(PackedVector2Array([m + Vector2(-r * 0.26, y + r * 0.12), m + Vector2(0, y - r * 0.12), m + Vector2(r * 0.26, y + r * 0.12)]), w, r * 0.10)
	var f := get_theme_default_font()
	var fs := maxi(12, int(r * 0.34))
	while fs > 12 and f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 1.7:
		fs -= 1
	c.draw_string_outline(f, o + Vector2(-r * 1.2, r * 0.62), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.4, fs, 6, Color(0, 0, 0, 0.7 * w.a))
	c.draw_string(f, o + Vector2(-r * 1.2, r * 0.62), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.4, fs, w)

func _draw_home_logo(c: Control) -> void:
	Carousel.Art.cog(c, c.size / 2.0, 40.0, AMBER, 0.0)

var _pics := {}                  # kept: a picture let go right after drawing shows grey

func zone_picture(z: int) -> Texture2D:
	var p := "res://games/techwars/zone%d.webp" % z
	if not _pics.has(z):
		_pics[z] = load(p) if ResourceLoader.exists(p) else null
	return _pics[z]

func quality() -> int:
	return World.best_quality() if int(prefs.pic) == 0 else int(prefs.pic) - 1

## Picture on "Auto": when the pictures of a fight take too long, each is drawn a little less finely, down to 0.76 of
## the dots across; when there is time to spare it comes back. Looked at every 3 s, so it never flickers.
var _fine := 1.0
var _ease := 1.0
var _took: Array[float] = []
func _breathe(dt: float) -> void:
	_took.append(dt)
	var sum := 0.0
	for t in _took:
		sum += t
	if sum < 3.0:
		return
	_took.sort()
	var mid: float = _took[_took.size() / 2]               # the middle one: a single hitch says nothing
	_took.clear()
	if int(prefs.pic) != 0:
		return
	var to := _ease
	if mid > 0.036:
		to = maxf(0.76, _ease - 0.08)
	elif mid < 0.022:
		to = minf(1.0, _ease + 0.08)
	if not is_equal_approx(to, _ease):
		_ease = to
		view.scaling_3d_scale = _fine * _ease

func _fit_view() -> void:
	var q := quality()
	# the picture in real dots of the screen (weak chips: of the smaller canvas), laid over the canvas by scaling the box
	var px := Vector2(DisplayServer.window_get_size()) if q > 0 else size
	if px.x < 64.0 or px.y < 64.0 or size.x < 64.0:
		return
	px = Vector2(px.y * size.x / size.y, px.y)      # the shape of the canvas, whatever the window's edges are
	view.size = Vector2i(px.round())
	box.scale = size / Vector2(view.size)
	world.spot_k = box.scale
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_fine = World.fine(Vector2(view.size), q)
	view.scaling_3d_scale = _fine * _ease
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	var gpu := RenderingServer.get_video_adapter_name()
	# MSAA loses the Vulkan device on older Adreno drivers (see mini_golf_3d_game.gd)
	view.msaa_3d = Viewport.MSAA_2X if q > 1 and not ("Adreno" in gpu and gpu.to_int() < 700) else Viewport.MSAA_DISABLED

# ================================================================ starting a fight

## i: which mission; -2 = the next one that is not won yet.
func start_mission(i: int = -2) -> void:
	mission = clampi(progress.next_mission() if i == -2 else i, 0, Data.MISSIONS.size() - 1)
	SaveUtil.delete(SAVE_PATH)
	_check = null
	if not prefs.taught.has("story"):                 # the prologue, once
		prefs.taught["story"] = true
		save_prefs()
		phase = "story"
		result.visible = false
		box.visible = false
		story.open(0, 0, _begin.bind(null))
		return
	_begin(null)

## The chapters so far, from the Campaign screen: opens at the newest.
func read_story() -> void:
	var n: int = Story.open_count(progress)
	story.open(n - 1, n, Callable())

func start_survival(z: int) -> void:
	mission = -1
	zone = clampi(z, 0, Data.ZONES.size() - 1)
	SaveUtil.delete(SAVE_PATH)
	_check = null
	_begin(null)

func _begin(saved) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS if mission == NET else Node.PROCESS_MODE_INHERIT    # nobody can stop an online battle
	_load_from = saved
	_load_step = 0
	_warm = 0
	load_k = 0.0
	load_tip = tr(TIPS[randi() % TIPS.size()])
	load_title = tr(Data.MISSIONS[mission].name) if mission >= 0 else (tr("Online battle") if mission == NET else tr("Survival"))
	load_zone = int(Data.MISSIONS[mission].z) if mission >= 0 else zone
	_waves = Sound.ALL.duplicate()
	phase = "load"
	_untold = 0
	crate_chip = ""
	_lost = 0.0
	box.material = null
	engine = null
	result.visible = false
	entry.visible = false
	box.visible = false
	hud.reset()

func _load() -> void:
	_load_step += 1
	if _load_step == 1:
		return                                   # the loading picture first
	if _load_step == 2:
		var e: E = E.new() if mission != NET else Battle.new()
		if mission == NET:
			e.begin_battle(zone, int(net_state.r), my_seat, int(net_state.n), [str(progress.data.arm_r), str(progress.data.arm_l)], progress.kit(), bool(net_state.eq))
		elif _load_from == null or not e.from_dict(_fresh(_load_from)):
			_load_from = null
			var k: Dictionary = progress.kit()
			k["crate"] = mission >= 0 and not progress.has_crate(mission)
			e.begin(mission, zone, int(progress.data.level), randi() % 100000, [str(progress.data.arm_r), str(progress.data.arm_l)], k)
		engine = e
		mission = e.mission
		zone = e.zone
		_fit_view()
		world.green = maxf(0.08, Story.green(progress, e.zone)) if mission != NET else 0.4
		world.build(e, skin, quality(), Data.paint(str(progress.data.paint)))
		load_k = 0.05
		return
	if _warm > 0:                                # the picture runs behind the loading screen a moment: no stutter later
		_warm -= 1
		world.sync(0.016)
		if _warm == 0:
			if engine.sneaky and engine.entry < 0:      # it begins outside the wall: which way in?
				phase = "choose"
				world.show_entries(true)
				entry.open()
			else:
				_enter()
		return
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 24:
		if not _waves.is_empty():
			Sound.wave(_waves.pop_back())
		elif not world.build_step():
			_warm = 8
			box.visible = true
			view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			break
	load_k = 0.05 + 0.35 * (1.0 - _waves.size() / float(Sound.ALL.size())) + 0.6 * world.progress()

## Going on from a checkpoint: whole armor, and what you carry and own now.
func _fresh(d: Dictionary) -> Dictionary:
	if not d.get("again", false):
		return d
	var x := d.duplicate(true)
	x.erase("again")
	x.arms = [str(progress.data.arm_r), str(progress.data.arm_l)]
	x.kit = progress.kit()
	x.hp = 99999.0
	x.shield = 99999.0
	x.energy = 100.0
	x.heat = 0.0
	return x

func on_entry(i: int) -> void:
	entry.visible = false
	world.show_entries(false)
	engine.enter(i)
	world.sync(0.016)
	_enter()

func sound_tap() -> void:
	var s := get_node_or_null("/root/Sfx")
	if s != null and s.has_method("play"):
		s.play("tap")

func _enter() -> void:
	phase = "fight"
	_tap.clear()
	_held = [false, false]
	_end_wait = 0.0
	_slow = 0.0
	_said.clear()
	_last_wave = engine.wave
	_look = -2
	hud.start(_load_from != null)
	Sound.put(self, "boot", -6.0, 0.0, 1.0)
	if mission >= 0 and engine.stage > 0:
		_say_goal()
	elif mission >= 0:
		hud.radio(tr(Data.MISSIONS[mission].brief))
		_told = false
	elif mission == NET:
		hud.radio(tr("First to %d, or most when the clock runs out. Good luck, pilot.") % Battle.GOAL)
	else:
		hud.radio(tr("No plan, no backup. Stay on your feet as long as you can."))
	songs.next(2.0)
	if info and info.has_method("level_start"):
		info.level_start("m" + Data.key(mission) if mission >= 0 else ("online" if mission == NET else "survival"))

# ================================================================ every frame

func _process(dt: float) -> void:
	songs.tick(dt)
	if songs.fresh and phase == "fight" and hud.boot > 3.0:
		songs.fresh = false
		hud.now_song(songs.nice(songs.title))
	if phase == "" or home == null or home.is_home_visible():
		_show_pad(false)
		_catch_mouse(false)
		_hush()
		return
	dt = minf(dt, 0.1)
	var real := dt
	match phase:
		"load":
			_load()
		"fight":
			if _slow > 0.0:
				_slow -= dt
				dt *= 0.28
			_breathe(real)
			if mission == NET:
				_net_before(real)
			_controls(dt, real)
			var n := ceili(dt / 0.034)               # the rules take small steps, however slow the picture is
			for i in n:
				var list: Array = engine.step(dt / n)
				world.show_events(list)
				_events(list)
			if mission == NET:
				_net_send()
			world.sync(dt)
			_voices(dt)
			_hints()
			_look_through(real)
			if engine.over:
				_end_wait += real
				if _end_wait > 3.0:
					_finish()
		"choose":
			world.sync(dt)
		"end":
			if mission == NET:                          # the last word goes on for whoever missed it
				engine.move = Vector2.ZERO
				engine.trigger = [false, false]
				world.show_events(engine.step(dt))
				_net_send()
			world.sync(dt)
			_hush()
	_show_pad(phase == "fight" and not engine.over and not (mission == NET and get_tree().paused))
	if pad != null and pad.visible and Engine.get_process_frames() % 6 == 0:
		pad.queue_redraw()
	_catch_mouse(_mouse and phase == "fight" and not get_tree().paused)
	hud.tick(real)

var _lost := 0.0

func _look_through(dt: float) -> void:
	_lost = maxf(0.0, _lost - dt * 2.2)
	var fly := 1.0 if engine.wasp != null else (1.0 if world._over > 0.4 else 0.0)
	var on: bool = world.nv > 0.01 or fly > 0.0 or _lost > 0.0 or engine.jammed
	box.material = glass if on else null
	if on:
		glass.set_shader_parameter("nv", world.nv)
		glass.set_shader_parameter("cam", fly)
		glass.set_shader_parameter("lost", _lost)
		glass.set_shader_parameter("jam", 1.0 if engine.jammed and fly == 0.0 else 0.0)

func _show_pad(on: bool) -> void:
	if pad == null:
		return
	if pad.visible and not on and pad.has_method("release_all"):
		pad.release_all()
	pad.visible = on                               # it reads a gamepad and the keys too; only fingers need to see it
	if pad.has_method("set_hidden"):
		pad.set_hidden("nv", engine == null or not engine.night)
	pad.modulate.a = 1.0 if DisplayServer.is_touchscreen_available() and not _gamepad() or show_pad else 0.0

# ---------------------------------------------------------------- controls

func _gamepad() -> bool:
	return pad != null and pad.has_method("gamepad_active") and pad.gamepad_active()

func _touch() -> bool:
	return DisplayServer.is_touchscreen_available() and not _mouse and not _gamepad()

func _down(k: String) -> bool:
	return pad != null and pad.visible and pad.is_down(k)

## True once per press of a Pad button (or its key, or a gamepad's).
func _pressed(k: String) -> bool:
	var on := _down(k)
	var hit: bool = on and not bool(_was.get(k, false))
	_was[k] = on
	if _tap.has(k):
		_tap.erase(k)
		hit = true
	return hit

func _controls(dt: float, real: float) -> void:
	var e = engine
	if demo and hud.boot > 1.2 and not e.over:
		_pilot(dt)
		return
	if hud.boot < 1.2 or e.over or e.hp <= 0.0 or mission == NET and get_tree().paused:      # still waking up, down, or in the pause menu
		e.move = Vector2.ZERO
		e.trigger = [false, false]
		e.jump = false
		_tap.clear()
		if _pressed("pause"):
			_on_pause()
		return
	var v := Vector2.ZERO
	if pad != null and pad.visible:
		v = pad.get_vector("move")
	var walk := Vector2(v.x, -v.y)
	var keys := Vector2(_key_on(KEY_D) - _key_on(KEY_A), _key_on(KEY_W) - _key_on(KEY_S))
	if keys != Vector2.ZERO:
		walk = keys.limit_length(1.0)
	e.move = walk
	# a full push of the stick runs, as long as there is energy; on keys: Ctrl or the dash key held
	e.sprint = walk.length() > 0.5 and (Input.is_physical_key_pressed(KEY_CTRL) or _down("x") or Input.is_physical_key_pressed(KEY_SHIFT) or keys == Vector2.ZERO and v.length() > 0.96 and v.y < -0.6 and e.energy > 45.0)
	if _pressed("drone"):
		launch()
	if _pressed("nv") and (e.night or e.nv):
		night_vision()
	var speed: float = LOOK_SPEEDS[int(prefs.look)]
	var r := Vector2(float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)), float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP))) * 0.7
	if _gamepad():
		var d: int = pad.get("_joy_dev") if pad.get("_joy_dev") != null else 0
		var j := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if j.length() > 0.16:
			r = j / j.length() * pow((minf(j.length(), 1.0) - 0.16) / 0.84, 1.6)
			if e.aim_robot != null:
				r *= 0.6
	if r != Vector2.ZERO:
		e.look(r.x * real * 2.8 * speed, r.y * real * 1.9 * speed)
	e.assist = 0.045 if _touch() else (0.040 if _gamepad() else 0.012)
	var gun: bool = _down("a") or _held[0]
	if not gun and _touch() and bool(prefs.auto) and e.aim_robot != null and e.aim_dist < e.arms[0].reach and e.heat < 88.0:
		gun = true                                  # the cross is on a robot: the right arm fires by itself
	e.trigger = [gun, _down("b") or _held[1] or Input.is_physical_key_pressed(KEY_E)]
	e.jump = _down("y") or Input.is_physical_key_pressed(KEY_SPACE)
	if _pressed("x"):
		if not e.dash():
			_sfx("tap")
	if _pressed("pause"):
		_on_pause()

func launch() -> void:
	if not engine.launch():
		hud.say(tr("The drone is ready in %d s") % ceili(engine.drone_wait), AMBER, 1.4)
		_sfx("tap")

func night_vision() -> void:
	engine.nv = not engine.nv
	SoundLib.play(self, "rpg/metal_latch", -8.0)

## Not this one again so soon.
func song_less() -> void:
	if songs.title == "":
		return
	hud.say(tr("%s: less of that") % songs.nice(songs.title), BONE, 2.0)
	songs.rate(-1)
	songs.next()

func _key_on(k: Key) -> float:
	return float(Input.is_physical_key_pressed(k))

# ---------------------------------------------------------------- the mouse, fingers, keys

func _catch_mouse(on: bool) -> void:
	if on == _caught:
		return
	_caught = on
	if not on:
		_held = [false, false]
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _look_by(rel: Vector2, k: float) -> void:
	if phase == "fight" and engine != null and hud.boot > 1.1 and not engine.over:
		engine.look(rel.x * k * LOOK_SPEEDS[int(prefs.look)], rel.y * k * LOOK_SPEEDS[int(prefs.look)])

func look_drag(rel: Vector2) -> void:
	_look_by(rel, 0.0040 * 720.0 / maxf(320.0, minf(size.x, size.y)) * (0.75 if engine != null and engine.aim_robot != null else 1.0))

func _input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseMotion and e.relative.length() > 0.5 and not DisplayServer.is_touchscreen_available():
		_mouse = true
	if not _caught:
		return
	if e is InputEventMouseMotion:
		_look_by(e.relative, 0.0021)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_held[0] = e.pressed
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_held[1] = e.pressed
		elif e.button_index == MOUSE_BUTTON_MIDDLE and e.pressed:
			_tap["x"] = true
		get_viewport().set_input_as_handled()

## A finger (or an uncaught mouse) outside the controller looks round; the Pad has already taken its own touches.
func _unhandled_input(e: InputEvent) -> void:
	if phase == "" or home == null or home.is_home_visible() or e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventKey:
		if e.pressed and not e.echo and phase == "choose" and e.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			on_home()
			return
		if e.pressed and not e.echo and phase == "fight":
			match e.keycode:
				KEY_ESCAPE, KEY_P:
					_on_pause()
				KEY_SHIFT, KEY_Q:
					_tap["x"] = true
				KEY_F:
					_tap["drone"] = true
				KEY_V:
					night_vision()
				KEY_N:
					songs.next()
				KEY_B:
					song_less()
				_:
					return
			get_viewport().set_input_as_handled()
		return
	if phase != "fight":
		return
	if e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var id: int = e.index if e is InputEventScreenTouch else -1
		if e.pressed and _look == -2:
			_look = id
		elif not e.pressed and _look == id:
			_look = -2
	elif e is InputEventScreenDrag and e.index == _look or e is InputEventMouseMotion and _look == -1 and e.button_mask != 0:
		look_drag(e.relative)

# ================================================================ what happens

func _once(id: String, text: String) -> void:
	if not _said.has(id):
		_said[id] = true
		hud.radio(text)

func _events(list: Array) -> void:
	var e = engine
	for ev in list:
		match str(ev.e):
			"shot":
				Sound.gun(self, ev.w.id)
				if ev.w.id in ["scatter", "railgun", "mortar", "doomsday"]:
					_buzz(35)
			"flame":
				_go_on("flame", -9.0)
			"beam":
				_go_on("beam", -13.0)
			"step":
				Sound.put(self, "step", -17.0 + 5.0 * ev.v)
			"land":
				Sound.put(self, "drop", -10.0)
				_buzz(40)
			"dash":
				Sound.put(self, "dash", -5.0)
				_buzz(25)
				if info:
					info.add("Dashes")
			"ram":
				Sound.clang(self, 0.0, true)
				hud.hit(1)
				_buzz(60)
			"crush":
				SoundLib.play(self, "impact/tin_medium", 0.0, "game", 0.7)
				_report("crusher")
			"melt":
				Sound.put(self, "melt", -5.0)
			"cool":
				SoundLib.play(self, "rpg/metal_latch", -6.0)
			"shield_down":
				SoundLib.play(self, "impact/glass_heavy", -5.0)
				hud.say(tr("SHIELD DOWN"), RED, 1.4)
			"shield_up":
				SoundLib.play(self, "scifi/force_field", -14.0)
			"hit":
				if ev.d > 3.0:
					hud.hit(1 if ev.crit else 0)
					Sound.put(self, "crit" if ev.crit else "tick", -15.0 if ev.crit else -17.0)
					if ev.d > 25.0:
						Sound.clang(self, ev.p.distance_to(e.pos), false)
				elif Engine.get_process_frames() % 7 == 0:
					hud.hit(0)
			"break":
				Sound.clang(self, ev.p.distance_to(e.pos), true)
				hud.hit(1)
				hud.pop(ev.p, hud.part_name(ev.part) + " +15", AMBER)
				if info:
					info.add("Parts shot off")
			"kill":
				var d: float = ev.p.distance_to(e.pos)
				Sound.boom(self, d, ev.r.size)
				if mission == NET:
					_fell(ev)
				if int(ev.pay) == 0:
					continue
				hud.hit(2)
				hud.pop(ev.p, "+%d" % ev.pay, BONE)
				_buzz(50)
				if ev.r.boss:
					_slow = 1.6
					hud.say(tr("%s is down") % tr(Data.ROBOTS[ev.r.kind].name), AMBER, 3.0)
				elif ev.r.cap:
					hud.say(tr("The captain is down"), Color("ffd84a"), 2.6)
				elif e.streak >= 3:
					hud.say("x%d" % e.streak, AMBER, 1.0)
				if e.streak >= 5:
					_report("chain")
				if not e.on_ground:
					_report("airborne")
			"boom":
				Sound.boom(self, ev.p.distance_to(e.pos), ev.r * 0.3)
			"arrive":
				Sound.put(self, "drop", -3.0 + minf(4.0, ev.size), ev.p.distance_to(e.pos) * 0.7, 1.1 / ev.size + 0.2)
			"captain":
				hud.say(tr("CAPTAIN"), Color("ffd84a"), 2.4)
				Sound.put(self, "alarm", -8.0, 0.0, 1.2)
				_once("captain", tr("One of them wears a crest. Take the captain down and the others lose their rhythm."))
			"spawn":
				if ev.r.kind == "jet":
					_once("jet", tr("Jet Troopers! Shoot off a leg and they drop out of the sky."))
				elif ev.r.kind == "hive":
					_once("hive", tr("A Hive! Break the core on its back, or it keeps letting Mites out."))
				elif ev.r.kind == "hurler":
					_once("hurler", tr("A Hurler. It throws cars. Watch for the red ring on the ground."))
				elif ev.r.kind == "coil":
					_once("coil", tr("A Coil. Its lightning eats your jets. Keep twenty meters away."))
			"leap":
				Sound.put(self, "dash", -5.0, ev.p.distance_to(e.pos) * 0.5, 0.75)
				_once("hopper", tr("Leapers! They come down where you stand. Keep moving."))
			"wake":
				Sound.put(self, "boot", -3.0, ev.p.distance_to(e.pos) * 0.4, 0.7)
				Sound.clang(self, ev.p.distance_to(e.pos) * 0.4, true)
				_once("wreck", tr("That wreck is alive!"))
			"rumble":
				Sound.put(self, "drop", -4.0, ev.p.distance_to(e.pos) * 0.4, 0.5)
				_buzz(60)
				_once("digger", tr("Something digs under the street! When the ground shakes, get off that spot."))
			"erupt":
				Sound.boom(self, ev.p.distance_to(e.pos) * 0.6, 1.7)
				Sound.put(self, "drop", -2.0, ev.p.distance_to(e.pos) * 0.4, 0.8)
			"dive":
				Sound.put(self, "drop", -8.0, ev.p.distance_to(e.pos) * 0.6, 0.9)
			"arc":
				_go_on("beam", -7.0 - ev.from.distance_to(e.pos) * 0.3)
			"brood":
				SoundLib.play(self, "rpg/metal_latch", -4.0 - ev.p.distance_to(e.pos) * 0.15, "game", 0.6)
			"hurled":
				Sound.put(self, "dash", -4.0, ev.p.distance_to(e.pos) * 0.4, 0.55)
			"taken":
				Sound.clang(self, ev.c.p.distance_to(e.pos) * 0.5, true)
			"crash":
				Sound.put(self, "melt", -6.0, ev.p.distance_to(e.pos) * 0.4, 1.3)
				hud.pop(ev.p, tr("GROUNDED"), Color("ffd84a"))
			"rage":
				hud.radio(tr("Half down! It is calling for help."))
			"charge_up":
				Sound.put(self, "charge", -7.0, ev.r.pos.distance_to(e.pos) * 0.4, 1.0)
			"warn":
				Sound.put(self, "alarm", -12.0, 0.0, 0.8)
			"lance":
				Sound.put(self, "lance", -3.0, ev.from.distance_to(e.pos) * 0.4)
			"point":
				SoundLib.play(self, "reward/coin_plingy", -4.0)
				hud.say(tr("Light %d of %d") % [ev.n, ev.of], Color("55f09a"), 1.8)
				_buzz(40)
			"goal":
				SoundLib.play(self, "reward/coin_plingy", -3.0)
				hud.say(tr("OBJECTIVE %d OF %d DONE") % [ev.n, ev.of], Color("55f09a"), 3.0)
				_buzz(120)
				_say_goal()
				_check = e.to_dict()
				_save_game()
			"wind":
				Sound.put(self, "boot", -4.0, 0.0, 1.4)
				hud.say(tr("SECOND WIND"), Color("8fe8ff"), 2.4)
				_buzz(200)
			"downed":
				Sound.boom(self, 0.0, 2.0)
				_hush()
				_buzz(300)
				if ev.by >= 0:
					hud.feed(tr("%s got you") % _name(ev.by), RED)
			"empty":
				SoundLib.play(self, "rpg/metal_latch", -4.0)
				_once("empty", tr("That arm is empty. It makes new rounds while you use the other."))
			"splash":
				SoundLib.play(self, "impact/plate_heavy", -6.0, "game", 0.6)
				if ev.hot:
					_once("slag", tr("Slag! Get out of there, pilot!"))
			"dome":
				if ev.d > 5.0:
					SoundLib.play(self, "scifi/force_field", -13.0, "game", 1.4)
					_once("dome", tr("An Umbrella. Break its bubble, or walk in under it."))
			"dome_down":
				SoundLib.play(self, "impact/glass_heavy", -3.0)
			"crack":
				Sound.clang(self, 20.0, true)
				_once("crack", tr("That house is giving way. Keep shooting, and mind where it falls."))
			"fall":
				Sound.put(self, "melt", -3.0, 0.0, 0.5)
			"fell":
				Sound.boom(self, ev.p.distance_to(e.pos) * 0.5, 2.6 if ev.high > 8.0 else 1.4)
				Sound.put(self, "drop", 0.0, ev.p.distance_to(e.pos) * 0.4, 0.6)
				_buzz(140)
			"timber":
				Sound.clang(self, 18.0, false)
			"squash":
				hud.pop(ev.p, tr("SQUASHED"), Color("ffd84a"))
				_report("timber")
			"drone":
				Sound.put(self, "dash", -7.0, 0.0, 1.5)
				if info:
					info.add("Drones launched")
			"wing":
				Sound.put(self, "autocannon", -21.0, 0.0, 1.7)
			"sting":
				_lost = 1.0
				if ev.kills > 0:
					hud.say(tr("WASP: %d down") % ev.kills if ev.kills > 1 else tr("DIRECT HIT"), Color("ffd84a"), 2.0)
			"crate":
				_found_crate()
			"loaded":
				SoundLib.play(self, "rpg/metal_latch", -3.0, "game", 0.8)
				hud.say(tr("AMMO"), Color("ffc83a"), 1.4)
			"respawn":
				hud.start(true)
				Sound.put(self, "boot", -6.0)
			"stomp":
				Sound.put(self, "drop", 0.0, ev.p.distance_to(e.pos) * 0.4, 0.7)
				_buzz(80)
			"robot_shot":
				Sound.put(self, "bolt", -10.0, ev.p.distance_to(e.pos))
			"robot_missile":
				Sound.put(self, "missiles", -12.0, ev.p.distance_to(e.pos), 1.2)
			"bite":
				Sound.clang(self, 0.0, false)
			"hurt":
				hud.hurt_from(ev.from, ev.d)
				if ev.d > 1.0:
					SoundLib.play(self, "impact/plate_heavy" if not ev.shield else "scifi/force_field", -7.0 if not ev.shield else -13.0)
					_buzz(30 if ev.shield else 70)
				if e.hp < e.hp_max * 0.3 and e.hp > 0.0:
					_once("low", tr("Your armor is failing. Find cover, pilot!"))
			"fixed":
				SoundLib.play(self, "reward/coin_plingy", -8.0)
				hud.say(tr("REPAIRED"), Color("55f09a"), 1.6)
			"alarm":
				Sound.put(self, "alarm", -8.0, 0.0, 1.0)
				hud.say(tr("THEY HAVE SEEN YOU"), RED, 2.0)
			"inside":
				SoundLib.play(self, "reward/coin_plingy", -4.0)
				_say_goal()
			"wave":
				_wave(ev.n)
			"over":
				_over(ev)

func _found_crate() -> void:
	var c: Dictionary = Data.chip_of(mission)
	SoundLib.play(self, "reward/coin_plingy", 0.0)
	SoundLib.play(self, "jingles/win_succeeded", -14.0)
	_buzz(120)
	progress.found_crate(mission)
	progress.data.earned = int(progress.data.earned) + Data.CRATE_XP
	save_progress()
	crate_chip = c.id
	hud.say(tr("FOUND: %s") % tr(c.name), Color("ffd84a"), 4.0)
	_once("crate", tr("A chip! Fit it in the Hangar when you are home."))

var crate_chip := ""             # what this fight's crate held (the end card tells)

## What the next objective is, over the radio.
const ORDERS := {
	"clear": ["Machines on the move. Take them apart.", "They have found you. Clear the street.", "More of them ahead. Leave none standing."],
	"hold": ["A Beacon is coming down. Keep it standing.", "We are dropping a Beacon. Guard it, pilot."],
	"cores": ["They are bringing in Reactors. Blow them all up.", "Reactors on the scanner. Break every one."],
	"run": ["Touch the lights, and hurry: the clock is running.", "We need those lights now. Run, pilot!"],
	"go": ["The wind brought seeds here. Follow the pink light and gather the blooms.", "Blooms ahead. Get to them before the fire does.", "Mara here. The scanner is all pink. Go and get them, pilot."],
	"escort": ["A Hauler full of clean seed is coming through. Walk with it, and let nothing touch it.", "Our truck goes ahead. Keep the machines off it, pilot."],
	"hunt": ["Something big is hunting you. Hunt it back.", "One strong signal, close. Bring it down."],
	"boss": ["There it is. This is what you came for."],
}

func _say_goal() -> void:
	var l: Array = ORDERS[engine.spec.type]
	hud.radio(tr(l[(engine.stage + mission) % l.size()]))
	hud.announce()

func _wave(n: int) -> void:
	SoundLib.play(self, "scifi/computer_noise", -12.0)
	if mission < 0:
		hud.say(tr("Wave %d") % (n + 1), AMBER, 2.0)
		return
	if engine.spec.type == "clear" and n == engine.spec.waves.size() - 1 and n > 0:
		hud.radio(tr("Last wave. Finish them."))
	elif n > 0 and engine.spec.type == "clear":
		hud.radio(tr("More of them. Look up!"))

func _over(ev: Dictionary) -> void:
	if mission == NET:
		hud.say(tr("VICTORY") if ev.won else tr("TIME IS UP") if engine.left <= 0.0 else tr("BATTLE OVER"), Color("55f09a") if ev.won else AMBER, 3.0)
		SoundLib.play(self, "jingles/win_succeeded" if ev.won else "jingles/lose_failed", -6.0, "results")
		return
	if ev.won:
		hud.radio(tr(["Good work, pilot. Come home.", "Street clear. They will remember that.", "I have never seen anyone fight like that."][randi() % 3]))
		hud.say(tr("MISSION WON"), Color("55f09a"), 3.0)
		SoundLib.play(self, "jingles/win_succeeded", -5.0, "results")
		_slow = maxf(_slow, 0.9)
	else:
		hud.say(tr("The Beacon is gone") if ev.why == "beacon" else tr("The Hauler is gone") if ev.why == "hauler" else tr("TOO LATE") if ev.why == "late" else tr("SUIT DOWN"), RED, 3.0)
		Sound.put(self, "melt", 0.0, 0.0, 0.6)
		_buzz(300)

## Sounds that go on (fire, beam, jets) and warnings.
func _go_on(k: String, db: float) -> void:
	if not _loops.has(k):
		_loops[k] = [Sound.loop(self, k, db), 0.0]
	_loops[k][1] = 0.12
	if _loops[k][0] != null and not _loops[k][0].playing:
		_loops[k][0].play()

func _voices(dt: float) -> void:
	if engine.jets:
		_go_on("jets", -9.0)
	for k in _loops:
		_loops[k][1] -= dt
		if _loops[k][1] <= 0.0 and _loops[k][0] != null and _loops[k][0].playing:
			_loops[k][0].stop()
	_alarm_t -= dt
	if _alarm_t <= 0.0 and not engine.over:
		var aimed := false
		for r in engine.robots:
			aimed = aimed or r.act == "lance" and r.state != "dead" and r.act_t < 0.6
		if aimed:
			_alarm_t = 0.18
			Sound.put(self, "alarm", -9.0, 0.0, 1.3)
		elif engine.hp < engine.hp_max * 0.25:
			_alarm_t = 1.1
			Sound.put(self, "alarm", -20.0, 0.0, 0.7)
	var b = engine.beacon()
	if b != null and b.hp < b.max * 0.5:
		_once("beacon", tr("The Beacon is half gone! Get them off it!") if b.kind == "beacon" else tr("The Hauler will not take much more! Get them off it!"))

func _hush() -> void:
	for k in _loops:
		if _loops[k][0] != null and _loops[k][0].playing:
			_loops[k][0].stop()

# ================================================================ the end of a fight

func _finish() -> void:
	phase = "end"
	var e = engine
	var had: Array = progress.done_feats()
	if mission == NET:
		_finish_battle(e, had)
		return
	SaveUtil.delete(SAVE_PATH)
	var old: Dictionary = e.paid                      # an earlier try of this mission was paid up to here
	var found: int = maxi(0, e.scrap - int(old.get("scrap", 0)))
	var fell := {}
	for k in [["kills", e.kills, "kills"], ["parts", e.parts_off, "off"], ["cars", e.cars_hit, "cars"], ["air", e.air_kills, "air"], ["blooms", e.blooms, "blooms"], ["felled", e.felled, "felled"], ["squashed", e.squashed, "squashed"], ["wasps", e.wasp_kills, "wasps"]]:
		fell[k[0]] = maxi(0, int(k[1]) - int(old.get(k[2], 0)))
	if e.won or mission < 0:
		_check = null
	elif _check != null:                              # go on from the last objective
		_check["paid"] = {"scrap": _check.scrap, "kills": _check.kills, "off": _check.off, "cars": _check.cars, "air": _check.air, "blooms": _check.get("blooms", 0), "felled": _check.get("felled", 0), "squashed": _check.get("squashed", 0), "wasps": _check.get("wasps", 0)}
		_check["falls"] = e.falls + 1
		_check["again"] = true
		SaveUtil.write(SAVE_PATH, {"v": 1, "fight": _check, "check": _check})
	var more: float = (1.25 if e.mod == "salvage" else 1.0) + e.st.get("xp", 0.0)
	var got: Array = e.stars()
	var was: int = progress.stars(mission) if mission >= 0 else 0
	var was_best := int(progress.data.best)
	var was_wave := int(progress.data.wave)
	var pay := 0
	if mission >= 0 and e.won:
		pay = progress.finished(mission, e.level, got, e.score, found, more)
	else:
		pay = progress.earn(int(found * more), e.score, e.wave + 1 if mission < 0 else 0)
	if e.won and e.night:
		fell["night"] = 1
	progress.count(fell)
	save_progress()
	if info:
		info.add("Missions played" if mission >= 0 else "Survival runs")
		if mission >= 0:
			info.high("Missions won", progress.done_total())
			info.high("Stars", progress.star_total())
		else:
			info.high("Best wave", e.wave + 1)
		if fell.kills > 0:
			info.add("Robots destroyed", fell.kills)
		info.high("Best score", e.score)
		info.result("win" if e.won or (mission < 0 and e.wave >= 5) else "loss")
	_badges(e, got)
	if cloud and cloud.has_method("report_completion"):
		cloud.report_completion(progress.star_total(), Data.MISSIONS.size() * 3)
	if not e.won:
		SoundLib.play(self, "jingles/lose_failed", -7.0, "results")
	result.open(e, mission, got, was, pay, e.score > was_best and was_best > 0 or mission < 0 and e.wave + 1 > was_wave and was_wave > 0, _new_feats(had))
	if mission >= 0 and e.won and was == 0 and Story.after(mission) > 0:
		_untold = Story.after(mission)

## The feats this fight has finished.
func _new_feats(had: Array) -> Array:
	return progress.done_feats().filter(func(id): return not (id in had))

func _finish_battle(e, had: Array) -> void:
	var won: bool = e.won
	var n: int = e.kills_of(my_seat)
	var pay := int((40 + 25 * n + (120 if won else 0)) * (1.25 if e.mod == "salvage" else 1.0))
	progress.earn(pay, 0)
	progress.count({"net_games": 1, "net_kills": n, "net_wins": 1 if won else 0, "cars": e.cars_hit})
	save_progress()
	if info:
		info.add("Online battles")
		if won:
			info.add("Online wins")
		if n > 0:
			info.add("Pilots taken down", n)
		info.result("win" if won else "loss", true)
	if won:
		_report("net_win")
	result.open_battle(e, _name, my_seat, pay, _new_feats(had), tbl != null and tbl.is_host())

func _badges(e, got: Array) -> void:
	if e.won:
		_report("first_win")
		if Data.is_boss(mission):
			_report("boss")
		if got[0] and got[1] and got[2]:
			_report("three_stars")
		if e.level == 2 and Data.is_boss(mission):
			_report("hard_boss")
		if e.night and mission >= 0:
			_report("night_owl")
		if mission >= 0 and Data.SLOTS.all(func(k): return progress.data.build[k] != Data.START_BUILD[k]):
			_report("own_mech")
	if e.wasp_kills > 0:
		_report("wasp")
	if mission < 0 and e.wave + 1 >= 10:
		_report("wave10")
	if progress.done_total() == Data.MISSIONS.size():
		_report("free_world")
	if progress.star_total() == Data.MISSIONS.size() * 3:
		_report("all_stars")

func _report(id: String) -> void:
	if _said.has("ach_" + id):
		return
	_said["ach_" + id] = true
	if ResourceLoader.exists(ACH_PATH):
		load(ACH_PATH).report_challenge(HELP.ID, id)
	for c in HELP.CHALLENGES:
		if c.id == id:
			progress.badge(id, int(c.xp))                 # the XP it promises is good in the Shop too

var _untold := 0                 # the chapter this win has brought: told when the end card is left (badges pop up over the card)

func _tell(then: Callable) -> bool:
	if _untold <= 0:
		return false
	var n := _untold
	_untold = 0
	story.open(n, 0, then)
	return true

## The green button of the result card.
func on_next() -> void:
	if _tell(on_next):
		return
	if mission == NET:
		if tbl != null and tbl.is_host():
			_net_new((zone + 1) % Data.ZONES.size())          # the table tours the places
	elif mission < 0:
		start_survival(zone)
	elif engine.won and mission + 1 < Data.MISSIONS.size():
		start_mission(mission + 1)
	elif not engine.won and _check != null:
		_load_saved_game()
	else:
		start_mission(mission)

func on_shop() -> void:
	if _tell(on_shop):
		return
	Engine.set_meta("techwars_open", "shop" if progress.can_step() else "hangar")
	on_home()

func on_home() -> void:
	if _tell(on_home):
		return
	phase = ""
	entry.visible = false
	home.go_home()

## Android's back key and Escape while you choose your way in: one step up, to the Landing (nothing has begun yet).
func _to_choose() -> bool:
	return phase == "choose"

# ================================================================ online: 2 to 4 pilots, each on their own phone
# The host names the battle {r: its number (and seed), z: place, eq: equal mechs, n: seats}; a new r starts it on every
# phone (f = FIELD: which version of the city; an app before pack 6 has none). What engine.net_out holds goes out as table events, what comes in goes to engine.net_in (techwars_battle.gd).
# Nothing is stored on a server.

func has_online() -> bool:
	return tbl != null

func online_host(place: int, equal: bool) -> void:
	if tbl == null:
		return
	prefs.net_zone = clampi(place, 0, Data.ZONES.size() - 1)
	prefs.equal = equal
	save_prefs()
	net_state = {}
	tbl.host_table(ONLINE_MAX, tr(Data.ZONES[int(prefs.net_zone)].name) + " · " + (tr("Equal mechs") if equal else tr("Own upgrades")))

func online_join() -> void:
	if tbl != null:
		net_state = {}
		tbl.open_lobby()

func _online_state() -> Dictionary:
	return net_state

func _on_table_started(my_player: int) -> void:
	my_seat = clampi(my_player - 1, 0, ONLINE_MAX - 1)
	home.hide_home()
	if tbl.is_host() and not tbl.adopting:
		_net_new(int(prefs.net_zone))
	elif net_state.is_empty():
		result.wait_for_host()

## Host: a new battle for everybody at the table.
func _net_new(z: int) -> void:
	net_state = {"r": int(Time.get_unix_time_from_system()) % 100000000, "f": FIELD, "z": z, "eq": bool(prefs.equal), "n": clampi(tbl.players().size(), 2, ONLINE_MAX)}
	tbl.push_state()
	_net_begin()

func _on_remote_state(st: Dictionary) -> void:
	if not st.has("r") or int(st.r) == int(net_state.get("r", -1)):
		return
	var n := clampi(int(st.get("n", 2)), 2, ONLINE_MAX)
	if int(st.get("f", 5)) != FIELD:                    # two versions, two different cities: nobody would stand where you see them
		home.hide_home()
		result.wait_for_host(tr("One of you has an older Rust Pilot. Update it, then meet here again."))
		return
	if my_seat >= n:                                    # sat down after it began: the next one is yours
		home.hide_home()
		result.wait_for_host()
		return
	net_state = {"r": int(st.r), "z": clampi(int(st.get("z", 0)), 0, Data.ZONES.size() - 1), "eq": bool(st.get("eq", true)), "n": n}
	home.hide_home()
	_net_begin()

func _net_begin() -> void:
	get_tree().paused = false
	mission = NET
	zone = int(net_state.z)
	net_paint.clear()
	_alone = 0.0
	_begin(null)

func _name(seat: int) -> String:
	return tr("You") if seat == my_seat else str(tbl.name_of(seat + 1)) if tbl != null else tr("Pilot")

func _paint_of(seat: int) -> Dictionary:
	return Data.paint(str(net_paint.get(seat, "rust")))

func _on_remote_event(event: String, from: int, p: Dictionary) -> void:
	if mission != NET or engine == null or not (engine is Battle) or int(p.get("r", -1)) != int(net_state.get("r", -2)):
		return
	var seat := from - 1
	if event == "k":
		net_paint[seat] = str(p.get("c", "rust"))
	engine.net_in(seat, event, p)
	if engine.pilots.has(seat) and engine.pilots[seat].robot != null:
		engine.pilots[seat].robot["name"] = _name(seat)

## Who keeps the clock, and is anybody still there?
func _net_before(real: float) -> void:
	if tbl == null:
		return
	var others := 0
	var judge := -1
	for s in engine.people:
		var on: bool = s == my_seat or tbl.here(s + 1) and (engine.is_there(s) or engine.t < 15.0)
		if on and judge < 0:
			judge = s
		others += 1 if on and s != my_seat else 0
	engine.judge = judge
	_alone = _alone + real if others == 0 and not engine.over else 0.0
	if _alone > 8.0:
		hud.say(tr("Everyone else has left"), AMBER, 3.0)
		engine.left = 0.0

func _net_send() -> void:
	for m in engine.net_out:
		var p: Dictionary = m[1]
		p["r"] = int(net_state.get("r", 0))
		if m[0] == "k":
			p["c"] = str(progress.data.paint)
		if tbl != null:
			tbl.send_event(str(m[0]), p)
	engine.net_out.clear()

## A pilot is down: one line for everybody.
func _fell(ev: Dictionary) -> void:
	var by := _name(ev.by)
	if ev.by == my_seat:
		hud.feed(tr("You got %s") % _name(ev.seat), Color("55f09a"))
	else:
		hud.feed("%s  ›  %s" % [by, _name(ev.seat)], BONE)

# ================================================================ hints of the first fights

func _teach(id: String, touch: String, keys: String, joy: String) -> bool:
	if prefs.taught.has(id):
		return false
	prefs.taught[id] = true
	save_prefs()
	hud.say(joy if _gamepad() else (touch if _touch() else keys), BONE, 5.0)
	return true

var _told := true

func _hints() -> void:
	var e = engine
	if not _told and hud.boot > 2.6:                      # the first objective, once the visor is up
		_told = true
		hud.announce()
	if hud.note_t > 0.0 or e.over or hud.boot < 3.0:
		return
	if _teach("walk", tr("Left thumb walks, right thumb looks around"), tr("W A S D walk, the mouse looks around"), tr("Left stick walks, right stick looks around")):
		return
	if e.alive() > 0 and e.t > 5.0 and _teach("fire", tr("Put the cross on a robot: the right arm fires by itself"), tr("Left mouse button: right arm. Right button: left arm."), tr("RT: right arm. LT: left arm.")):
		return
	if e.kills > 0 and _teach("left", tr("The second button fires your left arm"), tr("The right mouse button fires your left arm"), tr("LT fires your left arm")):
		return
	if e.damage_in > 4.0 and _teach("dash", tr("DASH gets you out of the way"), tr("Shift dashes out of the way"), tr("RB dashes out of the way")):
		return
	if e.night and not e.nv and hud.boot > 6.5 and _teach("night", tr("Too dark? NIGHT switches night vision on"), tr("Too dark? V switches night vision on"), tr("Too dark? X switches night vision on")):
		return
	if mission >= 1 and e.alive() > 2 and _teach("drone", tr("DRONE sends your drone up"), tr("F sends your drone up"), tr("Y sends your drone up")):
		return
	if mission >= 1 and e.energy >= e.run_max and e.walked > 250.0 and _teach("run", tr("Push the stick all the way to run"), tr("Hold Shift to run"), tr("Push the stick all the way to run")):
		return
	if e.kills > 3 and _teach("jets", tr("Hold JETS to jump and fly"), tr("Hold Space to jump and fly"), tr("Hold A to jump and fly")):
		return

# ================================================================ helps, pause, saving

func _help_repair() -> bool:
	if phase != "fight" or engine == null or engine.over or mission == NET or engine.hp >= engine.hp_max:
		return false
	engine.repair(0.6)
	world.show_events([{"e": "fixed"}])
	hud.say(tr("REPAIRED"), Color("55f09a"), 1.6)
	return true

func _on_pause() -> void:
	if _to_choose():
		on_home()
		return
	if phase != "fight" or engine.over:
		return
	if pad != null and pad.has_method("release_all"):
		pad.release_all()
	_catch_mouse(false)
	_hush()
	_save_game()
	home.pause()

func _save_game() -> void:
	if engine == null or phase != "fight" or engine.over or mission == NET:
		return
	SaveUtil.write(SAVE_PATH, {"v": 1, "fight": engine.to_dict(), "check": _check})

## A fight that can be carried on, or null.
static func saved_fight():
	var d = SaveUtil.read(SAVE_PATH)
	return d.fight if d is Dictionary and int(d.get("v", 0)) == 1 and d.get("fight") is Dictionary and E.usable(d.fight) and int(d.fight.get("mission", -9)) < Data.MISSIONS.size() else null

func _load_saved_game() -> void:
	var h = saved_fight()
	if h == null:
		start_mission(-2)
		return
	var c = SaveUtil.read(SAVE_PATH).get("check")
	_check = c if c is Dictionary else null
	mission = int(h.get("mission", 0))
	zone = clampi(int(h.get("zone", 0)), 0, Data.ZONES.size() - 1)
	_begin(h)

func _resume_text() -> String:
	var h = saved_fight()
	if h == null:
		return ""
	return tr(Data.MISSIONS[int(h.mission)].name) if int(h.mission) >= 0 else tr("Survival")

func _play_text() -> String:
	return tr(Data.MISSIONS[progress.next_mission()].name)

func _restart() -> void:
	if mission == NET:                                 # only the host can begin again, and then for everybody
		if tbl != null and tbl.is_host():
			_net_new(zone)
	elif mission < 0:
		start_survival(zone)
	else:
		start_mission(mission)

# ================================================================ options, skins, sound

func _options_controls(body: VBoxContainer) -> void:
	body.add_child(home.section("Look speed"))         # the song is in the kit's own Options > Audio
	body.add_child(home.choice_row(["Slow", "Normal", "Fast"], int(prefs.look), _pick_look))
	if DisplayServer.is_touchscreen_available():
		body.add_child(home.section("Right arm fires by itself"))
		body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.auto) else 1, _pick_auto))

func _options(body: VBoxContainer) -> void:
	body.add_child(home.section("Picture"))
	body.add_child(home.choice_row(["Auto", "Low", "Medium", "High"], int(prefs.pic), _pick_pic))

## In the pause menu, under the title: the song that plays, and a word for it.
func _song_panel() -> Control:
	var p := SongPanel.new()
	p.game = self
	return p

class SongPanel extends VBoxContainer:
	var game
	var head: Label
	var row: HBoxContainer
	var btns: Array = []
	var shown := "?"

	func _ready() -> void:
		alignment = BoxContainer.ALIGNMENT_CENTER
		add_theme_constant_override("separation", 0)
		head = Label.new()
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_font_size_override("font_size", 22)
		head.add_theme_color_override("font_color", Color("ff9ac6"))
		row = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		add_child(row)
		row.add_child(head)                            # one line: the song, then what to do with it
		for w in ["Next song", "Less", "Never", "More"]:
			var b := Button.new()
			b.text = tr(w)
			b.flat = true
			b.custom_minimum_size = Vector2(96, 52)
			b.add_theme_font_size_override("font_size", 21)
			b.pressed.connect(_tapped.bind(w))
			row.add_child(b)
			btns.append(b)

	func _tapped(w: String) -> void:
		if w == "Next song":
			game.songs.next()
			return
		var v: int = {"Less": -1, "Never": -2, "More": 1}[w]
		game.songs.rate(0 if game.songs.level() == v else v)

	func _notification(what: int) -> void:         # back from Options, where the song can be judged too
		if what == NOTIFICATION_VISIBILITY_CHANGED and game != null and is_visible_in_tree():
			game.songs.read()

	func _process(_dt: float) -> void:
		if not is_visible_in_tree():
			return
		game.songs.tick(_dt)
		var high := get_viewport_rect().size.y
		var tap := maxf(70.0, high * 0.1367) if get_viewport_rect().size.x > high else 72.0
		for b in btns:
			b.custom_minimum_size.y = tap
		var big = game.home.get("_pause_resume")       # room for this panel: the kit's RESUME is a little lower
		if big is Button:
			big.custom_minimum_size.y = tap
		var v: int = game.songs.level()
		var now := "%s|%d" % [game.songs.title, v]
		if now == shown:
			return
		shown = now
		head.text = "♪  " + game.songs.nice(game.songs.title)
		visible = game.songs.title != ""
		for i in 3:
			btns[i + 1].add_theme_color_override("font_color", AMBER if v == [-1, -2, 1][i] else Color(BONE, 0.75))

func _pick_look(i: int) -> void:
	prefs.look = i
	save_prefs()

func _pick_auto(i: int) -> void:
	prefs.auto = i == 0
	save_prefs()

func _pick_pic(i: int) -> void:
	prefs.pic = i
	_ease = 1.0
	save_prefs()
	_rebuild()

## The same fight with another look or quality.
func _rebuild() -> void:
	_fit_view()
	if engine != null and phase in ["fight", "end"]:
		world.build(engine, skin, quality(), Data.paint(str(progress.data.paint)))
		while world.build_step():
			pass
		world.sync(0.01)

## Classic: each place in its own light. Voodoo (Skull mode): neon midnight, and the robots wear skulls.
func _set_skin(name_: String) -> void:
	if skin == name_:
		return
	skin = name_
	if world != null:
		_rebuild()
	if home:
		home.refresh()

func _current_skin() -> String:
	return skin

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _buzz(ms: int) -> void:
	var s = get_node_or_null("/root/Settings")
	if s and s.has_method("vibrate"):
		s.vibrate(ms)
	elif s and s.has_method("buzz"):
		s.buzz(ms)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m != null and what == "play":
		m.play(style, self, index, fade)

# ================================================================ for screenshots and reviews ("call:review_...")

func review_play(i: int = 0) -> void:
	prefs.taught["story"] = true
	home.play_now(start_mission.bind(i))

var demo := false                # the game plays itself (pictures, speed)
var show_pad := false
var _demo_n := 0
var _demo_t := 0

func review_demo(on: bool = true) -> void:
	demo = on
	_demo_n = Engine.get_process_frames()
	_demo_t = Time.get_ticks_msec()

func review_cost() -> void:                        # what the visor costs: on and off in turns, so that a busy PC harms both alike
	var sum := [0.0, 0.0]
	for turn in 10:
		hud.visible = turn % 2 == 0
		engine.hp = engine.hp_max                    # or the fight is over first
		for i in 4:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for i in 20:
			await get_tree().process_frame
		sum[turn % 2] += (Time.get_ticks_usec() - t0) / 100000.0
	hud.visible = true
	print("COST a picture takes %.1f ms with the visor, %.1f without" % sum)

func review_speed() -> void:
	var n := Engine.get_process_frames() - _demo_n
	print("TIME %.1f frames a second, picture %s at %.2f, robots %d" % [n * 1000.0 / maxf(1.0, Time.get_ticks_msec() - _demo_t), view.size, view.scaling_3d_scale, engine.alive()])
	review_demo(demo)

## Sharper pictures on trial: how fine, smoothed edges (0..3), 1 = FSR.
func review_sharp(px: float, msaa: int, mode: int) -> void:
	view.scaling_3d_mode = mode as Viewport.Scaling3DMode
	view.scaling_3d_scale = clampf(sqrt(px / maxf(1.0, float(view.size.x * view.size.y))), 0.4, 1.0)
	view.msaa_3d = msaa as Viewport.MSAA
	review_demo(true)

func review_pad() -> void:
	show_pad = true

func review_spanish() -> void:
	get_node("/root/Lang").set_language("es")

func review_reload() -> void:
	get_tree().reload_current_scene()

## A boss right before you.
func review_boss(kind: String = "king") -> void:
	review_fight()
	engine.robots.clear()
	engine.pos = Vector3(0, 0, 60)
	review_robot(kind, 24.0)

func review_big_text() -> void:
	get_node("/root/Settings").set_text_size(3)

func _pilot(dt: float) -> void:
	var e = engine
	var best = null
	var near := 999.0
	for r in e.robots:
		if r.team == 1 and r.state == "walk":
			var d: float = r.pos.distance_to(e.pos) + (0.0 if r.sees else 40.0)
			if d < near:
				near = d
				best = r
	e.trigger = [false, false]
	e.move = Vector2(sin(e.t * 0.7), 0.3)
	if best == null:
		return
	var to: Vector3 = e.middle(best) - e.eye()
	var wy: float = wrapf(atan2(-to.x, -to.z) - e.yaw, -PI, PI)
	var wp: float = asin(clampf(to.normalized().y, -1.0, 1.0)) - e.pitch
	e.look(-clampf(wy, -3.0 * dt, 3.0 * dt), -clampf(wp, -2.0 * dt, 2.0 * dt))
	var on := absf(wy) < 0.09 and absf(wp) < 0.09
	e.trigger = [on and e.heat < 82.0, on and e.heat < 60.0]
	e.move = Vector2(sin(e.t * 0.7), 0.8 if near > 30.0 else -0.2)

## A battle with pilots who only exist here (pictures).
func review_battle(z: int = 0) -> void:
	net_state = {"r": 4711, "z": z, "eq": true, "n": 4}
	my_seat = 0
	home.hide_home()
	_net_begin()

func review_pilots() -> void:
	hud.boot = 9.0
	hud.talk_t = 0.0
	engine.yaw = 0.0
	engine.pitch = 0.0
	engine.pos = Vector3(0, 0, 70)
	for s in [1, 2, 3]:
		net_paint[s] = ["", "cobalt", "hazard", "ghost"][s]
		var at := Vector3([0, -6, 4, 9][s], 0, [0, 46, 38, 52][s])
		engine.net_in(s, "k", {"p": [at.x, 5.0 if s == 3 else 0.0, at.z], "v": [0, 0, 0], "y": PI + 0.2 * (s - 2), "t": 0.0, "h": [0, 90, 210, 160][s], "m": 220, "f": [0, 1, 0, 4][s], "w": ["autocannon", "missiles"], "d": [s - 1, 0, 0, 0]})
		if engine.pilots[s].robot != null:
			engine.pilots[s].robot["name"] = ["", "Mara", "Theo", "Inés"][s]
			engine.pilots[s].robot.sees = true
	engine.downs = [0, 1, 0, 2]

## Straight to objective n (0, 1, 2...).
func review_goal(n: int) -> void:
	engine.robots.clear()
	engine._open(n)

## This objective is done, as in play.
func review_done() -> void:
	engine.robots = engine.robots.filter(func(r): return r.team == 0)
	engine.walked += 300.0
	engine.kills += 7
	engine.scrap += 40
	engine._goal_done()

func review_tell() -> void:
	prints("TELL", engine.mission, engine.stage + 1, engine.goals.size(), int(engine.hp), engine.kills, engine.falls, engine.paid, progress.xp(), saved_fight() != null)

func review_ready() -> bool:
	if phase == "choose" and not hold_choice:            # tests: the main gate
		entry._take()
	return phase == "fight"

var hold_choice := false

func review_choice() -> bool:                       # stop at "your way in"
	hold_choice = true
	return phase == "choose" and entry.t > 1.5

func review_way(i: int) -> void:
	entry._pick(i)

func review_go() -> void:
	hold_choice = false
	entry._take()

## The visor is up and nobody talks.
func review_awake() -> void:
	hud.boot = 9.0
	hud.talk_t = 0.0

func review_light() -> void:                        # in front of the next light
	var p: Vector3 = engine.points[engine.point_i]
	engine.yaw = 0.0
	engine.pos = engine.map.push_out(p + Vector3(0, 0, 24.0), 1.5, 4.0)

func review_net_end() -> void:
	engine.final = [[10, 4], [7, 6], [5, 8], [3, 7]]
	engine.over = true
	engine.won = true
	_finish()

## Chapter n, all its lines out.
func review_story(n: int) -> void:
	story.open(n, 0, Callable())
	story.t = 9.0

func review_story_on() -> void:
	story._on()

func review_screen(id: String) -> void:
	home.go_screen(id)

## A player who is some way in.
func review_rich(won_: int = 9) -> void:
	for i in won_:
		progress.finished(i, 1, [true, i % 3 != 1, i % 4 == 0], 900 + i * 90, 160)
		progress.count({"kills": 18, "parts": 9, "cars": 1, "air": 1})
		progress.found_crate(i)
	progress.data.earned += 3000
	progress.data.wave = 7
	home.refresh()

func review_skin(name_: String) -> void:
	_set_skin(name_)

func _menu():
	for m in home.find_children("*", "", true, false):
		if "place_btns" in m:
			return m
	return null

func review_shop(tab: int, at: int) -> void:
	_menu()._pick_tab(tab)
	_menu()._step_shop(at)

## The Hangar at place n, d steps further than what is worn.
func review_part(n: int, d: int) -> void:
	_menu()._pick_place(n)
	_menu()._step_part(d)
	_menu().show.turn = _menu().show.want

## The next fight has this drone along.
func review_drone(id: String) -> void:
	progress.data.drone = id

## A robot d metres in front of you, looking at you.
func review_robot(kind: String, d: float, side: float = 0.0) -> Dictionary:
	engine.yaw = 0.0
	engine.pitch = 0.0
	var r: Dictionary = engine._spawn(kind, engine.pos + Vector3(side, 0, -d))
	r.pos.y = 0.0 if not r.air else 7.0
	r.state = "walk"
	r.yaw = PI
	r.sees = true
	return r

func review_fight() -> void:
	hud.boot = 9.0
	hud.talk_t = 0.0
	engine.wave_wait = 99.0
	engine.robots = engine.robots.filter(func(r): return r.kind in ["core", "beacon"])
	review_robot("brute", 24.0, 3.0)
	review_robot("grunt", 17.0, -7.0)
	review_robot("drone", 20.0, 8.0)

func review_hurt() -> void:                         # a fight that goes badly: worn armor, a target in pieces, little ammunition
	engine.hp = engine.hp_max * 0.52
	engine.shield = engine.shield_max * 0.3
	engine.heat = 68.0
	engine.fuel = engine.jet_max * 0.45
	engine.pos.y = 3.0
	engine.ammo[0] = 41.0
	engine.ammo[1] = 0.0
	for r in engine.robots:
		if r.kind == "brute":
			r.hp = r.max * 0.45
			r.parts.arm_r.hp = 0.0
			r.parts.leg_l.hp = r.parts.leg_l.max * 0.2
			r.parts.head.hp = r.parts.head.max * 0.5

func review_end() -> void:
	engine.score = 1845
	engine.kills = 14
	engine.parts_off = 9
	engine.scrap = 212
	engine.fired = 410
	engine.hits = 236
	engine.t = 396.0
	engine.stage = engine.goals.size() - 1
	engine.walked = 1460.0
	engine.over = true
	engine.won = true
	engine.why = "done"
	_finish()

func review_lost() -> void:
	engine.score = 480
	engine.kills = 5
	engine.scrap = 60
	engine.hp = 0.0
	engine.over = true
	engine.won = false
	engine.why = "down"
	_finish()

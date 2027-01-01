extends Control

## Wave Kings: 3D powerboat racing on lakes, canals, rivers and the open sea. Six boats, three kinds of hull, held
## sideways.
## The race itself is wave_kings_engine.gd (pure logic); wave_kings_world.gd shows it in a SubViewport; this script owns
## the modes, the controls, the HUD, sounds, saving and stats.
## Modes: Championship (six cups, each harder than the last; races for points), Single Race (laps or Knockout),
## Practice (alone, as many laps as you like, on any course and in the Training Bay: your best lap rides along as a
## ghost, and lap times win medals), 2 Players (split screen, one device) and Online (2 to 4 people, each on their own
## phone, the other boats driven by the host's computer drivers; the shared OnlineTable carries the messages, see
## "online" below and docs/claude/wave-kings.md).
## Controls, one player: the shared Pad (stick steers and trims; GAS / BRAKE / DRIFT-TRICK / NITRO) or the keyboard
## (arrows or WASD, Space drift / trick, Shift nitro, Q / E nose up / down; Down lifts the nose in the air).
## Two players: each half of the screen has its own buttons and the boats accelerate by themselves; on a keyboard
## P1 = W A S D + Q / E trim + Left Shift drift / trick + F nitro, P2 = arrows + , / . trim + Right Shift + Enter;
## a gamepad is player 2, two gamepads are players 1 and 2.
## Menus: carousel standard, bespoke look of its own (chosen because the last two new games, The Hunt and Turned, have
## painted and column Landings: this one is a poster, name on top, three buttons along the foot): wave_kings_carousel.gd,
## games/wave_kings/MENU_MAP.md.
## Saving: a Championship cup is kept, between its races and in the middle of one (engine.snapshot()).
## What the player owns and has won lives in PREFS_PATH and follows the account (CloudSave).

const Eng = preload("res://scripts/games/wave_kings/wave_kings_engine.gd")
const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const World = preload("res://scripts/games/wave_kings/wave_kings_world.gd")
const Hud = preload("res://scripts/games/wave_kings/wave_kings_hud.gd")
const Result = preload("res://scripts/games/wave_kings/wave_kings_result.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Carousel = preload("res://scripts/games/wave_kings/wave_kings_carousel.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/wave_kings/home_kit.gd")
const Warm = preload("res://scripts/games/wave_kings/warm_start.gd")
## Every kind of StandardMaterial3D the world and its models use, for warm_start.gd (Warm.plain_of lists them; a kind
## missing here only means a short stop on a first start).
const PLAIN := [
	{"emission_enabled": true},
	{"cull_mode": 2, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},
	{"cull_mode": 2, "shading_mode": 0, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},
	{"cull_mode": 2, "shading_mode": 0, "vertex_color_is_srgb": true},
	{"blend_mode": 1, "disable_fog": true, "disable_receive_shadows": true, "shading_mode": 0, "transparency": 1},
	{"blend_mode": 1, "disable_fog": true, "disable_receive_shadows": true, "no_depth_test": true, "shading_mode": 0, "transparency": 1},
	{"blend_mode": 1, "cull_mode": 2, "disable_fog": true, "disable_receive_shadows": true, "distance_fade_mode": 1, "shading_mode": 0, "transparency": 1},
	{"blend_mode": 1, "cull_mode": 2, "disable_fog": true, "disable_receive_shadows": true, "shading_mode": 0, "transparency": 1},
	{"shading_mode": 0},
	{"billboard_keep_scale": true, "billboard_mode": 3, "shading_mode": 0, "transparency": 1, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},
	{"cull_mode": 2, "rim_enabled": true, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},
	{"billboard_mode": 1, "blend_mode": 1, "disable_fog": true, "disable_receive_shadows": true, "shading_mode": 0, "transparency": 1},
	{"shading_mode": 0, "transparency": 1},
	{"billboard_mode": 2, "shading_mode": 0, "transparency": 1},
	{"shading_mode": 0, "texture_repeat": false, "transparency": 1, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},      # the letters of a Label3D
]
const SoundLib = preload("res://scripts/games/wave_kings/sound_lib.gd")
const RaceAudio = preload("res://scripts/games/wave_kings/wave_kings_audio.gd")   # engines, water, wind
const Unlocks = preload("res://scripts/games/wave_kings/wave_kings_unlocks.gd")   # boats, riders, colors, trails
const Ghosts = preload("res://scripts/games/wave_kings/wave_kings_ghosts.gd")     # best laps that ride again
const Boats = preload("res://scripts/games/wave_kings/wave_kings_boats.gd")
const HELP := preload("res://scripts/games/wave_kings/wave_kings_help.gd")
## How to Play + stats. Not preloaded: older apps may not have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
## Tables of 2-6 people over the internet. Not preloaded: older apps lack it (then no Online).
const ONLINE_TABLE_PATH := "res://scripts/common/online_table.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # APK-side: load() guarded, older apps stay local
const SAVE_PATH := "user://wave_kings_save.json"
const PREFS_PATH := "user://wave_kings_prefs.json"
const NAME_MAX := 14
const ONLINE_MAX := 4          # people in one race (message volume)
const NET_SEND_SEC := 0.2      # each phone tells the others where its boats are this often
const WORD_WAIT := 3.0        # online: the result card waits this long for the word on the order
const PRACTICE_CLASS := 1      # Practice runs at one speed for everybody, or lap times could not be compared
const RED := Color("f0432e")
const GOLD := Color("ffd23f")
const GO := Color("35d07f")
const INK := Color("051c2b")
const SPEED_NAMES := ["Easy", "Normal", "Hard"]
## Coins for a finish, by place (times COIN_CLASS for the speed class). Coins are play money: won here, spent in the
## Garage on things that look different. Never sold.
const COIN_PLACE := [60, 45, 35, 25, 20, 15]
const COIN_CLASS := [1.0, 1.25, 1.5]
const COIN_TROPHY := [150, 80, 40]
const COIN_MEDAL := [80, 50, 30]
const TRICK_COIN := 60         # trick points for one coin

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var world
var warm                  # warm_start.gd: no freeze when the shaders are new
var pad = null            # the shared Pad (one player)
## "got" ("kind:id") = what a subscriber took from the Shop for nothing (theirs while they subscribe).
## "cups": cup id -> best final place · "medals": course id -> best lap medal (1 gold .. 3 bronze) · "best": course id
## -> best lap in Practice · "feats": counters for the earned things (tricks, ko, clean)
var prefs := {"mode": "cup", "track": 0, "cup": 0, "speed": 1, "rule": "race", "boat": "marlin", "rider": "racer", "color": "blue", "trail": "none",
	"owned_boat": [], "owned_rider": [], "owned_color": [], "owned_trail": [], "got": [], "coins": 0, "best": {}, "medals": {}, "cups": {}, "feats": {},
	"ghosts": true, "assist": true, "name": "", "starts": 0}
var cloud = null
var ghosts: Ghosts
var race_opts := {}       # what this race was started with (engine.setup's opts)
var helped := false       # a help was used in this race: it does not count for the Wins board
var had: Array = []       # what was earned when the race began (to name what is new)
var _hold := 0.0          # a race taken up again waits this many seconds
var _adopted := false     # online: this phone drives the computer's boats because the host is gone
var _away := {}           # online: id -> seconds a person has not been here
var net_looks := {}       # online: boat id -> [boat, rider, color, trail] as the other phones sent them
var _word_t := 0.0        # online: how long the card has waited for the word on the order
var mode := "cup"         # cup / race / practice / versus / online
var tbl = null            # OnlineTable; null on apps without it
var my_id := 0            # the boat this phone drives (online: seat - 1)
var net_state := {}       # online: the race everyone is in {"r" id, "track", "speed", "n" people, "k"}
var _net_send := 0.0
var track_i := 0
var cup := {}             # {"cup", "race", "points": [6]}
var started := false
var racing := false
var over_shown := false
var skin := "classic"
var views: Array = []     # SubViewport x2
var boxes: Array = []     # SubViewportContainer x2
var huds: Array = []      # Hud x2
var touch: Array = []     # TouchPad x2
var pause_btn: Button
var result: Control
var audio: RaceAudio
var medal_was := 0        # practice: the medal held when the run began
var run_pay := 0          # practice: coins won in this run
var _over_tw: Tween
## Weak built-in chips draw the 3D view smaller than the screen. How much smaller follows the frame time: sharper when
## there is time to spare, softer when it gets slow.
var _tune := false
var _sharp := 0.7
var _slow := 0.028       # the frame time lately, seconds
var _tune_t := 0.0

func _ready() -> void:
	preload("res://scripts/games/wave_kings/wave_kings_i18n.gd").install(self)
	Orientation.lock_landscape()
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		_take_prefs(d)
	_check_prefs()
	ghosts = Ghosts.new()
	add_child(ghosts)
	_build_ui()
	_test_build_name()
	_music("prepare", "techno", 0)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("wave_kings", PREFS_PATH, _progress_score, _on_cloud_progress, _merge_progress)
		add_child(cloud)

## A test build names itself: the first line of VERSION.txt beside the program, small in a corner (owner 2026-12-27: a
## visible version number on every build). Phones and the hub have no such file and show nothing.
func _test_build_name() -> void:
	if OS.has_feature("mobile") or OS.has_feature("web") or OS.has_feature("editor"):
		return
	var path := OS.get_executable_path().get_base_dir().path_join("VERSION.txt")
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var l := Label.new()
	l.text = f.get_line().strip_edges().left(60)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	l.position += Vector2(8, -6)
	layer.add_child(l)

func _take_prefs(d: Dictionary) -> void:
	for key in d:
		prefs[key] = d[key]

func _check_prefs() -> void:
	if not prefs.has("auto_gas"):
		prefs["auto_gas"] = DisplayServer.is_touchscreen_available()
	if int(prefs.get("geo", 1)) < Tracks.GEO:      # other courses since: the old lap times cannot be beaten or compared
		_to_new_courses(prefs)
	prefs.track = clampi(int(prefs.track), 0, Tracks.count() - 1)
	prefs.cup = clampi(int(prefs.cup), 0, Tracks.CUPS.size() - 1)
	prefs.speed = clampi(int(prefs.speed), 0, 2)
	for key in ["cups", "medals", "feats", "best"]:
		if not prefs.get(key) is Dictionary:
			prefs[key] = {}
	for kind in Unlocks.KINDS:
		if not prefs.get("owned_" + kind) is Array:
			prefs["owned_" + kind] = []
	if not prefs.get("got") is Array:
		prefs["got"] = []

# ---------- progress on the account ----------

## How far a player is, as one number (CloudSave keeps the copy that is further when it cannot merge).
func _progress_score(d: Dictionary) -> int:
	var n := 0
	for c in (d.get("cups", {}) as Dictionary).values():
		n += 100 * maxi(0, 5 - int(c))
	for m in (d.get("medals", {}) as Dictionary).values():
		n += 20 * maxi(0, 4 - int(m))
	for kind in Unlocks.KINDS:
		n += 20 * (d.get("owned_" + kind, []) as Array).size()
	return n + 5 * (d.get("best", {}) as Dictionary).size() + int(d.get("coins", 0)) / 100

## Two copies of the progress into one: everything won or bought on either device. The settings, and the coins (or what
## was spent on one device would come back), are those of the copy that is further.
func _merge_progress(a: Dictionary, b: Dictionary) -> Dictionary:
	if int(a.get("geo", 1)) != int(b.get("geo", 1)):      # one of them has times from the old courses
		var old: Dictionary = (a if int(a.get("geo", 1)) < int(b.get("geo", 1)) else b).duplicate(true)
		if old.get("geo", 1) != a.get("geo", 1):
			b = _to_new_courses(old)
		else:
			a = _to_new_courses(old)
	var out: Dictionary = (a if _progress_score(a) >= _progress_score(b) else b).duplicate(true)
	for d in [a, b]:
		for key in ["cups", "best", "medals"]:         # the lowest: a place, a time, a medal
			for id in (d.get(key, {}) as Dictionary):
				if not out.has(key):
					out[key] = {}
				out[key][id] = minf(float(out[key].get(id, INF)), float(d[key][id]))
		for id in (d.get("feats", {}) as Dictionary):   # the highest
			if not out.has("feats"):
				out["feats"] = {}
			out.feats[id] = maxi(int(out.feats.get(id, 0)), int(d.feats[id]))
		for key in Unlocks.KINDS.map(func(k): return "owned_" + str(k)) + ["got"]:
			for id in (d.get(key, []) as Array):
				if not out.has(key):
					out[key] = []
				if not (out[key] as Array).has(id):
					out[key].append(id)
	return out

func _to_new_courses(d: Dictionary) -> Dictionary:
	d["best"] = {}
	d["geo"] = Tracks.GEO
	return d

## The account's copy is in the file now: read it (a race under way goes on as it is).
func _on_cloud_progress() -> void:
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		_take_prefs(d)
		_check_prefs()
	if home != null and home.is_home_visible() and home.has_method("refresh"):
		home.refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, prefs)
	if cloud:
		cloud.saved()

# ---------- building ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := ColorRect.new()
	bg.color = INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gpu := RenderingServer.get_video_adapter_name()
	for i in 2:
		var vc := SubViewportContainer.new()
		vc.stretch = true
		vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vc)
		var v := SubViewport.new()
		v.own_world_3d = i == 0
		# MSAA loses the Vulkan device on older Adreno drivers (see mini_golf_3d_game.gd); weak built-in Intel chips
		# draw the 3D view smaller and smoothed instead.
		v.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in gpu and gpu.to_int() < 700) else Viewport.MSAA_2X
		if "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu):
			v.msaa_3d = Viewport.MSAA_DISABLED
			v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			v.scaling_3d_scale = _sharp
			_tune = true
		vc.add_child(v)
		boxes.append(vc)
		views.append(v)
	world = World.new()
	views[0].add_child(world)
	# a big window draws the menus larger than their own units; a real graphics card draws the race at the screen's true
	# size too
	if world.quality >= 2:
		var zoom: float = get_viewport().get_screen_transform().get_scale().x * get_global_transform_with_canvas().get_scale().x
		for v in views:
			v.scaling_3d_scale = clampf(zoom, 1.0, 1.5)
	views[1].world_3d = views[0].find_world_3d()
	for i in 2:
		var h := Hud.new()
		h.game = self
		h.player = i
		add_child(h)
		huds.append(h)
		var tp := TouchPad.new()
		tp.visible = false
		add_child(tp)
		touch.append(tp)
	if ResourceLoader.exists(PAD_PATH):
		pad = load(PAD_PATH).new()
		pad.default_layout = "stick_4"
		pad.allowed_layouts = ["stick_4", "dpad_4"]
		add_child(pad)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if pad.has_method("set_hidden"):
			pad.set_hidden("pause", true)
			pad.set_hidden("info", true)
		if pad.has_method("set_state"):
			pad.set_state("a", {"sub": tr("Gas").to_upper()})
			pad.set_state("b", {"sub": tr("Brake").to_upper()})
			pad.set_state("x", {"sub": tr("Drift").to_upper()})
			pad.set_state("y", {"sub": tr("Nitro").to_upper()})
		pad.visible = false
	pause_btn = Button.new()
	pause_btn.text = ""
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.custom_minimum_size = Vector2(98, 98)
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		pause_btn.add_theme_stylebox_override(st, none)
	pause_btn.draw.connect(_draw_pause)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pause_btn.offset_left = -49
	pause_btn.offset_right = 49
	pause_btn.offset_top = 14
	pause_btn.offset_bottom = 112
	result = Result.new()
	result.game = self
	result.visible = false
	add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	audio = RaceAudio.new()
	audio.game = self
	add_child(audio)
	views[0].audio_listener_enable_3d = true    # the chase camera hears the rivals pass
	resized.connect(_layout_views)
	_layout_views()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	if ResourceLoader.exists(ONLINE_TABLE_PATH):
		tbl = load(ONLINE_TABLE_PATH).new("wave_kings", "Wave King", _online_state)
		tbl.process_mode = Node.PROCESS_MODE_ALWAYS   # the kit pauses the tree under Home and the pause menu
		add_child(tbl)
		tbl.started.connect(_on_table_started)
		tbl.remote_state.connect(_on_remote_state)
		tbl.remote_event.connect(_on_remote_event)
		tbl.status_changed.connect(_on_table_status)
	home = HomeKit.new({
		"online": tbl,
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_colors": [Color("23d3f5"), GOLD, Color.WHITE],
		"landing_colors": [Color("0b2748"), Color("06485e")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"play_look": "wave", "play_color": Color("23d3f5"),  # STANDARDS §9.8a
		"accent": Color("23d3f5"),
		"subtitle": "Speedboats, hydroplanes and jet boats on wild water.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🏆  Championship", "action": start_cup_last},
			{"text": "🏁  Single Race", "action": start.bind("race", -1)},
			{"text": "⏱  Practice", "action": start.bind("practice", -1)},
			{"text": "👥  2 Players", "action": start.bind("versus", -1), "multi": true},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _restart,
		"options": _options,
		"options_controls": _options_controls,
		"helps": [{"text": "🚀 Full Nitro", "how": "Fills your nitro tank to the top.", "action": _help_nitro}],
		"daily_helps": true,   # the money model (2026-12-23): 1 help, back after 12 h; subscribers 5 a day
		"board": "Wins",
		"board_note": "Races you finished first, in any mode against rivals. A race with a help does not count.",
	})
	add_child(home)
	warm = Warm.new()
	add_child(warm)
	warm.card({"title": tr("Getting the water ready…"), "color": GOLD, "dark": INK, "art": "res://games/wave_kings/landing_bg.jpg"}, home)
	warm.finished.connect(_on_warm)
	home.home.visibility_changed.connect(_rest_views)
	_rest_views()
	warm.ahead(PLAIN, _ahead_steps, func(): return world.race_root(), func() -> bool: return not started)
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _layout_views() -> void:
	var two := mode == "versus" and started
	for i in 2:
		var on := i == 0 or two
		boxes[i].visible = on
		huds[i].visible = on and started and not over_shown
		for c in [boxes[i], huds[i], touch[i]]:
			c.anchor_left = 0.5 if (two and i == 1) else 0.0
			c.anchor_right = 0.5 if (two and i == 0) else 1.0
			c.anchor_top = 0.0
			c.anchor_bottom = 1.0
			c.offset_left = 2 if (two and i == 1) else 0
			c.offset_right = -2 if (two and i == 0) else 0
			c.offset_top = 0
			c.offset_bottom = 0
		touch[i].visible = on and started and not over_shown and (two or pad == null) and DisplayServer.is_touchscreen_available()
	if pad != null:
		pad.visible = started and not two and not over_shown
		pad.modulate.a = 1.0 if thumbs() else 0.0     # (a gamepad still speaks through it)

## Are there buttons under the player's thumbs (a phone)? On a PC the drawn pad stays out of sight.
func thumbs() -> bool:
	return OS.has_environment("WK_TOUCH") or DisplayServer.is_touchscreen_available()

func _draw_pause() -> void:
	var c := pause_btn.size / 2.0
	for sx in [-1.0, 1.0]:
		var r := Rect2(c + Vector2(sx * 11.0 - 6.0, -17.0), Vector2(12.0, 34.0))
		pause_btn.draw_rect(r.grow(4.0), INK)
		pause_btn.draw_rect(r, GOLD if pause_btn.is_hovered() else Color.WHITE)

func _draw_home_logo(c: Control) -> void:
	Carousel.draw_boat(c, c.size / 2.0, minf(c.size.x, c.size.y) * 0.45, 0.0)

# ---------- starting ----------

func start_cup_last() -> void:
	start_cup(int(prefs.cup))

## The hub demo: the Lakeside Cup and its courses, no online.
func _demo_locked(p_track: int) -> bool:
	return HomeKit.demo("wave_kings") and p_track != Tracks.SCHOOL and not (p_track in Tracks.CUPS[0].tracks)

func _demo_card() -> void:
	racing = false
	home.demo_home("wave_kings")

## May this cup be raced? The first one always; the next once you were in the top three of the one before.
func cup_open(i: int) -> bool:
	var key := Tracks.key_cup(i)
	return key < 0 or cup_place(key) <= 3 or cup_place(i) < 9

## Best final place in a cup (9 = not finished yet).
func cup_place(i: int) -> int:
	return int((prefs.cups as Dictionary).get(str(Tracks.CUPS[i].id), 9))

func start_cup(i: int) -> void:
	if warm.first(start_cup.bind(i)):
		return
	i = clampi(i, 0, Tracks.CUPS.size() - 1)
	if i > 0 and HomeKit.demo("wave_kings"):
		_demo_card()
		return
	while not cup_open(i):
		i = Tracks.key_cup(i)
	prefs.cup = i
	cup = {"cup": i, "race": 0, "points": [0, 0, 0, 0, 0, 0]}
	_cup_stage()
	_save_game()

## The race the cup is at now.
func _cup_stage() -> void:
	var c: Dictionary = Tracks.CUPS[int(cup.cup)]
	var r := Tracks.race_of(int(cup.cup), int(cup.race))
	_begin("cup", int(r.track), {"mirror": r.mirror, "laps": r.laps, "top": r.top, "skill": r.skill})

## p_track -1 = the course picked last.
func start(p_mode: String, p_track: int) -> void:
	if warm.first(start.bind(p_mode, p_track)):
		return
	if p_track >= 0:
		prefs.track = clampi(p_track, 0, Tracks.count() - 1)
	if p_mode != "practice" and int(prefs.track) >= Tracks.races():
		prefs.track = 0             # nobody races in the training bay
	_begin(p_mode, int(prefs.track), {"rule": str(prefs.rule)} if p_mode in ["race", "versus"] else {})

func _begin(p_mode: String, p_track: int, opts: Dictionary = {}) -> void:
	if p_mode != "online" and _demo_locked(p_track):
		_demo_card()
		return
	mode = p_mode
	track_i = p_track
	race_opts = opts
	helped = false
	had = Unlocks.earned(prefs)
	_hold = 0.0
	_adopted = false
	_away.clear()
	_word_t = 0.0
	run_pay = 0
	if mode != "online":
		prefs.mode = mode
		save_prefs()
		my_id = 0
	# an online race runs on under the pause menu: nobody can stop the clock for the others
	process_mode = Node.PROCESS_MODE_ALWAYS if mode == "online" else Node.PROCESS_MODE_INHERIT
	engine = Eng.new()
	var o := opts.duplicate()
	o["assist"] = bool(prefs.assist)
	o["types"] = _hulls(p_mode)
	if mode == "online":
		var people := clampi(int(net_state.get("n", 2)), 2, ONLINE_MAX)
		o["rule"] = "ko" if int(net_state.get("k", 0)) == 1 else "race"
		engine.setup(track_i, people, clampi(int(net_state.get("speed", 1)), 0, 2), false, 6, -1, o)
		engine.people_n = people
		var owned: Array = [my_id]
		if tbl.is_host():
			for i in range(people, engine.boats.size()):
				owned.append(i)
		engine.net_setup(owned)
		_net_send = 0.0
	elif mode == "practice":
		o["rule"] = "free"
		engine.setup(track_i, 1, PRACTICE_CLASS, true, 1, -1, o)
	else:
		var speed := int(Tracks.CUPS[int(cup.cup)].get("class", 1)) if mode == "cup" else int(prefs.speed)
		engine.setup(track_i, 2 if mode == "versus" else 1, speed, false, 6, -1, o)
		engine.people_n = 2 if mode == "versus" else 1
	_dress_boats()
	world.set_skin(skin)
	world.load_race(engine)
	if mode == "practice":
		medal_was = int(prefs.medals.get(str(engine.track.id), 0))
		ghosts.begin()
		if bool(prefs.ghosts):
			world.add_ghosts(ghosts.of(str(engine.track.id)))
	huds[0].player = my_id
	world.add_camera(my_id, null).make_current()
	if mode == "versus":
		world.add_camera(1, views[1]).make_current()
	audio.start([0, 1] if mode == "versus" else [my_id])
	started = true
	racing = true
	over_shown = false
	result.visible = false
	if _over_tw and _over_tw.is_valid():
		_over_tw.kill()
	for h in huds:
		h.reset()
	_layout_views()
	_music("play", "techno", track_i % 4)
	_show_world()
	if mode != "practice" and not warm.busy:
		SoundLib.play(self, "voice/ready", -5.0)
	if info and info.has_method("level_start"):
		info.level_start("race")

# ---------- the first look at a race (2026-12-31, warm_start.gd) ----------

## A new race is there: seen once the driver has everything it needs, a card with a bar until then.
func _show_world() -> void:
	warm.take(world.race_root(), views)

func _on_warm() -> void:
	_rest_views()
	if racing and mode != "practice" and not home.is_home_visible():
		SoundLib.play(self, "voice/ready", -5.0)

## Nobody sees the race behind the Landing: it is not drawn there.
func _rest_views() -> void:
	warm.rest(views, home.home.visible)

## First start only: the race PLAY would begin, built behind the menu piece by piece, so its shaders are there sooner.
func _ahead_steps() -> Array:
	var ti := int(prefs.track)
	if str(prefs.mode) == "cup":
		ti = int(Tracks.race_of(int(prefs.cup), 0).track)
	var e = Eng.new()
	e.setup(clampi(ti, 0, Tracks.count() - 1), 1, 1, false, 6, -1, {})
	world.set_skin(skin)
	return world.race_steps(e)

# ---------- the Garage: boats, riders, paint, coins ----------

func coins() -> int:
	return int(prefs.coins)

## Is this the player's? Free, bought, earned, or taken from the Shop by a subscriber (for as long as they subscribe).
func owns(kind: String, id: String) -> bool:
	var it: Dictionary = Unlocks.item(kind, id)
	if it.has("need"):
		return Unlocks.met(str(it.need), prefs)
	return int(it.price) == 0 or (prefs["owned_" + kind] as Array).has(id) or ((prefs.got as Array).has("%s:%s" % [kind, id]) and HomeKit.full_access())

## What they wear now: the choice, unless it is no longer theirs (a subscription that ended).
func worn(kind: String) -> String:
	var id := str(prefs[kind])
	return id if owns(kind, id) and str(Unlocks.item(kind, id).id) == id else str(Unlocks.list(kind)[0].id)

## Buys something with coins (a subscriber takes it for nothing). False when it costs more than the player has, or
## cannot be bought.
func buy(kind: String, id: String) -> bool:
	var it: Dictionary = Unlocks.item(kind, id)
	if owns(kind, id) or it.has("need"):
		return false
	if HomeKit.full_access():
		prefs.got.append("%s:%s" % [kind, id])
		choose(kind, id)
		_sfx("win")
		return true
	if coins() < int(it.price):
		return false
	prefs.coins = coins() - int(it.price)
	prefs["owned_" + kind].append(id)
	if kind == "boat":
		_stat("Boats bought")
	choose(kind, id)
	_sfx("win")
	return true

func choose(kind: String, id: String) -> void:
	if owns(kind, id):
		prefs[kind] = id
		save_prefs()

## The player's own look, as the world wants it. `other`: {kind: id} shown instead (the Shop tries things on).
func my_look(other: Dictionary = {}) -> Dictionary:
	var c := str(other.get("color", worn("color")))
	return {"boat": str(other.get("boat", worn("boat"))), "col": Unlocks.color(c), "shine": Unlocks.shines(c),
		"rider": str(other.get("rider", worn("rider"))), "trail": str(other.get("trail", worn("trail")))}

## What an earned item asks, in words, and how far one is.
func need_text(need: String) -> String:
	var goal := int(Unlocks.GOALS.get(need, 1))
	return tr(str(Unlocks.NEEDS[need])) + ("  (%d/%d)" % [mini(Unlocks.count(need, prefs), goal), goal] if goal > 1 else "")

func _feat(key: String, by: int = 1) -> void:
	prefs.feats[key] = int(prefs.feats.get(key, 0)) + by

func _earn(n: int) -> void:
	prefs.coins = coins() + n
	save_prefs()
	if info:
		info.add("Coins earned", n)

## The hull of every boat in this race: the player's own (the second player gets the same one, that is fair), the
## computer's in turn, so that all three are on the water. Online every phone works out the same ones for the computer's
## boats; those of the other people come with their first message.
func _hulls(p_mode: String) -> Array:
	var mine := str(Unlocks.item("boat", worn("boat")).type)
	var shift := int(net_state.get("r", 0)) if p_mode == "online" else track_i
	var out: Array = []
	for i in 6:
		out.append(["speed", "hydro", "jet"][posmod(shift + i, 3)])
	out[my_id if p_mode == "online" else 0] = mine
	if p_mode == "versus":
		out[1] = mine
	return out

## Who wears what in this race: the player's own things; the second player the same boat in the next paint; the
## computer's drivers the plain boat of their hull in the paints nobody took.
func _dress_boats() -> void:
	var looks := {}
	var mine := my_look()
	looks[my_id] = mine
	var free: Array = Boats.GRID.filter(func(c): return _far(c, mine.col))
	for c in [Color("f2f4f7"), Color("12c4b4")]:
		free.append(c)
	var next := 0
	if mode == "online":
		net_looks.clear()
	for id in engine.boats.size():
		if id == my_id:
			continue
		var plain: String = {"speed": "marlin", "hydro": "skate", "jet": "wasp"}[str(engine.boat(id).type)]
		looks[id] = {"boat": plain if not (mode == "versus" and id == 1) else str(mine.boat), "rider": "racer" if id % 2 == 0 else "comet", "col": free[next % free.size()]}
		next += 1
	world.looks = looks

static func _far(a: Color, b: Color) -> bool:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() > 0.3

func _restart() -> void:
	if not started:
		start_cup_last()
		return
	if mode == "online":
		if tbl.is_host():
			_net_new_race(track_i)   # everyone starts again
		return
	if mode == "cup":
		_cup_stage()
	else:
		_begin(mode, track_i, race_opts)

# ---------- practice: lap times, medals, lessons ----------

func best_time(ti: int) -> float:
	return float((prefs.best as Dictionary).get(str(Tracks.TRACKS[ti].id), 0.0))

## The medal still to win on this course: [1 gold / 2 silver / 3 bronze, seconds], or [] when gold is yours.
func next_medal(ti: int) -> Array:
	var have := int(prefs.medals.get(str(Tracks.TRACKS[ti].id), 4))
	return [have - 1, Tracks.medal_time(ti, have - 1)] if have > 1 else []

## A practice lap is over.
func _practice_lap(secs: float, h) -> void:
	var id := str(engine.track.id)
	var old := best_time(track_i)
	var best := old <= 0.0 or secs < old
	_stat("Practice laps")
	if best:
		prefs.best[id] = secs
	if ghosts.finish(id, engine.boat(0), secs) and bool(prefs.ghosts):
		if world.ghosts.is_empty():
			world.add_ghosts(ghosts.of(id))
		else:
			world.ghosts[0].raw = ghosts.of(id)[0].raw
	for g in world.ghosts:
		g.t0 = engine.t
	ghosts.begin()
	var m := Tracks.medal_of(track_i, secs)
	var had_m := int(prefs.medals.get(id, 4))
	if m > 0 and m < had_m:
		for k in range(m, had_m):      # every step up pays once
			run_pay += int(COIN_MEDAL[k - 1])
			_earn(int(COIN_MEDAL[k - 1]))
		prefs.medals[id] = m
		_stat("Lap medals")
		h.say([tr("GOLD MEDAL!"), tr("SILVER MEDAL!"), tr("BRONZE MEDAL!")][m - 1], [GOLD, Color("dfe6ee"), Color("e08a4a")][m - 1])
		_sfx("record")
		_news(h)
	elif best and old > 0.0:
		h.say(tr("NEW BEST!"), GOLD)
		_sfx("record")
	else:
		_sfx("notify")
	h.say_split(time_text(secs) + ("   %+.2f" % (secs - old) if old > 0.0 else ""), GOLD if best else Color("ff8a70"))
	save_prefs()

## Something earned in the middle of a run: say so.
func _news(h) -> void:
	for key in Unlocks.earned(prefs):
		if not had.has(key):
			had.append(key)
			var kind := str(key).get_slice(":", 0)
			h.say_split("★ " + tr("New in the Garage: %s") % tr(str(Unlocks.item(kind, str(key).get_slice(":", 1)).name)), GOLD)

## What the button is called on whatever the player holds.
func _word_of(what: String) -> String:
	if thumbs() or (pad != null and pad.has_method("gamepad_active") and pad.gamepad_active()):
		return {"trick": "X", "nitro": "Y", "back": tr("stick back"), "fwd": tr("stick forward")}[what]
	return {"trick": tr("Space"), "nitro": "Shift", "back": "Q", "fwd": "E"}[what]

## The Training Bay says what to do, just before it is needed.
func lesson(b) -> String:
	var n: int = engine.track.n
	if b.crash_t > 0.0:
		return tr("Come down with the hull level, or you crash. It costs a moment, nothing more.")
	if b.air and b.air_t > 0.25:
		if b.boost < 0.8 and b.trick < 0 and huds[0].fall_t > 0.75:
			return tr("Now! %s for a trick. It fills the nitro.") % _word_of("trick")
		return tr("Keep the hull level with the water: %s / %s") % [_word_of("back"), _word_of("fwd")]
	for r in engine.track.ramps:
		var gap := fposmod(float(r.i) - b.s + 4.0, float(n)) - 4.0
		if gap < 60.0:
			if float(r.h) > 2.0:
				return tr("A big ramp! In the air: %s for a trick, plus a direction for rolls and flips.") % _word_of("trick")
			return tr("A ramp: %s at the lip flies higher, %s stays low and fast.") % [_word_of("back"), _word_of("fwd")]
	if b.boost > 0.6 and absf(engine.track.curv[b.idx]) < 0.006:
		return tr("Your nitro is charged: hold %s.") % _word_of("nitro")
	for k in engine.track.nitro.size():
		var c: Dictionary = engine.track.nitro[k]
		if fposmod(float(c.i) - b.s, float(n)) < 70.0 and engine.t - engine.cans[k] > Eng.CAN_BACK:
			return tr("Drive through the blue can: it fills the nitro.")
	if Tracks.val(engine.track, b.s + 20.0, 1) > 0.25:
		return tr("Waves: %s puts the nose down and cuts through them.") % _word_of("fwd")
	if absf(engine.track.curv[(b.idx + 14) % n]) > 0.010:
		return tr("In a bend: hold %s and steer. The stern swings out and you turn tighter.") % _word_of("trick")
	if b.f > b.top * 0.8:
		return tr("Straight and calm: %s lifts the nose, less hull in the water, more speed.") % _word_of("back")
	return ""

## What the water ahead asks of you, said the first few times it comes.
const HINT_TIMES := 4
var _hint := ""
var _hint_kind := ""

func warn(b) -> String:
	if b.crash_t > 0.0 or b.air or b.finished:
		return ""
	var tr_: Dictionary = engine.track
	var n: int = tr_.n
	var kind := ""
	for f in tr_.falls:
		if posmod(int(f.i) - b.idx, n) < 70:
			kind = "falls"
	for w in tr_.whirls:
		if kind == "" and posmod(int(w.i) - b.idx, n) < 60:
			kind = "whirl"
	if kind == "" and b.rough:
		kind = "shallow"
	if kind == "" and Tracks.val(tr_, b.s + 24.0, 4) > 0.4:
		kind = "white"
	if kind == "" and Tracks.val(tr_, b.s + 20.0, 1) > 0.6:
		kind = "waves"
	if kind != _hint_kind:
		_hint_kind = kind
		_hint = ""
		if kind != "":
			var key := "hint_" + kind
			var seen := int(prefs.get(key, 0))
			if seen < HINT_TIMES:
				prefs[key] = seen + 1
				_hint = {"falls": tr("Waterfall ahead! Fly off straight and keep the hull level."), "whirl": tr("Whirlpool: it pulls you in. Go round it with speed."),
					"shallow": tr("Too shallow here: back to the deep water."), "white": tr("Rapids: %s cuts through, and watch the rocks.") % _word_of("fwd"),
					"waves": tr("Big waves: %s keeps the nose down, or the wind gets under it.") % _word_of("fwd")}[kind]
	return _hint

# ---------- online (2 to 4 people, one phone each) ----------
# The host picks the course and the speed class, opens a table (OnlineTable: code, seats, Start) and tells everyone
# the race {"r", "track", "speed", "n", "k"}; a new "r" starts that race on every phone. Seat n drives boat n - 1; the
# host's phone also drives the computer's boats. While racing each phone sends its boats every NET_SEND_SEC ("k"). At
# the end the host's order counts ("fin"). Nothing is stored.

## Added to the course's number on the way: the courses changed shape (Tracks.GEO), and a phone with the old ones
## then says "newer version" instead of driving through the trees.
const NET_GEO := (Tracks.GEO - 1) * 100

func online_host(p_track: int) -> void:
	if tbl == null:
		return
	if HomeKit.demo("wave_kings"):
		home.open_full("wave_kings")
		return
	prefs.track = clampi(p_track, 0, Tracks.races() - 1)
	save_prefs()
	net_state = {}
	tbl.host_table(ONLINE_MAX, tr(str(Tracks.TRACKS[int(prefs.track)].name)) + " · " + tr(SPEED_NAMES[int(prefs.speed)]))

func online_join() -> void:
	if HomeKit.demo("wave_kings"):
		home.open_full("wave_kings")
		return
	if tbl != null:
		net_state = {}
		tbl.open_lobby()

func has_online() -> bool:
	return tbl != null

func _online_state() -> Dictionary:
	return net_state

func _on_table_started(my_player: int) -> void:
	my_id = clampi(my_player - 1, 0, ONLINE_MAX - 1)
	home.hide_home()
	if tbl.is_host() and not tbl.adopting:
		_net_new_race(int(prefs.track))
	elif net_state.is_empty():
		_net_wait_screen()

## Host: a new race for the whole table.
func _net_new_race(p_track: int) -> void:
	net_state = {"r": int(Time.get_unix_time_from_system()) % 100000000, "track": p_track + NET_GEO, "speed": int(prefs.speed), "n": clampi(tbl.players().size(), 2, ONLINE_MAX), "k": 1 if str(prefs.rule) == "ko" else 0}
	_begin("online", p_track)
	tbl.push_state()

func _on_remote_state(st: Dictionary) -> void:
	if not st.has("r") or int(st.r) == int(net_state.get("r", -1)):
		return
	if my_id >= clampi(int(st.get("n", 2)), 2, ONLINE_MAX):
		return   # no boat for this seat
	var ti := int(st.get("track", 0)) - NET_GEO
	if ti >= Tracks.races() or ti < 0:   # the host's game has courses this one does not know, or the ones from before
		home.hide_home()
		result.show_lines(tr("Multiplayer"), tr("The host has a newer version. Update the game.") if ti >= 0 else tr("The host has an older version. Ask them to update the game."), [], "")
		return
	net_state = {"r": int(st.r), "track": ti + NET_GEO, "speed": clampi(int(st.get("speed", 1)), 0, 2), "n": clampi(int(st.get("n", 2)), 2, ONLINE_MAX), "k": int(st.get("k", 0))}
	home.hide_home()
	_begin("online", ti)

## A guest before the host's race has arrived: the result card says so.
func _net_wait_screen() -> void:
	result.show_lines(tr("Multiplayer"), tr("Waiting for the host…"), [], "")

func _on_remote_event(event: String, _from: int, p: Dictionary) -> void:
	if mode != "online" or engine == null or not engine.net or int(p.get("r", -1)) != int(net_state.get("r", -2)):
		return
	match event:
		"k":
			if p.get("s") is Array:
				engine.net_apply(p.s)
			if p.get("o") is Array:
				engine.net_ko(p.o)
			if p.get("f") is Array:
				_net_hear(p.f)
			# that person's boat, rider and paint ride along
			var id := _from - 1
			if id >= 0 and id != my_id and id < engine.boats.size() and engine.boat(id).human and p.get("l") is Array and p.l.size() == 4:
				var look: Array = p.l.map(func(x): return str(x))
				if net_looks.get(id) != look:
					net_looks[id] = look
					engine.boat(id).type = str(Unlocks.item("boat", look[0]).type)
					world.set_look(id, str(Unlocks.item("boat", look[0]).id), Unlocks.color(look[2]), {"shine": Unlocks.shines(look[2]), "rider": str(Unlocks.item("rider", look[1]).id), "trail": str(Unlocks.item("trail", look[3]).id)})
		"fin":
			if _from == 1 and p.get("o") is Array:
				_net_hear([1, p.o, p.t if p.get("t") is Array else []])

## The word on the final order (engine.net_word): a card that is up already is written again.
func _net_hear(w: Array) -> void:
	if engine.net_hear(w) and over_shown:
		_net_card(false)

## The same for phones whose game does not know the word yet: they listen to "fin" only, and only from the host.
func _net_fin() -> void:
	if tbl.is_host():
		var w: Array = engine.net_word(my_id + 1)
		tbl.send_event("fin", {"r": int(net_state.get("r", 0)), "o": w[1], "t": w[2]})

func _on_table_status() -> void:
	if mode == "online" and started and tbl != null and not tbl.host_here() and not tbl.is_host() and huds.size() > 0:
		huds[0].say(tr("The host left"), RED)

## The host's phone drives the computer's boats. When it is gone the first person still there takes them over, so the
## race goes on; back again, it gets them back. Somebody away for 8 seconds is out of this race.
func _net_care(dt: float) -> void:
	var people := clampi(int(net_state.get("n", 2)), 2, ONLINE_MAX)
	for id in people:
		if id == my_id:
			continue
		var here: bool = tbl.here(id + 1)
		_away[id] = 0.0 if here else float(_away.get(id, 0.0)) + dt
		if float(_away[id]) > 8.0:
			engine.net_leave(id)
	if tbl.is_host():
		return
	var take := false
	if not tbl.host_here():
		var first := -1
		for id in range(people):
			if first < 0 and (id == my_id or tbl.here(id + 1)):
				first = id
		take = first == my_id
	if take != _adopted:
		_adopted = take
		if take:
			engine.adopt(people)
		else:
			engine.release(people)

func _net_frame(dt: float) -> void:
	_net_care(dt)
	_net_send -= dt
	if _net_send <= 0.0:
		_net_send = NET_SEND_SEC
		tbl.send_event("k", {"r": int(net_state.get("r", 0)), "s": engine.net_pack(), "o": engine.ko_log, "l": [worn("boat"), worn("rider"), worn("color"), worn("trail")], "f": engine.net_word(my_id + 1)})

## Is this boat driven on this phone by a person?
func is_mine(id: int) -> bool:
	if mode == "online":
		return id == my_id
	return id < (2 if mode == "versus" else 1)

# ---------- a cup, kept and taken up again ----------

func _load_saved_game() -> void:
	if warm.first(_load_saved_game):
		return
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not d.has("points"):
		start_cup_last()
		return
	var ci := _saved_cup(d)
	if ci > 0 and HomeKit.demo("wave_kings"):
		_demo_card()
		return
	cup = {"cup": ci, "race": clampi(int(d.get("race", 0)), 0, Tracks.CUPS[ci].tracks.size() - 1), "points": []}
	for i in 6:
		cup.points.append(int(d.points[i]) if i < (d.points as Array).size() else 0)
	_cup_stage()
	# in the middle of a race: everybody back where they were, and three seconds to take hold of the wheel
	if d.get("snap") is Dictionary and int(d.snap.get("track", -1)) == track_i and engine.restore(d.snap):
		_hold = 3.0
		helped = bool(d.get("helped", false))
		world.update(0.0)
		world.snap_cameras()

func _save_game() -> void:
	if not started or mode != "cup" or cup.is_empty():
		return
	if engine != null and engine.done and not over_shown:
		_show_result()      # left in the moment between the flag and the result: it counts
		return
	if int(cup.race) >= Tracks.CUPS[int(cup.cup)].tracks.size():
		return
	var d := cup.duplicate(true)
	d["cid"] = str(Tracks.CUPS[int(cup.cup)].id)
	if racing and engine.t > 0.0 and not engine.done:
		d["snap"] = engine.snapshot()
		d.snap["track"] = track_i
		d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

## Which cup a save is about: by its name.
func _saved_cup(d: Dictionary) -> int:
	return Tracks.cup_index(str(d.get("cid", "")))

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary):
		return ""
	var c: Dictionary = Tracks.CUPS[_saved_cup(d)]
	return tr(str(c.name)) + "  " + tr("Race %d/%d") % [int(d.get("race", 0)) + 1, c.tracks.size()]

func _play_text() -> String:
	match str(prefs.mode):
		"cup":
			return tr(str(Tracks.CUPS[int(prefs.cup)].name))
		"versus":
			return tr("2 Players")
		"practice":
			return tr("Practice") + "  " + tr(str(Tracks.TRACKS[int(prefs.track)].name))
	return tr(str(Tracks.TRACKS[int(prefs.track)].name))

## PLAY on the Landing with no saved cup: whatever was played last.
func start_last() -> void:
	if str(prefs.mode) == "cup":
		start_cup_last()
	else:
		start(str(prefs.mode), -1)

static func time_text(secs: float) -> String:
	return "%d:%05.2f" % [int(secs / 60.0), fmod(secs, 60.0)]

func ordinal(place: int) -> String:
	return tr(["%dst", "%dnd", "%drd", "%dth"][clampi(place - 1, 0, 3)]) % place

func boat_color(id: int) -> Color:
	return world.look_of(id).col

func boat_name(id: int) -> String:
	if mode == "online" and id != my_id and engine.boat(id).human:
		var other := str(tbl.name_of(id + 1))
		return other if other != "" and not other.contains("@") else tr("Player %d") % (id + 1)   # nobody's email on a screen
	if is_mine(id):
		return my_name() if id == my_id else tr("Player %d") % (id + 1)
	return Eng.NAMES[id % Eng.NAMES.size()] if id > 0 else "Gully"

## The player's name in the results: the one typed in Options, else the account's, never an email address; "You" for a
## guest without a name.
func my_name() -> String:
	if str(prefs.name) != "":
		return str(prefs.name)
	var auth := get_node_or_null("/root/Auth")
	if auth and auth.has_method("get_display_name") and auth.is_logged_in():
		var n := str(auth.get_display_name()).strip_edges()
		if n != "" and n != "Player" and not n.contains("@"):
			return n
	return tr("You")

func _pick_name(txt: String) -> void:
	txt = txt.strip_edges().left(NAME_MAX)
	prefs.name = "" if txt.contains("@") else txt
	save_prefs()

# ---------- every frame ----------

func _process(delta: float) -> void:
	if not started or engine == null or home == null or home.is_home_visible():
		if audio.on:
			audio.stop()
		return
	var dt := minf(delta, 0.05)
	if mode == "online":
		dt = minf(delta, 0.25)   # the clock is shared: a slow frame may not slow this phone's race
	if warm.busy and mode != "online":      # its shaders are being made: the race has not begun
		if audio.on:
			audio.stop()
		return
	if _hold > 0.0:      # taken up again: 3, 2, 1
		_hold -= dt
		world.update(dt)
		return
	var steps := clampi(int(ceil(dt / 0.021)), 1, 12)
	for s in steps:
		for p in (2 if mode == "versus" else 1):
			_read_input(p)
		engine.step(dt / steps)
		_events()
		if mode == "practice" and engine.t >= 0.0:
			ghosts.record(engine.boat(0), engine.t - engine.boat(0).lap_t0)
	if mode == "online":
		_net_frame(dt)
		if warm.busy:
			return           # the others race on; nothing to see here yet
	world.update(dt)
	audio.frame(dt, over_shown)
	if _tune:
		_tune_sharpness(delta)
	if Input.is_action_just_pressed("pad_pause") if InputMap.has_action("pad_pause") else false:
		_on_pause()

func _tune_sharpness(delta: float) -> void:
	_slow = lerpf(_slow, minf(delta, 0.15), 0.06)
	_tune_t += delta
	if _tune_t < 2.5:
		return
	_tune_t = 0.0
	var want := _sharp
	if _slow > 0.037:
		want = maxf(0.55, _sharp - 0.08)
	elif _slow < 0.022:
		want = minf(0.86, _sharp + 0.08)
	if want != _sharp:
		_sharp = want
		for v in views:
			v.scaling_3d_scale = want

func _key(code: int) -> bool:
	return Input.is_physical_key_pressed(code)

func _read_input(p: int) -> void:
	var b = engine.boat(my_id if mode == "online" else p)
	if get_tree().paused:   # online under the pause menu: hands off
		b.in_steer = 0.0
		b.in_lean = 0.0
		b.in_gas = false
		b.in_brake = false
		b.in_trick = false
		b.in_boost = false
		return
	var steer := 0.0
	var lean := 0.0          # - back, + forward
	var gas := false
	var brake := false
	var trick := false
	var nitro := false
	if mode == "versus":
		if p == 0:
			steer = float(_key(KEY_D)) - float(_key(KEY_A))
			gas = _key(KEY_W)
			brake = _key(KEY_S)
			lean = float(_key(KEY_E)) - float(_key(KEY_Q))
			trick = _left_shift
			nitro = _key(KEY_F)
		else:
			steer = float(_key(KEY_RIGHT)) - float(_key(KEY_LEFT))
			gas = _key(KEY_UP)
			brake = _key(KEY_DOWN)
			lean = float(_key(KEY_PERIOD)) - float(_key(KEY_COMMA))
			trick = _right_shift
			nitro = _key(KEY_ENTER) or _key(KEY_KP_ENTER)
		var sticks := Input.get_connected_joypads()
		var dev: int = sticks[p] if sticks.size() > 1 else (sticks[0] if sticks.size() == 1 and p == 1 else -1)
		if dev >= 0:
			var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
			if v.length() > 0.22:
				steer += v.x
				lean -= v.y
			gas = gas or Input.is_joy_button_pressed(dev, JOY_BUTTON_A) or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.4
			brake = brake or Input.is_joy_button_pressed(dev, JOY_BUTTON_B) or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.4
			trick = trick or Input.is_joy_button_pressed(dev, JOY_BUTTON_X)
			nitro = nitro or Input.is_joy_button_pressed(dev, JOY_BUTTON_Y)
	else:
		steer = float(_key(KEY_RIGHT) or _key(KEY_D)) - float(_key(KEY_LEFT) or _key(KEY_A))
		gas = _key(KEY_UP) or _key(KEY_W)
		brake = _key(KEY_DOWN) or _key(KEY_S)
		lean = float(_key(KEY_E)) - float(_key(KEY_Q))
		trick = _key(KEY_SPACE)
		nitro = Input.is_key_pressed(KEY_SHIFT) or _key(KEY_ENTER)
		# the pad also answers to W A S D: its stick counts only when a finger or a gamepad moves it
		if pad != null and pad.visible and (thumbs() or (pad.has_method("gamepad_active") and pad.gamepad_active())):
			var v: Vector2 = pad.get_vector("move")
			steer += v.x
			lean -= v.y
			gas = gas or pad.is_down("a") or (pad.has_method("gamepad_active") and pad.gamepad_active() and pad.is_down("fire"))
			brake = brake or pad.is_down("b")
			trick = trick or pad.is_down("x")
			nitro = nitro or pad.is_down("y")
	if b.air and brake:      # nothing to brake against up there: Down lifts the nose
		lean -= 1.0
	var tp: TouchPad = touch[p]
	var auto := bool(prefs.auto_gas)
	if tp.visible:
		steer += tp.steer()
		lean += tp.lean()
		trick = trick or tp.down("trick")
		nitro = nitro or tp.down("nitro")
		if engine.t < 0.0:
			gas = gas or not tp.fingers.is_empty()
		auto = true
	if auto and engine.t >= 0.0 and not brake:
		gas = true
	b.in_steer = clampf(steer, -1.0, 1.0)
	b.in_lean = clampf(lean, -1.0, 1.0)
	b.in_gas = gas
	b.in_brake = brake
	b.in_trick = trick
	b.in_boost = nitro

var _right_shift := false
var _left_shift := false

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.keycode == KEY_SHIFT:
		if e.location == KEY_LOCATION_RIGHT:
			_right_shift = e.pressed
		else:
			_left_shift = e.pressed

func _events() -> void:
	for ev in engine.events:
		var who := int(ev[1])
		var mine: bool = who >= 0 and is_mine(who)
		var h: Hud = (huds[0] if mode == "online" else huds[who]) if mine else null
		match str(ev[0]):
			"count":
				audio.shot("beep", -6.0)
			"go":
				audio.shot("beep_go", -5.0)
				SoundLib.play(self, "impact/metal_heavy", -7.0)       # the gate opens
				if engine.rule != "free":
					audio.shot("cheer", -10.0)
				prefs["starts"] = mini(int(prefs.get("starts", 0)) + 1, 99)
			"redline":
				if h:
					h.say(tr("TOO MANY REVS!"), RED)
					audio.backfire(-3.0)
			"spin_start":
				if h:
					h.say(tr("PROP SLIP!"), RED)
					audio.backfire(-2.0)
			"rocket":
				if h:
					h.say(tr("ROCKET START!"), GOLD)
					audio.nitro(0.8)
					_stat("Rocket starts")
			"holeshot":
				if h and engine.rule != "free":
					h.say(tr("HOLESHOT!"), GOLD)
					_stat("Holeshots")
			"check":
				if h and engine.rule != "free":
					var gap := float(ev[2][1])
					var word := (tr("Checkpoint %d") % (int(ev[2][0]) + 1)).to_upper()
					h.say_split(word + "   " + (time_text(engine.t) if gap <= 0.0 else "+%.2f" % gap), GOLD if gap <= 0.0 else Color("ff8a70"))
					audio.shot("chime", -7.0)
					if engine.track.way and int(ev[2][0]) == engine.track.checks.size() - 1:
						h.say(tr("FINAL STRETCH!"), GOLD)
			"again":
				if h:                           # practice, one way: back at the gate for another run
					ghosts.begin()
					for g in world.ghosts:
						g.t0 = engine.t
					world.snap_cameras()
			"splash":
				if h:
					audio.shot("splash", clampf(-14.0 + float(ev[2]) * 0.5, -14.0, 0.0))
			"trick_go":
				if h:
					audio.shot("whoosh", -8.0)
			"land":
				if h:
					var hit := float(ev[2][0])
					audio.shot("land", clampf(-18.0 + hit * 1.2, -18.0, -1.0), clampf(1.15 - hit * 0.02, 0.7, 1.15))
					world.shake(who, clampf((hit - 6.0) * 0.05, 0.0, 0.7))
					if bool(ev[2][1]) and float(ev[2][2]) > 0.9 and h.trick_t <= 0.0:
						h.say_split(tr("CLEAN LANDING") + "   %.1f s" % float(ev[2][2]), GO)
			"trick":
				if h:
					var names: Array = (ev[2][0] as Array).map(func(i): return tr(str(Eng.TRICKS[int(i)][0])))
					h.say_trick(names, int(ev[2][1]))
					var on = engine.boat(who)
					world.light.ring(Vector3(on.pos.x, on.y, on.pos.y), Color(1.0, 0.78, 0.25), clampf(0.7 + int(ev[2][1]) / 900.0, 0.7, 1.8))
					SoundLib.play(self, "reward/powerup", -7.0)
					if int(ev[2][1]) >= 500 and engine.rule != "free":      # the shore saw that
						audio.shot("cheer", clampf(-17.0 + int(ev[2][1]) / 150.0, -17.0, -7.0), randf_range(0.95, 1.08))
					_feat("tricks", names.size())
					_stat("Tricks landed", names.size())
					var flips: int = (ev[2][0] as Array).filter(func(i): return int(i) in [Eng.BACKFLIP, Eng.FRONTFLIP, Eng.ROLL, Eng.DOUBLE, Eng.CORK]).size()
					if flips > 0:
						_stat("Flips landed", flips)
					if info and info.has_method("high"):
						info.high("Best jump (points)", int(ev[2][1]))
			"can":
				if h:
					h.tank_pop = 0.7
					SoundLib.play(self, "reward/powerup", -9.0)
			"full":
				if h:
					h.tank_pop = 1.0
					SoundLib.play(self, "reward/coin_plingy", -8.0)
			"crash":
				if h:
					h.say({"blow": tr("BLOWN OVER!"), "trick": tr("NOT FINISHED!"), "nose": tr("NOSE FIRST!"), "rock": tr("ROCKS!"), "edge": tr("INTO THE BANK!")}.get(str(ev[2]), tr("OUCH!")), RED)
					audio.shot("crash", -2.0)
					world.shake(who, 0.9)
			"edge":
				if h and audio.may_knock():
					audio.shot("brush", clampf(-14.0 + float(ev[2]), -14.0, -3.0))
					if float(ev[2]) > 5.0:              # the bumper at the edge is felt, not only heard
						world.shake(who, clampf(float(ev[2]) / 30.0, 0.15, 0.5))
						audio.shot("thud", clampf(-13.0 + float(ev[2]) * 0.5, -13.0, -2.0), randf_range(0.9, 1.1))
			"bump":
				if h or is_mine(int(ev[2])):
					if audio.may_knock():
						SoundLib.play(self, "impact/metal_medium", -10.0)
			"lap":
				if h:
					if mode == "practice":
						_practice_lap(float(ev[2][1]), h)
					else:
						var lap := int(ev[2][0]) + 1
						h.say(tr("FINAL LAP!") if lap == engine.laps else tr("LAP %d/%d") % [lap, engine.laps], GOLD)
						if lap == engine.laps:
							SoundLib.play(self, "impact/bell_heavy", -4.0)
						else:
							_sfx("notify")
			"finish":
				if h:
					h.say(tr("FINISH!"), GOLD)
					_sfx("win" if engine.boat(who).place <= 3 else "draw")
					if engine.rule != "free":
						audio.shot("cheer", -4.0 if engine.boat(who).place <= 3 else -12.0)
						if engine.boat(who).place == 1:
							SoundLib.play(self, "voice/winner", -4.0)
				if mine and who < world.boats.size():
					World.Fx.confetti(world, world.boats[who])
			"left":
				if mode == "online" and engine.boat(who).human:
					huds[0].say(tr("%s left") % boat_name(who), RED)
			"knocked":
				if h:
					h.say(tr("KNOCKED OUT!"), RED)
					_sfx("lose")
				else:
					for hh in huds:
						hh.say(tr("%s is out!") % boat_name(who), GOLD)
					_sfx("notify")
			"over":
				racing = false
				if mode == "online":
					_net_fin()
				_over_tw = create_tween()
				_over_tw.tween_interval(2.2)
				_over_tw.tween_callback(_show_result)
	engine.events.clear()

# ---------- the end of a race ----------

func _stat(key: String, by: int = 1) -> void:
	if info:
		info.add(key, by)

func _race_lines() -> Array:
	var lines: Array = []
	var order: Array = engine.results()
	for i in order.size():
		var b = engine.boat(order[i])
		lines.append({"place": i + 1, "id": order[i], "text": tr("OUT") if engine.final_time(b) < 0.0 else time_text(engine.final_time(b))})
	return lines

## Online: the order as the host saw it. `first`: the race has just ended (it counts, once).
func _net_card(first: bool) -> void:
	var note := "" if tbl.is_host() else tr("Waiting for the host…")
	var lines := _race_lines()
	var next_text := tr("NEXT RACE") if tbl.is_host() else ""
	if first:
		_finish_card(tr(str(engine.track.name)), note, lines, next_text, int(COIN_PLACE[clampi(engine.results().find(my_id), 0, 5)]))
	else:
		result.show_lines(tr(str(engine.track.name)), note, lines + result.lines.filter(func(l): return int(l.id) < 0), next_text)

func _show_result() -> void:
	if over_shown:
		return
	if mode == "online" and engine.net_word(my_id + 1).is_empty() and _word_t < WORD_WAIT:
		_word_t += 0.2          # coins and "Online wins" go by the word: a moment more for it
		_over_tw = create_tween()
		_over_tw.tween_interval(0.2)
		_over_tw.tween_callback(_show_result)
		return
	over_shown = true
	var me = engine.boat(my_id)
	if mode == "online":
		_net_fin()
		_stat("Online races")
		if info:
			info.result("win" if engine.results()[0] == my_id else "loss", true)   # counts "Online wins"
		_net_card(true)
		return
	var order: Array = engine.results()
	var lines := _race_lines()
	var head := tr(str(engine.track.name))
	var next_text := tr("RACE AGAIN")
	var note := ""
	var trophy := ""
	var pay := 30
	if mode == "versus":
		_stat("2-player races")
	else:
		pay = int(round(float(COIN_PLACE[clampi(order.find(0), 0, 5)]) * (1.0 + 0.15 * int(cup.cup) if mode == "cup" else float(COIN_CLASS[clampi(engine.speed_class, 0, 2)]))))
		_stat("Races")
		if me.place <= 3:
			_stat("Podiums")
		if me.place == 1:
			if me.crashes == 0:
				_feat("clean")
				_stat("Clean wins")
			if engine.rule == "ko":
				_feat("ko")
				_stat("Knockouts won")
		if info and not (helped and me.place == 1):   # a win with a help stays off the board
			info.result("win" if me.place == 1 else "loss")   # counts "Wins" itself
	if mode == "cup":
		for i in order.size():
			cup.points[order[i]] = int(cup.points[order[i]]) + int(Eng.GP_POINTS[i])
			lines[i].text += "   +%d" % int(Eng.GP_POINTS[i])
		cup.race = int(cup.race) + 1
		var c: Dictionary = Tracks.CUPS[int(cup.cup)]
		if int(cup.race) < c.tracks.size():
			next_text = tr("NEXT RACE")
			_save_game()
		else:
			# the cup is over: the table by points
			var ids := [0, 1, 2, 3, 4, 5]
			ids.sort_custom(func(a, b): return int(cup.points[a]) > int(cup.points[b]) or (int(cup.points[a]) == int(cup.points[b]) and a < b))
			lines.clear()
			for i in ids.size():
				lines.append({"place": i + 1, "id": ids[i], "text": tr("%d pts") % int(cup.points[ids[i]])})
			head = tr(str(c.name))
			var rank := ids.find(0) + 1
			var ci := int(cup.cup)
			var shut := range(Tracks.CUPS.size()).filter(func(i): return not cup_open(i))
			prefs.cups[str(c.id)] = mini(cup_place(ci), rank)
			save_prefs()
			if cloud and cloud.has_method("report_completion"):
				cloud.report_completion(range(Tracks.CUPS.size()).filter(func(i): return cup_place(i) <= 3).size(), Tracks.CUPS.size())
			for i in shut:
				if cup_open(i):
					lines.append({"place": 0, "id": -1, "text": tr("%s is open") % tr(str(Tracks.CUPS[i].name))})
			note = [tr("GOLD TROPHY!"), tr("SILVER TROPHY!"), tr("BRONZE TROPHY!")][rank - 1] if rank <= 3 else ""
			if rank <= 3:
				trophy = "cup_%s_%s" % [c.id, ["gold", "silver", "bronze"][rank - 1]]
				pay += int(round(int(COIN_TROPHY[rank - 1]) * (1.0 + 0.2 * ci)))
			if rank == 1:
				_stat("Cups won")
			_sfx("win" if rank <= 3 else "draw")
			next_text = tr("NEXT CUP") if _cup_after() >= 0 else tr("RACE AGAIN")
			SaveUtil.delete(SAVE_PATH)
	_finish_card(head, note, lines, next_text, pay, trophy)

## The cup that comes next and may be raced, or -1.
func _cup_after() -> int:
	var on := int(cup.cup) + 1
	return on if on < Tracks.CUPS.size() and cup_open(on) and not HomeKit.demo("wave_kings") else -1

## Coins, and what this race has earned, at the foot of the card.
func _finish_card(head: String, note: String, lines: Array, next_text: String, pay: int, trophy: String = "") -> void:
	for key in Unlocks.earned(prefs):
		if not had.has(key):
			had.append(key)
			var kind := str(key).get_slice(":", 0)
			lines.append({"place": 0, "id": -1, "gold": true, "text": "★ " + tr("New in the Garage: %s") % tr(str(Unlocks.item(kind, str(key).get_slice(":", 1)).name))})
			_sfx("record")
	var tricks: int = mini(int(engine.boat(my_id).trick_pts) / TRICK_COIN, 60)
	if tricks > 0:
		pay += tricks
	if pay > 0:
		_earn(pay)
		lines.append({"place": 0, "id": -1, "text": tr("+%d coins") % pay + ("   " + tr("(tricks %d)") % tricks if tricks > 0 else "")})
	result.show_lines(head, note, lines, next_text, trophy)
	_layout_views()

## The result card's green button.
func on_next() -> void:
	if mode == "online" or (tbl != null and tbl.is_online()):
		if tbl.is_host() and started:
			_net_new_race((track_i + 1) % Tracks.races())   # the table tours the courses
		return
	result.visible = false
	if mode == "cup":
		if int(cup.race) >= Tracks.CUPS[int(cup.cup)].tracks.size():
			start_cup(_cup_after() if _cup_after() >= 0 else int(cup.cup))
		else:
			_cup_stage()
		return
	_begin(mode, track_i, race_opts)

func on_result_home() -> void:
	home.go_home()

# ---------- pause, options, helps, skins ----------

func _on_pause() -> void:
	if not started or result.visible:
		return
	if pad != null and pad.has_method("release_all"):
		pad.release_all()
	_save_game()
	home.pause()

func _options_controls(body: VBoxContainer) -> void:
	body.add_child(home.section(tr("Accelerate by itself")))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.auto_gas) else 1, _pick_flag.bind("auto_gas")))

func _options(body: VBoxContainer) -> void:
	body.add_child(home.section(tr("Your name")))
	var nm := LineEdit.new()
	nm.text = str(prefs.name)
	nm.placeholder_text = my_name()
	nm.max_length = NAME_MAX
	nm.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.custom_minimum_size = Vector2(0, 64)
	nm.add_theme_font_size_override("font_size", 26)
	var line := StyleBoxFlat.new()       # a line to write on, no frame
	line.bg_color = Color(0, 0, 0, 0)
	line.border_width_bottom = 3
	line.border_color = Color(1, 1, 1, 0.35)
	for st in ["normal", "focus"]:
		nm.add_theme_stylebox_override(st, line)
	nm.text_changed.connect(_pick_name)
	body.add_child(nm)
	body.add_child(home.section(tr("Race speed")))
	body.add_child(home.choice_row(SPEED_NAMES, int(prefs.speed), _pick_speed))
	body.add_child(home.section(tr("Balance help in the air")))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.assist) else 1, _pick_flag.bind("assist")))
	body.add_child(home.section(tr("Ghost in Practice")))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.ghosts) else 1, _pick_flag.bind("ghosts")))

func _pick_speed(i: int) -> void:
	prefs.speed = i
	save_prefs()

func _pick_flag(i: int, key: String) -> void:
	prefs[key] = i == 0
	save_prefs()
	if key == "assist" and engine != null:
		for b in engine.boats:
			if b.human:
				b.assist = i == 0

## 🚀 help: a full tank of nitro.
func _help_nitro() -> bool:
	if not racing or engine == null or engine.t < 0.0 or mode in ["online", "versus", "practice"]:
		return false      # against people, or for a lap time: no helps
	var b = engine.boat(0)
	if b.boost > 0.95 or b.finished or b.out:
		return false
	b.boost = 1.0
	huds[0].tank_pop = 1.0
	helped = true
	return true

## Classic: each course in its own light. Voodoo: every course at a witching hour, skull helmets, green neon.
func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		if not started:       # a race warm_start.gd made behind the menu: gone, not dressed anew
			warm.stop()
			world.engine = null
		world.set_skin(skin)
		if started and engine != null:
			if mode == "practice" and bool(prefs.ghosts):
				world.add_ghosts(ghosts.of(str(engine.track.id)))
				for g in world.ghosts:
					g.t0 = engine.boat(0).lap_t0
			world.add_camera(my_id, null).make_current()
			if mode == "versus":
				world.add_camera(1, views[1]).make_current()
			_show_world()

func _current_skin() -> String:
	return skin

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if what == "play":
		m.play(style, self, index, fade)
	elif what == "prepare" and m.has_method("prepare"):
		m.prepare(style, index)

# ---------- for screenshots and reviews (tools/shot.gd "call:review_..."), after PLAY ----------

func review_play() -> void:
	home.play_now(start_last)

func review_skull() -> void:
	home._on_skin_pick(1)

var _review_menu: Node = null

func _menu() -> Node:
	if _review_menu == null:
		var todo: Array = [self]
		while not todo.is_empty() and _review_menu == null:
			var n: Node = todo.pop_back()
			if n.has_method("_refresh_garage"):
				_review_menu = n
			todo.append_array(n.get_children())
	return _review_menu

## Review: a menu screen by name ("cup", "track", "practice", "garage" ...).
func review_screen(id: String) -> void:
	_menu().pick_mode = "practice" if id == "practice" else "race"
	home.go_screen("track" if id == "practice" else id)

func review_auto() -> void:
	if engine != null:
		for b in engine.boats:
			b.human = false

## Online: the computer drives this phone's own boat (tests).
func review_auto_mine() -> void:
	engine.boat(my_id).human = false

## Review: any mode and course by number, the computer driving, `secs` seconds already raced.
func review_track(p_mode: String = "race", i: int = 0, secs: float = 0.0, opts: Dictionary = {}) -> void:
	_begin(p_mode, clampi(i, 0, Tracks.count() - 1), opts)
	engine.t = -0.2
	review_auto()
	var left := secs
	while left > 0.0:
		engine.step(1.0 / 60.0)
		_events()
		if mode == "practice":
			ghosts.record(engine.boat(0), engine.t - engine.boat(0).lap_t0)
		left -= 1.0 / 60.0
	world.update(2.0)

func review_env() -> void:
	review_track("race", int(OS.get_environment("WK_TRACK")), float(OS.get_environment("WK_SECS")))

func review_versus() -> void:
	review_track("versus", 0, 8.0)

func review_practice() -> void:
	review_track("practice", Tracks.SCHOOL, 4.0)

## Review: the card after a cup's last race.
func review_cup_over() -> void:
	start_cup(0)
	cup.race = 2
	cup.points = [20, 14, 10, 6, 4, 2]
	_cup_stage()
	engine.t = 60.0
	for i in 6:
		var b = engine.boat(i)
		b.finished = true
		b.finish_time = 60.0 + i
		b.place = i + 1
	engine.finish_count = 6
	engine._end_race()

# ---------- touch buttons for one half of a split screen ----------

## Left thumb: ◀ ▶, and slide it up / down to lean. Right thumb: DRIFT and NITRO.
class TouchPad extends Control:
	const ZONES := {"left": Rect2(0.0, 0.66, 0.2, 0.34), "right": Rect2(0.2, 0.66, 0.2, 0.34), "trick": Rect2(0.58, 0.7, 0.21, 0.3), "nitro": Rect2(0.79, 0.7, 0.21, 0.3)}
	var fingers := {}   # touch index -> zone
	var from := {}      # touch index -> where it went down
	var pull := 0.0     # - up (forward), + down (back), -1..1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func down(zone: String) -> bool:
		return visible and zone in fingers.values()

	func steer() -> float:
		return float(down("right")) - float(down("left"))

	func lean() -> float:
		return -pull if down("left") or down("right") else 0.0

	func _zone_at(p: Vector2) -> String:
		var local := (p - global_position) / size
		for z in ZONES:
			if (ZONES[z] as Rect2).has_point(local):
				return z
		return ""

	func _input(e: InputEvent) -> void:
		if not visible:
			fingers.clear()
			return
		if e is InputEventScreenTouch:
			if e.pressed:
				var z := _zone_at(e.position)
				if z != "":
					fingers[e.index] = z
					from[e.index] = e.position
					if z in ["left", "right"]:
						pull = 0.0
			else:
				if fingers.get(e.index, "") in ["left", "right"]:
					pull = 0.0
				fingers.erase(e.index)
			queue_redraw()
		elif e is InputEventScreenDrag and fingers.has(e.index) and fingers[e.index] in ["left", "right"]:
			var local: Vector2 = (e.position - global_position) / size
			fingers[e.index] = "left" if local.x < 0.2 else "right"
			var dy: float = (e.position.y - (from[e.index] as Vector2).y) / maxf(size.y * 0.1, 1.0)
			pull = clampf(dy, -1.0, 1.0) if absf(dy) > 0.35 else 0.0
			queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PAUSED or what == NOTIFICATION_VISIBILITY_CHANGED:
			fingers.clear()
			pull = 0.0

	func _draw() -> void:
		var font := get_theme_default_font()
		for z in ZONES:
			var r := Rect2((ZONES[z] as Rect2).position * size, (ZONES[z] as Rect2).size * size).grow(-8.0)
			var on := down(z)
			draw_rect(r, Color(1, 0.9, 0.8, 0.3 if on else 0.12))
			draw_rect(r, Color(1, 0.9, 0.8, 0.5), false, 3.0)
			var word := {"left": "<", "right": ">", "trick": tr("Drift").to_upper(), "nitro": tr("Nitro").to_upper()}[z] as String
			var fs := int(minf(r.size.y * 0.3, r.size.x * 0.24)) if word.length() > 1 else int(r.size.y * 0.5)
			draw_string(font, r.position + Vector2(0, r.size.y / 2.0 + fs * 0.35), word, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, 0.85))

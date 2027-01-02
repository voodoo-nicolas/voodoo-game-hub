extends Control

## Mini Racers: you are six centimetres long and race a little convertible round a house where everything is huge.
## The race itself is mini_racers_engine.gd (pure logic); mini_racers_world.gd shows it in a SubViewport; this script owns
## the modes, the controls, sounds, saving and stats. It grew out of Road Rage's (2026-12-31).
## It is a race, not a battle (owner 2026-12-31): nothing to pick up, throw or drop. The house and its animals are the danger.
## Modes: Cups (the campaign: a cup for each room, then the whole house; points, some races a Knockout or a Cat Chase, a Coin
## Rush at the end), Single Race, Knockout (the cat eats whoever is last at each red flag), Cat Chase (one way to the mouse
## hole, the cat behind you all), Time Trial (alone, one speed for everyone; your best run drives along as a ghost),
## 2 Players (split screen, one device) and Online (2 to 4 people, each on their own phone; see "online" below).
## Controls, one player: the shared Pad (stick + GAS / BRAKE / DRIFT / LOOK BACK) or the keyboard (A D or arrows steer, W / Up
## gas, S / Down brake, Space drift, E look back) or a gamepad. Two players: each half of the screen has its own buttons and
## the cars accelerate by themselves; on a keyboard P1 = W A S D + Left Shift + E, P2 = arrows + Right Shift + Enter.
## Menus: carousel standard, flagship tier: the house cut open like a doll's house is the Landing and the cup screen
## (mini_racers_carousel.gd, games/mini_racers/MENU_MAP.md).
## Saving: a cup is kept, between its races and in the middle of one (engine.snapshot()).
## What the player owns and has won lives in PREFS_PATH and follows the account (CloudSave).

const Eng = preload("res://scripts/games/mini_racers/mini_racers_engine.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const World = preload("res://scripts/games/mini_racers/mini_racers_world.gd")
const Hud = preload("res://scripts/games/mini_racers/mini_racers_hud.gd")
const Fx = preload("res://scripts/games/mini_racers/mini_racers_fx.gd")
const Podium = preload("res://scripts/games/mini_racers/mini_racers_podium.gd")
const Result = preload("res://scripts/games/mini_racers/mini_racers_result.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## The build being tested: next pack number, then a count of the builds made for it. The Landing shows it in the
## corner only while it is newer than the published pack (whose number the footer shows). Raise it with every
## build handed over (owner 2026-12-27: a version number on everything).
const BUILD := "2.1"
const Style = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
const Curtain = preload("res://scripts/games/mini_racers/mini_racers_curtain.gd")
const Carousel = preload("res://scripts/games/mini_racers/mini_racers_carousel.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/mini_racers/home_kit.gd")
const SoundLib = preload("res://scripts/games/mini_racers/sound_lib.gd")
const RaceAudio = preload("res://scripts/games/mini_racers/mini_racers_audio.gd")   # engines, tyres, boosts
## How to Play + stats. Not preloaded: older apps may not have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
## Gamepad button -> part of the Pad (a gas, b brake, x drift, y look back): RT, LT, A, X, B.
const JOY_MAP := {"fire": "a", "lt": "b", "a": "x", "x": "y", "b": "y"}
## Tables of 2-6 people over the internet. Not preloaded: older apps lack it (then no Online).
const ONLINE_TABLE_PATH := "res://scripts/common/online_table.gd"
const MUSIC := "lively"
const NAME_MAX := 14
const ONLINE_MAX := 4          # people in one race (message volume: see the notes)
const NET_SEND_SEC := 0.2      # each phone tells the others where its karts are this often
const WORD_WAIT := 3.0        # online: the result card waits this long for the word on the order
const HELP := preload("res://scripts/games/mini_racers/mini_racers_help.gd")
const SAVE_PATH := "user://mini_racers_save.json"
const PREFS_PATH := "user://mini_racers_prefs.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # APK-side: load() guarded, older apps stay local
const Unlocks = preload("res://scripts/games/mini_racers/mini_racers_unlocks.gd")   # vehicles, racers, colors, trails
const Ghosts = preload("res://scripts/games/mini_racers/mini_racers_ghosts.gd")     # Time Trial runs that drive again
const TRIAL_CLASS := 2         # Time Trial runs at one speed for everybody, or times could not be compared
const RED := Color("ff3b30")
const GOLD := Color("ffd23f")
const GO := Color("2bd46a")
const INK := Color("14121c")
const SPEED_NAMES := ["Easy", "Normal", "Hard"]
const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")
## Coins for a finish, by place (times COIN_CLASS for the speed class). Coins are play money: won
## here, spent in the Garage on vehicles that only look different. Never sold.
const COIN_PLACE := [60, 45, 35, 25, 20, 15]
const COIN_CLASS := [1.0, 1.25, 1.5]
const COIN_TROPHY := [150, 80, 40]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var world
var pad = null            # the shared Pad (one player)
## "color": the player's paint (index into Cars.PAINTS; the first six are the old kart colours, so
## an old save keeps its colour). "car" / "owned" / "coins": the Garage.
var prefs := {"mode": "gp", "track": 0, "cup": 0, "speed": 1, "color": 0, "best": {}, "car": "stripe", "owned": ["stripe"], "coins": 0,
	"racer": "pip", "trail": "none", "owned_racer": [], "owned_trail": [], "got": [], "rule": "race", "chase": 20, "ghosts": true,
	"cups": {}, "rush": {}, "rush_best": 0, "feats": {}, "name": "", "starts": 0}
## "cups": cup id -> best final place · "rush": cup id -> most coins in its Coin Rush · "feats": counters for the earned
## items · "chase": the one-way course picked last · "got" ("kind:id"): what a subscriber took from the Shop for nothing.
var cloud = null
var ghosts: Ghosts
var race_opts := {}       # what this race was started with (engine.setup's opts)
var helped := false       # a help was used in this race: it does not count for the Wins board
var had: Array = []       # what was earned when the race began (to name what is new)
var _hold := 0.0          # a race taken up again waits this many seconds
var _adopted := false     # online: this phone drives the computer's karts because the host is gone
var net_looks := {}       # online: kart id -> [vehicle id, paint index] as the other phones sent them
var mode := "gp"          # gp / race / trial / versus / online
var tbl = null            # OnlineTable; null on apps without it
var my_id := 0            # the kart this phone drives (online: seat - 1)
var race_coins := {"slip": 0}      # earned on the road in this race, paid on the result card
var slip_secs: Array = [0.0, 0.0]             # seconds in a slipstream not paid yet, per person on this device
var net_state := {}       # online: the race everyone is in {"r" id, "track", "speed", "n" people}
var _net_send := 0.0
var track_i := 0
var gp := {}              # {"cup", "race", "points": [6], "speed"}
var started := false
var racing := false
var over_shown := false
var _word_on := false     # online: the others' game sends the word on the final order
var _word_t := 0.0        # ... and how long the card has waited for it
var podium: Podium = null  # the ceremony after a cup's last race
var skin := "classic"
var views: Array = []     # SubViewport x2
var boxes: Array = []     # SubViewportContainer x2
var huds: Array = []      # Hud x2
var touch: Array = []     # TouchPad x2
var pause_btn: Button
var result: Control
var audio: RaceAudio      # engines and tyres (before 2026-12-26: engine_snd, one short hum)
var net_track := 0        # online: the course the host picked
var _over_tw: Tween
## Weak built-in chips draw the 3D view smaller than the screen. How much smaller follows the frame time
## (2026-12-26; it was a fixed 0.6): sharper when there is time to spare, softer when it gets slow.
var _tune := false
var _sharp := 0.7
var _slow := 0.028       # the frame time lately, seconds
var _tune_t := 0.0

func _ready() -> void:
	preload("res://scripts/games/mini_racers/mini_racers_i18n.gd").install(self)
	Orientation.lock_landscape()
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		_take_prefs(d)
	_check_prefs()
	ghosts = Ghosts.new()
	add_child(ghosts)
	_build_ui()
	_music("prepare", MUSIC, 0)
	_test_build_name()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("mini_racers", PREFS_PATH, _progress_score, _on_cloud_progress, _merge_progress)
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
	prefs.color = int(prefs.color) if int(prefs.color) >= 0 and int(prefs.color) < Unlocks.list("color").size() else 0
	prefs.speed = clampi(int(prefs.speed), 0, 2)
	prefs.track = clampi(int(prefs.track), 0, Tracks.count() - 1)
	prefs.chase = clampi(int(prefs.get("chase", 0)), 0, Tracks.count() - 1)
	if not Tracks.is_chase(int(prefs.chase)):
		prefs.chase = int(Tracks.chases()[0])
	prefs.cup = clampi(int(prefs.cup), 0, Tracks.CUPS.size() - 1)
	for key in ["cups", "rush", "feats", "best"]:
		if not prefs.get(key) is Dictionary:
			prefs[key] = {}
	for key in ["owned", "owned_racer", "owned_trail", "got"]:
		if not prefs.get(key) is Array:
			prefs[key] = []
	for kind in ["car", "racer", "trail"]:      # worn since before the Shop had to be asked: it counts as taken
		var it: Dictionary = Unlocks.item(kind, str(prefs[kind]))
		if int(it.get("price", 0)) > 0 and not bought(kind, str(it.id)) and not _took(kind, str(it.id)):
			prefs.got.append("%s:%s" % [kind, it.id])

# ---------- progress on the account ----------

## How far a player is, as one number (CloudSave keeps the copy that is further when it cannot merge).
func _progress_score(d: Dictionary) -> int:
	var n := 0
	for c in (d.get("cups", {}) as Dictionary).values():
		n += 100 * maxi(0, 5 - int(c))
	n += 20 * ((d.get("owned", []) as Array).size() + (d.get("owned_racer", []) as Array).size() + (d.get("owned_trail", []) as Array).size())
	return n + 10 * Unlocks.bests(d) + int(d.get("coins", 0)) / 100

## Two copies of the progress into one: everything won, found or bought on either device. The settings, and the
## coins (or what was spent on one device would come back), are those of the copy that is further.
func _merge_progress(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = (a if _progress_score(a) >= _progress_score(b) else b).duplicate(true)
	for d in [a, b]:
		for key in ["cups", "best"]:         # the lowest: a place, a time
			for id in (d.get(key, {}) as Dictionary):
				if not out.has(key):
					out[key] = {}
				out[key][id] = minf(float(out[key].get(id, INF)), float(d[key][id]))
		for key in ["rush", "feats"]:   # the highest
			for id in (d.get(key, {}) as Dictionary):
				if not out.has(key):
					out[key] = {}
				out[key][id] = maxi(int(out[key].get(id, 0)), int(d[key][id]))
		for key in ["owned", "owned_racer", "owned_trail", "got"]:
			for id in (d.get(key, []) as Array):
				if not out.has(key):
					out[key] = []
				if not (out[key] as Array).has(id):
					out[key].append(id)
		out["rush_best"] = maxi(int(out.get("rush_best", 0)), int(d.get("rush_best", 0)))
	return out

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
		# MSAA loses the Vulkan device on older Adreno drivers (see mini_golf_3d_game.gd); weak
		# built-in Intel chips draw the 3D view smaller and smoothed instead.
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
	# a big window draws the menus larger than their own units; a real graphics card draws the
	# race at the screen's true size too (before: soft, drawn small and stretched)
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
			pad.set_state("y", {"sub": tr("Look back").to_upper()})
		# A gamepad (owner, 2026-12-28): right trigger = gas, left trigger = brake, A = handbrake (drift),
		# X / B / Y = look back. Older apps have no joy_map: there A B X Y stay gas, brake, drift, look back.
		_pad_maps = "joy_map" in pad
		if _pad_maps:
			pad.joy_map = JOY_MAP.duplicate()
		pad.visible = false
	pause_btn = Button.new()
	pause_btn.text = ""
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.custom_minimum_size = Vector2(84, 72)
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		pause_btn.add_theme_stylebox_override(st, none)
	pause_btn.draw.connect(_draw_pause)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pause_btn.offset_left = -42
	pause_btn.offset_right = 42
	pause_btn.offset_top = 24
	pause_btn.offset_bottom = 96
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
		tbl = load(ONLINE_TABLE_PATH).new("mini_racers", "Mini Racers", _online_state)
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
		"title_colors": [GOLD, Color("ff7a3c"), Color.WHITE],
		"landing_colors": [Color("1d2c4a"), Color("33507a")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"accent": Color("ff7a3c"),
		"subtitle": "Tiny convertibles, a giant house: race before the cat gets you.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🏆  Cups", "action": start_gp_last},
			{"text": "🏁  Single Race", "action": start.bind("race", -1)},
			{"text": "🐱  Cat Chase", "action": start.bind("chase", -1)},
			{"text": "⏱  Time Trial", "action": start.bind("trial", -1)},
			{"text": "👥  2 Players", "action": start.bind("versus", -1), "multi": true},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _restart,
		"options": _options,
		"options_controls": _options_controls,
		"play_look": "own", "play_dress": _dress_play, "result_own": true,   # STANDARDS §9.8a: a ruler, as over the start line
		"helps": [{"text": "⚡ Speed Burst", "how": "Three seconds of full speed, right away.", "action": _help_burst}],
		"daily_helps": true,   # the money model (2026-12-23): 1 help, back after 12 h; subscribers 5 a day
		"board": "Wins",
		"board_note": "Races you finished first, in any mode against rivals. A race with a help does not count.",
	})
	add_child(home)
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
	return OS.has_environment("MR_TOUCH") or DisplayServer.is_touchscreen_available()

func _draw_pause() -> void:
	var c := pause_btn.size / 2.0
	for sx in [-1.0, 1.0]:
		var r := Rect2(c + Vector2(sx * 11.0 - 6.0, -17.0), Vector2(12.0, 34.0))
		pause_btn.draw_rect(r.grow(4.0), INK)
		pause_btn.draw_rect(r, GOLD if pause_btn.is_hovered() else Color.WHITE)

func _draw_home_logo(c: Control) -> void:
	Carousel.draw_car(c, Rect2(c.size / 2.0 - Vector2(80, 50), Vector2(160, 100)), Unlocks.color(paint_i()), 0.0)

# ---------- starting ----------

func start_gp_last() -> void:
	start_gp(int(prefs.cup))

## May this cup be raced? The first one always; the next once you were in the top three of the one before.
func cup_open(i: int) -> bool:
	if i <= 0:
		return true
	return cup_place(i - 1) <= 3 or cup_place(i) < 9

## Best final place in a cup (9 = not finished yet).
func cup_place(i: int) -> int:
	return int((prefs.cups as Dictionary).get(str(Tracks.CUPS[i].id), 9))

func start_gp(cup: int) -> void:
	cup = clampi(cup, 0, Tracks.CUPS.size() - 1)
	while not cup_open(cup):
		cup -= 1
	prefs.cup = cup
	gp = {"cup": cup, "race": 0, "points": [0, 0, 0, 0, 0, 0]}
	_gp_stage()
	_save_game()

## The race the cup is at now; after the last one, its Coin Rush.
func _gp_stage() -> void:
	var c: Dictionary = Tracks.CUPS[int(gp.cup)]
	if int(gp.race) >= (c.tracks as Array).size():
		_begin("gp", int(c.bonus), {"rule": "coins", "top": maxf(float(c.top), 29.0)})
		return
	var r := Tracks.race_of(int(gp.cup), int(gp.race))
	_begin("gp", int(r.track), {"mirror": r.mirror, "laps": r.laps, "rule": "ko" if r.ko else ("cat" if r.cat else "race"), "top": c.top, "skill": c.skill})

func in_bonus() -> bool:
	return engine != null and engine.rule == "coins"

## p_track -1 = the track picked last.
func start(p_mode: String, p_track: int) -> void:
	if p_track >= 0:
		p_track = clampi(p_track, 0, Tracks.count() - 1)
		prefs["chase" if p_mode == "chase" or (p_mode == "versus" and str(prefs.rule) == "cat") else "track"] = p_track
	var opts := {"rule": str(prefs.rule)} if p_mode in ["race", "versus"] else ({"rule": "cat"} if p_mode == "chase" else {})
	if p_track < 0:
		p_track = int(prefs.chase) if p_mode == "chase" or (p_mode == "versus" and str(prefs.rule) == "cat") else int(prefs.track)
	_begin(p_mode, p_track, opts)

func _begin(p_mode: String, p_track: int, opts: Dictionary = {}) -> void:
	Curtain.raise(self, Tracks.TRACKS[p_track], str(skin) == "voodoo")
	mode = p_mode
	track_i = p_track
	race_opts = opts
	helped = false
	race_coins = {"slip": 0}
	slip_secs = [0.0, 0.0]
	had = Unlocks.earned(prefs)
	_hold = 0.0
	_adopted = false
	if mode != "online":
		prefs.mode = mode
		save_prefs()
		my_id = 0
	# an online race runs on under the pause menu: nobody can stop the clock for the others
	process_mode = Node.PROCESS_MODE_ALWAYS if mode == "online" else Node.PROCESS_MODE_INHERIT
	engine = Eng.new()
	var speed := int(Tracks.CUPS[int(gp.cup)].get("class", 1)) if mode == "gp" else (TRIAL_CLASS if mode == "trial" else int(prefs.speed))
	if mode == "online":
		var people := clampi(int(net_state.get("n", 2)), 2, ONLINE_MAX)
		engine.setup(track_i, people, clampi(int(net_state.get("speed", 1)), 0, 2), false, 6, -1, {"rule": ["race", "ko", "cat"][clampi(int(net_state.get("k", 0)), 0, 2)]})
		var owned: Array = [my_id]
		if tbl.is_host():
			for i in range(people, engine.karts.size()):
				owned.append(i)
		engine.net_setup(owned)
		_net_send = 0.0
	else:
		engine.setup(track_i, 2 if mode == "versus" else 1, speed, mode == "trial" or opts.get("rule", "") == "coins", 6, -1, opts)
	_dress_karts()
	world.set_skin(skin)
	world.load_race(engine)
	if mode == "trial":
		ghosts.begin()
		ghosts.fetch(str(engine.track.id))
		world.add_ghosts(ghosts.of(str(engine.track.id)) if bool(prefs.ghosts) else [])
	huds[0].player = my_id
	world.add_camera(my_id, null).make_current()
	if mode == "versus":
		world.add_camera(1, views[1]).make_current()
	audio.start([0, 1] if mode == "versus" else [my_id])
	started = true
	racing = true
	over_shown = false
	_word_on = false
	_word_t = 0.0
	result.visible = false
	_end_podium()
	if _over_tw and _over_tw.is_valid():
		_over_tw.kill()
	for h in huds:
		h.reset()
	_layout_views()
	_music("play", MUSIC, int(Tracks.TRACKS[track_i].place))
	if info and info.has_method("level_start"):
		info.level_start("race")

# ---------- the Garage: paint, vehicles, coins ----------

func coins() -> int:
	return int(prefs.coins)

## Is this the player's? Free, bought, earned, or taken from the Shop by a subscriber (for as long as they subscribe).
func owns(kind: String, id: String) -> bool:
	var it: Dictionary = Unlocks.item(kind, id)
	if it.has("need"):
		return Unlocks.met(it.need, prefs)
	return int(it.price) == 0 or bought(kind, id) or (_took(kind, id) and HomeKit.full_access())

func _took(kind: String, id: String) -> bool:
	return (prefs.got as Array).has("%s:%s" % [kind, id])

func bought(kind: String, id: String) -> bool:
	return kind != "color" and (prefs["owned" if kind == "car" else "owned_" + kind] as Array).has(id)

## What they wear now: the choice, unless it is no longer theirs (a subscription that ended).
func worn(kind: String) -> String:
	var id := str(prefs[kind]) if kind != "color" else str(Unlocks.list("color")[int(prefs.color)].id)
	return id if owns(kind, id) else str(Unlocks.list(kind)[0].id)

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
	prefs["owned" if kind == "car" else "owned_" + kind].append(id)
	if kind == "car":
		_stat("Vehicles owned")
	choose(kind, id)
	_sfx("win")
	return true

func choose(kind: String, id: String) -> void:
	if not owns(kind, id):
		return
	if kind == "color":
		for i in Unlocks.list("color").size():
			if str(Unlocks.list("color")[i].id) == id:
				prefs.color = i
	else:
		prefs[kind] = id
	save_prefs()

func paint_i() -> int:
	return int(prefs.color) if worn("color") == str(Unlocks.list("color")[int(prefs.color)].id) else 0

## The player's own look, as the world wants it. `other`: {kind: id} shown instead (the Garage tries things on).
func my_look(other: Dictionary = {}) -> Dictionary:
	var ci := paint_i()
	if other.has("color"):
		for i in Unlocks.list("color").size():
			if str(Unlocks.list("color")[i].id) == str(other.color):
				ci = i
	return {"car": str(other.get("car", worn("car"))), "col": Unlocks.color(ci), "shine": Unlocks.shines(ci),
		"racer": str(other.get("racer", worn("racer"))), "trail": str(other.get("trail", worn("trail")))}

## What an earned item asks, in words.
func need_text(need: Dictionary) -> String:
	if need.has("cup"):
		for c in Tracks.CUPS:
			if str(c.id) == str(need.cup):
				return tr("Win the %s") % tr(str(c.name))
	if need.has("rush"):
		return tr("Collect %d coins in one Coin Rush") % int(need.rush) + "  (%d)" % int(prefs.rush_best)
	return tr(str(Unlocks.FEATS[need.feat])) % int(need.n) + "  (%d)" % Unlocks.count(str(need.feat), prefs)

func _feat(key: String) -> void:
	prefs.feats[key] = int(prefs.feats.get(key, 0)) + 1
	save_prefs()

func _earn(n: int) -> void:
	prefs.coins = coins() + n
	save_prefs()
	if info:
		info.add("Coins earned", n)

## Who wears what in this race: the player's own vehicle and paint, the second player a kart in
## the next paint, the computer's drivers plain karts in the paints nobody took. Online the other people's choices arrive with their first message.
func _dress_karts() -> void:
	var looks := {}
	var taken: Array = []
	var mine := paint_i()
	looks[my_id] = my_look()
	taken.append(mine)
	if mode == "versus":
		looks[1] = {"car": "bubble", "col": Cars.paint(mine + 1), "racer": "dot"}
		taken.append(posmod(mine + 1, Cars.PAINTS.size()))
	if mode == "online":
		net_looks.clear()
		var people := clampi(int(net_state.get("n", 2)), 2, ONLINE_MAX)
		for id in engine.karts.size():
			if id != my_id:
				# people: their seat's paint until theirs arrives; the computer: paints 6 and up
				looks[id] = {"car": _their_car(id), "col": Cars.paint(id if id < people else id + 4), "racer": str(Cars.DRIVERS[id % 6].id)}
	else:
		var next := 0
		for id in engine.karts.size():
			if looks.has(id):
				continue
			while taken.has(next):
				next += 1
			taken.append(next)
			looks[id] = {"car": _their_car(id), "col": Cars.paint(next), "racer": str(Cars.DRIVERS[id % 6].id)}
	world.looks = looks

## The computer's drivers (Pip, Dot, Moss, Juno, Tuck, Fern) each keep to a car of their own; all drive the same.
func _their_car(id: int) -> String:
	return str(Cars.CARS[id % 5].id)

func _restart() -> void:
	if not started:
		start_gp_last()
		return
	if mode == "online":
		if tbl.is_host():
			_net_new_race(track_i)   # everyone starts again
		return
	if mode == "gp":
		_gp_stage()
	else:
		_begin(mode, track_i, race_opts)

# ---------- online (2 to 4 people, one phone each) ----------
# The host picks the track and the speed class, opens a table (OnlineTable: code, seats, Start)
# and tells everyone the race {"r", "track", "speed", "n"}; a new "r" starts that race on every
# phone. Seat n drives kart n - 1; the host's phone also drives the computer karts. While racing
# each phone sends its karts every NET_SEND_SEC ("k"), and at once the
# hits its karts take ("hit"). Nothing is stored.

func online_host(p_track: int) -> void:
	if tbl == null:
		return
	net_track = clampi(p_track, 0, Tracks.count() - 1)
	prefs["chase" if str(prefs.rule) == "cat" else "track"] = net_track
	save_prefs()
	net_state = {}
	tbl.host_table(ONLINE_MAX, tr(str(Tracks.TRACKS[net_track].name)) + " · " + tr(SPEED_NAMES[mini(int(prefs.speed), 2)]))

func online_join() -> void:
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
		_net_new_race(net_track)
	elif net_state.is_empty():
		_net_wait_screen()

## Added to a track's number on the wire: a phone with laps of another shape sees at once that it cannot join (one
## from before 2026-12-27 finds a track it does not have, and says the host is newer).
const NET_SHAPE := 1000 * (Tracks.VERSION - 1)

## Host: a new race for the whole table.
func _net_new_race(p_track: int) -> void:
	net_state = {"r": int(Time.get_unix_time_from_system()) % 100000000, "track": p_track + NET_SHAPE, "speed": mini(int(prefs.speed), 2), "n": clampi(tbl.players().size(), 2, ONLINE_MAX), "k": ["race", "ko", "cat"].find(str(prefs.rule))}
	_begin("online", p_track)
	tbl.push_state()

func _on_remote_state(st: Dictionary) -> void:
	if not st.has("r") or int(st.r) == int(net_state.get("r", -1)):
		return
	if my_id >= clampi(int(st.get("n", 2)), 2, ONLINE_MAX):
		return   # no kart for this seat
	var ti := int(st.get("track", 0)) - NET_SHAPE
	if ti >= Tracks.count():   # the host's game has tracks this one does not know
		home.hide_home()
		result.show_lines(tr("Multiplayer"), tr("The host has a newer version. Update the game."), [], "")
		return
	if ti < 0:                 # ...or still drives the shorter laps
		home.hide_home()
		result.show_lines(tr("Multiplayer"), tr("The host has an older version. Ask them to update the game."), [], "")
		return
	net_state = {"r": int(st.r), "track": ti + NET_SHAPE, "speed": clampi(int(st.get("speed", 1)), 0, 2), "n": clampi(int(st.get("n", 2)), 2, ONLINE_MAX), "k": int(st.get("k", 0))}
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
			if p.get("x") is Array and engine.hunted() and not engine.ko_judge:
				engine.net_ko(p.x)
			if p.get("f") is Array:      # the word on the final order (engine.net_word); empty while the race is on
				_word_on = _word_on or _from == 1 or not tbl.host_here()      # an older host never sends one
				if engine.net_hear(p.f) and over_shown:
					_net_card()
			# that person's vehicle and paint ride along
			var id := _from - 1
			if id >= 0 and id != my_id and id < engine.karts.size() and engine.kart(id).human and p.has("c"):
				var look := [str(p.get("v", "stripe")), int(p.get("c", 0)), str(p.get("w", "pip")), str(p.get("t", "none"))]
				if net_looks.get(id) != look:
					net_looks[id] = look
					world.set_look(id, str(Cars.CARS[Cars.index_of(look[0])].id), Unlocks.color(look[1]), {"shine": Unlocks.shines(look[1]), "racer": str(Unlocks.item("racer", look[2]).id), "trail": str(Unlocks.item("trail", look[3]).id)})
		"hit":
			engine.net_hit(p)

func _on_table_status() -> void:
	if mode == "online" and started and tbl != null and not tbl.host_here() and not tbl.is_host() and huds.size() > 0:
		huds[0].say(tr("The host left"), RED)

## The host's phone drives the computer's karts. When it is gone the first person still there takes them over, so
## the race goes on; back again, it gets them back.
func _net_care() -> void:
	if tbl.is_host():
		return
	var people := clampi(int(net_state.get("n", 2)), 2, ONLINE_MAX)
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

## Every frame of an online race: what this phone's karts did goes out.
func _net_frame(dt: float) -> void:
	_net_care()
	var r := int(net_state.get("r", 0))
	for m in engine.net_out:
		var p: Dictionary = m[1]
		p["r"] = r
		tbl.send_event(str(m[0]), p)
	engine.net_out.clear()
	_net_send -= dt
	if _net_send <= 0.0:
		_net_send = NET_SEND_SEC
		var msg := {"r": r, "s": engine.net_pack(), "v": worn("car"), "c": paint_i(), "w": worn("racer"), "t": worn("trail"), "f": engine.net_word(my_id + 1)}
		if engine.hunted() and engine.ko_judge:
			msg["x"] = engine.ko_log
		tbl.send_event("k", msg)

## Is this kart driven on this phone by a person?
func is_mine(id: int) -> bool:
	if mode == "online":
		return id == my_id
	return engine.kart(id).human

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not d.has("points") or int(d.get("shape", 0)) != Tracks.VERSION:      # (none, or a cup of the house as it was)
		start_gp_last()
		return
	var cup := clampi(int(d.get("cup", 0)), 0, Tracks.CUPS.size() - 1)
	gp = {"cup": cup, "race": clampi(int(d.get("race", 0)), 0, Tracks.CUPS[cup].tracks.size()), "points": []}
	if d.has("rank"):
		gp["rank"] = int(d.rank)
	for i in 6:
		gp.points.append(int(d.points[i]) if i < (d.points as Array).size() else 0)
	_gp_stage()
	# in the middle of a race: everybody back where they were, and three seconds to take hold of the wheel
	if d.get("snap") is Dictionary and int(d.snap.get("track", -1)) == track_i and engine.restore(d.snap):
		_hold = 3.0
		helped = bool(d.get("helped", false))
		if d.get("race_coins") is Dictionary:
			race_coins = {"slip": int(d.race_coins.get("slip", 0))}
		for i in engine.coins.size():
			if engine.coins[i].got:
				world.extras.take_coin(i, true)
		world.update(0.0)
		world.snap_cameras()

func _save_game() -> void:
	if not started or mode != "gp" or gp.is_empty():
		return
	if engine != null and engine.done and not over_shown:
		_show_result()      # left in the moment between the flag and the result: it counts
		return
	if int(gp.race) > Tracks.CUPS[int(gp.cup)].tracks.size():
		return
	var d := gp.duplicate(true)
	d["shape"] = Tracks.VERSION
	if racing and engine.t > 0.0 and not engine.done:
		d["snap"] = engine.snapshot()
		d["race_coins"] = race_coins.duplicate()
		d.snap["track"] = track_i
		d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or int(d.get("shape", 0)) != Tracks.VERSION:
		return ""
	var cup: Dictionary = Tracks.CUPS[clampi(int(d.get("cup", 0)), 0, Tracks.CUPS.size() - 1)]
	if int(d.get("race", 0)) >= cup.tracks.size():
		return tr(str(cup.name)) + "  " + tr("Coin Rush")
	return tr(str(cup.name)) + "  " + tr("Race %d/%d") % [int(d.get("race", 0)) + 1, cup.tracks.size()]

func _play_text() -> String:
	match str(prefs.mode):
		"gp":
			return tr(str(Tracks.CUPS[int(prefs.cup)].name))
		"versus":
			return tr("2 Players")
		"chase":
			return tr(str(Tracks.TRACKS[int(prefs.chase)].name))
	return tr(str(Tracks.TRACKS[int(prefs.track)].name))

## PLAY on the Landing with no saved cup: whatever was played last.
func start_last() -> void:
	if str(prefs.mode) == "gp":
		start_gp_last()
	else:
		start(str(prefs.mode), -1)

func best_time(ti: int) -> float:
	return float((prefs.best as Dictionary).get(_best_key(ti), 0.0))

## Best times belong to one shape of the laps (Tracks.VERSION); those of older, shorter laps stay in the save.
func _best_key(ti: int) -> String:
	return "%s/%d" % [Tracks.TRACKS[ti].id, Tracks.VERSION]

static func time_text(secs: float) -> String:
	return "%d:%05.2f" % [int(secs / 60.0), fmod(secs, 60.0)]

func ordinal(place: int) -> String:
	return tr(["%dst", "%dnd", "%drd", "%dth"][clampi(place - 1, 0, 3)]) % place

func kart_color(id: int) -> Color:
	return world.look_of(id).col

func kart_name(id: int) -> String:
	if mode == "online":
		if id == my_id:
			return my_name()
		if engine.kart(id).human:
			var other := str(tbl.name_of(id + 1))
			return other if not other.contains("@") else tr("Player %d") % (id + 1)   # nobody's email on a screen
		return Eng.NAMES[id % Eng.NAMES.size()]
	if engine.kart(id).human:
		return my_name() if id == 0 else tr("Player %d") % (id + 1)
	return Eng.NAMES[id % Eng.NAMES.size()]

## The player's name in the results (owner 2026-12-26; it said "You"): the one typed in Options, else the
## account's, never an email address; "You" for a guest without a name.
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
	if _hold > 0.0:      # taken up again: 3, 2, 1
		_hold -= dt
		if audio.on:
			audio.stop()      # no engine drones on while the race waits
		world.update(dt)
		return
	var steps := clampi(int(ceil(dt / 0.021)), 1, 12)
	for s in steps:
		for p in (2 if mode == "versus" else 1):
			_read_input(p)
		engine.step(dt / steps)
		if mode == "trial" and engine.t >= 0.0 and not engine.kart(0).finished:
			ghosts.record(engine.kart(0), engine.t)
		_events()
		_slip_coins(dt / steps)
	if mode == "online":
		_net_frame(dt)
	world.update(dt)
	audio.frame(dt, over_shown)
	if _tune:
		_tune_sharpness(delta)
	if Input.is_action_just_pressed("pad_pause") if InputMap.has_action("pad_pause") else false:
		_on_pause()

## A coin for every second spent in a rival's slipstream.
func _slip_coins(dt: float) -> void:
	for p in (2 if mode == "versus" else 1):
		var k = engine.kart(my_id if mode == "online" else p)
		if not k.drafting or k.finished or engine.t < 0.0:
			continue
		slip_secs[p] += dt
		if slip_secs[p] >= 1.0:
			slip_secs[p] -= 1.0
			race_coins.slip = int(race_coins.slip) + 1
			SoundLib.play(self, "reward/coin_plingy", -12.0)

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
	var k = engine.kart(my_id if mode == "online" else p)
	if get_tree().paused:   # online under the pause menu: hands off
		k.in_steer = 0.0
		k.in_gas = false
		k.in_brake = false
		k.in_drift = false
		return
	var steer := 0.0
	var gas := false
	var brake := false
	var drift := false
	var look := false
	if mode == "versus":
		if p == 0:
			steer = float(_key(KEY_D)) - float(_key(KEY_A))
			gas = _key(KEY_W)
			brake = _key(KEY_S)
			drift = _left_shift
			look = _key(KEY_E)
		else:
			steer = float(_key(KEY_RIGHT)) - float(_key(KEY_LEFT))
			gas = _key(KEY_UP)
			brake = _key(KEY_DOWN)
			drift = _right_shift
			look = _key(KEY_ENTER) or _key(KEY_KP_ENTER)
	else:
		steer = float(_key(KEY_RIGHT)) - float(_key(KEY_LEFT))
		gas = _key(KEY_UP)
		brake = _key(KEY_DOWN)
		drift = _key(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)
		look = _key(KEY_E) or _key(KEY_ENTER) or _key(KEY_CTRL)
		if pad != null and pad.visible:
			var v: Vector2 = pad.get_vector("move")
			steer += v.x
			# with a gamepad the stick only steers (the triggers drive); under a thumb, up / down still drive
			var j := _joy_read()
			var joy: bool = bool(j.any) or (pad.has_method("gamepad_active") and pad.gamepad_active())
			if _pad_maps:
				gas = gas or pad.is_down("a") or (v.y < -0.6 and not joy)
				brake = brake or pad.is_down("b") or (v.y > 0.6 and not joy)
				drift = drift or pad.is_down("x")
				look = look or pad.is_down("y")
			else:
				# An app whose Pad has no joy_map turns the gamepad's A B X Y into its own a b x y (gas, brake,
				# drift, look back): a part counts only while the gamepad button behind it is up, i.e. a finger has it.
				gas = gas or (pad.is_down("a") and not j.a) or (v.y < -0.6 and not joy)
				brake = brake or (pad.is_down("b") and not j.b) or (v.y > 0.6 and not joy)
				drift = drift or (pad.is_down("x") and not j.x)
				look = look or (pad.is_down("y") and not j.y)
				if not pad.has_method("gamepad_active"):     # an app from before gamepads: the stick too
					steer += float(j.steer)
			# The gamepad itself, read here as well (owner, 2026-12-29: on his app the triggers did nothing and
			# B still braked): the same buttons whatever the app's Pad does with them.
			gas = gas or j.rt
			brake = brake or j.lt
			drift = drift or j.a
			look = look or j.x or j.b or j.y
		else:
			var j2 := _joy_read()
			steer += float(j2.steer)
			gas = gas or j2.rt
			brake = brake or j2.lt
			drift = drift or j2.a
			look = look or j2.x or j2.b or j2.y
	var tp: TouchPad = touch[p]
	var auto := bool(prefs.auto_gas)
	if tp.visible:
		steer += float(tp.down("right")) - float(tp.down("left"))
		drift = drift or tp.down("drift")
		look = look or tp.down("look")
		gas = gas or tp.down("drift") or tp.down("left") or tp.down("right") if engine.t < 0.0 else gas
		auto = true
	if auto and engine.t >= 0.0 and not brake:
		gas = true
	k.in_steer = clampf(steer, -1.0, 1.0)
	k.in_gas = gas
	k.in_brake = brake
	k.in_drift = drift
	if p < world.cams.size():
		world.cams[p].back = look and engine.t > -3.0

var _right_shift := false
var _pad_maps := false     # the app's Pad takes a button map (joy_map, app 0.51.1 and later)

## Every connected gamepad, read directly: triggers, face buttons, and the left stick / D-pad for steering.
func _joy_read() -> Dictionary:
	var j := {"rt": false, "lt": false, "a": false, "b": false, "x": false, "y": false, "steer": 0.0, "any": false}
	var devices: Array = Input.get_connected_joypads()
	if devices.is_empty():
		devices = [0]     # (a faked gamepad in a test is not "connected")
	for d in devices:
		j.rt = j.rt or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.5
		j.lt = j.lt or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > 0.5
		j.a = j.a or Input.is_joy_button_pressed(d, JOY_BUTTON_A)
		j.b = j.b or Input.is_joy_button_pressed(d, JOY_BUTTON_B)
		j.x = j.x or Input.is_joy_button_pressed(d, JOY_BUTTON_X)
		j.y = j.y or Input.is_joy_button_pressed(d, JOY_BUTTON_Y)
		var sx := Input.get_joy_axis(d, JOY_AXIS_LEFT_X)
		var sy := Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		var dp := float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT))
		if absf(sx) > 0.2 and absf(sx) > absf(float(j.steer)):
			j.steer = signf(sx) * (absf(sx) - 0.2) / 0.8
		if dp != 0.0:
			j.steer = dp
		j.any = j.any or absf(sx) > 0.2 or absf(sy) > 0.2 or dp != 0.0
	j.any = j.any or j.rt or j.lt or j.a or j.b or j.x or j.y
	return j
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
		# Nothing but the countdown before GO; nothing from a kart that is over the line (the computer drives it
		# on), and nothing at all once everyone here has finished (owner, 2026-12-28).
		var kind := str(ev[0])
		_mute = false
		if not (kind in ["count", "go", "finish", "over", "left"]):
			_mute = engine.t < 0.0 or _all_done() or (mine and engine.kart(who).finished)
		var h: Hud = (huds[0] if mode == "online" else huds[who]) if (mine and (who < 2 or mode == "online")) else null
		match str(ev[0]):
			"count":
				_sfx("tick")
			"go":
				_sfx("notify")
				prefs["starts"] = mini(int(prefs.get("starts", 0)) + 1, 99)
			"redline":
				if h:
					h.say(tr("TOO MANY REVS!"), RED)
					audio.backfire(-3.0)
			"check":
				if h:
					var gap := float(ev[2][1])
					var word := tr("Checkpoint %d") % (int(ev[2][0]) + 1)
					if engine.time_trial or gap <= 0.0:
						h.say_split(word.to_upper() + "   " + time_text(engine.t), GOLD if not engine.time_trial else Color.WHITE)
					else:
						h.say_split(word.to_upper() + "   +%.2f" % gap, Color("ff8a70"))
					_sfx("tick")
			"rocket":
				if h:
					h.say(tr("PERFECT START!") if int(ev[2]) == 2 else tr("ROCKET START!"), GOLD)
					audio.nitro(0.8)
					_stat("Rocket starts")
			"burnout":
				if h:
					h.say(tr("ENGINE FLOODED!"), RED)
					audio.backfire(-2.0)
			"turbo":
				if h:
					h.say([tr("MINI-TURBO!"), tr("SUPER TURBO!"), tr("ULTRA TURBO!")][int(ev[2]) - 1], Hud.TURBO[int(ev[2]) - 1])
					audio.nitro(0.2 + 0.2 * int(ev[2]))
					_stat("Mini-turbos")
			"charge":
				if h:
					_sfx("tick")
			"slip":
				if h:
					h.say(tr("SLIPSTREAM!"), Color("9be8ff"))
					audio.nitro(0.3)
			"pad":
				if h:
					audio.nitro(0.6)
			"spin", "flip":
				if h:
					h.say(tr("OUCH!"), RED)
					audio.shot("boing", -2.0)
			"wall":
				world.karts[who].scrape = 0.18
				if h and audio.may_knock():
					_lib("impact/plank_medium", -8.0)
			"bump":
				if h or (int(ev[2]) >= 0 and is_mine(int(ev[2]))):
					_lib("impact/tin_medium", -8.0)
			"fall":
				if h:
					_sfx("lose")
			"lap":
				if h:
					var lap := int(ev[2])
					h.say(tr("FINAL LAP!") if lap >= engine.laps else tr("LAP %d/%d") % [lap, engine.laps], GOLD)
					_sfx("notify")
			"finish":
				if h:
					h.say(tr("FINISH!"), GOLD)
					_sfx("win" if engine.kart(who).place <= 3 else "draw")
				if engine.kart(who).human and who < world.karts.size():
					Fx.confetti(world, world.karts[who])
			"left":
				if mode == "online" and engine.kart(who).human:
					huds[0].say(tr("%s left") % kart_name(who), RED)
			"jump":
				if h:
					audio.shot("whoosh", -6.0)
			"land":
				if h and float(ev[2]) > 0.25:
					_lib("impact/soft_medium", -3.0)
					world.shake = maxf(world.shake, 0.25)
			"ant":
				if h:
					audio.shot("squash", -2.0)
					_stat("Ants bumped")
			"boing":
				if h:
					h.say(tr("BOING!"), GOLD)
					audio.shot("boing", 0.0)
			"beast":
				_beast(h, int(ev[2]))
			"spill":            # what ran out of the cup: round and round
				if h:
					h.say({"juice": tr("SPILT JUICE!"), "milk": tr("SPILT MILK!"), "coffee": tr("SPILT COFFEE!")}.get(str(ev[2]), tr("SPILT SODA!")), RED)
					audio.shot("splash", 0.0)
			"slip_on":
				if h:
					h.say(tr("SNAIL SLIME!") if str(ev[2]) == "slime" else tr("SLIPPERY!"), Color("9be8ff"))
					audio.shot("slip", -3.0)
					if str(ev[2]) == "puddle":
						audio.shot("splash", -3.0)
			"loop":
				if h:
					audio.shot("whoosh", -2.0, 0.8)
			"loop_out":
				if h:
					h.say(tr("LOOP!"), GOLD)
			"wakes":
				_wakes(h, int(ev[2]))
			"coin":
				world.extras.take_coin(int(ev[2][0]))
				_lib("reward/coin_plingy", -9.0 if int(ev[2][1]) == 1 else -4.0)
			"cat_go":
				audio.shot("roar", 2.0)
				for hh in huds:
					hh.say(tr("HERE COMES THE CAT!"), RED)
			"knocked":          # the cat is in the air
				audio.shot("roar", 4.0 if h else 0.0, 1.2)
				if h:
					h.say(tr("THE CAT HAS YOU!"), RED)
					Input.vibrate_handheld(260)
			"gulp":
				audio.shot("chomp", 3.0 if h else -2.0)
				world.shake = maxf(world.shake, 1.0 if h else 0.3)
				world.critters.crumbs(who)
				if h:
					h.say(tr("EATEN!"), RED)
				else:
					for hh in huds:
						hh.say(tr("%s was eaten!") % kart_name(who), GOLD)
					_sfx("notify")
			"over":
				racing = false
				_over_tw = create_tween()
				_over_tw.tween_interval(2.2)
				_over_tw.tween_callback(_show_result)
	_mute = false
	engine.events.clear()

## Something with paws, wheels or a shell sent a car spinning: say what it was.
func _beast(h, id: int) -> void:
	if h == null:
		return
	var kind := ""
	for b in engine.beasts:
		if int(b.id) == id:
			kind = str(b.kind)
	h.say({"cat": tr("SWATTED!"), "dog": tr("SQUASHED!"), "vacuum": tr("VACUUMED!"), "train": tr("CHOO CHOO!"), "spider": tr("CAUGHT!"), "mantis": tr("GRABBED!"), "slug": tr("SNAIL SLIME!"), "drip": tr("SPLASH!")}.get(kind, tr("OUCH!")), RED)
	match kind:
		"cat": audio.shot("meow", 0.0)
		"dog": audio.shot("woof", 2.0)
		"spider", "mantis": audio.shot("screech", -4.0)
		"drip": audio.shot("splat", 0.0)
		"train", "vacuum": _lib("impact/metal_heavy", -4.0)
		_: audio.shot("boing", -2.0)
	_stat("Beasts met")

## Something that waited beside the road comes out. The spider and the mantis jump out at you; the others are only heard.
func _wakes(h, id: int) -> void:
	for b in engine.beasts:
		if int(b.id) != id:
			continue
		match str(b.kind):
			"spider", "mantis":
				if h == null:
					return
				h.scare = 1.0
				h.say(tr("SPIDER!") if str(b.kind) == "spider" else tr("PRAYING MANTIS!"), RED)
				audio.shot("screech", 2.0, 1.0 if str(b.kind) == "spider" else 0.72)
				audio.shot("hiss", 1.0)
				world.shake = maxf(world.shake, 1.0)
				Input.vibrate_handheld(220)
				if str(b.kind) == "spider":
					_stat("Spider scares")
			"dog":
				audio.shot("woof", 1.0)
			"cat":
				audio.shot("growl", -2.0)
			"roller":
				audio.shot("tumble", -4.0)

# ---------- the end of a race ----------


## Sounds of the race are off for the event in hand (see _events).
var _mute := false

func _all_done() -> bool:
	for k in engine.karts:
		if is_mine(k.id) and not k.finished and not (k.out and engine.show_t <= 0.0):
			return false
	return true

func _lib(sound: String, db: float = 0.0) -> void:
	if not _mute:
		SoundLib.play(self, sound, db)

func _stat(key: String) -> void:
	if info:
		info.add(key)

func _final_text(k) -> String:
	var secs: float = engine.final_time(k)
	return tr("EATEN") if is_equal_approx(secs, -1.0) else ("-" if secs < 0.0 else time_text(secs))

## The word on the order came after the card was up: its lines are written again.
func _net_card() -> void:
	var lines: Array = []
	var order: Array = engine.results()
	for i in order.size():
		lines.append({"place": i + 1, "id": order[i], "text": _final_text(engine.kart(order[i]))})
	result.show_lines(result.head, result.note, lines + result.lines.filter(func(l): return int(l.id) < 0), tr("NEXT RACE") if tbl.is_host() else "")

func _show_result() -> void:
	if over_shown:
		return
	if mode == "online" and engine.net_word(my_id + 1).is_empty() and _word_on and _word_t < WORD_WAIT:
		_word_t += 0.2          # coins and "Online wins" go by the word: a moment more for it
		_over_tw = create_tween()
		_over_tw.tween_interval(0.2)
		_over_tw.tween_callback(_show_result)
		return
	over_shown = true
	var order: Array = engine.results()
	var me = engine.kart(my_id)
	var lines: Array = []
	var head := tr(str(engine.track.name))
	var next_text := tr("RACE AGAIN")
	var note := ""
	var trophy := ""
	var pay := 0
	if in_bonus():
		_bonus_result()
		return
	if mode == "trial":
		var secs: float = me.finish_time
		var old := best_time(track_i)
		var tid := str(engine.track.id)
		var was: int = ghosts.best_ms(tid, "mine")
		if ghosts.finish(tid, me, secs) and was > 0:
			_feat("ghost")
		if old <= 0.0 or secs < old:
			prefs.best[_best_key(track_i)] = secs
			save_prefs()
			note = tr("NEW BEST!")
			_sfx("record")
			pay += 30
		pay += 20
		lines.append({"place": 1, "id": 0, "text": time_text(secs)})
		if old > 0.0:
			lines.append({"place": 0, "id": -1, "text": tr("Best %s") % time_text(minf(old, secs))})
		for kind in ["world", "dev"]:
			if ghosts.best_ms(tid, kind) > 0:
				lines.append({"place": 0, "id": -1, "text": (tr("World's fastest %s") if kind == "world" else tr("Dev team %s")) % time_text(ghosts.best_ms(tid, kind) / 1000.0)})
		_stat("Time trials")
	else:
		for i in order.size():
			var k = engine.kart(order[i])
			var txt := _final_text(k)
			if mode == "gp":
				gp.points[order[i]] = int(gp.points[order[i]]) + int(Eng.GP_POINTS[i])
				txt = "+%d" % int(Eng.GP_POINTS[i])
			lines.append({"place": i + 1, "id": order[i], "text": txt})
		pay = int(round(float(COIN_PLACE[clampi(order.find(my_id), 0, 5)]) * (1.0 + 0.12 * int(gp.cup) if mode == "gp" else float(COIN_CLASS[clampi(engine.speed_class, 0, 2)])))) if mode != "versus" else 30
		if mode == "online":
			_stat("Online races")
			if info:
				info.result("win" if order[0] == my_id else "loss", true)   # counts "Online wins"
			next_text = tr("NEXT RACE") if tbl.is_host() else ""
			if not tbl.is_host():
				note = tr("Waiting for the host…")
		elif mode != "versus":
			_stat("Races")
			if me.place <= 3:
				_stat("Podiums")
			if info and not (helped and me.place == 1):   # a win with a help stays off the board
				info.result("win" if me.place == 1 else "loss")   # counts "Wins" itself
			if engine.rule == "ko" and me.place == 1:
				_feat("ko")
				_stat("Knockouts won")
			if engine.rule == "cat" and me.finished:
				_stat("Cat escapes")
		else:
			_stat("2-player races")
	if mode == "gp":
		gp.race = int(gp.race) + 1
		if int(gp.race) < Tracks.CUPS[int(gp.cup)].tracks.size():
			next_text = tr("NEXT RACE")
			_save_game()
		else:
			# the cup is over: the table by points
			var ids := [0, 1, 2, 3, 4, 5]
			ids.sort_custom(func(a, b): return int(gp.points[a]) > int(gp.points[b]) or (int(gp.points[a]) == int(gp.points[b]) and a < b))
			lines.clear()
			for i in ids.size():
				lines.append({"place": i + 1, "id": ids[i], "text": tr("%d pts") % int(gp.points[ids[i]])})
			head = tr(str(Tracks.CUPS[int(gp.cup)].name))
			var rank := ids.find(0) + 1
			gp["rank"] = rank
			var cup_i := int(gp.cup)
			var next_was := cup_i + 1 < Tracks.CUPS.size() and cup_open(cup_i + 1)
			prefs.cups[str(Tracks.CUPS[cup_i].id)] = mini(cup_place(cup_i), rank)
			save_prefs()
			if cloud and cloud.has_method("report_completion"):
				cloud.report_completion(range(Tracks.CUPS.size()).filter(func(i): return cup_place(i) <= 3).size(), Tracks.CUPS.size())
			if cup_i + 1 < Tracks.CUPS.size() and not next_was and cup_open(cup_i + 1):
				lines.append({"place": 0, "id": -1, "text": tr("%s is open") % tr(str(Tracks.CUPS[cup_i + 1].name))})
			note = [tr("GOLD THIMBLE!"), tr("SILVER THIMBLE!"), tr("BRONZE THIMBLE!")][rank - 1] if rank <= 3 else ""
			if rank <= 3:
				trophy = ["gold", "silver", "bronze"][rank - 1]
				pay += int(round(int(COIN_TROPHY[rank - 1]) * (1.0 + 0.12 * cup_i)))
			if rank == 1:
				_stat("Cups won")
			_sfx("win" if rank <= 3 else "draw")
			next_text = tr("COIN RUSH")      # a Coin Rush closes every cup
			_save_game()
	_finish_card(head, note, lines, next_text, pay, trophy)
	if mode == "gp" and int(gp.race) == Tracks.CUPS[int(gp.cup)].tracks.size():
		_ceremony()

## The cup is over: the podium first, the card (already filled in, everything saved) after it.
func _ceremony() -> void:
	_end_podium()
	var c: Dictionary = Tracks.CUPS[int(gp.cup)]
	var ids := [0, 1, 2, 3, 4, 5]
	ids.sort_custom(func(a, b): return int(gp.points[a]) > int(gp.points[b]) or (int(gp.points[a]) == int(gp.points[b]) and a < b))
	var rank := int(gp.get("rank", 6))
	result.visible = false
	podium = Podium.new()
	add_child(podium)
	move_child(podium, result.get_index())
	var said: String = [tr("YOU WIN THE CUP!"), tr("SECOND PLACE!"), tr("THIRD PLACE!")][rank - 1] if rank <= 3 else tr("%s WINS THE CUP!") % kart_name(ids[0]).to_upper()
	podium.start(self, ids, tr(str(c.name)), said, str(c.id), rank - 1 if rank <= 3 else 0, _ceremony_over)

func _ceremony_over() -> void:
	result.show_again()

func _end_podium() -> void:
	if podium != null and is_instance_valid(podium):
		podium.leave()
	podium = null

## Coins, and what this race has earned, at the foot of the card.
func _finish_card(head: String, note: String, lines: Array, next_text: String, pay: int, trophy: String = "") -> void:
	for key in Unlocks.earned(prefs):
		if not had.has(key):
			had.append(key)
			var kind := str(key).get_slice(":", 0)
			lines.append({"place": 0, "id": -1, "gold": true, "text": "★ " + tr("New in the Garage: %s") % tr(str(Unlocks.item(kind, str(key).get_slice(":", 1)).name))})
			_sfx("record")
	# slipstream seconds (owner 2026-12-26)
	var extra := int(race_coins.slip)
	if extra > 0:
		lines.append({"place": 0, "id": -1, "text": tr("Slipstream +%d") % extra})
		pay += extra
		race_coins = {"slip": 0}
	if pay > 0:
		_earn(pay)
		lines.append({"place": 0, "id": -1, "text": tr("+%d coins") % pay + "   (" + tr("%d coins") % coins() + ")"})
	result.show_lines(head, note, lines, next_text, trophy)
	_layout_views()

## The Coin Rush after a cup: what was picked up is the player's to keep.
func _bonus_result() -> void:
	var c: Dictionary = Tracks.CUPS[int(gp.cup)]
	var got: int = engine.coins_got
	var old := int(prefs.rush.get(str(c.id), 0))
	prefs.rush[str(c.id)] = maxi(old, got)
	prefs.rush_best = maxi(int(prefs.rush_best), got)
	SaveUtil.delete(SAVE_PATH)
	gp.race = int(c.tracks.size()) + 1        # the cup is done
	var lines: Array = [] if got > 0 else [{"place": 0, "id": -1, "text": tr("%d coins collected") % got}]
	if old > 0:
		lines.append({"place": 0, "id": -1, "text": tr("Best %s") % str(maxi(old, got))})
	_stat("Bonus rounds")
	_sfx("record" if got > old else "win")
	var on := int(gp.cup) + 1
	var more: bool = on < Tracks.CUPS.size() and cup_open(on)
	_finish_card(tr("Coin Rush"), tr("NEW BEST!") if got > old and old > 0 else "", lines, tr("NEXT CUP") if more else tr("Done").to_upper(), got)

## The result card's green button.
func on_next() -> void:
	if mode == "online" or (tbl != null and tbl.is_online()):
		if tbl.is_host() and started:
			_net_new_race(Tracks.after(track_i, str(prefs.rule) == "cat"))   # the table tours the tracks
		return
	result.visible = false
	if mode == "gp":
		if int(gp.race) > Tracks.CUPS[int(gp.cup)].tracks.size():      # the bonus round is over too
			var on := int(gp.cup) + 1
			if on < Tracks.CUPS.size() and cup_open(on):
				start_gp(on)
			else:
				home.go_home()
			return
		_gp_stage()
		return
	_begin(mode, track_i, race_opts)

func on_result_home() -> void:
	_end_podium()
	home.go_home()

# ---------- pause, options, helps, skins ----------

func _on_pause() -> void:
	if podium != null and not podium.over:
		podium.finish()
		return
	if not started or result.visible:
		return
	if pad != null and pad.has_method("release_all"):
		pad.release_all()
	_save_game()
	home.pause()

func _dress_play(b: Button) -> void:
	Style.dress(b, str(skin) == "voodoo")

func _options_controls(body: VBoxContainer) -> void:
	body.add_child(home.opt_switch(tr("Accelerate by itself"), bool(prefs.auto_gas), _pick_auto))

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
	body.add_child(home.section(tr("Speed class")))
	body.add_child(home.choice_row(SPEED_NAMES, int(prefs.speed), _pick.bind("speed")))
	body.add_child(home.opt_switch(tr("Ghosts in Time Trial"), bool(prefs.ghosts), _pick_ghosts))
	# paint and vehicle: the Garage (Landing)

func _pick(i: int, key: String) -> void:
	prefs[key] = i
	save_prefs()

func _pick_ghosts(on: bool) -> void:
	prefs.ghosts = on
	save_prefs()

func _pick_auto(on: bool) -> void:
	prefs.auto_gas = on
	save_prefs()

## ⚡ help: three seconds of full speed.
func _help_burst() -> bool:
	if not racing or engine == null or engine.t < 0.0 or mode in ["online", "versus", "trial"] or in_bonus():
		return false      # against people, or for a time or a coin count: no helps
	var k = engine.kart(0)
	if k.finished or k.out or k.fall_t > 0.0 or k.boost_t > 1.0:
		return false
	engine._boost(k, 3.0, 0.6)
	audio.nitro(1.0)
	helped = true
	return true

## Classic: each room in its own light. Voodoo: the house at the witching hour, green neon.
func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_skin(skin)
		if started and engine != null:
			if mode == "trial" and bool(prefs.ghosts):
				world.add_ghosts(ghosts.of(str(engine.track.id)))
			world.add_camera(my_id, null).make_current()
			if mode == "versus":
				world.add_camera(1, views[1]).make_current()
	# the open menu changes its colours at once (the skull on the Landing)
	var menu = home.get("_style") if home != null else null
	if menu != null and menu.has_method("skin_changed"):
		menu.skin_changed()
	var res = home.get("_pause_resume") if home != null else null
	if res != null and is_instance_valid(res):
		_dress_play(res)

func _current_skin() -> String:
	return skin

func _sfx(sound: String) -> void:
	if _mute:
		return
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

## The computer drives every kart (yours too), so a shot shows a race in full swing.
func review_play() -> void:
	home.play_now(start_last)

## Review: a menu screen by name ("cup", "track", "trial", "garage" ...).
func review_screen(id: String) -> void:
	if _review_menu == null:
		var todo: Array = [self]
		while not todo.is_empty() and _review_menu == null:
			var n: Node = todo.pop_back()
			if n.has_method("_refresh_garage"):
				_review_menu = n
			todo.append_array(n.get_children())
	_review_menu.pick_mode = id if id in ["trial", "chase"] else "race"
	home.go_screen("track" if id in ["trial", "chase"] else id)

## Review: the text size (index into Settings.TEXT_SCALES).
func review_text(i: int) -> void:
	var st := get_node_or_null("/root/Settings")
	if st != null:
		st.set_text_size(i)

## Review: the moment the spider jumps out on the Cobweb course.
func review_spider() -> void:
	review_track(8, 9.0)
	for b in engine.beasts:
		if str(b.kind) == "spider":
			b.go = engine.t - 0.5
			var k = engine.kart(0)
			var i: int = posmod(int(b.i) - 13, int(engine.track.n))
			var p: Vector3 = engine.track.pos[i]
			k.pos = Vector2(p.x, p.z)
			k.y = p.y
			k.idx = i
			k.a = (engine.track.dir[i] as Vector2).angle()
			break
	world.snap_cameras()
	huds[0].scare = 1.0
	huds[0].say(tr("SPIDER!"), RED)

func review_ko() -> void:
	review_track(2, 12.0, {"rule": "ko"})

## Review: a Cat Chase under way, the cat close behind.
func review_chase() -> void:
	review_track(20, 16.0, {"rule": "cat"})
	world.cams[0].kart = engine._hindmost().id
	engine.hunter.s = engine._hindmost().prog - 9.0
	world.update(0.1)
	world.snap_cameras()

func review_chase_back() -> void:
	review_chase()
	world.cams[0].back = true

## Review: the cat has the last car.
func review_eaten() -> void:
	review_chase()
	engine._put_out(engine._hindmost(), engine.t)

func review_coins() -> void:
	start_gp(0)
	gp.race = Tracks.CUPS[0].tracks.size()
	_gp_stage()
	review_auto()

## Review: the card after a cup's last race, and after its Coin Rush.
func review_cup_over(cup: int = 0, place: int = 1) -> void:
	start_gp(cup)
	gp.race = Tracks.CUPS[cup].tracks.size() - 1
	gp.points = [20, 14, 10, 6, 4, 2]
	if place > 1:
		gp.points = [[0, 75, 45, 20][mini(place, 4) - 1], 90, 60, 30, 10, 1]
	_gp_stage()
	engine.t = 60.0
	for i in 6:
		var k = engine.kart(i)
		k.finished = true
		k.finish_time = 60.0 + i
		k.place = i + 1
	engine.finish_count = 6
	race_coins = {"slip": 7}
	engine._end_race()

func review_bonus_over() -> void:
	review_coins()
	engine.time_left = 0.1
	engine.t = 40.0

func review_trial() -> void:
	start("trial", 0)
	engine.t = -0.2

func review_auto() -> void:
	if engine != null:
		for k in engine.karts:
			k.human = false

## Online: the computer drives this phone's own kart (tests).
func review_auto_mine() -> void:
	engine.kart(my_id).human = false

func review_next_track() -> void:
	_begin("race", Tracks.after(track_i))
	engine.t = -0.2
	review_auto()

## Review: any track by number, the computer driving, `secs` seconds of the lap already driven.
func review_track(i: int = 0, secs: float = 0.0, opts: Dictionary = {}) -> void:
	_begin("race", clampi(i, 0, Tracks.count() - 1), opts)
	engine.t = -0.2
	review_auto()
	var left := secs
	while left > 0.0:
		engine.step(1.0 / 30.0)
		engine.events.clear()
		left -= 1.0 / 30.0
	world.update(2.0)

## tools/shot.gd calls take no arguments: RR_TRACK / RR_SECS in the environment pick the shot.
func review_env() -> void:
	review_track(int(OS.get_environment("MR_TRACK")), float(OS.get_environment("MR_SECS")))

func review_versus() -> void:
	_begin("versus", track_i)
	engine.t = -0.2
	review_auto()

func review_finish() -> void:
	for k in engine.karts:
		k.prog = engine.race_len() - 3.0

## Review: the Garage; every further call shows the next vehicle (RR_CAR = the id to start from,
## RR_PAINT = a paint number).
var _review_menu: Node = null
func review_garage() -> void:
	if _review_menu == null:
		var todo: Array = [self]
		while not todo.is_empty():
			var n: Node = todo.pop_back()
			if n.has_method("_refresh_garage"):
				_review_menu = n
				break
			todo.append_array(n.get_children())
		if OS.get_environment("MR_CAR") != "":
			prefs.car = OS.get_environment("MR_CAR")
		if OS.get_environment("MR_PAINT") != "":
			prefs.color = int(OS.get_environment("MR_PAINT"))
		home.go_screen("garage")
	elif _review_menu != null:
		_review_menu._step_worn("car", 1)

# ---------- touch buttons for one half of a split screen ----------

class TouchPad extends Control:
	const ZONES := {"left": Rect2(0.0, 0.7, 0.19, 0.3), "right": Rect2(0.19, 0.7, 0.19, 0.3), "drift": Rect2(0.6, 0.7, 0.2, 0.3), "look": Rect2(0.8, 0.7, 0.2, 0.3)}
	var fingers := {}   # touch index -> zone

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func down(zone: String) -> bool:
		return visible and zone in fingers.values()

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
			else:
				fingers.erase(e.index)
			queue_redraw()
		elif e is InputEventScreenDrag and fingers.has(e.index):
			var z := _zone_at(e.position)
			if z in ["left", "right"] and fingers[e.index] in ["left", "right"]:
				fingers[e.index] = z
				queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PAUSED or what == NOTIFICATION_VISIBILITY_CHANGED:
			fingers.clear()

	func _draw() -> void:
		var font := get_theme_default_font()
		for z in ZONES:
			var r := Rect2((ZONES[z] as Rect2).position * size, (ZONES[z] as Rect2).size * size).grow(-8.0)
			var on := down(z)
			draw_rect(r, Color(1, 1, 1, 0.3 if on else 0.12))
			draw_rect(r, Color(1, 1, 1, 0.5), false, 3.0)
			var word := {"left": "<", "right": ">", "drift": tr("Drift").to_upper(), "look": tr("Look back").to_upper()}[z] as String
			var fs := int(minf(r.size.y * 0.3, r.size.x * 0.24)) if word.length() > 1 else int(r.size.y * 0.5)
			draw_string(font, r.position + Vector2(0, r.size.y / 2.0 + fs * 0.35), word, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, 0.85))

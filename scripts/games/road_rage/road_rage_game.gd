extends Control

## Road Rage: 3D kart racing with items. Six karts, held sideways.
## The race itself is road_rage_engine.gd (pure logic); road_rage_world.gd shows it in a
## SubViewport; this script owns the modes, the controls, the HUD, sounds, saving and stats.
## Modes: Grand Prix (the campaign: thirteen cups, each harder than the last; races for points, some of them
## Knockout, then a Coin Rush), Single Race, Time Trial (alone, three nitros, at one speed for everyone; your
## best run, the world's and the dev team's drive along as ghosts), 2 Players (split screen, one device) and Online (2 to 4
## people, each on their own phone, the other karts driven by the host's computer drivers; the
## shared OnlineTable carries the messages, see "online" below and docs/claude/road-rage.md).
## Controls, one player: the shared Pad (stick + GAS / BRAKE / DRIFT / ITEM) or the keyboard
## (A D or arrows steer, W / Up gas, S / Down brake, Space drift, E item). Two players: each half
## of the screen has its own steer / drift / item buttons and the karts accelerate by themselves;
## on a keyboard P1 = W A S D + Left Shift + E, P2 = arrows + Right Shift + Enter.
## Menus: carousel standard, stock tier (road_rage_carousel.gd, games/road_rage/MENU_MAP.md).
## Landing layout: the carousel Landing (MENU_STYLES: the last two new games used S1 and S11).
## Saving: a Grand Prix is kept, between its races and in the middle of one (engine.snapshot()).
## What the player owns, has won and has found lives in PREFS_PATH and follows the account (CloudSave).

const Eng = preload("res://scripts/games/road_rage/road_rage_engine.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const World = preload("res://scripts/games/road_rage/road_rage_world.gd")
const Hud = preload("res://scripts/games/road_rage/road_rage_hud.gd")
const Podium = preload("res://scripts/games/road_rage/road_rage_podium.gd")
const Result = preload("res://scripts/games/road_rage/road_rage_result.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## The build being tested: next pack number, then a count of the builds made for it. The Landing shows it in the
## corner only while it is newer than the published pack (whose number the footer shows). Raise it with every
## build handed over (owner 2026-12-27: a version number on everything).
const BUILD := "9.8"
const Carousel = preload("res://scripts/games/road_rage/road_rage_carousel.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/road_rage/home_kit.gd")
const Warm = preload("res://scripts/games/road_rage/warm_start.gd")
## Every kind of StandardMaterial3D the world and its models use, for warm_start.gd (Warm.plain_of lists them; a kind
## missing here only means a short stop on a first start).
const PLAIN := [
	{"emission_enabled": true},
	{"cull_mode": 2, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},
	{"cull_mode": 2, "shading_mode": 0, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},
	{},
	{"cull_mode": 2, "shading_mode": 0, "texture_filter": 5},
	{"shading_mode": 0},
	{"billboard_keep_scale": true, "billboard_mode": 3, "shading_mode": 0, "transparency": 1, "vertex_color_use_as_albedo": true},
	{"cull_mode": 2, "emission_enabled": true, "vertex_color_use_as_albedo": true},
	{"shading_mode": 0, "transparency": 1},
	{"cull_mode": 2, "rim_enabled": true, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},
	{"blend_mode": 1, "shading_mode": 0, "transparency": 1},
	{"shading_mode": 0, "texture_filter": 5, "uv1_world_triplanar": true},
	{"shading_mode": 0, "texture_repeat": false, "transparency": 1, "vertex_color_is_srgb": true, "vertex_color_use_as_albedo": true},      # the letters of a Label3D
]
const SoundLib = preload("res://scripts/games/road_rage/sound_lib.gd")
const RaceAudio = preload("res://scripts/games/road_rage/road_rage_audio.gd")   # engines, tyres, boosts
## How to Play + stats. Not preloaded: older apps may not have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
## Gamepad button -> part of the Pad (a gas, b brake, x drift, y item): RT, LT, A, X, B.
const JOY_MAP := {"fire": "a", "lt": "b", "a": "x", "x": "y", "b": "y"}
## Tables of 2-6 people over the internet. Not preloaded: older apps lack it (then no Online).
const ONLINE_TABLE_PATH := "res://scripts/common/online_table.gd"
const HIT_COINS := 5           # coins for a weapon hit on a rival; a slipstream pays one a second
const NAME_MAX := 14
const ONLINE_MAX := 4          # people in one race (message volume: see the notes)
const NET_SEND_SEC := 0.2      # each phone tells the others where its karts are this often
const WORD_WAIT := 3.0        # online: the result card waits this long for the word on the order
const HELP := preload("res://scripts/games/road_rage/road_rage_help.gd")
const SAVE_PATH := "user://road_rage_save.json"
const PREFS_PATH := "user://road_rage_prefs.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # APK-side: load() guarded, older apps stay local
const Unlocks = preload("res://scripts/games/road_rage/road_rage_unlocks.gd")   # vehicles, racers, colors, trails
const Ghosts = preload("res://scripts/games/road_rage/road_rage_ghosts.gd")     # Time Trial runs that drive again
const TRIAL_CLASS := 2         # Time Trial runs at one speed for everybody, or times could not be compared
const RED := Color("ff3b30")
const GOLD := Color("ffd23f")
const GO := Color("2bd46a")
const INK := Color("14121c")
const SPEED_NAMES := ["Easy", "Normal", "Hard", "Extreme"]
## Extreme (2026-12-28, owner: "harder races"): a single race or a race for two at the Legends Cup's pace. The race engine
## knows three classes: this one is Hard with a higher top speed and sharper rivals. Never online (old phones know three).
const EXTREME := {"top": 37.0, "skill": 1.035, "cuts": 0.7}
const Cars = preload("res://scripts/games/road_rage/road_rage_cars.gd")
## Coins for a finish, by place (times COIN_CLASS for the speed class). Coins are play money: won
## here, spent in the Garage on vehicles that only look different. Never sold.
const COIN_PLACE := [60, 45, 35, 25, 20, 15]
const COIN_CLASS := [1.0, 1.25, 1.5]
const COIN_TROPHY := [150, 80, 40]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var world
var warm                  # warm_start.gd: no freeze when the shaders are new
var pad = null            # the shared Pad (one player)
## "color": the player's paint (index into Cars.PAINTS; the first six are the old kart colours, so
## an old save keeps its colour). "car" / "owned" / "coins": the Garage.
var prefs := {"mode": "gp", "track": 0, "cup": 0, "speed": 1, "color": 0, "best": {}, "car": "kart", "owned": ["kart"], "coins": 0,
	"racer": "racer", "trail": "none", "owned_racer": [], "owned_trail": [], "got": [], "rule": "race", "ghosts": true,
	"cups": {}, "rush": {}, "rush_best": 0, "feats": {}, "found": {}, "old_player": false, "name": "", "starts": 0}
## (2026-12-26) "cups": cup id -> best final place · "rush": cup id -> most coins in its Coin Rush · "found": hidden
## shortcuts driven ("track:number") · "feats": counters for the earned items · "old_player": had the game when it
## had four cups, all open: they stay open for them. · "got" ("kind:id"): what a subscriber took from the Shop for nothing.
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
var race_coins := {"hits": 0, "slip": 0}      # earned on the road in this race, paid on the result card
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
var use_prev := [false, false]
var _over_tw: Tween
## Weak built-in chips draw the 3D view smaller than the screen. How much smaller follows the frame time
## (2026-12-26; it was a fixed 0.6): sharper when there is time to spare, softer when it gets slow.
var _tune := false
var _sharp := 0.7
var _slow := 0.028       # the frame time lately, seconds
var _tune_t := 0.0

func _ready() -> void:
	preload("res://scripts/games/road_rage/road_rage_i18n.gd").install(self)
	Orientation.lock_landscape()
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		_take_prefs(d)
	_check_prefs()
	ghosts = Ghosts.new()
	add_child(ghosts)
	_build_ui()
	_music("prepare", "techno", 0)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("road_rage", PREFS_PATH, _progress_score, _on_cloud_progress, _merge_progress)
		add_child(cloud)

func _take_prefs(d: Dictionary) -> void:
	for key in d:
		prefs[key] = d[key]
	if not d.has("cups"):
		prefs["old_player"] = true

func _check_prefs() -> void:
	if not prefs.has("auto_gas"):
		prefs["auto_gas"] = DisplayServer.is_touchscreen_available()
	prefs.color = int(prefs.color) if int(prefs.color) >= 0 and int(prefs.color) < Unlocks.list("color").size() else 0
	prefs.track = clampi(int(prefs.track), 0, Tracks.count() - 1)
	prefs.cup = clampi(int(prefs.cup), 0, Tracks.CUPS.size() - 1)
	for key in ["cups", "rush", "feats", "found", "best"]:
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
	return n + 10 * ((d.get("found", {}) as Dictionary).size() + Unlocks.bests(d)) + int(d.get("coins", 0)) / 100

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
		for key in ["rush", "feats", "found"]:   # the highest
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
		out["old_player"] = bool(out.get("old_player", false)) or bool(d.get("old_player", false)) or not d.has("cups")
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
			pad.set_state("y", {"sub": tr("Item").to_upper()})
		# A gamepad (owner, 2026-12-28): right trigger = gas, left trigger = brake, A = handbrake (drift),
		# X / B / Y = use the item. Older apps have no joy_map: there A B X Y stay gas, brake, drift, item.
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
		tbl = load(ONLINE_TABLE_PATH).new("road_rage", "Karting Chaos", _online_state)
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
		"title_colors": [RED, GOLD, Color.WHITE],
		"landing_colors": [Color("1a0c10"), Color("3a1014")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"play_look": "slash", "play_color": Color("ff4632"),  # STANDARDS §9.8a
		"accent": RED,
		"subtitle": "Kart racing with items: drift, draft and fight your way to the front.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🏆  Grand Prix", "action": start_gp_last},
			{"text": "🏁  Single Race", "action": start.bind("race", -1)},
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
		"helps": [{"text": "🚀 Triple Nitro", "how": "Puts a Triple Nitro in your empty item slot.", "action": _help_nitro}],
		"daily_helps": true,   # the money model (2026-12-23): 1 help, back after 12 h; subscribers 5 a day
		"board": "Wins",
		"board_note": "Races you finished first, in any mode against rivals. A race with a help does not count.",
	})
	add_child(home)
	warm = Warm.new()
	add_child(warm)
	warm.card({"title": tr("Getting the track ready…"), "color": GOLD, "dark": INK, "art": "res://games/road_rage/landing_bg.jpg"}, home)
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
	return OS.has_environment("RR_TOUCH") or DisplayServer.is_touchscreen_available()

func _draw_pause() -> void:
	var c := pause_btn.size / 2.0
	for sx in [-1.0, 1.0]:
		var r := Rect2(c + Vector2(sx * 11.0 - 6.0, -17.0), Vector2(12.0, 34.0))
		pause_btn.draw_rect(r.grow(4.0), INK)
		pause_btn.draw_rect(r, GOLD if pause_btn.is_hovered() else Color.WHITE)

func _draw_home_logo(c: Control) -> void:
	Carousel.draw_flag(c, Rect2(c.size / 2.0 - Vector2(60, 60), Vector2(120, 120)), 0.0)

# ---------- starting ----------

func start_gp_last() -> void:
	start_gp(int(prefs.cup))

## The hub demo: the Rookie Cup and its tracks, no online (owner 2026-12-24).
func _demo_locked(p_track: int) -> bool:
	return HomeKit.demo("road_rage") and not (p_track in Tracks.CUPS[0].tracks)

func _demo_card() -> void:
	racing = false
	home.demo_home("road_rage")

## May this cup be raced? The first one always; the next once you were in the top three of the one before.
func cup_open(i: int) -> bool:
	if i <= 0 or (bool(prefs.old_player) and i < 4):
		return true
	return cup_place(i - 1) <= 3 or cup_place(i) < 9

## Best final place in a cup (9 = not finished yet).
func cup_place(i: int) -> int:
	return int((prefs.cups as Dictionary).get(str(Tracks.CUPS[i].id), 9))

func start_gp(cup: int) -> void:
	if warm.first(start_gp.bind(cup)):
		return
	cup = clampi(cup, 0, Tracks.CUPS.size() - 1)
	if cup > 0 and HomeKit.demo("road_rage"):
		_demo_card()
		return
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
	_begin("gp", int(r.track), {"mirror": r.mirror, "laps": r.laps, "rule": "ko" if r.ko else "race", "top": c.top, "skill": c.skill, "cuts": c.cuts})

func in_bonus() -> bool:
	return engine != null and engine.rule == "coins"

## p_track -1 = the track picked last.
func start(p_mode: String, p_track: int) -> void:
	if warm.first(start.bind(p_mode, p_track)):
		return
	if p_track >= 0:
		prefs.track = clampi(p_track, 0, Tracks.count() - 1)
	var opts := {"rule": str(prefs.rule)} if p_mode in ["race", "versus"] else {}
	if p_mode in ["race", "versus"] and int(prefs.speed) >= 3:
		opts.merge(EXTREME)
	_begin(p_mode, int(prefs.track), opts)

func _begin(p_mode: String, p_track: int, opts: Dictionary = {}) -> void:
	if p_mode != "online" and _demo_locked(p_track):
		_demo_card()
		return
	mode = p_mode
	track_i = p_track
	race_opts = opts
	helped = false
	race_coins = {"hits": 0, "slip": 0}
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
		engine.setup(track_i, people, clampi(int(net_state.get("speed", 1)), 0, 2), false, 6, -1, {"rule": "ko" if int(net_state.get("k", 0)) == 1 else "race"})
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
	use_prev = [false, false]
	_layout_views()
	_music("play", "techno", track_i % 4)
	_show_world()
	if info and info.has_method("level_start"):
		info.level_start("race")

# ---------- the first look at a race (2026-12-31, warm_start.gd) ----------

## A new race is there: seen once the driver has everything it needs, a card with a bar until then.
func _show_world() -> void:
	warm.take(world.race_root(), views)

func _on_warm() -> void:
	_rest_views()

## Nobody sees the race behind the Landing: it is not drawn there.
func _rest_views() -> void:
	warm.rest(views, home.home.visible)

## First start only: the race PLAY would begin, built behind the menu piece by piece, so its shaders are there sooner.
func _ahead_steps() -> Array:
	var ti := int(prefs.track)
	if str(prefs.mode) == "gp":
		ti = int(Tracks.race_of(int(prefs.cup), 0).track)
	var e = Eng.new()
	e.setup(clampi(ti, 0, Tracks.count() - 1), 1, 1, false, 6, -1, {})
	world.set_skin(skin)
	return world.race_steps(e)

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
		looks[1] = {"car": "kart", "col": Cars.paint(mine + 1)}
		taken.append(posmod(mine + 1, Cars.PAINTS.size()))
	if mode == "online":
		net_looks.clear()
		var people := clampi(int(net_state.get("n", 2)), 2, ONLINE_MAX)
		for id in engine.karts.size():
			if id != my_id:
				# people: their seat's paint until theirs arrives; the computer: paints 6 and up
				looks[id] = {"car": "kart", "col": Cars.paint(id if id < people else id + 4)}
	else:
		var next := 0
		for id in engine.karts.size():
			if looks.has(id):
				continue
			while taken.has(next):
				next += 1
			taken.append(next)
			looks[id] = {"car": "kart", "col": Cars.paint(next)}   # the computer always drives a plain kart (owner, 2026-12-23)
	world.looks = looks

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
# each phone sends its karts every NET_SEND_SEC ("k"), and at once the items it uses ("use"),
# the hits its karts take ("hit") and the things they ran into ("gone"). Nothing is stored.

func online_host(p_track: int) -> void:
	if tbl == null:
		return
	if HomeKit.demo("road_rage"):
		home.open_full("road_rage")
		return
	prefs.track = clampi(p_track, 0, Tracks.count() - 1)
	save_prefs()
	net_state = {}
	tbl.host_table(ONLINE_MAX, tr(str(Tracks.TRACKS[int(prefs.track)].name)) + " · " + tr(SPEED_NAMES[mini(int(prefs.speed), 2)]))

func online_join() -> void:
	if HomeKit.demo("road_rage"):
		home.open_full("road_rage")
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

## Added to a track's number on the wire: a phone with laps of another shape sees at once that it cannot join (one
## from before 2026-12-27 finds a track it does not have, and says the host is newer).
const NET_SHAPE := 1000 * (Tracks.VERSION - 1)

## Host: a new race for the whole table.
func _net_new_race(p_track: int) -> void:
	net_state = {"r": int(Time.get_unix_time_from_system()) % 100000000, "track": p_track + NET_SHAPE, "speed": mini(int(prefs.speed), 2), "n": clampi(tbl.players().size(), 2, ONLINE_MAX), "k": 1 if str(prefs.rule) == "ko" else 0}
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
			if p.get("x") is Array and engine.rule == "ko" and not engine.ko_judge:
				engine.net_ko(p.x)
			if p.get("f") is Array:      # the word on the final order (engine.net_word); empty while the race is on
				_word_on = _word_on or _from == 1 or not tbl.host_here()      # an older host never sends one
				if engine.net_hear(p.f) and over_shown:
					_net_card()
			# that person's vehicle and paint ride along
			var id := _from - 1
			if id >= 0 and id != my_id and id < engine.karts.size() and engine.kart(id).human and p.has("c"):
				var look := [str(p.get("v", "kart")), int(p.get("c", 0)), str(p.get("w", "racer")), str(p.get("t", "none"))]
				if net_looks.get(id) != look:
					net_looks[id] = look
					world.set_look(id, str(Cars.CARS[Cars.index_of(look[0])].id), Unlocks.color(look[1]), {"shine": Unlocks.shines(look[1]), "racer": str(Unlocks.item("racer", look[2]).id), "trail": str(Unlocks.item("trail", look[3]).id)})
		"use":
			engine.net_use(p)
		"hit":
			engine.net_hit(p)
		"gone":
			engine.net_gone(int(p.get("o", -1)))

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
		if engine.rule == "ko" and engine.ko_judge:
			msg["x"] = engine.ko_log
		tbl.send_event("k", msg)

## Is this kart driven on this phone by a person?
func is_mine(id: int) -> bool:
	if mode == "online":
		return id == my_id
	return engine.kart(id).human

func _load_saved_game() -> void:
	if warm.first(_load_saved_game):
		return
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not d.has("points"):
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
			race_coins = {"hits": int(d.race_coins.get("hits", 0)), "slip": int(d.race_coins.get("slip", 0))}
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
	if racing and engine.t > 0.0 and not engine.done:
		d["snap"] = engine.snapshot()
		d["race_coins"] = race_coins.duplicate()
		d.snap["track"] = track_i
		d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary):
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
	if warm.busy and mode != "online":      # its shaders are being made: the race has not begun
		if audio.on:
			audio.stop()
		return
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
		if warm.busy:
			return           # the others race on; nothing to see here yet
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
	var use := false
	if mode == "versus":
		if p == 0:
			steer = float(_key(KEY_D)) - float(_key(KEY_A))
			gas = _key(KEY_W)
			brake = _key(KEY_S)
			drift = _left_shift
			use = _key(KEY_E)
		else:
			steer = float(_key(KEY_RIGHT)) - float(_key(KEY_LEFT))
			gas = _key(KEY_UP)
			brake = _key(KEY_DOWN)
			drift = _right_shift
			use = _key(KEY_ENTER) or _key(KEY_KP_ENTER)
	else:
		steer = float(_key(KEY_RIGHT)) - float(_key(KEY_LEFT))
		gas = _key(KEY_UP)
		brake = _key(KEY_DOWN)
		drift = _key(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)
		use = _key(KEY_E) or _key(KEY_ENTER) or _key(KEY_CTRL)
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
				use = use or pad.is_down("y")
			else:
				# An app whose Pad has no joy_map turns the gamepad's A B X Y into its own a b x y (gas, brake,
				# drift, item): a part counts only while the gamepad button behind it is up, i.e. a finger has it.
				gas = gas or (pad.is_down("a") and not j.a) or (v.y < -0.6 and not joy)
				brake = brake or (pad.is_down("b") and not j.b) or (v.y > 0.6 and not joy)
				drift = drift or (pad.is_down("x") and not j.x)
				use = use or (pad.is_down("y") and not j.y)
				if not pad.has_method("gamepad_active"):     # an app from before gamepads: the stick too
					steer += float(j.steer)
			# The gamepad itself, read here as well (owner, 2026-12-29: on his app the triggers did nothing and
			# B still braked): the same buttons whatever the app's Pad does with them.
			gas = gas or j.rt
			brake = brake or j.lt
			drift = drift or j.a
			use = use or j.x or j.b or j.y
		else:
			var j2 := _joy_read()
			steer += float(j2.steer)
			gas = gas or j2.rt
			brake = brake or j2.lt
			drift = drift or j2.a
			use = use or j2.x or j2.b or j2.y
	var tp: TouchPad = touch[p]
	var auto := bool(prefs.auto_gas)
	if tp.visible:
		steer += float(tp.down("right")) - float(tp.down("left"))
		drift = drift or tp.down("drift")
		use = use or tp.down("item")
		gas = gas or tp.down("drift") or tp.down("item") or tp.down("left") or tp.down("right") if engine.t < 0.0 else gas
		auto = true
	if auto and engine.t >= 0.0 and not brake:
		gas = true
	k.in_steer = clampf(steer, -1.0, 1.0)
	k.in_gas = gas
	k.in_brake = brake
	k.in_drift = drift
	if use and not use_prev[p]:
		k.in_use = true
	use_prev[p] = use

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
		# on and still takes boxes), and nothing at all once everyone here has finished (owner, 2026-12-28).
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
					h.say([tr("MINI-TURBO!"), tr("SUPER TURBO!"), tr("ULTRA TURBO!")][int(ev[2]) - 1], World.TURBO_COLORS[int(ev[2]) - 1])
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
			"box":
				if h:
					_lib("reward/coin_plingy", -6.0)
			"item":
				if h:
					_lib("reward/powerup", -6.0)
			"use":
				var it := int(ev[2])
				if it == Eng.STORM:
					_lib("scifi/low_frequency_explosion", -2.0)
					for hh in huds:
						hh.flash = 1.0
				elif h:
					if it in [Eng.SEEKER, Eng.BOUNCER, Eng.SKYFALL]:
						_lib("scifi/laser_small", -6.0)
					elif it in [Eng.NITRO, Eng.TRIPLE]:
						audio.nitro(1.0)
						audio.backfire(-6.0)
					elif it == Eng.SHIELD:
						audio.shot("bubble_on")
					elif it == Eng.RAGE:
						_sfx("powerup")
						audio.nitro(1.0)
					else:
						_sfx("powerup")
			"spin", "flip":
				if h:
					h.say(tr("OUCH!"), RED)
					_lib("scifi/explosion_crunch", -5.0)
				var by := int(ev[2])
				if by >= 0 and by != who and is_mine(by) and (by < 2 or mode == "online"):
					race_coins.hits = int(race_coins.hits) + HIT_COINS
					huds[0 if mode == "online" else by].say(tr("HIT!") + "  +%d" % HIT_COINS, GO)
					_sfx("hit")
					_stat("Hits landed")
			"shield_pop":
				if h:
					h.say(tr("BLOCKED!"), Color("9be8ff"))
					audio.shot("bubble_pop")
				var pk = engine.kart(who)
				world.blast(pk.pos, pk.y + 0.4, 3.4, Color(0.5, 0.92, 1.0, 0.7))
			"wall":
				world.karts[who].scrape = 0.18
				if h and audio.may_knock():
					_lib("impact/plate_heavy", -7.0)
			"bump":
				if h or (int(ev[2]) >= 0 and is_mine(int(ev[2]))):
					_lib("impact/metal_heavy", -8.0)
			"fall":
				if h:
					_sfx("lose")
			"lap":
				if h:
					var lap := int(ev[2])
					h.say(tr("FINAL LAP!") if lap == engine.laps else tr("LAP %d/%d") % [lap, engine.laps], GOLD)
					_sfx("notify")
			"finish":
				if h:
					h.say(tr("FINISH!"), GOLD)
					_sfx("win" if engine.kart(who).place <= 3 else "draw")
				if engine.kart(who).human and who < world.karts.size():
					World.Fx.confetti(world, world.karts[who])
			"left":
				if mode == "online" and engine.kart(who).human:
					huds[0].say(tr("%s left") % kart_name(who), RED)
			"cut_in":
				if h:
					var spot := "%s:%d" % [engine.track.id, int(ev[2])]
					if not prefs.found.has(spot):
						prefs.found[spot] = 1
						_earn(25)
						_stat("Shortcuts found")
						h.say(tr("SHORTCUT FOUND!"), GO)
						_sfx("record")
			"rustle":
				if h:
					_lib("impact/plate_heavy" if engine.track.theme in ["lava", "viral"] else "impact/footstep_snow" if engine.track.theme == "snow" else "impact/footstep_grass", -2.0)
			"coin":
				world.extras.take_coin(int(ev[2][0]))
				_lib("reward/coin_plingy", -9.0 if int(ev[2][1]) == 1 else -4.0)
			"knocked":
				var out_k = engine.kart(who)
				world.blast(out_k.pos, out_k.y + 0.6, 4.0, Color(1.0, 0.3, 0.2, 0.8))
				if h:
					h.say(tr("KNOCKED OUT!"), RED)
					_sfx("lose")
				else:
					for hh in huds:
						hh.say(tr("%s is out!") % kart_name(who), GOLD)
					_sfx("notify")
			"blast":
				world.blast(ev[2][0], float(ev[2][1]))
				_lib("scifi/explosion_crunch", -3.0)
			"over":
				racing = false
				_over_tw = create_tween()
				_over_tw.tween_interval(2.2)
				_over_tw.tween_callback(_show_result)
	_mute = false
	engine.events.clear()

# ---------- the end of a race ----------


## Sounds of the race are off for the event in hand (see _events).
var _mute := false

func _all_done() -> bool:
	for k in engine.karts:
		if is_mine(k.id) and not k.finished:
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
	return tr("OUT") if is_equal_approx(secs, -1.0) else ("-" if secs < 0.0 else time_text(secs))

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
			note = [tr("GOLD TROPHY!"), tr("SILVER TROPHY!"), tr("BRONZE TROPHY!")][rank - 1] if rank <= 3 else ""
			if rank <= 3:
				trophy = "cup_%s_%s" % [Tracks.CUPS[cup_i].id, ["gold", "silver", "bronze"][rank - 1]]
				pay += int(round(int(COIN_TROPHY[rank - 1]) * (1.0 + 0.12 * cup_i)))
			if rank == 1:
				_stat("Cups won")
			_sfx("win" if rank <= 3 else "draw")
			next_text = tr("BONUS ROUND")      # a Coin Rush closes every cup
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
	# weapon hits and slipstream seconds (owner 2026-12-26)
	var extra := int(race_coins.hits) + int(race_coins.slip)
	if extra > 0:
		var parts: Array = []
		if int(race_coins.hits) > 0:
			parts.append(tr("Hits +%d") % int(race_coins.hits))
		if int(race_coins.slip) > 0:
			parts.append(tr("Slipstream +%d") % int(race_coins.slip))
		lines.append({"place": 0, "id": -1, "text": "   ".join(parts)})
		pay += extra
		race_coins = {"hits": 0, "slip": 0}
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
	var more: bool = on < Tracks.CUPS.size() and cup_open(on) and not HomeKit.demo("road_rage")
	_finish_card(tr("Coin Rush"), tr("NEW BEST!") if got > old and old > 0 else "", lines, tr("NEXT CUP") if more else tr("Done").to_upper(), got)

## The result card's green button.
func on_next() -> void:
	if mode == "online" or (tbl != null and tbl.is_online()):
		if tbl.is_host() and started:
			_net_new_race((track_i + 1) % Tracks.count())   # the table tours the tracks
		return
	result.visible = false
	if mode == "gp":
		if int(gp.race) > Tracks.CUPS[int(gp.cup)].tracks.size():      # the bonus round is over too
			var on := int(gp.cup) + 1
			if on < Tracks.CUPS.size() and cup_open(on) and not HomeKit.demo("road_rage"):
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

func _options_controls(body: VBoxContainer) -> void:
	body.add_child(home.section(tr("Accelerate by itself")))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.auto_gas) else 1, _pick_auto))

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
	body.add_child(home.section(tr("Ghosts in Time Trial")))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.ghosts) else 1, _pick_ghosts))
	# paint and vehicle: the Garage (Landing)

func _pick(i: int, key: String) -> void:
	prefs[key] = i
	save_prefs()

func _pick_ghosts(i: int) -> void:
	prefs.ghosts = i == 0
	save_prefs()

func _pick_auto(i: int) -> void:
	prefs.auto_gas = i == 0
	save_prefs()

## 🚀 help: a Triple Nitro in an empty item slot.
func _help_nitro() -> bool:
	if not racing or engine == null or engine.t < 0.0 or mode in ["online", "versus", "trial"] or in_bonus():
		return false      # against people, or for a time or a coin count: no helps
	var k = engine.kart(0)
	if k.item >= 0 or k.roul > 0.0 or k.finished:
		return false
	k.item = Eng.TRIPLE
	k.item_n = 3
	helped = true
	return true

## Classic: each track by day (or its own night). Voodoo: every track at a witching hour, skull
## helmets, green neon.
func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		if not started:       # a race warm_start.gd made behind the menu: gone, not dressed anew
			warm.stop()
			world.engine = null
		world.set_skin(skin)
		if started and engine != null:
			if mode == "trial" and bool(prefs.ghosts):
				world.add_ghosts(ghosts.of(str(engine.track.id)))
			world.add_camera(my_id, null).make_current()
			if mode == "versus":
				world.add_camera(1, views[1]).make_current()
			_show_world()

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
	_review_menu.pick_mode = "trial" if id == "trial" else "race"
	home.go_screen("track" if id == "trial" else id)

func review_ko() -> void:
	review_track(2, 12.0, {"rule": "ko"})

func review_coins() -> void:
	start_gp(0)
	gp.race = 3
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
	race_coins = {"hits": 15, "slip": 7}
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
	_begin("race", (track_i + 1) % Tracks.count())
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
	review_track(int(OS.get_environment("RR_TRACK")), float(OS.get_environment("RR_SECS")))

func review_versus() -> void:
	_begin("versus", track_i)
	engine.t = -0.2
	review_auto()

func review_rage() -> void:
	var k = engine.kart(0)
	k.item = Eng.RAGE
	k.item_n = 1
	k.in_use = true

func review_items() -> void:
	for i in engine.karts.size():
		var k = engine.kart(i)
		k.item = [Eng.SEEKER, Eng.OIL, Eng.SHIELD, Eng.BOUNCER, Eng.DECOY, Eng.SKYFALL][i % 6]
		k.item_n = 1
		k.in_use = true

func review_finish() -> void:
	for k in engine.karts:
		k.prog = float(engine.laps * int(engine.track.n) - 3)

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
		if OS.get_environment("RR_CAR") != "":
			prefs.car = OS.get_environment("RR_CAR")
		if OS.get_environment("RR_PAINT") != "":
			prefs.color = int(OS.get_environment("RR_PAINT"))
		home.go_screen("garage")
	elif _review_menu != null:
		_review_menu._step_worn("car", 1)

# ---------- item pictures (HUD, How to Play) ----------

## Redrawn 2026-12-25 (owner: "the icons for the power ups also need work"): every picture is
## drawn in a square from -1 to 1 with a dark outline, shading and a highlight, then scaled into
## `r`. (Before: two or three flat rectangles and circles each.)
const ICON_INK := Color("14121c")

static func _rr(x: float, y: float, w: float, h: float, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for corner in 4:
		var cx := x + (w - rad if corner in [0, 3] else rad)
		var cy := y + (h - rad if corner in [0, 1] else rad)
		for k in 5:
			var a := corner * PI / 2.0 + k * PI / 8.0
			pts.append(Vector2(cx + cos(a) * rad, cy + sin(a) * rad))
	return pts

static func _ell(cx: float, cy: float, rx: float, ry: float, n: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		pts.append(Vector2(cx + cos(TAU * k / n) * rx, cy + sin(TAU * k / n) * ry))
	return pts

## A filled shape with the dark outline round it.
static func _shape(c: CanvasItem, pts: PackedVector2Array, col: Color, ink: float = 0.11) -> void:
	if ink > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		c.draw_polyline(loop, ICON_INK, ink, true)
	c.draw_colored_polygon(pts, col)

static func _bottle(c: CanvasItem) -> void:
	_shape(c, _rr(-0.2, -0.86, 0.4, 0.2, 0.06), Color("e23b2e"))
	_shape(c, _rr(-0.13, -0.7, 0.26, 0.32, 0.05), Color("d5dae2"))
	_shape(c, _rr(-0.32, -0.42, 0.64, 1.24, 0.2), Color("2f8fff"))
	_shape(c, _rr(-0.32, 0.3, 0.64, 0.52, 0.2), Color("1f6fd9"), 0.0)
	_shape(c, _rr(-0.23, -0.28, 0.1, 0.78, 0.045), Color(1, 1, 1, 0.55), 0.0)
	_shape(c, PackedVector2Array([Vector2(0.1, -0.18), Vector2(-0.16, 0.2), Vector2(0.0, 0.2), Vector2(-0.1, 0.56), Vector2(0.2, 0.1), Vector2(0.05, 0.1)]), GOLD, 0.07)

static func draw_item(c: CanvasItem, item: int, r: Rect2) -> void:
	var o := r.get_center()
	var s := minf(r.size.x, r.size.y) / 2.0
	var sc := Vector2(s, s)
	c.draw_set_transform(o, 0.0, sc)
	match item:
		Eng.NITRO:
			# a nitro bottle, tipped over, with the wind behind it
			for k in 3:
				c.draw_line(Vector2(-0.95, -0.3 + k * 0.3), Vector2(-0.55 - 0.1 * (k % 2), -0.3 + k * 0.3), Color(1, 1, 1, 0.75), 0.07, true)
			c.draw_set_transform(o + Vector2(0.12, 0.02) * s, 0.5, sc * 0.95)
			_bottle(c)
		Eng.TRIPLE:
			for k in [0, 2, 1]:
				c.draw_set_transform(o + Vector2((k - 1) * 0.5, 0.1 * absf(k - 1.0)) * s, (k - 1) * 0.32, sc * 0.72)
				_bottle(c)
		Eng.SEEKER:
			# a rocket on its way up and to the right, a ring of the target behind it
			c.draw_arc(Vector2(0.3, -0.3), 0.5, 0.0, TAU, 24, Color(1, 1, 1, 0.5), 0.07, true)
			c.draw_line(Vector2(0.3, -0.95), Vector2(0.3, -0.65), Color(1, 1, 1, 0.5), 0.07)
			c.draw_line(Vector2(0.95, -0.3), Vector2(0.65, -0.3), Color(1, 1, 1, 0.5), 0.07)
			c.draw_set_transform(o + Vector2(-0.08, 0.08) * s, PI / 4.0, sc * 0.92)
			_shape(c, PackedVector2Array([Vector2(-0.2, 0.5), Vector2(0, 1.08), Vector2(0.2, 0.5)]), Color("ff8a1a"))
			_shape(c, PackedVector2Array([Vector2(-0.1, 0.5), Vector2(0, 0.86), Vector2(0.1, 0.5)]), Color("fff3b0"), 0.0)
			for sx in [-1.0, 1.0]:
				_shape(c, PackedVector2Array([Vector2(sx * 0.2, 0.12), Vector2(sx * 0.56, 0.62), Vector2(sx * 0.2, 0.52)]), Color("f4f4f4"))
			_shape(c, _rr(-0.24, -0.46, 0.48, 1.02, 0.08), Color("e23b2e"))
			_shape(c, PackedVector2Array([Vector2(-0.24, -0.42), Vector2(-0.14, -0.78), Vector2(0, -1.0), Vector2(0.14, -0.78), Vector2(0.24, -0.42)]), Color("f4f4f4"))
			c.draw_rect(Rect2(-0.24, 0.3, 0.48, 0.1), GOLD)
			c.draw_circle(Vector2(0, -0.12), 0.15, ICON_INK)
			c.draw_circle(Vector2(0, -0.12), 0.1, Color("7fd6ff"))
			_shape(c, _rr(-0.17, -0.36, 0.07, 0.6, 0.03), Color(1, 1, 1, 0.45), 0.0)
		Eng.BOUNCER:
			# a spiked ball with a studded belt, bouncing
			c.draw_arc(Vector2(0, 0.98), 0.5, PI * 1.15, PI * 1.85, 10, Color(1, 1, 1, 0.6), 0.07, true)
			c.draw_set_transform(o + Vector2(0, -0.08) * s, 0.0, sc * 0.94)
			for k in 8:
				var a := TAU * k / 8.0 + 0.39
				var d := Vector2(cos(a), sin(a))
				var side := Vector2(-d.y, d.x) * 0.16
				_shape(c, PackedVector2Array([d * 0.55 + side, d * 0.98, d * 0.55 - side]), Color("d5dae2"), 0.09)
			_shape(c, _ell(0, 0, 0.64, 0.64, 28), Color("ff7a1a"))
			_shape(c, _ell(0, 0.14, 0.58, 0.46, 24), Color("e85f0a"), 0.0)
			c.draw_rect(Rect2(-0.63, -0.13, 1.26, 0.26), Color("1d1d24"))
			for k in 3:
				c.draw_circle(Vector2((k - 1) * 0.36, 0), 0.07, GOLD)
			c.draw_circle(Vector2(-0.24, -0.36), 0.12, Color(1, 1, 1, 0.65))
		Eng.OIL:
			# a drop falling into a slick, the sheen of oil on it
			_shape(c, _ell(0.0, 0.42, 0.9, 0.42, 26), Color("23222e"), 0.0)
			var rim := _ell(0.0, 0.42, 0.9, 0.42, 26)
			rim.append(rim[0])
			c.draw_polyline(rim, Color("8a7ad0"), 0.07, true)
			c.draw_arc(Vector2(-0.2, 0.4), 0.42, PI * 1.05, PI * 1.6, 10, Color("3fd0c0"), 0.06, true)
			c.draw_arc(Vector2(0.25, 0.48), 0.36, PI * 0.1, PI * 0.6, 10, Color("ff7ad0"), 0.06, true)
			c.draw_circle(Vector2(0.38, 0.3), 0.07, Color(1, 1, 1, 0.7))
			var drop := PackedVector2Array([Vector2(0, -0.95)])
			for k in 13:
				var a := PI * (-0.18 + 1.36 * k / 12.0)
				drop.append(Vector2(cos(a) * 0.3, -0.3 + sin(a) * 0.3))
			var loop := drop.duplicate()
			loop.append(drop[0])
			c.draw_polyline(loop, Color("8a7ad0"), 0.1, true)
			c.draw_colored_polygon(drop, Color("23222e"))
			c.draw_arc(Vector2(0, -0.32), 0.17, PI * 0.55, PI * 1.0, 8, Color(1, 1, 1, 0.75), 0.06, true)
		Eng.DECOY:
			# an item box gone bad: red, with horns and a "!"
			for sx in [-1.0, 1.0]:
				_shape(c, PackedVector2Array([Vector2(sx * 0.56, -0.44), Vector2(sx * 0.7, -0.96), Vector2(sx * 0.24, -0.56)]), Color("8a1a2a"))
			_shape(c, _rr(-0.66, -0.6, 1.32, 1.3, 0.24), Color("e2334f"))
			_shape(c, _rr(-0.66, 0.1, 1.32, 0.6, 0.24), Color("c22440"), 0.0)
			_shape(c, _rr(-0.5, -0.48, 1.0, 0.22, 0.1), Color(1, 1, 1, 0.3), 0.0)
			_shape(c, _rr(-0.11, -0.34, 0.22, 0.52, 0.09), Color.WHITE, 0.08)
			c.draw_circle(Vector2(0, 0.42), 0.15, ICON_INK)
			c.draw_circle(Vector2(0, 0.42), 0.11, Color.WHITE)
		Eng.SHIELD:
			# a bubble with a shield in it
			c.draw_circle(Vector2.ZERO, 0.8, Color(0.42, 0.89, 1.0, 0.28))
			c.draw_arc(Vector2.ZERO, 0.8, 0.0, TAU, 36, ICON_INK, 0.2, true)
			c.draw_arc(Vector2.ZERO, 0.8, 0.0, TAU, 36, Color("6be3ff"), 0.12, true)
			c.draw_arc(Vector2.ZERO, 0.62, PI * 1.08, PI * 1.5, 12, Color(1, 1, 1, 0.8), 0.07, true)
			_shape(c, PackedVector2Array([Vector2(-0.32, -0.3), Vector2(0, -0.4), Vector2(0.32, -0.3), Vector2(0.3, 0.08), Vector2(0, 0.44), Vector2(-0.3, 0.08)]), Color.WHITE, 0.09)
			_shape(c, PackedVector2Array([Vector2(0, -0.28), Vector2(0.21, -0.21), Vector2(0.2, 0.04), Vector2(0, 0.29)]), Color("2f8fff"), 0.0)
			_shape(c, PackedVector2Array([Vector2(0, -0.28), Vector2(-0.21, -0.21), Vector2(-0.2, 0.04), Vector2(0, 0.29)]), Color("6be3ff"), 0.0)
		Eng.RAGE:
			# a flame with a furious face
			var flame := PackedVector2Array([Vector2(0, -1.0), Vector2(0.26, -0.5), Vector2(0.5, -0.74), Vector2(0.6, -0.22), Vector2(0.84, -0.34), Vector2(0.78, 0.4), Vector2(0.44, 0.86),
				Vector2(-0.44, 0.86), Vector2(-0.78, 0.4), Vector2(-0.84, -0.34), Vector2(-0.6, -0.22), Vector2(-0.5, -0.74), Vector2(-0.26, -0.5)])
			_shape(c, flame, Color("ff2a1a"))
			var core := PackedVector2Array()
			for v in flame:
				core.append(Vector2(v.x * 0.64, v.y * 0.6 + 0.3))
			_shape(c, core, Color("ff9a1a"), 0.0)
			for sx in [-1.0, 1.0]:
				_shape(c, PackedVector2Array([Vector2(sx * 0.46, 0.0), Vector2(sx * 0.08, 0.2), Vector2(sx * 0.1, 0.42), Vector2(sx * 0.44, 0.36)]), Color.WHITE, 0.07)
				c.draw_circle(Vector2(sx * 0.22, 0.29), 0.07, ICON_INK)
			_shape(c, _rr(-0.2, 0.56, 0.4, 0.12, 0.04), ICON_INK, 0.0)
		Eng.STORM:
			# a thundercloud and its bolt
			for pass_i in 2:
				var grow := 0.09 if pass_i == 0 else 0.0
				var col := ICON_INK if pass_i == 0 else Color("6a7190")
				c.draw_circle(Vector2(-0.4, -0.3), 0.36 + grow, col)
				c.draw_circle(Vector2(0.08, -0.48), 0.44 + grow, col)
				c.draw_circle(Vector2(0.52, -0.26), 0.32 + grow, col)
				c.draw_colored_polygon(_rr(-0.76 - grow, -0.3 - grow, 1.6 + grow * 2.0, 0.4 + grow * 2.0, 0.19), col)
			c.draw_circle(Vector2(0.0, -0.58), 0.26, Color("8a92b5"))
			c.draw_circle(Vector2(-0.42, -0.38), 0.2, Color("8a92b5"))
			_shape(c, PackedVector2Array([Vector2(0.12, 0.0), Vector2(-0.3, 0.52), Vector2(-0.02, 0.52), Vector2(-0.2, 1.0), Vector2(0.4, 0.3), Vector2(0.1, 0.3), Vector2(0.34, 0.0)]), GOLD)
		Eng.SKYFALL:
			# a bomb coming down nose first on its target
			c.draw_arc(Vector2(-0.42, 0.78), 0.4, PI * 1.05, PI * 1.95, 12, Color("ff3a2a"), 0.08, true)
			for k in 3:
				c.draw_line(Vector2(0.5 + k * 0.17, -0.95 + k * 0.16), Vector2(0.3 + k * 0.17, -0.6 + k * 0.16), Color(1, 1, 1, 0.7), 0.06, true)
			c.draw_set_transform(o + Vector2(0.04, -0.06) * s, 0.5, sc * 0.9)
			_shape(c, PackedVector2Array([Vector2(-0.36, -0.98), Vector2(0.36, -0.98), Vector2(0.2, -0.46), Vector2(-0.2, -0.46)]), Color("e23b2e"))
			c.draw_rect(Rect2(-0.045, -0.98, 0.09, 0.5), ICON_INK)
			_shape(c, _ell(0, 0.5, 0.27, 0.3, 16), Color("e23b2e"))
			_shape(c, _ell(0, 0, 0.47, 0.62, 26), Color("3f4366"))
			c.draw_rect(Rect2(-0.46, -0.14, 0.92, 0.15), GOLD)
			_shape(c, _ell(-0.2, -0.22, 0.08, 0.26, 12), Color(1, 1, 1, 0.45), 0.0)
	c.draw_set_transform(Vector2.ZERO)

# (the HUD of one player's view: road_rage_hud.gd since 2026-12-26)

# ---------- touch buttons for one half of a split screen ----------

class TouchPad extends Control:
	const ZONES := {"left": Rect2(0.0, 0.7, 0.19, 0.3), "right": Rect2(0.19, 0.7, 0.19, 0.3), "drift": Rect2(0.6, 0.7, 0.2, 0.3), "item": Rect2(0.8, 0.7, 0.2, 0.3)}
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
			var word := {"left": "<", "right": ">", "drift": tr("Drift").to_upper(), "item": tr("Item").to_upper()}[z] as String
			var fs := int(minf(r.size.y * 0.3, r.size.x * 0.24)) if word.length() > 1 else int(r.size.y * 0.5)
			draw_string(font, r.position + Vector2(0, r.size.y / 2.0 + fs * 0.35), word, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, 0.85))

# (the result card: road_rage_result.gd since 2026-12-26)

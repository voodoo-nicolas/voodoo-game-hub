extends Control

## DEATH -- turn-based artillery with skeleton crews (owner's game, started
## 2026-12-14; docs/claude/death.md). M0 slice: two pre-made maps, crews of
## 2-4 skeletons, wind, four weapons, vs Computer (Easy / Normal / Hard) or
## 2 players on one phone. Landscape.
##
## Pieces: death_engine.gd (rules + physics, headless), death_terrain.gd
## (destructible pixel ground), death_ai.gd (computer), death_view.gd (world
## drawing), death_sky.gd (backdrop). Skeleton sprites are baked from the 3D
## model by tools/death_bake.py; maps are made by tools/death_maps.py.
##
## Menu style: the stock kit Landing for M0 (until 2026-12-14); now the
## carousel (death_carousel.gd, games/death/MENU_MAP.md): the owner's Landing
## picture with the menu in its empty left half. The flagship menu pass is M4.
##
## Controls: ◀ ▶ walk (a skeleton turns round before walking back), ⤴ jump,
## ▲ ▼ aim (or drag from your skeleton), hold 🔥 FIRE to charge and let go,
## the weapon button picks a weapon, ⏱ sets the grenade fuse. Drag elsewhere
## pans, pinch / wheel zooms. PC (owner 2026-12-14): A / D walk, W or Space jumps; Tab switches to
## aiming: W / S aim, A / D turn round, Q / E (or the slider by 🔥) set the power, Space fires at it.
## Arrows still walk + aim, Enter jumps, C next weapon, 1-5 fuse, R tilts the plank, Esc pause.
## M1 (2026-12-14): the weapon button opens a 4 x 4 grid of every weapon and
## tool (icons drawn in code, death_icons.gd; uses left per crew). Weapons
## that need a spot (Soul Seeker, Raven Swarm, Tombstone Drop, Soul Swap,
## Coffin Plank): tap the world to put the marker, then 🔥. On the Chain
## Hook: ◀ ▶ swing, ▲ ▼ climb, 🔥 or ⤴ lets go. Bat Wings: ▲ flaps, ◀ ▶
## steer, 🔥 folds them. ⟳ tilts the plank (PC: R).
## M2 (2026-12-14): the campaign (death_campaign.gd): 12 missions on six maps (17 on eight after pack v6),
## each hands out its weapons and opens on a card naming the new ones; 1-3 stars
## for the skeletons you bring home; progress in user://death_campaign.json,
## mirrored to the account (CloudSave). Landing: PLAY / CAMPAIGN / BATTLE.
## M3 (2026-12-14): online tables of 2-4 friends (OnlineTable, APK-side, load()
## guarded): Free for all (a crew each) or Team up (the friends on one side
## against the host's computer crews). Every phone runs the match; the phone
## whose crew is up drives the turn (the host drives the computer crews and a
## friend who has been away 6 s), the others watch with engine.hold on: "live"
## events carry the moving skeleton, "shot" / "jump" events replay those
## actions, and at the turn's end the driver's whole match ("end" move) is
## taken by everyone, so small differences never last past a turn. Online
## matches are never saved and never touch the local save.

const DeathEngine = preload("res://scripts/games/death/death_engine.gd")
const DeathAI = preload("res://scripts/games/death/death_ai.gd")
const DeathView = preload("res://scripts/games/death/death_view.gd")
const DeathSky = preload("res://scripts/games/death/death_sky.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const HomeKit = preload("res://scripts/games/death/home_kit.gd")
const Icons = preload("res://scripts/games/death/death_icons.gd")
const Carousel = preload("res://scripts/games/death/death_carousel.gd")
const SoundLib = preload("res://scripts/games/death/sound_lib.gd")
const Campaign = preload("res://scripts/games/death/death_campaign.gd")
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # STANDARDS §18; APK-side, load() guarded
const ONLINE_TABLE_PATH := "res://scripts/common/online_table.gd"   # APK-side (v0.39+): never preload
const FORWARD := ["death", "sudden", "rise", "over", "turn"]        # what the driver's turn end tells the others
const FOE_NAMES := ["Rattlebones", "Crypt Kickers"]
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SAVE_PATH := "user://death_save.json"
const PREFS_PATH := "user://death_prefs.json"
const Quick = preload("res://scripts/games/death/death_quick.gd")
const CUSTOM_MAX := 6        # CREATE GAME: up to 6 crews (the map holds ~18 skeletons)
const LEVELS := ["", "Easy", "Normal", "Hard"]
const CREW_SIZES := [2, 3, 4]
const TURN_TIMES := [30, 45, 60]   # M4: ⚙ Options (online: the host's)
## M4 online emotes: a fixed set (no typing, no chat: names only, as the content rating says). Sent as a key.
const EMOTES := {"nice": "Nice shot!", "oops": "Oops!", "haha": "Ha ha!", "gg": "Good game"}
const EMOTE_GAP := 3.0        # seconds between two of yours

var info = null
var home
var engine
var ai
var view: Node2D
var sky: Node2D
var hud: Control
var touch: Control
var started := false
var mode := "cpu"            # cpu / local / campaign / online
var mission := -1            # campaign mission index (mode "campaign")
var pending_mission := -1    # the mission the CAMPAIGN screen picked
var progress := {}           # campaign stars (death_campaign.gd)
var cloud = null
var cpu_level := 2
var crew := 3
var map_choice := -1         # -1 = random
var turn_secs := 45          # M4 ⚙ Options
var crates_pref := true      # M4 ⚙ Options (since 2026-12-15: CREATE GAME)
## Owner 2026-12-15 menu: RANDOM QUICK GAME (a difficulty, then a random battle, death_quick.gd) and CREATE
## GAME (crews, teams, sizes, turn time, crates, map; on this phone or online). Match settings left ⚙ Options.
var quick_level := 1         # the last quick game's difficulty (0 Easy .. 3 Insane)
var quick := {}              # the quick battle being played (Restart plays the same line-up again)
## CREATE GAME's crews: who plays ("human" on this phone, "cpu1".."cpu3"), team (0-3 = A-D), size (1-4)
var custom := [{"who": "human", "team": 0, "size": 3}, {"who": "cpu2", "team": 1, "size": 3}]
var custom_humans := 1       # people on this phone in the custom game being played
## CREATE GAME rules (owner 2026-12-15: "the turn times, enemies per team, crates, etc. and other factors"):
## hp = each skeleton's starting health, wind 0 off / 1 normal / 2 strong, sea = the turn the sea starts
## rising (0 = never), relics = fossil skulls on the map, weapons "all" / "basic", ammo 1 normal / 2 double
var rules := {"hp": 100, "wind": 1, "sea": 30, "relics": true, "weapons": "all", "ammo": 1, "sky": "random", "fog": 1}
const RULE_CHOICES := {"hp": [50, 100, 150, 200], "wind": [0, 1, 2], "sea": [10, 20, 30, 0], "relics": [true, false],
		"weapons": ["all", "basic"], "ammo": [1, 2], "sky": ["random", "night", "dusk", "gloom"], "fog": [1, 2, 0]}
var fast := false            # the battle runs at 3x: no person's skeleton is left standing
var howl_t := 35.0
var ctl_opacity := 100       # Dec-2026 audit (STANDARDS §19a): the on-screen buttons' opacity, 0-100 % (⚙ Options)
const CTL_NODES := ["Left", "Right", "Jump", "Up", "Down", "Fire"]           # 2026-12-16: seconds to the next far-off wolf howl on a night battle
var btn_emote: Button
var emote_row: HBoxContainer
var emote_t := 0.0
var snapshot := {}           # engine state at the start of the current turn
var result_done := false

# camera
var zoom := 1.0
var focus := Vector2(1024, 600)
var manual_t := 0.0           # seconds left of player-chosen camera
var drag_from := Vector2.ZERO
var drag_mode := ""          # "", "aim", "pan"
var touches := {}
var pinch_d := 0.0

# controls
var held := {}
var charging := false
var last_power := 0.6        # the power of this phone's last shot: the Easy arc shows it before charging
var power := 0.0
var aim_mode := false        # PC: Tab switches WASD between moving and aiming
var pc_power := 0.6          # PC: the power slider (Space fires at it while aiming)
var power_slider: VSlider
var lbl_mode: Label

# computer turn
var cpu_state := ""          # think, face, aim, charge, walk, done
var cpu_t := 0.0
var cpu_plan := {}

# hud parts
var lbl_timer: Label
var lbl_team: Label
var lbl_goal: Label          # M4: the mission goal under the crew name
var lbl_wind: Label
var wind_bar: Control
var btn_weapon: Button
var btn_fuse: Button
var btn_tilt: Button
var lbl_hint: Label
var tray_buttons := {}       # weapon id -> Button in the grid
var bars: Control
var banner: Label
var banner_t := 0.0
var tray: PanelContainer
var over_panel: PanelContainer
var lbl_over: Label
var stars_won := -1          # the result's stars (-1 = none shown)
var stars_ctl: Control
var btn_again: Button
var btn_next: Button
var intro_card: Control         # the mission's opening words over the map (was a PanelContainer card)
var intro_box: VBoxContainer
var intro_fog: TextureRect
var controls := []           # buttons hidden on the computer's turn
var lbl_cpu: Label
# M3: online
var table = null             # OnlineTable (null on apps without it)
var my_player := 0           # 1 = host
var online_kind := "ffa"     # ffa (a crew each) / team (friends together vs the computer)
var waiting := false         # a guest before the host's match arrives
var live_t := 0.0
var live_last := ""
var live_in := []            # the driver's held controls this frame (rope / wings / walking)
var walk_dir := 0
var res_evs := []            # the turn's resolution events, sent with the driver's turn end
var away_t := 0.0            # how long the person on the move has been gone (the host takes over at 6 s)
var watch_in := []           # a watcher: the driver's controls from the last "live"

func _ready() -> void:
	Orientation.lock_landscape()
	preload("res://scripts/games/death/death_i18n.gd").install(self)
	engine = DeathEngine.new()
	ai = DeathAI.new()
	_load_prefs()
	progress = Campaign.load_progress()
	_music("calm")   # menus: slow (gothic when the library has it); battles switch to lively
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("death", Campaign.PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	_new_match_quiet()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

# -- building ---------------------------------------------------------------
func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	clip_contents = true
	sky = DeathSky.new()
	sky.z_index = -10            # under the world's ground (-2) and skeletons (-1)
	add_child(sky)
	view = DeathView.new()
	add_child(view)
	touch = Control.new()
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(_on_touch)
	add_child(touch)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	_build_hud()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/death/death_help.gd"))
	if ResourceLoader.exists(ONLINE_TABLE_PATH):
		table = load(ONLINE_TABLE_PATH).new("death", "DEATH", _online_state)
		table.started.connect(_on_table_started)
		table.remote_move.connect(_on_remote_move)
		table.remote_state.connect(_on_remote_state)
		table.remote_event.connect(_on_remote_event)
		table.status_changed.connect(_refresh_hud)
	home = HomeKit.new({
		# Carousel standard since 2026-12-14 (death_carousel.gd): the owner's picture, menu on its left half.
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words, only RESUME keeps a shape
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"help": preload("res://scripts/games/death/death_help.gd"),
		"info": info,
		"play_look": "coffin", "play_color": Color("a8683c"),  # STANDARDS §9.8a
		"accent": HomeKit.MAGENTA,
		"subtitle": "Skeleton crews. Destructible graveyards. Mind the wind.",
		# "logo": _draw_home_logo,  (off: the carousel Landing shows the owner's picture, title painted in)
		"modes": [
			{"text": "💀 Campaign", "row": "Campaign", "key": "campaign", "action": _start_campaign},
			{"text": "🤖 Easy", "row": "vs Computer", "key": "cpu1", "action": _start_cpu.bind(1)},
			{"text": "🤖 Normal", "row": "vs Computer", "key": "cpu2", "action": _start_cpu.bind(2)},
			{"text": "🤖 Hard", "row": "vs Computer", "key": "cpu3", "action": _start_cpu.bind(3)},
			{"text": "👥 2 Players", "sub": "One phone, take turns", "key": "2p", "action": _start_local, "multi": true},
			{"text": "🎲 Quick Easy", "key": "quick0", "action": _start_quick.bind(0)},
			{"text": "🎲 Quick Normal", "key": "quick1", "action": _start_quick.bind(1)},
			{"text": "🎲 Quick Hard", "key": "quick2", "action": _start_quick.bind(2)},
			{"text": "🎲 Quick Insane", "key": "quick3", "action": _start_quick.bind(3)},
			{"text": "🛠 Custom", "key": "custom", "action": _start_custom},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"campaign": _campaign_info,         # the CAMPAIGN screen (death_carousel.gd) reads progress here ...
		"pick_mission": _pick_mission,      # ... and picks a mission before starting mode "campaign"
		"campaign_new": _campaign_new,      # the CAMPAIGN pop-up's NEW (owner 2026-12-15)
		"map_choice": _map_choice,          # the MAP slide (flagship pass): -1 = any map, else MAPS index
		"pick_map": _pick_map,              # (its card index: 0 = any map)
		"online_ok": table != null,         # the BATTLE screen's ONLINE door (M3)
		"online_host": _host_online,        # ("ffa" / "team")
		"online_join": _join_online,
		"board": "Wins",
		"extra": _add_setup,
		# "options": _add_options,  (owner 2026-12-15: match settings are not Options; they live in CREATE GAME)
		"options_controls": _add_controls_options,  # Dec-2026 audit (STANDARDS §19a): only the on-screen buttons' opacity
		"custom_get": _custom_get,         # CREATE GAME reads and changes the crews and rules here
		"custom_set": _custom_set,
		"restart": _restart,
		"helps": [{"text": "❤ Patch up", "how": "Your skeleton on the move gets +30 health (vs Computer only).", "action": _help_patch}],
	})
	add_child(home)
	if table:
		add_child(table)
		# the kit only knows two-player lobbies: this one hides / shows Home itself (as Poker's tables)
		table.lobby.cancelled.connect(_on_lobby_cancelled)
		table.lobby.visibility_changed.connect(_on_lobby_shown)
		table.z_index = 12
	# the world's name tags and effects draw at z 5 (death_view.gd "front"): the HUD and every menu sit above
	hud.z_index = 8
	home.z_index = 10
	if info:
		add_child(info)
	resized.connect(_layout)
	_layout()

## PLAY's sub line while a battle is saved.
func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d is Dictionary and str(d.get("mode", "")) == "quick":
		return tr("Quick game · %s") % tr(Quick.LEVELS[clampi(int(d.get("level", 1)), 0, 3)])
	if d is Dictionary and str(d.get("mode", "")) == "custom":
		return tr("Custom game")
	if d is Dictionary and str(d.get("mode", "cpu")) == "local":
		return tr("2 Players")
	if d is Dictionary and str(d.get("mode", "cpu")) == "campaign":
		return _mission_line(int(d.get("mission", 0)))
	var lv := int(d.get("level", 2)) if d is Dictionary else 2
	return tr("vs Computer · %s") % tr(LEVELS[clampi(lv, 1, 3)])

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	HomeKit.glow_text(c, Vector2(s.x / 2.0, s.y * 0.42), "💀", int(s.y * 0.5), HomeKit.MAGENTA)
	HomeKit.glow_text(c, Vector2(s.x / 2.0, s.y * 0.88), "DEATH", int(s.y * 0.2), HomeKit.MAGENTA)

func _btn(text: String, size_: Vector2, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size_
	b.size = size_
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	parent.add_child(b)
	return b

func _hold(b: Button, key: String) -> void:
	b.button_down.connect(_on_hold.bind(key, true))
	b.button_up.connect(_on_hold.bind(key, false))

func _on_hold(key: String, down: bool) -> void:
	held[key] = down
	if key == "fire":
		if down:
			_fire_down()
		else:
			_fire_up()

func _build_hud() -> void:
	var pause := _btn("⏸", Vector2(64, 56), hud)
	pause.pressed.connect(_on_pause)
	pause.name = "Pause"
	btn_emote = _btn("💬", Vector2(64, 56), hud)   # M4: online only
	btn_emote.pressed.connect(_toggle_emotes)
	btn_emote.visible = false
	emote_row = HBoxContainer.new()
	emote_row.add_theme_constant_override("separation", 8)
	emote_row.visible = false
	hud.add_child(emote_row)
	for k in EMOTES:
		var eb := _btn(tr(EMOTES[k]), Vector2(0, 56), emote_row)
		eb.add_theme_font_size_override("font_size", 22)
		eb.pressed.connect(_send_emote.bind(k))
	lbl_timer = _label(34, hud)
	lbl_team = _label(20, hud)
	lbl_goal = _label(17, hud)
	lbl_goal.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	lbl_wind = _label(16, hud)
	lbl_wind.text = tr("Wind")
	wind_bar = Control.new()
	wind_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wind_bar.draw.connect(_draw_wind)
	hud.add_child(wind_bar)
	bars = Control.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.draw.connect(_draw_bars)
	hud.add_child(bars)
	btn_weapon = _btn("", Vector2(230, 56), hud)
	btn_weapon.add_theme_font_size_override("font_size", 20)
	btn_weapon.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn_weapon.pressed.connect(_toggle_tray)
	_icon_in(btn_weapon, "")
	btn_tilt = _btn("⟳", Vector2(96, 56), hud)
	btn_tilt.add_theme_font_size_override("font_size", 20)
	btn_tilt.pressed.connect(_on_tilt)
	btn_fuse = _btn("", Vector2(96, 56), hud)
	btn_fuse.add_theme_font_size_override("font_size", 20)
	btn_fuse.pressed.connect(_cycle_fuse)
	var left := _btn("◀", Vector2(96, 96), hud)
	left.name = "Left"
	_hold(left, "left")
	var right := _btn("▶", Vector2(96, 96), hud)
	right.name = "Right"
	_hold(right, "right")
	var jump := _btn("⤴", Vector2(84, 84), hud)
	jump.name = "Jump"
	jump.pressed.connect(_on_jump)
	var up := _btn("▲", Vector2(84, 72), hud)
	up.name = "Up"
	_hold(up, "up")
	var down := _btn("▼", Vector2(84, 72), hud)
	down.name = "Down"
	_hold(down, "down")
	var fire := _btn("🔥", Vector2(120, 120), hud)
	fire.name = "Fire"
	fire.add_theme_font_size_override("font_size", 44)
	_hold(fire, "fire")
	controls = [left, right, jump, up, down, fire, btn_weapon, btn_fuse, btn_tilt]
	banner = _label(34, hud)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_constant_override("outline_size", 10)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lbl_cpu = _label(22, hud)
	lbl_cpu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_cpu.text = tr("The computer is thinking…")
	power_slider = VSlider.new()
	power_slider.min_value = 0.05
	power_slider.max_value = 1.0
	power_slider.step = 0.01
	power_slider.value = pc_power
	power_slider.focus_mode = Control.FOCUS_NONE
	power_slider.size = Vector2(44, 230)
	power_slider.value_changed.connect(func(v: float) -> void: pc_power = v)
	hud.add_child(power_slider)
	lbl_mode = _label(18, hud)
	lbl_mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_hint = _label(20, hud)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# weapon tray: every weapon and tool, 4 x 4, uses left on each
	tray = PanelContainer.new()
	tray.visible = false
	hud.add_child(tray)
	var tb := GridContainer.new()
	tb.columns = 4
	tb.add_theme_constant_override("h_separation", 8)
	tb.add_theme_constant_override("v_separation", 8)
	tray.add_child(tb)
	for w in DeathEngine.WEAPON_ORDER:
		var b := Button.new()
		b.custom_minimum_size = Vector2(196, 64)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_constant_override("h_separation", 0)
		b.pressed.connect(_pick_weapon.bind(w))
		_icon_in(b, w)
		tb.add_child(b)
		tray_buttons[w] = b
	# match over
	over_panel = PanelContainer.new()
	over_panel.visible = false
	hud.add_child(over_panel)
	var ob := VBoxContainer.new()
	ob.add_theme_constant_override("separation", 14)
	over_panel.add_child(ob)
	lbl_over = Label.new()
	lbl_over.add_theme_font_size_override("font_size", 36)
	lbl_over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ob.add_child(lbl_over)
	stars_ctl = Control.new()
	stars_ctl.custom_minimum_size = Vector2(0, 64)
	stars_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars_ctl.draw.connect(_draw_stars)
	ob.add_child(stars_ctl)
	btn_next = Button.new()
	btn_next.text = tr("▶ Next mission")
	btn_next.custom_minimum_size = Vector2(320, 70)
	btn_next.add_theme_color_override("font_color", Color(0.6, 1, 0.6))
	btn_next.pressed.connect(_next_mission)
	ob.add_child(btn_next)
	var again := Button.new()
	again.text = tr("▶ Play again")
	again.custom_minimum_size = Vector2(320, 70)
	again.add_theme_color_override("font_color", Color(0.6, 1, 0.6))
	again.pressed.connect(_restart)
	ob.add_child(again)
	btn_again = again
	var hb := Button.new()
	hb.text = tr("🏠 Home")
	hb.custom_minimum_size = Vector2(320, 64)
	hb.pressed.connect(_go_home)
	ob.add_child(hb)
	# campaign: the mission's opening words (what's new), tap to fight. Owner 2026-12-16: no box (mission 2's
	# ran off the bottom of the screen): black words straight over the map on a soft white fog.
	intro_card = Control.new()
	intro_card.name = "Intro"
	intro_card.visible = false
	intro_card.mouse_filter = Control.MOUSE_FILTER_STOP
	intro_card.gui_input.connect(_on_intro_input)
	hud.add_child(intro_card)
	intro_fog = TextureRect.new()
	intro_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_fog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	intro_fog.stretch_mode = TextureRect.STRETCH_SCALE
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 256
	gt.height = 256
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
	gr.colors = PackedColorArray([Color(0.93, 0.93, 0.9, 0.9), Color(0.93, 0.93, 0.9, 0.82),
			Color(0.9, 0.9, 0.88, 0.4), Color(0.9, 0.9, 0.88, 0.0)])
	gt.gradient = gr
	intro_fog.texture = gt
	intro_card.add_child(intro_fog)
	intro_box = VBoxContainer.new()
	intro_box.add_theme_constant_override("separation", 8)
	intro_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_card.add_child(intro_box)
	_apply_opacity()   # (Dec-2026 audit: the remembered button opacity)

## A weapon icon drawn at the left of a button (w "" = the current weapon).

func _icon_in(b: Button, w: String) -> void:
	var ic := Control.new()
	ic.name = "Icon"
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_meta("w", w)
	ic.draw.connect(_draw_icon.bind(ic))
	b.add_child(ic)
	ic.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	ic.offset_left = 6
	ic.offset_right = 54

## Shrinks a button's font until its text fits `room` px (keeps it clear of the icon).
func _fit_text(b: Button, max_fs: int, room: float) -> void:
	var f: Font = b.get_theme_font("font")
	var fs := max_fs
	while fs > 12 and f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)

func _draw_icon(ic: Control) -> void:
	var w := str(ic.get_meta("w", ""))
	if w == "":
		w = engine.weapon if engine != null else "launcher"
	Icons.draw(ic, w, ic.size / 2.0, minf(ic.size.x, ic.size.y) * 0.36)

func _label(fs: int, parent: Control) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _safe() -> Rect2:
	var r := Rect2(Vector2.ZERO, size)
	var ws := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.x > 0 and ws.size.x > 0 and not OS.has_feature("pc"):
		var k := size.x / float(win.x)
		r = Rect2(Vector2(ws.position) * k, Vector2(ws.size) * k)
	return r.grow_individual(-12, -10, -12, -10)

func _layout() -> void:
	if hud == null:
		return
	var s := _safe()
	sky.size = size
	var p: Control = hud.get_node("Pause")
	p.position = s.position
	lbl_timer.position = s.position + Vector2(76, -4)
	lbl_team.position = s.position + Vector2(140, 12)
	lbl_goal.position = s.position + Vector2(140, 40)
	wind_bar.position = Vector2(size.x / 2.0 - 110, s.position.y + 4)
	wind_bar.size = Vector2(220, 26)
	lbl_wind.position = Vector2(size.x / 2.0 - 20, s.position.y + 30)
	bars.size = Vector2(200, 72)
	bars.position = Vector2(s.end.x - 200, s.position.y)
	btn_emote.position = Vector2(s.end.x - 64, s.position.y + 84)
	emote_row.reset_size()
	emote_row.position = Vector2(btn_emote.position.x - 8 - emote_row.size.x, btn_emote.position.y)
	btn_weapon.position = Vector2(s.end.x - 200 - 330 - 12, s.position.y)
	btn_fuse.position = Vector2(s.end.x - 200 - 96 - 4, s.position.y)
	btn_tilt.position = btn_fuse.position
	btn_weapon.position.x = btn_fuse.position.x - 236
	# 2026-12-31: on a 16:9 screen the weapon button hid half the wind gauge
	wind_bar.position.x = maxf(s.position.x + 262, minf(wind_bar.position.x, btn_weapon.position.x - 12 - wind_bar.size.x))
	lbl_wind.position.x = wind_bar.position.x + wind_bar.size.x / 2.0 - 20
	var b := s.end
	hud.get_node("Left").position = Vector2(s.position.x, b.y - 96)
	hud.get_node("Right").position = Vector2(s.position.x + 108, b.y - 96)
	hud.get_node("Jump").position = Vector2(s.position.x + 54, b.y - 96 - 96)
	hud.get_node("Fire").position = Vector2(b.x - 120, b.y - 120)
	power_slider.position = Vector2(b.x - 52, b.y - 120 - 12 - 230)
	lbl_mode.size = Vector2(520, 26)
	lbl_mode.position = Vector2(b.x - 120 - 96 - 12 - 520, b.y - 30)
	hud.get_node("Up").position = Vector2(b.x - 120 - 96, b.y - 160)
	hud.get_node("Down").position = Vector2(b.x - 120 - 96, b.y - 80)
	banner.position = Vector2(0, size.y * 0.2)
	banner.size = Vector2(size.x, 50)
	lbl_cpu.position = Vector2(0, s.end.y - 50)
	lbl_cpu.size = Vector2(size.x, 40)
	lbl_hint.position = Vector2(0, s.position.y + 64)
	lbl_hint.size = Vector2(size.x, 30)
	# the grid: 4 x 4 under the top bar, shrunk to fit a short screen (text size 1.4)
	var room := Vector2(s.size.x - 24.0, s.end.y - (s.position.y + 64) - 8.0)
	var cell := Vector2(clampf((room.x - 3 * 8.0 - 16.0) / 4.0, 120.0, 196.0), clampf((room.y - 3 * 8.0 - 16.0) / 4.0, 48.0, 64.0))
	for w in tray_buttons:
		(tray_buttons[w] as Button).custom_minimum_size = cell
	tray.reset_size()
	tray.position = Vector2(size.x / 2.0 - (cell.x * 4.0 + 24.0 + 16.0) / 2.0, s.position.y + 64)
	over_panel.custom_minimum_size = Vector2(380, 0)
	over_panel.reset_size()
	over_panel.position = (size - over_panel.size) / 2.0
	_layout_intro(s)
	zoom = clampf(size.y / 640.0, 0.55, 2.2) if zoom == 1.0 else zoom

# -- setup + starting ---------------------------------------------------------
func _add_setup(box: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var l := Label.new()
	l.text = tr("Skeletons per crew")
	row.add_child(l)
	for n in CREW_SIZES:
		var b := Button.new()
		b.text = str(n)
		b.toggle_mode = true
		b.button_pressed = n == crew
		b.custom_minimum_size = Vector2(64, 56)
		b.pressed.connect(_set_crew.bind(n, row))
		row.add_child(b)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	box.add_child(row2)
	var l2 := Label.new()
	l2.text = tr("Map")
	row2.add_child(l2)
	var names := [tr("Random")]
	for m in DeathEngine.MAPS:
		names.append(tr(m["name"]))
	for k in names.size():
		var b2 := Button.new()
		b2.text = names[k]
		b2.toggle_mode = true
		b2.button_pressed = (k - 1) == map_choice
		b2.custom_minimum_size = Vector2(0, 56)
		b2.pressed.connect(_set_map.bind(k - 1, row2))
		row2.add_child(b2)

## ⚙ Options (carousel): the same two choices as _add_setup, as big buttons (48 dp tap targets).
func _add_options(body: Control) -> void:
	# the map row moved to the MAP slide (flagship pass 2026-12-15: a BATTLE door opens it; one decision a slide):
	# [tr("Map"), ["Random", <map names>], map_choice + 1, _pick_map],
	var rows := [[tr("Skeletons per crew"), CREW_SIZES.map(func(n): return str(n)), CREW_SIZES.find(crew), _pick_crew],
			[tr("Turn time"), TURN_TIMES.map(func(n): return tr("%d s") % n), TURN_TIMES.find(turn_secs), _pick_turn],
			[tr("Crates"), [tr("On"), tr("Off")], 0 if crates_pref else 1, _pick_crates]]
	for r in rows:
		var l := Label.new()
		l.text = r[0]
		l.add_theme_font_size_override("font_size", 28)
		body.add_child(l)
		var row: Container
		if r[1].size() > 4:   # the map list (7 since M2): rows of 4
			var g := GridContainer.new()
			g.columns = 4
			g.add_theme_constant_override("h_separation", 12)
			g.add_theme_constant_override("v_separation", 12)
			row = g
		else:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			row = hb
		body.add_child(row)
		var group := ButtonGroup.new()
		for i in r[1].size():
			var b := Button.new()
			b.text = r[1][i]
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = i == r[2]
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(110, 100)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 28)
			b.pressed.connect(r[3].bind(i))
			row.add_child(b)

func _pick_crew(i: int) -> void:
	crew = CREW_SIZES[i]
	_save_prefs()

func _map_choice() -> int:
	return map_choice

func _pick_map(i: int) -> void:
	map_choice = i - 1
	_save_prefs()

func _pick_turn(i: int) -> void:
	turn_secs = TURN_TIMES[i]
	_save_prefs()

func _pick_crates(i: int) -> void:
	crates_pref = i == 0
	_save_prefs()

func _set_crew(n: int, row: HBoxContainer) -> void:
	crew = n
	for c in row.get_children():
		if c is Button:
			c.button_pressed = c.text == str(n)
	_save_prefs()

func _set_map(k: int, row: HBoxContainer) -> void:
	map_choice = k
	var i := -1
	for c in row.get_children():
		if c is Button:
			c.button_pressed = i == k
			i += 1
	_save_prefs()

func _load_prefs() -> void:
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		quick_level = clampi(int(d.get("quick", 1)), 0, 3)
		ctl_opacity = clampi(int(d.get("ctl_opacity", 100)), 0, 100)
		var rd = d.get("rules", {})
		if rd is Dictionary:
			for k in RULE_CHOICES:
				if rd.has(k):
					var v = rd[k]
					if typeof(v) == TYPE_FLOAT:
						v = int(v)   # JSON numbers come back as floats
					if v in RULE_CHOICES[k]:
						rules[k] = v
		var cs = d.get("custom", null)
		if cs is Array and cs.size() >= 2:
			var ok := []
			for c in cs.slice(0, CUSTOM_MAX):
				if c is Dictionary:
					var w := str(c.get("who", "cpu2"))
					ok.append({"who": w if w in ["human", "cpu1", "cpu2", "cpu3"] else "cpu2", "team": clampi(int(c.get("team", 0)), 0, 3),
								"size": clampi(int(c.get("size", 3)), 1, 4)})
			if ok.size() >= 2:
				custom = ok
		crew = clampi(int(d.get("crew", 3)), 2, 4)
		map_choice = clampi(int(d.get("map", -1)), -1, DeathEngine.MAPS.size() - 1)
		turn_secs = int(d.get("turn", 45)) if TURN_TIMES.has(int(d.get("turn", 45))) else 45
		crates_pref = bool(d.get("crates", true))

## ⚙ Options (Dec-2026 audit, STANDARDS §19a): DEATH's own on-screen buttons are not the shared Pad, so they get the
## Pad's opacity slider here: 0-100 % in steps of 5, live. Faded buttons still work; ⏸ never goes below 40 %.
func _add_controls_options(body: VBoxContainer) -> void:
	body.add_child(home.opt_slider(tr("Opacity (0 = invisible, still works)"), ctl_opacity / 100.0, 0.0, 1.0, 0.05, _on_opacity))

func _on_opacity(v: float) -> void:
	ctl_opacity = roundi(v * 100.0)
	_apply_opacity()
	_save_prefs()   # (a tap on the bar changes it without a drag: save every step, the file is tiny)

func _apply_opacity() -> void:
	if hud == null:
		return
	var a := ctl_opacity / 100.0
	for n in CTL_NODES:
		var c: Control = hud.get_node_or_null(n)
		if c:
			c.modulate.a = a
	for c in [btn_weapon, btn_tilt, btn_fuse, btn_emote, power_slider]:
		if c:
			c.modulate.a = a
	var p: Control = hud.get_node_or_null("Pause")
	if p:
		p.modulate.a = maxf(a, 0.4)

func _save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, {"crew": crew, "map": map_choice, "turn": turn_secs, "crates": crates_pref,
			"quick": quick_level, "custom": custom, "rules": rules, "ctl_opacity": ctl_opacity})

## M4: the match options every battle takes from ⚙ Options (a mission adds its own on top).
func _match_opts(more: Dictionary = {}) -> Dictionary:
	var o := {"turn_time": float(turn_secs), "crates": crates_pref}
	o.merge(more, true)
	return o

## The scene starts a match under the Landing so the world isn't empty.
func _new_match_quiet() -> void:
	_start_match("cpu", 2, false)

func _start_cpu(level: int) -> void:
	_start_match("cpu", level, true)

func _start_local() -> void:
	_start_match("local", 0, true)

func _restart() -> void:
	if mode == "online":
		if table and table.is_host():
			_new_online_match()
		return
	if mode == "campaign":
		_start_mission(mission)
	elif mode == "quick":
		_play_quick(quick if not quick.is_empty() else Quick.make(quick_level, _rng(), DeathEngine.MAPS.size(), _team_names()))
	elif mode == "custom":
		_start_custom()
	else:
		_start_match(mode, cpu_level, true)

# -- quick games + CREATE GAME (owner 2026-12-15) ------------------------------------
func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r

func _team_names() -> Array:
	return DeathEngine.TEAM_NAMES.map(func(n): return tr(n))

## For the screen pictures (tools/box_steps.json).
func review_win() -> void:
	mission = 0
	home.play_now(_start_campaign)
	_on_over.call_deferred(0)

func review_lose() -> void:
	home.play_now(_start_campaign)
	_on_over.call_deferred(1)

func _start_quick(level: int) -> void:
	quick_level = clampi(level, 0, 3)
	_save_prefs()
	_play_quick(Quick.make(quick_level, _rng(), DeathEngine.MAPS.size(), _team_names()))

func _play_quick(q: Dictionary) -> void:
	quick = q
	mode = "quick"
	mission = -1
	cpu_level = int(q.get("level", 1))
	engine.new_match(int(q["map"]), q["teams"], int(q["crew"]), -1, 99, _match_opts(q["opts"]).merged({"turn_time": 45.0, "crates": true}, true))
	_match_ready(true)
	var parts: Array = Quick.line_parts(q)
	var line := tr(parts[0]) + " " + (tr(parts[1]) % int(parts[2]) if "%d" in str(parts[1]) else tr(parts[1]))
	if str(parts[3]) != "":
		line += " · " + tr(parts[3])
	banner.text = tr(Quick.LEVELS[quick_level]).to_upper() + "  ·  " + line
	banner.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	banner_t = 3.5

func _custom_get() -> Dictionary:
	var d := {"crews": custom, "map": map_choice, "turn": turn_secs, "crates": crates_pref, "max": CUSTOM_MAX}
	d.merge(rules)
	return d

## CREATE GAME changes one thing: k = "crews" (the whole list), "turn", "crates" or "map".
func _custom_set(k: String, v) -> void:
	match k:
		"crews":
			custom = v
		"turn":
			turn_secs = int(v) if TURN_TIMES.has(int(v)) else 45
		"crates":
			crates_pref = bool(v)
		"map":
			map_choice = clampi(int(v), -1, DeathEngine.MAPS.size() - 1)
		_:
			if RULE_CHOICES.has(k) and v in RULE_CHOICES[k]:
				rules[k] = v
	_save_prefs()

## The engine options and the weapons' unlock level a CREATE GAME match plays with (here and online).
func _custom_opts() -> Dictionary:
	return _match_opts({"wind": int(rules["wind"]), "relics": bool(rules["relics"]), "ammo": int(rules["ammo"]),
			"sudden": int(rules["sea"]) if int(rules["sea"]) > 0 else 9999,
			"sky": "" if str(rules["sky"]) == "random" else str(rules["sky"]), "fog": int(rules["fog"])})

func _custom_unlock() -> int:
	return 1 if str(rules["weapons"]) == "basic" else 99   # basic: launcher, grenade, rifle, keg, hook, shove

## The engine's team list for CREATE GAME: people on this phone play their crews in turn. The first
## person's team becomes side 0 (the game reads a side-0 win as yours).
func _custom_cfg() -> Array:
	var cfg := []
	var humans := 0
	for c in custom:
		if str(c.get("who", "")) == "human":
			humans += 1
	custom_humans = humans
	var first := -1
	var pn := 0
	for i in custom.size():
		var c: Dictionary = custom[i]
		var who := str(c.get("who", "cpu2"))
		var nm := ""
		var cpu := 0
		var team := clampi(int(c.get("team", i)), 0, 3)
		if who == "human":
			pn += 1
			nm = tr("Bone Brigade") if humans == 1 else tr("Player %d") % pn
			if first < 0:
				first = team
		else:
			cpu = clampi(int(who.substr(3)), 1, 3)
			nm = tr(DeathEngine.TEAM_NAMES[(i + 1) % DeathEngine.TEAM_NAMES.size()])
		cfg.append({"name": nm, "cpu": cpu, "side": team, "color": i % 9, "crew": clampi(int(c.get("size", 3)), 1, 4),
				"hp": int(rules["hp"])})
	if first > 0:   # swap the first person's team with team A
		for c in cfg:
			c["side"] = 0 if c["side"] == first else (first if c["side"] == 0 else c["side"])
	return cfg

func _start_custom() -> void:
	mode = "custom"
	mission = -1
	cpu_level = 2
	var cfg := _custom_cfg()
	var sides := {}
	for c in cfg:
		sides[c["side"]] = true
	if sides.size() < 2:   # everyone on one team: the last crew goes to its own
		cfg[-1]["side"] = (int(cfg[0]["side"]) + 1) % 4
	var mi := map_choice if map_choice >= 0 else randi() % DeathEngine.MAPS.size()
	engine.new_match(mi, cfg, 3, -1, _custom_unlock(), _custom_opts())
	_match_ready(true)

# -- campaign ---------------------------------------------------------------------
func _campaign_info() -> Dictionary:
	return {"progress": progress, "next": Campaign.next_mission(progress), "cont": Campaign.continue_mission(progress)}

## NEW on the CAMPAIGN pop-up: a fresh run from Mission 1 (stars kept).
func _campaign_new() -> void:
	Campaign.new_run(progress)
	Campaign.save_progress(progress)
	if cloud:
		cloud.saved()
	pending_mission = 0   # the carousel then starts mode "campaign" (the kit hides the Landing)

func _pick_mission(i: int) -> void:
	pending_mission = i

func _start_campaign() -> void:
	var i := pending_mission if pending_mission >= 0 else Campaign.continue_mission(progress)
	pending_mission = -1
	_start_mission(i)

func _next_mission() -> void:
	_start_mission(mini(mission + 1, Campaign.count() - 1))

## The hub demo: missions 1-4 (owner 2026-12-24).
const DEMO_MISSIONS := 4

func _start_mission(i: int) -> void:
	if i >= DEMO_MISSIONS and HomeKit.demo("death"):
		home.demo_home("death")
		return
	var m := Campaign.mission(i)
	mode = "campaign"
	mission = clampi(i, 0, Campaign.count() - 1)
	cpu_level = 2
	engine.new_match(int(m["map"]), Campaign.team_cfg(mission, tr("Bone Brigade"), [tr("Rattlebones"), tr("Crypt Kickers")]),
			int(m["crew"]), int(m["seed"]), int(m["unlock"]), _match_opts(Campaign.opts(mission)))
	_match_ready(true)
	_show_intro()

## "Mission 3 · Lantern Cliffs"
func _mission_line(i: int) -> String:
	return tr("Mission %d · %s") % [i + 1, tr(Campaign.mission(i)["name"])]

func _show_intro() -> void:
	for c in intro_box.get_children():
		c.queue_free()
	var m := Campaign.mission(mission)
	var ink := Color(0.06, 0.05, 0.06)
	var head := _intro_label(tr("MISSION %d") % (mission + 1), 24, Color(0.55, 0.05, 0.08))
	intro_box.add_child(head)
	intro_box.add_child(_intro_label(tr(m["name"]), 48, ink))
	var br := _intro_label(tr(m["brief"]), 24, ink)
	br.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_box.add_child(br)
	var news: Array = m["new"]
	if not news.is_empty():
		intro_box.add_child(_intro_label(tr("NEW"), 22, Color(0.55, 0.05, 0.08)))
		var row := HBoxContainer.new()   # the new weapons side by side (a column of them ran off the screen)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 22)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		intro_box.add_child(row)
		for w in news:
			var it := HBoxContainer.new()
			it.add_theme_constant_override("separation", 6)
			it.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bg := Panel.new()   # the icons are drawn for a dark button: a dark disc behind each
			bg.custom_minimum_size = Vector2(52, 48)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.1, 0.09, 0.11, 0.85)
			sb.set_corner_radius_all(24)
			bg.add_theme_stylebox_override("panel", sb)
			var ic := Control.new()
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.set_meta("w", w)
			ic.draw.connect(_draw_icon.bind(ic))
			bg.add_child(ic)
			ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			it.add_child(bg)
			it.add_child(_intro_label(tr(DeathEngine.WEAPONS[w]["name"]), 24, ink))
			row.add_child(it)
	var go := _intro_label(tr("▶ Fight!"), 32, Color(0.05, 0.35, 0.1))
	intro_box.add_child(go)
	intro_box.add_child(_intro_label(tr("Tap to start"), 18, Color(0.25, 0.24, 0.25)))
	intro_card.visible = true
	tray.visible = false
	call_deferred("_layout")

func _intro_label(t: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.95, 0.95, 0.92, 0.7))
	l.add_theme_constant_override("outline_size", 6)
	return l

## The opening words in the middle of the safe area, the fog a little larger behind them; on a short screen
## (text size 1.4) the words shrink until they fit.
func _layout_intro(s: Rect2) -> void:
	intro_card.position = Vector2.ZERO
	intro_card.size = size
	if not intro_card.visible:
		return
	var w := minf(820.0, s.size.x - 48.0)
	intro_box.scale = Vector2.ONE
	intro_box.custom_minimum_size = Vector2(w, 0)
	intro_box.size = Vector2(w, 0)
	intro_box.reset_size()
	var h := intro_box.get_combined_minimum_size().y
	var room := s.size.y - 24.0
	var k := minf(1.0, room / maxf(h, 1.0))
	intro_box.scale = Vector2(k, k)
	var vis := Vector2(w, h) * k
	intro_box.position = s.position + (s.size - vis) / 2.0
	var fog := Vector2(vis.x * 1.45 + 120.0, vis.y * 1.5 + 120.0)
	intro_fog.size = fog
	intro_fog.position = intro_box.position + vis / 2.0 - fog / 2.0

func _on_intro_input(ev: InputEvent) -> void:
	# single taps: MouseButton only (phones send ScreenTouch + an emulated mouse click)
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_close_intro()

func _close_intro() -> void:
	intro_card.visible = false

## Three stars, the earned ones gold (drawn: no star glyphs needed in the font).
func _draw_stars() -> void:
	var c := stars_ctl.size / 2.0
	for i in 3:
		var p := c + Vector2((i - 1) * 70.0, 0.0)
		var pts := PackedVector2Array()
		for k in 10:
			var r := 28.0 if k % 2 == 0 else 12.0
			pts.append(p + Vector2.from_angle(-PI / 2.0 + k * PI / 5.0) * r)
		var col := Color(1.0, 0.8, 0.25) if i < stars_won else Color(0.3, 0.3, 0.36)
		stars_ctl.draw_colored_polygon(pts, col)

## CloudSave: progress = the stars earned in all.
func _progress_score(d: Dictionary) -> int:
	var n := 0
	var st = d.get("stars", {})
	if st is Dictionary:
		for k in st:
			n += int(st[k])
	return n

func _on_cloud_progress() -> void:
	progress = Campaign.load_progress()

func _start_match(m: String, level: int, real: bool) -> void:
	mode = m
	cpu_level = level
	mission = -1
	var mi := map_choice if map_choice >= 0 else randi() % DeathEngine.MAPS.size()
	var cfg := [{"name": tr("Bone Brigade"), "cpu": 0, "side": 0, "color": 0},
			{"name": tr("Grave Diggers") if m == "local" else tr("Rattlebones"), "cpu": level if m == "cpu" else 0, "side": 1, "color": 1}]
	if not real:
		cfg[0]["cpu"] = 2
		cfg[1]["cpu"] = 2
	engine.new_match(mi, cfg, crew, -1, 99, _match_opts())
	_match_ready(real)

## After a new match is set up: the view, the HUD and the save.
func _match_ready(real: bool) -> void:
	if view.engine == null:
		view.setup(engine, get_theme_default_font())
	else:
		view.rebuild()
	started = real
	if real:
		_music("lively")
	result_done = false
	fast = false
	over_panel.visible = false
	intro_card.visible = false
	stars_won = -1
	stars_ctl.visible = false
	btn_next.visible = false
	btn_again.text = tr("▶ Play again")
	btn_again.visible = true
	_one_lead()
	tray.visible = false
	charging = false
	cpu_state = ""
	manual_t = 0.0
	if engine.active >= 0:
		focus = engine.unit()["pos"]
	if real:
		if mode != "online":
			SaveUtil.delete(SAVE_PATH)
		snapshot = engine.to_dict()
	_refresh_hud()

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d is Dictionary and str(d.get("mode", "")) == "campaign" and int(d.get("mission", 0)) >= DEMO_MISSIONS and HomeKit.demo("death"):
		home.show_home()
		home.open_full("death", home._demo_opened)
		return
	if not (d is Dictionary) or not engine.from_dict(d.get("engine", {})):
		_start_cpu(2)
		return
	mode = d.get("mode", "cpu")
	cpu_level = int(d.get("level", 2))
	mission = int(d.get("mission", -1))
	if mode == "campaign" and mission < 0:
		mode = "cpu"
	custom_humans = int(d.get("humans", 1))
	if mode == "quick":
		quick_level = cpu_level
		quick = {}   # Restart after a resume makes a new line-up of the same difficulty

	crew = int(d.get("crew", crew))
	view.rebuild()
	started = true
	result_done = false
	fast = false
	over_panel.visible = false
	cpu_state = ""
	snapshot = d["engine"]
	focus = engine.unit()["pos"] if engine.active >= 0 else focus
	_refresh_hud()

func _save_game() -> void:
	if not started or result_done or snapshot.is_empty() or mode == "online":
		return
	SaveUtil.write(SAVE_PATH, {"engine": snapshot, "mode": mode, "level": cpu_level, "crew": crew, "mission": mission,
			"humans": custom_humans})

func _on_pause() -> void:
	held.clear()
	charging = false
	home.pause()

func _go_home() -> void:
	if mode != "online":
		SaveUtil.delete(SAVE_PATH)
	started = false
	get_tree().reload_current_scene()

# -- helps ----------------------------------------------------------------------
func _help_patch() -> bool:
	if mode in ["local", "online"] or not engine.can_act() or engine.is_cpu_turn():
		return false
	var u: Dictionary = engine.unit()
	u["hp"] = mini(u["hp"] + 30, 130)
	view.fx.append({"k": "num", "pos": engine.centre(u) + Vector2(0, -30), "vel": Vector2(0, -40), "t": 0.0,
			"life": 1.6, "text": "+30", "col": Color(0.5, 1.0, 0.5)})
	return true

# -- per frame -------------------------------------------------------------------
func _process(dt: float) -> void:
	if engine.teams.is_empty():
		return
	if intro_card.visible:   # the mission card waits for ▶ Fight!
		view.tick(dt)
		_camera(dt)
		return
	if waiting:   # a guest before the host's match arrives: the world idles under the banner
		view.tick(dt)
		_camera(dt)
		_refresh_hud()
		return
	var online := _online()
	var driving := _driving(dt)
	engine.hold = online and not driving
	walk_dir = 0
	_player_input(dt)
	_cpu_turn(dt)
	if online and not driving:
		_watch_input(dt)
	live_in = [engine.rope_swing, engine.rope_climb, engine.fly_x, 1 if engine.fly_up else 0, walk_dir]
	var before: String = engine.phase
	var evs: Array = engine.step(dt)
	view.on_events(evs)
	for ev in evs:
		_on_event(ev)
	if online and driving:
		_drive_net(dt, before, evs)
	# 2026-12-15: every person's crew is down but the battle goes on (your ally, rival computer crews):
	# it plays at 3x so nobody sits through the computers' turns (not online: the others watch live)
	if not online and started and engine.phase != "over" and not _humans_alive():
		if not fast:
			fast = true
			banner.text = tr("Your crew is down. The battle plays on fast.")
			banner.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
			banner_t = 2.6
		for k in 2:
			_cpu_turn(dt)
			var more: Array = engine.step(dt)
			view.on_events(more)
			for ev in more:
				_on_event(ev)
			view.tick(dt)
	view.power = power if charging else -1.0
	view.show_aim = not engine.is_cpu_turn() or cpu_state in ["aim", "charge"]
	view.tick(dt)
	_camera(dt)
	emote_t = maxf(0.0, emote_t - dt)
	if banner_t > 0.0:
		banner_t -= dt
		banner.modulate.a = clampf(banner_t / 0.4, 0.0, 1.0)
	_refresh_hud()

func _on_event(ev: Dictionary) -> void:
	match ev["t"]:
		"turn":
			if started:
				snapshot = engine.to_dict()
			var u: Dictionary = engine.unit()
			if not u.is_empty() and banner_t < 1.0:
				var t: Dictionary = engine.teams[u["team"]]
				banner.text = "%s — %s" % [t["name"], tr(u["name"])]
				banner.add_theme_color_override("font_color", view.team_color(u["team"]).lightened(0.25))
				banner_t = 1.6
			manual_t = 0.0
			cpu_state = ""
			charging = false
			tray.visible = false
			if started:
				_sound("begin" if engine.turn_no == 1 else "turn")
		"explode":
			_sound("big_explosion" if ev["r"] > 60.0 else "explosion")
			_buzz(60 if ev["r"] < 60 else 120)
		"splash":
			_sound("splash")
		"bounce":
			_sound("bounce")
		"land":
			if ev["hard"]:
				_sound("land")
		"fire":
			_sound("fire_" + str(ev["w"]))
		"death":
			if started and mode != "local" and engine.teams[engine.units[ev["u"]]["team"]]["side"] != _my_side() and info:
				info.add("Skeletons buried")
		"over":
			_on_over(ev["winner"])
		"refused":
			if started and not engine.is_cpu_turn():
				var why: String = {"ammo": "None left", "target": "Tap a spot first", "spot": "Can't go there",
						"far": "Too far away"}.get(ev["why"], "")
				banner.text = tr(why)
				banner.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
				banner_t = 1.3
				_sound("refused")
		"shot":
			_sound("shot")
		"strike":
			_sound("ravens" if ev["w"] == "ravens" else "tomb_fall")
		"trap_set":
			_sound("trap_set")
		"trap_click":
			_sound("trap_click")
		"dig":
			_sound("dig")
		"hook":
			_sound("hook")
		"release":
			_sound("release")
		"wings":
			if ev["on"]:
				_sound("wings")
		"swap":
			_sound("swap")
		"plank":
			_sound("plank")
		"crate":   # M4
			if started:
				banner.text = tr("A crate is coming down!")
				banner.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
				banner_t = 1.5
		"goal":   # M4 mission goals
			if started:
				banner.text = tr({"vip_lost": "The Bellkeeper has fallen!", "time_up": "Out of turns!",
						"held": "You held on!", "relics_won": "Both skulls are yours!",
						"relics_lost": "They broke a fossil skull first!"}.get(ev["k"], ""))
				banner.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
				banner_t = 2.4
		"crate_land", "crate_break":
			_sound("crate")
		"pickup":
			_sound("pickup")
			_buzz(40)
		"relic":   # a fossil skull broken (owner 2026-12-15)
			_sound("pickup")
			_buzz(60)
			if started and int(ev["team"]) >= 0:
				banner.text = tr("%s broke a fossil skull!") % tr(str(engine.teams[int(ev["team"])]["name"]))
				banner.add_theme_color_override("font_color", Color(0.85, 0.65, 1.0))
				banner_t = 2.0
		"sudden":
			if started:
				banner.text = tr("Sudden death! The sea is rising.")
				banner.add_theme_color_override("font_color", Color(0.5, 0.85, 1.0))
				banner_t = 2.6
				_sound("sudden")

func _on_over(w: int) -> void:
	if result_done:
		return
	result_done = true
	if mode != "online":
		SaveUtil.delete(SAVE_PATH)
	var text := tr("Draw!")
	if w >= 0:
		for t in engine.teams:
			if t["side"] == w:
				text = tr("%s win!") % t["name"]
				break
	lbl_over.text = text
	over_panel.visible = started
	if started and mode == "campaign":
		_campaign_result(w)   # progress is kept even on an app without GameInfo
	if not started or info == null:
		if not started:
			_new_match_quiet_later()
		return
	var hot_seat := mode == "local" or (mode == "custom" and custom_humans != 1)
	_sound("lose" if not hot_seat and w != _my_side() else "win")
	if mode == "online":
		info.result("draw" if w == -1 else ("win" if w == _my_side() else "loss"), true)
		btn_again.visible = table != null and table.is_host()
		if not btn_again.visible:
			lbl_over.text += "\n" + tr("The host can start another battle.")
	elif mode == "campaign":
		info.result("draw" if w == -1 else ("win" if w == 0 else "loss"))
	elif mode == "cpu":
		info.result("draw" if w == -1 else ("win" if w == 0 else "loss"))
		if w == 0:
			info.add("Wins (%s)" % LEVELS[cpu_level])
	elif mode == "quick" or (mode == "custom" and custom_humans == 1):
		info.result("draw" if w == -1 else ("win" if w == 0 else "loss"))
		if w == 0 and mode == "quick":
			info.add("Wins (%s)" % Quick.LEVELS[clampi(quick_level, 0, 3)])
	else:
		info.add("2-player games")

## A mission ends: stars for a win, the next mission opens, the cloud copy follows.
func _campaign_result(w: int) -> void:
	if w != 0:
		lbl_over.text = tr("Mission lost")
		btn_again.text = tr("▶ Try again")
		return
	var m := Campaign.mission(mission)
	var st := Campaign.stars_for(engine.alive_in(0), int(m["crew"]))
	lbl_over.text = tr("Mission won!")
	stars_won = st
	stars_ctl.visible = true
	stars_ctl.queue_redraw()
	var run_before := int(progress.get("run", -1))
	Campaign.advance_run(progress, mission)
	if Campaign.record(progress, mission, st) or int(progress.get("run", -1)) != run_before:
		Campaign.save_progress(progress)
		if cloud:
			cloud.saved()
			cloud.report_completion(Campaign.won(progress), Campaign.count())
	if info:
		info.high("Missions won", Campaign.won(progress))
		info.high("Mission stars", Campaign.total_stars(progress))
		if st == 3:
			info.add("Flawless missions")
	btn_next.visible = mission + 1 < Campaign.count()
	_one_lead()
	call_deferred("_layout")

## One coffin on the result card: Next mission wears it when there is one, Play again is then plain text (§9.8a).
func _one_lead() -> void:
	var plate = btn_again.get_node_or_null("PlayPlate")
	if plate:
		plate.visible = not btn_next.visible

func _new_match_quiet_later() -> void:
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_callback(_new_match_quiet)

## Recorded sounds from the shared library (ids as full literals: hub.py sync
## reads them to put the files in the pack).
func _sound(name_: String) -> void:
	match name_:
		"explosion":
			SoundLib.play(self, "scifi/explosion_crunch")
		"big_explosion":
			SoundLib.play(self, "scifi/low_frequency_explosion")
		"splash":
			SoundLib.play(self, "impact/soft_heavy")
		"fire_launcher":
			# (was scifi/thruster_fire: a 5 s hiss on every shot; owner 2026-12-14 "static/wind sound ... remove that")
			SoundLib.play(self, "sword/swing_katana")
		"fire_grenade", "fire_keg":
			SoundLib.play(self, "sword/swing_rpg")
		"fire_shove":
			SoundLib.play(self, "impact/punch_heavy")
		"bounce", "crate":
			SoundLib.play(self, "impact/wood_light")
		"pickup":
			SoundLib.play(self, "reward/powerup")
		"land":
			SoundLib.play(self, "impact/soft_medium")
		"turn":
			SoundLib.play(self, "ui/select")
		"win":
			SoundLib.play(self, "jingles/win_victory")
		"lose":
			SoundLib.play(self, "jingles/lose_failed")
		"begin":
			SoundLib.play(self, "voice/fight")
		"sudden":
			SoundLib.play(self, "voice/sudden_death")
		"shot":
			SoundLib.play(self, "impact/metal_heavy")
		"fire_scatter":
			SoundLib.play(self, "sword/swing_rpg")
		"fire_seeker":
			SoundLib.play(self, "scifi/force_field")
		"ravens":
			SoundLib.play(self, "creature/monster")
		"tomb_fall":
			SoundLib.play(self, "sword/swing_axe")
		"trap_set":
			SoundLib.play(self, "rpg/metal_latch")
		"trap_click":
			SoundLib.play(self, "rpg/metal_click")
		"dig":
			SoundLib.play(self, "impact/mining")
		"hook":
			SoundLib.play(self, "impact/metal_light")
		"release":
			SoundLib.play(self, "rpg/cloth")
		"wings":
			SoundLib.play(self, "rpg/cloth_belt")
		"swap":
			SoundLib.play(self, "scifi/laser_large")
		"plank":
			SoundLib.play(self, "impact/plank_medium")
		"refused":
			SoundLib.play(self, "impact/generic_light")

func _buzz(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.get("vibration") == false:
		return
	Input.vibrate_handheld(ms)

# -- player controls --------------------------------------------------------------
## (Owner 2026-12-15: "just after the computer fires, i can control their skeleton for a few seconds":
## is_cpu_turn() is only true while it aims, not in the retreat after its shot. So: whose crew it is.)
func _human_turn() -> bool:
	return started and int(engine.teams[engine.turn_team]["cpu"]) == 0 and engine.phase in ["aim", "retreat"] and _mine() \
			and not (mode == "online" and get_tree().paused)

func _player_input(dt: float) -> void:
	if not _human_turn():
		return
	var dir := 0
	if held.get("left", false) or Input.is_key_pressed(KEY_LEFT):
		dir -= 1
	if held.get("right", false) or Input.is_key_pressed(KEY_RIGHT):
		dir += 1
	var aim := 0
	if held.get("up", false) or Input.is_key_pressed(KEY_UP):
		aim += 1
	if held.get("down", false) or Input.is_key_pressed(KEY_DOWN):
		aim -= 1
	# PC WASD: moving (A / D walk; W jumps, in _unhandled_input) or, after Tab, aiming (W / S aim, A / D turn)
	var wasd_x := (1 if Input.is_key_pressed(KEY_D) else 0) - (1 if Input.is_key_pressed(KEY_A) else 0)
	var wasd_y := (1 if Input.is_key_pressed(KEY_W) else 0) - (1 if Input.is_key_pressed(KEY_S) else 0)
	if engine.on_rope() or engine.flying():
		dir = clampi(dir + wasd_x, -1, 1)
		aim = clampi(aim + wasd_y, -1, 1)
	elif aim_mode:
		aim = clampi(aim + wasd_y, -1, 1)
		if wasd_x != 0:
			engine.face(wasd_x)
	else:
		dir = clampi(dir + wasd_x, -1, 1)
	# on the Chain Hook: swing and climb; Bat Wings: flap and steer
	if engine.on_rope():
		engine.rope_swing = dir
		engine.rope_climb = -aim
		manual_t = 0.0
		return
	if engine.flying():
		engine.fly_x = dir
		engine.fly_up = aim > 0
		manual_t = 0.0
		return
	if dir != 0 and not charging:
		engine.walk(dir, dt)
		walk_dir = dir
		manual_t = 0.0
	if aim != 0:
		engine.aim_by(aim * 70.0 * dt)
	if charging:
		power = minf(1.0, power + dt / 1.25)
		if power >= 1.0:
			_fire_up()

func _unhandled_input(ev: InputEvent) -> void:
	if intro_card != null and intro_card.visible and ev is InputEventKey and ev.pressed and not ev.echo \
			and ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_close_intro()
		return
	if ev is InputEventKey and ev.pressed and ev.echo and ev.keycode in [KEY_Q, KEY_E]:
		pass   # holding Q / E keeps moving the power
	elif not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	match ev.keycode:
		KEY_SPACE:
			if aim_mode or engine.on_rope() or engine.flying():
				_fire_at_slider()
			else:
				_on_jump()
		KEY_W:
			if not aim_mode and not engine.on_rope() and not engine.flying():
				_on_jump()
		KEY_ENTER, KEY_KP_ENTER:
			_on_jump()
		KEY_TAB:
			aim_mode = not aim_mode
			_refresh_hud()
		KEY_C:
			_cycle_weapon()
		KEY_Q:
			pc_power = clampf(pc_power - 0.05, 0.05, 1.0)
			power_slider.set_value_no_signal(pc_power)
		KEY_E:
			pc_power = clampf(pc_power + 0.05, 0.05, 1.0)
			power_slider.set_value_no_signal(pc_power)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			engine.set_fuse(ev.keycode - KEY_0)
		KEY_ESCAPE:
			_on_pause()
		KEY_R:
			_on_tilt()

func _on_jump() -> void:
	if _human_turn():
		_jump()

func _fire_down() -> void:
	if not _human_turn() or not engine.can_act():
		return
	tray.visible = false
	var kind: String = DeathEngine.WEAPONS[engine.weapon]["kind"]
	if engine.on_rope() or engine.flying():
		_fire(1.0)          # lets go / folds the wings
	elif kind in ["rocket", "grenade", "seeker"] and engine.has_ammo(engine.weapon) \
			and not (kind == "seeker" and engine.target == Vector2.INF):
		charging = true
		power = 0.0
	else:
		_fire(1.0)          # (refusals come back as events: the banner says why)

## PC: fire at the slider's power (no charging); weapons without power just go.
func _fire_at_slider() -> void:
	if not _human_turn() or not engine.can_act():
		return
	tray.visible = false
	var kind: String = DeathEngine.WEAPONS[engine.weapon]["kind"]
	_fire(pc_power if kind in ["rocket", "grenade", "seeker"] else 1.0)

func _fire_up() -> void:
	if not charging:
		return
	charging = false
	last_power = maxf(power, 0.08)
	_fire(power)
	power = 0.0

func _toggle_tray() -> void:
	if _human_turn() and engine.can_act():
		tray.visible = not tray.visible
		if tray.visible:
			_refresh_tray()

## Grid labels: name + uses left; weapons not in this match hidden, used-up ones dimmed.
func _refresh_tray() -> void:
	for w in tray_buttons:
		var b: Button = tray_buttons[w]
		b.visible = engine.unlocked(w)
		var n: int = engine.ammo_left(w)
		b.text = "            " + tr(DeathEngine.WEAPONS[w]["name"]) + ("" if n < 0 else "  ×%d" % n)
		b.disabled = n == 0
		b.modulate = Color(1, 1, 1, 0.45) if n == 0 else Color.WHITE
		var sel: bool = w == engine.weapon
		b.add_theme_color_override("font_color", Color(1, 0.85, 0.5) if sel else Color.WHITE)
		(b.get_node("Icon") as Control).queue_redraw()

func _on_tilt() -> void:
	if _human_turn() and engine.weapon == "plank":
		engine.turn_plank(30.0)

func _pick_weapon(w: String) -> void:
	engine.set_weapon(w)
	tray.visible = false

func _cycle_weapon() -> void:
	if not _human_turn():
		return
	var i := DeathEngine.WEAPON_ORDER.find(engine.weapon)
	for k in DeathEngine.WEAPON_ORDER.size():
		var w: String = DeathEngine.WEAPON_ORDER[(i + 1 + k) % DeathEngine.WEAPON_ORDER.size()]
		if engine.has_ammo(w):
			engine.set_weapon(w)
			return

func _cycle_fuse() -> void:
	engine.set_fuse(engine.fuse % 5 + 1)

## The weapon button's text (its icon is drawn at the left): name + uses left.
func _weapon_label(w: String) -> String:
	var n: int = engine.ammo_left(w) if engine != null and not engine.teams.is_empty() else -1
	return tr(DeathEngine.WEAPONS[w]["name"]) + ("" if n < 0 else " ×%d" % n)

## Touch on the world: drag from your skeleton aims, elsewhere pans; two fingers zoom.
func _on_touch(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
		else:
			touches.erase(ev.index)
		pinch_d = _pinch_dist()
		return
	if ev is InputEventScreenDrag:
		touches[ev.index] = ev.position
		if touches.size() >= 2:
			var d := _pinch_dist()
			if pinch_d > 0.0 and d > 0.0:
				_zoom_by(d / pinch_d)
			pinch_d = d
			drag_mode = ""
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_zoom_by(1.1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_zoom_by(1.0 / 1.1)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if not ev.pressed and drag_mode == "pan" and ev.position.distance_to(drag_from) < 14.0:
				_tap_world(ev.position)
			if ev.pressed:
				tray.visible = false
				drag_from = ev.position
				var u: Dictionary = engine.unit()
				var near := false
				if not u.is_empty() and _human_turn() and engine.can_act():
					near = _to_world(ev.position).distance_to(engine.centre(u)) < 70.0
				drag_mode = "aim" if near else "pan"
			else:
				drag_mode = ""
	elif ev is InputEventMouseMotion and drag_mode != "" and touches.size() < 2:
		if drag_mode == "pan":
			focus -= ev.relative / zoom
			manual_t = 4.0
		elif drag_mode == "aim" and engine.can_act():
			var u2: Dictionary = engine.unit()
			var v: Vector2 = _to_world(ev.position) - engine.centre(u2)
			if v.length() > 12.0:
				var f := 1 if v.x >= 0 else -1
				if f != u2["facing"]:
					engine.face(f)
				engine.set_aim(rad_to_deg(atan2(-v.y, absf(v.x))))

## A tap (not a drag) on the world: puts the marker for weapons that need a spot.
func _tap_world(p: Vector2) -> void:
	if _human_turn() and engine.can_act() and engine.needs_target(engine.weapon):
		engine.set_target(_to_world(p))
		_sound("turn")

func _pinch_dist() -> float:
	if touches.size() < 2:
		return 0.0
	var ks := touches.keys()
	return (touches[ks[0]] as Vector2).distance_to(touches[ks[1]])

func _zoom_by(k: float) -> void:
	zoom = clampf(zoom * k, 0.45, 2.4)

func _to_world(p: Vector2) -> Vector2:
	return (p - view.position) / zoom

# -- camera ------------------------------------------------------------------------
func _camera(dt: float) -> void:
	var target := focus
	if manual_t > 0.0:
		manual_t -= dt
	else:
		if not engine.projectiles.is_empty():
			target = engine.projectiles[0]["pos"]
		else:
			var moving := Vector2.INF
			for u in engine.units:
				if u["alive"] and u["air"] and u["vel"].length() > 60.0:
					moving = u["pos"]
					break
			if moving != Vector2.INF:
				target = moving
			elif engine.active >= 0:
				target = engine.unit()["pos"] + Vector2(0, -40)
		focus = focus.lerp(target, clampf(dt * 4.0, 0.0, 1.0))
	var half := size / 2.0 / zoom
	var w: float = engine.terrain.w
	focus.x = clampf(focus.x, minf(half.x - 200.0, w / 2.0), maxf(w + 200.0 - half.x, w / 2.0))
	focus.y = clampf(focus.y, -300.0 + half.y, maxf(engine.water_y + 140.0 - half.y, -300.0 + half.y))
	view.scale = Vector2(zoom, zoom)
	view.position = size / 2.0 - focus * zoom + view.shake()
	sky.focus = focus
	sky.zoom = zoom
	sky.mood = engine.sky                     # 2026-12-16: the battle's sky; the moon / sun moves as the turns go by
	sky.progress = clampf(float(engine.turn_no - 1) / 36.0, 0.0, 1.0)
	sky.wind = engine.wind
	if started and not result_done and engine.sky == "night" and not get_tree().paused:
		howl_t -= dt                            # now and then a wolf howls far off
		if howl_t <= 0.0:
			howl_t = randf_range(70.0, 140.0)
			SoundLib.play(self, "wolf/howl_lone", -16.0)

# -- computer ------------------------------------------------------------------------
func _cpu_turn(dt: float) -> void:
	if not engine.is_cpu_turn() or engine.phase != "aim":
		return
	if mode == "online" and not (table and table.is_host()):
		return   # online the host plays the computer crews
	var level: int = engine.teams[engine.turn_team]["cpu"]
	cpu_t += dt
	match cpu_state:
		"":
			ai.start(engine, level)
			cpu_state = "think"
			cpu_t = 0.0
		"think":
			if ai.think(5.0) and cpu_t > 0.9:
				cpu_plan = ai.plan()
				cpu_t = 0.0
				cpu_state = "walk" if cpu_plan.has("walk") else "face"
		"walk":
			var moved: bool = engine.walk(cpu_plan["walk"], dt)
			walk_dir = int(cpu_plan["walk"])
			if cpu_t > 1.6 or (not moved and cpu_t > 0.5 and engine.unit()["turn_t"] <= 0.0):
				if not engine.unit()["air"]:
					ai.start(engine, level, true)
					cpu_state = "think"
					cpu_t = 0.0
		"face":
			engine.set_weapon(cpu_plan["weapon"])
			engine.set_fuse(cpu_plan["fuse"])
			engine.face(cpu_plan["facing"])
			if cpu_plan.has("target"):
				engine.set_target(cpu_plan["target"])
			if cpu_t > 0.45:
				cpu_state = "aim"
				cpu_t = 0.0
		"aim":
			var u: Dictionary = engine.unit()
			var want: float = cpu_plan["angle"]
			var step := 60.0 * dt
			engine.set_aim(u["aim"] + clampf(want - u["aim"], -step, step))
			if absf(u["aim"] - want) < 0.5 and cpu_t > 0.3:
				var kind: String = DeathEngine.WEAPONS[engine.weapon]["kind"]
				if kind in ["rocket", "grenade", "seeker"]:
					cpu_state = "charge"
					charging = true
					power = 0.0
				elif kind == "rifle":
					_fire(1.0)
					cpu_state = "rifle2"
					cpu_t = 0.0
				else:
					_fire(1.0)
					cpu_state = "done"
		"rifle2":
			if cpu_t > 0.55:
				_fire(1.0)
				cpu_state = "done"
		"charge":
			power = minf(1.0, power + dt / 1.25)
			if power >= cpu_plan["power"]:
				charging = false
				_fire(power)
				power = 0.0
				cpu_state = "done"

# -- hud -----------------------------------------------------------------------------
func _refresh_hud() -> void:
	if engine.teams.is_empty():
		return
	var mine: bool = _human_turn() or (started and engine.phase == "intro" and not engine.is_cpu_turn())
	for b in controls:
		b.visible = started and mine and engine.phase != "over"
	btn_fuse.visible = btn_fuse.visible and DeathEngine.WEAPONS[engine.weapon]["kind"] == "grenade"
	btn_tilt.visible = btn_tilt.visible and engine.weapon == "plank"
	btn_tilt.text = "⟳ %d°" % int(engine.plank_deg)
	var wl := _weapon_label(engine.weapon)
	if btn_weapon.text != wl:
		btn_weapon.text = wl
		_fit_text(btn_weapon, 20, btn_weapon.size.x - 72.0)
	(btn_weapon.get_node("Icon") as Control).queue_redraw()
	btn_fuse.text = "⏱ %ds" % engine.fuse
	var pc := not DisplayServer.is_touchscreen_available()
	var kind_now: String = DeathEngine.WEAPONS[engine.weapon]["kind"]
	power_slider.visible = pc and _human_turn() and engine.phase == "aim" and kind_now in ["rocket", "grenade", "seeker"]
	lbl_mode.visible = pc and _human_turn()
	lbl_mode.text = tr("AIM · W S aim · A D turn · Q E power %d%% · Space fire · Tab move") % roundi(pc_power * 100.0) if aim_mode \
			else tr("MOVE · A D walk · W / Space jump · Tab aim")
	view.power = pc_power if power_slider.visible and not charging and aim_mode else view.power
	view.arc_power = -1.0
	if _easy_arc() and _human_turn() and engine.phase in ["intro", "aim"]:
		view.arc_power = power if charging else (pc_power if power_slider.visible else last_power)
	view.target_ui = _human_turn() and engine.phase == "aim"
	lbl_hint.text = _hint() if (_human_turn() or (started and engine.phase == "intro" and not engine.is_cpu_turn())) else ""
	lbl_cpu.visible = started and engine.is_cpu_turn() and engine.phase == "aim" and cpu_state in ["", "think", "walk"]
	if _online() or waiting:
		var line := _net_line()
		if line != "":
			lbl_hint.text = line
	lbl_timer.text = str(ceili(engine.timer)) if engine.phase in ["aim", "intro"] else ""
	if engine.sudden_death():
		lbl_timer.text += " 🌊"
	lbl_timer.add_theme_color_override("font_color", Color(1, 0.35, 0.3) if engine.timer < 10.0 else Color.WHITE)
	var u: Dictionary = engine.unit()
	if not u.is_empty():
		lbl_team.text = engine.teams[u["team"]]["name"]
		lbl_team.add_theme_color_override("font_color", view.team_color(u["team"]).lightened(0.2))
	lbl_goal.text = _goal_line()
	btn_emote.visible = _online() and started and not waiting
	if not btn_emote.visible:
		emote_row.visible = false
	wind_bar.queue_redraw()
	bars.queue_redraw()

## M4: the mission goal, kept in view ("" without one).
func _goal_line() -> String:
	if not started:
		return ""
	# your turns still to play, counting the one in progress
	var n: int = engine.goal_turns_left()
	if n >= 0 and engine.active >= 0 and int(engine.teams[engine.turn_team]["side"]) == 0:
		n += 1
	match str(engine.goal.get("k", "")):
		"protect":
			return tr("Protect the Bellkeeper")
		"limit":
			return tr("Last turn to win!") if n <= 1 else tr("Win within %d of your turns") % n
		"survive":
			return tr("Hold on: this is the last turn") if n <= 1 else tr("Hold on for %d of your turns") % n
		"relics":   # after pack v6
			return tr("Fossil skulls broken: %d of %d") % [engine.relics_got(), int(engine.goal.get("n", 2))]
	return ""

## One line under the top bar telling what the current weapon or tool wants.
func _hint() -> String:
	if engine.on_rope():
		return tr("◀ ▶ swing · ▲ ▼ climb · 🔥 let go")
	if engine.flying():
		return tr("▲ flap · ◀ ▶ steer · 🔥 fold the wings")
	if engine.rifle_left > 0:
		return tr("One more shot")
	if engine.phase != "aim" or not engine.needs_target(engine.weapon) or engine.target != Vector2.INF:
		return ""
	match engine.weapon:
		"swap":
			return tr("Tap where to appear")
		"plank":
			return tr("Tap where the plank goes")
		"seeker":
			return tr("Tap the target, then aim and fire")
	return tr("Tap where to strike")

func _draw_wind() -> void:
	var s := wind_bar.size
	wind_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.5))
	wind_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.35), false, 1.5)
	var mid := s.x / 2.0
	var w: float = engine.wind
	var len := absf(w) * (mid - 6.0)
	var col := Color(0.55, 0.85, 1.0)
	if w > 0:
		wind_bar.draw_rect(Rect2(mid, 5, len, s.y - 10), col)
		wind_bar.draw_colored_polygon(PackedVector2Array([Vector2(mid + len, 1), Vector2(mid + len + 10, s.y / 2), Vector2(mid + len, s.y - 1)]), col)
	elif w < 0:
		wind_bar.draw_rect(Rect2(mid - len, 5, len, s.y - 10), col)
		wind_bar.draw_colored_polygon(PackedVector2Array([Vector2(mid - len, 1), Vector2(mid - len - 10, s.y / 2), Vector2(mid - len, s.y - 1)]), col)
	wind_bar.draw_line(Vector2(mid, 0), Vector2(mid, s.y), Color.WHITE, 2.0)

func _draw_bars() -> void:
	var y := 4.0
	var n: int = engine.teams.size()
	var bh := 18.0 if n <= 4 else 14.0      # up to 9 crews (quick / custom games): slimmer bars
	var step := bh + (6.0 if n <= 4 else 3.0)
	for t in n:
		var hp: int = engine.team_hp(t)
		var size_t := 0
		for u in engine.units:
			if u["team"] == t:
				size_t += 1
		var full := float(engine.teams[t].get("hp0", 100)) * maxf(1.0, float(size_t))   # each crew against its own size and health
		var col: Color = view.team_color(t)
		var w := bars.size.x * clampf(hp / full, 0.0, 1.0)
		bars.draw_rect(Rect2(0, y, bars.size.x, bh), Color(0, 0, 0, 0.5))
		bars.draw_rect(Rect2(0, y, w, bh), col)
		bars.draw_rect(Rect2(0, y, bars.size.x, bh), Color(1, 1, 1, 0.4), false, 1.0)
		var f := get_theme_default_font()
		bars.draw_string(f, Vector2(4, y + bh - 4.0), "%s  %d" % [engine.teams[t]["name"], hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if n <= 4 else 11, Color.WHITE)
		y += step

# -- online (M3) -------------------------------------------------------------------
## Owner 2026-12-16 "on easy add a projectile arc": a dotted flight arc while aiming, in battles where every
## computer crew is Easy (campaign missions 1-2, QUICK GAME Easy, CREATE GAME with Easy computers). Never
## online, nor with people only.
func _easy_arc() -> bool:
	if _online():
		return false
	var mine := {}   # the sides people play on: a computer ally there (QUICK GAME Easy's Normal ally) doesn't count
	for t in engine.teams:
		if int(t.get("cpu", 0)) == 0:
			mine[int(t["side"])] = true
	var any := false
	for t in engine.teams:
		var c := int(t.get("cpu", 0))
		if c == 0 or mine.has(int(t["side"])):
			continue
		if c > 1:
			return false
		any = true
	return any

func _online() -> bool:
	return mode == "online" and table != null and table.is_online()

## Does any crew played by a person still have a skeleton standing?
func _humans_alive() -> bool:
	for u in engine.units:
		if u["alive"] and int(engine.teams[u["team"]]["cpu"]) == 0:
			return true
	return false

## My crew's side (0 off line: the Bone Brigade).
func _my_side() -> int:
	if mode != "online":
		return 0
	for t in engine.teams:
		if int(t.get("owner", 0)) == my_player:
			return int(t["side"])
	return -9

## Is the crew on the move mine to play with on this phone?
func _mine() -> bool:
	return mode != "online" or engine.teams.is_empty() or int(engine.teams[engine.turn_team].get("owner", 0)) == my_player

## Does this phone drive the match now (runs the turn, ends it, tells the others)?
func _driving(dt: float) -> bool:
	if not _online():
		return true
	var o := int(engine.teams[engine.turn_team].get("owner", 0))
	if o == my_player:
		return true
	if not table.is_host():
		return false
	if o == 0:
		return true   # the computer crews
	away_t = away_t + dt if not table.here(o) else 0.0
	return away_t > 6.0   # a friend who dropped out: their turn runs out on the host's phone

## The host's table choice, for the lobby.
func _host_online(kind: String) -> void:
	if table == null:
		return
	online_kind = kind
	crew = _online_crew()
	if kind == "custom":   # CREATE GAME's crews: friends take its Player crews in seat order
		var seats := 0
		for c in custom:
			if str(c.get("who", "")) == "human":
				seats += 1
		table.host_table(clampi(seats, 2, 6), tr("Custom game · %d crews") % custom.size())
		return
	var note := tr("Free for all · %d skeletons each") % crew if kind == "ffa" \
			else tr("Team up against the bones · %d skeletons each") % crew
	table.host_table(4 if kind == "ffa" else 3, note)

## Online crew size (2026-12-15: crew size left ⚙ Options): your own crew's size in CREATE GAME (its first
## Player crew; turn time, crates and map come from CREATE GAME too).
func _online_crew() -> int:
	for c in custom:
		if str(c.get("who", "")) == "human":
			return clampi(int(c.get("size", 3)), 1, 4)
	return 3

func _join_online() -> void:
	if table:
		table.open_lobby()

func _on_lobby_shown() -> void:
	if table.lobby.visible:
		home.hide_home()

func _on_lobby_cancelled() -> void:
	if not _online():
		home.show_home()

func _online_state() -> Dictionary:
	return {"e": engine.to_dict(), "kind": online_kind, "crew": crew}

func _on_table_started(p: int) -> void:
	my_player = p
	mode = "online"
	mission = -1
	process_mode = Node.PROCESS_MODE_ALWAYS   # the match goes on under the pause menu: the others are playing
	home.hide_home()
	over_panel.visible = false
	intro_card.visible = false
	if table.is_host() and not table.adopting:
		_new_online_match()
	else:
		waiting = true   # a guest (or a host back from a drop-out): the others send the match
		started = false

## Host: the people at the table get a crew each; Team up adds computer crews on the other side.
func _new_online_match() -> void:
	var people: Array = table.players()
	if online_kind == "custom":
		_new_online_custom(people)
		return
	var cfg := []
	for i in people.size():
		cfg.append({"name": str(people[i]["name"]), "cpu": 0, "side": i if online_kind == "ffa" else 0,
				"color": i, "owner": int(people[i]["n"])})
	if online_kind == "team":
		var foes := maxi(1, 4 - people.size())
		for k in foes:
			cfg.append({"name": tr(FOE_NAMES[k % 2]), "cpu": 2, "side": 1, "color": people.size() + k,
					"crew": mini(4, crew + (1 if foes < people.size() else 0)),
					"hp": 100 + 50 * maxi(0, people.size() - foes)})
	var mi := map_choice if map_choice >= 0 else randi() % DeathEngine.MAPS.size()
	engine.new_match(mi, cfg, crew, -1, 99, _match_opts())   # the host's options: the whole match goes to everyone
	waiting = false
	_match_ready(true)
	res_evs = []
	table.send_move({"k": "new"})

## Host, CREATE GAME online (owner 2026-12-15: "inside create game, would be the option to make it
## multiplayer, that where you would add your friend"): the form's crews as they are; its Player crews go
## to the people at the table in seat order (host first), a Player crew nobody took plays as a Normal computer.
func _new_online_custom(people: Array) -> void:
	var cfg := []
	var seat := 0
	for i in custom.size():
		var c: Dictionary = custom[i]
		var who := str(c.get("who", "cpu2"))
		var e := {"side": clampi(int(c.get("team", i)), 0, 3), "color": i % 9, "crew": clampi(int(c.get("size", 3)), 1, 4),
				"hp": int(rules["hp"]), "cpu": 2, "name": tr(DeathEngine.TEAM_NAMES[(i + 1) % DeathEngine.TEAM_NAMES.size()])}
		if who == "human" and seat < people.size():
			e["cpu"] = 0
			e["owner"] = int(people[seat]["n"])
			e["name"] = str(people[seat]["name"])
			seat += 1
		elif who != "human":
			e["cpu"] = clampi(int(who.substr(3)), 1, 3)
		cfg.append(e)
	var sides := {}
	for e in cfg:
		sides[e["side"]] = true
	if sides.size() < 2:
		cfg[-1]["side"] = (int(cfg[0]["side"]) + 1) % 4
	var mi := map_choice if map_choice >= 0 else randi() % DeathEngine.MAPS.size()
	engine.new_match(mi, cfg, 3, -1, _custom_unlock(), _custom_opts())
	waiting = false
	_match_ready(true)
	res_evs = []
	table.send_move({"k": "new"})

## A whole match from the host (start, a rejoin, a resync).
func _on_remote_state(state: Dictionary) -> void:
	_take_match(state, [], true)

func _on_remote_move(p: Dictionary) -> void:
	if typeof(p.get("state")) != TYPE_DICTIONARY:
		return
	match str(p.get("k", "")):
		"new":
			_take_match(p["state"], [], true)
		"end":
			_take_match(p["state"], p.get("ev", []), false)

## Takes the match someone else's phone sent: a new one (fresh view) or a turn's end (its events replayed).
func _take_match(state: Dictionary, evs: Array, fresh: bool) -> void:
	if typeof(state.get("e")) != TYPE_DICTIONARY:
		return
	online_kind = str(state.get("kind", online_kind))
	crew = int(state.get("crew", crew))
	if not engine.from_dict(state["e"]):
		return
	engine.terrain.dirty = true
	if fresh or waiting or not started or view.sprites.size() != engine.units.size():
		waiting = false
		_match_ready(true)
		if engine.phase == "over":
			_on_over(engine.winner)
		return
	away_t = 0.0
	var out := []
	for e in evs:
		if typeof(e) != TYPE_DICTIONARY or not str(e.get("t", "")) in FORWARD:
			continue
		var ev := {"t": str(e["t"])}
		if e.has("u"):
			ev["u"] = int(e["u"])
		if e.has("winner"):
			ev["winner"] = int(e["winner"])
		if e.has("y"):
			ev["y"] = float(e["y"])
		out.append(ev)
	view.on_events(out)
	for ev in out:
		_on_event(ev)
	if engine.phase == "over" and not result_done:
		_on_over(engine.winner)

## The driver: the skeleton a few times a second, and the turn's end with the whole match.
func _drive_net(dt: float, before: String, evs: Array) -> void:
	var ended := false
	for ev in evs:
		var t := str(ev["t"])
		if before == "settle" and t in FORWARD:
			res_evs.append(ev)
		if t == "turn" or t == "over":
			ended = true
	if ended and before == "settle":
		table.send_move({"k": "end", "ev": res_evs})
		res_evs = []
		live_last = ""
		return
	if not engine.phase in ["intro", "aim", "retreat", "act"]:
		return
	live_t -= dt
	if live_t > 0.0:
		return
	live_t = 0.1
	var d: Dictionary = engine.live_state()
	if d.is_empty():
		return
	d["in"] = live_in
	var tm: float = d["timer"]
	d.erase("timer")
	var key := JSON.stringify(d)
	d["timer"] = tm
	if key == live_last and int(Time.get_ticks_msec() / 1000) % 2 == 0:
		return   # nothing moved: one "still here" every other second is enough
	live_last = key
	table.send_event("live", d)

## A watcher: keeps doing what the driver's controls were doing until the next "live".
func _watch_input(dt: float) -> void:
	if watch_in.size() < 5:
		return
	engine.rope_swing = int(watch_in[0])
	engine.rope_climb = int(watch_in[1])
	engine.fly_x = int(watch_in[2])
	engine.fly_up = int(watch_in[3]) == 1
	if int(watch_in[4]) != 0:
		engine.walk(int(watch_in[4]), dt)

func _on_remote_event(event: String, _from: int, p: Dictionary) -> void:
	if event == "emote":   # M4: from anyone, at any time (not live state)
		if _online() and not waiting:
			_show_emote(_from, str(p.get("k", "")))
		return
	if not _online() or waiting or _driving(0.0):
		return
	var d: Dictionary = p.get("live", p) if typeof(p.get("live")) == TYPE_DICTIONARY else p
	if not engine.apply_live(d):
		return
	watch_in = d.get("in", []) if typeof(d.get("in")) == TYPE_ARRAY else []
	match event:
		"shot":
			watch_in = []
			engine.fire(float(p.get("p", 1.0)))
		"jump":
			engine.jump()

## Fire (players and the computer): online, the others see the same shot.
func _fire(pw: float) -> void:
	if _online():
		table.send_event("shot", {"live": engine.live_state(), "p": pw})
	engine.fire(pw)

func _jump() -> void:
	if _online():
		table.send_event("jump", {"live": engine.live_state()})
	engine.jump()

## The online line under the top bar: whose turn, who is away.
func _net_line() -> String:
	if waiting:
		return tr("Waiting for the host's battle...")
	if not _online():
		return ""
	if not table.host_here():
		return tr("%s (the host) is away — waiting...") % table.name_of(1)
	var o := int(engine.teams[engine.turn_team].get("owner", 0))
	if o != 0 and o != my_player and engine.phase in ["intro", "aim", "retreat"]:
		if not table.here(o):
			return tr("%s is away") % table.name_of(o)
		return tr("%s's turn") % table.name_of(o)
	return ""

## The contact sheet's pause shot (tools/contact_sheet.gd): a battle vs the computer, whatever was played last.
func review_play() -> void:
	home.hide_home()
	_start_cpu(2)

## M4 (2026-12-15): music from the shared Music autoload only (owner rule, docs/claude/music.md). Gothic tracks
## first; the library falls back to any track of that pace. Older apps without Music: silence.
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m != null and m.has_method("play"):
		m.play(style, self, 0, 1.5, "gothic")   # same index again = no-op (online calls this per resync)

# -- online emotes (M4) -------------------------------------------------------------
func _toggle_emotes() -> void:
	emote_row.visible = not emote_row.visible
	_layout()

func _send_emote(k: String) -> void:
	emote_row.visible = false
	if not _online() or emote_t > 0.0:
		return
	emote_t = EMOTE_GAP
	table.send_event("emote", {"k": k})
	_show_emote(my_player, k)

## Over the sender's skeleton on the move (or any of theirs), with their name.
func _show_emote(from: int, k: String) -> void:
	if not EMOTES.has(k):
		return
	var at := Vector2.INF
	var u: Dictionary = engine.unit()
	if not u.is_empty() and int(engine.teams[u["team"]].get("owner", 0)) == from:
		at = engine.centre(u)
	else:
		for v in engine.units:
			if v["alive"] and int(engine.teams[v["team"]].get("owner", 0)) == from:
				at = engine.centre(v)
				break
	var who: String = table.name_of(from) if table else ""
	var txt := "%s: %s" % [who, tr(EMOTES[k])] if who != "" else tr(EMOTES[k])
	if at == Vector2.INF:   # no skeleton left: the banner
		banner.text = txt
		banner.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
		banner_t = 2.0
	else:
		view.fx.append({"k": "num", "pos": at + Vector2(0, -78), "vel": Vector2(0, -14), "t": 0.0, "life": 2.6,
				"text": txt, "col": Color(0.85, 0.9, 1.0)})
	_sound("turn")

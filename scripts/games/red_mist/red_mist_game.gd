extends Control

## Red Mist: one static valley, one rifle. Pinch to zoom the scope, wait for
## the breath to steady (or hold it), tap to shoot. Bullets drop and drift in
## the wind and take time to arrive; the officer with the red beret must not
## get away. An original game (no other sniper game's names, art or levels).
##
## Modes: 🗺 Contracts (30, 5 in each of 6 places, each with its own hour,
## weather and goal: the officer, everyone, beat the clock, stop the trucks;
## some have civilians who must not be hit), ♾ Survival (they keep crossing a
## valley you have reached; 3 get through and it's over), 📅 Daily contract.
## Difficulty: Easy (no drop, no wind), Normal (the scope dials the drop for the
## range under the reticle; you hold for the wind), Hard (hold for both).
##
## Each contract opens on a briefing card (goal, hour, weather, wind, rounds).
## Wins pay cash for the 🛠 Armory: scope, bipod, bolt and suppressor upgrades
## (red_mist_engine.gd UPGRADES). Headshots, long shots and the officer get the
## bullet cam: slow motion riding the bullet in (tap skips; off in Options).
##
## The world is a 3D one (red_mist_world.gd: land, buildings, plants, people), seen
## from the hide by a camera cut to exactly what the flat picture of the rules shows:
## a point of the picture at range d is the same point in 3D, so the reticle, the hit
## boxes and the tags of the 2D rules (red_mist_engine.gd) fit. Until pack v11 it was
## painted flat (red_mist_scenery.gd, of which only the hours' colours are left).
##
## Landing menu style: S7 Diegetic Cinema (docs/MENU_STYLES.md): the live valley
## is the menu's backdrop; not one of the last two games' styles (Arrow Pop and
## Block Escape, both Bento).

const E = preload("res://scripts/games/red_mist/red_mist_engine.gd")
const Scenery = preload("res://scripts/games/red_mist/red_mist_scenery.gd")
const View = preload("res://scripts/games/red_mist/red_mist_world.gd")
const Rifle = preload("res://scripts/games/red_mist/red_mist_rifle.gd")
const HELP = preload("res://scripts/games/red_mist/red_mist_help.gd")
const MenuStyles = preload("res://scripts/games/red_mist/menu_styles.gd")
const HomeKit = preload("res://scripts/games/red_mist/home_kit.gd")
const Warm = preload("res://scripts/games/red_mist/warm_start.gd")
## Every kind of StandardMaterial3D the world uses, for warm_start.gd (Warm.plain_of lists them; a kind missing here
## only means a short stop on a first start).
const PLAIN := [
	{"cull_mode": 2},                                          # the people as they come out of their files
	{"cull_mode": 2, "vertex_color_use_as_albedo": true},
	{"disable_fog": true, "shading_mode": 0},
	{"shading_mode": 0},
]
const SoundLib = preload("res://scripts/games/red_mist/sound_lib.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const LANDING_ART := "res://games/red_mist/landing.jpg"
const Landing = preload("res://scripts/games/red_mist/red_mist_landing.gd")
const SAVE_PATH := "user://red_mist_save.json"
const PROGRESS_PATH := "user://red_mist_progress.json"
const PREFS_PATH := "user://red_mist_prefs.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded

const NoiseCover = preload("res://scripts/games/red_mist/red_mist_noise.gd")
const LOOK_SIDE := 350.0      # how far past the old picture's sides the view may turn
const LOOK_UP := 60.0         # picture y: up into the sky
const LOOK_DOWN := 1100.0     # picture y: down to the foot of the hide
const FEED_S := 4.5           # seconds a kill card stays at the side
const ZOOM_MIN := 1.0
const ZOOM_SCOPE := 1.6       # at or above this the view is through the scope
const TAP_PX := 16.0
const TAP_MS := 450
const RED := Color("e8322a")
const ACCENT := Color("ff5a3c")

## A drawing layer in the world: calls `fn(self)`; `live` ones redraw every frame.
class Layer extends Node2D:
	var fn: Callable
	var live := false
	func _draw() -> void:
		# A layer of the previous valley can get one more draw after the world is
		# rebuilt (with the new place's palette): skip it.
		if fn.is_valid() and not is_queued_for_deletion():
			fn.call(self)

## Keeps the scenery moving while the Landing or the pause menu has the tree paused.
class Ticker extends Node:
	var fn: Callable
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(delta: float) -> void:
		if fn.is_valid():
			fn.call(delta)

var info = null
var home
var engine
var skin := "classic"
var pal: Dictionary = {}
var level := 1
var playing := false
var result_shown := false
var progress: Dictionary = {"reached": 0, "stars": {}, "daily": {}, "cash": 0, "kit": {}}
var cloud: Node = null  # CloudSave: contracts reached and stars follow the account
var prefs: Dictionary = {"level": 1, "effect": 0, "reticle": 0, "left": false, "bulletcam": 0, "invy": 0}
var briefing := false               # the briefing card is up: the contract waits
var brief_panel: Control
var brief_title: Label
var brief_sub: Label
var brief_text: Label
var bcam: Dictionary = {}           # bullet cam: {"from", "to", "tof", "t", "id", "d", "z0", "cam0", "hold"}
var rifle_layer: Control
var lip_layer: Control
var smoke: Array = []               # screen-space muzzle smoke: {"p", "v", "t"}
var cash_won := 0

# World
var vpc: SubViewportContainer
var vp: SubViewport
var world: Node2D
var layers_live: Array = []
var view                            # the 3D world (red_mist_world.gd)
var rifle_vp                        # the rifle at the naked eye (red_mist_rifle.gd)
var lip_vp                         # what you lie behind (Rifle.Lip)
var warm                            # warm_start.gd: no freeze when the shaders are new
var cover: ColorRect                # over the view while a place is being built
var brief_go: Button
var _load_step := 0                 # frames left until the new place is built and drawn once
var _pace := 1.0                    # how fast the world runs (slow in the bullet cam)
var effects: Array = []             # {"k": kind, "p": world pos, "d": range, "t": age, "life"}: the look is view.effect(), this list only knows how long
var cam := Vector2(E.W * 0.5, E.H * 0.6)
var zoom := 1.0
var zoom_target := 1.0
var anim_t := 0.0
var recoil := 0.0
var shake := 0.0
var birds_scatter := 0.0
var flash := 0.0
var flash_t := 6.0
var lamp_told := false              # the searchlight has been explained in this contract
var dirt: Array = []                # thrown up at the edge of the hide: {p, v, r, t, life, c}
var bolt := Vector2.ZERO            # where lightning strikes, and which
var precip: Array = []              # screen-space snow / rain / dust: Vector3(x, y, speed)
var _landing_logo: Control = null

# Overlays
var precip_layer: Control
var grade_rect: ColorRect
var grade_mat: ShaderMaterial
var muzzle_t := 0.0                 # muzzle flash, 1 -> 0 just after a shot
var hit_t := 0.0                    # hit marker on the reticle, 1 -> 0
var hit_head := false
var banner_age := 0.0               # seconds since the banner came up (slide-in)
var _soft: Texture2D = null         # soft round glow texture (cheaper than stacks of draw_circle)
var scope_rect: ColorRect
var scope_mat: ShaderMaterial
var reticle: Control
var hud: Control
var hold_btn: Button
var fire_btn: Button
var tag_btn: Button
var tags_made := 0                  # new tags this contract -> GameInfo "Targets tagged"
var tagged: Dictionary = {}         # target / prop id -> true: tagged (tracked through cover, intel card, bonus)
var hurt_t := 0.0                   # red edge flash when a round fired back hits you
var zoom_slider: VSlider
var pause_btn: Button
var hint: Label
var hint_t := 0.0
var banner := ""
var banner_t := 0.0
var end_dialog: Control
var end_title: Label
var end_msg: Label
var next_btn: Button
var see_btn: Button
var results_chip: Button
var tracers: Array = []             # {"from": world, "to": world, "t", "tof"}
var spotter_t := 0.0
var helped := false                 # the Spotter was used in this run
var clean_score := 0                # the score when it was called in: the one that counts for the board
var help_btn: Button
var again_btn: Button
var floating: Array = []            # {"text", "p" (world), "t"}
var feed: Array = []                # the cards at the side: {"head", "detail", "pts", "extra", "col", "t"}
var noise: Node = null              # the sounds that cover a shot (red_mist_noise.gd)
var _thunder_was := false

# Input
var fingers: Dictionary = {}        # touch index -> position
var pinch_d0 := 0.0
var pinch_z0 := 1.0
var gesture_multi := false
var press_pos := Vector2.ZERO
var press_ms := 0
var pressing := false
var drag_last := Vector2.ZERO
var dragged := false
var key_hold := false
var tutorial := false         # the intro level is running
var coaching := false         # a tutorial card is up: the world waits
var tut_step := 0
var tut_level := 1            # the real difficulty, put back when the tutorial ends
var tut_fired := false
var coach: Control
var coach_card: PanelContainer
var coach_text: Label
var coach_next: Button
var pad_hold := false      # gamepad: left trigger / B / X
var pad_fire_down := false  # right trigger edge detector
var mouse_hold := false
var shot_sound: AudioStreamWAV = null
var rain_loop: Node = null
var snd_beat: AudioStreamWAV = null
var snd_breath: AudioStreamWAV = null
var wind_player: AudioStreamPlayer = null
var last_beat := 0.0
var was_gasping := false

func _ready() -> void:
	preload("res://scripts/games/red_mist/red_mist_i18n.gd").install(self)
	Orientation.lock_landscape()
	_load_progress()
	engine = E.new()
	level = int(prefs.get("level", 1))
	engine.reset("contract", level, mini(int(progress.reached), E.CONTRACTS.size() - 1))
	_build_ui()
	_build_world()
	_frame_landing()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("red_mist", PROGRESS_PATH, _cloud_score, _load_progress)
		add_child(cloud)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and playing and not engine.over and not coaching and home:
			_on_pause()

func _exit_tree() -> void:
	get_tree().paused = false

# ---------- building ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vpc = SubViewportContainer.new()
	vpc.stretch = true
	vpc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vpc)
	vp = SubViewport.new()
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vpc.add_child(vp)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view = View.new()
	vp.add_child(view)
	rifle_vp = Rifle.new()
	add_child(rifle_vp)
	lip_vp = Rifle.Lip.new()
	add_child(lip_vp)
	world = Node2D.new()
	world.name = "World"
	vp.add_child(world)

	# Look pass: one full-screen grade over the valley (vignette, the hour's
	# colour, muzzle and hit flashes); a single shader pass, cheap on phones.
	grade_rect = ColorRect.new()
	grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_mat = ShaderMaterial.new()
	grade_mat.shader = _grade_shader()
	grade_rect.material = grade_mat
	add_child(grade_rect)
	precip_layer = _overlay_control(_draw_precip)
	lip_layer = _overlay_control(_draw_lip)
	var blur := ShaderMaterial.new()
	blur.shader = Shader.new()
	blur.shader.code = Rifle.Lip.BLUR
	lip_layer.material = blur
	rifle_layer = _overlay_control(_draw_rifle)
	scope_rect = ColorRect.new()
	scope_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scope_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope_mat = ShaderMaterial.new()
	scope_mat.shader = _scope_shader()
	scope_rect.material = scope_mat
	add_child(scope_rect)
	reticle = _overlay_control(_draw_reticle)
	hud = _overlay_control(_draw_hud)
	cover = ColorRect.new()
	cover.color = Color("0a0706")
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.visible = false
	add_child(cover)
	var wait := HomeKit.label("Loading…", 26, Color(1, 1, 1, 0.7), true, true)
	wait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	wait.offset_left = -200
	wait.offset_right = 200
	wait.offset_top = -80
	wait.offset_bottom = -30
	cover.add_child(wait)
	warm = Warm.new()
	add_child(warm)
	warm.finished.connect(_on_warm)

	_build_coach()
	hint = HomeKit.label("", 26, Color(1, 1, 1, 0.92), true, true)
	hint.add_theme_constant_override("outline_size", 8)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -420
	hint.offset_right = 420
	hint.offset_top = -250
	hint.offset_bottom = -150
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

	pause_btn = Button.new()
	pause_btn.text = "⏸"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.add_theme_font_size_override("font_size", 28)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pause_btn.offset_left = -36
	pause_btn.offset_right = 36
	pause_btn.offset_top = 22
	pause_btn.offset_bottom = 82
	pause_btn.pressed.connect(_on_pause)
	_bare(pause_btn, Color.WHITE)   # §19f: no plate (a glass one until 2026-12-24)
	add_child(pause_btn)
	help_btn = Button.new()         # 🔭 the one help, beside the pause button
	help_btn.focus_mode = Control.FOCUS_NONE
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	help_btn.offset_left = 40
	help_btn.offset_right = 130
	help_btn.offset_top = 22
	help_btn.offset_bottom = 82
	help_btn.pressed.connect(_on_spotter)
	_bare(help_btn, Color.WHITE)
	add_child(help_btn)

	hold_btn = Button.new()
	hold_btn.text = tr("🫁 Hold\nbreath")
	hold_btn.focus_mode = Control.FOCUS_NONE
	hold_btn.add_theme_font_size_override("font_size", 22)
	hold_btn.button_down.connect(_on_hold.bind(true))
	hold_btn.button_up.connect(_on_hold.bind(false))
	_glass(hold_btn, 70)
	add_child(hold_btn)

	fire_btn = Button.new()
	fire_btn.text = tr("FIRE")
	fire_btn.focus_mode = Control.FOCUS_NONE
	fire_btn.add_theme_font_size_override("font_size", 30)
	fire_btn.button_down.connect(_fire)
	_glass(fire_btn, 70)
	for st in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = fire_btn.get_theme_stylebox(st).duplicate()
		sb.bg_color = Color(0.55, 0.06, 0.04, 0.7) if st != "pressed" else Color(0.85, 0.12, 0.06, 0.9)
		sb.border_color = Color(1, 0.55, 0.45, 0.9)
		fire_btn.add_theme_stylebox_override(st, sb)
	add_child(fire_btn)

	tag_btn = Button.new()
	tag_btn.text = tr("🏷 TAG")
	tag_btn.focus_mode = Control.FOCUS_NONE
	tag_btn.add_theme_font_size_override("font_size", 20)
	tag_btn.pressed.connect(_tag)
	_bare(tag_btn, Color("ffd36a"))
	add_child(tag_btn)

	zoom_slider = VSlider.new()
	zoom_slider.min_value = ZOOM_MIN
	zoom_slider.max_value = _zoom_max()
	zoom_slider.step = 0.05
	zoom_slider.value = 1.0
	zoom_slider.focus_mode = Control.FOCUS_NONE
	zoom_slider.value_changed.connect(_on_zoom_slider)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.04, 0.03, 0.03, 0.55)
	track.set_corner_radius_all(14)
	track.set_border_width_all(2)
	track.border_color = Color(ACCENT, 0.5)
	track.content_margin_left = 10
	track.content_margin_right = 10
	zoom_slider.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(ACCENT, 0.45)
	fill.set_corner_radius_all(14)
	fill.content_margin_left = 10
	fill.content_margin_right = 10
	zoom_slider.add_theme_stylebox_override("grabber_area", fill)
	zoom_slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	add_child(zoom_slider)
	resized.connect(_layout_controls)
	call_deferred("_layout_controls")

	end_dialog = UI.build_dialog("", [
		{"text": tr("▶ Next contract"), "action": _next_contract},
		{"text": tr("↺ Try again"), "action": _retry},
		{"text": tr("👁 See the valley"), "action": _see_valley},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	end_msg = end_dialog.get_meta("message_label")
	end_msg.add_theme_font_size_override("font_size", 24)
	end_msg.add_theme_color_override("font_color", Color(0.92, 0.92, 0.95))
	end_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_msg.custom_minimum_size = Vector2(280, 0)
	var box: VBoxContainer = end_msg.get_parent()
	end_title = HomeKit.label("", 44, ACCENT, true, true)
	end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(end_title)
	box.move_child(end_title, 0)
	next_btn = _find_button(end_dialog, tr("▶ Next contract"))
	see_btn = _find_button(end_dialog, tr("👁 See the valley"))
	for b in [next_btn, see_btn, _find_button(end_dialog, tr("↺ Try again")), _find_button(end_dialog, tr("🏠 %s Home") % tr(HELP.TITLE))]:
		if b:
			b.custom_minimum_size = Vector2(260, 58)
			b.add_theme_font_size_override("font_size", 24)
	again_btn = _find_button(end_dialog, tr("↺ Try again"))
	_bare(see_btn, Color.WHITE)
	_bare(_find_button(end_dialog, tr("🏠 %s Home") % tr(HELP.TITLE)), Color.WHITE)
	var panel := box.get_parent() as PanelContainer
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.05, 0.94)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(2)
	sb.border_color = Color(ACCENT, 0.7)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	results_chip = Button.new()
	results_chip.text = tr("📋 Results")
	results_chip.focus_mode = Control.FOCUS_NONE
	results_chip.visible = false
	results_chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	results_chip.offset_left = -110
	results_chip.offset_right = 110
	results_chip.offset_top = -86
	results_chip.offset_bottom = -26
	results_chip.pressed.connect(_show_results_again)
	_glass(results_chip)
	add_child(results_chip)

	_build_briefing()
	var ticker := Ticker.new()
	ticker.fn = _tick_always
	add_child(ticker)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S7 Diegetic Cinema; colours: blood red + dusk amber on the live valley.
		#"landing": "cinema",  # [Dec-2026 audit] cinema = 12 text rows, and Archery Clash 2D uses it too
		"landing": "brass",  # brass = the cartridge on the key art; utilities as icons
		# "landing_style": MenuStyles,
		"landing_style": Landing,   # 2026-12-30: the menu keeps off the painted title
		"title_font": "res://games/red_mist/title.ttf",
		"hide_title": ResourceLoader.exists(LANDING_ART),  # the key art shows "RED MIST" itself
		"title_colors": [Color("ff4a3a"), Color("ffb26a")],
		"landing_colors": [Color("0b0608"), Color("2a1010")],
		"menu_color": ACCENT,
		"landing_stars": 0,
		"help": HELP,
		"info": info,
		"play_look": "scope", "play_color": Color("d8a03c"),  # STANDARDS §9.8a
		"accent": ACCENT,
		"subtitle": "One valley. One rifle. Wait for the breath, then squeeze.",
		"logo": _draw_landing_scene,
		"solo_heading": "🎮 Single player",
		"extra": _add_setup,
		"modes": [
			{"text": "🎯 Next contract", "sub": "Pick up where you left off", "action": _start_next_contract},
			{"text": "♾ Survival", "sub": "They keep crossing the valley. Let 3 through and it's over.", "action": _start_survival},
			{"text": "📅 Daily contract", "sub": "The same valley and targets for everyone today", "action": _start_daily},
		],
		"play": [
			{"text": "🎓 Tutorial", "sub": "A quick intro: the scope, every HUD gauge and the controls", "action": _start_tutorial},
			{"text": "🗺 Contracts", "sub": "Play any job you have reached", "action": _open_contracts, "card": true},
			{"text": "🛠 Armory", "sub": "Spend your pay on rifle upgrades", "action": _open_armory, "card": true},
		],
		"options": _add_game_options,
		"options_controls": _add_control_options,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _retry,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		# One help (money model, owner 2026-12-23). Until 2026-12-24 there was a second one: 📦 3 rounds, three more rounds for this contract.
		"daily_helps": true,
		"helps": [{"text": "🔭 Spotter", "how": "For 20 seconds a red diamond shows exactly where to aim for the officer (or the target in your sights): drop and wind worked out. That contract then earns 1 star at most, and only the points from before it count for your best score.", "action": _help_spotter}],
		"board": "Best score",
		"board_note": "Your best score in one contract, daily contract or survival run.",
		"records": true,  # [Dec-2026 audit] STANDARDS §3: one 🏆 RECORDS (was 3 rows: 12 rows on the Landing)
	})
	add_child(home)
	home.dress_play(brief_go)     # the briefing's Begin and the tour's Next match PLAY (§9.8a)
	home.dress_play(coach_next)
	warm.card({"title": tr("Getting the mission ready…"), "color": Color("ffb27a"), "dark": Color("0a0706"), "art": LANDING_ART, "top": 0.8}, warm, home)
	warm.ahead(PLAIN, _ahead_steps, func(): return view, func() -> bool: return not playing)
	home.track_help_button(help_btn, "🔭")
	if info:
		add_child(info)

## The briefing card: what this contract wants, then ▶ Begin.
func _build_briefing() -> void:
	brief_panel = ColorRect.new()
	(brief_panel as ColorRect).color = Color(0, 0, 0, 0.45)
	brief_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brief_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	brief_panel.visible = false
	add_child(brief_panel)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brief_panel.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.05, 0.92)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(2)
	sb.border_color = Color(ACCENT, 0.7)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(minf(620.0, 560.0), 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	brief_title = HomeKit.label("", 32, ACCENT, true, true)
	brief_sub = HomeKit.label("", 20, Color(1, 1, 1, 0.75), true, true)
	brief_text = HomeKit.label("", 22, Color(0.95, 0.95, 0.97), true, true)
	for l in [brief_title, brief_sub, brief_text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		box.add_child(l)
	var go := HomeKit.neon_button(tr("▶ Begin"), HomeKit.GO, 26, 64)
	go.pressed.connect(_on_begin)
	brief_go = go
	box.add_child(go)

func _overlay_control(fn: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(fn)
	add_child(c)
	return c

func _glass(b: Button, radius: int = 18) -> void:
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.03, 0.03, 0.55 if st != "pressed" else 0.85)
		sb.set_corner_radius_all(radius)
		sb.set_border_width_all(2)
		sb.border_color = Color(ACCENT, 0.85 if st == "pressed" else (0.7 if st == "hover" else 0.5))
		# Look pass: depth (a soft drop shadow, gone when pressed, as if pushed in) and a glow on press.
		sb.shadow_color = Color(0, 0, 0, 0.35) if st != "pressed" else Color(ACCENT, 0.35)
		sb.shadow_size = 6 if st != "pressed" else 10
		sb.shadow_offset = Vector2(0, 3) if st != "pressed" else Vector2.ZERO
		if st == "pressed":
			sb.bg_color = Color(0.25, 0.05, 0.03, 0.85)
		b.add_theme_stylebox_override(st, sb)

## A button as bare text (§19f), readable over the valley.
func _bare(b: Button, col: Color, line := false) -> void:
	HomeKit.bare_button(b, col, line)
	for key in ["font_color", "font_focus_color", "font_hover_color"]:
		b.add_theme_color_override(key, col)
	b.add_theme_color_override("font_disabled_color", Color(0.75, 0.75, 0.8, 0.5))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 7)

func _find_button(n: Node, text: String) -> Button:
	for ch in n.get_children():
		if ch is Button and ch.text == text:
			return ch
		var f := _find_button(ch, text)
		if f:
			return f
	return null

## Hold button and zoom slider sit on the right (left-handed: on the left), inside the safe area.
const CARD_W := 330.0
const CARD_H := 104.0

func _layout_controls() -> void:
	var s := size
	var safe := 24.0
	var left: bool = prefs.get("left", false)
	var bw := 128.0
	var bh := 112.0
	# Bottom corner: the status card (health, heart, rounds); FIRE above it, HOLD and TAG beside FIRE.
	var card_top := s.y - CARD_H - 16.0
	var fw := 150.0
	var fh := 120.0
	fire_btn.size = Vector2(fw, fh)
	fire_btn.position = Vector2((safe + 8.0) if left else (s.x - fw - safe - 8.0), card_top - fh - 12.0)
	# Owner 2026-11-29: HOLD BREATH on the other side, above the radar, so one thumb
	# holds the breath while the other fires (left-handed swaps the sides).
	var radar_top := s.y - 46.0 - RADAR_R * 2.0 - 10.0
	hold_btn.size = Vector2(fw, fh)
	hold_btn.position = Vector2((s.x - fw - safe - 8.0) if left else (safe + 8.0), radar_top - fh - 14.0)
	tag_btn.size = Vector2(bw, 58)
	tag_btn.position = Vector2((fire_btn.position.x + fw + 12.0) if left else (fire_btn.position.x - bw - 12.0), card_top - 58.0 - 12.0)
	var top := 130.0
	var bottom := fire_btn.position.y - 40.0
	zoom_slider.size = Vector2(56, clampf(bottom - top, 100.0, 320.0))
	# the hint stays between HOLD and FIRE
	var half := clampf(s.x * 0.5 - fw - safe - 24.0, 140.0, 420.0)
	hint.offset_left = -half
	hint.offset_right = half
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	zoom_slider.position = Vector2((safe + 36.0) if left else (s.x - 56.0 - safe - 44.0), top)

func _scope_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec2 center = vec2(640.0, 360.0);
uniform float radius = 300.0;
uniform float amount = 1.0;
uniform vec3 tint = vec3(0.0);
uniform float nv = 0.0;
uniform float time = 0.0;
uniform vec2 eye = vec2(0.0);
uniform float kick = 0.0;
void fragment() {
	vec2 p = UV * size;
	float d = length(p - center);
	float outside = smoothstep(radius - 1.5, radius + 1.5, d);
	float vig = smoothstep(radius * 0.5, radius, d) * 0.6;
	float rim = smoothstep(radius - 16.0, radius - 2.0, d) * (1.0 - outside);
	float grain = fract(sin(dot(p + time, vec2(12.9898, 78.233))) * 43758.5453);
	// The eye off-centre behind the glass: a dark crescent on the far side.
	float de = length(p - (center + eye));
	float cres = smoothstep(radius * 0.84, radius * 0.99, de) * (1.0 - outside) * 0.92;
	// A thin coloured fringe just inside the tube, as real glass gives.
	float fringe = smoothstep(radius - 7.0, radius - 4.5, d) * (1.0 - smoothstep(radius - 4.5, radius - 2.0, d));
	vec3 col = mix(vec3(0.0), vec3(0.03, 0.08, 0.12), rim);
	col = mix(col, vec3(0.55, 0.12, 0.25), fringe * 0.7);
	float a = max(outside, max(max(vig, rim * 0.8), max(cres, fringe * 0.5)));
	a = max(a, kick * 0.35 * (1.0 - outside));
	vec4 nvc = vec4(0.1, 0.5, 0.15, 0.10 + 0.06 * grain) * nv * (1.0 - outside);
	// Look pass: a faint sky reflection on the glass, upper left, as a real lens shows.
	float gl = (1.0 - smoothstep(0.0, radius * 0.5, length(p - center - vec2(-0.34, -0.4) * radius))) * 0.07 * (1.0 - outside) * (1.0 - nv);
	col = mix(col, vec3(0.85, 0.92, 1.0), gl / max(a + gl, 0.001));
	a = max(a, gl);
	COLOR = vec4(mix(col, nvc.rgb, nvc.a), max(a, nvc.a)) * vec4(1.0, 1.0, 1.0, amount);
}
"""
	return sh

## The screen grade: a soft vignette, a gentle colour grade for the hour (warm
## dawn / dusk, cool night, cold fog), film grain, and the warm bloom of the
## muzzle flash or the white pop of a hit. Under the rifle, scope and HUD.
func _grade_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec4 grade = vec4(0.0, 0.0, 0.0, 0.0);
uniform float vig = 0.45;
uniform float contrast = 1.12;
uniform float sat = 1.1;
uniform float muzzle = 0.0;
uniform vec2 muzzle_at = vec2(640.0, 500.0);
uniform float hit = 0.0;
uniform float grain = 0.025;
uniform float nv = 0.0;          // the night scope: 0 off, else how much it amplifies
uniform float shimmer = 0.0;     // hot air over the ground
uniform float glass = 0.0;       // through the scope: its radius (0 = the naked eye)
uniform vec3 glare_at = vec3(0.0);        // a searchlight in your eyes: where, how strongly
uniform float time = 0.0;
void fragment() {
	vec2 p = UV * size;
	vec2 uv = SCREEN_UV;
	vec2 off = p - size * 0.5;
	float rim = glass > 0.0 ? dot(off, off) / (glass * glass) : 0.0;
	if (rim > 1.04) {                  // black tube round the glass: no work there, more than half the picture
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
	if (shimmer > 0.0) {
		float a = 1.1 * sin(p.y * 0.13 + time * 5.0 + 2.0 * sin(p.x * 0.021 + time * 1.3));
		uv.x += a * shimmer / size.x;
		uv.y += 0.5 * a * shimmer / size.y;
	}
	vec3 c = texture(screen_tex, uv).rgb;
	if (rim > 0.40) {                  // colours part towards the rim, as in real glass
		vec2 push = off / size * 0.0075 * smoothstep(0.40, 1.0, rim);
		c.r = texture(screen_tex, uv + push).r;
		c.b = texture(screen_tex, uv - push).b;
	}
	// Contrast around mid-grey, then saturation: the flat painted valley gains depth.
	if (nv > 0.0) {
		float g = 1.0 - exp(-dot(c, vec3(0.35, 0.45, 0.2)) * nv);
		c = mix(vec3(0.02, 0.10, 0.04), vec3(0.55, 1.0, 0.50), g * g * 0.35 + g * 0.65);
	}
	c = (c - 0.5) * contrast + 0.5;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	// The hour's colour: shadows take it more than highlights (a split tone).
	c = mix(c, c * (grade.rgb * 1.6 + 0.2), grade.a * (1.0 - l * 0.6));
	vec2 q = (UV - 0.5) * vec2(size.x / size.y, 1.0);
	float v = smoothstep(0.4, 1.0, length(q)) * vig;
	c *= 1.0 - v;
	if (muzzle > 0.0)
		c += vec3(1.0, 0.7, 0.35) * muzzle * exp(-length(p - muzzle_at) / (size.y * 0.35)) * 0.9;
	if (glare_at.z > 0.0)
		c += vec3(0.86, 0.93, 1.0) * glare_at.z * (0.30 + 1.3 * exp(-length(p - glare_at.xy) / (size.y * 0.30)));
	c = mix(c, vec3(1.0), hit * 0.1);
	float n = fract(sin(dot(p + fract(time) * 97.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	c += n * grain;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
	}
}
"""
	return sh

## The hour's grade: a colour laid thinly over the valley.
func _grade_color() -> Color:
	if skin == "voodoo":
		return Color(0.35, 0.0, 0.45, 0.10)
	var c := Color(0, 0, 0, 0)
	match str(engine.tod):
		"dawn":
			c = Color(1.0, 0.55, 0.45, 0.08)
		"dusk":
			c = Color(1.0, 0.45, 0.2, 0.10)
		"night":
			c = Color(0.05, 0.1, 0.3, 0.14)
		_:
			c = Color(1.0, 0.92, 0.75, 0.04)
	match str(pal.get("wx", "")):
		"fog", "snow":
			c = c.lerp(Color(0.75, 0.82, 0.9, 0.08), 0.6)
		"rain", "storm":
			c = c.lerp(Color(0.2, 0.28, 0.35, 0.12), 0.6)
		"dust":
			c = c.lerp(Color(0.9, 0.65, 0.35, 0.10), 0.6)
	return c

## A soft round glow (white centre fading out), made once: effects draw it with
## draw_texture_rect, which costs far less than stacked draw_circle calls.
func _soft_tex() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_soft = t
	return _soft

func _soft_dot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(_soft_tex(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

# ---------- the world ----------

func _clear_world() -> void:
	for ch in world.get_children():
		ch.queue_free()
	layers_live.clear()
	effects.clear()
	tracers.clear()
	floating.clear()

## `tinted`: the layer takes the hour's light (pal.tint, dark blue at night); the
## sky, lights, flames and rays don't.
func _layer(z: int, fn: Callable, live: bool, tinted: bool = true) -> Layer:
	var l := Layer.new()
	l.fn = fn
	l.live = live
	l.z_index = z
	if tinted:
		l.modulate = pal.get("tint", Color.WHITE)
	world.add_child(l)
	if live:
		layers_live.append(l)
	return l

## A new place (or another skin): its colours now, the 3D world two frames later, when the cover is up.
func _build_world() -> void:
	_clear_world()
	pal = Scenery.palette(engine.loc, skin, engine.tod, engine.wx)
	_layer(3600, _draw_world_fx_top, true, false)
	_reset_precip()
	_update_rain_loop()
	view.chase_over()
	if not playing and _landing_art() != null:
		return                          # the Landing shows its own picture: nothing to build yet
	_load_step = 4
	cover.visible = true
	cover.modulate.a = 1.0
	brief_go.disabled = true

func _step_loading() -> void:
	if _load_step == 3 and warm.first(func() -> void: pass):
		return                          # is this a first start? A moment
	if _load_step == 2 and warm.busy:
		return                          # a first start: its shaders are being made
	if _load_step == 2 and not view.ready_step():
		return                          # its shadows are being drawn: a few frames more
	_load_step -= 1
	if _load_step == 2:
		var q := _gfx()
		var fresh: bool = view.build(engine, pal, skin, q)
		view.sync(0.0)
		rifle_vp.make(view, progress.kit)
		lip_vp.make(view)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		if q > 0:
			Warm.smooth(vp)
		if fresh or warm.pending():
			rifle_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			lip_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			warm.take(view, [], [rifle_vp, lip_vp])
		else:
			Warm.hold = false
		_apply_camera()
	elif _load_step == 0:
		brief_go.disabled = false

## The driver has everything: the two small pictures can be drawn too.
func _on_warm() -> void:
	rifle_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	lip_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## First start only (warm_start.gd): the place PLAY would go to, built behind the menu.
func _ahead_steps() -> Array:
	var e = E.new()
	e.reset("contract", level, mini(int(progress.reached), E.CONTRACTS.size() - 1))
	return [view.build.bind(e, Scenery.palette(e.loc, skin, e.tod, e.wx), skin, _gfx()), func() -> void: view.sync(0.0)]

## How finely the world is drawn: 0 low, 1 middle, 2 high. Options: Auto goes by the graphics chip.
func _gfx() -> int:
	var g := int(prefs.get("gfx", 0))
	return View.best_quality() if g <= 0 else clampi(g - 1, 0, 2)

func _pick_gfx(i: int) -> void:
	_pick_pref(i, "gfx")
	if playing:
		_build_world()

## The picture point `up` metres over the foot of a drum, dish, generator, lookout or truck.
func _prop_at(id: int, up: float) -> Vector2:
	var pr := _prop(id)
	var foot: Vector2 = engine.truck_pos(pr) if pr.kind == "truck" else Vector2(float(pr.x), engine.y_of(pr, float(pr.x)))
	return foot - Vector2(0, up * E.upm(float(pr.d)))

func _prop(id: int) -> Dictionary:
	for pr in engine.props:
		if int(pr.id) == id:
			return pr
	return {"id": id, "kind": "drum", "x": 0.0, "d": 100.0, "h": 0.0, "alive": false}

func _live_tg(tg: Dictionary) -> bool:
	return tg.state != "down" and tg.state != "gone"

# ---------- every frame ----------

## Runs even while the tree is paused (Landing, pause menu): the valley stays alive.
func _tick_always(delta: float) -> void:
	anim_t += delta
	muzzle_t = maxf(0.0, muzzle_t - delta * 7.0)
	hit_t = maxf(0.0, hit_t - delta * 2.2)
	banner_age += delta
	birds_scatter = maxf(0.0, birds_scatter - delta * 0.08) if birds_scatter < 0.98 else birds_scatter - delta * 0.02
	if pal.get("wx", "") == "storm":
		flash_t -= delta
		if flash_t <= 0.0:
			flash = 1.0
			flash_t = randf_range(4.0, 10.0) if randf() > 0.3 else 0.22      # often it strikes twice
			bolt = Vector2(randf_range(150.0, 2250.0), randf()) if randf() < 0.75 else Vector2.ZERO
			view.bolt(bolt)
			#   if playing and not get_tree().paused:
			#   	SoundLib.play(self, "scifi/low_frequency_explosion", -16.0, "game", 0.5)
			# (2026-12-30) only the thunder that covers a shot is heard: _noise_sounds()
		flash = maxf(0.0, flash - delta * 3.0)
	if home and home.is_home_visible():
		# The Landing: a slow pan across the valley at the naked eye.
		zoom = 1.0
		zoom_target = 1.0
		cam = Vector2(E.W * 0.5 + sin(anim_t * 0.05) * 260.0, E.H * 0.58)
		_apply_camera()
		if is_instance_valid(_landing_logo):
			_landing_logo.queue_redraw()
	if playing and not briefing and not lamp_told and engine.lit_up():
		lamp_told = true
		_hint(tr("The searchlight is on you: hold your fire, or shoot it out."), 4.5)
	_step_precip(delta)
	for q in dirt.duplicate():
		q.t += delta
		q.v.y += (900.0 if q.hard else 40.0) * delta
		q.p += q.v * delta
		if q.t >= q.life:
			dirt.erase(q)
	for sm in smoke.duplicate():
		sm.t += delta
		if sm.t > 1.6:
			smoke.erase(sm)
	for l in layers_live:
		if is_instance_valid(l):
			l.queue_redraw()
	if _load_step > 0:
		_step_loading()
	elif cover.visible:
		cover.modulate.a = move_toward(cover.modulate.a, 0.0, delta * 3.0)
		cover.visible = cover.modulate.a > 0.0
	if noise and (not playing or briefing or coaching or get_tree().paused or (home and home.is_home_visible())):
		noise.hush()
	# Behind the Landing's picture nobody sees the world: it rests.
	var seen: bool = _load_step < 3 and not warm.hidden() and view.engine != null and not (home and home.is_home_visible() and _landing_art() != null)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED
	if seen:
		vp.scaling_3d_scale = view.fine(Vector2(vp.size))
		view.tick(delta * _pace if not get_tree().paused else minf(delta, 0.05), flash)
	precip_layer.queue_redraw()

func _process(delta: float) -> void:
	if not playing:
		_apply_camera()
		_draw_overlays()
		return
	if _load_step > 0:
		_apply_camera()
		_draw_overlays()
		return
	if coaching:
		coach.queue_redraw()
		_apply_camera()
		_draw_overlays()
		return
	if briefing:
		# The contract waits under the briefing card; the camera drifts over the valley.
		cam = Vector2(E.W * 0.5 + sin(anim_t * 0.08) * 200.0, E.H * 0.6)
		_apply_camera()
		_draw_overlays()
		return
	if not bcam.is_empty():
		_step_bullet_cam(delta)
		return
	engine.step(delta)
	_handle_events()
	view.sync(delta)
	_body_sounds()
	_noise_sounds()
	_pad_aim(delta)
	zoom = lerpf(zoom, zoom_target, minf(1.0, delta * 12.0))
	recoil = move_toward(recoil, 0.0, delta * 9.0)
	shake = maxf(0.0, shake - delta * 4.0)
	spotter_t = maxf(0.0, spotter_t - delta)
	hint_t = maxf(0.0, hint_t - delta)
	hurt_t = maxf(0.0, hurt_t - delta * 1.5)
	banner_t = maxf(0.0, banner_t - delta)
	hint.modulate.a = clampf(hint_t, 0.0, 1.0)
	hint.visible = bcam.is_empty() and not briefing
	_step_effects(delta)
	_apply_camera()
	_draw_overlays()
	if tutorial and tut_fired and bcam.is_empty() and (not engine.over or effects.is_empty()):
		tut_fired = false
		_coach_show(_tut_steps().size() - 1)
	if engine.over and not result_shown and effects.is_empty() and bcam.is_empty() and not tutorial:
		_show_result()

## Bullet cam: the world slows down while the camera flies behind the bullet; it
## stays for the hit a moment, then hands back.
func _step_bullet_cam(delta: float) -> void:
	hint.visible = false
	if bcam.hold < 0.0:
		_pace = bcam.slow
		bcam.t += delta * _pace
		if bcam.t >= bcam.tof:
			bcam.hold = 1.5
	else:
		_pace = 0.35
		bcam.hold -= delta
		bcam.after += delta
	engine.step(delta * _pace)
	_handle_events()
	view.sync(delta * _pace)
	_step_effects(delta * _pace)
	if bcam.hold <= 0.0 and bcam.after > 0.0:
		_end_bullet_cam()
		if engine.over and not result_shown:
			_show_result()
		return
	recoil = 0.0
	shake = 0.0
	_apply_camera()
	_draw_overlays()

func _end_bullet_cam() -> void:
	if bcam.is_empty():
		return
	cam = bcam.cam0
	zoom = bcam.z0
	zoom_target = bcam.z0
	bcam = {}
	_pace = 1.0
	view.chase_over()
	_apply_camera()

func _draw_overlays() -> void:
	var scoped := zoom >= ZOOM_SCOPE and bcam.is_empty()
	scope_rect.visible = scoped and playing
	if scope_rect.visible:
		var s := size
		scope_mat.set_shader_parameter("size", s)
		scope_mat.set_shader_parameter("center", _scope_center())
		scope_mat.set_shader_parameter("radius", _scope_radius())
		scope_mat.set_shader_parameter("amount", clampf((zoom - ZOOM_SCOPE) / 0.4 + 0.3, 0.0, 1.0))
		scope_mat.set_shader_parameter("nv", 1.0 if pal.get("night", false) and skin == "classic" else 0.0)
		scope_mat.set_shader_parameter("time", anim_t)
		var eye: Vector2 = -engine.sway_mils() * E.MIL * _scale() * 0.45 + Vector2(0, recoil * 40.0)
		var rr := _scope_radius()
		if eye.length() > rr * 0.14:
			eye = eye.normalized() * rr * 0.14
		scope_mat.set_shader_parameter("eye", eye)
		scope_mat.set_shader_parameter("kick", recoil)
	grade_mat.set_shader_parameter("nv", _night_scope(scoped))
	# Heat, except on snow: there a dark figure stands out by itself.
	view.warm = 0.0 if engine.loc == "alpine" or _night_scope(scoped) <= 0.0 else (1.6 / 1.7 if engine.wx in ["dust", "fog"] else 0.75 / 4.2)
	var s2 := size if size.x > 0.0 else Vector2(1280, 720)
	grade_mat.set_shader_parameter("size", s2)
	grade_mat.set_shader_parameter("grade", _grade_color() * Color(1, 1, 1, 0.4))   # the 3D light has the hour in it already
	# Through the scope the tube already darkens the edges: a lighter vignette there.
	grade_mat.set_shader_parameter("vig", 0.15 if scoped else (0.42 if playing else 0.3))
	grade_mat.set_shader_parameter("contrast", 1.05 if skin == "classic" else 1.03)
	grade_mat.set_shader_parameter("sat", 1.06 if skin == "classic" else 1.0)
	grade_mat.set_shader_parameter("muzzle", muzzle_t * (0.55 if scoped else 1.0))
	grade_mat.set_shader_parameter("muzzle_at", Vector2(s2.x * 0.5, s2.y * 0.5 + _scope_radius()) if scoped else _muzzle_screen())
	grade_mat.set_shader_parameter("hit", hit_t * 0.6 if hit_head else hit_t * 0.3)
	grade_mat.set_shader_parameter("time", anim_t)
	grade_mat.set_shader_parameter("shimmer", 0.0 if skin == "voodoo" or not (engine.loc in ["desert", "canyon"] and engine.tod == "day") else (1.5 if scoped else 0.7))
	grade_mat.set_shader_parameter("glass", _scope_radius() if scoped else 0.0)
	view.tube(Vector2.ONE * _scope_radius() * 2.0 / size if scoped else Vector2.ZERO)
	var blind: float = view.fx.on_hide if view.fx != null and playing and not briefing else 0.0
	var eye_at := _world_to_screen(_search_pos()) if blind > 0.0 else Vector2.ZERO
	grade_mat.set_shader_parameter("glare_at", Vector3(eye_at.x, eye_at.y, blind * 0.5))
	if not zoom_slider.has_focus() and absf(zoom_slider.value - zoom_target) > 0.01:
		zoom_slider.set_value_no_signal(zoom_target)
	for c in [hold_btn, zoom_slider, pause_btn, fire_btn, tag_btn]:
		c.visible = playing and not engine.over and not briefing and bcam.is_empty()
	help_btn.modulate.a = 1.0 if bcam.is_empty() and not briefing else 0.0
	lip_layer.queue_redraw()
	rifle_layer.queue_redraw()
	reticle.queue_redraw()
	hud.queue_redraw()

## Through the scope at night the picture turns night-vision green: how much the tube amplifies (0 = not at all).
func _night_scope(scoped: bool) -> float:
	if pal.get("night", false) and skin == "classic" and scoped and playing:
		# A tube turns itself down when something bright goes off before it.
		return (1.7 if engine.wx in ["dust", "fog"] else (2.3 if engine.loc == "alpine" else 4.2)) * (1.0 - 0.72 * (view.fx.glare if view.fx != null else 0.0))
	return 0.0

func _search_pos() -> Vector2:
	for pr in engine.props:
		if pr.kind == "search":
			return Vector2(float(pr.x), engine.y_of(pr, float(pr.x)))
	return Vector2(E.W * 0.5, E.H * 0.5)

func _scope_center() -> Vector2:
	return size * 0.5

func _scope_radius() -> float:
	return minf(size.y * 0.47, size.x * 0.4)

func _base_scale() -> float:
	var s := size if size.x > 0.0 else Vector2(1280, 720)
	return maxf(s.x / E.W, s.y / E.H)

func _scale() -> float:
	return _base_scale() * zoom

## Where the reticle points in the world now: the camera, the breathing sway, the kick.
func _aim_world() -> Vector2:
	var a := cam
	if zoom >= ZOOM_SCOPE and playing and bcam.is_empty() and not briefing:
		a += engine.sway_mils() * E.MIL
	a += Vector2(0.0, -recoil * 6.0 * E.MIL)
	if shake > 0.0:
		a += Vector2(sin(anim_t * 60.0), cos(anim_t * 53.0)) * shake * 2.0 * E.MIL
	return a

func _apply_camera() -> void:
	var s := size if size.x > 0.0 else Vector2(1280, 720)
	var sc := _scale()
	# Owner 2026-12-30: "you can barely turn the camera". It was held so the screen never left the old flat picture; the 3D
	# world goes on well past it, so now the middle of the view may go anywhere in it, zoomed or not.
	cam.x = clampf(cam.x, -LOOK_SIDE, E.W + LOOK_SIDE)
	cam.y = clampf(cam.y, LOOK_UP, LOOK_DOWN)
	if not bcam.is_empty():
		world.scale = Vector2.ONE       # what is still written in the air stands in the middle of the picture
		world.position = Vector2.ZERO
		view.chase(clampf(float(bcam.t) / float(bcam.tof), 0.0, 1.0), bcam.at, bcam.after)
		return
	var c := _aim_world()
	world.scale = Vector2(sc, sc)
	world.position = s * 0.5 - c * sc
	view.aim(c, sc, s)

func _world_to_screen(p: Vector2) -> Vector2:
	return world.position + p * world.scale.x

# ---------- events from the engine ----------

func _handle_events() -> void:
	for ev in engine.events:
		match str(ev.e):
			"down":
				var tg := _target(int(ev.id))
				var u := E.upm(float(ev.d))
				var p: Vector2 = engine.target_pos(tg) + Vector2(0, -(1.65 if ev.head else 1.2) * u) if not tg.is_empty() else Vector2(float(ev.x), engine.foot_y(float(ev.x), float(ev.d)))
				_add_effect("mist" if int(prefs.get("effect", 0)) == 0 and not ev.get("civ", false) else "dust", p, float(ev.d), 1.4)
				if not ev.get("civ", false):
					hit_t = 1.0
					hit_head = bool(ev.head)
					# one card at the side, never two texts on top of each other (owner 2026-12-30)
					var bonus := 0
					if tagged.has(int(ev.id)):
						bonus = int(int(ev.points) * 0.25)
						engine.score += bonus
					var head: String = tr("Officer down!") if ev.primary else (tr("HEADSHOT") if ev.head else tr("Target down"))
					var who: String = tr(_tag_kind(tg)) if not tg.is_empty() else ""
					if ev.primary and ev.head:
						who += "  ·  " + tr("HEADSHOT")
					_feed(head, who, float(ev.d), int(ev.points) + bonus, tr("Tagged +%d") % bonus if bonus > 0 else "",
						Color(1.0, 0.8, 0.25) if ev.head or ev.primary else Color(1.0, 0.45, 0.35))
				SoundLib.play(self, "impact/soft_heavy", -12.0 if float(ev.d) < 400.0 else -18.0)
				if ev.primary:
					_banner(tr("Officer down!"))
				tagged.erase(int(ev.id))
				_vibrate(30)
			"bonus":
				var p := _prop_at(int(ev.id), 0.6)
				_add_effect("mist" if int(prefs.get("effect", 0)) == 0 else "dust", p, float(ev.d), 1.2)
				_feed(tr("BONUS"), tr("Lookout"), float(ev.d), int(ev.points))
				_banner(tr("Bonus: the far lookout!"))
				tagged.erase(int(ev.id))
			"gen":
				var pr := _prop(int(ev.id))
				_add_effect("spark", _prop_at(int(ev.id), 0.6), float(pr.d), 0.8)
				SoundLib.play(self, "impact/metal_heavy", -10.0)
				_feed(tr("Destroyed"), tr("Generator"), float(pr.d), int(ev.get("points", 0)))
				_banner(tr("Generator down: no more cover from it"))
				tagged.erase(int(ev.id))
			"search":
				var p := _prop_at(int(ev.id), 0.0)
				_add_effect("spark", p, float(ev.d), 1.0)
				_feed(tr("Destroyed"), tr("Searchlight"), float(ev.d), int(ev.points))
				SoundLib.play(self, "impact/glass_light", -6.0)
				_banner(tr("Searchlight out: they fire into the dark"))
				tagged.erase(int(ev.id))
			"glint":
				tagged[int(ev.id)] = true        # his mark shows where the light comes from
				_banner(tr("Marksman!"))
				_hint(tr("A lens glints: a marksman takes aim at you. Hit him, or put a bullet close by."), 3.2)
				SoundLib.play(self, "rpg/metal_click", -6.0)
			"incoming":
				if view.people.has(int(ev.id)):
					view.fx.incoming(view.people[int(ev.id)].muzzle(), bool(ev.hit))
				if not ev.hit:
					_kick_up(randf_range(0.12, 0.88) * size.x, 1.0)
				if ev.hit:
					hurt_t = 1.0
					shake = 0.8
					_hint(tr("You're hit! Take them down or let the alarm drop."), 2.0)
					SoundLib.play(self, "impact/soft_heavy", -6.0)
					_vibrate(80)
				else:
					shake = maxf(shake, 0.3)
					_hint(tr("Rounds incoming!"), 1.5)
			"civilian":
				_banner(tr("You hit a civilian. Contract over."))
			"truck":
				_banner(tr("A truck is on the move!"))
			"truck_escape":
				_banner(tr("A truck got away"))
			"cab":
				var p := _prop_at(int(ev.id), 2.0)
				_add_effect("spark", p, float(ev.d), 0.8)
				_feed(tr("DRIVER"), tr("Vehicle"), float(ev.d), int(ev.points))
				SoundLib.play(self, "impact/glass_light", -8.0)
				_banner(tr("Truck stopped!"))
			"siren":
				var p := _prop_at(int(ev.id), 3.8)
				_add_effect("spark", p, float(ev.d), 1.0)
				SoundLib.play(self, "impact/metal_heavy", -10.0)
				_feed(tr("Destroyed"), tr("Siren"), float(ev.d), int(ev.points))
				_banner(tr("Siren silenced"))
				tagged.erase(int(ev.id))
			"boom":
				tagged.erase(int(ev.id))
				var what := _prop(int(ev.id))
				if str(what.get("kind", "")) in ["drum", "car"]:
					_feed(tr("Explosion"), tr(_tag_kind(what)), float(ev.d), 60 if what.kind == "car" else 40, "", Color(1.0, 0.65, 0.2))
				var p := _prop_at(int(ev.id), 0.6)
				_add_effect("boom", p, float(ev.d), 2.2)
				get_tree().create_timer(float(ev.d) / 343.0, false).timeout.connect(_boom_sound)
				birds_scatter = 1.0
				view.fx.scare()
			"dish":
				var pr := _prop(int(ev.id))
				_add_effect("spark", _prop_at(int(ev.id), 0.6), float(pr.d), 0.8)
				SoundLib.play(self, "impact/metal_heavy", -10.0)
				_banner(tr("Dish down: the alarm is quiet for 20 seconds"))
			"flee":
				if ev.primary:
					_banner(tr("The officer is running for it!"))
			"escape":
				if engine.mode == "survival":
					_banner(tr("One got through (%d / 3)") % engine.escapes)
				elif ev.primary:
					_banner(tr("The officer got away"))
	engine.events.clear()

func _target(id: int) -> Dictionary:
	for tg in engine.targets:
		if int(tg.id) == id:
			return tg
	return {}

func _boom_sound() -> void:
	SoundLib.play(self, "scifi/explosion_crunch", -6.0)

## A card at the side of the screen: what was done, to whom, how far, for how much (owner 2026-12-30).
func _feed(head: String, detail: String, d: float, pts: int, extra: String = "", col: Color = Color(1.0, 0.8, 0.25)) -> void:
	feed.push_front({"head": head, "detail": (detail + "  ·  " if detail != "" else "") + "%d m" % int(round(d)), "pts": "+%d" % pts, "extra": extra, "col": col, "t": 0.0})
	while feed.size() > 4:
		feed.pop_back()

func _banner(text: String) -> void:
	banner = text
	banner_t = 2.6
	banner_age = 0.0

func _hint(text: String, secs: float = 3.5) -> void:
	hint.text = text
	hint_t = secs

func _float_text(text: String, p: Vector2) -> void:
	floating.append({"text": text, "p": p, "t": 0.0})

# ---------- effects (world space) ----------

## What a hit looks like: view.effect() throws it in 3D; the list only remembers how long it takes.
func _add_effect(kind: String, p: Vector2, d: float, life: float) -> void:
	view.effect(kind, View.at(p.x, p.y, d) + Vector3(0, 0, 0.4))
	effects.append({"k": kind, "p": p, "d": d, "t": 0.0, "life": life})

func _step_effects(delta: float) -> void:
	for fx in effects.duplicate():
		fx.t += delta
		if fx.t >= fx.life:
			effects.erase(fx)
	for tr_ in tracers.duplicate():
		tr_.t += delta
		if tr_.t >= tr_.tof:
			tracers.erase(tr_)
	for f in floating.duplicate():
		f.t += delta
		if f.t > 1.6:
			floating.erase(f)
	for f in feed.duplicate():
		f.t += delta
		if f.t > FEED_S:
			feed.erase(f)

## Bullet traces and the floating score text, over everything in the world.
func _draw_world_fx_top(ci: CanvasItem) -> void:
	for tr_ in (tracers if bcam.is_empty() else []):
		var f: float = tr_.t / tr_.tof
		if f < 0.15:
			continue
		var a: Vector2 = tr_.from
		var b: Vector2 = tr_.to
		var p := a.lerp(b, f) + Vector2(0, -sin(f * PI) * a.distance_to(b) * 0.04)
		var q := a.lerp(b, maxf(0.0, f - 0.12)) + Vector2(0, -sin(maxf(0.0, f - 0.12) * PI) * a.distance_to(b) * 0.04)
		var w := 2.0 / world.scale.x
		ci.draw_line(q, p, Color(1.0, 0.95, 0.8, 0.35), w * 2.0)
		ci.draw_circle(p, w * 1.5, Color(1.0, 0.95, 0.85, 0.8))
	var font := ThemeDB.fallback_font
	for f in floating:
		var pop := 1.0 + 0.5 * maxf(0.0, 1.0 - float(f.t) / 0.18)  # look pass: pops in, then settles
		var fs := int(maxf(6.0, 22.0 * pop / world.scale.x))
		var p: Vector2 = (f.p if bcam.is_empty() else size * Vector2(0.5, 0.3)) + Vector2(0, -(1.0 - exp(-float(f.t) * 3.0)) * 34.0 / world.scale.x)
		var c := Color(1.0, 0.85, 0.3, clampf(1.6 - f.t, 0.0, 1.0))
		ci.draw_string_outline(font, p - Vector2(fs * 2.0, 0), str(f.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, fs / 5), Color(0, 0, 0, c.a))
		ci.draw_string(font, p - Vector2(fs * 2.0, 0), str(f.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

# ---------- precipitation (screen space) ----------

func _reset_precip() -> void:
	precip.clear()
	var n := 0
	match str(pal.get("wx", "")):
		"snow":
			n = 190
		"rain":
			n = 240
		"storm":
			n = 340
		"dust":
			n = 84
		"clear", "":
			n = 28  # look pass: ambient motes (pollen in the light, fireflies in the jungle night)
	for i in n:
		precip.append(Vector3(randf() * 1600.0, randf() * 900.0, randf_range(0.5, 1.0)))

func _step_precip(delta: float) -> void:
	var s := size
	var wx: String = pal.get("wx", "")
	for i in precip.size():
		var p: Vector3 = precip[i]
		match wx:
			"snow":
				p.x += (engine.wind * 18.0 + sin(anim_t + i) * 10.0) * delta * p.z
				p.y += 40.0 * delta * p.z
			"rain", "storm":
				p.x += engine.wind * (40.0 if wx == "rain" else 70.0) * delta
				p.y += 900.0 * delta * p.z
			"dust":
				p.x += (engine.wind * 30.0 + 12.0) * delta * p.z
				p.y += sin(anim_t * 0.7 + i) * 6.0 * delta
			"clear", "":
				p.x += (engine.wind * 6.0 + sin(anim_t * 0.4 + i * 1.3) * 8.0) * delta * p.z
				p.y += sin(anim_t * 0.5 + i * 2.1) * 7.0 * delta - 2.0 * delta
		if p.y > s.y + 10.0:
			p.y = -10.0
			p.x = randf() * s.x
		if p.x > s.x + 10.0:
			p.x = -10.0
		elif p.x < -10.0:
			p.x = s.x + 10.0
		precip[i] = p

## Earth, snow or chips of concrete thrown up before your face: a bullet that fell short, or your own muzzle's breath.
func _kick_up(x: float, k: float) -> void:
	var g0: Dictionary = View.Look.GROUND[engine.loc]
	var c: Color = g0.get("cover", g0.g2) if engine.loc in ["alpine", "desert", "canyon"] else g0.dirt
	c = Color(c.r, c.g, c.b) * view.fx_air()
	if skin == "voodoo":
		c = Color("ff2bd6")
	var y := size.y + 6.0
	for i in int(8 * k) + 2:
		dirt.append({"p": Vector2(x + randf_range(-50, 50), y), "v": Vector2(randf_range(-60, 60) + engine.wind * 14.0, randf_range(-190, -60) * k), "r": randf_range(26, 60), "t": 0.0, "life": randf_range(0.6, 1.3), "c": Color(c, 0.40 * k + 0.1), "hard": false})
	if k >= 1.0:
		for i in 14:
			dirt.append({"p": Vector2(x + randf_range(-16, 16), y), "v": Vector2(randf_range(-190, 190), randf_range(-620, -240)), "r": randf_range(1.5, 4.5), "t": 0.0, "life": 1.2, "c": Color(c.darkened(0.45), 1.0), "hard": true})

func _draw_precip() -> void:
	var wx: String = pal.get("wx", "")
	var scoped := zoom >= ZOOM_SCOPE and playing
	var a := 0.45 if scoped else 1.0
	var neon: bool = skin == "voodoo"
	var night: bool = pal.get("night", false)
	if wx in ["rain", "storm"]:
		# Two sheets, each in one call: fine ones far off, long ones close by.
		var sheets := [PackedVector2Array(), PackedVector2Array()]
		var slant := Vector2(engine.wind * (0.045 if wx == "rain" else 0.075), 1.0).normalized()
		for i in precip.size():
			var p: Vector3 = precip[i]
			var near := 1 if i % 4 == 0 else 0
			sheets[near].append(Vector2(p.x, p.y))
			sheets[near].append(Vector2(p.x, p.y) + slant * (46.0 if near else 17.0) * p.z)
		var rc := Color(0.75, 0.84, 0.97) if not neon else Color("7dff3a")
		precip_layer.draw_multiline(sheets[0], Color(rc, (0.30 if not night else 0.18) * a), 1.0)
		precip_layer.draw_multiline(sheets[1], Color(rc, (0.20 if not night else 0.13) * a), 2.0)
	else:
		for i in precip.size():
			var p: Vector3 = precip[i]
			var at := Vector2(p.x, p.y)
			match wx:
				"snow":
					var c := Color(1, 1, 1) if not neon else Color("29e6ff")
					if i % 14 == 0 and not scoped:          # a flake right before your eyes
						_soft_dot(precip_layer, at, 13.0 + 9.0 * p.z, Color(c, 0.30 if not night else 0.16))
					else:
						_soft_dot(precip_layer, at, 1.8 + p.z * p.z * 4.6, Color(c, (0.95 if not night else 0.55) * a))
				"dust":
					if i % 7 == 0:
						_soft_dot(precip_layer, at, 150.0 * p.z, Color(0.86, 0.70, 0.46, (0.10 if not night else 0.04) * a))
					else:
						precip_layer.draw_line(at, at + Vector2((engine.wind * 3.0 + 5.0) * p.z, 0.8), Color(0.97, 0.87, 0.66, (0.42 if not night else 0.2) * a), 1.0 + p.z * 0.6)
				"clear", "":
					var tw := 0.5 + 0.5 * sin(anim_t * (1.0 + p.z * 2.0) + p.x * 0.05)
					if night:
						if engine.loc == "jungle" and not neon:
							precip_layer.draw_rect(Rect2(at, Vector2(2.5, 2.5)), Color(0.75, 1.0, 0.35, 0.8 * tw * tw * a))
					else:
						var mc := Color(1.0, 0.95, 0.8, (0.12 + 0.22 * tw) * a) if not neon else Color("ff2bd6", 0.35 * tw * a)
						precip_layer.draw_rect(Rect2(at, Vector2(1.5 + p.z, 1.5 + p.z)), mc)
	_draw_flare(scoped)
	for q in dirt:
		var k: float = q.t / q.life
		if q.hard:
			precip_layer.draw_rect(Rect2(q.p, Vector2(q.r, q.r)), Color(q.c, 1.0 - k))
		else:
			_soft_dot(precip_layer, q.p, q.r * (0.6 + 1.6 * k), Color(q.c, float(q.c.a) * (1.0 - k)))
	if flash > 0.0:
		precip_layer.draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.85, 1.0, flash * 0.18))

## A low sun straight into the glass: its ghosts lie on a line through the middle of the picture.
func _draw_flare(scoped: bool) -> void:
	if skin == "voodoo" or not engine.tod in ["dawn", "dusk"] or not engine.wx in ["clear", "snow", "dust"] or not bcam.is_empty():
		return
	var sp := _world_to_screen(pal.get("sun_pos", Vector2(1200, 200)))
	var mid := size * 0.5
	var off := sp - mid
	var k := clampf(1.25 - off.length() / size.x, 0.0, 1.0) * (1.0 if engine.wx == "clear" else 0.4)
	if k <= 0.0 or sp.y < -60.0 or sp.y > size.y + 60.0 or (scoped and off.length() > _scope_radius() * 1.3):
		return
	_soft_dot(precip_layer, sp, size.y * 0.42, Color(1.0, 0.70, 0.38, 0.20 * k))
	_soft_dot(precip_layer, sp, size.y * 0.10, Color(1.0, 0.90, 0.72, 0.38 * k))
	for q in [[0.45, 0.030, Color(0.6, 0.9, 1.0, 0.10)], [-0.25, 0.055, Color(1.0, 0.65, 0.4, 0.09)], [-0.62, 0.022, Color(0.7, 1.0, 0.7, 0.12)], [-1.05, 0.10, Color(0.8, 0.6, 1.0, 0.06)]]:
		var c: Color = q[2]
		_soft_dot(precip_layer, mid + off * float(q[0]), size.y * float(q[1]) * 1.6, Color(c, c.a * k))

func _update_rain_loop() -> void:
	if is_instance_valid(rain_loop):
		rain_loop.queue_free()
	rain_loop = null
	if pal.get("wx", "") in ["rain", "storm"] and playing:
		rain_loop = SoundLib.loop(self, "weather/thunder_rain", -14.0)

# ---------- the scope, reticle and HUD ----------

func _draw_reticle() -> void:
	if not playing or engine.over or briefing or not bcam.is_empty():
		return
	var c := _scope_center()
	if zoom < ZOOM_SCOPE:
		# Naked eye: a small ring where a tap will look (look pass: four ticks and a shadow so it reads on snow too).
		reticle.draw_arc(c, 11.0, 0, TAU, 24, Color(0, 0, 0, 0.35), 3.5)
		reticle.draw_arc(c, 10.0, 0, TAU, 24, Color(1, 1, 1, 0.6), 1.5)
		var ticks := PackedVector2Array()
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			ticks.append(c + d * 15.0)
			ticks.append(c + d * 21.0)
		reticle.draw_multiline(ticks, Color(1, 1, 1, 0.5), 1.5)
		_draw_hit_marker(c)
		return
	var r := _scope_radius()
	var neon: bool = skin == "voodoo"
	var line := Color(0.02, 0.02, 0.02, 0.95) if not (pal.get("night", false) and skin == "classic") else Color(0.1, 0.3, 0.1, 0.95)
	if neon:
		line = Color("29e6ff")
	var dot: Color = _dot_color() if not neon else Color("ff2bd6")
	var mil := E.MIL * _scale()
	# Thick posts from the edge, thin wires in the middle.
	var inner := minf(r * 0.55, mil * 11.0)
	for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		reticle.draw_line(c + dir * inner, c + dir * r, line, 5.0)
		reticle.draw_line(c + dir * 3.0, c + dir * inner, line, 1.4)
	# Mil dots / hash marks (every 1 mil when there is room, else every 2 or 5).
	var every := 1 if mil >= 7.0 else (2 if mil >= 3.5 else 5)
	var m := every
	while m <= 10:
		var off := mil * m
		if off > inner:
			break
		var big := m % 5 == 0
		var ln := 7.0 if big else 4.0
		for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var p: Vector2 = c + dir * off
			var side := Vector2(dir.y, dir.x)
			reticle.draw_line(p - side * ln, p + side * ln, line, 1.6 if big else 1.2)
		if big and mil * m < inner - 20.0:
			var font := ThemeDB.fallback_font
			reticle.draw_string(font, c + Vector2(10, mil * m + 5), str(m), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, line)
		m += every
	reticle.draw_circle(c, 2.6, dot)
	reticle.draw_circle(c, 5.0, Color(dot, 0.25))
	_draw_hit_marker(c)
	# The steady ring: tightens and turns green as the aim settles.
	var st: float = engine.steady()
	var ring_r := lerpf(34.0, 12.0, st)
	var ring_c := Color(1.0, 0.35, 0.25, 0.55).lerp(Color(0.35, 1.0, 0.45, 0.85), smoothstep(0.55, 0.85, st))
	reticle.draw_arc(c, ring_r, 0, TAU, 40, ring_c, 1.6, true)
	# Spotter help: where to hold for the chosen target.
	if spotter_t > 0.0:
		var tg := _spotter_target()
		if not tg.is_empty():
			var hold := _hold_point(tg)
			var sp := _world_to_screen(hold)
			if sp.distance_to(c) < r:
				var k := 7.0
				reticle.draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -k), sp + Vector2(k, 0), sp + Vector2(0, k), sp + Vector2(-k, 0)]), Color(1.0, 0.15, 0.1, 0.9))
				reticle.draw_arc(sp, k + 4.0, 0, TAU, 20, Color(1, 1, 1, 0.7), 1.2)
	# Bolt cycling: the picture dips and a small label says so.
	if engine.bolt_t > 0.0 or engine.reload_t > 0.0:
		var font := ThemeDB.fallback_font
		var txt := tr("Reloading…") if engine.reload_t > 0.0 else tr("Bolt…")
		reticle.draw_string_outline(font, c + Vector2(-60, r * 0.62), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 18, 4, Color(0, 0, 0, 0.8))
		reticle.draw_string(font, c + Vector2(-60, r * 0.62), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color(1, 0.9, 0.7))

## A hit confirmed: four short strokes snap out around the centre and fade (red for a headshot).
func _draw_hit_marker(c: Vector2) -> void:
	if hit_t <= 0.0:
		return
	var k := hit_t
	var col := Color(1.0, 0.3, 0.25, k) if hit_head else Color(1, 1, 1, k)
	var g := 8.0 + (1.0 - k) * 10.0
	var pts := PackedVector2Array()
	for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var n: Vector2 = d.normalized()
		pts.append(c + n * g)
		pts.append(c + n * (g + 12.0))
	reticle.draw_multiline(pts, Color(0, 0, 0, 0.6 * k), 5.0)
	reticle.draw_multiline(pts, col, 2.5)

func _spotter_target() -> Dictionary:
	var aim := _aim_world()
	if engine.goal == "convoy":
		for pr in engine.props:
			if pr.kind == "truck" and pr.state == "drive" and not pr.get("doomed", false):
				return pr
	var under: Dictionary = engine.target_at(aim)
	if not under.is_empty() and engine._live(under):
		return under
	for tg in engine.targets:
		if tg.primary and engine._live(tg):
			return tg
	var best := {}
	var bd := INF
	for tg in engine.targets:
		if engine._live(tg):
			var dd: float = engine.target_pos(tg).distance_to(aim)
			if dd < bd:
				bd = dd
				best = tg
	return best

## Where to put the reticle so the bullet meets the chest (drop, wind, lead).
func _hold_point(tg: Dictionary) -> Vector2:
	var d: float = tg.d
	if tg.get("kind", "") == "truck":
		var foot: Vector2 = engine.truck_pos(tg, E.tof(d))
		var tank: Rect2 = engine.truck_spots(tg, foot)[0]
		return tank.get_center() - engine.impact_mils(d, d) * E.MIL
	var chest: Vector2 = engine.target_pos(tg, E.tof(d)) + Vector2(0, -1.25 * E.upm(d))
	return chest - engine.impact_mils(d, d) * E.MIL

func _lased_range() -> float:
	return engine.range_at(_aim_world())

func _draw_hud() -> void:
	if not playing or briefing:
		return
	if not bcam.is_empty():
		# Letterbox bars and a quiet label: the bullet cam.
		# Look pass: the bars slide in (eased) with a thin red edge.
		var bin := 1.0 - pow(1.0 - clampf(float(bcam.t) / maxf(0.001, float(bcam.tof)) * 6.0, 0.0, 1.0), 3.0) if bcam.hold < 0.0 else 1.0
		var bar := size.y * 0.1 * bin
		hud.draw_rect(Rect2(0, 0, size.x, bar), Color(0, 0, 0, 0.85))
		hud.draw_rect(Rect2(0, size.y - bar, size.x, bar), Color(0, 0, 0, 0.85))
		hud.draw_line(Vector2(0, bar), Vector2(size.x, bar), Color(ACCENT, 0.5), 1.5)
		hud.draw_line(Vector2(0, size.y - bar), Vector2(size.x, size.y - bar), Color(ACCENT, 0.5), 1.5)
		_text(ThemeDB.fallback_font, Vector2(28, size.y - bar * 0.35), tr("BULLET CAM · tap to skip"), 16, Color(1, 1, 1, 0.6))
		_text_r(ThemeDB.fallback_font, Vector2(size.x - 28, size.y - bar * 0.35), "%d m" % int(bcam.d), 18, Color(1, 0.85, 0.6, 0.9))
		return
	var s := size
	var font := ThemeDB.fallback_font
	var white := Color(1, 1, 1, 0.92)
	var dim := Color(1, 1, 1, 0.6)
	var x0 := 28.0
	var y0 := 30.0
	# Look pass: dark glass cards behind the top-left and top-right readouts.
	var title := _job_title()
	var left_n: int = engine.targets_left()
	var line2 := ((tr("Through: %d / 3") % engine.escapes) if engine.mode == "survival" else _goal_line(left_n)) + "   " + tr("Score %d") % engine.score
	var tw := maxf(maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x), 250.0)
	# no room beside the pause button (large text, long words): the score goes down to the alarm row
	var low_score: bool = engine.mode != "survival" and x0 + tw + 14.0 > s.x * 0.5 - 44.0
	if low_score:
		line2 = _goal_line(left_n)
		tw = maxf(font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 250.0 + font.get_string_size(tr("Score %d") % engine.score, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	_glass_card(Rect2(x0 - 14, y0 - 8, tw + 28, 92 if engine.mode != "survival" else 70))
	_glass_card(Rect2(s.x - 30.0 - 250.0, y0 - 8, 264.0, 70 if level == 0 or zoom < ZOOM_SCOPE else 92))
	# Top left: the job.
	if low_score:
		_text(font, Vector2(x0 + 250, y0 + 67), tr("Score %d") % engine.score, 16, white)
	_text(font, Vector2(x0, y0 + 18), title, 20, white)
	_text(font, Vector2(x0, y0 + 46), line2, 18, dim)
	if engine.limit > 0.0 and engine.mode != "survival":
		var tl: float = engine.time_left()
		var urgent := tl < 15.0
		var clock := "⏱ %d:%02d" % [int(tl) / 60, int(tl) % 60]
		_text_c(font, Vector2(s.x * 0.5, 192 if banner_t <= 0.0 else 236), clock, 30 if urgent else 24, RED if urgent and fmod(anim_t, 0.6) < 0.3 else white)
	# Alarm bar.
	if engine.mode != "survival":
		var bar := Rect2(x0, y0 + 58, 180, 8)
		hud.draw_rect(bar, Color(1, 1, 1, 0.12))
		var fill_c := Color(1.0, 0.75, 0.2).lerp(RED, engine.alarm / 100.0)
		var fw: float = bar.size.x * engine.alarm / 100.0
		if fw > 0.5:
			var hot: bool = engine.alarm >= 70.0
			var pulse: float = (0.5 + 0.5 * sin(anim_t * 8.0)) if hot else 0.0
			_soft_dot(hud, bar.position + Vector2(fw, 4), 10.0 + pulse * 6.0, Color(fill_c, 0.35 + pulse * 0.3))
			hud.draw_rect(Rect2(bar.position, Vector2(fw, bar.size.y)), fill_c)
			hud.draw_rect(Rect2(bar.position, Vector2(fw, 2)), Color(1, 1, 1, 0.3))
		for i in range(1, 4):
			hud.draw_rect(Rect2(bar.position + Vector2(bar.size.x * i / 4.0, 0), Vector2(1, bar.size.y)), Color(0, 0, 0, 0.45))
		_text(font, Vector2(x0 + 190, y0 + 67), tr("ALARM") if engine.dish_quiet_t <= 0.0 else tr("DISH DOWN"), 13, dim)
	# Top right: wind, range, rounds.
	var xr := s.x - 30.0
	var w: float = engine.wind
	var wind_txt: String = tr("Wind %.1f m/s") % absf(w) if level > 0 else tr("Wind: off (Easy)")
	var dir := 1.0 if w >= 0.0 else -1.0
	var len_ := 18.0 + absf(w) * 5.0
	# The arrow sits just left of its label (it used to overlap a long label).
	var arrow_c := Vector2(xr - font.get_string_size(wind_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x - 16.0 - len_ * 0.5 - 8.0, y0 + 14)
	hud.draw_line(arrow_c - Vector2(len_ * 0.5 * dir, 0), arrow_c + Vector2(len_ * 0.5 * dir, 0), white, 3.0)
	hud.draw_colored_polygon(PackedVector2Array([arrow_c + Vector2(len_ * 0.5 * dir + 8 * dir, 0), arrow_c + Vector2(len_ * 0.5 * dir, -6), arrow_c + Vector2(len_ * 0.5 * dir, 6)]), white)
	_text_r(font, Vector2(xr, y0 + 20), wind_txt, 18, white)
	var lr := _lased_range()
	var rng_txt := tr("Range %d m") % int(round(lr)) if lr > 1.0 and zoom >= ZOOM_SCOPE else tr("Range —")
	_text_r(font, Vector2(xr, y0 + 46), rng_txt, 18, white)
	if level == 2 and zoom >= ZOOM_SCOPE and lr > 1.0:
		_text_r(font, Vector2(xr, y0 + 70), tr("Drop %.1f mil") % E.drop_mils(lr), 16, dim)
	elif level == 1 and zoom >= ZOOM_SCOPE and lr > 1.0:
		_text_r(font, Vector2(xr, y0 + 70), tr("Scope set for %d m") % int(round(lr)), 16, dim)
	# Look pass 2: radar (bottom left), status card (bottom right), tags, scope readout.
	_draw_tags()
	_draw_radar()
	_draw_status_card()
	if zoom >= ZOOM_SCOPE:
		_draw_scope_readout()
	if hurt_t > 0.0:
		var hc := Color(0.8, 0.02, 0.0, 0.45 * hurt_t)
		var e := 70.0
		hud.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, e), Vector2(0, e)]), PackedColorArray([hc, hc, Color(hc, 0), Color(hc, 0)]))
		hud.draw_polygon(PackedVector2Array([Vector2(0, s.y), Vector2(s.x, s.y), Vector2(s.x, s.y - e), Vector2(0, s.y - e)]), PackedColorArray([hc, hc, Color(hc, 0), Color(hc, 0)]))
	# Zoom readout by the slider.
	if zoom_slider.visible:
		_text(font, zoom_slider.position + Vector2(-6, -12), "%.1f×" % zoom_target, 16, white)
	_draw_cover()
	_draw_feed()
	# Banner (officer down, ran for it...).
	if banner_t > 0.0:
		# Look pass: the banner wipes open from the centre (eased), a strip that
		# fades out at its ends with red rules above and below, title-font text.
		var a := clampf(banner_t, 0.0, 1.0)
		var bw := minf(680.0, s.x - 40.0)
		var open := 1.0 - pow(1.0 - clampf(banner_age / 0.22, 0.0, 1.0), 3.0)
		var cx := s.x * 0.5
		var hw := bw * 0.5 * open
		var y := 160.0
		var mid := Color(0, 0, 0, 0.7 * a)
		var clear := Color(0, 0, 0, 0)
		hud.draw_polygon(PackedVector2Array([Vector2(cx - hw, y), Vector2(cx, y), Vector2(cx, y + 46), Vector2(cx - hw, y + 46)]), PackedColorArray([clear, mid, mid, clear]))
		hud.draw_polygon(PackedVector2Array([Vector2(cx, y), Vector2(cx + hw, y), Vector2(cx + hw, y + 46), Vector2(cx, y + 46)]), PackedColorArray([mid, clear, clear, mid]))
		var rule := Color(ACCENT, 0.9 * a)
		hud.draw_line(Vector2(cx - hw * 0.7, y), Vector2(cx + hw * 0.7, y), rule, 2.0)
		hud.draw_line(Vector2(cx - hw * 0.7, y + 46), Vector2(cx + hw * 0.7, y + 46), rule, 2.0)
		if open > 0.6:
			var bf := _banner_font(banner)
			var ta := a * clampf((open - 0.6) / 0.4, 0.0, 1.0)
			hud.draw_string_outline(bf, Vector2(cx - bw * 0.5, y + 32), banner, HORIZONTAL_ALIGNMENT_CENTER, bw, 26, 6, Color(0, 0, 0, ta))
			hud.draw_string(bf, Vector2(cx - bw * 0.5, y + 32), banner, HORIZONTAL_ALIGNMENT_CENTER, bw, 26, Color(1.0, 0.88, 0.78, ta))

## Under the pause button: whether a shot fired now would be heard (owner 2026-12-30).
func _draw_cover() -> void:
	if engine.mode == "survival":
		return
	var font := ThemeDB.fallback_font
	var now: Dictionary = engine.cover_now()
	var text := ""
	if not now.is_empty():
		text = "🔊 " + tr("%s · FIRE NOW, not heard (%d s)") % [tr(str(now.name)), int(ceil(float(now.left)))]
	else:
		var next: Dictionary = engine.cover_next()
		if next.is_empty():
			return
		text = tr("🔈 Next noise: %s in %d s") % [tr(str(next.name)), int(ceil(float(next["in"])))]
		if engine.combat:
			return              # they know where you are: waiting for a noise no longer matters
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 28.0
	var r := Rect2(size.x * 0.5 - w * 0.5, 122.0, w, 30.0)
	_glass_card(r)
	if not now.is_empty():
		hud.draw_rect(Rect2(r.position + Vector2(10, 26), Vector2((w - 20.0) * clampf(float(now.left) / 8.0, 0.0, 1.0), 2.5)), Color(0.45, 1.0, 0.55))
	_text_c(font, Vector2(size.x * 0.5, r.position.y + 21.0), text, 17, Color(0.55, 1.0, 0.65) if not now.is_empty() else Color(1, 1, 1, 0.65))

## The kill cards, down the side away from the zoom bar.
func _draw_feed() -> void:
	var font := ThemeDB.fallback_font
	var w := 270.0
	var x: float = size.x - w - 24.0 if prefs.get("left", false) else 16.0
	var y := 142.0
	var bottom := hold_btn.position.y - 6.0
	for f in feed:
		var h := 80.0 if str(f.extra) != "" else 58.0
		if y + h > bottom:
			break
		var a := clampf((FEED_S - float(f.t)) / 0.6, 0.0, 1.0)
		var slide := 1.0 - pow(1.0 - clampf(float(f.t) / 0.18, 0.0, 1.0), 3.0)
		var px := x + (1.0 - slide) * (40.0 if prefs.get("left", false) else -40.0)
		hud.draw_rect(Rect2(px, y, w, h), Color(0.03, 0.02, 0.03, 0.62 * a))
		hud.draw_rect(Rect2(px, y, 4, h), Color(f.col, a))
		_text(font, Vector2(px + 14, y + 23), str(f.head), 18, Color(f.col, a))
		_text_r(font, Vector2(px + w - 12, y + 23), str(f.pts), 20, Color(1, 1, 1, a))
		_text(font, Vector2(px + 14, y + 46), str(f.detail), 16, Color(1, 1, 1, 0.8 * a))
		if str(f.extra) != "":
			_text(font, Vector2(px + 14, y + 68), str(f.extra), 15, Color(0.55, 1.0, 0.65, a))
		y += h + 8.0

var _card_sb: StyleBoxFlat = null
var _title_font: Font = null

## A dark glass card behind a group of HUD readouts: rounded, a faint top light, a red hairline.
func _glass_card(r: Rect2) -> void:
	if _card_sb == null:
		_card_sb = StyleBoxFlat.new()
		_card_sb.bg_color = Color(0.03, 0.02, 0.03, 0.42)
		_card_sb.set_corner_radius_all(12)
		_card_sb.border_width_left = 3
		_card_sb.border_color = Color(ACCENT, 0.55)
		_card_sb.shadow_color = Color(0, 0, 0, 0.25)
		_card_sb.shadow_size = 6
	hud.draw_style_box(_card_sb, r)
	hud.draw_line(r.position + Vector2(14, 1), Vector2(r.end.x - 12, r.position.y + 1), Color(1, 1, 1, 0.08), 1.0)

## The game's title font for the banner when it has every letter of the text, else the default.
func _banner_font(t: String) -> Font:
	if _title_font == null:
		var path := "res://games/red_mist/title.ttf"
		_title_font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	for i in t.length():
		var ch := t.unicode_at(i)
		if ch != 32 and not _title_font.has_char(ch):
			return ThemeDB.fallback_font
	return _title_font

func _goal_line(left_n: int) -> String:
	match engine.goal:
		"convoy":
			return tr("Trucks: %d to stop") % engine.trucks_left() + "  ·  " + tr("Targets: %d left") % left_n
		"officer":
			return tr("Goal: the officer") + "  ·  " + tr("Targets: %d left") % left_n
		_:
			return tr("Goal: everyone") + "  ·  " + tr("Targets: %d left") % left_n

func _job_title() -> String:
	var place: String = tr(E.LOC_NAMES[engine.loc])
	match engine.mode:
		"survival":
			return tr("♾ Survival · %s") % place
		"daily":
			return tr("📅 Daily · %s") % place
	return tr("Contract %d · %s") % [engine.contract + 1, place]

## The breath gauge: a ring that fills with the breath; its green arc is the pause
## (the steady moment). Holding: a countdown ring. The heart rate under it.
## ---------- tagging (look pass 2) ----------

const ALERT_NAMES := {"passive": "Passive", "suspicious": "Suspicious", "alerted": "Alerted", "cover": "In cover", "fleeing": "Fleeing", "down": "Down"}

## TAG: marks the enemy (or drum, generator, lookout) under the reticle or the
## nearest one to it; tagging it again removes the tag. A new tag is worth 10.
func _tag() -> void:
	if not playing or engine.over or briefing or coaching or not bcam.is_empty():
		return
	var aim := _aim_world()
	var c := _scope_center()
	var best := -1
	var under: Dictionary = engine.target_at(aim)
	if not under.is_empty() and not under.state in ["down", "gone"]:
		best = int(under.id)
	else:
		var bd := 70.0
		for o in engine.targets + engine.props:
			if not _taggable(o) or str(o.get("kind", "")) == "site":
				continue
			var dd := _world_to_screen(_tag_world(o, false)).distance_to(c)
			if dd < bd:
				bd = dd
				best = int(o.id)
		if best < 0:          # no person or object there: the building under the reticle
			var nearest := INF
			for o in engine.props:
				if str(o.get("kind", "")) != "site" or float(o.d) >= nearest:
					continue
				var u := E.upm(float(o.d))
				var foot: float = engine.y_of(o, float(o.x))
				if Rect2(float(o.x) - float(o.w) * 0.5 * u, foot - float(o.tall) * u, float(o.w) * u, float(o.tall) * u).has_point(aim):
					nearest = float(o.d)
					best = int(o.id)
	if best < 0:
		_hint(tr("Nothing to tag: put the reticle on it"), 1.5)
		return
	if tagged.has(best):
		tagged.erase(best)
		_hint(tr("Tag removed"), 1.0)
		return
	tagged[best] = true
	var o: Dictionary = engine._find(best)
	if str(o.get("kind", "")) == "site":      # a building is a note on the map, not a target: no points
		_hint(tr("Marked: %s, %d m") % [tr(_tag_kind(o)), int(o.d)], 2.0)
	else:
		tags_made += 1   # counts toward "Targets tagged" (achievement), saved at the end of the contract
		engine.score += 10
		_feed(tr("TAGGED"), tr(_tag_kind(o)), float(o.d), 10, "", _tag_color(o))
	_vibrate(15)

func _taggable(o: Dictionary) -> bool:
	if o.has("kind") and o.kind in ["drum", "gen", "bonus", "search", "dish", "siren", "car", "site"]:
		return bool(o.alive)
	if o.has("kind") and o.kind == "truck":   # vehicles can be tagged too (owner 2026-11-30)
		return str(o.get("state", "")) == "drive"
	if o.has("state") and o.has("civ"):
		return not o.state in ["down", "gone"]
	return false

## Where a thing's marker sits: over the head (or the prop).
func _tag_world(o: Dictionary, top: bool) -> Vector2:
	var d := float(o.d)
	var u := E.upm(d)
	if o.has("civ"):
		var duck := 0.62 if o.state == "cover" else 1.0
		return engine.target_pos(o) + Vector2(0, -(2.3 * duck if top else 1.2 * duck) * u)
	if str(o.get("kind", "")) == "truck":
		return engine.truck_pos(o) + Vector2(0, -(3.6 if top else 1.4) * u)
	match str(o.get("kind", "")):
		"site":
			return Vector2(float(o.x), engine.y_of(o, float(o.x)) - (float(o.tall) + 0.8 if top else float(o.tall) * 0.5) * u)
		"siren":
			return Vector2(float(o.x), engine.y_of(o, float(o.x)) - (5.4 if top else 4.0) * u)
		"car":
			return Vector2(float(o.x), engine.y_of(o, float(o.x)) - (2.4 if top else 0.9) * u)
	return Vector2(float(o.x), engine.y_of(o, float(o.x)) - (1.6 if top else 0.5) * u)

func _tag_kind(o: Dictionary) -> String:
	if o.has("civ"):
		return "Civilian" if o.civ else ("Officer" if o.kind == "officer" else ("Marksman" if o.get("marksman", false) else "Guard"))
	if str(o.kind) == "site":
		return SITE_NAMES.get(str(o.t), "Building")
	return {"drum": "Explosive", "gen": "Generator", "bonus": "Lookout", "truck": "Vehicle", "search": "Searchlight",
		"dish": "Radio dish", "siren": "Siren", "car": "Parked vehicle"}.get(str(o.kind), "Object")

const SITE_NAMES := {"cabin": "Cabin", "hut": "Hut", "tent": "Tent", "tower": "Watchtower", "sandbags": "Sandbags", "truck": "Parked truck",
	"jeep": "Jeep", "mast": "Mast", "tank": "Storage tank", "flare": "Flare stack", "containers": "Containers", "crane": "Crane", "ship": "Ship",
	"lighthouse": "Lighthouse", "station": "Station", "watertower": "Water tower", "railcar": "Rail wagon", "trestle": "Rail bridge",
	"ruin": "Ruin", "stilt": "Stilt house", "temple": "Temple", "block": "Building", "chapel": "Chapel", "barn": "Barn", "fort": "Fort",
	"pumpjack": "Oil pump", "wreck": "Wreck", "warehouse": "Warehouse", "mine": "Mine", "bunker": "Bunker", "wall": "Wall",
	"light": "Floodlight", "gate": "Gate", "falls": "Waterfall", "statue": "Statue", "scaffold": "Scaffolding"}

func _tag_color(o: Dictionary) -> Color:
	match _tag_kind(o):
		"Officer", "Lookout", "Marksman":
			return Color(1.0, 0.8, 0.25)
		"Civilian":
			return Color(0.4, 0.75, 1.0)
		"Explosive":
			return Color(1.0, 0.85, 0.1)
		"Generator":
			return Color(0.45, 1.0, 0.5)
		"Searchlight":
			return Color(0.80, 0.90, 1.0)
		"Vehicle", "Parked vehicle":
			return Color(1.0, 0.6, 0.2)
		"Radio dish", "Siren":
			return Color(0.8, 0.65, 1.0)
	if str(o.get("kind", "")) == "site":
		return Color(0.85, 0.88, 0.9)
	return Color(1.0, 0.35, 0.25)

## Tagged things stay marked wherever they go, through cover and walls; off the
## screen (or out of the scope) an arrow at the edge points to them.
func _draw_tags() -> void:
	var font := ThemeDB.fallback_font
	var s := size
	var scoped := zoom >= ZOOM_SCOPE
	var c := _scope_center()
	var r := _scope_radius()
	for id in tagged.keys():
		var o: Dictionary = engine._find(int(id))
		if o.is_empty() or not _taggable(o):
			tagged.erase(id)
			continue
		var col := _tag_color(o)
		var sp := _world_to_screen(_tag_world(o, true))
		var inside := Rect2(Vector2(20, 20), s - Vector2(40, 40)).has_point(sp) and (not scoped or sp.distance_to(c) < r - 10.0)
		if inside:
			var bob := sin(anim_t * 4.0 + float(id)) * 2.0
			var k := 7.0
			var m := sp + Vector2(0, bob)
			hud.draw_colored_polygon(PackedVector2Array([m + Vector2(-k - 2, -k - 3), m + Vector2(k + 2, -k - 3), m + Vector2(0, 3)]), Color(0, 0, 0, 0.6))
			hud.draw_colored_polygon(PackedVector2Array([m + Vector2(-k, -k - 2), m + Vector2(k, -k - 2), m + Vector2(0, 1)]), col)
			if _tag_kind(o) in ["Officer", "Lookout"]:
				_text_c(font, m + Vector2(0, -k - 8), "★", 16, col)
			_text_c(font, m + Vector2(0, -k - (24 if _tag_kind(o) in ["Officer", "Lookout"] else 8)), "%dm" % int(o.d), 13, Color(1, 1, 1, 0.85))
		else:
			var dir := (sp - c).normalized()
			var edge: Vector2 = c + dir * (r - 18.0) if scoped else Vector2(clampf(sp.x, 30, s.x - 30), clampf(sp.y, 30, s.y - 30))
			var n := dir.orthogonal()
			hud.draw_colored_polygon(PackedVector2Array([edge + dir * 10.0, edge - dir * 6.0 + n * 7.0, edge - dir * 6.0 - n * 7.0]), Color(col, 0.85))
	# The intel card: the tagged thing nearest the reticle.
	var best := {}
	var bd := 80.0
	for id in tagged.keys():
		var o: Dictionary = engine._find(int(id))
		var dd := _world_to_screen(_tag_world(o, false)).distance_to(c)
		if dd < bd:
			bd = dd
			best = o
	if not best.is_empty():
		_draw_intel(best, c + Vector2(minf(r * 0.3, 150.0) if scoped else 40.0, -60.0))
	elif scoped:
		var under: Dictionary = engine.target_at(_aim_world())
		if not under.is_empty() and not under.state in ["down", "gone"]:
			_text(font, c + Vector2(24, -18), tr("Untagged · TAG for intel"), 14, Color(1, 1, 1, 0.75))

func _draw_intel(o: Dictionary, p: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var rows := [[tr("Type"), tr(_tag_kind(o))]]
	if o.has("civ"):
		rows.append([tr("Weapon"), tr("Unarmed") if o.civ else (tr("Pistol") if o.kind == "officer" else tr("Rifle"))])
		rows.append([tr("Alert state"), tr(ALERT_NAMES[engine.alert_state(o)])])
	elif o.kind == "gen":
		rows.append([tr("State"), tr("Running: masks shots") if engine.gen_on(o) else tr("Off")])
	elif o.kind == "search":
		rows.append([tr("Hazard"), tr("On your hide: shots count double")])
	elif o.kind == "drum":
		rows.append([tr("Hazard"), tr("Blast radius 6 m")])
	elif o.kind == "car":
		rows.append([tr("Weak spot"), tr("Red fuel can")])
	elif o.kind == "dish":
		rows.append([tr("Shoot it"), tr("Alarm quiet 20 s")])
	elif o.kind == "siren":
		rows.append([tr("Shoot it"), tr("No more siren cover")])
	elif o.kind == "site":
		rows.append([tr("Against bullets"), tr("Stops bullets") if str(o.t) in E.SOLID else tr("Shots pass")])
	rows.append([tr("Distance"), "%d m" % int(o.d)])
	var w := 250.0
	var h := 14.0 + rows.size() * 22.0
	_glass_card(Rect2(p, Vector2(w, h)))
	for i in rows.size():
		var y := p.y + 24.0 + i * 22.0
		_text(font, Vector2(p.x + 14, y), str(rows[i][0]), 14, Color(1, 1, 1, 0.6))
		_text_r(font, Vector2(p.x + w - 12, y), str(rows[i][1]), 15, _tag_color(o) if i == 0 else Color(1, 1, 1, 0.95))

## ---------- radar, status card, scope readout (look pass 2) ----------

const RADAR_R := 68.0
const RADAR_RANGE := 1250.0

func _radar_center() -> Vector2:
	var left: bool = prefs.get("left", false)
	return Vector2(size.x - 28.0 - RADAR_R if left else 28.0 + RADAR_R, size.y - RADAR_R - 46.0)

func _radar_rect() -> Rect2:
	var c := _radar_center()
	return Rect2(c - Vector2(RADAR_R + 10, RADAR_R + 10), Vector2(RADAR_R * 2 + 20, RADAR_R * 2 + 44))

func _status_rect() -> Rect2:
	var left: bool = prefs.get("left", false)
	return Rect2(Vector2(28.0 if left else size.x - CARD_W - 28.0, size.y - CARD_H - 16.0), Vector2(CARD_W, CARD_H))

## A world point on the radar: you in the middle, the valley ahead (north).
func _radar_pt(x: float, d: float) -> Vector2:
	var b := atan((x - E.W * 0.5) / E.F)
	return _radar_center() + Vector2(sin(b), -cos(b)) * clampf(d / RADAR_RANGE, 0.0, 1.0) * RADAR_R

func _draw_radar() -> void:
	var font := ThemeDB.fallback_font
	var c := _radar_center()
	var R := RADAR_R
	_soft_dot(hud, c, R + 22.0, Color(0, 0, 0, 0.5))
	hud.draw_circle(c, R, Color(0.03, 0.05, 0.04, 0.6))
	hud.draw_arc(c, R * 0.4, 0, TAU, 32, Color(1, 1, 1, 0.12), 1.0)
	hud.draw_arc(c, R * 0.8, 0, TAU, 32, Color(1, 1, 1, 0.12), 1.0)
	# The field of view: what the screen shows now.
	var half := size.x / (2.0 * _scale())
	var aim := _aim_world()
	var b0 := atan((aim.x - half - E.W * 0.5) / E.F)
	var b1 := atan((aim.x + half - E.W * 0.5) / E.F)
	var cone := PackedVector2Array([c])
	for i in 9:
		var b := lerpf(b0, b1, float(i) / 8.0)
		cone.append(c + Vector2(sin(b), -cos(b)) * R)
	hud.draw_colored_polygon(cone, Color(1.0, 0.95, 0.7, 0.12))
	# The alarm runs round the rim: you are heard.
	var al: float = engine.alarm / 100.0
	var acol := Color(0.35, 1.0, 0.45).lerp(Color(1.0, 0.8, 0.2), clampf(al * 2.0, 0.0, 1.0)).lerp(RED, clampf(al * 2.0 - 1.0, 0.0, 1.0))
	hud.draw_arc(c, R, -PI * 0.5, -PI * 0.5 + TAU * maxf(al, 0.001), 40, acol, 4.0)
	hud.draw_arc(c, R + 3.0, 0, TAU, 40, Color(1, 1, 1, 0.2), 1.0)
	# Compass: the valley lies north.
	for pair in [["N", Vector2(0, -1)], ["E", Vector2(1, 0)], ["S", Vector2(0, 1)], ["W", Vector2(-1, 0)]]:
		_text_c(font, c + (pair[1] as Vector2) * (R - 10.0) + Vector2(0, 5), tr(str(pair[0])), 12, Color(1, 0.4, 0.3, 0.95) if pair[0] == "N" else Color(1, 1, 1, 0.55))
	# Blips: tagged things, the objective, trucks, generators.
	for tg in engine.targets:
		if tg.state in ["down", "gone"]:
			continue
		var p := _radar_pt(float(tg.x), float(tg.d))
		if tg.primary and (level < 2 or tagged.has(int(tg.id))):
			_text_c(font, p + Vector2(0, 6), "★", 16, Color(1.0, 0.8, 0.25))
			if tagged.has(int(tg.id)):
				_radar_arrow(p, tg)
		elif tagged.has(int(tg.id)):
			if tg.civ:
				hud.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), _tag_color(tg))
			else:
				_radar_arrow(p, tg)
	for pr in engine.props:
		if pr.kind == "truck" and pr.state == "drive":
			var tp: Vector2 = engine.truck_pos(pr)
			var p := _radar_pt(tp.x, float(pr.d))
			hud.draw_rect(Rect2(p - Vector2(4, 3), Vector2(8, 6)), Color(1.0, 0.6, 0.2))
			if tagged.has(int(pr.id)):
				hud.draw_rect(Rect2(p - Vector2(6, 5), Vector2(12, 10)), Color(1, 1, 1, 0.9), false, 1.5)
		elif pr.alive and (pr.kind in ["gen", "search"] or tagged.has(int(pr.id))):
			var p := _radar_pt(float(pr.x), float(pr.d))
			hud.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), _tag_color(pr) if not (pr.kind == "gen" and not engine.gen_on(pr)) else Color(0.5, 0.5, 0.5))
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(4, 4), c + Vector2(-4, 4)]), Color(1, 1, 1))
	# Stealth status.
	var st := tr("HIDDEN") if engine.alarm < 35.0 else (tr("SUSPICIOUS") if engine.alarm < 70.0 else tr("ALERTED"))
	if engine.lit_up():
		st = tr("IN THE LIGHT")
		acol = Color(1.0, 0.95, 0.75).lerp(RED, 0.5 + 0.5 * sin(anim_t * 9.0))
	elif engine.masked():
		st += "  ·  " + tr("MASKED")
	_text_c(font, c + Vector2(0, R + 24.0), "👁 " + st, 14, acol)

## A tagged enemy on the radar: a small arrow pointing the way he faces / walks.
## Yellow = hostile, not searching; red = searching for you; pulsing red = he has
## found you and is shooting (owner 2026-11-30). The shape (arrow) also tells it
## apart from props, so colour is never the only cue: searching adds a ring, attacking a fast pulse.
func _radar_threat(tg: Dictionary) -> String:
	var st: String = engine.alert_state(tg)
	if engine.combat and not st in ["cover", "fleeing", "down"]:
		return "attacking"
	if st in ["suspicious", "alerted", "cover"]:
		return "searching"
	return "calm"

func _radar_arrow(p: Vector2, tg: Dictionary) -> void:
	var threat := _radar_threat(tg)
	var col := Color(1.0, 0.85, 0.15)
	var k := 1.0
	if threat == "searching":
		col = Color(1.0, 0.25, 0.2)
		hud.draw_arc(p, 7.5, 0, TAU, 14, Color(1.0, 0.25, 0.2, 0.55), 1.0)
	elif threat == "attacking":
		var pulse := 0.5 + 0.5 * sin(anim_t * 12.0)
		col = Color(1.0, 0.15, 0.1).lerp(Color(1.0, 0.6, 0.55), pulse * 0.5)
		col.a = 0.55 + 0.45 * pulse
		k = 1.0 + 0.35 * pulse
		hud.draw_arc(p, 8.0 + 4.0 * pulse, 0, TAU, 16, Color(1.0, 0.15, 0.1, 0.6 * (1.0 - pulse)), 1.5)
	# Radar up = into the valley; a guard faces left or right across it.
	var dir := Vector2(signf(float(tg.get("face", 1))), 0.0)
	var side := dir.orthogonal()
	var tip := p + dir * 6.0 * k
	hud.draw_colored_polygon(PackedVector2Array([tip, p - dir * 4.0 * k + side * 4.0 * k, p - dir * 2.0 * k, p - dir * 4.0 * k - side * 4.0 * k]), col)

func _draw_status_card() -> void:
	var font := ThemeDB.fallback_font
	var r := _status_rect()
	_glass_card(r)
	_draw_breath(r.position + Vector2(46, r.size.y * 0.5), false)
	var x := r.position.x + 98.0
	var w := r.end.x - x - 14.0
	var y := r.position.y + 12.0
	# Health: five segments.
	_text(font, Vector2(x, y + 11), tr("HEALTH"), 11, Color(1, 1, 1, 0.55))
	var seg_w := (w - 60.0 - 4.0 * 4.0) / 5.0
	var hp: float = engine.health / E.HP_MAX
	for i in 5:
		var sr := Rect2(x + 60.0 + i * (seg_w + 4.0), y + 2, seg_w, 10)
		hud.draw_rect(sr, Color(1, 1, 1, 0.1))
		var f := clampf(hp * 5.0 - i, 0.0, 1.0)
		if f > 0.0:
			var hc := Color(0.4, 1.0, 0.5) if hp > 0.6 else (Color(1.0, 0.8, 0.25) if hp > 0.3 else RED)
			hud.draw_rect(Rect2(sr.position, Vector2(seg_w * f, 10)), hc)
	# Heart rate with a running trace.
	y += 30.0
	var beat_col := Color(1.0, 0.45, 0.45, 0.95)
	_text(font, Vector2(x, y + 6), "♥ %d" % int(engine.heart), 16, beat_col)
	_text(font, Vector2(x + 50, y + 6), tr("bpm"), 11, Color(1, 1, 1, 0.5))
	var tx := x + 86.0
	var tw := w - 86.0
	var pts := PackedVector2Array()
	var prev := Vector2.ZERO
	for i in 41:
		var f := float(i) / 40.0
		var ph := fposmod((engine.t - (1.0 - f) * 2.5) * engine.heart / 60.0, 1.0)
		var v := 0.0
		if ph < 0.06:
			v = -sin(ph / 0.06 * PI) * 9.0
		elif ph < 0.1:
			v = sin((ph - 0.06) / 0.04 * PI) * 4.0
		var p := Vector2(tx + f * tw, y + v)
		if i > 0:
			pts.append(prev)
			pts.append(p)
		prev = p
	hud.draw_multiline(pts, Color(beat_col, 0.8), 1.5)
	# Rounds: the magazine as cartridges, the rest, the ammo type and the kit.
	y += 26.0
	for i in E.MAG:
		var full: bool = i < engine.mag
		var cr := Rect2(x + i * 14, y - 4, 8, 26)
		hud.draw_rect(Rect2(cr.position + Vector2(0, 7), Vector2(8, 19)), Color(0.85, 0.65, 0.25, 0.95) if full else Color(1, 1, 1, 0.12))
		hud.draw_rect(Rect2(cr.position + Vector2(2, 0), Vector2(4, 8)), Color(0.75, 0.55, 0.3, 0.95) if full else Color(1, 1, 1, 0.08))
		if full:
			hud.draw_rect(Rect2(cr.position + Vector2(1.5, 8), Vector2(2, 16)), Color(1, 0.95, 0.7, 0.55))
	var spare := "∞" if engine.ammo < 0 else str(maxi(0, engine.ammo - engine.mag))
	_text(font, Vector2(x + E.MAG * 14 + 6, y + 18), "+ " + spare, 17, Color(1, 1, 1, 0.75))
	var kit: Array = [tr("7.62 FMJ")]
	if int(progress.kit.get("supp", 0)) > 0:
		kit.append(tr("SUP"))
	if int(progress.kit.get("bipod", 0)) > 0:
		kit.append(tr("BIPOD"))
	_text_r(font, Vector2(r.end.x - 14, y + 18), " · ".join(kit), 12, Color(1, 1, 1, 0.55))

## Inside the scope, along the bottom: zoom, range, tags, and the ballistic
## help the difficulty allows (Easy none needed, Normal the wind hold, Hard drop and wind).
func _draw_scope_readout() -> void:
	var font := ThemeDB.fallback_font
	var c := _scope_center()
	var r := _scope_radius()
	var lr := _lased_range()
	var live := 0
	for tg in engine.targets:
		if not tg.civ and not tg.state in ["down", "gone"]:
			live += 1
	var line1 := tr("ZOOM %.1f×") % zoom + "    " + (tr("RANGE %d m") % int(round(lr)) if lr > 1.0 else tr("RANGE —")) + "    " + tr("TAGS %d / %d") % [tagged.size(), live]
	_text_c(font, c + Vector2(0, r * 0.86), line1, 15, Color(1, 1, 1, 0.85))
	var line2 := ""
	if level == 0:
		line2 = tr("Easy: no drop, no wind")
	elif lr > 1.0:
		var imp: Vector2 = engine.impact_mils(lr, lr)
		var wind_mil := -imp.x
		var arrow := "◀" if wind_mil < 0.0 else "▶"
		if level == 1:
			line2 = tr("Hold %s %.1f mil for the wind") % [arrow, absf(wind_mil)]
		else:
			line2 = tr("Drop %.1f mil · wind %s %.1f mil") % [-imp.y, arrow, absf(wind_mil)]
	if engine.masked():
		line2 += ("    " if line2 != "" else "") + tr("🔊 Your shot is covered")
	if line2 != "":
		_text_c(font, c + Vector2(0, r * 0.86 - 22.0), line2, 14, Color(1.0, 0.88, 0.6, 0.9))

func _draw_breath(c: Vector2, heart_txt: bool = true) -> void:
	var font := ThemeDB.fallback_font
	var r := 34.0
	_soft_dot(hud, c, r + 26.0, Color(0, 0, 0, 0.55))  # look pass: a soft shadow pool, no hard disc edge
	hud.draw_circle(c, r + 8.0, Color(0, 0, 0, 0.35))
	if engine.steady() >= 0.8 and not engine.holding:
		_soft_dot(hud, c, r + 18.0, Color(0.35, 1.0, 0.45, 0.18 + 0.08 * sin(anim_t * 6.0)))
	var start := -PI * 0.5
	hud.draw_arc(c, r, start + TAU * E.BREATH_MOVE, start + TAU, 24, Color(0.35, 1.0, 0.45, 0.55), 6.0)
	hud.draw_arc(c, r, start, start + TAU * E.BREATH_MOVE, 32, Color(1, 1, 1, 0.18), 6.0)
	if engine.holding:
		var left: float = 1.0 - engine.hold_t / E.HOLD_MAX
		var col := Color(0.35, 0.8, 1.0) if engine.hold_t < E.HOLD_GOOD else Color(1.0, 0.5, 0.3)
		hud.draw_arc(c, r - 10.0, start, start + TAU * left, 32, col, 5.0)
		_text_c(font, c + Vector2(0, 6), "%.1f" % (E.HOLD_MAX - engine.hold_t), 16, col)
	else:
		var a: float = start + TAU * engine.breath_phase()
		hud.draw_circle(c + Vector2(cos(a), sin(a)) * r, 6.0, Color(1, 1, 1))
		var st: float = engine.steady()
		var txt := tr("STEADY") if st >= 0.8 else (tr("GASP") if engine.gasp_t > 0.0 else "")
		if txt != "":
			_text_c(font, c + Vector2(0, 6), txt, 13, Color(0.4, 1.0, 0.5) if st >= 0.8 else Color(1.0, 0.5, 0.3))
	var beat := fposmod(engine.t * engine.heart / 60.0, 1.0)
	var hk := 1.0 + exp(-beat * 10.0) * 0.25
	var hx := r + 18.0 if c.x < size.x * 0.5 else -(r + 80.0)
	if heart_txt:
		_text(font, c + Vector2(hx, -24), "♥ %d" % int(engine.heart), int(18 * hk), Color(1.0, 0.45, 0.45, 0.9))

func _text(font: Font, p: Vector2, t: String, fs: int, col: Color) -> void:
	hud.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.7 * col.a))
	hud.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _text_r(font: Font, p: Vector2, t: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(font, p - Vector2(w, 0), t, fs, col)

func _text_c(font: Font, p: Vector2, t: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(font, p - Vector2(w * 0.5, 0), t, fs, col)

# ---------- the Landing ----------

## The Landing's hero art: the live valley, full-screen behind the menu, letterboxed (S7).
func _draw_landing_scene(c: Control) -> void:
	_landing_logo = c
	if vp == null:
		return
	c.draw_set_transform_matrix(c.get_global_transform().affine_inverse())
	var s := get_viewport_rect().size
	var art := _landing_art()
	if art != null:
		# The owner's picture (2026-11-27): wide screens put it on the right, full height,
		# fading into the dark on the left where the menu sits; tall screens fill with it.
		c.draw_rect(Rect2(Vector2.ZERO, s), Color("0a0706"))
		if s.x > s.y:
			var r: Rect2 = Landing.pic(s)
			var side := r.size.x
			var x0 := r.position.x
			c.draw_texture_rect(art, r, false)
			var bg := Color("0a0706")
			var clear := Color(bg, 0.0)
			if r.position.y > 0.0:   # squarish screens: the top and bottom edges melt too
				var fh := side * 0.12
				c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + fh), Vector2(x0, r.position.y + fh)]), PackedColorArray([bg, bg, clear, clear]))
				c.draw_polygon(PackedVector2Array([Vector2(x0, r.end.y - fh), Vector2(r.end.x, r.end.y - fh), r.end, Vector2(x0, r.end.y)]), PackedColorArray([clear, clear, bg, bg]))
			c.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + side * 0.3, 0), Vector2(x0 + side * 0.3, s.y), Vector2(x0, s.y)]), PackedColorArray([bg, clear, clear, bg]))
		else:
			# Until 2026-12-30 it filled the height, dimmed, and both ends of the painted title were cut.
			var r: Rect2 = Landing.pic(s)
			c.draw_texture_rect(art, r, false)
			var bg := Color("0a0706")
			var clear := Color(bg, 0.0)
			var y0 := r.end.y - r.size.y * 0.3
			c.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(s.x, y0), Vector2(s.x, r.end.y), Vector2(0, r.end.y)]), PackedColorArray([clear, clear, bg, bg]))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	c.draw_texture_rect(vp.get_texture(), Rect2(Vector2.ZERO, s), false)
	# Darken the left, where the title and rows sit.
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.62, 0), Vector2(s.x * 0.62, s.y), Vector2(0, s.y)]),
		PackedColorArray([Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.75)]))
	var bar := s.y * (0.11 if s.x > s.y else 0.06)
	c.draw_rect(Rect2(0, 0, s.x, bar), Color.BLACK)
	c.draw_rect(Rect2(0, s.y - bar, s.x, bar), Color.BLACK)
	# A faint scope circle drifting over the valley.
	var sc := Vector2(s.x * 0.72 + sin(anim_t * 0.3) * 40.0, s.y * 0.5 + cos(anim_t * 0.23) * 20.0)
	var rr := s.y * 0.22
	c.draw_arc(sc, rr, 0, TAU, 64, Color(1, 1, 1, 0.22), 2.0, true)
	c.draw_line(sc - Vector2(rr, 0), sc + Vector2(rr, 0), Color(1, 1, 1, 0.16), 1.0)
	c.draw_line(sc - Vector2(0, rr), sc + Vector2(0, rr), Color(1, 1, 1, 0.16), 1.0)
	c.draw_circle(sc, 3.0, Color(RED, 0.8))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

var _art_tex: Texture2D = null

## The Landing picture, from the pack (an older pack without it falls back to the live valley).
func _landing_art() -> Texture2D:
	if _art_tex == null and ResourceLoader.exists(LANDING_ART):
		_art_tex = load(LANDING_ART)
	return _art_tex

func _frame_landing() -> void:
	zoom = 1.0
	zoom_target = 1.0
	cam = Vector2(E.W * 0.5, E.H * 0.58)
	_apply_camera()

func _add_setup(body: VBoxContainer) -> void:
	body.add_child(home.section("Difficulty"))
	body.add_child(home.choice_row(E.LEVELS, level, _pick_level))
	body.add_child(HomeKit.label(tr(["Easy: no bullet drop, no wind, a slower officer.", "Normal: the scope sets itself for the range under the reticle; you allow for the wind.", "Hard: you allow for drop and wind yourself, with the reticle's mil marks."][level]), 20, HomeKit.DIM, true))

func _pick_level(i: int) -> void:
	level = clampi(i, 0, 2)
	prefs["level"] = level
	SaveUtil.write(PREFS_PATH, prefs)

## What each control does, per device (owner 2026-12-30: "for any device there should be a controls tab in the options").
const CONTROL_TABS := ["Touch", "Mouse and keys", "Controller"]
const CONTROLS := [
	[["Look around", "Drag"], ["Look through the scope", "Tap a spot, or pinch out"], ["Zoom", "Pinch, or the zoom bar"], ["Aim", "Drag"],
		["Fire", "FIRE button"], ["Steady the aim", "Hold 🫁 Hold breath"], ["Tag an enemy or object", "Reticle on it, then 🏷 TAG"], ["Pause", "⏸ button"]],
	[["Look around", "Drag, arrows or WASD"], ["Look through the scope", "Click a spot, or mouse wheel"], ["Zoom", "Mouse wheel, + and -"], ["Aim", "Drag, arrows or WASD"],
		["Fire", "Click, Enter or F"], ["Steady the aim", "Hold right button or Space"], ["Tag an enemy or object", "Reticle on it, then T"], ["Pause", "⏸ button"]],
	[["Look around", "Either stick"], ["Look through the scope", "RT or A"], ["Zoom", "LB / RB, D-pad up / down"], ["Aim", "Either stick"],
		["Fire", "RT or A"], ["Steady the aim", "Hold LT, B or X"], ["Tag an enemy or object", "Reticle on it, then Y"], ["Pause", "Start"]],
]
var _controls_list: VBoxContainer = null

## The tab for what is in your hands now.
func _device_tab() -> int:
	if not Input.get_connected_joypads().is_empty():
		return 2
	return 0 if DisplayServer.is_touchscreen_available() else 1

func _show_controls(tab: int) -> void:
	if not is_instance_valid(_controls_list):
		return
	for c in _controls_list.get_children():
		c.queue_free()
	for row in CONTROLS[tab]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var what := HomeKit.label(tr(str(row[0])), 20, HomeKit.DIM, true)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var how := HomeKit.label(tr(str(row[1])), 20, Color.WHITE, true)
		how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(what)
		line.add_child(how)
		_controls_list.add_child(line)

func _add_control_options(body: VBoxContainer) -> void:
	body.add_child(home.choice_row(CONTROL_TABS, _device_tab(), _show_controls))
	_controls_list = VBoxContainer.new()
	body.add_child(_controls_list)
	_show_controls(_device_tab())
	body.add_child(home.section("Look up / down (drag, stick, keys)"))
	body.add_child(home.choice_row(["Normal", "Inverted"], int(prefs.get("invy", 0)), _pick_pref.bind("invy")))
	body.add_child(home.section("Hold button and zoom"))
	body.add_child(home.choice_row(["Right hand", "Left hand"], 1 if prefs.get("left", false) else 0, _pick_hand))

func _add_game_options(body: VBoxContainer) -> void:
	body.add_child(home.section("Graphics"))
	body.add_child(home.choice_row(["Auto", "Low", "Medium", "High"], clampi(int(prefs.get("gfx", 0)), 0, 3), _pick_gfx))
	body.add_child(home.section("Hit effect"))
	body.add_child(home.choice_row(["Red mist", "Dust"], int(prefs.get("effect", 0)), _pick_pref.bind("effect")))
	body.add_child(home.section("Reticle dot"))
	var sub := HomeKit.full_access()
	var dots: Array = ["Red", "Green"]
	if sub or home.can_offer():
		for n in ["Amber", "Blue"]:   # subscribers (looks only)
			dots.append(n if sub else "★ " + tr(n))
	body.add_child(home.choice_row(dots, _dot_index(), _pick_dot))
	body.add_child(home.section("Bullet cam"))
	body.add_child(home.choice_row(["On", "Off"], int(prefs.get("bulletcam", 0)), _pick_pref.bind("bulletcam")))

## The reticle dot: Red and Green for everyone, Amber and Blue while subscribed.
const DOTS := [RED, Color("4dff6a"), Color("ffb52e"), Color("4db8ff")]

func _dot_index() -> int:
	var i := clampi(int(prefs.get("reticle", 0)), 0, DOTS.size() - 1)
	return i if i < 2 or HomeKit.full_access() else 0

func _dot_color() -> Color:
	return DOTS[_dot_index()]

func _pick_dot(i: int) -> void:
	if i >= 2 and not HomeKit.full_access():
		home.open_offer({}, _pick_dot.bind(i))
		return
	_pick_pref(i, "reticle")

func _pick_pref(i: int, key: String) -> void:
	prefs[key] = i
	SaveUtil.write(PREFS_PATH, prefs)

## Look-Y option: Normal (drag or push the stick the way you want to aim) or Inverted.
func _ysign() -> float:
	return -1.0 if int(prefs.get("invy", 0)) == 1 else 1.0

func _pick_hand(i: int) -> void:
	prefs["left"] = i == 1
	SaveUtil.write(PREFS_PATH, prefs)
	_layout_controls()

## Skins (STANDARDS §9): Classic = each place's natural light; Skull mode = neon on black.
func _set_skin(name_: String) -> void:
	skin = "voodoo" if name_ == "voodoo" else "classic"
	if engine:
		_build_world()

# ---------- Contracts card ----------

const GOAL_ICON := {"officer": "🎖", "all": "👥", "timed": "⏱", "convoy": "🚚"}
const TOD_ICON := {"dawn": "🌅", "day": "☀", "dusk": "🌇", "night": "🌙"}
const WX_ICON := {"clear": "🌤", "fog": "🌫", "snow": "❄", "rain": "🌧", "dust": "💨", "storm": "⛈"}

func _open_contracts() -> void:
	var parts: Array = home.card(tr("🗺 Contracts"))
	var body: VBoxContainer = parts[1]
	body.add_child(home.section("Difficulty"))
	body.add_child(home.choice_row(E.LEVELS, level, _pick_level))
	var total := 0
	for k in progress.stars:
		total += int(progress.stars[k])
	body.add_child(HomeKit.label(tr("Stars: %d / %d") % [total, E.CONTRACTS.size() * 3], 22, HomeKit.DIM))
	body.add_child(HomeKit.label(tr("🎖 the officer · 👥 everyone · ⏱ against the clock · 🚚 stop the trucks"), 18, HomeKit.DIM, true))
	for ch in E.LOCATIONS.size():
		var first := ch * E.PER_PLACE
		var open_ch := first <= int(progress.reached)
		body.add_child(home.section(tr(E.LOC_NAMES[E.LOCATIONS[ch]]) + ("" if open_ch else "  🔒")))
		var grid := GridContainer.new()
		grid.columns = 5 if size.x >= 860.0 else 4   # an upright window: five ran off the side
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		for i in range(first, first + E.PER_PLACE):
			var c := E.contract_def(i)
			var open: bool = i <= int(progress.reached)
			var st := int(progress.stars.get(str(i), 0))
			var txt := "%d  %s%s%s\n%s" % [i + 1, GOAL_ICON[c.goal], TOD_ICON[c.tod], "" if c.wx == "clear" else WX_ICON[c.wx], ("★".repeat(st) + "☆".repeat(3 - st)) if open else "🔒"]
			var b := HomeKit.neon_button(txt, HomeKit.BUTTON, 18, 78)
			b.custom_minimum_size.x = 132
			_bare(b, Color("ffd36a") if st == 3 else Color.WHITE, open and st == 0)   # §19f: bare; a line under the next one
			b.disabled = not open
			b.pressed.connect(_pick_contract.bind(i, parts[0]))
			grid.add_child(b)
	home.show_card(parts[0])

func _pick_contract(i: int, card: Control) -> void:
	home.close_card(card)
	home.play_now(_start_contract.bind(i))

# ---------- Armory ----------

func _open_armory() -> void:
	var parts: Array = home.card(tr("🛠 Armory"))
	_fill_armory(parts)
	home.show_card(parts[0])

func _fill_armory(parts: Array) -> void:
	var body: VBoxContainer = parts[1]
	for ch in body.get_children():
		ch.queue_free()
	body.add_child(HomeKit.label(tr("Cash: %d") % int(progress.cash), 28, Color("ffd36a"), false, true))
	body.add_child(HomeKit.label(tr("Win contracts to get paid: a third of the score, half on a first win. Survival pays too."), 18, HomeKit.DIM, true, true))
	if HomeKit.full_access():
		body.add_child(HomeKit.label("★ " + tr("Your prices are 25% lower while you subscribe."), 18, HomeKit.LIME, true, true))
	for key in ["scope", "bipod", "bolt", "supp"]:
		var u: Dictionary = E.UPGRADES[key]
		var lv := clampi(int(progress.kit.get(key, 0)), 0, 3)
		body.add_child(home.section(str(u.name)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var info_l := HomeKit.label(tr(str(u.what)) + "\n" + "■".repeat(lv) + "□".repeat(3 - lv) + "  " + _upgrade_value(key, lv), 20, Color(1, 1, 1, 0.85), true)
		info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info_l)
		var b: Button
		if lv >= 3:
			b = HomeKit.neon_button(tr("Maxed"), HomeKit.BUTTON, 20, 58)
			b.disabled = true
		else:
			var cost := _cost(int(u.cost[lv]))
			b = HomeKit.neon_button(tr("Buy · %d") % cost, HomeKit.GO if int(progress.cash) >= cost else HomeKit.BUTTON, 20, 58)
			b.disabled = int(progress.cash) < cost
			b.pressed.connect(_buy.bind(key, parts))
		_bare(b, HomeKit.LIME)
		b.custom_minimum_size.x = 170
		row.add_child(b)
		body.add_child(row)

## Rifle upgrades are gear: subscribers pay 25% less cash (money model, owner 2026-12-23).
static func _cost(n: int) -> int:
	return int(round(n * 0.75)) if HomeKit.full_access() else n

func _upgrade_value(key: String, lv: int) -> String:
	var u: Dictionary = E.UPGRADES[key]
	match key:
		"scope":
			return tr("up to %dx") % int(u.zoom[lv])
		"bipod":
			return tr("sway %d%%") % int(round(float(u.sway[lv]) * 100.0))
		"bolt":
			return tr("bolt %.2f s") % float(u.bolt[lv])
	return tr("alarm per shot %d%%") % int(round(float(u.alarm[lv]) * 100.0))

func _buy(key: String, parts: Array) -> void:
	var lv := clampi(int(progress.kit.get(key, 0)), 0, 3)
	if lv >= 3:
		return
	var cost := _cost(int(E.UPGRADES[key].cost[lv]))
	if int(progress.cash) < cost:
		return
	progress.cash = int(progress.cash) - cost
	progress.kit[key] = lv + 1
	_save_progress()
	engine.set_kit(progress.kit)
	SoundLib.play(self, "rpg/metal_latch", -6.0)
	_fill_armory(parts)

# ---------- the rifle in view ----------

## Naked eye: the rifle lies along the bottom right, on its bipod, pointing in;
## it kicks back when fired. Muzzle smoke drifts off with the wind (also seen
## at the bottom of the scope).
## The edge of the hide, out of focus: it slides a little against the valley as you look about.
func _draw_lip() -> void:
	if not playing or briefing or not bcam.is_empty() or zoom >= ZOOM_SCOPE:
		return
	var lh := size.x * 1.12 * 110.0 / 400.0
	var push := Vector2((E.W * 0.5 - cam.x) * 0.05 - size.x * 0.06, size.y - lh * 0.52 + (E.H * 0.5 - cam.y) * 0.10 + recoil * 5.0)
	lip_layer.draw_texture_rect(lip_vp.get_texture(), Rect2(push, Vector2(size.x * 1.12, lh)), false)

func _draw_rifle() -> void:
	if not playing or briefing or not bcam.is_empty():
		return
	var s := size
	var scoped := zoom >= ZOOM_SCOPE
	var left: bool = prefs.get("left", false)
	var sx := -1.0 if left else 1.0
	if not scoped:
		# The picture of the 3D rifle (red_mist_rifle.gd), mirrored for the left hand; it jumps back when fired.
		var r := _rifle_rect()
		var tip := _muzzle_screen()
		var dir := Vector2(-sx * 0.25, -1.0).normalized()
		var kick := -dir * recoil * 30.0
		r.position += kick
		tip += kick
		if left:
			rifle_layer.draw_set_transform(Vector2(r.position.x * 2.0 + r.size.x, 0), 0.0, Vector2(-1, 1))
		rifle_layer.draw_texture_rect(rifle_vp.get_texture(), r, false)
		rifle_layer.draw_set_transform(Vector2.ZERO)
		_draw_flash(tip, dir)
		_draw_smoke(tip)
	else:
		var bottom := Vector2(s.x * 0.5, s.y * 0.5 + _scope_radius() * 0.95)
		_draw_flash(bottom, Vector2.UP)
		_draw_smoke(bottom)

## Where the muzzle is on screen at the naked eye (the grade's flash glows there).
func _muzzle_screen() -> Vector2:
	var r := _rifle_rect()
	var m: Vector2 = rifle_vp.muzzle
	return r.position + Vector2(1.0 - m.x if prefs.get("left", false) else m.x, m.y) * r.size

func _rifle_rect() -> Rect2:
	var s := size if size.x > 0.0 else Vector2(1280, 720)
	var side := s.y * 0.98
	var x := s.x - side + 4.0
	return Rect2(s.x - x - side if prefs.get("left", false) else x, s.y - side * 0.90, side, side)

## The muzzle flash: a hot core, a few short flame tongues along the barrel, gone in ~0.15 s.
func _draw_flash(tip: Vector2, dir: Vector2) -> void:
	if muzzle_t <= 0.0:
		return
	var k := muzzle_t
	var n := dir.orthogonal()
	var hot := Color(1.0, 0.92, 0.65, k)
	var warm := Color(1.0, 0.55, 0.15, 0.85 * k)
	_soft_dot(rifle_layer, tip, 90.0 * k, Color(1.0, 0.7, 0.3, 0.5 * k))
	for i in 5:
		var a := (float(i) - 2.0) * 0.45
		var d2 := dir.rotated(a)
		var ln := (70.0 if i == 2 else 34.0) * (0.6 + 0.4 * k)
		var w := 10.0 if i == 2 else 6.0
		rifle_layer.draw_colored_polygon(PackedVector2Array([tip + d2.orthogonal() * w, tip + d2 * ln, tip - d2.orthogonal() * w]), warm)
	rifle_layer.draw_colored_polygon(PackedVector2Array([tip + n * 7.0, tip + dir * 40.0 * k, tip - n * 7.0, tip - dir * 6.0]), hot)
	_soft_dot(rifle_layer, tip, 22.0, Color(1, 1, 0.9, k))

func _draw_smoke(origin: Vector2) -> void:
	for sm in smoke:
		var k: float = sm.t / 1.6
		var p: Vector2 = origin + sm.p + sm.v * sm.t
		# Soft puffs that swell and thin out (a texture: no hard circle edge).
		_soft_dot(rifle_layer, p, 18.0 + k * 70.0, Color(0.85, 0.85, 0.85, 0.42 * (1.0 - k)))

# ---------- flow ----------

func _start_next_contract() -> void:
	if not progress.get("tut_done", false) and int(progress.reached) == 0:
		_start_tutorial()
		return
	_start_contract(mini(int(progress.reached), E.CONTRACTS.size() - 1))

func _start_contract(i: int) -> void:
	_tut_end()
	SaveUtil.delete(SAVE_PATH)
	engine.reset("contract", level, i)
	_begin()

func _start_survival() -> void:
	_tut_end()
	SaveUtil.delete(SAVE_PATH)
	engine.reset("survival", level, 0, randi() % 100000 + 1, _survival_place())
	_begin()

## Survival is played in one of the places the contracts have opened.
func _survival_place() -> String:
	var open := E.chapter_of(int(progress.reached)) + 1
	return E.LOCATIONS[randi() % clampi(open, 1, E.LOCATIONS.size())]

func _start_daily() -> void:
	_tut_end()
	SaveUtil.delete(SAVE_PATH)
	var dt := Time.get_date_dict_from_system()
	var seed := int(dt.year) * 10000 + int(dt.month) * 100 + int(dt.day)
	engine.reset("daily", level, 0, seed)
	_begin()

func _retry() -> void:
	SaveUtil.delete(SAVE_PATH)
	match engine.mode:
		"survival":
			engine.reset("survival", level, 0, randi() % 100000 + 1, engine.loc)
		"daily":
			engine.reset("daily", level, 0, engine.seed_used)
		_:
			engine.reset("contract", level, engine.contract)
	_begin()

func _next_contract() -> void:
	if engine.mode != "contract":
		_retry()
		return
	_start_contract(mini(engine.contract + 1, E.CONTRACTS.size() - 1))

func _begin() -> void:
	tagged.clear()
	lamp_told = false
	banner_t = 0.0                     # nothing shouted over from the contract before
	tags_made = 0
	feed.clear()
	helped = false
	clean_score = 0
	hurt_t = 0.0
	if not tutorial:
		level = int(prefs.get("level", 1))
	end_dialog.visible = false
	results_chip.visible = false
	result_shown = false
	playing = true
	recoil = 0.0
	spotter_t = 0.0
	engine.hold_breath(false)
	engine.set_kit(progress.kit)
	zoom_slider.max_value = _zoom_max()
	bcam = {}
	_pace = 1.0
	smoke.clear()
	_build_world()
	zoom = 1.0
	zoom_target = 1.0
	cam = Vector2(E.W * 0.5, E.H * 0.62)
	_apply_camera()
	if info and info.has_method("start_clock"):
		info.start_clock()
	# [Dec-2026 audit] STANDARDS §6b: failed tries count per contract (result("loss") adds one),
	# so the big show comes only after many tries of the same contract.
	if info and info.has_method("level_start") and engine.mode == "contract" and not tutorial:
		info.level_start("%d_%d" % [engine.level, engine.contract])
	if tutorial:
		_coach_show(0)
	else:
		_briefing()
	_music("play", "calm")

const TOD_NAMES := {"dawn": "Dawn", "day": "Day", "dusk": "Dusk", "night": "Night"}
const WX_NAMES := {"clear": "Clear skies", "fog": "Fog", "snow": "Snow", "rain": "Rain", "dust": "Dust", "storm": "Storm"}

func _briefing() -> void:
	var lines := ""
	if engine.mode == "survival":
		lines = tr("Stop anyone crossing the valley. Three get through and it's over.")
	else:
		match engine.goal:
			"all":
				lines = tr("Take them all down. Nobody may get away. %d targets, %d rounds.") % [engine.count_targets(), engine.ammo]
			"timed":
				lines = tr("Take them all down before the clock runs out: %d seconds. %d targets, %d rounds.") % [int(engine.limit), engine.count_targets(), engine.ammo]
			"convoy":
				lines = tr("Stop the trucks before they leave: shoot the striped fuel tank, or the driver through the cab window. %d rounds.") % engine.ammo
			_:
				lines = tr("Take down the officer (red beret). Once you fire, they all shoot back. %d targets, %d rounds.") % [engine.count_targets(), engine.ammo]
	var civ := 0
	for tg in engine.targets:
		if tg.civ:
			civ += 1
	if civ > 0:
		lines += "\n" + tr("Civilians in hi-vis vests are about: don't hit them.")
	var wind_txt := tr("No wind (Easy).")
	if level > 0:
		wind_txt = tr("Calm.") if absf(engine.wind) < 0.5 else (tr("Wind %.1f m/s from the left.") if engine.wind > 0.0 else tr("Wind %.1f m/s from the right.")) % absf(engine.wind)
		if engine.gust > 1.3:
			wind_txt += " " + tr("Gusty.")
	brief_title.text = _job_title()
	brief_sub.text = "%s %s  ·  %s %s  ·  %s" % [TOD_ICON[engine.tod], tr(TOD_NAMES[engine.tod]), WX_ICON[engine.wx], tr(WX_NAMES[engine.wx]), tr(E.LEVELS[level])]
	brief_text.text = lines + "\n" + wind_txt
	if engine.mode == "contract":
		var st := int(progress.stars.get(str(engine.contract), 0))
		if st > 0:
			brief_text.text += "\n" + tr("Your best: %s") % ("★".repeat(st) + "☆".repeat(3 - st))
	brief_panel.visible = true
	briefing = true

func _on_begin() -> void:
	brief_panel.visible = false
	briefing = false
	_wind_sound(true)
	_hint(tr("Pinch (or tap) to look through the scope."), 3.5)
	if engine.mode != "survival" and not tutorial:
		_hint(tr("A shot in the quiet starts a firefight. Fire while something loud sounds and nobody hears it."), 7.0)

func _on_pause() -> void:
	engine.hold_breath(false)
	home.pause()

func _go_home() -> void:
	_tut_end()
	home.go_home()

func _see_valley() -> void:
	end_dialog.visible = false
	results_chip.visible = true

func _show_results_again() -> void:
	results_chip.visible = false
	end_dialog.visible = true

func _show_result() -> void:
	result_shown = true
	playing = false
	_wind_sound(false)
	engine.hold_breath(false)
	SaveUtil.delete(SAVE_PATH)
	zoom_target = 1.0
	zoom = 1.0
	_update_rain_loop()
	var won: bool = engine.won
	var lines: Array = []
	lines.append(tr("Score: %d") % engine.score)
	if engine.mode == "survival":
		lines.append(tr("Targets down: %d") % engine.kills)
	else:
		lines.append(tr("Targets down: %d of %d") % [engine.kills, engine.count_targets()])
		if engine.trucks_total() > 0:
			lines.append(tr("Trucks stopped: %d of %d") % [engine.stopped, engine.trucks_total()])
	lines.append(tr("Accuracy: %d%%") % int(round(engine.accuracy() * 100.0)))
	if engine.heads > 0:
		lines.append(tr("Headshots: %d") % engine.heads)
	if engine.longest > 0.0:
		lines.append(tr("Longest shot: %d m") % int(engine.longest))
	var stars := 0
	match engine.mode:
		"survival":
			end_title.text = tr("RUN OVER")
			end_title.add_theme_color_override("font_color", ACCENT)
		_:
			stars = mini(engine.stars(), 1) if helped else engine.stars()
			end_title.text = tr("CONTRACT COMPLETE") if won else tr("CONTRACT FAILED")
			end_title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55) if won else ACCENT)
			if won:
				lines.insert(0, "★".repeat(stars) + "☆".repeat(3 - stars))
			else:
				lines.insert(0, _fail_text())
	if helped:
		lines.append(tr("Spotter used: 1 star at most, best score from before it.") if engine.mode != "survival" else tr("Spotter used: best score from before it."))
	cash_won = _pay(won)
	if cash_won > 0:
		lines.append(tr("Pay: +%d") % cash_won + "  ·  " + tr("Cash: %d") % int(progress.cash))
	if size.y < 620.0:   # a low window (large text): only what matters, on fewer lines
		lines = [lines[0], lines[1]] + ([lines[-2]] if helped and cash_won > 0 else []) + [lines[-1]]
	end_msg.add_theme_font_size_override("font_size", 19 if size.y < 620.0 else 24)
	end_title.add_theme_font_size_override("font_size", 22 if size.y < 620.0 else 34)   # 44 broke CONTRACT in two on the docked card
	for b in [next_btn, again_btn, see_btn, _find_button(end_dialog, tr("🏠 %s Home") % tr(HELP.TITLE))]:
		b.custom_minimum_size = Vector2(230, 42) if size.y < 620.0 else Vector2(260, 58)
		b.add_theme_font_size_override("font_size", 19 if size.y < 620.0 else 24)
	hint_t = 0.0
	hint.visible = false
	end_msg.text = "\n".join(lines)
	next_btn.visible = engine.mode == "contract" and won and engine.contract < E.CONTRACTS.size() - 1
	if next_btn.visible:   # §19f: one box, the main step
		if again_btn.has_node("PlayPlate"):   # the scope belongs to the main step only
			again_btn.get_node("PlayPlate").free()
		_bare(again_btn, Color.WHITE)
	else:
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			again_btn.remove_theme_stylebox_override(st)
		home.dress_play.call_deferred(again_btn)
	_record(won, stars)
	end_dialog.visible = true
	_music("stop", "")
	SoundLib.play(self, "jingles/win_succeeded" if won else "jingles/lose_failed", -6.0)

func _fail_text() -> String:
	match engine.reason:
		"civilian":
			return tr("You hit a civilian.")
		"hit":
			return tr("They found your hide: you were hit too often.")
		"time":
			return tr("Time ran out.")
		"convoy":
			return tr("A truck got away.")
		"escaped":
			return tr("The officer got away.") if engine.goal == "officer" else tr("One of them got away.")
	return tr("Out of rounds.")

## Cash for the Armory: a won contract pays a third of its score (half on a first
## win), a survival run a sixth of its score.
func _pay(won: bool) -> int:
	var c := 0
	match engine.mode:
		"survival":
			c = engine.score / 6
		_:
			if won:
				var first: bool = engine.mode == "contract" and int(progress.stars.get(str(engine.contract), 0)) == 0
				c = engine.score / (2 if first else 3)
	progress.cash = int(progress.get("cash", 0)) + c
	_save_progress()
	return c

func _record(won: bool, stars: int) -> void:
	if engine.mode == "contract" and won:
		var key := str(engine.contract)
		progress.stars[key] = maxi(int(progress.stars.get(key, 0)), stars)
		progress.reached = maxi(int(progress.reached), mini(engine.contract + 1, E.CONTRACTS.size() - 1))
		if engine.contract == E.CONTRACTS.size() - 1:
			progress["all_done"] = true
		_save_progress()
	if info == null:
		return
	info.add("Games played")
	if tags_made > 0:
		info.add("Targets tagged", tags_made)
	tags_made = 0
	if engine.kills > 0:
		info.add("Targets down", engine.kills)
	if engine.heads > 0:
		info.add("Headshots", engine.heads)
	if engine.stopped > 0:
		info.add("Trucks stopped", engine.stopped)
	if engine.longest > 0.0 and not helped:
		info.high("Longest shot (m)", int(engine.longest))
	var best: int = clean_score if helped else engine.score   # with the Spotter: the points from before it
	if best > 0:
		info.best("Best score", best)
	match engine.mode:
		"survival":
			if best > 0:
				info.best("Survival best", best)
		"daily":
			info.result("win" if won else "loss")
		_:
			info.result("win" if won else "loss")
			var done := 0
			var total := 0
			for k in progress.stars:
				if int(progress.stars[k]) > 0:
					done += 1
				total += int(progress.stars[k])
			info.high("Contracts done", done)
			info.high("Contract stars", total)
			if won and stars == 3:
				info.add("Perfect contracts")
	if won and info.has_method("celebrate"):
		info.celebrate(tr("Contract complete!"))

# ---------- shooting ----------

func _fire() -> void:
	if not playing or engine.over:
		return
	if zoom < ZOOM_SCOPE:
		return
	if not engine.can_fire():
		if engine.ammo == 0 and engine.mag <= 0:
			_hint(tr("Out of rounds"), 1.5)
		return
	var aim := _aim_world()
	var lased := _lased_range()
	var r: Dictionary = engine.fire(aim, lased)
	if r.is_empty():
		return
	recoil = 1.0
	shake = 0.6
	muzzle_t = 1.0 if int(progress.kit.get("supp", 0)) < 2 else 0.45  # a suppressor hides most of the flash
	birds_scatter = 1.0 if int(progress.kit.get("supp", 0)) < 2 else 0.5
	_play_shot()
	view.fx.shot(muzzle_t)
	_kick_up(size.x * 0.5, 0.55)
	for k in 7:
		smoke.append({"p": Vector2(randf_range(-20.0, 20.0), randf_range(-10.0, 10.0)), "v": Vector2(randf_range(-30.0, 30.0) + engine.wind * 25.0, randf_range(-70.0, -30.0)), "t": 0.0})
	if _bullet_cam_worthy(r):
		bcam = {"at": View.at(r.impact.x, r.impact.y, float(r.d)), "tof": float(r.tof), "t": 0.0, "id": int(r.id), "d": float(r.d), "after": 0.0,
			"slow": float(r.tof) / clampf(1.2 + float(r.d) / 500.0, 1.6, 3.0), "z0": zoom, "cam0": cam, "hold": -1.0}
	get_tree().create_timer(0.45, false).timeout.connect(_bolt_sound)
	_vibrate(45)
	if tutorial:
		tut_fired = true
	tracers.append({"from": aim + Vector2(0, 30.0 * E.MIL), "to": r.impact, "t": 0.0, "tof": float(r.tof)})
	if r.kind == "miss" and float(r.d) > 0.0:
		get_tree().create_timer(float(r.tof), false).timeout.connect(_add_effect.bind(_struck(r), r.impact, float(r.d), 0.9))
		if r.get("blocked", false):
			_float_text(tr("Blocked"), r.impact)
			var iron: bool = _struck(r) == "spark"
			get_tree().create_timer(float(r.tof), false).timeout.connect(func(): SoundLib.play(self, "impact/metal_heavy" if iron else "impact/wood_medium", -10.0))
	if engine.ammo == 0 and engine.mag <= 0:
		_hint(tr("Last round fired"), 1.5)
	elif engine.mag <= 0:
		_hint(tr("Reloading…"), 1.2)

## What a stray bullet throws up: sparks off iron, splinters, stone dust, water or earth.
func _struck(r: Dictionary) -> String:
	if not r.get("blocked", false):
		return "splash" if view.wet_at(r.impact.x, float(r.d)) else "puff"
	match str(r.get("what", "")):
		"containers", "tank", "truck", "jeep", "railcar", "ship", "watertower", "wreck":
			return "spark"
		"cabin", "hut", "barn", "stilt", "station":
			return "wood"
		"sandbags", "tent":
			return "puff"
	return "stone"

## Headshots, long shots (500 m and more), the officer, and the shot that
## finishes a contract ride the bullet in, unless Options turned it off.
func _bullet_cam_worthy(r: Dictionary) -> bool:
	if int(prefs.get("bulletcam", 0)) == 1 or r.get("kind", "") != "target":
		return false
	var tg := _target(int(r.id))
	return bool(r.head) or float(r.d) >= 500.0 or bool(tg.get("primary", false)) or engine.targets_left() == 0

func _bolt_sound() -> void:
	SoundLib.play(self, "rpg/metal_latch", -10.0)
	get_tree().create_timer(0.25, false).timeout.connect(func(): SoundLib.play(self, "rpg/metal_click", -10.0))

## The rifle report, made in code (0 bytes): a crack, a thump and the valley's echo.
func _play_shot() -> void:
	var sfx = get_node_or_null("/root/Sfx")
	if sfx == null or not sfx.has_method("play_stream"):
		return
	if shot_sound == null:
		shot_sound = _make_shot()
	var supp := int(progress.kit.get("supp", 0))
	sfx.play_stream(shot_sound, -4.0 - supp * 4.0, randf_range(0.95, 1.05) - supp * 0.08, "game")

## The game's own sounds, synthesized once (no files; the approach and the recipes
## come from The Hunt): a rifle crack with three valley echoes, a heartbeat, a breath
## and a wind loop. The shared library has no gunshot.
static func _make_shot() -> AudioStreamWAV:
	var rate := 22050
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var n := int(rate * 2.2)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var tt := float(i) / rate
		var noise := r.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.12
		lp2 += (noise - lp2) * 0.03
		var crack := noise * exp(-tt * 70.0)
		var boom := lp * exp(-tt * 9.0) * 2.2 + sin(tt * TAU * 55.0) * exp(-tt * 12.0) * 0.6
		var v := crack * 0.9 + boom
		for e in [[0.38, 0.32], [0.86, 0.16], [1.35, 0.07]]:
			var te: float = tt - e[0]
			if te > 0.0:
				v += lp2 * exp(-te * 5.0) * 3.0 * float(e[1])
		buf[i] = v
	return _wav(buf, rate)

static func _make_beat() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.5)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var tt := float(i) / rate
		var v := sin(tt * TAU * 48.0) * exp(-tt * 28.0)
		if tt > 0.16:
			v += 0.7 * sin((tt - 0.16) * TAU * 44.0) * exp(-(tt - 0.16) * 30.0)
		buf[i] = v * 0.9
	return _wav(buf, rate)

static func _make_breath() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.7)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 78
	var lp := 0.0
	for i in n:
		var tt := float(i) / rate
		lp += (r.randf_range(-1.0, 1.0) - lp) * 0.25
		buf[i] = lp * sin(PI * tt / 0.7) * 0.8
	return _wav(buf, rate)

static func _make_wind() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 4
	var buf := PackedFloat32Array()
	buf.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var lp := 0.0
	for i in n:
		var tt := float(i) / rate
		lp += (r.randf_range(-1.0, 1.0) - lp) * 0.02
		buf[i] = lp * (0.6 + 0.4 * sin(tt * TAU * 0.25)) * 2.5  # gusts that loop in whole cycles
	var w := _wav(buf, rate)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w

static func _wav(buf: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var peak := 0.001
	for v in buf:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i] / peak * 0.9, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w

func _play(stream: AudioStream, db: float, pitch: float = 1.0) -> void:
	var sfx = get_node_or_null("/root/Sfx")
	if sfx and stream and sfx.has_method("play_stream"):
		sfx.play_stream(stream, db, pitch, "game")

## The heart you can hear while holding your breath (or racing after shots), the
## breath let out after a gasp.
func _body_sounds() -> void:
	if not playing or briefing or not bcam.is_empty() or engine.over:
		return
	if snd_beat == null:
		snd_beat = _make_beat()
		snd_breath = _make_breath()
	var beat := fposmod(engine.t * engine.heart / 60.0, 1.0)
	if beat < last_beat and (engine.holding or engine.heart > 95.0):
		_play(snd_beat, -16.0 if engine.holding else -20.0)
	last_beat = beat
	if engine.gasp_t > 0.0 and not was_gasping:
		_play(snd_breath, -10.0, 0.9)
	was_gasping = engine.gasp_t > 0.0

## What can be heard now: the sound that covers a shot, the same one the card under the pause button names.
func _noise_sounds() -> void:
	if noise == null:
		noise = NoiseCover.new()
		add_child(noise)
	var now: Dictionary = {} if engine.over or briefing or engine.mode == "survival" else engine.cover_now()
	var kind := str(now.get("kind", ""))
	var thunder := kind == "thunder"
	if thunder and not _thunder_was:
		flash = 1.0
		bolt = Vector2(randf_range(150.0, 2250.0), randf())
		view.bolt(bolt)
		SoundLib.play(self, "scifi/low_frequency_explosion", -8.0, "game", 0.5)
	_thunder_was = thunder
	noise.play(kind, float(now.get("left", 0.0)))

## A wind loop, louder in stronger wind (made once, from The Hunt's recipe).
func _wind_sound(on: bool) -> void:
	if is_instance_valid(wind_player):
		wind_player.queue_free()
	wind_player = null
	if not on or get_node_or_null("/root/Sfx") == null:
		return
	var db := -28.0
	var settings = get_node_or_null("/root/Settings")
	if settings and settings.has_method("group_db"):
		var extra = settings.group_db("game")
		if extra == null:
			return
		db += float(extra)
	wind_player = AudioStreamPlayer.new()
	wind_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	wind_player.stream = _make_wind()
	wind_player.volume_db = db + absf(engine.wind) * 1.0
	add_child(wind_player)
	wind_player.play()

func _vibrate(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(ms)

func _music(what: String, style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if what == "play":
		m.play(style, self, 1, 2.0)
	elif m.has_method("stop"):
		m.stop(1.5)

# ---------- input ----------

func _on_hold(on: bool) -> void:
	if playing:
		engine.hold_breath(on)

## The scope's top zoom: 12x, more with the Armory's scope upgrades.
func _zoom_max() -> float:
	return float(E.UPGRADES.scope.zoom[clampi(int(progress.kit.get("scope", 0)), 0, 3)])

func _on_zoom_slider(v: float) -> void:
	zoom_target = clampf(v, ZOOM_MIN, _zoom_max())

func _set_zoom(z: float) -> void:
	zoom_target = clampf(z, ZOOM_MIN, _zoom_max())
	if z >= ZOOM_SCOPE and zoom < ZOOM_SCOPE:
		hint_t = minf(hint_t, 0.4)     # "tap to look through the scope" has done its work

## Fingers: one drags the view, two pinch the zoom. A short tap fires (through the
## scope) or looks through the scope at that spot (naked eye). Taps come from the
## mouse events Android makes of the first finger (CLAUDE.md: never ScreenTouch for taps).
func _input(event: InputEvent) -> void:
	if not playing or engine.over or get_tree().paused:
		return
	if coaching:
		if (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A) \
				or (event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]):
			get_viewport().set_input_as_handled()
			_coach_next()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
		else:
			fingers.erase(event.index)
		if fingers.size() >= 2:
			gesture_multi = true
			var pts: Array = fingers.values()
			pinch_d0 = maxf(20.0, (pts[0] as Vector2).distance_to(pts[1]))
			pinch_z0 = zoom_target
		if fingers.is_empty():
			call_deferred("_end_multi")
	elif event is InputEventScreenDrag:
		fingers[event.index] = event.position
		if fingers.size() >= 2 and pinch_d0 > 0.0:
			var pts: Array = fingers.values()
			var dd := (pts[0] as Vector2).distance_to(pts[1])
			_set_zoom(pinch_z0 * dd / pinch_d0)
			zoom = zoom_target
	elif event is InputEventMagnifyGesture:
		_set_zoom(zoom_target * event.factor)
	elif event is InputEventJoypadButton:
		_pad_button(event)
	elif event is InputEventJoypadMotion:
		_pad_axis(event)
	elif event is InputEventKey:
		if event.keycode in [KEY_SPACE, KEY_SHIFT]:
			key_hold = event.pressed
			engine.hold_breath(key_hold or mouse_hold or pad_hold or hold_btn.button_pressed)
		elif event.pressed and event.keycode in [KEY_ENTER, KEY_F]:
			_fire()
		elif event.pressed and not event.echo and event.keycode == KEY_T:
			_tag()
		elif event.pressed and event.keycode in [KEY_EQUAL, KEY_KP_ADD]:
			_set_zoom(zoom_target * 1.25)
		elif event.pressed and event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			_set_zoom(zoom_target / 1.25)

## PC controller layout (gamepad + keyboard). Sticks / arrows / WASD aim (slower the
## more you zoom), RT or A fires, LT / B / X holds breath, bumpers (or D-pad up/down) zoom.
const PAD_DEAD := 0.2
const PAD_SPEED := 700.0  # screen px per second at full deflection

func _pad_aim(delta: float) -> void:
	var v := Vector2.ZERO
	for dev in Input.get_connected_joypads():
		for pair in [[JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y], [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]]:
			var a := Vector2(Input.get_joy_axis(dev, pair[0]), Input.get_joy_axis(dev, pair[1]))
			if a.length() > PAD_DEAD:
				v += a * ((a.length() - PAD_DEAD) / (1.0 - PAD_DEAD))
	var kx := int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var ky := int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	v += Vector2(kx, ky)
	if v == Vector2.ZERO or briefing or coaching or not bcam.is_empty():
		return
	v = v.limit_length(1.0)
	v.y *= _ysign()
	cam += v * PAD_SPEED * delta / _scale()

func _pad_button(e: InputEventJoypadButton) -> void:
	match e.button_index:
		JOY_BUTTON_A:
			if e.pressed:
				if zoom_target >= ZOOM_SCOPE and bcam.is_empty():
					_fire()
				else:
					_on_tap(size * 0.5)
		JOY_BUTTON_Y:
			if e.pressed:
				_tag()
		JOY_BUTTON_B, JOY_BUTTON_X:
			pad_hold = e.pressed
			engine.hold_breath(key_hold or mouse_hold or pad_hold or hold_btn.button_pressed)
		JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_UP:
			if e.pressed:
				_set_zoom(zoom_target * 1.25)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_DOWN:
			if e.pressed:
				_set_zoom(zoom_target / 1.25)

func _pad_axis(e: InputEventJoypadMotion) -> void:
	if e.axis == JOY_AXIS_TRIGGER_RIGHT:
		var down := e.axis_value > 0.5
		if down and not pad_fire_down:
			if zoom_target >= ZOOM_SCOPE and bcam.is_empty():
				_fire()
			else:
				_on_tap(size * 0.5)
		pad_fire_down = down
	elif e.axis == JOY_AXIS_TRIGGER_LEFT:
		pad_hold = e.axis_value > 0.3
		engine.hold_breath(key_hold or mouse_hold or pad_hold or hold_btn.button_pressed)

func _end_multi() -> void:
	if fingers.is_empty():
		gesture_multi = false
		pinch_d0 = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if not playing or engine.over:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					_set_zoom(zoom_target * 1.15)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_set_zoom(zoom_target / 1.15)
			MOUSE_BUTTON_RIGHT:
				mouse_hold = event.pressed
				engine.hold_breath(key_hold or mouse_hold or pad_hold or hold_btn.button_pressed)
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					pressing = true
					dragged = false
					press_pos = event.position
					drag_last = event.position
					press_ms = Time.get_ticks_msec()
					if fingers.size() < 2:
						gesture_multi = false
				elif pressing:
					pressing = false
					var quick := Time.get_ticks_msec() - press_ms <= TAP_MS
					if not dragged and quick and not gesture_multi:
						_on_tap(event.position)
	elif event is InputEventMouseMotion and pressing and not gesture_multi and fingers.size() < 2:
		var delta: Vector2 = event.position - drag_last
		drag_last = event.position
		if not dragged and event.position.distance_to(press_pos) > TAP_PX:
			dragged = true
		if dragged:
			# The aim follows the finger: drag right, the gun turns right; up is up.
			cam += Vector2(delta.x, delta.y * _ysign()) / _scale()

func _on_tap(p: Vector2) -> void:
	if not bcam.is_empty():
		# Skip: let the bullet land at full speed and hand back the scope.
		var left := maxf(0.0, float(bcam.tof) - float(bcam.t))
		_end_bullet_cam()
		engine.step(left + 0.01)
		_handle_events()
		view.sync(0.02)
		return
	if briefing or coaching:
		return
	if zoom_target < ZOOM_SCOPE:
		# Naked eye: look through the scope where the tap was.
		cam = _aim_world() + (p - size * 0.5) / _scale()
		_set_zoom(4.0)
		return
	# Through the scope a tap no longer fires on a touch screen (FIRE does); a mouse click still does.
	if not DisplayServer.is_touchscreen_available():
		_fire()

# ---------- helps (STANDARDS §17) ----------

func _help_spotter() -> bool:
	if not playing or engine.over or _spotter_target().is_empty():
		return false
	spotter_t = 20.0
	if not helped:
		helped = true
		clean_score = engine.score
	_hint(tr("Spotter: put the reticle on the red diamond"), 3.0)
	return true

func _on_spotter() -> void:
	home.try_help(_help_spotter)

# ---------- save / progress ----------

func _save_game() -> void:
	if not playing or engine == null or tutorial:   # the tutorial is no contract to come back to
		return
	if engine.over:
		if not result_shown:   # left in the slow motion after the last shot: the result still counts
			bcam = {}
			_show_result()
		return
	SaveUtil.write(SAVE_PATH, {"engine": engine.to_dict(), "cam": [cam.x, cam.y], "zoom": zoom_target,
		"tagged": tagged.keys(), "tags_made": tags_made, "helped": helped, "clean_score": clean_score, "spotter_t": spotter_t})

func _load_saved_game() -> void:
	_tut_end()
	var data = SaveUtil.read(SAVE_PATH)
	if data == null or not data.has("engine"):
		_start_next_contract()
		return
	engine.from_dict(data.engine)
	if engine.over:
		_start_next_contract()
		return
	level = engine.level
	_begin_resumed(data)

func _begin_resumed(data: Dictionary) -> void:
	end_dialog.visible = false
	results_chip.visible = false
	result_shown = false
	playing = true
	briefing = false
	brief_panel.visible = false
	tagged.clear()
	lamp_told = false
	banner_t = 0.0                     # nothing shouted over from the contract before
	for id in data.get("tagged", []):
		tagged[int(id)] = true
	tags_made = int(data.get("tags_made", 0))
	helped = bool(data.get("helped", false))
	clean_score = int(data.get("clean_score", 0))
	spotter_t = float(data.get("spotter_t", 0.0))
	bcam = {}
	_pace = 1.0
	engine.set_kit(progress.kit)
	zoom_slider.max_value = _zoom_max()
	_build_world()
	var c: Array = data.get("cam", [E.W * 0.5, E.H * 0.6])
	cam = Vector2(float(c[0]), float(c[1]))
	zoom_target = float(data.get("zoom", 1.0))
	zoom = zoom_target
	_apply_camera()
	_banner(_job_title())
	_wind_sound(true)
	_music("play", "calm")

func _resume_text() -> String:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null or not data.has("engine"):
		return ""
	var e: Dictionary = data.engine
	var place: String = tr(E.LOC_NAMES.get(str(e.get("loc", "alpine")), ""))
	match str(e.get("mode", "contract")):
		"survival":
			return tr("♾ Survival · %s") % place + "  " + tr("Score %d") % int(e.get("score", 0))
		"daily":
			return tr("📅 Daily · %s") % place
	return tr("Contract %d · %s") % [int(e.get("contract", 0)) + 1, place]

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		progress.reached = int(d.get("reached", 0))
		progress.stars = d.get("stars", {})
		progress["all_done"] = bool(d.get("all_done", false))
		progress["tut_done"] = bool(d.get("tut_done", false))   # saved but never read back until 2026-12-24
		progress["cash"] = int(d.get("cash", 0))
		progress["kit"] = d.get("kit", {}) if d.get("kit", {}) is Dictionary else {}
	var p = SaveUtil.read(PREFS_PATH)
	if p is Dictionary:
		for k in p:
			prefs[k] = p[k]

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()

## [Dec-2026 audit] CloudSave: the copy with more contracts reached wins, then more stars
## (30 contracts x 3 stars < 100). A pulled copy is re-read by _load_progress.
func _cloud_score(d: Dictionary) -> int:
	var total := 0
	var st = d.get("stars", {})
	if st is Dictionary:
		for k in st:
			total += int(st[k])
	# same contracts and stars: the copy that earned more (cash in hand plus what the rifle cost)
	var worth := int(d.get("cash", 0))
	var kit = d.get("kit", {})
	if kit is Dictionary:
		for k in kit:
			if E.UPGRADES.has(k):
				for lv in clampi(int(kit[k]), 0, 3):
					worth += int(E.UPGRADES[k].cost[lv])
	return (int(d.get("reached", 0)) * 100 + total) * 1000000 + clampi(worth, 0, 999999)


# ---------- tutorial (the intro level) ----------
# Easy contract 1 with a coach card per HUD element: a spotlight on the thing, a few
# words, Next. The last step is one practice shot. Nothing is paid or recorded.

func _start_tutorial() -> void:
	SaveUtil.delete(SAVE_PATH)
	tutorial = true
	tut_level = level
	level = 0
	engine.reset("contract", 0, 0)
	_begin()

func _tut_end() -> void:
	if not tutorial:
		return
	tutorial = false
	playing = false   # nothing of it is kept
	coaching = false
	tut_fired = false
	if coach:
		coach.visible = false
	level = int(prefs.get("level", tut_level))

func _tut_steps() -> Array:
	var s := size
	var left: bool = prefs.get("left", false)
	var gx := _status_rect().position.x + 46.0
	return [
		{"t": "Welcome to Red Mist. This is a quick tour of the screen. Tap Next (or press Enter / the A button) to go on.", "r": Rect2()},
		{"t": "Top left: the job, what is left to do, and your score. The bar under it is the ALARM: shots and near misses fill it, and when it is full the officer runs.", "r": Rect2(16, 24, 460, 82)},
		{"t": "Top right: the WIND arrow and speed (it points where the wind blows to), and the RANGE to whatever is under the reticle once you look through the scope.", "r": Rect2(s.x - 400, 24, 384, 84)},
		{"t": "The green ring (in the bottom card) is your BREATH. The white dot goes round with each breath; the green part is the pause after breathing out. Fire there: the aim goes still and the ring on the reticle turns green. The heart number is your pulse: it climbs with every shot and makes the aim shake more.", "r": Rect2(gx - 46, s.y - CARD_H - 16.0, 96, CARD_H)},
		{"t": "HOLD BREATH freezes the breathing for about 3 seconds of steady aim, then the shakes start, and at 6 seconds you gasp. On PC: hold Space or the right mouse button. On a controller: hold the left trigger, B or X.", "r": Rect2(hold_btn.position, hold_btn.size)},
		{"t": "ROUNDS: the cartridges are the rounds in the magazine; the number after the + is what is left in your pack. After the last round in the magazine you reload.", "r": _status_rect()},
		{"t": "HEALTH: once the alarm is high, the guards still standing shoot back at your hide. Take them down or wait for the alarm to drop: your health comes back while it is low.", "r": _status_rect()},
		{"t": "RADAR: you sit in the middle, the valley is ahead. The cone is what you are looking at; tagged enemies, the objective and the noise generator show on it. The word under it says if they know you are there.", "r": _radar_rect()},
		{"t": "FIRE shoots at the centre of the reticle. TAG marks whatever is under the reticle: a tagged enemy stays marked even behind cover, shows his weapon, alert state and range, and is worth 25% more. Scan the valley and tag them first.", "r": Rect2(tag_btn.position, tag_btn.size).merge(Rect2(fire_btn.position, fire_btn.size)).grow(8)},
		{"t": "A running generator (green light, smoke) masks the sound of your shots: fire while it runs and the alarm barely moves. Gas bottles and red drums explode. A lookout lies far out on every map: a hard bonus shot.", "r": Rect2()},
		{"t": "The ZOOM bar looks through the scope. Slide it up, pinch, or use the mouse wheel, + / -, the bumpers or D-pad up / down. Zoomed out you look around the valley; zoomed in, press FIRE.", "r": Rect2(zoom_slider.position - Vector2(10, 34), zoom_slider.size + Vector2(20, 44))},
		{"t": "PAUSE stops the game; Resume on the Landing carries on the same contract.", "r": Rect2(pause_btn.position - Vector2(8, 8), pause_btn.size + Vector2(16, 16))},
		{"t": "CONTROLS\nTouch: drag to aim (the gun follows your finger), pinch to zoom, FIRE to shoot, TAG to mark.\nMouse: drag or the arrow keys / WASD to aim, wheel to zoom, left click or Enter to fire, T to tag, right click or Space to hold breath.\nController: sticks aim, RT or A fires, Y tags, LT / B / X holds breath, LB / RB zoom out / in, D-pad up / down zoom.\nOptions can flip the up / down direction.", "r": Rect2()},
		{"t": "Your turn. Zoom in on the guard in the valley, breathe out, and when the ring goes green take ONE shot. Then we are done.", "r": Rect2()},
		{"t": "Good shooting. Easy mode has no drop or wind; Normal and Hard add them. Tap Finish to go back, then start your first contract.", "r": Rect2()},
	]

func _build_coach() -> void:
	coach = Control.new()
	coach.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coach.mouse_filter = Control.MOUSE_FILTER_STOP
	coach.visible = false
	coach.draw.connect(_draw_coach)
	add_child(coach)
	coach_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.05, 0.94)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(2)
	sb.border_color = Color(ACCENT, 0.8)
	sb.set_content_margin_all(18)
	coach_card.add_theme_stylebox_override("panel", sb)
	coach.add_child(coach_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	coach_card.add_child(box)
	coach_text = HomeKit.label("", 22, Color(0.96, 0.96, 0.98), false, true)
	coach_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coach_text.custom_minimum_size = Vector2(520, 0)
	box.add_child(coach_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var skip := HomeKit.neon_button(tr("Skip tutorial"), HomeKit.BUTTON, 20, 52)
	skip.pressed.connect(_coach_skip)
	_bare(skip, Color.WHITE)
	skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(skip)
	coach_next = HomeKit.neon_button(tr("Next"), HomeKit.GO, 22, 52)
	coach_next.pressed.connect(_coach_next)
	coach_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(coach_next)

func _coach_show(i: int) -> void:
	var steps := _tut_steps()
	tut_step = clampi(i, 0, steps.size() - 1)
	var last := tut_step == steps.size() - 1
	var practice := tut_step == steps.size() - 2
	coach_text.text = _tr_lines(String(steps[tut_step].t))
	coach_next.text = tr("Finish") if last else (tr("Start practice") if practice else tr("Next"))
	coaching = true
	coach.visible = true
	move_child(coach, -1)
	engine.hold_breath(false)
	coach.queue_redraw()
	coach_card.reset_size()
	await get_tree().process_frame
	if not coach.visible:
		return
	# Park the card on the side away from the spotlight.
	var r: Rect2 = steps[tut_step].r
	var cs := coach_card.size
	var y := size.y * 0.5 - cs.y * 0.5
	if r.size != Vector2.ZERO:
		y = size.y - cs.y - 30.0 if r.position.y + r.size.y * 0.5 < size.y * 0.5 else 30.0
	coach_card.position = Vector2((size.x - cs.x) * 0.5, clampf(y, 10.0, maxf(10.0, size.y - cs.y - 10.0)))

func _tr_lines(t: String) -> String:
	var out := []
	for l in t.split("\n"):
		out.append(tr(l))
	return "\n".join(out)

func _coach_next() -> void:
	var steps := _tut_steps()
	if tut_step >= steps.size() - 1:
		progress["tut_done"] = true
		_save_progress()
		_go_home()
		return
	if tut_step == steps.size() - 2:
		# Practice: hand the world back until the shot is fired.
		coaching = false
		coach.visible = false
		_set_zoom(4.0)
		_hint(tr("Look through the scope, breathe out, then fire."), 5.0)
		return
	_coach_show(tut_step + 1)

func _coach_skip() -> void:
	progress["tut_done"] = true
	_save_progress()
	_go_home()

func _draw_coach() -> void:
	var s := size
	var steps := _tut_steps()
	var r: Rect2 = steps[clampi(tut_step, 0, steps.size() - 1)].r
	var dim := Color(0, 0, 0, 0.62)
	if r.size == Vector2.ZERO:
		coach.draw_rect(Rect2(Vector2.ZERO, s), dim)
		return
	# Dim everything except the spotlight.
	coach.draw_rect(Rect2(0, 0, s.x, r.position.y), dim)
	coach.draw_rect(Rect2(0, r.end.y, s.x, s.y - r.end.y), dim)
	coach.draw_rect(Rect2(0, r.position.y, r.position.x, r.size.y), dim)
	coach.draw_rect(Rect2(r.end.x, r.position.y, s.x - r.end.x, r.size.y), dim)
	var pulse := 0.6 + 0.4 * sin(anim_t * 5.0)
	coach.draw_rect(r, Color(1.0, 0.85, 0.3, pulse), false, 3.0)

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_brief() -> void:
	home.play_now(_start_contract.bind(0))

func review_play() -> void:
	_on_begin()

func review_result() -> void:
	engine._end(true, "done")
	_show_result()

func review_tutorial() -> void:
	home.play_now(_start_tutorial)

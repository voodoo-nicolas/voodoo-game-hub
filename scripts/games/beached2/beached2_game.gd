extends Control

const IntroFilm = preload("res://scripts/games/beached2/intro_film.gd")

## Beached (codename beached2) in the hub: the Landing (Landing kit) and the island under it.
## Design: the owner's docs on Drive "viral game hub/beached2" (GDD, CRAFTING, QUESTS, DIALOGUE, KICKOFF);
## data: games/beached2/data/*.json; what was decided where the docs are silent: docs/beached2/DECISIONS.md.
##
## Layers: sky (beached2_skyview.gd, canvas layer -2) -> the island (beached2_world.gd, canvas layer -1 with
## the day/night CanvasModulate and the fire light) -> HUD (this node) -> the kit (Landing, pause).
## Time: the game clock is the real clock (+ the debug panel's offset and speed). `_process` advances the
## engine online; a gap of more than a few seconds (app closed, Landing or pause shown) is caught up
## offline (chill rules) and the journal shows what Johnny did while you were away.

const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + look, copied into this game's folder by `hub.py sync`.
const Grade = preload("res://scripts/games/beached2/beached2_grade.gd")
const HomeKit = preload("res://scripts/games/beached2/home_kit.gd")
const HELP = preload("res://scripts/games/beached2/beached2_help.gd")
const Engine_ = preload("res://scripts/games/beached2/beached2_engine.gd")
const D = preload("res://scripts/games/beached2/beached2_data.gd")
const Quests = preload("res://scripts/games/beached2/beached2_quests.gd")
const Eggs = preload("res://scripts/games/beached2/beached2_eggs.gd")
const Watch = preload("res://scripts/games/beached2/beached2_watch.gd")
## Messages (toast, tutorial card) end this far above the bottom edge: the Pad's pause / menu pills live below.
const MSG_BOTTOM := 112
const Projects = preload("res://scripts/games/beached2/beached2_projects.gd")
const Pastimes = preload("res://scripts/games/beached2/beached2_pastimes.gd")
const Astro = preload("res://scripts/games/beached2/beached2_sky.gd")
const World = preload("res://scripts/games/beached2/beached2_world.gd")
const Debug = preload("res://scripts/games/beached2/beached2_debug.gd")
const Slot = preload("res://scripts/games/beached2/beached2_slot.gd")
const Castaway = preload("res://scripts/games/beached2/beached2_castaway.gd")
## Recorded sounds from the shared library (media/common/sfx; `hub.py sync` copies the player and
## puts the named files in the pack). UI sounds stay on the synth Sfx.
const SoundLib = preload("res://scripts/games/beached2/sound_lib.gd")
const GameMusic = preload("res://scripts/games/beached2/beached2_music.gd")
## The island's own music (owner 2026-11-20, res://games/beached2/music/): one loop a day in turn,
## the arrival theme once on Day 1, the action track while a storm blows.
const DAY_TRACKS := ["feel_good_island_loop", "tropical_loop", "monkey_island_band_loop"]
const ARRIVAL_TRACK := "tropoix_arrival"
const STORM_TRACK := "bamboo_blitz"
const HUD_ART := "res://games/beached2/art/hud/"
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SAVE_PATH := "user://beached2_save.json"
## Cloud progress (STANDARDS §18, 2026-12-02). APK-side: loaded guarded (older apps stay local).
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
var cloud: Node = null
## Skull mode (2026-12-02): a cursed island. Blood-red sky and light, a blood moon, bats, a ghost
## ship on the horizon, skull wisps. Loaded, never preloaded (older apps lack voodoo.gd).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on := false
var _curse: Control = null
var _crabs: Node = null     # crabs on the sand (beached2_crabs.gd): tap one to grab it
var _crab_spot := Vector2.ZERO   # spiders crawling over the island (beached2_curse.gd)
const DEBUG_PATH := "user://beached2_debug.json"
const ART := "res://games/beached2/art/landing_logo.webp"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"  # APK-side: packs on older apps keep taps only
const PAD_SPEED := 190.0       # plate pixels a second at full stick (Beached 2: unused since 2026-12-15, see _pad_process)
const PAD_RUN_AFTER := 1.2     # (retired 2026-12-15: she walks; Shift or a double tap on the sand runs)
const DOUBLE_TAP := 0.35        # seconds: a second tap on the sand this soon makes her run there
const PAD_REACH := 200.0       # how far A looks for something to use
const FOCUS_REACH := 170.0     # how close he must be for the glow
const ACCENT := Color("ffb35a")
## A gap longer than this between frames (real seconds) is caught up as "away".
const AWAY_GAP := 4.0

const ICONS := {"haul": "📦", "gather": "✋", "shake": "🌴", "chop": "🪓", "fish": "🎣", "seawater": "🥥",
	"craft": "🔨", "fuel": "🔥", "light": "🔥", "tally": "✏", "shore": "🌊", "inspect": "👂", "sleep": "💤", "nap": "😴", "pastime": "🧘",
	"spear": "🔱", "plant": "🌱", "harvest": "🧺", "empty_trap": "🪤",
	"look": "👀", "dismantle": "🧺", "enter": "🚪", "cave": "🕯"}
const Cave = preload("res://scripts/games/beached2/beached2_cave_data.gd")
const BAR_COLORS := {"hp": Color("e0524a"), "food": Color("e8a23a"), "energy": Color("f2d43c"), "water": Color("4ab4e8")}
const BAR_ICONS := {"hp": "❤", "food": "🐟", "energy": "⚡", "water": "💧"}

var info = null  # GameInfo; null on apps without it
var home         # HomeKit
var engine = null
var started := false
var _music_mode := ""     # what the island music plays now: "storm" / "day:<n>" ("" = not chosen yet)
var _arrival := false     # a new island: the arrival theme plays once first
var clock_offset := 0.0   # debug: seconds added to the real clock
var time_scale := 1.0     # debug: x1 / x60 / x3600
var _last_ms := 0

var _sky_layer: CanvasLayer
var _skyview
var _world_layer: CanvasLayer
var _tint: CanvasModulate
var _glow_layer: CanvasLayer
var _glow: Sprite2D
var _grade                  # Grade: horizon warmth, vignette, motes
var world = null
var _hud: Control
var _bars := {}
var _mood: Label
var _clock: Label
var _quest: Label
var _queue_box: VBoxContainer
var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_until := 0.0
var _bubble_queue: Array = []
var _toast: Label
var _toast_until := 0.0
var _sleep_row: Control = null
var _craft_btn: Button = null
var pad: Control = null          # the shared Pad (older apps do not have it: taps and the 💤 😴 buttons only)
var _pad_busy_said := false
var _pad_held := 0.0            # seconds the stick has been held at full tilt (no longer makes her run)
var _last_tap_ms := -100000     # the last tap on the sand (a double tap runs)
var _last_tap_at := Vector2.ZERO
var _bars_panel: PanelContainer
var _bar_rows := {}              # bar id -> its row (hidden until the opening introduces it)
var _hud_btns := {}              # journal / bag / craft / pause -> button
var _tut_card: PanelContainer = null
var _tut_card_label: Label
var _tut_vis := {}               # HUD part -> shown now (so the Pad is only touched on a change)
var _tut_walked := 0.0
var _tut_a := false
var _popup: PanelContainer = null
var _panel: PanelContainer = null
var _debug = null
var _clock_taps: Array = []
var _sync_timer := 0.0
var _stage_pos := Vector2.ZERO
var _stage_scale := 1.0
const CAM_ZOOM := 1.5
var _cam := Vector2.ZERO          # camera focus (plate pixels)
var _walk_kind := ""
var _combine_from := ""   # bag: an item picked with "🔗 Combine", waiting for the second one
var _queue_sig := ""      # what the queue list shows now (rebuilt only when this changes)
var _rain: AudioStreamPlayer = null   # the rain / storm loop
var auto_pause := true    # tools/shot_beached2.gd turns this off (its window loses focus)

func _ready() -> void:
	# IntroFilm.maybe_play(self, "beached2", "res://games/beached2/intro.ogv", 1.0)   # owner 2026-12-10: opened from the hub only
	if not "--script" in OS.get_cmdline_args():      # not under a tool run (hub.py boxes counted the film, not the Landing)
		IntroFilm.maybe_play(self, "beached2", "res://games/beached2/intro.ogv", 1.0)   # owner 2026-12-10: opened from the hub only
	Orientation.lock_landscape()
	preload("res://scripts/games/beached2/beached2_i18n.gd").install(self)
	_load_debug()
	var w := Watch.new()
	w.game = self
	add_child(w)
	# the root Control defaulted to STOP and swallowed every click, so taps on the island never reached
	# _unhandled_input: nothing opened anywhere (owner, 2026-11-20). Only the Pad worked.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	voodoo_on = Voodoo != null and Voodoo.is_on()
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("beached2", SAVE_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	GameMusic.play(self, DAY_TRACKS[0])   # the Landing: the island's main loop (the hub's music has stopped)
	_test_build_name()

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

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme(ACCENT)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"help": HELP,
		"info": info,
		"accent": ACCENT,
		"subtitle": "One island. One castaway. Zero rescue.",
		# "logo": _draw_home_logo,   (owner, 2026-11-09: the art already has the title, no small image over it)
		"art_only_title": true,
		"art": ART,
		"art_title": [0.0, 0.26],  # "Beached" is painted in the art (landing_logo.webp = landing + the owner's logo)
		"solo_heading": "🏝 Island",
		# owner, 2026-11-20: a sleeker Landing with only Resume / New island / Options / Hub; the rest is in Options
		"landing": "beached",
		"landing_style": load("res://scripts/games/beached2/beached2_landing.gd"),
		"modes": [{"text": "🏝 New island", "sub": "Day 1: wake up on the beach", "action": new_island}],
		"save_path": SAVE_PATH,
		"resume": _begin_continue,
		"restart": new_island,
		"board": "Most days survived",
		"board_note": "Days on the island, counted from Day 1.",
		"quick_with_save": false,
		"helps": [{"text": "⏩ Hurry up", "how": "Finishes what the castaway is doing right now.", "action": _help_hurry}],
		# Dec-2026 audit (§6, §19f): one 🏆 RECORDS screen; pause = RESUME in a box, the rest bare words
		"records": true,
		"pause": "carousel", "pause_plain": true,
	})
	add_child(home)
	if info:
		add_child(info)
	# Must stay the last child so its tab sits above any dialog (the kit frees it).
	add_child(SettingsDrawer.new())

# ---------------------------------------------------------------- hub.py boxes (tools/box_steps.json)
## A throwaway island past the opening with a stocked bag, for the §19f box count and its pictures.
## Only tool runs call these (they run on a throwaway user folder).
func review_play() -> void:
	if cloud:
		cloud.queue_free()
		cloud = null
	auto_pause = false
	home.hide_home()
	var np := get_node_or_null("NamePicker")
	if np:
		np.queue_free()
	_start_island("Robin", "female5")
	_drop_load_cover()
	if info and "overlay" in info and info.overlay and info.overlay.visible:
		info.close()
	engine.tut = -1
	for qid in ["T01", "T02", "T03", "T04", "T05", "T06", "T07", "T08", "T09"]:
		engine.quests_done.append(qid)
	engine.flags["intro_all"] = true
	for st in D.INTRO:
		engine.stats[str(st.key)] = int(st.need)
	engine.quest = "T14"
	for pair in [["stone", 12], ["stick", 12], ["frond", 22], ["rope", 6], ["coconut", 3], ["shell", 4], ["bamboo", 3]]:
		engine.debug_give(pair[0], pair[1])
	engine.structures["campfire"] = {"built": engine.t, "fuel_until": engine.t + 30 * 3600.0}
	engine.structures["crafting_stump"] = {"built": engine.t}
	engine.bars = {"hp": 95.0, "food": 80.0, "water": 75.0, "energy": 90.0}
	after_change()
	_apply_tut()

func review_close() -> void:
	_close_popup()
	_close_panel()

func review_bag() -> void:
	review_close()
	_open_bag()

func review_item() -> void:
	review_bag()
	_item_menu("coconut")

func review_craft() -> void:
	review_close()
	_open_craft()

func review_journal() -> void:
	review_close()
	_open_journal()

func review_her() -> void:
	review_close()
	_johnny_menu(world.to_screen(world.castaway.position, 1.4))

func review_fire() -> void:
	review_close()
	_structure_menu("campfire", get_viewport_rect().size * 0.5)

func _draw_home_logo(c: Control) -> void:
	var mid := c.size / 2.0
	var u := minf(c.size.x, c.size.y * 1.6) / 220.0
	HomeKit.glow_circle(c, mid + Vector2(40, -30) * u, 18.0 * u, ACCENT, 3.0, 0.1)
	HomeKit.glow_polyline(c, PackedVector2Array([mid + Vector2(-80, 30) * u, mid + Vector2(-30, 10) * u,
		mid + Vector2(30, 10) * u, mid + Vector2(80, 30) * u]), Color("4fc3ff"), 3.0, false)
	HomeKit.glow_polyline(c, PackedVector2Array([mid + Vector2(-10, 12) * u, mid + Vector2(-4, -40) * u,
		mid + Vector2(-30, -48) * u]), Color("6fdc6f"), 3.0, false)

# ================================================================ islands

## 🏝 New island (and ↺ Restart, and the debug reset): first pick the castaway's look (GDD / DIALOGUE:
## male or female, 8 sheets), then Day 1 on the beach, now. The old save stays until a look is picked.
func new_island() -> void:
	_pick_look(_new_island_look)

## New island, step 1 done (the look): now ask for the name, then start.
func _new_island_look(look_id: String) -> void:
	_ask_name(_begin_island.bind(look_id), "")

## What the castaway is called on screen (the player's own words; "Castaway" until they type one).
func castaway_name() -> String:
	return engine.cname if engine and engine.cname != "" else tr("Castaway")

## A small card with a text box (16 characters). `done` gets the cleaned name ("" = skipped).
func _ask_name(done: Callable, current: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style())
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.name = "NamePicker"
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_BEGIN     # top of the screen: the phone keyboard covers the lower half
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var l := Label.new()
	l.text = tr("What's your name?")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", ACCENT)
	col.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var edit := LineEdit.new()
	edit.max_length = 16
	edit.text = current
	edit.placeholder_text = tr("Your name")
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_font_size_override("font_size", 26)
	edit.custom_minimum_size = Vector2(300, 52)
	row.add_child(edit)
	var ok := Button.new()
	ok.text = tr("OK")
	ok.custom_minimum_size = Vector2(110, 52)
	ok.pressed.connect(_on_name_done.bind(card, edit, done, true))
	row.add_child(ok)
	var skip := Button.new()
	skip.text = tr("Skip")
	skip.custom_minimum_size = Vector2(110, 52)
	skip.pressed.connect(_on_name_done.bind(card, edit, done, false))
	row.add_child(skip)
	edit.text_submitted.connect(_on_name_submitted.bind(card, edit, done))
	add_child(card)
	if home:
		move_child(card, home.get_index())
	edit.grab_focus()

func _on_name_submitted(_t: String, card: Control, edit: LineEdit, done: Callable) -> void:
	_on_name_done(card, edit, done, true)

func _on_name_done(card: Control, edit: LineEdit, done: Callable, use: bool) -> void:
	var n: String = Engine_.clean_name(edit.text) if use else ""
	card.queue_free()
	done.call(n)

func _change_name(n: String) -> void:
	engine.cname = n
	_save_game()
	after_change()

## Building the 3D island holds the screen for a few seconds (longer the first time, while the graphics chip
## prepares its shaders): a "Loading..." cover is drawn first, so the name screen never looks stuck
## (owner, 2026-12-14).
var _load_cover: Control

func _show_load_cover() -> void:
	if _load_cover != null and is_instance_valid(_load_cover):
		return
	_load_cover = ColorRect.new()
	(_load_cover as ColorRect).color = Color(0.05, 0.09, 0.12)
	_load_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_cover.z_index = 100
	var l := Label.new()
	l.text = tr("Loading...")
	l.add_theme_font_size_override("font_size", 34)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_cover.add_child(l)
	add_child(_load_cover)

func _after_cover(then: Callable) -> void:
	_show_load_cover()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.12)      # long enough for the cover to be drawn
	tw.tween_callback(then)
	tw.tween_interval(0.25)      # the first island frames are the slow ones: keep them covered
	tw.tween_callback(_drop_load_cover)

func _drop_load_cover() -> void:
	if _load_cover != null and is_instance_valid(_load_cover):
		_load_cover.queue_free()
	_load_cover = null

func _begin_island(name_text: String, look_id: String) -> void:
	_after_cover(_start_island.bind(name_text, look_id))

func _begin_continue() -> void:
	_after_cover(_continue_game)

func _start_island(name_text: String, look_id: String) -> void:
	SaveUtil.delete(SAVE_PATH)
	_set_clock_to_dawn()
	engine = Engine_.new()
	engine.reset(now(), _tz(), _default_hemisphere(), 0, look_id)
	# engine.tut = 0      # the guided opening: the HUD builds up one part at a time
	engine.cname = name_text
	engine.checkin()
	engine.weather_auto = true
	engine.start_opening()      # the opening story: main missions with their steps (owner 2026-12-16)
	engine._weather_tick()
	started = true
	_arrival = true
	_start_play()
	_bubble_queue.append(D.LINES.day1[0])
	_save_game()

## A new island starts just after sunrise, bright (owner, 2026-11-09): the game clock jumps to ~25 min after dawn.
func _set_clock_to_dawn() -> void:
	var probe = Engine_.new()
	probe.reset(now(), _tz(), _default_hemisphere(), 0, "male1")
	for i in 2:      # twice: sunrise moves a minute or two between days
		var rise: float = probe.sunrise_h(now())
		var delta := fposmod(rise + 0.4 - probe.hour(now()), 24.0) * 3600.0
		clock_offset += delta
	save_debug()

## A card with the 8 looks; `done` gets the look id.
func _pick_look(done: Callable) -> void:
	if Castaway.PICK.size() == 1:      # one castaway for now (owner 2026-12-15): no picker, straight to her name
		done.call(Castaway.PICK[0])
		return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style())
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.name = "LookPicker"
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	var l := Label.new()
	l.text = tr("Who washed up?")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", ACCENT)
	col.add_child(l)
	var grid := GridContainer.new()
	grid.columns = 4      # 7 castaways: 4 + 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var center := CenterContainer.new()
	center.add_child(grid)
	col.add_child(center)
	var vs := get_viewport_rect().size
	var h := clampf((vs.y - 180.0) / 2.0, 90.0, 240.0)
	for look_id in Castaway.PICK:
		# Beached 2: each castaway is shown as its 3D model, turning slowly
		var b := Button.new()
		b.custom_minimum_size = Vector2(h * 0.62, h)
		b.clip_contents = true
		b.add_child(_look_preview(look_id))
		b.pressed.connect(_on_look_picked.bind(card, look_id, done))
		grid.add_child(b)
	add_child(card)
	if home:
		move_child(card, home.get_index())

## A small 3D view of one castaway for the picker (its own little world: a light, a camera, the model).
func _look_preview(look_id: String) -> Control:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-35.0), deg_to_rad(30.0), 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 0.85, 3.6)
	vp.add_child(cam)
	var c = Castaway.new()
	c.look = look_id
	vp.add_child(c)
	c.facing = 0.3
	return svc

func _on_look_picked(card: Control, look_id: String, done: Callable) -> void:
	card.queue_free()
	done.call(look_id)

func _change_look(look_id: String) -> void:
	engine.look = look_id
	after_change()

## The hub demo (owner 2026-12-24: "first chapter"): the opening, from waking on the beach to her first
## shelter ("You can take it from here"). An island past it waits, saved, for the full game.
func _demo_over() -> bool:
	return engine != null and engine.tut < 0 and HomeKit.demo("beached2")

func _continue_game() -> void:
	engine = Engine_.new()
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not (d.get("engine") is Dictionary) or not engine.from_dict(d.engine):
		new_island()
		return
	if _demo_over():
		home.show_home()
		home.open_full("beached2", home._demo_opened)
		return
	if not (str(engine.look) in Castaway.PICK):      # only the blonde for now: an older island gets her too
		engine.look = Castaway.PICK[0]
	started = true
	# the clock's offset is kept on the device, the island also in the cloud: on another device the island was ahead of
	# the clock and stood still until the real time caught up (2027-01-01)
	if engine.t > now():
		clock_offset += engine.t - now()
	_start_play()
	catch_up(false)
	engine.checkin()
	_handle_events(engine.pop_events())
	if engine.journal.size() > 0 and not (engine.tut >= 0 and engine.tut < 4):      # not while she is still waking up on Day 1
		_bubble_queue.append(D.LINES.wake[randi() % D.LINES.wake.size()])

func _start_play() -> void:
	_clear_play()
	# Beached 2: the island is a 3D scene behind the HUD (beached2_world.gd: sky, light, sea, models)
	world = World.new()
	add_child(world)
	move_child(world, 0)
	world.setup(engine)
	if world.castaway:
		world.castaway.mood_line.connect(_on_mood_line)
	_crabs = preload("res://scripts/games/beached2/beached2_crabs.gd").new()
	_crabs.engine = engine
	_crabs.world = world
	world.add_child(_crabs)
	_build_hud()
	move_child(_hud, home.get_index())
	_add_pad()
	_place_johnny_now()
	_last_ms = Time.get_ticks_msec()
	# _music("calm")   # owner 2026-11-20: the island plays its own tracks, never the shared library
	_music_mode = ""
	_island_music()
	_layout()
	_refresh_hud()

func _clear_play() -> void:
	for n in [_sky_layer, _world_layer, _glow_layer, _hud, pad, _rain, world]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_rain = null
	# a second new island in one sitting starts its opening afresh (its walk was never counted: 2026-12-26)
	_tut_vis = {}
	_tut_walked = 0.0
	_tut_a = false
	_walk_last = Vector2.INF
	_queue_sig = ""
	_sky_layer = null
	_world_layer = null
	_hud = null
	_fade = null
	pad = null
	world = null
	_popup = null
	_panel = null
	_debug = null

# ================================================================ clock

func now() -> float:
	return Time.get_unix_time_from_system() + clock_offset

func _tz() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

## Southern hemisphere for countries there (GDD §4: "default by locale; Argentina = southern").
func _default_hemisphere() -> String:
	var loc := OS.get_locale()
	for c in ["_AR", "_CL", "_UY", "_PY", "_BO", "_PE", "_BR", "_AU", "_NZ", "_ZA"]:
		if loc.ends_with(c):
			return "south"
	return "north"

## Plays the island up to now as "away" (offline rules), then shows what happened.
func catch_up(show_away := true) -> void:
	if engine == null:
		return
	var before: int = engine.journal.size()
	engine.advance(now(), false)
	var evs: Array = engine.pop_events()
	var last_say := ""
	for e in evs:
		if e.type == "say":
			last_say = e.text
	if last_say != "":
		_bubble_queue = [last_say]
	after_change()
	_place_johnny_now()
	if show_away and engine.journal.size() > before:
		_show_away(engine.journal.slice(before))

func _process(dt: float) -> void:
	if not started or engine == null or world == null:
		return
	var ms := Time.get_ticks_msec()
	var gap := (ms - _last_ms) / 1000.0
	_last_ms = ms
	if gap > AWAY_GAP:
		catch_up(true)
	else:
		clock_offset += dt * (time_scale - 1.0)
		# the story's own waits fly by (owner 2027-01-01: "make the time delay for quests not excessive"): the island's
		# clock races through the opening's sleeps, its shelter and the nap quest, and the sun with it
		var wait: Dictionary = engine.story_wait()
		if not wait.is_empty() and _at_work():
			var whole: float = float(wait.end) - float(wait.start)
			clock_offset += clampf(dt, 0.0, 0.1) * maxf(0.0, whole / D.STORY_LAPSE_S - 1.0)
			clock_offset = minf(clock_offset, float(wait.end) + 1.0 - Time.get_unix_time_from_system())
		engine.advance(now(), true)
		_handle_events(engine.pop_events())
	_sync_timer -= dt
	if _sync_timer <= 0.0:
		_sync_timer = 0.5
		world.sync()
		_refresh_hud()
		if _debug and _debug.visible:
			_debug.refresh()
	_layout()
	_move_place(dt)
	_update_sky()
	_track_walk()
	_update_johnny()
	_pad_process(dt)
	_update_focus()
	_update_marks()
	_tut_pulse()
	_pulse_bars()
	_watch_jobs()
	_odd_tick(dt)
	_update_bubble()

## She is where the job is (not still walking to it), or asleep.
func _at_work() -> bool:
	if not engine.sleep.is_empty():
		return true
	var a: Dictionary = engine.active()
	return not a.is_empty() and world.castaway.position.distance_to(_stand_spot(a.kind, a.target)) <= 3.0

## Through a door of the cave: the engine says where she is (`engine.place`), the picture follows behind a short fade.
const FADE_S := 0.28
var _fade: ColorRect = null
var _fade_t := 0.0
func _move_place(dt: float) -> void:
	if _fade == null:
		if engine.place == world.place:
			return
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_hud.add_child(_fade)
		_hud.move_child(_fade, 0)
		_fade_t = 0.0
		_close_popup()
		SoundLib.play(self, "rpg/door_open", -8.0)
	_fade_t += minf(dt, 0.05)      # building a room the first time takes a moment: the fade waits for it
	if engine.place != world.place:
		_fade.color.a = clampf(_fade_t / FADE_S, 0.0, 1.0)
		if _fade_t >= FADE_S:
			_show_place()
			_fade_t = 0.0
		return
	_fade.color.a = 1.0 - clampf(_fade_t / FADE_S, 0.0, 1.0)
	if _fade_t >= FADE_S:
		_fade.queue_free()
		_fade = null

## Puts the room she is in on the screen, with her at the door she came through.
func _show_place() -> void:
	var from: String = world.place
	var to: String = engine.place
	var short := bool(engine.flags.get("cave_short", false))
	world.go(to, D.CAVE.stand if to == "" else Cave.arrive(from, to, short))
	_goals_at = -1000
	after_change()

func _in_cave() -> bool:
	return engine != null and engine.place != ""

## The opening's first step: walking a few metres (with the stick, WASD or taps) counts.
var _walk_last := Vector2.INF
func _track_walk() -> void:
	if engine.tut < 0 or world == null or world.castaway == null:
		_walk_last = Vector2.INF
		return
	var p: Vector2 = world.castaway.position
	if _walk_last != Vector2.INF and engine.tut == 0:
		_tut_walked += minf(p.distance_to(_walk_last), 40.0)
	_walk_last = p
	if engine.tut == 0 and _tut_walked > 120.0 and not _tut_vis.get("walked", false):
		_tut_vis["walked"] = true
		engine.tut_event("walk")
		after_change()
	# the look-around spots: walking up to the one the arrow shows starts the look
	var lk: String = engine.next_look()
	if lk != "" and engine.sleep.is_empty() and not engine.busy() and p.distance_to(D.LOOKS[lk].stand) < 70.0:
		_try("look", lk)

func after_change() -> void:
	_goals_at = -1000      # the goal may have moved on
	if world:
		world.sync()
	_refresh_hud()

# ================================================================ layout + sky

## The plate covers the screen (wide phones crop a little sky and foreground sea); on screens
## narrower than 1.6:1 it fits the width and the sky / sea fill above and below.
func _layout() -> void:
	pass      # Beached 2: the 3D camera follows the castaway by itself (beached2_world.gd `_follow`)

## Skull mode: the day's sky pulled to bruised purple above, blood red at the horizon.
func _cursed_sky(sky: Dictionary) -> Dictionary:
	var c := sky.duplicate()
	c.sky_top = Color(sky.sky_top).lerp(Color("1a0618"), 0.75)
	c.horizon = Color(sky.horizon).lerp(Color("8a1420"), 0.7)
	c.light_tint = Color(sky.light_tint).lerp(Color(1.0, 0.55, 0.6), 0.5)
	c.intensity = minf(float(sky.intensity), 0.75)
	return c

## The kit's skin picker (Classic / Skull): the sky and light change in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	if world != null and is_instance_valid(world) and engine != null:
		_update_sky()

## The real clock -> the day's sky colours, the sun and moon on their arcs, the weather: all handed to the
## 3D world (beached2_world.gd `set_sky`), which lights the island with them.
func _update_sky() -> void:
	var h: float = engine.hour()
	var dy: int = engine.doy()
	var sky := Astro.sky_at(h, dy, engine.hemisphere)
	if voodoo_on:
		sky = _cursed_sky(sky)
	var inten: float = sky.intensity
	var w: String = engine.weather
	_island_music()   # a storm or a new day changes the track
	var phase: float = Astro.moon_phase(engine.t)
	var cloudiness: float = {"clear": 0.2, "cloudy": 0.6, "overcast": 0.9, "drizzle": 0.8, "rain": 0.95, "storm": 1.0, "fog": 0.7}.get(w, 0.35)
	world.set_sky(sky, Astro.sun_arc(h, dy, engine.hemisphere), Astro.moon_arc(h, phase), phase,
		Astro.star_alpha(h, dy, engine.hemisphere), cloudiness, w, engine.hemisphere == "south", engine.eclipse_amount(), voodoo_on)
	var wet: bool = w in ["rain", "storm"] and world.place == ""      # no rain to be heard in the rock
	if wet and (_rain == null or not is_instance_valid(_rain)):
		_rain = SoundLib.loop(self, "weather/thunder_rain", -6.0 if w == "storm" else -14.0)
	elif not wet and _rain != null and is_instance_valid(_rain):
		_rain.queue_free()
		_rain = null
	var night := clampf((0.85 - inten) / 0.5, 0.0, 1.0)
	var wind: float = {"wind": 1.0, "storm": 1.0, "rain": 0.6, "drizzle": 0.4}.get(w, 0.25)
	world.tick(night, float(D.SEA.get(w, 0.4)), wind)

# ================================================================ the Viral Pad (stick + A B X Y)
# Stick = walk (the three depth lanes blend into a free strip), A = use what is nearest (or the
# castaway's own menu), B = close / cancel, X = nap, Y = sleep, info pill = journal, pause pill = pause.
# Taps keep working. Apps without the Pad keep the 💤 😴 buttons.

func _add_pad() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	pad = load(PAD_PATH).new()
	pad.layout_override = "stick_4"
	# a smaller stick + buttons tucked into the corners: the big default ring covered the wreck pile
	# (owner, 2026-11-09: "I can't click on stuff behind the joystick"). Older Pads keep the default.
	var lay = load("res://scripts/common/pad/pad_layouts.gd") if ResourceLoader.exists("res://scripts/common/pad/pad_layouts.gd") else null
	if lay and "custom_layout" in pad and lay.has_method("variant"):
		pad.custom_layout = lay.variant("stick_4", ["move", "a"], [
			{"type": "stick", "id": "move", "side": "left", "off": [105, 100], "r": 78, "knob": 38},
			{"type": "face4", "side": "right", "off": [112, 108], "gap": 56, "r": 33, "ids": ["y", "x", "b", "a"]}], "beached")
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pad)
	move_child(pad, home.get_index())       # over the world and the HUD, under the kit
	pad.button_pressed.connect(_on_pad_button)
	pad.set_state("a", {"sub": tr("JUMP")})
	pad.set_state("b", {"sub": tr("CROUCH")})
	pad.set_state("x", {"sub": tr("USE")})
	pad.set_state("y", {"sub": tr("CRAFT")})
	pad.set_state("info", {"icon": "menu"})
	if _sleep_row:
		_sleep_row.visible = false

## Where the castaway may stand: x limits blend between the three lanes (D.LANES) by depth.
static func pad_limits(y: float) -> Vector2:
	var l: Array = D.LANES
	y = clampf(y, float(l[0].y), float(l[2].y))
	var i := 0 if y <= float(l[1].y) else 1
	var f := (y - float(l[i].y)) / (float(l[i + 1].y) - float(l[i].y))
	return Vector2(lerpf(float(l[i].x0), float(l[i + 1].x0), f), lerpf(float(l[i].x1), float(l[i + 1].x1), f))

func _pad_process(dt: float) -> void:
	if pad == null or not is_instance_valid(pad) or world == null:
		return
	pad.visible = started and not _panel
	if _panel or home.is_home_visible():
		return
	var c = world.castaway
	# the face buttons (keyboard K L J I too: the Pad registers those actions)
	# owner 2026-12-15: "A jump, B crouch. Y craft, X use item (nearby)". The bag keeps its 🎒 button and
	# the jobs list opens by tapping her.
	# owner 2026-12-16: "abxy should work from the start"
	if Input.is_action_just_pressed("pad_a"):
		_tut_a = true
		_pad_jump()
	if Input.is_action_just_pressed("pad_b"):
		_pad_back()
		if _tut_a:
			engine.tut_event("ab")
	if Input.is_action_just_pressed("pad_y"):
		_pad_craft()
	if Input.is_action_just_pressed("pad_x"):
		_pad_use()
	if Input.is_action_just_pressed("pad_info") and engine.tut_reached("journal"):
		_open_journal()
	var v := Input.get_vector("pad_move_left", "pad_move_right", "pad_move_up", "pad_move_down")
	if v.length() < 0.15:
		_pad_busy_said = false
		_pad_held = 0.0
		return
	if not engine.sleep.is_empty():
		engine.wake()
		after_change()
		_show_toast(tr("Woke up. Grumpily."))
		return
	if engine.busy():
		if not _pad_busy_said:
			_pad_busy_said = true
			_show_toast(tr("Busy. Tap an action in the list to cancel it."))
		return
	_close_popup()
	# Each axis on its own: walking right along a lane must never slide him up and left when the lane
	# narrows (owner, 2026-11-09: "facing the cave and walking right pushes you up and left").
	v = world.stick_to_island(v)      # the stick follows the camera: up = away from it
	# walk first; held for a while at full tilt she breaks into a run (owner 2026-12-15: "she won't walk")
	_pad_held = _pad_held + dt if v.length() > 0.85 else 0.0
	# she walks; Shift held runs (owner 2026-12-15: "make sure she walks using the joystick, clicking the sand, or using WASD")
	var fast := Input.is_key_pressed(KEY_SHIFT)
	c.run = fast
	if fast:
		c.crouching = false      # running stands her up; crouched she crawls (owner 2026-12-16: "walk and crouch no")
	var pace: float = Castaway.CRAWL_SPEED if c.crouching else (Castaway.RUN_SPEED if fast else Castaway.WALK_SPEED)
	var step := v.limit_length(1.0) * pace * dt
	var np: Vector2 = World.Solids.push_out(c.position + step)      # palms, trees and rocks slide her round them
	if not World.walkable(np):      # Beached 2: free walking on the whole beach; at its edge she slides along it
		if World.walkable(c.position + Vector2(step.x, 0)):
			np = c.position + Vector2(step.x, 0)
		elif World.walkable(c.position + Vector2(0, step.y)):
			np = c.position + Vector2(0, step.y)
		else:
			np = c.position
	c.walking = false
	c.position = np
	c.pose = "walk"
	if absf(v.x) > 0.1:
		c.facing = 1.0 if v.x > 0.0 else -1.0

func _on_pad_button(id: String) -> void:
	if id == "pause":
		_pause()

## The nearest thing in reach, preferring what he is facing: {} when nothing is close.
func nearest_interactable(reach: float, facing_only := false) -> Dictionary:
	var c = world.castaway
	var best := {}
	var bd := reach
	var goals := _objective_ids()
	for it in world.interactables():
		var d: float = c.position.distance_to(it.probe)
		var to: Vector2 = it.probe - c.position
		if to.length() > 8.0 and to.normalized().dot(c.forward()) < 0.2:      # Beached 2: "in front" is where she really looks
			if facing_only:
				continue      # the glow is only for what a button press would hit: directly in front
			d *= 1.5      # behind him counts for less
		if str(it.id) in goals:
			d *= 0.5      # the current quest target wins over a closer bystander (the barrel next to the dry fronds)
		if d < bd:
			bd = d
			best = it
	return best

## What the current objective points at: ids from world.interactables(), plus "johnny" / "shallows", "craft" when the
## answer is on the 🔨 button (`_craft_goal` is then the recipe, whose row glows in the list) and "bag:<item>" when it is
## in the bag. The Day 1 checklist comes first. Worked out again five times a second and after every change.
var _goals: Array = []
var _goals_at := -1000
var _craft_goal := ""
func _objective_ids() -> Array:
	var ms := Time.get_ticks_msec()
	if ms - _goals_at > 200:
		_goals_at = ms
		_craft_goal = ""
		_goals = _route(_find_goals())
	return _goals

## A goal in another room of the cave (or outside): the door that leads there is the goal. "place:<room>" = just go there.
func _route(ids: Array) -> Array:
	if engine.place == "" and not engine.cave_open():
		return ids
	var out: Array = []
	var short := bool(engine.flags.get("cave_short", false))
	for id in ids:
		var s := str(id)
		var to := ""
		if s in ["johnny", "craft"] or s.begins_with("bag:"):
			to = engine.place
		elif s.begins_with("place:"):
			to = s.substr(6)
		elif s.begins_with("thing:"):
			to = str(Cave.THINGS[s.substr(6)].room)
		elif s == "structure:moss_bed":
			to = "glow"
		var g: String = s if to == engine.place else Cave.next_door(engine.place, to, short)
		if not g in out:
			out.append(g)
	return out

## What the cave's quests ask for (C01 - C12).
func _cave_goals() -> Array:
	match engine.quest:
		"C01":
			return ["cave"]
		"C02":
			return _need_marks("torch")
		"C03":
			return _need_marks("cave_way")
		"C04":
			return ["thing:paintings"]
		"C05":
			var need: int = Cave.QUEST_EXHIBITS - engine.exhibits().size()
			var have: int = engine.exhibits_to_put().size()
			if have >= need or (have > 0 and engine.place == "hall"):
				return ["thing:shelves"]
			var out: Array = []
			for it in ["shell", "driftwood", "sea_glass"]:
				if not it in engine.exhibits() and engine.count(it) <= 0:
					out.append_array(_source_marks(it))
			return out
		"C06":
			return ["place:tide"]
		"C07":
			var left: Array = []
			for id in Cave.POOLS:
				if not engine.flags.get("pools_seen", {}).has(id):
					left.append("thing:" + str(id))
			return left
		"C08":
			return ["thing:nest"] if engine.count("stick") >= Cave.NEST_STICKS or engine.nest_state() != "" else ["spot:sticks"]
		"C09":
			return _make_in("cave_bridge", "tide")
		"C10":
			return ["thing:desk"]
		"C11":
			return _make_in("moss_bed", "glow")
		"C12":
			return ["structure:moss_bed"]
	return []

## Built in one of the rooms: first its parts, then the room, and only there the 🔨 button.
func _make_in(rid: String, room: String) -> Array:
	var m := _need_marks(rid)
	if m == ["craft"] and _craft_goal == rid and engine.place != room:
		_craft_goal = ""
		return ["place:" + room]
	return m

## Owner 2027-01-01: "the quest objectives all glow when they are the current objective". Every step and quest is worked
## back from what it asks for: a thing to make marks what it still lacks (the pile, the wreck, a palm, the coconut in the
## bag), its bench, its tool, the fire if that is out, and only then the 🔨 button and the recipe's row.
func _find_goals() -> Array:
	var ts: Dictionary = engine.tut_step()
	if not ts.is_empty():
		# the opening (owner 2026-12-16): "look" = the next look-around spot, "chop" = every palm that may be
		# felled; a pile drops out once the bag holds what the step asks of it
		var met: Array = []
		for r in ts.get("reqs", []):
			if str(r[0]).begins_with("have:") and engine.req_have(str(r[0])) >= int(r[1]):
				met.append(str(r[0]).substr(5))
		var out: Array = []
		for o in ts.get("objective", []):
			match str(o):
				"look":
					var lk: String = engine.next_look()
					if lk != "":
						out.append("look:" + lk)
				"chop":
					out.append_array(_source_marks("trunk"))
				"craft":
					out.append_array(_need_marks(_step_recipe(ts)))
				"palm:E":      # a coconut: any palm that still has one
					out.append_array(_source_marks("coconut"))
				"structure:campfire":
					out.append_array(_need_marks("cook_fish"))
				"shallows":
					out.append_array(_source_marks("fish_small"))
				_:
					if str(o).begins_with("spot:") and str(D.SPOTS[str(o).substr(5)].item) in met:
						continue
					if str(o).begins_with("bag:") and engine.count(str(o).substr(4)) <= 0:
						out.append_array(_source_marks(str(o).substr(4)))      # eaten or thrown away: back to where it comes from
						continue
					out.append(o)
		return out
	var intro: Dictionary = engine.intro_step()
	if not intro.is_empty():
		match str(intro.key):
			"got:stone":
				return ["spot:stones"]
			"got:stick":
				return ["spot:sticks"]
			"got:frond":
				return ["spot:fronds"]
			"salvage:crate":
				return ["debris:crate"]
			"made:frond_bed":
				return _need_marks("frond_bed")
			"slept":
				return ["structure:frond_bed"] if engine.structures.has("frond_bed") else ["johnny"]
		return []
	if str(engine.quest).begins_with("C"):
		return _cave_goals()
	match engine.quest:
		"T01":
			return ["johnny"]
		"T02":
			return ["debris:crate"]
		"T04":
			return _source_marks("fish_small")
		"T07":
			return ["bag:coconut"] if engine.count("coconut") > 0 else _source_marks("coconut")
		"T08":
			return _source_marks("trunk")
		"T10":
			return ["bag:bottle_note"] if engine.count("bottle_note") > 0 else ["shore"]
		"T11":      # the nap: wherever there is shade to lie in
			for bed in ["hammock", "frond_shelter", "tent", "canopy"]:
				if engine.structures.has(bed):
					return ["structure:" + bed]
			return ["johnny"]
		"T12":
			return ["structure:crafting_stump"] if engine.structures.has("crafting_stump") else _need_marks("crafting_stump")
		"T13":
			return _need_marks("cook_fish")
		"T18":
			if not engine.structures.has("garden_plot"):
				return _need_marks("seed_plot")
			return ["structure:garden_plot"] if engine.count("seeds") > 0 or engine.garden_state() != "empty" else ["shore"]
		"T19":
			if not engine.structures.has("garden_plot"):
				return _need_marks("seed_plot")
			if engine.garden_state() == "empty" and engine.count("seeds") <= 0:
				return ["shore"]
			return ["structure:garden_plot"]
	# all the others make or build one thing: the trigger names it (T03, T05, T06, T09, T14 - T17, S01, T20)
	var made := str(D.quest(engine.quest).get("trigger", {}).get("id", ""))
	var rc: Dictionary = D.recipe_for(made) if made != "" else {}
	return _need_marks(str(rc.id)) if not rc.is_empty() else []

## The recipe an opening step asks for ("made:<recipe>", "ev:crafted:<item>", "ev:structure_built:<thing>"), out of the
## ones the opening has handed out (the fishing pole is the bamboo one here).
func _step_recipe(ts: Dictionary) -> String:
	for r in ts.get("reqs", []):
		var key := str(r[0])
		var want := key.get_slice(":", key.get_slice_count(":") - 1)
		for rid in engine.opening_crafts():
			if str(rid) == want or str(D.recipe(str(rid)).get("out", "")) == want:
				return str(rid)
		var rc := D.recipe_for(want)
		if not rc.is_empty():
			return str(rc.id)
	return ""

## Owner 2026-12-22: "make sure the animations are correct for each action". The castaway picks her clip by
## job name, and "craft" / "gather" each covered very different work: now building a structure is done kneeling
## on the ground (the hammock is hung standing), cooking squats at the fire, bamboo is cut with the knife, and
## piles on the sand are picked up bending down (never the reach-up fruit clip).
func _job_look(kind: String, target: String, base: String) -> String:
	match kind:
		"cave":
			if target == "bath":
				return "cave_bath"
			if target in ["paintings", "shelves"]:
				return "cave_look"
			return "cave_read" if target in ["letters", "desk"] else "cave_reach"
		"craft":
			var r: Dictionary = D.recipe(target)
			var station := str(r.get("station", ""))
			if station in ["campfire", "kiln"]:
				return "cook"
			if str(r.get("out_type", "")) == "structure" and station != "anchors":
				return "build"
		"gather":
			return "cut_bamboo" if target == "bamboo" else "pick_low"
		"haul", "dismantle", "shore", "seawater", "empty_trap":
			if base != "open_crate":
				return "pick_low"      # things lying on the sand or in the shallows
	return base

## Owner 2026-12-22 ("make sure the quest items/locations are marked"): a quest that asks for something to
## be made marks where the parts it still lacks come from (the pile, the wreck, a palm, the coconut in the
## bag); only when the bag holds everything does the 🔨 button glow.
## Since 2027-01-01 also its bench, its tool and the fire it needs, each worked back the same way.
func _need_marks(rid: String, deep := 0) -> Array:
	var r: Dictionary = D.recipe(rid)
	if r.is_empty() or deep > 4:
		return ["craft"]
	var bench := str(D.STATION_STRUCTURE.get(str(r.get("station", "")), ""))
	if bench != "" and not engine.structures.has(bench):
		return _need_marks(str(D.recipe_for(bench).get("id", "")), deep + 1)
	for k in ["tool", "needs"]:
		var tool := str(r.get(k, ""))
		if tool != "" and engine.count(tool) <= 0:
			return _source_marks(tool, deep + 1)
	var out: Array = []
	for p in r.get("in", []):
		if engine.count(str(p[0])) < int(p[1]):
			for m in _source_marks(str(p[0]), deep + 1):
				if not m in out:
					out.append(m)
	if not out.is_empty():
		return out
	if bench == "campfire":      # cooked at the fire: its menu does it (and lights it again)
		return ["structure:campfire"]
	if not engine.recipe_known(r) and r.get("in", []).size() >= 2:      # still to be worked out: two things to put together in the bag
		return ["bag:" + str(r["in"][0][0]), "bag:" + str(r["in"][1][0])]
	_craft_goal = rid
	return ["craft"]

## Where `item` comes from, as marks. [] = nowhere on the island right now.
func _source_marks(item: String, deep := 0) -> Array:
	for sid in D.SPOTS:
		if str(D.SPOTS[sid].item) == item:
			return ["spot:" + str(sid)]
	if engine.debris.get(item, false):
		return ["debris:" + item]
	if item in ["plank", "nail"] and engine.debris.get("planks", false):
		return ["debris:planks"]
	if item in ["rope", "hook", "knife"] and engine.debris.get("crate", false):
		return ["debris:crate"]
	if int(engine.shore.pile.get(item, 0)) > 0:
		return ["shore"]
	match item:
		"coconut":
			var palms: Array = []
			var any: Array = []
			for pid in D.PALMS:
				if float(engine.palms[pid].felled) <= 0.0:
					any.append("palm:" + str(pid))
					if float(engine.palms[pid].coco) >= 1.0:
						palms.append("palm:" + str(pid))
			return palms if not palms.is_empty() else any
		"husk_fiber", "coconut_shell":
			return ["bag:coconut"] if engine.count("coconut") > 0 else _source_marks("coconut", deep)
		"rope":
			if engine.count("husk_fiber") >= 6:
				_craft_goal = "rope_fiber"
				return ["craft"]
			return _source_marks("husk_fiber", deep)
		"trunk":
			if engine.count("stone_axe") <= 0:
				return _need_marks("stone_axe", deep + 1)
			return engine.choppable_palms().map(func(pid): return "palm:" + str(pid))
		"fish_small", "fish_big", "fish_guts", "crab":
			if engine.structures.has("fish_trap") and not engine.structures.fish_trap.get("catch", []).is_empty():
				return ["structure:fish_trap"]
			if engine.count("fishing_pole") > 0 or engine.count("spear") > 0:
				return ["shallows"]
			var poles: Array = ["bamboo_fishing_pole"] if engine.tut >= 0 or engine.count("bamboo_pole") > 0 else ["fishing_pole"]
			return _need_marks(poles[0], deep + 1)
		"fish_bone":
			return ["bag:fish_cooked"] if engine.count("fish_cooked") > 0 else _need_marks("cook_fish", deep + 1)
		"seawater":
			return ["shallows"]
	var rc := D.recipe_for(item)
	if not rc.is_empty() and deep < 4:
		return _need_marks(str(rc.id), deep + 1)
	return ["shore"]

func _update_marks() -> void:
	if world == null:
		return
	var ids := _objective_ids()
	var rects: Array = []
	var mids: Array = []
	var craft := false
	for id in ids:
		match str(id):
			"craft":
				craft = true
			"johnny":
				var cp: Vector2 = world.castaway.position
				rects.append(Rect2(cp + Vector2(-26, -100), Vector2(52, 104)))
				mids.append("johnny")
			"shallows":
				# rects.append(Rect2(D.SHALLOWS.pos + Vector2(-120, -40), Vector2(240, 70)))
				# the arrow sat on the sand, on her own legs, where she stands to fish (owner's photo 2026-11-20): over the water now
				rects.append(Rect2(D.SHALLOWS.pos + Vector2(-120, 30), Vector2(240, 70)))
				mids.append("shallows")
			_ when str(id).begins_with("look:"):      # its ring only shows while it is marked, so it is not among the
				mids.append(str(id))                  # interactables yet: these steps never had a marker (found 2027-01-01)
				var lp: Vector2 = D.LOOKS[str(id).substr(5)].pos
				rects.append(Rect2(lp - Vector2(40, 40), Vector2(80, 80)))
			_:
				for it in world.interactables():
					if it.id == id:
						rects.append(it.rect)
						mids.append(str(id))
	world.set_marks(rects if not _panel else [], mids if not _panel else [])
	if _goal_ptr:
		_goal_ptr.queue_redraw()
	if _craft_btn and is_instance_valid(_craft_btn):
		_craft_btn.modulate = Color(0.7, 1.0, 0.8).lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)) if craft else Color.WHITE

## Owner 2026-12-22: "make sure the quest items/locations are marked". The bobbing arrow over a goal is no help
## when the goal is behind the camera or off the side of the screen (the island is 60 m wide and the camera
## turns freely): then a gold arrow sits at the screen's edge, pointing the way, with the distance in metres.
## Only the nearest goal gets one, and only while no goal is on screen.
var _goal_ptr: Control = null
func _draw_goal_ptr() -> void:
	if world == null or world.cam == null or engine == null or _panel or _popup or not engine.sleep.is_empty():
		return
	var pts: Array = world.mark_points()
	if pts.is_empty():
		return
	var vs := get_viewport_rect().size
	var inner := Rect2(Vector2(70, 120), vs - Vector2(140, 290))      # clear of the bars, the buttons and the Pad
	var me: Vector3 = world.castaway.spot3()
	var best := Vector3.ZERO
	var best_d := INF
	for p in pts:
		var sp: Vector2 = world.cam.unproject_position(p)
		if not world.cam.is_position_behind(p) and Rect2(Vector2.ZERO, vs).grow(-20.0).has_point(sp):
			return      # a goal is in view: its own arrow does the job
		var dd: float = Vector2(p.x - me.x, p.z - me.z).length()
		if dd < best_d:
			best_d = dd
			best = p
	var loc: Vector3 = world.cam.to_local(best)
	var dir := Vector2(loc.x, -loc.y)
	if loc.z < 0.0:      # in front of the camera but off the side: the real screen direction
		dir = world.cam.unproject_position(best) - vs / 2.0
	if dir.length() < 0.001:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var c := vs / 2.0
	var reach := INF      # how far along `dir` the inner rectangle's edge is
	if absf(dir.x) > 0.001:
		reach = minf(reach, ((inner.end.x if dir.x > 0.0 else inner.position.x) - c.x) / dir.x)
	if absf(dir.y) > 0.001:
		reach = minf(reach, ((inner.end.y if dir.y > 0.0 else inner.position.y) - c.y) / dir.y)
	var at := c + dir * reach
	var k := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.008)
	var side := Vector2(-dir.y, dir.x)
	var tip := at + dir * 20.0 * k
	var poly := PackedVector2Array([tip, at - dir * 14.0 + side * 17.0 * k, at - dir * 5.0, at - dir * 14.0 - side * 17.0 * k])
	var rim := PackedVector2Array()
	for q in poly:
		rim.append(at + (q - at) * 1.3)
	_goal_ptr.draw_colored_polygon(rim, Color(0, 0, 0, 0.55))
	_goal_ptr.draw_colored_polygon(poly, Color(1.0, 0.82, 0.25))
	var txt := "%d m" % int(round(best_d))
	var f := get_theme_default_font()
	var tp := at - dir * 44.0 + Vector2(-f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x / 2.0, 6.0)
	_goal_ptr.draw_string_outline(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.8))
	_goal_ptr.draw_string(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.93, 0.7))

## Every frame: the glowing outline on what he is facing (not while busy, asleep or in a menu).
func _update_focus() -> void:
	if world == null:
		return
	if not engine.sleep.is_empty() or engine.busy() or _panel or _popup or world.castaway.walking:
		world.set_focus(Rect2(), "")
		return
	var it := nearest_interactable(FOCUS_REACH, true)
	if it.is_empty():
		world.set_focus(Rect2(), "")
	else:
		world.set_focus(it.rect, str(it.id))

## A: the nearest thing within reach is "tapped" (its menu opens, or the haul / shore starts); if
## nothing is near, the castaway's own menu.
func _pad_use() -> void:
	if _popup:
		_close_popup()
		return
	var c = world.castaway
	var best := nearest_interactable(PAD_REACH)
	if best.is_empty():
		if World.near_water(c.position) and c.position.y > 0.0:      # by the water anywhere along the beach
			_shallows_menu(world.to_screen(c.position, 1.2))
		else:
			_show_toast(tr("Nothing close. Walk up to something."))
		return
	var bid := str(best.id)
	var dx: float = best.probe.x - c.position.x
	if absf(dx) > 4.0:
		c.facing = signf(dx)      # turn to it first (owner, 2026-11-17)
	c.face_to(best.probe)
	# A just does the thing: gather a pile, shake a palm (no list)
	if bid.begins_with("spot:"):
		_try("gather", bid.substr(5))
		return
	if bid.begins_with("palm:"):
		var pid := bid.substr(5)
		if engine.count("stone_axe") > 0 and pid in engine.choppable_palms() and str(engine.tut_step().get("id", "")) == "chop":
			_try("chop", pid)      # the opening's chop step: X fells the palm
		else:
			_try("shake", pid)
		return
	if bid.begins_with("look:"):
		_try("look", bid.substr(5))
		return
	# Dispatch by id: hit() at the probe would return Johnny herself when she stands in front of a crate
	# (owner, 2026-11-17: "i cannot open/use the crate").
	var scr: Vector2 = world.to_screen(best.probe, 0.8)
	if bid.begins_with("debris:"):
		_try("haul", bid.substr(7))
	elif bid.begins_with("structure:"):
		_structure_menu(bid.substr(10), scr)
	elif bid == "shore":
		_try("shore", "")
	elif bid == "cave":
		# _try("inspect", "")
		_use_rock(scr)
	elif bid.begins_with("door:"):
		_use_door(bid.substr(5), scr)
	elif bid.begins_with("thing:"):
		_try("cave", bid.substr(6))
	elif bid == "shallows":
		_shallows_menu(scr)
	else:
		_on_tap(best.probe, scr)

## X: the action menu (sleep, nap, craft, bag, odd jobs, pastimes).
func _pad_actions() -> void:
	if _popup:
		_close_popup()
		return
	var c = world.castaway
	_johnny_menu(world.to_screen(c.position, 1.4))

## B: close a menu, else cancel the action in progress, else crouch (or stand up).
func _pad_back() -> void:
	if _popup:
		_close_popup()
	elif engine.busy():
		engine.cancel(0)
		after_change()
	elif world and world.castaway:
		_count_step("crouch")
		world.castaway.toggle_crouch()

## A: jump (a menu open: close it first).
func _pad_jump() -> void:
	if _popup:
		_close_popup()
		return
	if world and world.castaway and engine.sleep.is_empty() and not engine.busy():
		world.castaway.jump()
		_count_step("jump")

## Y: the crafting screen, once the tutorial has shown it (the 🔨 button).
func _pad_craft() -> void:
	_close_popup()
	if not engine.tut_reached("craft"):
		_show_toast(tr("Nothing to craft with yet. Gather first."))
		return
	_open_craft()

# ================================================================ Johnny on screen

## The thing `kind` on `target` works on (plate pixels), so she can face it; null = no particular side.
func _face_point(kind: String, target: String):
	match kind:
		"look":
			return D.LOOKS[target].pos
		"dismantle":
			return D.CAMP[target].pos
		"haul":
			return D.DEBRIS[target].pos
		"gather":
			return D.SPOTS[target].pos
		"shake", "chop":
			return D.PALMS[target].pos
		"fish", "seawater", "spear":
			return D.SHALLOWS.pos
		"plant", "harvest":
			return D.CAMP.garden_plot.pos
		"empty_trap":
			return D.CAMP.fish_trap.pos
		"fuel", "light":
			return D.CAMP.campfire.pos
		"tally":
			return D.CAMP.crafting_stump.pos
		"shore":
			return D.SHORE.pos
		"inspect":
			return D.CAVE.pos
		"enter":
			return D.CAVE.pos if engine.place == "" else Cave.door_pos(engine.place, target)
		"cave":
			return Cave.thing_pos(target)
		"craft":
			var r := D.recipe(target)
			var st: String = str(r.get("station", "hands"))
			if str(r.get("out", "")) == "hammock":      # tying it on at palm A (owner 2026-12-16)
				return D.PALMS.A.pos
			if r.get("out_type", "") == "structure" and D.CAMP.has(r.out):
				return D.CAMP[r.out].pos
			if D.STATION_STRUCTURE.has(st) and D.CAMP.has(D.STATION_STRUCTURE[st]):
				return D.CAMP[D.STATION_STRUCTURE[st]].pos
	return null

## Where `kind` on `target` happens (plate pixels).
func _stand_spot(kind: String, target: String) -> Vector2:
	match kind:
		"look":
			return D.LOOKS[target].stand
		"dismantle":
			return D.CAMP[target].stand
		"haul":
			return D.DEBRIS[target].stand
		"gather":
			return D.SPOTS[target].stand
		"shake", "chop":
			return D.PALM_STAND[target]
		"fish", "seawater", "spear":
			return D.SHALLOWS.stand
		"plant", "harvest":
			return D.CAMP.garden_plot.stand
		"empty_trap":
			return D.CAMP.fish_trap.stand
		"fuel", "light":
			return D.CAMP.campfire.stand
		"tally":
			return D.CAMP.crafting_stump.stand
		"shore":
			return D.SHORE.stand
		"inspect":
			return D.CAVE.stand
		"enter":
			return D.CAVE.stand if engine.place == "" else Cave.door_stand(engine.place, target)
		"cave":
			return Cave.thing_stand(target)
		"pastime":
			if target == "grab_crab":
				return _crab_spot if _crab_spot != Vector2.ZERO else (world.castaway.position if world else D.START_POS)
			var st = Pastimes.get_pastime(target).get("stand", null)
			if st is String:      # "water": a step into the shallows; "campfire": next to the fire
				if st == "water":      # swim: wade out to where it is deep enough; splash: a step in
					return D.SHALLOWS.stand + Vector2(0, 330 if str(target) == "swim" else 150)
				return D.CAMP.campfire.stand
			return st if st != null else (world.castaway.position if world else D.START_POS)
		"craft":
			var r := D.recipe(target)
			var st: String = str(r.get("station", "hands"))
			if r.get("out_type", "") == "structure" and D.CAMP.has(r.out):
				return D.CAMP[r.out].stand
			if D.STATION_STRUCTURE.has(st) and D.CAMP.has(D.STATION_STRUCTURE[st]):
				return D.CAMP[D.STATION_STRUCTURE[st]].stand
			if D.STATIONS.has(st):
				return D.STATIONS[st]
	return world.castaway.position if world else D.START_POS

func _bed_spot(bed: String) -> Vector2:
	match bed:
		"hammock":
			return D.CAMP.hammock.pos + Vector2(0, -6)
		"moss_bed":
			return D.CAMP.moss_bed.pos
		"shade":
			if _in_cave():
				return world.castaway.position
			if engine.structures.has("hammock"):
				return D.CAMP.hammock.pos + Vector2(0, -6)
			return Vector2(-469, -165)
		"frond_bed":
			return D.CAMP.frond_bed.pos + Vector2(0, -4)
		"frond_shelter", "tent", "tent_mattress":
			return D.CAMP.frond_shelter.pos + Vector2(10, 4)
		"treehouse":
			return D.CAMP.treehouse.pos + Vector2(0, -4)
	return world.castaway.position if world else D.START_POS

func _place_johnny_now() -> void:
	if world == null:
		return
	if engine.place != world.place:
		_show_place()
	var c = world.castaway
	c.walking = false
	if not engine.sleep.is_empty():
		c.position = _bed_spot(str(engine.sleep.bed)) if engine.sleep.bed != "sand" else World.walk_point(c.position)
	elif not engine.active().is_empty():
		c.position = _stand_spot(engine.active().kind, engine.active().target)

func _update_johnny() -> void:
	var c = world.castaway
	c.mood = engine.mood
	if engine.place != world.place or _fade != null:      # on her way through a door: her work waits
		c.walking = false
		c.pose = "idle"
		var job: Dictionary = engine.active()
		if not job.is_empty():
			var wait_s: float = get_process_delta_time() * time_scale
			job.start = float(job.start) + wait_s
			job.end = float(job.end) + wait_s
		if engine.place != world.place or engine.sleep.is_empty():
			return
	if not engine.sleep.is_empty():
		c.walking = false
		var kind := str(engine.sleep.kind)
		if kind in ["collapse", "faint"]:
			c.pose = "collapse"
		elif world.in_hammock():
			c.pose = "hammock"
			c.position = D.CAMP.hammock.pos + Vector2(0, 2)
			return
		else:
			c.pose = "sleep"
		if engine.sleep.bed != "sand":
			c.position = _bed_spot(str(engine.sleep.bed))
		return
	var a: Dictionary = engine.active()
	c.job = "" if a.is_empty() else (str(a.target) if a.kind == "pastime" else str(a.kind))
	if not a.is_empty() and a.kind == "haul" and str(a.target) == "crate":
		c.job = "open_crate"      # owner 2026-12-16: "open the crate - shes pushing"
	if not a.is_empty():
		c.job = _job_look(str(a.kind), str(a.target), c.job)
	if a.is_empty():
		if not c.walking:
			c.pose = "idle"
		return
	var spot := _stand_spot(a.kind, a.target)
	if c.position.distance_to(spot) > 3.0:
		if not c.walking or c.target.distance_to(spot) > 3.0:
			c.walk_to(spot)
		c.pose = "walk"
		# the job's clock waits while she walks there (owner 2026-12-16: a 12 s shake was over before she
		# reached the palm, so she arrived, did nothing and danced)
		var held: float = get_process_delta_time() * time_scale
		a.start = float(a.start) + held
		a.end = float(a.end) + held
		return
	# arrived: turn to the thing being worked on (owner, 2026-11-17: sat next to the pebbles with her back to them)
	var fp = _face_point(str(a.kind), str(a.target))
	if fp != null and absf(fp.x - c.position.x) > 4.0:
		c.facing = signf(fp.x - c.position.x)
	if fp != null:
		c.face_to(fp)      # Beached 2: turn all the way to it, not just left / right
	if a.kind == "pastime":
		c.pose = str(Pastimes.get_pastime(a.target).get("pose", "sit"))
		if str(Pastimes.get_pastime(a.target).get("stand", "")) == "campfire":
			c.facing = signf(D.CAMP.campfire.pos.x - c.position.x)      # face the fire
			c.face_to(D.CAMP.campfire.pos)
		return
	# c.pose = {"chop": "chop", "fish": "fish", "spear": "fish", "shake": "wave", "inspect": "idle", "empty_trap": "work"}.get(a.kind, "work")
	# c.pose = {"chop": "chop", "fish": "fish", "spear": "fish", "inspect": "idle", "empty_trap": "work"}.get(a.kind, "work")
	# 2027-01-01: "idle" kept her from playing the listening clip at the big rock: she just stood about there
	c.pose = {"chop": "chop", "fish": "fish", "spear": "fish", "empty_trap": "work"}.get(a.kind, "work")

## Little bursts where something just happened (dust when gathering / salvaging, sparks when made, chips for the crate).
func _fx_event(e: Dictionary) -> void:
	var c = world.castaway
	var front: Vector2 = c.position + c.forward() * 45.0
	match str(e.type):
		"gathered":
			world.burst(front, "dust")
		"hauled":
			var pos: Vector2 = D.DEBRIS[str(e.id)].pos + Vector2(0, -20) if D.DEBRIS.has(str(e.id)) else front
			world.burst(pos, "chips" if str(e.id) == "crate" else "dust")
		"crate_opened":
			world.burst(front + Vector2(0, -20), "spark")
		"crafted":
			world.burst(c.position + Vector2(0, -70), "spark")
		"structure_built":
			var sid := str(e.id)
			world.burst((D.CAMP[sid].pos if D.CAMP.has(sid) else c.position) + Vector2(0, -30), "spark")

func _handle_events(evs: Array) -> void:
	for e in evs:
		_fx_event(e)
		match str(e.type):
			"say":
				if _bubble_queue.size() < 3:
					_bubble_queue.append(e.text)
			"quest":
				var q := D.quest(str(e.id))
				_show_toast("📜 " + tr("Quest done: %s") % D.quest_name(q))
				_sfx("win")
				world.castaway.play_once("wave", 2.0)
				after_change()
			"side":
				_show_toast("🎯 " + tr("Quest done: %s") % Quests.quest_name(Quests.get_quest(str(e.id))))
				_sfx("win")
			"tut":
				_sfx("record")
				after_change()
			"mission":      # a main mission of the opening is done
				_show_toast("✔ " + tr("Mission done: %s") % tr(str(D.MISSIONS.get(str(e.done), {}).get("title", ""))))
				_sfx("win")
				world.castaway.play_once("wave", 2.0)
			"tut_done":
				_show_toast("🏝 " + tr("You can take it from here."))
				_sfx("win")
				after_change()
				if _demo_over():
					create_tween().tween_callback(home.demo_home.bind("beached2")).set_delay(4.0)
			"intro_done":
				_show_toast("🛏 " + tr("Day 1 sorted. Sleep well."))
				_sfx("win")
			"daily":
				_show_toast("☀ " + tr("Daily done: %s.") % tr(str(Quests.daily(str(e.id)).en)))
				_sfx("win")
			"project_done":
				_show_toast("🏗 " + tr("Finished building: %s.") % Projects.project_name(Projects.get_project(str(e.id))))
				_sfx("win")
				after_change()
			"note":
				_show_note(format_entry(e) if e.has("args") else str(e.text))
			"streak":
				pass      # no streak on screen (owner, 2026-11-11); the shore bonus still happens quietly
				_sfx("win")
			"pastime":
				var say := str(Pastimes.get_pastime(str(e.id)).get("say", ""))
				if say != "":
					_bubble_queue.append(say)      # the easter eggs' line in the bubble
				after_change()
			"shore":
				_show_toast("🌊 " + tr("Something washed ashore."))
				after_change()
			"start":
				match str(e.get("kind", "")):
					"chop":
						SoundLib.play(self, "rpg/chop")
					"haul":
						SoundLib.play(self, "impact/plank_medium", -4.0)
					"craft":
						SoundLib.play(self, "impact/wood_light", -4.0)
					"gather", "plant", "harvest":
						SoundLib.play(self, "rpg/handle_small_leather")
				after_change()
			"sleep":
				SoundLib.play(self, "rpg/cloth", -4.0)
				after_change()
			"wake", "heal":
				after_change()
			"fail", "broke":
				world.castaway.play_once("facepalm", 2.0)
				after_change()
			"eat", "drink":
				world.castaway.play_once(str(e.type), 1.8)
			"discover":
				_show_toast("💡 " + tr("New recipe: %s") % _name(str(D.recipe(str(e.id)).get("out", ""))))
				world.castaway.play_once("shrug", 2.0)
				_sfx("record")
			"low":
				_sfx("notify")
			"ready":
				_show_toast({"garden": "🧺 " + tr("The garden is ready to harvest."), "trap": "🪤 " + tr("The fish trap is full."),
					"rain": "💧 " + tr("The rain catcher is full.")}.get(str(e.what), ""))
				_sfx("notify")
			"dailies_done":
				_show_toast("🌟 " + tr("Everything on today's list is done!"))
				_sfx("win")
				world.castaway.react("cheer", 2.0)
			"cave_listen":
				_odd("knock")
			"tenant":
				_show_note(str(Cave.NOTES[int(e.n)]), "✉ " + tr("A note from the Tenant"))
				_sfx("record")
			"cave_line":
				var cl: String = str(Cave.LINES[str(e.line)])
				_say_now(cl)
				if str(e.line) == "hatched":
					_sfx("win")
					world.castaway.react("cheer", 2.5)
			"cave":
				_cave_used(str(e.id))

## Owner 2027-01-01: "See if we can make the game offer notifications when the player has completed all actions." When the
## last job on the list is over (not after each little tap: two jobs or more, or one of a quarter of a minute) a toast,
## a chime and now and then a word from her. With the window in the background see beached2_watch.gd.
var _jobs_n := 0
var _jobs_from := 0
var _jobs_on := false
func _watch_jobs() -> void:
	var on: bool = not engine.queue.is_empty() or not engine.sleep.is_empty()
	if on and not _jobs_on:
		_jobs_from = Time.get_ticks_msec()
		_jobs_n = 0
	if on:
		_jobs_n = maxi(_jobs_n, engine.queue.size())
	elif _jobs_on and engine.tut < 0 and (_jobs_n >= 2 or Time.get_ticks_msec() - _jobs_from > 15000):
		_show_toast("✔ " + tr("All done. Nothing left on the list."))
		_sfx("notify")
		if _bubble_queue.is_empty() and randf() < 0.5:
			_bubble_queue.append(D.LINES.all_done[randi() % D.LINES.all_done.size()])
	_jobs_on = on

func _update_bubble() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if t > _bubble_until and not _bubble_queue.is_empty():
		_bubble_label.text = tr(str(_bubble_queue.pop_front()))
		# the box is as wide as its text (up to 300 px, then it wraps)
		var bw: float = _bubble_label.get_theme_font("font").get_string_size(_bubble_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		_bubble_label.custom_minimum_size = Vector2(clampf(bw + 8.0, 40.0, 300.0), 0)
		_bubble_until = t + 4.2
		_pop_in(_bubble)
	_bubble.visible = t < _bubble_until
	if _bubble.visible:
		_bubble.pivot_offset = Vector2(_bubble.size.x / 2.0, _bubble.size.y)
		var sp: Vector2 = world.to_screen(world.castaway.position, world.castaway.head_lift())
		_bubble.reset_size()
		var vs := get_viewport_rect().size
		# _bubble.position = Vector2(clampf(sp.x - _bubble.size.x / 2.0, 8.0, vs.x - _bubble.size.x - 8.0),
		# 	clampf(sp.y - _bubble.size.y - 14.0, 70.0, vs.y - _bubble.size.y))
		# 2026-12-22: never over the mission list (it covered the steps)
		var top := 70.0
		if _quest and _quest.is_visible_in_tree():
			top = maxf(top, _quest.get_global_rect().end.y + 6.0)
		_bubble.position = Vector2(clampf(sp.x - _bubble.size.x / 2.0, 8.0, vs.x - _bubble.size.x - 8.0),
			clampf(sp.y - _bubble.size.y - 14.0, top, maxf(top, vs.y - _bubble.size.y)))
	if _toast.visible and t > _toast_until:
		_toast.visible = false

# ================================================================ input

var _touch_seen := false
var _drags := {}      # pointer (-1 = mouse, else finger) -> [where it went down, where it is, has it moved]

func _cam_drag(id: int, pos: Vector2) -> void:
	var d: Array = _drags[id]
	var rel: Vector2 = pos - d[1]
	if not d[2] and pos.distance_to(d[0]) < 14.0:
		return
	if _drags.size() >= 2:      # two fingers: their distance is the zoom
		var other: Vector2 = pos
		for k in _drags:
			if k != id:
				other = _drags[k][1]
		world.turn_camera(0.0, 0.0, (d[1].distance_to(other) - pos.distance_to(other)) * 0.02)
	elif d[2]:
		world.turn_camera(-rel.x * 0.006, rel.y * 0.004)
	d[1] = pos
	d[2] = true

func _unhandled_input(event: InputEvent) -> void:
	if not started or engine == null or world == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9:
			_toggle_debug()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_9 and event.ctrl_pressed:     # dev: Ctrl+9 cycles time x1 -> x60 -> x3600 (owner, 2026-11-19)
			time_scale = {1.0: 60.0, 60.0: 3600.0}.get(time_scale, 1.0)
			save_debug()
			_show_toast("⏩ x%d" % int(time_scale))
			get_viewport().set_input_as_handled()
			return
		# keyboard twins of the buttons (WASD walks through the Pad's own actions; K L J I are A B X Y too)
		var key_btn := {KEY_SPACE: _pad_jump, KEY_C: _pad_back, KEY_E: _pad_use, KEY_Q: _pad_craft}
		if key_btn.has(event.keycode) and started and not _panel and not home.is_home_visible():
			key_btn[event.keycode].call()
			if event.keycode == KEY_SPACE:      # jump and crouch count for the opening from these keys too
				_tut_a = true
			elif event.keycode == KEY_C and _tut_a:
				engine.tut_event("ab")
			get_viewport().set_input_as_handled()
			return
		var dir := {KEY_LEFT: Vector2(-80, 0), KEY_RIGHT: Vector2(80, 0), KEY_UP: Vector2(0, -50), KEY_DOWN: Vector2(0, 50)}
		if dir.has(event.keycode):
			_walk_to(world.castaway.position + world.stick_to_island(dir[event.keycode]))
			get_viewport().set_input_as_handled()
		return
	# Beached 2 (owner, 2026-12-14): dragging on the scene turns the camera, a press that does not move is a
	# tap; the wheel or a pinch moves the camera nearer or further. Touches the pad took never arrive here.
	# Phones send each touch also as an emulated mouse event: once a real touch is seen the mouse is ignored.
	if event is InputEventMouseButton and event.pressed and not _touch_seen and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		world.turn_camera(0.0, 0.0, -0.7 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.7)
		get_viewport().set_input_as_handled()
		return
	var tap_pos := Vector2.INF
	if event is InputEventScreenTouch:
		_touch_seen = true
		if event.pressed:
			_drags[event.index] = [event.position, event.position, false]
		elif _drags.has(event.index):
			var d: Array = _drags[event.index]
			_drags.erase(event.index)
			if not d[2]:
				tap_pos = d[0]
	elif event is InputEventScreenDrag and _drags.has(event.index):
		_cam_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not _touch_seen:
		if event.pressed:
			_drags[-1] = [event.position, event.position, false]
		elif _drags.has(-1):
			var d2: Array = _drags[-1]
			_drags.erase(-1)
			if not d2[2]:
				tap_pos = d2[0]
	elif event is InputEventMouseMotion and _drags.has(-1) and not _touch_seen:
		_cam_drag(-1, event.position)
		# with a mouse the "A and B" step is looking around (owner 2026-12-26)
		if _drags[-1][2] and _mouse_mode() and str(engine.tut_step().get("id", "")) == "buttons":
			engine.tut_event("ab")
	if tap_pos == Vector2.INF:
		return
	event = InputEventMouseButton.new()
	event.position = tap_pos
	get_viewport().set_input_as_handled()
	if _popup:
		_close_popup()
		return
	if _panel:
		return
	# if engine.tut >= 0 and engine.tut < 2:      # walking and the buttons are learned with the stick and A / B
	# 	_show_toast(tr("Use the stick to walk."))
	# 	return
	# Beached 2: the tap is a ray into the 3D scene (what it hits first), else the spot on the sand under it
	var p: Vector2 = world.from_screen(event.position)
	if engine.tut < 0 and world.nature and world.place == "":      # the opening keeps its taps for the story
		var beast: String = world.nature.wildlife.at_screen(event.position)
		# a job keeps its tap: what the quest marks always, anything else she can use once the animal is an old friend
		var under: Dictionary = world.hit_screen(event.position)
		var what := str(under.get("type", ""))
		var uid := what + (":" + str(under.id) if under.has("id") else "")
		if uid in world.mark_ids or (what != "" and not beast.begins_with("!") and engine.flags.get("met", {}).has(beast)):
			beast = ""
		if beast != "" and (_crabs == null or _crabs.hit(p) < 0):
			_meet(beast)
			return
	_on_tap(p, event.position, world.hit_screen(event.position))

# ================================================================ the cave (beached2_cave_data.gd)

## The big rock from outside: shut, she listens at it; open, she goes in (and may still listen, while nobody has answered).
func _use_rock(screen: Vector2) -> void:
	if not engine.cave_open():
		_try("inspect", "")
	elif engine.flags.get("odd", {}).has("knock") or str(engine.quest).begins_with("C"):
		_try("enter", "hall")
	else:
		_popup_at(screen, tr("The big rock"), [_opt("enter", "hall"), _opt("inspect", "")])

func _use_door(to: String, screen: Vector2) -> void:
	if to == "tide" and not engine.tide_open():
		_popup_at(screen, "🌊 " + tr("The sea is in there. It leaves in %s.") % _mins_text((engine.tide_opens_at() - engine.t) / 60.0),
			[["💤 " + tr("Doze until the tide goes out"), _wait_for_tide, ""]])
		return
	_try("enter", to)

func _wait_for_tide() -> void:
	_close_popup()
	engine.wait_for_tide()
	_handle_events(engine.pop_events())
	after_change()

## She has looked at (or reached into) something in the cave.
func _cave_used(id: String) -> void:
	match id:
		"paintings":
			_open_paintings()
		"shelves":
			_open_shelves()
		"letters":
			_open_letters()
		"desk":
			_say_now(Cave.LINES.desk)
			_open_letters()
		"bath":
			_say_now(Cave.LINES.bath[randi() % Cave.LINES.bath.size()])
			world.castaway.react("cheer", 2.0)
		"nest":
			if engine.nest_state() == "waiting":
				_say_now(Cave.LINES.nest)
		_:
			_say_now(Cave.LINES.pool[randi() % Cave.LINES.pool.size()])
	after_change()

func _wrapped(body: Control, text: String, size := 24, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.text = text
	l.modulate = col
	body.add_child(l)
	return l

func _open_paintings() -> void:
	var body := _open_panel("🖌 " + tr("The paintings"))
	var blank := 0
	for p in Cave.PAINTINGS:
		var n: int = engine.deed(p)
		if n <= 0:
			blank += 1
			continue
		_wrapped(body, "• " + (tr(str(p.en)) % n if p.get("n", false) else tr(str(p.en))))
	if blank > 0:
		_wrapped(body, tr("There is room on the wall for %d more. It seems to be waiting.") % blank, 21, Color(0.75, 0.85, 1.0))

## The shelves: what is in the bag and not here yet goes up with a tap, the rest stands there with its label.
func _open_shelves() -> void:
	var have: Array = engine.exhibits()
	var body := _open_panel("🏺 " + tr("The shelves") + "  %d/%d" % [have.size(), Cave.EXHIBITS.size()])
	for id in engine.exhibits_to_put():
		var b := Button.new()
		b.text = tr("Put on the shelf: %s") % _name(str(id))
		b.icon = Slot.icon_of(str(id))
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_put_exhibit.bind(str(id)))
		body.add_child(b)
	for id in have:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var ic := TextureRect.new()
		ic.texture = Slot.icon_of(str(id))
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(48, 48)
		row.add_child(ic)
		var l := _wrapped(row, tr(Cave.label(str(id))), 23)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		body.add_child(row)
	if have.size() < Cave.EXHIBITS.size() and engine.exhibits_to_put().is_empty():
		_wrapped(body, tr("Nothing new in the bag for the shelves. The beach has more."), 21, Color(0.75, 0.85, 1.0))

func _put_exhibit(id: String) -> void:
	if not engine.put_exhibit(id):
		return
	_sfx("click")
	var evs: Array = engine.pop_events()
	after_change()
	_open_shelves()
	if engine.exhibits().size() == Cave.EXHIBITS.size():
		_show_toast("🏺 " + tr("The shelves are full. Somebody should charge admission."))
		_sfx("win")
	_handle_events(evs)      # a finished quest's note opens over the shelves

func _open_letters() -> void:
	var body := _open_panel("✉ " + tr("The Tenant's notes"))
	var notes: Array = engine.flags.get("notes", [])
	for i in notes:
		_wrapped(body, "\"%s\"" % tr(str(Cave.NOTES[int(i)])), 24)
	if notes.is_empty():
		_wrapped(body, tr("Nothing here yet. Somebody took the pen."))

## Tapped an animal (or Gary, the duck, the buoy): she says something true about it, and the journal counts it.
func _meet(id: String) -> void:
	if id.begins_with("!"):
		_odd(id.substr(1))
		return
	var a: Dictionary = Eggs.ANIMALS.get(id, {})
	if a.is_empty():
		return
	_say_now(str(a.fact))
	if id in ["gull", "parrot"]:
		world.nature._play("gull" if id == "gull" else "squawk", -12.0)
	if engine.meet(id):
		_show_toast("🐾 " + tr("New animal: %s") % tr(str(a.en)) + "  (%d/%d)" % [engine.flags.met.size(), Eggs.ANIMALS.size()])
		_sfx("record")
		after_change()

## Her next line, before anything that waits.
func _say_now(text: String) -> void:
	_bubble_queue.push_front(text)
	_bubble_until = 0.0

## Something silly happened (beached2_eggs.gd ODD): each time her next line about it; the last line is the find.
func _odd(id: String, line := "") -> void:
	var says: Array = [line] if line != "" else Eggs.SAYS.get(id, [])
	var k := "odd:" + id
	var n := int(engine.stats.get(k, 0))
	engine.stats[k] = n + 1
	if not says.is_empty():
		_say_now(str(says[mini(n, says.size() - 1)]))
	match id:
		"gary":
			if n >= says.size() - 1:
				world.nature.wildlife.gary_blink = 0.25
		"duck":
			world.nature._play("squeak", -8.0)
		"dance":
			_crabs.dance(9.0)
			world.castaway.react("cheer", 3.0)
	if n >= says.size() - 1 and engine.found_odd(id):
		_show_toast("🥚 " + tr("Odd thing found: %s") % tr(str(Eggs.odd(id).en)) + "  (%d/%d)" % [engine.flags.odd.size(), Eggs.ODD.size()])
		_sfx("record")
		after_change()

var _jumps := 0
var _steps_ab: Array = []      # when she last jumped / crouched, for the crab dance
var _idle_s := 0.0
var _odd_wait := 5.0
## The odd things nobody taps: looked for a few times a minute, never during the opening.
func _odd_tick(dt: float) -> void:
	if engine.tut >= 0 or _panel or _popup:
		_idle_s = 0.0
		return
	_idle_s = _idle_s + dt if engine.queue.is_empty() and engine.sleep.is_empty() and not world.castaway.walking else 0.0
	if _idle_s > 180.0:
		_idle_s = -600.0
		_odd("stare")
	_odd_wait -= dt
	if _odd_wait > 0.0 or not engine.sleep.is_empty():
		return
	_odd_wait = 4.0
	var have: Dictionary = engine.flags.get("odd", {})
	var d := Time.get_datetime_dict_from_system()
	var key := Eggs.day_key(d)
	if key != "" and str(engine.flags.get("odd_day", "")) != "%d-%s" % [int(d.year), key]:
		engine.flags["odd_day"] = "%d-%s" % [int(d.year), key]
		_odd("calendar", str(Eggs.DAYS[key]))
	elif int(d.hour) == 3 and not have.has("late"):
		_odd("late")
	elif not have.has("name") and Eggs.name_line(engine.cname) != "":
		_odd("name", Eggs.name_line(engine.cname))
	elif not have.has("answer") and int(engine.stats.get("got:stone", 0)) >= 42:
		_odd("answer")
	elif not have.has("sticks") and engine.count("stick") >= 100:
		_odd("sticks")
	elif not have.has("boots") and engine.count("boot") >= 2:
		_odd("boots")
	elif not have.has("sea_level") and int(engine.stats.get("sunk:stone", 0)) >= 10:
		_odd("sea_level")

## Jumping and crouching count (Space / C, the Pad's A / B).
func _count_step(what: String) -> void:
	if engine == null or engine.tut >= 0:
		return
	if what == "jump":
		_jumps += 1
		if _jumps == 30:
			_odd("gravity")
	var now := Time.get_ticks_msec()
	if not _steps_ab.is_empty() and (str(_steps_ab[-1][0]) == what or now - int(_steps_ab[-1][1]) > 2500):
		_steps_ab.clear()
	_steps_ab.append([what, now])
	if _steps_ab.size() >= 6:
		_steps_ab.clear()
		_odd("dance")

func _on_tap(p: Vector2, screen: Vector2, pre: Dictionary = {}) -> void:
	var ci: int = _crabs.hit(p) if _crabs != null and is_instance_valid(_crabs) and not _crabs.held() else -1
	if ci >= 0:
		var why: String = engine.pastime_block("grab_crab")
		if why == "":
			_crab_spot = World.walk_point(_crabs.hold(ci))
		if _crabs.is_king(ci):      # nobody eats the king
			_odd("crown")
			_crabs.release(false)
			return
		_try("pastime", "grab_crab")
		if engine.queue.filter(func(q): return q.kind == "pastime" and q.target == "grab_crab").is_empty():
			_crabs.release(false)
		return
	var h: Dictionary = pre if not pre.is_empty() else world.hit(p)
	match str(h.type):
		"johnny":
			engine.tap_johnny()
			_handle_events(engine.pop_events())
			_johnny_menu(screen)
		"debris":
			_try("haul", h.id)
		"spot":
			_spot_menu(str(h.id), screen)
		"palm":
			_palm_menu(str(h.id), screen)
		"look":
			_try("look", str(h.id))
		"structure":
			_structure_menu(str(h.id), screen)
		"shore":
			_try("shore", "")
		"cave":
			# _try("inspect", "")
			_use_rock(screen)
		"door":
			_use_door(str(h.id), screen)
		"thing":
			_try("cave", str(h.id))
		"shallows":
			_shallows_menu(screen)
		_:
			_idle_s = 0.0
			_walk_to(p)

func _walk_to(p: Vector2) -> void:
	if engine.busy():
		_show_toast(tr("Busy. Tap an action in the list to cancel it."))
		return
	# she walks there; a second tap close by within DOUBLE_TAP runs (owner 2026-12-15)
	var now := Time.get_ticks_msec()
	var fast := (now - _last_tap_ms < int(DOUBLE_TAP * 1000.0) and p.distance_to(_last_tap_at) < 90.0) or Input.is_key_pressed(KEY_SHIFT)
	_last_tap_ms = now
	_last_tap_at = p
	world.castaway.walk_to(World.walk_point(p), fast)

## Sometimes she reacts to being told what to do, more often the happier or unhappier she is (owner 2026-12-16:
## "do that when she recieves a command too, sometimes. more on extreme emotions").
func _react_to_command() -> void:
	var m: float = engine.mood
	var chance := 0.5 if (m >= 85.0 or m <= 15.0) else (0.15 if (m >= 65.0 or m <= 30.0) else 0.04)
	if randf() >= chance or not engine.sleep.is_empty():
		return
	var happy := m >= 50.0
	world.castaway.react("cheer" if happy else "complain", 1.8 if happy else 2.4)
	var cat := ("cmd_elated" if m >= 85.0 else "cmd_happy") if happy else ("cmd_miserable" if m <= 15.0 else "cmd_grumpy")
	_on_mood_line(cat)

## A line from D.LINES in her bubble (her own cheers and grumbles).
func _on_mood_line(cat: String) -> void:
	var egg := str(engine.egg()) if engine else ""
	if egg in ["heather", "emilia"] and randf() < 0.4:      # her own lines now and then (owner 2026-12-16)
		cat = "egg_" + egg
	var lines: Array = D.LINES.get(cat, [])
	if lines.is_empty() or _bubble_queue.size() >= 2:
		return
	_bubble_queue.append(lines[randi() % lines.size()])

## The pet parrot: a line back, a little cheer (once an hour counts).
func _talk_parrot() -> void:
	_close_popup()
	var lines: Array = D.LINES.get("parrot", [])
	if not lines.is_empty():
		_bubble_queue.append(lines[randi() % lines.size()])
	if engine.t - float(engine.flags.get("parrot_talk", 0.0)) > 3600.0:
		engine.flags["parrot_talk"] = engine.t
		engine.mood = clampf(engine.mood + 3.0, 0.0, 100.0)
		engine.bump("parrot_talks")
	world.castaway.play_once("wave", 2.0)
	after_change()

## Beach Arcade (GP11): a round of Crab Whack in a panel; the best score is kept in the stats.
func _play_arcade() -> void:
	var body := _open_panel("🕹 " + tr("Crab Whack"))
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 18)
	info.text = tr("Tap the crabs before they hide. Golden crabs count three.") + "\n" + \
		tr("Best: %d") % int(engine.stats.get("arcade_best", 0))
	body.add_child(info)
	var game = load("res://scripts/games/beached2/beached2_arcade.gd").new()
	game.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(game)
	game.finished.connect(_arcade_over.bind(info, body))

func _arcade_over(score: int, info: Label, body: VBoxContainer) -> void:
	var best: bool = engine.arcade_played(score)
	_sfx("record" if best and score > 0 else "win")
	info.text = (tr("New record: %d crabs!") if best and score > 0 else tr("%d crabs. Best: %d.")) % \
		([score] if best and score > 0 else [score, int(engine.stats.get("arcade_best", 0))])
	if is_instance_valid(body):
		var again := Button.new()
		again.text = "🔁 " + tr("Play again")
		again.custom_minimum_size = Vector2(220, 50)
		again.pressed.connect(_play_arcade)
		body.add_child(again)
		body.move_child(again, 1)
	after_change()

## Home Cinema (GP12): tonight's shadow-puppet film, from a bottle note already read.
func _watch_film() -> void:
	_close_popup()
	var film: Dictionary = engine.watch_film()
	if film.is_empty():
		_show_toast("🎬 " + tr("No films yet. Find some messages in bottles first."))
		return
	var body := _open_panel("🎬 " + tr("Home Cinema"))
	var screen = load("res://scripts/games/beached2/beached2_cinema.gd").new()
	screen.title = str(film.title)
	screen.note = str(film.note)
	screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(screen)
	after_change()

## Queues an action, or says why not.
func _try(kind: String, target: String, extra: Dictionary = {}) -> void:
	_close_popup()
	var why: String = engine.enqueue(kind, target, extra)
	if why != "":
		_show_toast(_why(why))
		_sfx("invalid")
	elif world and world.castaway:
		world.castaway.crouching = false
		_react_to_command()
	_handle_events(engine.pop_events())
	after_change()

# ================================================================ context menus

func _option_text(kind: String, target: String) -> String:
	var mins: float = engine.duration_of(kind, target) / 60.0
	var en: float = engine.energy_cost(kind, target)
	var icon: String = ICONS.get(kind, "•")
	if kind == "pastime":
		icon = str(Pastimes.get_pastime(target).get("icon", icon))
	var label := action_label(kind, target)
	if kind == "pastime":      # skill drills say which skill they raise (owner, 2026-11-20): "Study the plants (+Foraging)"
		for k in Pastimes.get_pastime(target).get("xp", {}):
			label += " (+%s)" % tr(D.SKILL_NAMES[k]).strip_edges()
	var s := "%s %s  ·  %s" % [icon, label, _mins_text(mins)]
	if en >= 0.95:
		s += "  ·  ⚡%d" % int(round(en))
	return s

## A running countdown: 1:34 for a minute or more, "45 s" under it.
func _countdown_text(secs: float) -> String:
	var n := int(ceil(maxf(0.0, secs)))
	if n >= 60:
		return "%d:%02d" % [n / 60, n % 60]
	return tr("%d s") % n

func _mins_text(m: float) -> String:
	if m < 0.99:
		return tr("%d s") % int(round(m * 60.0))
	if m >= 60.0:
		return tr("%d h %02d min") % [int(m / 60.0), int(m) % 60]
	return tr("%d min") % int(ceil(m))

func action_label(kind: String, target: String) -> String:
	match kind:
		"haul":
			return tr("Salvage the %s") % tr(D.DEBRIS_NAMES.get(target, target))
		"gather":
			return tr("Gather: %s") % D.item_name(str(D.SPOTS[target].item))
		"shake":
			return tr("Shake palm %s") % target
		"chop":
			return tr("Chop palm %s") % target
		"fish":
			return tr("Catch a fish")      # owner, 2026-11-20 (was "Fish")
		"seawater":
			return tr("Scoop seawater")
		"craft":
			var r := D.recipe(target)
			return (tr("Build: %s") if r.get("out_type", "") == "structure" else tr("Make: %s")) % _name(str(r.get("out", target)))
		"fuel":
			return tr("Feed the fire: %s") % D.item_name(target)
		"light":
			return tr("Relight the fire")
		"tally":
			return tr("Scratch a tally mark")
		"shore":
			return tr("Haul in the shore delivery")
		"inspect":
			return tr("Listen at the big rock")
		"enter":
			if target == "out":
				return tr("Back outside")
			return tr("Go into the rock") if engine.place == "" else tr("Go to: %s") % tr(str(Cave.ROOMS[target].en))
		"cave":
			if target in Cave.POOLS:
				return tr("Look into the tide pool")
			if target == "nest" and engine.nest_state() == "":
				return tr("Put a fence round the nest (4 sticks)")
			if target == "bath":
				return tr("Take a bath")
			return tr("Look at: %s") % tr(str(Cave.THINGS[target].en))
		"look":
			return tr("Look around")
		"dismantle":
			return tr("Take apart: %s") % _name(target)
		"spear":
			return tr("Spear fish")
		"plant":
			return tr("Plant seeds")
		"harvest":
			return tr("Harvest the garden")
		"empty_trap":
			return tr("Empty the fish trap")
		"sleep":
			return tr("Sleep: %s") % _name(target)
		"nap":
			return tr("Power nap")
		"pastime":
			return tr(str(Pastimes.get_pastime(target).get("en", target)))
	return kind

func _name(id: String) -> String:
	if id == "sand":
		return tr("bare sand")
	if id == "tent_mattress":
		return tr("Tent + frond mattress")
	if D.STRUCTURE_NAMES.has(id):
		return tr(D.STRUCTURE_NAMES[id])
	return D.item_name(id)

func _popup_at(screen: Vector2, title: String, options: Array) -> void:
	_close_popup()
	_popup = PanelContainer.new()
	_popup.add_theme_stylebox_override("panel", _card_style())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	if options.size() > 7:
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(minf(430.0, get_viewport_rect().size.x - 40.0), minf(float(options.size()) * 52.0, get_viewport_rect().size.y * 0.55))
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_popup.add_child(sc)
		sc.add_child(col)
	else:
		_popup.add_child(col)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", ACCENT)
	col.add_child(l)
	for o in options:
		var b := Button.new()
		b.text = o[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 46)
		if o.size() > 2 and o[2] != "":
			b.disabled = true
			b.tooltip_text = _why(o[2])
			b.text += "  —  " + _why(o[2])
		b.pressed.connect(o[1])
		col.add_child(b)
	_hud.add_child(_popup)
	_popup.reset_size()
	var vs := get_viewport_rect().size
	# 2026-12-22: a long line ("Make: Salt ... Missing materials.") pushed the menu off a phone's right edge
	if _popup.size.x > vs.x - 16.0:
		for cb in col.get_children():
			if cb is Button:
				cb.clip_text = true
				cb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_popup.custom_minimum_size.x = vs.x - 16.0
		_popup.size.x = vs.x - 16.0
		_popup.reset_size()
	_popup.position = Vector2(clampf(screen.x - _popup.size.x / 2.0, 8.0, vs.x - _popup.size.x - 8.0),
		clampf(screen.y - _popup.size.y - 20.0, 70.0, vs.y - _popup.size.y - 8.0))

## An engine reason in the player's language. Reasons with a name in them ("Needs a Fishing pole.")
## are put together by the engine: translate the frame, keep the name (item names are already
## in the player's language; project names are looked up).
func _why(why: String) -> String:
	for frame in ["Needs a %s.", "Needs the %s first."]:
		var parts: PackedStringArray = frame.split("%s")
		if why.begins_with(parts[0]) and why.ends_with(parts[1]) and why.length() > parts[0].length() + parts[1].length():
			var inner := why.substr(parts[0].length(), why.length() - parts[0].length() - parts[1].length())
			for pr in Projects.LIST:
				if str(pr.en) == inner:
					inner = Projects.project_name(pr)
			return tr(frame) % inner
	return tr(why)

func _opt(kind: String, target: String, extra: Dictionary = {}) -> Array:
	return [_option_text(kind, target), _try.bind(kind, target, extra), engine.action_block(kind, target, extra)]

func _close_popup() -> void:
	if _popup and is_instance_valid(_popup):
		_popup.queue_free()
	_popup = null

func _johnny_menu(screen: Vector2) -> void:
	if not engine.sleep.is_empty():
		engine.wake()
		after_change()
		_show_toast(tr("Woke up. Grumpily."))
		return
	var bed: String = engine.best_bed()
	var opts := [
		_opt("sleep", bed, {"hours": engine.sleep_hours_for(bed)}),
		_opt("nap", ""),
		[tr("🎒 Bag"), _open_bag, ""],
		[tr("🔨 Craft"), _open_craft, ""],
	]
	if engine.structures.has("campfire"):     # odd jobs and pastimes only once there is a camp to loaf around (owner, 2026-11-09)
		opts.insert(2, [tr("⚡ Odd jobs"), _pastimes_menu.bind("quick"), ""])
		opts.append([tr("🧘 Pastimes"), _pastimes_menu.bind("long"), ""])
	opts[0][0] = "💤 %s  ·  %s" % [action_label("sleep", bed), _mins_text(engine.sleep_hours_for(bed) * 60.0)]
	if engine.tut >= 0:       # the opening: no odd jobs yet, just the bag / craft once they have appeared
		var sleep_opt: Array = opts[0]
		opts = []
		if str(engine.tut_step().get("id", "")).begins_with("sleep_"):
			opts.append(sleep_opt)
		if engine.tut_reached("bag"):
			opts.append([tr("🎒 Bag"), _open_bag, ""])
		if engine.tut_reached("craft"):
			opts.append([tr("🔨 Craft"), _open_craft, ""])
	_popup_at(screen, "%s  ·  %s" % [castaway_name(), _mood_text()], opts)

## 🧘 Pastimes: small things for the mood (beached2_pastimes.gd). Greyed out ones say why.
func _pastimes_menu(group: String = "long") -> void:
	var opts := []
	if group == "quick":
		for sid in ["stones", "shells", "sticks", "fronds", "dry_fronds", "seaweed", "bamboo"]:
			if int(engine.stats.get("got:" + str(D.SPOTS[sid].item), 0)) <= 0:
				continue      # only things he has already picked up: the list grows as he finds more
			var o: Array = _opt("gather", sid)
			o[0] = o[0].replace(ICONS["gather"] + " " + action_label("gather", sid), "✋ " + tr("Collect: %s") % D.item_name(str(D.SPOTS[sid].item)) + " (%d)" % int(engine.spots[sid]))
			opts.append(o)
	if group == "quick":      # owner, 2026-11-20: "Catch a fish" in the odd jobs too, not only at the water
		if engine.count("fishing_pole") > 0:
			opts.append(_opt("fish", ""))
		if engine.count("spear") > 0:
			opts.append(_opt("spear", ""))
	for p in Pastimes.group_list(group):
		var why: String = engine.action_block("pastime", str(p.id))
		if why.begins_with("Needs") or why in ["Not for you.", "Nothing to tidy yet.", "The fire is not lit.", "You have no coconut friend yet.", "Coco is already your friend."]:
			continue   # not even possible yet: it is not listed (the menu stays short)
		opts.append(_opt("pastime", str(p.id)))
	var c = world.castaway
	_popup_at(world.to_screen(c.position, 1.4), tr("Odd jobs") if group == "quick" else tr("Pastimes"), opts)

func _spot_menu(id: String, screen: Vector2) -> void:
	var s: Dictionary = D.SPOTS[id]
	_popup_at(screen, "%s (%d)" % [D.item_name(str(s.item)), int(engine.spots[id])], [_opt("gather", id)])

func _palm_menu(id: String, screen: Vector2) -> void:
	var opts := [_opt("shake", id)]
	if D.PALMS[id].choppable:
		opts.append(_opt("chop", id))
	if id in ["A", "B"]:
		opts.append(_opt("nap", ""))
		if not engine.structures.has("hammock") and not engine.craft_list().filter(func(r): return r.id == "hammock").is_empty():
			opts.append(_opt("craft", "hammock"))
	var p: Dictionary = engine.palms[id]
	var title := tr("Palm %s") % id
	if float(p.felled) > 0.0:
		title += "  ·  " + tr("stump (back by tomorrow)")
	else:
		title += "  ·  🥥 %d" % int(floor(float(p.coco)))
	_popup_at(screen, title, opts)

func _shallows_menu(screen: Vector2) -> void:
	var opts := [_opt("fish", ""), _opt("seawater", "")]
	if engine.count("spear") > 0:
		opts.insert(1, _opt("spear", ""))
	if not engine.structures.has("fish_trap"):
		var r := D.recipe("fish_trap")
		if engine.recipe_unlocked(r):
			opts.append(_opt("craft", "fish_trap"))
	_popup_at(screen, tr("The shallows"), opts)

func _structure_menu(id: String, screen: Vector2) -> void:
	var opts := []
	match id:
		"campfire":
			for f in ["stick", "driftwood", "dry_frond", "trunk", "plank"]:
				if engine.count(f) > 0:
					opts.append(_opt("fuel", f))
			if engine.fire_state() == "dead":
				opts.append(_opt("light", ""))
			for r in engine.craft_list():
				if str(r.get("station", "")) != "campfire":
					continue
				# the basics are always listed; the rest once he holds their main ingredient
				if str(r.id) in ["cook_fish", "cook_big_fish", "charcoal", "salt"] or engine.count(str(r["in"][0][0])) > 0:
					opts.append(_opt("craft", str(r.id)))
		"crafting_stump":
			opts.append(_opt("tally", ""))
			for r in engine.craft_list():
				if r.get("station", "") == "stump":
					opts.append(_opt("craft", str(r.id)))
		"rain_catcher", "water_still":
			var w := int(floor(float(engine.structures[id].get("water", 0.0))))
			opts.append(["💧 %s  (%d/%d)" % [tr("Drink fresh water"), w, D.WATER_MAX], _drink_from.bind(id), engine.drink_from_block(id)])
		"fish_trap":
			opts.append(_opt("empty_trap", ""))
		"kiln":
			for r in engine.craft_list():
				if r.get("station", "") == "kiln":
					opts.append(_opt("craft", str(r.id)))
		"garden_plot":
			match engine.garden_state():
				"growing":
					var left_s: float = float(engine.structures.garden_plot.ready) - engine.t
					_show_toast("🌱 " + tr("Growing. Ready in %s.") % _mins_text(left_s / 60.0))
					return
				"ready":
					opts.append(_opt("harvest", ""))
				_:
					opts.append(_opt("plant", ""))
		"canopy":
			opts.append(_opt("nap", ""))
		"hammock", "frond_bed", "frond_shelter", "tent", "treehouse", "moss_bed":
			var bed := id
			if id in ["tent", "frond_bed"] and engine.bed_available("tent_mattress"):
				bed = "tent_mattress"
			opts.append([("💤 %s  ·  %s" % [action_label("sleep", bed), _mins_text(engine.sleep_hours_for(bed) * 60.0)]),
				_try.bind("sleep", bed, {"hours": engine.sleep_hours_for(bed)}), engine.action_block("sleep", bed)])
			if id in ["hammock", "frond_shelter", "tent"]:
				opts.append(_opt("nap", ""))
			if id in D.DISMANTLE and engine.structures.has("hammock"):      # its fronds go into the shelter roof
				opts.append(_opt("dismantle", id))
		"drying_rack":
			for r in engine.craft_list():
				if str(r.get("station", "")) == "rack":
					opts.append(_opt("craft", str(r.id)))
		"wood_chest":      # the chest holds the camp stash: tap it to open the bag (2026-12-16)
			_open_bag()
			return
		"birdcage":
			opts.append(["🦜 " + tr("Talk to the parrot"), _talk_parrot, ""])
		"arcade":          # GP11 (2026-12-16)
			opts.append(["🕹 " + tr("Play Crab Whack"), _play_arcade, ""])
		"cinema":          # GP12 (2026-12-16)
			opts.append(["🎬 " + tr("Watch a film"), _watch_film, ""])
	if opts.is_empty():
		if id == "sundial" and not engine.is_day():
			_odd("sundial")
			return
		if id == "sos_flag" and engine.is_day() and engine.tut < 0:
			_odd("flag")
			return
		for pr in Projects.LIST:
			if pr.key == id:
				_show_toast("%s: %s" % [Projects.project_name(pr), tr(str(pr.effect))])
				return
		_show_toast(_name(id))
		return
	var pj := ""
	for pr in Projects.LIST:
		if pr.key == id:
			pj = Projects.project_name(pr)
	var title := pj if pj != "" else _name(id)
	if id == "campfire":
		title += "  ·  " + tr({"lit": "burning nicely", "embers": "embers (rain)", "dead": "out cold"}.get(engine.fire_state(), ""))
	_popup_at(screen, title, opts)

# ================================================================ HUD

func _card_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	# sb.bg_color = Color(0.09, 0.07, 0.05, 0.96)
	sb.bg_color = Color(0.09, 0.07, 0.05, 1.0)     # fully opaque: the beach showed through the bag (owner, 2026-11-21 "hard to read")
	sb.border_color = Color(1.0, 0.7, 0.35, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	return sb

## STANDARDS §19f (max 3 boxes a screen; Dec-2026 audit, 2026-12-22): every button under the HUD is bare by
## default - text or a picture, an underline when the pointer is on it, grey when it cannot be used. A menu, the
## bag, the craft list and the journal keep ONE box: their card. `_boxed` gives a button its box back (the
## tutorial card's "Got it").
func _bare_theme() -> Theme:
	var t := Theme.new()
	var flat := StyleBoxEmpty.new()
	flat.content_margin_left = 8
	flat.content_margin_right = 8
	flat.content_margin_top = 5
	flat.content_margin_bottom = 5
	var line := StyleBoxFlat.new()      # the pointer is on it: an underline, no frame
	line.draw_center = false
	line.border_color = ACCENT
	line.border_width_bottom = 2
	line.content_margin_left = 8
	line.content_margin_right = 8
	line.content_margin_top = 5
	line.content_margin_bottom = 5
	for st in ["normal", "disabled", "focus"]:
		t.set_stylebox(st, "Button", flat)
	t.set_stylebox("hover", "Button", line)
	t.set_stylebox("pressed", "Button", line)
	t.set_color("font_color", "Button", Color(1.0, 0.97, 0.9))
	t.set_color("font_hover_color", "Button", ACCENT.lightened(0.25))
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_focus_color", "Button", Color(1.0, 0.97, 0.9))
	t.set_color("font_disabled_color", "Button", Color(1.0, 0.97, 0.9, 0.42))
	t.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.42))
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.75))
	t.set_constant("outline_size", "Button", 4)
	return t

## A button that keeps its box: the one main action of a card.
func _boxed(b: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.52, 0.30)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var hot: StyleBoxFlat = sb.duplicate()
	hot.bg_color = Color(0.26, 0.62, 0.36)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", hot)

## A hammer drawn in code for the bare 🔨 button (STANDARDS §20.14: a bare HUD icon is never an emoji glyph).
func _hammer_icon() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var wood := Color("b9834a")
	var dark := Color("5a3a1c")
	var steel := Color("c9d2da")
	var shade := Color("7d8892")
	for k in 40:      # the handle, bottom-left to top-right
		var cx := 12 + k
		var cy := 54 - k
		img.fill_rect(Rect2i(cx - 4, cy - 4, 9, 9), dark)
	for k in 40:
		var cx := 12 + k
		var cy := 54 - k
		img.fill_rect(Rect2i(cx - 2, cy - 2, 5, 5), wood)
	for k in 26:      # the head, across the top of the handle
		var cx := 30 + k
		var cy := 4 + k
		img.fill_rect(Rect2i(cx - 8, cy - 2, 16, 16), shade)
	for k in 26:
		var cx := 30 + k
		var cy := 4 + k
		img.fill_rect(Rect2i(cx - 6, cy, 12, 12), steel)
	return ImageTexture.create_from_image(img)

func _build_hud() -> void:
	_hud = Control.new()
	_hud.theme = _bare_theme()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_hud.add_child(margin)
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	# bars
	var bars_panel := PanelContainer.new()
	# bars_panel.add_theme_stylebox_override("panel", _card_style())
	var bare_bars := StyleBoxEmpty.new()      # §19f: the bars stand on their own, no card behind them
	bare_bars.set_content_margin_all(4)
	bars_panel.add_theme_stylebox_override("panel", bare_bars)
	top.add_child(bars_panel)
	_bars_panel = bars_panel
	var bars_row := HBoxContainer.new()
	bars_panel.add_child(bars_row)
	var bars_col := VBoxContainer.new()
	bars_col.add_theme_constant_override("separation", 3)
	bars_row.add_child(bars_col)
	for k in ["hp", "food", "energy", "water"]:
		var r := HBoxContainer.new()
		bars_col.add_child(r)
		_bar_rows[k] = r
		var hud_icon: String = HUD_ART + {"hp": "heart", "food": "food", "energy": "energy", "water": "water"}[k] + ".webp"
		if ResourceLoader.exists(hud_icon):
			var ti := TextureRect.new()
			ti.texture = load(hud_icon)
			ti.custom_minimum_size = Vector2(28, 22 if k == "water" else 26)
			ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			r.add_child(ti)
		else:
			var ic := Label.new()
			ic.text = BAR_ICONS[k]
			ic.add_theme_font_size_override("font_size", 16 if k == "water" else 20)
			ic.custom_minimum_size = Vector2(28, 0)
			r.add_child(ic)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.max_value = 100
		pb.custom_minimum_size = Vector2(150, 8 if k == "water" else 16)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fg := StyleBoxFlat.new()
		fg.bg_color = BAR_COLORS[k]
		fg.set_corner_radius_all(4)
		var bg := StyleBoxFlat.new()
		# bg.bg_color = Color(0, 0, 0, 0.45)
		bg.bg_color = Color(0, 0, 0, 0.62)      # darker, with a thin rim: the bars have no card behind them now
		bg.border_color = Color(0, 0, 0, 0.8)
		bg.set_border_width_all(1)
		bg.set_expand_margin_all(1)
		bg.set_corner_radius_all(4)
		pb.add_theme_stylebox_override("fill", fg)
		pb.add_theme_stylebox_override("background", bg)
		r.add_child(pb)
		_bars[k] = pb
	_mood = Label.new()
	_mood.add_theme_font_size_override("font_size", 40)
	_mood.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bars_row.add_child(_mood)
	# clock + quest
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(mid)
	_clock = Label.new()
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.add_theme_font_size_override("font_size", 26)
	_clock.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_clock.add_theme_constant_override("outline_size", 6)
	_clock.mouse_filter = Control.MOUSE_FILTER_STOP
	_clock.gui_input.connect(_on_clock_input)
	mid.add_child(_clock)
	_quest = Label.new()
	_quest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest.add_theme_font_size_override("font_size", 19)
	_quest.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_quest.add_theme_constant_override("outline_size", 6)
	_quest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(_quest)
	# buttons
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	btns.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(btns)
	for b in [["📓", _open_journal, "scroll"], ["🎒", _open_bag, "backpack"], ["🔨", _open_craft, ""], ["⏸", _pause, ""]]:
		var btn := Button.new()
		btn.text = b[0]
		var ip: String = HUD_ART + str(b[2]) + ".webp"
		if b[2] != "" and ResourceLoader.exists(ip):
			btn.text = ""
			btn.icon = load(ip)
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if b[0] == "🔨":
			btn.text = ""
			btn.icon = _hammer_icon()
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.custom_minimum_size = Vector2(60, 56)
		btn.add_theme_font_size_override("font_size", 26)
		btn.pressed.connect(b[1])
		_press_fx(btn)
		btns.add_child(btn)
		_hud_btns[{"📓": "journal", "🎒": "bag", "🔨": "craft", "⏸": "pause"}[b[0]]] = btn
		if b[0] == "🔨":
			_craft_btn = btn
	# queue (left, under the bars)
	_queue_box = VBoxContainer.new()
	_queue_box.add_theme_constant_override("separation", 4)
	_queue_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	root.add_child(_queue_box)
	# 2026-12-22: on a phone held upright the column between the bars and the buttons is ~120 px wide and the
	# quest's hint wrapped to one word a line: there the quest text gets its own full-width row under the top
	if get_viewport_rect().size.x < 700.0 and _quest.get_parent() != root:
		_quest.get_parent().remove_child(_quest)
		root.add_child(_quest)
		root.move_child(_quest, _queue_box.get_index())
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spacer)
	var bottom := HBoxContainer.new()
	_sleep_row = bottom
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 10)
	root.add_child(bottom)
	for b in [["💤", _sleep_now], ["😴", _nap_now]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(64, 60)
		btn.add_theme_font_size_override("font_size", 28)
		btn.pressed.connect(b[1])
		bottom.add_child(btn)
	_bubble = PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(1.0, 0.985, 0.93, 0.96)
	bsb.border_color = Color(0.32, 0.22, 0.12)
	bsb.set_border_width_all(2)
	bsb.shadow_color = Color(0, 0, 0, 0.28)
	bsb.shadow_size = 8
	bsb.shadow_offset = Vector2(0, 3)
	bsb.set_corner_radius_all(16)
	bsb.set_content_margin_all(10)
	_bubble.add_theme_stylebox_override("panel", bsb)
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble_label = Label.new()
	_bubble_label.add_theme_color_override("font_color", Color(0.12, 0.1, 0.08))
	_bubble_label.add_theme_font_size_override("font_size", 20)
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.custom_minimum_size = Vector2(240, 0)
	_bubble.add_child(_bubble_label)
	_bubble.visible = false
	_hud.add_child(_bubble)
	_tut_card = PanelContainer.new()
	_tut_card.add_theme_stylebox_override("panel", _card_style())
	_tut_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_tut_card.offset_left = -270
	_tut_card.offset_right = 270
	# above the Pad's pause / menu pills at the bottom centre (owner 2026-12-15: "the messages come up right at
	# the bottom, covering the pause button"); was -150 / -20
	_tut_card.offset_top = -MSG_BOTTOM - 130
	_tut_card.offset_bottom = -MSG_BOTTOM
	_tut_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", 8)
	_tut_card.add_child(tcol)
	_tut_card_label = Label.new()
	_tut_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tut_card_label.add_theme_font_size_override("font_size", 20)
	tcol.add_child(_tut_card_label)
	var tok := Button.new()
	tok.text = tr("Got it")
	tok.custom_minimum_size = Vector2(140, 48)
	tok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boxed(tok)
	tok.pressed.connect(_on_tut_ack)
	tcol.add_child(tok)
	_tut_card.visible = false
	_hud.add_child(_tut_card)
	# the way to a goal that is off the screen (2026-12-22): a gold arrow at the screen's edge with the distance
	_goal_ptr = Control.new()
	_goal_ptr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_goal_ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_ptr.draw.connect(_draw_goal_ptr)
	_hud.add_child(_goal_ptr)
	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.05, 0.12, 0.16, 0.78)
	pill.border_color = Color(1, 1, 1, 0.18)
	pill.set_border_width_all(1)
	pill.set_corner_radius_all(22)
	pill.content_margin_left = 18
	pill.content_margin_right = 18
	pill.content_margin_top = 6
	pill.content_margin_bottom = 6
	pill.shadow_color = Color(0, 0, 0, 0.3)
	pill.shadow_size = 6
	_toast.add_theme_stylebox_override("normal", pill)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_toast.add_theme_constant_override("outline_size", 3)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_top = -MSG_BOTTOM - 40      # was -120 / -80: on top of the pause pill
	_toast.offset_bottom = -MSG_BOTTOM
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_hud.add_child(_toast)

## "🌊 low" / "🌊 high" / rising or falling, from the tide cycle (GDD section 4).
func _tide_text() -> String:
	var lv: float = engine.tide_level()
	var rising: bool = engine.tide_level(engine.t + 300.0) > lv
	if engine.is_low_tide():
		return "🌊 " + tr("Low tide")
	if lv > 0.8:
		return "🌊 " + tr("High tide")
	return "🌊 " + tr("Tide rising") if rising else "🌊 " + tr("Tide falling")

func _refresh_hud() -> void:
	if _hud == null or engine == null:
		return
	for k in _bars:
		_bars[k].value = engine.bars[k]
	_mood.text = _mood_face()
	var h: float = engine.hour()
	var icon := "☀" if engine.is_day() else "🌙"
	_clock.text = "%s %s %d" % [icon, tr("Day"), engine.day_number()]
	if engine.knows_time():
		_clock.text += "  ·  %02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)]
	if engine.knows_tide():
		_clock.text += "  ·  " + _tide_text()
	if time_scale != 1.0:
		_clock.text += "  (x%d)" % int(time_scale)
	var intro: Dictionary = engine.intro_step()
	var ms: Dictionary = engine.mission()
	# the mission list: left-aligned lines, the block centred (no wrapping: a wrapping label would shrink to nothing)
	_quest.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if not ms.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
	_quest.autowrap_mode = TextServer.AUTOWRAP_OFF if not ms.is_empty() else TextServer.AUTOWRAP_WORD_SMART
	_quest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if not ms.is_empty() else Control.SIZE_FILL
	if not ms.is_empty():
		# the main mission with its steps underneath (owner 2026-12-16): ✔ done, • now, ○ still to come
		# _quest.text = mission_text(ms)
		# 2026-12-22: with eight or nine steps the whole list sat over the middle of the view and under her
		# speech bubble: the HUD shows the step before, the step now and the next one; the journal has them all
		_quest.text = mission_text(ms, false, 1)
	elif not intro.is_empty():
		_quest.text = "🎒 %s  %d/%d" % [tr(str(intro.hint)), mini(int(intro.have), int(intro.need)), int(intro.need)]
	elif engine.quest != "":
		_quest.text = "📜 " + tr(str(D.QUEST_SHORT.get(engine.quest, D.quest_name(D.quest(engine.quest)))))
		if D.QUEST_HINTS.has(engine.quest):      # how to do it, under the goal (owner, 2026-11-20: "catch a fish... but what do I do?")
			_quest.text += "\n" + _keys_text(tr(str(D.QUEST_HINTS[engine.quest])))
	else:
		_quest.text = "📜 " + tr("Tutorial done. The island is yours. Sadly.")
	_refresh_queue()
	_apply_tut()

## A PC played with mouse and keyboard: no touch screen used, no controller plugged in.
func _mouse_mode() -> bool:
	return not _touch_seen and Input.get_connected_joypads().is_empty() \
		and (OS.has_feature("pc") or not DisplayServer.is_touchscreen_available())

## A step's words: with mouse and keyboard its own "_pc" line, or the same line with the keyboard's keys.
func _step_text(st: Dictionary, key: String) -> String:
	if _mouse_mode() and st.has(key + "_pc"):
		return tr(str(st[key + "_pc"]))
	return _keys_text(tr(str(st[key])))

## "press X" -> "press E", "press Y" -> "press Q" (A / B / X / Y are the pad's names; English and Spanish).
func _keys_text(s: String) -> String:
	if not _mouse_mode():
		return s
	for pair in [["X", "E"], ["Y", "Q"]]:
		for verb in ["ress ", "ulsa "]:
			s = s.replace(verb + pair[0], verb + pair[1])
	return s

## The opening's mission block: the title, then one line per step (counts where a step needs several).
func mission_text(ms: Dictionary, with_hint := false, around := -1) -> String:
	var lines: Array = ["📜 " + tr(str(ms.title))]
	var now_i := -1
	var done_n := 0
	for i in ms.steps.size():
		if str(ms.steps[i].state) == "now" and now_i < 0:
			now_i = i
		if str(ms.steps[i].state) == "done":
			done_n += 1
	if around >= 0 and ms.steps.size() > 2 * around + 1:
		lines[0] += "  %d/%d" % [done_n, ms.steps.size()]
		if now_i < 0:
			now_i = mini(done_n, ms.steps.size() - 1)
	for i in ms.steps.size():
		var st: Dictionary = ms.steps[i]
		if around >= 0 and ms.steps.size() > 2 * around + 1:
			var lo := clampi(now_i - around, 0, ms.steps.size() - 2 * around - 1)
			if i < lo or i > lo + 2 * around:
				continue
		var mark: String = {"done": "✔", "now": "•", "todo": "○"}.get(str(st.state), "○")
		var line := "   %s %s" % [mark, _step_text(st, "short")]
		if int(st.need) > 1 and str(st.state) != "todo":
			line += "  %d/%d" % [mini(int(st.have), int(st.need)), int(st.need)]
		lines.append(line)
		if with_hint and str(st.state) == "now":
			lines.append("      " + _step_text(st, "long"))
	return "\n".join(lines)

## The opening shows the HUD one part at a time: stick, then A + B, the bag, the craft button, each bar,
## the clock, the journal. Everything is shown once the opening is over (and for old saves).
func _apply_tut() -> void:
	if _hud == null or engine == null:
		return
	var rows := {"hp": "hp", "food": "food", "energy": "energy", "water": "water"}
	var vis := {}
	for k in rows:
		vis[k] = engine.tut_reached(k)
	for k in ["a", "b", "bag", "craft", "mood", "clock", "journal", "pause"]:
		vis[k] = engine.tut_reached(k)
	vis["jobs"] = engine.tut < 0
	vis["pause"] = true   # owner 2026-11-30: the pause/menu button is there from the very start (N4, STANDARDS pause)
	for k in rows:
		_bar_rows[k].visible = vis[k]
	_bars_panel.visible = vis.hp or vis.food or vis.energy or vis.water or vis.mood
	_mood.visible = vis.mood
	_clock.visible = vis.clock
	for k in _hud_btns:
		_hud_btns[k].visible = vis[k] and not (k == "pause" and pad != null)      # the Pad has its own pause pill
	if _sleep_row and pad == null:
		_sleep_row.visible = engine.tut < 0
	if pad != null and is_instance_valid(pad):
		# var pad_ids := {"a": "a", "b": "b", "x": "bag", "y": "jobs", "info": "journal", "pause": "pause"}
		var pad_ids := {"a": "a", "b": "b", "x": "a", "y": "craft", "info": "journal", "pause": "pause"}
		for pid in pad_ids:
			var show: bool = vis[pad_ids[pid]]
			if _tut_vis.get(pid, null) == show:
				continue
			_tut_vis[pid] = show
			if show:
				pad.reveal(pid, engine.tut >= 0)
			else:
				pad.set_hidden(pid, true)
	var ts: Dictionary = engine.tut_step()
	var card: bool = not ts.is_empty() and ts.get("card", false)
	_tut_card.visible = card and not _panel
	if card:
		_tut_card_label.text = _step_text(ts, "long")

## A bar under 25 pulses, smoothly.
func _pulse_bars() -> void:
	if engine == null:
		return
	var a := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 250.0))
	for k in _bars:
		_bars[k].modulate = Color(1, 1, 1, a) if engine.bars[k] < D.LOW_BAR else Color.WHITE

func _on_tut_ack() -> void:
	engine.tut_ack()
	after_change()

## The item the current step wants used from the bag ("" = none): its step has an objective "bag:<item>".
func _bag_goal() -> String:
	var all := _bag_goals()
	return all[0] if not all.is_empty() else ""

## All of them: the sundial is worked out by putting two things together, so both glow.
func _bag_goals() -> Array:
	var out: Array = []
	if engine == null:
		return out
	# for o in engine.tut_step().get("objective", []):
	for o in _objective_ids():
		if str(o).begins_with("bag:"):
			out.append(str(o).substr(4))
	return out

## The HUD part the current step is about pulses (a soft glow, not a box).
func _tut_pulse() -> void:
	if engine == null:
		return
	if engine.tut < 0:
		if not _tut_vis.get("reset", false):
			_tut_vis["reset"] = true
			for key in _bar_rows:
				_bar_rows[key].modulate = Color.WHITE
			for key in _hud_btns:
				_hud_btns[key].modulate = Color.WHITE
			_clock.modulate = Color.WHITE
			_mood.modulate = Color.WHITE
		# after the opening the bag still glows when the quest's next move is in it (a coconut to drink)
		if _hud_btns.has("bag"):
			var bk := 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.008)
			_hud_btns["bag"].modulate = Color(1.25, 1.1, 0.7).lerp(Color.WHITE, bk) if _bag_goal() != "" else Color.WHITE
		return
	_tut_vis["reset"] = false
	var k := 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.008)
	var id := str(engine.tut_step().get("id", ""))
	var glow := Color(1.25, 1.1, 0.7)
	for key in _bar_rows:
		_bar_rows[key].modulate = glow.lerp(Color.WHITE, k) if key == id else Color.WHITE
	_clock.modulate = glow.lerp(Color.WHITE, k) if id == "clock" else Color.WHITE
	_mood.modulate = glow.lerp(Color.WHITE, k) if id == "mood" else Color.WHITE
	for key in _hud_btns:
		# var on: bool = key == id or (key == "craft" and id in ["spark", "fire"])
		# 2026-12-22: "drink" and "eat" happen in the bag, so the bag button glows for them too
		var on: bool = key == id or (key == "craft" and id in ["spark", "fire"]) or (key == "bag" and _bag_goal() != "")
		if key != "craft" or not on:
			_hud_btns[key].modulate = glow.lerp(Color.WHITE, k) if on else Color.WHITE

func _mood_face() -> String:
	var m: float = engine.mood
	if m > 75.0:
		return "😄"
	if m > 55.0:
		return "🙂"
	if m > 35.0:
		return "😐"
	if m > 15.0:
		return "😟"
	return "😫"

func _mood_text() -> String:
	var parts := [_mood_face()]
	if engine.has_buff("rested"):
		parts.append(tr("Rested"))
	if engine.has_buff("sandy"):
		parts.append(tr("Sandy"))
	if engine.has_buff("nausea"):
		parts.append(tr("Queasy"))
	return "  ".join(parts)

## The list of running / waiting actions. The buttons are rebuilt only when the list itself changes;
## otherwise just the countdowns are rewritten (rebuilding twice a second swallowed taps on ✕
## whenever a rebuild fell between finger down and finger up).
func _refresh_queue() -> void:
	var texts: Array = []
	var sig := ""
	if not engine.sleep.is_empty():
		var s: Dictionary = engine.sleep
		var left_s := maxf(0.0, float(s.until) - engine.t)
		var kind: String = {"nap": "😴 " + tr("Power nap"), "collapse": "😵 " + tr("Collapsed"), "faint": "😵 " + tr("Fainted"), "tide": "💤 " + tr("Waiting for the tide")}.get(str(s.kind), "💤 " + action_label("sleep", str(s.bed)))
		texts.append("%s  ·  %s  ✕" % [kind, _countdown_text(left_s)])
		sig += "sleep:%s:%s|" % [s.kind, s.bed]
	var at: float = engine.t
	for q in engine.queue:
		var icon: String = ICONS.get(q.kind, "•")
		if q.kind == "pastime":
			icon = str(Pastimes.get_pastime(str(q.target)).get("icon", icon))
		var label := "%s %s" % [icon, action_label(q.kind, q.target)]
		if float(q.start) > 0.0:
			label += "  ·  %s" % _countdown_text(float(q.end) - at)
		else:
			label += "  ·  " + tr("waiting its turn")
		texts.append(label + "  ✕")
		sig += "%s:%s:%d|" % [q.kind, q.target, 1 if float(q.start) > 0.0 else 0]
	var live: Array = []
	for c in _queue_box.get_children():
		if not c.is_queued_for_deletion():
			live.append(c)
	if sig == _queue_sig and live.size() == texts.size():
		for k in texts.size():
			live[k].text = texts[k]
		return
	_queue_sig = sig
	for c in live:
		c.queue_free()
	var asleep := 1 if not engine.sleep.is_empty() else 0
	for k in texts.size():
		var b := Button.new()
		b.text = texts[k]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if k < asleep:
			b.pressed.connect(_wake_now)
		else:
			b.add_theme_font_size_override("font_size", 18)
			b.custom_minimum_size = Vector2(0, 40)
			b.pressed.connect(_cancel.bind(k - asleep))
		_queue_box.add_child(b)

func _cancel(i: int) -> void:
	engine.cancel(i)
	after_change()

func _wake_now() -> void:
	engine.wake()
	after_change()

func _sleep_now() -> void:
	var bed: String = engine.best_bed()
	_try("sleep", bed, {"hours": engine.sleep_hours_for(bed)})

func _nap_now() -> void:
	_try("nap", "")

func _pause() -> void:
	if home:
		home.pause()

## A short pop-in: fades up and settles from 85 % (bubbles, toasts).
func _pop_in(c: Control) -> void:
	c.modulate.a = 0.0
	c.scale = Vector2(0.85, 0.85)
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.16)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A HUD button squashes a little while held and springs back.
func _press_fx(btn: Button) -> void:
	btn.button_down.connect(func():
		btn.pivot_offset = btn.size / 2.0
		btn.create_tween().tween_property(btn, "scale", Vector2(0.9, 0.9), 0.07))
	btn.button_up.connect(func():
		btn.create_tween().tween_property(btn, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

func _show_toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.visible = true
	var tw_px: float = _toast.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 44.0
	tw_px = minf(tw_px, 800.0)
	_toast.offset_left = -tw_px / 2.0      # the pill hugs its text
	_toast.offset_right = tw_px / 2.0
	_toast.pivot_offset = Vector2(tw_px / 2.0, 20.0)
	var lift := float(MSG_BOTTOM)      # over the tutorial card when it is up, never on it
	if _tut_card and _tut_card.visible:
		lift += _tut_card.size.y + 10.0
	_toast.offset_bottom = -lift
	_toast.offset_top = -lift - 40.0
	_pop_in(_toast)
	_toast_until = Time.get_ticks_msec() / 1000.0 + 3.0

func _on_clock_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		var t := Time.get_ticks_msec()
		_clock_taps.append(t)
		_clock_taps = _clock_taps.filter(func(x): return t - x < 2500)
		if _clock_taps.size() >= 5:
			_clock_taps.clear()
			_toggle_debug()

# ================================================================ panels (bag, craft, journal)

func _open_panel(title: String) -> VBoxContainer:
	_close_popup()
	_close_panel()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _card_style())
	var vs := get_viewport_rect().size
	var col := VBoxContainer.new()
	_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", ACCENT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var x := Button.new()
	x.text = "✕"
	x.custom_minimum_size = Vector2(56, 50)
	x.pressed.connect(_close_panel_x)
	head.add_child(x)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	scroll.add_child(body)
	_hud.add_child(_panel)
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# _panel.position = Vector2(vs.x * 0.12, 70)
	# _panel.size = Vector2(vs.x * 0.76, vs.y - 90)
	# 2026-12-22: on a phone held upright 76 % of the width is under 310 px: the bag and the journal ran off the
	# right edge. Narrow screens use nearly all of it (`_panel_w`), and the rows inside fit that width.
	_panel.position = Vector2((vs.x - _panel_w()) / 2.0, 70)
	_panel.size = Vector2(_panel_w(), vs.y - 90)
	_fit_panel.call_deferred(body)
	return body

func _panel_w() -> float:
	var vs := get_viewport_rect().size
	return vs.x * 0.76 if vs.x >= 700.0 else vs.x - 16.0

## How many 250-wide slots fit side by side in a panel (3 on a wide screen, 1 or 2 on a phone).
func _slot_cols() -> int:
	return clampi(int((_panel_w() - 36.0) / 254.0), 1, 3)

## A panel with little in it is only as big as its content (not the whole screen).
func _fit_panel(body: Control) -> void:
	if _panel == null or not is_instance_valid(_panel) or not is_instance_valid(body):
		return
	var vs := get_viewport_rect().size
	var need: float = body.get_combined_minimum_size().y + 120.0
	if need >= vs.y - 90.0:
		return
	# var w := minf(vs.x * 0.76, 680.0) if need < (vs.y - 90.0) * 0.5 else vs.x * 0.76
	var w := minf(_panel_w(), 680.0) if need < (vs.y - 90.0) * 0.5 else _panel_w()
	_panel.size = Vector2(w, need)
	_panel.position.x = (vs.x - w) / 2.0

func _close_panel_x() -> void:
	_combine_from = ""
	_close_panel()

func _close_panel() -> void:
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null

func _open_bag() -> void:
	engine.tut_event("bag")
	var body := _open_panel("🎒 " + tr("Bag"))      # no "12/16" any more: the bag holds everything (owner 2027-01-01)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	if _combine_from != "":
		hint.text = "🔗 " + tr("Combine %s with... tap a second item.") % D.item_name(_combine_from)
		hint.add_theme_color_override("font_color", ACCENT)
	else:
		hint.text = tr("Tap an item to use it. Drag one onto another to combine them and find new recipes.")
	body.add_child(hint)
	if engine.slots.is_empty():
		var l := Label.new()
		l.text = tr("Empty. Like my prospects.")
		body.add_child(l)
	var grid := GridContainer.new()
	grid.columns = _slot_cols()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for s in engine.slots:
		var b := Slot.new()
		var id: String = s.id
		b.setup(id, "%s  ×%d%s" % [D.item_name(id), int(s.n), _slot_note(s)])
		b.custom_minimum_size = Vector2(250, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if id == _combine_from:
			b.modulate = Color(1.0, 0.85, 0.5)
		elif id in _bag_goals():      # the step's item: gold, so it is found at a glance
			b.modulate = Color(1.3, 1.12, 0.6)
		b.pressed.connect(_item_menu.bind(id))
		b.combined.connect(_combine)
		grid.add_child(b)
	if not engine.stash.is_empty():
		var sl := Label.new()
		sl.text = "📦 " + tr("Camp stash (tap to take back):")
		sl.add_theme_font_size_override("font_size", 22)
		sl.add_theme_color_override("font_color", ACCENT)
		body.add_child(sl)
		var sg := GridContainer.new()
		sg.columns = _slot_cols()
		sg.add_theme_constant_override("h_separation", 8)
		sg.add_theme_constant_override("v_separation", 8)
		body.add_child(sg)
		for sid in engine.stash:
			var sb_ := Slot.new()
			sb_.setup(str(sid), "%s  ×%d" % [D.item_name(str(sid)), int(engine.stash[sid])])
			sb_.custom_minimum_size = Vector2(250, 72)
			sb_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sb_.pressed.connect(_take_from_stash.bind(str(sid)))
			sg.add_child(sb_)
	if not engine.ground.is_empty():
		var l := Label.new()
		l.text = tr("On the sand (no room in the bag):")
		body.add_child(l)
		for id in engine.ground:
			var g := Label.new()
			g.text = "  %s ×%d" % [D.item_name(id), int(engine.ground[id])]
			body.add_child(g)

## Tool uses left / when food spoils, shown on its slot.
func _slot_note(s: Dictionary) -> String:
	var nl := "\n"
	if D.TOOL_USES.has(str(s.id)):
		var uses_text := tr("%d uses") % int(s.get("dur", D.TOOL_USES[s.id]))
		return nl + uses_text
	var sp := float(s.get("spoil", 0.0))
	if sp > 0.0:
		var spoil_text := tr("spoils in %d h") % maxi(0, int(ceil((sp - engine.t) / 3600.0)))
		return nl + spoil_text
	return ""

## Tapping a slot: the second pick of a combine, or the item's card.
func _item_menu(id: String) -> void:
	if _combine_from != "":
		var a := _combine_from
		_combine_from = ""
		_combine(a, id)
		return
	var body := _open_panel(D.item_name(id))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	body.add_child(row)
	var tex := Slot.icon_of(id)
	if tex:
		var tr_ := TextureRect.new()
		tr_.texture = tex
		tr_.custom_minimum_size = Vector2(110, 110)
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr_)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	var info_l := Label.new()
	info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var uses := []
	for r in engine.craft_list():
		for pair in engine.recipe_parts(r):
			if str(pair[0]) == id and not _name(str(r.out)) in uses:
				uses.append(_name(str(r.out)))
	info_l.text = (tr("Used in: %s") % ", ".join(uses)) if not uses.is_empty() else tr("No known recipe uses it. Yet.")
	col.add_child(info_l)
	var f: Dictionary = D.FOOD.get(id, {})
	if not f.is_empty():
		var b := Button.new()
		b.text = ("🥥 " + tr("Drink ")) if f.verb == "drink" else (("🩹 " + tr("Use")) if f.verb == "heal" else ("🍴 " + tr("Eat")))
		b.pressed.connect(_use_item.bind(id))
		col.add_child(b)
	if id in ["bottle_note", "seawater"]:
		var b := Button.new()
		b.text = ("🍾 " + tr("Open")) if id == "bottle_note" else ("🥤 " + tr("Drink "))
		b.pressed.connect(_use_item.bind(id))
		col.add_child(b)
	if engine.structures.has("campfire") and D.FUEL_H.has(id):
		var b := Button.new()
		b.text = _option_text("fuel", id)
		b.pressed.connect(_fuel_from_bag.bind(id))
		col.add_child(b)
	var c := Button.new()
	c.text = "🔗 " + tr("Combine with...")
	c.pressed.connect(_start_combine.bind(id))
	col.add_child(c)
	# letting go of things (owner, 2026-11-21: "can't drop? can't trash? can't store it?")
	# if engine.can_stash(id):      # nothing needs storing since the bag has no limit (2027-01-01)
	# 	var st := Button.new()
	# 	st.text = "📦 " + tr("Store at camp")
	# 	st.pressed.connect(_store_item.bind(id))
	# 	col.add_child(st)
	var d1 := Button.new()
	d1.text = "🌊 " + tr("Throw one away")
	d1.pressed.connect(_discard_item.bind(id, 1))
	col.add_child(d1)
	if engine.count(id) > 1:
		var da := Button.new()
		da.text = "🌊 " + tr("Throw all away") + " (×%d)" % engine.count(id)
		da.pressed.connect(_discard_item.bind(id, engine.count(id)))
		col.add_child(da)
	var back := Button.new()
	back.text = "‹ " + tr("Bag")
	back.pressed.connect(_open_bag)
	col.add_child(back)

func _store_item(id: String) -> void:
	var n: int = engine.store(id)
	if n > 0:
		_show_toast("📦 " + tr("Stored at camp: %s") % ("%s ×%d" % [D.item_name(id), n]))
	_open_bag()

func _discard_item(id: String, n: int) -> void:
	if engine.discard(id, n):
		engine.stats["sunk:" + id] = int(engine.stats.get("sunk:" + id, 0)) + n
		_show_toast("🌊 " + tr("Thrown away: %s") % ("%s ×%d" % [D.item_name(id), n]))
	if engine.count(id) > 0:
		_item_menu(id)
	else:
		_open_bag()

func _take_from_stash(id: String) -> void:
	if engine.take(id) <= 0:
		_show_toast("🎒 " + tr("No room in the bag."))
	_open_bag()

func _start_combine(id: String) -> void:
	_combine_from = id
	_open_bag()

func _fuel_from_bag(id: String) -> void:
	_try("fuel", id)
	_open_bag()

## Drag A onto B (or the two-tap combine): finds and queues a recipe that uses both.
func _combine(a: String, b: String) -> void:
	_combine_from = ""
	var res: Dictionary = engine.combine(a, b)
	_handle_events(engine.pop_events())
	if not res.ok:
		_show_toast(tr(str(res.text)))
		_sfx("invalid")
	elif res.discovered:
		pass      # the "New recipe" toast came with the discover event; making it is the player's call
	elif not res.queued:
		var r := D.recipe(str(res.recipe))
		_show_toast("%s: %s" % [_name(str(r.out)), _why(str(res.text))])
	else:
		_show_toast("🔨 " + action_label("craft", str(res.recipe)))
	after_change()
	_open_bag()

func _use_item(id: String) -> void:
	var why: String = engine.consume(id)
	if why != "":
		_show_toast(_why(why))
	_handle_events(engine.pop_events())
	after_change()
	_open_bag()

func _drink_from(sid: String) -> void:
	_close_popup()
	var why: String = engine.drink_from(sid)
	if why == "" and sid == "rain_catcher" and str(engine.weather) in D.RAINY and engine.tut < 0:
		_odd("barrel")
	if why != "":
		_show_toast(_why(why))
	_handle_events(engine.pop_events())
	after_change()

func _open_craft() -> void:
	var body := _open_panel("🔨 " + tr("Craft"))
	var list: Array = engine.craft_visible_list()
	# what is already standing is done: it does not sit in the list as a greyed-out "Already built" row
	list = list.filter(func(r): return not (str(r.get("out_type", "")) == "structure" and engine.structures.has(str(r.out))))
	_goals_at = -1000
	_objective_ids()
	var goal := _craft_goal
	var pulse: Array = []
	list.sort_custom(func(a, b): return [0 if str(a.id) == goal else 1, 0 if engine.craft_block(str(a.id)) == "" else 1, int(a.tier), str(a.id)] < [0 if str(b.id) == goal else 1, 0 if engine.craft_block(str(b.id)) == "" else 1, int(b.tier), str(b.id)])
	for r in list:
		var row := HBoxContainer.new()
		if str(r.id) == goal:      # what the quest waits for: on top and glowing (owner 2027-01-01)
			pulse.append(row)
		row.add_theme_constant_override("separation", 10)
		body.add_child(row)
		var ic := TextureRect.new()
		ic.texture = Slot.icon_of(str(r.out))
		ic.custom_minimum_size = Vector2(48, 48)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ic)
		var info_l := Label.new()
		info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var ins := []
		for pair in r.get("in", []):
			var have: int = engine.count(str(pair[0]))
			ins.append("%s %d/%d" % [D.item_name(str(pair[0])), mini(have, int(pair[1])), int(pair[1])])
		for key in ["tool", "needs"]:
			if str(r.get(key, "")) != "":
				ins.append("🔧 " + D.item_name(str(r[key])))
		var out_name := _name(str(r.out))
		if int(r.get("qty", 1)) > 1:
			out_name += " ×%d" % int(r.qty)
		info_l.text = "%s\n%s" % [out_name, ", ".join(ins) if not ins.is_empty() else tr("no materials")]
		row.add_child(info_l)
		var b := Button.new()
		var why: String = engine.craft_block(str(r.id))
		b.text = "%s · ⚡%d" % [_mins_text(engine.duration_of("craft", str(r.id)) / 60.0), int(r.en)] if why == "" else _why(why)
		b.disabled = why != ""
		b.custom_minimum_size = Vector2(220, 50)
		b.pressed.connect(_craft_from_panel.bind(str(r.id)))
		row.add_child(b)
		if row in pulse:
			_glow_row(row)
	if list.is_empty():
		var none := Label.new()
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.text = tr("Nothing to make yet. Gather, salvage or search for something and ideas will appear here.")
		body.add_child(none)
	# Grand Projects: only the ones you hold a material for (or pinned / building / built)
	var shown := 0
	for pr in Projects.LIST:
		if engine.project_visible(pr):
			if shown == 0:
				var ph := Label.new()
				ph.text = "\n🏗 " + tr("Grand Projects")
				ph.add_theme_color_override("font_color", ACCENT)
				body.add_child(ph)
			_project_card(body, pr)
			shown += 1
	var more := Label.new()
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.add_theme_font_size_override("font_size", 16)
	more.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	more.text = "\n" + tr("More ideas show up as you find materials. Drag two materials together in the bag to discover recipes.")
	body.add_child(more)

## A soft gold pulse on a row of a list, for as long as the row is there.
func _glow_row(row: Control) -> void:
	row.modulate = Color(1.3, 1.12, 0.6)
	var tw := row.create_tween().set_loops()
	tw.tween_property(row, "modulate", Color.WHITE, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(row, "modulate", Color(1.3, 1.12, 0.6), 0.6).set_trans(Tween.TRANS_SINE)

func _craft_from_panel(rid: String) -> void:
	var why: String = engine.enqueue("craft", rid)
	if why != "":
		_show_toast(_why(why))
		_sfx("invalid")
	else:
		_close_panel()
		_show_toast("✔ " + action_label("craft", rid))
	_handle_events(engine.pop_events())
	after_change()

func _project_card(body: VBoxContainer, p: Dictionary) -> void:
	var id: String = p.id
	var built: bool = engine.structures.has(p.key)
	var building: bool = engine.projects.has(id)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	body.add_child(HSeparator.new())
	body.add_child(box)
	var head := Label.new()
	head.add_theme_font_size_override("font_size", 22)
	var mark := "✔ " if built else ("🔨 " if building else ("📌 " if id == engine.pinned else ""))
	head.text = mark + Projects.project_name(p)
	head.add_theme_color_override("font_color", ACCENT if not built else Color(0.6, 0.9, 0.6))
	box.add_child(head)
	var fx := Label.new()
	fx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fx.add_theme_font_size_override("font_size", 17)
	fx.text = tr(str(p.effect))
	box.add_child(fx)
	if built:
		return
	if building:
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(0, 22)
		pb.value = engine.project_progress(id) * 100.0
		box.add_child(pb)
		var left := Label.new()
		var mins := int(round((float(engine.projects[id].done) - engine.t) / 60.0))
		left.text = tr("Ready in %d h %02d min.") % [mins / 60, mins % 60]
		box.add_child(left)
		return
	var miss: Array = engine.project_missing(id)
	var mats := []
	for m in p.mats:
		mats.append("%s %d/%d" % [D.item_name(str(m[0])), mini(engine.count(str(m[0])), int(m[1])), int(m[1])])
	var ml := Label.new()
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ml.add_theme_font_size_override("font_size", 17)
	ml.text = "  ·  ".join(mats) + "\n" + tr("Takes %d hours to build.") % int(round(float(p.days) * D.PROJECT_DAY_H))
	box.add_child(ml)
	if id == engine.pinned and not miss.is_empty():
		for m in miss:
			var hl := Label.new()
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.add_theme_font_size_override("font_size", 16)
			hl.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
			hl.text = "• %s ×%d: %s" % [D.item_name(str(m[0])), int(m[2]) - int(m[1]), tr(Projects.source_hint(str(D.item(str(m[0])).get("r", "C"))))]
			box.add_child(hl)
	var row := HBoxContainer.new()
	box.add_child(row)
	var why: String = engine.project_block(id)
	var go := Button.new()
	go.text = "🏗 " + tr("Build")
	go.disabled = why != ""
	go.custom_minimum_size = Vector2(120, 48)
	go.pressed.connect(_on_project_build.bind(id))
	row.add_child(go)
	var pin := Button.new()
	pin.text = ("📌 " + tr("Unpin")) if id == engine.pinned else ("📌 " + tr("Pin"))
	pin.custom_minimum_size = Vector2(120, 48)
	pin.pressed.connect(_on_project_pin.bind(id))
	row.add_child(pin)
	if why != "" and why != "Missing materials.":
		var wl := Label.new()
		wl.text = _why(why)
		wl.add_theme_font_size_override("font_size", 16)
		row.add_child(wl)

func _on_project_build(id: String) -> void:
	var why: String = engine.start_project(id)
	if why != "":
		_show_toast(_why(why))
	else:
		_sfx("win")
		_show_toast("🏗 " + tr("Building: %s") % Projects.project_name(Projects.get_project(id)))
	_handle_events(engine.pop_events())
	after_change()
	_open_craft()

func _on_project_pin(id: String) -> void:
	engine.pinned = "" if engine.pinned == id else id
	_save_game()
	_open_craft()

func _open_journal() -> void:
	engine.tut_event("journal")
	var body := _open_panel("📓 " + tr("%s's journal") % castaway_name())
	# 2026-12-22: the journal opens on what to do next (story quest, today's tasks, side quests); the skills
	# and the sea report, which were on top and pushed the quests off the first screen, follow them
	var sh := Label.new()
	sh.text = "📜 " + tr("Story quests")
	sh.add_theme_color_override("font_color", ACCENT)
	body.add_child(sh)
	if engine.tut >= 0:
		# the missions done so far, then the current one with its steps and how to do the one under way
		var cur := str(D.TUT[engine.tut].get("mission", ""))
		for mid_ in D.MISSIONS:
			if mid_ == cur:
				break
			var dl2 := Label.new()
			dl2.text = "✔ " + tr(str(D.MISSIONS[mid_].title))
			dl2.modulate = Color(1, 1, 1, 0.6)
			body.add_child(dl2)
		var tl := Label.new()
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.text = mission_text(engine.mission(), true)
		body.add_child(tl)
	else:
		# 2026-12-22: the quest in progress first (it is `engine.quest`: the chain's order, not the file's), with
		# how to do it; the finished ones follow on one faded line instead of a screen of ticks
		if engine.quest != "":
			var cq: Dictionary = D.quest(engine.quest)
			var cl := Label.new()
			cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cl.text = "• %s: %s" % [tr(str(D.QUEST_SHORT.get(engine.quest, D.quest_name(cq)))), _keys_text(tr(D.QUEST_HINTS.get(engine.quest, "")))]
			body.add_child(cl)
		var done_q: Array = []
		for tq in D.quests():
			if tq.id in engine.quests_done:
				done_q.append(tr(str(D.QUEST_SHORT.get(tq.id, D.quest_name(tq)))))
		if not done_q.is_empty():
			var dql := Label.new()
			dql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dql.text = "✔ " + ", ".join(done_q)
			dql.modulate = Color(1, 1, 1, 0.6)
			body.add_child(dql)
		# var shown_current := false      # the finished ones and the one in progress; the rest stays hidden
		# for tq in D.quests():
		# var short_q := tr(str(D.QUEST_SHORT.get(tq.id, D.quest_name(tq))))
		# var tl2 := Label.new()
		# tl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# if tq.id in engine.quests_done:
		# tl2.text = "✔ " + short_q
		# tl2.modulate = Color(1, 1, 1, 0.6)
		# elif not shown_current:
		# shown_current = true
		# tl2.text = "• %s: %s" % [short_q, tr(D.QUEST_HINTS.get(tq.id, ""))]
		# else:
		# tl2.free()
		# continue
		# body.add_child(tl2)
	var dh := Label.new()
	dh.text = "☀ " + tr("Today") + "  %d/%d" % [engine.dq_done.size(), engine.dq.size()]
	dh.add_theme_color_override("font_color", ACCENT)
	body.add_child(dh)
	for id in engine.dq:
		var dq_: Dictionary = Quests.daily(str(id))
		if dq_.is_empty():
			continue
		var dl := Label.new()
		if id in engine.dq_done:
			dl.text = "✔ %s" % tr(str(dq_.en))
			dl.modulate = Color(1, 1, 1, 0.6)
		else:
			dl.text = "• %s (%d/%d)" % [tr(str(dq_.en)), mini(int(engine.dstats.get(dq_.stat, 0)), int(dq_.need)), int(dq_.need)]
		body.add_child(dl)
	var qh := Label.new()
	qh.text = "🎯 " + tr("Side quests") + ("  ✔ %d" % engine.side_done.size() if engine.side_done.size() > 0 else "")
	qh.add_theme_color_override("font_color", ACCENT)
	body.add_child(qh)
	# open quests first (the ones already under way on top), then the finished ones on one line
	var open_q: Array = []
	var done_names: Array = []
	for q in Quests.LIST:
		if q.id in engine.side_done:
			done_names.append(Quests.quest_name(q))
		else:
			open_q.append(q)
	open_q.sort_custom(func(a, b): return float(mini(int(engine.stats.get(a.stat, 0)), int(a.need))) / float(a.need) > float(mini(int(engine.stats.get(b.stat, 0)), int(b.need))) / float(b.need))
	for q in open_q:
		if int(engine.stats.get(q.stat, 0)) <= 0:
			continue      # only quests already under way
		var ql := Label.new()
		ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ql.text = "• %s: %s (%d/%d)" % [Quests.quest_name(q), tr(str(q.goal)), mini(int(engine.stats.get(q.stat, 0)), int(q.need)), int(q.need)]
		body.add_child(ql)
	if not done_names.is_empty():
		var dl2 := Label.new()
		dl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl2.text = "✔ " + ", ".join(done_names)
		dl2.modulate = Color(1, 1, 1, 0.6)
		body.add_child(dl2)
	var sk := Label.new()
	sk.text = "📈 " + tr("Skills")
	sk.add_theme_color_override("font_color", ACCENT)
	body.add_child(sk)
	for k in D.SKILLS:
		body.add_child(_skill_row(k))
	body.add_child(_sea_report())
	# animals met and odd things found (2027-01-01); the next odd thing only as a clue
	var met: Dictionary = engine.flags.get("met", {})
	var odd: Dictionary = engine.flags.get("odd", {})
	if engine.tut < 0:
		for part in [["🐾 " + tr("Animals met"), met, Eggs.ANIMALS.size()], ["🥚 " + tr("Odd things found"), odd, Eggs.ODD.size()]]:
			var ph := Label.new()
			ph.text = "%s  %d/%d" % [part[0], part[1].size(), part[2]]
			ph.add_theme_color_override("font_color", ACCENT)
			body.add_child(ph)
			var names: Array = []
			for id in part[1]:
				names.append(tr(str(Eggs.ANIMALS[id].en if Eggs.ANIMALS.has(id) else Eggs.odd(str(id)).get("en", ""))))
			var pl := Label.new()
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.text = ", ".join(names) if not names.is_empty() else (tr("Tap an animal to meet it.") if part[1] == met and part[2] == Eggs.ANIMALS.size() else "")
			pl.modulate = Color(1, 1, 1, 0.75)
			if pl.text != "":
				body.add_child(pl)
			else:
				pl.free()
		for o in Eggs.ODD:
			if not odd.has(o.id):
				var cl2 := Label.new()
				cl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cl2.text = "? " + tr(str(o.clue))
				cl2.modulate = Color(0.75, 0.85, 1.0)
				body.add_child(cl2)
				break
	if engine.cave_open():
		var ch := Label.new()
		ch.text = "🕯 " + tr("The cave")
		ch.add_theme_color_override("font_color", ACCENT)
		body.add_child(ch)
		_wrapped(body, tr("Rooms %d/%d, shelves %d/%d, notes %d/%d") % [engine.flags.get("rooms", {}).size(), Cave.ROOMS.size(),
			engine.exhibits().size(), Cave.EXHIBITS.size(), engine.flags.get("notes", []).size(), Cave.NOTES.size()], 18, Color(1, 1, 1, 0.75))
	var jh := Label.new()
	jh.text = "📓 " + tr("Lately")
	jh.add_theme_color_override("font_color", ACCENT)
	body.add_child(jh)
	var n: int = engine.journal.size()
	for i in range(n - 1, maxi(-1, n - 80), -1):
		body.add_child(_journal_line(engine.journal[i]))

## One skill: its name, level and a small XP bar towards the next level (level n needs 10 * n * (n + 1) / 2 XP).
func _skill_row(k: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var nm := Label.new()
	nm.text = tr(D.SKILL_NAMES[k]).strip_edges()
	# nm.custom_minimum_size = Vector2(220, 0)
	nm.custom_minimum_size = Vector2(minf(220.0, _panel_w() * 0.42), 0)
	nm.clip_text = true
	row.add_child(nm)
	var lv: int = engine.skill_level(k)
	var x := float(engine.xp.get(k, 0))
	var t0 := 10.0 * lv * (lv + 1) / 2.0
	var t1 := 10.0 * (lv + 1) * (lv + 2) / 2.0
	var bar := ProgressBar.new()
	bar.show_percentage = false
	# bar.custom_minimum_size = Vector2(220, 14)
	bar.custom_minimum_size = Vector2(minf(220.0, _panel_w() * 0.26), 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	bar.max_value = 1.0
	bar.value = 1.0 if lv >= D.SKILL_MAX else clampf((x - t0) / (t1 - t0), 0.0, 1.0)
	row.add_child(bar)
	var l := Label.new()
	l.text = tr("Level %d") % lv
	row.add_child(l)
	return row

## Tides and (with a barometer) the weather ahead, for the journal panel.
func _sea_report() -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lines := []
	if engine.knows_tide():
		lines.append(_tide_text())
	if engine.structures.has("shellphone"):
		var rise: float = engine.sunrise_h()
		var sset: float = engine.sunset_h()
		lines.append("📱 %s %d%%  ·  %s %02d:%02d  ·  %s %02d:%02d" % [tr("Moon"), int(round(Astro.moon_phase(engine.t) * 100.0)), tr("Sunrise at"), int(rise), int(fmod(rise, 1.0) * 60.0), tr("Sunset at"), int(sset), int(fmod(sset, 1.0) * 60.0)])
	var nl: float = engine.next_low_tide()
	if engine.knows_tide() and not engine.is_low_tide() and nl > engine.t:
		var mins := int(round((nl - engine.t) / 60.0))
		lines.append(tr("Next low tide in %d h %02d min.") % [mins / 60, mins % 60])
	var hrs: int = engine.forecast_hours()
	if hrs > 0:
		var fc: Array = engine.forecast()
		if fc.is_empty():
			lines.append(tr("Forecast (%d h): the same weather.") % hrs)
		for f in fc:
			lines.append("%s  %s %s" % [tr("Forecast, in %d h") % int(round((float(f.t) - engine.t) / 3600.0)), D.WEATHER_ICON.get(f.weather, ""), tr(D.WEATHER_NAMES.get(f.weather, ""))])
	l.text = "\n".join(lines)
	l.visible = not lines.is_empty()
	return l

func _journal_line(e: Dictionary) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var d := Time.get_datetime_dict_from_unix_time(int(float(e.t) + engine.tz))
	var day: int = int(floor((float(e.t) + engine.tz) / 86400.0)) - engine.start_day + 1
	if engine.knows_time():
		l.text = "%s %d, %02d:%02d  %s" % [tr("Day"), day, d.hour, d.minute, format_entry(e)]
	else:
		l.text = "%s %d  %s" % [tr("Day"), day, format_entry(e)]
	if e.get("away", false):
		l.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	return l

## Journal text in the player's language: "@id" item names, "%id" debris names, "#..."/"~..." sentences.
func format_entry(e: Dictionary) -> String:
	var args := []
	for a in e.get("args", []):
		if a is String and a.begins_with("@"):
			args.append(_name(a.substr(1)))
		elif a is String and a.begins_with("%"):
			args.append(tr(D.DEBRIS_NAMES.get(a.substr(1), a.substr(1))))
		elif a is String and (a.begins_with("#") or a.begins_with("~")):
			args.append(_why(a.substr(1)))
		elif a is float and absf(a - round(a)) < 0.001 and str(e.text).contains("%d"):
			args.append(int(a))
		else:
			args.append(a)
	var text := tr(str(e.text))
	if args.is_empty():
		return text
	return text % args

func _show_away(entries: Array) -> void:
	var body := _open_panel("🌅 " + tr("While you were away"))
	for e in entries.slice(maxi(0, entries.size() - 40)):
		body.add_child(_journal_line(e))

func _show_note(text: String, title := "") -> void:
	var body := _open_panel(title if title != "" else "🍾 " + tr("Message in a bottle"))
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 26)
	l.text = "\"%s\"" % tr(text)
	body.add_child(l)

# ================================================================ debug, helps

func _toggle_debug() -> void:
	if engine == null:
		return
	if _debug == null or not is_instance_valid(_debug):
		_debug = Debug.new()
		_hud.add_child(_debug)
		_debug.setup(self)
		var vs := get_viewport_rect().size
		var w := minf(560.0, vs.x - 40.0)
		_debug.position = Vector2(vs.x - w - 12.0, 70)
		_debug.size = Vector2(w, vs.y - 90)
		_debug.visible = false
	_debug.visible = not _debug.visible
	_debug.refresh()

func hurry() -> void:
	var a: Dictionary = engine.active()
	if not a.is_empty():
		a.end = engine.t
	elif not engine.sleep.is_empty():
		engine.sleep.until = engine.t
	engine.advance(engine.t + 0.01, true)
	_handle_events(engine.pop_events())
	after_change()

## ⏩ Hurry up (STANDARDS §17 help): finishes the current action right away.
func _help_hurry() -> bool:
	if engine == null or (engine.active().is_empty() and engine.sleep.is_empty()):
		return false
	hurry()
	return true

func save_debug() -> void:
	SaveUtil.write(DEBUG_PATH, {"offset": clock_offset, "scale": time_scale})

func _load_debug() -> void:
	var d = SaveUtil.read(DEBUG_PATH)
	if d is Dictionary:
		clock_offset = float(d.get("offset", 0.0))
		time_scale = float(d.get("scale", 1.0))

# ================================================================ kit hooks, sound, save

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m and m.has_method("play"):
		m.play(style, self)

## The island's own music for now: the storm track while a storm blows, else the day's loop
## (the arrival theme first on a new island). Only switches when the choice changes, so the
## sky update can call it every tick.
func _island_music() -> void:
	if engine == null or not started:
		return
	var mode := "storm" if str(engine.weather) == "storm" else "day:%d" % posmod(engine.day_number() - 1, DAY_TRACKS.size())
	if mode == _music_mode:
		return
	var first := _music_mode == ""
	_music_mode = mode
	if mode == "storm":
		_arrival = false
		GameMusic.play(self, STORM_TRACK, "", 1.0 if first else 2.0)
		return
	var track: String = DAY_TRACKS[int(mode.get_slice(":", 1))]
	if _arrival:
		_arrival = false
		GameMusic.play(self, ARRIVAL_TRACK, track, 1.0)
		return
	GameMusic.play(self, track, "", 1.5 if first else 3.0)

func _sfx(name: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s and s.has_method("play"):
		s.play(name)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if started and auto_pause and home != null and not home.is_home_visible():
			home.pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

## Cloud copy vs device copy: the island played most recently wins (its clock time), so a
## new island started on purpose is never replaced by an older, bigger one.
func _progress_score(d: Dictionary) -> int:
	var e = d.get("engine")
	return int(float(e.get("t", 0.0))) if e is Dictionary else 0

## The cloud copy replaced the save file: the Landing's Resume now opens it; mid-play, reload.
func _on_cloud_progress() -> void:
	if started:
		_continue_game()

## Called by the kit on pause / 🏠 Home / app suspend (STANDARDS N5).
func _save_game() -> void:
	if not started or engine == null:
		return
	SaveUtil.write(SAVE_PATH, {"engine": engine.to_dict()})
	if cloud:
		cloud.saved()
	save_debug()
	if info:
		info.high("Most days survived", engine.day_number())

func _exit_tree() -> void:
	IntroFilm.note_exit(get_tree(), "beached2")

extends Control

## Turned (id turned2) in the hub: the Landing (Landing kit, carousel menus) and the 3D world under it.
## The story is Turned 2D's, word for word (docs/turned/story_bible.md); the code map is docs/claude/turned2.md.
##
## The world (turned2_world.gd, a Node3D) runs in its own SubViewport under the kit; the HUD, the zoom cards and the
## shared Pad are Controls over it. Nothing of it exists before a story is begun or resumed: a world starting under the
## Landing would save over the player's game. Pause button / Esc / Android back / the app losing focus -> the kit's
## pause menu, which saves (N5).
## The surface pictures are unpacked on a thread from the moment the Landing shows; PLAY waits for them if it must.

const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const HomeKit = preload("res://scripts/games/turned2/home_kit.gd")
const HELP = preload("res://scripts/games/turned2/turned2_help.gd")
const MusicScript = preload("res://scripts/games/turned2/turned2_music.gd")
const Save = preload("res://scripts/games/turned2/turned2_save.gd")
const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const InputMapper = preload("res://scripts/games/turned2/turned2_input.gd")
const WorldScript = preload("res://scripts/games/turned2/turned2_world.gd")
const HudScript = preload("res://scripts/games/turned2/turned2_hud.gd")
const Inset = preload("res://scripts/games/turned2/turned2_inset.gd")
const CardViewScript = preload("res://scripts/games/turned2/turned2_card_view.gd")
const Look = preload("res://scripts/games/turned2/turned2_look.gd")
const Glow = preload("res://scripts/games/turned2/turned2_glow.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const Style = preload("res://scripts/games/turned2/turned2_carousel.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
## The app's shared on-screen controller; without it (an app before it) the HUD's own stick and buttons are used.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const TITLE_FONT := "res://games/turned2/art/title.ttf"
const GOLD := Color("d9a860")

var info = null                    # GameInfo; null on apps without it, so guard every use
var home                           # HomeKit
var level := 1
var world: WorldScript = null
var hud: Control = null
var pad: Control = null
var card_view: Control = null
var inset: Control = null             # the microscope and the name (turned2_inset.gd)
var _holder: Control = null
var _box: SubViewportContainer = null
var _view: SubViewport = null
var _glow = null                   # turned2_glow.gd, level Low only
var _kit_was_up := true
var _reader: Thread = null
var _no_pictures := false           # the file is missing or broken: play goes on with plain surfaces, never waits for ever
var _arrays: Array = []            # the surface pictures, once they are read
var _wanted := ""                  # "new" / "resume": waits for the pictures
var _wait_t := 0.0
var _rebuild := false              # the picture quality was changed: the world is made again when the pause closes

func _ready() -> void:
	Orientation.lock_landscape()
	preload("res://scripts/games/turned2/turned2_i18n.gd").install(self)
	InputMapper.ensure_actions()
	process_mode = Node.PROCESS_MODE_ALWAYS        # _process tells the world when the kit is up
	# A Control stops the mouse unless told otherwise: this one, filling the screen, took every movement and click of the
	# mouse before the HUD's _unhandled_input saw it, so on a PC the mouse turned nothing (owner 2026-12-28). Fingers were never stopped.
	mouse_filter = Control.MOUSE_FILTER_PASS
	level = Prefs.level()
	_read_pictures()
	_build_ui()
	resized.connect(_fit_world)

func _exit_tree() -> void:
	if _reader != null and _reader.is_started():
		_reader.wait_to_finish()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme(GOLD)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Style,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,
		"card_look": Callable(Style, "card_look"),
		"pause_look": Callable(Style, "pause_look"),
		"thread": Callable(Style, "thread"),
		"title_font": TITLE_FONT,
		"title_colors": [GOLD, Color("f1e8d6"), Color("8a1020")],
		"landing_colors": [Color("05070b"), Color("10151a")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"accent": GOLD,
		"subtitle": "",
		"modes": [{"text": "Begin the story", "action": _new_game}],
		"save_path": Save.PATH,
		"resume": _continue_game,
		"resume_text": mission_text,
		"restart": _new_game,
		"board": "none",
		"quick_with_save": false,                # beginning again deletes the autosave
		"options": _add_game_options,
	})
	add_child(home)
	if info:
		add_child(info)
	var music := MusicScript.new()
	music.game = self
	add_child(music)
	add_child(SettingsDrawer.new())              # last child: its tab sits above any dialog (the kit frees it)

## What the saved story is about to do ("Look for the shop with the crooked lantern."), for the Landing.
func mission_text() -> String:
	var d: Dictionary = Save.read()
	return tr(str(Text.MISSIONS.get(str(d.state.get("mission", "")), ""))) if d.has("state") else ""

# ---------------------------------------------------------------- options

func _add_game_options(body: VBoxContainer) -> void:
	body.add_child(home.section("Picture"))
	body.add_child(home.choice_row(["Auto", "Low", "Medium", "High", "Ultra"], Prefs.quality() + 1, _pick_quality))
	body.add_child(home.section("View"))
	body.add_child(home.choice_row(["Over the shoulder", "Through her eyes"], 1 if Prefs.flag("eyes") else 0, _pick.bind("eyes")))
	body.add_child(home.section("Looking around"))
	body.add_child(home.choice_row(["Slow", "Normal", "Fast"], Prefs.look_step(), _pick_look))
	body.add_child(home.choice_row(["Up is up", "Up is down"], 1 if Prefs.flag("invert") else 0, _pick.bind("invert")))
	if not DisplayServer.is_touchscreen_available():
		body.add_child(home.section("On-screen controls"))
		body.add_child(home.choice_row(["Hide", "Show"], 1 if Prefs.flag("pad") else 0, _pick.bind("pad")))

func _pick_quality(i: int) -> void:
	Prefs.put("quality", i - 1)
	var lv := Prefs.level()
	if lv == level:
		return
	level = lv
	_arrays = []
	_read_pictures()
	if world != null:
		_rebuild = true
	else:
		Style.requality(home)

func _pick_look(i: int) -> void:
	Prefs.put("look", i)
	_apply_prefs()

func _pick(i: int, key: String) -> void:
	Prefs.put(key, i == 1)
	_apply_prefs()

func _apply_prefs() -> void:
	if world == null or not is_instance_valid(world) or world.rig == null:
		return
	world.rig.speed = Prefs.SPEEDS[Prefs.look_step()]
	world.rig.invert_y = Prefs.flag("invert")
	world.rig.eyes = Prefs.flag("eyes")
	hud.pad_on_pc = Prefs.flag("pad")

# ---------------------------------------------------------------- the pictures

func _read_pictures() -> void:
	if _reader != null and _reader.is_started():
		_reader.wait_to_finish()
	if OS.has_feature("web"):                    # no threads in a browser
		_arrays = Mats.load_arrays(Mats.size_for(level))
		_no_pictures = _arrays.is_empty()
		return
	_reader = Thread.new()
	_reader.start(Mats.load_arrays.bind(Mats.size_for(level)))

func pictures_ready() -> bool:
	if not _arrays.is_empty():
		return true
	if _reader != null and _reader.is_started() and not _reader.is_alive():
		_arrays = _reader.wait_to_finish()
		_reader = null
		_no_pictures = _arrays.is_empty()
		if _no_pictures:
			push_error("turned2: no surface pictures (%s)" % Mats.PAK)
	return _no_pictures or not _arrays.is_empty()

# ---------------------------------------------------------------- starting the world

## Begin the story: with ↺ Restart in the pause menu the only place a save is deleted.
func _new_game() -> void:
	_start("new")

## Resume: the last autosave.
func _continue_game() -> void:
	_start("resume")

func _start(how: String) -> void:
	_discard_world()
	if how == "new":
		Save.clear()
		preload("res://scripts/games/turned2/turned2_plate.gd").forget()
	Style.asleep(home, true)                     # the Landing's own 3D picture lets go of its memory
	_make_stage()
	_wanted = how
	_wait_t = 0.0
	hud.fade = 1.0
	if pictures_ready():
		_spawn_world()

## The empty stage: window, HUD, cards and Pad, black until the world is there.
func _make_stage() -> void:
	_holder = Control.new()
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_holder)
	move_child(_holder, 0)                       # under the kit and GameInfo
	_box = SubViewportContainer.new()
	_box.stretch = false                         # sized by _fit_world
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE   # the HUD takes the mouse
	var lens := ShaderMaterial.new()
	lens.shader = Mats.shader(Look.LENS, ["LOW"] if level == 0 else [])
	_box.material = lens
	_holder.add_child(_box)
	_view = SubViewport.new()
	Look.setup_view(_view, level)
	_most_scale = maxf(_view.scaling_3d_scale, 0.70)
	_lens_step()
	_ms.clear()
	_calm = 3.0
	_view.audio_listener_enable_3d = true
	_box.add_child(_view)
	_glow = null
	if level == 0 and DisplayServer.get_name() != "headless":
		_glow = Glow.new()
		_holder.add_child(_glow)
		_glow.of(_view, lens)
	inset = Inset.new()
	_holder.add_child(inset)                     # over the world, under the HUD
	hud = HudScript.new()
	add_child(hud)
	move_child(hud, 1)                           # over the world, under the kit
	hud.pad_on_pc = Prefs.flag("pad")
	hud.capture_ok = not DisplayServer.is_touchscreen_available() and DisplayServer.get_name() != "headless" and Prefs.test_level < 0
	card_view = CardViewScript.new()
	add_child(card_view)
	move_child(card_view, 2)                     # a card is over everything of the game, under the kit
	if ResourceLoader.exists(PAD_PATH):
		pad = load(PAD_PATH).new()
		pad.layout_override = "stick_4"
		pad.prefs_override = {"skin": "ring"}    # owner 2026-11-03: a soft grey ring
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(pad)
		move_child(pad, 1)                       # over the world, under the HUD
		hud.use_pad(pad)
	_fit_world()

func _spawn_world() -> void:
	var how := _wanted
	_wanted = ""
	world = WorldScript.new()
	world.hosted = true
	world.level = level
	world.lens = _box.material
	var m := Mats.new()
	m.setup(level, _arrays)
	world.mats = m
	world.pause_requested.connect(_on_world_pause)
	world.stat_event.connect(_on_stat)
	_view.add_child(world)
	world.attach_hud(hud)
	world.attach_card_view(card_view)
	inset.font = hud.title_font()
	world.act2.inset = inset
	_apply_prefs()
	if how == "new" or not world.resume():
		world.begin_new()
	if _review != "":
		world.jump_to(_review)
		_review = ""

## The world's window: as many pixels as the screen has under this Control, shown scaled back to canvas units.
func _fit_world() -> void:
	if _view == null or not is_instance_valid(_view):
		return
	var units := size
	if units.x < 2.0 or units.y < 2.0:
		return
	var k := 1.0
	var vis := get_tree().root.get_visible_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	if vis.y > 0.0 and win.y > 0.0:
		k = clampf(win.y / vis.y, 0.5, 4.0)
	_view.size = Vector2i((units * k).round())
	if _glow != null and is_instance_valid(_glow):
		_glow.fit(_view.size)
	_box.scale = Vector2(1.0 / k, 1.0 / k)
	_box.position = Vector2.ZERO
	_box.size = units * k

## Drops the running world (if any) without saving it: a new game or Resume replaces it.
func _discard_world() -> void:
	_count_now()
	_wanted = ""
	_rebuild = false
	if world != null and is_instance_valid(world):
		world.discard = true
	if hud != null and is_instance_valid(hud):
		hud.release_inputs()
	for n in [hud, pad, card_view, _holder]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	hud = null
	pad = null
	inset = null
	card_view = null
	_holder = null
	_box = null
	_view = null
	world = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------------------------------------------------------------- the kit around the world

func kit_up() -> bool:
	if home.is_home_visible() or home.pause_overlay.visible or home._any_overlay_open():
		return true
	return info != null and "overlay" in info and info.overlay != null and info.overlay.visible

func _process(delta: float) -> void:
	if _wanted != "":
		_wait_t += delta
		hud.loading = _wait_t
		if pictures_ready():
			hud.loading = 0.0
			_spawn_world()
		return
	if world == null or not is_instance_valid(world):
		return
	var up := kit_up()
	if up != _kit_was_up:
		_kit_was_up = up
		hud.visible = not up                     # the blurred picture behind the pause menu has no words in it
		if up:
			hud.release_inputs()                 # nothing stays pressed under the pause menu
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			hud.swallow_held()
			if _rebuild:
				_start("resume")                 # the kit saved when the pause opened
				return
	world.kit_up = up
	if up:
		_count_now()
	else:
		_count(delta)
		_watch_speed(delta)
	if _view != null:                            # behind the pause menu one still picture is enough
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if up else SubViewport.UPDATE_ALWAYS

## "Auto" holds the speed: when frames come too slowly the 3D picture is drawn a little smaller and blown up, and larger again
## when there is time to spare. The picture level itself never changes on its own.
const SLOW_MS := 38.0
const FAST_MS := 21.0
var watch := false                 # tools/turned2_perf.gd: also at a test level
var _ms: Array = []
var _ms_sum := 0.0
var _most_scale := 1.0
var _calm := 0.0
func _watch_speed(delta: float) -> void:
	if _view == null or Prefs.quality() >= 0 or Prefs.test_level >= 0 and not watch:
		return
	_calm -= delta
	if _calm > 0.0 or world.mode == "transition":
		_ms.clear()
		_ms_sum = 0.0
		return
	_ms.append(delta * 1000.0)
	_ms_sum += delta * 1000.0
	if _ms.size() < 24 and (_ms.size() < 8 or _ms_sum < 900.0):      # on a slow PC 24 pictures are seconds: help sooner
		return
	_ms.sort()
	var mid: float = _ms[_ms.size() / 2]
	_ms_sum = 0.0
	_ms.clear()
	var k := _view.scaling_3d_scale
	var least: float = [0.42, 0.55, 0.60, 0.60][level]
	if mid > SLOW_MS and k > least + 0.01:
		_view.scaling_3d_scale = maxf(least, k * clampf(sqrt(SLOW_MS * 0.9 / mid), 0.80, 0.96))
		_lens_step()
		_calm = 0.6
	elif mid < FAST_MS and k < _most_scale - 0.01:
		_view.scaling_3d_scale = minf(_most_scale, k * 1.06)
		_lens_step()
		_calm = 2.5

## Tells the lens how large one drawn pixel is, for its sharpening.
func _lens_step() -> void:
	(_box.material as ShaderMaterial).set_shader_parameter("step_", clampf(1.0 / _view.scaling_3d_scale, 1.0, 2.5))

func _notification(what: int) -> void:
	# The window or app lost focus mid-game: the pause menu (it saves too).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if world != null and is_instance_valid(world) and home != null and Prefs.test_level < 0:
			home.pause()

func _on_world_pause() -> void:
	home.pause()

func _on_stat(kind: String) -> void:
	_told.append(kind)

## Counted a moment later, when she walks freely: the badge card would lie over the mirror or a talk. Never lost: the pause
## menu (the only way out) and a new world count what still waits.
var _told: Array = []
var _told_t := 0.0
func _count(delta: float) -> void:
	if _told.is_empty():
		_told_t = 0.0
		return
	_told_t = _told_t + delta if world.mode == "play" else 0.0
	if _told_t > 2.5:
		_count_now()

func _count_now() -> void:
	for kind in _told:
		if info != null and kind in ["died", "clue"]:
			info.add("Times died" if kind == "died" else "Clues found")
	_told.clear()

# ---------------------------------------------------------------- menu pictures (hub.py boxes / contact-sheet, on a throwaway user folder)

var _review := ""

func review_play() -> void:
	_review = "street"
	home.play_now(_new_game)

## The world stands (its pictures are read on a thread: on a busy PC that takes a while).
func review_ready() -> bool:
	return world != null and is_instance_valid(world) and world.area != null and world.mode == "play"

func review_talk() -> void:
	review_close()
	world._npcs.clear()
	world.start_dialogue("bar_shout")

func review_choice() -> void:
	review_close()
	world.engine.clear_flag("coat_right")
	world.start_dialogue("coat")
	world.press_a()
	world.press_a()

func review_card() -> void:
	review_close()
	world.show_card("coat_pocket")

func review_notes() -> void:
	review_close()
	hud.open_menu("journal")

## The notebook's page of the city, with errands on it and a few finds.
func review_city() -> void:
	review_close()
	for q in [["letters", "done"], ["lamps", "go"], ["duke", "then"], ["organ", "go"], ["flour", "go"]]:
		world.engine.set_quest(q[0], q[1])
	for f in ["flower:ivy", "flower:violet", "cutting:airship", "cutting:pavement", "cat:1", "cat:3"]:
		world.engine.add_found(f)
	hud.open_menu("city")

## The notebook's map, with the same errands on it.
func review_map() -> void:
	review_city()
	hud.close_menu()
	world.engine.set_quest("soldiers", "go")
	world.engine.set_flag("part3_over")
	hud.open_menu("map")

## The first lesson, and in it the view while she feeds (one button on it).
func review_lesson() -> void:
	review_close()
	world.jump_to("lesson")

func review_lesson_ready() -> bool:
	return world.area != null and world.area.id == "street" and world.mode in ["dialogue", "play"] and world.act2.who("sleeper") != null

func review_feed() -> void:
	review_close()
	world.player.put(Vector3(98.2, 0, 0.1), PI * 0.5)
	world.act2.feed.begin()

func review_close() -> void:
	hud.close_menu()
	card_view.close()
	if world.mode == "feed":
		world.act2.feed.stop()
		hud.a_label = ""
		hud.clear_caption()
		world.mode = "play"
		world.rig.free_look()
	if world.mode == "dialogue":
		world.dlg.stop()
		hud.hide_dialogue()
		world.mode = "play"
		world.rig.free_look()

## Back to the Landing with a saved story: RESUME and "New story" on it.
func review_home() -> void:
	_save_game()
	home.go_home()

## Called by the kit on pause / 🏠 Home / app suspend (STANDARDS N5).
func _save_game() -> void:
	if world != null and is_instance_valid(world):
		world.save_game()

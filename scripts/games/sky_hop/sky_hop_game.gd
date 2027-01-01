extends Control

## Sky Hop: hold the left or right side of the screen to steer the bouncing
## hopper from platform to platform, as high as it can go.
## 🗼 Reloaded (owner 2026-12-08): a 3D stone tower in the sky to climb, level by
## level, each tower taller and harder, with trapdoors, spikes, crumbling and
## sliding stones, bounce mushrooms, rings and power-ups (sky_hop_tower.gd engine,
## sky_hop_world.gd 3D scene). Progress = the furthest level, in RL_PATH.

const ShEngine = preload("res://scripts/games/sky_hop/sky_hop_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S2 Center Ring (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/sky_hop/menu_styles.gd")
const HomeKit = preload("res://scripts/games/sky_hop/home_kit.gd")
const Warm = preload("res://scripts/games/sky_hop/warm_start.gd")
## Every kind of StandardMaterial3D the world uses, for warm_start.gd (Warm.plain_of lists them; a kind missing here
## only means a short stop on a first start).
const PLAIN := [
	{"uv1_triplanar": true},
	{},
	{"uv1_triplanar": true, "vertex_color_use_as_albedo": true},
	{"vertex_color_use_as_albedo": true},
	{"emission_enabled": true},
	{"emission_enabled": true, "transparency": 1},
	{"emission_enabled": true, "uv1_triplanar": true, "vertex_color_use_as_albedo": true},
	{"emission_enabled": true, "vertex_color_use_as_albedo": true},
]
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/sky_hop/sky_hop_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://sky_hop_save.json"
const RL_PATH := "user://sky_hop_reloaded.json"
const Tower = preload("res://scripts/games/sky_hop/sky_hop_tower.gd")
const World = preload("res://scripts/games/sky_hop/sky_hop_world.gd")
const SoundLib = preload("res://scripts/games/sky_hop/sound_lib.gd")   # shared recorded sounds (2026-12-09)
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # STANDARDS §18; APK-side, load() guarded
var cloud: Node = null       # cloud copy of RL_PATH (Reloaded level + Landing pick)
const POWER_NAMES := {"rocket": "🚀 Rocket!", "shield": "🛡 Shield!", "feather": "🪶 Feather jumps!", "magnet": "🧲 Ring magnet!", "heart": "❤ Extra heart!"}

const KIND_COLORS := {"plain": Color("29e6ff"), "move": Color("9b4dff"), "crumble": Color("ff4f9a"), "spring": Color("7dff3a")}
const HOPPER := Color("ffae2b")

const LOOK_PATH := "user://sky_hop_look.json"
## Hopper colours a subscriber can pick (looks only): Classic's hopper and Reloaded's scarf.
const HOPPERS := [["Classic", HOPPER], ["Rose", Color("ff6fae")], ["Mint", Color("5ff0b8")]]

var hopper_set := 0    # ⚙ Options (subscribers)
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var steer: float = 0.0
var key_steer: float = 0.0
var squash: float = 0.0
var face: float = 1.0

var field: Control
var score_label: Label
var end_dialog: Control
var mode := "classic"        # "classic" or "reloaded"
var tower                    # sky_hop_tower.gd
var world                    # sky_hop_world.gd
var warm                     # warm_start.gd: no freeze when the shaders are new (Reloaded)
var view_box: SubViewportContainer
var win_dialog: Control
var rl := {"level": 1, "pick": "classic"}   # Reloaded progress: the furthest level reached; "pick" = the Landing switch
var mode_switch: Control     # Landing: Classic / Reloaded slider (owner 2026-12-09)
var play_level := 1
var toast := ""
var toast_t := 0.0
var skin := "classic"

func _ready() -> void:
	preload("res://scripts/games/sky_hop/sky_hop_i18n.gd").install(self)
	Orientation.lock_portrait()   # portrait-only ok: a wide window centres the climb; looked at in 1280x720 on 2026-12-24
	engine = ShEngine.new()
	tower = Tower.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		hopper_set = clampi(int(look.get("hopper", 0)), 0, HOPPERS.size() - 1)
	var m = get_node_or_null("/root/Music")   # apps before v0.33 play none
	if m:
		m.play("lively", self, 0, 1.5)
	_load_rl()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("sky_hop", RL_PATH, _rl_score, _on_cloud_progress)
		add_child(cloud)
	_build_ui()
	engine.reset()

func _load_rl() -> void:
	var d = SaveUtil.read(RL_PATH)
	if d is Dictionary:
		rl["level"] = maxi(1, int(d.get("level", 1)))
		rl["pick"] = "reloaded" if str(d.get("pick", "classic")) == "reloaded" else "classic"

func _write_rl() -> void:
	SaveUtil.write(RL_PATH, rl)
	if cloud:
		cloud.saved()

## Cloud save: the further Reloaded level wins.
func _rl_score(d: Dictionary) -> int:
	return int(d.get("level", 1))

func _on_cloud_progress() -> void:
	_load_rl()
	if mode_switch:
		mode_switch.set_meta("knob", 0.0 if rl.pick == "classic" else 1.0)
		mode_switch.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	# Reloaded: the 3D tower behind the HUD (hidden in Classic).
	view_box = SubViewportContainer.new()
	view_box.stretch = true
	view_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_box.visible = false
	add_child(view_box)
	view_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	Warm.smooth(vp)   # (until 2026-12-31 MSAA 2X on weak Intel chips too: a first start stood still 40-50 s)
	view_box.add_child(vp)
	world = World.new()
	vp.add_child(world)
	world.setup(tower)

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
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.add_theme_color_override("font_color", HOPPER.lerp(Color.WHITE, 0.6))
	score_label.add_theme_color_override("font_outline_color", Color(HOPPER, 0.5))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(76, 0)
	bar.add_child(spacer)

	var fm := MarginContainer.new()
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_bottom", 20)
	root.add_child(fm)
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	fm.add_child(field)

	end_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _again})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_find_over_buttons()
	_bare_dialog()
	win_dialog = UI.build_dialog("", [
		{"text": tr("▶ Next level"), "action": _next_level},
		{"text": tr("Play Again"), "action": _again},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(win_dialog)
	for b in win_dialog.get_meta("message_label").get_parent().get_children().filter(func(c): return c is Button).slice(1):
		HomeKit.bare_button(b, Color.WHITE)   # §19f: only Next level keeps its box

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S2 Center Ring; colours analogous sky blue/blue/aqua.
		"landing": "ring",
		"ring_foot": 128.0,   # the Classic / Reloaded switch
		"landing_style": MenuStyles,
		"title_font": "res://games/sky_hop/title.ttf",
		"title_colors": [Color("6ad4ff"), Color("3e9cff"), Color("3effd4")],
		"landing_colors": [Color("0a1a3a"), Color("1a3a6a")],
		"menu_color": Color("6ad4ff"),
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "cloud", "play_color": Color("e8f4ff"),  # STANDARDS §9.8a
		"accent": HOPPER,
		"subtitle": "Bounce up and up. Hold a side of the screen to steer.",
		"logo": _draw_home_logo,
		# One PLAY: the slider under the title picks Classic or 🗼 Reloaded (owner 2026-12-09;
		# Reloaded used to be its own row: "play": [{"text": "🗼  Reloaded", ... _start_reloaded}]).
		"modes": [{"text": "▶  " + tr("Play"), "sub": "How high can you hop?", "action": _play_picked}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_hopper_options,
		# (until 2026-12-24: "helps": [{"text": "🚀 Super jump", "how": "Launches you up like a spring, even in mid-air.", "action": _help_jump}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After a fall ends your climb, a new ledge catches you and you hop on from there (Reloaded: three hearts on the last stone). Once a climb. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	_build_mode_switch()
	warm = Warm.new()
	add_child(warm)
	warm.card({"title": tr("Getting the tower ready…"), "color": Color("6ad4ff"), "dark": Color("0a1a3a"), "font": load("res://games/sky_hop/title.ttf")}, home)
	warm.ahead(PLAIN, _ahead_steps, func(): return world, func() -> bool: return not started and rl.pick == "reloaded")
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # right of the score
	add_child(drawer)

# ---------- Landing: Classic / Reloaded slider ----------

## A two-sided pill on the Landing (only there): the knob slides to the picked side.
## Tap anywhere on it, or drag/swipe, to switch. Kept in RL_PATH ("pick").
func _build_mode_switch() -> void:
	var host: Control = home.get("home") as Control
	if host == null:
		host = home
	mode_switch = Control.new()
	mode_switch.custom_minimum_size = Vector2(380, 74)   # (was 460: it ran under the Skull Mode badge)
	mode_switch.mouse_filter = Control.MOUSE_FILTER_STOP
	mode_switch.set_meta("knob", 0.0 if rl.pick == "classic" else 1.0)
	host.add_child(mode_switch)
	mode_switch.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	mode_switch.offset_left = -190
	mode_switch.offset_right = 190
	mode_switch.offset_top = -SWITCH_BOTTOM - 74
	mode_switch.offset_bottom = -SWITCH_BOTTOM
	mode_switch.draw.connect(_draw_mode_switch)
	mode_switch.gui_input.connect(_on_switch_input)

const SWITCH_BOTTOM := 150.0

func _on_switch_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var pick := "reloaded" if rl.pick == "classic" else "classic"
		# A tap on one side picks that side (a tap on the picked side flips it).
		var side := "reloaded" if event.position.x > mode_switch.size.x / 2.0 else "classic"
		if side != rl.pick:
			pick = side
		_set_pick(pick)
		mode_switch.accept_event()

func _set_pick(pick: String) -> void:
	if pick == rl.pick:
		return
	rl["pick"] = pick
	_write_rl()
	_sfx("tap")
	var tw := mode_switch.create_tween()
	tw.tween_method(func(v: float) -> void:
		mode_switch.set_meta("knob", v)
		mode_switch.queue_redraw(), float(mode_switch.get_meta("knob")), 0.0 if pick == "classic" else 1.0, 0.18)

func _draw_mode_switch() -> void:
	var sz := mode_switch.size
	var r := sz.y / 2.0
	var k: float = mode_switch.get_meta("knob")
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.02, 0.06, 0.16, 0.82)
	track.border_color = Color(HOPPER, 0.9)
	track.set_border_width_all(3)
	track.set_corner_radius_all(int(r))
	mode_switch.draw_style_box(track, Rect2(Vector2.ZERO, sz))
	var half := sz.x / 2.0
	var knob := StyleBoxFlat.new()
	knob.bg_color = Color("3e9cff").lerp(Color("ffb21e"), k)
	knob.set_corner_radius_all(int(r - 6))
	mode_switch.draw_style_box(knob, Rect2(Vector2(6 + k * (half - 6), 6), Vector2(half - 6, sz.y - 12)))
	var font := get_theme_default_font()
	var fs := 26
	var names := [tr("Classic"), "🗼 " + tr("Reloaded")]
	for i in 2:
		var on := (i == 0 and k < 0.5) or (i == 1 and k >= 0.5)
		var w := font.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := Vector2(i * half + (half - w) / 2.0, r + fs * 0.36)
		mode_switch.draw_string_outline(font, pos, names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.7))
		mode_switch.draw_string(font, pos, names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if on else Color(1, 1, 1, 0.55))
	# Under the pill: what PLAY will do.
	var sub: String = tr("How high can you hop?") if k < 0.5 else tr("Level %d") % int(rl.level) + " · " + tr(str(Tower.theme_of(int(rl.level)).name))
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	mode_switch.draw_string_outline(font, Vector2((sz.x - sw) / 2.0, sz.y + 28), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.8))
	mode_switch.draw_string(font, Vector2((sz.x - sw) / 2.0, sz.y + 28), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.85))

func _play_picked() -> void:
	if rl.pick == "reloaded":
		_start_reloaded()
	else:
		_new_game()

# ---------- game flow ----------

func _new_game() -> void:
	mode = "classic"
	_begin()

func _start_reloaded() -> void:
	if warm.first(_start_reloaded):
		return
	mode = "reloaded"
	play_level = int(rl.level)
	_begin()

func _next_level() -> void:
	mode = "reloaded"
	play_level = int(tower.level) + 1
	_begin()

## Play Again / Restart: the same mode (Reloaded: the same level).
func _again() -> void:
	if mode == "reloaded":
		play_level = int(tower.level)
	_begin()

func _begin() -> void:
	SaveUtil.delete(SAVE_PATH)
	helped = false
	view_box.visible = mode == "reloaded"
	var rf := get_node_or_null("RetroFilter") as CanvasItem
	if rf:
		rf.visible = false   # Classic too since 2026-12-24 (was: mode != "reloaded")
	if mode == "reloaded":
		tower.reset(play_level)
		_apply_hopper()
		world.build()
		warm.take(world, [view_box.get_child(0)])
		if info and info.has_method("level_start"):
			info.level_start(play_level)   # STANDARDS §6b: fails on this level, shown when it is cleared
		_show_toast(tr(str(Tower.theme_of(tower.level).name)) + " · " + tr("Level %d") % tower.level)
	else:
		warm.stop()
		engine.reset()
	started = true
	steer = 0.0
	toast_t = 0.0
	end_dialog.visible = false
	win_dialog.visible = false
	_update_score()

## First start only (warm_start.gd): the tower PLAY would begin, built behind the menu.
func _ahead_steps() -> Array:
	return [func() -> void:
		tower.reset(int(rl.level))
		_apply_hopper(), world.build]

func _update_score() -> void:
	if mode == "reloaded":
		var t := tr("Level %d") % tower.level + "  " + "❤".repeat(maxi(0, tower.hearts)) + "  ◎ %d" % tower.coins
		if tower.shield:
			t += " 🛡"
		score_label.text = t
	else:
		score_label.text = str(engine.score())

func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		steer = (-1.0 if event.position.x < field.size.x / 2.0 else 1.0) if event.pressed else 0.0
	elif event is InputEventMouseMotion and steer != 0.0:
		steer = -1.0 if event.position.x < field.size.x / 2.0 else 1.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_A]:
			key_steer = -1.0 if event.pressed else (0.0 if key_steer < 0.0 else key_steer)
		elif event.keycode in [KEY_RIGHT, KEY_D]:
			key_steer = 1.0 if event.pressed else (0.0 if key_steer > 0.0 else key_steer)

func _process(delta: float) -> void:
	if not started or warm.busy:
		return
	delta = minf(delta, 0.04)
	var s: float = steer if steer != 0.0 else key_steer
	if s != 0.0:
		face = s
	# The kit's Classic retro filter snaps colours to flat arcade tones (it washed the
	# 3D sky out): Reloaded plays without it, like Sky Strike RELOADED.
	var rf := get_node_or_null("RetroFilter") as CanvasItem
	if rf:
		rf.visible = false
	if mode == "reloaded":
		_process_reloaded(delta, s)
		return
	var ev: Array = engine.step(delta, s)
	squash = maxf(0.0, squash - delta * 4.0)
	for e in ev:
		match e:
			"bounce":
				squash = 0.35
				_sfx("jump")
			"spring":
				squash = 0.5
				_sfx("powerup")
			"crumble":
				SoundLib.play(self, "impact/plank_medium", -4.0)
			"over":
				_game_over()
	score_label.text = str(engine.score())
	field.queue_redraw()

func _process_reloaded(delta: float, s: float) -> void:
	toast_t = maxf(0.0, toast_t - delta)
	for e in tower.step(delta, s):
		match e:
			"bounce":
				world.bounce()
				SoundLib.play(self, "impact/footstep_grass", -8.0)
			"spring":
				world.bounce()
				world.flash_mushroom(tower.last_land)
				_sfx("powerup")
			"crumble":
				SoundLib.play(self, "impact/plank_medium", -4.0)
			"coin":
				SoundLib.play(self, "reward/coin_short", -6.0)
			"hurt", "fall":
				SoundLib.play(self, "impact/metal_medium" if e == "hurt" else "impact/soft_medium", -2.0)
				_vibrate(80)
				_show_toast(tr("Ouch!") if e == "hurt" else tr("You fell!"))
			"shield":
				_sfx("powerup")
				_show_toast(tr("🛡 Shield saved you!"))
			"win":
				_level_won()
			"over":
				_game_over()
			_:
				if str(e).begins_with("power:"):
					SoundLib.play(self, "reward/powerup", -4.0)
					_show_toast(tr(POWER_NAMES.get(str(e).substr(6), "")))
	world.update(delta)
	_update_score()
	field.queue_redraw()

func _show_toast(t: String) -> void:
	toast = t
	toast_t = 1.6

func _level_won() -> void:
	started = false
	steer = 0.0
	var lv: int = tower.level
	if lv + 1 > int(rl.level):
		rl["level"] = lv + 1
		_write_rl()
	var msg := tr("Level %d cleared!") % lv + "\n" + tr("Rings: %d") % tower.coins + "\n" + tr("Score: %d") % tower.score()
	if info:
		info.add("Towers climbed")
		info.celebrate(tr("Level %d cleared!") % lv)
		if helped:
			msg += _helped_note()   # the next level opens, the records stay
		else:
			info.high("Best level (Reloaded)", lv)
			if info.high("Best score", tower.score()):
				msg += "\n" + tr("New best!")
	_sfx("win")
	win_dialog.get_meta("message_label").text = msg
	win_dialog.visible = true
	world.update(0.016)

func _vibrate(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("vibrate"):
		st.vibrate(ms)

func _game_over() -> void:
	started = false
	steer = 0.0
	SaveUtil.delete(SAVE_PATH)
	var sc: int = tower.score() if mode == "reloaded" else engine.score()
	var msg := tr("Height: %d") % engine.score()
	if mode == "reloaded":
		msg = tr("Out of hearts!") + "\n" + tr("Level %d: %d%% of the tower") % [tower.level, int(tower.progress() * 100.0)]
	msg += _helped_note()
	if info and not helped:   # a climb with a Continue never reaches a record: counted at its first end
		if mode == "reloaded" and info.has_method("fail"):
			info.fail()
		info.add("Games played")
		if info.high("Best score", sc):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	_sfx("lose")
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
			if not first and not c.has_meta("sh_bare"):
				c.set_meta("sh_bare", true)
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
	return not helped and (tower.over if mode == "reloaded" else engine.over)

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
		_again()

func _on_over_second() -> void:
	if _can_continue():
		_again()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	end_dialog.get_meta("message_label").text = tr("Height: %d") % engine.score() if mode != "reloaded" else tr("Out of hearts!")   # room for the lines above
	over_second.visible = false
	end_dialog.visible = true

## A new ledge (Reloaded: three hearts on the last stone), and up again. Once a climb.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	if mode == "reloaded":
		tower.revive()
	else:
		engine.revive()
	helped = true
	started = true
	steer = 0.0
	end_dialog.visible = false
	_sfx("powerup")
	_update_score()
	_save_game()
	return true

# ---------- looks ----------

func _hopper_color() -> Color:
	return HOPPERS[hopper_set][1] if HomeKit.full_access() else HOPPER

func _apply_hopper() -> void:
	world.set_scarf(HOPPERS[hopper_set][1] if hopper_set > 0 and HomeKit.full_access() else null)
	field.queue_redraw()

func _add_hopper_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Hopper"))
	var names: Array = []
	for i in HOPPERS.size():
		names.append(HOPPERS[i][0] if sub or i == 0 else "★ " + tr(HOPPERS[i][0]))
	body.add_child(home.choice_row(names, hopper_set if sub else 0, _on_hopper_set))

func _on_hopper_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_hopper_set.bind(i))
		return
	hopper_set = i
	SaveUtil.write(LOOK_PATH, {"hopper": i})
	_apply_hopper()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game)

func review_reloaded() -> void:
	home.play_now(_start_reloaded)

func review_win() -> void:
	tower.won = true
	_level_won()

func review_over() -> void:
	engine.best = 846
	engine.over = true
	_game_over()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- drawing ----------

static var _disc_tex: GradientTexture2D
static var _skull_img: ImageTexture

static func _disc() -> Texture2D:
	if _disc_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_disc_tex = GradientTexture2D.new()
		_disc_tex.gradient = g
		_disc_tex.fill = GradientTexture2D.FILL_RADIAL
		_disc_tex.fill_from = Vector2(0.5, 0.5)
		_disc_tex.fill_to = Vector2(1.0, 0.5)
		_disc_tex.width = 64
		_disc_tex.height = 64
	return _disc_tex

func _dot(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect(_disc(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

## A skull in white and greys, tinted when drawn: a round head, a jaw, sockets, a nose and teeth.
static func _skull_tex() -> Texture2D:
	if _skull_img == null:
		var n := 96
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var q := Vector2(x + 0.5, y + 0.5) / n - Vector2(0.5, 0.5)
				var head := (q - Vector2(0, -0.07)).length() / 0.41
				var jaw := maxf(absf(q.x) / 0.24, absf(q.y - 0.24) / 0.22)
				var d := minf(head, jaw)
				if d > 1.0:
					continue
				var v := 0.72 + 0.28 * clampf(0.5 - (q.x + q.y) * 0.9, 0.0, 1.0)
				var eye := Vector2((absf(q.x) - 0.165) / 0.115, (q.y + 0.03) / 0.125).length()
				var nose := Vector2(q.x / 0.05, (q.y - 0.15) / 0.065).length()
				var teeth := 1.0 if q.y > 0.29 and absf(q.x) < 0.2 and fposmod(q.x + 0.015, 0.1) < 0.03 else 0.0
				v = lerpf(v, 0.06, maxf(maxf(1.0 - smoothstep(0.85, 1.05, eye), 1.0 - smoothstep(0.8, 1.1, nose)), teeth))
				img.set_pixel(x, y, Color(v, v, v, 1.0 - smoothstep(0.95, 1.0, d)))
		_skull_img = ImageTexture.create_from_image(img)
	return _skull_img

func _scale() -> float:
	return minf(field.size.x / ShEngine.WIDTH, field.size.y / ShEngine.VIEW_H)

func _to_screen(x: float, y: float) -> Vector2:
	var k := _scale()
	var ox := (field.size.x - ShEngine.WIDTH * k) / 2.0
	return Vector2(ox + x * k, field.size.y - (y - engine.cam) * k)

func _draw_field() -> void:
	if mode == "reloaded":
		_draw_reloaded_hud()
		return
	var k := _scale()
	# The sky darkens as you climb: evening blue at the foot, space from 2000 up.
	var up := clampf(engine.cam / 2000.0, 0.0, 1.0)
	var low := Color("2b1450") if skin == "voodoo" else Color("1c4a8c")
	var high := Color("0d0420") if skin == "voodoo" else Color("0a1c44")
	low = low.lerp(Color("0a0a22"), up)
	high = high.lerp(Color("02030c"), up)
	field.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(field.size.x, 0), field.size, Vector2(0, field.size.y)]),
		PackedColorArray([high, high, low, low]))
	for i in 46:   # stars drift down slowly, clouds faster, both from fixed numbers
		var sx := fposmod(sin(i * 12.9898) * 43758.5453, 1.0) * field.size.x
		var sy := fposmod(sin(i * 78.233) * 12543.123 + engine.cam * 0.0006, 1.0) * field.size.y
		_dot(field, Vector2(sx, sy), 2.0 + i % 3, Color(1, 1, 1, 0.25 + 0.55 * up))
	for i in 7:
		var cx := fposmod(i * 0.41, 1.0) * field.size.x
		var cy := (fposmod(i * 0.29 + engine.cam * 0.0022, 1.3) - 0.15) * field.size.y
		for j in 3:
			_dot(field, Vector2(cx + (j - 1) * k * 9.0, cy - (k * 2.5 if j == 1 else 0.0)), k * (11.0 if j == 1 else 8.0), Color(1, 1, 1, 0.12 * (1.0 - up)))
	# A window wider than the climb: the outside is darker, so you see where the sides wrap.
	var edge := (field.size.x - ShEngine.WIDTH * k) / 2.0
	if edge > 4.0:
		for x in [0.0, field.size.x - edge]:
			field.draw_rect(Rect2(x, 0, edge, field.size.y), Color(0, 0, 0, 0.38))
		for x in [edge, field.size.x - edge]:
			field.draw_line(Vector2(x, 0), Vector2(x, field.size.y), Color(HomeKit.BLUE, 0.5), 2.0)
	# Height marks every 100.
	var font := ThemeDB.fallback_font
	var mark: float = floor(engine.cam / 100.0) * 100.0
	while mark < engine.cam + ShEngine.VIEW_H * 1.2:
		var y := _to_screen(0, mark).y
		field.draw_line(Vector2(0, y), Vector2(field.size.x, y), Color(HomeKit.BLUE, 0.12), 1.0)
		field.draw_string(font, Vector2(6, y - 4), str(int(mark)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(HomeKit.DIM, 0.5))
		mark += 100.0
	for p in engine.platforms:
		if p.gone:
			continue
		var a := _to_screen(p.x, p.y)
		var b := _to_screen(p.x + ShEngine.PLAT_W, p.y)
		var col: Color = KIND_COLORS[p.kind]
		if p.kind == "crumble":
			for i in 3:
				var t0 := i / 3.0 + 0.03
				var t1 := (i + 1) / 3.0 - 0.03
				HomeKit.glow_line(field, a.lerp(b, t0), a.lerp(b, t1), col, k * 1.2)
		else:
			HomeKit.glow_line(field, a, b, col, k * 1.4)
		if p.kind == "spring":
			var m := a.lerp(b, 0.5)
			HomeKit.glow_polyline(field, PackedVector2Array([m + Vector2(-k * 2, 0), m + Vector2(-k, -k * 2), m + Vector2(k, -k), m + Vector2(k * 2, -k * 3)]), col, 1.5)
	var hp := _to_screen(engine.px, engine.py)
	_draw_hopper(field, hp, k, squash, face)
	# Also draw it on the other side while it wraps past an edge.
	if engine.px < 5.0:
		_draw_hopper(field, _to_screen(engine.px + ShEngine.WIDTH, engine.py), k, squash, face)
	elif engine.px > ShEngine.WIDTH - 5.0:
		_draw_hopper(field, _to_screen(engine.px - ShEngine.WIDTH, engine.py), k, squash, face)
	if started and engine.best < 20.0:
		field.draw_string(font, Vector2(0, field.size.y * 0.3), tr("Hold left or right to steer"), HORIZONTAL_ALIGNMENT_CENTER, field.size.x, 26, HomeKit.DIM)

## Reloaded HUD over the 3D view: height bar on the right, power-up timers, toast.
func _draw_reloaded_hud() -> void:
	var font := ThemeDB.fallback_font
	var s := field.size
	var bar := Rect2(s.x - 26, s.y * 0.12, 12, s.y * 0.6)
	field.draw_rect(bar, Color(0, 0, 0, 0.35))
	var f: float = tower.progress()
	field.draw_rect(Rect2(bar.position.x, bar.end.y - bar.size.y * f, bar.size.x, bar.size.y * f), Color("ffcf3a"))
	field.draw_string(font, Vector2(bar.position.x - 40, bar.position.y - 8), "🏁", HORIZONTAL_ALIGNMENT_CENTER, 90, 26)
	var y := s.y * 0.12
	for p in [["feather", tower.feather, Tower.FEATHER_T], ["magnet", tower.magnet, Tower.MAGNET_T]]:
		if float(p[1]) > 0.0:
			var col: Color = World.POWER_COL[p[0]]
			field.draw_string(font, Vector2(14, y + 24), "🪶" if p[0] == "feather" else "🧲", HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
			field.draw_rect(Rect2(50, y + 10, 90 * float(p[1]) / float(p[2]), 10), col)
			y += 36
	if toast_t > 0.0:
		var a := clampf(toast_t / 0.4, 0.0, 1.0)
		field.draw_string_outline(font, Vector2(0, s.y * 0.3), toast, HORIZONTAL_ALIGNMENT_CENTER, s.x, 40, 10, Color(0, 0, 0, 0.6 * a))
		field.draw_string(font, Vector2(0, s.y * 0.3), toast, HORIZONTAL_ALIGNMENT_CENTER, s.x, 40, Color(1, 1, 1, a))
	if started and tower.best < 3.0 and tower.level == 1:
		field.draw_string_outline(font, Vector2(0, s.y * 0.85), tr("Hold left or right to run round the tower"), HORIZONTAL_ALIGNMENT_CENTER, s.x, 26, 8, Color(0, 0, 0, 0.6))
		field.draw_string(font, Vector2(0, s.y * 0.85), tr("Hold left or right to run round the tower"), HORIZONTAL_ALIGNMENT_CENTER, s.x, 26, Color.WHITE)

func _draw_hopper(c: CanvasItem, feet: Vector2, k: float, sq: float, dir: float) -> void:
	var w := k * 4.5 * (1.0 + sq * 0.5)
	var h := k * 5.5 * (1.0 - sq * 0.4)
	var center := feet - Vector2(0, h)
	if skin == "voodoo":   # a hopping skull
		var r := maxf(w, h) * 1.15
		_dot(c, center, r * 1.7, Color(_hopper_color(), 0.3))
		c.draw_texture_rect(_skull_tex(), Rect2(center - Vector2(r, r * h / w), Vector2(r, r * h / w) * 2.0), false, _hopper_color().lerp(Color.WHITE, 0.55))
		return
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(center + Vector2(cos(a) * w, sin(a) * h))
	c.draw_colored_polygon(pts, _hopper_color().darkened(0.25))
	HomeKit.glow_polyline(c, pts, _hopper_color(), 2.0, true)
	for sx in [-0.35, 0.35]:
		var e := center + Vector2(w * sx + dir * w * 0.15, -h * 0.2)
		c.draw_circle(e, k * 1.1, Color.WHITE)
		c.draw_circle(e + Vector2(dir * k * 0.4, 0), k * 0.5, Color(0.05, 0.05, 0.15))

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 32.0, 5.0)
	var o := c.size / 2.0
	for p in [[-14.0, 14.0, "plain"], [6.0, 2.0, "spring"], [-6.0, -12.0, "move"]]:
		HomeKit.glow_line(c, o + Vector2(p[0] * k, p[1] * k), o + Vector2((p[0] + 16.0) * k, p[1] * k), KIND_COLORS[p[2]], k * 1.3)
	_draw_hopper(c, o + Vector2(14 * k, -2 * k), k, 0.0, -1.0)
	for i in 3:
		c.draw_circle(o + Vector2((10 - i * 4) * k, (4 + i * 3) * k), k * 0.6, Color(HOPPER, 0.5 - i * 0.12))

# ---------- pause / save ----------

func _on_pause() -> void:
	steer = 0.0
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	# Reloaded keeps only the level reached (RL_PATH): a level restarts from its foot.
	if not started or engine.over or mode == "reloaded":
		return
	SaveUtil.write(SAVE_PATH, {"px": engine.px, "py": engine.py, "vy": engine.vy, "cam": engine.cam, "best": engine.best,
		"top": engine.top_y, "platforms": engine.platforms, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Height: %d") % int(d.get("best", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	_new_game()
	if d == null or d.get("platforms", []).is_empty():
		return
	helped = bool(d.get("helped", false))
	engine.px = float(d.px)
	engine.py = float(d.py)
	engine.vy = float(d.vy)
	engine.cam = float(d.cam)
	engine.best = float(d.best)
	engine.top_y = float(d.top)
	engine.platforms = []
	for p in d.platforms:
		engine.platforms.append({"x": float(p.x), "y": float(p.y), "kind": str(p.kind), "dx": float(p.dx), "gone": bool(p.gone)})
	score_label.text = str(engine.score())

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- skins / options ----------

func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_voodoo(name_ == "voodoo")
		_apply_hopper()
		if started and mode == "reloaded":
			warm.take(world, [view_box.get_child(0)])

func _current_skin() -> String:
	return skin

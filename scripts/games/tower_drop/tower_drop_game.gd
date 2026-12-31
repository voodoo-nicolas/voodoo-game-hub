extends Control

const IntroFilm = preload("res://scripts/games/tower_drop/intro_film.gd")

## Tower Drop: tap to slam the ball through the sliding trapdoors before the
## crusher comes down. Own design (2026-11-30).
## Renamed Ball Drop (owner 2026-12-01; id stays tower_drop). Same day: drag or
## arrow keys move the ball left/right (a tap without a drag still slams);
## 🌀 Reloaded mode (3D screw pillar, levels, gaps and traps:
## tower_drop_helix.gd + tower_drop_world.gd); 🛒 Shop (ball skins, Jump Power,
## Ball Speed) paid with 🪙 earned in both modes.
## 2026-12-29 (owner: "expand this game, work on the graphics"): Reloaded is eight worlds of ten levels with crystals and
## three stars a level, 🌀 The Abyss (no end, a laser grid behind the ball), a level map, more balls and trails.
## Classic keeps its old look, rules and controls (owner: Classic stays classic). Modes: "classic", "reloaded", "abyss" (_is_3d()).
## Landing menu style: S4 Monument ("monument", docs/MENU_STYLES.md): a tall tower
## under a big title; the two games before used the marquee and the split.

const TdEngine = preload("res://scripts/games/tower_drop/tower_drop_engine.gd")
const Helix = preload("res://scripts/games/tower_drop/tower_drop_helix.gd")
const World = preload("res://scripts/games/tower_drop/tower_drop_world.gd")
const Looks = preload("res://scripts/games/tower_drop/tower_drop_looks.gd")
const LevelMap = preload("res://scripts/games/tower_drop/tower_drop_levels.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/tower_drop/menu_styles.gd")
const HomeKit = preload("res://scripts/games/tower_drop/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/tower_drop/tower_drop_help.gd")
const PROGRESS_PATH := "user://tower_drop_progress.json"
## Recorded sounds from the shared library (bounces, smashes, spikes); whooshes and wins stay synth.
const SoundLib = preload("res://scripts/games/tower_drop/sound_lib.gd")
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [2026-12-02] STANDARDS §18; APK-side, load() guarded
const GOLD := Color("ffd23d")
const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const FLOOR_GAP := 0.2      # floor spacing, in screen heights
const DRAG_START := 14.0    # px a press must move sideways before it is a drag, not a slam
const KEY_SPEED := 0.9      # tower widths per second with the arrow keys

var info = null
var home
var engine
var started := false
var diff := 1
var skin := "classic"
var clock := 0.0
var fall := 0.0             # 1 -> 0 while the ball drops to the next floor
var squash := 0.0
var shake := 0.0
var popup := ""
var popup_t := 0.0
var shield := false
var helped := false          # ❤ Continue was used in this run: it raises no record
var run_paid := 0            # coins this run has paid so far
var floors_counted := 0      # floors already in the "Floors dropped" stat
var cont_btn: Button
var again_btn: Button
var shop_note: Label
var mode := "classic"       # "classic", "reloaded" or "abyss"
var helix
var world
var view_box: SubViewportContainer
var cloud: Node = null
var progress := {}          # wallet, earned, ball, owned, up, level (Reloaded), best_level
var press_pos := Vector2.ZERO
var pressing := false
var dragging := false
var last_reward := 0
var hint := ""               # one line at the foot of the screen, gone after hint_t seconds
var hint_t := 0.0
var status_label: Label      # hearts, crystals, shield under the bar
var view_port: SubViewport

var field: Control
var score_label: Label
var end_dialog: Control
var win_dialog: Control      # Reloaded level cleared: a small card, ▶ Next level first (owner 2026-12-04)
var mode_switch: CheckButton # Landing: Classic ◀▶ Reloaded (Reloaded is the default)
var play_level := 0          # Reloaded: the level to play next (0 = the furthest one)

func _ready() -> void:
	preload("res://scripts/games/tower_drop/tower_drop_i18n.gd").install(self)
	IntroFilm.maybe_play(self, "tower_drop", "res://games/tower_drop/intro.ogv")   # owner 2026-12-10: opened from the hub only
	Orientation.lock_portrait()
	engine = TdEngine.new()
	engine.reset(3, diff)
	helix = Helix.new()
	helix.reset(1)
	_load_progress()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("tower_drop", PROGRESS_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	_build_ui()
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	view_box = SubViewportContainer.new()
	view_box.stretch = true
	view_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_box.visible = false
	add_child(view_box)
	view_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52: every 3D game died
	# ~2 s into play; off = no crash, checked on the phone 2026-12-13), so those phones go without it.
	var msaa_gpu := RenderingServer.get_video_adapter_name()
	vp.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in msaa_gpu and msaa_gpu.to_int() < 700) or World.is_weak() else Viewport.MSAA_2X
	view_port = vp
	view_box.resized.connect(_fit_view)
	view_box.add_child(vp)
	world = World.new()
	vp.add_child(world)
	world.setup(helix)
	field = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	add_child(field)
	_apply_ball()
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	_bare(pause_btn, Color.WHITE)
	bar.add_child(pause_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(76, 0)
	bar.add_child(spacer)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 26)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_label)
	status_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	status_label.offset_top = 130
	for l in [score_label, status_label]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))

	end_dialog = UI.build_dialog("", [
		{"text": "❤", "action": _on_continue},
		{"text": tr("Play again"), "action": _again},
		{"text": tr("🛒 Shop"), "action": _open_shop},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	win_dialog = _make_win_dialog()
	add_child(win_dialog)
	for d in [end_dialog, win_dialog]:   # §19f: one box a card, the main step
		var bs: Array = (d.get_meta("message_label") as Control).get_parent().get_children().filter(func(n): return n is Button)
		if d == end_dialog:
			cont_btn = bs.pop_front()
			again_btn = bs[0]
		for k in range(1, bs.size()):
			_bare(bs[k], Color.WHITE)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Owner's neon picture (2026-12-02), title painted in it. Was: the "monument" menu style.
		# "landing": "monument",
		# "landing_style": MenuStyles,
		"art": "res://games/tower_drop/landing_bg.jpg",
		"art_title": [0.0, 0.1],
		"title": HELP.TITLE,
		"art_only_title": true,   # the painted title is the title, in every window
		"compact": true,
		"title_colors": [Color("ff9a3d"), Color("ffd23d"), Color("ff5c3d")],
		"landing_colors": [Color("140a06"), Color("2a160c")],
		"menu_color": Color("ffb43c"),
		"help": HELP,
		"info": info,
		"play_look": "hud", "play_color": Color("d63be8"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Steer, slam through the trapdoors, beat the crusher.",
		# "logo": _draw_home_logo,
		# Owner 2026-12-04: Reloaded is the default -- one ▶ Play with a Classic / Reloaded switch.
		"modes_was": [
			{"text": "▶  " + tr("Easy"), "action": _start.bind(0)},
			{"text": "▶  " + tr("Normal"), "action": _start.bind(1)},
			{"text": "▶  " + tr("Hard"), "action": _start.bind(2)},
			# Reloaded moved to the front page (owner 2026-12-02):
			# {"text": "🌀  " + tr("Reloaded"), "sub": "Levels down a 3D screw pillar", "action": _start_reloaded},
		],
		# "play": [{"text": "🌀  " + tr("Reloaded"), "sub": "Levels down a 3D screw pillar", "action": _start_reloaded}],
		"play": [{"text": "▶  " + tr("Play"), "action": _play_chosen}],
		"more": [["🗺 Levels", GOLD, _open_levels], ["🌀 The Abyss", GOLD, _open_abyss], ["🛒 Shop", GOLD, _open_shop]],
		"restart": _again,
		"options_controls": _add_game_options,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"records": true,
		# One help (money model, owner 2026-12-23). Until 2026-12-24: ❤ Extra heart, ⏫ Push back (the crusher two floors up) and 🛡 Shield (the next spikes or trap do nothing).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "When a run ends, carry on from the same floor: the crusher goes back up and you have a heart (Reloaded: one heart on the same ring). Once a run. Your records stay as they were before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best floors",
	})
	add_child(home)
	home.resized.connect(_fit_art)
	_fit_art.call_deferred()
	for b in home.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("←"):   # its box covered the painted title
			_bare(b, Color.WHITE)
	home.track_help_button(cont_btn, "❤ Continue")
	_add_mode_switch()
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

func _start(d: int) -> void:
	diff = d
	mode = "classic"
	_new_game()

func _start_reloaded() -> void:
	mode = "reloaded"
	play_level = 0
	_new_game()

## 🌀 The Abyss: rings without end.
func _open_abyss() -> void:
	home.play_now(_start_abyss)

func _start_abyss() -> void:
	mode = "abyss"
	_new_game()

func _is_3d() -> bool:
	return mode != "classic"

func _fit_view() -> void:
	if world and view_port:
		world.fit_view(view_port, view_box.size)

## ▶ Play: the mode on the switch (Classic plays Normal).
func _play_chosen() -> void:
	if bool(progress.get("classic", false)):
		_start(1)
	else:
		_start_reloaded()

## Level cleared: on to the next one.
func _next_level() -> void:
	mode = "reloaded"
	play_level = int(helix.level) + 1
	_new_game()

func _replay_level() -> void:
	mode = "reloaded"
	play_level = int(helix.level)
	_new_game()

## Play again / Restart: the same mode; in Reloaded the level you are on (the next one after a clear).
func _again() -> void:
	if mode == "reloaded" and started:
		play_level = int(helix.level)   # Restart from the pause menu: this level again
	_new_game()

func _new_game() -> void:
	view_box.visible = _is_3d()
	for l in [score_label, status_label]:   # readable over the 3D worlds; Classic keeps its plain line
		l.add_theme_constant_override("outline_size", 8 if _is_3d() else 0)
	popup_t = 0.0
	hint_t = 0.0
	if _is_3d():
		if mode == "abyss":
			helix.reset_endless(0, _up("jump"))
		else:
			var lv := play_level if play_level > 0 else int(progress.get("level", 1))
			helix.reset(lv, _up("jump"))
			if info and info.has_method("level_start"):
				info.level_start(lv)
		helix.magnet = _up("magnet")
		_apply_ball()
		world.rebuild()
		_fit_view()
		_enter_world(mode == "abyss" or (int(helix.level) - 1) % Helix.PER_WORLD == 0)
	else:
		engine.reset(0, diff)
		_music("lively")
	started = true
	helped = false
	run_paid = 0
	floors_counted = 0
	last_reward = 0
	pressing = false
	fall = 0.0
	end_dialog.visible = false
	win_dialog.visible = false
	_update()

func _eng():
	return helix if _is_3d() else engine

## A world begins: its name, what is new in it, its music.
func _enter_world(first: bool) -> void:
	var d: Dictionary = Looks.WORLDS[int(helix.world)]
	_music(str(d.music))
	if first:
		popup = tr(str(d.name))
		popup_t = 1.6
	if first or int(helix.level) == 1:
		hint = tr(str(d.hint))
		hint_t = 6.0

## The title is painted at the top of the key art: in a wide window the kit's centred crop cut it
## off and the menu column stood on it. There the picture hangs from the top edge beside the column.
var art_fade: TextureRect

func _fit_art() -> void:
	var left := 0.0
	if home.size.x > home.size.y * 1.2:
		for b in home.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("▶"):
				left = (b as Control).get_global_rect().end.x - home.global_position.x
				break
	for t in home.find_children("*", "TextureRect", true, false):
		var tex: Texture2D = (t as TextureRect).texture
		if tex == null or tex.resource_path != "res://games/tower_drop/landing_bg.jpg":
			continue
		var ts := tex.get_size()
		var w: float = home.size.x - left
		var k: float = maxf(w / ts.x, home.size.y / ts.y)
		t.set_anchors_preset(Control.PRESET_TOP_LEFT)
		t.position = Vector2(left + (w - ts.x * k) / 2.0, 0.0)
		t.size = ts * k
		if art_fade == null:
			var g := Gradient.new()   # plain ground under the column, melting into the picture
			g.set_color(0, HomeKit.BG)
			g.set_color(1, Color(HomeKit.BG, 0.0))
			g.add_point(0.8, HomeKit.BG)
			var gt := GradientTexture2D.new()
			gt.gradient = g
			art_fade = TextureRect.new()
			art_fade.texture = gt
			art_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.add_sibling(art_fade)
		art_fade.visible = left > 0.0
		art_fade.position = Vector2.ZERO
		art_fade.size = Vector2(left * 1.25, home.size.y)
		_hub_under_title(0.0 if left > 0.0 else 0.1 * ts.y * k)
		return

var _title_space: Control

## On an upright phone "← Hub" was printed over the painted title: the column starts under the title there.
func _hub_under_title(bottom: float) -> void:
	if _title_space == null:
		for b in home.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("←"):
				var box: Node = b.get_parent().get_parent()
				_title_space = Control.new()
				_title_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
				box.add_child(_title_space)
				box.move_child(_title_space, 0)
				break
	if _title_space:
		_title_space.visible = bottom > 0.0
		_title_space.custom_minimum_size.y = maxf(0.0, bottom - 24.0 - 16.0)   # the column's own margin and gap

## A button as bare text (§19f).
func _bare(b: Button, col: Color, line := false) -> void:
	HomeKit.bare_button(b, col, line)
	for key in ["font_color", "font_focus_color", "font_hover_color"]:
		b.add_theme_color_override(key, col)
	b.add_theme_color_override("font_disabled_color", Color(0.75, 0.75, 0.8, 0.5))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 7)

func _on_continue() -> void:
	home.try_help(_help_continue)

## ❤ Continue on the end card, once a run. False = nothing spent.
func _help_continue() -> bool:
	if started or helped or not _eng().over or (_is_3d() and helix.won):
		return false
	helped = true
	var e = _eng()
	e.over = false
	e.hearts = maxi(1, e.hearts)
	if _is_3d():
		helix.revive()
	else:
		engine.room = TdEngine.START_ROOM
	started = true
	pressing = false
	end_dialog.visible = false
	popup = tr("❤ Go on!")
	popup_t = 0.8
	_update()
	return true

func _update() -> void:
	var e = _eng()
	var hearts := "❤".repeat(maxi(0, e.hearts)) + (" 🛡" if e.shield else "")
	if mode == "classic":
		score_label.text = "%d   %s" % [e.score, hearts]
		status_label.text = ""
	elif mode == "abyss":
		score_label.text = tr("Depth %d") % helix.passed
		status_label.text = "%s   💎 %d" % [hearts, helix.gems]
	else:
		score_label.text = tr("Level %d") % helix.level + "   %d" % e.score
		status_label.text = "%s   💎 %d/%d" % [hearts, helix.gems, helix.gems_all]

## Press and drag sideways = move the ball (Classic) or turn the pillar (Reloaded);
## a press that hardly moves = slam (Classic). Mouse only: phones send each touch twice.
func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressing = true
			dragging = false
			press_pos = event.position
		elif pressing:
			pressing = false
			if not dragging and mode == "classic":
				_slam()
	elif event is InputEventMouseMotion and pressing:
		if not dragging and absf(event.position.x - press_pos.x) > DRAG_START:
			dragging = true
		if dragging:
			_drag(event.relative.x)

func _drag(dx: float) -> void:
	if not started:
		return
	var sp := _speed_mult()
	if _is_3d():
		helix.turn(dx * 0.011 * sp * _turn_sign())
	else:
		engine.move(dx / maxf(1.0, _tower_width()) * sp)

## Reloaded controls (owner 2026-12-05): left / right turn the pillar (default) or move the ball
## (the pillar turns the other way, so the ball seems to go where you press).
func _turn_sign() -> float:
	return -1.0 if bool(progress.get("move_ball", false)) else 1.0

func _add_game_options(body: VBoxContainer) -> void:
	body.add_child(home.section("Reloaded controls"))
	body.add_child(home.choice_row(["Turn the pillar", "Move the ball"], 1 if bool(progress.get("move_ball", false)) else 0, _pick_controls))
	body.add_child(HomeKit.label(tr("Left and right either turn the screw pillar, or move the ball around it."), 22, HomeKit.DIM, true))

func _pick_controls(i: int) -> void:
	progress["move_ball"] = i == 1
	_write_progress()

func _speed_mult() -> float:
	return 1.0 + 0.12 * _up("speed")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_DOWN, KEY_S]:
		if mode == "classic":
			_slam()

func _slam() -> void:
	if not started or engine.over or fall > 0.3:
		return
	match engine.slam():
		"drop":
			fall = 1.0
			_sfx("whoosh")
			if engine.combo >= 2:
				popup = tr("Combo ×%d") % engine.combo
				popup_t = 0.8
		"spike":
			shake = 0.4
			SoundLib.play(self, "impact/metal_medium")  # spikes
			_vibrate(40)
			if engine.over:
				_game_over()
		"thud":
			squash = 0.25
			SoundLib.play(self, "impact/soft_medium", -4.0)
	_update()

func _process(delta: float) -> void:
	clock += delta
	fall = maxf(0.0, fall - delta * 5.0)
	squash = maxf(0.0, squash - delta)
	shake = maxf(0.0, shake - delta)
	popup_t = maxf(0.0, popup_t - delta)
	hint_t = maxf(0.0, hint_t - delta)
	var steer := Input.get_axis("ui_left", "ui_right")
	if Input.is_key_pressed(KEY_A):
		steer -= 1.0
	if Input.is_key_pressed(KEY_D):
		steer += 1.0
	steer = clampf(steer, -1.0, 1.0)
	if _is_3d():
		if started and not helix.over:
			if steer != 0.0:
				helix.turn(steer * 3.0 * _speed_mult() * delta * _turn_sign())
			# A slow phone takes two short steps, so the game keeps its speed.
			var left := minf(delta, 0.066)
			var steps := 2 if left > 0.025 else 1
			for i in steps:
				helix.step(left / steps)
			_helix_events()
	elif started and not engine.over:
		if steer != 0.0:
			engine.move(steer * KEY_SPEED * _speed_mult() * delta)
		engine.step(minf(delta, 0.05))
		if engine.over:
			_sfx("explode")
			_game_over()
	field.queue_redraw()

func _helix_events() -> void:
	for ev in helix.events:
		world.show_event(ev)
		match ev:
			"bounce":
				SoundLib.play(self, "impact/soft_medium", -6.0)
			"crack":
				SoundLib.play(self, "impact/mining", -8.0)
			"boost":
				SoundLib.play(self, "impact/tin_medium", -2.0)
				_sfx("whoosh")
			"pass":
				if helix.streak >= 2:
					popup = tr("Combo ×%d") % helix.streak
					popup_t = 0.8
				_sfx("whoosh")
			"smash":
				shake = 0.25
				SoundLib.play(self, "impact/glass_medium", -4.0)  # smashes through a ring
				_vibrate(30)
			"warp":
				popup = tr("Warp!")
				popup_t = 0.8
				SoundLib.play(self, "scifi/force_field", -4.0)
			"trap", "zap":
				shake = 0.4
				if ev == "trap":
					SoundLib.play(self, "impact/metal_medium")
				else:
					SoundLib.play(self, "scifi/laser_large", -4.0)
				_vibrate(40)
			"gem":
				SoundLib.play(self, "reward/coin_plingy", -6.0)
				if mode == "reloaded" and helix.gems == helix.gems_all:
					popup = tr("Every crystal!")
					popup_t = 1.0
			"heart", "shield":
				SoundLib.play(self, "reward/powerup", -4.0)
			"world":
				_enter_world(true)
			"laser":
				shake = 0.4
				SoundLib.play(self, "scifi/explosion_crunch", -4.0)
				_vibrate(60)
			"goal":
				_sfx("win")
				_level_over(true)
			"dead":
				_level_over(false)
	if not helix.events.is_empty():
		_update()
	helix.events.clear()

## Stars of a level are kept; each new one pays 5 coins. Returns the coins.
func _keep_stars(lv: int, n: int) -> int:
	var all: Dictionary = progress.get("stars", {})
	var had := int(all.get(str(lv), 0))
	if n > had:
		all[str(lv)] = n
		progress["stars"] = all
		return (n - had) * 5
	return 0

func _star_count() -> int:
	var n := 0
	for k in progress.get("stars", {}):
		n += int(progress.stars[k])
	return n

func _level_over(won: bool) -> void:
	started = false
	if mode == "abyss":
		_abyss_over()
		return
	var lv: int = helix.level
	var coins: int = _due() + (5 + lv if won else 0)
	var msg := ""
	if won:
		var n: int = helix.stars()
		coins += _keep_stars(lv, n)
		msg = "★".repeat(n) + "☆".repeat(3 - n) + "\n"
		msg += tr("Level %d cleared!") % lv
		if n < 3:
			msg += "\n" + (tr("Next star: lose no heart") if helix.traps_hit > 0 else tr("Next star: all 5 crystals"))
		progress["level"] = maxi(int(progress.get("level", 1)), lv + 1)
		progress["best_level"] = maxi(int(progress.get("best_level", 0)), lv)
	else:
		msg = tr("Out of hearts on level %d.") % lv + "\n" + tr("Progress: %d%%") % int(helix.progress() * 100.0)
	msg += "\n" + tr("Score: %d") % helix.score + " · " + tr("Best combo ×%d") % helix.best_streak
	_pay(coins)
	msg += "\n" + _paid_text()
	if info:
		if not helped:   # records stay as they were before a Continue
			info.add("Games played")
			info.high("Best combo", helix.best_streak)
		info.add("Crystals", helix.gems)
		if won:
			info.add("Levels cleared")
			info.high("Stars", _star_count())
			# No confetti on every level (owner 2026-12-04: "overwhelming victory screen").
			# if info.high("Best level (Reloaded)", lv):
			# 	info.celebrate(tr("New best!"))
			if not helped:
				info.high("Best level (Reloaded)", lv)
	if helped:
		msg += "\n" + tr("Records count from before the Continue.")
	var dlg: Control = win_dialog if won else end_dialog
	_card_text(dlg, msg)
	var t := create_tween()
	t.tween_interval(0.5 if won else 0.8)
	t.tween_callback(_show_card.bind(dlg))

func _abyss_over() -> void:
	var msg := tr("The Abyss") + "\n" + tr("Depth %d") % helix.passed
	msg += "\n" + tr("Score: %d") % helix.score + " · " + tr("Best combo ×%d") % helix.best_streak
	_pay(_due())
	if helped:
		msg += "\n" + tr("Records count from before the Continue.")
	elif info:
		info.add("Games played")
		info.high("Best combo", helix.best_streak)
		if info.high("Best depth (Abyss)", helix.passed):
			msg += "\n" + tr("New best!")
	if info:
		info.add("Crystals", helix.gems)
	msg += "\n" + _paid_text()
	_card_text(end_dialog, msg)
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_card.bind(end_dialog))

func _game_over() -> void:
	started = false
	var msg := tr("Floors: %d") % engine.depth + "\n" + tr("Score: %d") % engine.score + " · " + tr("Best combo ×%d") % engine.best_combo
	if info:
		info.add("Floors dropped", engine.depth - floors_counted)
		floors_counted = engine.depth
	if helped:
		msg += "\n" + tr("Records count from before the Continue.")
	elif info:
		info.add("Games played")
		info.high("Best combo", engine.best_combo)
		info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score)
		if info.high("Best floors", engine.depth):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	_pay(_due())
	msg += "\n" + _paid_text()
	_card_text(end_dialog, msg)
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_card.bind(end_dialog))

## Coins this run has earned and not been paid yet.
func _due() -> int:
	var all: int = int(helix.passed / 4) + int(helix.gems) if _is_3d() else int(engine.depth / 5)
	var due := maxi(0, all - run_paid)
	run_paid = maxi(run_paid, all)
	return due

func _card_text(dlg: Control, msg: String) -> void:
	var ml: Label = dlg.get_meta("message_label")
	ml.text = msg
	var low := size.y < 620.0   # a low window (large text): the card has to fit
	ml.add_theme_font_size_override("font_size", 17 if low else 24)
	for b in ml.get_parent().get_children():
		if b is Button:
			b.custom_minimum_size.y = 40 if low else 56
			b.add_theme_font_size_override("font_size", 18 if low else 22)
	if dlg == win_dialog:
		(dlg.get_child(0) as Control).anchor_top = 0.0 if low else 0.45
	if dlg == end_dialog:
		cont_btn.visible = not helped
		if cont_btn.visible:
			_bare(again_btn, Color.WHITE)
		else:
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				again_btn.remove_theme_stylebox_override(st)

func _show_card(dlg: Control) -> void:
	if not started:
		dlg.visible = true

## The kit calls this on pausing and leaving: a run ends when you leave, so what it has earned
## is kept now (until 2026-12-24 its coins and floors were lost).
func _save_game() -> void:
	if not started or _eng().over:
		return
	var due := _due()
	if due > 0:
		_pay(due)
	if info and mode == "abyss" and not helped:
		info.high("Best depth (Abyss)", helix.passed)
	if info and mode == "classic":
		info.add("Floors dropped", engine.depth - floors_counted)
		floors_counted = engine.depth
		if not helped:
			info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score)
			info.high("Best floors", engine.depth)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and not _eng().over and home:
			_on_pause()

# ---------- drawing ----------

func _palette() -> Dictionary:
	if skin == "voodoo":
		return {"wall": Color("1a0c26"), "floor": Color("6b2bd6"), "edge": Color("c48aff"), "spike": Color("39ff88"), "ball": Color("f0e8ff"), "crush": Color("2a1040")}
	return {"wall": Color("2b1a10"), "floor": Color("d98a3d"), "edge": Color("ffd08a"), "spike": Color("e8333f"), "ball": Color("ffffff"), "crush": Color("4a4a52")}

func _draw_field() -> void:
	if _is_3d():
		_draw_reloaded_hud()
		return
	var s := field.size
	var pal := _palette()
	var off := Vector2(randf_range(-6, 6), randf_range(-6, 6)) * (shake / 0.4)
	var tw := minf(s.x * 0.86, 560.0)
	var tx := (s.x - tw) / 2.0 + off.x
	var fh := s.y * FLOOR_GAP
	var ball_floor_y := s.y * 0.55 + off.y
	# The tower shaft.
	field.draw_rect(Rect2(tx - 14, 0, tw + 28, s.y), pal.wall)
	field.draw_rect(Rect2(tx, 0, tw, s.y), pal.wall.darkened(0.3))
	for i in 10:
		var by := fposmod(i * 90.0 - engine.depth * fh * 0.3, s.y)
		field.draw_rect(Rect2(tx - 14, by, 14, 4), pal.wall.lightened(0.1))
		field.draw_rect(Rect2(tx + tw, by + 40, 14, 4), pal.wall.lightened(0.1))
	# Floors: floor 0 under the ball, the rest below. While falling, everything is lifted.
	var lift := -fall * fh   # the camera follows the ball down: floors rise past it
	for i in engine.floors.size():
		var y: float = ball_floor_y + i * fh - lift
		if y > s.y + 20:
			break
		_draw_floor(engine.floors[i], tx, tw, y, pal)
	# The ball sits on floor 0 (or falls onto it).
	var br := minf(tw * 0.06, 28.0)
	var bx: float = tx + tw * engine.ball_x
	var by2 := ball_floor_y - br
	var sq := squash * 1.2
	var bc: Array = _ball_colors()
	field.draw_set_transform(Vector2(bx, by2 + br * sq * 0.5), 0.0, Vector2(1.0 + sq, 1.0 - sq))
	field.draw_circle(Vector2(3, 5), br, Color(0, 0, 0, 0.3))
	field.draw_circle(Vector2.ZERO, br, bc[0])
	field.draw_line(Vector2(-br * 0.95, 0), Vector2(br * 0.95, 0), bc[1], maxf(3.0, br * 0.28))
	field.draw_circle(Vector2(-br * 0.35, -br * 0.35), br * 0.3, Color(1, 1, 1, 0.9))
	field.draw_set_transform(Vector2.ZERO)
	# What is under the ball: a small marker so the slam is readable.
	var surf: String = engine.surface()
	var mc: Color = Color("3ddc84") if surf == "gap" else (pal.spike if surf == "spike" else Color(1, 1, 1, 0.3))
	field.draw_line(Vector2(bx, ball_floor_y + 14), Vector2(bx, ball_floor_y + 30), mc, 4.0)
	# The crusher.
	var cy: float = ball_floor_y - br * 2.0 - engine.room * fh
	field.draw_rect(Rect2(tx, -10, tw, cy + 10), pal.crush)
	var teeth := PackedVector2Array()
	var n := 12
	for i in n:
		var x0 := tx + tw * i / n
		var x1 := tx + tw * (i + 1) / n
		teeth.append_array([Vector2(x0, cy), Vector2((x0 + x1) / 2.0, cy + 22), Vector2((x0 + x1) / 2.0, cy + 22), Vector2(x1, cy)])
	field.draw_multiline(teeth, pal.crush.lightened(0.3), 5.0)
	var danger := clampf(1.0 - engine.room / 1.5, 0.0, 1.0)
	if danger > 0.0:
		field.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, 0.18 * danger * (0.6 + 0.4 * sin(clock * 12.0))))
	if popup_t > 0.0:
		HomeKit.glow_text(field, Vector2(s.x / 2.0, ball_floor_y - fh * 1.2), popup, 40, Color(HomeKit.GOLD, popup_t / 0.8))

## One floor: solid strip with the trapdoor gap cut out and spike strips on top.
## The pattern wraps, so each segment may be drawn in two pieces.
func _draw_floor(f: Dictionary, tx: float, tw: float, y: float, pal: Dictionary) -> void:
	var th := 16.0
	field.draw_rect(Rect2(tx, y, tw, th), pal.floor)
	field.draw_rect(Rect2(tx, y, tw, 3), pal.edge)
	for piece in _pieces(float(f.gap[0]) + float(f.off), float(f.gap[1])):
		field.draw_rect(Rect2(tx + tw * piece[0], y - 1, tw * piece[1], th + 2), Color(0, 0, 0, 0.92))
	for sp in f.spikes:
		for piece in _pieces(float(sp[0]) + float(f.off), float(sp[1])):
			var x0: float = tx + tw * piece[0]
			var w: float = tw * piece[1]
			# Zigzag teeth as one cheap multiline (draw_colored_polygon per tooth costs ~0.1 ms each).
			var k := maxi(1, int(w / 12.0))
			var zz := PackedVector2Array()
			for i in k:
				var a := x0 + w * i / k
				var b := x0 + w * (i + 1) / k
				zz.append_array([Vector2(a, y), Vector2((a + b) / 2.0, y - 12), Vector2((a + b) / 2.0, y - 12), Vector2(b, y)])
			field.draw_rect(Rect2(x0, y - 4, w, 4), pal.spike)
			field.draw_multiline(zz, pal.spike, 3.0)

func _tower_width() -> float:
	return minf(field.size.x * 0.86, 560.0)

## Reloaded and The Abyss: progress bar under the top bar, the laser's nearness, popups, red flash on a trap.
func _draw_reloaded_hud() -> void:
	var s := field.size
	var w := minf(s.x - 80.0, 520.0)
	var r := Rect2((s.x - w) / 2.0, 108, w, 12)
	var c := Color(str(Looks.WORLDS[int(helix.world)].a)) if skin != "voodoo" else Color("39ff88")
	field.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.45))
	field.draw_rect(Rect2(r.position - Vector2(0, 5), Vector2(w * helix.progress(), r.size.y + 10)), Color(c, 0.22))
	field.draw_rect(Rect2(r.position, Vector2(w * helix.progress(), r.size.y)), c)
	field.draw_rect(Rect2(r.position, Vector2(w * helix.progress(), 3)), Color(1, 1, 1, 0.6))
	field.draw_rect(Rect2(r.end.x - 8, r.position.y - 4, 8, r.size.y + 8), GOLD)
	if mode == "abyss" and started:
		var near := clampf(1.0 - (float(helix.laser) - float(helix.y) - 1.0) / 6.0, 0.0, 1.0)
		if near > 0.0:   # the light of the grid comes down from the top edge
			var a := near * (0.75 + 0.25 * sin(clock * 14.0))
			var h := s.y * 0.42
			field.draw_texture_rect(Looks.soft_tex(), Rect2(-s.x * 0.35, -h, s.x * 1.7, h * 2.0), false, Color(1.0, 0.08, 0.03, 0.75 * a))
	if shake > 0.0:
		field.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, 0.25 * shake / 0.4))
	if popup_t > 0.0:
		_fit_text(Vector2(s.x / 2.0, maxf(s.y * 0.3, 256.0)), popup, 48, Color(HomeKit.GOLD, minf(1.0, popup_t / 0.8)))
	if started and hint_t > 0.0:
		_fit_text(Vector2(s.x / 2.0, s.y * 0.9), hint, 28, Color(1, 1, 1, minf(1.0, hint_t)))

## A line of text on one row whatever its length.
func _fit_text(at: Vector2, t: String, fs: int, c: Color) -> void:
	var font := ThemeDB.fallback_font
	while fs > 14 and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > field.size.x - 40.0:
		fs -= 1
	HomeKit.glow_text(field, at, t, fs, c)

static func _pieces(a: float, w: float) -> Array:
	a = fposmod(a, 1.0)
	if a + w <= 1.0:
		return [[a, w]]
	return [[a, 1.0 - a], [0.0, a + w - 1.0]]

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var w := minf(s.x * 0.5, 220.0)
	var x := (s.x - w) / 2.0
	for i in 4:
		var y := s.y * 0.35 + i * s.y * 0.15
		c.draw_rect(Rect2(x, y, w, 10), Color("d98a3d"))
		c.draw_rect(Rect2(x + w * (0.2 + i * 0.15), y - 1, w * 0.2, 12), Color.BLACK)
	c.draw_circle(Vector2(s.x / 2.0, s.y * 0.35 - 16), 14, Color.WHITE)
	c.draw_rect(Rect2(x, 0, w, s.y * 0.15), Color("4a4a52"))

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_voodoo(name_ == "voodoo")
		_apply_ball()

func _current_skin() -> String:
	return skin

func _vibrate(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("vibrate"):
		st.vibrate(ms)

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

# ---------- shop (owner 2026-12-01) ----------

## Ball skins: body + band colour. The first is free.
const BALLS := [
	{"id": "white", "name": "Snowball", "cost": 0, "a": Color("ffffff"), "b": Color("ff5c3d"), "p": 0},
	{"id": "hoop", "name": "Hoop", "cost": 20, "a": Color("f08a24"), "b": Color("3a1a08"), "p": 1},
	{"id": "ocean", "name": "Ocean", "cost": 30, "a": Color("2f8fff"), "b": Color("bff3ff"), "p": 2},
	{"id": "lime", "name": "Lime", "cost": 30, "a": Color("8fe03a"), "b": Color("2d5a10"), "p": 3},
	{"id": "berry", "name": "Berry", "cost": 40, "a": Color("c42b8a"), "b": Color("ffd1ec"), "p": 4},
	{"id": "lava", "name": "Lava", "cost": 50, "a": Color("2a0f0a"), "b": Color("ff5a1f"), "p": 5},
	{"id": "galaxy", "name": "Galaxy", "cost": 70, "a": Color("3b1a7a"), "b": Color("ffe66b"), "p": 6},
	{"id": "gold", "name": "Solid Gold", "cost": 120, "a": Color("ffd23d"), "b": Color("b8860b"), "p": 7},
	{"id": "beach", "name": "Beach Ball", "cost": 40, "a": Color("ff4a5a"), "b": Color("2fa8ff"), "p": 8},
	{"id": "melon", "name": "Melon", "cost": 50, "a": Color("1f6a2a"), "b": Color("9ae05a"), "p": 13},
	{"id": "racer", "name": "Chequered", "cost": 60, "a": Color("f4f4f4"), "b": Color("15151a"), "p": 10},
	{"id": "eye", "name": "Eyeball", "cost": 80, "a": Color("f6f0ea"), "b": Color("2f9ae0"), "p": 9},
	{"id": "planet", "name": "Giant Planet", "cost": 90, "a": Color("e0a868"), "b": Color("a8583a"), "p": 11},
	{"id": "plasma", "name": "Plasma", "cost": 110, "a": Color("2a0a5a"), "b": Color("d04aff"), "p": 14},
	{"id": "disco", "name": "Mirror Ball", "cost": 150, "a": Color("c8d4e8"), "b": Color("ff6ad0"), "p": 12},
]
## Trails behind the ball: looks only, like the balls. shape = Looks.SPRITE's number.
const TRAILS := [
	{"id": "glow", "name": "Glow", "cost": 0, "shape": 0, "a": Color("ffffff"), "b": Color("5a8aff")},
	{"id": "ember", "name": "Embers", "cost": 30, "shape": 5, "a": Color("ffd24a"), "b": Color("ff3a0a")},
	{"id": "bubble", "name": "Bubbles", "cost": 40, "shape": 2, "a": Color("9af4ff"), "b": Color("3aa0ff")},
	{"id": "spark", "name": "Sparks", "cost": 50, "shape": 6, "a": Color("fff4b0"), "b": Color("ff9a2a")},
	{"id": "stars", "name": "Stars", "cost": 70, "shape": 1, "a": Color("ffe66b"), "b": Color("ff5ad0")},
	{"id": "toxic", "name": "Toxic", "cost": 80, "shape": 0, "a": Color("c8ff3a"), "b": Color("1a8a2a")},
	{"id": "hearts", "name": "Hearts", "cost": 90, "shape": 3, "a": Color("ff8ab0"), "b": Color("ff2a5a")},
]
## Upgrades: ranks 0..max; the next rank costs base + step * rank.
const UPGRADES := [
	{"id": "jump", "name": "Jump Power", "how": "Every rank: Reloaded bounces 6% higher, more time to line up the next gap.", "max": 5, "base": 25, "step": 15},
	{"id": "speed", "name": "Ball Speed", "how": "Every rank: the ball slides (Classic) and the pillar turns (Reloaded) 12% faster.", "max": 5, "base": 25, "step": 15},
	{"id": "magnet", "name": "Crystal Magnet", "how": "Every rank: Reloaded crystals fly to the ball from one slab further away.", "max": 2, "base": 60, "step": 60},
]

# ---------- progress (cloud-saved, STANDARDS §18) ----------

## Writes the progress file and mirrors it to the account.
func _write_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()

## Which copy has more progress: coins ever earned plus Reloaded levels reached.
func _progress_score(d: Dictionary) -> int:
	return int(d.get("earned", 0)) + int(d.get("best_level", 0)) * 50

## The cloud copy replaced the local file: read it again and show the chosen ball.
func _on_cloud_progress() -> void:
	_load_progress()
	_apply_ball()

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	progress = {"wallet": 0, "earned": 0, "ball": 0, "owned": [], "up": {}, "level": 1, "best_level": 0, "stars": {}, "trail": 0}
	if d is Dictionary:
		progress.wallet = maxi(0, int(d.get("wallet", 0)))
		progress.earned = maxi(0, int(d.get("earned", 0)))
		progress.ball = clampi(int(d.get("ball", 0)), 0, BALLS.size() - 1)
		progress.level = maxi(1, int(d.get("level", 1)))
		progress.best_level = maxi(0, int(d.get("best_level", 0)))
		progress.classic = bool(d.get("classic", false))
		progress.move_ball = bool(d.get("move_ball", false))
		progress.trail = clampi(int(d.get("trail", 0)), 0, TRAILS.size() - 1)
		if d.get("stars") is Dictionary:
			progress.stars = d.stars
		if d.get("owned") is Array:
			progress.owned = d.owned
		if d.get("up") is Dictionary:
			progress.up = d.up

func _up(id: String) -> int:
	for u in UPGRADES:
		if u.id == id:
			return clampi(int((progress.get("up", {}) as Dictionary).get(id, 0)), 0, int(u.max))
	return 0

func _ball_colors() -> Array:
	var b: Dictionary = BALLS[_worn_ball()]
	return [b.a, b.b]

## Ball skins are looks only: free for subscribers while they subscribe; upgrades cost them 25%
## less (money model, owner 2026-12-23). What was bought with coins stays.
func _has_ball(k: int) -> bool:
	return int(BALLS[k].cost) == 0 or HomeKit.full_access() or (progress.get("owned", []) as Array).has(str(BALLS[k].id))

func _worn_ball() -> int:
	var k := clampi(int(progress.get("ball", 0)), 0, BALLS.size() - 1)
	return k if _has_ball(k) else 0

static func _cost(u: Dictionary, r: int) -> int:
	var n: int = int(u.base) + int(u.step) * r
	return int(round(n * 0.75)) if HomeKit.full_access() else n

func _apply_ball() -> void:
	var b: Dictionary = BALLS[_worn_ball()]
	if world:
		world.plain_ball = _worn_ball() == 0
		world.plain_trail = _worn_trail() == 0
		world.set_ball_colors(b.a, b.b, int(b.p))
		var t: Dictionary = TRAILS[_worn_trail()]
		world.set_trail(int(t.shape), [t.a, t.b])

## A ball's picture in the Shop. Skull Mode turns the free ball into a skull; a bought one keeps its look.
func _paint_ball(m: ShaderMaterial, b: Dictionary) -> void:
	var sk := skin == "voodoo" and int(b.cost) == 0
	m.set_shader_parameter("col_a", b.a if not sk else Color("f0e8ff"))
	m.set_shader_parameter("col_b", b.b if not sk else Color("39ff88"))
	m.set_shader_parameter("pat", int(b.p) if not sk else 15)

func _has_trail(k: int) -> bool:
	return int(TRAILS[k].cost) == 0 or HomeKit.full_access() or (progress.get("owned", []) as Array).has("trail_" + str(TRAILS[k].id))

func _worn_trail() -> int:
	var k := clampi(int(progress.get("trail", 0)), 0, TRAILS.size() - 1)
	return k if _has_trail(k) else 0

func _pay(n: int) -> void:
	last_reward = maxi(0, n)
	if last_reward > 0:
		progress["wallet"] = int(progress.get("wallet", 0)) + last_reward
		progress["earned"] = int(progress.get("earned", 0)) + last_reward
	_write_progress()

func _paid_text() -> String:
	return tr("+%d 🪙 for the Shop (%d 🪙)") % [last_reward, int(progress.get("wallet", 0))]

var shop_body: VBoxContainer
var shop_overlay: Control

func _open_shop() -> void:
	var parts: Array = home._overlay(tr("🛒 Shop"), GOLD, true)
	shop_overlay = parts[0]
	shop_body = parts[1]
	(shop_overlay.get_meta("nav") as Button).text = tr("‹ Back")
	shop_overlay.z_index = 10   # over the end-of-run dialog too
	shop_overlay.show()
	_fill_shop()

func _fill_shop() -> void:
	if shop_body == null or not is_instance_valid(shop_body):
		return
	for c in shop_body.get_children():
		c.queue_free()
	var wl := HomeKit.label("%d 🪙" % int(progress.get("wallet", 0)), 34, GOLD)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_body.add_child(wl)
	var how := HomeKit.label(tr("Earn coins by playing: Classic 1 per 5 floors; Reloaded 1 per 4 rings and 1 per crystal, 5 + the level for clearing it, 5 per new star."), 20, Color(1, 1, 1, 0.7))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(how)
	shop_note = HomeKit.label("", 20, GOLD)
	shop_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(shop_note)
	if HomeKit.full_access():
		shop_note.text = "★ " + tr("Every ball and trail is yours and upgrades cost 25% less while you subscribe.")
	shop_body.add_child(HomeKit.label(tr("Ball skins").to_upper(), 22, Color(1, 1, 1, 0.55)))
	for k in BALLS.size():
		var b: Dictionary = BALLS[k]
		var owned: bool = _has_ball(k)
		var using: bool = _worn_ball() == k
		var btxt := tr("Using") if using else (tr("Use") if owned else "%d 🪙" % int(b.cost))
		shop_body.add_child(_shop_row(tr(str(b.name)), "", [b], btxt, using, _buy_ball.bind(k)))
	shop_body.add_child(HomeKit.label(tr("Trails").to_upper(), 22, Color(1, 1, 1, 0.55)))
	for k in TRAILS.size():
		var b: Dictionary = TRAILS[k]
		var using: bool = _worn_trail() == k
		var btxt := tr("Using") if using else (tr("Use") if _has_trail(k) else "%d 🪙" % int(b.cost))
		shop_body.add_child(_shop_row(tr(str(b.name)), "", [b.a, b.b], btxt, using, _buy_trail.bind(k)))
	shop_body.add_child(HomeKit.label(tr("Upgrades").to_upper(), 22, Color(1, 1, 1, 0.55)))
	for u in UPGRADES:
		var r := _up(u.id)
		var maxed: bool = r >= int(u.max)
		var cost: int = _cost(u, r)
		shop_body.add_child(_shop_row(tr(str(u.name)) + "  %d/%d" % [r, int(u.max)], tr(str(u.how)), [], tr("MAX") if maxed else "%d 🪙" % cost, maxed, _buy_up.bind(str(u.id))))

## A row: ball swatch, name + description, and the button. A price asks first
## ("Buy? 40 🪙"): the second tap buys.
func _shop_row(title: String, desc: String, swatch: Array, btxt: String, off: bool, action: Callable) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.0)   # §19f: no plate behind the row
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	if not swatch.is_empty():
		var sw: Control = ColorRect.new() if swatch.size() == 1 else Control.new()
		sw.custom_minimum_size = Vector2(68, 68)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if swatch.size() == 1:   # a ball, as it looks in play
			sw.material = Looks.mat("ball2d")
			_paint_ball(sw.material, swatch[0])
			var face: bool = skin == "voodoo" and int(swatch[0].cost) == 0
			sw.material.set_shader_parameter("roll", 0.0 if face else 0.45)
			sw.material.set_shader_parameter("spin", 0.0 if face else 0.5)
		else:
			sw.set_meta("cols", swatch)
			sw.draw.connect(_draw_swatch.bind(sw))
		row.add_child(sw)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var t := HomeKit.label(title, 24, Color.WHITE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	if desc != "":
		var d := HomeKit.label(desc, 18, Color(1, 1, 1, 0.65))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(d)
	var b := Button.new()
	b.text = btxt
	b.custom_minimum_size = Vector2(150, 60)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = off
	_bare(b, HomeKit.LIME if off else (GOLD if btxt.ends_with("🪙") else Color.WHITE), off)
	b.add_theme_color_override("font_disabled_color", HomeKit.LIME)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_on_shop_button.bind(b, btxt, action))
	row.add_child(b)
	return panel

## A trail's picture: its colours fading out behind.
func _draw_swatch(c: Control) -> void:
	var cols: Array = c.get_meta("cols")
	for i in 7:
		var t := i / 6.0
		var r := 20.0 * (1.0 - t * 0.75)
		var at := Vector2(18.0 + t * 32.0, 52.0 - t * 40.0)
		c.draw_texture_rect(Looks.soft_tex(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color((cols[0] as Color).lerp(cols[1], t), 1.0 - t * 0.6))

func _on_shop_button(b: Button, btxt: String, action: Callable) -> void:
	if btxt.ends_with("🪙") and not b.has_meta("sure"):
		b.set_meta("sure", true)
		b.text = tr("Buy?") + " " + btxt
		return
	action.call()

func _spend(n: int) -> bool:
	if int(progress.get("wallet", 0)) < n:
		_fill_shop()
		if shop_note:
			shop_note.text = tr("Not enough coins yet: play a few more runs.")
		return false
	progress["wallet"] = int(progress.get("wallet", 0)) - n
	return true

func _buy_ball(k: int) -> void:
	var b: Dictionary = BALLS[k]
	var owned: Array = progress.get("owned", [])
	if not _has_ball(k):
		if not _spend(int(b.cost)):
			return
		owned.append(str(b.id))
		progress["owned"] = owned
		_sfx("win")
	progress["ball"] = k
	_write_progress()
	_apply_ball()
	_fill_shop()

func _buy_trail(k: int) -> void:
	if not _has_trail(k):
		if not _spend(int(TRAILS[k].cost)):
			return
		var owned: Array = progress.get("owned", [])
		owned.append("trail_" + str(TRAILS[k].id))
		progress["owned"] = owned
		_sfx("win")
	progress["trail"] = k
	_write_progress()
	_apply_ball()
	_fill_shop()

func _buy_up(id: String) -> void:
	for u in UPGRADES:
		if u.id != id:
			continue
		var r := _up(id)
		if r >= int(u.max) or not _spend(_cost(u, r)):
			return
		var up: Dictionary = progress.get("up", {})
		up[id] = r + 1
		progress["up"] = up
		_write_progress()
		_sfx("win")
	_fill_shop()

# ---------- levels (owner 2026-12-04: many levels, a way on to the next) ----------

## The level-cleared card: low on the screen, the game still shows behind it.
func _make_win_dialog() -> Control:
	var d := UI.build_dialog("", [
		{"text": "▶  " + tr("Next level"), "action": _next_level},
		{"text": "↻  " + tr("Replay level"), "action": _replay_level},
		{"text": tr("🛒 Shop"), "action": _open_shop},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	d.color = Color(0, 0, 0, 0.25)
	var center: Control = d.get_child(0)
	center.anchor_top = 0.45
	var msg: Label = d.get_meta("message_label")
	msg.add_theme_font_size_override("font_size", 24)
	return d

const LEVELS_SHOWN := 240   # was 200: three rounds of eight worlds

func _open_levels() -> void:
	var parts: Array = home.card(tr("🗺 Levels"))
	var card: Control = parts[0]
	var reached := maxi(1, int(progress.get("level", 1)))
	var back := ColorRect.new()   # the world's own backdrop behind its page
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(back)
	card.move_child(back, 0)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var map := LevelMap.new()
	var scroll: ScrollContainer = (parts[1] as Control).get_parent()
	map.custom_minimum_size.y = 320
	parts[1].add_child(map)
	scroll.resized.connect(_fit_map.bind(map, scroll))
	map.setup(reached, progress.get("stars", {}), (maxi(LEVELS_SHOWN, reached) + Helix.PER_WORLD - 1) / Helix.PER_WORLD, back, skin == "voodoo")
	map.picked.connect(_pick_level.bind(card))
	home.show_card(card)
	_fit_map.call_deferred(map, scroll)

## The map fills the card: a page never scrolls.
func _fit_map(map: Control, scroll: Control) -> void:
	if is_instance_valid(map) and is_instance_valid(scroll):
		map.custom_minimum_size.y = maxf(320.0, scroll.size.y - 4.0)

func _pick_level(i: int, c: Control) -> void:
	home.close_card(c)
	mode = "reloaded"
	play_level = i
	home.play_now(_new_game)

## A Classic ◀▶ Reloaded slider under ▶ Play on the Landing.
func _add_mode_switch() -> void:
	var play_btn: Button = null
	for b in home.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("▶  " + tr("Play")):
			play_btn = b
			break
	if play_btn == null:
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var l1 := HomeKit.label(tr("Classic"), 22, Color.WHITE)
	mode_switch = CheckButton.new()
	mode_switch.button_pressed = not bool(progress.get("classic", false))
	mode_switch.toggled.connect(_on_mode_switch)
	var l2 := HomeKit.label(tr("Reloaded"), 22, Color.WHITE)
	for l in [l1, l2]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 6)
	row.add_child(l1)
	row.add_child(mode_switch)
	row.add_child(l2)
	play_btn.add_sibling(row)
	_on_mode_switch(mode_switch.button_pressed, false)

func _on_mode_switch(on: bool, save := true) -> void:
	progress["classic"] = not on
	var row := mode_switch.get_parent()
	(row.get_child(0) as Label).modulate.a = 0.5 if on else 1.0
	(row.get_child(2) as Label).modulate.a = 1.0 if on else 0.5
	if save:
		_write_progress()


func _exit_tree() -> void:
	IntroFilm.note_exit(get_tree(), "tower_drop")

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_reloaded)

func review_win() -> void:
	helix.won = true
	helix.over = true
	_level_over(true)
	_show_card(win_dialog)

func review_result() -> void:
	win_dialog.visible = false
	_start(1)
	engine.over = true
	_game_over()
	_show_card(end_dialog)

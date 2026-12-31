extends Control

## Ball Climb: steer a bouncing ball up a tower of colour pads; match colours
## for big bounces. Own design (2026-11-30).
## 🏰 Reloaded (owner, 2026-12-02: "the real mode"): a 3D castle-tower climb, level after
## level, jumping ledge to ledge round the tower (bouncy_ball_climb.gd + bouncy_ball_world.gd);
## 🛒 Shop: ball skins and the upgrades the higher levels need (Jump Power, Double Jump...).
## Landing menu style: S10 Bento Grid ("bento", docs/MENU_STYLES.md): bright tiles
## for a bright arcade toy; the two games before used the split and the monument.

## Recorded sounds from the shared library (pad crack, fall; bounces stay synth).
const SoundLib = preload("res://scripts/games/bouncy_ball/sound_lib.gd")
const BbEngine = preload("res://scripts/games/bouncy_ball/bouncy_ball_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/bouncy_ball/menu_styles.gd")
const HomeKit = preload("res://scripts/games/bouncy_ball/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/bouncy_ball/bouncy_ball_help.gd")
const PAD_COLORS := [Color("ff4d6d"), Color("3dc8ff"), Color("ffd23d")]
const Climb = preload("res://scripts/games/bouncy_ball/bouncy_ball_climb.gd")
const World = preload("res://scripts/games/bouncy_ball/bouncy_ball_world.gd")
const PROGRESS_PATH := "user://bouncy_ball_progress.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # STANDARDS §18; APK-side, load() guarded
const GOLD := Color("ffd23d")
const DIFF_NAMES := ["Easy", "Normal", "Hard"]

var info = null
var home
var engine
var started := false
var diff := 1
var skin := "classic"
var clock := 0.0
var dragging := false
var drag_from_x := 0.0
var drag_ball_x := 0.0
var splats: Array = []       # [world pos, colour, age]
var popup := ""
var popup_t := 0.0
var popup_next := ""         # shown when the first line is gone (what is new in this place)
var dev_panel: Control       # F9 testing panel; any use marks the climb DEV: no coins, no levels, no records
var dev_run := false
var dev_god := false
var dev_god_btn: Button
var helped := false          # ❤ Continue was used in this run: it raises no record
var run_paid := 0            # coins this run has paid so far
var matches_counted := 0     # matches already in the "Colour matches" stat
var cont_btn: Button
var again_btn: Button
var shop_note: Label
var mode := "classic"        # "classic" or "reloaded"
var climb
var world
var view_box: SubViewportContainer
var cloud: Node = null
var progress := {}           # wallet, earned, ball, owned, up, level, best_level
var last_reward := 0
var press_pos := Vector2.ZERO
var press_t := 0.0
var holding := false
var hold_x := 0.0

var field: Control
var score_label: Label
var end_dialog: Control
var win_dialog: Control      # Reloaded level climbed: a small card, ▶ Next level first (owner 2026-12-04)
var play_level := 0          # Reloaded: the level to play next (0 = the furthest one)
var mode_switch: CheckButton # Landing: Classic ◀▶ Reloaded (Reloaded is the default)

func _ready() -> void:
	preload("res://scripts/games/bouncy_ball/bouncy_ball_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = BbEngine.new()
	engine.reset(5, diff)
	climb = Climb.new()
	_load_progress()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("bouncy_ball", PROGRESS_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	_build_ui()
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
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
	vp.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in msaa_gpu and msaa_gpu.to_int() < 700) else Viewport.MSAA_2X
	view_box.add_child(vp)
	world = World.new()
	vp.add_child(world)
	climb.reset(1)
	world.setup(climb)
	_apply_ball()
	field = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	add_child(field)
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
	end_dialog = UI.build_dialog("", [
		{"text": "❤", "action": _on_continue},
		{"text": tr("Play again"), "action": _new_game},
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
		# Owner's picture (2026-12-02), title painted in. Was: the "bento" menu style.
		# "landing": "bento",
		# "landing_style": MenuStyles,
		"art": "res://games/bouncy_ball/landing_bg.jpg",
		"art_title": [0.1, 0.21],
		"title": HELP.TITLE,
		"art_only_title": true,   # the painted title is the title, in every window
		"title_colors": PAD_COLORS,
		"landing_colors": [Color("1a1030"), Color("2a1650")],
		"menu_color": Color("3dc8ff"),
		"help": HELP,
		"info": info,
		"play_look": "candy", "play_color": Color("f0622a"),  # STANDARDS §9.8a
		"accent": Color("3dc8ff"),
		# "subtitle": "Bounce up. Match the colours. Don't fall.",  (Classic)
		# "subtitle": "Climb the castle tower. Jump the gaps. Reach the flag.",  (one tower, until 2026-12-29)
		"subtitle": "Climb towers, walls and whole cities. Reach the flag.",
		# "logo": _draw_home_logo,
		# One ▶ Play with a Classic / Reloaded switch under it (owner 2026-12-04: "do the toggle
		# slider", "ugly menu"); the side column keeps the castle picture in view.
		# "play": [{"text": "🏰  " + tr("Reloaded"), "sub": "Climb the 3D castle tower", "action": _start_reloaded}],
		"compact": true,
		"play": [{"text": "▶  " + tr("Play"), "action": _play_chosen}],
		"more": [["🗺 Levels", GOLD, _open_levels], ["🛒 Shop", GOLD, _open_shop]],
		# Classic difficulties now come from the switch (Classic plays Normal):
		"modes_was": [
			# Classic (the 2D colour-pad climb):
			{"text": "▶  " + tr("Easy"), "action": _start.bind(0)},
			{"text": "▶  " + tr("Normal"), "action": _start.bind(1)},
			{"text": "▶  " + tr("Hard"), "action": _start.bind(2)},
		],
		"restart": _new_game,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"records": true,
		# One help (money model, owner 2026-12-23). Until 2026-12-24: 🪂 Safety net, the next fall caught once.
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "When a climb ends, carry on from there: a pad catches the ball (Reloaded: one heart on your last safe ledge). Once a run. Your records stay as they were before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best height",
	})
	add_child(home)
	home.resized.connect(_fit_art)
	_fit_art.call_deferred()
	for l in home.find_children("*", "Label", true, false):
		if (l as Label).text == tr("Climb the castle tower. Jump the gaps. Reach the flag."):
			l.modulate.a = 0.0   # it stood on the painted title (its room stays, so the buttons start below)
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

## ▶ Play: the mode on the switch.
func _play_chosen() -> void:
	if bool(progress.get("classic", false)):
		_start(1)
	else:
		_start_reloaded()

func _next_level() -> void:
	mode = "reloaded"
	play_level = int(climb.level) + 1
	_new_game()

func _replay_level() -> void:
	mode = "reloaded"
	play_level = int(climb.level)
	_new_game()

func _new_game() -> void:
	view_box.visible = mode == "reloaded"
	if mode == "reloaded":
		_new_climb()
		return
	engine.reset(0, diff)
	started = true
	_clean_run()
	splats.clear()
	end_dialog.visible = false
	_update()

## Upright, the column starts under the painted title (the kit makes no room for one on a compact Landing).
var title_gap: Control
var _art_h := 0.0   # height of the hanging picture; 0 = the picture is beside the column

func _title_room(art_h: float) -> void:
	_art_h = art_h
	if home._art_title_gap == null:
		return
	if title_gap == null:
		title_gap = Control.new()
		title_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		home._art_title_gap.add_sibling(title_gap)
		(title_gap.get_parent() as Container).sort_children.connect(_fit_title_gap)
	(title_gap.get_parent() as Container).queue_sort()

## After every layout of the column: the gap's top does not depend on its own height, so it settles in one pass.
func _fit_title_gap() -> void:
	var box: Control = title_gap.get_parent()
	var above: float = title_gap.global_position.y - home._home_margin.global_position.y
	var h := maxf(0.0, _art_h * 0.225 - above - box.get_theme_constant("separation"))
	if absf(title_gap.custom_minimum_size.y - h) > 0.5:
		title_gap.custom_minimum_size.y = h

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
		if tex == null or tex.resource_path != "res://games/bouncy_ball/landing_bg.jpg":
			continue
		var ts := tex.get_size()
		var w: float = home.size.x - left
		var k: float = maxf(w / ts.x, home.size.y / ts.y)
		t.set_anchors_preset(Control.PRESET_TOP_LEFT)
		t.position = Vector2(left + (w - ts.x * k) / 2.0, 0.0)
		t.size = ts * k
		_title_room(ts.y * k if left == 0.0 else 0.0)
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
		return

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
	if started or helped or not (climb.over if mode == "reloaded" else engine.over):
		return false
	helped = true
	if mode == "reloaded":
		climb.go_on()
		holding = false
	else:
		engine.over = false
		engine.y = engine.cam + 0.05
		engine.vy = BbEngine.MATCH_BOUNCE
		dragging = false
	started = true
	end_dialog.visible = false
	popup = tr("❤ Go on!")
	popup_t = 0.8
	_update()
	return true

func _clean_run() -> void:
	helped = false
	run_paid = 0
	matches_counted = 0

func _new_climb() -> void:
	climb.jump_rank = _up("jump")
	climb.speed_rank = _up("speed")
	climb.double_jump = _up("double") > 0
	climb.magnet_rank = _up("magnet")
	var lv := play_level if play_level > 0 else int(progress.get("level", 1))
	play_level = lv   # Restart from the pause menu replays this level
	climb.reset(lv, _up("hearts"))
	world.rebuild()
	started = true
	dev_run = false
	_clean_run()
	holding = false
	var th: Dictionary = World.theme_of(climb.level)
	popup = tr("Level %d") % climb.level + " · " + tr(str(th.name))
	popup_t = 1.8
	popup_next = tr(str(th.tip)) if th.has("tip") and (climb.level - 1) % Climb.WORLD_LEVELS == 0 else ""
	if info and info.has_method("level_start"):
		info.level_start(climb.level)   # STANDARDS §6b: fails on this level, shown when it is cleared
	if not climb.can_climb(climb.level):
		popup = tr("Too steep? Upgrade Jump Power in the 🛒 Shop")
		popup_t = 3.5
	end_dialog.visible = false
	win_dialog.visible = false
	_update()

func _update() -> void:
	if mode == "reloaded":
		score_label.text = tr("Level %d") % climb.level
		return
	score_label.text = "%d" % engine.score() + ("   ×%d" % engine.combo if engine.combo >= 2 else "")

func _on_field_input(event: InputEvent) -> void:
	if not started:
		return
	if mode == "reloaded":
		_climb_input(event)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		drag_from_x = event.position.x
		drag_ball_x = engine.x
	elif event is InputEventMouseMotion and dragging:
		engine.steer(drag_ball_x + (event.position.x - drag_from_x) / field.size.x * 1.4)

## Reloaded: hold and drag sideways to roll, a quick tap jumps (a second finger also jumps);
## keys: arrows / A D roll, Space / W / Up jump.
func _climb_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.index > 0 and event.pressed:
		climb.jump()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			holding = true
			press_pos = event.position
			hold_x = event.position.x
			press_t = clock
		else:
			holding = false
			if clock - press_t < 0.25 and event.position.distance_to(press_pos) < 28.0:
				climb.jump()
	elif event is InputEventMouseMotion and holding:
		hold_x = event.position.x

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_toggle_dev()
		return
	if started and mode == "reloaded" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_W, KEY_UP]:
			climb.jump()

func _physics_process(delta: float) -> void:
	if not started:
		return
	if mode == "reloaded":
		var k2 := 0.0
		if holding:
			k2 = clampf((hold_x - press_pos.x) / (field.size.x * 0.15), -1.0, 1.0)
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			k2 = -1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			k2 = 1.0
		climb.input = -k2   # the camera looks in from outside: screen right = round the tower the other way
		return
	var k := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		k -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		k += 1.0
	if k != 0.0:
		engine.steer(engine.x + k * delta * 1.1)

func _process(delta: float) -> void:
	clock += delta
	popup_t = maxf(0.0, popup_t - delta)
	if popup_t <= 0.0 and popup_next != "" and started:
		popup = popup_next
		popup_next = ""
		popup_t = 4.0
	for sp in splats:
		sp[2] += delta
	splats = splats.filter(func(sp): return sp[2] < 2.0)
	if started and mode == "reloaded":
		_music_tension(climb.progress(), delta)
	elif started:
		_music_tension(engine.best_y / 30.0, delta)
	else:
		_music_tension(0.0, delta)
	if started and mode == "reloaded":
		_climb_step(delta)
	elif started and not engine.over:
		var ev: Array = engine.step(minf(delta, 0.04))
		for e in ev:
			match e:
				"match":
					_sfx("pickup")
					splats.append([Vector2(engine.x, engine.y - BbEngine.BALL_R), PAD_COLORS[engine.color], 0.0])
					if engine.combo >= 3:
						popup = tr("Combo ×%d") % engine.combo
						popup_t = 0.7
				"crack":
					SoundLib.play(self, "impact/glass_light", -4.0)  # a pad cracks
				"ring":
					_sfx("powerup")
				"fall":
					_game_over()
		_update()
	field.queue_redraw()

## Music that builds as you climb (owner 2026-12-12: "more suspenseful/quick as you get
## higher"): the shared library's lively track turns techno past 60% of the way up, and the
## track plays faster and higher, up to +14%, the closer you get to the top. Back to normal
## on the Landing and when the scene leaves (the Music autoload is shared with the hub).
var tension := 0.0
var music_fast := false

func _music_tension(want: float, dt: float) -> void:
	tension = lerpf(tension, clampf(want, 0.0, 1.0), minf(1.0, dt * 1.5))
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	var fast := music_fast
	if tension > 0.6:
		fast = true
	elif tension < 0.45:
		fast = false
	if fast != music_fast:
		music_fast = fast
		_music("techno" if fast else "lively")
	_music_pitch(m, 1.0 + 0.14 * tension)

func _music_pitch(m: Node, ps: float) -> void:
	for c in m.get_children():
		if c is AudioStreamPlayer:
			(c as AudioStreamPlayer).pitch_scale = ps

func _exit_tree() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		_music_pitch(m, 1.0)

const SMASH := {"rock": "impact/mining", "icicle": "impact/glass_medium", "book": "rpg/book_place", "acorn": "impact/wood_medium", "bucket": "impact/tin_medium"}

func _climb_step(delta: float) -> void:
	if dev_god:
		climb.hearts = climb.max_hearts
	var ev: Array = climb.step(minf(delta, 0.04))
	for e in ev:
		match e:
			"jump":
				_sfx("tap")
			"double":
				SoundLib.play(self, "impact/soft_medium", -10.0)
				_sfx("tap")
			"land":
				world.bump()
			"bounce":
				world.bump()
				_sfx("powerup")
			"coin":
				_sfx("pickup")
			"crumble":
				SoundLib.play(self, "impact/glass_light", -4.0)
			"spike":
				SoundLib.play(self, "impact/glass_light")
			"hurt":
				SoundLib.play(self, "impact/soft_heavy")
				_vibrate(80)
			"gust":
				SoundLib.play(self, "rpg/cloth", -2.0)
			"smash":   # something fell and broke close by
				SoundLib.play(self, SMASH.get(str(climb.place.drop[0]), "impact/mining"), -8.0)
			"won":
				_climb_over(true)
			"over":
				_climb_over(false)

func _climb_over(won: bool) -> void:
	started = false
	var lv: int = climb.level
	var msg := ""
	if dev_run:   # tried from the testing panel: nothing counts
		dev_run = false
		play_level = lv + 1 if won else lv
		_new_climb()
		dev_run = true
		return
	if won:
		_sfx("win")
		_pay(_due() + 5 + lv)
		progress["level"] = maxi(int(progress.get("level", 1)), lv + 1)
		progress["best_level"] = maxi(int(progress.get("best_level", 0)), lv)
		_write_progress()
		msg = tr("Level %d climbed!") % lv
		if info:
			if not helped:   # records stay as they were before a Continue
				info.high("Best level (Reloaded)", lv)
			info.celebrate(msg)
	else:
		SoundLib.play(self, "impact/soft_heavy")
		_pay(_due())
		if info and info.has_method("fail") and not helped:
			info.fail()
		msg = tr("Out of hearts on level %d.") % lv + "\n" + tr("Progress: %d%%") % int(climb.progress() * 100.0)
		if not climb.can_climb(lv):
			msg += "\n" + tr("Too steep? Upgrade Jump Power in the 🛒 Shop")
	if helped:
		msg += "\n" + tr("Records count from before the Continue.")
	elif info:
		info.add("Games played")
	msg += "\n" + _paid_text()
	var dlg: Control = win_dialog if won else end_dialog
	_card_text(dlg, msg)
	var t := create_tween()
	t.tween_interval(0.5 if won else 0.8)
	t.tween_callback(_show_card.bind(dlg))

func _game_over() -> void:
	started = false
	SoundLib.play(self, "impact/soft_heavy")  # the ball drops out
	var h := int(engine.best_y * 10.0)
	var msg := tr("Height: %d") % h + "\n" + tr("Score: %d") % engine.score() + " · " + tr("Best combo ×%d") % engine.best_combo
	if info:
		info.add("Colour matches", engine.matches - matches_counted)
		matches_counted = engine.matches
	if helped:
		msg += "\n" + tr("Records count from before the Continue.")
	elif info:
		info.add("Games played")
		info.high("Best combo", engine.best_combo)
		info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score())
		if info.high("Best height", h):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	_card_text(end_dialog, msg)
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_card.bind(end_dialog))

## Coins picked up in this climb and not paid yet.
func _due() -> int:
	var due := maxi(0, int(climb.coins) - run_paid)
	run_paid = maxi(run_paid, int(climb.coins))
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
## is kept now (until 2026-12-24 its coins and height were lost).
func _save_game() -> void:
	if not started:
		return
	if mode == "reloaded":
		var due := _due()
		if due > 0:
			_pay(due)
	elif info and not engine.over:
		info.add("Colour matches", engine.matches - matches_counted)
		matches_counted = engine.matches
		if not helped:
			info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score())
			info.high("Best height", int(engine.best_y * 10.0))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			_on_pause()

# ---------- drawing ----------

func _w2s(p: Vector2) -> Vector2:
	var s := field.size
	var unit := s.y
	var ox := (s.x - minf(s.x, s.y * 0.62)) / 2.0
	var w := minf(s.x, s.y * 0.62)
	return Vector2(ox + p.x * w, s.y - (p.y - engine.cam) * unit)

func _draw_field() -> void:
	if mode == "reloaded":
		_draw_climb_hud()
		return
	var s := field.size
	var voodoo := skin == "voodoo"
	var top := Color("2a1650") if not voodoo else Color("05010c")
	var bottom := Color("ff7a8a") if not voodoo else Color("1a0630")
	var k := clampf(engine.cam / 60.0, 0.0, 1.0)
	field.draw_rect(Rect2(Vector2.ZERO, s), top.lerp(Color("0a0620"), k))
	field.draw_rect(Rect2(0, s.y * 0.6, s.x, s.y * 0.4), Color(bottom.lerp(Color("0a0620"), k), 0.35))
	# Background stars drift slower than the pads.
	for i in 30:
		var px := fposmod(i * 0.377, 1.0) * s.x
		var py := fposmod(i * 0.611 + engine.cam * 0.3, 1.0) * s.y
		field.draw_rect(Rect2(px, py, 2, 2), Color(1, 1, 1, 0.3))
	var w := minf(s.x, s.y * 0.62)
	var ox := (s.x - w) / 2.0
	field.draw_rect(Rect2(ox - 4, 0, 4, s.y), Color(1, 1, 1, 0.08))
	field.draw_rect(Rect2(ox + w, 0, 4, s.y), Color(1, 1, 1, 0.08))
	# Rings.
	for r in engine.rings:
		if r.hit:
			continue
		var c: Color = PAD_COLORS[int(r.col)]
		var a := _w2s(Vector2(0.0, r.y))
		var b := _w2s(Vector2(1.0, r.y))
		field.draw_line(a, b, Color(c, 0.3), 10.0)
		field.draw_line(a, b, c, 3.0)
		_mark(Vector2(s.x / 2.0, a.y), int(r.col), c, 12.0)
	# Pads.
	for p in engine.pads:
		var c2: Color = PAD_COLORS[int(p.col)]
		var tl := _w2s(Vector2(p.x - p.w * 0.5, p.y))
		var rr := Rect2(tl, Vector2(p.w * w, 18.0))
		# field.draw_rect(Rect2(rr.position + Vector2(4, 6), rr.size), Color(0, 0, 0, 0.25))
		# field.draw_rect(rr, c2.darkened(0.15))
		# field.draw_rect(Rect2(rr.position, Vector2(rr.size.x, 5)), c2.lightened(0.3))
		# A block with depth (owner 2026-12-12: "not just a flat plane"): a lit top seen from
		# a little above, the front face, a dark bottom edge and a soft shadow.
		var dep := 12.0
		field.draw_rect(Rect2(rr.position + Vector2(6, 10), rr.size), Color(0, 0, 0, 0.22))
		field.draw_colored_polygon(PackedVector2Array([tl, tl + Vector2(rr.size.x, 0), tl + Vector2(rr.size.x - dep * 0.6, -dep), tl + Vector2(dep * 0.6, -dep)]), c2.lightened(0.25))
		field.draw_rect(rr, c2.darkened(0.12))
		field.draw_rect(Rect2(rr.position + Vector2(0, rr.size.y - 5), Vector2(rr.size.x, 5)), c2.darkened(0.45))
		field.draw_line(tl, tl + Vector2(rr.size.x, 0), c2.lightened(0.55), 2.0)
		_mark(rr.get_center() + Vector2(0, 2), int(p.col), Color(1, 1, 1, 0.75), 6.0)
		if p.cracked:
			var cx := rr.get_center().x
			field.draw_polyline(PackedVector2Array([Vector2(cx - 14, rr.position.y), Vector2(cx - 4, rr.end.y - 4), Vector2(cx + 3, rr.position.y + 6), Vector2(cx + 12, rr.end.y)]), Color(0, 0, 0, 0.6), 2.0)
	# Paint splats where matches landed.
	for sp in splats:
		var p2 := _w2s(sp[0])
		var col: Color = sp[1]
		field.draw_circle(p2, 10.0 + sp[2] * 6.0, Color(col, 0.5 * (1.0 - sp[2] / 2.0)))
	# The ball.
	var bp := _w2s(Vector2(engine.x, engine.y))
	var br := BbEngine.BALL_R * s.y * 0.8
	var bc: Color = PAD_COLORS[engine.color]
	field.draw_circle(bp, br * 1.5, Color(bc, 0.2))
	field.draw_circle(bp, br, bc)
	# Shading: a darker lower-right, a soft lit area, then the shine (2026-12-12).
	field.draw_circle(bp + Vector2(br, br) * 0.18, br * 0.82, bc.darkened(0.25))
	field.draw_circle(bp - Vector2(br, br) * 0.12, br * 0.72, bc)
	field.draw_circle(bp - Vector2(br, br) * 0.3, br * 0.35, Color(1, 1, 1, 0.85))
	field.draw_arc(bp, br, 0, TAU, 24, bc.darkened(0.5), 2.0)
	_mark(bp, engine.color, Color(1, 1, 1, 0.8), br * 0.35)
	if popup_t > 0.0:
		HomeKit.glow_text(field, Vector2(s.x / 2.0, s.y * 0.25), popup, 40, Color(HomeKit.GOLD, popup_t / 0.7))

## Reloaded HUD: hearts and coins under the top bar, the climb's progress bar on the side.
## Snow, sand and clouds are bright: a soft shade at the top and dark edges keep the words readable (2026-12-29).
func _draw_climb_hud() -> void:
	var s := field.size
	var y := 110.0
	var hx := 20.0
	var shade := PackedColorArray([Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)])
	field.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, 170), Vector2(0, 170)]), shade)
	for i in climb.max_hearts:
		var on: bool = i < climb.hearts
		_hud_text(Vector2(hx + 18 + i * 40, y), "❤" if on else "♡", 30, Color("ff4d6d") if on else Color(1, 1, 1, 0.55))
	_hud_text(Vector2(s.x - 70, y), "🪙 %d" % climb.coins, 28, GOLD)
	if climb.shield > 0:
		_hud_text(Vector2(s.x / 2.0, y), "🪂", 28, Color.WHITE)
	var bar := Rect2(s.x - 20, s.y * 0.25, 8, s.y * 0.5)
	field.draw_rect(bar.grow(2), Color(0, 0, 0, 0.35))
	field.draw_rect(bar, Color(1, 1, 1, 0.15))
	var f: float = climb.progress()
	field.draw_rect(Rect2(bar.position.x, bar.end.y - bar.size.y * f, bar.size.x, bar.size.y * f), GOLD)
	if popup_t > 0.0:
		_hud_text(Vector2(s.x / 2.0, s.y * 0.22), popup, 30, Color(GOLD, minf(1.0, popup_t / 0.6)))
	if climb.level <= 2 and climb.best_y < 2.0:
		_hud_text(Vector2(s.x / 2.0, s.y * 0.88), tr("Drag to roll · tap to jump"), 24, Color(1, 1, 1, 0.95))
	_draw_gust(s)

## Words with a dark edge, on as many lines as they need.
func _hud_text(at: Vector2, text: String, size_: int, col: Color) -> void:
	var font := ThemeDB.fallback_font
	var lines: Array = [""]
	for w in text.split(" "):
		var more: String = w if lines[-1] == "" else lines[-1] + " " + w
		if lines[-1] != "" and font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > field.size.x - 90.0:
			lines.append(w)
		else:
			lines[-1] = more
	for i in lines.size():
		var wide := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
		var p := at + Vector2(-wide / 2.0, i * size_ * 1.3 - font.get_height(size_) / 2.0 + font.get_ascent(size_))
		field.draw_string_outline(font, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_, maxi(6, size_ / 3), Color(0.03, 0.02, 0.10, 0.72 * col.a))
		field.draw_string(font, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_, col.lerp(Color(1, 1, 1, col.a), 0.3))

## Wind: blinking arrows the way the gust will push, steady ones while it blows. (Growing s = to the left.)
func _draw_gust(s: Vector2) -> void:
	var now: bool = absf(climb.gust) > 0.25
	if climb.gust_warn == 0.0 and not now:
		return
	var way := -signf(climb.gust if now else climb.gust_warn)
	var a := 0.9 if now else 0.35 + 0.55 * absf(sin(climb.clock * 9.0))
	for k in 3:
		var c := Vector2(s.x / 2.0 + way * (k - 1) * 46.0 + (way * fposmod(climb.clock * 60.0, 12.0) if now else 0.0), s.y * 0.31)
		var pts := PackedVector2Array([c + Vector2(-14 * way, -22), c + Vector2(10 * way, 0), c + Vector2(-14 * way, 22)])
		field.draw_polyline(pts, Color(0.03, 0.02, 0.10, 0.6 * a), 15.0)
		field.draw_polyline(pts, Color(0.75, 0.95, 1.0, a), 8.0)

## Shape per colour (circle, triangle, square): colour is never the only cue.
func _mark(p: Vector2, col: int, c: Color, r: float) -> void:
	match col:
		0:
			field.draw_arc(p, r, 0, TAU, 16, c, 2.0)
		1:
			field.draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, r * 0.8), p + Vector2(-r, r * 0.8), p + Vector2(0, -r)]), c, 2.0)
		_:
			field.draw_rect(Rect2(p - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), c, false, 2.0)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	for i in 3:
		var y := s.y * (0.85 - i * 0.25)
		var x := s.x * (0.3 + 0.2 * (i % 2))
		c.draw_rect(Rect2(x, y, s.x * 0.35, 12), PAD_COLORS[i])
	c.draw_circle(Vector2(s.x * 0.5, s.y * 0.2), minf(s.x, s.y) * 0.09, PAD_COLORS[2])

## A run lasts a few minutes, so it isn't saved (How to Play says so); ⏸ freezes it.
func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_voodoo(name_ == "voodoo")

func _current_skin() -> String:
	return skin

func _vibrate(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)
## Ball skins: body + band colour. The first is free.
## [2026-12-12] Owner: "make the balls look better", "give more options for the balls".
## "pat" = a pattern drawn by the world's BALL_SHADER (World.PATTERNS); ids are saved: only
## add at the end. The first seven kept their ids and prices, now with patterns.
const BALLS := [
	{"id": "beach", "name": "Beach Ball", "cost": 0, "a": Color("ff3b3b"), "b": Color("ffffff"), "pat": "beach"},
	{"id": "ocean", "name": "Ocean", "cost": 30, "a": Color("2f8fff"), "b": Color("bff3ff"), "pat": "stripes"},
	{"id": "lime", "name": "Lime", "cost": 30, "a": Color("8fe03a"), "b": Color("2d5a10"), "pat": "band"},
	{"id": "berry", "name": "Berry", "cost": 40, "a": Color("c42b8a"), "b": Color("ffd1ec"), "pat": "dots"},
	{"id": "lava", "name": "Lava", "cost": 50, "a": Color("2a0f0a"), "b": Color("ff5a1f"), "pat": "lava"},
	{"id": "galaxy", "name": "Galaxy", "cost": 70, "a": Color("3b1a7a"), "b": Color("ffe66b"), "pat": "galaxy"},
	{"id": "gold", "name": "Solid Gold", "cost": 120, "a": Color("ffd23d"), "b": Color("b8860b"), "pat": "metal"},
	{"id": "soccer", "name": "Soccer Ball", "cost": 60, "a": Color("f4f4f4"), "b": Color("151515"), "pat": "soccer"},
	{"id": "basket", "name": "Basketball", "cost": 60, "a": Color("e8741e"), "b": Color("1a0f08"), "pat": "basket"},
	{"id": "eight", "name": "Eight Ball", "cost": 80, "a": Color("0a0a0a"), "b": Color("7ff6ff"), "pat": "eight"},
	{"id": "checker", "name": "Checkers", "cost": 80, "a": Color("ffffff"), "b": Color("e0203a"), "pat": "checker"},
	{"id": "melon", "name": "Watermelon", "cost": 90, "a": Color("1f5a1a"), "b": Color("7fd04a"), "pat": "melon"},
	{"id": "eye", "name": "Eyeball", "cost": 100, "a": Color("f6f2ea"), "b": Color("2bb3ff"), "pat": "eye"},
	{"id": "planet", "name": "Ringed Planet", "cost": 140, "a": Color("c8955a"), "b": Color("f0dcb0"), "pat": "planet"},
	{"id": "disco", "name": "Disco Ball", "cost": 160, "a": Color("c8ccd8"), "b": Color("ff6bf0"), "pat": "disco"},
	{"id": "rainbow", "name": "Rainbow", "cost": 200, "a": Color("ffffff"), "b": Color("ffffff"), "pat": "rainbow"},
]
## Trails (owner 2026-12-12: "give more options for the balls, like trails"). One at a time;
## the first is "none", free. Ids saved as "trail_<id>" in owned: only add at the end.
const TRAILS := [
	{"id": "", "name": "No trail", "cost": 0},
	{"id": "ribbon", "name": "Ribbon", "cost": 50},
	{"id": "smoke", "name": "Smoke Puffs", "cost": 60},
	{"id": "sparkle", "name": "Sparkles", "cost": 80},
	{"id": "bubbles", "name": "Bubbles", "cost": 80},
	{"id": "fire", "name": "Fire Tail", "cost": 100},
	{"id": "stars", "name": "Star Dust", "cost": 100},
	{"id": "rainbow", "name": "Rainbow Ribbon", "cost": 130},
	{"id": "comet", "name": "Comet", "cost": 160},
]
## Upgrades: ranks 0..max; the next rank costs base + step * rank. Higher levels have
## steeper rises: Jump Power and Double Jump are what make them climbable.
const UPGRADES := [
	{"id": "jump", "name": "Jump Power", "how": "Every rank: jumps 7% stronger, for the steeper climbs higher up.", "max": 5, "base": 30, "step": 20},
	{"id": "double", "name": "Double Jump", "how": "Jump again in mid-air (once per jump).", "max": 1, "base": 150, "step": 0},
	{"id": "speed", "name": "Ball Speed", "how": "Every rank: rolls 10% faster.", "max": 5, "base": 25, "step": 15},
	{"id": "hearts", "name": "Extra Heart", "how": "Every rank: one more heart per climb.", "max": 2, "base": 60, "step": 60},
	{"id": "magnet", "name": "Coin Magnet", "how": "Every rank: picks up coins from further away.", "max": 3, "base": 30, "step": 25},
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
	progress = {"wallet": 0, "earned": 0, "ball": 0, "owned": [], "up": {}, "level": 1, "best_level": 0, "trail": 0}
	if d is Dictionary:
		progress.wallet = maxi(0, int(d.get("wallet", 0)))
		progress.earned = maxi(0, int(d.get("earned", 0)))
		progress.ball = clampi(int(d.get("ball", 0)), 0, BALLS.size() - 1)
		progress.level = maxi(1, int(d.get("level", 1)))
		progress.best_level = maxi(0, int(d.get("best_level", 0)))
		progress.classic = bool(d.get("classic", false))
		progress.trail = clampi(int(d.get("trail", 0)), 0, TRAILS.size() - 1)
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
	var b: Dictionary = BALLS[_worn("ball")]
	# return [b.a, b.b]
	return [b.a, b.b, str(b.get("pat", "band"))]

## Balls and trails are looks only: free for subscribers while they subscribe; upgrades cost them
## 25% less (money model, owner 2026-12-23). What was bought with coins stays.
func _has(id: String, cost: int) -> bool:
	return cost == 0 or HomeKit.full_access() or (progress.get("owned", []) as Array).has(id)

func _worn(kind: String) -> int:
	var list: Array = BALLS if kind == "ball" else TRAILS
	var k := clampi(int(progress.get(kind, 0)), 0, list.size() - 1)
	return k if _has(("" if kind == "ball" else "trail_") + str(list[k].id), int(list[k].cost)) else 0

static func _cost(u: Dictionary, r: int) -> int:
	var n: int = int(u.base) + int(u.step) * r
	return int(round(n * 0.75)) if HomeKit.full_access() else n

func _apply_ball() -> void:
	if world:
		var c := _ball_colors()
		world.set_ball_colors(c[0], c[1], c[2])
		var tr_: Dictionary = TRAILS[_worn("trail")]
		var tc: Color = c[1] if (c[1] as Color).get_luminance() > 0.25 else c[0]
		world.set_trail(str(tr_.id), tc.lightened(0.15))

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
	var how := HomeKit.label(tr("Earn coins in Reloaded: pick them up on the ledges, plus 5 + the level for climbing it."), 20, Color(1, 1, 1, 0.7))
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
		var owned: bool = _has(str(b.id), int(b.cost))
		var using: bool = _worn("ball") == k
		var btxt := tr("Using") if using else (tr("Use") if owned else "%d 🪙" % int(b.cost))
		shop_body.add_child(_shop_row(tr(str(b.name)), "", [b.a, b.b, str(b.get("pat", "band"))], btxt, using, _buy_ball.bind(k)))
	shop_body.add_child(HomeKit.label(tr("Trails").to_upper(), 22, Color(1, 1, 1, 0.55)))
	var cb := _ball_colors()
	for k in TRAILS.size():
		var t: Dictionary = TRAILS[k]
		var owned_t: bool = _has("trail_" + str(t.id), int(t.cost))
		var using_t: bool = _worn("trail") == k
		var ttxt := tr("Using") if using_t else (tr("Use") if owned_t else "%d 🪙" % int(t.cost))
		shop_body.add_child(_shop_row(tr(str(t.name)), "", [cb[0], cb[1], cb[2], str(t.id)], ttxt, using_t, _buy_trail.bind(k)))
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
		var sw := Control.new()
		sw.custom_minimum_size = Vector2(56 if swatch.size() < 4 else 110, 56)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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

func _draw_swatch(c: Control) -> void:
	var cols: Array = c.get_meta("cols")
	# var r := c.size.x / 2.0
	# c.draw_circle(Vector2(r, r), r, cols[0])
	# c.draw_line(Vector2(r * 0.1, r), Vector2(r * 1.9, r), cols[1], 7.0)
	# c.draw_circle(Vector2(r * 0.65, r * 0.6), r * 0.2, Color(1, 1, 1, 0.6))
	var a: Color = cols[0]
	var b: Color = cols[1]
	var pat: String = cols[2] if cols.size() > 2 else "band"
	var trail: String = cols[3] if cols.size() > 3 else "-"
	var r := c.size.y * 0.4
	var o := Vector2(c.size.x - r - 4.0, c.size.y / 2.0)
	if trail != "-" and trail != "":
		# Trail row: the ball with that trail behind it.
		for i in 10:
			var t := float(i) / 9.0
			var p := Vector2(o.x - r - t * (c.size.x - r * 2.6), o.y + sin(t * 8.0 + clock * 5.0) * r * 0.3 * t)
			var tc: Color = b if b.get_luminance() > 0.25 else a
			match trail:
				"rainbow":
					tc = Color.from_hsv(fmod(t + clock * 0.3, 1.0), 0.8, 1.0)
				"fire":
					tc = Color(1.0, 0.7, 0.2).lerp(Color(1, 0.1, 0.05), t)
				"smoke", "bubbles":
					tc = Color(0.85, 0.9, 1.0)
				"stars":
					tc = Color(1.0, 0.85, 0.3)
			var rr := r * (0.4 - t * 0.25)
			if trail == "bubbles":
				c.draw_arc(p, rr, 0, TAU, 10, Color(tc, 0.9 - t * 0.7), 2.0)
			else:
				c.draw_circle(p, rr, Color(tc, 0.9 - t * 0.8))
		c.queue_redraw()
	c.draw_circle(o, r, a)
	match pat:
		"beach":
			for i in 3:
				var a0 := -PI / 2.0 + i * TAU / 3.0
				var pts := PackedVector2Array([o])
				for j in 7:
					pts.append(o + Vector2.from_angle(a0 + j * PI / 18.0) * r)
				c.draw_colored_polygon(pts, b)
		"stripes", "planet":
			for k2 in [-0.5, 0.0, 0.5]:
				var hy: float = sqrt(maxf(0.0, 1.0 - k2 * k2)) * r
				c.draw_line(o + Vector2(-hy, k2 * r), o + Vector2(hy, k2 * r), b, r * 0.18)
			if pat == "planet":
				c.draw_arc(o, r * 1.45, -0.35, PI + 0.35, 20, b.lightened(0.2), 3.0)
		"dots", "galaxy":
			for k2 in 6:
				c.draw_circle(o + Vector2.from_angle(k2 * 1.1) * r * 0.55, r * (0.15 if pat == "dots" else 0.06), b)
		"lava":
			c.draw_polyline(PackedVector2Array([o + Vector2(-r * 0.7, -r * 0.2), o + Vector2(-r * 0.1, r * 0.1), o + Vector2(r * 0.3, -r * 0.4), o + Vector2(r * 0.7, r * 0.2)]), b, 3.0)
		"soccer":
			c.draw_circle(o, r * 0.3, b)
			for k2 in 5:
				c.draw_circle(o + Vector2.from_angle(k2 * TAU / 5.0 - PI / 2.0) * r * 0.82, r * 0.16, b)
		"basket":
			c.draw_line(o + Vector2(-r, 0), o + Vector2(r, 0), b, 2.0)
			c.draw_line(o + Vector2(0, -r), o + Vector2(0, r), b, 2.0)
			c.draw_arc(o + Vector2(-r * 1.3, 0), r * 0.95, -0.8, 0.8, 10, b, 2.0)
			c.draw_arc(o + Vector2(r * 1.3, 0), r * 0.95, PI - 0.8, PI + 0.8, 10, b, 2.0)
		"eight":
			c.draw_circle(o, r * 0.45, Color(0.97, 0.97, 0.97))
		"checker":
			for i in 4:
				for j in 4:
					var q := o + Vector2(i - 1.5, j - 1.5) * r * 0.48
					if (i + j) % 2 == 0 and q.distance_to(o) < r * 0.85:
						c.draw_rect(Rect2(q - Vector2.ONE * r * 0.24, Vector2.ONE * r * 0.48), b)
		"melon":
			for k2 in [-0.6, -0.2, 0.2, 0.6]:
				c.draw_line(o + Vector2(k2 * r, -r * 0.8), o + Vector2(k2 * r * 1.1, r * 0.8), b, r * 0.14)
		"eye":
			c.draw_circle(o, r * 0.45, b)
			c.draw_circle(o, r * 0.2, Color.BLACK)
		"rainbow", "disco":
			for k2 in 8:
				var pts2 := PackedVector2Array([o])
				for j in 5:
					pts2.append(o + Vector2.from_angle(k2 * TAU / 8.0 + j * TAU / 32.0) * r)
				c.draw_colored_polygon(pts2, Color.from_hsv(fmod(k2 / 8.0 + clock * 0.2, 1.0), 0.75 if pat == "rainbow" else 0.25, 1.0))
			c.queue_redraw()
		"metal":
			c.draw_circle(o + Vector2(r, r) * 0.15, r * 0.7, a.darkened(0.25))
		_:
			c.draw_line(o + Vector2(-r, 0), o + Vector2(r, 0), b, r * 0.3)
	c.draw_arc(o, r, 0, TAU, 24, Color(0, 0, 0, 0.35), 2.0)
	c.draw_circle(o - Vector2(r, r) * 0.35, r * 0.2, Color(1, 1, 1, 0.75))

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
	if not _has(str(b.id), int(b.cost)):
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
	var t: Dictionary = TRAILS[k]
	var key := "trail_" + str(t.id)
	var owned: Array = progress.get("owned", [])
	if not _has(key, int(t.cost)):
		if not _spend(int(t.cost)):
			return
		owned.append(key)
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

# ---------- mode switch + levels (owner 2026-12-04) ----------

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
	# Owner 2026-12-09 ("do the toggle slider"): bigger, a clear switch with tappable labels.
	var l1 := _mode_label(tr("Classic"), false)
	mode_switch = CheckButton.new()
	mode_switch.button_pressed = not bool(progress.get("classic", false))
	mode_switch.toggled.connect(_on_mode_switch)
	mode_switch.scale = Vector2(1.6, 1.6)
	mode_switch.custom_minimum_size = Vector2(70, 56)
	var l2 := _mode_label(tr("Reloaded"), true)
	row.add_child(l1)
	row.add_child(mode_switch)
	row.add_child(l2)
	play_btn.add_sibling(row)
	_on_mode_switch(mode_switch.button_pressed, false)

func _mode_label(t: String, reloaded: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.flat = true
	b.custom_minimum_size = Vector2(130, 56)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	b.add_theme_constant_override("outline_size", 6)
	b.pressed.connect(func(): mode_switch.button_pressed = reloaded)
	return b

func _on_mode_switch(on: bool, save := true) -> void:
	progress["classic"] = not on
	var row := mode_switch.get_parent()
	(row.get_child(0) as Control).modulate.a = 0.45 if on else 1.0
	(row.get_child(2) as Control).modulate.a = 1.0 if on else 0.45
	if save:
		_write_progress()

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
	(d.get_meta("message_label") as Label).add_theme_font_size_override("font_size", 24)
	return d

const LEVELS_SHOWN := 500   # 50 worlds of 10 (was 200); levels are built from a seed, no end

func _open_levels() -> void:
	var parts: Array = home.card(tr("🗺 Levels"))
	var body: Control = parts[1]
	var reached := maxi(1, int(progress.get("level", 1)))
	body.add_child(HomeKit.label(tr("Reloaded: clear a level to open the next."), 20, Color(1, 1, 1, 0.7), true, true))
	var grid: GridContainer = null
	for i in range(1, maxi(LEVELS_SHOWN, reached) + 1):
		if (i - 1) % Climb.WORLD_LEVELS == 0:   # each place: its name in its colour, then its 5 levels
			var th: Dictionary = World.theme_of(i)
			var moon := "  🌙" if World.Places.night(i) else ""   # the second time round it is night there
			body.add_child(HomeKit.label("%d · %s%s" % [Climb.world_of(i) + 1, tr(str(th.name)), moon], 20, Color(th.win), false, false))
			grid = GridContainer.new()
			grid.columns = 5
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			body.add_child(grid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 22)
		b.text = str(i) if i <= reached else "🔒"
		_bare(b, Color.WHITE, i == reached)   # §19f: bare numbers, a line under the newest
		b.disabled = i > reached
		b.pressed.connect(_pick_level.bind(i, parts[0]))
		grid.add_child(b)
	home.show_card(parts[0])

func _pick_level(i: int, c: Control) -> void:
	home.close_card(c)
	mode = "reloaded"
	play_level = i
	home.play_now(_new_game)

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_reloaded)

func review_win() -> void:
	climb.won = true
	_climb_over(true)
	_show_card(win_dialog)

func review_result() -> void:
	win_dialog.visible = false
	_start(1)
	engine.over = true
	_game_over()
	_show_card(end_dialog)

# ---------- testing panel (F9 on a PC): jump to any place or level ----------
# English only: never seen by players (a keyboard's F9), like Ball Run's.

func _toggle_dev() -> void:
	if dev_panel == null:
		_build_dev_panel()
	else:
		dev_panel.visible = not dev_panel.visible

func _build_dev_panel() -> void:
	dev_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.08, 0.9)
	sb.border_color = Color("3dc8ff")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	dev_panel.add_theme_stylebox_override("panel", sb)
	add_child(dev_panel)
	dev_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	dev_panel.position = Vector2(12, 170)
	var col := VBoxContainer.new()
	dev_panel.add_child(col)
	var head := Label.new()
	head.text = "DEV (F9) · nothing counts"
	head.add_theme_font_size_override("font_size", 18)
	col.add_child(head)
	var row := HBoxContainer.new()
	col.add_child(row)
	dev_god_btn = _dev_button(row, "God: off", _dev_god)
	_dev_button(row, "‹ Level", _dev_level.bind(-1))
	_dev_button(row, "Level ›", _dev_level.bind(1))
	_dev_button(row, "Night", _dev_level.bind(100))
	_dev_button(row, "Near top", _dev_top)
	var grid := GridContainer.new()
	grid.columns = 3
	col.add_child(grid)
	for i in World.Places.LIST.size():
		_dev_button(grid, "%d %s" % [i + 1, World.Places.LIST[i].name], _dev_go.bind(i * Climb.WORLD_LEVELS + 2))

func _dev_button(to: Control, text_: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text_
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(action)
	to.add_child(b)
	return b

func _dev_go(lv: int) -> void:
	mode = "reloaded"
	play_level = maxi(1, lv)
	home.play_now(_new_game)
	dev_run = true
	climb.jump_rank = maxi(climb.jump_rank, 5)   # every level can be climbed from here
	climb.double_jump = true
	climb.extra_jump = 1

func _dev_level(by: int) -> void:
	_dev_go(climb.level + by)

func _dev_god() -> void:
	dev_god = not dev_god
	dev_run = true
	dev_god_btn.text = "God: ON" if dev_god else "God: off"

func _dev_top() -> void:
	dev_run = true
	for i in range(climb.ledges.size() - 4, 0, -1):
		if climb.ledges[i].path and climb.ledges[i].kind == Climb.NORMAL:
			climb.safe = i
			climb._back_to_safe()
			world._sync(0.0, true)
			return

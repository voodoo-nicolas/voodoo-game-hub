extends Control

const IntroFilm = preload("res://scripts/games/tower_drop/intro_film.gd")

## Tower Drop: tap to slam the ball through the sliding trapdoors before the
## crusher comes down. Own design (2026-11-30).
## Renamed Ball Drop (owner 2026-12-01; id stays tower_drop). Same day: drag or
## arrow keys move the ball left/right (a tap without a drag still slams);
## 🌀 Reloaded mode (3D screw pillar, levels, gaps and traps:
## tower_drop_helix.gd + tower_drop_world.gd); 🛒 Shop (ball skins, Jump Power,
## Ball Speed) paid with 🪙 earned in both modes.
## Landing menu style: S4 Monument ("monument", docs/MENU_STYLES.md): a tall tower
## under a big title; the two games before used the marquee and the split.

const TdEngine = preload("res://scripts/games/tower_drop/tower_drop_engine.gd")
const Helix = preload("res://scripts/games/tower_drop/tower_drop_helix.gd")
const World = preload("res://scripts/games/tower_drop/tower_drop_world.gd")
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
var mode := "classic"       # "classic" or "reloaded"
var helix
var world
var view_box: SubViewportContainer
var cloud: Node = null
var progress := {}          # wallet, earned, ball, owned, up, level (Reloaded), best_level
var press_pos := Vector2.ZERO
var pressing := false
var dragging := false
var last_reward := 0

var field: Control
var score_label: Label
var end_dialog: Control
var win_dialog: Control      # Reloaded level cleared: a small card, ▶ Next level first (owner 2026-12-04)
var mode_switch: CheckButton # Landing: Classic ◀▶ Reloaded (Reloaded is the default)
var play_level := 0          # Reloaded: the level to play next (0 = the furthest one)

func _ready() -> void:
	IntroFilm.maybe_play(self, "tower_drop", "res://games/tower_drop/intro.ogv")   # owner 2026-12-10: opened from the hub only
	preload("res://scripts/games/tower_drop/tower_drop_i18n.gd").install(self)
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
	vp.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in msaa_gpu and msaa_gpu.to_int() < 700) else Viewport.MSAA_2X
	view_box.add_child(vp)
	world = World.new()
	vp.add_child(world)
	world.setup(helix)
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
		{"text": tr("Play again"), "action": _again},
		{"text": tr("🛒 Shop"), "action": _open_shop},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	win_dialog = _make_win_dialog()
	add_child(win_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Owner's neon picture (2026-12-02), title painted in it. Was: the "monument" menu style.
		# "landing": "monument",
		# "landing_style": MenuStyles,
		"art": "res://games/tower_drop/landing_bg.jpg",
		"art_title": [0.0, 0.1],
		"title": " ",
		"compact": true,
		"title_colors": [Color("ff9a3d"), Color("ffd23d"), Color("ff5c3d")],
		"landing_colors": [Color("140a06"), Color("2a160c")],
		"menu_color": Color("ffb43c"),
		"help": HELP,
		"info": info,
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
		"more": [["🗺 Levels", GOLD, _open_levels], ["🛒 Shop", GOLD, _open_shop]],
		"restart": _again,
		"options": _add_game_options,
		"helps": [{"text": "❤ Extra heart", "how": "Adds one heart to this run.", "action": _help_heart},
			{"text": "⏫ Push back", "how": "Shoves the crusher two floors back up (Reloaded: shields you from the next trap).", "action": _help_push},
			{"text": "🛡 Shield", "how": "The next spikes or trap do nothing.", "action": _help_shield}],
		"board": "Best floors",
	})
	add_child(home)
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
	view_box.visible = mode == "reloaded"
	if mode == "reloaded":
		var lv := play_level if play_level > 0 else int(progress.get("level", 1))
		helix.reset(lv, _up("jump"))
		world.rebuild()
		_apply_ball()
	else:
		engine.reset(0, diff)
	started = true
	last_reward = 0
	pressing = false
	fall = 0.0
	end_dialog.visible = false
	win_dialog.visible = false
	_update()

func _eng():
	return helix if mode == "reloaded" else engine

func _help_heart() -> void:
	if started:
		_eng().hearts += 1
		_update()

func _help_push() -> void:
	if started:
		if mode == "reloaded":
			helix.shield = true   # no crusher in Reloaded: it shields instead
			_update()
		else:
			engine.room += 2.0

func _help_shield() -> void:
	if started:
		_eng().shield = true
		_update()

func _update() -> void:
	var e = _eng()
	var t := "%d   %s" % [e.score, "❤".repeat(maxi(0, e.hearts))]
	if e.shield:
		t += " 🛡"
	if mode == "reloaded":
		t = tr("Level %d") % helix.level + "   " + t
	score_label.text = t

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
	if mode == "reloaded":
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
	var steer := Input.get_axis("ui_left", "ui_right")
	if Input.is_key_pressed(KEY_A):
		steer -= 1.0
	if Input.is_key_pressed(KEY_D):
		steer += 1.0
	steer = clampf(steer, -1.0, 1.0)
	if mode == "reloaded":
		if started and not helix.over:
			if steer != 0.0:
				helix.turn(steer * 3.0 * _speed_mult() * delta * _turn_sign())
			helix.step(minf(delta, 0.033))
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
		match ev:
			"bounce":
				world.bump()
				SoundLib.play(self, "impact/soft_medium", -6.0)
			"pass":
				if helix.streak >= 2:
					popup = tr("Combo ×%d") % helix.streak
					popup_t = 0.8
				_sfx("whoosh")
			"smash":
				shake = 0.25
				SoundLib.play(self, "impact/glass_medium", -4.0)  # smashes through a ring
				_vibrate(30)
			"trap":
				world.bump()
				shake = 0.4
				SoundLib.play(self, "impact/metal_medium")
				_vibrate(40)
			"goal":
				world.bump()
				_sfx("win")
				_level_over(true)
			"dead":
				_level_over(false)
	if not helix.events.is_empty():
		_update()
	helix.events.clear()

func _level_over(won: bool) -> void:
	started = false
	var lv: int = helix.level
	var coins: int = int(helix.passed / 4) + (5 + lv if won else 0)
	var msg := ""
	if won:
		msg = tr("Level %d cleared!") % lv
		progress["level"] = maxi(int(progress.get("level", 1)), lv + 1)
		progress["best_level"] = maxi(int(progress.get("best_level", 0)), lv)
	else:
		msg = tr("Out of hearts on level %d.") % lv + "\n" + tr("Progress: %d%%") % int(helix.progress() * 100.0)
	msg += "\n" + tr("Score: %d") % helix.score + " · " + tr("Best combo ×%d") % helix.best_streak
	_pay(coins)
	msg += "\n" + _paid_text()
	if info:
		info.add("Games played")
		info.high("Best combo", helix.best_streak)
		if won:
			info.add("Levels cleared")
			# No confetti on every level (owner 2026-12-04: "overwhelming victory screen").
			# if info.high("Best level (Reloaded)", lv):
			# 	info.celebrate(tr("New best!"))
			info.high("Best level (Reloaded)", lv)
	var dlg: Control = win_dialog if won else end_dialog
	dlg.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.5 if won else 0.8)
	t.tween_callback(dlg.show)

func _game_over() -> void:
	started = false
	var msg := tr("Floors: %d") % engine.depth + "\n" + tr("Score: %d") % engine.score + " · " + tr("Best combo ×%d") % engine.best_combo
	if info:
		info.add("Games played")
		info.add("Floors dropped", engine.depth)
		info.high("Best combo", engine.best_combo)
		info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score)
		if info.high("Best floors", engine.depth):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	_pay(int(engine.depth / 5))
	msg += "\n" + _paid_text()
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- drawing ----------

func _palette() -> Dictionary:
	if skin == "voodoo":
		return {"wall": Color("1a0c26"), "floor": Color("6b2bd6"), "edge": Color("c48aff"), "spike": Color("39ff88"), "ball": Color("f0e8ff"), "crush": Color("2a1040")}
	return {"wall": Color("2b1a10"), "floor": Color("d98a3d"), "edge": Color("ffd08a"), "spike": Color("e8333f"), "ball": Color("ffffff"), "crush": Color("4a4a52")}

func _draw_field() -> void:
	if mode == "reloaded":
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

## Reloaded: level progress bar under the top bar, combo popup, red flash on a trap.
func _draw_reloaded_hud() -> void:
	var s := field.size
	var w := minf(s.x - 80.0, 520.0)
	var r := Rect2((s.x - w) / 2.0, 108, w, 14)
	field.draw_rect(r, Color(0, 0, 0, 0.35))
	field.draw_rect(Rect2(r.position, Vector2(w * helix.progress(), r.size.y)), GOLD)
	if shake > 0.0:
		field.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, 0.25 * shake / 0.4))
	if popup_t > 0.0:
		HomeKit.glow_text(field, Vector2(s.x / 2.0, s.y * 0.3), popup, 40, Color(HomeKit.GOLD, popup_t / 0.8))
	if started and helix.next_ring == 0:
		HomeKit.glow_text(field, Vector2(s.x / 2.0, s.y * 0.85), tr("Drag left or right to turn the pillar"), 26, Color(1, 1, 1, 0.9))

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
	{"id": "white", "name": "Snowball", "cost": 0, "a": Color("ffffff"), "b": Color("ff5c3d")},
	{"id": "hoop", "name": "Hoop", "cost": 20, "a": Color("f08a24"), "b": Color("3a1a08")},
	{"id": "ocean", "name": "Ocean", "cost": 30, "a": Color("2f8fff"), "b": Color("bff3ff")},
	{"id": "lime", "name": "Lime", "cost": 30, "a": Color("8fe03a"), "b": Color("2d5a10")},
	{"id": "berry", "name": "Berry", "cost": 40, "a": Color("c42b8a"), "b": Color("ffd1ec")},
	{"id": "lava", "name": "Lava", "cost": 50, "a": Color("2a0f0a"), "b": Color("ff5a1f")},
	{"id": "galaxy", "name": "Galaxy", "cost": 70, "a": Color("3b1a7a"), "b": Color("ffe66b")},
	{"id": "gold", "name": "Solid Gold", "cost": 120, "a": Color("ffd23d"), "b": Color("b8860b")},
]
## Upgrades: ranks 0..max; the next rank costs base + step * rank.
const UPGRADES := [
	{"id": "jump", "name": "Jump Power", "how": "Every rank: Reloaded bounces 6% higher, more time to line up the next gap.", "max": 5, "base": 25, "step": 15},
	{"id": "speed", "name": "Ball Speed", "how": "Every rank: the ball slides (Classic) and the pillar turns (Reloaded) 12% faster.", "max": 5, "base": 25, "step": 15},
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
	progress = {"wallet": 0, "earned": 0, "ball": 0, "owned": [], "up": {}, "level": 1, "best_level": 0}
	if d is Dictionary:
		progress.wallet = maxi(0, int(d.get("wallet", 0)))
		progress.earned = maxi(0, int(d.get("earned", 0)))
		progress.ball = clampi(int(d.get("ball", 0)), 0, BALLS.size() - 1)
		progress.level = maxi(1, int(d.get("level", 1)))
		progress.best_level = maxi(0, int(d.get("best_level", 0)))
		progress.classic = bool(d.get("classic", false))
		progress.move_ball = bool(d.get("move_ball", false))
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
	var b: Dictionary = BALLS[clampi(int(progress.get("ball", 0)), 0, BALLS.size() - 1)]
	return [b.a, b.b]

func _apply_ball() -> void:
	if world:
		var c := _ball_colors()
		world.set_ball_colors(c[0], c[1])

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
	var how := HomeKit.label(tr("Earn coins by playing: Classic 1 per 5 floors; Reloaded 1 per 4 rings, plus 5 + the level for clearing it."), 20, Color(1, 1, 1, 0.7))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(how)
	shop_body.add_child(HomeKit.label(tr("Ball skins").to_upper(), 22, Color(1, 1, 1, 0.55)))
	for k in BALLS.size():
		var b: Dictionary = BALLS[k]
		var owned: bool = int(b.cost) == 0 or (progress.get("owned", []) as Array).has(str(b.id))
		var using: bool = int(progress.get("ball", 0)) == k
		var btxt := tr("Using") if using else (tr("Use") if owned else "%d 🪙" % int(b.cost))
		shop_body.add_child(_shop_row(tr(str(b.name)), "", [b.a, b.b], btxt, using, _buy_ball.bind(k)))
	shop_body.add_child(HomeKit.label(tr("Upgrades").to_upper(), 22, Color(1, 1, 1, 0.55)))
	for u in UPGRADES:
		var r := _up(u.id)
		var maxed: bool = r >= int(u.max)
		var cost: int = int(u.base) + int(u.step) * r
		shop_body.add_child(_shop_row(tr(str(u.name)) + "  %d/%d" % [r, int(u.max)], tr(str(u.how)), [], tr("MAX") if maxed else "%d 🪙" % cost, maxed, _buy_up.bind(str(u.id))))

## A row: ball swatch, name + description, and the button. A price asks first
## ("Buy? 40 🪙"): the second tap buys.
func _shop_row(title: String, desc: String, swatch: Array, btxt: String, off: bool, action: Callable) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.05)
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
		sw.custom_minimum_size = Vector2(56, 56)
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
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_on_shop_button.bind(b, btxt, action))
	row.add_child(b)
	return panel

func _draw_swatch(c: Control) -> void:
	var cols: Array = c.get_meta("cols")
	var r := c.size.x / 2.0
	c.draw_circle(Vector2(r, r), r, cols[0])
	c.draw_line(Vector2(r * 0.1, r), Vector2(r * 1.9, r), cols[1], 7.0)
	c.draw_circle(Vector2(r * 0.65, r * 0.6), r * 0.2, Color(1, 1, 1, 0.6))

func _on_shop_button(b: Button, btxt: String, action: Callable) -> void:
	if btxt.ends_with("🪙") and not b.has_meta("sure"):
		b.set_meta("sure", true)
		b.text = tr("Buy?") + " " + btxt
		return
	action.call()

func _spend(n: int) -> bool:
	if int(progress.get("wallet", 0)) < n:
		var d := AcceptDialog.new()
		d.dialog_text = tr("Not enough coins yet: play a few more runs.")
		add_child(d)
		d.confirmed.connect(d.queue_free)
		d.canceled.connect(d.queue_free)
		d.popup_centered()
		_fill_shop()
		return false
	progress["wallet"] = int(progress.get("wallet", 0)) - n
	return true

func _buy_ball(k: int) -> void:
	var b: Dictionary = BALLS[k]
	var owned: Array = progress.get("owned", [])
	if int(b.cost) > 0 and not owned.has(str(b.id)):
		if not _spend(int(b.cost)):
			return
		owned.append(str(b.id))
		progress["owned"] = owned
		_sfx("win")
	progress["ball"] = k
	_write_progress()
	_apply_ball()
	_fill_shop()

func _buy_up(id: String) -> void:
	for u in UPGRADES:
		if u.id != id:
			continue
		var r := _up(id)
		if r >= int(u.max) or not _spend(int(u.base) + int(u.step) * r):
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

const LEVELS_SHOWN := 200

func _open_levels() -> void:
	var parts: Array = home.card(tr("🗺 Levels"))
	var body: Control = parts[1]
	var reached := maxi(1, int(progress.get("level", 1)))
	body.add_child(HomeKit.label(tr("Reloaded: %d levels. Clear one to open the next.") % maxi(LEVELS_SHOWN, reached), 20, Color(1, 1, 1, 0.7), true, true))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for i in range(1, maxi(LEVELS_SHOWN, reached) + 1):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 22)
		b.text = str(i) if i <= reached else "🔒"
		b.disabled = i > reached
		b.pressed.connect(_pick_level.bind(i, parts[0]))
		grid.add_child(b)
	home.show_card(parts[0])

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

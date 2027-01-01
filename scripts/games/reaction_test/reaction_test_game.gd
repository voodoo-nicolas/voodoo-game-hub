extends Control

const ReactionEngine = preload("res://scripts/games/reaction_test/reaction_test_engine.gd")
## Landing menu style: S8 Diagonal Split (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/reaction_test/menu_styles.gd")
const HomeKit = preload("res://scripts/games/reaction_test/home_kit.gd")
const SoundLib = preload("res://scripts/games/reaction_test/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"notify": "ui/select", "invalid": "ui/wrong"}
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_IDLE := Color("3a8cff")
const COLOR_WAITING := Color("ff2b6b")
const COLOR_READY := Color("7dff3a")
const COLOR_TOO_EARLY := Color("ffae2b")

const VOODOO_PATH := "res://scripts/common/voodoo.gd"   # loaded, never preloaded (apps before v0.21)
const SaveUtil = preload("res://scripts/common/save_util.gd")
const LOOK_PATH := "user://reaction_test_look.json"
## Pad looks a subscriber can pick (looks only; the timing is the same). The first one is everybody's.
const PADS := ["Classic", "Traffic light", "Lightning"]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var pad: PanelContainer
var pad_label: Label
var chart: Control                 # the last five times, as bars
var times: Array = []              # ms, newest last
var pad_color := COLOR_IDLE
var pad_look := 0                  # ⚙ Options (subscribers)
var voodoo_on := false
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var result_label: Label
var best_label: Label
var ready_started_at: int = 0
## Counts every arming; each delay timer carries the count it was armed with.
var arm_count: int = 0

func _ready() -> void:
	preload("res://scripts/games/reaction_test/reaction_test_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = ReactionEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		pad_look = clampi(int(look.get("pad", 0)), 0, PADS.size() - 1)
	_build_ui()
	_show_idle(tr("Tap the pad to start"))
	var m = get_node_or_null("/root/Music")   # apps before v0.33 play none; it stops for the test (the go sound counts)
	if m:
		m.play("calm", self, 1, 1.5)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 20)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_margin.add_child(top_bar)

	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	HomeKit.bare_button(hub_btn, Color.WHITE)   # §19f: no box
	hub_btn.pressed.connect(_on_pause_home)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("⏱️ Reaction Test")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HomeKit.LIME.lerp(Color.WHITE, 0.7))
	title.add_theme_color_override("font_outline_color", Color(HomeKit.LIME, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(60, 0)
	top_bar.add_child(spacer)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)

	best_label = Label.new()
	best_label.add_theme_font_size_override("font_size", 24)
	best_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(best_label)

	pad = PanelContainer.new()
	pad.set_meta("game_pieces", true)
	pad.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	pad.draw.connect(_draw_pad)
	box.add_child(pad)
	resized.connect(_fit_pad)
	_fit_pad()

	var pad_button := Button.new()
	pad_button.flat = true
	pad_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad_button.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		pad_button.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	# button_down, not pressed: pressed fires on release, which would add
	# however long the finger rests on the glass to every reaction time.
	pad_button.button_down.connect(_on_pad_pressed)
	pad.add_child(pad_button)

	pad_label = Label.new()
	pad_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pad_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pad_label.add_theme_font_size_override("font_size", 36)
	pad_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	pad_label.add_theme_constant_override("outline_size", 8)
	pad_label.add_theme_color_override("font_color", Color(1, 1, 1))
	var pl := StyleBoxEmpty.new()
	pl.content_margin_bottom = 16.0
	pl.content_margin_top = 16.0
	pad_label.add_theme_stylebox_override("normal", pl)
	pad_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	pad_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(pad_label)

	result_label = Label.new()
	result_label.add_theme_font_size_override("font_size", 26)
	result_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	result_label.custom_minimum_size = Vector2(minf(get_viewport_rect().size.x - 60.0, 640.0), 0)
	box.add_child(result_label)
	chart = Control.new()
	chart.custom_minimum_size = Vector2(280, 74)
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.draw.connect(_draw_chart)
	box.add_child(chart)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/reaction_test/reaction_test_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

# ---------- flow ----------
# States: idle (waiting for a tap to arm) -> waiting (red, don't tap) ->
# ready (green, tap now!) -> result / too_early -> back to idle on next tap.

func _on_pad_pressed() -> void:
	match engine.state:
		ReactionEngine.State.IDLE, ReactionEngine.State.RESULT, ReactionEngine.State.TOO_EARLY:
			_arm()
		ReactionEngine.State.WAITING:
			engine.tap(0)
			_show_too_early()
		ReactionEngine.State.READY:
			var reaction_ms: int = Time.get_ticks_msec() - ready_started_at
			engine.tap(reaction_ms)
			_show_result(reaction_ms)

func _arm() -> void:
	engine.start_waiting()
	_set_pad(COLOR_WAITING, tr("Wait for green..."))
	result_label.text = ""
	var delay := randf_range(1.0, 4.0)
	arm_count += 1
	# process_always = false: the delay stops while the pause menu is up.
	get_tree().create_timer(delay, false).timeout.connect(_on_delay_elapsed.bind(arm_count))

## Coming back from the pause menu mid-test: the pause would count in the
## reaction time (or the light turned green unseen), so start this one over.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and engine != null:
		if engine.state == ReactionEngine.State.WAITING or engine.state == ReactionEngine.State.READY:
			_arm()

## A timer from an earlier arming (the player false-started and re-armed
## before it fired) must not turn the pad green early -- the state alone
## can't tell them apart, both are WAITING.
func _on_delay_elapsed(armed_as: int) -> void:
	if armed_as != arm_count or engine.state != ReactionEngine.State.WAITING:
		return
	engine.mark_ready()
	ready_started_at = Time.get_ticks_msec()
	_set_pad(COLOR_READY, tr("TAP NOW!"))
	_sfx("notify")

func _show_too_early() -> void:
	_set_pad(COLOR_TOO_EARLY, tr("Too soon!\nTap to try again"))
	_sfx("invalid")

func _show_result(reaction_ms: int) -> void:
	if info:
		info.add("Tests taken")
		info.best("Fastest reaction (ms)", reaction_ms, true)
	_set_pad(COLOR_IDLE, tr("%d ms\nTap to try again") % reaction_ms)
	times.append(reaction_ms)
	if times.size() > 5:
		times.pop_front()
	var sum := 0
	for v in times:
		sum += int(v)
	result_label.text = tr("Average of the last %d: %d ms") % [times.size(), roundi(float(sum) / times.size())]
	chart.queue_redraw()
	_update_best_label()

func _show_idle(text: String) -> void:
	_set_pad(COLOR_IDLE, text)
	_update_best_label()

func _update_best_label() -> void:
	var best_ms: int = engine.best_ms
	if info and int(info.get_stat("Fastest reaction (ms)", -1)) >= 0:
		var saved := int(info.get_stat("Fastest reaction (ms)"))
		best_ms = saved if best_ms < 0 else mini(best_ms, saved)
	best_label.text = tr("Best: %d ms") % best_ms if best_ms >= 0 else tr("Best: —")

func _set_pad(color: Color, text: String) -> void:
	pad_color = color
	pad_label.text = text
	_place_text()
	pad.queue_redraw()

func _look() -> int:
	return pad_look if HomeKit.full_access() else 0

## The words sit in the middle of the plain pad, and under the drawing on the others.
func _place_text() -> void:
	pad_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if voodoo_on or _look() > 0 else VERTICAL_ALIGNMENT_CENTER

## From the window, never from the box round the pad: that box grows with the pad, and the two would chase each other for ever.
func _fit_pad() -> void:
	var room := get_viewport_rect().size
	var side := clampf(minf(room.x - 72.0, room.y - 390.0), 220.0, 540.0)
	if result_label:
		result_label.custom_minimum_size.x = minf(room.x - 60.0, 640.0)
	if pad.custom_minimum_size.x == side:
		return
	pad.custom_minimum_size = Vector2(side, side)

## The colour is the signal, so the pad fills with it, whatever the look.
func _draw_pad() -> void:
	var s := minf(pad.size.x, pad.size.y)   # in a wide window the pad is wider than tall
	var on: bool = pad_color != COLOR_IDLE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.09).lerp(pad_color, 0.14 if not on else 0.5)
	sb.border_color = pad_color
	sb.set_border_width_all(4)
	sb.shadow_color = Color(pad_color, 0.5)
	sb.shadow_size = 18 if not on else 30
	sb.set_corner_radius_all(int(s * 0.1))
	pad.draw_style_box(sb, Rect2(Vector2.ZERO, pad.size))
	var c := Vector2(pad.size.x * 0.5, s * 0.38)
	if s < 400.0 and "\n" in pad_label.text:   # two lines on a low pad: a smaller drawing, higher up
		s *= 0.68
		c.y = s * 0.38
	if voodoo_on:
		Voodoo.draw_skull(pad, c, s * 0.56, Voodoo.BONE, pad_color if on else Voodoo.INK, Color(0, 0, 0, 0.6))
	elif _look() == 1:
		var body := StyleBoxFlat.new()
		body.bg_color = Color("14161d")
		body.border_color = Color("3a3f4d")
		body.set_border_width_all(4)
		body.set_corner_radius_all(int(s * 0.06))
		pad.draw_style_box(body, Rect2(c - Vector2(s * 0.13, s * 0.33), Vector2(s * 0.26, s * 0.66)))
		var lamps := [[COLOR_WAITING, pad_color == COLOR_WAITING], [COLOR_TOO_EARLY, pad_color == COLOR_TOO_EARLY], [COLOR_READY, pad_color == COLOR_READY]]
		for k in 3:
			var p := c + Vector2(0, (k - 1) * s * 0.205)
			var col: Color = lamps[k][0]
			if lamps[k][1]:
				pad.draw_circle(p, s * 0.115, Color(col, 0.35))
			pad.draw_circle(p, s * 0.088, col if lamps[k][1] else col.darkened(0.8))
	elif _look() == 2:
		var h := s * 0.66
		var bolt := PackedVector2Array([c + Vector2(h * 0.08, -h * 0.5), c + Vector2(-h * 0.24, h * 0.06), c + Vector2(-h * 0.02, h * 0.06),
			c + Vector2(-h * 0.08, h * 0.5), c + Vector2(h * 0.24, -h * 0.06), c + Vector2(h * 0.02, -h * 0.06)])
		pad.draw_colored_polygon(bolt, Color(pad_color, 0.25) if not on else pad_color.lightened(0.35))
		bolt.append(bolt[0])
		pad.draw_polyline(bolt, pad_color.lightened(0.3), 4.0, true)

## The last five times: a shorter bar is a faster tap; the fastest one is green.
func _draw_chart() -> void:
	if times.is_empty():
		return
	var font := chart.get_theme_default_font()
	var w := chart.size.x / 5.0
	var best: int = times.min()
	var top: int = maxi(times.max(), 400)
	for k in times.size():
		var v: int = times[k]
		var h := clampf(float(v) / top, 0.08, 1.0) * (chart.size.y - 26.0)
		var col: Color = COLOR_READY if v == best else COLOR_IDLE
		chart.draw_rect(Rect2(k * w + 8.0, chart.size.y - 24.0 - h, w - 16.0, h), Color(col, 0.85))
		chart.draw_string(font, Vector2(k * w, chart.size.y - 4.0), str(v), HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color(1, 1, 1, 0.85))

## The kit's Look: Classic = the plain pad, Voodoo = a skull whose eyes give the signal.
func _set_skin(name: String) -> void:
	voodoo_on = name == "voodoo" and Voodoo != null
	if home:
		home._set_retro(false)   # the retro filter changed the signal colours
	_place_text()
	pad.queue_redraw()

func _add_pad_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Pad"))
	var names: Array = []
	for i in PADS.size():
		names.append(PADS[i] if sub or i == 0 else "★ " + tr(PADS[i]))
	body.add_child(home.choice_row(names, pad_look if sub else 0, _on_pad_look))

func _on_pad_look(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_pad_look.bind(i))
		return
	pad_look = i
	SaveUtil.write(LOOK_PATH, {"pad": i})
	_place_text()
	pad.queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_test)

func review_over() -> void:
	for v in [312, 268, 295, 241, 259]:
		engine.start_waiting()
		engine.mark_ready()
		engine.tap(v)
		_show_result(v)

# ---------- Home screen (home_kit.gd) ----------

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S8 Diagonal Split; colours complementary red/green.
		# [Dec-2026 audit] Split shows no art on a phone (portrait = title + one button on an empty screen):
		# now Ransom (tried Stagger: START cut off on a phone; Monument: START plain text).
		# "landing": "split",
		"landing": "ransom",
		"landing_style": MenuStyles,
		"title_font": "res://games/reaction_test/title.ttf",
		"title_colors": [Color("ff3b3b"), Color("3bff7a")],
		"landing_colors": [Color("0a0a0e"), Color("1a1a24")],
		"menu_color": Color("3bff7a"),
		"retro": true,
		"help": preload("res://scripts/games/reaction_test/reaction_test_help.gd"),
		"info": info,
		"play_look": "signal", "play_color": Color("ff4a4a"),  # STANDARDS §9.8a
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_pad_options,
		"accent": HomeKit.LIME,
		"subtitle": "Wait for green… then tap as fast as you can.",
		"logo": _draw_home_logo,
		"modes": [{"text": "⚡  Start", "sub": "Tap the pad when it turns green", "action": _start_test}],
		"board": "Tests taken",
		"board_note": "Tests taken, all time. (Your fastest time is in Statistics.)",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	var bolt := PackedVector2Array([ctr + Vector2(h * 0.08, -h * 0.45), ctr + Vector2(-h * 0.2, h * 0.05), ctr + Vector2(0, h * 0.05),
		ctr + Vector2(-h * 0.08, h * 0.45), ctr + Vector2(h * 0.2, -h * 0.05), ctr + Vector2(0, -h * 0.05)])
	c.draw_colored_polygon(bolt, Color(HomeKit.LIME, 0.25))
	HomeKit.glow_polyline(c, bolt, HomeKit.LIME, 3.0, true)

func _start_test() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.stop(0.8)
	arm_count += 1   # a light still waiting from before a Restart must not go green
	engine.state = ReactionEngine.State.IDLE
	result_label.text = ""
	times.clear()
	chart.queue_redraw()
	_show_idle(tr("Tap the pad to start"))

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

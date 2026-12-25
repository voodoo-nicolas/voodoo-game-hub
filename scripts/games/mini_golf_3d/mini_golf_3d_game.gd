extends Control

## Mini Golf 3D: a cartoon course floating over a sea of clouds
## (ramps, a windmill tunnel, loop-de-loops, sand, lily ponds). The 3D world
## (mini_golf_3d_world.gd) lives in a SubViewport; this script owns the HUD,
## the Landing kit, saving and stats. One finger drags the camera round the
## ball (the aim follows); the bottom panel sets the power (a chunky touch
## meter, remembered) and the big green HIT putts.
## Landing menu style: S11 Sticker Board (docs/MENU_STYLES.md): playful and
## crafty, matching the candy cartoon course (last two new games used S1).
## 2026-12-13: menus moved to the carousel standard, stock tier
## (mini_golf_3d_carousel.gd, games/mini_golf_3d/MENU_MAP.md); the S11 style stays in menu_styles.gd.
## Physics: the hub runs Godot Physics at 60 ticks; this game asks for 240
## while it is open (the ball stays on the loop's curve) and restores the
## old rate when it closes.

const Engine3 = preload("res://scripts/games/mini_golf_3d/mini_golf_3d_engine.gd")
const World = preload("res://scripts/games/mini_golf_3d/mini_golf_3d_world.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/mini_golf_3d/menu_styles.gd")
const Carousel = preload("res://scripts/games/mini_golf_3d/mini_golf_3d_carousel.gd")
const PowerBar = preload("res://scripts/games/mini_golf_3d/mini_golf_3d_power_bar.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/mini_golf_3d/home_kit.gd")
const SoundLib = preload("res://scripts/games/mini_golf_3d/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
#const LIB_SOUNDS := {"hit": "impact/wood_light", "pickup": "impact/tin_medium", "invalid": "ui/wrong"}
# 2026-12-21: the ball's knocks (wall, mushroom bumper, moving piece) and a chime for a hole in one.
const LIB_SOUNDS := {"hit": "impact/wood_light", "pickup": "impact/tin_medium", "invalid": "ui/wrong",
	"wall": "impact/wood_medium", "bumper": "impact/soft_heavy", "mover": "impact/plank_medium", "ace": "reward/powerup"}
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/mini_golf_3d/mini_golf_3d_help.gd")
const SAVE_PATH := "user://mini_golf_3d_save.json"
const PREFS_PATH := "user://mini_golf_3d_prefs.json"   # the course picked on the Landing
const PHYSICS_TICKS := 240
## Ball colours a subscriber can pick (looks only).
const BALLS := [["Classic", Color("fffaf0")], ["Gold", Color("ffd23c")], ["Rose", Color("ff8fc0")]]
const LOOK_PATH := "user://mini_golf_3d_look.json"
const PINK := Color("ff6fa8")
const GO := Color("2bd46a")
const INK := Color("2a1e3a")

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var world
var started := false
var round_recorded := false
var helped := false           # a putt was taken back (or a hole restarted) this round: it sets no record
var helped_hole := -1         # the hole it happened on: no birdie or hole in one there
var ball_set := 0             # ⚙ Options (subscribers)
var undo_btn: Button          # ↩ in the top bar
var old_ticks := 60
var skin := "classic"

var view: SubViewport
var hole_label: Label
var score_label: Label
var msg_label: Label
var power_bar: Control  # PowerBar (mini_golf_3d_power_bar.gd); replaced the HSlider, too small to catch on a phone
var hint_label: Label
var hit_btn: Button
var next_btn: Button
var msg_tw: Tween
var bottom: MarginContainer   # power meter + HIT; hidden while a hole's result shows
var card: Control             # ScoreCard: the round so far, shown with each hole's result
var pick := 0                 # the course PLAY starts (index into Engine3.COURSES)

func _ready() -> void:
	preload("res://scripts/games/mini_golf_3d/mini_golf_3d_i18n.gd").install(self)
	Orientation.lock_portrait()
	old_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = PHYSICS_TICKS
	engine = Engine3.new()
	_load_pick()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		ball_set = clampi(int(look.get("ball", 0)), 0, BALLS.size() - 1)
	_build_ui()
	_paint_ball()
	world.load_hole(0)
	_music("play", "calm", 1)

func _exit_tree() -> void:
	Engine.physics_ticks_per_second = old_ticks

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and not next_btn.visible and home:
			_on_pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()

	# The 3D course fills the screen; the HUD floats on top.
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52: every 3D game died
	# ~2 s into play; off = no crash, checked on the phone 2026-12-13), so those phones go without it.
	var msaa_gpu := RenderingServer.get_video_adapter_name()
	view.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in msaa_gpu and msaa_gpu.to_int() < 700) else Viewport.MSAA_2X
	# 2026-12-21: on a weak built-in Intel chip (the owner's PC: UHD 600) the course ran at 7 fps in the
	# PC window. There the 3D view is drawn at 60% size and smoothed (FXAA) instead of MSAA: 2-3x the speed.
	if "Intel" in msaa_gpu and ("UHD" in msaa_gpu or "HD Graphics" in msaa_gpu):
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		view.scaling_3d_scale = 0.6
	vc.add_child(view)
	world = World.new()
	view.add_child(world)
	world.changed.connect(_update_hud)
	world.holed.connect(_on_holed)
	world.message.connect(_flash)
	world.bump.connect(_on_bump)

	# Touch layer: drag anywhere to turn the camera and the aim.
	var touch := Control.new()
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(world.handle_input)
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bar)
	var pause_btn := Button.new()
	#pause_btn.text = "⏸"
	pause_btn.text = ""   # the ⏸ glyph is a boxed emoji on phones: two bars are drawn instead (_draw_pause)
	pause_btn.draw.connect(_draw_pause.bind(pause_btn))
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.focus_mode = Control.FOCUS_NONE
	_bare(pause_btn, 38)   # STANDARDS §19f: a bare icon, no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(mid)
	hole_label = _outlined(30)
	mid.add_child(hole_label)
	score_label = _outlined(24)
	mid.add_child(score_label)
	# (until 2026-12-24 an empty spacer here, to keep the words in the middle)
	undo_btn = Button.new()
	undo_btn.custom_minimum_size = Vector2(76, 64)
	undo_btn.focus_mode = Control.FOCUS_NONE
	_bare(undo_btn, 30)
	undo_btn.pressed.connect(_on_undo)
	bar.add_child(undo_btn)

	# Bottom panel (owner 2026-12-13: "on the phone there's no way to adjust power and hit"):
	# a big touch power meter with ◀ ▶ fine aim either side, and a full-width green HIT under it.
	bottom = MarginContainer.new()
	bottom.add_theme_constant_override("margin_bottom", 28)
	bottom.add_theme_constant_override("margin_left", 14)
	bottom.add_theme_constant_override("margin_right", 14)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	# THE phone bug (packs v4-v6): anchored at the bottom with no height yet, the bar grew DOWN, off the
	# screen (only the "Power" line showed). Grow up from the bottom edge instead.
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	bottom.add_child(col)
	hint_label = _outlined(26)
	hint_label.text = tr("Drag the course to aim")
	col.add_child(hint_label)
	var panel := PanelContainer.new()
	# STANDARDS §19f (2026-12-21): the dark panel and the ◀ ▶ boxes are gone; only the power
	# meter and HIT keep a shape. Sizes and tap areas are unchanged.
	#var psb := StyleBoxFlat.new()
	#psb.bg_color = Color(0.1, 0.06, 0.18, 0.55)
	#psb.set_corner_radius_all(28)
	var psb := StyleBoxEmpty.new()
	psb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", psb)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP  # taps between the buttons don't turn the camera
	col.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	panel.add_child(inner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	inner.add_child(row)
	var aim_btns: Array = []
	for d in [-1, 1]:
		var tb := Button.new()
		tb.text = "◀" if d < 0 else "▶"
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = Vector2(84, 96)
		tb.add_theme_font_size_override("font_size", 34)
		_bare(tb, 46)
		tb.pressed.connect(_fine_turn.bind(d))
		aim_btns.append(tb)
	row.add_child(aim_btns[0])
	power_bar = PowerBar.new()
	power_bar.caption = tr("Power %d%%")
	power_bar.set_value_no_signal(world.power)
	power_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_bar.custom_minimum_size = Vector2(0, 96)
	power_bar.value_changed.connect(_on_power)
	row.add_child(power_bar)
	row.add_child(aim_btns[1])
	hit_btn = Button.new()
	hit_btn.text = tr("HIT")
	hit_btn.focus_mode = Control.FOCUS_NONE
	hit_btn.set_meta("sfx", "hit")
	hit_btn.custom_minimum_size = Vector2(0, 116)
	hit_btn.add_theme_font_size_override("font_size", 52)
	_go_look(hit_btn, 58)
	hit_btn.pressed.connect(_on_hit)
	inner.add_child(hit_btn)

	msg_label = _outlined(50)
	msg_label.add_theme_color_override("font_color", Color("ffe14f"))
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(msg_label)
	msg_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	msg_label.offset_left = 24
	msg_label.offset_right = -24
	# sits in the upper part: clear of the ball, and of the score card and Next button below it
	msg_label.offset_top = 96
	msg_label.offset_bottom = -330

	card = ScoreCard.new()
	card.visible = false
	add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.offset_left = 16
	card.offset_right = -16
	card.offset_top = -318
	card.offset_bottom = -178

	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(360, 96)
	next_btn.add_theme_font_size_override("font_size", 34)
	next_btn.visible = false
	next_btn.focus_mode = Control.FOCUS_NONE
	_go_look(next_btn, 48)   # the same solid green as HIT (the theme's see-through button was lost on the grass)
	next_btn.pressed.connect(_next_hole)
	add_child(next_btn)
	next_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	next_btn.offset_left = -180
	next_btn.offset_right = 180
	#next_btn.offset_top = -260
	#next_btn.offset_bottom = -164
	# it sat on top of the power meter; the meter and HIT now step aside for it (_on_holed)
	next_btn.offset_top = -150
	next_btn.offset_bottom = -54
	resized.connect(_fit_wide)
	_fit_wide()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S11 Sticker Board; candy pink/orange/violet.
		# "landing": "stickers",
		# "landing_style": MenuStyles,
		# 2026-12-13: carousel standard, stock tier (games/mini_golf_3d/MENU_MAP.md).
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"no_rotate": true,  # portrait-locked
		"title_font": "res://games/mini_golf_3d/title.ttf",
		"title_colors": [Color("ff6fa8"), Color("ffb347"), Color("9b7bff")],
		"landing_colors": [Color("1c1030"), Color("2c1a48")],
		"menu_color": Color("ffb347"),
		# Own skins (_set_skin): the course is lit in 3D, the kit filter would flatten it.
		"help": HELP,
		"info": info,
		"accent": PINK,
		#"subtitle": "Ramps, loops and a windmill tunnel, floating over the clouds.",
		"subtitle": "Ramps, loops and a windmill tunnel, floating high over a candy sea.",
		"logo": _draw_home_logo,
		#"modes": [{"text": "⛳  Play", "sub": "9 holes", "action": _new_game}],
		"modes": [{"text": "⛳  Play", "sub": "New round", "action": _new_game}],   # no counts in taglines (STANDARDS §18)
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		# the course row under PLAY (2026-12-23, course 2): its text, a tap = the next course; RESUME
		# only shows for the course the saved round is on
		"course_text": _course_text,
		"course_next": _course_next,
		"resume_ok": _resume_ok,
		"restart": _restart_hole,
		# (until 2026-12-24 the how was "Takes your last putt back.")
		# The one help is an undo (money model, owner 2026-12-23); also the ↩ in the top bar.
		"options": _add_ball_options,
		"daily_helps": true,
		"helps": [{"text": "↩ Mulligan", "how": "Takes your last putt back. That hole then counts no birdie or hole in one, and the round sets no record.", "action": _help_mulligan}],
		"board": "Birdies or better",
		"board_note": "Holes you finished under par, in any round.",
	})
	add_child(home)
	home.track_help_button(undo_btn, "↩")
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

## A wide window (the PC hub): the power meter and HIT keep a phone's width and sit bottom right.
## (Stretched across the window they were one huge HIT bar; centred they covered the ball.)
func _fit_wide() -> void:
	if bottom == null:
		return
	var wide := size.x > size.y * 1.2
	bottom.add_theme_constant_override("margin_left", int(maxf(14.0, size.x - 520.0)) if wide else 14)
	bottom.add_theme_constant_override("margin_right", 24 if wide else 14)
	card.offset_left = maxf(16.0, (size.x - 680.0) / 2.0)
	card.offset_right = -card.offset_left

## The solid green look of the two main buttons (HIT, Next hole).
func _go_look(b: Button, radius: int) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = GO if st != "pressed" else GO.darkened(0.2)
		if st == "disabled":
			sb.bg_color = Color(0.35, 0.33, 0.42, 0.75)
		sb.border_color = INK
		sb.set_border_width_all(5)
		sb.set_corner_radius_all(radius)
		sb.shadow_color = Color(GO, 0.45 if st != "disabled" else 0.0)
		sb.shadow_size = 16
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))

func _draw_pause(b: Button) -> void:
	var c := b.size / 2.0
	for sx in [-1.0, 1.0]:
		var r := Rect2(c + Vector2(sx * 11.0 - 6.0, -17.0), Vector2(12.0, 34.0))
		b.draw_rect(r.grow(4.0), INK)
		b.draw_rect(r, Color("ffe14f") if b.is_hovered() else PINK)   # pink: white bars vanished on the pale sky

## A button with no box: its glyph in white with an ink outline (STANDARDS §19f).
func _bare(b: Button, font_size: int) -> void:
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, none)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color("ffe14f"))
	b.add_theme_color_override("font_pressed_color", PINK)
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 12)

func _outlined(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("2a1e3a"))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var k := minf(s.y / 170.0, 1.4)
	var o := s / 2.0
	# a candy loop-de-loop with a ball riding it, and a flag
	for i in 3:
		HomeKit.glow_circle(c, o + Vector2(-40, -5) * k, (52 - i * 2) * k, [PINK, Color("ffb347"), Color("9b7bff")][i], 2.5)
	c.draw_circle(o + Vector2(-40, -57) * k, 10 * k, Color.WHITE)
	var cup := o + Vector2(80, 45) * k
	c.draw_circle(cup, 11 * k, Color.BLACK)
	c.draw_line(cup, cup + Vector2(0, -80) * k, Color.WHITE, 3.0)
	c.draw_colored_polygon(PackedVector2Array([cup + Vector2(0, -80) * k, cup + Vector2(36, -68) * k, cup + Vector2(0, -56) * k]), Color("ff4f6d"))

# ---------- play ----------

func _new_game() -> void:
	#engine.reset()
	engine.reset(pick)   # the course picked on the Landing
	started = true
	round_recorded = false
	helped = false
	helped_hole = -1
	_paint_ball()
	_level_start()
	_hide_overlays()
	world.load_hole(0, engine.course)

func _restart_hole() -> void:
	if engine.done():   # (it went back to course 1's pars whatever the course, until 2026-12-24)
		var keep := pick
		pick = engine.course
		_new_game()
		pick = keep
		return
	if world.strokes > 0 and not world.sunk:   # back to the tee takes putts back too: same rule as the Mulligan
		_mark_helped()
	_hide_overlays()
	world.load_hole(engine.hole(), engine.course)
	started = true
	_save_game()

func _mark_helped() -> void:
	helped = true
	helped_hole = engine.hole()

## A round over par is a "loss": it only counts towards the big win show with a level key (LESSONS 2026-12-17).
func _level_start() -> void:
	if info and info.has_method("level_start"):
		info.level_start("round")

func _hide_overlays() -> void:
	next_btn.visible = false
	msg_label.text = ""
	card.visible = false
	bottom.visible = true

func _on_holed(strokes: int) -> void:
	var par: int = engine.holes()[engine.hole()].par
	var clean: bool = helped_hole != engine.hole()
	engine.record(strokes)
	_sfx("ace" if strokes == 1 else "pickup")
	if info and clean:
		if strokes == 1:
			info.add("Holes in one")
		if strokes < par:
			info.add("Birdies or better")
	var txt := tr(Engine3.score_name(strokes, par))
	if engine.done():
		txt += "\n\n" + tr("Course done!") + "\n" + tr("%d strokes (par %d)") % [engine.total(), Engine3.course_par(engine.course)]
		if helped:
			txt += "\n" + tr("Played with a Mulligan: no record.")
		next_btn.text = tr("Play again")
		_sfx("win" if engine.total() <= Engine3.course_par(engine.course) else "draw")
		_record_round()
		SaveUtil.delete(SAVE_PATH)
	else:
		next_btn.text = tr("Next hole") + "  ▶"
	if msg_tw and msg_tw.is_valid():
		msg_tw.kill()
	var low := size.y < 620.0   # a low window (large text): fewer lines, clear of the score card
	msg_label.add_theme_font_size_override("font_size", (28 if engine.done() else 40) if low else (42 if helped and engine.done() else 50))
	msg_label.offset_top = 78 if low else 96
	msg_label.text = txt.replace("\n\n", "  ") if low else txt
	next_btn.visible = true
	bottom.visible = false
	card.show_round(engine.scores, engine.holes(), tr("Par"), tr("You"))
	_update_hud()

func _record_round() -> void:
	if round_recorded or not info:
		return
	round_recorded = true
	info.add("Rounds played")
	if helped:
		return   # a putt was taken back: no best round, no win
	#info.low("Best round", engine.total())
	# one best per course (the old "Best round" was nine holes: an 18-hole round could never beat it)
	info.low("Best round: " + engine.course_name(), engine.total())
	info.result("win" if engine.total() <= Engine3.course_par(engine.course) else "loss")

func _next_hole() -> void:
	_hide_overlays()
	if engine.done():
		_new_game()
		return
	world.load_hole(engine.hole(), engine.course)
	_save_game()

func _flash(text: String) -> void:
	_sfx("invalid")
	msg_label.add_theme_font_size_override("font_size", 50)
	msg_label.text = tr(text)
	if msg_tw and msg_tw.is_valid():
		msg_tw.kill()
	msg_tw = create_tween()
	msg_tw.tween_interval(1.3)
	msg_tw.tween_callback(_clear_flash)

func _clear_flash() -> void:
	if not next_btn.visible:
		msg_label.text = ""

func _update_hud() -> void:
	var hs: Array = engine.holes()
	var h: int = mini(engine.hole(), hs.size() - 1)
	if engine.done():
		h = hs.size() - 1
	elif next_btn.visible:
		h = maxi(engine.hole() - 1, 0)   # a hole's result is showing: still that hole (it read the next one's name and par)
	var hd: Dictionary = hs[h]
	hole_label.text = tr("Hole %d/%d") % [h + 1, hs.size()] + "  " + tr(hd.name)
	var vs: int = engine.total() - engine.par_so_far()
	score_label.text = tr("Par %d") % int(hd.par) + "   " + tr("Strokes %d") % world.strokes + "   " + tr("Total %s") % ("%+d" % vs if vs != 0 else "E")
	var can_hit: bool = world.at_rest()
	hit_btn.disabled = not can_hit
	hit_btn.text = tr("HIT") if can_hit else "…"
	hint_label.visible = can_hit and world.strokes == 0 and h == 0 and engine.total() == 0
	if world.strokes >= Engine3.MAX_STROKES and not world.sunk and world.at_rest():
		# picked up: counts as MAX_STROKES + 1
		world.sunk = true
		_on_holed(Engine3.MAX_STROKES + 1)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_LEFT or e.keycode == KEY_A:
			world.turn(-0.1)
		elif e.keycode == KEY_RIGHT or e.keycode == KEY_D:
			world.turn(0.1)
		elif e.keycode == KEY_UP or e.keycode == KEY_W:
			power_bar.set_value(power_bar.value + 0.05)
		elif e.keycode == KEY_DOWN or e.keycode == KEY_S:
			power_bar.set_value(power_bar.value - 0.05)
		elif e.keycode == KEY_SPACE or e.keycode == KEY_ENTER:
			_on_hit()

func _fine_turn(d: int) -> void:
	world.turn(d * 0.02)

func _on_power(v: float) -> void:
	world.set_power(v)
	_update_hud()

## The ball knocked into something: quiet for a nudge, louder for a smack. The bumper's thud is
## pitched up into a boing.
func _on_bump(kind: String, strength: float) -> void:
	if not LIB_SOUNDS.has(kind) or (home and home.is_home_visible()):
		return
	SoundLib.play(self, LIB_SOUNDS[kind], lerpf(-18.0, -4.0, strength), "game", 1.7 if kind == "bumper" else 1.0)

func _on_hit() -> void:
	if world.hit():
		_sfx("hit")   # [Dec-2026 audit] the putter's click (recorded, as Mini Golf 2D); only when the putt goes

# ---------- pause / save ----------

func _on_pause() -> void:
	world.cancel_drag()
	_save_game()
	home.pause()

## The round so far, and where the ball lies (between holes: the next tee).
func _save_game() -> void:
	if not started or engine.done():
		return
	var d := {"scores": engine.scores, "strokes": world.strokes, "yaw": world.aim_yaw, "power": world.power, "course": engine.course_id(),
		"helped": helped, "helped_hole": helped_hole}
	if world.sunk:
		d.strokes = 0
		d.yaw = PI
	else:
		var p: Vector3 = world.last_rest
		d["pos"] = [p.x, p.y, p.z]
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	# (a save from before the courses has no "course": it is course 1, whose first nine holes are the old nine)
	return tr("Hole %d/%d") % [int((d.get("scores", []) as Array).size()) + 1, Engine3.hole_count(Engine3.course_index(str(d.get("course", ""))))]

## PLAY's line with no save: the round it starts.
func _play_text() -> String:
	#return tr("9 holes")
	#return tr("New round")   # no counts in taglines (STANDARDS §18)
	#return tr(engine.course_name())   # the course the round is played on
	return tr("New round")   # (the course has its own row under PLAY now)

# ---------- courses ----------

## The course PLAY starts: the one a saved round is on, else the one picked last time.
func _load_pick() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d != null and d.has("scores"):
		pick = Engine3.course_index(str(d.get("course", "")))
		return
	var pr = SaveUtil.read(PREFS_PATH)
	if pr != null:
		pick = Engine3.course_index(str(pr.get("course", "")))

func _course_text() -> String:
	if Engine3.course_count() < 2:
		return ""
	return "‹  %s  ›" % tr(str(Engine3.COURSES[pick].name))

func _course_next() -> void:
	pick = (pick + 1) % Engine3.course_count()
	SaveUtil.write(PREFS_PATH, {"course": str(Engine3.COURSES[pick].id)})

## The saved round is on the course that is picked (another course: PLAY starts a new round there).
func _resume_ok() -> bool:
	var d = SaveUtil.read(SAVE_PATH)
	return d != null and Engine3.course_index(str(d.get("course", ""))) == pick

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not d.has("scores"):
		_new_game()
		return
	engine.reset(Engine3.course_index(str(d.get("course", ""))))
	for s in d.scores:
		engine.record(int(s))
	if engine.done():
		_new_game()
		return
	started = true
	round_recorded = false
	helped = bool(d.get("helped", false))
	helped_hole = int(d.get("helped_hole", -1))
	_paint_ball()
	_level_start()
	_hide_overlays()
	world.load_hole(engine.hole(), engine.course)
	if d.has("pos"):
		world.set_power(float(d.get("power", 0.5)))
		power_bar.set_value_no_signal(world.power)
		world.place(Vector3(float(d.pos[0]), float(d.pos[1]), float(d.pos[2])), int(d.get("strokes", 0)), float(d.get("yaw", PI)))

# ---------- skins ----------

## Classic: a sunny pastel sky. Voodoo: the same course by moonlight.
func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_skin(skin)

func _current_skin() -> String:
	return skin

# ---------- helps (STANDARDS §17) ----------

## ↩ help: the last putt never happened.
func _help_mulligan() -> bool:
	if not started or world.sunk:
		return false
	if not world.mulligan():
		return false
	_mark_helped()
	_save_game()
	return true

func _on_undo() -> void:
	home.try_help(_help_mulligan)

# ---------- looks ----------

func _paint_ball() -> void:
	world.ball_mat.albedo_color = BALLS[ball_set if HomeKit.full_access() else 0][1]

func _add_ball_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Ball"))
	var names: Array = []
	for i in BALLS.size():
		names.append(BALLS[i][0] if sub or i == 0 else "★ " + tr(BALLS[i][0]))
	body.add_child(home.choice_row(names, ball_set if sub else 0, _on_ball_set))

func _on_ball_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_ball_set.bind(i))
		return
	ball_set = i
	SaveUtil.write(LOOK_PATH, {"ball": i})
	_paint_ball()


# ---------- review (tools/box_steps.json; `hub.py boxes` runs on a throwaway save folder) ----------

## A hole's result as the player sees it (message, score card, Next hole), for the §19f box count.
func review_result() -> void:
	info = null   # the made-up putt must not count in any stats
	world.strokes = 1
	world._sink()

# ---------- shared systems (guarded: APK-side) ----------

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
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

## The round so far, drawn as bare text (no boxes): hole numbers, par, and the strokes taken
## (green under par, white on par, pink over). Shown with each hole's result.
## 2026-12-23: a course has 18 holes now; the card shows the nine the hole just played is in (as a
## paper card's front and back), and "=" sums the whole round so far against its par.
class ScoreCard extends Control:
	var scores: Array = []
	var holes: Array = []
	var par_word := "Par"
	var you_word := "You"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_round(s: Array, hs: Array, par_w: String, you_w: String) -> void:
		scores = s.duplicate()
		holes = hs
		par_word = par_w
		you_word = you_w
		visible = true
		queue_redraw()

	func _text(at: Vector2, txt: String, fs: int, col: Color, w: float) -> void:
		var font := get_theme_default_font()
		draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 8, Color("2a1e3a"))
		draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)

	func _draw() -> void:
		#var n: int = Engine3.HOLES.size()
		if holes.is_empty():
			return
		var first: int = (maxi(scores.size() - 1, 0) / 9) * 9
		var n: int = mini(9, holes.size() - first)
		var cw := minf(size.x / (n + 2.6), 58.0)
		var fs := int(clampf(cw * 0.52, 14.0, 28.0))
		var x0 := (size.x - cw * (n + 2.6)) / 2.0
		var rh := size.y / 3.0
		var dim := Color(1, 1, 1, 0.85)
		_text(Vector2(x0, rh * 1.75), par_word, fs, dim, cw * 1.6)
		_text(Vector2(x0, rh * 2.75), you_word, fs, Color.WHITE, cw * 1.6)
		for k in n:
			var x := x0 + cw * (1.6 + k)
			var hi := first + k
			var par: int = holes[hi].par
			_text(Vector2(x, rh * 0.75), str(hi + 1), fs, Color("ffe14f"), cw)
			_text(Vector2(x, rh * 1.75), str(par), fs, dim, cw)
			if hi < scores.size():
				var sc := int(scores[hi])
				_text(Vector2(x, rh * 2.75), str(sc), fs, Color("7dff9a") if sc < par else (Color.WHITE if sc == par else Color("ff8fb0")), cw)
			else:
				_text(Vector2(x, rh * 2.75), "·", fs, dim, cw)
		var tot := 0
		var par_tot := 0
		for k in mini(scores.size(), holes.size()):
			tot += int(scores[k])
			par_tot += int(holes[k].par)
		var xt := x0 + cw * (1.6 + n)
		_text(Vector2(xt, rh * 0.75), "=", fs, Color("ffe14f"), cw)
		_text(Vector2(xt, rh * 1.75), str(par_tot), fs, dim, cw)
		_text(Vector2(xt, rh * 2.75), str(tot), fs, Color.WHITE, cw)

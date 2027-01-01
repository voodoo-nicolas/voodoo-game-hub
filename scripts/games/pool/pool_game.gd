extends Control

## Pool: 8-ball. Drag on the table to aim (the guide shows the first ball
## you'll hit and where it goes), pick where the cue strikes the white ball
## (spin), set the power, shoot. Vs the computer (3 levels) or two players on
## one phone. Classic = wooden table, green cloth; Voodoo = navy cloth, neon
## balls. The table is real 3D since 2026-12-30 (pool_world.gd, in a SubViewport):
## three views, 🎥 or ⚙ Options: behind the cue (drag sideways to turn, up / down
## for a higher or lower camera, tap to aim at a spot), the whole table from where
## a player stands, or from above (both: drag, the cue points at your finger).
## Before that it was one flat picture, the owner's art laid out at 2:1 by
## tools/pool_table_art.py; his skull V still lies on the cloth.

const PoolEngine = preload("res://scripts/games/pool/pool_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S3 Rail List (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/pool/menu_styles.gd")
const HomeKit = preload("res://scripts/games/pool/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/pool/pool_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://pool_save.json"
const SoundLib = preload("res://scripts/games/pool/sound_lib.gd")
const ART := "res://games/pool/landing_bg.jpg"
const World = preload("res://scripts/games/pool/pool_world.gd")
const VIEWS := ["cue", "stand", "top"]
const VIEW_NAMES := ["Behind the cue", "The whole table", "From above"]
const PITCH_LOW := 0.16       # how low / high the camera behind the cue can go (radians)
const PITCH_HIGH := 1.08

const LEVELS := ["Easy", "Normal", "Hard"]
const RAIL_COL := Color("9b4dff")
const P_COLORS := [Color("29e6ff"), Color("ff2bd6")]
const BALL_COLS := {1: Color("ffd23b"), 2: Color("3a8cff"), 3: Color("ff3b4f"), 4: Color("9b4dff"), 5: Color("ff8a2b"),
	6: Color("3bff7d"), 7: Color("c0306a")}
## Classic: the traditional ball colours.
const CLASSIC_BALLS := {1: Color("f2b705"), 2: Color("1f48b0"), 3: Color("d2232a"), 4: Color("5a2a86"), 5: Color("ee6a12"),
	6: Color("15763b"), 7: Color("7a1b22")}
const CLASSIC_P := [Color("f4efe4"), Color("f6c90e")]
const CLASSIC_BG := Color("1b130d")

## Cues a subscriber can pick (looks only): butt, ring, and the glow in Skull mode.
const CUES := [["Classic", Color("4a2a16"), Color("d8b25a"), Color("ffc845")], ["Ruby", Color("9a1b30"), Color("f4d489"), Color("ff4a62")],
	["Violet", Color("5b2fae"), Color("e3d6ff"), Color("b57aff")]]
const LOOK_PATH := "user://pool_look.json"
var cue_set := 0              # ⚙ Options (subscribers)
var shot: Dictionary = {}     # the shot in progress, saved so that Resume plays it out
var scrim: Control           # dark edges behind the names and the controls
var root_box: BoxContainer
var hud_box: BoxContainer
var ctl_box: BoxContainer
var nudge_box: HBoxContainer
var table_margin: MarginContainer
var nudges: Array = []
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var cpu_level: int = 1        # -1 = two players
var started := false
var result_recorded := false
var phase := "aim"            # aim, roll, cpu, over
var phase_t: float = 0.0
var aim: float = -PI / 2.0
var power: float = 0.6
var dragging := ""            # "", "aim" (cue points at the finger), "cue" (moving the white ball), "turn" (behind the cue)
var drag_from := Vector2.ZERO # "turn": where the finger went down
var drag_axis := ""           # "turn": "" (a tap so far), "x" = turning the cue, "y" = camera height
var view := "cue"             # VIEWS
var placing := false          # ball in hand, not put down yet: the camera shows the whole table
var cpu_plan: Dictionary = {}
var cpu_task: int = -1        # WorkerThreadPool task thinking up the computer's shot
var cpu_result: Dictionary = {}
var snapshot: Dictionary = {} # the table before the current shot (for saving)
var run: int = 0              # balls potted this visit
var held_turn: int = 0
var banner := ""
var banner_t: float = 0.0
var spin := Vector2.ZERO      # where the cue hits the white ball: x right, y up (top spin)
var shot_spin := Vector2.ZERO # the spin of the shot in progress (stats)
var skin := "classic"
var world                     # pool_world.gd
var world_view: SubViewportContainer
var opener: Opener

var field: Control
var p_labels: Array = []
var power_bar: Control
var shoot_btn: Button
var view_btn: Button
var spin_btn: Control         # the small white ball by the power bar
var spin_panel: Control       # the big one, to pick the spot
var spin_pad: Control
var end_dialog: Control
var bg_neon: Control
var bg_classic: ColorRect

func _ready() -> void:
	preload("res://scripts/games/pool/pool_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = PoolEngine.new()
	engine.reset()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		cue_set = clampi(int(look.get("cue", 0)), 0, CUES.size() - 1)
		if VIEWS.has(look.get("view", "")):
			view = look.view
	_build_ui()
	if look is Dictionary:
		world.pitch = clampf(float(look.get("pitch", world.pitch)), PITCH_LOW, PITCH_HIGH)
	_music("prepare", "calm", 2)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg_neon = HomeKit.backdrop()
	add_child(bg_neon)
	bg_classic = ColorRect.new()
	bg_classic.color = CLASSIC_BG
	bg_classic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_classic.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg_classic)
	_build_world()

	var root := BoxContainer.new()   # one column; in a wide window three side by side (_layout)
	root.vertical = true
	root_box = root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := BoxContainer.new()
	hud_box = bar
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	for i in 2:
		var l := HomeKit.label("", 22, P_COLORS[i], true, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bar.add_child(l)
		p_labels.append(l)
	view_btn = Button.new()
	view_btn.tooltip_text = tr("🎥 View")
	view_btn.draw.connect(_draw_view_icon)
	view_btn.custom_minimum_size = Vector2(76, 64)
	view_btn.focus_mode = Control.FOCUS_NONE
	HomeKit.bare_button(view_btn, Color.WHITE)   # §19f: no box
	view_btn.pressed.connect(_next_view)
	bar.add_child(view_btn)

	var fm := MarginContainer.new()
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_left", 8)
	fm.add_theme_constant_override("margin_right", 8)
	root.add_child(fm)
	table_margin = fm
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(_on_field_resized)
	fm.add_child(field)

	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 26)
	cm.add_theme_constant_override("margin_left", 14)
	cm.add_theme_constant_override("margin_right", 14)
	root.add_child(cm)
	var row := BoxContainer.new()
	ctl_box = row
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	cm.add_child(row)
	nudge_box = HBoxContainer.new()   # wide only: ⟲ and ⟳ side by side
	nudge_box.alignment = BoxContainer.ALIGNMENT_CENTER
	nudge_box.add_theme_constant_override("separation", 40)
	nudge_box.visible = false
	row.add_child(nudge_box)
	spin_btn = Control.new()
	spin_btn.custom_minimum_size = Vector2(84, 84)
	spin_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	spin_btn.draw.connect(_draw_spin_small)
	spin_btn.gui_input.connect(_on_spin_btn_input)
	row.add_child(spin_btn)
	row.add_child(_fine_button("⟲", -1))
	power_bar = Control.new()
	power_bar.custom_minimum_size = Vector2(0, 84)
	power_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	power_bar.draw.connect(_draw_power)
	power_bar.gui_input.connect(_on_power_input)
	row.add_child(power_bar)
	row.add_child(_fine_button("⟳", 1))
	shoot_btn = HomeKit.neon_button("🎱 " + tr("Shoot"), HomeKit.LIME, 26, 84)
	shoot_btn.custom_minimum_size.x = 140
	shoot_btn.set_meta("sfx", "")
	shoot_btn.pressed.connect(_on_shoot)
	row.add_child(shoot_btn)

	_build_spin_panel()

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	var ends := end_dialog.find_children("*", "Button", true, false)
	if ends.size() > 1:
		HomeKit.bare_button(ends[1], Color.WHITE)   # §19f: only Play Again keeps its box

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	modes.append({"text": "👥 2 Players", "sub": "Take turns on one phone", "multi": true, "action": _new_game.bind(-1)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S3 Rail List; colours triadic yellow/red/blue balls.
		"landing": "rail",
		"landing_style": MenuStyles,
		"title_font": "res://games/pool/title.ttf",
		"title_colors": [Color("ffd23c"), Color("e83a3a"), Color("3a6cff")],
		"landing_colors": [Color("06180e"), Color("0e2e1a")],
		"menu_color": Color("ffd23c"),
		"landing_art": true,
		"art": ART,
		"help": HELP,
		"info": info,
		"play_look": "pool", "play_color": Color("2a6fc4"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"solo_heading": "vs Computer",
		"subtitle": "8-ball. Solids or stripes, then the black. Chalk up.",
		# No "logo" over the art (the picture is already a table); _draw_home_logo stays for reference.
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_view_options,
		# No help in a match against an opponent (money model, owner 2026-12-23; hub.py NO_HELPS). Until 2026-12-24:
		# "helps": [{"text": "✋ Ball in hand", "how": "On your turn, lets you put the white ball anywhere before you shoot.", "action": _help_hand}],
		"board": "Wins",
		"board_note": "Games won against the computer, at any level.",
	})
	add_child(home)
	if info:
		add_child(info)
	_set_skin(skin)
	resized.connect(_layout)
	_layout()

func _fine_button(text: String, dir: int) -> Button:
	var b := HomeKit.neon_button(text, HomeKit.CYAN, 34, 84)
	HomeKit.bare_button(b, HomeKit.CYAN)   # §19f: no box
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(key, HomeKit.CYAN)
	nudges.append(b)
	b.custom_minimum_size.x = 70
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("sfx", "")
	b.button_down.connect(_fine_down.bind(dir))
	b.button_up.connect(_fine_up)
	return b

## The 3D view fills the screen; names and controls lie on top of it, off the table. Tall: names above, controls
## below. Wide: names left, controls right (the free middle is what the cameras fit the table into).
func _layout() -> void:
	var wide := size.x > size.y * 1.1
	root_box.vertical = not wide
	hud_box.vertical = wide
	ctl_box.vertical = wide
	for col in [hud_box.get_parent(), ctl_box.get_parent()]:
		(col as Control).size_flags_horizontal = Control.SIZE_FILL
	(hud_box.get_parent() as Control).custom_minimum_size.x = clampf(size.x * 0.14, 150.0, 230.0) if wide else 0.0
	(ctl_box.get_parent() as Control).custom_minimum_size.x = clampf(size.x * 0.21, 220.0, 330.0) if wide else 0.0
	table_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in nudges:
		var want: Node = nudge_box if wide else ctl_box
		if (b as Node).get_parent() != want:
			(b as Node).get_parent().remove_child(b)
			want.add_child(b)
	nudge_box.visible = wide
	# tall: white ball, ⟲, power, ⟳, Shoot; wide: white ball, ⟲ ⟳, power, Shoot
	var order: Array = [spin_btn, nudge_box, power_bar, shoot_btn] if wide else [nudge_box, spin_btn, nudges[0], power_bar, nudges[1], shoot_btn]
	for i in order.size():
		ctl_box.move_child(order[i], i)
	for l in p_labels:
		(l as Label).size_flags_vertical = Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
	ctl_box.add_theme_constant_override("separation", 14 if wide else 8)
	hud_box.add_theme_constant_override("separation", 24 if wide else 10)
	scrim.queue_redraw()
	field.queue_redraw()

## Tells the 3D view which part of the screen the table may use.
func _on_field_resized() -> void:
	field.queue_redraw()
	if world:
		world.safe = Rect2(field.global_position - world_view.global_position, field.size)
	if opener:
		opener.touch()

## Dark behind the names and the controls, fading out towards the table, so that they read on any view.
func _draw_scrim() -> void:
	var s := scrim.size
	var dark := Color(0, 0, 0, 0.72)
	var none := Color(0, 0, 0, 0.0)
	var cols := PackedColorArray([dark, dark, none, none])
	if size.x > size.y * 1.1:
		var w := s.x * 0.2
		scrim.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(0, s.y), Vector2(w, s.y), Vector2(w, 0)]), cols)
		w = s.x * 0.27
		scrim.draw_polygon(PackedVector2Array([Vector2(s.x, 0), s, Vector2(s.x - w, s.y), Vector2(s.x - w, 0)]), cols)
	else:
		scrim.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, 150), Vector2(0, 150)]), cols)
		scrim.draw_polygon(PackedVector2Array([Vector2(0, s.y), s, Vector2(s.x, s.y - 210), Vector2(0, s.y - 210)]), cols)

# ---------- the 3D view ----------

func _build_world() -> void:
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers; small Intel chips draw the 3D at 60% size with FXAA
	# (same rules as Air Hockey and Mini Golf 3D). Names, controls and menus stay sharp.
	vp.msaa_3d = Viewport.MSAA_DISABLED if World.old_adreno() or World.weak_gpu() else Viewport.MSAA_2X
	if World.weak_gpu():
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.scaling_3d_scale = 0.6
	vc.add_child(vp)
	world_view = vc
	world = World.new()
	world.mode = view
	vp.add_child(world)
	scrim = Control.new()
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.draw.connect(_draw_scrim)
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	opener = Opener.new(self, vp)
	add_child(opener)

## Builds the 3D hall piece by piece behind the Landing (after the hub's intro video: compiling everything at
## once froze it, Air Hockey 2026-12-21), then draws it only while a game is on screen.
class Opener extends Node:
	const INTRO := "intro_video.gd"
	var game
	var vp: SubViewport
	var ready_ := false
	var calm := 0
	var frame := 0
	var extra := 0           # frames still to draw although the game stands still (a new size, look or view)

	func _init(p_game, p_vp: SubViewport) -> void:
		game = p_game
		vp = p_vp
		process_mode = Node.PROCESS_MODE_ALWAYS   # the Landing pauses the tree

	func touch(frames := 4) -> void:
		extra = maxi(extra, frames)

	func _intro_on() -> bool:
		for n in get_tree().root.get_children():
			var s: Script = n.get_script()
			if s != null and s.resource_path.ends_with(INTRO) and not n.is_queued_for_deletion():
				return true
		return false

	func _process(_delta: float) -> void:
		frame += 1
		if not ready_:
			if frame < 3 or _intro_on():
				return
			calm += 1
			if calm >= 6 and frame % 2 == 0 and not game.world.warm_step():
				_done()
			return
		var on: bool = not get_tree().paused and (game.started or game.phase == "over")
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on or extra > 0 else SubViewport.UPDATE_DISABLED
		extra = maxi(0, extra - 1)

	func _done() -> void:
		ready_ = true
		game.bg_neon.visible = false
		game._dress()
		touch()

	## A game starts before everything is in: build the rest now.
	func finish() -> void:
		if ready_:
			return
		while game.world.warm_step():
			pass
		_done()

## The look in use, on everything 3D.
func _dress() -> void:
	world.set_skin(skin == "voodoo")
	world.set_ball_colors(BALL_COLS if skin == "voodoo" else CLASSIC_BALLS)
	world.set_cue_look(_cue_look())
	opener.touch()

func _set_view(v: String) -> void:
	view = v
	world.set_mode(v)
	placing = false
	dragging = ""
	_save_look()
	opener.touch(90)

## A white film camera (the emoji is dark on dark).
func _draw_view_icon() -> void:
	var c := view_btn.size / 2.0
	var w := Color(1, 1, 1, 0.92)
	view_btn.draw_rect(Rect2(c + Vector2(-19, -8), Vector2(25, 19)), w)
	view_btn.draw_colored_polygon(PackedVector2Array([c + Vector2(8, 0), c + Vector2(19, -8), c + Vector2(19, 11), c + Vector2(8, 4)]), w)
	view_btn.draw_circle(c + Vector2(-13, -14), 5.5, w)
	view_btn.draw_circle(c + Vector2(-1, -14), 5.5, w)

func _next_view() -> void:
	var i := (VIEWS.find(view) + 1) % VIEWS.size()
	_set_view(VIEWS[i])
	_show_banner(tr(VIEW_NAMES[i]), 1.2)

func _add_view_options(body: Control) -> void:
	body.add_child(home.section("🎥 View"))
	body.add_child(home.choice_row(["Cue", "Table", "Above"], VIEWS.find(view), _pick_view))
	_add_cue_options(body)

func _pick_view(i: int) -> void:
	_set_view(VIEWS[i])

func _save_look() -> void:
	SaveUtil.write(LOOK_PATH, {"cue": cue_set, "view": view, "pitch": world.pitch})

## Shows the table as it is now; called every frame of a game.
func _show_world(delta: float) -> void:
	world.stage = "wait" if phase == "cpu" else ("roll" if phase != "aim" else ("place" if placing else "aim"))
	world.frozen = dragging == "cue"
	var aiming := phase == "aim" or (phase == "cpu" and not cpu_plan.is_empty())
	world.show_table(engine, aim, power, spin if phase == "aim" else Vector2.ZERO, aiming, delta)
	_show_guide()

func _fine_down(dir: int) -> void:
	held_turn = dir
	_turn_aim(dir * 0.004)

func _fine_up() -> void:
	held_turn = 0

# ---------- flow ----------

func _new_game(level: int) -> void:
	cpu_level = level
	_restart()

func _restart() -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.reset()
	world.forget_balls()
	_begin()

func _begin() -> void:
	opener.finish()
	started = true
	result_recorded = false
	end_dialog.visible = false
	run = 0
	_music("play", "calm", 2)
	_start_turn()
	world.snap()

func _human() -> bool:
	return cpu_level < 0 or engine.turn == 0

func _name(i: int) -> String:
	if cpu_level >= 0:
		return tr("You") if i == 0 else tr("Computer")
	return tr("Player %d") % (i + 1)

func _start_turn() -> void:
	snapshot = engine.to_dict()
	if engine.ball_in_hand and not engine.break_shot:
		_show_banner(tr("Ball in hand: %s") % _name(engine.turn))
	spin = Vector2.ZERO
	placing = engine.ball_in_hand and not engine.break_shot
	if _human():
		phase = "aim"
		# The cue stays where the last shot left it: finding the shot is the
		# player's job (it used to point at the best pot, so Shoot could just
		# be spammed). Only the break starts pointing up at the rack.
		if engine.break_shot:
			aim = -PI / 2.0
	else:
		phase = "cpu"
		phase_t = 0.0
		cpu_plan = {}
	_update_ui()

func _show_banner(text: String, t: float = 1.8) -> void:
	banner = text
	banner_t = t

func _update_ui() -> void:
	for i in 2:
		var g: int = engine.groups[i]
		var what := ""
		if g >= 0:
			what = "\n" + (tr("Solids") if g == 0 else tr("Stripes")) + " · %d" % engine.remaining(g)
			if engine.remaining(g) == 0:
				what = "\n" + tr("On the 8")
		var mark := "▶ " if engine.turn == i and phase != "over" else ""
		p_labels[i].text = mark + _name(i) + what
		p_labels[i].modulate.a = 1.0 if engine.turn == i else 0.5
	var mine := phase == "aim" and _human()
	shoot_btn.disabled = not mine
	shoot_btn.visible = phase != "over"
	power_bar.modulate.a = 1.0 if mine else 0.4
	spin_btn.modulate.a = 1.0 if mine else 0.4
	if not mine:
		spin_panel.visible = false
	if world.built:
		world.set_cue_look(_cue_look())
		world.mats.cloth.set_shader_parameter("kitchen", 1.0 if engine.break_shot else 0.0)
	field.queue_redraw()
	power_bar.queue_redraw()
	spin_btn.queue_redraw()

func _turn_aim(d: float) -> void:
	if phase == "aim" and _human():
		aim = wrapf(aim + d, -PI, PI)
		field.queue_redraw()

func _on_shoot() -> void:
	if phase != "aim" or not _human() or not started:
		return
	spin_panel.visible = false
	_shoot(Vector2.RIGHT.rotated(aim), power, spin)

func _shoot(dir: Vector2, p: float, s: Vector2 = Vector2.ZERO) -> void:
	snapshot = engine.to_dict()
	shot = {"dir": [dir.x, dir.y], "power": p, "spin": [s.x, s.y]}
	world.strike(p)
	engine.shoot(dir, p, s)
	shot_spin = s
	SoundLib.play(self, "impact/wood_light", lerpf(-8.0, 0.0, p))
	phase = "roll"
	_update_ui()

func _process(delta: float) -> void:
	if not started:
		if phase == "over":
			_show_world(minf(delta, 0.05))   # the last ball still drops
		return
	delta = minf(delta, 0.05)
	banner_t = maxf(0.0, banner_t - delta)
	if held_turn != 0:
		_turn_aim(held_turn * 0.12 * delta)
	match phase:
		"roll":
			for e in engine.step(delta):
				match e:
					"click":
						SoundLib.play(self, "casino/chips_collide")
					"rail":
						SoundLib.play(self, "impact/soft_medium", -4.0)
					"pot":
						SoundLib.play(self, "impact/wood_heavy", -2.0)
			if not engine.moving:
				_after_shot()
		"cpu":
			_cpu_step(delta)
	_show_world(delta)
	field.queue_redraw()

func _after_shot() -> void:
	var shooter: int = engine.turn
	var res: Dictionary = engine.resolve()
	var own := 0
	for n in res.potted:
		if n != 0 and n != 8 and (engine.groups[shooter] < 0 or PoolEngine.group_of(n) == engine.groups[shooter]):
			own += 1
	if res.winner >= 0:
		_game_over(res)
		return
	if own > 0 and not res.foul:
		run += own
		if info and _is_me(shooter):
			info.add("Balls potted", own)
			info.high("Longest run", run)
			if shot_spin.length() > 0.25:
				info.add("Pots with spin", own)
	if res.foul:
		_sfx("invalid")
		_show_banner(tr("Foul: %s") % tr(res.reason) + "\n" + tr("Ball in hand: %s") % _name(engine.turn), 2.4)
	elif res.assigned:
		var g: int = engine.groups[shooter]
		_show_banner(_name(shooter) + ": " + (tr("Solids") if g == 0 else tr("Stripes")), 2.0)
	if not res.again:
		run = 0
	_start_turn()

## The phone's owner: player 1 vs the computer (stats count only them).
func _is_me(p: int) -> bool:
	return cpu_level >= 0 and p == 0

## The computer thinks on a worker thread (Hard tries shots for real), so
## the screen keeps moving.
func _cpu_think() -> void:
	cpu_result = engine.cpu_shot(cpu_level)

func _exit_tree() -> void:
	if cpu_task >= 0:
		WorkerThreadPool.wait_for_task_completion(cpu_task)
		cpu_task = -1

func _cpu_step(delta: float) -> void:
	phase_t += delta
	if cpu_plan.is_empty() and cpu_task < 0 and phase_t > 0.6:
		cpu_result = {}
		cpu_task = WorkerThreadPool.add_task(_cpu_think)
	if cpu_task >= 0:
		if not WorkerThreadPool.is_task_completed(cpu_task):
			return
		WorkerThreadPool.wait_for_task_completion(cpu_task)
		cpu_task = -1
		cpu_plan = cpu_result
		var from: Vector2 = engine.balls[0].p
		var target: Vector2 = from + cpu_plan.dir
		phase_t = 0.6
		cpu_plan["angle"] = (target - from).angle()
	if cpu_plan.is_empty():
		return
	var da := wrapf(cpu_plan.angle - aim, -PI, PI)
	aim = wrapf(aim + clampf(da, -2.5 * delta, 2.5 * delta), -PI, PI)
	power = move_toward(power, cpu_plan.power, delta * 1.5)
	power_bar.queue_redraw()
	if absf(da) < 0.002 and absf(power - cpu_plan.power) < 0.01 and phase_t > 1.4:
		_shoot(cpu_plan.dir, cpu_plan.power)

func _game_over(res: Dictionary) -> void:
	phase = "over"
	started = false
	SaveUtil.delete(SAVE_PATH)
	_update_ui()
	if result_recorded:
		return
	result_recorded = true
	var w: int = res.winner
	var msg: String
	var how := tr("Sank the 8!") if not res.foul else tr("The 8 went down early — or with a foul.")
	if cpu_level >= 0:
		msg = tr("You win!") if w == 0 else tr("The computer wins!")
	else:
		msg = tr("%s wins!") % _name(w)
	msg = how + "\n" + msg
	if info:
		if cpu_level >= 0:
			info.result("win" if w == 0 else "loss")
			if w == 0:
				info.add("Wins (%s)" % LEVELS[cpu_level])
			msg += "\n" + info.summary(["Wins", "Losses", "Best streak"])
		else:
			info.add("2-player games")
			info.celebrate(msg)
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

# ---------- input ----------

func _on_field_input(event: InputEvent) -> void:
	if phase != "aim" or not _human() or not started:
		return
	var wheel: bool = event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	if wheel and view == "cue":
		_tip_camera(-0.05 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.05)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position)
		else:
			_release(event.position)
	elif event is InputEventMouseMotion and dragging != "":
		_drag(event.position, event.relative)

func _press(pos: Vector2) -> void:
	var w := _to_world(pos)
	var white: Vector2 = engine.balls[0].p
	if engine.ball_in_hand and (w.distance_to(white) < PoolEngine.R * 3.5 or _to_screen(white).distance_to(pos) < 44.0):
		dragging = "cue"
	elif view == "cue" and not placing:
		dragging = "turn"
		drag_from = pos
		drag_axis = ""
	else:
		dragging = "aim"
		_point_at(w)

func _drag(pos: Vector2, rel: Vector2) -> void:
	match dragging:
		"cue":
			var w := _to_world(pos)
			var p := Vector2(clampf(w.x, PoolEngine.R, PoolEngine.W - PoolEngine.R), clampf(w.y, PoolEngine.R, PoolEngine.H - PoolEngine.R))
			if engine.break_shot:
				p.y = maxf(p.y, PoolEngine.KITCHEN_Y)
			engine.place_cue(p)
		"aim":
			_point_at(_to_world(pos))
		"turn":
			if drag_axis == "":
				var d := pos - drag_from
				if d.length() < 9.0:
					return
				drag_axis = "x" if absf(d.x) >= absf(d.y) else "y"
				return
			if drag_axis == "x":
				# slow drags turn finer: about the view's own width per screen, a third of it when creeping
				_turn_aim(rel.x / size.x * 0.75 * clampf(absf(rel.x) / 7.0, 0.35, 1.5))
			else:
				_tip_camera(-rel.y / size.y * 1.6)

func _release(pos: Vector2) -> void:
	if dragging == "turn":
		if drag_axis == "":      # a tap: aim at that spot
			_point_at(_to_world(pos))
			world.glide()
		elif drag_axis == "y":
			_save_look()
	elif dragging == "aim":
		placing = false          # the ball lies where it lies: the camera goes down behind it
	dragging = ""

func _point_at(w: Vector2) -> void:
	var d: Vector2 = w - engine.balls[0].p
	if d.length() > PoolEngine.R:
		aim = d.angle()

func _tip_camera(d: float) -> void:
	world.pitch = clampf(world.pitch + d, PITCH_LOW, PITCH_HIGH)

func _on_power_input(event: InputEvent) -> void:
	if phase != "aim" or not _human():
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)):
		power = clampf((event.position.x - 10.0) / (power_bar.size.x - 20.0), 0.05, 1.0)
		power_bar.queue_redraw()

# ---------- drawing ----------

## Finger on `field` <-> table (engine units).
func _to_world(p: Vector2) -> Vector2:
	return world.screen_to_table(p + field.global_position - world_view.global_position)

func _to_screen(p: Vector2) -> Vector2:
	return world.table_to_screen(p) - field.global_position + world_view.global_position

func _draw_field() -> void:
	if banner_t > 0.0:
		var lines := banner.split("\n")
		for i in lines.size():
			HomeKit.glow_text(field, Vector2(field.size.x / 2.0, field.size.y * 0.06 + i * 40.0), lines[i], int(clampf(field.size.x / 18.0, 20, 36)), HomeKit.WHITE)

## The aiming lines on the cloth.
func _show_guide() -> void:
	if phase != "aim" and phase != "cpu":
		world.set_guide([], [])
		return
	var cue: Vector2 = engine.balls[0].p
	var lines: Array = []
	var rings: Array = []
	if engine.ball_in_hand and phase == "aim" and _human():
		rings.append([cue, PoolEngine.R * (1.9 + 0.12 * sin(Time.get_ticks_msec() / 200.0)), Color(HomeKit.LIME, 0.85), 2.2])
	if phase == "cpu" and cpu_plan.is_empty():
		world.set_guide(lines, rings)
		return
	var dir := Vector2.RIGHT.rotated(aim)
	var hit: Dictionary = engine.first_contact(cue, dir)
	var edge: float = World._edge_distance(cue, dir)
	if hit.is_empty():
		lines.append([cue + dir * PoolEngine.R, cue + dir * maxf(edge - PoolEngine.R, PoolEngine.R), Color(1, 1, 1, 0.45), 1.6])
		world.set_guide(lines, rings)
		return
	var ghost: Vector2 = hit.ghost
	var obj: Vector2 = engine.balls[hit.n].p
	var legal: bool = engine.break_shot or engine.targets(engine.turn).has(hit.n)
	var col := Color(1, 1, 1, 0.8) if legal else Color(HomeKit.PINK, 0.9)
	lines.append([cue + dir * PoolEngine.R, ghost, col, 1.6])
	rings.append([ghost, PoolEngine.R, col, 1.6])
	var od := (obj - ghost).normalized()
	lines.append([obj + od * PoolEngine.R, obj + od * minf(140.0, maxf(World._edge_distance(obj, od), PoolEngine.R)), Color(col, 0.7), 2.2])
	# Where the cue ball heads after the hit (90° to the object ball's path),
	# bent forward by follow or back by draw: the spin it still has when it
	# gets there (back spin wears off on a long, soft shot).
	var tang := dir - od * dir.dot(od)
	var s: Vector2 = spin if _human() else Vector2.ZERO
	var r_left: float = PoolEngine.roll_after(s.y, cue.distance_to(ghost), power)
	var after := tang + dir * r_left * PoolEngine.FOLLOW * dir.dot(od)
	if after.length() > 0.05:
		lines.append([ghost, ghost + after * 90.0, Color(1, 1, 1, 0.38), 1.6])
	world.set_guide(lines, rings, ghost, col)

func _draw_ball(c: CanvasItem, p: Vector2, r: float, n: int) -> void:
	if skin != "voodoo":
		_draw_classic_ball(c, p, r, n)
		return
	if n == 0:
		_disc(c, p, r, Color(0.92, 0.95, 1.0))
		_halo(c, p, r, HomeKit.WHITE, 1.2)
		return
	if n == 8:
		_disc(c, p, r, Color(0.06, 0.06, 0.08))
		_halo(c, p, r, Color(0.8, 0.8, 0.9), 1.2)
	else:
		var col: Color = BALL_COLS[n if n < 8 else n - 8]
		if n < 8:
			_disc(c, p, r, col.darkened(0.15))
		else:
			_disc(c, p, r, Color(0.9, 0.92, 0.96))
			var band := PackedVector2Array()
			for i in 25:
				var a := TAU * i / 24.0
				band.append(p + Vector2(cos(a), clampf(sin(a), -0.55, 0.55)) * r)
			c.draw_colored_polygon(band, col.darkened(0.15))
		_halo(c, p, r, col, 1.2)
	if r >= 11.0:
		_disc(c, p, r * 0.45, Color(1, 1, 1, 0.9))
		var font := ThemeDB.fallback_font
		var fs := int(r * 0.75)
		c.draw_string(font, p + Vector2(-r, fs * 0.36), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(0.05, 0.05, 0.08))
	_disc(c, p + Vector2(-r * 0.35, -r * 0.4), r * 0.18, Color(1, 1, 1, 0.5))

## Classic: solid traditional colours, a soft shadow on the cloth, no glow.
func _draw_classic_ball(c: CanvasItem, p: Vector2, r: float, n: int) -> void:
	var ivory := Color("f5f1e4")
	var col: Color = ivory
	if n == 8:
		col = Color("161616")
	elif n != 0:
		col = CLASSIC_BALLS[n if n < 8 else n - 8]
	var face: Color = ivory if n > 8 else col
	_disc(c, p + Vector2(r * 0.18, r * 0.24), r * 1.02, Color(0, 0, 0, 0.35))
	_disc(c, p, r, face.darkened(0.3))
	_disc(c, p - Vector2(r, r) * 0.1, r * 0.88, face)
	if n > 8:
		var band := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			band.append(p + Vector2(cos(a) * 0.97, clampf(sin(a), -0.55, 0.55)) * r)
		c.draw_colored_polygon(band, col)
	if n != 0 and r >= 9.0:
		_disc(c, p, r * 0.45, ivory)
		var fs := int(r * 0.75)
		c.draw_string(ThemeDB.fallback_font, p + Vector2(-r, fs * 0.36), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(0.05, 0.05, 0.08))
	_disc(c, p + Vector2(-r * 0.35, -r * 0.4), r * 0.2, Color(1, 1, 1, 0.55))

## Balls are drawn from two textures (one draw each): draw_circle and
## draw_arc cost 60-110 µs a call in Godot 4.7, and 16 balls redraw every frame.
static var _disc_tex: Array = []  # white discs, 16 / 64 / 256 px
static var _halo_tex: Texture2D   # a soft ring: the neon glow round a ball

func _disc_texture(px: float) -> Texture2D:
	if _disc_tex.is_empty():
		for s in [16, 64, 256]:
			var g := Gradient.new()
			g.set_offset(0, 0.0)
			g.set_color(0, Color.WHITE)
			g.set_offset(1, 1.0)
			g.set_color(1, Color(1, 1, 1, 0))
			g.add_point(1.0 - 2.0 / float(s), Color.WHITE)  # solid to one texel from the rim
			var tex := GradientTexture2D.new()
			tex.gradient = g
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(0.5, 0.5)
			tex.fill_to = Vector2(1.0, 0.5)
			tex.width = s
			tex.height = s
			_disc_tex.append(tex)
	if px <= 16.0:
		return _disc_tex[0]
	return _disc_tex[1] if px <= 64.0 else _disc_tex[2]

## A filled circle (like draw_circle).
func _disc(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	if r > 0.0:
		c.draw_texture_rect(_disc_texture(r * 2.0), Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), false, col)

## The neon glow round a ball of radius r (was HomeKit.glow_circle: 3 arcs).
## w is kept for the old call's shape.
func _halo(c: CanvasItem, p: Vector2, r: float, col: Color, _w: float = 1.2) -> void:
	if _halo_tex == null:
		var g := Gradient.new()
		g.set_offset(0, 0.0)
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_offset(1, 1.0)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.62, Color(1, 1, 1, 0))
		g.add_point(0.70, Color(1, 1, 1, 1))  # the ball's edge at 1/1.4 of the halo
		g.add_point(0.74, Color(1, 1, 1, 0.45))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		_halo_tex = tex
	var hr := r * 1.4
	c.draw_texture_rect(_halo_tex, Rect2(p.x - hr, p.y - hr, hr * 2.0, hr * 2.0), false, col)

# ---------- spin ----------

func _build_spin_panel() -> void:
	spin_panel = Control.new()
	spin_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	spin_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	spin_panel.gui_input.connect(_on_spin_panel_input)
	spin_panel.visible = false
	add_child(spin_panel)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.72)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	spin_panel.add_child(veil)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	spin_panel.add_child(center)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	col.add_child(HomeKit.label(tr("Where the cue hits the white ball"), 24, HomeKit.WHITE, true, true))
	spin_pad = Control.new()
	spin_pad.custom_minimum_size = Vector2(520, 360)
	spin_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	spin_pad.draw.connect(_draw_spin_pad)
	spin_pad.gui_input.connect(_on_spin_pad_input)
	col.add_child(spin_pad)
	var hint := HomeKit.label("", 20, HomeKit.DIM, true, true)
	hint.custom_minimum_size = Vector2(420, 90)
	hint.name = "Hint"
	col.add_child(hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var reset := HomeKit.neon_button("⊙ " + tr("Centre"), HomeKit.CYAN, 24, 72)
	reset.custom_minimum_size.x = 170
	reset.pressed.connect(_set_spin.bind(Vector2.ZERO))
	row.add_child(reset)
	var done := HomeKit.neon_button("✓ " + tr("Done"), HomeKit.LIME, 24, 72)
	done.name = "SpinDone"
	done.custom_minimum_size.x = 170
	done.pressed.connect(_close_spin)
	row.add_child(done)

func _on_spin_btn_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if phase == "aim" and _human() and started:
			dragging = ""
			_set_spin(spin)
			_open_spin()

## The big white ball, sized so that Done always fits under it.
func _open_spin() -> void:
	spin_pad.custom_minimum_size.y = clampf(size.y - 280.0, 190.0, 360.0)
	spin_panel.visible = true

func _close_spin() -> void:
	spin_panel.visible = false

## A tap on the dark space round the big ball closes it.
func _on_spin_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_close_spin()

func _pad_radius() -> float:
	return minf(spin_pad.size.x, spin_pad.size.y) / 2.0 - 40.0

func _on_spin_pad_input(event: InputEvent) -> void:
	var press: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var drag: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if not press and not drag:
		return
	var d: Vector2 = (event.position - spin_pad.size / 2.0) / (_pad_radius() * 0.75)
	var s := Vector2(d.x, -d.y).limit_length(1.0)
	if s.length() < 0.1:
		s = Vector2.ZERO
	_set_spin(s)

func _set_spin(s: Vector2) -> void:
	spin = s
	spin_pad.queue_redraw()
	spin_btn.queue_redraw()
	field.queue_redraw()
	var lines: Array = []
	if s.y > 0.25:
		lines.append(tr("Top spin: the white ball follows the ball it hits."))
	elif s.y < -0.25:
		lines.append(tr("Back spin: the white ball comes back after a full hit. It wears off on long, soft shots."))
	if s.x > 0.25:
		lines.append(tr("Right spin: the white ball kicks to the right off a cushion."))
	elif s.x < -0.25:
		lines.append(tr("Left spin: the white ball kicks to the left off a cushion."))
	if lines.is_empty():
		lines.append(tr("Centre: a plain hit. Drag on the ball to add spin."))
	var hint := spin_panel.find_child("Hint", true, false) as Label
	if hint:
		hint.text = "\n".join(lines)

## The white ball with the cue's mark on it; r = the ball, the mark stays
## inside 3/4 of it (further out the cue would slip off).
func _draw_cue_face(c: CanvasItem, ctr: Vector2, r: float) -> void:
	c.draw_circle(ctr + Vector2(r * 0.06, r * 0.08), r, Color(0, 0, 0, 0.4))
	c.draw_circle(ctr, r, Color("d9d4c6"))
	c.draw_circle(ctr - Vector2(r, r) * 0.06, r * 0.93, Color("f5f1e4"))
	if skin == "voodoo":
		HomeKit.glow_circle(c, ctr, r, HomeKit.CYAN, 1.2)
	var mark := ctr + Vector2(spin.x, -spin.y) * r * 0.75
	c.draw_circle(mark, maxf(4.0, r * 0.13), Color("d2232a"))

func _draw_spin_small() -> void:
	var s := spin_btn.size
	_draw_cue_face(spin_btn, s / 2.0, minf(s.x, s.y) / 2.0 - 6.0)

func _draw_spin_pad() -> void:
	var c := spin_pad
	var ctr := c.size / 2.0
	var r := _pad_radius()
	_draw_cue_face(c, ctr, r)
	var faint := Color(0.2, 0.2, 0.25, 0.35)
	c.draw_line(ctr - Vector2(r * 0.75, 0), ctr + Vector2(r * 0.75, 0), faint, 1.5, true)
	c.draw_line(ctr - Vector2(0, r * 0.75), ctr + Vector2(0, r * 0.75), faint, 1.5, true)
	c.draw_arc(ctr, r * 0.75, 0, TAU, 48, faint, 1.5, true)
	var font := ThemeDB.fallback_font
	var fs := 20
	var w := c.size.x
	c.draw_string(font, Vector2(0, ctr.y - r - 12), tr("Top spin"), HORIZONTAL_ALIGNMENT_CENTER, w, fs, HomeKit.WHITE)
	c.draw_string(font, Vector2(0, ctr.y + r + 28), tr("Back spin"), HORIZONTAL_ALIGNMENT_CENTER, w, fs, HomeKit.WHITE)
	c.draw_string(font, Vector2(0, ctr.y + 7), tr("Left spin"), HORIZONTAL_ALIGNMENT_LEFT, ctr.x - r - 8, fs, HomeKit.WHITE)
	c.draw_string(font, Vector2(ctr.x + r + 8, ctr.y + 7), tr("Right spin"), HORIZONTAL_ALIGNMENT_RIGHT, ctr.x - r - 8, fs, HomeKit.WHITE)

# ---------- skins ----------

## Classic (wooden table, green cloth, traditional balls) or Voodoo (navy
## cloth with the neon skull, glowing balls). Called by the Landing kit.
func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	var neon := skin == "voodoo"
	bg_neon.visible = neon and not world.built
	bg_classic.visible = not neon
	for i in p_labels.size():
		p_labels[i].add_theme_color_override("font_color", P_COLORS[i] if neon else CLASSIC_P[i])
	if world.built:
		_dress()
	field.queue_redraw()
	spin_btn.queue_redraw()
	spin_pad.queue_redraw()

## A wedge of bars, green to red: the higher the power, the more of them are lit.
func _draw_power() -> void:
	var c := power_bar
	var s := power_bar.size
	var n := clampi(int((s.x - 20.0) / 9.0), 8, 40)
	var step := (s.x - 20.0) / n
	var foot := s.y * 0.86
	for i in n:
		var u := (i + 0.5) / n
		var h := lerpf(0.14, 0.56, u) * s.y
		var col := Color.from_hsv(lerpf(0.36, 0.0, u), 0.85, 0.95) if u <= power else Color(1, 1, 1, 0.16)
		c.draw_rect(Rect2(10.0 + i * step + 1.0, foot - h, step - 3.0, h), col)
	var label := tr("Power %d%%") % int(power * 100)      # may stand out on both sides: a narrow wedge must not cut it
	var wide := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	c.draw_string(ThemeDB.fallback_font, Vector2((s.x - wide) / 2.0, s.y * 0.24), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, HomeKit.WHITE)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var k := minf(s.y / 170.0, 1.4)
	var o := s / 2.0
	var r := 14.0 * k
	var tri := [1, 9, 2, 10, 8, 3]
	var idx := 0
	for row in 3:
		for j in row + 1:
			_draw_ball(c, o + Vector2((j - row / 2.0) * r * 2.05 + 40 * k, -row * r * 1.8 - 10 * k), r, tri[idx])
			idx += 1
	HomeKit.glow_rect(c, Rect2(o - Vector2(170, 75) * k, Vector2(340, 150) * k), RAIL_COL, 2.0)
	for p in [Vector2(-170, -75), Vector2(170, -75), Vector2(-170, 75), Vector2(170, 75), Vector2(0, -75), Vector2(0, 75)]:
		c.draw_circle(o + p * k, 9 * k, Color.BLACK)
		HomeKit.glow_circle(c, o + p * k, 9 * k, RAIL_COL, 1.2)
	var cue := o + Vector2(-80, 40) * k
	_draw_ball(c, cue, r, 0)
	HomeKit.glow_line(c, cue + Vector2(-22, 14) * k, cue + Vector2(-150, 90) * k, HomeKit.GOLD, 3.0)
	c.draw_line(cue + Vector2(-20, 4) * k, cue + Vector2(110, -50) * k, Color(1, 1, 1, 0.35), 1.5)

# ---------- pause / save ----------

func _on_pause() -> void:
	dragging = ""
	spin_panel.visible = false
	held_turn = 0
	home.pause()

func _go_home() -> void:
	home.go_home()

## The table as it stands. A shot in progress is saved as the table before it plus the shot itself, and
## Resume plays it out (until 2026-12-24 leaving mid-shot took the shot back).
func _save_game() -> void:
	if not started or phase == "over" or engine.winner >= 0:
		return
	var d: Dictionary = snapshot if engine.moving or phase == "roll" else engine.to_dict()
	if d.is_empty():
		return
	var out := {"engine": d, "cpu": cpu_level}
	if engine.moving or phase == "roll":
		out["shot"] = shot
	SaveUtil.write(SAVE_PATH, out)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var cpu := int(d.get("cpu", 1))
	return tr("2 Players") if cpu < 0 else tr("vs Computer") + " (" + tr(LEVELS[clampi(cpu, 0, 2)]) + ")"

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not d.has("engine"):
		_new_game(1)
		return
	cpu_level = int(d.get("cpu", 1))
	engine.from_dict(d.engine)
	opener.finish()
	world.forget_balls()
	started = true
	result_recorded = false
	end_dialog.visible = false
	run = 0
	_music("play", "calm", 2)
	_start_turn()
	world.snap()
	var sh = d.get("shot", null)
	if sh is Dictionary and sh.has("dir"):
		aim = Vector2(float(sh.dir[0]), float(sh.dir[1])).angle()
		power = float(sh.power)
		_shoot(Vector2(float(sh.dir[0]), float(sh.dir[1])), power, Vector2(float(sh.spin[0]), float(sh.spin[1])))

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## Background music from the shared library (apps without it stay quiet).
func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	match what:
		"play":
			m.play(style, self, index, fade)
		"prepare":
			m.prepare(style, index)

# ---------- looks ----------

## The cue in hand: the subscriber's pick on a person's turn, the plain one for the computer.
func _cue_look() -> Array:
	return CUES[cue_set] if _human() and HomeKit.full_access() else CUES[0]

func _add_cue_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Cue"))
	var names: Array = []
	for i in CUES.size():
		names.append(CUES[i][0] if sub or i == 0 else "★ " + tr(CUES[i][0]))
	body.add_child(home.choice_row(names, cue_set if sub else 0, _on_cue_set))

func _on_cue_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_cue_set.bind(i))
		return
	cue_set = i
	_save_look()
	if world.built:
		world.set_cue_look(_cue_look())
	opener.touch()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game.bind(1))

func review_spin() -> void:
	_open_spin()

func review_over() -> void:
	spin_panel.visible = false
	_game_over({"winner": 0, "foul": false})

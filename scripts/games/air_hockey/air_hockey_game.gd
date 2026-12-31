extends Control

## Air Hockey: drag your mallet in your half and knock the puck into the
## other goal. Vs the computer (you're at the bottom) or two players on one
## phone, one at each end (multi-touch).
##
## The table is real 3D (air_hockey_world.gd, in a SubViewport): first person behind your
## mallet against the computer, straight down for two players (or picked in ⚙ Options).
## This node owns the engine, input, the HUD, saving and the Landing kit.

const AhEngine = preload("res://scripts/games/air_hockey/air_hockey_engine.gd")
const World = preload("res://scripts/games/air_hockey/air_hockey_world.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: carousel standard, stock tier (games/air_hockey/MENU_MAP.md). Until 2026-12-13
## it was S8 Diagonal Split (docs/MENU_STYLES.md, menu_styles.gd: kept, unused).
## Not loaded since 2026-12-21: 2,000 unused lines cost ~0.35 s before the hub's intro video could start.
# const MenuStyles = preload("res://scripts/games/air_hockey/menu_styles.gd")
const Carousel = preload("res://scripts/games/air_hockey/air_hockey_carousel.gd")
const HomeKit = preload("res://scripts/games/air_hockey/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/air_hockey/air_hockey_help.gd")
const TITLE_FOR_HOME := HELP.TITLE

const LOOK_PATH := "user://air_hockey_look.json"
## Colours for your own mallet (subscribers, looks only, against the computer; two players stay red and blue).
const MALLETS := [["Classic", Color("ff3048")], ["Gold", Color("ffb800")], ["Mint", Color("12c98a")]]
var mallet_set := 0      # ⚙ Options

const LEVELS := ["Easy", "Normal", "Hard"]
const KEYS := ["easy", "normal", "hard"]
## You / bottom player red, computer / top player blue: both stand out on the white
## table (owner 2026-12-12: the cyan mallet matched the old blue table cover).
const P_COLORS := [Color("ff3048"), Color("2f7dff")]
const PUCK := Color("ffae2b")
const SAVE_PATH := "user://air_hockey_save.json"
const VIEW_FILE := "user://air_hockey_view.json"
const HUD_H := 132.0     # the ⏸ / score bar over the top of the table (px)

## Recorded sounds from the shared library (puck hits, goals, the final whistle).
const SoundLib = preload("res://scripts/games/air_hockey/sound_lib.gd")

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
## Skull mode: the puck is a skull with a psychedelic rainbow trail. Loaded, never
## preloaded: packs also run on apps without voodoo.gd (they keep the plain puck).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on: bool = false
var engine
var world  # air_hockey_world.gd
var world_view: SubViewportContainer
var opener: Opener       # the curtain while the 3D arcade gets ready; null once it is in
var cpu_level: int = 1   # -1 = two players
var started := false
var result_recorded := false
var view_3d := true      # saved choice (vs the computer); 2 players: always top-down
var touches: Dictionary = {}  # touch index -> player
var _multi_touch := false

var field: Control
var score_bar: ScoreBar
var banner: Label
var end_card: Control
var end_title: Label
var end_score: Label
var end_info: Label

func _ready() -> void:
	preload("res://scripts/games/air_hockey/air_hockey_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = AhEngine.new()
	voodoo_on = Voodoo != null and Voodoo.is_on()
	_multi_touch = DisplayServer.is_touchscreen_available()
	_load_view()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		mallet_set = clampi(int(look.get("mallet", 0)), 0, MALLETS.size() - 1)
	_build_ui()
	engine.reset()
	_music("play", "lively", 2)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			touches.clear()
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	# The 3D arcade fills the screen; touches go to `field`; the HUD floats on top.
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers (Mini Golf 3D, checked on a Galaxy A52 2026-12-13).
	var gpu := RenderingServer.get_video_adapter_name()
	vp.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in gpu and gpu.to_int() < 700) else Viewport.MSAA_2X
	# 2026-12-21: on a weak built-in Intel chip (the owner's PC: UHD 600) the arcade ran at 5 fps in the PC
	# window. There the 3D is drawn at 60% size with FXAA, without MSAA (world: no glow or haze either); the
	# HUD and menus stay sharp. Same rule as Mini Golf 3D.
	if World.weak_gpu():
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.scaling_3d_scale = 0.6
	vc.add_child(vp)
	vc.visible = false   # empty until the hub's intro video is over (Opener builds the arcade then)
	world_view = vc
	world = World.new()
	world.hud_px = HUD_H
	vp.add_child(world)
	world.set_skin(voodoo_on)
	world.set_view("attract", true)
	opener = Opener.new(self)
	add_child(opener)
	opener.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	field = Control.new()
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.gui_input.connect(_on_field_input)
	add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var pause_btn := Button.new()
	pause_btn.focus_mode = Control.FOCUS_NONE
	# §19f: two bare bars, no round frame (drawn: the ⏸ glyph comes out as a coloured tile, §20.14)
	for st in ["normal", "hover", "pressed", "focus"]:
		pause_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	pause_btn.draw.connect(_draw_pause.bind(pause_btn))
	pause_btn.pressed.connect(_on_pause)
	pause_btn.name = "PauseButton"
	pause_btn.visible = false  # the HUD shows once a match starts (never behind the Landing)
	add_child(pause_btn)
	pause_btn.position = Vector2(16, 18)
	pause_btn.size = Vector2(96, 96)

	score_bar = ScoreBar.new()
	score_bar.visible = false
	add_child(score_bar)
	score_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	score_bar.offset_left = -170
	score_bar.offset_right = 170
	score_bar.offset_top = 16
	score_bar.offset_bottom = 112

	banner = Label.new()
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 120)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	banner.add_theme_constant_override("outline_size", 22)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_font(banner)
	banner.visible = false
	add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	banner.offset_top = -100
	banner.offset_bottom = 100
	banner.resized.connect(func(): banner.pivot_offset = banner.size / 2.0)

	_build_end_card()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": LEVELS[i], "key": KEYS[i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	modes.append({"text": "2 Players", "key": "2p", "sub": "One at each end of the phone", "multi": true, "action": _new_game.bind(-1)})
	home = HomeKit.new({
		# Carousel standard, stock tier (menu-redesign skill). Was "landing": "split" +
		# MenuStyles (S8 Diagonal Split) until 2026-12-13.
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,   # §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_font": "res://games/air_hockey/title.ttf",
		"title_colors": [Color("ff3e5a"), Color("3ee8ff")],
		"landing_colors": [Color("060a14"), Color("101c30")],
		"menu_color": Color("3ee8ff"),
		# Was "retro": true (Classic = the kit's colour-snapping screen filter). The
		# drawn table has its own Classic look now (white table, red / blue mallets),
		# so the game takes the skin itself through _set_skin (owner 2026-12-12).
		"help": HELP,
		"info": info,
		"play_look": "neon", "play_color": Color("ff3da8"),  # STANDARDS §9.8a
		"accent": P_COLORS[0],
		"solo_heading": "vs Computer",
		"subtitle": "Drag your mallet, smash the puck, first to 7.",
		"logo": _draw_home_logo,
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		# No help: a match against an opponent (money model, owner 2026-12-23). Until 2026-12-24:
		# "helps": [{"text": "⏪ Take back a goal", "how": "Takes one goal away from the computer.", "action": _help_goal}],
		"board": "Wins",
		"board_note": "Games won against the computer, at any level.",
		"options": _add_view_options,
	})
	add_child(home)
	if info:
		add_child(info)

func _title_font(l: Label) -> void:
	var p := "res://games/air_hockey/title.ttf"
	if ResourceLoader.exists(p):
		l.add_theme_font_override("font", load(p))

## Game over (STANDARDS §6b): who won and the score at the top, the last goal still in view, and PLAY
## AGAIN / 🏠 Home docked at the bottom (bottom right on a wide window). Only PLAY AGAIN has a box.
func _build_end_card() -> void:
	end_card = Control.new()
	end_card.visible = false
	end_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(end_card)
	end_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_title = HomeKit.label("", 72, Color.WHITE, true, true)
	end_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	end_title.add_theme_constant_override("outline_size", 18)
	_title_font(end_title)
	end_score = HomeKit.label("", 96, Color.WHITE, false, true)
	end_score.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	end_score.add_theme_constant_override("outline_size", 18)
	_title_font(end_score)
	var top := VBoxContainer.new()
	top.name = "Top"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 0)
	top.add_child(end_title)
	top.add_child(end_score)
	end_card.add_child(top)
	var col := VBoxContainer.new()
	col.name = "Panel"
	col.add_theme_constant_override("separation", 14)
	end_card.add_child(col)
	end_info = HomeKit.label("", 26, Color(0.9, 0.93, 1.0), true, true)
	end_info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	end_info.add_theme_constant_override("outline_size", 10)
	col.add_child(end_info)
	var again := Button.new()
	again.text = tr("PLAY AGAIN")
	again.focus_mode = Control.FOCUS_NONE
	again.custom_minimum_size = Vector2(0, 116)
	again.add_theme_font_size_override("font_size", 44)
	for st in ["normal", "hover", "pressed", "focus"]:
		var b := StyleBoxFlat.new()
		b.bg_color = {"pressed": Color("1f9e4f"), "hover": Color("45e883")}.get(st, Color("2bd46a"))
		b.set_corner_radius_all(58)
		b.shadow_color = Color("2bd46a", 0.45)
		b.shadow_size = 14
		again.add_theme_stylebox_override(st, b)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		again.add_theme_color_override(k, Color("07090c"))
	again.pressed.connect(_restart)
	col.add_child(again)
	var home_btn := HomeKit.neon_button(tr("🏠 Home"), HomeKit.BUTTON, 30, 96)
	HomeKit.bare_button(home_btn, HomeKit.BUTTON)
	home_btn.add_theme_color_override("font_color", Color.WHITE)
	home_btn.add_theme_constant_override("outline_size", 12)
	home_btn.pressed.connect(_go_home)
	col.add_child(home_btn)
	end_card.resized.connect(_layout_end)
	col.minimum_size_changed.connect(_layout_end)

func _layout_end() -> void:
	var s := end_card.size
	if s.x < 10.0:
		return
	var top: Control = end_card.get_node("Top")
	top.position = Vector2(24.0, maxf(40.0, s.y * 0.05))
	top.size = Vector2(s.x - 48.0, 0)
	var col: Control = end_card.get_node("Panel")
	var w := minf(s.x - 64.0, 480.0)
	var h := col.get_combined_minimum_size().y
	var wide := s.x > s.y * 1.2
	col.size = Vector2(w, h)
	col.position = Vector2(s.x - w - 40.0 if wide else (s.x - w) / 2.0, s.y - h - 28.0)
	col.pivot_offset = col.size / 2.0

func _draw_pause(b: Button) -> void:
	var c := b.size / 2.0
	for sx in [-1.0, 1.0]:
		var bar := Rect2(c + Vector2(sx * 12.0 - 6.5, -20.0), Vector2(13.0, 40.0))
		b.draw_rect(bar.grow(4.0), Color(0.02, 0.02, 0.06, 0.85))
		b.draw_rect(bar, Color("29e6ff") if b.is_hovered() else Color.WHITE)

# ---------- flow ----------

func _new_game(level: int) -> void:
	cpu_level = level
	SaveUtil.delete(SAVE_PATH)
	_restart()

func _restart() -> void:
	if opener != null:
		opener.finish()
	engine.reset()
	started = true
	result_recorded = false
	touches.clear()
	end_card.visible = false
	banner.visible = false
	score_bar.visible = true
	get_node("PauseButton").visible = true
	_apply_view()
	_apply_mallet()
	score_bar.set_score(engine.score, cpu_level >= 0, false)
	_music("play", "lively", 2)

func _apply_view() -> void:
	world.set_view("player" if view_3d and cpu_level >= 0 else "top")

func _process(delta: float) -> void:
	if not started:
		return
	delta = minf(delta, 0.05)
	if cpu_level >= 0:
		engine.aim(1, engine.cpu_target(cpu_level))
	var before: Vector2 = engine.puck_v
	var ev: Array = engine.step(delta)
	for e in ev:
		match e:
			"hit":
				var sp: float = engine.puck_v.length()
				var who := 0 if engine.puck.distance_to(engine.mallets[0]) < engine.puck.distance_to(engine.mallets[1]) else 1
				SoundLib.play(self, "impact/generic_light", -2.0 + minf(4.0, sp / 60.0), "game", 0.9 + minf(0.3, sp / 900.0))
				world.on_hit(engine.puck, maxf(sp, before.length()), who)
				_buzz(18 if sp > 180.0 else 10)
			"wall":
				SoundLib.play(self, "impact/tin_medium", -12.0)
				world.on_wall(engine.puck)
			"goal1", "goal2":
				var p := 1 if e == "goal1" else 2
				SoundLib.play(self, "impact/metal_heavy")
				world.on_goal(p)
				score_bar.set_score(engine.score, cpu_level >= 0, true)
				_goal_banner(p)
				_buzz(60)
	world.show_state(engine, delta)
	if engine.winner != 0 and not result_recorded:
		_game_over()

## "GOAL!" slams in over the table in the scorer's colour, then fades.
func _goal_banner(p: int) -> void:
	if engine.winner != 0:
		return
	var near_win: bool = engine.score[0] == AhEngine.WIN_AT - 1 or engine.score[1] == AhEngine.WIN_AT - 1
	banner.text = tr("GOAL!") + ("\n" + tr("MATCH POINT") if near_win else "")
	banner.add_theme_font_size_override("font_size", 120 if not near_win else 96)
	banner.add_theme_color_override("font_color", _p_color(p - 1).lightened(0.25))
	banner.visible = true
	banner.modulate.a = 1.0
	banner.scale = Vector2(2.2, 2.2)
	var tw := create_tween()
	tw.tween_property(banner, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.55)
	tw.tween_property(banner, "modulate:a", 0.0, 0.3)
	tw.tween_callback(banner.hide)

func _game_over() -> void:
	result_recorded = true
	started = false
	SaveUtil.delete(SAVE_PATH)
	var w: int = engine.winner
	var title: String
	var line := ""
	if cpu_level >= 0:
		title = tr("You win!") if w == 1 else tr("The computer wins!")
		if info:
			info.result("win" if w == 1 else "loss")
			if w == 1:
				info.add("Wins (%s)" % LEVELS[cpu_level])
			line = info.summary(["Wins", "Losses", "Best streak"])
		SoundLib.play(self, "jingles/win_victory" if w == 1 else "jingles/lose_failed", -4.0)
	else:
		title = tr("Bottom player wins!") if w == 1 else tr("Top player wins!")
		if info:
			info.add("2-player games")
		SoundLib.play(self, "jingles/win_succeeded", -4.0)
	var col: Color = _p_color(w - 1)
	# world.celebrate(col)   # confetti: only after more than 5 losses on a level (STANDARDS §6b.3-4)
	score_bar.visible = false   # the card shows the score; ⏸ has nothing to pause
	get_node("PauseButton").visible = false
	end_title.text = title
	end_title.add_theme_color_override("font_color", col.lightened(0.35))
	end_score.text = "%d : %d" % [engine.score[0], engine.score[1]]
	end_info.text = line
	end_info.visible = line != ""
	end_card.visible = true
	end_card.modulate.a = 0.0
	_layout_end()
	var panel: Control = end_card.get_node("Panel")
	panel.scale = Vector2(0.8, 0.8)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(end_card, "modulate:a", 1.0, 0.25).set_delay(0.5)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_delay(0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------- input ----------

func _player_for(p: Vector2) -> int:
	if cpu_level >= 0:
		return 0
	return 0 if world.screen_to_table(p).y > AhEngine.H / 2.0 else 1

## Phones send each touch twice (touch + emulated mouse): with a touchscreen only touches count,
## so two players can drag at once; a PC drags with the mouse.
func _on_field_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = _player_for(event.position)
			engine.aim(touches[event.index], world.screen_to_table(event.position))
		else:
			touches.erase(event.index)
	elif event is InputEventScreenDrag:
		if touches.has(event.index):
			engine.aim(touches[event.index], world.screen_to_table(event.position))
	elif not _multi_touch:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				touches[-1] = _player_for(event.position)
				engine.aim(touches[-1], world.screen_to_table(event.position))
			else:
				touches.erase(-1)
		elif event is InputEventMouseMotion and touches.has(-1):
			engine.aim(touches[-1], world.screen_to_table(event.position))

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 4.0, 40.0)
	var o := c.size / 2.0
	HomeKit.glow_rect(c, Rect2(o - Vector2(k * 1.6, k * 1.9), Vector2(k * 3.2, k * 3.8)), HomeKit.PURPLE, 2.0, 0.05)
	HomeKit.glow_circle(c, o + Vector2(-k * 0.5, k * 1.0), k * 0.5, P_COLORS[0], 2.5, 0.3)
	HomeKit.glow_circle(c, o + Vector2(k * 0.4, -k * 1.0), k * 0.5, P_COLORS[1], 2.5, 0.3)
	HomeKit.glow_circle(c, o + Vector2(k * 0.2, k * 0.1), k * 0.28, PUCK, 2.0, 0.6)
	for i in 3:
		c.draw_circle(o + Vector2(-k * 0.1 - i * k * 0.15, k * 0.35 + i * k * 0.2), 3.0, Color(PUCK, 0.6 - i * 0.18))

# ---------- saving: the match in play (STANDARDS N5; resume from the Landing) ----------

func _save_game() -> void:
	if not started or engine.winner != 0:
		return
	SaveUtil.write(SAVE_PATH, {"level": cpu_level, "score": engine.score})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary):
		return ""
	var lv := int(d.get("level", 1))
	var sc: Array = d.get("score", [0, 0])
	var who := tr("2 Players") if lv < 0 else tr(LEVELS[clampi(lv, 0, 2)])
	return "%s · %d : %d" % [who, int(sc[0]), int(sc[1])]

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary):
		_new_game(1)
		return
	cpu_level = clampi(int(d.get("level", 1)), -1, 2)
	_restart()
	var sc: Array = d.get("score", [0, 0])
	engine.score = [clampi(int(sc[0]), 0, AhEngine.WIN_AT - 1), clampi(int(sc[1]), 0, AhEngine.WIN_AT - 1)]
	score_bar.set_score(engine.score, cpu_level >= 0, false)

# ---------- view option (⚙ Options) ----------

func _p_color(p: int) -> Color:
	if p == 0 and cpu_level >= 0 and HomeKit.full_access():
		return MALLETS[mallet_set][1]
	return P_COLORS[p]

func _apply_mallet() -> void:
	world.my_color = _p_color(0)
	world.set_skin(voodoo_on)
	score_bar.my_color = _p_color(0)
	score_bar.queue_redraw()

func _add_mallet_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Your mallet"))
	var names: Array = []
	for i in MALLETS.size():
		names.append(MALLETS[i][0] if sub or i == 0 else "★ " + tr(MALLETS[i][0]))
	body.add_child(home.choice_row(names, mallet_set if sub else 0, _on_mallet_set))

func _on_mallet_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_mallet_set.bind(i))
		return
	mallet_set = i
	SaveUtil.write(LOOK_PATH, {"mallet": i})
	_apply_mallet()

func _load_view() -> void:
	var f := FileAccess.open(VIEW_FILE, FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			view_3d = bool(d.get("3d", true))

func _add_view_options(body: VBoxContainer) -> void:
	_add_mallet_options(body)
	body.add_child(home._section(tr("🎥 View")))
	body.add_child(home.choice_row([tr("First person"), tr("Top-down")], 0 if view_3d else 1, _pick_view))

func _pick_view(i: int) -> void:
	view_3d = i == 0
	var f := FileAccess.open(VIEW_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"3d": view_3d}))
	if started:
		_apply_view()

# ---------- pause ----------

func _on_pause() -> void:
	touches.clear()
	home.pause()

## The kit's skin picker and the Skull Mode badge: "classic" (white table) or "voodoo"
## (dark neon table, skull puck with a rainbow trail).
func _set_skin(skin: String) -> void:
	_set_voodoo(skin == "voodoo")

func _current_skin() -> String:
	return "voodoo" if voodoo_on else "classic"

## Called by the kit's skin picker (Classic / Skull); redraws in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	if world:
		world.set_skin(voodoo_on)

func _go_home() -> void:
	home.go_home()

func _buzz(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st != null and st.has_method("buzz"):
		st.buzz(ms)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	match what:
		"play":
			m.play(style, self, index, fade)
		"prepare":
			m.prepare(style, index)

## Opening the game (owner 2026-12-21: "slow load for intro video"). Drawing the 3D arcade for the first
## time compiles its shaders and freezes the screen meanwhile, so it waits until the hub's intro video is
## over; then it comes in one shader at a time under this dark curtain (the menu is already usable on top)
## and the curtain fades. Without the video it starts at once, under the hub's loading cover.
class Opener extends Control:
	const INTRO := "intro_video.gd"
	const TOP := Color("08061a")      # the arcade's wall colours
	const BOTTOM := Color("231446")
	var game
	var calm := 0            # frames since the video ended (the menu shows first)
	var frame := 0

	func _init(p_game) -> void:
		game = p_game
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_ALWAYS   # the Landing pauses the tree

	func _draw() -> void:
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
			PackedColorArray([TOP, TOP, BOTTOM, BOTTOM]))

	func _intro_on() -> bool:
		for n in get_tree().root.get_children():
			var s: Script = n.get_script()
			if s != null and s.resource_path.ends_with(INTRO) and not n.is_queued_for_deletion():
				return true
		return false

	func _process(_delta: float) -> void:
		frame += 1
		if frame < 3 or _intro_on():
			return
		calm += 1
		if calm < 6:
			return
		game.world_view.visible = true
		if frame % 2 == 0 and not game.world.warm_step():
			game.opener = null
			set_process(false)
			var tw := create_tween()
			tw.tween_property(self, "modulate:a", 0.0, 0.5)
			tw.tween_callback(queue_free)

	## A match starts before everything is in: show it all now.
	func finish() -> void:
		game.world_view.visible = true
		while game.world.warm_step():
			pass
		game.opener = null
		queue_free()

## The score at the top: a glass pill, each side's number in its colour over seven pips
## (goals to win), a pop when a number changes. Redraws only while it animates.
class ScoreBar extends Control:
	var score := [0, 0]
	var cpu := true
	var my_color := Color("ff3048")
	var pop := [0.0, 0.0]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_score(s: Array, vs_cpu: bool, animate: bool) -> void:
		for p in 2:
			if animate and int(s[p]) != int(score[p]):
				pop[p] = 1.0
		score = [int(s[0]), int(s[1])]
		cpu = vs_cpu
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		var busy := false
		for p in 2:
			if pop[p] > 0.0:
				pop[p] = maxf(0.0, pop[p] - delta * 2.2)
				busy = true
		queue_redraw()
		if not busy:
			set_process(false)

	func _draw() -> void:
		var s := size
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.02, 0.02, 0.06, 0.62)
		sb.border_color = Color(1, 1, 1, 0.18)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(s.y / 2.0))
		draw_style_box(sb, Rect2(Vector2.ZERO, s))
		var font := get_theme_default_font()
		var names := [tr("You"), tr("CPU")] if cpu else [tr("Red"), tr("Blue")]
		var cols := [my_color, Color("2f7dff")]
		for p in 2:
			var cx := s.x * (0.27 if p == 0 else 0.73)
			var col: Color = cols[p]
			var k: float = 1.0 + sin(pop[p] * PI) * 0.45
			var fs := 46   # 52 ran into the name above it
			var txt := str(score[p])
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_set_transform(Vector2(cx, s.y * 0.56), 0.0, Vector2(k, k))
			draw_string_outline(font, Vector2(-tw / 2.0, fs * 0.2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.8))
			draw_string(font, Vector2(-tw / 2.0, fs * 0.2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.25))
			draw_set_transform(Vector2.ZERO)
			var nfs := 17
			var nw := font.get_string_size(names[p], HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
			draw_string(font, Vector2(cx - nw / 2.0, s.y * 0.22), names[p], HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(1, 1, 1, 0.7))
			# goals-to-win pips (rects: cheap)
			var pw := 9.0
			var gap := 4.0
			var total := AhEngine.WIN_AT * pw + (AhEngine.WIN_AT - 1) * gap
			for i in AhEngine.WIN_AT:
				var r := Rect2(cx - total / 2.0 + i * (pw + gap), s.y * 0.82, pw, 6)
				draw_rect(r, col if i < score[p] else Color(1, 1, 1, 0.16))
		draw_string(font, Vector2(s.x / 2.0 - 7, s.y * 0.6), ":", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 1, 1, 0.55))

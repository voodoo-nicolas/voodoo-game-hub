extends Control

## Mini Golf: 27 holes of crazy golf (Garden 9 added 2026-11-30) on a sunny course (stone walls, brick
## blocks, real windmills; art generated in mini_golf_art.gd). Pull back anywhere on the green
## (like a slingshot) and let go to putt. Solo, or 2-4 players taking turns
## on one phone.

const MgEngine = preload("res://scripts/games/mini_golf/mini_golf_engine.gd")
const Art = preload("res://scripts/games/mini_golf/mini_golf_art.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Recorded sounds from the shared library (media/common/sfx/; docs/claude/sfx-library.md).
const SoundLib = preload("res://scripts/games/mini_golf/sound_lib.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S10 Bento Grid (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/mini_golf/menu_styles.gd")
## 2026-12-14: menus on the carousel standard, stock tier (games/mini_golf/MENU_MAP.md).
const Carousel = preload("res://scripts/games/mini_golf/mini_golf_carousel.gd")
const HomeKit = preload("res://scripts/games/mini_golf/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/mini_golf/mini_golf_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://mini_golf_save.json"
## The course and number of players PLAY starts (last picked).
const PREFS_PATH := "user://mini_golf_prefs.json"

const COURSE_NAMES := ["Front 9", "Back 9", "18 holes", "Garden 9", "27 holes"]
const BALL_COLORS := [Color("29e6ff"), Color("ff2bd6"), Color("7dff3a"), Color("ffae2b")]
## Ball colours a subscriber can pick for rounds on their own (looks only).
const BALLS := [["Classic", Color("ffffff")], ["Gold", Color("ffd23c")], ["Rose", Color("ff8fc0")]]
const LOOK_PATH := "user://mini_golf_look.json"
const GREEN := Color("7dff3a")
const WALL := Color("9b4dff")
const SAND := Color("ffae2b")
const WATER := Color("3a8cff")
const BUMPER := Color("ff4f9a")
const MILL := Color("ff2bd6")
const GATE := Color("29e6ff")
const PULL_FULL := 260.0      # screen pixels of pull for a full-power putt

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var course: int = 0
var players: int = 1
var pos_in_course: int = 0    # which hole of the course
var cur: int = 0              # whose turn
var scores: Array = []        # [player][hole of course] = strokes, -1 = not played
var started := false
var phase := "aim"            # aim, roll, holed, card, over
var phase_t: float = 0.0
var pulling := false
var pull_from := Vector2.ZERO
var pull_to := Vector2.ZERO
var trail: Array = []
var bump_flash: Dictionary = {}
var banner := ""
var banner_t: float = 0.0
var round_recorded := false
var helped := false           # a Mulligan was taken this round: the round sets no record
var helped_hole := -1         # the hole it was taken on: no birdie or hole in one there
var ball_set := 0             # ⚙ Options (subscribers)
var undo_btn: Button          # ↩ in the top bar, solo only
var play_root: VBoxContainer
var hud_gap: Control
var field_margin: MarginContainer
var card_home: Button         # 🏠 under Play Again when the round is over

var field: Control
var static_layer: Control   # the course, redrawn per hole
var dyn: Control            # ball, windmills, water..., redrawn per frame
var shore: Dictionary = {}  # rim lines per hole: {"water": PackedVector2Array, "sand": ...}
var hole_label: Label
var turn_label: Label
var card: Control
var card_title: Label
var card_grid: GridContainer
var card_totals: Label
var card_btn: Button

var scenery: Dictionary = {}  # what _draw_decor placed that moves or glows: ponds, fountains, lamps, spots
var fx: Array = []             # particles: {p, v, life, max, col, size}
var rings: Array = []          # expanding rings: {p, t, max, col, r}
var sink_t := 0.0              # the ball dropping into the cup (s left)
var prev_ball := Vector2.ZERO  # where the ball was last frame (a splash happens there)
var banner_age := 0.0          # for the banner's pop-in
var glow: Control              # Skull Mode lights (lamps, fireflies), not tinted by the night
var curtain: ColorRect         # quick fade between holes
var hud_panel: PanelContainer
var mulligan: Dictionary = {}  # the ball before the last putt (solo), for the ↩ help

func _ready() -> void:
	_music("play", "calm", 0)
	preload("res://scripts/games/mini_golf/mini_golf_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = MgEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		ball_set = clampi(int(look.get("ball", 0)), 0, BALLS.size() - 1)
	engine.load_hole(0)
	_build_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and not card.visible and home:
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 4)
	add_child(root)
	play_root = root
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	# The hole / strokes read-out. Until 2026-12-24 it sat on a dark glass plate with a green rim (§19f: no box now).
	hud_panel = PanelContainer.new()
	hud_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bar.add_child(hud_panel)
	hud_gap = Control.new()   # wide only: pushes 📋 and ↩ to the right edge
	hud_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hud_gap)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	hud_panel.add_child(mid)
	hole_label = HomeKit.label("", 28, GREEN.lerp(Color.WHITE, 0.4), false, true)
	mid.add_child(hole_label)
	turn_label = HomeKit.label("", 22, HomeKit.DIM, false, true)
	mid.add_child(turn_label)
	for l in [hole_label, turn_label]:   # readable over the grass in a wide window
		(l as Label).add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.03, 0.9))
		(l as Label).add_theme_constant_override("outline_size", 8)
	var card_btn_top := Button.new()
	card_btn_top.text = "📋"
	card_btn_top.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(card_btn_top, Color.WHITE)
	card_btn_top.pressed.connect(_show_card.bind(false))
	bar.add_child(card_btn_top)
	# (until 2026-12-24 an empty spacer here, for the retired settings drawer)
	undo_btn = Button.new()
	undo_btn.custom_minimum_size = Vector2(84, 64)
	undo_btn.focus_mode = Control.FOCUS_NONE
	HomeKit.bare_button(undo_btn, Color.WHITE)
	undo_btn.pressed.connect(func(): home.try_help(_help_mulligan))
	bar.add_child(undo_btn)

	var fm := MarginContainer.new()
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_left", 6)
	fm.add_theme_constant_override("margin_right", 6)
	fm.add_theme_constant_override("margin_bottom", 24)
	root.add_child(fm)
	field_margin = fm
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.gui_input.connect(_on_field_input)
	fm.add_child(field)
	# Two layers: the course itself (grass, walls, sand...) is drawn once per
	# hole; only the moving things are redrawn every frame (cheap on phones).
	static_layer = Control.new()
	dyn = Control.new()
	for layer in [static_layer, dyn]:
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		field.add_child(layer)
	static_layer.draw.connect(_draw_static)
	dyn.draw.connect(_draw_dynamic)
	# Skull Mode's lights: outside the night tint, additive, drawn only at night.
	glow = Control.new()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	glow.visible = false
	field.add_child(glow)
	glow.draw.connect(_draw_glow)
	curtain = ColorRect.new()
	curtain.color = Color("0b1f10")
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.modulate.a = 0.0
	field.add_child(curtain)
	field.resized.connect(static_layer.queue_redraw)
	resized.connect(_layout)

	_build_card()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	_load_prefs()
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S10 Bento Grid; colours analogous green/sea green/lime.
		# "landing": "bento",
		# "landing_style": MenuStyles,
		# 2026-12-14: carousel standard, stock tier (games/mini_golf/MENU_MAP.md).
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_ball_options,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"no_rotate": true,  # portrait-locked
		"title_font": "res://games/mini_golf/title.ttf",
		"title_colors": [Color("4cd964"), Color("2ecc8a"), Color("a6e22e")],
		"landing_colors": [Color("08200f"), Color("12381c")],
		"menu_color": Color("a6e22e"),
		# Own skins (_set_skin): the kit's retro filter flattened the course art.
		"help": HELP,
		"info": info,
		"play_look": "tee", "play_color": Color("ffb02e"),  # STANDARDS §9.8a
		"accent": GREEN,
		"solo_heading": "Solo",
		"multi_heading": "Pass the phone",
		"subtitle": "Windmills, bumpers, water and sand. Pull back, let go, sink it.",
		"logo": _draw_home_logo,
		# "extra": _add_course_picker,  (the course is picked on the COURSE slide now)
		"modes": [
			{"text": "⛳  Play", "sub": "Just you", "action": _new_game.bind(1)},
			{"text": "2 Players", "row": "multi", "multi": true, "action": _new_game.bind(2)},
			{"text": "3 Players", "row": "multi", "multi": true, "action": _new_game.bind(3)},
			{"text": "4 Players", "row": "multi", "multi": true, "action": _new_game.bind(4)},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		# (until 2026-12-24 the how was "Takes your last putt back (solo games).")
		# The one help is an undo (money model, owner 2026-12-23); also the ↩ in the top bar.
		"daily_helps": true,
		"helps": [{"text": "↩ Mulligan", "how": "Takes your last putt back, in a round on your own. A birdie or hole in one on that hole and the round's score then set no record.", "action": _help_mulligan}],
		"board": "Birdies or better",
		"board_note": "Holes you finished under par, in any round.",
	})
	add_child(home)
	_layout()
	home.track_help_button(undo_btn, "↩")
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # top right, beside the hole number
	add_child(drawer)

## Tall: the bar, then the course under it. Wide (2026-12-24): the course takes the whole height and the
## bar's words lie over the park beside it, so the hole is about a third bigger.
func _layout() -> void:
	var wide := size.x > size.y * 1.1
	if wide == (field_margin.get_parent() == play_root):
		field_margin.get_parent().remove_child(field_margin)
		if wide:
			add_child(field_margin)
			move_child(field_margin, play_root.get_index())
		else:
			play_root.add_child(field_margin)
	if wide:
		field_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		field_margin.add_theme_constant_override("margin_" + side, 0 if wide else 6)
	field_margin.add_theme_constant_override("margin_bottom", 0 if wide else 24)
	hud_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if wide else Control.SIZE_EXPAND_FILL
	hud_gap.visible = wide

func _add_course_picker(box: VBoxContainer) -> void:
	box.add_child(home.section("Course"))
	# Five courses don't fit one row on a phone: the nines on top, the full rounds below
	# (one button group, so only one stays picked).
	var row: HBoxContainer = home.choice_row(COURSE_NAMES, course, _pick_course, GREEN)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	var btns := row.get_children()
	for i in [2, 4]:
		row.remove_child(btns[i])
		row2.add_child(btns[i])
	row.move_child(btns[3], 2)
	box.add_child(row)
	box.add_child(row2)

func _pick_course(i: int) -> void:
	course = i

func _build_card() -> void:
	card = ColorRect.new()
	card.color = Color(0, 0, 0, 0.75)
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.visible = false
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.add_child(center)
	var panel := PanelContainer.new()
	var card_box: StyleBox = HomeKit.neon_box(GREEN).duplicate()
	if card_box is StyleBoxFlat:
		card_box.bg_color = Color(0.03, 0.1, 0.05, 0.95)   # the numbers stay readable over the grass
	panel.add_theme_stylebox_override("panel", card_box)
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	card_title = HomeKit.label("", 34, GREEN.lerp(Color.WHITE, 0.3), true, true)
	card_title.custom_minimum_size.x = 520
	v.add_child(card_title)
	card_grid = GridContainer.new()
	card_grid.add_theme_constant_override("h_separation", 4)
	card_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(card_grid)
	card_totals = HomeKit.label("", 24, HomeKit.WHITE, true, true)
	v.add_child(card_totals)
	card_btn = HomeKit.neon_button("", GREEN, 28, 80)
	card_btn.pressed.connect(_on_card_button)
	v.add_child(card_btn)
	card_home = Button.new()
	card_home.text = tr("🏠 %s Home") % tr(TITLE_FOR_HOME)
	card_home.custom_minimum_size = Vector2(0, 64)
	HomeKit.bare_button(card_home, Color.WHITE)
	card_home.pressed.connect(_on_card_home)
	v.add_child(card_home)

# ---------- flow ----------

func _holes() -> Array:
	var r: Array = MgEngine.COURSES[course]
	return range(r[0], r[1])

func _new_game(n: int) -> void:
	players = n
	set_choice(course, n)
	_restart()

## Remembers the course and players for PLAY (the carousel's COURSE / PLAYERS slides call it).
func set_choice(c: int, n: int) -> void:
	course = clampi(c, 0, COURSE_NAMES.size() - 1)
	players = clampi(n, 1, 4)
	SaveUtil.write(PREFS_PATH, {"course": course, "players": players})

func _load_prefs() -> void:
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		course = clampi(int(d.get("course", 0)), 0, COURSE_NAMES.size() - 1)
		players = clampi(int(d.get("players", 1)), 1, 4)

## PLAY's sub line when no round is saved: "Front 9 · 1 player".
func _play_text() -> String:
	var who := tr("1 player") if players == 1 else tr("%d players") % players
	return tr(COURSE_NAMES[course]) + " · " + who

func _restart() -> void:
	SaveUtil.delete(SAVE_PATH)
	scores = []
	for p in players:
		var row: Array = []
		for h in _holes():
			row.append(-1)
		scores.append(row)
	pos_in_course = 0
	cur = 0
	round_recorded = false
	helped = false
	helped_hole = -1
	started = true
	card.visible = false
	_start_hole_for(0)

func _start_hole_for(p: int) -> void:
	cur = p
	var new_hole: bool = _holes()[pos_in_course] != engine.index or engine.hole.is_empty()
	engine.load_hole(_holes()[pos_in_course])
	phase = "aim"
	trail.clear()
	fx.clear()
	rings.clear()
	sink_t = 0.0
	prev_ball = engine.ball
	pulling = false
	if new_hole and curtain:
		# A new hole fades up from green (0.35 s): the course doesn't just snap.
		curtain.modulate.a = 1.0
		create_tween().tween_property(curtain, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)
	if players > 1:
		_show_banner(tr("Player %d") % (cur + 1))
	else:
		_show_banner(tr("Hole %d") % (engine.index + 1) + " · " + tr("Par %d") % engine.par())
	shore = {"water": _rims(engine.hole.get("water", [])), "sand": _rims(engine.hole.get("sand", []))}
	static_layer.queue_redraw()
	_update_hud()

func _show_banner(text: String, t: float = 1.6) -> void:
	banner = text
	banner_t = t
	banner_age = 0.0

func _update_hud() -> void:
	undo_btn.visible = players == 1
	hole_label.text = tr("Hole %d") % (engine.index + 1) + " (%d/%d)" % [pos_in_course + 1, _holes().size()] + "  ·  " + tr("Par %d") % engine.par()
	var who := (tr("Player %d") % (cur + 1) + "  ·  ") if players > 1 else ""
	turn_label.text = who + tr("Strokes: %d") % engine.strokes
	turn_label.add_theme_color_override("font_color", BALL_COLORS[cur] if players > 1 else HomeKit.DIM)

func _process(delta: float) -> void:
	if not started:
		return
	delta = minf(delta, 0.05)
	banner_t = maxf(0.0, banner_t - delta)
	banner_age += delta
	for k in bump_flash.keys():
		bump_flash[k] -= delta
		if bump_flash[k] <= 0.0:
			bump_flash.erase(k)
	var ev: Array = engine.step(delta)
	if engine.moving and phase == "aim":
		phase = "roll"   # knocked by a windmill or a gate
	for e in ev:
		match e:
			"wall":
				SoundLib.play(self, "impact/generic_light", -10.0)
				_burst(engine.ball, 5, Color(1, 1, 0.9), 90.0, 2.5)
			"mill":
				SoundLib.play(self, "impact/wood_medium", -6.0)
				_burst(engine.ball, 6, Color("d8b07a"), 110.0, 3.0)
			"bumper":
				SoundLib.play(self, "impact/soft_heavy", -2.0)
				for b in engine.hole.get("bumpers", []):
					if engine.ball.distance_to(Vector2(b[0], b[1])) < b[2] + 20:
						bump_flash[str(b)] = 0.25
						_ring(Vector2(b[0], b[1]), b[2], Color("ff8090"), 0.35)
				_burst(engine.ball, 8, Color("ff6070"), 150.0, 3.0)
			"water":
				SoundLib.play(self, "scifi/slime", -4.0, "game", 0.8)
				_ring(prev_ball, 8.0, Color(0.7, 0.9, 1.0), 0.6)
				_ring(prev_ball, 4.0, Color(0.7, 0.9, 1.0), 0.45)
				_burst(prev_ball, 14, Color("9fd8ff"), 160.0, 3.5)
				_show_banner(tr("Splash! +1 stroke"))
				phase = "aim"
				trail.clear()
				_update_hud()
				_check_max()
			"lip":
				SoundLib.play(self, "impact/tin_medium", -14.0)
			"holed":
				SoundLib.play(self, "impact/tin_medium", -3.0)
				phase = "holed"
				phase_t = 1.3
				sink_t = 0.3
				var cp: Vector2 = engine.cup()
				_ring(cp, MgEngine.CUP_R, Color(1, 1, 0.8), 0.5)
				var good: bool = engine.strokes < engine.par() or engine.strokes == 1
				if good:
					SoundLib.play(self, "jingles/win_succeeded", -4.0, "results")
				else:
					SoundLib.play(self, "reward/coin_short", -6.0, "results")
				_confetti(cp, 34 if good else 14)
				_show_banner(tr(MgEngine.score_name(engine.strokes, engine.par())), 1.4)
			"stopped":
				phase = "aim"
				_update_hud()
				_check_max()
	prev_ball = engine.ball
	_step_fx(delta)
	sink_t = maxf(0.0, sink_t - delta)
	if engine.moving:
		if trail.is_empty() or (trail[trail.size() - 1] as Vector2).distance_to(engine.ball) > 12.0:
			trail.append(engine.ball)
			if trail.size() > 18:
				trail.pop_front()
	if phase == "holed":
		phase_t -= delta
		if phase_t <= 0.0:
			_finish_hole_for_player()
	dyn.queue_redraw()
	if glow.visible:
		glow.queue_redraw()

## Out of strokes: the ball is picked up with the maximum.
func _check_max() -> void:
	if not engine.holed and engine.strokes >= MgEngine.MAX_STROKES and phase == "aim":
		_show_banner(tr("Picked up at %d") % MgEngine.MAX_STROKES, 1.4)
		phase = "holed"
		phase_t = 1.3

func _finish_hole_for_player() -> void:
	var n: int = mini(engine.strokes, MgEngine.MAX_STROKES)
	scores[cur][pos_in_course] = n
	if info and engine.holed and cur == 0 and helped_hole != pos_in_course:
		if n == 1:
			info.add("Holes in one")
		if n < engine.par():
			info.add("Birdies or better")
	if cur + 1 < players:
		_start_hole_for(cur + 1)
		return
	_show_card(true)

func _show_card(between: bool) -> void:
	if not started:
		return
	var last := pos_in_course >= _holes().size() - 1
	var all_done := true
	for p in players:
		if scores[p][pos_in_course] < 0:
			all_done = false
	var ended := last and all_done and between
	# Title: the hole just played (solo) or the leader.
	if between and players == 1:
		card_title.text = tr("Hole %d") % (engine.index + 1) + " — " + tr(MgEngine.score_name(scores[0][pos_in_course], engine.par()))
	else:
		card_title.text = tr("Scorecard")
	_fill_grid()
	var lines: Array = []
	var best := 9999
	for p in players:
		best = mini(best, _total(p))
	for p in players:
		var who_name := tr("Player %d") % (p + 1) if players > 1 else tr("Total")
		var crown := "  👑" if ended and players > 1 and _total(p) == best else ""
		lines.append("%s: %d (%s)%s" % [who_name, _total(p), _vs_par(p), crown])
	if ended and helped:
		lines.append(tr("Played with a Mulligan: no record."))
	banner_t = 0.0
	if players > 2 and size.x > size.y:   # a wide window is low: two names a line
		for i in range(lines.size() - 1, 0, -1):
			if i % 2 == 1:
				lines[i - 1] += "     " + str(lines[i])
				lines.remove_at(i)
	card_totals.text = "\n".join(lines)
	card_home.visible = ended
	if ended:
		# (until 2026-12-24 the one button here went Home)
		card_btn.text = tr("Play Again")
		phase = "over"
		_round_over()
	elif between:
		card_btn.text = tr("Next hole") + " ▶"
		phase = "card"
	else:
		card_btn.text = tr("Close")
	card.set_meta("between", between)
	card.visible = true

func _fill_grid() -> void:
	for ch in card_grid.get_children():
		ch.queue_free()
	# The nine holes around the current one, so it fits a phone.
	var holes := _holes()
	var first := (pos_in_course / 9) * 9
	var count := mini(9, holes.size() - first)
	card_grid.columns = count + 2
	var fs := 20
	_cell(tr("Hole"), fs, HomeKit.DIM)
	for i in count:
		_cell(str(holes[first + i] + 1), fs, HomeKit.DIM)
	_cell("Σ", fs, HomeKit.DIM)
	_cell(tr("Par"), fs, HomeKit.DIM)
	var par_sum := 0
	for i in count:
		var par_i: int = MgEngine.HOLES[holes[first + i]].par
		par_sum += par_i
		_cell(str(par_i), fs, HomeKit.DIM)
	_cell(str(par_sum), fs, HomeKit.DIM)
	for p in players:
		_cell("P%d" % (p + 1) if players > 1 else "⛳", fs, BALL_COLORS[p])
		var sum := 0
		for i in count:
			var sc: int = scores[p][first + i]
			var par_i: int = MgEngine.HOLES[holes[first + i]].par
			var col := HomeKit.WHITE
			if sc > 0 and sc < par_i:
				col = GREEN
			elif sc > par_i:
				col = BUMPER
			_cell("·" if sc < 0 else str(sc), fs, col)
			sum += maxi(0, sc)
		_cell(str(sum), fs, BALL_COLORS[p])

func _cell(text: String, fs: int, col: Color) -> void:
	var l := HomeKit.label(text, fs, col, false, true)
	l.custom_minimum_size = Vector2(38, 0)
	card_grid.add_child(l)

func _total(p: int) -> int:
	var t := 0
	for sc in scores[p]:
		t += maxi(0, sc)
	return t

func _vs_par(p: int) -> String:
	var par_sum := 0
	var holes := _holes()
	for i in holes.size():
		if scores[p][i] >= 0:
			par_sum += MgEngine.HOLES[holes[i]].par
	var d := _total(p) - par_sum
	return "E" if d == 0 else ("%+d" % d)

func _on_card_button() -> void:
	var between: bool = card.get_meta("between", false)
	card.visible = false
	if phase == "over":
		_restart()
	elif between and phase == "card":
		pos_in_course += 1
		# Start the hole first: saving while still in "card" phase skipped a
		# hole and, on a course's last hole, indexed past the end (the freeze).
		_start_hole_for(0)
		_save_game()

func _on_card_home() -> void:
	card.visible = false
	_go_home()

func _round_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	if round_recorded or not info:
		return
	round_recorded = true
	SoundLib.play(self, "jingles/win_victory", -4.0, "results")
	info.add("Rounds played")
	if players == 1 and helped:
		pass   # a round with a Mulligan sets no record
	elif players == 1:
		var under := _total(0) - _par_total()
		if info.low("Best round (%s)" % COURSE_NAMES[course], _total(0)):
			info.celebrate(tr("New best round!"))
		info.low("Best vs par", under)
	else:
		info.add("Multiplayer rounds")
		var best := 9999
		for p in players:
			best = mini(best, _total(p))
		var winners: Array = []
		for p in players:
			if _total(p) == best:
				winners.append(tr("Player %d") % (p + 1))
		info.celebrate(tr("%s wins!") % " & ".join(winners))

func _par_total() -> int:
	var s := 0
	for h in _holes():
		s += MgEngine.HOLES[h].par
	return s

# ---------- aiming ----------

func _on_field_input(event: InputEvent) -> void:
	if not started or phase != "aim" or card.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pulling = true
			pull_from = event.position
			pull_to = event.position
		elif pulling:
			pulling = false
			var pull := pull_from - pull_to
			var power := clampf(pull.length() / PULL_FULL, 0.0, 1.0)
			if power > 0.05:
				mulligan = {"ball": engine.ball, "strokes": engine.strokes, "hole": pos_in_course}
				engine.shoot(pull, power)
				phase = "roll"
				trail.clear()
				SoundLib.play(self, "impact/wood_light", lerpf(-12.0, -2.0, power), "game", lerpf(1.15, 0.9, power))
				_burst(engine.ball - pull.normalized() * 6.0, int(4 + power * 8), Color("8fd14f"), 60.0 + power * 90.0, 2.5)
				_update_hud()
		dyn.queue_redraw()
	elif event is InputEventMouseMotion and pulling:
		pull_to = event.position
		dyn.queue_redraw()

# ---------- drawing ----------

func _geom() -> Dictionary:
	var k: float = minf(field.size.x / MgEngine.W, field.size.y / MgEngine.H)
	var o := (field.size - Vector2(MgEngine.W, MgEngine.H) * k) / 2.0
	return {"k": k, "o": o}

func _rect(r: Array, o: Vector2, k: float) -> Rect2:
	return Rect2(o + Vector2(r[0], r[1]) * k, Vector2(r[2] - r[0], r[3] - r[1]) * k)

const WALL_T := 16.0          # stone wall thickness, world units

func _r(a: Array) -> Rect2:
	return Rect2(Vector2(a[0], a[1]), Vector2(a[2] - a[0], a[3] - a[1]))

func _uv(pts: PackedVector2Array, tile: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p / tile)
	return out

## Edges of a set of touching rectangles, minus the shared parts (so the
## island hole's five water rects read as one pond), as multiline pairs.
func _rims(rects: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in rects.size():
		var r := _r(rects[i])
		var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for e in 4:
			var a: Vector2 = cs[e]
			var b: Vector2 = cs[(e + 1) % 4]
			var nn := (b - a).orthogonal().normalized()
			if r.has_point((a + b) / 2.0 + nn):
				nn = -nn
			var steps := maxi(1, int((b - a).length() / 6.0))
			for si in steps:
				var p0 := a.lerp(b, float(si) / steps)
				var p1 := a.lerp(b, float(si + 1) / steps)
				var mid := (p0 + p1) / 2.0 + nn * 3.0
				var shared := false
				for j in rects.size():
					if j != i and MgEngine.in_rect(mid, rects[j]):
						shared = true
				if not shared:
					out.append_array([p0, p1])
	return out

## The course, drawn once per hole: rough grass everywhere, the mown green,
## stone walls, brick blocks, sand, the tee mat and the cup.
func _draw_static() -> void:
	var c := static_layer
	var th := _theme()
	c.draw_texture_rect(Art.tex("rough"), Rect2(Vector2.ZERO, c.size), true, th.rough)
	if engine.hole.is_empty():
		return
	var g := _geom()
	var k: float = g.k
	c.draw_set_transform(g.o, 0.0, Vector2(k, k))
	var h: Dictionary = engine.hole
	var poly: PackedVector2Array = engine.poly
	_draw_decor(c, poly)
	c.draw_colored_polygon(poly, th.grass, _uv(poly, 100.0), Art.tex("grass"))
	# Mown stripes across the green (look pass 2026-11-30): wide soft bands.
	var bb := _poly_bounds(poly)
	var stripe := PackedVector2Array()
	var y := bb.position.y
	var sw := 46.0
	while y < bb.end.y:
		var band := PackedVector2Array([Vector2(bb.position.x, y), Vector2(bb.end.x, y), Vector2(bb.end.x, y + sw), Vector2(bb.position.x, y + sw)])
		for clip in Geometry2D.intersect_polygons(band, poly):
			c.draw_colored_polygon(clip, Color(1, 1, 0.9, 0.06))
		y += sw * 2.0
	# Slopes: shaded from high to low side.
	for s in h.get("slopes", []):
		var r := _r(s)
		var dir := Vector2(s[4], s[5]).normalized()
		for i in 5:
			var f := float(i) / 5.0
			var band: Rect2
			if absf(dir.x) > absf(dir.y):
				band = Rect2(r.position + Vector2(r.size.x * f, 0), Vector2(r.size.x / 5.0, r.size.y))
				if dir.x < 0:
					f = 1.0 - f
			else:
				band = Rect2(r.position + Vector2(0, r.size.y * f), Vector2(r.size.x, r.size.y / 5.0))
				if dir.y < 0:
					f = 1.0 - f
			c.draw_rect(band, Color(1, 1, 0.8, 0.10 * (1.0 - f)) if f < 0.5 else Color(0, 0.1, 0, 0.12 * f))
	# Sand bunkers.
	for s in h.get("sand", []):
		c.draw_texture_rect(Art.tex("sand"), _r(s), true)
	var sand_rim: PackedVector2Array = shore.get("sand", PackedVector2Array())
	if sand_rim.size() > 1:
		c.draw_multiline(sand_rim, Color("a8854a"), 4.0)
		c.draw_multiline(sand_rim, Color(0.2, 0.35, 0.1, 0.5), 1.5)
	# Tee mat.
	var tee := Vector2(h.tee[0], h.tee[1])
	var mat := Rect2(tee - Vector2(28, 22), Vector2(56, 44))
	c.draw_rect(mat.grow(2), Color(0, 0, 0, 0.25))
	c.draw_rect(mat, Color("2e8a40"))
	c.draw_rect(mat, Color("1d5e2a"), false, 2.0)
	# Block shadows, then the stone walls, then brick blocks.
	for b in h.get("blocks", []):
		c.draw_rect(Rect2(_r(b).position + Vector2(4, 6), _r(b).size), Color(0, 0, 0, 0.28))
	_draw_walls(c, poly)
	var hi := PackedVector2Array()
	var lo := PackedVector2Array()
	for b in h.get("blocks", []):
		var r := _r(b)
		c.draw_texture_rect(Art.tex("brick"), r, true)
		var tr_ := Vector2(r.end.x, r.position.y)
		var bl := Vector2(r.position.x, r.end.y)
		hi.append_array([r.position, tr_, r.position, bl])
		lo.append_array([tr_, r.end, bl, r.end])
	if hi.size() > 1:
		c.draw_multiline(hi, Color(1, 0.9, 0.8, 0.45), 2.0)
		c.draw_multiline(lo, Color(0.15, 0.05, 0.02, 0.6), 2.5)
	for m in h.get("mills", []):
		_draw_mill_tower(c, Vector2(m[0], m[1]), m[2])
	# The cup: a soft target ring so it reads from across the green, then a white lip round a dark hole.
	var cp: Vector2 = engine.cup()
	Art.disc(c, cp, MgEngine.CUP_R + 26.0, Color(1, 1, 0.85, 0.10), true)
	c.draw_arc(cp, MgEngine.CUP_R + 18.0, 0, TAU, 40, Color(1, 1, 1, 0.35), 2.0)
	Art.disc(c, cp, MgEngine.CUP_R + 3.0, Color(1, 1, 1, 0.9))
	Art.disc(c, cp, MgEngine.CUP_R, Color("141414"))
	Art.disc(c, cp + Vector2(2, 3), MgEngine.CUP_R * 0.6, Color("262626"))
	c.draw_set_transform(Vector2.ZERO)

## The windmill's body, seen from the front like a toy-course windmill: a
## whitewashed tower narrowing upward, a red roof, a door the ball rolls
## through and a little window. Drawn under the sails.
func _draw_mill_tower(c: CanvasItem, ctr: Vector2, rad: float) -> void:
	var base_w := rad * 0.72   # slim (owner 2026-11-30): the lanes beside it stay open
	var top_w := rad * 0.45
	var y_base := ctr.y + rad * 0.32
	var y_top := ctr.y - rad * 1.05
	var body := PackedVector2Array([Vector2(ctr.x - base_w / 2, y_base), Vector2(ctr.x - top_w / 2, y_top),
		Vector2(ctr.x + top_w / 2, y_top), Vector2(ctr.x + base_w / 2, y_base)])
	var shadow := PackedVector2Array()
	for p in body:
		shadow.append(p + Vector2(8, 10))
	c.draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	c.draw_colored_polygon(body, Color(1.0, 0.97, 0.9), _uv(body, 96.0), Art.tex("stone"))
	c.draw_colored_polygon(body, Color(1, 1, 1, 0.45))
	# Shade on the right half for roundness.
	var half := PackedVector2Array([Vector2(ctr.x + base_w * 0.18, y_base), Vector2(ctr.x + top_w * 0.18, y_top),
		Vector2(ctr.x + top_w / 2, y_top), Vector2(ctr.x + base_w / 2, y_base)])
	c.draw_colored_polygon(half, Color(0.1, 0.1, 0.25, 0.18))
	c.draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3]]), Color("5a5246"), 2.5)
	# Roof.
	var roof := PackedVector2Array([Vector2(ctr.x - top_w * 0.62, y_top + 4), Vector2(ctr.x, y_top - rad * 0.42),
		Vector2(ctr.x + top_w * 0.62, y_top + 4)])
	c.draw_colored_polygon(roof, Color(0.85, 0.35, 0.3), _uv(roof, 64.0), Art.tex("wood"))
	c.draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[0]]), Color("4a1a12"), 2.5)
	# Door (the tunnel) and window.
	var dw := rad * 0.34
	var door := Rect2(ctr.x - dw / 2, y_base - rad * 0.3, dw, rad * 0.3)
	c.draw_rect(door, Color("1c1410"))
	Art.disc(c, Vector2(ctr.x, door.position.y), dw / 2, Color("1c1410"))
	c.draw_rect(Rect2(ctr.x - 7, y_top + rad * 0.2, 14, 18), Color("2a3a55"))
	c.draw_rect(Rect2(ctr.x - 7, y_top + rad * 0.2, 14, 18), Color("5a3a1a"), false, 2.0)

## Thick stone walls on the outside of the green, with a shadow inside.
func _draw_walls(c: CanvasItem, poly: PackedVector2Array) -> void:
	var n := poly.size()
	var normals: Array = []
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var nn := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) / 2.0 + nn * 2.0, poly):
			nn = -nn
		normals.append(nn)
	var shade := PackedVector2Array()
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	var stone := Art.tex("stone")
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var nn: Vector2 = normals[i]
		shade.append_array([a - nn * 4.0, b - nn * 4.0])
		inner.append_array([a, b])
		outer.append_array([a + nn * WALL_T, b + nn * WALL_T])
	c.draw_multiline(shade, Color(0, 0, 0, 0.22), 8.0)
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var nn: Vector2 = normals[i]
		var quad := PackedVector2Array([a, b, b + nn * WALL_T, a + nn * WALL_T])
		c.draw_colored_polygon(quad, Color.WHITE, _uv(quad, 96.0), stone)
		# The corner block after this side.
		var n2: Vector2 = normals[(i + 1) % n]
		if nn.dot(n2) < 0.999:
			var cap := PackedVector2Array([b, b + nn * WALL_T, b + (nn + n2) * WALL_T, b + n2 * WALL_T])
			c.draw_colored_polygon(cap, Color.WHITE, _uv(cap, 96.0), stone)
	c.draw_multiline(inner, Color(1, 1, 0.95, 0.5), 2.5)
	c.draw_multiline(outer, Color(0, 0, 0, 0.45), 2.5)

## Each nine has its own look (look pass 2026-11-30): Front 9 = sunny meadow,
## Back 9 = late afternoon, Garden 9 = a flower garden with hedges.
func _theme() -> Dictionary:
	match engine.index / 9:
		1:
			return {"grass": Color(1.04, 0.98, 0.86), "rough": Color(1.0, 0.92, 0.78), "flowers": 0.5, "n": 80}
		2:
			return {"grass": Color(0.94, 1.06, 0.96), "rough": Color(0.9, 1.0, 0.92), "flowers": 0.25, "n": 120}
	return {"grass": Color.WHITE, "rough": Color.WHITE, "flowers": 0.65, "n": 70}

static func _poly_bounds(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r

## Scenery round the green (owner 2026-12-09 / 12-12 / 12-14: "add sprites around the green,
## decorations"). Drawn once per hole into the static layer, the same every visit (seeded per hole),
## filling whatever part of the world the phone shows. Layers, bottom to top:
##   1. dappled ground (soft light and shade patches on the rough)
##   2. a path round the course just outside the wall, edged per nine (flowers / paving + lanterns /
##      a clipped hedge with roses)
##   3. set pieces in the biggest clearings (pond with ducks, fountain, gazebo, flower roundabout,
##      golf cart, clubhouse, big shade tree) and a wooden hole sign by the tee
##   4. the scattered props (trees, bushes, rocks, benches, lamps, balloons, beds, picnics...)
## Moving bits (ducks, fountain spray, butterflies / fireflies, petals, a bird's shadow) are drawn in
## _draw_ambient() from what this pass records in `scenery`.
const BORDER := 30.0          # the path's width outside the wall (world units)
const HEDGE := 16.0           # Garden 9's hedge outside the path

func _draw_decor(c: CanvasItem, poly: PackedVector2Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1000 + engine.index
	var flowers := [Color("ffffff"), Color("ffd93a"), Color("ff7ab0"), Color("b48cff")]
	var th := _theme()
	var view := _view_rect().grow(30.0)
	scenery = {"ponds": [], "fountains": [], "lamps": [], "spots": []}
	# 1. Dappled ground: big soft patches of sun and shade, so the rough isn't one flat colour.
	for i in 22:
		var p := Vector2(r.randf_range(view.position.x, view.end.x), r.randf_range(view.position.y, view.end.y))
		var light := r.randf() < 0.5
		Art.disc(c, p, r.randf_range(70, 150), Color(1, 1, 0.7, 0.07) if light else Color(0, 0.08, 0, 0.12), true)
	# 2. The path and its edging.
	var nine: int = engine.index / 9
	_draw_border(c, poly, nine, r)
	var keep := WALL_T + BORDER + (HEDGE if nine == 2 else 0.0) + 10.0
	# 3. Set pieces in the clearings, then the hole sign.
	var taken: Array = []   # [centre, radius] already used
	var tall: Array = []
	var top: Array = []
	_place_set_pieces(c, view, keep, nine, r, taken, tall)
	_place_hole_sign(c, view, keep, taken, top)
	# 4. Scattered props. Drawn in layers so nothing tall is painted over by
	# something flat: ground props now, trees and bushes next, lamps and balloons on top.
	var n := int(float(th.n) * 1.5 * clampf(view.get_area() / (MgEngine.W * MgEngine.H * 1.3), 0.8, 1.8))
	for i in n:
		var p := Vector2(r.randf_range(view.position.x, view.end.x), r.randf_range(view.position.y, view.end.y))
		var near := Geometry2D.is_point_in_polygon(p, poly)
		var gap := _wall_gap(p)   # room between this spot and the nearest wall
		if near or gap < keep or _in_taken(p, taken, 10.0):
			continue
		var kind := r.randf()
		# The wider props (balloons, benches, beds, picnics) need more room,
		# so close to the wall they become bushes or flowers instead.
		if kind >= 0.30 and kind < 0.47 and gap < keep + 16.0:
			kind = 0.5
		if kind < 0.17:
			tall.append(_prop_tree.bind(c, p, r.randf_range(26, 42), r.randf() < 0.45))
		elif kind < 0.24:
			_prop_rock(c, p, r.randf_range(10, 20))
		elif kind < 0.28:
			_prop_mushrooms(c, p, r)
		elif kind < 0.29:
			_prop_sign(c, p)
		elif kind < 0.30:
			_prop_gnome(c, p, r)
		# More scenery (owner 2026-12-12: more sprites and decorations
		# around the green): balloons, benches, lamps, flower beds, picnics.
		elif kind < 0.35:
			top.append(_prop_balloons.bind(c, p, r.randi()))
		elif kind < 0.38:
			_prop_bench(c, p, r.randf() < 0.5)
		elif kind < 0.41:
			top.append(_prop_lamp.bind(c, p))
			scenery.lamps.append(p)
		elif kind < 0.45:
			_prop_flowerbed(c, p, r)
		elif kind < 0.47:
			_prop_picnic(c, p, r)
		elif kind < 0.49:
			_prop_stump(c, p, r.randf_range(9, 14))
		elif r.randf() < 1.0 - float(th.flowers):
			tall.append(_prop_bush.bind(c, p, r.randf_range(14, 26)))
		else:
			var col: Color = flowers[r.randi() % flowers.size()]
			for j in 3:
				var q := p + Vector2(r.randf_range(-8, 8), r.randf_range(-8, 8))
				Art.disc(c, q, 3.0, col)
				Art.disc(c, q, 1.2, Color("ffcc33"))
		if gap > keep + 30.0:
			scenery.spots.append(p)   # where butterflies may wander
	for f in tall + top:
		(f as Callable).call()

## World rectangle the field shows (the course is centred, the rest is scenery).
func _view_rect() -> Rect2:
	if field == null or field.size.x <= 1.0:
		return Rect2(0, 0, MgEngine.W, MgEngine.H)
	var g := _geom()
	return Rect2(-g.o / g.k, field.size / g.k)

func _wall_gap(p: Vector2) -> float:
	var gap := INF
	for sg in engine.segs:
		gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1])))
	return gap

static func _in_taken(p: Vector2, taken: Array, pad: float) -> bool:
	for t_ in taken:
		if p.distance_to(t_[0]) < float(t_[1]) + pad:
			return true
	return false

## The path round the course: Front 9 pale gravel edged with flowers, Back 9 warm flagstones with
## lantern posts, Garden 9 gravel inside a clipped hedge dotted with roses.
func _draw_border(c: CanvasItem, poly: PackedVector2Array, nine: int, r: RandomNumberGenerator) -> void:
	var outer := Geometry2D.offset_polygon(poly, WALL_T + BORDER, Geometry2D.JOIN_MITER)
	if outer.is_empty():
		return
	var ring: PackedVector2Array = outer[0]
	if nine == 2:
		var hedge := Geometry2D.offset_polygon(poly, WALL_T + BORDER + HEDGE, Geometry2D.JOIN_ROUND)
		if not hedge.is_empty():
			var hp: PackedVector2Array = hedge[0]
			var sh := PackedVector2Array()
			for p in hp:
				sh.append(p + Vector2(6, 9))
			c.draw_colored_polygon(sh, Color(0, 0, 0, 0.3))
			c.draw_colored_polygon(hp, Color("1e5a26"))
			_ring_dots(c, hp, 13.0, Color("2f7a33"), 9.0, Vector2(-2, -2))
			_ring_dots(c, hp, 13.0, Color("49983f"), 4.0, Vector2(-4, -5))
			# roses tucked in the hedge
			var cols := [Color("ff4f6d"), Color("ffffff"), Color("ff9ec4")]
			var step := 0
			for i in hp.size():
				var a := hp[i]
				var b := hp[(i + 1) % hp.size()]
				var m := int(a.distance_to(b) / 46.0)
				for j in m:
					var q := a.lerp(b, (j + 0.5) / maxf(1.0, m)) + Vector2(r.randf_range(-4, 4), r.randf_range(-4, 4))
					Art.disc(c, q, 4.5, cols[step % cols.size()])
					Art.disc(c, q, 1.6, Color(1, 1, 0.6))
					step += 1
	var tint: Color = [Color(0.95, 0.93, 0.88), Color(0.98, 0.78, 0.62), Color(0.92, 0.9, 0.86)][nine]
	var under := PackedVector2Array()
	for p in ring:
		under.append(p + Vector2(3, 4))
	c.draw_colored_polygon(under, Color(0, 0, 0, 0.18))
	if nine == 1:
		c.draw_colored_polygon(ring, tint, _uv(ring, 80.0), Art.tex("stone"))
		c.draw_colored_polygon(ring, Color(0.5, 0.32, 0.15, 0.18))
	else:
		c.draw_colored_polygon(ring, tint, _uv(ring, 64.0), Art.tex("sand"))
		c.draw_colored_polygon(ring, Color(0.55, 0.55, 0.5, 0.35))
	var edge := ring.duplicate()
	edge.append(ring[0])
	c.draw_polyline(edge, Color(0.25, 0.2, 0.12, 0.55), 3.0)
	if nine == 0:
		var cols0 := [Color("ffd93a"), Color("ff7ab0"), Color("ffffff"), Color("b48cff")]
		var k := 0
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var m := int(a.distance_to(b) / 24.0)
			var out_n := (b - a).orthogonal().normalized()
			if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out_n * 4.0, ring):
				out_n = -out_n
			for j in m:
				var q := a.lerp(b, (j + 0.5) / maxf(1.0, m)) + out_n * 7.0
				Art.disc(c, q, 6.0, Color("2f7330"))
				Art.disc(c, q + Vector2(-1, -1), 3.6, cols0[k % cols0.size()])
				Art.disc(c, q + Vector2(-1, -1), 1.3, Color("ffcc33"))
				k += 1
	elif nine == 1:
		# lantern posts at the path's corners (they glow at night: _draw_glow)
		for i in ring.size():
			var q := ring[i]
			Art.disc(c, q + Vector2(5, 7), 9.0, Color(0, 0, 0, 0.35), true)
			Art.disc(c, q, 7.5, Color("2e2e33"))
			Art.disc(c, q, 5.0, Color("ffd98a"))
			Art.disc(c, q + Vector2(-1.5, -1.5), 1.8, Color.WHITE)
			scenery.lamps.append(q)

## Round blobs along a closed outline (the hedge's leafy edge).
func _ring_dots(c: CanvasItem, pts: PackedVector2Array, step: float, col: Color, rad: float, off: Vector2) -> void:
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var m := maxi(1, int(a.distance_to(b) / step))
		for j in m:
			Art.disc(c, a.lerp(b, float(j) / m) + off, rad, col)

## Up to three set pieces, each in the biggest clearing left (a grid search), never two alike.
func _place_set_pieces(c: CanvasItem, view: Rect2, keep: float, nine: int, r: RandomNumberGenerator, taken: Array, tall: Array) -> void:
	var kinds: Array = [["pond", "roundabout", "gazebo", "cart", "tree"], ["clubhouse", "fountain", "cart", "tree", "pond"],
		["fountain", "gazebo", "roundabout", "pond", "tree"]][nine]
	var start := r.randi() % kinds.size()
	var inner := view.grow(-24.0)
	for n in 3:
		var best := Vector2.ZERO
		var best_room := 0.0
		var y := inner.position.y
		while y < inner.end.y:
			var x := inner.position.x
			while x < inner.end.x:
				var p := Vector2(x, y)
				if not Geometry2D.is_point_in_polygon(p, engine.poly):
					var room := _wall_gap(p) - keep
					for t_ in taken:
						room = minf(room, p.distance_to(t_[0]) - float(t_[1]) - 12.0)
					if room > best_room:
						best_room = room
						best = p
				x += 24.0
			y += 24.0
		if best_room < 46.0:
			return
		var rad := minf(best_room, 110.0)
		taken.append([best, rad])
		var kind: String = kinds[(start + n) % kinds.size()]
		match kind:
			"pond":
				_piece_pond(c, best, rad, r)
			"fountain":
				_piece_fountain(c, best, rad)
			"roundabout":
				_piece_roundabout(c, best, rad, r)
			"gazebo":
				tall.append(_piece_gazebo.bind(c, best, rad))
			"cart":
				_piece_cart(c, best, rad, r)
			"clubhouse":
				tall.append(_piece_clubhouse.bind(c, best, rad))
			_:
				tall.append(_piece_big_tree.bind(c, best, rad))

## A little pond: reeds, lily pads, a stone edge; two ducks paddle on it (ambient).
func _piece_pond(c: CanvasItem, p: Vector2, rad: float, r: RandomNumberGenerator) -> void:
	var rx := rad * 0.92
	var ry := rad * 0.68
	var pts := PackedVector2Array()
	var stones := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var wob := 1.0 + 0.08 * sin(a * 3.0 + float(r.randi() % 7))
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry) * wob)
	for q in pts:
		stones.append(p + (q - p) * 1.1)
	c.draw_colored_polygon(stones, Color("8b8f86"))
	_ring_dots(c, stones, 10.0, Color("a7ab9f"), 5.5, Vector2.ZERO)
	c.draw_colored_polygon(pts, Color.WHITE, _uv(pts, 90.0), Art.tex("water"))
	var deep := PackedVector2Array()
	for q in pts:
		deep.append(p + (q - p) * 0.6)
	c.draw_colored_polygon(deep, Color(0.0, 0.1, 0.3, 0.18))
	for i in 5:   # lily pads
		var a := r.randf() * TAU
		var q := p + Vector2(cos(a) * rx, sin(a) * ry) * r.randf_range(0.3, 0.75)
		var s := r.randf_range(7, 11)
		Art.disc(c, q, s, Color("3d8a3a"))
		Art.disc(c, q + Vector2(-s * 0.2, -s * 0.2), s * 0.6, Color("58a850"))
		if i % 2 == 0:
			Art.disc(c, q + Vector2(s * 0.3, -s * 0.1), 3.5, Color("ffb3d1"))
	for i in 6:   # reeds on the far bank
		var a := lerpf(PI * 1.1, PI * 1.6, i / 5.0)
		var q := p + Vector2(cos(a) * rx * 1.08, sin(a) * ry * 1.08)
		c.draw_line(q, q + Vector2(r.randf_range(-3, 3), -16), Color("4f7a2a"), 2.5)
		c.draw_rect(Rect2(q + Vector2(-2, -20), Vector2(4, 8)), Color("6b4423"))
	scenery.ponds.append([p, Vector2(rx, ry)])

## A stone fountain: round basin, water, a pedestal; the spray moves (ambient).
func _piece_fountain(c: CanvasItem, p: Vector2, rad: float) -> void:
	var s := minf(rad * 0.75, 70.0)
	Art.disc(c, p + Vector2(6, 9), s * 1.08, Color(0, 0, 0, 0.35), true)
	# paving round it
	Art.disc(c, p, s * 1.25, Color("cbbfa6"))
	Art.disc(c, p, s * 1.25, Color(0.4, 0.3, 0.2, 0.12))
	Art.disc(c, p, s, Color("9a9488"))
	Art.disc(c, p, s * 0.86, Color("5fa8d8"))
	Art.disc(c, p + Vector2(-s * 0.2, -s * 0.2), s * 0.5, Color(1, 1, 1, 0.18), true)
	Art.disc(c, p, s * 0.3, Color("b5ad9e"))
	Art.disc(c, p, s * 0.2, Color("8fd0f2"))
	scenery.fountains.append([p, s])

## A round flower bed in rings of colour round a little tree.
func _piece_roundabout(c: CanvasItem, p: Vector2, rad: float, r: RandomNumberGenerator) -> void:
	var s := minf(rad * 0.85, 80.0)
	Art.disc(c, p + Vector2(4, 6), s * 1.05, Color(0, 0, 0, 0.25), true)
	Art.disc(c, p, s, Color("e2d2b0"))
	Art.disc(c, p, s * 0.9, Color("5a3a22"))
	var rings := [Color("ff4f6d"), Color("ffd93a"), Color("b48cff"), Color("ffffff")]
	var off := r.randi() % rings.size()
	for k in 3:
		var rr := s * (0.78 - k * 0.22)
		var m := int(TAU * rr / 9.0)
		for i in m:
			var a := TAU * i / m + k * 0.3
			var q := p + Vector2(cos(a), sin(a)) * rr
			Art.disc(c, q, 5.0, Color("2f7330"))
			Art.disc(c, q, 3.5, rings[(k + off) % rings.size()])
	_prop_tree(c, p + Vector2(0, s * 0.1), s * 0.32, false)

## A white gazebo from above: an eight-sided shingled roof with a finial.
func _piece_gazebo(c: CanvasItem, p: Vector2, rad: float) -> void:
	var s := minf(rad * 0.8, 72.0)
	var oct := PackedVector2Array()
	var sh := PackedVector2Array()
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		oct.append(p + Vector2(cos(a), sin(a)) * s)
		sh.append(p + Vector2(cos(a), sin(a)) * s + Vector2(12, 16))
	c.draw_colored_polygon(sh, Color(0, 0, 0, 0.32))
	Art.disc(c, p, s * 1.15, Color("d8ccb4"))   # deck
	c.draw_colored_polygon(oct, Color(0.85, 0.42, 0.38), _uv(oct, 48.0), Art.tex("roof"))
	# ridges from each corner to the top, lit on the left
	var lines := PackedVector2Array()
	for i in 8:
		lines.append_array([oct[i], p])
	c.draw_multiline(lines, Color(1, 1, 1, 0.55), 2.0)
	var right := PackedVector2Array([p, oct[7], oct[0], oct[1], oct[2]])
	c.draw_colored_polygon(right, Color(0, 0, 0.1, 0.15))
	var edge := oct.duplicate()
	edge.append(oct[0])
	c.draw_polyline(edge, Color("f4efe4"), 3.0)
	Art.disc(c, p, 6.0, Color("f4efe4"))
	Art.disc(c, p + Vector2(-1.5, -1.5), 2.5, Color.WHITE)

## A golf cart parked on a little patch of path: white canopy, seats, wheels peeking out.
func _piece_cart(c: CanvasItem, p: Vector2, rad: float, r: RandomNumberGenerator) -> void:
	var s := minf(rad * 0.6, 44.0)
	var up := r.randf() < 0.5
	var sz := Vector2(s * 1.0, s * 1.6) if up else Vector2(s * 1.6, s * 1.0)
	var o := p - sz / 2.0
	Art.disc(c, p, s * 1.3, Color("d9c9a1"))
	c.draw_rect(Rect2(o + Vector2(7, 9), sz), Color(0, 0, 0, 0.3))
	var wheels := [Vector2(-0.08, 0.12), Vector2(0.92, 0.12), Vector2(-0.08, 0.72), Vector2(0.92, 0.72)]
	for w in wheels:
		var q := o + (Vector2(w.x * sz.x, w.y * sz.y) if up else Vector2(w.y * sz.x, w.x * sz.y))
		c.draw_rect(Rect2(q, Vector2(s * 0.18, s * 0.3) if up else Vector2(s * 0.3, s * 0.18)), Color("26262a"))
	c.draw_rect(Rect2(o, sz), Color("2d8a4a"))
	var roof := Rect2(o + sz * 0.08, sz * Vector2(0.84, 0.55) if up else sz * Vector2(0.55, 0.84))
	c.draw_rect(Rect2(roof.position + Vector2(3, 4), roof.size), Color(0, 0, 0, 0.25))
	c.draw_rect(roof, Color("f4f1ea"))
	c.draw_rect(roof, Color("b9b4a8"), false, 2.0)
	var bag := o + (sz * Vector2(0.5, 0.82) if up else sz * Vector2(0.82, 0.5))
	Art.disc(c, bag, s * 0.16, Color("c0392b"))
	for i in 3:   # clubs sticking out of the bag
		Art.disc(c, bag + Vector2(i - 1, -1) * s * 0.08, s * 0.05, Color("dcdcdc"))

## The clubhouse from above: a pitched roof with a ridge, a chimney and a striped awning.
func _piece_clubhouse(c: CanvasItem, p: Vector2, rad: float) -> void:
	var s := minf(rad * 0.85, 84.0)
	var rect := Rect2(p - Vector2(s, s * 0.7), Vector2(s * 2.0, s * 1.4))
	c.draw_rect(Rect2(rect.position + Vector2(12, 16), rect.size), Color(0, 0, 0, 0.32))
	var mid := rect.position.y + rect.size.y / 2.0
	var top_half := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x, mid), Vector2(rect.position.x, mid)])
	var bot_half := PackedVector2Array([Vector2(rect.position.x, mid), Vector2(rect.end.x, mid), rect.end, Vector2(rect.position.x, rect.end.y)])
	c.draw_colored_polygon(top_half, Color(0.95, 0.55, 0.45), _uv(top_half, 48.0), Art.tex("roof"))
	c.draw_colored_polygon(bot_half, Color(0.75, 0.4, 0.33), _uv(bot_half, 48.0), Art.tex("roof"))
	c.draw_line(Vector2(rect.position.x, mid), Vector2(rect.end.x, mid), Color("5a2a1e"), 4.0)
	c.draw_rect(rect, Color("5a2a1e"), false, 2.5)
	var ch := Rect2(rect.position + Vector2(rect.size.x * 0.72, rect.size.y * 0.12), Vector2(14, 14))
	c.draw_rect(Rect2(ch.position + Vector2(4, 5), ch.size), Color(0, 0, 0, 0.3))
	c.draw_rect(ch, Color("8a5a46"))
	c.draw_rect(ch.grow(-3), Color("2a1a14"))
	# awning over the door, striped
	var aw := Rect2(Vector2(p.x - s * 0.45, rect.end.y), Vector2(s * 0.9, 14))
	for i in 6:
		c.draw_rect(Rect2(aw.position + Vector2(aw.size.x * i / 6.0, 0), Vector2(aw.size.x / 6.0, aw.size.y)), Color("2d8a4a") if i % 2 == 0 else Color("f4f1ea"))
	c.draw_rect(aw, Color(0, 0, 0, 0.3), false, 1.5)

## One great shade tree whose canopy spills its shadow over the grass.
func _piece_big_tree(c: CanvasItem, p: Vector2, rad: float) -> void:
	var s := minf(rad * 0.8, 74.0)
	Art.disc(c, p + Vector2(s * 0.35, s * 0.45), s * 1.15, Color(0, 0, 0, 0.32), true)
	var blobs := [Vector2(0, 0), Vector2(-0.45, -0.2), Vector2(0.42, -0.25), Vector2(-0.25, 0.4), Vector2(0.35, 0.35), Vector2(0, -0.5)]
	for b in blobs:
		Art.disc(c, p + b * s, s * 0.62, Color("1f5a24"))
	for b in blobs:
		Art.disc(c, p + b * s + Vector2(-s * 0.08, -s * 0.1), s * 0.45, Color("2f7a2e"))
	for b in blobs:
		Art.disc(c, p + b * s + Vector2(-s * 0.18, -s * 0.22), s * 0.2, Color("63b04a"))

## A wooden sign near the tee: the hole number and its par.
func _place_hole_sign(c: CanvasItem, view: Rect2, keep: float, taken: Array, top: Array) -> void:
	var tee := Vector2(engine.hole.tee[0], engine.hole.tee[1])
	var best := Vector2.INF
	var best_d := INF
	var inner := view.grow(-40.0)
	for i in 48:
		var a := TAU * i / 48.0
		for dd in [keep + 30.0, keep + 60.0, keep + 100.0]:
			# march out from the tee until we're outside the wall, then dd further
			var dir := Vector2(cos(a), sin(a))
			var p := tee
			var steps := 0
			while Geometry2D.is_point_in_polygon(p, engine.poly) and steps < 80:
				p += dir * 12.0
				steps += 1
			p += dir * dd
			if not inner.has_point(p) or _wall_gap(p) < keep + 22.0 or _in_taken(p, taken, 40.0):
				continue
			var d := p.distance_to(tee)
			if d < best_d:
				best_d = d
				best = p
	if best == Vector2.INF:
		return
	taken.append([best, 48.0])
	top.append(_prop_hole_sign.bind(c, best))

func _prop_hole_sign(c: CanvasItem, p: Vector2) -> void:
	var w := 78.0
	var h := 50.0
	var board := Rect2(p - Vector2(w / 2.0, h), Vector2(w, h))
	c.draw_rect(Rect2(p + Vector2(-3, -6), Vector2(6, 16)), Color("4a3018"))
	c.draw_rect(Rect2(board.position + Vector2(6, 8), board.size), Color(0, 0, 0, 0.3))
	c.draw_texture_rect(Art.tex("wood"), board, true, Color(1.1, 1.0, 0.9))
	c.draw_rect(board, Color("3a2412"), false, 3.0)
	var f := ThemeDB.fallback_font
	c.draw_string(f, board.position + Vector2(0, 22), tr("Hole %d") % (engine.index + 1), HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color("fff4dc"))
	c.draw_string(f, board.position + Vector2(0, 42), tr("Par %d") % engine.par(), HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color("ffd98a"))

## A garden gnome: red hat, white beard, blue coat (from above, a little tilted).
func _prop_gnome(c: CanvasItem, p: Vector2, r: RandomNumberGenerator) -> void:
	Art.disc(c, p + Vector2(4, 6), 9.0, Color(0, 0, 0, 0.3), true)
	Art.disc(c, p + Vector2(0, 3), 7.5, Color("3a6fd8") if r.randf() < 0.5 else Color("2d8a4a"))
	Art.disc(c, p + Vector2(0, 1), 5.0, Color("f4f1ea"))
	Art.disc(c, p + Vector2(0, -3), 4.0, Color("f2c9a0"))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -4), p + Vector2(5, -4), p + Vector2(1, -15)]), Color("e0413f"))

func _prop_bush(c: CanvasItem, p: Vector2, s: float) -> void:
	Art.disc(c, p + Vector2(5, 7), s * 1.15, Color(0, 0, 0, 0.35), true)
	Art.disc(c, p, s, Color("1f5220"))
	Art.disc(c, p + Vector2(-s * 0.3, -s * 0.25), s * 0.7, Color("2f7330"))
	Art.disc(c, p + Vector2(s * 0.35, -s * 0.1), s * 0.55, Color("3a8a3a"))
	Art.disc(c, p + Vector2(-s * 0.4, -s * 0.45), s * 0.25, Color("5aa850"))

## Decorations in the rough (owner 2026-12-09: sprites around the green).
func _prop_tree(c: CanvasItem, p: Vector2, s: float, pine: bool) -> void:
	Art.disc(c, p + Vector2(s * 0.35, s * 0.55), s * 0.9, Color(0, 0, 0, 0.30), true)
	c.draw_rect(Rect2(p.x - s * 0.1, p.y, s * 0.2, s * 0.6), Color("5a3a1e"))
	if pine:
		for i in 3:
			var w := s * (0.95 - i * 0.22)
			var y := p.y - i * s * 0.34
			c.draw_colored_polygon(PackedVector2Array([Vector2(p.x - w, y + s * 0.15), Vector2(p.x + w, y + s * 0.15), Vector2(p.x, y - s * 0.55)]), Color("1d5a2a").lightened(i * 0.08))
	else:
		Art.disc(c, p + Vector2(0, -s * 0.15), s * 0.95, Color("246b2a"))
		Art.disc(c, p + Vector2(-s * 0.3, -s * 0.4), s * 0.62, Color("33872f"))
		Art.disc(c, p + Vector2(s * 0.35, -s * 0.2), s * 0.5, Color("3f9a38"))
		Art.disc(c, p + Vector2(-s * 0.35, -s * 0.55), s * 0.22, Color("7fd060"))

func _prop_rock(c: CanvasItem, p: Vector2, s: float) -> void:
	Art.disc(c, p + Vector2(4, 6), s * 1.1, Color(0, 0, 0, 0.30), true)
	Art.disc(c, p, s, Color("6c7076"))
	Art.disc(c, p + Vector2(-s * 0.2, -s * 0.2), s * 0.72, Color("8b9097"))
	Art.disc(c, p + Vector2(-s * 0.35, -s * 0.38), s * 0.25, Color("c6cbd1"))

func _prop_mushrooms(c: CanvasItem, p: Vector2, r: RandomNumberGenerator) -> void:
	for i in 3:
		var q := p + Vector2(r.randf_range(-12, 12), r.randf_range(-6, 6))
		var s := r.randf_range(5, 8)
		c.draw_rect(Rect2(q.x - s * 0.25, q.y, s * 0.5, s), Color("f1e6d0"))
		Art.disc(c, q, s, Color("d83a3a"))
		Art.disc(c, q + Vector2(-s * 0.3, -s * 0.2), s * 0.2, Color("ffffff"))
		Art.disc(c, q + Vector2(s * 0.3, s * 0.1), s * 0.15, Color("ffffff"))

const BALLOON_COLORS := [Color("ff4f6d"), Color("ffb347"), Color("4fc3f7"), Color("9b7bff"), Color("5fd35f"), Color("ff7ab0"), Color("ffe14d")]

## A bunch of 3-5 balloons tied to a little stake; they float above the
## course, so their shadows fall well to the side.
func _prop_balloons(c: CanvasItem, p: Vector2, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var tops: Array = []
	for i in r.randi_range(3, 5):
		tops.append(p + Vector2(r.randf_range(-22, 22), r.randf_range(-38, -18)))
	for q in tops:
		Art.disc(c, q + Vector2(22, 30), 12.0, Color(0, 0, 0, 0.22), true)
	for q in tops:
		c.draw_line(p, q + Vector2(0, 11), Color(1, 1, 1, 0.75), 1.2)
	Art.disc(c, p, 3.0, Color("5a3a1e"))
	for q in tops:
		var col: Color = BALLOON_COLORS[r.randi() % BALLOON_COLORS.size()]
		c.draw_rect(Rect2(q.x - 1.5, q.y + 9.0, 3.0, 3.0), col.darkened(0.3))
		Art.disc(c, q, 11.0, col.darkened(0.25))
		Art.disc(c, q + Vector2(-1, -1), 9.5, col)
		Art.disc(c, q + Vector2(-3.5, -4), 3.2, Color(1, 1, 1, 0.7))

## Park bench from above: four slats on two iron legs.
func _prop_bench(c: CanvasItem, p: Vector2, upright: bool) -> void:
	var w := 40.0
	var h := 16.0
	var sz := Vector2(w, h) if not upright else Vector2(h, w)
	var o := p - sz / 2.0
	c.draw_rect(Rect2(o + Vector2(4, 5), sz), Color(0, 0, 0, 0.28))
	if not upright:
		for x in [4.0, w - 7.0]:
			c.draw_rect(Rect2(o.x + x, o.y - 1, 3, h + 2), Color("2e2e33"))
		for i in 4:
			c.draw_rect(Rect2(o.x, o.y + i * 4.0, w, 3.2), Color("b07a44").darkened(i * 0.06))
	else:
		for y in [4.0, w - 7.0]:
			c.draw_rect(Rect2(o.x - 1, o.y + y, h + 2, 3), Color("2e2e33"))
		for i in 4:
			c.draw_rect(Rect2(o.x + i * 4.0, o.y, 3.2, w), Color("b07a44").darkened(i * 0.06))

## Street lamp from above: post shadow, round glass head with a warm glow.
func _prop_lamp(c: CanvasItem, p: Vector2) -> void:
	c.draw_line(p, p + Vector2(26, 34), Color(0, 0, 0, 0.25), 4.0)
	Art.disc(c, p, 22.0, Color(1.0, 0.92, 0.55, 0.22), true)
	Art.disc(c, p, 7.5, Color("2e2e33"))
	Art.disc(c, p, 5.0, Color("fff1b0"))
	Art.disc(c, p + Vector2(-1.5, -1.5), 2.0, Color.WHITE)

## Raised flower bed: a wooden border around soil packed with blooms.
func _prop_flowerbed(c: CanvasItem, p: Vector2, r: RandomNumberGenerator) -> void:
	var sz := Vector2(r.randf_range(40, 58), r.randf_range(22, 30))
	var rect := Rect2(p - sz / 2.0, sz)
	c.draw_rect(Rect2(rect.position + Vector2(4, 5), sz), Color(0, 0, 0, 0.28))
	c.draw_rect(rect, Color("8a5a2e"))
	c.draw_rect(rect.grow(-4.0), Color("5a3a22"))
	var col: Color = BALLOON_COLORS[r.randi() % BALLOON_COLORS.size()]
	var col2: Color = BALLOON_COLORS[r.randi() % BALLOON_COLORS.size()]
	var x := rect.position.x + 9.0
	var row := 0
	while x < rect.end.x - 6.0:
		for yy in [rect.position.y + 9.0, rect.end.y - 9.0]:
			var q := Vector2(x + (3.0 if row % 2 else 0.0), yy)
			Art.disc(c, q, 5.0, Color("2f7330"))
			Art.disc(c, q, 3.4, col if (row + int(yy)) % 2 == 0 else col2)
			Art.disc(c, q, 1.2, Color("ffcc33"))
		x += 9.0
		row += 1
	c.draw_rect(rect, Color("5a3a1e"), false, 1.5)

## Picnic blanket (red and white checks) with a basket.
func _prop_picnic(c: CanvasItem, p: Vector2, r: RandomNumberGenerator) -> void:
	var n := 4
	var cell := 9.0
	var o := p - Vector2(n, n) * cell / 2.0
	c.draw_rect(Rect2(o + Vector2(3, 4), Vector2(n, n) * cell), Color(0, 0, 0, 0.2))
	for y in n:
		for x in n:
			c.draw_rect(Rect2(o + Vector2(x, y) * cell, Vector2(cell, cell)), Color("e0413f") if (x + y) % 2 == 0 else Color("f6f1e7"))
	var b := o + Vector2(n * cell * 0.55, n * cell * 0.15)
	c.draw_rect(Rect2(b, Vector2(14, 10)), Color("a87a3d"))
	c.draw_rect(Rect2(b, Vector2(14, 10)), Color("6a4a22"), false, 1.5)
	c.draw_line(b + Vector2(1, 5), b + Vector2(13, 5), Color("6a4a22"), 1.5)
	Art.disc(c, o + Vector2(cell * 1.2, cell * 2.8), 3.5, Color("e83a3a") if r.randf() < 0.5 else Color("8fd14f"))

## A sawn tree stump with rings.
func _prop_stump(c: CanvasItem, p: Vector2, s: float) -> void:
	Art.disc(c, p + Vector2(3, 5), s * 1.1, Color(0, 0, 0, 0.3), true)
	Art.disc(c, p, s, Color("6b4423"))
	Art.disc(c, p, s * 0.82, Color("d8b07a"))
	Art.disc(c, p, s * 0.55, Color("c49660"))
	Art.disc(c, p, s * 0.5, Color("d8b07a"))
	Art.disc(c, p, s * 0.22, Color("b5854f"))

func _prop_sign(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p.x - 2, p.y - 8, 4, 28), Color("5a3a1e"))
	c.draw_rect(Rect2(p.x - 14, p.y - 22, 28, 16), Color("c99a5a"))
	c.draw_rect(Rect2(p.x - 14, p.y - 22, 28, 16), Color("6a4a22"), false, 2.0)
	c.draw_rect(Rect2(p.x - 9, p.y - 17, 18, 3), Color("6a4a22"))
	c.draw_rect(Rect2(p.x - 9, p.y - 12, 12, 3), Color("6a4a22"))

## Everything that moves: water, bridges, slopes' arrows, gates, bumpers,
## windmills, the flag, the ball and the aim.
func _draw_dynamic() -> void:
	var c := dyn
	if engine.hole.is_empty():
		return
	var g := _geom()
	var k: float = g.k
	var o: Vector2 = g.o
	var h: Dictionary = engine.hole
	var tt: float = engine.t
	c.draw_set_transform(o, 0.0, Vector2(k, k))
	_draw_ambient(c, tt)
	# Water: two layers drifting apart, a stone kerb round the pond.
	var wt := Art.tex("water")
	for w in h.get("water", []):
		var r := _r(w)
		c.draw_texture_rect_region(wt, r, Rect2(r.position + Vector2(tt * 7.0, tt * 3.0), r.size))
		c.draw_texture_rect_region(wt, r, Rect2(r.position * 0.7 + Vector2(-tt * 5.0, tt * 8.0), r.size * 0.7), Color(1, 1, 1, 0.35))
	var wrim: PackedVector2Array = shore.get("water", PackedVector2Array())
	if wrim.size() > 1:
		c.draw_multiline(wrim, Color("77736a"), 7.0)
		c.draw_multiline(wrim, Color(1, 1, 1, 0.3), 2.0)
	for b in h.get("bridges", []):
		var r := _r(b)
		c.draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0, 0, 0, 0.3))
		c.draw_texture_rect(Art.tex("wood"), r, true)
		var rail := Color("4a3018")
		c.draw_line(r.position + Vector2(3, 0), Vector2(r.position.x + 3, r.end.y), rail, 6.0)
		for y in [r.position.y + 4, r.end.y - 4]:
			Art.disc(c, Vector2(r.position.x + 3, y), 6.0, rail)
	# Slope arrows, painted on the turf and drifting downhill.
	var arrows := PackedVector2Array()
	for s in h.get("slopes", []):
		var r := _r(s)
		var dir := Vector2(s[4], s[5]).normalized()
		var ph := fmod(tt * 0.8, 1.0)
		for i in 4:
			for j in 3:
				var p := r.position + Vector2(r.size.x * (i + 0.5) / 4.0, r.size.y * (j + 0.5) / 3.0) + dir * (ph - 0.5) * 30.0
				var a := p + dir * 12.0
				arrows.append_array([a, a - dir.rotated(0.6) * 14.0, a, a - dir.rotated(-0.6) * 14.0])
	if arrows.size() > 1:
		c.draw_multiline(arrows, Color(1, 1, 1, 0.35), 3.0)
	# Sliding wooden gates.
	for s in h.get("sliders", []):
		var r: Rect2 = MgEngine.slider_rect(s, tt)
		c.draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.3))
		c.draw_texture_rect(Art.tex("wood"), r, true)
		c.draw_rect(r, Color("3a2412"), false, 2.5)
		for x in [r.position.x + 8, r.end.x - 8]:
			c.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color("2b2b30"), 4.0)
	# Bumpers: rubber rings on a steel post.
	for b in h.get("bumpers", []):
		var p := Vector2(b[0], b[1])
		var rad: float = b[2]
		var lit: bool = bump_flash.has(str(b))
		Art.disc(c, p + Vector2(4, 6), rad * 1.2, Color(0, 0, 0, 0.4), true)
		Art.disc(c, p, rad, Color("8c9198"))
		Art.disc(c, p, rad * 0.9, Color("ffd6d6") if lit else Color("c62a3a"))
		Art.disc(c, p, rad * 0.6, Color("fff2f2") if lit else Color("ec4a58"))
		Art.disc(c, p, rad * 0.32, Color("d9dde2"))
		Art.disc(c, p - Vector2(rad, rad) * 0.3, rad * 0.22, Color(1, 1, 1, 0.55))
	# Windmills from above: sails with cloth on a lattice, a shingled cap.
	var sail := Art.tex("sail")
	for m in h.get("mills", []):
		var cpos := Vector2(m[0], m[1])
		var rad: float = m[2]
		var w := rad * 0.26
		for pass_ in 2:
			for b in int(m[4]):
				var a: float = tt * m[3] + TAU * b / m[4]
				var shift := Vector2(6, 9) * k if pass_ == 0 else Vector2.ZERO
				c.draw_set_transform(o + cpos * k + shift, a, Vector2(k, k))
				c.draw_texture_rect(sail, Rect2(0, -w / 2.0, rad, w), false, Color(0, 0, 0, 0.3) if pass_ == 0 else Color.WHITE)
		c.draw_set_transform(o, 0.0, Vector2(k, k))
		Art.disc(c, cpos, 13.0, Color("3a2412"))
		Art.disc(c, cpos, 9.0, Color("7a4a26"))
		Art.disc(c, cpos - Vector2(2, 2), 3.5, Color("d8c8a8"))
	# The flag.
	var cp: Vector2 = engine.cup()
	if not engine.holed:
		var top := cp + Vector2(0, -70)
		c.draw_line(cp, cp + Vector2(34, -18), Color(0, 0, 0, 0.3), 3.0)
		c.draw_line(cp, top, Color("e8e8e8"), 3.0)
		var wave := sin(tt * 4.0) * 4.0
		var flag := PackedVector2Array([top, top + Vector2(36, 10 + wave), top + Vector2(0, 22)])
		c.draw_colored_polygon(flag, Color("15101c") if skin == "voodoo" else Color("e8333f"))
		if skin == "voodoo":   # Skull mode: a small skull on a black flag
			var sk := top + Vector2(12, 10 + wave * 0.3)
			Art.disc(c, sk, 6.0, Color.WHITE)
			c.draw_rect(Rect2(sk + Vector2(-3, 3), Vector2(6, 5)), Color.WHITE)
			for e in [-2.4, 2.4]:
				Art.disc(c, sk + Vector2(e, 0.5), 1.7, Color("15101c"))
		c.draw_polyline(PackedVector2Array([top, top + Vector2(36, 10 + wave), top + Vector2(0, 22)]), Color("8a1520"), 1.5)
	# Trail, ball, aim.
	var col: Color = BALL_COLORS[cur]
	for i in trail.size():
		Art.disc(c, trail[i], MgEngine.BALL_R * 0.55, Color(1, 1, 1, 0.05 + 0.3 * i / trail.size()))
	var bp: Vector2 = engine.ball
	var r_ := MgEngine.BALL_R
	if engine.holed and sink_t > 0.0:
		# the ball drops in: it shrinks into the cup's centre and darkens
		var u := sink_t / 0.3
		var sp: Vector2 = engine.cup().lerp(bp, u * 0.5)
		Art.disc(c, sp, r_ * (0.35 + 0.65 * u), Color(1, 1, 1, 0.35 + 0.65 * u))
	if not engine.holed:
		Art.disc(c, bp + Vector2(3, 4), r_ * 1.4, Color(0, 0, 0, 0.45), true)
		if players > 1:
			Art.disc(c, bp, r_ + 3.0, col)
		var ball_col := _ball_color()
		Art.disc(c, bp, r_, Color("c9ced6") * ball_col)
		Art.disc(c, bp - Vector2(0.8, 0.8), r_ * 0.85, ball_col)
		Art.disc(c, bp - Vector2(3, 3), r_ * 0.3, Color(1, 1, 1, 1))
	if pulling and phase == "aim":
		var pull := (pull_from - pull_to) / k
		var power := clampf(pull.length() * k / PULL_FULL, 0.0, 1.0)
		if power > 0.02:
			var dir := pull.normalized()
			var reach := 40.0 + power * 260.0
			var steps := int(reach / 14.0)
			var pc := Color.WHITE.lerp(Color("ff3030"), power)
			# The line follows the first bank off a wall (owner 2026-11-30: where to aim wasn't clear).
			var path := _aim_path(bp + dir * 18.0, dir, reach)
			var dots := 0
			for seg_i in path.size() - 1:
				var a0: Vector2 = path[seg_i]
				var a1: Vector2 = path[seg_i + 1]
				var n_ := int(a0.distance_to(a1) / 14.0)
				for i in n_ + 1:
					var f := float(dots) / maxf(1.0, steps)
					Art.disc(c, a0.lerp(a1, float(i) / maxf(1.0, n_)), 3.5 * (1.0 - 0.5 * minf(f, 1.0)), Color(pc, maxf(0.25, 1.0 - 0.6 * f)))
					dots += 1
			var mr := Rect2(bp + Vector2(24, -40), Vector2(10, 80))
			c.draw_rect(mr.grow(2), Color(0, 0, 0, 0.5))
			c.draw_rect(Rect2(Vector2(mr.position.x, mr.end.y - mr.size.y * power), Vector2(mr.size.x, mr.size.y * power)), pc)
	_draw_fx(c)
	c.draw_set_transform(Vector2.ZERO)
	if not pulling and phase == "aim" and engine.strokes == 0 and pos_in_course == 0 and cur == 0:
		var sp: Vector2 = o + bp * k
		c.draw_string(ThemeDB.fallback_font, sp + Vector2(-160, 50 * k), tr("Pull back and let go"), HORIZONTAL_ALIGNMENT_CENTER, 320, 20, Color.WHITE)
	if banner_t > 0.0:
		var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - banner_age / 0.18) * sin(minf(banner_age / 0.18, 1.0) * PI)
		var fade := clampf(banner_t / 0.25, 0.0, 1.0)
		var bc: Color = col.lerp(Color.WHITE, 0.3)
		bc.a = fade
		HomeKit.glow_text(c, Vector2(c.size.x / 2.0, c.size.y * 0.42), banner, int(clampf(c.size.x / 15.0, 24, 44) * pop), bc)


# ---------- effects (look pass 2026-12-14) ----------
# Cheap on phones: every particle is one textured rect (Art.disc), capped at FX_MAX; rings are a few
# arcs at most. Reduce motion (Settings) keeps the sounds and the banner, drops the particles.

const FX_MAX := 90

func _fx_on() -> bool:
	var st = get_node_or_null("/root/Settings")
	return not (st != null and "reduce_motion" in st and bool(st.get("reduce_motion")))

func _burst(p: Vector2, n: int, col: Color, speed: float, size: float) -> void:
	if not _fx_on():
		return
	for i in n:
		if fx.size() >= FX_MAX:
			fx.pop_front()
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * speed * randf_range(0.4, 1.0)
		var life := randf_range(0.25, 0.5)
		fx.append({"p": p, "v": v, "life": life, "max": life, "col": col, "size": size * randf_range(0.7, 1.3)})

## Confetti over the cup: many colours, slower, longer, drifting down the screen a little.
func _confetti(p: Vector2, n: int) -> void:
	if not _fx_on():
		return
	var cols := [Color("ff4f6d"), Color("ffd93a"), Color("4fc3f7"), Color("7dff3a"), Color("ff7ab0"), Color.WHITE]
	for i in n:
		if fx.size() >= FX_MAX:
			fx.pop_front()
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * randf_range(60.0, 220.0) + Vector2(0, -60)
		var life := randf_range(0.7, 1.2)
		fx.append({"p": p, "v": v, "life": life, "max": life, "col": cols[i % cols.size()], "size": randf_range(3.0, 5.0), "fall": true})

func _ring(p: Vector2, r: float, col: Color, life: float) -> void:
	if not _fx_on() or rings.size() > 6:
		return
	rings.append({"p": p, "t": life, "max": life, "col": col, "r": r})

func _step_fx(delta: float) -> void:
	var i := 0
	while i < fx.size():
		var f: Dictionary = fx[i]
		f.life -= delta
		if f.life <= 0.0:
			fx.remove_at(i)
			continue
		f.p += f.v * delta
		f.v *= 1.0 - minf(1.0, delta * (2.5 if f.has("fall") else 5.0))
		if f.has("fall"):
			f.v.y += 160.0 * delta
		i += 1
	i = 0
	while i < rings.size():
		rings[i].t -= delta
		if rings[i].t <= 0.0:
			rings.remove_at(i)
		else:
			i += 1

func _draw_fx(c: CanvasItem) -> void:
	for f in fx:
		var u: float = f.life / f.max
		var col: Color = f.col
		col.a = u
		Art.disc(c, f.p, f.size * (0.6 + 0.4 * u), col)
	for rg in rings:
		var u: float = 1.0 - rg.t / rg.max
		var col: Color = rg.col
		col.a = 1.0 - u
		c.draw_arc(rg.p, rg.r + u * 34.0, 0.0, TAU, 28, col, 3.0 * (1.0 - u) + 1.0)

## Life round the course (world units, in the dynamic layer): ducks paddling, fountain spray,
## butterflies by day, drifting petals, now and then a bird's shadow sliding over.
func _draw_ambient(c: CanvasItem, tt: float) -> void:
	if scenery.is_empty():
		return
	var night := skin == "voodoo"
	for pd in scenery.get("ponds", []):
		var p: Vector2 = pd[0]
		var rr: Vector2 = pd[1]
		for d in 2:
			var a := tt * (0.18 + d * 0.07) + d * 2.6
			var q := p + Vector2(cos(a) * rr.x * 0.5, sin(a) * rr.y * 0.45)
			var head := Vector2(-sin(a), cos(a)) * 7.0
			Art.disc(c, q - head * 1.6, 5.0, Color(1, 1, 1, 0.25), true)   # wake
			Art.disc(c, q, 7.0, Color("f4f1ea") if d == 0 else Color("8a6a46"))
			Art.disc(c, q + head, 4.0, Color("2d8a4a") if d == 1 else Color("f4f1ea"))
			Art.disc(c, q + head * 1.6, 2.0, Color("ffae2b"))
	for fn in scenery.get("fountains", []):
		var p: Vector2 = fn[0]
		var s: float = fn[1]
		var pulse := 0.5 + 0.5 * sin(tt * 3.0)
		Art.disc(c, p, s * (0.42 + 0.06 * pulse), Color(1, 1, 1, 0.22), true)
		var drops := PackedVector2Array()
		for i in 10:
			var a := TAU * i / 10.0 + tt * 0.6
			var u := fmod(tt * 1.4 + i * 0.37, 1.0)
			var q := p + Vector2(cos(a), sin(a)) * s * (0.2 + 0.5 * u)
			drops.append_array([q, q + Vector2(cos(a), sin(a)) * 3.0])
		c.draw_multiline(drops, Color(0.85, 0.95, 1.0, 0.8), 2.0)
	var spots: Array = scenery.get("spots", [])
	if not spots.is_empty() and not night:
		for i in mini(4, spots.size()):
			var home_: Vector2 = spots[(i * 7) % spots.size()]
			var q := home_ + Vector2(sin(tt * 0.7 + i * 1.7) * 40.0, cos(tt * 0.5 + i * 2.3) * 26.0)
			var flap := absf(sin(tt * 14.0 + i))
			var col: Color = [Color("ffd93a"), Color("ff9ec4"), Color("8fd0f2"), Color("ffffff")][i]
			Art.disc(c, q + Vector2(-4.0 * flap - 1.0, 0), 3.5 * (0.4 + 0.6 * flap), col)
			Art.disc(c, q + Vector2(4.0 * flap + 1.0, 0), 3.5 * (0.4 + 0.6 * flap), col)
			Art.disc(c, q, 1.3, Color("2a1e14"))
	# petals (day) drifting across on the breeze: one batched multiline
	if not night:
		var view := _view_rect()
		var pet := PackedVector2Array()
		for i in 12:
			var x := view.position.x + fposmod(i * 97.0 + tt * (22.0 + i % 3 * 8.0), view.size.x)
			var y := view.position.y + fposmod(i * 211.0 + tt * 9.0 + sin(tt + i) * 20.0, view.size.y)
			var q := Vector2(x, y)
			if not Geometry2D.is_point_in_polygon(q, engine.poly):
				pet.append_array([q, q + Vector2(3, 1.5)])
		if pet.size() > 1:
			c.draw_multiline(pet, Color(1, 0.85, 0.92, 0.7), 2.5)
	# a bird's shadow crossing every ~16 s
	var cyc := fmod(tt, 16.0)
	if cyc < 4.0:
		var view := _view_rect()
		var u := cyc / 4.0
		var q := Vector2(lerpf(view.position.x - 60.0, view.end.x + 60.0, u), view.position.y + view.size.y * (0.25 + 0.5 * fmod(floor(tt / 16.0) * 0.37, 1.0)))
		var wing := sin(tt * 8.0) * 6.0
		Art.disc(c, q, 7.0, Color(0, 0, 0, 0.16), true)
		Art.disc(c, q + Vector2(-12, wing * 0.4), 7.0, Color(0, 0, 0, 0.12), true)
		Art.disc(c, q + Vector2(12, wing * 0.4), 7.0, Color(0, 0, 0, 0.12), true)

## Skull Mode (night): lamps and lanterns glow, fireflies drift, the cup shines. Additive, untinted.
func _draw_glow() -> void:
	if engine.hole.is_empty():
		return
	var c := glow
	var g := _geom()
	var k: float = g.k
	c.draw_set_transform(g.o, 0.0, Vector2(k, k))
	var tt: float = engine.t
	for i in scenery.get("lamps", []).size():
		var p: Vector2 = scenery.lamps[i]
		var fl := 0.85 + 0.15 * sin(tt * 5.0 + i * 1.3)
		Art.disc(c, p, 46.0 * fl, Color(1.0, 0.75, 0.35, 0.22), true)
		Art.disc(c, p, 12.0, Color(1.0, 0.9, 0.6, 0.6), true)
	for fn in scenery.get("fountains", []):
		Art.disc(c, fn[0], float(fn[1]) * 0.9, Color(0.3, 0.6, 1.0, 0.18), true)
	var cp: Vector2 = engine.cup()
	Art.disc(c, cp, 40.0 + 6.0 * sin(tt * 2.0), Color(0.5, 1.0, 0.5, 0.16), true)
	var spots: Array = scenery.get("spots", [])
	for i in mini(10, spots.size()):
		var home_: Vector2 = spots[(i * 5) % spots.size()]
		var q := home_ + Vector2(sin(tt * 0.6 + i * 2.1) * 50.0, cos(tt * 0.45 + i * 1.3) * 36.0)
		var blink := maxf(0.0, sin(tt * 2.2 + i * 1.9))
		Art.disc(c, q, 10.0, Color(0.75, 1.0, 0.35, 0.35 * blink), true)
		Art.disc(c, q, 2.2, Color(0.9, 1.0, 0.6, 0.9 * blink))
	c.draw_set_transform(Vector2.ZERO)

## The aim line: straight from the ball, bent once off the first wall or block it meets.
func _aim_path(from: Vector2, dir: Vector2, reach: float) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	var best := reach
	var hit_n := Vector2.ZERO
	var r := MgEngine.BALL_R
	for sg in engine.segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var nn := (b - a).orthogonal().normalized()
		if nn.dot(dir) > 0.0:
			nn = -nn
		# Offset the wall by the ball's radius toward the ball, then intersect the ray.
		var hit = Geometry2D.segment_intersects_segment(from, from + dir * reach, a + nn * r, b + nn * r)
		if hit != null and from.distance_to(hit) < best:
			best = from.distance_to(hit)
			hit_n = nn
	var p := from + dir * best
	out.append(p)
	if hit_n != Vector2.ZERO and best < reach:
		out.append(p + dir.bounce(hit_n) * (reach - best) * MgEngine.BOUNCE)
	return out

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var k := minf(s.y / 170.0, 1.4)
	var o := s / 2.0
	var green := PackedVector2Array([o + Vector2(-170, 40) * k, o + Vector2(-60, -30) * k, o + Vector2(170, -30) * k, o + Vector2(80, 60) * k])
	c.draw_colored_polygon(green, Color(0.02, 0.09, 0.06))
	HomeKit.glow_polyline(c, green, GREEN, 2.0, true)
	var hub := o + Vector2(-20, -60) * k
	for b in 4:
		var a := 0.3 + TAU * b / 4.0
		HomeKit.glow_line(c, hub, hub + Vector2(cos(a), sin(a)) * 46 * k, MILL, 2.5)
	HomeKit.glow_circle(c, hub, 8 * k, MILL, 2.0, 0.4)
	var cup := o + Vector2(95, 5) * k
	c.draw_circle(cup, 12 * k, Color.BLACK)
	HomeKit.glow_circle(c, cup, 12 * k, HomeKit.WHITE, 1.5)
	c.draw_line(cup, cup + Vector2(0, -75) * k, HomeKit.WHITE, 2.0)
	var flag := PackedVector2Array([cup + Vector2(0, -75) * k, cup + Vector2(34, -64) * k, cup + Vector2(0, -52) * k])
	HomeKit.glow_polyline(c, flag, BUMPER, 1.6, true)
	for i in 5:
		c.draw_circle(o + Vector2(-110 + i * 30, 30 - i * 5) * k, (2.0 + i * 0.6) * k, Color(BALL_COLORS[0], 0.15 + i * 0.12))
	c.draw_circle(o + Vector2(45, 6) * k, 9 * k, HomeKit.WHITE)
	HomeKit.glow_circle(c, o + Vector2(45, 6) * k, 9 * k, BALL_COLORS[0], 2.0)

# ---------- pause / save ----------

func _on_pause() -> void:
	pulling = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## The whole round: course, players, every score, and where the ball lies.
func _save_game() -> void:
	if not started or phase == "over":
		return
	if phase == "holed":   # left while the ball drops: the hole counts (it could be played again until 2026-12-24)
		_finish_hole_for_player()
		if not started:
			return
	var hole_pos := pos_in_course
	var who := cur
	var ball: Vector2 = engine.ball if not engine.moving else engine.last_shot
	var strokes: int = engine.strokes
	if phase == "card":
		# Between holes: the next one, from its tee.
		hole_pos = mini(hole_pos + 1, _holes().size() - 1)
		who = 0
		var tee: Array = MgEngine.HOLES[_holes()[hole_pos]].tee
		ball = Vector2(tee[0], tee[1])
		strokes = 0
	SaveUtil.write(SAVE_PATH, {"course": course, "players": players, "scores": scores, "pos": hole_pos, "cur": who,
		"ball": [ball.x, ball.y], "strokes": strokes,
		"helped": helped, "helped_hole": helped_hole})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var c := clampi(int(d.get("course", 0)), 0, COURSE_NAMES.size() - 1)
	return tr(COURSE_NAMES[c]) + " · " + tr("Hole %d") % (int(MgEngine.COURSES[c][0]) + int(d.get("pos", 0)) + 1)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not d.has("scores"):
		_new_game(1)
		return
	course = clampi(int(d.course), 0, COURSE_NAMES.size() - 1)
	players = clampi(int(d.players), 1, 4)
	scores = []
	for row in d.scores:
		var r: Array = []
		for v in row:
			r.append(int(v))
		scores.append(r)
	pos_in_course = clampi(int(d.pos), 0, _holes().size() - 1)
	round_recorded = false
	helped = bool(d.get("helped", false))
	helped_hole = int(d.get("helped_hole", -1))
	mulligan = {}
	started = true
	card.visible = false
	_start_hole_for(clampi(int(d.cur), 0, players - 1))
	engine.place(Vector2(float(d.ball[0]), float(d.ball[1])))
	engine.strokes = int(d.get("strokes", 0))
	_update_hud()

# ---------- skins ----------

var skin := "classic"

## Classic: a sunny course. Voodoo: the same course by moonlight, its lamps, lanterns and
## fireflies glowing (the glow layer is outside the night tint).
func _set_skin(name_: String) -> void:
	skin = name_
	if field:
		var night := Color(0.5, 0.58, 0.95) if skin == "voodoo" else Color.WHITE
		static_layer.modulate = night
		dyn.modulate = night
		glow.visible = skin == "voodoo"
		curtain.color = Color("060a1c") if skin == "voodoo" else Color("0b1f10")

func _current_skin() -> String:
	return skin

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if what == "play":
		m.play(style, self, index, fade)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## ↩ help (solo): the last putt never happened.
func _help_mulligan() -> bool:
	if not started or players != 1 or phase != "aim" or mulligan.is_empty() or int(mulligan.hole) != pos_in_course:
		return false
	engine.ball = mulligan.ball
	engine.strokes = int(mulligan.strokes)
	mulligan = {}
	helped = true
	helped_hole = pos_in_course
	trail.clear()
	_update_hud()
	dyn.queue_redraw()
	_save_game()
	return true

# ---------- looks ----------

func _ball_color() -> Color:
	return BALLS[ball_set][1] if players == 1 and HomeKit.full_access() else Color.WHITE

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
	dyn.queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game.bind(1))

func review_over() -> void:
	for i in scores[0].size():
		scores[0][i] = 3
	pos_in_course = _holes().size() - 1
	_show_card(true)

func review_card_four() -> void:
	_new_game(4)
	pos_in_course = _holes().size() - 1
	for p in 4:
		for i in scores[p].size():
			scores[p][i] = 2 + p
	_show_card(true)

extends Control

const IntroFilm = preload("res://scripts/games/ball_run/intro_film.gd")

## Ball Run: roll a glowing ball along an endless 3D neon road through a megacity
## at night; steer, tap to jump, dodge saws and lasers, grab boosts, shields and
## gems; spend the gems in the Shop on new balls. Own design (2026-11-30), reworked
## 2026-12-02 from the owner's brief (3D road with loops and twists, power-ups and
## hazards, Shop, cyberpunk city, rolling skull in Skull Mode).
## Landing: the owner's key art (games/ball_run/landing.jpg, title painted in).
## (Was menu style S8 Diagonal Split -- "landing": "split", "landing_style": MenuStyles.)
## Progress (coins, balls) follows the account (scripts/common/cloud_save.gd, STANDARDS §18).

const BrEngine = preload("res://scripts/games/ball_run/ball_run_engine.gd")
const World = preload("res://scripts/games/ball_run/ball_run_world.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const MenuStyles = preload("res://scripts/games/ball_run/menu_styles.gd")
const HomeKit = preload("res://scripts/games/ball_run/home_kit.gd")
const SoundLib = preload("res://scripts/games/ball_run/sound_lib.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # APK-side: load() guarded, older apps stay local
const HELP := preload("res://scripts/games/ball_run/ball_run_help.gd")
const PROGRESS_PATH := "user://ball_run_progress.json"
const ART := "res://games/ball_run/landing.jpg"
const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const TEAL := Color("2bf0ff")
const MAGENTA := Color("ff2bd6")
const GATE_SHAPES := ["●", "▲", "■"]

## Shop balls: core colour, glow colour. The first is free. "rainbow" shifts hue;
## "pattern" = a special ball drawn by the world's BALL_SHADER ("skull" = the 3D skull).
## [2026-12-02] Owner's prices: 2500 🪙 each colour ball, 5000 🪙 each special ball.
## (Were 40 / 60 / 80 / 100 / 140 / 180 / 250 / 400; balls already bought stay owned: ids unchanged.)
const BALL_PRICE := 2500
const SPECIAL_PRICE := 5000
const FX_PRICE := 2500
const BALLS := [
	{"id": "volt", "name": "Volt", "cost": 0, "a": Color("0a4dff"), "b": Color("7ff6ff")},
	{"id": "pulse", "name": "Magenta Pulse", "cost": BALL_PRICE, "a": Color("5a0a6e"), "b": Color("ff4fe0")},
	{"id": "solar", "name": "Solar Flare", "cost": BALL_PRICE, "a": Color("7a2400"), "b": Color("ffb43c")},
	{"id": "toxic", "name": "Toxic", "cost": BALL_PRICE, "a": Color("0c4a12"), "b": Color("6dff5a")},
	{"id": "ice", "name": "Ice Prism", "cost": BALL_PRICE, "a": Color("9fdcff"), "b": Color("ffffff")},
	{"id": "uv", "name": "Ultraviolet", "cost": BALL_PRICE, "a": Color("1c0560"), "b": Color("a77bff")},
	{"id": "blood", "name": "Blood Moon", "cost": BALL_PRICE, "a": Color("3a0006"), "b": Color("ff3045")},
	{"id": "gold", "name": "Gold Rush", "cost": BALL_PRICE, "a": Color("6b4300"), "b": Color("ffe066")},
	{"id": "prism", "name": "Prism", "cost": SPECIAL_PRICE, "a": Color("ffffff"), "b": Color("ffffff"), "rainbow": true},
	{"id": "skull", "name": "Skull Ball", "cost": SPECIAL_PRICE, "a": Color("e0d8c0"), "b": Color("4dff6a"), "pattern": "skull"},
	{"id": "soccer", "name": "Soccer Ball", "cost": SPECIAL_PRICE, "a": Color("f2f2f2"), "b": Color("ffffff"), "pattern": "soccer"},
	{"id": "smiley", "name": "Smiley", "cost": SPECIAL_PRICE, "a": Color("ffd21a"), "b": Color("ffb000"), "pattern": "smiley"},
	{"id": "eye", "name": "Eyeball", "cost": SPECIAL_PRICE, "a": Color("f6f2ea"), "b": Color("2bb3ff"), "pattern": "eye"},
	{"id": "disco", "name": "Disco Ball", "cost": SPECIAL_PRICE, "a": Color("8a8f9a"), "b": Color("ff6bf0"), "pattern": "disco"},
	{"id": "eight", "name": "Eight Ball", "cost": SPECIAL_PRICE, "a": Color("050505"), "b": Color("7ff6ff"), "pattern": "eight"},
]
## Shop effects on the ball (one at a time; the first is "none", free).
const EFFECTS := [
	{"id": "", "name": "No effect", "cost": 0, "c": Color(1, 1, 1, 0.4)},
	{"id": "fire", "name": "Fire Tail", "cost": FX_PRICE, "c": Color("ff7a1a")},
	{"id": "rainbow", "name": "Rainbow Sparkles", "cost": FX_PRICE, "c": Color("ff4fe0"), "rainbow": true},
	{"id": "stars", "name": "Star Dust", "cost": FX_PRICE, "c": Color("ffe066")},
	{"id": "frost", "name": "Frost Trail", "cost": FX_PRICE, "c": Color("bfe8ff")},
	{"id": "plasma", "name": "Plasma Sparks", "cost": FX_PRICE, "c": Color("b84dff")},
	{"id": "comet", "name": "Comet Tail", "cost": FX_PRICE, "c": Color("7ff6ff"), "rainbow": true},
]

var info = null
var home
var engine
var world
var cloud: Node = null
var started := false
var diff := 1
var skin := "classic"
var clock := 0.0
var dragging := false
var drag_from_x := 0.0
var drag_ball_x := 0.0
var press_pos := Vector2.ZERO
var press_t := 0.0
var flash := 0.0
var flash_col := Color.WHITE
var shake := 0.0
var popup := ""
var popup_t := 0.0
var shield := false           # the 🛡 help: forgives one crash or fall
const LIVES := 3              # owner 2026-12-09: respawn on the spot, 3 lives a run
var lives := LIVES
var progress := {}            # wallet, earned, ball, owned
var last_reward := 0
var drops: Array = []         # rain: [Vector2 pos, float speed, float len]
var bats: Array = []          # Skull Mode: [Vector2 pos, Vector2 vel, float phase]

var field: Control
var view_box: SubViewportContainer
var score_label: Label
var coin_label: Label
var end_dialog: Control
var continue_btn: Button
var again_btn: Button
var help_btn: Button
var shop_note: Label
var saved := false            # the Shield help saved this run: records count up to there
var clean_dist := 0
var clean_score := 0
var run_coins := 0            # coins this run has paid so far
var resumed := false          # this run carried on from a checkpoint (Games played counts once)
var gems_paid := 0            # gems already paid into the wallet this run (a checkpoint keeps the count)
# First-meeting tips (owner 2026-12-12: "do you just avoid the ball? or jump the red?"):
# the first TIP_TIMES times each kind of hazard comes up, a line says what to do.
const TIP_TIMES := 2
const TIPS_FOR := {
	"block": "Blocks: go round or jump",
	"saw": "Saw: dodge the spinning blade",
	"laser": "Laser: jump over it",
	"slow": "Speed trap: go round",
	"gate": "Gate: roll over its orb first",
	"gap": "Gap: tap to jump",
}
var tips_shown := {}          # kind -> times shown (this session)
var tips_ids := {}            # object ids already announced
# Testing panel (owner 2026-12-12: "give me an F9 function to enable god mode / dev options"):
# F9, or 5 quick taps on the distance at the top. Any use marks the run DEV: no records,
# stats or coins from it.
const DEV_PIECES := ["loop", "loop2", "twist", "twist2", "cork", "helix", "bend", "sbend", "gap", "jump", "hill", "curve"]
var dev_panel: Control
var dev_god_btn: Button
var dev_speed_btn: Button
var dev_speed := 1.0
var dev_taps := 0
var dev_tap_t := 0.0

func _ready() -> void:
	preload("res://scripts/games/ball_run/ball_run_i18n.gd").install(self)
	IntroFilm.maybe_play(self, "ball_run", "res://games/ball_run/intro.ogv")   # owner 2026-12-10: opened from the hub only
	Orientation.lock_portrait()
	engine = BrEngine.new()
	engine.reset(1, diff)
	_load_progress()
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("ball_run", PROGRESS_PATH, _progress_score, _load_progress)
		add_child(cloud)
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := ColorRect.new()
	bg.color = Color("05060f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	view_box = SubViewportContainer.new()
	view_box.stretch = true
	view_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view_box)
	view_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	view_box.add_child(vp)
	world = World.new()
	vp.add_child(world)
	world.setup(engine)
	# MSAA loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52: every 3D game died
	# ~2 s into play; off = no crash, checked on the phone 2026-12-13), so those phones go without it (fit_view).
	world.fit_view(vp, vp.size)
	vp.size_changed.connect(func() -> void: world.fit_view(vp, vp.size))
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
	help_btn = Button.new()   # 🛡 the one help
	help_btn.custom_minimum_size = Vector2(84, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(_on_help)
	_bare(help_btn, Color.WHITE)
	bar.add_child(help_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", TEAL)
	score_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	score_label.add_theme_constant_override("outline_size", 6)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.mouse_filter = Control.MOUSE_FILTER_STOP   # 5 quick taps open the testing panel
	score_label.gui_input.connect(_on_score_input)
	bar.add_child(score_label)
	coin_label = Label.new()
	coin_label.add_theme_font_size_override("font_size", 28)
	coin_label.add_theme_color_override("font_color", HomeKit.GOLD)
	coin_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	coin_label.add_theme_constant_override("outline_size", 6)
	coin_label.custom_minimum_size = Vector2(76, 0)
	coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(coin_label)

	end_dialog = UI.build_dialog("", [
		# Owner 2026-12-12: "checkpoints to continue where you die". Text and visibility set at the end of a run.
		{"text": "▶", "action": _continue_run},
		{"text": tr("Run again"), "action": _new_run},
		{"text": tr("🛒 Shop"), "action": _open_shop},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	for b in (end_dialog.get_meta("message_label") as Control).get_parent().get_children():
		if b is Button:
			if continue_btn == null:
				continue_btn = b
			elif again_btn == null:
				again_btn = b
			else:
				_bare(b, Color.WHITE)   # §19f: one box, the main step

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# [2026-12-02] Owner's key art as the Landing picture (title painted in at the top).
		"art": ART,
		"art_title": [0.04, 0.155],
		# Owner 2026-12-04: "ugly menu" -- a small side column like Ball Drop's, so the key art shows.
		"compact": true,
		"title": HELP.TITLE,
		"art_only_title": true,   # the painted title is the title, in every window
		"title_colors": [TEAL, Color("7a6bff"), MAGENTA],
		"landing_colors": [Color("05060f"), Color("0b1630")],
		"menu_color": TEAL,
		"help": HELP,
		"info": info,
		"play_look": "neon", "play_color": Color("ff3fb4"),  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"subtitle": "Neon roads from the megacity to the beach, the peaks and space. How far can you go?",
		# "logo": _draw_home_logo,  # [2026-12-02] off: the key art is the hero picture now
		# [2026-12-02] Owner: one Play button; the speed starts slow and keeps rising.
		# "modes": [
		# 	{"text": "▶  " + tr("Easy"), "sub": "Slower start", "action": _start.bind(0)},
		# 	{"text": "▶  " + tr("Normal"), "action": _start.bind(1)},
		# 	{"text": "▶  " + tr("Hard"), "sub": "Faster and busier", "action": _start.bind(2)},
		# ],
		# "more": [["🛒 Shop", HomeKit.GOLD, _open_shop]],
		"modes": [
			{"text": "▶  " + tr("Play"), "action": _start.bind(1)},
		],
		# The Shop right under Play (a card: opens the screen, starts nothing).
		"play": [
			{"text": "🛒 " + tr("Shop"), "sub": "Balls and ball effects", "action": _open_shop, "card": true},
		],
		"restart": _new_run,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"records": true,
		# One help (money model, owner 2026-12-23). Until 2026-12-24 there was a second one: 🧲 Magnet, every gem near you for 15 seconds.
		"daily_helps": true,
		"helps": [{"text": "🛡 Shield", "how": "Your next crash or fall is forgiven once: the ball hops back onto the road. If it saves you, the metres and points from before it are the ones that count for your records.", "action": _help_shield}],
		"board": "Best distance",
	})
	add_child(home)
	home.resized.connect(_fit_art)
	_fit_art.call_deferred()
	for b in home.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("←"):   # its box covered the painted title
			_bare(b, Color.WHITE)
	home.track_help_button(help_btn, "🛡")
	if info:
		add_child(info)
	_build_dev_panel()
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)
	_update()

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
		if tex == null or tex.resource_path != ART:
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
		_hub_under_title(0.0 if left > 0.0 else 0.155 * ts.y * k)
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

## A button as bare text (§19f), readable over the city.
func _bare(b: Button, col: Color, line := false) -> void:
	HomeKit.bare_button(b, col, line)
	for key in ["font_color", "font_focus_color", "font_hover_color"]:
		b.add_theme_color_override(key, col)
	b.add_theme_color_override("font_disabled_color", Color(0.75, 0.75, 0.8, 0.5))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 7)

# ---------- flow ----------

func _start(d: int) -> void:
	diff = d
	_new_run()

func _new_run() -> void:
	engine.reset(0, diff)
	if dev_speed != 1.0:
		engine.cheated = true   # the testing panel's game speed is still on
	# world.snap_camera()
	world.reset_road()
	resumed = false
	gems_paid = 0
	run_coins = 0
	saved = false
	started = true
	shield = false
	lives = LIVES
	last_reward = 0
	popup = ""
	tips_ids.clear()
	end_dialog.visible = false
	# [Dec-2026 audit] STANDARDS §6b: one endless run is one try; runs without a new best are
	# counted, so a new best after a long dry spell gets the big show.
	if info and info.has_method("level_start"):
		info.level_start("run")
	_update()

## After the last life: roll on from the last checkpoint, with 3 fresh lives and that
## checkpoint's distance and score (gems already paid stay paid).
func _continue_run() -> void:
	if engine.checkpoint.is_empty():
		_new_run()
		return
	gems_paid = engine.gems
	var dev_run: bool = engine.cheated or dev_speed != 1.0
	engine.resume(engine.checkpoint)
	engine.cheated = engine.cheated or dev_run
	gems_paid = mini(gems_paid, engine.gems)
	world.reset_road()
	resumed = true
	started = true
	shield = false
	lives = LIVES
	last_reward = 0
	end_dialog.visible = false
	_pop(tr("Checkpoint %d m") % int(engine.dist))
	_update()

func _on_help() -> void:
	home.try_help(_help_shield)

## False = nothing spent (no run on, or one is up already).
func _help_shield() -> bool:
	if not started or engine.over or shield:
		return false
	shield = true
	_pop(tr("🛡 Shield ready"))
	return true

func _update() -> void:
	score_label.text = "%d m" % int(engine.dist) + ("  DEV" if engine.cheated else "")
	# coin_label.text = "%d 🪙" % (int(progress.get("wallet", 0)) + (engine.gems if started else 0))
	coin_label.text = "%d 🪙" % (int(progress.get("wallet", 0)) + (maxi(0, engine.gems - gems_paid) if started else 0))

## Glowing words with a dark rim: they must read against a bright sky too (the beach, the snow).
func _bright_text(center: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(center.x - w / 2.0, center.y - font.get_height(font_size) / 2.0 + font.get_ascent(font_size))
	field.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(7, int(font_size / 3.5)), Color(0, 0, 0, 0.75 * color.a))
	HomeKit.glow_text(field, center, text, font_size, color)

func _pop(t: String) -> void:
	popup = t
	popup_t = 1.0

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	clock += dt
	flash = maxf(0.0, flash - dt * 2.0)
	shake = maxf(0.0, shake - dt * 3.0)
	popup_t = maxf(0.0, popup_t - dt)
	if started and not engine.over:
		var k := 0.0
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			k -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			k += 1.0
		if k != 0.0:
			engine.steer(engine.x + k * dt * 2.4)
		# for e in engine.step(dt):
		for e in engine.step(dt * dev_speed):
			_on_event(e)
		_tick_tips()
		if engine.over:
			_on_over()
		_update()
	world.tick(dt)
	_tick_weather(dt)
	field.queue_redraw()

## The ball crashed or fell: the Shield, a life, or the end of the run.
func _on_over() -> void:
	if shield:
		shield = false
		if not saved:   # records count up to here (no help may raise a ranked result)
			saved = true
			clean_dist = int(engine.dist)
			clean_score = engine.score()
		engine.revive()
		world.snap_camera()
		_lib("reward/powerup")
		_flash(Color(0.4, 0.8, 1.0), 0.6)
		_pop(tr("🛡 Saved!"))
	elif lives > 1:
		# Respawn right where it went wrong (owner 2026-12-09: "not progressing").
		lives -= 1
		engine.revive()
		world.snap_camera()
		shake = 0.8
		_lib("impact/soft_heavy")
		_flash(Color(1, 0.3, 0.2), 0.5)
		_pop(tr("❤ Lives left: %d") % lives)
	else:
		_game_over()

func _on_event(e: String) -> void:
	world.burst(e)
	match e:
		"zone":
			_lib("reward/powerup", -6.0)
			# _pop(tr(engine.zone_name()))
			_pop(tr("Level %d") % engine.level() + " · " + tr(engine.zone_name()))
			popup_t = 2.0
		"checkpoint":
			if is_zero_approx(fmod(float(engine.checkpoint.dist), BrEngine.ZONE_LEN)):
				return   # a level starts here: its own line is already up
			_lib("reward/powerup", -4.0)
			_flash(Color(0.3, 1.0, 0.5), 0.3)
			_pop(tr("Checkpoint %d m") % int(engine.checkpoint.dist))
		"gem":
			_lib("reward/coin_short", -6.0)
		"orb":
			_lib("scifi/force_field", -6.0)
			_pop(tr("Colour %s") % GATE_SHAPES[engine.color])
		"gate":
			_lib("scifi/force_field")
			_flash(World.GATE_COLORS[engine.color], 0.35)
		"boost":
			_lib("scifi/laser_large", -4.0)
			_flash(TEAL, 0.3)
			_pop(tr("⚡ Boost!"))
		"slow":
			_lib("scifi/slime")
			# _flash(Color(1, 0.1, 0.2), 0.35)
			_flash(World.SLOW_COL, 0.35)   # speed traps are lime now, not red
			_pop(tr("Speed trap!"))
		"shield":
			_lib("reward/powerup")
			_pop(tr("🛡 Shield"))
		"magnet":
			_lib("reward/powerup")
			_pop(tr("🧲 Magnet"))
		"hurt":
			_lib("scifi/impact_metal", -4.0)
			shake = 0.5
			_flash(Color(1, 0.15, 0.1), 0.5)
			_pop(tr("Ouch!"))
		"smash":
			_lib("scifi/impact_metal")
			shake = 0.6
			_pop(tr("Smash!"))
		"launch":
			_lib("scifi/laser_small", -6.0)
		"land":
			_lib("impact/soft_heavy")
			shake = maxf(shake, 0.25)

func _flash(c: Color, a: float) -> void:
	flash_col = c
	flash = a

func _game_over() -> void:
	started = false
	shake = 1.0
	if engine.why == "fall":
		_lib("impact/soft_heavy")
	else:
		_lib("scifi/explosion_crunch")
	_flash(Color(1, 0.3, 0.2), 0.6)
	var d := int(engine.dist)
	# _pay(engine.gems)
	_bank()
	last_reward = run_coins
	var msg := tr("You rolled %d m") % d + "\n" + tr("Gems: %d") % engine.gems + " · " + tr("Gates: %d") % engine.gates_passed
	if engine.cheated:
		msg += "\n" + tr("Testing panel used: this run doesn't count.")
	elif info:
		if not resumed:
			info.add("Games played")
		if saved and not resumed:
			msg += "\n" + tr("Saved by the Shield: %d m count for records.") % clean_dist
		# info.add("Gems collected", engine.gems)
		# (gems are counted in _bank)
		info.add("Gates passed", engine.gates_passed)
		# info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score())  # [2026-12-02] one mode now
		# Owner 2026-12-12: "best distance is ONE life" -- a run that used Continue sets no records.
		if resumed:
			msg += "\n" + tr("Continued runs don't count for records.")
		else:
			info.high("Best score", _rank_score())
			if info.high("Best distance", _rank_dist()):
				msg += "\n" + tr("New best!")
				info.celebrate(tr("New best!"))
			elif info.has_method("fail"):
				info.fail()
	msg += "\n" + tr("+%d 🪙 for the Shop (%d 🪙)") % [last_reward, int(progress.get("wallet", 0))]
	var ml: Label = end_dialog.get_meta("message_label")
	ml.text = msg
	var low := size.y < 620.0   # a low window (large text): the card has to fit
	ml.add_theme_font_size_override("font_size", 17 if low else 26)
	for b in ml.get_parent().get_children():
		if b is Button:
			b.custom_minimum_size.y = 40 if low else 56
			b.add_theme_font_size_override("font_size", 18 if low else 22)
	if continue_btn:
		continue_btn.visible = not engine.checkpoint.is_empty()
		if continue_btn.visible:
			continue_btn.text = "▶  " + tr("Continue from %d m") % int(engine.checkpoint.dist)
			_bare(again_btn, Color.WHITE)
		else:
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				again_btn.remove_theme_stylebox_override(st)
	var t := create_tween()
	t.tween_interval(0.9)
	t.tween_callback(_show_end)

func _rank_dist() -> int:
	return clean_dist if saved else int(engine.dist)

func _rank_score() -> int:
	return clean_score if saved else engine.score()

## Pays the gems not paid yet into the wallet.
func _bank() -> void:
	# a checkpoint restart keeps the gems paid before; testing panel used: nothing is earned
	var fresh: int = 0 if engine.cheated else maxi(0, engine.gems - gems_paid)
	_pay(fresh)
	run_coins += fresh
	gems_paid = maxi(gems_paid, engine.gems)
	if info and fresh > 0:
		info.add("Gems collected", fresh)

## The kit calls this on pausing and leaving: a run ends when you leave, so what it has earned
## is kept now (until 2026-12-24 its gems and distance were lost).
func _save_game() -> void:
	if not started or engine.over:
		return
	_bank()
	if info and not engine.cheated and not resumed:
		info.high("Best score", _rank_score())
		info.high("Best distance", _rank_dist())
	_update()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and not engine.over and home:
			_on_pause()

func _show_end() -> void:
	if started:
		return
	end_dialog.visible = true

# ---------- input ----------

func _on_field_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			drag_from_x = event.position.x
			drag_ball_x = engine.x
			press_pos = event.position
			press_t = clock
		else:
			dragging = false
			# A short tap (little sideways movement) jumps.
			if event.position.distance_to(press_pos) < 24.0 and clock - press_t < 0.3:
				_jump()
	elif event is InputEventMouseMotion and dragging:
		var dx: float = (event.position.x - drag_from_x) / (field.size.x * 0.4)
		engine.steer(drag_ball_x + dx * 2.0)

func _jump() -> void:
	if engine.jump():
		_lib("scifi/laser_retro", -8.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_toggle_dev()
		return
	if not started:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_UP, KEY_W]:
			_jump()

# ---------- first-meeting tips ----------

func _tick_tips() -> void:
	var reach: float = engine.speed * 1.6
	if engine.kind_at(engine.s + reach) == BrEngine.GAP and engine.kind_at(engine.s) == BrEngine.SURF and engine.on_ground():
		_tip("gap", -int(engine.s / 30.0) - 1)
	for o in engine.objects:
		var dz: float = float(o.s) - engine.s
		if dz > reach:
			break
		if dz < 4.0 or o.hit or not TIPS_FOR.has(str(o.k)):
			continue
		_tip(str(o.k), int(o.id))

func _tip(kind: String, id: int) -> void:
	if tips_ids.has(id) or int(tips_shown.get(kind, 0)) >= TIP_TIMES:
		return
	if popup_t > 0.4:
		return   # another line is still up: this one waits for its next turn
	tips_ids[id] = true
	tips_shown[kind] = int(tips_shown.get(kind, 0)) + 1
	popup = tr(TIPS_FOR[kind])
	popup_t = 1.8

# ---------- testing panel (F9) ----------

func _on_score_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		dev_taps = dev_taps + 1 if clock - dev_tap_t < 0.5 else 1
		dev_tap_t = clock
		if dev_taps >= 5:
			dev_taps = 0
			_toggle_dev()

func _toggle_dev() -> void:
	dev_panel.visible = not dev_panel.visible
	_dev_refresh()

func _build_dev_panel() -> void:
	dev_panel = PanelContainer.new()
	dev_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.08, 0.88)
	sb.border_color = TEAL
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	dev_panel.add_theme_stylebox_override("panel", sb)
	add_child(dev_panel)
	dev_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	dev_panel.position = Vector2(12, 190)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	dev_panel.add_child(col)
	var head := Label.new()
	head.text = "DEV (F9)"
	head.add_theme_color_override("font_color", TEAL)
	head.add_theme_font_size_override("font_size", 20)
	col.add_child(head)
	dev_god_btn = _dev_button(col, "", _dev_god)
	dev_speed_btn = _dev_button(col, "", _dev_speed)
	_dev_button(col, "+250 m", _dev_skip.bind(250.0))
	_dev_button(col, "Next level", _dev_skip.bind(-1.0))
	_dev_button(col, "Heal + 3 lives", _dev_heal)
	_dev_button(col, "Boost", _dev_power.bind("boost"))
	_dev_button(col, "Shield", _dev_power.bind("shield"))
	var lab := Label.new()
	lab.text = "Build next:"
	lab.add_theme_font_size_override("font_size", 18)
	col.add_child(lab)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for pk in DEV_PIECES:
		_dev_button(grid, pk, _dev_piece.bind(pk))
	_dev_button(col, "Close", _toggle_dev)

func _dev_button(parent: Control, text_: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text_
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(104, 40)
	b.focus_mode = Control.FOCUS_NONE   # Space must keep jumping, not press the last button
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _dev_refresh() -> void:
	dev_god_btn.text = "God mode: " + ("ON" if engine.god else "off")
	dev_speed_btn.text = "Game speed: x%s" % str(dev_speed)
	_update()

func _dev_god() -> void:
	engine.god = not engine.god
	engine.cheated = true
	_dev_refresh()

func _dev_speed() -> void:
	dev_speed = {1.0: 0.5, 0.5: 0.25, 0.25: 2.0, 2.0: 1.0}.get(dev_speed, 1.0)
	engine.cheated = true
	_dev_refresh()

## +metres, or to the start of the next district when `by` < 0.
func _dev_skip(by: float) -> void:
	if not started:
		return
	var to: float = engine.dist + by
	if by < 0.0:
		to = (floorf(engine.dist / BrEngine.ZONE_LEN) + 1.0) * BrEngine.ZONE_LEN
	engine.dev_warp(to)
	world.reset_road()
	_pop(tr("Level %d") % engine.level() + " · " + tr(engine.zone_name()))
	_dev_refresh()

func _dev_heal() -> void:
	engine.hp = BrEngine.HP_MAX
	engine.cheated = true
	lives = LIVES
	_dev_refresh()

func _dev_power(k: String) -> void:
	engine.cheated = true
	if k == "boost":
		engine.boost_t = BrEngine.BOOST_T * 3.0
	else:
		engine.shield_t = BrEngine.SHIELD_T * 3.0
	_dev_refresh()

func _dev_piece(k: String) -> void:
	if not started:
		return
	engine.dev_piece(k)
	world.reset_road()
	_dev_refresh()

# ---------- overlay: rain, bats, flashes, HUD extras ----------

func _tick_weather(dt: float) -> void:
	var s := field.size
	if s.x <= 0.0:
		return
	# Each district has its own weather; none of it gets into a tunnel.
	var want := int((140.0 if skin == "classic" else 90.0) * world.rain)
	while drops.size() < want:
		drops.append([Vector2(randf() * s.x, randf() * s.y), randf_range(900.0, 1500.0), randf_range(14.0, 34.0)])
	while drops.size() > want:
		drops.pop_back()
	var wind: float = -0.18 - engine.speed * 0.006
	for d in drops:
		var v: float = d[1]
		d[0] += Vector2(wind * v, v) * dt
		if d[0].y > s.y or d[0].x < -20.0:
			d[0] = Vector2(randf() * (s.x + 200.0), -randf() * 60.0)
	if skin == "voodoo":
		while bats.size() < 7:
			bats.append([Vector2(randf() * s.x, randf_range(s.y * 0.08, s.y * 0.45)), Vector2(randf_range(-160, 160), randf_range(-20, 20)), randf() * TAU])
		for b in bats:
			b[0] += b[1] * dt
			b[1].y += sin(clock * 2.0 + b[2]) * 30.0 * dt
			if b[0].x < -60.0:
				b[0].x = s.x + 50.0
			elif b[0].x > s.x + 60.0:
				b[0].x = -50.0
	else:
		bats.clear()

func _draw_field() -> void:
	var s := field.size
	# Rain: one batched multiline (cheap); a fainter second layer gives depth.
	if not drops.is_empty():
		var near := PackedVector2Array()
		var far := PackedVector2Array()
		var wind: float = -0.18 - engine.speed * 0.006
		for i in drops.size():
			var d: Array = drops[i]
			var p: Vector2 = d[0]
			var tip := p - Vector2(wind, 1.0).normalized() * float(d[2])
			if i % 3 == 0:
				near.append_array([p, tip])
			else:
				far.append_array([p, tip * 0.6 + p * 0.4])
		var rc := Color(0.6, 0.85, 1.0) if skin == "classic" else Color(0.7, 1.0, 0.7)
		field.draw_multiline(far, Color(rc, 0.18), 1.0)
		field.draw_multiline(near, Color(rc, 0.32), 2.0)
	# Skull Mode bats: wings as one multiline.
	if not bats.is_empty():
		var wings := PackedVector2Array()
		for b in bats:
			var p: Vector2 = b[0]
			var flap := sin(clock * 14.0 + float(b[2])) * 9.0
			for sx in [-1.0, 1.0]:
				var tip := p + Vector2(sx * 24.0, -flap)
				var mid := p + Vector2(sx * 12.0, -flap * 0.4 - 6.0)
				wings.append_array([p, mid, mid, tip, tip, p + Vector2(sx * 14.0, 6.0), p + Vector2(sx * 14.0, 6.0), p])
		field.draw_multiline(wings, Color(0.05, 0.0, 0.08, 0.95), 4.0)
		field.draw_multiline(wings, Color(0.6, 0.2, 1.0, 0.5), 1.0)
	# Boost speed lines from the edges.
	if started and engine.boost_t > 0.0:
		var lines := PackedVector2Array()
		var c := s / 2.0
		for i in 24:
			var a := float(i) * TAU / 24.0 + clock * 0.7
			var r0 := s.y * (0.35 + 0.1 * fmod(clock * 3.0 + i * 0.37, 1.0))
			var dir := Vector2(cos(a), sin(a))
			lines.append_array([c + dir * r0, c + dir * (r0 + s.y * 0.15)])
		field.draw_multiline(lines, Color(TEAL, 0.35), 2.0)
	if started:
		_draw_health(s)
		_draw_powerups(s)
		if engine.dist < 60.0:
			_bright_text(Vector2(s.x / 2.0, s.y * 0.82), tr("Drag to steer · tap to jump"), 26, Color(1, 1, 1, 0.85))
	if popup_t > 0.0 and popup != "":
		_bright_text(Vector2(s.x / 2.0, s.y * 0.3 - (1.0 - popup_t) * 40.0), popup, 40, Color(HomeKit.GOLD, minf(1.0, popup_t * 1.5)))
	if flash > 0.0:
		field.draw_rect(Rect2(Vector2.ZERO, s), Color(flash_col, flash * 0.35))
	if shake > 0.0:
		view_box.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 10.0
	else:
		view_box.position = Vector2.ZERO

## Health bar (owner 2026-12-05): hits take a chunk, it refills slowly.
func _draw_health(s: Vector2) -> void:
	var f: float = engine.hp / BrEngine.HP_MAX
	var r := Rect2(s.x / 2.0 - 150.0, 84.0, 300.0, 14.0)
	var c := Color(0.3, 0.95, 0.45).lerp(Color(1, 0.2, 0.15), 1.0 - f)
	field.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.55))
	field.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), c)
	HomeKit.glow_text(field, Vector2(r.position.x - 22.0, r.position.y + 7.0), "❤", 22, c)
	# Lives: one ball per life left, drawn (no glyph needed).
	for i in LIVES:
		var lc := Vector2(r.end.x + 22.0 + i * 22.0, r.position.y + 7.0)
		field.draw_circle(lc, 8.0, Color(1, 0.35, 0.4) if i < lives else Color(1, 1, 1, 0.18))

## Power-up timers under the top bar (text and a bar, so colour is never the only cue).
func _draw_powerups(s: Vector2) -> void:
	var items: Array = []
	if engine.boost_t > 0.0:
		items.append(["⚡", engine.boost_t / BrEngine.BOOST_T, TEAL])
	if engine.shield_t > 0.0:
		items.append(["🛡", engine.shield_t / BrEngine.SHIELD_T, Color(0.4, 0.7, 1.0)])
	if engine.magnet_t > 0.0:
		items.append(["🧲", minf(1.0, engine.magnet_t / BrEngine.MAGNET_T), HomeKit.GOLD])
	if engine.slow_t > 0.0:
		# items.append(["🐌", engine.slow_t / BrEngine.SLOW_T, Color(1, 0.25, 0.3)])
		items.append(["🐌", engine.slow_t / BrEngine.SLOW_T, World.SLOW_COL])
	if shield:
		items.append(["🛡+", 1.0, Color.WHITE])
	if engine.color >= 0:
		items.append([GATE_SHAPES[engine.color], 1.0, World.GATE_COLORS[engine.color]])
	var y := 110.0
	var x := s.x / 2.0 - items.size() * 50.0
	for it in items:
		var r := Rect2(x + 6.0, y + 34.0, 88.0, 6.0)
		_bright_text(Vector2(x + 50.0, y + 16.0), str(it[0]), 26, it[2])
		field.draw_rect(r, Color(1, 1, 1, 0.15))
		field.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(it[1]), 0.0, 1.0), r.size.y)), it[2])
		x += 100.0

# ---------- shop + progress (owner 2026-12-02) ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	progress = {"wallet": 0, "earned": 0, "ball": 0, "owned": [], "fx": 0}
	if d is Dictionary:
		progress.wallet = maxi(0, int(d.get("wallet", 0)))
		progress.earned = maxi(0, int(d.get("earned", 0)))
		progress.ball = clampi(int(d.get("ball", 0)), 0, BALLS.size() - 1)
		progress.fx = clampi(int(d.get("fx", 0)), 0, EFFECTS.size() - 1)
		if d.get("owned") is Array:
			progress.owned = d.owned
	_apply_ball()
	if coin_label:
		_update()

## Cloud vs device: the copy that has earned more coins wins.
func _progress_score(d: Dictionary) -> int:
	return int(d.get("earned", 0))

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()

func _apply_ball() -> void:
	if world:
		var b: Dictionary = BALLS[_worn_ball()]
		world.set_ball(b.a, b.b, b.get("rainbow", false), str(b.get("pattern", "")))
		world.set_fx(str(EFFECTS[_worn_fx()].id))

## Balls and effects are looks only: free for subscribers while they subscribe (money model, owner
## 2026-12-23). What was bought with coins stays; the rest goes back to the first one when it ends.
func _has(id: String, cost: int) -> bool:
	return cost == 0 or HomeKit.full_access() or (progress.get("owned", []) as Array).has(id)

func _worn_ball() -> int:
	var k := clampi(int(progress.get("ball", 0)), 0, BALLS.size() - 1)
	return k if _has(str(BALLS[k].id), int(BALLS[k].cost)) else 0

func _worn_fx() -> int:
	var k := clampi(int(progress.get("fx", 0)), 0, EFFECTS.size() - 1)
	return k if _has("fx_" + str(EFFECTS[k].id), int(EFFECTS[k].cost)) else 0

func _pay(n: int) -> void:
	last_reward = maxi(0, n)
	if last_reward > 0:
		progress["wallet"] = int(progress.get("wallet", 0)) + last_reward
		progress["earned"] = int(progress.get("earned", 0)) + last_reward
	_save_progress()

var shop_body: VBoxContainer
var shop_overlay: Control

func _open_shop() -> void:
	var parts: Array = home._overlay(tr("🛒 Shop"), HomeKit.GOLD, true)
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
	var wl := HomeKit.label("%d 🪙" % int(progress.get("wallet", 0)), 34, HomeKit.GOLD)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_body.add_child(wl)
	var how := HomeKit.label(tr("Every gem you collect in a run is a coin for the Shop."), 20, Color(1, 1, 1, 0.7))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(how)
	shop_note = HomeKit.label("", 20, HomeKit.GOLD)
	shop_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(shop_note)
	if HomeKit.full_access():
		shop_note.text = "★ " + tr("Everything here is yours while you subscribe.")
	if skin == "voodoo":
		var sk := HomeKit.label(tr("Skull Mode rolls a skull: your ball's colour shows again in Classic."), 18, Color(0.7, 1.0, 0.7, 0.8))
		sk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shop_body.add_child(sk)
	# shop_body.add_child(HomeKit.label(tr("Balls").to_upper(), 22, Color(1, 1, 1, 0.55)))
	# [2026-12-02] Three sections: colour balls, special balls, ball effects.
	for sec in [[tr("Colour balls"), false], [tr("Special balls"), true]]:
		shop_body.add_child(HomeKit.label(str(sec[0]).to_upper(), 22, Color(1, 1, 1, 0.55)))
		for k in BALLS.size():
			var b: Dictionary = BALLS[k]
			if (int(b.cost) == SPECIAL_PRICE) != sec[1]:
				continue
			var owned: bool = _has(str(b.id), int(b.cost))
			var using: bool = _worn_ball() == k
			var btxt := tr("Using") if using else (tr("Use") if owned else "%d 🪙" % int(b.cost))
			shop_body.add_child(_shop_row(tr(str(b.name)), [b.a, b.b, b.get("rainbow", false), str(b.get("pattern", "")), ""], btxt, using, _buy_ball.bind(k)))
	shop_body.add_child(HomeKit.label(tr("Ball effects").to_upper(), 22, Color(1, 1, 1, 0.55)))
	var cur: Dictionary = BALLS[_worn_ball()]
	for k in EFFECTS.size():
		var e: Dictionary = EFFECTS[k]
		var owned: bool = _has("fx_" + str(e.id), int(e.cost))
		var using: bool = _worn_fx() == k
		var btxt := tr("Using") if using else (tr("Use") if owned else "%d 🪙" % int(e.cost))
		shop_body.add_child(_shop_row(tr(str(e.name)), [cur.a, cur.b, cur.get("rainbow", false), str(cur.get("pattern", "")), e], btxt, using, _buy_fx.bind(k)))

## A row: ball picture, name, and the button. A price asks first ("Buy? 40 🪙"): the second tap buys.
func _shop_row(title: String, swatch: Array, btxt: String, off: bool, action: Callable) -> Control:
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
	var sw := Control.new()
	sw.custom_minimum_size = Vector2(96, 56)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.set_meta("cols", swatch)
	sw.draw.connect(_draw_swatch.bind(sw))
	row.add_child(sw)
	var t := HomeKit.label(title, 24, Color.WHITE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	var b := Button.new()
	b.text = btxt
	b.custom_minimum_size = Vector2(150, 60)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bare(b, HomeKit.LIME if off else (HomeKit.GOLD if btxt.ends_with("🪙") else Color.WHITE), off)
	b.add_theme_color_override("font_disabled_color", HomeKit.LIME)
	b.disabled = off
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_on_shop_button.bind(b, btxt, action))
	row.add_child(b)
	return panel

## The ball with its streak behind it.
func _draw_swatch(c: Control) -> void:
	var cols: Array = c.get_meta("cols")
	var a: Color = cols[0]
	var g: Color = cols[1]
	var pat: String = cols[3] if cols.size() > 3 else ""
	var e = cols[4] if cols.size() > 4 else ""
	var r := c.size.y * 0.42
	var o := Vector2(c.size.x - r - 4.0, c.size.y / 2.0)
	if cols[2]:
		a = Color.from_hsv(fmod(clock * 0.2, 1.0), 0.8, 1.0)
		g = Color.from_hsv(fmod(clock * 0.2 + 0.4, 1.0), 0.6, 1.0)
		c.queue_redraw()
	if e is Dictionary:
		# Effect row: the player's ball with that effect streaming behind it.
		var ec: Color = e.c
		for i in 9:
			var t := float(i) / 8.0
			var p := Vector2(o.x - r - t * (c.size.x - r * 2.4), o.y + sin(t * 9.0 + clock * 6.0) * r * 0.35 * t)
			if e.get("rainbow", false):
				ec = Color.from_hsv(fmod(t + clock * 0.3, 1.0), 0.7, 1.0)
			if str(e.id) != "":
				c.draw_circle(p, r * (0.32 - t * 0.2), Color(ec, 0.9 - t * 0.8))
		if str(e.id) != "":
			c.queue_redraw()
	else:
		c.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -r * 0.8), o + Vector2(0, r * 0.8), Vector2(2, o.y)]), Color(g, 0.35))
	c.draw_circle(o, r * 1.2, Color(g, 0.25))
	c.draw_circle(o, r, a)
	match pat:
		"skull":
			for sx in [-1.0, 1.0]:
				c.draw_circle(o + Vector2(sx * r * 0.36, -r * 0.05), r * 0.24, Color(0.05, 0.0, 0.05))
				c.draw_circle(o + Vector2(sx * r * 0.36, -r * 0.05), r * 0.08, g)
			c.draw_rect(Rect2(o + Vector2(-r * 0.4, r * 0.45), Vector2(r * 0.8, r * 0.18)), Color(0.1, 0.05, 0.05))
		"soccer":
			c.draw_circle(o, r * 0.32, Color(0.05, 0.05, 0.05))
			for i in 5:
				var d := Vector2.from_angle(i * TAU / 5.0 - PI / 2.0)
				c.draw_line(o + d * r * 0.32, o + d * r, Color(0.3, 0.3, 0.3), 2.0)
		"smiley":
			for sx in [-1.0, 1.0]:
				c.draw_circle(o + Vector2(sx * r * 0.3, -r * 0.25), r * 0.1, Color(0.15, 0.06, 0.0))
			c.draw_arc(o + Vector2(0, -r * 0.05), r * 0.5, 0.35, PI - 0.35, 12, Color(0.15, 0.06, 0.0), 3.0)
		"eye":
			c.draw_circle(o, r * 0.45, g)
			c.draw_circle(o, r * 0.2, Color.BLACK)
		"disco":
			for i in 6:
				for j in 6:
					var p := o + Vector2(i - 2.5, j - 2.5) * r * 0.3
					if p.distance_to(o) < r * 0.9:
						c.draw_rect(Rect2(p - Vector2.ONE * r * 0.11, Vector2.ONE * r * 0.22), Color.from_hsv(fmod(i * 0.13 + j * 0.29 + clock * 0.3, 1.0), 0.3, 0.6 + 0.4 * sin(clock * 3.0 + i * 2.0 + j)))
			c.queue_redraw()
		"eight":
			c.draw_circle(o, r * 0.45, Color(0.97, 0.97, 0.97))
			c.draw_arc(o + Vector2(0, -r * 0.12), r * 0.1, 0, TAU, 12, Color.BLACK, 2.0)
			c.draw_arc(o + Vector2(0, r * 0.13), r * 0.13, 0, TAU, 12, Color.BLACK, 2.0)
		_:
			c.draw_arc(o, r * 0.7, -1.0, 1.2, 12, g, 3.0)
	c.draw_arc(o, r, 0, TAU, 24, g, 2.0)
	c.draw_circle(o - Vector2(r, r) * 0.35, r * 0.22, Color(1, 1, 1, 0.8))

func _on_shop_button(b: Button, btxt: String, action: Callable) -> void:
	if btxt.ends_with("🪙") and not b.has_meta("sure"):
		b.set_meta("sure", true)
		b.text = tr("Buy?") + " " + btxt
		return
	action.call()

func _buy_ball(k: int) -> void:
	var b: Dictionary = BALLS[k]
	var owned: Array = progress.get("owned", [])
	if not _has(str(b.id), int(b.cost)):
		if int(progress.get("wallet", 0)) < int(b.cost):
			_fill_shop()
			shop_note.text = tr("Not enough coins yet: play a few more runs.")
			return
		progress["wallet"] = int(progress.get("wallet", 0)) - int(b.cost)
		owned.append(str(b.id))
		progress["owned"] = owned
		_lib("reward/coin_plingy")
	progress["ball"] = k
	_save_progress()
	_apply_ball()
	_update()
	_fill_shop()

func _buy_fx(k: int) -> void:
	var e: Dictionary = EFFECTS[k]
	var key := "fx_" + str(e.id)
	var owned: Array = progress.get("owned", [])
	if not _has(key, int(e.cost)):
		if int(progress.get("wallet", 0)) < int(e.cost):
			_fill_shop()
			shop_note.text = tr("Not enough coins yet: play a few more runs.")
			return
		progress["wallet"] = int(progress.get("wallet", 0)) - int(e.cost)
		owned.append(key)
		progress["owned"] = owned
		_lib("reward/coin_plingy")
	progress["fx"] = k
	_save_progress()
	_apply_ball()
	_update()
	_fill_shop()

# ---------- pause / skins ----------

## A run is a few minutes at most, so leaving play ends it (said in How to Play);
## ⏸ freezes it. Coins and balls are kept (and synced) the moment they change.
func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _set_skin(name_: String) -> void:
	skin = name_
	world.set_skin(skin == "voodoo")

func _current_skin() -> String:
	return skin

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var o := Vector2(s.x / 2.0, s.y * 0.62)
	var r := minf(s.x, s.y) * 0.22
	c.draw_circle(o, r * 1.4, Color(TEAL, 0.2))
	c.draw_circle(o, r, Color("0a4dff"))
	c.draw_arc(o, r, 0, TAU, 32, TEAL, 3.0)
	c.draw_circle(o - Vector2(r, r) * 0.3, r * 0.3, Color(1, 1, 1, 0.8))

func _lib(id: String, db: float = 0.0) -> void:
	SoundLib.play(self, id, db)

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

func _exit_tree() -> void:
	IntroFilm.note_exit(get_tree(), "ball_run")

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start.bind(1))

func review_result() -> void:
	engine.checkpoint = {"n": 2, "dist": 500.0, "base_speed": 14.0, "gems": 3, "gates": 0, "smashed": 0}
	engine.over = true
	_game_over()
	_show_end()

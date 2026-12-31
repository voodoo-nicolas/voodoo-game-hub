extends Control

## Barrel Climb: run, jump and climb up six girders while the Bone King
## rolls barrels down at you; free the voodoo doll at the top.

const BcEngine = preload("res://scripts/games/barrel_climb/barrel_climb_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S3 Rail List (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/barrel_climb/menu_styles.gd")
const HomeKit = preload("res://scripts/games/barrel_climb/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/barrel_climb/barrel_climb_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SoundLib = preload("res://scripts/games/barrel_climb/sound_lib.gd")
const SAVE_PATH := "user://barrel_climb_save.json"
## Look pass 2026-11-25: night-sky shader backdrop, glows, particles, score pop-ups, shake.
const Fx = preload("res://scripts/games/barrel_climb/barrel_climb_fx.gd")

const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const HERO := Color("29e6ff")
const GIRDER := Color("ff2bd6")
const LADDER := Color("3a8cff")
const BARREL := Color("ffae2b")
const KING := Color("9b4dff")
const DOLL := Color("ff4f9a")
const PAUSE_AFTER := 1.6
## The Landing picture's night scaffold: wood, rope, torchlight, a purple ogre.
const WOOD := Color("6b4426")
const WOOD_LIGHT := Color("a8743a")
const WOOD_DARK := Color("3a2414")
const ROPE := Color("c9a46a")
const FLAME := Color("ffb23a")
const OGRE := Color("7a34b8")
const HELMET := Color("3aa0ff")
const SHIRT := Color("e03a3a")
const PANTS := Color("2a56c8")
const SKIN := Color("f0b890")

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var move_l := false
var move_r := false
var up := false
var down := false
var jump_queued := false
var after: float = 0.0
var banner := ""
var stars: Array = []
var anim_t: float = 0.0
var sparks: Array = []  # [pos, vel, life, color]  (unused since the look pass: Fx particles below)
var fx: Array = []        # Fx particles in game units
var shake: float = 0.0    # seconds of screen shake left
const LOOK_PATH := "user://barrel_climb_look.json"
## Outfits a subscriber can pick (looks only): helmet, helmet brim, shirt, trousers.
const OUTFITS := [["Classic", HELMET, Color("1a60b0"), SHIRT, PANTS], ["Gold", Color("ffc83c"), Color("b07a10"), Color("7a34b8"), Color("3a2a5a")],
	["Mint", Color("5ff0b8"), Color("1f8a66"), Color("f4f0e0"), Color("2a6a5a")]]
var outfit := 0           # ⚙ Options (subscribers)
var field_margin: MarginContainer
var pad_room: MarginContainer
var flash: float = 0.0    # white hit flash
var hurt: float = 0.0     # red edge wash on the backdrop
var win_glow: float = 0.0
var banner_t: float = 0.0 # banner pop-in clock
var squash: float = 0.0   # hero landing squash
var _banner_clear_t: float = 0.0
var bg: ColorRect
var hud_panel: PanelContainer
var lives_label: Label
var _shown_score: int = 0

var field: Control
var score_label: Label
var hud_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/barrel_climb/barrel_climb_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = BcEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		outfit = clampi(int(look.get("outfit", 0)), 0, OUTFITS.size() - 1)
	_build_ui()
	engine.reset(1)
	_music("lively")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = Fx.backdrop()   # was HomeKit.backdrop(): the night sky now fills the whole screen
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	hud_panel = PanelContainer.new()
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0.16, 0.09, 0.05, 0.82)
	hs.border_color = Color("c98a3a")
	hs.set_border_width_all(2)
	hs.border_width_bottom = 4
	hs.set_corner_radius_all(16)
	hs.shadow_color = Color(0, 0, 0, 0.45)
	hs.shadow_size = 8
	hs.shadow_offset = Vector2(0, 4)
	hs.content_margin_left = 8
	hs.content_margin_right = 8
	hs.content_margin_top = 4
	hs.content_margin_bottom = 4
	# hud_panel.add_theme_stylebox_override("panel", hs)   # off 2026-12-24: the framed bar was a box too many (§19f)
	hud_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top.add_child(hud_panel)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	hud_panel.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	var lv := VBoxContainer.new()
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", -4)
	lv.custom_minimum_size = Vector2(150, 64)
	bar.add_child(lv)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.add_theme_color_override("font_color", Color("ffc83c"))
	hud_label.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.0))
	hud_label.add_theme_constant_override("outline_size", 5)
	lv.add_child(hud_label)
	lives_label = Label.new()
	lives_label.add_theme_font_size_override("font_size", 24)
	lives_label.add_theme_color_override("font_color", Color("ff4a5a"))
	lives_label.add_theme_color_override("font_outline_color", Color(0.2, 0.0, 0.02))
	lives_label.add_theme_constant_override("outline_size", 5)
	lv.add_child(lives_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.add_theme_color_override("font_color", Color("fff2d0"))
	score_label.add_theme_color_override("font_outline_color", Color(0.35, 0.16, 0.02))
	score_label.add_theme_constant_override("outline_size", 9)
	score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	score_label.add_theme_constant_override("shadow_offset_y", 3)
	score_label.resized.connect(_center_score_pivot)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(140, 0)
	bar.add_child(spacer)

	var fm := MarginContainer.new()
	field_margin = fm
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_left", 6)
	fm.add_theme_constant_override("margin_right", 6)
	root.add_child(fm)
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.draw.connect(_draw_field)
	field.resized.connect(field.queue_redraw)
	fm.add_child(field)

	var cm := MarginContainer.new()
	pad_room = cm
	cm.add_theme_constant_override("margin_bottom", 28)
	cm.add_theme_constant_override("margin_top", 6)
	cm.add_theme_constant_override("margin_left", 10)
	cm.add_theme_constant_override("margin_right", 10)
	root.add_child(cm)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 10)
	cm.add_child(controls)
	for spec in [["◀", "left"], ["▶", "right"], ["▲", "up"], ["▼", "down"], ["⤒", "jump"]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(112 if spec[1] != "jump" else 150, 104)
		b.add_theme_font_size_override("font_size", 44)
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("sfx", "")
		b.button_down.connect(_hold.bind(spec[1], true))
		b.button_up.connect(_hold.bind(spec[1], false))
		if spec[1] == "jump":
			HomeKit.style_button(b, BARREL)
		controls.add_child(b)

	if ResourceLoader.exists(PAD_PATH):
		controls.visible = false                    # the shared Pad draws the stick and the button
		resized.connect(_layout)
	end_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _restart})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_find_over_buttons()
	_bare_dialog()
	if ResourceLoader.exists(PAD_PATH):
		_add_pad()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in DIFF_NAMES.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "diff",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S3 Rail List; colours palette rust/gold/steel blue.
		# Owner's picture (2026-12-02), title painted in it. Was: the S3 Rail List style.
		# "landing": "rail",
		# "landing_style": MenuStyles,
		# "title": " ",
		# "art_title": [0.125, 0.38],
		# [Dec-2026 audit] the 357x878 cut lost its painted title to the crop (phone: top cut; PC window:
		# off screen) and the blank kit title left no title at all. Now the owner's centre panel at full
		# height plus a dark top band (landing_panel.jpg: a phone crops its sides, the title stays), and the real title text,
		# which the kit shows only where the painted one is cropped away (the PC window).
		# 2026-12-24: bare rows beside and under the painted title (Corner Ghost) instead of the old boxed kit Landing (§19f).
		"landing": "ghost",
		# "landing_style": MenuStyles,
		"landing_style": preload("res://scripts/games/barrel_climb/barrel_climb_landing.gd"),   # 2026-12-30: the painted title whole on wide screens too
		"landing_art_alpha": 0.8,
		"title": TITLE_FOR_HOME,
		"art_title": [0.15, 0.36],
		"title_font": "res://games/barrel_climb/title.ttf",
		"title_colors": [Color("ff6a2e"), Color("ffc83c"), Color("3e9cff")],
		"landing_colors": [Color("140a06"), Color("2a1a10")],
		"menu_color": Color("ffc83c"),
		"landing_art": true,
		"retro": false,   # until 2026-12-24 true; both looks set their own colours
		"help": HELP,
		"info": info,
		"play_look": "bone", "play_color": Color("e8741a"),  # STANDARDS §9.8a
		"accent": GIRDER,
		# "art": "res://games/barrel_climb/landing_bg.jpg",
		# "art": "res://games/barrel_climb/landing_owner.jpg",
		"art": "res://games/barrel_climb/landing_panel.jpg",
		"solo_heading": "Play",
		"subtitle": "The Bone King has the doll. Dodge the barrels, climb to the top.",
		# "logo": _draw_home_logo,  # off 2026-11-25: its neon girders and see-through King smeared over the painted Landing picture
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_outfit_options,
		# (until 2026-12-24: "helps": [{"text": "❤ Extra life", "how": "Gives you one more life, right now.", "action": _help_life}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After your last life, you get one more and start the same level again from the bottom. Once a game. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	_layout()
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # beside the score, above the King
	add_child(drawer)

## Tall: the stick and button sit under the scaffold. Wide: beside it (until 2026-12-24 the room under it was
## kept there too, which left a tiny scaffold).
func _layout() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	var wide := size.x > size.y
	pad_room.custom_minimum_size.y = 0.0 if wide else PAD_ROOM
	for side in ["margin_top", "margin_bottom"]:
		pad_room.add_theme_constant_override(side, 0 if wide else (28 if side == "margin_bottom" else 6))

func _hold(what: String, on: bool) -> void:
	match what:
		"left":
			move_l = on
		"right":
			move_r = on
		"up":
			up = on
		"down":
			down = on
		"jump":
			if on:
				jump_queued = true

## The shared Pad (scripts/common/pad/, docs/claude/pad.md). Older apps do not have it and keep the
## on-screen buttons below.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_ROOM := 285.0        # height kept free under the playfield for the Pad's stick + button
var touch_pad: Control = null
var _pad_dirs := {"l": false, "r": false, "u": false, "d": false}

func _add_pad() -> void:
	touch_pad = load(PAD_PATH).new()
	touch_pad.layout_override = "stick_4"
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(touch_pad)
	for part in ["b", "x", "y", "pause", "info"]:
		touch_pad.set_hidden(part, true)   # run, climb and jump
	touch_pad.set_state("a", {"glyph": "jump", "sub": tr("Jump")})
	touch_pad.button_pressed.connect(_on_pad_button)

func _on_pad_button(id: String) -> void:
	if id == "a":
		jump_queued = true

## The stick presses left / right / up / down like the keys do (written only when it changes, so the
## keyboard still works); the Pad shows only while a round is on.
func _pad_tick() -> void:
	if touch_pad == null:
		return
	touch_pad.visible = started and not end_dialog.visible
	var v: Vector2 = touch_pad.get_vector("move")
	var now := {"l": v.x < -0.35, "r": v.x > 0.35, "u": v.y < -0.45, "d": v.y > 0.45}
	if now.l != _pad_dirs.l:
		move_l = now.l
	if now.r != _pad_dirs.r:
		move_r = now.r
	if now.u != _pad_dirs.u:
		up = now.u
	if now.d != _pad_dirs.d:
		down = now.d
	_pad_dirs = now

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				move_l = event.pressed
			KEY_RIGHT, KEY_D:
				move_r = event.pressed
			KEY_UP, KEY_W:
				up = event.pressed
			KEY_DOWN, KEY_S:
				down = event.pressed
			KEY_SPACE:
				if event.pressed:
					jump_queued = true

# ---------- game flow ----------

func _new_game(d: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	helped = false
	engine.reset(d)
	_begin()

func _restart() -> void:
	_new_game(engine.diff)

func _begin() -> void:
	started = true
	after = 0.0
	banner = ""
	sparks.clear()
	fx.clear()
	shake = 0.0
	flash = 0.0
	hurt = 0.0
	win_glow = 0.0
	_shown_score = engine.score
	end_dialog.visible = false
	_intro_pop()
	_update_hud()

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Level %d") % engine.level
	lives_label.text = "♥".repeat(maxi(0, engine.lives))
	if engine.score != _shown_score:
		_shown_score = engine.score
		var tw := score_label.create_tween()
		score_label.scale = Vector2(1.25, 1.25)
		tw.tween_property(score_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _center_score_pivot() -> void:
	score_label.pivot_offset = score_label.size / 2.0

## The HUD fades in and a "Level N" banner pops when a round starts.
func _intro_pop() -> void:
	if hud_panel == null:
		return
	hud_panel.modulate.a = 0.0
	var tw := hud_panel.create_tween()
	tw.tween_property(hud_panel, "modulate:a", 1.0, 0.35)
	banner = tr("Level %d") % engine.level
	banner_t = 0.0
	_banner_clear_t = 1.1

func _process(delta: float) -> void:
	_pad_tick()
	anim_t += delta
	if not started:
		return
	delta = minf(delta, 0.05)
	fx = Fx.step(fx, delta)
	banner_t += delta
	shake = maxf(0.0, shake - delta)
	flash = maxf(0.0, flash - delta * 3.0)
	hurt = maxf(0.0, hurt - delta * 0.8)
	win_glow = maxf(0.0, win_glow - delta * 0.5)
	squash = maxf(0.0, squash - delta * 5.0)
	if bg and bg.material:
		bg.material.set_shader_parameter("hurt", hurt)
		bg.material.set_shader_parameter("win", win_glow)
	if _banner_clear_t > 0.0:
		_banner_clear_t -= delta
		if _banner_clear_t <= 0.0 and after <= 0.0:
			banner = ""
	for s in sparks:
		s[0] += s[1] * delta
		s[1].y += 500.0 * delta
		s[2] -= delta
	sparks = sparks.filter(func(s): return s[2] > 0.0)
	if after > 0.0:
		after -= delta
		if after <= 0.0:
			engine.next()
			banner = ""
			if engine.state == "over":
				_game_over()
				return
			_update_hud()
		field.queue_redraw()
		return
	var move := (1 if move_r else 0) - (1 if move_l else 0)
	var vert := (1 if down else 0) - (1 if up else 0)
	var ev: Array = engine.step(delta, move, vert, jump_queued)
	jump_queued = false
	for e in ev:
		match e:
			"jump":
				_sfx("jump")
				Fx.dust(fx, Vector2(engine.px, engine.py), 5)
			"combo":
				_sfx("powerup")
				Fx.popup(fx, Vector2(engine.px, engine.py - 80), tr("Combo!"), HomeKit.LIME)
			"over":
				_sfx("pickup")
				Fx.popup(fx, Vector2(engine.px, engine.py - 50), "+%d" % (100 * maxi(1, engine.air_overs)), Color("ffc83c"))
				if info:
					info.add("Barrels jumped")
			"throw":
				SoundLib.play(self, "impact/wood_heavy", -8.0)
			"land":
				SoundLib.play(self, "impact/wood_light", -12.0)
				Fx.dust(fx, Vector2(engine.px, engine.py), 7)
				squash = 1.0
			"smash":
				SoundLib.play(self, "impact/wood_heavy")
				var sp := Vector2(engine.px + engine.facing * 24.0, engine.py - 30.0)
				Fx.chips(fx, sp, WOOD_LIGHT, 16)
				Fx.sparks(fx, sp, BARREL, 8)
				Fx.popup(fx, sp - Vector2(0, 30), tr("Smash!"), Color("ff8a3a"))
				shake = maxf(shake, 0.18)
				if info:
					info.add("Barrels smashed")
			"hammer":
				_sfx("powerup")
				Fx.sparks(fx, Vector2(engine.px, engine.py - 30), Color("e8f0ff"), 14)
			"hit", "timeout":
				SoundLib.play(self, "impact/punch_heavy")
				_sfx("lose")
				banner = tr("Ouch!") if e == "hit" else tr("Time's up!")
				_burst(Vector2(engine.px, engine.py - 18.0), HERO)
				shake = 0.4
				flash = 1.0
				hurt = 1.0
				banner_t = 0.0
				after = PAUSE_AFTER
			"win":
				_sfx("win")
				banner = tr("Level clear! +%d") % engine.bonus
				after = PAUSE_AFTER + 0.6
				banner_t = 0.0
				win_glow = 1.0
				Fx.confetti(fx, BcEngine.W)
				Fx.sparks(fx, Vector2(420, BcEngine.y_at(BcEngine.GOAL, 420) - 40), DOLL, 20)
				if info:
					info.add("Levels cleared")
					if not helped:
						info.high("Highest level", engine.level + 1)
	if not ev.is_empty():
		_update_hud()
	field.queue_redraw()

func _burst(p: Vector2, col: Color) -> void:
	Fx.sparks(fx, p, col, 18)   # was the old `sparks` list

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("Score: %d") % engine.score + "   ·   " + tr("Level %d") % engine.level + _helped_note()
	if info and not helped:   # a game with a Continue never reaches a record: counted at its first last life
		info.add("Games played")
		info.high("Highest level", engine.level)
		info.high("Best score (%s)" % DIFF_NAMES[engine.diff], engine.score)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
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
			if not first and not c.has_meta("bc_bare"):
				c.set_meta("bc_bare", true)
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
	return not helped and engine.state == "over"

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
		_restart()

func _on_over_second() -> void:
	if _can_continue():
		_restart()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	end_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score   # room for the lines above
	over_second.visible = false
	end_dialog.visible = true

## One more life on the same level. Once a game.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	_begin()
	_sfx("powerup")
	_save_game()
	return true

# ---------- looks ----------

func _outfit() -> Array:
	return OUTFITS[outfit] if HomeKit.full_access() else OUTFITS[0]

func _add_outfit_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Outfit"))
	var names: Array = []
	for i in OUTFITS.size():
		names.append(OUTFITS[i][0] if sub or i == 0 else "★ " + tr(OUTFITS[i][0]))
	body.add_child(home.choice_row(names, outfit if sub else 0, _on_outfit))

func _on_outfit(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_outfit.bind(i))
		return
	outfit = i
	SaveUtil.write(LOOK_PATH, {"outfit": i})
	field.queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game.bind(1))

func review_over() -> void:
	engine.score = 4200
	engine.state = "over"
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

func _geom() -> Dictionary:
	var k: float = minf(field.size.x / BcEngine.W, field.size.y / BcEngine.H)
	var o := (field.size - Vector2(BcEngine.W, BcEngine.H) * k) / 2.0
	return {"k": k, "o": o}

func _draw_field() -> void:
	var g := _geom()
	var k: float = g.k
	var o: Vector2 = g.o
	var c := field
	if shake > 0.0:
		o += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 9.0 * k * (shake / 0.4)
	# _draw_backdrop(c, o, k)  # the full-screen Fx shader sky replaces the boxed backdrop
	# Torch light pools sit behind the scaffold.
	for tp in TORCHES:
		var lp: Vector2 = o + Vector2(tp[0], BcEngine.y_at(tp[1], tp[0]) - 60) * k
		Fx.draw_glow(c, lp, 170.0 * k * (1.0 + 0.06 * sin(anim_t * 9.0 + tp[0])), Color(FLAME, 0.38))
	# Girders: a top and bottom rail with zig-zag bracing.
	for i in BcEngine.FLOORS + 1:
		_draw_girder(c, o, k, i)
	for l in engine.ladders:
		_draw_ladder(c, o, k, l)
	_draw_torches(c, o, k)
	# Oil drum, bottom left: a riveted iron drum with a fire roaring out of it.
	var drum := o + Vector2(26, BcEngine.y_at(0, 26) - 4) * k
	Fx.draw_glow(c, drum + Vector2(0, -60) * k, 70.0 * k, Color(FLAME, 0.35))
	var dr := Rect2(drum + Vector2(-20, -50) * k, Vector2(40, 50) * k)
	c.draw_rect(dr, Color("2a3550"))
	c.draw_rect(Rect2(dr.position, Vector2(12, 50) * k), Color("3c4a6c"))
	c.draw_rect(Rect2(dr.position + Vector2(28, 0) * k, Vector2(12, 50) * k), Color("1c2438"))
	for yy in [6.0, 25.0, 44.0]:
		c.draw_line(dr.position + Vector2(0, yy) * k, dr.position + Vector2(40, yy) * k, Color("8a94a8"), 2.5 * k)
	for f in 3:
		var fxx := (f - 1) * 11.0
		var fh := 18.0 + sin(anim_t * 12.0 + f * 2.0) * 7.0
		c.draw_colored_polygon(PackedVector2Array([drum + Vector2(fxx - 8, -50) * k, drum + Vector2(fxx, -50 - fh) * k, drum + Vector2(fxx + 8, -50) * k]), Color("ff5a1a"))
		c.draw_colored_polygon(PackedVector2Array([drum + Vector2(fxx - 4, -50) * k, drum + Vector2(fxx, -50 - fh * 0.55) * k, drum + Vector2(fxx + 4, -50) * k]), Color("ffe080"))
	# The doll at the top and the King.
	var dp := o + Vector2(420, BcEngine.y_at(BcEngine.GOAL, 420)) * k
	Fx.draw_glow(c, dp + Vector2(0, -36) * k, 60.0 * k * (1.0 + 0.1 * sin(anim_t * 3.0)), Color(DOLL, 0.35))
	_draw_doll(c, dp, k)
	if fmod(anim_t, 2.0) < 1.2:
		HomeKit.glow_text(c, dp + Vector2(0, -78) * k, tr("Help!").to_upper(), int(24 * k), DOLL)
	_draw_king(c, o + Vector2(BcEngine.KING_X, BcEngine.y_at(BcEngine.FLOORS - 1, BcEngine.KING_X)) * k, k)
	if not engine.hammer.is_empty():
		var hp: Vector2 = o + Vector2(engine.hammer.x, BcEngine.y_at(engine.hammer.floor, engine.hammer.x) - 22) * k
		Fx.draw_glow(c, hp, 34.0 * k * (1.0 + 0.2 * sin(anim_t * 5.0)), Color(1.0, 0.95, 0.7, 0.45))
		_draw_hammer(c, hp + Vector2(0, sin(anim_t * 3.0) * 3.0) * k, k, -0.6 + sin(anim_t * 3.0) * 0.2)
	for b in engine.barrels:
		if b.mode != "ladder" and b.mode != "fall":
			c.draw_rect(Rect2(o + Vector2(b.x - 12, b.y - 2) * k, Vector2(24, 4) * k), Color(0, 0, 0, 0.3))
		_draw_barrel(c, o + Vector2(b.x, b.y - BcEngine.BARREL_R) * k, k, b.spin, b.mode == "ladder", b.get("fast", false))
	for fb in engine.fireballs:
		Fx.draw_glow(c, o + Vector2(fb.x, fb.y - 12) * k, 44.0 * k, Color(1.0, 0.45, 0.1, 0.5))
		_draw_fireball(c, o + Vector2(fb.x, fb.y) * k, k)
	if engine.hammer_t > 0.0:
		Fx.draw_glow(c, o + Vector2(engine.px, engine.py - 22) * k, 52.0 * k, Color(1.0, 0.9, 0.5, 0.25 + 0.1 * sin(anim_t * 12.0)))
	if engine.state != "dead" or fmod(anim_t, 0.2) < 0.1:
		if engine.mode != "climb":
			var gy := BcEngine.y_at(engine.pfloor, engine.px)
			var air := clampf((gy - engine.py) / 80.0, 0.0, 1.0)
			c.draw_rect(Rect2(o + Vector2(engine.px - 10 * (1.0 - air * 0.5), gy - 2) * k, Vector2(20 * (1.0 - air * 0.5), 4) * k), Color(0, 0, 0, 0.35 * (1.0 - air * 0.6)))
		_draw_hero(c, o + Vector2(engine.px, engine.py) * k, k)
	Fx.draw(c, fx, o, k)
	# Bonus counter, top right.
	var font := ThemeDB.fallback_font
	var bx := o + Vector2(BcEngine.W - 150, 40) * k
	var low: bool = engine.bonus <= 1000
	var plate := Rect2(bx, Vector2(136, 62) * k)
	c.draw_rect(Rect2(plate.position + Vector2(0, 4) * k, plate.size), Color(0, 0, 0, 0.4))
	c.draw_rect(plate, Color(0.18, 0.1, 0.05, 0.9))
	c.draw_rect(plate, Color("ff4a5a") if low and fmod(anim_t, 0.6) < 0.3 else Color("c98a3a"), false, 2.0 * k)
	c.draw_string(font, bx + Vector2(0, 20) * k, tr("Bonus").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 136 * k, int(15 * k), Color("e0b070"))
	c.draw_string(font, bx + Vector2(0, 45) * k, str(engine.bonus), HORIZONTAL_ALIGNMENT_CENTER, 136 * k, int(26 * k), Color("ff6a5a") if low else Color("fff2d0"))
	var frac := clampf(float(engine.bonus) / BcEngine.BONUS_START, 0.0, 1.0)
	c.draw_rect(Rect2(bx + Vector2(10, 52) * k, Vector2(116, 5) * k), Color(0, 0, 0, 0.5))
	c.draw_rect(Rect2(bx + Vector2(10, 52) * k, Vector2(116 * frac, 5) * k), Color("ff6a5a") if low else Color("ffc83c"))
	if engine.hammer_t > 0.0:
		c.draw_string(font, o + Vector2(BcEngine.W - 150, 116) * k, "🔨 %d" % ceili(engine.hammer_t), HORIZONTAL_ALIGNMENT_CENTER, 136 * k, int(22 * k), BARREL)
	if banner != "":
		# Pops in with an overshoot on a dark ribbon.
		var pop := clampf(banner_t / 0.25, 0.0, 1.0)
		var sc := lerpf(0.4, 1.0, ease(pop, -2.2))
		var bc := o + Vector2(BcEngine.W / 2.0, BcEngine.H * 0.45) * k
		var bcol: Color = HomeKit.LIME if engine.state == "won" else (Color("ffc83c") if engine.state == "play" else HomeKit.PINK)
		c.draw_rect(Rect2(bc - Vector2(BcEngine.W * 0.5, 44 * sc) * k, Vector2(BcEngine.W, 88 * sc) * k), Color(0.06, 0.03, 0.02, 0.6 * pop))
		c.draw_line(bc - Vector2(BcEngine.W * 0.5, 44 * sc) * k, bc + Vector2(BcEngine.W * 0.5, -44 * sc) * k, Color(bcol, 0.7 * pop), 2.0)
		c.draw_line(bc - Vector2(BcEngine.W * 0.5, -44 * sc) * k, bc + Vector2(BcEngine.W * 0.5, 44 * sc) * k, Color(bcol, 0.7 * pop), 2.0)
		HomeKit.glow_text(c, bc + Vector2(0, 4) * k, banner, int(44 * k * sc), bcol)
	if flash > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, field.size), Color(1, 1, 1, 0.35 * flash))

func _draw_backdrop(c: CanvasItem, o: Vector2, k: float) -> void:
	var sz := Vector2(BcEngine.W, BcEngine.H) * k
	var bands := 14
	for i in bands:
		var t := float(i) / (bands - 1)
		c.draw_rect(Rect2(o + Vector2(0, sz.y * i / bands), Vector2(sz.x, sz.y / bands + 1.0)), Color("0a1030").lerp(Color("1c2a5a"), t))
	if stars.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 9
		for i in 40:
			stars.append([r.randf(), r.randf() * 0.55, r.randf() * TAU])
	for st in stars:
		var tw := 0.4 + 0.6 * absf(sin(anim_t * 1.5 + st[2]))
		c.draw_rect(Rect2(o + Vector2(st[0] * sz.x, st[1] * sz.y), Vector2(2, 2) * maxf(k, 1.0)), Color(0.85, 0.92, 1.0, 0.3 + 0.5 * tw))
	# A crescent moon.
	var mp := o + Vector2(sz.x * 0.82, sz.y * 0.1)
	c.draw_circle(mp, 30.0 * k, Color("cfe8ff"))
	c.draw_circle(mp + Vector2(12, -6) * k, 27.0 * k, Color("0e1640"))
	# Mountains and a far town with lit windows.
	var ridge := PackedVector2Array([o + Vector2(0, 800) * k, o + Vector2(120, 700) * k, o + Vector2(260, 770) * k, o + Vector2(400, 690) * k,
			o + Vector2(560, 760) * k, o + Vector2(720, 710) * k, o + Vector2(720, 1040) * k, o + Vector2(0, 1040) * k])
	c.draw_colored_polygon(ridge, Color("0b1233"))
	for i in 26:
		var tx := 30.0 + i * 26.0
		var ty := 900.0 + sin(i * 12.9) * 40.0
		c.draw_rect(Rect2(o + Vector2(tx, ty) * k, Vector2(3, 3) * k), Color(FLAME, 0.5 + 0.3 * sin(anim_t * 2.0 + i)))

const TORCHES := [[24.0, 1], [696.0, 2], [24.0, 3], [696.0, 4]]

func _draw_torches(c: CanvasItem, o: Vector2, k: float) -> void:
	for tp in TORCHES:
		var base: Vector2 = o + Vector2(tp[0], BcEngine.y_at(tp[1], tp[0]) - 6) * k
		c.draw_line(base, base + Vector2(0, -44) * k, WOOD_DARK, 6.0 * k)
		c.draw_line(base + Vector2(-1, 0) * k, base + Vector2(-1, -44) * k, WOOD_LIGHT, 2.0 * k)
		c.draw_rect(Rect2(base + Vector2(-6, -48) * k, Vector2(12, 6) * k), Color("8a94a8"))
		var fl := 1.0 + 0.25 * sin(anim_t * 14.0 + tp[0] + tp[1] * 3.0)
		var tip := base + Vector2(0, -46) * k
		Fx.draw_glow(c, tip + Vector2(0, -10) * k, 40.0 * k * fl, Color(FLAME, 0.55))
		# an ember drifting up from each torch
		var et := fmod(anim_t * 0.7 + tp[0] * 0.01 + tp[1] * 0.37, 1.0)
		c.draw_rect(Rect2(tip + Vector2(sin(et * 9.0 + tp[1]) * 6.0, -30.0 - et * 60.0) * k, Vector2(2, 2) * k), Color(FLAME, 1.0 - et))
		c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-8, 0) * k, tip + Vector2(0, -26 * fl) * k, tip + Vector2(8, 0) * k]), FLAME)
		c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, 0) * k, tip + Vector2(0, -14 * fl) * k, tip + Vector2(4, 0) * k]), Color("fff0a0"))

func _draw_girder(c: CanvasItem, o: Vector2, k: float, i: int) -> void:
	var x0 := BcEngine.floor_x0(i)
	var x1 := BcEngine.floor_x1(i)
	var a := o + Vector2(x0, BcEngine.y_at(i, x0)) * k
	var b := o + Vector2(x1, BcEngine.y_at(i, x1)) * k
	var t := Vector2(0, 14) * k
	# Supports first (behind the planks): posts every ~140 units and a cross brace.
	var n := maxi(1, int((x1 - x0) / 140.0))
	for j in n + 1:
		var f := float(j) / n
		var top := a.lerp(b, f) + t
		c.draw_line(top, top + Vector2(0, 90) * k, WOOD_DARK, 6.0 * k)
		if j < n:
			var nxt := a.lerp(b, float(j + 1) / n) + t
			c.draw_line(top, nxt + Vector2(0, 70) * k, Color(WOOD_DARK, 0.8), 3.0 * k)
	# soft shadow under the beam, then the beam: lit top half, darker lower half
	c.draw_colored_polygon(PackedVector2Array([a + t, b + t, b + t * 1.7, a + t * 1.7]), Color(0, 0, 0, 0.3))
	c.draw_colored_polygon(PackedVector2Array([a, b, b + t, a + t]), WOOD)
	c.draw_colored_polygon(PackedVector2Array([a, b, b + t * 0.45, a + t * 0.45]), WOOD.lerp(WOOD_LIGHT, 0.45))
	c.draw_line(a, b, GIRDER if skin == "voodoo" else Color("e0a860"), 2.0 * k)
	c.draw_line(a + t, b + t, WOOD_DARK, 2.0 * k)
	var np := int((x1 - x0) / 30.0)
	for j in np + 1:
		var p := a.lerp(b, float(j) / np)
		c.draw_line(p + Vector2(0, 1) * k, p + t, Color(WOOD_DARK, 0.7), 1.5 * k)
		if j % 3 == 0:
			c.draw_rect(Rect2(p + Vector2(-1.5, 5) * k, Vector2(3, 3) * k), Color("9aa4b8"))

func _draw_ladder(c: CanvasItem, o: Vector2, k: float, l: Dictionary) -> void:
	var top := BcEngine.y_at(l.hi, l.x) + 14.0
	var bottom := BcEngine.y_at(l.lo, l.x)
	for side in [-11.0, 11.0]:
		c.draw_line(o + Vector2(l.x + side + 1.5, top) * k, o + Vector2(l.x + side + 1.5, bottom) * k, Color(0, 0, 0, 0.35), 3.0 * k)
		c.draw_line(o + Vector2(l.x + side, top) * k, o + Vector2(l.x + side, bottom) * k, ROPE, 3.0 * k)
	var y := top + 10.0
	while y < bottom - 4.0:
		c.draw_line(o + Vector2(l.x - 11, y + 1.5) * k, o + Vector2(l.x + 11, y + 1.5) * k, Color(WOOD_DARK, 0.8), 2.0 * k)
		c.draw_line(o + Vector2(l.x - 11, y) * k, o + Vector2(l.x + 11, y) * k, WOOD_LIGHT, 3.0 * k)
		y += 16.0

func _draw_barrel(c: CanvasItem, p: Vector2, k: float, spin: float, side_on: bool, fast: bool = false) -> void:
	var r := BcEngine.BARREL_R * k
	if skin == "voodoo" and not side_on:   # rolling skulls; fast ones are red
		_dot(c, p, r * 1.5, Color(Color("ff3a2a") if fast else GIRDER, 0.35))
		c.draw_set_transform(p, spin, Vector2.ONE)
		c.draw_texture_rect(_skull_tex(), Rect2(Vector2(-r, -r) * 1.15, Vector2(r, r) * 2.3), false, Color("ff8a7a") if fast else Color("f0e6ff"))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if side_on:
		# Coming down a ladder: seen from the side, a squat wooden drum.
		var rc := Rect2(p - Vector2(r * 1.2, r * 0.9), Vector2(r * 2.4, r * 1.8))
		c.draw_rect(rc, WOOD_LIGHT)
		c.draw_rect(rc, WOOD_DARK, false, 1.5 * k)
		c.draw_line(p + Vector2(-r * 1.2, -r * 0.45), p + Vector2(r * 1.2, -r * 0.45), Color("8a94a8"), 2.0 * k)
		c.draw_line(p + Vector2(-r * 1.2, r * 0.45), p + Vector2(r * 1.2, r * 0.45), Color("8a94a8"), 2.0 * k)
		return
	c.draw_circle(p, r + 1.5 * k, WOOD_DARK)
	c.draw_circle(p, r, Color("c8402a") if fast else WOOD_LIGHT)   # fast barrels are red
	c.draw_circle(p, r * 0.62, Color("902a1a") if fast else Color("8a5a2b"))
	if fast:
		c.draw_line(p + Vector2(-r * 2.2, 0), p + Vector2(-r * 1.2, 0), Color(FLAME, 0.6), 2.0 * k)
	for j in 2:
		var d := Vector2.RIGHT.rotated(spin + j * PI / 2.0) * r * 0.95
		c.draw_line(p - d, p + d, Color(WOOD_DARK, 0.9), 1.6 * k)
	c.draw_circle(p, r * 0.18, Color("8a94a8"))
	c.draw_line(p + Vector2(-r * 0.75, -r * 0.3), p + Vector2(-r * 0.3, -r * 0.75), Color(1, 0.9, 0.7, 0.45), 1.6 * k)   # rim highlight

func _draw_hero(c: CanvasItem, feet: Vector2, k: float) -> void:
	# Landing squash (drawing only: the hitbox is the engine's): squash the canvas around the feet.
	if squash > 0.0:
		var sq := 0.18 * squash
		c.draw_set_transform(feet * (Vector2.ONE - Vector2(1.0 + sq, 1.0 - sq)), 0.0, Vector2(1.0 + sq, 1.0 - sq))
	_draw_hero_body(c, feet, k)
	if squash > 0.0:
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_hero_body(c: CanvasItem, feet: Vector2, k: float) -> void:
	var f: int = engine.facing
	var look_ := _outfit()
	var legs := sin(engine.walk_t * 14.0) * 7.0
	var hip := feet + Vector2(0, -15) * k
	var neck := feet + Vector2(0, -30) * k
	var head := feet + Vector2(0, -38) * k
	var lw := 4.0 * k
	if engine.mode == "climb":
		c.draw_line(hip, feet + Vector2(-7, legs * 0.3) * k, look_[4], lw)
		c.draw_line(hip, feet + Vector2(7, -legs * 0.3) * k, look_[4], lw)
		c.draw_line(neck, neck + Vector2(-10, -10 + legs) * k, SKIN, 3.0 * k)
		c.draw_line(neck, neck + Vector2(10, -10 - legs) * k, SKIN, 3.0 * k)
	else:
		var air: bool = engine.mode == "air"
		c.draw_line(hip, feet + Vector2(legs if not air else 8, 0) * k, look_[4], lw)
		c.draw_line(hip, feet + Vector2(-legs if not air else -6.0, -6.0 if air else 0.0) * k, look_[4], lw)
		c.draw_line(neck, neck + Vector2(f * 10, 8 - (8 if air else 0)) * k, SKIN, 3.0 * k)
		c.draw_line(neck, neck + Vector2(-f * 8, 10) * k, SKIN, 3.0 * k)
	c.draw_line(hip, neck, look_[3], 8.0 * k)
	c.draw_circle(head, 7.0 * k, SKIN)
	c.draw_circle(head + Vector2(f * 3, -1) * k, 1.4 * k, Color(0.05, 0.05, 0.1))
	# Blue helmet.
	c.draw_colored_polygon(PackedVector2Array([head + Vector2(-8, -1) * k, head + Vector2(-6, -8) * k, head + Vector2(0, -10) * k, head + Vector2(6, -8) * k, head + Vector2(8, -1) * k]), look_[1])
	c.draw_line(head + Vector2(-8, -1) * k, head + Vector2(8 + f * 3, -1) * k, look_[2], 2.0 * k)
	if engine.hammer_t > 0.0:
		var swing := -1.4 + absf(sin(anim_t * 10.0)) * 1.6
		_draw_hammer(c, neck + Vector2(f * 10, -4) * k + Vector2(f * 18, -16).rotated(swing * f) * k, k, swing * f)

func _draw_hammer(c: CanvasItem, p: Vector2, k: float, a: float) -> void:
	var d := Vector2(0, 16).rotated(a) * k
	c.draw_line(p, p + d, WOOD_LIGHT, 3.0 * k)
	var hd := Vector2(10, 0).rotated(a) * k
	c.draw_line(p - hd, p + hd, Color("b8c0d0"), 7.0 * k)

func _draw_king(c: CanvasItem, feet: Vector2, k: float) -> void:
	var bob := sin(anim_t * 4.0) * 3.0 * k
	var body := feet + Vector2(0, -46) * k + Vector2(0, bob)
	var pts := PackedVector2Array()
	for j in 12:
		var a := TAU * j / 12.0
		pts.append(body + Vector2(cos(a) * 36, sin(a) * 32) * k)
	c.draw_colored_polygon(pts, OGRE)
	c.draw_polyline(pts + PackedVector2Array([pts[0]]), OGRE.lightened(0.35), 2.0 * k, true)
	var head := body + Vector2(0, -44) * k
	var skull := skin == "voodoo"
	if skull:
		_dot(c, head, 40 * k, Color(GIRDER, 0.35))
		c.draw_texture_rect(_skull_tex(), Rect2(head - Vector2(28, 26) * k, Vector2(56, 56) * k), false, Color("f0e6ff"))
	else:
		c.draw_circle(head, 22 * k, OGRE.lightened(0.1))
	for s in [-1, 1]:
		var e := head + Vector2(s * 8, -3) * k
		if not skull:
			c.draw_circle(e, 4.0 * k, Color("ffe23a"))
			c.draw_circle(e + Vector2(0, 1) * k, 1.6 * k, Color(0.1, 0.0, 0.1))
		# Horns, tusks and arms (raised when a barrel is about to fly).
		c.draw_colored_polygon(PackedVector2Array([head + Vector2(s * 12, -14) * k, head + Vector2(s * 26, -36) * k, head + Vector2(s * 20, -10) * k]), Color("f0e6c8"))
		if not skull:
			c.draw_colored_polygon(PackedVector2Array([head + Vector2(s * 8, 8) * k, head + Vector2(s * 11, 18) * k, head + Vector2(s * 4, 10) * k]), Color("f4f0e0"))
		var arm_up: bool = engine.throw_warn() or fmod(anim_t, 1.0) < 0.15   # arms go up just before a throw
		c.draw_line(body + Vector2(s * 30, -12) * k, body + Vector2(s * 46, -40 if arm_up else 12) * k, OGRE.darkened(0.1), 11.0 * k)
	if not skull:
		c.draw_line(head + Vector2(-8, 11) * k, head + Vector2(8, 11) * k, Color(0.15, 0.0, 0.15), 3.0 * k)

## A wandering fireball: a flickering flame with a hot white core.
func _draw_fireball(c: CanvasItem, feet: Vector2, k: float) -> void:
	var fl := 1.0 + 0.2 * sin(anim_t * 18.0 + feet.x)
	var ctr := feet + Vector2(0, -12) * k
	c.draw_circle(ctr, 22.0 * k, Color(FLAME, 0.15))
	c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-11, 4) * k, ctr + Vector2(-6, -8) * k, ctr + Vector2(0, -26 * fl) * k, ctr + Vector2(7, -8) * k, ctr + Vector2(11, 4) * k, ctr + Vector2(0, 12) * k]), Color("ff5a1a"))
	c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-6, 4) * k, ctr + Vector2(0, -14 * fl) * k, ctr + Vector2(6, 4) * k, ctr + Vector2(0, 9) * k]), FLAME)
	c.draw_circle(ctr + Vector2(0, 2) * k, 3.5 * k, Color("fff0a0"))
	for sd in [-1, 1]:
		c.draw_circle(ctr + Vector2(sd * 4, -1) * k, 1.3 * k, Color(0.15, 0.0, 0.0))

func _draw_doll(c: CanvasItem, feet: Vector2, k: float) -> void:
	var head := feet + Vector2(0, -44) * k
	var body := PackedVector2Array([feet + Vector2(-14, -28) * k, feet + Vector2(14, -28) * k, feet + Vector2(10, -4) * k, feet + Vector2(-10, -4) * k])
	c.draw_colored_polygon(body, Color(DOLL, 0.15))
	HomeKit.glow_polyline(c, body, DOLL, 1.8, true)
	HomeKit.glow_circle(c, head, 13 * k, DOLL, 1.8, 0.15)
	for s in [-1, 1]:
		var e := head + Vector2(s * 5, -2) * k
		c.draw_line(e - Vector2(3, 3) * k, e + Vector2(3, 3) * k, HomeKit.WHITE, 1.4)
		c.draw_line(e - Vector2(-3, 3) * k, e + Vector2(-3, 3) * k, HomeKit.WHITE, 1.4)
		HomeKit.glow_line(c, feet + Vector2(s * 14, -26) * k, feet + Vector2(s * 24, -36 - sin(anim_t * 6.0) * 6) * k, DOLL, 1.6)
	HomeKit.glow_line(c, head + Vector2(6, -6) * k, head + Vector2(20, -22) * k, HomeKit.WHITE, 1.2)
	c.draw_circle(head + Vector2(20, -22) * k, 3 * k, HomeKit.GOLD)

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 170.0, 1.3)
	var o := c.size / 2.0
	for i in 3:
		var y := -40.0 + i * 50.0
		var sl := 10.0 if i % 2 == 0 else -10.0
		var a := o + Vector2(-150, y - sl) * k
		var b := o + Vector2(150, y + sl) * k
		HomeKit.glow_line(c, a, b, GIRDER, 2.0)
		HomeKit.glow_line(c, a + Vector2(0, 9) * k, b + Vector2(0, 9) * k, GIRDER, 1.2)
	for x in [-60.0, 80.0]:
		var lx: float = o.x + x * k
		HomeKit.glow_line(c, Vector2(lx - 8 * k, o.y - 30 * k), Vector2(lx - 8 * k, o.y + 60 * k), LADDER, 1.4)
		HomeKit.glow_line(c, Vector2(lx + 8 * k, o.y - 30 * k), Vector2(lx + 8 * k, o.y + 60 * k), LADDER, 1.4)
	_draw_barrel(c, o + Vector2(40, -64) * k, k * 1.2, 0.5, false)
	_draw_barrel(c, o + Vector2(-100, 8) * k, k * 1.2, 1.2, false)
	_draw_king(c, o + Vector2(-110, -50) * k, k * 0.8)

# ---------- pause / save ----------

func _on_pause() -> void:
	move_l = false
	move_r = false
	up = false
	down = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## Score, level and lives; Resume restarts the level from the bottom.
func _save_game() -> void:
	if not started or engine.state == "over":
		return
	if engine.state == "dead" and engine.lives <= 0:   # left during the last lost life: that game is over (it used to come back with a life)
		after = 0.0
		engine.next()
		_game_over()
		return
	var lives: int = engine.lives
	var level: int = engine.level
	if engine.state == "won":
		level += 1
	SaveUtil.write(SAVE_PATH, {"score": engine.score, "level": level, "lives": maxi(1, lives), "diff": engine.diff, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Score: %d") % int(d.get("score", 0)) + "   ·   " + tr("Level %d") % int(d.get("level", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_new_game(1)
		return
	engine.reset(int(d.get("diff", 1)))
	helped = bool(d.get("helped", false))
	engine.score = int(d.get("score", 0))
	engine.level = maxi(1, int(d.get("level", 1)))
	engine.lives = clampi(int(d.get("lives", 3)), 1, 3)
	engine.new_level()
	_begin()

## Skins (kit calls this; it wins over the kit's old "retro" screen filter, which flattened the
## glows and the painted wood to 8 flat colours). Classic = the full-colour night scaffold;
## Voodoo = the same scene under a neon, near-black sky with magenta beam edges.
var skin := "classic"

func _set_skin(name: String) -> void:
	skin = name
	if bg and bg.material:
		bg.material.set_shader_parameter("neon", 1.0 if name == "voodoo" else 0.0)
	if field:
		field.queue_redraw()

func _current_skin() -> String:
	return skin

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## The hub's shared music library (Music autoload, apps from v0.33; older
## ones play no music).
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)


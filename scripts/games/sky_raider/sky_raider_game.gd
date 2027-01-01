extends Control

## Sky Raider: a vertical-scrolling neon shooter. Slide your fighter with
## a finger anywhere on the screen; it fires on its own. Grab P to power up
## the guns, B for bombs, and take down each stage's battleship.

const SrEngine = preload("res://scripts/games/sky_raider/sky_raider_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/sky_raider/menu_styles.gd")
## Carousel-standard menus (menu-redesign skill, 2026-12-13): games/sky_raider/MENU_MAP.md.
const Carousel = preload("res://scripts/games/sky_raider/sky_raider_carousel.gd")
const HomeKit = preload("res://scripts/games/sky_raider/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SoundLib = preload("res://scripts/games/sky_raider/sound_lib.gd")
const HELP := preload("res://scripts/games/sky_raider/sky_raider_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://sky_raider_save.json"
## RELOADED mode (owner 2026-12-02): the 3D run, sky_raider_reloaded.gd (neon city since 2026-12-13).
const Reloaded = preload("res://scripts/games/sky_raider/sky_raider_reloaded.gd")
const ROCK := Color("ff8a3a")   # Reloaded: its Landing buttons

const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const PLAYER := Color("29e6ff")
## The colour code (owner 2026-12-26: "hard to tell what is what, and what to avoid"), the same in Classic
## and RELOADED; nothing in the scenery may use these colours:
##   red = hurts you (planes, turrets, bullets, laser) · yellow edge = solid, steer round it
##   green = grab it · cyan / white = you and your shots · dim blue / violet = scenery.
## Until then: planes green, bullets the pink of the signs, turrets and rocks both purple.
const DART := Color("ff3b30")      # the laser and the battleship's guns
const TURRET := Color("ff3b30")
const BOMBER := Color("ffae2b")    # the bomb button
const SHOT := Color("5ad8ff")
const BULLET := Color("ff2418")
const LAND := Color("ffd21f")      # solid rock: its edge
const GOOD := Color("3dff7a")      # P, B, 1UP
const ENEMY_RED := Color("ff4a3a")
const BLAST := Color("b9d4ff")     # explosions: pale, never the red of a bullet
## Each stage's battleship has its own colour (it gets tougher every time). No cyan (you) or green (pick-ups).
const BOSS_COLORS := [Color("ff8a2b"), Color("ff3b8a"), Color("ff5a3c"), Color("ff3b3b"), Color("ff6ad0"), Color("ffae2b")]
const STEER := 1.3
const PAUSE_AFTER := 2.0

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var keys: Dictionary = {}
var after: float = 0.0
var banner := ""
var banner_t: float = 0.0
var sparks: Array = []   # [world pos, vel, life, color]
var flash_t: float = 0.0
var anim_t: float = 0.0
var nebula: ImageTexture
var stars: Array = []   # [x 0..1, y 0..1, depth 0.2..1]

var field: Control
var score_label: Label
var hud_label: Label
var power_label: Label
var bomb_btn: Button
var end_dialog: Control
var reloaded := false   # this run is the RELOADED neon-city run (the canyon until 2026-12-13)
var rl                  # Reloaded renderer
var streaks: Array = [] # Reloaded anamorphic streaks: [pos, life, size, color]
var engine_loop: AudioStreamPlayer

func _ready() -> void:
	preload("res://scripts/games/sky_raider/sky_raider_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = SrEngine.new()
	engine.reset(1)
	_make_nebula()
	_build_ui()
	# Get the first stage's and the battleship's music ready while Home shows.
	_music("prepare", "lively", 0)
	_music("prepare", "techno", 0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var backdrop := HomeKit.backdrop()
	add_child(backdrop)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	# pause_btn.text = "⏸"
	# 2026-12-22 (re-audit, §19f): the emoji came out as a boxed blue tile; two drawn bars, no box.
	pause_btn.flat = true
	pause_btn.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		pause_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	pause_btn.draw.connect(_draw_pause.bind(pause_btn))
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	hud_label = Label.new()
	hud_label.custom_minimum_size = Vector2(170, 64)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hud_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", PLAYER.lerp(Color.WHITE, 0.7))
	score_label.add_theme_color_override("font_outline_color", Color(PLAYER, 0.5))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(150, 0)
	bar.add_child(spacer)

	var fm := MarginContainer.new()
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_left", 6)
	fm.add_theme_constant_override("margin_right", 6)
	root.add_child(fm)
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	fm.add_child(field)
	rl = Reloaded.new()
	add_child(rl)
	rl.setup(self, backdrop, field, engine)

	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 26)
	cm.add_theme_constant_override("margin_top", 6)
	cm.add_theme_constant_override("margin_left", 16)
	cm.add_theme_constant_override("margin_right", 16)
	root.add_child(cm)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	cm.add_child(row)
	power_label = HomeKit.label("", 24, SHOT, false, false)
	power_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(power_label)
	bomb_btn = HomeKit.neon_button("", BOMBER, 28, 88)
	bomb_btn.custom_minimum_size.x = 220
	bomb_btn.focus_mode = Control.FOCUS_NONE
	bomb_btn.set_meta("sfx", "")
	bomb_btn.pressed.connect(_on_bomb)
	row.add_child(bomb_btn)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_bare_dialog(end_dialog)
	_find_over_buttons()
	_add_pad()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in DIFF_NAMES.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "diff",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	for i in DIFF_NAMES.size():
		modes.append({"text": "🔥 RELOADED", "sub": DIFF_NAMES[i], "row": "reloaded", "key": "reloaded_%d" % i,
			"color": ROCK, "action": _new_game.bind(i, true)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S6 Stone Slabs; colours complementary orange/blue.
		# Was "landing": "slabs", "landing_style": MenuStyles until 2026-12-13; now the carousel
		# standard (sky_raider_carousel.gd, menu-redesign skill).
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_font": "res://games/sky_raider/title.ttf",
		"title_colors": [Color("ff8a1e"), Color("2e8bff")],
		"landing_colors": [Color("04102a"), Color("0c2450")],
		"menu_color": Color("ff8a1e"),
		"landing_art": true,
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "jet", "play_color": Color("4ab8ff"),  # STANDARDS §9.8a
		"accent": PLAYER,
		"solo_heading": "Take off",
		"subtitle": "Slide to dodge, the guns fire themselves. Power up and sink the battleship.",
		"logo": _draw_home_logo,
		"art": "res://games/sky_raider/landing_bg.jpg",
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		# (until 2026-12-23: "helps": [{"text": "❤ Extra life", "how": "Gives you one more life, right now.", "action": _help_life}])
		# The one help is a Continue on the game-over card (money model, owner 2026-12-23), not in the pause menu.
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "When your last life is lost, fly on with one more life. Once a run. Your records keep the score from before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # beside the score, above the field
	add_child(drawer)

## Two drawn bars for Pause (no box, §19f), with a dark outline so they read over any backdrop.
func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx - 2.0, c.y - 16.0, 10.0, 32.0), Color(0, 0, 0, 0.55))
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0), PLAYER.lerp(Color.WHITE, 0.7))

## Game-over card (§19f): only the first button (Play Again) keeps its box; Home, and anything the
## app adds later, is bare text.
func _bare_dialog(dialog: Control) -> void:
	var n: Node = dialog  # UI.build_dialog: overlay > centre > panel > box
	for _i in 3:
		if n == null or n.get_child_count() == 0:
			return
		n = n.get_child(0)
	var box := n as VBoxContainer
	if box == null:
		return
	_bare_dialog_buttons(box)
	box.child_entered_tree.connect(_on_dialog_child.bind(box))

func _on_dialog_child(_c: Node, box: VBoxContainer) -> void:
	_bare_dialog_buttons.call_deferred(box)

func _bare_dialog_buttons(box: VBoxContainer) -> void:
	if not is_instance_valid(box):
		return
	var first := true
	for c in box.get_children():
		if c is Button:
			if not first and not c.has_meta("sk_bare"):
				c.set_meta("sk_bare", true)
				HomeKit.bare_button(c, Color(0.8, 0.95, 1.0))
			first = false

## Box-count / screenshot hooks (tools/box_steps.json).
func review_play() -> void:
	home.play_now(_new_game.bind(1, true))

func review_classic() -> void:
	_new_game(1, false)

func review_over() -> void:
	engine.state = "over"
	_game_over()

## Game over with no help left, Continue tapped: the wait and the subscriber line.
func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

## The shared Pad (scripts/common/pad/, docs/claude/pad.md): a floating stick anywhere in the lower part
## of the screen steers the ship, Bomb is the A button. Older apps don't have it and keep the finger-drag.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
var touch_pad: Control = null

func _add_pad() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	touch_pad = load(PAD_PATH).new()
	touch_pad.layout_override = "stick_4"
	touch_pad.prefs_override = {"floating": true, "wide_zone": true}
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(touch_pad)
	for part in ["b", "x", "y", "pause", "info"]:
		touch_pad.set_hidden(part, true)   # this game only steers and bombs
	touch_pad.set_state("a", {"glyph": "bomb", "tint": Color(1.0, 0.4, 0.3)})
	touch_pad.button_pressed.connect(_on_pad_button)
	bomb_btn.visible = false

func _on_pad_button(id: String) -> void:
	if id == "a":
		_on_bomb()

## Pad only while a round is being played (dialogs and the Landing get every tap).
func _pad_tick() -> void:
	if touch_pad == null:
		return
	touch_pad.visible = started and engine.state == "play"
	touch_pad.set_state("a", {"sub": "×%d" % engine.bombs, "enabled": engine.bombs > 0})

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S]:
			if event.pressed:
				keys[event.keycode] = true
			else:
				keys.erase(event.keycode)
		elif event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_B):
			_on_bomb()

## The fighter follows the finger's movement (not its position), so the
## finger never hides it.
func _on_field_input(event: InputEvent) -> void:
	if not started or engine.state != "play" or touch_pad != null:
		return
	var rel := Vector2.ZERO
	if event is InputEventScreenDrag:
		rel = event.relative
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if DisplayServer.is_touchscreen_available():
			return
		rel = event.relative
	else:
		return
	engine.move(rel / _geom().k * STEER)

# ---------- game flow ----------

func _new_game(d: int, rel: bool = false) -> void:
	SaveUtil.delete(SAVE_PATH)
	helped = false
	engine.reset(d)
	reloaded = rel
	_begin()

func _restart() -> void:
	_new_game(engine.diff, reloaded)

func _begin() -> void:
	started = true
	after = 0.0
	sparks.clear()
	keys.clear()
	end_dialog.visible = false
	streaks.clear()
	rl.set_on(reloaded)
	_set_engine_roar(reloaded)
	rl.last_x = engine.pos.x
	_stage_intro()
	_update_hud()
	_stage_music()

func _stage_intro() -> void:
	if reloaded:
		rl.enter_canyon()
		_show_banner(tr("Stage %d") % engine.stage + "\n" + tr("Into the city"), 2.4)
	else:
		_show_banner(tr("Stage %d") % engine.stage)

## RELOADED: an engine roar under the synth pulse.
func _set_engine_roar(v: bool) -> void:
	if engine_loop:
		engine_loop.queue_free()
		engine_loop = null
	if v:
		engine_loop = SoundLib.loop(self, "scifi/space_engine_large", -15.0)

## Each stage has its own lively track, each battleship a techno one.
## RELOADED: a synth (techno) pulse all the way.
func _stage_music() -> void:
	_music("play", "techno" if reloaded else "lively", engine.stage - 1 + (3 if reloaded else 0))
	_music("prepare", "techno", engine.stage - 1)

func _show_banner(text: String, t: float = 2.0) -> void:
	banner = text
	banner_t = t

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Stage %d") % engine.stage + "\n" + "▲".repeat(maxi(0, engine.lives))
	power_label.text = tr("Guns") + " " + "■".repeat(engine.power) + "□".repeat(SrEngine.MAX_POWER - engine.power)
	bomb_btn.text = "💣 " + tr("Bomb") + " ×%d" % engine.bombs
	bomb_btn.disabled = engine.bombs <= 0

func _on_bomb() -> void:
	if started and engine.bomb():
		SoundLib.play(self, "scifi/low_frequency_explosion")
		flash_t = 0.4
		if reloaded:
			rl.boom(0.7)
			_streak(engine.pos, 1.6, BLAST)
		for i in 70:
			sparks.append([engine.pos, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(200, 900), randf_range(0.4, 1.0), BLAST if i % 2 else HomeKit.WHITE])
		if info:
			info.add("Bombs used")
		_update_hud()

func _process(delta: float) -> void:
	_advance(delta)
	# The 3D picture is set up after the step, so it shows the same moment as the bullets drawn over it
	# (it used to run first and trailed them by a frame).
	if started and reloaded:
		rl.tick(minf(delta, 0.05), sparks, anim_t, _boss_color())

func _advance(delta: float) -> void:
	anim_t += delta
	_pad_tick()
	if not started:
		return
	delta = minf(delta, 0.05)
	# The kit's Classic retro filter snaps colours to flat arcade tones:
	# RELOADED's 3D city plays without it.
	var rf := get_node_or_null("RetroFilter") as CanvasItem
	if rf:
		rf.visible = not reloaded
	if reloaded:
		for st in streaks:
			st[1] -= delta
		streaks = streaks.filter(func(st): return st[1] > 0.0)
	banner_t = maxf(0.0, banner_t - delta)
	flash_t = maxf(0.0, flash_t - delta)
	for s in sparks:
		s[0] += s[1] * delta
		s[1] *= 0.93
		s[2] -= delta
	sparks = sparks.filter(func(s): return s[2] > 0.0)
	if after > 0.0:
		after -= delta
		if after <= 0.0:
			engine.next()
			if engine.state == "over":
				_game_over()
				return
			_stage_intro()
			_update_hud()
			_stage_music()
		field.queue_redraw()
		return
	var kx := (1.0 if keys.has(KEY_RIGHT) or keys.has(KEY_D) else 0.0) - (1.0 if keys.has(KEY_LEFT) or keys.has(KEY_A) else 0.0)
	var ky := (1.0 if keys.has(KEY_DOWN) or keys.has(KEY_S) else 0.0) - (1.0 if keys.has(KEY_UP) or keys.has(KEY_W) else 0.0)
	if kx != 0.0 or ky != 0.0:
		engine.move(Vector2(kx, ky).normalized() * 480.0 * delta)
	elif touch_pad != null:
		engine.move(touch_pad.get_vector("move") * 480.0 * delta)   # the stick: analog speed
	var before: Array = engine.enemies.duplicate()
	var boss_p: Vector2 = engine.boss.get("p", Vector2.ZERO)
	var ev: Array = engine.step(delta)
	for e in ev:
		match e:
			"kill", "big_kill":
				if e == "big_kill":
					SoundLib.play(self, "scifi/low_frequency_explosion", -4.0)
				else:
					SoundLib.play(self, "scifi/explosion_crunch", -4.0)
				if info:
					info.add("Planes shot down")
			"hit":
				SoundLib.play(self, "scifi/impact_metal", -8.0)
			"hurt":
				SoundLib.play(self, "scifi/force_field", -2.0)
				_sfx("lose")
				_buzz()
				_burst(engine.pos, PLAYER, 40)
				flash_t = 0.25
			"crash":
				SoundLib.play(self, "scifi/impact_metal")
				_burst(engine.pos, LAND, 30)
			"power":
				_sfx("powerup")
			"bomb_item", "life":
				_sfx("pickup")
			"boss":
				_sfx("buzzer")
				_show_banner(tr("Warning: battleship!"))
				_music("play", "techno", engine.stage - 1, 1.0)
				if reloaded:
					# The towers sink: out over the bay, the swell.
					rl.reveal()
					SoundLib.play(self, "scifi/thruster_fire", -3.0)
					SoundLib.play(self, "scifi/low_frequency_explosion", -6.0)
					_show_banner(tr("Out over the bay!") + "\n" + tr("Warning: battleship!"), 2.6)
			"boss_phase":
				_sfx("buzzer")
				flash_t = 0.2
				_burst(boss_p, BLAST, 50)
			"laser":
				SoundLib.play(self, "scifi/laser_large")
			"boss_down":
				SoundLib.play(self, "scifi/low_frequency_explosion")
				_sfx("win")
				if reloaded:
					rl.boom(0.9)
					_streak(boss_p, 3.0, _boss_color())
				_burst(boss_p, BLAST, 120)
				_music("play", "lively", engine.stage, 2.0)  # the next stage's track
				if info:
					info.add("Battleships sunk")
					if not helped:
						info.high("Highest stage", engine.stage + 1)
			"clear":
				_show_banner(tr("Stage clear!"), PAUSE_AFTER)
				after = PAUSE_AFTER
			"dead":
				_show_banner(tr("Game over!"), PAUSE_AFTER)
				after = PAUSE_AFTER
				_music("stop", "", 0, 2.5)
	if "kill" in ev or "big_kill" in ev:
		for o in before:
			if not engine.enemies.has(o):
				# Pale and short (until 2026-12-26: the plane's colour + an orange fireball, which hid the bullets behind it).
				_burst(o.p, BLAST, 26 if o.kind == "bomber" else 14)
				if reloaded and o.kind == "bomber":
					_streak(o.p, 1.0, BLAST)
	if not ev.is_empty():
		_update_hud()
	field.queue_redraw()

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in n:
		sparks.append([p, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(60, 420), randf_range(0.3, 0.8), col])

## RELOADED: a lens flare stretched sideways (anamorphic streak).
func _streak(p: Vector2, size_: float, col: Color) -> void:
	streaks.append([p, 0.5, size_, col])

func _game_over() -> void:
	started = false
	_set_engine_roar(false)
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("Game over!") + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Stage %d") % engine.stage
	if helped:   # counted when the run first ended; what a Continue adds never reaches a record
		msg += "\n" + tr("Record counted before the Continue.")
	elif info:
		info.add("Games played")
		info.high("Highest stage", engine.stage)
		info.high("Best score (%s)" % DIFF_NAMES[engine.diff], engine.score)
		if reloaded:
			info.high("Best score (RELOADED)", engine.score)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	_set_over_buttons()
	end_dialog.visible = true

# ---------- Continue (the kit's help) ----------

var helped := false          # this run used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

func _find_over_buttons() -> void:
	var msg: Label = end_dialog.get_meta("message_label")
	var box := msg.get_parent()
	var bs: Array = box.get_children().filter(func(c): return c is Button)
	over_main = bs[0]
	over_second = bs[1]
	help_out = HomeKit.label("", 22, Color(0.8, 0.95, 1.0), true)
	help_out.name = "HelpOut"
	help_out.custom_minimum_size = Vector2(300, 0)
	help_out.mouse_filter = Control.MOUSE_FILTER_STOP
	help_out.visible = false
	help_out.gui_input.connect(_on_help_out_input)
	box.add_child(help_out)
	box.move_child(help_out, over_main.get_index())

func _on_help_out_input(ev: InputEvent) -> void:
	home._help_offer_input(ev)

func _can_continue() -> bool:
	return not helped and HomeKit.helps_left(home._game_id()) > 0

func _set_over_buttons() -> void:
	help_out.visible = false
	var n: int = HomeKit.helps_left(home._game_id())
	over_main.text = tr("CONTINUE") + "  ❤ %d" % n if _can_continue() else tr("Play Again")
	over_second.text = tr("Play Again") if _can_continue() else tr("❤ Continue")
	over_second.visible = not helped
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

func _help_continue() -> bool:
	if started or helped or not engine.revive():
		return false
	helped = true
	started = true
	after = 0.0
	keys.clear()
	end_dialog.visible = false
	_set_engine_roar(reloaded)
	_show_banner(tr("Back in the fight!"))
	_update_hud()
	_save_game()
	return true

# ---------- drawing ----------

func _geom() -> Dictionary:
	var k: float = minf(field.size.x / SrEngine.W, field.size.y / SrEngine.H)
	var o := (field.size - Vector2(SrEngine.W, SrEngine.H) * k) / 2.0
	return {"k": k, "o": o}

func _enemy_color(kind: String) -> Color:
	return {"dart": Color("ff5a3c"), "gunship": Color("ff4a5a"), "turret": TURRET, "bomber": Color("ff6a2b")}.get(kind, ENEMY_RED)

func _draw_field() -> void:
	var g := _geom()
	var k: float = g.k
	var o: Vector2 = g.o
	var c := field
	var s := field.size
	if not rl.on:
		_draw_space(c, k, s)
	_draw_play(c, g)

## Deep space behind the Classic run.
func _draw_space(c: CanvasItem, k: float, s: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.02, 0.05))
	# Deep space: a nebula scrolling down slowly with two layers of stars (the Landing picture).
	if nebula != null:
		var nh := s.y * 1.6
		var noff := fmod(engine.scrolled * k * 0.15, nh)
		for j in 3:
			c.draw_texture_rect(nebula, Rect2(Vector2(0, noff + (j - 1) * nh), Vector2(s.x, nh)), false, Color(0.45, 0.5, 0.9, 0.22))
	for st in stars:
		var sy := fmod(st[1] * s.y + engine.scrolled * k * st[2] * 0.6, s.y)
		var sz: float = 1.0 + st[2] * 1.6
		c.draw_rect(Rect2(Vector2(st[0] * s.x, sy), Vector2(sz, sz)), Color(0.55, 0.65, 1.0, 0.15 + st[2] * 0.25))

func _draw_play(c: CanvasItem, g: Dictionary) -> void:
	var k: float = g.k
	var o: Vector2 = g.o
	var s := field.size
	if reloaded:
		_draw_reloaded_overlay(c, k, s)
		return
	# Islands are solid (since v8): a bright rim and contour lines, like a
	# mountain seen from above. One you crashed into goes dark (harmless).
	for isl in engine.islands:
		var crashed: bool = isl.get("hit", false)
		var pts := PackedVector2Array()
		for p in isl.pts:
			pts.append(o + (isl.p + p) * k)
		c.draw_colored_polygon(pts, Color(0.04, 0.04, 0.06) if crashed else Color(0.17, 0.15, 0.13))
		if crashed:
			HomeKit.glow_polyline(c, pts, Color(0.5, 0.5, 0.6, 0.3), 2.0, true)
		else:
			HomeKit.glow_polyline(c, pts, LAND, 4.0, true)
		for ring in [0.66, 0.33]:
			var inner := PackedVector2Array()
			for p in isl.pts:
				inner.append(o + (isl.p + p * ring) * k)
			inner.append(inner[0])
			c.draw_polyline(inner, Color(LAND, 0.05 if crashed else 0.16), 1.0, true)
	# (Until 2026-12-26 each pick-up was a glowing ring in its own colour, drawn here.)
	for it in engine.items:
		_draw_item(c, o + it.p * k, 30.0 * k, it.kind)
	for e in engine.enemies:
		_draw_enemy(c, o + e.p * k, k, e)
	if not engine.boss.is_empty():
		_draw_boss(c, o + engine.boss.p * k, k, engine.boss)
	for sh in engine.shots:
		var p: Vector2 = o + sh.p * k
		HomeKit.glow_line(c, p, p - (sh.v as Vector2).normalized() * 18.0 * k, Color(SHOT, 0.6), 2.0)
	for sp in sparks:
		var p: Vector2 = o + sp[0] * k
		c.draw_line(p, p - sp[1] * 0.03 * k, Color(sp[3], clampf(sp[2] * 2.0, 0.0, 1.0) * 0.7), 2.0)
	if engine.state != "dead" and (engine.invuln <= 0.0 or fmod(anim_t, 0.16) < 0.09):
		_draw_player(c, o + engine.pos * k, k)
	# Bullets last: nothing ever covers one.
	for b in engine.bullets:
		_draw_bullet(c, o + b.p * k, BULLET_R * k)
	if flash_t > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, flash_t * 0.2))
	_draw_boss_bar(c, s)
	if banner_t > 0.0:
		HomeKit.glow_text(c, Vector2(s.x / 2.0, s.y * 0.4), banner, int(clampf(s.x / 15.0, 24, 46)), HomeKit.WHITE)

func _draw_boss_bar(c: CanvasItem, s: Vector2) -> void:
	if not engine.boss.is_empty():
		var bb := Rect2(Vector2(s.x * 0.15, 12), Vector2(s.x * 0.7, 12))
		c.draw_rect(bb, Color(1, 1, 1, 0.1))
		c.draw_rect(Rect2(bb.position, Vector2(bb.size.x * maxf(0.0, float(engine.boss.hp) / engine.boss.max), bb.size.y)), _boss_color())
		# A mark where each new phase starts.
		var phases: int = engine.boss.get("phases", 2)
		for i in range(1, phases):
			var tx := bb.position.x + bb.size.x * (1.0 - float(i) / phases)
			c.draw_line(Vector2(tx, bb.position.y - 3), Vector2(tx, bb.end.y + 3), HomeKit.WHITE, 2.0)

## RELOADED: the world is 3D (sky_raider_reloaded.gd); the field only adds
## anamorphic lens streaks, the flash, the battleship's bar and the banner.
func _draw_reloaded_overlay(c: CanvasItem, k: float, s: Vector2) -> void:
	if rl.ship.visible:
		var ep: Vector2 = rl.screen(engine.pos + Vector2(0, 30))
		var w := (70.0 + 16.0 * sin(anim_t * 30.0)) * k
		c.draw_line(ep - Vector2(w, 0), ep + Vector2(w, 0), Color(0.55, 0.95, 1.0, 0.12), 5.0 * k)
	for st in streaks:
		var sp: Vector2 = rl.screen(st[0])
		var a: float = st[1] / 0.5
		var w: float = 220.0 * st[2] * k * (1.2 - a * 0.4)
		c.draw_line(sp - Vector2(w, 0), sp + Vector2(w, 0), Color(st[3], 0.15 * a), 7.0 * k * st[2])
		c.draw_line(sp - Vector2(w * 0.7, 0), sp + Vector2(w * 0.7, 0), Color(1, 1, 1, 0.25 * a), 2.0)
	# Pick-ups, the hit dot and the bullets are drawn here, sharp and on top of the (stretched, softer) 3D
	# picture, at the exact spot the engine tests. Bullets last: nothing ever covers one.
	for it in engine.items:
		var u: float = rl.unit_px(it.p)
		if u > 0.0:
			_draw_item(c, rl.screen(it.p), maxf(30.0 * u, 15.0 * k), it.kind)
	if rl.ship.visible:
		_draw_hit_dot(c, rl.screen(engine.pos), rl.unit_px(engine.pos))
	for b in engine.bullets:
		var u: float = rl.unit_px(b.p)
		if u > 0.0:
			_draw_bullet(c, rl.screen(b.p), maxf(BULLET_R * u, 6.5 * k))
	if flash_t > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, flash_t * 0.2))
	_draw_boss_bar(c, s)
	if banner_t > 0.0:
		HomeKit.glow_text(c, Vector2(s.x / 2.0, s.y * 0.3), banner, int(clampf(s.x / 15.0, 24, 46)), HomeKit.WHITE)

## Half the size of a bullet's picture, engine units: dark rim, red ring, near-white middle. The rim makes it
## stand out on bright things, the middle on dark ones. (The part that hits is 5 units.)
const BULLET_R := 12.0
const BULLET_LAYERS := [[1.0, Color("120006")], [0.84, BULLET], [0.46, Color("fff3c4")]]
var _bullet_tex: ImageTexture

## A baked disc: one cheap textured square per bullet (each draw_circle costs ~80 us, CLAUDE.md gotcha).
func _draw_bullet(c: CanvasItem, p: Vector2, r: float) -> void:
	if _bullet_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
				var col := Color(BULLET_LAYERS[0][1], 0.0)
				for l in BULLET_LAYERS:
					var over: Color = l[1]
					var a := clampf(n / 2.0 * float(l[0]) - d, 0.0, 1.0)
					col = Color(over, a) if col.a <= 0.0 else Color(col.lerp(over, a), maxf(col.a, a))
				img.set_pixel(x, y, col)
		img.generate_mipmaps()
		_bullet_tex = ImageTexture.create_from_image(img)
	c.draw_texture_rect(_bullet_tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false)

## A pick-up: a green coin with its letter, the only green thing in the sky.
func _draw_item(c: CanvasItem, p: Vector2, r: float, kind: String) -> void:
	var beat := 1.0 + 0.08 * sin(anim_t * 8.0)
	c.draw_circle(p, r * 1.45 * beat, Color(GOOD, 0.22))
	c.draw_circle(p, r * 1.1, HomeKit.WHITE)
	c.draw_circle(p, r, Color("0b7a35"))
	var text := "1UP" if kind == "1" else kind
	var fs := int(r * (1.35 if text.length() == 1 else 0.85))
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(font, p + Vector2(-w / 2.0, font.get_ascent(fs) - font.get_height(fs) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HomeKit.WHITE)

## The only part of the fighter that can be hit: a white dot in a dark ring.
func _draw_hit_dot(c: CanvasItem, p: Vector2, k: float) -> void:
	c.draw_circle(p, 9.5 * k, Color(0.0, 0.05, 0.12, 0.85))
	c.draw_circle(p, 6.5 * k, HomeKit.WHITE)

func _draw_player(c: CanvasItem, p: Vector2, k: float) -> void:
	var pts := PackedVector2Array()
	for v in [Vector2(0, -30), Vector2(7, -10), Vector2(28, 8), Vector2(28, 14), Vector2(8, 10), Vector2(10, 24), Vector2(0, 20),
			Vector2(-10, 24), Vector2(-8, 10), Vector2(-28, 14), Vector2(-28, 8), Vector2(-7, -10)]:
		pts.append(p + v * k)
	c.draw_colored_polygon(pts, Color("0f5f8a"))
	HomeKit.glow_polyline(c, pts, PLAYER, 2.5, true)
	# White wing trim (orange until 2026-12-26) and big glowing twin engines, like the Landing picture.
	for sd in [-1.0, 1.0]:
		c.draw_line(p + Vector2(sd * 7, -10) * k, p + Vector2(sd * 28, 8) * k, HomeKit.WHITE, 2.0)
		var eng := p + Vector2(sd * 5, 22) * k
		c.draw_circle(eng, 6.0 * k, Color(PLAYER, 0.5))
		HomeKit.glow_line(c, eng, eng + Vector2(0, randf_range(14, 28)) * k, PLAYER, 3.0)
		c.draw_circle(eng, 3.0 * k, HomeKit.WHITE)
	# The hitbox: only this dot counts for bullets.
	_draw_hit_dot(c, p, k)

func _make_nebula() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 4
	noise.frequency = 0.014
	noise.seed = 21
	var img: Image = noise.get_seamless_image(144, 256)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 0.55, 0.7, 0.85, 1.0])
	grad.colors = PackedColorArray([Color("03030f"), Color("120838"), Color("3c1a8a"), Color("1d56b4"), Color("a02a9a"), Color("e0602a")])
	for y in img.get_height():
		for x in img.get_width():
			var v: float = img.get_pixel(x, y).r
			var col: Color = grad.sample(v)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf((v - 0.3) * 1.8, 0.0, 1.0)))
	nebula = ImageTexture.create_from_image(img)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 70:
		stars.append([r.randf(), r.randf(), r.randf_range(0.2, 1.0)])

func _draw_enemy(c: CanvasItem, p: Vector2, k: float, e: Dictionary) -> void:
	var col: Color = _enemy_color(e.kind) if e.hit <= 0.0 else HomeKit.WHITE
	var pts := PackedVector2Array()
	match e.kind:
		"dart":
			for v in [Vector2(0, 20), Vector2(-18, -14), Vector2(0, -6), Vector2(18, -14)]:
				pts.append(p + v * k)
		"gunship":
			for v in [Vector2(0, 30), Vector2(-10, 12), Vector2(-34, 4), Vector2(-34, -6), Vector2(-10, -10), Vector2(-6, -26),
					Vector2(6, -26), Vector2(10, -10), Vector2(34, -6), Vector2(34, 4), Vector2(10, 12)]:
				pts.append(p + v * k)
		"turret":
			for i in 8:
				var a := TAU * i / 8.0 + PI / 8.0
				pts.append(p + Vector2(cos(a), sin(a)) * 22.0 * k)
			var aim: Vector2 = (engine.pos - e.p).normalized()
			HomeKit.glow_line(c, p, p + aim * 30.0 * k, col, 3.0)
		"bomber":
			for v in [Vector2(0, 46), Vector2(-16, 26), Vector2(-70, 14), Vector2(-74, -4), Vector2(-18, -6), Vector2(-12, -40),
					Vector2(12, -40), Vector2(18, -6), Vector2(74, -4), Vector2(70, 14), Vector2(16, 26)]:
				pts.append(p + v * k)
	# A solid red body with a pale edge (until 2026-12-26 a see-through dark one with a thin green line).
	c.draw_colored_polygon(pts, col.darkened(0.25))
	HomeKit.glow_polyline(c, pts, col.lerp(HomeKit.WHITE, 0.45), 2.0, true)
	if e.kind != "turret":
		# Dark inner trim and an exhaust streaming up behind it.
		var inner := PackedVector2Array()
		for q in pts:
			inner.append(p + (q - p) * 0.55)
		c.draw_polyline(PackedVector2Array(inner) + PackedVector2Array([inner[0]]), Color(0.2, 0.0, 0.02, 0.8), 2.0)
		var back: float = {"dart": 14.0, "gunship": 24.0, "bomber": 38.0}.get(e.kind, 14.0)
		HomeKit.glow_line(c, p + Vector2(0, -back) * k, p + Vector2(0, -back - randf_range(8, 16)) * k, Color(ENEMY_RED, 0.5), 2.0)
	if e.kind == "turret":
		c.draw_circle(p, 9.0 * k, Color(0.2, 0.0, 0.02))
	elif e.kind == "bomber":
		for sd in [-1.0, 1.0]:
			c.draw_circle(p + Vector2(sd * 40, 4) * k, 6 * k, Color(0.2, 0.0, 0.02))

func _boss_color() -> Color:
	return BOSS_COLORS[(engine.stage - 1) % BOSS_COLORS.size()]

func _draw_boss(c: CanvasItem, p: Vector2, k: float, b: Dictionary) -> void:
	# The laser: a blinking sight line while it aims, then the beam.
	var lz: Dictionary = b.get("laser", {})
	var bottom := Vector2(p.x, field.size.y)
	if not lz.is_empty():
		if lz.on <= 0.0:
			# Where the beam will come down (the ship slides there first).
			if fmod(anim_t, 0.2) < 0.13:
				var lx: float = p.x + (lz.x - b.p.x) * k
				c.draw_line(Vector2(lx, p.y + 40 * k), Vector2(lx, field.size.y), DART, 5.0)
		else:
			var w := SrEngine.LASER_HALF * 2.0 * k
			c.draw_line(p + Vector2(0, 40) * k, bottom, Color(DART, 0.35), w * 1.6)
			c.draw_line(p + Vector2(0, 40) * k, bottom, DART, w)
			c.draw_line(p + Vector2(0, 40) * k, bottom, HomeKit.WHITE, w * 0.35)
	var col: Color = _boss_color() if b.hit <= 0.0 else HomeKit.WHITE
	var hull := PackedVector2Array()
	for v in [Vector2(0, 70), Vector2(-40, 50), Vector2(-130, 30), Vector2(-150, -10), Vector2(-120, -50), Vector2(-50, -60),
			Vector2(0, -80), Vector2(50, -60), Vector2(120, -50), Vector2(150, -10), Vector2(130, 30), Vector2(40, 50)]:
		hull.append(p + v * k)
	c.draw_colored_polygon(hull, Color(0.13, 0.02, 0.05))   # dark, so its red guns and core stand out
	HomeKit.glow_polyline(c, hull, col, 2.5, true)
	var deck := PackedVector2Array()
	for v in [Vector2(-90, -20), Vector2(90, -20), Vector2(70, 20), Vector2(-70, 20)]:
		deck.append(p + v * k)
	HomeKit.glow_polyline(c, deck, Color(DART, 0.8), 1.5, true)
	# More guns on the deck as battleships gain phases.
	var guns: Array = [-100.0, -60.0, 60.0, 100.0]
	if int(b.get("phases", 2)) >= 3:
		guns += [-130.0, 130.0]
	if int(b.get("phases", 2)) >= 4:
		guns += [-20.0, 20.0]
	for tx in guns:
		var tp := p + Vector2(tx, 10 if absf(tx) < 120.0 else -18) * k
		HomeKit.glow_circle(c, tp, 12.0 * k, DART, 1.5, 0.3)
		HomeKit.glow_line(c, tp, tp + (engine.pos - (b.p + Vector2(tx, 10))).normalized() * 22.0 * k, DART, 2.0)
	var core := p + Vector2(0, 20) * k
	var pulse := 20.0 + 4.0 * sin(anim_t * (9.0 + 4.0 * int(b.get("phase", 0))))
	c.draw_circle(core, pulse * k, Color(BULLET, 0.35))
	HomeKit.glow_circle(c, core, pulse * k, BULLET, 2.0)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var k := minf(s.y / 170.0, 1.5)
	var o := s / 2.0
	for i in 5:
		var y := o.y - 80 * k + i * 40 * k
		c.draw_line(Vector2(o.x - 180 * k, y), Vector2(o.x + 180 * k, y), Color(LAND, 0.15), 1.0)
	var isl := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0
		isl.append(o + Vector2(-110, 30) * k + Vector2(cos(a) * 60, sin(a) * 34) * k * (0.8 + 0.25 * sin(i * 2.3)))
	HomeKit.glow_polyline(c, isl, Color(LAND, 0.6), 1.4, true)
	_draw_enemy(c, o + Vector2(-50, -55) * k, k, {"kind": "dart", "hit": 0.0, "p": Vector2.ZERO})
	_draw_enemy(c, o + Vector2(70, -60) * k, k * 0.9, {"kind": "gunship", "hit": 0.0, "p": Vector2.ZERO})
	for i in 4:
		HomeKit.glow_line(c, o + Vector2(-8, 20 - i * 30) * k, o + Vector2(-8, 6 - i * 30) * k, SHOT, 2.0)
		HomeKit.glow_line(c, o + Vector2(8, 20 - i * 30) * k, o + Vector2(8, 6 - i * 30) * k, SHOT, 2.0)
	for i in 3:
		c.draw_circle(o + Vector2(100 - i * 22, -20 + i * 26) * k, 5 * k, BULLET)
	_draw_player(c, o + Vector2(0, 60) * k, k * 1.3)

# ---------- pause / save ----------

func _on_pause() -> void:
	keys.clear()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Stage, score, lives, bombs and guns; Resume starts that stage over.
func _save_game() -> void:
	if not started or engine.state == "over":
		return
	if engine.state == "dead":
		# The last life is lost: leaving in the second before the card kept an older save of the run (2026-12-23).
		after = 0.0
		engine.next()
		_game_over()
		return
	var st: int = engine.stage + (1 if engine.state == "clear" else 0)
	SaveUtil.write(SAVE_PATH, {"stage": st, "score": engine.score, "lives": engine.lives, "bombs": engine.bombs,
		"power": engine.power, "diff": engine.diff, "reloaded": reloaded, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	return ("🔥 RELOADED   ·   " if bool(d.get("reloaded", false)) else "") + tr("Stage %d") % int(d.get("stage", 1)) + "   ·   " + tr("Score: %d") % int(d.get("score", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_new_game(1)
		return
	engine.reset(int(d.get("diff", 1)))
	helped = bool(d.get("helped", false))
	reloaded = bool(d.get("reloaded", false))
	engine.stage = maxi(1, int(d.get("stage", 1)))
	engine.score = int(d.get("score", 0))
	engine.lives = clampi(int(d.get("lives", 3)), 1, 5)
	engine.bombs = clampi(int(d.get("bombs", 2)), 0, 5)
	engine.power = clampi(int(d.get("power", 1)), 1, SrEngine.MAX_POWER)
	engine.start_stage()
	_begin()

func _buzz() -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(60)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## The hub's shared music library (Music autoload, apps from v0.33; older
## ones play no music). `what`: "play", "prepare" or "stop".
func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	match what:
		"play":
			m.play(style, self, index, fade)
		"prepare":
			m.prepare(style, index)
		"stop":
			m.stop(fade)

# ---------- helps (STANDARDS §17) ----------

## ❤ help: one more life.
func _help_life() -> bool:
	if not started or engine.state == "over" or engine.lives >= 5:
		return false
	engine.lives += 1
	_sfx("powerup")
	return true

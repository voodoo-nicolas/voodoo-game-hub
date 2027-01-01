extends Control

## Star Runner: a neon rail shooter. Drag anywhere to steer; the ship
## fires on its own. Fly through rings, dodge towers and rocks, shoot
## down squadrons and beat the boss at the end of each stage.
## Reloaded (owner 2026-12-02): the same game in 3D (star_runner_world.gd). Since 2026-12-13
## (owner: "star runner should be on different planets") over five alien worlds, one per
## stage: valleys, mesas, asteroid belts and orbit; the neon city went to Sky Strike.
## 🕹 Retro look (More) brings back the Classic 2D drawing; the choice is remembered.

const SrEngine = preload("res://scripts/games/star_runner/star_runner_engine.gd")
const World = preload("res://scripts/games/star_runner/star_runner_world.gd")
const LOOK_PATH := "user://star_runner_look.json"
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S4 Monument (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/star_runner/menu_styles.gd")
const HomeKit = preload("res://scripts/games/star_runner/home_kit.gd")
## Carousel-standard menus (menu-redesign skill, 2026-12-13): games/star_runner/MENU_MAP.md.
const Carousel = preload("res://scripts/games/star_runner/star_runner_carousel.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SoundLib = preload("res://scripts/games/star_runner/sound_lib.gd")
const HELP := preload("res://scripts/games/star_runner/star_runner_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://star_runner_save.json"

const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const SHIP := Color("29e6ff")
const ENEMY := Color("ff2bd6")
const ACE := Color("ff4f9a")
const ROCK := Color("3a8cff")
const RING := Color("7dff3a")
const SHOT := Color("ffae2b")
const LOOK_NAMES := {"planet": "Neon planet", "skyline": "Skyline", "belt": "Rock belt", "space": "Deep space"}
## Reloaded (planets, 2026-12-13): the same stage looks over each world.
const WORLD_LOOKS := {"planet": "Canyon run", "skyline": "Through the mesas", "belt": "Rock belt", "space": "In orbit"}
const LOOK_COLORS := {"planet": Color("9b4dff"), "skyline": Color("ff7a2b"), "belt": Color("3a8cff"), "space": Color("ff2bd6")}
## Power-ups (owner 2026-12-02): what the banner says when one is picked up.
const POWER_NAMES := {"w_twin": "Twin lasers", "w_spread": "Spread shot", "w_pulse": "Pulse cannon",
	"w_rail": "Rail gun", "w_homing": "Homing missiles", "rapid": "Rapid fire!", "wing": "Wingmen!",
	"shield": "Shield +40", "life": "Extra ship!", "s_nova": "Nova bomb", "s_emp": "EMP blast",
	"s_swarm": "Missile swarm", "s_barrier": "Barrier"}
const WEAPON_NAMES := {"twin": "Twin lasers", "spread": "Spread shot", "pulse": "Pulse cannon", "rail": "Rail gun", "homing": "Homing missiles"}
const SPECIAL_NAMES := {"nova": "Nova", "emp": "EMP", "swarm": "Swarm", "barrier": "Barrier"}
const SPECIAL_EMOJI := {"nova": "💥", "emp": "⚡", "swarm": "🚀", "barrier": "🛡"}
const SPECIAL_COLORS := {"nova": Color("ff8a2b"), "emp": Color("4fc8ff"), "swarm": Color("ff4fd0"), "barrier": Color("7dff3a")}
const SHOT_COLORS := {"twin": Color("7dff3a"), "wing": Color("ffe23c"), "spread": Color("3ce6ff"), "rail": Color("c8d8ff"), "pulse": Color("ff8a2b"), "missile": Color("ff4fd0")}
const BOSS_COLORS := {"core": Color("ff2bd6"), "carrier": Color("29e6ff"), "hydra": Color("5aff6a")}
const POWER_COLORS := {"w": Color("3ce6ff"), "s": Color("ff8a2b"), "t": Color("ffe23c"), "h": Color("6aff6a")}
const Z0 := 2.0
const STEER := 1.25
const V_STRETCH := 1.6
const PAUSE_AFTER := 2.0

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var keys: Dictionary = {}
var after: float = 0.0
var banner := ""
var banner_t: float = 0.0
var sparks: Array = []        # [screen pos, vel, life, color]
var stars: Array = []         # [x, y, z]
var anim_t: float = 0.0
var nebula: ImageTexture
var city_view := true         # Reloaded 3D worlds (the name is from the city days); false = Retro (Classic 2D) look
var skin := "classic"
var world
var view_box: SubViewportContainer
var backdrop: Control
var drops: Array = []         # weather bits: [pos, speed, length, phase]
var bats: Array = []          # Skull Mode: [pos, vel, phase]

var field: Control
var score_label: Label
var hud_label: Label
var bomb_btn: Button
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/star_runner/star_runner_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = SrEngine.new()
	engine.reset(1)
	var lk = SaveUtil.read(LOOK_PATH)
	if lk is Dictionary:
		city_view = bool(lk.get("city", true))
	for i in 90:
		stars.append([randf_range(-8, 8), randf_range(-6, 6), randf_range(1, 60)])
	_make_nebula()
	_build_ui()
	_music("techno")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	backdrop = HomeKit.backdrop()
	add_child(backdrop)
	view_box = SubViewportContainer.new()
	view_box.stretch = true
	view_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	world.setup(engine)
	_apply_look()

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
	score_label.add_theme_color_override("font_color", SHIP.lerp(Color.WHITE, 0.7))
	score_label.add_theme_color_override("font_outline_color", Color(SHIP, 0.5))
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

	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 26)
	cm.add_theme_constant_override("margin_top", 6)
	cm.add_theme_constant_override("margin_left", 16)
	cm.add_theme_constant_override("margin_right", 16)
	root.add_child(cm)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	cm.add_child(row)
	var hint := HomeKit.label(tr("Steer with the stick") if ResourceLoader.exists(PAD_PATH) else tr("Drag anywhere to steer"), 22, HomeKit.DIM, true, true)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint)
	bomb_btn = HomeKit.neon_button("", SHOT, 28, 88)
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
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S4 Monument; colours triadic magenta/cyan/yellow.
		# Was "landing": "monument", "landing_style": MenuStyles until 2026-12-13; now the carousel
		# standard (star_runner_carousel.gd, menu-redesign skill).
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_font": "res://games/star_runner/title.ttf",
		"title_colors": [Color("ff3cc8"), Color("3cf0ff"), Color("ffe23c")],
		"landing_colors": [Color("080420"), Color("1c0a3a")],
		"menu_color": Color("3cf0ff"),
		"landing_art": true,
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "warp", "play_color": Color("3cd2ff"),  # STANDARDS §9.8a
		"accent": SHIP,
		"art": "res://games/star_runner/landing_bg.jpg",
		"solo_heading": "Launch",
		# "subtitle": "Reloaded: full throttle through a neon megacity. Grab power-ups, shoot everything, beat the bosses.",
		# 2026-12-22: the megacity went to Sky Strike on 2026-12-13; this game flies over alien worlds.
		"subtitle": "Full throttle over alien worlds. Grab power-ups, shoot everything, beat the bosses.",
		"logo": _draw_home_logo,
		"modes": modes,
		# "more": [["🕹 Retro look", HomeKit.PURPLE, _toggle_look]] until 2026-12-13: now ⚙ Options
		# "3D worlds" On / Off (star_runner_carousel.gd options()).
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		# (until 2026-12-23: "helps": [{"text": "🛡 Full shield", "how": "Fills your shield right up.", "action": _help_shield}])
		# The one help is a Continue on the game-over card (money model, owner 2026-12-23), not in the pause menu.
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "When your last ship is lost, fly on with a new ship and a full shield. Once a run. Your records keep the score from before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # beside the score, above the field
	add_child(drawer)

## Two drawn bars for Pause (no box, §19f), with a dark outline so they read over any world.
func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx - 2.0, c.y - 16.0, 10.0, 32.0), Color(0, 0, 0, 0.55))
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0), SHIP.lerp(Color.WHITE, 0.7))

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
			if not first and not c.has_meta("sr_bare"):
				c.set_meta("sr_bare", true)
				HomeKit.bare_button(c, Color(0.8, 0.95, 1.0))
			first = false

## Box-count / screenshot hooks (tools/box_steps.json).
func review_play() -> void:
	home.play_now(_new_game.bind(1))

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
	touch_pad.set_state("a", {"sub": "×%d" % engine.bombs, "enabled": engine.bombs > 0, "glyph": "",
		"draw": _draw_special_icon, "tint": SPECIAL_COLORS.get(engine.special, SHOT), "ring": engine.bombs > 0})

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S]:
			if event.pressed:
				keys[event.keycode] = true
			else:
				keys.erase(event.keycode)
		elif event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_B):
			_on_bomb()

func _on_field_input(event: InputEvent) -> void:
	if not started or engine.state != "play" or touch_pad != null:
		return
	var rel := Vector2.ZERO
	if event is InputEventScreenDrag:
		rel = event.relative
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		rel = event.relative
	else:
		return
	# Android also sends the mouse version of a touch drag: use one of them.
	if event is InputEventMouseMotion and DisplayServer.is_touchscreen_available():
		return
	engine.steer(rel / _unit() / Vector2(1.0, V_STRETCH) * STEER)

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
	sparks.clear()
	keys.clear()
	end_dialog.visible = false
	_stage_banner()
	_update_hud()

func _stage_banner() -> void:
	if city_view and world:
		# Reloaded: which world, and how you fly it.
		_show_banner(tr("Stage %d") % engine.stage + " · " + tr(world.planet_name()) + "\n" + tr(WORLD_LOOKS[engine.look()]), 2.6)
		return
	_show_banner(tr("Stage %d") % engine.stage + " · " + tr(LOOK_NAMES[engine.look()]))

func _show_banner(text: String, t: float = 2.2) -> void:
	banner = text
	banner_t = t

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Stage %d") % engine.stage + "\n" + "▲".repeat(maxi(0, engine.ships))
	bomb_btn.text = SPECIAL_EMOJI.get(engine.special, "💣") + " " + tr(SPECIAL_NAMES.get(engine.special, "Bomb")) + " ×%d" % engine.bombs
	bomb_btn.disabled = engine.bombs <= 0

func _on_bomb() -> void:
	var kind: String = engine.special
	if started and engine.bomb():
		var col: Color = SPECIAL_COLORS.get(kind, SHOT)
		match kind:
			"emp":
				SoundLib.play(self, "scifi/force_field", 0.0)
			"swarm":
				SoundLib.play(self, "scifi/thruster_fire", -2.0)
			"barrier":
				SoundLib.play(self, "scifi/force_field", -2.0, "game", 0.7)
			_:
				_sfx("explode")
		_show_banner(tr(POWER_NAMES.get("s_" + kind, "Bomb")), 1.2)
		var from := _ship_screen() if kind != "nova" else field.size / 2.0
		for i in 60:
			sparks.append([from, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(200, 900), randf_range(0.4, 1.0), col if i % 2 else HomeKit.WHITE])
		if info:
			info.add("Bombs used")
		_update_hud()

func _process(delta: float) -> void:
	_pad_tick()
	anim_t += delta
	if city_view and world:
		world.tick(minf(delta, 0.05), field.get_global_rect(), view_box.size)
		_tick_weather(minf(delta, 0.05))
		if not started:
			field.queue_redraw()
	if not started:
		return
	delta = minf(delta, 0.05)
	banner_t = maxf(0.0, banner_t - delta)
	for s in sparks:
		s[0] += s[1] * delta
		s[1] *= 0.94
		s[2] -= delta
	sparks = sparks.filter(func(s): return s[2] > 0.0)
	for st in stars:
		st[2] -= engine.speed * delta * (1.6 if engine.look() == "space" else 0.25)
		if st[2] < 0.5:
			st[2] += 60.0
	if after > 0.0:
		after -= delta
		if after <= 0.0:
			engine.next()
			if engine.state == "over":
				_game_over()
				return
			if engine.state == "play" and engine.stage_t == 0.0:
				_stage_banner()
			_update_hud()
		field.queue_redraw()
		return
	_fit_room()
	var kx := (1.0 if keys.has(KEY_RIGHT) or keys.has(KEY_D) else 0.0) - (1.0 if keys.has(KEY_LEFT) or keys.has(KEY_A) else 0.0)
	var ky := (1.0 if keys.has(KEY_DOWN) or keys.has(KEY_S) else 0.0) - (1.0 if keys.has(KEY_UP) or keys.has(KEY_W) else 0.0)
	if kx != 0.0 or ky != 0.0:
		engine.steer(Vector2(kx, ky) * 2.4 * delta)
	elif touch_pad != null:
		engine.steer(touch_pad.get_vector("move") * 2.4 * delta)   # the stick: analog speed
	var before: int = engine.score
	var boss_before: Dictionary = engine.boss.duplicate()
	var objs_before: Array = engine.objects.duplicate()
	var ev: Array = engine.step(delta)
	for e in ev:
		match e:
			"fire":
				SoundLib.play(self, "scifi/laser_retro", -16.0)
			"fire_heavy":
				SoundLib.play(self, "scifi/laser_large", -14.0)
			"missile":
				SoundLib.play(self, "scifi/laser_small", -12.0)
			"boom":
				SoundLib.play(self, "scifi/explosion_crunch", -2.0)
				_buzz()
			"block":
				SoundLib.play(self, "scifi/force_field", -10.0, "game", 1.4)
			"power":
				_sfx("powerup")
				_burst(_ship_screen(), RING, 30)
				_show_banner(("" if not ("ring_bonus" in ev) else tr("Ring chain!") + " ") + tr(POWER_NAMES.get(engine.last_power, "Power-up!")), 1.6)
				if info:
					info.add("Power-ups collected")
			"boss_phase":
				_sfx("buzzer")
				_show_banner(tr("The boss is enraged!"), 1.4)
			"kill":
				SoundLib.play(self, "scifi/explosion_crunch", -4.0)
				if info:
					info.add("Enemies shot down")
			"hit", "boss_hit":
				SoundLib.play(self, "scifi/impact_metal", -6.0)
			"hurt":
				SoundLib.play(self, "scifi/force_field", -2.0)
				_buzz()
			"ring":
				_sfx("pickup")
				if info:
					info.add("Rings flown through")
			"boss":
				_sfx("buzzer")
				_show_banner(tr("Warning: boss!"))
			"boss_down":
				SoundLib.play(self, "scifi/low_frequency_explosion")
				_sfx("win")
				_burst(_proj(Vector3(boss_before.get("x", 0.0), boss_before.get("y", 0.0), boss_before.get("z", 22.0))), ENEMY, 80)
				if info:
					info.add("Bosses beaten")
					if not helped:
						info.high("Highest stage", engine.stage + 1)
			"clear":
				_show_banner(tr("Stage clear!"), PAUSE_AFTER)
				after = PAUSE_AFTER
			"dead":
				SoundLib.play(self, "scifi/low_frequency_explosion")
				_sfx("lose")
				_burst(_proj(Vector3(engine.ship.x, engine.ship.y, 0.0)), SHIP, 50)
				_show_banner(tr("Ship lost!") if engine.ships > 0 else tr("Game over!"), PAUSE_AFTER)
				after = PAUSE_AFTER
	# Explosions where things vanished.
	if "kill" in ev or "boom" in ev:
		for o in objs_before:
			if not engine.objects.has(o) and o.z > -1.0 and (o.get("dead", false) or o.get("boomed", false) or (o.z > 0.0 and o.kind in SrEngine.TARGETS)):
				var big: bool = o.kind == "gunship" or o.get("boomed", false)
				_burst(_proj(Vector3(o.x, o.y, maxf(0.0, o.z))), ROCK if o.kind == "rock" else (SHOT if big else ENEMY), 40 if big else 22)
	if engine.score != before or not ev.is_empty():
		_update_hud()
	field.queue_redraw()

func _burst(p: Vector2, col: Color, n: int) -> void:
	for i in n:
		sparks.append([p, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(80, 420), randf_range(0.3, 0.9), col])

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("Game over!") + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Stage %d") % engine.stage
	if helped:   # counted when the run first ended; what a Continue adds never reaches a record
		msg += "\n" + tr("Record counted before the Continue.")
	elif info:
		info.add("Games played")
		info.high("Highest stage", engine.stage)
		info.high("Best score (%s)" % DIFF_NAMES[engine.diff], engine.score)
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
var help_out: Label          # "No helps left..." inside the card, shown on a tap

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
	_show_banner(tr("Back in the fight!"))
	_update_hud()
	_save_game()
	return true

# ---------- projection + drawing ----------

## Pixels per view unit at depth 1. Wide screens (PC) are limited by the height, so the
## whole flying box stays on screen (owner 2026-12-02: the ship could dive out of view).
## star_runner_world.gd uses the same sum for its camera.
func _f() -> float:
	return minf(field.size.x * 0.5625, field.size.y * 0.55)

## Screen pixels per view unit at the ship's depth.
func _unit() -> float:
	return _f() / Z0

func _cam() -> Vector2:
	return engine.ship * Vector2(0.55, 0.25) + Vector2(0.0, -0.6)  # the camera rides a little above the ship

func _center() -> Vector2:
	return Vector2(field.size.x / 2.0, field.size.y * 0.3)

## Tall phone screens: the view is stretched upright so the ship has room to climb and dive.
func _proj(p: Vector3) -> Vector2:
	var f := _f()
	return _center() + (Vector2(p.x, p.y) - _cam()) * Vector2(1.0, V_STRETCH) * f / maxf(0.05, p.z + Z0)

func _scale(z: float) -> float:
	return _f() / maxf(0.05, z + Z0)

func _fog(z: float) -> float:
	return clampf(1.2 - z / SrEngine.FAR, 0.12, 1.0)

func _draw_field() -> void:
	var c := field
	var s := field.size
	if s.x < 10:
		return
	if city_view:
		_draw_weather(c, s)
		if started:
			_draw_hud(c, s)
		return
	var lk: String = engine.look()
	var gc: Color = LOOK_COLORS[lk]
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.01, 0.035))
	if nebula != null:
		# Slowly drifting nebula (two copies side by side so it tiles), dimmer in the belt.
		var nw := maxf(s.x, s.y * 1.78)
		var off := fmod(anim_t * 5.0, nw)
		var na := 0.45 if lk != "belt" else 0.3
		for k in 2:
			c.draw_texture_rect(nebula, Rect2(Vector2(k * nw - off, 0), Vector2(nw, s.y * 0.75)), false, Color(1, 1, 1, na))
		if lk != "belt":
			_draw_planet(c, Vector2(s.x * 0.8, s.y * 0.17), minf(s.x, s.y) * 0.1)
	# Stars.
	for st in stars:
		var p := _proj(Vector3(st[0], st[1] - 3.0, st[2]))
		var a := _fog(st[2]) * 0.8
		if lk == "space":
			var q := _proj(Vector3(st[0], st[1] - 3.0, st[2] + 2.5))
			c.draw_line(q, p, Color(1, 1, 1, a), 1.5)
		else:
			c.draw_circle(p, 1.3, Color(1, 1, 1, a * 0.6))
	# The ground: a grid rushing towards us.
	if lk != "space":
		var gy := SrEngine.GROUND_Y
		var hz := _proj(Vector3(0, gy, SrEngine.FAR)).y
		c.draw_rect(Rect2(Vector2(0, hz), Vector2(s.x, s.y - hz)), Color(gc.darkened(0.85), 0.9))
		HomeKit.glow_line(c, Vector2(0, hz), Vector2(s.x, hz), gc, 1.5)
		var ph := fmod(engine.travelled, 4.0)
		for i in 16:
			var z := i * 4.0 - ph
			if z < -1.6:
				continue
			var y := _proj(Vector3(0, gy, z)).y
			c.draw_line(Vector2(0, y), Vector2(s.x, y), Color(gc, 0.65 * _fog(z)), 1.5)
		for i in 21:
			var x := -12.0 + i * 1.2
			c.draw_line(_proj(Vector3(x, gy, -1.6)), _proj(Vector3(x, gy, SrEngine.FAR)), Color(gc, 0.35), 1.2, true)
	# Everything ahead, far to near.
	var things: Array = []
	for o in engine.objects:
		things.append([o.z, "o", o])
	for b in engine.bolts:
		things.append([b.z, "b", b])
	for l in engine.lasers:
		things.append([l.z, "l", l])
	if not engine.boss.is_empty():
		things.append([engine.boss.z, "boss", engine.boss])
	things.sort_custom(func(a, b): return a[0] > b[0])
	for t in things:
		match t[1]:
			"o":
				_draw_object(c, t[2])
			"b":
				var b: Dictionary = t[2]
				var p := _proj(Vector3(b.x, b.y, b.z))
				var r := maxf(3.0, 0.07 * _scale(b.z))
				c.draw_circle(p, r * 0.6, HomeKit.WHITE)
				HomeKit.glow_circle(c, p, r, SHOT, 2.0, 0.3)
			"l":
				var l: Dictionary = t[2]
				var lc: Color = SHOT_COLORS.get(l.get("w", "twin"), RING)
				if l.get("w", "") == "pulse":
					HomeKit.glow_circle(c, _proj(Vector3(l.x, l.y, l.z)), l.r * _scale(l.z), Color(lc, _fog(l.z)), 2.0)
				else:
					var ln := 6.0 if l.get("w", "") == "rail" else (1.0 if l.get("w", "") == "missile" else 3.0)
					HomeKit.glow_line(c, _proj(Vector3(l.x, l.y, l.z)), _proj(Vector3(l.x - l.vx * 0.02, l.y - l.vy * 0.02, l.z + ln)), Color(lc, _fog(l.z)), 2.0)
			"boss":
				_draw_boss(c, t[2])
	_draw_hud(c, s)

## Reticle, ship (Retro look), sparks, shield and boss bars, banner: both looks.
func _draw_hud(c: Control, s: Vector2) -> void:
	# Reticle straight ahead, then the ship.
	var ret := _proj(Vector3(engine.ship.x, engine.ship.y, 18.0))
	var rr := 0.12 * _scale(18.0)
	c.draw_rect(Rect2(ret - Vector2(rr, rr), Vector2(rr, rr) * 2), Color(RING, 0.6), false, 1.5)
	c.draw_line(ret - Vector2(rr * 1.6, 0), ret - Vector2(rr * 0.6, 0), Color(RING, 0.6), 1.5)
	c.draw_line(ret + Vector2(rr * 1.6, 0), ret + Vector2(rr * 0.6, 0), Color(RING, 0.6), 1.5)
	if not city_view and engine.state != "dead" and (engine.invuln <= 0.0 or fmod(anim_t, 0.16) < 0.1):
		_draw_ship(c, -engine.ship_vx * 0.12)
	for sp in sparks:
		c.draw_line(sp[0], sp[0] - sp[1] * 0.03, Color(sp[3], clampf(sp[2] * 2.0, 0.0, 1.0)), 2.0)
	if engine.barrier_t > 0.0 and not city_view:
		HomeKit.glow_circle(c, _ship_screen(), 0.45 * _scale(0.0), RING, 2.0)
	_draw_gauges(c, s)
	if not engine.boss.is_empty():
		# The boss's armour: a bar bowed like a visor, in the boss's colour.
		var bc: Color = BOSS_COLORS.get(engine.boss.get("kind", "core"), ENEMY)
		var fr := maxf(0.0, float(engine.boss.hp) / engine.boss.max)
		var w := s.x * 0.6
		var pts := PackedVector2Array()
		var full := PackedVector2Array()
		for i in 25:
			var u := i / 24.0
			var q := Vector2(s.x * 0.2 + w * u, 18.0 + 10.0 * sin(u * PI))
			full.append(q)
			if u <= fr:
				pts.append(q)
		c.draw_polyline(full, Color(1, 1, 1, 0.12), 12.0)
		if pts.size() > 1:
			c.draw_polyline(pts, Color(bc, 0.35), 16.0)
			c.draw_polyline(pts, bc if engine.boss.hit <= 0.0 else HomeKit.WHITE, 8.0)
	if banner_t > 0.0:
		HomeKit.glow_text(c, Vector2(s.x / 2.0, s.y * 0.22), banner, int(clampf(s.x / 16.0, 24, 44)), HomeKit.WHITE)

## Bottom left: the shield as a curved gauge, the weapon and its level, and the
## timed powers draining as small arcs.
func _draw_gauges(c: Control, s: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var sh: float = float(engine.shield) / SrEngine.MAX_SHIELD
	var r := clampf(s.x * 0.07, 40.0, 62.0)
	var cen := Vector2(18.0 + r, s.y - 16.0 - r * 0.7)
	var a0 := PI * 0.8
	var span := PI * 1.4
	var col: Color = SHIP.lerp(ACE, clampf((0.5 - sh) * 2.0, 0.0, 1.0))
	if sh < 0.3 and fmod(anim_t, 0.5) < 0.25:
		col = HomeKit.WHITE
	c.draw_arc(cen, r, a0, a0 + span, 40, Color(1, 1, 1, 0.12), 12.0, true)
	if sh > 0.0:
		c.draw_arc(cen, r, a0, a0 + span * sh, 40, Color(col, 0.3), 20.0, true)
		c.draw_arc(cen, r, a0, a0 + span * sh, 40, col, 9.0, true)
	# Ticks every 10 points, in one batched call.
	var ticks := PackedVector2Array()
	for i in 11:
		var a := a0 + span * i / 10.0
		ticks.append_array([cen + Vector2.from_angle(a) * (r - 9.0), cen + Vector2.from_angle(a) * (r - 4.0)])
	c.draw_multiline(ticks, Color(1, 1, 1, 0.35), 2.0)
	var fs := int(r * 0.5)
	c.draw_string(font, cen + Vector2(-r, fs * 0.35), str(engine.shield), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, HomeKit.WHITE)
	c.draw_string(font, cen + Vector2(-r, fs * 0.35 + 18.0), tr("Shield"), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 15, HomeKit.DIM)
	# Weapon, with level pips.
	var x := cen.x + r + 16.0
	var y := cen.y - r * 0.35
	var wc: Color = SHOT_COLORS.get(engine.weapon, RING)
	c.draw_string(font, Vector2(x, y), tr(WEAPON_NAMES.get(engine.weapon, "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, wc)
	for i in 3:
		var pr := Rect2(Vector2(x + i * 22.0, y + 8.0), Vector2(16.0, 7.0))
		c.draw_rect(pr, wc if i < engine.wlevel else Color(1, 1, 1, 0.15))
	# Timed powers: a label and a shrinking bar each.
	var timed := [[engine.rapid_t, 10.0, "Rapid fire", Color("ffe23c")], [engine.wing_t, 15.0, "Wingmen", Color("ffe23c")],
		[engine.barrier_t, 7.0, "Barrier", RING], [engine.emp_t, 5.0, "EMP blast", Color("4fc8ff")]]
	var ty := y + 38.0
	for t in timed:
		if float(t[0]) <= 0.0:
			continue
		c.draw_string(font, Vector2(x, ty), tr(t[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, t[3])
		c.draw_rect(Rect2(Vector2(x, ty + 4.0), Vector2(110.0 * clampf(float(t[0]) / float(t[1]), 0.0, 1.0), 5.0)), t[3])
		ty += 26.0
	if engine.ring_chain >= 2:
		c.draw_string(font, Vector2(x, ty), tr("Rings ×%d") % engine.ring_chain, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, RING)

## The Bomb button's icon for the special in hand (the Pad calls this).
func _draw_special_icon(ci: CanvasItem, p: Vector2, r: float, a: float) -> void:
	var kind: String = engine.special
	var col := Color(SPECIAL_COLORS.get(kind, SHOT), a)
	var k := r * 0.5
	var cp := p + Vector2(0, -r * 0.12)
	match kind:
		"emp":
			ci.draw_colored_polygon(PackedVector2Array([cp + Vector2(0.15, -0.85) * k, cp + Vector2(-0.5, 0.1) * k, cp + Vector2(-0.05, 0.1) * k,
				cp + Vector2(-0.2, 0.85) * k, cp + Vector2(0.5, -0.15) * k, cp + Vector2(0.05, -0.15) * k]), col)
			ci.draw_arc(cp, k * 1.1, -0.6, 0.6, 8, Color(col, a * 0.7), 2.0)
			ci.draw_arc(cp, k * 1.1, PI - 0.6, PI + 0.6, 8, Color(col, a * 0.7), 2.0)
		"swarm":
			for i in 3:
				var o := cp + Vector2((i - 1) * 0.55, (0.2 if i != 1 else -0.2)) * k
				ci.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -0.6) * k, o + Vector2(0.18, -0.25) * k, o + Vector2(0.18, 0.4) * k,
					o + Vector2(-0.18, 0.4) * k, o + Vector2(-0.18, -0.25) * k]), col)
				ci.draw_line(o + Vector2(0, 0.45) * k, o + Vector2(0, 0.75 + 0.15 * sin(anim_t * 20.0 + i)) * k, Color(1.0, 0.8, 0.3, a), 3.0)
		"barrier":
			var hexp := PackedVector2Array()
			for i in 7:
				hexp.append(cp + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * k * 0.85)
			ci.draw_polyline(hexp, col, 3.0, true)
			ci.draw_line(cp + Vector2(0, -0.45) * k, cp + Vector2(0, 0.45) * k, col, 2.5)
		_:
			_draw_bomb_icon(ci, cp, k, col)
	# A soft pulse round the icon while a charge is ready.
	if engine.bombs > 0:
		ci.draw_arc(p, r * (0.78 + 0.08 * sin(anim_t * 6.0)), 0.0, TAU, 32, Color(col, a * 0.35), 3.0, true)

func _draw_bomb_icon(ci: CanvasItem, c: Vector2, k: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-0.08, 0.2) * k, 0.62 * k, Color(col.r * 0.3, col.g * 0.3, col.b * 0.3, col.a))
	ci.draw_arc(c + Vector2(-0.08, 0.2) * k, 0.62 * k, 0.0, TAU, 20, col, 2.5, true)
	ci.draw_line(c + Vector2(0.3, -0.25) * k, c + Vector2(0.55, -0.6) * k, col, 2.5)
	var sp := c + Vector2(0.62, -0.68) * k
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0 + anim_t * 6.0) * 0.22 * k
		ci.draw_line(sp - d, sp + d, Color(1.0, 0.85, 0.3, col.a), 2.0)

func _ship_screen() -> Vector2:
	return _proj(Vector3(engine.ship.x, engine.ship.y, 0.0))

## Keeps the ship's flying room inside the field (belt and braces next to _f()).
func _fit_room() -> void:
	var u := _unit() * V_STRETCH
	if u <= 1.0:
		return
	var cy := field.size.y * 0.3
	var m := 0.16 * u
	engine.set_y_room(((m - cy) / u - 0.6) / 0.75, ((field.size.y - m - cy) / u - 0.6) / 0.75)

func _make_nebula() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 4
	noise.frequency = 0.012
	noise.seed = 7
	var img: Image = noise.get_seamless_image(256, 144)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.5, 0.65, 0.8, 1.0])
	grad.colors = PackedColorArray([Color("050518"), Color("1a0a4a"), Color("5a1f9a"), Color("0f7a8a"), Color("c0308a"), Color("ff9a3a")])
	for y in img.get_height():
		for x in img.get_width():
			var v: float = img.get_pixel(x, y).r
			var col: Color = grad.sample(v)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(v * 1.6, 0.0, 1.0)))
	nebula = ImageTexture.create_from_image(img)

## A ringed planet, like the Landing picture.
func _draw_planet(c: CanvasItem, p: Vector2, r: float) -> void:
	c.draw_circle(p, r, Color(0.05, 0.08, 0.2, 0.95))
	c.draw_circle(p + Vector2(-r * 0.25, -r * 0.25), r * 0.7, Color(0.1, 0.25, 0.4, 0.5))
	HomeKit.glow_circle(c, p, r, HomeKit.CYAN, 1.5, 0.3)
	var ring := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		ring.append(p + Vector2(cos(a) * r * 1.9, sin(a) * r * 0.45).rotated(-0.35))
	c.draw_polyline(ring, Color(HomeKit.CYAN, 0.6), 2.0, true)

func _draw_object(c: CanvasItem, o: Dictionary) -> void:
	var z: float = o.z
	if z < -1.8:
		return
	var p := _proj(Vector3(o.x, o.y, z))
	var k := _scale(z)
	var fog := _fog(z)
	var w := clampf(k * 0.012, 1.2, 3.0)
	match o.kind:
		"fighter", "ace":
			var col: Color = (ENEMY if o.kind == "fighter" else ACE) if o.hit <= 0.0 else HomeKit.WHITE
			col = Color(col, fog)
			var r: float = o.r * k
			var bank := sin(o.t * o.sway) * 0.35
			var pts := PackedVector2Array()
			for v in [Vector2(0, -0.35), Vector2(1, 0.15), Vector2(0.25, 0.05), Vector2(0, 0.45), Vector2(-0.25, 0.05), Vector2(-1, 0.15)]:
				pts.append(p + (v as Vector2).rotated(bank) * r)
			c.draw_colored_polygon(pts, Color(col.darkened(0.55), 0.7 * fog))
			HomeKit.glow_polyline(c, pts, col, w, true)
			# Orange engine glow behind it, like the Landing picture.
			c.draw_line(p + Vector2(0, -r * 0.2).rotated(bank), p + Vector2(0, -r * (0.7 + 0.2 * sin(anim_t * 20.0 + o.x0 * 9.0))).rotated(bank), Color(SHOT, fog), w * 1.6)
			if o.kind == "ace":
				HomeKit.glow_circle(c, p, r * 0.3, col, w)
			c.draw_circle(p + Vector2(0, r * 0.05), r * 0.08, Color(1, 1, 1, fog))
		"rock":
			var col: Color = Color(ROCK if o.hit <= 0.0 else HomeKit.WHITE, fog)
			var r: float = o.r * k
			var pts := PackedVector2Array()
			for i in 8:
				var a: float = TAU * i / 8.0 + o.t * 0.8
				pts.append(p + Vector2(cos(a), sin(a)) * r * (0.75 + 0.25 * sin(i * 2.7 + o.x0 * 5.0)))
			c.draw_colored_polygon(pts, Color(col.darkened(0.75), 0.6 * fog))
			HomeKit.glow_polyline(c, pts, col, w, true)
			c.draw_line(pts[1], pts[5], Color(col, 0.4 * fog), 1.0)
		"tower":
			var a := _proj(Vector3(o.x - 0.3, float(o.get("top", -0.2)), z))
			var b := _proj(Vector3(o.x + 0.3, SrEngine.GROUND_Y, z))
			var r := Rect2(a, b - a)
			c.draw_rect(r, Color(ACE.darkened(0.8), 0.7 * fog))
			HomeKit.glow_rect(c, r, Color(ACE, fog), w)
			var top := _proj(Vector3(o.x, float(o.get("top", -0.2)), z))
			c.draw_circle(top, maxf(2.0, k * 0.05), Color(ACE, fog * (0.6 + 0.4 * sin(anim_t * 8.0))))
		"drone":
			var col := Color(Color("ffd23c") if o.hit <= 0.0 else HomeKit.WHITE, fog)
			HomeKit.glow_circle(c, p, o.r * k, col, w)
			c.draw_circle(p, o.r * k * 0.35, col)
		"diver":
			var col := Color(Color("ff7a2b") if o.hit <= 0.0 else HomeKit.WHITE, fog)
			var r: float = o.r * k
			var pts := PackedVector2Array([p + Vector2(0, r).rotated(o.t * 3.0), p + Vector2(0.8 * r, -0.6 * r).rotated(o.t * 3.0), p + Vector2(-0.8 * r, -0.6 * r).rotated(o.t * 3.0), p + Vector2(0, r).rotated(o.t * 3.0)])
			HomeKit.glow_polyline(c, pts, col, w, true)
		"gunship":
			var col := Color(ACE if o.hit <= 0.0 else HomeKit.WHITE, fog)
			var r: float = o.r * k
			var rc := Rect2(p - Vector2(r, r * 0.4), Vector2(r * 2.0, r * 0.8))
			c.draw_rect(rc, Color(col.darkened(0.7), 0.7 * fog))
			HomeKit.glow_rect(c, rc, col, w)
			c.draw_circle(p, r * 0.15, Color(SHOT, fog))
		"mine":
			var col := Color(Color("ff3040"), fog * (0.7 + 0.3 * sin(o.t * 8.0)))
			var r: float = o.r * k
			var spikes := PackedVector2Array()
			for i in 6:
				var d := Vector2.from_angle(TAU * i / 6.0 + o.t) * r
				spikes.append_array([p + d * 0.6, p + d * 1.3])
			c.draw_multiline(spikes, col, w)
			HomeKit.glow_circle(c, p, r * 0.6, col, w)
		"bridge":
			var a := _proj(Vector3(-12.0, o.y - o.r, z))
			var b := _proj(Vector3(12.0, o.y + o.r, z))
			var rc := Rect2(a, b - a)
			var gc: Color = LOOK_COLORS["skyline"]
			c.draw_rect(rc, Color(gc.darkened(0.8), 0.75 * fog))
			HomeKit.glow_rect(c, rc, Color(gc, fog), w)
		"power":
			var pw: String = o.get("pw", "")
			var cat := "w" if pw.begins_with("w_") else ("s" if pw.begins_with("s_") else ("t" if pw in ["rapid", "wing"] else "h"))
			var col := Color(POWER_COLORS[cat], fog)
			var r: float = 0.24 * k
			var sq := absf(cos(o.t * 3.0))
			var dia := PackedVector2Array([p + Vector2(0, -r * 1.3), p + Vector2(r * sq, 0), p + Vector2(0, r * 1.3), p + Vector2(-r * sq, 0), p + Vector2(0, -r * 1.3)])
			HomeKit.glow_polyline(c, dia, col, w * 1.3, true)
			HomeKit.glow_circle(c, p, r * 1.6, Color(col, fog * 0.5), w)
		"ring":
			var r: float = o.r * k
			HomeKit.glow_circle(c, p, r, Color(RING, fog), w * 1.2)
			HomeKit.glow_circle(c, p, r * (0.8 + 0.06 * sin(anim_t * 6.0)), Color(RING, fog * 0.5), w * 0.8)

func _draw_boss(c: CanvasItem, b: Dictionary) -> void:
	var z: float = b.z
	var p := _proj(Vector3(b.x, b.y, z))
	var k := _scale(z)
	var col: Color = BOSS_COLORS.get(b.get("kind", "core"), ENEMY) if b.hit <= 0.0 else HomeKit.WHITE
	var w := clampf(k * 0.012, 1.5, 3.0)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 6:
		var a: float = TAU * i / 6.0 + b.spin
		outer.append(p + Vector2(cos(a), sin(a)) * 0.95 * k * (1.3 if b.get("kind", "") == "carrier" else 1.0))
		inner.append(p + Vector2(cos(a + PI / 6.0), sin(a + PI / 6.0)) * 0.6 * k)
	c.draw_colored_polygon(outer, Color(col.darkened(0.8), 0.6))
	HomeKit.glow_polyline(c, outer, col, w, true)
	HomeKit.glow_polyline(c, inner, HomeKit.PURPLE, w, true)
	for i in 6:
		c.draw_line(outer[i], inner[i], Color(col, 0.6), 1.5)
	var pulse := 0.3 + 0.05 * sin(anim_t * 10.0)
	c.draw_circle(p, pulse * k, Color(SHOT, 0.35))
	HomeKit.glow_circle(c, p, pulse * k, SHOT, w)
	c.draw_circle(p, 0.1 * k, HomeKit.WHITE)

## The player's ship is a small 3D model (like the Landing picture: swept wings,
## three engines, wing cannons), projected with the same camera as the world, so
## when it flies high you see its underside and when it dives you see the top.
const SHIP_SCALE := 0.62
const SHIP_VERTS := [
	Vector3(0, 0, 0.75), Vector3(0, -0.13, 0.15), Vector3(0, 0.10, 0.15),   # 0 nose, 1 canopy, 2 belly
	Vector3(0, -0.07, -0.35), Vector3(0, 0.06, -0.35),                      # 3 tail top, 4 tail bottom
	Vector3(-0.55, 0.04, -0.30), Vector3(0.55, 0.04, -0.30),                # 5 left tip, 6 right tip
	Vector3(-0.16, 0, 0.2), Vector3(0.16, 0, 0.2),                          # 7 left root, 8 right root
]
## Each face: [a, b, c, top?]; top faces get the lit hull, bottom ones the dark belly.
const SHIP_FACES := [
	[0, 1, 7, true], [0, 8, 1, true], [1, 7, 3, true], [1, 3, 8, true],
	[7, 5, 3, true], [8, 3, 6, true],
	[0, 7, 2, false], [0, 2, 8, false], [2, 7, 4, false], [2, 4, 8, false],
	[7, 5, 4, false], [8, 4, 6, false],
]
const ENGINES := [Vector3(-0.15, 0.0, -0.35), Vector3(0, 0.0, -0.35), Vector3(0.15, 0.0, -0.35)]

func _draw_ship(c: CanvasItem, roll: float) -> void:
	var rel: Vector2 = engine.ship - _cam()
	var base := rel * Vector2(1.0, V_STRETCH)
	var cam_m := Vector3(-rel.x, -rel.y * V_STRETCH * 1.5, -Z0)   # camera in ship space
	var f := _f()
	var pts: Array = []
	var mv: Array = []
	for v in SHIP_VERTS:
		var m: Vector3 = Vector3(v.x * SHIP_SCALE, v.y * SHIP_SCALE, v.z * SHIP_SCALE)
		var xy := Vector2(m.x, m.y).rotated(roll)
		m = Vector3(xy.x, xy.y, m.z)
		mv.append(m)
		pts.append(_center() + (base + xy) * f / (m.z + Z0))
	var faces: Array = []
	for fc in SHIP_FACES:
		var a: Vector3 = mv[fc[0]]
		var b: Vector3 = mv[fc[1]]
		var d: Vector3 = mv[fc[2]]
		var n := (b - a).cross(d - a)
		if (n.y < 0.0) != fc[3]:
			n = -n
		var cen := (a + b + d) / 3.0
		if n.dot(cam_m - cen) <= 0.0:
			continue
		faces.append([cen.z, fc])
	faces.sort_custom(func(x, y): return x[0] > y[0])
	var under := Color("5a2fa8")
	for e in faces:
		var fc: Array = e[1]
		var tri := PackedVector2Array([pts[fc[0]], pts[fc[1]], pts[fc[2]]])
		if fc[3]:
			c.draw_colored_polygon(tri, SHIP.darkened(0.55))
			c.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(SHIP, 0.9), 1.6)
		else:
			c.draw_colored_polygon(tri, under.darkened(0.45))
			c.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(ENEMY, 0.8), 1.6)
	# Orange trim along the wing leading edges and the wing cannons.
	for sd in [5, 6]:
		c.draw_line(pts[0], pts[sd], Color(SHOT, 0.85), 1.6)
		var tip: Vector3 = mv[sd]
		var fwd := _center() + (base + Vector2(tip.x, tip.y)) * f / (tip.z + 0.55 * SHIP_SCALE + Z0)
		HomeKit.glow_line(c, pts[sd], fwd, SHIP, 2.2)
	c.draw_circle(pts[1], maxf(2.0, f / Z0 * 0.02), HomeKit.WHITE)
	# Three engine flames streaming back towards the camera.
	for en in ENGINES:
		var m := Vector3(en.x * SHIP_SCALE, en.y * SHIP_SCALE, en.z * SHIP_SCALE)
		var xy := Vector2(m.x, m.y).rotated(roll)
		var p0 := _center() + (base + xy) * f / (m.z + Z0)
		var p1 := _center() + (base + xy) * f / (m.z - randf_range(0.3, 0.55) + Z0)
		HomeKit.glow_line(c, p0, p1, SHOT, 2.5)
		c.draw_circle(p0, maxf(2.0, f / Z0 * 0.022), Color(SHOT, 0.9))

## Flat wireframe ship for the Landing logo.
func _draw_logo_ship(c: CanvasItem, p: Vector2, r: float, bank: float) -> void:
	var body := PackedVector2Array()
	for v in [Vector2(0, -0.9), Vector2(0.3, 0.1), Vector2(1.0, 0.45), Vector2(0.3, 0.35), Vector2(0, 0.55), Vector2(-0.3, 0.35), Vector2(-1.0, 0.45), Vector2(-0.3, 0.1)]:
		body.append(p + (v as Vector2).rotated(bank) * r)
	c.draw_colored_polygon(body, Color(SHIP.darkened(0.6), 0.6))
	HomeKit.glow_polyline(c, body, SHIP, 2.2, true)
	c.draw_line(p + Vector2(0, -0.9).rotated(bank) * r, p + Vector2(0, 0.55).rotated(bank) * r, Color(SHIP, 0.6), 1.5)
	c.draw_circle(p + Vector2(0, -0.2).rotated(bank) * r, r * 0.1, HomeKit.WHITE)
	for sd in [-1.0, 1.0]:
		var e := p + Vector2(sd * 0.22, 0.45).rotated(bank) * r
		var f := randf_range(0.25, 0.5) * r
		HomeKit.glow_line(c, e, e + Vector2(0, f).rotated(bank), SHOT, 2.0)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var o := Vector2(s.x / 2.0, s.y * 0.62)
	var k := minf(s.y / 170.0, 1.4)
	var gc: Color = LOOK_COLORS["planet"]
	for i in 6:
		var y := o.y + 10.0 * k + pow(i / 5.0, 2.0) * 60.0 * k
		c.draw_line(Vector2(o.x - 200 * k, y), Vector2(o.x + 200 * k, y), Color(gc, 0.3 + i * 0.1), 1.5)
	for i in 11:
		var x := (i - 5) * 40.0 * k
		c.draw_line(Vector2(o.x + x * 0.15, o.y + 10 * k), Vector2(o.x + x * 1.4, o.y + 70 * k), Color(gc, 0.5), 1.2, true)
	HomeKit.glow_line(c, Vector2(o.x - 200 * k, o.y + 10 * k), Vector2(o.x + 200 * k, o.y + 10 * k), gc, 1.5)
	HomeKit.glow_circle(c, o + Vector2(70, -70) * k, 22 * k, RING, 2.0)
	var fp := o + Vector2(-90, -78) * k
	var pts := PackedVector2Array()
	for v in [Vector2(0, -0.35), Vector2(1, 0.15), Vector2(0.25, 0.05), Vector2(0, 0.45), Vector2(-0.25, 0.05), Vector2(-1, 0.15)]:
		pts.append(fp + v * 30.0 * k)
	HomeKit.glow_polyline(c, pts, ENEMY, 2.0, true)
	_draw_logo_ship(c, o + Vector2(0, -18) * k, 52.0 * k, 0.15)
	HomeKit.glow_line(c, o + Vector2(-12, -60) * k, o + Vector2(-30, -110) * k, RING, 2.0)

# ---------- pause / save ----------

func _on_pause() -> void:
	keys.clear()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Stage, score, ships and bombs; Resume starts that stage over.
func _save_game() -> void:
	if not started or engine.state == "over":
		return
	if engine.state == "dead" and engine.ships <= 0:
		# The last ship is lost: leaving in the second before the card came back with a free ship (2026-12-23).
		after = 0.0
		engine.next()
		_game_over()
		return
	var st: int = engine.stage + (1 if engine.state == "clear" else 0)
	var ships: int = engine.ships if engine.state != "dead" else maxi(1, engine.ships)
	SaveUtil.write(SAVE_PATH, {"stage": st, "score": engine.score, "ships": ships, "bombs": engine.bombs, "diff": engine.diff,
		"weapon": engine.weapon, "wlevel": engine.wlevel, "special": engine.special, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Stage %d") % int(d.get("stage", 1)) + "   ·   " + tr("Score: %d") % int(d.get("score", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_new_game(1)
		return
	engine.reset(int(d.get("diff", 1)))
	helped = bool(d.get("helped", false))
	engine.stage = maxi(1, int(d.get("stage", 1)))
	engine.score = int(d.get("score", 0))
	engine.ships = clampi(int(d.get("ships", 3)), 1, 3)
	engine.bombs = clampi(int(d.get("bombs", 3)), 0, SrEngine.MAX_BOMBS)
	var w := str(d.get("weapon", "twin"))
	engine.weapon = w if w in SrEngine.WEAPONS else "twin"
	engine.wlevel = clampi(int(d.get("wlevel", 1)), 1, 3)
	var sp := str(d.get("special", "nova"))
	engine.special = sp if sp in SrEngine.SPECIALS else "nova"
	engine.start_stage()
	_begin()

func _buzz() -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(40)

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

# ---------- helps (STANDARDS §17) ----------

## 🛡 help: the shield back to full.
func _help_shield() -> bool:
	if not started or engine.state != "play" or engine.shield >= SrEngine.MAX_SHIELD:
		return false
	engine.shield = SrEngine.MAX_SHIELD
	_sfx("powerup")
	return true

# ---------- Reloaded: the 3D look (owner 2026-12-02; planets since 2026-12-13) ----------

func _apply_look() -> void:
	if view_box:
		view_box.visible = city_view
	if backdrop:
		backdrop.visible = not city_view

func _toggle_look() -> void:
	city_view = not city_view
	SaveUtil.write(LOOK_PATH, {"city": city_view})
	_apply_look()
	_show_banner(tr("Reloaded: alien worlds") if city_view else tr("Retro look"), 1.5)
	field.queue_redraw()

func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_skin(skin == "voodoo")

func _current_skin() -> String:
	return skin

## Weather of the world on screen (owner 2026-12-13, planets): dust blowing across the
## dunes, snow on the ice moon, embers rising off the lava, spores drifting on the jungle
## moon, sparkles on the crystal world; none high up. Skull Mode adds bats. Batched
## multilines: cheap. Per kind: direction, speed, streak length, count, colour, wobble.
const WEATHER := {
	"dust": {"dir": Vector2(-1.0, 0.18), "speed": [500.0, 900.0], "len": [10.0, 26.0], "n": 90, "col": Color(1.0, 0.75, 0.5), "wob": 0.0},
	"snow": {"dir": Vector2(-0.25, 1.0), "speed": [90.0, 220.0], "len": [2.0, 5.0], "n": 110, "col": Color(0.92, 0.97, 1.0), "wob": 40.0},
	"embers": {"dir": Vector2(0.15, -1.0), "speed": [60.0, 170.0], "len": [3.0, 7.0], "n": 70, "col": Color(1.0, 0.55, 0.15), "wob": 50.0},
	"spores": {"dir": Vector2(0.4, -0.3), "speed": [20.0, 60.0], "len": [2.0, 4.0], "n": 60, "col": Color(0.6, 1.0, 0.6), "wob": 30.0},
	"sparkle": {"dir": Vector2(0.0, 1.0), "speed": [15.0, 40.0], "len": [2.0, 6.0], "n": 50, "col": Color(0.9, 0.7, 1.0), "wob": 0.0},
}
var weather_kind := ""

func _tick_weather(dt: float) -> void:
	var s := field.size
	if s.x <= 0.0:
		return
	var kind: String = world.weather() if world else ""
	if kind != weather_kind:
		weather_kind = kind
		drops.clear()
	var w: Dictionary = WEATHER.get(kind, {})
	var want: int = 0 if w.is_empty() else int(w.n) / (2 if skin == "voodoo" else 1)
	while drops.size() < want:
		drops.append([Vector2(randf() * s.x, randf() * s.y), randf_range(w.speed[0], w.speed[1]), randf_range(w.len[0], w.len[1]), randf() * TAU])
	while drops.size() > want:
		drops.pop_back()
	if not w.is_empty():
		var dir: Vector2 = (w.dir as Vector2).normalized()
		var wob: float = w.wob
		for d in drops:
			d[0] += dir * float(d[1]) * dt + Vector2(sin(anim_t * 1.7 + float(d[3])) * wob * dt, 0.0)
			if d[0].y > s.y + 20.0 or d[0].y < -20.0 or d[0].x < -40.0 or d[0].x > s.x + 40.0:
				# Back in from the side the weather comes from.
				if absf(dir.x) > absf(dir.y):
					d[0] = Vector2(s.x + randf() * 40.0 if dir.x < 0.0 else -randf() * 40.0, randf() * s.y)
				else:
					d[0] = Vector2(randf() * s.x, -randf() * 20.0 if dir.y > 0.0 else s.y + randf() * 20.0)
	if skin == "voodoo":
		while bats.size() < 7:
			bats.append([Vector2(randf() * s.x, randf_range(s.y * 0.05, s.y * 0.4)), Vector2(randf_range(-160, 160), randf_range(-20, 20)), randf() * TAU])
		for b in bats:
			b[0] += b[1] * dt
			b[1].y += sin(anim_t * 2.0 + b[2]) * 30.0 * dt
			if b[0].x < -60.0:
				b[0].x = s.x + 50.0
			elif b[0].x > s.x + 60.0:
				b[0].x = -50.0
	else:
		bats.clear()

func _draw_weather(c: Control, s: Vector2) -> void:
	var w: Dictionary = WEATHER.get(weather_kind, {})
	if not drops.is_empty() and not w.is_empty():
		var near := PackedVector2Array()
		var far := PackedVector2Array()
		var dir: Vector2 = (w.dir as Vector2).normalized()
		var twinkle := weather_kind == "sparkle"
		for i in drops.size():
			var p: Vector2 = drops[i][0]
			var ln: float = float(drops[i][2])
			if twinkle:
				ln *= 0.5 + 0.5 * sin(anim_t * 5.0 + float(drops[i][3]))
				near.append_array([p - Vector2(ln, 0), p + Vector2(ln, 0), p - Vector2(0, ln), p + Vector2(0, ln)])
				continue
			var tip: Vector2 = p - dir * ln
			if i % 3 == 0:
				near.append_array([p, tip])
			else:
				far.append_array([p, tip * 0.6 + p * 0.4])
		var rc: Color = w.col if skin != "voodoo" else (w.col as Color).lerp(Color(0.7, 1.0, 0.7), 0.5)
		if not far.is_empty():
			c.draw_multiline(far, Color(rc, 0.3), 1.5)
		c.draw_multiline(near, Color(rc, 0.55), 2.5)
	if not bats.is_empty():
		var wings := PackedVector2Array()
		for b in bats:
			var p: Vector2 = b[0]
			var flap := sin(anim_t * 14.0 + float(b[2])) * 9.0
			for sx in [-1.0, 1.0]:
				var tip := p + Vector2(sx * 24.0, -flap)
				var mid := p + Vector2(sx * 12.0, -flap * 0.4 - 6.0)
				var low := p + Vector2(sx * 14.0, 6.0)
				wings.append_array([p, mid, mid, tip, tip, low, low, p])
		c.draw_multiline(wings, Color(0.05, 0.0, 0.08, 0.95), 4.0)
		c.draw_multiline(wings, Color(0.6, 0.2, 1.0, 0.5), 1.0)

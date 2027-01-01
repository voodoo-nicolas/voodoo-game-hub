extends Control

## Moon Lander: hold ⟲ / ⟳ to tilt and 🔥 to fire the engine. Land gently
## and upright on a pad.

## Two games in one: Classic is drawn and run here, as it always was; RELOADED (3D, modes, hangar) is
## moon_lander_flight.gd. Menus: moon_lander_carousel.gd (until 2026-12-29 the S4 Monument Landing, docs/MENU_STYLES.md).
const Carousel = preload("res://scripts/games/moon_lander/moon_lander_carousel.gd")
const MlEngine = preload("res://scripts/games/moon_lander/moon_lander_engine.gd")
const Flight = preload("res://scripts/games/moon_lander/moon_lander_flight.gd")
const Ships = preload("res://scripts/games/moon_lander/moon_lander_ships.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
const HomeKit = preload("res://scripts/games/moon_lander/home_kit.gd")
const SoundLib = preload("res://scripts/games/moon_lander/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"win": "reward/accomplished", "explode": "scifi/explosion_crunch", "powerup": "reward/powerup"}
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/moon_lander/moon_lander_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://moon_lander_save.json"

const LANDER := Color("29e6ff")
const GROUND := Color("9b4dff")
const PAD := Color("7dff3a")
const SAFE := Color("7dff3a")
const DANGER := Color("ff4f9a")
const PAUSE_AFTER := 1.8

const LOOK_PATH := "user://moon_lander_look.json"
const PAINTS := Ships.PAINTS          # [name, Classic outline, RELOADED foil, RELOADED cabin, price]

var paint := 0         # picked in the hangar
var voodoo_on := false
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var turn_left := false
var turn_right := false
var thrust := false
var after: float = 0.0
var banner := ""
var stars: Array = []
var debris: Array = []
var reloaded := false
var rl = Flight.new()

var field: Control
var classic: Control            # everything on Classic's screen
var score_label: Label
var hud_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/moon_lander/moon_lander_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = MlEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		paint = clampi(int(look.get("paint", 0)), 0, PAINTS.size() - 1)
		rl.load_look(look)
	var m = get_node_or_null("/root/Music")   # apps before v0.33 play none
	if m:
		m.play("calm", self, 2, 2.0)
	_build_ui()
	_test_build_name()
	var r := RandomNumberGenerator.new()
	for i in 80:
		stars.append([Vector2(r.randf(), r.randf() * 0.6), r.randf_range(0.5, 1.6)])

## A test build names itself: the first line of VERSION.txt beside the program, small in a corner (owner 2026-12-27: a
## visible version number on every build). Phones and the hub have no such file and show nothing.
func _test_build_name() -> void:
	if OS.has_feature("mobile") or OS.has_feature("web") or OS.has_feature("editor"):
		return
	var path := OS.get_executable_path().get_base_dir().path_join("VERSION.txt")
	if not FileAccess.file_exists(path):
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var l := Label.new()
	l.text = FileAccess.open(path, FileAccess.READ).get_line().strip_edges().left(60)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	l.position += Vector2(8, -6)
	layer.add_child(l)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and home and ((started and engine.state != "over") or rl.started):
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	rl.game = self
	add_child(rl)

	var root := VBoxContainer.new()
	classic = root
	root.visible = false
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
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
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	hud_label = Label.new()
	hud_label.custom_minimum_size = Vector2(150, 64)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hud_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", LANDER.lerp(Color.WHITE, 0.7))
	score_label.add_theme_color_override("font_outline_color", Color(LANDER, 0.5))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(150, 0)
	bar.add_child(spacer)

	var fm := MarginContainer.new()
	field_margin = fm
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_left", 8)
	fm.add_theme_constant_override("margin_right", 8)
	root.add_child(fm)
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.draw.connect(_draw_field)
	field.resized.connect(_on_field_resized)
	fm.add_child(field)

	var cm := MarginContainer.new()
	pad_room = cm
	cm.add_theme_constant_override("margin_bottom", 30)
	cm.add_theme_constant_override("margin_top", 8)
	root.add_child(cm)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 18)
	cm.add_child(controls)
	for spec in [["⟲", "left", 150], ["🔥", "thrust", 230], ["⟳", "right", 150]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(spec[2], 110)
		b.add_theme_font_size_override("font_size", 48)
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("sfx", "")
		b.button_down.connect(_hold.bind(spec[1], true))
		b.button_up.connect(_hold.bind(spec[1], false))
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
	add_child(rl.card)
	rl.card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_colors": [Color("f2f4ff"), Color("ffb02e"), Color("c9d2ff")],
		"landing_colors": [Color("020309"), Color("1b1d3a")],
		"help": HELP,
		"info": info,
		"accent": LANDER,
		"play_look": "own",    # STANDARDS §9.8a: the menus draw their own PLAY (moon_lander_plate.gd)
		"play_dress": _dress_resume,
		"subtitle": "Gentle on the engine, gentle on the ground. Land on a pad.",
		"modes": [{"text": "▶  " + tr("Play"), "sub": "3 landers · new terrain every landing", "action": _new_game},
			{"text": "🚀  " + tr("RELOADED"), "sub": "Huge maps, deep canyons, a new look", "action": rl.play_mode.bind("expedition")}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": rl.add_options,
		# (until 2026-12-24: "helps": [{"text": "❤ Extra lander", "how": "Gives you one more lander.", "action": _help_life}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After a crash you go on from the last safe place, with everything done so far. Once a flight. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
		"board_note": "Classic games: everyone flies the same lander.",
	})
	add_child(home)
	_layout()
	if info:
		add_child(info)
	_open_wanted.call_deferred()
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # right of the score, above the sky
	add_child(drawer)

var field_margin: MarginContainer
var pad_room: MarginContainer

## Tall: the stick and button sit under the field. Wide: beside it (until 2026-12-24 the room under it was kept there
## too, which squashed Classic to a strip). RELOADED has its own screen.
func _layout() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	var wide := size.x > size.y
	pad_room.custom_minimum_size.y = 0.0 if wide else PAD_ROOM
	pad_room.add_theme_constant_override("margin_bottom", 0 if wide else 30)
	for side in ["margin_left", "margin_right"]:
		field_margin.add_theme_constant_override(side, 250 if wide else 8)

func _on_field_resized() -> void:
	field.queue_redraw()

func _hold(what: String, on: bool) -> void:
	match what:
		"left":
			turn_left = on
		"right":
			turn_right = on
		"thrust":
			thrust = on

## The shared Pad (scripts/common/pad/, docs/claude/pad.md). Older apps do not have it and keep the
## on-screen buttons below.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_ROOM := 285.0        # height kept free under the playfield for the Pad's stick + button
var touch_pad: Control = null
var _pad_turn := 0
var _pad_thrust := false

func _add_pad() -> void:
	touch_pad = load(PAD_PATH).new()
	touch_pad.layout_override = "stick_4"
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_pad.visible = false
	add_child(touch_pad)
	for part in ["b", "x", "y", "pause", "info"]:
		touch_pad.set_hidden(part, true)   # tilt with the stick, fire the engine with A
	touch_pad.button_pressed.connect(_on_pad_button)   # RELOADED's abilities: B boost, X shield, Y hover
	touch_pad.set_state("a", {"glyph": "flame", "sub": tr("Engine")})

## Stick left / right tilts, A (or the stick pushed up) fires the engine. Written only when it changes,
## so the keyboard still works.
func _pad_tick() -> void:
	if touch_pad == null:
		return
	touch_pad.visible = (started and not end_dialog.visible) or rl.started
	var v: Vector2 = touch_pad.get_vector("move")
	var turn := -1 if v.x < -0.3 else (1 if v.x > 0.3 else 0)
	if turn != _pad_turn:
		turn_left = turn < 0
		turn_right = turn > 0
		_pad_turn = turn
	var want: bool = touch_pad.is_down("a") or v.y < -0.5
	if want != _pad_thrust:
		thrust = want
		_pad_thrust = want

const ABILITY_KEYS := {KEY_SHIFT: "boost", KEY_E: "shield", KEY_Q: "hover"}

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		match event.keycode:
			KEY_LEFT, KEY_A:
				turn_left = event.pressed
			KEY_RIGHT, KEY_D:
				turn_right = event.pressed
			KEY_UP, KEY_W, KEY_SPACE:
				thrust = event.pressed
			KEY_SHIFT, KEY_E, KEY_Q:
				if event.pressed and not event.echo:
					rl.use(ABILITY_KEYS[event.keycode])
			KEY_F9:
				if event.pressed and not event.echo:
					rl.toggle_dev()

func _on_pad_button(id: String) -> void:
	for k in Flight.PAD_OF:
		if Flight.PAD_OF[k] == id:
			rl.use(k)

## How the lander is steered: x -1..1 (a stick leans as far as it is pushed, a key all the way).
func stick() -> Vector2:
	if touch_pad != null:
		var v: Vector2 = touch_pad.get_vector("move")
		if absf(v.x) > 0.12:
			return v
	return Vector2((1.0 if turn_right else 0.0) - (1.0 if turn_left else 0.0), 0.0)

# ---------- game flow ----------

func _new_game() -> void:
	_start()

## Restart / Play Again keep the mode you were playing.
func _restart() -> void:
	if reloaded:
		rl.restart()
	else:
		_start()

func enter_reloaded() -> void:
	started = false
	reloaded = true
	classic.visible = false
	end_dialog.visible = false
	rl.visible = true

func _start() -> void:
	SaveUtil.delete(SAVE_PATH)
	rl.leave()
	rl.visible = false
	rl.port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rl.world.awake = false
	classic.visible = true
	reloaded = false
	if touch_pad != null:
		for part in Flight.PAD_OF.values():
			touch_pad.set_hidden(part, true)
	engine = MlEngine.new()
	engine.reset(field.size if field.size.x > 0 else Vector2(704, 900))
	started = true
	helped = false
	after = 0.0
	banner = ""
	debris.clear()
	end_dialog.visible = false
	_update_hud()

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Level %d") % engine.level + "\n" + "▲".repeat(maxi(0, engine.landers))

func _process(delta: float) -> void:
	# The kit's Classic retro filter snaps every saturated colour to one flat primary: on
	# RELOADED's warm worlds (Mars, Dune World) the whole map turned one flat orange with no
	# definition (owner 2026-12-11, "level 10, 11 ... all just yellow, orange"). RELOADED
	# keeps its own painted look, as in City Defense and Sky Hop.
	var rf := get_node_or_null("RetroFilter") as CanvasItem
	if rf:
		rf.visible = false   # Classic too since 2026-12-24: it ate the shading (was: not reloaded)
	_pad_tick()
	if not started:
		return
	delta = minf(delta, 0.05)
	for d in debris:
		d[0] += d[1] * delta
		d[1].y += engine.gravity() * delta
		d[2] -= delta
	debris = debris.filter(func(d): return d[2] > 0.0)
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
	var turn := (1 if turn_right else 0) - (1 if turn_left else 0)
	var res: String = engine.step(delta, turn, thrust)
	if res == "landed":
		_sfx("win")
		banner = tr("Landed! +%d") % engine.landing_points()
		after = PAUSE_AFTER
		if info:
			info.add("Landings")
			if engine.last_pad.mult == 5:
				info.add("Landings on ×5 pads")
		_update_hud()
	elif res == "crashed":
		_sfx("explode")
		banner = tr("Crashed!")
		after = PAUSE_AFTER
		for i in 24:
			debris.append([engine.pos, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(30, 160), randf_range(0.6, 1.6)])
		_update_hud()
	field.queue_redraw()

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("Out of landers!") + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Level %d") % engine.level + _helped_note()
	if helped:
		pass   # a game with a Continue never reaches a record: counted at its first last crash
	elif info:
		info.add("Games played")
		info.high("Highest level", engine.level)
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
			if not first and not c.has_meta("ml_bare"):
				c.set_meta("ml_bare", true)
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

## Three landers again on the same level, score kept. Once a game.
func _help_continue() -> bool:
	if reloaded:
		return rl.help_continue()
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	started = true
	after = 0.0
	banner = ""
	debris.clear()
	end_dialog.visible = false
	_sfx("powerup")
	_update_hud()
	_save_game()
	return true

# ---------- looks ----------

func _paint() -> Array:
	return PAINTS[paint] if rl.may_paint(paint) else PAINTS[0]

## The kit's Look: Voodoo = a skull hangs in Classic's sky, violet ground, and a skull is painted on the lander.
func _set_skin(name: String) -> void:
	voodoo_on = name == "voodoo"
	rl.set_skull(voodoo_on)
	field.queue_redraw()

func set_paint(i: int) -> void:
	paint = i
	save_look()

func save_look() -> void:
	var d: Dictionary = rl.look()
	d["paint"] = paint
	SaveUtil.write(LOOK_PATH, d)

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:            # Classic
	seed(4)
	home.play_now(_new_game)

func review_over() -> void:
	engine.score = 2140
	engine.landers = 0
	engine.state = "over"
	_game_over()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

func review_screen(id: String) -> void:
	home.go_screen(id)

func review_tab(id: String) -> void:
	home._style._pick_tab(id)

func review_fly(mode: String, lv: String) -> void:
	home.play_now(rl.start.bind(mode, int(lv)))

## The end of the flight that runs: "won" or "lost".
func review_end(how: String) -> void:
	rl.e.flight_time = 40.0
	rl.e.state = "landed" if how == "won" else "crashed"
	rl._finish(how == "won")
	rl._show_card()

## The testing panel: "" opens or closes it, else the name of one of its buttons.
func review_dev(what: String) -> void:
	if what == "":
		rl.toggle_dev()
	else:
		rl._dev_marks[what].pressed.emit()

func review_no_help() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	rl._show_card()
	rl._on_card("continue")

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

## World -> field: the world was made for the field's size at the start.
func _k() -> Vector2:
	return field.size / engine.size

func _draw_field() -> void:
	var s := field.size
	field.draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.012, 0.04))
	for st in stars:
		_dot(field, st[0] * s, st[1] * 1.8, Color(1, 1, 1, 0.6))
	var far := Vector2(s.x * 0.78, s.y * 0.17)
	var fr := minf(s.x, s.y) * 0.075
	if voodoo_on:
		_dot(field, far, fr * 2.4, Color(0.7, 0.4, 1.0, 0.25))
		field.draw_texture_rect(_skull_tex(), Rect2(far - Vector2(fr, fr) * 1.2, Vector2(fr, fr) * 2.4), false, Color("e9dcff"))
	else:   # the Earth, lit from the left
		_dot(field, far, fr * 2.2, Color(0.35, 0.6, 1.0, 0.3))
		field.draw_circle(far, fr, Color("16294f"))
		field.draw_circle(far - Vector2(fr * 0.16, fr * 0.1), fr * 0.82, Color("2f6fc4"))
		_dot(field, far - Vector2(fr * 0.35, fr * 0.3), fr * 0.62, Color(0.85, 0.95, 1.0, 0.75))
	if engine.terrain.is_empty():
		return
	var k := _k()
	var pts := PackedVector2Array()
	for p in engine.terrain:
		pts.append(p * k)
	var fill := pts.duplicate()
	fill.append(Vector2(s.x, s.y))
	fill.append(Vector2(0, s.y))
	var gcol := GROUND if voodoo_on else Color("9aa3c4")
	field.draw_colored_polygon(fill, gcol.darkened(0.78))
	for i in pts.size() - 1:   # slopes facing the light are brighter
		var up := clampf(0.5 + (pts[i].y - pts[i + 1].y) / 160.0, 0.15, 1.0)
		var deep := Vector2(0, 46)
		field.draw_primitive(PackedVector2Array([pts[i], pts[i + 1], pts[i + 1] + deep, pts[i] + deep]),
			PackedColorArray([Color(gcol, 0.55 * up), Color(gcol, 0.55 * up), Color(gcol, 0.0), Color(gcol, 0.0)]), PackedVector2Array())
	HomeKit.glow_polyline(field, pts, gcol, 2.0)
	var font := ThemeDB.fallback_font
	for p in engine.pads:
		var a := Vector2(p.x0, p.y) * k
		var b := Vector2(p.x1, p.y) * k
		HomeKit.glow_line(field, a, b, PAD, 4.0)
		field.draw_string(font, Vector2(a.x, a.y + 30), "×%d" % p.mult, HORIZONTAL_ALIGNMENT_CENTER, b.x - a.x, 22, PAD)
	for d in debris:
		_dot(field, d[0] * k, 5.0, Color(HomeKit.GOLD, clampf(d[2], 0.0, 1.0)))
	if engine.state != "crashed" and engine.state != "over":
		_draw_lander(field, engine.pos * k, engine.angle, 1.0, thrust and engine.fuel > 0.0 and engine.state == "flying")
	_draw_hud(s)

## HUD: fuel, speeds (green when safe), altitude; the banner.
func _draw_hud(s: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var safe_vy: bool = engine.vel.y <= engine.safe_vy()
	var safe_vx: bool = absf(engine.vel.x) <= engine.safe_vx()
	var safe_a: bool = absf(engine.angle) <= engine.safe_tilt()
	var y := 26.0
	field.draw_rect(Rect2(14, y - 14, 160, 14), Color(1, 1, 1, 0.1))
	var fuel_k: float = engine.fuel / engine.max_fuel()
	field.draw_rect(Rect2(14, y - 14, 160 * clampf(fuel_k, 0.0, 1.0), 14), HomeKit.GOLD if fuel_k > 0.25 else DANGER)
	field.draw_string(font, Vector2(182, y), tr("Fuel"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, HomeKit.DIM)
	field.draw_string(font, Vector2(14, y + 28), tr("Down: %d") % int(engine.vel.y), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, SAFE if safe_vy else DANGER)
	field.draw_string(font, Vector2(14, y + 54), tr("Sideways: %d") % int(absf(engine.vel.x)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, SAFE if safe_vx else DANGER)
	field.draw_string(font, Vector2(14, y + 80), tr("Tilt: %d°") % int(rad_to_deg(engine.angle)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, SAFE if safe_a else DANGER)
	field.draw_string(font, Vector2(14, y + 106), tr("Height: %d") % int(engine.altitude()), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, HomeKit.DIM)
	if banner != "":
		HomeKit.glow_text(field, Vector2(s.x / 2.0, s.y * 0.33), banner, 40, SAFE if engine.state == "landed" else DANGER)

func _draw_lander(c: CanvasItem, p: Vector2, a: float, sc: float, flame: bool) -> void:
	var t := Transform2D(a, p)
	var body := PackedVector2Array([Vector2(-11, -14), Vector2(11, -14), Vector2(14, 4), Vector2(-14, 4)])
	var pts := PackedVector2Array()
	for v in body:
		pts.append(t * (v * sc))
	var col: Color = _paint()[1]
	c.draw_colored_polygon(pts, col.darkened(0.6))
	HomeKit.glow_polyline(c, pts, col, 2.0, true)
	for side in [-1, 1]:
		HomeKit.glow_line(c, t * (Vector2(side * 10, 4) * sc), t * (Vector2(side * 16, 18) * sc), col, 1.8)
		HomeKit.glow_line(c, t * (Vector2(side * 19, 18) * sc), t * (Vector2(side * 13, 18) * sc), col, 1.8)
	if voodoo_on:
		_decal(c, p, a, Vector2(0, -5) * sc, 8.0 * sc)
	else:
		c.draw_circle(t * (Vector2(0, -6) * sc), 4.0 * sc, Color(col, 0.7))
	if flame:
		var f := randf_range(16.0, 30.0)
		HomeKit.glow_polyline(c, PackedVector2Array([t * (Vector2(-6, 6) * sc), t * (Vector2(0, 6 + f) * sc), t * (Vector2(6, 6) * sc)]), HomeKit.GOLD, 2.0)

## A small skull painted on the hull.
func _decal(c: CanvasItem, p: Vector2, a: float, at: Vector2, r: float) -> void:
	c.draw_set_transform(p, a, Vector2.ONE)
	c.draw_texture_rect(_skull_tex(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color.WHITE)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------- pause / save ----------

func _on_pause() -> void:
	turn_left = false
	turn_right = false
	thrust = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## Back to the menus on one of their screens (the campaign's map, the race tracks).
func home_at(id: String) -> void:
	Engine.set_meta("moon_lander_open", id)
	home.go_home()

func _open_wanted() -> void:
	if Engine.has_meta("moon_lander_open"):
		var id := str(Engine.get_meta("moon_lander_open"))
		Engine.remove_meta("moon_lander_open")
		home.go_screen(id)

## Score, level and landers left; Resume starts a fresh descent.
func _save_game() -> void:
	if reloaded:
		rl.save_run()
		return
	if not started or engine.state == "over":
		return
	if engine.state == "crashed" and engine.landers <= 0:   # left during the last crash: that game is over (it used to come back with a lander)
		after = 0.0
		engine.next()
		_game_over()
		return
	SaveUtil.write(SAVE_PATH, {"reloaded": false, "score": engine.score, "level": engine.level + (1 if engine.state == "landed" else 0),
		"landers": engine.landers, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	if bool(d.get("reloaded", false)):
		return rl.resume_text(d)
	return tr("Classic") + "   ·   " + tr("Level %d") % int(d.get("level", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d != null and bool(d.get("reloaded", false)):
		rl.load_run(d)
		return
	_start()
	if d == null:
		return
	helped = bool(d.get("helped", false))
	engine.score = int(d.get("score", 0))
	engine.level = maxi(1, int(d.get("level", 1)))
	engine.landers = maxi(1, int(d.get("landers", 3)))
	engine.new_terrain()
	_update_hud()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## The pause menu's RESUME stands on the landing pad like PLAY; the menus dress their own buttons, Classic's cards stay.
func _dress_resume(b: Button) -> void:
	if b == home._pause_resume and not b.has_node("Plate"):
		b.text = b.text.trim_prefix("▶").strip_edges()
		load("res://scripts/games/moon_lander/moon_lander_plate.gd").dress(b, 64)

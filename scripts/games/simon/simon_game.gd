extends Control

## Landing menu style: S9 Arcade Marquee (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/simon/menu_styles.gd")
const SimonEngine = preload("res://scripts/games/simon/simon_engine.gd")
const HomeKit = preload("res://scripts/games/simon/home_kit.gd")
const SoundLib = preload("res://scripts/games/simon/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"buzzer": "ui/error_buzzer"}
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

## Skull mode drawings. Loaded, never preloaded (apps before v0.21).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
const UI = preload("res://scripts/common/ui.gd")

const SAVE_PATH := "user://simon_save.json"   # a game in play (Resume)
const LOOK_PATH := "user://simon_look.json"
const BEST_PATH := "user://simon_best.json"

const PAD_COLORS := [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.95), Color(0.95, 0.75, 0.2), Color(0.4, 0.85, 0.4)]
## Pad colours a subscriber can pick (looks only). The first one is everybody's.
const PAD_SETS := [
	["Classic", PAD_COLORS],
	["Candy", [Color("ff7fb0"), Color("6fc8ff"), Color("ffe27a"), Color("8ff0c0")]],
	["Jewels", [Color("e8206a"), Color("5b4bff"), Color("ff9d1f"), Color("12c9b8")]],
]
## Dark enough to survive Classic's retro filter (home_kit.gd RETRO_SHADER):
## it snaps any colour brighter than 0.34 to one flat primary, so at the old
## 0.45 a dim pad and a lit pad came out identical (lights never seemed to
## light up). Under 0.34 the filter fades the pad toward the background.
const PAD_DIM := 0.25
## Each pad's tone (Hz), the classic four: red, blue, yellow, green.
const PAD_TONES := [310.0, 209.0, 252.0, 415.0]
const FLASH_DURATION := 0.4
const GAP_DURATION := 0.2

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var accepting_input: bool = false
var playing_sequence: bool = false

var status_label: Label
var best_label: Label
var pads: Array = []  # 4 PanelContainer
var over_dialog: ColorRect
var pad_grid: GridContainer
var lit := [false, false, false, false]
var glow := [0.0, 0.0, 0.0, 0.0]   # how bright each pad still is
var pad_set: int = 0               # ⚙ Options: pad colours (subscribers)
var voodoo_on := false
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var best_level: int = 0
var tones: Array = []  # AudioStreamWAV per pad, made in _ready

func _ready() -> void:
	preload("res://scripts/games/simon/simon_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = SimonEngine.new()
	for f in PAD_TONES:
		tones.append(_make_tone(f, FLASH_DURATION))
	_build_ui()
	_load_best()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		pad_set = clampi(int(look.get("pads", 0)), 0, PAD_SETS.size() - 1)
	var m = get_node_or_null("/root/Music")   # apps before v0.33 play none; it stops when a game starts
	if m:
		m.play("calm", self, 0, 1.5)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 20)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_margin.add_child(top_bar)

	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	HomeKit.bare_button(hub_btn, Color.WHITE)   # §19f: no box
	hub_btn.pressed.connect(_on_pause_home)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("Memory Lights")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HomeKit.LIME.lerp(Color.WHITE, 0.7))
	title.add_theme_color_override("font_outline_color", Color(HomeKit.LIME, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	best_label = Label.new()
	best_label.add_theme_font_size_override("font_size", 24)
	best_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85))
	top_bar.add_child(best_label)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 26)
	status_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	pad_grid = GridContainer.new()
	pad_grid.columns = 2
	pad_grid.add_theme_constant_override("h_separation", 14)
	pad_grid.add_theme_constant_override("v_separation", 14)
	pad_grid.set_meta("game_pieces", true)
	box.add_child(pad_grid)

	for i in range(4):
		var pad := PanelContainer.new()
		pad.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		pad.draw.connect(_draw_pad.bind(pad, i))

		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		btn.set_meta("sfx", "")  # the pad plays its own tone
		btn.pressed.connect(_on_pad_pressed.bind(i))
		pad.add_child(btn)

		pad_grid.add_child(pad)
		pads.append(pad)
	center.resized.connect(_fit_pads.bind(center))
	_fit_pads(center)

	_build_over_dialog()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/simon/simon_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best_level > 0:
			info.high("Best level", best_level)
	add_child(SettingsDrawer.new())

## Four square pads as big as the room allows, on a phone and in a wide window.
func _fit_pads(center: Control) -> void:
	var room := center.size if center.size.x > 0.0 else get_viewport_rect().size
	var side: float = clampf(floor(minf((room.x - 48.0 - 14.0) / 2.0, (room.y - 90.0 - 14.0) / 2.0)), 90.0, 300.0)
	for pad in pads:
		pad.custom_minimum_size = Vector2(side, side)

func _colors() -> Array:
	return PAD_SETS[pad_set][1] if pad_set > 0 and HomeKit.full_access() else PAD_COLORS

func _set_lit(i: int, on: bool) -> void:
	lit[i] = on
	if on:
		glow[i] = 1.0
	pads[i].queue_redraw()

func _process(delta: float) -> void:
	for i in 4:
		if not lit[i] and glow[i] > 0.0:   # a light fades out in an eighth of a second, well inside the gap
			glow[i] = maxf(0.0, glow[i] - delta * 8.0)
			pads[i].queue_redraw()

static var _soft: GradientTexture2D

static func _soft_disc() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 128
		_soft.height = 128
	return _soft

## A dark glass tile that fills with light. The lit rim is white, so it never depends on the colour alone.
func _draw_pad(pad: Control, i: int) -> void:
	var r := Rect2(Vector2.ZERO, pad.size)
	var c: Color = _colors()[i]
	var on: float = glow[i]
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(r.size.x * 0.13))
	sb.bg_color = Color(c.r * PAD_DIM, c.g * PAD_DIM, c.b * PAD_DIM).lerp(c, on)
	sb.set_border_width_all(3 if on < 0.5 else 5)
	sb.border_color = Color(c, 0.55).lerp(Color.WHITE, on)
	sb.shadow_color = Color(c, 0.10 + 0.45 * on)
	sb.shadow_size = int(8 + 26 * on)
	pad.draw_style_box(sb, r)
	var m := r.size * 0.5
	pad.draw_texture_rect(_soft_disc(), Rect2(r.position + r.size * 0.06, r.size * 0.88), false, Color(c.lerp(Color.WHITE, 0.55 * on), 0.16 + 0.55 * on))
	if voodoo_on:
		var s := r.size.x * 0.62
		var fill: Color = Voodoo.BONE.lerp(c, 0.35).darkened(0.45 * (1.0 - on))
		var rim := Color(0, 0, 0, 0.6)
		match i:
			0:
				Voodoo.draw_skull(pad, m, s, fill, Voodoo.INK, rim)
			1:
				Voodoo.draw_crossbones(pad, m, s, fill, rim)
			2:
				Voodoo.draw_doll(pad, m, s, fill, Voodoo.INK, rim)
			_:
				for ring in [[0.42, fill], [0.27, c.darkened(0.5 * (1.0 - on))], [0.13, Voodoo.INK]]:
					pad.draw_circle(m, s * ring[0], ring[1])

## The kit's Look: Classic = the plain glass pads, Voodoo = a skull, crossbones, a doll and an eye on them.
func _set_skin(name: String) -> void:
	voodoo_on = name == "voodoo" and Voodoo != null
	if home:
		home._set_retro(false)   # the retro filter flattened the lights; the pads carry the look now
	for p in pads:
		p.queue_redraw()

func _build_over_dialog() -> void:
	over_dialog = UI.build_dialog(tr("Game Over"), [
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(over_dialog)
	_find_over_buttons()
	_bare_dialog()

# ---------- game flow ----------

func _start_game() -> void:
	_quiet()
	SaveUtil.delete(SAVE_PATH)
	helped = false
	over_dialog.visible = false
	engine.reset()
	_next_round()

## The pads' own tones are the game: the Landing's music fades out for a game.
func _quiet() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.stop(0.8)

func _next_round() -> void:
	engine.next_round()
	status_label.text = tr("Level %d") % engine.level
	_play_sequence()

## A Tween owned by this scene rather than a chain of awaits on SceneTree
## timers: leaving mid-sequence frees the tween with the scene, where an
## await would try to resume into the freed scene.
func _play_sequence() -> void:
	playing_sequence = true
	accepting_input = false
	var tween := create_tween()
	for pad_index in engine.sequence:
		tween.tween_callback(_light_pad.bind(pad_index))
		tween.tween_interval(FLASH_DURATION)
		tween.tween_callback(_set_lit.bind(pad_index, false))
		tween.tween_interval(GAP_DURATION)
	tween.tween_callback(_on_sequence_done)

func _on_sequence_done() -> void:
	playing_sequence = false
	accepting_input = true

func _on_pad_pressed(i: int) -> void:
	if not accepting_input or playing_sequence:
		return
	_light_pad(i)
	create_tween().tween_callback(_set_lit.bind(i, false)).set_delay(0.15)

	var result: String = engine.tap(i)
	match result:
		"correct":
			pass
		"round_complete":
			accepting_input = false
			if engine.level > best_level and not helped:
				best_level = engine.level
				_save_best()
				_update_best_label()
			# The scene's own tween: it stops while paused and dies with the scene.
			create_tween().tween_callback(_next_round).set_delay(0.6)
		"wrong":
			accepting_input = false
			_sfx("buzzer")
			_game_over()

func _game_over() -> void:
	SaveUtil.delete(SAVE_PATH)
	if info and not helped:   # a game with a Continue never reaches a record: counted at its first mistake
		info.add("Games played")
		info.best("Best level", best_level)
	status_label.text = ""
	over_dialog.get_meta("message_label").text = tr("Level %d") % engine.level + "\n" + tr("Best: %d") % best_level + _helped_note()
	_set_over_buttons()
	over_dialog.visible = true

# ---------- result card + Continue (the kit's help) ----------

var helped := false          # this game used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

func _over_box() -> Node:
	return over_dialog.get_meta("message_label").get_parent()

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
	return not helped and engine.game_over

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
		_start_game()

func _on_over_second() -> void:
	if _can_continue():
		_start_game()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	over_second.visible = false
	over_dialog.visible = true

## The sequence plays again and you try the same level once more. Once a game.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.game_over = false
	engine.player_progress = 0
	helped = true
	over_dialog.visible = false
	_play_again()
	_save_game()
	return true

func _play_again() -> void:
	status_label.text = tr("Level %d") % engine.level
	accepting_input = false
	create_tween().tween_callback(_play_sequence).set_delay(0.7)

# ---------- save / resume (§6) ----------

## The kit calls this when a game is left (Home, the app put away).
func _save_game() -> void:
	if engine.level > 0 and not engine.game_over:
		SaveUtil.write(SAVE_PATH, {"sequence": engine.sequence, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return tr("Level %d") % (d.get("sequence", []) as Array).size() if d is Dictionary else ""

## Back at the same level: the sequence is shown again, the answer starts over.
func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or (d.get("sequence", []) as Array).is_empty():
		_start_game()
		return
	_quiet()
	engine.reset()
	for v in d.sequence:
		engine.sequence.append(clampi(int(v), 0, SimonEngine.NUM_PADS - 1))
	engine.level = engine.sequence.size()
	helped = bool(d.get("helped", false))
	over_dialog.visible = false
	_play_again()

# ---------- pad colours (subscribers) ----------

func _add_pad_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Pad colours"))
	var names: Array = []
	for i in PAD_SETS.size():
		names.append(PAD_SETS[i][0] if sub or i == 0 else "★ " + tr(PAD_SETS[i][0]))
	body.add_child(home.choice_row(names, pad_set if sub else 0, _on_pad_set))

func _on_pad_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_pad_set.bind(i))
		return
	pad_set = i
	SaveUtil.write(LOOK_PATH, {"pads": i})
	for p in pads:
		p.queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_start_game)

func review_over() -> void:
	engine.game_over = true
	_game_over()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

func _light_pad(i: int) -> void:
	_set_lit(i, true)
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play_stream(tones[i])

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## A soft square-ish tone with a short fade in and out, as 16-bit mono WAV.
static func _make_tone(freq: float, length: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	for k in n:
		var t := float(k) / rate
		var v := sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 3.0 * t) / 3.0
		var env := minf(1.0, minf(t / 0.01, (length - t) / 0.06))
		data.encode_s16(k * 2, int(clampf(v * env * 0.45, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func _update_best_label() -> void:
	best_label.text = tr("Best: %d") % best_level

func _save_best() -> void:
	SaveUtil.write(BEST_PATH, {"best_level": best_level})
	if Auth.is_logged_in():
		Auth.push_stat("simon_best_level", best_level)

func _load_best() -> void:
	var data = SaveUtil.read(BEST_PATH)
	best_level = int(data.get("best_level", 0)) if data != null else 0
	_update_best_label()
	if Auth.is_logged_in():
		# A method, not a lambda: if the player leaves before the reply lands,
		# a method callable on a freed scene is skipped instead of erroring.
		Auth.reconcile_stat("simon_best_level", best_level, _on_best_reconciled)

func _on_best_reconciled(merged: int) -> void:
	best_level = merged
	if info:
		info.high("Best level", merged)
	SaveUtil.write(BEST_PATH, {"best_level": merged})
	_update_best_label()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/simon/simon_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S9 Arcade Marquee, own title font + colours.
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_font": "res://games/simon/title.ttf",
		"title_colors": [Color("ff3b3b"), Color("3bff6b"), Color("3b8bff"), Color("ffe03b")],
		"landing_colors": [Color("05050f"), Color("15153a")],
		"retro": true,
		"help": preload("res://scripts/games/simon/simon_help.gd"),
		"info": info,
		"play_look": "pads", "play_color": Color("35c2e8"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"subtitle": "Watch the lights, then repeat the sequence. It grows every round.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "One mistake ends it", "action": _start_game}],
		"restart": _start_game,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_pad_options,
		# (until 2026-12-24: "helps": [{"text": "🔁 Show again", "how": "Plays the whole sequence again; you start your answer over.", "action": _help_replay}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After a wrong tap, the lights play again and you try the same level once more. Once a game. Your best level stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best level",
		"board_note": "The longest sequence you've repeated.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var r := minf(c.size.y * 0.45, 80.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	var cols := [HomeKit.LIME, HomeKit.PINK, HomeKit.GOLD, HomeKit.CYAN]
	for k in 4:
		var pts := PackedVector2Array()
		for i in 13:
			var a := TAU * (k + 0.06 + i * 0.88 / 12.0) / 4.0 - PI
			pts.append(ctr + Vector2(cos(a), sin(a)) * r)
		for i in range(12, -1, -1):
			var a := TAU * (k + 0.06 + i * 0.88 / 12.0) / 4.0 - PI
			pts.append(ctr + Vector2(cos(a), sin(a)) * r * 0.45)
		c.draw_colored_polygon(pts, Color(cols[k], 0.5 if k == 1 else 0.15))
		HomeKit.glow_polyline(c, pts, cols[k], 2.0, true)


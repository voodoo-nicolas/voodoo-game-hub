extends Control

const WhackEngine = preload("res://scripts/games/whack_a_mole/whack_a_mole_engine.gd")
## Landing menu style: S11 Sticker Board (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/whack_a_mole/menu_styles.gd")
const HomeKit = preload("res://scripts/games/whack_a_mole/home_kit.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const Ui = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://whackamole_save.json"   # a round in play (Resume)
const LOOK_PATH := "user://whackamole_look.json"
const BEST_PATH := "user://whackamole_best.json"
const SoundLib = preload("res://scripts/games/whack_a_mole/sound_lib.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md); others fall back to Sfx.
const LIB_SOUNDS := {"hit": "impact/punch_medium", "tap": "impact/wood_light"}
const COLOR_HOLE := Color(0.07, 0.05, 0.16)
const COLOR_HOLE_VOODOO := Color(0.2, 0.1, 0.24)
const COLOR_MOLE := Color(0.5, 0.32, 0.15)
## Skull mode (skulls and voodoo dolls instead of moles). Loaded, never
## preloaded: packs also run on apps before v0.21, which keep the moles.
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on: bool = false

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var best_score: int = 0
var hole_buttons: Array = []
var mole_labels: Array = []
var score_label: Label
var time_label: Label
var best_label: Label
var start_btn: Button
var over_dialog: ColorRect
var hold := 0.0      # seconds the clock waits after Resume or Continue
var fur_set := 0     # ⚙ Options: the mole's fur (subscribers)
var mole_timer: Timer
var mole_visible_timer: Timer
var pause_dialog: Control
var bg_rect: ColorRect
var lawn: PanelContainer
var scenery: Control   # garden (or moonlit graveyard) drawn around the lawn
var _disc_tex: Texture2D

func _ready() -> void:
	preload("res://scripts/games/whack_a_mole/whack_a_mole_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = WhackEngine.new()
	engine.running = false
	_load_best()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		fur_set = clampi(int(look.get("fur", 0)), 0, FURS.size() - 1)
	voodoo_on = Voodoo != null and Voodoo.is_on()
	_build_ui()
	_set_voodoo(voodoo_on)
	_update_labels()
	var m = get_node_or_null("/root/Music")   # apps before v0.33 play none
	if m:
		m.play("lively", self, 0, 1.5)

## Skull mode: skulls and voodoo dolls pop up instead of moles. Called by the
## ⚙ drawer's toggle too, so it re-skins in place.
## The kit's Look (Options): "classic" = the drawn garden (until 2026-12-12:
## the retro-arcade screen filter, flat primaries, no glow), "voodoo" =
## skulls and dolls in a moonlit graveyard.
func _set_skin(name: String) -> void:
	var v: bool = name == "voodoo"
	_set_voodoo(v)
	if home:
		# Owner 2026-12-12 (background, mole climbing out of the hole): the
		# retro filter snapped every brown and green to one flat colour, so
		# the dirt, the mole and the garden ran together. Classic is now the
		# drawn garden itself, unfiltered (as Mini Golf did).
		home._set_retro(false)

func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	for m in mole_labels:
		m.get_child(0).visible = not voodoo_on
		if m.get_child_count() > 1:
			m.get_child(1).visible = voodoo_on
	for h in hole_buttons:
		_style_hole(h, COLOR_HOLE_VOODOO if voodoo_on else COLOR_HOLE)
	bg_rect.color = Voodoo.BG if voodoo_on else HomeKit.BG
	_style_lawn()
	if scenery:
		scenery.queue_redraw()
	for m in mole_labels:
		m.get_child(0).queue_redraw()

func _process(delta: float) -> void:
	if engine.running and hold > 0.0:
		hold -= delta
	elif engine.running:
		if engine.tick(delta):
			_end_round()
		else:
			time_label.text = tr("Time: %d") % ceili(engine.time_remaining)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	bg_rect = HomeKit.backdrop()
	add_child(bg_rect)
	# Owner 2026-12-12: a background around the holes. A drawn garden
	# (sky, fence, hedges, flowers) or, in Skull mode, a moonlit graveyard.
	scenery = Control.new()
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scenery.draw.connect(_draw_scenery)
	add_child(scenery)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 20)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_margin.add_child(top_bar)

	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	HomeKit.bare_button(hub_btn, Color.WHITE)   # §19f: no box
	hub_btn.pressed.connect(_on_pause_home)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("🔨 Bop the Mole")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HomeKit.GOLD.lerp(Color.WHITE, 0.7))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))   # readable over the clouds
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(60, 0)
	top_bar.add_child(spacer)

	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 30)
	root.add_child(stats_row)

	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 26)
	score_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	score_label.add_theme_constant_override("outline_size", 7)
	score_label.add_theme_color_override("font_color", Color(0.4, 0.9, 0.5))
	stats_row.add_child(score_label)

	time_label = Label.new()
	time_label.add_theme_font_size_override("font_size", 26)
	time_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	time_label.add_theme_constant_override("outline_size", 7)
	time_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	stats_row.add_child(time_label)

	best_label = Label.new()
	best_label.add_theme_font_size_override("font_size", 26)
	best_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	best_label.add_theme_constant_override("outline_size", 7)
	best_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	stats_row.add_child(best_label)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)

	var separation := 10
	var hole_size: float = _hole_size()

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", separation)
	grid.add_theme_constant_override("v_separation", separation)
	# Lawn behind the holes
	lawn = PanelContainer.new()
	lawn.set_meta("game_pieces", true)
	lawn.add_child(grid)
	box.add_child(lawn)
	_style_lawn()
	lawn.item_rect_changed.connect(scenery.queue_redraw)

	for i in range(WhackEngine.HOLE_COUNT):
		var hole := Button.new()
		hole.custom_minimum_size = Vector2(hole_size, hole_size)
		hole.flat = false
		hole.focus_mode = Control.FOCUS_NONE
		_style_hole(hole, COLOR_HOLE)
		hole.set_meta("sfx", "")  # a whack plays its own sound
		hole.pressed.connect(_on_hole_pressed.bind(i))
		grid.add_child(hole)
		hole_buttons.append(hole)

		# The mole: a holder (so hits can squash it from its centre) with the
		# 🐹 and, in Skull mode, a drawn skull or voodoo doll instead.
		# Back of the burrow (dirt mound + dark hole), a clip box that hides the
		# mole below the hole's centre line, and the front dirt lip drawn over
		# it: the mole rises out of the hole instead of popping on top of it.
		var back := Control.new()
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.size = Vector2(hole_size, hole_size)
		back.draw.connect(_draw_hole_back.bind(back, hole))
		hole.add_child(back)
		hole.move_child(back, 0)
		var clip := Control.new()
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.clip_contents = true
		clip.size = Vector2(hole_size, hole_size * HOLE_Y)
		hole.add_child(clip)
		var front := Control.new()
		front.mouse_filter = Control.MOUSE_FILTER_IGNORE
		front.size = Vector2(hole_size, hole_size)
		front.draw.connect(_draw_hole_front.bind(front, hole))
		hole.add_child(front)
		hole.set_meta("back", back)
		hole.set_meta("front", front)
		var mole := Control.new()
		mole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mole.size = Vector2(hole_size, hole_size)
		mole.pivot_offset = Vector2(hole_size, hole_size) / 2.0
		mole.visible = false
		mole.position.y = hole_size * MOLE_DOWN
		clip.add_child(mole)
		# A drawn mole (was the 🐹 emoji, 2026-12-12): furry body, snout,
		# teeth and two paws that grip the rim as it climbs out.
		var face := Control.new()
		face.size = Vector2(hole_size, hole_size)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(_draw_mole.bind(face))
		mole.add_child(face)
		if Voodoo:
			var skin = Voodoo.new()
			skin.span = 0.7
			skin.kind = Voodoo.DOLL if i % 3 == 1 else Voodoo.SKULL
			mole.add_child(skin)
			# (the skin fills the mole by its own anchors)
		mole_labels.append(mole)

	start_btn = Button.new()
	start_btn.text = tr("Start Round")
	start_btn.custom_minimum_size = Vector2(220, 56)
	start_btn.add_theme_font_size_override("font_size", 26)
	start_btn.pressed.connect(_start_round)
	# box.add_child(start_btn)   (2026-12-24: the Landing starts the round and the result card starts the next)
	start_btn.visible = false
	add_child(start_btn)
	resized.connect(_fit_holes)

	_build_over_dialog()
	_build_pause_dialog()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/whack_a_mole/whack_a_mole_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best_score > 0:
			info.high("Best score", best_score)
	add_child(SettingsDrawer.new())

## Holes as big as the room allows: the width on a phone, the height in a wide window.
func _hole_size() -> float:
	var v := get_viewport_rect().size
	return floor(clampf(minf((v.x - 108.0) / 3.0, (v.y - 230.0) / 3.0), 60.0, 300.0))

func _fit_holes() -> void:
	var s := _hole_size()
	var sz := Vector2(s, s)
	if hole_buttons.is_empty() or hole_buttons[0].custom_minimum_size == sz:
		return
	for i in hole_buttons.size():
		var hole: Button = hole_buttons[i]
		hole.custom_minimum_size = sz
		hole.get_meta("back").size = sz
		hole.get_meta("front").size = sz
		var mole: Control = mole_labels[i]
		mole.get_parent().size = Vector2(s, s * HOLE_Y)
		mole.size = sz
		mole.pivot_offset = sz / 2.0
		mole.position.y = s * MOLE_DOWN if not mole.visible else -s * MOLE_UP
		mole.get_child(0).size = sz
		for c in mole.get_children():
			c.queue_redraw()
		hole.get_meta("back").queue_redraw()
		hole.get_meta("front").queue_redraw()
	scenery.queue_redraw()

func _build_over_dialog() -> void:
	over_dialog = Ui.build_dialog(tr("Time's up!"), [
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(over_dialog)
	_find_over_buttons()
	_bare_dialog()

# ---------- game flow ----------

func _start_round() -> void:
	SaveUtil.delete(SAVE_PATH)
	helped = false
	hold = 0.0
	engine.reset()
	over_dialog.visible = false
	for m in mole_labels:
		m.visible = false
	_update_labels()
	_schedule_next_pop()

func _schedule_next_pop() -> void:
	if not engine.running:
		return
	if is_instance_valid(mole_timer):
		mole_timer.queue_free()
	mole_timer = Timer.new()
	mole_timer.wait_time = randf_range(0.5, 1.1)
	mole_timer.one_shot = true
	add_child(mole_timer)
	mole_timer.timeout.connect(_pop_mole)
	mole_timer.start()

func _pop_mole() -> void:
	if not engine.running:
		return
	var hole: int = engine.pop_random_hole()
	var m: Control = mole_labels[hole]
	m.scale = Vector2.ONE
	m.position.y = m.size.y * MOLE_DOWN
	m.visible = true
	# Peek, then climb out: up to the eyes, a short look round, then all
	# the way (0.2 s in all), with dirt kicked up from the rim.
	var rise := m.create_tween()
	rise.tween_property(m, "position:y", m.size.y * 0.2, 0.07).set_ease(Tween.EASE_OUT)
	rise.tween_interval(0.05)
	rise.tween_property(m, "position:y", -m.size.y * MOLE_UP, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dirt_puff(hole)

	if is_instance_valid(mole_visible_timer):
		mole_visible_timer.queue_free()
	mole_visible_timer = Timer.new()
	mole_visible_timer.wait_time = randf_range(0.6, 0.9)
	mole_visible_timer.one_shot = true
	add_child(mole_visible_timer)
	mole_visible_timer.timeout.connect(_on_mole_timeout)
	mole_visible_timer.start()

func _on_mole_timeout() -> void:
	if engine.active_hole >= 0:
		var gone: Control = mole_labels[engine.active_hole]
		var sink := gone.create_tween()
		sink.tween_property(gone, "position:y", gone.size.y * MOLE_DOWN, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		sink.tween_callback(_hide_mole.bind(gone))
		engine.hide_mole()
	_schedule_next_pop()

func _on_hole_pressed(hole: int) -> void:
	if not engine.running:
		return
	if engine.whack(hole):
		_sfx("hit")
		_hit_effect(hole)
		score_label.text = tr("Score: %d") % engine.score
		_schedule_next_pop()
	else:
		_sfx("tap")
		_miss_effect(hole)

## Bonk: the mole squashes down and vanishes, a 💥 bursts and "+1" floats up.
func _hit_effect(hole: int) -> void:
	var mole: Control = mole_labels[hole]
	var squash := mole.create_tween()
	squash.tween_property(mole, "scale", Vector2(1.25, 0.55), 0.07)
	# Knocked back down into the hole (it used to shrink away in mid-air).
	squash.tween_property(mole, "position:y", mole.size.y * MOLE_DOWN, 0.12).set_ease(Tween.EASE_IN)
	squash.parallel().tween_property(mole, "scale", Vector2(0.9, 1.0), 0.12)
	squash.tween_callback(_hide_mole.bind(mole))
	var hb: Button = hole_buttons[hole]
	var s: float = hb.size.x
	_float_label(hb, "💥", s * 0.6, Vector2(0, 0), Vector2(1.6, 1.6), 0.0, 0.35)
	_float_label(hb, "+1", s * 0.28, Vector2(0, -s * 0.45), Vector2(1, 1), -s * 0.35, 0.6,
			Color(1, 0.85, 0.2))

func _hide_mole(mole: Control) -> void:
	mole.visible = false
	mole.scale = Vector2.ONE
	mole.position.y = mole.size.y * MOLE_DOWN

## A tap on an empty hole kicks up a little dust cloud that drifts and fades.
func _miss_effect(hole: int) -> void:
	var hb: Button = hole_buttons[hole]
	var s: float = hb.size.x
	_float_label(hb, "💨", s * 0.35, Vector2(0, s * 0.1), Vector2(1.5, 1.5), -s * 0.12, 0.5)

## A label centred in `parent`, offset by `at`, that grows to `grow`, rises
## by `rise` px and fades over `secs`, then frees itself.
func _float_label(parent: Control, text: String, font_px: float, at: Vector2, grow: Vector2,
		rise: float, secs: float, color: Color = Color(1, 1, 1)) -> void:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", int(font_px))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", int(font_px * 0.12))
	l.size = parent.size
	l.position = at
	l.pivot_offset = parent.size / 2.0
	l.scale = Vector2(0.6, 0.6)
	parent.add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", grow, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", at.y + rise, secs)
	tw.tween_property(l, "modulate:a", 0.0, secs * 0.6).set_delay(secs * 0.4)
	tw.chain().tween_callback(l.queue_free)

func _end_round() -> void:
	for m in mole_labels:
		m.visible = false
	if is_instance_valid(mole_timer):
		mole_timer.queue_free()
	if is_instance_valid(mole_visible_timer):
		mole_visible_timer.queue_free()

	SaveUtil.delete(SAVE_PATH)
	if engine.score > best_score and not helped:   # a round with a Continue never reaches a record
		best_score = engine.score
		_save_best()

	_update_labels()
	if info and not helped:
		info.add("Rounds played")
		info.best("Best score", best_score)
	over_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score + "\n" + tr("Best: %d") % best_score + _helped_note()
	_set_over_buttons()
	over_dialog.visible = true

# ---------- result card + Continue (the kit's help) ----------

var helped := false          # this round used its Continue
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
			if not first and not c.has_meta("wm_bare"):
				c.set_meta("wm_bare", true)
				HomeKit.bare_button(c, Color.WHITE)
			first = false

func _find_over_buttons() -> void:
	var box := _over_box()
	var bs: Array = box.get_children().filter(func(c): return c is Button)
	over_main = bs[0]
	over_second = bs[1]
	help_out = HomeKit.label("", 24 if size.x < size.y else 20, Color(0.85, 0.9, 1.0), true)
	help_out.custom_minimum_size = Vector2(320.0 if size.x < size.y else 640.0, 0)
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
	return not helped and not engine.running and engine.time_remaining <= 0.0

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
		_start_round()

func _on_over_second() -> void:
	if _can_continue():
		_start_round()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	over_second.visible = false
	over_dialog.visible = true

## Ten seconds more, score kept. Once a round.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.time_remaining = 10.0
	helped = true
	_go_on()
	_save_game()
	return true

func _go_on() -> void:
	engine.active_hole = -1
	engine.running = true
	hold = 0.6
	over_dialog.visible = false
	for m in mole_labels:
		m.visible = false
	_update_labels()
	_schedule_next_pop()

# ---------- save / resume (§6) ----------

## The kit calls this when a round is left (Home, the app put away).
func _save_game() -> void:
	if engine.running:
		SaveUtil.write(SAVE_PATH, {"score": engine.score, "misses": engine.misses, "time": engine.time_remaining, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return tr("Score: %d") % int(d.get("score", 0)) if d is Dictionary else ""

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or float(d.get("time", 0.0)) <= 0.0:
		_start_round()
		return
	engine.reset()
	engine.score = int(d.get("score", 0))
	engine.misses = int(d.get("misses", 0))
	engine.time_remaining = float(d.time)
	helped = bool(d.get("helped", false))
	_go_on()

# ---------- the mole's fur (subscribers) ----------

## [name, fur, fur highlight, face mask]. Looks only; the first one is everybody's.
const FURS := [
	["Classic", Color("4a3b38"), Color("6e5a54"), Color("a88a78")],
	["Golden", Color("d99a1e"), Color("ffd766"), Color("fff0c2")],
	["Snowy", Color("dfe8f2"), Color("ffffff"), Color("f7d9d2")],
]

func _fur() -> Array:
	return FURS[fur_set] if HomeKit.full_access() else FURS[0]

func _add_fur_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Mole"))
	var names: Array = []
	for i in FURS.size():
		names.append(FURS[i][0] if sub or i == 0 else "★ " + tr(FURS[i][0]))
	body.add_child(home.choice_row(names, fur_set if sub else 0, _on_fur))

func _on_fur(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_fur.bind(i))
		return
	fur_set = i
	SaveUtil.write(LOOK_PATH, {"fur": i})
	for m in mole_labels:
		m.get_child(0).queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_start_round)

func review_mole() -> void:
	for i in [1, 3, 8]:   # three moles up, for the pictures
		var m: Control = mole_labels[i]
		m.position.y = -m.size.y * MOLE_UP
		m.visible = true

func review_over() -> void:
	engine.score = 23
	engine.time_remaining = 0.0
	engine.running = false
	_end_round()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()


func _update_labels() -> void:
	score_label.text = tr("Score: %d") % engine.score
	time_label.text = tr("Time: %d") % ceili(engine.time_remaining)
	best_label.text = tr("Best: %d") % best_score

func _style_lawn() -> void:
	if lawn == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("4f9e3f") if not voodoo_on else Color("1b0f2c")
	sb.border_color = Color("8a5a2e") if not voodoo_on else Color("4a3a5a")   # wooden (or stone) garden-bed frame
	sb.set_border_width_all(8)
	sb.set_corner_radius_all(26)
	sb.set_content_margin_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 12
	lawn.add_theme_stylebox_override("panel", sb)

func _style_hole(hole: Button, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		hole.add_theme_stylebox_override(state, sb)
	hole.set_meta("hole_color", color)
	for key in ["back", "front"]:
		if hole.has_meta(key):
			hole.get_meta(key).queue_redraw()

const HOLE_Y := 0.66    # hole centre line, as a fraction of the cell height
const MOLE_DOWN := 0.62  # mole holder offset (x cell) when hidden below the hole
const MOLE_UP := 0.06    # how far above its resting place the raised mole sits

func _ellipse(c: Vector2, rx: float, ry: float, from_a: float, to_a: float, n: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a: float = lerpf(from_a, to_a, float(i) / n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func _draw_hole_back(c: Control, hole: Button) -> void:
	var s: float = c.size.x
	var skull := voodoo_on
	var dirt := Color("6b4a2b") if not skull else Color("3a2250")
	var dirt_hi := Color("8a6338") if not skull else Color("52306e")
	var centre := Vector2(s * 0.5, s * HOLE_Y)
	c.draw_colored_polygon(_ellipse(centre + Vector2(0, s * 0.03), s * 0.46, s * 0.27, 0, TAU, 28), dirt.darkened(0.25))
	c.draw_colored_polygon(_ellipse(centre, s * 0.45, s * 0.25, 0, TAU, 28), dirt)
	c.draw_colored_polygon(_ellipse(centre + Vector2(0, -s * 0.02), s * 0.38, s * 0.19, PI, TAU, 16), dirt_hi)
	c.draw_colored_polygon(_ellipse(centre, s * 0.33, s * 0.15, 0, TAU, 28), Color("0d0806") if not skull else Color("08030f"))
	# Inside wall of the burrow: a lighter band under the back rim, so the
	# hole reads as a pit with depth.
	c.draw_colored_polygon(_ellipse(centre + Vector2(0, -s * 0.005), s * 0.33, s * 0.15, PI, TAU, 16)
			+ _ellipse(centre + Vector2(0, s * 0.035), s * 0.3, s * 0.11, TAU, PI, 16), dirt.darkened(0.55))
	# Grass tufts and pebbles round the mound (cheap lines and rects).
	var grass := Color("2f7a2a") if not skull else Color("3b2a55")
	var tufts := PackedVector2Array()
	for k in 7:
		var a: float = PI * 0.15 + k * PI * 0.75 / 6.0 + (PI if k % 2 else 0.0)
		var base := centre + Vector2(cos(a) * s * 0.47, sin(a) * s * 0.27)
		for d in [-0.025, 0.0, 0.025]:
			tufts.append_array([base, base + Vector2(d * s * 1.6, -s * (0.06 + absf(d)))])
	c.draw_multiline(tufts, grass, maxf(1.5, s * 0.012))
	for k in 3:
		var a2: float = 0.5 + k * 2.1
		var q := centre + Vector2(cos(a2) * s * 0.41, sin(a2) * s * 0.21)
		c.draw_rect(Rect2(q, Vector2(s * 0.035, s * 0.025)), Color("9a8f80") if not skull else Color("6a6080"))

func _draw_hole_front(c: Control, hole: Button) -> void:
	var s: float = c.size.x
	var skull := voodoo_on
	var dirt := Color("6b4a2b") if not skull else Color("3a2250")
	var dirt_hi := Color("8a6338") if not skull else Color("52306e")
	var centre := Vector2(s * 0.5, s * HOLE_Y)
	# front lip: lower half of the hole rim, thick dirt with a lighter top edge
	var lip := _ellipse(centre, s * 0.335, s * 0.155, 0.0, PI, 20)
	c.draw_polyline(lip, dirt, s * 0.07, true)
	c.draw_polyline(lip, dirt_hi, s * 0.025, true)

## The mole, drawn in its holder (size s x s). Classic skin only; Skull mode
## shows the Voodoo skull or doll child instead.
func _draw_mole(c: Control) -> void:
	var s: float = c.size.x
	var fur: Color = _fur()[1]      # dark velvet, so it stands out from the brown dirt
	var fur_hi: Color = _fur()[2]
	var skin := Color("f4a7b0")
	var ctr := Vector2(s * 0.5, s * 0.5)
	# body/head: one tall rounded shape (its bottom is clipped by the hole)
	c.draw_colored_polygon(_ellipse(ctr + Vector2(0, s * 0.08), s * 0.27, s * 0.36, 0, TAU, 28), fur.darkened(0.2))
	c.draw_colored_polygon(_ellipse(ctr + Vector2(0, s * 0.06), s * 0.25, s * 0.34, 0, TAU, 28), fur)
	c.draw_colored_polygon(_ellipse(ctr + Vector2(-s * 0.06, -s * 0.12), s * 0.12, s * 0.1, 0, TAU, 14), fur_hi)
	# face mask and belly
	c.draw_colored_polygon(_ellipse(ctr + Vector2(0, s * 0.05), s * 0.16, s * 0.13, 0, TAU, 18), _fur()[3])
	# eyes (small, squinty: moles barely see)
	for sx in [-1.0, 1.0]:
		var e := ctr + Vector2(sx * s * 0.085, -s * 0.07)
		c.draw_colored_polygon(_ellipse(e, s * 0.028, s * 0.022, 0, TAU, 10), Color("141010"))
		c.draw_rect(Rect2(e + Vector2(-s * 0.012, -s * 0.014), Vector2(s * 0.012, s * 0.01)), Color(1, 1, 1, 0.9))
	# snout + nose
	c.draw_colored_polygon(_ellipse(ctr + Vector2(0, s * 0.02), s * 0.07, s * 0.05, 0, TAU, 14), skin)
	c.draw_colored_polygon(_ellipse(ctr + Vector2(0, s * 0.005), s * 0.035, s * 0.025, 0, TAU, 10), Color("c23a5a"))
	# whiskers
	var wh := PackedVector2Array()
	for sx in [-1.0, 1.0]:
		for k in 3:
			var o := ctr + Vector2(sx * s * 0.06, s * 0.02 + k * s * 0.018)
			wh.append_array([o, o + Vector2(sx * s * 0.16, (k - 1) * s * 0.035)])
	c.draw_multiline(wh, Color(0.1, 0.07, 0.05, 0.8), maxf(1.0, s * 0.008))
	# two front teeth
	c.draw_rect(Rect2(ctr + Vector2(-s * 0.022, s * 0.065), Vector2(s * 0.02, s * 0.035)), Color.WHITE)
	c.draw_rect(Rect2(ctr + Vector2(s * 0.002, s * 0.065), Vector2(s * 0.02, s * 0.035)), Color.WHITE)
	# paws gripping the rim, with claws
	for sx in [-1.0, 1.0]:
		var pw := ctr + Vector2(sx * s * 0.19, s * 0.15)
		c.draw_colored_polygon(_ellipse(pw, s * 0.075, s * 0.045, 0, TAU, 14), skin.darkened(0.08))
		for k in 3:
			var cl := pw + Vector2((k - 1) * s * 0.03, s * 0.03)
			c.draw_rect(Rect2(cl, Vector2(s * 0.012, s * 0.025)), Color("f6efe2"))

## A few crumbs of dirt kicked up from the rim as a mole comes out.
func _dirt_puff(hole: int) -> void:
	var hb: Button = hole_buttons[hole]
	var s: float = hb.size.x
	var col := Color("6b4a2b") if not voodoo_on else Color("52306e")
	for k in 6:
		var bit := ColorRect.new()
		bit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bit.color = col.lightened(randf_range(0.0, 0.25))
		var sz := s * randf_range(0.025, 0.045)
		bit.size = Vector2(sz, sz)
		var from := Vector2(s * 0.5 + randf_range(-0.3, 0.3) * s, s * (HOLE_Y - 0.08))
		bit.position = from
		hb.add_child(bit)
		var to := from + Vector2(randf_range(-0.12, 0.12) * s, -randf_range(0.08, 0.2) * s)
		var tw := bit.create_tween()
		tw.tween_property(bit, "position", to, 0.14).set_ease(Tween.EASE_OUT)
		tw.tween_property(bit, "position:y", from.y + s * 0.04, 0.14).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(bit, "modulate:a", 0.0, 0.14)
		tw.tween_callback(bit.queue_free)

func _disc() -> Texture2D:
	if _disc_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(n / 2.0 - d, 0.0, 1.0)))
		_disc_tex = ImageTexture.create_from_image(img)
	return _disc_tex

func _dot(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect(_disc(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

## The garden round the lawn: sky with clouds, hills, a picket fence on the
## horizon, mown grass, hedges and flowers either side. Skull mode: a night
## sky with a moon, tombstones and an iron fence. Only rects and disc
## textures (cheap to draw every frame).
func _draw_scenery() -> void:
	var c := scenery
	var w: float = c.size.x
	var h: float = c.size.y
	if lawn == null or w <= 0.0:
		return
	var lr := Rect2(lawn.global_position - c.global_position, lawn.size)
	var night := voodoo_on
	var horizon: float = maxf(lr.position.y - 70.0, h * 0.12)
	# sky: banded gradient
	var top := Color("3d7fd6") if not night else Color("0d0618")
	var low := Color("a9dcff") if not night else Color("3a1a5a")
	for k in 10:
		c.draw_rect(Rect2(0, horizon * k / 10.0, w, horizon / 10.0 + 1.0), top.lerp(low, k / 9.0))
	if night:
		_dot(c, Vector2(w * 0.8, horizon * 0.35), 34.0, Color(1, 1, 0.85, 0.15))
		_dot(c, Vector2(w * 0.8, horizon * 0.35), 22.0, Color("f3eed2"))
		_dot(c, Vector2(w * 0.8 - 7, horizon * 0.35 - 5), 5.0, Color("d8d2b4"))
		var r := RandomNumberGenerator.new()
		r.seed = 9
		for k in 26:
			_dot(c, Vector2(r.randf() * w, r.randf() * horizon * 0.9), r.randf_range(0.8, 2.0), Color(1, 1, 1, r.randf_range(0.4, 0.9)))
	else:
		_dot(c, Vector2(w * 0.82, horizon * 0.3), 30.0, Color(1, 0.95, 0.6, 0.35))
		_dot(c, Vector2(w * 0.82, horizon * 0.3), 18.0, Color("fff3a0"))
		for cl in [Vector2(w * 0.18, horizon * 0.35), Vector2(w * 0.55, horizon * 0.22)]:
			for k in 4:
				_dot(c, cl + Vector2((k - 1.5) * 18.0, -8.0 if k % 3 else 0.0), 16.0 + (k % 2) * 5.0, Color(1, 1, 1, 0.9))
	# hills on the horizon
	var hill := Color("3f8a3a") if not night else Color("1c0f2a")
	for k in 6:
		_dot(c, Vector2(w * (k / 5.0), horizon + 30.0), w * 0.16 + (k % 2) * 22.0, hill.darkened(0.12 * (k % 2)))
	# ground with mown stripes
	var g1 := Color("5fae45") if not night else Color("22142e")
	var g2 := Color("53a03c") if not night else Color("1b1026")
	c.draw_rect(Rect2(0, horizon + 18.0, w, h - horizon), g1)
	var y := horizon + 18.0
	var band := 0
	while y < h:
		if band % 2 == 1:
			c.draw_rect(Rect2(0, y, w, 34.0), g2)
		y += 34.0
		band += 1
	# fence (picket or iron) along the horizon
	var fy := horizon + 4.0
	if not night:
		c.draw_rect(Rect2(0, fy + 8.0, w, 5.0), Color("e9e2d0"))
		c.draw_rect(Rect2(0, fy + 22.0, w, 5.0), Color("e9e2d0"))
		var x := 4.0
		while x < w:
			c.draw_rect(Rect2(x, fy, 9.0, 34.0), Color("f6f1e4"))
			c.draw_rect(Rect2(x + 2.0, fy - 4.0, 5.0, 4.0), Color("f6f1e4"))
			c.draw_rect(Rect2(x + 7.0, fy + 2.0, 2.0, 32.0), Color("cfc6b2"))
			x += 20.0
	else:
		c.draw_rect(Rect2(0, fy + 10.0, w, 3.0), Color("2a2238"))
		var x := 6.0
		while x < w:
			c.draw_rect(Rect2(x, fy, 3.0, 34.0), Color("2a2238"))
			c.draw_rect(Rect2(x - 1.0, fy - 5.0, 5.0, 5.0), Color("3a3050"))
			x += 16.0
	# sides of the lawn: hedges/tombstones and flowers, the same every visit
	var r2 := RandomNumberGenerator.new()
	r2.seed = 4242
	var flower_cols := [Color("ffffff"), Color("ffd93a"), Color("ff7ab0"), Color("b48cff"), Color("ff5a5a")]
	for k in 120:
		var p := Vector2(r2.randf() * w, r2.randf_range(horizon + 50.0, h))
		if lr.grow(18.0).has_point(p):
			continue
		var kind := r2.randf()
		if kind < 0.35:
			if night:
				var tw := r2.randf_range(22, 32)
				c.draw_rect(Rect2(p + Vector2(4, 4), Vector2(tw, tw * 1.2)), Color(0, 0, 0, 0.35))
				c.draw_rect(Rect2(p, Vector2(tw, tw * 1.2)), Color("4a4458"))
				_dot(c, p + Vector2(tw / 2.0, 0), tw / 2.0, Color("4a4458"))
				c.draw_rect(Rect2(p + Vector2(tw * 0.45, tw * 0.15), Vector2(tw * 0.1, tw * 0.5)), Color("2a2438"))
				c.draw_rect(Rect2(p + Vector2(tw * 0.28, tw * 0.28), Vector2(tw * 0.44, tw * 0.1)), Color("2a2438"))
			else:
				var bs := r2.randf_range(16, 26)
				_dot(c, p + Vector2(5, 7), bs * 1.1, Color(0, 0, 0, 0.25))
				_dot(c, p, bs, Color("2f7330"))
				_dot(c, p + Vector2(-bs * 0.3, -bs * 0.3), bs * 0.65, Color("3f8f3a"))
				_dot(c, p + Vector2(-bs * 0.4, -bs * 0.45), bs * 0.25, Color("6fc05a"))
		elif kind < 0.5:
			_dot(c, p + Vector2(3, 4), 9.0, Color(0, 0, 0, 0.25))
			_dot(c, p, 8.0, Color("8b9097") if not night else Color("4a4458"))
			_dot(c, p + Vector2(-2, -2), 4.0, Color("b6bbc2") if not night else Color("5e5870"))
		else:
			var fc: Color = flower_cols[r2.randi() % flower_cols.size()]
			if night:
				fc = Color("b48cff") if r2.randf() < 0.5 else Color("6a3aa0")
			for j in 3:
				var q := p + Vector2(r2.randf_range(-9, 9), r2.randf_range(-6, 6))
				c.draw_line(q, q + Vector2(0, 8), Color("2f7330") if not night else Color("2a1a3a"), 1.5)
				_dot(c, q, 4.0, fc)
				_dot(c, q, 1.6, Color("ffcc33") if not night else Color("e8d8ff"))

# ---------- persistence ----------

func _save_best() -> void:
	SaveUtil.write(BEST_PATH, {"best": best_score})
	if Auth.is_logged_in():
		Auth.push_stat("whackamole_best", best_score)

func _load_best() -> void:
	var data = SaveUtil.read(BEST_PATH)
	best_score = int(data.get("best", 0)) if data != null else 0
	if Auth.is_logged_in():
		# A method, not a lambda: if the player leaves before the reply lands,
		# a method callable on a freed scene is skipped instead of erroring.
		Auth.reconcile_stat("whackamole_best", best_score, _on_best_reconciled)

func _on_best_reconciled(merged: int) -> void:
	best_score = merged
	if info:
		info.high("Best score", merged)
	SaveUtil.write(BEST_PATH, {"best": merged})
	if is_node_ready():  # can land before _build_ui() if the request fails instantly
		_update_labels()

# ---------- auto-pause ----------

## Leaving the app (home button, a phone call) pauses mid-round instead of
## letting the game run on unseen. Pausing the whole tree stops this scene's
## Timers and _process; the dialog itself keeps processing so it can resume.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and engine.running and not get_tree().paused and home:
			home.pause()

func _resume() -> void:
	get_tree().paused = false

func _exit_paused_to_hub() -> void:
	get_tree().paused = false
	Ui.exit_to_hub(self)

## Never leave the tree paused behind us -- the next scene would be frozen.
func _exit_tree() -> void:
	get_tree().paused = false

func _build_pause_dialog() -> void:
	pause_dialog = Ui.build_dialog(tr("Paused"), [
		{"text": tr("Resume"), "action": _resume},
		{"text": tr("Exit to Hub"), "action": _exit_paused_to_hub},
	])
	pause_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_dialog)

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/whack_a_mole/whack_a_mole_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S11 Sticker Board; colours palette mole brown/grass green/gold.
		"landing": "stickers",
		"landing_style": MenuStyles,
		"title_font": "res://games/whack_a_mole/title.ttf",
		"title_colors": [Color("d08a4a"), Color("6cd04a"), Color("ffd23c")],
		"landing_colors": [Color("1a120a"), Color("2e2014")],
		"menu_color": Color("ffd23c"),
		"landing_art": true,
		"help": preload("res://scripts/games/whack_a_mole/whack_a_mole_help.gd"),
		"info": info,
		"play_look": "plank", "play_color": Color("e0913a"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		# "art": "res://games/whack_a_mole/landing_bg.jpg",
		"art": "res://games/whack_a_mole/landing_owner.jpg",  # owner picture 2026-12-02
		"compact": true,
		"subtitle": "Whack as many moles as you can in 30 seconds!",
		# "logo": _draw_home_logo,   (2026-12-24: a drawn mole on top of the owner's painted ones)
		"modes": [{"text": "🔨  Play", "sub": "30-second round", "action": _start_round}],
		"restart": _start_round,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_fur_options,
		# (until 2026-12-24: "helps": [{"text": "⏱ +10 seconds", "how": "Adds 10 seconds to the round.", "action": _help_time}])
		# The one help is a Continue on the result card, once a round (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "When time runs out, you get 10 seconds more and keep your score. Once a round. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board_note": "Your best score in one round.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0 + h * 0.15)
	# a hole, a mole popping out, and the hammer
	var hole := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		hole.append(ctr + Vector2(cos(a) * h * 0.38, sin(a) * h * 0.1))
	HomeKit.glow_polyline(c, hole, HomeKit.PURPLE, 2.5)
	HomeKit.glow_circle(c, ctr + Vector2(0, -h * 0.16), h * 0.17, HomeKit.GOLD, 2.5, 0.25)
	c.draw_circle(ctr + Vector2(-h * 0.06, -h * 0.2), h * 0.025, Color.WHITE)
	c.draw_circle(ctr + Vector2(h * 0.06, -h * 0.2), h * 0.025, Color.WHITE)
	HomeKit.glow_line(c, ctr + Vector2(h * 0.25, -h * 0.55), ctr + Vector2(h * 0.55, -h * 0.25), HomeKit.CYAN, 3.0)
	HomeKit.glow_rect(c, Rect2(ctr + Vector2(h * 0.08, -h * 0.72), Vector2(h * 0.26, h * 0.16)), HomeKit.CYAN, 2.5, 0.2)

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)


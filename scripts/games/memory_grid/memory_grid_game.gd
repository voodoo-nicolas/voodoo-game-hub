extends Control

## Memory Grid -- watch the lit tiles, then tap them from memory. Builds its whole UI in code.

## Landing menu style: S10 Bento Grid (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/memory_grid/menu_styles.gd")
const MemoryGridEngine = preload("res://scripts/games/memory_grid/memory_grid_engine.gd")
const HomeKit = preload("res://scripts/games/memory_grid/home_kit.gd")
const SoundLib = preload("res://scripts/games/memory_grid/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"letter_right": "reward/coin_short", "letter_wrong": "ui/wrong", "powerup": "reward/powerup", "win": "reward/accomplished"}
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_IDLE := Color(0.08, 0.12, 0.26)
const COLOR_LIT := Color("ffae2b")
const COLOR_HIT := Color("7dff3a")
const COLOR_MISS := Color("ff4f6a")

enum Phase { IDLE, SHOW, RECALL, BETWEEN, OVER }

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var phase: int = Phase.IDLE
var phase_id: int = 0  # bumped on every change, so a stale timer is ignored

var start_box: Control
var play_box: Control
var end_box: Control
var level_label: Label
var lives_label: Label
var status_label: Label
var grid_holder: CenterContainer
var grid: GridContainer
var tiles: Array = []
var end_label: Label

func _ready() -> void:
	preload("res://scripts/games/memory_grid/memory_grid_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = MemoryGridEngine.new()
	_build_ui()
	_show_start()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		back_look = clampi(int(look.get("back", 0)), 0, BACKS.size() - 1)
	look_bg = Control.new()
	look_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	look_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	look_bg.draw.connect(_draw_look)
	look_bg.resized.connect(look_bg.queue_redraw)
	add_child(look_bg)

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
	_bare(hub_btn, Color.WHITE)   # §19f: no box
	hub_btn.pressed.connect(_on_pause_home)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("🔲 Memory Grid")
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()
	help_btn.custom_minimum_size = Vector2(76, 64)
	help_btn.add_theme_font_size_override("font_size", 22)
	_bare(help_btn, HomeKit.GOLD)
	help_btn.pressed.connect(func(): home.try_help(_help_life))
	top_bar.add_child(help_btn)

	_build_start(root)
	_build_play(root)
	_build_end(root)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/memory_grid/memory_grid_help.gd"))
	_build_home()
	if info:
		add_child(info)
	# Must stay the last child so its tab sits above any dialog.
	add_child(SettingsDrawer.new())

func _build_start(root: VBoxContainer) -> void:
	start_box = CenterContainer.new()
	start_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(start_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	start_box.add_child(box)
	box.add_child(_label(tr("Watch the tiles light up, then tap them from memory."), 30, Color(1, 1, 1), 440))
	var go := Button.new()
	go.text = tr("Start")
	go.custom_minimum_size = Vector2(300, 80)
	go.add_theme_font_size_override("font_size", 34)
	go.pressed.connect(_start_game)
	box.add_child(go)

func _build_play(root: VBoxContainer) -> void:
	play_box = MarginContainer.new()
	play_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	play_box.add_theme_constant_override("margin_left", 16)
	play_box.add_theme_constant_override("margin_right", 16)
	play_box.add_theme_constant_override("margin_bottom", 24)
	root.add_child(play_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	play_box.add_child(box)

	var hud := HBoxContainer.new()
	box.add_child(hud)
	level_label = _label("", 34, Color(1, 0.84, 0.3))
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud.add_child(level_label)
	lives_label = _label("", 34, Color(1, 0.4, 0.5))
	lives_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(lives_label)

	status_label = _label("", 28, Color(1, 1, 1))
	box.add_child(status_label)

	grid_holder = CenterContainer.new()
	grid_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(grid_holder)

func _build_end(root: VBoxContainer) -> void:
	end_box = CenterContainer.new()
	end_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(end_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	end_box.add_child(box)
	box.add_child(_label(tr("Game Over"), 44, Color(1, 0.84, 0.3)))
	end_label = _label("", 30, Color(1, 1, 1), 440)
	box.add_child(end_label)
	var again := Button.new()
	again.text = tr("Play Again")
	again.custom_minimum_size = Vector2(300, 72)
	again.add_theme_font_size_override("font_size", 30)
	again.pressed.connect(_start_game)
	box.add_child(again)
	var hub := Button.new()
	hub.text = tr("🏠 %s Home") % tr(TITLE_FOR_HOME)
	hub.custom_minimum_size = Vector2(320, 64)
	_bare(hub, Color.WHITE)
	hub.pressed.connect(_go_home)
	box.add_child(hub)

func _label(text: String, size: int, color: Color, width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if width > 0.0:
		l.custom_minimum_size = Vector2(width, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l

func _show_start() -> void:
	phase = Phase.IDLE
	start_box.visible = true
	play_box.visible = false
	end_box.visible = false

func _start_game() -> void:
	engine.reset()
	_fresh_run()
	start_box.visible = false
	end_box.visible = false
	play_box.visible = true
	_begin_round()

## Builds the grid for the current level and lights the pattern.
func _begin_round() -> void:
	_build_grid()
	_update_hud()
	phase = Phase.SHOW
	phase_id += 1
	status_label.text = tr("Remember these tiles…")
	for i in engine.target:
		_paint(i, COLOR_LIT)
	_wait(engine.show_secs(), _begin_recall)

func _begin_recall() -> void:
	phase = Phase.RECALL
	phase_id += 1
	for i in tiles.size():
		_paint(i, COLOR_IDLE)
	status_label.text = tr("Tap the tiles that lit up")

func _build_grid() -> void:
	for c in grid_holder.get_children():
		grid_holder.remove_child(c)
		c.queue_free()
	tiles.clear()
	var side: int = engine.side
	var gap := 8
	var size_px := _tile_px()
	grid = GridContainer.new()
	grid.set_meta("game_pieces", true)
	grid.columns = side
	grid.add_theme_constant_override("h_separation", gap)
	grid.add_theme_constant_override("v_separation", gap)
	grid_holder.add_child(grid)
	for i in side * side:
		var b := Button.new()
		b.custom_minimum_size = Vector2(size_px, size_px)
		b.set_meta("sfx", "")  # the game plays its own tile sounds
		b.pressed.connect(_on_tile.bind(i))
		grid.add_child(b)
		tiles.append(b)
		_paint(i, COLOR_IDLE)

## Tiles as big as fit, by width and by height (a wide window cut the grid off).
func _tile_px() -> float:
	var n: int = engine.side
	var v := get_viewport_rect().size
	return clampf((minf(v.x - 32.0, v.y - 250.0) - 8.0 * (n - 1)) / n, 30.0, 130.0)

func _paint(index: int, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(10)
	var b: Button = tiles[index]
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, sb)

func _update_hud() -> void:
	level_label.text = tr("Level %d") % engine.level
	lives_label.text = "♥".repeat(maxi(engine.lives, 0))

## A one-shot pause that dies with the scene, and is ignored if the phase
## has moved on (the player can leave or restart meanwhile).
func _wait(secs: float, then: Callable) -> void:
	var id := phase_id
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(_after_wait.bind(id, then))

func _after_wait(id: int, then: Callable) -> void:
	if id == phase_id:
		then.call()

func _on_tile(index: int) -> void:
	if phase != Phase.RECALL:
		return
	var result: String = engine.tap(index)
	match result:
		"ignored":
			return
		"hit":
			_paint(index, COLOR_HIT)
			_sfx("letter_right")
		"clear":
			_paint(index, COLOR_HIT)
			_sfx("win")
			phase = Phase.BETWEEN
			phase_id += 1
			status_label.text = tr("Level cleared!")
			_wait(0.9, _new_round)
		"miss":
			_paint(index, COLOR_MISS)
			_sfx("letter_wrong")
			_reveal_missed()
			phase = Phase.BETWEEN
			phase_id += 1
			status_label.text = tr("Wrong tile! Try again.")
			_update_hud()
			_wait(1.5, _new_round)
		"over":
			_paint(index, COLOR_MISS)
			_reveal_missed()
			phase = Phase.BETWEEN
			phase_id += 1
			_update_hud()
			_wait(1.5, _finish)

## Shows the tiles the player didn't get to.
func _reveal_missed() -> void:
	for i in engine.target:
		if not engine.found.has(i):
			_paint(i, COLOR_LIT)

## A fresh pattern: for the next level after a clear, or the same level after a miss.
func _new_round() -> void:
	engine.start_round()
	_begin_round()

func _finish() -> void:
	phase = Phase.OVER
	phase_id += 1
	play_box.visible = false
	end_box.visible = true
	SaveUtil.delete(SAVE_PATH)
	var text := tr("Levels cleared: %d") % engine.cleared
	if info:
		info.add("Games played")
		var record: bool = info.high("Best score", int(clean.get("score", engine.cleared))) and engine.cleared > 0
		if record:
			text += "\n" + tr("New best!")
			info.celebrate("New best!")
		else:
			text += "\n" + tr("Best: %d") % int(info.get_stat("Best score", 0))
	if helped:
		text += "\n" + tr("Records count from before the help.")
	end_label.text = text

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/memory_grid/memory_grid_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S10 Bento Grid; colours complementary blue/orange.
		"landing": "bento",
		"landing_style": MenuStyles,
		"title_font": "res://games/memory_grid/title.ttf",
		"title_colors": [Color("ff9a2e"), Color("4da3ff")],
		"landing_colors": [Color("0a1230"), Color("1a2a5c")],
		"menu_color": Color("ff9a2e"),
		"retro": true,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _look_options,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"daily_helps": true,   # one help (money model, owner 2026-12-23)
		"help": preload("res://scripts/games/memory_grid/memory_grid_help.gd"),
		"info": info,
		"play_look": "recall", "play_color": Color("ffb02e"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Tiles light up — tap the same ones back. The grid keeps growing.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "Three misses and you're out", "action": _start_game}],
		"restart": _start_game,
		"helps": [{"text": "❤ Extra life", "how": "Gives you one more life in this game.", "action": _help_life}],
		"board_note": "Your best score.",
	})
	add_child(home)
	home.track_help_button(help_btn, "❤ Extra life")
	resized.connect(_fit)
	_fit.call_deferred()

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 4.3, 40.0)
	var o := Vector2(c.size.x / 2.0 - k * 2, c.size.y / 2.0 - k * 2)
	var lit := [1, 6, 8, 11, 14]
	for i in 16:
		var r := Rect2(o + Vector2(i % 4, int(i / 4)) * k, Vector2(k, k)).grow(-3)
		if lit.has(i):
			HomeKit.glow_rect(c, r, COLOR_LIT, 2.0, 0.5)
		else:
			HomeKit.glow_rect(c, r, HomeKit.BLUE, 1.0, 0.06)

# ---------- helps (STANDARDS §17) ----------

## ❤ help: one more life.
func _help_life() -> bool:
	if phase == Phase.IDLE or phase == Phase.OVER:
		return false
	_mark_help()
	engine.lives += 1
	_update_hud()
	_sfx("powerup")
	return true

# ---------- save, help, look and layout (2026-12-25) ----------

const SaveUtil = preload("res://scripts/common/save_util.gd")
const VOODOO_PATH := "res://scripts/common/voodoo.gd"   # loaded, never preloaded (apps before v0.21)
const SAVE_PATH := "user://memory_grid_save.json"
const LOOK_PATH := "user://memory_grid_look.json"
## Backgrounds a subscriber can pick (looks only). The first one is everybody's.
const BACKS := ["Night", "Sunset", "Sea"]
const BACK_COLORS := [[], [Color("2a0f3a"), Color("8a3a32")], [Color("04203a"), Color("0f6a70")]]

var back_look := 0
var voodoo_on := false
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var look_bg: Control
var help_btn: Button
var helped := false          # a help was used in this game: records stay as they were before it
var clean := {}              # the score (and streak) at that moment
var run_id := 0              # a timer from an abandoned game must not touch the new one

func _fresh_run() -> void:
	run_id += 1
	helped = false
	clean = {}
	SaveUtil.delete(SAVE_PATH)

func _mark_help() -> void:
	if not helped:
		helped = true
		clean = {"score": engine.cleared}

func _in_run() -> bool:
	return play_box != null and play_box.visible

## The engine's own numbers, whatever they are (its random source and question bank aside).
func _engine_state() -> Dictionary:
	var d := {}
	for p in engine.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not str(p.name) in ["rng", "bank"]:
			d[str(p.name)] = engine.get(p.name)
	return d

## The kit calls this on pausing and leaving.
func _save_game() -> void:
	if _in_run():
		SaveUtil.write(SAVE_PATH, {"e": var_to_str(_engine_state()), "helped": helped, "clean": var_to_str(clean), "x": _extra()})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	var e = str_to_var(str(d.get("e", ""))) if d is Dictionary else null
	if not e is Dictionary:
		_start_game()
		return
	run_id += 1
	for k in e:
		engine.set(k, e[k])
	helped = bool(d.get("helped", false))
	var c = str_to_var(str(d.get("clean", "{}")))
	clean = c if c is Dictionary else {}
	start_box.visible = false
	end_box.visible = false
	play_box.visible = true
	_resume_run(d.get("x", {}))

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	var e = str_to_var(str(d.get("e", ""))) if d is Dictionary else null
	return tr("Level %d") % int(e.level) if e is Dictionary else ""

func _extra() -> Dictionary:
	return {"asked": phase == Phase.RECALL}

## Left while answering: the same one again, straight to the answer. Left while it was still
## showing: a new one of the same size.
func _resume_run(x: Dictionary) -> void:
	if engine.lives <= 0:
		_finish()
	elif bool(x.get("asked", false)):
		_begin_round()
		_begin_recall()
		for i in engine.found:
			_paint(int(i), COLOR_HIT)
	else:
		_new_round()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			if play_box:
				play_box.modulate.a = 0.0   # no reading or memorizing while the clock stands still
		NOTIFICATION_UNPAUSED:
			if play_box:
				play_box.modulate.a = 1.0
		NOTIFICATION_WM_CLOSE_REQUEST:
			_save_game()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if is_node_ready() and home and _in_run() and not get_tree().paused:
				home.pause()

func _bare(b: Button, color: Color, line: bool = false) -> void:
	HomeKit.bare_button(b, color, line)
	for st in ["font_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(st, color)

func _draw_look() -> void:
	var s := look_bg.size
	var k: int = back_look if HomeKit.full_access() else 0
	var cols: Array = [Color("0a0212"), Color("2a0a3a")] if voodoo_on else BACK_COLORS[k]
	if not cols.is_empty():
		look_bg.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([cols[0], cols[0], cols[1], cols[1]]))
	if voodoo_on and Voodoo:
		Voodoo.draw_skull(look_bg, Vector2(s.x / 2.0, s.y * 0.4), minf(s.x, s.y) * 0.55, Color(Voodoo.BONE, 0.10), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.15))

func _set_skin(name_: String) -> void:
	voodoo_on = name_ == "voodoo"
	if home:
		home._set_retro(false)   # the retro filter made small text and colours hard to read
	look_bg.queue_redraw()

func _look_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Background"))
	var names: Array = []
	for i in BACKS.size():
		names.append(tr(BACKS[i]) if sub or i == 0 else "★ " + tr(BACKS[i]))
	body.add_child(home.choice_row(names, back_look if sub else 0, _on_back))

func _on_back(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_back.bind(i))
		return
	back_look = i
	SaveUtil.write(LOOK_PATH, {"back": i})
	look_bg.queue_redraw()

## A wide window plays in a centred column; a low one (large text) gets smaller rows.
func _fit() -> void:
	var s := size
	var low := s.y < 620.0
	var is_wide := s.x > s.y * 1.15
	var side := int(maxf(16.0, (s.x - 980.0) / 2.0)) if is_wide else 16
	var room := minf(s.x - side * 2.0 - 8.0, 940.0)
	play_box.add_theme_constant_override("margin_left", side)
	play_box.add_theme_constant_override("margin_right", side)
	play_box.add_theme_constant_override("margin_bottom", 8 if low else 24)
	var card: Node = end_box.get_child(0)
	card.add_theme_constant_override("separation", 6 if low else 20)
	for c in card.get_children():   # the result, whole on a low window too
		if c is Button:
			c.custom_minimum_size.y = 50 if low else 72
		elif c == end_label:
			c.custom_minimum_size.x = minf(room, 760.0) if low else 440.0
			c.add_theme_font_size_override("font_size", 22 if low else 30)
		else:
			c.add_theme_font_size_override("font_size", 30 if low else 44)
	if grid and is_instance_valid(grid):
		var px := _tile_px()
		for b in tiles:
			b.custom_minimum_size = Vector2(px, px)

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_game)

func review_over() -> void:
	_finish()

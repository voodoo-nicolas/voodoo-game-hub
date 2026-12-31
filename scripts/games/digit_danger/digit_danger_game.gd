extends Control

## Digit Danger -- circle the digits to keep, erase the rest, until every row, column and colour area adds
## up to its sum. Three hearts, no clock, levels that get tougher (owner 2026-12-24).
## Menu style: carousel, stock tier (digit_danger_carousel.gd). Owner art: none yet, pictures are code-drawn.
## Money model: free game. Help = 💡 Hint (1 per 12 h, subscribers 5 a day); a level solved with a hint
## earns no stars, so the ranked "Total stars" never gains from it. Subscriber extra: two board colour sets.

const Carousel = preload("res://scripts/games/digit_danger/digit_danger_carousel.gd")
const DigitEngine = preload("res://scripts/games/digit_danger/digit_danger_engine.gd")
const HELP = preload("res://scripts/games/digit_danger/digit_danger_help.gd")
const HomeKit = preload("res://scripts/games/digit_danger/home_kit.gd")
const SoundLib = preload("res://scripts/games/digit_danger/sound_lib.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # STANDARDS §18; APK-side, load() guarded

const PROGRESS_PATH := "user://digit_danger.json"      # stars per level, furthest level, colour set
const SAVE_PATH := "user://digit_danger_play.json"     # the level being played

## Board colour sets: nine area colours each. "sub": for subscribers (looks only).
const SETS := [
	{"id": "candy", "sub": false, "c": ["ffa8a3", "a9d4ff", "f8e58c", "c3bcff", "aee8b8", "ffcf9e", "ffb3e6", "a8ebe6", "d9c3ab"]},
	{"id": "clear", "sub": false, "c": ["f2a65a", "8fcdf2", "f5ec7e", "5fb99b", "7fa6d9", "e5865f", "dba3c6", "d5d8de", "b6d878"]},
	{"id": "sunset", "sub": true, "c": ["ff8f7a", "ffd36e", "f7a6c4", "c79bf0", "ffb25c", "f3e2a9", "e58fa8", "a7a2ec", "f6c5a4"]},
	{"id": "sea", "sub": true, "c": ["7fd6e8", "a5f0cf", "89b4f7", "d6f3a2", "5cc4b4", "c2dcfa", "a9a6f2", "f3e6b8", "74e0a7"]},
]
const PAPER := Color("f4f1e8")
const INK := Color("1c2130")
const DARK := Color("14171f")
const YELLOW := Color("ffc928")
const RED := Color("ff5a4d")
const GREEN := Color("49d17d")
const NEON := Color("7dffb0")
const ANIM := 0.32

var info = null
var cloud: Node = null
var home
var engine: DigitEngine
var unlocked := 1
var stars_by_level := {}     # "12" -> 0..3 (0 = solved with a hint)
var set_id := "candy"
var skin := "classic"
var keep_tool := true        # pencil (circle) or eraser
var started := false         # a level is being played: _save_game() may write
var closing := false         # the last digits are settling, the card is about to show

var board: Control
var hearts_box: Control
var level_label: Label
var caption: Label
var pause_btn: Button
var hint_btn: Button
var pencil_btn: Button
var eraser_btn: Button
var end_card: ColorRect
var end_label: Label
var end_main: Button
var ring: GradientTexture2D
var anims := {}              # cell -> [kind, seconds left]; kinds: keep, erase, wrong
var glow_group := -1         # the line a hint points at
var glow_left := 0.0
var won := false

func _ready() -> void:
	preload("res://scripts/games/digit_danger/digit_danger_i18n.gd").install(self)   # first: the menus are built in _build_ui
	Orientation.lock_portrait()
	engine = DigitEngine.new()
	engine.load_level(1)
	_read_progress()
	_build_ui()
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 0, 2.0)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("digit_danger", PROGRESS_PATH, _progress_score, _on_cloud_loaded)
		add_child(cloud)

# ---------- progress ----------

func _read_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if not d is Dictionary:
		return
	unlocked = clampi(int(d.get("unlocked", 1)), 1, DigitEngine.level_count())
	var st = d.get("stars", {})
	stars_by_level = st if st is Dictionary else {}
	set_id = str(d.get("set", "candy"))

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, {"unlocked": unlocked, "stars": stars_by_level, "set": set_id})
	if cloud:
		cloud.saved()
		if cloud.has_method("report_completion"):
			cloud.report_completion(stars_by_level.size(), DigitEngine.level_count())

## Cloud vs device: more levels solved wins, then more stars.
func _progress_score(d: Dictionary) -> int:
	var st = d.get("stars", {})
	if not st is Dictionary:
		return 0
	var total := 0
	for k in st:
		total += int(st[k])
	return st.size() * 4 + total

func _on_cloud_loaded() -> void:
	_read_progress()
	_feed_stats()
	if home:
		home.refresh()
	board.queue_redraw()

func solved(lv: int) -> bool:
	return stars_by_level.has(str(lv))

func stars_of(lv: int) -> int:
	return int(stars_by_level.get(str(lv), 0))

## Where PLAY goes: the furthest level reached.
func next_level() -> int:
	return unlocked

func total_stars() -> int:
	var t := 0
	for k in stars_by_level:
		t += int(stars_by_level[k])
	return t

func _feed_stats() -> void:
	if info == null:
		return
	info.high("Total stars", total_stars())
	info.high("Levels solved", stars_by_level.size())
	info.high("Perfect levels", stars_by_level.values().filter(func(v): return int(v) == 3).size())

# ---------- screen ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.8, 0.84, 0.94, 0.98, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0), Color(1, 1, 1, 0)])
	ring = GradientTexture2D.new()   # one picture for every circle (a draw_arc each would cost far more)
	ring.gradient = g
	ring.fill = GradientTexture2D.FILL_RADIAL
	ring.fill_from = Vector2(0.5, 0.5)
	ring.fill_to = Vector2(1.0, 0.5)
	ring.width = 128
	ring.height = 128

	var bg := Control.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(_draw_bg.bind(bg))
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	pause_btn = _bare_btn(_on_pause, _draw_pause)
	pause_btn.name = "Pause"
	level_label = HomeKit.label("", 40, Color.WHITE, false, true)
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(level_label)
	hint_btn = Button.new()
	hint_btn.name = "Hint"
	hint_btn.focus_mode = Control.FOCUS_NONE
	hint_btn.text = "💡"
	hint_btn.add_theme_font_size_override("font_size", 38)
	HomeKit.bare_button(hint_btn, YELLOW)
	hint_btn.pressed.connect(_on_hint)
	add_child(hint_btn)
	hearts_box = Control.new()
	hearts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hearts_box.draw.connect(_draw_hearts)
	add_child(hearts_box)
	caption = HomeKit.label("", 24, Color(1, 1, 1, 0.85), true, true)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	board = Control.new()
	board.name = "Board"
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	add_child(board)
	eraser_btn = _bare_btn(_pick_tool.bind(false), _draw_tool.bind(false))
	eraser_btn.name = "Eraser"
	pencil_btn = _bare_btn(_pick_tool.bind(true), _draw_tool.bind(true))
	pencil_btn.name = "Pencil"

	end_card = UI.build_dialog("", [
		{"text": tr("Next Level"), "action": _on_end_main},
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	add_child(end_card)
	end_label = end_card.get_meta("message_label")
	var box: Node = end_label.get_parent()
	for c in box.get_children():
		if c is Button and end_main == null:
			end_main = c
	_bare_card(box)
	box.child_entered_tree.connect(_on_card_child.bind(box))

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	_build_home()
	home.track_help_button(hint_btn, "💡")
	if info:
		add_child(info)
		_feed_stats()
	resized.connect(_layout)
	_layout()

func _build_home() -> void:
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"menu_color": YELLOW,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"title_font": "res://games/digit_danger/title.ttf",
		"help": HELP,
		"info": info,
		"play_look": "hazard", "play_color": Color("ffd23f"),  # STANDARDS §9.8a
		"accent": YELLOW,
		"subtitle": "Keep the right digits. Erase the rest.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "action": _play_next}],
		"restart": _restart,
		"daily_helps": true,
		"helps": [{"text": "💡 Hint", "how": "Settles the next digit you can work out and lights up the line that proves it. The level then gives no stars.", "action": _help_hint}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"options": _add_options,
		"board": "Total stars",
		"board_note": "All your stars together. Levels solved with a hint give none.",
	})
	add_child(home)

func _bare_btn(cb: Callable, painter: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(cb)
	b.draw.connect(func(): painter.call(b))
	add_child(b)
	return b

## Result card (§19f): only the first button keeps its box; the rest, and what the app adds later, is bare.
func _bare_card(box: Node) -> void:
	if not is_instance_valid(box):
		return
	for c in box.get_children():
		if c is Button and c != end_main and not c.has_meta("dd_bare"):
			c.set_meta("dd_bare", true)
			HomeKit.bare_button(c, Color(1.0, 0.93, 0.7))

func _on_card_child(_c: Node, box: Node) -> void:
	_bare_card.call_deferred(box)

## Upright: everything in one column. Wide window: the board on the left, the rest on its right.
func _layout() -> void:
	var s := size
	if s.x <= 1.0 or board == null:
		return
	if s.x > s.y * 1.1:
		var side := minf(s.y - 40.0, s.x * 0.6)
		board.size = Vector2(side, side)
		board.position = Vector2(maxf(20.0, (s.x - side - 420.0) * 0.4), (s.y - side) / 2.0)
		var x := board.position.x + side + 20.0
		var w := s.x - x - 20.0
		pause_btn.position = Vector2(s.x - 112.0, 24.0)
		level_label.position = Vector2(x + 96.0, 24.0)
		level_label.size = Vector2(w - 192.0, 88.0)
		hearts_box.position = Vector2(x, s.y * 0.2)
		hearts_box.size = Vector2(w, 70.0)
		caption.position = Vector2(x + 10.0, s.y * 0.32)
		caption.size = Vector2(w - 20.0, s.y * 0.2)
		var tw := minf(150.0, w * 0.4)
		eraser_btn.position = Vector2(x + w / 2.0 - tw - 10.0, s.y * 0.55)
		pencil_btn.position = Vector2(x + w / 2.0 + 10.0, s.y * 0.55)
		eraser_btn.size = Vector2(tw, 140.0)
		hint_btn.size = Vector2(150.0, 88.0)
		hint_btn.position = Vector2(x + w / 2.0 - 75.0, s.y * 0.8)
	else:
		pause_btn.position = Vector2(12.0, 28.0)
		level_label.position = Vector2(112.0, 28.0)
		level_label.size = Vector2(s.x - 224.0, 88.0)
		hint_btn.size = Vector2(120.0, 88.0)
		hint_btn.position = Vector2(s.x - 128.0, 28.0)
		hearts_box.position = Vector2(0.0, 122.0)
		hearts_box.size = Vector2(s.x, 64.0)
		var tools_h := 150.0
		var room := s.y - 196.0 - tools_h - 40.0
		var side := minf(s.x - 16.0, room - 80.0)
		board.size = Vector2(side, side)
		var top := 196.0 + maxf(0.0, (room - 80.0 - side) * 0.4)
		board.position = Vector2((s.x - side) / 2.0, top)
		caption.position = Vector2(24.0, top + side + 4.0)
		caption.size = Vector2(s.x - 48.0, 76.0)
		var ty := s.y - tools_h - 40.0 - maxf(0.0, (room - 80.0 - side) * 0.3)
		eraser_btn.position = Vector2(s.x / 2.0 - 170.0, ty)
		pencil_btn.position = Vector2(s.x / 2.0 + 20.0, ty)
		eraser_btn.size = Vector2(150.0, tools_h)
	pause_btn.size = Vector2(96.0, 88.0)
	pencil_btn.size = eraser_btn.size
	for c in [board, hearts_box, pause_btn, eraser_btn, pencil_btn]:
		c.queue_redraw()

# ---------- play ----------

func _play_next() -> void:
	start_level(next_level())

func start_level(lv: int) -> void:
	engine.load_level(lv)
	SaveUtil.delete(SAVE_PATH)
	_begin()
	if info and info.has_method("level_start"):
		info.level_start(engine.level)

func _begin() -> void:
	started = true
	closing = false
	won = false
	anims.clear()
	glow_group = -1
	end_card.visible = false
	_pick_tool(true)
	_refresh()

func _restart() -> void:
	start_level(engine.level)

func _refresh() -> void:
	level_label.text = tr("Level %d") % engine.level
	level_label.add_theme_color_override("font_color", RED.lightened(0.2) if DigitEngine.is_danger(engine.level) else Color.WHITE)
	var t := ""
	match engine.level:
		1: t = tr("Circle the digits that add up to the numbers outside. Erase the others.")
		2: t = tr("The small number in a colour is the sum of that colour.")
		3: t = tr("A digit bigger than its sum has to go.")
	if t == "" and DigitEngine.is_danger(engine.level):
		t = tr("Danger level!")
	caption.text = t
	hint_btn.modulate.a = 1.0
	home.refresh_helps()
	board.queue_redraw()
	hearts_box.queue_redraw()

func _pick_tool(keep: bool) -> void:
	keep_tool = keep
	pencil_btn.queue_redraw()
	eraser_btn.queue_redraw()

func _busy() -> bool:
	return not started or closing or end_card.visible

## Taps come as mouse clicks too (phones send both): only the click counts.
func _on_board_input(ev: InputEvent) -> void:
	if _busy() or not ev is InputEventMouseButton or not ev.pressed:
		return
	if ev.button_index != MOUSE_BUTTON_LEFT and ev.button_index != MOUSE_BUTTON_RIGHT:
		return
	var i := _cell_at(ev.position)
	if i >= 0:
		_use(i, keep_tool if ev.button_index == MOUSE_BUTTON_LEFT else not keep_tool)

func _use(i: int, keep: bool) -> void:
	var r := engine.mark(i, keep)
	if r == "":
		return
	glow_group = -1
	if r == "wrong":
		_animate(i, "wrong")
		SoundLib.play(self, "ui/wrong", -8.0)
		hearts_box.queue_redraw()
	else:
		_animate(i, "keep" if keep else "erase")
		var done: bool = engine.groups_of(i).any(engine.group_done)
		if done:
			SoundLib.play(self, "reward/coin_plingy", -12.0)
		elif keep:
			SoundLib.play(self, "impact/wood_light", -8.0)
		else:
			SoundLib.play(self, "rpg/cloth", -4.0)
	_after_mark()

func _after_mark() -> void:
	board.queue_redraw()
	if engine.is_lost():
		_finish(false)
	elif engine.is_won():
		_finish(true)
	else:
		_save_game()

func _finish(win: bool) -> void:
	closing = true
	won = win
	SaveUtil.delete(SAVE_PATH)
	if win:
		for i in engine.settle_rest():
			_animate(i, "keep" if engine.marks[i] == DigitEngine.KEPT else "erase")
		_bank()
	elif info:
		info.result("loss")
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(_show_end)

## The win is written at once, before the card: leaving now loses nothing. (GameInfo plays the win / lose sound.)
func _bank() -> void:
	var key := str(engine.level)
	stars_by_level[key] = maxi(stars_of(engine.level), engine.stars())
	if engine.level == unlocked and unlocked < DigitEngine.level_count():
		unlocked += 1
	_save_progress()
	if info:
		info.result("win")
		_feed_stats()

func _show_end() -> void:
	closing = false
	if won:
		var st := engine.stars()
		var t := tr("Great job!") + "\n" + "★".repeat(st) + "☆".repeat(3 - st)
		if engine.helped:
			t = tr("Solved!") + "\n" + tr("A hint was used: no stars this time.")
		if engine.level >= DigitEngine.level_count():
			t += "\n" + tr("That was the last level for now. More to come!")
		end_label.text = t
		end_main.text = tr("Next Level") if engine.level < DigitEngine.level_count() else tr("🏠 Home")
	else:
		end_label.text = tr("Out of hearts") + "\n" + tr("Level %d") % engine.level
		end_main.text = tr("Try Again")
	var last := won and engine.level >= DigitEngine.level_count()
	for c in end_main.get_parent().get_children():   # "Play Again" would repeat "Try Again", Home the last level's Home
		if c is Button and c.text == tr("Play Again"):
			c.visible = won
		elif c is Button and c != end_main and c.text == tr("🏠 Home"):
			c.visible = not last
	end_card.visible = true

func _on_end_main() -> void:
	if not won:
		_restart()
	elif engine.level < DigitEngine.level_count():
		start_level(engine.level + 1)
	else:
		_go_home()

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

# ---------- save ----------

func _save_game() -> void:
	if not started or closing or engine.is_lost() or engine.is_won():
		return
	if engine.marks.all(func(m): return m == DigitEngine.OPEN):
		return   # nothing done yet: PLAY opens the same level anyway
	SaveUtil.write(SAVE_PATH, engine.to_dict())

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_dict(d) or engine.is_won():
		start_level(engine.level if d is Dictionary else next_level())
		return
	_begin()
	if info and info.has_method("level_start"):
		info.level_start(engine.level)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return tr("Level %d") % int(d.get("level", 1)) if d is Dictionary else ""

# ---------- help ----------

func _on_hint() -> void:
	if not _busy():
		home.try_help(_help_hint)

func _help_hint() -> bool:
	if _busy():
		return false
	var h := engine.hint()
	if h.is_empty():
		return false
	engine.helped = true
	engine.mark(h.cell, h.keep)
	_animate(h.cell, "keep" if h.keep else "erase")
	glow_group = h.group
	glow_left = 5.0
	set_process(true)
	var g: int = h.group
	caption.text = tr("This row proves it.") if g < engine.n else tr("This column proves it.") if g < engine.n * 2 else tr("This colour proves it.")
	SoundLib.play(self, "reward/powerup", -10.0)
	_after_mark()
	return true

# ---------- options: board colours ----------

## The set in use. A subscriber set stays picked while a subscription is off, just not shown.
func _board_set() -> Dictionary:
	for s in SETS:
		if s.id == set_id and (not s.sub or HomeKit.full_access()):
			return s
	return SETS[0]

func _area_color(a: int) -> Color:
	var c := Color(str(_board_set().c[a % 9]))
	return c.darkened(0.72) if skin == "voodoo" else c

func _add_options(body: VBoxContainer) -> void:
	var show_subs: bool = HomeKit.full_access() or HomeKit.can_offer()
	body.add_child(home.section("Board colours"))
	var row := HBoxContainer.new()
	row.name = "BoardColours"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	body.add_child(row)
	for s in SETS:
		if s.sub and not show_subs:
			continue
		var b := Button.new()
		b.name = str(s.id).capitalize()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(98, 124)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(_draw_swatch.bind(b, s))
		b.pressed.connect(_pick_set.bind(s, row))
		row.add_child(b)
	var t := Timer.new()   # a purchase on the offer card shows within a blink
	t.wait_time = 0.4
	t.autostart = true
	t.timeout.connect(_redraw_row.bind(row))
	row.add_child(t)
	if show_subs and not HomeKit.full_access():
		body.add_child(HomeKit.label(tr("★ The last two are for subscribers."), 21, Color(0.75, 0.8, 0.9), true))

func _redraw_row(row: Control) -> void:
	for c in row.get_children():
		if c is Control:
			c.queue_redraw()

func _pick_set(s: Dictionary, row: Control) -> void:
	if s.sub and not HomeKit.full_access():
		home.open_offer()
		return
	set_id = s.id
	_save_progress()
	_redraw_row(row)
	board.queue_redraw()

func _draw_swatch(b: Button, s: Dictionary) -> void:
	var c := 26.0
	var o := Vector2((b.size.x - c * 3.0) / 2.0, 8.0)
	for i in 9:
		b.draw_rect(Rect2(o + Vector2(i % 3, i / 3) * c, Vector2(c, c)), Color(str(s.c[i])))
	b.draw_rect(Rect2(o, Vector2(c, c) * 3.0), Color.WHITE, false, 2.0)
	if s.id == _board_set().id:
		b.draw_rect(Rect2(b.size.x / 2.0 - 30.0, b.size.y - 14.0, 60.0, 6.0), GREEN)
	elif s.sub and not HomeKit.full_access():
		var l := Vector2(b.size.x / 2.0, b.size.y - 14.0)
		b.draw_arc(l + Vector2(0, -4), 6.0, PI, TAU, 10, Color.WHITE, 3.0)
		b.draw_rect(Rect2(l + Vector2(-9, -4), Vector2(18, 14)), Color.WHITE)

# ---------- looks ----------

func _set_skin(which: String) -> void:
	skin = which
	for c in find_children("*", "Control", true, false):
		if c.get_parent() == self:
			c.queue_redraw()
		if "heroes" in c:   # the Landing and its picture
			c.refresh()

func _reduced() -> bool:
	var st := get_node_or_null("/root/Settings")
	return st != null and "reduce_motion" in st and bool(st.reduce_motion)

func _animate(i: int, kind: String) -> void:
	if _reduced() and kind != "wrong":
		return
	anims[i] = [kind, ANIM if kind != "wrong" else 0.7]
	set_process(true)

func _process(delta: float) -> void:
	for i in anims.keys():
		anims[i][1] -= delta
		if anims[i][1] <= 0.0:
			anims.erase(i)
	if glow_group >= 0:
		glow_left -= delta
		if glow_left <= 0.0:
			glow_group = -1
	board.queue_redraw()
	if anims.is_empty() and glow_group < 0:
		set_process(false)

func _draw_bg(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("07060d") if skin == "voodoo" else DARK)
	var col := Color(NEON, 0.05) if skin == "voodoo" else Color(YELLOW, 0.045)
	var pts := PackedVector2Array()   # faint caution stripes
	var x := -c.size.y
	while x < c.size.x:
		pts.append_array([Vector2(x, c.size.y), Vector2(x + c.size.y, 0)])
		x += 120.0
	c.draw_multiline(pts, col, 34.0)

func _draw_pause(b: Button) -> void:
	var c := b.size / 2.0
	for dx in [-13.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx, c.y - 17.0, 8.0, 34.0), Color(1, 1, 1, 0.95))

func _draw_hearts() -> void:
	var r := hearts_box.size.y * 0.27
	for k in DigitEngine.HEARTS:
		var at := Vector2(hearts_box.size.x / 2.0 + (k - 1) * r * 3.4, hearts_box.size.y / 2.0)
		var on := k < engine.hearts
		if skin == "voodoo":
			_skull(hearts_box, at, r, NEON if on else Color(1, 1, 1, 0.16))
		else:
			_heart(hearts_box, at, r, RED if on else Color(1, 1, 1, 0.16))

func _heart(ci: Control, at: Vector2, r: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		p.append(at + Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * r / 13.0)
	ci.draw_colored_polygon(p, col)

func _skull(ci: Control, at: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(at + Vector2(0, -r * 0.2), r, col)
	ci.draw_rect(Rect2(at + Vector2(-r * 0.55, r * 0.4), Vector2(r * 1.1, r * 0.75)), col)
	for dx in [-0.4, 0.4]:
		ci.draw_circle(at + Vector2(dx * r, -r * 0.1), r * 0.27, Color("07060d"))
	for dx in [-0.2, 0.2]:
		ci.draw_line(at + Vector2(dx * r, r * 0.7), at + Vector2(dx * r, r * 1.15), Color("07060d"), 2.0)

## The two tools: a drawn picture, its word, and a line under the one in use (no box, §19f).
func _draw_tool(b: Button, keep: bool) -> void:
	var on := keep == keep_tool
	var acc := NEON if skin == "voodoo" else YELLOW
	var col := acc if on else Color(1, 1, 1, 0.55)
	var c := Vector2(b.size.x / 2.0, b.size.y * 0.34)
	var r := minf(b.size.x, b.size.y) * 0.27
	if keep:
		b.draw_arc(c, r, deg_to_rad(-20), deg_to_rad(285), 30, col, 6.0)
		var d := Vector2(1, -1).normalized()
		var q := Vector2(1, 1).normalized() * r * 0.24
		var tip := c + Vector2(-r * 0.25, r * 0.25)
		b.draw_colored_polygon(PackedVector2Array([tip, tip + d * r * 0.4 + q, tip + d * r * 1.7 + q, tip + d * r * 1.7 - q, tip + d * r * 0.4 - q]), col)
	else:
		b.draw_set_transform(c, deg_to_rad(-40))
		b.draw_rect(Rect2(-r * 1.05, -r * 0.5, r * 0.75, r), RED.lightened(0.35) if on else col)
		b.draw_rect(Rect2(-r * 0.24, -r * 0.5, r * 1.3, r), col)
		b.draw_set_transform(Vector2.ZERO)
		b.draw_line(c + Vector2(-r * 0.7, r * 1.08), c + Vector2(r, r * 1.08), col, 5.0)
	var font := b.get_theme_font("font")
	var word := tr("Keep") if keep else tr("Erase")
	b.draw_string(font, Vector2(0, b.size.y * 0.82), word, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 28, col)
	if on:
		b.draw_rect(Rect2(b.size.x / 2.0 - 40.0, b.size.y - 12.0, 80.0, 6.0), acc)

# ---------- board ----------

## The grid sits right of and below the sums; one sum strip is about 0.85 of a cell.
func _cell() -> float:
	return board.size.x / (engine.n + 0.9)

func _origin() -> Vector2:
	return board.size - Vector2.ONE * (_cell() * engine.n + 2.0)

func _cell_at(p: Vector2) -> int:
	var q := (p - _origin()) / _cell()
	if q.x < 0.0 or q.y < 0.0 or q.x >= engine.n or q.y >= engine.n:
		return -1
	return int(q.y) * engine.n + int(q.x)

func _draw_board() -> void:
	var n := engine.n
	var cs := _cell()
	var o := _origin()
	var font := board.get_theme_font("font")
	var dark := skin == "voodoo"
	var ink := Color.WHITE if dark else INK
	var fs := int(cs * 0.5)
	var done: Array[bool] = []
	for g in engine.groups.size():
		done.append(engine.group_done(g))
	# tiles; a finished colour fades to paper
	for i in n * n:
		var col := _area_color(engine.area[i])
		if done[n * 2 + engine.area[i]]:
			col = col.lerp(Color("15131f") if dark else PAPER, 0.75)
		var at := o + Vector2(i % n, i / n) * cs
		var shake := 0.0
		if anims.has(i) and anims[i][0] == "wrong":
			var k: float = anims[i][1] / 0.7
			col = col.lerp(RED, k)
			shake = 0.0 if _reduced() else sin(k * 30.0) * cs * 0.08 * k
		board.draw_rect(Rect2(at, Vector2(cs, cs)), col)
		_draw_digit(i, at + Vector2(cs * 0.53 + shake, cs * 0.54), cs, fs, font, ink)
	# thin lines inside a colour, thick ones round it: the shape shows without the colour too
	var thin := PackedVector2Array()
	var thick := PackedVector2Array()
	for i in n * n:
		var p := o + Vector2(i % n, i / n) * cs
		if i % n < n - 1:
			(thin if engine.area[i] == engine.area[i + 1] else thick).append_array([p + Vector2(cs, 0), p + Vector2(cs, cs)])
		if i / n < n - 1:
			(thin if engine.area[i] == engine.area[i + n] else thick).append_array([p + Vector2(0, cs), p + Vector2(cs, cs)])
	if not thin.is_empty():
		board.draw_multiline(thin, Color(ink, 0.16), 1.5)
	if not thick.is_empty():
		board.draw_multiline(thick, Color(NEON, 0.75) if dark else Color(INK, 0.8), 3.5)
	board.draw_rect(Rect2(o, Vector2(cs, cs) * n), NEON if dark else INK, false, 4.0)
	# the sum of each colour, in the corner of its first cell
	var ts := int(cs * 0.27)
	for a in n:
		var i: int = engine.groups[n * 2 + a][0]
		var at := o + Vector2(i % n, i / n) * cs
		var w := font.get_string_size(str(engine.sums[n * 2 + a]), HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x + 6.0
		if done[n * 2 + a]:
			_tick(at + Vector2(cs * 0.17, cs * 0.17), cs * 0.1, GREEN if dark else Color("1d8a49"))
			continue
		board.draw_rect(Rect2(at + Vector2(2, 2), Vector2(w, ts * 1.12)), Color("07060d") if dark else PAPER)
		board.draw_string(font, at + Vector2(5, 2 + ts * 0.94), str(engine.sums[n * 2 + a]), HORIZONTAL_ALIGNMENT_LEFT, -1, ts, ink)
	# row and column sums: big target, small "so far", a tick when the line is done
	var gap := o.x
	for k in n:
		_draw_sum(k, Vector2(gap * 0.5, o.y + (k + 0.5) * cs), cs, font, done[k])
		_draw_sum(n + k, Vector2(o.x + (k + 0.5) * cs, o.y * 0.5), cs, font, done[n + k])
	if glow_group >= 0:
		var a := 0.55 + 0.45 * sin(glow_left * 6.0)
		for i in engine.groups[glow_group]:
			board.draw_rect(Rect2(o + Vector2(i % n, i / n) * cs + Vector2(3, 3), Vector2(cs - 6, cs - 6)), Color(GREEN if dark else Color("1d8a49"), a), false, 5.0)

func _draw_digit(i: int, c: Vector2, cs: float, fs: int, font: Font, ink: Color) -> void:
	var m := engine.marks[i]
	var k := 1.0
	var kind := ""
	if anims.has(i):
		kind = anims[i][0]
		if kind != "wrong":
			k = 1.0 - clampf(anims[i][1] / ANIM, 0.0, 1.0)
	if m == DigitEngine.ERASED:
		if kind == "erase":   # rubbed out: it fades and leaves a few crumbs
			board.draw_string(font, c + Vector2(-cs / 2.0, fs * 0.36), str(engine.digits[i]), HORIZONTAL_ALIGNMENT_CENTER, cs, fs, Color(ink, 1.0 - k))
			for q in 6:
				var d := Vector2.from_angle(q * 1.05 + i) * cs * (0.15 + 0.3 * k)
				board.draw_rect(Rect2(c + d + Vector2(0, cs * 0.2 * k * k), Vector2(4, 4)), Color(ink, 0.7 * (1.0 - k)))
		return
	board.draw_string(font, c + Vector2(-cs / 2.0, fs * 0.36), str(engine.digits[i]), HORIZONTAL_ALIGNMENT_CENTER, cs, fs, ink)
	if m == DigitEngine.KEPT:
		var r := cs * 0.42 * (1.0 + 0.35 * (1.0 - k) if kind == "keep" else 1.0)
		board.draw_texture_rect(ring, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(NEON if skin == "voodoo" else ink, k))

func _draw_sum(g: int, c: Vector2, cs: float, font: Font, done: bool) -> void:
	if done:
		_tick(c, cs * 0.17, GREEN)
		return
	var acc := NEON if skin == "voodoo" else YELLOW
	var fs := int(cs * 0.42)
	board.draw_string(font, Vector2(c.x - cs / 2.0, c.y + fs * 0.42), str(engine.sums[g]), HORIZONTAL_ALIGNMENT_CENTER, cs, fs, acc)
	var so_far := engine.kept_sum(g)
	if so_far > 0:
		board.draw_string(font, Vector2(c.x - cs * 0.42, c.y - fs * 0.42), str(so_far), HORIZONTAL_ALIGNMENT_LEFT, -1, int(cs * 0.24), Color(1, 1, 1, 0.8))

func _tick(c: Vector2, r: float, col: Color) -> void:
	board.draw_multiline(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(-r * 0.25, r * 0.75), c + Vector2(-r * 0.25, r * 0.75), c + Vector2(r, -r * 0.8)]), col, maxf(3.0, r * 0.4))

func _draw_home_logo(c: Control) -> void:
	HomeKit.glow_text(c, c.size / 2.0, "7", int(c.size.y * 0.5), YELLOW)
	HomeKit.glow_circle(c, c.size / 2.0, c.size.y * 0.38, YELLOW, 4.0, 0.0)

# ---------- review (tools/shot.gd, hub.py boxes) ----------

func review_play() -> void:
	home.play_now(start_level.bind(12))
	for k in 14:
		var h := engine.hint()
		engine.mark(h.cell, h.keep)
	board.queue_redraw()

func review_big() -> void:
	home.play_now(start_level.bind(500))
	for k in 9:
		var h := engine.hint()
		engine.mark(h.cell, h.keep)
	engine.hearts = 2
	hearts_box.queue_redraw()

func review_first() -> void:
	home.play_now(start_level.bind(1))

func review_win() -> void:
	won = true
	engine.settle_rest()
	_show_end()

func review_lost() -> void:
	won = false
	engine.hearts = 0
	hearts_box.queue_redraw()
	_show_end()

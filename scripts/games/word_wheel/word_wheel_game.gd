extends Control

## Word Wheel: swipe across the letters on the wheel to spell words and fill the
## crossword. English or Spanish word sets, following the app language.
## Own design and word lists (2026-11-30).
## Landing menu style: Stickers ("stickers", docs/MENU_STYLES.md): playful letter tiles;
## the two games before used the cinema and the corner ghost.

const WwEngine = preload("res://scripts/games/word_wheel/word_wheel_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/word_wheel/menu_styles.gd")
const HomeKit = preload("res://scripts/games/word_wheel/home_kit.gd")
const Extras = preload("res://scripts/games/word_wheel/game_extras.gd")
const SoundLib = preload("res://scripts/games/word_wheel/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"key": "ui/click", "letter_right": "reward/coin_short", "letter_wrong": "ui/wrong", "pickup": "reward/coin_plingy", "tap": "ui/select", "win": "reward/accomplished"}
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/word_wheel/word_wheel_help.gd")
const SAVE_PATH := "user://word_wheel_save.json"
const PROGRESS_PATH := "user://word_wheel_progress.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded

var info = null
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var cloud: Node = null  # CloudSave: levels solved follow the account (STANDARDS §18)
var engine
var started := false
var progress := {"en": 0, "es": 0, "h": 0}   # h: levels solved with a 💡 (they open the next one, but stay off the board)
var skin := "classic"
var order: Array = []        # wheel order of the letters (indexes into engine.letters)
var chain: Array = []        # picked wheel positions while swiping
var finger := Vector2.ZERO
var swiping := false
var flash_word := ""
var flash_kind := ""
var flash_t := 0.0
var won_t := -1.0

var help_btn: Button
var grid: Control
var wheel: Control
var title_label: Label
var bonus_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/word_wheel/word_wheel_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = WwEngine.new()
	_read_progress()
	engine.load_level(_lang(), int(progress[_lang()]))
	_shuffle()
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("word_wheel", PROGRESS_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	_music("calm")

func _read_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		progress.en = int(d.get("en", 0))
		progress.es = int(d.get("es", 0))
		progress.h = int(d.get("h", 0))

## Which copy has more progress: levels solved in both languages.
func _progress_score(d: Dictionary) -> int:
	return int(d.get("en", 0)) + int(d.get("es", 0))

## The account copy replaced the local one (STANDARDS §18): take it; the level on screen stays.
func _on_cloud_progress() -> void:
	_read_progress()
	if not started:
		engine.load_level(_lang(), int(progress[_lang()]))
		_shuffle()
		if grid:
			_update()

static func _lang() -> String:
	return "es" if TranslationServer.get_locale().begins_with("es") else "en"

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	extras = Extras.new(HomeKit)
	add_child(extras)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	extras.bare([pause_btn])   # §19f: no boxes
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(mid)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 32)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(title_label)
	bonus_label = Label.new()
	bonus_label.add_theme_font_size_override("font_size", 20)
	bonus_label.add_theme_color_override("font_color", HomeKit.DIM)
	bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(bonus_label)
	var shuffle_btn := Button.new()
	shuffle_btn.text = "🔀"
	shuffle_btn.custom_minimum_size = Vector2(76, 64)
	shuffle_btn.pressed.connect(func(): _shuffle(); wheel.queue_redraw())
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_hint))
	bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)
	extras.bare([shuffle_btn])
	bar.add_child(shuffle_btn)
	grid = Control.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_stretch_ratio = 1.0
	grid.draw.connect(_draw_grid)
	grid.resized.connect(grid.queue_redraw)
	root.add_child(grid)
	wheel = Control.new()
	wheel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wheel.size_flags_stretch_ratio = 1.1
	wheel.mouse_filter = Control.MOUSE_FILTER_STOP
	wheel.draw.connect(_draw_wheel)
	wheel.gui_input.connect(_on_wheel_input)
	wheel.resized.connect(wheel.queue_redraw)
	root.add_child(wheel)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 24)
	root.add_child(pad)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next level"), "action": _next},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "stickers",
		"landing_style": MenuStyles,
		"title_colors": [Color("ffd23d"), Color("ff8a3d"), Color("ff5c8a")],
		"landing_colors": [Color("2a1240"), Color("4a2066")],
		"menu_color": Color("ffd23d"),
		"help": HELP,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "wheel", "play_color": Color("9b6bff"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Swipe the letters. Fill the crossword.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  " + tr("Play"), "action": _play}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"helps": [{"text": "💡 Reveal a letter", "how": "Shows one hidden letter in the crossword.", "action": _help_hint}],
		"board": "Levels solved",
		"board_note": "Levels solved without a hint, in English and Spanish together.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "word_wheel", "in_run": func(): return started and won_t < 0.0, "hide": [grid, wheel]})
	extras.tidy(end_dialog)
	home.track_help_button(help_btn, "💡")
	extras.split(grid, [wheel], 1.0)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- flow ----------

func _play() -> void:
	_start(int(progress[_lang()]))

func _restart() -> void:
	_start(engine.index)

func _next() -> void:
	_start(int(progress[_lang()]))

func _start(i: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.load_level(_lang(), i)
	_shuffle()
	_begin()

func _begin() -> void:
	started = true
	if info and info.has_method("level_start"):  # [Dec-2026 audit] STANDARDS §6b; Spanish levels keyed apart
		info.level_start(("es-" if _lang() == "es" else "") + str(engine.index + 1))
	won_t = -1.0
	chain.clear()
	end_dialog.visible = false
	_update()

func _shuffle() -> void:
	order = range(engine.letters.length())
	order.shuffle()

func _update() -> void:
	title_label.text = tr("Level %d") % (engine.index + 1)
	bonus_label.text = tr("Bonus words: %d / %d") % [engine.bonus_found.size(), engine.bonus.size()]
	grid.queue_redraw()
	wheel.queue_redraw()

func _help_hint() -> bool:
	if not started or won_t >= 0.0 or not engine.hint():
		return false
	_update()
	_check_done()
	return true

# ---------- wheel input ----------

func _wheel_geom() -> Dictionary:
	var s := wheel.size
	var r := minf(s.x, s.y) * 0.4
	return {"c": s / 2.0, "r": r, "lr": clampf(r * 0.28, 26.0, 52.0)}

func _letter_pos(k: int, g: Dictionary) -> Vector2:
	var n := order.size()
	var a := -PI / 2.0 + TAU * k / n
	return g.c + Vector2(cos(a), sin(a)) * g.r * 0.72

func _letter_at(p: Vector2, g: Dictionary) -> int:
	for k in order.size():
		if _letter_pos(k, g).distance_to(p) < g.lr * 1.1:
			return k
	return -1

func _on_wheel_input(event: InputEvent) -> void:
	if not started or won_t >= 0.0:
		return
	var g := _wheel_geom()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var k := _letter_at(event.position, g)
			if k >= 0:
				swiping = true
				chain = [k]
				finger = event.position
				_sfx("key")
		elif swiping:
			swiping = false
			_submit()
		wheel.queue_redraw()
	elif event is InputEventMouseMotion and swiping:
		finger = event.position
		var k2 := _letter_at(event.position, g)
		if k2 >= 0:
			if chain.size() >= 2 and chain[-2] == k2:
				chain.pop_back()   # sliding back undoes the last letter
			elif not chain.has(k2):
				chain.append(k2)
				_sfx("key")
		wheel.queue_redraw()

func _word() -> String:
	var s := ""
	for k in chain:
		s += engine.letters[order[k]]
	return s

func _submit() -> void:
	var word := _word()
	chain.clear()
	if word.length() < 3:
		return
	var r: String = engine.try_word(word)
	flash_word = word
	flash_kind = r
	flash_t = 1.0
	match r:
		"found":
			_sfx("letter_right")
			if info:
				info.add("Words found")
		"bonus":
			_sfx("pickup")
			if info:
				info.add("Bonus words")
		"again":
			_sfx("tap")
		_:
			_sfx("letter_wrong")
	_update()
	_check_done()

func _check_done() -> void:
	if not engine.done() or won_t >= 0.0:
		return
	won_t = 0.0
	started = false
	SaveUtil.delete(SAVE_PATH)
	var l := _lang()
	var helped: bool = not engine.revealed.is_empty()   # kept with the saved level
	if engine.index >= int(progress[l]):
		if helped:
			progress.h += 1
		progress[l] = mini(engine.index + 1, WwEngine.count(l) - 1)
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(int(progress[l]), WwEngine.count(l))
	if info and helped:   # one rule for everybody: a level with a 💡 sets no records
		pass
	elif info:
		info.result("win")
		info.add("Games played")
		info.high("Levels solved", maxi(0, int(progress.en) + int(progress.es) - int(progress.h)))
	else:
		_sfx("win")
	end_dialog.get_meta("message_label").text = tr("Level %d complete!") % (engine.index + 1) + "\n" + tr("Bonus words: %d / %d") % [engine.bonus_found.size(), engine.bonus.size()] + ("\n" + tr("Solved with a hint: no records.") if helped else "")
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

func _process(delta: float) -> void:
	if flash_t > 0.0:
		flash_t = maxf(0.0, flash_t - delta)
		wheel.queue_redraw()
	if won_t >= 0.0 and won_t < 2.0:
		won_t += delta
		grid.queue_redraw()

# ---------- drawing ----------

func _colors() -> Dictionary:
	if skin == "voodoo":
		return {"tile": Color("4a2f7a"), "found": Color("39ff88"), "text": Color("0b0712"), "empty_text": Color.WHITE, "wheel": Color("2a1040"), "pick": Color("b04dff")}
	return {"tile": Color("f4efe6"), "found": Color("4caf50"), "text": Color.WHITE, "empty_text": Color("2a2a30"), "wheel": Color("e9e2d3"), "pick": Color("e8931a")}

func _draw_grid() -> void:
	if engine.cells.is_empty():
		return
	var col := _colors()
	var s := grid.size
	var t := minf((s.x - 24.0) / engine.w, (s.y - 12.0) / engine.h)
	t = minf(t, 72.0)
	var o := (s - Vector2(engine.w, engine.h) * t) / 2.0
	var font := ThemeDB.fallback_font
	for c in engine.cells:
		var r := Rect2(o + Vector2(c) * t, Vector2(t, t)).grow(-3)
		var shown: bool = engine.shown(c)
		field_rect(r, col.found if shown else col.tile)
		if shown:
			grid.draw_string(font, r.position + Vector2(0, r.size.y * 0.72), str(engine.cells[c]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(r.size.y * 0.6), col.text)

func field_rect(r: Rect2, c: Color) -> void:
	grid.draw_rect(r, c)
	grid.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 4), Vector2(r.size.x, 4)), c.darkened(0.2))

func _draw_wheel() -> void:
	if engine.letters == "":
		return
	var col := _colors()
	var g := _wheel_geom()
	var font := ThemeDB.fallback_font
	wheel.draw_circle(g.c, g.r, col.wheel)
	# The swipe line.
	if chain.size() > 0:
		var pts := PackedVector2Array()
		for k in chain:
			pts.append(_letter_pos(k, g))
		if swiping:
			pts.append(finger)
		if pts.size() > 1:
			wheel.draw_polyline(pts, col.pick, 10.0, true)
	for k in order.size():
		var p := _letter_pos(k, g)
		var picked := chain.has(k)
		if picked:
			wheel.draw_circle(p, g.lr, col.pick)
		wheel.draw_string(font, p + Vector2(-g.lr, g.lr * 0.42), engine.letters[order[k]], HORIZONTAL_ALIGNMENT_CENTER, g.lr * 2.0, int(g.lr * 1.2), Color.WHITE if picked or skin == "voodoo" else Color("2a2a30"))
	# The word being spelt, or the last result.
	var txt := _word() if swiping else ""
	var tc := Color.WHITE
	if not swiping and flash_t > 0.0:
		txt = flash_word
		tc = {"found": Color("4caf50"), "bonus": Color("ffd23d"), "again": Color(0.7, 0.7, 0.75), "no": Color("e8333f")}.get(flash_kind, Color.WHITE)
		tc.a = flash_t
		if flash_kind == "bonus":
			txt += "  ★ " + tr("Bonus!")
	if txt != "":
		wheel.draw_string(font, Vector2(0, g.c.y - g.r - 12), txt, HORIZONTAL_ALIGNMENT_CENTER, wheel.size.x, 34, tc)

func _draw_home_logo(c: Control) -> void:
	var o := c.size / 2.0
	var r := minf(c.size.x, c.size.y) * 0.38
	c.draw_circle(o, r, Color(1, 1, 1, 0.12))
	var ls := ["W", "O", "R", "D"]
	for i in 4:
		var a := -PI / 2.0 + TAU * i / 4.0
		var p := o + Vector2(cos(a), sin(a)) * r * 0.65
		c.draw_circle(p, r * 0.26, Color("ffd23d") if i < 3 else Color(1, 1, 1, 0.0))
		c.draw_string(ThemeDB.fallback_font, p + Vector2(-r * 0.3, r * 0.12), ls[i], HORIZONTAL_ALIGNMENT_CENTER, r * 0.6, int(r * 0.32), Color("2a2a30") if i < 3 else Color.WHITE)

# ---------- pause / save ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or won_t >= 0.0:
		return
	SaveUtil.write(SAVE_PATH, engine.to_dict())

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if not d is Dictionary else tr("Level %d") % (int(d.get("index", 0)) + 1)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or str(d.get("lang", "")) != _lang():
		_play()
		return
	engine.from_dict(d)
	_shuffle()
	_begin()

func _set_skin(name_: String) -> void:
	extras.set_dark(name_ == "voodoo")
	skin = name_
	if grid:
		grid.queue_redraw()
		wheel.queue_redraw()

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	if LIB_SOUNDS.has(n):
		SoundLib.play(self, LIB_SOUNDS[n], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_play)

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_play()
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for e in engine.words:
		engine.found[e[0]] = true
	_update()
	_check_done()

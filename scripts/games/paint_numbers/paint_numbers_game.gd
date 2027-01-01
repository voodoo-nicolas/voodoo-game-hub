extends Control

## Paint by Numbers: pick a number, paint its cells, reveal the picture.
## Own pictures (paint_numbers_pictures.gd). Own design 2026-11-30.
## Landing menu style: S3 Rail List ("rail", docs/MENU_STYLES.md): a calm list for a
## calm game; the two games before used the monument and the bento grid.

const PnEngine = preload("res://scripts/games/paint_numbers/paint_numbers_engine.gd")
const Pics = preload("res://scripts/games/paint_numbers/paint_numbers_pictures.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/paint_numbers/sound_lib.gd")
# Recorded sounds from the shared library (2026-12-16 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"place": "impact/soft_medium", "invalid": "ui/wrong"}
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [2026-12-16 audit] STANDARDS §18; APK-side, load() guarded
const MenuStyles = preload("res://scripts/games/paint_numbers/menu_styles.gd")
const HomeKit = preload("res://scripts/games/paint_numbers/home_kit.gd")
const Extras = preload("res://scripts/games/paint_numbers/game_extras.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/paint_numbers/paint_numbers_help.gd")
const SAVE_PATH := "user://paint_numbers_save.json"
const PROGRESS_PATH := "user://paint_numbers_progress.json"

var info = null
var cloud: Node = null
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var started := false
var current := 1
var painting := false
var progress := {"done": {}}   # picture index -> stars
var skin := "classic"
var won_t := -1.0
var zoom := 1.0
var pan := Vector2.ZERO
var press_pos := Vector2.ZERO
var pressing := false
var moved := false
var touches := {}
var pinch_d := 0.0
var thumbs := {}

var field: Control
var title_label: Label
var palette_box: HFlowContainer
var palette_scroll: ScrollContainer
var pal_margin: MarginContainer
var help_btn: Button
var helped := false   # the 🪣 was used in this picture: it earns no stars and sets no records, for anybody
var end_dialog: Control
var gallery: Control

func _ready() -> void:
	preload("res://scripts/games/paint_numbers/paint_numbers_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = PnEngine.new()
	_load_progress()
	engine.load_picture(_next_picture())
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("paint_numbers", PROGRESS_PATH, _progress_score, _load_progress)
		add_child(cloud)
	_music("calm")

## Pictures painted (index -> stars). Also the cloud's "copy replaced" callback (STANDARDS §18).
func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary and d.get("done") is Dictionary:
		progress.done = d.done

## Cloud vs device: the copy with more pictures painted wins, then more stars.
func _progress_score(d: Dictionary) -> int:
	var done = d.get("done", {})
	if not done is Dictionary:
		return 0
	var stars := 0
	for k in done:
		stars += int(done[k])
	return done.size() * 1000 + stars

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
	root.add_theme_constant_override("separation", 8)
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
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title_label)
	help_btn = Button.new()   # the help in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_fill))
	extras.bare([help_btn], HomeKit.GOLD)
	bar.add_child(help_btn)
	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	root.add_child(field)
	var zb := VBoxContainer.new()
	zb.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	zb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	field.add_child(zb)
	for z in [["+", 1.4], ["−", 1.0 / 1.4], ["⤢", 0.0]]:
		var zbtn := Button.new()
		zbtn.text = z[0]
		zbtn.custom_minimum_size = Vector2(60, 60)
		zbtn.focus_mode = Control.FOCUS_NONE
		zbtn.pressed.connect(_zoom_by.bind(float(z[1])))
		extras.bare([zbtn])
		zbtn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))   # it lies over the pale squares
		zbtn.add_theme_constant_override("outline_size", 10)
		zb.add_child(zbtn)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 12)
	pm.add_theme_constant_override("margin_right", 12)
	pm.add_theme_constant_override("margin_bottom", 28)
	root.add_child(pm)
	pal_margin = pm
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 92)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pm.add_child(scroll)
	palette_scroll = scroll
	palette_box = HFlowContainer.new()   # one row that scrolls on a phone, rows beside the picture in a wide window
	palette_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_box.set_meta("game_pieces", true)
	palette_box.add_theme_constant_override("h_separation", 8)
	palette_box.add_theme_constant_override("v_separation", 8)
	scroll.add_child(palette_box)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next picture"), "action": _play_next},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	_build_gallery()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "rail",
		"landing_style": MenuStyles,
		"title_colors": [Color("ff6fb5"), Color("ffd23d"), Color("3dc8ff")],
		"landing_colors": [Color("10141e"), Color("1e2638")],
		"menu_color": Color("ff6fb5"),
		"help": HELP,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "palette", "play_color": Color("ff5fa8"),  # STANDARDS §9.8a
		"accent": Color("ff6fb5"),
		"subtitle": "Pick a number, paint its squares, watch the picture appear.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Next picture"), "action": _play_next},
			{"text": "🖼  " + tr("Gallery"), "sub": "Pick any picture", "action": _open_gallery},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"helps": [{"text": "🪣 Fill this colour", "how": "Paints every square of the number you have picked. That picture then earns no stars and sets no records.", "action": _help_fill}],
		"board": "Pictures painted",
		"board_note": "Pictures painted without the 🪣.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "paint_numbers", "in_run": func(): return started and won_t < 0.0, "hide": [field, palette_scroll]})
	extras.tidy(end_dialog)
	extras.split(field, [pal_margin], 0.62)
	home.track_help_button(help_btn, "🪣")
	extras.fitted.connect(_on_fit)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

func _build_gallery() -> void:
	gallery = ColorRect.new()
	(gallery as ColorRect).color = Color(0.04, 0.05, 0.08, 0.97)
	gallery.set_anchors_preset(Control.PRESET_FULL_RECT)
	gallery.visible = false
	add_child(gallery)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 12)
	gallery.add_child(v)
	var head := MarginContainer.new()
	head.add_theme_constant_override("margin_top", 24)
	head.add_theme_constant_override("margin_left", 16)
	v.add_child(head)
	var hb := HBoxContainer.new()
	head.add_child(hb)
	var home_btn := Button.new()
	home_btn.text = "🏠"
	home_btn.custom_minimum_size = Vector2(76, 64)
	home_btn.pressed.connect(_close_gallery)
	extras.bare([home_btn])
	hb.add_child(home_btn)
	var t := Label.new()
	t.text = tr("Gallery")
	t.add_theme_font_size_override("font_size", 34)
	hb.add_child(t)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.set_meta("grid", true)
	sc.add_child(grid)
	gallery.set_meta("grid", grid)

func _open_gallery() -> void:
	move_child(gallery, get_child_count() - 1)   # above the Landing kit
	var grid: GridContainer = gallery.get_meta("grid")
	grid.columns = maxi(3, int((size.x - 20.0) / 215.0))
	for c in grid.get_children():
		c.queue_free()
	# Three pictures always fit side by side: 200 wide, less on a narrow phone (the third was cut off).
	var cell := minf(200.0, (size.x - 60.0) / grid.columns - 10.0)
	for i in Pics.count():
		var b := Button.new()
		b.custom_minimum_size = Vector2(cell, cell * 1.3)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		HomeKit.bare_button(b, HomeKit.BUTTON)   # §19f: the pictures, no grid of boxes
		b.pressed.connect(_pick.bind(i))
		var thumb := Control.new()
		thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.draw.connect(_draw_thumb.bind(thumb, i))
		b.add_child(thumb)
		grid.add_child(b)
	gallery.visible = true

func _close_gallery() -> void:
	gallery.visible = false
	home.go_home()

func _pick(i: int) -> void:
	gallery.visible = false
	_start(i)

func _thumb_tex(i: int, done: bool) -> ImageTexture:
	var key := "%d_%d" % [i, 1 if done else 0]
	if thumbs.has(key):
		return thumbs[key]
	var e := PnEngine.new()
	e.load_picture(i)
	var img := Image.create(e.w, e.h, false, Image.FORMAT_RGB8)
	for y in e.h:
		for x in e.w:
			var col: Color = e.colors[e.number_at(x, y) - 1]
			if not done:
				var g := col.get_luminance()
				col = Color(g, g, g).lerp(Color(0.5, 0.5, 0.55), 0.6)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	thumbs[key] = tex
	return tex

func _draw_thumb(c: Control, i: int) -> void:
	var rows: Array = Pics.PICTURES[i].rows
	var pw: int = str(rows[0]).length()
	var ph: int = rows.size()
	var done: bool = progress.done.has(str(i))
	var cell := minf((c.size.x - 20) / pw, (c.size.y - 64) / ph)
	var o := Vector2((c.size.x - cell * pw) / 2.0, 10)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.draw_texture_rect(_thumb_tex(i, done), Rect2(o, Vector2(pw, ph) * cell), false)
	var label := tr(Pics.PICTURES[i].name) + ("  " + "★".repeat(int(progress.done[str(i)])) if done else "")
	c.draw_string(ThemeDB.fallback_font, Vector2(0, c.size.y - 32), label, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 20, Color.WHITE)
	c.draw_string(ThemeDB.fallback_font, Vector2(0, c.size.y - 10), tr(Pics.TIER_NAMES[Pics.tier(i)]), HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 16, Color(1.0, 0.85, 0.4))

# ---------- flow ----------

func _next_picture() -> int:
	for i in Pics.count():
		if not progress.done.has(str(i)):
			return i
	return 0

func _play_next() -> void:
	_start(_next_picture())

func _restart() -> void:
	_start(engine.index)

func _start(i: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.load_picture(i)
	_begin()

func _begin() -> void:
	started = true
	helped = false
	painting = false
	pressing = false
	zoom = 1.0
	pan = Vector2.ZERO
	touches.clear()
	won_t = -1.0
	end_dialog.visible = false
	current = 2 if engine.colors.size() > 1 else 1
	_build_palette()
	_update()

func _build_palette() -> void:
	for c in palette_box.get_children():
		c.queue_free()
	for n in range(1, engine.colors.size() + 1):
		var b := Button.new()
		b.custom_minimum_size = Vector2(84, 84)
		b.toggle_mode = true
		b.button_pressed = n == current
		b.set_meta("n", n)
		b.pressed.connect(_choose.bind(n))
		var sw := Control.new()
		sw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sw.draw.connect(_draw_swatch.bind(sw, n))
		b.add_child(sw)
		HomeKit.bare_button(b, HomeKit.BUTTON)
		palette_box.add_child(b)
	_fit_palette()

func _draw_swatch(c: Control, n: int) -> void:
	var col: Color = engine.colors[n - 1]
	var r := Rect2(Vector2(8, 8), c.size - Vector2(16, 16))
	c.draw_rect(r, col)
	var left: int = engine.left_of(n)
	var txt := "✓" if left == 0 else str(n)
	var fc := Color.BLACK if col.get_luminance() > 0.55 else Color.WHITE
	c.draw_string(ThemeDB.fallback_font, Vector2(0, c.size.y * 0.62), txt, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 28, fc)
	if n == current:
		c.draw_rect(r.grow(4), Color.WHITE, false, 3.0)

func _choose(n: int) -> void:
	current = n
	for b in palette_box.get_children():
		b.button_pressed = int(b.get_meta("n")) == n
		b.get_child(0).queue_redraw()
	field.queue_redraw()

func _update() -> void:
	title_label.text = tr(engine.name()) + "  " + "%d%%" % int(engine.progress() * 100.0)
	for b in palette_box.get_children():
		if b.get_child_count() > 0:
			b.get_child(0).queue_redraw()
	field.queue_redraw()

func _fit_cell() -> float:
	var s := field.size
	return minf((s.x - 24.0) / engine.w, (s.y - 24.0) / engine.h)

func _max_zoom() -> float:
	return maxf(1.0, 56.0 / maxf(1.0, _fit_cell()))

func _clamp_pan() -> void:
	var s := field.size
	var span := Vector2(engine.w, engine.h) * _fit_cell() * zoom
	for a in 2:
		var slack := maxf(0.0, (span[a] - s[a]) / 2.0 + 12.0)
		pan[a] = clampf(pan[a], -slack, slack)

func _geom() -> Dictionary:
	var s := field.size
	var cell := _fit_cell() * zoom
	return {"cell": cell, "o": (s - Vector2(engine.w, engine.h) * cell) / 2.0 + pan}

func _zoom_at(factor: float, at: Vector2) -> void:
	var before := _geom()
	var world: Vector2 = (at - before.o) / before.cell
	zoom = clampf(zoom * factor, 1.0, _max_zoom())
	var cell := _fit_cell() * zoom
	var o0 := (field.size - Vector2(engine.w, engine.h) * cell) / 2.0
	pan = at - world * cell - o0
	if zoom <= 1.001:
		pan = Vector2.ZERO
	_clamp_pan()
	field.queue_redraw()

func _zoom_by(factor: float) -> void:
	if engine.w == 0:
		return
	if factor == 0.0:
		zoom = 1.0
		pan = Vector2.ZERO
		field.queue_redraw()
		return
	_zoom_at(factor, field.size / 2.0)

func _on_field_input(event: InputEvent) -> void:
	if not started or won_t >= 0.0:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
		pinch_d = 0.0
		if touches.size() >= 2:
			moved = true
		return
	if event is InputEventScreenDrag:
		touches[event.index] = event.position
		if touches.size() == 2:
			var pts: Array = touches.values()
			var d: float = (pts[0] - pts[1]).length()
			if pinch_d > 0.0 and d > 0.0:
				_zoom_at(d / pinch_d, (pts[0] + pts[1]) / 2.0)
			pinch_d = d
			moved = true
		return
	if event is InputEventMagnifyGesture:
		_zoom_at(event.factor, event.position)
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_at(1.25, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_at(1.0 / 1.25, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressing = true
				moved = touches.size() >= 2
				press_pos = event.position
			elif pressing:
				pressing = false
				# A tap paints; a drag pans (when zoomed in) or does nothing.
				if not moved and touches.size() < 2:
					_paint_at(event.position)
	elif event is InputEventMouseMotion and pressing:
		# The release can land outside the field (e.g. on the end dialog): trust the real button state.
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			pressing = false
			return
		if not moved and event.position.distance_to(press_pos) > 12.0:
			moved = true
		if moved and zoom > 1.001 and touches.size() < 2:
			pan += event.relative
			_clamp_pan()
			field.queue_redraw()

func _paint_at(p: Vector2) -> void:
	var g := _geom()
	var c: Vector2 = (p - g.o) / g.cell
	var cx := int(floor(c.x))
	var cy := int(floor(c.y))
	var res := ""
	# Right colour: the whole connected patch of that colour fills at once.
	if engine.flood(cx, cy, current) > 0:
		res = "ok"
	else:
		res = engine.paint(cx, cy, current)
	if res == "ok":
		_sfx("place")
	elif res == "wrong":
		_sfx("invalid")
	if res != "":
		_update()
		_check_done()

## Kit help action: true = it helped (one help is spent), false = nothing to fill.
func _help_fill() -> bool:
	if not started or engine.left_of(current) == 0:
		return false
	helped = true
	engine.fill_all(current)
	_update()
	_check_done()
	return true

func _check_done() -> void:
	if not engine.done() or won_t >= 0.0:
		return
	won_t = 0.0
	started = false
	SaveUtil.delete(SAVE_PATH)
	var st: int = 0 if helped else engine.stars()
	progress.done[str(engine.index)] = maxi(st, int(progress.done.get(str(engine.index), 0)))
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(progress.done.size(), Pics.count())
	if helped:   # one rule for everybody: painted, but no stars and no records
		_sfx("win")
	elif info:
		info.result("win")
		info.add("Games played")
		info.add("Pictures painted")
		if engine.mistakes == 0:
			info.add("Perfect pictures")
		info.high("Gallery complete", progress.done.values().filter(func(v): return int(v) > 0).size())
	else:
		_sfx("win")
	end_dialog.get_meta("message_label").text = tr(engine.name()) + "\n" + "★".repeat(st) + "☆".repeat(3 - st) + "\n" + tr("Mistakes: %d") % engine.mistakes + ("\n" + tr("Painted with 🪣: no stars and no records.") if helped else "")
	var t := create_tween()
	t.tween_interval(1.2)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

func _process(delta: float) -> void:
	if won_t >= 0.0 and won_t < 2.0:
		won_t += delta
		field.queue_redraw()

# ---------- drawing ----------

func _draw_field() -> void:
	if engine.w == 0:
		return
	var g := _geom()
	var cell: float = g.cell
	var o: Vector2 = g.o
	var font := ThemeDB.fallback_font
	var fs := int(clampf(cell * 0.5, 9.0, 26.0))
	var done := won_t >= 0.0
	field.draw_rect(Rect2(o - Vector2(6, 6), Vector2(engine.w, engine.h) * cell + Vector2(12, 12)), Color(0.12, 0.12, 0.16))
	var x0 := maxi(0, int(floor(-o.x / cell)))
	var x1 := mini(engine.w - 1, int(floor((field.size.x - o.x) / cell)))
	var y0 := maxi(0, int(floor(-o.y / cell)))
	var y1 := mini(engine.h - 1, int(floor((field.size.y - o.y) / cell)))
	var numbers: bool = cell >= 13.0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var r := Rect2(o + Vector2(x, y) * cell, Vector2(cell, cell))
			var n: int = engine.number_at(x, y)
			var f: int = engine.filled[y * engine.w + x]
			if f == n or done:
				field.draw_rect(r, engine.colors[n - 1])
			elif f != 0:
				field.draw_rect(r, Color(engine.colors[f - 1], 0.45))
				if numbers:
					field.draw_line(r.position + Vector2(4, 4), r.end - Vector2(4, 4), Color(0.85, 0.1, 0.1), 2.0)
			else:
				var hl := n == current
				field.draw_rect(r, Color(0.92, 0.92, 0.95) if not hl else Color(0.78, 0.86, 1.0))
				if numbers:
					field.draw_string(font, r.position + Vector2(0, cell * 0.5 + fs * 0.35), str(n), HORIZONTAL_ALIGNMENT_CENTER, cell, fs, Color(0.35, 0.35, 0.4))
	if not done and cell >= 6.0:
		var lines := PackedVector2Array()
		for x in range(x0, x1 + 2):
			lines.append_array([o + Vector2(x * cell, y0 * cell), o + Vector2(x * cell, (y1 + 1) * cell)])
		for y in range(y0, y1 + 2):
			lines.append_array([o + Vector2(x0 * cell, y * cell), o + Vector2((x1 + 1) * cell, y * cell)])
		field.draw_multiline(lines, Color(0.6, 0.6, 0.66, 0.6), 1.0)

func _draw_home_logo(c: Control) -> void:
	var s := minf(c.size.x, c.size.y) / 6.0
	var o := c.size / 2.0 - Vector2(2, 2) * s
	var cols := [Color("ff6fb5"), Color("ffd23d"), Color("3dc8ff"), Color("3ddc84")]
	for y in 4:
		for x in 4:
			var r := Rect2(o + Vector2(x, y) * s, Vector2(s, s)).grow(-2)
			if (x + y) % 3 == 0:
				c.draw_rect(r, Color(0.9, 0.9, 0.95))
				c.draw_string(ThemeDB.fallback_font, r.position + Vector2(0, s * 0.65), str((x * 3 + y) % 4 + 1), HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.5), Color(0.3, 0.3, 0.35))
			else:
				c.draw_rect(r, cols[(x * 3 + y) % 4])

# ---------- pause / save ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or won_t >= 0.0:
		return
	var d: Dictionary = engine.to_dict()
	d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	return tr(str(Pics.PICTURES[clampi(int(d.get("index", 0)), 0, Pics.count() - 1)].name))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		_play_next()
		return
	engine.from_dict(d)
	_begin()
	helped = bool(d.get("helped", false))

## The pictures keep their own colours in both skins (they are the point of the game).
func _set_skin(name_: String) -> void:
	extras.set_dark(name_ == "voodoo")
	skin = name_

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

## Sizes for this window (game_extras.gd).
func _on_fit(_wide: bool, low: bool) -> void:
	pal_margin.add_theme_constant_override("margin_bottom", 8 if low else 28)
	_fit_palette()
	field.queue_redraw()

func _fit_palette() -> void:
	var n: int = engine.colors.size()
	if extras.is_wide:
		palette_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		palette_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		palette_box.custom_minimum_size.x = 0.0
		var per := maxi(1, int((extras.side_width() - 24.0) / 92.0))
		palette_scroll.custom_minimum_size.y = minf(ceilf(n / float(per)) * 92.0, size.y - 130.0)
	else:
		palette_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		palette_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		palette_box.custom_minimum_size.x = n * 92.0
		palette_scroll.custom_minimum_size.y = 92.0

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_start.bind(3))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_start(0)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for n in range(1, engine.colors.size() + 1):
		engine.fill_all(n)
	_update()
	_check_done()

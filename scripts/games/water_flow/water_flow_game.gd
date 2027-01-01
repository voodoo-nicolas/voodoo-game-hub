extends Control

## Water Flow: draw lines to lead the water from the tap into the glass.
## Own levels and rules (2026-11-30).
## Landing menu style: S7 Diegetic Cinema ("cinema", docs/MENU_STYLES.md): a calm
## scene behind the menu; the two games before used the rail list and the slabs.

const WfEngine = preload("res://scripts/games/water_flow/water_flow_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/water_flow/menu_styles.gd")  # old Landing styles, unused since the carousel menus
const Carousel = preload("res://scripts/games/water_flow/water_flow_carousel.gd")  # the menus (stock tier, MENU_MAP.md)
const HomeKit = preload("res://scripts/games/water_flow/home_kit.gd")
const Extras = preload("res://scripts/games/water_flow/game_extras.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SoundLib = preload("res://scripts/games/water_flow/sound_lib.gd")  # shared sound library (media/common/sfx)
const HELP := preload("res://scripts/games/water_flow/water_flow_help.gd")
const PROGRESS_PATH := "user://water_flow_progress.json"
const SAVE_PATH := "user://water_flow_save.json"
const MIN_STEP := 16.0      # world units between stored points of a drawn line
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [2026-12-01] STANDARDS §18; APK-side, load() guarded
## Water look (2026-12-01, owner: "flowing, not drops"): every drop is a soft blob added into
## an offscreen viewport; this shader keeps where the blobs overlap enough, so the drops melt
## into one liquid with a light rim, a bright surface line and a slow shimmer.
const LIQUID_SHADER := """
shader_type canvas_item;
uniform vec4 deep : source_color;
uniform vec4 light : source_color;
uniform vec4 rim : source_color;
uniform vec4 deep2 : source_color;
uniform vec4 light2 : source_color;
void fragment() {
	vec4 tx = texture(TEXTURE, UV);
	float a = tx.r + tx.g;   // red = water blobs, green = juice blobs (2026-12-04)
	float j = tx.g / max(a, 0.001);
	float m = smoothstep(0.34, 0.44, a);
	if (m <= 0.0) { discard; }
	float core = smoothstep(0.44, 1.0, a);
	vec3 c = mix(mix(light.rgb, light2.rgb, j), mix(deep.rgb, deep2.rgb, j), core);
	float edge = 1.0 - smoothstep(0.44, 0.62, a);
	c = mix(c, rim.rgb, edge * 0.75);
	vec4 tu = texture(TEXTURE, UV - vec2(0.0, 6.0 * TEXTURE_PIXEL_SIZE.y));
	float up = tu.r + tu.g;
	c = mix(c, vec3(1.0), (1.0 - smoothstep(0.30, 0.44, up)) * 0.55);
	float sh = sin(UV.y * 140.0 - TIME * 5.0 + sin(UV.x * 35.0 + TIME) * 1.5);
	c += vec3(0.05) * smoothstep(0.85, 1.0, sh) * core;
	COLOR = vec4(c, m * mix(0.80, 0.93, core));
}
"""

## The liquids' colours on taps and glass bands: water, orange juice.
const LIQUID_TAGS := [Color("2f8fff"), Color("ff9a1f")]

var info = null
var helped := false   # a 💡 was used in this one: it sets no records, for anybody
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var started := false
var progress := {"level": 0, "stars": {}}
var drawing := false
var _ink_warned := false
var cur_line := PackedVector2Array()
var skin := "classic"
var ended := false

var field: Control
var title_label: Label
var ink_bar: ProgressBar
var pour_btn: Button
var help_btn: Button
var tool_box: MarginContainer
var end_dialog: Control
var cloud: Node = null
var water_vp: SubViewport
var water_blobs: Node2D
var water_rect: TextureRect
var water_mat: ShaderMaterial
var front: Control           # glass front, fill line: drawn over the water
var fx: Control              # drip, splashes and the win burst: drawn over everything on the board
var parts: Array = []        # fx particles: [pos, vel, life, life_max, colour, radius] (world units)
var drip_t := 0.0
var _tile_lines := PackedVector2Array()
var star_t := -1.0          # win stars animation clock (-1 = off)
var star_n := 0
var _star_snd := 0
var _splash_cd := 0.0
var _full_played := false
var _cue_path := PackedVector2Array()
var logo_ctl: Control        # the Landing hero, redrawn every frame while shown

func _ready() -> void:
	preload("res://scripts/games/water_flow/water_flow_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = WfEngine.new()
	_load_progress()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("water_flow", PROGRESS_PATH, _progress_score, _load_progress)
		add_child(cloud)
	engine.load_level(int(progress.level))
	_build_ui()
	_music("calm")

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
	bar.add_theme_constant_override("separation", 10)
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
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(title_label)
	ink_bar = ProgressBar.new()
	ink_bar.custom_minimum_size = Vector2(0, 16)
	ink_bar.show_percentage = false
	ink_bar.max_value = 1.0
	var ink_bg := StyleBoxFlat.new()
	ink_bg.bg_color = Color(0, 0, 0, 0.45)
	ink_bg.set_corner_radius_all(8)
	ink_bar.add_theme_stylebox_override("background", ink_bg)
	_ink_fill(Color("e8f4ff"))
	mid.add_child(ink_bar)
	help_btn = Button.new()   # the help in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_guide))
	extras.bare([help_btn], HomeKit.GOLD)
	bar.add_child(help_btn)
	var undo_btn := Button.new()
	undo_btn.text = "↶"
	undo_btn.custom_minimum_size = Vector2(76, 64)
	undo_btn.pressed.connect(_undo)
	extras.bare([undo_btn])
	bar.add_child(undo_btn)
	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	root.add_child(field)
	_build_water()
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 16)
	bm.add_theme_constant_override("margin_right", 16)
	bm.add_theme_constant_override("margin_bottom", 28)
	root.add_child(bm)
	tool_box = bm
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bm.add_child(row)
	var clear_btn := Button.new()
	clear_btn.text = "🧽 " + tr("Clear")
	clear_btn.custom_minimum_size = Vector2(0, 76)
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(_clear)
	extras.bare([clear_btn])   # only Pour keeps a box
	row.add_child(clear_btn)
	pour_btn = Button.new()
	pour_btn.text = "💧 " + tr("Pour")
	pour_btn.custom_minimum_size = Vector2(0, 76)
	pour_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pour_btn.pressed.connect(_pour)
	row.add_child(pour_btn)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next level"), "action": _next},
		{"text": tr("Try again"), "action": _retry},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	# §19f: nothing to pour under the result; unseen, so nothing jumps.
	end_dialog.visibility_changed.connect(func(): pour_btn.modulate.a = 0.0 if end_dialog.visible else 1.0)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"no_rotate": true,  # portrait-locked
		# "landing": "cinema",  # old Landing (S7 Diegetic Cinema), before the carousel menus
		# "landing_style": MenuStyles,
		"title_colors": [Color("3dc8ff"), Color("6cf6ff"), Color("ffffff")],
		"landing_colors": [Color("06141e"), Color("0c2a3a")],
		"menu_color": Color("3dc8ff"),
		"help": HELP,
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "pipe", "play_color": Color("3cb4ff"),  # STANDARDS §9.8a
		"accent": Color("3dc8ff"),
		"subtitle": "Draw the way. Pour. Fill the glass.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  " + tr("Play"), "action": _play}],
		# "more": [["🗺 Levels", Color("6cf6ff"), _show_levels]],  # now the LEVELS slide of the carousel
		"landing_stars": 40,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _retry,
		"helps": [{"text": "💡 Show a line", "how": "Draws a faint guide from the tap toward the glass that you can trace. That level then wins no stars and sets no records.", "action": _help_guide}],
		"board": "Levels solved",
		"board_note": "Levels solved without a hint.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "water_flow", "in_run": func(): return started, "hide": [field]})
	extras.tidy(end_dialog)
	extras.split(field, [tool_box], 0.55)
	home.track_help_button(help_btn, "💡")
	extras.fitted.connect(func(_w, low): tool_box.add_theme_constant_override("margin_bottom", 8 if low else 28))
	if info:
		add_child(info)
	# var drawer := SettingsDrawer.new()  # retired floating drawer (STANDARDS): Options is on the Landing
	# drawer.set("default_frac", 0.05)
	# add_child(drawer)
	call_deferred("_drop_info_tab")

func level_count() -> int:
	return WfEngine.LEVELS.size()

func _drop_info_tab() -> void:
	if info and "tab_button" in info and is_instance_valid(info.tab_button):
		info.tab_button.queue_free()
	elif info and not is_queued_for_deletion():
		call_deferred("_drop_info_tab_late")

func _drop_info_tab_late() -> void:
	if info and "tab_button" in info and is_instance_valid(info.tab_button):
		info.tab_button.queue_free()

# ---------- flow ----------

var guide := PackedVector2Array()

func _play() -> void:
	_start(int(progress.level))

func _start(i: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.load_level(i)
	started = true
	ended = false
	guide = PackedVector2Array()
	helped = false
	star_t = -1.0
	_cue_path = PackedVector2Array()
	_full_played = false
	end_dialog.visible = false
	if info and info.has_method("level_start"):  # [2026-12-12] STANDARDS §6b: fails per level decide the win show
		info.level_start(i)
	_update()

func _retry() -> void:
	var keep: bool = helped and not engine.won   # the line you were shown stays until the glass is full
	_start(engine.level)
	if keep:
		helped = true
		guide = _find_guide()
		_update()

func _next() -> void:
	_start(mini(engine.level + 1, WfEngine.LEVELS.size() - 1))

func _clear() -> void:
	if engine.pouring:
		return
	engine.lines.clear()
	engine.ink_used = 0.0
	_update()

func _undo() -> void:
	engine.undo_line()
	_update()

func _pour() -> void:
	if not started or engine.pouring:
		return
	if drawing:  # a stroke still under the finger counts
		drawing = false
		engine.add_line(cur_line)
		cur_line = PackedVector2Array()
	engine.pour()
	_sfx("whoosh")
	_snd("impact/glass_light", -14.0)
	_update()

func _help_guide() -> bool:
	if not started or engine.pouring or not guide.is_empty():
		return false
	helped = true
	guide = _find_guide()
	field.queue_redraw()
	return true

## [2026-12-12] A guide that keeps clear of the walls and glass: tap -> glass mouth by one downhill segment,
## else through one middle point (the cheapest clear one). Falls back to the old straight guess.
func _find_guide() -> PackedVector2Array:
	var s: Dictionary = engine.spec()
	var tp: Array = engine.taps()[0]
	var a := Vector2(float(tp[0]), float(tp[1]) + 45.0)
	var gl: Array = engine.glasses()[0]
	var b := Vector2(float(gl[0]), float(gl[1]) - float(gl[3]) - 24.0)
	var walls: Array = []
	for w in engine.walls():
		walls.append([Vector2(w[0], w[1]), Vector2(w[2], w[3])])
	for gt in engine.gates():
		walls.append([Vector2(gt[0], gt[1]), Vector2(gt[2], gt[3])])
	for pl in engine.plates():
		walls.append([Vector2(float(pl[0]) - float(pl[2]) / 2.0, pl[1]), Vector2(float(pl[0]) + float(pl[2]) / 2.0, pl[1])])
	for gi in engine.glasses().size():
		for gs in engine.glass_segs(gi):
			walls.append([gs[0], gs[1]])
	if _seg_clear(a, b, walls):
		return PackedVector2Array([a, b])
	var best := PackedVector2Array()
	var best_len := INF
	for cx in range(30, 600, 30):
		for cy in range(int(a.y) + 20, int(b.y), 30):
			var c := Vector2(cx, cy)
			if c.y <= a.y or c.y >= b.y + 1.0:
				continue
			var l := a.distance_to(c) + c.distance_to(b)
			if l < best_len and _seg_clear(a, c, walls) and _seg_clear(c, b, walls):
				best_len = l
				best = PackedVector2Array([a, c, b])
	if not best.is_empty():
		return best
	return PackedVector2Array([a, a.lerp(b, 0.5) + Vector2(0, 60), b])

## True when the segment keeps 24 units away from every wall.
func _seg_clear(a: Vector2, b: Vector2, walls: Array) -> bool:
	for w in walls:
		if Geometry2D.segment_intersects_segment(a, b, w[0], w[1]) != null:
			return false
		for pair in [[a, w[0], w[1]], [b, w[0], w[1]]]:
			if pair[0].distance_to(Geometry2D.get_closest_point_to_segment(pair[0], pair[1], pair[2])) < 24.0:
				return false
		for q in [w[0], w[1]]:
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) < 24.0:
				return false
	return true

var _ink_col := Color.WHITE
## The ink bar's fill: pale like the ink, orange when it is nearly used up.
func _ink_fill(c: Color) -> void:
	if ink_bar == null or c == _ink_col and ink_bar.has_theme_stylebox_override("fill"):
		return
	_ink_col = c
	var fb := StyleBoxFlat.new()
	fb.bg_color = c
	fb.set_corner_radius_all(8)
	ink_bar.add_theme_stylebox_override("fill", fb)

func _update() -> void:
	title_label.text = tr("Level %d") % (engine.level + 1) + "   " + "%d%%" % int(minf(1.0, engine.fill()) * 100.0)
	ink_bar.value = engine.ink_left() / float(engine.spec().ink)
	_ink_fill(Color("e8f4ff") if ink_bar.value > 0.2 else Color("ff9a1f"))
	pour_btn.disabled = engine.pouring
	_redraw_all()

func _process(delta: float) -> void:
	if logo_ctl and is_instance_valid(logo_ctl) and logo_ctl.is_visible_in_tree():
		logo_ctl.queue_redraw()
	_update_fx(delta)
	if not started or not engine.pouring:
		return
	engine.step(minf(delta, 1.0 / 30.0))
	_update()
	if engine.finished and not ended:
		_finish()

func _finish() -> void:
	ended = true
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg: String
	if engine.won:
		_burst()
		var st: int = 0 if helped else engine.stars()
		star_t = 0.0 if not helped else -1.0
		star_n = st
		_star_snd = 0
		var key := str(engine.level)
		if not helped:
			progress.stars[key] = maxi(st, int(progress.stars.get(key, 0)))
		progress.level = maxi(int(progress.level), mini(engine.level + 1, WfEngine.LEVELS.size() - 1))
		_save_progress()
		msg = (tr("Glass filled!") if engine.glasses().size() == 1 else tr("Every glass filled!")) + "\n" + "★".repeat(st) + "☆".repeat(3 - st)
		if helped:   # one rule for everybody: it opens the next level, no stars and no records
			msg = msg.split("\n")[0] + "\n" + tr("Solved with a hint: no records.")
			_sfx("win")
		elif info:
			info.result("win")
			if info.get("big_win"):  # STANDARDS §6b: the show only after more than 5 failed tries
				_burst()
			info.high("Levels solved", progress.stars.size())
			info.high("Stars", _total_stars())
	else:
		# msg = tr("Not enough water in the glass.")
		if engine.spoiled() >= 0:
			msg = tr("The wrong drink got into a glass!")
		elif engine.glasses().size() > 1:
			msg = tr("Not every glass is filled.")
		else:
			msg = tr("Not enough water in the glass.")
		if info and not helped:
			info.result("loss")
	if info and not helped:
		info.add("Games played")
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.85 if engine.won else 0.8)   # [2026-12-09] quicker win (was 0.8); [2026-12-12] 0.3 -> 0.85 so the stars pop first
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- input ----------

func _geom() -> Dictionary:
	var s := field.size
	var k := minf(s.x / WfEngine.W, s.y / WfEngine.H)
	return {"k": k, "o": (s - Vector2(WfEngine.W, WfEngine.H) * k) / 2.0}

func _to_world(p: Vector2) -> Vector2:
	var g := _geom()
	return (p - g.o) / g.k

func _on_field_input(event: InputEvent) -> void:
	if not started or engine.pouring:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drawing = true
			_ink_warned = false
			cur_line = PackedVector2Array([_to_world(event.position)])
		elif drawing:
			drawing = false
			engine.add_line(cur_line)
			cur_line = PackedVector2Array()
			_sfx("slide")
			_snd("impact/soft_medium", -6.0)
			_update()
	elif event is InputEventMouseMotion and drawing:
		var p := _to_world(event.position)
		if p.distance_to(cur_line[-1]) >= MIN_STEP:
			var used := 0.0
			for i in range(1, cur_line.size()):
				used += cur_line[i].distance_to(cur_line[i - 1])
			if used + p.distance_to(cur_line[-1]) <= engine.ink_left():
				used += p.distance_to(cur_line[-1])
				cur_line.append(p)
				field.queue_redraw()
			elif not _ink_warned:  # [2026-12-12] out of ink: flash the bar and say so, once per stroke
				_ink_warned = true
				_snd("ui/wrong", -8.0)
				var tw := create_tween()
				tw.tween_property(ink_bar, "modulate", Color(1, 0.4, 0.3), 0.1)
				tw.tween_property(ink_bar, "modulate", Color.WHITE, 0.3)
			# [2026-12-09] owner: the ink bar drains while drawing, not when the stroke ends
			ink_bar.value = maxf(0.0, engine.ink_left() - used) / float(engine.spec().ink)

# ---------- drawing ----------

func _draw_field() -> void:
	var g := _geom()
	var k: float = g.k
	field.draw_set_transform(g.o, 0.0, Vector2(k, k))
	var voodoo := skin == "voodoo"
	# Owner 2026-12-05: no white sheet over the leather -- the board is the same background
	# as the rest of the screen (a faint dark tint + thin frame mark its edges).
	# [2026-12-12] graphics pass: a soft top-to-bottom tint (still no white sheet over the leather)
	var tint_a := Color(0.10, 0.32, 0.5, 0.16) if not voodoo else Color("1a0f30")
	var tint_b := Color(0, 0, 0, 0.34) if not voodoo else Color("0c0814")
	field.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(WfEngine.W, 0), Vector2(WfEngine.W, WfEngine.H), Vector2(0, WfEngine.H)]), PackedColorArray([tint_a, tint_a, tint_b, tint_b]))
	field.draw_rect(Rect2(0, 0, WfEngine.W, WfEngine.H), Color(1, 1, 1, 0.12), false, 3.0)
	# [2026-12-12] backdrop: a tiled wall (brick bond), a soft window light, the counter the glasses stand on
	if _tile_lines.is_empty():
		for ty in range(0, int(WfEngine.H) + 1, 60):
			_tile_lines.append_array([Vector2(0, ty), Vector2(WfEngine.W, ty)])
			var off := 50.0 if (ty / 60) % 2 == 1 else 0.0
			for tx in range(int(off), int(WfEngine.W) + 1, 100):
				_tile_lines.append_array([Vector2(tx, ty), Vector2(tx, minf(ty + 60.0, WfEngine.H))])
	field.draw_multiline(_tile_lines, Color(1, 1, 1, 0.045), 1.0)
	_dot(field, Vector2(130, 90), 420.0, Color(0.6, 0.85, 1.0, 0.07) if not voodoo else Color(0.6, 0.3, 1.0, 0.08))
	var shade := Color(0, 0, 0, 0.35)
	var clear := Color(0, 0, 0, 0.0)
	field.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(70, 0), Vector2(70, WfEngine.H), Vector2(0, WfEngine.H)]), PackedColorArray([shade, clear, clear, shade]))
	field.draw_polygon(PackedVector2Array([Vector2(WfEngine.W - 70, 0), Vector2(WfEngine.W, 0), Vector2(WfEngine.W, WfEngine.H), Vector2(WfEngine.W - 70, WfEngine.H)]), PackedColorArray([clear, shade, shade, clear]))
	var cnt_a := Color("3a4656") if not voodoo else Color("2a1a4a")
	field.draw_rect(Rect2(0, 864, WfEngine.W, WfEngine.H - 864), cnt_a)
	field.draw_rect(Rect2(0, 864, WfEngine.W, 5), cnt_a.lightened(0.35))
	field.draw_rect(Rect2(0, 869, WfEngine.W, 4), Color(0, 0, 0, 0.3))
	var s: Dictionary = engine.spec()
	# Walls.
	var wi := 0
	for w in engine.walls():
		_draw_wall(w, wi, voodoo)
		wi += 1
	for pi in engine.plates().size():
		_draw_plate(pi, voodoo)
	for gi in engine.gates().size():
		_draw_gate(gi, voodoo)
	# Taps (2026-12-04: one or more; a two-liquid level marks each with its liquid's colour).
	var two: bool = engine.liquids() > 1
	for t in engine.taps():
		var tp := Vector2(t[0], t[1])
		_draw_faucet(tp, voodoo)
		if two:
			field.draw_rect(Rect2(tp + Vector2(-26, -42), Vector2(52, 10)), LIQUID_TAGS[int(t[2])])
			_mark(field, tp + Vector2(0, -26), int(t[2]))
	# Glass backs: a pale see-through body (front edges and the fill line are drawn over the water).
	for gi in engine.glasses().size():
		var gs: Array = engine.glass_segs(gi)
		var body := PackedVector2Array([gs[0][0], gs[0][1], gs[1][1], gs[2][1]])
		var g_top := Color(0.75, 0.9, 1.0, 0.05) if not voodoo else Color(0.4, 0.2, 0.8, 0.08)
		var g_bot := Color(0.5, 0.78, 1.0, 0.26) if not voodoo else Color(0.45, 0.2, 0.9, 0.32)
		field.draw_polygon(body, PackedColorArray([g_top, g_bot, g_bot, g_top]))
	# Guide (help).
	if guide.size() > 1:
		for gi in range(guide.size() - 1):
			field.draw_dashed_line(guide[gi], guide[gi + 1], Color(0.45, 1.0, 0.55, 0.6), 8.0, 16.0)
	# Drawn lines.
	var ink := Color("f2f4f8") if not voodoo else Color("39ff88")
	for l in engine.lines:
		_draw_ink(l, ink, 1.0)
	if cur_line.size() > 1:
		_draw_ink(cur_line, ink, 0.6)
	# Water: drawn by the liquid layer (_build_water), over this.
	field.draw_set_transform(Vector2.ZERO)

# ---------- look helpers (graphics pass 2026-12-12) ----------

var _disc_tex: Texture2D
## A white anti-aliased disc, tinted by draw_texture_rect: cheap round caps, joints and particles
## (a draw_circle call costs ~100 us, a texture rect ~0.5 us).
func _disc() -> Texture2D:
	if _disc_tex == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(16, 16))
				img.set_pixel(x, y, Color(1, 1, 1, clampf(16.0 - d, 0.0, 1.0)))
		_disc_tex = ImageTexture.create_from_image(img)
	return _disc_tex

func _dot(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(_disc(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

## A wall as a pipe: dark rim, body, a light stripe along the top, round capped ends.
func _draw_pipe(ci: CanvasItem, a: Vector2, b: Vector2, voodoo: bool) -> void:
	var body := Color("5fb8c8") if not voodoo else Color("6b2bd6")
	var n := (b - a).orthogonal().normalized() if a != b else Vector2.UP
	ci.draw_line(a, b, body.darkened(0.55), 24.0)
	ci.draw_line(a, b, body, 18.0)
	ci.draw_line(a + n * 4.0, b + n * 4.0, body.lightened(0.45), 4.0)
	for e in [a, b]:
		_dot(ci, e, 12.0, body.darkened(0.55))
		_dot(ci, e, 9.0, body)

## [2026-12-12] Level furniture in a few materials and colours, so a level reads as a place and not a
## pile of identical bars: shelves (riveted girders), pipes (flanged), tubes and funnels (steel / copper).
const WALL_COLS := ["5fb8c8", "d98a4a", "8a96a8", "7bc96f", "c58ae6"]
const WALL_COLS_VOODOO := ["6b2bd6", "d1307a", "3a7ad6", "2fa86a", "8a4ad6"]
const GATE_COLS := ["ff6a3d", "3dc8ff", "ffd23f"]

func _wall_col(i: int, voodoo: bool) -> Color:
	return Color((WALL_COLS_VOODOO if voodoo else WALL_COLS)[i % 5])

func _draw_wall(w: Array, i: int, voodoo: bool) -> void:
	var a := Vector2(w[0], w[1])
	var b := Vector2(w[2], w[3])
	var kind := int(w[4])
	var d := b - a
	var n := d.orthogonal().normalized() if d.length() > 0.1 else Vector2.UP
	if kind == 1:  # tube: steel body, flanged collars at both ends
		var body := Color("9aa6b8") if not voodoo else Color("7a5ad6")
		_draw_pipe_col(a, b, body, 1.0)
		for e in [a, b]:
			field.draw_line(e - n * 17.0, e + n * 17.0, body.darkened(0.5), 10.0)
			field.draw_line(e - n * 15.0, e + n * 15.0, body.lightened(0.2), 6.0)
		return
	if kind == 2:  # funnel: copper, a flared lip at the wide end
		var cu := Color("d98a4a") if not voodoo else Color("d1307a")
		_draw_pipe_col(a, b, cu, 1.0)
		var up := (a - b).normalized()
		field.draw_line(a + up * 8.0 - n * 14.0, a + up * 8.0 + n * 14.0, cu.darkened(0.5), 12.0)
		field.draw_line(a + up * 8.0 - n * 12.0, a + up * 8.0 + n * 12.0, cu.lightened(0.15), 7.0)
		return
	var col := _wall_col(i, voodoo)
	var ang := absf(d.y) / maxf(absf(d.x), 0.01)
	if ang < 0.35:  # shelf: a riveted girder
		_draw_pipe_col(a, b, col, 1.0)
		var len := d.length()
		var steps := int(len / 44.0)
		for k in range(1, steps + 1):
			_dot(field, a + d * (float(k) / float(steps + 1)), 3.0, col.darkened(0.6))
	elif ang > 3.0:  # vertical pipe: flanged joints
		_draw_pipe_col(a, b, col, 1.0)
		var len2 := d.length()
		for k in range(1, int(len2 / 90.0) + 1):
			var c := a + d.normalized() * (90.0 * k)
			field.draw_line(c - n * 15.0, c + n * 15.0, col.darkened(0.5), 9.0)
			field.draw_line(c - n * 13.0, c + n * 13.0, col.lightened(0.1), 5.0)
	else:  # ramp
		_draw_pipe_col(a, b, col, 1.0)

## Pipe body in a given colour.
func _draw_pipe_col(a: Vector2, b: Vector2, body: Color, _k: float) -> void:
	var n := (b - a).orthogonal().normalized() if a != b else Vector2.UP
	field.draw_line(a, b, body.darkened(0.55), 24.0)
	field.draw_line(a, b, body, 18.0)
	field.draw_line(a + n * 4.0, b + n * 4.0, body.lightened(0.45), 4.0)
	for e in [a, b]:
		_dot(field, e, 12.0, body.darkened(0.55))
		_dot(field, e, 9.0, body)

func _gate_col(id: int) -> Color:
	return Color(GATE_COLS[id % GATE_COLS.size()])

## A gate: striped barrier while closed, a faint ghost while open (same colour as its plate).
func _draw_gate(gi: int, _voodoo: bool) -> void:
	var g: Array = engine.gates()[gi]
	var a := Vector2(g[0], g[1])
	var b := Vector2(g[2], g[3])
	var col := _gate_col(int(g[4]))
	if engine.gate_closed(gi):
		field.draw_line(a, b, col.darkened(0.6), 24.0)
		field.draw_line(a, b, col, 18.0)
		field.draw_dashed_line(a, b, Color(1, 1, 1, 0.85), 5.0, 14.0)
		for e in [a, b]:
			_dot(field, e, 12.0, col.darkened(0.6))
			_dot(field, e, 8.0, col.lightened(0.3))
	else:
		field.draw_dashed_line(a, b, Color(col, 0.35), 4.0, 12.0)
		for e in [a, b]:
			_dot(field, e, 8.0, Color(col, 0.35))

## A pressure plate: a pad on a base that sinks when drops rest on it and glows once it has fired.
func _draw_plate(pi: int, _voodoo: bool) -> void:
	var p: Array = engine.plates()[pi]
	var col := _gate_col(int(p[3]))
	var fired: bool = engine.triggered.has(int(p[3]))
	var sink := 6.0 if int(engine.plate_down[pi]) > 0 or fired else 0.0
	var x0 := float(p[0]) - float(p[2]) / 2.0
	var y := float(p[1])
	field.draw_rect(Rect2(x0 - 6.0, y + 4.0, float(p[2]) + 12.0, 16.0), Color("2b3340"))
	field.draw_rect(Rect2(x0 - 6.0, y + 4.0, float(p[2]) + 12.0, 4.0), Color("4a5568"))
	var pad := col if not fired else col.lightened(0.35)
	field.draw_rect(Rect2(x0, y - 7.0 + sink, float(p[2]), 12.0), pad.darkened(0.5))
	field.draw_rect(Rect2(x0 + 2.0, y - 6.0 + sink, float(p[2]) - 4.0, 8.0), pad)
	if fired:
		_dot(field, Vector2(float(p[0]), y - 8.0 + sink), float(p[2]) * 0.6, Color(col, 0.18))

## A drawn line: soft dark outline under a bright body, round ends and joints.
func _draw_ink(pts: PackedVector2Array, ink: Color, alpha: float) -> void:
	var t := WfEngine.LINE_T
	field.draw_polyline(pts, Color(0, 0, 0, 0.35 * alpha), t * 2.0 + 5.0, true)
	field.draw_polyline(pts, Color(ink, alpha), t * 2.0, true)
	if pts.size() > 1:
		_dot(field, pts[0], t, Color(ink, alpha))
		_dot(field, pts[-1], t, Color(ink, alpha))
		for i in range(2, pts.size() - 1, 2):  # fills the elbows of a bent stroke
			_dot(field, pts[i], t, Color(ink, alpha))

## Colour-blind mark for a liquid (two-liquid levels): water = circle, juice = triangle, on the tap and its glass.
func _mark(ci: CanvasItem, p: Vector2, liquid: int) -> void:
	if liquid == 0:
		_dot(ci, p, 10.0, Color(0, 0, 0, 0.8))
		_dot(ci, p, 7.0, Color.WHITE)
	else:
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12), p + Vector2(11, 8), p + Vector2(-11, 8)]), Color(0, 0, 0, 0.8))
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 5), p + Vector2(-7, 5)]), Color.WHITE)

## A tap: the pipe from the top edge, a block with a wheel handle, a ringed nozzle (positions as before:
## the drops start 20 units under tp).
func _draw_faucet(tp: Vector2, voodoo: bool) -> void:
	var metal := Color("8a96a8") if not voodoo else Color("7a5ad6")
	var dark := metal.darkened(0.35)
	field.draw_rect(Rect2(tp.x - 10.0, 0.0, 20.0, tp.y - 50.0), dark)
	field.draw_rect(Rect2(tp.x - 4.0, 0.0, 5.0, tp.y - 50.0), metal.lightened(0.3))
	field.draw_rect(Rect2(tp + Vector2(-34, -50), Vector2(68, 40)), metal)
	field.draw_rect(Rect2(tp + Vector2(-34, -50), Vector2(68, 8)), metal.lightened(0.3))
	field.draw_rect(Rect2(tp + Vector2(-34, -18), Vector2(68, 8)), dark)
	field.draw_rect(Rect2(tp + Vector2(-14, -10), Vector2(28, 22)), metal.darkened(0.15))
	field.draw_rect(Rect2(tp + Vector2(-17, 6), Vector2(34, 8)), dark)
	field.draw_line(tp + Vector2(22, -50), tp + Vector2(22, -66), dark, 5.0)
	_dot(field, tp + Vector2(22, -68), 11.0, Color("d8514a") if not voodoo else Color("39ff88"))

# ---------- liquid ----------

func _build_water() -> void:
	water_vp = SubViewport.new()
	water_vp.disable_3d = true
	water_vp.transparent_bg = false
	water_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	water_vp.size = Vector2i(64, 64)
	field.add_child(water_vp)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(4096, 4096)
	water_vp.add_child(black)
	water_blobs = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	water_blobs.material = add
	water_blobs.draw.connect(_draw_blobs)
	water_vp.add_child(water_blobs)
	water_rect = TextureRect.new()
	water_rect.texture = water_vp.get_texture()
	water_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	water_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = LIQUID_SHADER
	water_mat.shader = sh
	water_rect.material = water_mat
	field.add_child(water_rect)
	front = Control.new()
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.draw.connect(_draw_front)
	field.add_child(front)
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(_draw_fx)
	field.add_child(fx)
	field.resized.connect(_fit_water)
	_skin_water()
	_fit_water()

func _fit_water() -> void:
	var sz := field.size.max(Vector2(8, 8))
	water_vp.size = Vector2i(sz)
	water_rect.position = Vector2.ZERO
	water_rect.size = sz
	front.position = Vector2.ZERO
	front.size = sz
	fx.position = Vector2.ZERO
	fx.size = sz
	_redraw_all()

func _skin_water() -> void:
	if not water_mat:
		return
	var v := skin == "voodoo"
	water_mat.set_shader_parameter("deep", Color("0b5fd0") if not v else Color("1a3cff"))
	water_mat.set_shader_parameter("light", Color("39b8ff") if not v else Color("27e8ff"))
	water_mat.set_shader_parameter("rim", Color("bdf0ff") if not v else Color("c8ffff"))
	water_mat.set_shader_parameter("deep2", Color("e86a00") if not v else Color("ff3dbd"))
	water_mat.set_shader_parameter("light2", Color("ffb030") if not v else Color("ff8ae0"))

var _blob_tex: Texture2D
func _blob() -> Texture2D:
	if _blob_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 0.75))
		gr.set_color(1, Color(1, 1, 1, 0.0))
		gr.add_point(0.45, Color(1, 1, 1, 0.42))
		var t := GradientTexture2D.new()
		t.gradient = gr
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_blob_tex = t
	return _blob_tex

## Each drop: a soft disc, stretched along its speed so a falling stream reads as one ribbon.
func _draw_blobs() -> void:
	var g := _geom()
	var k: float = g.k
	var tex := _blob()
	var r := WfEngine.DROP_R * 2.4
	for d in engine.drops:
		var p: Vector2 = d[0]
		var v: Vector2 = d[1]
		var sp := v.length()
		var stretch := 1.0 + minf(1.2, sp / 500.0)
		water_blobs.draw_set_transform(g.o + p * k, v.angle() if sp > 1.0 else 0.0, Vector2(k * stretch, k))
		water_blobs.draw_texture_rect(tex, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(0, 1, 0) if d.size() > 2 and int(d[2]) == 1 else Color(1, 0, 0))
	water_blobs.draw_set_transform(Vector2.ZERO)

## Over the water: glass edges with a shine, the fill line, the tap spout.
func _draw_front() -> void:
	var g := _geom()
	var k: float = g.k
	front.draw_set_transform(g.o, 0.0, Vector2(k, k))
	var voodoo := skin == "voodoo"
	var s: Dictionary = engine.spec()
	for gi in engine.glasses().size():
		_draw_glass_front(gi, s, voodoo)
	front.draw_set_transform(Vector2.ZERO)

## One glass's front: edges with a shine, the fill line, and on a two-liquid level a band
## in the colour of the liquid it wants.
func _draw_glass_front(gi: int, s: Dictionary, voodoo: bool) -> void:
	var gl: Array = engine.glasses()[gi]
	var gs: Array = engine.glass_segs(gi)
	var edge := Color(0.78, 0.88, 1.0, 0.95) if not voodoo else Color("b98cff")
	front.draw_polyline(PackedVector2Array([gs[0][0], gs[0][1], gs[1][1], gs[2][1]]), edge, 7.0, true)
	front.draw_line(gs[1][0] + Vector2(2, -6), gs[1][1] + Vector2(-2, -6), Color(edge, 0.35), 8.0)  # the thick glass base
	front.draw_line(gs[2][0] + Vector2(-8, -4), gs[2][0] + Vector2(-9, -float(gl[3]) * 0.8), Color(0, 0, 0, 0.18), 6.0)  # shaded right side
	front.draw_line(gs[0][0] + Vector2(-5, 0), gs[0][0] + Vector2(7, 0), edge, 5.0)
	front.draw_line(gs[2][1] + Vector2(-7, 0), gs[2][1] + Vector2(5, 0), edge, 5.0)
	var shine_a: Vector2 = gs[0][0].lerp(gs[0][1], 0.12) + Vector2(12, 0)
	var shine_b: Vector2 = gs[0][0].lerp(gs[0][1], 0.75) + Vector2(14, 0)
	front.draw_line(shine_a, shine_b, Color(1, 1, 1, 0.55), 5.0)
	# The fill line: about how high the needed drops stand (each takes a 14 x 14 square, packed ~75%).
	var need_h: float = float(s.need) * WfEngine.DROPS * 196.0 / 0.75 / float(gl[2])
	var need_y: float = float(gl[1]) - minf(float(gl[3]), need_h)
	var lc := Color(1, 1, 1, 0.85) if not voodoo else Color(1, 1, 1, 0.8)
	var x0 := float(gl[0]) - float(gl[2]) / 2.0
	var x1 := float(gl[0]) + float(gl[2]) / 2.0
	if engine.glass_fill(gi) >= 1.0:  # reached: the line turns solid green with a glow
		front.draw_line(Vector2(x0, need_y), Vector2(x1, need_y), Color(0.3, 1.0, 0.5, 0.25), 14.0)
		front.draw_line(Vector2(x0, need_y), Vector2(x1, need_y), Color(0.45, 1.0, 0.6, 0.95), 4.0)
	else:
		front.draw_dashed_line(Vector2(x0, need_y), Vector2(x1, need_y), lc, 3.0, 10.0)
	if engine.liquids() > 1:
		front.draw_rect(Rect2(float(gl[0]) - float(gl[2]) / 2.0, float(gl[1]) + 8.0, float(gl[2]), 12.0), LIQUID_TAGS[int(gl[4])])
		_mark(front, Vector2(float(gl[0]), float(gl[1]) + 14.0), int(gl[4]))

## ---------- fx: drip at the tap, splashes where the water lands, win burst ----------

func _update_fx(delta: float) -> void:
	if fx == null:
		return
	var dt := minf(delta, 1.0 / 30.0)
	var busy := not parts.is_empty()
	_splash_cd = maxf(0.0, _splash_cd - dt)
	if star_t >= 0.0:
		star_t += dt
		busy = true
		while _star_snd < 3 and star_t >= STAR_AT + float(_star_snd) * STAR_GAP:
			if _star_snd < star_n:
				SoundLib.play(self, "reward/coin_plingy", -8.0, "game", 1.0 + 0.12 * float(_star_snd))
			_star_snd += 1
		if star_t > 3.0:
			star_t = -1.0
	if _cue_on():
		busy = true
	if started and engine.pouring and not _full_played and engine.fill() >= 1.0:
		_full_played = true
		_snd("reward/coin_short", -8.0)
	if started and not engine.pouring and not ended:
		drip_t = fposmod(drip_t + dt, 1.7)  # an idle tap drips
		busy = true
	if started and engine.pouring:
		for d in engine.drops:  # a fast drop entering a glass throws a few droplets up
			if parts.size() < 90 and d[1].y > 260.0 and engine.in_glass(d[0]) and randf() < 0.05:
				var col: Color = LIQUID_TAGS[int(d[2])].lightened(0.35)
				if _splash_cd <= 0.0:
					_splash_cd = 0.2
					_snd("impact/glass_light", -18.0)
				for k in 2:
					parts.append([d[0], Vector2(randf_range(-90, 90), randf_range(-260, -120)), 0.4, 0.4, col, randf_range(2.5, 4.5)])
		busy = true
	var i := parts.size() - 1
	while i >= 0:
		var q: Array = parts[i]
		q[2] -= dt
		if q[2] <= 0.0:
			parts.remove_at(i)
		else:
			q[1] = Vector2(q[1].x, q[1].y + 900.0 * dt)
			q[0] += q[1] * dt
		i -= 1
	if busy:
		fx.queue_redraw()

## Confetti and a ring of droplets out of every glass.
func _burst() -> void:
	var cols := [Color("ffd23f"), Color("3dc8ff"), Color("5dff9a"), Color("ff6fae"), Color.WHITE]
	for gl in engine.glasses():
		var c := Vector2(float(gl[0]), float(gl[1]) - float(gl[3]) * 0.7)
		for k in 34:
			var a := randf() * TAU
			var v := Vector2(cos(a), sin(a) - 0.6) * randf_range(120.0, 380.0)
			parts.append([c, v, randf_range(0.7, 1.3), 1.3, cols[k % cols.size()], randf_range(3.5, 6.5)])
	fx.queue_redraw()

## Level 1 only: until the first line is drawn, a finger glides tap -> glass with a short instruction.
func _cue_on() -> bool:
	return started and engine.level == 0 and engine.lines.is_empty() and not drawing and not engine.pouring and not ended

func _draw_cue() -> void:
	if _cue_path.size() < 2:
		_cue_path = _find_guide()
	var total := 0.0
	for i in range(_cue_path.size() - 1):
		total += _cue_path[i].distance_to(_cue_path[i + 1])
	var f := fposmod(Time.get_ticks_msec() / 2200.0, 1.0)
	var want := minf(1.0, f * 1.25) * total
	var pos := _cue_path[0]
	var trail := PackedVector2Array([pos])
	var acc := 0.0
	for i in range(_cue_path.size() - 1):
		var seg := _cue_path[i].distance_to(_cue_path[i + 1])
		if acc + seg >= want:
			pos = _cue_path[i].lerp(_cue_path[i + 1], (want - acc) / maxf(seg, 0.001))
			trail.append(pos)
			break
		acc += seg
		pos = _cue_path[i + 1]
		trail.append(pos)
	if trail.size() > 1:
		fx.draw_polyline(trail, Color(1, 1, 1, 0.35), 10.0, true)
	var fade := 1.0 - maxf(0.0, f * 1.25 - 1.0) * 4.0
	_dot(fx, pos, 22.0, Color(1, 1, 1, 0.25 * clampf(fade, 0.0, 1.0)))
	_dot(fx, pos, 12.0, Color(1, 1, 1, 0.85 * clampf(fade, 0.0, 1.0)))
	fx.draw_string(fx.get_theme_default_font(), Vector2(0, 470), tr("Draw a line, then tap Pour"), HORIZONTAL_ALIGNMENT_CENTER, WfEngine.W, 34, Color(1, 1, 1, 0.8))

const STAR_AT := 0.05    # first win star pops at this time, then every STAR_GAP
const STAR_GAP := 0.2

func _star_pts(c: Vector2, ro: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var r := ro if i % 2 == 0 else ro * 0.45
		var a := -PI / 2.0 + TAU * float(i) / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

## The win stars: three big stars pop in one after another; the ones earned are gold, the rest dim.
func _draw_stars() -> void:
	for i in 3:
		var t := star_t - (STAR_AT + float(i) * STAR_GAP)
		if t < 0.0:
			continue
		var f := clampf(t / 0.28, 0.0, 1.0)
		var sc := 1.0 + 0.7 * sin(f * PI) * (1.0 - f) * 2.0 if f < 1.0 else 1.0  # overshoot, then settle
		var c := Vector2(WfEngine.W / 2.0 + float(i - 1) * 150.0, 300.0 - (40.0 if i == 1 else 0.0))
		var earned := i < star_n
		var pts := _star_pts(c, 62.0 * sc * f)
		fx.draw_colored_polygon(pts, Color("ffd23f") if earned else Color(1, 1, 1, 0.14))
		var ring := pts.duplicate()
		ring.append(pts[0])
		fx.draw_polyline(ring, Color("fff3b0") if earned else Color(1, 1, 1, 0.35), 5.0, true)

func _draw_fx() -> void:
	var g := _geom()
	var k: float = g.k
	fx.draw_set_transform(g.o, 0.0, Vector2(k, k))
	if _cue_on():
		_draw_cue()
	if star_t >= 0.0:
		_draw_stars()
	if started and not engine.pouring and not ended:
		var f := drip_t / 1.7
		for t in engine.taps():
			var tp := Vector2(t[0], t[1])
			var col: Color = LIQUID_TAGS[int(t[2])].lightened(0.2)
			var swell := minf(f / 0.6, 1.0)
			if f < 0.6:  # a drop swells on the nozzle
				_dot(fx, tp + Vector2(0, 14.0 + swell * 4.0), 2.0 + swell * 4.5, col)
			else:  # then falls
				var fall := (f - 0.6) / 0.4
				_dot(fx, tp + Vector2(0, 18.0 + fall * fall * 140.0), 6.0 - fall * 2.0, Color(col, 1.0 - fall * 0.6))
	for q in parts:
		var life_f: float = float(q[2]) / float(q[3])
		_dot(fx, q[0], float(q[5]), Color(q[4], clampf(life_f * 1.4, 0.0, 1.0)))
	fx.draw_set_transform(Vector2.ZERO)

func _redraw_all() -> void:
	field.queue_redraw()
	if water_blobs:
		water_blobs.queue_redraw()
	if front:
		front.queue_redraw()

## Landing hero (2026-12-01): a live little scene. Water runs from the tap down an ink ramp,
## pours off the end into the glass, which slowly fills with a wavy top and rising bubbles.
## A handful of cheap calls (polylines, one multiline, one polygon), redrawn each frame while shown.
func _draw_home_logo(c: Control) -> void:
	logo_ctl = c
	var s := c.size
	if s.x < 20.0 or s.y < 20.0:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var u := minf(s.x, s.y * 0.8)
	var o := Vector2((s.x - u) / 2.0, (s.y - u * 1.1) / 2.0)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * u
	var ink := Color("e8f4ff")
	var deep := Color("1b7fe0")
	var light := Color("6cd8ff")
	# Tap.
	var tap: Vector2 = P.call(0.16, 0.08)
	c.draw_rect(Rect2(tap + Vector2(-0.09, -0.07) * u, Vector2(0.18, 0.06) * u), Color("9aa8bc"))
	c.draw_rect(Rect2(tap + Vector2(-0.03, -0.02) * u, Vector2(0.06, 0.04) * u), Color("6f7d92"))
	# Ink ramp.
	var r0: Vector2 = P.call(0.06, 0.38)
	var r1: Vector2 = P.call(0.66, 0.60)
	var ramp := PackedVector2Array()
	for i in 13:
		var f := float(i) / 12.0
		ramp.append(r0.lerp(r1, f) + Vector2(0, sin(f * PI) * 0.05 * u))
	# Stream path: tap, down onto the ramp, along it, then off the end in an arc into the glass.
	var w := 0.03 * u
	var path := PackedVector2Array()
	var land := ramp[2] - Vector2(0, w * 0.9)
	for i in 8:
		var f := float(i) / 7.0
		path.append(tap.lerp(land, f) + Vector2(sin(t * 7.0 + f * 5.0) * 0.004 * u, 0))
	for i in range(3, ramp.size()):
		path.append(ramp[i] - Vector2(0, w * 0.9))
	var lip := path[-1]
	var g_cx := 0.80
	var g_by := 1.02
	var g_w := 0.30
	var g_h := 0.36
	var vx := 0.35 * u
	for i in range(1, 9):
		var f := float(i) / 8.0
		path.append(lip + Vector2(vx * f * 0.35, 0.40 * u * f * f + 0.05 * u * f))
	c.draw_polyline(ramp, ink, 0.018 * u, true)
	c.draw_polyline(path, deep, w * 1.6, true)
	c.draw_polyline(path, light, w * 0.9, true)
	# Moving glints along the stream: it visibly flows.
	var glints := PackedVector2Array()
	var n := path.size()
	for i in range(n - 1):
		var ph := fposmod(t * 2.2 - float(i) * 0.35, 1.0)
		if ph < 0.35:
			var a: Vector2 = path[i].lerp(path[i + 1], ph / 0.35)
			glints.append_array([a, a.lerp(path[i + 1], 0.4)])
	if not glints.is_empty():
		c.draw_multiline(glints, Color(1, 1, 1, 0.8), w * 0.35)
	# Glass with water filling up (an 8 s loop), a wavy top and bubbles.
	var gl: Vector2 = P.call(g_cx - g_w / 2.0, g_by - g_h)
	var gr: Vector2 = P.call(g_cx + g_w / 2.0, g_by - g_h)
	var bl: Vector2 = P.call(g_cx - g_w / 2.0 + 0.02, g_by)
	var br: Vector2 = P.call(g_cx + g_w / 2.0 - 0.02, g_by)
	c.draw_colored_polygon(PackedVector2Array([gl, bl, br, gr]), Color(0.8, 0.92, 1.0, 0.14))
	var fill := 0.25 + 0.6 * (0.5 - 0.5 * cos(t * TAU / 8.0))
	var top_y := lerpf(bl.y, gl.y, fill)
	var water := PackedVector2Array()
	var left_x := lerpf(bl.x, gl.x, fill)
	var right_x := lerpf(br.x, gr.x, fill)
	for i in 11:
		var f := float(i) / 10.0
		water.append(Vector2(lerpf(left_x, right_x, f), top_y + sin(t * 3.0 + f * 9.0) * 0.008 * u))
	water.append(br)
	water.append(bl)
	c.draw_colored_polygon(water, Color(deep, 0.92))
	c.draw_polyline(water.slice(0, 11), Color(1, 1, 1, 0.75), 0.008 * u, true)
	for i in 4:
		var bp := fposmod(t * 0.4 + float(i) * 0.27, 1.0)
		var by := lerpf(bl.y - 0.02 * u, top_y + 0.02 * u, bp)
		if by > top_y:
			c.draw_circle(Vector2(lerpf(bl.x, br.x, 0.25 + 0.17 * float(i)) + sin(t * 4.0 + i) * 0.006 * u, by), 0.008 * u, Color(1, 1, 1, 0.5))
	c.draw_polyline(PackedVector2Array([gl, bl, br, gr]), Color(0.85, 0.93, 1.0, 0.9), 0.012 * u, true)
	c.draw_line(gl.lerp(bl, 0.1) + Vector2(0.03 * u, 0), gl.lerp(bl, 0.7) + Vector2(0.035 * u, 0), Color(1, 1, 1, 0.45), 0.012 * u)
	# Splash where the stream meets the water.
	var hit := Vector2(path[-1].x, top_y)
	for i in 3:
		var sp := fposmod(t * 3.0 + float(i) / 3.0, 1.0)
		c.draw_circle(hit + Vector2((float(i) - 1.0) * 0.03 * u * sp, -0.05 * u * sin(sp * PI)), 0.007 * u * (1.0 - sp), Color(light, 1.0 - sp))

# ---------- level map ----------

## 🗺 Every level: stars earned, the next one to play (glowing), the rest locked.
func _show_levels() -> void:
	var parts: Array = home._overlay(tr("🗺 Levels"), Color("3dc8ff"), true)
	parts[0].visible = true
	var body: VBoxContainer = parts[1]
	body.add_child(home._row(tr("Levels cleared"), "%d / %d" % [progress.stars.size(), WfEngine.LEVELS.size()], HomeKit.WHITE, HomeKit.LIME, true))
	body.add_child(home._row(tr("Stars"), "%d ★" % _total_stars(), HomeKit.WHITE, HomeKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for i in WfEngine.LEVELS.size():
		grid.add_child(_level_cell(i))

func _level_cell(i: int) -> Button:
	var key := str(i)
	var done: bool = progress.stars.has(key)
	var open: bool = done or i <= int(progress.level)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 92)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var second := "🔒"
	if done:
		var st := int(progress.stars[key])
		second = "★".repeat(st) + "☆".repeat(3 - st)
	elif open:
		second = "▶"
	b.text = "%d\n%s" % [i + 1, second]
	b.add_theme_font_size_override("font_size", 24)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(3)
	var cyan := Color("3dc8ff")
	sb.border_color = cyan if open else Color(1, 1, 1, 0.15)
	sb.bg_color = Color(cyan, 0.30) if i == int(progress.level) else (Color(0.06, 0.2, 0.32, 0.9) if done else Color(0.04, 0.08, 0.14, 0.9))
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.disabled = not open
	b.pressed.connect(_play_level.bind(i))
	return b

func _play_level(i: int) -> void:
	home.start_mode({"text": "Play", "key": "campaign", "action": _start.bind(i)})

# ---------- progress (cloud-saved) ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		progress.level = clampi(int(d.get("level", 0)), 0, WfEngine.LEVELS.size() - 1)
		progress.stars = d.stars if d.get("stars") is Dictionary else {}

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(progress.stars.size(), WfEngine.LEVELS.size())

## Cloud vs device (STANDARDS §18): the copy with more levels solved wins, then more stars.
func _progress_score(d: Dictionary) -> int:
	var st = d.get("stars", {})
	if not st is Dictionary:
		return 0
	var total := 0
	for k in st:
		total += int(st[k])
	return st.size() * 10000 + total

func _total_stars() -> int:
	var total := 0
	for k in progress.stars:
		total += int(progress.stars[k])
	return total

# ---------- pause / save ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Only the drawn lines are kept (a pour in progress starts again on Resume).
func _save_game() -> void:
	if not started:
		return
	var ls: Array = []
	for l in engine.lines:
		var pts: Array = []
		for p in l:
			pts.append([p.x, p.y])
		ls.append(pts)
	SaveUtil.write(SAVE_PATH, {"level": engine.level, "lines": ls, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if not d is Dictionary else tr("Level %d") % (int(d.get("level", 0)) + 1)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		_play()
		return
	_start(int(d.get("level", 0)))
	for l in d.get("lines", []):
		var pts := PackedVector2Array()
		for p in l:
			pts.append(Vector2(float(p[0]), float(p[1])))
		engine.add_line(pts)
	if bool(d.get("helped", false)):
		helped = true
		guide = _find_guide()
	_update()

func _set_skin(name_: String) -> void:
	extras.set_dark(name_ == "voodoo")
	skin = name_
	_skin_water()
	if field:
		_redraw_all()

func _current_skin() -> String:
	return skin

## A recorded sound from the shared library (silent on apps without it).
func _snd(id: String, vol: float = 0.0) -> void:
	SoundLib.play(self, id, vol)

func _sfx(n: String) -> void:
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
	home.play_now(_start.bind(8))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_start(0)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	engine.won = true
	engine.finished = true
	_finish()

func review_map() -> void:
	home.go_screen("levels")

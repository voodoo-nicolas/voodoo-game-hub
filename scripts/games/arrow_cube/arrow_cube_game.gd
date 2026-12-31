extends Control

## Arrow Cube (working title) -- arrows drawn on a 3D shape. Tap one: it slides out the way it
## points if nothing is in its way. Clear the shape. Levels, then endless shapes. No timer.
## Rules + generator: arrow_cube_engine.gd. 3D view: arrow_cube_world.gd (in a SubViewport).
## Design: GAME_DESIGN_ARROW_CUBE.md.
##
## Landing menu style: S2 Center Ring (docs/MENU_STYLES.md) -- the last two games added use
## "stickers" (mini_golf_3d) and S3 rail (hesperia).

## Recorded sounds from the shared library (knock when blocked, whoosh on exit); UI and win stay synth.
const SoundLib = preload("res://scripts/games/arrow_cube/sound_lib.gd")
const MenuStyles = preload("res://scripts/games/arrow_cube/menu_styles.gd")
const E = preload("res://scripts/games/arrow_cube/arrow_cube_engine.gd")
const World = preload("res://scripts/games/arrow_cube/arrow_cube_world.gd")
const HELP = preload("res://scripts/games/arrow_cube/arrow_cube_help.gd")
const HomeKit = preload("res://scripts/games/arrow_cube/home_kit.gd")
const Extras = preload("res://scripts/games/arrow_cube/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const I18N_PATH := "res://scripts/games/arrow_cube/arrow_cube_i18n.gd"
## Levels baked by tools/arrow_cube_bake.gd. A missing level (or a stale file) is generated
## from the same seed at runtime, so the game works without the file.
const LEVELS_PATH := "res://games/arrow_cube/levels.json"

const SAVE_PATH := "user://arrow_cube_save.json"
const PROGRESS_PATH := "user://arrow_cube_progress.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [NEW 2026-11-24] STANDARDS §18; APK-side, load() guarded
var cloud: Node = null

## Levels where a new piece first shows up -> the one line that explains it.
const INTROS := {
	25: "New: blue edges. An arrow bends over them and goes on along the next face.",
	45: "New: two-way lines. Tap near the end you want it to leave from.",
	80: "New: red stops. An arrow slides onto the stop and waits there; the stop is used up.",
	120: "New: forks. Every head needs a clear way out, then the whole fork flies.",
}
## 2026-12-12: the newer arrows get their intro on the first level that has one (they are
## sprinkled in at random, so no fixed level number). [kind check, progress flag, text]
const KIND_INTROS := [
	# 2026-12-22: every piece is explained this way now (the fixed level numbers in INTROS above no
	# longer match where the pieces start), and a level with several new pieces shows them one after another.
	["wrap", "seen_wrap", "New: blue edges. An arrow bends over them and goes on along the next face."],
	["two", "seen_two", "New: two-way lines. Tap near the end you want it to leave from."],
	["ghost", "seen_ghost", "New: ghost arrows (see-through violet). They glide straight through other arrows; only the shape's edges count."],
	["stop", "seen_stop", "New: red stops. An arrow slides onto the stop and waits there; the stop is used up."],
	["lock", "seen_lock", "New: locked arrows (gold, with a number). They stay put until that many other arrows have left the shape."],
	["pair", "seen_pair", "New: linked arrows (teal, same badge on the tail). Tap one and both leave together; both need a clear way out."],
	["ram", "seen_ram", "New: ram arrows (thick pink). A ram knocks the first arrow in its way off the shape and goes on."],
	["fork", "seen_fork", "New: forks. Every head needs a clear way out, then the whole fork flies."],
]
var _intro_queue: Array = []   # intro lines still to show on this level

var info = null
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine: E
var world: World
var view: SubViewport
var title_label: Label
var hearts_label: Control  # drawn hearts (the ♥ glyph came from a fixed-size emoji font and stayed small)
var feedback_label: Label
var undo_btn: Button
var safe_btn: Button
var remove_btn: Button
var end_dialog: ColorRect
var fail_dialog: ColorRect
var feedback_timer: Timer
var my_buttons: Array = []
var skin: String = "classic"

var mode: String = "levels"   # levels | endless
var level: int = 1
var helps_used: int = 0
var playing: bool = false
var remove_mode: bool = false
var progress: Dictionary = {}
var _baked: Array = []
var _baked_loaded: bool = false

func _ready() -> void:
	if ResourceLoader.exists(I18N_PATH):
		load(I18N_PATH).install(self)
	Orientation.lock_portrait()
	engine = E.new()
	_load_progress()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("arrow_cube", PROGRESS_PATH, _progress_score, _load_progress)
		add_child(cloud)
	_build_ui()
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 1, 2.0)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	extras = Extras.new(HomeKit)
	add_child(extras)

	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52: every 3D game died
	# ~2 s into play; off = no crash, checked on the phone 2026-12-13), so those phones go without it.
	var msaa_gpu := RenderingServer.get_video_adapter_name()
	view.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in msaa_gpu and msaa_gpu.to_int() < 700) else Viewport.MSAA_4X
	vc.add_child(view)
	world = World.new()
	view.add_child(world)
	world.tapped.connect(_on_arrow_tapped)
	world.tapped_empty.connect(_on_empty_tap)

	var touch := Control.new()
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(world.handle_input)
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bar)
	# var pause_btn := _button("⏸", _on_pause, false)
	# 2026-12-22: "⏸" is an emoji glyph, the font drew it as a blue tile (a box). Two drawn bars instead.
	var pause_btn := _button("", _on_pause, false)
	pause_btn.draw.connect(_draw_pause.bind(pause_btn))
	pause_btn.set_meta("bare", true)  # STANDARDS §19f: only Safe and Remove keep a box
	pause_btn.custom_minimum_size = Vector2(76, 64)
	bar.add_child(pause_btn)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.clip_text = true
	bar.add_child(title_label)
	hearts_label = Control.new()
	hearts_label.custom_minimum_size = Vector2(170, 64)  # owner wanted bigger hearts (were a 30 px glyph)
	hearts_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hearts_label.draw.connect(_draw_hearts)
	bar.add_child(hearts_label)

	feedback_label = Label.new()
	feedback_label.add_theme_font_size_override("font_size", 23)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.custom_minimum_size = Vector2(0, 70)
	root.add_child(feedback_label)

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(gap)

	var row_margin := MarginContainer.new()
	row_margin.add_theme_constant_override("margin_bottom", 30)
	row_margin.add_theme_constant_override("margin_left", 12)
	row_margin.add_theme_constant_override("margin_right", 12)
	row_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row_margin)
	var actions := HBoxContainer.new()
	action_margin = row_margin
	resized.connect(_fit_actions)
	_fit_actions()
	actions.add_theme_constant_override("separation", 10)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_margin.add_child(actions)
	undo_btn = _button(tr("↶ Undo"), _on_undo)
	undo_btn.set_meta("bare", true)
	actions.add_child(undo_btn)
	safe_btn = _button(tr("👁 Safe"), _on_safe)
	actions.add_child(safe_btn)
	# One help per game (money model, 2026-12-25): 👁 Safe stays, ✂ Remove went.
	# remove_btn = _button(tr("✂ Remove"), _on_remove)
	# actions.add_child(remove_btn)
	#actions.add_child(_button("⟲", world.reset_view, false))
	var view_btn := _button("⟲", world.reset_view, false)
	view_btn.set_meta("bare", true)
	actions.add_child(view_btn)

	feedback_timer = Timer.new()
	feedback_timer.one_shot = true
	feedback_timer.timeout.connect(_clear_feedback)
	add_child(feedback_timer)

	end_dialog = UI.build_dialog(tr("Cleared!"), [
		{"text": tr("Next level"), "action": _next_level},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	fail_dialog = UI.build_dialog(tr("Out of hearts"), [
		{"text": tr("↺ Try again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(fail_dialog)
	_bare_dialog(end_dialog)
	for d in [end_dialog, fail_dialog]:   # §19f: Safe has nothing to show under a result; unseen, so nothing jumps
		d.visibility_changed.connect(func(): safe_btn.modulate.a = 0.0 if end_dialog.visible or fail_dialog.visible else 1.0)
	_bare_dialog(fail_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		# Menu style (docs/MENU_STYLES.md): S2 Center Ring; colours: ice cyan on deep blue.
		# Dec-2026 audit: S13 Holo Panel (the cube stands on the projector). Was S2 Center Ring, the same
		# as Maze Paint next to it in the category, and the ring's rows sat on top of the cube.
		# "landing": "ring",
		# 2026-12-19 (§19f pass): S18 Diamond Tree. On the new Holo panel (sized to its rows) the icon
		# rail wrapped over RESUME and QUICK PLAY when a game has only four rows.
		# "landing": "holo",
		"landing": "diamond",
		"landing_style": MenuStyles,
		"title_colors": [Color("e9f6ff"), Color("27e0d0"), Color("38b6ff")],
		"landing_colors": [Color("07102a"), Color("16245a")],
		"menu_color": Color("27e0d0"),
		"help": HELP,
		"records": true,
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "gem", "play_color": Color("1fa89a"),  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"subtitle": "Turn the shape. Find the arrow with a clear way out.",
		"logo": _draw_home_logo,
		# 2026-12-22: the Diamond style never drew cfg "art"; the game draws the owner's picture itself,
		# whole, in the logo slot (_draw_landing_art), so no crop can reach its painted title.
		# "art": "res://games/arrow_cube/landing_bg.jpg",  # owner art (Gemini/ChatGPT), title painted in
		# "art_title": [0.01, 0.27],
		"modes": [
			# {"text": "▶ Levels", "sub": "500 levels · collect stars", "color": HomeKit.CYAN, "action": _start_levels},
			# [CHANGED 2026-11-24, owner] never state the level count (STANDARDS §18)
			{"text": "▶ Levels", "sub": "Collect stars", "color": HomeKit.CYAN, "action": _start_levels},
			{"text": "📋 Level Select", "sub": "Replay any level you have reached", "action": _open_level_select, "card": true},
			# (owner 2026-11-29: Endless is not in the menu; Levels flows into it after the last level)
			# {"text": "♾ Endless", "sub": "New shapes forever · after level 500", "color": HomeKit.PURPLE, "action": _start_endless},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"helps": [
			{"text": "👁 Safe", "how": "Lights up every arrow that can leave right now. That level then wins no stars and sets no records.", "action": _safe_now},
			# {"text": "✂ Remove", "how": "Pick any arrow and it's gone, even a stuck one.", "action": _remove_now},
		],
		"board": "Levels cleared",
		"board_note": "Levels cleared without a help.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "arrow_cube", "in_run": func(): return playing, "hide": [], "on_look": _apply_look})
	extras.fitted.connect(func(_w, _l): _fit_actions())
	home.track_help_button(safe_btn, tr("👁 Safe"))
	# home.track_help_button(remove_btn, tr("✂ Remove"))
	if info:
		add_child(info)
	_set_skin(skin)

## STANDARDS §19f: on a result card only the main action (the first button) keeps its box; Home and the
## "See board" button the app adds a moment later are bare words.
func _bare_dialog(dialog: Control) -> void:
	var box: VBoxContainer = null  # UI.build_dialog: overlay > centre > panel > box
	var n: Node = dialog
	for _i in 3:
		if n == null or n.get_child_count() == 0:
			return
		n = n.get_child(0)
	box = n as VBoxContainer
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
			if not first and not c.has_meta("ac_bare"):
				c.set_meta("ac_bare", true)
				HomeKit.bare_button(c, Color(0.8, 0.9, 1.0))
			first = false

func _button(text: String, action: Callable, wide: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(72, 72)
	if wide:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(action)
	my_buttons.append(b)
	return b

func _on_pause() -> void:
	home.pause()

var action_margin: MarginContainer

## On a wide window Safe and Remove were two bars half the window wide: the row keeps to 760.
func _fit_actions() -> void:
	if action_margin == null:
		return
	var side := maxf(12.0, (size.x - 760.0) * 0.5)
	action_margin.add_theme_constant_override("margin_left", int(side))
	action_margin.add_theme_constant_override("margin_right", int(side))

func _draw_pause(b: Button) -> void:
	var ink := _ink()
	var c := b.size * 0.5
	for dx in [-9.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx - 2.0, c.y - 13.0, 7.0, 26.0), ink)

func _go_home() -> void:
	home.go_home()

# ---------- looks ----------

func _set_skin(name: String) -> void:
	extras.set_dark(name == "voodoo")
	skin = "voodoo" if name == "voodoo" else "classic"
	if world:
		world.set_skin(skin)
	var ink := _ink()
	if title_label:
		title_label.add_theme_color_override("font_color", ink)
	for b in my_buttons:
		if b.has_meta("bare"):  # §19f: bare text in the ink colour, no box
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(fc, ink)
			b.add_theme_color_override("font_disabled_color", Color(ink, 0.35))
			continue
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, _btn_box(st))
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, Color.WHITE if skin == "classic" else Color("e9f1ff"))
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))
	if hearts_label:
		_update_hud()

## Full hearts for lives left, faint ones for lives lost; right-aligned, ~44 px each.
func _draw_hearts() -> void:
	var c := hearts_label
	var r := 11.0
	var red := Color("e03131") if skin == "classic" else Color("ff4f4f")
	var lost := Color(0.12, 0.16, 0.25, 0.22) if skin == "classic" and extras.shown() == 0 else Color(1, 1, 1, 0.18)
	var n := E.MAX_HEARTS
	var have := engine.hearts if engine else n
	for i in n:
		var cx := c.size.x - (n - i - 0.5) * r * 4.6
		var cy := c.size.y * 0.5 - 3.0
		var k := red if i < have else lost
		c.draw_circle(Vector2(cx - r * 0.95, cy), r, k)
		c.draw_circle(Vector2(cx + r * 0.95, cy), r, k)
		c.draw_colored_polygon(PackedVector2Array([Vector2(cx - r * 1.93, cy + r * 0.25),
			Vector2(cx + r * 1.93, cy + r * 0.25), Vector2(cx, cy + r * 2.3)]), k)

## Raised "key" buttons: rounded, a darker bottom lip and a soft shadow; pressed sinks the lip.
func _btn_box(st: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var face := Color("3b86e6") if skin == "classic" else Color("232a6e")
	var lip := Color("1f58a8") if skin == "classic" else Color("27e0d0")
	if st == "hover":
		face = face.lightened(0.08)
	elif st == "pressed":
		face = face.darkened(0.12)
	elif st == "disabled":
		face = Color("93aacb") if skin == "classic" else Color("1a1f4a")
		lip = Color("7d93b4") if skin == "classic" else Color("3b4590")
	sb.bg_color = face
	sb.set_corner_radius_all(22)
	sb.border_color = lip
	sb.set_border_width_all(0 if skin == "classic" else 2)
	sb.border_width_bottom = 2 if st == "pressed" else 6
	sb.shadow_color = Color(0, 0, 0, 0.22 if skin == "classic" else 0.4)
	sb.shadow_size = 0 if st == "pressed" else 6
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6 if st != "pressed" else 10
	sb.content_margin_bottom = 6
	sb.anti_aliasing = true
	return sb

func _ink_soft() -> Color:
	return Color("2c5d8f") if skin == "classic" and extras.shown() == 0 else Color(0.95, 0.88, 0.6)

const LANDING_ART := "res://games/arrow_cube/landing_bg.jpg"
var _landing_tex: Texture2D = null

## 2026-12-22 (STANDARDS §9.1): the owner's Landing picture was in the pack since 2026-11-29 but never
## drawn (a menu style only shows cfg "art" as a dimmed, cropped backdrop when asked to). It now stands
## where the code-drawn cube was: the whole picture, never cropped (its title is painted in), its
## rim faded into the Landing's blue. The drawn cube below stays as the fallback.
func _draw_landing_art(c: Control) -> bool:
	if _landing_tex == null and ResourceLoader.exists(LANDING_ART):
		_landing_tex = load(LANDING_ART)
	if _landing_tex == null:
		return false
	var ts := _landing_tex.get_size()
	var k := minf(c.size.x / ts.x, c.size.y / ts.y)
	var r := Rect2((c.size - ts * k) * 0.5, ts * k)
	var vs := get_viewport_rect().size
	if vs.x > vs.y:  # wide window: a little smaller and up, clear of the Skull Mode badge in the corner
		k *= 0.88
		r = Rect2(Vector2((c.size.x - ts.x * k) * 0.5, r.position.y), ts * k)
	c.draw_texture_rect(_landing_tex, r, false)
	var bg := Color("0c173c")
	var clear := Color(bg, 0.0)
	var f := r.size.x * 0.06
	var a := r.position - Vector2(1, 1)
	var b := r.end + Vector2(1, 1)
	for q in [[a, Vector2(b.x, a.y), Vector2(b.x, a.y + f), Vector2(a.x, a.y + f)],
			[Vector2(a.x, b.y), b, Vector2(b.x, b.y - f), Vector2(a.x, b.y - f)],
			[a, Vector2(a.x, b.y), Vector2(a.x + f, b.y), Vector2(a.x + f, a.y)],
			[Vector2(b.x, a.y), b, Vector2(b.x - f, b.y), Vector2(b.x - f, a.y)]]:
		c.draw_polygon(PackedVector2Array(q), PackedColorArray([bg, bg, clear, clear]))
	return true

## An isometric cube with two arrows on it (one bends over the edge).
func _draw_home_logo(c: Control) -> void:
	if _draw_landing_art(c):
		return
	var s := minf(c.size.y * 0.36, 70.0)
	var o := c.size / 2.0 + Vector2(0, s * 0.5)        # bottom-front corner
	var up := Vector2(0, -s)
	var r := Vector2(s * 0.866, -s * 0.5)               # along the right face
	var l := Vector2(-s * 0.866, -s * 0.5)              # along the left face
	var top := PackedVector2Array([o + up, o + up + r, o + up + r + l, o + up + l])
	var left := PackedVector2Array([o, o + l, o + l + up, o + up])
	var right := PackedVector2Array([o, o + r, o + r + up, o + up])
	c.draw_colored_polygon(top, Color("2a3a86"))
	c.draw_colored_polygon(left, Color("16245a"))
	c.draw_colored_polygon(right, Color("1d2f70"))
	for poly in [top, left, right]:
		var pts: PackedVector2Array = poly.duplicate()
		pts.append(poly[0])
		c.draw_polyline(pts, Color(HomeKit.CYAN, 0.7), 2.0, true)
	# pink: across the top face; gold: along the top, over the edge, down the right face
	var a0 := o + up + l * 0.75 + r * 0.25
	var a1 := o + up + l * 0.75 + r * 0.8
	c.draw_line(a0, a1, HomeKit.PINK, 5.0, true)
	_logo_head(c, a1, r.normalized(), HomeKit.PINK)
	var b0 := o + up + l * 0.3 + r * 0.2
	var b1 := o + up + r * 0.2
	var b2 := b1 - up * 0.65
	c.draw_polyline(PackedVector2Array([b0, b1, b2]), HomeKit.GOLD, 5.0, true)
	_logo_head(c, b2, Vector2.DOWN, HomeKit.GOLD)

func _logo_head(c: Control, tip: Vector2, d: Vector2, col: Color) -> void:
	var side := Vector2(-d.y, d.x) * 9.0
	c.draw_colored_polygon(PackedVector2Array([tip + d * 6.0, tip - d * 10.0 + side, tip - d * 10.0 - side]), col)

# ---------- levels ----------

func _level_data(lv: int) -> Dictionary:
	if not _baked_loaded:
		_baked_loaded = true
		if FileAccess.file_exists(LEVELS_PATH):
			var d = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
			if d is Dictionary and int(d.get("gen", 0)) == E.GEN_VERSION and d.get("levels") is Array:
				_baked = d.levels
	if lv >= 1 and lv <= _baked.size() and _baked[lv - 1] is Dictionary:
		return _baked[lv - 1]
	return {}

func _load_level(lv: int) -> void:
	var d := _level_data(lv)
	if d.is_empty() or not engine.load_dict(d):
		engine.load_level(lv)
	engine.level_no = lv

func _start_levels() -> void:
	if _endless_open():
		_start_endless()
		return
	mode = "levels"
	_start_level(clampi(int(progress.get("next", 1)), 1, E.LEVEL_COUNT))

func _endless_open() -> bool:
	return progress.stars.has(str(E.LEVEL_COUNT)) or bool(progress.get("last_done", false))

func _start_endless() -> void:
	if not _endless_open():
		_start_levels()
		_feedback(tr("Endless opens after level %d. Here's your next level.") % E.LEVEL_COUNT, _ink_soft(), 4.0)
		return
	mode = "endless"
	_start_level(E.LEVEL_COUNT + int(progress.get("endless", 0)) + 1)

func _start_level(lv: int) -> void:
	level = lv
	SaveUtil.delete(SAVE_PATH)
	_load_level(lv)
	if info and info.has_method("level_start"):  # Dec-2026 audit, STANDARDS §6b: fails per level decide the win show
		info.level_start(lv)
	helps_used = 0
	_begin_play()
	_clear_feedback()
	if lv == 1 and int(progress.stars.get("1", 0)) == 0:
		_feedback(tr("Tap an arrow with a clear way out. Drag to turn the shape."), _ink_soft(), 0.0)
	# elif INTROS.has(lv) and mode == "levels":
	# 	_feedback(tr(INTROS[lv]), _ink_soft(), 7.0)
	else:
		_kind_intro()

## Which new pieces this level holds: wrap edges, stops, or an arrow kind.
func _level_has(what: String) -> bool:
	if what == "wrap":
		return not engine.wraps.is_empty()
	if what == "stop":
		return not engine.stops.is_empty()
	for a in engine.arrows:
		if (what == "lock" and int(a.get("wait", 0)) > 0) or str(a.kind) == what:
			return true
	return false

func _kind_intro() -> void:
	_intro_queue.clear()
	var changed := false
	for ki in KIND_INTROS:
		if progress.get(ki[1], false) or not _level_has(ki[0]):
			continue
		progress[ki[1]] = true
		changed = true
		_intro_queue.append(ki[2])
	if changed:
		_save_progress()
	_next_intro()

func _next_intro() -> void:
	if _intro_queue.is_empty():
		return
	_feedback(tr(str(_intro_queue.pop_front())), _ink_soft(), 7.0)

func _begin_play() -> void:
	playing = true
	remove_mode = false
	end_dialog.visible = false
	fail_dialog.visible = false
	world.interactive = true
	world.show_level(engine)
	_update_hud()
	_save_game()

func _restart() -> void:
	_start_level(level)

func _next_level() -> void:
	if mode == "levels" and level >= E.LEVEL_COUNT:
		_start_endless()
	else:
		_start_level(level + 1)

func _update_hud() -> void:
	if mode == "endless":
		title_label.text = tr("Endless %d") % (level - E.LEVEL_COUNT)
	else:
		title_label.text = tr("Level %d") % level
	hearts_label.queue_redraw()
	undo_btn.disabled = engine.history.is_empty()

# ---------- play ----------

func _on_arrow_tapped(id: int, head: int) -> void:
	if not playing:
		return
	world.clear_highlight()
	var a := engine.arrow_by_id(id)
	if a.is_empty():
		return
	if remove_mode:
		remove_mode = false
		if engine.pluck(id):
			world.clear_blocked()
			world.fly_away(id, int(a.heads[0].dir))
			_sfx("powerup")
			_clear_feedback()
			_after_move()
		return
	var before := a.duplicate(true)
	# 2026-12-22: a move can take several arrows (a linked pair, or a ram and the arrow it knocks off):
	# keep a copy of each as it was, for the view.
	var was := {}
	var plan := engine.preview(id, head)
	for i in plan.get("ids", []) + plan.get("rammed", []):
		was[int(i)] = engine.arrow_by_id(int(i)).duplicate(true)
	var r := engine.tap(id, head)
	if not r.moved:
		var path: Array = []
		for p in r.paths:
			path += p
		world.bump(id, int(a.heads[clampi(head, 0, a.heads.size() - 1)].dir), path)
		# world.mark_blocked(id)  # owner 2026-12-12: the arrow itself turns red
		world.mark_blocked(r.get("ids", [id]))  # a linked pair turns red together
		if r.get("locked", false):
			_feedback(tr("Locked: %d more arrows must leave first.") % int(a.get("wait", 0)), _ink_soft(), 3.0)
		SoundLib.play(self, "impact/wood_light", -2.0)  # blocked: it knocks into another arrow
		_buzz(40)
		_update_hud()
		_save_game()
		if engine.lost():
			_on_lost()
		return
	world.clear_blocked()
	if r.result == "exit":
		for b in r.get("rammed", []):  # knocked off by a ram: flies the way the ram was going
			world.fly_away(int(b), int(before.heads[0].dir))
			if info:
				info.add("Arrows cleared")
		if before.kind == E.KIND_FORK:
			world.fly_away(id, int(r.get("dir", a.heads[0].dir)))
		elif r.get("ids", []).size() > 1:  # a linked pair: both slide off
			for i in r.ids.size():
				var w: Dictionary = was.get(int(r.ids[i]), {})
				if not w.is_empty():
					world.slither(w, 0, r.paths[i], int(r.dirs[i]), true)
			if info:
				info.add("Arrows cleared")
		else:  # snake move: slides along its bends and off the edge
			world.slither(before, int(r.head), r.paths[0], int(r.get("dir", before.heads[0].dir)), true)
		SoundLib.play(self, "sword/swing_dagger", -10.0)  # whooshes off the shape
		_buzz(12)
		if info:
			info.add("Arrows cleared")
	else:
		world.slither(before, int(r.head), r.paths[0], int(r.dir), false)
		_sfx("tick")
	_after_move()

func _on_empty_tap() -> void:
	if remove_mode:
		_feedback(tr("Tap the arrow you want gone."), _ink_soft(), 0.0)

func _after_move() -> void:
	world.sync_arrows()
	_update_hud()
	if engine.won():
		_on_won()
		return
	_save_game()
	if not engine.any_move():
		_feedback(tr("No arrow can move. Undo ↶ a step."), _ink_soft(), 0.0)
	elif feedback_timer.is_stopped() and not remove_mode and level != 1:
		_clear_feedback()

func _on_undo() -> void:
	if playing and engine.undo():
		_sfx("back")
		world.clear_highlight()
		world.clear_blocked()
		world.sync_arrows()
		_clear_feedback()
		_update_hud()
		_save_game()

func _on_safe() -> void:
	home.try_help(_safe_now)

func _on_remove() -> void:
	home.try_help(_remove_now)

## 👁 help (STANDARDS §17): every arrow that can leave now glows; if none can, the solver's
## next move glows. Nothing is moved.
func _safe_now() -> bool:
	if not playing or engine.won():
		return false
	var ids := engine.free_arrows()
	if ids.is_empty():
		var m := engine.solve_first(3000)
		if m.is_empty() or int(m[0]) < 0:
			return false
		ids = [int(m[0])]
	world.set_highlight(ids, world.col("safe"))
	helps_used += 1
	_sfx("powerup")
	_save_game()
	return true

## ✂ help: the next arrow tapped is removed.
func _remove_now() -> bool:
	if not playing or engine.won():
		return false
	remove_mode = true
	helps_used += 1
	_feedback(tr("Tap the arrow you want gone."), _ink_soft(), 0.0)
	return true

# ---------- end of level ----------

## 3 = no bump, no help; 2 = one bump or one help; 1 = cleared.
func _stars() -> int:
	if engine.bumps == 0 and helps_used == 0:
		return 3
	if engine.bumps + helps_used <= 1:
		return 2
	return 1

func _on_won() -> void:
	playing = false
	world.interactive = false
	world.celebrate()
	_sfx("win")
	SaveUtil.delete(SAVE_PATH)
	if helps_used > 0:   # one rule for everybody: it opens the next level, no stars and no records
		if mode == "levels":
			progress.next = maxi(int(progress.next), mini(level + 1, E.LEVEL_COUNT))
			if level >= E.LEVEL_COUNT:
				progress["last_done"] = true
		else:
			progress.endless = maxi(int(progress.get("endless", 0)), level - E.LEVEL_COUNT)
		_save_progress()
		_end_soon(tr("Solved with a help: no stars and no records."))
		return
	var stars := _stars()
	var note := "★".repeat(stars) + "☆".repeat(3 - stars)
	if mode == "levels":
		var key := str(level)
		progress.stars[key] = maxi(int(progress.stars.get(key, 0)), stars)
		progress.next = maxi(int(progress.next), mini(level + 1, E.LEVEL_COUNT))
	else:
		progress.endless = maxi(int(progress.get("endless", 0)), level - E.LEVEL_COUNT)
		note = tr("Endless %d cleared") % (level - E.LEVEL_COUNT)
	_save_progress()
	if info:
		info.add("Wins")
		if mode == "levels":
			info.high("Levels cleared", progress.stars.size())
			info.high("Highest level", level)
			info.high("Total stars", _total_stars())
			info.high("3-star levels", _count_stars(3))
		else:
			info.high("Endless cleared", int(progress.endless))
		info.celebrate(tr("Cleared!"))
	_end_soon(note)

func _end_soon(note: String) -> void:
	end_dialog.get_meta("message_label").text = note
	await get_tree().create_timer(0.9, false).timeout
	if not playing:
		end_dialog.visible = true

func _on_lost() -> void:
	playing = false
	world.interactive = false
	SaveUtil.delete(SAVE_PATH)
	if info:
		info.add("Losses")
		if info.has_method("fail"):  # §6b: one failed try of this level
			info.fail()
	fail_dialog.get_meta("message_label").text = tr("Every bump cost a heart. Try the level again.")
	fail_dialog.visible = true

func _total_stars() -> int:
	var t := 0
	for k in progress.stars:
		t += int(progress.stars[k])
	return t

func _count_stars(at_least: int) -> int:
	var t := 0
	for k in progress.stars:
		if int(progress.stars[k]) >= at_least:
			t += 1
	return t

# ---------- feedback ----------

## `secs` 0 keeps the text until something replaces it.
func _feedback(text: String, c: Color, secs: float = 3.0) -> void:
	feedback_label.text = text
	feedback_label.add_theme_color_override("font_color", c)
	feedback_timer.stop()
	if secs > 0.0:
		feedback_timer.start(secs)

func _clear_feedback() -> void:
	feedback_label.text = ""
	if not _intro_queue.is_empty() and playing:  # the next new piece of this level
		_next_intro()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _buzz(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(ms)

# ---------- save / progress ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	progress = d if d is Dictionary else {}
	if not progress.get("stars") is Dictionary:
		progress.stars = {}
	if not progress.has("next"):
		progress.next = 1

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(_cloud_cleared(), E.LEVEL_COUNT)

func _cloud_cleared() -> int:
	var n := 0
	for k in progress.stars:
		if int(progress.stars[k]) > 0 and int(k) <= E.LEVEL_COUNT:
			n += 1
	return n

## Cloud vs device (STANDARDS §18): the copy with more levels cleared (Endless too), then stars.
func _progress_score(d: Dictionary) -> int:
	var st = d.get("stars", {})
	var n := 0
	if st is Dictionary:
		for k in st:
			if int(st[k]) > 0:
				n += 4 + int(st[k])
	return n + int(d.get("endless", 0)) * 4

# ---------- level select [NEW 2026-11-24, owner: replay without losing progress] ----------

func _open_level_select() -> void:
	var parts: Array = home.card("📋 Level Select")
	var body: VBoxContainer = parts[1]
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for n in range(1, clampi(int(progress.get("next", 1)), 1, E.LEVEL_COUNT) + 1):
		var b := Button.new()
		var st := int(progress.stars.get(str(n), 0))
		#b.text = str(n) if st == 0 else "%d<line break>%s" % [n, "★".repeat(st)]  (a real line break inside the string: CR+LF on Windows)
		b.text = str(n) if st == 0 else "%d\n%s" % [n, "★".repeat(st)]
		b.custom_minimum_size = Vector2(0, 70)
		HomeKit.bare_button(b, HomeKit.BUTTON)  # STANDARDS §19f: bare level numbers with their stars, no grid of boxes
		b.add_theme_color_override("font_color", Color.WHITE if st > 0 else Color(1, 1, 1, 0.75))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick_level.bind(n, parts[0]))
		grid.add_child(b)
	home.show_card(parts[0])

func _pick_level(n: int, card: Control) -> void:
	home.close_card(card)
	SaveUtil.delete(SAVE_PATH)
	home.play_now(_start_level.bind(n))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if engine == null or not playing or engine.won():
		return
	var d := engine.to_save()
	d["mode"] = mode
	d["helps"] = helps_used
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	var lv := int(d.get("level", 1))
	if str(d.get("mode", "levels")) == "endless":
		return tr("Endless %d") % (lv - E.LEVEL_COUNT)
	return tr("Level %d") % lv

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_save(d):
		_start_levels()
		return
	mode = str(d.get("mode", "levels"))
	level = engine.level_no
	helps_used = int(d.get("helps", 0))
	_begin_play()

# ---------- review (tools/box_steps.json: `hub.py boxes arrow_cube` opens these screens) ----------

func review_play() -> void:
	home.play_now(_start_level.bind(32))

func review_win() -> void:
	engine.arrows.clear()
	engine.occ.clear()
	_on_won()

func review_lose() -> void:
	_start_level(32)
	engine.hearts = 0
	_update_hud()
	_on_lost()

## Dark words on the bright view, light ones on Skull mode and the subscribers' backgrounds.
func _ink() -> Color:
	return Color("1f2a3a") if skin == "classic" and extras.shown() == 0 else Color.WHITE

## A subscriber's background shows through the 3D view.
func _apply_look() -> void:
	if view:
		view.transparent_bg = extras.shown() > 0
		_set_skin(skin)

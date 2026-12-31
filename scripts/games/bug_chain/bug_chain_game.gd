extends Control

## Bug Chain: chains of coloured beetles crawl along garden paths toward a
## pit. Slide the bug launcher along the bottom rail and fire bugs straight
## up into a chain: three or more of a colour touching pop. Gaps whose edges
## match pull back together for chain reactions. Rules: bug_chain_engine.gd;
## art: bug_chain_art.gd (all drawn in code).

const E = preload("res://scripts/games/bug_chain/bug_chain_engine.gd")
const Art = preload("res://scripts/games/bug_chain/bug_chain_art.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Landing menu style: S1 Corner Ghost (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/bug_chain/menu_styles.gd")
const HomeKit = preload("res://scripts/games/bug_chain/home_kit.gd")
const SoundLib = preload("res://scripts/games/bug_chain/sound_lib.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
const HELP := preload("res://scripts/games/bug_chain/bug_chain_help.gd")
const SAVE_PATH := "user://bug_chain_save.json"
const PREFS_PATH := "user://bug_chain_prefs.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [NEW 2026-11-24] STANDARDS §18; APK-side, load() guarded
var cloud: Node = null
const ART_DIR := "user://bug_chain_art/"
const ART_VERSION := 1

const DIFFS := ["Easy", "Normal", "Hard"]
const SHAPE_NAMES := {"meadow": "Meadow", "spiral": "Snail Shell", "zigzag": "Zigzag",
	"hook": "Horseshoe", "wave": "Creek", "twin": "Two Trails"}
const START_LIVES := 3
const MAX_LIVES := 5
const LIFE_EVERY := 25000
const RELOAD := 0.22
const POWER_ICONS := {E.P_BOMB: "💣", E.P_SLOW: "⏳", E.P_REVERSE: "⏪", E.P_RAINBOW: "🌈"}

const LOOK_PATH := "user://bug_chain_look.json"
## Launchers a subscriber can pick (looks only): body, upper half, outline, veins; the body is the neon edge in Skull mode.
const PADS := [["Leaf", Color("2a7326"), Color("4fa43f"), Color("174413"), Color("1d4f1a")],
	["Golden", Color("c98a12"), Color("ffd24a"), Color("6e4706"), Color("8a5c0a")],
	["Berry", Color("a02c78"), Color("f07ac0"), Color("571040"), Color("701a54")]]
var pad := 0              # ⚙ Options (subscribers)
var retrying := false     # a life was just lost: the same level comes next, not the one after it
var win_dialog: Control   # level cleared / campaign won
var root_box: BoxContainer
var side_box: VBoxContainer  # wide only: the bar and the level line
var bar_part: Control
var info_part: Control
var board_part: Control

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var rng := RandomNumberGenerator.new()
var prefs: Dictionary = {}
var skin := "classic"
var bugs: Array = []  # [colour][frame] textures for the current skin
var logo_bugs: Array = []  # Classic set for the Landing logo
var disc_tex: Texture2D
var dot_tex: Texture2D
var grass_tex: Texture2D
var ring_tex: Texture2D
var vig_tex: Texture2D
var fall_tex: Texture2D
var voodoo_script = null
# Look pass (2026-11-25): visual-only state, never saved, never read by the rules.
var rings: Array = []  # [pos, age, life, colour, size] pop / bomb shockwaves (field units)
var motes: Array = []  # [pos, vel, phase] drifting pollen / fireflies (field units)
var deco: Array = []  # [pos, kind, colour, size] flowers / pebbles on the backdrop (pixels)
var pebbles: Array = []  # [pos, r, colour] along path edges (board pixels)
var recoil := 0.0
var t_anim := 0.0
var score_shown := -1

var mode := "campaign"  # "campaign" / "endless"
var diff := 1
var level := 1
var lives := START_LIVES
var next_life := LIFE_EVERY
var started := false
var over := false
var between := false  # level cleared / lost, waiting for the next one
var cur := 0
var nxt := 0
var shooter_x := 50.0
var reload := 0.0
var dragging := false
var drag_from := Vector2.ZERO
var drag_moved := 0.0
var key_dir := 0.0
var bits: Array = []  # [pos, vel, colour, life] in field units
var floats: Array = []  # [pos, text, colour, life]
var danger_t := 0.0
var flash := 0.0
var result_sent := false
var run_levels := 0
var run_chain := 0

var board: Control
var backdrop: Control
var score_label: Label
var info_label: Label
var end_dialog: Control
var _geo_key := ""
var _paths: Array = []  # screen-space points per track

func _ready() -> void:
	preload("res://scripts/games/bug_chain/bug_chain_i18n.gd").install(self)
	Orientation.lock_portrait()
	rng.randomize()
	engine = E.new()
	var p = SaveUtil.read(PREFS_PATH)
	prefs = p if p is Dictionary else {}
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("bug_chain", PREFS_PATH, _progress_score, _reload_prefs)
		add_child(cloud)
	diff = clampi(int(prefs.get("diff", 1)), 0, 2)
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		pad = clampi(int(look.get("pad", 0)), 0, PADS.size() - 1)
	if ResourceLoader.exists(VOODOO_PATH):
		voodoo_script = load(VOODOO_PATH)
	disc_tex = Art.disc()
	dot_tex = Art.dot()
	ring_tex = Art.ring()
	vig_tex = Art.vignette()
	fall_tex = Art.fall()
	for i in 22:
		motes.append([Vector2(rng.randf_range(0, E.FIELD.x), rng.randf_range(0, E.FIELD_H)),
			Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-2.5, -0.6)), rng.randf_range(0, TAU)])
	# Made before the UI: the Landing logo draws once, so its textures must exist first.
	logo_bugs = _load_bugs(false)
	bugs = logo_bugs
	_build_ui()
	_play_music()
	_start_level(1)
	started = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and not over and not between and home:
			home.pause()

# ---------- UI ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var root := BoxContainer.new()
	root.vertical = true
	root_box = root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 4)
	add_child(root)
	side_box = VBoxContainer.new()
	side_box.alignment = BoxContainer.ALIGNMENT_CENTER
	side_box.add_theme_constant_override("separation", 18)
	side_box.visible = false
	root.add_child(side_box)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 16)
	top.add_theme_constant_override("margin_left", 12)
	top.add_theme_constant_override("margin_right", 12)
	root.add_child(top)
	bar_part = top
	# HUD sits on a soft glass panel (look pass): score, pause and help read as one unit.
	# (2026-12-24: the panel is see-through now, §19f; the text has its own outline)
	var hud := PanelContainer.new()
	hud.name = "HudPanel"
	hud.add_theme_stylebox_override("panel", _hud_box(Color(0.05, 0.08, 0.04, 0.42), 22))
	top.add_child(hud)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	hud.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(72, 60)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 34)
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var even := Control.new()   # as wide as ⏸, so the score stays in the middle
	even.custom_minimum_size = Vector2(72, 60)
	bar.add_child(even)

	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 20)
	info_label.add_theme_constant_override("outline_size", 6)
	info_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pill := PanelContainer.new()
	pill.name = "InfoPill"
	pill.size_flags_horizontal = Control.SIZE_FILL
	pill.add_theme_stylebox_override("panel", _hud_box(Color(0, 0, 0, 0.32), 16))
	pill.add_child(info_label)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 12)
	pm.add_theme_constant_override("margin_right", 12)
	pm.add_child(pill)
	root.add_child(pm)
	info_part = pm

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(_on_board_resized)
	board.clip_contents = true
	var bm := MarginContainer.new()
	bm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bm.add_theme_constant_override("margin_bottom", 10)
	bm.add_child(board)
	root.add_child(bm)
	board_part = bm
	# The board's backdrop sits behind everything (grass / dark), under the bars too.
	var back := Control.new()
	backdrop = back
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.draw.connect(_draw_backdrop.bind(back))
	back.resized.connect(back.queue_redraw)
	add_child(back)
	move_child(back, 0)

	win_dialog = UI.build_dialog("", [
		{"text": tr("▶ Next level"), "action": _on_dialog_main},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(win_dialog)
	HomeKit.bare_button(win_dialog.find_children("*", "Button", true, false)[1], Color.WHITE)
	end_dialog = UI.build_dialog(tr("Game over!"), [
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	_find_over_buttons()
	_bare_dialog()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S1 Corner Ghost; colours complementary yellow/violet.
		"landing": "ghost",
		"landing_style": MenuStyles,
		"title_font": "res://games/bug_chain/title.ttf",
		"title_colors": [Color("ffd83c"), Color("7a4cff")],
		"landing_colors": [Color("0e0a1a"), Color("22163a")],
		"menu_color": Color("ffd83c"),
		"help": HELP,
		"info": info,
		"play_look": "leaf", "play_color": Color("f0932b"),  # STANDARDS §9.8a
		"accent": Color("ff5a4a"),
		"subtitle": "Fire bugs into the crawling chain. Three of a colour pop. Keep them out of the pit!",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🌿 Campaign", "sub": "Garden paths, harder and harder", "action": _new_campaign},
			{"text": "♾ Endless", "sub": "Wave after wave, faster and faster", "action": _new_endless},
		],
		"play": [
			{"text": "📋 Level Select", "sub": "Replay any level you have reached", "action": _open_level_select, "card": true, "after": true},
		],
		"extra": _add_extra,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_pad_options,
		# until 2026-12-24 there were two helps:
		#	{"text": "⏪ Push the chains back", "how": "Every chain crawls backwards for a few seconds."}
		#	{"text": "💣 Blast the front bugs", "how": "The 8 bugs nearest each pit pop."}
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After your last life, you get one more and start the same level again. Once a game. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
		"board_note": "Points from popping bugs, chain reactions and level bonuses, in one game.",
	})
	add_child(home)
	resized.connect(_layout)
	_layout()
	if info:
		add_child(info)

## Tall: bar, level line and garden under each other. Wide (2026-12-24): the garden takes the whole height
## and the rest stands in a column left of it.
func _layout() -> void:
	var wide := size.x > size.y * 1.1
	root_box.vertical = not wide
	side_box.visible = wide
	side_box.custom_minimum_size.x = clampf(size.x * 0.3, 270.0, 440.0) if wide else 0.0
	var to: Node = side_box if wide else root_box
	for c in [bar_part, info_part]:
		if (c as Node).get_parent() != to:
			(c as Node).get_parent().remove_child(c)
			to.add_child(c)
	if not wide:
		var order: Array = [side_box, bar_part, info_part, board_part]
		for i in order.size():
			root_box.move_child(order[i], i)
	board_part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_geo_key = ""
	board.queue_redraw()

func _add_extra(box: Control) -> void:
	box.add_child(home.section("Difficulty"))
	box.add_child(home.choice_row(DIFFS, diff, _pick_diff))

func _pick_diff(i: int) -> void:
	diff = i
	prefs["diff"] = i
	SaveUtil.write(PREFS_PATH, prefs)

func _on_board_resized() -> void:
	_geo_key = ""
	board.queue_redraw()

func _hud_box(col: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

## Restyle the HUD panels for the skin (Classic: leafy glass; Voodoo: violet glass with a neon edge).
func _skin_hud() -> void:
	var hud = find_child("HudPanel", true, false)
	var pill = find_child("InfoPill", true, false)
	if hud or pill:   # §19f: no plates behind the text (they were soft glass until 2026-12-24)
		for p in [hud, pill]:
			if p:
				var clear := StyleBoxEmpty.new()
				clear.set_content_margin_all(8)
				p.add_theme_stylebox_override("panel", clear)
		return
	if hud:
		var sb := _hud_box(Color(0.05, 0.08, 0.04, 0.42) if not _voodoo() else Color(0.08, 0.04, 0.16, 0.7), 22)
		if _voodoo():
			sb.border_width_bottom = 2
			sb.border_color = Color(HomeKit.PURPLE, 0.6)
		hud.add_theme_stylebox_override("panel", sb)
	if pill:
		pill.add_theme_stylebox_override("panel", _hud_box(Color(0, 0, 0, 0.32) if not _voodoo() else Color(0.1, 0.05, 0.2, 0.6), 16))

## Score label bumps when the score climbs (purely visual).
func _bump_score() -> void:
	if score_shown >= 0 and engine.score > score_shown and score_label.is_inside_tree():
		score_label.pivot_offset = score_label.size / 2.0
		var tw := score_label.create_tween()
		tw.tween_property(score_label, "scale", Vector2(1.18, 1.18), 0.07)
		tw.tween_property(score_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	score_shown = engine.score

## Flowers and pebbles scattered on the garden (Classic) or bone dust (Voodoo); seeded, so stable.
func _make_deco(sz: Vector2) -> void:
	deco.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var petals := [Color("fff6e8"), Color("ffd2e6"), Color("ffe36b"), Color("c9b8ff"), Color("ff9e7a")]
	for i in int(sz.x * sz.y / 9000.0):
		var p := Vector2(r.randf() * sz.x, r.randf() * sz.y)
		var kind := r.randi_range(0, 4)
		deco.append([p, kind, petals[r.randi_range(0, petals.size() - 1)], r.randf_range(5.0, 9.0)])

# ---------- art ----------

## Bug textures for a skin: built once, then kept as PNGs in user://.
func _load_bugs(voodoo: bool) -> Array:
	var out: Array = []
	var pal: Array = Art.VOODOO if voodoo else Art.CLASSIC
	DirAccess.make_dir_recursive_absolute(ART_DIR)
	for i in pal.size():
		var frames: Array = []
		for f in 2:
			var path := ART_DIR + "v%d_%s_%d_%d.png" % [ART_VERSION, "voodoo" if voodoo else "classic", i, f]
			var tex: Texture2D = null
			if FileAccess.file_exists(path):
				var img := Image.load_from_file(path)
				if img and img.get_width() == Art.SIZE:
					tex = ImageTexture.create_from_image(img)
			if tex == null:
				var made: ImageTexture = Art.bug(pal[i], i, f, voodoo)
				made.get_image().save_png(path)
				tex = made
			frames.append(tex)
		out.append(frames)
	return out

## Look (STANDARDS §9): "classic" = garden beetles on grass and a dirt path
## (default); "voodoo" = neon beetles on black, a skull for each pit.
func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	bugs = _load_bugs(skin == "voodoo")
	if skin == "classic" and grass_tex == null:
		grass_tex = Art.grass()
	if backdrop:
		backdrop.queue_redraw()
	var col := Color("fff4d6") if skin == "classic" else HomeKit.WHITE
	score_label.add_theme_color_override("font_color", col)
	info_label.add_theme_color_override("font_color", col.darkened(0.08))
	_skin_hud()
	_geo_key = ""
	if board:
		board.queue_redraw()

func _voodoo() -> bool:
	return skin == "voodoo"

func _bug_color(c: int) -> Color:
	var pal: Array = Art.VOODOO if _voodoo() else Art.CLASSIC
	return pal[c % pal.size()] if c >= 0 else Color.WHITE

# ---------- game flow ----------

func _new_campaign() -> void:
	SaveUtil.delete(SAVE_PATH)
	_new_run("campaign", clampi(_reached(), 1, E.CAMPAIGN_LEVELS))

func _new_endless() -> void:
	SaveUtil.delete(SAVE_PATH)
	_new_run("endless", 1)

func _new_run(m: String, first: int) -> void:
	mode = m
	lives = START_LIVES
	engine.score = 0
	next_life = LIFE_EVERY
	helped = false
	result_sent = false
	run_levels = 0
	run_chain = 0
	over = false
	if info:
		info.add("Games played")
	_start_level(first)

func _restart() -> void:
	_new_run(mode, level if mode == "campaign" else 1)

func _start_level(n: int) -> void:
	level = n
	var spec: Dictionary = E.level_spec(n, diff)
	if mode == "endless":
		spec = _endless_spec(n)
	engine.setup(spec, rng)
	started = true
	between = false
	retrying = false
	bits.clear()
	floats.clear()
	rings.clear()
	shooter_x = 50.0
	reload = 0.0
	cur = rng.randi_range(0, int(spec.colors) - 1)
	nxt = rng.randi_range(0, int(spec.colors) - 1)
	end_dialog.visible = false
	win_dialog.visible = false
	_geo_key = ""
	if info and info.has_method("level_start") and mode == "campaign":
		info.level_start(n)   # [Dec-2026 audit] STANDARDS §6b: fails on this level, read by the win show
	_update_labels()
	_float(Vector2(50, 60), tr("Level %d") % n if mode == "campaign" else tr("Wave %d") % n, Color.WHITE, 1.6)
	board.queue_redraw()

## Endless waves: random path, speed and colours climb with the wave.
func _endless_spec(n: int) -> Dictionary:
	var s: Dictionary = E.level_spec(mini(n + 4, 70), diff)
	s.n = n
	s.shape = E.SHAPES[rng.randi_range(0, E.SHAPES.size() - 1)]
	s.endless = true
	return s

func _reached() -> int:
	var r: Array = prefs.get("reached", [1, 1, 1])
	return int(r[diff]) if r.size() > diff else 1

func _set_reached(n: int) -> void:
	var r: Array = prefs.get("reached", [1, 1, 1]).duplicate()
	while r.size() < 3:
		r.append(1)
	r[diff] = maxi(int(r[diff]), mini(n, E.CAMPAIGN_LEVELS))
	prefs["reached"] = r
	SaveUtil.write(PREFS_PATH, prefs)
	if cloud:
		cloud.saved()
		cloud.report_completion(int(r[0]) + int(r[1]) + int(r[2]) - 3, 3 * E.CAMPAIGN_LEVELS)

## Cloud vs device (STANDARDS §18): the copy with more campaign levels reached wins.
func _progress_score(d: Dictionary) -> int:
	var r = d.get("reached", [1, 1, 1])
	var n := 0
	if r is Array:
		for v in r:
			n += int(v)
	return n

func _reload_prefs() -> void:
	var p = SaveUtil.read(PREFS_PATH)
	prefs = p if p is Dictionary else {}

func _update_labels() -> void:
	score_label.text = _fmt(engine.score)
	_bump_score()
	var hearts := ""
	for i in lives:
		hearts += "❤"
	var where: String = tr(SHAPE_NAMES.get(engine.spec.get("shape", "meadow"), "Meadow"))
	var lvl_txt: String = (tr("Level %d") % level) if mode == "campaign" else (tr("Wave %d") % level)
	info_label.text = "%s · %s · %s · %s   %s" % [lvl_txt, where, tr(DIFFS[diff]), tr("%d bugs left") % engine.remaining(), hearts]

static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

# ---------- input ----------

func _to_units(p: Vector2) -> Vector2:
	return (p - _origin()) / _scale()

func _on_board_input(event: InputEvent) -> void:
	if not _playing():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var u := _to_units(event.position)
		if event.pressed:
			dragging = true
			drag_from = u
			drag_moved = 0.0
			if not _near_launcher(u):
				shooter_x = clampf(u.x, E.R, E.FIELD.x - E.R)
		elif dragging:
			dragging = false
			if _near_launcher(drag_from) and drag_moved < 3.0:
				_swap()
			else:
				_fire()
	elif event is InputEventMouseMotion and dragging:
		var u := _to_units(event.position)
		drag_moved += event.relative.length() / _scale()
		if drag_moved >= 3.0 or not _near_launcher(drag_from):
			shooter_x = clampf(u.x, E.R, E.FIELD.x - E.R)

func _near_launcher(u: Vector2) -> bool:
	return u.distance_to(Vector2(shooter_x, E.RAIL_Y)) < 7.0 or u.distance_to(_next_spot()) < 6.0

func _unhandled_key_input(event: InputEvent) -> void:
	if not _playing() or not event is InputEventKey:
		return
	var k: InputEventKey = event
	if k.keycode in [KEY_LEFT, KEY_A]:
		key_dir = -1.0 if k.pressed else (0.0 if key_dir < 0 else key_dir)
	elif k.keycode in [KEY_RIGHT, KEY_D]:
		key_dir = 1.0 if k.pressed else (0.0 if key_dir > 0 else key_dir)
	elif k.pressed and not k.echo and k.keycode in [KEY_SPACE, KEY_UP, KEY_W]:
		_fire()
	elif k.pressed and not k.echo and k.keycode in [KEY_X, KEY_DOWN, KEY_S]:
		_swap()

func _playing() -> bool:
	return started and not over and not between and not engine.losing

func _swap() -> void:
	var t := cur
	cur = nxt
	nxt = t
	_sfx("toggle")
	board.queue_redraw()

func _fire() -> void:
	if reload > 0.0 or engine.shots.size() >= 2:
		return
	engine.fire(shooter_x, cur)
	reload = RELOAD
	recoil = 1.0
	rings.append([Vector2(shooter_x, E.RAIL_Y - 4.0), 0.0, 0.25, _bug_color(cur) if cur >= 0 else Color.WHITE, 7.0])
	SoundLib.play(self, "impact/soft_medium", -4.0)
	cur = nxt
	nxt = _pick_color()

func _pick_color() -> int:
	var present: Array = engine.colors_present()
	if present.is_empty():
		return rng.randi_range(0, int(engine.spec.colors) - 1)
	return present[rng.randi_range(0, present.size() - 1)]

## A colour that left the field is swapped for one still there.
func _refresh_colors() -> void:
	var present: Array = engine.colors_present()
	if present.is_empty():
		return
	if cur != E.RAINBOW and not present.has(cur):
		cur = _pick_color()
	if not present.has(nxt):
		nxt = _pick_color()

# ---------- frame ----------

func _process(delta: float) -> void:
	if not started:
		return
	delta = minf(delta, 0.05)
	reload = maxf(0.0, reload - delta)
	flash = maxf(0.0, flash - delta)
	recoil = maxf(0.0, recoil - delta * 6.0)
	t_anim += delta
	for r in rings:
		r[1] += delta
	rings = rings.filter(func(r): return r[1] < r[2])
	for m in motes:
		m[0] += m[1] * delta
		if m[0].y < -4.0:
			m[0] = Vector2(randf() * E.FIELD.x, E.FIELD_H + 2.0)
		m[0].x = wrapf(m[0].x, -2.0, E.FIELD.x + 2.0)
	if key_dir != 0.0 and _playing():
		shooter_x = clampf(shooter_x + key_dir * 70.0 * delta, E.R, E.FIELD.x - E.R)
	if not between and not over:
		var ev: Array = engine.update(delta)
		for e in ev:
			_on_event(e)
		if not ev.is_empty():
			_refresh_colors()
			_update_labels()
		if engine.in_danger():
			danger_t -= delta
			if danger_t <= 0.0:
				danger_t = lerpf(1.0, 0.35, clampf((engine.head_frac() - E.DANGER) / (1.0 - E.DANGER), 0.0, 1.0))
				_sfx("tick")
	for b in bits:
		b[0] += b[1] * delta
		b[1].y += 60.0 * delta
		b[1] *= 1.0 - 1.5 * delta
		b[3] -= delta
	bits = bits.filter(func(b): return b[3] > 0.0)
	for f in floats:
		f[0].y -= 6.0 * delta
		f[3] -= delta
	floats = floats.filter(func(f): return f[3] > 0.0)
	if engine.score >= next_life:
		next_life += LIFE_EVERY
		if lives < MAX_LIVES:
			lives += 1
			_float(Vector2(shooter_x, E.RAIL_Y - 14.0), tr("Extra life!"), Color("ff6b8a"), 1.6)
			SoundLib.play(self, "reward/coin_plingy")
			_update_labels()
	board.queue_redraw()

func _on_event(e: Array) -> void:
	match e[0]:
		"stick":
			SoundLib.play(self, "impact/wood_light", -6.0)
		"pop":
			var at: Vector2 = e[1]
			var count: int = e[2]
			var lvl: int = e[4]
			for i in mini(count * 4, 48):
				var a := rng.randf() * TAU
				var v := Vector2(cos(a), sin(a) * 0.8 - 0.5) * rng.randf_range(14, 46)
				bits.append([at + Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 3)), v, e[3], rng.randf_range(0.45, 0.9)])
			# Sparkles (white) and a coloured shockwave; bigger for chain reactions.
			for i in 6 + 3 * int(e[4]):
				var a2 := rng.randf() * TAU
				bits.append([at, Vector2(cos(a2), sin(a2)) * rng.randf_range(30, 60), -2, rng.randf_range(0.25, 0.45)])
			rings.append([at, 0.0, 0.42, _bug_color(e[3]) if e[3] >= 0 else Color.WHITE, 12.0 + 3.0 * count + 6.0 * int(e[4])])
			if int(e[4]) > 0:
				rings.append([at, -0.08, 0.5, Color(1, 1, 0.8), 22.0 + 6.0 * int(e[4])])
			SoundLib.play(self, "impact/glass_light", -2.0)
			var pts: int = count * 10 * (lvl + 1) + (50 * lvl if lvl > 0 else 0)
			_float(at, "+%d" % pts, Color("fff3b0"), 0.9)
			if lvl > 0:
				run_chain = maxi(run_chain, lvl + 1)
				_float(at + Vector2(0, -7), tr("Chain ×%d!") % (lvl + 1), Color("7dff3a") if _voodoo() else Color("ffe14a"), 1.2)
				SoundLib.play(self, "reward/coin_short")
				if lvl >= 2:
					SoundLib.play(self, "voice/combo", -4.0)
		"power":
			var at2: Vector2 = e[2]
			match e[1]:
				E.P_BOMB:
					flash = 0.18
					rings.append([at2, 0.0, 0.5, Color("ffae2b"), E.BOMB_RADIUS * 2.6])
					rings.append([at2, -0.06, 0.45, Color("fff1c0"), E.BOMB_RADIUS * 1.6])
					SoundLib.play(self, "scifi/explosion_crunch", -6.0)
					_float(at2, tr("Boom!"), Color("ffae2b"), 1.0)
				E.P_SLOW:
					SoundLib.play(self, "reward/powerup", -3.0)
					_float(at2, tr("Slow down!"), Color("7fd4ff"), 1.4)
				E.P_REVERSE:
					SoundLib.play(self, "reward/powerup", -3.0)
					_float(at2, tr("Back up!"), Color("b88cff"), 1.4)
				E.P_RAINBOW:
					SoundLib.play(self, "reward/powerup", -3.0)
					_float(at2, tr("Rainbow bug!"), Color("ff7ad9"), 1.4)
					cur = E.RAINBOW
		"pit":
			SoundLib.play(self, "scifi/slime", -4.0)
			_float(Vector2(50, 60), tr("Into the pit!"), Color("ff5a5a"), 1.6)
		"lost":
			_level_lost()
		"cleared":
			_level_cleared()

func _float(at: Vector2, text: String, col: Color, life: float) -> void:
	floats.append([at, text, col, life, life])

func _level_cleared() -> void:
	between = true
	run_levels += 1
	# Bonus: a flat 1000, more for lives in hand and for later levels.
	var bonus := 1000 + 250 * maxi(0, lives - 1) + 20 * level
	engine.score += bonus
	_update_labels()
	# Confetti of shell flakes from the top (visual only).
	for i in 70:
		bits.append([Vector2(rng.randf_range(4, E.FIELD.x - 4), rng.randf_range(-6, 20)),
			Vector2(rng.randf_range(-20, 20), rng.randf_range(-10, 30)), rng.randi_range(0, 5), rng.randf_range(1.0, 1.8)])
	rings.append([Vector2(50, 70), 0.0, 0.7, Color("fff3b0"), 90.0])
	SoundLib.play(self, "jingles/win_succeeded", -4.0)
	var msg := (tr("Level %d cleared!") % level) if mode == "campaign" else (tr("Wave %d cleared!") % level)
	msg += "\n" + tr("Bonus: +%s") % _fmt(bonus) + "\n" + tr("Score: %s") % _fmt(engine.score)
	if info and not helped:   # a game with a Continue changes no record
		info.add("Levels cleared")
		info.add("Bugs popped", engine.popped)
		info.high("Longest chain reaction", engine.best_chain + 1)
		info.high("Best score", engine.score)
	if mode == "campaign":
		_set_reached(level + 1)
		if info and not helped:
			info.high("Highest level", level)
		if level >= E.CAMPAIGN_LEVELS:
			_campaign_won()
			return
		if info:
			info.celebrate(tr("Level %d cleared!") % level)   # [Dec-2026 audit] §6b: big show only after > 5 fails here
	else:
		if info and not helped:
			info.high("Most endless waves", level)
	_show_dialog(msg, "▶ Next level")
	_save_game()

func _campaign_won() -> void:
	over = true
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("You cleared every level!") + "\n" + tr("Score: %s") % _fmt(engine.score)
	if info:
		if not helped:
			info.add("Campaigns won")
		if not result_sent:
			result_sent = true
			info.result("win")
		info.celebrate(tr("Garden saved!"))
	_show_dialog(msg, "♾ Play Endless")

func _level_lost() -> void:
	lives -= 1
	retrying = true
	if info and info.has_method("fail") and mode == "campaign" and lives > 0:
		info.fail()   # [Dec-2026 audit] §6b: one failed try of this level (the last life counts via result("loss"))
	_update_labels()
	if lives <= 0:
		_game_over()
		return
	between = true
	_save_game()
	SoundLib.play(self, "jingles/lose_failed", -8.0)
	_float(Vector2(50, 70), tr("Lives left: %d") % lives, Color("ff8a8a"), 1.6)
	var tw := create_tween()
	tw.tween_interval(1.7)
	tw.tween_callback(_retry_level)

func _retry_level() -> void:
	if over:
		return
	var s: int = engine.score
	_start_level(level)
	engine.score = s
	_update_labels()

func _game_over() -> void:
	over = true
	between = true
	SaveUtil.delete(SAVE_PATH)
	_sfx("lose")
	var msg := tr("Score: %s") % _fmt(engine.score) + _helped_note()
	if info:
		info.add("Bugs popped", engine.popped)
		if not result_sent:
			result_sent = true
			info.result("loss")
		if not helped and info.high("Best score", engine.score):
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
			if not first and not c.has_meta("bc_bare"):
				c.set_meta("bc_bare", true)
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
	return not helped and over and lives <= 0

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
	over_second.visible = false
	end_dialog.visible = true

## One more life on the same level. Once a game.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	helped = true
	over = false
	lives = 1
	_start_level(level)   # keeps the score
	_sfx("powerup")
	_save_game()
	return true

# ---------- looks ----------

func _pad_look() -> Array:
	return PADS[pad] if HomeKit.full_access() else PADS[0]

func _add_pad_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Launcher"))
	var names: Array = []
	for i in PADS.size():
		names.append(PADS[i][0] if sub or i == 0 else "★ " + tr(PADS[i][0]))
	body.add_child(home.choice_row(names, pad if sub else 0, _on_pad))

func _on_pad(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_pad.bind(i))
		return
	pad = i
	SaveUtil.write(LOOK_PATH, {"pad": i})
	board.queue_redraw()

func _show_dialog(msg: String, main_text: String) -> void:
	win_dialog.get_meta("message_label").text = msg
	var btns: Array = win_dialog.find_children("*", "Button", true, false)
	if not btns.is_empty():
		btns[0].text = tr(main_text)
	win_dialog.visible = true

func _on_dialog_main() -> void:
	win_dialog.visible = false
	if over:
		if level >= E.CAMPAIGN_LEVELS and mode == "campaign" and lives > 0:
			_new_run("endless", 1)
		else:
			_restart()
		return
	_start_level(level + 1)

# ---------- level select ----------

func _open_level_select() -> void:
	var parts: Array = home.card(tr("📋 Level Select"))
	var body: VBoxContainer = parts[1]
	var note := Label.new()
	note.text = tr("%s: you have reached level %d.") % [tr(DIFFS[diff]), _reached()]
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(note)
	for shape_i in E.SHAPES.size():
		var head := Label.new()
		head.text = tr(SHAPE_NAMES[E.SHAPES[shape_i]])
		head.add_theme_font_size_override("font_size", 24)
		body.add_child(head)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		body.add_child(row)
		for k in 5:
			var n := shape_i * 5 + k + 1
			var b := Button.new()
			b.text = str(n) if n <= _reached() else "🔒"
			HomeKit.bare_button(b, Color("ffd83c"), n == _reached())   # §19f: bare numbers, the newest underlined
			for key in ["font_color", "font_focus_color"]:
				b.add_theme_color_override(key, Color(1, 1, 1, 0.92))
			b.add_theme_font_size_override("font_size", 26)
			b.disabled = n > _reached()
			b.custom_minimum_size = Vector2(0, 62)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(_pick_level.bind(n, parts[0]))
			row.add_child(b)
	home.show_card(parts[0])

func _pick_level(n: int, card: Control) -> void:
	home.close_card(card)
	SaveUtil.delete(SAVE_PATH)
	home.play_now(_new_run.bind("campaign", n))

# ---------- geometry ----------

func _scale() -> float:
	return minf(board.size.x / E.FIELD.x, board.size.y / E.FIELD_H)

func _origin() -> Vector2:
	var k := _scale()
	return Vector2((board.size.x - E.FIELD.x * k) / 2.0, board.size.y - E.FIELD_H * k)

func _next_spot() -> Vector2:
	var side := 9.0 if shooter_x < 80.0 else -9.0
	return Vector2(shooter_x + side, E.RAIL_Y + 3.0)

func _cache_paths() -> void:
	var key := "%s:%d:%s" % [str(board.size), engine.tracks.size(), engine.spec.get("shape", "")]
	if key == _geo_key:
		return
	_geo_key = key
	_paths.clear()
	var o := _origin()
	var k := _scale()
	for t in engine.tracks:
		var pts := PackedVector2Array()
		var src: PackedVector2Array = t.pts
		for i in range(0, src.size(), 3):
			pts.append(o + src[i] * k)
		pts.append(o + src[src.size() - 1] * k)
		_paths.append(pts)
	# Pebbles along both edges of every path (seeded per shape, so they stay put).
	pebbles.clear()
	var r := RandomNumberGenerator.new()
	r.seed = hash(key.get_slice(":", 2))
	for t in engine.tracks:
		var dist := 2.0
		while dist < t.len - 2.0:
			var p: Vector2 = E.pos_at(t, dist)
			var tg: Vector2 = E.tangent_at(t, dist)
			var side := -1.0 if r.randf() < 0.5 else 1.0
			var off := tg.orthogonal() * side * E.D * r.randf_range(0.62, 0.74)
			var col := Color("6e5338").lerp(Color("c9b08a"), r.randf()) if not _voodoo() else Color(HomeKit.PURPLE, 0.5).lerp(Color(HomeKit.CYAN, 0.5), r.randf())
			pebbles.append([o + (p + off) * k, r.randf_range(0.35, 0.7) * k, col])
			dist += r.randf_range(2.2, 4.5)

# ---------- drawing ----------

func _draw_backdrop(c: Control) -> void:
	if deco.size() != int(c.size.x * c.size.y / 9000.0):
		_make_deco(c.size)
	if _voodoo():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), HomeKit.BG)
		c.draw_texture_rect(disc_tex, Rect2(c.size * Vector2(-0.3, 0.1), c.size * Vector2(1.6, 1.0)), false, Color(HomeKit.PURPLE, 0.12))
		c.draw_texture_rect(disc_tex, Rect2(c.size * Vector2(0.3, -0.25), c.size * Vector2(1.0, 0.7)), false, Color(HomeKit.CYAN, 0.06))
		# Bone dust: faint specks.
		for d in deco:
			var s: float = d[3] * 0.35
			c.draw_texture_rect(dot_tex, Rect2(d[0] - Vector2.ONE * s, Vector2.ONE * s * 2.0), false, Color("e9e2cf", 0.08))
	else:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("3f7a2c"))
		if grass_tex:
			c.draw_texture_rect(grass_tex, Rect2(Vector2.ZERO, c.size), false)
		# Big soft light/shade patches: depth under the paths.
		c.draw_texture_rect(disc_tex, Rect2(c.size * Vector2(-0.4, -0.3), c.size * Vector2(1.3, 0.9)), false, Color(1, 0.96, 0.6, 0.16))
		c.draw_texture_rect(disc_tex, Rect2(c.size * Vector2(0.4, 0.45), c.size * Vector2(1.0, 0.8)), false, Color(0.05, 0.15, 0.04, 0.28))
		# Flowers, clover and pebbles.
		for d in deco:
			var p: Vector2 = d[0]
			var s: float = d[3]
			match d[1]:
				0, 1:
					for i in 5:
						var a := TAU * i / 5.0 + p.x
						c.draw_texture_rect(dot_tex, Rect2(p + Vector2(cos(a), sin(a)) * s * 0.55 - Vector2.ONE * s * 0.42, Vector2.ONE * s * 0.84), false, Color(d[2], 0.9))
					c.draw_texture_rect(dot_tex, Rect2(p - Vector2.ONE * s * 0.3, Vector2.ONE * s * 0.6), false, Color("f2b01e"))
				2:
					for i in 3:
						var a2 := TAU * i / 3.0 + p.y
						c.draw_texture_rect(dot_tex, Rect2(p + Vector2(cos(a2), sin(a2)) * s * 0.45 - Vector2.ONE * s * 0.5, Vector2.ONE * s), false, Color("2f6a22"))
				_:
					c.draw_texture_rect(disc_tex, Rect2(p + Vector2(1, 2) - Vector2.ONE * s * 0.5, Vector2.ONE * s), false, Color(0, 0, 0, 0.25))
					c.draw_texture_rect(dot_tex, Rect2(p - Vector2(s * 0.4, s * 0.3), Vector2(s * 0.8, s * 0.6)), false, Color("8c8a7a"))
		# Sunlight from the top.
		c.draw_texture_rect(fall_tex, Rect2(0, 0, c.size.x, c.size.y * 0.45), false, Color(1, 0.95, 0.7, 0.18))
	c.draw_texture_rect(vig_tex, Rect2(Vector2.ZERO, c.size), false, Color(0, 0, 0, 0.55 if _voodoo() else 0.4))

func _draw_board() -> void:
	if engine.tracks.is_empty() or bugs.is_empty() or _scale() < 0.5:
		return  # not laid out yet
	_cache_paths()
	var k := _scale()
	var o := _origin()
	var vd := _voodoo()
	# Ambient: drifting light patches under everything (Classic: dappled sun; Voodoo: fog).
	for i in 3:
		var cp := Vector2(board.size.x * (0.2 + 0.3 * i) + sin(t_anim * 0.13 + i * 2.0) * 40.0,
			board.size.y * (0.25 + 0.25 * i) + cos(t_anim * 0.11 + i) * 30.0)
		var cr := board.size.x * 0.32
		var cc := Color(1, 0.97, 0.7, 0.07) if not vd else Color(HomeKit.PURPLE if i != 1 else HomeKit.CYAN, 0.07)
		board.draw_texture_rect(disc_tex, Rect2(cp - Vector2.ONE * cr, Vector2.ONE * cr * 2.0), false, cc)
	# Paths: a soft ground shadow first, then the bands, then edge pebbles.
	for pts in _paths:
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(0, 0.9 * k))
		board.draw_polyline(sh, Color(0, 0, 0, 0.28 if not vd else 0.5), E.D * 1.75 * k, true)
	for pts in _paths:
		if vd:
			board.draw_polyline(pts, Color(HomeKit.PURPLE, 0.35), E.D * 1.5 * k, true)
			board.draw_polyline(pts, Color("120b22"), E.D * 1.15 * k, true)
			board.draw_polyline(pts, Color(HomeKit.PURPLE, 0.5), maxf(1.5, 0.25 * k), true)
		else:
			board.draw_polyline(pts, Color("5a3d22"), E.D * 1.45 * k, true)
			board.draw_polyline(pts, Color("9a7247"), E.D * 1.2 * k, true)
			board.draw_polyline(pts, Color("b48a5a", 0.55), E.D * 0.45 * k, true)
	for pb in pebbles:
		board.draw_texture_rect(dot_tex, Rect2(pb[0] - Vector2.ONE * pb[1], Vector2.ONE * pb[1] * 2.0), false, pb[2])
	# Burrows where the chains come out.
	for pts in _paths:
		var st: Vector2 = pts[0]
		var br := E.R * 1.6 * k
		board.draw_texture_rect(disc_tex, Rect2(st - Vector2.ONE * br * 1.5, Vector2.ONE * br * 3.0), false, Color(0, 0, 0, 0.45))
		board.draw_texture_rect(dot_tex, Rect2(st - Vector2.ONE * br * 0.8, Vector2.ONE * br * 1.6), false, Color("2a1a0c") if not vd else Color("1a0f30"))
	# Pits.
	var danger: bool = engine.in_danger()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)
	for t in engine.tracks:
		var end: Vector2 = o + E.pos_at(t, t.len) * k
		var rr := E.R * 1.9 * k
		if danger:
			board.draw_texture_rect(disc_tex, Rect2(end - Vector2.ONE * rr * 2.6, Vector2.ONE * rr * 5.2), false, Color(1, 0.15, 0.1, 0.35 + 0.35 * pulse))
		if vd and voodoo_script:
			board.draw_texture_rect(disc_tex, Rect2(end - Vector2.ONE * rr * 1.8, Vector2.ONE * rr * 3.6), false, Color(HomeKit.MAGENTA, 0.35))
			voodoo_script.draw_skull(board, end, rr * 1.9, Color("e9e2cf"), Color("0b0710"), HomeKit.MAGENTA)
		else:
			# A dug hole: soft dirt mound, rim, deep throat; a slow ring breathes in it.
			board.draw_texture_rect(disc_tex, Rect2(end - Vector2.ONE * rr * 2.0, Vector2.ONE * rr * 4.0), false, Color(0.2, 0.12, 0.05, 0.55))
			board.draw_texture_rect(dot_tex, Rect2(end - Vector2.ONE * rr * 1.22, Vector2.ONE * rr * 2.44), false, Color("7a5530"))
			board.draw_texture_rect(dot_tex, Rect2(end - Vector2.ONE * rr * 1.04, Vector2.ONE * rr * 2.08), false, Color("3a2412"))
			board.draw_texture_rect(dot_tex, Rect2(end - Vector2(rr * 0.9, rr * 0.82), Vector2(rr * 1.8, rr * 1.8)), false, Color("140c06"))
			board.draw_texture_rect(disc_tex, Rect2(end + Vector2(-rr * 0.75, -rr * 0.55), Vector2.ONE * rr * 1.5), false, Color(0, 0, 0, 1))
			var br2 := rr * (1.3 - 0.4 * fmod(t_anim * 0.6, 1.0))
			board.draw_texture_rect(ring_tex, Rect2(end - Vector2.ONE * br2, Vector2.ONE * br2 * 2.0), false, Color(0, 0, 0, 0.35 * fmod(t_anim * 0.6, 1.0)))
	# Bugs.
	var half: float = E.R * k * (Art.SIZE / 2.0) / 19.5
	var marks: Array = []
	# Contact shadows, all under the bugs.
	for t in engine.tracks:
		for b in t.balls:
			if b.vs < -E.R or b.fly > 0.0:
				continue
			var sp2: Vector2 = o + E.pos_at(t, b.vs) * k
			board.draw_texture_rect(disc_tex, Rect2(sp2 + Vector2(0.5, 1.2) * k - Vector2.ONE * half * 0.95, Vector2.ONE * half * 1.9), false, Color(0, 0, 0, 0.4))
	for t in engine.tracks:
		for b in t.balls:
			if b.vs < -E.R:
				continue
			var p: Vector2 = o + E.pos_at(t, b.vs) * k
			if b.fly > 0.0 and b.has("from"):
				p = p.lerp(o + b.from * k, b.fly / 0.12)
			var ang: float = E.tangent_at(t, maxf(b.vs, 0.0)).angle()
			if engine.losing:
				ang += b.vs * 0.3
			var frame: int = int(b.vs / 2.2) & 1
			if b.p != E.P_NONE:
				board.draw_texture_rect(disc_tex, Rect2(p - Vector2.ONE * half * 1.25, Vector2.ONE * half * 2.5), false, Color(1, 1, 0.7, 0.35 + 0.3 * pulse))
				marks.append([p, b.p])
			board.draw_set_transform(p, ang, Vector2.ONE)
			board.draw_texture_rect(bugs[b.c % bugs.size()][frame], Rect2(-half, -half, half * 2.0, half * 2.0), false)
	board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	for m in marks:
		var fs := int(half * 0.95)
		board.draw_string(font, m[0] + Vector2(-half, fs * 0.35), POWER_ICONS.get(m[1], ""), HORIZONTAL_ALIGNMENT_CENTER, half * 2.0, fs)
	# Shots in flight.
	for sh in engine.shots:
		var tc := _bug_color(sh.c) if sh.c >= 0 else Color.WHITE
		for i in 4:
			var tr2 := half * (0.8 - 0.15 * i)
			board.draw_texture_rect(disc_tex, Rect2(o + (sh.p + Vector2(0, 2.2 + 2.4 * i)) * k - Vector2.ONE * tr2, Vector2.ONE * tr2 * 2.0), false, Color(tc, 0.32 - 0.07 * i))
		_draw_bug(o + sh.p * k, half, sh.c, -PI / 2.0, int(sh.p.y / 3.0) & 1)
	# Aim guide, launcher, next bug.
	_draw_launcher(o, k, half)
	# Particles and floating text.
	# Shockwaves: an expanding ring plus a quick soft core flash.
	for rg in rings:
		if rg[1] < 0.0:
			continue
		var u: float = rg[1] / rg[2]
		var e := 1.0 - pow(1.0 - u, 3.0)
		var rad: float = rg[4] * (0.25 + 0.75 * e) * k * 0.5
		var ca: float = (1.0 - u) * 0.85
		board.draw_texture_rect(ring_tex, Rect2(o + rg[0] * k - Vector2.ONE * rad, Vector2.ONE * rad * 2.0), false, Color(rg[3], ca))
		if u < 0.35:
			var cr2 := rad * 0.6
			board.draw_texture_rect(disc_tex, Rect2(o + rg[0] * k - Vector2.ONE * cr2, Vector2.ONE * cr2 * 2.0), false, Color(1, 1, 0.9, (0.35 - u) * 1.6))
	# Shell flakes (coloured, with a darker underside) and white sparkles.
	for b in bits:
		var al: float = clampf(b[3] * 2.0, 0.0, 1.0)
		var bp: Vector2 = o + b[0] * k
		if b[2] == -2:
			var sr := E.R * 0.45 * k * al
			board.draw_texture_rect(disc_tex, Rect2(bp - Vector2.ONE * sr * 2.0, Vector2.ONE * sr * 4.0), false, Color(1, 1, 0.85, 0.5 * al))
			board.draw_texture_rect(dot_tex, Rect2(bp - Vector2.ONE * sr * 0.5, Vector2.ONE * sr), false, Color(1, 1, 1, al))
			continue
		var col := _bug_color(b[2]) if b[2] >= 0 else Color("ffd27a")
		var r := E.R * 0.55 * k * clampf(b[3] * 2.0, 0.3, 1.0)
		var squash: float = 0.55 + 0.45 * absf(sin(b[3] * 14.0 + b[0].x))
		board.draw_texture_rect(dot_tex, Rect2(bp - Vector2(r, r * squash), Vector2(r * 2.0, r * 2.0 * squash)), false, Color(col.darkened(0.35), al))
		board.draw_texture_rect(dot_tex, Rect2(bp - Vector2(r, r * squash) * 0.8, Vector2(r * 1.6, r * 1.2 * squash)), false, Color(col.lightened(0.1), al))
	# Ambient motes: pollen (Classic) or fireflies (Voodoo), over the field.
	for m in motes:
		var tw2 := 0.5 + 0.5 * sin(t_anim * 2.0 + m[2])
		var mr := (0.45 if not vd else 0.6) * k
		var mc := Color(1, 0.95, 0.7, 0.35 * tw2) if not vd else Color(Color("7dff3a") if int(m[2] * 10) % 2 == 0 else HomeKit.CYAN, 0.55 * tw2)
		board.draw_texture_rect(disc_tex, Rect2(o + m[0] * k - Vector2.ONE * mr * 2.0, Vector2.ONE * mr * 4.0), false, mc)
	# Danger: the screen edge glows red, pulsing faster as the head nears the pit.
	if danger and _playing():
		board.draw_texture_rect(vig_tex, Rect2(Vector2.ZERO, board.size), false, Color(0.9, 0.05, 0.05, 0.35 + 0.3 * pulse))
	for f in floats:
		var age: float = f[4] - f[3]
		var pop := 1.0  # pop-in: grow past full size, settle back
		if age < 0.15:
			pop = lerpf(0.4, 1.25, age / 0.15)
		elif age < 0.35:
			pop = lerpf(1.25, 1.0, (age - 0.15) / 0.2)
		var big := 1.5 if f[4] >= 1.5 else 1.0
		var fs2 := int(5.2 * k * pop * big)
		var a := clampf(f[3] * 2.0, 0.0, 1.0)
		var fp: Vector2 = o + f[0] * k + Vector2(-80 * k, 0)
		board.draw_string_outline(font, fp + Vector2(0, 0.6 * k), f[1], HORIZONTAL_ALIGNMENT_CENTER, 160 * k, fs2, maxi(6, int(1.6 * k)), Color(0, 0, 0, 0.55 * a))
		board.draw_string_outline(font, fp, f[1], HORIZONTAL_ALIGNMENT_CENTER, 160 * k, fs2, maxi(4, int(k)), Color(f[2].darkened(0.6), 0.9 * a))
		board.draw_string(font, fp, f[1], HORIZONTAL_ALIGNMENT_CENTER, 160 * k, fs2, Color(f[2], a))
	if flash > 0.0:
		board.draw_rect(Rect2(Vector2.ZERO, board.size), Color(1, 0.9, 0.6, flash))
	# Power timers.
	var tip := ""
	if engine.slow_t > 0.0:
		tip = "⏳ %d" % ceili(engine.slow_t)
	if engine.reverse_t > 0.0:
		tip = "⏪ %d" % ceili(engine.reverse_t)
	if tip != "":
		board.draw_string(font, o + Vector2(2, 6) * k, tip, HORIZONTAL_ALIGNMENT_LEFT, -1, int(5 * k), Color.WHITE)

func _draw_bug(p: Vector2, half: float, c: int, ang: float, frame: int) -> void:
	if c == E.RAINBOW:
		var hue := fmod(Time.get_ticks_msec() / 900.0, 1.0)
		board.draw_texture_rect(disc_tex, Rect2(p - Vector2.ONE * half * 1.2, Vector2.ONE * half * 2.4), false, Color.from_hsv(hue, 0.8, 1.0, 0.8))
		board.draw_set_transform(p, ang, Vector2.ONE)
		board.draw_texture_rect(bugs[int(hue * 6.0) % bugs.size()][frame], Rect2(-half, -half, half * 2.0, half * 2.0), false, Color(1, 1, 1, 0.85))
	else:
		board.draw_set_transform(p, ang, Vector2.ONE)
		board.draw_texture_rect(bugs[c % bugs.size()][frame], Rect2(-half, -half, half * 2.0, half * 2.0), false)
	board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_launcher(o: Vector2, k: float, half: float) -> void:
	var vd := _voodoo()
	var rail_y := o.y + E.RAIL_Y * k
	var look_ := _pad_look()
	var edge: Color = HomeKit.CYAN if pad == 0 or not HomeKit.full_access() else look_[2]
	var rail_col := Color(HomeKit.CYAN, 0.6) if vd else Color("6b4a2a")
	var ry := rail_y + 4.5 * k
	# Rail: a twig with shadow and a lit top edge (Classic) or a neon bar with glow (Voodoo).
	board.draw_line(Vector2(o.x, ry + 0.8 * k), Vector2(o.x + E.FIELD.x * k, ry + 0.8 * k), Color(0, 0, 0, 0.3), maxf(3.0, 1.8 * k))
	if vd:
		board.draw_line(Vector2(o.x, ry), Vector2(o.x + E.FIELD.x * k, ry), Color(HomeKit.CYAN, 0.18), maxf(6.0, 3.0 * k))
	board.draw_line(Vector2(o.x, ry), Vector2(o.x + E.FIELD.x * k, ry), rail_col, maxf(2.0, 1.2 * k))
	board.draw_line(Vector2(o.x, ry - 0.35 * k), Vector2(o.x + E.FIELD.x * k, ry - 0.35 * k), Color(1, 1, 1, 0.25), maxf(1.0, 0.3 * k))
	var sp := Vector2(o.x + shooter_x * k, rail_y)
	if _playing() and engine.shots.size() < 2:
		# Dotted line straight up to the first bug it would meet.
		var stop_y := -10.0
		for t in engine.tracks:
			for b in t.balls:
				if b.s < 0.0:
					continue
				var bp: Vector2 = E.pos_at(t, b.vs)
				if absf(bp.x - shooter_x) < E.D * 0.85 and bp.y > stop_y and bp.y < E.RAIL_Y:
					stop_y = bp.y
		var col := _bug_color(cur) if cur >= 0 else Color.WHITE
		# Dots march upward and fade with distance; a soft target glow where it lands.
		var y := E.RAIL_Y - 9.0 - fmod(t_anim * 9.0, 3.2)
		var span := maxf(1.0, E.RAIL_Y - 9.0 - stop_y)
		while y > stop_y + 3.0:
			var f2 := clampf((E.RAIL_Y - 9.0 - y) / span, 0.0, 1.0)
			var r := 0.55 * k * (1.0 - 0.35 * f2)
			board.draw_texture_rect(dot_tex, Rect2(Vector2(sp.x, o.y + y * k) - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(col.lightened(0.2), 0.7 - 0.35 * f2))
			y -= 3.2
		if stop_y > 0.0:
			var tg := Vector2(sp.x, o.y + (stop_y + 3.0) * k)
			board.draw_texture_rect(disc_tex, Rect2(tg - Vector2.ONE * 3.0 * k, Vector2.ONE * 6.0 * k), false, Color(col, 0.35))
	# The launcher: a leaf pad (Classic) or a glowing skull plate (Voodoo).
	# Recoil: the pad squashes down and widens for a moment after each shot.
	var sq := recoil * recoil
	var w := 9.0 * k * (1.0 + 0.12 * sq)
	var h := 4.0 * k * (1.0 - 0.25 * sq)
	sp.y += 0.8 * k * sq
	var base := PackedVector2Array([sp + Vector2(-w, h), sp + Vector2(-w * 0.7, -h * 0.6), sp + Vector2(0, -h * 1.2),
		sp + Vector2(w * 0.7, -h * 0.6), sp + Vector2(w, h)])
	board.draw_texture_rect(disc_tex, Rect2(sp + Vector2(-w * 1.2, -h * 0.2), Vector2(w * 2.4, h * 2.8)), false, Color(0, 0, 0, 0.35))
	if vd:
		board.draw_texture_rect(disc_tex, Rect2(sp - Vector2(w * 1.6, w * 1.2), Vector2(w * 3.2, w * 2.4)), false, Color(edge, 0.25 + 0.25 * sq))
		board.draw_colored_polygon(base, Color("0f1830"))
		board.draw_polyline(base, edge, maxf(2.0, 0.4 * k), true)
	else:
		# Leaf pad: dark body, a lighter upper half, a midrib and side veins.
		board.draw_colored_polygon(base, look_[1])
		var top_half := PackedVector2Array([sp + Vector2(-w * 0.62, -h * 0.4), sp + Vector2(0, -h * 1.05), sp + Vector2(w * 0.62, -h * 0.4), sp + Vector2(0, h * 0.1)])
		board.draw_colored_polygon(top_half, look_[2])
		board.draw_polyline(base, look_[3], maxf(2.0, 0.35 * k), true)
		board.draw_line(sp + Vector2(0, -h * 1.1), sp + Vector2(0, h), look_[4], maxf(1.5, 0.3 * k))
		for sgn in [-1.0, 1.0]:
			board.draw_line(sp + Vector2(0, -h * 0.1), sp + Vector2(sgn * w * 0.55, -h * 0.55), Color(look_[4], 0.7), maxf(1.0, 0.22 * k))
			board.draw_line(sp + Vector2(0, h * 0.5), sp + Vector2(sgn * w * 0.7, h * 0.05), Color(look_[4], 0.7), maxf(1.0, 0.22 * k))
	if _playing() or between:
		# Loaded bug: soft glow in its colour, ready once the reload is done.
		var ready := 1.0 - reload / RELOAD
		var gc := _bug_color(cur) if cur >= 0 else Color.WHITE
		board.draw_texture_rect(disc_tex, Rect2(sp + Vector2(0, -h * 0.9) - Vector2.ONE * half * 1.5, Vector2.ONE * half * 3.0), false, Color(gc, 0.3 * ready))
		_draw_bug(sp + Vector2(0, -h * 0.9 - 1.2 * k * (1.0 - ready)), half * lerpf(0.6, 1.0, ready), cur, -PI / 2.0, 0)
		var ns := o + _next_spot() * k
		_draw_bug(ns, half * 0.7, nxt, -PI / 2.0, 0)

func _draw_home_logo(c: Control) -> void:
	if logo_bugs.is_empty():
		return
	var r := minf(c.size.y / 3.2, 60.0)
	var mid := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	var pts: Array = []
	for i in 7:
		var a := lerpf(PI * 1.1, PI * 1.9, i / 6.0)
		pts.append([mid + Vector2(cos(a) * r * 3.2, sin(a) * r * 1.2 + r * 1.4), a + PI / 2.0])
	var order := [0, 0, 2, 1, 1, 3, 4]
	for i in pts.size():
		var half := r * 0.62
		c.draw_set_transform(pts[i][0], pts[i][1], Vector2.ONE)
		c.draw_texture_rect(logo_bugs[order[i] % logo_bugs.size()][i & 1], Rect2(-half, -half, half * 2.0, half * 2.0), false)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------- pause / save ----------

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or over:
		return
	if engine.losing and not between:   # left while a chain slides into the pit: that life is gone (it could come back)
		engine.done = true
		_level_lost()
		if over:
			return
	var d := {"mode": mode, "diff": diff, "level": level, "lives": lives, "next_life": next_life,
		"cur": cur, "nxt": nxt, "between": between, "run_levels": run_levels, "run_chain": run_chain,
		"helped": helped, "retrying": retrying}
	if between:
		d["score"] = engine.score
	else:
		d["engine"] = engine.to_dict()
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	var lv := int(d.get("level", 1))
	var t: String = (tr("Level %d") % lv) if d.get("mode", "campaign") == "campaign" else (tr("Wave %d") % lv)
	var sc: int = int(d.get("score", d.get("engine", {}).get("score", 0)))
	return t + "   ·   " + tr("Score: %s") % _fmt(sc)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		_new_campaign()
		return
	mode = "endless" if d.get("mode", "") == "endless" else "campaign"
	diff = clampi(int(d.get("diff", 1)), 0, 2)
	lives = clampi(int(d.get("lives", START_LIVES)), 1, MAX_LIVES)
	next_life = int(d.get("next_life", LIFE_EVERY))
	run_levels = int(d.get("run_levels", 0))
	run_chain = int(d.get("run_chain", 0))
	helped = bool(d.get("helped", false))
	var again := bool(d.get("retrying", false))   # left after losing a life (this used to skip to the next level)
	result_sent = false
	over = false
	var lv := maxi(1, int(d.get("level", 1)))
	if bool(d.get("between", false)) or not d.get("engine") is Dictionary:
		# Saved between levels: carry on with the next one.
		_start_level(lv + 1 if bool(d.get("between", false)) and not again else lv)
		engine.score = int(d.get("score", 0))
	else:
		_start_level(lv)
		if not engine.from_dict(d.engine, rng):
			_start_level(lv)
		cur = int(d.get("cur", 0))
		nxt = int(d.get("nxt", 0))
		_refresh_colors()
	_geo_key = ""
	_update_labels()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## Music from the hub's shared library (apps before v0.33 play none).
func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("lively", self, -1, 2.0)

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_run.bind("campaign", 6))

func review_over() -> void:
	engine.score = 12400
	lives = 0
	_game_over()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

func review_levels() -> void:
	end_dialog.visible = false
	home.show_home()
	_open_level_select()

extends Control

## Last Shift in the hub: the game's Landing page (Landing kit), and the world underneath it.
##
## The game itself (last_shift2_world.gd, a Node2D with its own HUD on CanvasLayers) was built as a
## standalone prototype (D:\Dev\claudius_prequel, v0.5) with its own start page. In the hub that
## page is the Landing kit (STANDARDS §3): ▶ Resume (room checkpoint), ⚡ Quick Play, Easy / Normal /
## Hard, ❓ How to Play, 🏆, 🏅, 📊, ⚙ Options, ← Hub. The prototype's own Options (language, music
## and sound volume, vibration, screen shake) are the hub's app-wide Settings here (STANDARDS §7):
## screen shake follows the app's "Reduce motion".
##
## The world is only created once a mode (or Resume) is picked, never in _ready(): a world starting
## underneath the Landing would save over the checkpoint (it saves on every room it enters).
##
## The world runs in its own SubViewport, under the kit: its Camera2D (zoom 2.25) and its darkness
## (CanvasModulate) would otherwise move, zoom and tint the Landing and the pause menu too, and its
## HUD CanvasLayers would draw over them. The SubViewport fills this Control (so it sits inside the
## safe area) and renders at the screen's real resolution: its 2D size is the Control's size in
## canvas units (what the prototype's layout expects, ~1280x720 or less), stretched over a texture
## as many pixels wide as the screen (_fit_world).

const LsSave = preload("res://scripts/games/last_shift2/last_shift2_save.gd")
const LsStats = preload("res://scripts/games/last_shift2/last_shift2_stats.gd")
const LsSettings = preload("res://scripts/games/last_shift2/last_shift2_settings.gd")
const LsText = preload("res://scripts/games/last_shift2/last_shift2_text.gd")
const LsEngine = preload("res://scripts/games/last_shift2/last_shift2_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
## Home screen + pause menu + neon look, copied into this game's folder by
## `hub.py sync` (CLAUDE.md "Home screen kit").
const HomeKit = preload("res://scripts/games/last_shift2/home_kit.gd")
const HELP = preload("res://scripts/games/last_shift2/last_shift2_help.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded
const WORLD_SCENE := "res://scenes/games/last_shift2/world.tscn"
const VIEW := "res://scripts/games/last_shift2/last_shift2_view.gd"
const ART := "res://games/last_shift2/landing_bg.jpg"
const DIFF_KEYS := ["diff_easy", "diff_normal", "diff_hard"]

## The prototype's start-page orange (warm, fire-lit): the kit tints the title with it.
const ACCENT := Color("e09a1a")
## The world's HUD was laid out for a 720-unit-high screen. The app's text size shrinks the canvas
## (Large: 600, Extra large: ~514 units high); below 600 the D-pad, the subtitle and the A button
## overlap, so the world's view never gets shorter than this: at Extra large its HUD stays at the
## Large size (the Landing and menus still follow the app's text size).
const MIN_VIEW_HEIGHT := 600.0

var info = null  # GameInfo; null on apps without it, so guard every use
var cloud: Node = null  # CloudSave: achievements (Viral XP) and exits used follow the account
var home  # HomeKit
var world: Node2D = null
var _holder: Control = null                  # plain Control: its children's size never counts
var _view_box: SubViewportContainer = null   # for Settings' fit-to-screen measuring
var _view: SubViewport = null
var _new_diff := 1                           # the difficulty picked on the New night card

func _ready() -> void:
	Orientation.lock_landscape()
	preload("res://scripts/games/last_shift2/last_shift2_i18n.gd").install(self)
	process_mode = Node.PROCESS_MODE_ALWAYS   # _process tells the world when the kit is up
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		# the achievements file is read fresh on every use (last_shift2_achievements.gd), so a pulled copy
		# needs no reload; the world calls saved() after each unlock (group "cloud_save")
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("last_shift2", "user://last_shift2_achievements.json", _cloud_score)
		add_child(cloud)
	resized.connect(_fit_world)
	_warm.call_deferred()

## While the Landing shows: the building's surfaces are unpacked on a thread, so a night starts sooner.
func _warm() -> void:
	load(VIEW).warm()

func _exit_tree() -> void:
	load(VIEW).warm_end()
	load(VIEW).forget()

## Which copy has more progress: achievements unlocked, then exits ever used.
func _cloud_score(d: Dictionary) -> int:
	var un = d.get("unlocked", {})
	var ex = d.get("exits", {})
	return (un.size() if un is Dictionary else 0) * 10 + (ex.size() if ex is Dictionary else 0)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme(ACCENT)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	LsStats.info = info
	# [Dec-2026 re-audit, §19f] The kit's own setup screen boxed Easy / Normal / Hard and Start (4 boxes):
	# the Landing's one play button now opens this game's "New night" card instead (_open_new_night:
	# the difficulty as bare words, the picked one underlined, and one ▶ Start).
	# var modes: Array = []
	# for i in 3:
	# 	modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "diff", "key": DIFF_KEYS[i],
	# 		"action": _new_game.bind(i)})
	home = HomeKit.new({
		"help": HELP,
		"info": info,
		"accent": ACCENT,
		# "solo_heading": "🌙 New night",
		"play": [{"text": "🌙 New night", "action": _open_new_night, "card": true}],
		# §19f: 🏆 Records is one screen (Leaderboard · Achievements · Stats as tabs), the pause menu is
		# bare words with only RESUME in a box.
		"records": true,
		"more": [["🏆 Records", ACCENT, _open_records]],
		"pause": "carousel", "pause_plain": true,
		"subtitle": "A night-shift story",
		# No "logo": the kit already prints the title (help TITLE, translated) over the key art.
		"art": ART,
		# "modes": modes,
		"save_path": LsSave.PATH,
		"resume": _continue_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"board": "Most infected in one night",
		# The key art stays visible: a small column on the left, More folded behind ☰ (owner,
		# 2026-10-14: "keep those menu options small, or in trees").
		"compact": true,
		# A new night deletes the checkpoint: no ⚡ Quick Play next to ▶ Resume.
		"quick_with_save": false,
	})
	add_child(home)
	_dress_landing()
	_strip_landing_boxes()
	if info:
		add_child(info)
	# Must stay the last child so its tab sits above any dialog (the kit frees it).
	add_child(SettingsDrawer.new())

## v0.7 Landing polish, done here so the shared kit stays untouched (its buttons keep the standard
## blue): a smoky dark gradient behind the menu column so the buttons and small print read over the
## busy fire art, embers rising from the burning lot, and a warm glow on the title.
func _dress_landing() -> void:
	var scroll := _first_of(home, "ScrollContainer")
	if scroll == null:
		return
	var screen: Node = scroll.get_parent()
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	float x = UV.x;
	float a = (1.0 - smoothstep(0.08, 0.5, x)) * 0.78;     // dark under the menu column
	a += smoothstep(0.55, 1.0, UV.y) * 0.25;               // and a little at the bottom
	COLOR = vec4(0.03, 0.02, 0.025, clamp(a, 0.0, 0.85));
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	shade.material = m
	screen.add_child(shade)
	screen.move_child(shade, scroll.get_index())
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# embers: a Node2D holder kept at the bottom edge of the screen
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(holder)
	screen.move_child(holder, scroll.get_index())
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var em: CPUParticles2D = load("res://scripts/games/last_shift2/last_shift2_fx.gd").embers(Vector2(1280, 720))
	holder.add_child(em)
	var place := func() -> void:
		em.position = Vector2(holder.size.x * 0.62, holder.size.y + 8.0)
		em.emission_rect_extents = Vector2(holder.size.x * 0.45, 10)
	holder.resized.connect(place)
	place.call()
	# title glow
	var title: Label = home.get("_title_label")
	if title != null:
		title.add_theme_color_override("font_color", Color("ffd08a"))
		title.add_theme_color_override("font_outline_color", Color(0.55, 0.16, 0.02, 0.9))
		title.add_theme_constant_override("outline_size", 10)
		title.add_theme_color_override("font_shadow_color", Color(1.0, 0.45, 0.08, 0.45))
		title.add_theme_constant_override("shadow_outline_size", 22)
		title.add_theme_constant_override("shadow_offset_x", 0)
		title.add_theme_constant_override("shadow_offset_y", 0)

## [Dec-2026 re-audit] STANDARDS §19f (at most 3 boxes a screen), done here so the shared kit stays
## untouched: only ▶ Resume and 🌙 New night keep a box. ← Hub and the rows under them are bare words
## over the smoke; the ☰ More fold is gone (its three rows are always there: How to Play, Records,
## Options), so the Landing no longer scrolls.
func _strip_landing_boxes() -> void:
	var more: Control = home.get("_more")
	var toggle: Button = home.get("_more_toggle")
	if more == null or toggle == null:
		return
	home._set_more_open(true)
	toggle.visible = false
	# tighter, so the column (with ▶ Resume too) and the age line under it fit a 720-high screen
	more.add_theme_constant_override("v_separation", 0)
	var column := more.get_parent().get_parent() as BoxContainer
	if column != null:
		column.add_theme_constant_override("separation", 8)
	var edge: Control = home.get("_home_margin")
	if edge != null:
		edge.add_theme_constant_override("margin_top", 8)
		edge.add_theme_constant_override("margin_bottom", 8)
	var merged := [tr("🏆 Leaderboard"), tr("🏅 Achievements"), tr("📊 Statistics")]
	for c in more.get_children():
		var b := c as Button
		if b == null:
			continue
		if merged.has(b.text):
			b.visible = false      # they are the three tabs of 🏆 Records now
			continue
		_bare_row(b)
		if b.text == tr("🏆 Records"):
			more.move_child(b, 1)  # How to Play · Records · Options
	var hub := _hub_button(home.home)
	if hub != null:
		_bare_row(hub)
		hub.alignment = HORIZONTAL_ALIGNMENT_CENTER

func _bare_row(b: Button) -> void:
	HomeKit.bare_button(b, ACCENT)
	b.add_theme_color_override("font_color", Color(1.0, 0.95, 0.88, 0.92))
	b.add_theme_color_override("font_hover_color", Color("ffd08a"))
	b.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.02, 0.95))
	b.add_theme_constant_override("outline_size", 8)
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size.y = 40.0
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT

func _hub_button(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and (c as Button).pressed.is_connected(home._on_hub_pressed):
			return c
		var f := _hub_button(c)
		if f != null:
			return f
	return null

## 🏆 Records under the play button (kit cfg "more").
func _open_records() -> void:
	home.show_records()

## 🌙 New night: the difficulty (bare words, the picked one underlined) and one ▶ Start. It opens on
## the difficulty of the last night.
func _open_new_night() -> void:
	var parts: Array = home.card(tr("🌙 New night"))
	var body: VBoxContainer = parts[1]
	_new_diff = clampi(LsSettings.difficulty(), 0, 2)
	body.add_child(HomeKit.gap(24))
	body.add_child(home.choice_row(["🙂 Easy", "😐 Normal", "😈 Hard"], _new_diff, _pick_diff))
	if FileAccess.file_exists(LsSave.PATH):
		body.add_child(HomeKit.gap(12))
		body.add_child(HomeKit.label(tr("A new night replaces the saved one."), 22, HomeKit.DIM, true, true))
	var start := HomeKit.neon_button("▶  " + tr("Start"), HomeKit.GO, 32, 90)
	start.pressed.connect(_start_new_night.bind(parts[0]))
	(parts[2] as Control).add_child(start)
	home.show_card(parts[0])

func _pick_diff(i: int) -> void:
	_new_diff = i

func _start_new_night(card: Control) -> void:
	home.close_card(card)
	home.play_now(_new_game.bind(_new_diff))

func _first_of(n: Node, cls: String) -> Node:
	for c in n.get_children():
		if c.is_class(cls):
			return c
		var f := _first_of(c, cls)
		if f != null:
			return f
	return null

## "Normal · 12:40" under ▶ Resume: the saved night's difficulty and time.
func _resume_text() -> String:
	var d := LsSave.read()
	if d.is_empty():
		return ""
	var st: Dictionary = d.state
	return tr(LsText.UI[DIFF_KEYS[clampi(int(st.get("difficulty", 1)), 0, 2)]]) + "   ·   " \
		+ LsEngine.format_time(float(st.get("play_time", 0.0)))

# ---------------------------------------------------------------- starting the world

## Easy / Normal / Hard on the Landing: a new night (the only place a save is deleted, with ↺ Restart).
func _new_game(difficulty: int) -> void:
	_discard_world()
	LsSave.clear()
	LsSave.continue_requested = false
	LsSave.new_difficulty = difficulty
	LsSettings.set_value("difficulty", difficulty)
	_spawn_world()

## ▶ Resume: the last room checkpoint.
func _continue_game() -> void:
	_discard_world()
	LsSave.continue_requested = true
	_spawn_world()

## ↺ Restart (pause menu): the same difficulty, from the parking lot.
func _restart() -> void:
	var diff := LsSettings.difficulty()
	if world != null and is_instance_valid(world):
		diff = int(world.state.difficulty)
	_new_game(diff)

func _spawn_world() -> void:
	_holder = Control.new()
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_holder)
	move_child(_holder, 0)                        # under the kit and GameInfo
	_view_box = SubViewportContainer.new()
	_view_box.stretch = false                     # sized by _fit_world
	_view_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_holder.add_child(_view_box)
	_view = SubViewport.new()
	_view.size_2d_override_stretch = true
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST  # prototype default
	_view.audio_listener_enable_2d = true
	_view.own_world_3d = true
	_view_box.add_child(_view)
	_fit_world()
	world = load(WORLD_SCENE).instantiate()
	world.hosted = true
	world.pause_requested.connect(_on_world_pause)
	world.menu_requested.connect(_on_world_menu)
	_view.add_child(world)
	_cover_first_frames(_holder)

## A new viewport shows whatever the graphics chip had in that memory until the world is first drawn
## (seen 2026-12-27: scrambled hub art on the first frame). Black until it has drawn, then a short fade.
func _cover_first_frames(holder: Control) -> void:
	var cover := ColorRect.new()
	cover.name = "FirstFrames"
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(cover)
	for i in 3:
		await get_tree().process_frame
		if not is_instance_valid(cover):
			return                             # left again at once
	var tw := cover.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(cover, "modulate:a", 0.0, 0.35)
	tw.tween_callback(cover.queue_free)

## The world's viewport: as big as this Control (canvas units = its 2D coordinates; at least
## MIN_VIEW_HEIGHT high), rendered at the screen's pixel density (k pixels per canvas unit) and
## shown scaled back by 1/k.
func _fit_world() -> void:
	if _view == null or not is_instance_valid(_view):
		return
	var units := size
	if units.x < 2.0 or units.y < 2.0:
		return
	var k := 1.0
	var vis := get_tree().root.get_visible_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	if vis.y > 0.0 and win.y > 0.0:
		k = clampf(win.y / vis.y, 1.0, 4.0)
	var view := units
	if view.y < MIN_VIEW_HEIGHT:
		view *= MIN_VIEW_HEIGHT / view.y
	_view.size_2d_override = Vector2i(view.round())
	_view.size = Vector2i((units * k).round())
	_view_box.scale = Vector2(1.0 / k, 1.0 / k)
	_view_box.position = Vector2.ZERO
	_view_box.size = units * k

## Drops the running world (if any) without saving it: a new night or Resume replaces it.
func _discard_world() -> void:
	if world != null and is_instance_valid(world):
		world.discard = true      # its _exit_tree / app-suspend must not write the old night back
	if _holder != null:
		_holder.queue_free()
	_holder = null
	_view_box = null
	_view = null
	world = null

# ---------------------------------------------------------------- the kit around the world

func _process(_delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	var kit_up: bool = home.is_home_visible() or home.pause_overlay.visible or home._any_overlay_open()
	if info != null and "overlay" in info and info.overlay != null and info.overlay.visible:
		kit_up = true
	world.kit_up = kit_up

## The world's ⏸ button / Esc: the kit's pause menu (Resume / Restart / How to Play / ... / 🏠 Home).
func _on_world_pause() -> void:
	home.pause()

## The end card's "Back to menu": this game's Landing (STANDARDS N2).
func _on_world_menu() -> void:
	home.go_home()

## Called by the kit on pause / 🏠 Home / app suspend (STANDARDS N5): the room checkpoint.
func _save_game() -> void:
	if world != null and is_instance_valid(world):
		world._save_game()

# ---------------------------------------------------------------- review steps (tools/box_steps.json)
# Only `python tools/hub.py boxes last_shift2` calls these: they open each in-game screen for the
# §19f box count and its pictures. Nothing in the game calls them.

func review_new_night() -> void:
	_open_new_night()

func review_play() -> void:
	home.play_now(_new_game.bind(1))

func review_bag() -> void:
	if world != null and is_instance_valid(world):
		world._toggle_bag()

func review_map() -> void:
	if world != null and is_instance_valid(world):
		world._toggle_map()

func review_note() -> void:
	if world != null and is_instance_valid(world):
		world._open_note("gary")

func review_note_close() -> void:
	if world != null and is_instance_valid(world):
		world._close_modal()

## Back to the Landing with a saved night: the Landing with ▶ Resume on it.
func review_home() -> void:
	_save_game()
	home.go_home()

func review_over() -> void:
	if world != null and is_instance_valid(world):
		world.state.exit = "front"      # the end card names the way out
		world._fade.color.a = 1.0         # it stands on black (the game fades out first)
		world._show_end_card()

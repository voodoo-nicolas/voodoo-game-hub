extends Control

## The Runner 2: The Runner copied and taken into 3D on foot (owner 2026-12-15). Docked, the captain walks
## the port (runner2_walk.gd over runner2_levels.gd) and uses its signs; aboard, the ship's decks; fights on
## foot on wrecks and cargo decks. Shop screens: runner2_shop.gd. Menu style: carousel (flagship tier,
## games/runner2/MENU_MAP.md), Landing in runner2_carousel.gd. Notes: docs/claude/runner2.md.
## Below: The Runner's own header, still true for the copied parts.
## The Runner in the hub: the Landing (Landing kit) and the game under it. Design: the owner's doc v2
## docs/runner/GAME_DESIGN_THE_RUNNER_V2.md, hub brief docs/runner/BRIEF.md, choices docs/runner/DECISIONS.md.
##
## Screens (one at a time, under the HUD bar and the kit): character creation (runner2_create.gd,
## a new run only), the sector map (runner2_map.gd, the ship flies there, the Pad shows), the dock
## of a world (runner2_dock.gd: market, shipyard, fixer, job board, crew, faction office, laundry,
## Kessel's collector), and over them an encounter card, a real-time battle (runner2_battle_view.gd,
## the Pad steers), a story card or the ship computer (Menu, runner2_computer.gd). Rules:
## runner2_engine.gd. Landing -> play: 1 tap with a save (STANDARDS N6); a new run asks for a
## captain first (design doc v2 §2).
## 3D (owner 2026-12-13: a 3D space shooter, seen from inside or outside the ship): the sector map
## and the battle have 3D screens (runner2_flight.gd, runner2_battle3d.gd, kit
## runner2_space.gd) over the same rules; ⚙ Options picks 3D space or the flat map, the view
## (outside / cockpit; also 🎥, the Pad's Y, key V) and FIRE button or auto-fire (_prefs).
## Pause (⏸, the Pad's pause, Esc, Android back, the app losing focus) -> the kit's pause menu, which
## saves (N5). Nothing is built in _ready(): a run starts when a mode or ▶ Resume is picked.

const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + look, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/runner2/home_kit.gd")
const HELP = preload("res://scripts/games/runner2/runner2_help.gd")
const Engine_ = preload("res://scripts/games/runner2/runner2_engine.gd")
const D = preload("res://scripts/games/runner2/runner2_data.gd")
const UI = preload("res://scripts/games/runner2/runner2_ui.gd")
const MapView = preload("res://scripts/games/runner2/runner2_map.gd")
const DockView = preload("res://scripts/games/runner2/runner2_dock.gd")
const ComputerView = preload("res://scripts/games/runner2/runner2_computer.gd")
const CreateView = preload("res://scripts/games/runner2/runner2_create.gd")
const BattleView = preload("res://scripts/games/runner2/runner2_battle_view.gd")
const S = preload("res://scripts/games/runner2/runner2_spiral.gd")
const FlightView = preload("res://scripts/games/runner2/runner2_flight.gd")
const BattleView3D = preload("res://scripts/games/runner2/runner2_battle3d.gd")
const WalkView = preload("res://scripts/games/runner2/runner2_walk.gd")
const Arms = preload("res://scripts/games/runner2/runner2_arms.gd")
const CrewTalk = preload("res://scripts/games/runner2/runner2_crew_talk.gd")
const Sites = preload("res://scripts/games/runner2/runner2_sites.gd")
const Estate = preload("res://scripts/games/runner2/runner2_estate.gd")
const Levels = preload("res://scripts/games/runner2/runner2_levels.gd")
const Carousel = preload("res://scripts/games/runner2/runner2_carousel.gd")
const SoundLib = preload("res://scripts/games/runner2/sound_lib.gd")
const SpriteLib = preload("res://scripts/games/runner2/sprite_lib.gd")
## The app's shared on-screen controller; older apps don't have it (the game is all taps there).
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SAVE_PATH := "user://runner2_save.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # STANDARDS §18; APK-side, load() guarded
const Film = preload("res://scripts/games/runner2/runner2_film.gd")
## Hints (owner 2026-11-01: 3 at most, +1 every 24 h, per game). Kept apart from the run's save, so a
## new run does not refill them.
const HINT_PATH := "user://runner2_hints.json"
const HINT_MAX := 3
## The player's choices for the 3D screens (not part of a run: a new run keeps them).
const PREFS_PATH := "user://runner2_prefs.json"
const HINT_REFILL := 86400
const ACCENT := Color("4fc3ff")
const ART := "res://games/runner2/art/landing.webp"
## The status bar's height (canvas units): every screen starts under it.
const HUD_H := 54.0

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine = null
var started := false
var screen := ""                 # "map" / "dock" / "create"
var pad: Control = null
var cloud: Node = null            # CloudSave; null on apps without it
var film: Control = null          # the opening film, while it plays
var _cut_prologue := false        # the film told the first six prologue cards
var map: Control = null
var dock: Control = null
var computer: Control = null
var battle: Control = null
var creator: Control = null
var _layer: Control = null       # the current screen lives here
var _hud: Control = null
var _goal: Label = null         # the tracked quest's next step, under the status bar
var _hud_row: HBoxContainer = null
var _hud_row2: HBoxContainer = null   # an upright window: the status bar takes two rows
var _was_narrow := false
var _over: Control = null        # encounter or story card
var _card: PanelContainer = null # the map's course card / dock prompt
var _story_queue: Array = []
var _story_i := 0
var _hints := {"left": HINT_MAX, "stamp": 0}
var _won_reported := false
var _prefs := {"flat": false, "cockpit": false, "auto_fire": false}
var walk: Control = null         # on foot: the ship's decks, a port, a fight (runner2_walk.gd)
var place := ""                  # which place the walk shows: ship / port / wreck / deck
var _fight := {}                 # the fight on foot under way: {"where", "pay", "money"}
var _pad_keys := ""              # which Pad buttons show now (set_hidden only when it changes)

func _ready() -> void:
	Orientation.lock_landscape()
	preload("res://scripts/games/runner2/runner2_i18n.gd").install(self)
	_load_hints()
	_load_prefs()
	_build_ui()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme(ACCENT)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Carousel standard (runner2_carousel.gd, games/runner2/MENU_MAP.md): a live 3D Landing.
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"menu_color": ACCENT,
		"landing_colors": [Color("030810"), Color("0a1a2c")],
		"resume_text": _resume_text,
		"help": HELP,
		"info": info,
		"accent": ACCENT,
		"subtitle": "The Spiral is watching. Run the lanes.",
		"solo_heading": "🚀 Story",
		"modes": [{"text": "🚀 New run", "key": "story", "action": _new_game}],
		"save_path": SAVE_PATH,
		"resume": _continue_game,
		"restart": _new_game,
		"board": "Best net worth",
		"board_note": "Your best net worth: clean credits, ship and cargo, 30% of dirty credits, minus debts.",
		# A new run deletes the save: no ⚡ Quick Play next to ▶ Resume.
		"quick_with_save": false,
		"options": _add_options,
	})
	add_child(home)
	if info:
		add_child(info)
	# Cloud progress (owner 2026-12-15 for both Runners: "new save wins"): the copy saved last is kept,
	# so a new run is never replaced by an older run's cloud copy. The score is the save's time stamp.
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("runner2", SAVE_PATH, _saved_at, _on_cloud_loaded)
		add_child(cloud)
	# Must stay the last child so its tab sits above any dialog (the kit frees it).
	add_child(SettingsDrawer.new())

## Under RESUME on the Landing: "Day 12 · Luna Port".
func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not (d.get("engine") is Dictionary):
		return ""
	var loc := str(d.engine.get("loc", ""))
	var where := UI.world_name(loc) if D.WORLDS.has(loc) else (UI.sector_name(str(d.engine.get("sector", ""))) if D.SECTORS.has(str(d.engine.get("sector", ""))) else "")
	return (tr("Day %d") % int(d.engine.get("day", 1))) + (" · " + where if where != "" else "")

## A ship's outline and a ringed planet in the kit's glow style.
func _draw_home_logo(c: Control) -> void:
	var mid := c.size / 2.0
	var u := minf(c.size.x, c.size.y * 1.6) / 220.0
	HomeKit.glow_circle(c, mid + Vector2(30, -4) * u, 34.0 * u, Color("ffb547"), 3.0, 0.1)
	var ship := PackedVector2Array([Vector2(-70, 20), Vector2(-10, 0), Vector2(-70, -20), Vector2(-56, 0)])
	var pts := PackedVector2Array()
	for p in ship:
		pts.append(mid + p * u)
	HomeKit.glow_polyline(c, pts, ACCENT, 3.0, true)

# ================================================================ runs

## 🚀 New run (and ↺ Restart): character creation first; the save is deleted only when the new
## captain starts (‹ Back on its first page leaves the old run alone).
func _new_game(notice: String = "") -> void:
	_clear_play()
	started = false
	engine = null
	screen = "create"
	creator = CreateView.new()
	creator._note = notice
	add_child(creator)
	move_child(creator, home.get_index())
	creator.done.connect(_on_created)
	creator.cancelled.connect(_on_create_cancelled)

func _on_created(cap: Dictionary) -> void:
	SaveUtil.delete(SAVE_PATH)
	_close_creator()
	engine = Engine_.new()
	engine.reset(0, cap)
	started = true
	_won_reported = false
	_save_game()          # the captain exists from here on: Home during the film keeps her
	_show_film()

## The opening film before a new captain's first step (runner2_film.gd). Its words are the first six
## prologue cards, so only the last card follows it.
func _show_film() -> void:
	_clear_play()
	screen = "film"
	film = Film.new()
	film.captain = str(engine.captain.name)
	film.hero_model = _hero_model()
	add_child(film)
	move_child(film, home.get_index())
	film.done.connect(_on_film_done)
	_music("calm")

func _on_film_done() -> void:
	if film != null and is_instance_valid(film):
		film.queue_free()
	film = null
	_cut_prologue = true
	_start_play()
	_cut_prologue = false

func _hero_model() -> String:
	return {"Male": "Soldier_Male", "Female": "Soldier_Female"}.get(str(engine.captain.get("gender", "")) if engine != null else "", "BlueSoldier_Male")

## ⚙ Options > Watch the opening: the film again, over the paused game.
func _watch_opening() -> void:
	if get_node_or_null("FilmAgain") != null:
		return
	var f := Film.new()
	f.name = "FilmAgain"
	f.replay = true
	var d = SaveUtil.read(SAVE_PATH)
	var cap: Dictionary = engine.captain if engine != null else (d.engine.get("captain", {}) if d is Dictionary and d.get("engine") is Dictionary else {})
	f.captain = str(cap.get("name", Engine_.default_captain().name))
	f.hero_model = {"Male": "Soldier_Male", "Female": "Soldier_Female"}.get(str(cap.get("gender", "")), "BlueSoldier_Male")
	add_child(f)
	f.done.connect(f.queue_free)

func _on_create_cancelled() -> void:
	_close_creator()
	home.show_home()

func _close_creator() -> void:
	if creator != null and is_instance_valid(creator):
		creator.queue_free()
	creator = null

## ▶ Resume: the last autosave. A run from pack v1 (the old galaxy) can't carry over: it starts a
## new captain, and the records (🏆, 🏅, stats) stay (owner 2026-11-07).
func _continue_game() -> void:
	engine = Engine_.new()
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not (d.get("engine") is Dictionary) or not engine.from_dict(d.engine):
		var old: bool = d is Dictionary and d.get("engine") is Dictionary and Engine_.save_version(d.engine) == 1
		_new_game(UI.tr_s("This run is from the old galaxy and can't continue in the Spiral. Your records, 🏆 and 🏅 are kept. Make a new captain.") if old else "")
		return
	if _demo_sector_locked(str(engine.sector)):   # a run already out past the gate waits, saved
		engine = null
		home.show_home()
		home.open_full("runner2", home._demo_opened)
		return
	started = true
	_won_reported = engine.flags.has("act1_done")
	_start_play()

func _start_play() -> void:
	_clear_play()
	_layer = Control.new()
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_layer)
	move_child(_layer, 0)
	_add_pad()
	_build_hud()
	if engine.loc == "":
		show_map()
	else:
		show_dock()
	_flush_story()
	if not engine.encounter.is_empty():
		show_encounter()
	_music("calm")

func _clear_play() -> void:
	_close_service()
	walk = null
	for n in [_layer, _hud, pad, _over, computer, battle, film]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_layer = null
	_hud = null
	pad = null
	_over = null
	computer = null
	battle = null
	film = null
	map = null
	dock = null
	_card = null

# ================================================================ the Pad

func _add_pad() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	pad = load(PAD_PATH).new()
	pad.layout_override = "stick_4"
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pad)
	move_child(pad, home.get_index())   # under the kit: the pause menu and ⚙ Options cover it
	pad.set_hidden("x", true)
	pad.set_hidden("y", true)
	pad.set_state("info", {"icon": "menu"})
	pad.button_pressed.connect(_on_pad)
	pad.visible = false

# To let the player pick a controller layout later, define here: func _pad() -> Control: return pad
# (the kit's Options then shows "Controls"); owner 2026-10-29: Options hidden for now.

func _on_pad(id: String) -> void:
	if home.is_home_visible() or home.pause_overlay.visible:
		return
	if battle != null and is_instance_valid(battle):
		match id:
			"pause": home.pause()
			"a":
				if not use_3d():
					_battle_next_target()   # in 3D, A is FIRE (held; the battle screen reads it)
			"x": _battle_next_target()
			"y": toggle_view()
			"b": battle._use("shields")
		return
	if _walking():
		match id:
			"pause": home.pause()
			"info": open_computer()
			"a": walk.use_near()
			"b": walk.roll()
			"x": walk.next_weapon()
			"y": walk.grenade()
		return
	match id:
		"pause":
			home.pause()
		"info":
			open_computer()
		"a":
			_pad_a()
		"b":
			_pad_b()
		"y":
			toggle_view()

func _battle_next_target() -> void:
	var sim = battle.sim
	if sim == null:
		return
	for k in range(1, sim.foes.size() + 1):
		var i: int = (sim.target + k) % sim.foes.size()
		if sim.foes[i].alive:
			sim.pick_target(i)
			return

## A: dock at the world in range, jump at the gate, else set course to the selected world.
func _pad_a() -> void:
	if map == null or screen != "map" or _over != null:
		return
	if map.has_method("site_ready") and map.site_ready():
		map.start_work()
	elif map.near != "" and engine.loc == "":
		map.dock_here()
	elif map.at_gate:
		_on_gate(true)
	elif map.selected != "" and map.selected != engine.loc and engine.can_reach(map.selected):
		_set_course(map.selected)

## B: stop the autopilot, or close the course card.
func _pad_b() -> void:
	if map == null or screen != "map":
		return
	if map.target != "":
		map.stop()
	else:
		map.selected = ""
		_close_card()

func _update_pad() -> void:
	if pad == null:
		return
	var fighting: bool = battle != null and is_instance_valid(battle)
	var walking := _walking()
	var on: bool = (screen == "map" and map != null and _over == null and (computer == null or not computer.visible)) or fighting or walking
	pad.visible = on
	if walking:
		var key := "walk%s%s%s%s" % [walk.fight, walk.near_id(), walk.weapons.size(), walk.grenades]
		if key != _pad_keys:
			_pad_keys = key
			# in a fight: X = the next gun (with two or more), Y = a grenade (while any are left)
			pad.set_hidden("x", not (walk.fight and walk.weapons.size() > 1))
			pad.set_hidden("y", not (walk.fight and walk.grenades > 0))
			if walk.fight:
				pad.set_state("x", {"sub": UI.tr_s("Gun").to_upper(), "enabled": true})
				pad.set_state("y", {"sub": "💣 %d" % walk.grenades, "enabled": true})
				pad.set_state("a", {"sub": UI.tr_s("Fire").to_upper(), "enabled": true})
				pad.set_state("b", {"sub": UI.tr_s("Roll").to_upper(), "enabled": true})
			else:
				pad.set_state("a", {"sub": UI.tr_s("Use").to_upper() if walk.near_id() != "" else "", "enabled": walk.near_id() != ""})
				pad.set_state("b", {"sub": "", "enabled": false})
		_hide_pills(on)
		return
	# Y = the view and X = next target exist only on the 3D screens
	var keys := "%s%s" % [use_3d() and on, use_3d() and fighting]
	if keys != _pad_keys:
		_pad_keys = keys
		pad.set_hidden("y", not (use_3d() and on))
		pad.set_hidden("x", not (use_3d() and fighting))
		pad.set_state("y", {"sub": UI.tr_s("View").to_upper(), "enabled": true})
		pad.set_state("x", {"sub": UI.tr_s("Target").to_upper(), "enabled": true})
	if fighting:
		pad.set_state("a", {"sub": UI.tr_s("Fire" if use_3d() else "Target").to_upper(), "enabled": true})
		pad.set_state("b", {"sub": UI.tr_s("Shield").to_upper(), "enabled": true})
	elif on and map != null:
		var a_word := ""
		if map.has_method("site_ready") and map.site_ready():
			a_word = "Ore" if str(map.near_site.kind) == "field" else "Salvage"
		elif map.near != "" and engine.loc == "":
			a_word = "Dock"
		elif map.at_gate:
			a_word = "Jump"
		elif map.selected != "" and map.selected != engine.loc:
			a_word = "Go"
		pad.set_state("a", {"sub": UI.tr_s(a_word).to_upper(), "enabled": a_word != ""})
		pad.set_state("b", {"sub": UI.tr_s("Stop").to_upper() if map.target != "" else "", "enabled": map.target != ""})
	_hide_pills(on)

func _hide_pills(on: bool) -> void:
	if _hud_row != null:
		for b in _hud_row.get_children():
			if b.has_meta("pill"):
				b.visible = not on       # the Pad has its own pause and menu while it shows

## On foot and free to move: no page, card or computer over the walk.
func _walking() -> bool:
	return walk != null and is_instance_valid(walk) and not walk.paused and _over == null \
		and (computer == null or not computer.visible) and get_node_or_null("Story") == null

func _process(_dt: float) -> void:
	if engine == null:
		return
	_update_pad()
	_place_goal()

func _unhandled_input(event: InputEvent) -> void:
	if engine == null or home.is_home_visible() or film != null:
		return
	if _walking():
		if event.is_action_pressed("pad_info"):
			open_computer()
		elif event.is_action_pressed("pad_a") and pad == null:
			walk.use_near()
		elif event.is_action_pressed("pad_b"):
			walk.roll()
		elif InputMap.has_action("pad_x") and event.is_action_pressed("pad_x"):
			walk.next_weapon()
		elif InputMap.has_action("pad_y") and event.is_action_pressed("pad_y"):
			walk.grenade()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		toggle_view()
	elif event.is_action_pressed("pad_info"):
		open_computer()
	elif event.is_action_pressed("pad_a") and pad == null:
		_pad_a()
	elif event.is_action_pressed("pad_b") and pad == null:
		_pad_b()

# ================================================================ HUD

func _build_hud() -> void:
	if _hud != null and is_instance_valid(_hud):
		_hud.queue_free()
	if _goal != null and is_instance_valid(_goal):
		_goal.queue_free()
	# No bar and no frame (STANDARDS §19f): the numbers sit on a soft dark fade.
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_was_narrow = narrow()
	_hud.custom_minimum_size.y = hud_height()
	_hud.offset_bottom = hud_height()
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	move_child(_hud, _layer.get_index() + 1)
	var fade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	gr.colors = PackedColorArray([Color(0.0, 0.01, 0.03, 0.9), Color(0.0, 0.01, 0.03, 0.62), Color(0.0, 0.01, 0.03, 0.0)])
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.offset_bottom = 30
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(fade)
	_hud_row = UI.hbox(12)
	_hud_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_row.offset_left = 14
	_hud_row.offset_right = -14
	_hud_row.offset_top = 4
	_hud_row.offset_bottom = -4
	_hud_row.clip_contents = true
	_hud.add_child(_hud_row)
	_hud_row2 = null
	if _was_narrow:
		# upright (a PC window dragged tall; phones play sideways): two rows instead of a cut-off one
		_hud_row.offset_bottom = -(hud_height() - HUD_H) - 4
		_hud_row2 = UI.hbox(10)
		_hud_row2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_hud_row2.offset_left = 14
		_hud_row2.offset_right = -14
		_hud_row2.offset_top = HUD_H - 10
		_hud_row2.offset_bottom = -4
		_hud_row2.clip_contents = true
		_hud.add_child(_hud_row2)
	# the tracked quest's next step: under the dock pages and cards, over the walk and the flight
	_goal = UI.label("", 18, UI.c("warn"))
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.max_lines_visible = 2
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_goal.anchor_right = 1.0
	_goal.offset_top = hud_height() + 6
	add_child(_goal)
	move_child(_goal, _layer.get_index() + 1)
	refresh_hud()

func narrow() -> bool:
	return size.x > 0.0 and size.x < 700.0

## The window turned upright or back: the status bar and the open page lay themselves out again.
func _on_resized() -> void:
	if engine == null or _hud == null or narrow() == _was_narrow:
		return
	_build_hud()
	if dock != null and is_instance_valid(dock):
		dock.rebuild()

## A status-bar icon: no side margins, so three of them leave the place name its room.
func _slim(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := UI.bare_box(UI.c("accent"), st)
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		b.add_theme_stylebox_override(st, sb)

## Two bars, drawn (an emoji pause glyph shows as a coloured tile: STANDARDS §20.14).
func _draw_pause(b: Button) -> void:
	var col := Color.WHITE if b.is_hovered() else UI.c("accent")
	var mid := b.size / 2.0
	for dx in [-8.0, 4.0]:
		b.draw_rect(Rect2(mid + Vector2(dx - 1.0, -11.0), Vector2(7, 22)), Color(0, 0, 0, 0.7))
		b.draw_rect(Rect2(mid + Vector2(dx, -10.0), Vector2(5, 20)), col)

func refresh_hud() -> void:
	if _hud_row == null or engine == null:
		return
	for ch in _hud_row.get_children():
		ch.queue_free()
	var row2: HBoxContainer = _hud_row
	if _hud_row2 != null and is_instance_valid(_hud_row2):
		row2 = _hud_row2
		for ch in _hud_row2.get_children():
			ch.queue_free()
	var pause := UI.button("", home.pause, UI.c("accent"), 22, 42)
	pause.custom_minimum_size.x = 46
	pause.set_meta("pill", true)
	pause.draw.connect(_draw_pause.bind(pause))
	pause.mouse_entered.connect(pause.queue_redraw)
	pause.mouse_exited.connect(pause.queue_redraw)
	_hud_row.add_child(pause)
	var menu := UI.button("☰" if row2 != _hud_row else "☰ " + UI.tr_s("Menu"), open_computer, UI.c("accent"), 20, 42)
	menu.set_meta("pill", true)
	_hud_row.add_child(menu)
	var bits := [
		[UI.tr_s("Day %d") % engine.day, UI.c("dim")],
		[UI.clean_txt(engine.clean), UI.c("clean")],
		[UI.dirty_txt(engine.dirty), UI.c("dirty")],
		["⛽ %d/%d" % [int(engine.fuel), engine.tank()], UI.c("warn") if engine.fuel < 3.0 else UI.c("text")],
		["🛡 %d/%d" % [engine.hull, engine.max_hull()], UI.c("bad") if engine.hull < engine.max_hull() / 3 else UI.c("text")],
		["🔥 " + UI.tr_s(engine.heat_tier()), _heat_color(engine.heat_of())],
	]
	# the Paragon and Outlaw bars show once either has moved
	if int(engine.bars.paragon) > 0 or int(engine.bars.outlaw) > 0:
		bits.append(["☀%d ☾%d" % [int(engine.bars.paragon), int(engine.bars.outlaw)], UI.c("dim")])
	if engine.debt > 0:
		bits.append([UI.tr_s("Debt %s") % UI.num(engine.debt), UI.c("bad")])
	for i in bits.size():
		# two rows: money, fuel and hull stay on top; the day, the heat and the rest go under them
		var l := UI.label(bits[i][0], 20, bits[i][1])
		(_hud_row if row2 == _hud_row or i in [1, 2, 3, 4] else row2).add_child(l)
	var fighting: bool = battle != null and is_instance_valid(battle)
	var where := UI.world_name(engine.loc) if engine.loc != "" else UI.sector_name(engine.sector)
	if walk != null and is_instance_valid(walk) and place != "port":
		where = UI.tr_s({"ship": "Aboard your ship", "wreck": "Aboard the wreck", "deck": "Cargo deck", "gamma": "Berth Gamma 7", "office": "Office nine", "brig": "Raider's brig", "core": "The Keeper's chair", "home": "Your quarters"}.get(place, "")) + " · " + where
	# the place takes what room is left and shortens with "…" (it used to run off the right edge)
	var wl := UI.label("📍 " + where, 20, UI.c("accent"))
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wl.clip_text = true
	wl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	wl.custom_minimum_size.x = 60
	row2.add_child(wl)
	if use_3d() and ((screen == "map" and map != null) or fighting):
		var cam := UI.button("🎥", toggle_view, UI.c("accent"), 22, 42)
		cam.custom_minimum_size.x = 40
		_slim(cam)
		cam.tooltip_text = UI.tr_s("View")
		row2.add_child(cam)
	if screen == "map" and map != null and not fighting and WalkView.has_models():
		var legs := UI.button("🚶", _leave_helm, UI.c("accent"), 22, 42)
		legs.custom_minimum_size.x = 40
		_slim(legs)
		legs.tooltip_text = UI.tr_s("Aboard your ship")
		row2.add_child(legs)
	if screen == "map" and map != null and not fighting:
		var ov := UI.button("🔭", _toggle_overview, UI.c("accent"), 22, 42)
		ov.custom_minimum_size.x = 40
		_slim(ov)
		ov.tooltip_text = UI.tr_s("Map")
		row2.add_child(ov)
	_refresh_goal()

# ---------------------------------------------------------------- what to do now

## The quest the line under the status bar follows: the story's own first, else the oldest side quest.
func _tracked_quest() -> String:
	var act: Array = engine.active_quests()
	for id in S.MAIN_ORDER:
		if act.has(id):
			return id
	return "" if act.is_empty() else str(act[0])

## The world that step points at ("" = no single world).
func _goal_world() -> String:
	if engine == null:
		return ""
	var id := _tracked_quest()
	if id == "":
		for c in engine.contracts:
			return str(c.from if c.get("done", false) else c.to)
		return ""
	var st: Dictionary = S.QUESTS[id].step
	match str(st.type):
		"tour":
			var seen: Array = engine.quests[id].get("visited", [])
			for w in st.to:
				if not seen.has(w):
					return str(w)
		"flag":
			for f in STORY_FIGHTS:
				if str(STORY_FIGHTS[f].quest) == id:
					return str(STORY_FIGHTS[f].world)
		"pay":
			return D.HUB_WORLD
		"jump":
			return ""
	return str(st.get("to", st.get("at", "")))

## The next step in plain words: "★ What Marrow Left: go aboard and open the cargo hold".
func objective_text() -> String:
	if engine == null:
		return ""
	var id := _tracked_quest()
	if id == "":
		for c in engine.contracts:
			return "◇ " + UI.tr_s("Contract: fly to %s") % UI.world_name(str(c.from if c.get("done", false) else c.to))
		return "◇ " + UI.tr_s("No job on hand: see a port's Job board")
	var q: Dictionary = S.QUESTS[id]
	var st: Dictionary = q.step
	var pr: Array = engine.quest_progress(id)
	var gw := _goal_world()
	var what := ""
	if engine.can_complete(id) and engine.needs_hand_in(id):
		what = UI.tr_s("hand it in at the Port desk")
	else:
		match str(st.type):
			"deliver":
				if int(pr[0]) < int(pr[1]):
					what = UI.tr_s("buy %d x %s (%d/%d) for %s") % [int(st.qty), UI.good_name(str(st.good)), int(pr[0]), int(pr[1]), UI.world_name(str(st.to))]
				else:
					what = UI.tr_s("bring the %s to %s") % [UI.good_name(str(st.good)), UI.world_name(str(st.to))]
			"pay":
				what = UI.tr_s("pay off your debt (%s left)") % UI.num(engine.debt)
			"spend":
				what = UI.tr_s("save up %s") % UI.num(int(st.amount))
			"reach":
				what = UI.tr_s("fly to %s") % UI.world_name(str(st.to))
			"jump":
				what = UI.tr_s("take the gate to %s") % UI.sector_name(str(st.to))
			"scans":
				what = UI.tr_s("pass patrol scans (%d/%d)") % [int(pr[0]), int(pr[1])]
			"fights":
				what = UI.tr_s("win fights in space (%d/%d)") % [int(pr[0]), int(pr[1])]
			"salvage":
				what = UI.tr_s("strip wrecks (%d/%d)") % [int(pr[0]), int(pr[1])]
			"crew":
				what = UI.tr_s("hire crew (%d/%d)") % [int(pr[0]), int(pr[1])]
			"battle":
				what = UI.tr_s("win the fight at %s") % UI.world_name(gw) if gw != "" else UI.tr_s("win the fight")
			"tour":
				what = UI.tr_s("visit %s (%d/%d)") % [UI.world_name(gw), int(pr[0]), int(pr[1])]
			"flag":
				if id == "K01":
					what = UI.tr_s("go aboard your ship and open the cargo hold")
				elif gw != "" and engine.loc == gw:
					what = UI.tr_s("find the red sign in this port")
				elif gw != "":
					what = UI.tr_s("fly to %s") % UI.world_name(gw)
	if what == "":
		return ""
	return ("★ " if str(q.get("kind", "")) == "main" else "◇ ") + UI.tr_s(str(q.title)) + ": " + what

## The thing to walk to for that step, as a sign's use id ("" = none in this place): the walk marks it ★.
func goal_use() -> String:
	if engine == null or walk == null or not is_instance_valid(walk):
		return ""
	var aboard: bool = place == "ship"
	if place != "port" and not aboard:
		return ""
	var id := _tracked_quest()
	if id == "":
		if aboard:
			return "airlock" if engine.loc != "" else "helm"
		return "jobs" if engine.contracts.is_empty() else "ship"
	var st: Dictionary = S.QUESTS[id].step
	if engine.can_complete(id) and engine.needs_hand_in(id):
		return "airlock" if aboard else "desk"
	if id == "K01":
		return "hold" if aboard else "ship"
	var gw := _goal_world()
	if str(st.type) == "flag" and gw == engine.loc:
		return "airlock" if aboard else "story"
	if str(st.type) == "deliver" and engine.qty(str(st.good)) < int(st.qty) and engine.loc != "" and engine.trades(str(st.good)):
		return "airlock" if aboard else "market"
	if str(st.type) == "crew" and not aboard:
		return "crew_hire"
	if str(st.type) == "pay" and engine.loc == D.HUB_WORLD:
		return "airlock" if aboard else "kessel"
	if gw != "" and gw == engine.loc:
		return "airlock" if aboard else ""     # already where the job is: nothing sends you away
	return "helm" if aboard else "ship"

func _refresh_goal() -> void:
	if _goal == null or not is_instance_valid(_goal):
		return
	_goal.text = objective_text()
	_place_goal()

## Shown on foot (not in a fight) and at the helm; pages, cards and the computer cover it.
func _place_goal() -> void:
	if _goal == null or not is_instance_valid(_goal):
		return
	var flying: bool = screen == "map" and map != null and is_instance_valid(map) and (walk == null or not is_instance_valid(walk))
	var afoot: bool = walk != null and is_instance_valid(walk) and not walk.fight
	var busy: bool = (battle != null and is_instance_valid(battle)) or film != null or home.is_home_visible() or _over != null
	_goal.visible = (flying or afoot) and not busy and _goal.text != ""
	# at the helm (outside view) the radar has the top-left corner: the line goes under it
	var top := hud_height() + 6.0
	if flying and map.get("cockpit") == false:
		top = hud_height() + 32.0 + size.y * 0.17
	_goal.offset_left = 14.0
	_goal.offset_right = -14.0 if size.x < 700.0 else -size.x * 0.4
	if not is_equal_approx(_goal.offset_top, top):
		_goal.offset_top = top
		_goal.offset_bottom = top + 28.0

func _toggle_overview() -> void:
	if map != null:
		map.toggle_overview()

func _heat_color(h: float) -> Color:
	if h > 60.0:
		return UI.c("bad")
	if h > 20.0:
		return UI.c("warn")
	return UI.c("text")

func hud_height() -> float:
	if _hud == null or not is_instance_valid(_hud):
		return 0.0
	return HUD_H + 36.0 if _was_narrow else HUD_H

# ================================================================ review hooks
# For `python tools/hub.py boxes runner2` (tools/box_steps.json, STANDARDS §19f.6): each opens one
# screen of a fresh test run so its boxes can be counted and its picture looked at. The game itself
# never calls them. The test run is never sent to the player's account.

func review_play() -> void:
	if cloud != null:
		cloud.queue_free()
		cloud = null
	set_meta("no_focus_pause", true)
	home.hide_home()
	_close_creator()
	engine = Engine_.new()
	engine.reset(0, Engine_.default_captain())
	engine.pending_story = []
	engine.clean = 9000
	engine.dirty = 1200
	started = true
	_start_play()
	_story_queue = []
	_story_layer_close()
	_update_pad()

func _review_port() -> void:
	_close_over()
	_story_queue = []
	_story_layer_close()
	close_computer()
	if engine.loc == "":
		engine.loc = D.HUB_WORLD
	show_dock()

func review_port() -> void:
	_review_port()

func review_desk() -> void:
	_review_port()
	open_service("list")

func review_market() -> void:
	_review_port()
	open_service("market")

func review_shipyard() -> void:
	_review_port()
	open_service("shipyard")

func review_jobs() -> void:
	_review_port()
	open_service("jobs")

func review_computer() -> void:
	_review_port()
	open_computer("inventory")

func review_skills() -> void:
	_review_port()
	open_computer("skills")

func review_ship() -> void:
	_review_port()
	show_walk("ship")

func review_space() -> void:
	_review_port()
	show_map()

func review_card() -> void:
	_review_port()
	_show_result([UI.tr_s("The deck is clear. The port pays you %s.") % UI.clean_txt(300)], _close_over)

func review_story() -> void:
	_review_port()
	_story_queue = Array(D.STORY["prologue"]).slice(0, 2)
	_story_i = 0
	_show_story_card()

func review_fight() -> void:
	_review_port()
	start_fight("deck", 300, "clean")

## A ship fight against pirates (the review's save is thrown away with its folder).
func review_battle() -> void:
	_review_port()
	show_map()
	engine._open_battle("pirate", "review")
	show_encounter()

func review_create() -> void:
	home.hide_home()
	_clear_play()
	engine = null
	_new_game()
	creator._go("race")

# ================================================================ screens

func _swap(view: Control) -> void:
	for ch in _layer.get_children():
		ch.queue_free()
	map = null
	dock = null
	walk = null
	_card = null
	_layer.add_child(view)

func show_map() -> void:
	screen = "map"
	_close_service()
	map = FlightView.new() if use_3d() else MapView.new()
	if use_3d():
		map.cockpit = bool(_prefs.cockpit)
	map.engine = engine
	map.pad = pad
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m = map
	_swap(m)
	map = m
	map.world_tapped.connect(_on_world_tapped)
	map.arrived.connect(_on_arrived)
	map.encounter_opened.connect(show_encounter)
	map.near_changed.connect(_on_near)
	map.gate_changed.connect(_on_gate)
	if map.has_signal("site_changed"):
		# the 3D flight only: asteroid fields, wrecks and the docking approach
		map.site_open = site_open
		map.site_changed.connect(_on_site)
		map.site_done.connect(_on_site_done)
		map.work_started.connect(_sfx_lib.bind("scifi/laser_small"))
		map.docking_started.connect(_on_docking)
	if engine.loc != "":
		_on_world_tapped(engine.loc)
	refresh_hud()

## Docked: the captain stands in the port (the old list of services is the Port desk's page).
func show_dock() -> void:
	if WalkView.has_models():
		show_walk("port")
		return
	_show_dock_list()

## On foot somewhere: "ship" (her decks), "port" (the world docked at), "wreck" / "deck" (a fight).
func show_walk(where: String) -> void:
	screen = "dock" if engine.loc != "" else "map"
	place = where
	_close_service()
	var w = WalkView.new()
	w.game = self
	w.engine = engine
	w.pad = pad
	w.level = {"ship": Levels.ship(_ship_info()), "port": Levels.port(engine.loc, str(D.WORLDS.get(engine.loc, {}).get("view", "")), _story_spot(), not engine.flags.has("r2_shard_" + engine.loc), UI.tr_s("Your quarters") if engine.loc != "" and Estate.home(engine) == engine.loc else ""), "home": Levels.home(_home_letters()), "gamma": Levels.GAMMA, "office": Levels.OFFICE, "brig": Levels.BRIG, "core": Levels.CORE, "wreck": Levels.WRECK, "deck": Levels.DECK}[where]
	w.sector = engine.sector
	w.fight = where in ["wreck", "deck"] or STORY_FIGHTS.has(where)
	w.hero_model = _hero_model()
	w.gun = 12.0 + 2.0 * float(engine.tier)
	w.uniform = Estate.uniform_color(engine)
	w.weapons = Arms.owned(engine.flags)
	w.weapon = Arms.in_hand(engine.flags)
	w.grenades = int(engine.flags.get("r2_nades", 0))
	# the first two of the crew come along to a fight
	for c in _ship_info().crew:
		if w.allies_info.size() < 2:
			w.allies_info.append({"name": c.name, "race": c.race, "model": Levels.CREW_FOLK[absi(hash(str(c.name))) % Levels.CREW_FOLK.size()]})
	w.hp_max = 100.0 + 10.0 * engine.crew.size()
	w.hp = w.hp_max
	_swap(w)
	walk = w
	w.used.connect(_on_used)
	w.fight_over.connect(_on_fight_over)
	_pad_keys = ""
	refresh_hud()
	_music("techno" if w.fight else "calm")

## A berth, a home or a piece of furniture was bought: count it, save, and show it in the room.
var _estate_dirty := false
func estate_changed() -> void:
	if info:
		info.high("Berths owned", Estate.berths(engine).size())
		info.high("Furniture owned", Estate.furniture(engine).size())
	_estate_dirty = true
	_save_game()

func _home_letters() -> Array:
	var out := []
	for id in Estate.furniture(engine):
		if Estate.FURNITURE.has(id):
			out.append(str(Estate.FURNITURE[id].letter))
	return out

## What the ship's decks show: hull, parts fitted, how full the hold is, who is aboard.
func _ship_info() -> Dictionary:
	var who: Array = []
	for c in engine.crew:
		var cd: Dictionary = S.CREW.get(str(c.id), {})
		who.append({"name": str(cd.get("name", "")), "race": str(cd.get("race", "terran"))})
	return {"ship": engine.ship, "tier": engine.tier, "modules": engine.modules, "specials": engine.specials,
		"fill": float(engine.used(engine.cargo)) / maxf(1.0, float(engine.cargo_cap())), "crew": who,
		"hold_label": "📦  " + UI.tr_s("Marrow's crate") if engine.quest_state("K01") == "active" else ""}

## The story's on-foot business at this port right now: the sign's words, "" = none.
const CAT_LINES := [
	"Debt purrs. Marrow named the cat, and the cat has never paid anybody back.",
	"Debt pushes a head into your hand, then walks off as if it had been your idea.",
	"Debt blinks slowly. On a ship that hides from the Ledger, this is the only one who always knows where you are.",
	"Debt rolls over. It is a trap, and you fall for it anyway.",
]
## What each world's Ledger shard says (in the order they are found; the count wraps).
const SHARD_LINES := [
	"ENTRY: grain, Cradle Reach. Shortage scheduled. Duration: one winter.",
	"ENTRY: Keeper M. Marrow requests leave. Denied. Reason: no successor.",
	"ENTRY: border dispute, Ember Drift. Cost of peace exceeds cost of war. Proceed.",
	"ENTRY: one child, Cradle Station docks. Unpriced. Flag for review.",
	"ENTRY: review of unpriced child. File missing. Keeper's key was used.",
	"ENTRY: Kessel, M. Loan book irregular. One debtor carried at a loss for years.",
	"ENTRY: Ghost Core. No such item exists. This entry does not exist.",
	"ENTRY: thirty years, no unplanned famine. Satisfaction: not a tracked quantity.",
]
const SHARD_PAY := 500

## Pick up this world's Ledger shard: one in every port, 22 in all.
func _take_shard() -> void:
	if engine.loc == "" or engine.flags.has("r2_shard_" + engine.loc):
		return
	engine.flags["r2_shard_" + engine.loc] = true
	var n := shards_found()
	engine.clean += SHARD_PAY
	if info:
		info.high("Ledger shards found", n)
	_sfx("win")
	show_walk("port")
	_show_result([UI.tr_s("Ledger shard %d of %d.") % [n, D.WORLDS.size()], UI.tr_s(SHARD_LINES[(n - 1) % SHARD_LINES.size()]),
		UI.tr_s("You sell the casing for %s. The entry you keep.") % UI.clean_txt(SHARD_PAY)])
	_save_game()

func shards_found() -> int:
	var n := 0
	for w in D.WORLDS:
		if engine.flags.has("r2_shard_" + str(w)):
			n += 1
	return n

## The story's fights on foot: the port and quest that open each one (a red key-card sign in the port),
## the flag a win sets (the quest's "flag" step), and the lines shown. Levels: runner2_levels.gd.
const STORY_FIGHTS := {
	"gamma": {"world": "scrapyard_gamma", "quest": "N03", "flag": "r2_gamma_clear", "name": "Berth Gamma 7",
		"win": "The last machine drops. Berth Gamma 7 is quiet."},
	"office": {"world": "sunken_orbital", "quest": "K04", "flag": "r2_office_clear", "name": "Office nine",
		"win": "The last audit machine sinks under the water. The office is yours."},
	"brig": {"world": "the_cinder_fort", "quest": "K07", "flag": "r2_brig_clear", "name": "Raider's brig",
		"win": "The last raider drops her gun. The brig door is open."},
	# "cards": story cards shown after the win (the quest itself waits for its hand-in: the endings)
	"core": {"world": "the_ledger_core", "quest": "K09", "flag": "r2_core_clear", "name": "The Keeper's chair",
		"win": "The last sentinel falls. The Keeper's room is open.", "cards": "core_talk"},
}

func _story_spot() -> String:
	var f := _story_fight()
	return "" if f == "" else "❗  " + UI.tr_s(str(STORY_FIGHTS[f].name))

## The story fight waiting at this port ("" = none).
func _story_fight() -> String:
	for f in STORY_FIGHTS:
		if engine.loc == str(STORY_FIGHTS[f].world) and engine.quest_state(str(STORY_FIGHTS[f].quest)) == "active" and not engine.flags.has(str(STORY_FIGHTS[f].flag)):
			return f
	return ""

## A step of the story done on foot: its flag, then whatever quest that finishes.
func _story_flag(flag: String) -> void:
	engine.flags[flag] = true
	var done: Array = engine.auto_complete()
	_after_missions(done)
	refresh()
	_flush_story()
	_save_game()

## The captain talks to the crew member at post `i` aboard: their next line (three each, in turn). The
## first talk of a day with each is worth a little loyalty; somebody unpaid and angry says one thing only.
func _talk(i: int) -> void:
	if i < 0 or i >= engine.crew.size():
		return
	var c: Dictionary = engine.crew[i]
	var cid := str(c.id)
	var who := str(S.CREW.get(cid, {}).get("name", ""))
	var lines: Array = CrewTalk.LINES.get(cid, [])
	var out := []
	if int(c.get("loyalty", 50)) < CrewTalk.LOW_AT or lines.is_empty():
		out.append("%s: \"%s\"" % [who, UI.tr_s(CrewTalk.LOW)])
	else:
		var n := int(engine.flags.get("r2_talk_" + cid, 0))
		engine.flags["r2_talk_" + cid] = n + 1
		out.append("%s: \"%s\"" % [who, UI.tr_s(str(lines[n % lines.size()]))])
		if int(engine.flags.get("r2_talked_" + cid, -1)) != int(engine.day):
			engine.flags["r2_talked_" + cid] = int(engine.day)
			if int(c.get("loyalty", 50)) < 100:
				c["loyalty"] = mini(100, int(c.get("loyalty", 50)) + CrewTalk.TALK_LOYALTY)
				out.append(UI.tr_s("Loyalty +%d") % CrewTalk.TALK_LOYALTY)
			var today := 0
			for m in engine.crew:
				if int(engine.flags.get("r2_talked_" + str(m.id), -1)) == int(engine.day):
					today += 1
			if info:
				info.high("Crew talked to in a day", today)
	_show_result(out, _close_over, [["🧑‍🚀 " + UI.tr_s("Crew page"), _talk_page]])
	_save_game()

func _talk_page() -> void:
	_close_over()
	open_computer("crew")

## An armourer keeps a counter in every port but the small outposts (the "camp" plan).
func arms_here() -> bool:
	return WalkView.has_models() and str(Levels.WORLD_PORT.get(engine.loc, ["hall"])[0]) != "camp"

func gun_bought() -> void:
	if info:
		info.high("Guns owned", Arms.owned(engine.flags).size())
	_save_game()

func crew_here() -> bool:
	for cid in S.CREW_ORDER:
		if str(S.CREW[cid].planet) == engine.loc and engine.recruitable.has(cid):
			return true
	return false

## The captain used something on foot.
func _on_used(id: String) -> void:
	_sfx("tap")
	if id.begins_with("talk"):
		_talk(int(id.substr(4)) - 1)
		return
	match id:
		"market", "shipyard", "fixer", "jobs", "office", "laundry", "kessel":
			open_service(id)
		"crew_hire":
			open_service("crew")
		"arms":
			open_service("arms")
		"desk":
			open_service("list")
		"ship":
			_sfx_lib("scifi/door_open")
			show_walk("ship")
		"airlock":
			if engine.loc != "":
				_sfx_lib("scifi/door_open")
				show_walk("port")
			else:
				_show_result([UI.tr_s("Nothing but vacuum out there. Dock first.")], _close_over)
		"helm":
			if engine.loc != "":
				launch()
			else:
				_sfx_lib("scifi/thruster_fire")
				show_map()
		"computer":
			open_computer()
		"crew", "captain":
			open_computer(id)
		"hold":
			if engine.quest_state("K01") == "active":
				_story_flag("r2_crate")   # the prologue: Marrow's crate
				show_walk("ship")
				_flush_story()
			else:
				open_computer("inventory")
		"cat":
			# Marrow's cat. Nothing to gain: it is a cat.
			engine.flags["r2_cat"] = int(engine.flags.get("r2_cat", 0)) + 1
			if info:
				info.add("Times the cat was petted")
			_sfx("tap")
			_show_result([UI.tr_s(CAT_LINES[int(engine.flags.r2_cat) % CAT_LINES.size()])])
		"home":
			_sfx_lib("scifi/door_open")
			show_walk("home")
		"home_out":
			_sfx_lib("scifi/door_open")
			show_walk("port")
		"furnish", "store":
			open_service("berth")
		"bed":
			if Estate.can_rest(engine):
				var slept: Array = Estate.rest(engine, Arms.GRENADE_MAX)
				refresh()
				_save_game()
				_show_result(slept.map(func(l): return UI.tr_s(l)), show_walk.bind("home"))
			else:
				_show_result([UI.tr_s("You slept here last night. The bed will still be here tomorrow.")])
		"trophy":
			var shards := 0
			for k in engine.flags:
				if str(k).begins_with("r2_shard_"):
					shards += 1
			var bosses := 0
			for k in engine.flags:
				if str(k).begins_with("r2_boss_"):
					bosses += 1
			_show_result([UI.tr_s("On the shelves: %d of 22 Ledger shards, %d of 4 bosses' badges, and room for more.") % [shards, bosses]])
		"locker":
			_show_result([UI.tr_s("Your guns, oiled, in a row. Sleeping at home fills your grenade belt.")])
		"chart":
			var bt: Array = engine.best_trade()
			if bt.is_empty():
				_show_result([UI.tr_s("You read the lanes for an hour. Nothing worth hauling from here today.")])
			else:
				_show_result([UI.tr_s("Your own reading of the lanes: buy %s here, sell on %s, about %s profit per crate.") % [UI.good_name(bt[0]), UI.world_name(bt[1]), UI.num(int(bt[2]))]])
		"rover":
			_show_result([UI.tr_s("The rover turns its one eye to you, beeps twice, and goes back to following the lamp.")])
		"tank":
			_sfx("tap")
			if place == "home":
				_show_result([UI.tr_s("Your own fish. Three eyes, all of them on you. You have fed it; it has decided that proves nothing.")])
			elif place == "ship":
				_show_result([UI.tr_s("A ship big enough for a fish at last. One fish, three eyes. It watches you eat and judges every bite.")])
			else:
				_show_result([UI.tr_s("The port's tank. One fish, three eyes, from a sea nobody on the docks could name. It follows your finger along the glass, then looks at you as if you were late.")])
		"shard":
			_take_shard()
		"story":
			if _story_spot() != "":
				_sfx_lib("scifi/door_open")
				start_fight(_story_fight(), 0, "story")

## A port's page (market, shipyard...) over the walk; ‹ Back closes it.
func open_service(page: String) -> void:
	_close_service()
	var d = DockView.new()
	d.game = self
	d.page = page
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(d)
	move_child(d, _hud.get_index())
	dock = d
	if walk != null and is_instance_valid(walk):
		walk.paused = true
	_update_pad()

func close_service() -> void:
	_close_service()
	_update_pad()
	if _estate_dirty and walk != null and is_instance_valid(walk) and place in ["port", "home"]:
		_estate_dirty = false
		show_walk.call_deferred(place)      # the new door / the new furniture stands there now

func _close_service() -> void:
	if dock != null and is_instance_valid(dock):
		dock.queue_free()
	dock = null
	if walk != null and is_instance_valid(walk):
		walk.paused = false

## 🚶 on the flight screen: leave the helm and walk the ship (she drifts; a set course is dropped).
func _leave_helm() -> void:
	if map == null or _over != null:
		return
	show_walk("ship")

# ---------------------------------------------------------------- fights on foot

## Starts a fight on foot. `pay` credits (`money`: clean / dirty) for winning.
func start_fight(where: String, pay: int, money: String) -> void:
	_fight = {"where": where, "pay": pay, "money": money}
	_close_over()
	show_walk(where)

func deck_job_pay() -> int:
	return 260 + 60 * int(engine.tier) + 20 * engine.law_at(engine.loc)

func deck_job_open() -> bool:
	return WalkView.has_models() and engine.has_service("fixer") and int(engine.flags.get("r2_deck_" + engine.loc, -1)) != int(engine.day)

func _on_fight_over(won: bool, binfo: Dictionary) -> void:
	var lines := []
	var where := str(_fight.get("where", "wreck"))
	# grenades thrown are gone, win or lose; the gun in hand stays in hand
	engine.flags["r2_nades"] = int(binfo.get("nades", 0))
	engine.flags["r2_gun"] = str(binfo.get("gun", "pistol"))
	if info and int(binfo.get("nade_best", 0)) > 0:
		info.high("Most enemies downed by one grenade", int(binfo.nade_best))
	if won:
		var pay := int(_fight.get("pay", 0))
		if STORY_FIGHTS.has(where):
			lines.append(UI.tr_s(str(STORY_FIGHTS[where].win)))
		elif str(_fight.get("money", "dirty")) == "dirty":
			engine.dirty += pay
			lines.append(UI.tr_s("The wreck is yours. You strip it for %s.") % UI.dirty_txt(pay))
		else:
			engine.clean += pay
			lines.append(UI.tr_s("The deck is clear. The port pays you %s.") % UI.clean_txt(pay))
		engine.flags["r2_boardings"] = int(engine.flags.get("r2_boardings", 0)) + 1
		if binfo.get("boss", false) and not engine.flags.has("r2_boss_" + where):
			engine.flags["r2_boss_" + where] = true
			if info:
				info.add("Bosses beaten")
		if info:
			info.high("Most fights won on foot", int(engine.flags.r2_boardings))
			if where == "office":
				info.add("Office nine cleared")
			elif where == "brig":
				info.add("Brig cleared")
			elif where == "core":
				info.add("Ledger Core cleared")
				info.high("Best health left at the Ledger Core", int(binfo.get("hp", 0)))
		_sfx("win")
	else:
		var loss: int = mini(engine.hull - 1, maxi(1, engine.max_hull() / 6))
		engine.hull -= loss
		lines.append(UI.tr_s("You drag yourself back through the airlock. They shot up the lock on your way out: hull -%d.") % loss)
	if where == "deck":
		engine.flags["r2_deck_" + engine.loc] = int(engine.day)
	_fight = {}
	if won and STORY_FIGHTS.has(where):
		if not engine.flags.has(str(STORY_FIGHTS[where].flag)) and STORY_FIGHTS[where].has("cards"):
			engine.pending_story.append(str(STORY_FIGHTS[where].cards))
		engine.flags[str(STORY_FIGHTS[where].flag)] = true
		var done: Array = engine.auto_complete()
		_after_missions(done)
	if engine.loc != "":
		show_walk("port")
	else:
		show_map()
	_show_result(lines, _flush_story if won and STORY_FIGHTS.has(where) else Callable())
	_save_game()

func _show_dock_list() -> void:
	screen = "dock"
	var d = DockView.new()
	d.game = self
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_swap(d)
	dock = d
	refresh_hud()

## The dock asks to leave: back to the map, the ship over its world.
func launch() -> void:
	_sfx_lib("scifi/thruster_fire")
	show_map()

func refresh() -> void:
	refresh_hud()
	if dock != null and is_instance_valid(dock):
		dock.rebuild()
	if computer != null and is_instance_valid(computer) and computer.visible:
		computer.rebuild()
	_report_stats()

# ---------------------------------------------------------------- the map's cards

func _close_card() -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null

## A card in the top-right corner, as tall as what it says (the worlds stay visible around it).
func _side_card() -> VBoxContainer:
	_close_card()
	_card = UI.panel(0.94)
	_card.anchor_left = 1.0
	_card.anchor_right = 1.0
	_card.anchor_top = 0.0
	_card.anchor_bottom = 0.0
	_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = -340
	_card.offset_right = -10
	_card.offset_top = hud_height() + 10
	_layer.add_child(_card)
	var box := UI.vbox(6)
	_card.add_child(box)
	return box

func _on_world_tapped(w: String) -> void:
	if w == "":
		_close_card()
		return
	var wd: Dictionary = D.WORLDS[w]
	var box := _side_card()
	box.add_theme_constant_override("separation", 3)
	box.add_child(UI.label(UI.world_name(w), 26, UI.c("accent")))
	var desc := UI.label(UI.tr_s(wd.desc), 16, UI.c("dim"), true)
	desc.max_lines_visible = 2
	box.add_child(desc)
	# one line: who holds it (your standing) and the law
	var fac := UI.faction_name(wd.faction)
	var rep_txt: String = "" if wd.faction == "none" else " %d%%" % engine.rep_pct(wd.faction)
	var law: int = engine.law_at(w)
	box.add_child(UI.label("%s%s · %s" % [fac, rep_txt, UI.tr_s("Law %d/5") % law], 17, UI.c("warn") if law >= 4 else UI.c("text")))
	if engine.port_closed(w):
		box.add_child(UI.label(UI.tr_s("Hostile: their ships attack on sight."), 17, UI.c("bad"), true))
	var notes := []
	if wd.black:
		notes.append(UI.tr_s("Black market") if engine.flags.has("black_market") else UI.tr_s("Black market (closed to you)"))
	if wd.blind:
		notes.append(UI.tr_s("Blind spot: the Ledger can't see here"))
	if engine.events.has(w):
		for e in D.EVENTS:
			if e.id == engine.events[w].id:
				notes.append("⚠ " + UI.tr_s(e.name))
	if _goal_world() == w:
		notes.append("★ " + UI.tr_s("Your job is here"))
	if not notes.is_empty():
		box.add_child(UI.label(" · ".join(notes), 16, UI.c("warn"), true))
	if w == engine.loc:
		box.add_child(UI.label(UI.tr_s("You are docked here."), 17, UI.c("go")))
		box.add_child(UI.solid("⚓ " + UI.tr_s("Back to port"), show_dock, UI.c("go"), 22, 52))
		return
	var dist: float = engine.ship_pos.distance_to(engine.pos_of(w))
	var need: float = engine.fuel_for(dist)
	var days: int = engine._days_for(dist)
	box.add_child(UI.label("⛽ %d/%d · %s" % [int(ceil(need)), int(engine.fuel), UI.tr_s("About 1 day") if days == 1 else UI.tr_s("About %d days") % days], 17, UI.c("bad") if need > engine.fuel else UI.c("text")))
	var raid := int(round(engine.raid_risk(dist) * 100.0))
	var risk := UI.tr_s("Raiders %d%%") % raid
	if engine.can_sniff():
		risk += " · " + UI.tr_s("Patrol scan %d%%") % int(engine.scan_chance(w) * 100)
	box.add_child(UI.label(risk, 17, UI.c("bad") if raid >= 15 else UI.c("dim")))
	var go := UI.solid("🚀 " + UI.tr_s("Set course"), _set_course.bind(w), UI.c("go"), 22, 52)
	go.disabled = need > engine.fuel + 0.001
	box.add_child(go)
	if go.disabled:
		box.add_child(UI.label(UI.tr_s("Not enough fuel. Refuel at a port."), 16, UI.c("bad"), true))

func _set_course(w: String) -> void:
	_close_card()
	if engine.loc != "":
		_sfx_lib("scifi/thruster_fire")
	map.set_course(w)
	refresh_hud()

func _on_near(w: String) -> void:
	if map == null or map.target != "":
		return
	if w == "":
		_close_card()
		return
	var box := _side_card()
	box.add_child(UI.label(UI.world_name(w), 26, UI.c("accent")))
	box.add_child(UI.solid("⚓ " + UI.tr_s("Dock here"), map.dock_here, UI.c("go"), 22, 52))

func _on_docking() -> void:
	_close_card()
	_sfx_lib("scifi/thruster_fire")

# ---------------------------------------------------------------- asteroid fields and wrecks (3D flight)

## Is there anything left at a site: ore today (Sites.FIELD_PULLS loads a day) / a wreck not yet stripped.
func site_open(sd: Dictionary) -> bool:
	if str(sd.kind) == "field":
		return _field_left(sd) > 0
	return int(engine.day) - int(engine.flags.get("r2_wreck_" + str(sd.id), -99)) >= Sites.WRECK_DAYS

func _field_left(sd: Dictionary) -> int:
	var st: Array = engine.flags.get("r2_field_" + str(sd.id), [-1, 0])
	return Sites.FIELD_PULLS - (int(st[1]) if int(st[0]) == int(engine.day) else 0)

## The ship is in reach of a field or a wreck (sd = {} when it leaves).
func _on_site(sd: Dictionary) -> void:
	if map == null or map.target != "":
		return
	if sd.is_empty():
		_close_card()
		return
	var box := _side_card()
	var field := str(sd.kind) == "field"
	box.add_child(UI.label(("⛏ " + UI.tr_s("Asteroid field")) if field else ("🛰 " + UI.tr_s("Wreck")), 26, UI.c("accent")))
	if field:
		var left := _field_left(sd)
		box.add_child(UI.label(UI.tr_s("Ore seams left today: %d of %d.") % [left, Sites.FIELD_PULLS] if left > 0 else UI.tr_s("Mined out for today. The seams show again tomorrow."), 17, UI.c("dim"), true))
		if left > 0:
			box.add_child(UI.solid("⛏ " + UI.tr_s("Cut ore"), map.start_work, UI.c("go"), 22, 52))
	elif site_open(sd):
		box.add_child(UI.label(UI.tr_s("A dead ship, tumbling. Nobody has been through it yet."), 17, UI.c("dim"), true))
		box.add_child(UI.solid("🛰 " + UI.tr_s("Strip the wreck"), map.start_work, UI.c("go"), 22, 52))
	else:
		box.add_child(UI.label(UI.tr_s("Picked clean. Something new may drift in within %d days.") % Sites.WRECK_DAYS, 17, UI.c("dim"), true))

## The cutting beam finished its work: the hold fills (ore; now and then alloys) or the wreck pays out
## (the engine's own salvage rule, the one a derelict met in flight uses).
func _on_site_done(sd: Dictionary) -> void:
	var lines := []
	if str(sd.kind) == "field":
		var room: int = engine.space_for("ore")
		if room <= 0:
			_show_result([UI.tr_s("No room in the hold.")], _site_after)
			return
		var n: int = mini(engine.rng.randi_range(1, 3), room)
		engine._stow("ore", n)
		lines.append(UI.tr_s("The beam cuts a seam loose: %d x %s into the hold.") % [n, UI.good_name("ore")])
		if engine.rng.randf() < 0.15 and engine.space_for("alloys") > 0:
			engine._stow("alloys", 1)
			lines.append(UI.tr_s("And a lump somebody already smelted: 1 x %s.") % UI.good_name("alloys"))
		var used: int = Sites.FIELD_PULLS - _field_left(sd)
		engine.flags["r2_field_" + str(sd.id)] = [int(engine.day), used + 1]
		if info:
			info.add("Ore mined", n)
	else:
		engine.flags["r2_wreck_" + str(sd.id)] = int(engine.day)
		lines = engine._salvage(false)
		if info:
			info.add("Wrecks stripped in space")
	_sfx("win")
	refresh()
	_show_result(lines, _site_after)
	_save_game()

func _site_after() -> void:
	_close_over()
	if map != null and map.has_method("site_ready") and not map.near_site.is_empty():
		_on_site(map.near_site)

## The sector's gate: jump to another sector (Veil Expanse and Ember Drift open after Act I).
func _on_gate(at: bool) -> void:
	if map == null or map.target != "":
		return
	if not at:
		_close_card()
		return
	var box := _side_card()
	box.add_child(UI.label("⟁ " + UI.tr_s("Gate"), 26, UI.c("accent")))
	box.add_child(UI.label(UI.tr_s("A jump costs %d fuel and a day.") % int(engine.JUMP_FUEL), 17, UI.c("dim"), true))
	for s in D.SECTOR_ORDER:
		if s == engine.sector:
			continue
		var b := UI.button("→ " + UI.sector_name(s), _jump.bind(s), UI.c("go"), 22, 46)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not engine.sector_open(s) or engine.fuel < engine.JUMP_FUEL
		box.add_child(b)
		if not engine.sector_open(s):
			box.add_child(UI.label(UI.tr_s("Act III, a later update.") if s == "hollow_deep" else UI.tr_s("Opens after Act I (Ghost in the Net)."), 15, UI.c("dim"), true))

## The hub demo (owner 2026-12-24): Act I, all of it in Cradle Reach, which stays open for good. The gate
## to the other sectors is the full game; the card comes there, and once when Act I ends.
const DEMO_SECTOR := "cradle_reach"

func _demo_sector_locked(s: String) -> bool:
	return s != DEMO_SECTOR and HomeKit.demo("runner2")

func _jump(s: String) -> void:
	if _demo_sector_locked(s):
		home.open_full("runner2", _jump.bind(s))
		return
	if not engine.jump(s):
		return
	_sfx_lib("scifi/space_engine_large")
	_close_card()
	map.reload()
	refresh()
	_save_game()

func _on_arrived(w: String) -> void:
	_close_card()
	var enc: Dictionary = engine.arrive(w)
	_sfx_lib("scifi/door_open")
	if info:
		info.add("Runs")
	var done: Array = engine.auto_complete()
	_after_missions(done)
	show_dock()
	_flush_story()
	if not enc.is_empty() or not engine.encounter.is_empty():
		show_encounter()
	refresh()

func _after_missions(done: Array) -> void:
	for id in done:
		_sfx("win")
		if info:
			if id == "N02":
				info.add("Debt paid")
			elif id == "N03":
				info.add("Runner")
			elif id == "N12":
				info.add("Act I")
	if done.has("N12") and HomeKit.demo("runner2"):
		home.open_full("runner2")
	if engine.flags.has("act1_done") and not _won_reported and info:
		_won_reported = true
		info.result("win")

# ================================================================ encounters

const ENC_ART := {"inspect": "", "scan_pass": "", "scan_clean": "", "scan_blind": "", "scan_lucky": "", "pirates": "sky_dragon",
	"battle": "sky_dragon", "battle_offer": "", "derelict": "world_asteroid", "salvage_site": "", "distress": "sky_milkyway",
	"pod": "sky_milkyway", "bargain": "sky_ridge", "no_fuel": "sky_ridge", "sun": "system_star", "black_hole": "hazard_blackholes",
	"meteors": "hazard_meteors", "flare": "system_star", "tip": "sky_ridge", "convoy": "sky_milkyway", "blockade": "sky_dragon"}
const ENC_TITLE := {"inspect": "Patrol inspection", "scan_pass": "Patrol scan", "scan_clean": "Patrol scan",
	"scan_blind": "Patrol scan", "scan_lucky": "Patrol scan", "pirates": "Raiders", "battle": "Combat",
	"battle_offer": "Ships ahead", "derelict": "A derelict", "salvage_site": "The wreck field", "distress": "Distress beacon",
	"pod": "A cargo pod", "bargain": "A Faustian bargain", "no_fuel": "Out of fuel", "sun": "Stellar heat",
	"black_hole": "A black hole", "meteors": "Meteor shower", "flare": "Solar flare", "tip": "An informant", "convoy": "A convoy", "blockade": "Blockade"}
const ENC_TEXT := {
	"convoy": "A freighter and two escorts, holding the lane. Their captain asks your business.",
	"blockade": "Warships hold a line round the port. Nobody gets in without their say.",
	"inspect": "The scan found something. An officer is coming aboard.",
	"scan_pass": "A patrol sweeps your ship. The hidden hold stays hidden.",
	"scan_clean": "A patrol sweeps your ship. Nothing to find.",
	"scan_blind": "A patrol sweeps your ship, but the solar flare blinds their scanners.",
	"scan_lucky": "The scan should have found your cargo. A glitch in their scanner says otherwise. Lucky.",
	"pirates": "Raiders block your path and hail you: pay, or else.",
	"battle_offer": "Weapons are powering up out there.",
	"derelict": "A dead freighter drifts past, its hold torn open.",
	"salvage_site": "Wrecks drift all around the port. Some still hold cargo.",
	"distress": "A beacon: a small ship with a dead engine asks for help.",
	"pod": "A sealed cargo pod tumbles past. Someone dumped it in a hurry.",
	"bargain": "A smooth voice offers you credits for nothing. Well, for a little bad luck.",
	"no_fuel": "The tank is dry. The ship drifts.",
	"sun": "You flew too close to the star.",
	"black_hole": "A black hole between the orbits.",
	"meteors": "You fly straight into a meteor shower.",
	"flare": "A solar flare washes over the sector. For a while, no scanner works: your next scan sees nothing.",
	"tip": "A voice on a private channel has something to sell, free this time.",
}

func _enemy_sprite(enemy: String) -> Texture2D:
	return SpriteLib.texture(str(D.ENEMIES[enemy].sprite)) if D.ENEMIES.has(enemy) else null

func show_encounter() -> void:
	if engine.encounter.is_empty():
		return
	_close_over()
	var kind := str(engine.encounter.kind)
	if kind == "battle":
		show_battle()
		return
	var art_id: String = ENC_ART.get(kind, "")
	if art_id == "":
		art_id = str(D.WORLDS[engine.loc].view) if engine.loc != "" else "sky_milkyway"
	if kind == "battle_offer" or kind == "pirates":
		_music("techno")
	if kind.begins_with("scan") or kind == "inspect":
		_sfx_lib("scifi/force_field")
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_over)
	move_child(_over, _hud.get_index())          # under the status bar, over the screen
	_over.add_child(UI.backdrop(art_id))
	var shade := ColorRect.new()
	shade.color = UI.c("shade")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.add_child(shade)
	var p := UI.panel(0.95)
	p.anchor_left = 0.18
	p.anchor_right = 0.82
	p.anchor_top = 0.0
	p.anchor_bottom = 0.0
	p.offset_top = hud_height() + 24
	_over.add_child(p)
	var box := UI.vbox(8)
	p.add_child(box)
	_fill_encounter(box)
	_update_pad()

func _fill_encounter(box: VBoxContainer) -> void:
	var e: Dictionary = engine.encounter
	var kind := str(e.kind)
	box.add_child(UI.label(UI.tr_s(ENC_TITLE.get(kind, "")), 28, UI.c("accent")))
	if kind == "pirates" or kind == "battle_offer":
		var ed: Dictionary = D.ENEMIES[e.enemy]
		var head := UI.hbox(12)
		var tex: Texture2D = _enemy_sprite(str(e.enemy))
		if tex:
			var pic := TextureRect.new()
			pic.texture = tex
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.custom_minimum_size = Vector2(56, 56)
			head.add_child(pic)
		head.add_child(UI.label(UI.tr_s(ed.name), 22, UI.c("bad")))
		box.add_child(head)
		if str(e.get("why", "")) != "":
			box.add_child(UI.label(UI.tr_s(e.why), 18, UI.c("dim"), true))
		box.add_child(UI.label(UI.tr_s("%d ships · %d guns each · hull %d") % [int(ed.ships), int(ed.guns), int(ed.hull)], 17, UI.c("text")))
		box.add_child(UI.meter(UI.tr_s("Your hull"), engine.hull, engine.max_hull(), UI.c("go")))
		if e.get("duel", false):
			box.add_child(UI.label(UI.tr_s("A duel: nobody dies, it ends at the first broken hull."), 16, UI.c("warn"), true))
	box.add_child(UI.label(UI.tr_s(ENC_TEXT.get(kind, "")), 20, UI.c("text"), true))
	if kind == "inspect":
		box.add_child(UI.label(UI.tr_s("Contraband aboard: %d crates") % engine.contraband_aboard(), 18, UI.c("warn")))
	if kind == "convoy":
		var cf := str(e.faction)
		box.add_child(UI.label("%s · %s %d%%" % [UI.faction_name(cf), UI.tr_s("your rep"), engine.rep_pct(cf)], 18, UI.c("warn")))
		box.add_child(UI.label(UI.tr_s("Escort: raiders may come; they pay clean credits and remember it. Raid: two escorts to beat, then their cargo; they remember that too."), 16, UI.c("dim"), true))
	if kind == "blockade":
		var bf := str(e.by)
		box.add_child(UI.label("%s → %s · %s %d%%" % [UI.faction_name(bf), UI.world_name(str(e.world)), UI.tr_s("your rep"), engine.rep_pct(bf)], 18, UI.c("warn")))
		box.add_child(UI.label(UI.tr_s("Inside, everything sells for more while the line holds. Friends of theirs (25% rep) pass free. Beat the line and the blockade is over."), 16, UI.c("dim"), true))
	if kind == "bargain":
		var c := str(e.curse)
		box.add_child(UI.label(UI.tr_s("The price: %s (%s) for %d days.") % [UI.perk_name(c), UI.perk_desc(c), S.CURSE_DAYS], 18, UI.c("bad"), true))
	if kind in ["sun", "black_hole"] and str(e.get("hazard", "")) != "":
		box.add_child(UI.label(UI.tr_s(str(e.hazard)), 18, UI.c("warn")))
	for line in e.get("log", []):
		box.add_child(UI.label(UI.msg(line), 20, UI.c("warn"), true))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 18)
	row.add_theme_constant_override("v_separation", 4)
	box.add_child(row)
	var opts: Array = engine.options()
	for o in opts:
		var col: Color = UI.c("go") if o[0] in ["ok", "fight", "salvage", "take", "help", "tow"] else UI.c("accent")
		var b: Button
		if opts.size() == 1:
			b = UI.solid(UI.msg(o[1]), _choose.bind(o[0]), col, 22, 54, true)
			b.custom_minimum_size.x = 220
		else:
			b = UI.button("› " + UI.msg(o[1]), _choose.bind(o[0]), col, 23, 50)
		b.disabled = not o[2]
		row.add_child(b)

func _choose(opt: String) -> void:
	var kind := str(engine.encounter.get("kind", ""))
	var won_before: int = engine.stats.fights_won
	var passed_before: int = engine.stats.scans_passed
	var runs_before := int(engine.flags.get("r2_blk_runs", 0))
	var lines: Array = engine.choose(opt)
	if int(engine.flags.get("r2_blk_runs", 0)) > runs_before and info:
		info.add("Blockades slipped")
	if engine.stats.fights_won > won_before:
		_sfx_lib("scifi/explosion_crunch")
		if info:
			info.add("Fights won")
	if engine.stats.scans_passed > passed_before and info:
		info.add("Scans passed")
	if not engine.encounter.is_empty():
		if str(engine.encounter.kind) == "battle" and not lines.is_empty():
			_show_result(lines, show_battle)   # "Weapons hot." then the fight
			return
		show_encounter()   # the battle starts, the inspection goes on, or a trap sprang
		return
	if kind.begins_with("scan_") and lines.is_empty():
		_after_encounter()
		return
	_show_result(lines)

## What happened, then Continue (`next`: what Continue does; default: back to the game).
## `extra`: more buttons, [[text, callable], ...], before Continue.
func _show_result(lines: Array, next: Callable = Callable(), extra: Array = []) -> void:
	_close_over()
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_over)
	move_child(_over, _hud.get_index())
	var shade := ColorRect.new()
	shade.color = UI.c("shade")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.add_child(shade)
	var p := UI.panel(0.96)
	p.anchor_left = 0.22
	p.anchor_right = 0.78
	p.anchor_top = 0.0
	p.anchor_bottom = 0.0
	p.offset_top = hud_height() + 60
	_over.add_child(p)
	var box := UI.vbox(10)
	p.add_child(box)
	for line in lines:
		box.add_child(UI.label(UI.msg(line), 22, UI.c("text"), true))
	if lines.is_empty():
		box.add_child(UI.label(UI.tr_s("Nothing happens."), 22))
	for x in extra:
		box.add_child(UI.button(str(x[0]), x[1], UI.c("warn"), 23, 50))
	box.add_child(UI.solid(UI.tr_s("Continue"), next if next.is_valid() else _after_encounter, UI.c("go"), 22, 56))
	refresh_hud()
	_update_pad()

# ================================================================ battles (real time)

func show_battle() -> void:
	_close_over()
	if battle != null and is_instance_valid(battle):
		return
	var e: Dictionary = engine.encounter
	var art := "sky_dragon"
	if engine.loc != "":
		art = str(D.WORLDS[engine.loc].view)
	elif str(e.get("enemy", "")) in ["pirate", "raider_base", "mine_layer"]:
		art = "hazard_meteors"
	battle = BattleView3D.new() if use_3d() else BattleView.new()
	if use_3d():
		battle.cockpit = bool(_prefs.cockpit)
		battle.auto_fire = bool(_prefs.auto_fire)
	battle.game = self
	battle.engine = engine
	battle.pad = pad
	battle.art_id = art
	add_child(battle)
	move_child(battle, _hud.get_index())
	battle.finished.connect(_on_battle_end)
	battle.start()
	_music("techno")
	_sfx_lib("scifi/force_field")
	_update_pad()
	refresh_hud()

func _on_battle_end(outcome: String, binfo: Dictionary) -> void:
	var was: Dictionary = engine.encounter.duplicate()
	var lines: Array = engine.end_battle(outcome, binfo)
	if info:
		if outcome in ["won", "boarded"]:
			info.add("Fights won")
			if was.has("blockade"):
				info.add("Blockades broken")
			if was.has("convoy"):
				info.add("Convoys escorted" if was.get("escort", false) else "Convoys raided")
	if battle != null and is_instance_valid(battle):
		battle.queue_free()
	battle = null
	if outcome in ["won", "boarded"] and WalkView.has_models() and not bool(engine.encounter.get("duel", false)):
		var pay := 180 + 70 * int(engine.tier) + randi() % 120
		_show_result(lines, Callable(), [["🔫 " + UI.tr_s("Board the wreck"), start_fight.bind("wreck", pay, "dirty")]])
	else:
		_show_result(lines)
	_update_pad()

func _after_encounter() -> void:
	_close_over()
	_music("calm")
	if engine.tow_to != "":
		var w: String = engine.tow_to
		engine.tow_to = ""
		engine.loc = ""
		engine.ship_pos = engine.pos_of(w)
		engine.trip_px = maxf(engine.trip_px, 1.0)
		_on_arrived(w)
		return
	var done: Array = engine.auto_complete()
	_after_missions(done)
	_flush_story()
	if dock != null and is_instance_valid(dock):
		dock.page = ""
	refresh()
	_save_game()

func _close_over() -> void:
	if _over != null and is_instance_valid(_over):
		_over.queue_free()
	_over = null

# ================================================================ story cards

func _flush_story() -> void:
	if engine.pending_story.is_empty() or _story_queue.size() > 0:
		return
	for id in engine.pending_story:
		if D.STORY.has(id):
			var cards: Array = D.STORY[id]
			_story_queue.append_array(cards.slice(cards.size() - 1) if id == "prologue" and _cut_prologue else cards)
	engine.pending_story = []
	_story_i = 0
	if not _story_queue.is_empty():
		_show_story_card()

func _show_story_card() -> void:
	if _story_i >= _story_queue.size():
		_story_queue = []
		if computer != null and is_instance_valid(computer):
			computer.visible = false
		_story_layer_close()
		if not engine.encounter.is_empty():
			show_encounter()
		_update_pad()
		return
	var card: Array = _story_queue[_story_i]
	_story_layer_close()
	var s := Control.new()
	s.name = "Story"
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(s)
	move_child(s, home.get_index())
	s.add_child(UI.backdrop(str(card[0])))
	var p := UI.panel(0.9)
	p.anchor_left = 0.08
	p.anchor_right = 0.92
	p.anchor_top = 0.66
	p.anchor_bottom = 1.0
	p.offset_bottom = -16
	s.add_child(p)
	var box := UI.vbox(8)
	p.add_child(box)
	box.add_child(UI.label(UI.tr_s(str(card[1])), 28, UI.c("accent")))
	var line := UI.tr_s(str(card[2]))
	if line.contains("%s"):
		line = line % str(engine.captain.name)
	box.add_child(UI.label(line, 22, UI.c("text"), true))
	var row := UI.hbox(10)
	box.add_child(row)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	if _story_i == 0 and _story_queue.size() > 1:
		row.add_child(UI.button(UI.tr_s("Skip"), _skip_story, UI.c("dim"), 20, 48))
	row.add_child(UI.solid(UI.tr_s("Continue") + "  ▶", _next_story, UI.c("go"), 22, 48))
	if pad != null:
		pad.visible = false

func _story_layer_close() -> void:
	var old := get_node_or_null("Story")
	if old:
		old.name = "StoryOld"
		old.queue_free()

func _next_story() -> void:
	_story_i += 1
	_show_story_card()

func _skip_story() -> void:
	_story_i = _story_queue.size()
	_show_story_card()

# ================================================================ the ship computer (Menu)

func open_computer(tab: String = "") -> void:
	if engine == null or home.is_home_visible() or get_node_or_null("Story") != null:
		return
	if computer == null or not is_instance_valid(computer):
		computer = ComputerView.new()
		computer.game = self
		computer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(computer)
		move_child(computer, _hud.get_index())   # under the status bar
	if tab != "":
		computer.tab = tab
	computer.visible = true
	computer.rebuild()
	_sfx("tap")
	_update_pad()

func close_computer() -> void:
	if computer != null and is_instance_valid(computer):
		computer.visible = false
	refresh()

# ================================================================ 3D: options and the view

func use_3d() -> bool:
	return not bool(_prefs.flat)

func _load_prefs() -> void:
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		for k in _prefs:
			_prefs[k] = bool(d.get(k, _prefs[k]))

func _save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, _prefs)

## 🎥, the Pad's Y, key V: from outside the ship to the pilot's seat and back.
func toggle_view() -> void:
	if not use_3d() or engine == null or home.is_home_visible():
		return
	_set_view(not bool(_prefs.cockpit))
	_sfx("tap")

func _set_view(inside: bool) -> void:
	_prefs.cockpit = inside
	_save_prefs()
	if map != null and is_instance_valid(map) and map.has_method("set_cockpit"):
		map.set_cockpit(inside)
	if battle != null and is_instance_valid(battle) and battle.has_method("set_cockpit"):
		battle.set_cockpit(inside)

## The game's own part of ⚙ Options (the kit calls it with the page's body).
func _add_options(body: Control) -> void:
	body.add_child(home._section(tr("Space")))
	body.add_child(home.choice_row(["3D space", "Flat map"], 1 if _prefs.flat else 0, _pick_flat))
	home._opt_note(body, tr("3D space: fly the ship through the sector and fight in 3D. Flat map: the sector chart and battles seen from above (lighter on old phones)."))
	body.add_child(home._section(tr("View")))
	body.add_child(home.choice_row(["Outside the ship", "Cockpit"], 1 if _prefs.cockpit else 0, _pick_view))
	body.add_child(home._section(tr("Guns")))
	body.add_child(home.choice_row(["FIRE button", "Auto-fire"], 1 if _prefs.auto_fire else 0, _pick_fire))
	home._opt_note(body, tr("FIRE button: hold it while the target is in front of you; aimed shots hit more often. Auto-fire: the guns shoot by themselves in range."))
	body.add_child(home._section(tr("Story")))
	body.add_child(UI.button("🎬  " + tr("Watch the opening"), _watch_opening, ACCENT, 22, 56))

func _pick_flat(i: int) -> void:
	if bool(_prefs.flat) == (i == 1):
		return
	_prefs.flat = i == 1
	_save_prefs()
	_pad_keys = ""
	# the sector screen changes at once; a battle in progress keeps its screen until it ends
	if engine != null and screen == "map" and map != null:
		var sel: String = map.selected
		var tgt: String = map.target
		show_map()
		map.selected = sel
		map.target = tgt

func _pick_view(i: int) -> void:
	_set_view(i == 1)

func _pick_fire(i: int) -> void:
	_prefs.auto_fire = i == 1
	_save_prefs()
	if battle != null and is_instance_valid(battle) and "auto_fire" in battle:
		battle.auto_fire = bool(_prefs.auto_fire)

# ================================================================ hints

func _load_hints() -> void:
	var d = SaveUtil.read(HINT_PATH)
	if d is Dictionary:
		_hints = {"left": int(d.get("left", HINT_MAX)), "stamp": int(d.get("stamp", 0))}
	_tick_hints()

func _tick_hints() -> void:
	var now := int(Time.get_unix_time_from_system())
	if int(_hints.left) >= HINT_MAX:
		_hints.left = HINT_MAX
		_hints.stamp = now
		return
	if int(_hints.stamp) <= 0 or int(_hints.stamp) > now:
		_hints.stamp = now
	var gained: int = (now - int(_hints.stamp)) / HINT_REFILL
	if gained > 0:
		_hints.left = mini(HINT_MAX, int(_hints.left) + gained)
		_hints.stamp = now if int(_hints.left) >= HINT_MAX else int(_hints.stamp) + gained * HINT_REFILL

## Owner 2026-11-08 (STANDARDS §17): the kit's pool -- 3 at most, one back 24 h
## after the LAST hint used. The old user://runner2_hints.json clock is no longer read.
func hints_left() -> int:
	return HomeKit.helps_left("runner2")

## Seconds until the next hint comes back (0 when full).
func hint_wait() -> int:
	return HomeKit.help_wait("runner2")

func use_hint() -> bool:
	var ok: bool = HomeKit.use_help("runner2")
	if ok and home:
		home.refresh_helps()
	return ok

# ================================================================ stats, sounds, music, save

func _report_stats() -> void:
	if info == null or engine == null:
		return
	var nw: int = engine.net_worth()
	if nw > int(engine.stats.best_net):
		engine.stats.best_net = nw
	if nw > 0:
		info.high("Best net worth", nw)
	info.high("Most contracts done", engine.stats.contracts)
	info.high("Skills learned", engine.skills.size())
	info.high("Laundered", engine.stats.laundered)
	info.high("Most quests done", engine.stats.quests)
	info.high("Highest Paragon", int(engine.bars.paragon))
	info.high("Highest Outlaw", int(engine.bars.outlaw))
	info.high("Most crew aboard", engine.crew.size())
	info.high("Most endings reached", int(engine.stats.get("endings", 0)))
	if str(engine.ending) != "":
		info.high("Ending: " + str(engine.ending), 1)
	var best_rep := 0
	for f in S.FACTION_ORDER:
		best_rep = maxi(best_rep, engine.rep_pct(f))
	info.high("Best faction rep", best_rep)
	if engine.ship == "runner":
		info.high("Highest hull tier", engine.tier)

func _sfx(name: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s and s.has_method("play"):
		s.play(name)

func _sfx_lib(id: String) -> void:
	SoundLib.play(self, id)

func trade_sound() -> void:
	SoundLib.play(self, "rpg/handle_coins")

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m and m.has_method("play"):
		m.play(style, self)

func _notification(what: int) -> void:
	# The window or app lost focus mid-run: the pause menu (it saves too).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if started and home != null and not home.is_home_visible() and not has_meta("no_focus_pause"):   # the meta: tools/shot_runner2.gd
			home.pause()

## Called by the kit on pause / 🏠 Home / app suspend (STANDARDS N5). A run not started yet never
## writes (the Landing must not overwrite a save).
func _save_game() -> void:
	if not started or engine == null:
		return
	SaveUtil.write(SAVE_PATH, {"engine": engine.to_dict(), "screen": screen, "saved_at": int(Time.get_unix_time_from_system())})
	if cloud:
		cloud.saved()
	_report_stats()

## CloudSave's progress number: when the run was saved (unix seconds; 0 for saves older than this field).
func _saved_at(d: Dictionary) -> int:
	return int(d.get("saved_at", 0))

## A newer save came from the account. On the Landing: RESUME now shows it. In the middle of a run the
## run on screen goes on (its next save is the newest again).
func _on_cloud_loaded() -> void:
	if home != null and home.is_home_visible() and home.has_method("refresh"):
		home.refresh()

# ================================================================ skins

func _set_skin(name: String) -> void:
	UI.set_skin(name)
	if creator != null and is_instance_valid(creator):
		creator.rebuild()
	if engine == null or (battle != null and is_instance_valid(battle)):
		return
	_build_hud()
	if walk != null and is_instance_valid(walk):
		if not walk.fight:
			show_walk(place)
	elif screen == "map":
		var sel: String = map.selected if map != null else ""
		var tgt: String = map.target if map != null else ""
		show_map()
		map.selected = sel
		map.target = tgt
	else:
		show_dock()
	if not engine.encounter.is_empty():
		show_encounter()
	if computer != null and is_instance_valid(computer) and computer.visible:
		computer.rebuild()

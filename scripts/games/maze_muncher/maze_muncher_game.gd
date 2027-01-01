extends Control

## Maze Muncher: swipe to steer through the maze, eat every dot, and turn
## the tables on the spirits with a power dot. The look is our own, not the
## famous maze game's (yellow chomper, skirted ghosts in red / pink / cyan /
## orange that turn blue): a cyan muncher and four skull spirits that go pale
## when scared (docs/ip-audit-2026-10-06.md). Code ids still say "ghost".

const MmEngine = preload("res://scripts/games/maze_muncher/maze_muncher_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S9 Arcade Marquee (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/maze_muncher/menu_styles.gd")
const HomeKit = preload("res://scripts/games/maze_muncher/home_kit.gd")
const SoundLib = preload("res://scripts/games/maze_muncher/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"powerup": "reward/powerup", "pickup": "reward/coin_plingy", "lose": "creature/hurt", "win": "reward/accomplished"}
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/maze_muncher/maze_muncher_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://maze_muncher_save.json"
## Per-game setting: "landscape" = play sideways with an on-screen D-pad beside the maze.
const PREFS_PATH := "user://maze_muncher_prefs.json"

const WALL := Color("3a8cff")
const DOT := Color(1.0, 0.85, 0.7)
const PLAYER := Color("29e6ff")
const GHOSTS := [Color("7dff3a"), Color("9b4dff"), Color("3a8cff"), Color("f2e6b8")]
const SCARED := Color("4a4658")
const READY_TIME := 1.6
const SWIPE := 22.0

const LOOK_PATH := "user://maze_muncher_look.json"
## Muncher colours a subscriber can pick (looks only; never yellow: that is the famous one's).
const MUNCHERS := [["Classic", PLAYER], ["Rose", Color("ff6fae")], ["Lime", Color("a8f03a")]]
const WALL_SKULL := Color("a04dff")

var muncher_set := 0   # ⚙ Options (subscribers)
var voodoo_on := false
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var ready_t: float = 0.0
var ready_text := ""
var anim: float = 0.0
var drag_from := Vector2.ZERO
var dragging := false
var popups: Array = []  # [pos, text, life]

var field: Control
var score_label: Label
var hud_label: Label
var end_dialog: Control
var dpad_panel: Control
var hint_box: Control
var landscape_pref := false

func _ready() -> void:
	preload("res://scripts/games/maze_muncher/maze_muncher_i18n.gd").install(self)
	var prefs = SaveUtil.read(PREFS_PATH)
	landscape_pref = prefs is Dictionary and bool(prefs.get("landscape", false))
	if landscape_pref:
		Orientation.lock_landscape()
	else:
		Orientation.lock_portrait()
	engine = MmEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		muncher_set = clampi(int(look.get("muncher", 0)), 0, MUNCHERS.size() - 1)
	_build_ui()
	_play_music()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and not engine.over and home:
			home.pause()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	hud_label = Label.new()
	hud_label.custom_minimum_size = Vector2(150, 64)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hud_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", PLAYER.lerp(Color.WHITE, 0.6))
	score_label.add_theme_color_override("font_outline_color", Color(PLAYER, 0.5))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(150, 0)
	bar.add_child(spacer)

	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # inside an HBox: without this the board is 0 px wide
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	root.add_child(mid)
	mid.add_child(field)
	dpad_panel = _build_dpad()
	mid.add_child(dpad_panel)
	resized.connect(_update_layout)

	var hint := Label.new()
	hint.text = tr("Swipe anywhere to steer.")
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", HomeKit.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_bottom", 26)
	hm.add_child(hint)
	root.add_child(hm)
	hint_box = hm

	end_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _new_game})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_find_over_buttons()
	_bare_dialog()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S9 Arcade Marquee; colours palette yellow/blue/pink/cyan.
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_font": "res://games/maze_muncher/title.ttf",
		"title_colors": [Color("ffe23c"), Color("3e6cff"), Color("ff6ab4"), Color("3ee0ff")],
		"landing_colors": [Color("02020c"), Color("0a0a24")],
		"menu_color": Color("ffe23c"),
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "dots", "play_color": Color("3e6cff"),  # STANDARDS §9.8a
		"accent": PLAYER,
		"subtitle": "Eat every dot. Power dots scare the spirits.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  " + tr("Play"), "sub": "3 lives · faster every level", "action": _new_game}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		# (until 2026-12-24: "helps": [{"text": "❤ Extra life", "how": "Gives you one more life, right now.", "action": _help_life}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After game over, you get three lives back and play on in the same maze. Once a game. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
		"options": _add_muncher_options,
		"options_controls": _add_control_options,
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.975)  # by the hint line, under the maze
	add_child(drawer)
	_update_layout()

# ---------- landscape + D-pad ----------

## Four arrow buttons (optional controls: shown whenever the screen is wider than tall).
func _build_dpad() -> Control:
	var wrap := CenterContainer.new()
	wrap.custom_minimum_size = Vector2(360, 0)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	wrap.add_child(grid)
	var arrows := {1: ["▲", Vector2i(0, -1)], 3: ["◀", Vector2i(-1, 0)], 5: ["▶", Vector2i(1, 0)], 7: ["▼", Vector2i(0, 1)]}
	for i in 9:
		if arrows.has(i):
			var b := Button.new()
			b.text = arrows[i][0]
			b.custom_minimum_size = Vector2(100, 100)
			b.add_theme_font_size_override("font_size", 38)
			b.focus_mode = Control.FOCUS_NONE
			b.set_meta("sfx", "")
			HomeKit.bare_button(b, PLAYER)   # §19f: four bare arrows
			b.button_down.connect(_steer.bind(arrows[i][1]))
			grid.add_child(b)
		else:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(100, 100)
			grid.add_child(gap)
	wrap.visible = false
	return wrap

func _update_layout() -> void:
	var wide := size.x > size.y
	if dpad_panel:
		dpad_panel.visible = wide
	if hint_box:
		hint_box.visible = not wide

## ⚙ Options → Controls: portrait with swipes, or landscape with the D-pad.
## Options > Controls
func _add_control_options(body: VBoxContainer) -> void:
	body.add_child(home.choice_row(["Portrait (swipe)", "Landscape (D-pad)"], 1 if landscape_pref else 0, _pick_controls))
	body.add_child(HomeKit.label(tr("Landscape turns the phone sideways and adds arrow buttons beside the maze."), 22, HomeKit.DIM, true))

func _pick_controls(i: int) -> void:
	var want := i == 1
	if want == landscape_pref:
		return
	var prefs = SaveUtil.read(PREFS_PATH)
	if not prefs is Dictionary:
		prefs = {}
	prefs["landscape"] = want
	SaveUtil.write(PREFS_PATH, prefs)
	_save_game()
	get_tree().paused = false
	get_tree().reload_current_scene()

# ---------- game flow ----------

func _new_game() -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.reset()
	helped = false
	started = true
	ready_t = READY_TIME
	ready_text = tr("Ready!")
	popups.clear()
	end_dialog.visible = false
	_update_hud()

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Level %d") % engine.level + "\n" + "●".repeat(maxi(0, engine.lives))

func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		drag_from = event.position
	elif event is InputEventMouseMotion and dragging:
		var d: Vector2 = event.position - drag_from
		if d.length() >= SWIPE:
			_steer(Vector2i(signi(int(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, signi(int(d.y))))
			drag_from = event.position

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP, KEY_W:
				_steer(Vector2i(0, -1))
			KEY_DOWN, KEY_S:
				_steer(Vector2i(0, 1))
			KEY_LEFT, KEY_A:
				_steer(Vector2i(-1, 0))
			KEY_RIGHT, KEY_D:
				_steer(Vector2i(1, 0))

func _steer(d: Vector2i) -> void:
	if started:
		engine.want = d

func _process(delta: float) -> void:
	if not started:
		return
	delta = minf(delta, 0.05)
	anim += delta
	for p in popups:
		p[2] -= delta
	popups = popups.filter(func(p): return p[2] > 0.0)
	if ready_t > 0.0:
		ready_t -= delta
		field.queue_redraw()
		return
	var level_before: int = engine.level
	var dying_before: float = engine.dying
	var ev: Array = engine.step(delta)
	if dying_before > 0.0 and engine.dying <= 0.0 and not engine.over:
		ready_t = READY_TIME
		ready_text = tr("Ready!")
	for e in ev:
		match e[0]:
			"dot":
				if int(anim * 10.0) % 2 == 0:
					_sfx("tick")
			"power":
				_sfx("powerup")
			"ghost":
				_sfx("pickup")
				popups.append([engine.player.p, str(e[1]), 1.0])
			"die":
				_sfx("lose")
			"level":
				_sfx("win")
				ready_t = READY_TIME
				ready_text = tr("Level %d") % engine.level
				if info and not helped:
					info.high("Highest level", engine.level)
			"over":
				_game_over()
	if not ev.is_empty() or engine.level != level_before:
		_update_hud()
	field.queue_redraw()

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("Score: %d") % engine.score + "   ·   " + tr("Level %d") % engine.level + _helped_note()
	if info and not helped:   # a game with a Continue never reaches a record: counted at its first game over
		info.add("Games played")
		info.high("Highest level", engine.level)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	_set_over_buttons()
	end_dialog.visible = true
	field.queue_redraw()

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
			if not first and not c.has_meta("mm_bare"):
				c.set_meta("mm_bare", true)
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
	return not helped and engine.over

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
		_new_game()

func _on_over_second() -> void:
	if _can_continue():
		_new_game()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	over_second.visible = false
	end_dialog.visible = true

## Three lives again in the same maze, with the dots already eaten. Once a game.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	started = true
	ready_t = READY_TIME
	ready_text = tr("Ready!")
	end_dialog.visible = false
	_sfx("powerup")
	_update_hud()
	_save_game()
	return true

# ---------- looks ----------

func _player_color() -> Color:
	return MUNCHERS[muncher_set][1] if muncher_set > 0 and HomeKit.full_access() else PLAYER

## The kit's Look: Classic = blue walls, Voodoo = violet walls, crossbones for power dots and a skull muncher.
func _set_skin(name: String) -> void:
	voodoo_on = name == "voodoo"
	if home:
		home._set_retro(false)   # the retro filter smeared the dots
	field.queue_redraw()

func _add_muncher_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Muncher"))
	var names: Array = []
	for i in MUNCHERS.size():
		names.append(MUNCHERS[i][0] if sub or i == 0 else "★ " + tr(MUNCHERS[i][0]))
	body.add_child(home.choice_row(names, muncher_set if sub else 0, _on_muncher))

func _on_muncher(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_muncher.bind(i))
		return
	muncher_set = i
	SaveUtil.write(LOOK_PATH, {"muncher": i})
	field.queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game)

func review_over() -> void:
	engine.score = 4320
	engine.lives = 0
	engine.over = true
	_game_over()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- drawing ----------

func _geom() -> Dictionary:
	var ts: float = floor(minf(field.size.x / MmEngine.W, field.size.y / MmEngine.H))
	var o := Vector2((field.size.x - ts * MmEngine.W) / 2.0, (field.size.y - ts * MmEngine.H) / 2.0)
	return {"ts": ts, "o": o}

func _center(p: Vector2, g: Dictionary) -> Vector2:
	return g.o + (p + Vector2(0.5, 0.5)) * g.ts

# ---------- cheap circles (2026-10-29) ----------
# In Godot 4.7 every draw_circle call costs 60-110 µs (each one makes its own GPU buffer), while a texture rect
# costs 0.5 µs. A full maze is ~240 dots (41 fps on a weak GPU), so circles are drawn as a white disc texture.

static var _disc_tex: Array = []  # white discs, 16 / 64 / 256 px (the closest size keeps the edge sharp)

static func _disc_texture(px: float) -> Texture2D:
	if _disc_tex.is_empty():
		for s in [16, 64, 256]:
			var g := Gradient.new()
			g.set_offset(0, 0.0)
			g.set_color(0, Color.WHITE)
			g.set_offset(1, 1.0)
			g.set_color(1, Color(1, 1, 1, 0))
			g.add_point(1.0 - 2.0 / float(s), Color.WHITE)  # solid to one texel from the rim
			var tex := GradientTexture2D.new()
			tex.gradient = g
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(0.5, 0.5)
			tex.fill_to = Vector2(1.0, 0.5)
			tex.width = s
			tex.height = s
			_disc_tex.append(tex)
	if px <= 16.0:
		return _disc_tex[0]
	return _disc_tex[1] if px <= 64.0 else _disc_tex[2]

## A filled circle (like draw_circle) on canvas item `ci`.
static func _disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r > 0.0:
		var tex := _disc_texture(r * 2.0)
		r /= 1.0 - 1.0 / float(tex.get_width())  # the texture's soft rim straddles the circle's edge
		ci.draw_texture_rect(tex, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, col)

func _draw_field() -> void:
	var g := _geom()
	var ts: float = g.ts
	var o: Vector2 = g.o
	field.draw_rect(Rect2(o, Vector2(MmEngine.W, MmEngine.H) * ts), Color(0.01, 0.01, 0.04))
	var wall := WALL_SKULL if voodoo_on else WALL
	# Walls: an outline wherever a wall tile meets an open one.
	for y in MmEngine.H:
		for x in MmEngine.W:
			if MmEngine.MAZE[y][x] != "#":
				continue
			var r := Rect2(o + Vector2(x, y) * ts, Vector2(ts, ts))
			field.draw_rect(r, Color(wall, 0.08))
			for d in MmEngine.DIRS:
				var nx: int = x + d.x
				var ny: int = y + d.y
				var open_side: bool = nx >= 0 and ny >= 0 and nx < MmEngine.W and ny < MmEngine.H and MmEngine.MAZE[ny][nx] != "#"
				if not open_side:
					continue
				var a: Vector2 = r.position + Vector2(ts, 0)
				var b: Vector2 = r.end
				if d.y == -1:
					a = r.position
					b = r.position + Vector2(ts, 0)
				elif d.y == 1:
					a = r.position + Vector2(0, ts)
				elif d.x == -1:
					a = r.position
					b = r.position + Vector2(0, ts)
				field.draw_line(a, b, Color(wall, 0.25), 6.0)
				field.draw_line(a, b, wall, 2.0)
	var door := o + Vector2(MmEngine.DOOR) * ts
	field.draw_line(door + Vector2(0, ts * 0.5), door + Vector2(ts, ts * 0.5), Color("ff7ad9"), 3.0)
	for t in engine.dots:
		var c := _center(Vector2(t), g)
		if engine.dots[t] == 2:
			var pulse := 0.75 + 0.25 * sin(anim * 8.0)
			_disc(field, c, ts * 0.3 * pulse, Color(DOT, 0.3))
			if voodoo_on:   # crossbones
				var k := ts * 0.24 * pulse
				for sy in [-1.0, 1.0]:
					var v := Vector2(k, k * sy)
					field.draw_line(c - v, c + v, DOT, maxf(2.0, ts * 0.09))
					for e: Vector2 in [c - v, c + v]:
						_disc(field, e + Vector2(ts * 0.05, 0), ts * 0.075, DOT)
						_disc(field, e - Vector2(ts * 0.05, 0), ts * 0.075, DOT)
				continue
			_disc(field, c, ts * 0.2 * pulse, DOT)
		else:
			_disc(field, c, ts * 0.09, DOT)
	if not started and engine.player.is_empty():
		return
	if engine.player.is_empty():
		return
	# Player: a munching circle facing its way.
	var pc := _center(engine.player.p, g)
	var mouth: float = (0.12 + 0.28 * absf(sin(anim * 14.0))) * PI if engine.dying <= 0.0 else PI * (1.0 - engine.dying / 1.6) * 0.98
	var facing: float = Vector2(engine.player.d).angle() if engine.player.d != Vector2i.ZERO else 0.0
	var pts := PackedVector2Array([pc])
	for k in 25:
		var a: float = facing + mouth + (TAU - mouth * 2.0) * k / 24.0
		pts.append(pc + Vector2.RIGHT.rotated(a) * ts * 0.45)
	var pcol := _player_color()
	_disc(field, pc, ts * 0.62, Color(pcol, 0.14))
	field.draw_colored_polygon(pts, pcol)
	if voodoo_on and engine.dying <= 0.0:   # a dark socket and two teeth: the muncher is a skull too
		var up := Vector2.UP if absf(cos(facing)) > 0.5 else Vector2.RIGHT
		_disc(field, pc + up * ts * 0.22, ts * 0.12, pcol.darkened(0.85))
		for side in [-1.0, 1.0]:
			var lip := pc + Vector2.RIGHT.rotated(facing + mouth * side) * ts * 0.34
			_disc(field, lip, ts * 0.06, Color.WHITE)
	if engine.dying <= 0.0:
		for gh in engine.ghosts:
			_draw_ghost(field, _center(gh.p, g), ts, gh)
	for p in popups:
		HomeKit.glow_text(field, _center(p[0], g) - Vector2(0, (1.0 - p[2]) * 30.0), p[1], int(ts * 0.8), HomeKit.CYAN)
	if ready_t > 0.0 and started:
		HomeKit.glow_text(field, _center(Vector2(9, 11), g), ready_text, int(ts * 1.1), pcol)

func _draw_ghost(c: CanvasItem, at: Vector2, ts: float, gh: Dictionary) -> void:
	var r := ts * 0.46
	var scared: bool = engine.fright > 0.0 and not gh.eaten and not gh.home
	var col: Color = GHOSTS[gh.id]
	if scared:
		col = Color.WHITE if engine.fright < 1.5 and int(anim * 6.0) % 2 == 0 else SCARED
	if not gh.eaten:
		# A skull spirit: round cranium, narrower jaw, two teeth gaps.
		var head := at + Vector2(0, -r * 0.12)
		_disc(c, head, r * 0.82, Color(col, 0.85))
		var jaw := Rect2(at + Vector2(-r * 0.48, r * 0.3), Vector2(r * 0.96, r * 0.55))
		c.draw_rect(jaw, Color(col, 0.85))
		c.draw_arc(head, r * 0.82, 0, TAU, 24, col.lightened(0.3), 1.5, true)
		for tx in [-0.16, 0.16]:
			c.draw_line(at + Vector2(r * tx, r * 0.55), at + Vector2(r * tx, r * 0.85), Color(0, 0, 0, 0.6), 1.5)
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, r * 0.08), at + Vector2(-r * 0.1, r * 0.28),
				at + Vector2(r * 0.1, r * 0.28)]), Color(0, 0, 0, 0.7))
	if scared:
		# Pale and hollow-eyed: X eyes.
		for sx in [-0.33, 0.33]:
			var e := at + Vector2(r * sx, -r * 0.2)
			c.draw_line(e - Vector2(r * 0.13, r * 0.13), e + Vector2(r * 0.13, r * 0.13), Color.WHITE, 2.0)
			c.draw_line(e + Vector2(-r * 0.13, r * 0.13), e + Vector2(r * 0.13, -r * 0.13), Color.WHITE, 2.0)
		return
	# Dark sockets with a glowing pupil that looks where the spirit heads
	# (an eaten one is only its eyes, flying home).
	var look := Vector2(gh.d) * r * 0.1
	for sx in [-0.33, 0.33]:
		var e := at + Vector2(r * sx, -r * 0.2)
		_disc(c, e, r * 0.24, Color(0.02, 0.02, 0.05))
		_disc(c, e + look, r * 0.11, col.lightened(0.5))

func _draw_home_logo(c: Control) -> void:
	var ts := minf(c.size.y / 2.0, 72.0)
	var y := c.size.y / 2.0
	var x0 := c.size.x / 2.0 - ts * 2.6
	var pts := PackedVector2Array([Vector2(x0, y)])
	for k in 25:
		var a := 0.6 + (TAU - 1.2) * k / 24.0
		pts.append(Vector2(x0, y) + Vector2.RIGHT.rotated(a) * ts * 0.5)
	c.draw_colored_polygon(pts, PLAYER)
	for k in 3:
		_disc(c, Vector2(x0 + ts * (0.9 + k * 0.45), y), ts * 0.07, DOT)
	_draw_logo_skull(c, Vector2(x0 + ts * 2.7, y), ts, GHOSTS[0])
	_draw_logo_skull(c, Vector2(x0 + ts * 3.9, y), ts, GHOSTS[1])

## A bone-white skull with a tinted glow, big sockets and teeth (the Landing only; in play the
## spirits use the cheaper _draw_ghost).
func _draw_logo_skull(c: CanvasItem, at: Vector2, ts: float, tint: Color) -> void:
	var r := ts * 0.5
	var bone := Color("f2ecd8")
	c.draw_circle(at, r * 1.25, Color(tint, 0.12))
	c.draw_circle(at + Vector2(0, -r * 0.1), r * 0.92, bone)
	c.draw_rect(Rect2(at + Vector2(-r * 0.5, r * 0.45), Vector2(r, r * 0.55)), bone)
	c.draw_arc(at + Vector2(0, -r * 0.1), r * 0.92, 0, TAU, 28, tint, maxf(2.0, ts * 0.05), true)
	for sx in [-0.4, 0.4]:
		c.draw_circle(at + Vector2(r * sx, -r * 0.18), r * 0.3, Color(0.04, 0.02, 0.08))
		c.draw_circle(at + Vector2(r * sx, -r * 0.18), r * 0.1, tint.lightened(0.4))
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, r * 0.12), at + Vector2(-r * 0.12, r * 0.35),
			at + Vector2(r * 0.12, r * 0.35)]), Color(0.1, 0.05, 0.15))
	for tx in [-0.33, -0.11, 0.11, 0.33]:
		c.draw_line(at + Vector2(r * tx, r * 0.58), at + Vector2(r * tx, r * 0.98), Color(0.1, 0.05, 0.15), maxf(1.5, ts * 0.035))
	c.draw_line(at + Vector2(-r * 0.5, r * 0.65), at + Vector2(r * 0.5, r * 0.65), Color(0.1, 0.05, 0.15), maxf(1.5, ts * 0.035))

# ---------- pause / save ----------

func _on_pause() -> void:
	dragging = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## Score, lives, level and the dots left; the ghosts restart from home.
func _save_game() -> void:
	if not started or engine.over:
		return
	var left: Array = []
	for t in engine.dots:
		left.append([t.x, t.y, engine.dots[t]])
	SaveUtil.write(SAVE_PATH, {"score": engine.score, "lives": engine.lives, "level": engine.level, "dots": left, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Score: %d") % int(d.get("score", 0)) + "   ·   " + tr("Level %d") % int(d.get("level", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	_new_game()
	if d == null:
		return
	helped = bool(d.get("helped", false))
	engine.score = int(d.get("score", 0))
	engine.lives = maxi(1, int(d.get("lives", 3)))
	engine.level = maxi(1, int(d.get("level", 1)))
	var dots := {}
	for t in d.get("dots", []):
		dots[Vector2i(int(t[0]), int(t[1]))] = int(t[2])
	if not dots.is_empty():
		engine.dots = dots
	_update_hud()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- music ----------

## Music from the hub's shared library (apps before v0.33 play none).
func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("lively", self, 1, 2.0)


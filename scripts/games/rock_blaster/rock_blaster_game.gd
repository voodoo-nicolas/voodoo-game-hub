extends Control

## Rock Blaster: tap anywhere to turn and shoot that way; hold to fly
## towards your finger (firing as you go). The field wraps at the edges.

## Landing menu style: S7 Diegetic Cinema (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/rock_blaster/menu_styles.gd")
const RbEngine = preload("res://scripts/games/rock_blaster/rock_blaster_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
const HomeKit = preload("res://scripts/games/rock_blaster/home_kit.gd")
const SoundLib = preload("res://scripts/games/rock_blaster/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"shoot": "scifi/laser_retro", "explode": "scifi/explosion_crunch", "hit": "scifi/impact_metal", "lose": "scifi/low_frequency_explosion", "powerup": "reward/powerup", "record": "reward/coin_plingy"}
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/rock_blaster/rock_blaster_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://rock_blaster_save.json"

const HOLD_TIME := 0.16
const ROCK_COLORS := [Color("9b4dff"), Color("ff2bd6"), Color("ffae2b")]
const SHIP_COLOR := Color("29e6ff")

const LOOK_PATH := "user://rock_blaster_look.json"
## Ship colours a subscriber can pick (looks only). The first one is everybody's.
const SHIPS := [["Classic", SHIP_COLOR], ["Gold", Color("ffd23f")], ["Ruby", Color("ff4a5e")]]

var ship_set := 0     # ⚙ Options (subscribers)
var voodoo_on := false
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var touching := false
var touch_pos := Vector2.ZERO
var touch_time: float = 0.0
var tap_fire := false
var sparks: Array = []  # [pos, vel, life, colour]
var stars: Array = []

var field: Control
var score_label: Label
var hud_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/rock_blaster/rock_blaster_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = RbEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		ship_set = clampi(int(look.get("ship", 0)), 0, SHIPS.size() - 1)
	var m = get_node_or_null("/root/Music")   # apps before v0.33 play none
	if m:
		m.play("techno", self, 0, 1.5)
	_build_ui()
	var r := RandomNumberGenerator.new()
	for i in 70:
		stars.append([Vector2(r.randf(), r.randf()), r.randf_range(0.5, 1.6)])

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
	hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hud_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", SHIP_COLOR.lerp(Color.WHITE, 0.7))
	score_label.add_theme_color_override("font_outline_color", Color(SHIP_COLOR, 0.5))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)

	var fm := MarginContainer.new()
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_left", 8)
	fm.add_theme_constant_override("margin_right", 8)
	fm.add_theme_constant_override("margin_bottom", 16)
	root.add_child(fm)
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(_on_field_resized)
	fm.add_child(field)

	end_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _new_game})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_find_over_buttons()
	_bare_dialog()
	_add_pad()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S7 Diegetic Cinema, own title font + colours.
		"landing": "cinema",
		"landing_style": MenuStyles,
		"title_font": "res://games/rock_blaster/title.ttf",
		"title_colors": [Color("ff6a2b"), Color("ffe14a"), Color("ff2f6d")],
		"landing_colors": [Color("02020a"), Color("150a2a")],
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "asteroid", "play_color": Color("ff8a3c"),  # STANDARDS §9.8a
		"accent": SHIP_COLOR,
		"subtitle": "Fly, aim and split the rocks before they split you.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  " + tr("Play"), "sub": "3 ships · extra ship every 10,000", "action": _new_game}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_ship_options,
		# (until 2026-12-24: "helps": [{"text": "❤ Extra life", "how": "Gives you one more life, right now.", "action": _help_life}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After game over, you get three ships back and play on in the same wave. Once a game. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # right of the score, above the field
	add_child(drawer)

func _on_field_resized() -> void:
	if field.size.x > 0.0:
		engine.size = field.size
	field.queue_redraw()

# ---------- game flow ----------

func _new_game() -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.reset(field.size if field.size.x > 0 else Vector2(704, 1000))
	started = true
	helped = false
	sparks.clear()
	end_dialog.visible = false
	_update_hud()

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Wave %d") % engine.wave + "\n" + "▲".repeat(maxi(0, engine.lives))

## The shared Pad (scripts/common/pad/, docs/claude/pad.md): two floating sticks. Older apps do not have
## it and keep tap-to-turn / hold-to-fly.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_LAYOUTS_PATH := "res://scripts/common/pad/pad_layouts.gd"
var touch_pad: Control = null

func _add_pad() -> void:
	if not ResourceLoader.exists(PAD_PATH) or not ResourceLoader.exists(PAD_LAYOUTS_PATH):
		return
	touch_pad = load(PAD_PATH).new()
	touch_pad.custom_layout = load(PAD_LAYOUTS_PATH).variant("dual_stick", ["a", "b", "pause", "info"], [], "rock_blaster")
	touch_pad.prefs_override = {"floating": true}
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(touch_pad)

## Left stick flies (the ship turns that way and thrusts), right stick aims and fires, both together
## fly one way and shoot another. Returns what engine.step() returns.
func _pad_step(delta: float) -> Array:
	var mv: Vector2 = touch_pad.get_vector("move")
	var av: Vector2 = touch_pad.get_vector("aim")
	var aim = null
	var fire := false
	var thrust := false
	if av.length() > 0.0:
		aim = engine.ship_pos + av.normalized() * 100.0
		fire = true
	if mv.length() > 0.0:
		thrust = true
		if aim == null:
			aim = engine.ship_pos + mv.normalized() * 100.0
	return engine.step(delta, aim, thrust, fire)

func _on_field_input(event: InputEvent) -> void:
	if touch_pad != null:
		return   # the Pad's sticks fly and shoot; no tap-to-turn
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			touching = true
			touch_time = 0.0
			touch_pos = event.position
		else:
			if touching and touch_time < HOLD_TIME and engine.alive and not engine.over:
				# A quick tap: snap round and fire once that way.
				engine.ship_angle = (event.position - engine.ship_pos).angle()
				tap_fire = true
			touching = false
	elif event is InputEventMouseMotion and touching:
		touch_pos = event.position

func _process(delta: float) -> void:
	# (until 2026-12-24: if not started or engine.over and sparks.is_empty(): the last sparks froze behind the card)
	if not started and sparks.is_empty():
		return
	delta = minf(delta, 0.05)
	if touching:
		touch_time += delta
	var holding := touching and touch_time >= HOLD_TIME
	var events: Array
	if touch_pad != null:
		touch_pad.visible = not engine.over
		events = _pad_step(delta)
	else:
		events = engine.step(delta, touch_pos if holding else null, holding, holding or tap_fire)
	tap_fire = false
	for e in events:
		match e[0]:
			"shot":
				_sfx("shoot")
			"boom":
				_burst(e[1], ROCK_COLORS[e[2]] if e.size() > 2 else SHIP_COLOR, 14 - e[2] * 3)
				_sfx("explode" if e[2] == 0 else "hit")
			"hit":
				_sfx("lose")
			"wave":
				_sfx("powerup")
			"life":
				_sfx("record")
	for s in sparks:
		s[0] += s[1] * delta
		s[2] -= delta
	sparks = sparks.filter(func(s): return s[2] > 0.0)
	if not events.is_empty():
		_update_hud()
	if engine.over and not end_dialog.visible and started:
		_game_over()
	field.queue_redraw()

func _burst(at: Vector2, col: Color, n: int) -> void:
	for i in n:
		var v := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 220.0)
		sparks.append([at, v, randf_range(0.3, 0.8), col])

func _game_over() -> void:
	started = false
	touching = false
	if touch_pad != null:
		touch_pad.visible = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("Score: %d") % engine.score + "   ·   " + tr("Wave %d") % engine.wave + _helped_note()
	if info and not helped:   # a game with a Continue never reaches a record: counted at its first game over
		info.add("Games played")
		info.high("Highest wave", engine.wave)
		if info.high("Best score", engine.score):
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
			if not first and not c.has_meta("rb_bare"):
				c.set_meta("rb_bare", true)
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

## Three ships again, same wave, same score. Once a game.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	started = true
	end_dialog.visible = false
	_sfx("powerup")
	_update_hud()
	_save_game()
	return true

# ---------- looks ----------

func _ship_color() -> Color:
	return SHIPS[ship_set][1] if ship_set > 0 and HomeKit.full_access() else SHIP_COLOR

## The kit's Look: Classic = lit rocks, Voodoo = flying skulls.
func _set_skin(name: String) -> void:
	voodoo_on = name == "voodoo"
	if home:
		home._set_retro(false)   # the retro filter ate the shading on the rocks
	field.queue_redraw()

func _add_ship_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Spaceship"))
	var names: Array = []
	for i in SHIPS.size():
		names.append(SHIPS[i][0] if sub or i == 0 else "★ " + tr(SHIPS[i][0]))
	body.add_child(home.choice_row(names, ship_set if sub else 0, _on_ship_set))

func _on_ship_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_ship_set.bind(i))
		return
	ship_set = i
	SaveUtil.write(LOOK_PATH, {"ship": i})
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
# Every draw_circle / polygon call costs about 0.1 ms on a phone, a texture rect almost nothing: stars, shots and
# sparks are one soft disc texture, and all the rocks go into one triangle array.

static var _disc_tex: GradientTexture2D
static var _skull_img: ImageTexture

static func _disc() -> Texture2D:
	if _disc_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_disc_tex = GradientTexture2D.new()
		_disc_tex.gradient = g
		_disc_tex.fill = GradientTexture2D.FILL_RADIAL
		_disc_tex.fill_from = Vector2(0.5, 0.5)
		_disc_tex.fill_to = Vector2(1.0, 0.5)
		_disc_tex.width = 64
		_disc_tex.height = 64
	return _disc_tex

func _dot(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect(_disc(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

## A skull in white and greys, tinted when drawn: a round head, a jaw, sockets, a nose and teeth.
static func _skull_tex() -> Texture2D:
	if _skull_img == null:
		var n := 96
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var q := Vector2(x + 0.5, y + 0.5) / n - Vector2(0.5, 0.5)
				var head := (q - Vector2(0, -0.07)).length() / 0.41
				var jaw := maxf(absf(q.x) / 0.24, absf(q.y - 0.24) / 0.22)
				var d := minf(head, jaw)
				if d > 1.0:
					continue
				var v := 0.72 + 0.28 * clampf(0.5 - (q.x + q.y) * 0.9, 0.0, 1.0)
				var eye := Vector2((absf(q.x) - 0.165) / 0.115, (q.y + 0.03) / 0.125).length()
				var nose := Vector2(q.x / 0.05, (q.y - 0.15) / 0.065).length()
				var teeth := 1.0 if q.y > 0.29 and absf(q.x) < 0.2 and fposmod(q.x + 0.015, 0.1) < 0.03 else 0.0
				v = lerpf(v, 0.06, maxf(maxf(1.0 - smoothstep(0.85, 1.05, eye), 1.0 - smoothstep(0.8, 1.1, nose)), teeth))
				img.set_pixel(x, y, Color(v, v, v, 1.0 - smoothstep(0.95, 1.0, d)))
		_skull_img = ImageTexture.create_from_image(img)
	return _skull_img

func _draw_field() -> void:
	var s := field.size
	field.draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.015, 0.04))
	var big := maxf(s.x, s.y)
	_dot(field, s * Vector2(0.2, 0.25), big * 0.5, Color(0.45, 0.15, 0.9, 0.16))   # two far clouds of gas
	_dot(field, s * Vector2(0.85, 0.75), big * 0.45, Color(0.1, 0.5, 0.9, 0.13))
	for st in stars:
		_dot(field, st[0] * s, st[1] * 1.8, Color(1, 1, 1, 0.6))
	HomeKit.glow_rect(field, Rect2(Vector2.ZERO, s).grow(-1), Color(HomeKit.PURPLE, 0.5), 1.5)
	if voodoo_on:
		for r in engine.rocks:
			var rs: float = RbEngine.ROCK_R[r.s] * 1.15
			field.draw_set_transform(r.p, sin(r.rot) * 0.6, Vector2.ONE)
			field.draw_texture_rect(_skull_tex(), Rect2(-rs, -rs, rs * 2.0, rs * 2.0), false, ROCK_COLORS[r.s].lerp(Color.WHITE, 0.45))
		field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		_draw_rocks()
	var ship := _ship_color()
	for b in engine.bullets:
		_dot(field, b.p, 9.0, Color(ship, 0.5))
		_dot(field, b.p, 4.0, Color.WHITE)
	for sp in sparks:
		_dot(field, sp[0], 4.0, Color(sp[3], clampf(sp[2] * 2.0, 0.0, 1.0)))
	if engine.alive and started and (engine.safe <= 0.0 or int(engine.safe * 8.0) % 2 == 0):
		_draw_ship(field, engine.ship_pos, engine.ship_angle, _thrusting())
	if touching and touch_time >= HOLD_TIME:
		field.draw_arc(touch_pos, 26, 0, TAU, 24, Color(ship, 0.35), 2.0, true)

func _thrusting() -> bool:
	if touch_pad != null:
		return touch_pad.get_vector("move").length() > 0.0
	return touching and touch_time >= HOLD_TIME

## Lit from the top left: each facet takes its brightness from the way it faces.
func _draw_rocks() -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var edges := PackedVector2Array()
	var edge_cols := PackedColorArray()
	var light := Vector2(-0.7, -0.7)
	for r in engine.rocks:
		var rad: float = RbEngine.ROCK_R[r.s]
		var base: Color = ROCK_COLORS[r.s]
		var n: int = r.shape.size()
		for k in n:
			var a: Vector2 = r.p + r.shape[k].rotated(r.rot) * rad
			var b: Vector2 = r.p + r.shape[(k + 1) % n].rotated(r.rot) * rad
			var lit: float = ((a + b) * 0.5 - r.p).normalized().dot(light)
			var at := pts.size()
			pts.append_array([r.p, a, b])
			cols.append_array([base.darkened(0.5), base.darkened(0.62 - 0.34 * lit), base.darkened(0.62 - 0.34 * lit)])
			idx.append_array([at, at + 1, at + 2])
			edges.append_array([a, b])
			edge_cols.append(base.lightened(0.15 + 0.2 * maxf(lit, 0.0)))
	if idx.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(field.get_canvas_item(), idx, pts, cols)
	field.draw_multiline_colors(edges, edge_cols, 2.5)

func _draw_ship(c: CanvasItem, p: Vector2, a: float, flame: bool) -> void:
	var r := RbEngine.SHIP_R * 1.5
	var ship := _ship_color()
	var pts := PackedVector2Array([p + Vector2(r, 0).rotated(a), p + Vector2(-r * 0.75, r * 0.65).rotated(a),
		p + Vector2(-r * 0.4, 0).rotated(a), p + Vector2(-r * 0.75, -r * 0.65).rotated(a)])
	_dot(c, p, r * 2.2, Color(ship, 0.22))
	c.draw_colored_polygon(pts, ship.darkened(0.55))
	HomeKit.glow_polyline(c, pts, ship, 2.2, true)
	if flame:
		var f := randf_range(0.8, 1.3)
		_dot(c, p + Vector2(-r, 0).rotated(a), r * 0.9 * f, Color(HomeKit.GOLD, 0.6))
		HomeKit.glow_polyline(c, PackedVector2Array([p + Vector2(-r * 0.55, r * 0.3).rotated(a),
			p + Vector2(-r * (0.9 + f * 0.6), 0).rotated(a), p + Vector2(-r * 0.55, -r * 0.3).rotated(a)]), HomeKit.GOLD, 2.0)

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 3.2, 50.0)
	var o := c.size / 2.0
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for spot in [[Vector2(-2.0, -0.4), 1.0, 0], [Vector2(1.9, 0.05), 0.6, 1], [Vector2(0.9, -0.9), 0.35, 2]]:
		var pts := PackedVector2Array()
		for i in 10:
			pts.append(o + spot[0] * k + Vector2.RIGHT.rotated(TAU * i / 10.0) * k * spot[1] * r.randf_range(0.75, 1.05))
		HomeKit.glow_polyline(c, pts, ROCK_COLORS[spot[2]], 2.5, true)
	_draw_ship(c, o + Vector2(-0.1, 0.6) * k, -PI / 2.0 + 0.5, true)
	for i in 3:
		c.draw_circle(o + Vector2(0.15 + i * 0.22, 0.15 - i * 0.38) * k, 3.0, Color.WHITE)

# ---------- pause / save ----------

func _on_pause() -> void:
	touching = false
	home.pause()

func _go_home() -> void:
	home.go_home()

static func _v(v: Vector2) -> Array:
	return [v.x, v.y]

static func _p(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func _save_game() -> void:
	if not started or engine.over:
		return
	var rocks: Array = []
	for r in engine.rocks:
		var shape: Array = []
		for p in r.shape:
			shape.append(_v(p))
		rocks.append({"p": _v(r.p), "v": _v(r.v), "s": r.s, "rot": r.rot, "spin": r.spin, "shape": shape})
	SaveUtil.write(SAVE_PATH, {"score": engine.score, "lives": engine.lives, "wave": engine.wave, "next_life": engine.next_life,
		"ship": _v(engine.ship_pos), "vel": _v(engine.ship_vel), "angle": engine.ship_angle, "alive": engine.alive,
		"rocks": rocks, "size": _v(engine.size), "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Score: %d") % int(d.get("score", 0)) + "   ·   " + tr("Wave %d") % int(d.get("wave", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_new_game()
		return
	_new_game()
	var old := _p(d.get("size", [engine.size.x, engine.size.y]))
	var k := Vector2(engine.size.x / maxf(1.0, old.x), engine.size.y / maxf(1.0, old.y))
	helped = bool(d.get("helped", false))
	engine.score = int(d.get("score", 0))
	engine.lives = int(d.get("lives", 3))
	engine.wave = int(d.get("wave", 1))
	engine.next_life = int(d.get("next_life", RbEngine.EXTRA_LIFE_EVERY))
	engine.ship_pos = _p(d.get("ship", [0, 0])) * k
	engine.ship_vel = _p(d.get("vel", [0, 0]))
	engine.ship_angle = float(d.get("angle", -PI / 2.0))
	engine.safe = RbEngine.SAFE_TIME
	engine.rocks = []
	for r in d.get("rocks", []):
		var shape := PackedVector2Array()
		for p in r.get("shape", []):
			shape.append(_p(p))
		engine.rocks.append({"p": _p(r.p) * k, "v": _p(r.v), "s": int(r.s), "rot": float(r.rot), "spin": float(r.spin), "shape": shape})
	if engine.rocks.is_empty():
		engine.next_wave()
	_update_hud()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)


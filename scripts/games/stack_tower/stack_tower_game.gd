extends Control

## Stack Tower: tap anywhere to drop the sliding slab onto the tower.

const StEngine = preload("res://scripts/games/stack_tower/stack_tower_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S4 Monument (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/stack_tower/menu_styles.gd")
const HomeKit = preload("res://scripts/games/stack_tower/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SoundLib = preload("res://scripts/games/stack_tower/sound_lib.gd")
const HELP := preload("res://scripts/games/stack_tower/stack_tower_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://stack_tower_save.json"

const SLAB_H := 0.22   # slab height, in tower widths
const VISIBLE := 14    # layers kept on screen

const LOOK_PATH := "user://stack_tower_look.json"
## Slab colours a subscriber can pick (looks only); the colours are in _slab_col().
const SLABS := [["Classic"], ["Sunset"], ["Ice"]]

var slab_set := 0      # ⚙ Options (subscribers)
var voodoo_on := false
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var cam: float = 0.0          # layers scrolled away (smoothed)
var falling: Array = []       # [x, w, layer, y_offset, vy, hue]
var flash: float = 0.0
var flash_text := ""

var field: Control
var score_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/stack_tower/stack_tower_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = StEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		slab_set = clampi(int(look.get("slabs", 0)), 0, SLABS.size() - 1)
	_build_ui()
	engine.reset()
	_music("calm")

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
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 44)
	score_label.add_theme_color_override("font_color", HomeKit.GOLD.lerp(Color.WHITE, 0.6))
	score_label.add_theme_color_override("font_outline_color", Color(HomeKit.GOLD, 0.5))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(76, 0)
	bar.add_child(spacer)

	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.clip_contents = true   # the tower scrolls out under the hint line, not over it
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	root.add_child(field)

	var hint := Label.new()
	hint.text = tr("Tap anywhere to drop.")
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", HomeKit.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_bottom", 26)
	hm.add_child(hint)
	root.add_child(hm)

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
		# Menu style (docs/MENU_STYLES.md): S4 Monument; colours analogous orange/amber/yellow.
		# [Dec-2026 audit] Monument with one row made PLAY a small plain word (over a block on a phone):
		# now Bento, a big PLAY tile beside the drawn tower (tried Stickers: tower shrank to a corner).
		# "landing": "monument",
		"landing": "bento",
		"landing_style": MenuStyles,
		"title_font": "res://games/stack_tower/title.ttf",
		"title_colors": [Color("ff7a2e"), Color("ffb43c"), Color("ffe46a")],
		"landing_colors": [Color("1a0c20"), Color("3a1a3a")],
		"menu_color": Color("ffb43c"),
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "slabs", "play_color": Color("ff8a5a"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Tap to drop. Line it up — the overhang gets sliced off.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  " + tr("Play"), "sub": "How high can you build?", "action": _new_game}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_slab_options,
		# (until 2026-12-24: "helps": [{"text": "📏 Wider block", "how": "Doubles the width of the top of the tower and of the next block.", "action": _help_widen}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After a miss, the top of the tower grows wide again and you build on. Once a game. Your best height stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # right of the score
	add_child(drawer)

# ---------- game flow ----------

func _new_game() -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.reset()
	helped = false
	started = true
	cam = 0.0
	falling.clear()
	flash = 0.0
	end_dialog.visible = false
	_update()

func _update() -> void:
	score_label.text = str(engine.score)

func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_drop()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_drop()

func _drop() -> void:
	if not started or engine.over:
		return
	var layer: int = engine.layers.size()
	var res: String = engine.drop()
	if not engine.last_cut.is_empty():
		falling.append([engine.last_cut[0], engine.last_cut[1], layer, 0.0, 0.0, _slab_col(layer)])
	match res:
		"perfect":
			SoundLib.play(self, "impact/plate_light", -4.0)
			_sfx("record" if engine.streak >= StEngine.GROW_AFTER else "pickup")
			flash = 0.6
			flash_text = tr("Perfect!") if engine.streak < 2 else tr("Perfect ×%d") % engine.streak
		"cut":
			SoundLib.play(self, "impact/plate_medium", -2.0)
		"miss":
			SoundLib.play(self, "impact/plate_heavy")
			_sfx("lose")
			_game_over()
	_update()

func _process(delta: float) -> void:
	if not started and falling.is_empty():
		return
	delta = minf(delta, 0.05)
	engine.step(delta)
	var want := maxf(0.0, engine.layers.size() - VISIBLE * 0.6)
	cam = lerpf(cam, want, minf(1.0, delta * 5.0))
	for f in falling:
		f[4] += 3.0 * delta
		f[3] += f[4] * delta
	falling = falling.filter(func(f): return f[3] < 6.0)
	flash = maxf(0.0, flash - delta)
	field.queue_redraw()

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("The slab missed!") + "\n" + tr("Height: %d") % engine.score + _helped_note()
	if info and not helped:   # a game with a Continue never reaches a record: counted at its first miss
		info.add("Games played")
		info.high("Most perfect drops in a row", engine.best_streak)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	_set_over_buttons()
	var t := create_tween()
	t.tween_interval(0.9)
	t.tween_callback(_show_end)

func _show_end() -> void:
	if engine.over:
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
			if not first and not c.has_meta("st_bare"):
				c.set_meta("st_bare", true)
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
	end_dialog.get_meta("message_label").text = tr("Height: %d") % engine.score   # room for the lines above
	over_second.visible = false
	end_dialog.visible = true

## The top gets wide again and the tower goes on. Once a game.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	started = true
	end_dialog.visible = false
	flash = 0.6
	flash_text = ""
	_sfx("powerup")
	_update()
	_save_game()
	return true

# ---------- looks ----------

func _slab_col(layer: int) -> Color:
	var look: int = slab_set if HomeKit.full_access() else 0
	if look == 1:
		return Color.from_hsv(fposmod(0.92 + 0.11 * (0.5 + 0.5 * sin(layer * 0.45)) * 2.0, 1.0), 0.8, 1.0)
	if look == 2:
		return Color.from_hsv(0.56 + 0.05 * sin(layer * 0.5), 0.35 + 0.25 * sin(layer * 0.8), 1.0)
	return _hue(layer)

## The kit's Look: Voodoo = a skull on every slab.
func _set_skin(name: String) -> void:
	voodoo_on = name == "voodoo"
	if home:
		home._set_retro(false)   # the retro filter ate the shading on the slabs
	field.queue_redraw()

func _add_slab_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Slab colours"))
	var names: Array = []
	for i in SLABS.size():
		names.append(SLABS[i][0] if sub or i == 0 else "★ " + tr(SLABS[i][0]))
	body.add_child(home.choice_row(names, slab_set if sub else 0, _on_slab_set))

func _on_slab_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_slab_set.bind(i))
		return
	slab_set = i
	SaveUtil.write(LOOK_PATH, {"slabs": i})
	field.queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game)

func review_over() -> void:
	engine.score = 23
	engine.over = true
	_game_over()
	_show_end()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- drawing ----------

static func _hue(layer: int) -> Color:
	return Color.from_hsv(fposmod(0.5 + layer * 0.035, 1.0), 0.85, 1.0)

static var _skull_img: ImageTexture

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

## Tower width in pixels, the slab height and the screen y of a layer.
func _geom() -> Dictionary:
	var unit: float = minf(field.size.x * 0.6, field.size.y / (VISIBLE * SLAB_H + 1.0)) / StEngine.WIDTH
	var ox: float = (field.size.x - StEngine.WIDTH * unit) / 2.0
	var h: float = StEngine.WIDTH * SLAB_H * unit
	return {"u": unit, "ox": ox, "h": h, "base": field.size.y - h * 1.5}

func _layer_y(i: float, g: Dictionary) -> float:
	return g.base - (i - cam) * g.h

func _slab(x: float, w: float, y: float, col: Color, g: Dictionary) -> void:
	var r := Rect2(g.ox + x * g.u, y, w * g.u, g.h - 2.0)
	# (until 2026-12-24: see-through, 0.22 fill)
	field.draw_rect(r, Color(col.darkened(0.55), col.a))
	field.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.3)), Color(col.darkened(0.2), col.a))
	field.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.8), Vector2(r.size.x, r.size.y * 0.2)), Color(0, 0, 0, 0.25 * col.a))
	if voodoo_on and r.size.x > r.size.y:
		var k := r.size.y * 0.9
		field.draw_texture_rect(_skull_tex(), Rect2(r.get_center() - Vector2(k, k) * 0.5, Vector2(k, k)), false, Color(col.lerp(Color.WHITE, 0.7), col.a))
	HomeKit.glow_rect(field, r, col, 2.0)

func _draw_field() -> void:
	if engine.layers.is_empty():
		return
	var g := _geom()
	for f in falling:  # behind the tower
		_slab(f[0], f[1], _layer_y(f[2], g) + f[3] * g.h * 4.0, Color(f[5], 0.7), g)
	for i in engine.layers.size():
		var y := _layer_y(i, g)
		if y > field.size.y + g.h or y < -g.h:
			continue
		var l: Array = engine.layers[i]
		_slab(l[0], l[1], y, _slab_col(i), g)
	if not engine.over and started:
		var n: int = engine.layers.size()
		_slab(engine.cur_x, engine.cur_w, _layer_y(n, g), _slab_col(n), g)
	if flash > 0.0:
		var top_y := _layer_y(engine.layers.size() - 1, g)
		var l2: Array = engine.layers[-1]
		var r := Rect2(g.ox + l2[0] * g.u, top_y, l2[1] * g.u, g.h).grow(10.0 * (1.0 - flash / 0.6) + 2.0)
		HomeKit.glow_rect(field, r, Color(Color.WHITE, flash / 0.6), 2.0)
		HomeKit.glow_text(field, Vector2(field.size.x / 2.0, top_y - g.h * 2.0), flash_text, 34, HomeKit.GOLD)

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y / 7.0, 22.0)
	var base := Vector2(c.size.x / 2.0, c.size.y - h)
	var widths := [6.0, 5.6, 5.6, 4.8, 4.8, 4.4]
	var offs := [0.0, 0.2, 0.2, 0.6, 0.6, 0.8]
	for i in widths.size():
		var w: float = widths[i] * h * 1.3
		var r := Rect2(base + Vector2(-3.0 * h * 1.3 + offs[i] * h * 1.3, -i * h * 1.1), Vector2(w, h))
		c.draw_rect(r, Color(_hue(i), 0.25))
		HomeKit.glow_rect(c, r, _hue(i), 2.0)
	var r2 := Rect2(base + Vector2(-0.5 * h, -6.6 * h * 1.1), Vector2(4.4 * h * 1.3, h))
	HomeKit.glow_rect(c, r2, _hue(6), 2.0, 0.25)

# ---------- pause / save ----------

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or engine.over:
		return
	SaveUtil.write(SAVE_PATH, {"layers": engine.layers, "score": engine.score, "streak": engine.streak, "best": engine.best_streak, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Height: %d") % int(d.get("score", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	_new_game()
	if d == null or d.get("layers", []).is_empty():
		return
	engine.layers = []
	for l in d.layers:
		engine.layers.append([float(l[0]), float(l[1])])
	engine.cur_w = engine.layers[-1][1]
	helped = bool(d.get("helped", false))
	engine.score = int(d.get("score", 0))
	engine.streak = int(d.get("streak", 0))
	engine.best_streak = int(d.get("best", 0))
	engine._spawn()
	cam = maxf(0.0, engine.layers.size() - VISIBLE * 0.6)
	_update()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## The hub's shared music library (Music autoload, apps from v0.33; older
## ones play no music).
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)


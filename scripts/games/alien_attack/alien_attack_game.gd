extends Control

## Alien Attack -- slide to move your cannon; it fires on its own.

const AAEngine = preload("res://scripts/games/alien_attack/alien_attack_engine.gd")
## Menus: carousel standard, stock tier, since 2026-12-24 (was S1 Corner Ghost, menu_styles.gd).
const Carousel = preload("res://scripts/games/alien_attack/alien_attack_carousel.gd")
const HomeKit = preload("res://scripts/games/alien_attack/home_kit.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

## Recorded sounds from the shared library (shots, explosions); wave/help chimes stay synth.
const SoundLib = preload("res://scripts/games/alien_attack/sound_lib.gd")
const BEST_PATH := "user://alien_attack_best.json"
const SAVE_PATH := "user://alien_attack_save.json"   # a game in play (Resume)
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # STANDARDS §18; APK-side, load() guarded
var cloud: Node = null
const ROW_COLORS := [Color(1, 0.4, 0.8), Color(0.7, 0.5, 1), Color(0.4, 0.8, 1), Color(0.4, 1, 0.6), Color(1, 0.9, 0.4)]
## 8×6 pixel alien ("#" = filled), two animation frames
const SPRITES := [
	["..#..#..", "...##...", "..####..", ".##.##.#", "########", "#.#..#.#"],
	["..#..#..", "#..##..#", "#.####.#", "###.##.#", ".######.", ".#....#."],
]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: AAEngine
var board: Control
var info_label: Label
var start_dialog: ColorRect
var over_dialog: ColorRect
var pause_dialog: ColorRect
var running := false
var best: int = 0
var anim: float = 0.0
var stars: Array = []
var banner_time: float = 0.0
## Skull mode (skulls and voodoo dolls instead of aliens). Loaded, never
## preloaded: packs also run on apps before v0.21, which keep the aliens.
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on: bool = false
var rotate_hint: Control

## Called by the ⚙ drawer's Skull mode toggle; redraws in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	if voodoo_on and skull_sheet == null:
		_make_skull_sheet()
	if board:
		board.queue_redraw()

## The kit's look switch. With "retro" in the config the kit only turns its screen filter and never calls
## _set_voodoo: until 2026-12-24 this game's skulls never showed. Classic = filter + aliens, Voodoo = skulls.
func _set_skin(n: String) -> void:
	if home:
		home._set_retro(n != "voodoo")
	_set_voodoo(n == "voodoo")

const SKULL_CELL := 128.0
var skull_sheet: SubViewport   # one picture per row, drawn once: 55 skulls a frame from scratch would lag on phones

func _make_skull_sheet() -> void:
	skull_sheet = SubViewport.new()
	skull_sheet.size = Vector2i(int(SKULL_CELL) * ROW_COLORS.size(), int(SKULL_CELL))
	skull_sheet.transparent_bg = true
	skull_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.draw.connect(_draw_skull_sheet.bind(c))
	skull_sheet.add_child(c)
	add_child(skull_sheet)

func _draw_skull_sheet(c: Control) -> void:
	for row in ROW_COLORS.size():
		var at := Vector2((row + 0.5) * SKULL_CELL, SKULL_CELL * 0.5)
		if row == 2:
			Voodoo.draw_doll(c, at, SKULL_CELL * 0.75, Voodoo.BONE, Voodoo.INK, Color(0, 0, 0, 0.6))
		else:
			Voodoo.draw_skull(c, at, SKULL_CELL * 0.75, ROW_COLORS[row].lerp(Voodoo.BONE, 0.55), Voodoo.INK, Color(0, 0, 0, 0.6))

func _ready() -> void:
	preload("res://scripts/games/alien_attack/alien_attack_i18n.gd").install(self)
	Orientation.lock_landscape()
	engine = AAEngine.new()
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = int(data.get("best", 0))
	for i in 90:
		stars.append(Vector2(randf() * AAEngine.FIELD.x, randf() * AAEngine.FIELD.y))
	_build_ui()   # (the kit then calls _set_skin with this game's look)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("alien_attack", BEST_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	engine.reset()
	_update_info()
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# Landscape: one slim bar (Hub · score line · Restart) so the field gets
	# the height.
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 8)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 60)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var hub_btn := Button.new()
	# (until 2026-12-24: hub_btn.text = "⏸", a boxed tile; now two drawn bars, §19f)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		hub_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hub_btn.draw.connect(_draw_pause.bind(hub_btn))
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 24)
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.clip_text = true   # never wider than the bar; _fit_info shrinks it first
	bar.add_child(info_label)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.add_theme_font_size_override("font_size", 24)
	HomeKit.bare_button(restart_btn, HomeKit.CYAN)
	restart_btn.pressed.connect(_start)
	bar.add_child(restart_btn)

	var bm := MarginContainer.new()
	bm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bm.add_theme_constant_override("margin_left", 8)
	bm.add_theme_constant_override("margin_right", 8)
	bm.add_theme_constant_override("margin_bottom", 8)
	root.add_child(bm)
	board = Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	bm.add_child(board)

	start_dialog = UI.build_dialog(tr("👾 Alien Attack"), [
		{"text": tr("Start"), "action": _start},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	start_dialog.get_meta("message_label").text = tr("Slide to move. Your cannon fires by itself — dodge the bombs!")
	add_child(start_dialog)
	over_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _start})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	add_child(over_dialog)
	_find_over_buttons()
	_bare_dialog()
	pause_dialog = UI.build_dialog(tr("Paused"), [
		{"text": tr("Resume"), "action": _resume},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	])
	add_child(pause_dialog)
	# Phones that ignore the landscape lock (or the PC build) get asked to turn.
	rotate_hint = ColorRect.new()
	rotate_hint.color = Color(0.03, 0.03, 0.07, 0.96)
	rotate_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	rotate_hint.offset_top = 84.0   # ⏸ stays in reach
	rotate_hint.mouse_filter = Control.MOUSE_FILTER_STOP
	rotate_hint.visible = false
	var hint := Label.new()
	hint.text = "⟳\n" + tr("Rotate your device to landscape")
	hint.add_theme_font_size_override("font_size", 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	rotate_hint.add_child(hint)
	add_child(rotate_hint)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/alien_attack/alien_attack_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best > 0:
			info.high("Best score", best)
	add_child(SettingsDrawer.new())

func _start() -> void:
	SaveUtil.delete(SAVE_PATH)
	helped = false
	hold = 0.0
	_clear_fx()
	engine.reset()
	over_dialog.visible = false
	running = true
	banner_time = 1.5
	_update_info()

func _resume() -> void:
	running = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and running and home:
			home.pause()

func _update_info() -> void:
	info_label.text = tr("👾 Alien Attack") + "     " + tr("Wave %d   Score: %d   Lives: %s   Best: %d") % [engine.wave, engine.score, "♥".repeat(max(0, engine.lives)), best]
	_fit_info()

## Big scores, Spanish and extra-large text stay on one line.
func _fit_info() -> void:
	var room := size.x - 260.0
	var font := info_label.get_theme_font("font")
	var fs := 24
	while fs > 12 and font.get_string_size(info_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	if info_label.get_theme_font_size("font_size") != fs:
		info_label.add_theme_font_size_override("font_size", fs)

func _process(delta: float) -> void:
	anim += delta
	var vp := get_viewport_rect().size
	rotate_hint.visible = vp.x < vp.y and not over_dialog.visible
	banner_time = max(0.0, banner_time - delta)
	_fx_step(minf(delta, 0.05))
	if running and hold > 0.0:   # after Resume or Continue: a moment to find the cannon
		hold -= delta
	elif running and not rotate_hint.visible:   # (until 2026-12-24 the game ran on behind the rotate hint)
		var pre := [engine.score, engine.lives, engine.shots.size()]
		var ev := engine.step(min(delta, 0.05))
		_watch_sfx(pre, ev)
		if ev == "wave":
			banner_time = 1.5
		elif ev == "over":
			_game_over()
		_update_info()
	board.queue_redraw()

func _game_over() -> void:
	running = false
	SaveUtil.delete(SAVE_PATH)
	if not helped:   # a helped game never reaches a record: counted at its first game over
		if engine.score > best:
			best = engine.score
			SaveUtil.write(BEST_PATH, {"best": best})
			if cloud:
				cloud.saved()
		if info:
			info.add("Games played")
			info.best("Best score", best)
			info.high("Highest wave", engine.wave)
	over_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score + "\n" + tr("Best: %d") % best + _helped_note()
	_set_over_buttons()
	over_dialog.visible = true

func _scale() -> float:
	return min(board.size.x / AAEngine.FIELD.x, board.size.y / AAEngine.FIELD.y)

func _origin() -> Vector2:
	return (board.size - AAEngine.FIELD * _scale()) / 2.0

func _draw_board() -> void:
	var s := _scale()
	var o := _origin()
	board.draw_rect(Rect2(o, AAEngine.FIELD * s), Color(0.02, 0.02, 0.06))
	for i in stars.size():   # three depths, drifting down
		var deep := i % 3
		var sp := Vector2(stars[i].x, fposmod(stars[i].y + (0.0 if calm else anim * (4.0 + 5.0 * deep)), AAEngine.FIELD.y - 4.0))
		var tw := 0.75 if calm else 0.75 + 0.25 * sin(anim * 2.0 + i)
		board.draw_rect(Rect2(o + sp * s, Vector2.ONE * (1.5 + deep * 0.8)), Color(0.85, 0.9, 1, (0.22 + 0.16 * deep) * tw))
	var frame := int(anim * 2.0) % 2
	for b in engine.shield_blocks:
		var sc := Color(0.35, 1, 0.5) if b.hp >= AAEngine.SHIELD_HP else Color(0.25, 0.7, 0.35)
		board.draw_rect(Rect2(o + b.rect.position * s, b.rect.size * s + Vector2(0.5, 0.5)), sc)
	for a in engine.aliens:
		if not a.alive:
			continue
		var r := engine.alien_rect(a)
		if voodoo_on:
			# Skull mode: rows of skulls, with voodoo dolls in the middle row,
			# bobbing in step with the march.
			var bob := Vector2(0, (2.0 if frame == 0 else -2.0) * s)
			var center: Vector2 = o + r.get_center() * s + bob
			var size: float = r.size.y * s * 1.25
			var cell := Vector2.ONE * size / 0.75
			board.draw_texture_rect_region(skull_sheet.get_texture(), Rect2(center - cell / 2.0, cell), Rect2(a.row * SKULL_CELL, 0, SKULL_CELL, SKULL_CELL))
			continue
		var sprite: Array = SPRITES[frame]
		var px := r.size.x / 8.0
		var py := r.size.y / 6.0
		for yy in 6:
			var line: String = sprite[yy]
			for xx in 8:
				if line[xx] == "#":
					board.draw_rect(Rect2(o + (r.position + Vector2(xx * px, yy * py)) * s, Vector2(px, py) * s + Vector2(0.5, 0.5)), ROW_COLORS[a.row])
	for sp in sparks:   # [position, velocity, seconds left, colour] in field units
		board.draw_rect(Rect2(o + (sp[0] - Vector2(2.5, 2.5)) * s, Vector2(5, 5) * s), Color(sp[3], clampf(sp[2] * 2.5, 0.0, 1.0)))
	for p in engine.shots:
		_glow(o + p * s, 15.0 * s, Color(0.3, 0.9, 1, 0.45))
		board.draw_rect(Rect2(o + (p - Vector2(2, 10)) * s, Vector2(4, 16) * s), Color(0.6, 1, 1))
	for b in engine.bombs:
		_glow(o + b * s, 17.0 * s, Color(1, 0.4, 0.15, 0.5))
		board.draw_rect(Rect2(o + (b - Vector2(3, 8)) * s, Vector2(6, 14) * s), Color(1, 0.5, 0.3))
	# cannon (blinks after a hit)
	if engine.hit_flash <= 0.0 or int(anim * 10.0) % 2 == 0:
		var c := o + Vector2(engine.ship_x, AAEngine.SHIP_Y) * s
		var w := AAEngine.SHIP_W * s
		_glow(c + Vector2(0, 4 * s), 52.0 * s, Color(0.3, 1, 0.45, 0.22))
		board.draw_rect(Rect2(c + Vector2(-w / 2.0, 0), Vector2(w, 16 * s)), Color(0.4, 1, 0.5))
		board.draw_rect(Rect2(c + Vector2(-w * 0.3, -8 * s), Vector2(w * 0.6, 10 * s)), Color(0.4, 1, 0.5))
		board.draw_rect(Rect2(c + Vector2(-3 * s, -20 * s), Vector2(6 * s, 14 * s)), Color(0.4, 1, 0.5))
	if flash > 0.0:
		board.draw_rect(Rect2(o, AAEngine.FIELD * s), Color(1, 0.35, 0.3, flash * 0.3))
	if banner_time > 0.0 and running:
		board.draw_string(ThemeDB.fallback_font, o + Vector2(0, AAEngine.FIELD.y * s * 0.6), tr("Wave %d") % engine.wave,
			HORIZONTAL_ALIGNMENT_CENTER, AAEngine.FIELD.x * s, 48, Color(1, 0.9, 0.4))

func _on_board_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		engine.set_ship((event.position.x - _origin().x) / _scale())

# ---------- result card + Continue (the kit's help) ----------

var helped := false          # this game used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

## Two drawn bars for Pause (no box, §19f).
func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0), Color(0.8, 0.95, 1.0))

func _over_box() -> Node:
	return over_dialog.get_meta("message_label").get_parent()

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
			if not first and not c.has_meta("aa_bare"):
				c.set_meta("aa_bare", true)
				HomeKit.bare_button(c, Color(0.8, 0.95, 1.0))
			first = false

func _find_over_buttons() -> void:
	var box := _over_box()
	var bs: Array = box.get_children().filter(func(c): return c is Button)
	over_main = bs[0]
	over_second = bs[1]
	help_out = HomeKit.label("", 22, Color(0.8, 0.95, 1.0), true)
	help_out.name = "HelpOut"
	help_out.custom_minimum_size = Vector2(500, 0)   # wide: this game lies sideways, a tall card would run off the top
	help_out.mouse_filter = Control.MOUSE_FILTER_STOP
	help_out.visible = false
	help_out.gui_input.connect(_on_help_out_input)
	box.add_child(help_out)
	box.move_child(help_out, over_main.get_index())

func _on_help_out_input(ev: InputEvent) -> void:
	home._help_offer_input(ev)

func _helped_note() -> String:
	return "\n" + tr("Record counted before the Continue.") if helped else ""

## A finished game, first time.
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
		_start()

func _on_over_second() -> void:
	if _can_continue():
		_start()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	over_second.visible = false   # the wait takes the used-up button's row: the card fits a sideways screen

## Three lives again in the same wave.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	running = true
	hold = 1.2
	banner_time = 1.5
	over_dialog.visible = false
	_clear_fx()
	_sfx("powerup")
	_update_info()
	_save_game()
	return true

# ---------- save / resume (§6) ----------

var hold := 0.0   # seconds the aliens stand still after Resume or Continue

## The kit calls this when a game is left (Home, the app put away).
func _save_game() -> void:
	if not running or engine.over:
		return
	var d := engine.to_dict()
	d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return tr("Wave %d") % int(d.get("wave", 1)) if d is Dictionary else ""

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_dict(d):
		_start()
		return
	helped = bool(d.get("helped", false))
	_clear_fx()
	over_dialog.visible = false
	running = true
	hold = 1.2
	banner_time = 1.5
	_update_info()

## Cloud copy vs device copy: the higher best score wins.
func _progress_score(d: Dictionary) -> int:
	return int(d.get("best", 0))

func _on_cloud_progress() -> void:
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = maxi(best, int(data.get("best", 0)))
		_update_info()

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

# ---------- looks only: bits of a shot alien, a flash when hit, soft light ----------

var sparks: Array = []
var flash := 0.0
var calm := false   # ✨ Effects: Reduced -> no bits, no flash, still stars

func _clear_fx() -> void:
	sparks.clear()
	flash = 0.0
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
	calm = d is Dictionary and bool(d.get("reduce", false))

func _fx_step(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 2.5)
	for p in sparks:
		p[0] += p[1] * delta
		p[1] = p[1] * (1.0 - 2.0 * delta) + Vector2(0, 160.0 * delta)
		p[2] -= delta
	sparks = sparks.filter(func(p): return p[2] > 0.0)

func _burst(at: Vector2, n: int, speed: float, col: Color) -> void:
	if calm:
		return
	for i in n:
		sparks.append([at, Vector2.from_angle(randf() * TAU) * speed * randf_range(0.3, 1.0), randf_range(0.25, 0.7), col])

func _glow(c: Vector2, r: float, col: Color) -> void:
	board.draw_texture_rect(Carousel.Art.soft_disc(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

## Half a minute played by a simple gunner.
func review_play() -> void:
	seed(4)
	home.play_now(_start)
	for i in 60 * 14:
		engine.set_ship(500.0 + 330.0 * sin(i * 0.012))
		engine.step(1.0 / 60.0)
		engine.lives = 3
		if engine.over:
			break
	banner_time = 0.0
	hold = 0.0

func review_over() -> void:
	engine.over = true
	_game_over()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/alien_attack/alien_attack_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Carousel standard since 2026-12-24 (alien_attack_carousel.gd). Was "landing": "ghost" (S1), "landing_style": MenuStyles.
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"records": true,       # one 🏆 Records screen (leaderboard, achievements, stats)
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"landing_art": true,
		"art": "res://games/alien_attack/landing_bg.jpg",
		"title_font": "res://games/alien_attack/title.ttf",
		"title_colors": [Color("9cff3a"), Color("b44cff")],
		"landing_colors": [Color("060410"), Color("180a30")],
		"menu_color": Color("9cff3a"),
		"retro": true,
		"help": preload("res://scripts/games/alien_attack/alien_attack_help.gd"),
		"info": info,
		"play_look": "pixel", "play_color": Color("9b6bff"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"subtitle": "Slide to aim. Your cannon fires by itself — dodge the bombs!",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "Three lives", "action": _start}],
		"restart": _start,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		# (until 2026-12-24: "helps": [{"text": "❤ Extra life", "how": "Gives you one more life, right now.", "action": _help_life}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After game over, you get three lives back and play on in the same wave, with the aliens back at the top. Once a game. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board_note": "Your best score.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var px := minf(c.size.y / 9.0, 16.0)
	var sprite: Array = SPRITES[0]
	var o := Vector2(c.size.x / 2.0 - px * 4.0, c.size.y / 2.0 - px * 4.5)
	for yy in 6:
		for xx in 8:
			if sprite[yy][xx] == "#":
				var r := Rect2(o + Vector2(xx, yy) * px, Vector2(px - 1, px - 1))
				c.draw_rect(r.grow(3), Color(ROW_COLORS[0], 0.18))
				c.draw_rect(r, ROW_COLORS[0])
	# the cannon and its shot
	var base := Vector2(c.size.x / 2.0, c.size.y - 10)
	HomeKit.glow_line(c, base + Vector2(0, -px * 1.2), base + Vector2(0, -px * 2.6), HomeKit.CYAN, 3.0)
	HomeKit.glow_rect(c, Rect2(base + Vector2(-px * 1.6, -px * 1.0), Vector2(px * 3.2, px)), HomeKit.LIME, 2.0, 0.3)

## Sounds from what changed this frame (the engine only reports waves).
func _watch_sfx(pre: Array, ev: String) -> void:
	for k in engine.killed:
		_burst(k[0], 12, 260.0, ROW_COLORS[k[1]])
	if engine.lives < pre[1] or ev == "over":
		_burst(Vector2(engine.ship_x, AAEngine.SHIP_Y), 26, 420.0, Color(0.5, 1, 0.6))
		if not calm:
			flash = 1.0
	if ev == "wave":   # (until 2026-12-24 below the explosion's elif: the last alien always scores, so it never played)
		_sfx("powerup")
	if engine.lives < pre[1] or ev == "over":
		SoundLib.play(self, "scifi/low_frequency_explosion", 0.0)
	elif engine.score > pre[0]:
		SoundLib.play(self, "scifi/explosion_crunch", -6.0)  # an alien blown up
	# The cannon fires every 0.42 s, so its shot stays well under the rest.
	if engine.shots.size() > pre[2]:
		SoundLib.play(self, "scifi/laser_retro", -14.0)

func _sfx(sound: String, volume_db: float = 0.0) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound, volume_db)

# ---------- helps (STANDARDS §17) ----------

## ❤ help: one more life. Not used since 2026-12-24 (see _build_home and _help_continue).
func _help_life() -> bool:
	if not running or engine.over:
		return false
	engine.lives += 1
	_sfx("powerup")
	return true

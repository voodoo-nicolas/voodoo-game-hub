extends Control

## Archery Clash 2D (id sky_archers): real-time stickman archery on floating islands (not turn based). Drag back
## like a slingshot, let go to fire; archers on the other islands reload and shoot at you
## meanwhile. Headshots, coins, unlockable arrows (fire / ice / blast), shield, triple, helmet.
## All art is drawn in code. Landing menu style: S7 Cinema (docs/MENU_STYLES.md), chosen
## because the last Arcade game used S6 and the dark-blue night look suits it.
## Menus since 2026-12-13: the carousel standard (sky_archers_carousel.gd, menu-redesign skill, STOCK tier).
## Look pass 2026-12-13 (owner: "visual quality overhaul"): sky shader (gradient, drifting clouds, stars,
## moon in Skull mode), far islands in two parallax layers, floating islands as their own cached nodes
## behind the play layer, neon archers with halos, breathing / recoil / tip-over death, arrow trails and
## embers, impact sparks, coins flying to the counter, screen shake, a framed HUD with a lagging health
## bar, styled arrow / shop buttons with press feedback, animated wave banner. Gameplay untouched.
## Save / resume 2026-12-13: the run's numbers survive leaving (engine.to_dict); see _save_game.

const SkyEngine = preload("res://scripts/games/sky_archers/sky_archers_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const HomeKit = preload("res://scripts/games/sky_archers/home_kit.gd")
const MenuStyles = preload("res://scripts/games/sky_archers/menu_styles.gd")
const Carousel = preload("res://scripts/games/sky_archers/sky_archers_carousel.gd")
const Fx = preload("res://scripts/games/sky_archers/fx_lib.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/sky_archers/sky_archers_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://sky_archers_run.json"

const LEVELS := ["Easy", "Normal", "Hard"]
const KIND_ICON := ["➳", "🔥", "❄", "💥"]
const KIND_NAME := ["Arrow", "Fire", "Ice", "Blast"]
const KIND_COL := [Color("f2d08a"), Color("ff7a2a"), Color("9fe8ff"), Color("ff4a6a")]
const ORANGE := Color("ff8a1e")
const GREEN := Color("22ee77")
const GOLD := Color("ffd23a")
## Recorded sounds from the shared library (shots, hits, blasts, shield); UI taps stay synth.
const SoundLib = preload("res://scripts/games/sky_archers/sound_lib.gd")
## Skull mode (2026-12-02): skeleton archers with skull heads on gravestone islands, a blood-purple
## night with a moon and bats. Loaded, never preloaded (older apps lack voodoo.gd).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on := false
const BONE := Color(0.9, 0.87, 0.76)
const BAR_H := 96.0   # bottom arrow bar height, screen px
const TOP_H := 96.0   # HUD height, screen px
const MAX_PARTS := 220

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var level := 1
var kind := 0
var dragging := false
var drag_from := Vector2.ZERO   # screen
var drag_to := Vector2.ZERO
var end_dialog: Control
var win_dialog: Control   # wave WIN_WAVE cleared: keep going or stop
var result_sent := false  # the run's win/loss went to GameInfo (a won run that goes on is not also a loss)
var wave_banner_t := 0.0  # "WAVE n CLEARED" banner
var kind_buttons: Array = []
var shop_buttons := {}
var shop_box: VBoxContainer
var bar_box: HBoxContainer
var pause_btn: Button
var anim_t := 0.0
var hint_t := 0.0
var shown_hit := 0.0   # red flash when hurt
# ---- look (visual only) ----
var sky: ColorRect
var sky_mat: ShaderMaterial
var far_layers: Array = []     # [Control far, Control mid]
var island_nodes: Array = []   # [player, slot 0..4]
var island_alpha: Array = []
var parts: Array = []          # {p, v, life, max, col, sz, g}: sparks / embers / chips (screen px)
var coin_fly: Array = []       # {p, t, from}: coins flying to the counter
var shake := 0.0
var shown_hp := SkyEngine.MAX_HP   # lags behind engine.hp (the white "damage" part of the bar)
var coin_bump := 0.0
var last_coins := 0
var unlocked_seen := 1
var unlock_t := 0.0
var unlock_kind := 0
var reduced := false
var _save_t := 0.0
var intro_wave := 0       # the wave whose "WAVE n / 10" banner was shown
var wave_intro_t := 0.0   # that banner's time left
var pip_bump := 0.0       # the objective pip that just filled pops
var _hud_sb: StyleBoxFlat
var _bar_sb: StyleBoxFlat
static var _disc: Texture2D = null
static var _glow: Texture2D = null

func _ready() -> void:
	preload("res://scripts/games/sky_archers/sky_archers_i18n.gd").install(self)
	Orientation.lock_landscape()
	engine = SkyEngine.new()
	voodoo_on = Voodoo != null and Voodoo.is_on()
	engine.rng.randomize()
	reduced = Fx.reduced()
	_build_ui()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	resized.connect(_layout)
	_build_backdrop()

	pause_btn = Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.position = Vector2(16, 20)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.pressed.connect(_on_pause)
	_style_button(pause_btn, Color("3d8bff"), false)
	add_child(pause_btn)

	# Arrow bar along the bottom.
	bar_box = HBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 10)
	bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bar_box)
	for i in SkyEngine.KINDS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 76)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(_pick_kind.bind(i))
		b.button_down.connect(_press_fx.bind(b))
		bar_box.add_child(b)
		kind_buttons.append(b)

	# Shop down the left side.
	shop_box = VBoxContainer.new()
	shop_box.add_theme_constant_override("separation", 10)
	add_child(shop_box)
	for item in ["shield", "triple", "helmet"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 84)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_buy.bind(item))
		b.button_down.connect(_press_fx.bind(b))
		_style_button(b, GOLD, false)
		shop_box.add_child(b)
		shop_buttons[item] = b

	end_dialog = UI.build_dialog(tr("YOU FELL"), [
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	win_dialog = UI.build_dialog(tr("SKY HELD!"), [
		{"text": tr("Keep going (endless)"), "action": _keep_going},
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(win_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "cpu", "key": ["easy", "normal", "hard"][i],
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	home = HomeKit.new({
		# Carousel standard since 2026-12-13 (sky_archers_carousel.gd; owner: "sleek, lean, easy to understand").
		# Was the owner's key art with a compact kit menu beside it (2026-12-02):
		# "art": "res://games/sky_archers/landing_bg.jpg", "art_title": [0.1, 0.23], "compact": true, "title": " ",
		# (Before that: "landing": "cinema", "landing_style": MenuStyles -- S7 Cinema.)
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"menu_color": ORANGE,
		"help": HELP,
		"info": info,
		"accent": ORANGE,
		"solo_heading": "Survival",
		"subtitle": "Clear 10 waves of enemy archers. They shoot back in real time.",
		# "logo": _draw_home_logo,  (off: the art carries the title)
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"helps": [{"text": "❤ Heal", "how": "Restores half of your health.", "action": _help_heal}],
		"board": "Best kills",
		"board_note": "Most archers defeated in one run, at any level.",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)
	_layout()
	_refresh_buttons()

## Behind the play layer (show_behind_parent): the sky shader, two far layers, the islands.
func _build_backdrop() -> void:
	sky = ColorRect.new()
	sky.show_behind_parent = true
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sky_mat.shader = sh
	sky.material = sky_mat
	add_child(sky)
	for i in 2:
		var l := FarLayer.new(self, i)
		l.show_behind_parent = true
		add_child(l)
		far_layers.append(l)
	for i in SkyEngine.SLOTS.size() + 1:
		var n := IslandNode.new(self, 140.0 if i == 0 else 110.0, i * 7 + 3)
		n.show_behind_parent = true
		add_child(n)
		island_nodes.append(n)
		island_alpha.append(1.0 if i == 0 else 0.0)
	_apply_sky()

func _apply_sky() -> void:
	if sky_mat == null:
		return
	if voodoo_on:
		sky_mat.set_shader_parameter("top_col", Color("12051a"))
		sky_mat.set_shader_parameter("bot_col", Color("4a0e26"))
		sky_mat.set_shader_parameter("glow_col", Color(0.9, 0.2, 0.35, 0.35))
		sky_mat.set_shader_parameter("cloud_col", Color(0.35, 0.12, 0.3, 1.0))
		sky_mat.set_shader_parameter("moon", 1.0)
	else:
		sky_mat.set_shader_parameter("top_col", Color("071233"))
		sky_mat.set_shader_parameter("bot_col", Color("1a4a96"))
		sky_mat.set_shader_parameter("glow_col", Color(1.0, 0.55, 0.25, 0.22))
		sky_mat.set_shader_parameter("cloud_col", Color(0.45, 0.6, 0.9, 1.0))
		sky_mat.set_shader_parameter("moon", 0.0)
	sky_mat.set_shader_parameter("motion", 0.0 if reduced else 1.0)
	for l in far_layers:
		l.queue_redraw()
	for n in island_nodes:
		n.queue_redraw()

func _layout() -> void:
	if bar_box == null:
		return
	bar_box.position = Vector2(0, size.y - BAR_H + 10)
	bar_box.size = Vector2(size.x, 76)
	shop_box.position = Vector2(12, TOP_H + 16)
	sky.position = Vector2.ZERO
	sky.size = size
	sky_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	for l in far_layers:
		l.size = size + Vector2(120, 0)
		l.queue_redraw()
	_place_islands()

func _place_islands() -> void:
	var s := _s()
	for i in island_nodes.size():
		var n: Control = island_nodes[i]
		var p: Vector2 = SkyEngine.PLAYER_FEET if i == 0 else SkyEngine.SLOTS[i - 1]
		n.position = _w2s(p) + _shake_off()
		n.scale = Vector2(s, s)

# ---------- flow ----------

func _new_game(l: int) -> void:
	level = l
	_restart()

func _restart() -> void:
	engine.reset(level)
	SaveUtil.delete(SAVE_PATH)
	_begin()

func _begin() -> void:
	started = true
	kind = 0
	dragging = false
	hint_t = 0.0
	wave_banner_t = 0.0
	result_sent = false
	end_dialog.visible = false
	win_dialog.visible = false
	parts.clear()
	coin_fly.clear()
	shown_hp = engine.hp
	last_coins = engine.coins
	unlocked_seen = _unlocked_count()
	unlock_t = 0.0
	intro_wave = 0
	wave_intro_t = 0.0
	_refresh_buttons()

func _unlocked_count() -> int:
	var n := 0
	for i in SkyEngine.KINDS.size():
		if engine.is_unlocked(i):
			n = i + 1
	return n

## tools/contact_sheet.gd: a Normal run a few seconds in (archers up, arrows flying) for the pause shot.
func review_play() -> void:
	for m in home._solo:
		if str(m.get("key", "")) == "normal":
			home.start_mode(m)
	engine.kills = 6
	engine.coins = 420
	engine.shield = 2
	for i in 150:
		if i % 25 == 0:
			engine.fire_player(Vector2(-120, 60 + i * 0.2), 1)
		engine.step(1.0 / 30.0)
		engine.events.clear()
	hint_t = 40.0

func _help_heal() -> bool:
	return started and engine.heal(0.5)

func _game_over() -> void:
	started = false
	dragging = false
	SaveUtil.delete(SAVE_PATH)
	if info:
		if not result_sent:
			info.result("loss")
		info.high("Best kills", engine.kills)
		info.add("Archers defeated", engine.kills)
		info.add("Headshots", engine.headshots)
	var msg := tr("Archers defeated: %d") % engine.kills + "\n" + tr("Headshots: %d") % engine.headshots
	if info:
		msg += "\n" + info.summary(["Best kills"])
	var head := tr("You fell on wave %d of %d.") % [engine.wave(), SkyEngine.WIN_WAVE] if not engine.endless \
		else tr("You fell! Waves cleared: %d") % engine.cleared()
	end_dialog.get_meta("message_label").text = head + "\n" + msg
	end_dialog.visible = true
	_pop_in(end_dialog)
	_sfx("lose")

## Wave WIN_WAVE cleared: the run is won.
func _won() -> void:
	dragging = false
	result_sent = true
	SaveUtil.delete(SAVE_PATH)
	if info:
		info.result("win")
	var msg := tr("You held the sky: %d waves cleared!") % SkyEngine.WIN_WAVE + "\n" \
		+ tr("Archers defeated: %d") % engine.kills + "\n" + tr("Headshots: %d") % engine.headshots \
		+ "\n" + tr("Keep going for a bigger record, or start again.")
	win_dialog.get_meta("message_label").text = msg
	win_dialog.visible = true
	_pop_in(win_dialog)
	_sfx("win")
	_confetti(Vector2(size.x * 0.5, size.y * 0.3), 60)

func _keep_going() -> void:
	win_dialog.visible = false
	engine.continue_endless()

func _pick_kind(i: int) -> void:
	if started and engine.is_unlocked(i):
		kind = i
		_refresh_buttons()

func _buy(item: String) -> void:
	if started and engine.buy(item):
		_sfx("tap")
		var b: Button = shop_buttons[item]
		_burst(b.global_position - global_position + b.size * 0.5, GOLD, 14, 260.0)
		last_coins = engine.coins
		_refresh_buttons()

# ---------- save / resume ----------

## The run is kept while it can go on (not over, not on the win screen). Arrows in flight and the
## archers on the islands are not kept (engine.from_dict starts a short calm instead).
func _save_game() -> void:
	if not started or engine.over or engine.won:
		return
	SaveUtil.write(SAVE_PATH, {"level": level, "engine": engine.to_dict()})

func _saved_wave() -> int:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return 0
	return 1 + int(d.get("engine", {}).get("kills", 0)) / SkyEngine.WAVE_SIZE

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	return tr(LEVELS[clampi(int(d.get("level", 1)), 0, 2)]) + " · " + tr("Wave %d") % _saved_wave()

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_dict(d.get("engine", {})):
		_new_game(1)
		return
	level = clampi(int(d.get("level", 1)), 0, 2)
	_begin()

# ---------- buttons ----------

func _refresh_buttons() -> void:
	for i in kind_buttons.size():
		var b: Button = kind_buttons[i]
		var open: bool = engine.is_unlocked(i)
		b.disabled = not open
		if open:
			b.text = "%s %s" % [KIND_ICON[i], tr(KIND_NAME[i])]
		else:
			b.text = "🔒 %d" % SkyEngine.UNLOCK_KILLS[i]
		var picked := i == kind and open
		if not b.has_meta("picked") or bool(b.get_meta("picked")) != picked:
			b.set_meta("picked", picked)
			_style_button(b, KIND_COL[i], picked)
	var names := {"shield": "🛡 %s", "triple": "➳➳➳ %s", "helmet": "⛑ %s"}
	var tr_names := {"shield": tr("Shield"), "triple": tr("Triple"), "helmet": tr("Helmet")}
	for item in shop_buttons:
		var b: Button = shop_buttons[item]
		var extra := ""
		if item == "shield" and engine.shield > 0:
			extra = " x%d" % engine.shield
		elif item == "triple" and engine.triple > 0:
			extra = " x%d" % engine.triple
		elif item == "helmet" and engine.helmet:
			extra = " ✓"
		b.text = (names[item] % tr_names[item]) + extra + "\n🪙 %d" % int(SkyEngine.PRICES[item])
		b.disabled = engine.coins < int(SkyEngine.PRICES[item]) or (item == "helmet" and engine.helmet)

## Rounded neon button: dark glass, coloured rim; `on` = filled glow (the picked arrow).
func _style_button(b: Button, col: Color, on: bool) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(18)
		sb.set_border_width_all(3)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.bg_color = Color(col, 0.32) if on else Color(0.03, 0.06, 0.16, 0.78)
		sb.border_color = col if on else Color(col, 0.55)
		if on:
			sb.shadow_color = Color(col, 0.55)
			sb.shadow_size = 12
		match st:
			"hover":
				sb.bg_color = sb.bg_color.lightened(0.08)
			"pressed":
				sb.bg_color = Color(col, 0.45)
			"disabled":
				sb.bg_color = Color(0.02, 0.03, 0.08, 0.6)
				sb.border_color = Color(1, 1, 1, 0.15)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	b.add_theme_constant_override("outline_size", 4)

## Press feedback: a quick squash and spring back.
func _press_fx(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.92, 0.92), 0.06)
	tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _pop_in(c: Control) -> void:
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.25)

# ---------- loop ----------

var _btn_t := 0.0

func _process(delta: float) -> void:
	anim_t += delta
	_step_fx(minf(delta, 0.05))
	if not started:
		queue_redraw()
		return
	delta = minf(delta, 0.05)
	hint_t += delta
	wave_banner_t = maxf(0.0, wave_banner_t - delta)
	shown_hit = maxf(0.0, shown_hit - delta)
	engine.step(delta)
	for e in engine.enemies:
		# reload jumped back up = it just fired: recoil (visual keys, the engine ignores them)
		if e.has("rl") and e.reload > float(e.rl) + 0.5:
			e["kick"] = 0.25
		e["rl"] = e.reload
		if e.has("kick"):
			e.kick = maxf(0.0, float(e.kick) - delta)
	for ev in engine.events:
		match ev:
			"shoot":
				SoundLib.play(self, "sword/swing_dagger", -8.0)
			"hit", "head":
				SoundLib.play(self, "impact/soft_heavy", -2.0)
			"kill":
				SoundLib.play(self, "impact/punch_heavy")
				pip_bump = 0.4
			"blast":
				SoundLib.play(self, "scifi/explosion_crunch", -4.0)
				shake = maxf(shake, 0.3)
			"hurt":
				shown_hit = 0.35
				shake = maxf(shake, 0.25)
				SoundLib.play(self, "impact/punch_medium")
				if Settings_vibrate():
					Input.vibrate_handheld(40)
			"shield":
				SoundLib.play(self, "scifi/force_field", -6.0)
				_burst(_w2s(SkyEngine.PLAYER_FEET + Vector2(0, -56)), Color(0.4, 1, 0.7), 16, 320.0)
			"wave_clear":
				wave_banner_t = SkyEngine.WAVE_BREAK
				_sfx("win")
				_confetti(Vector2(size.x * 0.5, size.y * 0.36), 36)
			"won":
				_won()
	engine.events.clear()
	# A new wave starts (also the first): say which one and what it takes (owner 2026-12-13: "its unclear
	# what you have to do... just kill them nonstop til u die?").
	if engine.break_t <= 0.0 and engine.wave() != intro_wave and not engine.won:
		intro_wave = engine.wave()
		wave_intro_t = 2.4
	wave_intro_t = maxf(0.0, wave_intro_t - delta)
	pip_bump = maxf(0.0, pip_bump - delta)
	_watch_world(delta)
	_btn_t += delta
	if _btn_t > 0.25:
		_btn_t = 0.0
		_refresh_buttons()
	_save_t += delta
	if _save_t > 15.0:
		_save_t = 0.0
		_save_game()
	if engine.over:
		_game_over()
	queue_redraw()

func Settings_vibrate() -> bool:
	var s = get_node_or_null("/root/Settings")
	return s != null and s.get("vibration") == true

## Effects that read the engine's state after a step: impacts, popups, coins, unlocks, island fades.
func _watch_world(delta: float) -> void:
	for a in engine.arrows:
		if not a.has("trail"):
			a["trail"] = PackedVector2Array()
		var tr_pts: PackedVector2Array = a.trail
		if a.stuck < 0.0:
			tr_pts.append(a.pos)
			if tr_pts.size() > 7:
				tr_pts.remove_at(0)
			a.trail = tr_pts
			if a.kind == "fire" and not reduced and randf() < 0.6:
				_spark(_w2s(a.pos), Color(1.0, randf_range(0.4, 0.75), 0.15), Vector2(randf_range(-40, 40), randf_range(-80, -10)), 0.45, 4.0, -200.0)
			elif a.kind == "ice" and not reduced and randf() < 0.35:
				_spark(_w2s(a.pos), Color(0.7, 0.95, 1.0), Vector2(randf_range(-30, 30), randf_range(-30, 30)), 0.5, 3.0, 0.0)
		elif not a.has("fx"):
			a["fx"] = true
			a.trail = PackedVector2Array()
			var col: Color = Color("9cffb0") if a.owner == 1 else KIND_COL[maxi(0, SkyEngine.KINDS.find(a.kind))]
			_burst(_w2s(a.pos), col, 8, 220.0)
	for p in engine.popups:
		if p.has("seen"):
			continue
		p["seen"] = true
		var at: Vector2 = _w2s(p.pos + Vector2(0, 40))
		if p.head:
			_burst(at, GOLD, 22, 420.0)
			_ring(at, GOLD)
		elif p.text == "BLOCK":
			pass
		elif p.pos.x > SkyEngine.PLAYER_FEET.x + 100.0:
			_burst(at, Color.WHITE, 10, 260.0)
	for e in engine.enemies:
		if e.hp <= 0 and not e.has("fx_dead"):
			e["fx_dead"] = true
			var c: Vector2 = _w2s(e.pos + Vector2(0, -60))
			_burst(c, BONE if voodoo_on else GREEN, 26, 380.0)
			_ring(c, BONE if voodoo_on else GREEN)
			if not reduced:
				for k in 3:
					coin_fly.append({"p": c + Vector2(randf_range(-20, 20), randf_range(-20, 20)), "t": -0.08 * k, "from": c})
	if engine.coins > last_coins:
		coin_bump = 0.35
	last_coins = engine.coins
	var un := _unlocked_count()
	if un > unlocked_seen:
		unlock_kind = un - 1
		unlock_t = 2.4
		_sfx("win")
		var b: Button = kind_buttons[unlock_kind]
		_press_fx(b)
		_burst(b.global_position - global_position + b.size * 0.5, KIND_COL[unlock_kind], 24, 360.0)
	unlocked_seen = un
	unlock_t = maxf(0.0, unlock_t - delta)
	# islands fade in with their archer, out after it leaves (hitboxes never move)
	var used := {}
	for e in engine.enemies:
		used[int(e.slot)] = true
	for i in range(1, island_nodes.size()):
		var want := 1.0 if used.has(i - 1) else 0.0
		island_alpha[i] = move_toward(island_alpha[i], want, delta * (5.0 if want > 0.5 else 2.0))
		var n: Control = island_nodes[i]
		n.modulate.a = island_alpha[i]
		n.visible = island_alpha[i] > 0.01

## Particles, coins, shake, the lagging health bar. Runs every frame (also on the Landing).
func _step_fx(dt: float) -> void:
	shake = maxf(0.0, shake - dt)
	coin_bump = maxf(0.0, coin_bump - dt)
	if engine != null:
		shown_hp = move_toward(shown_hp, engine.hp, dt * (60.0 if shown_hp > engine.hp else 400.0))
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		p.life -= dt
		if p.life <= 0.0:
			parts.remove_at(i)
			continue
		p.v.y += float(p.g) * dt
		p.v *= 1.0 - 1.8 * dt
		p.p += p.v * dt
	var target := Vector2(size.x - 120.0, 54.0)
	for i in range(coin_fly.size() - 1, -1, -1):
		var c: Dictionary = coin_fly[i]
		c.t += dt * 1.6
		if c.t >= 1.0:
			coin_fly.remove_at(i)
			coin_bump = 0.35
			continue
		var k := clampf(c.t, 0.0, 1.0)
		var mid: Vector2 = c.from.lerp(target, 0.5) + Vector2(0, -160)
		var q1: Vector2 = c.from.lerp(mid, k)
		var q2 := mid.lerp(target, k)
		c.p = q1.lerp(q2, k * k)
	if started or not parts.is_empty():
		_place_islands()

func _shake_off() -> Vector2:
	if shake <= 0.0 or reduced:
		return Vector2.ZERO
	var a := shake * 26.0
	return Vector2(sin(anim_t * 71.0) * a, cos(anim_t * 53.0) * a * 0.7)

# ---------- particles (all drawn as cheap rects) ----------

func _spark(p: Vector2, col: Color, v: Vector2, life: float, sz: float, g: float) -> void:
	if parts.size() >= (60 if reduced else MAX_PARTS):
		return
	parts.append({"p": p, "v": v, "life": life, "max": life, "col": col, "sz": sz, "g": g})

func _burst(at: Vector2, col: Color, n: int, speed: float) -> void:
	if reduced:
		n = maxi(3, n / 3)
	for i in n:
		var a := randf() * TAU
		var sp := speed * randf_range(0.35, 1.0)
		_spark(at, col.lerp(Color.WHITE, randf() * 0.4), Vector2(cos(a), sin(a)) * sp, randf_range(0.3, 0.7), randf_range(3.0, 6.0), 520.0)

func _confetti(at: Vector2, n: int) -> void:
	if reduced:
		return
	var cols := [GOLD, ORANGE, GREEN, Color("3d8bff"), Color("ff4a6a")]
	for i in n:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		_spark(at + Vector2(randf_range(-160, 160), 0), cols[i % cols.size()], Vector2(cos(a), sin(a)) * randf_range(200, 520), randf_range(0.9, 1.6), randf_range(5.0, 8.0), 600.0)

## A thin expanding ring: eight short dashes fanning out (no arc draw).
func _ring(at: Vector2, col: Color) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		_spark(at, col, Vector2(cos(a), sin(a)) * 420.0, 0.28, 5.0, 0.0)

# ---------- input (mouse only: phones also send emulated mouse for touches) ----------

func _s() -> float:
	return minf(size.x / SkyEngine.W, (size.y - TOP_H - BAR_H) / SkyEngine.H)

func _origin() -> Vector2:
	return Vector2((size.x - SkyEngine.W * _s()) * 0.5, TOP_H + (size.y - TOP_H - BAR_H - SkyEngine.H * _s()) * 0.5)

func _pull() -> Vector2:
	return (drag_from - drag_to) / _s()

func _on_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if engine.can_draw():
				dragging = true
				drag_from = event.position
				drag_to = event.position
		elif dragging:
			dragging = false
			if engine.fire_player(_pull(), kind):
				_release_fx()
	elif event is InputEventMouseMotion and dragging:
		drag_to = event.position

## The bow lets go: a puff along the shot and a tiny kick of the screen.
func _release_fx() -> void:
	var m: Vector2 = _w2s(engine.muzzle())
	var d := _pull().normalized()
	for i in 8:
		_spark(m, Color(1, 0.95, 0.8), (d.rotated(randf_range(-0.5, 0.5))) * randf_range(120, 300), 0.25, 3.0, 0.0)
	shake = maxf(shake, 0.06)

# ---------- drawing ----------

func _w2s(p: Vector2) -> Vector2:
	return _origin() + p * _s()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if voodoo_on:
		_draw_bats(w, h)
	draw_set_transform(_origin() + _shake_off(), 0.0, Vector2(_s(), _s()))
	_draw_world()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_parts()
	if shown_hit > 0.0:
		_draw_hurt_frame(w, h, shown_hit / 0.35)
	_draw_hud(w)
	if not started:
		return
	var f := ThemeDB.fallback_font
	if engine.kills == 0 and hint_t < 9.0 and not dragging:
		_draw_hint_finger()
		_text(f, Vector2(0, h - BAR_H - 18), tr("Drag back to aim, let go to fire"), w, 28, Color(1, 1, 1, 0.9))
	# What am I doing? (owner 2026-12-09: the objective was unclear)
	# (owner 2026-12-11: still unclear) The goal is now 10 waves of 5 archers.
	# Was: "defeat the enemy archers before they empty your ❤ health." / "It never ends: more
	# archers come each wave. How long can you last?"
	# (2026-12-13) the objective now lives in the strip under the HUD and the wave banners; this card
	# follows the first banner. Was: "🎯 GOAL: clear %d waves. Defeat %d archers to clear a wave."
	if engine.kills < 3 and hint_t > 2.4 and hint_t < 30.0:
		var a := clampf(minf((hint_t - 2.4) / 0.5, (30.0 - hint_t) / 0.8), 0.0, 1.0)
		var goal1 := tr("🏆 WIN: clear %d waves of %d archers.") % [SkyEngine.WIN_WAVE, SkyEngine.WAVE_SIZE]
		var goal2 := tr("Each cleared wave gives coins and health back. Don't let your ❤ run out!")
		var top_y := 200.0
		var card := Rect2(w * 0.16, top_y - 34.0, w * 0.68, 80.0)
		_panel(card, Color(0.02, 0.05, 0.14, 0.72 * a), Color(GOLD, 0.6 * a))
		_text(f, Vector2(0, top_y), goal1, w, 24, Color(GOLD, a))
		_text(f, Vector2(0, top_y + 30.0), goal2, w, 20, Color(1, 1, 1, 0.85 * a))
	if wave_banner_t > 0.0:
		_draw_wave_banner(w, h, f)
	elif wave_intro_t > 0.0:
		_draw_wave_intro(w, h, f)
	if unlock_t > 0.0:
		var ua := clampf(minf(unlock_t / 0.4, (2.4 - unlock_t) / 0.2), 0.0, 1.0)
		var uy := h - BAR_H - 22.0 + (1.0 - ua) * 20.0   # just above the arrow bar, where the new arrow is
		_panel(Rect2(w * 0.5 - minf(w * 0.4, 440.0) * 0.5, uy - 34, minf(w * 0.4, 440.0), 48), Color(0.02, 0.05, 0.14, 0.8 * ua), Color(KIND_COL[unlock_kind], ua))
		_text(f, Vector2(0, uy), tr("New arrow: %s") % (KIND_ICON[unlock_kind] + " " + tr(KIND_NAME[unlock_kind])), w, 26, Color(KIND_COL[unlock_kind].lightened(0.3), ua))

func _draw_wave_banner(w: float, h: float, f: Font) -> void:
	var life := SkyEngine.WAVE_BREAK - wave_banner_t
	var a := clampf(wave_banner_t / 0.6, 0.0, 1.0)
	var slide := 1.0 - pow(1.0 - clampf(life / 0.35, 0.0, 1.0), 3.0)
	var by := h * 0.36
	var bw := w * slide
	var x0 := (w - bw) * 0.5
	_panel(Rect2(x0, by - 62.0, bw, 116.0), Color(0.02, 0.04, 0.12, 0.68 * a), Color(GOLD, 0.7 * a), 0)
	var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - life / 0.25)
	_text(f, Vector2(0, by), tr("WAVE %d CLEARED!") % engine.cleared(), w, int(52 * pop), Color(1.0, 0.85, 0.3, a))
	var sub := tr("+%d coins  ·  +%d health") % [SkyEngine.WAVE_BONUS * engine.cleared(), int(SkyEngine.WAVE_HEAL)]
	if engine.cleared() < SkyEngine.WIN_WAVE or engine.endless:
		sub += "  ·  " + tr("Wave %d next") % engine.wave()
	_text(f, Vector2(0, by + 40.0), sub, w, 24, Color(1, 1, 1, 0.9 * a))

## "WAVE 4 / 10 · Defeat 5 archers" as each wave starts; "FINAL WAVE!" for the last one.
func _draw_wave_intro(w: float, h: float, f: Font) -> void:
	var life := 2.4 - wave_intro_t
	var a := clampf(minf(life / 0.25, wave_intro_t / 0.5), 0.0, 1.0)
	var by := h * 0.52   # open sky between the high islands and the low ones
	var cw := minf(w * 0.5, 620.0)
	_panel(Rect2((w - cw) * 0.5, by - 52.0, cw, 98.0), Color(0.02, 0.04, 0.12, 0.66 * a), Color(ORANGE, 0.7 * a), 18)
	var head := tr("Wave %d") % engine.wave() if engine.endless else tr("Wave %d / %d") % [engine.wave(), SkyEngine.WIN_WAVE]
	if not engine.endless and engine.wave() == SkyEngine.WIN_WAVE:
		head = tr("FINAL WAVE!")
	var pop := 1.0 + 0.2 * maxf(0.0, 1.0 - life / 0.2)
	_text(f, Vector2(0, by), head.to_upper(), w, int(44 * pop), Color(1.0, 0.75, 0.35, a))
	var sub := tr("Defeat %d archers") % SkyEngine.WAVE_SIZE
	if engine.wave() == 1 and not engine.endless:
		sub += "  ·  " + tr("clear %d waves to win") % SkyEngine.WIN_WAVE
	_text(f, Vector2(0, by + 32.0), sub, w, 22, Color(1, 1, 1, 0.9 * a))

## Centred outlined text across width w.
func _text(f: Font, at: Vector2, s: String, w: float, fs: int, col: Color) -> void:
	draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 6, Color(0, 0, 0, 0.75 * col.a))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)

func _panel(r: Rect2, bg: Color, rim: Color, radius: int = 16) -> void:
	if _hud_sb == null:
		_hud_sb = StyleBoxFlat.new()
		_hud_sb.set_border_width_all(2)
	_hud_sb.bg_color = bg
	_hud_sb.border_color = rim
	_hud_sb.set_corner_radius_all(radius)
	draw_style_box(_hud_sb, r)

## A finger showing the drag: from the archer, back and down, then the shot (first seconds only).
func _draw_hint_finger() -> void:
	var k := fmod(hint_t, 2.2) / 1.6
	if k > 1.0:
		return
	var start := _w2s(SkyEngine.PLAYER_FEET + Vector2(60, -90))
	var e := 1.0 - pow(1.0 - k, 2.0)
	var p := start + Vector2(-110, 70) * e
	draw_dashed_line(start, p, Color(1, 1, 1, 0.5), 3.0, 10.0)
	draw_texture_rect(_disc_tex(), Rect2(p - Vector2(18, 18), Vector2(36, 36)), false, Color(1, 1, 1, 0.75))
	draw_texture_rect(_disc_tex(), Rect2(p - Vector2(10, 10), Vector2(20, 20)), false, Color(ORANGE, 0.9))

func _draw_hurt_frame(w: float, h: float, k: float) -> void:
	var n := 6
	var band := minf(w, h) * 0.12
	for i in n:
		var a := Color(1, 0.08, 0.08, 0.32 * k * (1.0 - float(i) / n))
		var d := band * i / n
		var t := band / n + 1.0
		draw_rect(Rect2(0, d, w, t), a)
		draw_rect(Rect2(0, h - d - t, w, t), a)
		draw_rect(Rect2(d, 0, t, h), a)
		draw_rect(Rect2(w - d - t, 0, t, h), a)

func _draw_bats(w: float, h: float) -> void:
	# A few bats flapping across (one batched multiline); the moon is in the sky shader.
	var bats := PackedVector2Array()
	for i in 6:
		var bx := fposmod(anim_t * (60.0 + i * 17.0) + i * 233.0, w + 200.0) - 100.0
		var by := h * (0.12 + 0.07 * i) + sin(anim_t * 2.0 + i) * 20.0
		var fl := sin(anim_t * 14.0 + i) * 10.0
		for sd in [-1.0, 1.0]:
			bats.append(Vector2(bx, by))
			bats.append(Vector2(bx + sd * 12.0, by - 4.0 + fl))
			bats.append(Vector2(bx + sd * 12.0, by - 4.0 + fl))
			bats.append(Vector2(bx + sd * 22.0, by + fl * 0.5))
	draw_multiline(bats, Color(0.05, 0.0, 0.05), 3.0)

func _draw_parts() -> void:
	for p in parts:
		var k: float = p.life / p.max
		var c: Color = p.col
		c.a = k
		var sz: float = p.sz * (0.5 + 0.5 * k)
		draw_rect(Rect2(p.p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)
	for c in coin_fly:
		if c.t < 0.0:
			continue
		var cp: Vector2 = c.p
		draw_texture_rect(_disc_tex(), Rect2(cp - Vector2(11, 11), Vector2(22, 22)), false, Color("b8860b"))
		draw_texture_rect(_disc_tex(), Rect2(cp - Vector2(8, 8), Vector2(16, 16)), false, GOLD)

func _draw_world() -> void:
	# enemies
	for e in engine.enemies:
		var dying: bool = e.hp <= 0
		var col := BONE if voodoo_on else GREEN
		if e.frozen > 0.0:
			col = Color("9fe8ff")
		if e.flash > 0.0:
			col = Color("ffffff")
		var fade := 1.0
		var tip := 0.0
		if dying:
			var k := clampf(e.dying / 0.6, 0.0, 1.0)
			fade = k
			tip = (1.0 - k) * 1.35   # topples backwards
		var slot: int = int(e.slot) + 1
		if slot < island_alpha.size():
			fade *= island_alpha[slot]
		col.a = fade
		var dir := Vector2(-1.0, -0.25).normalized()
		var kick := float(e.get("kick", 0.0)) / 0.25
		if tip > 0.0:
			draw_set_transform(_origin() + _shake_off() + e.pos * _s(), tip, Vector2(_s(), _s()))
			_stickman(Vector2.ZERO, col, dir, 0.0, true, 0.0, float(e.slot))
			draw_set_transform(_origin() + _shake_off(), 0.0, Vector2(_s(), _s()))
		else:
			_stickman(e.pos, col, dir, e.windup, true, kick, float(e.slot))
		if e.frozen > 0.0:
			_ice_bits(e.pos)
		if not dying:
			var bw := 70.0
			var fr := float(e.hp) / float(e.maxhp)
			var hb := Rect2(e.pos.x - bw * 0.5, e.pos.y + 20, bw, 9)
			draw_rect(hb.grow(2), Color(0, 0, 0, 0.6 * fade))
			draw_rect(Rect2(hb.position, Vector2(bw * fr, 9)), Color("77ff66", fade) if fr > 0.5 else Color("ffcc33", fade) if fr > 0.25 else Color("ff4a4a", fade))
			draw_rect(Rect2(hb.position, Vector2(bw * fr, 3)), Color(1, 1, 1, 0.35 * fade))
	# player
	var pdir := Vector2(1.0, -0.35).normalized()
	var wind := 0.0
	if dragging:
		pdir = _pull().normalized()
		wind = clampf(_pull().length() / SkyEngine.PULL_MAX, 0.0, 1.0)
	_stickman(SkyEngine.PLAYER_FEET, ORANGE, pdir, wind, false, 0.0, 0.0)
	if engine.shield > 0:
		var c := SkyEngine.PLAYER_FEET + Vector2(0, -56)
		var r := 72.0 + sin(anim_t * 4.0) * 3.0
		draw_texture_rect(_glow_tex(), Rect2(c - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), false, Color(0.3, 1, 0.6, 0.18))
		draw_arc(c, r, 0.0, TAU, 40, Color(0.4, 1, 0.7, 0.75), 4.0)
	if engine.helmet:
		var hc := SkyEngine.PLAYER_FEET + Vector2(0, -112)
		draw_rect(Rect2(hc.x - 19, hc.y - 6, 38, 9), Color("9aa4b4"))
		draw_rect(Rect2(hc.x - 19, hc.y - 6, 38, 3), Color("dfe6f0"))
	# aim guide: shrinking dots in the arrow's colour; power ring by the archer
	if dragging and _pull().length() >= SkyEngine.PULL_MIN:
		var pts: PackedVector2Array = engine.preview(_pull())
		var kc: Color = KIND_COL[kind]
		for i in pts.size():
			var a := 1.0 - float(i) / pts.size()
			var sz := 9.0 * (0.45 + 0.55 * a)
			draw_rect(Rect2(pts[i] - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(kc.lerp(Color.WHITE, 0.5), 0.85 * a))
		var pw := clampf(_pull().length() / SkyEngine.PULL_MAX, 0.0, 1.0)
		var m: Vector2 = engine.muzzle()
		draw_arc(m, 64.0, -PI * 0.5, -PI * 0.5 + TAU * pw, 32, Color(kc, 0.85), 5.0)
	# arrows: neon trail, shaft, head, fletching
	for a in engine.arrows:
		var d: Vector2 = a.vel.normalized()
		var col2 := Color("f2d08a") if a.owner == 0 else (Color("c070ff") if voodoo_on else Color("9cffb0"))
		match a.kind:
			"fire":
				col2 = Color("ff7a2a")
			"ice":
				col2 = Color("9fe8ff")
			"blast":
				col2 = Color("ff4a6a")
		var alpha := 1.0 if a.stuck < 0.0 else clampf(1.0 - a.stuck / 1.4, 0.0, 1.0)
		col2.a = alpha
		var trail: PackedVector2Array = a.get("trail", PackedVector2Array())
		for i in range(1, trail.size()):
			var k := float(i) / trail.size()
			draw_line(trail[i - 1], trail[i], Color(col2, 0.45 * k * alpha), 2.0 + 6.0 * k)
		if a.kind != "normal" and a.stuck < 0.0:
			draw_texture_rect(_glow_tex(), Rect2(a.pos - Vector2(26, 26), Vector2(52, 52)), false, Color(col2, 0.55))
		var shaft := Color("8a6a3a", alpha) if a.kind == "normal" else col2
		draw_line(a.pos - d * 34.0, a.pos, shaft, 4.0)
		draw_line(a.pos, a.pos - d * 11.0 + d.orthogonal() * 6.0, col2, 3.5)
		draw_line(a.pos, a.pos - d * 11.0 - d.orthogonal() * 6.0, col2, 3.5)
		var tail: Vector2 = a.pos - d * 34.0
		draw_line(tail, tail - d * 8.0 + d.orthogonal() * 5.0, Color(1, 1, 1, 0.7 * alpha), 2.0)
		draw_line(tail, tail - d * 8.0 - d.orthogonal() * 5.0, Color(1, 1, 1, 0.7 * alpha), 2.0)
	for b in engine.bursts:
		var k: float = b.t / 0.4
		var r: float = b.r * (0.4 + 0.6 * k)
		draw_texture_rect(_glow_tex(), Rect2(b.pos - Vector2(r, r) * 1.3, Vector2(r, r) * 2.6), false, Color(1, 0.55, 0.25, 0.7 * (1.0 - k)))
		draw_arc(b.pos, r, 0.0, TAU, 28, Color(1, 0.6, 0.3, 1.0 - k), 8.0 * (1.0 - k) + 2.0)
		if not b.has("fx"):
			b["fx"] = true
			_burst(_w2s(b.pos), Color(1, 0.55, 0.2), 30, 520.0)
	var f := ThemeDB.fallback_font
	for p in engine.popups:
		var a2: float = 1.0 - p.t / 0.9
		var txt: String = tr(p.text) if p.text.begins_with("H") or p.text == "BLOCK" else p.text
		var c := GOLD if p.head else Color(1, 1, 1)
		c.a = a2
		var fs := 30
		if p.head:
			fs = int(30 + 14 * maxf(0.0, 1.0 - p.t / 0.15))
		var at: Vector2 = p.pos + Vector2(-90, -p.t * 50.0)
		draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_CENTER, 180, fs, 6, Color(0, 0, 0, 0.7 * a2))
		draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_CENTER, 180, fs, c)

func _ice_bits(feet: Vector2) -> void:
	var lines := PackedVector2Array()
	for i in 5:
		var p := feet + Vector2(-18 + i * 9, -20 - (i % 3) * 30)
		lines.append(p + Vector2(-5, 0))
		lines.append(p + Vector2(5, 0))
		lines.append(p + Vector2(0, -5))
		lines.append(p + Vector2(0, 5))
	draw_multiline(lines, Color(0.85, 0.97, 1.0, 0.85), 2.0)

## One neon stick figure, feet at `feet`, bow pointing along `dir`; pull 0..1 draws the string back.
## Breathes (phase), kicks back after a shot (kick 0..1). Lines + textures only (cheap).
func _stickman(feet: Vector2, col: Color, dir: Vector2, pull: float, _enemy: bool, kick: float, phase: float) -> void:
	var breathe := sin(anim_t * 2.2 + phase * 1.7) * 1.6
	var back := -dir * kick * 8.0
	var hip := feet + Vector2(0, -46)
	var neck := feet + Vector2(0, -88 + breathe) + back * 0.5
	var head := feet + Vector2(0, -104 + breathe) + back * 0.6
	var halo := Color(col, 0.22 * col.a)
	draw_texture_rect(_glow_tex(), Rect2(feet + Vector2(-70, -150), Vector2(140, 160)), false, halo)
	var glow := Color(col, 0.28 * col.a)
	var legs := [[hip, feet + Vector2(-16, 0)], [hip, feet + Vector2(16, 0)]]
	for l in legs:
		draw_line(l[0], l[1], glow, 13.0)
		draw_line(l[0], l[1], col, 7.0)
	draw_line(hip, neck, glow, 15.0)
	draw_line(hip, neck, col, 9.0)
	if _enemy and voodoo_on:
		# Skeleton: ribs across the spine, a skull for a head.
		for i in 3:
			var y := neck.y + 10.0 + i * 9.0
			draw_line(Vector2(hip.x - 11.0 + i * 2.0, y), Vector2(hip.x + 11.0 - i * 2.0, y), col, 3.0)
		_skull(head, col)
	else:
		draw_texture_rect(_disc_tex(), Rect2(head - Vector2(23, 23), Vector2(46, 46)), false, glow)
		draw_texture_rect(_disc_tex(), Rect2(head - Vector2(16, 16), Vector2(32, 32)), false, col)
		draw_texture_rect(_disc_tex(), Rect2(head + Vector2(-9, -11), Vector2(10, 10)), false, Color(1, 1, 1, 0.35 * col.a))
	var sh := neck + Vector2(0, 10)
	var n := dir.orthogonal()
	var bow_c := sh + dir * 40.0 + back
	var bowc := Color("d9a05a", col.a)
	var prev := Vector2.ZERO
	var tips := []
	for i in 9:
		var t := float(i) / 8.0 * 2.0 - 1.0
		# Grip forward at bow_c, limb tips curving back toward the archer (was the other way
		# round: a backwards bow, owner 2026-12-02).
		var p := bow_c + n * t * 44.0 - dir * (t * t * 16.0)
		if i > 0:
			draw_line(prev, p, bowc, 4.5)
		else:
			tips.append(p)
		prev = p
	tips.append(prev)
	var nock := sh + dir * (24.0 - pull * 26.0) + back  # string rests across the tips, pulls back toward the body
	var sc := Color(1, 1, 1, 0.75 * col.a)
	draw_line(tips[0], nock, sc, 2.0)
	draw_line(tips[1], nock, sc, 2.0)
	draw_line(sh, bow_c, glow, 11.0)
	draw_line(sh, bow_c, col, 6.0)               # bow arm
	draw_line(sh, nock, glow, 11.0)
	draw_line(sh, nock, col, 6.0)                # string arm
	if pull > 0.02:
		draw_line(nock, bow_c + dir * 18.0, Color("f2d08a", col.a), 3.0)

## Skull mode head, from cheap pieces (the shared Voodoo skull costs ~10 polygon / circle calls).
func _skull(c: Vector2, col: Color) -> void:
	var ink := Color(0.08, 0.02, 0.1, col.a)
	draw_texture_rect(_disc_tex(), Rect2(c - Vector2(16, 18), Vector2(32, 30)), false, col)
	draw_rect(Rect2(c.x - 9, c.y + 8, 18, 9), col)
	draw_texture_rect(_disc_tex(), Rect2(c + Vector2(-11, -6), Vector2(9, 10)), false, ink)
	draw_texture_rect(_disc_tex(), Rect2(c + Vector2(2, -6), Vector2(9, 10)), false, ink)
	draw_rect(Rect2(c.x - 1.5, c.y + 5, 3, 4), ink)
	for x in [-5.0, 0.0, 5.0]:
		draw_line(Vector2(c.x + x, c.y + 11), Vector2(c.x + x, c.y + 16), ink, 1.5)

func _draw_hud(w: float) -> void:
	var f := ThemeDB.fallback_font
	_panel(Rect2(100, 10, w - 116, 92), Color(0.02, 0.05, 0.14, 0.62), Color(1, 1, 1, 0.12), 20)
	var x := 124.0
	var bw := minf(w * 0.2, 320.0)
	# health: frame, the lagging white part, the fill (green -> amber -> red; pulses when low)
	var hf: float = engine.hp / SkyEngine.MAX_HP
	var hcol := Color("77d83a") if hf > 0.5 else (Color("ffc23a") if hf > 0.25 else Color("ff4040"))
	if hf <= 0.25 and started:
		hcol = hcol.lerp(Color.WHITE, 0.3 * (0.5 + 0.5 * sin(anim_t * 10.0)))
	_label(f, Vector2(x, 38), "❤ " + tr("HEALTH"), 20)
	_bar(Rect2(x, 48, bw, 18), shown_hp / SkyEngine.MAX_HP, hf, hcol)
	var x2 := x + bw + 34.0
	_label(f, Vector2(x2, 38), "⚡ " + tr("ARM POWER"), 20)
	var ready: bool = engine.arm >= SkyEngine.SHOT_COST
	var af: float = engine.arm / 100.0
	_bar(Rect2(x2, 48, bw, 18), af, af, Color("d933b8") if ready else Color("7a4a7a"))
	var notch: float = SkyEngine.SHOT_COST / 100.0
	var k := notch
	while k < 1.0:
		draw_rect(Rect2(x2 + bw * k - 1, 46, 3, 22), Color(1, 1, 1, 0.75))
		k += notch
	# (was: 💀 kills and 🎯 headshots, big, here; now small under the coins: the wave objective leads)
	var cs := int(32 + 10 * coin_bump / 0.35)
	draw_string_outline(f, Vector2(0, 60), "🪙 %d" % engine.coins, HORIZONTAL_ALIGNMENT_RIGHT, w - 30.0, cs, 6, Color(0, 0, 0, 0.7))
	draw_string(f, Vector2(0, 60), "🪙 %d" % engine.coins, HORIZONTAL_ALIGNMENT_RIGHT, w - 30.0, cs, GOLD)
	draw_string(f, Vector2(0, 88), "💀 %d   🎯 %d" % [engine.kills, engine.headshots], HORIZONTAL_ALIGNMENT_RIGHT, w - 30.0, 20, Color(1, 1, 1, 0.85))
	var mid_l := x2 + bw + 24.0
	var mid_r := w - 180.0
	if mid_r - mid_l >= _objective_width(f) + 16.0:
		_draw_objective(f, (mid_l + mid_r) * 0.5, 57.0)
	else:  # narrow (or big text): its own slim strip under the HUD
		var ow := _objective_width(f) + 36.0
		_panel(Rect2(w * 0.5 - ow * 0.5, 106, ow, 46), Color(0.02, 0.05, 0.14, 0.66), Color(1, 1, 1, 0.12), 16)
		_draw_objective(f, w * 0.5, 129.0)

func _objective_head() -> String:
	var head := tr("Wave %d") % engine.wave() if engine.endless else tr("Wave %d / %d") % [engine.wave(), SkyEngine.WIN_WAVE]
	return head.to_upper()

const OBJ_FS := 26
const PIP_R := 12.0
const STEP_W := 10.0

func _objective_width(f: Font) -> float:
	var tw := f.get_string_size(_objective_head(), HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS).x + 16.0
	tw += SkyEngine.WAVE_SIZE * PIP_R * 2.5
	if not engine.endless:
		tw += 18.0 + SkyEngine.WIN_WAVE * (STEP_W + 3.0) + 30.0
	return tw

## The objective, always in view (owner 2026-12-13: "its unclear what you have to do... just kill them
## nonstop til u die?"): one row centred on (cx, yc): WAVE 3 / 10 · five archer heads that turn gold
## with a tick as you defeat them · a ten-step track to the 🏆 (hidden when endless).
## Was (2026-12-11): small "Wave 3 / 10 · 2 left" text and pips in the HUD's right corner.
func _draw_objective(f: Font, cx: float, yc: float) -> void:
	var x := cx - _objective_width(f) * 0.5
	var head := _objective_head()
	var base := yc + OBJ_FS * 0.36
	draw_string_outline(f, Vector2(x, base), head, HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS, 6, Color(0, 0, 0, 0.75))
	draw_string(f, Vector2(x, base), head, HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS, Color(1.0, 0.75, 0.35))
	x += f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS).x + 16.0
	var done: int = SkyEngine.WAVE_SIZE - engine.wave_left()
	var ink := Color(0.1, 0.06, 0.0)
	for i in SkyEngine.WAVE_SIZE:
		var c := Vector2(x + PIP_R * 1.25 + i * PIP_R * 2.5, yc)
		var r := PIP_R
		if i == done - 1 and pip_bump > 0.0:
			r *= 1.0 + 0.5 * pip_bump / 0.4
		var col := GOLD if i < done else Color(BONE if voodoo_on else GREEN, 0.35)
		draw_texture_rect(_disc_tex(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)
		if i < done:
			draw_line(c + Vector2(-r * 0.45, 0), c + Vector2(-r * 0.1, r * 0.4), ink, 3.0)
			draw_line(c + Vector2(-r * 0.1, r * 0.4), c + Vector2(r * 0.5, -r * 0.4), ink, 3.0)
	x += SkyEngine.WAVE_SIZE * PIP_R * 2.5 + 18.0
	if engine.endless:
		return
	for i in SkyEngine.WIN_WAVE:
		var col2 := GOLD if i < engine.cleared() else (Color(1, 0.75, 0.35, 0.5 + 0.5 * sin(anim_t * 6.0)) if i == engine.cleared() else Color(1, 1, 1, 0.2))
		draw_rect(Rect2(x + i * (STEP_W + 3.0), yc - 8.0, STEP_W, 16), col2)
	draw_string(f, Vector2(x + SkyEngine.WIN_WAVE * (STEP_W + 3.0) + 4.0, yc + 9.0), "🏆", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

func _label(f: Font, at: Vector2, s: String, fs: int) -> void:
	draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.7))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

## A rounded bar: dark frame, `lag` part in white (damage just taken), `fill` in col, a shine on top.
func _bar(r: Rect2, lag: float, fill: float, col: Color) -> void:
	if _bar_sb == null:
		_bar_sb = StyleBoxFlat.new()
		_bar_sb.set_corner_radius_all(9)
	_bar_sb.bg_color = Color(0, 0, 0, 0.55)
	draw_style_box(_bar_sb, r.grow(2))
	if lag > fill:
		draw_rect(Rect2(r.position + Vector2(r.size.x * fill, 0), Vector2(r.size.x * (lag - fill), r.size.y)), Color(1, 1, 1, 0.7))
	if fill > 0.0:
		_bar_sb.bg_color = col
		draw_style_box(_bar_sb, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * fill), r.size.y)))
		draw_rect(Rect2(r.position + Vector2(6, 3), Vector2(maxf(0.0, r.size.x * fill - 12.0), 4)), Color(1, 1, 1, 0.3))

func _draw_home_logo(c: Control) -> void:
	HomeKit.glow_text(c, c.size / 2.0, "🏹", int(c.size.y * 0.6), ORANGE)

static func _disc_tex() -> Texture2D:
	if _disc == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x + 0.5 - 32.0, y + 0.5 - 32.0).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(31.5 - d, 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(img)
	return _disc

static func _glow_tex() -> Texture2D:
	if _glow == null:
		var gt := GradientTexture2D.new()
		gt.width = 64
		gt.height = 64
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.4, Color(1, 1, 1, 0.45))
		gt.gradient = gr
		_glow = gt
	return _glow

# ---------- pause ----------

func _on_pause() -> void:
	dragging = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## The kit's skin picker (Classic / Skull) and the Landing's Skull badge: redraws in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	_apply_sky()
	queue_redraw()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- backdrop ----------

## The sky: night gradient, a warm glow low down, twinkling stars, two layers of slow clouds,
## a moon in Skull mode, a soft vignette. 3-octave value noise: cheap enough for phones.
const SKY_SHADER := """shader_type canvas_item;
uniform vec4 top_col : source_color = vec4(0.03, 0.07, 0.2, 1.0);
uniform vec4 bot_col : source_color = vec4(0.1, 0.29, 0.59, 1.0);
uniform vec4 glow_col : source_color = vec4(1.0, 0.55, 0.25, 0.22);
uniform vec4 cloud_col : source_color = vec4(0.45, 0.6, 0.9, 1.0);
uniform float moon = 0.0;
uniform float aspect = 1.8;
uniform float motion = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 3; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
void fragment() {
	vec2 uv = UV;
	float tm = TIME * motion;
	vec3 col = mix(top_col.rgb, bot_col.rgb, smoothstep(0.0, 1.0, uv.y));
	col += glow_col.rgb * glow_col.a * exp(-pow((uv.y - 0.82) * 4.0, 2.0));
	vec2 q = vec2(uv.x * aspect, uv.y);
	vec2 sp = q * 70.0;
	float h = hash(floor(sp));
	float star = step(0.986, h) * smoothstep(0.3, 0.0, length(fract(sp) - 0.5));
	col += vec3(star * (0.5 + 0.5 * sin(tm * 2.0 + h * 60.0)) * (1.0 - smoothstep(0.2, 0.65, uv.y)) * 0.8);
	vec2 mp = vec2(0.78 * aspect, 0.2);
	float md = length(q - mp);
	float disc = smoothstep(0.085, 0.08, md) * (1.0 - smoothstep(0.077, 0.072, length(q - mp - vec2(0.03, -0.018))));
	col += vec3(0.95, 0.85, 0.8) * moon * (exp(-md * 9.0) * 0.18);
	col = mix(col, vec3(0.96, 0.9, 0.82), disc * moon);
	float c1 = fbm(vec2(q.x * 2.2 + tm * 0.012, uv.y * 6.0));
	float c2 = fbm(vec2(q.x * 3.4 - tm * 0.02 + 7.0, uv.y * 8.0 + 3.0));
	float band = smoothstep(0.35, 0.6, uv.y) * (1.0 - smoothstep(0.85, 1.0, uv.y));
	col = mix(col, cloud_col.rgb, smoothstep(0.52, 0.78, c1) * band * 0.22);
	col = mix(col, cloud_col.rgb * 1.1, smoothstep(0.55, 0.8, c2) * smoothstep(0.55, 0.9, uv.y) * 0.18);
	vec2 v = uv - 0.5;
	col *= 1.0 - 0.45 * dot(v, v) * 1.6;
	COLOR = vec4(col, 1.0);
}
"""

## Distant floating rocks (two layers, drifting a little sideways): drawn once, moved, never redrawn per frame.
class FarLayer extends Control:
	var game
	var depth := 0

	func _init(g, d: int) -> void:
		game = g
		depth = d
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float) -> void:
		if game.reduced:
			position.x = -60.0
			return
		position.x = -60.0 + sin(game.anim_t * (0.05 + depth * 0.03) + depth) * (14.0 + depth * 14.0)
		position.y = sin(game.anim_t * 0.4 + depth * 2.0) * (2.0 + depth * 2.0)

	func _draw() -> void:
		var s := size
		var vd: bool = game.voodoo_on
		# far = small and faint (close to the sky colour), mid = a little bigger; both well below the play islands
		var col := (Color("2a1230") if vd else Color("16306a")) if depth == 0 else (Color("33163a") if vd else Color("1c3a7a"))
		col.a = 0.45 if depth == 0 else 0.6
		var rng := RandomNumberGenerator.new()
		rng.seed = 91 + depth * 17
		var n := 6 if depth == 0 else 3
		for i in n:
			var cx := s.x * (float(i) + rng.randf_range(0.15, 0.85)) / n
			var cy := s.y * (rng.randf_range(0.42, 0.58) if depth == 0 else rng.randf_range(0.6, 0.76))
			var half := s.y * (rng.randf_range(0.025, 0.045) if depth == 0 else rng.randf_range(0.045, 0.07))
			# a rounded rock: flat top, lumpy underside tapering to a point
			var pts := PackedVector2Array([Vector2(cx - half, cy), Vector2(cx + half, cy)])
			for k in 7:
				var u := float(k + 1) / 8.0
				var x := cx + half * (1.0 - 2.0 * u)
				var y := cy + half * (0.25 + 0.9 * sin(u * PI)) * rng.randf_range(0.8, 1.15)
				pts.append(Vector2(x, y))
			draw_colored_polygon(pts, col)
			draw_rect(Rect2(cx - half, cy - 2, half * 2.0, 3), Color(col.lightened(0.25), col.a))
			var tx := cx + half * rng.randf_range(-0.5, 0.5)
			if vd:
				draw_rect(Rect2(tx - 3, cy - 9, 6, 9), Color(col.lightened(0.2), col.a))
			else:
				draw_colored_polygon(PackedVector2Array([Vector2(tx - half * 0.2, cy), Vector2(tx + half * 0.2, cy), Vector2(tx, cy - half * 0.7)]), Color(col.lightened(0.12), col.a))

## One floating island (world units, feet line at 0,0): stone underside in two tones, grass top with
## tufts, hanging roots; Skull mode: grey stone, dead grass, a gravestone. Redrawn only on skin change.
class IslandNode extends Control:
	var game
	var half := 110.0
	var sd := 1

	func _init(g, h: float, p_sd: int) -> void:
		game = g
		half = h
		sd = p_sd
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var vd: bool = game.voodoo_on
		var rock := Color("2a2236") if vd else Color("1c3060")
		var rock_lit := Color("4a3f5c") if vd else Color("2f4f8f")
		var top := Color("5a4a66") if vd else Color("3fae4a")
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var body := PackedVector2Array([Vector2(-half, 4), Vector2(half, 4), Vector2(half * 0.62, 50),
			Vector2(half * 0.3, 92), Vector2(half * 0.05, 128), Vector2(-half * 0.2, 96), Vector2(-half * 0.55, 62)])
		draw_colored_polygon(body, rock)
		draw_colored_polygon(PackedVector2Array([Vector2(-half, 4), Vector2(-half * 0.1, 4), Vector2(-half * 0.2, 96), Vector2(-half * 0.55, 62)]), rock_lit)
		# cracks + roots (one multiline)
		var ln := PackedVector2Array()
		for i in 5:
			var x := rng.randf_range(-half * 0.6, half * 0.6)
			var y := rng.randf_range(16, 50)
			ln.append(Vector2(x, y))
			ln.append(Vector2(x + rng.randf_range(-12, 12), y + rng.randf_range(10, 26)))
		draw_multiline(ln, rock.darkened(0.35), 2.0)
		var roots := PackedVector2Array()
		for i in 4:
			var x := rng.randf_range(-half * 0.4, half * 0.5)
			var y := 50.0 + absf(x) * -0.2 + 30.0
			roots.append(Vector2(x, y))
			roots.append(Vector2(x + rng.randf_range(-6, 6), y + rng.randf_range(18, 38)))
		draw_multiline(roots, Color("3a5a2a") if not vd else Color("3a2a3a"), 2.0)
		# grass cap with a lit rim and tufts
		draw_rect(Rect2(-half, -6, half * 2.0, 14), top.darkened(0.25))
		draw_rect(Rect2(-half, -6, half * 2.0, 6), top)
		draw_rect(Rect2(-half, -6, half * 2.0, 2), top.lightened(0.35))
		var tufts := PackedVector2Array()
		var gx := -half + 4.0
		while gx < half - 4.0:
			var hh := rng.randf_range(5.0, 12.0)
			tufts.append(Vector2(gx, -5))
			tufts.append(Vector2(gx + rng.randf_range(-3, 3), -5 - hh))
			gx += rng.randf_range(5.0, 9.0)
		draw_multiline(tufts, top.lightened(0.15), 2.0)
		if vd:
			var t := Vector2(half * 0.62, -4)
			draw_rect(Rect2(t.x - 14, t.y - 34, 28, 34), Color("6a6478"))
			draw_rect(Rect2(t.x - 10, t.y - 46, 20, 14), Color("6a6478"))
			draw_line(Vector2(t.x, t.y - 40), Vector2(t.x, t.y - 16), Color("2a2432"), 3.0)
			draw_line(Vector2(t.x - 7, t.y - 32), Vector2(t.x + 7, t.y - 32), Color("2a2432"), 3.0)

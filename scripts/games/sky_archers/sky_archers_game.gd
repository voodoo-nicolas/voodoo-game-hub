extends Control

## Archery Clash 2D (id sky_archers): real-time stickman archery on floating islands (not turn based). Drag back
## like a slingshot, let go to fire; archers on the other islands reload and shoot at you
## meanwhile. Headshots, coins, unlockable arrows (fire / ice / blast), shield, triple, helmet.
## All art is drawn in code. Landing menu style: S7 Cinema (docs/MENU_STYLES.md), chosen
## because the last Arcade game used S6 and the dark-blue night look suits it.

const SkyEngine = preload("res://scripts/games/sky_archers/sky_archers_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const HomeKit = preload("res://scripts/games/sky_archers/home_kit.gd")
const MenuStyles = preload("res://scripts/games/sky_archers/menu_styles.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/sky_archers/sky_archers_help.gd")
const TITLE_FOR_HOME := HELP.TITLE

const LEVELS := ["Easy", "Normal", "Hard"]
const KIND_ICON := ["➳", "🔥", "❄", "💥"]
const KIND_NAME := ["Arrow", "Fire", "Ice", "Blast"]
const ORANGE := Color("ff8a1e")
const GREEN := Color("22ee77")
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
var anim_t := 0.0
var hint_t := 0.0
var shown_hit := 0.0   # red flash when hurt

func _ready() -> void:
	preload("res://scripts/games/sky_archers/sky_archers_i18n.gd").install(self)
	Orientation.lock_landscape()
	engine = SkyEngine.new()
	voodoo_on = Voodoo != null and Voodoo.is_on()
	engine.rng.randomize()
	_build_ui()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	resized.connect(_layout)

	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.position = Vector2(16, 20)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)

	# Arrow bar along the bottom.
	bar_box = HBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 8)
	bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bar_box)
	for i in SkyEngine.KINDS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 76)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(_pick_kind.bind(i))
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
		shop_box.add_child(b)
		shop_buttons[item] = b

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	win_dialog = UI.build_dialog("", [
		{"text": tr("Keep going (endless)"), "action": _keep_going},
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(win_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	home = HomeKit.new({
		# Owner's key art with the title painted in (2026-12-02), compact menu beside it.
		# (Was: "landing": "cinema", "landing_style": MenuStyles -- S7 Cinema.)
		"art": "res://games/sky_archers/landing_bg.jpg",
		"art_title": [0.1, 0.23],
		"compact": true,
		"title": " ",  # the art has it painted in
		"help": HELP,
		"info": info,
		"accent": ORANGE,
		"solo_heading": "Survival",
		"subtitle": "Clear 10 waves of enemy archers. They shoot back in real time.",
		# "logo": _draw_home_logo,  (off: the art carries the title)
		"modes": modes,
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

func _layout() -> void:
	if bar_box == null:
		return
	bar_box.position = Vector2(0, size.y - BAR_H + 10)
	bar_box.size = Vector2(size.x, 76)
	shop_box.position = Vector2(12, TOP_H + 16)

# ---------- flow ----------

func _new_game(l: int) -> void:
	level = l
	_restart()

func _restart() -> void:
	engine.reset(level)
	started = true
	kind = 0
	dragging = false
	hint_t = 0.0
	wave_banner_t = 0.0
	result_sent = false
	end_dialog.visible = false
	win_dialog.visible = false
	_refresh_buttons()

func _help_heal() -> bool:
	return started and engine.heal(0.5)

func _game_over() -> void:
	started = false
	dragging = false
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
	_sfx("lose")

## Wave WIN_WAVE cleared: the run is won.
func _won() -> void:
	dragging = false
	result_sent = true
	if info:
		info.result("win")
	var msg := tr("You held the sky: %d waves cleared!") % SkyEngine.WIN_WAVE + "\n" \
		+ tr("Archers defeated: %d") % engine.kills + "\n" + tr("Headshots: %d") % engine.headshots \
		+ "\n" + tr("Keep going for a bigger record, or start again.")
	win_dialog.get_meta("message_label").text = msg
	win_dialog.visible = true
	_sfx("win")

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
		_refresh_buttons()

func _refresh_buttons() -> void:
	for i in kind_buttons.size():
		var b: Button = kind_buttons[i]
		var open: bool = engine.is_unlocked(i)
		b.disabled = not open
		if open:
			b.text = "%s %s" % [KIND_ICON[i], tr(KIND_NAME[i])]
		else:
			b.text = "🔒 %d" % SkyEngine.UNLOCK_KILLS[i]
		b.modulate = Color(1, 1, 1) if i != kind else Color(1.0, 0.85, 0.35)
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

# ---------- loop ----------

var _btn_t := 0.0

func _process(delta: float) -> void:
	anim_t += delta
	if not started:
		queue_redraw()
		return
	delta = minf(delta, 0.05)
	hint_t += delta
	wave_banner_t = maxf(0.0, wave_banner_t - delta)
	shown_hit = maxf(0.0, shown_hit - delta)
	engine.step(delta)
	for ev in engine.events:
		match ev:
			"shoot":
				SoundLib.play(self, "sword/swing_dagger", -8.0)
			"hit", "head":
				SoundLib.play(self, "impact/soft_heavy", -2.0)
			"kill":
				SoundLib.play(self, "impact/punch_heavy")
			"blast":
				SoundLib.play(self, "scifi/explosion_crunch", -4.0)
			"hurt":
				shown_hit = 0.35
				SoundLib.play(self, "impact/punch_medium")
				if Settings_vibrate():
					Input.vibrate_handheld(40)
			"shield":
				SoundLib.play(self, "scifi/force_field", -6.0)
			"wave_clear":
				wave_banner_t = SkyEngine.WAVE_BREAK
				_sfx("win")
			"won":
				_won()
	engine.events.clear()
	_btn_t += delta
	if _btn_t > 0.25:
		_btn_t = 0.0
		_refresh_buttons()
	if engine.over:
		_game_over()
	queue_redraw()

func Settings_vibrate() -> bool:
	var s = get_node_or_null("/root/Settings")
	return s != null and s.get("vibration") == true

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
			engine.fire_player(_pull(), kind)
			if kind == 3 or true:
				pass
	elif event is InputEventMouseMotion and dragging:
		drag_to = event.position

# ---------- drawing ----------

func _w2s(p: Vector2) -> Vector2:
	return _origin() + p * _s()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var sky_a := Color("1a0820") if voodoo_on else Color("0b1d4d")
	var sky_b := Color("4a0e26") if voodoo_on else Color("123b86")
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([sky_a, sky_a, sky_b, sky_b]))
	_draw_scenery(w, h)
	draw_set_transform(_origin(), 0.0, Vector2(_s(), _s()))
	if started or engine.hp > 0.0 or true:
		_draw_world()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if shown_hit > 0.0:
		draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.1, shown_hit * 0.35))
	_draw_hud(w)
	if started and engine.kills == 0 and hint_t < 9.0 and not dragging:
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, h - BAR_H - 14), tr("Drag back to aim, let go to fire"), HORIZONTAL_ALIGNMENT_CENTER, w, 30, Color(1, 1, 1, 0.8))
	# What am I doing? (owner 2026-12-09: the objective was unclear)
	# (owner 2026-12-11: still unclear) The goal is now 10 waves of 5 archers.
	# Was: "defeat the enemy archers before they empty your ❤ health." / "It never ends: more
	# archers come each wave. How long can you last?"
	if started and engine.kills < 3 and hint_t < 30.0:
		var g := ThemeDB.fallback_font
		var goal1 := tr("🎯 GOAL: clear %d waves. Defeat %d archers to clear a wave.") % [SkyEngine.WIN_WAVE, SkyEngine.WAVE_SIZE]
		var goal2 := tr("Each cleared wave gives coins and health back. Don't let your ❤ run out!")
		var top_y := 120.0
		draw_rect(Rect2(w * 0.1, top_y - 30.0, w * 0.8, 76.0), Color(0, 0, 0, 0.45))
		draw_string(g, Vector2(0, top_y), goal1, HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color("ffe27a"))
		draw_string(g, Vector2(0, top_y + 32.0), goal2, HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color(1, 1, 1, 0.85))
	if started and wave_banner_t > 0.0:
		var bf := ThemeDB.fallback_font
		var a := clampf(wave_banner_t / 0.6, 0.0, 1.0)
		var by := h * 0.36
		draw_rect(Rect2(0, by - 56.0, w, 104.0), Color(0, 0, 0, 0.5 * a))
		draw_string(bf, Vector2(0, by), tr("WAVE %d CLEARED!") % engine.cleared(), HORIZONTAL_ALIGNMENT_CENTER, w, 52, Color(1.0, 0.85, 0.3, a))
		var sub := tr("+%d coins  ·  +%d health") % [SkyEngine.WAVE_BONUS * engine.cleared(), int(SkyEngine.WAVE_HEAL)]
		if engine.cleared() < SkyEngine.WIN_WAVE or engine.endless:
			sub += "  ·  " + tr("Wave %d next") % engine.wave()
		draw_string(bf, Vector2(0, by + 38.0), sub, HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color(1, 1, 1, 0.9 * a))

func _draw_scenery(w: float, h: float) -> void:
	if voodoo_on:
		# Moon and a few bats flapping across (one batched multiline).
		var moon := Vector2(w * 0.78, h * 0.2)
		draw_circle(moon, 80.0, Color(0.95, 0.85, 0.75, 0.08))
		draw_circle(moon, 52.0, Color(0.95, 0.9, 0.8))
		draw_circle(moon + Vector2(14, -8), 46.0, Color("1f0a22"))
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
	var f := fmod(anim_t * 6.0, w + 400.0)
	for c in [[0.15, 0.30, 90.0], [0.55, 0.22, 120.0], [0.85, 0.40, 80.0]]:
		var cx: float = fposmod(w * c[0] - f * 0.3, w + 300.0) - 150.0
		var r: float = c[2]
		draw_circle(Vector2(cx, h * c[1]), r, Color(1, 1, 1, 0.05))
		draw_circle(Vector2(cx + r * 0.9, h * c[1] + 14), r * 0.7, Color(1, 1, 1, 0.05))
	# far floating rocks
	for rk in [[0.30, 0.78, 150.0], [0.62, 0.86, 200.0], [0.93, 0.74, 120.0]]:
		var p := Vector2(w * rk[0], h * rk[1])
		var rw: float = rk[2]
		draw_colored_polygon(PackedVector2Array([p + Vector2(-rw, 0), p + Vector2(rw, 0), p + Vector2(rw * 0.3, rw * 0.6), p + Vector2(-rw * 0.2, rw * 0.8)]),
			Color(0.05, 0.14, 0.38, 0.55))

func _draw_island(pos: Vector2, half: float, col: Color) -> void:
	var under := Color("1e1426") if voodoo_on else Color("14274f")
	if voodoo_on:
		col = Color("4a3a55")
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-half, 0), pos + Vector2(half, 0),
		pos + Vector2(half * 0.55, 70), pos + Vector2(half * 0.1, 120), pos + Vector2(-half * 0.45, 64)]), under)
	draw_rect(Rect2(pos.x - half, pos.y - 4, half * 2.0, 16), col)
	if voodoo_on:
		# A tombstone at the island's edge.
		var t := pos + Vector2(half * 0.62, -4)
		draw_rect(Rect2(t.x - 14, t.y - 34, 28, 34), Color("6a6478"))
		draw_circle(Vector2(t.x, t.y - 34), 14.0, Color("6a6478"))
		draw_line(Vector2(t.x, t.y - 40), Vector2(t.x, t.y - 16), Color("2a2432"), 3.0)
		draw_line(Vector2(t.x - 7, t.y - 32), Vector2(t.x + 7, t.y - 32), Color("2a2432"), 3.0)

func _draw_world() -> void:
	_draw_island(SkyEngine.PLAYER_FEET, 140.0, Color("2b4f9a"))
	for e in engine.enemies:
		_draw_island(e.pos, 110.0, Color("2b4f9a"))
	# enemies
	for e in engine.enemies:
		var dying: bool = e.hp <= 0
		var col := BONE if voodoo_on else GREEN
		if e.frozen > 0.0:
			col = Color("9fe8ff")
		if e.flash > 0.0:
			col = Color("ffffff")
		if dying:
			col.a = clampf(e.dying / 0.6, 0.0, 1.0)
		var dir := Vector2(-1.0, -0.25).normalized()
		_stickman(e.pos, col, dir, e.windup, true, e.hp > 0 and e.maxhp > 0)
		if not dying:
			var bw := 70.0
			var fr := float(e.hp) / float(e.maxhp)
			draw_rect(Rect2(e.pos.x - bw * 0.5, e.pos.y + 18, bw, 8), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(e.pos.x - bw * 0.5, e.pos.y + 18, bw * fr, 8), Color("77ff66"))
	# player
	var pdir := Vector2(1.0, -0.35).normalized()
	var wind := 0.0
	if dragging:
		pdir = _pull().normalized()
		wind = clampf(_pull().length() / SkyEngine.PULL_MAX, 0.0, 1.0)
	_stickman(SkyEngine.PLAYER_FEET, ORANGE, pdir, wind, false, true)
	if engine.shield > 0:
		draw_arc(SkyEngine.PLAYER_FEET + Vector2(0, -56), 72.0, 0.0, TAU, 32, Color(0.3, 1, 0.6, 0.7), 4.0)
	# aim guide
	if dragging and _pull().length() >= SkyEngine.PULL_MIN:
		var pts: PackedVector2Array = engine.preview(_pull())
		for i in pts.size():
			var a := 1.0 - float(i) / pts.size()
			draw_rect(Rect2(pts[i] - Vector2(4, 4), Vector2(8, 8)), Color(1, 1, 1, 0.8 * a))
	# arrows
	for a in engine.arrows:
		var d: Vector2 = a.vel.normalized() if a.stuck < 0.0 else a.vel.normalized()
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
		draw_line(a.pos - d * 34.0, a.pos, col2, 4.0)
		draw_line(a.pos, a.pos - d * 10.0 + d.orthogonal() * 6.0, col2, 3.0)
		draw_line(a.pos, a.pos - d * 10.0 - d.orthogonal() * 6.0, col2, 3.0)
	for b in engine.bursts:
		var k: float = b.t / 0.4
		draw_arc(b.pos, b.r * (0.4 + 0.6 * k), 0.0, TAU, 28, Color(1, 0.5, 0.3, 1.0 - k), 8.0)
	var f := ThemeDB.fallback_font
	for p in engine.popups:
		var a2: float = 1.0 - p.t / 0.9
		var txt: String = tr(p.text) if p.text.begins_with("H") or p.text == "BLOCK" else p.text
		var c := Color("ffd23a") if p.head else Color(1, 1, 1)
		c.a = a2
		draw_string(f, p.pos + Vector2(-60, -p.t * 50.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 30, c)

## One stick figure, feet at `feet`, bow pointing along `dir`; pull 0..1 draws the string back.
func _stickman(feet: Vector2, col: Color, dir: Vector2, pull: float, _enemy: bool, _alive: bool) -> void:
	var hip := feet + Vector2(0, -46)
	var neck := feet + Vector2(0, -88)
	draw_line(hip, feet + Vector2(-16, 0), col, 7.0)
	draw_line(hip, feet + Vector2(16, 0), col, 7.0)
	draw_line(hip, neck, col, 9.0)
	if _enemy and voodoo_on and Voodoo:
		# Skeleton: ribs across the spine, a skull for a head.
		for i in 3:
			var y := neck.y + 10.0 + i * 9.0
			draw_line(Vector2(hip.x - 11.0 + i * 2.0, y), Vector2(hip.x + 11.0 - i * 2.0, y), col, 3.0)
		Voodoo.draw_skull(self, feet + Vector2(0, -104), 40.0, col, Color(0.08, 0.02, 0.1, col.a), Color(0, 0, 0, 0))
	else:
		draw_circle(feet + Vector2(0, -104), 16.0, col)
	var sh := feet + Vector2(0, -78)
	var n := dir.orthogonal()
	var bow_c := sh + dir * 40.0
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0 * 2.0 - 1.0
		# Grip forward at bow_c, limb tips curving back toward the archer (was the other way
		# round: a backwards bow, owner 2026-12-02).
		pts.append(bow_c + n * t * 44.0 - dir * (t * t * 16.0))
	draw_polyline(pts, Color("d9a05a"), 4.0)
	var nock := sh + dir * (24.0 - pull * 26.0)  # string rests across the tips, pulls back toward the body
	draw_line(pts[0], nock, Color(1, 1, 1, 0.7), 2.0)
	draw_line(pts[pts.size() - 1], nock, Color(1, 1, 1, 0.7), 2.0)
	draw_line(sh, bow_c, col, 6.0)               # bow arm
	draw_line(sh, nock, col, 6.0)                # string arm
	if pull > 0.02:
		draw_line(nock, bow_c + dir * 18.0, Color("f2d08a"), 3.0)

func _draw_hud(w: float) -> void:
	var f := ThemeDB.fallback_font
	var x := 110.0
	var bw := minf(w * 0.22, 340.0)
	draw_string(f, Vector2(x, 36), "❤ " + tr("HEALTH"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	draw_rect(Rect2(x, 46, bw, 16), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(x, 46, bw * engine.hp / SkyEngine.MAX_HP, 16), Color("77d83a"))
	var x2 := x + bw + 30.0
	draw_string(f, Vector2(x2, 36), "⚡ " + tr("ARM POWER"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	draw_rect(Rect2(x2, 46, bw, 16), Color(0, 0, 0, 0.45))
	var ready: bool = engine.arm >= SkyEngine.SHOT_COST
	draw_rect(Rect2(x2, 46, bw * engine.arm / 100.0, 16), Color("d933b8") if ready else Color("7a4a7a"))
	draw_rect(Rect2(x2 + bw * SkyEngine.SHOT_COST / 100.0 - 1, 44, 3, 20), Color(1, 1, 1, 0.8))
	var rx := x2 + bw + 30.0
	draw_string(f, Vector2(rx, 54), "💀 %d" % engine.kills, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	draw_string(f, Vector2(rx + 120, 54), "🎯 %d" % engine.headshots, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	draw_string(f, Vector2(0, 54), "🪙 %d" % engine.coins, HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0, 34, Color("ffd23a"))
	# Wave progress: "Wave 3 / 10 · 2 archers left", with a bar of WAVE_SIZE pips.
	var wt := tr("Wave %d") % engine.wave() if engine.endless else tr("Wave %d / %d") % [engine.wave(), SkyEngine.WIN_WAVE]
	wt += "  ·  " + tr("%d left") % engine.wave_left()
	draw_string(f, Vector2(0, 86), wt, HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0, 22, Color(1, 1, 1, 0.85))
	var done: int = SkyEngine.WAVE_SIZE - engine.wave_left()
	for i in SkyEngine.WAVE_SIZE:
		var px := w - 24.0 - (SkyEngine.WAVE_SIZE - i) * 18.0
		draw_rect(Rect2(px, 92, 14, 6), Color("ffd23a") if i < done else Color(1, 1, 1, 0.25))

func _draw_home_logo(c: Control) -> void:
	HomeKit.glow_text(c, c.size / 2.0, "🏹", int(c.size.y * 0.6), ORANGE)

# ---------- pause ----------

func _on_pause() -> void:
	dragging = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## The kit's skin picker (Classic / Skull): redraws in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	queue_redraw()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

extends Control

const IntroFilm = preload("res://scripts/games/city_defense/intro_film.gd")

## City Defense: tap the sky to burst interceptors in the path of falling
## missiles. Protect the six cities as long as you can.

const CdEngine = preload("res://scripts/games/city_defense/city_defense_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S4 Monument (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/city_defense/menu_styles.gd")
const HomeKit = preload("res://scripts/games/city_defense/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/city_defense/city_defense_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://city_defense_save.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded
## RELOADED mode (owner 2026-12-03): four missions with coins, building and
## upgrades, farm fields to a neon city (city_defense_reloaded*.gd).
const Reloaded = preload("res://scripts/games/city_defense/city_defense_reloaded.gd")
const RlEngine = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")

const ENEMY := Color("ff2bd6")
const MINE := Color("29e6ff")
const CITY := Color("7dff3a")
const BASE := Color("ffae2b")
const BREAK_TIME := 2.6

var info = null  # GameInfo; null on apps without it, so guard every use
var cloud: Node = null  # CloudSave: RELOADED missions opened + best coins follow the account
var home  # HomeKit
var engine
var started := false
var break_left: float = 0.0
var banner := ""
var stars: Array = []
var rl                 # RELOADED screen
var reloaded := false  # a RELOADED mission is on screen

var field: Control
var score_label: Label
var hud_label: Label
var end_dialog: Control

func _ready() -> void:
	IntroFilm.maybe_play(self, "city_defense", "res://games/city_defense/intro.ogv")   # owner 2026-12-10: opened from the hub only
	preload("res://scripts/games/city_defense/city_defense_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = CdEngine.new()
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		# RELOADED reads its progress file fresh each time (Reloaded.progress()), so a pulled copy needs
		# no reload; the mission result calls saved() (group "cloud_save")
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("city_defense", Reloaded.PROGRESS_PATH, _cloud_score)
		add_child(cloud)
	var r := RandomNumberGenerator.new()
	for i in 60:
		stars.append([Vector2(r.randf(), r.randf() * 0.8), r.randf_range(0.5, 1.5)])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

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
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	hud_label = Label.new()
	hud_label.custom_minimum_size = Vector2(150, 64)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hud_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", MINE.lerp(Color.WHITE, 0.7))
	score_label.add_theme_color_override("font_outline_color", Color(MINE, 0.5))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(150, 0)
	bar.add_child(spacer)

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

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	rl = Reloaded.new()
	rl.visible = false
	add_child(rl)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S4 Monument; colours complementary blue/orange.
		"landing": "monument",
		"landing_style": MenuStyles,
		"title_font": "res://games/city_defense/title.ttf",
		"title_colors": [Color("3e8cff"), Color("ff8a2e")],
		"landing_colors": [Color("04081a"), Color("101a3a")],
		"menu_color": Color("ff8a2e"),
		"retro": true,
		"help": HELP,
		"info": info,
		"accent": MINE,
		"subtitle": "Tap the sky to stop the missiles. Save the cities.",
		"logo": _draw_home_logo,
		# Owner 2026-12-04: RELOADED is the default -- first and biggest; Classic under it.
		# "modes": [{"text": "▶  " + tr("Play"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
		"play": [{"text": "🔥  RELOADED", "sub": "6 missions: build, upgrade, beat the boss", "action": _open_missions,
			"card": true},
			# {"text": "▶  " + tr("Classic"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
			# {"text": "▶  " + tr("Classic mode"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
			# Owner 2026-12-09: "Classic Mode" (the published pack still showed "Play").
			{"text": "▶  " + tr("Classic Mode"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"helps": [{"text": "🏙 Rebuild a city", "how": "Brings back one destroyed city (RELOADED: repairs the city by 25 and puts out every fire).", "action": _help_city}],
		"board": "Best score",
	})
	add_child(home)
	rl.info = info
	rl.on_pause = home.pause
	rl.on_home = _go_home
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # right of the score, above the field
	add_child(drawer)

func _on_field_resized() -> void:
	if field.size.x > 0.0:
		engine.resize(field.size)
	field.queue_redraw()

# ---------- game flow ----------

## ▶ Play: the classic endless game.
func _new_classic() -> void:
	reloaded = false
	rl.stop()
	_new_game()

## New game / Restart / Play again: the same mode (RELOADED: the same mission from its start).
func _new_game() -> void:
	if reloaded:
		rl.start(rl.engine.mission)
		return
	SaveUtil.delete(SAVE_PATH)
	engine.reset(field.size if field.size.x > 0 else Vector2(704, 1000))
	started = true
	break_left = -1.5  # show "Wave 1" for a moment
	banner = tr("Wave %d") % engine.wave
	end_dialog.visible = false
	_update_hud()

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Wave %d") % engine.wave + "\n" + "🏙".repeat(engine.cities_left()) + ("  +%d" % engine.spare_cities if engine.spare_cities > 0 else "")

func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and started:
		if engine.fire(event.position):
			_sfx("shoot")
		elif not engine.between:
			_sfx("invalid")

func _process(delta: float) -> void:
	# The kit's Classic retro filter flattens colours: RELOADED's skylines play without it.
	var rf := get_node_or_null("RetroFilter") as CanvasItem
	if rf:
		rf.visible = not reloaded
	if not started:
		return
	delta = minf(delta, 0.05)
	if engine.between:
		break_left -= delta
		if break_left <= 0.0:
			engine.start_wave()
			banner = tr("Wave %d") % engine.wave
			break_left = -1.2
			_update_hud()
		field.queue_redraw()
		return
	if break_left < 0.0:
		break_left = minf(0.0, break_left + delta)
		if break_left == 0.0:
			banner = ""
	var ev: Array = engine.step(delta)
	for e in ev:
		match e[0]:
			"boom":
				_sfx("explode")
			"kill":
				_sfx("hit")
			"city", "base":
				_sfx("lose")
			"city_back":
				_sfx("record")
			"wave_done":
				_sfx("powerup")
				banner = tr("Wave %d cleared!") % engine.wave + "\n" + tr("Bonus +%d") % e[1]
				break_left = BREAK_TIME
			"over":
				_game_over()
	if not ev.is_empty():
		_update_hud()
	field.queue_redraw()

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("The last city has fallen.") + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Wave %d") % engine.wave
	if info:
		info.add("Games played")
		info.high("Highest wave", engine.wave)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

# ---------- drawing ----------

func _draw_field() -> void:
	var s := field.size
	field.draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.015, 0.045))
	for st in stars:
		field.draw_circle(st[0] * s, st[1], Color(1, 1, 1, 0.3))
	HomeKit.glow_rect(field, Rect2(Vector2.ZERO, s).grow(-1), Color(HomeKit.PURPLE, 0.5), 1.5)
	if engine.cities.is_empty():
		return
	var g: float = engine.ground
	field.draw_rect(Rect2(0, g, s.x, s.y - g), Color(0.05, 0.03, 0.1))
	HomeKit.glow_line(field, Vector2(0, g), Vector2(s.x, g), Color(HomeKit.PURPLE, 0.9), 2.0)
	for c in engine.cities:
		_draw_city(field, Vector2(c.x, g), c.alive)
	var font := ThemeDB.fallback_font
	for b in engine.bases:
		var p := Vector2(b.x, g)
		var col: Color = BASE if b.alive else Color(BASE, 0.25)
		HomeKit.glow_polyline(field, PackedVector2Array([p + Vector2(-26, 0), p + Vector2(0, -26), p + Vector2(26, 0)]), col, 2.0)
		if b.alive:
			field.draw_string(font, p + Vector2(-30, 34), str(b.ammo), HORIZONTAL_ALIGNMENT_CENTER, 60, 24, BASE if b.ammo > 0 else HomeKit.PINK)
	for e in engine.enemies:
		field.draw_line(e.from, e.p, Color(ENEMY, 0.45), 2.0)
		field.draw_circle(e.p, 4.0, Color.WHITE)
		field.draw_circle(e.p, 7.0, Color(ENEMY, 0.4))
	for sh in engine.shots:
		var start := Vector2(sh.p) - Vector2(sh.v).normalized() * 40.0
		field.draw_line(start, sh.p, Color(MINE, 0.6), 2.0)
		field.draw_circle(sh.p, 3.0, Color.WHITE)
		field.draw_line(sh.to + Vector2(-7, -7), sh.to + Vector2(7, 7), Color(MINE, 0.7), 2.0)
		field.draw_line(sh.to + Vector2(-7, 7), sh.to + Vector2(7, -7), Color(MINE, 0.7), 2.0)
	for b in engine.blasts:
		var r: float = engine.blast_radius(b)
		var col: Color = HomeKit.GOLD if b.enemy else MINE
		field.draw_circle(b.p, r, Color(col, 0.25))
		HomeKit.glow_circle(field, b.p, r, col, 2.0)
	if banner != "":
		var lines := banner.split("\n")
		for i in lines.size():
			HomeKit.glow_text(field, Vector2(s.x / 2.0, s.y * 0.35 + i * 50), lines[i], 40 if i == 0 else 30, HomeKit.GOLD)

func _draw_city(c: CanvasItem, base: Vector2, alive: bool) -> void:
	if not alive:
		HomeKit.glow_polyline(c, PackedVector2Array([base + Vector2(-20, 0), base + Vector2(-12, -6), base + Vector2(-2, -3),
			base + Vector2(8, -8), base + Vector2(20, 0)]), Color(HomeKit.PINK, 0.4), 1.5)
		return
	var hs := [16, 26, 20, 32, 18]
	var pts := PackedVector2Array([base + Vector2(-22, 0)])
	for i in hs.size():
		var x := -22 + i * 9
		pts.append(base + Vector2(x, -hs[i]))
		pts.append(base + Vector2(x + 9, -hs[i]))
	pts.append(base + Vector2(23, 0))
	c.draw_colored_polygon(pts, Color(CITY, 0.12))
	HomeKit.glow_polyline(c, pts, CITY, 1.8)

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 3.0, 52.0)
	var o := Vector2(c.size.x / 2.0, c.size.y * 0.85)
	HomeKit.glow_line(c, o + Vector2(-k * 3, 0), o + Vector2(k * 3, 0), HomeKit.PURPLE, 2.0)
	for x in [-1.8, -0.9, 0.9, 1.8]:
		_draw_city(c, o + Vector2(x * k, 0), true)
	c.draw_line(o + Vector2(-k * 2.4, -k * 2.6), o + Vector2(-k * 0.6, -k * 1.2), Color(ENEMY, 0.6), 2.0)
	c.draw_line(o + Vector2(k * 2.2, -k * 2.7), o + Vector2(k * 0.9, -k * 1.5), Color(ENEMY, 0.6), 2.0)
	HomeKit.glow_circle(c, o + Vector2(-k * 0.55, -k * 1.15), k * 0.55, MINE, 2.5, 0.25)
	HomeKit.glow_circle(c, o + Vector2(k * 0.85, -k * 1.5), k * 0.4, HomeKit.GOLD, 2.0, 0.25)

# ---------- pause / save ----------

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

## The cities, bases and score; a wave in progress starts over on Resume.
func _save_game() -> void:
	if not started or engine.over:
		return
	var alive: Array = []
	for c in engine.cities:
		alive.append(1 if c.alive else 0)
	SaveUtil.write(SAVE_PATH, {"score": engine.score, "wave": engine.wave if not engine.between else engine.wave + 1,
		"cities": alive, "spare": engine.spare_cities, "next_city": engine.next_city})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Score: %d") % int(d.get("score", 0)) + "   ·   " + tr("Wave %d") % int(d.get("wave", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	_new_game()
	if d == null:
		return
	var alive: Array = d.get("cities", [])
	for i in mini(alive.size(), engine.cities.size()):
		engine.cities[i].alive = int(alive[i]) == 1
	engine.score = int(d.get("score", 0))
	engine.wave = maxi(1, int(d.get("wave", 1))) - 1
	engine.spare_cities = int(d.get("spare", 0))
	engine.next_city = int(d.get("next_city", CdEngine.NEW_CITY_EVERY))
	engine.start_wave()
	banner = tr("Wave %d") % engine.wave
	break_left = -1.5
	_update_hud()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 🏙 help: one destroyed city is rebuilt (RELOADED: +25 city, every fire out).
func _help_city() -> bool:
	if reloaded:
		return rl.help_repair()
	if not started or engine.over:
		return false
	for c in engine.cities:
		if not c.alive:
			c.alive = true
			_update_hud()
			return true
	return false

# ---------- RELOADED ----------

## The mission list: missions open one by one as you clear them.
func _open_missions() -> void:
	var parts: Array = home.card("🔥 RELOADED")
	var body: Control = parts[1]
	var p: Dictionary = Reloaded.progress()
	var intro := HomeKit.label(tr("Shoot down planes (10 coins) and their bombs and missiles (1 coin). Spend coins on more cannons and upgrades, then destroy the boss."), 18, Color(1, 1, 1, 0.75), true)
	body.add_child(intro)
	for i in RlEngine.MISSIONS.size():
		var md: Dictionary = RlEngine.MISSIONS[i]
		var b := Button.new()
		var open: bool = i < int(p.unlocked)
		var best: int = int(p.best[i])
		b.text = ("%d · " % (i + 1)) + tr(md.name) + ("" if open else "  🔒")
		if open and best > 0:
			b.text += "   ·   " + tr("Best: %d") % best
		b.disabled = not open
		b.custom_minimum_size = Vector2(0, 64)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(_pick_mission.bind(i, parts[0]))
		body.add_child(b)
		body.add_child(HomeKit.label(tr(MISSION_SUBS[i]), 16, Color(1, 1, 1, 0.6), true))
	home.show_card(parts[0])

const MISSION_SUBS := [
	"Quiet farmland at dusk. One cannon, slow planes.",
	"A small old town. Money for 2 cannons, faster attacks, a fire crew.",
	"A city of lights. 3 cannons' worth, flak guns and flares.",
	"The neon metropolis: everything, little space, all-out war.",
	"Moonlit docks: fortified crane tops, gunships and a sky battleship.",
	"The capital under siege: every enemy at once and the Mothership.",
]

func _pick_mission(i: int, c: Control) -> void:
	home.close_card(c)
	home.play_now(_start_reloaded.bind(i))

func _start_reloaded(i: int) -> void:
	reloaded = true
	started = false
	end_dialog.visible = false
	rl.start(i)

func _exit_tree() -> void:
	IntroFilm.note_exit(get_tree(), "city_defense")


## [Dec-2026 audit] CloudSave: more missions opened wins, then more best coins.
func _cloud_score(d: Dictionary) -> int:
	var total := 0
	var best = d.get("best", [])
	if best is Array:
		for b in best:
			total += int(b)
	return int(d.get("unlocked", 1)) * 100000 + mini(total, 99999)

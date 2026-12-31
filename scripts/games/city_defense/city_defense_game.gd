extends Control

const IntroFilm = preload("res://scripts/games/city_defense/intro_film.gd")

## City Defense: tap the sky to burst interceptors in the path of falling
## missiles. Protect the six cities as long as you can.

const CdEngine = preload("res://scripts/games/city_defense/city_defense_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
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
const Result = preload("res://scripts/games/city_defense/city_defense_result.gd")
const RlEngine = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")

const ENEMY := Color("ff2bd6")
const MINE := Color("29e6ff")
const CITY := Color("7dff3a")
const BASE := Color("ffae2b")
const BREAK_TIME := 2.6

const LOOK_PATH := "user://city_defense_look.json"
## Burst colours a subscriber can pick (looks only): your interceptors and shells. The first is everybody's.
const BURSTS := [["Classic", MINE], ["Violet", Color("b98cff")], ["Emerald", Color("4dffa6")]]

var burst_set := 0    # ⚙ Options (subscribers)
var helped := false   # Classic Mode: this game used its Continue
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
	if not "--script" in OS.get_cmdline_args():   # not under a tool run (hub.py boxes would count the film)
		IntroFilm.maybe_play(self, "city_defense", "res://games/city_defense/intro.ogv")   # owner 2026-12-10: opened from the hub only
	preload("res://scripts/games/city_defense/city_defense_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = CdEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		burst_set = clampi(int(look.get("burst", 0)), 0, BURSTS.size() - 1)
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
	_test_build_name()

## A test build names itself: the first line of VERSION.txt beside the program, small in a corner (owner 2026-12-27: a
## visible version number on every build). Phones and the hub have no such file and show nothing.
func _test_build_name() -> void:
	if OS.has_feature("mobile") or OS.has_feature("web") or OS.has_feature("editor"):
		return
	var path := OS.get_executable_path().get_base_dir().path_join("VERSION.txt")
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var l := Label.new()
	l.text = f.get_line().strip_edges().left(60)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	l.position += Vector2(8, -6)
	layer.add_child(l)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and home and (started or (reloaded and rl.running and not rl.result_done)):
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
	pause_btn.pressed.connect(_on_pause)
	Result.bare_pause(pause_btn)   # §19f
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

	# The result card is built by _game_over() (was: UI.build_dialog in the middle of the screen).

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	rl = Reloaded.new()
	rl.visible = false
	add_child(rl)
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S4 Monument; colours complementary blue/orange.
		"landing": "monument",
		"landing_style": MenuStyles,
		"records": true,   # one 🏆 Records screen: Leaderboard, Achievements, Stats
		"pause": "carousel", "pause_plain": true,   # STANDARDS §19f: the pause menu as bare words
		"title_font": "res://games/city_defense/title.ttf",
		"title_colors": [Color("3e8cff"), Color("ff8a2e")],
		"landing_colors": [Color("04081a"), Color("101a3a")],
		"menu_color": Color("ff8a2e"),
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "hud", "play_color": Color("ff8a2a"),  # STANDARDS §9.8a
		"accent": MINE,
		"subtitle": "Tap the sky to stop the missiles. Save the cities.",
		"logo": _draw_home_logo,
		# Owner 2026-12-04: RELOADED is the default -- first and biggest; Classic under it.
		# "modes": [{"text": "▶  " + tr("Play"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
		"play": [{"text": "🔥  RELOADED", "sub": "Build, upgrade, beat the boss", "action": _open_missions,
			"card": true},
			# {"text": "▶  " + tr("Classic"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
			# {"text": "▶  " + tr("Classic mode"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
			# Owner 2026-12-09: "Classic Mode" (the published pack still showed "Play").
			{"text": "▶  " + tr("Classic Mode"), "sub": "6 cities · 3 bases · endless waves", "action": _new_classic}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"options": _add_burst_options,
		# (until 2026-12-24: "helps": [{"text": "🏙 Rebuild a city", "how": "Brings back one destroyed city (RELOADED: repairs the city by 25 and puts out every fire).", "action": _help_city}])
		# The one help is a Continue on the result card, once a game or mission (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "When everything has fallen, the city stands again and you play on. RELOADED: at half strength, with every fire out. Classic Mode: three cities, from the start of the wave. Once a game or mission. A Continue never raises a record.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	rl.info = info
	rl.home = home
	home.dress_play(rl.go_btn)   # §9.8a: the same lit frame as RELOADED and RESUME, never the green box
	_apply_burst()
	rl.on_pause = home.pause
	rl.on_home = _go_home
	rl.on_save = _save_game
	rl.on_done = _drop_save.bind("rl")
	if info:
		add_child(info)
	# The floating ⚙ drawer is retired (STANDARDS §6.6): its items are in the pause menu and Options.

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
	_classic_music()

func _classic_music() -> void:
	var m = get_node_or_null("/root/Music")   # apps before v0.33 play none
	if m:
		m.play("techno", self, 2, 1.5)

## New game / Restart / Play again: the same mode (RELOADED: the same mission from its start).
func _new_game() -> void:
	if reloaded:
		rl.start(rl.engine.mission)
		return
	_drop_save("classic")
	helped = false
	engine.reset(field.size if field.size.x > 0 else Vector2(704, 1000))
	started = true
	break_left = -1.5  # show "Wave 1" for a moment
	banner = tr("Wave %d") % engine.wave
	_close_end()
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
		rf.visible = false   # Classic Mode too since 2026-12-24: it smeared the bursts and the pop-ups (was: not reloaded)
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
	_drop_save("classic")
	var msg := tr("The last city has fallen.") + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Wave %d") % engine.wave
	if helped:
		msg += "\n" + tr("Record counted before the Continue.")
	if info and not helped:   # counted when the last city fell the first time
		info.add("Games played")
		info.high("Highest wave", engine.wave)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	_show_end(msg)

func _show_end(msg: String) -> void:
	_close_end()
	var buttons: Array = [
		{"text": tr("Play Again"), "action": _new_game},
		{"text": "🏠 " + tr("Home"), "action": _go_home},
	]
	var note := ""
	if not helped:
		var left: int = HomeKit.helps_left(home._game_id())
		if left > 0:
			buttons.push_front({"text": tr("❤ Continue") + "  %d" % left, "action": home.try_help.bind(_help_continue)})
		else:
			note = HomeKit.help_out_text(home._game_id())
	end_dialog = Result.new(tr("Game Over"), msg, buttons, note, rl._on_note)
	add_child(end_dialog)
	move_child(end_dialog, home.get_index())   # under the kit's screens

func _close_end() -> void:
	if end_dialog != null and is_instance_valid(end_dialog):
		end_dialog.queue_free()
	end_dialog = null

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
	var mine: Color = rl.burst if burst_set > 0 and HomeKit.full_access() else MINE
	for sh in engine.shots:
		var start := Vector2(sh.p) - Vector2(sh.v).normalized() * 40.0
		field.draw_line(start, sh.p, Color(mine, 0.6), 2.0)
		field.draw_circle(sh.p, 3.0, Color.WHITE)
		field.draw_line(sh.to + Vector2(-7, -7), sh.to + Vector2(7, 7), Color(mine, 0.7), 2.0)
		field.draw_line(sh.to + Vector2(-7, 7), sh.to + Vector2(7, -7), Color(mine, 0.7), 2.0)
	for b in engine.blasts:
		var r: float = engine.blast_radius(b)
		var col: Color = HomeKit.GOLD if b.enemy else mine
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

## One save file for both modes: Classic's keys at the top (as always), a RELOADED mission
## under "rl", and "last" = the one Resume opens ("rl" / "classic").
func _read_save() -> Dictionary:
	var d = SaveUtil.read(SAVE_PATH)
	return d if d is Dictionary else {}

## Drops one mode's part of the save; the file goes when nothing is left.
func _drop_save(which: String) -> void:
	var d := _read_save()
	if which == "rl":
		d.erase("rl")
		d["last"] = "classic"
		if d.has("cities"):
			SaveUtil.write(SAVE_PATH, d)
			return
	elif d.has("rl"):
		SaveUtil.write(SAVE_PATH, {"rl": d.rl, "last": "rl"})
		return
	SaveUtil.delete(SAVE_PATH)

func _rl_saved(d: Dictionary) -> bool:
	return d.get("rl") is Dictionary and (str(d.get("last", "")) == "rl" or not d.has("cities"))

## The cities, bases and score; a wave in progress starts over on Resume.
## RELOADED: the mission as it stood at its last build break.
func _save_game() -> void:
	if reloaded:
		if rl.running and rl.engine.can_play():
			var k := _read_save()
			k["rl"] = rl.engine.snapshot()
			k["last"] = "rl"
			SaveUtil.write(SAVE_PATH, k)
		return
	if not started or engine.over:
		return
	var alive: Array = []
	for c in engine.cities:
		alive.append(1 if c.alive else 0)
	var out := {"score": engine.score, "wave": engine.wave if not engine.between else engine.wave + 1,
		"cities": alive, "spare": engine.spare_cities, "next_city": engine.next_city, "last": "classic", "helped": helped}
	var old := _read_save()
	if old.get("rl") is Dictionary:
		out["rl"] = old.rl
	SaveUtil.write(SAVE_PATH, out)

func _resume_text() -> String:
	var d := _read_save()
	if _rl_saved(d):
		var m := clampi(int(d.rl.get("mission", 0)), 0, RlEngine.MISSIONS.size() - 1)
		var n := int(d.rl.get("wave", 0)) + 1
		var total: int = RlEngine.MISSIONS[m].waves
		return tr("Mission %d") % (m + 1) + "   ·   " + (tr("Wave %d") % n if n <= total else tr("BOSS"))
	return "" if d.is_empty() else tr("Score: %d") % int(d.get("score", 0)) + "   ·   " + tr("Wave %d") % int(d.get("wave", 1))

func _load_saved_game() -> void:
	var d := _read_save()
	if _rl_saved(d):
		reloaded = true
		started = false
		if rl.resume(d.rl):
			return
		_drop_save("rl")   # a save that no longer fits: on to Classic
	reloaded = false
	rl.stop()
	_new_game()
	_classic_music()
	if not d.has("cities"):
		return
	var alive: Array = d.get("cities", [])
	for i in mini(alive.size(), engine.cities.size()):
		engine.cities[i].alive = int(alive[i]) == 1
	helped = bool(d.get("helped", false))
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

## ❤ Continue, Classic Mode: three cities stand again and the wave starts over. Once a game.
func _help_continue() -> bool:
	if reloaded:
		return rl.help_continue()
	if started or not engine.over or helped:
		return false
	engine.revive()
	helped = true
	started = true
	break_left = -1.5
	banner = tr("Wave %d") % engine.wave
	_close_end()
	_sfx("powerup")
	_update_hud()
	_save_game()
	return true

# ---------- burst colours (subscribers) ----------

func _apply_burst() -> void:
	rl.burst = BURSTS[burst_set][1] if burst_set > 0 and HomeKit.full_access() else Color(0.55, 0.95, 1.0)

func _add_burst_options(body: Control) -> void:
	_apply_burst()
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Burst colour"))
	var names: Array = []
	for i in BURSTS.size():
		names.append(BURSTS[i][0] if sub or i == 0 else "★ " + tr(BURSTS[i][0]))
	body.add_child(home.choice_row(names, burst_set if sub else 0, _on_burst))

func _on_burst(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_burst.bind(i))
		return
	burst_set = i
	SaveUtil.write(LOOK_PATH, {"burst": i})
	_apply_burst()

## 🏙 help until 2026-12-24 (the one help is now ❤ Continue): one destroyed city is rebuilt (RELOADED: +25 city, every fire out).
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
	for l in parts[0].find_children("*", "Label", true, false):
		if l.text.ends_with("RELOADED") and size.x < 620.0:   # broke into RELOAD / ED at text size 1.4
			l.text = "RELOADED"
			l.add_theme_font_size_override("font_size", 27)
	var body: Control = parts[1]
	var p: Dictionary = Reloaded.progress()
	# var intro := HomeKit.label(tr("Shoot down planes (10 coins) and their bombs and missiles (1 coin). Spend coins on more cannons and upgrades, then destroy the boss."), 18, Color(1, 1, 1, 0.75), true)
	# body.add_child(intro)   # (until 2026-12-30; it is in How to Play. Its place is the difficulty's)
	# Twelve missions (owner 2026-12-30): the difficulty, then six at a time.
	var wide := size.x > size.y
	var picks: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	picks.add_theme_constant_override("separation", 40 if wide else 0)
	body.add_child(picks)
	var names: Array = []
	for d in RlEngine.DIFFICULTY:
		names.append(d.name)
	var how_hard := HomeKit.label(tr(DIFF_SUBS[int(p.diff)]), 17, Color(1, 1, 1, 0.75), true)
	var levels: Control = home.choice_row(names, int(p.diff), _on_difficulty.bind(how_hard))
	levels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picks.add_child(levels)
	if not wide:
		picks.add_child(how_hard)
	var acts: Control = home.choice_row([tr("Missions %d-%d") % [1, 6], tr("Missions %d-%d") % [7, 12]], 0 if _first_act(p) else 1, _show_act.bind(parts))
	acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picks.add_child(acts)
	for row in [levels, acts]:   # low rows: all six missions fit under them without scrolling
		for b in row.get_children():
			b.custom_minimum_size.y = 56
	if wide:
		body.add_child(how_hard)
	var grid := GridContainer.new()
	grid.name = "Missions"
	grid.columns = 2 if wide else 1   # a wide window: two columns, no scrolling
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 40 if size.x >= 1100.0 else 16)
	grid.add_theme_constant_override("v_separation", 6 if grid.columns == 1 else 4)
	body.add_child(grid)
	_mission_grid = grid
	_show_act(0 if _first_act(p) else 1, parts)
	home.show_card(parts[0])

var _mission_grid: GridContainer

## The page the list opens on: the one with the newest open mission.
func _first_act(p: Dictionary) -> bool:
	return int(p.unlocked) <= 6 or _review

func _on_difficulty(i: int, how_hard: Label) -> void:
	Reloaded.set_difficulty(i)
	how_hard.text = tr(DIFF_SUBS[i])

## Fills the list with missions 1-6 (act 0) or 7-12 (act 1).
func _show_act(act: int, parts: Array) -> void:
	var grid := _mission_grid
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	var p: Dictionary = Reloaded.progress()
	for i in range(act * 6, mini(act * 6 + 6, RlEngine.MISSIONS.size())):
		var md: Dictionary = RlEngine.MISSIONS[i]
		var b := Button.new()
		var open: bool = i < int(p.unlocked) or _review
		var best: int = int(p.best[i]) if not _review else 640 + i * 90
		var stars: int = int(p.stars[i]) if not _review else i % 3 + 1
		b.text = ("%d · " % (i + 1)) + tr(md.name) + ("" if open else "  🔒")
		if open and stars > 0:
			b.text += "  " + "★".repeat(stars)   # one star Easy, two Normal, three Hard
		if open and best > 0:
			b.text += "  ·  " + tr("Best: %d") % best
		b.disabled = not open
		b.custom_minimum_size = Vector2(0, 48)
		b.add_theme_font_size_override("font_size", 20 if grid.columns == 2 and size.x < 1100.0 else 25)   # text size 1.4 sideways
		b.pressed.connect(_pick_mission.bind(i, parts[0]))
		Result.bare(b, MISSION_COLORS[i], HORIZONTAL_ALIGNMENT_LEFT)   # §19f: rows of text, no box each
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 0)
		cell.add_child(b)
		var how := MarginContainer.new()
		how.add_theme_constant_override("margin_left", 14)
		how.add_child(HomeKit.label(tr(MISSION_SUBS[i]), 14 if grid.columns == 2 and size.x < 1400.0 else 17, Color(1, 1, 1, 0.68), true))
		cell.add_child(how)
		grid.add_child(cell)

const DIFF_SUBS := [
	"★ The original battle. Automatic guns earn full coins.",
	"★★ New enemies, bigger waves, tougher bosses. Automatic guns earn less: your own shots pay best.",
	"★★★ Huge waves and furious bosses. Every shot counts.",
]

## Each mission's row in the colour of its own sky.
const MISSION_COLORS := [Color("ffb04a"), Color("ff8f6a"), Color("ffd76a"), Color("5ce8ff"), Color("9ab8ff"), Color("ff6a6a"),
	Color("ffc07a"), Color("cfeaff"), Color("ff8a4a"), Color("7fc4ff"), Color("ff9fb0"), Color("7dffd8")]
const MISSION_SUBS := [
	"Quiet farmland at dusk. One cannon, slow planes.",
	"A small old town. Money for 2 cannons, faster attacks, a fire crew.",
	"A city of lights. 3 cannons' worth, flak guns and flares.",
	"The neon metropolis: everything, little space, all-out war.",
	"Moonlit docks: fortified crane tops, gunships and a sky battleship.",
	"The capital under siege: every enemy at once and the Mothership.",
	"Oil tanks in the desert. Divers aim for your guns.",
	"A snowed-in valley. Armoured planes shrug off light shells.",
	"An erupting island. Aces weave past automatic guns.",
	"Runway lights in the dark. Hives burst into drones.",
	"Rockets ready to launch. Jammers silence your guns.",
	"The last lights still on. Everything comes, and the Leviathan.",
]

func _pick_mission(i: int, c: Control) -> void:
	home.close_card(c)
	home.play_now(_start_reloaded.bind(i))

func _start_reloaded(i: int) -> void:
	reloaded = true
	started = false
	_close_end()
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
	# return int(d.get("unlocked", 1)) * 100000 + mini(total, 99999)   # twelve missions' coins can pass 99,999
	return int(d.get("unlocked", 1)) * 1000000 + mini(total, 999999)


# ---------- screens for `hub.py boxes` / tools/shot.gd (never called by the game) ----------

var _review := false   # every mission open on the list, nothing saved

func review_missions() -> void:
	_review = true
	_open_missions()

func review_play() -> void:
	home.play_now(_start_reloaded.bind(3))
	rl.engine.coins = 900
	for i in 4:
		rl.engine.build(i, ["cannon", "auto", "flak", "sam"][i])
	rl.engine.build(rl.engine.n_ground, "tower")

## The wave under way, planes in the sky.
func review_wave() -> void:
	rl.panel.visible = false
	rl.engine.go()

func review_pad() -> void:
	rl._open_panel(5)

func review_roof() -> void:
	rl._open_panel(rl.engine.n_ground + 1)

func review_upgrade() -> void:
	rl._open_panel(0)

func review_win() -> void:
	rl.panel.visible = false
	rl.result_done = true
	rl.engine.state = "won"
	rl._win_card(3, 164, true)

func review_lose() -> void:
	rl.result_done = true
	rl.engine.state = "lost"
	rl._lose_card()

func review_classic() -> void:
	home.play_now(_new_classic)

func review_over() -> void:
	started = false
	_show_end(tr("The last city has fallen.") + "\n" + tr("Score: %d") % 4275 + "   ·   " + tr("Wave %d") % 6)

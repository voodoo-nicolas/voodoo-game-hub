extends Control

## Road Rage: 3D kart racing with items. Six karts, six tracks in two cups, held sideways.
## The race itself is road_rage_engine.gd (pure logic); road_rage_world.gd shows it in a
## SubViewport; this script owns the modes, the controls, the HUD, sounds, saving and stats.
## Modes: Grand Prix (a cup of 3 races for points), Single Race, Time Trial (alone, three
## nitros, best time kept per track) and 2 Players (split screen, one device).
## Controls, one player: the shared Pad (stick + GAS / BRAKE / DRIFT / ITEM) or the keyboard
## (A D or arrows steer, W / Up gas, S / Down brake, Space drift, E item). Two players: each half
## of the screen has its own steer / drift / item buttons and the karts accelerate by themselves;
## on a keyboard P1 = W A S D + Left Shift + E, P2 = arrows + Right Shift + Enter.
## Menus: carousel standard, stock tier (road_rage_carousel.gd, games/road_rage/MENU_MAP.md).
## Landing layout: the carousel Landing (MENU_STYLES: the last two new games used S1 and S11).
## Saving: only a Grand Prix is kept, between its races (a race lasts about a minute and a half).

const Eng = preload("res://scripts/games/road_rage/road_rage_engine.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const World = preload("res://scripts/games/road_rage/road_rage_world.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Carousel = preload("res://scripts/games/road_rage/road_rage_carousel.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/road_rage/home_kit.gd")
const SoundLib = preload("res://scripts/games/road_rage/sound_lib.gd")
## How to Play + stats. Not preloaded: older apps may not have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const HELP := preload("res://scripts/games/road_rage/road_rage_help.gd")
const SAVE_PATH := "user://road_rage_save.json"
const PREFS_PATH := "user://road_rage_prefs.json"
const RED := Color("ff3b30")
const GOLD := Color("ffd23f")
const GO := Color("2bd46a")
const INK := Color("14121c")
const SPEED_NAMES := ["Easy", "Normal", "Hard"]
const COLOR_NAMES := ["Red", "Yellow", "Mint", "Blue", "Plum", "Grey"]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var world
var pad = null            # the shared Pad (one player)
var prefs := {"mode": "gp", "track": 0, "cup": 0, "speed": 1, "color": 0, "best": {}}
var mode := "gp"          # gp / race / trial / versus
var track_i := 0
var gp := {}              # {"cup", "race", "points": [6], "speed"}
var started := false
var racing := false
var over_shown := false
var skin := "classic"
var views: Array = []     # SubViewport x2
var boxes: Array = []     # SubViewportContainer x2
var huds: Array = []      # Hud x2
var touch: Array = []     # TouchPad x2
var pause_btn: Button
var result: Control
var engine_snd: AudioStreamPlayer
var use_prev := [false, false]
var _over_tw: Tween

func _ready() -> void:
	preload("res://scripts/games/road_rage/road_rage_i18n.gd").install(self)
	Orientation.lock_landscape()
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		for key in d:
			prefs[key] = d[key]
	if not prefs.has("auto_gas"):
		prefs["auto_gas"] = DisplayServer.is_touchscreen_available()
	_build_ui()
	_music("prepare", "techno", 0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, prefs)

# ---------- building ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := ColorRect.new()
	bg.color = INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gpu := RenderingServer.get_video_adapter_name()
	for i in 2:
		var vc := SubViewportContainer.new()
		vc.stretch = true
		vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vc)
		var v := SubViewport.new()
		v.own_world_3d = i == 0
		# MSAA loses the Vulkan device on older Adreno drivers (see mini_golf_3d_game.gd); weak
		# built-in Intel chips draw the 3D view smaller and smoothed instead.
		v.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in gpu and gpu.to_int() < 700) else Viewport.MSAA_2X
		if "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu):
			v.msaa_3d = Viewport.MSAA_DISABLED
			v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			v.scaling_3d_scale = 0.6
		vc.add_child(v)
		boxes.append(vc)
		views.append(v)
	world = World.new()
	views[0].add_child(world)
	views[1].world_3d = views[0].find_world_3d()
	for i in 2:
		var h := Hud.new()
		h.game = self
		h.player = i
		add_child(h)
		huds.append(h)
		var tp := TouchPad.new()
		tp.visible = false
		add_child(tp)
		touch.append(tp)
	if ResourceLoader.exists(PAD_PATH):
		pad = load(PAD_PATH).new()
		pad.default_layout = "stick_4"
		pad.allowed_layouts = ["stick_4", "dpad_4"]
		add_child(pad)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if pad.has_method("set_hidden"):
			pad.set_hidden("pause", true)
			pad.set_hidden("info", true)
		if pad.has_method("set_state"):
			pad.set_state("a", {"sub": tr("Gas").to_upper()})
			pad.set_state("b", {"sub": tr("Brake").to_upper()})
			pad.set_state("x", {"sub": tr("Drift").to_upper()})
			pad.set_state("y", {"sub": tr("Item").to_upper()})
		pad.visible = false
	pause_btn = Button.new()
	pause_btn.text = ""
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.custom_minimum_size = Vector2(84, 72)
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		pause_btn.add_theme_stylebox_override(st, none)
	pause_btn.draw.connect(_draw_pause)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pause_btn.offset_left = -42
	pause_btn.offset_right = 42
	pause_btn.offset_top = 24
	pause_btn.offset_bottom = 96
	result = ResultCard.new()
	result.game = self
	result.visible = false
	add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	engine_snd = AudioStreamPlayer.new()
	engine_snd.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	engine_snd.stream = _engine_loop()
	add_child(engine_snd)
	resized.connect(_layout_views)
	_layout_views()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_colors": [RED, GOLD, Color.WHITE],
		"landing_colors": [Color("1a0c10"), Color("3a1014")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"accent": RED,
		"subtitle": "Kart racing with items: drift, draft and fight your way to the front.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🏆  Grand Prix", "action": start_gp_last},
			{"text": "🏁  Single Race", "action": start.bind("race", -1)},
			{"text": "⏱  Time Trial", "action": start.bind("trial", -1)},
			{"text": "👥  2 Players", "action": start.bind("versus", -1), "multi": true},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _restart,
		"options": _options,
		"helps": [{"text": "🚀 Triple Nitro", "how": "Puts a Triple Nitro in your empty item slot.", "action": _help_nitro}],
		"board": "Wins",
		"board_note": "Races you finished first, in any mode against rivals.",
	})
	add_child(home)
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _layout_views() -> void:
	var two := mode == "versus" and started
	for i in 2:
		var on := i == 0 or two
		boxes[i].visible = on
		huds[i].visible = on and started and not over_shown
		for c in [boxes[i], huds[i], touch[i]]:
			c.anchor_left = 0.5 if (two and i == 1) else 0.0
			c.anchor_right = 0.5 if (two and i == 0) else 1.0
			c.anchor_top = 0.0
			c.anchor_bottom = 1.0
			c.offset_left = 2 if (two and i == 1) else 0
			c.offset_right = -2 if (two and i == 0) else 0
			c.offset_top = 0
			c.offset_bottom = 0
		touch[i].visible = on and started and not over_shown and (two or pad == null) and DisplayServer.is_touchscreen_available()
	if pad != null:
		pad.visible = started and not two and not over_shown

func _draw_pause() -> void:
	var c := pause_btn.size / 2.0
	for sx in [-1.0, 1.0]:
		var r := Rect2(c + Vector2(sx * 11.0 - 6.0, -17.0), Vector2(12.0, 34.0))
		pause_btn.draw_rect(r.grow(4.0), INK)
		pause_btn.draw_rect(r, GOLD if pause_btn.is_hovered() else Color.WHITE)

func _draw_home_logo(c: Control) -> void:
	Carousel.draw_flag(c, Rect2(c.size / 2.0 - Vector2(60, 60), Vector2(120, 120)), 0.0)

## The engine's hum: a short saw-ish loop, pitched by speed.
func _engine_loop() -> AudioStreamWAV:
	var rate := 22050
	var n := 2205   # 0.1 s = 9 cycles of 90 Hz
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var ph := fmod(float(i) * 90.0 / rate, 1.0)
		var v := (ph * 2.0 - 1.0) * 0.5 + sin(ph * TAU * 2.0) * 0.25 + sin(ph * TAU * 0.5) * 0.25
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 9000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w

# ---------- starting ----------

func start_gp_last() -> void:
	start_gp(int(prefs.cup))

func start_gp(cup: int) -> void:
	prefs.cup = clampi(cup, 0, Tracks.CUPS.size() - 1)
	gp = {"cup": int(prefs.cup), "race": 0, "points": [0, 0, 0, 0, 0, 0], "speed": int(prefs.speed)}
	_begin("gp", int(Tracks.CUPS[gp.cup].tracks[0]))
	_save_game()

## p_track -1 = the track picked last.
func start(p_mode: String, p_track: int) -> void:
	if p_track >= 0:
		prefs.track = clampi(p_track, 0, Tracks.count() - 1)
	_begin(p_mode, int(prefs.track))

func _begin(p_mode: String, p_track: int) -> void:
	mode = p_mode
	track_i = p_track
	prefs.mode = mode
	save_prefs()
	engine = Eng.new()
	var speed := int(gp.speed) if mode == "gp" else int(prefs.speed)
	engine.setup(track_i, 2 if mode == "versus" else 1, speed, mode == "trial")
	world.color_shift = int(prefs.color)
	world.set_skin(skin)
	world.load_race(engine)
	world.add_camera(0, null).make_current()
	if mode == "versus":
		world.add_camera(1, views[1]).make_current()
	started = true
	racing = true
	over_shown = false
	result.visible = false
	if _over_tw and _over_tw.is_valid():
		_over_tw.kill()
	for h in huds:
		h.reset()
	use_prev = [false, false]
	_layout_views()
	_music("play", "techno", track_i % 4)
	if info and info.has_method("level_start"):
		info.level_start("race")

func _restart() -> void:
	if not started:
		start_gp_last()
		return
	_begin(mode, track_i)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not d.has("points") or int(d.get("race", 9)) >= 3:
		start_gp_last()
		return
	gp = {"cup": clampi(int(d.get("cup", 0)), 0, Tracks.CUPS.size() - 1), "race": int(d.race), "points": [], "speed": clampi(int(d.get("speed", 1)), 0, 2)}
	for i in 6:
		gp.points.append(int(d.points[i]) if i < (d.points as Array).size() else 0)
	_begin("gp", int(Tracks.CUPS[gp.cup].tracks[gp.race]))

func _save_game() -> void:
	if not started or mode != "gp" or gp.is_empty() or int(gp.race) >= 3:
		return
	SaveUtil.write(SAVE_PATH, gp)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary):
		return ""
	return tr(str(Tracks.CUPS[clampi(int(d.get("cup", 0)), 0, 1)].name)) + "  " + tr("Race %d/3") % (int(d.get("race", 0)) + 1)

func _play_text() -> String:
	match str(prefs.mode):
		"gp":
			return tr(str(Tracks.CUPS[int(prefs.cup)].name))
		"versus":
			return tr("2 Players")
	return tr(str(Tracks.TRACKS[int(prefs.track)].name))

## PLAY on the Landing with no saved cup: whatever was played last.
func start_last() -> void:
	if str(prefs.mode) == "gp":
		start_gp_last()
	else:
		start(str(prefs.mode), -1)

func best_time(ti: int) -> float:
	return float((prefs.best as Dictionary).get(str(Tracks.TRACKS[ti].id), 0.0))

static func time_text(secs: float) -> String:
	return "%d:%05.2f" % [int(secs / 60.0), fmod(secs, 60.0)]

func ordinal(place: int) -> String:
	return tr(["%dst", "%dnd", "%drd", "%dth"][clampi(place - 1, 0, 3)]) % place

func kart_color(id: int) -> Color:
	return World.KART_COLORS[(id + int(prefs.color)) % World.KART_COLORS.size()]

func kart_name(id: int) -> String:
	if engine.kart(id).human:
		return tr("You") if mode != "versus" else tr("Player %d") % (id + 1)
	return Eng.NAMES[(id + int(prefs.color)) % Eng.NAMES.size()]

# ---------- every frame ----------

func _process(delta: float) -> void:
	if not started or engine == null or home == null or home.is_home_visible():
		if engine_snd.playing:
			engine_snd.stop()
		return
	var dt := minf(delta, 0.05)
	var steps := 2 if dt > 0.021 else 1
	for s in steps:
		for p in (2 if mode == "versus" else 1):
			_read_input(p)
		engine.step(dt / steps)
		_events()
	world.update(dt)
	_engine_sound()
	if Input.is_action_just_pressed("pad_pause") if InputMap.has_action("pad_pause") else false:
		_on_pause()

func _key(code: int) -> bool:
	return Input.is_physical_key_pressed(code)

func _read_input(p: int) -> void:
	var k = engine.kart(p)
	var steer := 0.0
	var gas := false
	var brake := false
	var drift := false
	var use := false
	if mode == "versus":
		if p == 0:
			steer = float(_key(KEY_D)) - float(_key(KEY_A))
			gas = _key(KEY_W)
			brake = _key(KEY_S)
			drift = _left_shift
			use = _key(KEY_E)
		else:
			steer = float(_key(KEY_RIGHT)) - float(_key(KEY_LEFT))
			gas = _key(KEY_UP)
			brake = _key(KEY_DOWN)
			drift = _right_shift
			use = _key(KEY_ENTER) or _key(KEY_KP_ENTER)
	else:
		steer = float(_key(KEY_RIGHT)) - float(_key(KEY_LEFT))
		gas = _key(KEY_UP)
		brake = _key(KEY_DOWN)
		drift = _key(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)
		use = _key(KEY_E) or _key(KEY_ENTER) or _key(KEY_CTRL)
		if pad != null and pad.visible:
			var v: Vector2 = pad.get_vector("move")
			steer += v.x
			gas = gas or pad.is_down("a") or v.y < -0.6
			brake = brake or pad.is_down("b") or v.y > 0.6
			drift = drift or pad.is_down("x")
			use = use or pad.is_down("y")
	var tp: TouchPad = touch[p]
	var auto := bool(prefs.auto_gas)
	if tp.visible:
		steer += float(tp.down("right")) - float(tp.down("left"))
		drift = drift or tp.down("drift")
		use = use or tp.down("item")
		gas = gas or tp.down("drift") or tp.down("item") or tp.down("left") or tp.down("right") if engine.t < 0.0 else gas
		auto = true
	if auto and engine.t >= 0.0 and not brake:
		gas = true
	k.in_steer = clampf(steer, -1.0, 1.0)
	k.in_gas = gas
	k.in_brake = brake
	k.in_drift = drift
	if use and not use_prev[p]:
		k.in_use = true
	use_prev[p] = use

var _right_shift := false
var _left_shift := false

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.keycode == KEY_SHIFT:
		if e.location == KEY_LOCATION_RIGHT:
			_right_shift = e.pressed
		else:
			_left_shift = e.pressed

func _engine_sound() -> void:
	var k = engine.kart(0)
	var s = get_node_or_null("/root/Settings")
	var extra = s.group_db("game") if (s and s.has_method("group_db")) else 0.0
	if extra == null or not racing or k.finished or get_node_or_null("/root/Sfx") == null:
		if engine_snd.playing:
			engine_snd.stop()
		return
	engine_snd.volume_db = -22.0 + float(extra)
	engine_snd.pitch_scale = clampf(0.55 + 1.3 * absf(k.f) / k.top, 0.4, 2.6)
	if not engine_snd.playing:
		engine_snd.play()

func _events() -> void:
	for ev in engine.events:
		var who := int(ev[1])
		var mine: bool = who >= 0 and engine.kart(who).human
		var h: Hud = huds[who] if (mine and who < 2) else null
		match str(ev[0]):
			"count":
				_sfx("tick")
			"go":
				_sfx("notify")
			"rocket":
				if h:
					h.say(tr("ROCKET START!"), GOLD)
					_sfx("whoosh")
					_stat("Rocket starts")
			"burnout":
				if h:
					h.say(tr("WHEELSPIN!"), RED)
					_sfx("invalid")
			"turbo":
				if h:
					h.say([tr("MINI-TURBO!"), tr("SUPER TURBO!"), tr("ULTRA TURBO!")][int(ev[2]) - 1], World.TURBO_COLORS[int(ev[2]) - 1])
					_sfx("whoosh")
					_stat("Mini-turbos")
			"charge":
				if h:
					_sfx("tick")
			"slip":
				if h:
					h.say(tr("SLIPSTREAM!"), Color("9be8ff"))
					_sfx("whoosh")
			"pad":
				if h:
					_sfx("whoosh")
			"box":
				if h:
					SoundLib.play(self, "reward/coin_plingy", -6.0)
			"item":
				if h:
					SoundLib.play(self, "reward/powerup", -6.0)
			"use":
				var it := int(ev[2])
				if it == Eng.STORM:
					SoundLib.play(self, "scifi/low_frequency_explosion", -2.0)
					for hh in huds:
						hh.flash = 1.0
				elif h:
					if it in [Eng.SEEKER, Eng.BOUNCER, Eng.SKYFALL]:
						SoundLib.play(self, "scifi/laser_small", -6.0)
					elif it in [Eng.NITRO, Eng.TRIPLE]:
						_sfx("whoosh")
					else:
						_sfx("powerup")
			"spin", "flip":
				if h:
					h.say(tr("OUCH!"), RED)
					SoundLib.play(self, "scifi/explosion_crunch", -5.0)
				var by := int(ev[2])
				if by >= 0 and by < 2 and by != who and engine.kart(by).human:
					huds[by].say(tr("HIT!"), GO)
					_sfx("hit")
					_stat("Hits landed")
			"shield_pop":
				if h:
					h.say(tr("BLOCKED!"), Color("9be8ff"))
					_sfx("pickup")
			"wall", "bump":
				if h:
					SoundLib.play(self, "impact/metal_medium", -10.0)
			"fall":
				if h:
					_sfx("lose")
			"lap":
				if h:
					var lap := int(ev[2])
					h.say(tr("FINAL LAP!") if lap == engine.laps else tr("LAP %d/%d") % [lap, engine.laps], GOLD)
					_sfx("notify")
			"finish":
				if h:
					h.say(tr("FINISH!"), GOLD)
					_sfx("win" if engine.kart(who).place <= 3 else "draw")
			"blast":
				world.blast(ev[2][0], float(ev[2][1]))
				SoundLib.play(self, "scifi/explosion_crunch", -3.0)
			"over":
				racing = false
				_over_tw = create_tween()
				_over_tw.tween_interval(2.2)
				_over_tw.tween_callback(_show_result)
	engine.events.clear()

# ---------- the end of a race ----------

func _stat(key: String) -> void:
	if info:
		info.add(key)

func _show_result() -> void:
	if over_shown:
		return
	over_shown = true
	var order: Array = engine.results()
	var me = engine.kart(0)
	var lines: Array = []
	var head := tr(str(engine.track.name))
	var next_text := tr("RACE AGAIN")
	var note := ""
	if mode == "trial":
		var secs: float = me.finish_time
		var old := best_time(track_i)
		if old <= 0.0 or secs < old:
			prefs.best[str(engine.track.id)] = secs
			save_prefs()
			note = tr("NEW BEST!")
			_sfx("record")
		lines.append({"place": 1, "id": 0, "text": time_text(secs)})
		if old > 0.0:
			lines.append({"place": 0, "id": -1, "text": tr("Best %s") % time_text(minf(old, secs))})
		_stat("Time trials")
	else:
		for i in order.size():
			var k = engine.kart(order[i])
			var txt := time_text(k.finish_time) if k.finished else "-"
			if mode == "gp":
				gp.points[order[i]] = int(gp.points[order[i]]) + int(Eng.GP_POINTS[i])
				txt = "+%d" % int(Eng.GP_POINTS[i])
			lines.append({"place": i + 1, "id": order[i], "text": txt})
		if mode != "versus":
			_stat("Races")
			if me.place <= 3:
				_stat("Podiums")
			if info:
				info.result("win" if me.place == 1 else "loss")   # counts "Wins" itself
		else:
			_stat("2-player races")
	if mode == "gp":
		gp.race = int(gp.race) + 1
		if int(gp.race) < 3:
			next_text = tr("NEXT RACE")
			_save_game()
		else:
			# the cup is over: the table by points
			SaveUtil.delete(SAVE_PATH)
			var ids := [0, 1, 2, 3, 4, 5]
			ids.sort_custom(func(a, b): return int(gp.points[a]) > int(gp.points[b]) or (int(gp.points[a]) == int(gp.points[b]) and a < b))
			lines.clear()
			for i in ids.size():
				lines.append({"place": i + 1, "id": ids[i], "text": tr("%d pts") % int(gp.points[ids[i]])})
			head = tr(str(Tracks.CUPS[int(gp.cup)].name))
			var rank := ids.find(0) + 1
			note = [tr("GOLD TROPHY!"), tr("SILVER TROPHY!"), tr("BRONZE TROPHY!")][rank - 1] if rank <= 3 else ""
			if rank == 1:
				_stat("Cups won")
			_sfx("win" if rank <= 3 else "draw")
			next_text = tr("Done").to_upper()
	result.show_lines(head, note, lines, next_text)
	_layout_views()

## The result card's green button.
func on_next() -> void:
	result.visible = false
	if mode == "gp":
		if int(gp.race) >= 3:
			home.go_home()
			return
		_begin("gp", int(Tracks.CUPS[int(gp.cup)].tracks[int(gp.race)]))
		return
	_begin(mode, track_i)

func on_result_home() -> void:
	home.go_home()

# ---------- pause, options, helps, skins ----------

func _on_pause() -> void:
	if not started or result.visible:
		return
	if pad != null and pad.has_method("release_all"):
		pad.release_all()
	_save_game()
	home.pause()

func _options(body: VBoxContainer) -> void:
	body.add_child(home.section(tr("Speed class")))
	body.add_child(home.choice_row(SPEED_NAMES, int(prefs.speed), _pick.bind("speed")))
	body.add_child(home.section(tr("Accelerate by itself")))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.auto_gas) else 1, _pick_auto))
	body.add_child(home.section(tr("Kart colour")))
	body.add_child(home.choice_row(COLOR_NAMES, int(prefs.color), _pick.bind("color")))

func _pick(i: int, key: String) -> void:
	prefs[key] = i
	save_prefs()

func _pick_auto(i: int) -> void:
	prefs.auto_gas = i == 0
	save_prefs()

## 🚀 help: a Triple Nitro in an empty item slot.
func _help_nitro() -> bool:
	if not racing or engine == null or engine.t < 0.0:
		return false
	var k = engine.kart(0)
	if k.item >= 0 or k.roul > 0.0 or k.finished:
		return false
	k.item = Eng.TRIPLE
	k.item_n = 3
	return true

## Classic: each track by day (or its own night). Voodoo: every track at a witching hour, skull
## helmets, green neon.
func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_skin(skin)
		if started and engine != null:
			world.add_camera(0, null).make_current()
			if mode == "versus":
				world.add_camera(1, views[1]).make_current()

func _current_skin() -> String:
	return skin

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if what == "play":
		m.play(style, self, index, fade)
	elif what == "prepare" and m.has_method("prepare"):
		m.prepare(style, index)

# ---------- for screenshots and reviews (tools/shot.gd "call:review_..."), after PLAY ----------

## The computer drives every kart (yours too), so a shot shows a race in full swing.
func review_play() -> void:
	home.play_now(start_last)

func review_auto() -> void:
	if engine != null:
		for k in engine.karts:
			k.human = false

func review_next_track() -> void:
	_begin("race", (track_i + 1) % Tracks.count())
	engine.t = -0.2
	review_auto()

func review_versus() -> void:
	_begin("versus", track_i)
	engine.t = -0.2
	review_auto()

func review_rage() -> void:
	var k = engine.kart(0)
	k.item = Eng.RAGE
	k.item_n = 1
	k.in_use = true

func review_items() -> void:
	for i in engine.karts.size():
		var k = engine.kart(i)
		k.item = [Eng.SEEKER, Eng.OIL, Eng.SHIELD, Eng.BOUNCER, Eng.DECOY, Eng.SKYFALL][i % 6]
		k.item_n = 1
		k.in_use = true

func review_finish() -> void:
	for k in engine.karts:
		k.prog = float(engine.laps * int(engine.track.n) - 3)

# ---------- item pictures (HUD, How to Play) ----------

static func draw_item(c: CanvasItem, item: int, r: Rect2) -> void:
	var o := r.get_center()
	var s := minf(r.size.x, r.size.y) / 2.0
	match item:
		Eng.NITRO, Eng.TRIPLE:
			var n := 3 if item == Eng.TRIPLE else 1
			for i in n:
				var x := o.x + (i - (n - 1) / 2.0) * s * 0.6
				c.draw_rect(Rect2(x - s * 0.22, o.y - s * 0.5, s * 0.44, s * 1.1), Color("3aa0ff"))
				c.draw_rect(Rect2(x - s * 0.12, o.y - s * 0.72, s * 0.24, s * 0.22), Color("d9d9de"))
				c.draw_rect(Rect2(x - s * 0.22, o.y - s * 0.1, s * 0.44, s * 0.22), GOLD)
		Eng.SEEKER:
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(-s * 0.7, s * 0.5), o + Vector2(-s * 0.35, s * 0.85), o + Vector2(s * 0.55, -s * 0.1), o + Vector2(s * 0.2, -s * 0.45)]), Color("e23b2e"))
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(s * 0.2, -s * 0.45), o + Vector2(s * 0.55, -s * 0.1), o + Vector2(s * 0.85, -s * 0.8)]), Color("f4f4f4"))
		Eng.BOUNCER:
			c.draw_circle(o, s * 0.75, Color("ff7a1a"))
			c.draw_rect(Rect2(o.x - s * 0.75, o.y - s * 0.14, s * 1.5, s * 0.28), Color("1d1d24"))
		Eng.OIL:
			c.draw_circle(o + Vector2(0, s * 0.2), s * 0.6, Color("0c0c12"))
			c.draw_circle(o + Vector2(s * 0.4, s * 0.35), s * 0.38, Color("0c0c12"))
			c.draw_circle(o + Vector2(-s * 0.2, s * 0.05), s * 0.14, Color("5a5a7a"))
		Eng.DECOY:
			c.draw_rect(Rect2(o - Vector2(s, s) * 0.62, Vector2(s, s) * 1.24), Color("e2334f"))
			c.draw_rect(Rect2(o - Vector2(s, s) * 0.62, Vector2(s, s) * 1.24), Color.WHITE, false, 3.0)
			c.draw_rect(Rect2(o.x - s * 0.08, o.y - s * 0.38, s * 0.16, s * 0.45), Color.WHITE)
			c.draw_rect(Rect2(o.x - s * 0.08, o.y + s * 0.2, s * 0.16, s * 0.16), Color.WHITE)
		Eng.SHIELD:
			c.draw_arc(o, s * 0.7, 0.0, TAU, 28, Color("6be3ff"), s * 0.16)
			c.draw_circle(o + Vector2(-s * 0.25, -s * 0.25), s * 0.14, Color(1, 1, 1, 0.9))
		Eng.RAGE:
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0 - PI / 2.0
				pts.append(o + Vector2(cos(a), sin(a)) * s * (0.9 if i % 2 == 0 else 0.5))
			c.draw_colored_polygon(pts, Color("ff2a1a"))
			c.draw_rect(Rect2(o.x - s * 0.09, o.y - s * 0.4, s * 0.18, s * 0.5), Color.WHITE)
			c.draw_rect(Rect2(o.x - s * 0.09, o.y + s * 0.2, s * 0.18, s * 0.18), Color.WHITE)
		Eng.STORM:
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(s * 0.2, -s * 0.9), o + Vector2(-s * 0.5, s * 0.1), o + Vector2(-s * 0.05, s * 0.1), o + Vector2(-s * 0.25, s * 0.9), o + Vector2(s * 0.5, -s * 0.15), o + Vector2(s * 0.05, -s * 0.15)]), GOLD)
		Eng.SKYFALL:
			c.draw_circle(o + Vector2(0, s * 0.2), s * 0.55, Color("2a2d44"))
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(-s * 0.4, -s * 0.3), o + Vector2(s * 0.4, -s * 0.3), o + Vector2(0, -s * 0.9)]), Color("e23b2e"))
			c.draw_rect(Rect2(o.x - s * 0.3, o.y + s * 0.1, s * 0.6, s * 0.14), Color("e23b2e"))

# ---------- the HUD of one player's view (bare text and shapes, one box: the item slot) ----------

class Hud extends Control:
	var game
	var player := 0
	var msg := ""
	var msg_col := Color.WHITE
	var msg_t := 0.0
	var flash := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func reset() -> void:
		msg = ""
		msg_t = 0.0
		flash = 0.0

	func say(text: String, col: Color) -> void:
		msg = text
		msg_col = col
		msg_t = 1.6

	func _process(d: float) -> void:
		if visible:
			msg_t = maxf(0.0, msg_t - d)
			flash = maxf(0.0, flash - d * 2.0)
			queue_redraw()

	func _text(at: Vector2, txt: String, fs: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
		var font := get_theme_default_font()
		draw_string_outline(font, at, txt, align, w, fs, maxi(6, fs / 5), Color(0.06, 0.05, 0.1))
		draw_string(font, at, txt, align, w, fs, col)

	func _draw() -> void:
		var e = game.engine
		if e == null or player >= e.karts.size():
			return
		var k = e.kart(player)
		var s := size
		var u := clampf(minf(s.x / 900.0, s.y / 620.0), 0.6, 1.5)
		var top := 30.0
		# speed lines while boosting
		if (k.boost_t > 0.0 or k.rage_t > 0.0) and k.fall_t <= 0.0:
			var lines := PackedVector2Array()
			var c := s / 2.0
			for i in 18:
				var a := TAU * i / 18.0 + sin(game.world.clock * 31.0 + i) * 0.2
				var dir := Vector2(cos(a), sin(a))
				lines.append(c + dir * s.length() * 0.38)
				lines.append(c + dir * s.length() * 0.62)
			draw_multiline(lines, Color(1, 1, 1, 0.35) if k.rage_t <= 0.0 else Color(1, 0.3, 0.2, 0.5), 3.0)
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 0.8, flash * 0.6))
		# lap and clock
		var lap := clampi(e.lap_of(k) + 1, 1, e.laps)
		_text(Vector2(22, top + 34 * u), tr("LAP %d/%d") % [lap, e.laps], int(34 * u), Color.WHITE)
		var clock: float = k.finish_time if k.finished else maxf(e.t, 0.0)
		_text(Vector2(0, top + 34 * u), game.time_text(clock), int(30 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, s.x - 22)
		if e.time_trial and game.best_time(game.track_i) > 0.0:
			_text(Vector2(0, top + 66 * u), tr("Best %s") % game.time_text(game.best_time(game.track_i)), int(20 * u), GOLD, HORIZONTAL_ALIGNMENT_RIGHT, s.x - 22)
		# the item slot (sits beside the pause bars: left of centre)
		var side := 92.0 * u
		var slot := Rect2(s.x / 2.0 - side - (60.0 if game.mode != "versus" else -8.0 - side * 0.0), top, side, side)
		if game.mode == "versus":
			slot.position.x = s.x / 2.0 - side / 2.0
			slot.position.y = top + 40.0 * u
		draw_rect(slot, Color(0.05, 0.04, 0.1, 0.55))
		draw_rect(slot, Color.WHITE if k.item >= 0 else Color(1, 1, 1, 0.45), false, 4.0)
		if k.roul > 0.0:
			game.draw_item(self, int(k.roul * 14.0) % Eng.ITEM_NAMES.size(), slot.grow(-12.0 * u))
		elif k.item >= 0:
			game.draw_item(self, k.item, slot.grow(-12.0 * u))
			if k.item == Eng.TRIPLE and k.item_n < 3:
				_text(slot.position + Vector2(6, side - 8), "x%d" % k.item_n, int(24 * u), GOLD)
		# place, bottom left (above the stick's reach in the corner: the middle-left edge)
		if not e.time_trial:
			_text(Vector2(22, s.y * 0.42), game.ordinal(k.place), int(64 * u), [GOLD, Color("dfe6ee"), Color("e0a060"), Color.WHITE, Color.WHITE, Color.WHITE][clampi(k.place - 1, 0, 5)])
		_text(Vector2(22, s.y * 0.42 + 34 * u), "%d km/h" % int(absf(k.f) * 6.0), int(22 * u), Color(1, 1, 1, 0.85))
		# drift charge
		if k.drift != 0:
			var bw := 190.0 * u
			var lv: int = k.turbo_level()
			var lo: float = 0.0 if lv == 0 else Eng.DRIFT_LEVELS[lv - 1]
			var hi: float = Eng.DRIFT_LEVELS[mini(lv, 2)]
			var fill := 1.0 if lv >= 3 else clampf((k.charge - lo) / (hi - lo), 0.0, 1.0)
			var bar := Rect2(s.x / 2.0 - bw / 2.0, s.y * 0.8, bw, 12.0 * u)
			draw_rect(bar.grow(3.0), Color(0, 0, 0, 0.6))
			if lv > 0:
				draw_rect(bar, World.TURBO_COLORS[lv - 1].darkened(0.35))
			draw_rect(Rect2(bar.position, Vector2(bw * fill, bar.size.y)), World.TURBO_COLORS[mini(lv, 2)])
		if k.drafting:
			_text(Vector2(0, s.y * 0.76), tr("Slipstream").to_upper(), int(20 * u), Color(0.6, 0.9, 1.0, 0.6 + 0.4 * sin(game.world.clock * 12.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		# the map, right edge
		var ms := 150.0 * u
		var mo := Vector2(s.x - ms - 18.0, s.y * 0.3)
		var tr_: Dictionary = e.track
		if not has_meta("map") or get_meta("map_id") != tr_.id:
			var lo2 := Vector2(INF, INF)
			var hi2 := Vector2(-INF, -INF)
			for p in tr_.pos:
				lo2 = lo2.min(Vector2(p.x, p.z))
				hi2 = hi2.max(Vector2(p.x, p.z))
			set_meta("map", [lo2, hi2])
			set_meta("map_id", tr_.id)
		var box: Array = get_meta("map")
		var span: Vector2 = box[1] - box[0]
		var sc := ms / maxf(span.x, span.y)
		var pts := PackedVector2Array()
		for i in range(0, tr_.n, 3):
			var p: Vector3 = tr_.pos[i]
			pts.append(mo + (Vector2(p.x, p.z) - box[0]) * sc)
		pts.append(pts[0])
		draw_polyline(pts, Color(0, 0, 0, 0.55), 8.0 * u)
		draw_polyline(pts, Color(1, 1, 1, 0.85), 4.0 * u)
		for o in e.karts:
			var mp: Vector2 = mo + (o.pos - box[0]) * sc
			var r := (7.0 if o.id == player else 4.5) * u
			if o.id == player:
				draw_rect(Rect2(mp - Vector2(r, r) - Vector2(2, 2), Vector2(r, r) * 2.0 + Vector2(4, 4)), Color.WHITE)
			draw_rect(Rect2(mp - Vector2(r, r), Vector2(r, r) * 2.0), game.kart_color(o.id))
		# the lights, messages
		if e.t < 0.0 and e.t > -3.0:
			_text(Vector2(0, s.y * 0.42), str(int(ceil(-e.t))), int(130 * u), [RED, RED, GOLD][clampi(3 - int(ceil(-e.t)), 0, 2)], HORIZONTAL_ALIGNMENT_CENTER, s.x)
		elif e.t >= 0.0 and e.t < 0.9:
			_text(Vector2(0, s.y * 0.42), tr("GO!"), int(130 * u), GO, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		elif k.wrong_t > 1.0 and int(game.world.clock * 4.0) % 2 == 0:
			_text(Vector2(0, s.y * 0.4), tr("WRONG WAY"), int(60 * u), RED, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		elif msg_t > 0.0:
			_text(Vector2(0, s.y * 0.3), msg, int(52 * u), Color(msg_col, clampf(msg_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		if k.finished and not game.result.visible and not e.time_trial:
			_text(Vector2(0, s.y * 0.6), game.ordinal(k.place), int(110 * u), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)

# ---------- touch buttons for one half of a split screen ----------

class TouchPad extends Control:
	const ZONES := {"left": Rect2(0.0, 0.7, 0.19, 0.3), "right": Rect2(0.19, 0.7, 0.19, 0.3), "drift": Rect2(0.6, 0.7, 0.2, 0.3), "item": Rect2(0.8, 0.7, 0.2, 0.3)}
	var fingers := {}   # touch index -> zone

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func down(zone: String) -> bool:
		return visible and zone in fingers.values()

	func _zone_at(p: Vector2) -> String:
		var local := (p - global_position) / size
		for z in ZONES:
			if (ZONES[z] as Rect2).has_point(local):
				return z
		return ""

	func _input(e: InputEvent) -> void:
		if not visible:
			fingers.clear()
			return
		if e is InputEventScreenTouch:
			if e.pressed:
				var z := _zone_at(e.position)
				if z != "":
					fingers[e.index] = z
			else:
				fingers.erase(e.index)
			queue_redraw()
		elif e is InputEventScreenDrag and fingers.has(e.index):
			var z := _zone_at(e.position)
			if z in ["left", "right"] and fingers[e.index] in ["left", "right"]:
				fingers[e.index] = z
				queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PAUSED or what == NOTIFICATION_VISIBILITY_CHANGED:
			fingers.clear()

	func _draw() -> void:
		var font := get_theme_default_font()
		for z in ZONES:
			var r := Rect2((ZONES[z] as Rect2).position * size, (ZONES[z] as Rect2).size * size).grow(-8.0)
			var on := down(z)
			draw_rect(r, Color(1, 1, 1, 0.3 if on else 0.12))
			draw_rect(r, Color(1, 1, 1, 0.5), false, 3.0)
			var word := {"left": "<", "right": ">", "drift": tr("Drift").to_upper(), "item": tr("Item").to_upper()}[z] as String
			var fs := int(minf(r.size.y * 0.3, r.size.x * 0.24)) if word.length() > 1 else int(r.size.y * 0.5)
			draw_string(font, r.position + Vector2(0, r.size.y / 2.0 + fs * 0.35), word, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, 0.85))

# ---------- the result card: bare rows, one green button ----------

class ResultCard extends Control:
	var game
	var head := ""
	var note := ""
	var lines: Array = []
	var next_btn: Button
	var home_btn: Button

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		next_btn = Button.new()
		next_btn.focus_mode = Control.FOCUS_NONE
		next_btn.add_theme_font_size_override("font_size", 38)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = GO if st != "pressed" else GO.darkened(0.2)
			sb.set_corner_radius_all(48)
			next_btn.add_theme_stylebox_override(st, sb)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			next_btn.add_theme_color_override(key, INK)
		next_btn.pressed.connect(game.on_next)
		add_child(next_btn)
		home_btn = Button.new()
		home_btn.text = "🏠 " + tr("Home")
		home_btn.focus_mode = Control.FOCUS_NONE
		home_btn.add_theme_font_size_override("font_size", 30)
		var none := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus"]:
			home_btn.add_theme_stylebox_override(st, none)
		home_btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		home_btn.add_theme_constant_override("outline_size", 8)
		home_btn.pressed.connect(game.on_result_home)
		add_child(home_btn)
		resized.connect(_place)

	func show_lines(p_head: String, p_note: String, p_lines: Array, next_text: String) -> void:
		head = p_head
		note = p_note
		lines = p_lines
		next_btn.text = next_text
		visible = true
		_place()
		queue_redraw()

	func _place() -> void:
		if next_btn == null:
			return
		var w := minf(size.x * 0.34, 420.0)
		next_btn.position = Vector2(size.x * 0.72 - w / 2.0, size.y * 0.52)
		next_btn.size = Vector2(w, 96)
		home_btn.position = Vector2(size.x * 0.72 - w / 2.0, size.y * 0.52 + 120.0)
		home_btn.size = Vector2(w, 72)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.08, 0.72))
		var font := get_theme_default_font()
		var u := clampf(size.y / 720.0, 0.6, 1.4)
		var x0 := size.x * 0.08
		draw_string(font, Vector2(x0, size.y * 0.16), head, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.84, int(58 * u), GOLD)
		if note != "":
			draw_string(font, Vector2(size.x * 0.52, size.y * 0.4), note, HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.4, int(40 * u), GOLD)
		var row := minf(size.y * 0.105, 78.0)
		var y := size.y * 0.28
		for l in lines:
			var fs := int(row * 0.5)
			if int(l.id) >= 0:
				var mine: bool = game.engine.kart(int(l.id)).human
				draw_string(font, Vector2(x0, y), str(int(l.place)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
				draw_rect(Rect2(x0 + fs * 1.1, y - fs * 0.75, fs * 0.8, fs * 0.8), game.kart_color(int(l.id)))
				draw_string(font, Vector2(x0 + fs * 2.3, y), game.kart_name(int(l.id)), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.22, fs, GOLD if mine else Color.WHITE)
				draw_string(font, Vector2(x0 + size.x * 0.26, y), str(l.text), HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.14, fs, GOLD if mine else Color.WHITE)
			else:
				draw_string(font, Vector2(x0, y), str(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.8))
			y += row

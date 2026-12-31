extends Control

## Deadly Divas (id sniper_shot): a duel between two women with rifles, one on each shore. Three shots for you, three for her,
## back and forth; what you hide behind breaks and never comes back. First one down loses.
## Rules: sniper_shot_engine.gd (pure logic). 3D: sniper_shot_world.gd + sniper_shot_woman.gd. Lists (women,
## rifles, gear, places, rivals): sniper_shot_data.gd. What is kept: sniper_shot_progress.gd. This script owns
## the turn flow, the controls, the computer's nerves, the HUD, sounds and online.
## Modes: the Ladder (12 computer rivals, each better than the last), Quick Duel (Easy / Normal / Hard) and
## Online (a friend, by room code; the shared OnlineTable). Rivals of the computer are called what they are.
## Controls: the shared Pad (stick + A B) and dragging anywhere to aim; keys: A D / arrows, W S, Space, Z.
## With a mouse (owner 2026-12-25): once a real mouse has moved, your shot holds the pointer and the mouse
## aims; left button fires, right button or the wheel zooms, Esc pauses. Off under Options (Mouse aim).
## Upright only: she stands tall and the far shore is above her; a wide window shows more of the shore.
## Menus: carousel standard, stock tier (sniper_shot_carousel.gd, games/sniper_shot/MENU_MAP.md).
## Landing layout: the carousel Landing over a live 3D picture of your sniper on her step.

const Eng = preload("res://scripts/games/sniper_shot/sniper_shot_engine.gd")
const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")
const World = preload("res://scripts/games/sniper_shot/sniper_shot_world.gd")
const Progress = preload("res://scripts/games/sniper_shot/sniper_shot_progress.gd")
const Carousel = preload("res://scripts/games/sniper_shot/sniper_shot_carousel.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/sniper_shot/home_kit.gd")
const SoundLib = preload("res://scripts/games/sniper_shot/sound_lib.gd")
const HELP := preload("res://scripts/games/sniper_shot/sniper_shot_help.gd")
## Not preloaded: older apps may not have them.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const ONLINE_TABLE_PATH := "res://scripts/common/online_table.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
const SAVE_PATH := "user://sniper_shot_save.json"
const PREFS_PATH := "user://sniper_shot_prefs.json"
const NET_SEND_SEC := 0.12

const RED := Color("ff4a3d")
const GOLD := Color("ffc93a")
const GO := Color("2bd46a")
const SKY := Color("5fd0ff")
const INK := Color("0d1220")
const DIFFS := ["Easy", "Normal", "Hard"]
const AIM_SPEEDS := [0.6, 1.0, 1.6]
const WIDE_H := 15.0             # metres of the far shore on the screen's height, scope down
const ONLINE_RIFLE := {"dmg": 25.0, "sway": 0.85, "zoom": 6.0, "blast": 0.60}

var info = null
var home
var engine
var world
var view: SubViewport
var pad = null
var keys: Keys                   # on-screen keys for apps without the Pad
var cloud: Node = null
var progress
var prefs := {"mode": "ladder", "diff": 0, "arena": 0, "aim": 1, "film": true, "taught": false, "mouse": true}
var hud: Hud
var result: ResultCard
var pause_btn: Button
var skin := "classic"

var mode := "ladder"             # ladder / quick / online
var rung := 0                    # which rival of the Ladder
var skill := 0.2
var names := ["", ""]
var looks := [{}, {}]
var rifles := [{}, {}]
var started := false
var phase := ""                  # banner / shoot / hide / fly / after / over
var phase_t := 0.0
var left := 0.0                  # seconds left in this turn
var aim := Vector2(0, 1.2)       # where the shooting side points (the cover plane)
var aim_v := Vector2.ZERO
var still := 0.0                 # how long the aim has rested: a calm hand sways less
var scoped := false
var cool := 0.0                  # the bolt: seconds until she can fire again
var kick := 0.0
var fly := {}                    # the bullet film: {r, shooter, u, shown}
var moving := [false, false]
var found := 0                   # coins picked up in this duel
var ai := {}
var rng := RandomNumberGenerator.new()
var _clock := 0.0
var _drag := false
var mouse_seen := false          # a real mouse has moved (a finger never moves without pressing)
var _held := false               # the pointer is held for aiming

# online
var tbl = null
var net_state := {}              # {"r", "arena", "first"}: the duel both phones are in
var net_look := {}
var _net_t := 0.0
var _net_aim := Vector2(0, 1.2)
var _gone := 0.0

func _ready() -> void:
	preload("res://scripts/games/sniper_shot/sniper_shot_i18n.gd").install(self)
	Orientation.lock_portrait()
	rng.randomize()
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		for k in d:
			prefs[k] = d[k]
	prefs.diff = clampi(int(prefs.diff), 0, 2)
	prefs.arena = clampi(int(prefs.arena), 0, Data.ARENAS.size() - 1)
	prefs.aim = clampi(int(prefs.aim), 0, 2)
	progress = Progress.new()
	progress.sub_check = Callable(HomeKit, "full_access")
	_build_ui()
	_music("prepare", "techno", 0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		_hold_mouse(false)

func save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, prefs)

func save_progress() -> void:
	progress.save()
	if cloud:
		cloud.saved()

func _on_cloud_progress() -> void:
	progress.reload()
	if home:
		home.refresh()

# ---------- building ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := ColorRect.new()
	bg.color = INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	setup_view(view)
	vc.add_child(view)
	world = World.new()
	view.add_child(world)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(PAD_PATH):
		pad = load(PAD_PATH).new()
		pad.default_layout = "stick_2"
		pad.allowed_layouts = ["stick_2"]
		add_child(pad)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if pad.has_method("set_hidden"):
			pad.set_hidden("pause", true)
			pad.set_hidden("info", true)
		pad.visible = false
	else:
		keys = Keys.new()
		keys.game = self
		add_child(keys)
		keys.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		keys.visible = false
	pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.focus_mode = Control.FOCUS_NONE
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		pause_btn.add_theme_stylebox_override(st, none)
	pause_btn.draw.connect(_draw_pause)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pause_btn.offset_left = -48
	pause_btn.offset_right = 48
	pause_btn.offset_top = 14
	pause_btn.offset_bottom = 110
	pause_btn.visible = false
	result = ResultCard.new()
	result.game = self
	result.visible = false
	add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("sniper_shot", Progress.PATH, Progress.score, _on_cloud_progress, Progress.merge)
		add_child(cloud)
	if ResourceLoader.exists(ONLINE_TABLE_PATH):
		tbl = load(ONLINE_TABLE_PATH).new("sniper_shot", "Deadly Divas", _online_state)
		tbl.process_mode = Node.PROCESS_MODE_ALWAYS   # the kit pauses the tree under Home and the pause menu
		add_child(tbl)
		tbl.started.connect(_on_table_started)
		tbl.remote_state.connect(_on_remote_state)
		tbl.remote_event.connect(_on_remote_event)
	home = HomeKit.new({
		"online": tbl,
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,   # STANDARDS §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_colors": [GOLD, RED, Color.WHITE],
		"landing_colors": [Color("10182c"), Color("2a1420")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"play_look": "bullet", "play_color": Color("d9a441"),  # STANDARDS §9.8a
		"accent": GOLD,
		"subtitle": "Three shots each. The cover breaks. One walks away.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🎯  The Ladder", "action": start_ladder.bind(-1)},
			{"text": "⚡  Quick Duel", "action": start_quick.bind(-1)},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _restart,
		"options": _options,
		"options_controls": _options_controls,
		"board": "Wins",
		"board_note": "Duels won, against the computer or a friend.",
	})
	add_child(home)
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

## The 3D settings for the player's graphics chip (also for the shop's own picture).
static func setup_view(v: SubViewport) -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	v.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers (see mini_golf_3d_game.gd); weak
	# built-in Intel chips draw the 3D view smaller and smoothed instead.
	v.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in gpu and gpu.to_int() < 700) else Viewport.MSAA_2X
	if World.is_weak(gpu):
		v.msaa_3d = Viewport.MSAA_DISABLED
		v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR      # sharpens while it enlarges
		v.fsr_sharpness = 0.3
		_fit_scale(v)
		v.size_changed.connect(_fit_scale.bind(v))

## A weak chip draws at most WEAK_PIXELS of 3D a frame, never less than 60% of the window's width.
const WEAK_PIXELS := 560000.0
static func _fit_scale(v: SubViewport) -> void:
	v.scaling_3d_scale = clampf(sqrt(WEAK_PIXELS / maxf(1.0, float(v.size.x) * v.size.y)), 0.6, 1.0)

func _draw_pause() -> void:
	var c := pause_btn.size / 2.0
	for sx in [-1.0, 1.0]:
		var r := Rect2(c + Vector2(sx * 11.0 - 6.0, -17.0), Vector2(12.0, 34.0))
		pause_btn.draw_rect(r.grow(4.0), Color(INK, 0.8))
		pause_btn.draw_rect(r, GOLD if pause_btn.is_hovered() else Color.WHITE)

func _draw_home_logo(c: Control) -> void:
	Carousel.draw_scope(c, c.size / 2.0, 58.0, 0.0)

func portrait() -> bool:
	return size.y > size.x

# ---------- starting a duel ----------

## The next rival of the Ladder (or one already beaten, for less).
func start_ladder(n: int = -1) -> void:
	rung = clampi(n if n >= 0 else int(progress.data.beaten), 0, Data.RIVALS.size() - 1)
	var r: Dictionary = Data.RIVALS[rung]
	prefs.mode = "ladder"
	save_prefs()
	_begin("ladder", int(r.arena), float(r.skill), str(r.name), Data.find(Data.WOMEN, r.who), Data.find(Data.RIFLES, r.rifle), float(r.hp))

func start_quick(d: int = -1) -> void:
	if d >= 0:
		prefs.diff = clampi(d, 0, 2)
	prefs.mode = "quick"
	save_prefs()
	var i := int(prefs.diff)
	var other: Array = Data.WOMEN.filter(func(w): return w.id != progress.woman().id)
	var gun: Dictionary = Data.RIFLES[[0, 1, 3][i]]
	_begin("quick", int(prefs.arena), float(Data.QUICK_SKILL[i]), str(Data.QUICK_NAMES[rng.randi() % Data.QUICK_NAMES.size()]), other[rng.randi() % other.size()], gun, [90.0, 100.0, 115.0][i])

## PLAY on the Landing with nothing saved: what was played last.
func start_last() -> void:
	if str(prefs.mode) == "quick":
		start_quick(-1)
	else:
		start_ladder(-1)

func _begin(p_mode: String, arena: int, p_skill: float, rival: String, look: Dictionary, gun: Dictionary, rival_hp: float) -> void:
	mode = p_mode
	skill = p_skill
	names = [tr("You"), rival]
	looks = [progress.look(), look]
	rifles = [progress.rifle(), gun]
	engine = Eng.new()
	engine.setup(arena, 0)
	var vest: float = progress.gear_bonus("vest")
	engine.hp = [Eng.HP + vest, rival_hp]
	engine.hp_max = engine.hp.duplicate()
	engine.dmg = [float(rifles[0].dmg) + progress.gear_bonus("barrel"), float(gun.dmg)]
	engine.blast = [float(rifles[0].blast), float(gun.blast)]
	found = 0
	_enter()
	if info and info.has_method("level_start"):
		info.level_start("%s%d" % [mode, rung if mode == "ladder" else int(prefs.diff)])

## Shows the duel in `engine` and starts the turn it stands at.
func _enter() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS if mode == "online" else Node.PROCESS_MODE_INHERIT
	started = true
	fly = {}
	result.visible = false
	world.skin = skin
	world.load_duel(engine, looks, rifles)
	pause_btn.visible = true
	hud.reset()
	_music("play", "techno", engine.arena % 4)
	_turn()

func _turn() -> void:
	var s: int = engine.turn
	var h := 1 - s
	engine.body[h] = {"x": 0.0, "stance": Eng.STAND, "dir": 1 if rng.randf() < 0.5 else -1}
	moving = [false, false]
	left = Eng.TURN_TIME
	aim = Vector2(0, 1.4)
	aim_v = Vector2.ZERO
	still = 0.0
	scoped = false
	cool = 0.0
	world.hide_laser()
	world.women[0].visible = true
	world.women[1].visible = true
	world.bullet.visible = false
	if engine.hp[h] > 0.0:
		world.women[h].pose("idle")
	ai = {"t": 0.0, "goal": {}, "next": 0.35, "target": Vector2(0, 1.0), "known": Vector2(0, 0.9), "lock": -1.0, "wait": lerpf(3.2, 2.0, skill)}
	world.clear_money()
	if h == 0 and mode != "online":
		world.lay_money(0, engine.money_spots(0, rng))
	phase = "banner"
	phase_t = 1.15
	hud.banner(tr("YOUR SHOT") if s == 0 else tr("TAKE COVER!"), GOLD if s == 0 else RED)
	SoundLib.play(self, "rpg/metal_latch" if s == 0 else "rpg/belt_handle")
	if mode != "online":
		_save_game()

func shots_text() -> int:
	return engine.shots_left if engine != null else 0

# ---------- every frame ----------

func _process(dt: float) -> void:
	_clock += dt
	if not started or engine == null or home == null:
		_show_controls(false)
		_hold_mouse(false)
		return
	if home.is_home_visible():
		_show_controls(false)
		_hold_mouse(false)
		return
	dt = minf(dt, 0.1)
	cool = maxf(0.0, cool - dt)
	kick = maxf(0.0, kick - dt * 3.0)
	match phase:
		"banner":
			phase_t -= dt
			_live(dt, true)
			if phase_t <= 0.0:
				phase = "shoot" if engine.turn == 0 else "hide"
		"shoot", "hide":
			left -= dt
			_live(dt, false)
			if phase in ["shoot", "hide"] and left <= 0.0 and (mode != "online" or engine.turn == 0):
				if mode == "online":
					_send("t", {})
				_turn_done()
		"fly":
			_film(dt)
		"after":
			phase_t -= dt
			_live(dt, true)
			if phase_t <= 0.0:
				_turn_done()
		"over":
			phase_t -= dt
			world.cam_face(0 if engine.winner() != 1 else 1, dt)
			if phase_t <= 0.0 and not result.visible:
				_show_result()
	_show_controls(phase in ["shoot", "hide", "banner"])
	_hold_mouse(mouse_seen and bool(prefs.mouse) and engine.turn == 0 and phase in ["shoot", "banner", "fly", "after"] and not result.visible and not get_tree().paused)
	pause_btn.visible = not (phase in ["fly", "over"]) or mode == "online" and phase == "fly"
	if mode == "online":
		_net_frame(dt)
	hud.queue_redraw()

func _show_controls(on: bool) -> void:
	if pad != null:
		if pad.visible and not on and pad.has_method("release_all"):
			pad.release_all()
		pad.visible = on
		if on and pad.has_method("set_state"):
			var mine: bool = engine.turn == 0
			pad.set_state("a", {"draw": _draw_fire if mine else _draw_duck})
			pad.set_state("b", {"draw": _draw_zoom if mine else _draw_rise})
	if keys != null:
		keys.visible = on

# What A and B do changes every turn, so their pictures and words are drawn clearly even though the Pad
# itself is almost see-through (owner's rule for the Pad); a player who set the Pad to invisible sees neither.
func _draw_fire(c: CanvasItem, o: Vector2, r: float, a: float) -> void:
	if a > 0.01:
		var w := Color(1, 1, 1, 0.9 if cool <= 0.0 else 0.4)
		c.draw_arc(o + Vector2(0, -r * 0.16), r * 0.30, 0.0, TAU, 28, w, r * 0.07)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			c.draw_line(o + Vector2(0, -r * 0.16) + d * r * 0.14, o + Vector2(0, -r * 0.16) + d * r * 0.44, w, r * 0.07)
		_pad_word(c, o, r, tr("Fire").to_upper(), w)

func _draw_zoom(c: CanvasItem, o: Vector2, r: float, a: float) -> void:
	if a > 0.01:
		var w := Color(1, 1, 1, 0.9)
		c.draw_arc(o + Vector2(-r * 0.06, -r * 0.22), r * 0.24, 0.0, TAU, 28, w, r * 0.07)
		c.draw_line(o + Vector2(r * 0.12, -r * 0.05), o + Vector2(r * 0.34, r * 0.16), w, r * 0.10)
		_pad_word(c, o, r, tr("Zoom").to_upper(), w)

func _draw_duck(c: CanvasItem, o: Vector2, r: float, a: float) -> void:
	if a > 0.01:
		_pad_arrow(c, o, r, 1.0, int(engine.body[0].stance) < Eng.PRONE)
		_pad_word(c, o, r, tr("Get down").to_upper(), Color(1, 1, 1, 0.9))

func _draw_rise(c: CanvasItem, o: Vector2, r: float, a: float) -> void:
	if a > 0.01:
		_pad_arrow(c, o, r, -1.0, int(engine.body[0].stance) > Eng.STAND)
		_pad_word(c, o, r, tr("Rise").to_upper(), Color(1, 1, 1, 0.9))

func _pad_arrow(c: CanvasItem, o: Vector2, r: float, d: float, on: bool) -> void:
	var m := o + Vector2(0, -r * 0.16)
	c.draw_polyline(PackedVector2Array([m + Vector2(-r * 0.32, -r * 0.16 * d), m + Vector2(0, r * 0.16 * d), m + Vector2(r * 0.32, -r * 0.16 * d)]), Color(1, 1, 1, 0.9 if on else 0.35), r * 0.11)

func _pad_word(c: CanvasItem, o: Vector2, r: float, word: String, w: Color) -> void:
	var f := get_theme_default_font()
	var fs := maxi(12, int(r * 0.40))
	while fs > 12 and f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 1.75:
		fs -= 1
	c.draw_string_outline(f, o + Vector2(-r, r * 0.62), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, 6, Color(0, 0, 0, 0.7 * w.a))
	c.draw_string(f, o + Vector2(-r, r * 0.62), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, w)

## Both women move, aim and are drawn. calm: nobody may fire yet (or any more).
func _live(dt: float, calm: bool) -> void:
	var s: int = engine.turn
	var h := 1 - s
	if s == 0:
		_my_aim(dt)
	else:
		_my_hide(dt)
	if mode != "online":
		if h == 1:
			_ai_hide(dt)
		else:
			_ai_shoot(dt, calm)
	else:
		aim = aim.lerp(_net_aim, minf(1.0, dt * 14.0)) if s == 1 else aim
	if phase in ["fly", "over"]:
		return
	var a := aim_now()
	world.place_hider(h, moving[h], dt)
	world.place_shooter(s, a)
	if s == 0:
		var sees := scoped or phase_t <= 0.0
		var close := scope_h()
		var want := close if scoped else WIDE_H
		_h = lerpf(_h, want, minf(1.0, dt * 9.0)) if sees else WIDE_H
		world.women[0].visible = false
		world.cam_scope(0, a, _h)
		var glass := minf(size.x * 0.485, size.y * 0.40)      # the same circle as Hud._scope()
		world.tube(Vector2(glass / size.x, glass / size.y) * 2.0 if scope_k() > 0.9 else Vector2.ZERO)
	else:
		world.women[0].visible = true
		if not calm or phase == "banner":
			world.show_laser(1, a, float(ai.get("lock", -1.0)) >= 0.0)
		world.cam_hide(0, dt if phase != "banner" or phase_t < 1.0 else 0.0, portrait())
var _h := WIDE_H

func scope_h() -> float:
	var z: float = ONLINE_RIFLE.zoom if mode == "online" else float(rifles[0].zoom) * (1.0 + progress.gear_bonus("scope"))
	return 34.0 / z

## How hard this shot kicks: a heavy rifle kicks more, grips take it off (0.4 .. 1.4).
func recoil() -> float:
	if mode == "online":
		return 1.0
	return clampf(float(rifles[0].dmg) / 25.0, 0.8, 1.4) * (1.0 - progress.gear_bonus("grips"))

func scope_k() -> float:
	return clampf((WIDE_H - _h) / (WIDE_H - scope_h()), 0.0, 1.0)

## The point really aimed at: the hand is never quite still.
func aim_now() -> Vector2:
	var k := 0.0
	if engine.turn == 0:
		var sw: float = ONLINE_RIFLE.sway if mode == "online" else float(rifles[0].sway) * (1.0 - progress.gear_bonus("bipod"))
		k = sw * lerpf(0.13, 0.045, clampf(still / 1.1, 0.0, 1.0))
	elif mode != "online":
		k = 0.05
	return aim + Vector2(sin(_clock * 1.25) + 0.5 * sin(_clock * 2.9 + 1.0), 0.8 * sin(_clock * 1.7 + 2.0) + 0.4 * sin(_clock * 3.7)) * k + Vector2(0, kick * 0.35)

func _my_aim(dt: float) -> void:
	var v := _stick()
	if v.length() > 0.05:
		aim += Vector2(v.x, -v.y) * dt * _h * 0.42 * float(AIM_SPEEDS[int(prefs.aim)])
		still = 0.0
	else:
		still += dt
	aim.x = clampf(aim.x, -8.0, 8.0)
	aim.y = clampf(aim.y, -0.4, 4.2)
	if phase == "banner":
		return
	if _pressed("zoom"):
		scoped = not scoped
		_sfx("tap")
	if not scoped and left < Eng.TURN_TIME - 1.1 and not hud.zoomed_once:
		scoped = true
		hud.zoomed_once = true
	if _pressed("fire"):
		fire_mine()

func fire_mine() -> void:
	if phase != "shoot" or cool > 0.0 or engine.turn != 0 or engine.shots_left <= 0:
		return
	var a := aim_now()
	if mode == "online":
		var b: Dictionary = engine.body[1]
		_send("f", {"x": a.x, "y": a.y, "b": [b.x, b.stance, b.dir], "n": engine.shots_left})
	_shoot(0, a)

func _my_hide(dt: float) -> void:
	var v := _stick()
	var b: Dictionary = engine.body[0]
	var dx := v.x if absf(v.x) > 0.25 else 0.0
	moving[0] = dx != 0.0
	var reel: float = 0.3 if world.women[0].reeling() else 1.0      # just hit: she stumbles before she can run
	engine.move(0, dx, dt, (1.0 + (progress.gear_bonus("boots") if mode != "online" else 0.0)) * reel)
	if _pressed("down"):
		_stance(b, 1)
	if _pressed("up"):
		_stance(b, -1)
	if moving[0]:
		_step_t -= dt * [1.0, 0.75, 0.5][int(b.stance)]
		if _step_t <= 0.0:
			_step_t = 0.32
			SoundLib.play(self, "impact/footstep_concrete" if engine.arena in [1, 3] else "impact/footstep_grass", -12.0)
	if world.take_money(b.x):
		found += Eng.MONEY_COINS
		SoundLib.play(self, "reward/coin_plingy", -4.0)
		hud.pop(tr("+%d coins") % Eng.MONEY_COINS, GOLD)
var _step_t := 0.0

func _stance(b: Dictionary, d: int) -> void:
	var n := clampi(int(b.stance) + d, Eng.STAND, Eng.PRONE)
	if n != int(b.stance):
		b.stance = n
		SoundLib.play(self, "rpg/cloth", -8.0)

# ---------- controls ----------

func _stick() -> Vector2:
	var v := Vector2.ZERO
	if pad != null and pad.visible:
		v = pad.get_vector("move")
	elif keys != null:
		v = keys.dir
	if v.length() < 0.05:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			v.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			v.x += 1.0
		if engine.turn == 0:
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				v.y -= 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				v.y += 1.0
	return v

var _was := {}
var _taps := {}                  # presses from the key handler and the fallback keys

## True once per press of "fire" / "zoom" (your shot) or "down" / "up" (hiding).
func _pressed(what: String) -> bool:
	var on := false
	if pad != null and pad.visible:
		on = pad.is_down("a" if what in ["fire", "down"] else "b")
		if what in ["down", "up"] and not on:   # the stick pushed far up or down changes the stance too
			var y: float = pad.get_vector("move").y
			on = y > 0.8 if what == "down" else y < -0.8
	var hit: bool = on and not bool(_was.get(what, false))
	_was[what] = on
	if _taps.has(what):
		_taps.erase(what)
		hit = true
	return hit

func tap_key(what: String) -> void:
	_taps[what] = true

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or not started or home.is_home_visible():
		return
	match e.keycode:
		KEY_SPACE, KEY_ENTER:
			if engine.turn == 0:
				tap_key("fire")
		KEY_Z, KEY_SHIFT:
			if engine.turn == 0:
				tap_key("zoom")
		KEY_S, KEY_DOWN:
			if engine.turn == 1:
				tap_key("down")
		KEY_W, KEY_UP:
			if engine.turn == 1:
				tap_key("up")

## The pointer is held while it is your shot and a mouse is in use, and let go for everything else.
func _hold_mouse(on: bool) -> void:
	if on == _held:
		return
	_held = on
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

## Mouse aim: moving aims, left fires, right (or the wheel) zooms, Esc pauses.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask == 0 and e.relative.length() > 0.5:
		mouse_seen = true
	if not _held or engine == null:
		return
	if e is InputEventMouseMotion:
		aim += Vector2(e.relative.x, -e.relative.y) * (_h / maxf(1.0, size.y) * float(AIM_SPEEDS[int(prefs.aim)]) * 1.15)
		if e.relative.length() > 1.5:
			still = 0.0
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.pressed and phase == "shoot":
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					tap_key("fire")
				MOUSE_BUTTON_RIGHT:
					tap_key("zoom")
				MOUSE_BUTTON_WHEEL_UP:
					if not scoped:
						tap_key("zoom")
				MOUSE_BUTTON_WHEEL_DOWN:
					if scoped:
						tap_key("zoom")
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_on_pause()

## Dragging anywhere the controls are not: the aim follows the finger.
func _gui_input(e: InputEvent) -> void:
	if engine == null or engine.turn != 0 or not (phase in ["shoot", "banner"]):
		_drag = false
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		var k := _h / maxf(1.0, size.y) * float(AIM_SPEEDS[int(prefs.aim)]) * 1.15
		aim += Vector2(e.relative.x, -e.relative.y) * k
		still = 0.0 if e.relative.length() > 1.5 else still

# ---------- a shot ----------

func _shoot(shooter: int, a: Vector2) -> void:
	var r: Dictionary = engine.fire(shooter, a)
	cool = 1.05
	still = 0.0
	SoundLib.play(self, "scifi/explosion_crunch", -5.0 if shooter == 0 else -8.0, "game", 1.7)
	SoundLib.play(self, "impact/plate_heavy", -6.0, "game", 0.7)
	world.women[shooter].visible = true
	world.muzzle(shooter, a)
	var big: bool = r.dead or (shooter == 0 and not r.through and (r.dmg > 0.0 or r.blast_dmg >= 15.0))
	if big and (bool(prefs.film) or r.dead):
		phase = "fly"
		hud.big_t = 0.0
		world.hide_laser()
		fly = {"r": r, "shooter": shooter, "u": 0.0, "shown": false, "hold": 1.7 if r.dead else 0.95}
		return
	if shooter == 0:
		kick = recoil()
		aim.y += 0.14 * kick      # the muzzle climbs and stays up: bring it back down
		world.women[0].visible = false
	_land(r, shooter)
	if engine.turn_over():
		phase = "after"
		phase_t = 1.0

## The bullet's film: beside it over the water, then what it did.
func _film(dt: float) -> void:
	var s: int = fly.shooter
	if fly.u < 1.0:
		fly.u = minf(1.0, fly.u + dt / 0.75)
		world.cam_bullet(s, fly.r.a, fly.u)
		return
	if not fly.shown:
		fly.shown = true
		world.cam_hit(1 - s, 0.0)
		_land(fly.r, s)
		world.shake = maxf(world.shake, 0.35)
	else:
		world.cam_hit(1 - s, dt)
	fly.hold -= dt
	if fly.hold > 0.0:
		return
	world.bullet.visible = false
	fly = {}
	if engine.winner() != -1 or engine.turn_over():
		_turn_done()
	else:
		phase = "shoot" if engine.turn == 0 else "hide"

## What the shot did: broken things, sounds, words, counts.
func _land(r: Dictionary, shooter: int) -> void:
	world.show_hit(r)
	if not r.bricks.is_empty():
		SoundLib.play(self, "impact/mining", -2.0)
	if not r.crates.is_empty():
		SoundLib.play(self, "impact/wood_heavy")
	if not r.blasts.is_empty():
		SoundLib.play(self, "scifi/low_frequency_explosion", 2.0)
	var total: float = r.dmg + r.blast_dmg
	if total > 0.0:
		SoundLib.play(self, "impact/punch_heavy", 0.0, "game", 0.9 if r.part == "head" else 1.1)
		hud.hurt(1 - shooter, total)
		if shooter == 1:
			_buzz(60 if total < 20.0 else 140)
			world.shake = maxf(world.shake, 0.85)
	var word := ""
	if not r.blasts.is_empty():
		word = tr("BARREL!")
	elif r.through:
		word = tr("THROUGH THE WALL")
	elif r.part == "head":
		word = tr("HEADSHOT!")
	elif r.part == "body":
		word = tr("BODY SHOT")
	elif r.part == "limb":
		word = tr("GRAZED")
	if word != "":
		hud.badge(word, int(total), GOLD if shooter == 0 else RED)
	elif shooter == 0 and r.kind == "miss":
		hud.badge(tr("MISSED"), 0, Color.WHITE)
	if info and shooter == 0:
		if r.part == "head" and not r.through:
			info.add("Headshots")
		if not r.blasts.is_empty():
			info.add("Barrels blown", r.blasts.size())
		if not r.bricks.is_empty():
			info.add("Bricks broken", r.bricks.size())

func _turn_done() -> void:
	world.hide_laser()
	if engine.winner() == -1:
		engine.next_turn()
	if engine.winner() != -1:
		_finish()
	else:
		_turn()

# ---------- the computer ----------

func _ai_hide(dt: float) -> void:
	ai.t += dt
	var b: Dictionary = engine.body[1]
	if ai.t >= ai.next:
		var g: Dictionary = engine.best_hide(1, skill, rng)
		# the weaker ones stroll about and stand up to look
		if rng.randf() > skill + 0.25 and ai.t > 3.0:
			g = {"x": clampf(b.x + rng.randf_range(-3.0, 3.0), -6.3, 6.3), "stance": Eng.STAND if rng.randf() < 0.6 else Eng.CROUCH}
		ai.goal = g
		ai.next = ai.t + lerpf(2.6, 1.7, skill) + rng.randf() * 1.6
	if ai.goal.is_empty():
		moving[1] = false
		return
	var d: float = ai.goal.x - b.x
	if absf(d) > 0.08:
		if absf(d) > 1.2 and int(b.stance) == Eng.PRONE:
			b.stance = Eng.CROUCH
		elif absf(d) > 2.4:
			b.stance = Eng.STAND
		moving[1] = true
		engine.move(1, signf(d) * minf(1.0, absf(d) / 0.15), dt, lerpf(0.8, 1.05, skill) * (0.3 if world.women[1].reeling() else 1.0))
	else:
		moving[1] = false
		b.stance = int(ai.goal.stance)

func _ai_shoot(dt: float, calm: bool) -> void:
	ai.t += dt
	var me: Dictionary = engine.body[0]
	if engine.seen(0, me) > 0.12:
		ai.known = Vector2(me.x, [1.2, 0.8, 0.2][int(me.stance)])
	elif rng.randf() < dt * lerpf(0.15, 0.9, skill):   # she guesses from sound
		ai.known = Vector2(me.x + rng.randfn(0.0, lerpf(1.6, 0.6, skill)), 0.7)
	if float(ai.lock) >= 0.0:
		# locked: the line stands still and swells for a moment. That is the time to move.
		ai.lock -= dt
		if ai.lock <= 0.0:
			ai.lock = -1.0
			ai.wait = lerpf(2.7, 1.5, skill) + rng.randf() * 0.8
			if not calm and phase == "hide":
				var sp := Eng.cpu_spread(skill)
				_shoot(1, aim + Vector2(rng.randfn(0.0, sp), rng.randfn(0.0, sp)))
		return
	if ai.t >= ai.next:
		ai.next = ai.t + lerpf(0.9, 0.4, skill)
		ai.target = engine.best_aim(0, ai.known, skill, rng)
	aim = aim.move_toward(ai.target, dt * lerpf(2.6, 5.5, skill))
	ai.wait -= dt
	if not calm and phase == "hide" and ai.wait <= 0.0 and aim.distance_to(ai.target) < 0.12:
		ai.lock = lerpf(0.75, 0.38, skill)
		SoundLib.play(self, "rpg/metal_click", -6.0)

# ---------- the end ----------

func _finish() -> void:
	if not bool(prefs.taught):
		prefs.taught = true
		save_prefs()
	phase = "over"
	phase_t = 2.3
	SaveUtil.delete(SAVE_PATH)
	world.hide_laser()
	world.clear_money()
	world.bullet.visible = false
	world.women[0].visible = true
	world.women[1].visible = true
	var w: int = engine.winner()
	for s in 2:
		var g = world.women[s]
		if engine.hp[s] <= 0.0:
			continue
		g.position = Vector3(0.0 if engine.turn == s else float(engine.body[s].x), World.STEP_H - 0.02 if engine.turn == s else 0.0, g.position.z)
		g.rotation.y = PI if s == 0 else 0.0
		g.pose("cheer" if w == s else "idle")
	hud.banner(tr("VICTORY") if w == 0 else (tr("DRAW") if w == 2 else tr("DEFEAT")), GOLD if w == 0 else (Color.WHITE if w == 2 else RED), 2.2)
	SoundLib.play(self, "jingles/win_victory" if w == 0 else "jingles/lose_failed", -3.0, "results")

func _show_result() -> void:
	var w: int = engine.winner()
	var t: Dictionary = engine.tally[0]
	var lines := []
	var pay := 0
	var next := tr("REMATCH")
	if mode == "online":
		var p := 60 if w == 0 else 25
		pay += p
		lines.append([tr("Online duel"), p])
		next = tr("REMATCH") if tbl.is_host() else ""
	elif mode == "ladder":
		var r: Dictionary = Data.RIVALS[rung]
		if w == 0:
			var fresh: bool = rung >= int(progress.data.beaten)
			var p := int(r.prize) if fresh else int(r.prize) * 2 / 5
			pay += p
			lines.append([tr("%s beaten") % str(r.name), p])
			if fresh:
				progress.data.beaten = rung + 1
				if info:
					info.high("Rivals beaten", rung + 1)
				if cloud and cloud.has_method("report_completion"):
					cloud.report_completion(rung + 1, Data.RIVALS.size())
			next = tr("NEXT RIVAL") if rung + 1 < Data.RIVALS.size() else tr("REMATCH")
		else:
			pay += 15
			lines.append([tr("For trying"), 15])
	else:
		var p := int(Data.QUICK_PRIZE[int(prefs.diff)]) if w == 0 else 15
		pay += p
		lines.append([tr("Duel won") if w == 0 else tr("For trying"), p])
	if int(t.heads) > 0:
		pay += int(t.heads) * 10
		lines.append([tr("Headshots") + " x%d" % int(t.heads), int(t.heads) * 10])
	if int(t.barrels) > 0:
		pay += int(t.barrels) * 5
		lines.append([tr("Barrels") + " x%d" % int(t.barrels), int(t.barrels) * 5])
	if found > 0:
		pay += found
		lines.append([tr("Found in the open"), found])
	progress.earn(pay)
	save_progress()
	if info:
		info.add("Coins earned", pay)
		info.add("Duels")
		info.result("win" if w == 0 else ("draw" if w == 2 else "loss"), mode == "online")
	var pct := roundi(100.0 * t.hits / maxf(1.0, t.shots))
	SoundLib.play(self, "rpg/handle_coins")
	result.show_lines(tr("VICTORY") if w == 0 else (tr("DRAW") if w == 2 else tr("DEFEAT")), w, lines, pay, tr("Accuracy %d%%") % pct, next)
	pause_btn.visible = false

func on_next() -> void:
	if mode == "online":
		if tbl.is_host():
			_net_new_duel()
		return
	result.visible = false
	if mode == "ladder":
		start_ladder(rung + 1 if engine.winner() == 0 and rung + 1 < Data.RIVALS.size() else rung)
	else:
		start_quick(-1)

func on_result_home() -> void:
	started = false
	phase = ""
	result.visible = false
	home.go_home()

# ---------- saving ----------

func _save_game() -> void:
	if not started or engine == null or mode == "online" or engine.winner() != -1 or phase in ["over", ""]:
		return
	SaveUtil.write(SAVE_PATH, {"v": 1, "mode": mode, "rung": rung, "skill": skill, "name": names[1], "who": looks[1].id, "gun": rifles[1].id, "found": found, "duel": engine.state()})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	var e = Eng.new()
	if not (d is Dictionary) or not (d.get("duel") is Dictionary) or not e.restore(d.duel) or e.winner() != -1:
		SaveUtil.delete(SAVE_PATH)
		start_last()
		return
	mode = str(d.get("mode", "quick"))
	rung = clampi(int(d.get("rung", 0)), 0, Data.RIVALS.size() - 1)
	skill = clampf(float(d.get("skill", 0.3)), 0.0, 1.0)
	names = [tr("You"), str(d.get("name", ""))]
	looks = [progress.look(), Data.find(Data.WOMEN, str(d.get("who", "rio")))]
	rifles = [progress.rifle(), Data.find(Data.RIFLES, str(d.get("gun", "driftwood")))]
	found = int(d.get("found", 0))
	engine = e
	if engine.shots_left <= 0:
		engine.next_turn()
	_enter()

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not (d.get("duel") is Dictionary):
		return ""
	return tr("Against %s") % str(d.get("name", "")) + "  " + tr("Round %d") % int(d.duel.get("round", 1))

func _play_text() -> String:
	if str(prefs.mode) == "quick":
		return tr("Quick Duel") + "  " + tr(DIFFS[int(prefs.diff)])
	return tr("Against %s") % str(Data.RIVALS[clampi(int(progress.data.beaten), 0, Data.RIVALS.size() - 1)].name)

func _restart() -> void:
	if mode == "online":
		if tbl.is_host():
			_net_new_duel()
		return
	SaveUtil.delete(SAVE_PATH)
	if mode == "ladder":
		start_ladder(rung)
	else:
		start_quick(-1)

# ---------- online: a friend on another phone ----------
# Each phone sees itself as side 0. The host names the duel {"r", "arena", "first"}; a new "r" starts it on
# both. The hider sends where she is ("b"), the shooter where she aims ("a"). A shot ("f") carries the aim and
# the body as the shooter saw it, so both phones work out the same result. Nothing is stored.
# Even rules: everyone has 100 health and the same rifle numbers; looks are the only difference.

func has_online() -> bool:
	return tbl != null

func online_host() -> void:
	if tbl != null:
		net_state = {}
		tbl.host_table(2, tr(str(Data.ARENAS[int(prefs.arena)].name)))

func online_join() -> void:
	if tbl != null:
		net_state = {}
		tbl.open_lobby()

func _online_state() -> Dictionary:
	return net_state

func _on_table_started(_my_player: int) -> void:
	home.hide_home()
	if tbl.is_host() and not tbl.adopting:
		_net_new_duel()
	elif net_state.is_empty():
		result.show_lines(tr("Online duel"), 2, [], 0, tr("Waiting for the host…"), "")

func _net_new_duel() -> void:
	var again: bool = not net_state.is_empty()
	net_state = {"r": int(Time.get_unix_time_from_system()) % 100000000, "arena": (int(net_state.arena) + 1) % Data.ARENAS.size() if again else int(prefs.arena), "first": 1 - int(net_state.first) if again else 0}
	tbl.push_state()
	_net_begin()

func _on_remote_state(st: Dictionary) -> void:
	if not st.has("r") or int(st.r) == int(net_state.get("r", -1)):
		return
	net_state = {"r": int(st.r), "arena": clampi(int(st.get("arena", 0)), 0, Data.ARENAS.size() - 1), "first": clampi(int(st.get("first", 0)), 0, 1)}
	home.hide_home()
	_net_begin()

func _net_begin() -> void:
	mode = "online"
	skill = 0.5
	var them := 2 if tbl.is_host() else 1
	names = [tr("You"), str(tbl.name_of(them))]
	looks = [progress.look(false), Progress.dressed(Data.find(Data.WOMEN, str(net_look.get("w", "rio"))), str(net_look.get("o", "")))]
	rifles = [progress.rifle(), Data.find(Data.RIFLES, str(net_look.get("g", "driftwood")))]
	engine = Eng.new()
	# "first" is the host's side as the host sees it: the guest turns it round
	engine.setup(int(net_state.arena), int(net_state.first) if tbl.is_host() else 1 - int(net_state.first))
	found = 0
	_gone = 0.0
	_net_aim = Vector2(0, 1.2)
	_enter()
	_send("hi", _my_looks())

func _my_looks() -> Dictionary:
	return {"w": progress.woman().id, "g": progress.rifle().id, "o": progress.outfit()}

func _send(event: String, p: Dictionary) -> void:
	p["r"] = int(net_state.get("r", 0))
	p["t"] = engine.round_no * 2 + (0 if engine.turn == engine.first else 1)
	tbl.send_event(event, p)

func _net_frame(dt: float) -> void:
	_net_t -= dt
	if _net_t <= 0.0 and phase in ["banner", "shoot", "hide"]:
		_net_t = NET_SEND_SEC
		if engine.turn == 0:
			var a := aim_now()
			_send("a", {"x": snappedf(a.x, 0.001), "y": snappedf(a.y, 0.001)})
		else:
			var b: Dictionary = engine.body[0]
			_send("b", {"x": snappedf(b.x, 0.001), "s": int(b.stance), "d": int(b.dir), "m": moving[0]})
	# the other phone went away
	if phase != "over" and not tbl.here(2 if tbl.is_host() else 1):
		_gone += dt
		if _gone > 25.0:
			engine.hp[1] = 0.0
			hud.badge(tr("Your friend left"), 0, Color.WHITE)
			_finish()
	else:
		_gone = 0.0

func _on_remote_event(event: String, _from: int, p: Dictionary) -> void:
	if mode != "online" or engine == null or int(p.get("r", -1)) != int(net_state.get("r", -2)):
		return
	if event == "hi":
		var w := str(p.get("w", "rio"))
		if str(net_look.get("w", "")) != w or str(net_look.get("g", "")) != str(p.get("g", "")) or str(net_look.get("o", "")) != str(p.get("o", "")):
			net_look = {"w": w, "g": str(p.get("g", "driftwood")), "o": str(p.get("o", ""))}
			looks[1] = Progress.dressed(Data.find(Data.WOMEN, w), net_look.o)
			rifles[1] = Data.find(Data.RIFLES, net_look.g)
			world.women[1].set_meta("key", world.women[1].key_of(looks[1], rifles[1]))
			world.women[1].build(looks[1], rifles[1])
			_send("hi", _my_looks())
		return
	if engine.winner() != -1:
		return
	var turn_no: int = engine.round_no * 2 + (0 if engine.turn == engine.first else 1)
	# the other phone is a turn ahead (this one still shows the film or the pause after it): catch up
	if int(p.get("t", turn_no)) == turn_no + 1 and phase in ["after", "fly"]:
		if phase == "fly" and not fly.is_empty() and not fly.shown:
			_land(fly.r, fly.shooter)
		fly = {}
		_turn_done()
		if engine.winner() != -1:
			return
		turn_no += 1
	if int(p.get("t", turn_no)) != turn_no:
		return
	match event:
		"a":
			if engine.turn == 1:
				_net_aim = Vector2(float(p.get("x", 0.0)), float(p.get("y", 1.0)))
		"b":
			if engine.turn == 0:
				var b: Dictionary = engine.body[1]
				b.x = clampf(float(p.get("x", 0.0)), -Eng.X_MAX, Eng.X_MAX)
				b.stance = clampi(int(p.get("s", 0)), 0, 2)
				b.dir = 1 if int(p.get("d", 1)) > 0 else -1
				moving[1] = bool(p.get("m", false))
		"f":
			if engine.turn == 1 and engine.shots_left == int(p.get("n", -1)) and p.get("b") is Array and p.b.size() == 3:
				var was: Dictionary = engine.body[0].duplicate()
				engine.body[0] = {"x": float(p.b[0]), "stance": clampi(int(p.b[1]), 0, 2), "dir": 1 if int(p.b[2]) > 0 else -1}
				_shoot(1, Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0))))
				if engine.winner() == -1:
					engine.body[0] = was
		"t":
			if engine.turn == 1:
				_turn_done()

# ---------- pause, options, skins, sound ----------

func _on_pause() -> void:
	if not started or result.visible:
		return
	if pad != null and pad.has_method("release_all"):
		pad.release_all()
	_save_game()
	home.pause()

func _options(body: VBoxContainer) -> void:
	body.add_child(home.section("Bullet film"))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.film) else 1, _pick_film))

## Options > Controls (STANDARDS §7)
func _options_controls(body: VBoxContainer) -> void:
	body.add_child(home.section("Aim speed"))
	body.add_child(home.choice_row(["Slow", "Normal", "Fast"], int(prefs.aim), _pick_aim))
	if mouse_seen or not DisplayServer.is_touchscreen_available():
		body.add_child(home.section("Mouse aim"))
		body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.mouse) else 1, _pick_mouse))

func _pick_mouse(i: int) -> void:
	prefs.mouse = i == 0
	save_prefs()

func _pick_aim(i: int) -> void:
	prefs.aim = i
	save_prefs()

func _pick_film(i: int) -> void:
	prefs.film = i == 0
	save_prefs()

## Classic: each place in its own daylight (or city night). Voodoo: the witching hour everywhere.
func _set_skin(name_: String) -> void:
	skin = name_
	if world == null:
		return
	world.skin = skin
	if started and engine != null and not (phase in ["fly", "over"]):
		world.load_duel(engine, looks, rifles)

func _current_skin() -> String:
	return skin

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _buzz(ms: int) -> void:
	var s = get_node_or_null("/root/Settings")
	if s and s.has_method("vibrate"):
		s.vibrate(ms)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if what == "play":
		m.play(style, self, index, fade)
	elif what == "prepare" and m.has_method("prepare"):
		m.prepare(style, index)

# ---------- for screenshots and reviews (tools/shot.gd "call:review_..."), after PLAY ----------

func review_play() -> void:
	home.play_now(start_last)

func review_shoot() -> void:
	review_at(int(prefs.arena))

func review_at(i: int) -> void:
	prefs.arena = i
	start_quick(1)
	phase = "shoot"
	phase_t = 0.0
	engine.body[1] = {"x": 1.4, "stance": Eng.STAND, "dir": 1}
	ai.goal = {}
	ai.next = 999.0
	aim = Vector2(1.2, 1.2)

func review_open() -> void:
	engine.body[1] = {"x": -1.15, "stance": Eng.STAND, "dir": 1}
	world.women[1].position = Vector3(-1.15, 0, World.line_z(1))
	_shoot(0, Eng.in_front(Vector2(-1.15, 1.2)))

func review_scope() -> void:
	scoped = true

func review_hide() -> void:
	review_hide_at(int(prefs.arena))

func review_open_hit() -> void:
	review_at(0)
	review_open()

func review_hide_at(i: int) -> void:
	prefs.arena = i
	start_quick(1)
	engine.next_turn()
	_turn()

func review_crouch() -> void:
	engine.body[0].stance = Eng.CROUCH
	engine.body[0].x = -2.6

func review_crawl() -> void:
	engine.body[0].stance = Eng.PRONE

func review_wreck() -> void:
	for i in 7:
		for s in 2:
			var a := Vector2(rng.randf_range(-5, 5), rng.randf_range(0.3, 1.9))
			engine.body[1 - s].x = 6.5
			world.show_hit(engine.fire(s, a))
	engine.shots_left = 3
	engine.hp = [64.0, 38.0]
	world.women[0].pose("idle")
	world.women[1].pose("idle")

func review_headshot() -> void:
	engine.hp[1] = 100.0
	_shoot(0, Eng.in_front(Vector2(engine.body[1].x, [1.66, 1.14, 0.24][int(engine.body[1].stance)])))

func review_win() -> void:
	engine.hp[1] = 1.0
	engine.tally[0].heads = 2
	engine.hp[1] = 0.0
	world.women[1].pose("dead")
	_finish()

func review_lose() -> void:
	engine.hp[0] = 0.0
	world.women[0].pose("dead")
	_finish()

## The Shop on tab n (4 = the crate), i steps along.
func review_shop(n: int, i: int = 0) -> void:
	home.go_screen("shop")
	for m in find_children("*", "Control", true, false):
		if m.has_method("_pick_tab"):
			m._pick_tab(n)
			for k in i:
				m._step_shop(1)
			return

func review_shop_tap() -> void:
	for m in find_children("*", "Control", true, false):
		if m.has_method("_shop_action"):
			m._shop_action()
			return

func review_wear(o: String, gear_level: int = 0) -> void:
	progress.mem_only = true
	if o != "" and not progress.data.won.has(o):
		progress.data.won.append(o)
	progress.data.outfit = o
	for g in Data.GEAR:
		for k in gear_level:
			progress.data.paid["g:%s:%d" % [g.id, k + 1]] = int(g.prices[k])
	progress.data.earned = 99999

func review_boom() -> void:
	review_at(int(prefs.arena))
	_shoot(0, Eng.in_front(Vector2(float(engine.cover[1].barrels[-1].x), 0.5)))


## Everything drawn over the 3D view: health, bullets, clock, scope, words.
class Hud extends Control:
	var game
	var shown := [100.0, 100.0]
	var big := ""
	var big_col := Color.WHITE
	var big_t := 0.0
	var word := ""
	var word_n := 0
	var word_col := Color.WHITE
	var word_t := 0.0
	var pops: Array = []
	var red := 0.0
	var zoomed_once := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func reset() -> void:
		zoomed_once = false
		shown = [game.engine.hp[0], game.engine.hp[1]]
		big_t = 0.0
		word_t = 0.0
		pops.clear()

	func banner(t: String, c: Color, secs: float = 1.3) -> void:
		big = t
		big_col = c
		big_t = secs
		zoomed_once = false

	func badge(t: String, n: int, c: Color) -> void:
		word = t
		word_n = n
		word_col = c
		word_t = 1.5

	func pop(t: String, c: Color) -> void:
		pops.append([t, c, 1.2])

	func hurt(side: int, _n: float) -> void:
		if side == 0:
			red = 1.0

	func _process(d: float) -> void:
		big_t = maxf(0.0, big_t - d)
		word_t = maxf(0.0, word_t - d)
		red = maxf(0.0, red - d * 1.4)
		for i in range(pops.size() - 1, -1, -1):
			pops[i][2] -= d
			if pops[i][2] <= 0.0:
				pops.remove_at(i)
		if game.engine != null:
			for s in 2:
				shown[s] = move_toward(shown[s], game.engine.hp[s], d * 60.0)

	func _text(at: Vector2, t: String, fs: int, c: Color, w: float, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
		var f := get_theme_default_font()
		while fs > 12 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			fs -= 2
		draw_string_outline(f, at, t, al, w, fs, maxi(6, fs / 5), Color(0.02, 0.03, 0.07, 0.85 * c.a))
		draw_string(f, at, t, al, w, fs, c)

	func _draw() -> void:
		if game == null or not game.started or game.engine == null or game.result.visible:
			return
		var s := size
		var u := clampf(minf(s.x / 720.0, s.y / 900.0), 0.6, 1.2)
		var e = game.engine
		if red > 0.0:
			for i in 5:
				draw_rect(Rect2(Vector2.ZERO, s).grow(-i * 14.0 * u), Color(1, 0.1, 0.08, red * 0.16), false, 16.0 * u)
		if e.turn == 0 and game.phase in ["banner", "shoot", "after"]:
			_scope(s, u)
		if game.phase == "fly" or game.phase == "over":
			# the film: two black bars
			draw_rect(Rect2(0, 0, s.x, s.y * 0.07), Color.BLACK)
			draw_rect(Rect2(0, s.y * 0.93, s.x, s.y * 0.07), Color.BLACK)
		else:
			_top(s, u, e)
		if big_t > 0.0:
			var a := minf(1.0, big_t * 4.0)
			_text(Vector2(s.x * 0.05, s.y * (0.88 if game.phase == "over" else (0.30 if s.y > s.x else 0.44))), big, int(86 * u), Color(big_col, a), s.x * 0.9)
		if word_t > 0.0:
			var a := minf(1.0, word_t * 3.0)
			var k := 1.0 + maxf(0.0, word_t - 1.32) * 2.2
			var at := s.y * (0.78 if game.phase == "fly" else 0.40)
			_text(Vector2(s.x * 0.05, at), word, int(58 * u * k), Color(word_col, a), s.x * 0.9)
			if word_n > 0:
				_text(Vector2(s.x * 0.05, at + 62 * u), "-%d" % word_n, int(50 * u), Color(1, 1, 1, a), s.x * 0.9)
		var y := s.y * 0.56
		for p in pops:
			_text(Vector2(s.x * 0.05, y - (1.2 - p[2]) * 50.0 * u), p[0], int(34 * u), Color(p[1], minf(1.0, p[2] * 2.0)), s.x * 0.9)
			y += 40 * u
		if game.phase in ["shoot", "hide"] and not bool(game.prefs.taught) and e.round_no == 1 and big_t <= 0.0:
			var mine: String = tr("Move the mouse to aim. Click to fire, right-click to zoom.") if game._held else tr("Drag to aim. FIRE when you see her.")
			var t: String = mine if e.turn == 0 else tr("The red line is her aim. Move, and stay behind something.")
			_text(Vector2(s.x * 0.05, maxf(s.y * 0.215, maxf(124.0 * u, 100.0 + 22.0 * u) + 100.0 * u)), t, int(30 * u), Color(1, 1, 1, 0.95), s.x * 0.9)

	func _top(s: Vector2, u: float, e) -> void:
		var w := minf(s.x * 0.5 - 70.0, 420.0)
		for side in 2:
			var x := s.x / 2.0 - 58.0 - w if side == 0 else s.x / 2.0 + 58.0
			var y := 44.0 * u
			var hp_max: float = e.hp_max[side]
			var k := clampf(e.hp[side] / hp_max, 0.0, 1.0)
			var k2 := clampf(shown[side] / hp_max, 0.0, 1.0)
			var col: Color = GO.lerp(RED, clampf((0.6 - k) * 2.2, 0.0, 1.0))
			var bar := Rect2(x, y + 10 * u, w, 16 * u)
			draw_rect(bar, Color(0, 0, 0, 0.5))
			for pair in [[k2, Color(1, 1, 1, 0.85)], [k, col]]:
				var ww: float = w * pair[0]
				draw_rect(Rect2(x if side == 1 else x + w - ww, bar.position.y, ww, bar.size.y), pair[1])
			var al := HORIZONTAL_ALIGNMENT_RIGHT if side == 0 else HORIZONTAL_ALIGNMENT_LEFT
			_text(Vector2(x, y), game.names[side], int(26 * u), Color.WHITE, w, al)
			_text(Vector2(x, y + 56 * u), str(int(ceilf(shown[side]))), int(26 * u), Color.WHITE, w, al)
		# three bullets and the clock, under the pause button
		var cx := s.x / 2.0
		var by := maxf(124.0 * u, 100.0 + 22.0 * u)
		var mine: bool = e.turn == 0
		for i in Eng.SHOTS:
			var on: bool = i < e.shots_left
			var c := (GOLD if mine else RED) if on else Color(1, 1, 1, 0.22)
			var p := Vector2(cx + (i - 1) * 24.0 * u, by)
			draw_rect(Rect2(p + Vector2(-5, -6) * u, Vector2(10, 26) * u), c)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -6) * u, p + Vector2(0, -20) * u, p + Vector2(5, -6) * u]), c.lightened(0.3))
		if game.phase in ["shoot", "hide"] and game.left < 8.0:
			_text(Vector2(cx - 100, by + 62 * u), str(int(ceilf(maxf(0.0, game.left)))), int(34 * u), RED if game.left < 4.0 else Color.WHITE, 200)

	func _scope(s: Vector2, u: float) -> void:
		var c := s / 2.0
		var k: float = game.scope_k()
		if k < 0.25:
			# scope down: a small cross
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(c + d * 8 * u, c + d * 22 * u, Color.WHITE, 2.5 * u)
			return
		var a := smoothstep(0.25, 0.8, k)
		var r := minf(s.x * 0.485, s.y * 0.40)
		var glass := Color(0.01, 0.015, 0.03, 0.94 * a)
		# the dark round the glass: a ring wide enough to reach the corners
		var far := c.length() + 20.0
		draw_arc(c, (r + far) / 2.0, 0.0, TAU, 96, glass, far - r)
		for i in 5:
			draw_arc(c, r - i * 5.0 * u, 0.0, TAU, 96, Color(0, 0, 0, a * (0.5 - i * 0.1)), 6.0 * u, true)
		var ready: bool = game.cool <= 0.0
		var line := Color(0.02, 0.02, 0.04, 0.9 * a)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(c + d * r, c + d * r * 0.42, line, 6.0 * u)
			draw_line(c + d * r * 0.42, c + d * 10 * u, line, 2.0 * u)
			for i in range(1, 5):
				var p: Vector2 = c + d * r * 0.084 * i
				var q := Vector2(d.y, d.x) * 6.0 * u
				draw_line(p - q, p + q, line, 1.6 * u)
		draw_rect(Rect2(c - Vector2(3, 3) * u, Vector2(6, 6) * u), Color(RED if ready else Color(1, 1, 1, 0.5), a))
		if not ready:
			draw_arc(c, 26 * u, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - game.cool / 1.05), 24, Color(1, 1, 1, 0.8 * a), 4.0 * u)


## Big plain keys for apps that have no shared Pad.
class Keys extends Control:
	var game
	var dir := Vector2.ZERO
	var held := {}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _spots() -> Dictionary:
		var r := minf(size.x, size.y) * 0.1
		var y := size.y - r * 1.7
		return {"left": [Vector2(r * 1.4, y), r], "right": [Vector2(r * 3.7, y), r], "b": [Vector2(size.x - r * 3.6, y), r], "a": [Vector2(size.x - r * 1.5, y - r * 0.6), r * 1.2]}

	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree() or not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
			return
		if not e.pressed:
			dir = Vector2.ZERO
			queue_redraw()
			return
		var p := get_global_transform_with_canvas().affine_inverse() * (e.position as Vector2)
		var all := _spots()
		for k in all:
			if p.distance_to(all[k][0]) < all[k][1]:
				match k:
					"left":
						dir = Vector2.LEFT
					"right":
						dir = Vector2.RIGHT
					"a":
						game.tap_key("fire" if game.engine.turn == 0 else "down")
					"b":
						game.tap_key("zoom" if game.engine.turn == 0 else "up")
				get_viewport().set_input_as_handled()
				queue_redraw()
				return

	func _draw() -> void:
		var f := get_theme_default_font()
		var mine: bool = game.engine != null and game.engine.turn == 0
		var words := {"left": "◀", "right": "▶", "a": tr("Fire").to_upper() if mine else tr("Get down").to_upper(), "b": tr("Zoom").to_upper() if mine else tr("Rise").to_upper()}
		var all := _spots()
		for k in all:
			var r: float = all[k][1]
			draw_arc(all[k][0], r, 0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
			draw_string(f, all[k][0] + Vector2(-r, r * 0.16), words[k], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 0.44), Color.WHITE)


## The end of a duel: the word, what it paid, one green button.
class ResultCard extends Control:
	var game
	var head := ""
	var won := 0
	var lines: Array = []
	var total := 0
	var note := ""
	var next_btn: Button
	var home_btn: Button

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		next_btn = Button.new()
		next_btn.name = "Next"
		next_btn.focus_mode = Control.FOCUS_NONE
		next_btn.add_theme_font_size_override("font_size", 40)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = GO if st != "pressed" else GO.darkened(0.2)
			sb.set_corner_radius_all(54)
			next_btn.add_theme_stylebox_override(st, sb)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			next_btn.add_theme_color_override(key, INK)
		next_btn.pressed.connect(game.on_next)
		add_child(next_btn)
		home_btn = Button.new()
		home_btn.text = "🏠 " + tr("Home")
		home_btn.focus_mode = Control.FOCUS_NONE
		home_btn.add_theme_font_size_override("font_size", 32)
		var none := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus"]:
			home_btn.add_theme_stylebox_override(st, none)
		home_btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		home_btn.add_theme_constant_override("outline_size", 8)
		home_btn.pressed.connect(game.on_result_home)
		add_child(home_btn)
		resized.connect(_place)

	func show_lines(p_head: String, p_won: int, p_lines: Array, p_total: int, p_note: String, next_text: String) -> void:
		head = p_head
		won = p_won
		lines = p_lines
		total = p_total
		note = p_note
		next_btn.text = next_text
		next_btn.visible = next_text != ""
		visible = true
		_place()
		game.home.dress_play(next_btn)   # §9.8a: the cartridge, like PLAY and RESUME (its word comes late, the kit missed it)
		queue_redraw()

	## The column of text and buttons: the lower half upright, the right side in a wide window.
	func _col() -> Rect2:
		if size.x > size.y * 1.1:
			var w := minf(size.x * 0.40, 560.0)
			return Rect2(size.x * 0.96 - w, size.y * 0.08, w, size.y * 0.86)
		var w2 := minf(size.x - 80.0, 620.0)
		return Rect2((size.x - w2) / 2.0, size.y * 0.46, w2, size.y * 0.5)

	func _place() -> void:
		if next_btn == null:
			return
		var c := _col()
		next_btn.size = Vector2(c.size.x, 108)
		next_btn.position = Vector2(c.position.x, c.end.y - 108 - 84)
		home_btn.size = Vector2(c.size.x, 72)
		home_btn.position = Vector2(c.position.x, c.end.y - 76)

	func _draw() -> void:
		var c := _col()
		var wide := size.x > size.y * 1.1
		# the picture darkens towards the words
		var ink := Color(0.03, 0.04, 0.09)
		var a := Rect2(size.x * 0.42, 0, size.x * 0.16, size.y) if wide else Rect2(0, size.y * 0.34, size.x, size.y * 0.14)
		var c0 := Color(ink, 0.0)
		var c1 := Color(ink, 0.82)
		draw_polygon(PackedVector2Array([a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]), PackedColorArray([c0, c1, c1, c0] if wide else [c0, c0, c1, c1]))
		draw_rect(Rect2(a.end.x, 0, size.x, size.y) if wide else Rect2(0, a.end.y, size.x, size.y), c1)
		var f := get_theme_default_font()
		var col: Color = GOLD if won == 0 else (RED if won == 1 else Color.WHITE)
		var fs := 84
		while fs > 20 and f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > c.size.x:
			fs -= 2
		var y := c.position.y + 66.0
		draw_string_outline(f, Vector2(c.position.x, y), head, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, 14, Color(0, 0, 0, 0.85))
		draw_string(f, Vector2(c.position.x, y), head, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, col)
		y += 44.0
		draw_string(f, Vector2(c.position.x, y), note, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 26, Color(1, 1, 1, 0.8))
		var room := next_btn.position.y - y - 70.0
		var row := clampf(room / maxf(1.0, lines.size() + 1.0), 26.0, 46.0)
		y += row + 6.0
		for l in lines:
			draw_string(f, Vector2(c.position.x, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, c.size.x * 0.75, int(row * 0.62), Color.WHITE)
			draw_string(f, Vector2(c.position.x + c.size.x * 0.75, y), "+%d" % l[1], HORIZONTAL_ALIGNMENT_RIGHT, c.size.x * 0.25, int(row * 0.62), GOLD)
			y += row
		if total > 0:
			draw_line(Vector2(c.position.x, y - row * 0.62), Vector2(c.end.x, y - row * 0.62), Color(1, 1, 1, 0.3), 2.0)
			draw_string(f, Vector2(c.position.x, y + row * 0.2), tr("Coins"), HORIZONTAL_ALIGNMENT_LEFT, c.size.x * 0.5, int(row * 0.8), GOLD)
			draw_string(f, Vector2(c.position.x + c.size.x * 0.5, y + row * 0.2), "+%d" % total, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x * 0.5, int(row * 0.8), GOLD)

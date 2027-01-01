extends Control

## The Hunt (id sniper_hold): walk through seven regions of the world, find their animals by track, voice and wind, and
## take them with the right rifle. A hit turns the animal to glass: skeleton, heart, lungs, and what the bullet met.
## Rules: sniper_hold_engine.gd (pure logic) on sniper_hold_land.gd. 3D: sniper_hold_world.gd. Drawing over it: _hud.gd.
## Lists (animals, regions, rifles, gear, organs, goals): _data.gd. What is kept: _progress.gd. Sounds: _sound.gd.
## This script owns the flow (load, hunt, film, end), the controls, saving and the kit.
## Made new 2026-12-29 (owner: "make this game a real game"); until then it was one flat valley with contracts
## (sniper_hold_scenery.gd still draws that valley; its picture is games/sniper_hold/landing.jpg).
## Controls: the shared Pad (stick walks, or aims in the scope; A fire, B scope, X crouch / breath, Y call / zoom, plus
## RUN and RIFLE), dragging anywhere else looks round. PC: WASD, mouse, right button scope, wheel zoom. Gamepad: both sticks.
## Menus: carousel standard, flagship tier (sniper_hold_carousel.gd, games/sniper_hold/MENU_MAP.md).
## Landing layout: the owner's painted picture (carousel), the buttons on its grass.

const E = preload("res://scripts/games/sniper_hold/sniper_hold_engine.gd")
const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const World = preload("res://scripts/games/sniper_hold/sniper_hold_world.gd")
const Hud = preload("res://scripts/games/sniper_hold/sniper_hold_hud.gd")
const Result = preload("res://scripts/games/sniper_hold/sniper_hold_result.gd")
const Progress = preload("res://scripts/games/sniper_hold/sniper_hold_progress.gd")
const Carousel = preload("res://scripts/games/sniper_hold/sniper_hold_carousel.gd")
const Sound = preload("res://scripts/games/sniper_hold/sniper_hold_sound.gd")
const Lens = preload("res://scripts/games/sniper_hold/sniper_hold_lens.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu, copied into this game's folder by `hub.py sync`.
const HomeKit = preload("res://scripts/games/sniper_hold/home_kit.gd")
const SoundLib = preload("res://scripts/games/sniper_hold/sound_lib.gd")
const HELP := preload("res://scripts/games/sniper_hold/sniper_hold_help.gd")
## Not preloaded: older apps may not have them.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const ACH_PATH := "res://scripts/common/achievements.gd"
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_LAYOUTS_PATH := "res://scripts/common/pad/pad_layouts.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
const SAVE_PATH := "user://sniper_hold_save.json"
const PREFS_PATH := "user://sniper_hold_prefs.json"

const GOLD := Color("ffc857")
const BONE := Color("f6ecd6")
const RED := Color("ff5a48")
const INK := Color("14100a")
const LOOK_SPEEDS := [0.6, 1.0, 1.6]
const EYE_T := 30.0              # seconds the Eagle Eye help lasts

var info = null
var home
var cloud: Node = null
var progress
var prefs := {"look": 1, "film": true, "pic": 0, "taught": {}}
var skin := "classic"

var engine
var world
var view: SubViewport
var box: SubViewportContainer
var gun_pic: TextureRect
var lens                         # glare, flash, smoke, the rim of the scope
var _sun_in := 0                 # frames until it looks again whether the sun is hidden
var _sun_to := 0.0
var _ms := 33.0                  # what a frame of the hunt takes, evened out
var hud
var result
var pad = null
var phase := ""                  # "" menus / load / hunt / film / end
var region := 0
var load_k := 0.0
var load_tip := ""
var film_ev := {}
var film_now := {}
var _load_from = null            # a saved hunt to carry on with
var _load_step := 0
var _done := {}                  # what the hunt brought (progress.hunted)
var _end_wait := 0.0
var _hold := false               # breath, by tap
var _was := {}
var _tap := {}
var _look := -2                  # finger that looks round (-1 the mouse, -2 none)
var _mouse := false              # a real mouse has moved
var _caught := false
var _zoom_i := 0
var _bird_t := 4.0
var _wind: AudioStreamPlayer = null
var _hinted := ""
var _t := 0.0
var _keys_now := []
var _review := {}

func _ready() -> void:
	preload("res://scripts/games/sniper_hold/sniper_hold_i18n.gd").install(self)
	Orientation.lock_landscape()
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		for k in prefs:
			if d.has(k):
				prefs[k] = d[k]
	prefs.look = clampi(int(prefs.look), 0, 2)
	prefs.pic = clampi(int(prefs.pic), 0, 3)
	if not prefs.taught is Dictionary:
		prefs.taught = {}
	progress = Progress.new()
	_build_ui()
	_music("play", "calm", 0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		_catch_mouse(false)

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

# ================================================================ building

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme(GOLD)
	var bg := ColorRect.new()
	bg.color = Color("0d120e")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.own_world_3d = true
	view.handle_input_locally = false
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	box.add_child(view)
	world = World.new()
	view.add_child(world)
	box.visible = false
	gun_pic = TextureRect.new()                     # the rifle you hold (sniper_hold_hands.gd)
	gun_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gun_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gun_pic.visible = false
	add_child(gun_pic)
	lens = Lens.new()
	add_child(lens)
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	hud.add_child(lens.glass)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(PAD_PATH):
		_add_pad()
	result = Result.new()
	result.game = self
	result.visible = false
	add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit_view)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("sniper_hold", Progress.PATH, Progress.score, _on_cloud_progress, Progress.merge)
		add_child(cloud)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,   # STANDARDS §19f: bare words, only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_colors": [BONE, GOLD],
		"landing_colors": [Color("0b0f0c"), Color("22301e")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"play_look": "lodge", "play_color": Color("d89a4a"),  # STANDARDS §9.8a
		"accent": GOLD,
		"subtitle": "Seven regions. Read the wind, follow the tracks, know the heart.",
		"logo": _draw_home_logo,
		"modes": [{"text": "🦌  Hunt", "action": start_hunt.bind(-1)}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _restart,
		"options": _options,
		"options_controls": _options_controls,
		"daily_helps": true,
		"helps": [{"text": "🦅 Eagle Eye", "how": "For 30 seconds a gold mark shows the nearest animal your rifles can take.", "action": _help_eagle}],
		"board": "Best score",
		"board_note": "The most points from one hunt.",
	})
	add_child(home)
	if info:
		add_child(info)
	if Engine.has_meta("hunt_open"):                # from the end of a hunt straight to the Shop
		var to := str(Engine.get_meta("hunt_open"))
		Engine.remove_meta("hunt_open")
		home.call_deferred("go_screen", to)

func _add_pad() -> void:
	for k in ["pad_run", "pad_gun"]:              # this game's own two buttons
		if not InputMap.has_action(k):
			InputMap.add_action(k)
	pad = load(PAD_PATH).new()
	if "custom_layout" in pad and ResourceLoader.exists(PAD_LAYOUTS_PATH):
		pad.custom_layout = load(PAD_LAYOUTS_PATH).variant("stick_4", ["pause", "info"], [
			{"type": "pill", "id": "pause", "side": "left", "off": [76, 46], "top": true, "w": 100, "h": 60, "icon": "pause"},
			{"type": "button", "id": "run", "side": "left", "off": [390, 110], "r": 46},
			{"type": "button", "id": "gun", "side": "right", "off": [410, 110], "r": 46}], "the_hunt")
	else:
		pad.default_layout = "stick_4"
		pad.allowed_layouts = ["stick_4"]
	if "joy_map" in pad:
		pad.joy_map = {"lb": "run", "ls": "run", "rb": "gun", "lt": "b", "fire": "a"}
	add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if pad.has_method("set_hidden") and not ("custom_layout" in pad):
		pad.set_hidden("info", true)
	pad.visible = false
	for k in ["a", "b", "x", "y", "run", "gun"]:
		pad.set_state(k, {"draw": _draw_key.bind(k)})

## What a button does now, as a picture and a word (clear, although the Pad itself is nearly see-through).
func _draw_key(c: CanvasItem, o: Vector2, r: float, a: float, k: String) -> void:
	if a <= 0.01 or engine == null:
		return
	var e = engine
	var w := Color(1, 1, 1, 0.9)
	var m := o + Vector2(0, -r * 0.18)
	var word := ""
	match k:
		"a":
			word = tr("Fire")
			if e.bolt > 0.0:
				w.a = 0.4
			c.draw_arc(m, r * 0.28, 0.0, TAU, 24, w, r * 0.07)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				c.draw_line(m + d * r * 0.12, m + d * r * 0.42, w, r * 0.07)
		"b":
			word = tr("Scope")
			if e.scoped:
				w = GOLD
			c.draw_line(m + Vector2(-r * 0.4, 0), m + Vector2(r * 0.4, 0), w, r * 0.16)
			for s in [-1.0, 1.0]:
				c.draw_line(m + Vector2(s * r * 0.4, -r * 0.18), m + Vector2(s * r * 0.4, r * 0.18), w, r * 0.13)
		"x":
			if e.scoped:
				word = tr("Breath")
				w = Color("8fd2ff") if _hold else w
				for s in [-1.0, 1.0]:
					c.draw_arc(m + Vector2(s * r * 0.17, 0), r * 0.19, 0.0, TAU, 18, w, r * 0.07)
			else:
				word = tr("Get up") if e.crouch else tr("Crouch")
				var s := -1.0 if e.crouch else 1.0
				c.draw_polyline(PackedVector2Array([m + Vector2(-r * 0.3, -r * 0.14 * s), m + Vector2(0, r * 0.14 * s), m + Vector2(r * 0.3, -r * 0.14 * s)]), w, r * 0.1)
		"y":
			if e.scoped:
				word = "x%d" % int(round(e.zoom))
				c.draw_arc(m, r * 0.22, 0.0, TAU, 20, w, r * 0.07)
				c.draw_line(m + Vector2(r * 0.16, r * 0.16), m + Vector2(r * 0.36, r * 0.36), w, r * 0.09)
			else:
				word = tr("Lure")
				if int(e.gear.get("calls", 0)) <= 0 or e.call_t > 0.0:
					w.a = 0.3
				for i in 3:
					c.draw_arc(m + Vector2(-r * 0.25, 0), r * (0.14 + i * 0.15), -0.7, 0.7, 10, w, r * 0.07)
		"run":
			word = tr("Sprint")
			for i in 2:
				var x := (i - 0.5) * r * 0.32
				c.draw_polyline(PackedVector2Array([m + Vector2(x - r * 0.12, -r * 0.2), m + Vector2(x + r * 0.1, 0), m + Vector2(x - r * 0.12, r * 0.2)]), w, r * 0.09)
		"gun":
			word = tr("Swap")
			if e.rifles.size() < 2:
				w.a = 0.3
			c.draw_line(m + Vector2(-r * 0.4, r * 0.1), m + Vector2(r * 0.42, -r * 0.1), w, r * 0.09)
			c.draw_line(m + Vector2(-r * 0.42, r * 0.16), m + Vector2(-r * 0.1, r * 0.05), w, r * 0.2)
	var f := get_theme_default_font()
	var fs := maxi(12, int(r * 0.40))
	while fs > 12 and f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 1.8:
		fs -= 1
	c.draw_string_outline(f, o + Vector2(-r * 1.2, r * 0.62), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.4, fs, 6, Color(0, 0, 0, 0.7 * w.a))
	c.draw_string(f, o + Vector2(-r * 1.2, r * 0.62), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.4, fs, w)

func _draw_home_logo(c: Control) -> void:
	Carousel.draw_print(c, c.size / 2.0, 40.0, GOLD)

func quality() -> int:
	return World.best_quality() if int(prefs.pic) == 0 else int(prefs.pic) - 1

func _fit_view() -> void:
	var q := quality()
	var win := Vector2(DisplayServer.window_get_size())
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = World.fine(win, q)
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	world.gun_px = win
	var gpu := RenderingServer.get_video_adapter_name()
	# MSAA loses the Vulkan device on older Adreno drivers (see mini_golf_3d_game.gd)
	view.msaa_3d = Viewport.MSAA_2X if q > 1 and not ("Adreno" in gpu and gpu.to_int() < 700) else Viewport.MSAA_DISABLED
	view.mesh_lod_threshold = [3.0, 1.8, 1.0][q]

# ================================================================ starting a hunt

## p: which region (-1: the last one).
func start_hunt(p: int = -1) -> void:
	region = Data.region_index(str(progress.data.region)) if p < 0 else p
	if not progress.has_region(Data.REGIONS[region].id):
		region = 0
	progress.choose_region(Data.REGIONS[region].id)
	SaveUtil.delete(SAVE_PATH)
	_begin(null)

func _begin(saved) -> void:
	_load_from = saved
	_load_step = 0
	load_k = 0.0
	var k: String = ["heart", "lungs", "spine", "liver"][randi() % 4]
	load_tip = tr(Data.ORGAN_FACTS[k]) if k != "liver" else tr("Walk against the wind: animals smell you long before they see you.")
	phase = "load"
	engine = null
	result.visible = false
	box.visible = false
	hud.reset()
	lens.reset()

func _load(_dt: float) -> void:
	_load_step += 1
	if _load_step == 1:
		return                                   # the picture of the loading screen first
	if _load_step == 2:
		var e := E.new()
		if _load_from == null or not e.from_dict(_load_from):
			e.begin(region, randi() % 100000, progress.rifles(), str(progress.data.rifle), progress.kit(), progress.known())
		engine = e
		region = e.region
		_fit_view()
		var ids := {}
		for a in e.animals:
			ids[a.id] = true
		Sound.hold(ids.keys(), e.rifles.map(func(x): return Data.find(Data.RIFLES, x).power))                   # files first, then shaders (see Look.hold)
		Lens.pictures()
		world.build(e, skin, quality())
		load_k = 0.3
		return
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 24:
		if not world.build_step():
			if not world.ready_step():
				return
			if Sound.make_one():                 # the voices of this region, one after the other
				continue
			# everything once in front of the camera, hidden by the loading screen: no shader is built later on
			view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			load_k = 0.3 + 0.7 * world.progress()
			if not world.warm_step():
				return
			Sound.wave("shot%d" % int(engine.rifle.power))
			_enter()
			return
	load_k = 0.3 + 0.7 * world.progress()

## Lays the picture of the rifle over the view, where the 3D view says it is now.
func _show_gun() -> void:
	var on: bool = world.hands != null and world.gun_shown and box.visible and phase == "hunt"
	gun_pic.visible = on
	if not on:
		return
	if gun_pic.texture == null:
		var a := AtlasTexture.new()
		a.atlas = world.hands.get_texture()
		gun_pic.texture = a
	if gun_pic.texture.region != world.hands.part:
		gun_pic.texture.region = world.hands.part
	var r: Rect2 = world.hands.place(size)
	gun_pic.size = r.size
	gun_pic.position = r.position + world.gun_off * size.y
	gun_pic.pivot_offset = r.size
	gun_pic.rotation = world.gun_turn

## The glare of the sun, and where the barrel ends.
func _light(dt: float) -> void:
	lens.visible = phase == "hunt"
	if phase != "hunt":
		lens.tick(dt)
		return
	if gun_pic.visible:
		var h = world.hands
		lens.muzzle = gun_pic.get_transform() * ((h.muzzle - h.part.position) * (gun_pic.size.y / maxf(h.part.size.y, 1.0)))
	else:
		lens.muzzle = Vector2(size.x * 0.54, size.y * 0.60)
	var to: Vector3 = World.Look.sun_dir(world.look)
	var see: float = -world.cam.global_basis.z.dot(to)
	_sun_in -= 1
	if _sun_in <= 0:
		_sun_in = 8
		_sun_to = 0.0
		if see > 0.45 and not engine.scoped and not world.look.neon:
			var eye: Vector3 = engine.eye()
			_sun_to = engine.land.clear(eye, eye + to * 90.0)
			_sun_to = _sun_to if _sun_to > 0.99 else 0.0
	lens.sun_k = move_toward(lens.sun_k, _sun_to * smoothstep(0.45, 0.95, see) * (0.0 if engine.scoped else 1.0), dt * 3.0)
	if lens.sun_k > 0.003:
		lens.sun_at = world.cam.unproject_position(world.cam.global_position + to * 100.0) / Vector2(view.size) * size
		lens.sun_col = Color(world.look.sun[0])
	lens.tick(dt)

func _enter() -> void:
	phase = "hunt"
	box.visible = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_hold = false
	_zoom_i = 0
	_tap.clear()
	_done = {}
	_end_wait = 0.0
	if _wind == null:
		_wind = Sound.wind(self, engine.wind.length() * 0.8, -24.0)
	world.sync(0.01)
	hud.say(tr(Data.REGIONS[region].place), GOLD, 2.4)
	_music("play", "calm", 1 + region % 3)
	if info and info.has_method("level_start"):
		info.level_start("hunt%d" % region)

# ================================================================ every frame

func _process(dt: float) -> void:
	_t += dt
	if phase == "" or home == null or home.is_home_visible():
		_show_pad(false)
		_catch_mouse(false)
		return
	dt = minf(dt, 0.1)
	match phase:
		"load":
			_load(dt)
		"hunt":
			_ms = lerpf(_ms, dt * 1000.0, 0.04)
			_controls(dt)
			# the rules take small steps, however slow the picture is
			var n := ceili(dt / 0.034)
			for i in n:
				_events(engine.step(dt / n))
				if phase != "hunt" or engine.over:
					break
			world.sync(dt)
			_nature(dt)
			_hints()
			if engine.over:
				_end_wait += dt
				if _end_wait > (1.8 if engine.why != "home" else 0.0) and phase == "hunt":
					_finish()
		"film":
			var skip: bool = _tap.has("fire") or _tap.has("skip")
			_tap.clear()
			film_now = world.film_step(dt, skip)
			_finer(world.studio)
			if film_now.is_empty():
				phase = "hunt"
				_tell(film_ev)
				film_ev = {}
				world.sync(dt)
		"end":
			world.sync(dt)
	_show_gun()
	_light(dt)
	_show_pad(phase == "hunt" and not engine.over)
	if pad != null and pad.visible:
		var now := [engine.scoped, engine.crouch, engine.bolt > 0.0, engine.call_t > 0.0, _hold, int(round(engine.zoom))]
		if now != _keys_now:                      # what the buttons say has changed
			_keys_now = now
			pad.queue_redraw()
	_catch_mouse(_mouse and phase in ["hunt", "film"] and not get_tree().paused)
	hud.tick(dt)

## In the dark room of the film there is little to draw: a device that has time left draws it sharper, a slow one stays quick.
func _finer(on: bool) -> void:
	var k: float = World.fine(Vector2(DisplayServer.window_get_size()), quality())
	if on:
		k = minf(k * clampf(30.0 / maxf(_ms, 1.0), 1.0, 1.6), 1.0)
	if not is_equal_approx(view.scaling_3d_scale, k):
		view.scaling_3d_scale = k

func _show_pad(on: bool) -> void:
	if pad == null:
		return
	if pad.visible and not on and pad.has_method("release_all"):
		pad.release_all()
	pad.visible = on

func _nature(dt: float) -> void:
	_bird_t -= dt
	if _bird_t <= 0.0:
		_bird_t = randf_range(2.5, 8.0)
		var land: String = Data.REGIONS[region].land
		if skin == "voodoo":
			SoundLib.play(self, "wolf/howl_lone", -26.0)
			_bird_t = randf_range(18.0, 40.0)
		elif land != "taiga" or randf() < 0.3:
			Sound.bird(self, land)

# ---------------------------------------------------------------- controls

func _gamepad() -> bool:
	return pad != null and pad.has_method("gamepad_active") and pad.gamepad_active()

func _down(k: String) -> bool:
	return pad != null and pad.visible and pad.is_down(k)

## True once per press of a Pad button (or its key, or a gamepad's).
func _pressed(k: String) -> bool:
	var on := _down(k)
	var hit: bool = on and not bool(_was.get(k, false))
	_was[k] = on
	if _tap.has(k):
		_tap.erase(k)
		hit = true
	return hit

func _controls(dt: float) -> void:
	var e = engine
	var v := Vector2.ZERO
	if pad != null and pad.visible:
		v = pad.get_vector("move")
	var walk := Vector2(v.x, -v.y)
	var ratio: float = world.cam.fov / World.FOV
	var speed: float = LOOK_SPEEDS[int(prefs.look)]
	var keys := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	if keys != Vector2.ZERO:
		walk = keys.limit_length(1.0)
	elif e.scoped and v.length() > 0.05:        # in the scope the thumb on the stick aims
		e.look(v.x * dt * 1.5 * ratio * speed, v.y * dt * 1.5 * ratio * speed)
		walk = Vector2.ZERO
	e.move = walk
	# right stick / arrow keys
	var r := Vector2(float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)), float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP))) * 0.7
	if _gamepad():
		var d: int = pad.get("_joy_dev") if pad.get("_joy_dev") != null else 0
		var j := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if j.length() > 0.16:
			r = j / j.length() * pow((minf(j.length(), 1.0) - 0.16) / 0.84, 1.6)
	if r != Vector2.ZERO:
		e.look(r.x * dt * 2.6 * ratio * speed, r.y * dt * 1.9 * ratio * speed)
	e.run = _down("run") or (Input.is_key_pressed(KEY_SHIFT) and not e.scoped)
	if e.over:
		e.move = Vector2.ZERO
		return
	if _pressed("a"):
		_shoot()
	if _pressed("b"):
		_scope(not e.scoped)
	if _pressed("x"):
		if e.scoped:
			_hold = not _hold
			if _hold:
				Sound.breath(self, false)
		else:
			_crouch()
	if _pressed("y"):
		if e.scoped:
			_zoom_i = (_zoom_i + 1) % 3
			e.zoom = lerpf(3.0, e.rifle.zoom, _zoom_i / 2.0)
			_sfx("tap")
		else:
			_call()
	if _pressed("gun"):
		_next_rifle(1)
	if _pressed("pause"):
		_on_pause()
	if not e.scoped:
		_hold = false
	var key: bool = e.scoped and Input.is_key_pressed(KEY_SHIFT)
	e.set_hold(_hold or key)
	if _hold and (e.gasp > 0.0 or e.lungs <= 0.02):
		_hold = false

func _shoot() -> void:
	var e = engine
	var ev: Array = []
	if e.fire(ev):
		Sound.shot(self, int(e.rifle.power))
		world.recoil()
		lens.fire(float(e.rifle.power), e.scoped)
		_buzz(30 + 14 * int(e.rifle.power))
		_hold = false
		if info:
			info.add("Shots fired")
		_events(ev)

func _scope(on: bool) -> void:
	engine.scoped = on
	if on and engine.zoom < 3.0:
		engine.zoom = 3.0
	SoundLib.play(self, "rpg/metal_click", -10.0)

func _crouch() -> void:
	engine.crouch = not engine.crouch
	SoundLib.play(self, "rpg/cloth", -10.0)

func _call() -> void:
	if int(engine.gear.get("calls", 0)) <= 0:
		hud.say(tr("Animal calls are in the Shop"))
		return
	var n: int = engine.call_out()
	if n < 0:
		return
	var a: Dictionary = engine.nearest_game()
	Sound.voice(self, a.id if not a.is_empty() else "whitetail", 8.0)
	hud.say(tr("Something is coming") if n > 0 else tr("No answer"))

func _next_rifle(d: int) -> void:
	var list: Array = engine.rifles
	if list.size() < 2:
		hud.say(tr("Bigger rifles are in the Shop"))
		return
	_take_rifle(list[posmod(list.find(engine.rifle.id) + d, list.size())])

func _take_rifle(id: String) -> void:
	if id == engine.rifle.id or not (id in engine.rifles):
		return
	engine.take_rifle(id)
	engine.scoped = false
	Sound.wave("shot%d" % int(engine.rifle.power))
	SoundLib.play(self, "rpg/metal_latch", -6.0)
	hud.say(tr(engine.rifle.name), GOLD, 1.8)

# ---------------------------------------------------------------- the mouse, fingers, keys

func _catch_mouse(on: bool) -> void:
	if on == _caught:
		return
	_caught = on
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _look_by(rel: Vector2, k: float) -> void:
	if phase == "hunt" and engine != null:
		var z: float = world.cam.fov / World.FOV * float(LOOK_SPEEDS[int(prefs.look)]) * k
		engine.look(rel.x * z, rel.y * z)

func _input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseMotion and e.relative.length() > 0.5 and not DisplayServer.is_touchscreen_available():
		_mouse = true
	if phase == "film" and e is InputEventJoypadButton and e.pressed:
		_tap["skip"] = true
	if not _caught:
		return
	if e is InputEventMouseMotion:
		_look_by(e.relative, 0.0021)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.pressed:
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					_tap["fire" if phase == "film" else "a"] = true
				MOUSE_BUTTON_RIGHT:
					_tap["b"] = true
				MOUSE_BUTTON_WHEEL_UP:
					_wheel(1)
				MOUSE_BUTTON_WHEEL_DOWN:
					_wheel(-1)
		get_viewport().set_input_as_handled()

func _wheel(d: int) -> void:
	if phase != "hunt" or engine == null:
		return
	if not engine.scoped:
		if d > 0:
			_scope(true)
		return
	if d < 0 and engine.zoom <= 2.6:
		_scope(false)
		return
	engine.zoom = clampf(engine.zoom * (1.18 if d > 0 else 0.85), 2.5, engine.rifle.zoom)

## A finger (or an uncaught mouse) outside the controller looks round; the Pad has already taken its own touches.
func _unhandled_input(e: InputEvent) -> void:
	if phase == "" or home == null or home.is_home_visible() or e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventKey:
		_key(e)
		return
	if phase == "film":
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
			_tap["skip"] = true
		return
	if phase != "hunt":
		return
	if e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var id: int = e.index if e is InputEventScreenTouch else -1
		if e.pressed and _look == -2:
			_look = id
		elif not e.pressed and _look == id:
			_look = -2
	elif e is InputEventScreenDrag and e.index == _look or e is InputEventMouseMotion and _look == -1 and e.button_mask != 0:
		_look_by(e.relative, 0.0036 * 720.0 / maxf(320.0, minf(size.x, size.y)))

func _key(e: InputEventKey) -> void:
	if not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_ESCAPE, KEY_P:
			_on_pause()
		KEY_SPACE, KEY_ENTER:
			_tap["fire" if phase == "film" else "a"] = true
		KEY_Z:
			_tap["b"] = true
		KEY_C, KEY_CTRL:
			if phase == "hunt" and not engine.scoped:
				_crouch()
		KEY_Q, KEY_F:
			if phase == "hunt" and not engine.scoped:
				_call()
		KEY_R, KEY_TAB:
			_tap["gun"] = true
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			var i: int = e.keycode - KEY_1
			if phase == "hunt" and i < engine.rifles.size():
				_take_rifle(engine.rifles[i])
		_:
			return
	get_viewport().set_input_as_handled()

# ================================================================ what happens

func _bearing(a: Dictionary) -> float:
	return atan2(-(a.pos.x - engine.pos.x), -(a.pos.z - engine.pos.z))

func _events(list: Array) -> void:
	for ev in list:
		match ev.e:
			"step":
				var snow: bool = Data.REGIONS[region].land == "taiga"
				var db: float = -22.0 + 9.0 * minf(engine.noise, 1.6)
				SoundLib.play(self, "impact/footstep_snow" if snow else "impact/footstep_grass", db)
			"beat":
				if engine.scoped:
					Sound.beat(self, -16.0 if engine.holding else -24.0)
			"gasp":
				Sound.breath(self, true)
			"reload":
				SoundLib.play(self, "rpg/metal_latch", -8.0)
			"voice":
				Sound.voice(self, ev.a.id, ev.d)
				var known: bool = progress.data.seen.has(ev.a.id)
				hud.heard(_bearing(ev.a), (tr("%s calls") % tr(Data.animal(ev.a.id).name)) if known else tr("Something calls"), BONE)
			"spot":
				if progress.saw(ev.a.id):
					hud.say(tr("New in your Field Guide: %s") % tr(Data.animal(ev.a.id).name), GOLD, 3.0)
					if info:
						info.high("Animals seen", progress.data.seen.size())
				_sfx("tap")
			"flee":
				if ev.d < 170.0 and not ev.a.has("falls"):
					Sound.thump(self, -8.0 - ev.d * 0.06)
					if ev.a.spotted:
						hud.say(tr("%s ran away") % tr(Data.animal(ev.a.id).name), BONE, 2.0)
			"charge":
				Sound.voice(self, ev.a.id, 0.0, 6.0)
				hud.say(tr("It is charging! Shoot or run!"), RED, 3.0)
				hud.heard(_bearing(ev.a), tr(Data.animal(ev.a.id).name), RED)
				_buzz(120)
			"charged":
				SoundLib.play(self, "impact/punch_heavy", 0.0)
				_buzz(250)
			"miss":
				world.puff(ev.p, ev.what)
				if ev.what != "sky" and ev.d < 160.0:
					SoundLib.play(self, "impact/plank_medium" if ev.what == "wood" else "impact/soft_medium", -14.0)
			"hit":
				_hit(ev)
			"down":
				SoundLib.play(self, "impact/soft_heavy", -9.0)
			"over":
				_over(ev.why)

func _hit(ev: Dictionary) -> void:
	SoundLib.play(self, "impact/soft_medium", -8.0)
	engine.scoped = false
	if bool(prefs.film) and phase == "hunt":
		world.film_start(ev)
		film_ev = ev
		film_now = {}
		phase = "film"
		_look = -2
	else:
		_tell(ev)

## The words after a hit: points, and why.
func _tell(ev: Dictionary) -> void:
	var c: Dictionary = ev.card
	var d: Dictionary = Data.animal(c.id)
	var o: Dictionary = Data.ORGANS[c.organ]
	if not c.legal:
		if ev.kill:
			hud.card(tr("PROTECTED"), RED, [tr(d.name) + "   -%d" % Data.FINE])
			_sfx("wrong")
		return
	if not ev.kill:
		hud.card(tr("It got away"), GOLD, [tr("Too small a rifle") if c.small else tr(o.name) + ": " + tr("aim behind the front leg")])
		return
	var more := []
	if c.fresh:
		more.append(tr("first one"))
	if c.calm:
		more.append(tr("it was unaware"))
	if c.far > 0.02:
		more.append("%d m" % int(c.d))
	if c.big:
		more.append(tr("rifle too big"))
	hud.card("+%d" % c.pts, GOLD, [tr(d.name) + "  ·  " + tr(o.name), "  ·  ".join(more)])
	SoundLib.play(self, "reward/coin_plingy", -6.0)

func _over(why: String) -> void:
	var say := {"tags": "All tags used", "rounds": "No rounds left", "time": "The day is over", "protected": "The hunt is over", "charged": "It ran you down"}
	engine.scoped = false
	if say.has(why):
		hud.say(tr(say[why]), RED if why in ["protected", "charged"] else GOLD, 3.0)

func _finish() -> void:
	phase = "end"
	var e = engine
	e.scoped = false
	SaveUtil.delete(SAVE_PATH)
	var was_best := int(progress.data.best)
	_done = progress.hunted(Data.REGIONS[region].id, e.bag, e.points, e.fined)
	save_progress()
	var good: bool = e.bag.size() > 0 and e.fined == 0
	if info:
		info.add("Hunts played")
		info.add("Points earned", maxi(e.points, 0) + int(_done.goal_pts))
		info.high("Best score", e.points)
		if e.bag.size() > 0:
			info.add("Animals taken", e.bag.size())
			info.high("Kinds of animals", progress.known().size())
		for c in e.bag:
			info.high("Longest shot (m)", int(c.d))
			if c.organ in ["heart", "lungs"]:
				info.add("Clean shots")
		info.result("win" if good else "loss")
	_badges(e)
	if cloud and cloud.has_method("report_completion"):
		var done := 0
		for r in Data.REGIONS:
			done += progress.goals_done(r.id)
		cloud.report_completion(done, Data.REGIONS.size() * 5)
	SoundLib.play(self, "jingles/win_succeeded" if good else "jingles/lose_failed", -6.0, "results")
	result.open(e, _done, was_best)

func _badges(e) -> void:
	for c in e.bag:
		_report("first_take")
		if c.organ == "heart":
			_report("heart")
		if c.d >= 300.0 and c.organ in ["heart", "lungs"]:
			_report("long_clean")
		if int(Data.animal(c.id).size) == 5:
			_report("big_game")
	if e.bag.size() == Data.TAGS and e.shots == e.bag.size():
		_report("no_waste")
	for r in Data.REGIONS:
		if progress.goals_done(r.id) == 5:
			_report("all_contracts")
	if Data.REGIONS.all(func(r): return progress.has_region(r.id)):
		_report("world")

func _report(id: String) -> void:
	if ResourceLoader.exists(ACH_PATH):
		load(ACH_PATH).report_challenge(HELP.ID, id)

func on_again() -> void:
	start_hunt(region)

func on_shop() -> void:
	Engine.set_meta("hunt_open", "shop")
	on_home()

func on_home() -> void:
	phase = ""
	home.go_home()

# ================================================================ hints of the first hunts

func _teach(id: String, touch: String, keys: String, joy: String) -> bool:
	if prefs.taught.has(id):
		return false
	prefs.taught[id] = true
	save_prefs()
	hud.say(tr(joy if _gamepad() else (keys if _mouse or not DisplayServer.is_touchscreen_available() else touch)), BONE, 6.5)
	return true

func _hints() -> void:
	var e = engine
	if hud.note_t > 0.0 or e.over:
		return
	if e.t > 2.6 and _teach("walk", "Left thumb walks, right thumb looks around", "W A S D walk, the mouse looks around", "Left stick walks, right stick looks around"):
		return
	if e.scoped:
		if e.focus != null and e.focus.spotted and Data.legal(e.focus.id):
			_teach("aim", "BREATH steadies your aim. Shoot just behind the front leg.", "Hold Shift to steady your aim. Shoot just behind the front leg.", "X steadies your aim. Shoot just behind the front leg.")
		return
	if e.t > 10.0 and not e.track_here().is_empty() and _teach("track", "Tracks! The arrow shows where the animal went.", "Tracks! The arrow shows where the animal went.", "Tracks! The arrow shows where the animal went."):
		return
	if e.t > 18.0:
		var a: Dictionary = e.nearest_game()
		if not a.is_empty() and Vector2(a.pos.x - e.pos.x, a.pos.z - e.pos.z).length() < 170.0 and _teach("scope", "An animal is near. SCOPE looks closer.", "An animal is near. The right mouse button looks closer.", "An animal is near. B looks closer."):
			return
	if e.t > 40.0 and _teach("quiet", "Go against the wind and crouch: they smell and hear you.", "Go against the wind and crouch (C): they smell and hear you.", "Go against the wind and crouch (X): they smell and hear you."):
		return

# ================================================================ helps, pause, saving

func _help_eagle() -> bool:
	if phase != "hunt" or engine == null or engine.over or engine.nearest_game().is_empty():
		return false
	engine.helped = EYE_T
	return true

func _on_pause() -> void:
	if phase != "hunt" or engine.over:
		return
	if pad != null and pad.has_method("release_all"):
		pad.release_all()
	_catch_mouse(false)
	_save_game()
	home.pause()

func _save_game() -> void:
	if engine == null or not (phase in ["hunt", "film"]) or engine.over:
		return
	SaveUtil.write(SAVE_PATH, {"v": 2, "hunt": engine.to_dict()})

## A hunt that can be carried on, or null (the old game's saves are not one).
static func saved_hunt():
	var d = SaveUtil.read(SAVE_PATH)
	return d.hunt if d is Dictionary and int(d.get("v", 0)) == 2 and d.get("hunt") is Dictionary else null

func _load_saved_game() -> void:
	var h = saved_hunt()
	if h == null:
		start_hunt(-1)
		return
	region = clampi(int(h.get("region", 0)), 0, Data.REGIONS.size() - 1)
	_begin(h)

func _resume_text() -> String:
	var h = saved_hunt()
	return tr(Data.REGIONS[clampi(int(h.get("region", 0)), 0, 6)].name) if h != null else ""

func _play_text() -> String:
	return tr(Data.REGIONS[Data.region_index(str(progress.data.region))].name)

func _restart() -> void:
	start_hunt(region)

# ================================================================ options, skins, sound

func _options_controls(body: VBoxContainer) -> void:
	body.add_child(home.section("Look speed"))
	body.add_child(home.choice_row(["Slow", "Normal", "Fast"], int(prefs.look), _pick_look))

func _options(body: VBoxContainer) -> void:
	body.add_child(home.section("See-through film"))
	body.add_child(home.choice_row(["On", "Off"], 0 if bool(prefs.film) else 1, _pick_film))
	body.add_child(home.section("Picture"))
	body.add_child(home.choice_row(["Auto", "Low", "Medium", "High"], int(prefs.pic), _pick_pic))

func _pick_look(i: int) -> void:
	prefs.look = i
	save_prefs()

func _pick_film(i: int) -> void:
	prefs.film = i == 0
	save_prefs()

func _pick_pic(i: int) -> void:
	prefs.pic = i
	save_prefs()
	_rebuild()

## The same hunt with another look or quality.
func _rebuild() -> void:
	_fit_view()
	if engine != null and phase in ["hunt", "end"]:
		world.build(engine, skin, quality())
		while world.build_step():
			pass
		world.sync(0.01)

## Classic: each region in its own daylight. Voodoo (Skull mode): the same land at a neon midnight.
func _set_skin(name_: String) -> void:
	if skin == name_:
		return
	skin = name_
	if world != null:
		_rebuild()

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
	elif s and s.has_method("buzz"):
		s.buzz(ms)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m != null and what == "play":
		m.play(style, self, index, fade)

# ================================================================ for screenshots and reviews ("call:review_...")

func review_hunt(r: int = 0) -> void:
	if not progress.has_region(Data.REGIONS[r].id):          # opened for the picture only
		progress.data.paid["rg:" + Data.REGIONS[r].id] = 0
	home.play_now(start_hunt.bind(r))

## Puts you d metres from an animal you may take and have not hit yet, with a clear shot at it, in the scope or not.
func review_near(glass: bool = true, d: float = 45.0) -> void:
	engine.rifles = Data.RIFLES.map(func(x): return x.id)
	engine.take_rifle("r308")
	engine.bolt = 0.0
	engine.zoom = 4.0
	for near in [d, d * 0.6]:
		for sizes in [[2, 3], [1, 2, 3]]:
			for a in engine.animals:
				if not engine.alive(a) or a.has("falls") or not Data.legal(a.id) or not (int(Data.animal(a.id).size) in sizes):
					continue
				for k in 24:
					var an := k * TAU / 24.0
					engine.pos = engine.land.ground(a.pos.x + cos(an) * near, a.pos.z + sin(an) * near)
					if engine.land.water_edge(engine.pos.x, engine.pos.z) < 2.0 or engine.land.clear(engine.eye(), engine.middle(a)) < 0.99:
						continue
					_review = a
					review_aim()
					engine.scoped = glass
					a.yaw = engine.yaw + 0.2
					a.state = "graze"
					a.t = 60.0
					a.sus = 0.0
					a.spotted = true
					return

## The cross exactly on the lungs of that animal, sway and drop taken off (tests and pictures).
func review_aim() -> void:
	var to: Vector3 = engine.middle(_review) - engine.eye()
	engine.yaw = atan2(-to.x, -to.z) + (engine.sway().x if engine.scoped else 0.0)
	engine.pitch = asin(to.normalized().y) + engine.hold_over(to.length()) - (engine.sway().y if engine.scoped else 0.0)

func review_scope() -> void:
	review_near(true)

func review_walk() -> void:
	review_near(false, 24.0)

func review_shot() -> void:
	review_near(true, 60.0)
	engine.set_hold(true)
	review_aim()
	_shoot()

func review_end() -> void:
	review_near(true, 60.0)
	prefs.film = false
	for i in 4:
		engine.bag.append({"id": ["elk", "whitetail", "moose", "jackrabbit"][i], "organ": ["heart", "lungs", "liver", "lungs"][i], "d": 90.0 + i * 41, "calm": i != 2, "fresh": i < 2, "pts": [905, 300, 460, 80][i], "small": false, "big": false, "legal": true, "organs": [], "far": 0.1})
	engine.points = 1745
	engine.tags = 0
	engine.shots = 5
	engine.over = true
	engine.why = "tags"
